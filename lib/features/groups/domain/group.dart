import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/groups/domain/chat_colors.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'group.freezed.dart';

/// A team's member permissions and defaults (TEAM-5).
@freezed
abstract class GroupSettings with _$GroupSettings {
  const factory({
    @Default(false) bool membersCanCreateEvents,
    @Default(true) bool membersCanCreatePolls,
    @Default(true) bool membersCanUploadDocs,
    @Default(true) bool membersCanInvite,
    @Default(true) bool allowMaybe,

    /// Everyone sees who's on the team in the roster (TEAM-3). Off, only
    /// admins see all the people; members still see the players, the
    /// coaches, and themselves.
    @Default(true) bool membersCanSeePeople,

    /// Swear words and slurs in new chat messages, captions, and polls are
    /// masked, "f***" (SAFE-7).
    @Default(true) bool filterLanguage,

    /// Minutes before an event (1440 = 1 day); none unless the team turns
    /// some on (owner's request 2026-11-01).
    @Default(<int>[]) List<int> defaultReminderOffsets,
  }) = _GroupSettings;
}

/// The chat background choices (CHAT-18).
enum ChatBackground { plain, pattern, photo }

/// A team's features its admins turn on and off in Team admin (TEAM-17,
/// the owner's request 2026-12-11). Off hides the feature and keeps
/// everything in it, so turning it back on finds it as it was.
enum TeamFeature {
  /// Dues (DUES-1 to DUES-6): on unless the admins turn it off.
  dues('duesEnabled', on: true),

  /// The ledger (LEDGER-1 to LEDGER-6): off until the admins turn it on.
  ledger('ledgerEnabled', on: false);

  new(this.field, {required this.on});

  /// Its top-level field on the team (`groups/{id}`), not in `settings`,
  /// which older builds write whole and would drop (ARCH D71).
  final String field;

  /// Whether a team that never set it has it: the default.
  final bool on;
}

/// A team's chat look (CHAT-18), chosen by its admins for everyone.
@freezed
abstract class ChatTheme with _$ChatTheme {
  const factory({
    /// My bubbles' color: a candy (ChatCandy.stored), the team's own color
    /// as it is now ([chatBubbleTeamColor], #34), a team palette color
    /// saved before #34 (kept as it was), or null for the theme's "you"
    /// color.
    int? bubbleColor,
    @Default(ChatBackground.plain) ChatBackground background,
    String? backgroundPath,
  }) = _ChatTheme;
}

/// The bubble choice "Team color" (CHAT-18, #34): the bubbles follow the
/// team's color, now and after it changes, rather than keeping a copy of
/// it. ARGB 0 (clear) is never a stored color, so it can't be mistaken for
/// one; Firestore holds it as [chatBubbleTeamValue].
const int chatBubbleTeamColor = 0;

/// How [chatBubbleTeamColor] is written in `chatTheme.bubbleColor`, where
/// every other choice is a `#RRGGBB` hex.
const String chatBubbleTeamValue = 'team';

/// Bytes in a megabyte, as the storage limits count them (ARCH §6.11).
const int bytesPerMb = 1024 * 1024;

/// Where a team's storage stands (ARCH §6.11 warning levels).
enum StorageLevel {
  ok,

  /// At or past 90% (STORE-3): amber, and admins are warned.
  nearlyFull,

  /// At or past the limit (STORE-4): no uploads, attachments, or new
  /// events. The same test as the rules' `hasRoom`.
  full,
}

/// [used] against [quota]. No quota (only a team read without one) is
/// never full.
StorageLevel storageLevelOf(int used, int quota) {
  if (quota <= 0) return StorageLevel.ok;
  if (used >= quota) return StorageLevel.full;
  if (used * 100 >= quota * Limits.storageWarnPercent) {
    return StorageLevel.nearlyFull;
  }
  return StorageLevel.ok;
}

/// What a direct conversation shows of one of its two people (CHAT-19):
/// their name and photo, kept up to date by the server.
@freezed
abstract class DirectPerson with _$DirectPerson {
  const factory({
    required String name,
    String? photoPath,

    /// Their icon's candy color (SET-8), or null for the hashed one.
    AvatarColor? avatarColor,
  }) = _DirectPerson;
}

