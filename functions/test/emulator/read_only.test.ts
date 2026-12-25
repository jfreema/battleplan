// Read-only members on the server (SPEC TEAM-18, #218): an admin turns the
// switch on and off, and what ends it (an admin's or the owner's role); the
// calls that write past the security rules refuse them; they come back to a
// team as they left it; and nobody asks them for an answer they can't give:
// not a reminder for whoever hasn't RSVP'd, not Pester mode, not an email.
// What the rules refuse is in rules/read_only.test.ts. Runs against the
// Auth and Firestore emulators with email and FCM faked:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { emailRsvpReminder } from '../../src/answers/handlers.js';
import { answerPage } from '../../src/answers/service.js';
import { deleteMessage, remindUnseen } from '../../src/chat/handlers.js';
import type { Email } from '../../src/email/service.js';
import * as players from '../../src/players/handlers.js';
import { closePoll, votePollForPlayers } from '../../src/polls/handlers.js';
import { repostEvent, saveEventSeries } from '../../src/schedule/handlers.js';
import { pesterTeam } from '../../src/schedule/pester.js';
import { wallTimeToMs } from '../../src/schedule/recurrence.js';
import { auth, db } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import * as teams from '../../src/teams/handlers.js';
import { plansOf } from '../../src/teams/plans.js';
import { removeAccountFromTeams, setMemberRole } from '../../src/teams/service.js';
import { inviteOp } from '../ops.js';

const mail = vi.hoisted(() => ({ sent: [] as Email[] }));
vi.mock('../../src/email/service.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/email/service.js')>()),
  sendEmail: async (email: Email) => {
    mail.sent.push(email);
    return true;
  },
}));
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({ sendEach: async () => ({ responses: [], successCount: 0, failureCount: 0 }) }),
}));

const G = 'thunder';
const DAY = 86_400_000;
const VERIFIED = { email_verified: true };
const ROOT = { superAdmin: true, email_verified: true };
const REFUSED = { code: 'permission-denied', message: 'read-only' };

type Callable = { run: (request: never) => Promise<unknown> };
const run = <T = Record<string, unknown>>(fn: Callable, uid: string, data: object = {}, token: object = VERIFIED) =>
  fn.run({ data, auth: { uid, token }, rawRequest: { ip: '1.2.3.4' } } as never) as Promise<T>;

const members = () => db().collection(Collections.groupMembers);
const memberOf = async (uid: string, g = G) => (await members().doc(`${g}_${uid}`).get()).data();
const groupOf = async (g = G) => (await db().collection(Collections.groups).doc(g).get()).data();
const leftRecord = (uid: string, g = G) => db().collection(Collections.leftReadOnly).doc(`${g}_${uid}`).get();
const setReadOnly = (uid: string, readOnly: boolean, by = 'ada', g = G) =>
  run(teams.updateGroupMember, by, { groupId: g, uid, readOnly });

async function person(uid: string, name: string): Promise<void> {
  const email = `${uid}@example.com`;
  await auth().createUser({ uid, email, displayName: name, emailVerified: true });
  await db().collection(Collections.users).doc(uid).set({
    displayName: name, displayNameLower: name.toLowerCase(), email, emailLower: email, photoPath: null, status: 'active',
    notificationPrefs: {},
  });
}

async function join(g: string, uid: string, role: string, extra: object = {}): Promise<void> {
  await members().doc(`${g}_${uid}`).set({
    groupId: g, uid, role, displayName: uid[0].toUpperCase() + uid.slice(1), photoPath: null, notificationLevel: 'all', ...extra,
  });
}

async function event(id: string, startMs: number, extra: object = {}): Promise<void> {
  await db().collection(Collections.events).doc(id).set({
    groupId: G, title: 'Practice', type: 'practice', description: '', allDay: false, timeZone: 'America/Chicago',
    startAt: Timestamp.fromMillis(startMs), endAt: Timestamp.fromMillis(startMs + 5_400_000),
    location: { name: 'Riverside Park', address: '' }, rsvpEnabled: true, rsvpDeadline: null, reminderOffsets: [],
    canceledAt: null, createdBy: 'pat', ...extra,
  });
}

