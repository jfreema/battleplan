// Ledger receipts in Media (STORE-5, #182): which line each file belongs
// to, and taking one off its line when an admin who sees the ledger
// deletes it to free space.
import { FieldValue } from 'firebase-admin/firestore';
import { db } from '../shared/admin.js';
import { Collections } from '../shared/constants.js';
import { receiptPaths, type LedgerEntryData } from './service.js';

/** A ledger line as Media shows it: its title and the receipts it lists. */
export interface ReceiptLine {
  title: string;
  paths: string[];
}

/** The lines of [groupId] among [ids], by ID, one getAll per 100. */
export async function ledgerLinesOfFiles(groupId: string, ids: string[]): Promise<Map<string, ReceiptLine>> {
  const unique = [...new Set(ids)];
  const out = new Map<string, ReceiptLine>();
  for (let i = 0; i < unique.length; i += 100) {
    const lines = await db().getAll(
      ...unique.slice(i, i + 100).map((id) => db().collection(Collections.ledgerEntries).doc(id)),
    );
    for (const line of lines) {
      if (!line.exists || line.get('groupId') !== groupId) continue;
      out.set(line.id, {
        title: String(line.get('title') ?? ''),
        paths: receiptPaths(line.data() as LedgerEntryData),
      });
    }
  }
  return out;
}

/**
 * Takes the receipt at [path] off line [entryId] (in a transaction, so an
 * edit at the same moment isn't lost), as edited by [actorUid]. Returns
 * whether the line listed it.
 */
export async function removeReceipt(groupId: string, entryId: string, path: string, actorUid: string): Promise<boolean> {
  const ref = db().collection(Collections.ledgerEntries).doc(entryId);
  return db().runTransaction(async (tx) => {
    const line = await tx.get(ref);
    if (!line.exists || line.get('groupId') !== groupId) return false;
    const receipts = (line.get('receipts') as { path?: unknown }[] | undefined) ?? [];
    const kept = receipts.filter((r) => r?.path !== path);
    if (kept.length === receipts.length) return false;
    tx.update(ref, { receipts: kept, updatedBy: actorUid, updatedAt: FieldValue.serverTimestamp() });
    return true;
  });
}
