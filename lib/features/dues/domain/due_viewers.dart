import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/domain/player.dart';

/// Someone whose Dues page an admin can look at (DUES-8, #237).
typedef DueViewer = ({
  /// A member, or a player whose family has nobody on the app yet.
  ParticipantType type,
  String id,
  String name,

  /// On a team, the players they pay for, as the roster names them; empty
  /// for a player, and in a group.
  List<String> players,

  /// A player with nobody linked to them at all. False for one whose family
  /// has been invited, or whom the team's settings keep from me (TEAM-5):
  /// nothing is said of those.
  bool nobody,
});

/// Whose Dues page See as a family offers (DUES-8, #237), by name: in a
/// group (not [isTeam]), every member who has joined but [me]. On a team,
/// everyone who has joined and is linked to one of its [players], but [me],
/// whose own is a tap away on the Team tab; then each player none of the
/// [roster] is linked to, so a coach can look before any family has joined.
/// A member linked to nobody isn't offered: they have no dues to show.
List<DueViewer> dueViewers({
  required bool isTeam,
  required List<Membership> roster,
  required UserId me,
  List<Player> players = const [],
  List<GuardianLink> links = const [],
}) {
  int byName(DueViewer a, DueViewer b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());
  final joined = [
    for (final m in roster)
      if (!m.pending) m,
  ];
  if (!isTeam) {
    return [
      for (final m in joined)
        if (m.uid != me)
          (
            type: ParticipantType.member,
            id: m.uid.value,
            name: m.displayName,
            players: const [],
            nobody: false,
          ),
    ]..sort(byName);
  }
  final active = [
    for (final p in players)
      if (!p.isPending) p,
  ];
  final here = {for (final m in joined) m.uid};
  final families = <DueViewer>[];
  for (final m in joined) {
    if (m.uid == me) continue;
    final theirs = {
      for (final l in links)
        if (l.uid == m.uid) l.playerId,
    };
    final names = [
      for (final p in active)
        if (theirs.contains(p.id)) p.label,
    ];
    if (names.isEmpty) continue;
    families.add((
      type: ParticipantType.member,
      id: m.uid.value,
      name: m.displayName,
      players: names,
      nobody: false,
    ));
  }
  final alone = <DueViewer>[];
  for (final p in active) {
    final own = links.where((l) => l.playerId == p.id);
    if (own.any((l) => here.contains(l.uid))) continue;
    alone.add((
      type: ParticipantType.player,
      id: p.id.value,
      name: p.label,
      players: const [],
      nobody: own.isEmpty,
    ));
  }
  return [...families..sort(byName), ...alone..sort(byName)];
}
