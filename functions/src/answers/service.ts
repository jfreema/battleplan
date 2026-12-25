// Answering from an email (SPEC SCHED-14, ARCH §6.15, D67): an admin's
// "Email people who haven't RSVP'd" emails everyone linked to a player
// with no answer, with a link for each answer for each of their players
// (PLAYER-11); the link opens a page where Send records it. A link is a secret for one person, one event, and the
// players it names, kept hashed in `answerLinks`.
import { createHash, randomBytes } from 'node:crypto';
import { FieldPath, FieldValue, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { readEmailBlocks } from '../email/blocklist.js';
import { bulkLimitOf, dailyEmailBudget, emailBudgetDocId } from '../email/budget.js';
import { sendEmail } from '../email/service.js';
import { rsvpReminderEmail } from '../email/templates.js';
import { appUrl, linkHost } from '../links/service.js';
import { clearAnsweredEvent } from '../notify/service.js';
import { eventRoute, eventView, locationLabel, noteTextOf, whenLabel } from '../schedule/service.js';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';
import { groupMemberId, rsvpId } from '../shared/ids.js';
import { consumeRateLimit, rateLimitDocId } from '../shared/rate_limit.js';
import { isReadOnly, readOnlyRefusal, requireOpenTeam } from '../shared/roles.js';
import {
  answeredPage,
  answerFormPage,
  answerProblemPage,
  questionOf,
  type AnswerFor,
  type AnswerRow,
  type AnswerStatus,
  type EventLines,
} from './page.js';
import { readPlans, teamPlanSettings } from '../teams/plans.js';
import { closedToMembers } from '../teams/status.js';

const STATUSES: readonly AnswerStatus[] = ['going', 'maybe', 'not_going'];

/** A link's secret: 32 random bytes in base64url (43 characters). */
export function newAnswerToken(): string {
  return randomBytes(32).toString('base64url');
}

/** Where a token's link is kept: its SHA-256, so the database alone can't answer for anyone. */
export function answerLinkId(token: string): string {
  return createHash('sha256').update(token).digest('hex');
}

/** The token in an answer page's path: /a/<token>, or /<token> when called directly. */
export function answerToken(path: string): string | null {
  const match = /^\/(?:a\/)?([A-Za-z0-9_-]{43})\/?$/.exec(path);
  return match ? match[1] : null;
}

/**
 * The answer page for [token], picking [status] for the player at [player]
 * in the link's list, or for its one player when it names one.
 */
export function answerUrl(token: string, status: AnswerStatus, player?: number): string {
  return `https://${linkHost()}/a/${token}?s=${status}${player === undefined ? '' : `&p=${player}`}`;
}

function msOf(v: unknown): number {
  return v instanceof Timestamp ? v.toMillis() : 0;
}

/** The first word of a name, as the roster labels players (PLAYER-8). */
function firstName(name: string): string {
  return name.trim().split(/\s+/)[0] || name;
}

/** A player an email asks about. */
export interface AskedPlayer extends AnswerFor {
  id: string;
}

/**
 * Who to email for [eventId]: everyone linked to an active player with no
 * answer yet (the player, when they're a member, and their guardians),
 * each with those players, the self player first. [excludeUid], the person
 * sending, answers in the app. The team's read-only members (#218) aren't
 * asked, since they can't answer; a player linked to nobody else stays
 * [open], with nobody to email.
 */
export async function rsvpEmailAudience(
  groupId: string,
  eventId: string,
  excludeUid: string,
): Promise<{ people: Map<string, AskedPlayer[]>; open: number }> {
  const [players, links, rsvps, readOnly] = await Promise.all([
    db().collection(Collections.players).where('groupId', '==', groupId).select('displayName', 'status').get(),
    db().collection(Collections.playerGuardians).where('groupId', '==', groupId).select('uid', 'playerId', 'relation').get(),
    db().collection(Collections.rsvps).where('eventId', '==', eventId).select('participantId').get(),
    db()
      .collection(Collections.groupMembers)
      .where('groupId', '==', groupId)
      .where('readOnly', '==', true)
      .select('uid', 'role', 'readOnly')
      .get(),
  ]);
  const cantAnswer = new Set(readOnly.docs.filter((d) => isReadOnly(d.data())).map((d) => String(d.get('uid'))));
  const answered = new Set(rsvps.docs.map((d) => String(d.get('participantId'))));
  const open = new Map(
    players.docs
      .filter((d) => d.get('status') !== 'pending' && !answered.has(d.id))
      .map((d) => [d.id, firstName(String(d.get('displayName') ?? ''))]),
  );
  const people = new Map<string, AskedPlayer[]>();
  for (const l of links.docs) {
    const playerId = String(l.get('playerId'));
    const uid = String(l.get('uid'));
    const name = open.get(playerId);
    if (name === undefined || uid === excludeUid || cantAnswer.has(uid)) continue;
    people.set(uid, [...(people.get(uid) ?? []), { id: playerId, name, self: l.get('relation') === 'self' }]);
  }
  for (const list of people.values()) {
    list.sort((a, b) => Number(b.self) - Number(a.self) || a.name.localeCompare(b.name));
  }
  return { people, open: open.size };
}

export interface RsvpEmailResult {
  /** People emailed (or who would be, for a dry run). */
  people: number;
  /** Players with no answer that someone was emailed about. */
  players: number;
  /** Players with no answer and nobody linked to email. */
  unreachable: number;
  /** Emails the provider refused. */
  failed: number;
  /** People left out by today's email limits, to email another day. */
  skipped: number;
}

const DAY_MS = 86_400_000;

/**
 * Who [want] can email now (SCHED-14): each person at most once a week per
 * event ([emailedAt] is when each was last emailed about it), and within
 * today's limits: [max] RSVP emails a team (its plan's, 15 as the app
 * ships, #205), and the bulk room left in the
 * day's one email budget ([bulkLeft], #47), which keeps the rest for setup
 * and account emails. Throws `emailed-this-week` when everyone was emailed
 * in the last week, and `email-limit` when today's are used up. [recent] is
 * [emailedAt] without the times more than a week old.
 */
export function planRsvpEmails(
  want: string[],
  emailedAt: Record<string, number>,
  used: { team: number; bulkLeft: number },
  nowMs: number,
  max: number = Limits.rsvpEmailsPerTeamPerDay,
): { send: string[]; skipped: number; recent: Record<string, number> } {
  const recent = Object.fromEntries(
    Object.entries(emailedAt).filter(([, at]) => nowMs - at < Limits.rsvpEmailRepeatDays * DAY_MS),
  );
  const due = want.filter((uid) => !(uid in recent));
  if (want.length && !due.length) throw new HttpsError('resource-exhausted', 'emailed-this-week');
  const room = Math.max(0, Math.min(max - used.team, used.bulkLeft));
  if (due.length && !room) throw new HttpsError('resource-exhausted', 'email-limit');
  const send = due.slice(0, room);
  return { send, skipped: due.length - send.length, recent };
}

/**
 * "Email people who haven't RSVP'd" (SCHED-14): team admins and the
 * event's creator, on an event that takes RSVPs, isn't canceled, hasn't
 * started, and is before its deadline; each person once a week per event,
 * within today's limits ([planRsvpEmails]). Each person gets one email
 * that asks about each of their players on their own (PLAYER-11), with a
 * link for each answer that works until the event starts or its deadline
 * passes. [dryRun] counts
 * without sending, for the app's question.
 */
export async function emailRsvpReminder(
  eventId: string,
  caller: { uid: string; superAdmin: boolean },
  dryRun: boolean,
  nowMs = Date.now(),
): Promise<RsvpEmailResult> {
  const snap = await db().collection(Collections.events).doc(eventId).get();
  if (!snap.exists) throw new HttpsError('not-found', 'event-not-found');
  const data = snap.data()!;
  const groupId = String(data.groupId);
  const team = await requireOpenTeam(groupId, caller.superAdmin);
  const member = await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, caller.uid)).get();
  const role = member.exists ? String(member.get('role')) : '';
  const isAdmin = caller.superAdmin || role === 'owner' || role === 'admin';
  if (!isAdmin && !(member.exists && data.createdBy === caller.uid)) {
    throw new HttpsError('permission-denied', 'Only team admins can email people.');
  }
  // The event's creator, made read-only since (#218), emails nobody.
  if (!isAdmin && isReadOnly(member.data())) throw readOnlyRefusal();
  const view = eventView(data);
  const deadlineMs = msOf(data.rsvpDeadline);
  if (data.rsvpEnabled === false) throw new HttpsError('failed-precondition', 'no-rsvps');
  if (view.canceled) throw new HttpsError('failed-precondition', 'event-canceled');
  if (view.startMs <= nowMs) throw new HttpsError('failed-precondition', 'event-started');
  if (deadlineMs && deadlineMs <= nowMs) throw new HttpsError('failed-precondition', 'deadline-passed');

  const { people, open } = await rsvpEmailAudience(groupId, eventId, caller.uid);
  const users = people.size
    ? await db().getAll(...[...people.keys()].map((uid) => db().collection(Collections.users).doc(uid)))
    : [];
  // A blocked address (#215) can't be emailed any more than a missing one.
  const isBlocked = await readEmailBlocks();
  const reachable = users
    .filter((u) => u.exists && u.get('status') !== 'disabled' && typeof u.get('email') === 'string' && u.get('email'))
    .filter((u) => !isBlocked(String(u.get('email'))))
    .slice(0, Limits.rsvpEmailPeopleMax);
  const asked = new Set(reachable.flatMap((u) => people.get(u.id)!.map((p) => p.id)));
  if (!reachable.length) return { people: 0, players: 0, unreachable: open, failed: 0, skipped: 0 };

  // When each person was last emailed about this event, today's count for
  // the team, and the day's one email budget (#47): its bulk room is what
  // RSVP emails may use. Each email counts toward the budget as it goes
  // (sendEmail), so the plan only reads it.
  const now = new Date(nowMs);
  const limits = db().collection(Collections.rateLimits);
  const logRef = limits.doc(`${eventId}_eventRsvpEmail_week`);
  const teamRef = limits.doc(rateLimitDocId({ key: groupId, action: 'rsvpEmail', max: 0 }, now));
  const budgetRef = limits.doc(emailBudgetDocId(now));
  const bulkLimit = bulkLimitOf(await dailyEmailBudget());
  // The team's RSVP emails a day are its plan's (#205).
  const maxPerDay = teamPlanSettings(team.data(), (await readPlans()).plans).rsvpEmailsPerDay;
  type Get = (ref: FirebaseFirestore.DocumentReference) => Promise<FirebaseFirestore.DocumentSnapshot>;
  const plan = async (get: Get) => {
    const [log, team, budget] = await Promise.all([get(logRef), get(teamRef), get(budgetRef)]);
    const count = (s: FirebaseFirestore.DocumentSnapshot) => (s.get('count') as number | undefined) ?? 0;
    const emailedAt = Object.fromEntries(
      Object.entries((log.get('emailedAt') as Record<string, unknown> | undefined) ?? {}).map(([uid, at]) => [uid, msOf(at)]),
    );
    // A week's record from before per-person times (one start for everyone)
    // counts each person from that start, so nobody is emailed twice.
    const firstAtMs = msOf(log.get('firstAt'));
    for (const uid of (log.get('emailed') as string[] | undefined) ?? []) emailedAt[uid] ??= firstAtMs;
    return planRsvpEmails(
      reachable.map((u) => u.id),
      emailedAt,
      // The emulators count no emails, so their room never runs out.
      {
        team: count(team),
        bulkLeft: process.env.FUNCTIONS_EMULATOR === 'true' ? Infinity : Math.max(0, bulkLimit - count(budget)),
      },
      nowMs,
      maxPerDay,
    );
  };
  const counted = (n: number) => ({
    count: FieldValue.increment(n),
    expiresAt: Timestamp.fromMillis(nowMs + Limits.rateLimitTtlDays * DAY_MS),
  });
  const { send, skipped } = dryRun
    ? await plan((ref) => ref.get())
    : await db().runTransaction(async (tx) => {
        const p = await plan((ref) => tx.get(ref));
        tx.set(teamRef, counted(p.send.length), { merge: true });
        const emailedAt = { ...p.recent, ...Object.fromEntries(p.send.map((uid) => [uid, nowMs])) };
        tx.set(logRef, {
          emailedAt: Object.fromEntries(Object.entries(emailedAt).map(([uid, at]) => [uid, Timestamp.fromMillis(at)])),
          expiresAt: Timestamp.fromMillis(nowMs + Limits.rsvpEmailRepeatDays * DAY_MS),
        });
        return p;
      });
  // Emails that never went out don't count: those people can be emailed
  // again, and today's limits get them back.
  const giveBack = async (uids: string[]) => {
    if (!uids.length) return;
    const forgotten = uids.flatMap((uid) => [new FieldPath('emailedAt', uid), FieldValue.delete()]);
    await Promise.all([
      logRef.update(forgotten[0] as FieldPath, forgotten[1], ...forgotten.slice(2)),
      teamRef.set(counted(-uids.length), { merge: true }),
    ]).catch((e: unknown) => logger.error('rsvp_email_give_back_failed', { eventId, error: String(e) }));
  };
  const sending = new Set(send);
  const recipients = reachable.filter((u) => sending.has(u.id));
  const players = new Set(recipients.flatMap((u) => people.get(u.id)!.map((p) => p.id))).size;
  const result: RsvpEmailResult = { people: recipients.length, players, unreachable: open - asked.size, failed: 0, skipped };
  if (dryRun) return result;

  const expiresAt = Timestamp.fromMillis(deadlineMs ? Math.min(deadlineMs, view.startMs) : view.startMs);
  const allowMaybe = team.get('settings.allowMaybe') !== false;
  const eventUrl = appUrl(eventRoute(groupId, eventId));
  const place = locationLabel(view.location);
  const when = whenLabel(view);
  const sentBy = String(member.get('displayName') ?? '').trim();
  const teamName = String(team.get('name') ?? '').trim();

  const batch = db().batch();
  const emails = recipients.map((u) => {
    const token = newAnswerToken();
    const asking = people.get(u.id)!;
    batch.set(db().collection(Collections.answerLinks).doc(answerLinkId(token)), {
      uid: u.id,
      groupId,
      eventId,
      participants: asking.map((p) => ({ id: p.id, name: p.name, self: p.self })),
      expiresAt,
      createdBy: caller.uid,
      createdAt: FieldValue.serverTimestamp(),
    });
    return rsvpReminderEmail({
      to: String(u.get('email')),
      team: teamName,
      title: view.title,
      when,
      place,
      // Each player on their own, with their own buttons (PLAYER-11).
      asks: asking.map((p, i) => {
        const at = asking.length > 1 ? i : undefined;
        return {
          question: questionOf(p),
          going: answerUrl(token, 'going', at),
          maybe: allowMaybe ? answerUrl(token, 'maybe', at) : null,
          notGoing: answerUrl(token, 'not_going', at),
        };
      }),
      sentBy,
      eventUrl,
    });
  });
  try {
    await batch.commit();
  } catch (e) {
    await giveBack(send);
    throw e;
  }
  const failed: string[] = [];
  for (const [i, email] of emails.entries()) {
    // The emulators log emails instead of sending them; that counts as sent.
    // A send that throws (the network) is a failure too, given back below.
    const about = {
      uid: recipients[i].id,
      name: (recipients[i].get('displayName') as string | undefined) ?? null,
      groupId,
      teamName,
      byUid: caller.uid,
      byName: sentBy,
    };
    const sent =
      (await sendEmail(email, 'rsvpReminder', about).catch(() => false)) || process.env.FUNCTIONS_EMULATOR === 'true';
    if (!sent) failed.push(recipients[i].id);
  }
  result.failed = failed.length;
  await giveBack(failed);
  logger.info('rsvp_email_sent', { eventId, people: result.people, failed: result.failed, skipped });
  return result;
}

