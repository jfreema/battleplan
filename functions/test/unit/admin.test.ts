// The admin panel's inputs and wording (SPEC §6.11 ADMIN-2 to ADMIN-8,
// AUTH-6): what each callable accepts, the shared rules behind them, and
// the emails a super admin can send.
import { Timestamp } from 'firebase-admin/firestore';
import { describe, expect, it } from 'vitest';
import {
  ADMIN_PAGE_MAX,
  AlertTeamsDeletedInput,
  BANNER_TEXT_MAX,
  configFields,
  CreateUserInput,
  DeleteGroupInput,
  EditTagsInput,
  iso,
  ListAuditInput,
  ListReportsInput,
  ListTeamsInput,
  ListUsersInput,
  OwnerEmailsInput,
  plain,
  prefixEnd,
  REPORT_NOTE_MAX,
  resolutionFor,
  ResolveReportInput,
  SetHiddenInput,
  SetPlanInput,
  SetSpecialSchemeInput,
  SetSuspendedInput,
  TEAM_SORTS_DESC_FIRST,
  teamStatus,
  UpdateConfigInput,
  UpdateGroupInput,
  UpdatePlayerInput,
  UpdateUserInput,
} from '../../src/admin/inputs.js';
import {
  appSeenOf,
  appsOf,
  appSortKey,
  countVersions,
  likelyPlayTeam,
  sortAuditRows,
  sortTeamRows,
  sortUserRows,
  type AuditRow,
  type TeamRow,
  type UserRow,
} from '../../src/admin/service.js';
import { accountSetupEmail, passwordResetEmail, teamsDeletedEmail } from '../../src/email/templates.js';
import {
  Limits,
  PESTER_DAYS,
  PESTER_HOURS,
  specialSchemeValues,
  teamPlanValues,
  teamSchemeValues,
} from '../../src/shared/constants.js';
import { pesterOf, specialSchemeOf } from '../../src/teams/service.js';
import { planOf, plansOf } from '../../src/teams/plans.js';
import { closedToMembers, hiddenMarkOf, isHidden } from '../../src/teams/status.js';
import { mergeTags, normalizeTag, tagKey, tagsIn } from '../../src/admin/tags.js';

const ok = (schema: { safeParse: (d: unknown) => { success: boolean } }, data: unknown) => schema.safeParse(data).success;

/** A valid settings form (ADMIN-7). */
const config = (extra: object = {}) => ({
  allowUserGroupCreation: true,
  maxGroupsCreatedPerUserPerDay: 5,
  defaultStorageQuotaMb: 500,
  maxUploadMb: 10,
  supportEmail: 'support@getbattleplan.app',
  announcementBanner: { text: 'Maintenance Sunday night', severity: 'warning', expiresAt: '2026-11-01T06:00:00.000Z' },
  ...extra,
});

describe('list inputs (ADMIN-2, ADMIN-4, ADMIN-5)', () => {
  it('defaults the teams sort and page size, and lowercases a search', () => {
    expect(ListTeamsInput.parse({})).toEqual({ sort: 'created', limit: 25 });
    expect(ListTeamsInput.parse({ query: '  Thun ', sort: 'storage', status: 'suspended' })).toMatchObject({
      query: 'thun',
      sort: 'storage',
      status: 'suspended',
    });
    expect(ListTeamsInput.parse({ query: '   ' }).query).toBeUndefined();
  });

  it('keeps every page bounded at 50', () => {
    expect(ADMIN_PAGE_MAX).toBe(50);
    for (const schema of [ListTeamsInput, ListUsersInput, ListReportsInput]) {
      expect(ok(schema, { limit: 50 })).toBe(true);
      expect(ok(schema, { limit: 51 })).toBe(false);
      expect(ok(schema, { limit: 0 })).toBe(false);
    }
  });

  it('refuses unknown sorts, statuses, filters, and cursors that name a path', () => {
    expect(ok(ListTeamsInput, { sort: 'createdAt' })).toBe(false);
    for (const sort of ['created', 'name', 'sport', 'owner', 'members', 'activity', 'storage', 'status']) {
      expect(ok(ListTeamsInput, { sort, direction: 'desc' })).toBe(true);
    }
    expect(ok(ListTeamsInput, { direction: 'sideways' })).toBe(false);
    for (const sort of ['when', 'who', 'action', 'team', 'target']) {
      expect(ok(ListAuditInput, { sort, direction: 'asc' })).toBe(true);
    }
    expect(ListAuditInput.parse({})).toMatchObject({ sort: 'when', limit: 25 });
    expect(ok(ListAuditInput, { from: '2026-11-01T06:00:00.000Z', until: '2026-11-02T06:00:00-06:00' })).toBe(true);
    expect(ok(ListAuditInput, { from: 'yesterday' })).toBe(false);
    expect(ok(ListAuditInput, { groupId: 'groups/x' })).toBe(false);
    expect(ok(ListTeamsInput, { status: 'deleted' })).toBe(false);
    expect(ok(ListUsersInput, { filter: 'owner' })).toBe(false);
    expect(ok(ListUsersInput, { filter: 'superAdmin' })).toBe(true);
    // The app they opened last (#169).
    for (const filter of ['ios', 'android', 'web']) {
      expect(ok(ListUsersInput, { filter })).toBe(true);
    }
    expect(ok(ListUsersInput, { filter: 'windows' })).toBe(false);
    for (const sort of ['name', 'email', 'status', 'joined', 'lastActive', 'app']) {
      expect(ok(ListUsersInput, { sort, direction: 'asc' })).toBe(true);
    }
    expect(ok(ListUsersInput, { sort: 'createdAt' })).toBe(false);
    expect(ok(ListUsersInput, { sort: 'name', direction: 'up' })).toBe(false);
    expect(ListUsersInput.parse({})).toMatchObject({ sort: 'joined' });
    expect(ListUsersInput.parse({}).direction).toBeUndefined();
    expect(ok(ListTeamsInput, { cursor: 'groups/x' })).toBe(false);
    expect(ListReportsInput.parse({}).status).toBe('open');
    expect(ok(ListReportsInput, { status: 'closed' })).toBe(false);
  });
});

