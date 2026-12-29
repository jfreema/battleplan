// What the admin callables accept (SPEC §6.11, ARCH §6.4), and the small
// pure rules they share, kept free of Firebase calls so they can be unit
// tested. Every list is bounded: at most ADMIN_PAGE_MAX rows per call.
import { Timestamp } from 'firebase-admin/firestore';
import { z } from 'zod';
import {
  Limits,
  memberRoleValues,
  NOT_GOING_ALERT_HOURS,
  notificationLevelValues,
  PESTER_DAYS,
  PESTER_HOURS,
  REMINDER_OFFSETS_MINUTES,
  reportStatusValues,
  specialSchemeValues,
  sportValues,
  teamPlanValues,
  teamSchemeValues,
} from '../shared/constants.js';
import { teamColor } from '../shared/team_color.js';
import { VERSION_PATTERN } from './min_versions.js';
import { timeZoneId } from '../shared/time_zone.js';
import { teamStatusValues } from '../teams/status.js';
import { normalizeTag, TAG_TARGETS_MAX, tagKindValues, TAGS_PER_ITEM_MAX } from './tags.js';

/** The Gumdrop candy message colors of the chat look (CHAT-18), stored as their
 * Gumdrop Pop Dark faces (lib/features/groups/domain/chat_colors.dart; also listed in
 * firestore.rules validChatTheme). */
export const CHAT_CANDY_COLORS = ['#4D9BFF', '#FF7AC8', '#A88BFF', '#4DDC8C', '#FFD84A', '#FF9B42', '#FF5D73'] as const;

/** The most rows one admin list call returns (ADMIN-2, ADMIN-4, ADMIN-5). */
export const ADMIN_PAGE_MAX = 50;

/** The longest announcement banner (ADMIN-7). */
export const BANNER_TEXT_MAX = Limits.announcementBannerMax;
/** The longest note a report resolution saves (ADMIN-5). */
export const REPORT_NOTE_MAX = Limits.reportNoteMax;

/** A document ID or uid as callers send it: no slashes, so it can't name a path. */
export const Id = z.string().min(1).max(128).regex(/^[^/]+$/);

const Limit = z.number().int().min(1).max(ADMIN_PAGE_MAX).default(25);
/** A page's last row ID, from the previous call's `nextCursor`. */
const Cursor = Id.optional();
/** A search: a name (or email) prefix, case-insensitive. Blank means none. */
const Query = z
  .string()
  .trim()
  .max(100)
  .optional()
  .transform((q) => (q ? q.toLowerCase() : undefined));

export const GroupInput = z.object({ groupId: Id });

/**
 * A tag as a super admin types it (#203): spaces tidied, 1 to
 * TAG_LENGTH_MAX characters, no control characters.
 */
export const Tag = z
  .string()
  .max(200)
  .transform((t) => normalizeTag(t) ?? '')
  .pipe(z.string().min(1, 'bad-tag'));

/**
 * A color scheme someone may pick (SET-2): any but the special edition
 * ones (#200), which only `setSpecialScheme` (a super admin) and
 * `setTeamSpecialScheme` (the team's admins, #208) put on a team.
 */
const PickableScheme = z.enum(teamSchemeValues).refine((s) => !(specialSchemeValues as readonly string[]).includes(s));

/** Turning a special edition scheme on for a team, or off with null (#200; by its admins too, #208). */
export const SetSpecialSchemeInput = z.object({ groupId: Id, scheme: z.enum(specialSchemeValues).nullable() });

/** Putting a team on a plan (#201): Free, Pro or Premium. */
export const SetPlanInput = z.object({ groupId: Id, plan: z.enum(teamPlanValues) });
export const UidInput = z.object({ uid: Id });

// ---- Teams (ADMIN-2, ADMIN-3) ------------------------------------------------

/**
 * The teams list's columns, and created (its default), each of which it
 * sorts by (ADMIN-2). Plan (#204) is one of the columns the panel's column
 * picker can add.
 */
export const teamSortValues = ['created', 'name', 'sport', 'owner', 'members', 'activity', 'storage', 'status', 'tags', 'plan'] as const;
export type TeamSort = (typeof teamSortValues)[number];

/** The sorts that start newest, largest or highest plan first; the rest start A to Z. */
export const TEAM_SORTS_DESC_FIRST: ReadonlySet<TeamSort> = new Set(['created', 'members', 'activity', 'storage', 'plan']);

export { teamStatus, teamStatusValues, type TeamStatus } from '../teams/status.js';

