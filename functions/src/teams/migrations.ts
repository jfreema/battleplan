// One-time changes to data, each run once by the nightly job and recorded
// in ops/migrations (ARCH §6.4, #48).
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { profilePhone } from '../accounts/service.js';
import { audit } from '../audit/service.js';
import { DELETED_USER_NAME, isNamelessJoinLine, joinedLine, rebuildLastMessagePreview } from '../chat/service.js';
import { recomputeDuesUnpaid } from '../ledger/service.js';
import { moveOldRsvpNote } from '../schedule/service.js';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';

/** Teams made before this kept the old default of a reminder the day before (#48). */
export const REMINDERS_OFF_BEFORE = new Date('2026-11-01T00:00:00-05:00');

/** The old default: one reminder, a day (1,440 minutes) before. */
const OLD_DEFAULT = [1440];

/** Who the audit log names for what BattlePlan itself does. */
export const SYSTEM_ACTOR = 'Battleplan';

const migrations = () => db().collection(Collections.ops).doc('migrations');

function isOldDefault(value: unknown): boolean {
  return Array.isArray(value) && value.length === OLD_DEFAULT.length && value.every((v, i) => v === OLD_DEFAULT[i]);
}

/**
 * #48: teams made before Nov 1, 2026 still on the old default of a reminder
 * the day before get No reminders (`settings.defaultReminderOffsets: []`),
 * as new teams have had since the owner asked on Nov 1. Teams whose admins
 * picked anything else, newer teams, archived and deleted teams, and every
 * event already made are left alone. It runs once: the first run records
 * the teams it changed in `ops/migrations.reminderDefaultsOff`, and any
 * later run finds that and does nothing. One audit entry says what it did.
 * Returns the teams changed, or null when it had run before.
 */
export async function turnOffOldReminderDefaults(now = new Date()): Promise<string[] | null> {
  if ((await migrations().get()).get('reminderDefaultsOff') != null) return null;
  const candidates = await db()
    .collection(Collections.groups)
    .where('createdAt', '<', Timestamp.fromDate(REMINDERS_OFF_BEFORE))
    .get();
  const teams = candidates.docs.filter(
    (d) =>
      d.get('kind') !== 'direct' &&
      d.get('archivedAt') == null &&
      d.get('deletingAt') == null &&
      isOldDefault(d.get('settings.defaultReminderOffsets')),
  );
  const changed = teams.map((d) => d.id);
  // The marker first, in a transaction, so two runs at once can't both go
  // on; the teams after, each set only while it's still on the old default.
  const claimed = await db().runTransaction(async (tx) => {
    const snap = await tx.get(migrations());
    if (snap.get('reminderDefaultsOff') != null) return false;
    tx.set(
      migrations(),
      { reminderDefaultsOff: { ranAt: Timestamp.fromDate(now), count: changed.length, teamIds: changed } },
      { merge: true },
    );
    return true;
  });
  if (!claimed) return null;
  for (let i = 0; i < teams.length; i += 400) {
    const batch = db().batch();
    for (const d of teams.slice(i, i + 400)) {
      batch.update(d.ref, { 'settings.defaultReminderOffsets': [], updatedAt: FieldValue.serverTimestamp() });
    }
    await batch.commit();
  }
  await audit({
    actorId: SYSTEM_ACTOR,
    action: 'reminderDefaultsOff',
    targetType: 'platform',
    targetId: 'reminderDefaultsOff',
    after: {
      teams: changed.length,
      note:
        `Reminders turned off by default for ${changed.length} ${changed.length === 1 ? 'team' : 'teams'} ` +
        'made before Nov 1 (#48). Events already made keep theirs.',
    },
  });
  logger.info('reminder_defaults_off', { teams: changed.length });
  return changed;
}

/**
 * Puts back the reminder the day before on the teams #48 changed, where
 * they're still on No reminders, in case it ever needs undoing
 * (`tools/undo_reminder_defaults.sh`). Teams whose admins chose something
 * since are left as they are. Returns the teams put back.
 */
