// Pester mode on the server (SPEC SCHED-16, #202): the hourly job's daily
// reminders at each event's own hour (a card in the chat, a push and a
// notification-center line; #207) and its hourly pushes, up to 24 hours
// before, each with an email an hour at most, to whoever hasn't RSVP'd,
// on a team on Premium (#201) that turned it on. Runs against the
// Firestore emulator with FCM and email faked:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import type { Email } from '../../src/email/service.js';
import { pester } from '../../src/ops/jobs.js';
import { wallTimeToMs } from '../../src/schedule/recurrence.js';
import { pesterTeam, runPester } from '../../src/schedule/pester.js';
import { plansOf } from '../../src/teams/plans.js';
import { db } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';

// FCM stand-in: records every push it's handed.
const fcm = vi.hoisted(() => ({ sent: [] as { token: string; body: string }[] }));
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({
    sendEach: async (messages: { token: string; notification?: { body?: string } }[]) => {
      for (const m of messages) fcm.sent.push({ token: m.token, body: m.notification?.body ?? '' });
      return { responses: messages.map(() => ({ success: true })), successCount: messages.length, failureCount: 0 };
    },
  }),
}));

// Email stand-in: records every email instead of sending it.
const mail = vi.hoisted(() => ({ sent: [] as Email[] }));
vi.mock('../../src/email/service.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/email/service.js')>()),
  sendEmail: async (email: Email) => {
    mail.sent.push(email);
    return true;
  },
}));

const G = 'thunder';
const CHI = 'America/Chicago';
const HOUR = 3_600_000;
// A Monday in winter, so the times below are clear of any clock change.
const MONDAY = '2027-01-11';
/** [time] on [date] in Chicago. */
const at = (date: string, time: string) => wallTimeToMs(date, time, CHI);
// The events below are mostly at 6 PM, so their daily reminders are at 6 PM (#207).
const sixMonday = at(MONDAY, '18:00');

async function person(uid: string, extra: object = {}, member: object = {}): Promise<void> {
  await db().collection(Collections.users).doc(uid).set({
    displayName: uid, status: 'active', notificationPrefs: {}, email: `${uid}@example.com`, ...extra,
  });
  await db().collection(Collections.groupMembers).doc(groupMemberId(G, uid)).set({
    groupId: G, uid, role: 'member', displayName: uid[0].toUpperCase() + uid.slice(1), photoPath: null,
    notificationLevel: 'all', ...member,
  });
  await db().collection(Collections.devices).doc(`dev-${uid}`).set({
    uid, token: `tok-${uid}`, platform: 'ios', appVersion: '1.5.15', updatedAt: Timestamp.now(),
  });
}

async function player(id: string, name: string, links: [string, 'self' | 'guardian'][]): Promise<void> {
  await db().collection(Collections.players).doc(id).set({ groupId: G, displayName: name, status: 'active' });
  for (const [uid, relation] of links) {
    await db().collection(Collections.playerGuardians).doc(`${id}_${uid}`).set({ groupId: G, playerId: id, uid, relation });
  }
}

async function event(id: string, startMs: number, extra: object = {}): Promise<void> {
  await db().collection(Collections.events).doc(id).set({
    groupId: G, title: 'Practice', type: 'practice', allDay: false, timeZone: CHI,
    startAt: Timestamp.fromMillis(startMs), endAt: Timestamp.fromMillis(startMs + 1.5 * HOUR),
    location: { name: 'Riverside Park', address: '' }, rsvpEnabled: true, reminderOffsets: [], createdBy: 'coach',
    canceledAt: null, ...extra,
  });
}

async function answer(eventId: string, playerId: string, status = 'going'): Promise<void> {
  await db().collection(Collections.rsvps).doc(`${eventId}_${playerId}`).set({
    eventId, groupId: G, participantType: 'player', participantId: playerId, status, respondedBy: 'x',
    updatedAt: Timestamp.now(),
  });
}

const team = async () => (await db().collection(Collections.groups).doc(G).get());
// Every plan as it ships (#205): Pester mode on Premium alone.
const run = async (nowMs: number) => pesterTeam(await team(), nowMs, plansOf(undefined));
const cards = async () =>
  (await db().collection(Collections.messages).where('type', '==', 'event').get()).docs.sort((a, b) => a.id.localeCompare(b.id));
