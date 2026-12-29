// The God admin panel's callables (SPEC §6.11 ADMIN-1 to ADMIN-8, SAFE-4,
// STORE-6, AUTH-6): super admins only, each action audited, the last super
// admin kept, and createGroup following the platform settings. Runs
// against the Auth, Firestore, and Storage emulators with email and FCM
// faked:
//   npm --prefix functions run emulators:test
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import type { TokenMessage } from 'firebase-admin/messaging';
import type { RemoteConfigTemplate } from 'firebase-admin/remote-config';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { admin, ADMIN_OPS } from '../../src/admin/handlers.js';
import { setPhoneAppsForTests } from '../../src/admin/min_versions_service.js';
import { adminOp, inviteOp } from '../ops.js';
import type { Email } from '../../src/email/service.js';
import { auth, db, storage } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import { addPlayers, inviteGuardian } from '../../src/players/handlers.js';
import { siteScheme } from '../../src/site/handlers.js';
import { websiteScheme } from '../../src/site/service.js';
import { setCacheTtlForTests } from '../../src/shared/ttl_cache.js';
import { archiveGroup, createGroup } from '../../src/teams/handlers.js';
import { teamStatus } from '../../src/teams/status.js';

// Email stand-in: records every email instead of sending it.
const mail = vi.hoisted(() => ({ sent: [] as Email[] }));
vi.mock('../../src/email/service.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/email/service.js')>()),
  sendEmail: async (email: Email) => {
    mail.sent.push(email);
    return true;
  },
}));

// Remote Config stand-in (#193), which has no emulator: one template, a
// new ETag with every publish, and a publish refused when its ETag isn't
// the template's, as Remote Config refuses one.
const rc = vi.hoisted(() => ({
  template: { conditions: [], parameters: {}, parameterGroups: {} } as Record<string, unknown>,
  etag: 1,
  reads: 0,
  published: [] as Record<string, unknown>[],
  /** Thrown by the next reads or publishes, first in first out. */
  failRead: [] as object[],
  failPublish: [] as object[],
  /** Run once before the next publish, as someone else changing the template meanwhile. */
  beforePublish: null as (() => void) | null,
}));
const rcError = (code: string, message = code) => Object.assign(new Error(message), { code: `remote-config/${code}` });

// FCM stand-in: accepts every token.
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({
    sendEach: async (messages: TokenMessage[]) => ({
      responses: messages.map((m) => ({ success: true, messageId: `id-${m.token}` })),
      successCount: messages.length,
      failureCount: 0,
    }),
  }),
  remoteConfig: () => ({
    getTemplate: async () => {
      rc.reads += 1;
      const fail = rc.failRead.shift();
      if (fail) throw fail;
      // As the Admin SDK hands it over: the ETag behind a getter.
      const etag = `etag-${rc.etag}`;
      return Object.defineProperty(structuredClone(rc.template), 'etag', { get: () => etag, enumerable: false });
    },
    publishTemplate: async (template: Record<string, unknown>) => {
      rc.beforePublish?.();
      rc.beforePublish = null;
      const fail = rc.failPublish.shift();
      if (fail) throw fail;
      if (template.etag !== `etag-${rc.etag}`) throw rcError('failed-precondition', '[VERSION_MISMATCH]: Expected version 2, found 1');
      const sent = structuredClone(template);
      delete sent.etag;
      rc.template = sent;
      rc.etag += 1;
      rc.published.push(structuredClone(sent));
      return template;
    },
  }),
}));

const MB = 1024 * 1024;
const DAY = 86_400_000;
const ROOT = { superAdmin: true };
const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';

type Callable = { run: (request: never) => Promise<unknown> };
/** Runs [fn] as [uid], with [token] claims. */
const run = <T = Record<string, unknown>>(fn: Callable, uid: string, data: object = {}, token: object = {}) =>
  fn.run({ data, auth: { uid, token }, rawRequest: {} } as never) as Promise<T>;
/** Runs [fn] as the super admin root. */
const asRoot = <T = Record<string, unknown>>(fn: Callable, data: object = {}) => run<T>(fn, 'root', data, ROOT);

const users = () => db().collection(Collections.users);
const groups = () => db().collection(Collections.groups);
const ago = (days: number) => Timestamp.fromMillis(Date.now() - days * DAY);

/** An account in Auth and its profile. */
async function person(
  uid: string,
  name: string,
  extra: { superAdmin?: boolean; status?: string; createdDaysAgo?: number; claims?: object } = {},
): Promise<void> {
  const email = `${uid}@example.com`;
  await auth().createUser({ uid, email, displayName: name, emailVerified: true });
  if (extra.superAdmin || extra.claims) {
    await auth().setCustomUserClaims(uid, { ...(extra.claims ?? {}), ...(extra.superAdmin ? { superAdmin: true } : {}) });
  }
  await users().doc(uid).set({
    displayName: name,
    displayNameLower: name.toLowerCase(),
    email,
    emailLower: email,
    photoPath: null,
    status: extra.status ?? 'active',
    signInMethods: ['password'],
    notificationPrefs: {},
    ...(extra.superAdmin ? { superAdmin: true } : {}),
    createdAt: ago(extra.createdDaysAgo ?? 30),
  });
  await db().collection(Collections.devices).doc(`dev-${uid}`).set({
    uid, token: `tok-${uid}`, platform: 'ios', appVersion: '1.0.0', updatedAt: Timestamp.now(),
  });
}

/**
 * The apps [uid] opened (#169), each `platform version build daysAgo`, the
 * first the latest, as the app writes them.
 */
async function opened(uid: string, ...apps: string[]): Promise<void> {
  const entries = apps.map((a, i) => {
    const [platform, version, build, daysAgo] = a.split(' ');
    return { id: `${uid}-${i}`.padEnd(20, '0'), platform, version, build, at: ago(Number(daysAgo)) };
  });
  await users().doc(uid).update({
    app: entries[0],
    apps: Object.fromEntries(entries.map((e) => [e.id, e])),
  });
}

/** A team with [extra] fields, its status following its dates as Functions keep it. */
async function team(id: string, name: string, extra: object = {}): Promise<void> {
  const data = {
    name,
    nameLower: name.toLowerCase(),
    sport: 'softball',
    kind: 'team',
    ownerId: '',
    memberCount: 0,
    lastMessageAt: null,
    storageBytes: 0,
    storageQuotaBytes: 500 * MB,
    archivedAt: null,
    suspendedAt: null,
    createdAt: ago(30),
    ...extra,
  };
  await groups().doc(id).set({ status: teamStatus(data), ...data });
}

async function member(groupId: string, uid: string, role = 'member', displayName = uid): Promise<void> {
  await db().collection(Collections.groupMembers).doc(`${groupId}_${uid}`).set({
    groupId, uid, role, displayName, photoPath: null, notificationLevel: 'all', mutedUntil: null, joinedAt: Timestamp.now(),
  });
}

/** The audit entries for [action], oldest first. */
async function audits(action: string): Promise<FirebaseFirestore.DocumentData[]> {
  const snap = await db().collection(Collections.auditLogs).where('action', '==', action).get();
  return snap.docs.map((d) => d.data()).sort((a, b) => a.createdAt.toMillis() - b.createdAt.toMillis());
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Run with npm run emulators:test');
  }
});

// thunder: pat owns it, sam and lee are members. hawks: sam owns it, and
// it's archived. root is a super admin on no team.
beforeEach(async () => {
  const clear = async (url: string) => expect((await fetch(url, { method: 'DELETE' })).ok).toBe(true);
  await clear(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`);
  await clear(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${project()}/accounts`);
  await storage().bucket().deleteFiles({ prefix: 'groups/' });
  mail.sent.length = 0;
  Object.assign(rc, { template: { conditions: [], parameters: {}, parameterGroups: {} }, etag: 1, reads: 0, beforePublish: null });
  rc.published.length = rc.failRead.length = rc.failPublish.length = 0;
  setPhoneAppsForTests(null);
  await person('root', 'Root Admin', { superAdmin: true });
  await person('pat', 'Pat Owner');
  await person('sam', 'Sam Rivera', { createdDaysAgo: 2 });
  await person('lee', 'Lee Kim', { status: 'provisioned', createdDaysAgo: 1 });
  await team('thunder', 'Thunder', { ownerId: 'pat', memberCount: 3, storageBytes: 300 * MB, lastMessageAt: ago(1), createdAt: ago(2) });
  await team('hawks', 'Hawks U14', { ownerId: 'sam', memberCount: 1, storageBytes: 20 * MB, archivedAt: ago(5), createdAt: ago(20) });
  await member('thunder', 'pat', 'owner', 'Pat Owner');
  await member('thunder', 'sam', 'member', 'Sam Rivera');
  await member('thunder', 'lee', 'member', 'Lee Kim');
  await member('hawks', 'sam', 'owner', 'Sam Rivera');
});

