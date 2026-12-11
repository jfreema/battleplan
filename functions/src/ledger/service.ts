// Ledger domain service (SPEC LEDGER-1..LEDGER-6, #182, ARCH §6.2): owns
// ledgerEntries, ledgerAccess, and ledgerSummaries. A team's private books:
// only its owner and the treasurers the owner adds see them, at Read or
// Read and write (ledgerAccess, written only here). Lines are written by
// the app under the rules: typed in on the Ledger, or a dues payment copied
// in with the Add to ledger box in the same transaction as the payment.
// Here: who's a treasurer, the balance (recomputed from the lines, never
// added to, D12), receipts a line no longer lists, dues lines whose payment
// was taken back or whose due was deleted, and the receipts nothing lists.
import { AggregateField, FieldValue } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { audit } from '../audit/service.js';
import { db, storage } from '../shared/admin.js';
import { Collections, ID_SEPARATOR, ledgerLevelValues, type LedgerLevel } from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { roleOf, requireTeamOwner } from '../shared/roles.js';

const DAY_MS = 24 * 60 * 60 * 1000;

/** Who's asking: their uid, and whether they're a super admin (§3). */
export interface Actor {
  uid: string;
  superAdmin: boolean;
}

/** A document ID that can go in a composite ID (ARCH §6.2). */
const docId = z
  .string()
  .min(1)
  .max(128)
  .refine((s) => !s.includes('/') && !s.includes(ID_SEPARATOR));

/**
 * setLedgerAccess's input: the team, the member, and their level, Read or
 * Read and write, or null to take their access away.
 */
export const SetLedgerAccessInput = z.object({
  groupId: docId,
  uid: docId,
  level: z.enum(ledgerLevelValues).nullable(),
});
export type SetLedgerAccessInput = z.infer<typeof SetLedgerAccessInput>;

/** ledgerAccess/{groupId}_{uid}: a treasurer's record (ARCH §6.2). */
export const ledgerAccessId = (groupId: string, uid: string) => groupMemberId(groupId, uid);

/**
 * The ID of the ledger line for payment [paymentId] on charge [chargeId]
 * (#182): one per payment, so a payment is in the ledger at most once. The
 * rules check the app's line has this ID.
 */
export const LEDGER_DUES_PREFIX = 'due_';
export const duesLineId = (chargeId: string, paymentId: string) => `${LEDGER_DUES_PREFIX}${chargeId}_${paymentId}`;

/**
 * Makes [uid] a treasurer of [groupId] at [level], changes their level, or,
 * with null, takes it away (LEDGER-2). The team's owner only (super admins
 * too, for support), on a team that isn't archived. They must be on the
 * team, and not its owner, who always sees the ledger. Audited, with the
 * levels only.
 */
