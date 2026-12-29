// Telling families what they owe (SPEC DUES-7, NOTIF-2, ARCH §6.5, D135;
// #231, the owner 2026-12-25: "also do F4."). Each person who owes on a due
// hears of it when it's added, when it's due soon, and when it's past due,
// and whenever the team's admins tap Remind, once a day for a due. One
// notification each time, however many of their players are on it.
//
// Who hears is who sees the share in Dues (the rules' dueChargeReader): the
// player and their guardians, read-only members included (#218), or the
// member it's for in a basic group; and only for shares with something
// left on them, never one that's paid or waived. Admins see every due, but
// hear only of what they or their players owe.
//
// No notification says an amount: other people can see a lock screen.
import type { DocumentData, DocumentSnapshot, QueryDocumentSnapshot } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { createHash } from 'node:crypto';
import { z } from 'zod';
import { readDueTagDays } from '../admin/due_tags.js';
import { chunk, trySend } from '../notify/service.js';
import { hourInZone } from '../schedule/pester.js';
import { addDays, dateInZone, knownZone } from '../schedule/recurrence.js';
import { andList } from '../schedule/service.js';
import { db } from '../shared/admin.js';
import { Collections, ID_SEPARATOR, Limits } from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { closedToMembers } from '../teams/status.js';
import { requireDuesManager, type Actor } from './admins.js';

const DAY_MS = 86_400_000;

/**
 * Whose shares a person hears about: each player's first name, or null for
 * their own.
 */
type Whose = (string | null)[];

/** The most players one `in` query takes. */
const IN_MAX = 30;

/** How long the hourly run starts new dues for; what's left waits an hour. */
const RUN_FOR_MS = 4 * 60_000;

/** What a notification about a due says: it's new, nearly due, late, or an admin's reminder. */
export type DueNotice = 'added' | 'soon' | 'pastDue' | 'reminder';

/** The parts of a due its notifications name. Never its amount. */
export interface NoticeDue {
  title: string;
  /** 'YYYY-MM-DD', or null for a due with no date. */
  dueOn: string | null;
}

/** remindDue's input. */
export const RemindDueInput = z.object({
  dueId: z
    .string()
    .min(1)
    .max(128)
    .refine((s) => !s.includes('/') && !s.includes(ID_SEPARATOR)),
});

/** "Jan 1" for '2027-01-01', as the app's Dues page has it (duesDay). */
export function dueDay(day: string): string {
  return new Date(`${day}T00:00:00Z`).toLocaleDateString('en-US', { month: 'short', day: 'numeric', timeZone: 'UTC' });
}

/**
 * A due's notification (NOTIF-5), without the amount. [who] is whose share
 * it is, in the order of the roster's names: a player's first name, or null
 * for the reader's own. Their own share alone needs no name. [today] is the
 * date in the team's time zone. [asFees] is a team that says Fees where the
 * app says Dues (#241): "New fee", while a date is still what it's due.
 */
export function dueNoticeBody(notice: DueNotice, due: NoticeDue, who: Whose, today: string, asFees = false): string {
  const names = who.filter((n): n is string => n !== null && n !== '');
  const people = who.includes(null) ? (names.length ? ['you', ...names] : []) : names;
  const forWhom = people.length ? ` for ${andList(people)}` : '';
  // "due Jan 1", "due today", or once it has passed, "was due Dec 15".
  const passed = due.dueOn !== null && due.dueOn < today;
  const day = due.dueOn === null ? null : due.dueOn === today ? 'today' : dueDay(due.dueOn);
  switch (notice) {
    case 'added':
      return `New ${asFees ? 'fee' : 'due'}${forWhom}: ${due.title}${day ? `, ${passed ? 'was due' : 'due'} ${day}` : ''}. Tap to see it.`;
    case 'soon':
      return `${due.title}${forWhom} is due ${day}.`;
    case 'pastDue':
      return `${due.title}${forWhom} is past due. It was due ${day}.`;
    case 'reminder':
      return day
        ? `Reminder: ${due.title}${forWhom} ${passed ? 'was' : 'is'} due ${day}.`
        : `Reminder: ${due.title}${forWhom} isn't paid in full yet.`;
  }
}