describe('only super admins (ADMIN-8)', () => {
  // Every op, with input that would otherwise work.
  const calls: [string, object][] = [
    ['dashboard', {}],
    ['listTeams', {}],
    ['getTeam', { groupId: 'thunder' }],
    ['openGroup', { groupId: 'thunder' }],
    ['setGroupSuspended', { groupId: 'thunder', suspended: true }],
    ['archiveGroup', { groupId: 'thunder', archived: true }],
    ['deleteGroup', { groupId: 'thunder', confirmName: 'Thunder' }],
    ['listUsers', {}],
    ['getUser', { uid: 'sam' }],
    ['createUser', { email: 'new@example.com', displayName: 'New' }],
    ['updateUser', { uid: 'sam', displayName: 'Sammy' }],
    ['setUserDisabled', { uid: 'sam', disabled: true }],
    ['revokeSessions', { uid: 'sam' }],
    ['sendPasswordReset', { uid: 'sam' }],
    ['deleteUser', { uid: 'sam' }],
    ['setSuperAdmin', { uid: 'pat', superAdmin: true }],
    ['listReports', {}],
    ['listAudit', { sort: 'who' }],
    ['resolveReport', { reportId: 'r1', action: 'dismiss', note: 'ok' }],
    ['updateConfig', {}],
    ['updateGroup', { groupId: 'thunder', name: 'Renamed' }],
    ['updatePlayer', { playerId: 'emma', displayName: 'Em' }],
    ['saveCampTheme', { scheme: 'dark', colors: { red: '#F45B5B' } }],
    ['resetCampTheme', { scheme: 'dark' }],
    ['saveCampCustomColors', { scheme: 'dark', colors: ['#F45B5B', null, null, null, null, null, null, null, null, null, null, null] }],
    ['setGroupQuota', { groupId: 'thunder', quotaMb: 2048 }],
    ['saveDueTags', { soonDays: 7, pastDueDays: 10 }],
    ['setKillSwitch', { name: 'pushes', on: true }],
    ['getMinVersions', {}],
    ['setMinVersions', { ios: '0.0.0', android: '0.0.0', web: '0.0.0' }],
    ['setSpecialScheme', { groupId: 'thunder', scheme: 'uglysweatergreen' }],
    ['listSpecialTeams', {}],
    ['setPlan', { groupId: 'thunder', plan: 'premium' }],
    ['savePlan', { plan: 'pro', features: { specialSchemes: false, pesterMode: false }, storageMb: null, playersMax: 200, rsvpEmailsPerDay: 15 }],
    ['planCounts', {}],
    ['setGroupHidden', { groupId: 'thunder', hidden: true }],
    ['alertTeamsDeleted', { groupIds: ['thunder'] }],
    ['ownerEmails', { groupIds: ['thunder'] }],
    ['listTags', { kind: 'team' }],
    ['editTags', { kind: 'team', ids: ['thunder'], add: ['test'] }],
    ['listBlockedEmails', {}],
    ['blockEmail', { pattern: '*@rival.test' }],
    ['unblockEmail', { pattern: '*@rival.test' }],
  ];

  it('lists every op', () => {
    expect(calls.map(([op]) => op).sort()).toEqual(Object.keys(ADMIN_OPS).sort());
  });

  it.each(calls)('%s refuses team owners and anyone without the claim', async (op, data) => {
    const fn = adminOp(op);
    await expect(run(fn, 'pat', data)).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(run(fn, 'pat', data, { superAdmin: 'true' })).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(
      fn.run({ data, rawRequest: {} } as never),
    ).rejects.toMatchObject({ code: 'unauthenticated' });
  });

  it("refuses an op it doesn't know, or none, even from a super admin (#54)", async () => {
    for (const data of [{ op: 'nope' }, { op: 'toString' }, { op: 'adminDashboard' }]) {
      await expect(asRoot(admin, data)).rejects.toMatchObject({ code: 'invalid-argument', message: 'unknown-op' });
    }
    for (const data of [{}, { op: '' }, { op: 7 }, { data: {} }]) {
      await expect(asRoot(admin, data)).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    expect((await db().collection(Collections.auditLogs).get()).size).toBe(0);
  });

  it('changed nothing and audited nothing for the refused calls', async () => {
    for (const [op, data] of calls) await run(adminOp(op), 'pat', data).catch(() => undefined);
    expect((await db().collection(Collections.auditLogs).get()).size).toBe(0);
    expect((await groups().doc('thunder').get()).get('suspendedAt')).toBeNull();
    expect((await groups().doc('thunder').get()).data()).not.toHaveProperty('specialScheme');
    expect((await groups().doc('thunder').get()).data()).not.toHaveProperty('plan');
    expect((await groups().doc('thunder').get()).data()).not.toHaveProperty('hiddenAt');
    expect((await db().collection(Collections.teamTags).get()).size).toBe(0);
    expect((await auth().getUser('sam')).disabled).toBe(false);
    expect(mail.sent).toEqual([]);
    expect(rc.reads).toBe(0);
    expect(rc.published).toEqual([]);
  });
});

describe('dashboard (ADMIN-1)', () => {
  it('totals people, teams, activity, storage, and open reports', async () => {
    await team('old', 'Old Team', { createdAt: ago(60), lastMessageAt: ago(30), storageBytes: 5 * MB });
    const messages = db().collection(Collections.messages);
    await messages.add({ groupId: 'thunder', createdAt: ago(1) });
    await messages.add({ groupId: 'thunder', createdAt: ago(3) });
    await messages.add({ groupId: 'old', createdAt: ago(30) });
    const reports = db().collection(Collections.reports);
    await reports.add({ groupId: 'thunder', status: 'open', createdAt: ago(1) });
    await reports.add({ groupId: 'thunder', status: 'dismissed', createdAt: ago(2) });
    expect(await asRoot(adminOp('dashboard'))).toEqual({
      users: 4,
      teams: 3,
      newTeams: 1,
      activeTeams: 1,
      messages: 2,
      storageBytes: 325 * MB,
      openReports: 1,
      // Emails that failed in the last 7 days (#39): none.
      emailProblems: 0,
      // Today's emails (#47): none counted on the emulators, of dev's 10.
      emailsToday: 0,
      emailBudget: 10,
      emailBulkLimit: 7,
      // Today's address lookups and place searches (#166): none looked up,
      // of dev's 30 each, and Google's count of searches can't be read off
      // Google Cloud.
      placeLookups: 0,
      placeLookupsMax: 30,
      placeSearches: null,
      placeSearchesMax: 30,
      // No app has said which it is (#169).
      versions: [],
    });
    expect((await db().collection(Collections.auditLogs).get()).size).toBe(0);
  });

  it('counts the people on each version of each app in the last 30 days (#169)', async () => {
    await opened('pat', 'ios 1.5.4 661 0', 'web 1.5.4 662 3', 'ios 1.5.2 652 10');
    await opened('sam', 'ios 1.5.4 661 1', 'android 1.5.0 633 40');
    await opened('lee', 'android 1.5.4 661 2');
    // Opened only before the 30 days.
    await opened('root', 'web 1.5.2 650 31');
    const { versions } = await asRoot<{ versions: unknown[] }>(adminOp('dashboard'));
    expect(versions).toEqual([
      { platform: 'android', version: '1.5.4', build: '661', people: 1 },
      { platform: 'ios', version: '1.5.4', build: '661', people: 2 },
      { platform: 'ios', version: '1.5.2', build: '652', people: 1 },
      { platform: 'web', version: '1.5.4', build: '662', people: 1 },
    ]);
  });
});

describe('teams (ADMIN-2)', () => {
  type TeamPage = { rows: { id: string; ownerName: string; status: string; createdAt: string }[]; nextCursor: string | null };
  const list = (data: object) => asRoot<TeamPage>(adminOp('listTeams'), data);
  const ids = (page: TeamPage) => page.rows.map((r) => r.id);

  beforeEach(async () => {
    await team('bears', 'Bears', { ownerId: 'pat', memberCount: 12, storageBytes: 1 * MB, lastMessageAt: ago(3), createdAt: ago(10) });
    await team('banned', 'Bandits', { memberCount: 2, suspendedAt: ago(1), createdAt: ago(1) });
    await member('bears', 'pat', 'owner', 'Pat Owner');
  });

  it('sorts by created date, activity, members, or storage, newest or largest first', async () => {
    expect(ids(await list({}))).toEqual(['banned', 'thunder', 'bears', 'hawks']);
    expect(ids(await list({ sort: 'activity' })).slice(0, 2)).toEqual(['thunder', 'bears']);
    expect(ids(await list({ sort: 'members' }))).toEqual(['bears', 'thunder', 'banned', 'hawks']);
    expect(ids(await list({ sort: 'storage' }))).toEqual(['thunder', 'hawks', 'bears', 'banned']);
  });

  it('sorts by any column either way, over every team, a page at a time (owner, 2026-11-14)', async () => {
    const order = async (data: object) => ids(await list(data));
    await groups().doc('hawks').update({ sport: 'baseball' });
    expect(await order({ sort: 'name' })).toEqual(['banned', 'bears', 'hawks', 'thunder']);
    expect(await order({ sort: 'name', direction: 'desc' })).toEqual(['thunder', 'hawks', 'bears', 'banned']);
    expect(await order({ sort: 'sport' })).toEqual(['hawks', 'banned', 'bears', 'thunder']);
    // Bandits has no owner, so it comes last either way; ties go by name.
    expect(await order({ sort: 'owner' })).toEqual(['bears', 'thunder', 'hawks', 'banned']);
    expect(await order({ sort: 'owner', direction: 'desc' })).toEqual(['hawks', 'bears', 'thunder', 'banned']);
    expect(await order({ sort: 'members', direction: 'asc' })).toEqual(['hawks', 'banned', 'thunder', 'bears']);
    // Teams that never had a message are in it now, last.
    expect(await order({ sort: 'activity' })).toEqual(['thunder', 'bears', 'banned', 'hawks']);
    expect(await order({ sort: 'activity', direction: 'asc' })).toEqual(['bears', 'thunder', 'banned', 'hawks']);
    expect(await order({ sort: 'storage', direction: 'asc' })).toEqual(['banned', 'bears', 'hawks', 'thunder']);
    expect(await order({ sort: 'status' })).toEqual(['bears', 'thunder', 'hawks', 'banned']);
    expect(await order({ sort: 'status', direction: 'desc' })).toEqual(['banned', 'hawks', 'bears', 'thunder']);
    expect(await order({ sort: 'created', direction: 'asc' })).toEqual(['hawks', 'bears', 'thunder', 'banned']);
    expect(await order({ sort: 'name', status: 'active' })).toEqual(['bears', 'thunder']);

    const first = await list({ sort: 'name', limit: 3 });
    expect([ids(first), first.nextCursor]).toEqual([['banned', 'bears', 'hawks'], '3']);
    const second = await list({ sort: 'name', limit: 3, cursor: first.nextCursor });
    expect([ids(second), second.nextCursor]).toEqual([['thunder'], null]);
    await expect(list({ sort: 'name', cursor: 'bears' })).rejects.toMatchObject({ message: 'bad-cursor' });
  });

  it('returns the table columns, with the owner by name', async () => {
    const row = (await list({ sort: 'storage', limit: 1 })).rows[0];
    expect(row).toMatchObject({
      id: 'thunder',
      name: 'Thunder',
      sport: 'softball',
      ownerId: 'pat',
      ownerName: 'Pat Owner',
      memberCount: 3,
      storageBytes: 300 * MB,
      storageQuotaBytes: 500 * MB,
      status: 'active',
    });
    expect(Date.parse(row.createdAt)).toBeGreaterThan(0);
  });

  it("gives each row its owner's email and labels likely Google Play test teams (#204)", async () => {
    type Row = { id: string; ownerEmail: string | null; playTest: boolean };
    const rows = async (data: object) => {
      const page = (await list(data)) as unknown as { rows: Row[] };
      return Object.fromEntries(page.rows.map((r) => [r.id, { email: r.ownerEmail, playTest: r.playTest }]));
    };
    // Sam's profile has a Play-shaped address; Pat's has none, so Auth's is used.
    await users().doc('sam').update({ email: 'sam.48213@gmail.com' });
    await users().doc('pat').update({ email: null });
    const expected = {
      thunder: { email: 'pat@example.com', playTest: false },
      hawks: { email: 'sam.48213@gmail.com', playTest: true },
      banned: { email: null, playTest: false },
    };
    // Every way of listing: newest first, a sort, a search, and a tag.
    expect(await rows({})).toMatchObject(expected);
    expect(await rows({ sort: 'name' })).toMatchObject(expected);
    expect(await rows({ query: 'hawks' })).toEqual({ hawks: expected.hawks });
    await asRoot(adminOp('editTags'), { kind: 'team', ids: ['hawks'], add: ['robots'] });
    expect(await rows({ tag: 'robots' })).toEqual({ hawks: expected.hawks });
    // The App Review demo's teams never are, whatever the owner's address.
    await team('demo-thunder', 'Demo Thunder', { ownerId: 'sam', createdAt: ago(1) });
    expect((await rows({ query: 'demo' }))['demo-thunder']).toEqual({ email: 'sam.48213@gmail.com', playTest: false });
  });

  it('sorts by plan, Premium first to start (#204)', async () => {
    await groups().doc('hawks').update({ plan: 'premium' });
    await groups().doc('bears').update({ plan: 'pro' });
    expect(ids(await list({ sort: 'plan' }))).toEqual(['hawks', 'bears', 'banned', 'thunder']);
    expect(ids(await list({ sort: 'plan', direction: 'asc' }))).toEqual(['banned', 'thunder', 'bears', 'hawks']);
  });

  it('pages with a cursor until there are no more', async () => {
    const first = await list({ limit: 3 });
    expect(ids(first)).toEqual(['banned', 'thunder', 'bears']);
    const second = await list({ limit: 3, cursor: first.nextCursor });
    expect(ids(second)).toEqual(['hawks']);
    expect(second.nextCursor).toBeNull();
    await expect(list({ cursor: 'nope' })).rejects.toMatchObject({ code: 'invalid-argument', message: 'bad-cursor' });
  });

  it("keeps each team's status as it is archived, suspended, restored, and unsuspended", async () => {
    const status = async (id: string) => (await groups().doc(id).get()).get('status');
    await asRoot(adminOp('setGroupSuspended'), { groupId: 'hawks', suspended: true });
    expect(await status('hawks')).toBe('suspended');
    await asRoot(adminOp('archiveGroup'), { groupId: 'hawks', archived: false });
    expect(await status('hawks')).toBe('suspended');
    await asRoot(adminOp('setGroupSuspended'), { groupId: 'hawks', suspended: false });
    expect(await status('hawks')).toBe('active');
    await asRoot(adminOp('archiveGroup'), { groupId: 'thunder', archived: true });
    expect(await status('thunder')).toBe('archived');
    expect(ids(await list({ status: 'archived', sort: 'storage' }))).toEqual(['thunder']);
    expect(ids(await list({ status: 'active', sort: 'members' }))).toEqual(['bears', 'hawks']);
  });

  it('filters by Active, Archived, or Suspended', async () => {
    expect(ids(await list({ status: 'active' }))).toEqual(['thunder', 'bears']);
    expect(ids(await list({ status: 'archived' }))).toEqual(['hawks']);
    expect(ids(await list({ status: 'suspended' }))).toEqual(['banned']);
    const page = await list({ status: 'active', limit: 1 });
    expect(ids(page)).toEqual(['thunder']);
    expect(ids(await list({ status: 'active', limit: 1, cursor: page.nextCursor }))).toEqual(['bears']);
  });

  it('searches by the start of the name, in the chosen sort', async () => {
    // Bandits (banned) is newer than Bears; Bears has more people.
    expect(ids(await list({ query: 'b' }))).toEqual(['banned', 'bears']);
    expect(ids(await list({ query: 'b', sort: 'members' }))).toEqual(['bears', 'banned']);
    expect(ids(await list({ query: 'b', sort: 'storage', limit: 1 }))).toEqual(['bears']);
    expect(ids(await list({ query: 'THU' }))).toEqual(['thunder']);
    expect(ids(await list({ query: 'b', status: 'suspended' }))).toEqual(['banned']);
    expect(ids(await list({ query: 'zz' }))).toEqual([]);
  });
});

describe('team detail and actions (ADMIN-3)', () => {
  it('shows the team, its people, invites, and counts', async () => {
    await db().collection(Collections.invites).doc('CODE1234').set({
      groupId: 'thunder', type: 'link', createdBy: 'pat', expiresAt: null, maxUses: null, useCount: 2, revokedAt: null, createdAt: ago(1),
    });
    await db().collection(Collections.invites).doc('OLD12345').set({
      groupId: 'thunder', type: 'link', createdBy: 'pat', revokedAt: ago(2), createdAt: ago(3),
    });
    await db().collection(Collections.events).add({ groupId: 'thunder' });
    await db().collection(Collections.groupDocuments).add({ groupId: 'thunder' });
    await db().collection(Collections.groupDocuments).add({ groupId: 'thunder' });
    const detail = await asRoot<{
      team: Record<string, unknown>;
      ownerName: string;
      members: { uid: string; role: string }[];
      players: unknown[];
      invites: { code: string; useCount: number }[];
      counts: object;
    }>(adminOp('getTeam'), { groupId: 'thunder' });
    expect(detail.team).toMatchObject({ id: 'thunder', name: 'Thunder', status: 'active', storageBytes: 300 * MB });
    expect(typeof detail.team.createdAt).toBe('string');
    expect(detail.ownerName).toBe('Pat Owner');
    expect(detail.members.map((m) => `${m.uid}:${m.role}`).sort()).toEqual(['lee:member', 'pat:owner', 'sam:member']);
    expect(detail.players).toEqual([]);
    // Every team has players: active and pending ones, with each link's relation.
    await db().collection(Collections.players).doc('p1').set({ groupId: 'thunder', displayName: 'Sam Rivera', jerseyNumber: '4' });
    await db().collection(Collections.players).doc('p2').set({ groupId: 'thunder', displayName: 'Kai', status: 'pending', proposedBy: 'lee' });
    await db().collection(Collections.playerGuardians).doc('p1_sam').set({ groupId: 'thunder', playerId: 'p1', uid: 'sam', relation: 'self', via: 'claim' });
    await db().collection(Collections.playerGuardians).doc('p1_lee').set({ groupId: 'thunder', playerId: 'p1', uid: 'lee', via: 'admin' });
    const withPlayers = await asRoot<{ players: { id: string; status: string }[]; guardians: { uid: string; relation: string }[] }>(
      adminOp('getTeam'),
      { groupId: 'thunder' },
    );
    expect(withPlayers.players.map((p) => `${p.id}:${p.status}`).sort()).toEqual(['p1:active', 'p2:pending']);
    expect(withPlayers.guardians.map((g) => `${g.uid}:${g.relation}`).sort()).toEqual(['lee:guardian', 'sam:self']);
    expect(detail.invites).toEqual([expect.objectContaining({ code: 'CODE1234', useCount: 2 })]);
    expect(detail.counts).toEqual({ events: 1, documents: 2, polls: 0 });
    await expect(asRoot(adminOp('getTeam'), { groupId: 'nope' })).rejects.toMatchObject({ code: 'not-found' });
  });

  it('lists the latest messages to review, newest first, leaving out deleted and system ones', async () => {
    const message = (id: string, minutesAgo: number, extra: object = {}) =>
      db().collection(Collections.messages).doc(id).set({
        groupId: 'thunder', type: 'text', authorId: 'sam', authorName: 'Sam Rivera', text: `Message ${id}`,
        attachments: [], deletedAt: null, createdAt: Timestamp.fromMillis(Date.now() - minutesAgo * 60_000), ...extra,
      });
    await message('m1', 30);
    await message('m2', 20, { text: '', attachments: [{ path: 'a.jpg' }, { path: 'b.jpg' }] });
    await message('m3', 10, { deletedAt: ago(0), text: '' });
    await message('m4', 5, { type: 'system', authorId: '', text: 'Sam joined' });
    await message('x1', 1, { groupId: 'hawks' });
    const detail = await asRoot<{ recentMessages: Record<string, unknown>[] }>(adminOp('getTeam'), { groupId: 'thunder' });
    expect(detail.recentMessages.map((m) => [m.id, m.authorName, m.text, m.photoCount])).toEqual([
      ['m2', 'Sam Rivera', '', 2],
      ['m1', 'Sam Rivera', 'Message m1', 0],
    ]);
    expect(typeof detail.recentMessages[0].createdAt).toBe('string');
  });

  it('audits revoking an invite from the team page, once (ADMIN-3, ADMIN-6)', async () => {
    await db().collection(Collections.invites).doc('CODE1234').set({
      groupId: 'thunder', type: 'email', email: 'kim@example.com', createdBy: 'pat', revokedAt: null, createdAt: ago(1),
    });
    await asRoot(inviteOp('revokeInvite'), { code: 'CODE1234' });
    await asRoot(inviteOp('revokeInvite'), { code: 'CODE1234' });
    expect((await db().collection(Collections.invites).doc('CODE1234').get()).get('revokedAt')).toBeInstanceOf(Timestamp);
    const entries = await audits('revokeInvite');
    expect(entries).toHaveLength(1);
    expect(entries[0]).toMatchObject({
      actorId: 'root',
      groupId: 'thunder',
      targetType: 'invite',
      targetId: 'CODE1234',
      before: { type: 'email', email: 'kim@example.com', createdBy: 'pat' },
      after: { revoked: true },
    });
    // Someone else's invite on another team: refused, nothing audited.
    await db().collection(Collections.invites).doc('HAWK1234').set({ groupId: 'hawks', type: 'link', createdBy: 'sam', revokedAt: null });
    await expect(run(inviteOp('revokeInvite'), 'pat', { code: 'HAWK1234' })).rejects.toMatchObject({ code: 'permission-denied' });
    expect(await audits('revokeInvite')).toHaveLength(1);
  });

  it('records each View team in the audit log', async () => {
    await asRoot(adminOp('openGroup'), { groupId: 'thunder' });
    await asRoot(adminOp('openGroup'), { groupId: 'thunder' });
    const entries = await audits('viewGroup');
    expect(entries).toHaveLength(2);
    expect(entries[0]).toMatchObject({ actorId: 'root', groupId: 'thunder', targetType: 'group', targetId: 'thunder' });
    await expect(asRoot(adminOp('openGroup'), { groupId: 'nope' })).rejects.toMatchObject({ code: 'not-found' });
  });

  it('suspends and unsuspends a team, with the note in the audit log', async () => {
    await asRoot(adminOp('setGroupSuspended'), { groupId: 'thunder', suspended: true, note: 'Spam team' });
    expect((await groups().doc('thunder').get()).get('suspendedAt')).toBeInstanceOf(Timestamp);
    await asRoot(adminOp('setGroupSuspended'), { groupId: 'thunder', suspended: false });
    expect((await groups().doc('thunder').get()).get('suspendedAt')).toBeNull();
    const [on] = await audits('suspendGroup');
    expect(on).toMatchObject({ groupId: 'thunder', before: { suspended: false }, after: { suspended: true, note: 'Spam team' } });
    expect(await audits('unsuspendGroup')).toHaveLength(1);
  });

  it('archives and restores any team', async () => {
    await asRoot(adminOp('archiveGroup'), { groupId: 'thunder', archived: true });
    expect((await groups().doc('thunder').get()).get('archivedAt')).toBeInstanceOf(Timestamp);
    await asRoot(adminOp('archiveGroup'), { groupId: 'hawks', archived: false });
    expect((await groups().doc('hawks').get()).get('archivedAt')).toBeNull();
    expect(await audits('archiveGroup')).toHaveLength(1);
    expect(await audits('restoreGroup')).toHaveLength(1);
  });

  it('audits archive and restore with the state before and after (ADMIN-6), keeping the first archive date', async () => {
    const hawksArchivedAt = (await groups().doc('hawks').get()).get('archivedAt').toDate().toISOString();
    // hawks is already archived: archiving again changes nothing and says so.
    await asRoot(adminOp('archiveGroup'), { groupId: 'hawks', archived: true });
    expect((await groups().doc('hawks').get()).get('archivedAt').toDate().toISOString()).toBe(hawksArchivedAt);
    await asRoot(adminOp('archiveGroup'), { groupId: 'thunder', archived: true });
    expect((await audits('archiveGroup')).map((a) => [a.groupId, a.before, a.after])).toEqual([
      ['hawks', { archived: true, archivedAt: hawksArchivedAt }, { archived: true }],
      ['thunder', { archived: false, archivedAt: null }, { archived: true }],
    ]);
    await asRoot(adminOp('archiveGroup'), { groupId: 'hawks', archived: false });
    expect((await audits('restoreGroup'))[0]).toMatchObject({
      before: { archived: true, archivedAt: hawksArchivedAt },
      after: { archived: false },
    });
    // The owner's own Archive in Team settings is audited the same way.
    await run(archiveGroup, 'pat', { groupId: 'thunder', archived: false });
    expect((await audits('restoreGroup'))[1]).toMatchObject({
      actorId: 'pat',
      groupId: 'thunder',
      before: { archived: true, archivedAt: expect.any(String) },
      after: { archived: false },
    });
  });

  it('deletes a team only when its name is typed', async () => {
    await storage().bucket().file('groups/thunder/avatar/a.jpg').save(Buffer.alloc(4), { contentType: 'image/jpeg' });
    await expect(asRoot(adminOp('deleteGroup'), { groupId: 'thunder', confirmName: 'Thunderr' })).rejects.toMatchObject({
      code: 'invalid-argument',
      message: 'name-mismatch',
    });
    expect((await groups().doc('thunder').get()).exists).toBe(true);
    await asRoot(adminOp('deleteGroup'), { groupId: 'thunder', confirmName: ' Thunder ' });
    expect((await groups().doc('thunder').get()).exists).toBe(false);
    expect((await db().collection(Collections.groupMembers).where('groupId', '==', 'thunder').get()).size).toBe(0);
    const [exists] = await storage().bucket().file('groups/thunder/avatar/a.jpg').exists();
    expect(exists).toBe(false);
    expect((await audits('deleteGroup'))[0]).toMatchObject({ before: { name: 'Thunder', memberCount: 3 } });
  });
});

describe('archiving a team from the panel (#203, ADMIN-17)', () => {
  const hide = (hidden: boolean, groupId = 'thunder') => asRoot(adminOp('setGroupHidden'), { groupId, hidden });
  const marks = async (groupId: string) =>
    (await db().collection(Collections.groupMembers).where('groupId', '==', groupId).get()).docs
      .map((d) => `${d.get('uid')}:${d.get('teamHidden') === true}`)
      .sort();

  it("hides it from everyone on it, keeping all of it, and restores it as it was", async () => {
    await hide(true);
    const g = (await groups().doc('thunder').get()).data()!;
    expect(g.hiddenAt).toBeInstanceOf(Timestamp);
    expect(g.hiddenBy).toBe('root');
    expect(g.status).toBe('hidden');
    expect(g.name).toBe('Thunder');
    expect(await marks('thunder')).toEqual(['lee:true', 'pat:true', 'sam:true']);
    // Another team's people are untouched.
    expect(await marks('hawks')).toEqual(['sam:false']);
    expect(await audits('hideGroup')).toEqual([
      expect.objectContaining({ actorId: 'root', groupId: 'thunder', before: { hidden: false, hiddenAt: null }, after: { hidden: true } }),
    ]);

    await hide(false);
    const back = (await groups().doc('thunder').get()).data()!;
    expect(back.hiddenAt).toBeNull();
    expect(back.hiddenBy).toBeNull();
    expect(back.status).toBe('active');
    expect(await marks('thunder')).toEqual(['lee:false', 'pat:false', 'sam:false']);
    const [entry] = await audits('unhideGroup');
    expect(entry.before).toMatchObject({ hidden: true, hiddenAt: expect.any(String) });
  });

  it('writes and audits nothing for an archive that is already so, keeping when and by whom', async () => {
    await hide(true);
    const first = (await groups().doc('thunder').get()).get('hiddenAt') as Timestamp;
    await hide(true);
    expect(((await groups().doc('thunder').get()).get('hiddenAt') as Timestamp).isEqual(first)).toBe(true);
    expect(await audits('hideGroup')).toHaveLength(1);
    await hide(false, 'hawks');
    expect(await audits('unhideGroup')).toEqual([]);
  });

  it("puts a read-only team back as read-only, and a suspended one as suspended", async () => {
    await hide(true, 'hawks');
    expect((await groups().doc('hawks').get()).get('status')).toBe('hidden');
    await hide(false, 'hawks');
    expect((await groups().doc('hawks').get()).get('status')).toBe('archived');
    await asRoot(adminOp('setGroupSuspended'), { groupId: 'thunder', suspended: true });
    await hide(true);
    expect((await groups().doc('thunder').get()).get('status')).toBe('hidden');
    // Lifting the suspension while it's archived leaves it archived.
    await asRoot(adminOp('setGroupSuspended'), { groupId: 'thunder', suspended: false });
    expect((await groups().doc('thunder').get()).get('status')).toBe('hidden');
    await hide(false);
    expect((await groups().doc('thunder').get()).get('status')).toBe('active');
  });

  it('marks someone a super admin adds while it is archived, so they do not see it either', async () => {
    await person('kim', 'Kim Park');
    await hide(true);
    await asRoot(adminOp('updateUser'), { uid: 'kim', addToGroup: { groupId: 'thunder', role: 'member' } });
    expect((await db().collection(Collections.groupMembers).doc('thunder_kim').get()).get('teamHidden')).toBe(true);
  });

  it('lists archived teams under their own filter, and finds them by name', async () => {
    await hide(true);
    type Page = { rows: { id: string; status: string }[] };
    expect((await asRoot<Page>(adminOp('listTeams'), { status: 'hidden' })).rows.map((r) => r.id)).toEqual(['thunder']);
    expect((await asRoot<Page>(adminOp('listTeams'), { status: 'active' })).rows.map((r) => r.id)).toEqual([]);
    expect((await asRoot<Page>(adminOp('listTeams'), { query: 'thun' })).rows).toEqual([
      expect.objectContaining({ id: 'thunder', status: 'hidden' }),
    ]);
    const detail = await asRoot<{ team: { status: string } }>(adminOp('getTeam'), { groupId: 'thunder' });
    expect(detail.team.status).toBe('hidden');
    // A person's page lists it with its status.
    const sam = await asRoot<{ teams: { groupId: string; status: string }[] }>(adminOp('getUser'), { uid: 'sam' });
    expect(sam.teams.find((t) => t.groupId === 'thunder')?.status).toBe('hidden');
  });

  it('refuses a direct conversation and a team that does not exist', async () => {
    await groups().doc('dm').set({ kind: 'direct', uids: ['pat', 'sam'], name: '' });
    await expect(hide(true, 'dm')).rejects.toMatchObject({ code: 'not-found' });
    await expect(hide(true, 'nope')).rejects.toMatchObject({ code: 'not-found' });
    expect(await audits('hideGroup')).toEqual([]);
  });
});

describe("tags and owners' emails (#203, ADMIN-18)", () => {
  const edit = (kind: string, ids: string[], add: string[] = [], remove: string[] = []) =>
    asRoot<{ changed: number }>(adminOp('editTags'), { kind, ids, add, remove });
  const tagDoc = async (collection: string, id: string) => (await db().collection(collection).doc(id).get()).data();

  it('puts tags on teams and takes them off, audited for each team that changed', async () => {
    expect(await edit('team', ['thunder', 'hawks'], ['School'])).toEqual({ changed: 2 });
    expect(await tagDoc(Collections.teamTags, 'thunder')).toMatchObject({ tags: ['School'], keys: ['school'], updatedBy: 'root' });
    // Case aside, it's already on: nothing changes or is audited.
    expect(await edit('team', ['thunder'], ['school'])).toEqual({ changed: 0 });
    expect(await edit('team', ['thunder'], ['test'])).toEqual({ changed: 1 });
    expect((await tagDoc(Collections.teamTags, 'thunder'))!.tags).toEqual(['School', 'test']);
    const entries = await audits('setTags');
    expect(entries).toHaveLength(3);
    expect(entries[2]).toMatchObject({ targetType: 'group', targetId: 'thunder', groupId: 'thunder', before: { tags: ['School'] }, after: { tags: ['School', 'test'] } });
    // The team itself is untouched.
    expect((await groups().doc('thunder').get()).data()).not.toHaveProperty('tags');
    // Taking the last one off deletes its document.
    expect(await edit('team', ['hawks'], [], ['SCHOOL'])).toEqual({ changed: 1 });
    expect(await tagDoc(Collections.teamTags, 'hawks')).toBeUndefined();
  });

  it('refuses more than the most tags, and a team or person that does not exist, writing nothing', async () => {
    const ten = Array.from({ length: 10 }, (_, i) => `t${i}`);
    await edit('team', ['thunder'], ten);
    await expect(edit('team', ['thunder'], ['one more'])).rejects.toMatchObject({ code: 'failed-precondition', message: 'too-many-tags' });
    await expect(edit('team', ['hawks', 'nope'], ['x'])).rejects.toMatchObject({ code: 'not-found' });
    await expect(edit('user', ['sam', 'nobody'], ['x'])).rejects.toMatchObject({ code: 'not-found' });
    await groups().doc('dm').set({ kind: 'direct', uids: ['pat', 'sam'], name: '' });
    await expect(edit('team', ['dm'], ['x'])).rejects.toMatchObject({ code: 'not-found' });
    expect(await tagDoc(Collections.teamTags, 'hawks')).toBeUndefined();
    expect(await tagDoc(Collections.userTags, 'sam')).toBeUndefined();
    expect(await audits('setTags')).toHaveLength(1);
  });

  it('lists the tags in use with how many have each, and filters and sorts the lists by them', async () => {
    await team('bears', 'Bears', { ownerId: 'pat', createdAt: ago(10) });
    await edit('team', ['thunder', 'hawks'], ['school']);
    await edit('team', ['bears'], ['Beta']);
    expect((await asRoot<{ rows: unknown[] }>(adminOp('listTags'), { kind: 'team' })).rows).toEqual([
      { tag: 'Beta', count: 1 },
      { tag: 'school', count: 2 },
    ]);
    type Page = { rows: { id: string; tags: string[] }[]; nextCursor: string | null };
    const list = (data: object) => asRoot<Page>(adminOp('listTeams'), data);
    expect((await list({ tag: 'School' })).rows.map((r) => r.id).sort()).toEqual(['hawks', 'thunder']);
    expect((await list({ tag: 'school', status: 'archived' })).rows.map((r) => r.id)).toEqual(['hawks']);
    expect((await list({ tag: 'school', query: 'thu' })).rows.map((r) => r.id)).toEqual(['thunder']);
    expect((await list({ tag: 'nothing' })).rows).toEqual([]);
    const sorted = await list({ sort: 'tags', direction: 'asc' });
    expect(sorted.rows.map((r) => r.id)).toEqual(['bears', 'hawks', 'thunder']);
    expect(sorted.rows[0].tags).toEqual(['Beta']);
    // Untagged last.
    await team('zulu', 'Zulu');
    expect((await list({ sort: 'tags', direction: 'desc' })).rows.map((r) => r.id).at(-1)).toBe('zulu');
    // Every row carries its tags, newest first too.
    expect((await list({})).rows.find((r) => r.id === 'thunder')?.tags).toEqual(['school']);
  });

  it("tags people too, and filters, sorts and shows them on their page", async () => {
    expect(await edit('user', ['sam', 'lee'], ['coach'])).toEqual({ changed: 2 });
    await edit('user', ['pat'], ['Alpha']);
    expect((await audits('setTags'))[0]).toMatchObject({ targetType: 'user', groupId: null });
    type Page = { rows: { uid: string; tags: string[] }[] };
    const list = (data: object) => asRoot<Page>(adminOp('listUsers'), data);
    expect((await list({ tag: 'Coach' })).rows.map((r) => r.uid).sort()).toEqual(['lee', 'sam']);
    expect((await list({ tag: 'coach', filter: 'added' })).rows.map((r) => r.uid)).toEqual(['lee']);
    expect((await list({ tag: 'coach', query: 'sam' })).rows.map((r) => r.uid)).toEqual(['sam']);
    expect((await list({ sort: 'tags', direction: 'asc' })).rows.map((r) => r.uid)).toEqual(['pat', 'lee', 'sam', 'root']);
    expect((await asRoot<{ tags: string[] }>(adminOp('getUser'), { uid: 'sam' })).tags).toEqual(['coach']);
    expect((await asRoot<{ rows: unknown[] }>(adminOp('listTags'), { kind: 'user' })).rows).toEqual([
      { tag: 'Alpha', count: 1 },
      { tag: 'coach', count: 2 },
    ]);
  });

  it("gives a team's page its owner's email and tags, from the profile, else the sign-in", async () => {
    await edit('team', ['thunder'], ['test']);
    type Detail = { ownerEmail: string | null; tags: string[] };
    expect(await asRoot<Detail>(adminOp('getTeam'), { groupId: 'thunder' })).toMatchObject({ ownerEmail: 'pat@example.com', tags: ['test'] });
    await users().doc('pat').update({ email: FieldValue.delete() });
    expect((await asRoot<Detail>(adminOp('getTeam'), { groupId: 'thunder' })).ownerEmail).toBe('pat@example.com');
    await auth().deleteUser('pat');
    expect((await asRoot<Detail>(adminOp('getTeam'), { groupId: 'thunder' })).ownerEmail).toBeNull();
  });

  it("copies the owners' emails of the teams asked for, leaving out direct conversations", async () => {
    await groups().doc('dm').set({ kind: 'direct', uids: ['pat', 'sam'], name: '' });
    const { rows } = await asRoot<{ rows: unknown[] }>(adminOp('ownerEmails'), { groupIds: ['thunder', 'hawks', 'dm', 'nope'] });
    expect(rows).toEqual([
      { groupId: 'thunder', name: 'Thunder', ownerName: 'Pat Owner', email: 'pat@example.com' },
      { groupId: 'hawks', name: 'Hawks U14', ownerName: 'Sam Rivera', email: 'sam@example.com' },
    ]);
  });

  it("deletes a team's tags with the team, and a person's with their account", async () => {
    await edit('team', ['thunder'], ['test']);
    await edit('user', ['lee'], ['test']);
    await asRoot(adminOp('deleteGroup'), { groupId: 'thunder', confirmName: 'Thunder' });
    expect(await tagDoc(Collections.teamTags, 'thunder')).toBeUndefined();
    await asRoot(adminOp('deleteUser'), { uid: 'lee' });
    expect(await tagDoc(Collections.userTags, 'lee')).toBeUndefined();
  });
});

describe('deleting several teams (#203)', () => {
  it('skips the email for each when asked, and still deletes and audits it', async () => {
    await asRoot(adminOp('deleteGroup'), { groupId: 'thunder', confirmName: 'Thunder', alert: false });
    expect((await groups().doc('thunder').get()).exists).toBe(false);
    expect(await audits('deleteGroup')).toHaveLength(1);
    expect(mail.sent.filter((m) => m.subject.startsWith('Team deleted'))).toEqual([]);
    await asRoot(adminOp('deleteGroup'), { groupId: 'hawks', confirmName: 'Hawks U14' });
    expect(mail.sent.filter((m) => m.subject.startsWith('Team deleted'))).toHaveLength(1);
  });
});

describe('editing a team the super admin is not on (ADMIN-3)', () => {
  const settings = {
    membersCanCreateEvents: false, membersCanCreatePolls: true, membersCanUploadDocs: true, membersCanInvite: true,
    allowMaybe: true, defaultReminderOffsets: [1440],
  };
  const upload = (path: string) => storage().bucket().file(path).save(Buffer.alloc(4), { contentType: 'image/jpeg' });

  beforeEach(async () => {
    await groups().doc('thunder').update({
      description: 'Old', color: '#2F5BEA', timeZone: 'America/Chicago', photoPath: null, settings,
      chatTheme: { bubbleColor: null, background: 'plain', backgroundPath: null },
    });
    await db().collection(Collections.players).doc('emma').set({
      groupId: 'thunder', displayName: 'Emma', displayNameLower: 'emma', jerseyNumber: '7', position: 'SS',
    });
  });

  it('changes the profile and settings, merging settings, and audits before and after', async () => {
    await asRoot(adminOp('updateGroup'), {
      groupId: 'thunder', name: ' Thunder 12U ', description: 'New', color: '#0F8A5F', sport: 'baseball',
      timeZone: 'America/Denver', settings: { allowMaybe: false, defaultReminderOffsets: [60, 1440] },
    });
    const t = (await groups().doc('thunder').get()).data()!;
    expect(t).toMatchObject({
      name: 'Thunder 12U', nameLower: 'thunder 12u', description: 'New', color: '#0F8A5F', sport: 'baseball',
      timeZone: 'America/Denver', settings: { ...settings, allowMaybe: false, defaultReminderOffsets: [60, 1440] },
    });
    expect((await audits('updateGroup'))[0]).toMatchObject({
      actorId: 'root', groupId: 'thunder', targetType: 'group', targetId: 'thunder',
      before: { name: 'Thunder', description: 'Old', color: '#2F5BEA', sport: 'softball', timeZone: 'America/Chicago', settings },
      after: { name: 'Thunder 12U', description: 'New', color: '#0F8A5F', sport: 'baseball' },
    });
  });

  it("sets the team's default color scheme (SET-2), audited", async () => {
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', colorScheme: 'navy' });
    expect((await groups().doc('thunder').get()).get('colorScheme')).toBe('navy');
    expect((await audits('updateGroup'))[0]).toMatchObject({ before: { colorScheme: null }, after: { colorScheme: 'navy' } });
  });

  it("sets where new members' notifications start (TEAM-5, NOTIF-3), audited", async () => {
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', newMemberNotificationLevel: 'none' });
    const t = (await groups().doc('thunder').get()).data()!;
    expect(t.newMemberNotificationLevel).toBe('none');
    // Outside settings, which older builds write whole.
    expect(t.settings).not.toHaveProperty('newMemberNotificationLevel');
    expect((await audits('updateGroup'))[0]).toMatchObject({
      before: { newMemberNotificationLevel: null },
      after: { newMemberNotificationLevel: 'none' },
    });
  });

  it('turns Dues and the ledger on or off (TEAM-17), audited', async () => {
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', ledgerEnabled: true });
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', duesEnabled: false });
    const t = (await groups().doc('thunder').get()).data()!;
    expect(t.ledgerEnabled).toBe(true);
    expect(t.duesEnabled).toBe(false);
    // Outside settings, which older builds write whole.
    expect(t.settings).not.toHaveProperty('ledgerEnabled');
    const [first, second] = await audits('updateGroup');
    expect(first).toMatchObject({ before: { ledgerEnabled: null }, after: { ledgerEnabled: true } });
    expect(second).toMatchObject({ before: { duesEnabled: null }, after: { duesEnabled: false } });
  });

  it('says Fees instead of Dues (#241), audited', async () => {
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', duesAsFees: true });
    const t = (await groups().doc('thunder').get()).data()!;
    expect(t.duesAsFees).toBe(true);
    expect(t.settings).not.toHaveProperty('duesAsFees');
    expect((await audits('updateGroup'))[0]).toMatchObject({ before: { duesAsFees: null }, after: { duesAsFees: true } });
  });

  it('turns Hide past event reminders off or on (#190), audited', async () => {
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', hidePastReminders: false });
    const t = (await groups().doc('thunder').get()).data()!;
    expect(t.hidePastReminders).toBe(false);
    expect(t.settings).not.toHaveProperty('hidePastReminders');
    expect((await audits('updateGroup'))[0]).toMatchObject({
      before: { hidePastReminders: null },
      after: { hidePastReminders: false },
    });
  });

  it("sets how close to an event a player's Can't go tells the coaches (#197), audited", async () => {
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', notGoingAlertHours: 48 });
    const t = (await groups().doc('thunder').get()).data()!;
    expect(t.notGoingAlertHours).toBe(48);
    expect(t.settings).not.toHaveProperty('notGoingAlertHours');
    // Any time is 0, which is a choice and not "nothing to change".
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', notGoingAlertHours: 0 });
    expect((await groups().doc('thunder').get()).get('notGoingAlertHours')).toBe(0);
    const [first, second] = await audits('updateGroup');
    expect(first).toMatchObject({ before: { notGoingAlertHours: null }, after: { notGoingAlertHours: 48 } });
    expect(second).toMatchObject({ before: { notGoingAlertHours: 48 }, after: { notGoingAlertHours: 0 } });
  });

  it('turns Coaches RSVP too on and off (#199), keeping when it was first turned on, audited, and only on a team', async () => {
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', coachesRsvp: true });
    let t = (await groups().doc('thunder').get()).data()!;
    expect(t.coachesRsvp).toBe(true);
    expect(t.settings).not.toHaveProperty('coachesRsvp');
    // The time it was first turned on goes with it: a coach's answer counts from then.
    expect(t.coachesRsvpSince).toBeInstanceOf(Timestamp);
    const first = (t.coachesRsvpSince as Timestamp).toMillis();
    expect(Math.abs(Date.now() - first)).toBeLessThan(60_000);
    // Off keeps it, and on again doesn't move it.
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', coachesRsvp: false });
    t = (await groups().doc('thunder').get()).data()!;
    expect(t.coachesRsvp).toBe(false);
    expect((t.coachesRsvpSince as Timestamp).toMillis()).toBe(first);
    await new Promise((r) => setTimeout(r, 5));
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', coachesRsvp: true });
    t = (await groups().doc('thunder').get()).data()!;
    expect(t.coachesRsvp).toBe(true);
    expect((t.coachesRsvpSince as Timestamp).toMillis()).toBe(first);
    const [on, off] = await audits('updateGroup');
    expect(on).toMatchObject({ before: { coachesRsvp: null }, after: { coachesRsvp: true } });
    expect(off).toMatchObject({ before: { coachesRsvp: true }, after: { coachesRsvp: false } });
    // A basic group's people already answer for themselves (TEAM-14).
    await groups().doc('thunder').update({ kind: 'group', sport: 'other' });
    await expect(asRoot(adminOp('updateGroup'), { groupId: 'thunder', coachesRsvp: true })).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'not-a-team',
    });
    await expect(asRoot(adminOp('updateGroup'), { groupId: 'thunder', coachesRsvp: false })).rejects.toMatchObject({
      message: 'not-a-team',
    });
  });

  it("keeps a basic group without a sport (TEAM-14)", async () => {
    await groups().doc('thunder').update({ kind: 'group', sport: 'other' });
    await expect(asRoot(adminOp('updateGroup'), { groupId: 'thunder', sport: 'soccer' })).rejects.toMatchObject({
      message: 'no-sport',
    });
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', name: 'Book club', sport: 'other' });
    expect((await groups().doc('thunder').get()).get('name')).toBe('Book club');
  });

  it('saves an uploaded logo and chat background', async () => {
    await upload('groups/thunder/avatar/1.jpg');
    await upload('groups/thunder/theme/1.jpg');
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', photoPath: 'groups/thunder/avatar/1.jpg' });
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', backgroundPath: 'groups/thunder/theme/1.jpg' });
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', chatTheme: { bubbleColor: '#B91C1C', background: 'photo', backgroundPath: 'groups/thunder/theme/1.jpg' } });
    const t = (await groups().doc('thunder').get()).data()!;
    expect(t.photoPath).toBe('groups/thunder/avatar/1.jpg');
    expect(t.chatTheme).toEqual({ bubbleColor: '#B91C1C', background: 'photo', backgroundPath: 'groups/thunder/theme/1.jpg' });
    expect((await audits('updateGroup'))[1]).toMatchObject({
      before: { chatTheme: { backgroundPath: null } }, after: { chatTheme: { backgroundPath: 'groups/thunder/theme/1.jpg' } },
    });
  });

  it('refuses what the rules refuse, files that were never uploaded, and archived teams', async () => {
    await upload('groups/hawks/avatar/1.jpg');
    const bad = [
      { color: '#123456' }, { sport: 'cricket' }, { name: '' }, { name: 'x'.repeat(51) }, { description: 'x'.repeat(501) },
      { settings: { secret: true } }, { settings: { defaultReminderOffsets: [7] } },
      { chatTheme: { background: 'video' } }, { colorScheme: 'olive' }, { colorScheme: 'Navy' },
      // A special edition scheme is never a team's own default, and isn't turned on here (#200).
      { colorScheme: 'uglysweatergreen' }, { specialScheme: 'uglysweatergreen' },
      { specialScheme: { scheme: 'uglysweatergreen' } }, { specialScheme: null },
      { newMemberNotificationLevel: 'off' }, { newMemberNotificationLevel: null },
      { duesEnabled: 'false' }, { ledgerEnabled: null }, { ledgerEnabled: 1 },
      { duesAsFees: 'fees' }, { duesAsFees: null },
      { hidePastReminders: 'off' }, { hidePastReminders: null },
      { notGoingAlertHours: 6 }, { notGoingAlertHours: '24' }, { notGoingAlertHours: null },
      { coachesRsvp: 'true' }, { coachesRsvp: 1 }, { coachesRsvp: null }, { coachesRsvpSince: 1 },
      { settings: { newMemberNotificationLevel: 'none' } },
      { photoPath: 'groups/hawks/avatar/1.jpg' },
      { photoPath: 'groups/thunder/avatar/a/b.jpg' }, { backgroundPath: 'groups/thunder/avatar/1.jpg' }, {},
    ];
    for (const edit of bad) {
      await expect(asRoot(adminOp('updateGroup'), { groupId: 'thunder', ...edit })).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    await expect(asRoot(adminOp('updateGroup'), { groupId: 'thunder', photoPath: 'groups/thunder/avatar/none.jpg' })).rejects.toMatchObject({
      message: 'no-such-file',
    });
    await expect(asRoot(adminOp('updateGroup'), { groupId: 'hawks', name: 'Hawks' })).rejects.toMatchObject({ message: 'archived' });
    await expect(asRoot(adminOp('updateGroup'), { groupId: 'nope', name: 'Nope' })).rejects.toMatchObject({ code: 'not-found' });
    expect((await groups().doc('thunder').get()).get('name')).toBe('Thunder');
    expect(await audits('updateGroup')).toHaveLength(0);
  });

  it('edits a player, a blank number or position clearing it, and audits it', async () => {
    await asRoot(adminOp('updatePlayer'), {
      playerId: 'emma', displayName: ' Emma R ', jerseyNumber: ' ', position: 'CF', walkUpSong: 'Jump Around',
    });
    expect((await db().collection(Collections.players).doc('emma').get()).data()).toMatchObject({
      displayName: 'Emma R', displayNameLower: 'emma r', jerseyNumber: null, position: 'CF', walkUpSong: 'Jump Around',
    });
    expect((await audits('updatePlayer'))[0]).toMatchObject({
      actorId: 'root', groupId: 'thunder', targetType: 'player', targetId: 'emma',
      before: { displayName: 'Emma', jerseyNumber: '7', position: 'SS', walkUpSong: null },
      after: { displayName: 'Emma R', jerseyNumber: null, position: 'CF', walkUpSong: 'Jump Around' },
    });
  });

  it("refuses a player edit validPlayer would, and players that don't exist", async () => {
    for (const edit of [{ displayName: '' }, { jerseyNumber: '12345' }, { position: 'x'.repeat(31) }, { groupId: 'hawks' }, {}]) {
      await expect(asRoot(adminOp('updatePlayer'), { playerId: 'emma', ...edit })).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    await expect(asRoot(adminOp('updatePlayer'), { playerId: 'nope', displayName: 'X' })).rejects.toMatchObject({ code: 'not-found' });
    expect(await audits('updatePlayer')).toHaveLength(0);
  });
});

// #200, the owner 2026-12-20: "add theme #40 the ugliest sweater green to a
// list of themes that only a super admin can see and allow super admins to
// make them available to teams temporarily ... once the team's default
// theme gets disabled the team should revert back to the theme is was
// before the switch."
describe('special edition color schemes (#200)', () => {
  const thunder = async () => (await groups().doc('thunder').get()).data()!;
  const on = (groupId = 'thunder') => asRoot(adminOp('setSpecialScheme'), { groupId, scheme: 'uglysweatergreen' });
  const off = (groupId = 'thunder') => asRoot(adminOp('setSpecialScheme'), { groupId, scheme: null });
  const listed = async () =>
    (await asRoot<{ rows: { id: string; name: string; scheme: string; since: string | null }[] }>(adminOp('listSpecialTeams'))).rows;

  beforeEach(async () => {
    // The special editions come with Premium (#201).
    await groups().doc('thunder').update({ colorScheme: 'navy', plan: 'premium' });
    await groups().doc('hawks').update({ plan: 'premium' });
    await db().collection(Collections.groupMembers).doc('thunder_sam').update({ colorScheme: 'army' });
  });

  it('only a team on Premium takes one (#201); turning one off is always allowed', async () => {
    for (const plan of [undefined, 'pro', 'free', 'gold']) {
      await groups().doc('thunder').update({ plan: plan ?? FieldValue.delete() });
      await expect(on()).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-in-plan' });
      expect(await thunder()).not.toHaveProperty('specialScheme');
    }
    expect(await audits('setSpecialScheme')).toEqual([]);
    // One left on a team that isn't on Premium can still be turned off.
    await groups().doc('thunder').update({ specialScheme: { scheme: 'uglysweatergreen', since: Timestamp.now(), by: 'root' } });
    await off();
    expect(await thunder()).not.toHaveProperty('specialScheme');
    // And off, with none on, is still nothing.
    await off();
    expect(await audits('setSpecialScheme')).toHaveLength(1);
  });

  it("turns one on for a team, beside the team's own default and every member's pick, which stay as they were", async () => {
    const before = Date.now();
    await on();
    const t = await thunder();
    expect(t.specialScheme).toMatchObject({ scheme: 'uglysweatergreen', by: 'root' });
    // To the millisecond, so a pick made over it names it the same on every platform.
    const since = t.specialScheme.since as Timestamp;
    expect(since).toBeInstanceOf(Timestamp);
    expect(since.nanoseconds % 1_000_000).toBe(0);
    expect(since.toMillis()).toBeGreaterThanOrEqual(before - 5000);
    expect(since.toMillis()).toBeLessThanOrEqual(Date.now() + 5000);
    expect(t.colorScheme).toBe('navy');
    expect((await db().collection(Collections.groupMembers).doc('thunder_sam').get()).data()).toMatchObject({ colorScheme: 'army' });
    expect((await db().collection(Collections.groupMembers).doc('thunder_pat').get()).data()).not.toHaveProperty('colorScheme');
    expect(await audits('setSpecialScheme')).toEqual([
      expect.objectContaining({
        actorId: 'root', groupId: 'thunder', targetType: 'group', targetId: 'thunder',
        before: { specialScheme: null }, after: { specialScheme: 'uglysweatergreen' },
      }),
    ]);
  });

  it('turning it off takes only it away, which is the whole revert', async () => {
    await on();
    // A member picks over it, as the app saves that.
    const since = ((await thunder()).specialScheme.since as Timestamp).toMillis();
    await db().collection(Collections.groupMembers).doc('thunder_lee').set(
      { groupId: 'thunder', uid: 'lee', role: 'member', colorScheme: 'sky', colorSchemeOver: since },
      { merge: true },
    );
    await off();
    const t = await thunder();
    expect(t).not.toHaveProperty('specialScheme');
    expect(t.colorScheme).toBe('navy');
    // Picks from before it and during it are both still there.
    expect((await db().collection(Collections.groupMembers).doc('thunder_sam').get()).get('colorScheme')).toBe('army');
    expect((await db().collection(Collections.groupMembers).doc('thunder_lee').get()).data()).toMatchObject({
      colorScheme: 'sky', colorSchemeOver: since,
    });
    const [, entry] = await audits('setSpecialScheme');
    expect(entry).toMatchObject({ before: { specialScheme: 'uglysweatergreen' }, after: { specialScheme: null } });
  });

  it("on when it's already on, or off when none is, writes and audits nothing, so picks aren't overridden twice", async () => {
    await off();
    expect(await thunder()).not.toHaveProperty('specialScheme');
    expect(await audits('setSpecialScheme')).toEqual([]);
    await on();
    const first = ((await thunder()).specialScheme.since as Timestamp).toMillis();
    await new Promise((r) => setTimeout(r, 5));
    await on();
    expect(((await thunder()).specialScheme.since as Timestamp).toMillis()).toBe(first);
    expect(await audits('setSpecialScheme')).toHaveLength(1);
    // Off and on again is a new one, with its own time.
    await off();
    await new Promise((r) => setTimeout(r, 5));
    await on();
    expect(((await thunder()).specialScheme.since as Timestamp).toMillis()).toBeGreaterThan(first);
    expect(await audits('setSpecialScheme')).toHaveLength(3);
  });

  it('lists the teams it is on for, by name, with when; none to start', async () => {
    expect(await listed()).toEqual([]);
    await team('aces', 'Aces');
    await groups().doc('aces').update({ plan: 'premium' });
    await on();
    await on('aces');
    // An archived team keeps it (it's turned off there the same way), and a basic group takes one as a team does.
    await on('hawks');
    await groups().doc('aces').update({ kind: 'group', sport: 'other' });
    const rows = await listed();
    expect(rows.map((r) => [r.id, r.name, r.scheme])).toEqual([
      ['aces', 'Aces', 'uglysweatergreen'],
      ['hawks', 'Hawks U14', 'uglysweatergreen'],
      ['thunder', 'Thunder', 'uglysweatergreen'],
    ]);
    for (const r of rows) expect(Math.abs(Date.now() - Date.parse(r.since!))).toBeLessThan(60_000);
    await off('aces');
    expect((await listed()).map((r) => r.id)).toEqual(['hawks', 'thunder']);
    // A value this server doesn't know isn't one.
    await groups().doc('aces').update({ specialScheme: { scheme: 'plaid', since: Timestamp.now(), by: 'root' } });
    expect((await listed()).map((r) => r.id)).toEqual(['hawks', 'thunder']);
  });

  it('refuses anything but a special edition scheme or null, a team that is not there, and a direct conversation', async () => {
    for (const scheme of ['navy', 'dark', 'custom1', 'plaid', '', 'Uglysweatergreen', 1, true, undefined, { scheme: 'uglysweatergreen' }]) {
      await expect(asRoot(adminOp('setSpecialScheme'), { groupId: 'thunder', scheme })).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    await expect(asRoot(adminOp('setSpecialScheme'), { scheme: 'uglysweatergreen' })).rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(on('nope')).rejects.toMatchObject({ code: 'not-found' });
    await groups().doc('dm').set({ kind: 'direct', name: '', memberIds: ['pat', 'sam'] });
    await expect(on('dm')).rejects.toMatchObject({ code: 'not-found' });
    expect((await groups().doc('dm').get()).data()).not.toHaveProperty('specialScheme');
    expect(await thunder()).not.toHaveProperty('specialScheme');
    expect(await audits('setSpecialScheme')).toEqual([]);
  });

  it("the team's admins changing its own default leaves the special edition on, and the default is there when it ends", async () => {
    await on();
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', colorScheme: 'sky' });
    let t = await thunder();
    expect(t.colorScheme).toBe('sky');
    expect(t.specialScheme.scheme).toBe('uglysweatergreen');
    await off();
    t = await thunder();
    expect(t.colorScheme).toBe('sky');
    expect(t).not.toHaveProperty('specialScheme');
  });
});

// #201, the owner 2026-12-20: "I want tiers of plans that are assigned to
// teams ... Free is what it is right now. Pro is next level, and then
// Premium is the highest level. The only two things added to the premium
// tier is to add the special edition themes ... Other thing to include
// with premium tier is the new feature I want to add, which is called
// 'pester mode'".
describe('plans (#201)', () => {
  const thunder = async () => (await groups().doc('thunder').get()).data()!;
  const setPlan = (plan: unknown, groupId = 'thunder') => asRoot(adminOp('setPlan'), { groupId, plan });
  type Rows = { rows: { id: string; plan: string }[] };
  const planInList = async (id: string) =>
    (await asRoot<Rows>(adminOp('listTeams'), { sort: 'name', limit: 50 })).rows.find((r) => r.id === id)?.plan;

  it('a team starts on Free, with no field, and a super admin puts it on Pro or Premium, audited', async () => {
    expect(await thunder()).not.toHaveProperty('plan');
    expect(await planInList('thunder')).toBe('free');
    await setPlan('premium');
    expect((await thunder()).plan).toBe('premium');
    expect(await planInList('thunder')).toBe('premium');
    await setPlan('pro');
    expect((await thunder()).plan).toBe('pro');
    expect(await planInList('thunder')).toBe('pro');
    // Free takes the field away again.
    await setPlan('free');
    expect(await thunder()).not.toHaveProperty('plan');
    expect(await audits('setPlan')).toEqual([
      expect.objectContaining({
        actorId: 'root', groupId: 'thunder', targetType: 'group', targetId: 'thunder',
        before: { plan: 'free' }, after: { plan: 'premium' },
      }),
      expect.objectContaining({ before: { plan: 'premium' }, after: { plan: 'pro' } }),
      expect.objectContaining({ before: { plan: 'pro' }, after: { plan: 'free' } }),
    ]);
  });

  it('the plan it is already on writes and audits nothing', async () => {
    const before = (await thunder()).updatedAt;
    await setPlan('free');
    await setPlan('premium');
    const at = (await thunder()).updatedAt;
    await setPlan('premium');
    expect((await thunder()).updatedAt).toEqual(at);
    expect(at).not.toEqual(before);
    expect(await audits('setPlan')).toHaveLength(1);
  });

  it('leaving Premium turns off the special edition that is on and Pester mode, and keeps the days and hours', async () => {
    await setPlan('premium');
    await asRoot(adminOp('setSpecialScheme'), { groupId: 'thunder', scheme: 'uglysweatergreen' });
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', pesterMode: true, pesterDays: 5, pesterHours: 2 });
    await groups().doc('thunder').update({ colorScheme: 'navy' });
    await setPlan('pro');
    const t = await thunder();
    expect(t.plan).toBe('pro');
    expect(t).not.toHaveProperty('specialScheme');
    expect(t).toMatchObject({ pesterMode: false, pesterDays: 5, pesterHours: 2, colorScheme: 'navy' });
    const [, entry] = await audits('setPlan');
    expect(entry).toMatchObject({
      before: { plan: 'premium', specialScheme: 'uglysweatergreen', pesterMode: true },
      after: { plan: 'pro', specialScheme: null, pesterMode: false },
    });
    // Back on Premium, neither comes back on its own.
    await setPlan('premium');
    expect(await thunder()).toMatchObject({ plan: 'premium', pesterMode: false });
    expect(await thunder()).not.toHaveProperty('specialScheme');
    // And Pro to Free, with nothing of Premium's on, turns nothing off.
    await setPlan('pro');
    await setPlan('free');
    expect((await audits('setPlan')).at(-1)).toMatchObject({ before: { plan: 'pro' }, after: { plan: 'free' } });
  });

  it('a basic group and an archived team take a plan as a team does; a direct conversation and a missing team do not', async () => {
    await team('aces', 'Aces');
    await groups().doc('aces').update({ kind: 'group', sport: 'other' });
    await setPlan('premium', 'aces');
    expect((await groups().doc('aces').get()).get('plan')).toBe('premium');
    await setPlan('pro', 'hawks');
    expect((await groups().doc('hawks').get()).get('plan')).toBe('pro');
    await groups().doc('dm').set({ kind: 'direct', name: '', memberIds: ['pat', 'sam'] });
    await expect(setPlan('premium', 'dm')).rejects.toMatchObject({ code: 'not-found' });
    await expect(setPlan('premium', 'nope')).rejects.toMatchObject({ code: 'not-found' });
    expect((await groups().doc('dm').get()).data()).not.toHaveProperty('plan');
  });

  it('refuses anything but the three plans', async () => {
    for (const plan of ['gold', 'Premium', '', 1, true, null, undefined, { plan: 'premium' }]) {
      await expect(setPlan(plan)).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    await expect(asRoot(adminOp('setPlan'), { plan: 'premium' })).rejects.toMatchObject({ code: 'invalid-argument' });
    expect(await thunder()).not.toHaveProperty('plan');
    expect(await audits('setPlan')).toEqual([]);
  });

  it('a plan this server does not know reads as Free', async () => {
    await groups().doc('thunder').update({ plan: 'gold' });
    expect(await planInList('thunder')).toBe('free');
    await setPlan('free');
    // Free already, as it reads: nothing written.
    expect((await thunder()).plan).toBe('gold');
  });
});

// #205, the owner 2026-12-21: "add a plans page to the super admin panel
// that lets me adjust limits and features on the different plans like free,
// pro, and premium."
describe("what each plan has (#205, ADMIN-19)", () => {
  const config = async () => (await db().collection(Collections.config).doc('app').get()).data();
  const data = async (id: string) => (await groups().doc(id).get()).data()!;
  type Settings = { features: Record<string, boolean>; storageMb: number | null; playersMax: number; rsvpEmailsPerDay: number };
  const shipped = (plan: string): Settings => ({
    features: { specialSchemes: plan === 'premium', pesterMode: plan === 'premium' },
    storageMb: null,
    playersMax: 200,
    rsvpEmailsPerDay: 15,
  });
  const save = (plan: string, edit: Partial<Settings> = {}) =>
    asRoot<{ turnedOff: Record<string, number>; storage: number }>(adminOp('savePlan'), { plan, ...shipped(plan), ...edit });
  const counts = () => asRoot<Record<string, number>>(adminOp('planCounts'));

  it('every plan starts as shipped; saving it as shipped writes and audits nothing', async () => {
    await groups().doc('dm').set({ kind: 'direct', name: '', memberIds: ['pat', 'sam'] });
    await groups().doc('thunder').update({ plan: 'premium' });
    expect(await counts()).toEqual({ free: 1, pro: 0, premium: 1 });
    for (const plan of ['free', 'pro', 'premium']) await save(plan);
    expect(await config()).toBeUndefined();
    expect(await audits('savePlan')).toEqual([]);
  });

  it('saves a plan whole, audited, and as shipped again takes its entry away', async () => {
    await save('pro', { features: { specialSchemes: true, pesterMode: false }, storageMb: 1000, playersMax: 50, rsvpEmailsPerDay: 30 });
    expect((await config())!.plans).toEqual({
      pro: { specialSchemes: true, pesterMode: false, storageMb: 1000, playersMax: 50, rsvpEmailsPerDay: 30 },
    });
    // Back on the platform default: storageMb goes, the rest is kept.
    await save('pro', { features: { specialSchemes: true, pesterMode: false }, playersMax: 50, rsvpEmailsPerDay: 30 });
    expect((await config())!.plans).toEqual({ pro: { specialSchemes: true, pesterMode: false, playersMax: 50, rsvpEmailsPerDay: 30 } });
    await save('pro');
    expect((await config())!.plans).toEqual({});
    const entries = await audits('savePlan');
    expect(entries).toHaveLength(3);
    expect(entries[0]).toMatchObject({
      actorId: 'root', targetType: 'config', targetId: 'plans.pro',
      before: shipped('pro'),
      after: { features: { specialSchemes: true, pesterMode: false }, storageMb: 1000, playersMax: 50, rsvpEmailsPerDay: 30 },
    });
    expect(entries[2]).toMatchObject({ after: shipped('pro') });
  });

  it("a plan given a feature lets its teams have it, and one that hasn't got it refuses", async () => {
    await groups().doc('thunder').update({ plan: 'pro' });
    const scheme = () => asRoot(adminOp('setSpecialScheme'), { groupId: 'thunder', scheme: 'uglysweatergreen' });
    const pester = () => asRoot(adminOp('updateGroup'), { groupId: 'thunder', pesterMode: true });
    await expect(scheme()).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-in-plan' });
    await expect(pester()).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-in-plan' });
    await save('pro', { features: { specialSchemes: true, pesterMode: true } });
    await scheme();
    await pester();
    expect(await data('thunder')).toMatchObject({ specialScheme: { scheme: 'uglysweatergreen' }, pesterMode: true });
    // Premium without them refuses its teams too.
    await team('aces', 'Aces', { plan: 'premium' });
    await save('premium', { features: { specialSchemes: false, pesterMode: false } });
    await expect(asRoot(adminOp('setSpecialScheme'), { groupId: 'aces', scheme: 'uglysweatergreen' }))
      .rejects.toMatchObject({ message: 'not-in-plan' });
  });

  it("taking a feature away turns it off on that plan's teams, and only theirs; giving it back turns nothing on", async () => {
    await save('pro', { features: { specialSchemes: true, pesterMode: true } });
    await team('aces', 'Aces', { plan: 'premium', pesterMode: true, pesterDays: 5 });
    await groups().doc('thunder').update({ plan: 'premium', colorScheme: 'navy' });
    await asRoot(adminOp('setSpecialScheme'), { groupId: 'thunder', scheme: 'uglysweatergreen' });
    await asRoot(adminOp('updateGroup'), { groupId: 'thunder', pesterMode: true });
    await groups().doc('hawks').update({ plan: 'pro', pesterMode: true });
    await asRoot(adminOp('setSpecialScheme'), { groupId: 'hawks', scheme: 'uglysweatergreen' });

    const res = await save('premium', { features: { specialSchemes: false, pesterMode: false } });
    expect(res).toMatchObject({ turnedOff: { specialSchemes: 1, pesterMode: 2 } });
    expect(await data('thunder')).not.toHaveProperty('specialScheme');
    expect(await data('thunder')).toMatchObject({ pesterMode: false, colorScheme: 'navy' });
    expect(await data('aces')).toMatchObject({ pesterMode: false, pesterDays: 5 });
    // Pro's teams keep theirs.
    expect(await data('hawks')).toMatchObject({ pesterMode: true, specialScheme: { scheme: 'uglysweatergreen' } });
    expect((await audits('savePlan'))[1]).toMatchObject({
      targetId: 'plans.premium',
      after: { turnedOff: { specialSchemes: ['thunder'], pesterMode: expect.arrayContaining(['thunder', 'aces']) } },
    });
    // Each team's history has it too.
    expect((await audits('planFeatureOff')).map((a) => [a.groupId, a.before, a.after])).toEqual(
      expect.arrayContaining([
        ['thunder', { plan: 'premium', specialScheme: 'uglysweatergreen' }, { specialScheme: null }],
        ['thunder', { plan: 'premium', pesterMode: true }, { pesterMode: false }],
        ['aces', { plan: 'premium', pesterMode: true }, { pesterMode: false }],
      ]),
    );

    await save('premium');
    expect(await data('thunder')).toMatchObject({ pesterMode: false });
    expect(await data('thunder')).not.toHaveProperty('specialScheme');
  });

  it("a plan's storage limit is every team's on it without its own, and the platform default is the rest's", async () => {
    await team('aces', 'Aces', { plan: 'pro', storageQuotaBytes: 200 * MB });
    await asRoot(adminOp('setGroupQuota'), { groupId: 'hawks', quotaMb: 5000 });
    // thunder is on Free with the old built-in 500 MB; hawks has its own.
    const res = await save('free', { storageMb: 1000 });
    expect(res.storage).toBe(1);
    expect((await data('thunder')).storageQuotaBytes).toBe(1000 * MB);
    expect((await data('hawks')).storageQuotaBytes).toBe(5000 * MB);
    expect((await data('aces')).storageQuotaBytes).toBe(200 * MB);

    // The platform default moves Pro's teams and leaves Free's, which have their plan's.
    await asRoot(adminOp('updateConfig'), {
      allowUserGroupCreation: true, maxGroupsCreatedPerUserPerDay: 5, defaultStorageQuotaMb: 300, maxUploadMb: 10,
      supportEmail: 'support@getbattleplan.app', announcementBanner: null,
    });
    expect((await data('thunder')).storageQuotaBytes).toBe(1000 * MB);
    expect((await data('aces')).storageQuotaBytes).toBe(300 * MB);

    // Back on the platform default, Free's teams follow it again.
    await save('free');
    expect((await data('thunder')).storageQuotaBytes).toBe(300 * MB);
    expect((await data('hawks')).storageQuotaBytes).toBe(5000 * MB);

    // A team put back on the default gets its plan's.
    await save('pro', { storageMb: 2000 });
    expect((await data('aces')).storageQuotaBytes).toBe(2000 * MB);
    await groups().doc('hawks').update({ plan: 'pro' });
    await asRoot(adminOp('setGroupQuota'), { groupId: 'hawks', quotaMb: null });
    expect(await data('hawks')).toMatchObject({ storageQuotaBytes: 2000 * MB, storageQuotaCustom: false });
  });

  it("a team that's over a smaller limit is full and its admins are told", async () => {
    // thunder uses 300 MB.
    await save('free', { storageMb: 250 });
    expect(await data('thunder')).toMatchObject({ storageQuotaBytes: 250 * MB, storageAlert: 'full' });
  });

  it("moving a team to another plan turns off what that plan hasn't got and gives it that plan's storage", async () => {
    await save('pro', { storageMb: 2000 });
    await groups().doc('thunder').update({ plan: 'premium' });
    await asRoot(adminOp('setSpecialScheme'), { groupId: 'thunder', scheme: 'uglysweatergreen' });
    await asRoot(adminOp('setPlan'), { groupId: 'thunder', plan: 'pro' });
    expect(await data('thunder')).toMatchObject({ plan: 'pro', storageQuotaBytes: 2000 * MB });
    expect(await data('thunder')).not.toHaveProperty('specialScheme');
    expect((await audits('setPlan'))[0]).toMatchObject({
      before: { plan: 'premium', specialScheme: 'uglysweatergreen', storageMb: 500 },
      after: { plan: 'pro', specialScheme: null, storageMb: 2000 },
    });
    // A plan that has the features keeps them on: Pro with special editions, then Premium.
    await save('pro', { storageMb: 2000, features: { specialSchemes: true, pesterMode: false } });
    await asRoot(adminOp('setSpecialScheme'), { groupId: 'thunder', scheme: 'uglysweatergreen' });
    await asRoot(adminOp('setPlan'), { groupId: 'thunder', plan: 'premium' });
    expect(await data('thunder')).toMatchObject({ plan: 'premium', specialScheme: { scheme: 'uglysweatergreen' } });
    // Premium has no storage of its own: the platform default, 200 MB.
    expect((await data('thunder')).storageQuotaBytes).toBe(200 * MB);
    // A team with its own limit keeps it.
    await asRoot(adminOp('setGroupQuota'), { groupId: 'thunder', quotaMb: 4000 });
    await asRoot(adminOp('setPlan'), { groupId: 'thunder', plan: 'pro' });
    expect((await data('thunder')).storageQuotaBytes).toBe(4000 * MB);
  });

  it('refuses anything out of range, and an unknown plan or feature', async () => {
    const bad: object[] = [
      { plan: 'gold' },
      { playersMax: 0 }, { playersMax: 201 }, { playersMax: 2.5 },
      { rsvpEmailsPerDay: 0 }, { rsvpEmailsPerDay: 101 },
      { storageMb: 0 }, { storageMb: 51201 }, { storageMb: '100' },
      { features: { specialSchemes: true } },
      { features: { specialSchemes: true, pesterMode: true, dues: true } },
      { features: { specialSchemes: 'yes', pesterMode: true } },
    ];
    for (const edit of bad) {
      await expect(asRoot(adminOp('savePlan'), { ...shipped('pro'), plan: 'pro', ...edit }))
        .rejects.toMatchObject({ code: 'invalid-argument' });
    }
    expect(await config()).toBeUndefined();
  });

  it('counts each plan without direct conversations, archived teams among them', async () => {
    await team('aces', 'Aces', { plan: 'pro' });
    await team('bees', 'Bees', { plan: 'premium', kind: 'group' });
    await team('cubs', 'Cubs', { plan: 'gold' });
    await groups().doc('dm').set({ kind: 'direct', name: '', memberIds: ['pat', 'sam'] });
    expect(await counts()).toEqual({ free: 3, pro: 1, premium: 1 });
  });
});

describe('Pester mode through updateGroup (#202)', () => {
  const thunder = async () => (await groups().doc('thunder').get()).data()!;
  const update = (edit: object, groupId = 'thunder') => asRoot(adminOp('updateGroup'), { groupId, ...edit });

  it('a team on Premium turns it on and off and picks its days and hours, audited', async () => {
    await groups().doc('thunder').update({ plan: 'premium' });
    await update({ pesterMode: true });
    expect(await thunder()).toMatchObject({ pesterMode: true });
    await update({ pesterDays: 7, pesterHours: 6 });
    expect(await thunder()).toMatchObject({ pesterMode: true, pesterDays: 7, pesterHours: 6 });
    await update({ pesterMode: false });
    expect(await thunder()).toMatchObject({ pesterMode: false, pesterDays: 7, pesterHours: 6 });
    expect((await audits('updateGroup')).map((a) => [a.before, a.after])).toEqual([
      [{ pesterMode: null }, { pesterMode: true }],
      [{ pesterDays: null, pesterHours: null }, { pesterDays: 7, pesterHours: 6 }],
      [{ pesterMode: true }, { pesterMode: false }],
    ]);
  });

  it('a team on Free or Pro cannot turn it on or set its times, and can always turn it off', async () => {
    for (const plan of [undefined, 'pro']) {
      await groups().doc('thunder').update({ plan: plan ?? FieldValue.delete() });
      for (const edit of [{ pesterMode: true }, { pesterDays: 5 }, { pesterHours: 2 }]) {
        await expect(update(edit)).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-in-plan' });
      }
      await update({ pesterMode: false });
      expect(await thunder()).toMatchObject({ pesterMode: false });
    }
    expect(await thunder()).not.toHaveProperty('pesterDays');
  });

  it('a basic group has none, and only the choices are taken', async () => {
    await team('aces', 'Aces');
    await groups().doc('aces').update({ kind: 'group', sport: 'other', plan: 'premium' });
    for (const edit of [{ pesterMode: true }, { pesterDays: 3 }, { pesterHours: 3 }]) {
      await expect(update(edit, 'aces')).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-a-team' });
    }
    await groups().doc('thunder').update({ plan: 'premium' });
    for (const edit of [
      { pesterDays: 4 }, { pesterDays: 0 }, { pesterDays: 14 }, { pesterDays: '3' }, { pesterHours: 5 }, { pesterHours: 0 },
      { pesterHours: 25 }, { pesterHours: 48 }, { pesterMode: 'yes' }, { pesterMode: 1 },
    ]) {
      await expect(update(edit)).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    expect(await thunder()).not.toHaveProperty('pesterMode');
    // #207: 8, 12 and 24 hours are choices now.
    await update({ pesterHours: 24 });
    expect(await thunder()).toMatchObject({ pesterHours: 24 });
  });
});

describe('audit log, sorted (ADMIN-6)', () => {
  type AuditPage = { rows: { id: string; actorName: string; before: unknown; createdAt: string }[]; nextCursor: string | null };
  const list = (data: object) => asRoot<AuditPage>(adminOp('listAudit'), data);
  const order = async (data: object) => (await list(data)).rows.map((r) => r.id);

  beforeEach(async () => {
    const log = (id: string, entry: object) => db().collection(Collections.auditLogs).doc(id).set(entry);
    await log('a1', {
      actorId: 'sam', action: 'updateGroup', groupId: 'thunder', targetType: 'group', targetId: 'thunder',
      before: { name: 'T', lastMessageAt: Timestamp.fromMillis(Date.UTC(2026, 10, 1)) }, after: { name: 'Thunder' }, createdAt: ago(3),
    });
    await log('a2', { actorId: 'root', action: 'deleteUser', targetType: 'user', targetId: 'lee', createdAt: ago(1) });
    await log('a3', { actorId: 'pat', action: 'archiveGroup', groupId: 'hawks', targetType: 'group', targetId: 'hawks', createdAt: ago(2) });
    await log('a4', { actorId: 'gone', action: 'createUser', targetType: 'user', targetId: 'zed', createdAt: ago(4) });
  });

  it('sorts by any column either way (owner, 2026-11-14)', async () => {
    expect(await order({})).toEqual(['a2', 'a3', 'a1', 'a4']);
    expect(await order({ sort: 'when', direction: 'asc' })).toEqual(['a4', 'a1', 'a3', 'a2']);
    // By name, and by uid for someone with no profile left ('gone').
    expect(await order({ sort: 'who' })).toEqual(['a4', 'a3', 'a2', 'a1']);
    expect(await order({ sort: 'who', direction: 'desc' })).toEqual(['a1', 'a2', 'a3', 'a4']);
    expect(await order({ sort: 'action' })).toEqual(['a3', 'a4', 'a2', 'a1']);
    // Entries for no team last either way, newest first among them.
    expect(await order({ sort: 'team' })).toEqual(['a3', 'a1', 'a2', 'a4']);
    expect(await order({ sort: 'team', direction: 'desc' })).toEqual(['a1', 'a3', 'a2', 'a4']);
    expect(await order({ sort: 'target' })).toEqual(['a3', 'a1', 'a2', 'a4']);
  });

  it('takes the same filters as the app, and pages by position', async () => {
    expect(await order({ sort: 'who', actorId: 'sam' })).toEqual(['a1']);
    expect(await order({ sort: 'who', action: 'deleteUser' })).toEqual(['a2']);
    expect(await order({ sort: 'action', groupId: 'thunder' })).toEqual(['a1']);
    const from = new Date(Date.now() - 2.5 * DAY).toISOString();
    const until = new Date(Date.now() - 0.5 * DAY).toISOString();
    expect(await order({ sort: 'action', from, until })).toEqual(['a3', 'a2']);
    const first = await list({ sort: 'who', limit: 3 });
    expect([first.rows.map((r) => r.id), first.nextCursor]).toEqual([['a4', 'a3', 'a2'], '3']);
    expect(await order({ sort: 'who', limit: 3, cursor: first.nextCursor })).toEqual(['a1']);
    const sam = (await list({ actorId: 'sam' })).rows[0];
    expect(sam).toMatchObject({
      actorName: 'Sam Rivera', before: { name: 'T', lastMessageAt: '2026-11-01T00:00:00.000Z' },
    });
    expect(Date.parse(sam.createdAt)).toBeGreaterThan(0);
    await expect(list({ sort: 'who', cursor: 'a1' })).rejects.toMatchObject({ message: 'bad-cursor' });
    await expect(list({ sort: 'size' })).rejects.toMatchObject({ code: 'invalid-argument' });
  });
});

describe('users (ADMIN-4)', () => {
  type UserPage = { rows: { uid: string; status: string; superAdmin: boolean; disabled: boolean }[]; nextCursor: string | null };
  const list = (data: object) => asRoot<UserPage>(adminOp('listUsers'), data);
  const uids = (page: UserPage) => page.rows.map((r) => r.uid);

  it('lists people newest first, a page at a time', async () => {
    const first = await list({ limit: 2 });
    expect(uids(first)).toEqual(['lee', 'sam']);
    const second = await list({ limit: 2, cursor: first.nextCursor });
    expect(uids(second).sort()).toEqual(['pat', 'root']);
  });

  it('filters by Added, Active, Disabled, or Super admin', async () => {
    await auth().updateUser('sam', { disabled: true });
    await users().doc('sam').update({ status: 'disabled' });
    expect(uids(await list({ filter: 'added' }))).toEqual(['lee']);
    expect(uids(await list({ filter: 'disabled' }))).toEqual(['sam']);
    expect(uids(await list({ filter: 'active' })).sort()).toEqual(['pat', 'root']);
    const supers = await list({ filter: 'superAdmin' });
    expect(supers.rows).toEqual([expect.objectContaining({ uid: 'root', superAdmin: true, disabled: false })]);
    expect((await list({ filter: 'disabled' })).rows[0]).toMatchObject({ disabled: true, status: 'disabled' });
  });

  it('sorts by any column either way, over everyone, a page at a time', async () => {
    const order = async (data: object) => uids(await list(data));
    expect(await order({ sort: 'name' })).toEqual(['lee', 'pat', 'root', 'sam']);
    expect(await order({ sort: 'name', direction: 'desc' })).toEqual(['sam', 'root', 'pat', 'lee']);
    expect(await order({ sort: 'email', direction: 'asc' })).toEqual(['lee', 'pat', 'root', 'sam']);
    // Active, Added, Disabled; ties by name, whichever way.
    expect(await order({ sort: 'status' })).toEqual(['pat', 'root', 'sam', 'lee']);
    expect(await order({ sort: 'status', direction: 'desc' })).toEqual(['lee', 'pat', 'root', 'sam']);
    expect(await order({ sort: 'joined', direction: 'asc' })).toEqual(['root', 'pat', 'sam', 'lee']);
    // The Auth emulator stamps everyone's last sign-in as they're created,
    // to the second, so last active's order is checked in the unit tests
    // (sortUserRows); here, that it lists everyone.
    expect((await order({ sort: 'lastActive' })).sort()).toEqual(['lee', 'pat', 'root', 'sam']);
    expect(await order({ sort: 'name', direction: 'desc', filter: 'active' })).toEqual(['sam', 'root', 'pat']);

    const first = await list({ sort: 'name', limit: 3 });
    expect([uids(first), first.nextCursor]).toEqual([['lee', 'pat', 'root'], '3']);
    const second = await list({ sort: 'name', limit: 3, cursor: first.nextCursor });
    expect([uids(second), second.nextCursor]).toEqual([['sam'], null]);
    await expect(list({ sort: 'name', cursor: 'lee' })).rejects.toMatchObject({ code: 'invalid-argument', message: 'bad-cursor' });
  });

  it('says how each person signs in (#204)', async () => {
    type Row = { uid: string; signInMethods: string[] };
    const methods = async (query: string) => ((await list({ query })).rows as unknown as Row[])[0].signInMethods;
    // From Auth's record, as the person's page says it.
    await auth().updateUser('pat', { password: 'correct horse battery' });
    expect(await methods('pat')).toEqual(['password']);
    const page = await asRoot<{ signInMethods: string[] }>(adminOp('getUser'), { uid: 'pat' });
    expect(page.signInMethods).toEqual(['password']);
  });

  it('searches the start of the name or the email', async () => {
    expect(uids(await list({ query: 'sam' }))).toEqual(['sam']);
    expect(uids(await list({ query: 'Pat@Ex' }))).toEqual(['pat']);
    expect(uids(await list({ query: 'l', filter: 'added' }))).toEqual(['lee']);
    expect((await list({ query: 'sam' })).nextCursor).toBeNull();
  });

  it('shows the app each person opened last, and sorts and filters by it (#169)', async () => {
    await opened('pat', 'ios 1.5.4 661 0', 'web 1.5.4 662 3');
    await opened('sam', 'android 1.5.2 652 1');
    const pat = (await list({ query: 'pat' })).rows[0] as unknown as { app: unknown };
    expect(pat.app).toEqual({ platform: 'ios', version: '1.5.4', build: '661', at: expect.any(String) });
    const lee = (await list({ query: 'lee' })).rows[0] as unknown as { app: unknown };
    expect(lee.app).toBeNull();
    expect(uids(await list({ filter: 'ios' }))).toEqual(['pat']);
    expect(uids(await list({ filter: 'android' }))).toEqual(['sam']);
    // Pat's browser isn't the app they opened last.
    expect(uids(await list({ filter: 'web' }))).toEqual([]);
    expect(uids(await list({ filter: 'android', query: 'sa' }))).toEqual(['sam']);
    // Android, iOS, then nobody's, by name, either way.
    expect(uids(await list({ sort: 'app' }))).toEqual(['sam', 'pat', 'lee', 'root']);
    expect(uids(await list({ sort: 'app', direction: 'desc' }))).toEqual(['pat', 'sam', 'lee', 'root']);
  });

  it("lists each phone or browser a person opened the app on, the last first, without the install's key (#169)", async () => {
    await opened('pat', 'ios 1.5.4 661 0', 'web 1.5.4 662 3', 'ios 1.5.2 652 10');
    const pat = await asRoot<{ apps: { platform: string; build: string; at: string }[] }>(adminOp('getUser'), { uid: 'pat' });
    expect(pat.apps.map((a) => `${a.platform} ${a.build}`)).toEqual(['ios 661', 'web 662', 'ios 652']);
    expect(Object.keys(pat.apps[0]).sort()).toEqual(['at', 'build', 'platform', 'version']);
    expect((await asRoot<{ apps: unknown[] }>(adminOp('getUser'), { uid: 'lee' })).apps).toEqual([]);
  });

  it('shows one person in full', async () => {
    const user = await asRoot<Record<string, unknown>>(adminOp('getUser'), { uid: 'sam' });
    expect(user).toMatchObject({
      uid: 'sam',
      displayName: 'Sam Rivera',
      email: 'sam@example.com',
      status: 'active',
      superAdmin: false,
      disabled: false,
      emailVerified: true,
    });
    expect((user.teams as { groupId: string; role: string; status: string }[]).map((t) => `${t.groupId}:${t.role}:${t.status}`).sort()).toEqual([
      'hawks:owner:archived',
      'thunder:member:active',
    ]);
    expect(Array.isArray(user.signInMethods)).toBe(true);
    await expect(asRoot(adminOp('getUser'), { uid: 'nobody' })).rejects.toMatchObject({ code: 'not-found' });
  });

  it('creates an added account and sends the setup email, never a password (AUTH-6)', async () => {
    const { uid } = await asRoot<{ uid: string }>(adminOp('createUser'), { email: 'New@Example.com', displayName: 'Nia New' });
    const user = await auth().getUser(uid);
    expect(user.email).toBe('new@example.com');
    expect(user.passwordHash).toBeUndefined();
    expect((await users().doc(uid).get()).data()).toMatchObject({ displayName: 'Nia New', status: 'provisioned' });
    expect(mail.sent).toHaveLength(1);
    expect(mail.sent[0]).toMatchObject({ to: 'new@example.com', subject: 'Root Admin set up a BattlePlan account for you' });
    expect((await audits('createUser'))[0]).toMatchObject({ targetId: uid, after: { email: 'new@example.com', groupId: null } });
    await expect(
      asRoot(adminOp('createUser'), { email: 'new@example.com', displayName: 'Again' }),
    ).rejects.toMatchObject({ code: 'already-exists', message: 'user-exists' });
  });

  it('creates an account on a team, as an admin', async () => {
    const { uid } = await asRoot<{ uid: string }>(adminOp('createUser'), {
      email: 'coach@example.com', displayName: 'Cory Coach', groupId: 'thunder', role: 'admin',
    });
    const membership = await db().collection(Collections.groupMembers).doc(`thunder_${uid}`).get();
    expect(membership.data()).toMatchObject({ role: 'admin', pending: true, displayName: 'Cory Coach' });
    expect((await groups().doc('thunder').get()).get('memberCount')).toBe(4);
    expect(mail.sent.map((m) => m.subject)).toEqual(['Root Admin added you to Thunder on BattlePlan']);
    expect((await audits('createUser'))[0]).toMatchObject({ groupId: 'thunder', after: { role: 'admin' } });
  });

  it('renames someone everywhere and adds them to a team', async () => {
    await asRoot(adminOp('updateUser'), { uid: 'sam', displayName: 'Samantha Rivera' });
    expect((await users().doc('sam').get()).data()).toMatchObject({
      displayName: 'Samantha Rivera',
      displayNameLower: 'samantha rivera',
    });
    expect((await db().collection(Collections.groupMembers).doc('thunder_sam').get()).get('displayName')).toBe('Samantha Rivera');
    expect((await audits('updateUser'))[0]).toMatchObject({
      before: { displayName: 'Sam Rivera' },
      after: { displayName: 'Samantha Rivera' },
    });

    await asRoot(adminOp('updateUser'), { uid: 'pat', addToGroup: { groupId: 'hawks', role: 'admin' } });
    expect((await db().collection(Collections.groupMembers).doc('hawks_pat').get()).get('role')).toBe('admin');
    expect(mail.sent.map((m) => m.subject)).toEqual(["You're on Hawks U14 on BattlePlan"]);
    await expect(
      asRoot(adminOp('updateUser'), { uid: 'pat', addToGroup: { groupId: 'thunder' } }),
    ).rejects.toMatchObject({ code: 'failed-precondition', message: 'already-member' });
    await expect(
      asRoot(adminOp('updateUser'), { uid: 'pat', addToGroup: { groupId: 'nope' } }),
    ).rejects.toMatchObject({ code: 'not-found' });
  });

  it('disables (signing out everywhere) and enables an account, but not your own', async () => {
    await asRoot(adminOp('setUserDisabled'), { uid: 'sam', disabled: true });
    expect((await auth().getUser('sam')).disabled).toBe(true);
    expect((await users().doc('sam').get()).get('status')).toBe('disabled');
    expect((await db().collection(Collections.devices).doc('dev-sam').get()).exists).toBe(false);
    expect((await auth().getUser('sam')).tokensValidAfterTime).toBeTruthy();
    await asRoot(adminOp('setUserDisabled'), { uid: 'sam', disabled: false });
    expect((await auth().getUser('sam')).disabled).toBe(false);
    expect((await users().doc('sam').get()).get('status')).toBe('active');
    expect((await audits('disableUser'))[0]).toMatchObject({ targetId: 'sam', before: { status: 'active' } });
    expect(await audits('enableUser')).toHaveLength(1);
    // An added account that never signed in goes back to Added.
    await asRoot(adminOp('setUserDisabled'), { uid: 'lee', disabled: true });
    await users().doc('lee').update({ signInMethods: [] });
    await asRoot(adminOp('setUserDisabled'), { uid: 'lee', disabled: false });
    expect((await users().doc('lee').get()).get('status')).toBe('provisioned');
    await expect(asRoot(adminOp('setUserDisabled'), { uid: 'root', disabled: true })).rejects.toMatchObject({
      message: 'cannot-disable-self',
    });
  });

  it('signs someone out everywhere', async () => {
    await asRoot(adminOp('revokeSessions'), { uid: 'pat' });
    expect((await db().collection(Collections.devices).doc('dev-pat').get()).exists).toBe(false);
    expect((await audits('revokeSessions'))[0]).toMatchObject({ targetId: 'pat' });
    await expect(asRoot(adminOp('revokeSessions'), { uid: 'nobody' })).rejects.toMatchObject({ code: 'not-found' });
  });

  it('sends a password reset link by email and returns nothing secret', async () => {
    const result = await asRoot(adminOp('sendPasswordReset'), { uid: 'pat' });
    expect(result).toEqual({ ok: true });
    expect(mail.sent).toHaveLength(1);
    expect(mail.sent[0]).toMatchObject({ to: 'pat@example.com', subject: 'Reset your BattlePlan password' });
    expect(mail.sent[0].text).toMatch(/Choose a new password: http/);
    expect((await audits('sendPasswordReset'))[0]).toMatchObject({ targetId: 'pat' });
  });

  it('deletes an account as account deletion does, never your own', async () => {
    await expect(asRoot(adminOp('deleteUser'), { uid: 'root' })).rejects.toMatchObject({ message: 'cannot-delete-self' });
    await asRoot(adminOp('deleteUser'), { uid: 'pat' });
    await expect(auth().getUser('pat')).rejects.toMatchObject({ code: 'auth/user-not-found' });
    expect((await users().doc('pat').get()).exists).toBe(false);
    // Thunder passes to its longest-serving member (AUTH-10).
    expect((await groups().doc('thunder').get()).get('ownerId')).not.toBe('pat');
    expect((await audits('deleteUser'))[0]).toMatchObject({ targetId: 'pat', before: { displayName: 'Pat Owner' } });
  });
});

describe('super admins (ADMIN-4)', () => {
  it('grants the claim, keeping other claims, and lists them', async () => {
    await auth().setCustomUserClaims('pat', { beta: true });
    await asRoot(adminOp('setSuperAdmin'), { uid: 'pat', superAdmin: true });
    expect((await auth().getUser('pat')).customClaims).toEqual({ beta: true, superAdmin: true });
    expect((await users().doc('pat').get()).get('superAdmin')).toBe(true);
    expect((await audits('grantSuperAdmin'))[0]).toMatchObject({
      targetId: 'pat', before: { superAdmin: false }, after: { superAdmin: true },
    });
  });

  it('revokes the claim and the sessions that carried it', async () => {
    await person('boss', 'Boss', { superAdmin: true, claims: { beta: true } });
    await asRoot(adminOp('setSuperAdmin'), { uid: 'boss', superAdmin: false });
    const boss = await auth().getUser('boss');
    expect(boss.customClaims).toEqual({ beta: true });
    expect(boss.tokensValidAfterTime).toBeTruthy();
    expect((await users().doc('boss').get()).get('superAdmin')).toBe(false);
    expect(await audits('revokeSuperAdmin')).toHaveLength(1);
  });

  it('never removes the last super admin', async () => {
    await expect(asRoot(adminOp('setSuperAdmin'), { uid: 'root', superAdmin: false })).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'last-super-admin',
    });
    expect((await auth().getUser('root')).customClaims).toEqual({ superAdmin: true });
    // With another super admin, you may step down.
    await asRoot(adminOp('setSuperAdmin'), { uid: 'pat', superAdmin: true });
    await asRoot(adminOp('setSuperAdmin'), { uid: 'root', superAdmin: false });
    expect((await auth().getUser('root')).customClaims ?? {}).toEqual({});
  });

  it('counts a super admin made before users.superAdmin existed', async () => {
    // Made with tools/seed/set-super-admin.ts: the claim, no profile flag.
    await person('old', 'Old Admin', { claims: { superAdmin: true } });
    await run(adminOp('setSuperAdmin'), 'old', { uid: 'pat', superAdmin: true }, ROOT);
    expect((await users().doc('old').get()).get('superAdmin')).toBe(true);
  });

  it("doesn't count a disabled super admin as the one who's left", async () => {
    await person('boss', 'Boss', { superAdmin: true });
    await asRoot(adminOp('setUserDisabled'), { uid: 'boss', disabled: true });
    await expect(asRoot(adminOp('setSuperAdmin'), { uid: 'root', superAdmin: false })).rejects.toMatchObject({
      message: 'last-super-admin',
    });
    expect((await auth().getUser('root')).customClaims).toEqual({ superAdmin: true });
  });

  it("refuses a revoked super admin's old token, which can't mark them a super admin again", async () => {
    await person('boss', 'Boss', { superAdmin: true });
    await asRoot(adminOp('setSuperAdmin'), { uid: 'boss', superAdmin: false });
    // boss's ID token still carries the claim for up to an hour.
    await expect(run(adminOp('setSuperAdmin'), 'boss', { uid: 'pat', superAdmin: true }, ROOT)).rejects.toMatchObject({
      code: 'permission-denied',
    });
    expect((await users().doc('boss').get()).get('superAdmin')).toBe(false);
    expect((await auth().getUser('pat')).customClaims ?? {}).toEqual({});
    // So root is still the last one.
    await expect(asRoot(adminOp('setSuperAdmin'), { uid: 'root', superAdmin: false })).rejects.toMatchObject({
      message: 'last-super-admin',
    });
  });

  it('ignores a users.superAdmin flag without the claim behind it', async () => {
    await person('ghost', 'Ghost');
    await users().doc('ghost').update({ superAdmin: true });
    await expect(asRoot(adminOp('setSuperAdmin'), { uid: 'root', superAdmin: false })).rejects.toMatchObject({
      message: 'last-super-admin',
    });
  });

  it('lets only one of two super admins step down at the same time', async () => {
    await person('boss', 'Boss', { superAdmin: true });
    const results = await Promise.allSettled([
      asRoot(adminOp('setSuperAdmin'), { uid: 'root', superAdmin: false }),
      run(adminOp('setSuperAdmin'), 'boss', { uid: 'boss', superAdmin: false }, ROOT),
    ]);
    expect(results.filter((r) => r.status === 'fulfilled')).toHaveLength(1);
    expect(results.find((r) => r.status === 'rejected')).toMatchObject({ reason: { message: 'last-super-admin' } });
    const left = await Promise.all(['root', 'boss'].map(async (uid) => (await auth().getUser(uid)).customClaims?.superAdmin));
    expect(left.filter((c) => c === true)).toHaveLength(1);
    expect((await db().collection(Collections.config).doc('superAdmins').get()).get('lockedUntil')).toBeNull();
  });

  it('keeps the last super admin through account deletion too', async () => {
    await person('boss', 'Boss', { superAdmin: true });
    await asRoot(adminOp('deleteUser'), { uid: 'boss' });
    await expect(auth().getUser('boss')).rejects.toMatchObject({ code: 'auth/user-not-found' });
    expect((await auth().getUser('root')).customClaims).toEqual({ superAdmin: true });
  });
});

describe('reports (ADMIN-5, SAFE-4)', () => {
  type ReportPage = { rows: Record<string, unknown>[]; nextCursor: string | null };

  /** A report of [target] on thunder, filed by lee. */
  async function report(id: string, targetType: string, targetId: string, subjectId: string, extra: object = {}) {
    await db().collection(Collections.reports).doc(id).set({
      reporterId: 'lee', groupId: 'thunder', targetType, targetId, reason: 'spam', details: 'Again',
      subjectId, subjectName: subjectId, excerpt: 'Buy now', status: 'open', resolvedBy: null, resolution: null,
      createdAt: ago(1), ...extra,
    });
  }

  beforeEach(async () => {
    await db().collection(Collections.messages).doc('m1').set({
      groupId: 'thunder', authorId: 'sam', authorName: 'Sam Rivera', type: 'text', text: 'Buy now', attachments: [], reactions: {},
      createdAt: ago(1),
    });
    await db().collection(Collections.groupDocuments).doc('d1').set({ groupId: 'thunder', kind: 'link', name: 'Spam', uploadedBy: 'sam' });
    await report('r1', 'message', 'm1', 'sam');
    await report('r2', 'document', 'd1', 'sam', { createdAt: ago(2) });
    await report('r3', 'user', 'sam', 'sam', { createdAt: ago(3) });
    await report('r0', 'message', 'm1', 'sam', { status: 'dismissed', createdAt: ago(4) });
  });

  const resolve = (reportId: string, action: string, note = 'Handled') =>
    asRoot<{ resolution: string }>(adminOp('resolveReport'), { reportId, action, note });

  it('lists open reports from every team with the preview, reporter, and team', async () => {
    const page = await asRoot<ReportPage>(adminOp('listReports'), { limit: 2 });
    expect(page.rows.map((r) => r.id)).toEqual(['r1', 'r2']);
    expect(page.rows[0]).toMatchObject({
      groupName: 'Thunder', reporterName: 'Lee Kim', excerpt: 'Buy now', subjectName: 'sam', reason: 'spam', status: 'open',
    });
    const next = await asRoot<ReportPage>(adminOp('listReports'), { limit: 2, cursor: page.nextCursor });
    expect(next.rows.map((r) => r.id)).toEqual(['r3']);
    const dismissed = await asRoot<ReportPage>(adminOp('listReports'), { status: 'dismissed' });
    expect(dismissed.rows.map((r) => r.id)).toEqual(['r0']);
  });

  it('deletes reported content and closes the report with a note', async () => {
    await groups().doc('thunder').update({ lastMessagePreview: { authorName: 'Sam Rivera', text: 'Buy now', type: 'text' } });
    expect(await resolve('r1', 'deleteContent', 'Spam link')).toMatchObject({ resolution: 'deletedMessage' });
    const m1 = (await db().collection(Collections.messages).doc('m1').get()).data()!;
    expect(m1).toMatchObject({ deletedReason: 'admin', deletedBy: 'root', text: '' });
    // The copies of its text go too: the report's and the team switcher's (CHAT-8).
    expect((await db().collection(Collections.reports).doc('r1').get()).data()).toMatchObject({
      status: 'actioned', resolution: 'deletedMessage', note: 'Spam link', resolvedBy: 'root', excerpt: '',
    });
    expect((await groups().doc('thunder').get()).get('lastMessagePreview')).toBeNull();
    expect((await audits('actionReport'))[0]).toMatchObject({
      groupId: 'thunder', targetId: 'r1', after: { action: 'deleteContent', resolution: 'deletedMessage', note: 'Spam link' },
    });

    await resolve('r2', 'deleteContent');
    expect((await db().collection(Collections.groupDocuments).doc('d1').get()).exists).toBe(false);
    await expect(resolve('r3', 'deleteContent')).rejects.toMatchObject({ message: 'nothing-to-delete' });
  });

  it('removes the person from the team', async () => {
    await resolve('r3', 'removeMember');
    expect((await db().collection(Collections.groupMembers).doc('thunder_sam').get()).exists).toBe(false);
    expect((await groups().doc('thunder').get()).get('memberCount')).toBe(2);
  });

  it("won't remove the team's owner", async () => {
    await report('r9', 'user', 'pat', 'pat');
    await expect(resolve('r9', 'removeMember')).rejects.toMatchObject({ message: 'owner' });
    expect((await db().collection(Collections.reports).doc('r9').get()).data()).toMatchObject({
      status: 'open', resolution: null, resolvedBy: null, excerpt: 'Buy now',
    });
    expect((await audits('resolveReportRefused'))[0]).toMatchObject({
      actorId: 'root', targetId: 'r9', after: { action: 'removeMember', refused: 'owner' },
    });
  });

  it('acts once when two super admins resolve the same report together, and audits the refused one', async () => {
    await person('boss', 'Boss', { superAdmin: true });
    const results = await Promise.allSettled([
      resolve('r1', 'dismiss', 'Fine'),
      run(adminOp('resolveReport'), 'boss', { reportId: 'r1', action: 'disableUser', note: 'Spammer' }, ROOT),
    ]);
    expect(results.filter((r) => r.status === 'fulfilled')).toHaveLength(1);
    const r1 = (await db().collection(Collections.reports).doc('r1').get()).data()!;
    // Whatever the report says was done is what was done, and nothing else.
    expect((await auth().getUser('sam')).disabled).toBe(r1.resolution === 'disabledUser');
    const done = [...(await audits('dismissReport')), ...(await audits('actionReport'))];
    expect(done).toHaveLength(1);
    expect(done[0].after).toMatchObject({ resolution: r1.resolution });
    expect((await audits('resolveReportRefused'))[0]).toMatchObject({ targetId: 'r1', after: { refused: 'already-resolved' } });
  });

  it("won't disable the last super admin who can sign in through a report", async () => {
    await person('boss', 'Boss', { superAdmin: true });
    await report('r8', 'user', 'boss', 'boss');
    await run(adminOp('setSuperAdmin'), 'boss', { uid: 'root', superAdmin: false }, ROOT);
    // root's token is stale now; boss is the only super admin.
    await expect(resolve('r8', 'disableUser')).rejects.toMatchObject({ code: 'permission-denied' });
    expect((await auth().getUser('boss')).disabled).toBe(false);
    expect((await db().collection(Collections.reports).doc('r8').get()).get('status')).toBe('open');
  });

  it('disables the person or suspends the team', async () => {
    expect(await resolve('r1', 'disableUser')).toMatchObject({ resolution: 'disabledUser' });
    expect((await auth().getUser('sam')).disabled).toBe(true);
    await resolve('r2', 'suspendTeam');
    expect((await groups().doc('thunder').get()).get('suspendedAt')).toBeInstanceOf(Timestamp);
  });

  it('dismisses, once', async () => {
    await resolve('r3', 'dismiss', 'Not a problem');
    expect((await db().collection(Collections.reports).doc('r3').get()).data()).toMatchObject({
      status: 'dismissed', resolution: 'none', note: 'Not a problem', excerpt: '',
    });
    expect(await audits('dismissReport')).toHaveLength(1);
    await expect(resolve('r3', 'dismiss')).rejects.toMatchObject({ message: 'already-resolved' });
    await expect(resolve('nope', 'dismiss')).rejects.toMatchObject({ code: 'not-found' });
    await expect(asRoot(adminOp('resolveReport'), { reportId: 'r1', action: 'dismiss', note: '' })).rejects.toMatchObject({
      code: 'invalid-argument',
    });
  });
});

describe('platform settings (ADMIN-7) and createGroup', () => {
  const settings = (extra: object = {}) => ({
    allowUserGroupCreation: true,
    maxGroupsCreatedPerUserPerDay: 5,
    defaultStorageQuotaMb: 500,
    maxUploadMb: 10,
    supportEmail: 'support@getbattleplan.app',
    announcementBanner: null,
    ...extra,
  });
  const newTeam = (uid: string, token: object = {}) =>
    run<{ groupId: string }>(createGroup, uid, { name: 'New Team', sport: 'soccer', timeZone: 'America/Chicago' }, token);
  const config = async () => (await db().collection(Collections.config).doc('app').get()).data()!;

  it('saves the settings and the banner, keeping other fields, and audits the change', async () => {
    await db().collection(Collections.config).doc('app').set({ maxImageMb: 10, supportEmail: 'old@example.com' });
    await asRoot(adminOp('updateConfig'), settings({
      announcementBanner: { text: 'Down for maintenance Sunday', severity: 'warning', expiresAt: '2026-11-01T06:00:00Z' },
    }));
    const saved = await config();
    expect(saved).toMatchObject({ maxImageMb: 10, supportEmail: 'support@getbattleplan.app', maxUploadMb: 10 });
    expect(saved.announcementBanner).toMatchObject({ text: 'Down for maintenance Sunday', severity: 'warning' });
    expect((saved.announcementBanner.expiresAt as Timestamp).toDate().toISOString()).toBe('2026-11-01T06:00:00.000Z');
    const [entry] = await audits('updateConfig');
    expect(entry).toMatchObject({
      targetType: 'config',
      targetId: 'app',
      before: { supportEmail: 'old@example.com', announcementBanner: null },
      after: { supportEmail: 'support@getbattleplan.app', announcementBanner: { expiresAt: '2026-11-01T06:00:00.000Z' } },
    });
    await asRoot(adminOp('updateConfig'), settings());
    expect((await config()).announcementBanner).toBeNull();
    await expect(asRoot(adminOp('updateConfig'), settings({ maxUploadMb: 50 }))).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it("saves the color scheme people who haven't picked one see, and audits it (#142)", async () => {
    await asRoot(adminOp('updateConfig'), settings({ defaultScheme: 'light' }));
    expect((await config()).defaultScheme).toBe('light');
    // A save without it, as an admin panel from before sends, leaves it.
    await asRoot(adminOp('updateConfig'), settings({ supportEmail: 'help@getbattleplan.app' }));
    expect((await config()).defaultScheme).toBe('light');
    // Null puts the app's own back.
    await asRoot(adminOp('updateConfig'), settings({ defaultScheme: null }));
    expect((await config()).defaultScheme).toBeNull();
    const entries = await audits('updateConfig');
    expect(entries.map((e) => [e.before.defaultScheme, e.after.defaultScheme])).toEqual(
      expect.arrayContaining([
        [null, 'light'],
        ['light', null],
      ]),
    );
    await expect(asRoot(adminOp('updateConfig'), settings({ defaultScheme: 'plaid' }))).rejects.toMatchObject({ code: 'invalid-argument' });
    // A special edition scheme is for a team, for a while, and never everyone's default (#200).
    await expect(asRoot(adminOp('updateConfig'), settings({ defaultScheme: 'uglysweatergreen' }))).rejects.toMatchObject({
      code: 'invalid-argument',
    });
    expect((await config()).defaultScheme).toBeNull();
  });

  it("saves the website's color scheme, audits it, and the website's endpoint says it (#192)", async () => {
    const answer = async (method = 'GET') => {
      const out = { status: 0, headers: {} as Record<string, string>, body: '' };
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
        send(body: string) {
          out.body = body;
          return res;
        },
      };
      await (siteScheme as unknown as (req: object, res: object) => Promise<void>)({ method, path: '/site/scheme' }, res);
      return out;
    };
    // Nothing set: the pages' own.
    const unset = await answer();
    expect(unset.status).toBe(200);
    expect(JSON.parse(unset.body)).toEqual({ scheme: null });
    expect(unset.headers['content-type']).toBe('application/json; charset=utf-8');
    expect(unset.headers['cache-control']).toBe('public, max-age=120, s-maxage=120');
    expect(unset.headers['x-robots-tag']).toBe('noindex');

    await asRoot(adminOp('updateConfig'), settings({ websiteScheme: 'navy' }));
    expect((await config()).websiteScheme).toBe('navy');
    expect(JSON.parse((await answer()).body)).toEqual({ scheme: 'navy' });
    // A save without it, as an admin panel from before sends, leaves it.
    await asRoot(adminOp('updateConfig'), settings({ supportEmail: 'help@getbattleplan.app' }));
    expect((await config()).websiteScheme).toBe('navy');
    // Sky Blue by the website's name for it.
    await asRoot(adminOp('updateConfig'), settings({ websiteScheme: 'sky' }));
    expect(JSON.parse((await answer()).body)).toEqual({ scheme: 'skyblue' });
    expect((await answer('HEAD')).body).toBe('');
    // It's apart from the app's own default.
    await asRoot(adminOp('updateConfig'), settings({ websiteScheme: null, defaultScheme: 'light' }));
    expect((await config()).websiteScheme).toBeNull();
    expect(JSON.parse((await answer()).body)).toEqual({ scheme: null });
    const entries = await audits('updateConfig');
    expect(entries.map((e) => [e.before.websiteScheme, e.after.websiteScheme])).toEqual(
      expect.arrayContaining([
        [null, 'navy'],
        ['navy', 'sky'],
        ['sky', null],
      ]),
    );
    await expect(asRoot(adminOp('updateConfig'), settings({ websiteScheme: 'tealwave' }))).rejects.toMatchObject({ code: 'invalid-argument' });
    const post = await answer('POST');
    expect(post.status).toBe(405);
    expect(post.headers.allow).toBe('GET, HEAD');
  });

  it("keeps what it read for a minute, so the website's every page doesn't read the settings (#192)", async () => {
    setCacheTtlForTests(60_000);
    try {
      await db().collection(Collections.config).doc('app').set({ websiteScheme: 'navy' });
      expect(await websiteScheme(1_000_000)).toBe('navy');
      await db().collection(Collections.config).doc('app').set({ websiteScheme: 'light' });
      expect(await websiteScheme(1_000_000 + 59_000)).toBe('navy');
      expect(await websiteScheme(1_000_000 + 60_000)).toBe('light');
    } finally {
      setCacheTtlForTests(0);
    }
  });

  it("makes one kind of team: kind 'team', no teamType, even if an old app sends one (TEAM-1)", async () => {
    const { groupId } = await newTeam('pat');
    const team = (await groups().doc(groupId).get()).data()!;
    expect(team.kind).toBe('team');
    expect(team).not.toHaveProperty('teamType');
    // No default color scheme until its admins set one (SET-2).
    expect(team).not.toHaveProperty('colorScheme');
    const old = await run<{ groupId: string }>(createGroup, 'sam', {
      name: 'Old App', sport: 'soccer', teamType: 'youth', timeZone: 'America/Chicago',
    });
    expect((await groups().doc(old.groupId).get()).data()).not.toHaveProperty('teamType');
  });

  it('turns team creation off for everyone but super admins', async () => {
    await asRoot(adminOp('updateConfig'), settings({ allowUserGroupCreation: false }));
    await expect(newTeam('pat')).rejects.toMatchObject({ code: 'permission-denied', message: 'group-creation-off' });
    const { groupId } = await newTeam('root', ROOT);
    expect((await groups().doc(groupId).get()).get('ownerId')).toBe('root');
  });

  it('limits teams per person per day', async () => {
    await asRoot(adminOp('updateConfig'), settings({ maxGroupsCreatedPerUserPerDay: 1 }));
    await newTeam('pat');
    await expect(newTeam('pat')).rejects.toMatchObject({ code: 'resource-exhausted' });
    await newTeam('sam');
  });

  it('a retry of one attempt gets back the team it made, once (TEAM-1)', async () => {
    await asRoot(adminOp('updateConfig'), settings({ maxGroupsCreatedPerUserPerDay: 1 }));
    const attempt = { name: 'New Team', sport: 'soccer', timeZone: 'America/Chicago', requestId: 'attempt-0001' };
    const first = await run<{ groupId: string }>(createGroup, 'pat', attempt);
    // The phone held the first request and the app retried: the same team,
    // and the day's limit isn't spent again.
    const again = await run<{ groupId: string }>(createGroup, 'pat', attempt);
    expect(again.groupId).toBe(first.groupId);
    expect((await groups().where('createdBy', '==', 'pat').get()).size).toBe(1);
    // The same ID from someone else is their own attempt.
    const other = await run<{ groupId: string }>(createGroup, 'sam', attempt);
    expect(other.groupId).not.toBe(first.groupId);
    // A new attempt is a new team, here past the day's limit.
    await expect(run(createGroup, 'pat', { ...attempt, requestId: 'attempt-0002' })).rejects.toMatchObject({
      code: 'resource-exhausted',
    });
    await expect(run(createGroup, 'pat', { ...attempt, requestId: 'not ok!' })).rejects.toMatchObject({
      code: 'invalid-argument',
    });
  });

  it("gives new teams the default storage limit, and the built-in one when there's no setting", async () => {
    const first = await newTeam('pat');
    expect((await groups().doc(first.groupId).get()).get('storageQuotaBytes')).toBe(200 * MB);
    await asRoot(adminOp('updateConfig'), settings({ defaultStorageQuotaMb: 2048 }));
    const second = await newTeam('pat');
    expect((await groups().doc(second.groupId).get()).get('storageQuotaBytes')).toBe(2048 * MB);
    // The default is every team's without its own limit, so the first moved too.
    expect((await groups().doc(first.groupId).get()).get('storageQuotaBytes')).toBe(2048 * MB);
  });
});

describe("Boot Camp Mix's theme editor (#88)", () => {
  const config = () => db().collection(Collections.config).doc('app');
  const campThemes = async () => ((await config().get()).get('campThemes') ?? {}) as Record<string, unknown>;

  it("saves a scheme's colors over a fresh config, upper-cased, and audits it", async () => {
    await asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: { red: '#f45b5b', mustard: '#FDD023' } });
    expect(await campThemes()).toEqual({ darkarmy: { red: '#F45B5B', mustard: '#FDD023' } });
    const [entry] = await audits('saveCampTheme');
    expect(entry).toMatchObject({ actorId: 'root', targetType: 'theme', targetId: 'darkarmy', after: { red: '#F45B5B' } });
  });

  it("replaces what was saved for the scheme, and keeps the others, the first editor's themes and the settings", async () => {
    await config().set({ supportEmail: 'help@example.com', themes: { navy: { accent: '#FDD023' } }, campThemes: { army: { red: '#F45B5B' } } });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: { red: '#F45B5B', page: '#101010' } });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: { red: '#E04A3A' } });
    const saved = (await config().get()).data()!;
    expect(saved.supportEmail).toBe('help@example.com');
    expect(saved.themes).toEqual({ navy: { accent: '#FDD023' } });
    expect(saved.campThemes).toEqual({ army: { red: '#F45B5B' }, darkarmy: { red: '#E04A3A' } });
    const latest = (await audits('saveCampTheme')).at(-1)!;
    expect(latest.before).toEqual({ red: '#F45B5B', page: '#101010' });
  });

  it('refuses colors nearly the same as what they sit on, and unknown schemes or tokens', async () => {
    await expect(asRoot(adminOp('saveCampTheme'), { scheme: 'army', colors: { red: '#474C2B' } })).rejects.toMatchObject({
      details: { reason: 'unreadable-theme' },
    });
    for (const bad of [
      { scheme: 'scoreboard', colors: { red: '#F45B5B' } },
      { scheme: 'darkarmy', colors: { accent: '#F45B5B' } },
      { scheme: 'darkarmy', colors: { red: 'coral' } },
    ]) {
      await expect(asRoot(adminOp('saveCampTheme'), bad)).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    expect(await campThemes()).toEqual({});
    expect(await audits('saveCampTheme')).toEqual([]);
  });

  it('saves a header background with the colors, and drops it for the camouflage (#91)', async () => {
    await asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: { red: '#F45B5B' }, header: 'topo' });
    expect(await campThemes()).toEqual({ darkarmy: { red: '#F45B5B', header: 'topo' } });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'light', colors: {}, header: 'stripes' });
    expect((await campThemes()).light).toEqual({ header: 'stripes' });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: { red: '#F45B5B' }, header: 'camo' });
    expect((await campThemes()).darkarmy).toEqual({ red: '#F45B5B' });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'light', colors: {}, header: 'camo' });
    expect((await campThemes()).light).toBeUndefined();
    await expect(asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: {}, header: 'plaid' })).rejects.toMatchObject({
      code: 'invalid-argument',
    });
  });

  it('saves sprinkles turned off, alone or with the rest, and drops them turned back on (#98)', async () => {
    await asRoot(adminOp('saveCampTheme'), { scheme: 'navy', colors: {}, sprinkles: false });
    expect((await campThemes()).navy).toEqual({ sprinkles: false });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'navy', colors: { red: '#F45B5B' }, header: 'topo', sprinkles: false });
    expect((await campThemes()).navy).toEqual({ red: '#F45B5B', header: 'topo', sprinkles: false });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'navy', colors: { red: '#F45B5B' }, header: 'topo', sprinkles: true });
    expect((await campThemes()).navy).toEqual({ red: '#F45B5B', header: 'topo' });
    // Sprinkles on and nothing else changed is the scheme as it ships.
    await asRoot(adminOp('saveCampTheme'), { scheme: 'navy', colors: {}, sprinkles: false });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'navy', colors: {}, header: 'camo', sprinkles: true });
    expect((await campThemes()).navy).toBeUndefined();
    const latest = (await audits('saveCampTheme')).at(-2)!;
    expect(latest).toMatchObject({ targetId: 'navy', after: { sprinkles: false } });
    await expect(asRoot(adminOp('saveCampTheme'), { scheme: 'navy', colors: {}, sprinkles: 'no' })).rejects.toMatchObject({
      code: 'invalid-argument',
    });
  });

  it('puts a scheme back as it ships, from a reset or a save of no colors, and audits it', async () => {
    await asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: { red: '#F45B5B' } });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'light', colors: { red: '#F45B5B' } });
    await asRoot(adminOp('resetCampTheme'), { scheme: 'darkarmy' });
    expect(await campThemes()).toEqual({ light: { red: '#F45B5B' } });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'light', colors: {} });
    expect(await campThemes()).toEqual({});
    const [reset] = await audits('resetCampTheme');
    expect(reset).toMatchObject({ targetId: 'darkarmy', before: { red: '#F45B5B' } });
    // On a project with no config yet, a reset is a no-op.
    await config().delete();
    await asRoot(adminOp('resetCampTheme'), { scheme: 'army' });
    expect((await config().get()).exists).toBe(false);
  });

  // Owner's go 2026-12-03: "Replace Graphite with Nightfall, and then replace
  // Black with Noir." The two took the stored values dark and graphite, where
  // prod's config has what the editor saved for Black and Graphite, which the
  // apps from before still read for those two.
  it("keeps Noir's and Nightfall's under keys of their own, and never touches what was saved for Black and Graphite (#151)", async () => {
    const old = { dark: { ink: '#23241F', balloon: '#4F93B9', header: 'topo', sprinkles: false }, graphite: { header: 'halftone' } };
    await config().set({ campThemes: old });
    // A save lands under the scheme's own key, with nothing before it:
    // Black's entry isn't Noir's.
    await asRoot(adminOp('saveCampTheme'), { scheme: 'dark', colors: { red: '#f45b5b' } });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'graphite', colors: {}, header: 'stripes' });
    expect(await campThemes()).toEqual({ ...old, noir: { red: '#F45B5B' }, nightfall: { header: 'stripes' } });
    // The audit's target is still the scheme.
    const [first, second] = await audits('saveCampTheme');
    expect(first).toMatchObject({ targetType: 'theme', targetId: 'dark', after: { red: '#F45B5B' } });
    expect(first.before ?? null).toBeNull();
    expect(second).toMatchObject({ targetId: 'graphite', after: { header: 'stripes' } });
    // The next save replaces its own entry.
    await asRoot(adminOp('saveCampTheme'), { scheme: 'dark', colors: { red: '#E04A3A' } });
    expect((await audits('saveCampTheme')).at(-1)!.before).toEqual({ red: '#F45B5B' });
    // Put back as it ships, by a reset or a save of nothing: only its own
    // entry goes.
    await asRoot(adminOp('resetCampTheme'), { scheme: 'dark' });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'graphite', colors: {} });
    expect(await campThemes()).toEqual(old);
    const [reset] = await audits('resetCampTheme');
    expect(reset).toMatchObject({ targetId: 'dark', before: { red: '#E04A3A' } });
    // With nothing of its own saved, a reset leaves Black's there too.
    await asRoot(adminOp('resetCampTheme'), { scheme: 'dark' });
    expect(await campThemes()).toEqual(old);
  });
});

