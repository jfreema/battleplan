// Security rules for the coaches' plans (SPEC SCHED-17, #216): a practice's
// activities, or a game's lineup, and notes, one for each event under the
// event's own ID. The team's coaches and admins, and super admins, read and
// write them; nobody else learns there is one. Only teams have them, and
// archived teams are read-only (TEAM-9).
// Run against the emulator: npm --prefix functions run emulators:test
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';
import { Limits } from '../../src/shared/constants.js';

type Db = firebase.firestore.Firestore;

let env: RulesTestEnvironment;
const now = () => firebase.firestore.FieldValue.serverTimestamp();
const OLD = firebase.firestore.Timestamp.fromDate(new Date('2026-10-01T00:00:00Z'));
const as = (uid: string): Db => env.authenticatedContext(uid).firestore();
const root = (): Db => env.authenticatedContext('root', { superAdmin: true }).firestore();

/** An activity, as the app writes one. */
const activity = (extra: object = {}) => ({ id: 'a1', name: 'Warm-up', minutes: 10, note: null, ...extra });
/** A place in the lineup, as the app writes one. */
const spot = (playerId: string, extra: object = {}) => ({ playerId, position: 'SS', bench: false, ...extra });

/** A plan for [eventId] written by [uid], as the app's whole record. */
const plan = (uid: string, eventId = 'e1', extra: object = {}): Record<string, unknown> => ({
  groupId: 'teamA', eventId, activities: [activity()], notes: 'Bring cones', updatedBy: uid, updatedAt: now(), ...extra,
});

/** A change as the app makes it: the part that changed, merged into the record. */
const save = (db: Db, data: Record<string, unknown>, eventId = 'e1') => db.doc(`eventPlans/${eventId}`).set(data, { merge: true });
/** The team's plans, as Copy from another practice lists them. */
const list = (db: Db, g = 'teamA') =>
  db.collection('eventPlans').where('groupId', '==', g).orderBy('updatedAt', 'desc').limit(50).get();

// teamA: alice owner, carol admin, cody coach (a member), bob member, dan
// guardian of emma, and a member marked not a coach. teamB: gina owner and
// gus coach. grpA: a basic group hal owns. Events e1 (with a plan) and e2
// (without) on teamA, eB on teamB, eG on grpA. root is on no team.
const COACHES = ['alice', 'carol', 'cody'];
const OTHERS = ['bob', 'dan', 'nora'];

async function seed() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const [g, kind] of [['teamA', 'team'], ['teamB', 'team'], ['grpA', 'group']]) {
      await db.doc(`groups/${g}`).set({ name: g, nameLower: g.toLowerCase(), kind, settings: {}, storageBytes: 0, storageQuotaBytes: 1 });
    }
    const member = (g: string, uid: string, role: string, extra: object = {}) =>
      db.doc(`groupMembers/${g}_${uid}`).set({ groupId: g, uid, role, displayName: uid, photoPath: null, ...extra });
    await member('teamA', 'alice', 'owner');
    await member('teamA', 'carol', 'admin');
    await member('teamA', 'cody', 'member', { coach: true });
    await member('teamA', 'bob', 'member');
    await member('teamA', 'dan', 'member');
    await member('teamA', 'nora', 'member', { coach: false });
    await member('teamB', 'gina', 'owner');
    await member('teamB', 'gus', 'member', { coach: true });
    await member('grpA', 'hal', 'owner');
    await db.doc('players/emma').set({ groupId: 'teamA', displayName: 'Emma' });
    await db.doc('playerGuardians/emma_dan').set({ groupId: 'teamA', playerId: 'emma', uid: 'dan' });
    // bob made e1, and still doesn't see its plan.
    await db.doc('events/e1').set({ groupId: 'teamA', type: 'practice', title: 'Practice', createdBy: 'bob' });
    await db.doc('events/e2').set({ groupId: 'teamA', type: 'game', title: 'vs. Eagles', createdBy: 'alice' });
    await db.doc('events/eB').set({ groupId: 'teamB', type: 'practice', title: 'Practice', createdBy: 'gina' });
    await db.doc('events/eG').set({ groupId: 'grpA', type: 'practice', title: 'Practice', createdBy: 'hal' });
    await db.doc('eventPlans/e1').set({ ...plan('carol'), updatedAt: OLD });
    await db.doc('eventPlans/eB').set({ ...plan('gina', 'eB', { groupId: 'teamB' }), updatedAt: OLD });
  });
}

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-battleplan',
    firestore: { rules: readFileSync(resolve(process.cwd(), '../firestore.rules'), 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await seed();
});

afterAll(async () => {
  await env?.cleanup();
});

const patch = (path: string, fields: object) =>
  env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc(path).update(fields));

