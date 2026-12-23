// Pester mode (SPEC SCHED-16, ARCH §6.4, D119; #202, the owner 2026-12-20:
// "it sends daily emails, notifications and chat reminders to those who
// havent RSVP'd daily when a certain threshold of number of days from the
// event happens. also, it sends hourly pushes within a certain threshold
// of hours before an event"). A team whose plan has it (#201, #205;
// Premium as the app ships) turns it on in
// Admin settings and picks the days and the hours. An hourly job reads
// the teams with it on and, for each event still taking answers:
//
// - once a day, from that many days before the event, at the hour the
//   event starts in the team's time zone (#207, the owner 2026-12-21:
//   "the daily pester notification should be at the time of day that the
//   event is scheduled for, instead of 9am. so if an event is friday at
//   6pm then the reminder for 2 days before should go out on wednesday at
//   6pm."): a reminder card in the chat, a push and a notification-center
//   line to everyone who hasn't answered;
// - every hour, from that many hours before a timed event, up to 24
//   (#207, the owner 2026-12-21: "Pester mode's hourly notifications and
//   emails should be able to start up to 24 hours before an event with no
//   alerts going out between 9pm and 8am."): a push;
// - and with either, an email to each of them naming every event of the
//   team the run reminded them of, one an hour at most.
//
// Nothing goes out before 8 AM or from 9 PM there. Everything stops for a
// person the moment they answer, and each person's own notification
// settings decide what reaches them, the email included.
import { FieldPath, FieldValue, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { questionOf } from '../answers/page.js';
import { answerLinkId, answerUrl, newAnswerToken, rsvpEmailAudience, type AskedPlayer } from '../answers/service.js';
import { afterHiddenChange, hiddenFields, hidesPastReminders, type HiddenChange } from '../chat/service.js';
import { readEmailBlocks } from '../email/blocklist.js';
import { bulkLimitOf, dailyEmailBudget, emailBudgetDocId } from '../email/budget.js';
import { sendEmail } from '../email/service.js';
import { pesterEmail, type PesterEvent } from '../email/templates.js';
import { appUrl } from '../links/service.js';
import { canReceive, chunk, levelAllowsPush, memberSettingsOf, prefAllowsPush, trySend } from '../notify/service.js';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { rateLimitDocId } from '../shared/rate_limit.js';
import { pesterOf, type PesterSettings } from '../teams/service.js';
import { readPlans, teamPlanSettings, type Plans } from '../teams/plans.js';
import { dateInZone, knownZone, zoneOffsetMs } from './recurrence.js';
import {
  eventAudience,
  eventCardText,
  eventRoute,
  eventView,
  locationLabel,
  postEventCard,
  reminderHideAt,
  unansweredBody,
  whenLabel,
  type EventView,
} from './service.js';
import { closedToMembers } from '../teams/status.js';

const HOUR_MS = 3_600_000;
const DAY_MS = 86_400_000;

/** Who an answer link from a Pester email was made by: nobody, the job. */
export const PESTER_ACTOR = 'pester';

/**
 * The most events of one team a run reads: the soonest, which are the ones
 * that matter. Every run reads the team's days ahead, since any hour can be
 * some event's daily one (#207), so there's room for a busy week.
 */
export const PESTER_EVENTS_MAX = 50;

/** The hour clocks in [timeZone] show at [ms], 0 to 23. */
export function hourInZone(ms: number, timeZone: string): number {
  return new Date(ms + zoneOffsetMs(ms, timeZone)).getUTCHours();
}

/** Whole days from [from] to [to], both 'YYYY-MM-DD': 1 from today to tomorrow. */
function daysBetween(from: string, to: string): number {
  const day = (date: string) => {
    const [y, m, d] = date.split('-').map(Number);
    return Date.UTC(y, m - 1, d) / DAY_MS;
  };
  return day(to) - day(from);
}

/**
 * Whether Pester mode sends anything at [nowMs] in [timeZone] (#202): not
 * before 8 AM or from 9 PM there, so nobody's phone goes off at night. The
 * app has no quiet hours of its own.
 */
export function pesterAwake(nowMs: number, timeZone: string): boolean {
  const hour = hourInZone(nowMs, timeZone);
  return hour >= Limits.pesterFromHour && hour < Limits.pesterUntilHour;
}

/**
 * The hour an event's daily reminders go at (#207), in the team's
 * [timeZone]: the hour it starts at there, so a Friday 6:30 PM game's are
 * at 6 PM on the days before. One that starts in the quiet hours has them
 * at the nearest hour that isn't: 8 AM for a 7 AM game, 8 PM for a 10 PM
 * one. An all-day event, which has no time, has them at 9 AM
 * ([Limits.pesterDailyHour]), as every event did before #207.
 */
export function pesterDailyHourOf(e: EventView, timeZone: string): number {
  if (e.allDay) return Limits.pesterDailyHour;
  const hour = hourInZone(e.startMs, timeZone);
  return Math.min(Math.max(hour, Limits.pesterFromHour), Limits.pesterUntilHour - 1);
}

/**
 * What Pester mode owes an event at [nowMs] (#202), in the team's
 * [timeZone]: 'daily' at the event's hour ([pesterDailyHourOf]) on each of
 * the team's days before it, counted by the calendar there (so 2 days
 * before a Friday game is Wednesday and Thursday; #207); else 'hourly'
 * when a timed event starts within the team's hours; else null. The day of
 * the event has no daily one, since its hour is the event's own: the
 * hourly ones have that day. Never for a canceled event, one that has
 * started (an all-day event starts at its midnight), or at night
 * ([pesterAwake]). The daily one is the hour's too, so an event is never
 * owed both at once.
 */
export function pesterDue(
  e: EventView,
  timeZone: string,
  settings: Pick<PesterSettings, 'days' | 'hours'>,
  nowMs: number,
): 'daily' | 'hourly' | null {
  if (e.canceled || e.startMs <= nowMs || !pesterAwake(nowMs, timeZone)) return null;
  const day = e.allDay && e.startDate ? e.startDate : dateInZone(e.startMs, timeZone);
  const away = daysBetween(dateInZone(nowMs, timeZone), day);
  const dailyHour = hourInZone(nowMs, timeZone) === pesterDailyHourOf(e, timeZone);
  if (dailyHour && away >= 1 && away <= settings.days) return 'daily';
  if (!e.allDay && e.startMs - nowMs <= settings.hours * HOUR_MS) return 'hourly';
  return null;
}

/**
 * Whether an event still takes answers at [nowMs]: RSVPs on, and before
 * its deadline, as "Only people who haven't RSVP'd" asks of a reminder
 * posted by hand (SCHED-8).
 */
export function takesAnswers(event: DocumentData, nowMs: number): boolean {
  const deadline: unknown = event.rsvpDeadline;
  const deadlineMs = deadline instanceof Timestamp ? deadline.toMillis() : 0;
  return event.rsvpEnabled !== false && !(deadlineMs && deadlineMs <= nowMs);
}

/** The chat card Pester mode posts for an event on [date] ('YYYY-MM-DD'), which is also the day's push's key: one a day. */
export function pesterDailyKey(eventId: string, date: string): string {
  return `${eventId}_pester_${date}`;
}

/** An hourly push's key: one an hour for an event. */
export function pesterHourlyKey(eventId: string, nowMs: number): string {
  return `${eventId}_pesterh_${Math.floor(nowMs / HOUR_MS)}`;
}

/**
 * How many more emails Pester mode may send today (#202): it stops at
 * [Limits.pesterEmailBulkPercent] of the day's bulk emails ([bulkLimit],
 * 63 of prod's 90, so 44), counting every email sent so far today
 * ([sentToday]), so invites and "added to team" notes keep room after it.
 */
export function pesterEmailRoom(bulkLimit: number, sentToday: number): number {
  return Math.max(0, Math.floor((bulkLimit * Limits.pesterEmailBulkPercent) / 100) - sentToday);
}

/**
 * Who of [want] gets this hour's email (#202, #207): nobody already
 * emailed by Pester mode since [sinceMs], the hour's start ([lastEmailed]
 * has when each person was last emailed today), and no more than the room
 * left in the team's RSVP emails a day ([max], its plan's, 15 as the app
 * ships, #205; [used.team] has those sent, which "Email people who haven't
 * RSVP'd" counts toward too) and in [used.room] ([pesterEmailRoom]). When
 * there isn't room for everyone, whoever has waited longest goes first:
 * those not emailed yet today, then the ones emailed earliest, else in the
 * order given, so the same few don't get every email of the day.
 */
export function planPesterEmails(
  want: string[],
  lastEmailed: ReadonlyMap<string, number>,
  sinceMs: number,
  used: { team: number; room: number },
  max: number = Limits.rsvpEmailsPerTeamPerDay,
): { send: string[]; skipped: number } {
  const last = (uid: string) => lastEmailed.get(uid) ?? -1;
  const due = want
    .filter((uid) => last(uid) < sinceMs)
    .map((uid, i) => ({ uid, i }))
    .sort((a, b) => last(a.uid) - last(b.uid) || a.i - b.i)
    .map(({ uid }) => uid);
  const room = Math.max(0, Math.min(max - used.team, used.room));
  const send = due.slice(0, room);
  return { send, skipped: due.length - send.length };
}

/** What one run, or one team's part of it, did. */
export interface PesterResult {
  /** Teams with Pester mode on that were looked at. */
  teams: number;
  /** Reminder cards posted in chats. */
  cards: number;
  /** Daily reminders sent: a push and a notification-center line each. */
  daily: number;
  /** Hourly reminders sent: a push each. */
  hourly: number;
  /** People emailed. */
  emails: number;
  /** People not emailed because today's email limits were reached. */
  emailsSkipped: number;
}

const nothing = (): PesterResult => ({ teams: 0, cards: 0, daily: 0, hourly: 0, emails: 0, emailsSkipped: 0 });

/** An event Pester mode is reminding people of this hour, daily or hourly. */
interface RemindedEvent {
  id: string;
  data: DocumentData;
  view: EventView;
}

/**
 * The hourly run (#202): every team with Pester mode on, up to
 * [Limits.pesterTeamsMax], each on its own, so one team failing doesn't
 * stop the rest. Sending is safe to repeat: the cards, the pushes and the
 * emails each have a key for the day or the hour.
 */
export async function runPester(nowMs = Date.now()): Promise<PesterResult> {
  const teams = await db().collection(Collections.groups).where('pesterMode', '==', true).limit(Limits.pesterTeamsMax).get();
  // What each plan has (#205), read once for the run.
  const { plans } = await readPlans();
  const total = nothing();
  for (const team of teams.docs) {
    try {
      const did = await pesterTeam(team, nowMs, plans);
      for (const key of Object.keys(total) as (keyof PesterResult)[]) total[key] += did[key];
    } catch (e) {
      logger.error('pester_team_failed', { groupId: team.id, error: String(e) });
    }
  }
  if (total.cards || total.daily || total.hourly || total.emails || total.emailsSkipped) logger.info('pester', { ...total });
  return total;
}

/**
 * One team's reminders for this hour (#202). Nothing for a team whose
 * plan no longer has Pester mode in [plans] (#205), a basic group, or one
 * that's archived, suspended or being deleted, and nothing at night in
 * its zone.
 */
export async function pesterTeam(
  team: FirebaseFirestore.DocumentSnapshot,
  nowMs: number,
  plans: Plans,
): Promise<PesterResult> {
  const did = nothing();
  const group = team.data();
  const settings = pesterOf(group, plans);
  if (!group || !settings.on) return did;
  // Nothing for a team that's read-only, closed to its people (suspended,
  // or archived by a super admin, #203), or being deleted.
  if (group.archivedAt != null || closedToMembers(group) || group.deletingAt != null) return did;
  const zone = knownZone(group.timeZone);
  if (!pesterAwake(nowMs, zone)) return did;
  did.teams = 1;

  // The events ahead that could be owed anything: within the days and the
  // rest of the last day, since any hour can be one of their daily hours
  // (#207). The hours, at most 24, are always inside that.
  const until = nowMs + (settings.days + 1) * DAY_MS;
  const events = await db()
    .collection(Collections.events)
    .where('groupId', '==', team.id)
    .where('startAt', '>', Timestamp.fromMillis(nowMs))
    .where('startAt', '<=', Timestamp.fromMillis(until))
    .orderBy('startAt')
    .limit(PESTER_EVENTS_MAX)
    .get();
  const teamName = String(group.name ?? '');
  const today = dateInZone(nowMs, zone);
  const reminded: RemindedEvent[] = [];
  for (const doc of events.docs) {
    const data = doc.data();
    const view = eventView(data);
    const due = pesterDue(view, zone, settings, nowMs);
    if (!due || !takesAnswers(data, nowMs)) continue;
    // Whoever hasn't answered, as a reminder posted by hand for them
    // finds them (SCHED-8): the people linked to a player with no answer,
    // and the coaches who answer for themselves and haven't (#199).
    const audience = await eventAudience(team.id, doc.id, 'unanswered');
    if (!audience.size) continue;
    const push = (dedupeKey: string, pushOnly: boolean) =>
      trySend({
        kind: 'eventReminder',
        groupId: team.id,
        recipients: { uids: [...audience.keys()] },
        actor: null,
        target: { type: 'event', id: doc.id },
        route: eventRoute(team.id, doc.id),
        params: { title: view.title },
        body: (uid: string) => unansweredBody(view, nowMs, audience.get(uid) ?? []),
        dedupeKey,
        teamName,
        ...(pushOnly ? { pushOnly: true } : {}),
      });
    if (due === 'hourly') {
      await push(pesterHourlyKey(doc.id, nowMs), true);
      did.hourly++;
    } else {
      if (await postPesterCard(team, doc.id, data, view, today)) did.cards++;
      await push(pesterDailyKey(doc.id, today), false);
      did.daily++;
    }
    // Daily or hourly, it's in this hour's email (#207).
    reminded.push({ id: doc.id, data, view });
  }
  if (reminded.length) {
    const emails = await sendPesterEmails(team, reminded, today, nowMs, teamPlanSettings(group, plans).rsvpEmailsPerDay);
    did.emails = emails.sent;
    did.emailsSkipped = emails.skipped;
  }
  return did;
}

/**
 * Today's reminder card for an event in the team's chat (#202): the
 * event's card again, marked as a reminder and as Pester mode's, from
 * whoever made the event, or the team's owner when they've left. Its ID
 * is the day's ([pesterDailyKey]), so a run that's repeated posts nothing
 * twice. Yesterday's card for the same event then hides, the way past
 * reminders do (#190), so the chat has one reminder for an event, not one
 * a day; a team that turned Hide past event reminders off keeps them all.
 * Returns whether a card was posted.
 */
async function postPesterCard(
  team: FirebaseFirestore.DocumentSnapshot,
  eventId: string,
  event: DocumentData,
  view: EventView,
  today: string,
): Promise<boolean> {
  const messageId = pesterDailyKey(eventId, today);
  const creator = typeof event.createdBy === 'string' ? event.createdBy : '';
  const stillHere = creator
    ? (await db().collection(Collections.groupMembers).doc(groupMemberId(team.id, creator)).get()).exists
    : false;
  const posted = await postEventCard({
    messageId,
    groupId: team.id,
    authorId: stillHere ? creator : String(team.get('ownerId') ?? creator),
    text: eventCardText(view),
    eventId,
    seriesId: null,
    reminder: true,
    pester: true,
    hideAt: reminderHideAt(view.endMs),
  });
  if (!hidesPastReminders(team.data())) return posted;
  const cards = await db().collection(Collections.messages).where('eventId', '==', eventId).get();
  const earlier = cards.docs.filter(
    (d) => d.id !== messageId && d.get('pester') === true && d.get('hidden') !== true && !d.get('deletedAt'),
  );
  if (!earlier.length) return posted;
  const batch = db().batch();
  const hidden: HiddenChange[] = [];
  for (const d of earlier) {
    batch.update(d.ref, hiddenFields(null));
    const data: Record<string, unknown> = { ...d.data(), hidden: true };
    delete data.hideAt;
    hidden.push({ id: d.id, createdAt: d.get('createdAt'), data });
  }
  await batch.commit();
  await afterHiddenChange(team.id, hidden, true);
  return posted;
}

/**
 * This hour's email for each person who hasn't answered (#202, #207): one
 * for the team, naming every event it reminded people of this hour, daily
 * or hourly, that they still owe an answer for, soonest first, each with
 * an answer link for each of their players (SCHED-14). Emails are about
 * players, as the ones an admin sends are. Nobody who turned the team's
 * notifications off, muted it, or turned their Reminders switch off gets
 * one, nor a disabled account, or one with no address or a blocked one
 * (#215). Each person at most
 * once an hour for a team, and within today's limits ([planPesterEmails]):
 * the people left out are counted and logged, never reported as failures,
 * and the next hour's run starts with them.
 */
async function sendPesterEmails(
  team: FirebaseFirestore.DocumentSnapshot,
  events: RemindedEvent[],
  today: string,
  nowMs: number,
  maxPerDay: number,
): Promise<{ sent: number; skipped: number }> {
  const groupId = team.id;
  // Each person's events, soonest first, with the players they answer for.
  const asked = new Map<string, { event: RemindedEvent; players: AskedPlayer[] }[]>();
  for (const event of events) {
    const { people } = await rsvpEmailAudience(groupId, event.id, '');
    for (const [uid, players] of people) asked.set(uid, [...(asked.get(uid) ?? []), { event, players }]);
  }
  if (!asked.size) return { sent: 0, skipped: 0 };
  const uids = [...asked.keys()];
  const [users, members] = await Promise.all([
    db().getAll(...uids.map((uid) => db().collection(Collections.users).doc(uid))),
    db().getAll(...uids.map((uid) => db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)))),
  ]);
  const isBlocked = await readEmailBlocks();
  const reachable = users.filter((u, i) => {
    const profile = u.data();
    const email: unknown = u.get('email');
    return (
      u.exists &&
      canReceive(profile) &&
      typeof email === 'string' &&
      email !== '' &&
      !isBlocked(email) &&
      members[i].exists &&
      levelAllowsPush('eventReminder', memberSettingsOf(u.id, members[i].data()), nowMs) &&
      prefAllowsPush('eventReminder', profile?.notificationPrefs as Record<string, unknown> | undefined)
    );
  });
  if (!reachable.length) return { sent: 0, skipped: 0 };

  // When each person was last emailed today, the team's count for the day,
  // and the day's one email budget (#47), read and written together so two
  // runs can't both email someone.
  const now = new Date(nowMs);
  const limits = db().collection(Collections.rateLimits);
  const logRef = limits.doc(`${groupId}_pesterEmail_${today}`);
  const teamRef = limits.doc(rateLimitDocId({ key: groupId, action: 'rsvpEmail', max: 0 }, now));
  const budgetRef = limits.doc(emailBudgetDocId(now));
  const bulkLimit = bulkLimitOf(await dailyEmailBudget());
  const expiresAt = Timestamp.fromMillis(nowMs + Limits.rateLimitTtlDays * DAY_MS);
  const { send, skipped } = await db().runTransaction(async (tx) => {
    const [log, counter, budget] = await Promise.all([tx.get(logRef), tx.get(teamRef), tx.get(budgetRef)]);
    const count = (s: FirebaseFirestore.DocumentSnapshot) => (s.get('count') as number | undefined) ?? 0;
    const emailed = (log.get('emailed') as Record<string, unknown> | undefined) ?? {};
    const plan = planPesterEmails(
      reachable.map((u) => u.id),
      // A time of each person's last email (#207); anything else counts as
      // one at the day's start, so it's never sent twice in an hour.
      new Map(Object.entries(emailed).map(([uid, t]) => [uid, t instanceof Timestamp ? t.toMillis() : 0])),
      Math.floor(nowMs / HOUR_MS) * HOUR_MS,
      // The emulators count no emails, so their room never runs out.
      {
        team: count(counter),
        room: process.env.FUNCTIONS_EMULATOR === 'true' ? Infinity : pesterEmailRoom(bulkLimit, count(budget)),
      },
      maxPerDay,
    );
    if (plan.send.length) {
      tx.set(
        logRef,
        { emailed: Object.fromEntries(plan.send.map((uid) => [uid, Timestamp.fromMillis(nowMs)])), expiresAt },
        { merge: true },
      );
      tx.set(teamRef, { count: FieldValue.increment(plan.send.length), expiresAt }, { merge: true });
    }
    return plan;
  });
  if (skipped) logger.warn('pester_emails_skipped', { groupId, skipped });
  if (!send.length) return { sent: 0, skipped };

  const sending = new Set(send);
  const recipients = reachable.filter((u) => sending.has(u.id));
  const allowMaybe = team.get('settings.allowMaybe') !== false;
  const teamName = String(team.get('name') ?? '').trim();
  const links: { ref: FirebaseFirestore.DocumentReference; data: DocumentData }[] = [];
  const emails = recipients.map((u) =>
    pesterEmail({
      to: String(u.get('email')),
      team: teamName,
      events: asked.get(u.id)!.map(({ event, players }): PesterEvent => {
        // A link of their own for each event, good until it starts or its
        // deadline passes, as an admin's email has them.
        const token = newAnswerToken();
        const deadline: unknown = event.data.rsvpDeadline;
        const deadlineMs = deadline instanceof Timestamp ? deadline.toMillis() : 0;
        links.push({
          ref: db().collection(Collections.answerLinks).doc(answerLinkId(token)),
          data: {
            uid: u.id,
            groupId,
            eventId: event.id,
            participants: players.map((p) => ({ id: p.id, name: p.name, self: p.self })),
            expiresAt: Timestamp.fromMillis(deadlineMs ? Math.min(deadlineMs, event.view.startMs) : event.view.startMs),
            createdBy: PESTER_ACTOR,
            createdAt: FieldValue.serverTimestamp(),
          },
        });
        return {
          title: event.view.title,
          when: whenLabel(event.view),
          place: locationLabel(event.view.location),
          // Each player on their own, with their own buttons (PLAYER-11).
          asks: players.map((p, i) => {
            const at = players.length > 1 ? i : undefined;
            return {
              question: questionOf(p),
              going: answerUrl(token, 'going', at),
              maybe: allowMaybe ? answerUrl(token, 'maybe', at) : null,
              notGoing: answerUrl(token, 'not_going', at),
            };
          }),
          eventUrl: appUrl(eventRoute(groupId, event.id)),
        };
      }),
    }),
  );
  // Emails that never went out don't count: those people can be emailed
  // by the next run, and the team's count gets them back.
  const giveBack = async (failed: string[]) => {
    if (!failed.length) return;
    const forgotten = failed.flatMap((uid) => [new FieldPath('emailed', uid), FieldValue.delete()]);
    await Promise.all([
      logRef.update(forgotten[0] as FieldPath, forgotten[1], ...forgotten.slice(2)),
      teamRef.set({ count: FieldValue.increment(-failed.length), expiresAt }, { merge: true }),
    ]).catch((e: unknown) => logger.error('pester_email_give_back_failed', { groupId, error: String(e) }));
  };
  try {
    for (const part of chunk(links, 400)) {
      const batch = db().batch();
      for (const link of part) batch.set(link.ref, link.data);
      await batch.commit();
    }
  } catch (e) {
    await giveBack(send);
    throw e;
  }
  const failed: string[] = [];
  for (const [i, email] of emails.entries()) {
    const about = {
      uid: recipients[i].id,
      name: (recipients[i].get('displayName') as string | undefined) ?? null,
      groupId,
      teamName,
    };
    // The emulators log emails instead of sending them; that counts as sent.
    const sent =
      (await sendEmail(email, 'rsvpReminder', about).catch(() => false)) || process.env.FUNCTIONS_EMULATOR === 'true';
    if (!sent) failed.push(recipients[i].id);
  }
  await giveBack(failed);
  return { sent: recipients.length - failed.length, skipped };
}
