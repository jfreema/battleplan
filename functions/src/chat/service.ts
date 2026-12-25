// Chat domain service: owns messages, and the team's pinned messages.
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions/v2';
import { isDeepStrictEqual } from 'node:util';
import { db, storage } from '../shared/admin.js';
import { forEachPage } from '../shared/batch.js';
import { Collections, Limits } from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { removeTargetNotifications, trySend } from '../notify/service.js';
import { deletePoll, pollCreatedBody } from '../polls/service.js';
import { maskStrongLanguage } from '../safety/strong_language.js';
import { searchWordsOf } from './search_words.js';

const DAY_MS = 86_400_000;

export const DELETED_USER_NAME = 'Deleted user';

/**
 * A deleted account's past messages stay, shown from "Deleted user"
 * (AUTH-10), and so do the copies of their name: the quote on every reply
 * to them and the team switcher's preview when they wrote a team's newest
 * message. Each page's quotes and previews are fixed before its messages
 * are renamed, so a retry after a failure picks up where it stopped.
 */
export async function anonymizeAuthor(uid: string): Promise<void> {
  // Updates don't move documents out of an authorId query, so page by cursor
  // over authorName instead: renamed messages drop out of the query.
  const query = db()
    .collection(Collections.messages)
    .where('authorId', '==', uid)
    .where('authorName', '!=', DELETED_USER_NAME);
  const previewsDone = new Set<string>();
  for (;;) {
    const snap = await query.limit(400).get();
    if (snap.empty) break;
    // A deleted message's replies already show "Original message was deleted".
    const quoted = snap.docs.filter((d) => !d.get('deletedAt')).map((d) => d.id);
    for (let i = 0; i < quoted.length; i += 30) {
      await forEachPage(
        db().collection(Collections.messages).where('replyToId', 'in', quoted.slice(i, i + 30)),
        (batch, reply) => {
          const preview = reply.get('replyPreview') as ReplyPreview | undefined;
          if (preview && !preview.deleted && preview.authorName !== DELETED_USER_NAME) {
            batch.update(reply.ref, { 'replyPreview.authorName': DELETED_USER_NAME });
          }
        },
      );
    }
    for (const groupId of new Set(snap.docs.map((d) => String(d.get('groupId') ?? '')))) {
      if (!groupId || previewsDone.has(groupId)) continue;
      await rebuildLastMessagePreview(groupId, uid);
      previewsDone.add(groupId);
    }
    const batch = db().batch();
    snap.docs.forEach((d) =>
      batch.update(d.ref, {
        authorName: DELETED_USER_NAME,
        authorPhotoPath: null,
        authorAvatarColor: null,
        authorPlayerSummary: null,
      }),
    );
    await batch.commit();
    if (snap.size < 400) break;
  }
}

export type SystemEventKind = 'joined' | 'left' | 'removed' | 'madeAdmin' | 'renamed' | 'madeTeam' | 'newSeason';

/**
 * Posts a small centered line in a team's chat (CHAT-10): "Sam joined",
 * "Alex is now an admin". Only Functions write system messages.
 */
export async function postSystemMessage(
  groupId: string,
  kind: SystemEventKind,
  text: string,
  actorId: string,
  targetId?: string,
  id?: string,
): Promise<void> {
  const messages = db().collection(Collections.messages);
  const line = {
    groupId,
    authorId: 'system',
    authorName: '',
    authorPhotoPath: null,
    authorAvatarColor: null,
    authorPlayerSummary: null,
    type: 'system',
    text,
    attachments: [],
    reactions: {},
    systemEvent: { kind, actorId, targetId: targetId ?? null },
    createdAt: FieldValue.serverTimestamp(),
  };
  if (!id) {
    await messages.add(line);
    return;
  }
  // A trigger passes an ID of its own, so a retried run posts the line once.
  try {
    await messages.doc(id).create(line);
  } catch (e) {
    // ALREADY_EXISTS: an earlier run of the same trigger posted it.
    if ((e as { code?: number }).code !== 6) throw e;
  }
}

/** "Sam joined" (CHAT-10). */
export function joinedLine(name: unknown): string {
  const n = typeof name === 'string' ? name.trim() : '';
  return `${n || 'Someone'} joined`;
}

/**
 * Whether a join line names nobody (#101): "Someone joined", written when
 * the person had no name yet, or a bare " joined" from before joinedLine
 * was used everywhere.
 */
export function isNamelessJoinLine(text: unknown): boolean {
  const t = typeof text === 'string' ? text.trim() : '';
  return t === 'joined' || t === 'Someone joined' || t === 'New member joined';
}

/**
 * #101 (owner's report 2026-11-25: the chat "said “someone joined” instead
 * of being specific about who joined"): once [uid] has a name, the join
 * lines that said "Someone joined", because they had none yet when they
 * joined, say "[displayName] joined", and a team whose newest line that was
 * shows it in its preview. Lines that already name someone stay as they
 * were. Returns how many lines changed.
 */
export async function nameJoinLines(uid: string, displayName: string): Promise<number> {
  const name = displayName.trim();
  if (!name || name === DELETED_USER_NAME || name === 'New member') return 0;
  // Everything this person's system lines are about: a few per team.
  const snap = await db().collection(Collections.messages).where('systemEvent.actorId', '==', uid).limit(400).get();
  const lines = snap.docs.filter(
    (d) => d.get('type') === 'system' && d.get('systemEvent.kind') === 'joined' && isNamelessJoinLine(d.get('text')),
  );
  if (!lines.length) return 0;
  const batch = db().batch();
  lines.forEach((d) => batch.update(d.ref, { text: joinedLine(name) }));
  await batch.commit();
  for (const groupId of new Set(lines.map((d) => String(d.get('groupId'))))) {
    await rebuildLastMessagePreview(groupId);
  }
  return lines.length;
}

