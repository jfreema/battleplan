// Coaches hear when a player can't go (#197; the owner, 2026-12-18: "what
// i want is for coaches to receive a notification when a player marks "not
// going". only coaches should get this notification.", and "i think it
// should be if they mark not going within the timeframe and not whether
// they changed it"). The server sends it (functions/src/schedule); here
// are the app's two parts: the team's choice of how close to the event an
// answer has to be, in Team admin, and each coach's own switch in
// Notification settings.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/notifications/presentation/notification_labels.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _sam = AuthUser(
  uid: 'sam',
  email: 'sam@example.com',
  emailVerified: true,
);

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

bool _picked(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(_chip(label)).selected;

Future<void> _openTeamAdmin(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/g/a/settings');
  await tester.pumpAndSettle();
}

Future<void> _openNotificationSettings(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first))
      .go('/settings/notifications');
  await tester.pumpAndSettle();
}

Finder _switch() => find.widgetWithText(SwitchListTile, "Players who can't go");

void main() {
  group("Team admin: Can't go alerts (TEAM-5)", () {
    testWidgets('has the four choices with 24 hours picked to start, and an '
        'admin picks another, one field each time', (tester) async {
      final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _sam),
        groupRepo: groups,
        memberships: [testMembership('a', 'sam', role: MemberRole.admin)],
        size: const Size(800, 1600),
      );
      await _openTeamAdmin(tester);
      await tester.ensureVisible(find.text("Can't go alerts"));
      expect(
        find.text(
          "Coaches and admins are notified when a player says Can't go, or "
          "changes Going to Maybe, this close to the event's start; a coach "
          'too, when coaches RSVP. Each of them can turn theirs off in '
          'Notification settings.',
        ),
        findsOneWidget,
      );
      // In the order the team reads them: shortest first, any time last.
      final labels = ['12 hours', '24 hours', '48 hours', 'Any time'];
      final places = [for (final l in labels) tester.getTopLeft(_chip(l))];
      for (var i = 1; i < places.length; i++) {
        final (before, after) = (places[i - 1], places[i]);
        expect(
          after.dy > before.dy ||
              (after.dy == before.dy && after.dx > before.dx),
          isTrue,
          reason: '${labels[i]} comes after ${labels[i - 1]}',
        );
      }
      expect(
        [for (final l in labels) _picked(tester, l)],
        [false, true, false, false],
      );

      await tester.tap(_chip('48 hours'));
      await tester.pumpAndSettle();
      expect(_picked(tester, '48 hours'), isTrue);
      expect(_picked(tester, '24 hours'), isFalse);
      await tester.tap(_chip('Any time'));
      await tester.pumpAndSettle();
      expect(_picked(tester, 'Any time'), isTrue);
      await tester.tap(_chip('12 hours'));
      await tester.pumpAndSettle();
      expect(groups.updates, [
        'notGoingAlertHours 48',
        'notGoingAlertHours 0',
        'notGoingAlertHours 12',
      ]);
      expect(_picked(tester, '12 hours'), isTrue);
    });

    testWidgets("a basic group has no players, so it doesn't have the "
        'setting', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _sam),
        groupRepo: FakeGroupRepository({
          'a': testGroup('a', 'Book club').copyWith(kind: GroupKind.group),
        }),
        memberships: [testMembership('a', 'sam', role: MemberRole.admin)],
        size: const Size(800, 1600),
      );
      await _openTeamAdmin(tester);
      expect(find.text('Notifications for new members'), findsOneWidget);
      expect(find.text("Can't go alerts"), findsNothing);
      expect(_chip('24 hours'), findsNothing);
    });
  });

  group("Notification settings: Players who can't go (NOTIF-4)", () {
    Future<FakeUserRepository> open(
      WidgetTester tester,
      Membership membership, {
      Group? team,
    }) async {
      final users = FakeUserRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _sam),
        groups: {'a': team ?? testGroup('a', 'Thunder')},
        memberships: [membership],
        users: users,
      );
      await _openNotificationSettings(tester);
      return users;
    }

    testWidgets('an admin has the switch, on to start, and turns it off and '
        'on again', (tester) async {
      final users = await open(
        tester,
        testMembership('a', 'sam', role: MemberRole.admin),
      );
      await tester.ensureVisible(_switch());
      expect(tester.widget<SwitchListTile>(_switch()).value, isTrue);
      expect(
        find.text(
          "On teams you coach or manage, when a player says Can't go, or "
          'changes Going to Maybe, close to an event. A coach too, on teams '
          'where coaches RSVP.',
        ),
        findsOneWidget,
      );
      // After the switches everyone has.
      expect(
        tester.getTopLeft(_switch()).dy,
        greaterThan(
          tester
              .getTopLeft(find.widgetWithText(SwitchListTile, 'Documents'))
              .dy,
        ),
      );
      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(users.notificationPrefs, {NotificationPref.playerNotGoing: false});
      expect(tester.widget<SwitchListTile>(_switch()).value, isFalse);
      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(users.notificationPrefs, {NotificationPref.playerNotGoing: true});
    });

    testWidgets('the owner has it', (tester) async {
      await open(tester, testMembership('a', 'sam', role: MemberRole.owner));
      expect(_switch(), findsOneWidget);
    });

    testWidgets('a member the admins made a coach has it', (tester) async {
      await open(tester, testMembership('a', 'sam').copyWith(coach: true));
      expect(_switch(), findsOneWidget);
    });

    testWidgets("a parent or player who isn't a coach doesn't: the alerts "
        "aren't theirs", (tester) async {
      await open(tester, testMembership('a', 'sam'));
      expect(find.widgetWithText(SwitchListTile, 'Documents'), findsOneWidget);
      expect(_switch(), findsNothing);
    });

    testWidgets("an admin of a basic group doesn't: a group has no players", (
      tester,
    ) async {
      await open(
        tester,
        testMembership('a', 'sam', role: MemberRole.owner),
        team: testGroup('a', 'Book club').copyWith(kind: GroupKind.group),
      );
      expect(_switch(), findsNothing);
    });

    testWidgets("an admin whose only team is archived doesn't: nobody "
        'answers there', (tester) async {
      await open(
        tester,
        testMembership('a', 'sam', role: MemberRole.owner),
        team: testGroup('a', 'Thunder').copyWith(archivedAt: DateTime(2026, 6)),
      );
      expect(_switch(), findsNothing);
    });
  });

  test("the switch isn't among everyone's, and has its label and the "
      "center's icon", () {
    expect(
      shownNotificationPrefs,
      isNot(contains(NotificationPref.playerNotGoing)),
    );
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(
      notificationPrefLabel(l10n, NotificationPref.playerNotGoing),
      "Players who can't go",
    );
    expect(notificationIcon(NotifyKind.playerNotGoing), AppIcons.rsvp);
  });

  test('the choices are 12, 24 and 48 hours and any time, and a team that '
      'never picked has 24', () {
    expect(notGoingAlertHourChoices, [12, 24, 48, 0]);
    expect(Limits.notGoingAlertHoursDefault, 24);
    expect(testGroup('a', 'Thunder').notGoingAlertHours, 24);
  });
}
