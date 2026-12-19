// Who's seen an announcement or a pinned message (#50): "Seen by 14 of 18"
// under it for the team's admins and its author, the people who haven't
// seen it, and the one reminder. Ordinary messages have no read receipts.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/domain/seen_by.dart';
import 'package:battleplan/features/chat/presentation/message_tile.dart';
import 'package:battleplan/features/chat/presentation/seen_by_sheet.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/golden.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart';

void main() {
  // The app's own fonts, so the widths are the real ones.
  setUpAll(loadAppFonts);

  final start = DateTime(2026, 3, 8, 9);
  DateTime at(int minute) => start.add(Duration(minutes: minute));

  Message msg(
    String id,
    String author,
    String name,
    int minute,
    String text, {
    bool announcement = false,
  }) => Message(
    id: id,
    groupId: const GroupId('a'),
    authorId: author,
    authorName: name,
    type: MessageType.text,
    text: text,
    announcement: announcement,
    createdAt: at(minute),
  );

  /// Newest first, as the repository keeps them: the coach's announcement
  /// (m4), Sam's message that the team pinned (m2), and three ordinary ones.
  List<Message> messages() => [
    msg('m5', 'sam', 'Sam Rivera', 50, 'Got it, thanks Coach'),
    msg(
      'm4',
      'coach',
      'Coach Lee',
      40,
      'Practice moves to 5:00',
      announcement: true,
    ),
    msg('m3', 'alex', 'Alex Kim', 30, 'Who has the team tent?'),
    msg('m2', 'sam', 'Sam Rivera', 20, 'Snack schedule is in Documents'),
    msg('m1', 'coach', 'Coach Lee', 10, 'Great game today'),
  ];

  /// The team: the coach (its owner) and six others. Alex and Sam have
  /// read past the announcement; Jo read up to 9:25, after the pinned
  /// message; Kim up to 9:12; Ana never opened the chat; Max hasn't joined.
  List<Membership> people({MemberRole alex = MemberRole.member}) => [
    testMembership(
      'a',
      'coach',
      role: MemberRole.owner,
      name: 'Coach Lee',
    ).copyWith(lastReadAt: at(60)),
    testMembership(
      'a',
      'alex',
      role: alex,
      name: 'Alex Kim',
    ).copyWith(lastReadAt: at(45)),
    testMembership('a', 'sam', name: 'Sam Rivera').copyWith(lastReadAt: at(50)),
    testMembership('a', 'jo', name: 'Jo Park').copyWith(lastReadAt: at(25)),
    testMembership('a', 'kim', name: 'Kim Nguyen').copyWith(lastReadAt: at(12)),
    testMembership('a', 'max', name: 'Max Ortiz').copyWith(pending: true),
    testMembership('a', 'ana', name: 'Ana Cruz'),
  ];

  Group team({bool seePeople = true, DateTime? archivedAt}) {
    final g = testGroup('a', 'Thunder');
    return g.copyWith(
      pinnedMessageIds: const ['m2'],
      archivedAt: archivedAt,
      settings: g.settings.copyWith(membersCanSeePeople: seePeople),
    );
  }

  Future<void> openChat(
    WidgetTester tester, {
    AuthUser user = coach,
    FakeMessageRepository? repo,
    FakeMemberRepository? members,
    Group? group,
    Size size = const Size(400, 1600),
  }) => pumpApp(
    tester,
    size: size,
    auth: FakeAuthRepository(user: user),
    groups: {'a': group ?? team()},
    memberRepo: members ?? FakeMemberRepository(people()),
    messageRepo: repo ?? FakeMessageRepository(messages()),
  );

  /// The Seen by line under the message that says [text].
  Finder lineUnder(String text) => find.descendant(
    of: find.ancestor(of: find.text(text), matching: find.byType(MessageTile)),
    matching: find.byType(SeenByLine),
  );

  String lineText(WidgetTester tester, Finder line) {
    final w = tester.widget<SeenByLine>(line);
    return 'Seen by ${w.seen} of ${w.total}';
  }

  Future<void> openSheet(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(find.byType(SeenBySheet), findsOneWidget);
  }

  /// Closes the sheet with a tap on the chat behind it.
  Future<void> closeSheet(WidgetTester tester) async {
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(find.byType(SeenBySheet), findsNothing);
  }

  Finder inSheet(Finder what) =>
      find.descendant(of: find.byType(SeenBySheet), matching: what);

  group('the rule (#50)', () {
    test('only announcements and pinned messages that members can read show '
        "who's seen them", () {
      final plain = msg('m1', 'sam', 'Sam', 1, 'Hi');
      final announced = plain.copyWith(announcement: true);
      expect(showsSeenBy(announced, pinned: false), isTrue);
      expect(showsSeenBy(plain, pinned: true), isTrue);
      expect(
        showsSeenBy(plain.copyWith(type: MessageType.poll), pinned: true),
        isTrue,
      );
      // An ordinary message has no read receipt.
      expect(showsSeenBy(plain, pinned: false), isFalse);
      // Not while it's still sending, hidden from members, deleted, or a
      // system line.
      for (final m in [
        announced.copyWith(pending: true),
        announced.copyWith(hidden: true),
        announced.copyWith(deletedAt: at(2)),
        announced.copyWith(createdAt: null),
        plain.copyWith(type: MessageType.system),
      ]) {
        expect(showsSeenBy(m, pinned: true), isFalse);
      }
    });

    test('a read marker at or past the message has seen it, by the '
        'millisecond', () {
      final sent = DateTime.utc(2026, 3, 8, 9, 0, 0, 123, 456);
      expect(hasSeen(sent, sent), isTrue);
      expect(hasSeen(sent.add(const Duration(minutes: 1)), sent), isTrue);
      expect(hasSeen(sent.subtract(const Duration(seconds: 1)), sent), isFalse);
      // Read up to it in a browser: its time cut to the millisecond.
      expect(hasSeen(DateTime.utc(2026, 3, 8, 9, 0, 0, 123), sent), isTrue);
      expect(
        hasSeen(DateTime.utc(2026, 3, 8, 9, 0, 0, 122, 999), sent),
        isFalse,
      );
      // Never opened the chat.
      expect(hasSeen(null, sent), isFalse);
    });

    test('everyone but the author is counted: the viewer has seen it, and '
        "someone who never opened the chat or hasn't joined hasn't", () {
      final [_, announcement, _, pinned, _] = messages();
      final a = seenBy(announcement, people(), viewer: 'coach');
      expect([for (final m in a.seen) m.uid.value], ['alex', 'sam']);
      // By name: Ana Cruz, Jo Park, Kim Nguyen, Max Ortiz.
      expect(
        [for (final m in a.unseen) m.uid.value],
        ['ana', 'jo', 'kim', 'max'],
      );
      // Sam wrote the pinned one. The coach is looking at it, whatever
      // their marker says; without a viewer it goes by the marker.
      final p = seenBy(pinned, people(), viewer: 'coach');
      expect([for (final m in p.seen) m.uid.value], ['alex', 'coach', 'jo']);
      expect([for (final m in p.unseen) m.uid.value], ['ana', 'kim', 'max']);
      final early = [
        for (final m in people())
          if (m.uid.value == 'coach') m.copyWith(lastReadAt: at(5)) else m,
      ];
      expect(
        [for (final m in seenBy(pinned, early).unseen) m.uid.value],
        ['ana', 'coach', 'kim', 'max'],
      );
      expect(
        [
          for (final m in seenBy(pinned, early, viewer: 'coach').unseen)
            m.uid.value,
        ],
        ['ana', 'kim', 'max'],
      );
      // A message the server doesn't have yet: seen by nobody but me.
      final local = seenBy(
        announcement.copyWith(createdAt: null),
        people(),
        viewer: 'alex',
      );
      expect([for (final m in local.seen) m.uid.value], ['alex']);
    });
  });

  group('the line under the message (#50)', () {
    testWidgets('an admin sees it under an announcement and under a pinned '
        'message, on one read of the roster, and under nothing else', (
      tester,
    ) async {
      final members = FakeMemberRepository(people());
      await openChat(tester, members: members);
      await tester.pumpAndSettle();
      expect(
        lineText(tester, lineUnder('Practice moves to 5:00')),
        'Seen by 2 of 6',
      );
      expect(find.text('Seen by 2 of 6'), findsOneWidget);
      expect(
        lineText(tester, lineUnder('Snack schedule is in Documents')),
        'Seen by 3 of 6',
      );
      expect(find.byType(SeenByLine), findsNWidgets(2));
      // Read once, not watched: the chat keeps no live roster.
      expect(members.rosterFetches, 1);
      // Under my own it sits on the right; under Sam's, on the left.
      expect(
        tester.getTopLeft(find.text('Seen by 2 of 6')).dx,
        greaterThan(tester.getTopLeft(find.text('Seen by 3 of 6')).dx),
      );
    });

    testWidgets('an admin who is not the owner sees it too', (tester) async {
      await openChat(
        tester,
        user: alex,
        members: FakeMemberRepository(people(alex: MemberRole.admin)),
      );
      await tester.pumpAndSettle();
      // Alex is looking at both: 2 of 6 on the announcement (Alex and Sam),
      // 3 of 6 on Sam's pinned message (Alex, the coach and Jo).
      expect(find.text('Seen by 2 of 6'), findsOneWidget);
      expect(find.text('Seen by 3 of 6'), findsOneWidget);
    });

    testWidgets('a member sees it only under their own pinned message, and '
        "nobody's roster is read for one who wrote neither", (tester) async {
      final members = FakeMemberRepository(people());
      await openChat(tester, user: sam, members: members);
      await tester.pumpAndSettle();
      expect(find.byType(SeenByLine), findsOneWidget);
      expect(
        lineText(tester, lineUnder('Snack schedule is in Documents')),
        'Seen by 3 of 6',
      );
      expect(members.rosterFetches, 1);

      final others = FakeMemberRepository(people());
      await openChat(tester, user: alex, members: others);
      await tester.pumpAndSettle();
      expect(find.text('Practice moves to 5:00'), findsOneWidget);
      expect(find.byType(SeenByLine), findsNothing);
      expect(others.rosterFetches, 0);
    });

    testWidgets('an ordinary message has none, for anyone, and reads no '
        'roster', (tester) async {
      final members = FakeMemberRepository(people());
      await openChat(
        tester,
        members: members,
        group: testGroup('a', 'Thunder'),
        repo: FakeMessageRepository([
          msg('m2', 'sam', 'Sam Rivera', 20, 'Snack schedule is in Documents'),
          msg('m1', 'coach', 'Coach Lee', 10, 'Great game today'),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Great game today'), findsOneWidget);
      expect(find.byType(SeenByLine), findsNothing);
      expect(members.rosterFetches, 0);
    });

    testWidgets('a hidden or deleted announcement has none', (tester) async {
      final [reply, announcement, ...rest] = messages();
      await openChat(
        tester,
        group: testGroup('a', 'Thunder'),
        repo: FakeMessageRepository([
          reply,
          announcement.copyWith(hidden: true),
          msg(
            'm0',
            'coach',
            'Coach Lee',
            35,
            '',
            announcement: true,
          ).copyWith(deletedAt: at(36), deletedReason: 'author'),
          ...rest,
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SeenByLine), findsNothing);
    });

    testWidgets('with nobody else on the team there is nothing to count', (
      tester,
    ) async {
      await openChat(tester, members: FakeMemberRepository([people().first]));
      await tester.pumpAndSettle();
      expect(find.text('Practice moves to 5:00'), findsOneWidget);
      // The coach's announcement: nobody but its author. Sam's pinned
      // message: the coach alone, who is looking at it.
      expect(find.text('Seen by 1 of 1'), findsOneWidget);
      expect(find.byType(SeenByLine), findsOneWidget);
    });

    testWidgets('it is a button of its own, 48 tall, read as the count with '
        'what it opens, on one line on a small phone at larger text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final handle = tester.ensureSemantics();
      await openChat(tester, size: const Size(320, 1600));
      await tester.pumpAndSettle();
      final line = lineUnder('Practice moves to 5:00');
      final tap = find.descendant(of: line, matching: find.byType(InkWell));
      expect(tester.getSize(tap).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(tap).width, greaterThanOrEqualTo(48));
      final words = tester.renderObject<RenderParagraph>(
        find.descendant(of: line, matching: find.byType(RichText)).first,
      );
      expect(words.didExceedMaxLines, isFalse);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Seen by 2 of 6')),
        matchesSemantics(
          label: 'Seen by 2 of 6',
          hint: "Shows who hasn't seen it",
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  });

  group("the announcement's label", () {
    // Found with #50's pictures: at 12 (#132) the label was 6 px wider
    // than its balloon on a 320-point phone at 1.5 times the text.
    for (final (width, text) in [(320.0, 1.5), (320.0, 2.0), (360.0, 2.0)]) {
      testWidgets('on a ${width.round()}-point phone at ${text}x text it '
          'shrinks to fit its balloon', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = text;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await openChat(tester, size: Size(width, 1600));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final label = find.text('ANNOUNCEMENT');
        final balloon = find
            .ancestor(of: label, matching: find.byType(DecoratedBox))
            .first;
        expect(
          tester.getRect(label).right,
          lessThanOrEqualTo(tester.getRect(balloon).right),
        );
      });
    }

    testWidgets('where it fits it is 12 and unscaled, as it was', (
      tester,
    ) async {
      await openChat(tester, size: const Size(390, 1600));
      await tester.pumpAndSettle();
      final label = find.text('ANNOUNCEMENT');
      expect(tester.widget<Text>(label).style?.fontSize, 12);
      final words = tester.renderObject<RenderParagraph>(
        find.descendant(of: label, matching: find.byType(RichText)),
      );
      // Drawn at its own size: the box around it is no smaller.
      expect(tester.getSize(label), words.size);
      expect(
        tester.getSize(
          find.ancestor(of: label, matching: find.byType(FittedBox)).first,
        ),
        words.size,
      );
    });
  });

  group("who hasn't seen it, and the one reminder (#50)", () {
    testWidgets('the sheet lists who has not seen it by name, and Remind them '
        'sends once', (tester) async {
      final repo = FakeMessageRepository(messages())..reminded = 4;
      final members = FakeMemberRepository(people());
      await openChat(tester, repo: repo, members: members);
      await tester.pumpAndSettle();
      await openSheet(tester, 'Seen by 2 of 6');
      expect(inSheet(find.text('Seen by 2 of 6')), findsOneWidget);
      expect(inSheet(find.text("Hasn't seen it")), findsOneWidget);
      // By name, top to bottom; the people who have seen it aren't listed.
      final names = ['Ana Cruz', 'Jo Park', 'Kim Nguyen', 'Max Ortiz'];
      final tops = [
        for (final n in names) tester.getTopLeft(inSheet(find.text(n))).dy,
      ];
      expect(tops, [...tops]..sort());
      for (final seen in ['Alex Kim', 'Sam Rivera', 'Coach Lee']) {
        expect(inSheet(find.text(seen)), findsNothing);
      }
      // Max was added by email and hasn't signed in.
      expect(inSheet(find.text('Not joined yet')), findsOneWidget);
      expect(
        inSheet(
          find.text(
            "Sends one notification to everyone who hasn't seen it. You can "
            'do this once for each message.',
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Remind them'));
      await tester.pumpAndSettle();
      expect(repo.reminders, ['m4']);
      expect(inSheet(find.text('Reminder sent to 4 people')), findsOneWidget);
      // Once: the button is gone, here and the next time it's opened.
      expect(find.text('Remind them'), findsNothing);
      await closeSheet(tester);
      await openSheet(tester, 'Seen by 2 of 6');
      expect(find.text('Remind them'), findsNothing);
      expect(inSheet(find.textContaining('Reminder sent ')), findsOneWidget);
      expect(repo.reminders, ['m4']);
    });

    testWidgets('a message already reminded says when, with no button', (
      tester,
    ) async {
      final [reply, announcement, ...rest] = messages();
      await openChat(
        tester,
        repo: FakeMessageRepository([
          reply,
          // 10:15 the next morning where the tests' viewer is (SET-7),
          // whatever zone the tests run in.
          announcement.copyWith(
            seenReminderAt: ZonedTime.instantOf(
              'America/Chicago',
              DateTime(2026, 3, 9),
              10 * 60 + 15,
            ),
          ),
          ...rest,
        ]),
      );
      await tester.pumpAndSettle();
      await openSheet(tester, 'Seen by 2 of 6');
      expect(
        inSheet(find.text('Reminder sent Mar 9, 10:15\u202fAM')),
        findsOneWidget,
      );
      expect(find.text('Remind them'), findsNothing);
      // The pinned message has its own, unused.
      await closeSheet(tester);
      await openSheet(tester, 'Seen by 3 of 6');
      expect(find.widgetWithText(FilledButton, 'Remind them'), findsOneWidget);
    });

    testWidgets('people leave the list as they read, and the line under the '
        'message catches up when the sheet closes', (tester) async {
      final members = FakeMemberRepository(people());
      await openChat(tester, members: members);
      await tester.pumpAndSettle();
      await openSheet(tester, 'Seen by 2 of 6');
      expect(inSheet(find.text('Jo Park')), findsOneWidget);
      // Jo opens the chat.
      members.echoRead(const GroupId('a'), const UserId('jo'), at(55));
      await tester.pumpAndSettle();
      expect(inSheet(find.text('Jo Park')), findsNothing);
      expect(inSheet(find.text('Seen by 3 of 6')), findsOneWidget);
      // The chat behind still has the count it read.
      expect(find.text('Seen by 2 of 6'), findsOneWidget);
      final before = members.rosterFetches;
      await closeSheet(tester);
      expect(members.rosterFetches, before + 1);
      expect(find.text('Seen by 2 of 6'), findsNothing);
      expect(
        lineText(tester, lineUnder('Practice moves to 5:00')),
        'Seen by 3 of 6',
      );
    });

    testWidgets('everyone caught up: it says so, with nobody to remind', (
      tester,
    ) async {
      await openChat(
        tester,
        group: testGroup('a', 'Thunder'),
        members: FakeMemberRepository([
          for (final m in people())
            m.copyWith(lastReadAt: at(60), pending: false),
        ]),
      );
      await tester.pumpAndSettle();
      await openSheet(tester, 'Seen by 6 of 6');
      expect(inSheet(find.text('Everyone has seen it.')), findsOneWidget);
      expect(inSheet(find.text("Hasn't seen it")), findsNothing);
      expect(find.text('Remind them'), findsNothing);
    });

    testWidgets('a reminder someone else already sent, a failure, and nobody '
        'left each say so', (tester) async {
      final repo = FakeMessageRepository(messages())
        ..failReminders = const Offline();
      await openChat(tester, repo: repo);
      await tester.pumpAndSettle();
      await openSheet(tester, 'Seen by 2 of 6');
      final button = find.widgetWithText(FilledButton, 'Remind them');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        inSheet(
          find.text(
            "Couldn't send the reminder. Check your connection and try again.",
          ),
        ),
        findsOneWidget,
      );
      // Still there to try again.
      expect(button, findsOneWidget);

      repo
        ..failReminders = null
        ..reminded = 0;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(inSheet(find.text('Everyone has seen it now.')), findsOneWidget);
      expect(inSheet(find.textContaining("Couldn't send")), findsNothing);
      expect(button, findsOneWidget);

      repo.failReminders = const InvalidInput('already-reminded');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        inSheet(find.text('A reminder was already sent for this message.')),
        findsOneWidget,
      );
      expect(button, findsNothing);
    });

    testWidgets("its author who isn't an admin, on a team that keeps its "
        'people to its admins, gets how many and no names, and can still '
        'remind them', (tester) async {
      final repo = FakeMessageRepository(messages())..reminded = 3;
      await openChat(
        tester,
        user: sam,
        repo: repo,
        group: team(seePeople: false),
      );
      await tester.pumpAndSettle();
      await openSheet(tester, 'Seen by 3 of 6');
      expect(inSheet(find.text("3 people haven't seen it.")), findsOneWidget);
      expect(
        inSheet(
          find.text(
            "Your team's admins keep the list of people on the team to "
            'themselves.',
          ),
        ),
        findsOneWidget,
      );
      for (final name in ['Ana Cruz', 'Kim Nguyen', 'Max Ortiz']) {
        expect(inSheet(find.text(name)), findsNothing);
      }
      expect(inSheet(find.text("Hasn't seen it")), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Remind them'));
      await tester.pumpAndSettle();
      expect(repo.reminders, ['m2']);
      expect(inSheet(find.text('Reminder sent to 3 people')), findsOneWidget);
    });

    testWidgets('with the list of people open to members, its author sees '
        'the names', (tester) async {
      await openChat(tester, user: sam);
      await tester.pumpAndSettle();
      await openSheet(tester, 'Seen by 3 of 6');
      for (final name in ['Ana Cruz', 'Kim Nguyen', 'Max Ortiz']) {
        expect(inSheet(find.text(name)), findsOneWidget);
      }
    });

    testWidgets('an archived team is read-only: who has seen it, and no '
        'reminder', (tester) async {
      await openChat(tester, group: team(archivedAt: DateTime(2026, 3, 9)));
      await tester.pumpAndSettle();
      await openSheet(tester, 'Seen by 2 of 6');
      expect(inSheet(find.text('Kim Nguyen')), findsOneWidget);
      expect(find.text('Remind them'), findsNothing);
    });
  });
}
