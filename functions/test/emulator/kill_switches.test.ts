// The Super Admin Panel's kill switches (#206, ADMIN-20; the owner
// 2026-12-21: "add a kill switch section to the super admin panel ... I
// would like individual kill switch toggles", and then "add kill switches
// for each login type supported, instead of a single disable logins switch
// (google, apple, internal)"): turning one on and off, audited, and each
// stopping what it names on the server, for everyone but a super admin
// where that's how it is. Runs against the Auth and Firestore emulators
// with FCM, the email provider and Google faked:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import type { TokenMessage } from 'firebase-admin/messaging';
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import * as accounts from '../../src/accounts/handlers.js';
import { findOrProvisionUser } from '../../src/accounts/service.js';
import { openDirectChat } from '../../src/chat/handlers.js';
import { sendEmail } from '../../src/email/service.js';
import { send, type NotifyInput } from '../../src/notify/service.js';
import { addPlayers, inviteGuardian } from '../../src/players/handlers.js';
import { placeAddress } from '../../src/schedule/handlers.js';
import { auth, db } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';
import { addMemberByEmail, createGroup } from '../../src/teams/handlers.js';
import { adminOp, inviteOp } from '../ops.js';

// FCM stand-in: records every push.
const fcm = vi.hoisted(() => ({ sent: [] as TokenMessage[] }));
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({
    sendEach: async (messages: TokenMessage[]) => {
      fcm.sent.push(...messages);
      const responses = messages.map((m) => ({ success: true, messageId: `id-${m.token}` }));
      return { responses, successCount: responses.length, failureCount: 0 };
    },
  }),
}));

const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
const realFetch = globalThis.fetch;
const wasEmulator = process.env.FUNCTIONS_EMULATOR;
/** Who the email provider was asked to send to. */
const delivered: string[] = [];
/** The place IDs Google was asked about. */
const asked: string[] = [];
const PIN = 'ChIJj61dQgK6j4AR4GeTYWZsKWw';

const ROOT = { superAdmin: true, email_verified: true };
const VERIFIED = { email_verified: true };

type Callable = { run: (request: never) => Promise<unknown> };
/** Runs [fn] as [uid], with [token] claims. */
const run = <T = Record<string, unknown>>(fn: Callable, uid: string, data: object = {}, token: object = VERIFIED) =>
  fn.run({ data, auth: { uid, token }, rawRequest: { ip: '1.2.3.4' } } as never) as Promise<T>;
/** A super admin turns [name] on or off. */
const turn = (name: string, on: boolean) =>
  run<{ ok: boolean; changed: boolean; teams: number }>(adminOp('setKillSwitch'), 'root', { name, on }, ROOT);

const configRef = () => db().collection(Collections.config).doc('app');
const config = async () => (await configRef().get()).data() ?? {};
const groups = () => db().collection(Collections.groups);
const isMember = async (groupId: string, uid: string) =>
  (await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).get()).exists;
const hasAccount = (uid: string) => auth().getUser(uid).then(() => true, () => false);
const hasEmailAccount = (email: string) => auth().getUserByEmail(email).then(() => true, () => false);

/** The audit entries for [action], oldest first. */
async function audits(action: string): Promise<FirebaseFirestore.DocumentData[]> {
  const snap = await db().collection(Collections.auditLogs).where('action', '==', action).get();
  return snap.docs.map((d) => d.data()).sort((a, b) => a.createdAt.toMillis() - b.createdAt.toMillis());
}

/** An account in Auth, its profile and a phone; [superAdmin] sets the claim. */
async function person(uid: string, name: string, extra: { superAdmin?: boolean } = {}): Promise<void> {
  const email = `${uid}@example.com`;
  await auth().createUser({ uid, email, displayName: name, emailVerified: true });
  if (extra.superAdmin) await auth().setCustomUserClaims(uid, { superAdmin: true });
  await db().collection(Collections.users).doc(uid).set({
    displayName: name,
    displayNameLower: name.toLowerCase(),
    email,
    emailLower: email,
    photoPath: null,
    status: 'active',
    signInMethods: ['password'],
    notificationPrefs: {},
    adultConfirmedAt: Timestamp.now(),
    acceptedTermsAt: Timestamp.now(),
    createdAt: Timestamp.now(),
    ...(extra.superAdmin ? { superAdmin: true } : {}),
  });
  await db().collection(Collections.devices).doc(`dev-${uid}`).set({
    uid, token: `tok-${uid}`, platform: 'ios', appVersion: '1.0.0', updatedAt: Timestamp.now(),
  });
}