describe('see-through colors in the theme editor (#135)', () => {
  const config = () => db().collection(Collections.config).doc('app');
  const campThemes = async () => ((await config().get()).get('campThemes') ?? {}) as Record<string, unknown>;

  it('saves them beside the colors, leaving out the solid ones, alone or with nothing else', async () => {
    await asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: { red: '#F45B5B' }, opacity: { panel: 80, mustard: 100 } });
    expect((await campThemes()).darkarmy).toEqual({ red: '#F45B5B', opacity: { panel: 80 } });
    await asRoot(adminOp('saveCampTheme'), { scheme: 'light', colors: {}, opacity: { answerRow: 50 } });
    expect((await campThemes()).light).toEqual({ opacity: { answerRow: 50 } });
    // All solid again, and nothing else: back as it ships.
    await asRoot(adminOp('saveCampTheme'), { scheme: 'light', colors: {}, opacity: { answerRow: 100 } });
    expect((await campThemes()).light).toBeUndefined();
    const [entry] = await audits('saveCampTheme');
    expect(entry).toMatchObject({ targetId: 'darkarmy', after: { opacity: { panel: 80 } } });
  });

  it('refuses words, the page, and anything past 50% see-through, and checks the colors as they look', async () => {
    for (const opacity of [{ text: 80 }, { page: 80 }, { panel: 45 }, { panel: 80.5 }]) {
      await expect(asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: {}, opacity })).rejects.toMatchObject({
        code: 'invalid-argument',
      });
    }
    await expect(
      asRoot(adminOp('saveCampTheme'), { scheme: 'darkarmy', colors: { balloon: '#484848' }, opacity: { balloon: 50 } }),
    ).rejects.toMatchObject({ details: { reason: 'unreadable-theme', parts: ['balloon on page'] } });
    expect(await campThemes()).toEqual({});
  });
});