/** Who has a center item for [key], sorted. */
async function centerFor(key: string): Promise<string[]> {
  const snap = await db().collection(Collections.notifications).get();
  return snap.docs.filter((d) => d.id === `${key}_${d.get('uid')}`).map((d) => d.get('uid') as string).sort();
}
const body = async (key: string, uid: string) =>
  String((await db().collection(Collections.notifications).doc(`${key}_${uid}`).get()).get('body'));
const pushedTo = () => [...new Set(fcm.sent.map((p) => p.token.replace('tok-', '')))].sort();

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

// Thunder is on Premium with Pester mode on (3 days, 3 hours). Emma's
// parents are maria and dan; Liam is a member himself (liam) with his
// mother kim; Ava is a pending player. coach made the events and owns the
// team.
beforeEach(async () => {
  const project = process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  fcm.sent.length = 0;
  mail.sent.length = 0;
  await db().collection(Collections.groups).doc(G).set({
    name: 'Thunder', kind: 'team', timeZone: CHI, ownerId: 'coach', plan: 'premium', pesterMode: true,
    settings: { allowMaybe: true }, archivedAt: null, suspendedAt: null,
  });
  await person('coach', {}, { role: 'owner', coach: true });
  for (const uid of ['maria', 'dan', 'liam', 'kim']) await person(uid);
  await player('emma', 'Emma Stone', [['maria', 'guardian'], ['dan', 'guardian']]);
  await player('liam', 'Liam Ross', [['liam', 'self'], ['kim', 'guardian']]);
  await db().collection(Collections.players).doc('ava').set({ groupId: G, displayName: 'Ava', status: 'pending' });
});

