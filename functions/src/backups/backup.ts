// Team backups (ARCH §6.12, SPEC ADMIN-11, #162): each team, as it is, in
// one sealed file in S3-compatible storage (AWS S3, Wasabi, or Cloudflare
// R2), every night and whenever a super admin asks; kept 7 days, as the
// privacy policy promises (LEGAL-6). Restoring is restore.ts.
//
// The bucket holds each environment (Firebase project) under its own
// prefix, so one environment can restore another's teams:
//
//   <project>/teams/<groupId>/team.bpb                   the team's name, kind and sport, for the list
//   <project>/teams/<groupId>/snapshots/<id>.bpb         one backup: every document and the file list
//   <project>/teams/<groupId>/snapshots/<id>.idx         its summary: when, why, counts, and the files it needs
//   <project>/teams/<groupId>/files/<md5>                each file once, however many backups list it
//
// <id> is when and why: 20261205T080000123Z-nightly. Everything is sealed
// (crypto.ts); only the names above, which say nothing about anyone, are
// plain.
import { FieldPath, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { db, storage } from '../shared/admin.js';
import { Collections } from '../shared/constants.js';
import { projectId } from '../shared/project.js';
import type { Backups } from './config.js';
import { encodeValue } from './codec.js';
import { md5Hex, open, openJson, seal, sealJson } from './crypto.js';

const DAY_MS = 24 * 60 * 60_000;

/** What the panel says: a backup lasts a week. */
export const RETENTION_DAYS = 7;

/**
 * How long a backup is kept: six and a half days, so the nightly prune
 * that finds one older has it gone before it's 7 days old (LEGAL-6) while
 * the last seven nights' backups stay.
 */
export const KEEP_MS = 6.5 * DAY_MS;

/** A file younger than this is never pruned: a backup still being written may need it. */
const FRESH_FILE_MS = DAY_MS;

/**
 * The team-owned collections a backup holds, in the order a restore
 * writes them: memberships first (the rules and triggers look for them),
 * players before their links, events before their answers, polls before
 * their votes, and messages after what they point at.
 */
export const BACKUP_COLLECTIONS = [
  Collections.groupMembers,
  Collections.memberContacts,
  Collections.players,
  Collections.playerDetails,
  Collections.playerGuardians,
  Collections.guardianRequests,
  Collections.eventSeries,
  Collections.events,
  Collections.rsvps,
  // Notes on answers (#198), after the answers they go with.
  Collections.rsvpNotes,
  // The coaches' plans (#216), named by their event and holding its players' IDs.
  Collections.eventPlans,
  Collections.assignments,
  Collections.polls,
  Collections.pollVotes,
  Collections.pollPlayerVotes,
  Collections.dues,
  Collections.dueCharges,
  Collections.duesPayments,
  // Who runs the dues without being an admin (DUES-6).
  Collections.duesAdmins,
  // The ledger (#182) after dues, whose payments its dues lines copy.
  Collections.ledgerAccess,
  Collections.ledgerEntries,
  Collections.plays,
  Collections.groupDocuments,
  Collections.messages,
  Collections.invites,
  Collections.calendarLinks,
] as const;

/**
 * Team-owned collections a backup leaves out, and why. Deleting a team
 * deletes these too (TEAM_COLLECTIONS); a test checks every collection
 * there is in one list or the other.
 */
export const NOT_BACKED_UP: Record<string, string> = {
  // Each person's notification center, and it expires in 90 days anyway.
  [Collections.notifications]: 'per-person, expiring',
  // Reports are about content and people, decided by super admins; they stay as decided.
  [Collections.reports]: 'safety records',
  // Copies of plays offered to other teams, gone after 30 days.
  [Collections.playShares]: 'temporary',
  // The calendar feed's cache, built again from the events.
  [Collections.teamCalendars]: 'cache',
  // The ledger's balance (#182), recomputed from its lines as they're
  // restored, and the unpaid dues beside it, from the shares.
  [Collections.ledgerSummaries]: 'recomputed',
  // Who left while read-only (#218): about people who aren't on the team.
  // A restore leaves it as it is, but for the people it brings back.
  [Collections.leftReadOnly]: 'former members',
};

export type BackupReason = 'nightly' | 'manual' | 'before-restore';

/** A document in a backup: its ID and its data, encoded (codec.ts). */
export interface BackedUpDoc {
  id: string;
  data: Record<string, unknown>;
}

/** A file in a backup: where it was, what it held (by MD5), and how to put it back. */
export interface BackedUpFile {
  path: string;
  md5: string;
  size: number;
  contentType: string | null;
  cacheControl: string | null;
  /** Its custom metadata, Firebase's download token included. */
  metadata: Record<string, string>;
}

/** Someone a backup mentions, by account: enough to find them again in another environment. */
export interface BackedUpPerson {
  email: string | null;
  name: string;
}

/** What the team list shows. */
export interface TeamInfo {
  name: string;
  kind: string;
  sport: string | null;
}

/** One backup, whole. */
export interface Snapshot {
  format: 1;
  project: string;
  groupId: string;
  takenAt: number;
  reason: BackupReason;
  team: TeamInfo;
  /** The groups document. */
  group: Record<string, unknown>;
  docs: Record<string, BackedUpDoc[]>;
  people: Record<string, BackedUpPerson>;
  files: BackedUpFile[];
}

/** A backup's summary (its .idx), which lists and pruning read instead of the whole backup. */
export interface BackupSummary {
  id: string;
  takenAt: number;
  reason: BackupReason;
  /** The sealed backup's size, files not counted. */
  bytes: number;
  counts: Record<string, number>;
  team: TeamInfo;
  /** The MD5s of the files it lists. */
  files: string[];
}

// ---- Names in the bucket ---------------------------------------------------

export const teamPrefix = (env: string, groupId: string) => `${env}/teams/${groupId}/`;
export const catalogKey = (env: string, groupId: string) => `${teamPrefix(env, groupId)}team.bpb`;
export const snapshotKey = (env: string, groupId: string, id: string) => `${teamPrefix(env, groupId)}snapshots/${id}.bpb`;
export const summaryKey = (env: string, groupId: string, id: string) => `${teamPrefix(env, groupId)}snapshots/${id}.idx`;
export const fileKey = (env: string, groupId: string, md5: string) => `${teamPrefix(env, groupId)}files/${md5}`;

const ID_PATTERN = /^(\d{8}T\d{9}Z)-(nightly|manual|before-restore)$/;

/** 20261205T080000123Z-nightly */
export function backupIdOf(at: number, reason: BackupReason): string {
  return `${new Date(at).toISOString().replace(/[-:.]/g, '')}-${reason}`;
}

/** When and why [id] was taken, or null when it isn't a backup's ID. */
export function parseBackupId(id: string): { takenAt: number; reason: BackupReason } | null {
  const m = ID_PATTERN.exec(id);
  if (!m) return null;
  const s = m[1];
  const iso = `${s.slice(0, 4)}-${s.slice(4, 6)}-${s.slice(6, 8)}T${s.slice(9, 11)}:${s.slice(11, 13)}:${s.slice(13, 15)}.${s.slice(15, 18)}Z`;
  const takenAt = Date.parse(iso);
  return Number.isNaN(takenAt) ? null : { takenAt, reason: m[2] as BackupReason };
}

/** Runs [fn] on [items], [limit] at a time, keeping their order. */
export async function mapLimit<T, R>(items: T[], limit: number, fn: (item: T) => Promise<R>): Promise<R[]> {
  const out: R[] = new Array(items.length);
  let next = 0;
  const worker = async () => {
    while (next < items.length) {
      const i = next++;
      out[i] = await fn(items[i]);
    }
  };
  await Promise.all(Array.from({ length: Math.min(limit, items.length) }, worker));
  return out;
}

// ---- Taking a backup -------------------------------------------------------

/** Every document of [collection] that carries [groupId], a page at a time. */
async function readTeamDocs(collection: string, groupId: string): Promise<BackedUpDoc[]> {
  const out: BackedUpDoc[] = [];
  let last: FirebaseFirestore.QueryDocumentSnapshot | undefined;
  for (;;) {
    let page = db().collection(collection).where('groupId', '==', groupId).orderBy(FieldPath.documentId()).limit(1000);
    if (last) page = page.startAfter(last);
    const snap = await page.get();
    for (const d of snap.docs) out.push({ id: d.id, data: encodeValue(d.data()) as Record<string, unknown> });
    if (snap.size < 1000) return out;
    last = snap.docs[snap.docs.length - 1];
  }
}

/** A value that can be an account's uid: not empty, not "system", not an imported author ("groupme:123"). */
export function looksLikeUid(value: unknown): value is string {
  return typeof value === 'string' && /^[A-Za-z0-9-]{1,128}$/.test(value) && value !== 'system';
}

/**
 * The accounts [docs] name as people: members, the people sharing
 * contacts, player links and claims, calendar links, the authors of
 * messages (not imported ones or system lines), and who uploaded
 * documents. Player IDs in answers and dues are never counted: they
 * aren't accounts.
 */
export function accountsIn(docs: Record<string, BackedUpDoc[]>): Set<string> {
  const uids = new Set<string>();
  const add = (v: unknown) => {
    if (looksLikeUid(v)) uids.add(v);
  };
  for (const c of [Collections.groupMembers, Collections.memberContacts, Collections.playerGuardians, Collections.guardianRequests, Collections.calendarLinks]) {
    for (const d of docs[c] ?? []) add(d.data.uid);
  }
  for (const d of docs[Collections.messages] ?? []) if (!d.data.imported) add(d.data.authorId);
  for (const d of docs[Collections.groupDocuments] ?? []) add(d.data.uploadedBy);
  return uids;
}

/** The team's files in Storage, under groups/<groupId>/. */
async function listTeamFiles(groupId: string): Promise<BackedUpFile[]> {
  const [files] = await storage().bucket().getFiles({ prefix: `groups/${groupId}/` });
  return files.map((f) => ({
    path: f.name,
    md5: f.metadata.md5Hash ? Buffer.from(String(f.metadata.md5Hash), 'base64').toString('hex') : '',
    size: Number(f.metadata.size ?? 0),
    contentType: (f.metadata.contentType as string | undefined) ?? null,
    cacheControl: (f.metadata.cacheControl as string | undefined) ?? null,
    metadata: Object.fromEntries(
      Object.entries((f.metadata.metadata as Record<string, unknown> | undefined) ?? {})
        .filter(([, v]) => v !== null && v !== undefined)
        .map(([k, v]) => [k, String(v)]),
    ),
  }));
}

/**
 * [groupId] as it is now: the team, every document that carries its
 * groupId in [BACKUP_COLLECTIONS], the name and email of each account
 * they mention (so another environment can find them), and its files'
 * list. A direct conversation is private to its two people, and a team
 * being deleted is half gone: neither is backed up.
 */
export async function takeSnapshot(groupId: string, reason: BackupReason, now = Date.now()): Promise<Snapshot> {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  if (!group.exists) throw new HttpsError('not-found', 'No such team.');
  if (group.get('kind') === 'direct') throw new HttpsError('failed-precondition', 'not-a-team');
  if (group.get('deletingAt') != null) throw new HttpsError('failed-precondition', 'team-being-deleted');
  const docs: Record<string, BackedUpDoc[]> = {};
  for (const collection of BACKUP_COLLECTIONS) docs[collection] = await readTeamDocs(collection, groupId);
  const uids = [...accountsIn(docs)];
  const people: Record<string, BackedUpPerson> = {};
  for (let i = 0; i < uids.length; i += 100) {
    const profiles = await db().getAll(...uids.slice(i, i + 100).map((u) => db().collection(Collections.users).doc(u)));
    for (const p of profiles) {
      if (!p.exists) continue;
      people[p.id] = {
        email: (p.get('email') as string | undefined) ?? null,
        name: (p.get('displayName') as string | undefined) ?? '',
      };
    }
  }
  return {
    format: 1,
    project: projectId(),
    groupId,
    takenAt: now,
    reason,
    team: {
      name: (group.get('name') as string | undefined) ?? '',
      kind: (group.get('kind') as string | undefined) ?? 'team',
      sport: (group.get('sport') as string | undefined) ?? null,
    },
    group: encodeValue(group.data()) as Record<string, unknown>,
    docs,
    people,
    files: await listTeamFiles(groupId),
  };
}

/** How much of each kind a backup holds, for the panel. */
export function countsOf(s: Snapshot): Record<string, number> {
  const n = (c: string) => s.docs[c]?.length ?? 0;
  return {
    people: n(Collections.groupMembers),
    players: n(Collections.players),
    messages: n(Collections.messages),
    events: n(Collections.events),
    polls: n(Collections.polls),
    plays: n(Collections.plays),
    documents: n(Collections.groupDocuments),
    dues: n(Collections.dues),
    files: s.files.length,
  };
}

/**
 * Copies [files] the bucket doesn't have yet, each once (by MD5), sealed.
 * A file whose MD5 Storage didn't keep, or that changed since it was
 * listed, is named for what was downloaded.
 */
async function copyFiles(backups: Backups, env: string, groupId: string, files: BackedUpFile[]): Promise<void> {
  const listed = await backups.store.list(`${teamPrefix(env, groupId)}files/`);
  const have = new Set(listed.objects.map((o) => o.key.split('/').pop()!));
  const missing = files.filter((f) => !f.md5 || !have.has(f.md5));
  await mapLimit(missing, 4, async (f) => {
    const [content] = await storage().bucket().file(f.path).download();
    f.md5 = md5Hex(content);
    f.size = content.length;
    if (have.has(f.md5)) return;
    // Sealed without gzip: photos are compressed already.
    await backups.store.put(fileKey(env, groupId, f.md5), seal(content, backups.key));
    have.add(f.md5);
  });
}

/**
 * Backs up [groupId] now: its new files, then the backup, its summary, and
 * the team's entry in the list. Returns the summary.
 */
export async function backUpTeam(backups: Backups, groupId: string, reason: BackupReason, now = Date.now()): Promise<BackupSummary> {
  const env = projectId();
  const snapshot = await takeSnapshot(groupId, reason, now);
  await copyFiles(backups, env, groupId, snapshot.files);
  const id = backupIdOf(now, reason);
  const sealed = sealJson(snapshot, backups.key);
  await backups.store.put(snapshotKey(env, groupId, id), sealed);
  const summary: BackupSummary = {
    id,
    takenAt: now,
    reason,
    bytes: sealed.length,
    counts: countsOf(snapshot),
    team: snapshot.team,
    files: [...new Set(snapshot.files.map((f) => f.md5))],
  };
  await backups.store.put(summaryKey(env, groupId, id), sealJson(summary, backups.key));
  await backups.store.put(catalogKey(env, groupId), sealJson({ groupId, ...snapshot.team, lastBackupAt: now }, backups.key));
  return summary;
}

/** A backup, whole, or `not-found`. */
export async function loadSnapshot(backups: Backups, env: string, groupId: string, id: string): Promise<Snapshot> {
  const sealed = await backups.store.get(snapshotKey(env, groupId, id));
  if (!sealed) throw new HttpsError('not-found', 'No such backup.');
  const snapshot = openJson<Snapshot>(sealed, backups.key);
  if (snapshot.format !== 1 || snapshot.groupId !== groupId) throw new HttpsError('failed-precondition', 'bad-backup');
  return snapshot;
}

/** A backed-up file's bytes, or null when the bucket doesn't have it. */
export async function loadFile(backups: Backups, env: string, groupId: string, md5: string): Promise<Buffer | null> {
  const sealed = await backups.store.get(fileKey(env, groupId, md5));
  return sealed ? open(sealed, backups.key) : null;
}

// ---- Lists for the panel ---------------------------------------------------

/** The environments with backups in the bucket: their project IDs. */
export async function listEnvironments(backups: Backups): Promise<string[]> {
  const { prefixes } = await backups.store.list('', '/');
  return prefixes.map((p) => p.replace(/\/$/, '')).filter((p) => p).sort();
}

/** A team with backups, as the panel lists it. */
export interface BackedUpTeam extends TeamInfo {
  groupId: string;
  lastBackupAt: number;
  /** In this environment: whether the team is still there. Null for another environment's. */
  live: boolean | null;
}

/** Every team with backups in [env], newest backup first. */
export async function listBackedUpTeams(backups: Backups, env: string): Promise<BackedUpTeam[]> {
  const { prefixes } = await backups.store.list(`${env}/teams/`, '/');
  const ids = prefixes.map((p) => p.split('/').filter((s) => s).pop()!).filter((id) => id);
  const rows = await mapLimit(ids, 8, async (groupId) => {
    const sealed = await backups.store.get(catalogKey(env, groupId));
    if (!sealed) return null;
    const entry = openJson<TeamInfo & { lastBackupAt: number }>(sealed, backups.key);
    return { groupId, name: entry.name, kind: entry.kind, sport: entry.sport ?? null, lastBackupAt: entry.lastBackupAt, live: null } as BackedUpTeam;
  });
  const teams = rows.filter((r): r is BackedUpTeam => r !== null);
  if (env === projectId()) {
    for (let i = 0; i < teams.length; i += 100) {
      const part = teams.slice(i, i + 100);
      const live = await db().getAll(...part.map((t) => db().collection(Collections.groups).doc(t.groupId)));
      live.forEach((g, j) => (part[j].live = g.exists));
    }
  }
  return teams.sort((a, b) => b.lastBackupAt - a.lastBackupAt || a.name.localeCompare(b.name));
}

/** [groupId]'s backups in [env], newest first. */
export async function listTeamBackups(backups: Backups, env: string, groupId: string): Promise<BackupSummary[]> {
  const { objects } = await backups.store.list(`${teamPrefix(env, groupId)}snapshots/`);
  const ids = objects
    .map((o) => o.key.split('/').pop()!)
    .filter((name) => name.endsWith('.idx'))
    .map((name) => name.slice(0, -'.idx'.length))
    .filter((id) => parseBackupId(id));
  const summaries = await mapLimit(ids, 8, async (id) => {
    const sealed = await backups.store.get(summaryKey(env, groupId, id));
    return sealed ? openJson<BackupSummary>(sealed, backups.key) : null;
  });
  return summaries.filter((s): s is BackupSummary => s !== null).sort((a, b) => b.takenAt - a.takenAt);
}

// ---- Pruning ---------------------------------------------------------------

/**
 * Deletes [groupId]'s backups older than [KEEP_MS], then the files no
 * backup left lists (but none younger than a day, which a backup being
 * written may be about to list), and the team's list entry once it has
 * no backups. A deleted team's backups go the same way, so a week after
 * a team is deleted nothing of it is left (LEGAL-6). Returns how many
 * objects it deleted.
 */
export async function pruneTeam(backups: Backups, env: string, groupId: string, now = Date.now()): Promise<number> {
  const { objects } = await backups.store.list(teamPrefix(env, groupId));
  let deleted = 0;
  const kept: string[] = [];
  for (const o of objects) {
    const m = /\/snapshots\/(.+)\.(bpb|idx)$/.exec(o.key);
    if (!m) continue;
    const parsed = parseBackupId(m[1]);
    if (parsed && now - parsed.takenAt > KEEP_MS) {
      await backups.store.delete(o.key);
      deleted++;
    } else if (m[2] === 'idx') {
      kept.push(m[1]);
    }
  }
  const needed = new Set<string>();
  for (const id of kept) {
    const sealed = await backups.store.get(summaryKey(env, groupId, id));
    if (sealed) for (const md5 of openJson<BackupSummary>(sealed, backups.key).files) needed.add(md5);
  }
  for (const o of objects) {
    const m = /\/files\/([0-9a-f]+)$/.exec(o.key);
    if (!m || needed.has(m[1])) continue;
    const modified = Date.parse(o.lastModified);
    if (!Number.isNaN(modified) && now - modified < FRESH_FILE_MS) continue;
    await backups.store.delete(o.key);
    deleted++;
  }
  if (!kept.length && objects.some((o) => o.key === catalogKey(env, groupId))) {
    await backups.store.delete(catalogKey(env, groupId));
    deleted++;
  }
  return deleted;
}

// ---- The nightly run -------------------------------------------------------

/** Where the nightly run is kept: ops/backups. */
const runMarker = () => db().collection(Collections.ops).doc('backups');

/** What one run did. */
export interface BackupRun {
  setUp: boolean;
  teams: number;
  failed: number;
  pruned: number;
  cutShort: boolean;
}

/**
 * The nightly backups (backupTeams): first prunes every team's backups in
 * this environment, deleted teams' too, since keeping the 7-day promise
 * matters more than tonight's copies; then backs up every team and group
 * (not direct conversations), one at a time, stopping cleanly at
 * [stopAtMs] and going on from there the next night. One team failing
 * doesn't stop the rest. Records the run in ops/backups for the panel.
 */
export async function runBackups(
  backups: Backups | null,
  options: { reason?: BackupReason; stopAtMs?: number; now?: () => number } = {},
): Promise<BackupRun> {
  const now = options.now ?? Date.now;
  const out: BackupRun = { setUp: backups !== null, teams: 0, failed: 0, pruned: 0, cutShort: false };
  if (!backups) {
    logger.info('backups_not_set_up');
    return out;
  }
  const env = projectId();
  const startedAt = now();
  const { prefixes } = await backups.store.list(`${env}/teams/`, '/');
  for (const prefix of prefixes) {
    const groupId = prefix.split('/').filter((s) => s).pop()!;
    try {
      out.pruned += await pruneTeam(backups, env, groupId, now());
    } catch (e) {
      logger.error('backup_prune_failed', { groupId, error: String(e) });
    }
  }
  // Every team and group by ID, starting after where a run cut short last
  // stopped and going round to the beginning.
  const resumeAfter = ((await runMarker().get()).get('after') as string | null | undefined) ?? null;
  const all = await db().collection(Collections.groups).select('kind', 'deletingAt').get();
  const teams = all.docs
    .filter((g) => g.get('kind') !== 'direct' && g.get('deletingAt') == null)
    .map((g) => g.id)
    .sort();
  const start = resumeAfter ? teams.findIndex((id) => id > resumeAfter) : 0;
  const order = start > 0 ? [...teams.slice(start), ...teams.slice(0, start)] : teams;
  let stoppedAfter: string | null = null;
  for (const groupId of order) {
    if (options.stopAtMs !== undefined && now() >= options.stopAtMs) {
      out.cutShort = true;
      break;
    }
    try {
      await backUpTeam(backups, groupId, options.reason ?? 'nightly', now());
      out.teams++;
    } catch (e) {
      out.failed++;
      logger.error('team_backup_failed', { groupId, error: String(e) });
    }
    stoppedAfter = groupId;
  }
  await runMarker().set({
    after: out.cutShort ? stoppedAfter : null,
    startedAt: Timestamp.fromMillis(startedAt),
    finishedAt: Timestamp.fromMillis(now()),
    teams: out.teams,
    failed: out.failed,
    pruned: out.pruned,
    cutShort: out.cutShort,
  });
  if (out.cutShort) logger.warn('backups_cut_short', { teams: out.teams });
  logger.info('backups_run', { ...out });
  return out;
}

/** The last run, for the panel: when it finished, and what it did. */
export async function lastRun(): Promise<Record<string, unknown> | null> {
  const doc = await runMarker().get();
  if (!doc.exists) return null;
  const at = (v: unknown) => (v instanceof Timestamp ? v.toDate().toISOString() : null);
  return {
    startedAt: at(doc.get('startedAt')),
    finishedAt: at(doc.get('finishedAt')),
    teams: doc.get('teams') ?? 0,
    failed: doc.get('failed') ?? 0,
    pruned: doc.get('pruned') ?? 0,
    cutShort: doc.get('cutShort') === true,
  };
}
