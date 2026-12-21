// Admin domain service (SPEC §6.11, ARCH §6.4): the God admin panel's reads
// across every team and user, and config/app, which it owns. Actions on
// teams, accounts, documents, and reports go through those domains'
// services; this only reads their collections. Callers check the
// superAdmin claim.
import { AggregateField, FieldValue, Timestamp, type Query } from 'firebase-admin/firestore';
import type { UserRecord } from 'firebase-admin/auth';
import { HttpsError } from 'firebase-functions/v2/https';
import { randomUUID } from 'node:crypto';
import { likelyPlayTestAccount } from '../accounts/play_test.js';
import { signInMethodsOf } from '../accounts/profile.js';
import { isUsable } from '../invites/service.js';
import { playerStatusOf, relationOf } from '../players/roster.js';
import { auth, db } from '../shared/admin.js';
import { applyDefaultQuota, defaultQuotaMbOf } from '../teams/storage.js';
import {
  Collections,
  devicePlatformValues,
  Limits,
  specialSchemeValues,
  type DevicePlatform,
  type TeamPlan,
} from '../shared/constants.js';
import { hasPlanQuota, planOf, plansOf, type Plans } from '../teams/plans.js';
import { teamMembershipsOf } from '../shared/roles.js';
import { emailsToday } from '../email/budget.js';
import { allTags, taggedIds, tagKey, tagsOf } from './tags.js';
import { killSwitchesOf, switchMarker, type KillSwitches } from './kill_switches.js';
import { placeUseToday } from '../schedule/place_usage.js';
import {
  configFields,
  iso,
  plain,
  prefixEnd,
  TEAM_SORTS_DESC_FIRST,
  teamStatus,
  USER_FILTER,
  type AppConfigInput,
  type AuditSort,
  type TeamSort,
  type TeamStatus,
  type UserFilter,
  type UserSort,
} from './inputs.js';

const DAY_MS = 86_400_000;

/** A page of rows, and where the next one starts (null at the end). */
export interface Page<T> {
  rows: T[];
  nextCursor: string | null;
}

/** The document a page cursor names, for startAfter, or `invalid-argument`. */
async function cursorDoc(collection: string, cursor: string): Promise<FirebaseFirestore.DocumentSnapshot> {
  const snap = await db().collection(collection).doc(cursor).get();
  if (!snap.exists) throw new HttpsError('invalid-argument', 'bad-cursor');
  return snap;
}

/** Fields of each document [ids] names in [collection], by ID, in one getAll; missing ones are left out. */
async function fieldsOf(
  collection: string,
  ids: string[],
  fields: string[],
): Promise<Map<string, FirebaseFirestore.DocumentData>> {
  const unique = [...new Set(ids.filter(Boolean))];
  const out = new Map<string, FirebaseFirestore.DocumentData>();
  if (!unique.length) return out;
  const refs = unique.map((id) => db().collection(collection).doc(id));
  const snaps = await db().getAll(...refs, { fieldMask: fields });
  snaps.forEach((s) => s.exists && out.set(s.id, s.data()!));
  return out;
}

// ---- Dashboard (ADMIN-1) -----------------------------------------------------

export interface DashboardTotals {
  users: number;
  teams: number;
  /** Teams created in the last 7 days. */
  newTeams: number;
  /** Teams with a message in the last 7 days. */
  activeTeams: number;
  /** Messages sent in the last 7 days. */
  messages: number;
  storageBytes: number;
  openReports: number;
  /** Emails that failed in the last 7 days (ADMIN-14, #39). */
  emailProblems: number;
  /** Emails so far today, of the day's budget, and where bulk ones stop (#47). */
  emailsToday: number;
  emailBudget: number;
  emailBulkLimit: number;
  /**
   * Today's address lookups at Google, counted by this server, and place
   * searches as Google counts them (null when it can't be read), each with
   * the day's most (#166). A day here is Google's: midnight Pacific.
   */
  placeLookups: number;
  placeLookupsMax: number;
  placeSearches: number | null;
  placeSearchesMax: number;
  /** Each version of each app people opened in the last 30 days, and how many people (#169). */
  versions: VersionInUse[];
}

/**
 * The platform's totals (ADMIN-1), each a count() or sum() aggregation, so
 * nothing is scanned: about one read per 1,000 entries (ARCH §6.2). "This
 * week" and "active" mean the last 7 days; an active team has had a message
 * in that time. Direct conversations (CHAT-19) are groups too, counted
 * apart and taken off the teams; their messages and storage count. The
 * versions in use (#169) read one profile for each person who opened the
 * app in the last 30 days, its apps alone.
 */
export async function dashboard(now = Date.now(), fetcher: typeof fetch = fetch): Promise<DashboardTotals> {
  const weekAgo = Timestamp.fromMillis(now - 7 * DAY_MS);
  const count = async (q: Query) => (await q.count().get()).data().count;
  const groups = db().collection(Collections.groups);
  const direct = groups.where('kind', '==', 'direct');
  const [users, groupCount, newGroups, activeGroups, chats, newChats, activeChats, messages, openReports, emailProblems, storage, emails, places, versions] =
    await Promise.all([
      count(db().collection(Collections.users)),
      count(groups),
      count(groups.where('createdAt', '>=', weekAgo)),
      count(groups.where('lastMessageAt', '>=', weekAgo)),
      count(direct),
      count(direct.where('createdAt', '>=', weekAgo)),
      count(direct.where('lastMessageAt', '>=', weekAgo)),
      count(db().collection(Collections.messages).where('createdAt', '>=', weekAgo)),
      count(db().collection(Collections.reports).where('status', '==', 'open')),
      count(db().collection(Collections.emailFailures).where('createdAt', '>=', weekAgo)),
      groups.aggregate({ bytes: AggregateField.sum('storageBytes') }).get(),
      emailsToday(new Date(now)),
      placeUseToday(fetcher, new Date(now)),
      versionsInUse(now),
    ]);
  return {
    users,
    teams: groupCount - chats,
    newTeams: newGroups - newChats,
    activeTeams: activeGroups - activeChats,
    messages,
    storageBytes: storage.data().bytes ?? 0,
    openReports,
    emailProblems,
    emailsToday: emails.sent,
    emailBudget: emails.budget,
    emailBulkLimit: emails.bulkLimit,
    placeLookups: places.lookups,
    placeLookupsMax: places.lookupsMax,
    placeSearches: places.searches,
    placeSearchesMax: places.searchesMax,
    versions,
  };
}

// ---- The apps people use (#169) --------------------------------------------

