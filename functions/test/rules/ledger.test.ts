// Security rules for the team ledger (SPEC LEDGER-1..LEDGER-6, #182): a
// team's own books, seen only by its owner and the treasurers the owner adds
// (ledgerAccess, 'read' or 'readWrite', written only by setLedgerAccess),
// and by super admins for moderation. Not its admins, and nobody else on the
// team. Read and write treasurers and the owner add, edit, and remove
// lines, never delete them; a dues payment copied in must be exactly the
// payment its charge holds; the balance (ledgerSummaries) is the server's.
// Receipts in Storage follow the same people. Run against the emulator:
//   npm --prefix functions run emulators:test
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

type Db = firebase.firestore.Firestore;

let env: RulesTestEnvironment;
const now = () => firebase.firestore.FieldValue.serverTimestamp();
const ts = (iso: string) => firebase.firestore.Timestamp.fromDate(new Date(iso));
const OLD = ts('2026-10-01T00:00:00Z');
const MB = 1024 * 1024;
const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0]);
const as = (uid: string): Db => env.authenticatedContext(uid).firestore();
const root = (): Db => env.authenticatedContext('root', { superAdmin: true }).firestore();

/** A line as the app writes it, typed in on the Ledger, every field there. */
const line = (uid: string, extra: object = {}): Record<string, unknown> => ({
  groupId: 'teamA',
  direction: 'moneyOut',
  amountCents: 12500,
  occurredOn: '2026-12-01',
  title: 'Referee fees',
  note: 'Two games',
  category: 'officials',
  party: 'County Refs',
  method: 'check',
  receipts: [],
  source: 'manual',
  removedAt: null,
  removedBy: null,
  createdBy: uid,
  createdAt: now(),
  updatedBy: uid,
  updatedAt: now(),
  ...extra,
});

/** A line as stored, for seeding. */
const storedLine = (extra: object = {}) => ({
  ...line('will'),
  createdAt: OLD,
  updatedAt: OLD,
  ...extra,
});

const receipt = (entryId: string, name = 'r.jpg', g = 'teamA') => ({
  path: `groups/${g}/ledger/${entryId}/${name}`,
  name,
  contentType: 'image/jpeg',
  sizeBytes: 2048,
});

/** A payment as the app records it in Dues. */
const payment = (by: string, id = 'pay12345678') => ({ id, amountCents: 2000, paidOn: '2026-12-02', by, note: 'Venmo' });

/** A dues line for [p] on charge d1_emma, as the Add to ledger box writes it. */
const duesLine = (uid: string, p: object, extra: object = {}): Record<string, unknown> => ({
  ...line(uid),
  direction: 'moneyIn',
  amountCents: (p as { amountCents: number }).amountCents,
  occurredOn: (p as { paidOn: string }).paidOn,
  title: 'Uniforms',
  note: (p as { note: string }).note,
  category: 'dues',
  party: 'Emma',
  method: null,
  source: 'dues',
  dueId: 'd1',
  chargeId: 'd1_emma',
  payment: p,
  ...extra,
});

/** The charge after [p] is recorded on it (paidCents up, owed still). */
const recorded = (uid: string, p: { amountCents: number }) => ({
  payments: [p],
  paidCents: p.amountCents,
  status: 'owed',
  paidAt: null,
  updatedBy: uid,
  updatedAt: now(),
});

/** Records [p] on d1_emma and copies it into the ledger in one write. */
const recordWithLine = (uid: string, p: ReturnType<typeof payment>, extra: object = {}) => {
  const db = as(uid);
  return db
    .batch()
    .update(db.doc('dueCharges/d1_emma'), recorded(uid, p))
    .set(db.doc(`ledgerEntries/due_d1_emma_${p.id}`), duesLine(uid, p, extra))
    .commit();
};

