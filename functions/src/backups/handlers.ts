// Entry points for team backups (ARCH §6.12, SPEC ADMIN-11, #162): the
// Super Admin Panel's `backups` callable and the nightly run.
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { onCall } from '../shared/callable.js';
import { requireSuperAdmin } from '../shared/guards.js';
import { runOp } from '../shared/ops.js';
import { runBackups } from './backup.js';
import { loadBackups } from './config.js';
import { BACKUP_OPS } from './service.js';

/**
 * The Backups page's one callable: `{ op, data }`, op one of BACKUP_OPS.
 * Super admins only. A restore holds a whole team in memory and copies
 * its files back, so it gets 1 GiB and 9 minutes.
 */
export const backups = onCall({ timeoutSeconds: 540, memory: '1GiB' }, async (request) => {
  const actor = requireSuperAdmin(request);
  return runOp('backups', BACKUP_OPS, request.data, (op, data) => op(actor, data));
});

/**
 * Every night at 2 AM Central, before the 4 AM cleanup: prunes backups
 * past 7 days, then backs up every team, stopping cleanly before its 9
 * minutes run out and going on from there the next night. Nothing until
 * the BACKUPS secret is set up.
 */
export const backupTeams = onSchedule(
  { schedule: 'every day 02:00', timeZone: 'America/Chicago', timeoutSeconds: 540, memory: '1GiB' },
  async () => {
    await runBackups(await loadBackups(), { stopAtMs: Date.now() + 8.5 * 60_000 });
  },
);
