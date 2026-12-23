import 'package:battleplan/core/camp_theme.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/theme_override.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/dues/domain/due_tags.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/safety/domain/safety.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'admin.freezed.dart';

/// The longest announcement banner (ADMIN-7).
const int announcementTextMax = Limits.announcementBannerMax;

/// The longest note a report resolution saves (ADMIN-5).
const int reportNoteMax = Limits.reportNoteMax;

/// The most rows one admin list call returns (ADMIN-2, ADMIN-4, ADMIN-5).
const int adminPageSize = 50;

/// The longest tag a super admin can put on a team or a person (#203).
const int adminTagLengthMax = Limits.adminTagLengthMax;

/// The most tags one team or person can have (#203).
const int adminTagsPerItemMax = Limits.adminTagsPerItemMax;

/// The most teams one call of a bulk action takes (#203): more are sent
/// in batches of this many.
const int adminTagTargetsMax = Limits.adminTagTargetsMax;

/// The most rows one page of Email problems reads (ADMIN-14).
const int emailFailurePageSize = Limits.emailFailurePageSize;

/// A page of admin rows and where the next one starts (ARCH §5.3).
typedef AdminPage<T> = ({List<T> items, PageCursor? next});

/// ADMIN-1: the platform's totals, from count and sum aggregations.
@freezed
abstract class AdminTotals with _$AdminTotals {
  const factory({
    @Default(0) int users,
    @Default(0) int teams,

    /// Teams created in the last 7 days.
    @Default(0) int newTeams,

    /// Teams with a message in the last 7 days.
    @Default(0) int activeTeams,

    /// Messages sent in the last 7 days.
    @Default(0) int messages,

    /// Bytes stored across every team.
    @Default(0) int storageBytes,
    @Default(0) int openReports,

    /// Emails that failed in the last 7 days (ADMIN-14, #39); 0 from a
    /// server before it.
    @Default(0) int emailProblems,

    /// Emails so far today (UTC), of the day's budget, and where bulk
    /// emails (invites, "added to team" notes, RSVP emails) stop (#47).
    @Default(0) int emailsToday,
    @Default(0) int emailBudget,
    @Default(0) int emailBulkLimit,

    /// Today's address lookups at Google (#165), counted by the server,
    /// and the day's most; 0 from a server before #166. A day here is
    /// Google's: midnight to midnight Pacific.
    @Default(0) int placeLookups,
    @Default(0) int placeLookupsMax,

    /// Today's place searches as Google counts them, a few minutes
    /// behind, and the day's most (#166); null when Google's count can't
    /// be read.
    int? placeSearches,
    @Default(0) int placeSearchesMax,

    /// Each version of each app people opened in the last 30 days, and how
    /// many (#169): Android, iOS, then Web, each newest first. Null from a
    /// server before it.
    List<AdminVersionCount>? versions,
  }) = _AdminTotals;
}

/// An app someone opened (#169): its platform, version and build, and
/// when.
@freezed
abstract class AdminAppSeen with _$AdminAppSeen {
  const factory({
    required DevicePlatform platform,

    /// "1.5.4"
    required String version,

    /// "661", or blank for a build that has none.
    @Default('') String build,
    DateTime? at,
  }) = _AdminAppSeen;
}

/// One version of one app, and how many people opened it in the last 30
/// days (#169), each person once however many phones they have on it.
@freezed
abstract class AdminVersionCount with _$AdminVersionCount {
  const factory({
    required DevicePlatform platform,
    required String version,
    @Default('') String build,
    @Default(0) int people,
  }) = _AdminVersionCount;
}

/// The teams list's columns, in the table's order, each of which it sorts
/// by (ADMIN-2). Created is the default: newest first.
enum AdminTeamSort {
  name,
  sport,
  owner,
  members,
  activity,
  storage,
  status,
  created,

  /// The team's tags (#203), A to Z, with untagged teams last.
  tags,

  /// The team's plan (#201, #204): Premium, Pro, then Free to start. A
  /// column the table's Columns can add.
  plan;

  /// Which way a column sorts when first picked: A to Z for text,
  /// status and tags, newest, largest or highest plan first otherwise.
  bool get ascendingFirst =>
      this == name ||
      this == sport ||
      this == owner ||
      this == status ||
      this == tags;
}