describe('the daily reminder (#202)', () => {
  it("at the event's hour, posts a card, and sends a push, a center line and one email to each person who hasn't answered", async () => {
    await event('e1', at('2027-01-13', '18:00'));
    await answer('e1', 'liam');
    const did = await run(sixMonday);
    expect(did).toMatchObject({ teams: 1, cards: 1, daily: 1, hourly: 0, emails: 2, emailsSkipped: 0 });
    const [card] = await cards();
    expect(card.id).toBe('e1_pester_2027-01-11');
    expect(card.data()).toMatchObject({ type: 'event', eventId: 'e1', reminder: true, pester: true, authorId: 'coach' });
    expect(card.get('hideAt')).toBeInstanceOf(Timestamp);
    // Emma's parents, not Liam's family, who answered.
    const key = 'e1_pester_2027-01-11';
    expect(await centerFor(key)).toEqual(['dan', 'maria']);
    expect(await body(key, 'maria')).toBe("Emma hasn't RSVP'd yet: Practice on Wed, Jan 13 at 6:00 PM · Riverside Park");
    expect(pushedTo()).toEqual(['dan', 'maria']);
    expect(mail.sent.map((m) => m.to).sort()).toEqual(['dan@example.com', 'maria@example.com']);
    expect(mail.sent[0].subject).toBe('Thunder: RSVP for Practice, Wed, Jan 13 at 6:00 PM');
    expect(mail.sent[0].text).toContain('Is Emma going?');
    // Each email's links answer for the right person and event.
    const links = await db().collection(Collections.answerLinks).get();
    expect(links.docs.map((d) => [d.get('uid'), d.get('eventId'), d.get('participants')[0].id]).sort()).toEqual([
      ['dan', 'e1', 'emma'],
      ['maria', 'e1', 'emma'],
    ]);
    expect(links.docs[0].get('createdBy')).toBe('pester');
    expect(links.docs[0].get('expiresAt').toMillis()).toBe(at('2027-01-13', '18:00'));
  });

  it('emails nobody at a blocked address (#215), who still get the push and the center line', async () => {
    await db().doc('config/blockedEmails').set({ entries: [{ pattern: 'dan@example.com', by: 'root', at: Timestamp.now() }] });
    await event('e1', at('2027-01-13', '18:00'));
    await answer('e1', 'liam');
    expect(await run(sixMonday)).toMatchObject({ emails: 1, emailsSkipped: 0 });
    expect(mail.sent.map((m) => m.to)).toEqual(['maria@example.com']);
    expect(pushedTo()).toEqual(['dan', 'maria']);
  });

  it('runs again in the same hour without sending anything twice', async () => {
    await event('e1', at('2027-01-13', '18:00'));
    await run(sixMonday);
    const again = await run(sixMonday + 20 * 60_000);
    expect(again).toMatchObject({ cards: 0, emails: 0 });
    expect(await cards()).toHaveLength(1);
    expect(mail.sent).toHaveLength(4);
    expect(fcm.sent).toHaveLength(4);
  });

  it("starts the team days before the event, by the calendar in its zone, at the event's hour", async () => {
    await event('thu', at('2027-01-14', '23:00'));
    await event('fri', at('2027-01-15', '06:00'));
    await event('today', at(MONDAY, '18:00'));
    // A 6 AM game's are at 8 AM, the first hour that isn't quiet, and an
    // 11 PM one's at 8 PM, the last; none is on the game's own day.
    for (const time of ['08:00', '09:00', '15:00', '18:00', '20:00']) await run(at(MONDAY, time));
    expect((await cards()).map((c) => c.id)).toEqual(['thu_pester_2027-01-11']);
    // Five days: Friday too, at 8 the next morning, and Thursday's at 8 PM.
    await db().collection(Collections.groups).doc(G).update({ pesterDays: 5 });
    await run(at('2027-01-12', '08:00'));
    await run(at('2027-01-12', '20:00'));
    expect((await cards()).map((c) => c.id).sort()).toEqual([
      'fri_pester_2027-01-12', 'thu_pester_2027-01-11', 'thu_pester_2027-01-12',
    ]);
  });

  it("one email names every event the person owes an answer for, and the next day's card hides the last", async () => {
    await event('e1', at('2027-01-13', '18:00'));
    await event('e2', at('2027-01-14', '18:00'), { title: 'Game', type: 'game' });
    await run(sixMonday);
    const maria = mail.sent.filter((m) => m.to === 'maria@example.com');
    expect(maria).toHaveLength(1);
    expect(maria[0].subject).toBe('Thunder: 2 events need your RSVP');
    expect(maria[0].text.indexOf('Practice')).toBeLessThan(maria[0].text.indexOf('Game'));
    // Tuesday: a new card for each, and Monday's hide.
    mail.sent.length = 0;
    await run(at('2027-01-12', '18:00'));
    const all = await cards();
    expect(all.filter((c) => c.get('hidden') === true).map((c) => c.id).sort()).toEqual([
      'e1_pester_2027-01-11', 'e2_pester_2027-01-11',
    ]);
    expect(all.filter((c) => c.get('hidden') !== true).map((c) => c.id).sort()).toEqual([
      'e1_pester_2027-01-12', 'e2_pester_2027-01-12',
    ]);
    expect(mail.sent.filter((m) => m.to === 'maria@example.com')).toHaveLength(1);
  });

  it("a team with Hide past event reminders off keeps every day's card", async () => {
    await db().collection(Collections.groups).doc(G).update({ hidePastReminders: false });
    await event('e1', at('2027-01-13', '18:00'));
    await run(sixMonday);
    await run(at('2027-01-12', '18:00'));
    expect((await cards()).filter((c) => c.get('hidden') === true)).toEqual([]);
  });

  it("stops for each person as they answer, and sends nothing when everyone has", async () => {
    await event('e1', at('2027-01-14', '18:00'));
    await run(sixMonday);
    await answer('e1', 'emma', 'not_going');
    mail.sent.length = 0;
    fcm.sent.length = 0;
    await run(at('2027-01-12', '18:00'));
    expect(pushedTo()).toEqual(['kim', 'liam']);
    expect(mail.sent.map((m) => m.to).sort()).toEqual(['kim@example.com', 'liam@example.com']);
    await answer('e1', 'liam', 'maybe');
    mail.sent.length = 0;
    fcm.sent.length = 0;
    const did = await run(at('2027-01-13', '18:00'));
    expect(did).toMatchObject({ cards: 0, daily: 0, emails: 0 });
    expect(fcm.sent).toEqual([]);
    expect((await cards()).map((c) => c.id)).not.toContain('e1_pester_2027-01-13');
  });

  it("follows each person's notification settings: a team turned off or muted, Reminders off, a disabled account", async () => {
    await event('e1', at('2027-01-13', '18:00'));
    await db().collection(Collections.groupMembers).doc(groupMemberId(G, 'maria')).update({ notificationLevel: 'none' });
    await db().collection(Collections.groupMembers).doc(groupMemberId(G, 'kim')).update({
      mutedUntil: Timestamp.fromMillis(sixMonday + 24 * HOUR),
    });
    await db().collection(Collections.users).doc('dan').update({ notificationPrefs: { reminders: false } });
    await db().collection(Collections.users).doc('liam').update({ status: 'disabled' });
    await run(sixMonday);
    expect(fcm.sent).toEqual([]);
    expect(mail.sent).toEqual([]);
    // The center keeps the line for the ones who turned pushes off, as every reminder does (NOTIF-3).
    expect(await centerFor('e1_pester_2027-01-11')).toEqual(['dan', 'kim', 'maria']);
  });

  it("asks coaches who RSVP too and haven't answered, in the chat and by push, and emails only about players (#199)", async () => {
    await db().collection(Collections.groups).doc(G).update({ coachesRsvp: true, coachesRsvpSince: Timestamp.fromMillis(0) });
    await event('e1', at('2027-01-13', '18:00'));
    await answer('e1', 'emma');
    await answer('e1', 'liam');
    const did = await run(sixMonday);
    expect(did).toMatchObject({ cards: 1, daily: 1, emails: 0 });
    expect(await centerFor('e1_pester_2027-01-11')).toEqual(['coach']);
    expect(await body('e1_pester_2027-01-11', 'coach')).toMatch(/^You haven't RSVP'd yet: Practice on Wed, Jan 13/);
  });

  it("leaves out events that don't take answers, are past their deadline, canceled or too far off", async () => {
    await event('off', at('2027-01-13', '18:00'), { rsvpEnabled: false });
    await event('closed', at('2027-01-13', '18:00'), { rsvpDeadline: Timestamp.fromMillis(sixMonday - HOUR) });
    await event('gone', at('2027-01-13', '18:00'), { canceledAt: Timestamp.now() });
    await event('far', at('2027-01-20', '18:00'));
    await event('other', at('2027-01-13', '18:00'), { groupId: 'tigers' });
    expect(await run(sixMonday)).toMatchObject({ cards: 0, daily: 0, hourly: 0, emails: 0 });
    expect(await cards()).toEqual([]);
  });

  it("from the team's owner when the event's creator has left", async () => {
    await event('e1', at('2027-01-13', '18:00'), { createdBy: 'gone' });
    await run(sixMonday);
    expect((await cards())[0].get('authorId')).toBe('coach');
  });
});