/**
 * The line for a team rename (CHAT-10): 'Alex renamed the team to
 * "Thunder 12U"', or without a name when it isn't known (a super admin's
 * change, say). Null when the name didn't change, so the groups trigger
 * exits early on every other update.
 */
export function renamedLine(before: unknown, after: unknown, actorName: string | null): string | null {
  const was = typeof before === 'string' ? before.trim() : '';
  const now = typeof after === 'string' ? after.trim() : '';
  if (!now || was === now) return null;
  return actorName ? `${actorName} renamed the team to "${now}"` : `The team was renamed to "${now}"`;
}

/**
 * Posts the rename line for a team whose name changed (CHAT-10). [actorUid]
 * is whoever wrote the change, when known; their team name is used. The
 * line's ID comes from the trigger event, so a retry doesn't repeat it.
 */
export async function postRenamedLine(
  groupId: string,
  before: unknown,
  after: unknown,
  actorUid: string | null,
  eventId: string,
): Promise<boolean> {
  if (renamedLine(before, after, null) === null) return false;
  let actorName: string | null = null;
  if (actorUid) {
    const member = await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, actorUid)).get();
    const name = member.get('displayName');
    actorName = typeof name === 'string' && name.trim() ? name.trim() : null;
  }
  await postSystemMessage(
    groupId,
    'renamed',
    renamedLine(before, after, actorName)!,
    actorUid ?? 'system',
    undefined,
    `renamed_${eventId}`.replace(/[^A-Za-z0-9_-]/g, '_').slice(0, 120),
  );
  return true;
}

/** What a reply shows of the message it quotes (ARCH §6.2 replyPreview). */
export interface ReplyPreview {
  authorName: string;
  text: string;
  type: string;
  deleted: boolean;
  /**
   * The original is hidden (#190): members' apps say "Original message was
   * hidden" instead of the quote, and its admins still see the quote.
   */
  hidden?: true;
}

/**
 * The quote for [original]: the author and first line, up to 120
 * characters, marked hidden while the original is (#190).
 */
export function replyPreviewOf(original: Record<string, unknown> | undefined): ReplyPreview {
  if (!original || original.deletedAt) return { authorName: '', text: '', type: 'text', deleted: true };
  const firstLine = String(original.text ?? '').split('\n')[0].trim();
  return {
    authorName: String(original.authorName ?? ''),
    text: firstLine.length > 120 ? `${firstLine.slice(0, 119)}…` : firstLine,
    type: String(original.type ?? 'text'),
    deleted: false,
    ...(original.hidden === true ? { hidden: true as const } : {}),
  };
}

/** Who wrote the message a reply quotes, for the reply notification. */
export interface QuotedMessage {
  authorId: string;
  deleted: boolean;
}

/**
 * Writes the quote on a reply. The original must be in the same team; a
 * missing or foreign original reads as deleted. Returns who wrote the
 * original (null when it's missing or foreign).
 */
export async function writeReplyPreview(
  messageId: string,
  groupId: string,
  replyToId: string,
): Promise<QuotedMessage | null> {
  const original = await db().collection(Collections.messages).doc(replyToId).get();
  const data = original.exists && original.get('groupId') === groupId ? original.data() : undefined;
  await db()
    .collection(Collections.messages)
    .doc(messageId)
    .update({ replyPreview: replyPreviewOf(data) });
  return data ? { authorId: String(data.authorId ?? ''), deleted: Boolean(data.deletedAt) } : null;
}

/** The fields that turn a message into a deleted placeholder (CHAT-8). */
function erasedFields(deletedBy: string, reason: 'author' | 'admin' | 'media'): Record<string, unknown> {
  return {
    text: '',
    attachments: [],
    reactions: {},
    replyPreview: FieldValue.delete(),
    playId: FieldValue.delete(),
    // Search no longer finds it (CHAT-20).
    words: FieldValue.delete(),
    // A deleted reminder card has nothing left to hide (#190).
    hideAt: FieldValue.delete(),
    deletedAt: FieldValue.serverTimestamp(),
    deletedBy,
    deletedReason: reason,
  };
}

/**
 * What follows erasing a message: the notification-center items that quote
 * it, its photos, and the quotes on replies to it.
 */
async function afterErase(messageId: string, groupId: string): Promise<void> {
  // Notification-center items about it go too: their bodies quote the text
  // (CHAT-8 erases it from the server, not just the chat).
  await removeTargetNotifications('message', messageId);
  // Photos go too; the Storage trigger takes them off the team's total.
  await storage()
    .bucket()
    .deleteFiles({ prefix: `groups/${groupId}/messages/${messageId}/` })
    .catch(() => undefined);
  await forEachPage(
    db().collection(Collections.messages).where('replyToId', '==', messageId),
    (batch, reply) =>
      batch.update(reply.ref, { replyPreview: { authorName: '', text: '', type: 'text', deleted: true } }),
  );
  // A deleted message leaves the pinned bar (CHAT-15).
  await setPinned(groupId, messageId, false);
  // The team switcher's preview may be this message's first line.
  await rebuildLastMessagePreview(groupId);
}

/** A team's pinned message IDs, oldest pin first (ARCH §6.2 `pinnedMessageIds`). */
export function pinnedIdsOf(value: unknown): string[] {
  return Array.isArray(value) ? value.filter((id): id is string => typeof id === 'string') : [];
}

/**
 * Pins or unpins a message on its team's bar at the top of the chat
 * (CHAT-15). The bar is `groups.pinnedMessageIds`, oldest pin first, with
 * at most Limits.pinnedMessagesMax; pinning one more is refused with
 * `too-many-pins`, so an admin unpins one first. Runs in a transaction, so
 * two admins pinning at once can't pass the limit. Returns whether
 * anything changed; a team that's gone changes nothing.
 */
