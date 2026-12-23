// Account domain service: the only code that writes users/{uid} (ARCH §6.4).
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { randomUUID } from 'node:crypto';
import type { UserRecord } from 'firebase-admin/auth';
import { HttpsError } from 'firebase-functions/v2/https';
import { auth, db, storage } from '../shared/admin.js';
import { Collections, Limits, notificationPrefValues, type KillSwitch, type NotificationPref } from '../shared/constants.js';
import { consumeRateLimit } from '../shared/rate_limit.js';
import { teamMembershipsOf } from '../shared/roles.js';
import { anonymizeAuthor, joinedLine, postSystemMessage } from '../chat/service.js';
import { deleteCalendarLinksOf } from '../calendar/service.js';
import { anonymizeUploader } from '../documents/service.js';
import { removeAccountFromDuesAdmins } from '../dues/admins.js';
import { removeAccountFromDues } from '../dues/service.js';
import { removeAccountFromLedger } from '../ledger/service.js';
import { removeAccountNotifications, removeDevices } from '../notify/service.js';
import { removeAccountFromPlayers } from '../players/service.js';
import { removeAccountBlocks } from '../safety/service.js';
import { clearAssignmentsOf } from '../schedule/assignments.js';
import { removeUpcomingRsvps } from '../schedule/service.js';
import { removeAccountFromTeams, updateMemberSnapshots } from '../teams/service.js';
import {
  accountSetupEmail,
  methodName,
  passwordResetEmail,
  securityNoticeEmail,
  setupEmail,
} from '../email/templates.js';
import { emailBlocked, isEmailBlocked } from '../email/blocklist.js';
import { recordEmailFailure, type EmailContext } from '../email/failures.js';
import { sendEmail } from '../email/service.js';
import { alertNewAccount } from '../admin/alerts.js';
import { loginSwitchFor, loginTurnedAway, readKillSwitches, switchedOff } from '../admin/kill_switches.js';
import { noteSignUp } from '../admin/signup_bursts.js';
import { activateUrl, appUrl } from '../links/service.js';
import { projectId } from '../shared/project.js';
import {
  changedEmail,
  choseLastingMethod,
  initialDisplayName,
  needsSetup,
  signInMethodsOf,
  type AuthIdentity,
} from './profile.js';

/** The phone number on a profile (#157), or null for none. */
export function profilePhone(profile: Record<string, unknown>): string | null {
  return typeof profile.phone === 'string' && profile.phone.trim() ? profile.phone.trim() : null;
}

/** Every global notification switch on (NOTIF-4); the server reads a missing key as on. */
export function defaultNotificationPrefs(): Record<NotificationPref, boolean> {
  return Object.fromEntries(notificationPrefValues.map((k) => [k, true])) as Record<NotificationPref, boolean>;
}

export interface SetupInput {
  displayName: string;
  confirmAdult: true;
  acceptTerms: true;
}

export interface ProfileResult {
  created: boolean;
  activated?: boolean;
  needsSetup: boolean;
  /** The old contact email, when it just followed a verified email change. */
  emailChangedFrom?: string | null;
  /** First-run setup just finished (AUTH-5), so super admins hear about it (ADMIN-9). */
  signedUp?: boolean;
  /** An admin added this account before it was set up (AUTH-6). */
  addedByAdmin?: boolean;
  /**
   * Firebase Auth's methods differ from users.signInMethods: Firebase
   * added or replaced one at sign-in itself (AUTH-7).
   */
  signInMethodsChanged?: boolean;
}

export interface EnsureOptions {
  /** An added account answered "How do you want to sign in next time?" (AUTH-6). */
  signInChosen?: boolean;
  /**
   * Who is signing in, for the signups and sign-in kill switches (#206):
   * whether they're a super admin, whom none of them stops, when their
   * session signed in (the ID token's auth_time, in seconds), and how (its
   * firebase.sign_in_provider). Only the callable passes it; without it the
   * switches aren't looked at.
   */
  caller?: { superAdmin: boolean; authTime?: number; signInProvider?: string };
}