export const ListTeamsInput = z.object({
  query: Query,
  sort: z.enum(teamSortValues).default('created'),
  /** Unset: newest or largest first for created, members, activity, and storage; A to Z otherwise. */
  direction: z.enum(['asc', 'desc']).optional(),
  status: z.enum(teamStatusValues).optional(),
  /** Only the teams with this tag (#203), matched without case. */
  tag: Tag.optional(),
  cursor: Cursor,
  limit: Limit,
});

export const SetSuspendedInput = z.object({
  groupId: Id,
  suspended: z.boolean(),
  note: z.string().trim().max(REPORT_NOTE_MAX).optional(),
});

export const ArchiveInput = z.object({ groupId: Id, archived: z.boolean() });

/** The Super Admin Panel's Archive (#203): hidden from everyone but super admins, or restored. */
export const SetHiddenInput = z.object({ groupId: Id, hidden: z.boolean() });

export const DeleteGroupInput = z.object({
  groupId: Id,
  confirmName: z.string().max(Limits.groupNameMax + 10),
  /**
   * Whether super admins get the team-deleted email (ADMIN-9). False for
   * each team of a delete of several (#203), which sends one email for
   * them all at the end (alertTeamsDeleted).
   */
  alert: z.boolean().default(true),
});

/**
 * The teams a delete of several took away (#203), for its one email. Only
 * ids: each team's name and member count come from its deleteGroup entry in
 * the audit log, so the email says what was deleted, whatever the app sends.
 */
export const AlertTeamsDeletedInput = z.object({ groupIds: z.array(Id).min(1).max(TAG_TARGETS_MAX) });

/** The teams whose owners' emails to copy (#203). */
export const OwnerEmailsInput = z.object({ groupIds: z.array(Id).min(1).max(TAG_TARGETS_MAX) });

/** Whose tags (#203): teams' or people's. */
export const TagKindInput = z.object({ kind: z.enum(tagKindValues) });

/**
 * Tags put on and taken off teams or people (#203): up to TAG_TARGETS_MAX
 * of them at once, and something to change.
 */
export const EditTagsInput = z
  .object({
    kind: z.enum(tagKindValues),
    ids: z.array(Id).min(1).max(TAG_TARGETS_MAX),
    add: z.array(Tag).max(TAGS_PER_ITEM_MAX).default([]),
    remove: z.array(Tag).max(TAGS_PER_ITEM_MAX).default([]),
  })
  .refine((e) => e.add.length > 0 || e.remove.length > 0, { message: 'nothing-to-change' });

/** The longest team description (TEAM-5), as the rules' validGroup allows. */
export const GROUP_DESCRIPTION_MAX = 500;
/** The longest Storage path a team's logo or background may have. */
const PATH_MAX = 512;

/** A file name under one of a team's folders, as validGroup and validChatTheme match it. */
const teamFile = (groupId: string, folder: 'avatar' | 'theme', path: string) =>
  path.startsWith(`groups/${groupId}/${folder}/`) && /^[^/]+$/.test(path.slice(`groups/${groupId}/${folder}/`.length));

const StoragePath = z.string().min(1).max(PATH_MAX).nullable().optional();

/**
 * A super admin's edit to a team they aren't on (ADMIN-3): the profile and
 * settings fields its admins may write, validated as the rules' validGroup
 * and validChatTheme do (TEAM-5, CHAT-18), and the default color scheme
 * (SET-2). The logo and background are
 * uploaded first (storage.rules let super admins) and named here by path.
 * `backgroundPath` changes only the chat look's photo.
 */
