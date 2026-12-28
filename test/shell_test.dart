// The app shell, design system, and web parity (SPEC §4.2, §5.2, §5.3,
// §5.5, §7.3, §7.5, §7.6, §7.7).
import 'dart:convert';

import 'package:battleplan/app/services/share_plus_sharer.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/haptics.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/back_chevron.dart';
import 'package:battleplan/core/widgets/candy_box.dart';
import 'package:battleplan/core/widgets/team_badge.dart';
import 'package:battleplan/core/widgets/team_switcher_button.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/features/groups/presentation/roster_screen.dart';
import 'package:battleplan/features/groups/presentation/shell_parts.dart';
import 'package:battleplan/features/groups/presentation/team_switcher.dart';
import 'package:battleplan/features/notifications/domain/push_repository.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/presentation/event_card.dart';
import 'package:battleplan/features/schedule/presentation/event_details_screen.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart' as scenes;

/// A team whose logo has a download URL.
class _LogoGroups extends FakeGroupRepository {
  new(super.groups);

  @override
  Future<String?> photoUrl(String path) async => 'https://example.com/$path';
}

/// Deletes fail, as offline.
class _FailingDeletes extends FakeMessageRepository {
  new(super.messages);

  @override
  Future<void> deleteMessage(String messageId) async =>
      throw const Offline('delete');
}

