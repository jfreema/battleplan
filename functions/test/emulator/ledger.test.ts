// The team ledger on the server (SPEC LEDGER-1..LEDGER-6, #182): the owner
// makes treasurers (setLedgerAccess), the balance follows the lines, a
// receipt taken off a line goes, a dues payment taken back or a due deleted
// takes its line out, ownership and leaving move access, Media shows
// receipts only to those who see the ledger, the nightly cleanup removes
// receipts no line lists, and deleting a team or an account clears it.
// Runs against the Firestore and Storage emulators:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { deleteDue } from '../../src/dues/handlers.js';
import { setLedgerAccess } from '../../src/ledger/handlers.js';
import {
  ledgerEntryWritten,
  recomputeLedgerSummary,
  removeAccountFromLedger,
  removeOrphanReceiptFiles,
  removeUndonePayments,
} from '../../src/ledger/service.js';
import { db, storage } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import * as teams from '../../src/teams/handlers.js';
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
const grant = (uid: string, target: string, level: string | null, token: object = {}, g = G) =>
  run(setLedgerAccess, uid, { groupId: g, uid: target, level }, token);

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

const access = async (uid: string, g = G) => (await db().collection(Collections.ledgerAccess).doc(`${g}_${uid}`).get()).data();
const entry = async (id: string) => (await db().collection(Collections.ledgerEntries).doc(id).get()).data();
const summary = async (g = G) => (await db().collection(Collections.ledgerSummaries).doc(g).get()).data();
const fileExists = async (path: string) => (await storage().bucket().file(path).exists())[0];
const file = (path: string) => storage().bucket().file(path).save(Buffer.from('receipt'), { contentType: 'image/jpeg', resumable: false });

/** A line as the app stores it. */
function line(extra: object = {}): Record<string, unknown> {
  return {
    groupId: G, direction: 'moneyOut', amountCents: 1000, occurredOn: '2026-12-01', title: 'Refs', note: '',
    category: 'officials', party: '', method: null, receipts: [], source: 'manual', removedAt: null, removedBy: null,
    createdBy: 'will', createdAt: OLD, updatedBy: 'will', updatedAt: OLD, ...extra,
  };
}

