// Coaches RSVP too (#199; the owner, 2026-12-19: "do #199", the tracker's
// "Coaches RSVP too"): a team setting in Admin settings, off to start.
// With it on, everyone marked Coach has their own Going / Maybe / Can't go
// on every event, counted apart from the players. The count and the
// COACHES list are on the event's page only; on the schedule's cards, a
// chat's event card and Next up a coach has their own row and nobody sees
// a coach count. Turning it off hides the coaches' answers and keeps them.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/presentation/event_card.dart';
import 'package:battleplan/features/schedule/presentation/event_details_screen.dart';
import 'package:battleplan/features/schedule/presentation/next_up.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

const _a = GroupId('a');
const _zone = 'America/Chicago';

/// When Thunder turned Coaches RSVP too on.
final _since = DateTime.utc(2026, 12, 1, 18);

AuthUser _user(String uid) =>
    AuthUser(uid: uid, email: '$uid@example.com', emailVerified: true);

/// Thunder's people: Pat owns it, so coaches until someone says otherwise;
/// Lee is marked Coach; Dana is an admin who isn't a coach; Sam is Emma's
/// parent.
List<Membership> _people() => [
  testMembership('a', 'pat', role: MemberRole.owner, name: 'Pat Owner'),
  testMembership('a', 'lee', name: 'Lee Tran').copyWith(coach: true),
  testMembership('a', 'dana', role: MemberRole.admin, name: 'Dana Kim'),
  testMembership('a', 'sam', name: 'Sam Rivera'),
];

const _emma = Player(
  id: PlayerId('p1'),
  groupId: _a,
  displayName: 'Emma Rivera',
  jerseyNumber: '7',
);
const _luke = Player(
  id: PlayerId('p2'),
  groupId: _a,
  displayName: 'Luke Tran',
  jerseyNumber: '9',
);

GuardianLink _link(String uid, String player, {bool self = false}) =>
    GuardianLink(
      playerId: PlayerId(player),
      groupId: _a,
      uid: UserId(uid),
      relation: self ? PlayerRelation.self : PlayerRelation.guardian,
    );

/// Today in the team's zone.
DateTime _today() {
  final w = ZonedTime.wallClock(_zone, DateTime.now());
  return DateTime.utc(w.year, w.month, w.day);
}

/// Practice [days] from today at 6:00 PM in Chicago, 90 minutes long.
Event _event(String id, {int days = 1, DateTime? canceledAt}) {
  final start = ZonedTime.instantOf(_zone, addDays(_today(), days), 18 * 60);
  return Event(
    id: EventId(id),
    groupId: _a,
    type: EventType.practice,
    title: 'Practice',
    startAt: start,
    endAt: start.add(const Duration(minutes: 90)),
    timeZone: _zone,
    createdBy: 'pat',
    location: const EventLocation(name: 'Riverside Park'),
    canceledAt: canceledAt,
    reminderOffsets: const [1440],
  );
}

/// An answer on e1: a coach's own by default, a player's with [player].
Rsvp _answer(
  String id, {
  RsvpStatus status = RsvpStatus.going,
  bool player = false,
  DateTime? at,
  String by = '',
}) => Rsvp(
  eventId: const EventId('e1'),
  groupId: _a,
  participantType: player ? ParticipantType.player : ParticipantType.member,
  participantId: id,
  participantName: id,
  status: status,
  respondedBy: by,
  // Given after the team turned it on, unless a test says when.
  updatedAt: at ?? _since.add(const Duration(days: 1)),
);

/// The team, with Coaches RSVP too [on] since [_since].
Group _team({bool on = true}) => testGroup('a', 'Thunder').copyWith(
  memberCount: 4,
  coachesRsvp: on,
  // Kept while it's off, so the answers come back with it.
  coachesRsvpSince: _since,
);

