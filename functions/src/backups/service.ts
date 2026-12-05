// The Super Admin Panel's Backups page (SPEC ADMIN-11, #162): the ops of
// the `backups` callable. Each checks its input; the actions (not the
// reads) are audited (ADMIN-8).
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { audit } from '../audit/service.js';
import { projectId } from '../shared/project.js';
import { parse } from '../shared/validate.js';
import {
  backUpTeam,
  type BackupSummary,
  lastRun,
  listBackedUpTeams,
  listEnvironments,
  listTeamBackups,
  parseBackupId,
  RETENTION_DAYS,
  runBackups,
} from './backup.js';
import { type Backups, loadBackups } from './config.js';
import { restoreTeam } from './restore.js';

/** A Firebase project ID, which names an environment in the bucket. */
const Env = z.string().regex(/^[a-z][a-z0-9-]{3,62}$/);
const GroupId = z.string().regex(/^[A-Za-z0-9-]{1,128}$/);

const EnvInput = z.object({ env: Env });
const TeamInput = z.object({ env: Env, groupId: GroupId });
const BackUpInput = z.object({ groupId: GroupId });
export const RestoreInput = z.object({
  env: Env,
  groupId: GroupId,
  backupId: z.string().refine((id) => parseBackupId(id) !== null, { message: 'bad backup' }),
  target: z.enum(['same', 'new']),
  newName: z.string().max(50).optional(),
  bringBackPeople: z.boolean().default(false),
  confirmName: z.string().max(200),
});

/** A backup's summary as the panel reads it: its time as ISO 8601, and no file list. */
function summaryRow(s: BackupSummary) {
  return { id: s.id, takenAt: new Date(s.takenAt).toISOString(), reason: s.reason, bytes: s.bytes, counts: s.counts, team: s.team };
}

/** The backups, or `failed-precondition` `backups-not-set-up`. */
async function requireBackups(): Promise<Backups> {
  const backups = await loadBackups();
  if (!backups) throw new HttpsError('failed-precondition', 'backups-not-set-up');
  return backups;
}

/**
 * Whether backups are set up, where they go (the provider, bucket, and
 * host; never a key), this environment, how long they're kept, and the
 * last nightly run.
 */
async function status() {
  const backups = await loadBackups();
  return {
    setUp: backups !== null,
    provider: backups?.provider ?? null,
    bucket: backups?.bucket ?? null,
    endpointHost: backups?.endpointHost ?? null,
    env: projectId(),
    retentionDays: RETENTION_DAYS,
    lastRun: await lastRun(),
  };
}

/** The environments with backups in the bucket, this one first. */
async function environments() {
  const here = projectId();
  const found = await listEnvironments(await requireBackups());
  return { env: here, environments: [here, ...found.filter((e) => e !== here)] };
}

/** The teams with backups in an environment, newest backup first. */
async function teams(data: unknown) {
  const { env } = parse(EnvInput, data);
  const rows = await listBackedUpTeams(await requireBackups(), env);
  return { rows: rows.map((r) => ({ ...r, lastBackupAt: new Date(r.lastBackupAt).toISOString() })) };
}

/** One team's backups, newest first, without their file lists. */
async function teamBackups(data: unknown) {
  const { env, groupId } = parse(TeamInput, data);
  const rows = await listTeamBackups(await requireBackups(), env, groupId);
  return { rows: rows.map(summaryRow) };
}

/** Backs up one team of this environment now ("Back up now"). */
async function backUpNow(actor: string, data: unknown) {
  const { groupId } = parse(BackUpInput, data);
  const summary = await backUpTeam(await requireBackups(), groupId, 'manual');
  await audit({ actorId: actor, action: 'backUpTeam', groupId, targetType: 'group', targetId: groupId, after: { backupId: summary.id } });
  return summaryRow(summary);
}

/** The nightly run, now, with 8 minutes to work. */
async function runNow(actor: string) {
  const backups = await requireBackups();
  const run = await runBackups(backups, { reason: 'manual', stopAtMs: Date.now() + 8 * 60_000 });
  await audit({ actorId: actor, action: 'runBackups', targetType: 'backups', targetId: projectId(), after: { ...run } });
  return run;
}

/**
 * Restores a team from a backup (restore.ts). Audited whether it worked
 * or not, with where it came from and where it went.
 */
async function restore(actor: string, data: unknown) {
  const input = parse(RestoreInput, data);
  const from = { env: input.env, groupId: input.groupId, backupId: input.backupId, target: input.target };
  try {
    const result = await restoreTeam(await requireBackups(), input);
    await audit({
      actorId: actor,
      action: 'restoreTeam',
      groupId: result.groupId,
      targetType: 'group',
      targetId: result.groupId,
      after: { ...from, safetyBackupId: result.safetyBackupId, removed: result.removed, filesRestored: result.filesRestored },
    });
    return result;
  } catch (e) {
    await audit({
      actorId: actor,
      action: 'restoreTeamRefused',
      groupId: input.groupId,
      targetType: 'group',
      targetId: input.groupId,
      after: { ...from, refused: e instanceof HttpsError ? e.message : 'error' },
    });
    throw e;
  }
}

/** The Backups page's ops, by the name the app sends (shared/ops.ts). */
export const BACKUP_OPS: Record<string, (actor: string, data: unknown) => Promise<unknown>> = {
  status: () => status(),
  environments: () => environments(),
  teams: (_, data) => teams(data),
  teamBackups: (_, data) => teamBackups(data),
  backUpNow,
  runNow: (actor) => runNow(actor),
  restore,
};