/** Who has a center item for [key], sorted. */
async function centerFor(key: string): Promise<string[]> {
  const snap = await db().collection(Collections.notifications).get();
  return snap.docs.filter((d) => d.id === `${key}_${d.get('uid')}`).map((d) => d.get('uid') as string).sort();
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Run with npm run emulators:test');
  }
});

// Thunder: pat owns it, ada is an admin, sam and kim are members who are
// both Emma's guardians, and lee isn't on it. Emma has no answer to e1.
beforeEach(async () => {
  const project = process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
  const clear = async (url: string) => expect((await fetch(url, { method: 'DELETE' })).ok).toBe(true);
  await clear(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project}/databases/(default)/documents`);
  await clear(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${project}/accounts`);
  mail.sent.length = 0;
  for (const [uid, name] of [['pat', 'Pat Owner'], ['ada', 'Ada Admin'], ['sam', 'Sam Rivera'], ['kim', 'Kim Rivera'], ['lee', 'Lee Kim']]) {
    await person(uid, name);
  }
  await db().collection(Collections.groups).doc(G).set({
    name: 'Thunder', nameLower: 'thunder', sport: 'soccer', kind: 'team', ownerId: 'pat', memberCount: 4, playerCount: 1,
    color: null, photoPath: null, archivedAt: null, suspendedAt: null, timeZone: 'America/Chicago',
    settings: { membersCanInvite: true, membersCanCreateEvents: true, allowMaybe: true },
    storageBytes: 0, storageQuotaBytes: 1_000_000, createdAt: Timestamp.now(),
  });
  await join(G, 'pat', 'owner');
  await join(G, 'ada', 'admin');
  await join(G, 'sam', 'member');
  await join(G, 'kim', 'member');
  await db().collection(Collections.players).doc('emma').set({ groupId: G, displayName: 'Emma Rivera', status: 'active' });
  await db().collection(Collections.players).doc('ava').set({ groupId: G, displayName: 'Ava Park', status: 'active' });
  for (const uid of ['sam', 'kim']) {
    await db().collection(Collections.playerGuardians).doc(`emma_${uid}`).set({ groupId: G, playerId: 'emma', uid, relation: 'guardian' });
  }
  await event('e1', Date.now() + 3 * DAY);
});