const list = (db: Db, collection: string, g = 'teamA') => db.collection(collection).where('groupId', '==', g).limit(50).get();
const edit = (db: Db, uid: string, id: string, changes: object) =>
  db.doc(`ledgerEntries/${id}`).update({ updatedBy: uid, updatedAt: now(), ...changes });
const removeLine = (db: Db, uid: string, id: string) =>
  db.doc(`ledgerEntries/${id}`).update({ removedAt: now(), removedBy: uid, updatedBy: uid, updatedAt: now() });

const storageOf = (uid: string) =>
  uid === 'root' ? env.authenticatedContext('root', { superAdmin: true }).storage() : env.authenticatedContext(uid).storage();
const put = (uid: string, path: string, contentType = 'image/jpeg', bytes: Uint8Array = jpeg) =>
  storageOf(uid).ref(path).put(bytes, { contentType }).then(() => undefined);
const read = (uid: string, path: string) => storageOf(uid).ref(path).getMetadata();

// teamA: alice owner (owner = ownerId), carol admin with no access, bob a
// member, tina a Read treasurer, will a Read and write treasurer, dan an
// admin who's a Read and write treasurer too. teamB: gina owner. dm1 a
// direct conversation between alice and bob. Line l1 (will's) and a dues
// charge d1_emma with nothing paid yet. root is a super admin on no team.
async function seed() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const group = (g: string, kind: string, owner: string | null) =>
      db.doc(`groups/${g}`).set({
        name: g, nameLower: g.toLowerCase(), kind, ownerId: owner, settings: {}, storageBytes: 0, storageQuotaBytes: 100 * MB,
      });
    await group('teamA', 'team', 'alice');
    await group('teamB', 'team', 'gina');
    await db.doc('groups/dm1').set({ name: '', nameLower: '', kind: 'direct', uids: ['alice', 'bob'], ownerId: null, settings: {} });
    const member = (g: string, uid: string, role: string) =>
      db.doc(`groupMembers/${g}_${uid}`).set({ groupId: g, uid, role, displayName: uid, photoPath: null });
    await member('teamA', 'alice', 'owner');
    await member('teamA', 'carol', 'admin');
    await member('teamA', 'bob', 'member');
    await member('teamA', 'tina', 'member');
    await member('teamA', 'will', 'member');
    await member('teamA', 'dan', 'admin');
    await member('teamB', 'gina', 'owner');
    await member('dm1', 'alice', 'member');
    await member('dm1', 'bob', 'member');
    const access = (g: string, uid: string, level: string) =>
      db.doc(`ledgerAccess/${g}_${uid}`).set({ groupId: g, uid, level, grantedBy: 'alice', createdAt: OLD, updatedAt: OLD });
    await access('teamA', 'tina', 'read');
    await access('teamA', 'will', 'readWrite');
    await access('teamA', 'dan', 'readWrite');
    await db.doc('ledgerEntries/l1').set(storedLine());
    await db.doc('ledgerEntries/lB').set(storedLine({ groupId: 'teamB', createdBy: 'gina', updatedBy: 'gina' }));
    await db.doc('ledgerSummaries/teamA').set({ groupId: 'teamA', inCents: 0, outCents: 12500, balanceCents: -12500, entryCount: 1, updatedAt: OLD });
    await db.doc('dues/d1').set({ groupId: 'teamA', title: 'Uniforms', amountCents: 4500, dueOn: null, note: '', createdBy: 'alice', createdAt: OLD, updatedAt: OLD });
    await db.doc('dueCharges/d1_emma').set({
      groupId: 'teamA', dueId: 'd1', title: 'Uniforms', amountCents: 4500, dueOn: null, participantType: 'player',
      participantId: 'emma', participantName: 'Emma', status: 'owed', paidAt: null, updatedBy: 'alice', updatedAt: OLD,
    });
  });
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.storage().ref('groups/teamA/ledger/l1/r.jpg').put(jpeg, { contentType: 'image/jpeg' }).then(() => undefined);
  });
}

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-battleplan',
    firestore: { rules: readFileSync(resolve(process.cwd(), '../firestore.rules'), 'utf8') },
    storage: { rules: readFileSync(resolve(process.cwd(), '../storage.rules'), 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await seed();
});

