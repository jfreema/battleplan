// Starting a new season from a team (TEAM-16): who comes along and as what,
// the players with their links and details, the look and settings, the
// documents and plays when asked, the old team archived with a line in each
// chat, everyone told, an audit entry, and a retry that finishes an attempt
// that stopped partway. Runs against the Auth, Firestore, and Storage
// emulators with email and FCM faked:
//   npm --prefix functions run emulators:test
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { auth, db, storage } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import * as teams from '../../src/teams/handlers.js';
import { plansOf } from '../../src/teams/plans.js';
import { copyTeamForSeason, seasonCopyId } from '../../src/teams/season.js';
import { teamIdFor } from '../../src/teams/service.js';

vi.mock('../../src/email/service.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/email/service.js')>()),
  sendEmail: async () => true,
}));
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({ sendEach: async () => ({ responses: [], successCount: 0, failureCount: 0 }) }),
}));

const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
const VERIFIED = { email_verified: true };

type Callable = { run: (request: never) => Promise<unknown> };
const run = <T = { groupId: string; leftOut: number }>(fn: Callable, uid: string, data: object, token: object = VERIFIED) =>
  fn.run({ data, auth: { uid, token }, rawRequest: { ip: '1.2.3.4' } } as never) as Promise<T>;

const ALL = { players: true, staff: true, members: true, documents: true, plays: true };
const start = (data: object = {}, uid = 'pat') =>
  run(teams.startNewSeason, uid, { groupId: 'fall', name: 'Thunder Spring', ...ALL, ...data });

const groups = () => db().collection(Collections.groups);
const member = async (g: string, uid: string) => (await db().collection(Collections.groupMembers).doc(`${g}_${uid}`).get()).data();
const byTeam = async (collection: string, g: string) =>
  (await db().collection(collection).where('groupId', '==', g).get()).docs;
const fileExists = async (path: string) => (await storage().bucket().file(path).exists())[0];

async function person(uid: string, name: string, status = 'active'): Promise<void> {
  const email = `${uid}@example.com`;
  await auth().createUser({ uid, email, displayName: name, emailVerified: true });
  await db().collection(Collections.users).doc(uid).set({
    displayName: name, displayNameLower: name.toLowerCase(), email, emailLower: email, photoPath: null, status,
  });
}

async function file(path: string, contentType = 'image/jpeg'): Promise<void> {
  await storage().bucket().file(path).save(Buffer.from('bytes'), { contentType, resumable: false });
}

/**
 * Thunder Fall: pat owns it; ada is an admin; cole coaches; gia is an admin
 * and Emma's parent; sam is Emma's parent; lee is the player Lee; una is a
 * team parent with no player; pen was added by email and hasn't signed in.
 * lee is also a play maker (#63).
 * Emma has details; sam's new player Max waits for approval.
 */
