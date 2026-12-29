import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/season.dart';

abstract interface class GroupRepository {
  /// A single team. Emits null if it's gone or the caller can't read it.
  Stream<Group?> watchGroup(GroupId id);

  /// Edits the team profile and settings (TEAM-5). Admins only.
  Future<void> updateGroup(
    GroupId id, {
    String? name,
    Sport? sport,
    String? color,
    String? description,
    String? timeZone,
    GroupSettings? settings,
  });

  /// Uploads a new team logo (TEAM-1, TEAM-5). Admins only.
  Future<void> uploadLogo(GroupId id, Uint8List jpegBytes);

  /// Uploads a logo file and returns its path without putting it on the
  /// team: a super admin saves it through `adminUpdateGroup` (ADMIN-3).
  Future<String> uploadLogoFile(GroupId id, Uint8List jpegBytes);

  /// Saves the chat look (CHAT-18). Admins only.
  Future<void> updateChatTheme(GroupId id, ChatTheme theme);

  /// Sets the team's default color scheme (SET-2): what members who haven't
  /// picked their own see. Null is System default (#73): no team default, so
  /// each member sees their own default. Admins only.
  Future<void> updateColorScheme(GroupId id, TeamScheme? scheme);

  /// Turns one of the team's features on or off (TEAM-17). Admins only.
  /// Nothing in the feature is deleted or changed.
  Future<void> setFeature(GroupId id, TeamFeature feature, {required bool on});

  /// Says Fees instead of Dues on the team, or Dues again (#241).
  Future<void> setDuesAsFees(GroupId id, {required bool on});

  /// Turns Hide past event reminders on or off (#190). Admins only. The
  /// server then hides, or shows again, the reminders that hid themselves.
  Future<void> setHidePastReminders(GroupId id, {required bool on});

  /// Turns Coaches RSVP too on or off (#199). Admins only, on a team. The
  /// first time it's turned on, the time is saved with it; turning it off
  /// hides the coaches' answers and keeps them.
  Future<void> setCoachesRsvp(GroupId id, {required bool on});

  /// Turns Pester mode on or off (#202). Admins only, on a team whose
  /// plan has it (`Group.canPester`, #205); off is always taken.
  Future<void> setPesterMode(GroupId id, {required bool on});

  /// Sets how many days before an event Pester mode's daily reminders
  /// start (#202): one of `pesterDayChoices`. Admins only.
  Future<void> setPesterDays(GroupId id, int days);

  /// Sets how many hours before an event Pester mode's hourly pushes and
  /// emails start (#202, #207: up to 24): one of `pesterHourChoices`.
  /// Admins only.
  Future<void> setPesterHours(GroupId id, int hours);

  /// Turns the special edition color scheme [scheme] on for the team, or
  /// off with null (#208), through `setTeamSpecialScheme`: the same switch
  /// a super admin has in the Super Admin Panel (#200), so everyone on the
  /// team sees it until it's turned off, which puts their picks and the
  /// team's default back. Admins only, on a team whose plan has special
  /// edition themes (`Group.hasSpecialSchemes`); off is always taken.
  Future<void> setSpecialScheme(GroupId id, TeamScheme? scheme);

  /// Sets how close to an event's start a player's Can't go tells the
  /// team's coaches and admins (#197): one of `notGoingAlertHourChoices`
  /// (hours; 0 is any time before the start). Admins only.
  Future<void> setNotGoingAlertHours(GroupId id, int hours);

  /// Sets where team notifications start for people who join (TEAM-5,
  /// NOTIF-3). Admins only.
  Future<void> updateNewMemberNotificationLevel(
    GroupId id,
    NotificationLevel level,
  );

  /// Uploads a chat background photo and returns its path (CHAT-18).
  Future<String> uploadChatBackground(GroupId id, Uint8List jpegBytes);

  /// Gives one team its own storage limit in MB, 1 to
  /// [Limits.storageQuotaMaxMb], or with null puts it back on the default,
  /// through the admin callable's `setGroupQuota` (STORE-6). Super admins only.
  Future<void> setStorageQuota(GroupId id, int? quotaMb);

  /// Hands the team to another member (TEAM-6). Owner only.
  Future<void> transferOwnership(GroupId id, UserId newOwner);

  /// Leaves the team (TEAM-8). Throws OwnerMustTransfer for the owner.
  Future<void> leave(GroupId id);

