// The oldest app version allowed to open BattlePlan, for each platform
// (ADMIN-13, #193): the small pure rules for reading it from, and writing it
// to, the Remote Config template, kept free of Firebase calls so they can be
// unit tested.
//
// Remote Config's `min_supported_version` is what every app checks when it
// opens (ARCH §9), the ones already on people's phones included, so the
// setting lives there and nowhere else. The platforms are told apart by
// Remote Config itself: iPhone and iPad and Android each get the value
// under a condition on their own Firebase App ID, and the parameter's
// default value is the web's (and anything else's). An app only ever sees
// one value, so every version of the app follows its platform's minimum,
// with no change to the app.
import type {
  RemoteConfigParameter,
  RemoteConfigParameterValue,
  RemoteConfigTemplate,
} from 'firebase-admin/remote-config';

/** The Remote Config parameter the apps read (lib/app/services/firebase_remote_config_service.dart). */
export const MIN_VERSION_KEY = 'min_supported_version';

/** No minimum: what the app compares with until Remote Config says otherwise. */
export const NO_MINIMUM = '0.0.0';

/** The platforms with a minimum of their own, as the devices docs name them. */
export const minVersionPlatforms = ['ios', 'android', 'web'] as const;
export type MinVersionPlatform = (typeof minVersionPlatforms)[number];

/** The oldest version allowed on each platform, `0.0.0` for none. */
export type MinVersions = Record<MinVersionPlatform, string>;

/**
 * A version as the app's own check reads it (lib/core/version.dart
 * compareVersions; the same shape firestore.rules' validAppOpen takes):
 * one to four numbers with dots.
 */
export const VERSION_PATTERN = /^[0-9]{1,4}(\.[0-9]{1,4}){0,3}$/;

const DESCRIPTION =
  "Oldest app version allowed to open BattlePlan; older apps show the Update required screen. Set in the Super Admin Panel: the default is the web app's, with a condition each for the iPhone and iPad app and the Android app.";

/** The platforms that are phones (and tablets): each has a condition; the web gets the default. */
export type PhonePlatform = Exclude<MinVersionPlatform, 'web'>;

/** The phones' Firebase App IDs in one project (lib/app/firebase_options_<flavor>.dart). */
export type PhoneAppIds = Record<PhonePlatform, string>;

/**
 * Each project's phone apps, which Remote Config's conditions name. The
 * App ID is the one thing that tells the platforms apart for certain: an
 * iPhone's browser running the web app is still the web app.
 */
export const PHONE_APP_IDS: Record<string, PhoneAppIds> = {
  'battleplan-prod': {
    ios: '1:628123687470:ios:8dee8cfc2cca397ae85dbf',
    android: '1:628123687470:android:020d78b0253aa1c4e85dbf',
  },
  'battleplan-dev-ecce4': {
    ios: '1:814215990622:ios:280d7d7f0ed26ab89f13cf',
    android: '1:814215990622:android:e7acfa294cb3e6fd9f13cf',
  },
};

/** The name a new condition is given, and its color in the Firebase console. */
const CONDITION_LOOK: Record<PhonePlatform, { name: string; tagColor: 'BLUE' | 'GREEN' }> = {
  ios: { name: 'iPhone and iPad', tagColor: 'BLUE' },
  android: { name: 'Android', tagColor: 'GREEN' },
};

/** The condition that is true on [appId]'s app and no other. */
const expressionFor = (appId: string) => `app.id == '${appId}'`;

/** -1, 0 or 1 as [a] is older than, the same as, or newer than [b]; a missing part counts as 0. */
export function compareVersions(a: string, b: string): number {
  const parse = (v: string) => v.split(/[+-]/)[0].split('.').map((p) => Number.parseInt(p, 10) || 0);
  const [pa, pb] = [parse(a), parse(b)];
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    const [x, y] = [pa[i] ?? 0, pb[i] ?? 0];
    if (x !== y) return x < y ? -1 : 1;
  }
  return 0;
}

