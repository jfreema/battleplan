// Email problems (ADMIN-14, #39), against the Firestore and Auth emulators
// with the email provider and FCM faked: an email the provider refuses, one
// that can't reach it, one the day's budget has no room for, and a setup
// link Firebase won't make are each kept in emailFailures and told to
// every super admin in the app; the emulators' logged emails aren't; the
// first 5 in an hour each notify, the 6th says more are failing, and the
// rest of the hour send nothing; none of it fails what the email was about
// or sends an email of its own. Run with:
//   npm --prefix functions run emulators:test
import type { Timestamp } from 'firebase-admin/firestore';
import type { TokenMessage } from 'firebase-admin/messaging';
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { sendAccountSetupEmail, sendPasswordReset, sendSetupEmail } from '../../src/accounts/service.js';
import { emailBudgetDocId } from '../../src/email/budget.js';
import {
  FAILURE_ALERT_WINDOW_MS,
  countEmailFailure,
  recordEmailFailure,
} from '../../src/email/failures.js';
import { sendEmail, type Email } from '../../src/email/service.js';
import { emailSuperAdmins } from '../../src/email/super_admins.js';
import { dashboard } from '../../src/admin/service.js';
import { addMembersByEmail } from '../../src/teams/service.js';
import { auth, db } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';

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

const G = 'thunder';
const realFetch = globalThis.fetch;
const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
const HOUR = FAILURE_ALERT_WINDOW_MS;
const DAY = 86_400_000;

/** How the provider answers: a status and a body, or 'down' when it can't be reached. */
let provider: { status: number; body: string } | 'down' = { status: 200, body: '{"id":"x"}' };
/** What reached the provider, by address. */
const delivered: string[] = [];

const mail = (to: string): Email => ({ to, subject: 'Hi', text: 'Hi', html: '<p>Hi</p>' });
const quota = { status: 429, body: '{"name":"daily_quota_exceeded","message":"You have reached your daily email sending quota."}' };
const badAddress = { status: 422, body: '{"name":"validation_error","message":"Invalid `to` field."}' };

/** What these tests read of a kept failure; whatever else it has is matched as it is. */
type Kept = { id: string; kind: string; to: string; uid: string | null; message: string; expiresAt: Timestamp };

/** Every failure kept, oldest first, each with its ID. */
const failures = async (): Promise<Kept[]> =>
  (await db().collection(Collections.emailFailures).orderBy('createdAt').get()).docs.map((d) => ({ id: d.id, ...d.data() }) as Kept);
const items = async (uid?: string) => {
  const all = (await db().collection(Collections.notifications).get()).docs.map((d) => d.data());
  return uid ? all.filter((n) => n.uid === uid) : all;
};
const bodies = async (uid: string) => (await items(uid)).map((n) => n.body as string).sort();

/** An account; [superAdmin] sets the claim and the profile flag. */
async function account(uid: string, name: string, opts: { superAdmin?: boolean; disabled?: boolean } = {}) {
  await auth().createUser({ uid, email: `${uid}@example.com`, emailVerified: true, disabled: opts.disabled === true });
  if (opts.superAdmin) await auth().setCustomUserClaims(uid, { superAdmin: true });
  await db()
    .collection(Collections.users)
    .doc(uid)
    .set({ displayName: name, email: `${uid}@example.com`, status: 'active', superAdmin: opts.superAdmin === true });
  await db().collection(Collections.devices).doc(`dev-${uid}`).set({ uid, token: `tok-${uid}`, platform: 'ios' });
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
    if (provider === 'down') throw new TypeError('fetch failed');
    if (provider.status === 200) delivered.push((JSON.parse(String(init?.body)) as { to: string }).to);
    return new Response(provider.body, { status: provider.status });
  });
});

afterAll(() => {
  delete process.env.RESEND_API_KEY;
  vi.unstubAllGlobals();
});

