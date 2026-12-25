// Team backups end to end (SPEC ADMIN-11, ARCH §6.12, #162): backing a
// team up, restoring it in place (deleted, or changed since, with nobody
// having to join again), into a new team, and from another environment;
// the 7-day prune; the nightly run; and the panel's ops. Against the
// Auth, Firestore, and Storage emulators, with the bucket kept in memory
// and FCM faked:
//   npm --prefix functions run emulators:test
import { randomBytes } from 'node:crypto';
import { Timestamp } from 'firebase-admin/firestore';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { deleteAccount } from '../../src/accounts/service.js';
import {
  BACKUP_COLLECTIONS,
  backUpTeam,
  catalogKey,
  fileKey,
  listBackedUpTeams,
  listTeamBackups,
  NOT_BACKED_UP,
  pruneTeam,
  runBackups,
  snapshotKey,
  summaryKey,
  takeSnapshot,
  teamPrefix,
} from '../../src/backups/backup.js';
import { type Backups, setBackupsForTests } from '../../src/backups/config.js';
import { open } from '../../src/backups/crypto.js';
import { restoreTeam } from '../../src/backups/restore.js';
import { backups as backupsCallable } from '../../src/backups/handlers.js';
import type { ListResult, ObjectStore } from '../../src/backups/s3.js';
import { followUpEventWrite } from '../../src/schedule/service.js';
import { auth, db, storage } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import { deleteGroupData, TEAM_COLLECTIONS } from '../../src/teams/service.js';

// FCM stand-in: counts what would have been pushed.
const fcm = vi.hoisted(() => ({ sent: 0 }));
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({
    sendEach: async (messages: unknown[]) => {
      fcm.sent += messages.length;
      return { responses: [], successCount: messages.length, failureCount: 0 };
    },
  }),
}));

/** A bucket in memory, with each object's time, which a test can move. */
class MemoryStore implements ObjectStore {
  readonly objects = new Map<string, { body: Buffer; at: number }>();
  now = Date.now();
  async put(key: string, body: Buffer) {
    this.objects.set(key, { body, at: this.now });
  }
  async get(key: string) {
    return this.objects.get(key)?.body ?? null;
  }
  async list(prefix: string, delimiter?: string): Promise<ListResult> {
    const out: ListResult = { objects: [], prefixes: [] };
    for (const [key, o] of [...this.objects].sort(([a], [b]) => a.localeCompare(b))) {
      if (!key.startsWith(prefix)) continue;
      const rest = key.slice(prefix.length);
      const cut = delimiter ? rest.indexOf(delimiter) : -1;
      if (cut >= 0) {
        const p = prefix + rest.slice(0, cut + 1);
        if (!out.prefixes.includes(p)) out.prefixes.push(p);
      } else {
        out.objects.push({ key, size: o.body.length, lastModified: new Date(o.at).toISOString() });
      }
    }
    return out;
  }
  async delete(key: string) {
    this.objects.delete(key);
  }
  keys(prefix = '') {
    return [...this.objects.keys()].filter((k) => k.startsWith(prefix)).sort();
  }
}

const ENV = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
let store: MemoryStore;
let backups: Backups;

/** Realistic IDs: 20 letters and digits for documents, 28 for accounts. */
const autoId = () => db().collection('x').doc().id;
const uidOf = () => `${autoId()}${autoId()}`.slice(0, 28);

const G = autoId();
const OWNER = uidOf();
const ADMIN = uidOf();
const PARENT = uidOf();
const PLAYER = autoId();
const EVENT = autoId();
const POLL = autoId();
const MSG1 = autoId();
const MSG2 = autoId();
const PLAY = autoId();
const DOC = autoId();
const DUE = autoId();
const PHOTO = `groups/${G}/messages/${MSG2}/a.jpg`;
const LOGO = `groups/${G}/logo.png`;
const ts = (iso: string) => Timestamp.fromDate(new Date(iso));

const col = (c: string) => db().collection(c);
const data = async (c: string, id: string) => (await col(c).doc(id).get()).data();
const ids = async (c: string, groupId: string) => (await col(c).where('groupId', '==', groupId).get()).docs.map((d) => d.id).sort();

async function person(uid: string, name: string, extra: object = {}) {
  const email = `${name.toLowerCase()}@example.com`;
  await auth().createUser({ uid, email, displayName: name });
  await col(Collections.users).doc(uid).set({ displayName: name, email, status: 'active', photoPath: `users/${uid}/p.jpg`, ...extra });
}

async function member(groupId: string, uid: string, role: string) {
  await col(Collections.groupMembers).doc(`${groupId}_${uid}`).set({
    groupId, uid, role, displayName: uid.slice(0, 4), photoPath: `users/${uid}/p.jpg`, notificationLevel: 'all', lastReadAt: ts('2026-12-01T00:00:00Z'),
  });
}

