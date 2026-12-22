// Fresh Coat (#209, ROADMAP task 625): what the new look changed besides
// its sizes and lines. An event card in the chat names the month where it
// isn't this one; an answer is said once on a schedule card, by its row or
// by a stamp; and on a phone the whiteboard has the whole screen, with its
// own ways out. The plain pages are in candy_test and special_scheme_test,
// and the board's own controls in plays_test.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/team_switcher_button.dart';
import 'package:battleplan/features/groups/presentation/shell_parts.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/presentation/phone_board.dart';
import 'package:battleplan/features/schedule/presentation/event_card.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/golden.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart';

void main() {
  // The real letters, so what fits a 600 px screen is what fits.
  setUpAll(loadAppFonts);

  group('an event card in the chat', () {
    // The words of the card's line with the time and the place.
    Future<String> whenLine(WidgetTester tester, DateTime start) async {
      await pumpTeam(
        tester,
        scheme: TeamScheme.army,
        events: [
          sceneEvents.first.copyWith(
            startAt: start,
            endAt: start.add(const Duration(minutes: 90)),
          ),
          ...sceneEvents.skip(1),
        ],
      );
      final line = find.descendant(
        of: find.byType(EventCard).first,
        matching: find.textContaining('Riverside Park', findRichText: true),
      );
      return tester
          .widget<RichText>(
            find
                    .descendant(of: line, matching: find.byType(RichText))
                    .evaluate()
                    .isEmpty
                ? line.first
                : find
                      .descendant(of: line, matching: find.byType(RichText))
                      .first,
          )
          .text
          .toPlainText();
    }

    testWidgets('says the month before the time in another month', (
      tester,
    ) async {
      // Every date in the scene is in October 2030.
      expect(
        await whenLine(tester, sceneEvents.first.startAt),
        startsWith('Oct 14 · 6:00'),
      );
    });

    testWidgets('leaves it out this month, which the burst says enough of', (
      tester,
    ) async {
      final now = DateTime.now();
      // The 15th at noon in Chicago: this month in every time zone.
      expect(
        await whenLine(tester, DateTime.utc(now.year, now.month, 15, 18)),
        matches('^1[12]:00'),
      );
    });
  });

  testWidgets('an answer is said once: by its lit button on a coming event, '
      'and by the stamp on one with no answer row', (tester) async {
    // Noah's parent answered Going to the game.
    await pumpSchedule(tester, scheme: TeamScheme.army);
    expect(find.text('vs. Eagles'), findsOneWidget);
    expect(find.text('Going'), findsWidgets);
    expect(find.byType(AnswerStamp), findsNothing);

    // The same game, over: its buttons are gone, so the stamp says it.
    final start = DateTime.now().subtract(const Duration(days: 3));
    await pumpTeam(
      tester,
      scheme: TeamScheme.army,
      events: [
        sceneEvents.first.copyWith(
          startAt: start,
          endAt: start.add(const Duration(minutes: 90)),
        ),
      ],
    );
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Past'));
    await tester.pumpAndSettle();
    expect(find.text('vs. Eagles'), findsOneWidget);
    expect(find.byType(AnswerStamp), findsOneWidget);
  });

  group("on a phone, the whiteboard has the screen (#209, the owner's "
      '"i like the whole screen plays screen")', () {
    final saved = Play(
      id: const PlayId('p9'),
      groupId: const GroupId('a'),
      board: PlayBoard.baseball,
      variant: BoardVariant.full,
      title: 'Bunt defense',
      updatedAt: DateTime(2026, 10, 15),
    );

    void expectFullScreen(WidgetTester tester, {required bool full}) {
      expect(
        find.byType(OpenFieldTabBar),
        full ? findsNothing : findsOneWidget,
      );
      expect(
        find.byType(TeamSwitcherButton),
        full ? findsNothing : findsOneWidget,
      );
    }

    testWidgets("its tab takes the team's header and tabs away, and Back "
        'goes to the tab I came from', (tester) async {
      await pumpTeam(
        tester,
        scheme: TeamScheme.army,
        plays: FakePlayRepository([saved]),
      );
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: false);
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: true);
      expect(tester.getRect(find.byType(PhoneBoard)), Offset.zero & phoneSize);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: false);
      expect(find.text('vs. Eagles'), findsOneWidget);
    });

    testWidgets("the phone's back button leaves it the same way", (
      tester,
    ) async {
      await pumpTeam(
        tester,
        scheme: TeamScheme.army,
        plays: FakePlayRepository([saved]),
      );
      await tester.tap(find.text('Docs'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: true);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: false);
      expect(
        tester
            .widget<OpenFieldTabBar>(find.byType(OpenFieldTabBar))
            .selectedIndex,
        2,
      );
    });

    testWidgets('the saved plays have the header and tabs again, and a play, '
        'shown or being changed, is full screen', (tester) async {
      await pumpTeam(
        tester,
        scheme: TeamScheme.army,
        plays: FakePlayRepository([saved]),
      );
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Saved plays and new board'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saved plays'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: false);
      await tester.tap(find.text('Bunt defense'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: true);
      expect(find.byType(PhonePlayPanel), findsOneWidget);
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: true);
      expect(find.byType(PhoneBoardPanel), findsOneWidget);
      // Back to the play, then to the list, not out of Plays.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: true);
      expect(find.byType(PhonePlayPanel), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: false);
      expect(find.text('Bunt defense'), findsOneWidget);
    });

    testWidgets('a member, whose Plays is the list, keeps the header and '
        'tabs', (tester) async {
      await pumpTeam(
        tester,
        scheme: TeamScheme.army,
        user: alex,
        plays: FakePlayRepository([saved]),
      );
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();
      expect(find.text('Bunt defense'), findsOneWidget);
      expectFullScreen(tester, full: false);
    });

    testWidgets('a super admin viewing a team keeps the banner that says so', (
      tester,
    ) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: boss),
        groups: {'a': sceneTeam},
        memberships: sceneMembers,
        playRepo: FakePlayRepository([saved]),
        size: phoneSize,
      );
      await goTo(tester, '/g/a/plays');
      expect(find.textContaining('Viewing as super admin'), findsOneWidget);
      expect(find.byType(OpenFieldTabBar), findsOneWidget);
    });

    testWidgets('from 600 wide the header and tabs stay', (tester) async {
      await pumpTeam(
        tester,
        scheme: TeamScheme.army,
        size: const Size(600, 960),
        plays: FakePlayRepository([saved]),
      );
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();
      expectFullScreen(tester, full: false);
      expect(find.byType(PhoneBoard), findsNothing);
    });
  });
}
