// Rules tests for users/{uid} (roadmap task 37) and profile photos in
// Storage. Run with: npm --prefix functions run emulators:test
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { defaultNotificationPrefs } from '../../src/accounts/service.js';
import {
  avatarColorValues,
  notificationPrefValues,
  specialSchemeValues,
  teamSchemeValues,
  themePreferenceValues,
} from '../../src/shared/constants.js';

let env: RulesTestEnvironment;
const now = () => firebase.firestore.FieldValue.serverTimestamp();

const profile = (name: string) => ({
  displayName: name,
  displayNameLower: name.toLowerCase(),
  email: `${name.toLowerCase()}@example.com`,
  emailLower: `${name.toLowerCase()}@example.com`,
  photoPath: null,
  status: 'active',
  signInMethods: ['password'],
  themeMode: 'system',
  // As the server makes a new account's (ensureUserProfile), every switch.
  notificationPrefs: defaultNotificationPrefs(),
  acceptedTermsAt: firebase.firestore.Timestamp.now(),
  adultConfirmedAt: firebase.firestore.Timestamp.now(),
});

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-battleplan',
    firestore: { rules: readFileSync(resolve(process.cwd(), '../firestore.rules'), 'utf8') },
    storage: { rules: readFileSync(resolve(process.cwd(), '../storage.rules'), 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.firestore().doc('users/alice').set(profile('Alice'));
    await ctx.firestore().doc('users/bob').set(profile('Bob'));
  });
});

afterAll(async () => {
  await env?.cleanup();
});

const as = (uid: string, claims: Record<string, unknown> = {}) =>
  env.authenticatedContext(uid, claims).firestore();

describe('users: reading', () => {
  it('lets people read only their own profile', async () => {
    await assertSucceeds(as('alice').doc('users/alice').get());
    await assertFails(as('alice').doc('users/bob').get());
    await assertFails(env.unauthenticatedContext().firestore().doc('users/alice').get());
  });

  it('lets super admins read any profile', async () => {
    await assertSucceeds(as('admin', { superAdmin: true }).doc('users/bob').get());
  });

  it('never allows listing profiles', async () => {
    await assertFails(as('alice').collection('users').limit(10).get());
  });
});

