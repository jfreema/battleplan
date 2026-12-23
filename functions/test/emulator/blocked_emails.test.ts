// Blocked emails (#215, ADMIN-21), against the Firestore and Auth emulators
// with the email provider faked: super admins put addresses and domains on
// the list and take them off; nothing of any kind is sent to a blocked
// address, nothing is kept in emailFailures and nobody is told, while a real
// failure still is; whoever added the address is told it isn't emailed; and
// the addresses set aside for testing are blocked with no list at all. Run
// with:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { sendAccountSetupEmail, sendSetupEmail } from '../../src/accounts/service.js';
import { admin } from '../../src/admin/handlers.js';
import { setTestAddressesBlockedForTests } from '../../src/email/blocklist.js';
import { emailBudgetDocId, type EmailKind } from '../../src/email/budget.js';
import { EMAIL_KIND_LABELS } from '../../src/email/failures.js';
import { sendEmail } from '../../src/email/service.js';
import { invites } from '../../src/invites/handlers.js';
import { inviteGuardian } from '../../src/players/handlers.js';
import { auth, db } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';
import { addMemberByEmail, resendSetupEmail } from '../../src/teams/handlers.js';

const realFetch = globalThis.fetch;
const wasEmulator = process.env.FUNCTIONS_EMULATOR;
const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
/** The provider's answer, and who it was asked to send to. */
let status = 200;
const delivered: string[] = [];

const ROOT = { superAdmin: true, email_verified: true };
const VERIFIED = { email_verified: true };
type Callable = { run: (request: never) => Promise<unknown> };
/** Runs [fn] as [uid], with [token] claims. */
const run = <T = Record<string, unknown>>(fn: Callable, uid: string, data: object = {}, token: object = VERIFIED) =>
  fn.run({ data, auth: { uid, token }, rawRequest: { ip: '1.2.3.4' } } as never) as Promise<T>;

type View = { pattern?: string; entries: { pattern: string; by: string | null; at: string | null }[]; always: string[] };
const op = (name: string, data: object = {}, uid = 'root', token: object = ROOT) => run<View>(admin, uid, { op: name, data }, token);
const block = (pattern: string, sure?: boolean) => op('blockEmail', { pattern, ...(sure === undefined ? {} : { sure }) });
const patterns = (view: View) => view.entries.map((e) => e.pattern);

const mail = (to: string) => ({ to, subject: 'Hi', text: 'Hi', html: '<p>Hi</p>' });
const count = async (collection: string) => (await db().collection(collection).get()).size;
const refused = (message: string) => ({ code: 'failed-precondition', message });
/** The audit entries for [action], oldest first. */
const audits = async (action: string) =>
  (await db().collection(Collections.auditLogs).where('action', '==', action).get()).docs
    .map((d) => d.data())
    .sort((a, b) => a.createdAt.toMillis() - b.createdAt.toMillis());

async function person(uid: string, email: string, superAdmin = false): Promise<void> {
  await auth().createUser({ uid, email, emailVerified: true });
  if (superAdmin) await auth().setCustomUserClaims(uid, { superAdmin: true });
  await db().collection(Collections.users).doc(uid).set({
    displayName: uid, email, status: 'active', signInMethods: ['password'], notificationPrefs: {}, ...(superAdmin ? { superAdmin } : {}),
  });
}

beforeAll(() => {
  // Never point these tests at a real project.
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Run with npm run emulators:test');
  }
  // A key, so sendEmail really sends, to a provider that answers as told.
  process.env.RESEND_API_KEY = 're_test';
  vi.stubGlobal('fetch', async (url: string | URL | Request, init?: RequestInit) => {
    if (!String(url).startsWith('https://api.resend.com/')) return realFetch(url, init);
    delivered.push((JSON.parse(String(init?.body)) as { to: string }).to);
    return new Response(status === 200 ? '{"id":"x"}' : '{"message":"Invalid `to` field."}', { status });
  });
});

