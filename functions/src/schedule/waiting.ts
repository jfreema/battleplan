// How many answers each person has waiting (#228, NOTIF-12): the number on
// BattlePlan's icon on an iPhone. The server works it out, since the icon
// has to be right while the app is closed: it rides on the pushes about
// events, goes out alone when an answer, an event or the clock changes it,
// and the app asks for it when it's opened.
import { Timestamp, type DocumentData, type DocumentReference, type DocumentSnapshot } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import {
  canReceive,
  chunk,
  levelAllowsPush,
  memberSettingsOf,
  prefAllowsPush,
  sendIconNumbers,
  type Profile,
} from '../notify/service.js';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';
import { rsvpId } from '../shared/ids.js';
import { isReadOnly, TEAM_ROLES } from '../shared/roles.js';
import { closedToMembers } from '../teams/status.js';
import { askedCoaches, asksCoaches, isCoach, takesAnswers } from './answerers.js';

const MINUTE_MS = 60_000;
const DAY_MS = 86_400_000;
const WINDOW_MS = Limits.answersWaitingDays * DAY_MS;

/** The most events of one team a count reads: a week of the busiest has fewer. */
const EVENTS_MAX = 50;

function msOf(v: unknown): number {
  return v instanceof Timestamp ? v.toMillis() : 0;
}

/**
 * Whether an answer to event [d] is waited for at [nowMs]: it starts in
 * the next week, isn't canceled, and still takes answers. An event further
 * off isn't counted, or a new season would put 30 on everyone's icon.
 */
export function awaitsAnswers(d: DocumentData | undefined, nowMs: number): boolean {
  if (!d || d.canceledAt) return false;
  const startMs = msOf(d.startAt);
  return startMs > nowMs && startMs <= nowMs + WINDOW_MS && takesAnswers(d, nowMs);
}

/** getAll with a field mask, in runs of 100, by path; a run of none reads nothing. */
async function readAll(refs: DocumentReference[], fields: string[]): Promise<Map<string, DocumentSnapshot>> {
  const unique = [...new Map(refs.map((r) => [r.path, r])).values()];
  const out = new Map<string, DocumentSnapshot>();
  for (const part of chunk(unique, 100)) {
    for (const s of await db().getAll(...part, { fieldMask: fields })) out.set(s.ref.path, s);
  }
  return out;
}

/** Every document of [collection] about one of [uids]. */
async function aboutPeople(collection: string, uids: string[], fields: string[]): Promise<DocumentData[]> {
  const snaps = await Promise.all(
    chunk(uids, 30).map((part) => db().collection(collection).where('uid', 'in', part).select(...fields).get()),
  );
  return snaps.flatMap((s) => s.docs.map((d) => d.data()));
}

/**
 * How many answers each of [uids] has waiting: one for each event and each
 * person they answer for on it (PLAYER-6) with no answer yet. That's their
 * active players on a team, and themselves in a group or as a coach the
 * team asks (#199). Someone else's answer for the same player counts for
 * everyone. It asks for nothing they wouldn't be reminded of: not on a
 * team they're read-only on (#218), have muted or turned off (NOTIF-3), or
 * that's archived or closed, and nothing at all with Reminders off
 * (NOTIF-4) or a disabled account. Everyone in [uids] is in the result.
 *
 * Each thing is read once for all of them. For one parent of two on one
 * team with three events in the week, it's about 16 reads.
 */