// ---- The answer page ----------------------------------------------------------------

export interface PageResponse {
  status: number;
  html: string;
}

function problem(status: number, heading: string, body: string, url = appUrl('/'), label = 'Open BattlePlan'): PageResponse {
  return { status, html: answerProblemPage({ heading, body, url, label }) };
}

/**
 * The answer page at [path] (GET shows the form, POST records the answers
 * from [form]): the link must still exist and be in time, the event must
 * take answers, and the person must still be linked to each player, and not
 * have been made read-only since (#218; the link writes past the rules). Each
 * player is answered on their own (PLAYER-11): `status-<i>` and `note-<i>`
 * for the player at i in the link's list, and a player given no answer is
 * left as they were. The answers are written as theirs, like answers in the
 * app (SCHED-5).
 */
export async function answerPage(
  path: string,
  method: string,
  query: Record<string, unknown>,
  form: Record<string, unknown>,
  nowMs = Date.now(),
): Promise<PageResponse> {
  const token = answerToken(path);
  const linkId = token ? answerLinkId(token) : null;
  const link = linkId ? await db().collection(Collections.answerLinks).doc(linkId).get() : null;
  if (!link?.exists) return problem(404, "This link doesn't work anymore", 'Open BattlePlan to RSVP.');

  const groupId = String(link.get('groupId'));
  const eventId = String(link.get('eventId'));
  const uid = String(link.get('uid'));
  const eventUrl = appUrl(eventRoute(groupId, eventId));
  const tooLate = () =>
    problem(410, "It's too late to answer here", 'The event has started or RSVPs are closed.', eventUrl, 'Open in BattlePlan');

  const [event, team, user, member] = await db().getAll(
    db().collection(Collections.events).doc(eventId),
    db().collection(Collections.groups).doc(groupId),
    db().collection(Collections.users).doc(uid),
    db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)),
  );
  // A team closed to its people (suspended, or archived by a super admin,
  // #203) takes no answers, as a read-only one doesn't.
  if (!event.exists || !team.exists || team.get('archivedAt') != null || closedToMembers(team.data())) {
    return problem(410, "This event isn't taking answers", 'Open BattlePlan to see your schedule.');
  }
  if (!user.exists || user.get('status') === 'disabled') {
    return problem(404, "This link doesn't work anymore", 'Open BattlePlan to RSVP.');
  }
  if (isReadOnly(member.data())) {
    return problem(403, "You can't RSVP on this team", "You're read-only there. Ask a team admin to answer.", eventUrl, 'Open in BattlePlan');
  }
  const data = event.data() as DocumentData;
  const view = eventView(data);
  if (view.canceled) return problem(410, 'This event was canceled', "There's nothing to answer.", eventUrl, 'Open in BattlePlan');
  const deadlineMs = msOf(data.rsvpDeadline);
  if (data.rsvpEnabled === false || nowMs >= msOf(link.get('expiresAt')) || nowMs >= view.startMs || (deadlineMs && nowMs >= deadlineMs)) {
    return tooLate();
  }

  // Only the players the person is still linked to.
  const asked = (link.get('participants') as AskedPlayer[] | undefined) ?? [];
  const checks = asked.length
    ? await db().getAll(
        ...asked.flatMap((p) => [
          db().collection(Collections.players).doc(p.id),
          db().collection(Collections.playerGuardians).doc(groupMemberId(p.id, uid)),
        ]),
      )
    : [];
  const people = asked.filter((p, i) => {
    const player = checks[2 * i];
    const linked = checks[2 * i + 1];
    return player.exists && player.get('groupId') === groupId && player.get('status') !== 'pending' && linked.exists;
  });
  if (!people.length) {
    return problem(403, "You can't answer for them anymore", 'Open BattlePlan to see who you answer for.', eventUrl, 'Open in BattlePlan');
  }

  const allowMaybe = team.get('settings.allowMaybe') !== false;
  const allowed = STATUSES.filter((s) => allowMaybe || s !== 'maybe');
  const lines: EventLines = {
    team: String(team.get('name') ?? ''),
    title: view.title,
    when: [whenLabel(view), locationLabel(view.location)].filter(Boolean).join(' · '),
  };
  const rowOf = (p: AskedPlayer, picked: AnswerStatus | null, note: string): AnswerRow => ({
    person: p,
    index: asked.indexOf(p),
    picked,
    note,
  });
  const showForm = (rows: AnswerRow[], status = 200, error?: string): PageResponse => ({
    status,
    html: answerFormPage({
      event: lines,
      rows,
      allowMaybe,
      answeringAs: String(user.get('displayName') ?? '').trim() || 'you',
      eventUrl,
      error,
    }),
  });

  const askedFor = (value: unknown): AnswerStatus | null =>
    typeof value === 'string' && (allowed as string[]).includes(value) ? (value as AnswerStatus) : null;
  // Each player's saved answer, and their note (#198): its own record, or
  // one still on the answer from before notes moved there.
  const [saved, savedNotes] = await Promise.all([
    db().getAll(...people.map((p) => db().collection(Collections.rsvps).doc(rsvpId(eventId, p.id)))),
    db().getAll(...people.map((p) => db().collection(Collections.rsvpNotes).doc(rsvpId(eventId, p.id)))),
  ]);
  const savedNote = (i: number) => noteTextOf(savedNotes[i].get('note')) || noteTextOf(saved[i].get('note'));
  if (method !== 'POST') {
    // The answer tapped in the email is picked for its player (`p`), or for
    // the one player a link names.
    const tapped = askedFor(query.s);
    const tappedAt = query.p === undefined ? null : typeof query.p === 'string' && /^\d+$/.test(query.p) ? Number(query.p) : -1;
    return showForm(
      people.map((p, i) => {
        const mine = tappedAt === null ? people.length === 1 : tappedAt === asked.indexOf(p);
        return rowOf(p, (mine ? tapped : null) ?? askedFor(saved[i].get('status')), savedNote(i));
      }),
    );
  }

  const noteOf = (i: number) => {
    const value = form[`note-${i}`];
    return typeof value === 'string' ? value.trim().slice(0, Limits.rsvpNoteMax) : '';
  };
  const answers: { player: AskedPlayer; status: AnswerStatus; note: string }[] = [];
  let refused = false;
  for (const p of people) {
    const i = asked.indexOf(p);
    const value = form[`status-${i}`];
    if (value === undefined || value === '') continue;
    const status = askedFor(value);
    if (status) answers.push({ player: p, status, note: noteOf(i) });
    else refused = true;
  }
  if (refused || !answers.length) {
    return showForm(
      people.map((p) => {
        const i = asked.indexOf(p);
        return rowOf(p, askedFor(form[`status-${i}`]), noteOf(i));
      }),
      400,
      people.length === 1 ? 'Pick an answer, then Send.' : 'Pick an answer for at least one of them, then Send.',
    );
  }
  try {
    await consumeRateLimit(linkId!.slice(0, 32), 'answerLink', Limits.answerLinkTriesPerHour, 'hour');
  } catch {
    return problem(429, 'Too many tries', 'Wait a bit and try again.', eventUrl, 'Open in BattlePlan');
  }
  // Each answer, and its note in its own record (#198) when it changed, in
  // one batch: a coach's alert for a late Can't go (#197) carries it.
  const batch = db().batch();
  for (const { player: p, status, note } of answers) {
    const player = checks[2 * asked.indexOf(p)];
    const id = rsvpId(eventId, p.id);
    batch.set(db().collection(Collections.rsvps).doc(id), {
      eventId,
      groupId,
      participantType: 'player',
      participantId: p.id,
      participantName: String(player.get('displayName') ?? p.name).slice(0, 60),
      eventStartAt: data.startAt,
      status,
      note: '',
      guests: 0,
      respondedBy: uid,
      updatedAt: FieldValue.serverTimestamp(),
    });
    const noteRef = db().collection(Collections.rsvpNotes).doc(id);
    const before = savedNote(people.indexOf(p));
    if (!note) {
      // Emptied: the note goes. One still on the answer goes with the write above.
      if (before) batch.delete(noteRef);
    } else if (note !== before || !savedNotes[people.indexOf(p)].exists) {
      batch.set(noteRef, {
        eventId,
        groupId,
        participantType: 'player',
        participantId: p.id,
        note,
        updatedBy: uid,
        updatedAt: FieldValue.serverTimestamp(),
        eventStartAt: data.startAt,
      });
    }
  }
  await batch.commit();
  // Answered, so "Emma hasn't RSVP'd yet" isn't news in their bell (#222).
  await clearAnsweredEvent(uid, eventId);
  return {
    status: 200,
    html: answeredPage({
      event: lines,
      answers: answers.map((a) => ({ person: a.player, status: a.status })),
      changeUrl: `/a/${token}`,
      eventUrl,
    }),
  };
}