/// A team's state in the admin panel (ADMIN-2), as the server decides it:
/// hidden wins over suspended, which wins over archived.
///
/// [archived] is the owner's archive (TEAM-9): read-only, still on its
/// people's Teams, which the panel calls Read-only. [hidden] is the
/// panel's own Archive (#203, ADMIN-17): gone for everyone on the team,
/// as if deleted, until a super admin restores it. The server's names are
/// `archived` and `hidden`.
///
/// In the order the panel's filter lists them.
enum TeamStatus { active, hidden, archived, suspended }

/// A tag in use (#203), with how many teams or people have it.
@freezed
abstract class AdminTag with _$AdminTag {
  const factory({required String tag, @Default(0) int count}) = _AdminTag;
}

/// Whose tags (#203): teams' or people's.
enum AdminTagKind { team, user }

/// A team's owner and their email (#203), for Copy owners' emails.
@freezed
abstract class AdminOwnerEmail with _$AdminOwnerEmail {
  const factory({
    required GroupId groupId,
    @Default('') String name,
    @Default('') String ownerName,

    /// Null when the owner has no email the server knows.
    String? email,
  }) = _AdminOwnerEmail;
}

/// The teams list's search, sort, and filter (ADMIN-2).
@freezed
abstract class AdminTeamQuery with _$AdminTeamQuery {
  const factory({
    /// A name prefix; blank lists every team.
    @Default('') String query,
    @Default(AdminTeamSort.created) AdminTeamSort sort,
    @Default(false) bool ascending,

    /// Null shows every status.
    TeamStatus? status,

    /// Only teams with this tag (#203); null shows every team.
    String? tag,
  }) = _AdminTeamQuery;
}

/// One row of the teams list (ADMIN-2).
@freezed
abstract class AdminTeamRow with _$AdminTeamRow {
  const factory({
    required GroupId id,
    required String name,
    @Default(Sport.other) Sport sport,
    String? ownerId,
    @Default('') String ownerName,
    @Default(0) int memberCount,
    DateTime? lastMessageAt,
    @Default(0) int storageBytes,
    @Default(0) int storageQuotaBytes,
    @Default(TeamStatus.active) TeamStatus status,
    DateTime? createdAt,

    /// The team's plan (#201), which decides whether a special edition
    /// color scheme can be turned on for it.
    @Default(TeamPlan.free) TeamPlan plan,

    /// A super admin's tags on the team (#203), A to Z.
    @Default(<String>[]) List<String> tags,

    /// The owner's email (#204), or null when the server knows none, or
    /// is from before it sent one.
    String? ownerEmail,

    /// Whether the owner's email looks like one of Google Play's test
    /// accounts (#204), as the server judges it with the same rule as
    /// likelyPlayTestAccount, never for the App Review demo's teams. A
    /// label only: the team is like any other.
    @Default(false) bool playTest,
  }) = _AdminTeamRow;
}

/// A team with a special edition color scheme on (#200), on the special
/// edition's page: which one, and since when.
@freezed
abstract class AdminSpecialTeam with _$AdminSpecialTeam {
  const factory({
    required GroupId id,
    required String name,
    required TeamScheme scheme,
    DateTime? since,
  }) = _AdminSpecialTeam;
}

/// An invite that still works, on a team's admin page (ADMIN-3).
@freezed
abstract class AdminInvite with _$AdminInvite {
  const factory({
    required String code,

    /// True for the team's reusable link, false for an email invite.
    @Default(true) bool isLink,
    String? email,
    @Default(0) int useCount,
    int? maxUses,
    DateTime? expiresAt,
    DateTime? createdAt,
  }) = _AdminInvite;
}

/// One of a team's latest messages, for review on its admin page
/// (ADMIN-3 Content). Deleting it goes through deleteMessage, which audits
/// it.
@freezed
abstract class AdminMessage with _$AdminMessage {
  const factory({
    required String id,
    @Default('') String authorName,
    @Default('') String text,
    @Default(0) int photoCount,
    DateTime? createdAt,
  }) = _AdminMessage;
}