/// Thunder as [me], on its Schedule tab unless [tab] is false: Emma and
/// Luke play, Sam is Emma's parent, and [links] adds to that.
Future<FakeRsvpRepository> _open(
  WidgetTester tester, {
  required String me,
  Group? team,
  List<Membership>? people,
  List<Player> players = const [_emma, _luke],
  List<GuardianLink> links = const [],
  List<Rsvp> answers = const [],
  List<RsvpNote> notes = const [],
  List<Event>? events,
  FakeMessageRepository? messages,
  FakeGroupRepository? groupRepo,
  bool tab = true,
  Size size = const Size(400, 1800),
}) async {
  final eventRepo = FakeEventRepository(events ?? [_event('e1')]);
  final rsvps = FakeRsvpRepository(eventRepo)
    ..rsvps.addAll(answers)
    ..notes.addAll(notes);
  await pumpApp(
    tester,
    auth: FakeAuthRepository(user: _user(me)),
    prefs: FakeLocalPrefs()..pushPrePromptShown = true,
    groups: {'a': team ?? _team()},
    groupRepo: groupRepo,
    memberships: people ?? _people(),
    eventRepo: eventRepo,
    rsvpRepo: rsvps,
    playerRepo: FakePlayerRepository(players)
      ..links.addAll([_link('sam', 'p1'), ...links]),
    messageRepo: messages,
    size: size,
  );
  if (tab) {
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
  }
  return rsvps;
}

/// The event's page, from the schedule.
Future<void> _openEvent(WidgetTester tester) async {
  await tester.tap(find.text('Practice').first);
  await tester.pumpAndSettle();
}

/// [id]'s answer buttons.
Finder _row(String id) =>
    find.byWidgetPredicate((w) => w is RsvpButtons && w.participant.id == id);

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await tester.pumpAndSettle();
}

Finder _switch() => find.widgetWithText(SwitchListTile, 'Coaches RSVP too');

