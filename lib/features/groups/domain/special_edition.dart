import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';

/// How a special edition color scheme sits over a team's own (#200, the
/// owner 2026-12-20: "when this theme is applied to a theme it overrides
/// the user's personal theme selection although they can then change it to
/// whatever they want once the initial override happens ... once the team's
/// default theme gets disabled the team should revert back to the theme is
/// was before the switch"). Nothing of the team's or its members' is
/// changed to turn one on, so turning it off is the whole revert.
extension SpecialEdition on Group {
  /// A member's [pick] as it counts now: theirs, but none while a special
  /// edition scheme is on that it wasn't made over ([over] is the
  /// membership's `colorSchemeOver`, naming the one it was). The pick
  /// itself is kept, and counts again once the special edition is off.
  TeamScheme? countedPick(TeamScheme? pick, int? over) {
    if (specialScheme == null) return pick;
    final since = specialSchemeSince?.millisecondsSinceEpoch;
    return since != null && over == since ? pick : null;
  }

  /// [member]'s pick as it counts now ([countedPick]).
  TeamScheme? pickOf(Membership? member) =>
      countedPick(member?.colorScheme, member?.colorSchemeOver);

  /// What the team's members see who have no pick that counts: the
  /// special edition scheme while one is on, else the default its admins
  /// set, else nothing (each their own default).
  TeamScheme? get shownDefault => specialScheme ?? colorScheme;
}