describe('team inputs (ADMIN-3)', () => {
  it('takes an optional suspension note up to 500 characters', () => {
    expect(ok(SetSuspendedInput, { groupId: 'g1', suspended: true })).toBe(true);
    expect(ok(SetSuspendedInput, { groupId: 'g1', suspended: true, note: 'x'.repeat(REPORT_NOTE_MAX + 1) })).toBe(false);
    expect(ok(SetSuspendedInput, { groupId: 'g1' })).toBe(false);
  });

  it('needs the typed name to delete a team', () => {
    expect(ok(DeleteGroupInput, { groupId: 'g1' })).toBe(false);
    expect(ok(DeleteGroupInput, { groupId: 'g1', confirmName: 'Thunder' })).toBe(true);
  });

  it('reads a suspended team as suspended even when archived', () => {
    const at = Timestamp.now();
    expect(teamStatus({})).toBe('active');
    expect(teamStatus({ archivedAt: null, suspendedAt: null })).toBe('active');
    expect(teamStatus({ archivedAt: at })).toBe('archived');
    expect(teamStatus({ suspendedAt: at })).toBe('suspended');
    expect(teamStatus({ archivedAt: at, suspendedAt: at })).toBe('suspended');
    // Archived from the panel (#203) wins over both.
    expect(teamStatus({ hiddenAt: at })).toBe('hidden');
    expect(teamStatus({ archivedAt: at, suspendedAt: at, hiddenAt: at })).toBe('hidden');
    expect(teamStatus({ hiddenAt: null })).toBe('active');
  });
});

describe('archiving a team from the panel, and tags (#203)', () => {
  const at = Timestamp.now();

  it('takes archive and restore, and only a team id', () => {
    expect(SetHiddenInput.parse({ groupId: 'g1', hidden: true })).toEqual({ groupId: 'g1', hidden: true });
    expect(ok(SetHiddenInput, { groupId: 'g1' })).toBe(false);
    expect(ok(SetHiddenInput, { groupId: 'a/b', hidden: true })).toBe(false);
    expect(ok(ListTeamsInput, { status: 'hidden' })).toBe(true);
    expect(ok(ListTeamsInput, { sort: 'tags' })).toBe(true);
    expect(ok(ListUsersInput, { sort: 'tags' })).toBe(true);
  });

  it('closes a hidden team to its people as a suspended one, and marks its memberships', () => {
    expect(isHidden({ hiddenAt: at })).toBe(true);
    expect(isHidden({ hiddenAt: null })).toBe(false);
    expect(isHidden(undefined)).toBe(false);
    expect(closedToMembers({ hiddenAt: at })).toBe(true);
    expect(closedToMembers({ suspendedAt: at })).toBe(true);
    // Read-only isn't closed: its people still read it.
    const readOnly: Record<string, unknown> = { archivedAt: at };
    expect(closedToMembers(readOnly)).toBe(false);
    expect(hiddenMarkOf({ hiddenAt: at })).toEqual({ teamHidden: true });
    expect(hiddenMarkOf({})).toEqual({});
  });

  it('keeps a tag as typed, its runs of spaces made one, and refuses what it cannot keep', () => {
    expect(normalizeTag('  Test   team ')).toBe('Test team');
    expect(normalizeTag('   ')).toBeNull();
    expect(normalizeTag('x'.repeat(Limits.adminTagLengthMax))).toBe('x'.repeat(Limits.adminTagLengthMax));
    expect(normalizeTag('x'.repeat(Limits.adminTagLengthMax + 1))).toBeNull();
    expect(normalizeTag('tab\u0007bell')).toBeNull();
    expect(tagKey('School')).toBe('school');
    expect(EditTagsInput.parse({ kind: 'team', ids: ['g1'], add: [' school '] })).toEqual({
      kind: 'team',
      ids: ['g1'],
      add: ['school'],
      remove: [],
    });
    expect(ok(EditTagsInput, { kind: 'team', ids: ['g1'] })).toBe(false);
    expect(ok(EditTagsInput, { kind: 'team', ids: ['g1'], add: ['  '] })).toBe(false);
    expect(ok(EditTagsInput, { kind: 'group', ids: ['g1'], add: ['a'] })).toBe(false);
    expect(ok(EditTagsInput, { kind: 'user', ids: [], add: ['a'] })).toBe(false);
    expect(ok(EditTagsInput, { kind: 'user', ids: Array.from({ length: 101 }, (_, i) => `u${i}`), add: ['a'] })).toBe(false);
    expect(ok(ListTeamsInput, { tag: 'school' })).toBe(true);
    expect(ok(ListTeamsInput, { tag: '' })).toBe(false);
    expect(ok(AlertTeamsDeletedInput, { groupIds: ['g1', 'g2'] })).toBe(true);
    expect(ok(AlertTeamsDeletedInput, { groupIds: [] })).toBe(false);
    expect(ok(OwnerEmailsInput, { groupIds: ['g1'] })).toBe(true);
    // A delete emails unless told not to.
    expect(DeleteGroupInput.parse({ groupId: 'g1', confirmName: 'x' }).alert).toBe(true);
    expect(DeleteGroupInput.parse({ groupId: 'g1', confirmName: 'x', alert: false }).alert).toBe(false);
  });

  it('merges tags case aside, A to Z, keeping the spelling already there, up to the most', () => {
    expect(mergeTags(['test'], ['School', 'TEST'], [])).toEqual(['School', 'test']);
    expect(mergeTags(['School', 'test'], [], ['school'])).toEqual(['test']);
    // Taken off, then put on: the one asked for last wins.
    expect(mergeTags([], ['a'], ['a'])).toEqual(['a']);
    const ten = Array.from({ length: Limits.adminTagsPerItemMax }, (_, i) => `t${i}`);
    expect(mergeTags(ten, ['t0'], [])).toHaveLength(Limits.adminTagsPerItemMax);
    expect(() => mergeTags(ten, ['one more'], [])).toThrow(/too-many-tags/);
    expect(tagsIn({ tags: ['a', 3, '', 'b'] })).toEqual(['a', 'b']);
    expect(tagsIn(undefined)).toEqual([]);
  });

  it('emails once for teams deleted together, naming each (ADMIN-9)', () => {
    const email = teamsDeletedEmail(
      'sa@example.com',
      { teams: [{ name: 'Thunder', memberCount: 12 }, { name: '<Hail>', memberCount: 1 }], actorName: 'Jo' },
      'https://example.com/admin/audit',
    );
    expect(email.subject).toBe('Teams deleted: 2 teams');
    expect(email.text).toContain('Jo, a super admin, deleted 2 teams at once.');
    expect(email.text).toContain('Thunder (12 members)');
    expect(email.text).toContain('<Hail> (1 member)');
    expect(email.html).toContain('&lt;Hail&gt;');
    expect(teamsDeletedEmail('sa@example.com', { teams: [{ name: 'A', memberCount: 0 }], actorName: 'Jo' }, 'u').subject).toBe(
      'Team deleted: 1 team',
    );
  });
});

