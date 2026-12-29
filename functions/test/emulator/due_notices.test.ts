// Telling families what they owe (#231, SPEC DUES-7, NOTIF-2, D135): one
// notification when a due is added, one the day it turns Due soon and one
// the day it turns Past due, and Remind, for the families who still owe
// and nobody else. Never an amount, never a pile of old ones, and never
// two at once. Runs against the Firestore emulator, with FCM faked:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import type { TokenMessage } from 'firebase-admin/messaging';
import { HttpsError } from 'firebase-functions/v2/https';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { saveDueTags } from '../../src/admin/due_tags.js';
import { deleteDue, remindDue, saveDue } from '../../src/dues/handlers.js';
import { dueDay, sendDueNotices } from '../../src/dues/notices.js';
import { pester } from '../../src/ops/jobs.js';
import { addDays, dateInZone } from '../../src/schedule/recurrence.js';
import { db } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';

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

const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
const G = 'teamA';
/** The team's zone: 7 hours behind UTC all year, so these pass in any season. */
const ZONE = 'America/Phoenix';
const HOUR = 3_600_000;

type Callable = { run: (request: never) => Promise<unknown> };
const run = <T>(fn: Callable, uid: string, data: object, token: object = {}) =>
  fn.run({ data, auth: { uid, token }, rawRequest: {} } as never) as Promise<T>;

/** What each phone was sent since the last look, "token: body", in order. */
function pushes(): string[] {
  const out = fcm.sent.map((m) => `${m.token}: ${m.notification?.body}`).sort();
  fcm.sent.length = 0;
  return out;
}

/** Why a call was refused, or 'ok'. */
async function refusal(p: Promise<unknown>): Promise<string> {
  try {
    await p;
  } catch (e) {
    if (e instanceof HttpsError) return `${e.code} ${e.message}`;
    throw e;
  }
  return 'ok';
}

async function person(g: string, uid: string, extra: object = {}, prefs: object = {}): Promise<void> {
  await db().collection(Collections.groupMembers).doc(groupMemberId(g, uid)).set({
    groupId: g, uid, role: 'member', displayName: uid, notificationLevel: 'all', mutedUntil: null, ...extra,
  });
  await db().collection(Collections.users).doc(uid).set({ displayName: uid, status: 'active', notificationPrefs: prefs });
  await db().collection(Collections.devices).doc(`dev-${uid}`).set({
    uid, token: uid, platform: 'ios', appVersion: '1.5.21', updatedAt: Timestamp.now(),
  });
}

const link = (uid: string, playerId: string, relation = 'guardian', g = G) =>
  db().collection(Collections.playerGuardians).doc(`${playerId}_${uid}`).set({ groupId: g, playerId, uid, relation });

/** [hour] where the team is on [day], in ms: noon unless given. */
const at = (day: string, hour = 12) => Date.parse(`${day}T00:00:00Z`) + (hour + 7) * HOUR;
/** Today where the team is, on the real clock: shares are stamped by the emulator's. */
const today = () => dateInZone(Date.now(), ZONE);

const add = async (dueOn: string | null, participantIds = ['luke', 'emma', 'noah'], by = 'coach') =>
  (await run<{ dueId: string }>(saveDue, by, {
    groupId: G, title: 'Fall league fee', amountCents: 6000, dueOn, note: '', participantIds,
  })).dueId;
const dueDoc = (id: string) => db().collection(Collections.dues).doc(id);
const setShare = (dueId: string, player: string, fields: object) =>
  db().collection(Collections.dueCharges).doc(`${dueId}_${player}`).update(fields);
const remind = async (uid: string, dueId: string, token: object = {}) =>
  (await run<{ reminded: number }>(remindDue, uid, { dueId }, token)).reminded;
const items = async (uid: string) =>
  (await db().collection(Collections.notifications).where('uid', '==', uid).get()).docs.map((d) => d.data());