void main() {
  group('Admin settings: Coaches RSVP too (TEAM-5)', () {
    testWidgets('a team has it under RSVPs, off to start, and an admin '
        'turns it on and off, one field each time, with the time it was '
        'first turned on kept', (tester) async {
      final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _user('dana')),
        groupRepo: groups,
        memberships: _people(),
        size: const Size(800, 2000),
      );
      await _go(tester, '/g/a/settings');
      await tester.ensureVisible(_switch());
      expect(find.text('RSVPs'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(_switch()).value, isFalse);
      expect(
        find.text(
          'Each coach gets their own RSVP on every event, counted apart '
          "from the players. Off hides the coaches' answers and keeps them.",
        ),
        findsOneWidget,
      );
      // After Member permissions and before Features.
      double y(String heading) => tester.getTopLeft(find.text(heading)).dy;
      expect(y('RSVPs'), greaterThan(y('Member permissions')));
      expect(y('RSVPs'), lessThan(y('Features')));

      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(_switch()).value, isTrue);
      final first = groups.groups['a']!.coachesRsvpSince;
      expect(first, groups.coachesRsvpNow);
      // Off keeps the time, and on again doesn't move it: the coaches'
      // answers from before come back.
      groups.coachesRsvpNow = DateTime.utc(2027, 3);
      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(_switch()).value, isFalse);
      expect(groups.groups['a']!.coachesRsvpSince, first);
      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(groups.groups['a']!.coachesRsvp, isTrue);
      expect(groups.groups['a']!.coachesRsvpSince, first);
      expect(groups.updates, [
        'coachesRsvp true',
        'coachesRsvp false',
        'coachesRsvp true',
      ]);
    });

    testWidgets("a basic group has no coaches to ask, so it doesn't have "
        'the setting', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _user('dana')),
        groupRepo: FakeGroupRepository({
          'a': testGroup('a', 'Book club').copyWith(kind: GroupKind.group),
        }),
        memberships: _people(),
        size: const Size(800, 2000),
      );
      await _go(tester, '/g/a/settings');
      expect(find.text('Member permissions'), findsOneWidget);
      expect(_switch(), findsNothing);
      expect(find.text('RSVPs'), findsNothing);
    });
  });

  group("the event's page", () {
    testWidgets('a coach is asked "Are you coaching?" and answers for '
        'themselves; the coaches are counted and listed apart from the '
        'players', (tester) async {
      final rsvps = await _open(
        tester,
        me: 'lee',
        answers: [_answer('p1', player: true)],
      );
      await _openEvent(tester);
      expect(find.text('Are you coaching?'), findsOneWidget);
      // One row of buttons, the coach's own, with no label beside it.
      expect(find.byType(RsvpButtons), findsOneWidget);
      expect(_row('lee'), findsOneWidget);
      expect(tester.widget<RsvpButtons>(_row('lee')).label, isNull);
      expect(tester.widget<RsvpButtons>(_row('lee')).participant.isCoach, true);
      // The players' count, then the coaches'.
      expect(find.text('1 of 2 players going'), findsOneWidget);
      expect(find.text('0 of 2 coaches going'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('0 of 2 coaches going')).dy,
        greaterThan(tester.getTopLeft(find.text('1 of 2 players going')).dy),
      );
      // The tiles count the players alone: Emma is going, Luke hasn't said.
      expect(find.text('GOING · 1'), findsOneWidget);
      expect(find.text('NO REPLY · 1'), findsOneWidget);
      // The coaches, under the players, each with No reply: the owner
      // and whoever is marked Coach, and not the admin who isn't one.
      expect(find.text('COACHES'), findsOneWidget);
      expect(find.text('Pat Owner'), findsOneWidget);
      expect(find.text('Lee Tran'), findsOneWidget);
      expect(find.text('Dana Kim'), findsNothing);
      expect(find.text('Sam Rivera'), findsNothing);
      // Theirs, and the players' count's label (as it's written, #209).
      expect(find.text('No reply'), findsNWidgets(3));
      expect(
        tester.getTopLeft(find.text('COACHES')).dy,
        greaterThan(tester.getTopLeft(find.text('NO REPLY · 1')).dy),
      );
      // Not an admin: no RSVP for a coach, and the rows aren't buttons.
      expect(find.text('RSVP for a coach'), findsNothing);
      expect(find.text('RSVP for a player'), findsNothing);

      await tester.tap(_in(_row('lee'), 'Going'));
      await tester.pumpAndSettle();
      final mine = rsvps.rsvps.firstWhere((r) => r.participantId == 'lee');
      expect(mine.participantType, ParticipantType.member);
      expect(mine.status, RsvpStatus.going);
      expect(mine.respondedBy, 'lee');
      expect(find.text('1 of 2 coaches going'), findsOneWidget);
      // The players' numbers didn't move.
      expect(find.text('1 of 2 players going'), findsOneWidget);
      expect(find.text('GOING · 1'), findsOneWidget);
      // One coach's, and the players' count's label.
      expect(find.text('No reply'), findsNWidgets(2));
      // They answered for themselves, so nobody is named as answering.
      expect(find.textContaining('Answered by'), findsNothing);
    });

    testWidgets('a parent who coaches gets both: "Is Luke going?" and then '
        '"Are you coaching?", each its own answer', (tester) async {
      final rsvps = await _open(tester, me: 'lee', links: [_link('lee', 'p2')]);
      await _openEvent(tester);
      expect(find.text('Is Luke going?'), findsOneWidget);
      expect(find.text('Are you coaching?'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Are you coaching?')).dy,
        greaterThan(tester.getTopLeft(find.text('Is Luke going?')).dy),
      );
      expect(find.byType(RsvpButtons), findsNWidgets(2));
      await tester.tap(_in(_row('p2'), 'Going'));
      await tester.pumpAndSettle();
      await tester.tap(_in(_row('lee'), "Can't go"));
      await tester.pumpAndSettle();
      expect(
        {for (final r in rsvps.rsvps) r.participantId: r.status},
        {'p2': RsvpStatus.going, 'lee': RsvpStatus.notGoing},
      );
      expect(
        rsvps.rsvps.firstWhere((r) => r.participantId == 'p2').participantType,
        ParticipantType.player,
      );
      expect(find.text('1 of 2 players going'), findsOneWidget);
      expect(find.text('0 of 2 coaches going'), findsOneWidget);
    });

    testWidgets('a coach who plays answers once, on their own row, and '
        'counts as a player', (tester) async {
      final rsvps = await _open(
        tester,
        me: 'lee',
        links: [_link('lee', 'p2', self: true)],
      );
      await _openEvent(tester);
      expect(find.text('Are you going?'), findsOneWidget);
      expect(find.text('Are you coaching?'), findsNothing);
      expect(find.byType(RsvpButtons), findsOneWidget);
      // Pat is the only coach who's asked.
      expect(find.text('0 of 1 coach going'), findsOneWidget);
      expect(find.text('Lee Tran'), findsNothing);
      await tester.tap(_in(_row('p2'), 'Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantType, ParticipantType.player);
      expect(find.text('1 of 2 players going'), findsOneWidget);
      expect(find.text('0 of 1 coach going'), findsOneWidget);
    });

    testWidgets('an admin answers for a coach, from RSVP for a coach beside '
        "the list or the coach's row, and the row says who answered", (
      tester,
    ) async {
      final rsvps = await _open(tester, me: 'dana');
      await _openEvent(tester);
      // An admin who isn't a coach has no answer of their own.
      expect(find.text('Are you coaching?'), findsNothing);
      expect(find.byType(RsvpButtons), findsNothing);
      expect(find.text('RSVP for a player'), findsOneWidget);
      final forCoach = find.text('RSVP for a coach');
      expect(forCoach, findsOneWidget);
      // Under the players, after the COACHES label.
      expect(
        tester.getTopLeft(forCoach).dy,
        greaterThan(tester.getTopLeft(find.text('NO REPLY · 2')).dy),
      );
      await tester.ensureVisible(forCoach);
      await tester.tap(forCoach);
      await tester.pumpAndSettle();
      // The sheet lists the coaches and nobody else.
      final sheet = find.byType(ListView).last;
      expect(_in(sheet, 'RSVP for a coach'), findsOneWidget);
      expect(_in(sheet, 'Pat Owner'), findsOneWidget);
      expect(_in(sheet, 'Lee Tran'), findsOneWidget);
      expect(_in(sheet, 'Dana Kim'), findsNothing);
      expect(_in(sheet, 'Emma R. #7'), findsNothing);
      await tester.tap(_in(sheet, 'Lee Tran'));
      await tester.pumpAndSettle();
      expect(find.text('RSVP for Lee Tran'), findsOneWidget);
      await tester.tap(find.text("Can't go").last);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'lee');
      expect(rsvps.rsvps.single.participantType, ParticipantType.member);
      expect(rsvps.rsvps.single.status, RsvpStatus.notGoing);
      expect(rsvps.rsvps.single.respondedBy, 'dana');
      expect(find.text('Answered by Dana K.'), findsOneWidget);
      // A tap on a coach's row sets theirs too.
      await tester.ensureVisible(find.text('Pat Owner'));
      await tester.tap(find.text('Pat Owner'));
      await tester.pumpAndSettle();
      expect(find.text('RSVP for Pat Owner'), findsOneWidget);
      await tester.tap(find.text('Going').last);
      await tester.pumpAndSettle();
      expect(
        rsvps.rsvps.firstWhere((r) => r.participantId == 'pat').status,
        RsvpStatus.going,
      );
      expect(find.text('1 of 2 coaches going'), findsOneWidget);
      // RSVP for a player still lists the players alone.
      await tester.ensureVisible(find.text('RSVP for a player'));
      await tester.tap(find.text('RSVP for a player'));
      await tester.pumpAndSettle();
      final players = find.byType(ListView).last;
      expect(_in(players, 'Emma R. #7'), findsOneWidget);
      expect(_in(players, 'Lee Tran'), findsNothing);
      expect(_in(players, 'Pat Owner'), findsNothing);
    });

    testWidgets('off, nobody is asked as a coach and no coach is counted or '
        'listed, with their answers kept for when it is back on', (
      tester,
    ) async {
      final groups = FakeGroupRepository({'a': _team(on: false)});
      final rsvps = await _open(
        tester,
        me: 'pat',
        groupRepo: groups,
        answers: [_answer('lee'), _answer('p1', player: true)],
      );
      await _openEvent(tester);
      expect(find.text('Are you coaching?'), findsNothing);
      expect(find.byType(RsvpButtons), findsNothing);
      expect(find.text('COACHES'), findsNothing);
      expect(find.textContaining('coaches going'), findsNothing);
      expect(find.text('RSVP for a coach'), findsNothing);
      expect(find.text('Lee Tran'), findsNothing);
      expect(find.text('1 of 2 players going'), findsOneWidget);
      // The answer is still there, hidden.
      expect(rsvps.rsvps, hasLength(2));

      // Turned on: Lee's answer is back, as it was.
      groups.setGroup(_team());
      await tester.pumpAndSettle();
      expect(find.text('Are you coaching?'), findsOneWidget);
      expect(find.text('1 of 2 coaches going'), findsOneWidget);
      expect(find.text('COACHES'), findsOneWidget);
      expect(find.text('Lee Tran'), findsOneWidget);
      // One coach's, and the players' count's label.
      expect(find.text('No reply'), findsNWidgets(2));
    });

    testWidgets("only today's coaches' answers given since the team turned "
        "it on show: an adult's old answer and a parent's stay hidden", (
      tester,
    ) async {
      await _open(
        tester,
        me: 'dana',
        answers: [
          // From before RSVPs were players only.
          _answer('lee', at: _since.subtract(const Duration(days: 30))),
          // An admin who isn't a coach, and a parent: nobody asks them.
          _answer('dana'),
          _answer('sam'),
          _answer('pat', status: RsvpStatus.maybe),
        ],
      );
      await _openEvent(tester);
      expect(find.text('0 of 2 coaches going'), findsOneWidget);
      expect(find.text('0 of 2 players going'), findsOneWidget);
      // Lee reads as not having answered (the other is the players' count's
      // label); Pat's Maybe shows.
      expect(find.text('No reply'), findsNWidgets(2));
      expect(find.text('Dana Kim'), findsNothing);
      expect(find.text('Sam Rivera'), findsNothing);
      // The tiles are the players': nobody has answered.
      expect(find.text('NO REPLY · 2'), findsOneWidget);
    });

    testWidgets("a coach who's un-marked loses their row and their answer "
        'is hidden, not deleted', (tester) async {
      final rsvps = await _open(
        tester,
        me: 'lee',
        people: [
          for (final m in _people())
            if (m.uid.value == 'lee') m.copyWith(coach: false) else m,
        ],
        answers: [_answer('lee')],
      );
      await _openEvent(tester);
      expect(find.text('Are you coaching?'), findsNothing);
      expect(find.byType(RsvpButtons), findsNothing);
      expect(find.text('0 of 1 coach going'), findsOneWidget);
      expect(find.text('Lee Tran'), findsNothing);
      expect(rsvps.rsvps.single.participantId, 'lee');
    });

    testWidgets('an adult who is neither a coach nor here for a player '
        'reads that players and coaches have RSVPs', (tester) async {
      await _open(
        tester,
        me: 'dana',
        people: [
          for (final m in _people())
            if (m.uid.value == 'dana')
              m.copyWith(role: MemberRole.member, hereFor: HereFor.nobody)
            else
              m,
        ],
      );
      await _openEvent(tester);
      expect(
        find.text('On this team, only players and coaches have RSVPs.'),
        findsOneWidget,
      );
      expect(find.text('On a team, only players have RSVPs.'), findsNothing);
      expect(find.byType(RsvpButtons), findsNothing);
    });

    testWidgets("a coach's note is theirs to add, and shows under their "
        'name in the list (#198)', (tester) async {
      final rsvps = await _open(tester, me: 'lee', answers: [_answer('lee')]);
      await _openEvent(tester);
      await tester.tap(find.text('Add a note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Leaving at 7');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.notes.single.participantId, 'lee');
      expect(rsvps.notes.single.participantType, ParticipantType.member);
      expect(rsvps.notes.single.updatedBy, 'lee');
      // Under the buttons, and under their name in the coaches' list.
      expect(find.text('Leaving at 7'), findsNWidgets(2));
    });

    testWidgets('a note on a hidden answer is hidden with it', (tester) async {
      await _open(
        tester,
        me: 'pat',
        answers: [_answer('sam'), _answer('lee')],
        notes: [
          for (final (id, text) in [
            ('sam', 'Old note'),
            ('lee', 'Running late'),
          ])
            RsvpNote(
              eventId: const EventId('e1'),
              groupId: _a,
              participantType: ParticipantType.member,
              participantId: id,
              note: text,
              updatedAt: _since.add(const Duration(days: 1)),
            ),
        ],
      );
      final semantics = tester.ensureSemantics();
      // On the schedule's card: one note, the coach's.
      expect(find.bySemanticsLabel(RegExp(r'\b1 note\b')), findsOneWidget);
      await _openEvent(tester);
      expect(find.text('Running late'), findsOneWidget);
      expect(find.text('Old note'), findsNothing);
      semantics.dispose();
    });

    testWidgets('a canceled event takes no coach answers, and still lists '
        'what the coaches said', (tester) async {
      await _open(
        tester,
        me: 'lee',
        events: [_event('e1', canceledAt: DateTime.now())],
        answers: [_answer('lee')],
      );
      await _openEvent(tester);
      expect(find.text('Are you coaching?'), findsNothing);
      expect(find.byType(RsvpButtons), findsNothing);
      expect(find.text('COACHES'), findsOneWidget);
      expect(find.text('1 of 2 coaches going'), findsOneWidget);
    });

    testWidgets('a team with no players yet still asks its coaches, with '
        'their count under COACHES', (tester) async {
      final rsvps = await _open(tester, me: 'lee', players: const []);
      await _openEvent(tester);
      expect(find.text('Are you coaching?'), findsOneWidget);
      expect(find.text('COACHES'), findsOneWidget);
      expect(find.text('0 of 2 coaches going'), findsOneWidget);
      expect(find.textContaining('players going'), findsNothing);
      await tester.tap(_in(_row('lee'), 'Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'lee');
      expect(find.text('1 of 2 coaches going'), findsOneWidget);
    });

    testWidgets('a basic group is as it was: everyone answers for '
        'themselves and nobody is a coach', (tester) async {
      await _open(
        tester,
        me: 'lee',
        team: _team().copyWith(kind: GroupKind.group),
        players: const [],
      );
      await _openEvent(tester);
      expect(find.text('Are you going?'), findsOneWidget);
      expect(find.text('Are you coaching?'), findsNothing);
      expect(find.text('COACHES'), findsNothing);
      expect(find.textContaining('coaches going'), findsNothing);
      expect(
        tester.widget<RsvpButtons>(_row('lee')).participant.isCoach,
        false,
      );
    });

    group('Post a reminder in chat (SCHED-8)', () {
      Future<void> ask(WidgetTester tester) async {
        await _openEvent(tester);
        await tester.tap(find.byTooltip('More actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Post a reminder in chat').last);
        await tester.pumpAndSettle();
      }

      testWidgets("counts the coaches who haven't answered with the players", (
        tester,
      ) async {
        final rsvps = await _open(
          tester,
          me: 'dana',
          answers: [_answer('p1', player: true), _answer('lee')],
        );
        await ask(tester);
        expect(find.text("Only people who haven't RSVP'd"), findsOneWidget);
        expect(
          find.text("1 player and 1 coach haven't answered"),
          findsOneWidget,
        );
        await tester.tap(find.text('Post reminder'));
        await tester.pumpAndSettle();
        expect(rsvps.events.calls, contains('repost e1 unanswered'));
      });

      testWidgets('says so when only coaches are left', (tester) async {
        await _open(
          tester,
          me: 'dana',
          answers: [_answer('p1', player: true), _answer('p2', player: true)],
        );
        await ask(tester);
        expect(find.text("2 coaches haven't answered"), findsOneWidget);
      });

      testWidgets('and counts the players alone with it off', (tester) async {
        await _open(tester, me: 'dana', team: _team(on: false));
        await ask(tester);
        expect(find.text("2 players haven't answered"), findsOneWidget);
      });

      testWidgets('everyone has answered once the coaches have too', (
        tester,
      ) async {
        await _open(
          tester,
          me: 'dana',
          answers: [
            _answer('p1', player: true),
            _answer('p2', player: true),
            _answer('lee'),
            _answer('pat', status: RsvpStatus.notGoing),
          ],
        );
        await ask(tester);
        expect(find.text('Everyone has answered'), findsOneWidget);
      });
    });
  });

  group("the schedule's cards, a chat's event card and Next up", () {
    Message card() => Message(
      id: 'm-e1',
      groupId: _a,
      authorId: 'pat',
      authorName: 'Pat Owner',
      type: MessageType.event,
      text: 'Practice',
      eventId: 'e1',
      createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
    );

    testWidgets("a coach who hasn't answered has their own row on the "
        "schedule's card, named You beside their player, and it's gone once "
        'they answer', (tester) async {
      final rsvps = await _open(
        tester,
        me: 'lee',
        links: [_link('lee', 'p2')],
        answers: [_answer('pat')],
      );
      expect(find.byType(RsvpButtons), findsNWidgets(2));
      expect(_in(_row('p2'), 'Luke?'), findsOneWidget);
      expect(_in(_row('lee'), 'You?'), findsOneWidget);
      // The player's row first.
      expect(
        tester.getTopLeft(_row('lee')).dy,
        greaterThan(tester.getTopLeft(_row('p2')).dy),
      );
      // No coach count on a card, for anyone.
      expect(find.textContaining('coach', findRichText: true), findsNothing);
      await tester.tap(_in(_row('lee'), 'Maybe'));
      await tester.pumpAndSettle();
      final mine = rsvps.rsvps.firstWhere((r) => r.participantId == 'lee');
      expect(mine.participantType, ParticipantType.member);
      expect(mine.status, RsvpStatus.maybe);
      // Answered, the coach's row is gone (the owner, 2026-12-20: "i
      // wanted that line missing if the coach already answered"); the
      // player's stays.
      expect(_row('lee'), findsNothing);
      expect(_row('p2'), findsOneWidget);
      // A player's row stays once it's answered, with the answer picked.
      await tester.tap(_in(_row('p2'), 'Going'));
      await tester.pumpAndSettle();
      expect(_row('p2'), findsOneWidget);
      // The event's page still has the coach's answer, to change.
      await _openEvent(tester);
      expect(find.text('Are you coaching?'), findsOneWidget);
      expect(
        tester.widget<RsvpButtons>(_row('lee')).answer?.status,
        RsvpStatus.maybe,
      );
    });

    testWidgets("a coach who's already answered has no row on the card: "
        "with no player, no buttons at all, and the card's stamp has the "
        'answer', (tester) async {
      await _open(tester, me: 'pat', answers: [_answer('pat')]);
      expect(find.byType(RsvpButtons), findsNothing);
      expect(find.byType(AnswerStamp), findsOneWidget);
      // Not told to pick a player in the row's place.
      expect(find.textContaining('Pick your player'), findsNothing);
      // Still asked on the event's page, with the answer picked.
      await _openEvent(tester);
      expect(find.text('Are you coaching?'), findsOneWidget);
      expect(
        tester.widget<RsvpButtons>(_row('pat')).answer?.status,
        RsvpStatus.going,
      );
    });

    testWidgets("an answer that doesn't count leaves the row: one from "
        'before the team asked its coaches', (tester) async {
      await _open(
        tester,
        me: 'pat',
        answers: [
          _answer('pat', at: _since.subtract(const Duration(days: 30))),
        ],
      );
      expect(_in(_row('pat'), 'You?'), findsOneWidget);
      expect(tester.widget<RsvpButtons>(_row('pat')).answer, isNull);
    });

    testWidgets("with it off the card has the player's row alone, and a "
        'coach with no player has none', (tester) async {
      await _open(
        tester,
        me: 'lee',
        team: _team(on: false),
        links: [_link('lee', 'p2')],
      );
      expect(find.byType(RsvpButtons), findsOneWidget);
      expect(_row('lee'), findsNothing);
    });

    testWidgets("a chat's event card asks a coach \"Are you coaching?\"", (
      tester,
    ) async {
      final rsvps = await _open(
        tester,
        me: 'pat',
        tab: false,
        messages: FakeMessageRepository([card()]),
      );
      final onCard = find.byType(EventCard);
      expect(_in(onCard, 'Are you coaching?'), findsOneWidget);
      final mine = find.descendant(of: onCard, matching: _row('pat'));
      expect(mine, findsOneWidget);
      await tester.tap(_in(mine, 'Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'pat');
      expect(rsvps.rsvps.single.participantType, ParticipantType.member);
      // Answered, the question and the row are gone from the card.
      expect(_in(onCard, 'Are you coaching?'), findsNothing);
      expect(
        find.descendant(of: onCard, matching: find.byType(RsvpButtons)),
        findsNothing,
      );
      // No count of coaches on the card.
      expect(
        find.descendant(
          of: onCard,
          matching: find.textContaining('coaches', findRichText: true),
        ),
        findsNothing,
      );
    });

    testWidgets("a card posted after a coach answered doesn't ask them "
        'again', (tester) async {
      await _open(
        tester,
        me: 'pat',
        tab: false,
        answers: [_answer('pat')],
        messages: FakeMessageRepository([card()]),
      );
      final onCard = find.byType(EventCard);
      expect(onCard, findsOneWidget);
      expect(_in(onCard, 'Are you coaching?'), findsNothing);
      expect(
        find.descendant(of: onCard, matching: find.byType(RsvpButtons)),
        findsNothing,
      );
    });

    testWidgets('and a parent who coaches about them both, with a row each', (
      tester,
    ) async {
      await _open(
        tester,
        me: 'lee',
        tab: false,
        links: [_link('lee', 'p2')],
        messages: FakeMessageRepository([card()]),
      );
      final onCard = find.byType(EventCard);
      expect(_in(onCard, 'Are you and Luke going?'), findsOneWidget);
      expect(
        _in(find.descendant(of: onCard, matching: _row('p2')), 'Luke?'),
        findsOneWidget,
      );
      expect(
        _in(find.descendant(of: onCard, matching: _row('lee')), 'You?'),
        findsOneWidget,
      );
      // Once the coach has answered, the card asks about the player alone.
      await tester.tap(
        _in(find.descendant(of: onCard, matching: _row('lee')), 'Going'),
      );
      await tester.pumpAndSettle();
      expect(_in(onCard, 'Are you and Luke going?'), findsNothing);
      expect(_in(onCard, 'Is Luke going?'), findsOneWidget);
      expect(find.descendant(of: onCard, matching: _row('lee')), findsNothing);
      expect(find.descendant(of: onCard, matching: _row('p2')), findsOneWidget);
    });

    testWidgets("Next up at the top of the chat takes a coach's answer", (
      tester,
    ) async {
      final rsvps = await _open(tester, me: 'pat', tab: false);
      final strip = find.byType(NextUpStrip);
      expect(strip, findsOneWidget);
      await tester.tap(_in(strip, 'Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'pat');
      expect(rsvps.rsvps.single.participantType, ParticipantType.member);
      // Its buttons give way to the answer as a small tag, as a player's
      // do.
      expect(_in(strip, "Can't go"), findsNothing);
      expect(_in(strip, 'Going'), findsOneWidget);
    });
  });

  group('on a phone', () {
    setUpAll(loadAppFonts);

    // His phone (402 wide at about 1.35 times the text), and a small one
    // at large text: nothing runs off the page or over its neighbor.
    for (final (name, size, scale) in [
      ('402 wide at 1.35', const Size(402, 2600), 1.35),
      ('320 wide at 1.3', const Size(320, 3200), 1.3),
      ('320 wide at twice the text', const Size(320, 4400), 2.0),
    ]) {
      testWidgets("the event's page fits for a parent who coaches and is an "
          'admin, $name', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _open(
          tester,
          me: 'pat',
          links: [_link('pat', 'p2')],
          answers: [
            _answer('p1', player: true),
            _answer('lee', status: RsvpStatus.notGoing, by: 'dana'),
          ],
          notes: [
            RsvpNote(
              eventId: const EventId('e1'),
              groupId: _a,
              participantType: ParticipantType.member,
              participantId: 'lee',
              note: 'Out of town until Sunday night, back for the next one',
              updatedAt: _since.add(const Duration(days: 1)),
            ),
          ],
          size: size,
        );
        // The card's two rows, each within the card.
        for (final id in ['p2', 'pat']) {
          final box = tester.getRect(_row(id));
          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(size.width));
        }
        await _openEvent(tester);
        expect(find.text('Is Luke going?'), findsOneWidget);
        expect(find.text('Are you coaching?'), findsOneWidget);
        expect(find.text('RSVP for a coach'), findsOneWidget);
        expect(find.text('Answered by Dana K.'), findsOneWidget);
        for (final text in [
          'Are you coaching?',
          'RSVP for a coach',
          'COACHES',
          '0 of 2 coaches going',
          'No reply',
        ]) {
          // The last: "No reply" is the players' count's label too.
          final box = tester.getRect(find.text(text).last);
          expect(box.left, greaterThanOrEqualTo(0), reason: text);
          expect(box.right, lessThanOrEqualTo(size.width), reason: text);
        }
        // Beside the COACHES label where both fit, as on his phone, and
        // under it where they don't.
        final label = tester.getRect(find.text('COACHES'));
        final forCoach = tester.getRect(find.text('RSVP for a coach'));
        if (size.width > 400) {
          expect(forCoach.center.dy, closeTo(label.center.dy, 12));
          expect(forCoach.left, greaterThan(label.right));
        } else {
          expect(forCoach.top, greaterThanOrEqualTo(label.top - 12));
        }
        // A 48 px target for RSVP for a coach (SPEC §7.5).
        final button = tester.getSize(
          find.ancestor(
            of: find.text('RSVP for a coach'),
            matching: find.byType(TextButton),
          ),
        );
        expect(button.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a screen reader hears the coaches as a heading, and each '
        "coach's answer", (tester) async {
      final handle = tester.ensureSemantics();
      await _open(
        tester,
        me: 'dana',
        answers: [_answer('lee', status: RsvpStatus.notGoing)],
      );
      await _openEvent(tester);
      expect(
        tester.getSemantics(find.text('COACHES')),
        isSemantics(isHeader: true),
      );
      expect(find.text('RSVP for a coach'), findsOneWidget);
      handle.dispose();
    });
  });
}