describe('who sees a plan (SCHED-17)', () => {
  it("is the team's coaches and admins, and super admins", async () => {
    for (const uid of COACHES) {
      await assertSucceeds(as(uid).doc('eventPlans/e1').get());
      // One nobody has made yet reads as none, so the row can say so.
      await assertSucceeds(as(uid).doc('eventPlans/e2').get());
      await assertSucceeds(list(as(uid)));
    }
    await assertSucceeds(root().doc('eventPlans/e1').get());
    await assertSucceeds(list(root()));
  });

  it("is nobody else: not a member, a guardian, the event's maker, another team's coach, or a visitor", async () => {
    for (const uid of [...OTHERS, 'gina', 'gus', 'zed']) {
      await assertFails(as(uid).doc('eventPlans/e1').get());
      // Nor whether an event has one.
      await assertFails(as(uid).doc('eventPlans/e2').get());
      await assertFails(list(as(uid)));
    }
    await assertFails(env.unauthenticatedContext().firestore().doc('eventPlans/e1').get());
  });

  it('is no longer someone whose Coach switch was turned off', async () => {
    await patch('groupMembers/teamA_cody', { coach: false });
    await assertFails(as('cody').doc('eventPlans/e1').get());
    await assertFails(save(as('cody'), plan('cody')));
  });

  it('takes a list only of one team, up to 100', async () => {
    const plans = as('carol').collection('eventPlans');
    await assertFails(plans.where('groupId', '==', 'teamA').get());
    await assertFails(plans.where('groupId', '==', 'teamA').limit(101).get());
    await assertFails(plans.limit(50).get());
    await assertFails(list(as('carol'), 'teamB'));
  });
});

describe('writing a plan (SCHED-17)', () => {
  it('coaches, admins and super admins make and change one', async () => {
    for (const uid of COACHES) {
      await assertSucceeds(save(as(uid), plan(uid, 'e2', { activities: [], lineup: [spot('emma')] }), 'e2'));
      // One part of it, as each change is saved.
      await assertSucceeds(save(as(uid), { groupId: 'teamA', eventId: 'e2', notes: 'Watch the bunt', updatedBy: uid, updatedAt: now() }, 'e2'));
    }
    await assertSucceeds(save(root(), plan('root')));
  });

  it('nobody deletes one: an emptied part leaves the rest for the other coaches', async () => {
    const emptied = { groupId: 'teamA', eventId: 'e1', activities: [], updatedBy: 'carol', updatedAt: now() };
    await assertSucceeds(save(as('carol'), emptied));
    for (const db of [as('carol'), as('alice'), root()]) await assertFails(db.doc('eventPlans/e1').delete());
  });

  it("stays its own team's when its event is made again on another", async () => {
    // Whoever made the event deletes it and makes one under its ID on a team
    // they run, before the server has deleted the plan.
    await patch('events/e1', { groupId: 'teamB' });
    await assertFails(as('gina').doc('eventPlans/e1').get());
    await assertFails(save(as('gina'), plan('gina', 'e1', { groupId: 'teamB' })));
    await assertFails(as('carol').doc('eventPlans/e1').get());
  });

  it('nobody else does', async () => {
    for (const uid of [...OTHERS, 'gina', 'gus', 'zed']) {
      await assertFails(save(as(uid), plan(uid)));
      await assertFails(save(as(uid), plan(uid, 'e2'), 'e2'));
      await assertFails(as(uid).doc('eventPlans/e1').delete());
    }
    await assertFails(save(env.unauthenticatedContext().firestore(), plan('carol')));
  });

  it("goes on one of the team's own events, under its ID", async () => {
    // Another team's event, one that's gone, and a record named for another.
    await assertFails(save(as('carol'), plan('carol', 'eB'), 'eB'));
    await assertFails(save(as('carol'), plan('carol', 'gone'), 'gone'));
    await assertFails(save(as('carol'), plan('carol', 'e1'), 'e2'));
    // Nor does one move to another team.
    await assertFails(save(as('carol'), plan('carol', 'e1', { groupId: 'teamB' })));
    await assertFails(save(as('gina'), plan('gina', 'e1', { groupId: 'teamB' })));
  });

  it('is signed by whoever writes it, now, with no other fields', async () => {
    await assertFails(save(as('carol'), plan('alice')));
    await assertFails(save(as('carol'), plan('carol', 'e1', { updatedAt: OLD })));
    await assertFails(save(as('carol'), plan('carol', 'e1', { shared: true })));
  });

  it('holds only so much', async () => {
    const carol = as('carol');
    const many = (n: number) => Array.from({ length: n }, (_, i) => activity({ id: `a${i}` }));
    const spots = (n: number) => Array.from({ length: n }, (_, i) => spot(`p${i}`));
    await assertSucceeds(
      save(carol, plan('carol', 'e1', {
        activities: many(Limits.planActivitiesMax),
        lineup: spots(Limits.planLineupMax),
        notes: 'x'.repeat(Limits.planNotesMax),
      })),
    );
    await assertFails(save(carol, plan('carol', 'e1', { activities: many(Limits.planActivitiesMax + 1) })));
    await assertFails(save(carol, plan('carol', 'e1', { lineup: spots(Limits.planLineupMax + 1) })));
    await assertFails(save(carol, plan('carol', 'e1', { notes: 'x'.repeat(Limits.planNotesMax + 1) })));
    for (const bad of [{ activities: 'Warm-up' }, { lineup: { emma: 'SS' } }, { notes: null }, { notes: 7 }]) {
      await assertFails(save(carol, plan('carol', 'e1', bad)));
    }
  });

  it('is off on an archived team, whose coaches still read them (TEAM-9)', async () => {
    await patch('groups/teamA', { archivedAt: OLD });
    for (const uid of COACHES) {
      await assertSucceeds(as(uid).doc('eventPlans/e1').get());
      await assertFails(save(as(uid), plan(uid)));
      await assertFails(as(uid).doc('eventPlans/e1').delete());
    }
    await assertFails(save(root(), plan('root')));
  });

  it("isn't in a basic group (TEAM-14)", async () => {
    await assertFails(save(as('hal'), plan('hal', 'eG', { groupId: 'grpA' }), 'eG'));
    await assertFails(save(root(), plan('root', 'eG', { groupId: 'grpA' }), 'eG'));
  });
});
