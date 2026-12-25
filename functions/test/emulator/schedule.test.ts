// The schedule on the server (SPEC SCHED-3, SCHED-5 to SCHED-8, PLAYER-6,
// PLAYER-7, STORE-4, TEAM-9): saveEventSeries, the events and rsvps
// triggers' work, and reminders through the tick. Runs against the
// Firestore emulator with FCM faked:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { applyPastReminderSetting, eraseMessage, notifyNewMessage, replyPreviewOf } from '../../src/chat/service.js';
import { tick } from '../../src/ops/jobs.js';
import { repostEvent, saveEventSeries } from '../../src/schedule/handlers.js';
import { removePlayer } from '../../src/players/service.js';
import { dateInZone, wallTimeToMs } from '../../src/schedule/recurrence.js';
import { SaveSeriesInput, saveSeries } from '../../src/schedule/series.js';
import {
  alertCoachesOfNote,
  alertCoachesOfNotGoing,
  deleteEventRsvps,
  eventView,
  followUpEventWrite,
  hideEndedReminders,
  moveMemberRsvpsToPlayer,
  moveOldRsvpNote,
  recountEventRsvps,
  refreshRsvpStartTimes,
  sendDueReminders,
  sendQuietRunNotices,
  sendRunNotice,
  settleNextReminder,
} from '../../src/schedule/service.js';
import { db } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';

vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({ sendEach: async () => ({ responses: [], successCount: 0, failureCount: 0 }) }),
}));

const G = 'teamA';
const Y = 'teamY';
const CHI = 'America/Chicago';
const DAY = 86_400_000;
type CallRequest = Parameters<typeof saveEventSeries.run>[0];
const call = (uid: string, data: object, token: object = {}) =>
  ({ data, auth: { uid, token }, rawRequest: {} }) as unknown as CallRequest;
const save = (uid: string, data: object, token: object = {}) => saveEventSeries.run(call(uid, data, token));

/**
 * The date in Chicago [days] calendar days from today. Counted in days, not
 * 24-hour steps, which land on the wrong date across a clock change when
 * the tests run just after midnight.
 */