afterAll(() => {
  delete process.env.RESEND_API_KEY;
  if (wasEmulator !== undefined) process.env.FUNCTIONS_EMULATOR = wasEmulator;
  vi.unstubAllGlobals();
});

// thunder: pat owns it, and emma plays on it. root is a super admin.
beforeEach(async () => {
  const clear = async (url: string) => expect((await realFetch(url, { method: 'DELETE' })).ok).toBe(true);
  await clear(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`);
  await clear(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${project()}/accounts`);
  delete process.env.FUNCTIONS_EMULATOR;
  status = 200;
  delivered.length = 0;
  await person('root', 'root@example.com', true);
  await person('pat', 'pat@example.com');
  await db().collection(Collections.groups).doc('thunder').set({
    name: 'Thunder', nameLower: 'thunder', sport: 'softball', kind: 'team', status: 'active', ownerId: 'pat', memberCount: 1,
    playerCount: 1, storageBytes: 0, archivedAt: null, suspendedAt: null, createdAt: Timestamp.now(),
  });
  await db().collection(Collections.groupMembers).doc(groupMemberId('thunder', 'pat')).set({
    groupId: 'thunder', uid: 'pat', role: 'owner', displayName: 'Pat', notificationLevel: 'all', joinedAt: Timestamp.now(),
  });
  await db().collection(Collections.players).doc('emma').set({ groupId: 'thunder', displayName: 'Emma', status: 'active' });
});

afterEach(() => setTestAddressesBlockedForTests(null));

describe("the super admins' list (ADMIN-21)", () => {
  it('puts entries on, newest first, with who and when, and takes them off, each audited', async () => {
    expect(await op('listBlockedEmails')).toMatchObject({ entries: [], always: expect.arrayContaining(['*example.com', '*test']) });
    expect((await block(' Kim@Thunder.com ')).pattern).toBe('kim@thunder.com');
    const view = await block('rival.com');
    expect(view.pattern).toBe('*@rival.com');
    expect(view.entries).toEqual([
      { pattern: '*@rival.com', by: 'root', at: expect.stringMatching(/^\d{4}-.*Z$/) },
      { pattern: 'kim@thunder.com', by: 'root', at: expect.any(String) },
    ]);
    expect(patterns(await op('listBlockedEmails'))).toEqual(['*@rival.com', 'kim@thunder.com']);
    expect(patterns(await op('unblockEmail', { pattern: 'kim@thunder.com' }))).toEqual(['*@rival.com']);
    // One that isn't there changes nothing, and isn't audited.
    expect(patterns(await op('unblockEmail', { pattern: 'kim@thunder.com' }))).toEqual(['*@rival.com']);
    expect((await audits('blockEmail')).map((a) => [a.actorId, a.targetId, a.after.pattern])).toEqual([
      ['root', 'blockedEmails', 'kim@thunder.com'],
      ['root', 'blockedEmails', '*@rival.com'],
    ]);
    expect((await audits('unblockEmail')).map((a) => a.before.pattern)).toEqual(['kim@thunder.com']);
  });

  it("refuses what isn't an address or a domain, what's blocked already, and one past the most it holds", async () => {
    await expect(block('kim')).rejects.toMatchObject(refused('not-an-address'));
    await expect(block('*com')).rejects.toMatchObject(refused('not-an-address'));
    await block('*rival.com');
    for (const again of ['*rival.com', '*@rival.com', 'kim@mail.rival.com', '*@example.com', 'jordan@example.com', '*.test']) {
      await expect(block(again), again).rejects.toMatchObject(refused(again === '*.test' ? 'not-an-address' : 'already-blocked'));
    }
    await db().doc('config/blockedEmails').set({
      entries: Array.from({ length: Limits.blockedEmailsMax }, (_, i) => ({ pattern: `p${i}@rival.com`, by: 'root', at: Timestamp.now() })),
    });
    await expect(block('kim@thunder.com')).rejects.toMatchObject(refused('list-full'));
  });

  it('asks before everyone at a big email provider, but not for one person there', async () => {
    await expect(block('*@gmail.com')).rejects.toMatchObject(refused('common-domain'));
    await expect(block('*icloud.com', false)).rejects.toMatchObject(refused('common-domain'));
    expect(patterns(await block('kim@gmail.com'))).toEqual(['kim@gmail.com']);
    expect(patterns(await block('*@gmail.com', true))).toEqual(['*@gmail.com', 'kim@gmail.com']);
  });

  it('is for super admins alone', async () => {
    for (const name of ['listBlockedEmails', 'blockEmail', 'unblockEmail']) {
      await expect(op(name, { pattern: 'kim@thunder.com' }, 'pat', VERIFIED)).rejects.toMatchObject({ code: 'permission-denied' });
    }
    expect(await count(Collections.config)).toBe(0);
  });
});

