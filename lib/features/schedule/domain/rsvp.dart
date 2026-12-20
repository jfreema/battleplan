import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'rsvp.freezed.dart';

/// One answer to an event (`rsvps/{eventId}_{participantId}`, SCHED-5).
/// There's exactly one per event and participant: two guardians, or a
/// player and their guardian, write the same player's record, and the
/// latest answer counts (PLAYER-6). No record means "No reply".
@freezed
abstract class Rsvp with _$Rsvp {
  const factory({
    required EventId eventId,
    required GroupId groupId,
    required ParticipantType participantType,

    /// A uid for members, a player ID for players.
    required String participantId,
    required String participantName,
    required RsvpStatus status,

    /// Who gave the answer: "Answered by Maria" (PLAYER-6).
    @Default('') String respondedBy,
    DateTime? eventStartAt,
    DateTime? updatedAt,

    /// True until the server has it (SCHED-5 works offline).
    @Default(false) bool pending,
  }) = _Rsvp;
}

/// Someone an RSVP can be given for: a member answering for themselves
/// (anyone in a group, a coach on a team whose coaches RSVP too), or a
/// player (PLAYER-6).
@freezed
abstract class Participant with _$Participant {
  const factory({
    required ParticipantType type,
    required String id,

    /// The member's display name, or the player's.
    required String name,

    /// "Emma R. #7" for a player (PLAYER-8, #173).
    String? label,

    /// The signed-in member is this player ("I am this player").
    @Default(false) bool isMe,

    /// A coach answering for themselves on a team whose coaches RSVP too
    /// (#199): asked "Are you coaching?", and counted apart from the
    /// players.
    @Default(false) bool isCoach,
  }) = _Participant;

  const new _();

  bool get isPlayer => type == ParticipantType.player;

  String get shownName => label ?? name;

  /// The first word of [name], for an RSVP row ("Luke"), as a player's
  /// label takes it.
  String get firstName {
    final words = name.trim().split(RegExp(r'\s+'));
    return words.first.isEmpty ? name : words.first;
  }
}

/// An answer about to be written (SCHED-4, SCHED-5). Its note is written
/// on its own ([RsvpNote], #198).
@freezed
abstract class RsvpAnswer with _$RsvpAnswer {
  const factory({
    required Participant participant,
    required RsvpStatus status,
  }) = _RsvpAnswer;
}

/// A note on an answer (`rsvpNotes/{eventId}_{participantId}`, #198,
/// SCHED-5): "Have to leave early", up to [Limits.rsvpNoteMax] characters.
/// It's kept apart from the answer, which everyone on the team reads: only
/// the person it's about, whoever answers for them (the member who is the
/// player, and its guardians), the team's admins and coaches, and super
/// admins read it, as the rules say. It stays when the answer is cleared or
/// changed, until it's edited or removed. No record means no note.
@freezed
abstract class RsvpNote with _$RsvpNote {
  const factory({
    required EventId eventId,
    required GroupId groupId,
    required ParticipantType participantType,

    /// A uid for members, a player ID for players, as on the answer.
    required String participantId,
    required String note,

    /// Who wrote it last.
    @Default('') String updatedBy,
    DateTime? updatedAt,

    /// True until the server has it.
    @Default(false) bool pending,
  }) = _RsvpNote;
}