/** Thunder: an owner, an admin, a parent of Emma, one game she's going to, a poll, two messages (one a photo reply), a play, a document, a due, an invite, a calendar link, and two files. */
async function seedTeam() {
  await person(OWNER, 'Olive');
  await person(ADMIN, 'Ada');
  await person(PARENT, 'Pam');
  await col(Collections.groups).doc(G).set({
    name: 'Thunder', nameLower: 'thunder', kind: 'team', sport: 'soccer', ownerId: OWNER, createdBy: OWNER,
    memberCount: 3, readOnlyCount: 0, playerCount: 1, photoPath: LOGO, storageBytes: 9, storageQuotaBytes: 1000, status: 'active',
    archivedAt: null, suspendedAt: null, pinnedMessageIds: [MSG1], lastMessageAt: ts('2026-12-02T00:00:00Z'),
    place: { lat: 30.45, lng: -91.18 }, createdAt: ts('2026-11-01T00:00:00Z'),
  });
  await member(G, OWNER, 'owner');
  await member(G, ADMIN, 'admin');
  await member(G, PARENT, 'member');
  await col(Collections.memberContacts).doc(`${G}_${PARENT}`).set({ groupId: G, uid: PARENT, phone: '555-0100', email: null });
  await col(Collections.players).doc(PLAYER).set({ groupId: G, displayName: 'Emma', jerseyNumber: '7', status: 'active' });
  await col(Collections.playerDetails).doc(PLAYER).set({ groupId: G, notes: 'left foot' });
  await col(Collections.playerGuardians).doc(`${PLAYER}_${PARENT}`).set({ groupId: G, playerId: PLAYER, uid: PARENT, relation: 'guardian' });
  await col(Collections.events).doc(EVENT).set({
    groupId: G, type: 'game', title: 'Game vs Hail', startAt: ts('2027-01-10T15:00:00Z'), endAt: ts('2027-01-10T16:00:00Z'),
    timeZone: 'America/Chicago', createdBy: OWNER, notifyTeam: true, postToChat: false, rsvpCounts: { going: 1 }, reminderOffsets: [],
  });
  await col(Collections.rsvps).doc(`${EVENT}_${PLAYER}`).set({ groupId: G, eventId: EVENT, participantId: PLAYER, participantType: 'player', status: 'going' });
  // The coaches' game plan (#216), under the event's ID, with a player in its lineup.
  await col(Collections.eventPlans).doc(EVENT).set({
    groupId: G, eventId: EVENT, lineup: [{ playerId: PLAYER, position: 'GK', bench: false }], notes: 'Press high', updatedBy: OWNER,
  });
  await col(Collections.polls).doc(POLL).set({ groupId: G, question: 'Pizza?', messageId: MSG1, options: [{ id: '0', text: 'Yes' }] });
  await col(Collections.pollVotes).doc(`${POLL}_${PARENT}`).set({ groupId: G, pollId: POLL, uid: PARENT, optionIds: ['0'] });
  await col(Collections.messages).doc(MSG1).set({
    groupId: G, authorId: OWNER, authorName: 'Olive', authorPhotoPath: `users/${OWNER}/p.jpg`, type: 'poll', text: 'Pizza after the game?',
    pollId: POLL, createdAt: ts('2026-12-01T00:00:00Z'), mentionNames: { [PARENT]: 'Pam' },
  });
  await col(Collections.messages).doc(MSG2).set({
    groupId: G, authorId: PARENT, authorName: 'Pam', type: 'image', text: 'yes!', replyToId: MSG1,
    attachments: [{ path: PHOTO, contentType: 'image/jpeg' }], createdAt: ts('2026-12-02T00:00:00Z'),
  });
  await col(Collections.plays).doc(PLAY).set({ groupId: G, title: 'Corner kick', steps: [{ elements: [] }] });
  await col(Collections.groupDocuments).doc(DOC).set({ groupId: G, kind: 'link', name: 'League site', uploadedBy: ADMIN });
  await col(Collections.dues).doc(DUE).set({ groupId: G, title: 'Uniforms', amountCents: 4000 });
  await col(Collections.dueCharges).doc(`${DUE}_${PLAYER}`).set({ groupId: G, dueId: DUE, participantId: PLAYER, paidCents: 0 });
  await col(Collections.duesPayments).doc(G).set({ groupId: G, venmo: '@olive' });
  await col(Collections.invites).doc('THUNDER1').set({ groupId: G, kind: 'team' });
  await col(Collections.calendarLinks).doc('caltok123').set({ groupId: G, uid: PARENT });
  // Not backed up: someone's notification center.
  await col(Collections.notifications).doc(`n1_${PARENT}`).set({ groupId: G, uid: PARENT, body: 'hi' });
  await storage().bucket().file(PHOTO).save(Buffer.from('photo'), {
    contentType: 'image/jpeg', resumable: false, metadata: { metadata: { firebaseStorageDownloadTokens: 'tok-photo' } },
  });
  await storage().bucket().file(LOGO).save(Buffer.from('logo'), { contentType: 'image/png', resumable: false });
}

