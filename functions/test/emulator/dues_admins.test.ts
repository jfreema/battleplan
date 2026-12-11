// Dues Admins and the unpaid dues total on the server (SPEC DUES-6,
// LEDGER-1; the owner, 2026-12-10: "should be another role called "Dues
// Admin" that can see who owes what and be able to assign dues or waive
// them", and "the accounting role only give access to the ledger and the
// overall unpaid amount"). The owner makes them (setDuesAdmin); they add,
// edit, and delete dues as admins do; leaving, removal, a transfer, and a
// deleted account take the record away; and the unpaid total kept for the
// Ledger follows the shares. Runs against the Firestore emulator:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { removeAccountFromDuesAdmins } from '../../src/dues/admins.js';
import { deleteDue, saveDue, setDuesAdmin } from '../../src/dues/handlers.js';
import {
  dueChargeWritten,
  duesUnpaidOf,
  movesUnpaid,
  recomputeDuesUnpaid,
  recomputeLedgerSummary,
} from '../../src/ledger/service.js';
import { db } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import * as teams from '../../src/teams/handlers.js';
import { fillDuesUnpaid } from '../../src/teams/migrations.js';
import { deleteGroupData } from '../../src/teams/service.js';

vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({ sendEach: async () => ({ responses: [], successCount: 0, failureCount: 0 }) }),
}));

const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
const G = 'teamA';
const OLD = Timestamp.fromDate(new Date('2026-10-01T00:00:00Z'));

type Callable = { run: (request: never) => Promise<unknown> };
const run = <T = Record<string, unknown>>(fn: Callable, uid: string, data: object = {}, token: object = {}) =>
  fn.run({ data, auth: { uid, token }, rawRequest: { ip: '1.2.3.4' } } as never) as Promise<T>;
const make = (uid: string, target: string, on: boolean, token: object = {}, g = G) =>
  run(setDuesAdmin, uid, { groupId: g, uid: target, on }, token);

/** The HttpsError code a call refused with, or 'ok'. */
async function refusal(p: Promise<unknown>): Promise<string> {
  try {
    await p;
  } catch (e) {
    if (e instanceof HttpsError) return e.code;
    throw e;
  }
  return 'ok';
}

const record = async (uid: string, g = G) =>
  (await db().collection(Collections.duesAdmins).doc(`${g}_${uid}`).get()).data();
const summary = async (g = G) => (await db().collection(Collections.ledgerSummaries).doc(g).get()).data();

/** A share as saveDue stores it, with what's been paid. */
function share(extra: object = {}): Record<string, unknown> {
  return {
    groupId: G, dueId: 'd1', title: 'Uniform fee', amountCents: 4500, dueOn: null, participantType: 'player',
    participantId: 'emma', participantName: 'Emma #7', status: 'owed', paidAt: null, payments: [], paidCents: 0,
    updatedBy: 'alice', updatedAt: OLD, ...extra,
  };
}