describe('the Read-only switch (TEAM-18)', () => {
  it("is the team's admins' to turn on and off, and audited; a member can't", async () => {
    await setReadOnly('sam', true);
    expect(await memberOf('sam')).toMatchObject({ role: 'member', readOnly: true });
    expect((await groupOf())?.readOnlyCount).toBe(1);
    const audits = await db().collection(Collections.auditLogs).where('action', '==', 'updateGroupMember').get();
    expect(audits.docs[0]?.get('after')).toEqual({ readOnly: true });
    expect(audits.docs[0]?.get('before')).toMatchObject({ readOnly: null });
    for (const uid of ['sam', 'kim']) {
      await expect(setReadOnly('sam', false, uid)).rejects.toMatchObject({ code: 'permission-denied' });
    }
    // Nobody is told: not him, and not the chat.
    expect((await db().collection(Collections.notifications).get()).empty).toBe(true);
    expect((await db().collection(Collections.messages).get()).empty).toBe(true);
    await setReadOnly('sam', false, 'pat');
    expect((await memberOf('sam'))?.readOnly).toBe(false);
    expect((await groupOf())?.readOnlyCount).toBe(0);
  });

  it('turns Coach and Play maker off, and neither goes on until it is off', async () => {
    await run(teams.updateGroupMember, 'ada', { groupId: G, uid: 'sam', coach: true });
    await run(teams.updateGroupMember, 'ada', { groupId: G, uid: 'sam', playMaker: true });
    await setReadOnly('sam', true);
    expect(await memberOf('sam')).toMatchObject({ readOnly: true, coach: false, playMaker: false });
    const refused = { code: 'failed-precondition', message: 'read-only' };
    await expect(run(teams.updateGroupMember, 'ada', { groupId: G, uid: 'sam', coach: true })).rejects.toMatchObject(refused);
    await expect(run(teams.updateGroupMember, 'ada', { groupId: G, uid: 'sam', playMaker: true })).rejects.toMatchObject(refused);
    // Their title is still an admin's to change.
    await run(teams.updateGroupMember, 'ada', { groupId: G, uid: 'sam', title: 'Grandpa' });
    expect(await memberOf('sam')).toMatchObject({ title: 'Grandpa', readOnly: true });
    await setReadOnly('sam', false);
    await run(teams.updateGroupMember, 'ada', { groupId: G, uid: 'sam', coach: true });
    expect(await memberOf('sam')).toMatchObject({ readOnly: false, coach: true });
  });

  it('is for members alone: the owner and admins are refused', async () => {
    const refused = { code: 'failed-precondition', message: 'admins-not-read-only' };
    await expect(setReadOnly('ada', true, 'pat')).rejects.toMatchObject(refused);
    await expect(setReadOnly('pat', true, 'pat')).rejects.toMatchObject(refused);
    await expect(run(teams.updateGroupMember, 'pat', { groupId: G, uid: 'sam', role: 'admin', readOnly: true })).rejects.toMatchObject(refused);
    // An admin who becomes a member again can be, in the same change.
    await run(teams.updateGroupMember, 'pat', { groupId: G, uid: 'ada', role: 'member', readOnly: true });
    expect(await memberOf('ada')).toMatchObject({ role: 'member', readOnly: true });
  });

  it('ends when they become an admin, or the owner', async () => {
    await setReadOnly('sam', true);
    await run(teams.updateGroupMember, 'pat', { groupId: G, uid: 'sam', role: 'admin' });
    expect(await memberOf('sam')).toMatchObject({ role: 'admin', readOnly: false });
    expect((await groupOf())?.readOnlyCount).toBe(0);
    // From the Super Admin Panel too (ADMIN-4).
    await setReadOnly('kim', true);
    await setMemberRole(G, 'kim', 'admin');
    expect(await memberOf('kim')).toMatchObject({ role: 'admin', readOnly: false });
    await join(G, 'lee', 'member', { readOnly: true });
    await run(teams.transferOwnership, 'pat', { groupId: G, uid: 'lee' });
    expect(await memberOf('lee')).toMatchObject({ role: 'owner', readOnly: false });
  });

  it("ends for whoever a deleted account's team goes to (AUTH-10)", async () => {
    await setReadOnly('sam', true);
    await removeAccountFromTeams('pat', { [G]: 'sam' });
    expect(await memberOf('sam')).toMatchObject({ role: 'owner', readOnly: false });
    expect(await groupOf()).toMatchObject({ ownerId: 'sam', memberCount: 3, readOnlyCount: 0 });
  });

  it('works in a basic group too (TEAM-14)', async () => {
    await db().collection(Collections.groups).doc('club').set({ name: 'Club', kind: 'group', ownerId: 'pat', settings: {}, archivedAt: null, suspendedAt: null });
    await join('club', 'pat', 'owner');
    await join('club', 'sam', 'member');
    await setReadOnly('sam', true, 'pat', 'club');
    expect((await memberOf('sam', 'club'))?.readOnly).toBe(true);
    expect((await groupOf('club'))?.readOnlyCount).toBe(1);
  });
});

