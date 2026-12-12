// Storage triggers, the rename line, and the daily job for teams (ARCH §6.4, §6.11).
import { onObjectDeleted, onObjectFinalized } from 'firebase-functions/v2/storage';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { onDocumentUpdatedWithAuthContext } from 'firebase-functions/v2/firestore';
import { logger } from 'firebase-functions/v2';
import { applyPastReminderSetting, hidesPastReminders, postRenamedLine, renamedLine } from '../chat/service.js';
import { addStorageBytes, enforceUploadLimit, groupIdFromPath, updateStorageAlert } from './storage.js';
import { runDailyCleanup } from './cleanup.js';
import { pruneAvatars } from '../accounts/service.js';
import { RESTORE_MARK, restoreWrite } from '../backups/mark.js';
import { resendApiKey } from '../email/service.js';
import { finishTeamDeletions as finishDeletions, sweepOrphanTeamFiles } from './service.js';

/**
 * Every hour, finishes team deletions that stopped partway (TEAM-9), with
 * the longest time a function can run.
 */
export const finishTeamDeletions = onSchedule({ schedule: 'every 60 minutes', timeoutSeconds: 540 }, async () => {
  const finished = await finishDeletions();
  if (finished) logger.info('team_deletes_finished', { finished });
});

/** Every week, deletes files left behind by a team that's gone (TEAM-9, LEGAL-6). */
export const sweepTeamFiles = onSchedule(
  { schedule: 'every sunday 05:00', timeZone: 'America/Chicago', timeoutSeconds: 540 },
  async () => {
    await sweepOrphanTeamFiles();
  },
);

/**
 * A file landed under `groups/{g}/`: count it toward the team's limit, and
 * warn its admins if that crossed 90% or filled it (STORE-3, STORE-4). Any
 * upload (team files and profile photos) over the platform's upload limit
 * is deleted (ADMIN-7); a team file is counted first, so its delete
 * trigger's subtraction balances. A person keeps only their newest few
 * profile photos (SAFE-5).
 */
export const onGroupFileAdded = onObjectFinalized(async (event) => {
  // A file a restore put back (#162) is counted by the restore, which
  // recounts the team when it's done, and was within the limit once.
  if (event.data.metadata?.[RESTORE_MARK]) return;
  const size = Number(event.data.size ?? 0);
  const groupId = groupIdFromPath(event.data.name);
  if (groupId) await addStorageBytes(groupId, size);
  const removed = await enforceUploadLimit(event.data.name, size);
  if (groupId && !removed) await updateStorageAlert(groupId);
  // Profile photos count toward no team, so only the newest few stay (SAFE-5).
  if (!groupId && !removed) await pruneAvatars(event.data.name);
});

/**
 * A file under `groups/{g}/` was removed (or overwritten, which removes the
 * old version): stop counting it. Freeing space lowers the warning, so the
 * next rise notifies again.
 */
export const onGroupFileRemoved = onObjectDeleted(async (event) => {
  const groupId = groupIdFromPath(event.data.name);
  if (!groupId) return;
  await addStorageBytes(groupId, -Number(event.data.size ?? 0));
  await updateStorageAlert(groupId);
});

/**
 * Daily housekeeping (ARCH §6.4 scheduled jobs; runDailyCleanup): the
 * report reminder first, then devices, orphan files, and the storage
 * recount, with the longest time a function can run (#41). Expiring
 * invites joins it with its feature.
 */
export const dailyCleanup = onSchedule(
  { schedule: 'every day 04:00', timeZone: 'America/Chicago', secrets: [resendApiKey], timeoutSeconds: 540 },
  async () => {
    await runDailyCleanup();
  },
);

/**
 * groups updated → the "renamed" line in the team's chat (CHAT-10), and
 * the team's reminder cards when Hide past event reminders is turned on or
 * off (#190). Team admins rename a team, or turn the switch, by writing
 * its doc directly; the writer's team name names who did it. Exits early
 * when neither changed, which is every other update (the last-message
 * preview, storage totals).
 */
export const onGroupUpdated = onDocumentUpdatedWithAuthContext('groups/{groupId}', async (event) => {
  // A restore (#162) puts the name back as it was, saying nothing, and the
  // messages come back from the backup as they were.
  if (restoreWrite(event.data?.before.data(), event.data?.after.data())) return;
  const hideBefore = hidesPastReminders(event.data?.before.data());
  const hideAfter = hidesPastReminders(event.data?.after.data());
  if (hideBefore !== hideAfter) await applyPastReminderSetting(event.params.groupId, hideAfter);
  const before = event.data?.before.get('name');
  const after = event.data?.after.get('name');
  if (renamedLine(before, after, null) === null) return;
  // A Functions write (a super admin's change) has no member behind it.
  const actor = event.authType === 'service_account' || event.authType === 'system' ? null : (event.authId ?? null);
  await postRenamedLine(event.params.groupId, before, after, actor, event.id);
});
