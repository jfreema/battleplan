// The §3 permission matrix on the server: callables refuse changes on a
// suspended team (to everyone on it) and an archived one (read-only,
// TEAM-9), the way the rules do; the 100-team limit on every path that
// adds a membership (TEAM-2); player links leaving with the person
// (TEAM-8); adding players and guardians (PLAYER-1, PLAYER-5); claims and
// pending players (PLAYER-3, PLAYER-4); and the
// team link's options and revoke (INV-2, §3), and its preview (INV-5).
// Runs against the Auth, Firestore, and Storage emulators with email and
// FCM faked:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { onUserUpdated } from '../../src/accounts/triggers.js';
import { deleteMessage } from '../../src/chat/handlers.js';
import type { Email } from '../../src/email/service.js';
import * as invites from '../../src/invites/handlers.js';
import { inviteOp } from '../ops.js';
import { createEmailInvite, previewInvite } from '../../src/invites/service.js';
import * as players from '../../src/players/handlers.js';
import * as service from '../../src/players/service.js';
import { resolveReport } from '../../src/safety/handlers.js';
import { auth, db, storage } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import * as teams from '../../src/teams/handlers.js';
import { finishTeamDeletions, setMemberRole, sweepOrphanTeamFiles } from '../../src/teams/service.js';

// Emails to an address in `fail` don't send, as past the day's limit.
const mail = vi.hoisted(() => ({ sent: [] as Email[], fail: new Set<string>() }));
vi.mock('../../src/email/service.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/email/service.js')>()),
  sendEmail: async (email: Email) => {
    if (mail.fail.has(email.to)) return false;
    mail.sent.push(email);
    return true;
  },
}));
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({ sendEach: async () => ({ responses: [], successCount: 0, failureCount: 0 }) }),
}));

const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
const VERIFIED = { email_verified: true };
const ROOT = { superAdmin: true, email_verified: true };

type Callable = { run: (request: never) => Promise<unknown> };
const run = <T = Record<string, unknown>>(fn: Callable, uid: string, data: object = {}, token: object = VERIFIED) =>
  fn.run({ data, auth: { uid, token }, rawRequest: { ip: '1.2.3.4' } } as never) as Promise<T>;

const groups = () => db().collection(Collections.groups);
const members = () => db().collection(Collections.groupMembers);
const isMember = async (g: string, uid: string) => (await members().doc(`${g}_${uid}`).get()).exists;

async function person(uid: string, name: string): Promise<void> {
  const email = `${uid}@example.com`;
  await auth().createUser({ uid, email, displayName: name, emailVerified: true });
  await db().collection(Collections.users).doc(uid).set({
    displayName: name, displayNameLower: name.toLowerCase(), email, emailLower: email, photoPath: null, status: 'active',
  });
}

async function team(id: string, extra: object = {}): Promise<void> {
  await groups().doc(id).set({
    name: id, nameLower: id, sport: 'soccer', kind: 'team', ownerId: 'pat', memberCount: 3, playerCount: 1,
    color: null, photoPath: null, archivedAt: null, suspendedAt: null, settings: { membersCanInvite: true },
    createdAt: Timestamp.now(), ...extra,
  });
  for (const [uid, role] of [['pat', 'owner'], ['ada', 'admin'], ['sam', 'member']]) {
    await members().doc(`${id}_${uid}`).set({ groupId: id, uid, role, displayName: uid, photoPath: null });
  }
  await db().collection(Collections.players).doc(`${id}-p1`).set({ groupId: id, displayName: 'Emma' });
}

async function guardian(groupId: string, playerId: string, uid: string): Promise<void> {
  await db().collection(Collections.playerGuardians).doc(`${playerId}_${uid}`).set({ groupId, playerId, uid });
}

/** Puts [uid] on [count] other teams. */
async function onTeams(uid: string, count: number): Promise<void> {
  const batch = db().batch();
  for (let i = 0; i < count; i++) batch.set(members().doc(`other${i}_${uid}`), { groupId: `other${i}`, uid, role: 'member' });
  await batch.commit();
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Run with npm run emulators:test');
  }
});

// open, suspended and archived: pat owns each, ada is an admin, sam a
// member. root is a super admin on none of them.
beforeEach(async () => {
  const clear = async (url: string) => expect((await fetch(url, { method: 'DELETE' })).ok).toBe(true);
  await clear(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`);
  await clear(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${project()}/accounts`);
  mail.sent.length = 0;
  mail.fail.clear();
  for (const [uid, name] of [['pat', 'Pat Owner'], ['ada', 'Ada Admin'], ['sam', 'Sam Rivera'], ['lee', 'Lee Kim'], ['root', 'Root']]) {
    await person(uid, name);
  }
  await team('open');
  await team('suspended', { suspendedAt: Timestamp.now() });
  await team('archived', { archivedAt: Timestamp.now() });
  // Archived from the Super Admin Panel (#203), which hides it.
  await team('hidden', { hiddenAt: Timestamp.now() });
});

describe('a suspended team takes no changes from anyone on it (§3)', () => {
  const calls: [string, Callable, (g: string) => object][] = [
    ['updateGroupMember', teams.updateGroupMember, (g) => ({ groupId: g, uid: 'sam', role: 'admin' })],
    ['removeMember', teams.removeMember, (g) => ({ groupId: g, uid: 'sam' })],
    ['addMemberByEmail', teams.addMemberByEmail, (g) => ({ groupId: g, entries: [{ email: 'new@example.com' }] })],
    ['resendSetupEmail', teams.resendSetupEmail, (g) => ({ groupId: g, uid: 'sam' })],
    ['memberAccountContact', teams.memberAccountContact, (g) => ({ groupId: g, uid: 'sam' })],
    ['transferOwnership', teams.transferOwnership, (g) => ({ groupId: g, uid: 'ada' })],
    ['archiveGroup', teams.archiveGroup, (g) => ({ groupId: g, archived: true })],
    ['setTeamSpecialScheme', teams.setTeamSpecialScheme, (g) => ({ groupId: g, scheme: null })],
    ['deleteGroup', teams.deleteGroup, (g) => ({ groupId: g, confirmName: g })],
    ['getTeamInvite', inviteOp('getTeamInvite'), (g) => ({ groupId: g })],
    ['resetGroupInvite', inviteOp('resetGroupInvite'), (g) => ({ groupId: g })],
    ['addPlayers', players.addPlayers, (g) => ({ groupId: g, players: [{ name: 'Leo', guardians: [] }] })],
    ['inviteGuardian', players.inviteGuardian, (g) => ({ groupId: g, playerId: `${g}-p1`, email: 'x@example.com' })],
    ['claimPlayer', players.claimPlayer, (g) => ({ playerId: `${g}-p1`, relation: 'self' })],
    ['proposePlayer', players.proposePlayer, (g) => ({ groupId: g, displayName: 'Leo', relation: 'guardian' })],
    ['resolvePlayerClaim', players.resolvePlayerClaim, (g) => ({ playerId: `${g}-p1`, uid: 'sam', approve: true })],
    ['resolvePendingPlayer', players.resolvePendingPlayer, (g) => ({ playerId: `${g}-p1`, approve: true })],
    ['setGuardianTitle', players.setGuardianTitle, (g) => ({ playerId: `${g}-p1`, title: 'parent' })],
  ];

  for (const [name, fn, data] of calls) {
    it(`refuses ${name} for the owner`, async () => {
      await expect(run(fn, 'pat', data('suspended'))).rejects.toMatchObject({ code: 'permission-denied', message: 'team-suspended' });
    });
    // As does a team a super admin archived from the panel (#203), even
    // one that's suspended too.
    it(`refuses ${name} for the owner of a team archived from the panel`, async () => {
      await expect(run(fn, 'pat', data('hidden'))).rejects.toMatchObject({ code: 'permission-denied', message: 'team-hidden' });
    });
  }

  it('refuses deleting a message, even your own, and resolving a report', async () => {
    await db().collection(Collections.messages).doc('m1').set({ groupId: 'suspended', authorId: 'sam', type: 'text' });
    await db().collection(Collections.reports).doc('r1').set({ groupId: 'suspended', status: 'open' });
    await expect(run(deleteMessage, 'sam', { messageId: 'm1' })).rejects.toMatchObject({ message: 'team-suspended' });
    await expect(run(resolveReport, 'pat', { reportId: 'r1', outcome: 'dismissed' })).rejects
      .toMatchObject({ message: 'team-suspended' });
    expect((await db().collection(Collections.messages).doc('m1').get()).exists).toBe(true);
  });

  it('still lets a super admin act on it', async () => {
    await run(teams.removeMember, 'root', { groupId: 'suspended', uid: 'sam' }, ROOT);
    expect(await isMember('suspended', 'sam')).toBe(false);
    await run(teams.removeMember, 'root', { groupId: 'hidden', uid: 'sam' }, ROOT);
    expect(await isMember('hidden', 'sam')).toBe(false);
  });
});

describe('a basic group has no players or guardians (TEAM-14)', () => {
  beforeEach(async () => {
    await team('club', { kind: 'group', sport: 'other', playerCount: 0 });
    await db().collection(Collections.players).doc('club-p1').delete();
  });

  it('refuses adding, claiming, and proposing players, and guardians', async () => {
    const refused = { code: 'failed-precondition', message: 'no-players' };
    await expect(run(players.addPlayers, 'pat', { groupId: 'club', players: [{ name: 'Leo', guardians: [] }] })).rejects
      .toMatchObject(refused);
    await expect(run(players.proposePlayer, 'sam', { groupId: 'club', displayName: 'Leo', relation: 'guardian' })).rejects
      .toMatchObject(refused);
    await expect(run(players.addPlayers, 'root', { groupId: 'club', players: [{ name: 'Leo', guardians: [] }] }, ROOT))
      .rejects.toMatchObject(refused);
    expect((await db().collection(Collections.players).where('groupId', '==', 'club').get()).empty).toBe(true);
  });

  it('has no coaches: an older app asking makes no change', async () => {
    await run(teams.updateGroupMember, 'pat', { groupId: 'club', uid: 'sam', coach: true });
    expect((await members().doc('club_sam').get()).get('coach')).toBeUndefined();
    // Nor play makers (#63): a basic group has no plays.
    await run(teams.updateGroupMember, 'pat', { groupId: 'club', uid: 'sam', playMaker: true });
    expect((await members().doc('club_sam').get()).get('playMaker')).toBeUndefined();
    // Its title still changes.
    await run(teams.updateGroupMember, 'pat', { groupId: 'club', uid: 'sam', title: 'Treasurer' });
    expect((await members().doc('club_sam').get()).get('title')).toBe('Treasurer');
  });

  it('its owner makes it a team, with a sport: one way, said in the chat, and audited', async () => {
    await members().doc('club_pat').update({ coach: false });
    await expect(run(teams.convertToTeam, 'ada', { groupId: 'club', sport: 'soccer' })).rejects
      .toMatchObject({ code: 'permission-denied' });
    await expect(run(teams.convertToTeam, 'pat', { groupId: 'club', sport: 'chess' })).rejects
      .toMatchObject({ code: 'invalid-argument' });
    await run(teams.convertToTeam, 'pat', { groupId: 'club', sport: 'soccer' });
    const club = await groups().doc('club').get();
    expect(club.get('kind')).toBe('team');
    expect(club.get('sport')).toBe('soccer');
    // The owner coaches now, as a team's does by default.
    expect((await members().doc('club_pat').get()).get('coach')).toBeUndefined();
    const lines = await db().collection(Collections.messages).where('groupId', '==', 'club').get();
    expect(lines.docs.map((d) => d.get('text'))).toContain('Pat Owner made this group a team');
    const audits = await db().collection(Collections.auditLogs).where('action', '==', 'convertToTeam').get();
    expect(audits.docs[0]?.get('after')).toEqual({ kind: 'team', sport: 'soccer' });
    // Now it takes players; and a team can't be made a team again.
    await run(players.addPlayers, 'pat', { groupId: 'club', players: [{ name: 'Leo', guardians: [] }] });
    await expect(run(teams.convertToTeam, 'pat', { groupId: 'club', sport: 'soccer' })).rejects
      .toMatchObject({ code: 'failed-precondition', message: 'not-a-group' });
    await expect(run(teams.convertToTeam, 'pat', { groupId: 'open', sport: 'soccer' })).rejects
      .toMatchObject({ message: 'not-a-group' });
  });

  it('a super admin can make one a team; an archived one waits to be restored', async () => {
    await run(teams.convertToTeam, 'root', { groupId: 'club', sport: 'baseball' }, ROOT);
    expect((await groups().doc('club').get()).get('kind')).toBe('team');
    await team('closed', { kind: 'group', sport: 'other', archivedAt: Timestamp.now() });
    await expect(run(teams.convertToTeam, 'pat', { groupId: 'closed', sport: 'soccer' })).rejects
      .toMatchObject({ message: 'team-archived' });
  });

  it("an invite's preview says it's a group", async () => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'pat', { groupId: 'club' });
    expect(await previewInvite(link.code)).toMatchObject({ name: 'club', kind: 'group' });
  });
});