describe('a blocked address (#215)', () => {
  it('gets no email of any kind, and none is a failure or counts toward the day', async () => {
    await block('*@rival.com');
    // The provider would refuse them all, which would be told if it were asked.
    status = 422;
    for (const kind of Object.keys(EMAIL_KIND_LABELS) as EmailKind[]) {
      expect(await sendEmail(mail('Kim@Rival.com'), kind), kind).toBe(false);
    }
    expect(delivered).toEqual([]);
    expect(await count(Collections.emailFailures)).toBe(0);
    expect(await count(Collections.notifications)).toBe(0);
    expect((await db().collection(Collections.rateLimits).doc(emailBudgetDocId()).get()).exists).toBe(false);
    // Anyone else's is tried, and told when it fails.
    expect(await sendEmail(mail('kim@notrival.com'), 'invite')).toBe(false);
    expect(delivered).toEqual(['kim@notrival.com']);
    expect(await count(Collections.emailFailures)).toBe(1);
    expect(await count(Collections.notifications)).toBe(1);
    // Off the list, it's emailed again at once.
    status = 200;
    await op('unblockEmail', { pattern: '*@rival.com' });
    expect(await sendEmail(mail('kim@rival.com'), 'invite')).toBe(true);
  });

  it('is never asked about at Firebase, whose refusal alerted before', async () => {
    await block('*rival.com');
    const link = vi.spyOn(auth(), 'generateSignInWithEmailLink')
      .mockRejectedValue(Object.assign(new Error('OPERATION_NOT_ALLOWED'), { code: 'auth/operation-not-allowed' }));
    try {
      expect(await sendSetupEmail('jordan@mail.rival.com', 'Tigers', 'Pat')).toBe(false);
      expect(await sendAccountSetupEmail('jordan@rival.com', 'Root')).toBe(false);
      expect(link).not.toHaveBeenCalled();
      expect(await count(Collections.emailFailures)).toBe(0);
      // A real person's still is, and Firebase refusing still alerts.
      expect(await sendSetupEmail('jordan@thunder.com', 'Tigers', 'Pat')).toBe(false);
      expect(await count(Collections.emailFailures)).toBe(1);
      expect(await count(Collections.notifications)).toBe(1);
    } finally {
      link.mockRestore();
    }
  });

  it('is still added to a team, and the admin is told BattlePlan does not email it', async () => {
    await block('kim@rival.com');
    const result = await run(addMemberByEmail, 'pat', {
      groupId: 'thunder', entries: [{ name: 'Kim', email: 'Kim@rival.com' }, { name: 'Lee', email: 'lee@rival.com' }],
    });
    expect(result).toMatchObject({ invited: 2, emailFailed: ['kim@rival.com'], emailBlocked: ['kim@rival.com'], emailLimited: [] });
    expect(delivered).toEqual(['lee@rival.com']);
    // Resending it says why, and doesn't count toward the team's day.
    const { uid } = await auth().getUserByEmail('kim@rival.com');
    await expect(run(resendSetupEmail, 'pat', { groupId: 'thunder', uid })).rejects.toMatchObject(refused('email-blocked'));
    // A guardian by email says so too.
    expect(await run(inviteGuardian, 'pat', { groupId: 'thunder', playerId: 'emma', email: 'kim@rival.com' })).toMatchObject({
      invited: true, emailFailed: true, emailBlocked: true,
    });
    expect(await run(inviteGuardian, 'pat', { groupId: 'thunder', playerId: 'emma', email: 'lee@rival.com' })).toMatchObject({
      invited: true, emailFailed: false, emailBlocked: false,
    });
  });

  it('gets no email invite, and one made before it was blocked is not resent', async () => {
    const send = (emails: string[]) => run(invites, 'pat', { op: 'sendEmailInvites', data: { groupId: 'thunder', emails } });
    expect(await send(['kim@rival.com'])).toEqual({ invited: 1, sent: 1, notSent: [], blocked: [] });
    await block('*@rival.com');
    expect(await send(['Kim@rival.com', 'lee@thunder.com'])).toEqual({ invited: 1, sent: 1, notSent: [], blocked: ['kim@rival.com'] });
    expect(await send(['kim@rival.com'])).toEqual({ invited: 0, sent: 0, notSent: [], blocked: ['kim@rival.com'] });
    expect(delivered).toEqual(['kim@rival.com', 'lee@thunder.com']);
    const made = await db().collection(Collections.invites).where('email', '==', 'kim@rival.com').get();
    expect(made.size).toBe(1);
    await expect(run(invites, 'pat', { op: 'resendEmailInvite', data: { code: made.docs[0].id } })).rejects.toMatchObject(
      refused('email-blocked'),
    );
  });

  it("the Super Admin Panel says so for a password reset and a new account's setup email", async () => {
    await block('kim@rival.com');
    const { uid, emailBlocked } = await run<{ uid: string; emailBlocked: boolean }>(
      admin, 'root', { op: 'createUser', data: { email: 'kim@rival.com', displayName: 'Kim' } }, ROOT,
    );
    expect(emailBlocked).toBe(true);
    await expect(op('sendPasswordReset', { uid })).rejects.toMatchObject(refused('email-blocked'));
    expect(await audits('sendPasswordReset')).toEqual([]);
    expect(delivered).toEqual([]);
    expect(await run(admin, 'root', { op: 'createUser', data: { email: 'lee@rival.com', displayName: 'Lee' } }, ROOT)).toMatchObject({
      emailBlocked: false,
    });
  });
});