export async function answersWaitingFor(uids: string[], nowMs = Date.now()): Promise<Map<string, number>> {
  const counts = new Map(uids.map((uid) => [uid, 0]));
  const people = [...counts.keys()];
  if (!people.length) return counts;
  const at = (collection: string, id: string) => db().collection(collection).doc(id);

  const [profiles, memberships] = await Promise.all([
    readAll(people.map((uid) => at(Collections.users, uid)), ['status', 'notificationPrefs']),
    aboutPeople(Collections.groupMembers, people, [
      'uid', 'groupId', 'role', 'coach', 'readOnly', 'notificationLevel', 'mutedUntil',
    ]),
  ]);
  const reminded = memberships.filter((m) => {
    const profile = profiles.get(at(Collections.users, String(m.uid)).path)?.data() as Profile | undefined;
    return (
      TEAM_ROLES.includes(String(m.role)) &&
      !isReadOnly(m) &&
      canReceive(profile) &&
      prefAllowsPush('eventReminder', profile?.notificationPrefs) &&
      levelAllowsPush('eventReminder', memberSettingsOf(String(m.uid), m), nowMs)
    );
  });
  if (!reminded.length) return counts;

  const [groups, links] = await Promise.all([
    readAll(reminded.map((m) => at(Collections.groups, String(m.groupId))), [
      'kind', 'archivedAt', 'suspendedAt', 'hiddenAt', 'coachesRsvp', 'coachesRsvpSince',
    ]),
    aboutPeople(Collections.playerGuardians, [...new Set(reminded.map((m) => String(m.uid)))], [
      'uid', 'groupId', 'playerId', 'relation',
    ]),
  ]);
  const players = await readAll(links.map((l) => at(Collections.players, String(l.playerId))), ['groupId', 'status']);

  // Who each person answers for on each team: IDs of players, or their own.
  const asked: { uid: string; groupId: string; participants: string[] }[] = [];
  const coachesSince = new Map<string, number>();
  for (const m of reminded) {
    const uid = String(m.uid);
    const groupId = String(m.groupId);
    const group = groups.get(at(Collections.groups, groupId).path)?.data();
    if (!group || group.archivedAt != null || closedToMembers(group)) continue;
    if (group.kind === 'group') {
      asked.push({ uid, groupId, participants: [uid] });
      continue;
    }
    const mine = links
      .filter((l) => l.uid === uid && l.groupId === groupId)
      .map((l) => ({ uid, playerId: String(l.playerId), relation: String(l.relation) }));
    const active = new Set(
      mine
        .map((l) => l.playerId)
        .filter((id) => {
          const p = players.get(at(Collections.players, id).path)?.data();
          return p?.groupId === groupId && p.status !== 'pending';
        }),
    );
    const participants = [...active];
    if (asksCoaches(group) && askedCoaches([{ uid, coach: isCoach(m) }], mine, active).has(uid)) {
      participants.push(uid);
      coachesSince.set(groupId, msOf(group.coachesRsvpSince));
    }
    if (participants.length) asked.push({ uid, groupId, participants });
  }

  // The week's events of the teams someone answers on.
  const events = new Map<string, string[]>();
  await Promise.all(
    [...new Set(asked.map((a) => a.groupId))].map(async (groupId) => {
      const snap = await db()
        .collection(Collections.events)
        .where('groupId', '==', groupId)
        .where('startAt', '>', Timestamp.fromMillis(nowMs))
        .where('startAt', '<=', Timestamp.fromMillis(nowMs + WINDOW_MS))
        .orderBy('startAt')
        .select('startAt', 'canceledAt', 'rsvpEnabled', 'rsvpDeadline')
        .limit(EVENTS_MAX)
        .get();
      events.set(groupId, snap.docs.filter((d) => awaitsAnswers(d.data(), nowMs)).map((d) => d.id));
    }),
  );

  const open = asked.flatMap((a) =>
    (events.get(a.groupId) ?? []).flatMap((eventId) =>
      a.participants.map((id) => ({ ...a, id, ref: at(Collections.rsvps, rsvpId(eventId, id)) })),
    ),
  );
  const answers = await readAll(open.map((o) => o.ref), ['updatedAt']);
  for (const o of open) {
    const answer = answers.get(o.ref.path);
    // A coach's own answer from before the team asked its coaches doesn't
    // count (statusesOf); one with no time yet does.
    const since = o.id === o.uid ? (coachesSince.get(o.groupId) ?? 0) : 0;
    const answered = answer?.exists && (msOf(answer.get('updatedAt')) || Infinity) >= since;
    if (!answered) counts.set(o.uid, (counts.get(o.uid) ?? 0) + 1);
  }
  return counts;
}

