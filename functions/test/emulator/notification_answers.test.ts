// Answering from the notification, and the number on BattlePlan's icon
// (#228; SPEC NOTIF-2, NOTIF-12), against the Firestore emulator with FCM
// faked: what a reminder carries, what's counted, when the number goes
// out, and every way an answer tapped late is refused. Run with:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import type { TokenMessage } from 'firebase-admin/messaging';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { answerFromNotification } from '../../src/answers/notification.js';
import { answerFromNotification as answerCall, answersWaiting } from '../../src/answers/handlers.js';
import { followUpEventWrite, repostEventToChat, sendDueReminders } from '../../src/schedule/service.js';
import { clearTeamNotifications } from '../../src/teams/service.js';
import {
  answersWaitingFor,
  iconNumbersAfterAnswer,
  iconNumbersAfterEvent,
  iconNumbersByTheClock,
} from '../../src/schedule/waiting.js';
import { db } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import { groupMemberId, rsvpId } from '../../src/shared/ids.js';

const fcm = vi.hoisted(() => ({ sent: [] as TokenMessage[] }));
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({
    sendEach: async (messages: TokenMessage[]) => {
      fcm.sent.push(...messages);
      return { responses: messages.map(() => ({ success: true })), successCount: messages.length, failureCount: 0 };
    },
  }),
}));

const T = 'team';
const HOUR = 3_600_000;
const DAY = 24 * HOUR;
const at = (ms: number) => Timestamp.fromMillis(Date.now() + ms);
const doc = (collection: string, id: string) => db().collection(collection).doc(id);
const waiting = async (uid: string) => (await answersWaitingFor([uid])).get(uid);
/** The numbers sent alone, by whose phone. */
const numbers = () =>
  Object.fromEntries(
    fcm.sent.filter((m) => !m.notification).map((m) => [m.token.replace('tok-', ''), m.apns?.payload?.aps.badge]),
  );
const pushTo = (uid: string) => fcm.sent.find((m) => m.token === `tok-${uid}` && m.notification);

async function person(uid: string, over: object = {}, g = T): Promise<void> {
  await doc(Collections.groupMembers, groupMemberId(g, uid)).set({
    groupId: g, uid, role: 'member', displayName: `${uid[0].toUpperCase()}${uid.slice(1)} Ruiz`, notificationLevel: 'all', ...over,
  });
  await doc(Collections.users, uid).set({ displayName: uid, status: 'active', notificationPrefs: {} });
  await doc(Collections.devices, `d-${uid}`).set({
    uid, token: `tok-${uid}`, platform: 'ios', appVersion: '1.5.21+760.abc1234', updatedAt: Timestamp.now(),
  });
}
const player = (id: string, name: string, over: object = {}) =>
  doc(Collections.players, id).set({ groupId: T, displayName: name, status: 'active', ...over });
const link = (playerId: string, uid: string, relation = 'guardian') =>
  doc(Collections.playerGuardians, groupMemberId(playerId, uid)).set({ groupId: T, playerId, uid, relation });
async function event(id: string, startsIn = DAY, over: object = {}): Promise<FirebaseFirestore.DocumentData> {
  const data = {
    groupId: T, type: 'practice', title: 'Practice', timeZone: 'America/Chicago', allDay: false, startAt: at(startsIn),
    endAt: at(startsIn + HOUR), location: null, reminderOffsets: [1440], nextReminderAt: null, canceledAt: null,
    rsvpEnabled: true, rsvpDeadline: null, createdBy: 'coach', ...over,
  };
  await doc(Collections.events, id).set(data);
  return data;
}
async function answer(eventId: string, participantId: string, status: string, over: object = {}): Promise<FirebaseFirestore.DocumentData> {
  const e = await doc(Collections.events, eventId).get();
  const data = {
    eventId, groupId: T, participantType: 'player', participantId, participantName: participantId, status, guests: 0,
    respondedBy: 'maria', updatedAt: Timestamp.now(), eventStartAt: e.get('startAt'), ...over,
  };
  await doc(Collections.rsvps, rsvpId(eventId, participantId)).set(data);
  return data;
}
const saved = async (eventId: string, participantId: string) =>
  (await doc(Collections.rsvps, rsvpId(eventId, participantId)).get()).data();

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