describe('super-admin team and player edits (ADMIN-3)', () => {
  const group = (extra: object) => ({ groupId: 'g1', ...extra });

  it("takes the fields a team's admins may write, validated as the rules do", () => {
    expect(UpdateGroupInput.parse(group({ name: ' Thunder ', color: null, sport: 'soccer' }))).toEqual({
      groupId: 'g1', name: 'Thunder', color: null, sport: 'soccer',
    });
    expect(ok(UpdateGroupInput, group({ settings: { allowMaybe: false, defaultReminderOffsets: [15, 60, 120, 1440, 2880, 10080] } }))).toBe(true);
    expect(ok(UpdateGroupInput, group({ chatTheme: { bubbleColor: '#7C3AED', background: 'pattern', backgroundPath: null } }))).toBe(true);
    // A Gumdrop candy (CHAT-18), but not any color.
    expect(ok(UpdateGroupInput, group({ chatTheme: { bubbleColor: '#FF7AC8' } }))).toBe(true);
    expect(ok(UpdateGroupInput, group({ chatTheme: { bubbleColor: '#123456' } }))).toBe(false);
    // "Team color", saved as itself so the bubbles follow the team color (#34).
    expect(ok(UpdateGroupInput, group({ chatTheme: { bubbleColor: 'team' } }))).toBe(true);
    expect(ok(UpdateGroupInput, group({ chatTheme: { bubbleColor: 'teams' } }))).toBe(false);
    // Maroon and Black are team colors; the retired Royal blue and Violet,
    // which iOS 1.0 still offers, are stored as Blue and Purple (TEAM-5).
    expect(ok(UpdateGroupInput, group({ color: '#7F1D1D' }))).toBe(true);
    expect(ok(UpdateGroupInput, group({ color: '#111111' }))).toBe(true);
    for (const [retired, now] of [['#1D4ED8', '#2F5BEA'], ['#9333EA', '#7C3AED']]) {
      expect(UpdateGroupInput.parse(group({ color: retired })).color).toBe(now);
      expect(UpdateGroupInput.parse(group({ chatTheme: { bubbleColor: retired } })).chatTheme?.bubbleColor).toBe(now);
    }
    for (const bad of [
      {}, { color: '#000000' }, { sport: 'golf' }, { name: ' ' }, { name: 'x'.repeat(Limits.groupNameMax + 1) },
      { description: 'x'.repeat(501) }, { settings: { membersCanPost: true } }, { settings: { defaultReminderOffsets: [30] } },
      { settings: { defaultReminderOffsets: [15, 15, 15, 15, 15, 15, 15] } }, { chatTheme: { extra: 1 } },
      { timeZone: '' }, { storageQuotaBytes: 1 },
    ]) {
      expect(ok(UpdateGroupInput, group(bad))).toBe(false);
    }
  });

  it("names only files in the team's own logo and background folders", () => {
    expect(ok(UpdateGroupInput, group({ photoPath: 'groups/g1/avatar/1.jpg', backgroundPath: 'groups/g1/theme/1.jpg' }))).toBe(true);
    expect(ok(UpdateGroupInput, group({ photoPath: null }))).toBe(true);
    for (const bad of [
      { photoPath: 'groups/g2/avatar/1.jpg' }, { photoPath: 'groups/g1/theme/1.jpg' }, { photoPath: 'groups/g1/avatar/a/1.jpg' },
      { photoPath: 'groups/g1/avatar/' }, { backgroundPath: 'users/u/avatar/1.jpg' }, { chatTheme: { backgroundPath: 'groups/g1/avatar/1.jpg' } },
    ]) {
      expect(ok(UpdateGroupInput, group(bad))).toBe(false);
    }
  });

  it('edits only a name, number, position, and walk-up song, within validPlayer, a blank one clearing it (PLAYER-10)', () => {
    expect(UpdatePlayerInput.parse({ playerId: 'p1', displayName: ' Emma ', jerseyNumber: '', position: ' SS ' })).toEqual({
      playerId: 'p1', displayName: 'Emma', jerseyNumber: null, position: 'SS',
    });
    expect(UpdatePlayerInput.parse({ playerId: 'p1', walkUpSong: ' Jump Around ' })).toEqual({
      playerId: 'p1', walkUpSong: 'Jump Around',
    });
    expect(ok(UpdatePlayerInput, { playerId: 'p1', walkUpSong: 'x'.repeat(101) })).toBe(false);
    expect(UpdatePlayerInput.parse({ playerId: 'p1', jerseyNumber: null })).toEqual({ playerId: 'p1', jerseyNumber: null });
    for (const bad of [{}, { displayName: '' }, { displayName: 'x'.repeat(61) }, { jerseyNumber: '12345' }, { position: 'x'.repeat(31) }]) {
      expect(ok(UpdatePlayerInput, { playerId: 'p1', ...bad })).toBe(false);
    }
  });
});