/** Writes share [id] and runs what its trigger runs. */
async function write(id: string, data: Record<string, unknown> | null): Promise<void> {
  const ref = db().collection(Collections.dueCharges).doc(id);
  const before = (await ref.get()).data();
  if (data) await ref.set(data);
  else await ref.delete();
  await dueChargeWritten(id, before, data ?? undefined);
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

// teamA: alice owner, carol admin, bob, will and dana members, dana a Dues
// Admin; a player, emma. archived: alice owner. teamB: gina owner, bob a
// member there too. dm1: alice and bob, a direct chat.
beforeEach(async () => {
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  const groups = db().collection(Collections.groups);
  await groups.doc(G).set({ name: 'Thunder', kind: 'team', ownerId: 'alice', storageBytes: 0, storageQuotaBytes: 1e9 });
  await groups.doc('archived').set({ name: 'Old', kind: 'team', ownerId: 'alice', archivedAt: OLD });
  await groups.doc('teamB').set({ name: 'Bolts', kind: 'team', ownerId: 'gina' });
  await groups.doc('dm1').set({ name: '', kind: 'direct', ownerId: null, uids: ['alice', 'bob'] });
  const member = (g: string, uid: string, role: string) =>
    db().collection(Collections.groupMembers).doc(`${g}_${uid}`).set({ groupId: g, uid, role, displayName: uid });
  await member(G, 'alice', 'owner');
  await member(G, 'carol', 'admin');
  await member(G, 'bob', 'member');
  await member(G, 'will', 'member');
  await member(G, 'dana', 'member');
  await member('archived', 'alice', 'owner');
  await member('archived', 'bob', 'member');
  await member('teamB', 'gina', 'owner');
  await member('teamB', 'bob', 'member');
  await member('dm1', 'alice', 'member');
  await member('dm1', 'bob', 'member');
  await db().collection(Collections.players).doc('emma').set({ groupId: G, displayName: 'Emma', jerseyNumber: '7', status: 'active' });
  await db().collection(Collections.duesAdmins).doc(`${G}_dana`).set({ groupId: G, uid: 'dana', grantedBy: 'alice', createdAt: OLD });
});

describe('setDuesAdmin (DUES-6)', () => {
  it('the owner makes a member a Dues Admin and takes it back, audited', async () => {
    await make('alice', 'will', true);
    expect(await record('will')).toMatchObject({ groupId: G, uid: 'will', grantedBy: 'alice' });
    // Again: nothing more to do, and no second audit entry.
    await make('alice', 'will', true);
    await make('alice', 'will', false);
    expect(await record('will')).toBeUndefined();
    const logs = await db().collection(Collections.auditLogs).where('action', '==', 'setDuesAdmin').get();
    expect(logs.docs.map((d) => [d.get('before.duesAdmin'), d.get('after.duesAdmin')]).sort()).toEqual(
      [[false, true], [true, false]].sort(),
    );
  });

  it('is the owner\'s alone: not an admin, a Dues Admin, or a member; super admins may, for support', async () => {
    for (const uid of ['carol', 'dana', 'bob']) expect(await refusal(make(uid, 'will', true))).toBe('permission-denied');
    expect(await record('will')).toBeUndefined();
    await make('root', 'will', true, { superAdmin: true });
    expect(await record('will')).toMatchObject({ grantedBy: 'root' });
  });

  it('only for someone on the team, never the owner, on an open team', async () => {
    expect(await refusal(make('alice', 'gina', true))).toBe('not-found');
    expect(await refusal(make('alice', 'alice', true))).toBe('invalid-argument');
    expect(await refusal(make('alice', 'bob', true, {}, 'archived'))).toBe('failed-precondition');
    // A direct conversation has no owner, and no dues.
    expect(await refusal(make('alice', 'bob', true, {}, 'dm1'))).toBe('permission-denied');
    expect(await refusal(run(setDuesAdmin, 'alice', { groupId: G, uid: 'will' }))).toBe('invalid-argument');
  });
});

describe('a Dues Admin runs the dues (DUES-1, DUES-6)', () => {
  const terms = { groupId: G, title: 'Uniform fee', amountCents: 4500, dueOn: null, note: '', participantIds: ['emma'] };

  it('adds, edits, and deletes a due, as an admin does', async () => {
    const { dueId } = await run<{ dueId: string }>(saveDue, 'dana', terms);
    expect((await db().collection(Collections.dueCharges).doc(`${dueId}_emma`).get()).get('amountCents')).toBe(4500);
    await run(saveDue, 'dana', { ...terms, dueId, amountCents: 5000 });
    expect((await db().collection(Collections.dueCharges).doc(`${dueId}_emma`).get()).get('amountCents')).toBe(5000);
    await run(deleteDue, 'dana', { dueId });
    expect((await db().collection(Collections.dues).doc(dueId).get()).exists).toBe(false);
  });

  it("a member who isn't one can't, nor one whose record is another team's, or who left", async () => {
    expect(await refusal(run(saveDue, 'bob', terms))).toBe('permission-denied');
    await db().collection(Collections.duesAdmins).doc('teamB_bob').set({ groupId: 'teamB', uid: 'bob', grantedBy: 'gina' });
    expect(await refusal(run(saveDue, 'bob', terms))).toBe('permission-denied');
    // A record left behind without a membership counts for nothing.
    await db().collection(Collections.duesAdmins).doc(`${G}_zed`).set({ groupId: G, uid: 'zed', grantedBy: 'alice' });
    expect(await refusal(run(saveDue, 'zed', terms))).toBe('permission-denied');
  });

  it('on an archived team, nothing', async () => {
    await db().collection(Collections.groups).doc(G).update({ archivedAt: OLD });
    expect(await refusal(run(saveDue, 'dana', terms))).toBe('failed-precondition');
  });
});

describe('who stays a Dues Admin as the team changes', () => {
  it('leaving or being removed takes it away', async () => {
    await run(teams.leaveGroup, 'dana', { groupId: G });
    expect(await record('dana')).toBeUndefined();
    await make('alice', 'will', true);
    await run(teams.removeMember, 'alice', { groupId: G, uid: 'will' });
    expect(await record('will')).toBeUndefined();
  });

  it('a new owner needs none, and a deleted account loses every record', async () => {
    await run(teams.transferOwnership, 'alice', { groupId: G, uid: 'dana' });
    expect(await record('dana')).toBeUndefined();
    await make('dana', 'bob', true);
    await db().collection(Collections.duesAdmins).doc('teamB_bob').set({ groupId: 'teamB', uid: 'bob', grantedBy: 'gina' });
    await removeAccountFromDuesAdmins('bob');
    expect(await record('bob')).toBeUndefined();
    expect(await record('bob', 'teamB')).toBeUndefined();
  });

  it('deleting the team deletes its records', async () => {
    await deleteGroupData(G);
    expect(await record('dana')).toBeUndefined();
  });
});

describe('the unpaid dues total, for the Ledger (LEDGER-1)', () => {
  it("is every owed share's amount less what was paid on it", async () => {
    await write('d1_emma', share());
    expect((await summary())?.duesUnpaidCents).toBe(4500);
    // A part paid: what's left.
    await write('d1_emma', share({ paidCents: 2000, payments: [{ id: 'p1', amountCents: 2000 }] }));
    expect((await summary())?.duesUnpaidCents).toBe(2500);
    // Another share, from before payments were recorded (no paidCents).
    const old = share({ participantId: 'leo' });
    delete old.paidCents;
    delete old.payments;
    await write('d1_leo', old);
    expect((await summary())?.duesUnpaidCents).toBe(7000);
    // Paid in full, and the rest waived: nothing left on either.
    await write('d1_emma', share({ status: 'paid', paidCents: 4500, paidAt: OLD }));
    await write('d1_leo', { ...old, status: 'waived' });
    expect((await summary())?.duesUnpaidCents).toBe(0);
    // Deleted with its due.
    await write('d1_ava', share({ participantId: 'ava' }));
    expect((await summary())?.duesUnpaidCents).toBe(4500);
    await write('d1_ava', null);
    expect((await summary())?.duesUnpaidCents).toBe(0);
    // Other teams' shares never count.
    await db().collection(Collections.dueCharges).doc('x_kid').set(share({ groupId: 'teamB' }));
    expect(await duesUnpaidOf(G)).toBe(0);
  });

  it('sits beside the balance, and neither write loses the other', async () => {
    await db().collection(Collections.ledgerEntries).doc('l1').set({
      groupId: G, direction: 'moneyIn', amountCents: 1000, removedAt: null,
    });
    await recomputeLedgerSummary(G);
    await write('d1_emma', share());
    await recomputeLedgerSummary(G);
    expect(await summary()).toMatchObject({ balanceCents: 1000, duesUnpaidCents: 4500 });
  });

  it('is recomputed only when the share can move it', () => {
    const a = share();
    expect(movesUnpaid(undefined, a)).toBe(true);
    expect(movesUnpaid(a, undefined)).toBe(true);
    expect(movesUnpaid(a, share({ participantName: 'Emma R. #7' }))).toBe(false);
    expect(movesUnpaid(a, { ...a, paidCents: 100 })).toBe(true);
    expect(movesUnpaid(a, { ...a, amountCents: 4000 })).toBe(true);
    expect(movesUnpaid(a, { ...a, status: 'waived' })).toBe(true);
  });

  it('leaves a team being deleted, or a direct conversation, alone', async () => {
    await db().collection(Collections.dueCharges).doc('d1_emma').set(share());
    await db().collection(Collections.groups).doc(G).update({ deletingAt: OLD });
    expect(await recomputeDuesUnpaid(G)).toBeNull();
    expect(await summary()).toBeUndefined();
    expect(await recomputeDuesUnpaid('dm1')).toBeNull();
  });

  it('is filled once for every team that already has dues', async () => {
    await db().collection(Collections.dues).doc('d1').set({ groupId: G, title: 'Uniform fee', amountCents: 4500 });
    await db().collection(Collections.dueCharges).doc('d1_emma').set(share());
    expect(await fillDuesUnpaid()).toBe(1);
    expect((await summary())?.duesUnpaidCents).toBe(4500);
    expect(await fillDuesUnpaid()).toBeNull();
  });
});
