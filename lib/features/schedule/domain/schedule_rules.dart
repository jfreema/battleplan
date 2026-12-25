import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';

/// Who may do what on the schedule, as the rules decide it (ARCH §6.3).
/// The screens show only what these allow; the server checks again.

/// Making events (SCHED-3, Q12): admins, and members when the team turns
/// on `membersCanCreateEvents`; super admins on any team, as the rules and
/// saveEventSeries let them (§3). Never on an archived team (TEAM-9), nor
/// by a read-only member (TEAM-18). Full storage blocks it too, but the +
/// button stays to say why (STORE-4).
bool canCreateEvents(Group group, Membership? me, {bool superAdmin = false}) =>
    !group.isArchived &&
    (superAdmin ||
        (me != null &&
            (me.isAdmin ||
                (group.settings.membersCanCreateEvents && !me.isReadOnly))));

/// Being offered Import on Schedule and in New event (#22, #221): the
/// team's admins, as Team settings has it under For admins (IMPORT-1),
/// never on an archived team. A member who may add events adds them one by
/// one.
bool canImportSchedule(Group group, Membership? me) =>
    !group.isArchived && (me?.isAdmin ?? false);

/// Editing, canceling, and deleting [event]: admins and super admins, or
/// its creator, even after the team stops letting members make events
/// (§3 "own only", as the rules and saveEventSeries decide it), but not
/// once they're read-only (TEAM-18).
bool canManageEvent(
  Event event,
  Group group,
  Membership? me, {
  bool superAdmin = false,
}) =>
    !group.isArchived &&
    (superAdmin ||
        (me != null &&
            (me.isAdmin ||
                (event.createdBy == me.uid.value && !me.isReadOnly))));

/// Adding, changing, and removing an event's assignments, and assigning
/// people (SCHED-15): the team's admins and super admins, on a team that
/// isn't archived, as the rules decide.
bool canManageAssignments(
  Group group,
  Membership? me, {
  bool superAdmin = false,
}) => !group.isArchived && (superAdmin || (me?.isAdmin ?? false));

/// Taking an open assignment, or giving up one's own (SCHED-15): anyone on
/// the team, on a team that isn't archived, but for its read-only members
/// (TEAM-18), whom an admin can still assign or take off one.
bool canVolunteer(Group group, Membership? me) =>
    !group.isArchived && me != null && !me.isReadOnly;

/// Seeing the coaches' plan for [event] (SCHED-17, #216): a team's coaches
/// (TEAM-3), its admins, and super admins, on a practice, a game or a
/// scrimmage. The same people read every RSVP note (#198). Nobody else is
/// shown that there is one, whoever made the event included.
bool canSeePlan(
  Event event,
  Group group,
  Membership? me, {
  bool superAdmin = false,
}) =>
    group.hasPlayers &&
    PlanKind.of(event.type) != null &&
    (superAdmin || (me != null && (me.isAdmin || me.isCoach)));

/// Changing it (SCHED-17): whoever sees it, on a team that isn't archived,
/// but for a read-only member (TEAM-18), if one is marked Coach.
bool canEditPlan(
  Event event,
  Group group,
  Membership? me, {
  bool superAdmin = false,
}) =>
    !group.isArchived &&
    (superAdmin || !(me?.isReadOnly ?? false)) &&
    canSeePlan(event, group, me, superAdmin: superAdmin);

/// Being told at the top of the chat how many haven't answered (CHAT-21,
/// #223): a team's coaches (TEAM-3) and its admins, who are the ones to
/// chase them. It's words, with nothing to press, and the event's page
/// shows everyone the same, so a read-only coach (TEAM-18) has it too. Not
/// in a basic group, which has no coaches (TEAM-14).
bool seesNoReplies(Group group, Membership? me) =>
    group.hasPlayers && me != null && (me.isAdmin || me.isCoach);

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
/// an active team, and before the deadline unless an admin (SCHED-5). A
/// read-only member (TEAM-18) answers for nobody, their players included.
bool canAnswerNow(Event event, Group group, Membership? me, DateTime now) =>
    me != null &&
    !me.isReadOnly &&
    !group.isArchived &&
    event.takesRsvps &&
    (!event.deadlinePassedAt(now) || me.isAdmin);