describe('an archived team is read-only (TEAM-9)', () => {
  it('refuses roster and invite changes, even from a super admin', async () => {
    for (const [fn, data] of [
      [teams.updateGroupMember, { groupId: 'archived', uid: 'sam', title: 'Coach' }],
      [teams.removeMember, { groupId: 'archived', uid: 'sam' }],
      [teams.transferOwnership, { groupId: 'archived', uid: 'ada' }],
      [inviteOp('getTeamInvite'), { groupId: 'archived' }],
      [players.inviteGuardian, { groupId: 'archived', playerId: 'archived-p1', email: 'x@example.com' }],
      [players.setGuardianTitle, { playerId: 'archived-p1', title: 'parent' }],
    ] as [Callable, object][]) {
      await expect(run(fn, 'pat', data)).rejects.toMatchObject({ code: 'failed-precondition', message: 'team-archived' });
      await expect(run(fn, 'root', data, ROOT)).rejects.toMatchObject({ message: 'team-archived' });
    }
    expect(await isMember('archived', 'sam')).toBe(true);
  });

  it('can still be restored, deleted, and left', async () => {
    await run(teams.leaveGroup, 'sam', { groupId: 'archived' });
    expect(await isMember('archived', 'sam')).toBe(false);
    await run(teams.archiveGroup, 'pat', { groupId: 'archived', archived: false });
    expect((await groups().doc('archived').get()).get('archivedAt')).toBeNull();
  });

  it('lets a super admin, not a team admin, moderate it', async () => {
    await db().collection(Collections.messages).doc('m1').set({ groupId: 'archived', authorId: 'sam', type: 'text', attachments: [] });
    await expect(run(deleteMessage, 'pat', { messageId: 'm1' })).rejects.toMatchObject({ message: 'team-archived' });
    await run(deleteMessage, 'root', { messageId: 'm1' }, ROOT);
  });

  it('works as before on an open team', async () => {
    await run(teams.updateGroupMember, 'ada', { groupId: 'open', uid: 'sam', title: 'Coach' });
    expect((await members().doc('open_sam').get()).get('title')).toBe('Coach');
  });
});

describe('play makers (BOARD-4, #63)', () => {
  it("an admin makes a member one and takes it back, audited; members can't", async () => {
    await run(teams.updateGroupMember, 'ada', { groupId: 'open', uid: 'sam', playMaker: true });
    expect((await members().doc('open_sam').get()).get('playMaker')).toBe(true);
    const audits = await db().collection(Collections.auditLogs).where('action', '==', 'updateGroupMember').get();
    expect(audits.docs[0]?.get('after')).toEqual({ playMaker: true });
    expect(audits.docs[0]?.get('before')).toMatchObject({ playMaker: null });
    await expect(run(teams.updateGroupMember, 'sam', { groupId: 'open', uid: 'ada', playMaker: false })).rejects
      .toMatchObject({ code: 'permission-denied' });
    await run(teams.updateGroupMember, 'pat', { groupId: 'open', uid: 'sam', playMaker: false });
    expect((await members().doc('open_sam').get()).get('playMaker')).toBe(false);
  });
});

describe('the 100-team limit on every way in (TEAM-2)', () => {
  it('skips someone on 100 teams when adding by email, and lists who was added', async () => {
    await onTeams('lee', Limits.groupsPerUserMax);
    const result = await run(teams.addMemberByEmail, 'pat', {
      groupId: 'open',
      entries: [{ email: 'lee@example.com' }, { name: 'Nia Park', email: 'nia@example.com' }],
    });
    expect(result.problems).toEqual(['lee@example.com (too-many-teams)']);
    expect(result.invitedPeople).toEqual([{ name: 'Nia Park', email: 'nia@example.com' }]);
    expect(await isMember('open', 'lee')).toBe(false);
  });

  it('lists people who already had an account as added', async () => {
    const result = await run(teams.addMemberByEmail, 'pat', { groupId: 'open', entries: [{ email: 'lee@example.com' }] });
    expect(result.addedPeople).toEqual([{ name: 'Lee Kim', email: 'lee@example.com' }]);
  });

  it('refuses a guardian on 100 teams, from addPlayers and inviteGuardian', async () => {
    await onTeams('lee', Limits.groupsPerUserMax);
    const result = await run(players.addPlayers, 'pat', {
      groupId: 'open',
      players: [{ name: 'Leo', guardians: [{ email: 'lee@example.com' }] }],
    });
    expect(result.problems).toEqual(['Leo: lee@example.com (too-many-teams)']);
    await expect(run(players.inviteGuardian, 'pat', { groupId: 'open', playerId: 'open-p1', email: 'lee@example.com' }))
      .rejects.toMatchObject({ message: 'too-many-teams' });
    expect(await isMember('open', 'lee')).toBe(false);
  });
});

describe('deleting a team finishes, even when it stops partway (TEAM-9)', () => {
  const file = (path: string) => storage().bucket().file(path);
  const audits = async () => (await db().collection(Collections.auditLogs).where('action', '==', 'deleteGroup').get()).size;

  it('deletes its files before its memberships, and everything', async () => {
    await file('groups/open/logo.jpg').save(Buffer.from('logo'));
    const contact = db().collection(Collections.memberContacts).doc('open_sam');
    await contact.set({ groupId: 'open', uid: 'sam', phone: '555 0100', email: null });
    await run(teams.deleteGroup, 'pat', { groupId: 'open', confirmName: 'open' });
    expect((await groups().doc('open').get()).exists).toBe(false);
    // What members shared with it too (TEAM-10, #45).
    expect((await contact.get()).exists).toBe(false);
    expect(await isMember('open', 'pat')).toBe(false);
    expect((await file('groups/open/logo.jpg').exists())[0]).toBe(false);
    expect(await audits()).toBe(1);
  });

  it('whoever started it can try again after their membership went, without a second audit', async () => {
    // It stopped after the memberships, before the team.
    await groups().doc('open').update({ deletingAt: Timestamp.now(), deletingBy: 'pat' });
    await members().doc('open_pat').delete();
    await expect(run(teams.deleteGroup, 'sam', { groupId: 'open', confirmName: 'open' })).rejects.toMatchObject({
      code: 'permission-denied',
    });
    await run(teams.deleteGroup, 'pat', { groupId: 'open', confirmName: 'open' });
    expect((await groups().doc('open').get()).exists).toBe(false);
    expect(await audits()).toBe(0);
  });

  it('the hourly job finishes deletes marked more than 15 minutes ago', async () => {
    const now = Date.now();
    await groups().doc('open').update({ deletingAt: Timestamp.fromMillis(now - 20 * 60_000), deletingBy: 'pat' });
    await groups().doc('archived').update({ deletingAt: Timestamp.fromMillis(now - 5 * 60_000), deletingBy: 'pat' });
    expect(await finishTeamDeletions(now)).toBe(1);
    expect((await groups().doc('open').get()).exists).toBe(false);
    expect(await isMember('open', 'sam')).toBe(false);
    // Still running, maybe: left for the next run.
    expect((await groups().doc('archived').get()).exists).toBe(true);
  });

  it('the weekly sweep deletes files whose team is gone, and keeps the rest', async () => {
    await file('groups/ghost/messages/m1/0.jpg').save(Buffer.from('x'));
    await file('groups/open/logo.jpg').save(Buffer.from('logo'));
    expect(await sweepOrphanTeamFiles()).toContain('ghost');
    expect((await file('groups/ghost/messages/m1/0.jpg').exists())[0]).toBe(false);
    expect((await file('groups/open/logo.jpg').exists())[0]).toBe(true);
  });
});

describe("setup emails that don't send (AUTH-6), as past the day's email limit", () => {
  it('adds them all the same, and lists them for the results screen', async () => {
    mail.fail.add('nia@example.com');
    const result = await run<{ invited: number; emailFailed: string[] }>(teams.addMemberByEmail, 'pat', {
      groupId: 'open',
      entries: [{ email: 'Nia@example.com' }, { email: 'omar@example.com' }],
    });
    expect(result.invited).toBe(2);
    expect(result.emailFailed).toEqual(['nia@example.com']);
    expect(mail.sent.map((e) => e.to)).toEqual(['omar@example.com']);
  });

  it('from addPlayers and inviteGuardian too', async () => {
    mail.fail.add('nia@example.com');
    const result = await run<{ emailFailed: string[] }>(players.addPlayers, 'pat', {
      groupId: 'open',
      players: [{ name: 'Leo', guardians: [{ email: 'nia@example.com' }, { email: 'omar@example.com' }] }],
    });
    expect(result.emailFailed).toEqual(['nia@example.com']);
    mail.fail.add('zoe@example.com');
    const data = { groupId: 'open', playerId: 'open-p1' };
    expect(await run(players.inviteGuardian, 'pat', { ...data, email: 'zoe@example.com' })).toMatchObject({
      invited: true,
      emailFailed: true,
    });
    expect(await run(players.inviteGuardian, 'pat', { ...data, email: 'kai@example.com' })).toMatchObject({
      invited: true,
      emailFailed: false,
    });
  });

  it("logs why when Firebase Auth won't make the link (2026-11-15)", async () => {
    const warn = vi.spyOn(logger, 'warn');
    const refused = Object.assign(new Error('Exceeded daily quota for email sign-in.'), { code: 'auth/quota-exceeded' });
    const link = vi.spyOn(auth(), 'generateSignInWithEmailLink').mockRejectedValueOnce(refused);
    try {
      const result = await run<{ invited: number; emailFailed: string[] }>(teams.addMemberByEmail, 'pat', {
        groupId: 'open',
        entries: [{ email: 'nia@example.com' }],
      });
      expect([result.invited, result.emailFailed]).toEqual([1, ['nia@example.com']]);
      expect(warn).toHaveBeenCalledWith('setup_link_failed', {
        code: 'auth/quota-exceeded',
        message: 'Exceeded daily quota for email sign-in.',
      });
      expect(JSON.stringify(warn.mock.calls)).not.toContain('nia@example.com');
      expect(mail.sent).toEqual([]);
    } finally {
      warn.mockRestore();
      link.mockRestore();
    }
  });

  it('a resend that does not send says so', async () => {
    await run(teams.addMemberByEmail, 'pat', { groupId: 'open', entries: [{ email: 'nia@example.com' }] });
    const uid = (await auth().getUserByEmail('nia@example.com')).uid;
    mail.fail.add('nia@example.com');
    await expect(run(teams.resendSetupEmail, 'pat', { groupId: 'open', uid })).rejects.toMatchObject({
      code: 'resource-exhausted',
      message: 'email-not-sent',
    });
    mail.fail.clear();
    expect(await run(teams.resendSetupEmail, 'pat', { groupId: 'open', uid })).toEqual({ ok: true });
  });
});