afterAll(async () => {
  await env?.cleanup();
});

const setGroup = (g: string, fields: object) =>
  env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc(`groups/${g}`).update(fields));

describe('reading the ledger (LEDGER-1, LEDGER-2)', () => {
  it('is for the owner, its treasurers at either level, and super admins', async () => {
    for (const db of [as('alice'), as('tina'), as('will'), as('dan'), root()]) {
      await assertSucceeds(db.doc('ledgerEntries/l1').get());
      await assertSucceeds(list(db, 'ledgerEntries'));
      await assertSucceeds(db.doc('ledgerSummaries/teamA').get());
    }
    await assertSucceeds(as('gina').doc('ledgerEntries/lB').get());
  });

  it("is closed to the team's admins and members without access, and to other teams", async () => {
    for (const uid of ['carol', 'bob', 'gina']) {
      await assertFails(as(uid).doc('ledgerEntries/l1').get());
      await assertFails(list(as(uid), 'ledgerEntries'));
      await assertFails(as(uid).doc('ledgerSummaries/teamA').get());
    }
    await assertFails(as('tina').doc('ledgerEntries/lB').get());
  });

  it('must be a bounded list naming the team', async () => {
    await assertFails(as('alice').collection('ledgerEntries').where('groupId', '==', 'teamA').get());
    await assertFails(as('alice').collection('ledgerEntries').limit(10).get());
  });

  it('closes on a suspended team, to the owner and treasurers too', async () => {
    await setGroup('teamA', { suspendedAt: OLD });
    for (const uid of ['alice', 'tina', 'will']) {
      await assertFails(as(uid).doc('ledgerEntries/l1').get());
      await assertFails(as(uid).doc('ledgerSummaries/teamA').get());
    }
    await assertSucceeds(root().doc('ledgerEntries/l1').get());
  });

  it('stays open, read-only, on an archived team', async () => {
    await setGroup('teamA', { archivedAt: OLD });
    await assertSucceeds(as('tina').doc('ledgerEntries/l1').get());
    await assertFails(as('will').doc('ledgerEntries/l2').set(line('will')));
    await assertFails(edit(as('will'), 'will', 'l1', { title: 'Refs' }));
    await assertFails(removeLine(as('alice'), 'alice', 'l1'));
  });

  it('nobody writes the balance: the server keeps it', async () => {
    for (const db of [as('alice'), as('will'), root()]) {
      await assertFails(db.doc('ledgerSummaries/teamA').update({ balanceCents: 1 }));
      await assertFails(db.doc('ledgerSummaries/teamB').set({ groupId: 'teamB', balanceCents: 1 }));
      await assertFails(db.doc('ledgerSummaries/teamA').delete());
    }
    await assertFails(list(as('alice'), 'ledgerSummaries'));
  });
});

describe('treasurers (ledgerAccess, LEDGER-2)', () => {
  it('each reads their own record, and the owner and super admins read all of them', async () => {
    await assertSucceeds(as('tina').doc('ledgerAccess/teamA_tina').get());
    await assertSucceeds(as('tina').collection('ledgerAccess').where('uid', '==', 'tina').limit(10).get());
    await assertSucceeds(as('alice').doc('ledgerAccess/teamA_will').get());
    await assertSucceeds(list(as('alice'), 'ledgerAccess'));
    await assertSucceeds(list(root(), 'ledgerAccess'));
  });

  it("nobody else sees who's a treasurer: not other treasurers, admins, or members", async () => {
    await assertFails(as('tina').doc('ledgerAccess/teamA_will').get());
    await assertFails(list(as('will'), 'ledgerAccess'));
    for (const uid of ['carol', 'bob', 'gina']) {
      await assertFails(as(uid).doc('ledgerAccess/teamA_tina').get());
      await assertFails(list(as(uid), 'ledgerAccess'));
    }
    await assertFails(as('bob').collection('ledgerAccess').where('uid', '==', 'tina').limit(10).get());
  });

  it('only setLedgerAccess writes them: not the owner, and not a super admin in the app', async () => {
    const record = { groupId: 'teamA', uid: 'bob', level: 'read', grantedBy: 'alice', createdAt: now(), updatedAt: now() };
    for (const db of [as('alice'), root(), as('bob')]) {
      await assertFails(db.doc('ledgerAccess/teamA_bob').set(record));
      await assertFails(db.doc('ledgerAccess/teamA_tina').update({ level: 'readWrite' }));
      await assertFails(db.doc('ledgerAccess/teamA_tina').delete());
    }
    await assertFails(as('tina').doc('ledgerAccess/teamA_tina').update({ level: 'readWrite' }));
  });
});