// Maria has Emma and Liam; Dan, Emma's other parent, and Ava; Coach is the owner.
beforeEach(async () => {
  const project = process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
  await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  fcm.sent = [];
  await doc(Collections.groups, T).set({ name: 'Thunder', kind: 'team', ownerId: 'coach', settings: {} });
  await person('coach', { role: 'owner' });
  for (const uid of ['maria', 'dan', 'aunt']) await person(uid);
  await player('emma', 'Emma Ruiz');
  await player('liam', 'Liam Ruiz');
  await player('ava', 'Ava Lee');
  await link('emma', 'maria');
  await link('liam', 'maria');
  await link('emma', 'dan');
});

describe('how many answers are waiting (NOTIF-12)', () => {
  it('one for each event of the week and each player with no answer, whoever gave it', async () => {
    await event('e1');
    await event('e2', 3 * DAY);
    expect(Object.fromEntries(await answersWaitingFor(['maria', 'dan', 'aunt', 'coach', 'nobody']))).toEqual({
      maria: 4, dan: 2, aunt: 0, coach: 0, nobody: 0,
    });
    // Dan's answer for Emma counts for Maria too; Can't go is an answer.
    await answer('e1', 'emma', 'not_going', { respondedBy: 'dan' });
    expect([await waiting('maria'), await waiting('dan')]).toEqual([3, 1]);
  });

  it('leaves out events that take no answer: past, over a week off, canceled, no RSVPs, past the deadline', async () => {
    await event('started', -HOUR);
    await event('far', Limits.answersWaitingDays * DAY + HOUR);
    await event('canceled', DAY, { canceledAt: Timestamp.now() });
    await event('off', DAY, { rsvpEnabled: false });
    await event('closed', DAY, { rsvpDeadline: at(-HOUR) });
    expect(await waiting('dan')).toBe(0);
    await event('open', DAY, { rsvpDeadline: at(HOUR) });
    expect(await waiting('dan')).toBe(1);
  });

  it("asks for nothing they wouldn't be reminded of: read-only, muted, Off, Reminders off, a closed team", async () => {
    await event('e1');
    const member = doc(Collections.groupMembers, groupMemberId(T, 'dan'));
    const user = doc(Collections.users, 'dan');
    const team = doc(Collections.groups, T);
    const off: [FirebaseFirestore.DocumentReference, object, object][] = [
      [member, { readOnly: true }, { readOnly: false }],
      [member, { mutedUntil: at(HOUR) }, { mutedUntil: null }],
      [member, { notificationLevel: 'none' }, { notificationLevel: 'important' }],
      [user, { notificationPrefs: { reminders: false } }, { notificationPrefs: {} }],
      [user, { status: 'disabled' }, { status: 'active' }],
      [team, { archivedAt: Timestamp.now() }, { archivedAt: null }],
      [team, { suspendedAt: Timestamp.now() }, { suspendedAt: null }],
      [team, { hiddenAt: Timestamp.now() }, { hiddenAt: null }],
    ];
    for (const [ref, change, back] of off) {
      await ref.update(change);
      expect(await waiting('dan'), JSON.stringify(Object.keys(change))).toBe(0);
      await ref.update(back);
      expect(await waiting('dan'), JSON.stringify(Object.keys(back))).toBe(1);
    }
  });

  it('counts only active players here; a player waiting for approval, or gone, asks nobody', async () => {
    await event('e1');
    await doc(Collections.players, 'emma').update({ status: 'pending' });
    expect(await waiting('dan')).toBe(0);
    await doc(Collections.players, 'emma').delete();
    expect(await waiting('dan')).toBe(0);
  });

  it("counts a member's own answer in a group, and a coach's where the team asks its coaches (#199)", async () => {
    await event('e1');
    await doc(Collections.groups, T).update({ coachesRsvp: true, coachesRsvpSince: at(-HOUR) });
    expect([await waiting('coach'), await waiting('aunt')]).toEqual([1, 0]);
    // One from before the team asked its coaches doesn't count.
    await answer('e1', 'coach', 'going', { participantType: 'member', updatedAt: at(-DAY) });
    expect(await waiting('coach')).toBe(1);
    await answer('e1', 'coach', 'going', { participantType: 'member' });
    expect(await waiting('coach')).toBe(0);
    await doc(Collections.groups, T).update({ kind: 'group' });
    expect([await waiting('coach'), await waiting('aunt')]).toEqual([0, 1]);
  });
});