  /// Archives (read-only) or restores the team (TEAM-9). Owner only.
  Future<void> setArchived(GroupId id, {required bool archived});

  /// Makes a basic group a team with [sport] (TEAM-14): players,
  /// guardians, coaches, and Plays. Owner only; there's no way back.
  Future<void> convertToTeam(GroupId id, Sport sport);

  /// Starts a new season from team [id] (TEAM-16): a new team named
  /// [name] with this one's look and settings and the people [choices]
  /// bring, already on it; then this team is archived. Owner only, held to
  /// [createGroup]'s checks. [requestId] works as it does there.
  Future<NewSeason> startNewSeason(
    GroupId id, {
    required String name,
    required SeasonChoices choices,
    String? requestId,
  });

  /// Permanently deletes the team; [confirmName] must match (TEAM-9).
  Future<void> deleteGroup(GroupId id, String confirmName);

  /// A URL to show a stored team photo, or null.
  Future<String?> photoUrl(String path);

  /// Opens my direct conversation with [other] through `openDirectChat`,
  /// making it the first time (CHAT-19), and returns its ID. Throws
  /// `PermissionDenied('no-shared-team')` when we share no team,
  /// `InvalidInput('not-available')` for someone who hasn't joined or is
  /// gone, `InvalidInput('blocked')` for someone I blocked, and
  /// `RateLimited` past the day's new conversations.
  Future<GroupId> openDirectChat(UserId other);

  /// Creates a team with the caller as owner (TEAM-1) and returns its ID.
  /// [color] is one of the 15 team colors as `#RRGGBB`. [requestId]
  /// ([newRequestId]) names this attempt: a retry with the same one returns
  /// the team an earlier, late request already made instead of a second.
  Future<GroupId> createGroup({
    required String name,
    required Sport sport,
    required String timeZone,
    GroupKind kind = GroupKind.team,
    String? color,
    String? description,
    String? requestId,
  });
}

abstract interface class MemberRepository {
  /// The caller's own memberships, one per team (at most 100, TEAM-2).
  /// Direct conversations aren't teams and aren't in it (CHAT-19).
  Stream<List<Membership>> watchMyMemberships(UserId uid);

  /// The caller's direct conversations that have messages, newest first,
  /// up to 100 (CHAT-19): their memberships, which carry the other person,
  /// the read marker, the mute, and when each last had a message.
  Stream<List<Membership>> watchMyDirectChats(UserId uid);

  /// One person's membership of a team I'm on, live, or null when they
  /// aren't on it (the person page, TEAM-15).
  Stream<Membership?> watchMember(GroupId groupId, UserId uid);

  /// A team's roster (TEAM-3). Readable by its members.
  Stream<List<Membership>> watchRoster(GroupId groupId);

  /// The roster once, not live: for the chat's names (CHAT-14), which a
  /// live roster would re-read on every member's read marker.
  Future<List<Membership>> fetchRoster(GroupId groupId);

  /// The roster once, as [fetchRoster], but the phone's copy first when it
  /// has anyone (#54): those at once, then the server's. With nothing
  /// cached, or a cache read that fails (the web's can be empty), only the
  /// server's, as [fetchRoster] reads it.
  Stream<List<Membership>> fetchRosterCacheFirst(GroupId groupId);

  /// Makes someone an admin or a member, sets their title (TEAM-4), makes
  /// them a coach or not (TEAM-3), a play maker or not (BOARD-4, #63), or
  /// read-only or not (TEAM-18), which turns the other two off. Only the
  /// owner (or a super admin) can take admin away.
  Future<void> updateMember(
    GroupId groupId,
    UserId uid, {
    MemberRole? role,
    String? title,
    bool clearTitle = false,
    bool? coach,
    bool? playMaker,
    bool? readOnly,
  });

  /// Removes someone from the team (TEAM-3).
  Future<void> removeMember(GroupId groupId, UserId uid);

  /// Adds people by email (TEAM-7): accounts are added and told; new emails
  /// get an account and a setup email. Admins with a verified email.
  Future<AddMembersResult> addByEmail(
    GroupId groupId,
    List<({String? name, String email})> entries,
  );

  /// Sends a fresh setup email to someone not joined yet (AUTH-6).
  Future<void> resendSetupEmail(GroupId groupId, UserId uid);