export const UpdateGroupInput = z
  .object({
    groupId: Id,
    name: z.string().trim().min(1).max(Limits.groupNameMax).optional(),
    description: z.string().trim().max(GROUP_DESCRIPTION_MAX).optional(),
    color: teamColor.nullable().optional(),
    sport: z.enum(sportValues).optional(),
    timeZone: timeZoneId.optional(),
    settings: z
      .strictObject({
        membersCanCreateEvents: z.boolean().optional(),
        membersCanCreatePolls: z.boolean().optional(),
        membersCanUploadDocs: z.boolean().optional(),
        membersCanInvite: z.boolean().optional(),
        allowMaybe: z.boolean().optional(),
        defaultReminderOffsets: z
          .array(z.number().int().refine((m) => (REMINDER_OFFSETS_MINUTES as readonly number[]).includes(m)))
          .max(Limits.eventRemindersMax)
          .optional(),
      })
      .optional(),
    chatTheme: z
      .strictObject({
        // A palette color, a candy, or 'team': the team's own color, which
        // the bubbles follow as it changes (#34), as the rules allow.
        bubbleColor: z.union([teamColor, z.enum(CHAT_CANDY_COLORS), z.literal('team')]).nullable().optional(),
        background: z.enum(['plain', 'pattern', 'photo']).optional(),
        backgroundPath: StoragePath,
      })
      .optional(),
    // The team's default color scheme (SET-2), as the rules check it.
    colorScheme: PickableScheme.nullable().optional(),
    // Where team notifications start for people who join (TEAM-5,
    // NOTIF-3), as the rules check it.
    newMemberNotificationLevel: z.enum(notificationLevelValues).optional(),
    // Dues and the ledger turned on or off (TEAM-17), as the rules check
    // them.
    duesEnabled: z.boolean().optional(),
    ledgerEnabled: z.boolean().optional(),
    // Fees instead of Dues, or Dues again (#241), as the rules check it.
    duesAsFees: z.boolean().optional(),
    // Hide past event reminders on or off (#190), as the rules check it.
    hidePastReminders: z.boolean().optional(),
    // How close to an event's start a player's Can't go tells the coaches
    // and admins (#197), in hours, 0 for any time, as the rules check it.
    notGoingAlertHours: z
      .number()
      .refine((h) => (NOT_GOING_ALERT_HOURS as readonly number[]).includes(h))
      .optional(),
    // Coaches RSVP too on or off (#199), as the rules check it; the server
    // keeps when it was first turned on.
    coachesRsvp: z.boolean().optional(),
    // Pester mode on or off (#202), and how many days and hours before an
    // event it starts, as the rules check them: only a team on the plan
    // that has it turns it on or sets them.
    pesterMode: z.boolean().optional(),
    pesterDays: z
      .number()
      .refine((d) => (PESTER_DAYS as readonly number[]).includes(d))
      .optional(),
    pesterHours: z
      .number()
      .refine((h) => (PESTER_HOURS as readonly number[]).includes(h))
      .optional(),
    photoPath: StoragePath,
    backgroundPath: StoragePath,
  })
  .superRefine((g, ctx) => {
    const check = (path: string | null | undefined, folder: 'avatar' | 'theme', at: (string | number)[]) => {
      if (path && !teamFile(g.groupId, folder, path)) {
        ctx.addIssue({ code: 'custom', path: at, message: `Must be a file in groups/${g.groupId}/${folder}/.` });
      }
    };
    check(g.photoPath, 'avatar', ['photoPath']);
    check(g.backgroundPath, 'theme', ['backgroundPath']);
    check(g.chatTheme?.backgroundPath, 'theme', ['chatTheme', 'backgroundPath']);
  })
  .refine((g) => Object.entries(g).some(([k, v]) => k !== 'groupId' && v !== undefined), {
    message: 'Nothing to change.',
  });


// ---- Users (ADMIN-4) ---------------------------------------------------------

export const userFilterValues = ['added', 'active', 'disabled', 'superAdmin', 'ios', 'android', 'web'] as const;
export type UserFilter = (typeof userFilterValues)[number];

/**
 * The users field and value each filter matches ("Added" = an added
 * account that hasn't signed in), and the app they opened last (#169).
 */
export const USER_FILTER: Record<UserFilter, [field: string, value: string | boolean]> = {
  added: ['status', 'provisioned'],
  active: ['status', 'active'],
  disabled: ['status', 'disabled'],
  superAdmin: ['superAdmin', true],
  ios: ['app.platform', 'ios'],
  android: ['app.platform', 'android'],
  web: ['app.platform', 'web'],
};

/** The users list's columns, each of which it can be sorted by (ADMIN-4), App the last (#169). */
export const userSortValues = ['name', 'email', 'status', 'joined', 'lastActive', 'app', 'tags'] as const;
export type UserSort = (typeof userSortValues)[number];

export const ListUsersInput = z.object({
  query: Query,
  filter: z.enum(userFilterValues).optional(),
  /** Newest joined first unless asked: the only order Firestore pages by itself. */
  sort: z.enum(userSortValues).default('joined'),
  /** Unset: A to Z for text and status, newest first for dates. */
  direction: z.enum(['asc', 'desc']).optional(),
  /** Only the people with this tag (#203), matched without case. */
  tag: Tag.optional(),
  cursor: Cursor,
  limit: Limit,
});

/**
 * Roles an admin can give when adding someone to a team; ownership moves
 * only by transfer, and 'participant' is a direct conversation's (CHAT-19).
 */
const AddRole = z.enum(memberRoleValues).exclude(['owner', 'participant']);
const DisplayName = z.string().trim().min(1).max(50);
const Email = z.string().trim().toLowerCase().pipe(z.email()).pipe(z.string().max(200));