describe('a reminder that asks (NOTIF-2)', () => {
  it('about one player with no answer has the question, the buttons and the number; about two, only the number', async () => {
    await event('e1', DAY, { nextReminderAt: Timestamp.now(), location: { name: 'Riverside Park', address: '' } });
    await sendDueReminders();
    const dan = pushTo('dan');
    expect(dan?.notification).toMatchObject({ title: 'Thunder' });
    expect(dan?.notification?.body).toMatch(/^Practice (today|tomorrow) at .+, Riverside Park\. Is Emma going\?$/);
    expect(dan?.apns?.payload).toMatchObject({
      aps: { category: 'RSVP', badge: 1 }, rsvpEventId: 'e1', rsvpParticipantId: 'emma', rsvpUid: 'dan',
    });
    const maria = pushTo('maria');
    expect(maria?.notification?.body).toMatch(/^Emma, Liam: Practice /);
    expect(maria?.apns?.payload?.aps).toMatchObject({ badge: 2 });
    expect(maria?.apns?.payload?.aps).not.toHaveProperty('category');
    expect(maria?.apns?.payload).not.toHaveProperty('rsvpEventId');
    // Nobody to answer for: the plain reminder, and nothing on the icon.
    expect(pushTo('aunt')?.notification?.body).toMatch(/^Reminder: Practice /);
    expect(pushTo('aunt')?.apns?.payload?.aps).toMatchObject({ badge: 0 });
  });

  it("offers no Maybe where the team doesn't take it, and asks nothing once RSVPs are closed or answered", async () => {
    await doc(Collections.groups, T).update({ settings: { allowMaybe: false } });
    await event('e1', DAY, { nextReminderAt: Timestamp.now() });
    await event('closed', DAY, { nextReminderAt: Timestamp.now(), rsvpDeadline: at(-HOUR), title: 'Game' });
    await event('answered', DAY, { nextReminderAt: Timestamp.now(), title: 'Dinner' });
    await answer('answered', 'emma', 'going');
    await sendDueReminders();
    const to = (title: string) => fcm.sent.find((m) => m.token === 'tok-dan' && m.notification?.body?.includes(title));
    expect(to('Practice')?.apns?.payload?.aps.category).toBe('RSVP_NO_MAYBE');
    for (const title of ['Game', 'Dinner']) {
      expect(to(title)?.notification?.body, title).toMatch(/^Emma: /);
      expect(to(title)?.apns?.payload?.aps, title).not.toHaveProperty('category');
    }
  });

  it('a read-only member gets the plain reminder (#218), and an older app no number', async () => {
    await doc(Collections.groupMembers, groupMemberId(T, 'dan')).update({ readOnly: true });
    await doc(Collections.devices, 'd-maria').update({ appVersion: '1.5.20+758.f5832424' });
    await event('e1', DAY, { nextReminderAt: Timestamp.now() });
    await sendDueReminders();
    expect(pushTo('dan')?.notification?.body).toMatch(/^Emma: Practice /);
    expect(pushTo('dan')?.apns?.payload?.aps).toMatchObject({ badge: 0 });
    expect(pushTo('dan')?.apns?.payload?.aps).not.toHaveProperty('category');
    expect(pushTo('maria')?.apns?.payload?.aps).not.toHaveProperty('badge');
  });

  it("one posted by hand for whoever hasn't RSVP'd asks too", async () => {
    await event('e1');
    await answer('e1', 'emma', 'going', { respondedBy: 'dan' });
    await repostEventToChat('e1', { uid: 'coach', superAdmin: false }, 'unanswered');
    expect(pushTo('maria')?.notification?.body).toMatch(/ Is Liam going\?$/);
    expect(pushTo('maria')?.apns?.payload).toMatchObject({ rsvpParticipantId: 'liam', aps: { badge: 1 } });
    expect(pushTo('dan')).toBeUndefined();
  });
});

