// Polls in the app (SPEC POLL-1 to POLL-5, CHAT-11).
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/features/polls/presentation/poll_card.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

void main() {
  /// The options I've chosen on the poll card, as screen readers hear them.
  Finder chosenOptions() => find.byWidgetPredicate(
    (w) =>
        w is Semantics &&
        (w.properties.selected ?? false) &&
        (w.properties.label?.contains(' vote') ?? false),
  );

  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );

  group('poll rules of thumb', () {
    test('tapping picks, switches, or removes a vote (POLL-2)', () {
      expect(toggledVote({}, '1', allowMultiple: false), {'1'});
      expect(toggledVote({'0'}, '1', allowMultiple: false), {'1'});
      expect(toggledVote({'1'}, '1', allowMultiple: false), <String>{});
      expect(toggledVote({'0'}, '1', allowMultiple: true), {'0', '1'});
      expect(toggledVote({'0', '1'}, '0', allowMultiple: true), {'1'});
    });

    test('a new poll needs a question and 2 to 10 options (POLL-1)', () {
      final now = DateTime(2026, 10, 12, 9);
      const ok = NewPoll(question: ' Dinner? ', options: ['Yes', ' No ', '']);
      expect(ok.isValidAt(now), isTrue);
      expect(ok.tidy.question, 'Dinner?');
      expect(ok.tidy.options, ['Yes', 'No']);
      expect(ok.copyWith(question: ' ').isValidAt(now), isFalse);
      expect(ok.copyWith(options: ['Yes', '']).isValidAt(now), isFalse);
      expect(
        ok.copyWith(options: List.generate(11, (i) => '$i')).isValidAt(now),
        isFalse,
      );
      expect(ok.copyWith(options: ['Yes', 'x' * 81]).isValidAt(now), isFalse);
      expect(ok.copyWith(question: 'x' * 201).isValidAt(now), isFalse);
      expect(
        ok
            .copyWith(closesAt: now.subtract(const Duration(minutes: 1)))
            .isValidAt(now),
        isFalse,
      );
      expect(
        ok.copyWith(closesAt: now.add(const Duration(hours: 1))).isValidAt(now),
        isTrue,
      );
    });

    test('shares, leaders, and closing time', () async {
      await initializeDateFormatting('en');
      final poll = Poll(
        id: const PollId('p'),
        groupId: const GroupId('a'),
        createdBy: 'coach',
        question: 'Q',
        options: const [
          PollOption(id: '0', text: 'A'),
          PollOption(id: '1', text: 'B'),
        ],
        voteCounts: const {'0': 3, '1': 1},
        voterCount: 4,
        closesAt: DateTime(2026, 10, 12, 17),
      );
      expect(poll.shareOf('0'), 0.75);
      expect(poll.leaders, {'0'});
      expect(poll.isClosedAt(DateTime(2026, 10, 12, 16, 59)), isFalse);
      expect(poll.isClosedAt(DateTime(2026, 10, 12, 17)), isTrue);
      expect(poll.copyWith(voterCount: 0, voteCounts: {}).leaders, isEmpty);

      final l10n = AppLocalizationsEn();
      // intl puts a narrow no-break space before AM and PM.
      final now = DateTime(2026, 10, 12, 9); // a Monday
      expect(
        closesLabel(l10n, DateTime(2026, 10, 12, 17), now),
        '5:00\u202fPM',
      );
      expect(
        closesLabel(l10n, DateTime(2026, 10, 16, 17), now),
        'Fri 5:00\u202fPM',
      );
      expect(
        closesLabel(l10n, DateTime(2026, 10, 23, 17), now),
        'Fri, Oct 23 5:00\u202fPM',
      );
    });
  });

  group('polls in chat', () {
    Poll poll({
      String createdBy = 'sam',
      bool anonymous = false,
      bool allowMultiple = false,
      DateTime? closedAt,
    }) => Poll(
      id: const PollId('p1'),
      groupId: const GroupId('a'),
      createdBy: createdBy,
      question: 'Saturday or Sunday?',
      options: const [
        PollOption(id: '0', text: 'Saturday'),
        PollOption(id: '1', text: 'Sunday'),
      ],
      anonymous: anonymous,
      allowMultiple: allowMultiple,
      closedAt: closedAt,
    );

    Message pollMessage({String author = 'sam'}) => Message(
      id: 'p1',
      groupId: const GroupId('a'),
      authorId: author,
      authorName: author == 'sam' ? 'Sam Rivera' : author,
      type: MessageType.poll,
      text: 'Saturday or Sunday?',
      pollId: 'p1',
      createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
    );

    Future<FakePollRepository> openChat(
      WidgetTester tester, {
      Poll? existing,
      MemberRole role = MemberRole.member,
      bool membersCanCreatePolls = true,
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
        groups: {
          'a': testGroup('a', 'Thunder').copyWith(
            settings: GroupSettings(
              membersCanCreatePolls: membersCanCreatePolls,
            ),
          ),
        },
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

    testWidgets('posting a poll from the + menu (POLL-1)', (tester) async {
      final messages = FakeMessageRepository();
      final polls = await openChat(tester, messages: messages);
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create poll'));
      await tester.pumpAndSettle();
      expect(find.text('New poll'), findsOneWidget);
      FilledButton post() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Post'),
      );
      expect(post().onPressed, isNull);

      await tester.enterText(find.byType(TextField).at(0), 'Team dinner?');
      await tester.enterText(find.byType(TextField).at(1), 'Pizza');
      await tester.enterText(find.byType(TextField).at(2), 'Tacos');
      await tester.tap(find.text('Add option'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(3), 'Burgers');
      await tester.tap(find.text('Allow multiple answers'));
      await tester.pumpAndSettle();
      expect(post().onPressed, isNotNull);
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();

      final created = polls.polls.values.single;
      expect(created.question, 'Team dinner?');
      expect(created.options.map((o) => o.text), ['Pizza', 'Tacos', 'Burgers']);
      expect(created.allowMultiple, isTrue);
      expect(messages.messages.first.type, MessageType.poll);
      // The card shows in the chat.
      expect(find.text('Team dinner?'), findsOneWidget);
      expect(find.textContaining('Choose any'), findsOneWidget);
      expect(find.text('No votes yet'), findsOneWidget);
    });

    testWidgets('closing the new-poll screen after typing asks first', (
      tester,
    ) async {
      final polls = await openChat(tester);
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create poll'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Half typed');
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this poll?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('New poll'), findsNothing);
      expect(polls.polls, isEmpty);
    });

    testWidgets('only admins see Poll when members may not make them '
        '(TEAM-5)', (tester) async {
      await openChat(tester, membersCanCreatePolls: false);
      // Photos only, and the + says so.
      await tester.tap(find.byTooltip('Add photos'));
      await tester.pumpAndSettle();
      expect(find.text('Create poll'), findsNothing);

      await openChat(
        tester,
        membersCanCreatePolls: false,
        role: MemberRole.admin,
      );
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      expect(find.text('Create poll'), findsOneWidget);
    });

    testWidgets('tap to vote, tap again to remove it (POLL-2)', (tester) async {
      final polls = await openChat(tester, existing: poll());
      expect(find.text('Saturday or Sunday?'), findsOneWidget);
      await tester.tap(find.text('Sunday'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1']?['coach'], ['1']);
      expect(find.text('1 vote · 100%'), findsOneWidget);
      expect(find.text('1 person voted'), findsOneWidget);
      expect(chosenOptions(), findsOneWidget);

      // Changing my mind moves the vote.
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1']?['coach'], ['0']);

      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1']?['coach'], isNull);
      expect(find.text('No votes yet'), findsOneWidget);
    });

    testWidgets('several answers on a multiple-answer poll', (tester) async {
      final polls = await openChat(tester, existing: poll(allowMultiple: true));
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sunday'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1']?['coach'], ['0', '1']);
      expect(chosenOptions(), findsNWidgets(2));
    });

    testWidgets('who voted, and who has not (POLL-3)', (tester) async {
      final polls = await openChat(tester, existing: poll());
      await polls.setVote(poll(), const UserId('sam'), {'0'});
      await tester.pumpAndSettle();
      await tester.tap(find.text('See votes'));
      await tester.pumpAndSettle();
      expect(find.text('Saturday · 1 vote'), findsOneWidget);
      expect(find.text('Sunday · 0 votes'), findsOneWidget);
      expect(find.text('Sam Rivera'), findsWidgets);
      expect(find.text("Hasn't voted · 2"), findsOneWidget);
      expect(find.text('Coach Lee'), findsOneWidget);
      expect(find.text('Pat Kim'), findsOneWidget);
    });

    testWidgets("tapping an option's count shows who chose it, and "
        'voting still works on the rest of the row (POLL-3)', (tester) async {
      final polls = await openChat(tester, existing: poll());
      await polls.setVote(poll(), const UserId('sam'), {'0'});
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 vote · 100%'));
      await tester.pumpAndSettle();
      expect(find.text('Saturday · 1 vote'), findsOneWidget);
      expect(find.text('Sunday · 0 votes'), findsNothing);
      expect(find.text("Hasn't voted · 2"), findsOneWidget);
      expect(polls.votes['p1']?['coach'], isNull);
    });

    testWidgets("who hasn't voted is there before anyone votes (POLL-3)", (
      tester,
    ) async {
      await openChat(tester, existing: poll());
      expect(find.text('No votes yet'), findsOneWidget);
      await tester.tap(find.text('See votes'));
      await tester.pumpAndSettle();
      expect(find.text("Hasn't voted · 3"), findsOneWidget);
    });

    testWidgets('anonymous polls show only counts, team admins included '
        '(POLL-3)', (tester) async {
      for (final role in [MemberRole.member, MemberRole.owner]) {
        final polls = await openChat(
          tester,
          existing: poll(anonymous: true),
          role: role,
        );
        await polls.setVote(poll(anonymous: true), const UserId('sam'), {'0'});
        await tester.pumpAndSettle();
        expect(find.textContaining('Anonymous'), findsOneWidget);
        expect(find.text('1 vote · 100%'), findsOneWidget);
        expect(find.text('See votes'), findsNothing);
        await tester.longPress(find.text('Saturday'));
        await tester.pumpAndSettle();
        expect(find.text('Votes'), findsNothing);
      }
    });

    testWidgets('super admins see who voted on anonymous polls (#177)', (
      tester,
    ) async {
      final polls = await openChat(
        tester,
        existing: poll(anonymous: true),
        superAdmin: true,
      );
      await polls.setVote(poll(anonymous: true), const UserId('sam'), {'0'});
      await tester.pumpAndSettle();
      expect(find.textContaining('Anonymous'), findsOneWidget);
      await tester.tap(find.text('See votes'));
      await tester.pumpAndSettle();
      expect(find.text('Saturday · 1 vote'), findsOneWidget);
      expect(find.text('Sam Rivera'), findsWidgets);
      expect(find.text("Hasn't voted · 2"), findsOneWidget);
      // An option's count shows who chose it too.
      final again = await openChat(
        tester,
        existing: poll(anonymous: true),
        superAdmin: true,
      );
      await again.setVote(poll(anonymous: true), const UserId('sam'), {'0'});
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 vote · 100%'));
      await tester.pumpAndSettle();
      expect(find.text('Saturday · 1 vote'), findsOneWidget);
      expect(find.text('Sunday · 0 votes'), findsNothing);
    });

    testWidgets('the anonymous switch says only counts show, and nothing '
        'about who can see votes (#177)', (tester) async {
      await openChat(tester);
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create poll'));
      await tester.pumpAndSettle();
      expect(find.text('Anonymous voting'), findsOneWidget);
      expect(find.text('Only counts are shown.'), findsOneWidget);
    });

    testWidgets('the creator or an admin can close it; closed polls take no '
        'votes (POLL-4)', (tester) async {
      // A member who didn't create it can't close it.
      await openChat(tester, existing: poll());
      expect(find.text('Close poll'), findsNothing);

      // The creator can.
      var polls = await openChat(tester, existing: poll(createdBy: 'coach'));
      await tester.tap(find.text('Close poll'));
      await tester.pumpAndSettle();
      expect(find.text('Close this poll?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Close poll'));
      await tester.pumpAndSettle();
      expect(polls.closed, ['p1']);
      expect(find.text('No votes yet · Closed'), findsOneWidget);
      expect(find.text('Close poll'), findsNothing);
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1'], isNull);

      // So can an admin.
      polls = await openChat(tester, existing: poll(), role: MemberRole.admin);
      expect(find.text('Close poll'), findsOneWidget);
    });

    testWidgets('a deleted poll says so (POLL-5)', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        messageRepo: FakeMessageRepository([pollMessage()]),
      );
      expect(find.text('This poll was deleted.'), findsOneWidget);
    });

    testWidgets('a failed post stays with Retry, and Retry posts it', (
      tester,
    ) async {
      final messages = FakeMessageRepository()..failPolls = true;
      final polls = await openChat(tester, messages: messages);
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create poll'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Dinner?');
      await tester.enterText(find.byType(TextField).at(1), 'Yes');
      await tester.enterText(find.byType(TextField).at(2), 'No');
      await tester.pump();
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(
        find.text("The poll didn't post. Check your connection and try again."),
        findsOneWidget,
      );
      // It stays in the chat by its question, so it isn't made twice.
      expect(find.text('Poll: Dinner?'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      messages.failPolls = false;
      await tester.tap(find.text('Retry'));
      // Sends are spaced a second apart (CHAT-4).
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(polls.polls.values.single.question, 'Dinner?');
      expect(find.text('Poll: Dinner?'), findsNothing);
      expect(find.text('Dinner?'), findsOneWidget);
    });

    testWidgets('an option too long by the server’s count says so', (
      tester,
    ) async {
      await openChat(tester);
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create poll'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Dinner?');
      // One emoji the field counts once and the server counts five times.
      await tester.enterText(
        find.byType(TextField).at(1),
        '${'a' * 79}👨‍👩‍👧',
      );
      await tester.enterText(find.byType(TextField).at(2), 'No');
      await tester.pump();
      expect(find.text('Too long'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Post'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('the card turns Closed at its close time (POLL-4)', (
      tester,
    ) async {
      await openChat(
        tester,
        existing: poll(createdBy: 'coach')
            .copyWith(closesAt: DateTime.now().add(const Duration(seconds: 3))),
      );
      expect(find.text('Close poll'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('No votes yet · Closed'), findsOneWidget);
      expect(find.text('Close poll'), findsNothing);
    });

    testWidgets('a vote the server refuses says the poll closed, and a '
        'failed close says so', (tester) async {
      final polls = await openChat(tester, existing: poll(createdBy: 'coach'))
        ..refuseVotes = true
        ..failClose = true;
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(find.text('This poll is closed.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Close poll'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          "Couldn't close the poll. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      expect(polls.closed, isEmpty);
    });

    testWidgets('super admins can close any poll', (tester) async {
      final polls = FakePollRepository()..put(poll());
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach.copyWith(isSuperAdmin: true)),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        messageRepo: FakeMessageRepository([pollMessage()]),
        pollRepo: polls,
      );
      expect(find.text('Close poll'), findsOneWidget);
    });

    testWidgets('archived teams show results but take no votes (TEAM-9)', (
      tester,
    ) async {
      final polls = FakePollRepository()..put(poll(createdBy: 'coach'));
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup('a', 'Thunder').copyWith(archivedAt: DateTime(2026)),
        },
        memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
        messageRepo: FakeMessageRepository([pollMessage()]),
        pollRepo: polls,
      );
      expect(find.text('Saturday or Sunday?'), findsOneWidget);
      expect(find.text('Close poll'), findsNothing);
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(polls.votes['p1'], isNull);
    });

    testWidgets('full storage with no polls allowed: + just says why '
        '(STORE-4)', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup('a', 'Thunder').copyWith(
            settings: const GroupSettings(membersCanCreatePolls: false),
            storageBytes: 500 * bytesPerMb,
            storageQuotaBytes: 500 * bytesPerMb,
          ),
        },
        memberships: [testMembership('a', 'coach')],
      );
      await tester.tap(find.byTooltip('Add photos'));
      await tester.pumpAndSettle();
      expect(find.text('Photo library'), findsNothing);
      expect(
        find.text(
          'Storage is full. Uploads, attachments, and scheduling new events '
          'are disabled until storage is freed up.',
        ),
        findsNWidgets(2),
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  });

  group('one vote per player (#96)', () {
    test('a tap votes for all my players at once', () {
      const luke = PlayerId('luke');
      const alex = PlayerId('alex');
      const mine = [alex, luke];
      // One answer: picks it for both; again takes both back; where
      // they differ, picks it for both.
      expect(playerVotesAfterTap({}, mine, '0', allowMultiple: false), {
        alex: {'0'},
        luke: {'0'},
      });
      expect(
        playerVotesAfterTap(
          {
            alex: {'0'},
            luke: {'0'},
          },
          mine,
          '0',
          allowMultiple: false,
        ),
        {alex: <String>{}, luke: <String>{}},
      );
      expect(
        playerVotesAfterTap(
          {
            luke: {'1'},
          },
          mine,
          '1',
          allowMultiple: false,
        ),
        {
          alex: {'1'},
          luke: {'1'},
        },
      );
      // Several answers: adds it to each, keeping the rest; off when
      // every one has it.
      expect(
        playerVotesAfterTap(
          {
            luke: {'1'},
          },
          mine,
          '0',
          allowMultiple: true,
        ),
        {
          alex: {'0'},
          luke: {'0', '1'},
        },
      );
      expect(
        playerVotesAfterTap(
          {
            alex: {'0'},
            luke: {'0', '1'},
          },
          mine,
          '0',
          allowMultiple: true,
        ),
        {
          alex: <String>{},
          luke: {'1'},
        },
      );
    });

    test("only another guardian's different answer counts as replaced", () {
      const luke = PlayerId('luke');
      const alex = PlayerId('alex');
      const emma = PlayerId('emma');
      final current = {
        luke: const PlayerPollVote(
          playerId: luke,
          optionIds: {'1'},
          uid: 'pat',
        ),
        alex: const PlayerPollVote(
          playerId: alex,
          optionIds: {'0'},
          uid: 'pat',
        ),
        emma: const PlayerPollVote(
          playerId: emma,
          optionIds: {'1'},
          uid: 'coach',
        ),
      };
      final replaced = replacedVotes(current, {
        luke: {'0'},
        alex: {'0'},
        emma: {'0'},
      }, 'coach');
      expect(replaced, hasLength(1));
      expect(replaced.single.playerId, luke);
      expect(replaced.single.uid, 'pat');
      expect(replaced.single.before, {'1'});
      expect(replaced.single.after, {'0'});
      // Taking it back replaces it too.
      expect(
        replacedVotes(current, {alex: <String>{}}, 'coach').single.after,
        isEmpty,
      );
    });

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
    const emma = Player(
      id: PlayerId('emma'),
      groupId: GroupId('a'),
      displayName: 'Emma Rivera',
      jerseyNumber: '11',
    );
    GuardianLink link(String player, String uid) => GuardianLink(
      playerId: PlayerId(player),
      groupId: const GroupId('a'),
      uid: UserId(uid),
    );

    const perPlayerPoll = Poll(
      id: PollId('p1'),
      groupId: GroupId('a'),
      createdBy: 'sam',
      question: 'Saturday or Sunday?',
      options: [
        PollOption(id: '0', text: 'Saturday'),
        PollOption(id: '1', text: 'Sunday'),
      ],
      perPlayer: true,
    );

    /// The team's chat as [user]: Luke and Alex are the coach's, Luke is
    /// Pat's too, and Emma is Sam's; [votes] already cast.
    Future<FakePollRepository> open(
      WidgetTester tester, {
      AuthUser user = coach,
      Poll? poll,
      List<PlayerPollVote> votes = const [],
      Group? group,
    }) async {
      final polls = FakePollRepository()
        ..playerVoter = user.uid
        ..put(poll ?? perPlayerPoll);
      if (votes.isNotEmpty) {
        polls.playerVotes['p1'] = {for (final v in votes) v.playerId: v};
      }
      final players = FakePlayerRepository([luke, alex, emma])
        ..links.addAll([
          link('luke', 'coach'),
          link('alex', 'coach'),
          link('luke', 'pat'),
          link('emma', 'sam'),
        ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: user),
        groups: {
          'a': group ?? testGroup('a', 'Thunder').copyWith(playerCount: 3),
        },
        memberships: [
          testMembership('a', 'coach', name: 'Coach Lee'),
          testMembership('a', 'sam', name: 'Sam Rivera'),
          testMembership('a', 'pat', name: 'Pat Kim'),
          testMembership('a', 'jo', name: 'Jo Park'),
        ],
        messageRepo: FakeMessageRepository([
          Message(
            id: 'p1',
            groupId: const GroupId('a'),
            authorId: 'sam',
            authorName: 'Sam Rivera',
            type: MessageType.poll,
            text: 'Saturday or Sunday?',
            pollId: 'p1',
            createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        ]),
        pollRepo: polls,
        playerRepo: players,
      );
      return polls;
    }

    testWidgets('a team offers it when making a poll, a basic group '
        "doesn't", (tester) async {
      final messages = FakeMessageRepository();
      final polls = FakePollRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        messageRepo: messages,
        pollRepo: polls,
      );
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create poll'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Which day?');
      await tester.enterText(find.byType(TextField).at(1), 'Saturday');
      await tester.enterText(find.byType(TextField).at(2), 'Sunday');
      expect(find.textContaining('Parents and guardians vote'), findsOne);
      await tester.tap(find.text('One vote per player'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(polls.polls.values.single.perPlayer, isTrue);
      // The card says so, and counts players.
      expect(find.textContaining('One vote per player'), findsOneWidget);

      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup('a', 'Run Club').copyWith(kind: GroupKind.group),
        },
        memberships: [testMembership('a', 'coach')],
        messageRepo: FakeMessageRepository(),
        pollRepo: FakePollRepository(),
      );
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create poll'));
      await tester.pumpAndSettle();
      expect(find.text('One vote per player'), findsNothing);
    });

    testWidgets('a guardian votes for all their players at once, and takes '
        'it back the same way', (tester) async {
      final polls = await open(tester);
      expect(find.text('Voting for Luke and Alex'), findsOneWidget);
      expect(find.text('No votes yet'), findsOneWidget);
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(polls.playerVoteCalls, ['p1 luke=0 alex=0']);
      expect(find.text('2 votes · 100%'), findsOneWidget);
      expect(find.text('2 of 3 players voted'), findsOneWidget);
      expect(chosenOptions(), findsOneWidget);
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(polls.playerVoteCalls.last, 'p1 luke= alex=');
      expect(find.text('No votes yet'), findsOneWidget);
    });

    testWidgets("replacing another guardian's vote asks first, and says "
        "they'll be told", (tester) async {
      final polls = await open(
        tester,
        votes: [
          const PlayerPollVote(
            playerId: PlayerId('luke'),
            optionIds: {'1'},
            uid: 'pat',
          ),
        ],
      );
      // My players' votes differ, so each one's shows.
      expect(find.text('Luke: Sunday · Alex: no vote'), findsOneWidget);
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(find.text("Replace Pat's vote?"), findsOneWidget);
      expect(
        find.text(
          'Pat Kim voted Sunday for Luke.\n'
          "They'll get a notification that you changed it.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(polls.playerVoteCalls, isEmpty);

      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replace vote'));
      await tester.pumpAndSettle();
      expect(polls.playerVoteCalls, ['p1 luke=0 alex=0']);
      expect(find.textContaining('Luke: '), findsNothing);
    });

    testWidgets("the same answer as the other guardian's isn't replacing it", (
      tester,
    ) async {
      final polls = await open(
        tester,
        votes: [
          const PlayerPollVote(
            playerId: PlayerId('luke'),
            optionIds: {'0'},
            uid: 'pat',
          ),
        ],
      );
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(find.text("Replace Pat's vote?"), findsNothing);
      // Only Alex's changes; Luke's stays Pat's.
      expect(polls.playerVoteCalls, ['p1 alex=0']);
      expect(polls.playerVotes['p1']![const PlayerId('luke')]!.uid, 'pat');
    });

    testWidgets("someone with no players sees who votes, and can't", (
      tester,
    ) async {
      final polls = await open(
        tester,
        user: const AuthUser(
          uid: 'jo',
          email: 'jo@example.com',
          emailVerified: true,
        ),
      );
      expect(
        find.text('Players and their parents or guardians vote.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(polls.playerVoteCalls, isEmpty);
    });

    testWidgets('results are by player, with who voted for each', (
      tester,
    ) async {
      await open(
        tester,
        votes: [
          const PlayerPollVote(
            playerId: PlayerId('luke'),
            optionIds: {'0'},
            uid: 'pat',
          ),
          const PlayerPollVote(
            playerId: PlayerId('emma'),
            optionIds: {'1'},
            uid: 'sam',
          ),
        ],
      );
      await tester.tap(find.text('See votes'));
      await tester.pumpAndSettle();
      expect(find.text('Saturday · 1 vote'), findsOneWidget);
      expect(find.text('Luke #7'), findsOneWidget);
      expect(find.text('Voted by Pat Kim'), findsOneWidget);
      expect(find.text('Sunday · 1 vote'), findsOneWidget);
      expect(find.text('Emma #11'), findsOneWidget);
      expect(find.text('Voted by Sam Rivera'), findsOneWidget);
      expect(find.text("Hasn't voted · 1"), findsOneWidget);
      expect(find.text('Alex #9'), findsOneWidget);
    });

    testWidgets("a vote that doesn't go through says so, and the check goes "
        'back', (tester) async {
      final polls = await open(tester)
        ..playerVoteFailure = const Offline('down');
      await tester.tap(find.text('Saturday'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          "Couldn't save your vote. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      expect(chosenOptions(), findsNothing);
      expect(polls.playerVotes['p1'], anyOf(isNull, isEmpty));
    });
  });

  test('message limits stay in step with the poll limits', () {
    expect(Limits.pollOptionsMax, 10);
  });
}