export async function setPinned(groupId: string, messageId: string, pinned: boolean): Promise<boolean> {
  const ref = db().collection(Collections.groups).doc(groupId);
  return db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) return false;
    const pins = pinnedIdsOf(group.get('pinnedMessageIds'));
    if (pins.includes(messageId) === pinned) return false;
    if (pinned && pins.length >= Limits.pinnedMessagesMax) {
      throw new HttpsError('failed-precondition', 'too-many-pins');
    }
    tx.update(ref, { pinnedMessageIds: pinned ? [...pins, messageId] : pins.filter((id) => id !== messageId) });
    return true;
  });
}

// ---- Who's seen it (#50) -------------------------------------------------

/**
 * Whether a read marker (CHAT-9, `groupMembers.lastReadAt`) is at or past a
 * message sent at [createdAtMs] (#50): its reader has seen it. By the
 * millisecond: reading up to a message writes that message's time as the
 * app holds it, which a browser cuts to the millisecond.
 */
export function hasSeen(lastReadAt: unknown, createdAtMs: number): boolean {
  return lastReadAt instanceof Timestamp && lastReadAt.toMillis() >= Math.floor(createdAtMs);
}

/**
 * Whether a message shows who's seen it and takes a reminder (#50): an
 * admin's announcement (CHAT-15) or one of the team's pinned messages,
 * that members can still read (not deleted, hidden, or a system line).
 */
export function showsSeenBy(messageId: string, m: Record<string, unknown>, pinnedMessageIds: unknown): boolean {
  if (m.deletedAt || m.hidden === true || m.type === 'system' || !(m.createdAt instanceof Timestamp)) return false;
  return isAnnouncement(m) || pinnedIdsOf(pinnedMessageIds).includes(messageId);
}

/**
 * The one reminder's push (#50, NOTIF-5): "Reminder: Announcement from Alex:
 * Practice moves to 5:00", or for a pinned message "Reminder: Pinned
 * message from Alex: Bring both jerseys".
 */
export function seenReminderBody(m: Record<string, unknown>): string {
  if (isAnnouncement(m)) return `Reminder: ${announcementPushBody(m)}`;
  const { name, text } = pushWording(m);
  return text ? `Reminder: Pinned message from ${name}: ${text}` : `Reminder: Pinned message from ${name}`;
}

/**
 * Everyone on a team who hasn't seen a message sent at [createdAtMs] (#50),
 * by their read marker, people who haven't joined yet included, less
 * [except] (its author, and whoever asks).
 */
export async function unseenBy(groupId: string, createdAtMs: number, except: string[]): Promise<string[]> {
  const skip = new Set(except);
  const out: string[] = [];
  const query = db().collection(Collections.groupMembers).where('groupId', '==', groupId);
  // Page through the whole team, as notify does: nothing else caps it.
  let last: FirebaseFirestore.QueryDocumentSnapshot | undefined;
  for (;;) {
    let page = query.select('uid', 'lastReadAt').orderBy('__name__').limit(Limits.membersPerGroupMax);
    if (last) page = page.startAfter(last);
    const snap = await page.get();
    for (const d of snap.docs) {
      const uid = d.get('uid') as unknown;
      if (typeof uid === 'string' && !skip.has(uid) && !hasSeen(d.get('lastReadAt'), createdAtMs)) out.push(uid);
    }
    if (snap.size < Limits.membersPerGroupMax) break;
    last = snap.docs[snap.docs.length - 1];
  }
  return out;
}

/**
 * Reminds everyone who hasn't seen an announcement or a pinned message
 * (#50), once per message: a push, even at Important only, and an item in
 * the notification center that opens the message, as the announcement's
 * own was (the `announcement` kind, so a pinned message's reminder gets
 * through the same way). Not to its author or to [by], who asks. The
 * message keeps when it was sent and who sent it (`seenReminderAt`,
 * `seenReminderBy`), which only this writes: a second ask is refused with
 * `already-reminded`, and a message that isn't an announcement or pinned,
 * or that members can't read, with `not-remindable`. With nobody left to
 * remind it sends nothing and stays unused. Returns how many were
 * reminded.
 */
export async function remindUnseen(
  message: FirebaseFirestore.DocumentSnapshot,
  group: FirebaseFirestore.DocumentSnapshot,
  by: { uid: string; name: string },
): Promise<number> {
  const m = message.data() ?? {};
  if (!showsSeenBy(message.id, m, group.get('pinnedMessageIds'))) {
    throw new HttpsError('failed-precondition', 'not-remindable');
  }
  if (m.seenReminderAt != null) throw new HttpsError('failed-precondition', 'already-reminded');
  const groupId = group.id;
  const authorId = String(m.authorId ?? '');
  const uids = await unseenBy(groupId, (m.createdAt as Timestamp).toMillis(), [authorId, by.uid]);
  if (!uids.length) return 0;
  // Once, however many ask at once: the first to mark it sends.
  await db().runTransaction(async (tx) => {
    const fresh = await tx.get(message.ref);
    if (!fresh.exists || fresh.get('deletedAt') || fresh.get('hidden') === true) {
      throw new HttpsError('failed-precondition', 'not-remindable');
    }
    if (fresh.get('seenReminderAt') != null) throw new HttpsError('failed-precondition', 'already-reminded');
    tx.update(message.ref, { seenReminderAt: FieldValue.serverTimestamp(), seenReminderBy: by.uid });
  });
  const teamName = group.get('name') as unknown;
  await trySend({
    kind: 'announcement',
    groupId,
    recipients: { uids },
    exclude: [authorId],
    actor: by,
    target: { type: 'message', id: message.id },
    route: `/g/${groupId}/chat/m/${message.id}`,
    params: { authorName: String(m.authorName ?? '') },
    body: seenReminderBody(m),
    dedupeKey: `${message.id}_seenReminder`,
    ...(typeof teamName === 'string' ? { teamName } : {}),
  });
  return uids.length;
}