describe('the hourly reminders (#202, #207)', () => {
  it('within the team hours, a push and an email, with no center line or card, once an hour', async () => {
    await event('e1', at(MONDAY, '18:00'));
    await answer('e1', 'liam');
    for (const time of ['14:00', '15:00', '16:00', '16:30', '17:00']) await run(at(MONDAY, time));
    // 3, 4 and 5 PM: once each; 2 PM is too early and 4:30 is 4 PM's hour.
    expect(fcm.sent.filter((p) => p.token === 'tok-maria')).toHaveLength(3);
    expect(fcm.sent.find((p) => p.token === 'tok-maria')?.body).toBe(
      "Emma hasn't RSVP'd yet: Practice today at 6:00 PM · Riverside Park",
    );
    expect(pushedTo()).toEqual(['dan', 'maria']);
    expect(await cards()).toEqual([]);
    expect((await db().collection(Collections.notifications).get()).empty).toBe(true);
    // An email an hour to each, answer buttons and all (#207).
    expect(mail.sent.filter((m) => m.to === 'maria@example.com')).toHaveLength(3);
    expect(mail.sent.filter((m) => m.to === 'dan@example.com')).toHaveLength(3);
    expect(mail.sent[0].subject).toBe('Thunder: RSVP for Practice, Mon, Jan 11 at 6:00 PM');
    expect(mail.sent[0].text).toContain('Is Emma going?');
  });

  it('follows the team hours, stops at the start, and sends nothing at night', async () => {
    await db().collection(Collections.groups).doc(G).update({ pesterHours: 1 });
    await event('e1', at(MONDAY, '18:00'));
    await run(at(MONDAY, '16:00'));
    expect(fcm.sent).toEqual([]);
    // Emma's two parents, Liam and his mother: nobody has answered.
    await run(at(MONDAY, '17:00'));
    expect(pushedTo()).toEqual(['dan', 'kim', 'liam', 'maria']);
    expect(fcm.sent).toHaveLength(4);
    await run(at(MONDAY, '18:00'));
    expect(fcm.sent).toHaveLength(4);
    // A 7 AM game the next morning, 3 hours: nothing at 4, 5 or 6.
    await db().collection(Collections.groups).doc(G).update({ pesterHours: 3 });
    await event('early', at('2027-01-12', '07:00'));
    fcm.sent.length = 0;
    mail.sent.length = 0;
    for (const time of ['04:00', '05:00', '06:00']) await run(at('2027-01-12', time));
    expect(fcm.sent).toEqual([]);
    expect(mail.sent).toEqual([]);
  });

  it("up to 24 hours before: the day before's at the event's hour, then every hour but 9 PM to 8 AM", async () => {
    await db().collection(Collections.groups).doc(G).update({ pesterDays: 1, pesterHours: 24 });
    await db().collection(Collections.config).doc('app').set({ plans: { premium: { rsvpEmailsPerDay: 100 } } });
    const plans = plansOf((await db().collection(Collections.config).doc('app').get()).data());
    await event('e1', at('2027-01-12', '18:00'));
    await answer('e1', 'liam');
    const sent: Record<string, number> = {};
    for (let ms = at(MONDAY, '17:00'); ms <= at('2027-01-12', '18:00'); ms += HOUR) {
      fcm.sent.length = 0;
      await pesterTeam(await team(), ms, plans);
      sent[new Date(ms).toISOString()] = fcm.sent.filter((p) => p.token === 'tok-maria').length;
    }
    const hoursSent = Object.entries(sent).filter(([, n]) => n > 0).map(([iso]) => Date.parse(iso));
    // Monday at 6 (the daily one), 7 and 8 PM, then Tuesday from 8 AM to 5 PM.
    expect(hoursSent).toEqual([
      ...['18:00', '19:00', '20:00'].map((t) => at(MONDAY, t)),
      ...['08:00', '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00'].map((t) =>
        at('2027-01-12', t),
      ),
    ]);
    expect((await cards()).map((c) => c.id)).toEqual(['e1_pester_2027-01-11']);
    // An email for each of those 13 hours to each of Emma's parents.
    expect(mail.sent.filter((m) => m.to === 'maria@example.com')).toHaveLength(13);
    expect(mail.sent.filter((m) => m.to === 'dan@example.com')).toHaveLength(13);
  });

  it("one email an hour names both a day's reminder and an hour's", async () => {
    await event('e1', at(MONDAY, '20:00'));
    await event('e2', at('2027-01-13', '18:00'), { title: 'Game', type: 'game' });
    const did = await run(sixMonday);
    expect(did).toMatchObject({ cards: 1, daily: 1, hourly: 1 });
    const maria = mail.sent.filter((m) => m.to === 'maria@example.com');
    expect(maria).toHaveLength(1);
    expect(maria[0].subject).toBe('Thunder: 2 events need your RSVP');
    expect(maria[0].text.indexOf('Practice')).toBeLessThan(maria[0].text.indexOf('Game'));
  });
});