/** Every backed-up document of [groupId], by collection, with what restores add or recount left out. */
async function teamState(groupId: string) {
  const out: Record<string, Record<string, unknown>> = {};
  for (const c of BACKUP_COLLECTIONS) {
    const snap = await col(c).where('groupId', '==', groupId).get();
    for (const d of snap.docs) out[`${c}/${d.id}`] = d.data();
  }
  const group = (await col(Collections.groups).doc(groupId).get()).data() ?? {};
  delete group.updatedAt;
  delete group.storageBytes;
  out.group = group;
  return out;
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST || !process.env.FIREBASE_STORAGE_EMULATOR_HOST) {
    throw new Error('Run with npm run emulators:test');
  }
});

beforeEach(async () => {
  const clear = async (url: string) => expect((await fetch(url, { method: 'DELETE' })).ok).toBe(true);
  await clear(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${ENV()}/databases/(default)/documents`);
  await clear(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${ENV()}/accounts`);
  await storage().bucket().deleteFiles({ prefix: 'groups/' });
  store = new MemoryStore();
  backups = { store, key: randomBytes(32), provider: 'Amazon S3', bucket: 'bp-backups', endpointHost: 's3.us-east-2.amazonaws.com' };
  setBackupsForTests(backups);
  fcm.sent = 0;
  await seedTeam();
});

afterEach(() => setBackupsForTests(undefined));

describe('what a backup holds', () => {
  it('leaves out no team collection without saying why', () => {
    for (const c of TEAM_COLLECTIONS) {
      expect((BACKUP_COLLECTIONS as readonly string[]).includes(c) || c in NOT_BACKED_UP, c).toBe(true);
    }
  });

  it('takes every document, the people it names, and the files', async () => {
    const s = await takeSnapshot(G, 'manual');
    expect(s.team).toEqual({ name: 'Thunder', kind: 'team', sport: 'soccer' });
    expect(s.docs[Collections.messages].map((d) => d.id).sort()).toEqual([MSG1, MSG2].sort());
    expect(s.docs[Collections.duesPayments].map((d) => d.id)).toEqual([G]);
    expect(Object.keys(s.docs)).not.toContain(Collections.notifications);
    expect(Object.keys(s.people).sort()).toEqual([OWNER, ADMIN, PARENT].sort());
    expect(s.people[PARENT]).toEqual({ email: 'pam@example.com', name: 'Pam' });
    expect(s.files.map((f) => f.path).sort()).toEqual([LOGO, PHOTO].sort());
    expect(s.files.find((f) => f.path === PHOTO)?.metadata.firebaseStorageDownloadTokens).toBe('tok-photo');
  });

  it("doesn't back up a direct conversation, a team being deleted, or one that's gone", async () => {
    await col(Collections.groups).doc('dmabc').set({ kind: 'direct' });
    await expect(takeSnapshot('dmabc', 'manual')).rejects.toThrow('not-a-team');
    await col(Collections.groups).doc(G).update({ deletingAt: Timestamp.now() });
    await expect(takeSnapshot(G, 'manual')).rejects.toThrow('team-being-deleted');
    await expect(takeSnapshot('nope', 'manual')).rejects.toThrow('No such team');
  });
});