describe('adding players (PLAYER-1) and guardians (PLAYER-5, §3)', () => {
  it('counts 200 lines, one per guardian, not 200 players', async () => {
    const pair = [{ email: 'a@example.com' }, { email: 'b@example.com' }];
    const list = Array.from({ length: 101 }, (_, i) => ({ name: `P${i}`, guardians: pair }));
    await expect(run(players.addPlayers, 'pat', { groupId: 'open', players: list })).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it('lists guardians given a name and no email instead of dropping them', async () => {
    const result = await run(players.addPlayers, 'pat', {
      groupId: 'open',
      players: [{ name: 'Leo', guardians: [{ name: 'Maria R.' }] }],
    });
    expect(result.guardiansWithoutEmail).toEqual(['Leo: Maria R.']);
    expect(result.playersAdded).toBe(1);
  });

  it('needs a verified email to add guardians by email', async () => {
    const data = { groupId: 'open', players: [{ name: 'Leo', guardians: [{ email: 'lee@example.com' }] }] };
    await expect(run(players.addPlayers, 'pat', data, {})).rejects.toMatchObject({ message: 'email-not-verified' });
    await expect(run(players.inviteGuardian, 'pat', { groupId: 'open', playerId: 'open-p1', email: 'lee@example.com' }, {}))
      .rejects.toMatchObject({ message: 'email-not-verified' });
  });

  it('lets a super admin not on the team add a guardian', async () => {
    await run(players.inviteGuardian, 'root', { groupId: 'open', playerId: 'open-p1', email: 'lee@example.com' }, ROOT);
    expect((await db().collection(Collections.playerGuardians).doc('open-p1_lee').get()).exists).toBe(true);
  });

  it('still keeps members to their own players', async () => {
    await expect(run(players.inviteGuardian, 'sam', { groupId: 'open', playerId: 'open-p1', email: 'lee@example.com' }))
      .rejects.toMatchObject({ code: 'permission-denied' });
  });
});

describe('leaving or being removed takes player links, claims, pending players, and shared contacts too (TEAM-8)', () => {
  const contact = (g: string) => db().collection(Collections.memberContacts).doc(`${g}_sam`);
  beforeEach(async () => {
    // What sam shared with each team (TEAM-10, #45).
    await contact('open').set({ groupId: 'open', uid: 'sam', phone: '555 0100', email: null });
    await contact('archived').set({ groupId: 'archived', uid: 'sam', phone: '555 0100', email: null });
    await guardian('open', 'open-p1', 'sam');
    await db().collection(Collections.guardianRequests).doc('open-p2_sam').set({ groupId: 'open', playerId: 'open-p2', uid: 'sam', status: 'pending' });
    await guardian('archived', 'archived-p1', 'sam');
    await db().collection(Collections.players).doc('open-pending').set({
      groupId: 'open', displayName: 'Kai', status: 'pending', proposedBy: 'sam', proposedRelation: 'guardian',
    });
  });

  const left = async () => ({
    links: (await db().collection(Collections.playerGuardians).where('uid', '==', 'sam').get()).docs.map((d) => d.id),
    requests: (await db().collection(Collections.guardianRequests).where('uid', '==', 'sam').get()).size,
    pending: (await db().collection(Collections.players).doc('open-pending').get()).exists,
  });

  it('on leaving', async () => {
    await run(teams.leaveGroup, 'sam', { groupId: 'open' });
    expect(await left()).toEqual({ links: ['archived-p1_sam'], requests: 0, pending: false });
    // Only that team's contact goes.
    expect((await contact('open').get()).exists).toBe(false);
    expect((await contact('archived').get()).exists).toBe(true);
    // Players already on the roster stay.
    expect((await db().collection(Collections.players).doc('open-p1').get()).exists).toBe(true);
  });

  it('on removal', async () => {
    await run(teams.removeMember, 'ada', { groupId: 'open', uid: 'sam' });
    expect(await left()).toEqual({ links: ['archived-p1_sam'], requests: 0, pending: false });
    expect((await contact('open').get()).exists).toBe(false);
  });

  it("an old claim never puts someone who left back on the team", async () => {
    await db().collection(Collections.players).doc('open-p2').set({ groupId: 'open', displayName: 'Leo' });
    await members().doc('open_sam').delete();
    const done = await run(players.resolvePlayerClaim, 'pat', { groupId: 'open', playerId: 'open-p2', uid: 'sam', approve: true });
    expect(done).toEqual({ ok: false });
    expect(await isMember('open', 'sam')).toBe(false);
  });
});

describe('claims and pending players (PLAYER-3, PLAYER-4)', () => {
  const link = async (playerId: string, uid: string) => (await db().collection(Collections.playerGuardians).doc(`${playerId}_${uid}`).get()).data();
  const player = async (id: string) => (await db().collection(Collections.players).doc(id).get()).data();
  const summary = async (uid: string) => (await members().doc(`open_${uid}`).get()).get('playerSummary');
  /** Center items of [kind]: who got one, and what it said. */
  const items = async (kind: string) =>
    (await db().collection(Collections.notifications).where('type', '==', kind).get()).docs
      .map((d) => `${d.get('uid')}: ${d.get('body')}`)
      .sort();

  it("takes a member's claim to the admins, and links them as a guardian when approved", async () => {
    expect(await run(players.claimPlayer, 'sam', { playerId: 'open-p1', relation: 'guardian' })).toEqual({ status: 'requested' });
    expect(await link('open-p1', 'sam')).toBeUndefined();
    const claim = (await db().collection(Collections.guardianRequests).doc('open-p1_sam').get()).data();
    expect(claim).toMatchObject({ groupId: 'open', uid: 'sam', relation: 'guardian', status: 'pending' });
    expect(await items('guardianRequest')).toEqual([
      "ada: Sam Rivera asked to be Emma's guardian",
      "pat: Sam Rivera asked to be Emma's guardian",
    ]);
    // Only admins decide.
    await expect(run(players.resolvePlayerClaim, 'lee', { playerId: 'open-p1', uid: 'sam', approve: true }))
      .rejects.toMatchObject({ code: 'permission-denied' });
    expect(await run(players.resolvePlayerClaim, 'ada', { playerId: 'open-p1', uid: 'sam', approve: true })).toEqual({ ok: true });
    expect(await link('open-p1', 'sam')).toMatchObject({ relation: 'guardian', via: 'request', addedBy: 'ada' });
    expect(await summary('sam')).toBe('Emma');
    expect(await items('guardianApproved')).toEqual(["sam: You're now Emma's guardian"]);
    // It opens the Schedule, where Sam can answer for Emma now (#227), and is still about Emma (#222).
    const [approved] = (await db().collection(Collections.notifications).where('type', '==', 'guardianApproved').get()).docs;
    expect(approved?.data()).toMatchObject({ route: '/g/open/schedule', targetType: 'player', targetId: 'open-p1' });
    expect((await db().collection(Collections.guardianRequests).doc('open-p1_sam').get()).get('status')).toBe('approved');
  });

  it('keeps a parent listed as a parent, from the claim to the link and the notifications (#95)', async () => {
    await run(players.claimPlayer, 'sam', { playerId: 'open-p1', relation: 'guardian', title: 'parent' });
    expect((await db().collection(Collections.guardianRequests).doc('open-p1_sam').get()).data()).toMatchObject({
      relation: 'guardian',
      guardianTitle: 'parent',
    });
    expect(await items('guardianRequest')).toContain("pat: Sam Rivera asked to be Emma's parent");
    await run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true });
    expect(await link('open-p1', 'sam')).toMatchObject({ relation: 'guardian', guardianTitle: 'parent' });
    expect(await items('guardianApproved')).toEqual(["sam: You're now Emma's parent"]);
    // A parent is a guardian everywhere else: Who's who, and the 4-guardian limit.
    expect(await summary('sam')).toBe('Emma');
  });

  it("lists a claim, a new player, and an admin's own link as a guardian unless they pick parent (#95)", async () => {
    await run(players.claimPlayer, 'sam', { playerId: 'open-p1', relation: 'guardian' });
    expect((await db().collection(Collections.guardianRequests).doc('open-p1_sam').get()).get('guardianTitle')).toBe('guardian');
    const leo = await run<{ playerId: string }>(players.proposePlayer, 'sam', {
      groupId: 'open', displayName: 'Leo Rivera', relation: 'guardian', title: 'parent',
    });
    expect((await player(leo.playerId))?.proposedGuardianTitle).toBe('parent');
    await run(players.resolvePendingPlayer, 'pat', { playerId: leo.playerId, approve: true });
    expect(await link(leo.playerId, 'sam')).toMatchObject({ relation: 'guardian', guardianTitle: 'parent' });
    // An admin's own claim links at once, as they picked; the player's own link has none.
    await run(players.claimPlayer, 'ada', { playerId: 'open-p1', relation: 'guardian', title: 'parent' });
    expect(await link('open-p1', 'ada')).toMatchObject({ guardianTitle: 'parent' });
    const me = await run<{ playerId: string }>(players.proposePlayer, 'pat', { groupId: 'open', displayName: 'Pat', relation: 'self', title: 'parent' });
    expect((await link(me.playerId, 'pat'))?.guardianTitle).toBeUndefined();
    expect((await player(me.playerId))?.proposedGuardianTitle).toBeUndefined();
    // Anything else is refused.
    await expect(run(players.claimPlayer, 'sam', { playerId: 'open-p1', relation: 'guardian', title: 'aunt' }))
      .rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it('lets a guardian change what they are called, only on their own guardian link (#95)', async () => {
    await guardian('open', 'open-p1', 'sam');
    expect(await run(players.setGuardianTitle, 'sam', { playerId: 'open-p1', title: 'parent' })).toEqual({ ok: true });
    expect((await link('open-p1', 'sam'))?.guardianTitle).toBe('parent');
    expect(await run(players.setGuardianTitle, 'sam', { groupId: 'open', playerId: 'open-p1', title: 'guardian' })).toEqual({ ok: true });
    expect((await link('open-p1', 'sam'))?.guardianTitle).toBe('guardian');
    // Not someone who isn't linked, not the player's own link, not a mismatched team.
    await expect(run(players.setGuardianTitle, 'lee', { playerId: 'open-p1', title: 'parent' })).rejects.toMatchObject({ code: 'not-found' });
    await db().collection(Collections.playerGuardians).doc('open-p1_ada').set({ groupId: 'open', playerId: 'open-p1', uid: 'ada', relation: 'self' });
    await expect(run(players.setGuardianTitle, 'ada', { playerId: 'open-p1', title: 'parent' })).rejects.toMatchObject({ code: 'not-found' });
    await expect(run(players.setGuardianTitle, 'sam', { groupId: 'archived', playerId: 'open-p1', title: 'parent' }))
      .rejects.toMatchObject({ code: 'not-found' });
  });

  it('links "I am this player" as self, showing their number in Who\'s who (PLAYER-8)', async () => {
    await db().collection(Collections.players).doc('open-p1').update({ displayName: 'Sam Rivera', jerseyNumber: '12' });
    await run(players.claimPlayer, 'sam', { groupId: 'open', playerId: 'open-p1', relation: 'self' });
    expect(await items('guardianRequest')).toContain('pat: Sam Rivera asked to be linked as the player Sam Rivera');
    await run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true });
    expect(await link('open-p1', 'sam')).toMatchObject({ relation: 'self' });
    expect(await summary('sam')).toBe('#12');
    expect(await items('guardianApproved')).toEqual(["sam: You're now on the roster as Sam Rivera"]);
  });

  it("approves an admin's own claim at once, with no request", async () => {
    expect(await run(players.claimPlayer, 'ada', { playerId: 'open-p1', relation: 'self' })).toEqual({ status: 'linked' });
    expect(await link('open-p1', 'ada')).toMatchObject({ relation: 'self', via: 'claim' });
    expect((await db().collection(Collections.guardianRequests).doc('open-p1_ada').get()).exists).toBe(false);
    expect(await items('guardianRequest')).toEqual([]);
  });

  it('keeps one self link per player and one player per member on a team', async () => {
    await run(players.claimPlayer, 'ada', { playerId: 'open-p1', relation: 'self' });
    await expect(run(players.claimPlayer, 'sam', { playerId: 'open-p1', relation: 'self' }))
      .rejects.toMatchObject({ code: 'failed-precondition', message: 'player-already-claimed' });
    await db().collection(Collections.players).doc('open-p2').set({ groupId: 'open', displayName: 'Leo', status: 'active' });
    await expect(run(players.claimPlayer, 'ada', { playerId: 'open-p2', relation: 'self' }))
      .rejects.toMatchObject({ message: 'already-a-player' });
    // Already linked to this one.
    await expect(run(players.claimPlayer, 'ada', { playerId: 'open-p1', relation: 'guardian' }))
      .rejects.toMatchObject({ message: 'already-linked' });
    // A guardian claim on a player who has a self link is fine.
    expect(await run(players.claimPlayer, 'sam', { playerId: 'open-p1', relation: 'guardian' })).toEqual({ status: 'requested' });
  });

  it("checks the limits again on approval, and leaves the claim for a decline", async () => {
    await run(players.claimPlayer, 'sam', { playerId: 'open-p1', relation: 'self' });
    await run(players.claimPlayer, 'ada', { playerId: 'open-p1', relation: 'self' });
    await expect(run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true }))
      .rejects.toMatchObject({ message: 'player-already-claimed' });
    expect((await db().collection(Collections.guardianRequests).doc('open-p1_sam').get()).get('status')).toBe('pending');
    expect(await run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: false })).toEqual({ ok: true });
    expect(await link('open-p1', 'sam')).toBeUndefined();
    expect(await items('guardianApproved')).toEqual([]);
  });

  it("allows 4 guardians, not counting the player's own link", async () => {
    for (const uid of ['g1', 'g2', 'g3']) await guardian('open', 'open-p1', uid);
    await db().collection(Collections.playerGuardians).doc('open-p1_ada').set({ groupId: 'open', playerId: 'open-p1', uid: 'ada', relation: 'self' });
    expect(await run(players.claimPlayer, 'sam', { playerId: 'open-p1', relation: 'guardian' })).toEqual({ status: 'requested' });
    await guardian('open', 'open-p1', 'g4');
    await expect(run(players.claimPlayer, 'pat', { playerId: 'open-p1', relation: 'guardian' }))
      .rejects.toMatchObject({ message: 'too-many-guardians' });
    await expect(run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true }))
      .rejects.toMatchObject({ message: 'too-many-guardians' });
  });

  it('refuses claims from non-members, on pending players, and with a mismatched team', async () => {
    await expect(run(players.claimPlayer, 'lee', { playerId: 'open-p1', relation: 'guardian' })).rejects.toMatchObject({ code: 'permission-denied' });
    await db().collection(Collections.players).doc('open-pending').set({ groupId: 'open', displayName: 'Kai', status: 'pending', proposedBy: 'ada' });
    await expect(run(players.claimPlayer, 'sam', { playerId: 'open-pending', relation: 'guardian' })).rejects.toMatchObject({ code: 'not-found' });
    await expect(run(players.claimPlayer, 'sam', { groupId: 'archived', playerId: 'open-p1', relation: 'guardian' }))
      .rejects.toMatchObject({ code: 'not-found' });
    await expect(run(players.claimPlayer, 'sam', { playerId: 'nope', relation: 'guardian' })).rejects.toMatchObject({ code: 'not-found' });
  });

  it("holds a member's new player for approval, unseen on the roster, and links them on approval", async () => {
    const res = await run<{ playerId: string; status: string }>(players.proposePlayer, 'sam', {
      groupId: 'open', displayName: 'Leo Rivera', jerseyNumber: '9', relation: 'guardian',
    });
    expect(res.status).toBe('pending');
    expect(await player(res.playerId)).toMatchObject({
      status: 'pending', proposedBy: 'sam', proposedRelation: 'guardian', decidedBy: null, jerseyNumber: '9',
    });
    // No link until it's approved, so the roster's links never show it.
    expect(await link(res.playerId, 'sam')).toBeUndefined();
    expect((await groups().doc('open').get()).get('playerCount')).toBe(1);
    expect(await items('guardianRequest')).toEqual([
      'ada: Sam Rivera asked to add a player: Leo Rivera',
      'pat: Sam Rivera asked to add a player: Leo Rivera',
    ]);
    await expect(run(players.resolvePendingPlayer, 'sam', { playerId: res.playerId, approve: true }))
      .rejects.toMatchObject({ code: 'permission-denied' });
    expect(await run(players.resolvePendingPlayer, 'pat', { playerId: res.playerId, approve: true })).toEqual({ ok: true, linked: true });
    expect(await player(res.playerId)).toMatchObject({ status: 'active', decidedBy: 'pat' });
    expect(await link(res.playerId, 'sam')).toMatchObject({ relation: 'guardian', via: 'proposal' });
    expect(await summary('sam')).toBe('Leo #9');
    expect((await groups().doc('open').get()).get('playerCount')).toBe(2);
    expect(await items('guardianApproved')).toEqual(['sam: Leo Rivera was added to the roster']);
    // Decided once.
    expect(await run(players.resolvePendingPlayer, 'pat', { playerId: res.playerId, approve: true })).toEqual({ ok: false, linked: false });
  });

  it('deletes a declined player, quietly', async () => {
    const res = await run<{ playerId: string }>(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Sam Rivera', relation: 'self' });
    expect(await items('guardianRequest')).toContain('pat: Sam Rivera asked to join the roster as Sam Rivera');
    expect(await run(players.resolvePendingPlayer, 'ada', { playerId: res.playerId, approve: false })).toEqual({ ok: true, linked: false });
    expect(await player(res.playerId)).toBeUndefined();
    expect(await items('guardianApproved')).toEqual([]);
  });

  it("makes an admin's new player active at once, linked as they said", async () => {
    const res = await run<{ playerId: string; status: string }>(players.proposePlayer, 'ada', {
      groupId: 'open', displayName: 'Ada Admin', jerseyNumber: '3', relation: 'self',
    });
    expect(res.status).toBe('active');
    expect(await link(res.playerId, 'ada')).toMatchObject({ relation: 'self' });
    expect(await summary('ada')).toBe('#3');
    expect((await groups().doc('open').get()).get('playerCount')).toBe(2);
    expect(await items('guardianRequest')).toEqual([]);
  });

  it('lets a member be one player per team, pending or not', async () => {
    await run(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Sam Rivera', relation: 'self' });
    await expect(run(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Sam R', relation: 'self' }))
      .rejects.toMatchObject({ message: 'already-a-player' });
    // Adding their child is fine.
    expect((await run<{ status: string }>(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Leo', relation: 'guardian' })).status)
      .toBe('pending');
  });

  it("skips the proposer's self link on approval when they became a player meanwhile", async () => {
    const res = await run<{ playerId: string }>(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Sam Rivera', relation: 'self' });
    await db().collection(Collections.playerGuardians).doc('open-p1_sam').set({ groupId: 'open', playerId: 'open-p1', uid: 'sam', relation: 'self' });
    expect(await run(players.resolvePendingPlayer, 'pat', { playerId: res.playerId, approve: true })).toEqual({ ok: true, linked: false });
    expect((await player(res.playerId))?.status).toBe('active');
    expect(await items('guardianApproved')).toEqual([]);
  });

  it('counts pending players toward the 200-player limit (PLAYER-1)', async () => {
    const batch = db().batch();
    for (let i = 1; i < Limits.playersPerGroupMax; i++) {
      batch.set(db().collection(Collections.players).doc(`bulk${i}`), { groupId: 'open', displayName: `P${i}`, status: 'pending', proposedBy: 'lee' });
    }
    await batch.commit();
    await expect(run(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Leo', relation: 'guardian' }))
      .rejects.toMatchObject({ message: 'too-many-players' });
    await expect(run(players.addPlayers, 'pat', { groupId: 'open', players: [{ name: 'Leo', guardians: [] }] }))
      .rejects.toMatchObject({ message: 'too-many-players' });
  });

  it("counts toward the team's plan's players (#205)", async () => {
    await db().collection(Collections.config).doc('app').set({ plans: { free: { playersMax: 3 } } });
    const have = (await db().collection(Collections.players).where('groupId', '==', 'open').get()).size;
    const room = 3 - have;
    expect(room).toBeGreaterThanOrEqual(0);
    await expect(run(players.addPlayers, 'pat', { groupId: 'open', players: Array.from({ length: room + 1 }, (_, i) => ({ name: `P${i}`, guardians: [] })) }))
      .rejects.toMatchObject({ message: 'too-many-players' });
    if (room > 0) await run(players.addPlayers, 'pat', { groupId: 'open', players: Array.from({ length: room }, (_, i) => ({ name: `P${i}`, guardians: [] })) });
    await expect(run(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Leo', relation: 'guardian' }))
      .rejects.toMatchObject({ message: 'too-many-players' });
    // On Pro, which has the 200 it ships with, there's room.
    await db().collection(Collections.groups).doc('open').update({ plan: 'pro' });
    await run(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Leo', relation: 'guardian' });
  });

  it("won't make the player their own guardian by email", async () => {
    await db().collection(Collections.playerGuardians).doc('open-p1_lee').set({ groupId: 'open', playerId: 'open-p1', uid: 'lee', relation: 'self' });
    await expect(run(players.inviteGuardian, 'pat', { groupId: 'open', playerId: 'open-p1', email: 'lee@example.com' }))
      .rejects.toMatchObject({ message: 'already-linked' });
  });

  it('lets the member who is the player add a guardian, as any linked member can (PLAYER-5)', async () => {
    await members().doc('open_lee').set({ groupId: 'open', uid: 'lee', role: 'member', displayName: 'Lee' });
    await db().collection(Collections.playerGuardians).doc('open-p1_lee').set({ groupId: 'open', playerId: 'open-p1', uid: 'lee', relation: 'self' });
    expect(await run(players.inviteGuardian, 'lee', { groupId: 'open', playerId: 'open-p1', email: 'sam@example.com' }))
      .toEqual({ uid: 'sam', invited: false, emailFailed: false, emailBlocked: false });
    expect(await link('open-p1', 'sam')).toMatchObject({ relation: 'guardian', via: 'guardian', addedBy: 'lee' });
  });
});

describe('adding someone already on the team as a guardian (PLAYER-5)', () => {
  const link = async (uid: string) => (await db().collection(Collections.playerGuardians).doc(`open-p1_${uid}`).get()).data();
  const approvals = async () =>
    (await db().collection(Collections.notifications).where('type', '==', 'guardianApproved').get()).docs.map(
      (d) => `${d.get('uid')}: ${d.get('body')}`,
    );
  const byUid = (uid: string) => ({ groupId: 'open', playerId: 'open-p1', uid });
  const join = (uid: string) => members().doc(`open_${uid}`).set({ groupId: 'open', uid, role: 'member', displayName: uid });

  it('links them with no email and no verified email needed, and tells them', async () => {
    expect(await run(players.inviteGuardian, 'pat', byUid('sam'), {})).toEqual({ uid: 'sam', invited: false });
    expect(await link('sam')).toMatchObject({ relation: 'guardian', via: 'guardian', addedBy: 'pat' });
    expect((await members().doc('open_sam').get()).get('playerSummary')).toBeTruthy();
    expect(await approvals()).toEqual(["sam: You're now Emma's guardian"]);
    expect(mail.sent).toEqual([]);
    // Again changes nothing and tells no one twice.
    await run(players.inviteGuardian, 'pat', byUid('sam'));
    expect(await approvals()).toHaveLength(1);
  });

  it('lets a linked member pick, and keeps other members to their own players', async () => {
    await join('lee');
    await expect(run(players.inviteGuardian, 'lee', byUid('sam'))).rejects.toMatchObject({ code: 'permission-denied' });
    await guardian('open', 'open-p1', 'sam');
    await run(players.inviteGuardian, 'sam', byUid('lee'));
    expect(await link('lee')).toMatchObject({ relation: 'guardian', addedBy: 'sam' });
  });

  it("refuses someone who isn't on the team, and the member who is the player", async () => {
    await expect(run(players.inviteGuardian, 'pat', byUid('lee'))).rejects.toMatchObject({ code: 'not-found', message: 'no-member' });
    expect(await isMember('open', 'lee')).toBe(false);
    await join('lee');
    await db().collection(Collections.playerGuardians).doc('open-p1_lee').set({ groupId: 'open', playerId: 'open-p1', uid: 'lee', relation: 'self' });
    await expect(run(players.inviteGuardian, 'pat', byUid('lee'))).rejects.toMatchObject({ message: 'already-linked' });
  });

  it('takes an email or a uid, not both or neither', async () => {
    await expect(run(players.inviteGuardian, 'pat', { ...byUid('sam'), email: 'sam@example.com' }))
      .rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(run(players.inviteGuardian, 'pat', { groupId: 'open', playerId: 'open-p1' }))
      .rejects.toMatchObject({ code: 'invalid-argument' });
  });
});

describe('more claims and player emails (PLAYER-1, PLAYER-3, PLAYER-4, PLAYER-6, PLAYER-8)', () => {
  const links = () => db().collection(Collections.playerGuardians);
  const link = async (playerId: string, uid: string) => (await links().doc(`${playerId}_${uid}`).get()).data();
  const linksOf = async (playerId: string) =>
    (await links().where('playerId', '==', playerId).get()).docs.map((d) => `${d.get('uid')}:${d.get('relation') ?? 'guardian'}`).sort();
  const summary = async (uid: string) => (await members().doc(`open_${uid}`).get()).get('playerSummary');
  const addPlayer = (id: string, extra: object = {}) =>
    db().collection(Collections.players).doc(id).set({ groupId: 'open', displayName: id, status: 'active', ...extra });
  const claim = (playerId: string, uid: string, relation: string) =>
    db().collection(Collections.guardianRequests).doc(`${playerId}_${uid}`).set({ groupId: 'open', playerId, uid, relation, status: 'pending' });
  const join = (uid: string, role = 'member') => members().doc(`open_${uid}`).set({ groupId: 'open', uid, role, displayName: uid });
  /** Runs [calls] at the same time; how many went through, and the refusals' messages. */
  const together = async (calls: Promise<unknown>[]) => {
    const settled = await Promise.allSettled(calls);
    return {
      ok: settled.filter((r) => r.status === 'fulfilled').length,
      refused: settled.flatMap((r) => (r.status === 'rejected' ? [(r.reason as Error).message] : [])),
    };
  };

  // Two transactions that read and write the same player or membership
  // deadlock on the emulator, which aborts both after a few seconds and
  // retries them; production Firestore settles this at once.
  describe('keeps the limits when approvals run at the same time (PLAYER-3)', { timeout: 45_000 }, () => {
    it('two "I am this player" claims on one player: one link', async () => {
      await join('lee');
      await claim('open-p1', 'sam', 'self');
      await claim('open-p1', 'lee', 'self');
      const result = await together([
        run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true }),
        run(players.resolvePlayerClaim, 'ada', { playerId: 'open-p1', uid: 'lee', approve: true }),
      ]);
      expect(result).toEqual({ ok: 1, refused: ['player-already-claimed'] });
      expect((await linksOf('open-p1')).filter((l) => l.endsWith(':self'))).toHaveLength(1);
    });

    it("one member's self claims on two players: self for one", async () => {
      await addPlayer('open-p2');
      await claim('open-p1', 'sam', 'self');
      await claim('open-p2', 'sam', 'self');
      const result = await together([
        run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true }),
        run(players.resolvePlayerClaim, 'ada', { playerId: 'open-p2', uid: 'sam', approve: true }),
      ]);
      expect(result).toEqual({ ok: 1, refused: ['already-a-player'] });
      expect((await links().where('uid', '==', 'sam').get()).size).toBe(1);
    });

    it('two guardian claims on a player with 3 guardians: 4 guardians, not 5', async () => {
      for (const uid of ['g1', 'g2', 'g3']) await guardian('open', 'open-p1', uid);
      await join('lee');
      await claim('open-p1', 'sam', 'guardian');
      await claim('open-p1', 'lee', 'guardian');
      const result = await together([
        run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true }),
        run(players.resolvePlayerClaim, 'ada', { playerId: 'open-p1', uid: 'lee', approve: true }),
      ]);
      expect(result).toEqual({ ok: 1, refused: ['too-many-guardians'] });
      expect(await linksOf('open-p1')).toHaveLength(4);
    });

    it("two admins' own claims at once (approved at once): one self link", async () => {
      const result = await together([
        run(players.claimPlayer, 'pat', { playerId: 'open-p1', relation: 'self' }),
        run(players.claimPlayer, 'ada', { playerId: 'open-p1', relation: 'self' }),
      ]);
      expect(result).toEqual({ ok: 1, refused: ['player-already-claimed'] });
      expect(await linksOf('open-p1')).toHaveLength(1);
    });

    it("an admin adding themselves twice at once: one player, no unlinked duplicate", async () => {
      const result = await together([
        run(players.proposePlayer, 'ada', { groupId: 'open', displayName: 'Ada Admin', relation: 'self' }),
        run(players.proposePlayer, 'ada', { groupId: 'open', displayName: 'Ada A', relation: 'self' }),
      ]);
      expect(result).toEqual({ ok: 1, refused: ['already-a-player'] });
      expect((await db().collection(Collections.players).where('proposedBy', '==', 'ada').get()).size).toBe(1);
      expect((await links().where('uid', '==', 'ada').get()).size).toBe(1);
    });

    it("never puts someone who left back on the team, checked in the link's transaction", async () => {
      await expect(
        service.linkGuardian('open', 'open-p1', { uid: 'lee', displayName: 'Lee', photoPath: null }, 'pat', 'request', 'guardian', {
          requireMember: true,
        }),
      ).rejects.toMatchObject({ message: 'left-team' });
      expect(await isMember('open', 'lee')).toBe(false);
      expect(await link('open-p1', 'lee')).toBeUndefined();
    });
  });

  // Approve tapped again while a slow first tap was still on its way used
  // to approve once per tap, and the member got a notification for each
  // (owner's report, 2026-11-10). The same emulator note applies: the
  // contended transactions take a few seconds here.
  describe('decides each claim and pending player once, however many taps (PLAYER-4)', { timeout: 45_000 }, () => {
    const approvals = async () =>
      (await db().collection(Collections.notifications).where('type', '==', 'guardianApproved').get()).docs.map(
        (d) => `${d.get('uid')}: ${d.get('body')}`,
      );
    const audits = async (action: string) => (await db().collection(Collections.auditLogs).where('action', '==', action).get()).size;
    const claimStatus = async () => (await db().collection(Collections.guardianRequests).doc('open-p1_sam').get()).get('status');
    const proposeLeo = async () =>
      (await run<{ playerId: string }>(players.proposePlayer, 'sam', { groupId: 'open', displayName: 'Leo Rivera', relation: 'guardian' }))
        .playerId;

    it('three taps of Approve on a claim: one link, one audit entry, one notification', async () => {
      await claim('open-p1', 'sam', 'guardian');
      const approve = () =>
        run<{ ok: boolean }>(players.resolvePlayerClaim, 'pat', { groupId: 'open', playerId: 'open-p1', uid: 'sam', approve: true });
      const taps = await Promise.all([approve(), approve(), approve()]);
      expect(taps.filter((t) => t.ok)).toHaveLength(1);
      expect(await linksOf('open-p1')).toEqual(['sam:guardian']);
      expect(await claimStatus()).toBe('approved');
      expect(await summary('sam')).toBe('Emma');
      expect(await audits('approveClaim')).toBe(1);
      expect(await approvals()).toEqual(["sam: You're now Emma's guardian"]);
      // A tap after it's decided changes nothing either.
      expect(await approve()).toEqual({ ok: false });
      expect(await approvals()).toHaveLength(1);
    });

    it('Approve and Decline on a claim at the same moment: one decision, and the link matches it', async () => {
      await claim('open-p1', 'sam', 'guardian');
      const decide = (uid: string, approve: boolean) =>
        run<{ ok: boolean }>(players.resolvePlayerClaim, uid, { groupId: 'open', playerId: 'open-p1', uid: 'sam', approve });
      const [approved, declined] = await Promise.all([decide('pat', true), decide('ada', false)]);
      expect([approved.ok, declined.ok].filter(Boolean)).toHaveLength(1);
      if (approved.ok) {
        expect(await claimStatus()).toBe('approved');
        expect(await linksOf('open-p1')).toEqual(['sam:guardian']);
        expect(await approvals()).toHaveLength(1);
      } else {
        expect(await claimStatus()).toBe('declined');
        expect(await linksOf('open-p1')).toEqual([]);
        expect(await approvals()).toEqual([]);
      }
    });

    it("three taps of Approve on a member's new player: one link, one audit entry, one notification", async () => {
      const playerId = await proposeLeo();
      const approve = () =>
        run<{ ok: boolean; linked: boolean }>(players.resolvePendingPlayer, 'pat', { groupId: 'open', playerId, approve: true });
      const taps = await Promise.all([approve(), approve(), approve()]);
      expect(taps.filter((t) => t.ok)).toEqual([{ ok: true, linked: true }]);
      expect(await linksOf(playerId)).toEqual(['sam:guardian']);
      expect((await db().collection(Collections.players).doc(playerId).get()).get('status')).toBe('active');
      expect((await groups().doc('open').get()).get('playerCount')).toBe(2);
      expect(await audits('approvePlayer')).toBe(1);
      expect(await approvals()).toEqual(['sam: Leo Rivera was added to the roster']);
      expect(await approve()).toEqual({ ok: false, linked: false });
    });

    it("Approve and Decline on a new player at the same moment: it's added or deleted, never both", async () => {
      const playerId = await proposeLeo();
      const decide = (uid: string, approve: boolean) =>
        run<{ ok: boolean }>(players.resolvePendingPlayer, uid, { groupId: 'open', playerId, approve });
      const [approved, declined] = await Promise.all([decide('pat', true), decide('ada', false)]);
      expect([approved.ok, declined.ok].filter(Boolean)).toHaveLength(1);
      const player = (await db().collection(Collections.players).doc(playerId).get()).data();
      if (approved.ok) {
        expect(player).toMatchObject({ status: 'active', decidedBy: 'pat' });
        expect(await approvals()).toHaveLength(1);
      } else {
        expect(player).toBeUndefined();
        expect(await linksOf(playerId)).toEqual([]);
        expect(await approvals()).toEqual([]);
      }
      expect((await audits('approvePlayer')) + (await audits('declinePlayer'))).toBe(1);
    });
  });

  describe("adding players with the player's own email (PLAYER-1)", () => {
    it('links an existing account as the player, and gives a new email an added account linked as the player', async () => {
      const result = await run(players.addPlayers, 'pat', {
        groupId: 'open',
        players: [
          { name: 'Lee Kim', jerseyNumber: '12', email: 'lee@example.com', guardians: [] },
          { name: 'Nia Park', jerseyNumber: '4', email: 'nia@example.com', guardians: [{ name: 'Ola Park', email: 'ola@example.com' }] },
        ],
      });
      expect(result).toMatchObject({ playersAdded: 2, selfLinked: 1, selfInvited: 1, guardiansInvited: 1, problems: [] });
      expect(result.invitedEmails).toEqual(['nia@example.com', 'ola@example.com']);
      const lee = (await links().where('uid', '==', 'lee').get()).docs[0];
      expect(lee.data()).toMatchObject({ relation: 'self', via: 'admin' });
      expect(await summary('lee')).toBe('#12');
      const nia = await auth().getUserByEmail('nia@example.com');
      const niaLink = (await links().where('uid', '==', nia.uid).get()).docs[0];
      expect(niaLink.get('relation')).toBe('self');
      expect(niaLink.get('playerId')).not.toBe(lee.get('playerId'));
      expect((await members().doc(`open_${nia.uid}`).get()).data()).toMatchObject({ pending: true, playerSummary: '#4' });
      // Setup emails go to both new people (AUTH-6).
      expect(mail.sent.map((m) => m.to).sort()).toEqual(['nia@example.com', 'ola@example.com']);
    });

    it("keeps the self limits, and won't take the player's email as their guardian's too", async () => {
      await join('lee');
      await db().collection(Collections.playerGuardians).doc('open-p1_lee').set({ groupId: 'open', playerId: 'open-p1', uid: 'lee', relation: 'self' });
      const result = await run(players.addPlayers, 'pat', {
        groupId: 'open',
        players: [
          { name: 'Leo', email: 'lee@example.com', guardians: [] },
          { name: 'Sam Rivera', email: 'sam@example.com', guardians: [{ email: 'sam@example.com' }] },
        ],
      });
      expect(result.problems).toEqual(['Leo: lee@example.com (already-a-player)', 'Sam Rivera: sam@example.com (already-linked)']);
      expect(result).toMatchObject({ playersAdded: 2, selfLinked: 1, guardiansLinked: 0 });
      expect((await links().where('uid', '==', 'sam').get()).docs.map((d) => d.get('relation'))).toEqual(['self']);
    });

    it("needs a verified email for a player's own email too (AUTH-3)", async () => {
      const data = { groupId: 'open', players: [{ name: 'Lee', email: 'lee@example.com', guardians: [] }] };
      await expect(run(players.addPlayers, 'pat', data, {})).rejects.toMatchObject({ message: 'email-not-verified' });
    });

    it("saves every added player as active, one or several, so the roster's status query finds them", async () => {
      await run(players.addPlayers, 'pat', { groupId: 'open', players: [{ name: 'Leo', guardians: [] }] });
      await run(players.addPlayers, 'pat', {
        groupId: 'open',
        players: [{ name: 'Mia', guardians: [{ name: 'Ana', email: 'ana@example.com' }] }, { name: 'Noah', guardians: [] }],
      });
      const added = await db().collection(Collections.players).where('groupId', '==', 'open').where('status', '==', 'active').get();
      expect(added.docs.map((d) => d.get('displayName')).sort()).toEqual(['Leo', 'Mia', 'Noah']);
    });
  });

  describe("a member's own answers when they become the player (PLAYER-6)", () => {
    const rsvps = () => db().collection(Collections.rsvps);
    const soon = Timestamp.fromMillis(Date.now() + 86_400_000);
    async function event(id: string, startAt: Timestamp): Promise<void> {
      await db().collection(Collections.events).doc(id).set({
        groupId: 'open', title: id, startAt, rsvpEnabled: true,
        rsvpCounts: { going: 0, maybe: 0, notGoing: 0 }, staffCounts: { going: 1, maybe: 0, notGoing: 0 },
      });
    }
    const answer = (eventId: string, participantId: string, participantType: string, status: string, startAt = soon) =>
      rsvps().doc(`${eventId}_${participantId}`).set({
        eventId, groupId: 'open', participantId, participantType, participantName: participantId, status,
        note: '', guests: 0, respondedBy: participantId === 'open-p1' ? 'pat' : participantId, eventStartAt: startAt,
      });

    it("moves each upcoming answer to the player's empty row, drops it where the player has one, and recounts", async () => {
      const past = Timestamp.fromMillis(Date.now() - 86_400_000);
      await event('e1', soon);
      await event('e2', soon);
      await event('e0', past);
      await answer('e1', 'sam', 'member', 'going');
      await answer('e2', 'sam', 'member', 'going');
      await answer('e2', 'open-p1', 'player', 'not_going');
      await answer('e0', 'sam', 'member', 'going', past);
      await claim('open-p1', 'sam', 'self');
      await run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true });

      expect((await rsvps().doc('e1_sam').get()).exists).toBe(false);
      expect((await rsvps().doc('e1_open-p1').get()).data()).toMatchObject({
        participantType: 'player', participantId: 'open-p1', participantName: 'Emma', status: 'going', respondedBy: 'sam',
      });
      expect((await rsvps().doc('e2_sam').get()).exists).toBe(false);
      expect((await rsvps().doc('e2_open-p1').get()).get('status')).toBe('not_going');
      // Past answers stay.
      expect((await rsvps().doc('e0_sam').get()).exists).toBe(true);
      const counts = async (id: string) => {
        const e = await db().collection(Collections.events).doc(id).get();
        return { players: e.get('rsvpCounts'), others: e.get('staffCounts') };
      };
      expect(await counts('e1')).toEqual({ players: { going: 1, maybe: 0, notGoing: 0 }, others: { going: 0, maybe: 0, notGoing: 0 } });
      expect(await counts('e2')).toEqual({ players: { going: 0, maybe: 0, notGoing: 1 }, others: { going: 0, maybe: 0, notGoing: 0 } });
    });

    it("moves an admin's own answer too: an admin who is the player answers on the player's row", async () => {
      await event('e1', soon);
      await answer('e1', 'ada', 'member', 'going');
      await run(players.claimPlayer, 'ada', { playerId: 'open-p1', relation: 'self' });
      expect((await rsvps().doc('e1_ada').get()).exists).toBe(false);
      expect((await rsvps().doc('e1_open-p1').get()).data()).toMatchObject({ participantType: 'player', status: 'going' });
    });

    it("leaves a guardian's own answer", async () => {
      await event('e1', soon);
      await answer('e1', 'sam', 'member', 'going');
      await claim('open-p1', 'sam', 'guardian');
      await run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true });
      expect((await rsvps().doc('e1_sam').get()).exists).toBe(true);
    });
  });

  describe('super admins on the team act as admins (§3)', () => {
    it('claims are linked at once, and new players are active at once', async () => {
      await join('root');
      expect(await run(players.claimPlayer, 'root', { playerId: 'open-p1', relation: 'guardian' }, ROOT)).toEqual({ status: 'linked' });
      expect(await link('open-p1', 'root')).toMatchObject({ relation: 'guardian', via: 'claim' });
      expect(await db().collection(Collections.guardianRequests).where('uid', '==', 'root').get()).toHaveProperty('size', 0);
      const added = await run<{ playerId: string; status: string }>(players.proposePlayer, 'root', {
        groupId: 'open', displayName: 'Rae Root', relation: 'self',
      }, ROOT);
      expect(added.status).toBe('active');
      expect(await link(added.playerId, 'root')).toMatchObject({ relation: 'self' });
    });

    it("still can't claim on a team they're not on: a claim links the caller", async () => {
      await expect(run(players.claimPlayer, 'root', { playerId: 'open-p1', relation: 'guardian' }, ROOT))
        .rejects.toMatchObject({ code: 'permission-denied' });
    });
  });

  describe("players updated → labels follow the name and number (PLAYER-8, ARCH §6.4)", () => {
    it("refreshes linked members' Who's who and upcoming RSVP names", async () => {
      await join('lee');
      await db().collection(Collections.players).doc('open-p1').update({ displayName: 'Sam Rivera', jerseyNumber: '12', status: 'active' });
      await claim('open-p1', 'sam', 'self');
      await run(players.resolvePlayerClaim, 'pat', { playerId: 'open-p1', uid: 'sam', approve: true });
      await run(players.inviteGuardian, 'pat', { groupId: 'open', playerId: 'open-p1', email: 'lee@example.com' });
      expect([await summary('sam'), await summary('lee')]).toEqual(['#12', 'Sam #12']);
      const soon = Timestamp.fromMillis(Date.now() + 86_400_000);
      const past = Timestamp.fromMillis(Date.now() - 86_400_000);
      await db().collection(Collections.rsvps).doc('e1_open-p1').set({ eventId: 'e1', participantId: 'open-p1', participantName: 'Sam Rivera', eventStartAt: soon });
      await db().collection(Collections.rsvps).doc('e0_open-p1').set({ eventId: 'e0', participantId: 'open-p1', participantName: 'Sam Rivera', eventStartAt: past });

      const ref = db().collection(Collections.players).doc('open-p1');
      const before = (await ref.get()).data();
      await ref.update({ displayName: 'Samuel Rivera', displayNameLower: 'samuel rivera', jerseyNumber: '21' });
      await service.followUpPlayerUpdate('open-p1', before, (await ref.get()).data());
      expect([await summary('sam'), await summary('lee')]).toEqual(['#21', 'Samuel #21']);
      expect((await db().collection(Collections.rsvps).doc('e1_open-p1').get()).get('participantName')).toBe('Samuel Rivera');
      expect((await db().collection(Collections.rsvps).doc('e0_open-p1').get()).get('participantName')).toBe('Sam Rivera');
    });

    it('exits early when neither the name nor the number changed, and for a pending player', async () => {
      await guardian('open', 'open-p1', 'sam');
      await members().doc('open_sam').update({ playerSummary: 'stale' });
      const before = { groupId: 'open', displayName: 'Emma', jerseyNumber: '7', status: 'active' };
      await service.followUpPlayerUpdate('open-p1', before, { ...before, position: 'Keeper', linksUpdatedAt: Timestamp.now() });
      await service.followUpPlayerUpdate('open-p1', before, { ...before, jerseyNumber: '8', status: 'pending' });
      expect(await summary('sam')).toBe('stale');
      await service.followUpPlayerUpdate('open-p1', before, { ...before, jerseyNumber: '8' });
      expect(await summary('sam')).toBe('Emma');
    });
  });

  describe('proposals linked as the player (PLAYER-3, PLAYER-4)', () => {
    it("approving a member's \"add me\" links them as the player", async () => {
      const res = await run<{ playerId: string }>(players.proposePlayer, 'sam', {
        groupId: 'open', displayName: 'Sam Rivera', jerseyNumber: '12', relation: 'self',
      });
      expect(await run(players.resolvePendingPlayer, 'pat', { playerId: res.playerId, approve: true })).toEqual({ ok: true, linked: true });
      expect(await link(res.playerId, 'sam')).toMatchObject({ relation: 'self', via: 'proposal', addedBy: 'pat' });
      expect(await summary('sam')).toBe('#12');
      expect((await groups().doc('open').get()).get('playerCount')).toBe(2);
      const approved = await db().collection(Collections.notifications).where('type', '==', 'guardianApproved').get();
      expect(approved.docs.map((d) => `${d.get('uid')}: ${d.get('body')}`)).toEqual(["sam: You're now on the roster as Sam Rivera"]);
    });

    it('refuses "add me" from an admin or a member who is already a player, adding no player', async () => {
      await addPlayer('open-p2');
      await db().collection(Collections.playerGuardians).doc('open-p1_ada').set({ groupId: 'open', playerId: 'open-p1', uid: 'ada', relation: 'self' });
      await db().collection(Collections.playerGuardians).doc('open-p2_sam').set({ groupId: 'open', playerId: 'open-p2', uid: 'sam', relation: 'self' });
      for (const uid of ['ada', 'sam']) {
        await expect(run(players.proposePlayer, uid, { groupId: 'open', displayName: 'Me Again', relation: 'self' }))
          .rejects.toMatchObject({ message: 'already-a-player' });
      }
      expect((await db().collection(Collections.players).where('displayName', '==', 'Me Again').get()).size).toBe(0);
    });
  });
});

describe('reports about someone promoted (SAFE-1)', () => {
  const report = (id: string, subjectId: string, status = 'open') =>
    db().collection(Collections.reports).doc(id).set({
      groupId: 'open', subjectId, reporterId: 'lee', status, teamVisible: true, createdAt: Timestamp.now(),
    });
  const visible = async (id: string) => (await db().collection(Collections.reports).doc(id).get()).get('teamVisible');

  it('go to the super-admin queue when a member is made an admin', async () => {
    await report('r1', 'sam');
    await report('r2', 'sam', 'dismissed');
    await report('r3', 'lee');
    await run(teams.updateGroupMember, 'pat', { groupId: 'open', uid: 'sam', role: 'admin' });
    expect(await visible('r1')).toBe(false);
    // Closed reports and reports about others stay as they were.
    expect(await visible('r2')).toBe(true);
    expect(await visible('r3')).toBe(true);
  });

  it('go to the super-admin queue when a member is handed the team', async () => {
    await report('r1', 'sam');
    await run(teams.transferOwnership, 'pat', { groupId: 'open', uid: 'sam' });
    expect(await visible('r1')).toBe(false);
  });

  it('go to the super-admin queue when the admin panel adds them as an admin (ADMIN-4)', async () => {
    await report('r1', 'sam');
    await setMemberRole('open', 'sam', 'admin');
    expect(await visible('r1')).toBe(false);
  });
});

describe('the invites callable and the old invite names (#54)', () => {
  it("runs each invite under its old name too, for apps from before it", async () => {
    const old = <T = Record<string, unknown>>(name: string, uid: string | null, data: object, token: object = VERIFIED) =>
      (invites as unknown as Record<string, Callable>)[name].run({
        data,
        ...(uid ? { auth: { uid, token } } : {}),
        rawRequest: { ip: '5.6.7.8' },
      } as never) as Promise<T>;
    const link = await old<{ code: string }>('getTeamInvite', 'ada', { groupId: 'open' });
    expect((await old<{ maxUses: number }>('updateGroupInvite', 'ada', { groupId: 'open', maxUses: 9 })).maxUses).toBe(9);
    expect((await old<{ name: string }>('getInvitePreview', null, { code: link.code })).name).toBeTruthy();
    expect((await old<{ groupId: string }>('redeemInvite', 'lee', { code: link.code })).groupId).toBe('open');
    expect(await isMember('open', 'lee')).toBe(true);
    expect((await old<{ invited: number }>('sendEmailInvites', 'ada', { groupId: 'open', emails: ['kai@example.com'] })).invited).toBe(1);
    const { invites: sent } = await old<{ invites: { code: string }[] }>('listEmailInvites', 'ada', { groupId: 'open' });
    expect(sent).toHaveLength(1);
    await old('resendEmailInvite', 'ada', { code: sent[0].code });
    await old('revokeInvite', 'ada', { code: sent[0].code });
    await old('revokeGroupInvite', 'ada', { groupId: 'open' });
    expect((await old<{ code: string }>('resetGroupInvite', 'ada', { groupId: 'open' })).code).not.toBe(link.code);
  });

  it('shows an invite signed out, a limited number of times an hour from one address', async () => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    const preview = (ip: string) =>
      inviteOp('getInvitePreview').run({ data: { code: link.code }, rawRequest: { ip } } as never) as Promise<{ name: string }>;
    for (let i = 0; i < Limits.invitePreviewsPerIpPerHour; i++) await preview('9.9.9.9');
    await expect(preview('9.9.9.9')).rejects.toMatchObject({ code: 'resource-exhausted' });
    // Another address isn't held up.
    expect((await preview('8.8.8.8')).name).toBeTruthy();
  });

  it("refuses an op it doesn't know, and the others signed out, as their callables did", async () => {
    const signedOut = (data: object) => invites.invites.run({ data, rawRequest: { ip: '1.2.3.4' } } as never);
    await expect(signedOut({ op: 'nope', data: {} })).rejects.toMatchObject({ code: 'invalid-argument', message: 'unknown-op' });
    await expect(signedOut({ op: 'createGroup', data: {} })).rejects.toMatchObject({ message: 'unknown-op' });
    await expect(signedOut({ data: {} })).rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(signedOut({ op: 'getTeamInvite', data: { groupId: 'open' } })).rejects.toMatchObject({ code: 'unauthenticated' });
    await expect(signedOut({ op: 'redeemInvite', data: { code: 'ABCD1234' } })).rejects.toMatchObject({ code: 'unauthenticated' });
  });
});