beforeEach(async () => {
  const clear = async (url: string) => expect((await realFetch(url, { method: 'DELETE' })).ok).toBe(true);
  await clear(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`);
  await clear(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${project()}/accounts`);
  delete process.env.FUNCTIONS_EMULATOR;
  provider = { status: 200, body: '{"id":"x"}' };
  delivered.length = 0;
  fcm.sent.length = 0;
  // Two super admins hear about it; sam runs a team and pat is on it.
  await account('root', 'Root', { superAdmin: true });
  await account('rae', 'Rae', { superAdmin: true });
  await account('sam', 'Sam Rivera');
  await account('pat', 'Pat Lee');
  await db().collection(Collections.groups).doc(G).set({ name: 'Thunder', kind: 'team', ownerId: 'sam', memberCount: 1 });
  await db().collection(Collections.groupMembers).doc(groupMemberId(G, 'sam')).set({ groupId: G, uid: 'sam', role: 'owner', displayName: 'Sam Rivera' });
});

describe('a failed email is kept and told (ADMIN-14)', () => {
  it('the provider refusing it: one record, and a notification for every super admin', async () => {
    provider = quota;
    const before = Date.now();
    const sent = await sendEmail(mail('pat@example.com'), 'setup', {
      uid: 'pat',
      name: 'Pat Lee',
      groupId: G,
      teamName: 'Thunder',
      byUid: 'sam',
      byName: 'Sam Rivera',
    });
    expect(sent).toBe(false);
    const [failure, ...more] = await failures();
    expect(more).toEqual([]);
    expect(failure).toMatchObject({
      kind: 'setup',
      to: 'pat@example.com',
      uid: 'pat',
      name: 'Pat Lee',
      groupId: G,
      teamName: 'Thunder',
      byUid: 'sam',
      byName: 'Sam Rivera',
      source: 'provider',
      code: '429',
      message: quota.body,
      plain: "The day's email limit was reached.",
    });
    // Kept 90 days.
    const expires = failure.expiresAt.toMillis();
    expect(expires).toBeGreaterThanOrEqual(before + Limits.emailFailureTtlDays * DAY);
    expect(expires).toBeLessThan(Date.now() + Limits.emailFailureTtlDays * DAY + 1000);

    const line = "Setup email to Pat Lee (pat@example.com) for Thunder, from Sam Rivera, failed: the day's email limit was reached.";
    for (const uid of ['root', 'rae']) {
      const [item, ...rest] = await items(uid);
      expect(rest).toEqual([]);
      expect(item).toMatchObject({
        uid,
        groupId: null,
        type: 'emailFailed',
        title: 'BattlePlan admin',
        body: line,
        route: `/admin/email-problems?id=${failure.id}`,
        actorId: null,
        targetType: 'emailFailure',
        targetId: failure.id,
        read: false,
      });
    }
    // Nobody else hears, not the person it was to nor who sent it.
    expect(await items('pat')).toEqual([]);
    expect(await items('sam')).toEqual([]);
    // And a push, titled as the center's item is, with no team.
    expect(fcm.sent.map((m) => m.token).sort()).toEqual(['tok-rae', 'tok-root']);
    expect(fcm.sent[0].notification).toEqual({ title: 'BattlePlan admin', body: expect.stringContaining('Setup email to Pat Lee') });
    expect(fcm.sent[0].data).toMatchObject({ groupId: '', kind: 'emailFailed', route: `/admin/email-problems?id=${failure.id}` });
  });

  it("the provider out of reach: no longer thrown to the caller, recorded as the network's", async () => {
    provider = 'down';
    expect(await sendEmail(mail('pat@example.com'), 'passwordReset', { uid: 'pat' })).toBe(false);
    const [failure] = await failures();
    expect(failure).toMatchObject({
      kind: 'passwordReset',
      to: 'pat@example.com',
      // Read from the profile, since the sender gave only the id.
      name: 'Pat Lee',
      groupId: null,
      teamName: null,
      byUid: null,
      byName: null,
      source: 'network',
      code: '',
      message: 'TypeError: fetch failed',
      plain: "Couldn't reach the email provider.",
    });
    expect(await bodies('root')).toEqual([
      "Password reset email to Pat Lee (pat@example.com) failed: couldn't reach the email provider.",
    ]);
  });

  it("the day's own budget with no room: recorded, with nothing sent to the provider", async () => {
    // Today's count at the budget: dev's 10.
    await db().collection(Collections.rateLimits).doc(emailBudgetDocId()).set({ count: 10 });
    expect(await sendEmail(mail('pat@example.com'), 'invite', { groupId: G, byUid: 'sam' })).toBe(false);
    expect(delivered).toEqual([]);
    const [failure] = await failures();
    expect(failure).toMatchObject({
      kind: 'invite',
      source: 'budget',
      code: '',
      plain: "The day's email limit was reached.",
      // The names its sender left out, read from the ids.
      teamName: 'Thunder',
      byName: 'Sam Rivera',
      uid: null,
      name: null,
    });
    expect(await bodies('rae')).toEqual([
      "Invite to pat@example.com for Thunder, from Sam Rivera, failed: the day's email limit was reached.",
    ]);
  });

  it("a setup link Firebase won't make: recorded with Firebase's code, and no email sent", async () => {
    const refused = Object.assign(new Error('OPERATION_NOT_ALLOWED'), { code: 'auth/operation-not-allowed' });
    const link = vi.spyOn(auth(), 'generateSignInWithEmailLink').mockRejectedValue(refused);
    try {
      expect(await sendSetupEmail('pat@example.com', 'Thunder', 'Sam Rivera', { uid: 'pat', groupId: G, byUid: 'sam' })).toBe(false);
      expect(await sendAccountSetupEmail('kim@example.com', 'Root', { byUid: 'root' })).toBe(false);
    } finally {
      link.mockRestore();
    }
    expect(delivered).toEqual([]);
    const [first, second] = await failures();
    expect(first).toMatchObject({
      kind: 'setup',
      to: 'pat@example.com',
      name: 'Pat Lee',
      teamName: 'Thunder',
      byName: 'Sam Rivera',
      source: 'setupLink',
      code: 'auth/operation-not-allowed',
      message: 'OPERATION_NOT_ALLOWED',
      plain: "Firebase won't make sign-in links. Email link sign-in is off in Firebase Authentication.",
    });
    expect(second).toMatchObject({ kind: 'accountSetup', to: 'kim@example.com', source: 'setupLink', byName: 'Root' });
    expect(await bodies('root')).toEqual([
      "Account setup email to kim@example.com, from Root, failed: Firebase won't make sign-in links.",
      "Setup email to Pat Lee (pat@example.com) for Thunder, from Sam Rivera, failed: Firebase won't make sign-in links.",
    ]);
  });

  it('cuts a long error to 300 characters and keeps the address in lower case', async () => {
    provider = { status: 500, body: 'x'.repeat(900) };
    await sendEmail(mail('Pat@Example.com'), 'securityNotice');
    const [failure] = await failures();
    expect(failure.message).toHaveLength(Limits.emailFailureMessageMax);
    expect(failure).toMatchObject({ to: 'pat@example.com', code: '500', plain: "The email couldn't be sent." });
  });

  it("what it's about: Add people by email, and a password reset from the Super Admin Panel", async () => {
    provider = badAddress;
    const result = await addMembersByEmail(G, { uid: 'sam', name: 'Sam Rivera' }, [{ name: 'Nia Cole', email: 'nia@example.com' }], {
      superAdmin: false,
    });
    // Still added, and the admin is still told whose email failed (TEAM-7).
    expect([result.invited, result.emailFailed]).toEqual([1, ['nia@example.com']]);
    await sendPasswordReset('pat', { uid: 'root', name: 'Root' });
    const [setup, reset] = await failures();
    expect(setup).toMatchObject({
      kind: 'setup',
      to: 'nia@example.com',
      name: 'Nia Cole',
      groupId: G,
      teamName: 'Thunder',
      byUid: 'sam',
      byName: 'Sam Rivera',
      plain: 'The provider rejected this address.',
    });
    expect(setup.uid).toBeTruthy();
    expect(reset).toMatchObject({ kind: 'passwordReset', to: 'pat@example.com', uid: 'pat', name: 'Pat Lee', byUid: 'root', byName: 'Root' });
  });
});