describe('backing up', () => {
  it('seals the backup, its summary, the list entry, and each file once', async () => {
    const first = await backUpTeam(backups, G, 'manual', Date.parse('2026-12-05T08:00:00.000Z'));
    expect(first.id).toBe('20261205T080000000Z-manual');
    expect(first.counts).toMatchObject({ people: 3, players: 1, messages: 2, events: 1, polls: 1, plays: 1, documents: 1, dues: 1, files: 2 });
    const env = ENV();
    expect(store.keys(teamPrefix(env, G))).toEqual(
      [
        catalogKey(env, G),
        fileKey(env, G, first.files[0]),
        fileKey(env, G, first.files[1]),
        snapshotKey(env, G, first.id),
        summaryKey(env, G, first.id),
      ].sort(),
    );
    // Nothing anyone wrote is readable in the bucket.
    for (const key of store.keys()) {
      const body = store.objects.get(key)!.body.toString('latin1');
      expect(body).not.toContain('Thunder');
      expect(body).not.toContain('Pizza');
      expect(body).not.toContain('photo');
    }
    expect(open(store.objects.get(fileKey(env, G, first.files.sort()[0]))!.body, backups.key).toString()).toMatch(/^(logo|photo)$/);
    // A second backup copies no file again.
    const puts = vi.spyOn(store, 'put');
    await backUpTeam(backups, G, 'nightly', Date.parse('2026-12-06T08:00:00.000Z'));
    expect(puts.mock.calls.map(([k]) => k.split('/').at(-2))).toEqual(['snapshots', 'snapshots', G]);
  });

  it('lists teams, deleted ones marked, and each team’s backups newest first', async () => {
    await backUpTeam(backups, G, 'nightly', Date.parse('2026-12-04T08:00:00Z'));
    await backUpTeam(backups, G, 'manual', Date.parse('2026-12-05T08:00:00Z'));
    let teams = await listBackedUpTeams(backups, ENV());
    expect(teams).toEqual([
      { groupId: G, name: 'Thunder', kind: 'team', sport: 'soccer', lastBackupAt: Date.parse('2026-12-05T08:00:00Z'), live: true },
    ]);
    await deleteGroupData(G);
    teams = await listBackedUpTeams(backups, ENV());
    expect(teams[0].live).toBe(false);
    // Another environment's teams aren't looked up here.
    expect(await listBackedUpTeams(backups, 'other-env')).toEqual([]);
    const list = await listTeamBackups(backups, ENV(), G);
    expect(list.map((b) => b.id)).toEqual(['20261205T080000000Z-manual', '20261204T080000000Z-nightly']);
  });
});