/**
 * Erases a message (CHAT-8): the text, photos, reactions, and quote are
 * removed from the server, not hidden, and the message becomes a
 * placeholder ("This message was deleted" or "Removed by a team admin").
 * Replies that quoted it now show "Original message was deleted".
 */
export async function eraseMessage(
  messageId: string,
  deletedBy: string,
  reason: 'author' | 'admin',
): Promise<void> {
  const ref = db().collection(Collections.messages).doc(messageId);
  const message = await ref.get();
  if (!message.exists || message.get('deletedAt')) return;
  await ref.update(erasedFields(deletedBy, reason));
  // Deleting a poll's message deletes the poll and its votes (POLL-5).
  if (message.get('type') === 'poll') await deletePoll(String(message.get('pollId') ?? messageId));
  await afterErase(messageId, message.get('groupId') as string);
}

// ---- Hiding (#190) -----------------------------------------------------

/**
 * How long after its event ends a reminder card hides itself (#190): a
 * day, so the morning after a game its reminder is still there.
 */
export const REMINDER_HIDE_AFTER_MS = DAY_MS;

/**
 * Whether a team tucks its past event reminders away (#190): on unless its
 * admins turned Hide past event reminders off (`groups.hidePastReminders`).
 */
export function hidesPastReminders(group: Record<string, unknown> | undefined): boolean {
  return group?.hidePastReminders !== false;
}

/**
 * The fields that hide a message (#190): nothing in it changes, and only
 * the team's admins and super admins see it. [by] is the admin who hid it;
 * a reminder that hid itself after its event has no hiddenBy. Hidden, it
 * never hides itself again (hideAt goes).
 */
export function hiddenFields(by: string | null): Record<string, unknown> {
  return {
    hidden: true,
    hiddenAt: FieldValue.serverTimestamp(),
    hiddenBy: by ?? FieldValue.delete(),
    hideAt: FieldValue.delete(),
  };
}

/**
 * The fields that show a hidden message again (#190). An admin's Unhide
 * leaves it shown for good (no hideAt); [keepRearmable] marks a reminder
 * shown again because the team turned Hide past event reminders off
 * (hideAt null), so turning it back on hides it again.
 */
export function shownFields(keepRearmable = false): Record<string, unknown> {
  return {
    hidden: FieldValue.delete(),
    hiddenAt: FieldValue.delete(),
    hiddenBy: FieldValue.delete(),
    hideAt: keepRearmable ? null : FieldValue.delete(),
  };
}

/** A message just hidden or shown: its ID, when it was sent, and how it now reads. */
export interface HiddenChange {
  id: string;
  createdAt: unknown;
  data: Record<string, unknown>;
}

/**
 * What follows hiding or showing messages of one team (#190): the quotes
 * on replies to them say whether they're hidden, a hidden one leaves the
 * pinned bar (CHAT-15), the team's `lastHiddenAt` moves up to the newest
 * hidden one's send time (so unread counts know to leave hidden ones out,
 * CHAT-9), and the switcher's preview is rebuilt without hidden ones.
 */
export async function afterHiddenChange(groupId: string, changes: HiddenChange[], hidden: boolean): Promise<void> {
  if (!changes.length) return;
  for (const c of changes) {
    await refreshReplyPreviews(c.id, c.data);
    if (hidden) await setPinned(groupId, c.id, false);
  }
  if (hidden) {
    const newest = changes
      .map((c) => c.createdAt)
      .filter((at): at is Timestamp => at instanceof Timestamp)
      .reduce<Timestamp | null>((a, b) => (a && a.toMillis() >= b.toMillis() ? a : b), null);
    if (newest) {
      const ref = db().collection(Collections.groups).doc(groupId);
      await db().runTransaction(async (tx) => {
        const group = await tx.get(ref);
        if (!group.exists) return;
        const current = group.get('lastHiddenAt');
        if (current instanceof Timestamp && current.toMillis() >= newest.toMillis()) return;
        tx.update(ref, { lastHiddenAt: newest });
      });
    }
  }
  await rebuildLastMessagePreview(groupId);
}

/**
 * Hides or shows one message for its team's admin [by] (#190). System
 * lines and deleted messages can't be hidden, but either can be shown.
 * Returns whether anything changed: hiding a hidden message, or showing
 * one that isn't, does nothing.
 */
export async function setMessageHidden(messageId: string, hidden: boolean, by: string): Promise<boolean> {
  const ref = db().collection(Collections.messages).doc(messageId);
  const message = await ref.get();
  if (!message.exists) return false;
  if ((message.get('hidden') === true) === hidden) return false;
  if (hidden && (message.get('type') === 'system' || message.get('deletedAt'))) {
    throw new HttpsError('failed-precondition', 'not-hideable');
  }
  await ref.update(hidden ? hiddenFields(by) : shownFields());
  const data: Record<string, unknown> = { ...message.data() };
  if (hidden) data.hidden = true;
  else delete data.hidden;
  await afterHiddenChange(String(message.get('groupId')), [{ id: messageId, createdAt: message.get('createdAt'), data }], hidden);
  return true;
}

/**
 * A team's Hide past event reminders turned on or off (#190). Off shows
 * again every reminder that hid itself (an admin's own hides stay), marked
 * so turning it on hides them again; on hides those again, and the rest as
 * each one's day after comes (the next tick checks each event). Reminders
 * an admin showed again with Unhide stay shown either way. Returns how
 * many messages it changed.
 */