/// A team (ARCH §6.2 `groups`), or a direct conversation between two
/// people ([isDirect], CHAT-19), which uses the same chat.
@freezed
abstract class Group with _$Group {
  const factory({
    required GroupId id,
    required String name,
    required Sport sport,
    required int memberCount,

    /// How many of its members are read-only (TEAM-18, #218), kept by the
    /// server with [memberCount]. See [answeringCount].
    @Default(0) int readOnlyCount,

    /// A team, with players (TEAM-1), or a basic group without players,
    /// guardians, or Plays (TEAM-14); a missing kind reads as a team.
    @Default(GroupKind.team) GroupKind kind,
    String? description,

    /// ARGB team color (one of `teamColorValues`).
    int? color,
    DateTime? lastMessageAt,
    String? lastMessagePreview,
    DateTime? archivedAt,
    DateTime? suspendedAt,

    /// When a super admin archived it from the Super Admin Panel (#203,
    /// ADMIN-17): gone for everyone on it until restored. Only super
    /// admins can read the team then, so only the panel sees it set.
    DateTime? hiddenAt,
    String? ownerId,
    String? photoPath,
    @Default('America/Chicago') String timeZone,
    @Default(GroupSettings()) GroupSettings settings,

    /// Bytes stored under `groups/{id}/`, kept by the Storage triggers.
    @Default(0) int storageBytes,

    /// The team's limit: the platform's default, 200 MB unless platform
    /// settings change it, or its own (STORE-1, STORE-6, ADMIN-7). The
    /// data layer fills in the default when it's missing.
    @Default(0) int storageQuotaBytes,

    /// A super admin gave the team its own limit (STORE-6), so a change to
    /// the default leaves it alone.
    @Default(false) bool storageQuotaCustom,
    ChatTheme? chatTheme,

    /// The team's default color scheme (SET-2), set by its admins: what
    /// members who haven't picked their own see. Null until one is set.
    TeamScheme? colorScheme,

    /// A special edition color scheme a super admin turned on for the team
    /// (#200), one of [specialEditionSchemes]: everyone sees the team in
    /// it, over [colorScheme] and their own pick from before, until it's
    /// turned off. Only the server writes it. Null: none is on.
    TeamScheme? specialScheme,

    /// When [specialScheme] was turned on, to the millisecond: a member's
    /// pick made since then names it (`Membership.colorSchemeOver`) and
    /// shows again.
    DateTime? specialSchemeSince,

    /// Where team notifications start for people who join (TEAM-5,
    /// NOTIF-3), set by its admins: All activity until they pick another.
    /// Each person can still change their own, and people already on the
    /// team keep theirs.
    @Default(NotificationLevel.all)
    NotificationLevel newMemberNotificationLevel,

    /// The chat's pinned messages, oldest pin first, at most
    /// [Limits.pinnedMessagesMax] (CHAT-15). Only the server changes them.
    @Default(<String>[]) List<String> pinnedMessageIds,

    /// A direct conversation's two people (CHAT-19); empty for a team.
    @Default(<String>[]) List<String> uids,

    /// A direct conversation's name and photo for each of its people.
    @Default(<String, DirectPerson>{}) Map<String, DirectPerson> people,

    /// A direct conversation's newest message: who sent it, and its line
    /// without the name ("Photo" for photos), for Messages (CHAT-19).
    String? lastMessageAuthorId,
    String? lastMessageText,

    /// The team this one's next season is (TEAM-16), set as it's archived.
    GroupId? nextSeasonId,

    /// When the team was made, which decides whether its admins get the
    /// setup card (TEAM-1, [inSetupWindow]). Null for a team read without
    /// one.
    DateTime? createdAt,

    /// The roster's active players, kept by the server (ARCH §6.2): the
    /// setup card's first step (TEAM-1).
    @Default(0) int playerCount,

    /// Dues are turned on (TEAM-17): until the admins turn them off.
    @Default(true) bool duesEnabled,

    /// The ledger is turned on (TEAM-17): not until the admins turn it on.
    @Default(false) bool ledgerEnabled,

    /// The team says Fees where the app says Dues (#241, TEAM-17), for
    /// everyone on it: only the word, on every page and in notifications.
    /// Off until the admins turn it on.
    @Default(false) bool duesAsFees,

    /// Reminder cards in the chat hide themselves a day after their event
    /// ends (#190): until the admins turn Hide past event reminders off.
    @Default(true) bool hidePastReminders,

    /// How close to an event's start a player's Can't go, or Going changed
    /// to Maybe, tells the team's coaches and admins (#197), in hours: one
    /// of [notGoingAlertHourChoices], where 0 is any time before the
    /// start. 24 until the admins pick another.
    @Default(Limits.notGoingAlertHoursDefault) int notGoingAlertHours,

    /// Coaches RSVP too (#199, TEAM-5): each of the team's coaches has
    /// their own Going, Maybe or Can't go on every event, counted apart
    /// from the players. Off until the admins turn it on; only a team has
    /// it ([asksCoaches]).
    @Default(false) bool coachesRsvp,

    /// When Coaches RSVP too was first turned on, kept through off and on
    /// again. A coach's own answer counts only when given since then, so
    /// the ones adults gave before RSVPs were players only stay hidden
    /// (PLAYER-6), and turning it back on finds the coaches' answers as
    /// they were. Null until it's turned on, and while that write is on
    /// its way to the server.
    DateTime? coachesRsvpSince,

    /// The team's plan (#201): Free unless a super admin put it on Pro or
    /// Premium. Only the server writes it, and only the Super Admin Panel
    /// names it: nothing a member or a team's admin sees says there are
    /// plans. What each plan has (features such as Pester mode, limits
    /// such as players) is [Plans], which super admins change (#205).
    @Default(TeamPlan.free) TeamPlan plan,

    /// Pester mode (#202, TEAM-5): the team keeps reminding whoever hasn't
    /// RSVP'd, once a day from [pesterDays] days before an event and every
    /// hour from [pesterHours] hours before it. Off until the admins turn
    /// it on; only a team whose plan has it has it ([pesters]).
    @Default(false) bool pesterMode,

    /// How many days before an event Pester mode's daily reminders start:
    /// one of [pesterDayChoices], 3 until the admins pick another.
    @Default(Limits.pesterDaysDefault) int pesterDays,

    /// How many hours before an event Pester mode's hourly pushes and
    /// emails start, up to 24 (#207): one of [pesterHourChoices], 3 until
    /// the admins pick another.
    @Default(Limits.pesterHoursDefault) int pesterHours,

    /// When the newest message ever hidden in the chat was sent (#190),
    /// kept by the server, so an unread count leaves hidden ones out only
    /// when one may be unread (CHAT-9). Null until one is hidden.
    DateTime? lastHiddenAt,
  }) = _Group;

