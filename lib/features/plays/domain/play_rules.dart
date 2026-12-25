import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';

/// Whether [me] may draw, change, copy, and delete the team's plays
/// (BOARD-4): its admins, the play makers they pick (#63), and super admins
/// (SPEC §3), on an open team. Everyone on the team views them. Never a
/// read-only member (TEAM-18). A basic group has none (TEAM-14).
bool canEditPlays(Group group, Membership? me, {bool superAdmin = false}) =>
    group.hasPlayers &&
    !group.isArchived &&
    (superAdmin ||
        (me != null && (me.isAdmin || (me.playMaker && !me.isReadOnly))));

/// Whether [me] may post a play in the team's chat (BOARD-5): anyone on the
/// team, on an open one, but for its read-only members (TEAM-18).
bool canPostPlays(Group? group, Membership? me) =>
    group != null && !group.isArchived && me != null && !me.isReadOnly;