export async function undoReminderDefaultsOff(now = new Date()): Promise<string[]> {
  const ids = ((await migrations().get()).get('reminderDefaultsOff.teamIds') as string[] | undefined) ?? [];
  const back: string[] = [];
  for (const id of ids) {
    const ref = db().collection(Collections.groups).doc(id);
    const snap = await ref.get();
    const offsets = snap.get('settings.defaultReminderOffsets');
    if (!snap.exists || !Array.isArray(offsets) || offsets.length !== 0) continue;
    await ref.update({ 'settings.defaultReminderOffsets': OLD_DEFAULT, updatedAt: FieldValue.serverTimestamp() });
    back.push(id);
  }
  await migrations().set({ reminderDefaultsOffUndone: { at: Timestamp.fromDate(now), teamIds: back } }, { merge: true });
  logger.info('reminder_defaults_off_undone', { teams: back.length });
  return back;
}

/**
 * #45: the phone and email members shared with a team (TEAM-10) move from
 * their membership, which everyone on the team can read, to
 * `memberContacts` under the same ID, which the rules show only to the
 * people the roster shows that person to. Each membership with either old
 * field gets a record (unless it already has one, saved since by a newer
 * app, which wins) and loses the old fields, in one batch, so nobody's
 * contact is ever in neither place. It runs once, recorded in
 * `ops/migrations.sharedContactsMoved`; one audit entry says how many
 * moved. Returns how many memberships it changed, or null when it had
 * run before.
 */
export async function moveSharedContacts(now = new Date()): Promise<number | null> {
  if ((await migrations().get()).get('sharedContactsMoved') != null) return null;
  const claimed = await db().runTransaction(async (tx) => {
    const snap = await tx.get(migrations());
    if (snap.get('sharedContactsMoved') != null) return false;
    tx.set(migrations(), { sharedContactsMoved: { startedAt: Timestamp.fromDate(now) } }, { merge: true });
    return true;
  });
  if (!claimed) return null;
  // Memberships with either field, each once.
  const members = db().collection(Collections.groupMembers);
  const [phones, emails] = await Promise.all([
    members.where('contactPhone', '!=', null).get(),
    members.where('contactEmail', '!=', null).get(),
  ]);
  const docs = new Map([...phones.docs, ...emails.docs].map((d) => [d.id, d]));
  const all = [...docs.values()];
  const text = (v: unknown) => (typeof v === 'string' && v.trim() ? v.trim() : null);
  for (let i = 0; i < all.length; i += 200) {
    const part = all.slice(i, i + 200);
    const contacts = part.map((d) => db().collection(Collections.memberContacts).doc(d.id));
    const existing = await db().getAll(...contacts);
    const batch = db().batch();
    part.forEach((d, j) => {
      const phone = text(d.get('contactPhone'));
      const email = text(d.get('contactEmail'));
      if (!existing[j].exists && (phone || email)) {
        batch.set(contacts[j], {
          groupId: d.get('groupId'),
          uid: d.get('uid'),
          phone,
          email,
          updatedAt: FieldValue.serverTimestamp(),
        });
      }
      batch.update(d.ref, { contactPhone: FieldValue.delete(), contactEmail: FieldValue.delete() });
    });
    await batch.commit();
  }
  await migrations().set(
    { sharedContactsMoved: { ranAt: Timestamp.fromDate(now), count: all.length } },
    { merge: true },
  );
  await audit({
    actorId: SYSTEM_ACTOR,
    action: 'sharedContactsMoved',
    targetType: 'platform',
    targetId: 'sharedContactsMoved',
    after: {
      members: all.length,
      note:
        `Shared phone numbers and emails moved to private records for ${all.length} ` +
        `${all.length === 1 ? 'membership' : 'memberships'} (#45), so a hidden roster hides them too.`,
    },
  });
  logger.info('shared_contacts_moved', { members: all.length });
  return all.length;
}

