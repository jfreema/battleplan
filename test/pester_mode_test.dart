// Plans and Pester mode (#201, #202, the owner 2026-12-20: "I want tiers of
// plans that are assigned to teams ... I dont want any mention of there
// being tiers anywhere in the public facing site or to anyone that isn't a
// super admin. Free is what it is right now. Pro is next level, and then
// Premium is the highest level ... When a team is a premium tier team they
// get the option to enable 'Pester mode' which means it sends daily
// emails, notifications and chat reminders to those who havent RSVP'd
// daily when a certain threshold of number of days from the event happens.
// also, it sends hourly pushes within a certain threshold of hours before
// an event."): the Super Admin Panel's Plan card on a team's page, and
// Pester mode's switch and times in Admin settings, which only a team on
// Premium has and which never name a plan.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _dana = AuthUser(
  uid: 'dana',
  email: 'dana@example.com',
  emailVerified: true,
);
const _boss = AuthUser(
  uid: 'boss',
  email: 'boss@example.com',
  displayName: 'Bea Boss',
  emailVerified: true,
  isSuperAdmin: true,
);

List<Membership> _people() => [
  testMembership('a', 'pat', role: MemberRole.owner, name: 'Pat Owner'),
  testMembership('a', 'dana', role: MemberRole.admin, name: 'Dana Kim'),
  testMembership('a', 'sam', name: 'Sam Rivera'),
];

Group _team({TeamPlan plan = TeamPlan.premium, bool on = false}) =>
    testGroup('a', 'Thunder').copyWith(plan: plan, pesterMode: on);

Future<void> _go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await tester.pumpAndSettle();
}

Finder _switch() => find.widgetWithText(SwitchListTile, 'Pester mode');