/**
 * How new an account with no profile may be for a refused sign-in to take
 * it away again (#206): one Firebase Auth made just now, at this sign-in.
 */
export const UNMADE_ACCOUNT_MS = 10 * 60 * 1000;

/**
 * The signups and sign-in kill switches (#206, ADMIN-20) at a sign-in: a
 * session that signed in with Google, Apple or email since that one's
 * switch went on is turned away (`google-logins-off`, `apple-logins-off`,
 * `email-logins-off`), and so is an account with no profile yet while
 * signups are off (`signups-off`); super admins never are. A refused
 * account that Firebase Auth made at this very sign-in, with nothing of
 * BattlePlan's behind it, is deleted again, so no half-made account is
 * left over. An account an admin added (AUTH-6) has its profile already,
 * so it can still sign in for the first time while signups are off, but
 * not with a way of signing in that's switched off.
 */
async function checkSignInSwitches(
  user: UserRecord,
  hasProfile: () => Promise<boolean>,
  caller: NonNullable<EnsureOptions['caller']>,
): Promise<void> {
  if (caller.superAdmin) return;
  const switches = await readKillSwitches();
  const way = loginSwitchFor(caller.signInProvider);
  const loginsOff = way !== null && loginTurnedAway(switches[way], caller.authTime);
  if (!loginsOff && switches.signups === undefined) return;
  if (await hasProfile()) {
    if (loginsOff) throw switchedOff(way);
    return;
  }
  const made = Date.parse(user.metadata.creationTime);
  if (Date.now() - made < UNMADE_ACCOUNT_MS) {
    await auth()
      .deleteUser(user.uid)
      .then(() => logger.info('account_not_made', { uid: user.uid }))
      .catch((e) => logger.warn('account_not_made_failed', { uid: user.uid, error: String(e) }));
  }
  throw switchedOff(loginsOff ? way : 'signups');
}

/**
 * Creates users/{uid} at first sign-in, or returns it as is (idempotent).
 * Provider details are used once, here, to prefill the profile; after that
 * only the person changes it (AUTH-12). With [setup], it also records the
 * 18+ confirmation and Terms acceptance and the chosen name (AUTH-5).
 *
 * The app calls it at every sign-in, so it also keeps the contact email in
 * step with a verified change of the sign-in email (AUTH-8) and tells the
 * old address (AUTH-7).
 */