/**
 * Whether [group]'s families are told about its dues at all: not while its
 * admins have Dues turned off (TEAM-17), since a tap would open "Dues are
 * turned off"; nor on a team that's archived, closed to its people
 * (suspended, or archived by a super admin, #203), or being deleted.
 */
export function tellsFamilies(group: DocumentData | undefined): boolean {
  return (
    group !== undefined &&
    group.kind !== 'direct' &&
    group.duesEnabled !== false &&
    group.archivedAt == null &&
    group.deletingAt == null &&
    !closedToMembers(group)
  );
}

/** Whether something's left on a share: it's neither paid nor waived. A share partly paid is still owed. */
function owes(share: DocumentSnapshot): boolean {
  return share.get('status') === 'owed';
}

/**
 * Who hears about [shares], and whose each person's are: for a player, the
 * player themselves (null) and their guardians (the player's first name);
 * for a member of a basic group, that member (null).
 */
async function peopleOf(groupId: string, shares: DocumentSnapshot[]): Promise<Map<string, Whose>> {
  const people = new Map<string, Whose>();
  const add = (uid: string, name: string | null) => people.set(uid, [...(people.get(uid) ?? []), name]);
  const players = new Map<string, string>();
  for (const s of shares) {
    const id = String(s.get('participantId') ?? '');
    if (s.get('participantType') === 'member') add(id, null);
    // "Luke #7" on the share; the notification says Luke.
    else players.set(id, String(s.get('participantName') ?? '').trim().split(/\s+/)[0] ?? '');
  }
  const links: QueryDocumentSnapshot[] = [];
  for (const ids of chunk([...players.keys()], IN_MAX)) {
    const found = await db().collection(Collections.playerGuardians).where('playerId', 'in', ids).get();
    links.push(...found.docs.filter((l) => l.get('groupId') === groupId));
  }
  // By player, so everyone reads the names in the same order.
  for (const [id, name] of [...players].sort((a, b) => a[1].localeCompare(b[1]))) {
    for (const l of links) {
      if (l.get('playerId') === id) add(String(l.get('uid')), l.get('relation') === 'self' ? null : name);
    }
  }
  return people;
}

/** Every share of [dueId] with something left on it. */
async function owedShares(groupId: string, dueId: string): Promise<QueryDocumentSnapshot[]> {
  const shares = await db()
    .collection(Collections.dueCharges)
    .where('groupId', '==', groupId)
    .where('dueId', '==', dueId)
    .get();
  return shares.docs.filter(owes);
}

/** One due's notification, ready to send. */
interface Telling {
  notice: DueNotice;
  group: DocumentSnapshot;
  dueId: string;
  due: NoticeDue;
  people: Map<string, Whose>;
  /** Whoever added the due or tapped Remind: they know. */
  by?: string;
  today: string;
  dedupeKey: string;
}

/** The date in [group]'s time zone at [nowMs]. */
function todayOf(group: DocumentSnapshot, nowMs: number): string {
  return dateInZone(nowMs, knownZone(group.get('timeZone')));
}

/**
 * Sends one due's notification to [people], who each read their own
 * players' names. A tap opens Dues, where a family sees its shares and how
 * to pay. No actor: someone who blocked the admin who added a due still
 * owes it. Nothing here touches the icon's number, which counts events
 * waiting for an answer (#228).
 */
async function tell(t: Telling): Promise<void> {
  const uids = [...t.people.keys()].filter((uid) => uid !== t.by);
  if (!uids.length) return;
  await trySend({
    kind: 'due',
    groupId: t.group.id,
    recipients: { uids },
    actor: null,
    target: { type: 'due', id: t.dueId },
    route: `/g/${t.group.id}/dues`,
    params: { title: t.due.title },
    body: (uid) => dueNoticeBody(t.notice, t.due, t.people.get(uid) ?? [], t.today, t.group.get('duesAsFees') === true),
    dedupeKey: t.dedupeKey,
    teamName: String(t.group.get('name') ?? ''),
  });
}

/** A due's title and date, as stored. */
function noticeDue(due: DocumentSnapshot): NoticeDue {
  const on: unknown = due.get('dueOn');
  return { title: String(due.get('title') ?? ''), dueOn: typeof on === 'string' ? on : null };
}