describe("what isn't a failure", () => {
  it("an email that's sent writes nothing", async () => {
    expect(await sendEmail(mail('pat@example.com'), 'setup')).toBe(true);
    expect(delivered).toEqual(['pat@example.com']);
    expect(await failures()).toEqual([]);
    expect(await items()).toEqual([]);
  });

  it("the emulators' logged emails write nothing", async () => {
    process.env.FUNCTIONS_EMULATOR = 'true';
    expect(await sendEmail(mail('pat@example.com'), 'setup')).toBe(false);
    delete process.env.FUNCTIONS_EMULATOR;
    // And with no key at all.
    delete process.env.RESEND_API_KEY;
    expect(await sendEmail(mail('pat@example.com'), 'invite')).toBe(false);
    process.env.RESEND_API_KEY = 're_test';
    expect(await failures()).toEqual([]);
    expect(await items()).toEqual([]);
  });
});

describe('who is told', () => {
  it('only super admins who hold the claim now and are not disabled', async () => {
    // A flag with no claim, and a disabled super admin.
    await account('stale', 'Stale');
    await db().collection(Collections.users).doc('stale').update({ superAdmin: true });
    await account('off', 'Off', { superAdmin: true, disabled: true });
    await db().collection(Collections.users).doc('off').update({ status: 'disabled' });
    provider = quota;
    await sendEmail(mail('pat@example.com'), 'setup');
    expect((await items()).map((n) => n.uid).sort()).toEqual(['rae', 'root']);
  });

  it('a super admin who caused it, too', async () => {
    provider = quota;
    await sendPasswordReset('pat', { uid: 'root', name: 'Root' });
    expect(await bodies('root')).toEqual([
      "Password reset email to Pat Lee (pat@example.com), from Root, failed: the day's email limit was reached.",
    ]);
  });

  it('never by email: an alert to super admins that fails is a problem in the app, not another email', async () => {
    provider = quota;
    await emailSuperAdmins('newAccount', (to) => mail(to));
    expect(delivered).toEqual([]);
    const all = await failures();
    expect(all.map((f) => [f.kind, f.to]).sort()).toEqual([
      ['superAdminAlert', 'rae@example.com'],
      ['superAdminAlert', 'root@example.com'],
    ]);
    // Told in the app, twice each (one for each alert), and nothing else was tried.
    expect(await bodies('root')).toEqual([
      "Admin alert to rae@example.com failed: the day's email limit was reached.",
      "Admin alert to root@example.com failed: the day's email limit was reached.",
    ]);
  });

  it('with no super admins, the failure is still kept', async () => {
    await auth().setCustomUserClaims('root', {});
    await auth().setCustomUserClaims('rae', {});
    provider = quota;
    expect(await sendEmail(mail('pat@example.com'), 'setup')).toBe(false);
    expect(await failures()).toHaveLength(1);
    expect(await items()).toEqual([]);
  });
});