async function fall(extra: object = {}): Promise<void> {
  await groups().doc('fall').set({
    name: 'Thunder Fall', nameLower: 'thunder fall', description: 'U15 travel', sport: 'soccer', kind: 'team',
    color: '#1E88E5', photoPath: 'groups/fall/avatar/1.jpg', timeZone: 'America/Denver', ownerId: 'pat',
    settings: { membersCanInvite: false, allowMaybe: false, defaultReminderOffsets: [60, 1440] },
    chatTheme: { bubbleColor: '#E53935', background: 'photo', backgroundPath: 'groups/fall/theme/2.jpg' },
    colorScheme: 'navy', newMemberNotificationLevel: 'none', duesEnabled: false, ledgerEnabled: true,
    duesAsFees: true, hidePastReminders: false, notGoingAlertHours: 48,
    memberCount: 8, playerCount: 2, storageBytes: 100, storageQuotaBytes: 500 * 1024 * 1024, storageQuotaCustom: true,
    lastMessageAt: Timestamp.now(), archivedAt: null, suspendedAt: null, status: 'active', createdAt: Timestamp.now(),
    ...extra,
  });
  const people: [string, object][] = [
    ['pat', { role: 'owner' }],
    ['ada', { role: 'admin', title: 'Manager' }],
    ['cole', { role: 'member', coach: true, title: 'Assistant coach' }],
    ['gia', { role: 'admin', title: 'Treasurer' }],
    ['sam', { role: 'member', notificationLevel: 'important', contactPhone: '555-0100', colorScheme: 'navy', avatarColor: 'grape' }],
    ['lee', { role: 'member', playMaker: true }],
    ['una', { role: 'member', title: 'Team parent', hereFor: 'nobody', readOnly: true }],
    ['pen', { role: 'member', pending: true }],
  ];
  for (const [uid, fields] of people) {
    await db().collection(Collections.groupMembers).doc(`fall_${uid}`).set({
      groupId: 'fall', uid, displayName: uid, photoPath: null, notificationLevel: 'all', mutedUntil: null,
      playerSummary: 'old', joinedAt: Timestamp.now(), ...fields,
    });
  }
  // A contact shared in its own record (TEAM-10, #45); sam's is still on
  // the membership from before.
  await db().collection(Collections.memberContacts).doc('fall_ada').set({
    groupId: 'fall', uid: 'ada', phone: null, email: 'ada@example.com', updatedAt: Timestamp.now(),
  });
  const players = db().collection(Collections.players);
  await players.doc('emma').set({ groupId: 'fall', displayName: 'Emma', displayNameLower: 'emma', jerseyNumber: '7', walkUpSong: 'Thunderstruck', status: 'active' });
  await players.doc('lee').set({ groupId: 'fall', displayName: 'Lee', displayNameLower: 'lee', jerseyNumber: '12' });
  await players.doc('max').set({ groupId: 'fall', displayName: 'Max', displayNameLower: 'max', status: 'pending', proposedBy: 'sam' });
  const links = db().collection(Collections.playerGuardians);
  await links.doc('emma_sam').set({ groupId: 'fall', playerId: 'emma', uid: 'sam', relation: 'guardian', via: 'admin', addedBy: 'pat' });
  await links.doc('emma_gia').set({ groupId: 'fall', playerId: 'emma', uid: 'gia', relation: 'guardian', via: 'claim', addedBy: 'gia' });
  await links.doc('lee_lee').set({ groupId: 'fall', playerId: 'lee', uid: 'lee', relation: 'self', via: 'request', addedBy: 'pat' });
  await links.doc('max_sam').set({ groupId: 'fall', playerId: 'max', uid: 'sam', relation: 'guardian', via: 'proposal', addedBy: 'sam' });
  await db().collection(Collections.playerDetails).doc('emma').set({
    groupId: 'fall', dateOfBirth: '2011-04-09', emergencyContacts: [{ name: 'Grandma', phone: '555-0101' }], notes: 'Inhaler in bag',
    updatedBy: 'sam', updatedAt: Timestamp.now(),
  });
  const documents = db().collection(Collections.groupDocuments);
  await documents.doc('d1').set({
    groupId: 'fall', kind: 'file', name: 'Roster.pdf', nameLower: 'roster.pdf', description: '', pinned: true,
    path: 'groups/fall/documents/d1/Roster.pdf', contentType: 'application/pdf', size: 5,
    uploadedBy: 'ada', uploaderName: 'ada', notifyTeam: true, createdAt: Timestamp.fromMillis(1_700_000_000_000), updatedAt: Timestamp.now(),
  });
  await documents.doc('d2').set({
    groupId: 'fall', kind: 'link', name: 'League site', nameLower: 'league site', description: 'Standings', pinned: false,
    url: 'https://league.example.com', uploadedBy: 'sam', uploaderName: 'sam', notifyTeam: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
  });
  // A document whose file is gone stays behind.
  await documents.doc('d3').set({
    groupId: 'fall', kind: 'file', name: 'Gone.pdf', nameLower: 'gone.pdf', description: '', pinned: false,
    path: 'groups/fall/documents/d3/Gone.pdf', contentType: 'application/pdf', size: 5,
    uploadedBy: 'ada', uploaderName: 'ada', notifyTeam: true, createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
  });
  await db().collection(Collections.plays).doc('play1').set({
    groupId: 'fall', board: 'soccer', variant: 'full', title: 'Corner kick', note: '', steps: [{ elements: [] }],
    createdBy: 'pat', createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
  });
  await file('groups/fall/avatar/1.jpg');
  await file('groups/fall/theme/2.jpg');
  await file('groups/fall/documents/d1/Roster.pdf', 'application/pdf');
}