export async function setLedgerAccess(
  groupId: string,
  uid: string,
  level: LedgerLevel | null,
  actor: Actor,
): Promise<void> {
  await requireTeamOwner(groupId, actor.uid, actor.superAdmin);
  const role = await roleOf(groupId, uid);
  if (role === null) throw new HttpsError('not-found', 'not-a-member');
  if (role === 'owner') throw new HttpsError('invalid-argument', 'ledger-owner');
  const ref = db().collection(Collections.ledgerAccess).doc(ledgerAccessId(groupId, uid));
  const before = await ref.get();
  const was = (before.get('level') as LedgerLevel | undefined) ?? null;
  if (was === level) return;
  if (level === null) {
    await ref.delete();
  } else {
    await ref.set({
      groupId,
      uid,
      level,
      grantedBy: actor.uid,
      createdAt: before.exists ? before.get('createdAt') : FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  }
  await audit({
    actorId: actor.uid,
    action: 'setLedgerAccess',
    groupId,
    targetType: 'member',
    targetId: uid,
    before: { level: was },
    after: { level },
  });
}

/**
 * Takes [uid]'s ledger access on [groupId] away: they left, were removed,
 * or deleted their account (TEAM-8, AUTH-10), as their shared contact goes.
 */
export async function deleteLedgerAccess(groupId: string, uid: string): Promise<void> {
  await db().collection(Collections.ledgerAccess).doc(ledgerAccessId(groupId, uid)).delete();
}

/**
 * The ledger after ownership passes from [oldOwner] to [newOwner] (TEAM-7):
 * the new owner sees it by role, so any record of theirs goes; the old one,
 * when still on the team, stays a Read and write treasurer, so the books
 * they kept don't vanish from them, and the new owner can change that.
 */
export async function handOverLedger(groupId: string, oldOwner: string | null, newOwner: string): Promise<void> {
  const access = db().collection(Collections.ledgerAccess);
  const batch = db().batch().delete(access.doc(ledgerAccessId(groupId, newOwner)));
  if (oldOwner) {
    batch.set(access.doc(ledgerAccessId(groupId, oldOwner)), {
      groupId,
      uid: oldOwner,
      level: 'readWrite',
      grantedBy: oldOwner,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  }
  await batch.commit();
}

/**
 * Whether [uid] sees [groupId]'s ledger, as the rules' ledgerReader has it:
 * a super admin, the team's owner, or a treasurer. Media uses it to show
 * or hide receipts (STORE-5).
 */
export async function canReadLedger(groupId: string, uid: string, superAdmin: boolean): Promise<boolean> {
  if (superAdmin) return true;
  if ((await roleOf(groupId, uid)) === 'owner') return true;
  const access = await db().collection(Collections.ledgerAccess).doc(ledgerAccessId(groupId, uid)).get();
  return access.exists && ledgerLevelValues.includes(access.get('level') as LedgerLevel);
}

/** A ledger line, as much of it as the server reads. */
export interface LedgerEntryData {
  groupId?: string;
  direction?: string;
  amountCents?: number;
  removedAt?: unknown;
  receipts?: { path?: unknown }[];
}

/** The receipt paths on [entry], as stored. */
export function receiptPaths(entry: LedgerEntryData | undefined): string[] {
  return (entry?.receipts ?? []).flatMap((r) => (typeof r?.path === 'string' ? [r.path] : []));
}

/**
 * Whether a write from [before] to [after] can move the balance: a line
 * added, removed, or deleted, or its amount or direction changed. A new
 * title or note can't, so the summary isn't recomputed for it.
 */
export function movesBalance(before: LedgerEntryData | undefined, after: LedgerEntryData | undefined): boolean {
  if (!before || !after) return true;
  return (
    before.amountCents !== after.amountCents ||
    before.direction !== after.direction ||
    (before.removedAt == null) !== (after.removedAt == null)
  );
}

/** A team's ledger in numbers, as ledgerSummaries holds it. */
export interface LedgerTotals {
  inCents: number;
  outCents: number;
  balanceCents: number;
  entryCount: number;
}

/**
 * [groupId]'s balance from its lines that count (not removed), as it is
 * now, with two aggregate queries: so a line added a moment ago counts.
 */
export async function ledgerTotalsOf(groupId: string): Promise<LedgerTotals> {
  const counted = db()
    .collection(Collections.ledgerEntries)
    .where('groupId', '==', groupId)
    .where('removedAt', '==', null);
  const totalOf = async (direction: string) => {
    const snap = await counted
      .where('direction', '==', direction)
      .aggregate({ cents: AggregateField.sum('amountCents'), count: AggregateField.count() })
      .get();
    return { cents: Number(snap.data().cents ?? 0), count: Number(snap.data().count ?? 0) };
  };
  const [moneyIn, moneyOut] = await Promise.all([totalOf('moneyIn'), totalOf('moneyOut')]);
  return {
    inCents: moneyIn.cents,
    outCents: moneyOut.cents,
    balanceCents: moneyIn.cents - moneyOut.cents,
    entryCount: moneyIn.count + moneyOut.count,
  };
}

/**
 * Recomputes [groupId]'s balance and writes it to ledgerSummaries/{groupId}
 * (D12: recompute, never increment, so a late or repeated run is right).
 * A team gone or being deleted is left alone, so its summary isn't made
 * again once deleteGroupData has removed it.
 */
export async function recomputeLedgerSummary(groupId: string): Promise<LedgerTotals | null> {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  if (!group.exists || group.get('deletingAt') != null) return null;
  const totals = await ledgerTotalsOf(groupId);
  // Merged, so the unpaid dues total kept beside it stays.
  await db()
    .collection(Collections.ledgerSummaries)
    .doc(groupId)
    .set({ groupId, ...totals, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  return totals;
}

/**
 * What's still unpaid across every due of [groupId], in cents (DUES-5's
 * Unpaid), as it is now: each owed share's amount less what was paid on
 * it, with two aggregate sums over the owed shares. Paid and waived
 * shares have nothing left; a share's amount is already less what was
 * waived (#175), and one from before payments were recorded has no
 * paidCents, which a sum counts as nothing.
 */
export async function duesUnpaidOf(groupId: string): Promise<number> {
  const owed = db().collection(Collections.dueCharges).where('groupId', '==', groupId).where('status', '==', 'owed');
  const sumOf = async (field: string) =>
    Number((await owed.aggregate({ cents: AggregateField.sum(field) }).get()).data().cents ?? 0);
  const [amount, paid] = await Promise.all([sumOf('amountCents'), sumOf('paidCents')]);
  return Math.max(0, amount - paid);
}

/**
 * Recomputes [groupId]'s unpaid dues and keeps it in
 * ledgerSummaries/{groupId}.duesUnpaidCents (D12), where the owner and the
 * treasurers read it on the Ledger (LEDGER-1, the owner, 2026-12-10:
 * "the accounting role only give access to the ledger and the overall
 * unpaid amount"), without reading anyone's share. A team gone or being
 * deleted is left alone.
 */
export async function recomputeDuesUnpaid(groupId: string): Promise<number | null> {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  if (!group.exists || group.get('deletingAt') != null || group.get('kind') === 'direct') return null;
  const unpaid = await duesUnpaidOf(groupId);
  await db()
    .collection(Collections.ledgerSummaries)
    .doc(groupId)
    .set({ groupId, duesUnpaidCents: unpaid, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  return unpaid;
}

/** A share, as much of it as the unpaid total reads. */
export interface DueChargeData {
  groupId?: string;
  status?: unknown;
  amountCents?: unknown;
  paidCents?: unknown;
  payments?: PaymentRef[];
}

/**
 * Whether a write from [before] to [after] can change what's unpaid: a
 * share added or deleted, or its status, amount, or what was paid on it
 * changed. A renamed share can't.
 */
export function movesUnpaid(before: DueChargeData | undefined, after: DueChargeData | undefined): boolean {
  if (!before || !after) return true;
  return (
    before.status !== after.status ||
    before.amountCents !== after.amountCents ||
    before.paidCents !== after.paidCents
  );
}

/**
 * dueCharges written (onDueChargeWritten): a payment taken back takes its
 * line out of the ledger, and the unpaid dues total is recomputed when the
 * write could change it.
 */
export async function dueChargeWritten(
  chargeId: string,
  before: DueChargeData | undefined,
  after: DueChargeData | undefined,
): Promise<void> {
  if (before && after) await removeUndonePayments(chargeId, before, after);
  const groupId = after?.groupId ?? before?.groupId;
  if (groupId && movesUnpaid(before, after)) await recomputeDuesUnpaid(groupId);
}

/**
 * Deletes the receipts [before] listed that [after] doesn't: taken off in
 * an edit, or the line deleted with its team. A removed line keeps its
 * receipts, so it still reads as it was.
 */
export async function removeDroppedReceipts(
  before: LedgerEntryData | undefined,
  after: LedgerEntryData | undefined,
): Promise<number> {
  const kept = new Set(receiptPaths(after));
  const dropped = receiptPaths(before).filter((p) => !kept.has(p));
  for (const path of dropped) {
    await storage().bucket().file(path).delete({ ignoreNotFound: true });
  }
  return dropped.length;
}

/**
 * ledgerEntries written (onLedgerEntryWritten): the balance again when the
 * write could move it, and any receipt the line no longer lists deleted.
 */
export async function ledgerEntryWritten(
  before: LedgerEntryData | undefined,
  after: LedgerEntryData | undefined,
): Promise<void> {
  const groupId = after?.groupId ?? before?.groupId;
  if (!groupId) return;
  if (movesBalance(before, after)) await recomputeLedgerSummary(groupId);
  await removeDroppedReceipts(before, after);
}

/** A payment on a charge, as much of it as the ledger reads. */
interface PaymentRef {
  id?: unknown;
}

/**
 * Marks the dues lines of [ids] (each a ledger line's ID) removed by the
 * server, with [reason], when they're in the ledger and still count. Who
 * removed them is nobody: it followed from Dues.
 */
async function removeDuesLines(ids: string[], reason: 'paymentUndone' | 'dueDeleted'): Promise<number> {
  let removed = 0;
  for (const id of ids) {
    const ref = db().collection(Collections.ledgerEntries).doc(id);
    const changed = await db().runTransaction(async (tx) => {
      const line = await tx.get(ref);
      if (!line.exists || line.get('removedAt') != null) return false;
      tx.update(ref, {
        removedAt: FieldValue.serverTimestamp(),
        removedBy: null,
        removedReason: reason,
        updatedAt: FieldValue.serverTimestamp(),
      });
      return true;
    });
    if (changed) removed += 1;
  }
  return removed;
}

/**
 * dueCharges updated (onDueChargeWritten): a payment taken back in Dues
 * (DUES-2) takes its line out of the ledger, so the balance never counts
 * money that wasn't collected. Exits unless a payment left the list.
 */
export async function removeUndonePayments(
  chargeId: string,
  before: { payments?: PaymentRef[] } | undefined,
  after: { payments?: PaymentRef[] } | undefined,
): Promise<number> {
  const now = new Set((after?.payments ?? []).map((p) => String(p?.id ?? '')));
  const gone = (before?.payments ?? []).map((p) => String(p?.id ?? '')).filter((id) => id && !now.has(id));
  if (!gone.length) return 0;
  return removeDuesLines(
    gone.map((id) => duesLineId(chargeId, id)),
    'paymentUndone',
  );
}

/**
 * A due deleted (DUES-1, deleteDue): its payments' lines come out of the
 * ledger, as when a payment is taken back. The lines stay, removed, with
 * why, so the record still shows what was collected and when.
 */
export async function removeDeletedDue(groupId: string, dueId: string): Promise<number> {
  const lines = await db()
    .collection(Collections.ledgerEntries)
    .where('groupId', '==', groupId)
    .where('dueId', '==', dueId)
    .get();
  return removeDuesLines(
    lines.docs.filter((d) => d.get('removedAt') == null).map((d) => d.id),
    'dueDeleted',
  );
}

/** Takes a deleted account's treasurer records away, on every team (AUTH-10). */
export async function removeAccountFromLedger(uid: string): Promise<void> {
  const records = await db().collection(Collections.ledgerAccess).where('uid', '==', uid).get();
  const batch = db().batch();
  records.docs.forEach((d) => batch.delete(d.ref));
  if (records.size) await batch.commit();
}

/**
 * The receipt files under `groups/{groupId}/ledger/` that are orphans by
 * [cutoffMs]: uploaded before it, and listed by no line (the form closed
 * before saving, or the save failed). Pure, for the tests.
 */
export function orphanReceiptFiles(
  groupId: string,
  files: { name: string; timeCreated?: unknown }[],
  listed: Set<string>,
  cutoffMs: number,
): string[] {
  const prefix = `groups/${groupId}/ledger/`;
  return files
    .filter((f) => {
      if (!f.name.startsWith(prefix)) return false;
      const created = typeof f.timeCreated === 'string' ? Date.parse(f.timeCreated) : NaN;
      if (Number.isNaN(created) || created > cutoffMs) return false;
      return !listed.has(f.name);
    })
    .map((f) => f.name);
}

/** Whether [id] can name a Firestore document (an uploader picks the folder name). */
function isDocId(id: string): boolean {
  return id !== '' && id !== '.' && id !== '..' && !/^__.*__$/.test(id) && Buffer.byteLength(id) <= 1500;
}

/**
 * Deletes one team's orphan receipts (dailyCleanup): uploads older than a
 * day that no line lists. Returns how many went.
 */
export async function removeOrphanReceiptFiles(groupId: string, now = Date.now()): Promise<number> {
  const prefix = `groups/${groupId}/ledger/`;
  const [found] = await storage().bucket().getFiles({ prefix });
  if (!found.length) return 0;
  const ids = [...new Set(found.map((f) => f.name.slice(prefix.length).split('/')[0]).filter(isDocId))];
  const listed = new Set<string>();
  for (let i = 0; i < ids.length; i += 100) {
    const lines = await db().getAll(...ids.slice(i, i + 100).map((id) => db().collection(Collections.ledgerEntries).doc(id)));
    for (const line of lines) {
      if (line.exists && line.get('groupId') === groupId) {
        for (const path of receiptPaths(line.data() as LedgerEntryData)) listed.add(path);
      }
    }
  }
  const orphans = orphanReceiptFiles(
    groupId,
    found.map((f) => ({ name: f.name, timeCreated: f.metadata.timeCreated })),
    listed,
    now - DAY_MS,
  );
  for (const name of orphans) await storage().bucket().file(name).delete({ ignoreNotFound: true });
  if (orphans.length) logger.info('orphan_receipt_files_removed', { groupId, count: orphans.length });
  return orphans.length;
}

/**
 * Removes orphan receipts from every team, a page of teams at a time
 * (ARCH §6.4 dailyCleanup). One team's failure doesn't stop the rest.
 */
export async function removeAllOrphanReceiptFiles(now = Date.now()): Promise<number> {
  let removed = 0;
  let last: FirebaseFirestore.QueryDocumentSnapshot | undefined;
  for (;;) {
    let page = db().collection(Collections.groups).orderBy('__name__').select().limit(200);
    if (last) page = page.startAfter(last);
    const snap = await page.get();
    for (const team of snap.docs) {
      removed += await removeOrphanReceiptFiles(team.id, now).catch((e) => {
        logger.error('orphan_receipt_cleanup_failed', { groupId: team.id, error: String(e) });
        return 0;
      });
    }
    if (snap.size < 200) break;
    last = snap.docs[snap.docs.length - 1];
  }
  return removed;
}

/**
 * The line a new season starts with (TEAM-16, #182): the old team's
 * balance carried over as Starting balance, money in when it's above zero
 * and out when below, dated the day the season starts. Null for a zero
 * balance.
 */
export function startingBalanceLine(
  groupId: string,
  balanceCents: number,
  day: string,
  actorUid: string,
): Record<string, unknown> | null {
  if (!balanceCents) return null;
  const now = FieldValue.serverTimestamp();
  return {
    groupId,
    direction: balanceCents > 0 ? 'moneyIn' : 'moneyOut',
    amountCents: Math.min(Math.abs(balanceCents), 10_000_000),
    occurredOn: day,
    title: 'Starting balance',
    note: '',
    category: 'startingBalance',
    party: '',
    method: null,
    receipts: [],
    source: 'manual',
    removedAt: null,
    removedBy: null,
    createdBy: actorUid,
    createdAt: now,
    updatedBy: actorUid,
    updatedAt: now,
  };
}

/**
 * The treasurers who come along to a new season keep their level there
 * (TEAM-16, #182): [uids] are the people copied. Returns the records to
 * write, by ID.
 */
export async function seasonLedgerAccess(
  fromGroupId: string,
  toGroupId: string,
  uids: Set<string>,
  actorUid: string,
): Promise<Map<string, Record<string, unknown>>> {
  const records = await db().collection(Collections.ledgerAccess).where('groupId', '==', fromGroupId).get();
  const out = new Map<string, Record<string, unknown>>();
  for (const r of records.docs) {
    const uid = String(r.get('uid') ?? '');
    const level = r.get('level') as LedgerLevel;
    if (!uids.has(uid) || !ledgerLevelValues.includes(level)) continue;
    out.set(ledgerAccessId(toGroupId, uid), {
      groupId: toGroupId,
      uid,
      level,
      grantedBy: actorUid,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  }
  return out;
}
