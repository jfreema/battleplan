// The minimum app versions' rules for the Remote Config template (ADMIN-13,
// #193): reading each platform's, writing them back, and the versions a
// minimum may be set to.
import { readFileSync } from 'node:fs';
import type { RemoteConfigTemplate } from 'firebase-admin/remote-config';
import { describe, expect, it } from 'vitest';
import { SetMinVersionsInput } from '../../src/admin/inputs.js';
import {
  compareVersions,
  knownVersions,
  MIN_VERSION_KEY,
  minVersionsOf,
  PHONE_APP_IDS,
  type PhoneAppIds,
  VERSION_PATTERN,
  withMinVersions,
} from '../../src/admin/min_versions.js';

const APPS: PhoneAppIds = { ios: '1:1:ios:aaa', android: '1:1:android:bbb' };

/** A template as the Admin SDK hands it over: the ETag behind a getter. */
function template(data: Partial<RemoteConfigTemplate> = {}): RemoteConfigTemplate {
  const made = { conditions: [], parameters: {}, parameterGroups: {}, ...data } as RemoteConfigTemplate;
  Object.defineProperty(made, 'etag', { get: () => 'etag-1', enumerable: false });
  return made;
}

/** Prod's template before the panel ever saved: one value for everyone. */
const single = () =>
  template({
    parameters: {
      [MIN_VERSION_KEY]: { defaultValue: { value: '1.5.9' }, description: 'Oldest app version allowed.', valueType: 'STRING' },
    },
    version: { versionNumber: '1', updateOrigin: 'CONSOLE' },
  });

describe('reading the minimums', () => {
  it('is no minimum anywhere for a template with nothing in it', () => {
    expect(minVersionsOf(template(), APPS)).toEqual({ ios: '0.0.0', android: '0.0.0', web: '0.0.0' });
    // Dev's, as Remote Config gives it before anything is published.
    expect(minVersionsOf({ etag: 'e' } as RemoteConfigTemplate, APPS)).toEqual({ ios: '0.0.0', android: '0.0.0', web: '0.0.0' });
  });

  it('is the one value for every platform until the phones have their own', () => {
    expect(minVersionsOf(single(), APPS)).toEqual({ ios: '1.5.9', android: '1.5.9', web: '1.5.9' });
  });

  it("is each phone's value under its app's condition, and the default for the web", () => {
    const t = withMinVersions(single(), APPS, { ios: '1.5.11', android: '1.5.10', web: '1.5.9' });
    expect(minVersionsOf(t, APPS)).toEqual({ ios: '1.5.11', android: '1.5.10', web: '1.5.9' });
  });

  it('knows a condition made by hand in the console, whatever its name or spacing', () => {
    const t = template({
      conditions: [{ name: 'Apple folks', expression: 'app.id=="1:1:ios:aaa"' }],
      parameters: {
        [MIN_VERSION_KEY]: { defaultValue: { value: '1.5.9' }, conditionalValues: { 'Apple folks': { value: '1.5.12' } } },
      },
    });
    expect(minVersionsOf(t, APPS)).toEqual({ ios: '1.5.12', android: '1.5.9', web: '1.5.9' });
  });

  it("falls back to the default for a value that isn't a version or is left to the app", () => {
    const t = template({
      conditions: [
        { name: 'iPhone and iPad', expression: "app.id == '1:1:ios:aaa'" },
        { name: 'Android', expression: "app.id == '1:1:android:bbb'" },
      ],
      parameters: {
        [MIN_VERSION_KEY]: {
          defaultValue: { value: '1.5.9' },
          conditionalValues: { 'iPhone and iPad': { value: 'soon' }, Android: { useInAppDefault: true } },
        },
      },
    });
    expect(minVersionsOf(t, APPS)).toEqual({ ios: '1.5.9', android: '1.5.9', web: '1.5.9' });
    // And no default at all is no minimum.
    const none = template({ parameters: { [MIN_VERSION_KEY]: { defaultValue: { useInAppDefault: true } } } });
    expect(minVersionsOf(none, APPS)).toEqual({ ios: '0.0.0', android: '0.0.0', web: '0.0.0' });
  });

  it('finds the parameter in a group someone moved it to', () => {
    const t = template({
      parameterGroups: { Versions: { parameters: { [MIN_VERSION_KEY]: { defaultValue: { value: '1.4.0' } } } } },
    });
    expect(minVersionsOf(t, APPS)).toEqual({ ios: '1.4.0', android: '1.4.0', web: '1.4.0' });
    const next = withMinVersions(t, APPS, { ios: '1.5.0', android: '1.4.0', web: '1.4.0' });
    expect(next.parameters[MIN_VERSION_KEY]).toBeUndefined();
    expect(next.parameterGroups.Versions.parameters[MIN_VERSION_KEY].conditionalValues).toEqual({
      'iPhone and iPad': { value: '1.5.0' },
      Android: { value: '1.4.0' },
    });
  });
});