describe('the addresses set aside for testing (#215)', () => {
  it('are blocked with no list, as they run in dev and prod: a Google Play test adding jordan@example.com', async () => {
    setTestAddressesBlockedForTests(true);
    status = 422;
    const result = await run(addMemberByEmail, 'pat', { groupId: 'thunder', entries: [{ name: 'Jordan Lee', email: 'jordan@example.com' }] });
    expect(result).toMatchObject({ invited: 1, emailBlocked: ['jordan@example.com'] });
    expect(await sendEmail(mail('sam@team.test'), 'invite')).toBe(false);
    expect(delivered).toEqual([]);
    expect(await count(Collections.emailFailures)).toBe(0);
  });

  it('are still emailed on the emulators, where every sample person has one', async () => {
    expect(await sendEmail(mail('sam@example.com'), 'invite')).toBe(true);
    expect(delivered).toEqual(['sam@example.com']);
  });

  it('stay blocked when the list is broken, and everyone else is still emailed', async () => {
    setTestAddressesBlockedForTests(true);
    await db().doc('config/blockedEmails').set({ entries: 'broken' });
    expect(await sendEmail(mail('jordan@example.com'), 'invite')).toBe(false);
    expect(await sendEmail(mail('kim@rival.com'), 'invite')).toBe(true);
  });
});
