// The coaches' plans on the server (SPEC SCHED-17, #216). The app writes
// them under the rules; Functions clean up after them: a plan goes with its
// event (deleted by hand, through saveEventSeries, or with the team,
// TEAM-9), and the series confirmation says how many go, to the people who
// see plans. Runs against the Auth, Firestore, and Storage emulators:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { countEventPlans, deleteEventPlans, seesPlans } from '../../src/schedule/event_plans.js';
import { dateInZone } from '../../src/schedule/recurrence.js';
import { SaveSeriesInput, saveSeries } from '../../src/schedule/series.js';
import { followUpEventWrite } from '../../src/schedule/service.js';
import { db } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';
import { deleteGroupData } from '../../src/teams/service.js';

vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({ sendEach: async () => ({ responses: [], successCount: 0, failureCount: 0 }) }),
}));

const G = 'teamA';
const Y = 'teamY';
const CHI = 'America/Chicago';
const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
const plans = () => db().collection(Collections.eventPlans);

/** The date in Chicago [days] calendar days from today. */
const day = (days: number) => {
  const d = new Date(`${dateInZone(Date.now(), CHI)}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
};

/** Every [interval] days for [days] days, from [from] days out. */
const daily = (from: number, days: number, interval = 1) => ({
  freq: 'daily', interval, byWeekday: [], startDate: day(from), untilDate: day(from + days - 1), count: null, skipDates: [],
});

const template = {
  type: 'practice', title: 'Practice', description: '', location: null, allDay: false, startTime: '18:00',
  endTime: '19:30', timeZone: CHI, rsvpEnabled: true, reminderOffsets: [], notifyTeam: false, postToChat: false,
};

const save = (data: object, uid = 'alex', superAdmin = false) => saveSeries(SaveSeriesInput.parse(data), { uid, superAdmin });

async function team(g: string): Promise<void> {
  await db().collection(Collections.groups).doc(g).set({
    name: g, nameLower: g, kind: 'team', ownerId: 'alex', timeZone: CHI, memberCount: 3, archivedAt: null, suspendedAt: null,
    settings: { membersCanCreateEvents: true, defaultReminderOffsets: [1440] }, storageBytes: 0, storageQuotaBytes: 1_000_000,
  });
}

async function person(g: string, uid: string, role = 'member', extra: object = {}): Promise<void> {
  await db().collection(Collections.groupMembers).doc(groupMemberId(g, uid)).set({
    groupId: g, uid, role, displayName: uid, photoPath: null, notificationLevel: 'all', ...extra,
  });
}

/** A plan for [eventId] as the app writes it, under the event's ID. */
async function plan(eventId: string, g = G): Promise<void> {
  await plans().doc(eventId).set({
    groupId: g, eventId, activities: [{ id: 'a1', name: 'Hitting', minutes: 20, note: null }], notes: 'Cones',
    updatedBy: 'alex', updatedAt: Timestamp.now(),
  });
}

const planIds = async () => (await plans().get()).docs.map((d) => d.id).sort();
const seriesEvents = async (seriesId: string) =>
  (await db().collection(Collections.events).where('seriesId', '==', seriesId).orderBy('startAt').get()).docs.map((d) => d.id);

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Run with npm run emulators:test');
  }
});

// teamA: alex owner, cody a coach, sam a member. teamY: alex owner.
beforeEach(async () => {
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  await team(G);
  await team(Y);
  await person(G, 'alex', 'owner');
  await person(G, 'cody', 'member', { coach: true });
  await person(G, 'sam');
  await person(Y, 'alex', 'owner');
});

describe('a plan goes with its event (SCHED-17)', () => {
  it('counts and deletes the plans of the events, more than 30 at once, and no others', async () => {
    const ids = Array.from({ length: 35 }, (_, i) => `e${i}`);
    for (const id of ids.slice(2)) await plan(id);
    await plan('keep');
    expect(await countEventPlans(ids)).toBe(33);
    // One a coach emptied counts as none, and goes with the rest.
    await db().doc(`${Collections.eventPlans}/${ids[2]}`).update({ activities: [], lineup: [], notes: '' });
    expect(await countEventPlans(ids)).toBe(32);
    expect(await deleteEventPlans(ids)).toBe(33);
    expect(await planIds()).toEqual(['keep']);
    expect(await countEventPlans([])).toBe(0);
    expect(await deleteEventPlans([])).toBe(0);
  });

  it('when a one-off event is deleted (the events trigger), and not when it changes', async () => {
    const start = Date.now() + 3 * 86_400_000;
    const event = {
      groupId: G, type: 'practice', title: 'Practice', description: '', location: null, allDay: false,
      startAt: Timestamp.fromMillis(start), endAt: Timestamp.fromMillis(start + 5_400_000), timeZone: CHI,
      rsvpEnabled: true, reminderOffsets: [], notifyTeam: false, postToChat: false, createdBy: 'alex',
    };
    await db().collection(Collections.events).doc('e1').set(event);
    await plan('e1');
    await plan('e2');
    // Practice turned into a game: its plan stays.
    await followUpEventWrite('e1', event, { ...event, type: 'game' });
    expect(await planIds()).toEqual(['e1', 'e2']);
    await db().collection(Collections.events).doc('e1').delete();
    await followUpEventWrite('e1', event, undefined);
    expect(await planIds()).toEqual(['e2']);
  });

  it('when saveEventSeries deletes one event, or the rest of the series, saying how many first', async () => {
    const { seriesId } = await save({ action: 'create', groupId: G, recurrence: daily(3, 5), template });
    const events = await seriesEvents(seriesId);
    for (const id of events.slice(0, 4)) await plan(id);
    const one = { action: 'delete', eventId: events[0], scope: 'this' };
    expect(await save({ ...one, dryRun: true })).toMatchObject({ removed: 1, removedPlans: 1 });
    expect(await planIds()).toHaveLength(4);
    await save(one);
    expect(await planIds()).toEqual(events.slice(1, 4).sort());
    const rest = { action: 'delete', eventId: events[2], scope: 'following' };
    // The last of the three has no plan.
    expect(await save({ ...rest, dryRun: true })).toMatchObject({ removed: 3, removedPlans: 2 });
    await save(rest);
    expect(await planIds()).toEqual([events[1]]);
  });

  it('when "This and following" drops dates; the events it keeps keep theirs', async () => {
    const { seriesId } = await save({ action: 'create', groupId: G, recurrence: daily(3, 4), template });
    const events = await seriesEvents(seriesId);
    for (const id of events) await plan(id);
    // Every other day from the first: the 2nd and 4th dates go.
    const edit = { action: 'update', eventId: events[0], scope: 'following', template, recurrence: daily(3, 4, 2) };
    expect(await save({ ...edit, dryRun: true })).toMatchObject({ removed: 2, removedPlans: 2, updated: 2 });
    await save(edit);
    expect(await planIds()).toEqual([events[0], events[2]].sort());
  });

  it('when the team is deleted (TEAM-9), and only that team', async () => {
    await plan('e1');
    await plan('y1', Y);
    await deleteGroupData(G);
    expect(await planIds()).toEqual(['y1']);
  });
});

describe('who the confirmation tells of plans (SCHED-17)', () => {
  it('is coaches, admins and super admins, not a member who made the series', async () => {
    const { seriesId } = await save({ action: 'create', groupId: G, recurrence: daily(3, 3), template }, 'sam');
    const events = await seriesEvents(seriesId);
    for (const id of events) await plan(id);
    const all = { action: 'delete', eventId: events[0], scope: 'following', dryRun: true };
    expect(await save(all, 'sam')).toMatchObject({ removed: 3, removedPlans: 0 });
    expect(await save(all, 'alex')).toMatchObject({ removed: 3, removedPlans: 3 });
    expect(await save(all, 'root', true)).toMatchObject({ removed: 3, removedPlans: 3 });
    // Marked Coach since, the same member hears of them.
    await person(G, 'sam', 'member', { coach: true });
    expect(await save(all, 'sam')).toMatchObject({ removed: 3, removedPlans: 3 });
    // The plans go either way.
    await person(G, 'sam');
    await save({ ...all, dryRun: false }, 'sam');
    expect(await planIds()).toEqual([]);
  });

  it('goes by the role and the Coach switch, as the rules do', () => {
    expect(seesPlans({ role: 'owner', coach: false })).toBe(true);
    expect(seesPlans({ role: 'admin' })).toBe(true);
    expect(seesPlans({ role: 'member', coach: true })).toBe(true);
    expect(seesPlans({ role: 'member', coach: false })).toBe(false);
    expect(seesPlans({ role: 'member' })).toBe(false);
    expect(seesPlans(undefined)).toBe(false);
  });
});