const day = (days: number) => {
  const d = new Date(`${dateInZone(Date.now(), CHI)}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
};

const template = (extra: object = {}) => ({
  type: 'practice',
  title: 'Practice',
  description: '',
  location: { name: 'Riverside Park', address: '' },
  allDay: false,
  startTime: '18:00',
  endTime: '19:30',
  timeZone: CHI,
  rsvpEnabled: true,
  reminderOffsets: [60],
  notifyTeam: true,
  postToChat: true,
  ...extra,
});
/** Every day for [days] days from [from] days out. */
const daily = (from: number, days: number) => ({
  freq: 'daily',
  interval: 1,
  byWeekday: [],
  startDate: day(from),
  untilDate: day(from + days - 1),
  count: null,
  skipDates: [],
});

async function person(g: string, uid: string, role = 'member'): Promise<void> {
  await db().collection(Collections.groupMembers).doc(groupMemberId(g, uid)).set({
    groupId: g, uid, role, displayName: uid[0].toUpperCase() + uid.slice(1), photoPath: null, notificationLevel: 'all',
  });
  await db().collection(Collections.users).doc(uid).set({ displayName: uid, status: 'active', notificationPrefs: {} });
}

async function team(g: string, extra: object = {}): Promise<void> {
  await db().collection(Collections.groups).doc(g).set({
    name: g === G ? 'Thunder' : 'Tigers',
    kind: 'team',
    timeZone: CHI,
    settings: { membersCanCreateEvents: false, defaultReminderOffsets: [1440] },
    storageBytes: 0,
    storageQuotaBytes: 1_000_000,
    ...extra,
  });
}

const eventsOf = async (seriesId: string) =>
  (await db().collection(Collections.events).where('seriesId', '==', seriesId).orderBy('startAt').get()).docs;
const eventData = async (id: string) => (await db().collection(Collections.events).doc(id).get()).data();
const ms = (v: unknown) => (v as Timestamp).toMillis();

async function rsvp(eventId: string, participantId: string, status: string, participantType = 'member', g = G): Promise<void> {
  await db().collection(Collections.rsvps).doc(`${eventId}_${participantId}`).set({
    eventId, groupId: g, participantType, participantId, participantName: participantId, status, note: '', respondedBy: participantId,
    eventStartAt: (await eventData(eventId))?.startAt ?? Timestamp.now(),
  });
}

/** Who has a center item for [key], sorted. */
async function centerFor(key: string): Promise<string[]> {
  const snap = await db().collection(Collections.notifications).get();
  return snap.docs.filter((d) => d.id === `${key}_${d.get('uid')}`).map((d) => d.get('uid') as string).sort();
}
/** The notification sends logged for [kind]. */
async function sends(kind: string): Promise<string[]> {
  const snap = await db().collection(Collections.notifyLog).where('kind', '==', kind).get();
  return snap.docs.map((d) => d.id);
}
async function body(key: string, uid: string): Promise<string> {
  return String((await db().collection(Collections.notifications).doc(`${key}_${uid}`).get()).get('body'));
}
async function eventCards(): Promise<FirebaseFirestore.QueryDocumentSnapshot[]> {
  return (await db().collection(Collections.messages).where('type', '==', 'event').get()).docs;
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

beforeEach(async () => {
  const project = process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  await team(G);
  await person(G, 'alex', 'owner');
  await person(G, 'pat');
  await person(G, 'sam');
  await person(G, 'lee');
  // Y is an old team doc that still says teamType 'youth'; nothing reads it.
  await team(Y, { teamType: 'youth' });
  await person(Y, 'coach', 'admin');
  await person(Y, 'maria');
  await person(Y, 'dan');
  await person(Y, 'aunt');
  for (const [id, name] of [['emma', 'Emma Ruiz'], ['liam', 'Liam Ruiz'], ['ava', 'Ava Lee']]) {
    await db().collection(Collections.players).doc(id).set({ groupId: Y, displayName: name });
  }
  for (const [playerId, uid] of [['emma', 'maria'], ['liam', 'maria'], ['ava', 'dan']]) {
    await db().collection(Collections.playerGuardians).doc(`${playerId}_${uid}`).set({ groupId: Y, playerId, uid });
  }
});

describe('creating a series (SCHED-3)', () => {
  it('counts without writing on a dry run', async () => {
    const res = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 5), template: template(), dryRun: true });
    expect(res).toEqual({ seriesId: '', created: 5, updated: 0, removed: 0, removedRsvps: 0, removedPlans: 0, canceled: 0 });
    expect((await db().collection(Collections.events).get()).size).toBe(0);
    expect((await db().collection(Collections.eventSeries).get()).size).toBe(0);
    expect(await eventCards()).toHaveLength(0);
  });

  it('writes the series and its events, with one card and one notification', async () => {
    const res = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 5), template: template() });
    expect(res.created).toBe(5);
    const series = await db().collection(Collections.eventSeries).doc(res.seriesId).get();
    expect(series.data()).toMatchObject({ groupId: G, createdBy: 'alex', timeZone: CHI, template: { title: 'Practice' } });
    const events = await eventsOf(res.seriesId);
    expect(events.map((e) => e.get('seriesDate'))).toEqual([day(3), day(4), day(5), day(6), day(7)]);
    for (const e of events) {
      expect(e.data()).toMatchObject({
        groupId: G, seriesOverrides: [], messageId: res.seriesId, canceledAt: null,
        rsvpCounts: { going: 0, maybe: 0, notGoing: 0 }, staffCounts: { going: 0, maybe: 0, notGoing: 0 },
      });
      expect(e.get('rsvpFor')).toBeUndefined();
      // 6 PM in Chicago, and the 1-hour reminder before it.
      expect(dateInZone(ms(e.get('startAt')), CHI)).toBe(e.get('seriesDate'));
      expect(ms(e.get('nextReminderAt'))).toBe(ms(e.get('startAt')) - 3_600_000);
    }
    const cards = await eventCards();
    expect(cards).toHaveLength(1);
    expect(cards[0].id).toBe(res.seriesId);
    expect(cards[0].data()).toMatchObject({ authorId: 'alex', authorName: 'Alex', seriesId: res.seriesId, eventId: events[0].id });
    expect(await sends('eventCreated')).toEqual([`${res.seriesId}_created`]);
    expect(await centerFor(`${res.seriesId}_created`)).toEqual(['lee', 'pat', 'sam']);
    expect(await body(`${res.seriesId}_created`, 'sam')).toMatch(/^New: Practice, daily at 6:00 PM, \w{3} \d+ – \w{3} \d+$/);
  });

  it("gives every event the place's note on where exactly (#163)", async () => {
    const location = { name: 'Riverside Park', address: '1 River Rd', note: ' Field 4 ' };
    const res = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 2), template: template({ location }) });
    const want = { name: 'Riverside Park', address: '1 River Rd', note: 'Field 4' };
    expect((await db().collection(Collections.eventSeries).doc(res.seriesId).get()).get('template.location')).toEqual(want);
    for (const e of await eventsOf(res.seriesId)) expect(e.get('location')).toEqual(want);
  });

  it('skips the card and the notification when asked', async () => {
    const res = await save('alex', {
      action: 'create', groupId: G, recurrence: daily(3, 2), template: template({ notifyTeam: false, postToChat: false }),
    });
    expect(await eventCards()).toHaveLength(0);
    expect(await sends('eventCreated')).toEqual([]);
    expect((await eventsOf(res.seriesId))[0].get('messageId')).toBeNull();
  });

  it("posts no card unless Post to chat is sent checked, and still tells the team (owner's request 2026-11-10)", async () => {
    // An app that leaves postToChat out gets the default: no card.
    const sent: Record<string, unknown> = template();
    delete sent.postToChat;
    const res = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 2), template: sent });
    expect(await eventCards()).toHaveLength(0);
    expect(await sends('eventCreated')).toEqual([`${res.seriesId}_created`]);
    for (const e of await eventsOf(res.seriesId)) {
      expect(e.data()).toMatchObject({ postToChat: false, messageId: null });
    }
  });

  it('needs an admin unless members may create events (Q12)', async () => {
    const data = { action: 'create', groupId: G, recurrence: daily(3, 2), template: template() };
    await expect(save('pat', data)).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(save('stranger', data)).rejects.toMatchObject({ code: 'permission-denied' });
    await db().collection(Collections.groups).doc(G).update({ 'settings.membersCanCreateEvents': true });
    expect((await save('pat', data)).created).toBe(2);
    expect((await save('stranger', data, { superAdmin: true })).created).toBe(2);
  });

  it('refuses full teams, archived teams, and rules with no dates (STORE-4, TEAM-9)', async () => {
    const data = { action: 'create', groupId: G, recurrence: daily(3, 2), template: template() };
    await db().collection(Collections.groups).doc(G).update({ storageBytes: 1_000_000 });
    await expect(save('alex', data)).rejects.toMatchObject({ code: 'failed-precondition', message: 'storage-full' });
    await expect(save('alex', { ...data, dryRun: true })).rejects.toMatchObject({ message: 'storage-full' });
    await db().collection(Collections.groups).doc(G).update({ storageBytes: 0, archivedAt: Timestamp.now() });
    await expect(save('alex', data)).rejects.toMatchObject({ code: 'failed-precondition', message: 'team-archived' });
    await db().collection(Collections.groups).doc(G).update({ archivedAt: null });
    const allSkipped = { ...daily(3, 1), skipDates: [day(3)] };
    await expect(save('alex', { ...data, recurrence: allSkipped })).rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(save('alex', { ...data, template: { title: '' } })).rejects.toMatchObject({ code: 'invalid-argument' });
    expect((await db().collection(Collections.events).get()).size).toBe(0);
  });

  it('writes no rsvpFor on any team, an old youth one included: one team type (SCHED-5)', async () => {
    const res = await save('coach', { action: 'create', groupId: Y, recurrence: daily(3, 1), template: template() });
    expect((await eventsOf(res.seriesId))[0].data()).not.toHaveProperty('rsvpFor');
  });
});

/**
 * A daily series from 3 days ago to 7 days ahead, skipping today so the
 * clock can't move an event between past and upcoming: 3 past (days -3 to
 * -1) and 7 upcoming (days 1 to 7).
 */
async function runningSeries(createdBy = 'alex'): Promise<{ seriesId: string; past: string[]; upcoming: string[] }> {
  if (createdBy !== 'alex') await db().collection(Collections.groups).doc(G).update({ 'settings.membersCanCreateEvents': true });
  const res = await save(createdBy, { action: 'create', groupId: G, recurrence: { ...daily(-3, 11), skipDates: [day(0)] }, template: template() });
  if (createdBy !== 'alex') await db().collection(Collections.groups).doc(G).update({ 'settings.membersCanCreateEvents': false });
  const events = await eventsOf(res.seriesId);
  const now = Date.now();
  return {
    seriesId: res.seriesId,
    past: events.filter((e) => ms(e.get('startAt')) < now).map((e) => e.id),
    upcoming: events.filter((e) => ms(e.get('startAt')) >= now).map((e) => e.id),
  };
}

describe('"This event" (SCHED-6)', () => {
  it("changes only that event and records what it changed, and a member's own old answer on a team doesn't count", async () => {
    const { seriesId, upcoming } = await runningSeries();
    const [target, other] = upcoming.slice(-2);
    await rsvp(target, 'pat', 'not_going');
    const res = await save('alex', { action: 'update', eventId: target, scope: 'this', template: template({ startTime: '18:30', endTime: '20:00', title: 'Scrimmage' }) });
    expect(res).toMatchObject({ seriesId, updated: 1, created: 0, removed: 0 });
    const changed = await eventData(target);
    expect(changed?.title).toBe('Scrimmage');
    expect(changed?.seriesOverrides).toEqual(['startAt', 'title']);
    expect((await eventData(other))?.title).toBe('Practice');
    // RSVPs follow the new time. On a team only players have answers
    // (PLAYER-6), so Pat's own old Not going doesn't stop Pat hearing.
    const answer = await db().collection(Collections.rsvps).doc(`${target}_pat`).get();
    expect(ms(answer.get('eventStartAt'))).toBe(ms(changed?.startAt));
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    expect(await centerFor(changes[0])).toEqual(['lee', 'pat', 'sam']);
    expect(await body(changes[0], 'sam')).toMatch(/^Scrimmage moved to \w{3}, \w{3} \d+ at 6:30 PM$/);
  });

  it('keeps quiet about a new time when Notify team was unchecked (#179)', async () => {
    const { upcoming } = await runningSeries();
    const target = upcoming[upcoming.length - 1];
    await save('alex', { action: 'update', eventId: target, scope: 'this', notify: false, template: template({ startTime: '18:30', endTime: '20:00' }) });
    expect(ms((await eventData(target))?.startAt)).toBe(wallTimeToMs(day(7), '18:30', CHI));
    expect(await sends('eventChanged')).toEqual([]);
  });

  it('moves an event to another date, keeping its place in the series', async () => {
    const { upcoming } = await runningSeries();
    const target = upcoming[upcoming.length - 1];
    const before = await eventData(target);
    await save('alex', { action: 'update', eventId: target, scope: 'this', template: { ...template(), date: day(20) } });
    const after = await eventData(target);
    expect(after?.seriesDate).toBe(before?.seriesDate);
    expect(dateInZone(ms(after?.startAt), CHI)).toBe(day(20));
  });

  it('refuses members, and one-off events', async () => {
    const { upcoming, seriesId } = await runningSeries();
    await expect(save('pat', { action: 'update', eventId: upcoming[0], scope: 'this', template: template() })).rejects.toMatchObject({
      code: 'permission-denied',
    });
    await db().collection(Collections.events).doc('solo').set({ groupId: G, seriesId: null });
    await expect(save('alex', { action: 'update', eventId: 'solo', scope: 'this', template: template() })).rejects.toMatchObject({
      code: 'failed-precondition',
    });
    expect(seriesId).toBeTruthy();
  });

  it("lets the series' creator change it, even once members may no longer create events (§3 own only)", async () => {
    const { upcoming } = await runningSeries('pat');
    const edit = { action: 'update', eventId: upcoming[0], scope: 'this', template: template({ title: 'Mine' }) };
    expect((await save('pat', edit)).updated).toBe(1);
    await db().collection(Collections.groups).doc(G).update({ 'settings.membersCanCreateEvents': true });
    expect((await save('pat', { ...edit, template: template({ title: 'Mine again' }) })).updated).toBe(1);
  });
});

describe('"This and following" (SCHED-6)', () => {
  it('keeps events on dates the new rule still makes, with their RSVPs, and never touches the past', async () => {
    const { seriesId, past, upcoming } = await runningSeries();
    const from = upcoming[1];
    const fromDate = (await eventData(from))?.seriesDate as string;
    // Every other day from `from`: upcoming[1], [3], [5] stay; [2], [4], [6] go.
    const recurrence = { freq: 'daily', interval: 2, byWeekday: [], startDate: fromDate, untilDate: day(10), count: null, skipDates: [] };
    await rsvp(upcoming[2], 'sam', 'going');
    await rsvp(upcoming[4], 'lee', 'maybe');
    await rsvp(upcoming[4], 'sam', 'going');
    await rsvp(upcoming[3], 'pat', 'going');
    await rsvp(past[0], 'pat', 'going');
    const pastBefore = await eventData(past[0]);
    const edit = { action: 'update', eventId: from, scope: 'following', template: template({ title: 'Team practice' }), recurrence };

    const dry = await save('alex', { ...edit, dryRun: true });
    // Days 2, 4, 6 stay; 3, 5, 7 go; 8 and 10 are new.
    expect(dry).toMatchObject({ updated: 3, removed: 3, removedRsvps: 3, created: 2 });
    expect((await eventData(upcoming[2]))?.title).toBe('Practice');

    const res = await save('alex', edit);
    expect(res).toEqual({ ...dry, seriesId: res.seriesId });
    expect(res.seriesId).not.toBe(seriesId);
    for (const id of [upcoming[1], upcoming[3], upcoming[5]]) {
      expect(await eventData(id)).toMatchObject({ title: 'Team practice', seriesId: res.seriesId });
    }
    for (const id of [upcoming[2], upcoming[4], upcoming[6]]) expect(await eventData(id)).toBeUndefined();
    expect((await db().collection(Collections.rsvps).doc(`${upcoming[3]}_pat`).get()).exists).toBe(true);
    expect((await db().collection(Collections.rsvps).doc(`${upcoming[4]}_sam`).get()).exists).toBe(false);
    expect((await db().collection(Collections.rsvps).doc(`${upcoming[2]}_sam`).get()).exists).toBe(false);
    // Past events: same doc, same series, same RSVP.
    expect(await eventData(past[0])).toEqual(pastBefore);
    expect((await db().collection(Collections.rsvps).doc(`${past[0]}_pat`).get()).exists).toBe(true);
    // The old series ends the day before; the new one starts on the date.
    const old = await db().collection(Collections.eventSeries).doc(seriesId).get();
    expect(old.get('recurrence')).toMatchObject({ untilDate: dateBefore(fromDate), count: null });
    const fresh = await db().collection(Collections.eventSeries).doc(res.seriesId).get();
    expect(fresh.get('recurrence')).toMatchObject({ startDate: fromDate, interval: 2 });
    expect(fromDate).toBe(day(2));
    expect((await eventsOf(res.seriesId)).map((e) => e.get('seriesDate'))).toEqual([day(2), day(4), day(6), day(8), day(10)]);
    // One notification for all of it, and no new card.
    expect(await sends('eventChanged')).toHaveLength(1);
    expect(await eventCards()).toHaveLength(1);
  });

  it('keeps a "This event" change through a later series edit', async () => {
    const { upcoming } = await runningSeries();
    const moved = upcoming[3];
    await save('alex', { action: 'update', eventId: moved, scope: 'this', template: template({ startTime: '07:00', endTime: '08:00' }) });
    const time = ms((await eventData(moved))?.startAt);
    await save('alex', { action: 'update', eventId: upcoming[1], scope: 'following', template: template({ title: 'Late practice', startTime: '19:00', endTime: '20:30' }) });
    const after = await eventData(moved);
    expect(after?.title).toBe('Late practice');
    expect(ms(after?.startAt)).toBe(time);
    const plain = await eventData(upcoming[2]);
    expect(new Intl.DateTimeFormat('en-US', { timeZone: CHI, hour: 'numeric' }).format(ms(plain?.startAt))).toBe('7 PM');
  });

  it('updates the series in place when editing from its first event', async () => {
    const res = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 4), template: template() });
    const [first] = await eventsOf(res.seriesId);
    const out = await save('alex', { action: 'update', eventId: first.id, scope: 'following', template: template({ title: 'Camp' }) });
    expect(out).toMatchObject({ seriesId: res.seriesId, updated: 4, created: 0, removed: 0 });
    expect((await db().collection(Collections.eventSeries).get()).size).toBe(1);
  });

  it('changes the times and the days without telling anyone when Notify team was unchecked (#179)', async () => {
    const { upcoming } = await runningSeries();
    const edit = { action: 'update', eventId: upcoming[1], scope: 'following', template: template({ startTime: '19:00', endTime: '20:30' }) };
    const res = await save('alex', { ...edit, notify: false, recurrence: { ...daily(2, 8), interval: 2 } });
    expect(res).toMatchObject({ updated: 3, removed: 3 });
    expect(await sends('eventChanged')).toEqual([]);
    // Checked, as an older app's edit is: one notification, as always.
    await save('alex', { ...edit, eventId: upcoming[3], template: template({ startTime: '17:00', endTime: '18:30' }) });
    expect(await sends('eventChanged')).toHaveLength(1);
  });
});

describe("an event's website in a series (#185)", () => {
  const cup = 'https://example.com/cup';
  const seriesOf = async (id: string) => (await db().collection(Collections.eventSeries).doc(id).get()).get('template.website') as unknown;

  it('gives every event the link, and writes none as null', async () => {
    const res = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 3), template: template({ website: cup }) });
    expect(await seriesOf(res.seriesId)).toBe(cup);
    for (const e of await eventsOf(res.seriesId)) expect(e.get('website')).toBe(cup);
    // Sent as null, or by an app from before the field, which sends none.
    for (const none of [template({ website: null }), template()]) {
      const plain = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 2), template: none });
      expect(await seriesOf(plain.seriesId)).toBeNull();
      for (const e of await eventsOf(plain.seriesId)) expect(e.get('website')).toBeNull();
    }
    // Only a web address.
    await expect(
      save('alex', { action: 'create', groupId: G, recurrence: daily(3, 2), template: template({ website: 'javascript:alert(1)' }) }),
    ).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it('"This event" changes that event\'s link alone, which later series edits leave, and tells nobody', async () => {
    const { upcoming } = await runningSeries();
    const own = upcoming[3];
    await save('alex', { action: 'update', eventId: own, scope: 'this', template: template({ website: cup }) });
    expect(await eventData(own)).toMatchObject({ website: cup, seriesOverrides: ['website'] });
    expect((await eventData(upcoming[2]))?.website).toBeNull();
    const all = 'https://example.com/season';
    const res = await save('alex', { action: 'update', eventId: upcoming[1], scope: 'following', template: template({ website: all }) });
    expect(await seriesOf(res.seriesId)).toBe(all);
    expect((await eventData(upcoming[2]))?.website).toBe(all);
    expect((await eventData(own))?.website).toBe(cup);
    // A link isn't a new date, time or place (SCHED-6).
    expect(await sends('eventChanged')).toEqual([]);
  });

  it("keeps every link through an older app's edits, which send none, and clears them when sent null", async () => {
    const res = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 4), template: template({ website: cup }) });
    const [first, second] = await eventsOf(res.seriesId);
    // "This event", from an app without the field: its link stays, and isn't marked as its own.
    await save('alex', { action: 'update', eventId: second.id, scope: 'this', template: template({ title: 'Scrimmage' }) });
    expect(await eventData(second.id)).toMatchObject({ title: 'Scrimmage', website: cup, seriesOverrides: ['title'] });
    // "This and following", the same: the series and its events keep theirs.
    const renamed = await save('alex', { action: 'update', eventId: first.id, scope: 'following', template: template({ title: 'Camp' }) });
    expect(await seriesOf(renamed.seriesId)).toBe(cup);
    for (const e of await eventsOf(renamed.seriesId)) expect(e.get('website')).toBe(cup);
    // The app that knows the field empties the box: null takes it off them all.
    const cleared = await save('alex', { action: 'update', eventId: first.id, scope: 'following', template: template({ title: 'Camp', website: null }) });
    expect(await seriesOf(cleared.seriesId)).toBeNull();
    for (const e of await eventsOf(cleared.seriesId)) expect(e.get('website')).toBeNull();
  });
});

describe('"This and following" on a series that ends after N events (SCHED-6)', () => {
  /** Every day from 3 days out, ending after [count] events, as the app sends it. */
  const counted = (count: number, startDate = day(3), extra: object = {}) => ({
    freq: 'daily', interval: 1, byWeekday: [], startDate, untilDate: null, count, skipDates: [], ...extra,
  });
  const teamEvents = async () => (await db().collection(Collections.events).where('groupId', '==', G).get()).size;

  it('keeps 10 events when the app sends the total count from the 5th', async () => {
    const res = await save('alex', { action: 'create', groupId: G, recurrence: counted(10), template: template() });
    const events = await eventsOf(res.seriesId);
    expect(events).toHaveLength(10);
    const fifth = events[4];
    // The form loads the series' rule (count 10) and sends it from this event's date.
    const edit = {
      action: 'update', eventId: fifth.id, scope: 'following', template: template({ title: 'Team practice' }),
      recurrence: counted(10, fifth.get('seriesDate')),
    };
    const dry = await save('alex', { ...edit, dryRun: true });
    expect(dry).toMatchObject({ created: 0, updated: 6, removed: 0 });
    const out = await save('alex', edit);
    expect(out).toMatchObject({ created: 0, updated: 6, removed: 0 });
    expect(await teamEvents()).toBe(10);
    const fresh = await db().collection(Collections.eventSeries).doc(out.seriesId).get();
    expect(fresh.get('recurrence')).toMatchObject({ startDate: day(7), count: 6 });
    // A title-only change tells no one.
    expect(await sends('eventChanged')).toEqual([]);
  });

  it('applies what is left of the count to a new rule', async () => {
    const res = await save('alex', { action: 'create', groupId: G, recurrence: counted(10), template: template() });
    const fifth = (await eventsOf(res.seriesId))[4];
    // Every other day from day 7, 6 left: 7, 9, 11 stay; 8, 10, 12 go; 13, 15, 17 are new.
    const out = await save('alex', {
      action: 'update', eventId: fifth.id, scope: 'following', template: template(),
      recurrence: counted(10, day(7), { interval: 2 }),
    });
    expect(out).toMatchObject({ updated: 3, removed: 3, created: 3 });
    expect((await eventsOf(out.seriesId)).map((e) => e.get('seriesDate'))).toEqual([day(7), day(9), day(11), day(13), day(15), day(17)]);
    expect(await teamEvents()).toBe(10);
  });

  it('lowers the count when one event is deleted, so nothing grows back at the end', async () => {
    const res = await save('alex', { action: 'create', groupId: G, recurrence: counted(5), template: template() });
    const events = await eventsOf(res.seriesId);
    await save('alex', { action: 'delete', eventId: events[1].id, scope: 'this' });
    const series = await db().collection(Collections.eventSeries).doc(res.seriesId).get();
    expect(series.get('recurrence')).toMatchObject({ count: 4, skipDates: [day(4)] });
    // The app then sends the stored rule from the first event.
    const out = await save('alex', {
      action: 'update', eventId: events[0].id, scope: 'following', template: template({ title: 'Camp' }),
      recurrence: counted(4, day(3), { skipDates: [day(4)] }),
    });
    expect(out).toMatchObject({ created: 0, updated: 4, removed: 0 });
    expect(await teamEvents()).toBe(4);

    // Deleting the only event of a 1-event series ends it on that date.
    const one = await save('alex', { action: 'create', groupId: G, recurrence: counted(1), template: template() });
    await save('alex', { action: 'delete', eventId: (await eventsOf(one.seriesId))[0].id, scope: 'this' });
    const ended = await db().collection(Collections.eventSeries).doc(one.seriesId).get();
    expect(ended.get('recurrence')).toMatchObject({ count: null, untilDate: day(3), skipDates: [day(3)] });
  });
});

describe('series edits at a fixed time', () => {
  const at = (date: string, time: string) => wallTimeToMs(date, time, CHI);
  const run = (data: object, nowMs: number) => saveSeries(SaveSeriesInput.parse(data), { uid: 'alex', superAdmin: false }, nowMs);
  const june = { freq: 'daily', interval: 1, byWeekday: [], startDate: '2030-06-01', untilDate: '2030-06-07', count: null, skipDates: [] };

  it("doesn't add a second event on a date whose event already started", async () => {
    const res = await run({ action: 'create', groupId: G, recurrence: june, template: template({ startTime: '09:00', endTime: '10:00' }) }, Date.now());
    const third = (await eventsOf(res.seriesId))[2];
    // 10 AM on Jun 3: that day's 9 AM practice is past; move the rest to 6 PM.
    const out = await run(
      { action: 'update', eventId: third.id, scope: 'following', template: template(), recurrence: { ...june, startDate: '2030-06-03' } },
      at('2030-06-03', '10:00'),
    );
    expect(out).toMatchObject({ created: 0, updated: 4, removed: 0 });
    const all = (await db().collection(Collections.events).where('groupId', '==', G).get()).docs;
    expect(all).toHaveLength(7);
    expect(all.filter((e) => e.get('seriesDate') === '2030-06-03')).toHaveLength(1);
    expect(ms((await eventData(third.id))?.startAt)).toBe(at('2030-06-03', '09:00'));
  });

  it("skips the reminder of a new series' first event that had already passed (#180)", async () => {
    // 5:02 PM on Jun 5: that day's 6 PM practice is ahead, its 5 PM reminder isn't.
    const res = await run({ action: 'create', groupId: G, recurrence: { ...june, startDate: '2030-06-05' }, template: template() }, at('2030-06-05', '17:02'));
    const [fifth, sixth] = await eventsOf(res.seriesId);
    expect(fifth.get('nextReminderAt')).toBeNull();
    expect(ms(sixth.get('nextReminderAt'))).toBe(at('2030-06-06', '17:00'));
    // Moving the 6th to 5:30 PM at 4:31 PM makes its reminder 4:30, already past.
    await run({ action: 'update', eventId: sixth.id, scope: 'this', template: template({ startTime: '17:30', endTime: '19:00' }) }, at('2030-06-06', '16:31'));
    expect((await eventData(sixth.id))?.nextReminderAt).toBeNull();
  });

  it('keeps a reminder that fell due just before the edit', async () => {
    const res = await run({ action: 'create', groupId: G, recurrence: june, template: template() }, Date.now());
    const fifth = (await eventsOf(res.seriesId))[4];
    // The 1-hour reminder is due at 5:00 PM; the edit lands at 5:02, before the tick.
    await run({ action: 'update', eventId: fifth.id, scope: 'this', template: template({ title: 'Scrimmage' }) }, at('2030-06-05', '17:02'));
    expect(ms((await eventData(fifth.id))?.nextReminderAt)).toBe(at('2030-06-05', '17:00'));
    const sixth = (await eventsOf(res.seriesId))[5];
    await run({ action: 'update', eventId: sixth.id, scope: 'following', template: template({ title: 'Late' }) }, at('2030-06-06', '17:02'));
    expect(ms((await eventData(sixth.id))?.nextReminderAt)).toBe(at('2030-06-06', '17:00'));
  });
});

describe('the series card (CHAT-11)', () => {
  it('carries seriesId, and follows the new series when its event moves there', async () => {
    const { seriesId, upcoming } = await runningSeries();
    const card = await db().collection(Collections.messages).doc(seriesId).get();
    expect(card.data()).toMatchObject({ type: 'event', seriesId, eventId: upcoming[0] });
    const out = await save('alex', { action: 'update', eventId: upcoming[0], scope: 'following', template: template({ title: 'Camp' }) });
    expect(out.seriesId).not.toBe(seriesId);
    expect((await db().collection(Collections.messages).doc(seriesId).get()).get('seriesId')).toBe(out.seriesId);
  });
});

function dateBefore(date: string): string {
  const d = new Date(`${date}T00:00:00Z`);
  return new Date(d.getTime() - DAY).toISOString().slice(0, 10);
}

describe('a suspended team (§3)', () => {
  it('refuses its owner but lets a super admin change a series, as the rules do for one event', async () => {
    const { upcoming } = await runningSeries();
    await db().collection(Collections.groups).doc(G).update({ suspendedAt: Timestamp.now() });
    await expect(save('alex', { action: 'cancel', eventId: upcoming[0], scope: 'this' })).rejects
      .toMatchObject({ code: 'failed-precondition', message: 'team-suspended' });
    expect((await eventData(upcoming[0]))?.canceledAt).toBeNull();
    const out = await save('root', { action: 'cancel', eventId: upcoming[0], scope: 'this' }, { superAdmin: true });
    expect(out.canceled).toBe(1);
    expect((await eventData(upcoming[0]))?.canceledAt).toBeInstanceOf(Timestamp);
  });

  it('and so does a team archived from the Super Admin Panel (#203)', async () => {
    const { upcoming } = await runningSeries();
    await db().collection(Collections.groups).doc(G).update({ hiddenAt: Timestamp.now() });
    await expect(save('alex', { action: 'cancel', eventId: upcoming[0], scope: 'this' })).rejects
      .toMatchObject({ code: 'permission-denied', message: 'team-hidden' });
    expect((await eventData(upcoming[0]))?.canceledAt).toBeNull();
    const out = await save('root', { action: 'cancel', eventId: upcoming[0], scope: 'this' }, { superAdmin: true });
    expect(out.canceled).toBe(1);
  });
});

describe('canceling and deleting in a series (SCHED-7)', () => {
  it('cancels one event, telling everyone but Not going, guardians included', async () => {
    const res = await save('coach', { action: 'create', groupId: Y, recurrence: daily(3, 3), template: template() });
    const [first, second] = await eventsOf(res.seriesId);
    await rsvp(first.id, 'ava', 'not_going', 'player', Y);
    const out = await save('coach', { action: 'cancel', eventId: first.id, scope: 'this' });
    expect(out.canceled).toBe(1);
    expect(await eventData(first.id)).toMatchObject({ canceledBy: 'coach', nextReminderAt: null });
    expect((await eventData(second.id))?.canceledAt).toBeNull();
    // Dan's only player said Not going; Maria hears for both of hers.
    expect(await centerFor(`${first.id}_canceled`)).toEqual(['aunt', 'maria']);
    expect(await body(`${first.id}_canceled`, 'maria')).toMatch(/^Emma, Liam: Canceled: Practice, /);
    // Canceling again does nothing.
    expect((await save('coach', { action: 'cancel', eventId: first.id, scope: 'this' })).canceled).toBe(0);
  });

  it('cancels the rest of a series once, leaving the past alone, with an audit entry for admins', async () => {
    const { past, upcoming } = await runningSeries('pat');
    const dry = await save('alex', { action: 'cancel', eventId: upcoming[2], scope: 'following', dryRun: true });
    expect(dry.canceled).toBe(5);
    expect((await eventData(upcoming[2]))?.canceledAt).toBeNull();
    await save('alex', { action: 'cancel', eventId: upcoming[2], scope: 'following' });
    for (const id of upcoming.slice(2)) expect((await eventData(id))?.canceledAt).toBeInstanceOf(Timestamp);
    for (const id of [...past, ...upcoming.slice(0, 2)]) expect((await eventData(id))?.canceledAt).toBeNull();
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    expect(await body(changes[0], 'sam')).toMatch(/^Canceled: Practice, 5 events from /);
    const audits = await db().collection(Collections.auditLogs).where('action', '==', 'cancelEventSeries').get();
    expect(audits.size).toBe(1);
    // Nothing said about the chat (an app from before #171): no card but the series' own.
    expect((await eventCards()).filter((c) => c.get('canceledCount') !== undefined)).toEqual([]);
  });

  /** The cancel cards in the chat (#171). */
  const cancelCards = async () => (await eventCards()).filter((c) => c.get('canceledCount') !== undefined);

  it('cancels one event of a series quietly, with a card in the chat and the note on the event (#171)', async () => {
    const { upcoming } = await runningSeries();
    const out = await save('alex', {
      action: 'cancel', eventId: upcoming[1], scope: 'this', notify: false, postToChat: true, note: '  Rained out,  makeup TBD ',
    });
    expect(out.canceled).toBe(1);
    expect(await eventData(upcoming[1])).toMatchObject({ canceledBy: 'alex', cancelNote: 'Rained out, makeup TBD', nextReminderAt: null });
    expect((await eventData(upcoming[2]))?.cancelNote).toBeUndefined();
    expect(await sends('eventChanged')).toEqual([]);
    const cards = await cancelCards();
    expect(cards.map((c) => c.id)).toEqual([`${upcoming[1]}_canceled`]);
    expect(cards[0].data()).toMatchObject({
      type: 'event', eventId: upcoming[1], seriesId: null, authorId: 'alex', authorName: 'Alex', canceledCount: 1,
    });
    expect(cards[0].get('text')).toMatch(/^Canceled: Practice, \w{3}, \w{3} \d+ at 6:00 PM · Rained out, makeup TBD$/);
  });

  it('cancels the rest of a series with one card and one notification, both with the note (#171)', async () => {
    const { upcoming } = await runningSeries();
    await save('alex', { action: 'cancel', eventId: upcoming[2], scope: 'following', notify: true, postToChat: true, note: 'Season over' });
    for (const id of upcoming.slice(2)) expect((await eventData(id))?.cancelNote).toBe('Season over');
    const cards = await cancelCards();
    expect(cards.map((c) => c.id)).toEqual([`${upcoming[2]}_canceled`]);
    expect(cards[0].data()).toMatchObject({ eventId: upcoming[2], seriesId: null, authorId: 'alex', canceledCount: 5 });
    expect(cards[0].get('text')).toMatch(/^Canceled: Practice, 5 events from \w{3}, \w{3} \d+ · Season over$/);
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    expect(await body(changes[0], 'sam')).toMatch(/^Canceled: Practice, 5 events from .+ · Season over$/);
  });

  it('cancels the rest of a series silently: no card, nobody told, no note kept (#171)', async () => {
    const { upcoming } = await runningSeries();
    const out = await save('alex', { action: 'cancel', eventId: upcoming[2], scope: 'following', notify: false, postToChat: false });
    expect(out.canceled).toBe(5);
    for (const id of upcoming.slice(2)) {
      const e = await eventData(id);
      expect(e?.canceledAt).toBeInstanceOf(Timestamp);
      expect(e?.cancelNote).toBeUndefined();
    }
    expect(await sends('eventChanged')).toEqual([]);
    expect(await cancelCards()).toEqual([]);
    // A dry run with the options writes and posts nothing.
    const { upcoming: more } = await runningSeries();
    const dry = await save('alex', { action: 'cancel', eventId: more[0], scope: 'this', postToChat: true, note: 'Maybe', dryRun: true });
    expect(dry.canceled).toBe(1);
    expect((await eventData(more[0]))?.canceledAt).toBeNull();
    expect(await cancelCards()).toEqual([]);
  });

  it('deletes one event with its RSVPs and skips its date, without notifying', async () => {
    const { seriesId, upcoming } = await runningSeries();
    await rsvp(upcoming[0], 'sam', 'going');
    const date = (await eventData(upcoming[0]))?.seriesDate;
    const out = await save('alex', { action: 'delete', eventId: upcoming[0], scope: 'this' });
    expect(out).toMatchObject({ removed: 1, removedRsvps: 1 });
    expect(await eventData(upcoming[0])).toBeUndefined();
    expect((await db().collection(Collections.rsvps).doc(`${upcoming[0]}_sam`).get()).exists).toBe(false);
    expect((await db().collection(Collections.eventSeries).doc(seriesId).get()).get('recurrence.skipDates')).toEqual([day(0), date]);
    expect(await sends('eventChanged')).toEqual([]);
    expect(await db().collection(Collections.auditLogs).get()).toHaveProperty('size', 0);
  });

  it('deletes the rest of a series, ending it, or the whole series when nothing is left', async () => {
    const { seriesId, past, upcoming } = await runningSeries();
    const out = await save('alex', { action: 'delete', eventId: upcoming[3], scope: 'following' });
    expect(out.removed).toBe(4);
    expect(await eventsOf(seriesId)).toHaveLength(past.length + 3);
    const fromDate = dateBefore(day(4));
    expect((await db().collection(Collections.eventSeries).doc(seriesId).get()).get('recurrence.untilDate')).toBe(fromDate);

    const next = await save('alex', { action: 'create', groupId: G, recurrence: daily(3, 3), template: template() });
    const [first] = await eventsOf(next.seriesId);
    expect((await save('alex', { action: 'delete', eventId: first.id, scope: 'following' })).removed).toBe(3);
    expect((await db().collection(Collections.eventSeries).doc(next.seriesId).get()).exists).toBe(false);
  });
});

/** A one-off event as the app writes it, starting [inMs] from now. */
function oneOff(inMs: number, extra: object = {}): Record<string, unknown> {
  const start = Date.now() + inMs;
  return {
    groupId: G, type: 'practice', title: 'Practice', description: '', location: { name: 'Riverside Park', address: '' },
    allDay: false, startAt: Timestamp.fromMillis(start), endAt: Timestamp.fromMillis(start + 5_400_000), startDate: null, endDate: null,
    timeZone: CHI, arriveMinutesBefore: null, opponent: null, homeAway: null, rsvpEnabled: true, rsvpDeadline: null,
    reminderOffsets: [60, 1440], notifyTeam: true, postToChat: true, rsvpCounts: { going: 0, maybe: 0, notGoing: 0 },
    staffCounts: { going: 0, maybe: 0, notGoing: 0 }, createdBy: 'alex', createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
    ...extra,
  };
}

/** Writes [data] to events/[id] and runs the trigger's work for it. */
async function writeEvent(id: string, data: Record<string, unknown> | null): Promise<void> {
  const ref = db().collection(Collections.events).doc(id);
  const before = (await ref.get()).data();
  if (data) await ref.set(data);
  else await ref.delete();
  await followUpEventWrite(id, before, data ?? undefined);
}

describe('the events trigger (ARCH §6.4)', () => {
  it('posts a card and tells the team about a new event, and sets the reminder', async () => {
    const data = oneOff(3 * DAY);
    await writeEvent('e1', data);
    const card = await db().collection(Collections.messages).doc('e1').get();
    expect(card.data()).toMatchObject({ type: 'event', eventId: 'e1', seriesId: null, authorId: 'alex', authorName: 'Alex' });
    expect(card.get('text')).toMatch(/^Practice · \w{3}, \w{3} \d+ at .+ · Riverside Park$/);
    // Search finds the card by its title and place (CHAT-20).
    expect(card.get('words')).toEqual(expect.arrayContaining(['practice', 'riverside', 'park']));
    const event = await eventData('e1');
    expect(event?.messageId).toBe('e1');
    expect(ms(event?.nextReminderAt)).toBe(ms(data.startAt) - 1440 * 60_000);
    expect(await centerFor('e1_created')).toEqual(['lee', 'pat', 'sam']);
    // A retried trigger posts no second card.
    await followUpEventWrite('e1', undefined, data);
    expect(await eventCards()).toHaveLength(1);
  });

  it("posts no card unless Post to chat was checked, and still tells the team (owner's request 2026-11-10)", async () => {
    await writeEvent('e1', oneOff(3 * DAY, { postToChat: false }));
    // A doc without postToChat (only Functions could write one) posts none either.
    const bare = oneOff(3 * DAY);
    delete bare.postToChat;
    await writeEvent('e2', bare);
    expect(await eventCards()).toHaveLength(0);
    expect((await eventData('e1'))?.messageId).toBeUndefined();
    expect((await eventData('e2'))?.messageId).toBeUndefined();
    expect((await sends('eventCreated')).sort()).toEqual(['e1_created', 'e2_created']);
    expect(await centerFor('e1_created')).toEqual(['lee', 'pat', 'sam']);
  });

  it("tells no one about an event made after it started, and still posts its card if asked (#17)", async () => {
    const today = dateInZone(Date.now(), CHI);
    const yesterday = dateInZone(Date.now() - DAY, CHI);
    await writeEvent('p1', oneOff(-3_600_000));
    await writeEvent('p2', oneOff(-DAY, { allDay: true, startDate: yesterday, endDate: yesterday }));
    // All day today is still ahead; so is anything later.
    await writeEvent('t1', oneOff(-60_000, { allDay: true, startDate: today, endDate: today }));
    await writeEvent('f1', oneOff(3 * DAY));
    expect((await sends('eventCreated')).sort()).toEqual(['f1_created', 't1_created']);
    expect((await eventData('p1'))?.messageId).toBe('p1');
  });

  it("tells everyone about a move, a member's own old Not going on a team included, and moves the RSVPs", async () => {
    const data = oneOff(3 * DAY, { messageId: 'e1' });
    await writeEvent('e1', data);
    await rsvp('e1', 'pat', 'not_going');
    await rsvp('e1', 'sam', 'going');
    const later = Timestamp.fromMillis(ms(data.startAt) + 1_800_000);
    await writeEvent('e1', { ...data, startAt: later, endAt: Timestamp.fromMillis(ms(later) + 3_600_000), updatedAt: Timestamp.now() });
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    // The trigger doesn't know who edited, so Alex hears too; Pat's own
    // answer doesn't count on a team (PLAYER-6).
    expect(await centerFor(changes[0])).toEqual(['alex', 'lee', 'pat', 'sam']);
    expect(await body(changes[0], 'sam')).toMatch(/^Practice moved to /);
    expect(ms((await db().collection(Collections.rsvps).doc('e1_sam').get()).get('eventStartAt'))).toBe(ms(later));
  });

  it('keeps quiet about a move saved with Notify team unchecked, and tells the team about the next one (#179)', async () => {
    const data = oneOff(3 * DAY, { messageId: 'e1' });
    await writeEvent('e1', data);
    await rsvp('e1', 'sam', 'going');
    // The app writes quietChangeAt as the write's own time, as updatedAt.
    const at = Timestamp.now();
    const later = Timestamp.fromMillis(ms(data.startAt) + 1_800_000);
    const moved = { startAt: later, endAt: Timestamp.fromMillis(ms(later) + 3_600_000) };
    await writeEvent('e1', { ...(await eventData('e1')), ...moved, location: { name: 'Field 3', address: '' }, quietChangeAt: at, updatedAt: at });
    expect(await sends('eventChanged')).toEqual([]);
    // Everything else still follows the move: the answers and the reminder.
    expect(ms((await db().collection(Collections.rsvps).doc('e1_sam').get()).get('eventStartAt'))).toBe(ms(later));
    expect(ms((await eventData('e1'))?.nextReminderAt)).toBe(ms(later) - 1440 * 60_000);
    // The next move, from an app that writes nothing of it, tells the team.
    const again = Timestamp.fromMillis(ms(later) + 1_800_000);
    await writeEvent('e1', { ...(await eventData('e1')), startAt: again, endAt: Timestamp.fromMillis(ms(again) + 3_600_000), updatedAt: Timestamp.fromMillis(ms(at) + 1000) });
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    expect(await body(changes[0], 'sam')).toMatch(/^Practice moved to /);
  });

  it("doesn't tell whoever moved it about their own change, and tells everyone else (#222)", async () => {
    const data = oneOff(3 * DAY, { messageId: 'e1' });
    await writeEvent('e1', data);
    // Alex's app says who made the edit, with its time, as updatedAt.
    const at = Timestamp.now();
    const later = Timestamp.fromMillis(ms(data.startAt) + 1_800_000);
    const to = (t: Timestamp) => ({ startAt: t, endAt: Timestamp.fromMillis(ms(t) + 3_600_000) });
    await writeEvent('e1', { ...(await eventData('e1')), ...to(later), editedBy: 'alex', editedAt: at, updatedAt: at });
    const first = await sends('eventChanged');
    expect(first).toHaveLength(1);
    expect(await centerFor(first[0])).toEqual(['lee', 'pat', 'sam']);
    // Someone who blocked Alex still hears the new time.
    await db().collection(Collections.userBlocks).doc('sam_alex').set({ uid: 'sam', blockedUid: 'alex' });
    const again = Timestamp.fromMillis(ms(at) + 1000);
    await writeEvent('e1', {
      ...(await eventData('e1')),
      ...to(Timestamp.fromMillis(ms(later) + 1_800_000)),
      editedBy: 'alex',
      editedAt: again,
      updatedAt: again,
    });
    const second = (await sends('eventChanged')).filter((k) => !first.includes(k));
    expect(await centerFor(second[0])).toEqual(['lee', 'pat', 'sam']);
    // The next edit, from an app that doesn't say whose it is, tells Alex
    // too: it may not be theirs.
    await writeEvent('e1', {
      ...(await eventData('e1')),
      ...to(later),
      updatedAt: Timestamp.fromMillis(ms(again) + 1000),
    });
    const third = (await sends('eventChanged')).filter((k) => !first.includes(k) && !second.includes(k));
    expect(await centerFor(third[0])).toEqual(['alex', 'lee', 'pat', 'sam']);
  });

  it('cancels with a notification and no more reminders', async () => {
    const data = oneOff(3 * DAY, { messageId: 'e1' });
    await writeEvent('e1', data);
    await writeEvent('e1', { ...(await eventData('e1')), canceledAt: Timestamp.now(), canceledBy: 'alex', updatedAt: Timestamp.now() });
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    expect(await centerFor(changes[0])).toEqual(['lee', 'pat', 'sam']);
    expect(await body(changes[0], 'pat')).toMatch(/^Canceled: Practice, /);
    expect((await eventData('e1'))?.nextReminderAt).toBeNull();
    // An app from before #171 says nothing about the chat: no card.
    expect(await eventCards()).toHaveLength(0);
  });

  /** Cancels one-off [id] as the app writes it, with how it asked to be done (#171). */
  const cancelOneOff = async (id: string, how: object, by = 'alex') =>
    writeEvent(id, { ...(await eventData(id)), canceledAt: Timestamp.now(), canceledBy: by, updatedAt: Timestamp.now(), ...how });

  it('cancels quietly when asked: nobody is told, and the reminders still stop (#171)', async () => {
    await writeEvent('e1', oneOff(3 * DAY, { messageId: 'e1' }));
    await cancelOneOff('e1', { cancelNotify: false, cancelPost: false });
    expect(await sends('eventChanged')).toEqual([]);
    expect(await eventCards()).toHaveLength(0);
    expect((await eventData('e1'))?.nextReminderAt).toBeNull();
    // A later edit to the canceled event still tells nobody.
    await writeEvent('e1', { ...(await eventData('e1')), location: null, updatedAt: Timestamp.now() });
    expect(await sends('eventChanged')).toEqual([]);
  });

  it("posts the canceled event's card in the chat, from whoever canceled it, with the note and no push of its own (#171)", async () => {
    await writeEvent('e1', oneOff(3 * DAY, { messageId: 'e1' }));
    await cancelOneOff('e1', { cancelNotify: true, cancelPost: true, cancelNote: ' Rained out,\n makeup TBD ' }, 'pat');
    const cards = await eventCards();
    expect(cards.map((c) => c.id)).toEqual(['e1_canceled']);
    expect(cards[0].data()).toMatchObject({
      type: 'event', eventId: 'e1', seriesId: null, authorId: 'pat', authorName: 'Pat', canceledCount: 1, groupId: G,
    });
    expect(cards[0].get('text')).toMatch(/^Canceled: Practice, \w{3}, \w{3} \d+ at .+ · Rained out, makeup TBD$/);
    // Chat search finds it by the note (CHAT-20).
    expect(cards[0].get('words')).toEqual(expect.arrayContaining(['canceled', 'practice', 'rained', 'makeup']));
    // The card is no message push; the cancel's own goes out once, with the note, and not to Pat.
    await notifyNewMessage('e1_canceled', cards[0].data(), 'Thunder', null);
    expect(await sends('message')).toEqual([]);
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    expect(await centerFor(changes[0])).toEqual(['alex', 'lee', 'sam']);
    expect(await body(changes[0], 'sam')).toMatch(/^Canceled: Practice, .+ · Rained out, makeup TBD$/);
    // A retried trigger posts no second card.
    const data = (await eventData('e1'))!;
    await followUpEventWrite('e1', { ...data, canceledAt: null, canceledBy: null }, data);
    expect(await eventCards()).toHaveLength(1);
  });

  it('posts the card without telling anyone, when only the chat was asked for (#171)', async () => {
    await writeEvent('e1', oneOff(3 * DAY, { messageId: 'e1' }));
    await cancelOneOff('e1', { cancelNotify: false, cancelPost: true });
    expect((await eventCards()).map((c) => c.id)).toEqual(['e1_canceled']);
    expect((await eventCards())[0].get('text')).toMatch(/^Canceled: Practice, \w{3}, \w{3} \d+ at [^·]+$/);
    expect(await sends('eventChanged')).toEqual([]);
  });

  it('names players for guardians (PLAYER-7)', async () => {
    const data = oneOff(3 * DAY, { groupId: Y, createdBy: 'coach', messageId: 'y1' });
    await writeEvent('y1', data);
    await rsvp('y1', 'liam', 'not_going', 'player', Y);
    await writeEvent('y1', { ...data, location: { name: 'Field 3', address: '' }, updatedAt: Timestamp.now() });
    const [key] = await sends('eventChanged');
    expect(await centerFor(key)).toEqual(['aunt', 'coach', 'dan', 'maria']);
    expect(await body(key, 'maria')).toBe('Emma: Practice location changed: Field 3');
    expect(await body(key, 'aunt')).toBe('Practice location changed: Field 3');
  });

  it("names a place that's only a pin on Google Maps, and tells the team when the pin moves (#149)", async () => {
    const pin = (placeId: string) => ({ name: '', address: '', placeId });
    await writeEvent('e1', oneOff(3 * DAY, { location: pin('ChIJpin1') }));
    const card = await db().collection(Collections.messages).doc('e1').get();
    expect(card.get('text')).toMatch(/^Practice · \w{3}, \w{3} \d+ at .+ · Pinned on Google Maps$/);
    // Moved to another place on the map, with still no name of the coach's own.
    await writeEvent('e1', { ...(await eventData('e1')), location: pin('ChIJpin2'), updatedAt: Timestamp.now() });
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    expect(await body(changes[0], 'sam')).toBe('Practice location changed: Pinned on Google Maps');
  });

  it('puts the note on where exactly after the place, and tells the team when it changes (#163)', async () => {
    const at = (note: string) => ({ name: 'Riverside Park', address: '1 River Rd', note });
    await writeEvent('e1', oneOff(3 * DAY, { location: at('Field 4') }));
    const card = await db().collection(Collections.messages).doc('e1').get();
    expect(card.get('text')).toMatch(/^Practice · \w{3}, \w{3} \d+ at .+ · Riverside Park \(Field 4\)$/);
    // Same park, another field: where to go changed.
    await writeEvent('e1', { ...(await eventData('e1')), location: at('Field 2'), updatedAt: Timestamp.now() });
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(1);
    expect(await body(changes[0], 'sam')).toBe('Practice location changed: Riverside Park (Field 2)');
  });

  it('exits early for Functions-only changes and series events, and clears RSVPs on delete', async () => {
    const data = oneOff(3 * DAY);
    await writeEvent('e1', data);
    const created = await sends('eventCreated');
    await writeEvent('e1', { ...(await eventData('e1')), rsvpCounts: { going: 3, maybe: 0, notGoing: 0 } });
    await writeEvent('s1', oneOff(3 * DAY, { seriesId: 'series' }));
    expect(await eventData('s1')).not.toHaveProperty('nextReminderAt');
    expect(await sends('eventCreated')).toEqual(created);
    expect(await sends('eventChanged')).toEqual([]);
    await rsvp('e1', 'sam', 'going');
    await writeEvent('e1', null);
    expect((await db().collection(Collections.rsvps).doc('e1_sam').get()).exists).toBe(false);
    // The card stays; the app shows the event as deleted.
    expect((await db().collection(Collections.messages).doc('e1').get()).exists).toBe(true);
  });
});

describe('one notification for events added together (#224)', () => {
  const MIN = 60_000;
  const heldId = (run: string, uid = 'alex') => `${uid}_${run}`;
  const held = async (run: string, uid = 'alex') =>
    (await db().collection(Collections.heldNotices).doc(heldId(run, uid)).get()).data();
  /** A game [weeks] weeks on, as the form saves it: in [run], with more to come or not. */
  const game = (weeks: number, run: string | null, more: boolean, extra: object = {}) =>
    oneOff(weeks * 7 * DAY, {
      type: 'game', title: `vs. Team ${weeks}`, opponent: `Team ${weeks}`, homeAway: 'home', postToChat: false,
      ...(run ? { addedWith: run, moreComing: more } : {}),
      ...extra,
    });
  const sent = () => sends('eventCreated');
  /** The app says the run is over on its last event: the form was closed, not saved. */
  const done = async (id: string) => writeEvent(id, { ...(await eventData(id)), moreComing: false, updatedAt: Timestamp.now() });
  const item = async (key: string, uid: string) =>
    (await db().collection(Collections.notifications).doc(`${key}_${uid}`).get()).data();
  const runTick = () => tick.run({ scheduleTime: new Date().toISOString() } as Parameters<typeof tick.run>[0]);

  it('tells the team once, of all of them, when the last is saved', async () => {
    await writeEvent('g1', game(1, 'g1', true));
    await writeEvent('g2', game(2, 'g1', true));
    expect(await sent()).toEqual([]);
    expect((await held('g1'))?.sendAt).toBeInstanceOf(Timestamp);
    await writeEvent('g3', game(3, 'g1', false));
    const [key, ...rest] = await sent();
    expect(rest).toEqual([]);
    expect(key).toBe('alex_g1_created_1');
    // Everyone but whoever added them, as for one event.
    expect(await centerFor(key)).toEqual(['lee', 'pat', 'sam']);
    expect(await body(key, 'pat')).toMatch(/^3 new games, \w{3} \d+ – \w{3} \d+ · First: vs\. Team 1, \w{3}, \w{3} \d+ at /);
    // It opens the Schedule, and clears with the first of them (#222).
    expect(await item(key, 'pat')).toMatchObject({ route: `/g/${G}/schedule`, targetType: 'event', targetId: 'g1' });
    expect(await held('g1')).toMatchObject({ sendAt: null, told: ['g1', 'g2', 'g3'] });
    // Each still got its own reminder time.
    expect((await eventData('g2'))?.nextReminderAt).toBeInstanceOf(Timestamp);
    // Nothing is left for the tick, and a retried trigger tells nobody again.
    expect(await sendQuietRunNotices(Date.now() + 20 * MIN)).toBe(0);
    await followUpEventWrite('g1', undefined, await eventData('g1'));
    await followUpEventWrite('g3', undefined, await eventData('g3'));
    expect(await sent()).toEqual([key]);
    expect((await held('g1'))?.sendAt).toBeNull();
  });

  it('tells the team when the form is closed instead, with an empty next event in it', async () => {
    await writeEvent('g1', game(1, 'g1', true));
    await writeEvent('g2', game(2, 'g1', true));
    await done('g2');
    expect(await sent()).toEqual(['alex_g1_created_1']);
    expect(await body('alex_g1_created_1', 'sam')).toMatch(/^2 new games, /);
    expect(await sends('eventChanged')).toEqual([]);
  });

  it('words one event alone as any new event, and opens it', async () => {
    await writeEvent('g1', game(1, 'g1', true));
    await done('g1');
    expect(await sent()).toEqual(['g1_created']);
    expect(await body('g1_created', 'pat')).toMatch(/^New game: vs\. Team 1 · /);
    expect((await item('g1_created', 'pat'))?.route).toBe(`/g/${G}/schedule/e/g1`);
  });

  it('is sent by the tick when the app is closed partway, 10 minutes after the last one', async () => {
    await writeEvent('g1', game(1, 'g1', true));
    await writeEvent('g2', game(2, 'g1', true));
    // Still adding them, as far as anyone knows.
    await runTick();
    expect(await sendQuietRunNotices(Date.now() + 9 * MIN)).toBe(0);
    expect(await sent()).toEqual([]);
    const ref = db().collection(Collections.heldNotices).doc(heldId('g1'));
    await ref.update({ sendAt: Timestamp.fromMillis(Date.now() - 1000) });
    await runTick();
    expect(await sent()).toEqual(['alex_g1_created_1']);
    expect(await body('alex_g1_created_1', 'pat')).toMatch(/^2 new games, /);
    await runTick();
    expect(await sent()).toHaveLength(1);
    // Back to the form later: the rest get one more, without the first two.
    await writeEvent('g3', game(3, 'g1', true));
    await writeEvent('g4', game(4, 'g1', false));
    expect((await sent()).sort()).toEqual(['alex_g1_created_1', 'alex_g1_created_2']);
    expect(await body('alex_g1_created_2', 'pat')).toMatch(/^2 new games, .+ · First: vs\. Team 3, /);
    // And closing the form after the tick has told everyone tells nobody.
    await done('g3');
    expect(await sent()).toHaveLength(2);
  });

  it('settles it with the triggers out of order, or two at once', async () => {
    const events = [game(1, 'g1', true), game(2, 'g1', true), game(3, 'g1', false)];
    for (const [i, e] of events.entries()) await db().collection(Collections.events).doc(`g${i + 1}`).set(e);
    // The last one's trigger first, then the others, late.
    await followUpEventWrite('g3', undefined, events[2]);
    await followUpEventWrite('g2', undefined, events[1]);
    await followUpEventWrite('g1', undefined, events[0]);
    expect(await sent()).toEqual(['alex_g1_created_1']);
    expect((await held('g1'))?.sendAt).toBeNull();
    // The tick and the last trigger at the same moment.
    for (const [i, more] of [true, false].entries()) await db().collection(Collections.events).doc(`h${i}`).set(game(i + 1, 'h0', more));
    const told = await Promise.all([sendRunNotice(G, 'alex', 'h0'), sendRunNotice(G, 'alex', 'h0')]);
    expect(told.sort()).toEqual([0, 2]);
    expect(await sent()).toHaveLength(2);
  });

  it('tells of them as they are by then: not the one deleted or canceled, and a new time only once', async () => {
    await writeEvent('g1', game(1, 'g1', true));
    await writeEvent('g2', game(2, 'g1', true));
    await writeEvent('g3', game(3, 'g1', true));
    const at = Timestamp.fromMillis(ms((await eventData('g1'))?.startAt) + 30 * MIN);
    await writeEvent('g1', { ...(await eventData('g1')), startAt: at, endAt: Timestamp.fromMillis(ms(at) + 90 * MIN), updatedAt: Timestamp.now() });
    await writeEvent('g2', { ...(await eventData('g2')), canceledAt: Timestamp.now(), canceledBy: 'alex', updatedAt: Timestamp.now() });
    await writeEvent('g3', null);
    // Nobody knows of them yet, so nobody is told they changed.
    expect(await sends('eventChanged')).toEqual([]);
    await writeEvent('g4', game(4, 'g1', false));
    expect(await sent()).toEqual(['alex_g1_created_1']);
    expect(await body('alex_g1_created_1', 'pat')).toMatch(/^2 new games, .+ · First: vs\. Team 1, /);
    // Once they know, a change is news again.
    await writeEvent('g4', { ...(await eventData('g4')), location: { name: 'Field 9', address: '' }, updatedAt: Timestamp.now() });
    expect(await sends('eventChanged')).toHaveLength(1);
  });

  it('leaves out the ones saved with Notify team off or already over, and still tells of the rest', async () => {
    await writeEvent('g1', game(1, 'g1', true));
    await writeEvent('g2', game(2, 'g1', true, { notifyTeam: false }));
    await writeEvent('p1', game(1, 'g1', true, { startAt: Timestamp.fromMillis(Date.now() - DAY), endAt: Timestamp.fromMillis(Date.now() - DAY + 3_600_000) }));
    // The last one tells nobody of itself, and lets the others go.
    await writeEvent('g3', game(3, 'g1', false, { notifyTeam: false }));
    expect(await sent()).toEqual(['g1_created']);
    // A run with Notify team off throughout holds nothing.
    await writeEvent('q1', game(1, 'q1', true, { notifyTeam: false }));
    expect(await held('q1')).toBeUndefined();
    await writeEvent('q2', game(2, 'q1', false, { notifyTeam: false }));
    expect(await sent()).toEqual(['g1_created']);
  });

  it("never mixes in another person's events, another team's, or old ones", async () => {
    await team(Y);
    await person(Y, 'alex', 'admin');
    await person(Y, 'kim');
    await writeEvent('g1', game(1, 'g1', true));
    // Pat names Alex's run on their own event, and Alex's own on the other team.
    await writeEvent('p1', game(2, 'g1', true, { createdBy: 'pat' }));
    await writeEvent('y1', game(2, 'g1', true, { groupId: Y }));
    await writeEvent('old', game(5, 'g1', true, { createdAt: Timestamp.fromMillis(Date.now() - 2 * DAY) }));
    expect(await sendRunNotice(G, 'alex', 'g1')).toBe(1);
    expect(await sent()).toEqual(['g1_created']);
    expect(await centerFor('g1_created')).toEqual(['lee', 'pat', 'sam']);
  });

  it('puts one that fails off to the next tick, without holding up the others', async () => {
    await writeEvent('g1', game(1, 'g1', true));
    // A record with no run in it, which can't be read.
    await db().collection(Collections.heldNotices).doc('bad').set({ groupId: G, uid: 'alex', run: 'x', told: 7, sendAt: Timestamp.fromMillis(1) });
    await writeEvent('x', game(1, 'x', true, { notifyTeam: false }));
    expect(await sendQuietRunNotices(Date.now() + 11 * MIN)).toBe(1);
    expect(await sent()).toEqual(['g1_created']);
  });

  it('says nothing about events a restore puts back (#162)', async () => {
    const at = Timestamp.now();
    await writeEvent('g1', game(1, 'g1', true, { restoring: at }));
    expect(await held('g1')).toBeUndefined();
    expect(await sent()).toEqual([]);
  });
});

describe('reminders already due when an event is saved (#180)', () => {
  it("skips a new event's reminder that had already passed, and keeps the next", async () => {
    // Saved 2 minutes after its 1-day reminder's time.
    await writeEvent('e1', oneOff(DAY - 2 * 60_000));
    const e1 = await eventData('e1');
    expect(ms(e1?.nextReminderAt)).toBe(ms(e1?.startAt) - 60 * 60_000);
    await writeEvent('e2', oneOff(DAY - 2 * 60_000, { reminderOffsets: [1440] }));
    // No reminder time: the field is left unset, as on an event with none.
    expect((await eventData('e2'))?.nextReminderAt ?? null).toBeNull();
    // The tick sends nothing for them now.
    await sendDueReminders();
    expect(await sends('eventReminder')).toEqual([]);
  });

  it('keeps one the event already had through an edit, and skips one a move made', async () => {
    // A 1-day reminder that fell due 2 minutes ago, before the tick sent it.
    const due = oneOff(DAY - 2 * 60_000, { reminderOffsets: [1440] });
    const ref = db().collection(Collections.events).doc('e1');
    await ref.set({ ...due, nextReminderAt: Timestamp.fromMillis(Date.now() - 2 * 60_000) });
    await writeEvent('e1', { ...(await eventData('e1')), title: 'Scrimmage', updatedAt: Timestamp.now() });
    expect(ms((await eventData('e1'))?.nextReminderAt)).toBe(ms(due.startAt) - DAY);
    // Another event, a week out, moved to where its reminder is 2 minutes past.
    await writeEvent('e2', oneOff(7 * DAY, { reminderOffsets: [1440] }));
    const start = Timestamp.fromMillis(Date.now() + DAY - 2 * 60_000);
    await writeEvent('e2', { ...(await eventData('e2')), startAt: start, endAt: Timestamp.fromMillis(ms(start) + 5_400_000), updatedAt: Timestamp.now() });
    expect((await eventData('e2'))?.nextReminderAt).toBeNull();
  });
});

describe('reminder times from fresh data (SCHED-8)', () => {
  it('works the trigger out from the event as it is now, not a late snapshot', async () => {
    const data = oneOff(3 * DAY);
    await writeEvent('e1', data);
    // A later edit moved it a day on; this trigger run still carries an older title edit.
    const moved = Timestamp.fromMillis(ms(data.startAt) + DAY);
    const current = { ...(await eventData('e1')), startAt: moved, endAt: Timestamp.fromMillis(ms(moved) + 5_400_000) };
    await db().collection(Collections.events).doc('e1').set(current);
    await followUpEventWrite('e1', data, { ...data, title: 'Scrimmage', updatedAt: Timestamp.now() });
    expect(ms((await eventData('e1'))?.nextReminderAt)).toBe(ms(moved) - 1440 * 60_000);
  });

  it("leaves the tick's write to the edit that moved the event meanwhile", async () => {
    const data = oneOff(30 * 60_000, { reminderOffsets: [60], nextReminderAt: Timestamp.fromMillis(Date.now() - 60_000) });
    const ref = db().collection(Collections.events).doc('e1');
    await ref.set(data);
    const seen = eventView(data);
    // Moved to tomorrow, with the trigger's new reminder time, before the tick writes.
    const moved = Date.now() + DAY;
    await ref.update({ startAt: Timestamp.fromMillis(moved), endAt: Timestamp.fromMillis(moved + 3_600_000), nextReminderAt: Timestamp.fromMillis(moved - 3_600_000) });
    await settleNextReminder(ref, seen, Date.now(), 0);
    expect(ms((await eventData('e1'))?.nextReminderAt)).toBe(moved - 3_600_000);
    // Unchanged since the tick read it: moves on to the next one (none).
    await ref.set(data);
    await settleNextReminder(ref, seen, Date.now(), 0);
    expect((await eventData('e1'))?.nextReminderAt).toBeNull();
  });
});

describe('removing a player (PLAYER-2)', () => {
  it("deletes the player's answers to upcoming events, and keeps past ones", async () => {
    await db().collection(Collections.events).doc('y1').set(oneOff(DAY, { groupId: Y }));
    await db().collection(Collections.events).doc('y0').set(oneOff(-DAY, { groupId: Y }));
    await rsvp('y1', 'emma', 'going', 'player', Y);
    await rsvp('y1', 'liam', 'going', 'player', Y);
    await rsvp('y0', 'emma', 'going', 'player', Y);
    await removePlayer(Y, 'emma');
    expect((await db().collection(Collections.rsvps).doc('y1_emma').get()).exists).toBe(false);
    expect((await db().collection(Collections.rsvps).doc('y0_emma').get()).exists).toBe(true);
    // The RSVP trigger then recounts.
    await recountEventRsvps('y1');
    expect((await eventData('y1'))?.rsvpCounts).toEqual({ going: 1, maybe: 0, notGoing: 0 });
  });
});

describe('RSVP counts (SCHED-1, PLAYER-6)', () => {
  it("counts members' own answers apart, as others, on an old 'members' event too", async () => {
    await db().collection(Collections.events).doc('e1').set(oneOff(DAY, { rsvpFor: 'members' }));
    await rsvp('e1', 'pat', 'going');
    await rsvp('e1', 'sam', 'going');
    await rsvp('e1', 'lee', 'not_going');
    await recountEventRsvps('e1');
    expect(await eventData('e1')).toMatchObject({
      rsvpCounts: { going: 0, maybe: 0, notGoing: 0 },
      staffCounts: { going: 2, maybe: 0, notGoing: 1 },
    });
    await rsvp('e1', 'sam', 'maybe');
    await recountEventRsvps('e1');
    expect((await eventData('e1'))?.staffCounts).toEqual({ going: 1, maybe: 1, notGoing: 1 });
  });

  it('counts players, and everyone else apart, on every event (D34)', async () => {
    await db().collection(Collections.events).doc('y1').set(oneOff(DAY, { groupId: Y }));
    await rsvp('y1', 'emma', 'going', 'player', Y);
    await rsvp('y1', 'liam', 'maybe', 'player', Y);
    await rsvp('y1', 'coach', 'going', 'member', Y);
    await recountEventRsvps('y1');
    expect(await eventData('y1')).toMatchObject({
      rsvpCounts: { going: 1, maybe: 1, notGoing: 0 },
      staffCounts: { going: 1, maybe: 0, notGoing: 0 },
    });
  });

  it('does nothing for a deleted event', async () => {
    await rsvp('gone', 'sam', 'going');
    await expect(recountEventRsvps('gone')).resolves.toBeUndefined();
  });
});

describe("coaches hear when a player can't go (#197)", () => {
  const HOUR = 3_600_000;
  const NAMES: Record<string, string> = { emma: 'Emma Ruiz', liam: 'Liam Ruiz', ava: 'Ava Lee' };
  /** A player's answer to y1 as the app writes it, given by [by] just now. */
  const answer = (playerId: string, status: string, by = 'maria', extra: object = {}) => ({
    eventId: 'y1', groupId: Y, participantType: 'player', participantId: playerId, participantName: NAMES[playerId],
    eventStartAt: Timestamp.now(), status, note: '', guests: 0, respondedBy: by, updatedAt: Timestamp.now(), ...extra,
  });
  /** The trigger's work for [playerId]'s answer changing from [was] to [now]; who the push was for, sorted. */
  const tell = async (playerId: string, was: string | null, now: string, by = 'maria', extra: object = {}) =>
    (await alertCoachesOfNotGoing(`y1_${playerId}`, was ? answer(playerId, was, by) : undefined, answer(playerId, now, by, extra))).sort();
  const event = (inMs: number, extra: object = {}) =>
    db().collection(Collections.events).doc('y1').set(oneOff(inMs, { groupId: Y, createdBy: 'coach', ...extra }));
  const member = (uid: string) => db().collection(Collections.groupMembers).doc(groupMemberId(Y, uid));

  // The Tigers get an owner and a parent who helps coach, beside the admin
  // (coach), two parents (maria, dan) and an aunt; practice is in 6 hours.
  beforeEach(async () => {
    await person(Y, 'olive', 'owner');
    await person(Y, 'kim');
    await member('kim').update({ coach: true });
    await event(6 * HOUR);
  });

  it("tells the owner, the admins and the coaches, and nobody else, when a player who had no answer can't go", async () => {
    expect(await tell('emma', null, 'not_going')).toEqual(['coach', 'kim', 'olive']);
    const [key] = await sends('playerNotGoing');
    expect(key).toMatch(/^y1_emma_out_\d+$/);
    // In their notification centers too, and nobody else's: not the
    // parent who answered, the other parents, or the aunt.
    expect(await centerFor(key)).toEqual(['coach', 'kim', 'olive']);
    expect(await body(key, 'olive')).toMatch(/^Emma Ruiz can't go: Practice (today|tomorrow) at \d+:\d\d [AP]M$/);
    const item = (await db().collection(Collections.notifications).doc(`${key}_olive`).get()).data();
    expect(item).toMatchObject({ type: 'playerNotGoing', groupId: Y, route: `/g/${Y}/schedule/e/y1`, actorId: null, targetType: 'event', targetId: 'y1' });
  });

  it('says what the answer was when it changed, and tells them of Going changed to Maybe', async () => {
    await tell('emma', 'going', 'not_going');
    const [first] = await sends('playerNotGoing');
    expect(await body(first, 'coach')).toMatch(/^Emma Ruiz changed from Going to Can't go: Practice (today|tomorrow) at /);
    expect(await tell('liam', 'maybe', 'not_going')).toEqual(['coach', 'kim', 'olive']);
    expect(await tell('ava', 'going', 'maybe', 'dan')).toEqual(['coach', 'kim', 'olive']);
    const bodies = await Promise.all((await sends('playerNotGoing')).map((k) => body(k, 'coach')));
    expect(bodies.some((b) => b.startsWith("Liam Ruiz changed from Maybe to Can't go: Practice "))).toBe(true);
    expect(bodies.some((b) => b.startsWith('Ava Lee changed from Going to Maybe: Practice '))).toBe(true);
  });

  it("tells nobody of any other change, or of an answer that isn't a player's", async () => {
    expect(await tell('emma', null, 'going')).toEqual([]);
    expect(await tell('emma', null, 'maybe')).toEqual([]);
    expect(await tell('emma', 'not_going', 'maybe')).toEqual([]);
    expect(await tell('emma', 'not_going', 'going')).toEqual([]);
    expect(await tell('emma', 'maybe', 'going')).toEqual([]);
    // A note added to an answer that was already Can't go.
    expect(await tell('emma', 'not_going', 'not_going', 'maria', { note: 'Sick' })).toEqual([]);
    // An answer cleared: the document is gone.
    expect(await alertCoachesOfNotGoing('y1_emma', answer('emma', 'going'), undefined)).toEqual([]);
    // A parent's own answer, and a coach's.
    const own = (uid: string) => ({ ...answer('emma', 'not_going', uid), participantType: 'member', participantId: uid, participantName: uid });
    expect(await alertCoachesOfNotGoing('y1_maria', undefined, own('maria'))).toEqual([]);
    expect(await alertCoachesOfNotGoing('y1_kim', { ...own('kim'), status: 'going' }, own('kim'))).toEqual([]);
    expect(await sends('playerNotGoing')).toEqual([]);
  });

  it("doesn't tell the one who gave the answer: a coach answering for a player", async () => {
    // Kim is Emma's parent too, and says Emma can't go.
    expect(await tell('emma', 'going', 'not_going', 'kim')).toEqual(['coach', 'olive']);
    const [key] = await sends('playerNotGoing');
    expect(await centerFor(key)).toEqual(['coach', 'olive']);
    // The admin marks Ava out from the roster's side: the others hear.
    expect(await tell('ava', null, 'not_going', 'coach')).toEqual(['kim', 'olive']);
  });

  it('goes by the window the team picked: 24 hours unless its admins chose 12, 48 or any time (TEAM-5)', async () => {
    const group = db().collection(Collections.groups).doc(Y);
    // 30 hours out: outside 24 hours, the default.
    await event(30 * HOUR);
    expect(await tell('emma', null, 'not_going')).toEqual([]);
    expect(await sends('playerNotGoing')).toEqual([]);
    await group.update({ notGoingAlertHours: 48 });
    expect(await tell('emma', null, 'not_going')).toEqual(['coach', 'kim', 'olive']);
    // A week out: only any time (0) reaches that far.
    await event(7 * DAY);
    expect(await tell('liam', null, 'not_going')).toEqual([]);
    await group.update({ notGoingAlertHours: 0 });
    expect(await tell('liam', null, 'not_going')).toEqual(['coach', 'kim', 'olive']);
    // 18 hours out, with 12 picked: too early. A number that isn't a
    // choice reads as 24.
    await event(18 * HOUR);
    await group.update({ notGoingAlertHours: 12 });
    expect(await tell('ava', null, 'not_going', 'dan')).toEqual([]);
    await group.update({ notGoingAlertHours: 7 });
    expect(await tell('ava', null, 'not_going', 'dan')).toEqual(['coach', 'kim', 'olive']);
  });

  it("tells nobody once the event has started, or when it's canceled, deleted, or another team's", async () => {
    await db().collection(Collections.groups).doc(Y).update({ notGoingAlertHours: 0 });
    await event(-10 * 60_000);
    expect(await tell('emma', 'going', 'not_going')).toEqual([]);
    await event(6 * HOUR, { canceledAt: Timestamp.now() });
    expect(await tell('emma', 'going', 'not_going')).toEqual([]);
    await event(6 * HOUR, { groupId: G });
    expect(await tell('emma', 'going', 'not_going')).toEqual([]);
    await db().collection(Collections.events).doc('y1').delete();
    expect(await tell('emma', 'going', 'not_going')).toEqual([]);
    expect(await sends('playerNotGoing')).toEqual([]);
  });

  it("each coach's own switch turns the push off and keeps the item in the center (NOTIF-4)", async () => {
    await db().collection(Collections.users).doc('kim').update({ 'notificationPrefs.playerNotGoing': false });
    expect(await tell('emma', 'going', 'not_going')).toEqual(['coach', 'olive']);
    const [key] = await sends('playerNotGoing');
    expect(await centerFor(key)).toEqual(['coach', 'kim', 'olive']);
  });

  it('pushes at Important only, and not to a coach who turned the team off or muted it (NOTIF-3)', async () => {
    await member('olive').update({ notificationLevel: 'important' });
    await member('coach').update({ notificationLevel: 'none' });
    await member('kim').update({ mutedUntil: Timestamp.fromMillis(Date.now() + HOUR) });
    expect(await tell('emma', 'going', 'not_going')).toEqual(['olive']);
    const [key] = await sends('playerNotGoing');
    expect(await centerFor(key)).toEqual(['coach', 'kim', 'olive']);
  });

  it('tells them once for an answer, however often the trigger runs, and again for the next change of mind', async () => {
    const at = Timestamp.fromMillis(Date.now() - 5_000);
    const out = answer('emma', 'not_going', 'maria', { updatedAt: at });
    expect(await alertCoachesOfNotGoing('y1_emma', answer('emma', 'going'), out)).toHaveLength(3);
    expect(await alertCoachesOfNotGoing('y1_emma', answer('emma', 'going'), out)).toEqual([]);
    expect(await sends('playerNotGoing')).toHaveLength(1);
    // Back to Going, then out again a moment later: news again.
    expect(await tell('emma', 'not_going', 'going')).toEqual([]);
    expect(await tell('emma', 'going', 'not_going')).toHaveLength(3);
    expect(await sends('playerNotGoing')).toHaveLength(2);
  });

  it('skips answers a restore puts back, and one written too long ago to be news (#162)', async () => {
    // An old answer, written again as it was.
    const old = answer('emma', 'not_going', 'maria', { updatedAt: Timestamp.fromMillis(Date.now() - 11 * 60_000) });
    expect(await alertCoachesOfNotGoing('y1_emma', undefined, old)).toEqual([]);
    // A restore under way marks the team, and the events it writes.
    await db().collection(Collections.groups).doc(Y).update({ restoring: 'r1' });
    expect(await tell('emma', null, 'not_going')).toEqual([]);
    await db().collection(Collections.groups).doc(Y).update({ restoring: null });
    await event(6 * HOUR, { restoring: 'r1' });
    expect(await tell('emma', null, 'not_going')).toEqual([]);
    expect(await sends('playerNotGoing')).toEqual([]);
  });

  it('counts an all-day event through its first day', async () => {
    await db().collection(Collections.groups).doc(Y).update({ notGoingAlertHours: 0 });
    const allDay = (d: string) =>
      event(0, { allDay: true, startDate: d, endDate: d, startAt: Timestamp.fromMillis(wallTimeToMs(d, '00:00', CHI)), title: 'Tournament' });
    // Today's tournament has no start time: it's still ahead all day.
    await allDay(day(0));
    expect(await tell('emma', null, 'not_going')).toEqual(['coach', 'kim', 'olive']);
    const [key] = await sends('playerNotGoing');
    expect(await body(key, 'coach')).toBe("Emma Ruiz can't go: Tournament today");
    // Yesterday's is over.
    await allDay(day(-1));
    expect(await tell('liam', null, 'not_going')).toEqual([]);
  });
});

describe('notes on answers (#198)', () => {
  const HOUR = 3_600_000;
  const NAMES: Record<string, string> = { emma: 'Emma Ruiz', liam: 'Liam Ruiz', ava: 'Ava Lee' };
  const answers = () => db().collection(Collections.rsvps);
  const notes = () => db().collection(Collections.rsvpNotes);
  /** A player's answer to y1 as the app writes it, given by [by] at [at]. */
  const answer = (playerId: string, status: string, at = Timestamp.now(), by = 'maria') => ({
    eventId: 'y1', groupId: Y, participantType: 'player', participantId: playerId, participantName: NAMES[playerId],
    eventStartAt: Timestamp.now(), status, note: '', guests: 0, respondedBy: by, updatedAt: at,
  });
  /** A note on [playerId]'s answer to y1, written by [by] at [at]. */
  const note = (playerId: string, text: string, at = Timestamp.now(), by = 'maria') => ({
    eventId: 'y1', groupId: Y, participantType: 'player', participantId: playerId, note: text,
    updatedBy: by, updatedAt: at, eventStartAt: Timestamp.now(),
  });
  const event = (inMs: number, extra: object = {}) =>
    db().collection(Collections.events).doc('y1').set(oneOff(inMs, { groupId: Y, createdBy: 'coach', ...extra }));

  beforeEach(async () => {
    await person(Y, 'olive', 'owner');
    await event(6 * HOUR);
  });

  it("carries the note on the coaches' alert when it's there with the late Can't go", async () => {
    await notes().doc('y1_emma').set(note('emma', 'Out of town'));
    const out = answer('emma', 'not_going');
    await answers().doc('y1_emma').set(out);
    expect((await alertCoachesOfNotGoing('y1_emma', answer('emma', 'going'), out)).sort()).toEqual(['coach', 'olive']);
    const [key] = await sends('playerNotGoing');
    expect(await body(key, 'olive')).toMatch(
      /^Emma Ruiz changed from Going to Can't go: Practice (today|tomorrow) at \d+:\d\d [AP]M · "Out of town"$/,
    );
  });

  it('tells the coaches once of a note added just after the answer they were told of', async () => {
    const answeredAt = Timestamp.fromMillis(Date.now() - 20_000);
    const out = answer('emma', 'not_going', answeredAt);
    await answers().doc('y1_emma').set(out);
    expect(await alertCoachesOfNotGoing('y1_emma', undefined, out)).toHaveLength(2);
    const added = note('emma', 'Out of town');
    expect((await alertCoachesOfNote('y1_emma', undefined, added)).sort()).toEqual(['coach', 'olive']);
    const keys = (await sends('playerNotGoing')).sort();
    expect(keys).toHaveLength(2);
    const followUp = keys.find((k) => k.endsWith('_note'))!;
    expect(followUp).toBe(`y1_emma_out_${answeredAt.toMillis()}_note`);
    expect(await body(followUp, 'coach')).toMatch(/^Emma Ruiz's note: "Out of town" · Practice (today|tomorrow) at /);
    // Edited again: once is enough; the event's page has the latest.
    expect(await alertCoachesOfNote('y1_emma', added, note('emma', 'Back by 7'))).toEqual([]);
    expect(await sends('playerNotGoing')).toHaveLength(2);
  });

  it('tells nobody of a note once a super admin has archived the team (#203)', async () => {
    const out = answer('emma', 'not_going', Timestamp.fromMillis(Date.now() - 20_000));
    await answers().doc('y1_emma').set(out);
    expect(await alertCoachesOfNotGoing('y1_emma', undefined, out)).toHaveLength(2);
    await db().collection(Collections.groups).doc(Y).update({ hiddenAt: Timestamp.now() });
    expect(await alertCoachesOfNote('y1_emma', undefined, note('emma', 'Out of town'))).toEqual([]);
    expect(await sends('playerNotGoing')).toHaveLength(1);
    // Nor of another late Can't go.
    const liam = answer('liam', 'not_going');
    await answers().doc('y1_liam').set(liam);
    expect(await alertCoachesOfNotGoing('y1_liam', answer('liam', 'going'), liam)).toEqual([]);
  });

  it("doesn't follow up without an alert, on the same words, a removed note, an old one, or after the start", async () => {
    // Going: no alert went, so no note follows it.
    await answers().doc('y1_liam').set(answer('liam', 'going', Timestamp.fromMillis(Date.now() - 20_000)));
    expect(await alertCoachesOfNote('y1_liam', undefined, note('liam', 'Late'))).toEqual([]);
    // Out, and told.
    const out = answer('emma', 'not_going', Timestamp.fromMillis(Date.now() - 20_000));
    await answers().doc('y1_emma').set(out);
    await alertCoachesOfNotGoing('y1_emma', undefined, out);
    const same = note('emma', 'Sick');
    expect(await alertCoachesOfNote('y1_emma', same, { ...same, updatedAt: Timestamp.now() })).toEqual([]);
    expect(await alertCoachesOfNote('y1_emma', same, undefined)).toEqual([]);
    // Saved with the answer: the alert carried it.
    expect(await alertCoachesOfNote('y1_emma', undefined, note('emma', 'Sick', out.updatedAt))).toEqual([]);
    // A restore's note, written as it was long ago.
    expect(await alertCoachesOfNote('y1_emma', undefined, note('emma', 'Sick', Timestamp.fromMillis(Date.now() - 11 * 60_000)))).toEqual([]);
    // A member's own note.
    expect(await alertCoachesOfNote('y1_maria', undefined, { ...note('emma', 'Sick'), participantType: 'member', participantId: 'maria' })).toEqual([]);
    // Started, or canceled.
    await event(-60_000);
    expect(await alertCoachesOfNote('y1_emma', undefined, note('emma', 'Sick'))).toEqual([]);
    await event(6 * HOUR, { canceledAt: Timestamp.now() });
    expect(await alertCoachesOfNote('y1_emma', undefined, note('emma', 'Sick'))).toEqual([]);
    expect((await sends('playerNotGoing')).filter((k) => k.endsWith('_note'))).toEqual([]);
  });

  it("doesn't tell the one who wrote the note", async () => {
    const out = answer('emma', 'not_going', Timestamp.fromMillis(Date.now() - 20_000), 'coach');
    await answers().doc('y1_emma').set(out);
    await alertCoachesOfNotGoing('y1_emma', undefined, out);
    expect(await alertCoachesOfNote('y1_emma', undefined, note('emma', 'Sick', Timestamp.now(), 'olive'))).toEqual(['coach']);
  });

  it("moves a note saved on the answer before #198 to its own record, and off the answer", async () => {
    const at = Timestamp.fromMillis(Date.now() - DAY);
    const old = { ...answer('emma', 'going', at), note: 'Leaving at halftime' };
    await answers().doc('y1_emma').set(old);
    expect(await moveOldRsvpNote('y1_emma', undefined, old)).toBe(true);
    expect((await answers().doc('y1_emma').get()).get('note')).toBe('');
    expect((await notes().doc('y1_emma').get()).data()).toMatchObject({
      eventId: 'y1', groupId: Y, participantType: 'player', participantId: 'emma', note: 'Leaving at halftime',
      updatedBy: 'maria', updatedAt: at,
    });
    // The write that took it off moves nothing.
    expect(await moveOldRsvpNote('y1_emma', old, { ...old, note: '' })).toBe(false);
  });

  it('keeps a newer note, moves a cleared answer\'s note, and leaves a changed answer to its next write', async () => {
    const old = { ...answer('liam', 'going'), note: 'Old words' };
    await answers().doc('y1_liam').set(old);
    await notes().doc('y1_liam').set(note('liam', 'Newer words'));
    expect(await moveOldRsvpNote('y1_liam', undefined, old)).toBe(true);
    expect((await notes().doc('y1_liam').get()).get('note')).toBe('Newer words');
    expect((await answers().doc('y1_liam').get()).get('note')).toBe('');
    // Cleared with its note still on it: the note stays (SCHED-5).
    const gone = { ...answer('ava', 'maybe'), note: 'Maybe late' };
    expect(await moveOldRsvpNote('y1_ava', gone, undefined)).toBe(true);
    expect((await notes().doc('y1_ava').get()).get('note')).toBe('Maybe late');
    // The answer changed again meanwhile: that write's trigger moves it.
    await answers().doc('y1_emma').set({ ...answer('emma', 'going'), note: 'Other' });
    expect(await moveOldRsvpNote('y1_emma', undefined, { ...answer('emma', 'going'), note: 'Stale' })).toBe(false);
    expect((await notes().doc('y1_emma').get()).exists).toBe(false);
  });

  it('go with their event, their removed player, and follow a moved event', async () => {
    await notes().doc('y1_emma').set(note('emma', 'Sick'));
    await notes().doc('y1_liam').set(note('liam', 'Late'));
    const moved = Timestamp.fromMillis(Date.now() + 2 * DAY);
    await refreshRsvpStartTimes(new Map([['y1', moved]]));
    expect(ms((await notes().doc('y1_emma').get()).get('eventStartAt'))).toBe(moved.toMillis());
    await removePlayer(Y, 'emma');
    expect((await notes().doc('y1_emma').get()).exists).toBe(false);
    expect((await notes().doc('y1_liam').get()).exists).toBe(true);
    await deleteEventRsvps(['y1']);
    expect((await notes().doc('y1_liam').get()).exists).toBe(false);
  });

  it("moves a member's note to their player's row with their answer, unless the player has one", async () => {
    const upcoming = Timestamp.fromMillis(Date.now() + DAY);
    const own = (uid: string, eventId: string) => ({
      eventId, groupId: Y, participantType: 'member', participantId: uid, participantName: uid, eventStartAt: upcoming,
      status: 'going', note: '', guests: 0, respondedBy: uid, updatedAt: Timestamp.now(),
    });
    await db().collection(Collections.events).doc('y2').set(oneOff(DAY, { groupId: Y }));
    await db().collection(Collections.events).doc('y3').set(oneOff(DAY, { groupId: Y }));
    await answers().doc('y2_dan').set(own('dan', 'y2'));
    await answers().doc('y3_dan').set(own('dan', 'y3'));
    await notes().doc('y2_dan').set({ ...note('ava', 'Mine'), eventId: 'y2', participantType: 'member', participantId: 'dan' });
    await notes().doc('y3_dan').set({ ...note('ava', 'Mine too'), eventId: 'y3', participantType: 'member', participantId: 'dan' });
    await answers().doc('y3_ava').set({ ...answer('ava', 'maybe'), eventId: 'y3' });
    await notes().doc('y3_ava').set({ ...note('ava', 'Theirs'), eventId: 'y3' });
    await moveMemberRsvpsToPlayer(Y, 'dan', { id: 'ava', name: 'Ava Lee' });
    expect((await notes().doc('y2_ava').get()).data()).toMatchObject({ note: 'Mine', participantType: 'player', participantId: 'ava' });
    expect((await notes().doc('y3_ava').get()).get('note')).toBe('Theirs');
    expect((await notes().doc('y2_dan').get()).exists).toBe(false);
    expect((await notes().doc('y3_dan').get()).exists).toBe(false);
  });
});

// Coaches RSVP too (#199): a team setting. With it on, each coach has
// their own answer, which decides what they hear about the event, and a
// late Can't go of theirs tells the other coaches and admins.
describe('coaches RSVP too (#199)', () => {
  const HOUR = 3_600_000;
  /** When the Tigers turned it on: three days ago. */
  const SINCE = Timestamp.fromMillis(Date.now() - 3 * DAY);
  const group = () => db().collection(Collections.groups).doc(Y);
  const member = (uid: string) => db().collection(Collections.groupMembers).doc(groupMemberId(Y, uid));
  const event = (id: string, inMs: number, extra: object = {}) =>
    db().collection(Collections.events).doc(id).set(oneOff(inMs, { groupId: Y, createdBy: 'coach', ...extra }));
  const NAME = (uid: string) => uid[0].toUpperCase() + uid.slice(1);
  /** [uid]'s own answer to y1 as the app writes it, given by [by] at [at]. */
  const own = (uid: string, status: string, by = uid, at = Timestamp.now()) => ({
    eventId: 'y1', groupId: Y, participantType: 'member', participantId: uid, participantName: NAME(uid),
    eventStartAt: Timestamp.now(), status, note: '', guests: 0, respondedBy: by, updatedAt: at,
  });
  /** Saves [uid]'s own answer to [eventId], given at [at]. */
  const answerAs = (eventId: string, uid: string, status: string, at = Timestamp.now()) =>
    db().collection(Collections.rsvps).doc(`${eventId}_${uid}`).set({ ...own(uid, status, uid, at), eventId });
  /** The trigger's work for [uid]'s own answer changing from [was] to [now]; who the push was for, sorted. */
  const tell = async (uid: string, was: string | null, now: string, by = uid) =>
    (await alertCoachesOfNotGoing(`y1_${uid}`, was ? own(uid, was, by) : undefined, own(uid, now, by))).sort();
  const runTick = () => tick.run({ scheduleTime: new Date().toISOString() } as Parameters<typeof tick.run>[0]);

  // The Tigers: Olive owns the team, so coaches until someone says
  // otherwise; Kim is a parent the admins marked Coach; "coach" is an
  // admin who isn't marked Coach; Maria (Emma, Liam) and Dan (Ava) are
  // parents; the aunt is here for nobody. Practice is in 6 hours.
  beforeEach(async () => {
    await person(Y, 'olive', 'owner');
    await person(Y, 'kim');
    await member('kim').update({ coach: true });
    await group().update({ coachesRsvp: true, coachesRsvpSince: SINCE });
    await event('y1', 6 * HOUR);
  });

  it("tells the other coaches and admins of a coach's late Can't go, named as a coach, and not the coach", async () => {
    expect(await tell('kim', null, 'not_going')).toEqual(['coach', 'olive']);
    const [key] = await sends('playerNotGoing');
    expect(key).toMatch(/^y1_kim_out_\d+$/);
    expect(await centerFor(key)).toEqual(['coach', 'olive']);
    expect(await body(key, 'olive')).toMatch(/^Coach Kim can't go: Practice (today|tomorrow) at \d+:\d\d [AP]M$/);
    const item = (await db().collection(Collections.notifications).doc(`${key}_olive`).get()).data();
    expect(item).toMatchObject({ type: 'playerNotGoing', groupId: Y, route: `/g/${Y}/schedule/e/y1`, actorId: null, targetType: 'event', targetId: 'y1' });
    // The owner, who coaches until someone says otherwise: Kim and the admin hear.
    expect(await tell('olive', 'going', 'not_going')).toEqual(['coach', 'kim']);
    // Going changed to Maybe, as for a player.
    await db().collection(Collections.notifyLog).doc(key).delete();
    expect(await tell('kim', 'going', 'maybe')).toEqual(['coach', 'olive']);
    const bodies = await Promise.all((await sends('playerNotGoing')).map((k) => body(k, 'coach')));
    expect(bodies.some((b) => b.startsWith("Coach Olive changed from Going to Can't go: Practice "))).toBe(true);
    expect(bodies.some((b) => b.startsWith('Coach Kim changed from Going to Maybe: Practice '))).toBe(true);
  });

  it("doesn't tell the admin who answered for the coach, nor the coach", async () => {
    expect(await tell('kim', null, 'not_going', 'coach')).toEqual(['olive']);
    const [key] = await sends('playerNotGoing');
    expect(await centerFor(key)).toEqual(['olive']);
  });

  it("carries the coach's note, and follows up once on one added just after", async () => {
    await db().collection(Collections.rsvpNotes).doc('y1_olive').set({
      eventId: 'y1', groupId: Y, participantType: 'member', participantId: 'olive', note: 'Out of town',
      updatedBy: 'olive', updatedAt: Timestamp.now(), eventStartAt: Timestamp.now(),
    });
    expect(await tell('olive', null, 'not_going')).toEqual(['coach', 'kim']);
    const [first] = await sends('playerNotGoing');
    expect(await body(first, 'kim')).toMatch(/^Coach Olive can't go: Practice (today|tomorrow) at \d+:\d\d [AP]M · "Out of town"$/);

    // Kim says Can't go, and a moment later says why.
    const answeredAt = Timestamp.fromMillis(Date.now() - 20_000);
    const out = own('kim', 'not_going', 'kim', answeredAt);
    await db().collection(Collections.rsvps).doc('y1_kim').set(out);
    expect((await alertCoachesOfNotGoing('y1_kim', undefined, out)).sort()).toEqual(['coach', 'olive']);
    const added = {
      eventId: 'y1', groupId: Y, participantType: 'member', participantId: 'kim', note: 'Work trip',
      updatedBy: 'kim', updatedAt: Timestamp.now(), eventStartAt: Timestamp.now(),
    };
    expect((await alertCoachesOfNote('y1_kim', undefined, added)).sort()).toEqual(['coach', 'olive']);
    const followUp = `y1_kim_out_${answeredAt.toMillis()}_note`;
    expect(await body(followUp, 'olive')).toMatch(/^Coach Kim's note: "Work trip" · Practice (today|tomorrow) at /);
    expect(await centerFor(followUp)).toEqual(['coach', 'olive']);
    // Once is enough.
    expect(await alertCoachesOfNote('y1_kim', added, { ...added, note: 'Back Sunday' })).toEqual([]);
  });

  it("tells nobody while the team hasn't turned it on, or of anyone's own answer but a coach's", async () => {
    // An admin who isn't a coach, a parent, and someone here for nobody.
    expect(await tell('coach', null, 'not_going')).toEqual([]);
    expect(await tell('maria', 'going', 'not_going')).toEqual([]);
    expect(await tell('aunt', null, 'not_going')).toEqual([]);
    // A coach who is one of the team's players answers on the player's row.
    await db().collection(Collections.players).doc('kimp').set({ groupId: Y, displayName: 'Kim Park', status: 'active' });
    await db().collection(Collections.playerGuardians).doc('kimp_kim').set({ groupId: Y, playerId: 'kimp', uid: 'kim', relation: 'self' });
    expect(await tell('kim', null, 'not_going')).toEqual([]);
    // Until that player is on the roster, they're asked as a coach.
    await db().collection(Collections.players).doc('kimp').update({ status: 'pending' });
    expect(await tell('kim', null, 'not_going')).toEqual(['coach', 'olive']);
    await db().collection(Collections.notifyLog).doc((await sends('playerNotGoing'))[0]).delete();
    // Un-marked: not a coach's answer any more.
    await member('kim').update({ coach: false });
    expect(await tell('kim', null, 'not_going')).toEqual([]);
    await member('kim').update({ coach: true });
    // Off: nobody's.
    await group().update({ coachesRsvp: false });
    expect(await tell('kim', null, 'not_going')).toEqual([]);
    expect(await tell('olive', 'going', 'not_going')).toEqual([]);
    // A basic group's members answer for themselves, and tell nobody.
    await group().update({ coachesRsvp: true, kind: 'group' });
    expect(await tell('kim', null, 'not_going')).toEqual([]);
    expect(await sends('playerNotGoing')).toEqual([]);
  });

  it("an answer from before the team asked its coaches isn't what it changed from", async () => {
    const old = Timestamp.fromMillis(SINCE.toMillis() - 30 * DAY);
    // Going long ago, hidden since: today's Can't go reads as a first answer.
    expect(await alertCoachesOfNotGoing('y1_kim', own('kim', 'going', 'kim', old), own('kim', 'not_going'))).toHaveLength(2);
    const [key] = await sends('playerNotGoing');
    expect(await body(key, 'olive')).toMatch(/^Coach Kim can't go: Practice /);
    // And an old Going to Maybe is a first Maybe, which tells nobody.
    expect(await alertCoachesOfNotGoing('y1_olive', own('olive', 'going', 'olive', old), own('olive', 'maybe'))).toEqual([]);
  });

  it('goes by the same window as a player\'s, and not once the event started or was canceled', async () => {
    await event('y1', 30 * HOUR);
    expect(await tell('kim', null, 'not_going')).toEqual([]);
    await group().update({ notGoingAlertHours: 48 });
    expect(await tell('kim', null, 'not_going')).toEqual(['coach', 'olive']);
    await event('y1', -HOUR);
    expect(await tell('olive', null, 'not_going')).toEqual([]);
    await event('y1', 6 * HOUR, { canceledAt: Timestamp.now() });
    expect(await tell('olive', null, 'not_going')).toEqual([]);
  });

  it("stops a coach's reminders once they say Can't go, and not for a player of theirs who is going (PLAYER-7)", async () => {
    // Kim is Ava's parent too; Olive has no player.
    await db().collection(Collections.playerGuardians).doc('ava_kim').set({ groupId: Y, playerId: 'ava', uid: 'kim' });
    const due = { location: null, reminderOffsets: [60], nextReminderAt: Timestamp.fromMillis(Date.now() - 1000) };
    await event('y1', 30 * 60_000, due);
    await answerAs('y1', 'kim', 'not_going');
    await answerAs('y1', 'olive', 'not_going');
    await rsvp('y1', 'ava', 'going', 'player', Y);
    await runTick();
    const [first] = await sends('eventReminder');
    // Olive hears nothing. Kim hears for Ava, named for her; Dan too.
    expect(await centerFor(first)).toEqual(['aunt', 'coach', 'dan', 'kim', 'maria']);
    expect(await body(first, 'kim')).toMatch(/^Ava: Practice (today|tomorrow) at [\d:]+ [AP]M$/);
    expect(await body(first, 'coach')).toMatch(/^Reminder: Practice /);

    // Ava can't go either: Kim hears nothing more. Olive is going after all, and hears.
    await event('y2', 30 * 60_000, due);
    await answerAs('y2', 'kim', 'not_going');
    await answerAs('y2', 'olive', 'going');
    await rsvp('y2', 'ava', 'not_going', 'player', Y);
    await runTick();
    const second = (await sends('eventReminder')).find((k) => k.startsWith('y2_'))!;
    expect(await centerFor(second)).toEqual(['aunt', 'coach', 'maria', 'olive']);
    expect(await body(second, 'olive')).toMatch(/^Reminder: Practice /);

    // A coach going with a player who can't: the coach hears plainly.
    await event('y3', 30 * 60_000, due);
    await answerAs('y3', 'kim', 'going');
    await rsvp('y3', 'ava', 'not_going', 'player', Y);
    await runTick();
    const third = (await sends('eventReminder')).find((k) => k.startsWith('y3_'))!;
    expect(await centerFor(third)).toContain('kim');
    expect(await body(third, 'kim')).toMatch(/^Reminder: Practice /);
  });

  it("doesn't tell a coach who said Can't go of a move, and tells one whose answer is hidden", async () => {
    await writeEvent('y5', oneOff(3 * DAY, { groupId: Y, createdBy: 'coach' }));
    await answerAs('y5', 'olive', 'not_going');
    // Kim's is from before the team asked its coaches: no answer.
    await answerAs('y5', 'kim', 'not_going', Timestamp.fromMillis(SINCE.toMillis() - DAY));
    // The admin's own old answer was never a coach's.
    await answerAs('y5', 'coach', 'not_going');
    const at = Date.now();
    const move = async (stepMs: number, updatedMs: number) => {
      const data = (await eventData('y5'))!;
      await writeEvent('y5', {
        ...data,
        startAt: Timestamp.fromMillis(ms(data.startAt) + stepMs),
        endAt: Timestamp.fromMillis(ms(data.endAt) + stepMs),
        updatedAt: Timestamp.fromMillis(updatedMs),
      });
    };
    await move(HOUR, at);
    const [first] = await sends('eventChanged');
    const told = await centerFor(first);
    expect(told).not.toContain('olive');
    expect(told).toContain('kim');
    expect(told).toContain('coach');
    expect(told).toContain('aunt');
    // Off: Olive's answer is hidden, so she hears of the next move.
    await group().update({ coachesRsvp: false });
    await move(HOUR, at + 1000);
    const changes = await sends('eventChanged');
    expect(changes).toHaveLength(2);
    expect(await centerFor(changes.find((k) => k !== first)!)).toContain('olive');
  });

  it("a reminder for whoever hasn't RSVP'd goes to the coaches with no answer too (SCHED-8)", async () => {
    const remind = (uid: string, eventId: string) =>
      repostEvent.run(call(uid, { eventId, audience: 'unanswered' }) as unknown as Parameters<typeof repostEvent.run>[0]);
    // Kim is Ava's parent too.
    await db().collection(Collections.playerGuardians).doc('ava_kim').set({ groupId: Y, playerId: 'ava', uid: 'kim' });
    await writeEvent('y6', oneOff(3 * DAY, { groupId: Y, createdBy: 'coach' }));
    await rsvp('y6', 'emma', 'going', 'player', Y);
    await rsvp('y6', 'liam', 'going', 'player', Y);
    const { messageId } = await remind('coach', 'y6');
    const key = `y6_repost_${messageId}`;
    // Olive for herself; Kim for herself and Ava; Dan for Ava. Not Maria,
    // whose players answered, the aunt, or the admin, who isn't a coach.
    expect(await centerFor(key)).toEqual(['dan', 'kim', 'olive']);
    expect(await body(key, 'olive')).toMatch(/^You haven't RSVP'd yet: Practice on /);
    expect(await body(key, 'kim')).toMatch(/^You and Ava haven't RSVP'd yet: Practice on /);
    expect(await body(key, 'dan')).toMatch(/^Ava hasn't RSVP'd yet: Practice on /);

    // Off: the players' people alone, as before.
    await group().update({ coachesRsvp: false });
    await writeEvent('y7', oneOff(3 * DAY, { groupId: Y, createdBy: 'coach' }));
    const off = await remind('coach', 'y7');
    expect(await centerFor(`y7_repost_${off.messageId}`)).toEqual(['dan', 'kim', 'maria']);
    expect(await body(`y7_repost_${off.messageId}`, 'kim')).toMatch(/^Ava hasn't RSVP'd yet: Practice on /);
  });

  it("counts a coach's answer with the staff, apart from the players, as before", async () => {
    await answerAs('y1', 'kim', 'going');
    await rsvp('y1', 'emma', 'going', 'player', Y);
    await recountEventRsvps('y1');
    const e = (await eventData('y1'))!;
    expect(e.rsvpCounts).toMatchObject({ going: 1, maybe: 0, notGoing: 0 });
    expect(e.staffCounts).toMatchObject({ going: 1, maybe: 0, notGoing: 0 });
  });
});

describe('reminders on the tick (SCHED-8)', () => {
  const runTick = () => tick.run({ scheduleTime: new Date().toISOString() } as Parameters<typeof tick.run>[0]);

  it("reminds everyone, a member's own old Not going on a team included, once, then moves on", async () => {
    const data = oneOff(30 * 60_000, { reminderOffsets: [60, 1440], nextReminderAt: Timestamp.fromMillis(Date.now() - 60_000) });
    await db().collection(Collections.events).doc('e1').set(data);
    await rsvp('e1', 'pat', 'not_going');
    await runTick();
    const [key] = await sends('eventReminder');
    expect(key).toBe(`e1_r60_${Math.floor(ms(data.startAt) / 1000)}`);
    expect(await centerFor(key)).toEqual(['alex', 'lee', 'pat', 'sam']);
    expect(await body(key, 'sam')).toMatch(/^Reminder: Practice (today|tomorrow) at .+ · Riverside Park$/);
    expect((await eventData('e1'))?.nextReminderAt).toBeNull();
    await runTick();
    expect(await sends('eventReminder')).toHaveLength(1);
  });

  it('advances to the next reminder, and skips canceled and future ones', async () => {
    const soon = oneOff(2 * DAY - 60_000, { reminderOffsets: [60, 2880], nextReminderAt: Timestamp.fromMillis(Date.now() - 1000) });
    await db().collection(Collections.events).doc('soon').set(soon);
    await db().collection(Collections.events).doc('off').set(
      oneOff(30 * 60_000, { canceledAt: Timestamp.now(), nextReminderAt: Timestamp.fromMillis(Date.now() - 1000) }),
    );
    await db().collection(Collections.events).doc('later').set(oneOff(3 * DAY, { nextReminderAt: Timestamp.fromMillis(Date.now() + DAY) }));
    await runTick();
    expect(await sends('eventReminder')).toHaveLength(1);
    expect(ms((await eventData('soon'))?.nextReminderAt)).toBe(ms(soon.startAt) - 3_600_000);
    expect((await eventData('off'))?.nextReminderAt).toBeNull();
    expect((await eventData('later'))?.nextReminderAt).toBeInstanceOf(Timestamp);
  });

  it('reminds guardians of players still coming, and others by their own answer (PLAYER-7, Q14)', async () => {
    const data = oneOff(30 * 60_000, {
      groupId: Y, location: null, nextReminderAt: Timestamp.fromMillis(Date.now() - 1000),
    });
    await db().collection(Collections.events).doc('y1').set(data);
    await rsvp('y1', 'ava', 'not_going', 'player', Y);
    await rsvp('y1', 'emma', 'going', 'player', Y);
    await runTick();
    const [key] = await sends('eventReminder');
    // Dan's only player said Not going; the aunt isn't linked to a player and didn't answer.
    expect(await centerFor(key)).toEqual(['aunt', 'coach', 'maria']);
    expect(await body(key, 'maria')).toMatch(/^Emma, Liam: Practice (today|tomorrow) at [\d:]+ [AP]M$/);
    expect(await body(key, 'coach')).toMatch(/^Reminder: Practice /);
    expect(await body(key, 'aunt')).toMatch(/^Reminder: Practice /);
  });

  it("reminds a member who is the player by the player's answer, with no name (PLAYER-7)", async () => {
    await db().collection(Collections.players).doc('pat-p').set({ groupId: G, displayName: 'Pat Doe', status: 'active' });
    await db().collection(Collections.playerGuardians).doc('pat-p_pat').set({ groupId: G, playerId: 'pat-p', uid: 'pat', relation: 'self' });
    // A pending player isn't on the roster: its proposer goes by their own answer.
    await db().collection(Collections.players).doc('sam-p').set({ groupId: G, displayName: 'Sam', status: 'pending', proposedBy: 'sam' });
    const data = oneOff(30 * 60_000, { reminderOffsets: [60], nextReminderAt: Timestamp.fromMillis(Date.now() - 1000) });
    await db().collection(Collections.events).doc('e1').set(data);
    await rsvp('e1', 'pat', 'not_going');
    await rsvp('e1', 'lee', 'not_going');
    await runTick();
    const [key] = await sends('eventReminder');
    // Members' own answers don't count on a team (PLAYER-6): neither Pat's,
    // who answers on the player's row, nor Lee's.
    expect(await centerFor(key)).toEqual(['alex', 'lee', 'pat', 'sam']);
    expect(await body(key, 'pat')).toMatch(/^Reminder: Practice /);
    await db().collection(Collections.events).doc('e2').set({ ...data, reminderOffsets: [60] });
    await rsvp('e2', 'pat-p', 'not_going', 'player');
    await runTick();
    const e2 = (await sends('eventReminder')).find((k) => k.startsWith('e2_'))!;
    expect(await centerFor(e2)).toEqual(['alex', 'lee', 'sam']);
  });

  it('in a group, goes by each member\'s own answer: Not going isn\'t reminded or told of a move (TEAM-14)', async () => {
    await db().collection(Collections.groups).doc(G).update({ kind: 'group' });
    const data = oneOff(30 * 60_000, { reminderOffsets: [60], nextReminderAt: Timestamp.fromMillis(Date.now() - 1000) });
    await db().collection(Collections.events).doc('e1').set(data);
    await rsvp('e1', 'pat', 'not_going');
    await runTick();
    const [key] = await sends('eventReminder');
    expect(await centerFor(key)).toEqual(['alex', 'lee', 'sam']);
    const later = Timestamp.fromMillis(ms(data.startAt) + 1_800_000);
    await writeEvent('e1', { ...data, startAt: later, endAt: Timestamp.fromMillis(ms(later) + 3_600_000), updatedAt: Timestamp.now() });
    const [change] = await sends('eventChanged');
    expect(await centerFor(change)).toEqual(['alex', 'lee', 'sam']);
  });

  // #150: the tick took due events in order and stopped at the first that
  // failed, which stayed first, so one bad event stopped every team's
  // reminders. These dates can't be read, so working out the reminder
  // throws, as an unknown time zone once made it.
  const unreadable = (dueAt: number) =>
    oneOff(DAY, { allDay: true, startDate: 'someday', endDate: 'someday', reminderOffsets: [1440], nextReminderAt: Timestamp.fromMillis(dueAt) });

  it("carries on past an event it can't read, and drops one that has failed for an hour (#150)", async () => {
    const now = Date.now();
    await db().collection(Collections.events).doc('stuck').set(unreadable(now - 61 * 60_000));
    await db().collection(Collections.events).doc('new').set(unreadable(now - 2 * 60_000));
    const good = oneOff(30 * 60_000, { reminderOffsets: [60], nextReminderAt: Timestamp.fromMillis(now - 60_000) });
    await db().collection(Collections.events).doc('e1').set(good);
    await runTick();
    expect(await sends('eventReminder')).toEqual([`e1_r60_${Math.floor(ms(good.startAt) / 1000)}`]);
    expect((await eventData('e1'))?.nextReminderAt).toBeNull();
    // Failing for over an hour: out of the queue. Just failed: tried again.
    expect((await eventData('stuck'))?.nextReminderAt).toBeNull();
    expect(ms((await eventData('new'))?.nextReminderAt)).toBe(now - 2 * 60_000);
    // Fixed by an edit, it's back in the queue.
    await writeEvent('stuck', { ...unreadable(now), startDate: day(2), endDate: day(2) });
    expect((await eventData('stuck'))?.nextReminderAt).toBeInstanceOf(Timestamp);
  });

  it('reads on past a whole page of events that fail (#150)', async () => {
    const now = Date.now();
    for (const id of ['b1', 'b2', 'b3']) await db().collection(Collections.events).doc(id).set(unreadable(now - 3 * 60_000));
    await db().collection(Collections.events).doc('e1').set(oneOff(30 * 60_000, { reminderOffsets: [60], nextReminderAt: Timestamp.fromMillis(now - 60_000) }));
    expect(await sendDueReminders(Timestamp.now(), 2)).toBe(1);
    expect(await sends('eventReminder')).toHaveLength(1);
  });

  it("reminds about an all-day event in a zone the server doesn't know, by UTC (#150)", async () => {
    const date = day(3);
    const start = wallTimeToMs(date, '00:00', CHI);
    await writeEvent('e1', oneOff(0, {
      allDay: true, startDate: date, endDate: date, startAt: Timestamp.fromMillis(start), endAt: Timestamp.fromMillis(start + DAY),
      timeZone: 'Mars/Olympus', reminderOffsets: [1440],
    }));
    // 6 PM the evening before, in UTC.
    const at = wallTimeToMs(day(2), '18:00', 'UTC');
    expect(ms((await eventData('e1'))?.nextReminderAt)).toBe(at);
    expect(await sendDueReminders(Timestamp.fromMillis(at))).toBe(1);
    const [key] = await sends('eventReminder');
    expect(await body(key, 'sam')).toBe('Reminder: Practice tomorrow · Riverside Park');
  });

  it("on a team, still reminds a coach whose own old answer is Not going (PLAYER-6)", async () => {
    await db().collection(Collections.groupMembers).doc(`${G}_lee`).update({ coach: true });
    const data = oneOff(30 * 60_000, { reminderOffsets: [60], nextReminderAt: Timestamp.fromMillis(Date.now() - 1000) });
    await db().collection(Collections.events).doc('e1').set(data);
    await rsvp('e1', 'lee', 'not_going');
    await runTick();
    const [key] = await sends('eventReminder');
    expect(await centerFor(key)).toContain('lee');
  });
});

describe('event cards in chat (CHAT-11)', () => {
  it('sends no message notification for a card, and deleting the card keeps the event', async () => {
    await writeEvent('e1', oneOff(3 * DAY));
    const card = (await db().collection(Collections.messages).doc('e1').get()).data()!;
    await notifyNewMessage('e1', card, 'Thunder', null);
    expect(await sends('message')).toEqual([]);
    await eraseMessage('e1', 'alex', 'author');
    expect((await db().collection(Collections.messages).doc('e1').get()).get('deletedAt')).toBeInstanceOf(Timestamp);
    expect(await eventData('e1')).toBeDefined();
  });
});

describe('a reminder posted by hand (SCHED-8)', () => {
  const repost = (uid: string, eventId: string, token: object = {}) =>
    repostEvent.run(call(uid, { eventId }, token) as unknown as Parameters<typeof repostEvent.run>[0]);
  const remind = (uid: string, eventId: string, audience: string) =>
    repostEvent.run(call(uid, { eventId, audience }) as unknown as Parameters<typeof repostEvent.run>[0]);

  it("reminds only the people of players who haven't RSVP'd when asked, telling them so (#161)", async () => {
    await writeEvent('e1', oneOff(3 * DAY, { groupId: Y, createdBy: 'coach' }));
    await rsvp('e1', 'emma', 'going', 'player', Y);
    // An adult's own answer doesn't count on a team (PLAYER-6).
    await rsvp('e1', 'aunt', 'going', 'member', Y);
    const { messageId } = await remind('coach', 'e1', 'unanswered');
    const card = (await db().collection(Collections.messages).doc(messageId).get()).data();
    expect(card).toMatchObject({ type: 'event', eventId: 'e1', reminder: true, authorId: 'coach' });
    const key = `e1_repost_${messageId}`;
    // Maria for Liam, Dan for Ava; not the aunt, who answers for nobody.
    expect(await centerFor(key)).toEqual(['dan', 'maria']);
    expect(await body(key, 'maria')).toMatch(/^Liam hasn't RSVP'd yet: Practice on \w{3}, \w{3} \d+ at .+ · Riverside Park$/);
    expect(await body(key, 'dan')).toMatch(/^Ava hasn't RSVP'd yet: Practice on /);
  });

  it("in a group, reminds the members who haven't answered, and everyone still works (TEAM-14)", async () => {
    await db().collection(Collections.groups).doc(G).update({ kind: 'group' });
    await writeEvent('e1', oneOff(3 * DAY));
    await writeEvent('e2', oneOff(3 * DAY));
    await rsvp('e1', 'pat', 'maybe');
    await rsvp('e2', 'pat', 'not_going');
    const first = await remind('alex', 'e1', 'unanswered');
    const key = `e1_repost_${first.messageId}`;
    expect(await centerFor(key)).toEqual(['lee', 'sam']);
    expect(await body(key, 'sam')).toMatch(/^You haven't RSVP'd yet: Practice on \w{3}, \w{3} \d+ at .+ · Riverside Park$/);
    const second = await remind('alex', 'e2', 'everyone');
    expect(await centerFor(`e2_repost_${second.messageId}`)).toEqual(['lee', 'sam']);
    expect(await body(`e2_repost_${second.messageId}`, 'sam')).toMatch(/^Reminder: Practice /);
  });

  it("asks for only who hasn't RSVP'd while answers are open, before the hour's reminder is used", async () => {
    await writeEvent('off', oneOff(3 * DAY, { rsvpEnabled: false }));
    await writeEvent('started', oneOff(-30 * 60_000));
    await writeEvent('closed', oneOff(3 * DAY, { rsvpDeadline: Timestamp.fromMillis(Date.now() - 60_000) }));
    for (const [id, why] of [['off', 'no-rsvps'], ['started', 'event-started'], ['closed', 'deadline-passed']]) {
      await expect(remind('alex', id, 'unanswered')).rejects.toMatchObject({ code: 'failed-precondition', message: why });
      // Everyone is still offered, and the refusal didn't use up the hour.
      await remind('alex', id, 'everyone');
    }
    await expect(remind('alex', 'off', 'nobody')).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it("posts the event again as a reminder card, and reminds everyone, a member's own old Not going on a team included", async () => {
    await writeEvent('e1', oneOff(3 * DAY));
    await rsvp('e1', 'pat', 'not_going');
    const { messageId } = await repost('alex', 'e1');
    expect(messageId).not.toBe('e1');
    const card = (await db().collection(Collections.messages).doc(messageId).get()).data();
    expect(card).toMatchObject({ type: 'event', eventId: 'e1', seriesId: null, reminder: true, authorId: 'alex', authorName: 'Alex' });
    expect(await eventCards()).toHaveLength(2);
    // The one who posted it isn't reminded; Pat's own answer doesn't count
    // on a team (PLAYER-6).
    const key = `e1_repost_${messageId}`;
    expect(await centerFor(key)).toEqual(['lee', 'pat', 'sam']);
    expect(await body(key, 'sam')).toMatch(/^Reminder: Practice on \w{3}, \w{3} \d+ at .+ · Riverside Park$/);
  });

  it('is for admins and the event\'s creator, once an hour per event', async () => {
    await writeEvent('e1', oneOff(3 * DAY));
    await writeEvent('e2', oneOff(3 * DAY, { createdBy: 'sam' }));
    await expect(repost('pat', 'e1')).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(repost('maria', 'e1')).rejects.toMatchObject({ code: 'permission-denied' });
    await repost('sam', 'e2');
    await repost('alex', 'e1');
    await expect(repost('alex', 'e1')).rejects.toMatchObject({ code: 'resource-exhausted' });
  });

  it('refuses canceled and finished events, missing ones, and archived teams (TEAM-9)', async () => {
    await writeEvent('gone', oneOff(3 * DAY, { canceledAt: Timestamp.now(), canceledBy: 'alex' }));
    await writeEvent('past', oneOff(-3 * DAY));
    await writeEvent('e1', oneOff(3 * DAY));
    await expect(repost('alex', 'gone')).rejects.toMatchObject({ code: 'failed-precondition' });
    await expect(repost('alex', 'past')).rejects.toMatchObject({ code: 'failed-precondition' });
    await expect(repost('alex', 'nope')).rejects.toMatchObject({ code: 'not-found' });
    await db().collection(Collections.groups).doc(G).update({ archivedAt: Timestamp.now() });
    await expect(repost('alex', 'e1')).rejects.toMatchObject({ code: 'failed-precondition' });
    expect((await eventCards()).filter((c) => c.get('reminder') === true)).toEqual([]);
  });
});

describe('reminder cards hide themselves a day after the event (#190)', () => {
  const repost = (eventId: string) =>
    repostEvent.run(call('alex', { eventId }) as unknown as Parameters<typeof repostEvent.run>[0]);
  const msg = async (id: string) => (await db().collection(Collections.messages).doc(id).get()).data() ?? {};
  const group = async () => (await db().collection(Collections.groups).doc(G).get()).data() ?? {};
  const runTick = () => tick.run({ scheduleTime: new Date().toISOString() } as Parameters<typeof tick.run>[0]);

  it("is timed for a day after the event ends, then hides, kept, with its replies' quotes marked", async () => {
    // Three days long, so a day after it starts isn't a day after it ends.
    const data = oneOff(3 * DAY, { endAt: Timestamp.fromMillis(Date.now() + 6 * DAY) });
    await writeEvent('e1', data);
    const { messageId } = await repost('e1');
    const end = ms(data.endAt);
    expect(ms((await msg(messageId)).hideAt)).toBe(end + DAY);
    await db().collection(Collections.messages).doc('r1').set({
      groupId: G, authorId: 'sam', authorName: 'Sam', type: 'text', text: 'On my way', replyToId: messageId,
      replyPreview: replyPreviewOf(await msg(messageId)), attachments: [], reactions: {}, createdAt: Timestamp.now(),
    });
    expect(await hideEndedReminders(end)).toBe(0);
    expect(await hideEndedReminders(end + DAY - 60_000)).toBe(0);
    expect(await hideEndedReminders(end + DAY)).toBe(1);
    const card = await msg(messageId);
    expect(card).toMatchObject({ hidden: true, type: 'event', eventId: 'e1', reminder: true });
    expect(card.text).toMatch(/^Practice · /);
    expect(card.hiddenAt).toBeInstanceOf(Timestamp);
    expect(card).not.toHaveProperty('hiddenBy');
    expect(card).not.toHaveProperty('hideAt');
    // The event's own card stays; the reply stays, quoting a hidden card.
    expect(await msg('e1')).not.toHaveProperty('hidden');
    expect((await msg('r1')).replyPreview).toMatchObject({ hidden: true, text: card.text });
    // Unread counts know there's something to leave out from then.
    expect(ms((await group()).lastHiddenAt)).toBe(ms(card.createdAt));
    expect(await hideEndedReminders(end + 2 * DAY)).toBe(0);
  });

  it('follows its event when it moves earlier, and puts itself off when it moved later', async () => {
    await writeEvent('e1', oneOff(3 * DAY));
    const { messageId } = await repost('e1');
    const earlier = oneOff(2 * DAY);
    await writeEvent('e1', earlier);
    expect(ms((await msg(messageId)).hideAt)).toBe(ms(earlier.endAt) + DAY);
    // Moved later where the trigger didn't see it: put right when due.
    const later = oneOff(5 * DAY);
    await db().collection(Collections.events).doc('e1').set(later);
    expect(await hideEndedReminders(ms(earlier.endAt) + DAY)).toBe(0);
    expect(ms((await msg(messageId)).hideAt)).toBe(ms(later.endAt) + DAY);
  });

  it("hides a deleted event's card, and leaves a deleted card alone", async () => {
    await writeEvent('e1', oneOff(3 * DAY));
    await writeEvent('e2', oneOff(3 * DAY));
    const one = (await repost('e1')).messageId;
    const two = (await repost('e2')).messageId;
    await db().collection(Collections.events).doc('e1').delete();
    await eraseMessage(two, 'alex', 'author');
    expect(await msg(two)).not.toHaveProperty('hideAt');
    expect(await hideEndedReminders(Date.now() + 10 * DAY)).toBe(1);
    expect((await msg(one)).hidden).toBe(true);
    expect(await msg(two)).not.toHaveProperty('hidden');
  });

  it('is kept while the team has Hide past event reminders off, and hides once it is on again', async () => {
    await writeEvent('e1', oneOff(3 * DAY));
    await writeEvent('e2', oneOff(3 * DAY));
    const one = (await repost('e1')).messageId;
    const two = (await repost('e2')).messageId;
    const later = Date.now() + 5 * DAY;
    // e1's card hid itself while it was on.
    await db().collection(Collections.messages).doc(two).update({ hideAt: Timestamp.fromMillis(Date.now() + 9 * DAY) });
    expect(await hideEndedReminders(later)).toBe(1);
    expect((await msg(one)).hidden).toBe(true);
    // Off: e1's card comes back, and e2's is kept when its time comes.
    await db().collection(Collections.groups).doc(G).update({ hidePastReminders: false });
    expect(await applyPastReminderSetting(G, false)).toBe(1);
    expect(await msg(one)).toMatchObject({ hideAt: null });
    expect(await msg(one)).not.toHaveProperty('hidden');
    expect(await hideEndedReminders(Date.now() + 10 * DAY)).toBe(0);
    expect(await msg(two)).toMatchObject({ hideAt: null });
    // On again: both are due at once, and the next run hides them.
    await db().collection(Collections.groups).doc(G).update({ hidePastReminders: true });
    expect(await applyPastReminderSetting(G, true, later)).toBe(2);
    expect(await hideEndedReminders(later)).toBe(2);
    expect((await msg(one)).hidden).toBe(true);
    expect((await msg(two)).hidden).toBe(true);
  });

  it('runs on the tick', async () => {
    await writeEvent('e1', oneOff(3 * DAY));
    const { messageId } = await repost('e1');
    await db().collection(Collections.messages).doc(messageId).update({ hideAt: Timestamp.fromMillis(Date.now() - 1000) });
    // The event is ahead, so its card waits for a day after it.
    await runTick();
    expect(await msg(messageId)).not.toHaveProperty('hidden');
    await db().collection(Collections.events).doc('e1').delete();
    await db().collection(Collections.messages).doc(messageId).update({ hideAt: Timestamp.fromMillis(Date.now() - 1000) });
    await runTick();
    expect((await msg(messageId)).hidden).toBe(true);
  });
});