  /// How to reach [uid] through their account, for their card (TEAM-3,
  /// ROADMAP tasks 621 and 622): the number on their profile and their
  /// account's email (the profile's, else the sign-in's), each null when
  /// there's none. Only for the team's admins, its coaches and super
  /// admins, through `memberAccountContact`, since the rules keep a profile
  /// to its person; anyone else gets PermissionDenied.
  Future<AccountContact> accountContact(GroupId groupId, UserId uid);

  /// Marks the team's chat read up to now, or up to [upTo] (the newest
  /// message on screen while reading partway up, CHAT-9). Syncs to every
  /// device through the membership's `lastReadAt`.
  Future<void> markRead(GroupId groupId, UserId uid, {DateTime? upTo});

  /// My push level for this team: All activity, Important only, or Off
  /// (NOTIF-3). Syncs to every device.
  Future<void> setNotificationLevel(
    GroupId groupId,
    UserId uid,
    NotificationLevel level,
  );

  /// The color scheme I see this team in (SET-2), only for me: my own
  /// explicit pick, over the team's default. Syncs to every device. Only
  /// ever written when I pick one in Team settings → Color scheme. [over]
  /// is when the team's special edition scheme was turned on, while one is
  /// (#200): the pick is saved as made over it, so it shows while it's on.
  Future<void> setMyColorScheme(
    GroupId groupId,
    UserId uid,
    TeamScheme scheme, {
    DateTime? over,
  });

  /// Takes back my pick for this team (SET-2), deleting it, so I see the
  /// team's default (and any later change to it), else my own default.
  Future<void> clearMyColorScheme(GroupId groupId, UserId uid);

  /// Takes back everyone's own pick for this team (SET-2, #73): Reset for
  /// everyone, by its admins or a super admin, through `resetColorSchemes`.
  /// Everyone then sees the team's default, else their own default, until
  /// they pick again. Returns how many picks it took back.
  Future<int> resetColorSchemes(GroupId groupId);

  /// What I said to "Who are you here for?" on this team without picking a
  /// player (PLAYER-3): Not now, or that I'm a coach or another adult.
  /// The team's prompts stop asking. Syncs to every device.
  Future<void> setMyHereFor(GroupId groupId, UserId uid, HereFor answer);

  /// Puts away this team's setup card for me (TEAM-1, #3), on every device.
  Future<void> closeMySetup(GroupId groupId, UserId uid);

  /// Mutes this team's pushes until [until], or unmutes with null
  /// (NOTIF-3). "Until unmuted" is [Limits.mutedForeverMs].
  Future<void> setMutedUntil(GroupId groupId, UserId uid, DateTime? until);

  /// What someone shares with a team (TEAM-10), live: null when they share
  /// nothing yet, or when I may not see it. Since #45 the rules show it
  /// only to the people the roster shows them to: with "Everyone can see
  /// who's on the team" off, the team's admins, super admins, and the
  /// person, plus everyone for a coach's.
  Stream<SharedContact?> watchContact(GroupId groupId, UserId uid);

  /// Shares my phone number and email with this team, or stops sharing one
  /// with null or blank (TEAM-10), in my own record (#45), and clears any
  /// my membership carried from before. The people who see me on the
  /// roster see them on my card. Stopping always works; sharing needs an
  /// active team.
  Future<void> setContact(
    GroupId groupId,
    UserId uid, {
    String? phone,
    String? email,
  });
}

/// What happened when adding people by email (TEAM-7 results screen).
class AddMembersResult {
  const new({
    required this.added,
    required this.invited,
    required this.alreadyMembers,
    this.addedPeople = const [],
    this.invitedPeople = const [],
    this.problems = const [],
    this.emailFailed = const [],
    this.emailLimited = const [],
    this.emailBlocked = const [],
  });

  final int added;
  final int invited;
  final int alreadyMembers;

  /// Who was added (they had accounts) and who was invited (new accounts
  /// with a setup email), for the results screen.
  final List<({String name, String email})> addedPeople;
  final List<({String name, String email})> invitedPeople;

  /// Emails that couldn't be added; "email (too-many-teams)" for someone on
  /// 100 teams already (TEAM-2).
  final List<String> problems;

  /// Emails of invited people whose setup email didn't send, most often
  /// past the day's email limit; they're on the team all the same.
  final List<String> emailFailed;

  /// Of [emailFailed], those today's email limit had no room for (#47), to
  /// resend tomorrow.
  final List<String> emailLimited;

  /// Of [emailFailed], the addresses BattlePlan never emails (#215), so
  /// resending won't help.
  final List<String> emailBlocked;
}
