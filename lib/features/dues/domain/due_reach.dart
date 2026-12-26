import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/domain/player.dart';

/// Who a reminder about a due reaches (DUES-7, #231): what Remind says it
/// will do, before it's tapped.
typedef DueReach = ({
  /// How many families still owe and have someone to tell, brothers and
  /// sisters counted once; in a basic group, how many people.
  int families,

  /// Whether to call them families: someone in them is a guardian. Players
  /// with their own phones, and a group's members, are people.
  bool areFamilies,

  /// The players who still owe and have nobody on the app, by first name.
  List<String> nobody,
});

/// The [DueReach] of [charges], everyone's shares of one due, as the server's
/// `remindDue` finds them: only shares with something left on them, a
/// player's linked members or the member a share is for, and nobody who's
/// still invited ([roster] says who has joined). Not [me], who's asking: a
/// family that's only me isn't told, and isn't said to have nobody either.
/// A player no longer on the team ([players]) is left out of both.
DueReach dueReach({
  required List<DueCharge> charges,
  required List<Membership> roster,
  required List<Player> players,
  required List<GuardianLink> links,
  required UserId me,
}) {
  final joined = {
    for (final m in roster)
      if (!m.pending) m.uid,
  };
  final onTeam = {for (final p in players) p.id.value};
  // Who to tell, share by share, merged where two share a person: that's one
  // family with two players on the due.
  final families = <Set<UserId>>[];
  final nobody = <String>[];
  var areFamilies = false;
  for (final c in charges) {
    if (c.status != DueStatus.owed) continue;
    final Set<UserId> people;
    if (c.participantType == ParticipantType.member) {
      people = {UserId(c.participantId)}.intersection(joined);
    } else {
      final own = links.where(
        (l) => l.playerId.value == c.participantId && joined.contains(l.uid),
      );
      people = {for (final l in own) l.uid};
      if (people.isEmpty && onTeam.contains(c.participantId)) {
        nobody.add(c.participantName.split(' ').first);
      }
      if (own.any((l) => !l.isSelf && l.uid != me)) areFamilies = true;
    }
    if (people.isEmpty) continue;
    final same = families.where((f) => f.any(people.contains)).toList();
    families
      ..removeWhere(same.contains)
      ..add({...people, for (final f in same) ...f});
  }
  return (
    families: families.where((f) => f.any((uid) => uid != me)).length,
    areFamilies: areFamilies,
    nobody: nobody..sort(),
  );
}
