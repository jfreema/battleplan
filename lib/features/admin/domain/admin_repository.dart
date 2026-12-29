import 'package:battleplan/core/camp_theme.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/domain/min_versions.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/dues/domain/due_tags.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/plans.dart';

/// Owns `auditLogs`, `config`, and the admin callables (ARCH §5.2). Every
/// call but [watchConfig] is for super admins only; the server checks the
/// `superAdmin` claim and writes the audit entries (ADMIN-8).
abstract interface class AdminRepository {
  /// ADMIN-1 totals.
  Future<AdminTotals> totals();

  /// A page of teams (ADMIN-2), after [after] when given.
  Future<AdminPage<AdminTeamRow>> listTeams(
    AdminTeamQuery query, {
    PageCursor? after,
    int limit,
  });

  /// ADMIN-3: the team's people, players, live invites, and content counts.
  Future<AdminTeamDetail> team(GroupId id);

  /// Records that a super admin opened the team's tabs ("Viewing as super
  /// admin", ADMIN-3) in the audit log.
  Future<void> openGroup(GroupId id);

  /// Suspends the team (members see "This team has been suspended") or
  /// lifts it (ADMIN-3).
  Future<void> setGroupSuspended(
    GroupId id, {
    required bool suspended,
    String? note,
  });

  /// Makes the team read-only, or undoes it (ADMIN-3, TEAM-9): the
  /// owner's archive, which the server calls `archived`.
  Future<void> setGroupArchived(GroupId id, {required bool archived});

  /// Archives the team from the panel, or restores it (#203, ADMIN-17):
  /// archived, it's gone for everyone on it, as if deleted, and only
  /// super admins see it, while nothing in it changes. Audited.
  Future<void> setGroupHidden(GroupId id, {required bool hidden});

  /// Each team's owner and their email (#203), for Copy owners' emails.
  /// At most [adminTagTargetsMax] teams a call.
  Future<List<AdminOwnerEmail>> ownerEmails(List<GroupId> ids);

  /// Every tag on teams or people (#203), A to Z, with how many have it.
  Future<List<AdminTag>> tags(AdminTagKind kind);

  /// Puts [add] on and takes [remove] off each of [ids] (#203): team ids
  /// or uids, by [kind], at most [adminTagTargetsMax] a call. Audited for
  /// each one that changed. Returns how many changed.
  Future<int> editTags(
    AdminTagKind kind,
    List<String> ids, {
    List<String> add,
    List<String> remove,
  });

  /// Turns the special edition color scheme [scheme] on for the team, or
  /// with null turns off the one that's on (#200): everyone sees the team
  /// in it, over the team's default and their own pick, until it's turned
  /// off, which puts those back. Audited.
  Future<void> setSpecialScheme(GroupId id, TeamScheme? scheme);

  /// The teams with a special edition color scheme on (#200), by name.
  Future<List<AdminSpecialTeam>> specialTeams();

  /// Puts the team on [plan] (#201): Free, Pro or Premium. A feature the
  /// new plan hasn't got is turned off (the special edition color scheme
  /// that's on, Pester mode), and a team without its own storage limit
  /// takes the new plan's (#205). Audited.
  Future<void> setPlan(GroupId id, TeamPlan plan);

  /// Changes what [plan] has (#205): [settings]' features and limits, for
  /// every team on it at once. A feature it no longer has is turned off on
  /// its teams that have it on, and its storage limit is every team's on
  /// it without its own. Audited.
  Future<PlanSaveResult> savePlan(TeamPlan plan, PlanSettings settings);

  /// How many teams and basic groups are on each plan (#205).
  Future<Map<TeamPlan, int>> planCounts();

  /// Turns the kill switch [which] on ([on], which stops what it names) or
  /// off (#206, ADMIN-20), for everyone at once. One that's already where
  /// it's asked to be stays as it is, keeping when it went on. Audited.
  /// The result is how many teams and conversations were marked or
  /// unmarked, for uploads.
  Future<int> setKillSwitch(KillSwitch which, {required bool on});

  /// Permanently deletes the team; [confirmName] must match its name.
  /// With [alert] false, super admins aren't emailed about it (ADMIN-9):
  /// a delete of several (#203) sends one email at the end, with
  /// [alertTeamsDeleted].
  Future<void> deleteGroup(GroupId id, String confirmName, {bool alert});

  /// Emails super admins once about the teams of [ids] that a delete of
  /// several took away (#203, ADMIN-9). At most [adminTagTargetsMax].
  Future<void> alertTeamsDeleted(List<GroupId> ids);

  /// Edits the profile, settings, chat look, or default color scheme of a
  /// team the super admin isn't an admin of (ADMIN-3, TEAM-5, CHAT-18,
  /// SET-2), with the limits its own
  /// admins have, and audited. [photoPath] names a logo already uploaded to
  /// the team's `avatar/` folder; a chat background photo is in
  /// [chatTheme], uploaded to its `theme/` folder. [clearColorScheme] sets
  /// the default color scheme to System default (none, #73).
  Future<void> updateGroup(
    GroupId id, {
    String? name,
    String? description,
    String? color,
    Sport? sport,
    String? timeZone,
    GroupSettings? settings,
    ChatTheme? chatTheme,
    TeamScheme? colorScheme,
    bool clearColorScheme = false,
    NotificationLevel? newMemberNotificationLevel,
    bool? duesEnabled,
    bool? ledgerEnabled,
    bool? duesAsFees,
    bool? hidePastReminders,
    int? notGoingAlertHours,
    bool? coachesRsvp,
    bool? pesterMode,
    int? pesterDays,
    int? pesterHours,
    String? photoPath,
  });