// #200, the owner 2026-12-20: "a list of themes that only a super admin can
// see and allow super admins to make them available to teams temporarily".
describe('special edition color schemes (#200)', () => {
  const group = (extra: object) => ({ groupId: 'g1', ...extra });

  it('are known schemes that nobody picks: not a team default, not the default for everyone', () => {
    expect(specialSchemeValues).toEqual(['uglysweatergreen']);
    for (const scheme of specialSchemeValues) {
      expect(teamSchemeValues).toContain(scheme);
      expect(ok(UpdateGroupInput, group({ colorScheme: scheme }))).toBe(false);
      expect(ok(UpdateConfigInput, config({ defaultScheme: scheme }))).toBe(false);
    }
    // Every other scheme still is one.
    for (const scheme of teamSchemeValues.filter((v) => !(specialSchemeValues as readonly string[]).includes(v))) {
      expect(ok(UpdateGroupInput, group({ colorScheme: scheme }))).toBe(true);
      expect(ok(UpdateConfigInput, config({ defaultScheme: scheme }))).toBe(true);
    }
    expect(ok(UpdateGroupInput, group({ colorScheme: null }))).toBe(true);
  });

  it('are turned on for a team by name, and off with null', () => {
    expect(SetSpecialSchemeInput.parse(group({ scheme: 'uglysweatergreen' }))).toEqual({ groupId: 'g1', scheme: 'uglysweatergreen' });
    expect(SetSpecialSchemeInput.parse(group({ scheme: null }))).toEqual({ groupId: 'g1', scheme: null });
    for (const bad of [{}, { scheme: 'navy' }, { scheme: 'custom1' }, { scheme: '' }, { scheme: 'UglySweaterGreen' }, { scheme: 1 }]) {
      expect(ok(SetSpecialSchemeInput, group(bad))).toBe(false);
    }
    expect(ok(SetSpecialSchemeInput, { scheme: 'uglysweatergreen' })).toBe(false);
    expect(ok(SetSpecialSchemeInput, { groupId: '', scheme: null })).toBe(false);
  });

  it("specialSchemeOf reads the one that's on, and nothing else as one", () => {
    const since = Timestamp.fromMillis(Date.UTC(2026, 11, 20, 15));
    expect(specialSchemeOf({ specialScheme: { scheme: 'uglysweatergreen', since, by: 'root' } })).toBe('uglysweatergreen');
    for (const group of [
      undefined, {}, { specialScheme: null }, { specialScheme: 'uglysweatergreen' },
      { specialScheme: { scheme: 'navy', since } }, { specialScheme: { since } }, { colorScheme: 'uglysweatergreen' },
    ]) {
      expect(specialSchemeOf(group)).toBeNull();
    }
  });
});

// #201, the owner 2026-12-20: "I want tiers of plans that are assigned to
// teams ... Free is what it is right now. Pro is next level, and then
// Premium is the highest level."
describe('plans (#201)', () => {
  it('are Free, Pro and Premium, in that order, and a team is put on one by name', () => {
    expect(teamPlanValues).toEqual(['free', 'pro', 'premium']);
    for (const plan of teamPlanValues) expect(SetPlanInput.parse({ groupId: 'g1', plan })).toEqual({ groupId: 'g1', plan });
    for (const bad of [{}, { plan: 'gold' }, { plan: 'Premium' }, { plan: '' }, { plan: null }, { plan: 2 }]) {
      expect(ok(SetPlanInput, { groupId: 'g1', ...bad })).toBe(false);
    }
    expect(ok(SetPlanInput, { plan: 'premium' })).toBe(false);
    expect(ok(SetPlanInput, { groupId: '', plan: 'premium' })).toBe(false);
  });

  it('planOf reads Free for a team with none, or with anything it does not know', () => {
    for (const group of [undefined, {}, { plan: null }, { plan: 'free' }, { plan: 'gold' }, { plan: 'Premium' }, { plan: 2 }, { plan: true }]) {
      expect(planOf(group)).toBe('free');
    }
    expect(planOf({ plan: 'pro' })).toBe('pro');
    expect(planOf({ plan: 'premium' })).toBe('premium');
  });
});

