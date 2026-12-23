// Blocked emails (#215, ADMIN-21; the owner, 2026-12-22: "do #215 but also
// add a blacklist of outbound emails in the super admin panel in the emails
// section", "so that i can add to the list through the app instead of having
// to add more coding tasks. i should be able to add actual emails or
// wildcards for domains (*@example.com and/or *example.com)"). An address on
// the list is never emailed, whatever the email is for, and since nothing is
// tried, nothing fails: no Email problem and no alert (ADMIN-14).
//
// An entry is one of three things, kept in lower case:
//   pat@example.com    that one address
//   *@example.com      everyone at example.com, but nobody at a subdomain
//   *example.com       everyone at example.com and at its subdomains
//                      (mail.example.com). Never a longer name that only
//                      ends the same way: notexample.com isn't blocked.
//
// Super admins' own entries are in config/blockedEmails, which the rules let
// no app read or write (config/app is the one config document they can): the
// list has people's addresses in it, so it goes only through the admin
// callable, to super admins:
//   entries: [{ pattern, by: 'uid', at: Timestamp }]   oldest first
//
// Besides those, the addresses set aside for testing and examples (RFC 2606,
// RFC 6761) are always blocked, since no mail to them can ever arrive:
// Google Play's test accounts add players at example.com after every upload.
//
// Where it's checked:
//   email/service.ts sendEmail        every email the server sends
//   accounts/service.ts               before Firebase is asked for a setup
//                                     link, which could fail and alert
//   answers/service.ts, pester.ts     RSVP emails leave blocked people out,
//                                     as they do people with no address
//   invites, teams, players           tell whoever added the address
// Not covered: what Firebase Authentication sends itself (email checks, a
// password reset asked for at sign-in, emailed sign-in links). The app asks
// Firebase for those directly, so one that fails is never an Email problem
// either (ARCH §6.7).
import { Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';

/**
 * The entries nobody can take off the list: the domains and endings set
 * aside for tests and examples (RFC 2606, RFC 6761), which never have a
 * mailbox. "*test" is every name ending in .test.
 */
export const ALWAYS_BLOCKED: readonly string[] = [
  '*example.com',
  '*example.org',
  '*example.net',
  '*example',
  '*test',
  '*invalid',
];

/**
 * Where a great many people have their email. Blocking everyone at one is
 * most likely a slip, and would stop their password resets and setup emails,
 * so it's refused as `common-domain` until the super admin says they're sure.
 */
const COMMON_DOMAINS: readonly string[] = [
  'gmail.com',
  'googlemail.com',
  'icloud.com',
  'me.com',
  'mac.com',
  'privaterelay.appleid.com',
  'yahoo.com',
  'ymail.com',
  'aol.com',
  'outlook.com',
  'hotmail.com',
  'live.com',
  'msn.com',
  'comcast.net',
  'att.net',
  'cox.net',
  'proton.me',
  'protonmail.com',
];

/** A domain with at least two parts, so a slip like "*com" can't block nearly everyone. */
const DOMAIN = /^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z](?:[a-z0-9-]{0,61}[a-z0-9])$/;

/** An address, checked as the emails people type to add someone are. */
const Address = z.string().email();

/**
 * [text] as an entry, trimmed and in lower case, or null when it isn't one.
 * A domain on its own ("example.com") or after an @ is everyone at it,
 * `*@example.com`. A star anywhere else isn't understood.
 */
export function blockPatternOf(text: string): string | null {
  const typed = text.trim().toLowerCase();
  if (!typed || typed.length > Limits.blockedEmailLengthMax) return null;
  const whole = /^(\*@|@|\*)?([^*@]+)$/.exec(typed);
  if (whole) {
    const [, start, domain] = whole;
    if (!DOMAIN.test(domain)) return null;
    return start === '*' ? `*${domain}` : `*@${domain}`;
  }
  return !typed.includes('*') && Address.safeParse(typed).success ? typed : null;
}

/** Whether [domain] is [of] or one of its subdomains. */
const within = (domain: string, of: string): boolean => domain === of || domain.endsWith(`.${of}`);

/** Whether the entry [pattern] blocks [email], in any case. */
export function blocksEmail(pattern: string, email: string): boolean {
  const to = email.trim().toLowerCase();
  if (!pattern.startsWith('*')) return to === pattern;
  const domain = to.slice(to.lastIndexOf('@') + 1);
  return pattern.startsWith('*@') ? domain === pattern.slice(2) : within(domain, pattern.slice(1));
}

/** Whether [pattern] already blocks everyone that [other] would. */
export function coversPattern(pattern: string, other: string): boolean {
  if (!other.startsWith('*')) return blocksEmail(pattern, other);
  if (!pattern.startsWith('*')) return false;
  if (other.startsWith('*@')) return blocksEmail(pattern, `x${other.slice(1)}`);
  // [other] takes in subdomains, so only an entry that does too covers it.
  return !pattern.startsWith('*@') && within(other.slice(1), pattern.slice(1));
}

/** One of the super admins' entries: what it blocks, who added it, and when. */
export interface BlockedEntry {
  pattern: string;
  by: string | null;
  at: Timestamp | null;
}