/**
 * #101: join lines already in teams' chats that say "Someone joined",
 * because the person had no name yet when they joined, say who joined,
 * from the name on their profile now. Lines for someone who still has no
 * name, or whose account is gone, stay as they are; from now on a line is
 * named when its person names themselves (nameJoinLines). It runs once,
 * recorded in `ops/migrations.joinLinesNamed`; one audit entry says how
 * many changed. Returns how many lines it named, or null when it had run
 * before.
 */
export async function nameOldJoinLines(now = new Date()): Promise<number | null> {
  if ((await migrations().get()).get('joinLinesNamed') != null) return null;
  const claimed = await db().runTransaction(async (tx) => {
    const snap = await tx.get(migrations());
    if (snap.get('joinLinesNamed') != null) return false;
    tx.set(migrations(), { joinLinesNamed: { startedAt: Timestamp.fromDate(now) } }, { merge: true });
    return true;
  });
  if (!claimed) return null;
  // Every join line, a page at a time, keeping the ones that name nobody.
  const nameless: FirebaseFirestore.QueryDocumentSnapshot[] = [];
  const joins = db().collection(Collections.messages).where('systemEvent.kind', '==', 'joined');
  let last: FirebaseFirestore.QueryDocumentSnapshot | undefined;
  for (;;) {
    const page = await (last ? joins.startAfter(last) : joins).limit(500).get();
    nameless.push(...page.docs.filter((d) => d.get('type') === 'system' && isNamelessJoinLine(d.get('text'))));
    if (page.size < 500) break;
    last = page.docs[page.docs.length - 1];
  }
  // Their names now, each person read once.
  const uids = [...new Set(nameless.map((d) => String(d.get('systemEvent.actorId') ?? '')).filter(Boolean))];
  const names = new Map<string, string>();
  for (let i = 0; i < uids.length; i += 100) {
    const profiles = await db().getAll(...uids.slice(i, i + 100).map((uid) => db().collection(Collections.users).doc(uid)));
    for (const p of profiles) {
      const name = String(p.get('displayName') ?? '').trim();
      if (p.exists && name && name !== DELETED_USER_NAME && name !== 'New member') names.set(p.id, name);
    }
  }
  const named = nameless.filter((d) => names.has(String(d.get('systemEvent.actorId'))));
  for (let i = 0; i < named.length; i += 400) {
    const batch = db().batch();
    named.slice(i, i + 400).forEach((d) => batch.update(d.ref, { text: joinedLine(names.get(String(d.get('systemEvent.actorId')))) }));
    await batch.commit();
  }
  // A team whose newest line was one of them shows the name in its preview.
  for (const groupId of new Set(named.map((d) => String(d.get('groupId'))))) {
    await rebuildLastMessagePreview(groupId);
  }
  await migrations().set({ joinLinesNamed: { ranAt: Timestamp.fromDate(now), count: named.length } }, { merge: true });
  await audit({
    actorId: SYSTEM_ACTOR,
    action: 'joinLinesNamed',
    targetType: 'platform',
    targetId: 'joinLinesNamed',
    after: {
      lines: named.length,
      note:
        `${named.length} "Someone joined" ${named.length === 1 ? 'line in a chat says' : 'lines in chats say'} ` +
        'who joined (#101), now that those people have names.',
    },
  });
  logger.info('join_lines_named', { lines: named.length, nameless: nameless.length });
  return named.length;
}

/**
 * #157: people who shared a phone with a team (TEAM-10) before profiles
 * had one get it on their profile, the one they saved last when they've
 * shared more than one, so Profile shows the number their teams see.
 * Profiles with a phone already, accounts that are gone, and a number the
 * profile's rules wouldn't take (no digit, over 30 characters) are left
 * alone. Writing it runs onUserUpdated, which puts that number on each of
 * their teams that shows a phone. It runs once, recorded in
 * `ops/migrations.profilePhonesFilled`; one audit entry says how many.
 * Returns how many profiles it filled, or null when it had run before.
 */
