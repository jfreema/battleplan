// Hide past event reminders in Team admin (#190; the owner, 2026-12-12:
// "Make the hide past reminders a feature that can be turned on or off in
// the team settings. by default it should be on but if a team admin wants
// to turn it off and keep old reminders in the chat they can.", and
// "should be called "Hide Past Event Reminders" or something like that in
// the team settings."). On, a reminder card in the chat hides itself a
// day after its event ends; off keeps every reminder in the chat.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

void main() {
  // Pat owns Thunder; Sam is an admin.
  List<Membership> people() => [
    testMembership('a', 'pat', role: MemberRole.owner, name: 'Pat Owner'),
    testMembership('a', 'sam', role: MemberRole.admin, name: 'Sam Rivera'),
  ];

  Finder hide() =>
      find.widgetWithText(SwitchListTile, 'Hide past event reminders');

  testWidgets('Team admin has it under Chat, on to start, and an admin turns '
      'it off and on again, one field each time', (tester) async {
    final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
    await pumpApp(
      tester,
      auth: FakeAuthRepository(
        user: const AuthUser(
          uid: 'sam',
          email: 'sam@example.com',
          emailVerified: true,
        ),
      ),
      groupRepo: groups,
      memberships: people(),
      size: const Size(800, 1600),
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go('/g/a/settings');
    await tester.pumpAndSettle();
    await tester.ensureVisible(hide());
    expect(find.text('Chat'), findsWidgets);
    expect(tester.widget<SwitchListTile>(hide()).value, isTrue);
    expect(
      find.text(
        'Reminders posted in the chat hide themselves a day after their '
        'event ends; admins still see them. Off keeps every reminder in the '
        'chat.',
      ),
      findsOneWidget,
    );
    await tester.tap(hide());
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(hide()).value, isFalse);
    await tester.tap(hide());
    await tester.pumpAndSettle();
    expect(groups.updates, [
      'hidePastReminders false',
      'hidePastReminders true',
    ]);
    expect(tester.widget<SwitchListTile>(hide()).value, isTrue);
  });
}