export async function ensureUserProfile(
  uid: string,
  setup?: SetupInput,
  options: EnsureOptions = {},
): Promise<ProfileResult> {
  const user = await auth().getUser(uid);
  const identity: AuthIdentity = {
    uid,
    email: user.email,
    displayName: user.displayName,
    providerIds: user.providerData.map((p) => p.providerId),
  };
  const ref = db().collection(Collections.users).doc(uid);
  if (options.caller) await checkSignInSwitches(user, async () => (await ref.get()).exists, options.caller);

  const result = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const now = FieldValue.serverTimestamp();
    let created = false;
    let activated = false;
    let emailChangedFrom: string | null = null;
    let data = snap.data();

    if (!snap.exists) {
      created = true;
      const name = initialDisplayName(identity);
      const email = identity.email ?? null;
      data = {
        displayName: name,
        displayNameLower: name.toLowerCase(),
        email,
        emailLower: email?.toLowerCase() ?? null,
        photoPath: null,
        status: 'active',
        signInMethods: signInMethodsOf(identity.providerIds),
        themeMode: 'system',
        notificationPrefs: defaultNotificationPrefs(),
        acceptedTermsAt: null,
        adultConfirmedAt: null,
        lastActiveAt: now,
        createdAt: now,
        updatedAt: now,
        schemaVersion: 1,
      };
      tx.set(ref, data);
    } else if (data?.status === 'provisioned') {
      // An admin-added account signing in for the first time (AUTH-6).
      // Signing in with Google or Apple already chose how to sign in next
      // time; the setup link asks.
      tx.update(ref, {
        status: 'active',
        signInMethods: signInMethodsOf(identity.providerIds),
        ...(choseLastingMethod(identity.providerIds) ? { chooseSignIn: false } : {}),
        updatedAt: now,
      });
      activated = true;
    }

    // Firebase changes methods at sign-in by itself: Apple, whose addresses
    // it always treats as verified, joins the account with the same email,
    // and Apple or a Gmail address's Google replaces an unverified password
    // (AUTH-7). The notice below goes out as for the app's own changes.
    const methods = signInMethodsOf(identity.providerIds);
    const recorded = (data?.signInMethods as string[] | undefined) ?? [];
    const signInMethodsChanged =
      snap.exists && !activated && methods.join() !== [...recorded].sort().join();

    // The sign-in email changed through the verified flow (AUTH-8): the
    // contact email follows it (AUTH-12).
    const nextEmail = snap.exists ? changedEmail(data?.email as string | null, user.email, user.emailVerified) : null;
    if (nextEmail) {
      emailChangedFrom = (data?.email as string | null | undefined) ?? null;
      tx.update(ref, { email: nextEmail, emailLower: nextEmail, updatedAt: now });
    }
    if (options.signInChosen && snap.exists) {
      tx.update(ref, { chooseSignIn: false, updatedAt: now });
    }

    if (setup) {
      // Only the first setup is a new account; a retried save isn't.
      const signedUp = !data?.adultConfirmedAt;
      // Added accounts carry chooseSignIn from when an admin added them
      // (findOrProvisionUser); accounts people made themselves don't.
      const addedByAdmin = data?.chooseSignIn !== undefined;
      const name = setup.displayName.trim().slice(0, 50);
      const update = {
        displayName: name,
        displayNameLower: name.toLowerCase(),
        adultConfirmedAt: now,
        acceptedTermsAt: now,
        updatedAt: now,
      };
      if (created) {
        tx.set(ref, { ...data, ...update });
      } else {
        tx.update(ref, update);
      }
      return { created, activated, needsSetup: false, emailChangedFrom, signedUp, addedByAdmin, signInMethodsChanged };
    }
    return { created, activated, needsSetup: needsSetup(data ?? {}), emailChangedFrom, signInMethodsChanged };
  });

  if (result.activated) await clearPendingMemberships(uid);

  // ADMIN-9: super admins hear about every new account, and once about a
  // spike of them (#52).
  if (result.signedUp && setup) {
    await alertNewAccount({
      uid,
      name: setup.displayName.trim().slice(0, 50),
      email: user.email ?? '',
      providerIds: identity.providerIds,
      addedByAdmin: result.addedByAdmin === true,
    });
    await noteSignUp({ uid, email: user.email ?? '', addedByAdmin: result.addedByAdmin === true });
  }

  // AUTH-7, AUTH-8: the old address hears about the change from us too,
  // not only from Firebase, and so does the new one.
  if (result.emailChangedFrom && user.email) {
    logger.info('account_email_changed', { uid });
    const change = `The email for your BattlePlan account was changed to ${user.email.toLowerCase()}.`;
    await sendEmail(securityNoticeEmail(result.emailChangedFrom, change), 'securityNotice', { uid });
    await sendEmail(securityNoticeEmail(user.email.toLowerCase(), change), 'securityNotice', { uid });
  }

  // AUTH-7: a method Firebase added or removed at sign-in gets the same
  // record and security notice as one the app linked.
  if (result.signInMethodsChanged) await recordSignInMethodChange(uid);

  if (result.created && user.photoURL) {
    await copyProviderPhoto(uid, user.photoURL);
  }
  return result;
}

/**
 * Keeps a person's profile photos to the newest few (SAFE-5): they don't
 * count toward any team's storage, so without this one account could
 * store without limit. Runs as each one is uploaded ([path]); the photo
 * the profile uses is never removed. Returns how many it deleted.
 */
