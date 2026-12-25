// Next up (#43, #223, SPEC CHAT-21, §5.3): the team's next event in two
// weeks at the top of its chat, asking about one person at a time with Going
// and Can't go while it waits on me, saying to a coach how many haven't
// answered, and with the chat's search at its end (CHAT-20); and the same
// line on its card on Teams, with a coral dot and "Needs your answer". Both
// come from nextUpProvider, so they agree with the Schedule.
import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/presentation/chat_search_screen.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/presentation/next_up.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _a = GroupId('a');

/// Events that arrive when [ready] says, as on a slow connection.
class _SlowEvents extends FakeEventRepository {
  new(super.events);

  final ready = Completer<void>();

  @override
  Stream<EventPage> watchUpcoming(
    GroupId groupId,
    DateTime from, {
    int limit = 50,
  }) async* {
    await ready.future;
    yield* super.watchUpcoming(groupId, from, limit: limit);
  }
}

void main() {
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );
  const zone = 'America/Chicago';

  /// An event [days] from now at 4:00 PM, an hour long, at Field 3.
  Event event(
    String id,
    int days, {
    String title = 'Practice',
    EventType type = EventType.practice,
    DateTime? canceledAt,
    DateTime? rsvpDeadline,
    String place = 'Field 3',
    RsvpCounts counts = const RsvpCounts(),
    bool rsvpEnabled = true,
  }) {
    final day = DateTime.now().add(Duration(days: days));
    final start = DateTime(day.year, day.month, day.day, 16);
    return Event(
      id: EventId(id),
      groupId: _a,
      type: type,
      title: title,
      startAt: start,
      endAt: start.add(const Duration(hours: 1)),
      timeZone: zone,
      createdBy: 'boss',
      location: EventLocation(name: place),
      canceledAt: canceledAt,
      rsvpDeadline: rsvpDeadline,
      rsvpCounts: counts,
      rsvpEnabled: rsvpEnabled,
    );
  }

  Player player(String id, String name) =>
      Player(id: PlayerId(id), groupId: _a, displayName: name);
  GuardianLink link(String id) => GuardianLink(
    playerId: PlayerId(id),
    groupId: _a,
    uid: const UserId('coach'),
  );

  /// The coach, a member linked to [players] (Noah alone by default).
  FakePlayerRepository linked([List<Player>? players]) {
    final list = players ?? [player('p1', 'Noah Diaz')];
    return FakePlayerRepository(list)
      ..links.addAll([for (final p in list) link(p.id.value)]);
  }

  Future<FakeRsvpRepository> open(
    WidgetTester tester,
    String path, {
    List<Event> events = const [],
    FakePlayerRepository? players,
    Group? group,
    List<Rsvp> answers = const [],
    Size size = const Size(400, 1000),
    Membership? me,
    FakeEventRepository? eventRepo,
    FakeMessageRepository? messages,
  }) async {
    eventRepo ??= FakeEventRepository(events);
    final rsvps = FakeRsvpRepository(eventRepo)..rsvps.addAll(answers);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      prefs: FakeLocalPrefs()..pushPrePromptShown = true,
      groups: {'a': group ?? testGroup('a', 'Thunder')},
      memberships: [me ?? testMembership('a', 'coach')],
      eventRepo: eventRepo,
      messageRepo: messages,
      rsvpRepo: rsvps,
      playerRepo: players ?? linked(),
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
    return rsvps;
  }

  /// Noah's and Leo's parent, whose next answer goes to Leo's row first: a
  /// team's players are in order of name.
  FakePlayerRepository two() =>
      linked([player('p1', 'Noah Diaz'), player('p2', 'Leo Diaz')]);

  Rsvp answer(String id, RsvpStatus status) => Rsvp(
    groupId: _a,
    eventId: const EventId('e1'),
    participantType: ParticipantType.player,
    participantId: id,
    participantName: id,
    status: status,
    eventStartAt: event('e1', 1).startAt,
  );

  Finder pill(String label) =>
      find.descendant(of: find.byType(NextUpStrip), matching: find.text(label));

  group('the strip at the top of the chat', () {
    testWidgets('names the next event, and answers it in one tap', (
      tester,
    ) async {
      final rsvps = await open(tester, '/g/a/chat', events: [event('e1', 1)]);
      final strip = find.byType(NextUpStrip);
      expect(strip, findsOneWidget);
      expect(
        find.descendant(of: strip, matching: find.textContaining('Practice')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: strip, matching: find.textContaining('Field 3')),
        findsOneWidget,
      );
      expect(pill('Going'), findsOneWidget);
      expect(pill("Can't go"), findsOneWidget);
      // By name, as on the schedule's cards, with one player too.
      expect(pill('Noah?'), findsOneWidget);
      // Maybe is on the event's page.
      expect(pill('Maybe'), findsNothing);

      await tester.tap(pill('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      expect(rsvps.rsvps.single.participantId, 'p1');
      // The answer, as a tag, in place of the buttons.
      expect(pill("Can't go"), findsNothing);
      expect(pill('Going'), findsOneWidget);
      expect(find.byType(RsvpChoice), findsNothing);
    });

    testWidgets('screen readers hear what, when, where, and the state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester, '/g/a/chat', events: [event('e1', 1)]);
      expect(
        find.bySemanticsLabel(
          // The time in the viewer's zone, whatever the machine's.
          RegExp(
            r'^Next up: Practice, \w+ \d+:\d\d.[AP]M, Field 3\. Needs your answer\.$',
          ),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('a tap on the line opens the event', (tester) async {
      await open(tester, '/g/a/chat', events: [event('e1', 1)]);
      await tester.tap(
        find.descendant(
          of: find.byType(NextUpStrip),
          matching: find.textContaining('Field 3'),
        ),
      );
      await tester.pumpAndSettle();
      // The event's page, asking about Noah.
      expect(find.text('Is Noah going?'), findsOneWidget);
    });

    testWidgets('asks about one player, then the next (#223)', (tester) async {
      final rsvps = await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 2)],
        players: two(),
      );
      expect(pill('Leo?'), findsOneWidget);
      expect(pill('Noah?'), findsNothing);
      expect(find.byType(RsvpChoice), findsOneWidget);

      await tester.tap(pill('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p2');
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      // Noah's turn.
      expect(pill('Leo?'), findsNothing);
      expect(pill('Noah?'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(pill("Can't go"));
      await tester.pumpAndSettle();
      expect(
        {for (final r in rsvps.rsvps) r.participantId: r.status},
        {'p2': RsvpStatus.going, 'p1': RsvpStatus.notGoing},
      );
      // Nobody left to ask.
      expect(find.byType(RsvpChoice), findsNothing);
      expect(pill('Noah?'), findsNothing);
    });

    testWidgets("a double tap doesn't answer for the next one too (#223)", (
      tester,
    ) async {
      final rsvps = await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1)],
        players: two(),
      );
      await tester.tap(pill('Going'));
      await tester.pump(const Duration(milliseconds: 100));
      // Noah is asked about already, under the same finger.
      expect(pill('Noah?'), findsOneWidget);
      await tester.tap(pill('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p2');
      expect(pill('Noah?'), findsOneWidget);
      // A moment later it's a real answer.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(pill('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps, hasLength(2));
    });

    testWidgets('asks only about the one who has no answer (#223)', (
      tester,
    ) async {
      await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1)],
        players: two(),
        answers: [answer('p2', RsvpStatus.notGoing)],
      );
      expect(pill('Noah?'), findsOneWidget);
      expect(pill('Leo?'), findsNothing);
    });

    testWidgets('a refused answer keeps asking about the same one', (
      tester,
    ) async {
      final rsvps = await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1)],
        players: two(),
      );
      rsvps.refuse = true;
      await tester.tap(pill('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps, isEmpty);
      expect(pill('Leo?'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('a read-only member is asked nothing, and sees the answer '
        'there is (TEAM-18)', (tester) async {
      final handle = tester.ensureSemantics();
      final readOnly = testMembership('a', 'coach').copyWith(readOnly: true);
      await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1)],
        players: two(),
        me: readOnly,
      );
      expect(
        find.textContaining('Practice', findRichText: true),
        findsOneWidget,
      );
      expect(find.byType(RsvpChoice), findsNothing);
      expect(pill('Leo?'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'^Next up: .*Field 3\.$')),
        findsOneWidget,
      );
      expect(find.byTooltip('Search the chat'), findsOneWidget);

      await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1)],
        me: readOnly,
        answers: [answer('p1', RsvpStatus.going)],
      );
      expect(find.byType(RsvpChoice), findsNothing);
      expect(pill('Going'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('canceled and past the deadline offer no buttons', (
      tester,
    ) async {
      await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1, canceledAt: DateTime(2026))],
      );
      expect(pill('Canceled'), findsOneWidget);
      expect(find.byType(RsvpChoice), findsNothing);

      await open(
        tester,
        '/g/a/chat',
        events: [
          event(
            'e1',
            1,
            rsvpDeadline: DateTime.now().subtract(const Duration(hours: 1)),
          ),
        ],
      );
      expect(find.byType(NextUpStrip), findsOneWidget);
      expect(find.byType(RsvpChoice), findsNothing);
    });

    testWidgets('a member not linked to a player sees the event, no buttons', (
      tester,
    ) async {
      await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1)],
        players: FakePlayerRepository([player('p1', 'Noah Diaz')]),
      );
      expect(find.byType(NextUpStrip), findsOneWidget);
      expect(find.byType(RsvpChoice), findsNothing);
      expect(find.textContaining('Needs your answer'), findsNothing);
    });

    testWidgets('nothing in the next two weeks, or the next is over: no '
        'strip', (tester) async {
      // The label is in capitals in the strip's one line (#104).
      final label = find.textContaining('NEXT UP', findRichText: true);
      await open(tester, '/g/a/chat', events: [event('e1', 1)]);
      expect(label, findsOneWidget);

      await open(tester, '/g/a/chat', events: [event('e1', 20)]);
      expect(label, findsNothing);
      expect(find.textContaining('Practice'), findsNothing);

      await open(tester, '/g/a/chat', events: [event('e1', -1)]);
      expect(label, findsNothing);
    });

    testWidgets('an archived team has none', (tester) async {
      await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1)],
        group: testGroup('a', 'Thunder').copyWith(archivedAt: DateTime(2026)),
      );
      expect(find.byType(NextUpStrip), findsOneWidget);
      expect(find.textContaining('Practice'), findsNothing);
    });

    testWidgets('goes while the keyboard is up', (tester) async {
      await open(tester, '/g/a/chat', events: [event('e1', 1)]);
      expect(pill('Going'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(pill('Going'), findsNothing);
    });

    group("a coach's no-reply count (#223)", () {
      final coaching = testMembership('a', 'coach').copyWith(coach: true);
      // Twelve players, the coach's own not among them.
      FakePlayerRepository twelve() => FakePlayerRepository([
        for (var i = 1; i <= 12; i++) player('p$i', 'Player $i'),
      ]);
      const nine = RsvpCounts(going: 6, maybe: 1, notGoing: 2);
      Finder count(String text) => find.descendant(
        of: find.byType(NextUpStrip),
        matching: find.textContaining(text, findRichText: true),
      );

      testWidgets('ends the line, as words: a tap on it opens the event', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await open(
          tester,
          '/g/a/chat',
          events: [event('e1', 1, counts: nine)],
          players: twelve(),
          me: coaching,
          // Wide enough for the test font to keep it on the line.
          size: const Size(600, 1000),
        );
        expect(count('· Field 3 · 3 no reply'), findsOneWidget);
        expect(find.byType(RsvpChoice), findsNothing);
        expect(
          find.bySemanticsLabel(
            RegExp(r"^Next up: Practice, .*Field 3\. 3 haven't answered\.$"),
          ),
          findsOneWidget,
        );
        // Nothing of its own to press: the line and the search.
        expect(
          find.descendant(
            of: find.byType(NextUpStrip),
            matching: find.byType(InkWell),
          ),
          findsNWidgets(2),
        );
        await tester.tap(count('3 no reply'));
        await tester.pumpAndSettle();
        expect(find.text('Field 3'), findsWidgets);
        expect(find.byType(NextUpStrip).hitTestable(), findsNothing);
        handle.dispose();
      });

      testWidgets('is for coaches and admins, not everyone', (tester) async {
        final events = [event('e1', 1, counts: nine)];
        for (final (me, sees) in [
          (testMembership('a', 'coach'), false),
          (testMembership('a', 'coach', role: MemberRole.admin), true),
          (coaching.copyWith(readOnly: true), true),
        ]) {
          await open(
            tester,
            '/g/a/chat',
            events: events,
            players: twelve(),
            me: me,
          );
          expect(
            count('no reply'),
            sees ? findsOneWidget : findsNothing,
            reason: '${me.role} ${me.isCoach} ${me.isReadOnly}',
          );
          expect(count('Practice'), findsOneWidget);
        }
        // Nor in a basic group, whose people aren't coached.
        await open(
          tester,
          '/g/a/chat',
          events: events,
          me: testMembership('a', 'coach', role: MemberRole.owner),
          group: testGroup('a', 'Thunder').copyWith(kind: GroupKind.group),
        );
        expect(count('Practice'), findsOneWidget);
        expect(count('no reply'), findsNothing);
      });

      testWidgets("isn't there with everyone in, or with nobody to answer", (
        tester,
      ) async {
        for (final e in [
          event('e1', 1, counts: const RsvpCounts(going: 12)),
          event('e1', 1, canceledAt: DateTime(2026)),
          event('e1', 1, rsvpEnabled: false),
        ]) {
          await open(
            tester,
            '/g/a/chat',
            events: [e],
            players: twelve(),
            me: coaching,
          );
          expect(count('Practice'), findsOneWidget);
          expect(count('no reply'), findsNothing);
        }
      });

      testWidgets('a coach who is a parent has both', (tester) async {
        final rsvps = await open(
          tester,
          '/g/a/chat',
          events: [event('e1', 1, counts: nine)],
          players: twelve()..links.add(link('p4')),
          me: coaching,
        );
        expect(count('3 no reply'), findsOneWidget);
        await tester.tap(pill('Going'));
        await tester.pumpAndSettle();
        expect(rsvps.rsvps.single.participantId, 'p4');
      });

      testWidgets("a long place doesn't cut it off", (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.35;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(
          tester,
          '/g/a/chat',
          events: [
            event(
              'e1',
              1,
              counts: nine,
              place: 'North Baton Rouge Community Sports Complex, Building 4',
            ),
          ],
          players: twelve(),
          me: coaching,
          size: const Size(402, 874),
        );
        expect(tester.takeException(), isNull);
        // On a line of its own, whole.
        expect(pill('3 no reply'), findsOneWidget);
      });
    });

    group("the chat's search (CHAT-20, #223)", () {
      final search = find.byTooltip('Search the chat');
      final onStrip = find.descendant(
        of: find.byType(NextUpStrip),
        matching: find.byType(ChatSearchButton),
      );
      final pinned = testGroup(
        'a',
        'Thunder',
      ).copyWith(pinnedMessageIds: ['m1']);
      FakeMessageRepository messages() => FakeMessageRepository([
        Message(
          id: 'm1',
          groupId: _a,
          type: MessageType.text,
          authorId: 'sam',
          authorName: 'Sam Rivera',
          text: 'Bring water',
          createdAt: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      ]);

      testWidgets("is an icon at the end of Next up's first row", (
        tester,
      ) async {
        await open(tester, '/g/a/chat', events: [event('e1', 1)]);
        expect(onStrip, findsOneWidget);
        expect(search, findsOneWidget);
        expect(find.text('Search Thunder'), findsNothing);
        // Over the buttons, clear of the line.
        final button = tester.getRect(search);
        expect(button.size, const Size(48, 48));
        expect(
          button.bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(RsvpChoice)).top + 1),
        );
        await tester.tap(search);
        await tester.pumpAndSettle();
        expect(find.byType(ChatSearchScreen), findsOneWidget);
      });

      testWidgets('stays on the pinned row where there is one', (tester) async {
        await open(
          tester,
          '/g/a/chat',
          events: [event('e1', 1)],
          group: pinned,
          messages: messages(),
        );
        expect(find.byType(NextUpStrip), findsOneWidget);
        expect(pill('Going'), findsOneWidget);
        expect(search, findsOneWidget);
        expect(onStrip, findsNothing);
      });

      testWidgets('has its own row with no event and nothing pinned', (
        tester,
      ) async {
        await open(tester, '/g/a/chat', events: [event('e1', 20)]);
        expect(find.text('Search Thunder'), findsOneWidget);
        expect(find.byType(ChatSearchButton), findsNothing);
      });

      testWidgets("is only the icon until it's known if there's an event", (
        tester,
      ) async {
        final slow = _SlowEvents([event('e1', 1)]);
        await open(tester, '/g/a/chat', eventRepo: slow);
        expect(find.byType(ChatSearchButton), findsOneWidget);
        expect(onStrip, findsNothing);
        expect(find.text('Search Thunder'), findsNothing);
        final before = tester.getCenter(search);

        slow.ready.complete();
        await tester.pumpAndSettle();
        expect(onStrip, findsOneWidget);
        expect(search, findsOneWidget);
        // Where it was, or a little lower beside two lines.
        expect(tester.getCenter(search).dx, before.dx);
      });

      testWidgets('goes with the strip while the keyboard is up, and no row '
          'takes its place', (tester) async {
        await open(tester, '/g/a/chat', events: [event('e1', 1)]);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(search, findsNothing);
        expect(find.text('Search Thunder'), findsNothing);
      });
    });

    testWidgets('fits at 200% text on a small phone', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(
        tester,
        '/g/a/chat',
        events: [event('e1', 1, title: 'vs. Hornets', type: EventType.game)],
        size: const Size(320, 900),
      );
      expect(tester.takeException(), isNull);
      expect(pill('Going'), findsOneWidget);
      // The buttons under the line, each 48 tall to tap.
      expect(
        tester.getSize(find.byType(RsvpChoice)).height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('the line on Teams', () {
    testWidgets('says what is next, with a coral dot while it needs me', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester, '/teams', events: [event('e1', 1)]);
      expect(
        find.textContaining(RegExp(r'Next: Practice · \w+ \d+:\d\d')),
        findsOneWidget,
      );
      expect(find.textContaining('Needs your answer'), findsOneWidget);
      // The card's label carries the line.
      expect(
        find.bySemanticsLabel(
          RegExp(r'Next: Practice, \w+ \d+:\d\d.[AP]M, needs your answer'),
        ),
        findsOneWidget,
      );
      // No buttons on the card: answering is in Your schedule.
      expect(
        find.descendant(
          of: find.byType(TeamCardNextLine),
          matching: find.byType(RsvpChoice),
        ),
        findsNothing,
      );
      handle.dispose();
    });

    testWidgets('no dot once answered, and no line with nothing next', (
      tester,
    ) async {
      final e = event('e1', 1);
      await open(
        tester,
        '/teams',
        events: [e],
        answers: [
          Rsvp(
            groupId: _a,
            eventId: e.id,
            participantType: ParticipantType.player,
            participantId: 'p1',
            participantName: 'Noah Diaz',
            status: RsvpStatus.going,
            eventStartAt: e.startAt,
          ),
        ],
      );
      expect(find.textContaining('Next: Practice'), findsOneWidget);
      expect(find.textContaining('Needs your answer'), findsNothing);

      await open(tester, '/teams');
      expect(find.textContaining('Next:'), findsNothing);
    });

    testWidgets('a canceled one says so', (tester) async {
      await open(
        tester,
        '/teams',
        events: [event('e1', 3, canceledAt: DateTime(2026))],
      );
      expect(find.textContaining('· Canceled'), findsOneWidget);
      expect(find.textContaining('Needs your answer'), findsNothing);
    });
  });
}
