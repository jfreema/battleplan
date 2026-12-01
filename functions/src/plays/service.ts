// Plays shared with another team (SPEC BOARD-6, #141; ARCH §6.14). The app
// writes and reads `playShares` under the rules; the server only clears
// them away.
import { Timestamp } from 'firebase-admin/firestore';
import { db } from '../shared/admin.js';
import { forEachPage } from '../shared/batch.js';
import { Collections, Limits } from '../shared/constants.js';

const DAY_MS = 86_400_000;

/**
 * Deletes shared plays past their Limits.playShareDays (dailyCleanup). The
 * rules stop opening one the moment it's that old; this takes it away.
 */
export async function prunePlayShares(now = new Date()): Promise<number> {
  const cutoff = Timestamp.fromMillis(now.getTime() - Limits.playShareDays * DAY_MS);
  return forEachPage(db().collection(Collections.playShares).where('createdAt', '<', cutoff), (b, d) =>
    b.delete(d.ref),
  );
}