export async function pruneAvatars(path: string | undefined): Promise<number> {
  const match = /^users\/([^/]+)\/avatar\/[^/]+$/.exec(path ?? '');
  if (!match) return 0;
  const uid = match[1];
  const [files] = await storage().bucket().getFiles({ prefix: `users/${uid}/avatar/` });
  if (files.length <= Limits.avatarFilesPerUserMax) return 0;
  const current = (await db().collection(Collections.users).doc(uid).get()).get('photoPath') as unknown;
  const created = (f: (typeof files)[number]) => Date.parse(String(f.metadata.timeCreated ?? '')) || 0;
  const extra = files
    .sort((a, b) => created(b) - created(a))
    .slice(Limits.avatarFilesPerUserMax)
    .filter((f) => f.name !== current);
  await Promise.all(extra.map((f) => f.delete({ ignoreNotFound: true })));
  if (extra.length) logger.info('avatars_pruned', { uid, deleted: extra.length });
  return extra.length;
}

/**
 * Copies the provider's photo into our Storage once, so the profile never
 * depends on a provider URL (ARCH §6.1). Failures are logged, never fatal.
 */
async function copyProviderPhoto(uid: string, url: string): Promise<void> {
  try {
    const response = await fetch(url);
    const type = response.headers.get('content-type') ?? '';
    if (!response.ok || !type.startsWith('image/')) return;
    const bytes = Buffer.from(await response.arrayBuffer());
    if (bytes.length > 5 * 1024 * 1024) return;
    const path = `users/${uid}/avatar/${randomUUID()}.jpg`;
    await storage().bucket().file(path).save(bytes, { contentType: type, resumable: false });
    await db().collection(Collections.users).doc(uid).update({
      photoPath: path,
      updatedAt: Timestamp.now(),
    });
  } catch (e) {
    logger.warn('Could not copy the provider photo', { uid, error: String(e) });
  }
}

/**
 * Ends every session for [uid] at once (AUTH-9): revokes refresh tokens, so
 * no device can get a new ID token; stamps users.sessionsRevokedAt, which
 * every signed-in app watches and signs out on when its own sign-in is
 * older; and removes every device so pushes stop right away (NOTIF-10).
 */
export async function signOutEverywhere(uid: string): Promise<void> {
  await auth().revokeRefreshTokens(uid);
  await db()
    .collection(Collections.users)
    .doc(uid)
    .update({ sessionsRevokedAt: FieldValue.serverTimestamp() })
    .catch((e: { code?: number }) => {
      if (e.code !== 5) throw e; // 5 = NOT_FOUND: no profile, nothing to watch
    });
  await removeDevices(uid);
}

/** A person's display name for notification wording, or [fallback]. */
export async function displayNameOf(uid: string, fallback: string): Promise<string> {
  const profile = await db().collection(Collections.users).doc(uid).get();
  return (profile.get('displayName') as string | undefined) || fallback;
}

/**
 * Re-reads the caller's sign-in methods from Firebase Auth into
 * users.signInMethods after the app adds or removes one (AUTH-7), and
 * emails the account a security notice about it. With [passwordChanged]
 * (the app changed the password, which leaves the methods as they were),
 * the notice says so. Returns what changed.
 */
export async function recordSignInMethodChange(
  uid: string,
  passwordChanged = false,
): Promise<{ added: string[]; removed: string[] }> {
  const user = await auth().getUser(uid);
  const now = signInMethodsOf(user.providerData.map((p) => p.providerId));
  const ref = db().collection(Collections.users).doc(uid);
  const snap = await ref.get();
  if (!snap.exists) return { added: [], removed: [] };
  const before: string[] = snap.get('signInMethods') ?? [];
  const added = now.filter((m) => !before.includes(m));
  const removed = before.filter((m) => !now.includes(m));
  if (added.length || removed.length) {
    await ref.update({ signInMethods: now, updatedAt: FieldValue.serverTimestamp() });
    logger.info('sign_in_methods_changed', { uid, added, removed });
  }
  // AUTH-7: tell the account's email about every change.
  const lines = [
    ...added.map((m) => `${methodName(m)} sign-in was added to your BattlePlan account.`),
    ...removed.map((m) => `${methodName(m)} sign-in was removed from your BattlePlan account.`),
    // A new password already reads as "Password sign-in was added".
    ...(passwordChanged && !added.includes('password') ? ['The password for your BattlePlan account was changed.'] : []),
  ];
  const email = (snap.get('email') as string | undefined) ?? user.email;
  if (email && lines.length && (await securityNoticeAllowed(uid))) {
    await sendEmail(securityNoticeEmail(email, lines.join(' ')), 'securityNotice', { uid });
  }
  return { added, removed };
}