describe('no flood: 5 an hour, then one that says more are failing', () => {
  const T0 = Date.UTC(2026, 11, 19, 15, 0, 0);
  const fail = (n: number, at: number) =>
    recordEmailFailure('setup', `p${n}@example.com`, { teamName: 'Thunder' }, { source: 'provider', code: '429', message: 'daily quota' }, at);

  it('the first 5 each notify, the 6th stands for the rest, and the 7th sends nothing', async () => {
    for (let n = 1; n <= 5; n++) await fail(n, T0 + n * 60_000);
    expect(await bodies('root')).toEqual(
      [1, 2, 3, 4, 5].map((n) => `Setup email to p${n}@example.com for Thunder failed: the day's email limit was reached.`),
    );
    await fail(6, T0 + 6 * 60_000);
    const more = "More emails are failing: 6 in the last hour. Latest: the day's email limit was reached.";
    expect(await bodies('root')).toContain(more);
    expect(await bodies('root')).toHaveLength(6);
    // The one that stands for the rest opens the page, not a row.
    const item = (await items('root')).find((n) => n.body === more);
    expect(item).toMatchObject({ route: '/admin/email-problems', title: 'BattlePlan admin', groupId: null });
    await fail(7, T0 + 7 * 60_000);
    await fail(8, T0 + 59 * 60_000);
    expect(await bodies('root')).toHaveLength(6);
    expect(await bodies('rae')).toHaveLength(6);
    // Every one is still listed.
    expect(await failures()).toHaveLength(8);
  });

  it('the next hour starts over', async () => {
    for (let n = 1; n <= 7; n++) await fail(n, T0 + n * 60_000);
    expect(await bodies('root')).toHaveLength(6);
    // An hour after the first of them.
    await fail(8, T0 + 60_000 + HOUR);
    expect(await bodies('root')).toHaveLength(7);
    expect(await bodies('root')).toContain("Setup email to p8@example.com for Thunder failed: the day's email limit was reached.");
    const counter = await db().collection(Collections.ops).doc('emailFailureAlerts').get();
    expect(counter.data()).toEqual({ windowStart: T0 + 60_000 + HOUR, count: 1 });
  });

  it('counts in one place, in order', async () => {
    const kinds = [];
    for (let n = 1; n <= 8; n++) kinds.push((await countEmailFailure(T0 + n)).kind);
    expect(kinds).toEqual(['own', 'own', 'own', 'own', 'own', 'more', 'none', 'none']);
    expect((await countEmailFailure(T0 + HOUR + 1)).kind).toBe('own');
  });
});