/** An expression with its spaces and quotes evened out, so a hand-made condition is recognized. */
const tidy = (expression: string) => expression.replace(/\s+/g, '').replace(/"/g, "'").toLowerCase();

/** The name of [template]'s condition for the app [appId], if it has one. */
function conditionNameFor(template: RemoteConfigTemplate, appId: string): string | null {
  const want = tidy(expressionFor(appId));
  return (template.conditions ?? []).find((c) => tidy(c.expression) === want)?.name ?? null;
}

/** The parameter, wherever the template keeps it: at the top, or in a group someone moved it to. */
function findParameter(template: RemoteConfigTemplate): { parameter: RemoteConfigParameter | null; group: string | null } {
  const top = template.parameters?.[MIN_VERSION_KEY];
  if (top) return { parameter: top, group: null };
  for (const [group, value] of Object.entries(template.parameterGroups ?? {})) {
    const parameter = value.parameters?.[MIN_VERSION_KEY];
    if (parameter) return { parameter, group };
  }
  return { parameter: null, group: null };
}

/** A value as a version: what it says, or none when it's left to the app, or isn't a version. */
function versionOf(value: RemoteConfigParameterValue | undefined): string | null {
  if (!value || !('value' in value) || typeof value.value !== 'string') return null;
  const version = value.value.trim();
  return VERSION_PATTERN.test(version) ? version : null;
}

/**
 * Each platform's minimum as [template] gives it out: the phones' under
 * their conditions, else the default, which is the web's; `0.0.0` where
 * nothing is set.
 */
export function minVersionsOf(template: RemoteConfigTemplate, apps: PhoneAppIds): MinVersions {
  const { parameter } = findParameter(template);
  const fallback = versionOf(parameter?.defaultValue) ?? NO_MINIMUM;
  const phone = (platform: PhonePlatform) => {
    const name = conditionNameFor(template, apps[platform]);
    return (name === null ? null : versionOf(parameter?.conditionalValues?.[name])) ?? fallback;
  };
  return { ios: phone('ios'), android: phone('android'), web: fallback };
}

/** What Remote Config's change history in the Firebase console says of a change made here. */
const VERSION_NOTE = 'Minimum app versions, set in the Super Admin Panel';

/**
 * [template] with [versions] as the minimums, and everything else in it
 * as it was: the phones' conditions are added if it has none, and the
 * parameter keeps its place and gets the web's value as its default and
 * the phones' under their conditions. Those are the only conditional
 * values it's left with: the panel owns this parameter. The ETag is the
 * template's own, so publishing fails if someone changed it meanwhile.
 */
export function withMinVersions(template: RemoteConfigTemplate, apps: PhoneAppIds, versions: MinVersions): RemoteConfigTemplate {
  const conditions = [...(template.conditions ?? [])];
  const names = {} as Record<PhonePlatform, string>;
  for (const platform of ['ios', 'android'] as const) {
    let name = conditionNameFor({ ...template, conditions }, apps[platform]);
    if (name === null) {
      // A name of its own, should the console already have one by that
      // name for something else.
      name = CONDITION_LOOK[platform].name;
      for (let n = 2; conditions.some((c) => c.name === name); n++) name = `${CONDITION_LOOK[platform].name} ${n}`;
      conditions.push({ name, expression: expressionFor(apps[platform]), tagColor: CONDITION_LOOK[platform].tagColor });
    }
    names[platform] = name;
  }
  const { parameter, group } = findParameter(template);
  const next: RemoteConfigParameter = {
    ...parameter,
    defaultValue: { value: versions.web },
    conditionalValues: { [names.ios]: { value: versions.ios }, [names.android]: { value: versions.android } },
    description: parameter?.description || DESCRIPTION,
    valueType: 'STRING',
  };
  const parameters = { ...(template.parameters ?? {}) };
  const parameterGroups = { ...(template.parameterGroups ?? {}) };
  if (group === null) parameters[MIN_VERSION_KEY] = next;
  else parameterGroups[group] = { ...parameterGroups[group], parameters: { ...parameterGroups[group].parameters, [MIN_VERSION_KEY]: next } };
  // Written out, not spread: the Admin SDK's template keeps its ETag
  // behind a getter, which a spread would leave behind. Of the version,
  // only the description is ours to send.
  return {
    conditions,
    parameters,
    parameterGroups,
    etag: template.etag,
    version: { description: VERSION_NOTE },
  };
}

/** One app version people opened lately, and how many did (the Dashboard's Versions in use, #169). */
export interface VersionPeople {
  platform: MinVersionPlatform;
  version: string;
  people: number;
}

/**
 * The versions [platform]'s minimum may be set to: none at all, its
 * minimum as it stands, and every version of that platform's app someone
 * opened lately. Newest first. A version nobody has opened there isn't
 * offered: with it as the minimum, everybody on that platform would be
 * told to update to an app its store may not have yet.
 */
export function knownVersions(platform: MinVersionPlatform, current: MinVersions, inUse: VersionPeople[]): string[] {
  const known = new Set<string>([NO_MINIMUM, current[platform]]);
  for (const v of inUse) if (v.platform === platform && VERSION_PATTERN.test(v.version)) known.add(v.version);
  return [...known].sort((a, b) => compareVersions(b, a));
}