describe('writing the minimums', () => {
  it('adds a condition for each phone app and keeps the web as the default', () => {
    const next = withMinVersions(single(), APPS, { ios: '1.5.11', android: '1.5.10', web: '1.5.9' });
    expect(next.conditions).toEqual([
      { name: 'iPhone and iPad', expression: "app.id == '1:1:ios:aaa'", tagColor: 'BLUE' },
      { name: 'Android', expression: "app.id == '1:1:android:bbb'", tagColor: 'GREEN' },
    ]);
    expect(next.parameters[MIN_VERSION_KEY]).toEqual({
      defaultValue: { value: '1.5.9' },
      conditionalValues: { 'iPhone and iPad': { value: '1.5.11' }, Android: { value: '1.5.10' } },
      description: 'Oldest app version allowed.',
      valueType: 'STRING',
    });
  });

  it("keeps the template's ETag, and sends only a note as the version", () => {
    const next = withMinVersions(single(), APPS, { ios: '1.5.9', android: '1.5.9', web: '1.5.9' });
    expect(next.etag).toBe('etag-1');
    expect(Object.keys(next)).toContain('etag');
    expect(next.version).toEqual({ description: 'Minimum app versions, set in the Super Admin Panel' });
  });

  it('leaves every other parameter, condition and group as it was', () => {
    const other = { defaultValue: { value: 'on' }, conditionalValues: { Beta: { value: 'off' } } };
    const t = template({
      conditions: [{ name: 'Beta', expression: 'percent <= 10', tagColor: 'PINK' }],
      parameters: { [MIN_VERSION_KEY]: { defaultValue: { value: '1.5.9' } }, new_thing: other },
      parameterGroups: { Others: { description: 'More', parameters: { another: { defaultValue: { value: '1' } } } } },
    });
    const next = withMinVersions(t, APPS, { ios: '1.5.10', android: '1.5.10', web: '1.5.9' });
    expect(next.conditions[0]).toEqual({ name: 'Beta', expression: 'percent <= 10', tagColor: 'PINK' });
    expect(next.conditions.map((c) => c.name)).toEqual(['Beta', 'iPhone and iPad', 'Android']);
    expect(next.parameters.new_thing).toEqual(other);
    expect(next.parameterGroups).toEqual(t.parameterGroups);
    // And what it was given isn't touched.
    expect(t.conditions).toHaveLength(1);
    expect(t.parameters[MIN_VERSION_KEY].conditionalValues).toBeUndefined();
  });

  it('uses the conditions it made before, and adds none the second time', () => {
    const once = withMinVersions(single(), APPS, { ios: '1.5.10', android: '1.5.10', web: '1.5.9' });
    const twice = withMinVersions(once, APPS, { ios: '1.5.11', android: '1.5.10', web: '1.5.10' });
    expect(twice.conditions).toEqual(once.conditions);
    expect(minVersionsOf(twice, APPS)).toEqual({ ios: '1.5.11', android: '1.5.10', web: '1.5.10' });
  });

  it("gives its condition another name when the console has used that one for something else", () => {
    const t = template({ conditions: [{ name: 'Android', expression: "device.country in ['us']" }] });
    const next = withMinVersions(t, APPS, { ios: '0.0.0', android: '1.5.0', web: '0.0.0' });
    expect(next.conditions.map((c) => c.name)).toEqual(['Android', 'iPhone and iPad', 'Android 2']);
    expect(next.parameters[MIN_VERSION_KEY].conditionalValues).toEqual({
      'iPhone and iPad': { value: '0.0.0' },
      'Android 2': { value: '1.5.0' },
    });
    expect(minVersionsOf(next, APPS)).toEqual({ ios: '0.0.0', android: '1.5.0', web: '0.0.0' });
  });

  it("drops a conditional value that isn't a phone app's: the panel owns the parameter", () => {
    const t = template({
      conditions: [{ name: 'Beta', expression: 'percent <= 10' }],
      parameters: { [MIN_VERSION_KEY]: { defaultValue: { value: '1.5.9' }, conditionalValues: { Beta: { value: '9.9.9' } } } },
    });
    const next = withMinVersions(t, APPS, { ios: '1.5.9', android: '1.5.9', web: '1.5.9' });
    expect(Object.keys(next.parameters[MIN_VERSION_KEY].conditionalValues ?? {})).toEqual(['iPhone and iPad', 'Android']);
  });
});

