import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';

/// Who may do what on the schedule, as the rules decide it (ARCH §6.3).
/// The screens show only what these allow; the server checks again.

/// Making events (SCHED-3, Q12): admins, and members when the team turns
/// on `membersCanCreateEvents`; super admins on any team, as the rules and
/// saveEventSeries let them (§3). Never on an archived team (TEAM-9). Full
/// storage blocks it too, but the + button stays to say why (STORE-4).
bool canCreateEvents(Group group, Membership? me, {bool superAdmin = false}) =>
    !group.isArchived &&
    (superAdmin ||
        (me != null && (me.isAdmin || group.settings.membersCanCreateEvents)));

/// Editing, canceling, and deleting [event]: admins and super admins, or
/// its creator, even after the team stops letting members make events
/// (§3 "own only", as the rules and saveEventSeries decide it).
bool canManageEvent(
  Event event,
  Group group,
  Membership? me, {
  bool superAdmin = false,
}) =>
    !group.isArchived &&
    (superAdmin ||
        (me != null && (me.isAdmin || event.createdBy == me.uid.value)));

/// Adding, changing, and removing an event's assignments, and assigning
/// people (SCHED-15): the team's admins and super admins, on a team that
/// isn't archived, as the rules decide.
bool canManageAssignments(
  Group group,
  Membership? me, {
  bool superAdmin = false,
}) => !group.isArchived && (superAdmin || (me?.isAdmin ?? false));

/// Taking an open assignment, or giving up one's own (SCHED-15): anyone on
/// the team, on a team that isn't archived.
bool canVolunteer(Group group, Membership? me) =>
    !group.isArchived && me != null;

/// Posting [event] in the chat again as a reminder (SCHED-8): whoever
/// manages it ([canManageEvent]), while it's on and not over, as
/// repostEvent checks too.
bool canRepost(
  Event event,
  Group group,
  Membership? me, {
  bool superAdmin = false,
  DateTime? now,
}) =>
    me != null &&
    canManageEvent(event, group, me, superAdmin: superAdmin) &&
    !event.isCanceled &&
    event.endAt.isAfter(now ?? DateTime.now());

/// Posting a reminder for only whoever hasn't RSVP'd (SCHED-8, #161):
/// whoever may post a reminder ([canRepost]), on an event that takes
/// RSVPs, hasn't started, and is before its deadline, as repostEvent
/// checks too.
bool canRemindUnanswered(
  Event event,
  Group group,
  Membership? me, {
  bool superAdmin = false,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  return canRepost(event, group, me, superAdmin: superAdmin, now: at) &&
      event.takesRsvps &&
      event.startAt.isAfter(at) &&
      !event.deadlinePassedAt(at);
}

/// "Email people who haven't RSVP'd" (SCHED-14): when a reminder for only
/// them may be posted ([canRemindUnanswered]), on a team, as
/// emailRsvpReminder checks too.
bool canEmailRsvpReminder(
  Event event,
  Group group,
  Membership? me, {
  bool superAdmin = false,
  DateTime? now,
}) =>
    // It emails players' people, so not in a basic group yet (TEAM-14).
    group.hasPlayers &&
    canRemindUnanswered(event, group, me, superAdmin: superAdmin, now: now);

/// Whether [me] may answer on [event] at [now]: RSVPs on, not canceled,
/// an active team, and before the deadline unless an admin (SCHED-5).
bool canAnswerNow(Event event, Group group, Membership? me, DateTime now) =>
    me != null &&
    !group.isArchived &&
    event.takesRsvps &&
    (!event.deadlinePassedAt(now) || me.isAdmin);

/// The people the signed-in person answers for (PLAYER-6). On a team
/// ([isTeam]), only players: the active players they're linked to, their
/// own player first (marked [Participant.isMe]), then the ones they're a
/// guardian of. Coaches and other adults have no answer of their own. In a
/// group, which has no players, only themselves.
List<Participant> participantsFor({
  required Membership me,
  required bool isTeam,
  List<Player> players = const [],
  List<GuardianLink> links = const [],
}) {
  if (!isTeam) {
    return [
      Participant(
        type: ParticipantType.member,
        id: me.uid.value,
        name: me.displayName,
      ),
    ];
  }
  final mine = linksOf(me.uid, links);
  final mySelf = {
    for (final l in mine)
      if (l.isSelf) l.playerId,
  };
  final myPlayers = [
    // The member's own player first, then the players they're here for.
    for (final p in players)
      if (mySelf.contains(p.id)) p,
    for (final p in players)
      if (!mySelf.contains(p.id) && mine.any((l) => l.playerId == p.id)) p,
  ];
  return [
    for (final p in myPlayers)
      if (!p.isPending)
        playerParticipant(p).copyWith(isMe: mySelf.contains(p.id)),
  ];
}

/// A player as someone to answer for (PLAYER-6), shown in an event's
/// lists with their last name's initial, "Emma R. #7" (#173).
Participant playerParticipant(Player p) => Participant(
  type: ParticipantType.player,
  id: p.id.value,
  name: p.displayName,
  label: p.eventLabel,
);

/// Everyone who can be answered for on an event (SCHED-4, PLAYER-6). On
/// a team ([isTeam]), the active players, in `main`; members' own answers,
/// as from before RSVPs were players only, are hidden. In a group,
/// everyone in `staff`, each answering for themselves. "No reply" lists
/// those without an answer.
({List<Participant> main, List<Participant> staff}) eventParticipants(
  List<Membership> roster,
  List<Player> players, {
  required bool isTeam,
}) {
  if (!isTeam) {
    return (
      main: const [],
      staff: [
        for (final m in roster)
          Participant(
            type: ParticipantType.member,
            id: m.uid.value,
            name: m.displayName,
          ),
      ],
    );
  }
  return (
    main: [
      for (final p in players)
        if (!p.isPending) playerParticipant(p),
    ],
    staff: const [],
  );
}

/// The answer [participantId] gave, if any.
Rsvp? answerOf(Iterable<Rsvp> rsvps, String participantId) =>
    rsvps.where((r) => r.participantId == participantId).firstOrNull;

/// Who can answer an event (`total`): on a team ([isTeam]), its active
/// players; in a group, its members. And how many of them haven't yet
/// (`open`), going by its [rsvps] (SCHED-8).
({int open, int total}) unansweredOf(
  Iterable<Rsvp> rsvps,
  List<Membership> roster,
  List<Player> players, {
  required bool isTeam,
}) {
  final everyone = eventParticipants(roster, players, isTeam: isTeam);
  final counted = isTeam ? everyone.main : everyone.staff;
  return (
    open: counted.where((p) => answerOf(rsvps, p.id) == null).length,
    total: counted.length,
  );
}

/// Whether an admin's answer for [uid] is about themselves or someone
/// else, for "Set RSVP for a member or player" (SCHED-4).
bool isSelf(Participant p, UserId uid) =>
    p.type == ParticipantType.member && p.id == uid.value;
