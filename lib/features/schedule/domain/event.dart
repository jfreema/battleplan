import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'event.freezed.dart';

/// A game, scrimmage, practice, or other event on a team's schedule (ARCH §6.2
/// `events`, SCHED-3). Times are instants; [timeZone] says where the
/// wall-clock time was set. All-day events also carry their dates, which
/// never shift with the viewer's zone (SCHED-9).
@freezed
abstract class Event with _$Event {
  const factory({
    required EventId id,
    required GroupId groupId,
    required EventType type,
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    required String timeZone,
    required String createdBy,

    /// The form's Notes; '' when none.
    @Default('') String description,
    EventLocation? location,

    /// A web page for it (#185): an http or https link, as `websiteOf`
    /// reads one (website.dart), which the event's page opens in the
    /// device's browser. Null when it has none.
    String? website,
    @Default(false) bool allDay,

    /// 'YYYY-MM-DD', set only on all-day events. [endDate] is the last day.
    String? startDate,
    String? endDate,

    /// Games and scrimmages only ([EventTypeGameFields], SCHED-3):
    /// "Arrive 30 min early".
    int? arriveMinutesBefore,
    String? opponent,
    HomeAway? homeAway,
    @Default(true) bool rsvpEnabled,

    DateTime? rsvpDeadline,

    /// Minutes before the start, from [reminderOffsetsMinutes] (SCHED-8).
    @Default(<int>[]) List<int> reminderOffsets,
    @Default(true) bool notifyTeam,

    /// Whether its card went in the chat when it was made (SCHED-3). Off
    /// unless set, as the server reads it.
    @Default(false) bool postToChat,

    /// Set by Functions on events of a repeating series (SCHED-6).
    String? seriesId,

    /// The occurrence's date in [timeZone], 'YYYY-MM-DD'.
    String? seriesDate,

    /// Fields edited with "This event"; later series edits leave them be.
    @Default(<String>[]) List<String> seriesOverrides,

    /// Kept by the server from the RSVPs: [rsvpCounts] counts players, and
    /// [staffCounts] everyone answering for themselves, coaches and others
    /// (PLAYER-6, D34). Events made before one team type may still count
    /// members in [rsvpCounts].
    @Default(RsvpCounts()) RsvpCounts rsvpCounts,
    @Default(RsvpCounts()) RsvpCounts staffCounts,

    /// Set once when canceled (SCHED-7); never cleared.
    DateTime? canceledAt,
    String? canceledBy,

    /// What the person canceling it said (#171): "Rained out, makeup
    /// TBD"; '' when nothing.
    @Default('') String cancelNote,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _Event;

  const new _();

  /// This event without what every answer and edit changes (#54): its
  /// counts and [updatedAt]. What a screen that shows neither watches, so
  /// an answer coming in doesn't draw it again.
  Event withoutAnswers() => copyWith(
    rsvpCounts: const RsvpCounts(),
    staffCounts: const RsvpCounts(),
    updatedAt: null,
  );

  bool get isCanceled => canceledAt != null;

  /// Whether canceling it at [now] starts with Post to chat checked
  /// (#171): it isn't over and starts within [cancelPostWithin], when the
  /// team is looking out for it. One further off would only clutter the
  /// chat.
  bool cancelPostsByDefault(DateTime now) =>
      endAt.isAfter(now) && startAt.difference(now) <= cancelPostWithin;

  /// A game or a scrimmage: it has an opponent, home or away, and an
  /// arrival time (#183).
  bool get hasGameFields => type.hasGameFields;

  bool get inSeries => seriesId != null;

  /// Whether the deadline has passed at [now]; after it only admins can
  /// change answers (SCHED-5).
  bool deadlinePassedAt(DateTime now) =>
      rsvpDeadline != null && !now.isBefore(rsvpDeadline!);

  /// Whether anyone can answer at all: RSVPs on and not canceled.
  bool get takesRsvps => rsvpEnabled && !isCanceled;

  /// Started before [now]; Past lists these (SCHED-1).
  bool startedBefore(DateTime now) => startAt.isBefore(now);

  /// Over at [now]: its event page says Ended (SCHED-4, #35).
  bool endedBefore(DateTime now) => !endAt.isAfter(now);
}

/// Where an event is: its name, its address, and the place on Google Maps
/// it's pinned to. Any of them may be missing, not all three: since 1.5.0 a
/// pin alone is a place (#145, #149). A note may say where exactly, once
/// there (#163).
@freezed
abstract class EventLocation with _$EventLocation {
  const factory({
    @Default('') String name,
    @Default('') String address,

    /// The place on Google Maps it's pinned to (#145): Google's place ID,
    /// which Directions opens. Only the ID is kept, as Google's terms
    /// allow; the name and address are the coach's own.
    String? placeId,

    /// Where exactly, once there: "Field 4", "In the back" (#163). Shown
    /// under the place, never searched for in Maps; a place needs a name,
    /// an address, or a pin, and a note alone isn't one.
    @Default('') String note,
  }) = _EventLocation;

  const new _();

  /// "Riverside Park", or the address when there's no name; empty for a
  /// place that's only a pin, which placeLabel words (#149).
  String get label => name.isNotEmpty ? name : address;

  /// What Directions searches for in Maps: the address when known.
  String get mapsQuery => address.isNotEmpty
      ? (name.isNotEmpty ? '$name, $address' : address)
      : name;
}

/// Going, maybe, and not going counts (`rsvpCounts`, `staffCounts`).
@freezed
abstract class RsvpCounts with _$RsvpCounts {
  const factory({
    @Default(0) int going,
    @Default(0) int maybe,
    @Default(0) int notGoing,
  }) = _RsvpCounts;

  const new _();

  int get answered => going + maybe + notGoing;

  /// Both counts together, for a team without players.
  RsvpCounts operator +(RsvpCounts other) => RsvpCounts(
    going: going + other.going,
    maybe: maybe + other.maybe,
    notGoing: notGoing + other.notGoing,
  );

  int of(RsvpStatus status) => switch (status) {
    RsvpStatus.going => going,
    RsvpStatus.maybe => maybe,
    RsvpStatus.notGoing => notGoing,
  };
}

/// The types played against another team (#183, owner's request
/// 2026-12-11: "Add an event type to teams. Scrimmage which is similar to
/// a game and there should also be an arrival time option just like games
/// have."). A game and a scrimmage each have an opponent, home or away,
/// and an arrival time; the rules keep those off every other type
/// (`gameFieldsOk`), and the server's `hasGameFields` says the same.
extension EventTypeGameFields on EventType {
  bool get hasGameFields =>
      this == EventType.game || this == EventType.scrimmage;
}

/// Which kinds of events the schedule shows (SCHED-2's filter).
enum EventFilter {
  games,
  practices,
  other;

  /// The filter an event falls under: a scrimmage is with the games
  /// (#183), and meetings, socials, and other events are all "Other".
  static EventFilter of(EventType type) => switch (type) {
    EventType.game || EventType.scrimmage => games,
    EventType.practice => practices,
    _ => other,
  };
}

/// "vs. Eagles" at home (or when it's not set), "@ Eagles" away: the
/// title a game gets when it's left blank (SCHED-3).
String autoGameTitle(String opponent, HomeAway? homeAway) {
  final o = opponent.trim();
  if (o.isEmpty) return '';
  return homeAway == HomeAway.away ? '@ $o' : 'vs. $o';
}

/// "Scrimmage vs. Eagles", "Scrimmage @ Eagles", or "Scrimmage" without an
/// opponent: the title a scrimmage gets when it's left blank (#183), as
/// the Title list's Scrimmage named one since #138, so a calendar or a
/// push that shows only the title still says it's a scrimmage.
String autoScrimmageTitle(String opponent, HomeAway? homeAway) {
  final versus = autoGameTitle(opponent, homeAway);
  return versus.isEmpty ? 'Scrimmage' : 'Scrimmage $versus';
}

/// The title a Practice, Scrimmage, Meeting or Social left blank saves
/// with: its type's name, as the schedule writes it (SCHED-3; #17,
/// 2026-11-16: until then Save asked for a title, and said so out of
/// sight). A game titles itself from its opponent ([autoGameTitle]), and
/// so does a scrimmage that has one ([autoScrimmageTitle]); Other still
/// needs one typed, so it's empty. Saved as text, so in English, as the
/// type names are.
String autoTypeTitle(EventType type) => switch (type) {
  EventType.practice => 'Practice',
  EventType.scrimmage => 'Scrimmage',
  EventType.meeting => 'Meeting',
  EventType.social => 'Social',
  EventType.game || EventType.other => '',
};

/// What a blank title saves as for [type]: a game's or a scrimmage's from
/// its opponent, any other type's from [autoTypeTitle].
String autoEventTitle(EventType type, String opponent, HomeAway? homeAway) =>
    switch (type) {
      EventType.game => autoGameTitle(opponent, homeAway),
      EventType.scrimmage => autoScrimmageTitle(opponent, homeAway),
      _ => autoTypeTitle(type),
    };

/// How near an event has to be for canceling it to offer the chat first
/// (#171).
const cancelPostWithin = Duration(days: 7);

/// How an event is canceled (SCHED-7, #171): whether the team is told,
/// whether the chat gets the event's card marked Canceled, and a note for
/// both and for the event's page.
@freezed
abstract class CancelOptions with _$CancelOptions {
  const factory({
    /// Tell the team, as a cancel always did.
    @Default(true) bool notify,

    /// Post the event's card in the chat, from whoever cancels it.
    @Default(false) bool postToChat,

    /// One line ([cleanCancelNote]); '' for none.
    @Default('') String note,
  }) = _CancelOptions;
}

/// A cancel's note as it's saved (#171): one line with its spaces tidied,
/// no longer than [Limits.eventCancelNoteMax] as the server counts it
/// (UTF-16 units, which the rules' count of characters never exceeds). A
/// long one is cut between characters, never through an emoji's two
/// halves.
String cleanCancelNote(String raw) {
  final line = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (line.length <= Limits.eventCancelNoteMax) return line;
  final kept = StringBuffer();
  for (final rune in line.runes) {
    final next = String.fromCharCode(rune);
    if (kept.length + next.length > Limits.eventCancelNoteMax) break;
    kept.write(next);
  }
  return kept.toString().trimRight();
}