describe('restoring in place', () => {
  it('brings back a deleted team as it was, quietly', async () => {
    const before = await teamState(G);
    const { id } = await backUpTeam(backups, G, 'nightly');
    await deleteGroupData(G);
    expect(await ids(Collections.messages, G)).toEqual([]);
    const result = await restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' });
    expect(result).toMatchObject({ groupId: G, created: true, safetyBackupId: null, removed: 0, filesRestored: 2, filesMissing: 0, peopleGone: 0 });
    const after = await teamState(G);
    expect(after).toEqual(before);
    // Its files are back, with their download links.
    const [meta] = await storage().bucket().file(PHOTO).getMetadata();
    expect(meta.metadata?.firebaseStorageDownloadTokens).toBe('tok-photo');
    expect((await data(Collections.groups, G))?.storageBytes).toBe(9);
    // No pushes, and no mark left behind.
    expect(fcm.sent).toBe(0);
    expect((await data(Collections.messages, MSG1))?.restoring).toBeUndefined();
    expect((await data(Collections.groups, G))?.restoring).toBeUndefined();
    // Its invite and calendar links work again.
    expect(await data(Collections.invites, 'THUNDER1')).toEqual({ groupId: G, kind: 'team' });
    expect(await data(Collections.calendarLinks, 'caltok123')).toEqual({ groupId: G, uid: PARENT });
  });

  it('takes a live team back to the backup, keeping everyone who joined since', async () => {
    const { id } = await backUpTeam(backups, G, 'nightly');
    // Since the backup: renamed, a message sent, the game deleted, the
    // admin left, and someone joined with a child of their own.
    const newbie = uidOf();
    const newPlayer = autoId();
    await person(newbie, 'Nia');
    await col(Collections.groups).doc(G).update({ name: 'Thunder FC' });
    await col(Collections.messages).doc('late1').set({ groupId: G, authorId: OWNER, text: 'new' });
    await col(Collections.events).doc(EVENT).delete();
    await col(Collections.rsvps).doc(`${EVENT}_${PLAYER}`).delete();
    await col(Collections.groupMembers).doc(`${G}_${ADMIN}`).delete();
    await member(G, newbie, 'member');
    await col(Collections.memberContacts).doc(`${G}_${newbie}`).set({ groupId: G, uid: newbie, phone: '555-0199' });
    await col(Collections.players).doc(newPlayer).set({ groupId: G, displayName: 'Noah' });
    await col(Collections.playerGuardians).doc(`${newPlayer}_${newbie}`).set({ groupId: G, playerId: newPlayer, uid: newbie });
    await col(Collections.playerGuardians).doc(`${PLAYER}_${newbie}`).set({ groupId: G, playerId: PLAYER, uid: newbie });
    // The confirmation is the backup's name.
    await expect(
      restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder FC' }),
    ).rejects.toThrow('name-mismatch');

    const result = await restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' });
    expect(result).toMatchObject({ created: false, peopleKept: 1, peopleLeftOut: 1, peopleGone: 0 });
    expect(result.safetyBackupId).toMatch(/-before-restore$/);
    expect((await data(Collections.groups, G))?.name).toBe('Thunder');
    expect(await data(Collections.messages, 'late1')).toBeUndefined();
    expect((await data(Collections.events, EVENT))?.title).toBe('Game vs Hail');
    expect((await data(Collections.rsvps, `${EVENT}_${PLAYER}`))?.status).toBe('going');
    // Nobody joins again: the newcomer stays, with their contact and their
    // link to Emma; Noah wasn't on the roster then, so his link goes.
    expect((await ids(Collections.groupMembers, G)).sort()).toEqual([`${G}_${OWNER}`, `${G}_${PARENT}`, `${G}_${newbie}`].sort());
    expect(await data(Collections.memberContacts, `${G}_${newbie}`)).toMatchObject({ phone: '555-0199' });
    expect(await data(Collections.playerGuardians, `${PLAYER}_${newbie}`)).toBeDefined();
    expect(await data(Collections.playerGuardians, `${newPlayer}_${newbie}`)).toBeUndefined();
    expect(await data(Collections.players, newPlayer)).toBeUndefined();
    expect((await data(Collections.groups, G))?.memberCount).toBe(3);
    // The admin who left stays out, unless asked back; undoing is a restore of the safety backup.
    // Back, they're as the backup has them: having left read-only since (TEAM-18) is over.
    await col(Collections.leftReadOnly).doc(`${G}_${ADMIN}`).set({ groupId: G, uid: ADMIN });
    const again = await restoreTeam(backups, {
      env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder', bringBackPeople: true,
    });
    expect(again.peopleLeftOut).toBe(0);
    expect(await data(Collections.groupMembers, `${G}_${ADMIN}`)).toMatchObject({ role: 'admin' });
    expect(await data(Collections.leftReadOnly, `${G}_${ADMIN}`)).toBeUndefined();
    await restoreTeam(backups, { env: ENV(), groupId: G, backupId: result.safetyBackupId!, target: 'same', confirmName: 'Thunder FC' });
    expect((await data(Collections.groups, G))?.name).toBe('Thunder FC');
    expect(await data(Collections.messages, 'late1')).toMatchObject({ text: 'new' });
    expect(fcm.sent).toBe(0);
  });

  it('keeps deleted accounts out and their messages anonymous', async () => {
    const { id } = await backUpTeam(backups, G, 'nightly');
    await deleteAccount(PARENT);
    await deleteGroupData(G);
    const result = await restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' });
    expect(result.peopleGone).toBe(1);
    expect(await data(Collections.groupMembers, `${G}_${PARENT}`)).toBeUndefined();
    expect(await data(Collections.memberContacts, `${G}_${PARENT}`)).toBeUndefined();
    expect(await data(Collections.playerGuardians, `${PLAYER}_${PARENT}`)).toBeUndefined();
    expect(await data(Collections.calendarLinks, 'caltok123')).toBeUndefined();
    expect((await data(Collections.messages, MSG2))?.authorName).toBe('Deleted user');
  });

  it('gives the team to someone still there when its owner is gone', async () => {
    // Read-only when it was backed up (TEAM-18), which an owner never is;
    // a member who was still is.
    await col(Collections.groupMembers).doc(`${G}_${ADMIN}`).update({ readOnly: true });
    await col(Collections.groupMembers).doc(`${G}_${PARENT}`).update({ readOnly: true });
    const { id } = await backUpTeam(backups, G, 'nightly');
    await deleteAccount(OWNER, { [G]: ADMIN });
    await deleteGroupData(G);
    await restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' });
    expect((await data(Collections.groups, G))?.ownerId).toBe(ADMIN);
    expect((await data(Collections.groupMembers, `${G}_${ADMIN}`))?.role).toBe('owner');
    expect((await data(Collections.groupMembers, `${G}_${ADMIN}`))?.readOnly).toBeUndefined();
    expect((await data(Collections.groupMembers, `${G}_${PARENT}`))?.readOnly).toBe(true);
  });

  it('refuses a team being deleted, and a second restore at once', async () => {
    const { id } = await backUpTeam(backups, G, 'nightly');
    await col(Collections.groups).doc(G).update({ deletingAt: Timestamp.now() });
    await expect(restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' })).rejects.toThrow(
      'team-being-deleted',
    );
    await col(Collections.groups).doc(G).update({ deletingAt: null });
    await col(Collections.ops).doc(`restore_${G}`).set({ at: Timestamp.now() });
    await expect(restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' })).rejects.toThrow(
      'restore-running',
    );
    // A lock left by a restore that timed out goes stale.
    await col(Collections.ops).doc(`restore_${G}`).set({ at: Timestamp.fromMillis(Date.now() - 20 * 60_000) });
    await restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' });
    expect((await col(Collections.ops).doc(`restore_${G}`).get()).exists).toBe(false);
  });

  it('says which files the bucket lost', async () => {
    const { id } = await backUpTeam(backups, G, 'nightly');
    for (const key of store.keys(`${teamPrefix(ENV(), G)}files/`)) await store.delete(key);
    await deleteGroupData(G);
    const result = await restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' });
    expect(result).toMatchObject({ filesRestored: 0, filesMissing: 2 });
  });
});