/**
 * Tells the families on a due that was just added, less [by], who added it
 * (#231). [addedIds] are the people an edit added to a due that was already
 * there: then only their families hear. Runs after the save, on a retry of
 * it too; its key keeps anyone from hearing twice. Never fails the save: the
 * due is made either way.
 */
export async function tellNewDue(dueId: string, by: string, addedIds?: string[], nowMs = Date.now()): Promise<void> {
  if (addedIds?.length === 0) return;
  try {
    const due = await db().collection(Collections.dues).doc(dueId).get();
    if (!due.exists) return;
    const group = await db().collection(Collections.groups).doc(String(due.get('groupId'))).get();
    if (!tellsFamilies(group.data())) return;
    const only = addedIds && new Set(addedIds);
    const shares = (await owedShares(group.id, dueId)).filter((s) => !only || only.has(String(s.get('participantId'))));
    // An edit's key is the people it added, the same on a retry.
    const who = addedIds ? `_${createHash('sha256').update([...addedIds].sort().join('/')).digest('hex').slice(0, 12)}` : '';
    await tell({
      notice: 'added',
      group,
      dueId,
      due: noticeDue(due),
      people: await peopleOf(group.id, shares),
      by,
      today: todayOf(group, nowMs),
      dedupeKey: `due_${dueId}_added${who}`,
    });
  } catch (e) {
    logger.error('due_notice_failed', { dueId, notice: 'added', error: String(e) });
  }
}

/**
 * Remind (#231, DUES-7): tells the families who still owe on [dueId], and
 * nobody else, less whoever tapped it. Whoever runs the team's dues, once a
 * day for a due by the team's own date (`dues.remindedOn`, which only this
 * writes); a second tap that day is refused with `already-reminded`. With
 * nobody on the app to tell, it sends nothing and stays unused. Returns how
 * many people were told.
 */
export async function remindDue(dueId: string, actor: Actor, nowMs = Date.now()): Promise<number> {
  const due = await db().collection(Collections.dues).doc(dueId).get();
  if (!due.exists) throw new HttpsError('not-found', 'due-not-found');
  const groupId = String(due.get('groupId'));
  await requireDuesManager(groupId, actor.uid, actor.superAdmin);
  const group = await db().collection(Collections.groups).doc(groupId).get();
  if (!tellsFamilies(group.data())) return 0;
  const today = todayOf(group, nowMs);
  const people = await peopleOf(groupId, await owedShares(groupId, dueId));
  people.delete(actor.uid);
  // On the team, and joined: someone invited who hasn't signed in yet has
  // no phone to reach.
  if (people.size) {
    const uids = [...people.keys()];
    const members = await db().getAll(
      ...uids.map((uid) => db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid))),
    );
    members.forEach((m, i) => {
      if (!m.exists || m.get('pending') === true) people.delete(uids[i]);
    });
  }
  if (!people.size) return 0;
  // Once a day, however many tap at once: the first to mark it sends.
  await db().runTransaction(async (tx) => {
    const fresh = await tx.get(due.ref);
    if (!fresh.exists) throw new HttpsError('not-found', 'due-not-found');
    if (fresh.get('remindedOn') === today) throw new HttpsError('failed-precondition', 'already-reminded');
    tx.update(due.ref, { remindedOn: today });
  });
  await tell({
    notice: 'reminder',
    group,
    dueId,
    due: noticeDue(due),
    people,
    today,
    dedupeKey: `due_${dueId}_remind_${today}`,
  });
  return people.size;
}

/** The field on a due that keeps the date each hourly notice was sent for, so it goes once for that date. */
const SENT_FOR = { soon: 'soonNoticeFor', pastDue: 'pastDueNoticeFor' } as const;

/**
 * Which notice a due dated [dueOn] is owed on [today] (#231): 'soon' on the
 * first day it reads Due soon, 'pastDue' on the first it reads Past due, by
 * the days super admins set for the tags (#176; 0 days before never says
 * Due soon), else null. That one day only: a due that was already past
 * either when this shipped, or when the server was down all day, is never
 * told of late, so nobody gets a pile of old ones.
 */
export function noticeOwed(
  dueOn: string,
  today: string,
  days: { soonDays: number; pastDueDays: number },
): 'soon' | 'pastDue' | null {
  if (days.soonDays > 0 && dueOn === addDays(today, days.soonDays)) return 'soon';
  if (dueOn === addDays(today, -days.pastDueDays)) return 'pastDue';
  return null;
}

