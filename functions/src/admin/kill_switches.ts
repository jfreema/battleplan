// The Super Admin Panel's kill switches (#206, ADMIN-20; the owner
// 2026-12-21: "add a kill switch section to the super admin panel that
// allows a super admin to disable push notifications globally. I would
// like individual kill switch toggles for the following: disable push
// notifications globally, disable outbound emails, disable new team/group
// creations, disable new private messages, disable new user signups,
// disable logins, disable new users from being added to teams, disable
// file uploads, disable google maps integration", and then: "add kill
// switches for each login type supported, instead of a single disable
// logins switch (google, apple, internal)").
//
// Each switch, once turned on, stops what it names for everyone at once,
// with no release, until a super admin turns it off. They're kept in
// config/app.killSwitches, which every signed-in app already reads live
// (ADMIN-7), by switch (shared enum killSwitch):
//   uploads: { since: Timestamp, by: 'uid' }   turned on then, by them
// A switch that isn't there is off, and what it names works as usual.
// Each one that's on also has a document of its own, config/{name}Off,
// with the same since and by, for the security rules: finding a document
// costs a rule far fewer of the expressions it may take than reading one
// field out of config/app (a message with ten photos is near the limit).
//
// Pushes, emails and Google Maps stop for everyone: they're what the
// server sends, or pays Google for, and nobody's role needs them. The
// others never stop a super admin, so the people who turn the switches off
// can always sign in and check that the rest of the app still works.
//
// Where each is enforced (the app says so too, before anyone tries):
//   pushes           notify/service.ts, before a push goes to FCM (the
//                    notification center still gets its items)
//   emails           email/service.ts sendEmail, every email the server
//                    sends (Firebase Auth's own emails aren't ours)
//   teamCreation     createGroup and startNewSeason, as
//                    allowUserGroupCreation was (Platform settings' switch
//                    it took over: false there reads as this one on)
//   privateMessages  openDirectChat (new conversations) and
//                    firestore.rules directOk (every message in one)
//   signups          ensureUserProfile (a new account's first sign-in) and
//                    findOrProvisionUser (an account an admin adds)
//   googleLogins     ensureUserProfile, for a session that signed in with
//   appleLogins      Google, Apple, or email (BattlePlan's own accounts:
//   emailLogins      a password or an emailed sign-in link) since the
//                    switch went on; sessions from before keep going
//   teamJoins        joining with an invite, adding people by email, and a
//                    guardian link that would add someone to the team
//   uploads          storage.rules, by groups.uploadsOff (a Storage rule
//                    reads only two documents, the team and the
//                    membership, so the switch is put on every team), and
//                    the marker config/uploadsOff for profile photos
//   maps             placeAddress; the app's place search asks Google with
//                    its own key, so the app stops that one
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError, type CallableRequest } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { db } from '../shared/admin.js';
import { Collections, killSwitchValues, type KillSwitch } from '../shared/constants.js';
import { markUploads } from '../teams/uploads.js';

/** The switches that stop super admins too; the rest let them through. */
export const STOPS_EVERYONE: ReadonlySet<KillSwitch> = new Set<KillSwitch>(['pushes', 'emails', 'maps']);

/**
 * The reason a refusal carries for each switch, which the app turns into
 * its own words. teamCreation keeps createGroup's older code, which apps
 * from before the switches already know.
 */
export const KILL_SWITCH_CODES: Readonly<Record<KillSwitch, string>> = {
  pushes: 'pushes-off',
  emails: 'emails-off',
  teamCreation: 'group-creation-off',
  privateMessages: 'private-messages-off',
  signups: 'signups-off',
  googleLogins: 'google-logins-off',
  appleLogins: 'apple-logins-off',
  emailLogins: 'email-logins-off',
  teamJoins: 'joins-off',
  uploads: 'uploads-off',
  maps: 'maps-off',
};

/** One switch that's on: when, and who turned it on (null when nobody knows). */
export interface SwitchState {
  since: Timestamp | null;
  by: string | null;
}

/** The switches that are on. */
export type KillSwitches = Partial<Record<KillSwitch, SwitchState>>;

/**
 * The switches that are on in config/app ([config]). Anything there that
 * isn't a switch this version knows, or isn't a map, is left out. Platform
 * settings' older "Anyone can create teams" (allowUserGroupCreation, ADMIN-7)
 * turned off reads as teamCreation on, since that's the switch it became.
 */
export function killSwitchesOf(config: Record<string, unknown> | undefined): KillSwitches {
  const out: KillSwitches = {};
  const saved = config?.killSwitches;
  if (saved && typeof saved === 'object') {
    for (const name of killSwitchValues) {
      const entry = (saved as Record<string, unknown>)[name];
      if (!entry || typeof entry !== 'object') continue;
      const { since, by } = entry as { since?: unknown; by?: unknown };
      out[name] = { since: since instanceof Timestamp ? since : null, by: typeof by === 'string' ? by : null };
    }
  }
  if (!out.teamCreation && config?.allowUserGroupCreation === false) out.teamCreation = { since: null, by: null };
  return out;
}

/** The document the security rules find while [name] is on: config/{name}Off. */
export function switchMarker(name: KillSwitch): FirebaseFirestore.DocumentReference {
  return db().collection(Collections.config).doc(`${name}Off`);
}

/** The switches that are on now, read fresh: a switch has to work at once. */
export async function readKillSwitches(): Promise<KillSwitches> {
  return killSwitchesOf((await db().collection(Collections.config).doc('app').get()).data());
}