/// ADMIN-3: what the team's own documents don't say. The team itself is
/// read live from `groups`.
@freezed
abstract class AdminTeamDetail with _$AdminTeamDetail {
  const factory({
    required GroupId id,
    @Default('') String ownerName,

    /// The owner's email (#203): their profile's, else their sign-in's;
    /// null when there's none.
    String? ownerEmail,
    @Default(TeamStatus.active) TeamStatus status,
    DateTime? createdAt,

    /// A super admin's tags on the team (#203), A to Z.
    @Default(<String>[]) List<String> tags,

    /// Everyone on the team, with their roles.
    @Default(<Membership>[]) List<Membership> members,

    /// The players (active and pending) and their links, as the player or
    /// a guardian.
    @Default(<Player>[]) List<Player> players,
    @Default(<GuardianLink>[]) List<GuardianLink> guardians,
    @Default(<AdminInvite>[]) List<AdminInvite> invites,

    /// The latest messages, newest first, to review (ADMIN-3 Content).
    @Default(<AdminMessage>[]) List<AdminMessage> recentMessages,
    @Default(0) int eventCount,
    @Default(0) int documentCount,
    @Default(0) int pollCount,
  }) = _AdminTeamDetail;
}

/// The users list's filters (ADMIN-4). "Added" is an account someone
/// added by email that hasn't signed in yet; iOS, Android and Web, the app
/// they opened last (#169).
enum AdminUserFilter { added, active, disabled, superAdmin, ios, android, web }

/// The users list's columns, each of which it sorts by (ADMIN-4).
enum AdminUserSort {
  name,
  email,
  status,
  joined,
  lastActive,

  /// The app they opened last (#169): Android, iOS, then Web, and each by
  /// version and build.
  app,

  /// Their tags (#203), A to Z, with untagged people last.
  tags;

  /// Which way a column sorts when first picked: A to Z for text, status,
  /// the app and tags, newest first for dates.
  bool get ascendingFirst => this != joined && this != lastActive;
}

/// The users list's search, filter, and sort (ADMIN-4). Newest joined
/// first by default.
@freezed
abstract class AdminUserQuery with _$AdminUserQuery {
  const factory({
    /// A name or email prefix; blank lists everyone.
    @Default('') String query,
    AdminUserFilter? filter,
    @Default(AdminUserSort.joined) AdminUserSort sort,
    @Default(false) bool ascending,

    /// Only people with this tag (#203); null shows everyone.
    String? tag,
  }) = _AdminUserQuery;
}

/// One row of the users list (ADMIN-4).
@freezed
abstract class AdminUserRow with _$AdminUserRow {
  const factory({
    required UserId uid,
    @Default('') String displayName,
    String? email,
    @Default(UserStatus.active) UserStatus status,
    @Default(false) bool superAdmin,
    DateTime? createdAt,
    DateTime? lastActiveAt,

    /// The app they opened last (#169); null until an app has said.
    AdminAppSeen? app,

    /// A super admin's tags on them (#203), A to Z.
    @Default(<String>[]) List<String> tags,

    /// How they sign in (#204): password, google.com, apple.com or
    /// emailLink, as their page lists them; empty from a server before.
    @Default(<String>[]) List<String> signInMethods,
  }) = _AdminUserRow;
}

/// One of a person's teams, with their role there (ADMIN-4).
@freezed
abstract class AdminUserTeam with _$AdminUserTeam {
  const factory({
    required GroupId groupId,
    @Default('') String name,
    @Default(MemberRole.member) MemberRole role,
  }) = _AdminUserTeam;
}

/// ADMIN-4 details: the profile, how they sign in, their teams, and each
/// phone or browser they've opened the app on (#169), the last first.
@freezed
abstract class AdminUserDetail with _$AdminUserDetail {
  const factory({
    required AdminUserRow user,

    /// `password`, `google.com`, `apple.com`.
    @Default(<String>[]) List<String> signInMethods,
    @Default(<AdminUserTeam>[]) List<AdminUserTeam> teams,
    @Default(<AdminAppSeen>[]) List<AdminAppSeen> apps,
  }) = _AdminUserDetail;
}

/// A report in the super-admin queue (ADMIN-5): what was reported, by
/// whom, and on which team.
@freezed
abstract class AdminReport with _$AdminReport {
  const factory({
    required String id,
    required GroupId groupId,
    @Default('') String groupName,

    /// Reported in a direct conversation (CHAT-19), not a team: no team to
    /// open, remove anyone from, or suspend.
    @Default(false) bool direct,
    @Default(ReportTargetType.message) ReportTargetType targetType,
    @Default('') String targetId,
    @Default(ReportReason.other) ReportReason reason,

    /// The person it's about, and a copy of what was reported.
    @Default('') String subjectId,
    @Default('') String subjectName,
    @Default('') String excerpt,
    String? details,
    @Default('') String reporterId,
    @Default('') String reporterName,
    @Default(ReportStatus.open) ReportStatus status,

    /// How it was closed, and the super admin's note.
    String? resolution,
    String? note,
    DateTime? createdAt,
  }) = _AdminReport;
}