describe('which teams Pester mode runs for (#202, #201)', () => {
  it('none but a team on Premium with it on that is open', async () => {
    await event('e1', at('2027-01-13', '18:00'));
    for (const change of [
      { plan: 'pro' }, { plan: 'free' }, { plan: null }, { pesterMode: false }, { kind: 'group' },
      { archivedAt: Timestamp.now() }, { suspendedAt: Timestamp.now() }, { deletingAt: Timestamp.now() },
    ]) {
      await db().collection(Collections.groups).doc(G).set(
        { plan: 'premium', pesterMode: true, kind: 'team', archivedAt: null, suspendedAt: null, deletingAt: null, ...change },
        { merge: true },
      );
      expect(await run(sixMonday)).toMatchObject({ teams: 0, cards: 0, daily: 0 });
    }
    expect(fcm.sent).toEqual([]);
    expect(mail.sent).toEqual([]);
  });

  // #205: what each plan has is config/app.plans, which the job reads.
  it("follows what each plan has: Pro given it runs, Premium without it doesn't", async () => {
    await event('e1', at('2027-01-13', '18:00'));
    const plans = (saved: object) => db().collection(Collections.config).doc('app').set({ plans: saved });
    await db().collection(Collections.groups).doc(G).update({ plan: 'pro' });
    expect(await runPester(sixMonday)).toMatchObject({ teams: 0 });
    await plans({ pro: { pesterMode: true } });
    expect(await runPester(sixMonday)).toMatchObject({ teams: 1, cards: 1 });
    await db().collection(Collections.groups).doc(G).update({ plan: 'premium' });
    await plans({ premium: { pesterMode: false } });
    expect(await runPester(sixMonday + 24 * 60 * 60_000)).toMatchObject({ teams: 0, cards: 0 });
  });

  it('runs every team with it on, each on its own time zone, and the scheduled job goes by its scheduled hour', async () => {
    await event('e1', at('2027-01-13', '18:00'));
    // Tigers in New York: 8 AM there is 7 AM in Chicago, still quiet.
    await db().collection(Collections.groups).doc('tigers').set({
      name: 'Tigers', kind: 'team', timeZone: 'America/New_York', ownerId: 'coach', plan: 'premium', pesterMode: true,
      settings: {}, archivedAt: null, suspendedAt: null,
    });
    expect(await runPester(at(MONDAY, '07:00'))).toMatchObject({ teams: 1, cards: 0 });
    expect(await runPester(at(MONDAY, '17:00'))).toMatchObject({ teams: 2, cards: 0 });
    expect(await runPester(sixMonday)).toMatchObject({ teams: 2, cards: 1 });
    // The job reads the time it was scheduled for.
    await (pester as unknown as { run: (e: { scheduleTime: string }) => Promise<void> }).run({
      scheduleTime: new Date(at('2027-01-12', '18:00')).toISOString(),
    });
    expect((await cards()).map((c) => c.id)).toContain('e1_pester_2027-01-12');
  });
});

