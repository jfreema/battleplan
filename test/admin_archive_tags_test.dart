// The Super Admin Panel's checkboxes, bulk actions, Archive, tags and
// owner's email (#203, ADMIN-2, ADMIN-3, ADMIN-4, ADMIN-17, ADMIN-18; the
// owner, 2026-12-20: "on the team page in the super admin panel show the
// owner's email address too. in the list of teams, put a checkbox next to
// each team and show options like "delete, archive, and tag" and anything
// else that would be useful. add ability to archive teams so that they're
// still there but arent shown to users and they're not available. ... for
// both teams and users allow me to add tags to users and teams to sort
// them by."), and what Archive does for the people on a team.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_grid.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/group.dart';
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
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );
  const wide = Size(1400, 1000);
  const phone = Size(402, 874);
  final now = DateTime.now();

  AdminTeamRow row(
    String id,
    String name, {
    int ageDays = 1,
    TeamStatus status = TeamStatus.active,
    List<String> tags = const [],
  }) => AdminTeamRow(
    id: GroupId(id),
    name: name,
    sport: Sport.soccer,
    ownerName: 'Olive Owner',
    memberCount: 5,
    storageBytes: 10 * bytesPerMb,
    storageQuotaBytes: 500 * bytesPerMb,
    status: status,
    createdAt: now.subtract(Duration(days: ageDays)),
    lastMessageAt: now.subtract(Duration(hours: ageDays)),
    tags: tags,
  );

  /// Thunder (newest), Lightning, and Hail (oldest, tagged School).
  FakeAdminRepository panel() => FakeAdminRepository(
    teams: [
      row('t1', 'Thunder'),
      row('t2', 'Lightning', ageDays: 3),
      row('t3', 'Hail', ageDays: 9, tags: ['School']),
    ],
  );

  Future<void> open(
    WidgetTester tester,
    String path, {
    required FakeAdminRepository admin,
    FakeGroupRepository? groupRepo,
    Size size = wide,
  }) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: boss),
      admin: admin,
      groupRepo:
          groupRepo ?? FakeGroupRepository({'a': testGroup('a', 'Home team')}),
      memberRepo: FakeMemberRepository([
        testMembership('a', 'boss', role: MemberRole.owner),
      ]),
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  /// A team's checkbox in the list, by its name.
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

  group('the list of teams', () {
    testWidgets(
      'checks teams and archives or restores them all, asking first',
      (tester) async {
        final admin = panel();
        await open(tester, '/admin/teams', admin: admin);
        // Nothing checked: Select all, and none of the actions.
        expect(find.text('Select all'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, 'Archive'), findsNothing);

        await check(tester, 'Thunder');
        await check(tester, 'Lightning');
        expect(find.text('2 selected'), findsOneWidget);
        await bulk(tester, 'Archive');
        expect(find.text('Archive 2 teams?'), findsOneWidget);
        expect(
          find.textContaining('Nobody on these teams will see them anymore'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(admin.calls, isEmpty);
        // Still checked.
        expect(find.text('2 selected'), findsOneWidget);

        await bulk(tester, 'Archive');
        await confirm(tester, 'Archive');
        expect(admin.calls, ['hide t1 true', 'hide t2 true']);
        expect(find.text('2 teams archived.'), findsOneWidget);
        // The checks are cleared, and the list read again shows them archived.
        expect(find.text('2 selected'), findsNothing);
        expect(
          find.text('Archived'),
          findsNWidgets(3),
        ); // two rows and the filter

        await check(tester, 'Thunder');
        await bulk(tester, 'Restore');
        expect(find.text('Restore 1 team?'), findsOneWidget);
        await confirm(tester, 'Restore');
        expect(admin.calls.last, 'hide t1 false');
        expect(find.text('1 team restored.'), findsOneWidget);
      },
    );

    testWidgets('Select all checks every team, a search or filter clears the '
        'checks, and a new sort keeps them', (tester) async {
      await open(tester, '/admin/teams', admin: panel());
      final all = find.byWidgetPredicate(
        (w) => w is Checkbox && w.semanticLabel == 'Select all',
      );
      expect(tester.widget<Checkbox>(all).value, isFalse);
      await check(tester, 'Thunder');
      // Some checked: the heading's box is neither.
      expect(tester.widget<Checkbox>(all).value, isNull);
      await tester.tap(find.widgetWithText(TextButton, 'Select all'));
      await tester.pump();
      expect(find.text('3 selected'), findsOneWidget);
      expect(tester.widget<Checkbox>(all).value, isTrue);
      // With all checked it reads Clear.
      await tester.tap(find.widgetWithText(TextButton, 'Clear'));
      await tester.pump();
      expect(find.textContaining('selected'), findsNothing);
      // The heading's box checks them all too.
      await tester.tap(all);
      await tester.pump();
      expect(find.text('3 selected'), findsOneWidget);
      await tester.tap(all);
      await tester.pump();
      expect(find.textContaining('selected'), findsNothing);

      await check(tester, 'Thunder');
      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Active'));
      await tester.pumpAndSettle();
      expect(find.textContaining('selected'), findsNothing);
      await check(tester, 'Thunder');
      await tester.enterText(find.byType(TextField), 'thu');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('selected'), findsNothing);
    });

    testWidgets('adds a tag to the checked teams, typed or one in use, and '
        'takes one off', (tester) async {
      final admin = panel();
      await open(tester, '/admin/teams', admin: admin);
      // The tags column, with Hail's.
      expect(find.text('Tags'), findsOneWidget);
      expect(find.text('School'), findsOneWidget);

      await check(tester, 'Thunder');
      await check(tester, 'Lightning');
      await bulk(tester, 'Add tag');
      expect(find.text('Add a tag to 2'), findsOneWidget);
      expect(find.text('Tags in use'), findsOneWidget);
      final add = find.widgetWithText(FilledButton, 'Add tag');
      // Nothing typed: nothing to add.
      expect(tester.widget<FilledButton>(add).onPressed, isNull);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        '  Fall   ball ',
      );
      await tester.pump();
      // Typing narrows the tags in use to those it starts.
      expect(find.text('Tags in use'), findsNothing);
      await confirm(tester, 'Add tag');
      // Spaces tidied as the server keeps it.
      expect(admin.calls, ['tags team t1,t2 +Fall ball']);
      expect(find.text('Tag added to 2.'), findsOneWidget);
      expect(find.text('Fall ball'), findsNWidgets(2));

      // One in use, picked from under the box.
      await check(tester, 'Thunder');
      await bulk(tester, 'Add tag');
      expect(find.text('Add a tag'), findsOneWidget);
      await tester.tap(find.widgetWithText(ActionChip, 'School'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'tags team t1 +School');
      expect(find.text('Tag added to 1.'), findsOneWidget);

      // Taking one off lists the checked teams' tags.
      await check(tester, 'Thunder');
      await bulk(tester, 'Remove tag');
      expect(find.text('Remove a tag'), findsOneWidget);
      await tester.tap(find.widgetWithText(ActionChip, 'Fall ball'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'tags team t1 -Fall ball');
      expect(find.text('Tag removed from 1.'), findsOneWidget);
      expect(find.text('Fall ball'), findsOneWidget);
    });

    testWidgets('says when the checked teams have no tag to take off', (
      tester,
    ) async {
      final admin = panel();
      await open(tester, '/admin/teams', admin: admin);
      await check(tester, 'Thunder');
      await bulk(tester, 'Remove tag');
      expect(find.text('None of them have a tag.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('says when a team would have too many tags', (tester) async {
      final admin = panel();
      await open(tester, '/admin/teams', admin: admin);
      await check(tester, 'Thunder');
      await bulk(tester, 'Add tag');
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'eleventh',
      );
      await tester.pump();
      admin.failWith = const ActionRefused('too-many-tags');
      await confirm(tester, 'Add tag');
      expect(
        find.text('A team or person can have up to 10 tags.'),
        findsOneWidget,
      );
    });

    testWidgets('filters by tag, and sorts by tags', (tester) async {
      final admin = FakeAdminRepository(
        teams: [
          row('t1', 'Thunder', tags: ['test']),
          row('t2', 'Lightning', ageDays: 3),
          row('t3', 'Hail', ageDays: 9, tags: ['School', 'test']),
        ],
      );
      await open(tester, '/admin/teams', admin: admin);
      await tester.tap(find.widgetWithText(FilterChip, 'Tag'));
      await tester.pumpAndSettle();
      expect(find.text('Any tag'), findsOneWidget);
      expect(find.text('School (1)'), findsOneWidget);
      await tester.tap(find.text('test (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Tag: test'), findsOneWidget);
      expect(find.text('Thunder'), findsOneWidget);
      expect(find.text('Hail'), findsOneWidget);
      expect(find.text('Lightning'), findsNothing);

      await tester.tap(find.text('Tag: test'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any tag'));
      await tester.pumpAndSettle();
      expect(find.text('Lightning'), findsOneWidget);

      // Tags A to Z, then untagged.
      await tester.ensureVisible(find.text('Tags'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tags'));
      await tester.pumpAndSettle();
      double y(String name) => tester.getCenter(find.text(name)).dy;
      expect(y('Hail'), lessThan(y('Thunder')));
      expect(y('Thunder'), lessThan(y('Lightning')));
    });

    testWidgets("copies the owners' emails, each once, and says who has none", (
      tester,
    ) async {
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
      final admin = panel()
        ..ownerEmailOf.addAll({
          't1': 'olive@example.com',
          't2': 'olive@example.com',
          't3': null,
        });
      await open(tester, '/admin/teams', admin: admin);
      await tester.tap(find.widgetWithText(TextButton, 'Select all'));
      await tester.pump();
      await bulk(tester, "Copy owners' emails");
      expect(admin.calls, ['ownerEmails t1,t2,t3']);
      expect(copied, ['olive@example.com']);
      expect(
        find.text('1 email copied. 1 owner has no email.'),
        findsOneWidget,
      );
      // Copying changes nothing, so the checks stay.
      expect(find.text('3 selected'), findsOneWidget);
    });

    testWidgets('deletes the checked teams once DELETE is typed, with one '
        'email for them all', (tester) async {
      final admin = panel();
      await open(tester, '/admin/teams', admin: admin);
      await check(tester, 'Thunder');
      await check(tester, 'Lightning');
      await bulk(tester, 'Delete');
      expect(find.text('Delete 2 teams?'), findsOneWidget);
      final field = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      final delete = find.widgetWithText(FilledButton, 'Delete');
      await tester.enterText(field, 'Thunder');
      await tester.pump();
      expect(tester.widget<FilledButton>(delete).onPressed, isNull);
      await tester.enterText(field, 'DELETE');
      await tester.pump();
      await confirm(tester, 'Delete');
      expect(admin.calls, [
        'delete t1 Thunder (no email)',
        'delete t2 Lightning (no email)',
        'alertDeleted t1,t2',
      ]);
      expect(find.text('2 teams deleted.'), findsOneWidget);
    });

    testWidgets("names a team it didn't work for and goes on with the rest, "
        'and sends no email when none were deleted', (tester) async {
      final admin = panel();
      await open(tester, '/admin/teams', admin: admin);
      await check(tester, 'Thunder');
      await check(tester, 'Lightning');
      admin.failWith = const Offline();
      await bulk(tester, 'Archive');
      await confirm(tester, 'Archive');
      expect(admin.calls, ['hide t2 true']);
      expect(
        find.text("1 team archived. 1 didn't work: Thunder"),
        findsOneWidget,
      );

      await check(tester, 'Hail');
      await bulk(tester, 'Delete');
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'DELETE',
      );
      await tester.pump();
      admin.failWith = const Offline();
      await confirm(tester, 'Delete');
      expect(admin.calls.where((c) => c.startsWith('alertDeleted')), isEmpty);
      expect(find.text("1 didn't work: Hail"), findsOneWidget);
    });

    testWidgets('on a phone, each team has its checkbox and its tags', (
      tester,
    ) async {
      final admin = panel();
      await open(tester, '/admin/teams', admin: admin, size: phone);
      expect(find.byWidgetPredicate((w) => w is AdminGrid), findsNothing);
      expect(find.text('School'), findsOneWidget);
      await tester.ensureVisible(box('Hail'));
      await tester.pumpAndSettle();
      await check(tester, 'Hail');
      await tester.ensureVisible(find.text('1 selected', skipOffstage: false));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tester.ensureVisible(
        find.widgetWithText(OutlinedButton, 'Archive'),
      );
      await bulk(tester, 'Archive');
      await confirm(tester, 'Archive');
      expect(admin.calls, ['hide t3 true']);
    });
  });

  group("a team's page", () {
    Future<FakeAdminRepository> openTeam(
      WidgetTester tester, {
      Group? group,
      String? ownerEmail = 'olive@example.com',
      List<String> tags = const [],
    }) async {
      final groups = FakeGroupRepository({
        'a': testGroup('a', 'Home team'),
        't1': group ?? testGroup('t1', 'Thunder'),
      });
      final admin = panel()
        ..groups = groups
        ..teamDetails['t1'] = AdminTeamDetail(
          id: const GroupId('t1'),
          ownerName: 'Olive Owner',
          ownerEmail: ownerEmail,
          tags: tags,
          createdAt: now.subtract(const Duration(days: 30)),
        );
      await open(tester, '/admin/teams/t1', admin: admin, groupRepo: groups);
      return admin;
    }

    testWidgets("shows the owner's email, or that there's none", (
      tester,
    ) async {
      await openTeam(tester);
      expect(find.text('Owner: Olive Owner'), findsOneWidget);
      expect(find.text("Owner's email: olive@example.com"), findsOneWidget);
      // Selectable, to copy.
      expect(
        find.ancestor(
          of: find.text("Owner's email: olive@example.com"),
          matching: find.byType(SelectionArea),
        ),
        findsOneWidget,
      );
    });

    testWidgets('says when the owner has no email', (tester) async {
      await openTeam(tester, ownerEmail: null);
      expect(find.text("Owner's email: none"), findsOneWidget);
    });

    testWidgets('Archive hides the team until Restore, and Make read-only is '
        "the owner's archive", (tester) async {
      final admin = await openTeam(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Archive team'));
      await tester.pumpAndSettle();
      expect(find.text('Archive Thunder?'), findsOneWidget);
      expect(
        find.textContaining(
          'it disappears from their teams as if it were '
          'deleted',
        ),
        findsOneWidget,
      );
      await confirm(tester, 'Archive team');
      expect(admin.calls, ['hide t1 true']);
      expect(find.text('Team archived.'), findsOneWidget);
      expect(find.text('Archived'), findsOneWidget);
      expect(
        find.textContaining('Nobody on the team can see it.'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Restore team'));
      await tester.pumpAndSettle();
      expect(find.text('Restore Thunder?'), findsOneWidget);
      await confirm(tester, 'Restore team');
      expect(admin.calls.last, 'hide t1 false');
      expect(find.text('Team restored.'), findsOneWidget);
      expect(
        find.textContaining('Nobody on the team can see it.'),
        findsNothing,
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Make read-only'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('nobody can post or change anything in it'),
        findsOneWidget,
      );
      await confirm(tester, 'Make read-only');
      expect(admin.calls.last, 'archive t1 true');
      expect(find.text('The team is read-only.'), findsOneWidget);
    });

    testWidgets('a read-only team says so, and offers Undo read-only', (
      tester,
    ) async {
      final admin = await openTeam(
        tester,
        group: testGroup('t1', 'Thunder').copyWith(archivedAt: now),
      );
      expect(find.text('Read-only'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Undo read-only'));
      await tester.pumpAndSettle();
      await confirm(tester, 'Undo read-only');
      expect(admin.calls, ['archive t1 false']);
      expect(find.text("The team isn't read-only anymore."), findsOneWidget);
    });

    testWidgets('Tags adds a tag and takes one off, each at once', (
      tester,
    ) async {
      final admin = await openTeam(tester, tags: ['School']);
      await tester.ensureVisible(find.text('Tags'));
      expect(
        find.text('Only super admins see tags. Use them to sort and filter.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Remove School'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['tags team t1 -School']);
      expect(find.text('No tags yet.'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Add tag'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'test',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'tags team t1 +test');
      expect(find.widgetWithText(InputChip, 'test'), findsOneWidget);
    });

    testWidgets('a team with the most tags is told so before asking', (
      tester,
    ) async {
      final admin = await openTeam(
        tester,
        tags: [for (var i = 0; i < 10; i++) 't$i'],
      );
      await tester.ensureVisible(
        find.widgetWithText(OutlinedButton, 'Add tag'),
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'Add tag'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text('A team or person can have up to 10 tags.'),
        findsOneWidget,
      );
      expect(admin.calls, isEmpty);
    });
  });

  group('people', () {
    AdminUserRow person(
      String uid,
      String name, {
      List<String> tags = const [],
    }) => AdminUserRow(
      uid: UserId(uid),
      displayName: name,
      email: '$uid@example.com',
      createdAt: now.subtract(const Duration(days: 40)),
      tags: tags,
    );

    FakeAdminRepository people() => FakeAdminRepository(
      users: [
        person('boss', 'Bea Boss'),
        person('sam', 'Sam Rivera', tags: ['coach']),
        person('ann', 'Ann Added'),
      ],
      userDetails: {'ann': AdminUserDetail(user: person('ann', 'Ann Added'))},
    );

    testWidgets('the list shows their tags, and filters by one', (
      tester,
    ) async {
      await open(tester, '/admin/users', admin: people());
      expect(find.text('Tags'), findsOneWidget);
      expect(find.text('coach'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChip, 'Tag'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('coach (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Sam Rivera'), findsOneWidget);
      expect(find.text('Ann Added'), findsNothing);
    });

    testWidgets('a person gets a tag on their page', (tester) async {
      final admin = people();
      await open(tester, '/admin/users/ann', admin: admin);
      await tester.ensureVisible(find.text('No tags yet.'));
      await tester.tap(find.widgetWithText(OutlinedButton, 'Add tag'));
      await tester.pumpAndSettle();
      // The tags already on people, to pick from.
      await tester.tap(find.widgetWithText(ActionChip, 'coach'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['tags user ann +coach']);
      expect(find.widgetWithText(InputChip, 'coach'), findsOneWidget);
    });
  });

  testWidgets('a team archived from the panel is gone for everyone on it, '
      'as if it were deleted', (tester) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groups: {
        'a': testGroup('a', 'Thunder'),
        'b': testGroup('b', 'Cyclone').copyWith(hiddenAt: now),
      },
      memberships: [
        testMembership('a', 'coach', role: MemberRole.admin),
        testMembership('b', 'coach').copyWith(teamHidden: true),
      ],
    );
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first))
      ..go('/teams');
    await tester.pumpAndSettle();
    expect(find.text('Thunder'), findsOneWidget);
    expect(find.text('Cyclone'), findsNothing);
    router.go('/g/b/chat');
    await tester.pumpAndSettle();
    expect(find.text("You're not a member of this team."), findsOneWidget);
  });
}