/** The entries in config/blockedEmails ([data]), oldest first; anything there that isn't one is left out. */
export function blockedEntriesOf(data: Record<string, unknown> | undefined): BlockedEntry[] {
  const saved = data?.entries;
  if (!Array.isArray(saved)) return [];
  return saved.flatMap((entry: unknown) => {
    const { pattern, by, at } = (entry ?? {}) as { pattern?: unknown; by?: unknown; at?: unknown };
    if (typeof pattern !== 'string' || !pattern) return [];
    return [{ pattern, by: typeof by === 'string' ? by : null, at: at instanceof Timestamp ? at : null }];
  });
}

const listRef = () => db().collection(Collections.config).doc('blockedEmails');

let testAddressesForTests: boolean | null = null;

/** Tests only: turns ALWAYS_BLOCKED on or off, or with null leaves it as it runs. */
export function setTestAddressesBlockedForTests(on: boolean | null): void {
  testAddressesForTests = on;
}

/**
 * Whether ALWAYS_BLOCKED counts here: everywhere but on the emulators, where
 * emails are only logged and every sample person is at example.com.
 */
function blocksTestAddresses(): boolean {
  return testAddressesForTests ?? !(process.env.FIRESTORE_EMULATOR_HOST || process.env.FUNCTIONS_EMULATOR === 'true');
}

/**
 * Whether an address is blocked, for asking about several with one read.
 * Read fresh, so a change works at once. A list that can't be read never
 * stops an email: only the test addresses are blocked then, and it's logged.
 */
export async function readEmailBlocks(): Promise<(email: string) => boolean> {
  let patterns: string[] = [];
  try {
    patterns = blockedEntriesOf((await listRef().get()).data()).map((e) => e.pattern);
  } catch (e) {
    logger.warn('blocked_emails_unread', { error: String(e) });
  }
  if (blocksTestAddresses()) patterns = [...ALWAYS_BLOCKED, ...patterns];
  return (email) => patterns.some((p) => blocksEmail(p, email));
}

/** Whether [email] is blocked: nothing is sent to it. */
export async function isEmailBlocked(email: string): Promise<boolean> {
  return (await readEmailBlocks())(email);
}

/** The refusal when an email someone asked for is to a blocked address. */
export function emailBlocked(): HttpsError {
  return new HttpsError('failed-precondition', 'email-blocked');
}

// ---- The Super Admin Panel's list (ADMIN-21) -----------------------------------

export const BlockEmailInput = z.object({
  pattern: z.string().max(Limits.blockedEmailLengthMax * 2),
  // True once they've been asked about a COMMON_DOMAINS one.
  sure: z.boolean().optional(),
});
export type BlockEmailInput = z.infer<typeof BlockEmailInput>;

export const UnblockEmailInput = z.object({ pattern: z.string().min(1).max(Limits.blockedEmailLengthMax) });

/** The list as the panel gets it: the super admins' entries, newest first, and the ones always there. */
export interface BlockedEmailsView {
  entries: { pattern: string; by: string | null; at: string | null }[];
  always: readonly string[];
}

const viewOf = (entries: BlockedEntry[]): BlockedEmailsView => ({
  entries: entries
    .map((e) => ({ pattern: e.pattern, by: e.by, at: e.at?.toDate().toISOString() ?? null }))
    .reverse(),
  always: ALWAYS_BLOCKED,
});

/** The whole list. */
export async function listBlockedEmails(): Promise<BlockedEmailsView> {
  return viewOf(blockedEntriesOf((await listRef().get()).data()));
}

/**
 * Puts [input.pattern] on the list for [actor], and returns what was put on
 * and the list. Refused: `not-an-address` when it isn't an entry,
 * `already-blocked` when the list blocks all of it already, `common-domain`
 * for everyone at a big email provider unless [input.sure], and `list-full`
 * past Limits.blockedEmailsMax. Entries it takes in (one address, when its
 * whole domain is added) stay, so taking the domain off again leaves them.
 */
export async function blockEmail(
  input: BlockEmailInput,
  actor: string,
): Promise<{ pattern: string; view: BlockedEmailsView }> {
  const pattern = blockPatternOf(input.pattern);
  if (!pattern) throw new HttpsError('failed-precondition', 'not-an-address');
  const entries = await db().runTransaction(async (tx) => {
    const now = blockedEntriesOf((await tx.get(listRef())).data());
    if ([...ALWAYS_BLOCKED, ...now.map((e) => e.pattern)].some((p) => coversPattern(p, pattern))) {
      throw new HttpsError('failed-precondition', 'already-blocked');
    }
    if (input.sure !== true && COMMON_DOMAINS.some((d) => coversPattern(pattern, `*@${d}`))) {
      throw new HttpsError('failed-precondition', 'common-domain');
    }
    if (now.length >= Limits.blockedEmailsMax) throw new HttpsError('failed-precondition', 'list-full');
    const next = [...now, { pattern, by: actor, at: Timestamp.now() }];
    tx.set(listRef(), { entries: next });
    return next;
  });
  return { pattern, view: viewOf(entries) };
}

/** Takes [pattern] off the list. One that isn't there changes nothing. */
export async function unblockEmail(pattern: string): Promise<{ removed: boolean; view: BlockedEmailsView }> {
  return db().runTransaction(async (tx) => {
    const now = blockedEntriesOf((await tx.get(listRef())).data());
    const next = now.filter((e) => e.pattern !== pattern);
    const removed = next.length < now.length;
    if (removed) tx.set(listRef(), { entries: next });
    return { removed, view: viewOf(next) };
  });
}