describe('adding a line (LEDGER-3)', () => {
  it('is for the owner and Read and write treasurers', async () => {
    await assertSucceeds(as('alice').doc('ledgerEntries/a1').set(line('alice')));
    await assertSucceeds(as('will').doc('ledgerEntries/w1').set(line('will', { direction: 'moneyIn', category: 'fundraising' })));
    await assertSucceeds(as('dan').doc('ledgerEntries/d1').set(line('dan', { method: null, party: '', note: '' })));
  });

  it('is refused to Read treasurers, admins without access, members, other teams, and super admins', async () => {
    for (const uid of ['tina', 'carol', 'bob', 'gina']) {
      await assertFails(as(uid).doc(`ledgerEntries/n_${uid}`).set(line(uid)));
    }
    await assertFails(root().doc('ledgerEntries/nr').set(line('root')));
    await assertFails(as('gina').doc('ledgerEntries/ng').set(line('gina')));
    await assertSucceeds(as('gina').doc('ledgerEntries/ng').set(line('gina', { groupId: 'teamB' })));
  });

  it('takes only a whole, valid line, in its writer name, counting, from now', async () => {
    const bad: object[] = [
      { amountCents: 0 },
      { amountCents: 10_000_001 },
      { amountCents: 12.5 },
      { direction: 'in' },
      { occurredOn: '2026-13-01' },
      { title: '   ' },
      { title: 'x'.repeat(61) },
      { note: 'x'.repeat(281) },
      { category: 'snacks' },
      { party: 'x'.repeat(81) },
      { method: 'bitcoin' },
      { source: 'import' },
      { createdBy: 'alice' },
      { updatedBy: 'alice' },
      { createdAt: OLD },
      { removedAt: now(), removedBy: 'will' },
      { removedReason: 'paymentUndone' },
      { dueId: 'd1' },
      { extra: true },
    ];
    for (const change of bad) await assertFails(as('will').doc('ledgerEntries/w2').set(line('will', change)));
    const missing = line('will');
    delete missing.note;
    await assertFails(as('will').doc('ledgerEntries/w2').set(missing));
  });

  it("takes up to 5 receipts, each a file in the line's own folder", async () => {
    const five = ['a.jpg', 'b.jpg', 'c.jpg', 'd.jpg', 'e.pdf'].map((n) => receipt('w3', n));
    five[4] = { ...five[4], contentType: 'application/pdf' };
    await assertSucceeds(as('will').doc('ledgerEntries/w3').set(line('will', { receipts: five })));
    await assertFails(as('will').doc('ledgerEntries/w4').set(line('will', { receipts: [...five.map((r) => ({ ...r, path: r.path.replace('w3', 'w4') })), receipt('w4', 'f.jpg')] })));
    const bad: unknown[] = [
      receipt('other'),
      receipt('w4', 'r.jpg', 'teamB'),
      { ...receipt('w4'), path: 'groups/teamA/ledger/w4/x/r.jpg' },
      { ...receipt('w4'), path: 'groups/teamA/documents/w4/r.jpg' },
      { ...receipt('w4'), contentType: 7 },
      { ...receipt('w4'), sizeBytes: '2048' },
      { ...receipt('w4'), name: 'x'.repeat(101) },
      { ...receipt('w4'), extra: 1 },
      'groups/teamA/ledger/w4/r.jpg',
    ];
    for (const r of bad) await assertFails(as('will').doc('ledgerEntries/w4').set(line('will', { receipts: [r] })));
  });

  it('none on a direct conversation', async () => {
    await assertFails(as('alice').doc('ledgerEntries/dm').set(line('alice', { groupId: 'dm1' })));
  });
});