export const CreateUserInput = z
  .object({ email: Email, displayName: DisplayName, groupId: Id.optional(), role: AddRole.optional() })
  .refine((u) => u.role === undefined || u.groupId !== undefined, { message: 'A role needs a team.' });

export const UpdateUserInput = z
  .object({
    uid: Id,
    displayName: DisplayName.optional(),
    addToGroup: z.object({ groupId: Id, role: AddRole.default('member') }).optional(),
  })
  .refine((u) => u.displayName !== undefined || u.addToGroup !== undefined, { message: 'Nothing to change.' });

export const SetDisabledInput = z.object({ uid: Id, disabled: z.boolean() });

// ---- Audit log (ADMIN-6) -----------------------------------------------------

/** The audit log's columns, each of which it sorts by (ADMIN-6). */
export const auditSortValues = ['when', 'who', 'action', 'team', 'target'] as const;
export type AuditSort = (typeof auditSortValues)[number];

/**
 * A sorted page of the audit log, with the filters the app's own read
 * takes: a person, an action, a team, and an instant range on createdAt.
 */
export const ListAuditInput = z.object({
  actorId: Id.optional(),
  action: z.string().trim().min(1).max(64).optional(),
  groupId: Id.optional(),
  from: z.iso.datetime({ offset: true }).optional(),
  until: z.iso.datetime({ offset: true }).optional(),
  sort: z.enum(auditSortValues).default('when'),
  /** Unset: newest first for when, A to Z otherwise. */
  direction: z.enum(['asc', 'desc']).optional(),
  cursor: Cursor,
  limit: Limit,
});
export const SetSuperAdminInput = z.object({ uid: Id, superAdmin: z.boolean() });

// ---- Players (ADMIN-3) -------------------------------------------------------

/** A player's optional text (number, position): trimmed, and blank saves as none. */
const PlayerText = (max: number) =>
  z
    .string()
    .trim()
    .max(max)
    .nullable()
    .optional()
    .transform((v) => (v === undefined ? undefined : v || null));

/**
 * A super admin's edit to a player on a team they aren't on (ADMIN-3):
 * only a name, number, position, and walk-up song (PLAYER-10), within the
 * rules' validPlayer limits.
 */
export const UpdatePlayerInput = z
  .object({
    playerId: Id,
    displayName: z.string().trim().min(1).max(60).optional(),
    jerseyNumber: PlayerText(4),
    position: PlayerText(30),
    walkUpSong: PlayerText(Limits.walkUpSongMax),
  })
  .refine(
    (p) =>
      p.displayName !== undefined ||
      p.jerseyNumber !== undefined ||
      p.position !== undefined ||
      p.walkUpSong !== undefined,
    { message: 'Nothing to change.' },
  );

// ---- Reports (ADMIN-5) -------------------------------------------------------

export const ListReportsInput = z.object({
  status: z.enum(reportStatusValues).default('open'),
  cursor: Cursor,
  limit: Limit,
});

export const reportActionValues = ['deleteContent', 'removeMember', 'disableUser', 'suspendTeam', 'dismiss'] as const;
export type ReportAction = (typeof reportActionValues)[number];

export const ResolveReportInput = z.object({
  reportId: Id,
  action: z.enum(reportActionValues),
  note: z.string().trim().min(1).max(REPORT_NOTE_MAX),
});

/**
 * What a report's resolution records for [action] (ARCH §6.2
 * reports.resolution), or null when the action can't apply: a reported
 * person has no content to delete.
 */
export function resolutionFor(
  action: ReportAction,
  targetType: string,
): 'deletedMessage' | 'deletedDocument' | 'removedMember' | 'disabledUser' | 'suspendedTeam' | 'none' | null {
  switch (action) {
    case 'deleteContent':
      return targetType === 'message' ? 'deletedMessage' : targetType === 'document' ? 'deletedDocument' : null;
    case 'removeMember':
      return 'removedMember';
    case 'disableUser':
      return 'disabledUser';
    case 'suspendTeam':
      return 'suspendedTeam';
    case 'dismiss':
      return 'none';
  }
}

// ---- Platform settings (ADMIN-7) ---------------------------------------------

export const bannerSeverityValues = ['info', 'warning', 'critical'] as const;

/**
 * The schemes the website can be shown in (#192): the app's twelve, by
 * their stored values, which are the twelve `website/scheme.js` knows
 * (`tools/make_web_schemes.py`), where Sky Blue is `skyblue`
 * (functions/src/site/service.ts).
 */