describe('users: writing', () => {
  it('allows editing your own name, theme, photo, and notification prefs', async () => {
    const db = as('alice');
    await assertSucceeds(db.doc('users/alice').update({
      displayName: 'Alice K',
      displayNameLower: 'alice k',
      updatedAt: now(),
    }));
    await assertSucceeds(db.doc('users/alice').update({ themeMode: 'dark' }));
    await assertSucceeds(db.doc('users/alice').update({ themeMode: 'candy' }));
    await assertSucceeds(db.doc('users/alice').update({ themeMode: 'arena' }));
    await assertSucceeds(db.doc('users/alice').update({ themeMode: 'olive' }));
    await assertSucceeds(db.doc('users/alice').update({ themeMode: 'system' }));
    await assertSucceeds(db.doc('users/alice').update({ themeMode: 'light' }));
    await assertSucceeds(db.doc('users/alice').update({ photoPath: 'users/alice/avatar/123.jpg' }));
    await assertSucceeds(db.doc('users/alice').update({ 'notificationPrefs.messages': false }));
    await assertSucceeds(db.doc('users/alice').update({ 'notificationPrefs.eventsChanged': false }));
  });

  it('takes a time zone (SET-7): an IANA ID, or null for Automatic', async () => {
    const db = as('alice');
    for (const zone of ['America/Chicago', 'America/Argentina/Buenos_Aires', 'America/Port-au-Prince', 'Etc/GMT+5', 'UTC']) {
      await assertSucceeds(db.doc('users/alice').update({ timeZone: zone, updatedAt: now() }));
    }
    await assertSucceeds(db.doc('users/alice').update({ timeZone: null, updatedAt: now() }));
    for (const bad of ['', '../x', 'America/Chicago; drop', 'x'.repeat(65), 42, ['UTC']]) {
      await assertFails(db.doc('users/alice').update({ timeZone: bad }));
    }
    await assertFails(as('bob').doc('users/alice').update({ timeZone: 'UTC' }));
  });

  it('takes a default color scheme (SET-2) and an icon color (SET-8), or null', async () => {
    const db = as('alice');
    // Every scheme but the special edition ones (#200), which nobody
    // picks: a super admin turns one on for a team.
    const pickable = teamSchemeValues.filter((v) => !(specialSchemeValues as readonly string[]).includes(v));
    expect(pickable).toHaveLength(teamSchemeValues.length - specialSchemeValues.length);
    for (const scheme of pickable) {
      await assertSucceeds(db.doc('users/alice').update({ colorScheme: scheme, updatedAt: now() }));
    }
    await assertSucceeds(db.doc('users/alice').update({ colorScheme: null, updatedAt: now() }));
    for (const bad of ['olive', '', 'Army', 3, ...specialSchemeValues]) {
      await assertFails(db.doc('users/alice').update({ colorScheme: bad }));
    }
    for (const color of avatarColorValues) {
      await assertSucceeds(db.doc('users/alice').update({ avatarColor: color, updatedAt: now() }));
    }
    await assertSucceeds(db.doc('users/alice').update({ avatarColor: null, updatedAt: now() }));
    for (const bad of ['red', '', 'Mint', 7]) {
      await assertFails(db.doc('users/alice').update({ avatarColor: bad }));
    }
    await assertFails(as('bob').doc('users/alice').update({ colorScheme: 'navy' }));
    await assertFails(as('bob').doc('users/alice').update({ avatarColor: 'mint' }));
    // Shipped builds still write the old theme.
    for (const theme of themePreferenceValues) {
      await assertSucceeds(db.doc('users/alice').update({ themeMode: theme, updatedAt: now() }));
    }
  });

  it('takes a phone number (#157): a digit, up to 30 characters, or null', async () => {
    const db = as('alice');
    for (const phone of ['225 555 0100', '(225) 555-0100', '+1 225 555 0100 ext 12', '911', 'x'.repeat(29) + '1']) {
      await assertSucceeds(db.doc('users/alice').update({ phone, updatedAt: now() }));
    }
    // Other changes still go through with a number on the profile.
    await assertSucceeds(db.doc('users/alice').update({ displayName: 'Ally', displayNameLower: 'ally', updatedAt: now() }));
    await assertSucceeds(db.doc('users/alice').update({ phone: null, updatedAt: now() }));
    for (const bad of ['', 'call me', 'x'.repeat(30) + '1', 2255550100, ['225 555 0100']]) {
      await assertFails(db.doc('users/alice').update({ phone: bad }));
    }
    await assertFails(as('bob').doc('users/alice').update({ phone: '225 555 0100' }));
  });

  it('rejects server-only fields', async () => {
    const db = as('alice');
    await assertFails(db.doc('users/alice').update({ status: 'disabled' }));
    await assertFails(db.doc('users/alice').update({ email: 'other@example.com' }));
    await assertFails(db.doc('users/alice').update({ signInMethods: ['google.com'] }));
    await assertFails(db.doc('users/alice').update({ adultConfirmedAt: now() }));
    await assertFails(db.doc('users/alice').update({ acceptedTermsAt: null }));
    // AUTH-6 and AUTH-9: set by Functions only.
    await assertFails(db.doc('users/alice').update({ chooseSignIn: false }));
    await assertFails(db.doc('users/alice').update({ sessionsRevokedAt: null }));
  });

  it('rejects invalid values', async () => {
    const db = as('alice');
    await assertFails(db.doc('users/alice').update({ displayName: '', displayNameLower: '' }));
    await assertFails(db.doc('users/alice').update({ displayName: 'x'.repeat(51), displayNameLower: 'x'.repeat(51) }));
    await assertFails(db.doc('users/alice').update({ displayName: 'Alice', displayNameLower: 'someone else' }));
    await assertFails(db.doc('users/alice').update({ themeMode: 'neon' }));
    await assertFails(db.doc('users/alice').update({ photoPath: 'users/bob/avatar/1.jpg' }));
    await assertFails(db.doc('users/alice').update({ updatedAt: firebase.firestore.Timestamp.fromMillis(0) }));
  });

  it('blocks editing someone else, creating, and deleting', async () => {
    await assertFails(as('alice').doc('users/bob').update({ themeMode: 'dark' }));
    await assertFails(as('carol').doc('users/carol').set(profile('Carol')));
    await assertFails(as('alice').doc('users/alice').delete());
  });
});