describe("the team's link (INV-2, §3)", () => {
  it('sets an expiry and use limit keeping the code', async () => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    const updated = await run<{ code: string; maxUses: number; expiresAt: string }>(inviteOp('updateGroupInvite'), 'ada', {
      groupId: 'open', expiresInDays: 7, maxUses: 20,
    });
    expect(updated.code).toBe(link.code);
    expect(updated.maxUses).toBe(20);
    expect(Date.parse(updated.expiresAt) - Date.now()).toBeGreaterThan(6 * 86_400_000);
    const cleared = await run<{ maxUses: number | null; expiresAt: string | null }>(inviteOp('updateGroupInvite'), 'ada', { groupId: 'open' });
    expect(cleared).toMatchObject({ maxUses: null, expiresAt: null });
  });

  it('turns it off until an admin turns a new one on', async () => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    await expect(run(inviteOp('revokeGroupInvite'), 'sam', { groupId: 'open' })).rejects.toMatchObject({ code: 'permission-denied' });
    await run(inviteOp('revokeGroupInvite'), 'ada', { groupId: 'open' });
    expect(await previewInvite(link.code)).toBe('revoked');
    await expect(run(inviteOp('getTeamInvite'), 'sam', { groupId: 'open' })).rejects.toMatchObject({ message: 'link-off' });
    await expect(run(inviteOp('updateGroupInvite'), 'ada', { groupId: 'open', maxUses: 5 })).rejects.toMatchObject({ message: 'link-off' });
    const fresh = await run<{ code: string }>(inviteOp('resetGroupInvite'), 'ada', { groupId: 'open' });
    expect(fresh.code).not.toBe(link.code);
    expect((await run<{ code: string }>(inviteOp('getTeamInvite'), 'sam', { groupId: 'open' })).code).toBe(fresh.code);
  });

  it('stays off when revoked by code from the admin panel (ADMIN-3), and only admins can', async () => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'sam', { groupId: 'open' });
    // Sam opened the link first, but it is the team's: only admins turn it off.
    await expect(run(inviteOp('revokeInvite'), 'sam', { code: link.code })).rejects.toMatchObject({ code: 'permission-denied' });
    await run(inviteOp('revokeInvite'), 'root', { code: link.code }, ROOT);
    expect(await previewInvite(link.code)).toBe('revoked');
    await expect(run(inviteOp('getTeamInvite'), 'sam', { groupId: 'open' })).rejects.toMatchObject({ message: 'link-off' });
    await expect(run(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' })).rejects.toMatchObject({ message: 'link-off' });
    const fresh = await run<{ code: string }>(inviteOp('resetGroupInvite'), 'ada', { groupId: 'open' });
    expect(fresh.code).not.toBe(link.code);
    expect((await run<{ code: string }>(inviteOp('getTeamInvite'), 'sam', { groupId: 'open' })).code).toBe(fresh.code);
  });

  it("reads as gone while a super admin has the team archived (#203), and works again once it's restored", async () => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    await groups().doc('open').update({ hiddenAt: Timestamp.now() });
    expect(await previewInvite(link.code)).toBe('unknown');
    await expect(run(inviteOp('redeemInvite'), 'lee', { code: link.code })).rejects.toMatchObject({ code: 'not-found', message: 'unknown' });
    expect(await isMember('open', 'lee')).toBe(false);
    await groups().doc('open').update({ hiddenAt: null });
    expect(await previewInvite(link.code)).toMatchObject({ groupId: 'open' });
  });

  it("shows the team's logo in the preview (INV-5)", async () => {
    const path = 'groups/open/logo.jpg';
    await storage().bucket().file(path).save(Buffer.from('logo'), {
      contentType: 'image/jpeg',
      metadata: { metadata: { firebaseStorageDownloadTokens: 'tok' } },
    });
    await groups().doc('open').update({ photoPath: path });
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    const preview = (await previewInvite(link.code)) as { logoUrl: string | null };
    expect(preview.logoUrl).toContain('tok');
    await groups().doc('open').update({ photoPath: null });
    expect(((await previewInvite(link.code)) as { logoUrl: string | null }).logoUrl).toBeNull();
  });

  it("gives link previews the team's name and logo, and sends people on (task 140)", async () => {
    const path = 'groups/open/logo.jpg';
    await storage().bucket().file(path).save(Buffer.from('logo'), {
      contentType: 'image/jpeg',
      metadata: { metadata: { firebaseStorageDownloadTokens: 'tok' } },
    });
    await groups().doc('open').update({ photoPath: path, name: 'Thunder U14' });
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    const open = async (url: string, agent: string, method = 'GET') => {
      const out = { status: 0, headers: {} as Record<string, string>, body: '', location: '' };
      const res = {
        status(code: number) {
          out.status = code;
          return res;
        },
        set(name: string, value: string) {
          out.headers[name.toLowerCase()] = value;
          return res;
        },
        type(value: string) {
          out.headers['content-type'] = value;
          return res;
        },
        send(text: string) {
          out.body = text;
          return res;
        },
        redirect(code: number, location: string) {
          out.status = code;
          out.location = location;
          return res;
        },
      };
      const [pathname] = url.split('?');
      await (invites.joinPage as unknown as (req: object, res: object) => Promise<void>)(
        { method, path: pathname, originalUrl: url, ip: '203.0.113.9', get: (h: string) => (h === 'user-agent' ? agent : undefined) },
        res,
      );
      return out;
    };
    // A person goes on to the app's join page, the query kept.
    const person = await open(`/join/${link.code}?via=qr`, 'Mozilla/5.0 (iPhone) Safari/604.1');
    expect(person.status).toBe(302);
    expect(person.location).toBe(`/app/join/${link.code}?via=qr`);
    expect(person.headers['cache-control']).toBe('no-store');
    expect(person.headers.vary).toBe('User-Agent');
    // A preview gets the team.
    const preview = await open(`/join/${link.code}`, 'facebookexternalhit/1.1');
    expect(preview.status).toBe(200);
    expect(preview.headers['content-type']).toBe('text/html; charset=utf-8');
    expect(preview.body).toContain('<meta property="og:title" content="Join Thunder U14 on BattlePlan">');
    expect(preview.body).toContain('Ada Admin invited you');
    expect(preview.body).toMatch(/og:image" content="[^"]*tok/);
    // Apple's badge from the website's own images, on to the App Store (task 353).
    expect(preview.body).toMatch(/<a href="https:\/\/apps\.apple\.com\/app\/id6823884728"><img src="https:\/\/[^"]+\/images\/app-store-badge\.svg"/);
    expect((await open(`/join/${link.code}`, 'WhatsApp/2', 'HEAD')).body).toBe('');
    // A link that doesn't work, or no code: BattlePlan's own preview.
    await run(inviteOp('revokeGroupInvite'), 'ada', { groupId: 'open' });
    const revoked = await open(`/join/${link.code}`, 'Twitterbot/1.0');
    expect(revoked.body).toContain('Join your team on BattlePlan');
    expect(revoked.body).not.toContain('Thunder');
    expect((await open('/join/', 'Twitterbot/1.0')).body).toContain('images/og.jpg');
    expect((await open('/join/', 'Mozilla/5.0')).location).toBe('/app/join');
  });
});