export const websiteSchemeValues = [
  'army',
  'dark',
  'light',
  'sky',
  'candypop',
  'wildcat',
  'purplegold',
  'graphite',
  'navy',
  'darkarmy',
  'deserttan',
  'sugarrush',
] as const;

export const UpdateConfigInput = z.object({
  // Whether anyone can create teams. Kill switches' teamCreation took it
  // over (#206): a panel from before them still sends it, and it's kept
  // in step with the switch; one from after leaves it out.
  allowUserGroupCreation: z.boolean().optional(),
  // Nobody can be on more than groupsPerUserMax teams, so a higher daily
  // limit would mean nothing.
  maxGroupsCreatedPerUserPerDay: z.number().int().min(1).max(Limits.groupsPerUserMax),
  defaultStorageQuotaMb: z.number().int().min(1).max(Limits.storageQuotaMaxMb),
  // storage.rules refuse files over Limits.maxUploadMb whatever this says.
  maxUploadMb: z.number().int().min(1).max(Limits.maxUploadMb),
  supportEmail: Email,
  // ADMIN-9: email super admins about new accounts and teams. Optional, so
  // an admin panel from before it still saves (and leaves it as it was).
  emailAdminAlerts: z.boolean().optional(),
  // #47: the email plan's daily limit for this project, every email
  // counted. Optional, so an admin panel from before it still saves.
  emailsPerDay: z.number().int().min(1).max(Limits.emailsPerDayMax).optional(),
  // #142: the color scheme people who haven't picked one see; null is the
  // app's own (Black). Optional, so an admin panel from before it still
  // saves (and leaves it as it was).
  defaultScheme: PickableScheme.nullable().optional(),
  // #192: the color scheme the website is in for a visitor who hasn't
  // picked one; null is the pages' own (Army green). Optional, so an admin
  // panel from before it still saves (and leaves it as it was).
  websiteScheme: z.enum(websiteSchemeValues).nullable().optional(),
  announcementBanner: z
    .object({
      text: z.string().trim().min(1).max(BANNER_TEXT_MAX),
      severity: z.enum(bannerSeverityValues),
      // ISO 8601, e.g. "2026-11-01T00:00:00.000Z"; shown until then.
      expiresAt: z.iso.datetime({ offset: true }),
    })
    .nullable(),
});
export type AppConfigInput = z.infer<typeof UpdateConfigInput>;

/** config/app's fields for [input] (ARCH §6.2), with the banner's end as a Timestamp. */
export function configFields(input: AppConfigInput): Record<string, unknown> {
  const { allowUserGroupCreation, emailAdminAlerts, emailsPerDay, defaultScheme, websiteScheme, ...rest } = input;
  return {
    ...rest,
    ...(allowUserGroupCreation === undefined ? {} : { allowUserGroupCreation }),
    ...(emailAdminAlerts === undefined ? {} : { emailAdminAlerts }),
    ...(emailsPerDay === undefined ? {} : { emailsPerDay }),
    ...(defaultScheme === undefined ? {} : { defaultScheme }),
    ...(websiteScheme === undefined ? {} : { websiteScheme }),
    announcementBanner: input.announcementBanner && {
      text: input.announcementBanner.text,
      severity: input.announcementBanner.severity,
      expiresAt: Timestamp.fromDate(new Date(input.announcementBanner.expiresAt)),
    },
  };
}

/** One platform's minimum, `0.0.0` for none. */
const MinVersion = z.string().regex(VERSION_PATTERN);

/**
 * ADMIN-13 (#193): the oldest version of each app that may still open.
 * All three at once, as the page saves them together. Each is checked
 * again against what that platform's drop-down offers before anything is
 * published (min_versions_service.ts).
 */
export const SetMinVersionsInput = z.object({ ios: MinVersion, android: MinVersion, web: MinVersion });

// ---- Shapes the app reads ----------------------------------------------------

/** A Firestore Timestamp as ISO 8601 (the callables' date format, as in Media), else null. */
export function iso(value: unknown): string | null {
  return value instanceof Timestamp ? value.toDate().toISOString() : null;
}

/** [data] with every Timestamp in it as ISO 8601, so it travels as plain JSON. */
export function plain(data: unknown): unknown {
  if (data instanceof Timestamp) return data.toDate().toISOString();
  if (Array.isArray(data)) return data.map(plain);
  if (data && typeof data === 'object') {
    return Object.fromEntries(Object.entries(data).map(([k, v]) => [k, plain(v)]));
  }
  return data;
}

/** The end of a prefix range: every string that starts with [prefix] sorts below it. */
export function prefixEnd(prefix: string): string {
  return `${prefix}`;
}
