// The Super Admin Panel's minimum app versions (ADMIN-13, #193): reading
// them from Firebase Remote Config and publishing a change. The rules for
// the template itself are in min_versions.ts.
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import type { RemoteConfigTemplate } from 'firebase-admin/remote-config';
import { remoteConfig } from '../shared/admin.js';
import { projectId } from '../shared/project.js';
import {
  compareVersions,
  knownVersions,
  type MinVersionPlatform,
  type MinVersions,
  minVersionPlatforms,
  minVersionsOf,
  PHONE_APP_IDS,
  type PhoneAppIds,
  withMinVersions,
} from './min_versions.js';
import { VERSIONS_DAYS, type VersionInUse, versionsInUse } from './service.js';

/** A version a platform's minimum may be set to, and how many people opened it lately. */
export interface MinVersionChoice {
  version: string;
  people: number;
}

/**
 * What the panel shows. `status` is `ok`; or `not-set-up` when the
 * functions' account may not use Remote Config yet (the role
 * tools/setup_functions_service_account.sh grants); or `unavailable` in a
 * project with no apps in Remote Config, which is the emulators.
 */
export interface MinVersionsView {
  status: 'ok' | 'not-set-up' | 'unavailable';
  /** Each platform's minimum, `0.0.0` for none. */
  versions: MinVersions | null;
  /** What each may be set to, newest first. */
  choices: Record<MinVersionPlatform, MinVersionChoice[]> | null;
  /** How many days "lately" is. */
  days: number;
}

let appsForTests: PhoneAppIds | null = null;

/** Gives the emulators' project phone apps, so a test can reach the code past that check; null takes them away. */
export function setPhoneAppsForTests(apps: PhoneAppIds | null): void {
  appsForTests = apps;
}

/** This project's phone apps, or null where there are none to tell apart. */
const appsHere = (): PhoneAppIds | null => appsForTests ?? PHONE_APP_IDS[projectId()] ?? null;

const codeOf = (e: unknown) => (typeof e === 'object' && e !== null && 'code' in e ? String((e as { code: unknown }).code) : '');

/** Whether Remote Config refused because the functions' account lacks the role. */
const notAllowed = (e: unknown) => codeOf(e) === 'remote-config/permission-denied';

/**
 * Whether a publish failed because the template changed after it was
 * read: Remote Config's docs give 409 for it and 400 with a version
 * mismatch, which the Admin SDK passes on under more than one code.
 */
function changedMeanwhile(e: unknown): boolean {
  const code = codeOf(e);
  if (code === 'remote-config/aborted' || code === 'remote-config/failed-precondition') return true;
  const message = e instanceof Error ? e.message : '';
  return code === 'remote-config/invalid-argument' && /version.?mismatch|etag/i.test(message);
}

/** The template as it stands, or null when the functions' account isn't allowed to read it. */
async function readTemplate(): Promise<RemoteConfigTemplate | null> {
  try {
    return await remoteConfig().getTemplate();
  } catch (e) {
    if (notAllowed(e)) return null;
    throw e;
  }
}

/** What each platform may be set to, with the people on each version, every build of it together. */
function choicesOf(versions: MinVersions, inUse: VersionInUse[]): Record<MinVersionPlatform, MinVersionChoice[]> {
  const people = (platform: MinVersionPlatform, version: string) =>
    inUse.filter((v) => v.platform === platform && compareVersions(v.version, version) === 0).reduce((sum, v) => sum + v.people, 0);
  const of = (platform: MinVersionPlatform) =>
    knownVersions(platform, versions, inUse).map((version) => ({ version, people: people(platform, version) }));
  return { ios: of('ios'), android: of('android'), web: of('web') };
}

const NOT_OK = { versions: null, choices: null, days: VERSIONS_DAYS } as const;

/** The minimums and what they may be set to (ADMIN-13). */
export async function minVersionsView(now = Date.now()): Promise<MinVersionsView> {
  const apps = appsHere();
  if (!apps) return { status: 'unavailable', ...NOT_OK };
  const template = await readTemplate();
  if (!template) return { status: 'not-set-up', ...NOT_OK };
  const versions = minVersionsOf(template, apps);
  return { status: 'ok', versions, choices: choicesOf(versions, await versionsInUse(now)), days: VERSIONS_DAYS };
}

/**
 * Publishes [wanted] as the minimums (ADMIN-13), leaving the rest of the
 * Remote Config template as it is. Each must be a version that platform's
 * drop-down offers: `invalid-argument` `unknown-version` otherwise.
 * `failed-precondition` with `min-versions-changed` when someone changed
 * the template between the read and the publish (nothing is published,
 * so their change isn't written over), `min-versions-not-set-up` when the
 * functions' account lacks the role, and `min-versions-unavailable` in
 * the emulators.
 */
export async function setMinVersions(
  wanted: MinVersions,
  now = Date.now(),
): Promise<{ before: MinVersions; after: MinVersions; changed: boolean; view: MinVersionsView }> {
  const apps = appsHere();
  if (!apps) throw new HttpsError('failed-precondition', 'min-versions-unavailable');
  const template = await readTemplate();
  if (!template) throw new HttpsError('failed-precondition', 'min-versions-not-set-up');
  const before = minVersionsOf(template, apps);
  const inUse = await versionsInUse(now);
  for (const platform of minVersionPlatforms) {
    if (!knownVersions(platform, before, inUse).includes(wanted[platform])) {
      throw new HttpsError('invalid-argument', 'unknown-version');
    }
  }
  const view = (versions: MinVersions): MinVersionsView => ({
    status: 'ok',
    versions,
    choices: choicesOf(versions, inUse),
    days: VERSIONS_DAYS,
  });
  if (minVersionPlatforms.every((p) => before[p] === wanted[p])) {
    return { before, after: before, changed: false, view: view(before) };
  }
  try {
    await remoteConfig().publishTemplate(withMinVersions(template, apps, wanted));
  } catch (e) {
    if (notAllowed(e)) throw new HttpsError('failed-precondition', 'min-versions-not-set-up');
    if (changedMeanwhile(e)) throw new HttpsError('failed-precondition', 'min-versions-changed');
    logger.error('min_versions_publish_failed', { code: codeOf(e), message: e instanceof Error ? e.message : String(e) });
    throw new HttpsError('internal', 'min-versions-not-saved');
  }
  // A plain copy: the page gets what it sent, not the input object.
  const after = { ios: wanted.ios, android: wanted.android, web: wanted.web };
  return { before, after, changed: true, view: view(after) };
}