/**
 * Whether [uid] may get another security notice today: 10 a day (SAFE-5),
 * as the app reports a changed password itself, and a client calling over
 * and over mustn't use up the day's email for everyone. Past that the
 * change is still recorded; only the email waits for tomorrow.
 */
async function securityNoticeAllowed(uid: string): Promise<boolean> {
  try {
    await consumeRateLimit(uid, 'securityNotice', Limits.securityNoticesPerUserPerDay);
    return true;
  } catch (e) {
    if (e instanceof HttpsError && e.code === 'resource-exhausted') {
      logger.warn('security_notices_capped', { uid });
      return false;
    }
    throw e;
  }
}

/**
 * Deletes an account (AUTH-10, required by both stores). Each domain clears
 * its own data through its service (a deleted person's messages and
 * documents stay, from "Deleted user"); then the profile, avatar files, and the
 * Auth user go. Safe to retry: every step skips what's already gone.
 * [newOwners] maps a team the person owns to the member they picked to take
 * it over; other owned teams go to the longest-serving admin or member.
 */
export async function deleteAccount(uid: string, newOwners: Record<string, string> = {}): Promise<void> {
  await removeAccountFromTeams(uid, newOwners);
  await removeAccountFromPlayers(uid);
  await removeUpcomingRsvps(uid);
  // Their tasks on every team open again (SCHED-15).
  await clearAssignmentsOf(uid);
  await anonymizeAuthor(uid);
  await anonymizeUploader(uid);
  // Their shares of a group's dues read "Deleted user"; how to pay they
  // saved goes.
  await removeAccountFromDues(uid);
  // Any ledger access left (#182); the lines they added stay with the team.
  await removeAccountFromLedger(uid);
  // And any Dues Admin records (DUES-6).
  await removeAccountFromDuesAdmins(uid);
  await removeAccountNotifications(uid);
  await removeAccountBlocks(uid);
  await deleteCalendarLinksOf(uid);
  await storage()
    .bucket()
    .deleteFiles({ prefix: `users/${uid}/` })
    .catch((e) => logger.warn('Avatar cleanup failed', { uid, error: String(e) }));
  // A super admin's tags on them (#203), kept apart from the profile.
  await db().collection(Collections.userTags).doc(uid).delete();
  await db().collection(Collections.users).doc(uid).delete();
  await auth()
    .deleteUser(uid)
    .catch((e: { code?: string }) => {
      if (e.code !== 'auth/user-not-found') throw e;
    });
  logger.info('account_deleted', { uid });
}

export interface FoundUser {
  uid: string;
  displayName: string;
  photoPath: string | null;
  /** Their icon color (SET-8); null shows the hashed one. */
  avatarColor: string | null;
  /** True if the account was just created and the person hasn't signed in. */
  provisioned: boolean;
}

/**
 * The account for [email], creating an added ("local") account if there is
 * none (AUTH-6): a Firebase Auth user with no password and a users doc with
 * status "provisioned". Nobody ever sets or sees its password; the person
 * gets in through a setup email. With [options.refuseNew], a kill switch
 * that's on for the caller (#206: signups, or teamJoins when a new account
 * couldn't be on the team anyway), an email with no account is refused with
 * that switch's code instead, and nothing is made.
 */
