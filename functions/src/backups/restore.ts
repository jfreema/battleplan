// Restoring a team from a backup (ARCH §6.12, SPEC ADMIN-11, #162): into
// the same team, in place, so nobody has to join again, or into a new
// team beside it, from this environment's backups or another's.
//
// In place, the team becomes what the backup holds: what was made since
// is removed and what was deleted since comes back, with three exceptions
// that keep people where they are. People who joined since stay, with
// their contacts and any player links whose player is still there. People
// who left since stay out unless the super admin asks for them back, and
// accounts deleted since never come back: their memberships stay out and
// their messages and files say "Deleted user", as deleting an account
// does (AUTH-10). A live team's invite links and calendar links are left
// as they are, since one revoked since was revoked for a reason. Before
// anything changes, the team as it is now is backed up ("before-restore"),
// so a restore can be undone.
//
// A new team gets new IDs for the team and everything in it, and its own
// copy of each file; it has no invite or calendar links until its admins
// make them. From another environment, people are found by email; a
// member with no account there gets an added account (AUTH-6), with no
// email sent, which they sign in to with that address.
//
// The writes carry a `restoring` mark, which the triggers read to stay
// quiet (no pushes for old messages, no "new event" for old events, no
// "renamed" line), and which is taken off again at the end.
import { randomUUID } from 'node:crypto';
import { FieldValue, Timestamp, type DocumentReference } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { findOrProvisionUser } from '../accounts/service.js';
import { readKillSwitches } from '../admin/kill_switches.js';
import { anonymizeAuthor } from '../chat/service.js';
import { anonymizeUploader } from '../documents/service.js';
import { removeAccountFromDues } from '../dues/service.js';
import { LEDGER_DUES_PREFIX } from '../ledger/service.js';
import { refreshPlayerCount, refreshPlayerSummary } from '../players/service.js';
import { clearAssignmentsOf } from '../schedule/assignments.js';
import { removeUpcomingRsvps } from '../schedule/service.js';
import { auth, db, storage } from '../shared/admin.js';
import { Collections } from '../shared/constants.js';
import { projectId } from '../shared/project.js';
import { leftReadOnlyRef } from '../teams/read_only.js';
import { recomputeStorageBytes } from '../teams/storage.js';
import { refreshMemberCount, syncHiddenMarks } from '../teams/service.js';
import {
  accountsIn,
  BACKUP_COLLECTIONS,
  backUpTeam,
  type BackedUpDoc,
  countsOf,
  loadFile,
  loadSnapshot,
  mapLimit,
  type Snapshot,
} from './backup.js';
import type { Backups } from './config.js';
import { decodeValue, mapStrings } from './codec.js';
import { RESTORE_MARK } from './mark.js';


/** Collections whose new documents tell people something; their writes carry the mark. */
const MARKED: ReadonlySet<string> = new Set([Collections.messages, Collections.events, Collections.groupDocuments]);

/** Collections whose documents have IDs of their own, which a new team's copy replaces. */
const OWN_IDS: readonly string[] = [
  Collections.players,
  Collections.eventSeries,
  Collections.events,
  Collections.assignments,
  Collections.polls,
  Collections.dues,
  Collections.plays,
  Collections.groupDocuments,
  Collections.messages,
  // Lines typed in on the Ledger; a dues line's ID is made of its charge's
  // and payment's (LEDGER_DUES_PREFIX), which remapping follows (#182).
  Collections.ledgerEntries,
];

/** Collections that say someone belongs: a membership and what goes with it. */
const BELONGING: ReadonlySet<string> = new Set([
  Collections.groupMembers,
  Collections.memberContacts,
  Collections.playerGuardians,
  Collections.guardianRequests,
  Collections.calendarLinks,
  // Who sees the ledger (#182).
  Collections.ledgerAccess,
  // Who runs the dues without being an admin (DUES-6).
  Collections.duesAdmins,
]);

export interface RestoreInput {
  /** The environment (project ID) the backup is from. */
  env: string;
  groupId: string;
  backupId: string;
  /** 'same': the team itself, in place; 'new': a new team beside it. */
  target: 'same' | 'new';
  /** A new team's name. */
  newName?: string;
  /** In place: bring back people who left since the backup. */
  bringBackPeople?: boolean;
  /** The backed-up team's name, typed to confirm. */
  confirmName: string;
}