describe('restoring into a new team', () => {
  it('copies everything under new IDs, leaving the team as it is', async () => {
    const before = await teamState(G);
    const { id } = await backUpTeam(backups, G, 'nightly');
    await expect(
      restoreTeam(backups, { env: ENV(), groupId: G, backupId: id, target: 'new', newName: ' ', confirmName: 'Thunder' }),
    ).rejects.toThrow('bad-name');
    const result = await restoreTeam(backups, {
      env: ENV(), groupId: G, backupId: id, target: 'new', newName: 'Thunder (copy)', confirmName: 'Thunder',
    });
    const N = result.groupId;
    expect(N).not.toBe(G);
    expect(result.created).toBe(true);
    expect(await teamState(G)).toEqual(before);
    const group = await data(Collections.groups, N);
    expect(group).toMatchObject({ name: 'Thunder (copy)', nameLower: 'thunder (copy)', ownerId: OWNER, status: 'active', memberCount: 3 });
    expect(group?.photoPath).toBe(`groups/${N}/logo.png`);
    expect(group?.pinnedMessageIds).toHaveLength(1);
    const [newMsg1] = group?.pinnedMessageIds as string[];
    expect(newMsg1).not.toBe(MSG1);
    // Everyone's on the copy, as they are on the team.
    expect(await ids(Collections.groupMembers, N)).toEqual([`${N}_${OWNER}`, `${N}_${ADMIN}`, `${N}_${PARENT}`].sort());
    // References follow the new IDs: the poll and its message, the reply,
    // the photo's path, answers and charges by event and due.
    const poll = (await col(Collections.polls).where('groupId', '==', N).get()).docs[0];
    expect(poll.get('messageId')).toBe(newMsg1);
    expect((await data(Collections.messages, newMsg1))?.pollId).toBe(poll.id);
    const reply = (await col(Collections.messages).where('groupId', '==', N).where('type', '==', 'image').get()).docs[0];
    expect(reply.get('replyToId')).toBe(newMsg1);
    expect(reply.get('text')).toBe('yes!');
    const photo = (reply.get('attachments') as { path: string }[])[0].path;
    expect(photo).toBe(`groups/${N}/messages/${reply.id}/a.jpg`);
    const [file] = await storage().bucket().file(photo).download();
    expect(file.toString()).toBe('photo');
    const [meta] = await storage().bucket().file(photo).getMetadata();
    expect(meta.metadata?.firebaseStorageDownloadTokens).not.toBe('tok-photo');
    const event = (await col(Collections.events).where('groupId', '==', N).get()).docs[0];
    const player = (await col(Collections.players).where('groupId', '==', N).get()).docs[0];
    expect(await ids(Collections.rsvps, N)).toEqual([`${event.id}_${player.id}`]);
    expect(await data(Collections.playerDetails, player.id)).toMatchObject({ groupId: N, notes: 'left foot' });
    // The game plan (#216) is the copied event's, with the copied player in its lineup.
    expect(await ids(Collections.eventPlans, N)).toEqual([event.id]);
    expect(await data(Collections.eventPlans, event.id)).toMatchObject({
      eventId: event.id, lineup: [{ playerId: player.id, position: 'GK', bench: false }], notes: 'Press high', updatedBy: OWNER,
    });
    expect(await ids(Collections.duesPayments, N)).toEqual([N]);
    // A copy has no invite or calendar links of its own yet.
    expect(await ids(Collections.invites, N)).toEqual([]);
    expect(await ids(Collections.calendarLinks, N)).toEqual([]);
    // People's words stay as they were, even mentioning an ID's look-alike.
    expect((await data(Collections.messages, newMsg1))?.mentionNames).toEqual({ [PARENT]: 'Pam' });
  });
});