/** An app someone opened: users.app, the latest, or an entry of users.apps. */
export interface AppSeen {
  platform: DevicePlatform;
  /** "1.5.4" */
  version: string;
  /** "661", or blank for a build that has none. */
  build: string;
  /** When, ISO 8601. */
  at: string | null;
}

/** [value] as an app someone opened, or null when it isn't one. */
export function appSeenOf(value: unknown): AppSeen | null {
  if (!value || typeof value !== 'object') return null;
  const v = value as Record<string, unknown>;
  const platform = devicePlatformValues.find((p) => p === v.platform);
  if (!platform || typeof v.version !== 'string' || !v.version) return null;
  return { platform, version: v.version, build: typeof v.build === 'string' ? v.build : '', at: iso(v.at) };
}

/** Each phone or browser in users.apps, the last opened first. The keys, hashes of install IDs, stay behind. */
export function appsOf(value: unknown): AppSeen[] {
  if (!value || typeof value !== 'object') return [];
  const at = (a: AppSeen) => a.at ?? '';
  return Object.values(value as Record<string, unknown>)
    .map(appSeenOf)
    .filter((a): a is AppSeen => a !== null)
    .sort((a, b) => (at(a) < at(b) ? 1 : at(a) > at(b) ? -1 : 0));
}

/** Where a platform falls when sorting by App: as the names read, Android, iOS, then Web. */
const PLATFORM_ORDER: Record<DevicePlatform, number> = { android: 0, ios: 1, web: 2 };

/**
 * An app as it sorts: by platform, then by version and build as numbers
 * ("1.5.10" after "1.5.9"), each part padded to a fixed width so the text
 * sorts the same; null for none.
 */
export function appSortKey(app: Pick<AppSeen, 'platform' | 'version' | 'build'> | null): string | null {
  if (!app) return null;
  const parts = app.version.split('.').map((p) => p.padStart(6, '0'));
  while (parts.length < 4) parts.push('0'.repeat(6));
  return `${PLATFORM_ORDER[app.platform]}${parts.join('')}${app.build.padStart(10, '0')}`;
}

/** One version of one app, and how many people opened it (#169). */
export interface VersionInUse {
  platform: DevicePlatform;
  version: string;
  build: string;
  people: number;
}

/** The Dashboard's Versions in use looks back this many days (#169). */
export const VERSIONS_DAYS = 30;

/** The most people it reads: past this many, those who opened the app last. */
export const VERSIONS_READ_MAX = 5000;

/**
 * How many people opened each version of each app since [since]: each
 * person once for each platform, version and build among their phones and
 * browsers. Android, iOS, then Web, each newest first.
 */
export function countVersions(appsOfEach: unknown[], since: Date): VersionInUse[] {
  const cutoff = since.toISOString();
  const counts = new Map<string, VersionInUse>();
  for (const apps of appsOfEach) {
    const mine = new Set<string>();
    for (const app of appsOf(apps)) {
      const key = `${app.platform} ${app.version} ${app.build}`;
      if (!app.at || app.at < cutoff || mine.has(key)) continue;
      mine.add(key);
      const entry = counts.get(key) ?? { platform: app.platform, version: app.version, build: app.build, people: 0 };
      entry.people += 1;
      counts.set(key, entry);
    }
  }
  return [...counts.values()].sort((a, b) => {
    const platform = PLATFORM_ORDER[a.platform] - PLATFORM_ORDER[b.platform];
    if (platform) return platform;
    const [ka, kb] = [appSortKey(a)!, appSortKey(b)!];
    return ka < kb ? 1 : ka > kb ? -1 : 0;
  });
}

/** The versions in use (#169): one read for each person who opened the app in the last VERSIONS_DAYS days. */
export async function versionsInUse(now: number): Promise<VersionInUse[]> {
  const since = new Date(now - VERSIONS_DAYS * DAY_MS);
  const snap = await db()
    .collection(Collections.users)
    .where('app.at', '>=', Timestamp.fromDate(since))
    .orderBy('app.at', 'desc')
    .limit(VERSIONS_READ_MAX)
    .select('apps')
    .get();
  return countVersions(
    snap.docs.map((d) => d.get('apps')),
    since,
  );
}

// ---- Teams (ADMIN-2, ADMIN-3) ------------------------------------------------

/** One row of the teams table (ADMIN-2). Dates are ISO 8601. */
export interface TeamRow {
  id: string;
  name: string;
  sport: string;
  ownerId: string;
  ownerName: string;
  memberCount: number;
  lastMessageAt: string | null;
  storageBytes: number;
  storageQuotaBytes: number;
  status: TeamStatus;
  createdAt: string | null;
  /** The team's plan (#201): free, pro or premium. */
  plan: TeamPlan;
  /** A super admin's tags on it (#203), A to Z. */
  tags: string[];
  /**
   * The owner's email (#204): their profile's, else their sign-in's, else
   * null. Read only for the rows a page returns (see withOwnerEmails).
   */
  ownerEmail: string | null;
  /**
   * Whether the owner's email looks like one of Google Play's test accounts
   * (#204, likelyPlayTestAccount), as the people list labels them: a label
   * for the panel only, which changes nothing for the team.
   */
  playTest: boolean;
}

/**
 * The most name matches one search reads (ADMIN-2) before sorting them.
 * A prefix search ranges over nameLower, so Firestore returns matches in
 * name order; they're re-sorted by the chosen sort here. A search is one
 * page of the best matches, without a cursor, as in the users search.
 */
export const TEAM_SEARCH_MAX = 500;

/** A sortable value: text lowercased, dates as ISO 8601, null when missing. */
type SortValue = string | number | null;

/**
 * [rows] ordered by [key] in [direction], rows missing it last either
 * way, then by [tie] (always the same way), so a page never shuffles. The
 * admin lists sort this way when Firestore can't (ADMIN-2, ADMIN-4,
 * ADMIN-6): by a name it would have to look up, or by a field some
 * documents lack, which its orderBy leaves out.
 */
export function sortByKey<T>(
  rows: T[],
  key: (row: T) => SortValue,
  direction: 'asc' | 'desc',
  tie: (a: T, b: T) => number,
): T[] {
  const sign = direction === 'asc' ? 1 : -1;
  const compare = (a: SortValue, b: SortValue) => {
    if (a === b) return 0;
    if (a === null) return 1;
    if (b === null) return -1;
    return (typeof a === 'number' && typeof b === 'number' ? a - b : String(a).localeCompare(String(b))) * sign;
  };
  return [...rows].sort((a, b) => compare(key(a), key(b)) || tie(a, b));
}

/** Text as it sorts: trimmed, lowercased, and null when blank. */
const textKey = (text: string | null | undefined) => text?.trim().toLowerCase() || null;