/**
 * [readKillSwitches] for what mustn't fail because the switches can't be
 * read (an email, a push): none on then, logged.
 */
export async function readKillSwitchesOrNone(): Promise<KillSwitches> {
  try {
    return await readKillSwitches();
  } catch (e) {
    logger.warn('kill_switches_unread', { error: String(e) });
    return {};
  }
}

/** Whether [name] stops a caller who is ([superAdmin]) or isn't a super admin. */
export function stops(switches: KillSwitches, name: KillSwitch, superAdmin = false): boolean {
  return switches[name] !== undefined && (!superAdmin || STOPS_EVERYONE.has(name));
}

/** Whether the caller of [request] is a super admin, by their token's claim. */
export function callerIsSuperAdmin(request: CallableRequest | undefined): boolean {
  return request?.auth?.token.superAdmin === true;
}

/** The refusal for [name]: `failed-precondition` with its code. */
export function switchedOff(name: KillSwitch): HttpsError {
  return new HttpsError('failed-precondition', KILL_SWITCH_CODES[name]);
}

/**
 * Throws [switchedOff] when [name] is on and stops the caller ([superAdmin]
 * or not). [switches] may be passed when the caller has read them already.
 */
export async function requireSwitchOff(
  name: KillSwitch,
  superAdmin: boolean,
  switches?: KillSwitches,
): Promise<void> {
  if (stops(switches ?? (await readKillSwitches()), name, superAdmin)) throw switchedOff(name);
}

/**
 * The sign-in switch for a session that signed in with [provider] (the ID
 * token's firebase.sign_in_provider): Google, Apple, or email, which is a
 * password or an emailed sign-in link. Null for anything else, which
 * BattlePlan doesn't offer.
 */
export function loginSwitchFor(provider: string | undefined): KillSwitch | null {
  switch (provider) {
    case 'google.com':
      return 'googleLogins';
    case 'apple.com':
      return 'appleLogins';
    case 'password':
    case 'emailLink':
      return 'emailLogins';
    default:
      return null;
  }
}

/**
 * Whether a sign-in switch turns away a session that signed in at
 * [authTimeSeconds] (the ID token's auth_time): one that signed in since
 * the switch went on, compared in whole seconds as auth_time is. A switch
 * with no time, written by hand, turns every session away; a session with
 * no time is turned away too.
 */
export function loginTurnedAway(state: SwitchState | undefined, authTimeSeconds: number | undefined): boolean {
  if (!state) return false;
  if (state.since === null || typeof authTimeSeconds !== 'number') return true;
  return authTimeSeconds >= Math.floor(state.since.toMillis() / 1000);
}

/** What [state] is, as the audit log keeps it: ISO 8601 and the uid, or null. */
export function plainState(state: SwitchState | undefined): { since: string | null; by: string | null } | null {
  return state ? { since: state.since?.toDate().toISOString() ?? null, by: state.by } : null;
}

export const SetKillSwitchInput = z.object({
  name: z.enum(killSwitchValues),
  // True turns the switch on, which stops what it names.
  on: z.boolean(),
});
export type SetKillSwitchInput = z.infer<typeof SetKillSwitchInput>;

export interface SetKillSwitchResult {
  before: { since: string | null; by: string | null } | null;
  after: { since: string | null; by: string | null } | null;
  /** Whether the switch moved; turning on one that's on keeps its time. */
  changed: boolean;
  /** For uploads, how many teams and conversations were marked or unmarked. */
  teams: number;
}

/**
 * Turns [input.name] on (with now and [actor]) or off, in config/app. A
 * switch already where it's asked to be stays as it is. teamCreation also
 * sets the older allowUserGroupCreation to match, so a Super Admin Panel
 * from before the switches shows it the same way. uploads puts
 * groups.uploadsOff on every team and conversation, or takes it off them
 * all, every time it's saved, so a save also mends a team that was missed.
 */
export async function setKillSwitch(input: SetKillSwitchInput, actor: string): Promise<SetKillSwitchResult> {
  const ref = db().collection(Collections.config).doc('app');
  const { name, on } = input;
  const marker = switchMarker(name);
  const result = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const marked = (await tx.get(marker)).exists;
    const before = killSwitchesOf(snap.data())[name];
    const changed = on !== (before !== undefined);
    // The rules' document follows, and a save puts back one that's missing.
    if (on && (changed || !marked)) {
      tx.set(marker, {
        since: changed ? FieldValue.serverTimestamp() : (before?.since ?? FieldValue.serverTimestamp()),
        by: changed ? actor : (before?.by ?? actor),
      });
    }
    if (!on && marked) tx.delete(marker);
    if (changed) {
      const entry = on ? { since: FieldValue.serverTimestamp(), by: actor } : FieldValue.delete();
      tx.set(
        ref,
        {
          killSwitches: { [name]: entry },
          ...(name === 'teamCreation' ? { allowUserGroupCreation: !on } : {}),
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
    }
    return { before, changed };
  });
  const teams = name === 'uploads' ? await markUploads(on) : 0;
  const after = result.changed ? (on ? killSwitchesOf((await ref.get()).data())[name] : undefined) : result.before;
  logger.info('kill_switch_set', { name, on, changed: result.changed, teams });
  return { before: plainState(result.before), after: plainState(after), changed: result.changed, teams };
}