export async function applyPastReminderSetting(groupId: string, on: boolean, nowMs = Date.now()): Promise<number> {
  const messages = db().collection(Collections.messages);
  if (on) {
    // Shown because the team had it off: due now, so the tick hides them.
    return forEachPage(messages.where('groupId', '==', groupId).where('hideAt', '==', null), (batch, d) =>
      batch.update(d.ref, { hideAt: Timestamp.fromMillis(nowMs) }),
    );
  }
  const hidden = await messages.where('groupId', '==', groupId).where('hidden', '==', true).get();
  const own = hidden.docs.filter((d) => d.get('reminder') === true && d.get('hiddenBy') == null);
  for (let i = 0; i < own.length; i += 400) {
    const batch = db().batch();
    for (const d of own.slice(i, i + 400)) batch.update(d.ref, shownFields(true));
    await batch.commit();
  }
  await afterHiddenChange(
    groupId,
    own.map((d) => {
      const data = { ...d.data() };
      delete data.hidden;
      return { id: d.id, createdAt: d.get('createdAt'), data };
    }),
    false,
  );
  return own.length;
}

/** The parts of a message photo this service reads (ARCH §6.2 attachments). */
interface AttachmentRef {
  path?: unknown;
  thumbPath?: unknown;
}

/** Who sent a message's photos, and which files it still shows (Media, STORE-5). */
export interface MessagePhotos {
  authorName: string;
  paths: string[];
}

/**
 * The photos of [messageIds] that are still in [groupId]'s chat, keyed by
 * message ID. Missing, deleted, and other teams' messages are left out.
 * One masked getAll per 100 messages, not a read per file (ENG-5).
 */
export async function photosOfMessages(groupId: string, messageIds: string[]): Promise<Map<string, MessagePhotos>> {
  const out = new Map<string, MessagePhotos>();
  const ids = [...new Set(messageIds)];
  for (let i = 0; i < ids.length; i += 100) {
    const refs = ids.slice(i, i + 100).map((id) => db().collection(Collections.messages).doc(id));
    const snaps = await db().getAll(...refs, { fieldMask: ['groupId', 'authorName', 'attachments', 'deletedAt'] });
    for (const s of snaps) {
      if (!s.exists || s.get('groupId') !== groupId || s.get('deletedAt')) continue;
      const attachments = (s.get('attachments') as AttachmentRef[] | undefined) ?? [];
      out.set(s.id, {
        authorName: String(s.get('authorName') ?? ''),
        paths: attachments
          .flatMap((a) => [a.path, a.thumbPath])
          .filter((p): p is string => typeof p === 'string'),
      });
    }
  }
  return out;
}

/**
 * Which files under a team's messages folder are orphans (dailyCleanup,
 * #26): older than [cutoffMs] (a tray still being written in, or a send
 * on its way, is left alone), and either their message isn't in the chat
 * (never sent: a tray put away, or a send that failed and was dropped) or
 * it doesn't show them (a photo taken out of the tray before Send). [shown]
 * maps each live message ID to the paths it shows ([photosOfMessages]).
 */
export function orphanMessageFiles(
  groupId: string,
  files: { name: string; timeCreated?: unknown }[],
  shown: Map<string, string[]>,
  cutoffMs: number,
): string[] {
  const prefix = `groups/${groupId}/messages/`;
  return files
    .filter((f) => {
      if (!f.name.startsWith(prefix)) return false;
      const created = typeof f.timeCreated === 'string' ? Date.parse(f.timeCreated) : NaN;
      if (Number.isNaN(created) || created > cutoffMs) return false;
      const messageId = f.name.slice(prefix.length).split('/')[0];
      if (!messageId) return false;
      return !(shown.get(messageId) ?? []).includes(f.name);
    })
    .map((f) => f.name);
}

/**
 * Deletes one team's orphan chat photos (dailyCleanup, #26): photos wait in
 * the tray above the message box and upload before Send, so one taken out,
 * or a tray never sent, would otherwise hold the team's space for good.
 * Returns how many went.
 */
export async function removeOrphanMessageFiles(groupId: string, now = Date.now()): Promise<number> {
  const prefix = `groups/${groupId}/messages/`;
  const [found] = await storage().bucket().getFiles({ prefix });
  if (!found.length) return 0;
  const ids = found
    .map((f) => f.name.slice(prefix.length).split('/')[0])
    .filter((id) => id !== '' && id !== '.' && id !== '..' && !/^__.*__$/.test(id) && Buffer.byteLength(id) <= 1500);
  const photos = await photosOfMessages(groupId, ids);
  const shown = new Map([...photos].map(([id, p]) => [id, p.paths]));
  const orphans = orphanMessageFiles(
    groupId,
    found.map((f) => ({ name: f.name, timeCreated: f.metadata.timeCreated })),
    shown,
    now - DAY_MS,
  );
  for (const name of orphans) {
    await storage().bucket().file(name).delete({ ignoreNotFound: true });
  }
  if (orphans.length) logger.info('orphan_message_files_removed', { groupId, count: orphans.length });
  return orphans.length;
}

/**
 * Removes orphan chat photos from every team, a page of teams at a time
 * (ARCH §6.4 dailyCleanup). One team's failure doesn't stop the rest.
 */
export async function removeAllOrphanMessageFiles(now = Date.now()): Promise<number> {
  let removed = 0;
  let last: FirebaseFirestore.QueryDocumentSnapshot | undefined;
  for (;;) {
    let page = db().collection(Collections.groups).orderBy('__name__').select().limit(200);
    if (last) page = page.startAfter(last);
    const snap = await page.get();
    for (const team of snap.docs) {
      removed += await removeOrphanMessageFiles(team.id, now).catch((e) => {
        logger.error('orphan_message_cleanup_failed', { groupId: team.id, error: String(e) });
        return 0;
      });
    }
    if (snap.size < 200) break;
    last = snap.docs[snap.docs.length - 1];
  }
  return removed;
}