/**
 * The most teams a list sorted by anything but created reads (ADMIN-2):
 * they're sorted here, past this many the newest.
 */
export const TEAM_SORT_MAX = 2000;

/**
 * Where a status falls when sorting by it, A to Z as the panel names them
 * (#203): Active, Archived (hidden, the panel's own archive), Read-only (an
 * owner's archive, TEAM-9), then Suspended.
 */
const TEAM_STATUS_ORDER: Record<string, number> = { active: 0, hidden: 1, archived: 2, suspended: 3 };

/** Where a plan falls when sorting by it (#204): Free, Pro, then Premium. */
const TEAM_PLAN_ORDER: Record<TeamPlan, number> = { free: 0, pro: 1, premium: 2 };

/** Tags as they sort (#203): lowercased and joined, null for none, so untagged come last. */
const tagsKey = (tags: readonly string[]): string | null => (tags.length ? tags.map(tagKey).join(', ') : null);

/** Orders [rows] by [sort] (see sortByKey); ties by name, then id. */
export function sortTeamRows(rows: TeamRow[], sort: TeamSort, direction: 'asc' | 'desc'): TeamRow[] {
  const key = (t: TeamRow): SortValue => {
    switch (sort) {
      case 'created':
        return t.createdAt;
      case 'name':
        return textKey(t.name);
      case 'sport':
        return textKey(t.sport);
      case 'owner':
        return textKey(t.ownerName);
      case 'members':
        return t.memberCount;
      case 'activity':
        return t.lastMessageAt;
      case 'storage':
        return t.storageBytes;
      case 'status':
        return TEAM_STATUS_ORDER[t.status] ?? 4;
      case 'tags':
        return tagsKey(t.tags);
      case 'plan':
        return TEAM_PLAN_ORDER[t.plan] ?? 0;
    }
  };
  return sortByKey(rows, key, direction, (a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()) || a.id.localeCompare(b.id));
}

/**
 * A page of teams (ADMIN-2), optionally only Active, Archived, Read-only or
 * Suspended ones, sorted by any column either way (newest first by
 * default; owner's request 2026-11-14). Newest first pages straight from
 * Firestore (groups.status and createdAt are indexed); any other order
 * reads every team the filter matches (up to TEAM_SORT_MAX, the newest),
 * sorts them here, and pages by position, the cursor being the next row's.
 * A search matches the start of the name and returns the best [limit]
 * matches in the chosen sort and status, without paging. A tag (#203)
 * lists the teams that have it, with the search and status as well, sorted
 * here and paged by position. Each row has its tags.
 */
export async function listTeams(input: {
  query?: string;
  sort: TeamSort;
  direction?: 'asc' | 'desc';
  status?: TeamStatus;
  tag?: string;
  cursor?: string;
  limit: number;
}): Promise<Page<TeamRow>> {
  const groups = db().collection(Collections.groups);
  const direction = input.direction ?? (TEAM_SORTS_DESC_FIRST.has(input.sort) ? 'desc' : 'asc');
  // Direct conversations (CHAT-19) aren't teams.
  const teamsOf = (docs: FirebaseFirestore.DocumentSnapshot[]) => docs.filter((d) => d.exists && d.get('kind') !== 'direct');
  // Every tagged team's tags: only tagged teams have a document, so it's a short read.
  const tags = await allTags('team');
  if (input.tag) {
    const ids = await taggedIds('team', input.tag);
    const docs = ids.length ? await db().getAll(...ids.map((id) => groups.doc(id))) : [];
    const found = teamsOf(docs).filter(
      (d) =>
        (!input.status || teamStatus(d.data()!) === input.status) &&
        (!input.query || nameKeyOf(d).startsWith(input.query)),
    );
    const rows = sortTeamRows(teamRows(found, tags, await ownersOf(found)), input.sort, direction);
    return withOwnerEmails(pageAt(rows, positionOf(input.cursor), input.limit));
  }
  if (input.query) {
    const snap = await groups
      .where('nameLower', '>=', input.query)
      .where('nameLower', '<', prefixEnd(input.query))
      .orderBy('nameLower')
      .limit(TEAM_SEARCH_MAX)
      .get();
    // Teams made before groups.status existed are read by their dates.
    const found = teamsOf(snap.docs).filter((d) => !input.status || teamStatus(d.data()!) === input.status);
    const rows = sortTeamRows(teamRows(found, tags, await ownersOf(found)), input.sort, direction);
    return withOwnerEmails({ rows: rows.slice(0, input.limit), nextCursor: null });
  }
  const filtered: Query = input.status ? groups.where('status', '==', input.status) : groups;
  if (input.sort === 'created' && direction === 'desc') {
    let query = filtered.orderBy('createdAt', 'desc').limit(input.limit);
    if (input.cursor) query = query.startAfter(await cursorDoc(Collections.groups, input.cursor));
    const snap = await query.get();
    // A page may come back short of direct conversations, and the cursor
    // still goes on from the last one read.
    const nextCursor = snap.size === input.limit ? snap.docs[snap.size - 1].id : null;
    const found = teamsOf(snap.docs);
    return withOwnerEmails({ rows: teamRows(found, tags, await ownersOf(found)), nextCursor });
  }
  const start = positionOf(input.cursor);
  const every = await filtered.orderBy('createdAt', 'desc').limit(TEAM_SORT_MAX).get();
  const found = teamsOf(every.docs);
  const rows = sortTeamRows(teamRows(found, tags, await ownersOf(found)), input.sort, direction);
  return withOwnerEmails(pageAt(rows, start, input.limit));
}

/**
 * [page] with each row's owner's email and Play test label (#204). Read
 * here, for the page's rows alone, not for every team a sort reads: the
 * profiles' emails, then Auth's for owners whose profile has none.
 */
async function withOwnerEmails(page: Page<TeamRow>): Promise<Page<TeamRow>> {
  const emails = await emailsOf(page.rows.map((r) => r.ownerId));
  return {
    ...page,
    rows: page.rows.map((r) => {
      const ownerEmail = emails.get(r.ownerId) ?? null;
      return { ...r, ownerEmail, playTest: likelyPlayTeam(r.id, r.ownerId, ownerEmail) };
    }),
  };
}

/**
 * The App Review demo account's uid when it was made fresh (SPEC §10,
 * tools/seed/demo-data.ts), and the prefix of every document its seed
 * writes, its teams' among them.
 */
const DEMO_UID = 'demo-appreview';
const DEMO_PREFIX = 'demo-';

/**
 * Whether a team looks like one Google Play's checks made (#204): its
 * owner's email looks like a Play test account. The App Review demo
 * account's teams never are, whatever its address.
 */