  /// Edits a player's name and number on a team the super admin isn't an
  /// admin of (ADMIN-3, PLAYER-2), audited. A blank number clears it.
  Future<void> updatePlayer(
    PlayerId id, {
    required String name,
    String? jerseyNumber,
    String? walkUpSong,
  });

  /// A page of people (ADMIN-4), after [after] when given.
  Future<AdminPage<AdminUserRow>> listUsers(
    AdminUserQuery query, {
    PageCursor? after,
    int limit,
  });

  /// ADMIN-4 details for one person.
  Future<AdminUserDetail> user(UserId uid);

  /// Creates an account and sends its setup email (AUTH-6), optionally
  /// adding it to [groupId] as [role]. Returns the new uid, and whether the
  /// address is one BattlePlan never emails (#215), so no email went.
  Future<({UserId uid, bool emailBlocked})> createUser({
    required String email,
    required String displayName,
    GroupId? groupId,
    MemberRole? role,
  });

  /// Renames the person everywhere (SET-1).
  Future<void> renameUser(UserId uid, String displayName);

  /// Adds the person to a team as [role] (member or admin).
  Future<void> addUserToGroup(UserId uid, GroupId groupId, MemberRole role);

  /// Disables (and signs out) or enables an account (AUTH-11).
  Future<void> setUserDisabled(UserId uid, {required bool disabled});

  /// Signs the person out on every device.
  Future<void> revokeSessions(UserId uid);

  /// Emails a password reset link. Nobody ever sees or sets the password
  /// (AUTH-6, ADMIN-8).
  Future<void> sendPasswordReset(UserId uid);

  /// Deletes the account as AUTH-10 does. Throws LastSuperAdmin for the
  /// last super admin, InvalidInput for yourself.
  Future<void> deleteUser(UserId uid);

  /// Grants or revokes super admin. Throws LastSuperAdmin when revoking
  /// the last one.
  Future<void> setSuperAdmin(UserId uid, {required bool superAdmin});

  /// A page of reports from every team (ADMIN-5), newest first.
  Future<AdminPage<AdminReport>> listReports(
    ReportStatus status, {
    PageCursor? after,
    int limit,
  });

  /// Acts on a report and closes it with [note] (ADMIN-5).
  Future<void> resolveReport(
    String reportId,
    AdminReportAction action,
    String note,
  );

  /// A page of the audit log, newest first (ADMIN-6).
  Future<AdminPage<AuditEntry>> auditLog(
    AuditFilter filter, {
    PageCursor? after,
    int limit,
  });

  /// A page of Email problems, newest first (ADMIN-14, #39): every email
  /// that failed in the last 90 days.
  Future<AdminPage<EmailFailure>> emailFailures({PageCursor? after, int limit});

  /// One email problem, or null when it's gone (they're kept 90 days):
  /// the one a notification opens, when it isn't on the first page.
  Future<EmailFailure?> emailFailure(String id);

  /// The addresses BattlePlan never emails (ADMIN-21, #215).
  Future<BlockedEmails> blockedEmails();

  /// Puts what was typed on the list of addresses never emailed (#215): an
  /// address, `*@example.com` or `*example.com`. Returns the entry as the
  /// server keeps it, and the list. Audited. Throws ActionRefused with
  /// `not-an-address`, `already-blocked`, `list-full`, or `common-domain`
  /// for everyone at a big email provider, unless [sure].
  Future<({String pattern, BlockedEmails list})> blockEmail(
    String typed, {
    bool sure,
  });

  /// Takes the entry [pattern] off the list, and returns the list. Audited.
  Future<BlockedEmails> unblockEmail(String pattern);

  /// Platform settings, live. Everyone signed in reads them, for the
  /// announcement banner (ADMIN-7).
  Stream<AppConfig> watchConfig();

  /// Saves platform settings (ADMIN-7). Returns how many teams the storage
  /// limit moved, as it's every team's that doesn't have its own.
  Future<int> updateConfig(AppConfig config);

  /// Saves what a super admin changed in a Boot Camp Mix [scheme] (#88):
  /// [theme]'s colors and header background (#91) replace what was saved
  /// for it in `config/app.campThemes`, and anything not in it is as the
  /// scheme ships. Refused with `unreadable-theme` when a color would be
  /// nearly the same as what it sits on.
  Future<void> saveCampTheme(TeamScheme scheme, CampTheme theme);

  /// Puts a Boot Camp Mix [scheme] back as it ships (#88).
  Future<void> resetCampTheme(TeamScheme scheme);

  /// Saves a Boot Camp Mix [scheme]'s twelve custom colors (#128) in place
  /// of what was saved, in `config/app.campCustomColors`; every slot empty
  /// takes them away. Its look is untouched.
  Future<void> saveCampCustomColors(TeamScheme scheme, CampCustomColors colors);

  /// Saves the dues tags' words, colors and days for everyone (#176) in
  /// place of what was saved, in `config/app.dueTags`; as the app ships
  /// takes them away. Refused when a value is out of range.
  Future<void> saveDueTags(DueTagSettings tags);

  /// The oldest version of each app that may still open, and what each
  /// may be set to (ADMIN-13, #193). They're kept in Firebase Remote
  /// Config, which every app checks when it opens.
  Future<MinVersionSettings> minVersions();

  /// Publishes [versions] as the minimums (ADMIN-13) and returns them as
  /// they stand. Refused with `min-versions-changed` when someone changed
  /// them meanwhile, with `min-versions-not-set-up` when the server may
  /// not use Remote Config, and as invalid for a version its platform's
  /// list doesn't offer.
  Future<MinVersionSettings> setMinVersions(
    Map<DevicePlatform, String> versions,
  );
}