export async function fillProfilePhones(now = new Date()): Promise<number | null> {
  if ((await migrations().get()).get('profilePhonesFilled') != null) return null;
  const claimed = await db().runTransaction(async (tx) => {
    const snap = await tx.get(migrations());
    if (snap.get('profilePhonesFilled') != null) return false;
    tx.set(migrations(), { profilePhonesFilled: { startedAt: Timestamp.fromDate(now) } }, { merge: true });
    return true;
  });
  if (!claimed) return null;
  // Each person's newest shared phone.
  const newest = new Map<string, { phone: string; at: number }>();
  const shared = await db().collection(Collections.memberContacts).where('phone', '!=', null).get();
  for (const d of shared.docs) {
    const uid = String(d.get('uid') ?? '');
    const raw = d.get('phone');
    const phone = typeof raw === 'string' ? raw.trim() : '';
    if (!uid || !/[0-9]/.test(phone) || phone.length > Limits.contactPhoneMax) continue;
    const at = (d.get('updatedAt') as Timestamp | undefined)?.toMillis?.() ?? 0;
    const seen = newest.get(uid);
    if (!seen || at > seen.at) newest.set(uid, { phone, at });
  }
  const uids = [...newest.keys()];
  let filled = 0;
  for (let i = 0; i < uids.length; i += 100) {
    const profiles = await db().getAll(...uids.slice(i, i + 100).map((uid) => db().collection(Collections.users).doc(uid)));
    const batch = db().batch();
    for (const p of profiles) {
      if (!p.exists || profilePhone(p.data() ?? {}) != null) continue;
      batch.update(p.ref, { phone: newest.get(p.id)!.phone });
      filled++;
    }
    await batch.commit();
  }
  await migrations().set({ profilePhonesFilled: { ranAt: Timestamp.fromDate(now), count: filled } }, { merge: true });
  await audit({
    actorId: SYSTEM_ACTOR,
    action: 'profilePhonesFilled',
    targetType: 'platform',
    targetId: 'profilePhonesFilled',
    after: {
      profiles: filled,
      note:
        `${filled} ${filled === 1 ? 'profile has' : 'profiles have'} the phone number ` +
        `${filled === 1 ? 'its person' : 'their people'} shared with a team (#157), now that profiles keep one.`,
    },
  });
  logger.info('profile_phones_filled', { profiles: filled, shared: shared.size });
  return filled;
}

/**
 * DUES-6 and LEDGER-1 (the owner, 2026-12-10): every team that has dues
 * gets its unpaid total in `ledgerSummaries/{g}.duesUnpaidCents`, which
 * the Ledger shows its owner and treasurers. A share written since keeps
 * it right by itself (onDueChargeWritten); this fills it for teams whose
 * shares were all written before. It runs once, recorded in
 * `ops/migrations.duesUnpaidFilled`. Returns how many teams it filled, or
 * null when it had run before.
 */
export async function fillDuesUnpaid(now = new Date()): Promise<number | null> {
  if ((await migrations().get()).get('duesUnpaidFilled') != null) return null;
  const claimed = await db().runTransaction(async (tx) => {
    const snap = await tx.get(migrations());
    if (snap.get('duesUnpaidFilled') != null) return false;
    tx.set(migrations(), { duesUnpaidFilled: { startedAt: Timestamp.fromDate(now) } }, { merge: true });
    return true;
  });
  if (!claimed) return null;
  // Each team with a due, once.
  const dues = await db().collection(Collections.dues).select('groupId').get();
  const teams = new Set(dues.docs.map((d) => String(d.get('groupId') ?? '')).filter(Boolean));
  let filled = 0;
  for (const groupId of teams) {
    if ((await recomputeDuesUnpaid(groupId)) != null) filled++;
  }
  await migrations().set({ duesUnpaidFilled: { ranAt: Timestamp.fromDate(now), count: filled } }, { merge: true });
  logger.info('dues_unpaid_filled', { teams: filled });
  return filled;
}