describe('the icon color on memberships (SET-8)', () => {
  const colorOf = async (g: string, uid: string) => (await members().doc(`${g}_${uid}`).get()).get('avatarColor');
  const profile = { displayName: 'Lee Kim', photoPath: null };
  // Runs onUserUpdated with an event's before and after, as Firestore would
  // deliver it; after.ref is the live profile.
  const userUpdated = (before: object, after: object) =>
    (onUserUpdated as unknown as { run: (e: object) => Promise<void> }).run({
      data: {
        before: { data: () => before },
        after: { data: () => after, ref: db().collection(Collections.users).doc('lee') },
      },
      params: { uid: 'lee' },
    });
  beforeEach(async () => {
    await db().collection(Collections.users).doc('lee').update({ avatarColor: 'grape' });
  });

  it('a change reaches every membership', async () => {
    await members().doc('open_lee').set({ groupId: 'open', uid: 'lee', role: 'member', displayName: 'Lee Kim', photoPath: null });
    await members().doc('archived_lee').set({ groupId: 'archived', uid: 'lee', role: 'member', displayName: 'Lee Kim', photoPath: null });
    await db().collection(Collections.users).doc('lee').update({ avatarColor: 'mint' });
    await userUpdated({ ...profile, avatarColor: 'grape' }, { ...profile, avatarColor: 'mint' });
    expect(await colorOf('open', 'lee')).toBe('mint');
    expect(await colorOf('archived', 'lee')).toBe('mint');
  });

  it('a late run for an older change copies the newest color', async () => {
    await members().doc('open_lee').set({ groupId: 'open', uid: 'lee', role: 'member', displayName: 'Lee Kim', photoPath: null });
    // Mint, then cherry: cherry's run finished first, and mint's comes late.
    await db().collection(Collections.users).doc('lee').update({ avatarColor: 'cherry' });
    await userUpdated({ ...profile, avatarColor: 'mint' }, { ...profile, avatarColor: 'cherry' });
    await userUpdated({ ...profile, avatarColor: 'grape' }, { ...profile, avatarColor: 'mint' });
    expect(await colorOf('open', 'lee')).toBe('cherry');
  });

  it('joining with the team link copies it', async () => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    await run(inviteOp('redeemInvite'), 'lee', { code: link.code });
    expect(await colorOf('open', 'lee')).toBe('grape');
  });

  it('adding by email copies it, and a new account has none', async () => {
    await run(teams.addMemberByEmail, 'pat', {
      groupId: 'open',
      entries: [{ email: 'lee@example.com' }, { name: 'Nia Park', email: 'nia@example.com' }],
    });
    expect(await colorOf('open', 'lee')).toBe('grape');
    const nia = (await members().where('groupId', '==', 'open').where('displayName', '==', 'Nia Park').get()).docs[0];
    expect(nia.get('avatarColor')).toBeNull();
  });

  it('a guardian added with a player copies it', async () => {
    await run(players.addPlayers, 'pat', {
      groupId: 'open',
      players: [{ name: 'Leo', guardians: [{ email: 'lee@example.com' }] }],
    });
    expect(await colorOf('open', 'lee')).toBe('grape');
  });

  it('a guardian invited by email copies it', async () => {
    await run(players.inviteGuardian, 'pat', { groupId: 'open', playerId: 'open-p1', email: 'lee@example.com' });
    expect(await colorOf('open', 'lee')).toBe('grape');
  });

  it("a link that adds the membership copies the person's color", async () => {
    await service.linkGuardian(
      'open',
      'open-p1',
      { uid: 'lee', displayName: 'Lee Kim', photoPath: null, avatarColor: 'grape' },
      'pat',
      'guardian',
    );
    expect(await colorOf('open', 'lee')).toBe('grape');
  });
});