describe('what the server refuses a read-only member (TEAM-18)', () => {
  /** Calls a member may make, as sam: each works, then is refused once he's read-only. */
  const CALLS: [what: string, fn: Callable, data: object][] = [
    ['claiming a player', players.claimPlayer, { groupId: G, playerId: 'ava', relation: 'guardian' }],
    ['adding a player', players.proposePlayer, { groupId: G, displayName: 'Leo', relation: 'guardian' }],
    ['bringing in a guardian', players.inviteGuardian, { groupId: G, playerId: 'emma', email: 'gran@example.com' }],
    ['calling themselves a parent', players.setGuardianTitle, { groupId: G, playerId: 'emma', title: 'parent' }],
    ['unlinking themselves', players.removeGuardian, { groupId: G, playerId: 'emma', uid: 'sam' }],
    ['getting the invite link', inviteOp('getTeamInvite'), { groupId: G }],
    ['emailing invites', inviteOp('sendEmailInvites'), { groupId: G, emails: ['new@example.com'] }],
    ['listing invites', inviteOp('listEmailInvites'), { groupId: G }],
    ['voting for their player', votePollForPlayers, { pollId: 'theirs', votes: { emma: ['0'] } }],
    ['closing their own poll', closePoll, { pollId: 'theirs' }],
    ['deleting their own message', deleteMessage, { messageId: 'theirs' }],
    ["reminding who hasn't seen it", remindUnseen, { messageId: 'theirs' }],
    ['posting their own event again', repostEvent, { eventId: 'his' }],
    ["emailing who hasn't RSVP'd to it", emailRsvpReminder, { eventId: 'his', dryRun: true }],
  ];

  /** sam's message, which an admin pinned, so he can remind who hasn't seen it (#50). */
  async function postTheirs(): Promise<void> {
    await db().collection(Collections.messages).doc('theirs').set({
      groupId: G, authorId: 'sam', authorName: 'Sam', type: 'text', text: 'Snacks?', attachments: [], reactions: {},
      createdAt: Timestamp.fromMillis(Date.now() - 2 * DAY),
    });
    await db().collection(Collections.groups).doc(G).update({ pinnedMessageIds: ['theirs'] });
  }

  // What sam made while he could: a poll for the players, a message, and an event.
  beforeEach(async () => {
    await db().collection(Collections.polls).doc('theirs').set({
      groupId: G, messageId: 'theirs-poll', createdBy: 'sam', question: 'Saturday or Sunday?', perPlayer: true,
      options: [{ id: '0', text: 'Saturday' }, { id: '1', text: 'Sunday' }], allowMultiple: false, anonymous: false,
      closesAt: null, closedAt: null, voteCounts: {}, voterCount: 0, createdAt: Timestamp.now(),
    });
    await postTheirs();
    await event('his', Date.now() + 2 * DAY, { createdBy: 'sam' });
  });

  it.each(CALLS)('refuses %s', async (_, fn, data) => {
    await run(fn, 'sam', data);
    // As it was before he did, and read-only now.
    await db().collection(Collections.playerGuardians).doc('emma_sam').set({ groupId: G, playerId: 'emma', uid: 'sam', relation: 'guardian' });
    await db().collection(Collections.polls).doc('theirs').update({ closedAt: null });
    await postTheirs();
    await setReadOnly('sam', true);
    await expect(run(fn, 'sam', data)).rejects.toMatchObject(REFUSED);
  });

  it('making a repeating event, and changing one they made', async () => {
    const day = (n: number) => new Date(Date.now() + n * DAY).toISOString().slice(0, 10);
    const template = {
      type: 'practice', title: 'Practice', description: '', location: { name: 'Riverside Park', address: '' }, allDay: false,
      startTime: '18:00', endTime: '19:30', timeZone: 'America/Chicago', rsvpEnabled: true, reminderOffsets: [60],
      notifyTeam: false, postToChat: false,
    };
    const recurrence = { freq: 'daily', interval: 1, byWeekday: [], startDate: day(3), untilDate: day(5), count: null, skipDates: [] };
    const { seriesId } = await run<{ seriesId: string }>(saveEventSeries, 'sam', { action: 'create', groupId: G, recurrence, template });
    const first = (await db().collection(Collections.events).where('seriesId', '==', seriesId).limit(1).get()).docs[0].id;
    await setReadOnly('sam', true);
    await expect(run(saveEventSeries, 'sam', { action: 'create', groupId: G, recurrence, template })).rejects
      .toMatchObject({ code: 'permission-denied' });
    await expect(run(saveEventSeries, 'sam', { action: 'delete', eventId: first, scope: 'this' })).rejects
      .toMatchObject({ code: 'permission-denied' });
    expect((await db().collection(Collections.events).doc(first).get()).exists).toBe(true);
  });

  it('revoking an invite they sent', async () => {
    await run(inviteOp('sendEmailInvites'), 'sam', { groupId: G, emails: ['new@example.com'] });
    const { invites } = await run<{ invites: { code: string }[] }>(inviteOp('listEmailInvites'), 'sam', { groupId: G });
    await setReadOnly('sam', true);
    await expect(run(inviteOp('resendEmailInvite'), 'sam', { code: invites[0].code })).rejects.toMatchObject(REFUSED);
    await expect(run(inviteOp('revokeInvite'), 'sam', { code: invites[0].code })).rejects.toMatchObject(REFUSED);
    // Leaving first doesn't get around it.
    await run(teams.leaveGroup, 'sam', { groupId: G });
    await expect(run(inviteOp('revokeInvite'), 'sam', { code: invites[0].code })).rejects.toMatchObject(REFUSED);
    await run(inviteOp('revokeInvite'), 'ada', { code: invites[0].code });
  });

  it('deleting their own message by leaving the team first, though anyone else who left still may', async () => {
    await setReadOnly('sam', true);
    await run(teams.leaveGroup, 'sam', { groupId: G });
    await expect(run(deleteMessage, 'sam', { messageId: 'theirs' })).rejects.toMatchObject(REFUSED);
    await db().collection(Collections.messages).doc('theirs').update({ authorId: 'kim' });
    await run(teams.leaveGroup, 'kim', { groupId: G });
    await run(deleteMessage, 'kim', { messageId: 'theirs' });
    expect((await db().collection(Collections.messages).doc('theirs').get()).get('deletedAt')).not.toBeNull();
  });

  it('leaves the admins and the player\'s other people able to, and links them to a player if an admin does', async () => {
    await setReadOnly('sam', true);
    await run(votePollForPlayers, 'kim', { pollId: 'theirs', votes: { emma: ['1'] } });
    await run(closePoll, 'ada', { pollId: 'theirs' });
    await run(deleteMessage, 'ada', { messageId: 'theirs' });
    // Adding them to a player is the admins' to do, as before.
    await run(players.inviteGuardian, 'ada', { groupId: G, playerId: 'ava', email: 'sam@example.com' });
    expect((await db().collection(Collections.playerGuardians).doc('ava_sam').get()).exists).toBe(true);
    // And a super admin who is read-only on a team still acts on it (§3).
    await db().collection(Collections.polls).doc('theirs').update({ closedAt: null });
    await run(closePoll, 'sam', { pollId: 'theirs' }, ROOT);
    expect((await db().collection(Collections.polls).doc('theirs').get()).get('closedAt')).not.toBeNull();
  });
});