export function likelyPlayTeam(groupId: string, ownerId: string, ownerEmail: string | null): boolean {
  if (ownerId === DEMO_UID || groupId.startsWith(DEMO_PREFIX)) return false;
  return likelyPlayTestAccount(ownerEmail);
}

/**
 * Each of [uids]' email, by uid (#203, #204): the email on their profile,
 * else their sign-in's. Missing for someone with neither.
 */
async function emailsOf(uids: readonly string[]): Promise<Map<string, string>> {
  const ids = [...new Set(uids.filter(Boolean))];
  const out = new Map<string, string>();
  if (!ids.length) return out;
  const profiles = await fieldsOf(Collections.users, ids, ['email']);
  for (const [uid, p] of profiles) if (typeof p.email === 'string' && p.email) out.set(uid, p.email);
  const signIns = await authUsers(ids.filter((uid) => !out.has(uid)));
  for (const [uid, u] of signIns) if (u.email) out.set(uid, u.email);
  return out;
}

/** A team's name as a search matches it: lowercased. */
function nameKeyOf(d: FirebaseFirestore.DocumentSnapshot): string {
  return String(d.get('nameLower') ?? String(d.get('name') ?? '').toLowerCase());
}

/** The most teams the special edition list shows (#200). */
const SPECIAL_TEAMS_MAX = 200;

/**
 * The teams with a special edition color scheme on (#200), by name: each
 * with its id, name, the scheme, and when it was turned on (ISO 8601). Up
 * to SPECIAL_TEAMS_MAX; a super admin turns these on one team at a time.
 */
export async function listSpecialTeams(): Promise<{ id: string; name: string; scheme: string; since: string | null }[]> {
  const snap = await db()
    .collection(Collections.groups)
    .where('specialScheme.scheme', 'in', [...specialSchemeValues])
    .limit(SPECIAL_TEAMS_MAX)
    .get();
  return snap.docs
    .filter((d) => d.get('kind') !== 'direct')
    .map((d) => ({
      id: d.id,
      name: String(d.get('name') ?? ''),
      scheme: String(d.get('specialScheme.scheme')),
      since: iso(d.get('specialScheme.since')),
    }))
    .sort((a, b) => a.name.localeCompare(b.name));
}

/** A sorted list's cursor: the position of its next row; none is the start. */
function positionOf(cursor: string | undefined): number {
  const start = cursor === undefined ? 0 : Number(cursor);
  if (!Number.isSafeInteger(start) || start < 0) throw new HttpsError('invalid-argument', 'bad-cursor');
  return start;
}

/** The [limit] rows from [start], with the next page's position while there's more. */
function pageAt<T>(rows: T[], start: number, limit: number): Page<T> {
  const end = start + limit;
  return { rows: rows.slice(start, end), nextCursor: end < rows.length ? String(end) : null };
}

/** The owners' memberships of [found], by membership ID, for their names. */
function ownersOf(found: FirebaseFirestore.DocumentSnapshot[]): Promise<Map<string, FirebaseFirestore.DocumentData>> {
  return fieldsOf(
    Collections.groupMembers,
    found.filter((d) => d.get('ownerId')).map((d) => `${d.id}_${d.get('ownerId')}`),
    ['displayName'],
  );
}

/** Each team's row, with its owner's name from their membership, and its tags (#203). */
function teamRows(
  found: FirebaseFirestore.DocumentSnapshot[],
  tags: Map<string, string[]>,
  owners: Map<string, FirebaseFirestore.DocumentData>,
): TeamRow[] {
  return found.map((d): TeamRow => {
    const t = d.data()!;
    const ownerId = String(t.ownerId ?? '');
    return {
      id: d.id,
      name: String(t.name ?? ''),
      sport: String(t.sport ?? ''),
      ownerId,
      ownerName: String(owners.get(`${d.id}_${ownerId}`)?.displayName ?? ''),
      memberCount: Number(t.memberCount ?? 0),
      lastMessageAt: iso(t.lastMessageAt),
      storageBytes: Number(t.storageBytes ?? 0),
      storageQuotaBytes: Number(t.storageQuotaBytes ?? Limits.defaultStorageQuotaMb * 1024 * 1024),
      status: teamStatus(t),
      createdAt: iso(t.createdAt),
      plan: planOf(t),
      tags: tags.get(d.id) ?? [],
      // Filled in for the page's rows by withOwnerEmails (#204).
      ownerEmail: null,
      playTest: false,
    };
  });
}

/**
 * The owner of each of [groupIds] and their email (#203), for copying the
 * owners' emails of the teams picked in the list: the email on their
 * profile, else their sign-in's, else null. Teams that are gone, and
 * direct conversations, are left out.
 */
export async function ownerEmails(
  groupIds: readonly string[],
): Promise<{ groupId: string; name: string; ownerName: string; email: string | null }[]> {
  const ids = [...new Set(groupIds)];
  const teams = (await db().getAll(...ids.map((id) => db().collection(Collections.groups).doc(id)))).filter(
    (d) => d.exists && d.get('kind') !== 'direct',
  );
  const ownerIds = teams.map((d) => String(d.get('ownerId') ?? '')).filter(Boolean);
  const [profiles, owners, emails] = await Promise.all([
    fieldsOf(Collections.users, ownerIds, ['displayName']),
    ownersOf(teams),
    emailsOf(ownerIds),
  ]);
  return teams.map((d) => {
    const ownerId = String(d.get('ownerId') ?? '');
    return {
      groupId: d.id,
      name: String(d.get('name') ?? ''),
      ownerName: String(owners.get(`${d.id}_${ownerId}`)?.displayName ?? profiles.get(ownerId)?.displayName ?? ''),
      email: emails.get(ownerId) ?? null,
    };
  });
}

/** How many of a team's latest messages its detail page reads for review (ADMIN-3 Content). */
export const RECENT_MESSAGES_MAX = 20;

/**
 * Everything the team detail page shows (ADMIN-3): the team, its owner's
 * name, its people with roles (up to Limits.membersPerGroupMax), its
 * players (active and pending) and player links, its usable invites, its
 * recent messages, and how many events, documents, and polls it has.
 * Dates are ISO 8601.
 */