  const new _();

  /// A direct conversation between two people, not a team (CHAT-19).
  bool get isDirect => kind == GroupKind.direct;

  /// Whether [feature] is turned on (TEAM-17). A direct conversation has
  /// none.
  bool has(TeamFeature feature) =>
      !isDirect &&
      switch (feature) {
        TeamFeature.dues => duesEnabled,
        TeamFeature.ledger => ledgerEnabled,
      };

  /// The team's word for what people owe it (#241), as the strings with a
  /// `word` take it: "fees" or "dues".
  String get duesWord => duesAsFees ? 'fees' : 'dues';

  /// A basic group (TEAM-14): everyone is here for themselves, with no
  /// players, guardians, or Plays.
  bool get isGroup => kind == GroupKind.group;

  /// How many people in a basic group RSVP for themselves (TEAM-14): its
  /// members, less the read-only ones (TEAM-18), so "7/12 going" and "3
  /// haven't answered" don't wait on someone who can't.
  int get answeringCount =>
      memberCount > readOnlyCount ? memberCount - readOnlyCount : 0;

  /// My bubbles' stored color (CHAT-18): what the admins picked, or, with
  /// nothing picked, light blue (Blue raspberry) in a group (owner's
  /// request 2026-11-08) and the theme's coral (null) elsewhere.
  int? get bubbleColorOrDefault =>
      chatTheme?.bubbleColor ??
      (isGroup ? ChatCandy.blueRaspberry.stored : null);