describe('leaving and coming back (TEAM-18, TEAM-8)', () => {
  const link = async () => (await run<{ code: string }>(inviteOp('getTeamInvite'), 'ada', { groupId: G })).code;

  it("doesn't get anyone out of it: they come back with the team's link read-only, until an admin turns it off", async () => {
    await setReadOnly('sam', true);
    await run(teams.leaveGroup, 'sam', { groupId: G });
    expect(await memberOf('sam')).toBeUndefined();
    expect((await leftRecord('sam')).exists).toBe(true);
    expect(await groupOf()).toMatchObject({ memberCount: 3, readOnlyCount: 0 });
    await run(inviteOp('redeemInvite'), 'sam', { code: await link() });
    expect(await memberOf('sam')).toMatchObject({ role: 'member', readOnly: true });
    expect((await leftRecord('sam')).exists).toBe(false);
    expect(await groupOf()).toMatchObject({ memberCount: 4, readOnlyCount: 1 });
    // Off, they leave and come back like anyone else.
    await setReadOnly('sam', false);
    await run(teams.leaveGroup, 'sam', { groupId: G });
    expect((await leftRecord('sam')).exists).toBe(false);
    await run(inviteOp('redeemInvite'), 'sam', { code: await link() });
    expect((await memberOf('sam'))?.readOnly).toBeUndefined();
  });

  it("nor by a try that's over the team limit, which is undone (TEAM-2)", async () => {
    await setReadOnly('sam', true);
    await run(teams.leaveGroup, 'sam', { groupId: G });
    const batch = db().batch();
    for (let i = 0; i < Limits.groupsPerUserMax; i++) {
      batch.set(db().collection(Collections.groupMembers).doc(`other${i}_sam`), { groupId: `other${i}`, uid: 'sam', role: 'member' });
    }
    await batch.commit();
    const code = await link();
    await expect(run(inviteOp('redeemInvite'), 'sam', { code })).rejects.toMatchObject({ message: 'too-many-teams' });
    expect(await memberOf('sam')).toBeUndefined();
    await db().collection(Collections.groupMembers).doc('other0_sam').delete();
    await run(inviteOp('redeemInvite'), 'sam', { code });
    expect((await memberOf('sam'))?.readOnly).toBe(true);
  });

  it('nor when an admin adds them by email, or as a guardian', async () => {
    for (const uid of ['sam', 'kim']) {
      await setReadOnly(uid, true);
      await run(teams.leaveGroup, uid, { groupId: G });
    }
    await run(teams.addMemberByEmail, 'pat', { groupId: G, entries: [{ email: 'sam@example.com' }, { email: 'lee@example.com' }] });
    expect((await memberOf('sam'))?.readOnly).toBe(true);
    expect((await memberOf('lee'))?.readOnly).toBeUndefined();
    await run(players.inviteGuardian, 'ada', { groupId: G, playerId: 'ava', email: 'kim@example.com' });
    expect((await memberOf('kim'))?.readOnly).toBe(true);
    expect((await leftRecord('sam')).exists || (await leftRecord('kim')).exists).toBe(false);
    expect(await groupOf()).toMatchObject({ memberCount: 5, readOnlyCount: 2 });
  });

  it('is forgotten when an admin removed them, and with their account', async () => {
    await setReadOnly('sam', true);
    await run(teams.removeMember, 'ada', { groupId: G, uid: 'sam' });
    expect((await leftRecord('sam')).exists).toBe(false);
    await setReadOnly('kim', true);
    await run(teams.leaveGroup, 'kim', { groupId: G });
    await removeAccountFromTeams('kim', {});
    expect((await leftRecord('kim')).exists).toBe(false);
  });
});