/// Every word on screen, for checking nothing names a plan.
String _words(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join(' | ');

/// Admin settings for team "a" as [user], with [team].
Future<FakeGroupRepository> _settings(
  WidgetTester tester,
  Group team, {
  AuthUser user = _dana,
  FakeAdminRepository? admin,
}) async {
  final groups = FakeGroupRepository({'a': team});
  admin?.groups = groups;
  await pumpApp(
    tester,
    auth: FakeAuthRepository(user: user),
    groupRepo: groups,
    admin: admin,
    memberships: _people(),
    size: const Size(800, 2600),
  );
  await _go(tester, '/g/a/settings');
  return groups;
}

void main() {
  test('the times the help texts name are the ones the server uses', () {
    // pesterDailyHelp says the event's time of day, else 8 AM, 8 PM, or
    // 9 AM for an all-day event (#207), and pesterHourlyHelp "between 9 PM
    // and 8 AM"; the server reads the same limits.
    expect(Limits.pesterDailyHour, 9);
    expect(Limits.pesterFromHour, 8);
    expect(Limits.pesterUntilHour, 21);
    final l10n = AppLocalizationsEn();
    expect(
      l10n.pesterDailyHelp,
      contains(
        'at the time of day the event starts: 8 AM for one that starts '
        'earlier, 8 PM for one that starts later, and 9 AM for an all-day '
        'event',
      ),
    );
    expect(l10n.pesterHourlyHelp, contains('a notification and an email'));
    expect(l10n.pesterHourlyHelp, contains('between 9 PM and 8 AM'));
    expect(pesterDayChoices, [1, 2, 3, 5, 7]);
    // Up to 24 hours (#207).
    expect(pesterHourChoices, [1, 2, 3, 4, 6, 8, 12, 24]);
    expect(pesterDayChoices, contains(Limits.pesterDaysDefault));
    expect(pesterHourChoices, contains(Limits.pesterHoursDefault));
  });

  test('a team starts on Free with Pester mode off, at 3 days and 3 hours, '
      'and only a team with players whose plan has it has it', () {
    const shipped = Plans();
    final g = testGroup('a', 'Thunder');
    expect(g.plan, TeamPlan.free);
    expect(g.pesterMode, isFalse);
    expect((g.pesterDays, g.pesterHours), (3, 3));
    expect(g.canPester(shipped), isFalse);
    expect(_team().canPester(shipped), isTrue);
    expect(_team().pesters(shipped), isFalse);
    expect(_team(on: true).pesters(shipped), isTrue);
    expect(_team(plan: TeamPlan.pro, on: true).pesters(shipped), isFalse);
    expect(
      _team(on: true).copyWith(kind: GroupKind.group).pesters(shipped),
      isFalse,
    );
    // As each plan has it (#205): Pro given it, Premium without.
    const changed = Plans(
      saved: {
        TeamPlan.pro: PlanSettings(features: {PlanFeature.pesterMode}),
        TeamPlan.premium: PlanSettings(),
      },
    );
    expect(_team(plan: TeamPlan.pro, on: true).pesters(changed), isTrue);
    expect(_team(on: true).pesters(changed), isFalse);
    expect(_team().canPester(changed), isFalse);
  });

  group('Admin settings: Pester mode (TEAM-5)', () {
    testWidgets('a team on Premium has it under RSVPs, off to start, and '
        'nothing names a plan', (tester) async {
      await _settings(tester, _team());
      await tester.ensureVisible(_switch());
      expect(tester.widget<SwitchListTile>(_switch()).value, isFalse);
      expect(
        find.textContaining("Keeps reminding everyone who hasn't RSVP'd"),
        findsOneWidget,
      );
      // Under Coaches RSVP too, in the same card.
      double y(Finder f) => tester.getTopLeft(f).dy;
      expect(
        y(_switch()),
        greaterThan(y(find.widgetWithText(SwitchListTile, 'Coaches RSVP too'))),
      );
      // Its times show only once it's on.
      expect(find.text('Pester mode: daily reminders'), findsNothing);
      expect(find.byKey(const ValueKey('pester-days-3')), findsNothing);
      expect(
        _words(tester),
        isNot(matches(RegExp(r'Premium|Pro\b|plan|tier'))),
      );
    });

    testWidgets('an admin turns it on, picks the days and hours, and turns '
        'it off, one field each time', (tester) async {
      final groups = await _settings(tester, _team());
      await tester.ensureVisible(_switch());
      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(_switch()).value, isTrue);
      expect(find.text('Pester mode: daily reminders'), findsOneWidget);
      expect(find.text('Pester mode: hourly reminders'), findsOneWidget);
      expect(
        find.textContaining('at the time of day the event starts'),
        findsOneWidget,
      );
      expect(find.textContaining('between 9 PM and 8 AM'), findsOneWidget);
      // 3 days and 3 hours to start.
      ChoiceChip chip(String key) =>
          tester.widget<ChoiceChip>(find.byKey(ValueKey(key)));
      expect(chip('pester-days-3').selected, isTrue);
      expect(chip('pester-hours-3').selected, isTrue);
      // Named for people (reminder times elsewhere on the page say "1 day
      // before" too).
      String label(String key) => (chip(key).label as Text).data!;
      expect(label('pester-days-1'), '1 day before');
      expect(label('pester-days-7'), '7 days before');
      expect(label('pester-hours-1'), '1 hour before');
      expect(label('pester-hours-6'), '6 hours before');
      expect(label('pester-hours-24'), '24 hours before');

      await tester.ensureVisible(find.byKey(const ValueKey('pester-days-5')));
      await tester.tap(find.byKey(const ValueKey('pester-days-5')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('pester-hours-24')));
      await tester.tap(find.byKey(const ValueKey('pester-hours-24')));
      await tester.pumpAndSettle();
      expect(chip('pester-days-5').selected, isTrue);
      expect(chip('pester-hours-24').selected, isTrue);
      expect(groups.groups['a']!.pesterDays, 5);
      expect(groups.groups['a']!.pesterHours, 24);

      await tester.ensureVisible(_switch());
      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(find.text('Pester mode: daily reminders'), findsNothing);
      expect(groups.updates, [
        'pesterMode true',
        'pesterDays 5',
        'pesterHours 24',
        'pesterMode false',
      ]);
      // Its times are kept for next time.
      expect(groups.groups['a']!.pesterDays, 5);
    });

    testWidgets('a team on Free or Pro has no switch, and no word of why', (
      tester,
    ) async {
      for (final plan in [TeamPlan.free, TeamPlan.pro]) {
        await _settings(tester, _team(plan: plan, on: true));
        expect(find.text('RSVPs'), findsOneWidget);
        expect(_switch(), findsNothing);
        expect(find.text('Pester mode: daily reminders'), findsNothing);
        expect(_words(tester), isNot(contains('Pester')));
        expect(
          _words(tester),
          isNot(matches(RegExp(r'Premium|Pro\b|plan|tier'))),
        );
      }
    });

    testWidgets('follows what each plan has (#205): Pro given it has the '
        'switch, Premium without it has none', (tester) async {
      const changed = AppConfig(
        plans: Plans(
          saved: {
            TeamPlan.pro: PlanSettings(features: {PlanFeature.pesterMode}),
            TeamPlan.premium: PlanSettings(),
          },
        ),
      );
      await _settings(
        tester,
        _team(plan: TeamPlan.pro),
        admin: FakeAdminRepository(config: changed),
      );
      expect(_switch(), findsOneWidget);
      await _settings(
        tester,
        _team(on: true),
        admin: FakeAdminRepository(config: changed),
      );
      expect(find.text('RSVPs'), findsOneWidget);
      expect(_switch(), findsNothing);
      expect(find.text('Pester mode: daily reminders'), findsNothing);
    });

    testWidgets('a basic group has none, on Premium too', (tester) async {
      await _settings(tester, _team(on: true).copyWith(kind: GroupKind.group));
      expect(find.text('Member permissions'), findsOneWidget);
      expect(_switch(), findsNothing);
    });

    testWidgets('a save that fails says so and leaves it as it was', (
      tester,
    ) async {
      final groups = FakeGroupRepository({'a': _team()})
        ..pesterFailure = const PermissionDenied();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _dana),
        groupRepo: groups,
        memberships: _people(),
        size: const Size(800, 2600),
      );
      await _go(tester, '/g/a/settings');
      await tester.ensureVisible(_switch());
      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(groups.groups['a']!.pesterMode, isFalse);
      expect(tester.widget<SwitchListTile>(_switch()).value, isFalse);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('a super admin who is not on the team saves through the '
        'audited admin call', (tester) async {
      final admin = FakeAdminRepository();
      await _settings(tester, _team(), user: _boss, admin: admin);
      await tester.ensureVisible(_switch());
      await tester.tap(_switch());
      await tester.pumpAndSettle();
      expect(admin.calls, ['team a pesterMode=true']);
    });
  });

  group('the Super Admin Panel: Plan (ADMIN-16)', () {
    AdminTeamRow row({TeamPlan plan = TeamPlan.free}) => AdminTeamRow(
      id: const GroupId('t1'),
      name: 'Thunder',
      sport: Sport.soccer,
      ownerName: 'Olive Owner',
      createdAt: DateTime(2026, 12),
      plan: plan,
    );

    Future<(FakeAdminRepository, FakeGroupRepository)> open(
      WidgetTester tester,
      Group team, {
      AuthUser user = _boss,
    }) async {
      final groups = FakeGroupRepository({
        'a': testGroup('a', 'Home team'),
        't1': team,
      });
      final admin = FakeAdminRepository(teams: [row(plan: team.plan)])
        ..groups = groups;
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: user),
        admin: admin,
        groupRepo: groups,
        memberRepo: FakeMemberRepository([
          testMembership('a', user.uid, role: MemberRole.owner),
        ]),
        size: const Size(1280, 2400),
      );
      await _go(tester, '/admin/teams/t1');
      return (admin, groups);
    }

    ChoiceChip chip(WidgetTester tester, TeamPlan plan) =>
        tester.widget<ChoiceChip>(find.byKey(ValueKey('plan-${plan.value}')));

    testWidgets("a team's page shows its plan, Free to start, with what "
        'each has, above the special edition card', (tester) async {
      await open(tester, testGroup('t1', 'Thunder'));
      expect(find.text('Plan'), findsOneWidget);
      expect(find.textContaining('Only super admins see plans'), findsOne);
      expect(chip(tester, TeamPlan.free).selected, isTrue);
      expect(chip(tester, TeamPlan.pro).selected, isFalse);
      expect(chip(tester, TeamPlan.premium).selected, isFalse);
      // What each has now (#205), as it ships.
      expect(
        find.text(
          'Free: no extra features; up to 200 players and 15 RSVP emails a '
          'day; 200 MB of storage.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Premium: special edition themes and Pester mode; ',
        ),
        findsOne,
      );
      expect(find.text('Change what plans have'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Plan')).dy,
        lessThan(tester.getTopLeft(find.text('Special edition theme')).dy),
      );
    });

    testWidgets('puts a team on Premium after asking, and the special '
        'edition buttons appear', (tester) async {
      final (admin, groups) = await open(tester, testGroup('t1', 'Thunder'));
      expect(find.text('Turn on Ugliest Sweater Green'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('plan-premium')));
      await tester.pumpAndSettle();
      expect(find.text('Put Thunder on Premium?'), findsOneWidget);
      expect(find.textContaining('Pester mode switch'), findsOneWidget);
      expect(find.textContaining('Nobody on the team is told.'), findsOne);
      expect(admin.calls, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Put on Premium'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['plan t1 premium']);
      expect(find.text('Thunder is on Premium.'), findsOneWidget);
      expect(groups.groups['t1']!.plan, TeamPlan.premium);
      expect(chip(tester, TeamPlan.premium).selected, isTrue);
      expect(find.text('Turn on Ugliest Sweater Green'), findsOneWidget);
    });

    testWidgets('leaving Premium says what turns off, and turns off the '
        'special edition and Pester mode', (tester) async {
      final (admin, groups) = await open(
        tester,
        testGroup('t1', 'Thunder').copyWith(
          plan: TeamPlan.premium,
          pesterMode: true,
          specialScheme: TeamScheme.uglysweatergreen,
          specialSchemeSince: DateTime(2026, 12, 20),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('plan-pro')));
      await tester.pumpAndSettle();
      expect(find.text('Put Thunder on Pro?'), findsOneWidget);
      expect(
        find.textContaining(
          "The special edition theme that's on turns off, so the team goes "
          'back to its own colors. Pester mode turns off; its days and hours '
          'are kept. Nobody on the team is told.',
        ),
        findsOne,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Put on Pro'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['plan t1 pro']);
      final t = groups.groups['t1']!;
      expect(t.plan, TeamPlan.pro);
      expect(t.specialScheme, isNull);
      expect(t.pesterMode, isFalse);
      expect(
        find.textContaining("Its plan, Pro, doesn't have special edition"),
        findsOneWidget,
      );
    });

    testWidgets('Free to Pro says only that nobody is told; Cancel and the '
        'plan it is on change nothing; a failure says so', (tester) async {
      final (admin, groups) = await open(tester, testGroup('t1', 'Thunder'));
      await tester.tap(find.byKey(const ValueKey('plan-free')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.byKey(const ValueKey('plan-pro')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Nobody on the team is told.'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);

      admin.failWith = const Offline();
      await tester.tap(find.byKey(const ValueKey('plan-pro')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Put on Pro'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);
      expect(groups.groups['t1']!.plan, TeamPlan.free);
      expect(chip(tester, TeamPlan.free).selected, isTrue);
    });
  });
}