// #202, the owner 2026-12-20: "When a team is a premium tier team they get
// the option to enable 'Pester mode'".
describe('Pester mode settings (#202)', () => {
  // Every plan as the app ships it (#205): Pester mode on Premium alone.
  const shipped = plansOf(undefined);

  it('is on only for a team on Premium, as it ships, that turned it on', () => {
    expect(pesterOf({ plan: 'premium', pesterMode: true }, shipped).on).toBe(true);
    expect(pesterOf({ plan: 'premium', pesterMode: true, kind: 'team' }, shipped).on).toBe(true);
    for (const group of [
      undefined, {}, { plan: 'premium' }, { plan: 'premium', pesterMode: false }, { plan: 'premium', pesterMode: 'true' },
      { plan: 'premium', pesterMode: 1 }, { pesterMode: true }, { plan: 'pro', pesterMode: true }, { plan: 'free', pesterMode: true },
      { plan: 'premium', pesterMode: true, kind: 'group' }, { plan: 'premium', pesterMode: true, kind: 'direct' },
    ]) {
      expect(pesterOf(group, shipped).on).toBe(false);
    }
  });

  // #205: what each plan has is config/app.plans.
  it('follows what each plan has', () => {
    const plans = plansOf({ plans: { pro: { pesterMode: true }, premium: { pesterMode: false } } });
    expect(pesterOf({ plan: 'pro', pesterMode: true }, plans).on).toBe(true);
    expect(pesterOf({ plan: 'premium', pesterMode: true }, plans).on).toBe(false);
    expect(pesterOf({ pesterMode: true }, plans).on).toBe(false);
    expect(pesterOf({ plan: 'pro', pesterMode: true, kind: 'group' }, plans).on).toBe(false);
  });

  it('has the days and hours the admins picked, or 3 and 3', () => {
    expect(PESTER_DAYS).toEqual([1, 2, 3, 5, 7]);
    // Up to 24 hours (#207).
    expect(PESTER_HOURS).toEqual([1, 2, 3, 4, 6, 8, 12, 24]);
    expect(pesterOf(undefined, shipped)).toEqual({ on: false, days: 3, hours: 3 });
    expect(pesterOf({}, shipped)).toMatchObject({ days: Limits.pesterDaysDefault, hours: Limits.pesterHoursDefault });
    for (const days of PESTER_DAYS) expect(pesterOf({ pesterDays: days }, shipped).days).toBe(days);
    for (const hours of PESTER_HOURS) expect(pesterOf({ pesterHours: hours }, shipped).hours).toBe(hours);
    for (const bad of [0, 14, -1, '3', null, true, 2.5]) {
      expect(pesterOf({ pesterDays: bad, pesterHours: bad }, shipped)).toMatchObject({ days: 3, hours: 3 });
    }
    // 5 is a day but not an hour, and 4 an hour but not a day.
    expect(pesterOf({ pesterDays: 5, pesterHours: 5 }, shipped)).toMatchObject({ days: 5, hours: 3 });
    expect(pesterOf({ pesterDays: 4, pesterHours: 4 }, shipped)).toMatchObject({ days: 3, hours: 4 });
  });

  it("a super admin's edit takes the switch and only the choices", () => {
    const group = (extra: object) => ({ groupId: 'g1', ...extra });
    for (const on of [true, false]) expect(ok(UpdateGroupInput, group({ pesterMode: on }))).toBe(true);
    for (const days of PESTER_DAYS) expect(ok(UpdateGroupInput, group({ pesterDays: days }))).toBe(true);
    for (const hours of PESTER_HOURS) expect(ok(UpdateGroupInput, group({ pesterHours: hours }))).toBe(true);
    for (const bad of [
      { pesterMode: 'true' }, { pesterMode: 1 }, { pesterMode: null }, { pesterDays: 0 }, { pesterDays: 4 }, { pesterDays: 14 },
      { pesterDays: '3' }, { pesterDays: null }, { pesterHours: 0 }, { pesterHours: 5 }, { pesterHours: 25 }, { pesterHours: '3' },
    ]) {
      expect(ok(UpdateGroupInput, group(bad))).toBe(false);
    }
  });
});

describe('user inputs (ADMIN-4, AUTH-6)', () => {
  it('creates an account from a name and an email only, never a password', () => {
    expect(CreateUserInput.parse({ email: ' Pat@Example.COM ', displayName: ' Pat ' })).toEqual({
      email: 'pat@example.com',
      displayName: 'Pat',
    });
    expect(ok(CreateUserInput, { email: 'not-an-email', displayName: 'Pat' })).toBe(false);
    expect(ok(CreateUserInput, { email: 'pat@example.com', displayName: '' })).toBe(false);
    expect(CreateUserInput.parse({ email: 'pat@example.com', displayName: 'Pat', password: 'hunter2' })).not.toHaveProperty(
      'password',
    );
  });

  it('adds to a team as a member or an admin, never the owner, and a role needs a team', () => {
    const base = { email: 'pat@example.com', displayName: 'Pat' };
    expect(ok(CreateUserInput, { ...base, groupId: 'g1', role: 'admin' })).toBe(true);
    expect(ok(CreateUserInput, { ...base, groupId: 'g1', role: 'owner' })).toBe(false);
    expect(ok(CreateUserInput, { ...base, role: 'admin' })).toBe(false);
  });

  it('edits a name or adds to a team, and needs one of them', () => {
    expect(ok(UpdateUserInput, { uid: 'u1' })).toBe(false);
    expect(ok(UpdateUserInput, { uid: 'u1', displayName: 'x'.repeat(51) })).toBe(false);
    expect(UpdateUserInput.parse({ uid: 'u1', addToGroup: { groupId: 'g1' } }).addToGroup).toEqual({
      groupId: 'g1',
      role: 'member',
    });
  });
});

describe('report resolutions (ADMIN-5)', () => {
  it('needs a note of 1 to 500 characters', () => {
    expect(ok(ResolveReportInput, { reportId: 'r1', action: 'dismiss', note: '' })).toBe(false);
    expect(ok(ResolveReportInput, { reportId: 'r1', action: 'dismiss', note: '   ' })).toBe(false);
    expect(ok(ResolveReportInput, { reportId: 'r1', action: 'dismiss', note: 'Spam account' })).toBe(true);
    expect(ok(ResolveReportInput, { reportId: 'r1', action: 'dismiss', note: 'x'.repeat(501) })).toBe(false);
    expect(ok(ResolveReportInput, { reportId: 'r1', action: 'ban', note: 'x' })).toBe(false);
  });

  it('records what each action did', () => {
    expect(resolutionFor('deleteContent', 'message')).toBe('deletedMessage');
    expect(resolutionFor('deleteContent', 'document')).toBe('deletedDocument');
    expect(resolutionFor('deleteContent', 'user')).toBeNull();
    expect(resolutionFor('removeMember', 'message')).toBe('removedMember');
    expect(resolutionFor('disableUser', 'user')).toBe('disabledUser');
    expect(resolutionFor('suspendTeam', 'document')).toBe('suspendedTeam');
    expect(resolutionFor('dismiss', 'user')).toBe('none');
  });
});

