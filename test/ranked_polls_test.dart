// Ranked choice polls (#178; SPEC POLL-1 to POLL-4, POLL-7): every voter
// puts every option in order, and options score points for their places.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

void main() {
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );
  const options = [
    PollOption(id: '0', text: 'Hawks'),
    PollOption(id: '1', text: 'Storm'),
    PollOption(id: '2', text: 'Lightning'),
  ];
  Poll ranked({
    bool anonymous = false,
    bool perPlayer = false,
    String createdBy = 'sam',
    DateTime? closedAt,
  }) => Poll(
    id: const PollId('p1'),
    groupId: const GroupId('a'),
    createdBy: createdBy,
    question: 'Team name?',
    options: options,
    ranked: true,
    anonymous: anonymous,
    perPlayer: perPlayer,
    closedAt: closedAt,
  );

  /// The option rows' labels as screen readers hear them, top to bottom.
  List<String> rows(WidgetTester tester) => [
    for (final s in tester.widgetList<Semantics>(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label?.contains(' point') ?? false) &&
            (w.properties.label?.contains(', ') ?? false),
      ),
    ))
      s.properties.label!,
  ];

  /// Drags the option [text] in the open ranking sheet by [places] (up
  /// when negative), by its handle.
  Future<void> drag(WidgetTester tester, String text, int places) async {
    final handle = find.descendant(
      of: find.ancestor(of: find.text(text), matching: find.byType(ListTile)),
      matching: find.byIcon(Icons.drag_indicator),
    );
    final row = tester.getSize(
      find.ancestor(of: find.text(text), matching: find.byType(ListTile)),
    );
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, row.height * places / 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  group('the points', () {
    test('1st place gets as many points as there are options, and last '
        'gets 1', () {
      expect([for (var p = 1; p <= 4; p++) placePoints(p, 4)], [4, 3, 2, 1]);
    });

    test('results go by points, high to low, ties in the poll order; the '
        'most points lead; bars are shares of the most it could get', () {
      final poll = ranked().copyWith(
        voterCount: 2,
        voteCounts: {'1': 1, '2': 1},
        points: {'0': 3, '1': 5, '2': 4},
      );
      expect(
        [for (final o in poll.resultOrder) o.text],
        ['Storm', 'Lightning', 'Hawks'],
      );
      expect(poll.leaders, {'1'});
      expect(poll.maxPoints, 6);
      expect(poll.pointShareOf('1'), closeTo(5 / 6, 1e-9));
      final tie = poll.copyWith(points: {'0': 4, '1': 4, '2': 4});
      expect([for (final o in tie.resultOrder) o.id], ['0', '1', '2']);
      expect(tie.leaders, {'0', '1', '2'});
      // Before anyone votes, the poll's order and no leader.
      expect(ranked().resultOrder, options);
      expect(ranked().leaders, isEmpty);
      expect(ranked().pointShareOf('0'), 0);
    });

    test('a ranked poll never takes multiple answers', () {
      const poll = NewPoll(
        question: 'Team name?',
        options: ['Hawks', 'Storm'],
        allowMultiple: true,
        ranked: true,
      );
      expect(poll.tidy.allowMultiple, isFalse);
      expect(poll.copyWith(ranked: false).tidy.allowMultiple, isTrue);
    });

    test('the sheet starts from my ranking, or else the poll order', () {
      expect(startingRanking(ranked(), ['2', '0', '1']), ['2', '0', '1']);
      expect(startingRanking(ranked(), const []), ['0', '1', '2']);
      // A ranking from before an option it lacks starts over.
      expect(startingRanking(ranked(), ['2', '0']), ['0', '1', '2']);
    });

    test("another guardian's ranking in another order is replaced; the "
        'same order, or my own, is not', () {
      const luke = PlayerId('luke');
      const alex = PlayerId('alex');
      final current = {
        luke: const PlayerPollVote(
          playerId: luke,
          optionIds: {'0', '1', '2'},
          uid: 'pat',
          ranking: ['1', '0', '2'],
        ),
        alex: const PlayerPollVote(
          playerId: alex,
          optionIds: {'0', '1', '2'},
          uid: 'coach',
          ranking: ['2', '0', '1'],
        ),
      };
      final replaced = replacedRankings(
        current,
        [luke, alex],
        ['2', '0', '1'],
        'coach',
      );
      expect(replaced.single.playerId, luke);
      expect(replaced.single.uid, 'pat');
      expect(
        replacedRankings(current, [luke], ['1', '0', '2'], 'coach'),
        isEmpty,
      );
      expect(
        replacedRankings(current, [luke], const [], 'coach').single.after,
        isEmpty,
      );
      expect(sameRanking(['1', '0'], ['1', '0']), isTrue);
      expect(sameRanking(['1', '0'], ['0', '1']), isFalse);
    });
  });

  group('in chat', () {
    Message pollMessage() => Message(
      id: 'p1',
      groupId: const GroupId('a'),
      authorId: 'sam',
      authorName: 'Sam Rivera',
      type: MessageType.poll,
      text: 'Team name?',
      pollId: 'p1',
      createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
    );

    Future<FakePollRepository> openChat(
      WidgetTester tester, {
      Poll? existing,
      MemberRole role = MemberRole.member,
      bool superAdmin = false,
      FakeMessageRepository? messages,
    }) async {
      final polls = FakePollRepository();
      if (existing != null) polls.put(existing);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(
          user: coach.copyWith(isSuperAdmin: superAdmin),
        ),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [
          testMembership('a', 'coach', role: role, name: 'Coach Lee'),
          testMembership('a', 'sam', name: 'Sam Rivera'),
          testMembership('a', 'pat', name: 'Pat Kim'),
        ],
        messageRepo:
            messages ??
            FakeMessageRepository(existing == null ? [] : [pollMessage()]),
        pollRepo: polls,
      );
      return polls;
    }

    testWidgets('making one: the switch says how it works and takes away '
        'multiple answers; the card says Ranked choice (POLL-1)', (
      tester,
    ) async {
      final messages = FakeMessageRepository();
      final polls = await openChat(tester, messages: messages);
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create poll'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Team name?');
      await tester.enterText(find.byType(TextField).at(1), 'Hawks');
      await tester.enterText(find.byType(TextField).at(2), 'Storm');
      await tester.tap(find.text('Allow multiple answers'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Voters drag the options into order. 1st place gets the most '
          "points, and the results list each option's points.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Ranked choice'));
      await tester.pumpAndSettle();
      expect(find.text('Allow multiple answers'), findsNothing);
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();

      final created = polls.polls.values.single;
      expect(created.ranked, isTrue);
      expect(created.allowMultiple, isFalse);
      expect(find.textContaining('Ranked choice'), findsOneWidget);
      expect(find.textContaining('Choose any'), findsNothing);
      expect(find.text('Rank options'), findsOneWidget);
      expect(find.text('0 points'), findsNWidgets(2));
    });

    testWidgets('ranking: drag every option into order and submit; the '
        'results go by points with my places; change it; take it back '
        '(POLL-2)', (tester) async {
      final polls = await openChat(tester, existing: ranked());
      await polls.setVote(ranked(), const UserId('sam'), ['1', '0', '2']);
      await tester.pumpAndSettle();
      expect(rows(tester), [
        'Storm, 3 points',
        'Hawks, 2 points',
        'Lightning, 1 point',
      ]);

      await tester.tap(find.text('Rank options'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Drag to put your favorite first. 1st place gets 3 points and '
          'last gets 1.',
        ),
        findsOneWidget,
      );
      // It starts in the poll's order; Lightning goes to the top.
      await drag(tester, 'Lightning', -2);
      await tester.tap(find.text('Submit ranking'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1']?['coach'], ['2', '0', '1']);
      expect(rows(tester), [
        // Hawks 2 + 2, Storm 3 + 1, Lightning 1 + 3: a tie keeps the
        // poll's order.
        'Hawks, 4 points, you ranked it 2 of 3',
        'Storm, 4 points, you ranked it 3 of 3',
        'Lightning, 4 points, you ranked it 1 of 3',
      ]);
      expect(find.text('2 people voted'), findsOneWidget);

      // Tapping an option opens the sheet too, at my ranking.
      await tester.tap(find.text('Storm'));
      await tester.pumpAndSettle();
      expect(find.text('Save ranking'), findsOneWidget);
      await drag(tester, 'Storm', -2);
      await tester.tap(find.text('Save ranking'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1']?['coach'], ['1', '2', '0']);
      expect(rows(tester).first, 'Storm, 6 points, you ranked it 1 of 3');

      await tester.tap(find.text('Change ranking'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take back vote'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1']?['coach'], isNull);
      expect(find.text('1 person voted'), findsOneWidget);
      expect(find.text('Rank options'), findsOneWidget);
    });

    testWidgets('closing the sheet votes nothing', (tester) async {
      final polls = await openChat(tester, existing: ranked());
      await tester.tap(find.text('Rank options'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Submit ranking'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Submit ranking'), findsNothing);
      expect(polls.votes['p1'], isNull);
    });

    testWidgets('who voted: each person with their ranking, and from an '
        "option's points, by where they put it (POLL-3)", (tester) async {
      final polls = await openChat(tester, existing: ranked());
      await polls.setVote(ranked(), const UserId('sam'), ['1', '0', '2']);
      await polls.setVote(ranked(), const UserId('pat'), ['2', '1', '0']);
      await tester.pumpAndSettle();
      await tester.tap(find.text('See votes'));
      await tester.pumpAndSettle();
      expect(find.text('1. Storm · 2. Hawks · 3. Lightning'), findsOne);
      expect(find.text('1. Lightning · 2. Storm · 3. Hawks'), findsOne);
      expect(find.text("Hasn't voted · 1"), findsOneWidget);
      Navigator.of(tester.element(find.text("Hasn't voted · 1"))).pop();
      await tester.pumpAndSettle();

      // Lightning's points: Pat put it first, Sam last.
      await tester.tap(find.text('4 points').last);
      await tester.pumpAndSettle();
      expect(find.text('Lightning · 4 points'), findsOneWidget);
      final pat = tester.getTopLeft(find.text('Pat Kim').last).dy;
      final sam = tester.getTopLeft(find.text('Sam Rivera').last).dy;
      expect(pat, lessThan(sam));
    });

    testWidgets('anonymous: members and team admins see only the points; a '
        'super admin sees each ranking (POLL-3, #177)', (tester) async {
      for (final role in [MemberRole.member, MemberRole.owner]) {
        final polls = await openChat(
          tester,
          existing: ranked(anonymous: true),
          role: role,
        );
        await polls.setVote(ranked(anonymous: true), const UserId('sam'), [
          '1',
          '0',
          '2',
        ]);
        await tester.pumpAndSettle();
        expect(find.text('3 points'), findsOneWidget);
        expect(find.text('See votes'), findsNothing);
        await tester.longPress(find.text('Storm'));
        await tester.pumpAndSettle();
        expect(find.text('Votes'), findsNothing);
      }
      final polls = await openChat(
        tester,
        existing: ranked(anonymous: true),
        superAdmin: true,
      );
      await polls.setVote(ranked(anonymous: true), const UserId('sam'), [
        '1',
        '0',
        '2',
      ]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('See votes'));
      await tester.pumpAndSettle();
      expect(find.text('1. Storm · 2. Hawks · 3. Lightning'), findsOne);
    });

    testWidgets('closed: the most points get the trophy, my places stay, '
        'and there is nothing to rank (POLL-4)', (tester) async {
      final polls = await openChat(tester, existing: ranked());
      await polls.setVote(ranked(), const UserId('coach'), ['1', '0', '2']);
      polls.put(polls.polls['p1']!.copyWith(closedAt: DateTime.now()));
      await tester.pumpAndSettle();
      expect(rows(tester).first, contains('most points'));
      expect(rows(tester).first, startsWith('Storm, 3 points'));
      expect(find.text('Rank options'), findsNothing);
      expect(find.text('Change ranking'), findsNothing);
      await tester.tap(find.text('Hawks'));
      await tester.pumpAndSettle();
      expect(find.text('Save ranking'), findsNothing);
    });
  });

  group('one vote per player (#96)', () {
    const luke = Player(
      id: PlayerId('luke'),
      groupId: GroupId('a'),
      displayName: 'Luke Dunphy',
      jerseyNumber: '7',
    );
    const alex = Player(
      id: PlayerId('alex'),
      groupId: GroupId('a'),
      displayName: 'Alex Dunphy',
      jerseyNumber: '9',
    );
    GuardianLink link(String player, String uid) => GuardianLink(
      playerId: PlayerId(player),
      groupId: const GroupId('a'),
      uid: UserId(uid),
    );

    /// Luke and Alex are the coach's, and Luke is Pat's too.
    Future<FakePollRepository> open(
      WidgetTester tester, {
      List<PlayerPollVote> votes = const [],
    }) async {
      final polls = FakePollRepository()
        ..playerVoter = 'coach'
        ..put(ranked(perPlayer: true));
      if (votes.isNotEmpty) {
        polls.playerVotes['p1'] = {for (final v in votes) v.playerId: v};
      }
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder').copyWith(playerCount: 2)},
        memberships: [
          testMembership('a', 'coach', name: 'Coach Lee'),
          testMembership('a', 'pat', name: 'Pat Kim'),
        ],
        messageRepo: FakeMessageRepository([
          Message(
            id: 'p1',
            groupId: const GroupId('a'),
            authorId: 'sam',
            authorName: 'Sam Rivera',
            type: MessageType.poll,
            text: 'Team name?',
            pollId: 'p1',
            createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        ]),
        pollRepo: polls,
        playerRepo: FakePlayerRepository([luke, alex])
          ..links.addAll([
            link('luke', 'coach'),
            link('alex', 'coach'),
            link('luke', 'pat'),
          ]),
      );
      return polls;
    }

    testWidgets('a guardian ranks for all their players; replacing another '
        "guardian's ranking asks first, with theirs (POLL-7)", (tester) async {
      final polls = await open(
        tester,
        votes: [
          const PlayerPollVote(
            playerId: PlayerId('luke'),
            optionIds: {'0', '1', '2'},
            uid: 'pat',
            ranking: ['1', '0', '2'],
          ),
        ],
      );
      // My players' rankings differ, so each one's shows.
      expect(
        find.text('Luke: Storm, Hawks, Lightning · Alex: no vote'),
        findsOneWidget,
      );
      await tester.tap(find.text('Change ranking'));
      await tester.pumpAndSettle();
      expect(find.text('Voting for Luke and Alex'), findsWidgets);
      // It starts at Luke's ranking; Lightning goes to the top.
      await drag(tester, 'Lightning', -2);
      await tester.tap(find.text('Save ranking'));
      await tester.pumpAndSettle();
      expect(find.text("Replace Pat's vote?"), findsOneWidget);
      expect(
        find.text(
          "Pat Kim's ranking for Luke: Storm, Hawks, Lightning.\n"
          "They'll get a notification that you changed it.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Replace vote'));
      await tester.pumpAndSettle();
      expect(polls.playerVoteCalls, ['p1 luke=2,1,0 alex=2,1,0']);
      expect(find.textContaining('Luke: '), findsNothing);
      expect(rows(tester).first, 'Lightning, 6 points, you ranked it 1 of 3');
      expect(find.text('2 of 2 players voted'), findsOneWidget);
    });
  });
}