describe('nobody asks a read-only member to answer (TEAM-18)', () => {
  it("a reminder for whoever hasn't RSVP'd goes to the player's other guardian, and one for everyone to both (SCHED-8)", async () => {
    await setReadOnly('sam', true);
    const asked = await run<{ messageId: string }>(repostEvent, 'ada', { eventId: 'e1', audience: 'unanswered' });
    expect(await centerFor(`e1_repost_${asked.messageId}`)).toEqual(['kim']);
    await event('e2', Date.now() + 3 * DAY);
    const told = await run<{ messageId: string }>(repostEvent, 'ada', { eventId: 'e2', audience: 'everyone' });
    expect(await centerFor(`e2_repost_${told.messageId}`)).toContain('sam');
  });

  it('in a basic group, it leaves them out too (TEAM-14)', async () => {
    await db().collection(Collections.groups).doc(G).update({ kind: 'group' });
    await setReadOnly('sam', true);
    const { messageId } = await run<{ messageId: string }>(repostEvent, 'ada', { eventId: 'e1', audience: 'unanswered' });
    expect(await centerFor(`e1_repost_${messageId}`)).toEqual(['kim', 'pat']);
  });

  it('Pester mode neither pushes nor emails them (SCHED-16)', async () => {
    await db().collection(Collections.groups).doc(G).update({ plan: 'premium', pesterMode: true });
    const six = wallTimeToMs('2027-01-13', '18:00', 'America/Chicago');
    await event('late', six, { reminderOffsets: [] });
    await setReadOnly('sam', true);
    // Two days before, at the event's own hour.
    await pesterTeam(await db().collection(Collections.groups).doc(G).get(), six - 2 * DAY, plansOf(undefined));
    const items = (await db().collection(Collections.notifications).get()).docs.map((d) => String(d.get('uid')));
    expect(items).toContain('kim');
    expect(items).not.toContain('sam');
    expect(mail.sent.map((e) => e.to)).toEqual(['kim@example.com']);
  });

  it("the email to people who haven't RSVP'd isn't sent to them, and an old one's buttons no longer answer (SCHED-14)", async () => {
    await run(emailRsvpReminder, 'ada', { eventId: 'e1' });
    expect(mail.sent.map((e) => e.to).sort()).toEqual(['kim@example.com', 'sam@example.com']);
    const token = /\/a\/([A-Za-z0-9_-]{43})\?s=going/.exec(mail.sent.find((e) => e.to === 'sam@example.com')?.text ?? '')?.[1] ?? '';
    expect(token).not.toBe('');
    await setReadOnly('sam', true);
    for (const method of ['GET', 'POST']) {
      const page = await answerPage(`/a/${token}`, method, { s: 'going' }, { 'status-0': 'going', 'note-0': '' });
      expect(page.status).toBe(403);
      expect(page.html).toContain('read-only');
    }
    expect((await db().collection(Collections.rsvps).get()).empty).toBe(true);
    mail.sent.length = 0;
    await event('e2', Date.now() + 3 * DAY);
    await run(emailRsvpReminder, 'ada', { eventId: 'e2' });
    expect(mail.sent.map((e) => e.to)).toEqual(['kim@example.com']);
  });
});