void main() {
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    displayName: 'Coach Lee',
    emailVerified: true,
  );
  const zone = 'America/Chicago';
  const wide = Size(1200, 900);

  /// An event [days] from now, 90 minutes long.
  Event event(
    String id, {
    required int days,
    String title = 'Practice',
    bool rsvpEnabled = true,
    DateTime? canceledAt,
  }) {
    final start = DateTime.now().add(Duration(days: days, hours: 1));
    return Event(
      id: EventId(id),
      groupId: const GroupId('a'),
      type: EventType.practice,
      title: title,
      startAt: start,
      endAt: start.add(const Duration(minutes: 90)),
      timeZone: zone,
      createdBy: 'coach',
      rsvpEnabled: rsvpEnabled,
      canceledAt: canceledAt,
    );
  }

  group('team switcher (SPEC §5.2)', () {
    testWidgets('shows the eyebrow over the name, no logo in the header, '
        'and logos, translated sports and muted labels in the list', (
      tester,
    ) async {
      final groups = {
        'a': testGroup(
          'a',
          'Thunder',
          lastMessageAt: DateTime(2026, 10),
        ).copyWith(photoPath: 'groups/a/avatar/logo.jpg'),
        'b': testGroup('b', 'Lightning', lastMessageAt: DateTime(2026, 9)),
      };
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groupRepo: _LogoGroups(groups),
        memberships: [
          testMembership('a', 'coach'),
          testMembership(
            'b',
            'coach',
          ).copyWith(notificationLevel: NotificationLevel.none),
        ],
      );
      // The header names the tab over the team, in one row, with no logo.
      expect(
        find.descendant(
          of: find.byType(TeamSwitcherButton),
          matching: find.byType(TeamBadge),
        ),
        findsNothing,
      );
      expect(find.text('TEAM CHAT'), findsOneWidget);
      expect(
        tester.getCenter(find.text('TEAM CHAT')).dy,
        lessThan(tester.getCenter(find.text('Thunder')).dy),
      );

      await tester.tap(find.byType(TeamSwitcherButton));
      await tester.pumpAndSettle();
      final list = find.byType(TeamSwitcherList);
      final badges = tester
          .widgetList<TeamBadge>(
            find.descendant(of: list, matching: find.byType(TeamBadge)),
          )
          .toList();
      expect(badges.first.imageUrl, isNotNull);
      expect(badges.last.imageUrl, isNull);
      expect(find.bySemanticsLabel(RegExp('Soccer')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Muted')), findsOneWidget);
    });

    // Thunder and Lightning, with me and someone else on each.
    Future<void> pumpTwoTeams(
      WidgetTester tester, {
      Size size = const Size(400, 1600),
    }) async {
      await pumpApp(
        tester,
        size: size,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup('a', 'Thunder', lastMessageAt: DateTime(2026, 10)),
          'b': testGroup('b', 'Lightning', lastMessageAt: DateTime(2026, 9)),
        },
        memberships: [
          testMembership(
            'a',
            'coach',
            role: MemberRole.owner,
            name: 'Coach Lee',
          ),
          testMembership('a', 'sam', name: 'Sam Rivera'),
          testMembership('b', 'coach', name: 'Coach Lee'),
          testMembership('b', 'zed', name: 'Zed Adams'),
        ],
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/g/a/chat');
      await tester.pumpAndSettle();
    }

    String location(WidgetTester tester) =>
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .routerDelegate
            .currentConfiguration
            .uri
            .toString();

    Future<void> switchTo(WidgetTester tester, String name) async {
      await tester.tap(find.byType(TeamSwitcherButton));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(TeamSwitcherList),
          matching: find.text(name),
        ),
      );
      await tester.pumpAndSettle();
    }

    // A sheet on phones, a dialog on wide screens: both over the whole
    // app, header included.
    for (final (screen, size) in [
      ('a phone', const Size(390, 844)),
      ('a wide screen', wide),
    ]) {
      testWidgets("on $screen, a person's card left open closes when the "
          "team changes, and the other team's roster starts unsearched", (
        tester,
      ) async {
        await pumpTwoTeams(tester, size: size);
        await openTeamTab(tester);
        await tester.enterText(find.byType(TextField), 'Sam');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sam Rivera'));
        await tester.pumpAndSettle();
        expect(find.byType(MemberCard), findsOneWidget);
        // The card covers the header's switcher, so the team changes the
        // way a notification or a link changes it.
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .go('/g/b/team');
        await tester.pumpAndSettle();
        expect(location(tester), '/g/b/team');
        // Thunder's card can't act on Lightning.
        expect(find.byType(MemberCard), findsNothing);
        expect(find.text('Sam Rivera'), findsNothing);
        // Nothing filters Lightning's roster, and the box says so.
        expect(find.text('Zed Adams'), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          '',
        );
      });
    }

    testWidgets('a menu left open in a tab closes when the team changes', (
      tester,
    ) async {
      await pumpTwoTeams(tester, size: const Size(390, 844));
      await openTeamTab(tester);
      // The roster's sort menu, in the Team tab's own navigator.
      await tester.tap(find.byTooltip('Sort players'));
      await tester.pumpAndSettle();
      expect(find.text('By name'), findsOneWidget);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/g/b/team');
      await tester.pumpAndSettle();
      expect(location(tester), '/g/b/team');
      expect(find.text('By name'), findsNothing);
      expect(find.text('Zed Adams'), findsOneWidget);
    });

    testWidgets('a menu left open in a tab I moved away from closes too, '
        "and doesn't slide away over the other team's tab later", (
      tester,
    ) async {
      await pumpTwoTeams(tester, size: const Size(390, 844));
      await openTeamTab(tester);
      await tester.tap(find.byTooltip('Sort players'));
      await tester.pumpAndSettle();
      // The menu covers only the tab, so the tab bar still answers, and
      // the Team tab is hidden with the menu open in it.
      await openTeamTab(tester, label: 'Chat');
      expect(find.text('By name', skipOffstage: false), findsOneWidget);
      await switchTo(tester, 'Lightning');
      expect(location(tester), '/g/b/chat');
      // Gone from the hidden tab, not waiting there half-closed.
      expect(find.text('By name', skipOffstage: false), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byType(OpenFieldTabBar),
          matching: find.text('Team'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(location(tester), '/g/b/team');
      expect(find.text('By name'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Zed Adams'), findsOneWidget);
    });

    testWidgets("a person's card left open closes when a notification opens "
        "another team's page over the tabs, and isn't back on Back", (
      tester,
    ) async {
      await pumpTwoTeams(tester, size: const Size(390, 844));
      await openTeamTab(tester);
      await tester.tap(find.text('Sam Rivera'));
      await tester.pumpAndSettle();
      expect(find.byType(MemberCard), findsOneWidget);
      GoRouter router() =>
          GoRouter.of(tester.element(find.byType(Scaffold).first));
      // A player card on Lightning, a page over the tabs, where a player
      // request's notification goes (its old roster address included).
      router().go('/g/b/roster/players/nobody');
      await tester.pumpAndSettle();
      expect(location(tester), '/g/b/team/players/nobody');
      router().pop();
      await tester.pumpAndSettle();
      expect(location(tester), '/g/b/team');
      // Thunder's card isn't waiting under it.
      expect(find.byType(MemberCard), findsNothing);
      expect(find.text('Zed Adams'), findsOneWidget);
    });

    testWidgets("on a phone, a person's card stops below the header, which "
        'stays in view (#154), and a tap there closes it, so the switcher '
        "can't change the team under it", (tester) async {
      // Short enough that the coach's view of the card is taller than the
      // room under the header.
      await pumpTwoTeams(tester, size: const Size(390, 560));
      await openTeamTab(tester);
      await tester.enterText(find.byType(TextField), 'Sam');
      await tester.pumpAndSettle();
      // The owner's card has Invite, Dues and Ledger (#182), which wrap in
      // the test font, so Sam's row may not be built until the roster
      // scrolls to it.
      await tester.scrollUntilVisible(
        find.text('Sam Rivera'),
        100,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.ensureVisible(find.text('Sam Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sam Rivera'));
      await tester.pumpAndSettle();
      final sheet = tester.getRect(find.byType(BottomSheet));
      final header = tester.getRect(find.byType(TeamSwitcherButton));
      final back = tester.getRect(find.byType(BackChevron).first);
      expect(sheet.top, greaterThanOrEqualTo(header.bottom));
      expect(sheet.top, greaterThanOrEqualTo(back.bottom));
      // As tall as it can be there: right under the header.
      expect(sheet.top - header.bottom, lessThan(40));
      // Its last row is a scroll away.
      await tester.scrollUntilVisible(
        find.text('Remove from team'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(MemberCard),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Remove from team').hitTestable(), findsOneWidget);
      await tester.tapAt(tester.getCenter(find.byType(TeamSwitcherButton)));
      await tester.pumpAndSettle();
      // The tap closes the card instead of opening the switcher.
      expect(find.byType(TeamSwitcherList), findsNothing);
      expect(find.byType(MemberCard), findsNothing);
      expect(location(tester), '/g/a/team');
    });

    testWidgets('after a switch each tab opens on the team I switched to, '
        'and within a team a tab keeps its place', (tester) async {
      await pumpTwoTeams(tester);
      await openTeamTab(tester);
      expect(find.text('Sam Rivera'), findsOneWidget);
      await openTeamTab(tester, label: 'Chat');
      await switchTo(tester, 'Lightning');
      expect(location(tester), '/g/b/chat');
      // Lightning's Team tab, not the Thunder one it was left on.
      await openTeamTab(tester);
      expect(location(tester), '/g/b/team');
      expect(find.text('Zed Adams'), findsOneWidget);
      expect(find.text('Sam Rivera'), findsNothing);
      // Saved plays, then Chat, then Plays again: still Saved plays.
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/b/plays/saved');
      await tester.pumpAndSettle();
      await openTeamTab(tester, label: 'Chat');
      await openTeamTab(tester, label: 'Plays');
      expect(location(tester), '/g/b/plays/saved');
    });

    testWidgets('wide screens get a dropdown panel under the switcher, '
        'for a click and for Ctrl+K', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        size: wide,
      );
      final button = find.widgetWithText(TeamSwitcherButton, 'Thunder');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Your teams'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        tester.getTopLeft(find.byType(TeamSwitcherList)).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(button).dy),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Your teams'), findsNothing);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();
      expect(find.text('Your teams'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      // A click outside closes it.
      await tester.tapAt(const Offset(1150, 850));
      await tester.pumpAndSettle();
      expect(find.text('Your teams'), findsNothing);
    });

    testWidgets('screen readers hear the eyebrow in plain case, then the '
        "switcher; another team's news is the back arrow's, in words (#13)", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        // Both unread, so whichever opens, the other has new messages.
        groups: {
          'a': testGroup('a', 'Thunder', lastMessageAt: DateTime(2026, 10)),
          'b': testGroup('b', 'Lightning', lastMessageAt: DateTime(2026, 9)),
        },
        memberships: [
          testMembership('a', 'coach'),
          testMembership('b', 'coach'),
        ],
      );
      final switcher = tester.getSemantics(find.byType(TeamSwitcherButton));
      expect(switcher, isSemantics(isButton: true, hasTapAction: true));
      expect(
        switcher.label,
        matches(RegExp(r'^Team chat\. Switch team: (Thunder|Lightning)$')),
      );
      // One dot, on the arrow back to Teams, that says what it means.
      expect(
        find.bySemanticsLabel('Back to Teams, news in your other teams'),
        findsOneWidget,
      );
      // The tooltip says the same, on hover and long press.
      expect(
        find.byTooltip('Back to Teams, news in your other teams'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  testWidgets('the Schedule tab shows no count, even with events waiting '
      'for an answer (SPEC §5.3)', (tester) async {
    final events = FakeEventRepository([
      event('e1', days: 1),
      event('e2', days: 3, title: 'vs. Eagles'),
    ]);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groups: {'a': testGroup('a', 'Thunder')},
      memberships: [testMembership('a', 'coach', name: 'Coach Lee')],
      rsvpRepo: FakeRsvpRepository(events),
    );
    expect(
      find.descendant(
        of: find.byType(OpenFieldTabBar),
        matching: find.byType(Badge),
      ),
      findsNothing,
    );
    // The bar's 3 px ink top rule is the bar's own border, drawn under the
    // tabs (#85).
    final bar = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(OpenFieldTabBar),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(bar.shape, isA<Border>());
    expect(bar.borderOnForeground, isFalse);
  });

  // The test font draws every letter 1 em square, so its names are far
  // wider than the bubbly letters'; the steps are the same.
  testWidgets('a long team name takes two lines in the same one-row header, '
      'without the eyebrow (#13)', (tester) async {
    Future<double> rowHeight(String name) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', name)},
        memberships: [testMembership('a', 'coach')],
        size: const Size(360, 780),
      );
      expect(tester.takeException(), isNull);
      return tester.getSize(find.byType(TeamSwitcherButton)).height;
    }

    final short = await rowHeight('Hawks');
    expect(headerEyebrow(tester), 'TEAM CHAT');
    expect(find.text('TEAM CHAT'), findsOneWidget);
    expect(tester.widget<Text>(find.text('Hawks')).maxLines, 1);

    final long = await rowHeight('Blue Jays');
    final name = tester.widget<Text>(find.text('Blue Jays'));
    // Two lines at 21, the first size that holds it on two (#85, #104).
    expect(name.maxLines, 2);
    expect(name.style!.fontSize, 21);
    // It steps aside, and is still read (TeamSwitcherButton's label).
    expect(find.text('TEAM CHAT'), findsNothing);
    expect(headerEyebrow(tester), 'TEAM CHAT');
    // The row keeps its height: one row, the back, the name and the icons.
    expect(long, short);
    final back = tester.getCenter(backToTeams());
    final info = tester.getCenter(find.byTooltip('Team settings'));
    expect((back.dy - info.dy).abs(), lessThan(2));
  });

  group('wide screens (SPEC §5.5)', () {
    testWidgets('whiteboard opens below Documents and keeps the rail visible', (
      tester,
    ) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        size: wide,
      );
      final rail = tester.widget<OpenFieldRail>(find.byType(OpenFieldRail));
      expect(rail.tabs[2].label, 'Documents');
      expect(rail.tabs[3].label, 'Plays');
      expect(rail.tabs[4].label, 'Team');
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();
      expect(find.byType(OpenFieldRail), findsOneWidget);
      expect(
        tester.widget<OpenFieldRail>(find.byType(OpenFieldRail)).selectedIndex,
        3,
      );
      expect(
        find.text("No plays yet. Your coaches' plays will show up here."),
        findsOneWidget,
      );
      await tester.tap(find.text('Documents'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<OpenFieldRail>(find.byType(OpenFieldRail)).selectedIndex,
        2,
      );
    });

    testWidgets('event details open as a dialog over the tabs, and a tap '
        'outside closes it', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach', name: 'Coach Lee')],
        eventRepo: FakeEventRepository([event('e1', days: 2)]),
        size: wide,
      );
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Practice').first);
      await tester.pumpAndSettle();
      expect(find.byType(EventDetailsScreen), findsOneWidget);
      // The rail is still there under the dialog.
      expect(find.byType(OpenFieldRail), findsOneWidget);
      final panel = tester.getRect(find.byType(Scaffold).last);
      expect(panel.width, lessThanOrEqualTo(720));
      await tester.tapAt(const Offset(1190, 10));
      await tester.pumpAndSettle();
      expect(find.byType(EventDetailsScreen), findsNothing);
    });

    testWidgets('Settings opens as a dialog too', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        size: wide,
      );
      await openProfile(tester);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(OpenFieldRail), findsOneWidget);
      expect(
        tester.getRect(find.byType(Scaffold).last).width,
        lessThanOrEqualTo(720),
      );
    });
  });

  group('color schemes (SET-2)', () {
    Color page(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(Scaffold).last))
            .scaffoldBackgroundColor;

    testWidgets('Teams shows my default and the picker changes it', (
      tester,
    ) async {
      final users = FakeUserRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        users: users,
      );
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/teams');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Default color scheme'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // A new account starts on the default, Black (Dark until #85; Noir's
      // look since #151; owner's request 2026-11-10).
      expect(find.text('Black · when a team has none'), findsOneWidget);
      await tester.tap(find.text('Default color scheme'));
      await tester.pumpAndSettle();
      expect(page(tester), SchemeRoles.dark.page);
      // Only the three Boot Camp Mix schemes (#85).
      for (final gone in ['Navy', 'Sky Blue Pop', 'Scoreboard']) {
        expect(find.text(gone), findsNothing);
      }
      // The checked row is only the default until it's tapped: then it's
      // theirs, and stays if the platform's default changes (#142).
      await tester.tap(find.text('Black'));
      await tester.pumpAndSettle();
      expect(users.colorScheme, TeamScheme.dark);
      // Tapped again, it writes nothing more.
      await tester.tap(find.text('Black'));
      await tester.pumpAndSettle();
      expect(users.colorSchemeSaves, 1);
      await tester.tap(find.text('Army green'));
      await tester.pumpAndSettle();
      expect(users.colorScheme, TeamScheme.army);
      expect(page(tester), SchemeRoles.army.page);
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Army green, '))),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      // Teams follows the new default.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(page(tester), SchemeRoles.army.page);
      expect(find.text('Army green · when a team has none'), findsOneWidget);
    });

    testWidgets("a new account starts in the platform's default scheme, "
        'until it picks its own (#142)', (tester) async {
      final users = FakeUserRepository();
      final admin = FakeAdminRepository(
        config: const AppConfig(defaultScheme: TeamScheme.light),
      );
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        users: users,
        admin: admin,
      );
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/teams');
      await tester.pumpAndSettle();
      expect(page(tester), SchemeRoles.light.page);
      await tester.scrollUntilVisible(
        find.text('Default color scheme'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Light · when a team has none'), findsOneWidget);
      // Nothing was saved for them: it's the platform's, not a pick.
      expect(users.colorScheme, isNull);
      // A super admin changes it, and they follow.
      admin.config = const AppConfig(defaultScheme: TeamScheme.army);
      await tester.pumpAndSettle();
      expect(page(tester), SchemeRoles.army.page);
      // Their own pick wins from then on.
      await tester.tap(find.text('Default color scheme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Black'));
      await tester.pumpAndSettle();
      expect(users.colorScheme, TeamScheme.dark);
      admin.config = const AppConfig(defaultScheme: TeamScheme.light);
      await tester.pumpAndSettle();
      expect(page(tester), SchemeRoles.dark.page);
    });

    testWidgets('Team settings → Color scheme saves my pick for the team', (
      tester,
    ) async {
      final members = FakeMemberRepository([testMembership('a', 'coach')]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberRepo: members,
      );
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/g/a/info');
      await tester.pumpAndSettle();
      expect(find.text('Color scheme'), findsOneWidget);
      await tester.tap(find.text('Color scheme'));
      await tester.pumpAndSettle();
      expect(find.textContaining('How Thunder looks for you.'), findsOneWidget);
      // No team default: the first row is my own default, checked.
      expect(
        tester.getSemantics(
          find.bySemanticsLabel(RegExp(r'^Your default \(Black\), ')),
        ),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      await tester.tap(find.text('Your default (Black)'));
      await tester.pumpAndSettle();
      expect(members.calls.where((c) => c.startsWith('scheme')), isEmpty);
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(members.calls, contains('scheme a light'));
      // The team's screens re-theme at once.
      expect(page(tester), SchemeRoles.light.page);
    });

    testWidgets(
      "Color scheme starts on the team's default, and picking it again "
      "takes my pick back (owner's request 2026-11-08)",
      (tester) async {
        final members = FakeMemberRepository([
          testMembership('a', 'coach').copyWith(colorScheme: TeamScheme.dark),
        ]);
        final teams = FakeGroupRepository({
          'a': testGroup('a', 'Thunder').copyWith(colorScheme: TeamScheme.army),
        });
        await pumpApp(
          tester,
          auth: FakeAuthRepository(user: coach),
          groupRepo: teams,
          memberRepo: members,
        );
        await tester.pumpAndSettle();
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .go('/g/a/info');
        await tester.pumpAndSettle();
        // My explicit pick wins over the team's default.
        expect(page(tester), SchemeRoles.dark.page);
        expect(find.text('Black'), findsOneWidget);
        await tester.tap(find.text('Color scheme'));
        await tester.pumpAndSettle();
        expect(find.text('Team default (Army green)'), findsOneWidget);
        expect(
          tester.getSemantics(find.bySemanticsLabel(RegExp('^Black, '))),
          isSemantics(isSelected: true, isButton: true, hasTapAction: true),
        );
        // Team default deletes my pick, and the team's Army green reaches
        // me.
        await tester.tap(find.text('Team default (Army green)'));
        await tester.pumpAndSettle();
        expect(members.calls, contains('scheme a cleared'));
        expect(members.memberships.single.colorScheme, isNull);
        expect(page(tester), SchemeRoles.army.page);
        expect(
          tester.getSemantics(
            find.bySemanticsLabel(RegExp(r'^Team default \(Army green\), ')),
          ),
          isSemantics(isSelected: true, isButton: true, hasTapAction: true),
        );
        // An admin's change reaches me live, with no pick of my own.
        teams.setGroup(
          teams.groups['a']!.copyWith(colorScheme: TeamScheme.light),
        );
        await tester.pumpAndSettle();
        expect(find.text('Team default (Light)'), findsOneWidget);
        expect(page(tester), SchemeRoles.light.page);
        // Picking Army green, even the old default, is a pick of my own: a
        // later change to the team's default leaves it.
        await tester.tap(find.text('Army green'));
        await tester.pumpAndSettle();
        expect(members.calls, contains('scheme a army'));
        teams.setGroup(
          teams.groups['a']!.copyWith(colorScheme: TeamScheme.dark),
        );
        await tester.pumpAndSettle();
        expect(page(tester), SchemeRoles.army.page);
        // Opening the screen or going back never writes one.
        final writes = members.calls.where((c) => c.startsWith('scheme'));
        expect(writes.length, 2);
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Army green'), findsOneWidget);
        expect(members.calls.where((c) => c.startsWith('scheme')).length, 2);
      },
    );

    testWidgets("a group's Color scheme says Group default", (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup(
            'a',
            'Book club',
          ).copyWith(kind: GroupKind.group, colorScheme: TeamScheme.skyblue),
        },
        memberships: [testMembership('a', 'coach')],
      );
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/a/scheme');
      await tester.pumpAndSettle();
      // A stored Sky Blue Pop is drawn, and named, as Sky Blue (#86).
      expect(find.text('Group default (Sky Blue)'), findsOneWidget);
      expect(page(tester), SchemeRoles.sky.page);
    });

    testWidgets('a pick of a scheme that left is drawn and checked as the '
        'closest of the twelve, and never rewritten (#85)', (tester) async {
      // Scoreboard left in #85; it's drawn as Black (Noir's look since #151).
      final members = FakeMemberRepository([
        testMembership(
          'a',
          'coach',
        ).copyWith(colorScheme: TeamScheme.scoreboard),
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberRepo: members,
      );
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/a/scheme');
      await tester.pumpAndSettle();
      expect(page(tester), SchemeRoles.dark.page);
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Black, '))),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      expect(members.calls.where((c) => c.startsWith('scheme')), isEmpty);
      expect(members.memberships.single.colorScheme, TeamScheme.scoreboard);
    });

    testWidgets('a pick of Teal Wave, which left in #105, is drawn, named and '
        "checked as Graphite (Nightfall's look since #151), and never "
        'rewritten', (tester) async {
      final members = FakeMemberRepository([
        testMembership('a', 'coach').copyWith(colorScheme: TeamScheme.tealwave),
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberRepo: members,
      );
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/a/scheme');
      await tester.pumpAndSettle();
      // Graphite: Teal Wave went to it, the closest scheme then (#105),
      // drawn in Nightfall's look since #151.
      expect(page(tester), SchemeRoles.graphite.page);
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Graphite, '))),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      // It isn't offered any more.
      expect(find.textContaining('Teal Wave'), findsNothing);
      expect(members.calls.where((c) => c.startsWith('scheme')), isEmpty);
      expect(members.memberships.single.colorScheme, TeamScheme.tealwave);
    });

    testWidgets('a pick of Tropic Blue, which left in #106, is drawn, named '
        'and checked as Sky Blue, and never rewritten', (tester) async {
      final members = FakeMemberRepository([
        testMembership(
          'a',
          'coach',
        ).copyWith(colorScheme: TeamScheme.tropicblue),
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberRepo: members,
      );
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/a/scheme');
      await tester.pumpAndSettle();
      // Sky Blue, the closest scheme, which keeps Tropic Blue's white
      // panels under navy lettering.
      expect(page(tester), SchemeRoles.sky.page);
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Sky Blue, '))),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      // It isn't offered any more.
      expect(find.textContaining('Tropic Blue'), findsNothing);
      expect(members.calls.where((c) => c.startsWith('scheme')), isEmpty);
      expect(members.memberships.single.colorScheme, TeamScheme.tropicblue);
    });

    testWidgets("Admin settings sets the team's default for everyone", (
      tester,
    ) async {
      final teams = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groupRepo: teams,
        memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
        size: const Size(400, 4000),
      );
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/a/settings');
      await tester.pumpAndSettle();
      // Under Look, saying none is set (System default, #73); its page
      // has the three (#32, #85).
      expect(find.text('System default'), findsOneWidget);
      await tester.tap(find.text('Team color scheme'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(PageTitle, 'Team color scheme'),
        findsOneWidget,
      );
      // System default is checked until one is set.
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^System default, '))),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Army green, '))),
        isSemantics(isSelected: false, isButton: true, hasTapAction: true),
      );
      await tester.tap(find.text('Army green'));
      await tester.pumpAndSettle();
      expect(teams.updates, contains('colorScheme army'));
      expect(teams.groups['a']!.colorScheme, TeamScheme.army);
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Army green, '))),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      // The owner has no pick of their own, so the team re-themes for them.
      expect(page(tester), SchemeRoles.army.page);
      // The checked one writes nothing.
      await tester.tap(find.text('Army green'));
      await tester.pumpAndSettle();
      expect(teams.updates.where((u) => u.startsWith('colorScheme')).length, 1);
    });

    /// Thunder in Light while my default is Army green, on its Chat tab.
    Future<void> pumpLightTeam(
      WidgetTester tester, {
      Size size = const Size(400, 1600),
      FakePushRepository? push,
      List<Override> overrides = const [],
    }) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder'), 'b': testGroup('b', 'Comets')},
        memberships: [
          testMembership('a', 'coach').copyWith(colorScheme: TeamScheme.light),
          testMembership('b', 'coach'),
        ],
        size: size,
        push: push,
        overrides: overrides,
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/g/a/chat');
      await tester.pumpAndSettle();
    }

    TeamScheme schemeOf(WidgetTester tester, Finder finder) =>
        GumdropColors.of(tester.element(finder)).scheme;

    testWidgets('the switcher opens in the team scheme, not my default', (
      tester,
    ) async {
      // A bottom sheet on a phone.
      await pumpLightTeam(tester);
      expect(
        schemeOf(tester, find.byType(TeamSwitcherButton)),
        TeamScheme.light,
      );
      await tester.tap(find.byType(TeamSwitcherButton));
      await tester.pumpAndSettle();
      expect(schemeOf(tester, find.byType(TeamSwitcherList)), TeamScheme.light);
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      expect(find.byType(TeamSwitcherList), findsNothing);

      // The dropdown panel on a wide screen, by a click and by Ctrl+K.
      await pumpLightTeam(tester, size: wide);
      await tester.tap(find.byType(TeamSwitcherButton));
      await tester.pumpAndSettle();
      expect(schemeOf(tester, find.byType(TeamSwitcherList)), TeamScheme.light);
      final panel = tester.widget<Material>(
        find
            .ancestor(
              of: find.byType(TeamSwitcherList),
              matching: find.byType(Material),
            )
            .last,
      );
      expect(panel.color, SchemeRoles.light.card);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(TeamSwitcherList), findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(schemeOf(tester, find.byType(TeamSwitcherList)), TeamScheme.light);
    });

    testWidgets("the status bar's icons follow the scheme on Teams, a team's "
        'tabs, and Profile', (tester) async {
      await pumpLightTeam(tester);
      // Thunder is in Light: dark icons.
      expect(SystemChrome.latestStyle, SystemUiOverlayStyle.dark);
      // Teams and Profile are in my default, Army green: light icons.
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/teams');
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle, SystemUiOverlayStyle.light);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/g/a/chat');
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle, SystemUiOverlayStyle.dark);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/profile');
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle, SystemUiOverlayStyle.light);
    });

    testWidgets("the Chat tab's count and the notification prompt are in the "
        'team scheme', (tester) async {
      await pumpLightTeam(
        tester,
        push: FakePushRepository(permission: PushPermission.notDetermined),
        overrides: [unreadCountProvider.overrideWith((ref, id) async => 3)],
      );
      final badge = tester.widget<Badge>(
        find
            .descendant(
              of: find.byType(OpenFieldTabBar),
              matching: find.byType(Badge),
            )
            .first,
      );
      // The red count draws its own ring and lip, in the team's ink (#85,
      // #98).
      expect(badge.backgroundColor, Colors.transparent);
      final pill = find.descendant(
        of: find.byType(OpenFieldTabBar),
        matching: find.byType(CandyBox),
      );
      expect(
        GumdropColors.of(tester.element(pill.first)).ink,
        SchemeRoles.light.palette.ink,
      );
      expect(
        schemeOf(tester, find.text('Turn on notifications?')),
        TeamScheme.light,
      );
    });
  });

  group('web parity (SPEC §4.2)', () {
    testWidgets('pasted or dropped photos go to the tray above the box, with '
        'a hint while dragging, and send with Send (#26)', (tester) async {
      final repo = FakeMessageRepository();
      final drops = FakePhotoDrops();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
        messageRepo: repo,
        photoDrops: drops,
      );
      drops.drag(on: true);
      await tester.pump();
      await tester.pump();
      expect(
        find.text('Drop photos to add them to your message'),
        findsOneWidget,
      );
      drops
        ..drag(on: false)
        ..drop([
          (bytes: tinyPng, contentType: 'image/png'),
          (bytes: tinyPng, contentType: 'image/png'),
        ]);
      await tester.pumpAndSettle();
      expect(
        find.text('Drop photos to add them to your message'),
        findsNothing,
      );
      expect(repo.photoBatches, isEmpty);
      expect(find.byTooltip('Remove photo 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(repo.photoBatches, [2]);

      // Not while another tab is showing ("Docs" on the bar, #64).
      await tester.tap(find.text('Docs'));
      await tester.pumpAndSettle();
      drops.drop([(bytes: tinyPng, contentType: 'image/png')]);
      await tester.pumpAndSettle();
      expect(repo.photoBatches, [2]);
    });

    test('links copy where the browser has no Web Share', () async {
      const noWebShare = SharePlusSharer(web: true, canWebShareLink: _never);
      expect(
        await noWebShare.shareLink(Uri.parse('https://example.com')),
        isFalse,
      );
    });

    testWidgets('haptics on sends, long-presses, reactions, and RSVPs', (
      tester,
    ) async {
      final felt = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            felt.add('${call.arguments}'.split('.').last);
          }
          return null;
        },
      );
      Haptics.enabled = true;
      addTearDown(() => Haptics.enabled = !kIsWeb);
      final events = FakeEventRepository([event('e1', days: 2)]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup('a', 'Thunder').copyWith(kind: GroupKind.group),
        },
        memberships: [testMembership('a', 'coach')],
        messageRepo: FakeMessageRepository([
          Message(
            id: 'm1',
            groupId: const GroupId('a'),
            authorId: 'sam',
            authorName: 'Sam',
            type: MessageType.text,
            text: 'Field 3 is open',
            createdAt: DateTime(2026, 10, 2),
          ),
        ]),
        eventRepo: events,
      );
      await tester.enterText(find.byType(TextField), 'On my way');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(felt, ['lightImpact']);

      await tester.longPress(find.text('Field 3 is open'));
      await tester.pumpAndSettle();
      expect(felt.last, 'mediumImpact');
      await tester.tap(find.text('👍').first);
      await tester.pumpAndSettle();
      expect(felt.last, 'lightImpact');

      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Practice').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Going').first);
      await tester.pumpAndSettle();
      expect(felt.last, 'selectionClick');
    });
  });

  group('keyboard (SPEC §7.6)', () {
    testWidgets('a focused message opens its menu with Enter or the menu '
        'key', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        messageRepo: FakeMessageRepository([
          Message(
            id: 'm1',
            groupId: const GroupId('a'),
            authorId: 'sam',
            authorName: 'Sam',
            type: MessageType.text,
            text: 'Field 3 is open',
            createdAt: DateTime(2026, 10, 2),
          ),
        ]),
      );
      Future<void> focusMessage() async {
        Focus.of(tester.element(find.text('Field 3 is open'))).requestFocus();
        await tester.pump();
      }

      await focusMessage();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Copy text'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Copy text'), findsNothing);

      await focusMessage();
      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pumpAndSettle();
      expect(find.text('Copy text'), findsOneWidget);
    });
  });

  group('page gutter and ruled lists (SPEC §7.3)', () {
    double left(WidgetTester tester, Finder f) => tester.getTopLeft(f).dx;

    testWidgets('pushed screens start their content level with the title', (
      tester,
    ) async {
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      // Each screen's title, and what starts its body.
      for (final (route, title, first) in [
        ('/settings', 'Settings', find.text('Account')),
        ('/g/a/info', 'Team settings', find.byType(SettingsPanel).first),
        (
          '/g/a/scheme',
          'Color scheme',
          find.textContaining('How Thunder U14 looks for you.'),
        ),
        (
          '/teams/scheme',
          'Default color scheme',
          find.textContaining('How Teams and Profile look for you.'),
        ),
        // Your schedule (SCHED-2): its tabs start on the gutter, the
        // current one's mustard tile (#85).
        (
          '/teams/schedule',
          'Your schedule',
          find
              .ancestor(
                of: find.text('Upcoming'),
                matching: find.byType(CandyBox),
              )
              .first,
        ),
        ('/g/a/settings', 'Admin settings', find.text('Member permissions')),
      ]) {
        await scenes.goTo(tester, route);
        // Straight on the gutter, since nothing is turned (Fresh Coat,
        // #209), but for the title's own outline.
        expect(
          left(tester, find.text(title).last),
          closeTo(20, 3),
          reason: route,
        );
        expect(left(tester, first), closeTo(20, 1), reason: '$route body');
      }
      // The Team tab, under the team's header: its card and the roster's
      // panel on the gutter, and the rows inside the panel's 2 px outline
      // and 8 px inset (#85), not 16 px more.
      await scenes.goTo(tester, '/g/a/team');
      expect(left(tester, find.byType(SettingsPanel).first), 20);
      expect(left(tester, find.byType(PageRows).first), 20);
      final tile = find
          .descendant(
            of: find.byType(PageRows).first,
            matching: find.byType(ListTile),
          )
          .first;
      final lead = find
          .descendant(of: tile, matching: find.byType(Container))
          .first;
      expect(left(tester, lead), 30);
    });

    // #14 step 4: its title is "Notifications" for every team, so the back
    // says whose; it had a plain bar with the chevron alone.
    testWidgets("a team's bell opens the frame, its back naming the team", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(PageTitle, 'Notifications'), findsOneWidget);
      expect(find.bySemanticsLabel('Back, Thunder U14'), findsOneWidget);
      // The chevron where every back's is, the title level with the rows.
      expect(
        tester
            .getCenter(
              find.descendant(
                of: find.byType(BackChevron),
                matching: find.byIcon(AppIcons.chevronLeft),
              ),
            )
            .dx,
        closeTo(28, 2),
      );
      expect(left(tester, find.text('Notifications')), closeTo(20, 1.5));
      handle.dispose();
    });

    test('with nothing under it, a screen goes back up to its team, '
        'Profile, Messages or Teams', () {
      for (final (from, to) in [
        ('/g/a/info', '/g/a/chat'),
        ('/g/a/dues/manage/d1', '/g/a/chat'),
        ('/g/new', '/teams'),
        ('/settings/blocked', '/profile'),
        ('/profile/icon', '/profile'),
        ('/messages/dm1', '/messages'),
        ('/messages/dm1/m/x', '/messages'),
        ('/messages', '/teams'),
        ('/notifications', '/teams'),
        ('/teams/schedule', '/teams'),
        ('/people/sam', '/teams'),
      ]) {
        expect(upFrom(Uri.parse(from)), to, reason: from);
      }
    });

    testWidgets('a screen opened with nothing under it still has a back', (
      tester,
    ) async {
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      // A pushed-screen bar: Team settings, as from a link.
      await scenes.goTo(tester, '/g/a/info');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(OpenFieldTabBar), findsOneWidget);
      expect(headerEyebrow(tester), 'TEAM CHAT');
      // A team tab's own page has only the header's back, to Teams: the
      // Plays tab for a member is Saved plays.
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/g/a/plays');
      await tester.pumpAndSettle();
      expect(headerEyebrow(tester), 'PLAYBOOK');
      expect(backToTeams(), findsOneWidget);
      // A plain app bar: the notification center.
      await scenes.goTo(tester, '/notifications');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Teams'), findsWidgets);
      expect(find.byType(TopLevelBar), findsOneWidget);
      // Messages is a tab of the top (#155): no back, and Android's
      // Back goes to Teams, as on Profile.
      await scenes.goTo(tester, '/messages');
      expect(find.byTooltip('Back'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri.path,
        '/teams',
      );
    });

    // #14 step 1 (owner's go 2026-11-16): these opened with no way back,
    // as from a "reported" notification with the app closed, and Android's
    // Back closed the app.
    testWidgets('the seven pages that were dead ends go up to the team chat', (
      tester,
    ) async {
      for (final (route, title, user) in [
        ('/g/a/reports', 'Reports', scenes.coach),
        ('/g/a/notifications', 'Notifications for this team', scenes.coach),
        ('/g/a/calendar', 'Calendar link', scenes.coach),
        ('/g/a/import', 'Import', scenes.coach),
        ('/g/a/members/add', 'Add people by email', scenes.coach),
        ('/g/a/players/add', 'Add players', scenes.coach),
        ('/g/a/who', 'Who are you here for?', _newcomer),
      ]) {
        await scenes.pumpTeam(tester, scheme: TeamScheme.army, user: user);
        await scenes.goTo(tester, route);
        expect(find.text(title), findsWidgets, reason: route);
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(
          GoRouter.of(tester.element(find.byType(Scaffold).first))
              .state
              .uri
              .path,
          '/g/a/chat',
          reason: route,
        );
        expect(find.byType(OpenFieldTabBar), findsOneWidget, reason: route);
      }
    });

    // #18: a clear way back to Teams.
    testWidgets("Teams and a team's Team tab never share an icon", (
      tester,
    ) async {
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      Finder inBar(IconData icon) => find.descendant(
        of: find.byType(OpenFieldTabBar),
        matching: find.byIcon(icon),
      );
      await scenes.goTo(tester, '/teams');
      expect(AppIcons.teams, isNot(AppIcons.group));
      expect(inBar(AppIcons.teams), findsOneWidget);
      expect(inBar(AppIcons.group), findsNothing);
      await scenes.goTo(tester, '/g/a/chat');
      expect(inBar(AppIcons.group), findsOneWidget);
      expect(inBar(AppIcons.teams), findsNothing);
    });

    testWidgets("on a wide screen a team's rail has Teams and Profile, "
        'which go there and are buttons, not tabs; the arrow says '
        '"Teams"', (tester) async {
      final handle = tester.ensureSemantics();
      String path() =>
          GoRouter.of(tester.element(find.byType(Scaffold).first))
              .state
              .uri
              .path;
      Finder rail(Pattern label) => find.descendant(
        of: find.byType(OpenFieldRail),
        matching: find.bySemanticsLabel(label),
      );
      for (final (label, to) in [
        ('Teams', '/teams'),
        ('Profile', '/profile'),
      ]) {
        await scenes.pumpTeam(
          tester,
          scheme: TeamScheme.army,
          size: scenes.wideSize,
        );
        await scenes.goTo(tester, '/g/a/chat');
        // Plain buttons: no "Tab 6 of 7", no selected state.
        expect(rail(label), findsOneWidget, reason: label);
        expect(rail(RegExp('^$label, Tab')), findsNothing, reason: label);
        await tester.tap(rail(label));
        await tester.pumpAndSettle();
        expect(path(), to);
      }
      await scenes.goTo(tester, '/g/a/chat');
      // "‹ Teams" by the arrow, said once.
      expect(
        find.descendant(
          of: find.byType(BackChevron),
          matching: find.text('Teams'),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Back to Teams'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Teams, Teams')), findsNothing);
      handle.dispose();
    });

    testWidgets('on a phone the arrow stays alone, and still says "Back to '
        'Teams"', (tester) async {
      final handle = tester.ensureSemantics();
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      await scenes.goTo(tester, '/g/a/chat');
      expect(
        find.descendant(
          of: find.byType(BackChevron),
          matching: find.text('Teams'),
        ),
        findsNothing,
      );
      expect(find.byType(OpenFieldRail), findsNothing);
      expect(find.bySemanticsLabel('Back to Teams'), findsOneWidget);
      handle.dispose();
    });

    testWidgets("Android's Back in a team goes to Teams, after closing a "
        "sheet, a page on top or a tab's own page; on Profile it goes to "
        'Teams', (tester) async {
      String path() =>
          GoRouter.of(tester.element(find.byType(Scaffold).first))
              .state
              .uri
              .path;
      Future<void> back() async {
        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();
      }

      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      await scenes.goTo(tester, '/g/a/schedule');
      await back();
      expect(path(), '/teams');

      // A sheet over the team closes first.
      await scenes.goTo(tester, '/g/a/chat');
      showModalBottomSheet<void>(
        context: tester.element(find.byType(Scaffold).last),
        builder: (_) => const Text('A sheet'),
      );
      await tester.pumpAndSettle();
      await back();
      expect(find.text('A sheet'), findsNothing);
      expect(path(), '/g/a/chat');

      // A page on top: back to the team, then out.
      await scenes.pushTo(tester, '/g/a/info');
      await back();
      expect(path(), '/g/a/chat');
      await back();
      expect(path(), '/teams');

      // Saved plays, a tab's own page: back to Plays, which fills a phone
      // (#209), so back to the tab I came from, then out.
      await scenes.goTo(tester, '/g/a/schedule');
      await scenes.goTo(tester, '/g/a/plays/saved');
      await back();
      expect(path(), '/g/a/plays');
      await back();
      expect(path(), '/g/a/schedule');
      await back();
      expect(path(), '/teams');

      // Profile goes to Teams, as Android's bottom bars do.
      await scenes.goTo(tester, '/profile');
      await back();
      expect(path(), '/teams');
    });

    testWidgets("Android's Back goes up too, rather than closing the app, and "
        'leaves a dialog or a page on top alone', (tester) async {
      String path() =>
          GoRouter.of(tester.element(find.byType(Scaffold).first))
              .state
              .uri
              .path;
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      await scenes.goTo(tester, '/g/a/reports');
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(path(), '/g/a/chat');

      // Team settings, from a link, with a dialog open over it: Back
      // closes the dialog and stays.
      await scenes.goTo(tester, '/g/a/info');
      showDialog<void>(
        context: tester.element(find.byType(Scaffold).last),
        builder: (_) => const AlertDialog(content: Text('Hello')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsNothing);
      expect(path(), '/g/a/info');
      // Then up, to the team.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(path(), '/g/a/chat');
    });

    testWidgets("a player card and a person's page name the screen they "
        'came from', (tester) async {
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      await scenes.goTo(tester, '/g/a/team');
      await tester.tap(find.text('Mia Kim'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Back, Team'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back, Team'));
      await tester.pumpAndSettle();
      // A member's card, then their page.
      await tester.ensureVisible(find.text('Sam Rivera').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sam Rivera').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MemberCard),
          matching: find.text('Profile'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Back, Team'), findsOneWidget);
      // Opened from a link, the chevron alone.
      await scenes.goTo(tester, '/g/a/team/players/mia');
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Back, ')), findsNothing);
    });

    testWidgets("Admin settings' switches sit under a page heading, one rule "
        'between rows', (tester) async {
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      await scenes.goTo(tester, '/g/a/settings');
      expect(
        find.widgetWithText(PageHeading, 'Member permissions'),
        findsOneWidget,
      );
      expect(find.widgetWithText(PageHeading, 'Language'), findsOneWidget);
      expect(find.byType(Divider), findsNothing);
      final rows = find.ancestor(
        of: find.text('Members can create events'),
        matching: find.byType(PageRows),
      );
      expect(rows, findsOneWidget);
      expect(left(tester, rows), 20);
    });

    testWidgets('Settings ends in one ruled list, with no double rule', (
      tester,
    ) async {
      await scenes.pumpTeam(tester, scheme: TeamScheme.army);
      await scenes.goTo(tester, '/settings');
      PageRows rowsOf(String text) => tester.widget<PageRows>(
        find.ancestor(of: find.text(text), matching: find.byType(PageRows)),
      );
      expect(
        rowsOf('Sign out of all devices'),
        same(rowsOf('Contact support')),
      );
    });

    testWidgets("Teams' Archived row lines up with Join and Create", (
      tester,
    ) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup('a', 'Thunder'),
          'b': testGroup('b', 'Old team').copyWith(archivedAt: DateTime(2025)),
        },
        memberships: [
          testMembership('a', 'coach'),
          testMembership('b', 'coach'),
        ],
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/teams');
      await tester.pumpAndSettle();
      expect(
        left(tester, find.text('Archived')),
        left(tester, find.text('Join a Team or Group')),
      );
    });

    testWidgets('documents are plain rows between hairlines, not cards', (
      tester,
    ) async {
      await scenes.pumpDocuments(tester, scheme: TeamScheme.army);
      final name = find.text('Fall schedule.pdf');
      expect(
        find.ancestor(of: name, matching: find.byType(SettingsPanel)),
        findsNothing,
      );
      expect(
        find.ancestor(of: name, matching: find.byType(PageListRow)),
        findsOneWidget,
      );
      // Its text is the page's, not a card's.
      final c = GumdropColors.of(tester.element(name));
      expect(c.onCard, isFalse);
    });
  });

  group('design tokens (SPEC §7.3)', () {
    testWidgets('motion is 150 to 250 ms with standard easing, and none when '
        'the system reduces motion', (tester) async {
      late Duration normal;
      late Duration reduced;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            normal = Motion.of(context, Motion.slow);
            return MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Builder(
                builder: (inner) {
                  reduced = Motion.of(inner, Motion.slow);
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      );
      expect(normal, const Duration(milliseconds: 250));
      expect(reduced, Duration.zero);
      expect(Motion.curve, Easing.standard);
      expect(Motion.fast.inMilliseconds, 150);
    });

    testWidgets("Team Shirt's fonts are bundled, with their licenses (#104)", (
      tester,
    ) async {
      final manifest = await rootBundle.loadString('FontManifest.json');
      for (final file in [
        // What's stamped on: tags, stamps, dog tags.
        'assets/fonts/battleplan_stencil/BattleplanStencil-Black.ttf',
        // Names and titles.
        'assets/fonts/lilita_one/LilitaOne-Regular.ttf',
        // The rest, in Lato cut and renamed: to read, bold spans and
        // tabs, and buttons, labels and names.
        'assets/fonts/battleplan_sans/BattleplanSans-Regular.ttf',
        'assets/fonts/battleplan_sans/BattleplanSans-Bold.ttf',
        'assets/fonts/battleplan_sans/BattleplanSans-Black.ttf',
      ]) {
        expect(manifest, contains(file));
      }
      // Open Field's other fonts are gone (#85), Comic Neue (#97), and
      // Nunito (#104).
      for (final gone in ['Fredoka', 'BlackOps', 'Inter', 'Comic', 'Nunito']) {
        expect(manifest, isNot(contains(gone)));
      }
      expect(AppFonts.stencil, 'Battleplan Stencil');
      expect(AppFonts.display, 'Lilita One');
      // Lilita One has one weight: a heavier one would be faked.
      expect(AppFonts.displayWeight, FontWeight.w400);
      expect(AppFonts.label, 'Battleplan Sans');
      expect(AppFonts.body, AppFonts.label);
      expect(AppFonts.reading, FontWeight.w400);
      expect(AppFonts.bold, FontWeight.w700);
      expect(AppFonts.heavy, FontWeight.w900);
      // A letter Lilita One lacks draws in the Black, which is a family of
      // its own so the title's weight (400) can't pick the Regular.
      expect(AppFonts.bubblyFallback, [
        'Battleplan Sans Black',
        'Battleplan Sans',
      ]);
      final families = [
        for (final entry in jsonDecode(manifest) as List<Object?>)
          (entry! as Map<String, Object?>)['family'],
      ];
      expect(
        families,
        containsAll([
          'Battleplan Stencil',
          'Lilita One',
          'Battleplan Sans',
          'Battleplan Sans Black',
          // The icons, the app's own copy (#129).
          'MaterialSymbolsRounded',
        ]),
      );
      // The icon package's fonts are gone with it, Outlined and Sharp too.
      expect(
        families.where((f) => '$f'.contains('material_symbols_icons')),
        isEmpty,
      );
      expect(fontLicenseAssets.keys, [
        'Battleplan Stencil (Big Shoulders Stencil)',
        'Lilita One',
        'Battleplan Sans (Lato)',
        'Material Symbols Rounded',
      ]);
      registerFontLicenses();
      final entries = await LicenseRegistry.licenses.toList();
      for (final family in fontLicenseAssets.keys) {
        final entry = entries.where((e) => e.packages.contains(family));
        expect(entry, hasLength(1), reason: family);
        expect(
          entry.single.paragraphs.map((p) => p.text).join(' '),
          family == 'Material Symbols Rounded'
              ? contains('Apache License')
              : contains('SIL Open Font License'),
          reason: family,
        );
      }
    });

    test('every eyebrow is in capitals, spaces and "·", which the stencil '
        'draws', () {
      // tools/make_fonts.sh draws small letters as capitals; anything
      // outside Latin letters would draw in another font.
      final l10n = lookupAppLocalizations(const Locale('en'));
      final labels = [
        // The header's, on teams and groups (SPEC §5.4.2).
        for (final group in [false, true])
          for (var tab = 0; tab < 5; tab++)
            for (var month = 1; month <= 12; month++)
              HeaderEyebrow.labelFor(
                l10n,
                tab,
                DateTime(2026, month),
                group: group,
              ),
        // The event screen's: the type, and home or away on a game, joined
        // as event_details_screen.dart joins them (§5.4.5).
        for (final type in EventType.values)
          for (final side in [null, l10n.eventHome, l10n.eventAway])
            [typeLabel(l10n, type), ?side].join(' · '),
      ];
      for (final label in labels) {
        expect(
          label.toUpperCase(),
          matches(RegExp(r'^[A-Z ·]+$')),
          reason: label,
        );
      }
    });
  });

  group('writing (SPEC §7.5, §7.7)', () {
    testWidgets('deleting a message says "Delete message", and a failure '
        'says what failed', (tester) async {
      final repo = _FailingDeletes([
        Message(
          id: 'm1',
          groupId: const GroupId('a'),
          authorId: 'coach',
          authorName: 'Coach Lee',
          type: MessageType.text,
          text: 'Wrong field',
          createdAt: DateTime(2026, 10, 2),
        ),
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        messageRepo: repo,
      );
      await tester.longPress(find.text('Wrong field'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete message'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          "Couldn't delete the message. Check your connection and try again.",
        ),
        findsOneWidget,
      );
    });
  });

  group('chat event cards (SPEC §5.4, §7.5)', () {
    testWidgets('answer from the card, which has no count of who is going '
        '(#196)', (tester) async {
      final events = FakeEventRepository([
        event('e1', days: 2).copyWith(
          rsvpCounts: const RsvpCounts(going: 12, maybe: 3, notGoing: 2),
        ),
      ]);
      final rsvps = FakeRsvpRepository(events);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        // A basic group, where each member answers for themselves (TEAM-14).
        groups: {
          'a': testGroup('a', 'Thunder').copyWith(kind: GroupKind.group),
        },
        memberships: [testMembership('a', 'coach', name: 'Coach Lee')],
        messageRepo: FakeMessageRepository([
          Message(
            id: 'm1',
            groupId: const GroupId('a'),
            authorId: 'coach',
            authorName: 'Coach Lee',
            type: MessageType.event,
            text: 'Practice',
            eventId: 'e1',
            createdAt: DateTime(2026, 10, 2),
          ),
        ]),
        rsvpRepo: rsvps,
      );
      // The card is kept short in the chat (#196; the owner, 2026-12-12:
      // "remove the line for who is going when it is posted to chat as
      // well."): the count is on the schedule's cards and the event's page.
      expect(
        find.textContaining(RegExp(r'12/\d+ going'), findRichText: true),
        findsNothing,
      );
      // The card's own Going: Next up at the top of the chat has one too
      // (#43).
      await tester.tap(
        find.descendant(
          of: find.byType(EventCard),
          matching: find.text('Going'),
        ),
      );
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      expect(rsvps.rsvps.single.participantId, 'coach');
    });
  });
}

bool _never(Uri _) => false;

/// Someone on the scene's team who isn't linked to a player (PLAYER-3).
const _newcomer = AuthUser(
  uid: 'newbie',
  email: 'newbie@example.com',
  displayName: 'Nia New',
  emailVerified: true,
);
