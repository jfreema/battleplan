// Ledger triggers (ARCH §6.4 trigger map).
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { dueChargeWritten, ledgerEntryWritten, type DueChargeData, type LedgerEntryData } from './service.js';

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
 * dueCharges written → a payment taken back in Dues takes its line out of
 * the ledger (#182), and the unpaid dues total the Ledger shows is
 * recomputed when the share's status, amount, or payments changed.
 */
export const onDueChargeWritten = onDocumentWritten('dueCharges/{chargeId}', async (event) => {
  await dueChargeWritten(
    event.params.chargeId,
    event.data?.before.data() as DueChargeData | undefined,
    event.data?.after.data() as DueChargeData | undefined,
  );
});