/**
 * Takes one photo off a message after a team admin deleted it in Media
 * (STORE-5). A message left with no text and no photos is erased the way an
 * admin deletion is (CHAT-8: "Removed by a team admin"); one left with only
 * its caption becomes a text message, so `image` keeps meaning at least one
 * photo, as the create rule requires (attachmentsOk). The photo and its
 * thumbnail go too, and the Storage trigger takes them off the team's
 * total. Returns 'none' when the message isn't [groupId]'s or doesn't have
 * that photo.
 */
export async function removeAttachment(
  groupId: string,
  messageId: string,
  path: string,
  deletedBy: string,
): Promise<'removed' | 'erased' | 'none'> {
  const ref = db().collection(Collections.messages).doc(messageId);
  const result = await db().runTransaction(async (tx) => {
    const message = await tx.get(ref);
    if (!message.exists || message.get('groupId') !== groupId || message.get('deletedAt')) return null;
    const attachments = (message.get('attachments') as AttachmentRef[] | undefined) ?? [];
    const removed = attachments.filter((a) => a.path === path);
    if (!removed.length) return null;
    const left = attachments.filter((a) => !removed.includes(a));
    const erase = left.length === 0 && String(message.get('text') ?? '').trim() === '';
    tx.update(
      ref,
      // 'media': its last photo was deleted in Media, so the chat says
      // "Photo removed by a team admin" (STORE-5).
      erase ? erasedFields(deletedBy, 'media') : { attachments: left, ...(left.length ? {} : { type: 'text' }) },
    );
    return { erase, removed };
  });
  if (!result) return 'none';
  if (result.erase) {
    await afterErase(messageId, groupId);
    return 'erased';
  }
  // Only files in this message's own folder: the rules don't check
  // thumbPath, so it must never lead to another team's files.
  const folder = `groups/${groupId}/messages/${messageId}/`;
  const files = result.removed
    .flatMap((a) => [a.path, a.thumbPath])
    .filter((p): p is string => typeof p === 'string' && p.startsWith(folder) && !p.includes('..'));
  await Promise.all(files.map((p) => storage().bucket().file(p).delete({ ignoreNotFound: true })));
  return 'removed';
}

/**
 * The switcher's one-line preview of a message: "Photo" for photos, and
 * "Play: Relay" for a play posted from Plays (BOARD-5). A direct
 * conversation's (CHAT-19) also names the author by ID, so Messages can
 * tell "You: …" from the other person's ([withAuthorId]).
 */
export function lastMessagePreviewOf(
  m: Record<string, unknown>,
  withAuthorId = false,
): { authorName: string; text: string; type: string; authorId?: string } {
  const type = String(m.type ?? 'text');
  const firstLine = String(m.text ?? '').split('\n')[0].trim();
  // A poll's text is its question (POLL-1): "Poll: Saturday or Sunday?".
  // An event card's is its summary (CHAT-11): "Event: Practice · Tue, Oct 13 at 6:00 PM".
  // A cancel's card (#171) already says what it is: "Canceled: Practice, Tue, Oct 13 at 6:00 PM".
  // A posted play's is the play's name (BOARD-5).
  const cancelCard = type === 'event' && typeof m.canceledCount === 'number';
  const label = type === 'poll' ? 'Poll' : type === 'event' ? (cancelCard ? null : 'Event') : isPostedPlay(m) ? 'Play' : null;
  const text = label
    ? firstLine
      ? `${label}: ${firstLine}`
      : label
    : firstLine || (type === 'image' ? 'Photo' : '');
  return {
    authorName: String(m.authorName ?? ''),
    text: text.length > 80 ? `${text.slice(0, 79)}…` : text,
    type,
    ...(withAuthorId ? { authorId: String(m.authorId ?? '') } : {}),
  };
}

/** How many of a team's newest messages a rebuilt preview looks through. */
const PREVIEW_SCAN = 20;

/**
 * Rebuilds the team switcher's preview (CHAT-9) from the team's newest
 * message that isn't deleted or hidden (#190), or blanks it when the newest
 * few all are, so a deleted or hidden message's text doesn't stay there
 * (CHAT-8). Messages by
 * [anonymizedUid] show from "Deleted user" (AUTH-10), even before their
 * own documents are renamed. `lastMessageAt` stays, so unread dots don't
 * change. Writes only when the preview changes; safe to run twice.
 */
export async function rebuildLastMessagePreview(groupId: string, anonymizedUid?: string): Promise<void> {
  const ref = db().collection(Collections.groups).doc(groupId);
  const newest = db()
    .collection(Collections.messages)
    .where('groupId', '==', groupId)
    .orderBy('createdAt', 'desc')
    .limit(PREVIEW_SCAN);
  await db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) return;
    const latest = (await tx.get(newest)).docs.find((d) => !d.get('deletedAt') && d.get('hidden') !== true)?.data();
    const preview = latest
      ? lastMessagePreviewOf(
          anonymizedUid && latest.authorId === anonymizedUid ? { ...latest, authorName: DELETED_USER_NAME } : latest,
          group.get('kind') === 'direct',
        )
      : null;
    if (isDeepStrictEqual(group.get('lastMessagePreview') ?? null, preview)) return;
    tx.update(ref, { lastMessagePreview: preview });
  });
}

/** Whether the team masks strong language (SAFE-7); on unless turned off. */
export async function filtersLanguage(groupId: string): Promise<boolean> {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  return group.get('settings.filterLanguage') !== false;
}

/**
 * The team's language filter (SAFE-7) for a new or edited message: the
 * app masks strong language before it sends, so this catches what gets
 * past an older app. Masks the text (a caption, or a poll's question) and
 * a poll's question and options, when the team filters and anything
 * changes, and gives the text its search words again in the same update
 * (CHAT-20). Returns the message as it now reads.
 */
