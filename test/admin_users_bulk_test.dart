// The Super Admin Panel's checkboxes and actions on many people at once
// (ADMIN-4; the owner, 2026-12-21: "add checkboxes next to usernames in the
// super admin users page. similar to how it was done for teams."): Disable,
// Enable, Add tag, Remove tag, Copy emails and Delete, as the teams list's
// bar has (#203), with your own account left out of Disable and Delete.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_grid.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

void main() {
  const boss = AuthUser(
    uid: 'boss',
    email: 'boss@example.com',
    displayName: 'Bea Boss',
    emailVerified: true,
    isSuperAdmin: true,
  );
  const wide = Size(1400, 1000);
  const phone = Size(402, 874);
  final now = DateTime.now();

  AdminUserRow person(
    String uid,
    String name, {
    String? email,
    bool noEmail = false,
    UserStatus status = UserStatus.active,
    bool superAdmin = false,
    int ageDays = 1,
    List<String> tags = const [],
  }) => AdminUserRow(
    uid: UserId(uid),
    displayName: name,
    email: noEmail ? null : email ?? '$uid@example.com',
    status: status,
    superAdmin: superAdmin,
    createdAt: now.subtract(Duration(days: ageDays)),
    tags: tags,
  );

  /// You (Bea, the oldest), Sam (tagged coach), Ann (added, not joined
  /// yet) and Dan (disabled, the newest).
  FakeAdminRepository people() => FakeAdminRepository(
    users: [
      person('boss', 'Bea Boss', superAdmin: true, ageDays: 40),
      person('sam', 'Sam Rivera', ageDays: 9, tags: ['coach']),
      person('ann', 'Ann Added', status: UserStatus.provisioned, ageDays: 3),
      person('dan', 'Dan Disabled', status: UserStatus.disabled),
    ],
  );

  Future<void> open(
    WidgetTester tester, {
    required FakeAdminRepository admin,
    Size size = wide,
  }) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: boss),
      admin: admin,
      groups: {'a': testGroup('a', 'Home team')},
      memberships: [testMembership('a', 'boss', role: MemberRole.owner)],
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin/users');
    await tester.pumpAndSettle();
  }

  /// A person's checkbox in the list, by their name.
  Finder box(String name) => find.byWidgetPredicate(
    (w) => w is Checkbox && w.semanticLabel == 'Select $name',
  );

  Future<void> check(WidgetTester tester, String name) async {
    await tester.tap(box(name));
    await tester.pump();
  }

  Future<void> bulk(WidgetTester tester, String button) async {
    await tester.tap(find.widgetWithText(OutlinedButton, button));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester, String button) async {
    await tester.tap(find.widgetWithText(FilledButton, button));
    await tester.pumpAndSettle();
  }

  Future<void> typeDelete(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      text,
    );
    await tester.pump();
  }

  testWidgets('disables the people checked, asking first, leaving out those '
      'already disabled, and enables them again', (tester) async {
    final admin = people();
    await open(tester, admin: admin);
    // Nothing checked: Select all, and none of the actions.
    expect(find.text('Select all'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Disable'), findsNothing);

    await check(tester, 'Sam Rivera');
    await check(tester, 'Ann Added');
    await check(tester, 'Dan Disabled');
    expect(find.text('3 selected'), findsOneWidget);
    await bulk(tester, 'Disable');
    // Dan is disabled already, so it's two.
    expect(find.text('Disable 2 accounts?'), findsOneWidget);
    expect(
      find.textContaining("They're signed out everywhere"),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(admin.calls, isEmpty);
    expect(find.text('3 selected'), findsOneWidget);

    await bulk(tester, 'Disable');
    await confirm(tester, 'Disable');
    expect(admin.calls, ['disable sam true', 'disable ann true']);
    expect(find.text('2 accounts disabled.'), findsOneWidget);
    // The checks are cleared, and the list read again shows them disabled.
    expect(find.textContaining('selected'), findsNothing);
    expect(
      admin.users.where((u) => u.status == UserStatus.disabled),
      hasLength(3),
    );

    // Enable takes only those disabled: Sam, not you.
    await check(tester, 'Sam Rivera');
    await check(tester, 'Bea Boss');
    await bulk(tester, 'Enable');
    expect(find.text('Enable 1 account?'), findsOneWidget);
    await confirm(tester, 'Enable');
    expect(admin.calls.last, 'disable sam false');
    expect(find.text('1 account enabled.'), findsOneWidget);
  });

  testWidgets('says when there is nobody for Disable or Enable to change', (
    tester,
  ) async {
    final admin = people();
    await open(tester, admin: admin);
    await check(tester, 'Dan Disabled');
    await bulk(tester, 'Disable');
    expect(find.text("They're all disabled already."), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await check(tester, 'Dan Disabled');

    await check(tester, 'Sam Rivera');
    await bulk(tester, 'Enable');
    expect(find.text('None of them are disabled.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(admin.calls, isEmpty);
  });

  testWidgets('Select all checks everyone, a search or filter clears the '
      'checks, and a new sort keeps them', (tester) async {
    await open(tester, admin: people());
    final all = find.byWidgetPredicate(
      (w) => w is Checkbox && w.semanticLabel == 'Select all',
    );
    expect(tester.widget<Checkbox>(all).value, isFalse);
    await check(tester, 'Sam Rivera');
    // Some checked: the heading's box is neither.
    expect(tester.widget<Checkbox>(all).value, isNull);
    await tester.tap(find.widgetWithText(TextButton, 'Select all'));
    await tester.pump();
    expect(find.text('4 selected'), findsOneWidget);
    expect(tester.widget<Checkbox>(all).value, isTrue);
    // With all checked it reads Clear.
    await tester.tap(find.widgetWithText(TextButton, 'Clear'));
    await tester.pump();
    expect(find.textContaining('selected'), findsNothing);
    // The heading's box checks them all too.
    await tester.tap(all);
    await tester.pump();
    expect(find.text('4 selected'), findsOneWidget);
    await tester.tap(all);
    await tester.pump();
    expect(find.textContaining('selected'), findsNothing);

    await check(tester, 'Sam Rivera');
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Active'));
    await tester.pumpAndSettle();
    expect(find.textContaining('selected'), findsNothing);
    await check(tester, 'Sam Rivera');
    await tester.enterText(find.byType(TextField), 'sam');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.textContaining('selected'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds a tag to the people checked, and takes one off', (
    tester,
  ) async {
    final admin = people();
    await open(tester, admin: admin);
    await check(tester, 'Ann Added');
    await check(tester, 'Dan Disabled');
    await bulk(tester, 'Add tag');
    expect(find.text('Add a tag to 2'), findsOneWidget);
    // The tags already on people, to pick from.
    expect(find.widgetWithText(ActionChip, 'coach'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      ' Parents ',
    );
    await tester.pump();
    await confirm(tester, 'Add tag');
    expect(admin.calls, ['tags user ann,dan +Parents']);
    expect(find.text('Tag added to 2.'), findsOneWidget);
    expect(find.text('Parents'), findsNWidgets(2));

    // Taking one off lists the tags the checked people have.
    await check(tester, 'Sam Rivera');
    await check(tester, 'Ann Added');
    await bulk(tester, 'Remove tag');
    expect(find.text('Remove a tag from 2'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'coach'), findsOneWidget);
    await tester.tap(find.widgetWithText(ActionChip, 'Parents'));
    await tester.pumpAndSettle();
    expect(admin.calls.last, 'tags user sam,ann -Parents');
    expect(find.text('Tag removed from 1.'), findsOneWidget);
    expect(find.text('Parents'), findsOneWidget);

    // None of them have one.
    await check(tester, 'Bea Boss');
    await bulk(tester, 'Remove tag');
    expect(find.text('None of them have a tag.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('copies the emails of the people checked, each once, and says '
      'who has none', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    final admin = people()
      ..users.addAll([
        // The same address as Sam's, in other letters.
        person('sam2', 'Sam Again', email: 'SAM@example.com', ageDays: 20),
        person('nil', 'Nell None', noEmail: true, ageDays: 30),
      ]);
    await open(tester, admin: admin);
    await tester.tap(find.widgetWithText(TextButton, 'Select all'));
    await tester.pump();
    await bulk(tester, 'Copy emails');
    // From the rows, with nothing asked of the server.
    expect(admin.calls, isEmpty);
    expect(copied, hasLength(1));
    expect(copied.single.split(', ')..sort(), [
      'ann@example.com',
      'boss@example.com',
      'dan@example.com',
      'sam@example.com',
    ]);
    expect(find.text('4 emails copied. 1 has no email.'), findsOneWidget);
    // Copying changes nothing, so the checks stay.
    expect(find.text('6 selected'), findsOneWidget);
  });

  testWidgets('deletes the accounts checked once DELETE is typed', (
    tester,
  ) async {
    final admin = people();
    await open(tester, admin: admin);
    await check(tester, 'Sam Rivera');
    await check(tester, 'Ann Added');
    await bulk(tester, 'Delete');
    expect(find.text('Delete 2 accounts?'), findsOneWidget);
    expect(
      find.textContaining('This permanently deletes their profiles'),
      findsOneWidget,
    );
    final delete = find.widgetWithText(FilledButton, 'Delete');
    await typeDelete(tester, 'Sam Rivera');
    expect(tester.widget<FilledButton>(delete).onPressed, isNull);
    await typeDelete(tester, 'DELETE');
    await confirm(tester, 'Delete');
    expect(admin.calls, ['deleteUser sam', 'deleteUser ann']);
    expect(find.text('2 accounts deleted.'), findsOneWidget);
    // Gone from the list read again.
    expect(find.text('Sam Rivera'), findsNothing);
    expect(find.text('Ann Added'), findsNothing);
    expect(find.text('Dan Disabled'), findsOneWidget);
  });

  testWidgets('leaves your own account out of Disable and Delete', (
    tester,
  ) async {
    final admin = people();
    await open(tester, admin: admin);
    // Only you: nothing to do, and it says why.
    await check(tester, 'Bea Boss');
    await bulk(tester, 'Disable');
    expect(
      find.text("You can't disable or delete your own account here."),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await bulk(tester, 'Delete');
    expect(
      find.text("You can't disable or delete your own account here."),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(admin.calls, isEmpty);

    // With someone else: just them, and it says you were left out.
    await check(tester, 'Sam Rivera');
    await bulk(tester, 'Disable');
    expect(find.text('Disable 1 account?'), findsOneWidget);
    await confirm(tester, 'Disable');
    expect(admin.calls, ['disable sam true']);
    expect(
      find.text('1 account disabled. Your own account was left out.'),
      findsOneWidget,
    );

    await check(tester, 'Bea Boss');
    await check(tester, 'Ann Added');
    await bulk(tester, 'Delete');
    expect(find.text('Delete 1 account?'), findsOneWidget);
    await typeDelete(tester, 'DELETE');
    await confirm(tester, 'Delete');
    expect(admin.calls.last, 'deleteUser ann');
    expect(
      find.text('1 account deleted. Your own account was left out.'),
      findsOneWidget,
    );
  });

  testWidgets("names someone it didn't work for and goes on with the rest", (
    tester,
  ) async {
    final admin = people();
    await open(tester, admin: admin);
    await check(tester, 'Sam Rivera');
    await check(tester, 'Ann Added');
    // The first one refused, as the server refuses the last super admin.
    admin.failWith = const LastSuperAdmin();
    await bulk(tester, 'Disable');
    await confirm(tester, 'Disable');
    expect(admin.calls, ['disable ann true']);
    expect(
      find.text("1 account disabled. 1 didn't work: Sam Rivera"),
      findsOneWidget,
    );
  });

  testWidgets('on a phone, each person has their checkbox beside their name, '
      'at large text too', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final admin = people();
    await open(tester, admin: admin, size: phone);
    expect(find.byWidgetPredicate((w) => w is AdminGrid), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(box('Sam Rivera'));
    await tester.pumpAndSettle();
    // The checkbox first, then the name.
    expect(
      tester.getRect(box('Sam Rivera')).right,
      lessThanOrEqualTo(tester.getRect(find.text('Sam Rivera')).left),
    );
    await check(tester, 'Sam Rivera');
    expect(find.text('1 selected'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Disable'));
    await bulk(tester, 'Disable');
    await confirm(tester, 'Disable');
    expect(admin.calls, ['disable sam true']);
    expect(tester.takeException(), isNull);
  });
}
