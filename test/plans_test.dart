// The Super Admin Panel's Plans (#205, the owner 2026-12-21: "add a plans
// page to the super admin panel that lets me adjust limits and features on
// the different plans like free, pro, and premium."): Free, Pro and
// Premium, each with its features and limits, changed on its own page for
// every team on it at once; and the rest of the app following what each
// plan has rather than Premium alone: Pester mode's switch, the special
// edition themes, a team's plan card and its players limit.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/groups/presentation/roster_requests.dart'
    show decisionFailure;
import 'package:battleplan/features/players/presentation/player_dialogs.dart'
    show playerRequestFailure;
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _boss = AuthUser(
  uid: 'boss',
  email: 'boss@example.com',
  displayName: 'Bea Boss',
  emailVerified: true,
  isSuperAdmin: true,
);
const _coach = AuthUser(
  uid: 'coach',
  email: 'coach@example.com',
  emailVerified: true,
);

/// Pro with both features, its own storage and fewer players.
const _richPro = PlanSettings(
  features: {PlanFeature.specialSchemes, PlanFeature.pesterMode},
  storageMb: 1000,
  playersMax: 50,
  rsvpEmailsPerDay: 30,
);

void main() {
  group('what each plan has', () {
    test('as shipped: the features on Premium alone, and the limits every '
        'team had before plans', () {
      const plans = Plans();
      expect(plans.of(TeamPlan.free), const PlanSettings());
      expect(plans.of(TeamPlan.pro).features, isEmpty);
      expect(plans.of(TeamPlan.premium).features, PlanFeature.values.toSet());
      for (final plan in TeamPlan.values) {
        final s = plans.of(plan);
        expect(s.storageMb, isNull);
        expect(s.storageMbOr(300), 300);
        expect(s.playersMax, 200);
        expect(s.rsvpEmailsPerDay, 15);
      }
      expect(plans.withFeature(PlanFeature.pesterMode), [TeamPlan.premium]);
    });

    test('checks its limits before saving, as the server does', () {
      expect(planProblems(const PlanSettings()), isEmpty);
      expect(planProblems(_richPro), isEmpty);
      expect(planProblems(const PlanSettings(storageMb: 0)), {
        PlanProblem.storage,
      });
      expect(planProblems(const PlanSettings(storageMb: 51201)), {
        PlanProblem.storage,
      });
      expect(
        planProblems(const PlanSettings(playersMax: 0, rsvpEmailsPerDay: 101)),
        {PlanProblem.players, PlanProblem.rsvpEmails},
      );
      expect(planProblems(const PlanSettings(playersMax: 201)), {
        PlanProblem.players,
      });
    });
  });

  group('Group follows its plan', () {
    Group team({TeamPlan plan = TeamPlan.free, bool on = false}) =>
        testGroup('a', 'Thunder').copyWith(plan: plan, pesterMode: on);

    test('Pester mode is there on a plan that has it, whichever plan', () {
      const shipped = Plans();
      expect(team().canPester(shipped), isFalse);
      expect(team(plan: TeamPlan.premium).canPester(shipped), isTrue);
      const plans = Plans(saved: {TeamPlan.pro: _richPro});
      expect(team(plan: TeamPlan.pro).canPester(plans), isTrue);
      expect(team(plan: TeamPlan.pro, on: true).pesters(plans), isTrue);
      expect(team(plan: TeamPlan.pro, on: true).pesters(shipped), isFalse);
      // Premium without it has none.
      const bare = Plans(saved: {TeamPlan.premium: PlanSettings()});
      expect(team(plan: TeamPlan.premium, on: true).pesters(bare), isFalse);
      // A basic group never has it.
      expect(
        team(plan: TeamPlan.premium)
            .copyWith(kind: GroupKind.group)
            .canPester(shipped),
        isFalse,
      );
    });

    test("its players limit is its plan's, and a full team is told it", () {
      const plans = Plans(saved: {TeamPlan.pro: _richPro});
      expect(team().playersMax(plans), 200);
      expect(team(plan: TeamPlan.pro).playersMax(plans), 50);
      final l10n = AppLocalizationsEn();
      const full = InvalidInput('too-many-players');
      expect(
        playerRequestFailure(l10n, full, playersMax: 50),
        'A team can have up to 50 players.',
      );
      expect(
        decisionFailure(l10n, full, who: 'Emma', playersMax: 50),
        'A team can have up to 50 players.',
      );
      // Before the team's read, the platform's.
      expect(
        playerRequestFailure(l10n, full),
        'A team can have up to 200 players.',
      );
    });
  });

  group('the Plans page', () {
    /// Opens [path] as [user], with [config] and the teams on each plan.
    Future<FakeAdminRepository> open(
      WidgetTester tester,
      String path, {
      AuthUser user = _boss,
      AppConfig config = const AppConfig(),
      Size size = const Size(1280, 2400),
    }) async {
      final admin = FakeAdminRepository(config: config)
        ..planCountsValue = {
          TeamPlan.free: 12,
          TeamPlan.pro: 1,
          TeamPlan.premium: 3,
        };
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: user),
        admin: admin,
        groupRepo: FakeGroupRepository({'a': testGroup('a', 'Home team')}),
        memberRepo: FakeMemberRepository([
          testMembership('a', user.uid, role: MemberRole.owner),
        ]),
        size: size,
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
      await tester.pumpAndSettle();
      return admin;
    }

    String location(WidgetTester tester) =>
        GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

    testWidgets('lists the three plans with their teams, features and '
        'limits', (tester) async {
      await open(tester, '/admin/plans');
      expect(find.text('Plans'), findsWidgets);
      expect(find.textContaining('Only super admins see plans'), findsOne);
      for (final (plan, teams) in [
        ('free', '12 teams'),
        ('pro', '1 team'),
        ('premium', '3 teams'),
      ]) {
        final card = find.byKey(ValueKey('plan-$plan'));
        expect(card, findsOneWidget);
        expect(find.descendant(of: card, matching: find.text(teams)), findsOne);
      }
      final premium = find.byKey(const ValueKey('plan-premium'));
      expect(
        find.descendant(
          of: premium,
          matching: find.text('Has special edition themes and Pester mode.'),
        ),
        findsOne,
      );
      final free = find.byKey(const ValueKey('plan-free'));
      expect(
        find.descendant(of: free, matching: find.text('No extra features.')),
        findsOne,
      );
      expect(
        find.descendant(
          of: free,
          matching: find.text('Storage: 200 MB a team, the platform default'),
        ),
        findsOne,
      );
      expect(
        find.descendant(
          of: free,
          matching: find.text('Players: up to 200 a team'),
        ),
        findsOne,
      );
      expect(
        find.descendant(
          of: free,
          matching: find.text('RSVP emails: up to 15 a team a day'),
        ),
        findsOne,
      );
      // The section is in the panel's menu, chosen.
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.selectedIndex, AdminSection.plans.index);
      expect(find.byIcon(AppIcons.plans), findsOneWidget);
    });

    testWidgets("Change opens a plan's page, filled from what it has", (
      tester,
    ) async {
      await open(
        tester,
        '/admin/plans',
        config: const AppConfig(plans: Plans(saved: {TeamPlan.pro: _richPro})),
      );
      final pro = find.byKey(const ValueKey('plan-pro'));
      expect(
        find.descendant(
          of: pro,
          matching: find.text('Storage: 1000 MB a team'),
        ),
        findsOne,
      );
      await tester.tap(find.byKey(const ValueKey('plan-change-pro')));
      await tester.pumpAndSettle();
      expect(location(tester), '/admin/plans/pro');
      expect(find.textContaining('1 team is on Pro.'), findsOne);
      for (final f in PlanFeature.values) {
        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(ValueKey('feature-${f.value}')),
              )
              .value,
          isTrue,
        );
      }
      expect(
        tester
            .widget<SwitchListTile>(find.byKey(const Key('storage-default')))
            .value,
        isFalse,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('storage')))
            .controller!
            .text,
        '1000',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('players')))
            .controller!
            .text,
        '50',
      );
    });

    testWidgets('saves what was changed, and the list shows it', (
      tester,
    ) async {
      final admin = await open(tester, '/admin/plans/pro');
      await tester.tap(find.byKey(const ValueKey('feature-pesterMode')));
      await tester.tap(find.byKey(const Key('storage-default')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('storage')), '2000');
      await tester.enterText(find.byKey(const Key('players')), '40');
      await tester.enterText(find.byKey(const Key('rsvpEmails')), '25');
      await tester.tap(find.byKey(const Key('save-plan')));
      await tester.pumpAndSettle();
      // Giving a feature asks nothing.
      expect(find.byType(AlertDialog), findsNothing);
      expect(admin.calls, ['savePlan pro']);
      expect(
        admin.config.plans.of(TeamPlan.pro),
        const PlanSettings(
          features: {PlanFeature.pesterMode},
          storageMb: 2000,
          playersMax: 40,
          rsvpEmailsPerDay: 25,
        ),
      );
      expect(find.textContaining('Saved Pro.'), findsOneWidget);

      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/plans');
      await tester.pumpAndSettle();
      final pro = find.byKey(const ValueKey('plan-pro'));
      expect(
        find.descendant(of: pro, matching: find.text('Has Pester mode.')),
        findsOne,
      );
      expect(
        find.descendant(
          of: pro,
          matching: find.text('Players: up to 40 a team'),
        ),
        findsOne,
      );
    });

    testWidgets('taking a feature away asks first, and says what it did to '
        'the teams', (tester) async {
      final admin = await open(tester, '/admin/plans/premium')
        ..saveResult = (
          turnedOff: {PlanFeature.specialSchemes: 1, PlanFeature.pesterMode: 2},
          storage: 0,
        );
      await tester.tap(find.byKey(const ValueKey('feature-specialSchemes')));
      await tester.tap(find.byKey(const ValueKey('feature-pesterMode')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save-plan')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Take special edition themes and Pester mode away from Premium?',
        ),
        findsOneWidget,
      );
      // Cancel saves nothing.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);

      await tester.tap(find.byKey(const Key('save-plan')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save anyway'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['savePlan premium']);
      expect(admin.config.plans.of(TeamPlan.premium).features, isEmpty);
      expect(
        find.textContaining(
          'Special edition themes turned off for 1 team. '
          'Pester mode turned off for 2 teams.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('says what is out of range and saves nothing; a failure '
        'says so', (tester) async {
      final admin = await open(tester, '/admin/plans/free');
      await tester.enterText(find.byKey(const Key('players')), '0');
      await tester.enterText(find.byKey(const Key('rsvpEmails')), '500');
      await tester.tap(find.byKey(const Key('save-plan')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a whole number from 1 to 200.'), findsOneWidget);
      expect(find.text('Enter a whole number from 1 to 100.'), findsOneWidget);
      expect(admin.calls, isEmpty);

      await tester.enterText(find.byKey(const Key('players')), '100');
      await tester.enterText(find.byKey(const Key('rsvpEmails')), '20');
      admin.failWith = const Offline();
      await tester.tap(find.byKey(const Key('save-plan')));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);
      expect(admin.config.plans.of(TeamPlan.free), const PlanSettings());
    });

    testWidgets('an address for a plan that does not exist goes to Plans', (
      tester,
    ) async {
      await open(tester, '/admin/plans/gold');
      expect(location(tester), '/admin/plans');
    });

    testWidgets('a coach is kept out', (tester) async {
      await open(tester, '/admin/plans', user: _coach);
      expect(location(tester), isNot(startsWith('/admin')));
    });

    testWidgets("a team's Plan card shows each plan as it is now, and a move "
        'says what it changes for the team', (tester) async {
      final groups = FakeGroupRepository({
        'a': testGroup('a', 'Home team'),
        't1': testGroup('t1', 'Thunder'),
      });
      final admin = FakeAdminRepository(
        config: const AppConfig(plans: Plans(saved: {TeamPlan.pro: _richPro})),
        teams: [
          AdminTeamRow(
            id: const GroupId('t1'),
            name: 'Thunder',
            sport: Sport.soccer,
            ownerName: 'Olive Owner',
            createdAt: DateTime(2026, 12),
          ),
        ],
      )..groups = groups;
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _boss),
        admin: admin,
        groupRepo: groups,
        memberRepo: FakeMemberRepository([
          testMembership('a', _boss.uid, role: MemberRole.owner),
        ]),
        size: const Size(1280, 2400),
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/teams/t1');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('plan-summary-pro')), findsOneWidget);
      expect(
        find.text(
          'Pro: special edition themes and Pester mode; up to 50 players and '
          '30 RSVP emails a day; 1000 MB of storage.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('plan-pro')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(
            'You can then turn a special edition theme on for it. Its admins '
            'get a Pester mode switch in Admin settings. Its storage limit '
            'becomes 1000 MB. It can have up to 50 players. Nobody on the '
            'team is told.',
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      // Change what plans have opens Plans.
      await tester.ensureVisible(find.text('Change what plans have'));
      await tester.tap(find.text('Change what plans have'));
      await tester.pumpAndSettle();
      expect(location(tester), '/admin/plans');
    });

    testWidgets("fits a phone at the owner's text size", (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, '/admin/plans', size: const Size(402, 874));
      expect(tester.takeException(), isNull);
      await open(tester, '/admin/plans/premium', size: const Size(402, 874));
      expect(tester.takeException(), isNull);
      // The page builds what's on screen, so it's scrolled to Save.
      await tester.scrollUntilVisible(
        find.byKey(const Key('save-plan')),
        200,
        scrollable: find
            .ancestor(
              of: find.byType(SwitchListTile).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