describe('the versions a minimum may be set to', () => {
  const current = { ios: '1.5.9', android: '1.5.9', web: '1.4.0' };
  const inUse = [
    { platform: 'android' as const, version: '1.5.12', people: 2 },
    { platform: 'android' as const, version: '1.5.10', people: 5 },
    { platform: 'ios' as const, version: '1.5.11', people: 7 },
    { platform: 'ios' as const, version: '1.5.11', people: 1 },
    { platform: 'ios' as const, version: '1.5.8', people: 3 },
    { platform: 'web' as const, version: '1.5.11', people: 9 },
    { platform: 'web' as const, version: 'not a version', people: 1 },
  ];

  it("are none, the platform's own minimum and its versions in use, newest first", () => {
    expect(knownVersions('ios', current, inUse)).toEqual(['1.5.11', '1.5.9', '1.5.8', '0.0.0']);
    expect(knownVersions('android', current, inUse)).toEqual(['1.5.12', '1.5.10', '1.5.9', '0.0.0']);
    expect(knownVersions('web', current, inUse)).toEqual(['1.5.11', '1.4.0', '0.0.0']);
  });

  it("don't include another platform's versions", () => {
    expect(knownVersions('ios', current, inUse)).not.toContain('1.5.12');
    expect(knownVersions('web', current, inUse)).not.toContain('1.5.9');
  });

  it('are only none when nothing is set and nobody has opened the app', () => {
    expect(knownVersions('ios', { ios: '0.0.0', android: '0.0.0', web: '0.0.0' }, [])).toEqual(['0.0.0']);
  });
});

describe('versions', () => {
  it('compare as the app does: by number, a missing part as 0', () => {
    expect(compareVersions('1.5.10', '1.5.9')).toBe(1);
    expect(compareVersions('1.5.9', '1.5.10')).toBe(-1);
    expect(compareVersions('1.5', '1.5.0')).toBe(0);
    expect(compareVersions('2', '1.99.99')).toBe(1);
    expect(compareVersions('1.5.9+700', '1.5.9')).toBe(0);
  });

  it('are one to four numbers with dots', () => {
    for (const ok of ['0.0.0', '1.5.12', '2', '1.5.12.1']) expect(VERSION_PATTERN.test(ok), ok).toBe(true);
    for (const bad of ['', '1.5.', 'v1.5', '1.5.12+711', '1..5', '1.5.12.1.2', '12345.1']) expect(VERSION_PATTERN.test(bad), bad).toBe(false);
  });

  it("are what the panel's input takes, all three platforms at once", () => {
    expect(SetMinVersionsInput.safeParse({ ios: '1.5.9', android: '1.5.10', web: '0.0.0' }).success).toBe(true);
    expect(SetMinVersionsInput.safeParse({ ios: '1.5.9', android: '1.5.10' }).success).toBe(false);
    expect(SetMinVersionsInput.safeParse({ ios: 'newest', android: '1.5.10', web: '0.0.0' }).success).toBe(false);
    // A platform there isn't is left out, as every input leaves out what it doesn't know.
    expect(SetMinVersionsInput.parse({ ios: '1.5.9', android: '1.5.10', web: '0.0.0', mac: '1.0.0' })).toEqual({
      ios: '1.5.9',
      android: '1.5.10',
      web: '0.0.0',
    });
  });
});

describe("each project's phone apps", () => {
  // The files the apps are built with. Named whole, so the check that CI
  // runs these tests when one changes finds them (ci_changes.test.ts).
  const OPTIONS = {
    'battleplan-prod': '../lib/app/firebase_options_prod.dart',
    'battleplan-dev-ecce4': '../lib/app/firebase_options_dev.dart',
  };

  it("are the ones the app's own Firebase options name", () => {
    expect(Object.keys(PHONE_APP_IDS).sort()).toEqual(Object.keys(OPTIONS).sort());
    for (const [project, path] of Object.entries(OPTIONS)) {
      const options = readFileSync(path, 'utf8');
      expect(options).toContain(`projectId: '${project}'`);
      for (const platform of ['ios', 'android'] as const) {
        expect(PHONE_APP_IDS[project][platform]).toMatch(new RegExp(`^1:\\d+:${platform}:[0-9a-f]+$`));
        expect(options).toContain(`appId: '${PHONE_APP_IDS[project][platform]}'`);
      }
    }
  });
});
