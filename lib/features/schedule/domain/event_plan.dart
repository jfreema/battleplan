import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'event_plan.freezed.dart';

/// The coaches' plan for an event (`eventPlans/{eventId}`, SCHED-17, #216):
/// a practice's [activities], or a game's [lineup], and [notes]. Only the
/// team's coaches and admins, and super admins, ever read one, so it's a
/// record of its own rather than part of the event, which every member
/// reads. It keeps both kinds, so an event that changes from a practice to
/// a game and back has what it had.
@freezed
abstract class EventPlan with _$EventPlan {
  const factory({
    required GroupId groupId,
    required EventId eventId,

    /// A practice's activities, in the order they're done.
    @Default(<PlanActivity>[]) List<PlanActivity> activities,

    /// A game's lineup, in batting order for baseball and softball.
    @Default(<LineupSpot>[]) List<LineupSpot> lineup,

    /// The coaches' notes; '' when none.
    @Default('') String notes,

    /// Who changed it last, by uid.
    String? updatedBy,
    DateTime? updatedAt,
  }) = _EventPlan;

  const new _();

  /// Nothing in it at all, as when a coach has emptied it: the same as none.
  bool get isEmpty => activities.isEmpty && lineup.isEmpty && notes.isEmpty;

  /// Whether an event of [kind] has anything to show from it.
  bool hasAny(PlanKind kind) =>
      notes.isNotEmpty ||
      switch (kind) {
        PlanKind.practice => activities.isNotEmpty,
        PlanKind.game => lineup.isNotEmpty,
      };

  /// How long the activities take altogether.
  int get minutes => activities.fold(0, (sum, a) => sum + a.minutes);

  /// Who plays from the start (in batting order), and who's on the bench.
  List<LineupSpot> get starters => [
    for (final s in lineup)
      if (!s.bench) s,
  ];
  List<LineupSpot> get bench => [
    for (final s in lineup)
      if (s.bench) s,
  ];

  /// [other]'s part for [kind], and its notes, in place of this one's:
  /// Copy from another practice, or game. A player who isn't on the team
  /// any more ([onTeam]) is left out.
  EventPlan withCopyOf(
    EventPlan other,
    PlanKind kind, {
    Set<PlayerId> onTeam = const {},
  }) => switch (kind) {
    PlanKind.practice => copyWith(
      activities: other.activities,
      notes: other.notes,
    ),
    PlanKind.game => copyWith(
      lineup: [
        for (final s in other.lineup)
          if (onTeam.contains(s.playerId)) s,
      ],
      notes: other.notes,
    ),
  };
}

/// One thing a practice does: "Hitting", 20 minutes, "Two stations".
@freezed
abstract class PlanActivity with _$PlanActivity {
  const factory({
    /// Its own within the plan, so one being edited is still found after
    /// another coach moves it.
    required String id,
    required String name,
    @Default(0) int minutes,
    String? note,
  }) = _PlanActivity;
}

/// One player in a game's lineup. Only the player's ID is kept: the name
/// is the roster's.
@freezed
abstract class LineupSpot with _$LineupSpot {
  const factory({
    required PlayerId playerId,

    /// "SS", "Left field"; null when none is given.
    String? position,

    /// On the bench at the start. Never in a batting order.
    @Default(false) bool bench,
  }) = _LineupSpot;
}

/// The two kinds of plan: a practice's activities, or a game's lineup.
enum PlanKind {
  practice,
  game;

  /// What an event of [type] has: a practice plan, a game plan for a game
  /// or a scrimmage (#183), or none.
  static PlanKind? of(EventType type) => switch (type) {
    EventType.practice => practice,
    EventType.game || EventType.scrimmage => game,
    _ => null,
  };
}

/// Which parts of a plan a change writes, so two coaches changing
/// different parts at once both keep theirs.
enum PlanPart { activities, lineup, notes }

/// Whether [sport]'s lineup is a batting order: baseball's and softball's.
/// The rest have starters and a bench.
bool hasBattingOrder(Sport sport) =>
    sport == Sport.baseball || sport == Sport.softball;

/// [sport]'s positions, as coaches shorten them on a lineup card, offered
/// with a tap; any other can be typed. None for a sport without its own.
List<String> positionsOf(Sport sport) => switch (sport) {
  Sport.baseball => const [
    'P', 'C', '1B', '2B', '3B', 'SS', 'LF', 'CF', 'RF', 'DH', //
  ],
  Sport.softball => const [
    'P', 'C', '1B', '2B', '3B', 'SS', 'LF', 'CF', 'RF', 'DP', 'FLEX', //
  ],
  Sport.basketball => const ['PG', 'SG', 'SF', 'PF', 'C'],
  Sport.football => const [
    'QB', 'RB', 'WR', 'TE', 'OL', 'DL', 'LB', 'CB', 'S', 'K', 'P', //
  ],
  Sport.hockey => const ['G', 'LD', 'RD', 'C', 'LW', 'RW'],
  Sport.lacrosse => const ['G', 'D', 'LSM', 'M', 'FO', 'A'],
  Sport.soccer => const ['GK', 'LB', 'CB', 'RB', 'CM', 'LW', 'RW', 'ST'],
  Sport.volleyball => const ['S', 'OH', 'MB', 'OPP', 'L', 'DS'],
  Sport.other => const [],
};

/// When each of [activities] starts, one after another from [start]: 6:00
/// Warm-up, 6:10 Hitting.
List<DateTime> activityTimes(
  DateTime start,
  Iterable<PlanActivity> activities,
) {
  final times = <DateTime>[];
  var at = start;
  for (final a in activities) {
    times.add(at);
    at = at.add(Duration(minutes: a.minutes));
  }
  return times;
}

/// How long [event] is, in minutes, for the plan's "75 of 90 minutes".
/// Null when it has no times to go by: an all-day event, or one that ends
/// as it starts.
int? minutesOf(Event event) {
  if (event.allDay) return null;
  final minutes = event.endAt.difference(event.startAt).inMinutes;
  return minutes > 0 ? minutes : null;
}

/// [list] with the item at [from] moved to [to], as a drag leaves it.
List<T> movedItem<T>(List<T> list, int from, int to) {
  final out = [...list];
  final item = out.removeAt(from);
  return out..insert(to.clamp(0, out.length), item);
}

/// A plan's text as it's saved: trimmed and at most [max] characters,
/// counted as the server counts them and never cutting an emoji in half.
String planText(String raw, int max) {
  final text = raw.trim();
  if (text.length <= max) return text;
  final kept = StringBuffer();
  for (final rune in text.runes) {
    final next = String.fromCharCode(rune);
    if (kept.length + next.length > max) break;
    kept.write(next);
  }
  return kept.toString().trimRight();
}