/**
 * A due that has been there a while: straight into the database, dated
 * [dueOn], and looked at from a clock more than a day ahead of the
 * emulator's, so its shares aren't new.
 */
async function oldDue(id: string, dueOn: string, players = ['luke'], g = G, extra: object = {}): Promise<void> {
  await dueDoc(id).set({ groupId: g, title: 'Uniform', amountCents: 4500, dueOn, note: '', createdBy: 'coach', ...extra });
  for (const p of players) {
    await db().collection(Collections.dueCharges).doc(`${id}_${p}`).set({
      groupId: g, dueId: id, title: 'Uniform', amountCents: 4500, dueOn, participantType: 'player', participantId: p,
      participantName: `${p[0].toUpperCase()}${p.slice(1)} #7`, status: 'owed', paidAt: null,
    });
  }
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

beforeEach(async () => {
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  fcm.sent.length = 0;
  await db().collection(Collections.groups).doc(G).set({ name: 'Cyclone', kind: 'team', timeZone: ZONE });
  // Coach runs the team and has a child on it. Dana has two there, Luke has
  // a phone of his own and a mom, and Noah has nobody.
  await person(G, 'coach', { role: 'owner' });
  await person(G, 'admin', { role: 'admin' });
  await person(G, 'dana');
  await person(G, 'lukeself');
  await person(G, 'mia');
  await person(G, 'bystander');
  const batch = db().batch();
  for (const [id, name] of [['luke', 'Luke Ray'], ['emma', 'Emma Cole'], ['noah', 'Noah Fox'], ['owen', 'Owen Fox']]) {
    batch.set(db().collection(Collections.players).doc(id), { groupId: G, displayName: name, jerseyNumber: '7', status: 'active' });
  }
  await batch.commit();
  await link('dana', 'luke');
  await link('dana', 'emma');
  await link('lukeself', 'luke', 'self');
  await link('mia', 'luke');
  await link('coach', 'owen');
});

describe('a due that was just added (#231)', () => {
  it("tells each family once, with their players' names and no amount, and opens Dues", async () => {
    const id = await add('2099-01-01');
    expect(pushes()).toEqual([
      'dana: New due for Emma and Luke: Fall league fee, due Jan 1. Tap to see it.',
      'lukeself: New due: Fall league fee, due Jan 1. Tap to see it.',
      'mia: New due for Luke: Fall league fee, due Jan 1. Tap to see it.',
    ]);
    const [item, ...more] = await items('dana');
    expect(more).toEqual([]);
    expect(item).toMatchObject({
      type: 'due', groupId: G, title: 'Cyclone', route: `/g/${G}/dues`, targetType: 'due', targetId: id,
      actorId: null, read: false, params: { title: 'Fall league fee' },
    });
    // $60 is nowhere in what it says, here or in what it keeps.
    expect(JSON.stringify([item.body, item.params])).not.toMatch(/60|\$/);
    // Nobody else hears, and nobody hears of someone else's.
    expect(await items('bystander')).toEqual([]);
    expect(await items('admin')).toEqual([]);
  });

  it("carries no icon number and no buttons: those are for events' answers (#228)", async () => {
    await add('2099-01-01', ['luke']);
    expect(fcm.sent).toHaveLength(3);
    for (const m of fcm.sent) {
      expect(m.notification?.title).toBe('Cyclone');
      expect(m.apns?.payload?.aps).not.toHaveProperty('badge');
      expect(m.apns?.payload?.aps).not.toHaveProperty('category');
      expect(m.android?.notification?.channelId).toBe('team');
    }
  });

  it("whoever adds it isn't told, but another admin adding it tells them about their own child's", async () => {
    await add('2099-01-01', ['owen']);
    expect(pushes()).toEqual([]);
    await add('2099-01-01', ['owen'], 'admin');
    expect(pushes()).toEqual(['coach: New due for Owen: Fall league fee, due Jan 1. Tap to see it.']);
  });

  it('a retry of the same add tells nobody twice', async () => {
    const input = { groupId: G, title: 'Fee', amountCents: 100, dueOn: null, participantIds: ['luke'], requestId: 'req-12345678' };
    await run(saveDue, 'coach', input);
    expect(pushes()).toHaveLength(3);
    await run(saveDue, 'coach', input);
    expect(pushes()).toEqual([]);
    expect(await items('mia')).toHaveLength(1);
  });

  it('an edit tells only the families it adds; a new title or date tells nobody', async () => {
    const id = await add('2099-01-01', ['luke']);
    pushes();
    const edit = { groupId: G, dueId: id, title: 'League fee', amountCents: 6000, dueOn: '2099-02-01', note: '' };
    await run(saveDue, 'coach', edit);
    expect(pushes()).toEqual([]);
    await run(saveDue, 'coach', { ...edit, participantIds: ['emma', 'luke'] });
    expect(pushes()).toEqual(['dana: New due for Emma: League fee, due Feb 1. Tap to see it.']);
  });

  it("goes by each person's own settings, and stays in the bell when the push is off", async () => {
    await person(G, 'mia', {}, { dues: false });
    await person(G, 'lukeself', { notificationLevel: 'none' });
    await person(G, 'dana', { notificationLevel: 'important' }, { reminders: false });
    await add('2099-01-01', ['luke']);
    expect(pushes()).toEqual(['dana: New due for Luke: Fall league fee, due Jan 1. Tap to see it.']);
    expect(await items('mia')).toHaveLength(1);
    expect(await items('lukeself')).toHaveLength(1);
  });

  it('reaches a read-only parent, who sees the share too (#218), and someone who blocked the admin', async () => {
    await person(G, 'mia', { readOnly: true });
    await db().collection(Collections.userBlocks).doc('dana_coach').set({ uid: 'dana', blockedUid: 'coach' });
    await add(null, ['luke']);
    expect(pushes()).toEqual([
      'dana: New due for Luke: Fall league fee. Tap to see it.',
      'lukeself: New due: Fall league fee. Tap to see it.',
      'mia: New due for Luke: Fall league fee. Tap to see it.',
    ]);
  });

  it('says a date that has passed, or is today, as it is', async () => {
    await add(today(), ['emma']);
    expect(pushes()).toEqual(['dana: New due for Emma: Fall league fee, due today. Tap to see it.']);
    await add('2020-12-15', ['emma']);
    expect(pushes()).toEqual(['dana: New due for Emma: Fall league fee, was due Dec 15. Tap to see it.']);
  });

  it('says New fee on a team that says Fees (#241)', async () => {
    await db().collection(Collections.groups).doc(G).update({ duesAsFees: true });
    await add('2099-01-01', ['emma']);
    expect(pushes()).toEqual(['dana: New fee for Emma: Fall league fee, due Jan 1. Tap to see it.']);
    expect((await items('dana'))[0].body).toBe('New fee for Emma: Fall league fee, due Jan 1. Tap to see it.');
  });

  it('tells the members on it in a basic group', async () => {
    await db().collection(Collections.groups).doc('clubC').set({ name: 'Book club', kind: 'group', timeZone: ZONE });
    await person('clubC', 'hana', { role: 'owner' });
    await person('clubC', 'ivan');
    await run(saveDue, 'hana', { groupId: 'clubC', title: 'Books', amountCents: 100, dueOn: null, participantIds: ['hana', 'ivan'] });
    expect(pushes()).toEqual(['ivan: New due: Books. Tap to see it.']);
  });

  it('tells nobody while the team has Dues turned off, or is closed to its people', async () => {
    const team = db().collection(Collections.groups).doc(G);
    await team.update({ duesEnabled: false });
    await add('2099-01-01');
    await team.update({ duesEnabled: true, suspendedAt: Timestamp.now() });
    await run(saveDue, 'root', { groupId: G, title: 'Fee', amountCents: 100, dueOn: null, participantIds: ['luke'] }, { superAdmin: true });
    await team.update({ suspendedAt: null, hiddenAt: Timestamp.now() });
    await run(saveDue, 'root', { groupId: G, title: 'Fee', amountCents: 100, dueOn: null, participantIds: ['luke'] }, { superAdmin: true });
    expect(pushes()).toEqual([]);
    expect(await items('dana')).toEqual([]);
  });

  it('deleting the due takes its notifications with it', async () => {
    const id = await add('2099-01-01');
    const kept = await add('2099-01-02', ['emma']);
    expect(await items('dana')).toHaveLength(2);
    await run(deleteDue, 'coach', { dueId: id });
    expect((await items('dana')).map((i) => i.targetId)).toEqual([kept]);
    expect(await items('mia')).toEqual([]);
  });
});

describe('due soon and past due, from the hourly job (#231)', () => {
  // Two days on, so nothing these tests add is new by then.
  const later = () => addDays(today(), 2);

  it('tells who still owes once, on the first day it reads Due soon and the first it reads Past due', async () => {
    const day = later();
    await oldDue('soon', addDays(day, 7), ['luke', 'emma', 'noah']);
    await oldDue('late', addDays(day, -10), ['emma']);
    await setShare('soon', 'luke', { status: 'paid', paidAt: Timestamp.now() });
    expect(await sendDueNotices(at(day))).toEqual({ soon: 1, pastDue: 1 });
    const month = (d: string) => new Date(`${d}T00:00:00Z`).toLocaleDateString('en-US', { month: 'short', day: 'numeric', timeZone: 'UTC' });
    expect(pushes()).toEqual([
      `dana: Uniform for Emma is due ${month(addDays(day, 7))}.`,
      `dana: Uniform for Emma is past due. It was due ${month(addDays(day, -10))}.`,
    ]);
    // The day's other runs, the next day's, and one repeated say nothing.
    for (const ms of [at(day), at(day, 15), at(addDays(day, 1)), at(day, 9)]) {
      expect(await sendDueNotices(ms)).toEqual({ soon: 0, pastDue: 0 });
    }
    expect(pushes()).toEqual([]);
  });

  it('never tells anyone of dues that were already past those days: no pile the day this ships', async () => {
    const day = later();
    for (const [i, off] of [6, 5, 1, 0, -1, -9, -11, -40, -400].entries()) await oldDue(`old${i}`, addDays(day, off));
    expect(await sendDueNotices(at(day))).toEqual({ soon: 0, pastDue: 0 });
    expect(pushes()).toEqual([]);
  });

  it('a paid or waived share is never told of, and part of one paid still is', async () => {
    const day = later();
    await oldDue('d1', addDays(day, -10), ['luke', 'emma']);
    await setShare('d1', 'luke', { status: 'waived' });
    await setShare('d1', 'emma', { paidCents: 2000, payments: [{ id: 'p1', amountCents: 2000 }] });
    await sendDueNotices(at(day));
    // The whole message, so no amount is in it: a look for "20" alone finds
    // the date on the days it's Dec 20.
    expect(pushes()).toEqual([`dana: Uniform for Emma is past due. It was due ${dueDay(addDays(day, -10))}.`]);
  });

  it("waits for 9 AM where the team is, makes up a missed hour, and stops at 9 PM", async () => {
    const day = later();
    await oldDue('d1', addDays(day, 7));
    expect((await sendDueNotices(at(day, 8))).soon).toBe(0);
    await db().collection(Collections.groups).doc(G).update({ timeZone: 'Pacific/Auckland' });
    // 3 PM in Phoenix is the next morning in Auckland: the day is over there.
    expect((await sendDueNotices(at(day, 15))).soon).toBe(0);
    await db().collection(Collections.groups).doc(G).update({ timeZone: ZONE });
    expect((await sendDueNotices(at(day, 21))).soon).toBe(0);
    // The 9 AM to 7 PM runs were all missed: 8 PM's makes it up.
    expect((await sendDueNotices(at(day, 20))).soon).toBe(1);
    expect(pushes()).toHaveLength(3);
  });

  it("a due added within the day isn't told of again, and later runs that day leave it", async () => {
    // Added just now, 7 days before its date: its own notification said so.
    const id = await add(addDays(today(), 7), ['luke']);
    expect(pushes()).toHaveLength(3);
    const noon = at(today());
    expect(await sendDueNotices(noon)).toEqual({ soon: 0, pastDue: 0 });
    expect(await sendDueNotices(at(today(), 20))).toEqual({ soon: 0, pastDue: 0 });
    expect(pushes()).toEqual([]);
    expect((await dueDoc(id).get()).get('soonNoticeFor')).toBe(addDays(today(), 7));
    // It still hears when it's past due.
    expect((await sendDueNotices(at(addDays(today(), 17)))).pastDue).toBe(1);
  });

  it('a due moved to a later date is told of again for that date, and keeps its marks through an edit', async () => {
    const day = later();
    const first = addDays(day, 7);
    await oldDue('d1', first);
    expect((await sendDueNotices(at(day))).soon).toBe(1);
    const edit = { groupId: G, dueId: 'd1', title: 'Uniform', amountCents: 4500, note: '' };
    await run(saveDue, 'coach', { ...edit, dueOn: first, title: 'Uniforms' });
    expect((await sendDueNotices(at(day, 13))).soon).toBe(0);
    await run(saveDue, 'coach', { ...edit, dueOn: addDays(first, 5) });
    expect((await sendDueNotices(at(addDays(day, 5)))).soon).toBe(1);
  });

  it('goes by the days super admins set for the tags, and 0 days never says Due soon (#176)', async () => {
    const day = later();
    await saveDueTags({ soonDays: 3, pastDueDays: 1 });
    await oldDue('three', addDays(day, 3), ['emma']);
    await oldDue('seven', addDays(day, 7), ['emma']);
    await oldDue('one', addDays(day, -1), ['emma']);
    expect(await sendDueNotices(at(day))).toEqual({ soon: 1, pastDue: 1 });
    await saveDueTags({ soonDays: 0, pastDueDays: 1 });
    await oldDue('today', day, ['emma']);
    await oldDue('three2', addDays(day, 3), ['emma']);
    expect(await sendDueNotices(at(day))).toEqual({ soon: 0, pastDue: 0 });
  });

  it('tells nobody on a team that has Dues off, or is archived, suspended, archived by a super admin or being deleted', async () => {
    const day = later();
    const closed: object[] = [
      { duesEnabled: false }, { archivedAt: Timestamp.now() }, { suspendedAt: Timestamp.now() },
      { hiddenAt: Timestamp.now() }, { deletingAt: Timestamp.now() },
    ];
    for (const [i, extra] of closed.entries()) {
      await db().collection(Collections.groups).doc(`t${i}`).set({ name: 'T', kind: 'team', timeZone: ZONE, ...extra });
      await person(`t${i}`, 'dana');
      await link('dana', `kid${i}`, 'guardian', `t${i}`);
      await oldDue(`c${i}`, addDays(day, 7), [`kid${i}`], `t${i}`);
    }
    await oldDue('gone', addDays(day, 7), ['luke'], 'noSuchTeam');
    expect(await sendDueNotices(at(day))).toEqual({ soon: 0, pastDue: 0 });
    expect(pushes()).toEqual([]);
  });

  it("runs with Pester mode's hourly job, at the hour it was scheduled for", async () => {
    const day = later();
    await oldDue('d1', addDays(day, 7), ['emma']);
    await (pester as unknown as { run: (e: { scheduleTime: string }) => Promise<void> }).run({
      scheduleTime: new Date(at(day, 9)).toISOString(),
    });
    expect(pushes()).toHaveLength(1);
  });
});

describe('Remind (#231)', () => {
  it('tells only the families who still owe, once a day', async () => {
    const id = await add('2099-01-01', ['luke', 'emma', 'noah', 'owen']);
    pushes();
    await setShare(id, 'luke', { status: 'paid', paidAt: Timestamp.now() });
    // Dana for Emma; Noah has nobody, and Owen's is the coach tapping.
    expect(await remind('coach', id)).toBe(1);
    expect(pushes()).toEqual(['dana: Reminder: Fall league fee for Emma is due Jan 1.']);
    expect((await dueDoc(id).get()).get('remindedOn')).toBe(today());
    expect(await refusal(remind('admin', id))).toBe('failed-precondition already-reminded');
    expect(pushes()).toEqual([]);
    // The next day it's there to tap again.
    await dueDoc(id).update({ remindedOn: addDays(today(), -1) });
    await db().collection(Collections.notifyLog).doc(`due_${id}_remind_${today()}`).delete();
    expect(await remind('admin', id)).toBe(2);
    expect(pushes()).toEqual([
      'coach: Reminder: Fall league fee for Owen is due Jan 1.',
      'dana: Reminder: Fall league fee for Emma is due Jan 1.',
    ]);
  });

  it('two taps at once send one', async () => {
    const id = await add('2099-01-01', ['emma']);
    pushes();
    const both = await Promise.all([refusal(remind('coach', id)), refusal(remind('admin', id))]);
    expect(both.sort()).toEqual(['failed-precondition already-reminded', 'ok']);
    expect(pushes()).toHaveLength(1);
  });

  it('with nobody on the app to tell, sends nothing and stays unused', async () => {
    const id = await add('2099-01-01', ['noah', 'emma']);
    pushes();
    // Dana was invited and hasn't signed in yet.
    await db().collection(Collections.groupMembers).doc(`${G}_dana`).update({ pending: true });
    expect(await remind('coach', id)).toBe(0);
    expect((await dueDoc(id).get()).get('remindedOn')).toBeUndefined();
    await db().collection(Collections.groupMembers).doc(`${G}_dana`).update({ pending: false });
    expect(await remind('coach', id)).toBe(1);
  });

  it('says a passed date, and a due with none', async () => {
    const passed = await add('2020-12-15', ['emma']);
    const none = await add(null, ['emma']);
    pushes();
    await remind('coach', passed);
    await remind('coach', none);
    expect(pushes()).toEqual([
      "dana: Reminder: Fall league fee for Emma isn't paid in full yet.",
      'dana: Reminder: Fall league fee for Emma was due Dec 15.',
    ]);
  });

  it("a reminder by hand stands in for that day's own", async () => {
    const day = addDays(today(), 2);
    await oldDue('d1', addDays(day, 7), ['emma'], G, { remindedOn: day });
    expect(await sendDueNotices(at(day))).toEqual({ soon: 0, pastDue: 0 });
    expect(pushes()).toEqual([]);
  });

  it("is for whoever runs the team's dues, on an open team", async () => {
    const id = await add('2099-01-01', ['emma']);
    pushes();
    expect(await refusal(remind('dana', id))).toMatch(/^permission-denied/);
    expect(await refusal(remind('stranger', id))).toMatch(/^permission-denied/);
    expect(await refusal(remind('coach', 'nope'))).toBe('not-found due-not-found');
    await db().collection(Collections.groups).doc(G).update({ archivedAt: Timestamp.now() });
    expect(await refusal(remind('coach', id))).toBe('failed-precondition team-archived');
    await db().collection(Collections.groups).doc(G).update({ archivedAt: null, duesEnabled: false });
    expect(await remind('coach', id)).toBe(0);
    await db().collection(Collections.groups).doc(G).update({ duesEnabled: true });
    expect(pushes()).toEqual([]);
    // A Dues Admin runs them without being an admin (DUES-6).
    await db().collection(Collections.duesAdmins).doc(`${G}_bystander`).set({ groupId: G, uid: 'bystander' });
    expect(await remind('bystander', id)).toBe(1);
  });
});
