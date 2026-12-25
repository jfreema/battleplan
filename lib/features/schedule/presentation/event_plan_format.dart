import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

// How a coaches' plan reads (SCHED-17, #216), on the event's page, on the
// plan's own, and in the chat.

/// "Practice plan" or "Game plan" (SCHED-17).
String planTitle(AppLocalizations l10n, PlanKind kind) => switch (kind) {
  PlanKind.practice => l10n.planPractice,
  PlanKind.game => l10n.planGame,
};

/// How long a practice's activities take: "75 of 90 minutes", or "75
/// minutes" for one with no times of its own (all day).
String planMinutesLine(AppLocalizations l10n, EventPlan plan, Event event) =>
    switch (minutesOf(event)) {
      final length? => l10n.planMinutesOf(plan.minutes, length),
      null => l10n.planMinutes(plan.minutes),
    };

/// What's in [plan] for the event's page: "5 activities, 75 of 90
/// minutes", "9 players in the lineup", or "Has notes". What to add when
/// there's nothing.
String planSummary(
  AppLocalizations l10n,
  EventPlan? plan,
  Event event,
  PlanKind kind,
) {
  if (plan == null || !plan.hasAny(kind)) {
    return kind == PlanKind.practice
        ? l10n.planRowAddPractice
        : l10n.planRowAddGame;
  }
  return switch (kind) {
    PlanKind.practice when plan.activities.isNotEmpty =>
      '${l10n.planRowActivities(plan.activities.length)}, '
          '${planMinutesLine(l10n, plan, event)}',
    PlanKind.game when plan.lineup.isNotEmpty => l10n.planRowPlayers(
      plan.lineup.length,
    ),
    _ => l10n.planRowNotes,
  };
}

/// What a player's RSVP says beside their name in a lineup: "Can't go",
/// "Maybe", or "Hasn't answered".
typedef PlayerMark = ({String label, bool cannotGo});

/// [mark]'s look on a card: Can't go in the red and bold, the others as
/// the text around them.
TextStyle? markStyle(GumdropColors card, PlayerMark mark) => mark.cannotGo
    ? TextStyle(color: card.cherry.text, fontWeight: AppFonts.bold)
    : null;

/// The lineup as the chat gets it (SCHED-17): what it's for, then the
/// names and positions, numbered in batting order, or the starters and the
/// bench. A player who isn't on the team any more is left out.
String lineupMessage(
  AppLocalizations l10n,
  Event event,
  EventPlan plan,
  Map<PlayerId, Player> players, {
  required String date,
  required bool batting,
}) {
  String line(LineupSpot s) =>
      [players[s.playerId]!.eventLabel, ?s.position].join(', ');
  List<LineupSpot> known(List<LineupSpot> spots) => [
    for (final s in spots)
      if (players.containsKey(s.playerId)) s,
  ];
  final title = l10n.planLineupFor(event.title, date);
  if (batting) {
    return [
      title,
      for (final (i, s) in known(plan.lineup).indexed) '${i + 1}. ${line(s)}',
    ].join('\n');
  }
  final starters = known(plan.starters);
  final bench = known(plan.bench);
  return [
    title,
    if (starters.isNotEmpty) ...[
      '',
      l10n.planStarters,
      for (final s in starters) line(s),
    ],
    if (bench.isNotEmpty) ...[
      '',
      l10n.planBench,
      for (final s in bench) line(s),
    ],
  ].join('\n');
}