describe('when the number goes out by itself', () => {
  it("an answer given or cleared, to everyone who answers for that player; not a change of answer", async () => {
    await event('e1');
    const going = await answer('e1', 'emma', 'going');
    await iconNumbersAfterAnswer(undefined, going);
    expect(numbers()).toEqual({ maria: 1, dan: 0 });
    fcm.sent = [];
    await iconNumbersAfterAnswer(going, { ...going, status: 'maybe' });
    expect(fcm.sent).toEqual([]);
    await doc(Collections.rsvps, rsvpId('e1', 'emma')).delete();
    await iconNumbersAfterAnswer(going, undefined);
    expect(numbers()).toEqual({ maria: 2, dan: 1 });
  });

  it('nothing for an answer to an event past or over a week off, or one deleted with its event', async () => {
    await event('far', 9 * DAY);
    await iconNumbersAfterAnswer(undefined, await answer('far', 'emma', 'going'));
    await event('past', -HOUR);
    await iconNumbersAfterAnswer(undefined, await answer('past', 'emma', 'going'));
    await event('gone');
    const r = await answer('gone', 'emma', 'going');
    await doc(Collections.events, 'gone').delete();
    await iconNumbersAfterAnswer(r, undefined);
    expect(fcm.sent).toEqual([]);
  });

  it('an event added, canceled, moved out of the week or deleted, to the team; not an edit that changes nothing here', async () => {
    const e = await event('e1');
    await iconNumbersAfterEvent(undefined, e);
    expect(numbers()).toEqual({ coach: 0, maria: 2, dan: 1, aunt: 0 });
    fcm.sent = [];
    await iconNumbersAfterEvent(e, { ...e, title: 'Late practice', startAt: at(2 * DAY) });
    await iconNumbersAfterEvent(undefined, { ...e, startAt: at(30 * DAY) });
    expect(fcm.sent).toEqual([]);
    for (const over of [{ canceledAt: Timestamp.now() }, { startAt: at(30 * DAY) }, { rsvpEnabled: false }]) {
      fcm.sent = [];
      await iconNumbersAfterEvent(e, await event('e1', DAY, over));
      expect(numbers(), Object.keys(over)[0]).toMatchObject({ maria: 0, dan: 0 });
    }
    fcm.sent = [];
    await doc(Collections.events, 'e1').delete();
    await iconNumbersAfterEvent(e, undefined);
    expect(numbers()).toMatchObject({ maria: 0, dan: 0 });
  });

  it('by the clock: an event that just started, just closed, or just came inside the week', async () => {
    await event('later', 2 * DAY);
    expect(await iconNumbersByTheClock()).toBe(0);
    for (const [id, startsIn, over, dan] of [
      ['started', -2 * 60_000, {}, 1],
      ['closed', DAY, { rsvpDeadline: at(-2 * 60_000) }, 1],
      ['week', Limits.answersWaitingDays * DAY - 2 * 60_000, {}, 2],
    ] as const) {
      fcm.sent = [];
      await event(id, startsIn, over);
      expect(await iconNumbersByTheClock(), id).toBe(4);
      expect(numbers(), id).toMatchObject({ dan });
      await doc(Collections.events, id).delete();
    }
    // One canceled before it started changes nothing when its time comes.
    await event('canceled', -2 * 60_000, { canceledAt: Timestamp.now() });
    expect(await iconNumbersByTheClock()).toBe(0);
  });

  it("someone off the team loses its number, and nobody hears while pushes are off (#206)", async () => {
    const e = await event('e1');
    await doc(Collections.groupMembers, groupMemberId(T, 'dan')).delete();
    await clearTeamNotifications(T, 'dan');
    expect(numbers()).toEqual({ dan: 0 });
    fcm.sent = [];
    await doc(Collections.config, 'app').set({ killSwitches: { pushes: { at: Timestamp.now(), by: 'root' } } });
    await iconNumbersAfterEvent(undefined, e);
    expect(fcm.sent).toEqual([]);
  });

  it('rides on the notification of a new event and of a change', async () => {
    const e = await event('e1', DAY, { notifyTeam: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
    await followUpEventWrite('e1', undefined, e);
    expect(pushTo('maria')?.apns?.payload?.aps).toMatchObject({ badge: 2 });
    // New events ask nothing yet: only reminders have buttons.
    expect(pushTo('dan')?.apns?.payload?.aps).not.toHaveProperty('category');
    fcm.sent = [];
    const canceled = await event('e1', DAY, { canceledAt: Timestamp.now(), canceledBy: 'coach', updatedAt: at(1000) });
    await followUpEventWrite('e1', e, canceled);
    expect(pushTo('maria')?.notification?.body).toMatch(/Canceled/);
    expect(pushTo('maria')?.apns?.payload?.aps).toMatchObject({ badge: 0 });
  });
});

describe('answering from the notification (NOTIF-2)', () => {
  const dan = (status: 'going' | 'maybe' | 'not_going' = 'going', eventId = 'e1', participantId = 'emma') =>
    answerFromNotification('dan', { eventId, participantId, status });

  it("saves it as the app would, clears the bell's line, and says how many are left", async () => {
    await event('e1');
    await event('e2', 2 * DAY);
    await doc(Collections.notifications, 'n1_dan').set({
      uid: 'dan', groupId: T, type: 'eventReminder', targetType: 'event', targetId: 'e1', read: false,
    });
    expect(await dan('not_going')).toEqual({ saved: true, waiting: 1 });
    expect(await saved('e1', 'emma')).toMatchObject({
      eventId: 'e1', groupId: T, participantType: 'player', participantId: 'emma', participantName: 'Emma Ruiz',
      status: 'not_going', guests: 0, respondedBy: 'dan',
    });
    expect((await doc(Collections.notifications, 'n1_dan').get()).get('read')).toBe(true);
    // An older notification tapped later: their own answer changes.
    expect(await dan('going')).toMatchObject({ saved: true });
    expect(await saved('e1', 'emma')).toMatchObject({ status: 'going' });
  });

  it('is refused, and saves nothing, when the event was deleted, canceled, started or closed', async () => {
    const refusals: [object, number, RegExp][] = [
      [{ canceledAt: Timestamp.now() }, DAY, /^Not saved: Practice was canceled\.$/],
      [{}, -HOUR, /^Not saved: Practice has already started\.$/],
      [{ rsvpDeadline: at(-HOUR) }, DAY, /^Not saved: RSVPs for Practice are closed\.$/],
      [{ rsvpEnabled: false }, DAY, /^Not saved: RSVPs for Practice are closed\.$/],
    ];
    for (const [over, startsIn, why] of refusals) {
      await event('e1', startsIn, over);
      expect(await dan(), String(why)).toEqual({ saved: false, why: expect.stringMatching(why) });
    }
    expect(await dan('going', 'nope')).toEqual({ saved: false, why: 'Not saved: this event was deleted.' });
    expect(await saved('e1', 'emma')).toBeUndefined();
  });

  it('lets an admin answer past the deadline, as in the app (SCHED-5), but not once it started', async () => {
    await doc(Collections.groupMembers, groupMemberId(T, 'dan')).update({ role: 'admin' });
    await event('e1', DAY, { rsvpDeadline: at(-HOUR) });
    expect(await dan()).toMatchObject({ saved: true });
    await event('e1', -HOUR);
    expect(await dan('maybe')).toMatchObject({ saved: false });
  });

  it('is refused for a read-only member, someone off the team or no longer linked, a closed team, and a Maybe not taken', async () => {
    await event('e1');
    const member = doc(Collections.groupMembers, groupMemberId(T, 'dan'));
    const team = doc(Collections.groups, T);
    await member.update({ readOnly: true });
    expect(await dan()).toMatchObject({ saved: false, why: expect.stringContaining('read-only') });
    await member.update({ readOnly: false });
    for (const field of ['archivedAt', 'suspendedAt', 'hiddenAt']) {
      await team.update({ [field]: Timestamp.now() });
      expect(await dan(), field).toEqual({ saved: false, why: "Not saved: this team isn't taking answers." });
      await team.update({ [field]: null });
    }
    await team.update({ settings: { allowMaybe: false } });
    expect(await dan('maybe')).toMatchObject({ saved: false, why: expect.stringContaining("doesn't take Maybe") });
    // Ava isn't his, nor is the coach's own answer.
    for (const id of ['ava', 'coach', 'nobody']) {
      expect(await dan('going', 'e1', id), id).toEqual({ saved: false, why: "Not saved: you don't answer for this player anymore." });
    }
    await doc(Collections.playerGuardians, groupMemberId('emma', 'dan')).delete();
    expect(await dan()).toMatchObject({ saved: false });
    await member.delete();
    expect(await dan()).toEqual({ saved: false, why: "Not saved: you're not on this team anymore." });
    expect((await db().collection(Collections.rsvps).get()).size).toBe(0);
  });

  it("doesn't change what the other parent answered since, and says who and what", async () => {
    await event('e1');
    await answer('e1', 'emma', 'not_going', { respondedBy: 'maria' });
    expect(await dan('going')).toEqual({
      saved: false, why: "Not saved: Maria Ruiz already answered Can't go for Emma. Open BattlePlan to change it.",
    });
    expect(await saved('e1', 'emma')).toMatchObject({ status: 'not_going', respondedBy: 'maria' });
    // The same answer is as good as saved.
    expect(await dan('not_going')).toEqual({ saved: true, waiting: 0 });
    expect(await saved('e1', 'emma')).toMatchObject({ respondedBy: 'maria' });
  });

  it("takes one's own answer in a group, and as a coach only while the team asks them (#199)", async () => {
    await event('e1');
    const own = (uid: string) => answerFromNotification(uid, { eventId: 'e1', participantId: uid, status: 'going' });
    expect(await own('coach')).toMatchObject({ saved: false });
    await doc(Collections.groups, T).update({ coachesRsvp: true });
    expect(await own('coach')).toEqual({ saved: true, waiting: 0 });
    expect(await saved('e1', 'coach')).toMatchObject({ participantType: 'member', participantName: 'Coach Ruiz' });
    expect(await own('aunt')).toMatchObject({ saved: false });
    await doc(Collections.groups, T).update({ kind: 'group' });
    expect(await own('aunt')).toMatchObject({ saved: true });
  });

  it('the calls need a sign-in and good input, and answer at most 60 times an hour', async () => {
    await event('e1');
    type Req = Parameters<typeof answerCall.run>[0];
    const req = (data: object, uid?: string) => ({ data, auth: uid ? { uid, token: {} } : undefined, rawRequest: {} }) as unknown as Req;
    const good = { eventId: 'e1', participantId: 'emma', status: 'going' };
    expect(await answersWaiting.run(req({}, 'dan'))).toEqual({ waiting: 1 });
    expect(await answerCall.run(req(good, 'dan'))).toEqual({ saved: true, waiting: 0 });
    await expect(answerCall.run(req(good))).rejects.toMatchObject({ code: 'unauthenticated' });
    await expect(answersWaiting.run(req({}))).rejects.toMatchObject({ code: 'unauthenticated' });
    for (const bad of [{ ...good, status: 'yes' }, { ...good, eventId: 'a/b' }, { eventId: 'e1' }]) {
      await expect(answerCall.run(req(bad, 'dan'))).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    const counter = (await db().collection(Collections.rateLimits).get()).docs.find((d) => d.id.includes('notificationAnswer'));
    await counter!.ref.update({ count: Limits.notificationAnswersPerHour });
    await expect(answerCall.run(req(good, 'dan'))).rejects.toMatchObject({ code: 'resource-exhausted' });
  });
});