describe('restoring from another environment', () => {
  it('finds people by email, adds accounts for members with none, and drops profile photos', async () => {
    const { id } = await backUpTeam(backups, G, 'nightly');
    // The same objects under another environment's name.
    for (const key of store.keys(`${ENV()}/`)) store.objects.set(key.replace(`${ENV()}/`, 'prod-env/'), store.objects.get(key)!);
    // Here, the parent has no account, and the team isn't here.
    await auth().deleteUser(PARENT);
    await col(Collections.users).doc(PARENT).delete();
    await deleteGroupData(G);
    const result = await restoreTeam(backups, { env: 'prod-env', groupId: G, backupId: id, target: 'same', confirmName: 'Thunder' });
    expect(result).toMatchObject({ groupId: G, created: true, peopleAdded: 1, peopleGone: 0 });
    const added = await auth().getUserByEmail('pam@example.com');
    expect(added.uid).not.toBe(PARENT);
    expect((await data(Collections.users, added.uid))?.status).toBe('provisioned');
    expect(await data(Collections.groupMembers, `${G}_${added.uid}`)).toMatchObject({ uid: added.uid, pending: true, photoPath: null });
    expect(await data(Collections.playerGuardians, `${PLAYER}_${added.uid}`)).toMatchObject({ uid: added.uid });
    expect((await data(Collections.messages, MSG2))?.authorId).toBe(added.uid);
    expect((await data(Collections.messages, MSG1))?.authorPhotoPath).toBeNull();
    expect((await data(Collections.messages, MSG1))?.mentionNames).toEqual({ [added.uid]: 'Pam' });
    // Calendar links belong to their environment.
    expect(await data(Collections.calendarLinks, 'caltok123')).toBeUndefined();
    // Team files come along.
    expect((await storage().bucket().file(PHOTO).exists())[0]).toBe(true);
  });
});

describe('pruning', () => {
  it('keeps a week, then nothing of a deleted team', async () => {
    const day = 24 * 60 * 60_000;
    const t0 = Date.parse('2026-12-01T08:00:00Z');
    store.now = t0;
    const old = await backUpTeam(backups, G, 'nightly', t0);
    // The photo is deleted the next day, so only the old backup lists it.
    await storage().bucket().file(PHOTO).delete();
    store.now = t0 + day;
    const newer = await backUpTeam(backups, G, 'nightly', t0 + day);
    expect(await pruneTeam(backups, ENV(), G, t0 + 6 * day)).toBe(0);
    // Past six and a half days the old backup goes, and the photo with it.
    const pruned = await pruneTeam(backups, ENV(), G, t0 + 7 * day);
    expect(pruned).toBe(3);
    expect(store.keys(teamPrefix(ENV(), G)).some((k) => k.includes(old.id))).toBe(false);
    expect(store.keys(`${teamPrefix(ENV(), G)}files/`)).toEqual(newer.files.map((md5) => fileKey(ENV(), G, md5)));
    // A week after the last backup nothing is left.
    await pruneTeam(backups, ENV(), G, t0 + 8 * day);
    expect(store.keys(teamPrefix(ENV(), G))).toEqual([]);
  });

  it("never prunes a file a backup being written may need", async () => {
    store.now = Date.now();
    await store.put(fileKey(ENV(), G, 'abc123'), Buffer.from('x'));
    expect(await pruneTeam(backups, ENV(), G)).toBe(0);
    expect(store.keys()).toEqual([fileKey(ENV(), G, 'abc123')]);
  });
});

describe('the nightly run', () => {
  it('backs up every team and group, prunes, and records the run', async () => {
    const other = autoId();
    await col(Collections.groups).doc(other).set({ name: 'Book club', kind: 'group' });
    await col(Collections.groups).doc('dmxyz').set({ kind: 'direct' });
    await col(Collections.groups).doc(autoId()).set({ name: 'Going', deletingAt: Timestamp.now() });
    // A deleted team's week-old backup goes tonight.
    await store.put(summaryKey(ENV(), 'goneTeam', '20200101T000000000Z-nightly'), Buffer.from('x'));
    const run = await runBackups(backups);
    expect(run).toEqual({ setUp: true, teams: 2, failed: 0, pruned: 1, cutShort: false });
    expect((await listBackedUpTeams(backups, ENV())).map((t) => t.name).sort()).toEqual(['Book club', 'Thunder']);
    const marker = (await col(Collections.ops).doc('backups').get()).data();
    expect(marker).toMatchObject({ teams: 2, failed: 0, cutShort: false, after: null });
  });

  it('stops in time, and goes on from there next night', async () => {
    const second = autoId();
    await col(Collections.groups).doc(second).set({ name: 'Second', kind: 'team' });
    const order = [G, second].sort();
    // Time's up after the first team.
    let calls = 0;
    const run = await runBackups(backups, { stopAtMs: 1, now: () => (calls++ < 3 ? 0 : 2) });
    expect(run).toMatchObject({ teams: 1, cutShort: true });
    expect((await col(Collections.ops).doc('backups').get()).get('after')).toBe(order[0]);
    const next = await runBackups(backups);
    expect(next).toMatchObject({ teams: 2, cutShort: false });
  });

  it('does nothing until backups are set up', async () => {
    expect(await runBackups(null)).toEqual({ setUp: false, teams: 0, failed: 0, pruned: 0, cutShort: false });
  });

  it('counts a team that fails and goes on', async () => {
    await storage().bucket().file(PHOTO).delete();
    const broken = vi.spyOn(store, 'put').mockRejectedValueOnce(new Error('S3 500 InternalError'));
    const run = await runBackups(backups);
    broken.mockRestore();
    expect(run).toMatchObject({ teams: 0, failed: 1 });
  });
});