describe('platform settings (ADMIN-7)', () => {
  it('accepts a full form, and no banner', () => {
    expect(ok(UpdateConfigInput, config())).toBe(true);
    expect(ok(UpdateConfigInput, config({ announcementBanner: null }))).toBe(true);
    expect(ok(UpdateConfigInput, config({ announcementBanner: undefined }))).toBe(false);
  });

  it('keeps limits within what the platform allows', () => {
    expect(ok(UpdateConfigInput, config({ maxUploadMb: Limits.maxUploadMb + 1 }))).toBe(false);
    expect(ok(UpdateConfigInput, config({ defaultStorageQuotaMb: Limits.storageQuotaMaxMb }))).toBe(true);
    expect(ok(UpdateConfigInput, config({ defaultStorageQuotaMb: Limits.storageQuotaMaxMb + 1 }))).toBe(false);
    expect(ok(UpdateConfigInput, config({ defaultStorageQuotaMb: 0 }))).toBe(false);
    expect(ok(UpdateConfigInput, config({ maxGroupsCreatedPerUserPerDay: 0 }))).toBe(false);
    expect(ok(UpdateConfigInput, config({ maxGroupsCreatedPerUserPerDay: 2.5 }))).toBe(false);
    expect(ok(UpdateConfigInput, config({ supportEmail: 'support' }))).toBe(false);
  });

  it('bounds the banner: text up to 280, a known severity, and an ISO end date', () => {
    const banner = (b: object) => config({ announcementBanner: { ...config().announcementBanner, ...b } });
    expect(ok(UpdateConfigInput, banner({ text: 'x'.repeat(BANNER_TEXT_MAX) }))).toBe(true);
    expect(ok(UpdateConfigInput, banner({ text: 'x'.repeat(BANNER_TEXT_MAX + 1) }))).toBe(false);
    expect(ok(UpdateConfigInput, banner({ text: '  ' }))).toBe(false);
    expect(ok(UpdateConfigInput, banner({ severity: 'error' }))).toBe(false);
    expect(ok(UpdateConfigInput, banner({ expiresAt: 'next week' }))).toBe(false);
    expect(ok(UpdateConfigInput, banner({ expiresAt: '2026-11-01T01:00:00-05:00' }))).toBe(true);
  });

  it('saves the alerts switch (ADMIN-9) only when the form sends it', () => {
    expect(ok(UpdateConfigInput, config({ emailAdminAlerts: false }))).toBe(true);
    expect(ok(UpdateConfigInput, config({ emailAdminAlerts: 'off' }))).toBe(false);
    expect(configFields(UpdateConfigInput.parse(config({ emailAdminAlerts: false })))).toMatchObject({
      emailAdminAlerts: false,
    });
    // An admin panel from before it leaves it as it was.
    expect(configFields(UpdateConfigInput.parse(config()))).not.toHaveProperty('emailAdminAlerts');
  });

  it("saves the scheme for people who haven't picked one (#142) only when the form sends it", () => {
    expect(ok(UpdateConfigInput, config({ defaultScheme: 'light' }))).toBe(true);
    expect(ok(UpdateConfigInput, config({ defaultScheme: null }))).toBe(true);
    expect(ok(UpdateConfigInput, config({ defaultScheme: 'plaid' }))).toBe(false);
    expect(ok(UpdateConfigInput, config({ defaultScheme: 7 }))).toBe(false);
    expect(configFields(UpdateConfigInput.parse(config({ defaultScheme: 'light' })))).toMatchObject({ defaultScheme: 'light' });
    // Null is the app's own again.
    expect(configFields(UpdateConfigInput.parse(config({ defaultScheme: null }))).defaultScheme).toBeNull();
    // An admin panel from before it leaves it as it was.
    expect(configFields(UpdateConfigInput.parse(config()))).not.toHaveProperty('defaultScheme');
  });

  it("saves the website's scheme (#192) only when the form sends it, and only one the website has", () => {
    expect(ok(UpdateConfigInput, config({ websiteScheme: 'navy' }))).toBe(true);
    expect(ok(UpdateConfigInput, config({ websiteScheme: 'sky' }))).toBe(true);
    expect(ok(UpdateConfigInput, config({ websiteScheme: null }))).toBe(true);
    // Schemes the app keeps for old picks, which the website never had.
    for (const gone of ['skyblue', 'tealwave', 'tropicblue', 'scoreboard', 'custom1', 'plaid', 7]) {
      expect(ok(UpdateConfigInput, config({ websiteScheme: gone }))).toBe(false);
    }
    expect(configFields(UpdateConfigInput.parse(config({ websiteScheme: 'navy' })))).toMatchObject({ websiteScheme: 'navy' });
    // Null is the pages' own again.
    expect(configFields(UpdateConfigInput.parse(config({ websiteScheme: null }))).websiteScheme).toBeNull();
    // An admin panel from before it leaves it as it was.
    expect(configFields(UpdateConfigInput.parse(config()))).not.toHaveProperty('websiteScheme');
  });

  it('stores the banner end as a Timestamp', () => {
    const fields = configFields(UpdateConfigInput.parse(config()));
    const banner = fields.announcementBanner as { expiresAt: Timestamp };
    expect(banner.expiresAt).toBeInstanceOf(Timestamp);
    expect(banner.expiresAt.toDate().toISOString()).toBe('2026-11-01T06:00:00.000Z');
    expect(configFields(UpdateConfigInput.parse(config({ announcementBanner: null }))).announcementBanner).toBeNull();
  });
});

describe('response shapes', () => {
  it('sends dates as ISO 8601, nested ones too', () => {
    const at = Timestamp.fromDate(new Date('2026-10-12T12:00:00Z'));
    expect(iso(at)).toBe('2026-10-12T12:00:00.000Z');
    expect(iso(null)).toBeNull();
    expect(iso('2026-10-12')).toBeNull();
    expect(plain({ a: at, b: [at], c: { d: at, e: 1 }, f: null })).toEqual({
      a: '2026-10-12T12:00:00.000Z',
      b: ['2026-10-12T12:00:00.000Z'],
      c: { d: '2026-10-12T12:00:00.000Z', e: 1 },
      f: null,
    });
  });

  it('ranges a prefix search over every name that starts with it', () => {
    const end = prefixEnd('thu');
    expect('thunder' < end && 'thunder' >= 'thu').toBe(true);
    expect('tia' < end).toBe(false);
  });
});