// ---- When the number changes ---------------------------------------------------------

/** Never throws: what changed the number is done already. */
async function quietly(what: string, work: () => Promise<number>): Promise<number> {
  try {
    return await work();
  } catch (e) {
    logger.warn('icon_numbers_failed', { what, error: String(e) });
    return 0;
  }
}

/** Everyone on [groupIds]. */
async function membersOf(groupIds: string[]): Promise<string[]> {
  const snaps = await Promise.all(
    chunk([...new Set(groupIds)], 30).map((part) =>
      db().collection(Collections.groupMembers).where('groupId', 'in', part).select('uid').get(),
    ),
  );
  return [...new Set(snaps.flatMap((s) => s.docs.map((d) => String(d.get('uid')))))];
}

/**
 * rsvps written → the number for everyone who answers for that person: a
 * parent's answer takes it off the other parent's icon too. Only when an
 * answer came or went, on an event inside the week; Going to Maybe changes
 * nobody's. A coach's own is looked at either way, since a new answer can
 * replace one from before the team asked its coaches (#199).
 */
export async function iconNumbersAfterAnswer(
  before: DocumentData | undefined,
  after: DocumentData | undefined,
  nowMs = Date.now(),
): Promise<number> {
  const r = after ?? before;
  if (!r) return 0;
  const own = r.participantType === 'member';
  if (before && after && !own) return 0;
  const startMs = msOf(r.eventStartAt);
  if (startMs <= nowMs || startMs > nowMs + WINDOW_MS) return 0;
  return quietly('answer', async () => {
    const id = String(r.participantId ?? '');
    if (!id) return 0;
    // An event deleted takes its answers with it, one write each: its own
    // deletion has put the numbers right.
    if (!after && !(await db().collection(Collections.events).doc(String(r.eventId)).get()).exists) return 0;
    const uids = own
      ? [id]
      : (await db().collection(Collections.playerGuardians).where('playerId', '==', id).select('uid').get()).docs.map(
          (d) => String(d.get('uid')),
        );
    return sendIconNumbers(uids, answersWaitingFor);
  });
}

/**
 * events written → the number for the team, when the event starts or stops
 * waiting for answers: added, moved into or out of the week, canceled,
 * deleted, or its RSVPs turned on or off. A series' events each come here
 * too, and only the ones inside the week do anything.
 */
export async function iconNumbersAfterEvent(
  before: DocumentData | undefined,
  after: DocumentData | undefined,
  nowMs = Date.now(),
): Promise<number> {
  if (awaitsAnswers(before, nowMs) === awaitsAnswers(after, nowMs)) return 0;
  return quietly('event', async () =>
    sendIconNumbers(await membersOf([String((after ?? before)!.groupId)]), answersWaitingFor),
  );
}

/** How far back a tick looks: its five minutes, and one more for a late start. */
const TICK_MS = 6 * MINUTE_MS;

/**
 * The tick's part: the number for the teams of events that just started,
 * just passed their deadline, or just came inside the week, since nobody
 * writes anything when they do. Three queries that usually find nothing. A
 * tick that's missed leaves a number as it was until the next change, or
 * until the app is opened.
 */
export async function iconNumbersByTheClock(nowMs = Date.now()): Promise<number> {
  const passed = async (field: 'startAt' | 'rsvpDeadline', atMs: number) =>
    (
      await db()
        .collection(Collections.events)
        .where(field, '>', Timestamp.fromMillis(atMs - TICK_MS))
        .where(field, '<=', Timestamp.fromMillis(atMs))
        .select('groupId', 'canceledAt', 'rsvpEnabled')
        .get()
    ).docs
      .filter((d) => !d.get('canceledAt') && d.get('rsvpEnabled') !== false)
      .map((d) => String(d.get('groupId')));
  const groupIds = (
    await Promise.all([passed('startAt', nowMs), passed('rsvpDeadline', nowMs), passed('startAt', nowMs + WINDOW_MS)])
  ).flat();
  if (!groupIds.length) return 0;
  return sendIconNumbers(await membersOf(groupIds), answersWaitingFor);
}