describe('the Backups page (backups callable)', () => {
  const call = (op: string, data: object = {}, token: object = { superAdmin: true }) =>
    (backupsCallable as unknown as { run: (r: object) => Promise<Record<string, unknown>> }).run({
      data: { op, data },
      auth: { uid: OWNER, token },
      rawRequest: {},
    });

  it('is for super admins only', async () => {
    await expect(call('status', {}, {})).rejects.toThrow('Super admins only');
  });

  it('says where backups go, and when they last ran', async () => {
    expect(await call('status')).toEqual({
      setUp: true, provider: 'Amazon S3', bucket: 'bp-backups', endpointHost: 's3.us-east-2.amazonaws.com', env: ENV(), retentionDays: 7, lastRun: null,
    });
    await runBackups(backups);
    expect((await call('status')).lastRun).toMatchObject({ teams: 1, failed: 0, cutShort: false });
    setBackupsForTests(null);
    expect((await call('status')).setUp).toBe(false);
    await expect(call('teams', { env: ENV() })).rejects.toThrow('backups-not-set-up');
  });

  it('backs up, lists, and restores, auditing each action', async () => {
    const made = await call('backUpNow', { groupId: G });
    expect(made).toMatchObject({ reason: 'manual', team: { name: 'Thunder' } });
    expect(made.files).toBeUndefined();
    await store.put('prod-env/teams/x/team.bpb', Buffer.from('x'));
    expect(await call('environments')).toEqual({ env: ENV(), environments: [ENV(), 'prod-env'] });
    const teams = (await call('teams', { env: ENV() })).rows as Record<string, unknown>[];
    expect(teams).toHaveLength(1);
    expect(teams[0]).toMatchObject({ groupId: G, name: 'Thunder', live: true });
    const rows = (await call('teamBackups', { env: ENV(), groupId: G })).rows as Record<string, unknown>[];
    expect(rows[0]).toMatchObject({ id: made.id, reason: 'manual' });
    expect(rows[0].files).toBeUndefined();
    await expect(call('restore', { env: ENV(), groupId: G, backupId: 'nope', target: 'same', confirmName: 'Thunder' })).rejects.toThrow();
    await expect(
      call('restore', { env: ENV(), groupId: G, backupId: made.id, target: 'same', confirmName: 'Wrong' }),
    ).rejects.toThrow('name-mismatch');
    const restored = await call('restore', { env: ENV(), groupId: G, backupId: made.id, target: 'same', confirmName: 'Thunder' });
    expect(restored.groupId).toBe(G);
    const run = await call('runNow');
    expect(run).toMatchObject({ setUp: true, teams: 1 });
    const actions = (await col(Collections.auditLogs).get()).docs.map((d) => d.get('action')).sort();
    expect(actions).toEqual(['backUpTeam', 'restoreTeam', 'restoreTeamRefused', 'runBackups']);
  });
});

describe('a restored event tells nobody', () => {
  it('posts no card and sends no "new event", but works out its reminder', async () => {
    const after = {
      groupId: G, type: 'game', title: 'Game', startAt: ts('2027-01-10T15:00:00Z'), endAt: ts('2027-01-10T16:00:00Z'),
      createdBy: OWNER, notifyTeam: true, postToChat: true, reminderOffsets: [60], restoring: 'run1',
    };
    await col(Collections.events).doc('ev2').set(after);
    await followUpEventWrite('ev2', undefined, after, Date.parse('2026-12-05T00:00:00Z'));
    expect((await data(Collections.messages, 'ev2'))).toBeUndefined();
    expect(fcm.sent).toBe(0);
    expect((await data(Collections.events, 'ev2'))?.nextReminderAt).toBeInstanceOf(Timestamp);
    // Moved back by a restore: no "changed" either.
    const moved = { ...after, startAt: ts('2027-01-11T15:00:00Z'), endAt: ts('2027-01-11T16:00:00Z') };
    await followUpEventWrite('ev2', after, moved, Date.parse('2026-12-05T00:00:00Z'));
    expect(fcm.sent).toBe(0);
  });
});