export async function getTeam(groupId: string) {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  // A direct conversation (CHAT-19) is only its two people's.
  if (!group.exists || group.get('kind') === 'direct') throw new HttpsError('not-found', 'No such team.');
  const byTeam = (collection: string) => db().collection(collection).where('groupId', '==', groupId);
  const [members, players, guardians, invites, events, documents, polls, messages] = await Promise.all([
    byTeam(Collections.groupMembers).limit(Limits.membersPerGroupMax).get(),
    byTeam(Collections.players).limit(Limits.playersPerGroupMax).get(),
    // Up to 4 guardians and one 'self' link per player (PLAYER-3).
    byTeam(Collections.playerGuardians).limit(Limits.playersPerGroupMax * (Limits.guardiansPerPlayerMax + 1)).get(),
    byTeam(Collections.invites).where('revokedAt', '==', null).limit(Limits.queryLimitMax).get(),
    byTeam(Collections.events).count().get(),
    byTeam(Collections.groupDocuments).count().get(),
    byTeam(Collections.polls).count().get(),
    byTeam(Collections.messages).orderBy('createdAt', 'desc').limit(RECENT_MESSAGES_MAX).get(),
  ]);
  const ownerId = String(group.get('ownerId') ?? '');
  const [owner, tags] = await Promise.all([
    ownerId ? ownerEmails([groupId]).then((rows) => rows[0]) : Promise.resolve(undefined),
    tagsOf('team', groupId),
  ]);
  return {
    team: { id: group.id, ...(plain(group.data()) as object), status: teamStatus(group.data()!) },
    ownerName: String(members.docs.find((d) => d.get('uid') === ownerId)?.get('displayName') ?? ''),
    // Where to reach the owner (#203): their profile's email, else their sign-in's.
    ownerEmail: owner?.email ?? null,
    // A super admin's tags on the team (#203).
    tags,
    members: members.docs.map((d) => ({
      uid: d.get('uid') as string,
      role: d.get('role') as string,
      displayName: String(d.get('displayName') ?? ''),
      photoPath: (d.get('photoPath') as string | null | undefined) ?? null,
      title: (d.get('title') as string | null | undefined) ?? null,
      playerSummary: (d.get('playerSummary') as string | null | undefined) ?? null,
      pending: d.get('pending') === true,
      joinedAt: iso(d.get('joinedAt')),
    })),
    players: players.docs.map((d) => ({
      id: d.id,
      displayName: String(d.get('displayName') ?? ''),
      jerseyNumber: (d.get('jerseyNumber') as string | null | undefined) ?? null,
      position: (d.get('position') as string | null | undefined) ?? null,
      status: playerStatusOf(d.data()),
    })),
    guardians: guardians.docs.map((d) => ({
      playerId: d.get('playerId') as string,
      uid: d.get('uid') as string,
      via: (d.get('via') as string | undefined) ?? null,
      relation: relationOf(d.data()),
    })),
    invites: invites.docs
      .filter((d) => isUsable(d.data()))
      .map((d) => ({
        code: d.id,
        type: d.get('type') as string,
        email: (d.get('email') as string | null | undefined) ?? null,
        createdBy: (d.get('createdBy') as string | undefined) ?? null,
        expiresAt: iso(d.get('expiresAt')),
        maxUses: (d.get('maxUses') as number | null | undefined) ?? null,
        useCount: Number(d.get('useCount') ?? 0),
        createdAt: iso(d.get('createdAt')),
      })),
    // ADMIN-3 Content: the latest messages to review, newest first, each
    // deletable (deleteMessage, audited). Deleted and system messages are
    // left out, so a page can hold fewer than RECENT_MESSAGES_MAX.
    recentMessages: messages.docs
      .filter((d) => d.get('deletedAt') == null && d.get('type') !== 'system')
      .map((d) => ({
        id: d.id,
        authorId: String(d.get('authorId') ?? ''),
        authorName: String(d.get('authorName') ?? ''),
        text: String(d.get('text') ?? '').slice(0, 500),
        photoCount: ((d.get('attachments') as unknown[] | undefined) ?? []).length,
        createdAt: iso(d.get('createdAt')),
      })),
    counts: {
      events: events.data().count,
      documents: documents.data().count,
      polls: polls.data().count,
    },
  };
}

// ---- Users (ADMIN-4) ---------------------------------------------------------

/** One row of the users list (ADMIN-4). Dates are ISO 8601. */
export interface UserRow {
  uid: string;
  displayName: string;
  email: string | null;
  photoPath: string | null;
  status: string;
  superAdmin: boolean;
  disabled: boolean;
  createdAt: string | null;
  lastActiveAt: string | null;
  /** The app they opened last (#169), or null before any has said. */
  app: AppSeen | null;
  /** A super admin's tags on them (#203), A to Z. */
  tags: string[];
  /**
   * How they sign in (#204): password, google.com, apple.com, emailLink,
   * as their page lists them; for the people list's Signs in with column.
   */
  signInMethods: string[];
}

/** Firebase Auth's record for each of [uids] (100 per call), by uid. */
async function authUsers(uids: string[]): Promise<Map<string, UserRecord>> {
  const out = new Map<string, UserRecord>();
  for (let i = 0; i < uids.length; i += 100) {
    const result = await auth().getUsers(uids.slice(i, i + 100).map((uid) => ({ uid })));
    result.users.forEach((u) => out.set(u.uid, u));
  }
  return out;
}

/** When the person last used the app: their last token refresh or sign-in, else the profile's lastActiveAt. */
function lastActive(user: UserRecord | undefined, profile: FirebaseFirestore.DocumentData) {
  const when = user?.metadata.lastRefreshTime ?? user?.metadata.lastSignInTime;
  return when ? new Date(when).toISOString() : iso(profile.lastActiveAt);
}

function userRow(
  uid: string,
  p: FirebaseFirestore.DocumentData,
  user: UserRecord | undefined,
  tags: string[] = [],
): UserRow {
  return {
    uid,
    displayName: String(p.displayName ?? user?.displayName ?? ''),
    email: (p.email as string | null | undefined) ?? user?.email ?? null,
    photoPath: (p.photoPath as string | null | undefined) ?? null,
    status: String(p.status ?? 'active'),
    // The claim is what rules and Functions check; users.superAdmin follows it.
    superAdmin: user ? user.customClaims?.superAdmin === true : p.superAdmin === true,
    disabled: user?.disabled ?? p.status === 'disabled',
    createdAt: iso(p.createdAt) ?? (user ? new Date(user.metadata.creationTime).toISOString() : null),
    lastActiveAt: lastActive(user, p),
    app: appSeenOf(p.app),
    tags,
    // From Auth when there's a record; else what the profile last kept.
    signInMethods: user
      ? signInMethodsOf(user.providerData.map((d) => d.providerId))
      : ((p.signInMethods as string[] | undefined) ?? []),
  };
}

