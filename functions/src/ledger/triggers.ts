// Ledger triggers (ARCH §6.4 trigger map).
import { onDocumentUpdated, onDocumentWritten } from 'firebase-functions/v2/firestore';
import { ledgerEntryWritten, removeUndonePayments, type LedgerEntryData } from './service.js';

/**
 * ledgerEntries written → the team's balance in ledgerSummaries recomputed
 * when the write could move it, and receipts the line no longer lists
 * deleted (LEDGER-1, LEDGER-3).
 */
export const onLedgerEntryWritten = onDocumentWritten('ledgerEntries/{entryId}', async (event) => {
  await ledgerEntryWritten(
    event.data?.before.data() as LedgerEntryData | undefined,
    event.data?.after.data() as LedgerEntryData | undefined,
  );
});

/**
 * dueCharges updated → a payment taken back in Dues takes its line out of
 * the ledger (#182). Exits unless a payment left the charge's list.
 */
export const onDueChargeUpdated = onDocumentUpdated('dueCharges/{chargeId}', async (event) => {
  await removeUndonePayments(
    event.params.chargeId,
    event.data?.before.data() as { payments?: { id?: unknown }[] } | undefined,
    event.data?.after.data() as { payments?: { id?: unknown }[] } | undefined,
  );
});