export async function findOrProvisionUser(
  email: string,
  name: string | null,
  options: { refuseNew?: KillSwitch } = {},
): Promise<FoundUser> {
  const address = email.trim().toLowerCase();
  try {
    const existing = await auth().getUserByEmail(address);
    const profile = await db().collection(Collections.users).doc(existing.uid).get();
    return {
      uid: existing.uid,
      displayName: (profile.get('displayName') as string | undefined) ?? existing.displayName ?? address,
      photoPath: (profile.get('photoPath') as string | null | undefined) ?? null,
      avatarColor: (profile.get('avatarColor') as string | null | undefined) ?? null,
      provisioned: profile.get('status') === 'provisioned',
    };
  } catch (e) {
    if ((e as { code?: string }).code !== 'auth/user-not-found') throw e;
  }
  if (options.refuseNew) throw switchedOff(options.refuseNew);
  const displayName = (name?.trim() || address.split('@')[0]).slice(0, 50);
  const user = await auth().createUser({ email: address, displayName, emailVerified: false });
  const now = FieldValue.serverTimestamp();
  await db().collection(Collections.users).doc(user.uid).set({
    displayName,
    displayNameLower: displayName.toLowerCase(),
    email: address,
    emailLower: address,
    photoPath: null,
    status: 'provisioned',
    signInMethods: [],
    // The setup link asks how they want to sign in next time (AUTH-6).
    chooseSignIn: true,
    themeMode: 'system',
    notificationPrefs: defaultNotificationPrefs(),
    acceptedTermsAt: null,
    adultConfirmedAt: null,
    lastActiveAt: null,
    createdAt: now,
    updatedAt: now,
    schemaVersion: 1,
  });
  return { uid: user.uid, displayName, photoPath: null, avatarColor: null, provisioned: true };
}

/**
 * A one-time setup link for an added account (AUTH-6): an email-link
 * sign-in that lands on /app/activate, opening the app through App Links.
 */
export async function setupLink(email: string): Promise<string> {
  const prod = projectId() === 'battleplan-prod';
  const bundle = prod ? 'app.getbattleplan' : 'app.getbattleplan.dev';
  return auth().generateSignInWithEmailLink(email, {
    url: activateUrl(),
    handleCodeInApp: true,
    iOS: { bundleId: bundle },
    android: { packageName: bundle, installApp: false },
    // linkDomain must be a custom domain (M0 spike 2): only prod has one.
    ...(prod ? { linkDomain: 'getbattleplan.app' } : {}),
  });
}

/**
 * Sends the setup email for an added account. Returns false if not sent,
 * for example past the day's email limit. The emulators log emails instead
 * of sending them; that counts as sent. [who] says who it's to, which team
 * and who added them, for the record if it fails (ADMIN-14); the team's
 * name and the adder's are filled in from [teamName] and [addedBy].
 */
export async function sendSetupEmail(
  email: string,
  teamName: string,
  addedBy: string,
  who: EmailContext = {},
): Promise<boolean> {
  const about = { teamName, byName: addedBy, ...who };
  const link = await setupLinkOrNull(email, 'setup', about);
  if (!link) return false;
  return (
    (await sendEmail(setupEmail(email, teamName, addedBy, link), 'setup', about)) ||
    process.env.FUNCTIONS_EMULATOR === 'true'
  );
}

/**
 * [email]'s setup link, or null when Firebase Auth won't make one, with
 * its reason in the log (without the address). Until 2026-11-15 the
 * reason was lost: 18 testers' setup emails failed with nothing logged.
 * The email it was for is never sent, so that's an email failure too
 * (ADMIN-14, #39), kept with Firebase's code and told to the super admins.
 * Null too for a blocked address (#215), which Firebase is never asked
 * about: that isn't a failure, so nothing is kept and nobody is told.
 */
async function setupLinkOrNull(
  email: string,
  kind: 'setup' | 'accountSetup',
  who: EmailContext,
): Promise<string | null> {
  if (await isEmailBlocked(email)) {
    logger.info('email_blocked', { about: kind });
    return null;
  }
  try {
    return await setupLink(email);
  } catch (e) {
    const error = e as { code?: string; message?: string };
    const message = String(error.message ?? e).slice(0, 300);
    logger.warn('setup_link_failed', { code: error.code ?? null, message });
    await recordEmailFailure(kind, email, who, { source: 'setupLink', code: error.code ?? '', message });
    return null;
  }
}