describe("a profile's phone number reaches the teams that share one (#157)", () => {
  const contacts = () => db().collection(Collections.memberContacts);
  const shared = async (g: string) => (await contacts().doc(`${g}_lee`).get()).data();
  const userUpdated = (before: object, after: object) =>
    (onUserUpdated as unknown as { run: (e: object) => Promise<void> }).run({
      data: {
        before: { data: () => before },
        after: { data: () => after, ref: db().collection(Collections.users).doc('lee') },
      },
      params: { uid: 'lee' },
    });
  const profile = { displayName: 'Lee Kim', photoPath: null };
  const at = Timestamp.fromMillis(Date.now() - 60_000);
  beforeEach(async () => {
    // A phone and an email on open, a phone alone on archived, an email
    // alone on suspended, and a phone on someone else's.
    await contacts().doc('open_lee').set({ groupId: 'open', uid: 'lee', phone: '225 555 0100', email: 'lee@example.com', updatedAt: at });
    await contacts().doc('archived_lee').set({ groupId: 'archived', uid: 'lee', phone: '225 555 0177', email: null, updatedAt: at });
    await contacts().doc('suspended_lee').set({ groupId: 'suspended', uid: 'lee', phone: null, email: 'lee@example.com', updatedAt: at });
    await contacts().doc('open_sam').set({ groupId: 'open', uid: 'sam', phone: '225 555 0123', email: null, updatedAt: at });
  });

  it('a new number replaces every shared phone, and leaves teams sharing only an email alone', async () => {
    await db().collection(Collections.users).doc('lee').update({ phone: '225 555 0199' });
    await userUpdated({ ...profile, phone: '225 555 0100' }, { ...profile, phone: '225 555 0199' });
    expect(await shared('open')).toMatchObject({ phone: '225 555 0199', email: 'lee@example.com' });
    expect((await shared('open'))!.updatedAt.toMillis()).toBeGreaterThan(at.toMillis());
    expect(await shared('archived')).toMatchObject({ phone: '225 555 0199', email: null });
    expect(await shared('suspended')).toMatchObject({ phone: null, email: 'lee@example.com' });
    expect((await contacts().doc('open_sam').get()).get('phone')).toBe('225 555 0123');
  });

  it('removing it takes the phone off, and deletes a record left with nothing', async () => {
    await db().collection(Collections.users).doc('lee').update({ phone: null });
    await userUpdated({ ...profile, phone: '225 555 0100' }, { ...profile, phone: null });
    expect(await shared('open')).toMatchObject({ phone: null, email: 'lee@example.com' });
    expect(await shared('archived')).toBeUndefined();
    expect(await shared('suspended')).toMatchObject({ phone: null, email: 'lee@example.com' });
  });

  it('a late run for an older change copies the newest number', async () => {
    await db().collection(Collections.users).doc('lee').update({ phone: '225 555 0142' });
    await userUpdated({ ...profile, phone: '225 555 0100' }, { ...profile, phone: '225 555 0199' });
    expect((await shared('open'))!.phone).toBe('225 555 0142');
  });

  it("a change to anything else leaves the shared phones as they are", async () => {
    await db().collection(Collections.users).doc('lee').update({ phone: '225 555 0199', themeMode: 'dark' });
    await userUpdated({ ...profile, themeMode: 'system' }, { ...profile, themeMode: 'dark' });
    expect((await shared('open'))!.phone).toBe('225 555 0100');
  });
});

