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
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';
import { defaultNotificationPrefs } from '../../src/accounts/service.js';
import {
  avatarColorValues,
  notificationPrefValues,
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
    for (const scheme of teamSchemeValues) {
      await assertSucceeds(db.doc('users/alice').update({ colorScheme: scheme, updatedAt: now() }));
    }
    await assertSucceeds(db.doc('users/alice').update({ colorScheme: null, updatedAt: now() }));
    for (const bad of ['olive', '', 'Army', 3]) {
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