/** When an added account signs in, its memberships stop showing "Not joined yet". */
export async function clearPendingMemberships(uid: string): Promise<void> {
  const memberships = await teamMembershipsOf(uid).limit(Limits.groupsPerUserMax).get();
  const pending = memberships.docs.filter((d) => d.get('pending') === true);
  if (!pending.length) return;
  const batch = db().batch();
  pending.forEach((d) => batch.update(d.ref, { pending: false }));
  await batch.commit();
  // They've joined now (CHAT-10): "Maria joined" in each team's chat.
  for (const d of pending) {
    await postSystemMessage(String(d.get('groupId')), 'joined', joinedLine(d.get('displayName')), uid);
  }
}

// ---- Super admin account actions (ADMIN-4) ---------------------------------
// The admin callables check the superAdmin claim; these do the work.

/** The users doc for [uid], or `not-found`. */
async function profileOrThrow(uid: string): Promise<FirebaseFirestore.DocumentSnapshot> {
  const profile = await db().collection(Collections.users).doc(uid).get();
  if (!profile.exists) throw new HttpsError('not-found', 'No such user.');
  return profile;
}

/** Whether [e] is Firebase Auth's "no such user". */
function isUserNotFound(e: unknown): boolean {
  return (e as { code?: string }).code === 'auth/user-not-found';
}

/**
 * Sends a setup email for an account a super admin created without a team
 * (ADMIN-4, AUTH-6): the same one-time sign-in link as an added member gets.
 */
export async function sendAccountSetupEmail(email: string, addedBy: string, who: EmailContext = {}): Promise<boolean> {
  const about = { byName: addedBy, ...who };
  const link = await setupLinkOrNull(email, 'accountSetup', about);
  if (!link) return false;
  return sendEmail(accountSetupEmail(email, addedBy, link), 'accountSetup', about);
}

/**
 * Renames a person (ADMIN-4): the profile and the copies on their
 * memberships, which the roster and new messages read. Returns the old name.
 */