export interface RestoreResult {
  groupId: string;
  /** The team wasn't here: deleted, from another environment, or a new copy. */
  created: boolean;
  /** The backup of the team as it was just before, when it was here. */
  safetyBackupId: string | null;
  counts: Record<string, number>;
  /** Documents made since the backup, removed. */
  removed: number;
  filesRestored: number;
  /** Files the backup listed that the bucket no longer had. */
  filesMissing: number;
  /** People who joined since, kept. */
  peopleKept: number;
  /** People who left since, kept out. */
  peopleLeftOut: number;
  /** Accounts deleted since, kept out. */
  peopleGone: number;
  /** Members with no account in this environment, who got an added one. */
  peopleAdded: number;
}

/**
 * A function that swaps each ID in [ids] for its new one, wherever a
 * string is that ID or holds it between separators: a composite ID
 * ("<eventId>_<uid>"), a Storage path ("groups/<groupId>/messages/<id>/a.jpg"),
 * a map key. Text with a space in it is someone's words, never an ID, and
 * is left as it was. IDs are random, 20 or more letters and digits, so
 * nothing else matches one.
 */
export function remapper(ids: ReadonlyMap<string, string>): (s: string) => string {
  if (!ids.size) return (s) => s;
  return (s) => {
    const whole = ids.get(s);
    if (whole !== undefined) return whole;
    if (/\s/.test(s)) return s;
    return s.replace(/[A-Za-z0-9-]+/g, (token) => ids.get(token) ?? token);
  };
}

/** Profile photo paths ("users/<uid>/…") point into another environment's bucket: none here. */
function dropProfilePhotos(value: unknown): unknown {
  if (value === null || typeof value !== 'object') return value;
  if (Array.isArray(value)) return value.map(dropProfilePhotos);
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
    out[k] = (k === 'photoPath' || k.endsWith('PhotoPath')) && typeof v === 'string' && v.startsWith('users/') ? null : dropProfilePhotos(v);
  }
  return out;
}

/** Who the backup's accounts are here. */
export interface People {
  /** Old uid → uid here, for another environment's backup. */
  ids: Map<string, string>;
  /** Old uids with no account here any more (deleted), kept out. */
  gone: Set<string>;
  /** Uids here that were made for this restore. */
  added: Set<string>;
}

/**
 * The backup's accounts, here. In the same environment each is itself,
 * unless the account was deleted since. From another, each is found by
 * the email the backup kept; a member with none gets an added account
 * (no email is sent); someone else with none, such as an author who left
 * the team, keeps their old ID, so their messages read as before.
 */
export async function resolvePeople(snapshot: Snapshot, sameEnv: boolean): Promise<People> {
  const out: People = { ids: new Map(), gone: new Set(), added: new Set() };
  const uids = [...accountsIn(snapshot.docs)];
  if (sameEnv) {
    for (let i = 0; i < uids.length; i += 100) {
      const part = uids.slice(i, i + 100);
      const profiles = await db().getAll(...part.map((u) => db().collection(Collections.users).doc(u)));
      profiles.forEach((p, j) => {
        if (!p.exists) out.gone.add(part[j]);
      });
    }
    return out;
  }
  const members = new Set((snapshot.docs[Collections.groupMembers] ?? []).map((d) => String(d.data.uid)));
  for (const uid of uids) {
    const person = snapshot.people[uid];
    if (!person?.email) {
      out.gone.add(uid);
      continue;
    }
    try {
      out.ids.set(uid, (await auth().getUserByEmail(person.email)).uid);
    } catch (e) {
      if ((e as { code?: string }).code !== 'auth/user-not-found') throw e;
      if (!members.has(uid)) continue;
      const made = await findOrProvisionUser(person.email, person.name || null);
      out.ids.set(uid, made.uid);
      out.added.add(made.uid);
    }
  }
  return out;
}

/** What a restore will write, by collection and ID, decoded. */
type Plan = Map<string, Map<string, Record<string, unknown>>>;

/** A lock in ops/, so two restores of one team never run at once. */
async function withLock<T>(groupId: string, fn: () => Promise<T>): Promise<T> {
  const ref = db().collection(Collections.ops).doc(`restore_${groupId}`);
  try {
    await ref.create({ at: Timestamp.now() });
  } catch {
    // A restore stopped by a timeout leaves its lock: after 15 minutes it's stale.
    const at = (await ref.get()).get('at') as Timestamp | undefined;
    if (at && Date.now() - at.toMillis() < 15 * 60_000) throw new HttpsError('failed-precondition', 'restore-running');
    await ref.set({ at: Timestamp.now() });
  }
  try {
    return await fn();
  } finally {
    await ref.delete().catch(() => undefined);
  }
}

/**
 * Every document of [collection] that carries [groupId], by ID: whole for
 * the collections that say who belongs, only the IDs for the rest.
 */