describe('the chat says who joined (CHAT-10, #101)', () => {
  const joinLines = async (uid: string) =>
    (await db().collection(Collections.messages).where('systemEvent.actorId', '==', uid).get()).docs
      .filter((d) => d.get('systemEvent.kind') === 'joined')
      .map((d) => d.get('text'));
  const userUpdated = (before: object, after: object) =>
    (onUserUpdated as unknown as { run: (e: object) => Promise<void> }).run({
      data: {
        before: { data: () => before },
        after: { data: () => after, ref: db().collection(Collections.users).doc('lee') },
      },
      params: { uid: 'lee' },
    });

  it('joining with the link names them, by their Google or Apple name while their profile has none', async () => {
    await db().collection(Collections.users).doc('lee').update({ displayName: '' });
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    await run(inviteOp('redeemInvite'), 'lee', { code: link.code }, { ...VERIFIED, name: 'Lee K.' });
    expect(await joinLines('lee')).toEqual(['Lee K. joined']);
  });

  it('"Someone joined" names them once they have a name, and the preview shows it', async () => {
    await db().collection(Collections.users).doc('lee').update({ displayName: '' });
    const messages = db().collection(Collections.messages);
    // Older lines: someone else's, and one of theirs that isn't a join.
    const older = Timestamp.fromMillis(Date.now() - 60_000);
    await messages.doc('samJoined').set({
      groupId: 'open', type: 'system', text: 'Sam Rivera joined', createdAt: older,
      systemEvent: { kind: 'joined', actorId: 'sam', targetId: null },
    });
    await messages.doc('leeAdmin').set({
      groupId: 'open', type: 'system', text: 'Someone is now an admin', createdAt: older,
      systemEvent: { kind: 'madeAdmin', actorId: 'lee', targetId: null },
    });
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    await run(inviteOp('redeemInvite'), 'lee', { code: link.code });
    expect(await joinLines('lee')).toEqual(['Someone joined']);
    await db().collection(Collections.users).doc('lee').update({ displayName: 'Lee Kim' });
    await userUpdated({ displayName: '', photoPath: null }, { displayName: 'Lee Kim', photoPath: null });
    expect(await joinLines('lee')).toEqual(['Lee Kim joined']);
    expect((await messages.doc('samJoined').get()).get('text')).toBe('Sam Rivera joined');
    expect((await messages.doc('leeAdmin').get()).get('text')).toBe('Someone is now an admin');
    expect((await groups().doc('open').get()).get('lastMessagePreview')).toMatchObject({ text: 'Lee Kim joined' });
    // A later change of name leaves a line that names them alone.
    await db().collection(Collections.users).doc('lee').update({ displayName: 'Lee K.' });
    await userUpdated({ displayName: 'Lee Kim', photoPath: null }, { displayName: 'Lee K.', photoPath: null });
    expect(await joinLines('lee')).toEqual(['Lee Kim joined']);
  });
});

describe("where team notifications start for people who join (TEAM-5, NOTIF-3)", () => {
  const levelOf = async (g: string, uid: string) => (await members().doc(`${g}_${uid}`).get()).get('notificationLevel');
  const nia = async () =>
    (await members().where('groupId', '==', 'open').where('displayName', '==', 'Nia Park').get()).docs[0];
  /** The level the team's admins picked for new members, as Team admin saves it. */
  const pick = (level: unknown) => groups().doc('open').update({ newMemberNotificationLevel: level });
  const joinWithLink = async (uid: string) => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: 'open' });
    await run(inviteOp('redeemInvite'), uid, { code: link.code });
  };

  it('starts at All activity on a team that picked nothing, or a level it does not know', async () => {
    await joinWithLink('lee');
    expect(await levelOf('open', 'lee')).toBe('all');
    await pick('quiet');
    await run(teams.addMemberByEmail, 'pat', { groupId: 'open', entries: [{ name: 'Nia Park', email: 'nia@example.com' }] });
    expect((await nia()).get('notificationLevel')).toBe('all');
  });

  it('joining with the team link or an email invite starts at the level the admins picked', async () => {
    await pick('none');
    await joinWithLink('lee');
    expect(await levelOf('open', 'lee')).toBe('none');
    await person('kai', 'Kai Lane');
    const code = await createEmailInvite('open', 'kai@example.com', 'ada');
    await run(inviteOp('redeemInvite'), 'kai', { code }, { ...VERIFIED, email: 'kai@example.com' });
    expect(await levelOf('open', 'kai')).toBe('none');
    // Nobody already on the team changes, and joining again changes nothing.
    expect(await levelOf('open', 'sam')).toBeUndefined();
    await members().doc('open_lee').update({ notificationLevel: 'all' });
    await joinWithLink('lee');
    expect(await levelOf('open', 'lee')).toBe('all');
  });

  it('adding by email starts there, for accounts and new emails alike', async () => {
    await pick('important');
    await run(teams.addMemberByEmail, 'pat', {
      groupId: 'open',
      entries: [{ email: 'lee@example.com' }, { name: 'Nia Park', email: 'nia@example.com' }],
    });
    expect(await levelOf('open', 'lee')).toBe('important');
    expect((await nia()).get('notificationLevel')).toBe('important');
  });

  it('a guardian added with a player, or invited by email, starts there', async () => {
    await pick('none');
    await run(players.addPlayers, 'pat', {
      groupId: 'open',
      players: [{ name: 'Leo', guardians: [{ email: 'lee@example.com' }] }],
    });
    expect(await levelOf('open', 'lee')).toBe('none');
    await run(players.inviteGuardian, 'pat', { groupId: 'open', playerId: 'open-p1', email: 'root@example.com' });
    expect(await levelOf('open', 'root')).toBe('none');
  });

  it('a link that adds the membership starts there; one for a member leaves theirs', async () => {
    await pick('important');
    await service.linkGuardian('open', 'open-p1', { uid: 'lee', displayName: 'Lee Kim', photoPath: null }, 'pat', 'guardian');
    expect(await levelOf('open', 'lee')).toBe('important');
    await members().doc('open_sam').update({ notificationLevel: 'all' });
    await service.linkGuardian('open', 'open-p1', { uid: 'sam', displayName: 'sam', photoPath: null }, 'pat', 'guardian');
    expect(await levelOf('open', 'sam')).toBe('all');
  });
});

