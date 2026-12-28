// Tap targets with the app's real fonts (SPEC §7.6), at a 390 px phone and
// a 360 px one (many Android phones). The test font draws every letter
// 1 em wide, so a tap area sized by its word or squeezed by a narrow
// screen (the icon colors) only shows up here. Fonts stay loaded for the
// whole file, which is why this is a file of its own.
//
// The schedule isn't here yet: its Upcoming/Past toggle sizes each tab by
// its word, and "Past" is narrower than 44 px. The schedule's own fix
// widens those tabs and adds the schedule to this list.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/widgets/bottom_action_bar.dart';
import 'package:battleplan/features/groups/presentation/shell_parts.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden.dart';
import 'helpers/scenes.dart';

void main() {
  setUpAll(loadAppFonts);

  final guidelines = {
    'Android tap targets': androidTapTargetGuideline,
    'iOS tap targets': iOSTapTargetGuideline,
  };

  Future<void> top(WidgetTester tester, Size size, String path) async {
    await pumpTeam(tester, scheme: TeamScheme.army, size: size);
    await goTo(tester, path);
  }

  final screens = {
    'chat': (WidgetTester tester, Size size) =>
        pumpTeam(tester, scheme: TeamScheme.army, size: size),
    'teams': (WidgetTester tester, Size size) => top(tester, size, '/teams'),
    // Teams' rows under Your schedule (SCHED-2): Join, Create, and the
    // default color scheme, below the fold once the cards show.
    'teams, its rows': (WidgetTester tester, Size size) async {
      await top(tester, size, '/teams');
      await scrollToTeamsRows(tester);
      expect(find.text('Join a Team or Group'), findsOneWidget);
    },
    // Your schedule's page, from See all on Teams.
    'your schedule': (WidgetTester tester, Size size) async {
      await top(tester, size, '/teams');
      await pushTo(tester, '/teams/schedule');
      expect(find.text('vs. Eagles'), findsOneWidget);
    },
    'profile': (WidgetTester tester, Size size) =>
        top(tester, size, '/profile'),
    'your icon': (WidgetTester tester, Size size) async {
      await top(tester, size, '/profile');
      await pushTo(tester, '/profile/icon');
    },
    // The Team tab: the team's card with Invite and Dues side by side,
    // the search and sort, the roster, and the + (SPEC §5.3).
    'team tab': (WidgetTester tester, Size size) =>
        top(tester, size, '/g/a/team'),
    'team settings': (WidgetTester tester, Size size) async {
      await pumpTeam(tester, scheme: TeamScheme.army, size: size);
      await pushTo(tester, '/g/a/info');
    },
    'color scheme': (WidgetTester tester, Size size) async {
      await top(tester, size, '/g/a/info');
      await pushTo(tester, '/g/a/scheme');
    },
    'dues': (WidgetTester tester, Size size) async {
      await top(tester, size, '/g/a/team');
      await pushTo(tester, '/g/a/dues/manage');
    },
    "an admin's own dues": (WidgetTester tester, Size size) async {
      await top(tester, size, '/g/a/team');
      await pushTo(tester, '/g/a/dues');
    },
    'dues as a family sees them': (WidgetTester tester, Size size) async {
      await top(tester, size, '/g/a/team');
      await pushTo(tester, '/g/a/dues/manage');
      await pushTo(tester, '/g/a/dues/manage/as/member/sam');
    },
    'due': (WidgetTester tester, Size size) async {
      await top(tester, size, '/g/a/team');
      await pushTo(tester, '/g/a/dues/manage');
      await pushTo(tester, '/g/a/dues/manage/d0');
    },
    'new due': (WidgetTester tester, Size size) async {
      await top(tester, size, '/g/a/team');
      await pushTo(tester, '/g/a/dues/manage');
      await pushTo(tester, '/g/a/dues/manage/new');
    },
    'who owes what': (WidgetTester tester, Size size) async {
      await top(tester, size, '/g/a/team');
      await pushTo(tester, '/g/a/dues/manage');
      await pushTo(tester, '/g/a/dues/manage/people');
    },
    'a share': (WidgetTester tester, Size size) async {
      await top(tester, size, '/g/a/team');
      await pushTo(tester, '/g/a/dues/manage');
      await pushTo(tester, '/g/a/dues/manage/d0');
      await tester.ensureVisible(find.text('Leo #9'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leo #9'));
      await tester.pumpAndSettle();
    },
  };

  for (final size in [phoneSize, const Size(360, 780)]) {
    for (final MapEntry(key: name, value: pump) in screens.entries) {
      testWidgets('$name meets the tap target guidelines at '
          '${size.width.round()} px with real fonts', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester, size);
        final failures = <String>[];
        for (final MapEntry(key: what, value: guideline)
            in guidelines.entries) {
          final result = await guideline.evaluate(tester);
          if (!result.passed) failures.add('$what:\n${result.reason}');
        }
        expect(failures, isEmpty, reason: failures.join('\n\n'));
        handle.dispose();
      });
    }
  }

  // "Ask to link Leo" on the smallest phone at the largest text (#227): it
  // wraps, whole, and leaves the list above it room to scroll.
  testWidgets('the button that asks is whole on a 320 px phone with text at '
      '200%', (tester) async {
    await pumpNewParent(tester, scheme: TeamScheme.army);
    await pushTo(tester, '/g/a/who');
    // Once the chat is covered: its own layout isn't what's looked at.
    tester.view.physicalSize = const Size(320, 693);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap("I'm here for a player");
    await tap('Leo Rivera');
    await tap('Noah Lee');
    final label = find.textContaining('Ask to link');
    expect(label.hitTestable(), findsOneWidget);
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );
    final bar = tester.getRect(find.byType(BottomActionBar));
    expect(bar.height, lessThan(693 / 3));
    expect(tester.takeException(), isNull);
  });

  // Five tabs share a 360-point phone (SPEC §5.3), Documents as "Docs"
  // (#64); with larger text the labels shrink, together, to fit rather
  // than ending in "…".
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('every tab label is whole and inside its tab at 360 px, '
        'with text at ${(scale * 100).round()}%', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await top(tester, const Size(360, 780), '/g/a/chat');
      for (final label in ['Chat', 'Schedule', 'Docs', 'Plays', 'Team']) {
        final text = find.descendant(
          of: find.byType(OpenFieldTabBar),
          matching: find.text(label),
        );
        final tab = find
            .ancestor(of: text, matching: find.byType(Expanded))
            .first;
        expect(
          tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
          isFalse,
          reason: label,
        );
        final (drawn, room) = (tester.getRect(text), tester.getRect(tab));
        expect(drawn.left, greaterThanOrEqualTo(room.left), reason: label);
        expect(drawn.right, lessThanOrEqualTo(room.right), reason: label);
      }
    });
  }

  // #64 (owner's request 2026-11-17: "the words collide with each
  // other"): the labels share one size, the longest fitting its tab with
  // room on each side, so neighbors never touch, a team's five or a
  // group's four, at any phone width and text size.
  for (final group in [false, true]) {
    for (final width in [320.0, 360.0, 390.0]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets("${group ? "a group's" : "a team's"} tab labels never "
            'touch, all one size, at ${width.round()} px with text at '
            '${(scale * 100).round()}%', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await pumpTeam(
            tester,
            scheme: TeamScheme.army,
            size: Size(width, 780),
            team: group ? sceneTeam.copyWith(kind: GroupKind.group) : null,
          );
          final labels = [
            'Chat',
            'Schedule',
            'Docs',
            if (!group) 'Plays',
            if (group) 'People' else 'Team',
          ];
          final rects = [
            for (final label in labels)
              tester.getRect(
                find.descendant(
                  of: find.byType(OpenFieldTabBar),
                  matching: find.text(label),
                ),
              ),
          ];
          for (var i = 1; i < rects.length; i++) {
            expect(
              rects[i].left - rects[i - 1].right,
              greaterThanOrEqualTo(2 * OpenFieldTabBar.labelGap - 0.5),
              reason: '${labels[i - 1]} and ${labels[i]}',
            );
          }
          // One size: the same height, and the same scale for each.
          final scales = {
            for (final label in labels)
              tester
                  .widget<Text>(
                    find.descendant(
                      of: find.byType(OpenFieldTabBar),
                      matching: find.text(label),
                    ),
                  )
                  .textScaler,
          };
          expect(scales, hasLength(1));
          expect(
            rects.map((r) => r.height.toStringAsFixed(1)).toSet(),
            hasLength(1),
          );
          // Never bigger than the text size asks.
          final asked = TextScaler.linear(scale);
          expect(
            scales.single!.scale(13),
            lessThanOrEqualTo(asked.scale(13) + 0.01),
          );
        });
      }
    }
  }

  // #155: Messages joined Teams and Profile at the bottom of the
  // top, its whole name, which keeps the bar's size on the narrowest phone
  // and steps down with the others at larger text.
  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets("the top's tab labels are whole and apart at "
          '${width.round()} px with text at ${(scale * 100).round()}%', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpTeam(tester, scheme: TeamScheme.army, size: Size(width, 780));
        await goTo(tester, '/teams');
        const labels = ['Teams', 'Messages', 'Profile'];
        Finder label(String text) => find.descendant(
          of: find.byType(OpenFieldTabBar),
          matching: find.text(text),
        );
        final rects = [for (final l in labels) tester.getRect(label(l))];
        for (var i = 1; i < rects.length; i++) {
          expect(
            rects[i].left - rects[i - 1].right,
            greaterThanOrEqualTo(2 * OpenFieldTabBar.labelGap - 0.5),
            reason: '${labels[i - 1]} and ${labels[i]}',
          );
        }
        final scales = {
          for (final l in labels) tester.widget<Text>(label(l)).textScaler,
        };
        expect(scales, hasLength(1));
        final asked = TextScaler.linear(scale);
        if (scale == 1) {
          // Its usual size, even at 320.
          expect(scales.single!.scale(13), closeTo(asked.scale(13), 0.01));
        } else {
          expect(
            scales.single!.scale(13),
            lessThanOrEqualTo(asked.scale(13) + 0.01),
          );
        }
      });
    }
  }

  testWidgets("the phone's bar says Docs; screen readers hear Documents", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await top(tester, const Size(390, 780), '/g/a/chat');
    expect(
      find.descendant(
        of: find.byType(OpenFieldTabBar),
        matching: find.text('Docs'),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Documents, Tab 3 of 5'), findsOneWidget);
    handle.dispose();
  });

  testWidgets("the rail's labels are whole and one size at 200%", (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await top(tester, const Size(1280, 900), '/g/a/chat');
    final rail = find.byType(OpenFieldRail);
    final scales = {
      for (final label in [
        'Chat',
        'Schedule',
        'Documents',
        'Plays',
        'Team',
        'Teams',
        'Profile',
      ])
        tester
            .widget<Text>(find.descendant(of: rail, matching: find.text(label)))
            .textScaler,
    };
    expect(scales, hasLength(1));
  });

  // A phone on its side is wide enough for the rail (840 px and up) but
  // short: with large text, five tabs are taller than the screen, and the
  // rail scrolls rather than overflows.
  testWidgets('the rail scrolls down to the Team tab on a phone on its side '
      'with text at 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await top(tester, const Size(852, 393), '/g/a/chat');
    final team = find.descendant(
      of: find.byType(OpenFieldRail),
      matching: find.text('Team'),
    );
    await tester.ensureVisible(team);
    await tester.pumpAndSettle();
    await tester.tap(team);
    await tester.pumpAndSettle();
    expect(find.text('TEAM ROSTER'), findsOneWidget);
  });
}