export async function setDisplayName(uid: string, displayName: string): Promise<string> {
  const profile = await profileOrThrow(uid);
  const name = displayName.trim().slice(0, 50);
  await profile.ref.update({
    displayName: name,
    displayNameLower: name.toLowerCase(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  // A callable does its own follow-up (ARCH §6.4 rule 3); the users trigger
  // writes the same values again, which changes nothing.
  await updateMemberSnapshots(
    uid,
    name,
    (profile.get('photoPath') as string | null | undefined) ?? null,
    (profile.get('avatarColor') as string | null | undefined) ?? null,
  );
  return (profile.get('displayName') as string | undefined) ?? '';
}

/**
 * Disables or re-enables an account (ADMIN-4, SAFE-4). Disabling blocks
 * sign-in in Firebase Auth, signs the person out everywhere, and marks the
 * profile 'disabled' (notify drops disabled accounts). Enabling puts the
 * profile back to 'active', or 'provisioned' if they never signed in (no
 * sign-in methods yet).
 * Returns the profile's status before.
 */
export async function setAccountDisabled(uid: string, disabled: boolean): Promise<string> {
  const profile = await profileOrThrow(uid);
  const before = (profile.get('status') as string | undefined) ?? 'active';
  await auth().updateUser(uid, { disabled });
  // An added account that never signed in has no sign-in methods yet (AUTH-6).
  const methods = (profile.get('signInMethods') as string[] | undefined) ?? [];
  const status = disabled ? 'disabled' : methods.length ? 'active' : 'provisioned';
  await profile.ref.update({ status, updatedAt: FieldValue.serverTimestamp() });
  if (disabled) await signOutEverywhere(uid);
  return before;
}

/**
 * Emails [uid] a link to choose a new password (ADMIN-4, AUTH-6). Nobody
 * but the person ever sets or sees the password; the link isn't returned.
 * A blocked address (#215) gets nothing: `email-blocked`.
 */
export async function sendPasswordReset(uid: string, by?: { uid: string; name: string }): Promise<void> {
  const profile = await profileOrThrow(uid);
  const user = await requireAccount(uid);
  const email = (profile.get('email') as string | null | undefined) ?? user.email;
  if (!email) throw new HttpsError('failed-precondition', 'no-email');
  if (await isEmailBlocked(email)) throw emailBlocked();
  // After the new password is set, Continue goes to email sign-in in the
  // app (AUTH-2), which the sign-in screen doesn't link to.
  const link = await auth().generatePasswordResetLink(email, { url: appUrl('/emaillogin') });
  await sendEmail(passwordResetEmail(email, link), 'passwordReset', { uid, byUid: by?.uid, byName: by?.name });
}

/**
 * Grants or revokes the superAdmin claim (ARCH §6.1), keeping the person's
 * other claims, and keeps users.superAdmin in step so super admins can be
 * listed and counted. Revoking also revokes their refresh tokens, so the
 * power goes with their sessions instead of lingering on a signed-in
 * device; a grant applies when the app refreshes its token. Returns
 * whether they had the claim before.
 */
export async function setSuperAdminClaim(uid: string, superAdmin: boolean): Promise<boolean> {
  const user = await requireAccount(uid);
  const claims: Record<string, unknown> = { ...(user.customClaims ?? {}) };
  const before = claims.superAdmin === true;
  if (superAdmin) claims.superAdmin = true;
  else delete claims.superAdmin;
  await auth().setCustomUserClaims(uid, claims);
  await db()
    .collection(Collections.users)
    .doc(uid)
    .update({ superAdmin, updatedAt: FieldValue.serverTimestamp() })
    .catch((e: { code?: number }) => {
      if (e.code !== 5) throw e; // 5 = NOT_FOUND: no profile yet, the claim is enough
    });
  if (!superAdmin) await auth().revokeRefreshTokens(uid);
  return before;
}

/** The uid of the account with [email] in Firebase Auth, or null. */
export async function uidForEmail(email: string): Promise<string | null> {
  try {
    return (await auth().getUserByEmail(email.trim().toLowerCase())).uid;
  } catch (e) {
    if (isUserNotFound(e)) return null;
    throw e;
  }
}

/** The account's Firebase Auth record, or `not-found`. */
export async function requireAccount(uid: string): Promise<UserRecord> {
  try {
    return await auth().getUser(uid);
  } catch (e) {
    if (isUserNotFound(e)) throw new HttpsError('not-found', 'No such user.');
    throw e;
  }
}

/**
 * Where to reach an account (TEAM-3, ROADMAP tasks 621 and 622), for its
 * card: `email`, the one on its profile, which follows a verified change of
 * the sign-in email (AUTH-8), else its sign-in's in Firebase Auth, else null
 * (an account with no email, or one that's gone); an added account not
 * joined yet (AUTH-6) has the address it was added with. `phone`, the
 * number on its profile (#157, profilePhone), else null.
 */
export async function accountContactOf(uid: string): Promise<{ email: string | null; phone: string | null }> {
  const profile = await db().collection(Collections.users).doc(uid).get();
  const phone = profile.exists ? profilePhone(profile.data()!) : null;
  const saved = profile.get('email');
  if (typeof saved === 'string' && saved) return { email: saved, phone };
  try {
    return { email: (await auth().getUser(uid)).email ?? null, phone };
  } catch (e) {
    if (isUserNotFound(e)) return { email: null, phone };
    throw e;
  }
}

/** The account's sign-in email in Firebase Auth, or `not-found` / `no-email`. */
export async function authEmailOf(uid: string): Promise<string> {
  const email = (await requireAccount(uid)).email;
  if (!email) throw new HttpsError('failed-precondition', 'no-email');
  return email;
}