/// The people the signed-in person answers for (PLAYER-6). On a team
/// ([isTeam]): the active players they're linked to, their own player first
/// (marked [Participant.isMe]), then the ones they're a guardian of; and
/// then themselves, when they're one of its coaches and the team turned
/// Coaches RSVP too on ([coachesRsvp], #199; [answersAsCoach]). Other
/// adults have no answer of their own. In a group, which has no players,
/// only themselves.
List<Participant> participantsFor({
  required Membership me,
  required bool isTeam,
  List<Player> players = const [],
  List<GuardianLink> links = const [],
  bool coachesRsvp = false,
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
    // A coach's own row comes last, after the players they're here for.
    if (answersAsCoach(
      me,
      coachesRsvp: coachesRsvp,
      players: players,
      links: links,
    ))
      coachParticipant(me),
  ];
}

/// The rows a card has for [mine], the people I answer for (#199; the
/// owner, 2026-12-20, of a chat's event card that still had his row after
/// he'd said Going: "i wanted that line missing if the coach already
/// answered"): everyone, less my own row as a coach once I've answered.
/// The schedule's cards, Your schedule and the chat's event card ask a
/// coach only until there's an answer; the answer then shows, and
/// changes, on the event's page. A player's row stays, with its answer
/// picked. [answers] is my answers on the event by participant ID, null
/// until they've arrived: a coach's row waits for them, so one that's
/// been answered never shows for a moment and goes.
List<Participant> cardParticipants(
  List<Participant> mine,
  Map<String, Rsvp>? answers,
) => [
  for (final p in mine)
    if (!p.isCoach || (answers != null && answers[p.id] == null)) p,
];

/// A player as someone to answer for (PLAYER-6), shown in an event's
/// lists with their last name's initial, "Emma R. #7" (#173).
Participant playerParticipant(Player p) => Participant(
  type: ParticipantType.player,
  id: p.id.value,
  name: p.displayName,
  label: p.eventLabel,
);

/// A coach as someone to answer for (#199): themselves, as a member.
Participant coachParticipant(Membership m) => Participant(
  type: ParticipantType.member,
  id: m.uid.value,
  name: m.displayName,
  isCoach: true,
);

/// Whether [m] has their own answer as a coach on a team (#199, PLAYER-6):
/// the team turned Coaches RSVP too on ([coachesRsvp]), they're one of its
/// coaches (marked Coach by its admins; the owner coaches until someone
/// says otherwise, TEAM-3), and they aren't one of its active players
/// themselves. A coach who plays answers once, on their player's row, and
/// counts as a player. Being an admin isn't being a coach, and a read-only
/// member (TEAM-18) answers for nobody.
bool answersAsCoach(
  Membership m, {
  required bool coachesRsvp,
  Iterable<Player> players = const [],
  Iterable<GuardianLink> links = const [],
}) =>
    coachesRsvp &&
    m.isCoach &&
    !m.isReadOnly &&
    !links.any(
      (l) =>
          l.uid == m.uid &&
          l.isSelf &&
          players.any((p) => p.id == l.playerId && !p.isPending),
    );

/// Everyone who can be answered for on an event (SCHED-4, PLAYER-6). On
/// a team ([isTeam]), the active players, in `main`, and, when it turned
/// Coaches RSVP too on ([coachesRsvp], #199), its coaches who answer for
/// themselves in `coaches` ([answersAsCoach]), who are counted apart;
/// other members' own answers, as from before RSVPs were players only, are
/// hidden. In a group, everyone in `staff`, each answering for themselves,
/// but for its read-only members (TEAM-18), who can't: one is there only
/// with an answer in [rsvps], from before or set by an admin, or when the
/// admins pick whose to set ([withReadOnly]). "No reply" lists those
/// without an answer.
({List<Participant> main, List<Participant> staff, List<Participant> coaches})
eventParticipants(
  List<Membership> roster,
  List<Player> players, {
  required bool isTeam,
  List<GuardianLink> links = const [],
  bool coachesRsvp = false,
  Iterable<Rsvp> rsvps = const [],
  bool withReadOnly = false,
}) {
  if (!isTeam) {
    return (
      main: const [],
      staff: [
        for (final m in roster)
          if (!m.isReadOnly ||
              withReadOnly ||
              answerOf(rsvps, m.uid.value) != null)
            Participant(
              type: ParticipantType.member,
              id: m.uid.value,
              name: m.displayName,
            ),
      ],
      coaches: const [],
    );
  }
  return (
    main: [
      for (final p in players)
        if (!p.isPending) playerParticipant(p),
    ],
    staff: const [],
    coaches: [
      for (final m in roster)
        if (answersAsCoach(
          m,
          coachesRsvp: coachesRsvp,
          players: players,
          links: links,
        ))
          coachParticipant(m),
    ],
  );
}