export async function filterMessageLanguage(
  messageId: string,
  message: Record<string, unknown>,
): Promise<Record<string, unknown>> {
  const text = typeof message.text === 'string' ? message.text : '';
  const masked = maskStrongLanguage(text);
  const pollRef =
    message.type === 'poll' && typeof message.pollId === 'string' && message.pollId
      ? db().collection(Collections.polls).doc(message.pollId)
      : null;
  const poll = pollRef ? await pollRef.get() : null;
  const options = (poll?.get('options') as { id: string; text: string }[] | undefined) ?? [];
  const question = String(poll?.get('question') ?? '');
  const maskedOptions = options.map((o) => ({ ...o, text: maskStrongLanguage(String(o.text ?? '')) }));
  const pollChanged =
    poll?.exists === true && (maskStrongLanguage(question) !== question || maskedOptions.some((o, i) => o.text !== options[i].text));
  if (masked === text && !pollChanged) return message;
  if (!(await filtersLanguage(String(message.groupId)))) return message;
  const words = searchWordsOf(message.type, masked);
  if (masked !== text) {
    await db()
      .collection(Collections.messages)
      .doc(messageId)
      .update({ text: masked, words: words.length ? words : FieldValue.delete() });
  }
  if (pollChanged && pollRef) await pollRef.update({ question: maskStrongLanguage(question), options: maskedOptions });
  return masked === text ? message : { ...message, text: masked, words };
}

/** What a new message's follow-up needs to know of its team. */
export interface MessageGroup {
  name: string;
  /** A direct conversation between two people (CHAT-19), not a team. */
  direct: boolean;
}

/**
 * Moves the team's `lastMessageAt` and preview forward to [message]. Runs
 * in a transaction and never moves backward, since triggers can arrive out
 * of order or twice. Returns the team's name and whether it's a direct
 * conversation (null if the team is gone), so the message's notification
 * needn't read the team again.
 */
export async function touchLastMessage(
  groupId: string,
  message: Record<string, unknown>,
): Promise<MessageGroup | null> {
  const at = message.createdAt as Timestamp | undefined;
  if (!at) return null;
  const ref = db().collection(Collections.groups).doc(groupId);
  return db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) return null;
    const found = { name: (group.get('name') as string | undefined) ?? '', direct: group.get('kind') === 'direct' };
    const current = group.get('lastMessageAt') as Timestamp | undefined;
    if (current && current.toMillis() >= at.toMillis()) return found;
    tx.update(ref, { lastMessageAt: at, lastMessagePreview: lastMessagePreviewOf(message, found.direct) });
    return found;
  });
}

/**
 * Whether a new message notifies as a message (ARCH §6.4 trigger map): text
 * and photos. Polls notify as pollCreated; system lines and event cards
 * notify through their own domain.
 */
export function notifiesAsMessage(m: Record<string, unknown>): boolean {
  return m.type === 'text' || m.type === 'image';
}

/**
 * Who gets the "replied to you" notification (NOTIF-2): the original's
 * author, unless it was a system line, they're replying to themselves, or
 * the original is deleted.
 */
export function replyRecipientOf(original: QuotedMessage | null, replierId: string): string | null {
  if (!original || original.deleted) return null;
  const { authorId } = original;
  if (!authorId || authorId === 'system' || authorId === replierId) return null;
  return authorId;
}

function pushWording(m: Record<string, unknown>): { name: string; text: string; photos: number } {
  return {
    name: String(m.authorName ?? '').trim() || 'Someone',
    text: String(m.text ?? '').trim(),
    photos: ((m.attachments as unknown[] | undefined) ?? []).length,
  };
}

function photosPhrase(photos: number): string {
  return photos > 1 ? `${photos} photos` : 'a photo';
}

/** A play posted from Plays (BOARD-5): a photo message naming its saved play. */
function isPostedPlay(m: Record<string, unknown>): boolean {
  return m.type === 'image' && typeof m.playId === 'string';
}

/**
 * A message's push (NOTIF-5): "Alex: Field 3 is open", "Alex sent a photo",
 * or "Alex posted a play: Relay" (BOARD-5).
 */
export function messagePushBody(m: Record<string, unknown>): string {
  const { name, text, photos } = pushWording(m);
  if (isPostedPlay(m)) return text ? `${name} posted a play: ${text}` : `${name} posted a play`;
  if (text) return `${name}: ${text}`;
  return m.type === 'image' || photos ? `${name} sent ${photosPhrase(photos)}` : `${name} sent a message`;
}

/** A reply's push to the person quoted (NOTIF-5): "Alex replied to you: Sounds good". */
export function replyPushBody(m: Record<string, unknown>): string {
  const { name, text, photos } = pushWording(m);
  if (text) return `${name} replied to you: ${text}`;
  return `${name} replied to you with ${photosPhrase(Math.max(photos, 1))}`;
}

/**
 * A mention's push (CHAT-14, NOTIF-5): "Alex mentioned you: Can you bring
 * the balls?", or "Alex mentioned everyone: …" for an admin's @everyone.
 */
export function mentionPushBody(m: Record<string, unknown>): string {
  const { name, text, photos } = pushWording(m);
  const who = m.mentionsEveryone === true ? 'everyone' : 'you';
  if (text) return `${name} mentioned ${who}: ${text}`;
  return `${name} mentioned ${who} with ${photosPhrase(Math.max(photos, 1))}`;
}

/** An announcement's push (CHAT-15, NOTIF-5): "Announcement from Alex: Practice moves to 5:00". */
export function announcementPushBody(m: Record<string, unknown>): string {
  const { name, text } = pushWording(m);
  return `Announcement from ${name}: ${text}`;
}

/**
 * Whether a message is an admin's announcement (CHAT-15): a text message
 * marked `announcement`, which the rules allow only team admins to post.
 */