/** What one hourly run did. */
export interface DueNoticesResult {
  soon: number;
  pastDue: number;
}

/**
 * The hourly run (#231): each due whose first day of Due soon or Past due
 * is today where its team is, from 9 AM there ([Limits.dueNoticeFromHour]).
 * A run that was missed is made up by the next, until 9 PM
 * ([Limits.dueNoticeUntilHour]). It asks for the few dates that are "today"
 * somewhere, so it reads only dues with one of those dates. One due failing
 * doesn't stop the rest, and it starts no new ones after four minutes: the
 * next hour's run has them.
 */
export async function sendDueNotices(nowMs = Date.now()): Promise<DueNoticesResult> {
  const startedAt = Date.now();
  const days = await readDueTagDays();
  const utcToday = dateInZone(nowMs, 'UTC');
  // The world's clocks show yesterday's, today's and tomorrow's date.
  const dates = new Set(
    [-1, 0, 1].flatMap((shift) => {
      const today = addDays(utcToday, shift);
      return [...(days.soonDays > 0 ? [addDays(today, days.soonDays)] : []), addDays(today, -days.pastDueDays)];
    }),
  );
  const dues = await db().collection(Collections.dues).where('dueOn', 'in', [...dates]).get();
  const did: DueNoticesResult = { soon: 0, pastDue: 0 };
  const groups = new Map<string, DocumentSnapshot>();
  for (const due of dues.docs) {
    if (Date.now() - startedAt > RUN_FOR_MS) {
      logger.warn('due_notices_left_for_next_hour', { dues: dues.size, ...did });
      break;
    }
    try {
      const groupId = String(due.get('groupId'));
      const group = groups.get(groupId) ?? (await db().collection(Collections.groups).doc(groupId).get());
      groups.set(groupId, group);
      const sent = await sendDueNotice(due, group, days, nowMs);
      if (sent) did[sent]++;
    } catch (e) {
      logger.error('due_notice_failed', { dueId: due.id, notice: 'hourly', error: String(e) });
    }
  }
  if (did.soon || did.pastDue) logger.info('due_notices', { ...did });
  return did;
}

/**
 * One due's part of the hourly run. Whoever was told of it in the last day
 * is left out, since two at once say nothing new: a share added since then
 * had its own notification, and a due an admin sent a reminder for today is
 * done. Marked on the due before it's sent, for the date it was for, so it
 * goes once; a due moved to a later date is told of again for that one.
 * Returns the notice it sent, or null.
 */
async function sendDueNotice(
  due: QueryDocumentSnapshot,
  group: DocumentSnapshot,
  days: { soonDays: number; pastDueDays: number },
  nowMs: number,
): Promise<'soon' | 'pastDue' | null> {
  if (!tellsFamilies(group.data())) return null;
  const hour = hourInZone(nowMs, knownZone(group.get('timeZone')));
  if (hour < Limits.dueNoticeFromHour || hour >= Limits.dueNoticeUntilHour) return null;
  const today = todayOf(group, nowMs);
  const dueOn = String(due.get('dueOn'));
  const notice = noticeOwed(dueOn, today, days);
  if (!notice || due.get(SENT_FOR[notice]) === dueOn) return null;
  const shares = (await owedShares(group.id, due.id)).filter((s) => s.createTime.toMillis() <= nowMs - DAY_MS);
  const people = due.get('remindedOn') === today ? new Map<string, Whose>() : await peopleOf(group.id, shares);
  // Marked with nobody to tell too, so the day's later runs read no more.
  const claimed = await db().runTransaction(async (tx) => {
    const fresh = await tx.get(due.ref);
    if (!fresh.exists || fresh.get('dueOn') !== dueOn || fresh.get(SENT_FOR[notice]) === dueOn) return false;
    tx.update(due.ref, { [SENT_FOR[notice]]: dueOn });
    return true;
  });
  if (!claimed || !people.size) return null;
  await tell({
    notice,
    group,
    dueId: due.id,
    due: noticeDue(due),
    people,
    today,
    dedupeKey: `due_${due.id}_${notice}_${dueOn}`,
  });
  return notice;
}