/// What a super admin does about a report (ADMIN-5). Each saves a note.
enum AdminReportAction {
  /// The reported message or document. Not for a reported person.
  deleteContent,
  removeMember,
  disableUser,
  suspendTeam,
  dismiss,
}

/// The actions that fit [report]: a reported person has no content to
/// delete, and a direct conversation (CHAT-19) has no team to remove them
/// from or suspend.
List<AdminReportAction> reportActionsFor(AdminReport report) => [
  for (final a in AdminReportAction.values)
    if ((a != AdminReportAction.deleteContent ||
            report.targetType != ReportTargetType.user) &&
        !(report.direct &&
            (a == AdminReportAction.removeMember ||
                a == AdminReportAction.suspendTeam)))
      a,
];

/// The actor id of what the server does by itself, the one-time changes to
/// data (SYSTEM_ACTOR in functions/src/teams/migrations.ts). It is stored in
/// the entries, so it keeps the name's old spelling (#120); the log shows
/// the app's name for it.
const systemActorId = 'Battleplan';

/// One audit log entry (ADMIN-6): who did what, on which team, when, and
/// the values before and after.
@freezed
abstract class AuditEntry with _$AuditEntry {
  const factory({
    required String id,
    required String actorId,
    required String action,
    GroupId? groupId,
    @Default('') String targetType,
    @Default('') String targetId,
    Map<String, Object?>? before,
    Map<String, Object?>? after,
    DateTime? createdAt,
  }) = _AuditEntry;
}

/// What a failed email was for (ADMIN-14): the server's kinds, by their
/// stored names, and [other] for one this build doesn't know.
enum EmailFailureKind {
  setup,
  accountSetup,
  passwordReset,
  securityNotice,
  superAdminAlert,
  invite,
  addedToTeam,
  rsvpReminder,
  other;

  /// The kind stored as [name], or [other].
  static EmailFailureKind parse(String? name) =>
      values.asNameMap()[name] ?? other;
}

/// One email that failed (ADMIN-14, #39), kept 90 days: what it was, who
/// it was to, which team it was about, who caused it, and why, in plain
/// words with the provider's or Firebase's own code and message beside
/// them. What its sender didn't know is null.
@freezed
abstract class EmailFailure with _$EmailFailure {
  const factory({
    required String id,
    required EmailFailureKind kind,

    /// The address it was to.
    required String to,

    /// The person it was to, when they have an account.
    UserId? uid,
    String? name,
    GroupId? groupId,
    String? teamName,

    /// Who caused it: the admin who added someone, whoever sent an invite.
    UserId? byUid,
    String? byName,

    /// The error in plain words: "The day's email limit was reached."
    @Default('') String plain,

    /// The provider's HTTP status or Firebase's code, '' when there's none.
    @Default('') String code,

    /// The raw error message, cut to 300 characters.
    @Default('') String message,
    DateTime? createdAt,
  }) = _EmailFailure;
}

/// One entry on the list of addresses BattlePlan never emails (ADMIN-21,
/// #215), as a super admin put it there. [pattern] is one of three things,
/// in lower case, which the server checks and matches:
///
/// - `pat@example.com`: that one address.
/// - `*@example.com`: everyone at example.com, not its subdomains.
/// - `*example.com`: everyone at example.com and at its subdomains, but
///   not at a longer name with the same end (notexample.com).
@freezed
abstract class BlockedEmail with _$BlockedEmail {
  const factory({
    required String pattern,

    /// Who put it there, and when.
    UserId? by,
    DateTime? at,
  }) = _BlockedEmail;

  const new _();

  /// The domain it blocks everyone at, or null for one address.
  String? get domain => pattern.startsWith('*@')
      ? pattern.substring(2)
      : pattern.startsWith('*')
      ? pattern.substring(1)
      : null;

  /// Whether [domain]'s subdomains are blocked with it.
  bool get subdomains => pattern.startsWith('*') && !pattern.startsWith('*@');
}