/**
 * #190: reminder cards posted before reminders hid themselves get a time
 * to hide (`hideAt`), now, so the next tick hides each whose event ended
 * more than a day ago (on a team with Hide past event reminders on) and
 * gives the rest the day after their event, as new ones have. Cards
 * already hidden, deleted, or with a time of their own, are left alone. It runs
 * once, recorded in `ops/migrations.reminderCardsArmed`; one audit entry
 * says how many. Returns how many cards it changed, or null when it had
 * run before.
 */
export async function armOldReminderCards(now = new Date()): Promise<number | null> {
  if ((await migrations().get()).get('reminderCardsArmed') != null) return null;
  const claimed = await db().runTransaction(async (tx) => {
    const snap = await tx.get(migrations());
    if (snap.get('reminderCardsArmed') != null) return false;
    tx.set(migrations(), { reminderCardsArmed: { startedAt: Timestamp.fromDate(now) } }, { merge: true });
    return true;
  });
  if (!claimed) return null;
  const cards = await db()
    .collection(Collections.messages)
    .where('reminder', '==', true)
    .select('hideAt', 'hidden', 'deletedAt')
    .get();
  const old = cards.docs.filter((d) => d.get('hideAt') === undefined && d.get('hidden') !== true && !d.get('deletedAt'));
  for (let i = 0; i < old.length; i += 400) {
    const batch = db().batch();
    for (const d of old.slice(i, i + 400)) batch.update(d.ref, { hideAt: Timestamp.fromDate(now) });
    await batch.commit();
  }
  await migrations().set({ reminderCardsArmed: { ranAt: Timestamp.fromDate(now), count: old.length } }, { merge: true });
  await audit({
    actorId: SYSTEM_ACTOR,
    action: 'reminderCardsArmed',
    targetType: 'platform',
    targetId: 'reminderCardsArmed',
    after: {
      cards: old.length,
      note:
        `${old.length} reminder ${old.length === 1 ? 'card' : 'cards'} in chat posted before #190 ` +
        'now hide a day after their event ends, on teams with Hide past event reminders on.',
    },
  });
  logger.info('reminder_cards_armed', { cards: old.length });
  return old.length;
}

/**
 * #198: notes on answers saved before notes became their own records move
 * to `rsvpNotes`, under the answer's ID, which only the person, whoever
 * answers for them, and the team's admins and coaches read, and come off
 * the answer, which the whole team reads. A record already there (a newer
 * note) wins, and the old note is dropped. Each answer moves in a
 * transaction (moveOldRsvpNote, which the rsvps trigger also runs on any
 * answer written meanwhile), so no note is ever in neither place. It runs
 * once, recorded in `ops/migrations.rsvpNotesMoved`; one audit entry says
 * how many. Returns how many notes it moved, or null when it had run
 * before.
 */
export async function moveOldRsvpNotes(now = new Date()): Promise<number | null> {
  if ((await migrations().get()).get('rsvpNotesMoved') != null) return null;
  const claimed = await db().runTransaction(async (tx) => {
    const snap = await tx.get(migrations());
    if (snap.get('rsvpNotesMoved') != null) return false;
    tx.set(migrations(), { rsvpNotesMoved: { startedAt: Timestamp.fromDate(now) } }, { merge: true });
    return true;
  });
  if (!claimed) return null;
  // Answers with a note: '' sorts before every other string.
  const answers = await db().collection(Collections.rsvps).where('note', '>', '').get();
  let moved = 0;
  for (const d of answers.docs) {
    if (await moveOldRsvpNote(d.id, undefined, d.data())) moved++;
  }
  await migrations().set({ rsvpNotesMoved: { ranAt: Timestamp.fromDate(now), count: moved } }, { merge: true });
  await audit({
    actorId: SYSTEM_ACTOR,
    action: 'rsvpNotesMoved',
    targetType: 'platform',
    targetId: 'rsvpNotesMoved',
    after: {
      notes: moved,
      note:
        `${moved} ${moved === 1 ? 'note' : 'notes'} on RSVPs moved where only the person, their guardians, ` +
        "and the team's admins and coaches can read them (#198).",
    },
  });
  logger.info('rsvp_notes_moved', { notes: moved });
  return moved;
}