describe('recording never fails what the email was about', () => {
  it('a record that cannot be written is logged, and the send still answers false', async () => {
    provider = quota;
    const real = db().collection.bind(db());
    const collection = vi.spyOn(db(), 'collection').mockImplementation((path: string) => {
      if (path === Collections.emailFailures) throw new Error('firestore down');
      return real(path);
    });
    try {
      expect(await sendEmail(mail('pat@example.com'), 'setup')).toBe(false);
    } finally {
      collection.mockRestore();
    }
    expect(await failures()).toEqual([]);
    expect(await items()).toEqual([]);
  });

  it('a notification that cannot be sent leaves the record, and the send still answers false', async () => {
    provider = quota;
    const real = db().collection.bind(db());
    const collection = vi.spyOn(db(), 'collection').mockImplementation((path: string) => {
      if (path === Collections.ops) throw new Error('firestore down');
      return real(path);
    });
    try {
      expect(await sendEmail(mail('pat@example.com'), 'setup')).toBe(false);
    } finally {
      collection.mockRestore();
    }
    expect(await failures()).toHaveLength(1);
    expect(await items()).toEqual([]);
  });
});

describe('the Dashboard (ADMIN-1)', () => {
  it("counts the last 7 days' email problems", async () => {
    const now = Date.now();
    provider = quota;
    await sendEmail(mail('pat@example.com'), 'setup');
    await sendEmail(mail('kim@example.com'), 'invite');
    // One from 8 days ago doesn't count.
    const { Timestamp } = await import('firebase-admin/firestore');
    await db().collection(Collections.emailFailures).add({ kind: 'setup', to: 'old@example.com', createdAt: Timestamp.fromMillis(now - 8 * DAY) });
    const noGoogle = (async () => new Response('{}', { status: 500 })) as typeof fetch;
    expect((await dashboard(now + 1000, noGoogle)).emailProblems).toBe(2);
  });
});