/// The answers on a team's or group's events that count (#199, PLAYER-6):
/// every player's, and in a group (not [isTeam]) everyone's. On a team a
/// member's own answer is a coach's, so none count until the team turns
/// Coaches RSVP too on ([coachesRsvp]), and then only the ones given since
/// it first did ([since], `Group.coachesRsvpSince`): what adults answered
/// before RSVPs were players only stays hidden, and so does everything
/// while it's off. An answer still on its way to the server has no time
/// yet and counts. Whose answer it is, a coach's today or not, is for
/// whoever reads them ([eventParticipants], [participantsFor]).
List<Rsvp> countedAnswers(
  Iterable<Rsvp> rsvps, {
  required bool isTeam,
  required bool coachesRsvp,
  DateTime? since,
}) {
  if (!isTeam) return rsvps.toList();
  return [
    for (final r in rsvps)
      if (r.participantType == ParticipantType.player ||
          (coachesRsvp &&
              (since == null ||
                  r.updatedAt == null ||
                  !r.updatedAt!.isBefore(since))))
        r,
  ];
}

/// [countedAnswers] for [group].
List<Rsvp> countedAnswersOn(Group group, Iterable<Rsvp> rsvps) =>
    countedAnswers(
      rsvps,
      isTeam: group.hasPlayers,
      coachesRsvp: group.coachesRsvp,
      since: group.coachesRsvpSince,
    );

/// The notes on a team's or group's answers that show (#198), as
/// [countedAnswers] has the answers: every player's, and in a group (not
/// [isTeam]) everyone's. On a team a member's own note shows only for a
/// coach who answers for themselves today ([coaches], by uid; none while
/// Coaches RSVP too is off, #199), and only one written since the team
/// first turned it on ([since]): a note left on an adult's answer from
/// before RSVPs were players only stays hidden with that answer.
List<RsvpNote> countedNotes(
  Iterable<RsvpNote> notes, {
  required bool isTeam,
  Set<String> coaches = const {},
  DateTime? since,
}) {
  if (!isTeam) return notes.toList();
  return [
    for (final n in notes)
      if (n.participantType == ParticipantType.player ||
          (coaches.contains(n.participantId) &&
              (since == null ||
                  n.updatedAt == null ||
                  !n.updatedAt!.isBefore(since))))
        n,
  ];
}

/// The answer [participantId] gave, if any.
Rsvp? answerOf(Iterable<Rsvp> rsvps, String participantId) =>
    rsvps.where((r) => r.participantId == participantId).firstOrNull;

/// Who can answer an event (`total`): on a team ([isTeam]), its active
/// players, and its coaches when they RSVP too ([coachesRsvp], #199); in a
/// group, its members, less the read-only ones with no answer (TEAM-18).
/// And how many haven't yet, going by its [rsvps] (SCHED-8): the players or
/// members in `open`, the coaches in `coaches`.
({int open, int coaches, int total}) unansweredOf(
  Iterable<Rsvp> rsvps,
  List<Membership> roster,
  List<Player> players, {
  required bool isTeam,
  List<GuardianLink> links = const [],
  bool coachesRsvp = false,
}) {
  final everyone = eventParticipants(
    roster,
    players,
    isTeam: isTeam,
    links: links,
    coachesRsvp: coachesRsvp,
    rsvps: rsvps,
  );
  final counted = isTeam ? everyone.main : everyone.staff;
  bool open(Participant p) => answerOf(rsvps, p.id) == null;
  return (
    open: counted.where(open).length,
    coaches: everyone.coaches.where(open).length,
    total: counted.length + everyone.coaches.length,
  );
}

/// How many of a team's [players] active players haven't answered [event],
/// by the event's own counts, so there are no answers to read (ARCH §10.2):
/// what a reminder's card (SCHED-8) and Next up (CHAT-21) say. An answer
/// left by a player who's off the roster still counts there, so it's never
/// under 0; [unansweredOf] goes by the answers themselves, where they're
/// already open.
int playersNotAnswered(Event event, int players) {
  final open = players - event.rsvpCounts.answered;
  return open < 0 ? 0 : open;
}

/// Whether an admin's answer for [uid] is about themselves or someone
/// else, for "Set RSVP for a member or player" (SCHED-4).
bool isSelf(Participant p, UserId uid) =>
    p.type == ParticipantType.member && p.id == uid.value;