/// Every address BattlePlan never emails (ADMIN-21, #215): what super
/// admins put on the list, newest first, and what's always on it (the
/// domains set aside for tests and examples), which can't be taken off.
@freezed
abstract class BlockedEmails with _$BlockedEmails {
  const factory({
    @Default(<BlockedEmail>[]) List<BlockedEmail> entries,
    @Default(<BlockedEmail>[]) List<BlockedEmail> always,
  }) = _BlockedEmails;
}

/// The audit log's columns, in the table's order, each of which it sorts
/// by (ADMIN-6). When is the default: newest first.
enum AuditSort {
  when,
  who,
  action,
  team,
  target;

  /// Which way a column sorts when first picked: newest first for When, A
  /// to Z otherwise.
  bool get ascendingFirst => this != when;
}

/// The audit log's filters (ADMIN-6), each one left empty matching all,
/// and its sort.
@freezed
abstract class AuditFilter with _$AuditFilter {
  const factory({
    String? actorId,
    String? action,
    GroupId? groupId,

    /// From the instant [from] up to [until]: the start of the first day
    /// picked and the start of the day after the last, in the viewer's
    /// zone (SET-7).
    DateTime? from,
    DateTime? until,
    @Default(AuditSort.when) AuditSort sort,
    @Default(false) bool ascending,
  }) = _AuditFilter;

  const new _();

  /// Newest first, which the app reads from Firestore itself; any other
  /// sort comes sorted from adminListAudit.
  bool get newestFirst => sort == AuditSort.when && !ascending;

  /// No filter is set (the sort doesn't count).
  bool get isEmpty =>
      actorId == null &&
      action == null &&
      groupId == null &&
      from == null &&
      until == null;
}

/// How loud the announcement banner is (ADMIN-7).
enum BannerSeverity { info, warning, critical }

/// A message for everyone at the top of the app until [expiresAt]
/// (ADMIN-7).
@freezed
abstract class Announcement with _$Announcement {
  const factory({
    required String text,
    required BannerSeverity severity,
    required DateTime expiresAt,
  }) = _Announcement;

  const new _();

  /// Still to be shown at [now].
  bool isLiveAt(DateTime now) =>
      text.trim().isNotEmpty && expiresAt.isAfter(now);
}

/// Platform settings (ADMIN-7, ARCH §6.2 `config/app`). A missing field
/// reads as the shared default.
@freezed
abstract class AppConfig with _$AppConfig {
  const factory({
    @Default(Limits.groupsCreatedPerUserPerDay)
    int maxGroupsCreatedPerUserPerDay,
    @Default(Limits.defaultStorageQuotaMb) int defaultStorageQuotaMb,
    @Default(Limits.maxUploadMb) int maxUploadMb,
    @Default('') String supportEmail,

    /// Email super admins when someone finishes signing up and when a team
    /// is created or deleted (ADMIN-9).
    @Default(true) bool emailAdminAlerts,

    /// The email plan's daily limit for this project, every email counted
    /// (#47); null until set, when the server uses this project's default
    /// ([defaultEmailsPerDay]).
    int? emailsPerDay,

    /// The color scheme people who haven't picked one see (#142,
    /// `config/app.defaultScheme`): new accounts, mostly. Null is the
    /// app's own (Black, `defaultTeamScheme`). A person's own pick always
    /// wins.
    TeamScheme? defaultScheme,

    /// The color scheme the website is in for a visitor who hasn't picked
    /// one there (#192, `config/app.websiteScheme`). Null is the pages' own
    /// ([websiteOwnScheme]). A visitor's pick wins, for the day it lasts.
    TeamScheme? websiteScheme,
    Announcement? announcementBanner,

    /// The first theme editor's colors (#82): changes to the schemes before
    /// Boot Camp Mix, and the saved themes in their slots, by scheme. Read
    /// only for what an old pick of a saved theme looks like (#85).
    @Default(<TeamScheme, ThemeOverride>{})
    Map<TeamScheme, ThemeOverride> themes,

    /// The theme editor's Boot Camp Mix changes (#88), by scheme: the tokens
    /// a super admin changed and the header background (#91),
    /// `config/app.campThemes`.
    @Default(<TeamScheme, CampTheme>{}) Map<TeamScheme, CampTheme> campThemes,

    /// Each Boot Camp Mix scheme's twelve custom colors in the theme editor
    /// (#128), `config/app.campCustomColors`: colors to pick from, never
    /// drawn.
    @Default(<TeamScheme, CampCustomColors>{})
    Map<TeamScheme, CampCustomColors> campCustomColors,

    /// The dues tags' words, colors and days as super admins set them for
    /// everyone (#176), `config/app.dueTags`; as the app ships until set.
    /// Saved apart from the rest, by saveDueTags.
    @Default(DueTagSettings()) DueTagSettings dueTags,

    /// What each plan has (#205), `config/app.plans`: its features and
    /// limits, as super admins set them in the Super Admin Panel's Plans;
    /// each as the app ships until set. Saved apart from the rest, by
    /// savePlan, one plan at a time.
    @Default(Plans()) Plans plans,

    /// The kill switches that are on (#206, ADMIN-20),
    /// `config/app.killSwitches`: each stops what it names for everyone at
    /// once, until a super admin turns it off. Platform settings' older
    /// "Anyone can create teams" turned off reads as team creation on.
    /// Saved apart from the rest, by setKillSwitch, one at a time.
    @Default(<KillSwitch, KillSwitchState>{})
    Map<KillSwitch, KillSwitchState> killSwitches,
  }) = _AppConfig;

