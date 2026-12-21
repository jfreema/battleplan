// Special edition themes in a team's own Admin settings (#208, the owner
// 2026-12-21: "once in premium mode, the special edition themes like the
// ugly sweater theme should be handled and applied in the team's admin
// settings."): the Look card's Special edition theme row, on a team whose
// plan has them, and its page, where the team's admins turn one on and off
// for everyone after asking first. Nothing there names a plan.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/groups/presentation/color_scheme_screen.dart';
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

Group _team({TeamPlan plan = TeamPlan.premium, TeamScheme? on}) =>
    testGroup('a', 'Thunder').copyWith(
      plan: plan,
      specialScheme: on,
      specialSchemeSince: on == null ? null : DateTime.utc(2026, 12, 20, 15),
    );

Future<void> _go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await tester.pumpAndSettle();
}

/// Every word on screen, for checking nothing names a plan.
String _words(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join(' | ');

/// [path] for team "a" as [user], with [team].
Future<FakeGroupRepository> _open(
  WidgetTester tester,
  Group team, {
  String path = '/g/a/settings',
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
  await _go(tester, path);
  return groups;
}

Finder _row() => find.byKey(const ValueKey('special-theme-row'));
Finder _choice(String key) => find.byKey(ValueKey('special-theme-$key'));
bool _checked(WidgetTester tester, String key) =>
    tester.widget<SchemeRow>(_choice(key)).selected ?? false;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  test('a team has them by its plan: Premium as the app ships, or as each '
      'plan is set (#205)', () {
    const shipped = Plans();
    expect(_team().hasSpecialSchemes(shipped), isTrue);
    expect(_team(plan: TeamPlan.pro).hasSpecialSchemes(shipped), isFalse);
    expect(_team(plan: TeamPlan.free).hasSpecialSchemes(shipped), isFalse);
    // A basic group takes one as a team does.
    expect(
      _team().copyWith(kind: GroupKind.group).hasSpecialSchemes(shipped),
      isTrue,
    );
    const changed = Plans(
      saved: {
        TeamPlan.pro: PlanSettings(features: {PlanFeature.specialSchemes}),
        TeamPlan.premium: PlanSettings(features: {PlanFeature.pesterMode}),
      },
    );
    expect(_team(plan: TeamPlan.pro).hasSpecialSchemes(changed), isTrue);
    expect(_team().hasSpecialSchemes(changed), isFalse);
  });

  testWidgets("a Premium team's admin turns one on for everyone after "
      'asking, and off again', (tester) async {
    final groups = await _open(tester, _team());
    // In Look, under Team color scheme, off to start.
    await tester.ensureVisible(_row());
    expect(
      find.descendant(of: _row(), matching: find.text('Special edition theme')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _row(), matching: find.text('Off')),
      findsOneWidget,
    );
    expect(_words(tester), isNot(matches(RegExp(r'Premium|Pro\b|plan|tier'))));
    await _tap(tester, _row());

    // Its page: Off, checked, then each special edition.
    expect(find.textContaining('everyone on Thunder sees it'), findsOneWidget);
    expect(_checked(tester, 'off'), isTrue);
    expect(_checked(tester, 'uglysweatergreen'), isFalse);
    expect(find.text('Ugliest Sweater Green'), findsOneWidget);
    expect(
      find.text('Knitted green sweater, red trim, a string of lights'),
      findsOneWidget,
    );
    expect(_words(tester), isNot(matches(RegExp(r'Premium|Pro\b|plan|tier'))));

    // It asks first, and Cancel changes nothing.
    await _tap(tester, _choice('uglysweatergreen'));
    expect(find.text('Turn on Ugliest Sweater Green?'), findsOneWidget);
    expect(
      find.text(
        'Everyone will see Thunder in Ugliest Sweater Green, over its color '
        'scheme and their own pick. Each person can still pick another for '
        'themselves.',
      ),
      findsOneWidget,
    );
    await _tap(tester, find.text('Cancel'));
    expect(groups.updates, isEmpty);

    await _tap(tester, _choice('uglysweatergreen'));
    await _tap(tester, find.text('Turn on'));
    expect(groups.updates, ['specialScheme uglysweatergreen']);
    expect(groups.groups['a']!.specialScheme, TeamScheme.uglysweatergreen);
    expect(
      find.text('Ugliest Sweater Green is on for Thunder.'),
      findsOneWidget,
    );
    expect(_checked(tester, 'uglysweatergreen'), isTrue);
    expect(_checked(tester, 'off'), isFalse);
    // Tapping the one that's on does nothing.
    await _tap(tester, _choice('uglysweatergreen'));
    expect(find.byType(AlertDialog), findsNothing);

    // Off asks too, and puts the team back.
    await _tap(tester, _choice('off'));
    expect(find.text('Turn off Ugliest Sweater Green?'), findsOneWidget);
    expect(
      find.textContaining('Thunder goes back to its own color scheme'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Turn off'));
    expect(groups.updates, [
      'specialScheme uglysweatergreen',
      'specialScheme null',
    ]);
    expect(groups.groups['a']!.specialScheme, isNull);
    expect(
      find.text('Ugliest Sweater Green is off for Thunder.'),
      findsOneWidget,
    );
    expect(_checked(tester, 'off'), isTrue);
  });

  testWidgets("Admin settings' row names the one that's on", (tester) async {
    await _open(tester, _team(on: TeamScheme.uglysweatergreen));
    await tester.ensureVisible(_row());
    expect(
      find.descendant(of: _row(), matching: find.text('Ugliest Sweater Green')),
      findsOneWidget,
    );
  });

  testWidgets('a team on Free or Pro has no row, and no word of why', (
    tester,
  ) async {
    for (final plan in [TeamPlan.free, TeamPlan.pro]) {
      await _open(tester, _team(plan: plan));
      expect(_row(), findsNothing);
      expect(find.text('Special edition theme'), findsNothing);
      expect(
        _words(tester),
        isNot(matches(RegExp(r'Premium|Pro\b|plan|tier|special edition'))),
      );
    }
  });

  testWidgets('a team without them that still has one on can only turn it '
      'off', (tester) async {
    final groups = await _open(
      tester,
      _team(plan: TeamPlan.free, on: TeamScheme.uglysweatergreen),
    );
    await tester.ensureVisible(_row());
    await _tap(tester, _row());
    expect(_checked(tester, 'uglysweatergreen'), isTrue);
    await _tap(tester, _choice('off'));
    await _tap(tester, find.text('Turn off'));
    expect(groups.updates, ['specialScheme null']);
    // Now only Off is offered.
    expect(_choice('uglysweatergreen'), findsNothing);
    expect(_checked(tester, 'off'), isTrue);
  });

  testWidgets('a save that fails says so and leaves it as it was', (
    tester,
  ) async {
    final groups = FakeGroupRepository({'a': _team()})
      ..specialSchemeFailure = const UnknownFailure('failed-precondition');
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: _dana),
      groupRepo: groups,
      memberships: _people(),
      size: const Size(800, 2600),
    );
    await _go(tester, '/g/a/settings/special-theme');
    await _tap(tester, _choice('uglysweatergreen'));
    await _tap(tester, find.text('Turn on'));
    expect(
      find.text("Couldn't save. Check your connection and try again."),
      findsOneWidget,
    );
    expect(groups.groups['a']!.specialScheme, isNull);
    expect(_checked(tester, 'off'), isTrue);
  });

  testWidgets('a super admin who is not on the team turns it on through the '
      "panel's audited op", (tester) async {
    final admin = FakeAdminRepository();
    final groups = await _open(
      tester,
      _team(),
      path: '/g/a/settings/special-theme',
      user: _boss,
      admin: admin,
    );
    await _tap(tester, _choice('uglysweatergreen'));
    await _tap(tester, find.text('Turn on'));
    expect(admin.calls, ['special a uglysweatergreen']);
    expect(groups.updates, isEmpty);
    expect(groups.groups['a']!.specialScheme, TeamScheme.uglysweatergreen);
  });
}