export function isAnnouncement(m: Record<string, unknown>): boolean {
  return m.type === 'text' && m.announcement === true;
}

/**
 * Who a message names with @ (CHAT-14): the IDs in `mentions`, at most
 * Limits.mentionsMax, never the author. Anything that can't be a user ID is
 * dropped; notify.send() drops people who aren't on the team.
 */
export function mentionedUids(m: Record<string, unknown>): string[] {
  const author = String(m.authorId ?? '');
  const list = Array.isArray(m.mentions) ? m.mentions : [];
  const uids = list.filter(
    (u): u is string => typeof u === 'string' && u.length > 0 && u.length <= 128 && !/[/_]/.test(u) && u !== author,
  );
  return [...new Set(uids)].slice(0, Limits.mentionsMax);
}

/**
 * Notifies a new message (NOTIF-2): the person replied to gets "replied to
 * you", the people it mentions get "mentioned you" (CHAT-14; everyone, for
 * an admin's @everyone), and everyone else but the author gets the plain
 * message push. Replies and mentions push even at Important only and land
 * in the notification center; someone both replied to and mentioned gets
 * only the reply. People are left out of the plain push only when a reply
 * or mention push was for them: with Replies or Mentions switched off
 * (NOTIF-4) but Messages on, the message still reaches them like any
 * other. An admin's announcement (CHAT-15) is one push to everyone
 * instead, even at Important only. Each dedupes on the message ID, since
 * the trigger can run twice.
 */
export async function notifyNewMessage(
  messageId: string,
  message: Record<string, unknown>,
  teamName: string | null,
  repliedTo: string | null,
): Promise<void> {
  const isPoll = message.type === 'poll';
  if (!isPoll && !notifiesAsMessage(message)) return;
  const groupId = message.groupId as string;
  const actor = { uid: String(message.authorId ?? ''), name: String(message.authorName ?? '') };
  const common = {
    groupId,
    actor,
    target: { type: 'message', id: messageId },
    route: `/g/${groupId}/chat/m/${messageId}`,
    params: { authorName: actor.name },
    ...(teamName !== null ? { teamName } : {}),
    // Whoever has the chat open has read it already (#222).
    ...(message.createdAt instanceof Timestamp ? { messageAtMs: message.createdAt.toMillis() } : {}),
  };
  if (isPoll) {
    // A new poll (POLL-1, NOTIF-2): the poll's message text is its question.
    await trySend({
      ...common,
      kind: 'pollCreated',
      recipients: { members: true },
      body: pollCreatedBody(actor.name, String(message.text ?? '')),
      dedupeKey: messageId,
    });
    return;
  }
  if (isAnnouncement(message)) {
    // Everyone who hasn't turned the team off or muted it, with a center
    // item each; it stands in for the reply, mention, and message pushes.
    await trySend({
      ...common,
      kind: 'announcement',
      recipients: { members: true },
      body: announcementPushBody(message),
      dedupeKey: `${messageId}_announcement`,
    });
    return;
  }
  const repliedPushed = repliedTo
    ? await trySend({
        ...common,
        kind: 'reply',
        recipients: { uids: [repliedTo] },
        body: replyPushBody(message),
        dedupeKey: `${messageId}_reply`,
      })
    : [];
  // The rules let only admins mention everyone. The person replied to
  // already has this message in their notification center.
  const everyone = message.mentionsEveryone === true;
  const mentioned = everyone ? [] : mentionedUids(message).filter((uid) => uid !== repliedTo);
  const mentionPushed =
    everyone || mentioned.length
      ? await trySend({
          ...common,
          kind: 'mention',
          recipients: everyone ? { members: true } : { uids: mentioned },
          exclude: repliedTo ? [repliedTo] : [],
          body: mentionPushBody(message),
          dedupeKey: `${messageId}_mention`,
        })
      : [];
  await trySend({
    ...common,
    kind: 'message',
    recipients: { members: true },
    exclude: [...repliedPushed, ...mentionPushed],
    body: messagePushBody(message),
    dedupeKey: messageId,
  });
}

/**
 * A direct message's push (CHAT-19, NOTIF-5): titled with the sender's
 * name, so the text stands alone: "See you at 6", or "Sent a photo".
 */
export function directPushBody(m: Record<string, unknown>): string {
  const { text, photos } = pushWording(m);
  if (text) return text;
  return photos > 1 ? `Sent ${photos} photos` : 'Sent a photo';
}

/**
 * Notifies the other person in a direct conversation (CHAT-19, NOTIF-2):
 * one push, titled with the sender's name, even at Important only. No
 * notification-center item: Messages shows what's unread. Replies and
 * @mentions don't add another, and someone who blocked the sender never
 * hears (notify drops them, SAFE-2). Dedupes on the message ID.
 */
export async function notifyDirectMessage(messageId: string, message: Record<string, unknown>): Promise<void> {
  if (!notifiesAsMessage(message)) return;
  const groupId = message.groupId as string;
  const { name } = pushWording(message);
  await trySend({
    kind: 'directMessage',
    groupId,
    recipients: { members: true },
    actor: { uid: String(message.authorId ?? ''), name },
    target: { type: 'message', id: messageId },
    route: `/messages/${groupId}/m/${messageId}`,
    params: { authorName: name },
    body: directPushBody(message),
    dedupeKey: messageId,
    teamName: name,
  });
}

/** Rewrites the quote on every reply to [messageId] from its new text. */
export async function refreshReplyPreviews(messageId: string, original: Record<string, unknown>): Promise<void> {
  const preview = replyPreviewOf(original);
  await forEachPage(db().collection(Collections.messages).where('replyToId', '==', messageId), (batch, reply) =>
    batch.update(reply.ref, { replyPreview: preview }),
  );
}