/** Writes line [id] and runs what its trigger runs. */
async function write(id: string, data: Record<string, unknown> | null): Promise<void> {
  const ref = db().collection(Collections.ledgerEntries).doc(id);
  const before = (await ref.get()).data();
  if (data) await ref.set(data);
  else await ref.delete();
  await ledgerEntryWritten(before, data ?? undefined);
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

// teamA: alice owner, carol admin, bob and will members, tina a Read
// treasurer. archived: alice owner. dm1: alice and bob, a direct chat.
beforeEach(async () => {
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  await storage().bucket().deleteFiles({ prefix: 'groups/' });
  const groups = db().collection(Collections.groups);
  await groups.doc(G).set({ name: 'Thunder', kind: 'team', ownerId: 'alice', storageBytes: 0, storageQuotaBytes: 1e9 });
  await groups.doc('archived').set({ name: 'Old', kind: 'team', ownerId: 'alice', archivedAt: OLD });
  await groups.doc('dm1').set({ name: '', kind: 'direct', ownerId: null, uids: ['alice', 'bob'] });
  const member = (g: string, uid: string, role: string) =>
    db().collection(Collections.groupMembers).doc(`${g}_${uid}`).set({ groupId: g, uid, role, displayName: uid });
  await member(G, 'alice', 'owner');
  await member(G, 'carol', 'admin');
  await member(G, 'bob', 'member');
  await member(G, 'will', 'member');
  await member(G, 'tina', 'member');
  await member('archived', 'alice', 'owner');
  await member('archived', 'bob', 'member');
  await member('dm1', 'alice', 'member');
  await member('dm1', 'bob', 'member');
  await db().collection(Collections.ledgerAccess).doc(`${G}_tina`).set({ groupId: G, uid: 'tina', level: 'read', grantedBy: 'alice' });
});

describe('setLedgerAccess (LEDGER-2)', () => {
  it('the owner makes a member a treasurer, changes the level, and takes it away, audited', async () => {
    await grant('alice', 'will', 'readWrite');
    expect(await access('will')).toMatchObject({ groupId: G, uid: 'will', level: 'readWrite', grantedBy: 'alice' });
    await grant('alice', 'will', 'read');
    expect((await access('will'))?.level).toBe('read');
    await grant('alice', 'will', null);
    expect(await access('will')).toBeUndefined();
    const logs = await db().collection(Collections.auditLogs).where('action', '==', 'setLedgerAccess').get();
    expect(logs.docs.map((d) => [d.get('before.level'), d.get('after.level')]).sort()).toEqual(
      [[null, 'readWrite'], ['read', null], ['readWrite', 'read']].sort(),
    );
  });

  it('is the owner alone: not admins, treasurers, or members', async () => {
    for (const uid of ['carol', 'tina', 'bob']) expect(await refusal(grant(uid, 'will', 'read'))).toBe('permission-denied');
    expect(await access('will')).toBeUndefined();
  });

  it("a super admin may, for support", async () => {
    expect(await refusal(grant('root', 'will', 'read', { superAdmin: true }))).toBe('ok');
  });

  it("only for someone on the team who isn't its owner, on an open team, never a direct chat", async () => {
    expect(await refusal(grant('alice', 'stranger', 'read'))).toBe('not-found');
    expect(await refusal(grant('alice', 'alice', 'read'))).toBe('invalid-argument');
    expect(await refusal(grant('alice', 'bob', 'read', {}, 'archived'))).toBe('failed-precondition');
    // Nobody owns a direct chat, and it's no team even to a super admin.
    expect(await refusal(grant('alice', 'bob', 'read', {}, 'dm1'))).toBe('permission-denied');
    expect(await refusal(grant('root', 'bob', 'read', { superAdmin: true }, 'dm1'))).toBe('not-found');
    expect(await refusal(grant('alice', 'bob', 'admin'))).toBe('invalid-argument');
  });
});

describe('the balance (ledgerSummaries)', () => {
  it('is money in less money out, of the lines that count', async () => {
    await write('a', line({ direction: 'moneyIn', amountCents: 5000 }));
    await write('b', line({ amountCents: 1200 }));
    await write('c', line({ amountCents: 999, removedAt: OLD, removedBy: 'will' }));
    expect(await summary()).toMatchObject({ groupId: G, inCents: 5000, outCents: 1200, balanceCents: 3800, entryCount: 2 });
    await write('b', line({ amountCents: 1200, removedAt: OLD, removedBy: 'will' }));
    expect(await summary()).toMatchObject({ balanceCents: 5000, entryCount: 1 });
    await write('a', line({ direction: 'moneyOut', amountCents: 5000 }));
    expect(await summary()).toMatchObject({ inCents: 0, outCents: 5000, balanceCents: -5000 });
  });

  it("a team being deleted gets no summary again", async () => {
    await db().collection(Collections.groups).doc(G).update({ deletingAt: OLD });
    expect(await recomputeLedgerSummary(G)).toBeNull();
    expect(await summary()).toBeUndefined();
  });
});

describe('receipts', () => {
  it('one taken off a line goes; a removed line keeps its own', async () => {
    const a = `groups/${G}/ledger/l1/a.jpg`;
    const b = `groups/${G}/ledger/l1/b.jpg`;
    await file(a);
    await file(b);
    const receipt = (path: string) => ({ path, name: 'r.jpg', contentType: 'image/jpeg', sizeBytes: 7 });
    await write('l1', line({ receipts: [receipt(a), receipt(b)] }));
    await write('l1', line({ receipts: [receipt(a)] }));
    expect(await fileExists(a)).toBe(true);
    expect(await fileExists(b)).toBe(false);
    await write('l1', line({ receipts: [receipt(a)], removedAt: OLD, removedBy: 'will' }));
    expect(await fileExists(a)).toBe(true);
  });

  it('the nightly cleanup removes uploads a day old that no line lists', async () => {
    const listed = `groups/${G}/ledger/l1/a.jpg`;
    const orphan = `groups/${G}/ledger/l2/b.jpg`;
    await file(listed);
    await file(orphan);
    await db().collection(Collections.ledgerEntries).doc('l1').set(line({ receipts: [{ path: listed, name: 'a', contentType: 'image/jpeg', sizeBytes: 7 }] }));
    expect(await removeOrphanReceiptFiles(G)).toBe(0);
    expect(await removeOrphanReceiptFiles(G, Date.now() + 2 * 24 * 3600_000)).toBe(1);
    expect(await fileExists(listed)).toBe(true);
    expect(await fileExists(orphan)).toBe(false);
  });
});

describe('dues lines (Add to ledger, #182)', () => {
  const p = (id: string) => ({ id, amountCents: 2000, paidOn: '2026-12-02', by: 'alice', note: '' });
  const duesLine = (paymentId: string, extra: object = {}) =>
    line({ direction: 'moneyIn', category: 'dues', source: 'dues', dueId: 'd1', chargeId: 'd1_emma', payment: p(paymentId), ...extra });

  it('a payment taken back in Dues takes its line out, with why', async () => {
    await db().collection(Collections.ledgerEntries).doc('due_d1_emma_p1').set(duesLine('p1'));
    await db().collection(Collections.ledgerEntries).doc('due_d1_emma_p2').set(duesLine('p2'));
    expect(await removeUndonePayments('d1_emma', { payments: [p('p1'), p('p2')] }, { payments: [p('p1')] })).toBe(1);
    expect(await entry('due_d1_emma_p2')).toMatchObject({ removedBy: null, removedReason: 'paymentUndone' });
    expect((await entry('due_d1_emma_p2'))?.removedAt).toBeInstanceOf(Timestamp);
    expect((await entry('due_d1_emma_p1'))?.removedAt).toBeNull();
    // Nothing taken back, or a payment never in the ledger: nothing to do.
    expect(await removeUndonePayments('d1_emma', { payments: [p('p1')] }, { payments: [p('p1'), p('p3')] })).toBe(0);
    expect(await removeUndonePayments('d1_emma', { payments: [p('p9')] }, { payments: [] })).toBe(0);
  });

  it("one a treasurer removed already keeps who removed it", async () => {
    await db().collection(Collections.ledgerEntries).doc('due_d1_emma_p1').set(duesLine('p1', { removedAt: OLD, removedBy: 'will' }));
    expect(await removeUndonePayments('d1_emma', { payments: [p('p1')] }, { payments: [] })).toBe(0);
    expect(await entry('due_d1_emma_p1')).toMatchObject({ removedBy: 'will' });
  });

  it('deleting a due takes its lines out too', async () => {
    await db().collection(Collections.dues).doc('d1').set({ groupId: G, title: 'Uniforms', amountCents: 4500, createdBy: 'alice' });
    await db().collection(Collections.dueCharges).doc('d1_emma').set({ groupId: G, dueId: 'd1', payments: [p('p1')] });
    await db().collection(Collections.ledgerEntries).doc('due_d1_emma_p1').set(duesLine('p1'));
    await db().collection(Collections.ledgerEntries).doc('other').set(line());
    await run(deleteDue, 'alice', { dueId: 'd1' });
    expect(await entry('due_d1_emma_p1')).toMatchObject({ removedReason: 'dueDeleted' });
    expect((await entry('other'))?.removedAt).toBeNull();
  });
});

describe('who keeps access as the team changes', () => {
  it('a new owner sees it by role, and the old owner stays a Read and write treasurer', async () => {
    await grant('alice', 'will', 'read');
    await run(teams.transferOwnership, 'alice', { groupId: G, uid: 'will' });
    expect(await access('will')).toBeUndefined();
    expect(await access('alice')).toMatchObject({ level: 'readWrite' });
  });

  it('leaving or being removed takes access away', async () => {
    await run(teams.leaveGroup, 'tina', { groupId: G });
    expect(await access('tina')).toBeUndefined();
    await grant('alice', 'will', 'readWrite');
    await run(teams.removeMember, 'alice', { groupId: G, uid: 'will' });
    expect(await access('will')).toBeUndefined();
  });

  it('a deleted account loses every record, and its lines stay', async () => {
    await db().collection(Collections.ledgerEntries).doc('l1').set(line({ createdBy: 'tina' }));
    await removeAccountFromLedger('tina');
    expect(await access('tina')).toBeUndefined();
    expect(await entry('l1')).toBeDefined();
  });

  it('deleting the team deletes its ledger, and no summary comes back', async () => {
    await write('l1', line());
    await file(`groups/${G}/ledger/l1/a.jpg`);
    await db().collection(Collections.groups).doc(G).update({ deletingAt: OLD });
    await deleteGroupData(G);
    for (const c of [Collections.ledgerEntries, Collections.ledgerAccess, Collections.ledgerSummaries]) {
      expect((await db().collection(c).where('groupId', '==', G).get()).size).toBe(0);
    }
    await ledgerEntryWritten(line(), undefined);
    expect(await summary()).toBeUndefined();
    expect(await fileExists(`groups/${G}/ledger/l1/a.jpg`)).toBe(false);
  });
});

describe('receipts in Media (STORE-5)', () => {
  const path = `groups/${G}/ledger/l1/a.jpg`;
  beforeEach(async () => {
    await file(path);
    await db().collection(Collections.ledgerEntries).doc('l1').set(line({ title: 'Field rental', receipts: [{ path, name: 'a', contentType: 'image/jpeg', sizeBytes: 7 }] }));
  });

  type Listing = { items: { path: string; kind: string; entryTitle?: string; current?: boolean }[]; hiddenReceipts: { count: number; bytes: number } };

  it("an admin who can't see the ledger sees only how many receipts there are", async () => {
    const listing = await run<Listing>(teams.listTeamMedia, 'carol', { groupId: G });
    expect(listing.items.map((i) => i.path)).not.toContain(path);
    expect(listing.hiddenReceipts).toEqual({ count: 1, bytes: 7 });
    expect(await refusal(run(teams.deleteTeamMedia, 'carol', { groupId: G, path }))).toBe('permission-denied');
    expect(await fileExists(path)).toBe(true);
  });

  it('the owner sees each with its line, and deleting one takes it off the line', async () => {
    const listing = await run<Listing>(teams.listTeamMedia, 'alice', { groupId: G });
    expect(listing.items.find((i) => i.path === path)).toMatchObject({ kind: 'receipt', entryTitle: 'Field rental', current: true });
    expect(listing.hiddenReceipts).toEqual({ count: 0, bytes: 0 });
    expect(await run(teams.deleteTeamMedia, 'alice', { groupId: G, path })).toMatchObject({ kind: 'receipt', fixed: 'receiptRemoved' });
    expect((await entry('l1'))?.receipts).toEqual([]);
    expect(await fileExists(path)).toBe(false);
  });
});