/**
 * The most people a sorted users list reads (ADMIN-4). Sorting by a column
 * other than Joined happens here, over everyone the filter matches, since
 * last active comes from Auth and Firestore drops documents missing the
 * field it orders by; past this many, it sorts the newest who joined.
 */
export const USER_SORT_MAX = 2000;

/** Where a status falls when sorting by it: Active, Added, then Disabled, as they read. */
const STATUS_ORDER: Record<string, number> = { active: 0, provisioned: 1, disabled: 2 };

/** Orders [rows] by [sort] (see sortByKey); ties by name, then uid. */
export function sortUserRows(rows: UserRow[], sort: UserSort, direction: 'asc' | 'desc'): UserRow[] {
  const key = (row: UserRow): SortValue => {
    switch (sort) {
      case 'name':
        return textKey(row.displayName);
      case 'email':
        return textKey(row.email);
      case 'status':
        return STATUS_ORDER[row.status] ?? 3;
      case 'joined':
        return row.createdAt;
      case 'lastActive':
        return row.lastActiveAt;
      case 'app':
        return appSortKey(row.app);
      case 'tags':
        return tagsKey(row.tags);
    }
  };
  return sortByKey(
    rows,
    key,
    direction,
    (a, b) => a.displayName.toLowerCase().localeCompare(b.displayName.toLowerCase()) || a.uid.localeCompare(b.uid),
  );
}

/**
 * A page of people (ADMIN-4), optionally filtered by Added, Active,
 * Disabled, Super admin, or the app they opened last (#169), and sorted by
 * any column either way (newest joined first by default). A search matches the start of the name or the
 * email and returns up to [limit] matches, sorted the same way, without
 * paging (ARCH §6.2 admin search). Newest joined first pages straight from
 * Firestore; any other order sorts everyone the filter matches (up to
 * USER_SORT_MAX) and pages by position, the cursor being the next row's.
 * A tag (#203) lists the people who have it, with the search and filter
 * as well, sorted here and paged by position. Each row has its tags.
 */
export async function listUsers(input: {
  query?: string;
  filter?: UserFilter;
  sort?: UserSort;
  direction?: 'asc' | 'desc';
  tag?: string;
  cursor?: string;
  limit: number;
}): Promise<Page<UserRow>> {
  const sort = input.sort ?? 'joined';
  const direction = input.direction ?? (sort === 'joined' || sort === 'lastActive' ? 'desc' : 'asc');
  let base: Query = db().collection(Collections.users);
  if (input.filter) {
    const [field, value] = USER_FILTER[input.filter];
    base = base.where(field, '==', value);
  }
  // Every tagged person's tags: only tagged people have a document.
  const tags = await allTags('user');
  const rowsOf = async (docs: FirebaseFirestore.DocumentSnapshot[]) => {
    const users = await authUsers(docs.map((d) => d.id));
    return docs.map((d) => userRow(d.id, d.data()!, users.get(d.id), tags.get(d.id)));
  };
  if (input.tag) {
    const ids = await taggedIds('user', input.tag);
    const docs = ids.length ? await db().getAll(...ids.map((id) => db().collection(Collections.users).doc(id))) : [];
    const [field, value] = input.filter ? USER_FILTER[input.filter] : [];
    const q = input.query;
    const found = docs.filter(
      (d) =>
        d.exists &&
        (field === undefined || d.get(field) === value) &&
        (!q ||
          String(d.get('displayNameLower') ?? '').startsWith(q) ||
          String(d.get('emailLower') ?? '').startsWith(q)),
    );
    return pageAt(sortUserRows(await rowsOf(found), sort, direction), positionOf(input.cursor), input.limit);
  }
  if (input.query) {
    const prefix = (field: string) =>
      base.where(field, '>=', input.query).where(field, '<', prefixEnd(input.query!)).orderBy(field).limit(input.limit).get();
    const [byName, byEmail] = await Promise.all([prefix('displayNameLower'), prefix('emailLower')]);
    const unique = new Map([...byName.docs, ...byEmail.docs].map((d) => [d.id, d]));
    const rows = sortUserRows(await rowsOf([...unique.values()]), sort, direction);
    return { rows: rows.slice(0, input.limit), nextCursor: null };
  }
  if (sort === 'joined' && direction === 'desc') {
    let query = base.orderBy('createdAt', 'desc').limit(input.limit);
    if (input.cursor) query = query.startAfter(await cursorDoc(Collections.users, input.cursor));
    const snap = await query.get();
    const nextCursor = snap.size === input.limit ? snap.docs[snap.size - 1].id : null;
    return { rows: await rowsOf(snap.docs), nextCursor };
  }
  const start = positionOf(input.cursor);
  const everyone = await base.orderBy('createdAt', 'desc').limit(USER_SORT_MAX).get();
  return pageAt(sortUserRows(await rowsOf(everyone.docs), sort, direction), start, input.limit);
}

/**
 * One person in full (ADMIN-4): the list row plus how they sign in, whether
 * their email is verified, their teams with roles, and each phone or
 * browser they've opened the app on (#169).
 */
export async function getUser(uid: string) {
  const [profile, user] = await Promise.all([
    db().collection(Collections.users).doc(uid).get(),
    auth()
      .getUser(uid)
      .catch((e: { code?: string }) => {
        if (e.code === 'auth/user-not-found') return undefined;
        throw e;
      }),
  ]);
  if (!profile.exists && !user) throw new HttpsError('not-found', 'No such user.');
  const p = profile.data() ?? {};
  // Teams only: their direct conversations are theirs alone (CHAT-19).
  const memberships = await teamMembershipsOf(uid).limit(Limits.groupsPerUserMax).get();
  const groups = await fieldsOf(
    Collections.groups,
    memberships.docs.map((m) => m.get('groupId') as string),
    ['name', 'archivedAt', 'suspendedAt', 'hiddenAt'],
  );
  return {
    ...userRow(uid, p, user, await tagsOf('user', uid)),
    emailVerified: user?.emailVerified ?? false,
    teams: memberships.docs.map((m) => {
      const groupId = m.get('groupId') as string;
      const group = groups.get(groupId);
      return {
        groupId,
        name: String(group?.name ?? ''),
        status: group ? teamStatus(group) : 'active',
        role: m.get('role') as string,
        pending: m.get('pending') === true,
        joinedAt: iso(m.get('joinedAt')),
      };
    }),
    apps: appsOf(p.apps),
  };
}

// ---- Audit log (ADMIN-6) -----------------------------------------------------

/** One audit log entry as the sorted list sends it. Dates are ISO 8601. */
export interface AuditRow {
  id: string;
  actorId: string;
  /** Who did it, from their profile, for sorting by Who; blank once they're gone. */
  actorName: string;
  action: string;
  groupId: string | null;
  targetType: string;
  targetId: string;
  before: unknown;
  after: unknown;
  createdAt: string | null;
}