describe("a scheme's twelve custom colors (#128)", () => {
  const config = () => db().collection(Collections.config).doc('app');
  const custom = async () => ((await config().get()).get('campCustomColors') ?? {}) as Record<string, unknown>;
  const slots = (...set: [number, string][]) => {
    const out: (string | null)[] = Array(12).fill(null);
    for (const [i, hex] of set) out[i] = hex;
    return out;
  };

  it("saves a scheme's slots over a fresh config, upper-cased, apart from its look, and audits it", async () => {
    await asRoot(adminOp('saveCampTheme'), { scheme: 'dark', colors: { red: '#F45B5B' } });
    await asRoot(adminOp('saveCampCustomColors'), { scheme: 'dark', colors: slots([0, '#4f93b9'], [11, '#F4EAD0']) });
    expect(await custom()).toEqual({ dark: slots([0, '#4F93B9'], [11, '#F4EAD0']) });
    const saved = (await config().get()).data()!;
    // The look stays as it was (Noir's, under its own key, #151; the slots
    // are under the scheme's value), and putting it back keeps the slots.
    expect(saved.campThemes).toEqual({ noir: { red: '#F45B5B' } });
    await asRoot(adminOp('resetCampTheme'), { scheme: 'dark' });
    expect(await custom()).toEqual({ dark: slots([0, '#4F93B9'], [11, '#F4EAD0']) });
    const [entry] = await audits('saveCampCustomColors');
    expect(entry).toMatchObject({ actorId: 'root', targetType: 'theme', targetId: 'dark', after: { colors: slots([0, '#4F93B9'], [11, '#F4EAD0']) } });
  });

  it("replaces a scheme's slots whole, leaves the other schemes, and takes them away when all are empty", async () => {
    await asRoot(adminOp('saveCampCustomColors'), { scheme: 'dark', colors: slots([0, '#4F93B9']) });
    await asRoot(adminOp('saveCampCustomColors'), { scheme: 'navy', colors: slots([3, '#FF7F66']) });
    await asRoot(adminOp('saveCampCustomColors'), { scheme: 'dark', colors: slots([5, '#B08AE0']) });
    expect(await custom()).toEqual({ dark: slots([5, '#B08AE0']), navy: slots([3, '#FF7F66']) });
    await asRoot(adminOp('saveCampCustomColors'), { scheme: 'dark', colors: slots() });
    expect(await custom()).toEqual({ navy: slots([3, '#FF7F66']) });
    const latest = (await audits('saveCampCustomColors')).at(-1)!;
    expect(latest).toMatchObject({ targetId: 'dark', before: { colors: slots([5, '#B08AE0']) } });
    expect(latest.after ?? null).toBeNull();
    // Emptying a scheme on a project with no config yet is a no-op.
    await config().delete();
    await asRoot(adminOp('saveCampCustomColors'), { scheme: 'army', colors: slots() });
    expect((await config().get()).exists).toBe(false);
  });

  it('refuses anything but twelve slots of #RRGGBB or empty, and an unknown scheme', async () => {
    for (const bad of [
      { scheme: 'dark', colors: slots().slice(0, 11) },
      { scheme: 'dark', colors: [...slots(), null] },
      { scheme: 'dark', colors: slots([0, 'red']) },
      { scheme: 'dark', colors: slots([0, '#12345']) },
      { scheme: 'teal', colors: slots([0, '#4F93B9']) },
      { scheme: 'dark' },
    ]) {
      await expect(asRoot(adminOp('saveCampCustomColors'), bad)).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    expect(await custom()).toEqual({});
    expect(await audits('saveCampCustomColors')).toEqual([]);
  });
});

describe('the dues tags for everyone (#176)', () => {
  const config = () => db().collection(Collections.config).doc('app');
  const dueTags = async () => (await config().get()).get('dueTags') ?? null;
  const shipped = { soonDays: 7, pastDueDays: 10 };

  it('saves words, colors for light and dark schemes, and days over a fresh config, colors upper-cased and blanks left out, and audits it', async () => {
    await asRoot(adminOp('saveDueTags'), {
      labels: { en: { pastDue: '  Late ', unpaid: 'Owes', paid: '   ' }, es: { dueToday: '' } },
      colors: { light: { pastDue: '#b91c1c' }, dark: { pastDue: '#ff6259' } },
      soonDays: 3,
      pastDueDays: 2,
    });
    const saved = {
      labels: { en: { pastDue: 'Late', unpaid: 'Owes' } },
      colors: { light: { pastDue: '#B91C1C' }, dark: { pastDue: '#FF6259' } },
      soonDays: 3,
      pastDueDays: 2,
    };
    expect(await dueTags()).toEqual(saved);
    expect((await config().get()).get('updatedAt')).toBeInstanceOf(Timestamp);
    const [entry] = await audits('saveDueTags');
    expect(entry).toMatchObject({ actorId: 'root', targetType: 'config', targetId: 'dueTags', after: saved });
    expect(entry.before ?? null).toBeNull();
  });

  it('replaces them whole, keeps the rest of the config, and takes them away when all are as the app ships', async () => {
    await config().set({ maxUploadMb: 10, campThemes: { noir: { red: '#F45B5B' } } });
    await asRoot(adminOp('saveDueTags'), { colors: { light: { paid: '#15803D' } }, ...shipped });
    await asRoot(adminOp('saveDueTags'), { labels: { en: { waived: 'Excused' } }, ...shipped });
    expect(await dueTags()).toEqual({ labels: { en: { waived: 'Excused' } }, ...shipped });
    // Days alone aren't as the app ships.
    await asRoot(adminOp('saveDueTags'), { soonDays: 0, pastDueDays: 10 });
    expect(await dueTags()).toEqual({ soonDays: 0, pastDueDays: 10 });
    await asRoot(adminOp('saveDueTags'), { labels: { en: { paid: ' ' } }, colors: { light: {}, dark: {} }, ...shipped });
    const saved = (await config().get()).data()!;
    expect(saved.dueTags).toBeUndefined();
    expect(saved).toMatchObject({ maxUploadMb: 10, campThemes: { noir: { red: '#F45B5B' } } });
    const latest = (await audits('saveDueTags')).at(-1)!;
    expect(latest.before).toEqual({ soonDays: 0, pastDueDays: 10 });
    expect(latest.after ?? null).toBeNull();
    // As the app ships on a project with no config yet: nothing is made.
    await config().delete();
    await asRoot(adminOp('saveDueTags'), shipped);
    expect((await config().get()).exists).toBe(false);
  });

  it('Platform settings, saved from any version of the app, leave them as they were', async () => {
    await asRoot(adminOp('saveDueTags'), { labels: { en: { pastDue: 'Late' } }, soonDays: 5, pastDueDays: 14 });
    await asRoot(adminOp('updateConfig'), {
      allowUserGroupCreation: true,
      maxGroupsCreatedPerUserPerDay: 5,
      defaultStorageQuotaMb: 500,
      maxUploadMb: 10,
      supportEmail: 'support@getbattleplan.app',
      announcementBanner: null,
    });
    expect(await dueTags()).toEqual({ labels: { en: { pastDue: 'Late' } }, soonDays: 5, pastDueDays: 14 });
  });

  it('refuses days out of range or not whole, words too long or with line breaks, colors that are not #RRGGBB, unknown tags or languages, and too many languages', async () => {
    const languages = Object.fromEntries(
      Array.from({ length: 21 }, (_, i) => [`l${String.fromCharCode(97 + i)}`, { paid: 'Paid' }]),
    );
    for (const bad of [
      { soonDays: -1, pastDueDays: 10 },
      { soonDays: 31, pastDueDays: 10 },
      { soonDays: 7, pastDueDays: 0 },
      { soonDays: 7, pastDueDays: 91 },
      { soonDays: 2.5, pastDueDays: 10 },
      { soonDays: 7, pastDueDays: '10' },
      { soonDays: 7 },
      { labels: { en: { pastDue: 'x'.repeat(21) } }, ...shipped },
      { labels: { en: { pastDue: 'Past\ndue' } }, ...shipped },
      { labels: { en: { pastDue: 'Past\u0000due' } }, ...shipped },
      { labels: { en: { pastDue: 7 } }, ...shipped },
      { labels: { en: { overdue: 'Overdue' } }, ...shipped },
      { labels: { English: { pastDue: 'Late' } }, ...shipped },
      { labels: languages, ...shipped },
      { colors: { light: { pastDue: 'red' } }, ...shipped },
      { colors: { dark: { pastDue: '#12345' } }, ...shipped },
      { colors: { dark: { waived: '' } }, ...shipped },
      { colors: { light: { overdue: '#FF0000' } }, ...shipped },
    ]) {
      await expect(asRoot(adminOp('saveDueTags'), bad), JSON.stringify(bad)).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    expect(await dueTags()).toBeNull();
    expect(await audits('saveDueTags')).toEqual([]);
    // Twenty languages and twenty letters are fine.
    const twenty = Object.fromEntries(Object.entries(languages).slice(0, 20));
    await asRoot(adminOp('saveDueTags'), { labels: twenty, ...shipped });
    await asRoot(adminOp('saveDueTags'), { labels: { en: { pastDue: 'x'.repeat(20) } }, ...shipped });
    expect(await dueTags()).toEqual({ labels: { en: { pastDue: 'x'.repeat(20) } }, ...shipped });
  });
});

describe('the minimum app versions (ADMIN-13, #193)', () => {
  const APPS = { ios: '1:1:ios:aaa', android: '1:1:android:bbb' };
  const KEY = 'min_supported_version';
  type View = {
    status: string;
    versions: Record<string, string> | null;
    choices: Record<string, { version: string; people: number }[]> | null;
    days: number;
  };
  const get = () => asRoot<View>(adminOp('getMinVersions'));
  const set = (versions: object) => asRoot<View>(adminOp('setMinVersions'), versions);
  /** Prod's template before the panel ever saved: one value for everyone, made in the console. */
  const single = (value = '1.5.9') => ({
    conditions: [],
    parameters: { [KEY]: { defaultValue: { value }, description: 'Oldest app version allowed.', valueType: 'STRING' } },
    parameterGroups: {},
    version: { versionNumber: '1', updateOrigin: 'CONSOLE' },
  });
  const parameter = () => (rc.template as unknown as RemoteConfigTemplate).parameters[KEY];

  beforeEach(async () => {
    setPhoneAppsForTests(APPS);
    rc.template = single();
    await opened('pat', 'ios 1.5.11 705 0', 'web 1.5.11 706 3', 'ios 1.5.8 688 10');
    await opened('sam', 'ios 1.5.11 708 1', 'android 1.5.10 698 2');
    await opened('lee', 'android 1.5.12 711 2');
    // Opened only before the 30 days.
    await opened('root', 'web 1.5.2 650 31', 'android 1.6.0 800 45');
  });

  it("reads each platform's minimum and what it may be set to, with the people on each version", async () => {
    expect(await get()).toEqual({
      status: 'ok',
      versions: { ios: '1.5.9', android: '1.5.9', web: '1.5.9' },
      choices: {
        // pat's and sam's 1.5.11 are two builds of it.
        ios: [
          { version: '1.5.11', people: 2 },
          { version: '1.5.9', people: 0 },
          { version: '1.5.8', people: 1 },
          { version: '0.0.0', people: 0 },
        ],
        android: [
          { version: '1.5.12', people: 1 },
          { version: '1.5.10', people: 1 },
          { version: '1.5.9', people: 0 },
          { version: '0.0.0', people: 0 },
        ],
        web: [
          { version: '1.5.11', people: 1 },
          { version: '1.5.9', people: 0 },
          { version: '0.0.0', people: 0 },
        ],
      },
      days: 30,
    });
    expect(rc.published).toEqual([]);
    expect(await audits('setMinVersions')).toEqual([]);
  });

  it("publishes a minimum for each platform: the phones' under a condition on their app, the web's as the default, and audits it", async () => {
    const view = await set({ ios: '1.5.11', android: '1.5.10', web: '1.5.9' });
    expect(view.status).toBe('ok');
    expect(view.versions).toEqual({ ios: '1.5.11', android: '1.5.10', web: '1.5.9' });
    expect(rc.published).toEqual([
      {
        conditions: [
          { name: 'iPhone and iPad', expression: "app.id == '1:1:ios:aaa'", tagColor: 'BLUE' },
          { name: 'Android', expression: "app.id == '1:1:android:bbb'", tagColor: 'GREEN' },
        ],
        parameters: {
          [KEY]: {
            defaultValue: { value: '1.5.9' },
            conditionalValues: { 'iPhone and iPad': { value: '1.5.11' }, Android: { value: '1.5.10' } },
            description: 'Oldest app version allowed.',
            valueType: 'STRING',
          },
        },
        parameterGroups: {},
        version: { description: 'Minimum app versions, set in the Super Admin Panel' },
      },
    ]);
    expect(await audits('setMinVersions')).toMatchObject([
      {
        actorId: 'root',
        targetType: 'config',
        targetId: 'minVersions',
        before: { ios: '1.5.9', android: '1.5.9', web: '1.5.9' },
        after: { ios: '1.5.11', android: '1.5.10', web: '1.5.9' },
      },
    ]);
    // And it reads back as it was saved.
    expect((await get()).versions).toEqual({ ios: '1.5.11', android: '1.5.10', web: '1.5.9' });
  });

  it('changes one platform and leaves the others, a second save using the conditions the first made', async () => {
    await set({ ios: '1.5.11', android: '1.5.9', web: '1.5.9' });
    await set({ ios: '1.5.11', android: '1.5.9', web: '1.5.11' });
    expect(rc.published).toHaveLength(2);
    expect((rc.template.conditions as unknown[]).length).toBe(2);
    expect(parameter()).toMatchObject({
      defaultValue: { value: '1.5.11' },
      conditionalValues: { 'iPhone and iPad': { value: '1.5.11' }, Android: { value: '1.5.9' } },
    });
    // No minimum is a choice too, and so is going back down.
    await set({ ios: '0.0.0', android: '1.5.9', web: '1.5.11' });
    expect((await get()).versions).toEqual({ ios: '0.0.0', android: '1.5.9', web: '1.5.11' });
    expect((await audits('setMinVersions')).map((e) => e.after.ios)).toEqual(['1.5.11', '1.5.11', '0.0.0']);
  });

  it("publishes and audits nothing when it's saved as it stands", async () => {
    const view = await set({ ios: '1.5.9', android: '1.5.9', web: '1.5.9' });
    expect(view.versions).toEqual({ ios: '1.5.9', android: '1.5.9', web: '1.5.9' });
    expect(rc.published).toEqual([]);
    expect(await audits('setMinVersions')).toEqual([]);
  });

  it("refuses a version the platform's drop-down doesn't offer", async () => {
    for (const bad of [
      // Nobody has opened it: an app the store may not have yet.
      { ios: '1.5.12', android: '1.5.9', web: '1.5.9' },
      // Only before the 30 days.
      { ios: '1.5.9', android: '1.6.0', web: '1.5.9' },
      // Another platform's.
      { ios: '1.5.9', android: '1.5.9', web: '1.5.10' },
      // Not a version, or one missing.
      { ios: 'newest', android: '1.5.9', web: '1.5.9' },
      { ios: '1.5.9', android: '1.5.9' },
      { ios: '1.5.11 ', android: '1.5.9', web: '1.5.9' },
    ]) {
      await expect(set(bad), JSON.stringify(bad)).rejects.toMatchObject({ code: 'invalid-argument' });
    }
    await expect(set({ ios: '1.5.12', android: '1.5.9', web: '1.5.9' })).rejects.toMatchObject({ message: 'unknown-version' });
    expect(rc.published).toEqual([]);
    expect(await audits('setMinVersions')).toEqual([]);
  });

  it('leaves the rest of the template as it was', async () => {
    const other = { defaultValue: { value: 'on' }, conditionalValues: { Beta: { value: 'off' } } };
    rc.template = {
      ...single(),
      conditions: [{ name: 'Beta', expression: 'percent <= 10', tagColor: 'PINK' }],
      parameters: { ...single().parameters, new_thing: other },
      parameterGroups: { Others: { parameters: { another: { defaultValue: { value: '1' } } } } },
    };
    await set({ ios: '1.5.11', android: '1.5.9', web: '1.5.9' });
    const saved = rc.template as unknown as RemoteConfigTemplate;
    expect(saved.conditions.map((c) => c.name)).toEqual(['Beta', 'iPhone and iPad', 'Android']);
    expect(saved.parameters.new_thing).toEqual(other);
    expect(saved.parameterGroups).toEqual({ Others: { parameters: { another: { defaultValue: { value: '1' } } } } });
  });

  it("publishes nothing when someone changed the template between its read and its publish, so their change isn't written over", async () => {
    // The console moves every minimum meanwhile.
    rc.beforePublish = () => {
      rc.template = single('1.5.11');
      rc.etag += 1;
    };
    await expect(set({ ios: '1.5.11', android: '1.5.9', web: '1.5.9' })).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'min-versions-changed',
    });
    expect(rc.published).toEqual([]);
    expect(parameter().defaultValue).toEqual({ value: '1.5.11' });
    // The other ways Remote Config says so.
    for (const stale of [rcError('aborted'), rcError('invalid-argument', '[VERSION_MISMATCH]: Expected version 3')]) {
      rc.failPublish.push(stale);
      await expect(set({ ios: '0.0.0', android: '1.5.11', web: '1.5.11' })).rejects.toMatchObject({ message: 'min-versions-changed' });
    }
    expect(await audits('setMinVersions')).toEqual([]);
  });

  it('publishes and audits nothing when Remote Config refuses the template for anything else', async () => {
    rc.failPublish.push(rcError('invalid-argument', 'No such app id'));
    await expect(set({ ios: '1.5.11', android: '1.5.9', web: '1.5.9' })).rejects.toMatchObject({
      code: 'internal',
      message: 'min-versions-not-saved',
    });
    expect(rc.published).toEqual([]);
    expect(await audits('setMinVersions')).toEqual([]);
  });

  it("says it isn't set up when the functions' account may not use Remote Config", async () => {
    rc.failRead.push(rcError('permission-denied'));
    expect(await get()).toEqual({ status: 'not-set-up', versions: null, choices: null, days: 30 });
    rc.failRead.push(rcError('permission-denied'));
    await expect(set({ ios: '1.5.11', android: '1.5.9', web: '1.5.9' })).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'min-versions-not-set-up',
    });
    // May read, but not publish.
    rc.failPublish.push(rcError('permission-denied'));
    await expect(set({ ios: '1.5.11', android: '1.5.9', web: '1.5.9' })).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'min-versions-not-set-up',
    });
    expect(rc.published).toEqual([]);
    // Any other failure to read is an error, not a state of the page.
    rc.failRead.push(rcError('internal-error'));
    await expect(get()).rejects.toMatchObject({ code: 'remote-config/internal-error' });
  });

  it("is unavailable in a project with no phone apps to tell apart, which is the emulators, and doesn't ask Remote Config", async () => {
    setPhoneAppsForTests(null);
    expect(await get()).toEqual({ status: 'unavailable', versions: null, choices: null, days: 30 });
    await expect(set({ ios: '0.0.0', android: '0.0.0', web: '0.0.0' })).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'min-versions-unavailable',
    });
    expect(rc.reads).toBe(0);
  });

  it('refuses a super admin whose claim was taken away, though their token still has it', async () => {
    await auth().setCustomUserClaims('root', {});
    await expect(set({ ios: '1.5.11', android: '1.5.9', web: '1.5.9' })).rejects.toMatchObject({ code: 'permission-denied' });
    expect(rc.reads).toBe(0);
    expect(rc.published).toEqual([]);
  });
});