  const new _();

  /// Whether [which] stops someone who is ([superAdmin]) or isn't a super
  /// admin right now.
  bool stops(KillSwitch which, {required bool superAdmin}) =>
      switchStops(killSwitches, which, superAdmin: superAdmin);

  /// The largest file anyone may upload right now, in bytes: [maxUploadMb],
  /// never more than [Limits.maxUploadMb], the storage rules' own cap.
  int get maxUploadBytes =>
      maxUploadMb.clamp(1, Limits.maxUploadMb) * 1024 * 1024;

  /// Where people write for help: [supportEmail], or
  /// [defaultSupportEmail] until one is set.
  String get supportAddress {
    final email = supportEmail.trim();
    return email.isEmpty ? defaultSupportEmail : email;
  }
}

/// The scheme the website's pages are written in for a visitor who hasn't
/// picked one (#118): what they show until Platform settings name another
/// (#192, [AppConfig.websiteScheme]), with scripts off, and on a browser's
/// first page.
const TeamScheme websiteOwnScheme = TeamScheme.army;

/// The daily email budget until Platform settings set one (#47): 90 in prod
/// and 10 in dev, which share the email plan's 100.
int defaultEmailsPerDay({required bool prod}) =>
    prod ? Limits.emailsPerDayProd : Limits.emailsPerDayDev;

/// The support address until platform settings name one (ADMIN-7).
const defaultSupportEmail = 'support@getbattleplan.app';

/// What's wrong with a settings form (ADMIN-7), checked before saving; the
/// server checks the same ranges.
enum ConfigProblem {
  /// Teams per person per day: 1 to [Limits.groupsPerUserMax].
  groupsPerDay,

  /// 1 to [Limits.storageQuotaMaxMb] MB.
  defaultQuota,

  /// 1 to [Limits.maxUploadMb] MB: the storage rules refuse bigger files
  /// whatever this says.
  maxUpload,
  supportEmail,

  /// 1 to [announcementTextMax] characters.
  bannerText,

  /// The banner's end must be in the future.
  bannerExpiry,

  /// Emails a day: 1 to [Limits.emailsPerDayMax] (#47).
  emailsPerDay,
}

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// The problems with [config] at [now], none when it can be saved.
Set<ConfigProblem> configProblems(AppConfig config, DateTime now) {
  final banner = config.announcementBanner;
  return {
    if (config.maxGroupsCreatedPerUserPerDay < 1 ||
        config.maxGroupsCreatedPerUserPerDay > Limits.groupsPerUserMax)
      ConfigProblem.groupsPerDay,
    if (config.defaultStorageQuotaMb < 1 ||
        config.defaultStorageQuotaMb > Limits.storageQuotaMaxMb)
      ConfigProblem.defaultQuota,
    if (config.maxUploadMb < 1 || config.maxUploadMb > Limits.maxUploadMb)
      ConfigProblem.maxUpload,
    if (!_email.hasMatch(config.supportEmail.trim()))
      ConfigProblem.supportEmail,
    if (banner != null &&
        (banner.text.trim().isEmpty ||
            banner.text.trim().length > announcementTextMax))
      ConfigProblem.bannerText,
    if (banner != null && !banner.expiresAt.isAfter(now))
      ConfigProblem.bannerExpiry,
    if (config.emailsPerDay case final n?
        when n < 1 || n > Limits.emailsPerDayMax)
      ConfigProblem.emailsPerDay,
  };
}