/**
 * The most entries a sorted audit log reads (ADMIN-6): the newest the
 * filters match. Newest first, the app reads auditLogs itself and pages
 * through all of them.
 */
export const AUDIT_SORT_MAX = 2000;

/**
 * Orders [rows] by [sort] (see sortByKey): Who by the person's name, else
 * their uid, as the log shows them; ties newest first, then by id.
 */
export function sortAuditRows(rows: AuditRow[], sort: AuditSort, direction: 'asc' | 'desc'): AuditRow[] {
  const key = (e: AuditRow): SortValue => {
    switch (sort) {
      case 'when':
        return e.createdAt;
      case 'who':
        return textKey(e.actorName) ?? textKey(e.actorId);
      case 'action':
        return textKey(e.action);
      case 'team':
        return textKey(e.groupId);
      case 'target':
        return textKey(`${e.targetType} ${e.targetId}`);
    }
  };
  return sortByKey(rows, key, direction, (a, b) => (b.createdAt ?? '').localeCompare(a.createdAt ?? '') || a.id.localeCompare(b.id));
}

/**
 * A page of the audit log sorted by any column either way (ADMIN-6, owner's
 * request 2026-11-14): the newest AUDIT_SORT_MAX entries matching the same
 * filters as the app's own read (each combination indexed, newest first),
 * sorted here and paged by position, the cursor being the next row's.
 */
export async function listAudit(input: {
  actorId?: string;
  action?: string;
  groupId?: string;
  from?: string;
  until?: string;
  sort: AuditSort;
  direction?: 'asc' | 'desc';
  cursor?: string;
  limit: number;
}): Promise<Page<AuditRow>> {
  const direction = input.direction ?? (input.sort === 'when' ? 'desc' : 'asc');
  const start = positionOf(input.cursor);
  let query: Query = db().collection(Collections.auditLogs);
  if (input.actorId) query = query.where('actorId', '==', input.actorId);
  if (input.action) query = query.where('action', '==', input.action);
  if (input.groupId) query = query.where('groupId', '==', input.groupId);
  if (input.from) query = query.where('createdAt', '>=', Timestamp.fromDate(new Date(input.from)));
  if (input.until) query = query.where('createdAt', '<', Timestamp.fromDate(new Date(input.until)));
  const snap = await query.orderBy('createdAt', 'desc').limit(AUDIT_SORT_MAX).get();
  const actors = [...new Set(snap.docs.map((d) => String(d.get('actorId') ?? '')).filter(Boolean))];
  const names = await fieldsOf(Collections.users, actors, ['displayName']);
  const rows = snap.docs.map((d): AuditRow => {
    const e = d.data();
    const actorId = String(e.actorId ?? '');
    return {
      id: d.id,
      actorId,
      actorName: String(names.get(actorId)?.displayName ?? ''),
      action: String(e.action ?? ''),
      groupId: typeof e.groupId === 'string' ? e.groupId : null,
      targetType: String(e.targetType ?? ''),
      targetId: String(e.targetId ?? ''),
      before: plain(e.before ?? null),
      after: plain(e.after ?? null),
      createdAt: iso(e.createdAt),
    };
  });
  return pageAt(sortAuditRows(rows, input.sort, direction), start, input.limit);
}

/** How long one super-admin change may hold the lock before it's treated as abandoned. */
export const SUPER_ADMIN_LOCK_MS = 30_000;
/** How long to keep trying for the lock before giving up with `aborted`. */
const LOCK_WAIT_MS = 10_000;

/**
 * Runs [fn] while holding config/superAdmins' lock, so changes that can
 * take away the last super admin (revoking, disabling, deleting) happen
 * one at a time (ADMIN-4): each sees the others' Auth changes before its
 * own check. A lock left by a crashed call lapses after
 * SUPER_ADMIN_LOCK_MS. Busy for longer than LOCK_WAIT_MS is `aborted`.
 */
export async function withSuperAdminLock<T>(holder: string, fn: () => Promise<T>): Promise<T> {
  const ref = db().collection(Collections.config).doc('superAdmins');
  const token = randomUUID();
  const giveUpAt = Date.now() + LOCK_WAIT_MS;
  for (;;) {
    const taken = await db().runTransaction(async (tx) => {
      const until = (await tx.get(ref)).get('lockedUntil') as Timestamp | null | undefined;
      if (until && until.toMillis() > Date.now()) return false;
      tx.set(ref, {
        lockToken: token,
        lockedBy: holder,
        lockedUntil: Timestamp.fromMillis(Date.now() + SUPER_ADMIN_LOCK_MS),
      });
      return true;
    });
    if (taken) break;
    if (Date.now() > giveUpAt) throw new HttpsError('aborted', 'busy');
    await new Promise((r) => setTimeout(r, 50 + Math.random() * 100));
  }
  try {
    return await fn();
  } finally {
    await db().runTransaction(async (tx) => {
      if ((await tx.get(ref)).get('lockToken') === token) tx.update(ref, { lockToken: null, lockedUntil: null });
    });
  }
}

/**
 * Checks the caller still holds the superAdmin claim in Auth and isn't
 * disabled, as their ID token may be up to an hour old (a revoked super
 * admin's token keeps the claim until it expires): `permission-denied`
 * otherwise. Then marks their profile as a super admin's, so super admins
 * made before users.superAdmin existed (tools/seed/set-super-admin.ts) are
 * counted and listed too.
 */
export async function requireCurrentSuperAdmin(uid: string): Promise<void> {
  const user = await auth()
    .getUser(uid)
    .catch(() => undefined);
  if (user?.customClaims?.superAdmin !== true || user.disabled) {
    throw new HttpsError('permission-denied', 'Super admins only.');
  }
  await db()
    .collection(Collections.users)
    .doc(uid)
    .update({ superAdmin: true })
    .catch((e: { code?: number }) => {
      if (e.code !== 5) throw e; // 5 = NOT_FOUND
    });
}

/**
 * Whether revoking, disabling, or deleting [uid] would leave no super
 * admin who can sign in (ADMIN-4). Only people who hold the claim in Auth
 * now and aren't disabled count; users.superAdmin only finds the
 * candidates, so a stale flag can't stand in for one. Call it inside
 * withSuperAdminLock, after requireCurrentSuperAdmin.
 */
