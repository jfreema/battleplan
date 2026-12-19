// Email problems (ADMIN-14, #39; the owner, 2026-11-18: "I want it to have
// an in-app notification that a user's email failed with info about which
// user, team, etc it was and what the error was. the in-app notification
// should be sent to super admins."). Until this, a failed email showed only
// in a server log: on 2026-11-15, 18 testers' setup emails failed and
// nobody was told.
//
// Every failure is kept in `emailFailures/{id}` for 90 days, which only
// super admins read (the Super Admin Panel's Email problems page), and
// every super admin gets a notification in the app: its own for the first
// 5 in an hour, one "More emails are failing" for the 6th, and none after
// that until the hour is over, so a day's limit running out doesn't send
// dozens. The hour's count lives in `ops/emailFailureAlerts`, which only
// Functions use. No email is ever sent about a failed email.
//
// Recording never fails what the email was about: every step is caught
// and logged.
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { PLATFORM_TITLE, trySend } from '../notify/service.js';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';
import type { EmailKind } from './budget.js';
import { superAdminAccounts } from './super_admin_accounts.js';

const DAY_MS = 86_400_000;

/** The hour a run of failures is counted over. */
export const FAILURE_ALERT_WINDOW_MS = 60 * 60 * 1000;

/**
 * What an email was for, beyond its kind, as far as its sender knows: who
 * it was to, which team it was about, and who caused it (the admin who
 * added someone, the person who sent an invite). All of it is optional;
 * what isn't known is left out of the record and the notification.
 */
export interface EmailContext {
  /** The person the email is to, when they have an account. */
  uid?: string | null;
  name?: string | null;
  groupId?: string | null;
  teamName?: string | null;
  /** Who caused it. */
  byUid?: string | null;
  byName?: string | null;
}

/**
 * Where a failure came from: the provider refused the email, the request
 * to it failed, Firebase wouldn't make a setup link, or the day's own
 * budget had no room (#47), so it never went to the provider.
 */
export type EmailFailureSource = 'provider' | 'network' | 'setupLink' | 'budget';

export interface EmailError {
  source: EmailFailureSource;
  /** The provider's HTTP status ("429"), Firebase's code ("auth/operation-not-allowed"), or ''. */
  code: string;
  /** The raw message, cut to [Limits.emailFailureMessageMax]. */
  message: string;
}

/** What each kind of email is called on the Email problems page and in the notification. */
export const EMAIL_KIND_LABELS: Record<EmailKind, string> = {
  setup: 'Setup email',
  accountSetup: 'Account setup email',
  passwordReset: 'Password reset email',
  securityNotice: 'Security notice',
  superAdminAlert: 'Admin alert',
  invite: 'Invite',
  addedToTeam: 'Added to team email',
  rsvpReminder: 'RSVP email',
};

/**
 * [error] in plain words, a sentence a person who doesn't run servers can
 * act on. The raw code and message are kept beside it.
 */
export function plainEmailError(error: EmailError): string {
  const message = error.message.toLowerCase();
  switch (error.source) {
    case 'budget':
      return "The day's email limit was reached.";
    case 'network':
      return "Couldn't reach the email provider.";
    case 'setupLink':
      return error.code === 'auth/operation-not-allowed'
        ? "Firebase won't make sign-in links. Email link sign-in is off in Firebase Authentication."
        : "The email couldn't be sent.";
    case 'provider':
      if (error.code === '429') {
        return /daily|quota/.test(message)
          ? "The day's email limit was reached."
          : 'Too many emails at once. The provider asked us to slow down.';
      }
      if (error.code === '401' || error.code === '403') {
        return 'The email key was refused. It may be wrong or revoked.';
      }
      // Only when it's about who it's to: a 422 can be about anything sent.
      if ((error.code === '400' || error.code === '422') && /\bto\b|address|recipient/.test(message)) {
        return 'The provider rejected this address.';
      }
      return "The email couldn't be sent.";
  }
}

/**
 * [plain]'s first sentence, as the end of another: "the day's email limit
 * was reached." Names keep their capital. A notification's line is cut at
 * 140 characters (Limits.notificationBodyMax), so what to do about it,
 * the second sentence, is left for the Email problems page.
 */
function reasonOf(plain: string): string {
  const end = plain.indexOf('. ');
  const first = end < 0 ? plain : plain.slice(0, end + 1);
  return first.startsWith('Firebase') ? first : first.charAt(0).toLowerCase() + first.slice(1);
}

/**
 * The notification's one line (NOTIF-5): "Setup email to Pat Lee
 * (pat@example.com) for Thunder failed: the day's email limit was
 * reached.", "Invite to pat@example.com for Thunder, from Sam Rivera,
 * failed: the provider rejected this address.". What isn't known is left
 * out: the name, the team, who caused it. The reason comes last, so a
 * line too long for a notification gives up who caused it, then the team,
 * then the name, before the reason is cut; the page has them all.
 */
export function emailFailureBody(kind: EmailKind, to: string, who: EmailContext, plain: string): string {
  const name = who.name?.trim();
  const team = who.teamName?.trim();
  const by = who.byName?.trim();
  const line = (withName: boolean, withTeam: boolean, withBy: boolean) =>
    `${EMAIL_KIND_LABELS[kind]} to ${withName && name ? `${name} (${to})` : to}` +
    (withTeam && team ? ` for ${team}` : '') +
    (withBy && by ? `, from ${by},` : '') +
    ` failed: ${reasonOf(plain)}`;
  const tries = [line(true, true, true), line(true, true, false), line(true, false, false), line(false, false, false)];
  return tries.find((t) => [...t].length <= Limits.notificationBodyMax) ?? tries[tries.length - 1];
}