async function liveDocs(collection: string, groupId: string): Promise<Map<string, Record<string, unknown>>> {
  const query = db().collection(collection).where('groupId', '==', groupId);
  const snap = await (BELONGING.has(collection) ? query : query.select()).get();
  return new Map(snap.docs.map((d) => [d.id, d.data()]));
}

/** The team's owner after a restore, among [members] (uid → role): the backup's if still there. */
export function settleOwner(
  backupOwner: string | null,
  liveOwner: string | null,
  members: Map<string, string>,
): string | null {
  if (backupOwner && members.has(backupOwner)) return backupOwner;
  if (liveOwner && members.has(liveOwner)) return liveOwner;
  for (const role of ['owner', 'admin', 'member']) {
    for (const [uid, r] of [...members.entries()].sort()) if (r === role) return uid;
  }
  return null;
}

/**
 * Restores a team from a backup, as the file's head says, and returns
 * what it did. [actorUid] is the super admin; the caller audits it.
 */
export async function restoreTeam(backups: Backups, input: RestoreInput): Promise<RestoreResult> {
  const here = projectId();
  const sameEnv = input.env === here;
  const snapshot = await loadSnapshot(backups, input.env, input.groupId, input.backupId);
  if (input.confirmName.trim() !== snapshot.team.name.trim()) throw new HttpsError('invalid-argument', 'name-mismatch');
  const copy = input.target === 'new';
  const newName = (input.newName ?? '').trim();
  if (copy && (!newName || newName.length > 50)) throw new HttpsError('invalid-argument', 'bad-name');
  const targetId = copy ? db().collection(Collections.groups).doc().id : snapshot.groupId;

  return withLock(targetId, async () => {
    const groupRef = db().collection(Collections.groups).doc(targetId);
    const live = await groupRef.get();
    if (live.exists && live.get('kind') === 'direct') throw new HttpsError('failed-precondition', 'not-a-team');
    if (live.exists && live.get('deletingAt') != null) throw new HttpsError('failed-precondition', 'team-being-deleted');
    const runId = randomUUID();
    const safety = live.exists ? await backUpTeam(backups, targetId, 'before-restore') : null;

    // Who's who here, and every old ID's new one.
    const people = await resolvePeople(snapshot, sameEnv);
    const ids = new Map(people.ids);
    if (copy) {
      ids.set(snapshot.groupId, targetId);
      for (const c of OWN_IDS) {
        for (const d of snapshot.docs[c] ?? []) {
          // A dues line keeps an ID made of IDs that are themselves remapped.
          if (c === Collections.ledgerEntries && d.id.startsWith(LEDGER_DUES_PREFIX)) continue;
          if (!ids.has(d.id)) ids.set(d.id, db().collection(c).doc().id);
        }
      }
    }
    const remap = remapper(ids);
    const newUid = (old: unknown) => remap(String(old ?? ''));

    // Live memberships, when the team is here.
    const liveMembers = live.exists ? await liveDocs(Collections.groupMembers, targetId) : new Map();
    const liveUids = new Set([...liveMembers.values()].map((m) => String(m.uid)));
    const backedUpUids = new Set((snapshot.docs[Collections.groupMembers] ?? []).map((d) => newUid(d.data.uid)));
    const leftSince = live.exists && !input.bringBackPeople ? new Set([...backedUpUids].filter((u) => !liveUids.has(u))) : new Set<string>();
    const joinedSince = new Set([...liveUids].filter((u) => !backedUpUids.has(u)));

    // Invites and calendar links come back only to a team that's gone, as itself.
    const restoreLinks = !copy && !live.exists;
    const plan: Plan = new Map();
    for (const c of BACKUP_COLLECTIONS) {
      const docs = new Map<string, Record<string, unknown>>();
      plan.set(c, docs);
      if (c === Collections.invites && !restoreLinks) continue;
      if (c === Collections.calendarLinks && !(restoreLinks && sameEnv)) continue;
      for (const d of snapshot.docs[c] ?? ([] as BackedUpDoc[])) {
        const oldUid = d.data.uid;
        if (BELONGING.has(c) && typeof oldUid === 'string') {
          if (people.gone.has(oldUid) || leftSince.has(newUid(oldUid))) continue;
        }
        let encoded = mapStrings(d.data, remap) as Record<string, unknown>;
        if (!sameEnv) encoded = dropProfilePhotos(encoded) as Record<string, unknown>;
        const data = decodeValue(encoded) as Record<string, unknown>;
        if (c === Collections.groupMembers && people.added.has(String(data.uid))) data.pending = true;
        if (MARKED.has(c)) data[RESTORE_MARK] = runId;
        docs.set(remap(d.id), data);
      }
    }

    // A live invite code can't be taken from another team.
    const invites = plan.get(Collections.invites)!;
    if (invites.size) {
      const codes = [...invites.keys()];
      const taken = await db().getAll(...codes.map((code) => db().collection(Collections.invites).doc(code)));
      taken.forEach((t, i) => {
        if (t.exists && t.get('groupId') !== targetId) invites.delete(codes[i]);
      });
    }

    // People who joined since keep their memberships and contacts, and their
    // player links where the player is still on the roster.
    const players = plan.get(Collections.players)!;
    const keep = new Map<string, Set<string>>();
    for (const c of [Collections.groupMembers, Collections.memberContacts, Collections.playerGuardians, Collections.guardianRequests]) {
      keep.set(c, new Set());
    }
    const liveByCollection = new Map<string, Map<string, Record<string, unknown>>>();
    if (live.exists) {
      for (const c of BACKUP_COLLECTIONS) {
        // A live team's invites and calendar links stay as they are.
        if (c === Collections.invites || c === Collections.calendarLinks) continue;
        liveByCollection.set(c, c === Collections.groupMembers ? liveMembers : await liveDocs(c, targetId));
      }
      for (const [c, kept] of keep) {
        for (const [id, data] of liveByCollection.get(c)!) {
          if (!joinedSince.has(String(data.uid)) || plan.get(c)!.has(id)) continue;
          if ((c === Collections.playerGuardians || c === Collections.guardianRequests) && !players.has(String(data.playerId))) continue;
          kept.add(id);
        }
      }
    }

    // The team document, and its owner among the people it ends with.
    const group = decodeValue(mapStrings(dropIf(!sameEnv, snapshot.group), remap)) as Record<string, unknown>;
    delete group.deletingAt;
    delete group.deletingBy;
    // The upload mark follows the kill switch as it is now, not as it was
    // when the backup was taken (#206, ADMIN-20).
    delete group.uploadsOff;
    if ((await readKillSwitches()).uploads !== undefined) group.uploadsOff = true;
    if (copy) {
      group.name = newName;
      group.nameLower = newName.toLowerCase();
      delete group.previousSeasonId;
      delete group.nextSeasonId;
      group.archivedAt = null;
      group.suspendedAt = null;
      // A copy starts out shown, whatever a super admin did to the team (#203).
      delete group.hiddenAt;
      delete group.hiddenBy;
      group.status = 'active';
      group.storageBytes = 0;
    }
    const roles = new Map<string, string>();
    for (const m of plan.get(Collections.groupMembers)!.values()) roles.set(String(m.uid), String(m.role));
    for (const id of keep.get(Collections.groupMembers)!) {
      const m = liveMembers.get(id)!;
      roles.set(String(m.uid), String(m.role));
    }
    const owner = settleOwner(
      typeof group.ownerId === 'string' ? group.ownerId : null,
      live.exists ? ((live.get('ownerId') as string | undefined) ?? null) : null,
      roles,
    );
    if (!owner) throw new HttpsError('failed-precondition', 'no-people');
    group.ownerId = owner;
    group.updatedAt = Timestamp.now();
    group[RESTORE_MARK] = runId;
    // One owner: anyone else the backup or a newcomer calls owner is an admin.
    const memberships = plan.get(Collections.groupMembers)!;
    const roleFixes: [DocumentReference, string][] = [];
    for (const m of memberships.values()) {
      if (m.uid === owner) {
        m.role = 'owner';
        // An owner isn't read-only (#218).
        delete m.readOnly;
      } else if (m.role === 'owner') m.role = 'admin';
    }
    for (const id of keep.get(Collections.groupMembers)!) {
      const m = liveMembers.get(id)!;
      const role = m.uid === owner ? 'owner' : m.role === 'owner' ? 'admin' : null;
      if (role && role !== m.role) roleFixes.push([db().collection(Collections.groupMembers).doc(id), role]);
    }

    // Write: the team first, so the rules and triggers find it; then take
    // away what's newer than the backup; then the backup, in order.
    const writer = db().bulkWriter();
    // Retried a few times; a write that still fails is counted, and the
    // restore says so at the end (the before-restore backup is there).
    writer.onWriteError((e) => e.failedAttempts < 5 && e.code !== 5);
    let failed = 0;
    const counted = (write: Promise<unknown>) =>
      void write.catch((e) => {
        failed++;
        logger.error('restore_write_failed', { groupId: targetId, error: String(e) });
      });
    await groupRef.set(group);
    let removed = 0;
    for (const [c, docs] of liveByCollection) {
      const kept = keep.get(c);
      for (const id of docs.keys()) {
        if (plan.get(c)!.has(id) || kept?.has(id)) continue;
        counted(writer.delete(db().collection(c).doc(id)));
        removed++;
      }
    }
    await writer.flush();
    for (const c of BACKUP_COLLECTIONS) {
      for (const [id, data] of plan.get(c)!) counted(writer.set(db().collection(c).doc(id), data));
      // One collection at a time: answers' triggers count against their events.
      await writer.flush();
    }
    // Someone brought back is as the backup has them, read-only or not
    // (#218): that they'd left read-only is over, or it would come back
    // with them some later time.
    for (const m of memberships.values()) counted(writer.delete(leftReadOnlyRef(targetId, String(m.uid))));
    // Neither an owner nor an admin is read-only (#218).
    for (const [ref, role] of roleFixes) counted(writer.update(ref, { role, readOnly: false }));
    await writer.flush();

    // Files: each one the backup lists that isn't here as it was.
    const bucket = storage().bucket();
    let filesRestored = 0;
    let filesMissing = 0;
    await mapLimit(snapshot.files, 4, async (f) => {
      const path = remap(f.path);
      const file = bucket.file(path);
      const [exists] = await file.exists();
      if (exists) {
        const [meta] = await file.getMetadata();
        if (meta.md5Hash && Buffer.from(String(meta.md5Hash), 'base64').toString('hex') === f.md5) return;
      }
      const content = await loadFile(backups, input.env, snapshot.groupId, f.md5);
      if (!content) {
        filesMissing++;
        return;
      }
      await file.save(content, {
        resumable: false,
        contentType: f.contentType ?? undefined,
        metadata: {
          cacheControl: f.cacheControl ?? undefined,
          metadata: {
            ...f.metadata,
            // A copy's files are its own, so their download links are too.
            ...(copy || !f.metadata.firebaseStorageDownloadTokens ? { firebaseStorageDownloadTokens: randomUUID() } : {}),
            // onGroupFileAdded doesn't count these: the total is recounted below.
            [RESTORE_MARK]: runId,
          },
        },
      });
      filesRestored++;
    });

    // Take the mark off (one deleted meanwhile needs none), then the counts the team keeps.
    const unmark = (ref: DocumentReference) =>
      void writer.update(ref, { [RESTORE_MARK]: FieldValue.delete() }).catch((e: { code?: number }) => {
        if (e.code !== 5) counted(Promise.reject(e));
      });
    for (const c of MARKED) for (const id of plan.get(c)!.keys()) unmark(db().collection(c).doc(id));
    unmark(groupRef);
    await writer.close();
    await refreshMemberCount(targetId);
    // Each membership marked hidden exactly when the team as restored is
    // (#203): a copy is shown, and people kept from since the backup match it.
    await syncHiddenMarks(targetId);
    if (group.kind !== 'group') await refreshPlayerCount(targetId);
    await recomputeStorageBytes(targetId);

    // Deleted accounts read as they did once deleted; people kept out
    // come off what they'd signed up for; newcomers' "Who's who" follows
    // the roster.
    for (const uid of people.gone) {
      await anonymizeAuthor(uid);
      await anonymizeUploader(uid);
      await removeAccountFromDues(uid);
      await removeUpcomingRsvps(uid);
      await clearAssignmentsOf(uid, targetId);
    }
    for (const uid of leftSince) await clearAssignmentsOf(uid, targetId);
    for (const uid of joinedSince) {
      await refreshPlayerSummary(targetId, uid).catch((e) => logger.warn('restore_summary_failed', { error: String(e) }));
    }

    // Some writes failed for good: say so, after the steps above, which
    // matter whatever was written.
    if (failed) throw new HttpsError('internal', 'restore-incomplete');
    const counts = countsOf(snapshot);
    counts.people = memberships.size + keep.get(Collections.groupMembers)!.size;
    logger.info('team_restored', { groupId: targetId, from: snapshot.groupId, env: input.env, copy, removed, filesRestored });
    return {
      groupId: targetId,
      created: !live.exists,
      safetyBackupId: safety?.id ?? null,
      counts,
      removed,
      filesRestored,
      filesMissing,
      peopleKept: keep.get(Collections.groupMembers)!.size,
      peopleLeftOut: leftSince.size,
      peopleGone: people.gone.size,
      peopleAdded: people.added.size,
    };
  });
}

/** [value] with profile photos dropped when [drop]. */
function dropIf(drop: boolean, value: Record<string, unknown>): Record<string, unknown> {
  return drop ? (dropProfilePhotos(value) as Record<string, unknown>) : value;
}