  /// My bubbles' color to draw (CHAT-18): [bubbleColorOrDefault], with
  /// "Team color" read as the team's color today (#34), so changing the
  /// team color changes the chat too. A team with no color has null there,
  /// the theme's "you" color, as its Team color swatch shows.
  int? get bubbleColorToDraw {
    final stored = bubbleColorOrDefault;
    return stored == chatBubbleTeamColor ? color : stored;
  }

  /// It has a roster of players, with guardians and Plays: a team.
  bool get hasPlayers => kind == GroupKind.team;

  /// Its coaches answer for themselves on its events (#199): a team that
  /// turned Coaches RSVP too on. In a basic group everyone already does.
  bool get asksCoaches => hasPlayers && coachesRsvp;

  /// What its plan has (#201, #205), from every plan's settings, [plans].
  PlanSettings planIn(Plans plans) => plans.of(plan);

  /// Its admins may turn Pester mode on (#202): a team, not a basic
  /// group, whose plan has it in [plans] (#205; Premium as the app
  /// ships), as the rules and the server have it.
  bool canPester(Plans plans) =>
      hasPlayers && planIn(plans).has(PlanFeature.pesterMode);

  /// Pester mode is on and running (#202).
  bool pesters(Plans plans) => canPester(plans) && pesterMode;

  /// Its admins may turn a special edition color scheme on for it (#208,
  /// the owner 2026-12-21: "once in premium mode, the special edition
  /// themes like the ugly sweater theme should be handled and applied in
  /// the team's admin settings."): its plan has them in [plans] (#201,
  /// #205; Premium as the app ships), as the server checks. A basic group
  /// takes one as a team does.
  bool hasSpecialSchemes(Plans plans) =>
      planIn(plans).has(PlanFeature.specialSchemes);

  /// How many players it may have (#205, PLAYER-1): its plan's limit in
  /// [plans], 200 as the app ships, as the server checks.
  int playersMax(Plans plans) => planIn(plans).playersMax;

  /// In a direct conversation, the person who isn't [me].
  String? otherThan(String? me) => uids.where((u) => u != me).firstOrNull;

  bool get isArchived => archivedAt != null;

  /// Archived from the Super Admin Panel (#203): see [hiddenAt].
  bool get isHidden => hiddenAt != null;

  /// This team without what each chat message changes (#54): its newest
  /// message's time, preview, author and text. What a screen that doesn't
  /// show them watches (`settledGroupProvider`), so a message doesn't draw
  /// it again.
  Group withoutNewestMessage() => copyWith(
    lastMessageAt: null,
    lastMessagePreview: null,
    lastMessageAuthorId: null,
    lastMessageText: null,
  );

  StorageLevel get storageLevel =>
      storageLevelOf(storageBytes, storageQuotaBytes);

  /// At or past 90% of the limit (STORE-3), full included.
  bool get storageNearlyFull => storageLevel != StorageLevel.ok;

  /// At or past the limit (STORE-4). M6's New event checks this too.
  bool get storageFull => storageLevel == StorageLevel.full;

  /// Whether the team is new enough at [now] for its admins' setup card
  /// (TEAM-1, #3): made on or after [setupCardSince], and less than
  /// [setupCardDays] ago. Never for a direct conversation, or a team that's
  /// archived or suspended.
  bool inSetupWindow(DateTime now) {
    final made = createdAt;
    return made != null &&
        !isDirect &&
        !isArchived &&
        suspendedAt == null &&
        !made.isBefore(setupCardSince) &&
        now.difference(made) < const Duration(days: setupCardDays);
  }
}

/// The day the setup card shipped (TEAM-1, #3; owner's go 2026-11-16):
/// midnight on 17 Nov 2026 in Chicago. Teams made before it never get one,
/// so nobody's existing team suddenly asks to be set up.
final DateTime setupCardSince = DateTime.utc(2026, 11, 17, 6);

/// How long a new team's admins see the setup card (TEAM-1): its first 30
/// days.
const int setupCardDays = 30;