/** Puts [uid] on [count] other teams. */
async function onTeams(uid: string, count: number): Promise<void> {
  const batch = db().batch();
  for (let i = 0; i < count; i++) {
    batch.set(db().collection(Collections.groupMembers).doc(`other${i}_${uid}`), { groupId: `other${i}`, uid, role: 'member' });
  }
  await batch.commit();
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Run with npm run emulators:test');
  }
});

beforeEach(async () => {
  const clear = async (url: string) => expect((await fetch(url, { method: 'DELETE' })).ok).toBe(true);
  await clear(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`);
  await clear(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${project()}/accounts`);
  await storage().bucket().deleteFiles({ prefix: 'groups/' });
  for (const uid of ['pat', 'ada', 'cole', 'gia', 'sam', 'lee', 'una', 'root']) await person(uid, `${uid[0].toUpperCase()}${uid.slice(1)}`);
  await person('pen', 'Pen', 'provisioned');
  await fall();
});

describe('starting a new season (TEAM-16)', () => {
  it('brings everyone, as they were, with the players, their links and details, and the look', async () => {
    const { groupId, leftOut } = await start();
    expect(leftOut).toBe(0);
    const team = (await groups().doc(groupId).get()).data()!;
    expect(team).toMatchObject({
      name: 'Thunder Spring', nameLower: 'thunder spring', description: 'U15 travel', sport: 'soccer', kind: 'team',
      color: '#1E88E5', timeZone: 'America/Denver', ownerId: 'pat', createdBy: 'pat', previousSeasonId: 'fall',
      memberCount: 8, playerCount: 2, storageBytes: 0, storageQuotaBytes: 500 * 1024 * 1024, storageQuotaCustom: true,
      archivedAt: null, status: 'active',
      photoPath: `groups/${groupId}/avatar/1.jpg`,
      chatTheme: { bubbleColor: '#E53935', background: 'photo', backgroundPath: `groups/${groupId}/theme/2.jpg` },
      // The team's default color scheme (SET-2).
      colorScheme: 'navy',
      // Where new members' notifications start (TEAM-5, NOTIF-3).
      newMemberNotificationLevel: 'none',
      // Dues and the ledger as the admins turned them (TEAM-17).
      duesEnabled: false,
      ledgerEnabled: true,
      // Fees for Dues, as the admins picked (#241).
      duesAsFees: true,
      // Hide past event reminders as the admins turned it (#190).
      hidePastReminders: false,
      // How close to an event a Can't go tells the coaches (#197).
      notGoingAlertHours: 48,
    });
    // The team's own settings, the default reminders among them; the rest default.
    expect(team.settings).toMatchObject({ membersCanInvite: false, allowMaybe: false, defaultReminderOffsets: [60, 1440], filterLanguage: true });
    expect(await fileExists(`groups/${groupId}/avatar/1.jpg`)).toBe(true);
    expect(await fileExists(`groups/${groupId}/theme/2.jpg`)).toBe(true);

    expect(await member(groupId, 'pat')).toMatchObject({ role: 'owner', title: null, playerSummary: null, addedBy: 'pat' });
    expect((await member(groupId, 'pat'))!.coach).toBeUndefined();
    expect(await member(groupId, 'ada')).toMatchObject({ role: 'admin', title: 'Manager' });
    expect(await member(groupId, 'cole')).toMatchObject({ role: 'member', coach: true, title: 'Assistant coach' });
    expect(await member(groupId, 'gia')).toMatchObject({ role: 'admin', title: 'Treasurer', playerSummary: 'Emma #7' });
    // Their own choices for the team carry on.
    expect(await member(groupId, 'sam')).toMatchObject({
      role: 'member', playerSummary: 'Emma #7', notificationLevel: 'important',
      colorScheme: 'navy', avatarColor: 'grape',
    });
    // What they share comes along in its own record (TEAM-10, #45), from
    // the old record or from a membership not moved yet, never on the new
    // membership, which every member reads.
    expect((await member(groupId, 'sam'))!.contactPhone).toBeUndefined();
    const contacts = await byTeam(Collections.memberContacts, groupId);
    expect(contacts.map((c) => c.id).sort()).toEqual([`${groupId}_ada`, `${groupId}_sam`]);
    expect(contacts.find((c) => c.id === `${groupId}_sam`)!.data()).toMatchObject({ uid: 'sam', phone: '555-0100', email: null });
    expect(contacts.find((c) => c.id === `${groupId}_ada`)!.data()).toMatchObject({ uid: 'ada', phone: null, email: 'ada@example.com' });
    expect(await member(groupId, 'lee')).toMatchObject({ playerSummary: '#12', colorScheme: null, avatarColor: null });
    expect((await member(groupId, 'lee'))!.hereFor).toBeUndefined();
    // A play maker (#63) still makes plays; nobody else becomes one.
    expect((await member(groupId, 'lee'))!.playMaker).toBe(true);
    expect((await member(groupId, 'sam'))!.playMaker).toBeUndefined();
    // So does saying they're not here for a player (PLAYER-3): nobody asks again.
    expect(await member(groupId, 'una')).toMatchObject({ role: 'member', title: 'Team parent', playerSummary: null, hereFor: 'nobody' });
    // And being read-only (TEAM-18): a new season doesn't lift it, or put it on anyone.
    expect((await member(groupId, 'una'))!.readOnly).toBe(true);
    expect((await member(groupId, 'sam'))!.readOnly).toBeUndefined();
    expect((await groups().doc(groupId).get()).get('readOnlyCount')).toBe(1);
    expect(await member(groupId, 'pen')).toMatchObject({ pending: true });

    // Active players only, under new IDs, with their links: parents keep answering.
    const players = await byTeam(Collections.players, groupId);
    expect(players.map((p) => p.get('displayName')).sort()).toEqual(['Emma', 'Lee']);
    const emma = seasonCopyId(groupId, 'emma');
    expect((await db().collection(Collections.players).doc(emma).get()).data()).toMatchObject({
      groupId, displayName: 'Emma', jerseyNumber: '7', walkUpSong: 'Thunderstruck', status: 'active', createdBy: 'pat',
    });
    const links = await byTeam(Collections.playerGuardians, groupId);
    expect(links.map((l) => l.id).sort()).toEqual([`${emma}_gia`, `${emma}_sam`, `${seasonCopyId(groupId, 'lee')}_lee`].sort());
    expect((await db().collection(Collections.playerGuardians).doc(`${emma}_sam`).get()).data()).toMatchObject({
      groupId, playerId: emma, uid: 'sam', relation: 'guardian', via: 'admin', addedBy: 'pat',
    });
    expect((await db().collection(Collections.playerDetails).doc(emma).get()).data()).toMatchObject({
      groupId, dateOfBirth: '2011-04-09', notes: 'Inhaler in bag', updatedBy: 'sam',
    });

    // The old team is archived and points to the new one; each chat says so.
    const old = (await groups().doc('fall').get()).data()!;
    expect(old.archivedAt).not.toBeNull();
    expect(old).toMatchObject({ status: 'archived', nextSeasonId: groupId });
    expect((await byTeam(Collections.messages, 'fall')).map((m) => m.get('text'))).toEqual(['Pat started the next season: Thunder Spring']);
    const lines = await byTeam(Collections.messages, groupId);
    expect(lines.map((m) => m.data())).toMatchObject([
      { type: 'system', text: 'Pat started this season from Thunder Fall', systemEvent: { kind: 'newSeason', actorId: 'pat', targetId: 'fall' } },
    ]);

    // Everyone it brought is told, the owner isn't; it's audited.
    const told = await byTeam(Collections.notifications, groupId);
    expect(told.map((n) => n.get('uid')).sort()).toEqual(['ada', 'cole', 'gia', 'lee', 'pen', 'sam', 'una']);
    expect(told[0].data()).toMatchObject({ type: 'addedToTeam', title: 'Thunder Spring', body: "Pat started the new season, and you're on the team", route: `/g/${groupId}/chat` });
    const logs = await db().collection(Collections.auditLogs).where('action', '==', 'startNewSeason').get();
    expect(logs.docs.map((d) => d.data())).toMatchObject([
      { actorId: 'pat', groupId: 'fall', targetId: groupId, after: { name: 'Thunder Spring', members: 8, players: 2, documents: 2, plays: 1, leftOut: 0 } },
    ]);
  });

  it('copies documents into their own folders, quietly, and plays, only when asked', async () => {
    const { groupId } = await start();
    const docs = await byTeam(Collections.groupDocuments, groupId);
    expect(docs.map((d) => d.get('name')).sort()).toEqual(['League site', 'Roster.pdf']);
    const roster = seasonCopyId(groupId, 'd1');
    expect((await db().collection(Collections.groupDocuments).doc(roster).get()).data()).toMatchObject({
      kind: 'file', path: `groups/${groupId}/documents/${roster}/Roster.pdf`, pinned: true, notifyTeam: false, uploaderName: 'ada',
      createdAt: Timestamp.fromMillis(1_700_000_000_000),
    });
    expect(await fileExists(`groups/${groupId}/documents/${roster}/Roster.pdf`)).toBe(true);
    expect((await db().collection(Collections.groupDocuments).doc(seasonCopyId(groupId, 'd2')).get()).data()).toMatchObject({
      kind: 'link', url: 'https://league.example.com', notifyTeam: false,
    });
    expect((await byTeam(Collections.plays, groupId)).map((p) => p.get('title'))).toEqual(['Corner kick']);

    // Without them, a fresh team.
    await groups().doc('fall').update({ archivedAt: null, status: 'active' });
    const second = await start({ name: 'Thunder Summer', documents: false, plays: false });
    expect(await byTeam(Collections.groupDocuments, second.groupId)).toHaveLength(0);
    expect(await byTeam(Collections.plays, second.groupId)).toHaveLength(0);
  });

  it('carries the ledger balance over only when asked, and treasurers who come keep their level (#182)', async () => {
    const lines = db().collection(Collections.ledgerEntries);
    const line = (direction: string, amountCents: number, extra: object = {}) => ({
      groupId: 'fall', direction, amountCents, occurredOn: '2026-11-01', title: 'x', note: '', category: 'other', party: '',
      method: null, receipts: [], source: 'manual', removedAt: null, removedBy: null, createdBy: 'pat', ...extra,
    });
    await lines.doc('in').set(line('moneyIn', 30000));
    await lines.doc('out').set(line('moneyOut', 12550));
    await lines.doc('gone').set(line('moneyOut', 9999, { removedAt: Timestamp.now(), removedBy: 'pat' }));
    const access = db().collection(Collections.ledgerAccess);
    await access.doc('fall_gia').set({ groupId: 'fall', uid: 'gia', level: 'readWrite', grantedBy: 'pat' });
    await access.doc('fall_una').set({ groupId: 'fall', uid: 'una', level: 'read', grantedBy: 'pat' });
    // Dues Admins who come stay Dues Admins (DUES-6).
    const duesAdmins = db().collection(Collections.duesAdmins);
    await duesAdmins.doc('fall_gia').set({ groupId: 'fall', uid: 'gia', grantedBy: 'pat' });
    await duesAdmins.doc('fall_una').set({ groupId: 'fall', uid: 'una', grantedBy: 'pat' });

    // Without the members, una stays behind; gia, staff, comes as a Read and write treasurer.
    const { groupId } = await start({ ledgerBalance: true, members: false });
    const first = await byTeam(Collections.ledgerEntries, groupId);
    expect(first.map((d) => d.data())).toEqual([
      expect.objectContaining({
        direction: 'moneyIn', amountCents: 17450, category: 'startingBalance', title: 'Starting balance', source: 'manual',
        removedAt: null, createdBy: 'pat', receipts: [],
      }),
    ]);
    expect((await byTeam(Collections.ledgerAccess, groupId)).map((d) => [d.get('uid'), d.get('level')])).toEqual([['gia', 'readWrite']]);
    expect((await byTeam(Collections.duesAdmins, groupId)).map((d) => d.get('uid'))).toEqual(['gia']);

    // Not asked (an older app leaves it out): no line.
    await groups().doc('fall').update({ archivedAt: null, status: 'active' });
    const second = await start({ name: 'Thunder Summer' });
    expect(await byTeam(Collections.ledgerEntries, second.groupId)).toHaveLength(0);
    expect((await byTeam(Collections.ledgerAccess, second.groupId)).map((d) => d.get('uid')).sort()).toEqual(['gia', 'una']);
    expect((await byTeam(Collections.duesAdmins, second.groupId)).map((d) => d.get('uid')).sort()).toEqual(['gia', 'una']);
  });

  it('leaves the staff behind when asked: a coach who is a parent comes as a parent', async () => {
    const { groupId } = await start({ staff: false, members: false });
    const uids = (await byTeam(Collections.groupMembers, groupId)).map((m) => m.get('uid')).sort();
    expect(uids).toEqual(['gia', 'lee', 'pat', 'sam']);
    expect(await member(groupId, 'gia')).toMatchObject({ role: 'member', title: null, playerSummary: 'Emma #7' });
    expect((await groups().doc(groupId).get()).get('memberCount')).toBe(4);
  });

  it('without the players, their parents stay behind, and nobody shows a player', async () => {
    const { groupId } = await start({ players: false });
    const uids = (await byTeam(Collections.groupMembers, groupId)).map((m) => m.get('uid')).sort();
    expect(uids).toEqual(['ada', 'cole', 'gia', 'pat', 'pen', 'una']);
    expect(await member(groupId, 'gia')).toMatchObject({ role: 'admin', playerSummary: null });
    expect(await byTeam(Collections.players, groupId)).toHaveLength(0);
    expect(await byTeam(Collections.playerDetails, groupId)).toHaveLength(0);
    expect((await groups().doc(groupId).get()).get('playerCount')).toBe(0);
  });

  it('leaves out someone on 100 teams, and their links, and says how many (TEAM-2)', async () => {
    await onTeams('sam', Limits.groupsPerUserMax);
    const { groupId, leftOut } = await start();
    expect(leftOut).toBe(1);
    expect(await member(groupId, 'sam')).toBeUndefined();
    expect((await byTeam(Collections.playerGuardians, groupId)).map((l) => l.get('uid')).sort()).toEqual(['gia', 'lee']);
  });

  it('carries Coaches RSVP too when the old team has it on, on from the new season\'s first day (#199)', async () => {
    // Off, or never set: the new season starts without it, and without a time.
    const plain = (await groups().doc((await start()).groupId).get()).data()!;
    expect(plain).not.toHaveProperty('coachesRsvp');
    expect(plain).not.toHaveProperty('coachesRsvpSince');
    const longAgo = Timestamp.fromMillis(Date.now() - 90 * 86_400_000);
    // Each start archives the old team; it's opened again for the next.
    await groups().doc('fall').update({ archivedAt: null, status: 'active', coachesRsvp: false, coachesRsvpSince: longAgo });
    const off = (await groups().doc((await start({ name: 'Thunder Summer' })).groupId).get()).data()!;
    expect(off).not.toHaveProperty('coachesRsvp');
    expect(off).not.toHaveProperty('coachesRsvpSince');
    // On: copied, with its own time, since its events are new.
    await groups().doc('fall').update({ archivedAt: null, status: 'active', coachesRsvp: true });
    const before = Date.now();
    const made = (await groups().doc((await start({ name: 'Thunder Winter' })).groupId).get()).data()!;
    expect(made.coachesRsvp).toBe(true);
    expect(made.coachesRsvpSince).toBeInstanceOf(Timestamp);
    expect((made.coachesRsvpSince as Timestamp).toMillis()).toBeGreaterThanOrEqual(before - 5000);
    // The old team keeps its own.
    expect(((await groups().doc('fall').get()).get('coachesRsvpSince') as Timestamp).toMillis()).toBe(longAgo.toMillis());
  });

  it('a special edition color scheme that is on stays on for the new season, with the picks made over it (#200)', async () => {
    // None on: the new season has none.
    const plain = (await groups().doc((await start()).groupId).get()).data()!;
    expect(plain).not.toHaveProperty('specialScheme');
    // On, with sam's pick made over it and lee's from before it.
    const since = Timestamp.fromMillis(Date.UTC(2026, 11, 20, 15, 0, 0, 123));
    const special = { scheme: 'uglysweatergreen', since, by: 'root' };
    await groups().doc('fall').update({ archivedAt: null, status: 'active', specialScheme: special });
    await db().collection(Collections.groupMembers).doc('fall_sam').update({ colorSchemeOver: since.toMillis() });
    await db().collection(Collections.groupMembers).doc('fall_lee').update({ colorScheme: 'dark' });
    const { groupId } = await start({ name: 'Thunder Summer' });
    const made = (await groups().doc(groupId).get()).data()!;
    // As it was turned on, so the picks made over it still name it.
    expect(made.specialScheme).toEqual(special);
    expect(made.colorScheme).toBe('navy');
    expect(await member(groupId, 'sam')).toMatchObject({ colorScheme: 'navy', colorSchemeOver: since.toMillis() });
    expect(await member(groupId, 'lee')).toMatchObject({ colorScheme: 'dark' });
    expect(await member(groupId, 'lee')).not.toHaveProperty('colorSchemeOver');
    // The old team keeps its own.
    expect((await groups().doc('fall').get()).get('specialScheme')).toEqual(special);
    // Something that isn't one of the special edition schemes isn't carried.
    await groups().doc('fall').update({ archivedAt: null, status: 'active', specialScheme: { scheme: 'navy', since, by: 'root' } });
    const odd = (await groups().doc((await start({ name: 'Thunder Winter' })).groupId).get()).data()!;
    expect(odd).not.toHaveProperty('specialScheme');
  });

  it('the plan carries on, and Pester mode as its admins set it, on only where the plan still has it (#201, #202)', async () => {
    // Free, never set: neither is there.
    const plain = (await groups().doc((await start()).groupId).get()).data()!;
    expect(plain).not.toHaveProperty('plan');
    expect(plain).not.toHaveProperty('pesterMode');
    expect(plain).not.toHaveProperty('pesterDays');
    // Premium with Pester mode on and its own times.
    await groups().doc('fall').update({
      archivedAt: null, status: 'active', plan: 'premium', pesterMode: true, pesterDays: 5, pesterHours: 2,
    });
    const made = (await groups().doc((await start({ name: 'Thunder Summer' })).groupId).get()).data()!;
    expect(made).toMatchObject({ plan: 'premium', pesterMode: true, pesterDays: 5, pesterHours: 2 });
    // On Pro, with Pester mode left on and a time that isn't a choice: off, and the default.
    await groups().doc('fall').update({ archivedAt: null, status: 'active', plan: 'pro', pesterDays: 4 });
    const pro = (await groups().doc((await start({ name: 'Thunder Winter' })).groupId).get()).data()!;
    expect(pro).toMatchObject({ plan: 'pro', pesterMode: false, pesterDays: 3, pesterHours: 2 });
  });

  it('follows the kill switches: none while team creation is off, and closed to uploads while they are (#206)', async () => {
    const config = db().collection(Collections.config).doc('app');
    await config.set({ killSwitches: { teamCreation: { since: Timestamp.now(), by: 'root' } } });
    await expect(start()).rejects.toMatchObject({ code: 'permission-denied', message: 'group-creation-off' });
    await config.set({ killSwitches: { uploads: { since: Timestamp.now(), by: 'root' } } });
    // The old team was made before the switch went on: the new one is
    // marked anyway.
    expect((await groups().doc('fall').get()).data()).not.toHaveProperty('uploadsOff');
    const { groupId } = await start();
    expect((await groups().doc(groupId).get()).get('uploadsOff')).toBe(true);
    await config.set({});
    await groups().doc('fall').update({ archivedAt: null, status: 'active' });
    const open = (await groups().doc((await start({ name: 'Thunder Summer' })).groupId).get()).data()!;
    expect(open).not.toHaveProperty('uploadsOff');
  });

  it('a group brings no players or plays, even when asked (TEAM-14)', async () => {
    await groups().doc('fall').update({
      kind: 'group', sport: 'other', colorScheme: FieldValue.delete(), newMemberNotificationLevel: FieldValue.delete(),
      duesEnabled: FieldValue.delete(), ledgerEnabled: FieldValue.delete(), hidePastReminders: FieldValue.delete(),
      notGoingAlertHours: FieldValue.delete(), duesAsFees: FieldValue.delete(),
    });
    const { groupId } = await start();
    const made = (await groups().doc(groupId).get()).data()!;
    expect(made).toMatchObject({ kind: 'group', sport: 'other', playerCount: 0 });
    // With no default color scheme set, none is made up (SET-2), nor a
    // level for new members (TEAM-5).
    expect(made).not.toHaveProperty('colorScheme');
    expect(made).not.toHaveProperty('newMemberNotificationLevel');
    // Nor Dues or the ledger turned either way (TEAM-17): the defaults.
    expect(made).not.toHaveProperty('duesEnabled');
    expect(made).not.toHaveProperty('ledgerEnabled');
    expect(made).not.toHaveProperty('duesAsFees');
    expect(made).not.toHaveProperty('hidePastReminders');
    expect(made).not.toHaveProperty('notGoingAlertHours');
    // Nor Coaches RSVP too, which a group never has (#199).
    expect(made).not.toHaveProperty('coachesRsvp');
    expect(made).not.toHaveProperty('coachesRsvpSince');
    expect(await byTeam(Collections.players, groupId)).toHaveLength(0);
    expect(await byTeam(Collections.plays, groupId)).toHaveLength(0);
    // Its parents are just members.
    expect((await byTeam(Collections.groupMembers, groupId)).map((m) => m.get('uid')).sort()).toEqual(
      ['ada', 'cole', 'gia', 'lee', 'pat', 'pen', 'sam', 'una'],
    );
  });

  it('is only for the owner, on an open team, held to the checks for a new team', async () => {
    await expect(start({}, 'ada')).rejects.toMatchObject({ code: 'permission-denied' });
    // A super admin isn't the owner: the new team would be theirs.
    await expect(run(teams.startNewSeason, 'root', { groupId: 'fall', name: 'X', ...ALL }, { superAdmin: true, email_verified: true }))
      .rejects.toMatchObject({ code: 'permission-denied' });
    await expect(start({ name: ' ' })).rejects.toMatchObject({ code: 'invalid-argument' });
    await onTeams('pat', Limits.groupsPerUserMax);
    await expect(start()).rejects.toMatchObject({ code: 'failed-precondition', message: 'too-many-teams' });
    await groups().doc('fall').update({ archivedAt: Timestamp.now() });
    await expect(start()).rejects.toMatchObject({ code: 'failed-precondition', message: 'team-archived' });
    expect((await groups().where('previousSeasonId', '==', 'fall').get()).size).toBe(0);
  });

  it('a retry finishes an attempt that stopped partway, and gets back the team of one that finished', async () => {
    const requestId = 'season-attempt-1';
    const groupId = teamIdFor('pat', requestId);
    // The first attempt copied the team and stopped before archiving.
    await copyTeamForSeason('fall', groupId, 'pat', 'Thunder Spring', ALL, plansOf(undefined), 200);
    await db().collection(Collections.groupMembers).doc('fall_una').delete();
    expect((await start({ requestId })).groupId).toBe(groupId);
    const old = (await groups().doc('fall').get()).data()!;
    expect(old).toMatchObject({ status: 'archived', nextSeasonId: groupId });
    // Una left meanwhile; the count is of who's there.
    expect((await groups().doc(groupId).get()).get('memberCount')).toBe(8);
    expect((await byTeam(Collections.players, groupId)).length).toBe(2);

    expect(await start({ requestId })).toEqual({ groupId, leftOut: 0 });
    expect(await byTeam(Collections.messages, groupId)).toHaveLength(1);
    expect(await byTeam(Collections.messages, 'fall')).toHaveLength(1);
    expect((await db().collection(Collections.auditLogs).where('action', '==', 'startNewSeason').get()).size).toBe(1);
    // A new attempt can't reuse it for something else.
    await expect(run(teams.startNewSeason, 'pat', { groupId: 'other', name: 'X', ...ALL, requestId })).rejects.toMatchObject({ code: 'invalid-argument' });
  });
});