describe('editing and removing a line (LEDGER-3)', () => {
  it('a writer edits a typed-in line, but not who made it, its kind, or its team', async () => {
    await assertSucceeds(edit(as('alice'), 'alice', 'l1', { title: 'Refs', amountCents: 13000, method: 'cash' }));
    await assertSucceeds(edit(as('will'), 'will', 'l1', { receipts: [receipt('l1')] }));
    await assertFails(edit(as('will'), 'will', 'l1', { createdBy: 'will2' }));
    await assertFails(edit(as('will'), 'will', 'l1', { source: 'dues' }));
    await assertFails(edit(as('will'), 'will', 'l1', { groupId: 'teamB' }));
    await assertFails(edit(as('will'), 'will', 'l1', { title: '' }));
    await assertFails(edit(as('will'), 'alice', 'l1', { title: 'Refs' }));
    await assertFails(as('will').doc('ledgerEntries/l1').update({ title: 'Refs' }));
  });

  it("is refused to Read treasurers, admins without access, and super admins", async () => {
    await assertFails(edit(as('tina'), 'tina', 'l1', { title: 'Refs' }));
    await assertFails(edit(as('carol'), 'carol', 'l1', { title: 'Refs' }));
    await assertFails(edit(root(), 'root', 'l1', { title: 'Refs' }));
    await assertFails(removeLine(as('tina'), 'tina', 'l1'));
    await assertFails(removeLine(root(), 'root', 'l1'));
  });

  it('a writer removes a line, in their name, now; never deletes it, or brings it back', async () => {
    await assertFails(as('will').doc('ledgerEntries/l1').update({ removedAt: now(), removedBy: 'alice', updatedBy: 'will', updatedAt: now() }));
    await assertFails(as('will').doc('ledgerEntries/l1').update({ removedAt: OLD, removedBy: 'will', updatedBy: 'will', updatedAt: now() }));
    await assertFails(as('will').doc('ledgerEntries/l1').update({ removedAt: now(), removedBy: 'will', removedReason: 'x', updatedBy: 'will', updatedAt: now() }));
    await assertSucceeds(removeLine(as('will'), 'will', 'l1'));
    await assertFails(edit(as('will'), 'will', 'l1', { removedAt: null, removedBy: null }));
    await assertFails(edit(as('will'), 'will', 'l1', { title: 'Refs' }));
    for (const db of [as('alice'), as('will'), root()]) await assertFails(db.doc('ledgerEntries/l1').delete());
  });
});