describe('adding guardians by email needs a verified email (SAFE-5)', () => {
  const VERIFIED = { email_verified: true };
  const UNVERIFIED = { email_verified: false };
  beforeEach(async () => {
    await team('colts', 'Colts U10', { ownerId: 'pat', playerCount: 1 });
    await member('colts', 'pat', 'owner', 'Pat Owner');
    await db().collection(Collections.players).doc('emma').set({ groupId: 'colts', displayName: 'Emma', displayNameLower: 'emma' });
  });

  it('refuses guardian emails from an unverified admin, and takes players alone', async () => {
    const withEmail = { groupId: 'colts', players: [{ name: 'Mia', guardians: [{ email: 'kim@example.com' }] }] };
    await expect(run(addPlayers, 'pat', withEmail, UNVERIFIED)).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'email-not-verified',
    });
    await run(addPlayers, 'pat', { groupId: 'colts', players: [{ name: 'Ava' }] }, UNVERIFIED);
    await run(addPlayers, 'pat', withEmail, VERIFIED);
    const names = (await db().collection(Collections.players).where('groupId', '==', 'colts').get()).docs.map((d) =>
      d.get('displayName'),
    );
    expect(names.sort()).toEqual(['Ava', 'Emma', 'Mia']);
  });

  it('refuses inviting a guardian from an unverified account', async () => {
    const input = { groupId: 'colts', playerId: 'emma', email: 'kim@example.com' };
    await expect(run(inviteGuardian, 'pat', input, UNVERIFIED)).rejects.toMatchObject({
      code: 'failed-precondition',
      message: 'email-not-verified',
    });
    await run(inviteGuardian, 'pat', input, VERIFIED);
    const links = await db().collection(Collections.playerGuardians).where('playerId', '==', 'emma').get();
    expect(links.size).toBe(1);
  });
});