describe('users: the app they opened (#169)', () => {
  const PHONE = '0123456789abcdef0123';
  const BROWSER = 'fedcba9876543210fedc';
  const opened = (id: string, extra: object = {}) => ({
    id,
    platform: 'ios',
    version: '1.5.4',
    build: '661',
    at: now(),
    ...extra,
  });
  /** The write the app makes: the latest, and the same as this install's entry. */
  const record = (db: firebase.firestore.Firestore, id: string, extra: object = {}, others: object = {}) =>
    db.doc('users/alice').update({ app: opened(id, extra), [`apps.${id}`]: opened(id, extra), ...others });

  it('lets people record their own app, one entry for each phone or browser', async () => {
    const db = as('alice');
    await assertSucceeds(record(db, PHONE));
    await assertSucceeds(record(db, BROWSER, { platform: 'web', build: '662' }));
    // The same phone again, on a new build.
    await assertSucceeds(record(db, PHONE, { version: '1.5.5', build: '670' }));
    // A build with no number (a local one), and other versions.
    await assertSucceeds(record(db, PHONE, { platform: 'android', build: '' }));
    for (const version of ['2', '1.5', '10.20.30.40']) {
      await assertSucceeds(record(db, PHONE, { version }));
    }
    let snap: firebase.firestore.DocumentData | undefined;
    await env.withSecurityRulesDisabled(async (ctx) => {
      snap = (await ctx.firestore().doc('users/alice').get()).data();
    });
    expect(Object.keys(snap?.apps ?? {}).sort()).toEqual([BROWSER, PHONE].sort());
    expect(snap?.app).toMatchObject({ id: PHONE, platform: 'ios', version: '10.20.30.40', build: '661' });
    expect(snap?.apps[BROWSER]).toMatchObject({ platform: 'web', build: '662' });
  });

  it('keeps at most 10, deleting the oldest to add another', async () => {
    const ids = Array.from({ length: 10 }, (_, i) => `${'0'.repeat(19)}${i}`);
    for (const id of ids) await assertSucceeds(record(as('alice'), id));
    const eleventh = 'a'.repeat(20);
    await assertFails(record(as('alice'), eleventh));
    await assertSucceeds(
      record(as('alice'), eleventh, {}, { [`apps.${ids[0]}`]: firebase.firestore.FieldValue.delete() }),
    );
  });

  it('refuses anything else', async () => {
    const db = as('alice');
    await assertSucceeds(record(db, PHONE));
    // Someone else's profile.
    await assertFails(record(as('bob'), PHONE));
    // The latest without its entry, or the entry without the latest, or the two different.
    await assertFails(db.doc('users/alice').update({ app: opened(PHONE) }));
    await assertFails(db.doc('users/alice').update({ [`apps.${PHONE}`]: opened(PHONE) }));
    await assertFails(db.doc('users/alice').update({ app: opened(PHONE), [`apps.${PHONE}`]: opened(PHONE, { build: '1' }) }));
    await assertFails(db.doc('users/alice').update({ app: opened(PHONE), [`apps.${BROWSER}`]: opened(BROWSER) }));
    // Changing another phone's entry.
    await assertSucceeds(record(db, BROWSER, { platform: 'web' }));
    await assertFails(record(db, PHONE, {}, { [`apps.${BROWSER}`]: opened(BROWSER, { version: '9.9.9' }) }));
    // Bad values, a time that isn't now, missing or extra keys.
    for (const bad of [
      { platform: 'windows' },
      { version: '' },
      { version: '1.5.4-beta' },
      { version: '1.2.3.4.5' },
      { version: 154 },
      { build: '66a' },
      { build: '1234567890' },
      { build: 661 },
      { at: firebase.firestore.Timestamp.fromMillis(0) },
      { extra: true },
    ]) {
      await assertFails(record(db, PHONE, bad));
    }
    for (const id of ['short', 'ABCDEF0123456789ABCD', `${PHONE}0`, 'installId-from-devices']) {
      await assertFails(record(db, id));
    }
    const noBuild: Record<string, unknown> = opened(PHONE);
    delete noBuild.build;
    await assertFails(db.doc('users/alice').update({ app: noBuild, [`apps.${PHONE}`]: noBuild }));
    // With a profile change, which goes on its own.
    await assertFails(record(db, PHONE, {}, { displayName: 'Ally', displayNameLower: 'ally' }));
    await assertFails(record(db, PHONE, {}, { updatedAt: now() }));
  });
});

describe('profile photos in Storage', () => {
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0]);

  it('lets people upload only to their own avatar folder, images only', async () => {
    const storage = env.authenticatedContext('alice').storage();
    await assertSucceeds(storage.ref('users/alice/avatar/1.jpg').put(jpeg, { contentType: 'image/jpeg' }).then(() => undefined));
    await assertFails(storage.ref('users/bob/avatar/1.jpg').put(jpeg, { contentType: 'image/jpeg' }).then(() => undefined));
    await assertFails(storage.ref('users/alice/avatar/1.txt').put(jpeg, { contentType: 'text/plain' }).then(() => undefined));
    // The crop step (SET-1) uploads a PNG.
    const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47]);
    await assertSucceeds(storage.ref('users/alice/avatar/2.png').put(png, { contentType: 'image/png' }).then(() => undefined));
  });

  it('lets signed-in people see avatars, but not visitors', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.storage().ref('users/alice/avatar/2.jpg').put(jpeg, { contentType: 'image/jpeg' }).then(() => undefined),
    );
    await assertSucceeds(env.authenticatedContext('bob').storage().ref('users/alice/avatar/2.jpg').getDownloadURL());
    await assertFails(env.unauthenticatedContext().storage().ref('users/alice/avatar/2.jpg').getDownloadURL());
  });
});

// The rules' lists themselves (validPrefs, themeMode, colorScheme, avatarColor,
// hereFor and the rest) are compared with constants.json in
// test/unit/rules_lists.test.ts (#46); this tries them on the emulator.
describe('users: the rules keep up with constants.json', () => {
  it('lets a new account change its name, photo, theme, and every notification switch', async () => {
    await assertSucceeds(
      as('alice').doc('users/alice').update({ displayName: 'Ally', displayNameLower: 'ally', updatedAt: now() }),
    );
    await assertSucceeds(as('alice').doc('users/alice').update({ themeMode: 'dark', updatedAt: now() }));
    for (const key of notificationPrefValues) {
      await assertSucceeds(as('alice').doc('users/alice').update({ [`notificationPrefs.${key}`]: false, updatedAt: now() }));
    }
  });
});