async function team(id: string, name: string, ownerId: string): Promise<void> {
  await groups().doc(id).set({
    name, nameLower: name.toLowerCase(), sport: 'softball', kind: 'team', status: 'active', ownerId,
    memberCount: 0, playerCount: 0, lastMessageAt: null, storageBytes: 0, storageQuotaBytes: 500 * 1024 * 1024,
    archivedAt: null, suspendedAt: null, createdAt: Timestamp.now(),
  });
}

async function member(groupId: string, uid: string, role = 'member'): Promise<void> {
  await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).set({
    groupId, uid, role, displayName: uid, photoPath: null, notificationLevel: 'all', mutedUntil: null, joinedAt: Timestamp.now(),
  });
}

/** An ID token's claims for a session that signed in [secondsAgo] ago with [provider]. */
const session = (provider: string, secondsAgo: number, extra: object = {}) => ({
  auth_time: Math.floor(Date.now() / 1000) - secondsAgo,
  firebase: { sign_in_provider: provider },
  ...extra,
});
const ensure = (uid: string, token: object) => run<{ created: boolean }>(accounts.ensureUserProfile, uid, {}, token);

beforeAll(() => {
  // Never point these tests at a real project.
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Run with npm run emulators:test');
  }
  // A key, so sendEmail really sends, to a provider that takes everything,
  // and a Google that knows the one place.
  process.env.RESEND_API_KEY = 're_test';
  process.env.GEOCODING_API_KEY = 'test-key';
  vi.stubGlobal('fetch', async (url: string | URL | Request, init?: RequestInit) => {
    const address = String(url);
    if (address.startsWith('https://api.resend.com/')) {
      delivered.push((JSON.parse(String(init?.body)) as { to: string }).to);
      return new Response('{"id":"x"}', { status: 200 });
    }
    if (address.startsWith('https://maps.googleapis.com/')) {
      asked.push(new URL(address).searchParams.get('place_id') ?? '');
      return Response.json({
        status: 'OK',
        results: [{ formatted_address: '11526 Sullivan Rd, Central, LA 70818, USA', address_components: [] }],
      });
    }
    return realFetch(url, init);
  });
});

afterAll(() => {
  delete process.env.RESEND_API_KEY;
  delete process.env.GEOCODING_API_KEY;
  if (wasEmulator !== undefined) process.env.FUNCTIONS_EMULATOR = wasEmulator;
  vi.unstubAllGlobals();
});

// thunder: pat owns it and sam is on it. lee has an account and is on no
// team. root is a super admin on no team.
beforeEach(async () => {
  const clear = async (url: string) => expect((await realFetch(url, { method: 'DELETE' })).ok).toBe(true);
  await clear(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`);
  await clear(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${project()}/accounts`);
  delete process.env.FUNCTIONS_EMULATOR;
  delivered.length = asked.length = fcm.sent.length = 0;
  await person('root', 'Root Admin', { superAdmin: true });
  await person('pat', 'Pat Owner');
  await person('sam', 'Sam Rivera');
  await person('lee', 'Lee Kim');
  await team('thunder', 'Thunder', 'pat');
  await member('thunder', 'pat', 'owner');
  await member('thunder', 'sam');
});