describe('a dues payment in the ledger (Add to ledger, #182)', () => {
  it('goes in with the payment, in one write, by the owner or an admin who keeps the books', async () => {
    await assertSucceeds(recordWithLine('alice', payment('alice')));
    await env.clearFirestore();
    await seed();
    await assertSucceeds(recordWithLine('dan', payment('dan')));
  });

  it('or later, for a payment already recorded', async () => {
    const p = payment('carol');
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('dueCharges/d1_emma').update({ payments: [p], paidCents: 2000 }));
    await assertSucceeds(as('alice').doc(`ledgerEntries/due_d1_emma_${p.id}`).set(duesLine('alice', p)));
  });

  it("not by an admin who can't see the ledger, or a treasurer who can't record dues", async () => {
    await assertFails(recordWithLine('carol', payment('carol')));
    // Will keeps the books but isn't an admin, so he records no payments.
    const p = payment('alice');
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('dueCharges/d1_emma').update({ payments: [p], paidCents: 2000 }));
    await assertFails(as('will').doc(`ledgerEntries/due_d1_emma_${p.id}`).set(duesLine('will', p)));
  });

  it('must be the payment exactly as the charge has it, under its own ID', async () => {
    const p = payment('alice');
    const bad: object[] = [
      { amountCents: 2500 },
      { occurredOn: '2026-12-03' },
      { direction: 'moneyOut' },
      { category: 'fees' },
      { method: 'venmo' },
      { title: 'Jerseys' },
      { party: 'Finn' },
      { note: 'Cash' },
      { receipts: [receipt(`due_d1_emma_${p.id}`)] },
      { payment: { ...p, amountCents: 2500 }, amountCents: 2500 },
      { dueId: 'd2' },
    ];
    for (const change of bad) await assertFails(recordWithLine('alice', p, change));
    const db = as('alice');
    await assertFails(
      db.batch()
        .update(db.doc('dueCharges/d1_emma'), recorded('alice', p))
        .set(db.doc('ledgerEntries/due_d1_emma_other1234'), duesLine('alice', p))
        .commit(),
    );
    // No payment recorded: nothing to copy.
    await assertFails(db.doc(`ledgerEntries/due_d1_emma_${p.id}`).set(duesLine('alice', p)));
  });

  it('is never edited, only removed', async () => {
    const p = payment('alice');
    await assertSucceeds(recordWithLine('alice', p));
    const id = `due_d1_emma_${p.id}`;
    await assertFails(edit(as('alice'), 'alice', id, { title: 'Jerseys' }));
    await assertFails(edit(as('alice'), 'alice', id, { amountCents: 1 }));
    await assertSucceeds(removeLine(as('will'), 'will', id));
  });
});

describe('receipts in Storage (LEDGER-4)', () => {
  const at = (entry: string, file = 'r.jpg') => `groups/teamA/ledger/${entry}/${file}`;

  it('the owner and Read and write treasurers upload photos and PDFs up to 10 MB', async () => {
    await assertSucceeds(put('alice', at('n1')));
    await assertSucceeds(put('will', at('n2', 'r.pdf'), 'application/pdf'));
    await assertFails(put('will', at('n3', 'r.svg'), 'image/svg+xml'));
    await assertFails(put('will', at('n3', 'r.txt'), 'text/plain'));
    await assertFails(put('will', at('n3'), 'image/jpeg', new Uint8Array(10 * MB + 1)));
  });

  it("Read treasurers, admins without access, members, and super admins don't upload", async () => {
    for (const uid of ['tina', 'carol', 'bob', 'gina', 'root']) await assertFails(put(uid, at(`x_${uid}`)));
  });

  it('only the owner, treasurers, and super admins see them', async () => {
    for (const uid of ['alice', 'tina', 'will', 'root']) await assertSucceeds(read(uid, at('l1')));
    for (const uid of ['carol', 'bob', 'gina']) await assertFails(read(uid, at('l1')));
  });

  it('a suspended team closes them, and a full or archived one takes none', async () => {
    await setGroup('teamA', { suspendedAt: OLD });
    await assertFails(read('tina', at('l1')));
    await assertFails(read('alice', at('l1')));
    await assertFails(put('alice', at('n4')));
    await setGroup('teamA', { suspendedAt: null, archivedAt: OLD });
    await assertSucceeds(read('tina', at('l1')));
    await assertFails(put('alice', at('n4')));
    await setGroup('teamA', { archivedAt: null, storageBytes: 100 * MB });
    await assertFails(put('alice', at('n4')));
  });

  it('nobody deletes one in the app', async () => {
    for (const uid of ['alice', 'will']) await assertFails(storageOf(uid).ref(at('l1')).delete().then(() => undefined));
  });
});