describe("Pester mode's emails and the day's limits (#202)", () => {
  it("counts toward the team's 15 RSVP emails a day, and leaves out people past it, quietly", async () => {
    await event('e1', at('2027-01-13', '18:00'));
    const today = new Date(sixMonday).toISOString().slice(0, 10);
    await db().collection(Collections.rateLimits).doc(`${G}_rsvpEmail_${today}`).set({ count: 13 });
    const did = await run(sixMonday);
    expect(did).toMatchObject({ emails: 2, emailsSkipped: 2 });
    expect((await db().collection(Collections.rateLimits).doc(`${G}_rsvpEmail_${today}`).get()).get('count')).toBe(15);
    // Nobody's emailed twice the same hour, and the ones left out wait for the next one with room.
    const again = await run(sixMonday + 30 * 60_000);
    expect(again).toMatchObject({ emails: 0 });
    expect(mail.sent).toHaveLength(2);
    expect((await db().collection(Collections.emailFailures).get()).empty).toBe(true);
  });

  it("stops at the team's plan's RSVP emails a day (#205)", async () => {
    await event('e1', at('2027-01-13', '18:00'));
    await db().collection(Collections.config).doc('app').set({ plans: { premium: { rsvpEmailsPerDay: 3 } } });
    const today = new Date(sixMonday).toISOString().slice(0, 10);
    await db().collection(Collections.rateLimits).doc(`${G}_rsvpEmail_${today}`).set({ count: 2 });
    const did = await pesterTeam(await team(), sixMonday, plansOf((await db().collection(Collections.config).doc('app').get()).data()));
    expect(did).toMatchObject({ emails: 1, emailsSkipped: 3 });
  });
});