describe("Reset for everyone: each member's own color scheme (SET-2, #73)", () => {
  const schemeOf = async (g: string, uid: string) => (await members().doc(`${g}_${uid}`).get()).get('colorScheme');

  beforeEach(async () => {
    await groups().doc('open').update({ colorScheme: 'navy' });
    await members().doc('open_pat').update({ colorScheme: 'army' });
    await members().doc('open_sam').update({ colorScheme: 'dark' });
    await members().doc('archived_sam').update({ colorScheme: 'light' });
  });

  it("takes back every pick on the team, and only there, keeping the team's own default, audited", async () => {
    await expect(run(teams.resetColorSchemes, 'ada', { groupId: 'open' })).resolves.toEqual({ reset: 2 });
    for (const uid of ['pat', 'ada', 'sam']) expect(await schemeOf('open', uid)).toBeUndefined();
    // Another team's pick, and the team's default, stay.
    expect(await schemeOf('archived', 'sam')).toBe('light');
    expect((await groups().doc('open').get()).get('colorScheme')).toBe('navy');
    const logs = await db().collection(Collections.auditLogs).where('action', '==', 'resetColorSchemes').get();
    expect(logs.docs.map((d) => [d.get('actorId'), d.get('groupId'), d.get('after')])).toEqual([
      ['ada', 'open', { reset: 2 }],
    ]);
    // Again: nothing left to take back.
    await expect(run(teams.resetColorSchemes, 'pat', { groupId: 'open' })).resolves.toEqual({ reset: 0 });
  });

  it('takes back what a pick was made over too, and leaves a special edition scheme on (#200)', async () => {
    const since = Timestamp.fromMillis(Date.UTC(2026, 11, 20, 15));
    await groups().doc('open').update({ specialScheme: { scheme: 'uglysweatergreen', since, by: 'root' } });
    // sam picked over the special edition; pat's pick is from before it.
    await members().doc('open_sam').update({ colorScheme: 'sky', colorSchemeOver: since.toMillis() });
    await expect(run(teams.resetColorSchemes, 'ada', { groupId: 'open' })).resolves.toEqual({ reset: 2 });
    for (const uid of ['pat', 'sam']) {
      const m = (await members().doc(`open_${uid}`).get()).data()!;
      expect(m).not.toHaveProperty('colorScheme');
      expect(m).not.toHaveProperty('colorSchemeOver');
    }
    // Only a super admin turns the special edition off.
    const team = (await groups().doc('open').get()).data()!;
    expect(team.specialScheme).toMatchObject({ scheme: 'uglysweatergreen', by: 'root' });
    expect(team.colorScheme).toBe('navy');
  });

  it("is its admins' and super admins', on a team that takes changes", async () => {
    await expect(run(teams.resetColorSchemes, 'sam', { groupId: 'open' })).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(run(teams.resetColorSchemes, 'lee', { groupId: 'open' })).rejects.toMatchObject({ code: 'permission-denied' });
    expect(await schemeOf('open', 'sam')).toBe('dark');
    await expect(run(teams.resetColorSchemes, 'pat', { groupId: 'archived' })).rejects.toMatchObject({ message: 'team-archived' });
    expect(await schemeOf('archived', 'sam')).toBe('light');
    await expect(run(teams.resetColorSchemes, 'root', { groupId: 'open' }, ROOT)).resolves.toEqual({ reset: 2 });
  });

  it('pages through a big team', async () => {
    const batch = db().batch();
    for (let i = 0; i < 450; i++) {
      batch.set(members().doc(`open_m${i}`), { groupId: 'open', uid: `m${i}`, role: 'member', colorScheme: i % 3 ? 'light' : null });
    }
    await batch.commit();
    // 300 of the 450 picked one, and pat and sam.
    await expect(run(teams.resetColorSchemes, 'pat', { groupId: 'open' })).resolves.toEqual({ reset: 302 });
    const left = await members().where('groupId', '==', 'open').where('colorScheme', '==', 'light').count().get();
    expect(left.data().count).toBe(0);
  });
});

describe("a team's admins turn a special edition theme on and off (#208)", () => {
  const on = (uid: string, groupId = 'open', token: object = VERIFIED) =>
    run(teams.setTeamSpecialScheme, uid, { groupId, scheme: 'uglysweatergreen' }, token);
  const off = (uid: string, groupId = 'open', token: object = VERIFIED) =>
    run(teams.setTeamSpecialScheme, uid, { groupId, scheme: null }, token);
  const specialOf = async (g = 'open') => (await groups().doc(g).get()).get('specialScheme');
  const audits = async () =>
    (await db().collection(Collections.auditLogs).where('action', '==', 'setTeamSpecialScheme').get()).docs.map((d) => [
      d.get('actorId'),
      d.get('groupId'),
      d.get('before'),
      d.get('after'),
    ]);

  beforeEach(async () => {
    await groups().doc('open').update({ plan: 'premium', colorScheme: 'navy' });
    await members().doc('open_sam').update({ colorScheme: 'dark' });
  });

  it("on a Premium team, its admins turn it on and off, as a super admin would, audited", async () => {
    const before = Date.now();
    await expect(on('ada')).resolves.toEqual({ scheme: 'uglysweatergreen' });
    const special = await specialOf();
    expect(special).toMatchObject({ scheme: 'uglysweatergreen', by: 'ada' });
    expect((special.since as Timestamp).toMillis()).toBeGreaterThanOrEqual(before - 1000);
    // The team's default and each member's pick are left as they were.
    expect((await groups().doc('open').get()).get('colorScheme')).toBe('navy');
    expect((await members().doc('open_sam').get()).get('colorScheme')).toBe('dark');
    // On again changes nothing: not its time, and no second audit entry.
    await expect(on('pat')).resolves.toEqual({ scheme: 'uglysweatergreen' });
    expect(await specialOf()).toEqual(special);
    await expect(off('pat')).resolves.toEqual({ scheme: null });
    expect(await specialOf()).toBeUndefined();
    await expect(off('pat')).resolves.toEqual({ scheme: null });
    expect(await audits()).toEqual(
      expect.arrayContaining([
        ['ada', 'open', { specialScheme: null }, { specialScheme: 'uglysweatergreen' }],
        ['pat', 'open', { specialScheme: 'uglysweatergreen' }, { specialScheme: null }],
      ]),
    );
    expect(await audits()).toHaveLength(2);
  });

  it("only on a plan that has them, and turning one off always works", async () => {
    for (const plan of ['pro', 'free', null]) {
      await groups().doc('open').update({ plan });
      await expect(on('pat')).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-in-plan' });
    }
    expect(await specialOf()).toBeUndefined();
    // One left on from before the team moved plans still turns off.
    await groups().doc('open').update({ specialScheme: { scheme: 'uglysweatergreen', since: Timestamp.now(), by: 'root' } });
    await expect(off('ada')).resolves.toEqual({ scheme: null });
    expect(await specialOf()).toBeUndefined();
    // What each plan has is config/app.plans (#205): Pro given them takes one.
    await groups().doc('open').update({ plan: 'pro' });
    await db().collection(Collections.config).doc('app').set({ plans: { pro: { specialSchemes: true } } });
    await expect(on('ada')).resolves.toEqual({ scheme: 'uglysweatergreen' });
  });

  it("is its admins' and super admins', on a team that takes changes, and only the special editions", async () => {
    for (const uid of ['sam', 'lee']) await expect(on(uid)).rejects.toMatchObject({ code: 'permission-denied' });
    await groups().doc('archived').update({ plan: 'premium' });
    await expect(on('pat', 'archived')).rejects.toMatchObject({ message: 'team-archived' });
    expect(await specialOf()).toBeUndefined();
    // A color scheme anyone may pick isn't one.
    for (const scheme of ['navy', 'light', 'nope']) {
      await expect(run(teams.setTeamSpecialScheme, 'pat', { groupId: 'open', scheme })).rejects.toMatchObject({
        code: 'invalid-argument',
      });
    }
    await expect(on('root', 'open', ROOT)).resolves.toEqual({ scheme: 'uglysweatergreen' });
    expect(await specialOf()).toMatchObject({ by: 'root' });
  });
});

describe("a member's account email and profile phone on their card, for the team's admins and coaches (TEAM-3, tasks 621 and 622)", () => {
  const emailOf = (caller: string, uid: string, groupId = 'open', token: object = VERIFIED) =>
    run(teams.memberAccountContact, caller, { groupId, uid }, token);

  it("the team's owner and admins read anyone's on the team, their own too", async () => {
    for (const caller of ['pat', 'ada']) {
      await expect(emailOf(caller, 'sam')).resolves.toEqual({ email: 'sam@example.com', phone: null });
      await expect(emailOf(caller, 'pat')).resolves.toEqual({ email: 'pat@example.com', phone: null });
    }
    await expect(emailOf('ada', 'ada')).resolves.toEqual({ email: 'ada@example.com', phone: null });
  });

  it("the number on their profile, whether or not they share it with the team (#157)", async () => {
    await db().collection(Collections.users).doc('sam').update({ phone: ' (225) 555-0123 ' });
    await expect(emailOf('ada', 'sam')).resolves.toEqual({ email: 'sam@example.com', phone: '(225) 555-0123' });
    // A coach is told it too.
    await members().doc('open_lee').set({ groupId: 'open', uid: 'lee', role: 'member', coach: true, displayName: 'Lee Kim' });
    await expect(emailOf('lee', 'sam')).resolves.toEqual({ email: 'sam@example.com', phone: '(225) 555-0123' });
    // Blank is none, and so is an account with no profile.
    await db().collection(Collections.users).doc('sam').update({ phone: '  ' });
    await expect(emailOf('ada', 'sam')).resolves.toEqual({ email: 'sam@example.com', phone: null });
    await db().collection(Collections.users).doc('sam').delete();
    await expect(emailOf('ada', 'sam')).resolves.toEqual({ email: 'sam@example.com', phone: null });
  });

  it("the profile's email wins, else the sign-in's, else none", async () => {
    // A verified change of the sign-in email reaches the profile (AUTH-8).
    await db().collection(Collections.users).doc('sam').update({ email: 'sam.rivera@example.com' });
    await expect(emailOf('pat', 'sam')).resolves.toEqual({ email: 'sam.rivera@example.com', phone: null });
    await db().collection(Collections.users).doc('sam').update({ email: null });
    await expect(emailOf('pat', 'sam')).resolves.toEqual({ email: 'sam@example.com', phone: null });
    // An account with no email at all (a phone sign-in, say), or one that's gone.
    await auth().createUser({ uid: 'kit', displayName: 'Kit' });
    await db().collection(Collections.users).doc('kit').set({ displayName: 'Kit', status: 'active' });
    await members().doc('open_kit').set({ groupId: 'open', uid: 'kit', role: 'member', displayName: 'Kit' });
    await expect(emailOf('pat', 'kit')).resolves.toEqual({ email: null, phone: null });
    await auth().deleteUser('sam');
    await db().collection(Collections.users).doc('sam').delete();
    await expect(emailOf('pat', 'sam')).resolves.toEqual({ email: null, phone: null });
  });

  it("its coaches read them too, on a team with players", async () => {
    await members().doc('open_sam').update({ coach: true });
    await expect(emailOf('sam', 'ada')).resolves.toEqual({ email: 'ada@example.com', phone: null });
    await expect(emailOf('sam', 'sam')).resolves.toEqual({ email: 'sam@example.com', phone: null });
    // A basic group has no coaches (TEAM-14), whatever its memberships say.
    await groups().doc('open').update({ kind: 'group' });
    await expect(emailOf('sam', 'ada')).rejects.toMatchObject({ code: 'failed-precondition', message: 'no-players' });
    await expect(emailOf('ada', 'sam')).resolves.toEqual({ email: 'sam@example.com', phone: null });
    // No longer a coach, no longer told.
    await groups().doc('open').update({ kind: 'team' });
    await members().doc('open_sam').update({ coach: false });
    await expect(emailOf('sam', 'ada')).rejects.toMatchObject({ code: 'permission-denied' });
  });

  it("isn't for members, or about someone off the team, or on another team", async () => {
    await expect(emailOf('sam', 'pat')).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(emailOf('sam', 'sam')).rejects.toMatchObject({ code: 'permission-denied' });
    // lee is on no team: an admin of this one can't look anyone up by uid.
    await expect(emailOf('lee', 'sam')).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(emailOf('pat', 'lee')).rejects.toMatchObject({ code: 'not-found', message: 'no-member' });
    // No such team: not theirs, which says nothing of whether it exists.
    await expect(emailOf('pat', 'sam', 'nope')).rejects.toMatchObject({ code: 'permission-denied' });
  });

  it('reads on an archived team; super admins read any team, suspended or hidden too', async () => {
    await expect(emailOf('ada', 'sam', 'archived')).resolves.toEqual({ email: 'sam@example.com', phone: null });
    for (const g of ['open', 'suspended', 'hidden']) {
      await expect(emailOf('root', 'sam', g, ROOT)).resolves.toEqual({ email: 'sam@example.com', phone: null });
    }
  });
});
