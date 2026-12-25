import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'membership.freezed.dart';

/// The phone number and email someone shares with a team (TEAM-10), either
/// one null when not shared. Kept in its own record (`memberContacts`)
/// since #45, which the rules show only to the people who see that person
/// on the roster.
typedef SharedContact = ({String? phone, String? email});

/// How to reach someone through their account (TEAM-3, tasks 621 and 622):
/// the number on their profile (#157) and their account's email, either
/// null. Only the team's admins and coaches, and super admins, are given it.
typedef AccountContact = ({String? phone, String? email});

/// One person on one team (ARCH §6.2 `groupMembers`).
@freezed
abstract class Membership with _$Membership {
  const factory({
    required GroupId groupId,
    required UserId uid,
    required MemberRole role,
    required String displayName,
    @Default(NotificationLevel.all) NotificationLevel notificationLevel,
    DateTime? mutedUntil,
    DateTime? lastReadAt,
    String? title,

    /// Their profile photo's Storage path, copied onto the membership, for
    /// the roster (TEAM-3).
    String? photoPath,

    /// Their icon's candy color, copied from the profile (SET-8), or null
    /// for the hashed one.
    AvatarColor? avatarColor,

    /// The color scheme this member picked for the team (SET-2), seen only
    /// by them. Null follows their default.
    TeamScheme? colorScheme,

    /// The special edition scheme [colorScheme] was picked over (#200):
    /// the time the team's was turned on (`Group.specialSchemeSince`), in
    /// milliseconds, written with a pick made while one is on. A pick
    /// without it, or over an earlier one, is overridden while a special
    /// edition scheme is on (`SpecialEdition.pickOf`).
    int? colorSchemeOver,

    /// Who's who from their player links (PLAYER-8): "Emma #7, Liam #23"
    /// for a guardian, "#12" for a member who is a player (number first
    /// when both), or null.
    String? playerSummary,

    /// Added by email and hasn't signed in yet: "Not joined yet" (AUTH-6).
    @Default(false) bool pending,

    /// A phone number and email they shared with this team (TEAM-10), as
    /// memberships carried them before #45 moved them to their own record
    /// ([SharedContact]). Read only until the one-time move clears them:
    /// the card shows them when there's no record yet.
    String? contactPhone,
    String? contactEmail,

    /// A coach of the team (TEAM-3), set by its admins: on the roster's
    /// Coaches, and answering for themselves on events (PLAYER-6). Unset,
    /// the owner counts as one ([isCoach]).
    bool? coach,

    /// A play maker (BOARD-4, #63), set by its admins: draws, saves,
    /// changes, and deletes the team's plays as its admins do, without
    /// being an admin. Admins don't need it.
    @Default(false) bool playMaker,

    /// Read-only (TEAM-18, #218), set by the team's admins: they see what
    /// any member sees and change nothing on the team. As stored; what the
    /// app goes by is [isReadOnly].
    @Default(false) bool readOnly,

    /// What they said to "Who are you here for?" without picking a player
    /// (PLAYER-3), so the team stops asking: `later` for Not now on the
    /// chat's card, `nobody` for "I'm a coach or another adult". Null until
    /// they say. Theirs to write, and it follows them to every device.
    HereFor? hereFor,

    /// An admin put away the team's setup card (TEAM-1, #3): its X, its
    /// Done, or leaving the chat once it said the team is ready. Theirs to
    /// write; it follows them to every device.
    @Default(false) bool setupClosed,

    /// In a direct conversation (CHAT-19, role participant): the other
    /// person, and when it last had a message, which orders Messages.
    String? otherUid,
    DateTime? lastMessageAt,

    /// The team was archived from the Super Admin Panel (#203, ADMIN-17):
    /// it's gone for everyone on it, as if deleted, until a super admin
    /// restores it, and the rules refuse them the team itself. Only the
    /// server writes it, on every membership while the team is archived,
    /// so the app leaves the team out (`myMemberships`) without reading it.
    @Default(false) bool teamHidden,
  }) = _Membership;

  const new _();

  /// "Maria R." from "Maria Rodriguez": first name and last initial. Only
  /// the RSVP card's "Answered by Maria R." uses it; chat and everywhere
  /// else show the full name (#181).
  String get shortName => shortNameOf(displayName);

  /// Who's who (PLAYER-8): "Maria Rodriguez · Emma #7" for a guardian,
  /// "Jared Freeman #12" for a member who is a player, or just the name.
  /// The roster shows the full name with "Parent of …" instead.
  String get nameWithPlayers => nameWithPlayersOf(displayName, playerSummary);

  /// Owners and admins manage the team (SPEC §3).
  bool get isAdmin => role == MemberRole.owner || role == MemberRole.admin;

  /// A read-only member (TEAM-18, #218): nothing on the team is theirs to
  /// post, vote on, answer, upload, claim, or change, whatever the team
  /// lets its members do or else they're marked. Only a plain member is
  /// one, so a mark left on an admin, or on a direct conversation's
  /// membership, means nothing, as the rules and Functions have it. Their
  /// own settings, private messages, and leaving stay theirs.
  bool get isReadOnly => readOnly && role == MemberRole.member;

  /// One of the two people in a direct conversation (CHAT-19), not a team
  /// member.
  bool get isDirect => role == MemberRole.participant;

  /// A coach (TEAM-3): as the admins set it, else the owner, who usually
  /// started the team to coach it.
  bool get isCoach => coach ?? role == MemberRole.owner;

  /// Whether their membership still carries a shared phone number or email
  /// from before #45 (TEAM-10).
  bool get sharesContact => contactPhone != null || contactEmail != null;

  /// True when pushes from this team are off or snoozed (NOTIF-3).
  bool isMutedAt(DateTime now) =>
      notificationLevel == NotificationLevel.none || isSnoozedAt(now);

  /// Muted for a while or until unmuted, whatever the level (NOTIF-3).
  bool isSnoozedAt(DateTime now) =>
      mutedUntil != null && mutedUntil!.isAfter(now);

  /// Muted "until unmuted": the far-future sentinel, not a real time.
  bool get isMutedForever =>
      mutedUntil != null &&
      mutedUntil!.millisecondsSinceEpoch >= Limits.mutedForeverMs;
}

/// Whether [email] could be an address to share (TEAM-10): something, an
/// @, and a domain with a dot, as the rules check it.
bool looksLikeEmail(String email) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);

/// "Maria R." from "Maria Rodriguez": first name and last initial, for the
/// RSVP card only (#181).
String shortNameOf(String displayName) {
  final parts = displayName.trim().split(RegExp(r'\s+'));
  if (parts.length < 2 || parts.last.isEmpty) return displayName.trim();
  return '${parts.first} ${String.fromCharCode(parts.last.runes.first).toUpperCase()}.';
}

/// "Maria Rodriguez · Emma #7" for a guardian, "Jared Freeman #12" for a
/// member who is a player, and "Jared Freeman #12 · Emma #7" for both
/// (PLAYER-8); otherwise the name. The whole name, not "Maria R.": the
/// last initial is for the RSVP card alone (#181). [playerSummary] lists
/// the member's own number first ("#12, Emma #7"). Chat uses it with the
/// author snapshot on each message.
String nameWithPlayersOf(String displayName, String? playerSummary) {
  final summary = playerSummary?.trim() ?? '';
  if (summary.isEmpty) return displayName;
  final name = displayName.trim();
  if (!summary.startsWith('#')) return '$name · $summary';
  final comma = summary.indexOf(', ');
  if (comma < 0) return '$name $summary';
  return '$name ${summary.substring(0, comma)} · '
      '${summary.substring(comma + 2)}';
}