describe('turning a switch on and off (ADMIN-20)', () => {
  it('keeps when and by whom while it is on, and audits each time it moves', async () => {
    expect(await turn('pushes', true)).toEqual({ ok: true, changed: true, teams: 0 });
    const on = (await config()).killSwitches.pushes;
    expect(on).toMatchObject({ by: 'root' });
    expect(on.since).toBeInstanceOf(Timestamp);
    // On again: nothing moves, and the time it went on stays.
    expect(await turn('pushes', true)).toMatchObject({ changed: false });
    expect((await config()).killSwitches.pushes.since).toEqual(on.since);
    // The rules' own document for it, with the same time.
    expect((await configRef().parent.doc('pushesOff').get()).data()).toEqual({ since: on.since, by: 'root' });
    expect(await turn('pushes', false)).toMatchObject({ changed: true });
    expect((await config()).killSwitches).toEqual({});
    expect((await configRef().parent.doc('pushesOff').get()).exists).toBe(false);
    expect(await turn('pushes', false)).toMatchObject({ changed: false });
    const since = (on.since as Timestamp).toDate().toISOString();
    expect(await audits('setKillSwitch')).toEqual([
      expect.objectContaining({
        actorId: 'root', targetType: 'config', targetId: 'killSwitches.pushes',
        before: { on: false, since: null, by: null }, after: { on: true, since, by: 'root' },
      }),
      expect.objectContaining({ before: { on: true, since, by: 'root' }, after: { on: false, since: null, by: null } }),
    ]);
  });

  it('a save puts back the rules\' document when it is missing, keeping the time it went on', async () => {
    await turn('uploads', true);
    const since = (await config()).killSwitches.uploads.since;
    await configRef().parent.doc('uploadsOff').delete();
    expect(await turn('uploads', true)).toMatchObject({ changed: false });
    expect((await configRef().parent.doc('uploadsOff').get()).data()).toEqual({ since, by: 'root' });
  });

  it('is for super admins only, and only the switches there are', async () => {
    await expect(run(adminOp('setKillSwitch'), 'pat', { name: 'pushes', on: true })).rejects.toMatchObject({ code: 'permission-denied' });
    for (const name of ['logins', 'nope', '']) {
      await expect(turn(name, true)).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    expect(await config()).toEqual({});
  });
});

describe('push notifications (#206)', () => {
  const message = (id: string): NotifyInput => ({
    kind: 'madeAdmin', groupId: 'thunder', recipients: { uids: ['sam'] }, actor: { uid: 'pat', name: 'Pat' },
    target: { type: 'member', id }, route: '/g/thunder', params: {}, body: 'Pat made you an admin', dedupeKey: id,
  });
  const centerItems = async () => (await db().collection(Collections.notifications).where('uid', '==', 'sam').get()).size;

  it('go to nobody while it is on, and the notification center still gets its items', async () => {
    await turn('pushes', true);
    expect(await send(message('m1'))).toEqual(['sam']);
    expect(fcm.sent).toEqual([]);
    expect(await centerItems()).toBe(1);
    await turn('pushes', false);
    await send(message('m2'));
    expect(fcm.sent.map((m) => m.token)).toEqual(['tok-sam']);
    expect(await centerItems()).toBe(2);
  });
});

describe('outbound email (#206)', () => {
  const mail = { to: 'kai@example.com', subject: 'Hi', text: 'Hi', html: '<p>Hi</p>' };

  it('sends nothing while it is on, of any kind, and keeps no email problem for it', async () => {
    await turn('emails', true);
    expect(await sendEmail(mail, 'securityNotice')).toBe(false);
    expect(await sendEmail(mail, 'superAdminAlert')).toBe(false);
    expect(delivered).toEqual([]);
    expect((await db().collection(Collections.emailFailures).get()).size).toBe(0);
    await turn('emails', false);
    expect(await sendEmail(mail, 'securityNotice')).toBe(true);
    expect(delivered).toEqual(['kai@example.com']);
  });
});

describe('new teams and groups (#206)', () => {
  const newTeam = (uid: string, token: object = VERIFIED) =>
    run<{ groupId: string }>(createGroup, uid, { name: 'New Team', sport: 'soccer', timeZone: 'America/Chicago' }, token);
  const settings = (allowUserGroupCreation?: boolean) => ({
    ...(allowUserGroupCreation === undefined ? {} : { allowUserGroupCreation }),
    maxGroupsCreatedPerUserPerDay: 5,
    defaultStorageQuotaMb: 500,
    maxUploadMb: 10,
    supportEmail: 'support@getbattleplan.app',
    announcementBanner: null,
  });

  it('are made by nobody but a super admin while it is on, with the older setting kept in step', async () => {
    await turn('teamCreation', true);
    expect(await config()).toMatchObject({ allowUserGroupCreation: false, killSwitches: { teamCreation: { by: 'root' } } });
    await expect(newTeam('pat')).rejects.toMatchObject({ code: 'permission-denied', message: 'group-creation-off' });
    expect((await newTeam('root', ROOT)).groupId).toBeTruthy();
    await turn('teamCreation', false);
    expect(await config()).toMatchObject({ allowUserGroupCreation: true, killSwitches: {} });
    expect((await newTeam('pat')).groupId).toBeTruthy();
  });

  it('a Super Admin Panel from before the switches turns it on and off as "Anyone can create teams"', async () => {
    await run(adminOp('updateConfig'), 'root', settings(false), ROOT);
    await expect(newTeam('pat')).rejects.toMatchObject({ message: 'group-creation-off' });
    // Turned off from the new panel, it opens again, and the old setting with it.
    expect(await turn('teamCreation', false)).toMatchObject({ changed: true });
    expect((await config()).allowUserGroupCreation).toBe(true);
    // Turned on from the new panel and off from the old one.
    await turn('teamCreation', true);
    await run(adminOp('updateConfig'), 'root', settings(true), ROOT);
    expect((await config()).killSwitches).toEqual({});
    expect((await configRef().parent.doc('teamCreationOff').get()).exists).toBe(false);
    expect((await newTeam('pat')).groupId).toBeTruthy();
    // And the new panel's Platform settings, which leave the setting out, change nothing.
    await turn('teamCreation', true);
    await run(adminOp('updateConfig'), 'root', settings(), ROOT);
    await expect(newTeam('pat')).rejects.toMatchObject({ message: 'group-creation-off' });
  });
});

describe('private messages (#206)', () => {
  const open = (uid: string, other: string, token: object = {}) =>
    run<{ groupId: string }>(openDirectChat, uid, { uid: other }, token);

  it('no new conversation but a super admin\'s while it is on; one that is there still opens', async () => {
    await member('thunder', 'root');
    const { groupId } = await open('pat', 'sam');
    await turn('privateMessages', true);
    expect((await open('pat', 'sam')).groupId).toBe(groupId);
    expect((await open('sam', 'pat')).groupId).toBe(groupId);
    await expect(open('root', 'pat', ROOT)).resolves.toBeTruthy();
    await member('thunder', 'lee');
    await expect(open('lee', 'pat')).rejects.toMatchObject({ code: 'failed-precondition', message: 'private-messages-off' });
    expect((await groups().where('kind', '==', 'direct').get()).size).toBe(2);
    await turn('privateMessages', false);
    await expect(open('lee', 'pat')).resolves.toBeTruthy();
  });
});

describe('new accounts (#206)', () => {
  it('a new account\'s first sign-in is turned away and the account taken away again; a super admin\'s is not', async () => {
    await turn('signups', true);
    await auth().createUser({ uid: 'newbie', email: 'newbie@example.com', emailVerified: true });
    await expect(ensure('newbie', session('password', 0))).rejects.toMatchObject({
      code: 'failed-precondition', message: 'signups-off',
    });
    expect(await hasAccount('newbie')).toBe(false);
    expect((await db().collection(Collections.users).doc('newbie').get()).exists).toBe(false);
    // Everyone with a profile signs in as before.
    await expect(ensure('pat', session('password', 0))).resolves.toMatchObject({ created: false });
    // A new super admin's account is made.
    await auth().createUser({ uid: 'boss', email: 'boss@example.com', emailVerified: true });
    await auth().setCustomUserClaims('boss', { superAdmin: true });
    await expect(ensure('boss', session('google.com', 0, { superAdmin: true }))).resolves.toMatchObject({ created: true });
    await turn('signups', false);
    await auth().createUser({ uid: 'later', email: 'later@example.com', emailVerified: true });
    await expect(ensure('later', session('password', 0))).resolves.toMatchObject({ created: true });
  });

  it('an account an admin added before still signs in for the first time', async () => {
    const added = await findOrProvisionUser('kai@example.com', 'Kai');
    await turn('signups', true);
    await expect(ensure(added.uid, session('emailLink', 0))).resolves.toBeTruthy();
    expect(await hasAccount(added.uid)).toBe(true);
  });

  it('adding people by email adds those with accounts and leaves out new emails, saying why', async () => {
    await turn('signups', true);
    const result = await run<{ added: number; invited: number; problems: string[] }>(addMemberByEmail, 'pat', {
      groupId: 'thunder',
      entries: [{ email: 'lee@example.com' }, { name: 'Kai', email: 'kai@example.com' }],
    });
    expect(result).toMatchObject({ added: 1, invited: 0, problems: ['kai@example.com (signups-off)'] });
    expect(await isMember('thunder', 'lee')).toBe(true);
    expect(await hasEmailAccount('kai@example.com')).toBe(false);
    // A super admin adding them still makes the account.
    const root = await run<{ invited: number }>(addMemberByEmail, 'root', {
      groupId: 'thunder', entries: [{ email: 'kai@example.com' }],
    }, ROOT);
    expect(root.invited).toBe(1);
  });
});

describe('sign-in, one switch for each way (#206)', () => {
  const sinceOf = async (name: string) => (await config()).killSwitches[name].since as Timestamp;

  it('turns away sessions that signed in that way since it went on, and keeps every other', async () => {
    await turn('googleLogins', true);
    const since = Math.floor((await sinceOf('googleLogins')).toMillis() / 1000);
    const at = (provider: string, authTime: number) => ({ auth_time: authTime, firebase: { sign_in_provider: provider } });
    await expect(ensure('pat', at('google.com', since))).rejects.toMatchObject({
      code: 'failed-precondition', message: 'google-logins-off',
    });
    // A session from before it went on keeps going.
    await expect(ensure('pat', at('google.com', since - 60))).resolves.toBeTruthy();
    // Apple and email still sign in.
    await expect(ensure('pat', at('apple.com', since + 5))).resolves.toBeTruthy();
    await expect(ensure('pat', at('password', since + 5))).resolves.toBeTruthy();
    // A super admin signs in with Google all the same.
    await expect(ensure('root', { ...at('google.com', since + 5), superAdmin: true })).resolves.toBeTruthy();
    await turn('googleLogins', false);
    await expect(ensure('pat', at('google.com', since + 5))).resolves.toBeTruthy();
  });

  it('Apple and email each have their own; email covers a password and an emailed sign-in link', async () => {
    await turn('appleLogins', true);
    await expect(ensure('pat', session('apple.com', -1))).rejects.toMatchObject({ message: 'apple-logins-off' });
    await expect(ensure('pat', session('password', -1))).resolves.toBeTruthy();
    await turn('emailLogins', true);
    await expect(ensure('pat', session('password', -1))).rejects.toMatchObject({ message: 'email-logins-off' });
    await expect(ensure('sam', session('emailLink', -1))).rejects.toMatchObject({ message: 'email-logins-off' });
    await expect(ensure('sam', session('google.com', -1))).resolves.toBeTruthy();
  });

  it('a new account signing up that way is turned away and taken away again, though signups are open', async () => {
    await turn('appleLogins', true);
    await auth().createUser({ uid: 'newbie', email: 'newbie@privaterelay.appleid.com', emailVerified: true });
    await expect(ensure('newbie', session('apple.com', -1))).rejects.toMatchObject({ message: 'apple-logins-off' });
    expect(await hasAccount('newbie')).toBe(false);
  });
});

describe('new people on teams (#206)', () => {
  beforeEach(async () => {
    await db().collection(Collections.players).doc('emma').set({ groupId: 'thunder', displayName: 'Emma', displayNameLower: 'emma' });
  });

  it('nobody new joins with an invite but a super admin; people on the team still open it', async () => {
    const link = await run<{ code: string }>(inviteOp('getTeamInvite'), 'pat', { groupId: 'thunder' });
    await turn('teamJoins', true);
    await expect(run(inviteOp('redeemInvite'), 'lee', { code: link.code })).rejects.toMatchObject({
      code: 'failed-precondition', message: 'joins-off',
    });
    expect(await isMember('thunder', 'lee')).toBe(false);
    await expect(run(inviteOp('redeemInvite'), 'sam', { code: link.code })).resolves.toMatchObject({ groupId: 'thunder' });
    await expect(run(inviteOp('redeemInvite'), 'root', { code: link.code }, ROOT)).resolves.toMatchObject({ groupId: 'thunder' });
    await turn('teamJoins', false);
    await run(inviteOp('redeemInvite'), 'lee', { code: link.code });
    expect(await isMember('thunder', 'lee')).toBe(true);
  });

  it('adding people by email adds nobody, before it counts toward the day, but for a super admin', async () => {
    await turn('teamJoins', true);
    const entries = [{ email: 'lee@example.com' }];
    await expect(run(addMemberByEmail, 'pat', { groupId: 'thunder', entries })).rejects.toMatchObject({
      code: 'failed-precondition', message: 'joins-off',
    });
    expect(await isMember('thunder', 'lee')).toBe(false);
    expect((await db().collection(Collections.rateLimits).get()).size).toBe(0);
    await run(addMemberByEmail, 'root', { groupId: 'thunder', entries }, ROOT);
    expect(await isMember('thunder', 'lee')).toBe(true);
  });

  it('players are still added, and guardians not on the team are left out, saying why', async () => {
    await turn('teamJoins', true);
    const result = await run<{ playersAdded: number; problems: string[] }>(addPlayers, 'pat', {
      groupId: 'thunder',
      players: [{ name: 'Mia', guardians: [{ email: 'lee@example.com' }, { email: 'kai@example.com' }, { email: 'sam@example.com' }] }],
    });
    expect(result.playersAdded).toBe(1);
    expect(result.problems.sort()).toEqual(['Mia: kai@example.com (joins-off)', 'Mia: lee@example.com (joins-off)']);
    expect(await isMember('thunder', 'lee')).toBe(false);
    expect(await hasEmailAccount('kai@example.com')).toBe(false);
    // Sam, on the team, is linked.
    const links = await db().collection(Collections.playerGuardians).where('groupId', '==', 'thunder').get();
    expect(links.docs.map((d) => d.get('uid'))).toEqual(['sam']);
  });

  it('inviting a guardian by email takes only someone on the team', async () => {
    await turn('teamJoins', true);
    await expect(run(inviteGuardian, 'pat', { groupId: 'thunder', playerId: 'emma', email: 'lee@example.com' })).rejects.toMatchObject({
      code: 'failed-precondition', message: 'joins-off',
    });
    await expect(run(inviteGuardian, 'pat', { groupId: 'thunder', playerId: 'emma', email: 'kai@example.com' })).rejects.toMatchObject({
      message: 'joins-off',
    });
    expect(await hasEmailAccount('kai@example.com')).toBe(false);
    await run(inviteGuardian, 'pat', { groupId: 'thunder', playerId: 'emma', email: 'sam@example.com' });
    expect((await db().collection(Collections.playerGuardians).doc('emma_sam').get()).exists).toBe(true);
  });
});

describe('file uploads (#206)', () => {
  const marked = async () =>
    (await groups().get()).docs.filter((d) => d.get('uploadsOff') === true).map((d) => d.id).sort();

  it('marks every team and conversation while it is on, new ones too, and takes the marks off again', async () => {
    await team('hawks', 'Hawks', 'sam');
    await groups().doc('dm').set({ kind: 'direct', name: '', uids: ['pat', 'sam'] });
    expect(await turn('uploads', true)).toEqual({ ok: true, changed: true, teams: 3 });
    expect(await marked()).toEqual(['dm', 'hawks', 'thunder']);
    const { groupId } = await run<{ groupId: string }>(createGroup, 'pat', { name: 'Aces', sport: 'soccer', timeZone: 'America/Chicago' });
    await member('thunder', 'lee');
    const { groupId: chat } = await run<{ groupId: string }>(openDirectChat, 'lee', { uid: 'pat' });
    expect(await marked()).toEqual([chat, 'dm', groupId, 'hawks', 'thunder'].sort());
    // Saved again, it mends a team that lost its mark, and says so.
    expect(await turn('uploads', true)).toEqual({ ok: true, changed: false, teams: 0 });
    await groups().doc('hawks').update({ uploadsOff: false });
    expect(await turn('uploads', true)).toEqual({ ok: true, changed: false, teams: 1 });
    expect(await turn('uploads', false)).toEqual({ ok: true, changed: true, teams: 5 });
    expect(await marked()).toEqual([]);
    expect((await audits('setKillSwitch')).map((a) => [a.after.on, a.after.teams])).toEqual([[true, 3], [true, 1], [false, 5]]);
  });
});

describe('Google Maps (#206)', () => {
  const lookUp = (uid: string, token: object = {}) => run<{ address: unknown }>(placeAddress, uid, { placeId: PIN }, token);

  it('asks Google nothing while it is on, for anyone, and counts no lookup', async () => {
    await turn('maps', true);
    expect(await lookUp('pat')).toEqual({ address: null });
    expect(await lookUp('root', ROOT)).toEqual({ address: null });
    expect(asked).toEqual([]);
    expect((await db().collection(Collections.rateLimits).get()).size).toBe(0);
    await turn('maps', false);
    expect((await lookUp('pat')).address).not.toBeNull();
    expect(asked).toEqual([PIN]);
  });
});