describe('admin emails (ADMIN-4, AUTH-6)', () => {
  it('sets up an account without a team', () => {
    const email = accountSetupEmail('pat@example.com', 'Jordan', 'https://example.com/link');
    expect(email.to).toBe('pat@example.com');
    expect(email.subject).toBe('Jordan set up a BattlePlan account for you');
    expect(email.text).toContain('Set up my account: https://example.com/link');
    expect(email.html).toContain('href="https://example.com/link"');
  });

  it('sends a reset link and never a password', () => {
    const email = passwordResetEmail('pat@example.com', 'https://example.com/reset');
    expect(email.subject).toBe('Reset your BattlePlan password');
    expect(email.text).toContain('Choose a new password: https://example.com/reset');
    expect(email.text).toContain("If you sign in with Google or Apple, you don't need a password.");
    expect(email.text.toLowerCase()).not.toMatch(/your password is|temporary password/);
  });

  it('escapes names in the HTML', () => {
    const email = accountSetupEmail('pat@example.com', '<b>Jo</b>', 'https://example.com/link');
    expect(email.html).toContain('&lt;b&gt;Jo&lt;/b&gt;');
  });
});

describe('sorting the users list (ADMIN-4)', () => {
  const row = (uid: string, extra: Partial<UserRow> = {}): UserRow => ({
    uid,
    displayName: uid,
    email: `${uid}@example.com`,
    photoPath: null,
    status: 'active',
    superAdmin: false,
    disabled: false,
    createdAt: null,
    lastActiveAt: null,
    app: null,
    tags: [],
    signInMethods: [],
    ...extra,
  });
  const ids = (rows: UserRow[]) => rows.map((r) => r.uid);

  it('puts people missing the value last, whichever way', () => {
    const rows = [
      row('ann', { lastActiveAt: '2026-11-01T00:00:00.000Z' }),
      row('bo'),
      row('cy', { lastActiveAt: '2026-11-03T00:00:00.000Z' }),
    ];
    expect(ids(sortUserRows(rows, 'lastActive', 'desc'))).toEqual(['cy', 'ann', 'bo']);
    expect(ids(sortUserRows(rows, 'lastActive', 'asc'))).toEqual(['ann', 'cy', 'bo']);
    expect(ids(sortUserRows([row('zed', { email: null }), row('amy')], 'email', 'asc'))).toEqual(['amy', 'zed']);
  });

  it('ignores case, orders statuses as they read, and breaks ties by name', () => {
    expect(ids(sortUserRows([row('b', { displayName: 'bea' }), row('a', { displayName: 'Al' })], 'name', 'asc'))).toEqual(['a', 'b']);
    const rows = [row('dee', { status: 'disabled' }), row('al', { status: 'provisioned' }), row('cat'), row('bob')];
    expect(ids(sortUserRows(rows, 'status', 'asc'))).toEqual(['bob', 'cat', 'al', 'dee']);
    expect(ids(sortUserRows(rows, 'status', 'desc'))).toEqual(['dee', 'al', 'bob', 'cat']);
    expect(ids(rows)).toEqual(['dee', 'al', 'cat', 'bob']);
  });

  it('sorts by App as it reads: Android, iOS, then Web, versions and builds as numbers (#169)', () => {
    const app = (platform: 'ios' | 'android' | 'web', version: string, build = '') => ({ platform, version, build, at: null });
    const rows = [
      row('web', { app: app('web', '1.5.4', '662') }),
      row('ios10', { app: app('ios', '1.5.10', '700') }),
      row('none'),
      row('ios9', { app: app('ios', '1.5.9', '690') }),
      row('droid', { app: app('android', '1.5.4', '661') }),
      row('ios9old', { app: app('ios', '1.5.9', '89') }),
    ];
    expect(ids(sortUserRows(rows, 'app', 'asc'))).toEqual(['droid', 'ios9old', 'ios9', 'ios10', 'web', 'none']);
    expect(ids(sortUserRows(rows, 'app', 'desc'))).toEqual(['web', 'ios10', 'ios9', 'ios9old', 'droid', 'none']);
    // "1.5" is "1.5.0", and a build with no number comes first.
    expect(appSortKey(app('ios', '1.5'))).toBe(appSortKey(app('ios', '1.5.0')));
    expect(appSortKey(app('ios', '1.5.0'))! < appSortKey(app('ios', '1.5.0', '1'))!).toBe(true);
    expect(appSortKey(null)).toBeNull();
  });

  it('sorts by tags A to Z, case aside, with untagged people last either way (#203)', () => {
    const rows = [row('none'), row('zed', { tags: ['test'] }), row('amy', { tags: ['School', 'test'] }), row('bo', { tags: ['beta'] })];
    expect(ids(sortUserRows(rows, 'tags', 'asc'))).toEqual(['bo', 'amy', 'zed', 'none']);
    expect(ids(sortUserRows(rows, 'tags', 'desc'))).toEqual(['zed', 'amy', 'bo', 'none']);
  });
});

describe('the apps people use (#169)', () => {
  const at = (iso: string) => Timestamp.fromDate(new Date(iso));
  const entry = (platform: string, version: string, build: string, when: string) => ({
    id: 'x',
    platform,
    version,
    build,
    at: at(when),
  });

  it("reads an app, and nothing that isn't one", () => {
    expect(appSeenOf(entry('ios', '1.5.4', '661', '2026-12-06T12:00:00Z'))).toEqual({
      platform: 'ios',
      version: '1.5.4',
      build: '661',
      at: '2026-12-06T12:00:00.000Z',
    });
    expect(appSeenOf({ platform: 'web', version: '1.5.4' })).toEqual({ platform: 'web', version: '1.5.4', build: '', at: null });
    for (const bad of [null, 'ios', 3, {}, { platform: 'windows', version: '1' }, { platform: 'ios' }, { platform: 'ios', version: '' }]) {
      expect(appSeenOf(bad)).toBeNull();
    }
  });

  it("lists a person's phones and browsers, the last opened first, without their keys", () => {
    const apps = appsOf({
      a1: entry('ios', '1.5.2', '652', '2026-11-01T00:00:00Z'),
      b2: entry('web', '1.5.4', '662', '2026-12-05T00:00:00Z'),
      c3: 'junk',
      d4: entry('android', '1.5.4', '661', '2026-12-01T00:00:00Z'),
    });
    expect(apps.map((a) => `${a.platform} ${a.build}`)).toEqual(['web 662', 'android 661', 'ios 652']);
    expect(JSON.stringify(apps)).not.toContain('a1');
    expect(appsOf(undefined)).toEqual([]);
    expect(appsOf('apps')).toEqual([]);
  });

  it('counts each person once for each version they opened since the day it looks back to', () => {
    const since = new Date('2026-11-06T12:00:00Z');
    const people = [
      // Two iPhones on the same build count once; the iPad on an older one counts too.
      {
        p1: entry('ios', '1.5.4', '661', '2026-12-06T10:00:00Z'),
        p2: entry('ios', '1.5.4', '661', '2026-12-01T10:00:00Z'),
        p3: entry('ios', '1.5.2', '652', '2026-11-20T10:00:00Z'),
      },
      {
        q1: entry('ios', '1.5.4', '661', '2026-12-05T10:00:00Z'),
        // Opened before the 30 days: not counted.
        q2: entry('android', '1.5.0', '633', '2026-11-01T10:00:00Z'),
        q3: entry('web', '1.5.4', '662', '2026-12-04T10:00:00Z'),
      },
      { r1: entry('android', '1.5.10', '700', '2026-12-06T09:00:00Z'), r2: entry('android', '1.5.9', '690', '2026-12-02T09:00:00Z') },
      undefined,
      { s1: 'junk' },
    ];
    expect(countVersions(people, since)).toEqual([
      { platform: 'android', version: '1.5.10', build: '700', people: 1 },
      { platform: 'android', version: '1.5.9', build: '690', people: 1 },
      { platform: 'ios', version: '1.5.4', build: '661', people: 2 },
      { platform: 'ios', version: '1.5.2', build: '652', people: 1 },
      { platform: 'web', version: '1.5.4', build: '662', people: 1 },
    ]);
    expect(countVersions([], since)).toEqual([]);
  });
});