/** The one line for the hour's sixth failure, which stands for the rest of that hour's. */
export function moreEmailFailuresBody(count: number, plain: string): string {
  return `More emails are failing: ${count} in the last hour. Latest: ${reasonOf(plain)}`;
}

/** ops/emailFailureAlerts. */
const alertCounter = () => db().collection(Collections.ops).doc('emailFailureAlerts');

/** What a failure's notification is: its own, the hour's one "more are failing", or none. */
export type FailureAlert = { kind: 'own' } | { kind: 'more'; count: number; windowStart: number } | { kind: 'none' };

/**
 * Counts a failure at [now] (ms) toward its hour, in a transaction, and
 * says what to send for it: the first [Limits.emailFailureAlertsPerHour]
 * of an hour each get their own notification, the next gets the one "More
 * emails are failing", and the rest of that hour get none. An hour starts
 * with its first failure, and the first failure after it's over starts the
 * next.
 */
export async function countEmailFailure(now: number = Date.now()): Promise<FailureAlert> {
  return db().runTransaction(async (tx) => {
    const snap = await tx.get(alertCounter());
    const started = snap.get('windowStart') as number | undefined;
    const fresh = started === undefined || now - started >= FAILURE_ALERT_WINDOW_MS || now < started;
    const windowStart = fresh ? now : started;
    const count = (fresh ? 0 : ((snap.get('count') as number | undefined) ?? 0)) + 1;
    tx.set(alertCounter(), { windowStart, count });
    if (count <= Limits.emailFailureAlertsPerHour) return { kind: 'own' as const };
    if (count === Limits.emailFailureAlertsPerHour + 1) return { kind: 'more' as const, count, windowStart };
    return { kind: 'none' as const };
  });
}

/** The Email problems page, at [id]'s row when there is one. */
export function emailProblemsRoute(id?: string): string {
  return id ? `/admin/email-problems?id=${encodeURIComponent(id)}` : '/admin/email-problems';
}

/**
 * [who] with every part trimmed, null where it isn't known, and the names
 * its sender left out read from the ids it gave: the person's and the
 * sender's from their profiles, the team's from the team.
 */
async function withNames(who: EmailContext): Promise<Required<EmailContext>> {
  const text = (v: string | null | undefined) => v?.trim() || null;
  const nameOf = async (collection: string, id: string | null, field: string) => {
    if (!id) return null;
    const snap = await db().collection(collection).doc(id).get();
    return text(snap.get(field) as string | undefined);
  };
  const uid = text(who.uid);
  const groupId = text(who.groupId);
  const byUid = text(who.byUid);
  return {
    uid,
    name: text(who.name) ?? (await nameOf(Collections.users, uid, 'displayName')),
    groupId,
    teamName: text(who.teamName) ?? (await nameOf(Collections.groups, groupId, 'name')),
    byUid,
    byName: text(who.byName) ?? (await nameOf(Collections.users, byUid, 'displayName')),
  };
}

/**
 * Records that a [kind] email to [to] failed with [error], and tells the
 * super admins in the app (see the top of this file). Never throws, and
 * never sends an email.
 */
export async function recordEmailFailure(
  kind: EmailKind,
  to: string,
  who: EmailContext,
  error: EmailError,
  now: number = Date.now(),
): Promise<void> {
  const cut: EmailError = { ...error, message: error.message.slice(0, Limits.emailFailureMessageMax) };
  const plain = plainEmailError(cut);
  let id: string;
  let about: Required<EmailContext>;
  try {
    about = await withNames(who);
    const ref = db().collection(Collections.emailFailures).doc();
    id = ref.id;
    await ref.set({
      createdAt: FieldValue.serverTimestamp(),
      kind,
      to: to.trim().toLowerCase(),
      uid: about.uid,
      name: about.name,
      groupId: about.groupId,
      teamName: about.teamName,
      byUid: about.byUid,
      byName: about.byName,
      source: cut.source,
      code: cut.code,
      message: cut.message,
      plain,
      expiresAt: Timestamp.fromMillis(now + Limits.emailFailureTtlDays * DAY_MS),
    });
  } catch (e) {
    logger.error('email_failure_record_failed', { kind, error: String(e) });
    return;
  }
  try {
    const alert = await countEmailFailure(now);
    if (alert.kind === 'none') return;
    const uids = (await superAdminAccounts()).map((a) => a.uid);
    if (!uids.length) return;
    const own = alert.kind === 'own';
    await trySend({
      kind: 'emailFailed',
      groupId: null,
      recipients: { uids },
      // Nobody is left out: a super admin who caused it should hear too.
      actor: null,
      target: { type: 'emailFailure', id },
      route: own ? emailProblemsRoute(id) : emailProblemsRoute(),
      params: {},
      body: own ? emailFailureBody(kind, to.trim().toLowerCase(), about, plain) : moreEmailFailuresBody(alert.count, plain),
      dedupeKey: own ? `emailFailure_${id}` : `emailFailureMore_${alert.windowStart}`,
      teamName: PLATFORM_TITLE,
    });
  } catch (e) {
    logger.error('email_failure_alert_failed', { kind, error: String(e) });
  }
}