export async function wouldLeaveNoSuperAdmin(uid: string): Promise<boolean> {
  const flagged = await db()
    .collection(Collections.users)
    .where('superAdmin', '==', true)
    .select()
    .limit(Limits.queryLimitMax)
    .get();
  const others = flagged.docs.map((d) => d.id).filter((id) => id !== uid);
  const users = await authUsers(others);
  return !others.some((id) => {
    const user = users.get(id);
    return user?.customClaims?.superAdmin === true && !user.disabled;
  });
}

// ---- Reports (ADMIN-5) -------------------------------------------------------

/** One report in the super-admin queue (ADMIN-5). Dates are ISO 8601. */
export interface ReportRow {
  id: string;
  groupId: string;
  groupName: string;
  /**
   * Reported in a direct conversation (CHAT-19), not a team: there's no
   * team to remove anyone from or suspend, and groupName is empty.
   */
  direct: boolean;
  targetType: string;
  targetId: string;
  reason: string;
  details: string | null;
  /** What was reported, copied when it was reported: the message text or the document's name. */
  excerpt: string;
  subjectId: string;
  subjectName: string;
  reporterId: string;
  reporterName: string;
  status: string;
  resolution: string | null;
  note: string | null;
  resolvedBy: string | null;
  createdAt: string | null;
  resolvedAt: string | null;
}

/** A page of reports from every team with one status, newest first (ADMIN-5). */
export async function listReports(input: {
  status: string;
  cursor?: string;
  limit: number;
}): Promise<Page<ReportRow>> {
  let query = db()
    .collection(Collections.reports)
    .where('status', '==', input.status)
    .orderBy('createdAt', 'desc')
    .limit(input.limit);
  if (input.cursor) query = query.startAfter(await cursorDoc(Collections.reports, input.cursor));
  const snap = await query.get();
  const [groups, reporters] = await Promise.all([
    fieldsOf(Collections.groups, snap.docs.map((d) => d.get('groupId') as string), ['name', 'kind']),
    fieldsOf(Collections.users, snap.docs.map((d) => d.get('reporterId') as string), ['displayName']),
  ]);
  const rows = snap.docs.map((d): ReportRow => {
    const r = d.data();
    return {
      id: d.id,
      groupId: String(r.groupId ?? ''),
      groupName: String(groups.get(r.groupId)?.name ?? ''),
      direct: groups.get(r.groupId)?.kind === 'direct',
      targetType: String(r.targetType ?? ''),
      targetId: String(r.targetId ?? ''),
      reason: String(r.reason ?? ''),
      details: (r.details as string | null | undefined) ?? null,
      excerpt: String(r.excerpt ?? ''),
      subjectId: String(r.subjectId ?? ''),
      subjectName: String(r.subjectName ?? ''),
      reporterId: String(r.reporterId ?? ''),
      reporterName: String(reporters.get(r.reporterId)?.displayName ?? ''),
      status: String(r.status ?? ''),
      resolution: (r.resolution as string | null | undefined) ?? null,
      note: (r.note as string | null | undefined) ?? null,
      resolvedBy: (r.resolvedBy as string | null | undefined) ?? null,
      createdAt: iso(r.createdAt),
      resolvedAt: iso(r.resolvedAt),
    };
  });
  return { rows, nextCursor: snap.size === input.limit ? snap.docs[snap.size - 1].id : null };
}

// ---- Platform settings (ADMIN-7) ---------------------------------------------

/** The fields of config/app the admin panel edits, for the audit log's before and after. */
const CONFIG_KEYS = [
  'allowUserGroupCreation',
  'maxGroupsCreatedPerUserPerDay',
  'defaultStorageQuotaMb',
  'maxUploadMb',
  'supportEmail',
  'emailAdminAlerts',
  'emailsPerDay',
  'defaultScheme',
  'websiteScheme',
  'announcementBanner',
] as const;

/**
 * Saves the platform settings (ADMIN-7) to config/app, which every
 * signed-in app reads (the announcement banner) and createGroup enforces
 * (who may create teams, how many a day). The storage limit is every
 * team's that doesn't have its own or its plan's (#205), so saving puts
 * those teams on it (applyDefaultQuota). Other fields (maxImageMb) are kept. Returns the
 * edited fields before and after, as plain JSON, and how many teams' limits
 * changed.
 */
export async function updateConfig(input: AppConfigInput): Promise<{
  before: Record<string, unknown>;
  after: Record<string, unknown>;
  teamsUpdated: number;
}> {
  const ref = db().collection(Collections.config).doc('app');
  const fields = configFields(input);
  const before = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    // A panel from before the kill switches (#206) letting anyone create
    // teams again turns teamCreation off too, which took its place.
    const reopen = input.allowUserGroupCreation === true ? { killSwitches: { teamCreation: FieldValue.delete() } } : {};
    tx.set(ref, { ...fields, ...reopen, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    if (input.allowUserGroupCreation === true) tx.delete(switchMarker('teamCreation'));
    return snap.data() ?? {};
  });
  const pick = (data: Record<string, unknown>) =>
    plain(Object.fromEntries(CONFIG_KEYS.map((k) => [k, data[k] ?? null]))) as Record<string, unknown>;
  // A team whose plan has its own storage limit keeps it (#205).
  const plans = plansOf(before);
  const teamsUpdated = await applyDefaultQuota(defaultQuotaMbOf(fields), defaultQuotaMbOf(before), (team) =>
    hasPlanQuota(team, plans),
  );
  return { before: pick(before), after: pick(fields), teamsUpdated };
}

/**
 * The platform settings createGroup enforces (ADMIN-7, Q3), with the
 * built-in defaults for anything config/app doesn't set, and what each
 * plan has (#205), which a new team's storage limit follows.
 */
export async function groupCreationConfig(): Promise<{
  allowUserGroupCreation: boolean;
  maxGroupsCreatedPerUserPerDay: number;
  defaultStorageQuotaMb: number;
  plans: Plans;
  /** The kill switches that are on (#206): teamCreation is the first line, and a new team is marked while uploads are off. */
  killSwitches: KillSwitches;
}> {
  const config = (await db().collection(Collections.config).doc('app').get()).data() ?? {};
  const positive = (v: unknown, fallback: number) => (typeof v === 'number' && v > 0 ? v : fallback);
  const killSwitches = killSwitchesOf(config);
  return {
    // The kill switch that took Platform settings' switch over (#206),
    // which also reads that switch turned off.
    allowUserGroupCreation: killSwitches.teamCreation === undefined,
    killSwitches,
    maxGroupsCreatedPerUserPerDay: positive(config.maxGroupsCreatedPerUserPerDay, Limits.groupsCreatedPerUserPerDay),
    defaultStorageQuotaMb: defaultQuotaMbOf(config),
    plans: plansOf(config),
  };
}