describe('sorting the teams and the audit log (ADMIN-2, ADMIN-6)', () => {
  const team = (id: string, extra: Partial<TeamRow> = {}): TeamRow => ({
    id,
    name: id,
    sport: 'softball',
    ownerId: '',
    ownerName: '',
    memberCount: 0,
    lastMessageAt: null,
    storageBytes: 0,
    storageQuotaBytes: 0,
    status: 'active',
    createdAt: null,
    plan: 'free',
    tags: [],
    ownerEmail: null,
    playTest: false,
    ...extra,
  });
  const entry = (id: string, extra: Partial<AuditRow> = {}): AuditRow => ({
    id,
    actorId: id,
    actorName: '',
    action: 'updateGroup',
    groupId: null,
    targetType: 'group',
    targetId: 't1',
    before: null,
    after: null,
    createdAt: '2026-11-01T00:00:00.000Z',
    ...extra,
  });

  it('sorts numbers as numbers and statuses as they read', () => {
    const teams = [team('a', { memberCount: 9 }), team('b', { memberCount: 10 }), team('c', { memberCount: 2 })];
    expect(sortTeamRows(teams, 'members', 'desc').map((t) => t.id)).toEqual(['b', 'a', 'c']);
    const statuses = [team('s', { status: 'suspended' }), team('r', { status: 'archived' }), team('q')];
    expect(sortTeamRows(statuses, 'status', 'asc').map((t) => t.id)).toEqual(['q', 'r', 's']);
    // Archived from the panel (#203) comes after Active, as the filter lists it.
    const withHidden = [...statuses, team('h', { status: 'hidden' })];
    expect(sortTeamRows(withHidden, 'status', 'asc').map((t) => t.id)).toEqual(['q', 'h', 'r', 's']);
  });

  it('sorts by plan, Premium first to start, ties by name (#204)', () => {
    const teams = [team('f'), team('p', { plan: 'premium' }), team('o', { plan: 'pro' }), team('e')];
    expect(sortTeamRows(teams, 'plan', 'desc').map((t) => t.id)).toEqual(['p', 'o', 'e', 'f']);
    expect(sortTeamRows(teams, 'plan', 'asc').map((t) => t.id)).toEqual(['e', 'f', 'o', 'p']);
    expect(TEAM_SORTS_DESC_FIRST.has('plan')).toBe(true);
  });

  it('labels a team Play test by its owner, never the App Review demo (#204)', () => {
    expect(likelyPlayTeam('t1', 'u1', 'mara.48213@gmail.com')).toBe(true);
    expect(likelyPlayTeam('t1', 'u1', 'robot@cloudtestlabaccounts.com')).toBe(true);
    expect(likelyPlayTeam('t1', 'u1', 'mara.edward@gmail.com')).toBe(false);
    expect(likelyPlayTeam('t1', 'u1', null)).toBe(false);
    // The App Review demo's account and teams, whatever the address.
    expect(likelyPlayTeam('t1', 'demo-appreview', 'mara.48213@gmail.com')).toBe(false);
    expect(likelyPlayTeam('demo-thunder', 'u1', 'mara.48213@gmail.com')).toBe(false);
    expect(likelyPlayTeam('demo-thunder', 'demo-appreview', 'appreview@getbattleplan.app')).toBe(false);
  });

  it('sorts by tags A to Z, with untagged teams last either way (#203)', () => {
    const teams = [team('none'), team('t', { tags: ['test'] }), team('s', { tags: ['school'] }), team('st', { tags: ['School', 'Test'] })];
    expect(sortTeamRows(teams, 'tags', 'asc').map((t) => t.id)).toEqual(['s', 'st', 't', 'none']);
    expect(sortTeamRows(teams, 'tags', 'desc').map((t) => t.id)).toEqual(['t', 'st', 's', 'none']);
  });

  it('sorts Who by name, else uid, and ties newest first', () => {
    const rows = [
      entry('e1', { actorId: 'zed', actorName: 'Amy' }),
      entry('e2', { actorId: 'bob' }),
      entry('e3', { actorId: 'zed', actorName: 'Amy', createdAt: '2026-11-05T00:00:00.000Z' }),
    ];
    expect(sortAuditRows(rows, 'who', 'asc').map((e) => e.id)).toEqual(['e3', 'e1', 'e2']);
    expect(sortAuditRows(rows, 'who', 'desc').map((e) => e.id)).toEqual(['e2', 'e3', 'e1']);
  });
});
