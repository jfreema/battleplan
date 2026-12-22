// The Super Admin Panel's tables on wide screens (#204; the owner,
// 2026-12-21: "this teams page on the web version is hard to navigate. its
// hard to move horizontally to see more columns. when i am able to move to
// the right i cant move all the way back to the let to see where im at.",
// "i would also like to be able to resize columns on the web and ipad
// views", and "also would like a column picker that lets me select which
// columns to show or hide."): a heading row and a name column that stay
// put, both scrollbars on the screen, scrolling both ways at once that
// never reaches the browser, columns that resize, Columns, each table's
// layout kept on the device, and the Play test label on teams.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/domain/grid_layout.dart';
import 'package:battleplan/features/admin/presentation/admin_grid.dart';
import 'package:battleplan/features/admin/presentation/audit_screen.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  // A laptop's browser window, and an iPad on its side.
  const laptop = Size(1280, 800);
  const ipad = Size(1180, 820);
  final now = DateTime.now();

  /// A full page of teams, Team 00 the newest.
  List<AdminTeamRow> teams([int count = 25]) => [
    for (var i = 0; i < count; i++)
      AdminTeamRow(
        id: GroupId('t$i'),
        name: 'Team ${'$i'.padLeft(2, '0')}',
        ownerName: 'Owner $i',
        ownerEmail: 'owner$i@example.com',
        memberCount: i,
        createdAt: now.subtract(Duration(days: i)),
        tags: i == 1 ? const ['School'] : const [],
      ),
  ];

  Future<MemoryAdminGridLayoutStore> open(
    WidgetTester tester,
    String path, {
    FakeAdminRepository? admin,
    MemoryAdminGridLayoutStore? store,
    Size size = laptop,
  }) async {
    final layouts = store ?? MemoryAdminGridLayoutStore();
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: boss),
      admin: admin ?? FakeAdminRepository(teams: teams()),
      groupRepo: FakeGroupRepository({'a': testGroup('a', 'Home team')}),
      memberRepo: FakeMemberRepository([
        testMembership('a', 'boss', role: MemberRole.owner),
      ]),
      size: size,
      overrides: [adminGridLayoutStoreProvider.overrideWithValue(layouts)],
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
    return layouts;
  }

  final grid = find.byWidgetPredicate((w) => w is AdminGrid);
  Finder heading(String label) =>
      find.descendant(of: grid, matching: find.text(label));

  /// The table's scroll position along [direction]: right is sideways,
  /// down is up and down.
  ScrollPosition position(WidgetTester tester, AxisDirection direction) =>
      tester
          .state<ScrollableState>(
            find.descendant(
              of: grid,
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == direction,
              ),
            ),
          )
          .position;
  ScrollPosition sideways(WidgetTester tester) =>
      position(tester, AxisDirection.right);
  ScrollPosition upDown(WidgetTester tester) =>
      position(tester, AxisDirection.down);

  bool shows(Finder f) => f.hitTestable().evaluate().isNotEmpty;

  String path(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri.path;

  group('moving around the table', () {
    testWidgets('the table and both its scrollbars fit on the screen, and '
        'the headings and the name column stay put', (tester) async {
      await open(tester, '/admin/teams');
      // The bottom scrollbar is on the screen, not under the last of 25
      // rows.
      expect(tester.getRect(grid).bottom, lessThanOrEqualTo(laptop.height));
      final bars = tester.widgetList<Scrollbar>(
        find.descendant(of: grid, matching: find.byType(Scrollbar)),
      );
      expect(bars, hasLength(2));
      expect(bars.every((b) => b.thumbVisibility! && b.trackVisibility!), true);
      expect(sideways(tester).maxScrollExtent, greaterThan(0));
      expect(upDown(tester).maxScrollExtent, greaterThan(0));

      final name = tester.getRect(heading('Name'));
      final first = tester.getRect(find.text('Team 00'));
      expect(shows(heading('Tags')), isFalse);
      // All the way right: Tags is there, and each row still says whose.
      sideways(tester).jumpTo(sideways(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(shows(heading('Tags')), isTrue);
      expect(shows(find.text('School')), isTrue);
      expect(tester.getRect(heading('Name')), name);
      expect(tester.getRect(find.text('Team 00')), first);
      expect(shows(heading('Sport')), isFalse);
      // All the way down: the headings are still at the top.
      upDown(tester).jumpTo(upDown(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getRect(heading('Name')), name);
      expect(shows(find.text('Team 24')), isTrue);
      expect(shows(find.text('Team 00')), isFalse);
      // And all the way back to the left.
      sideways(tester).jumpTo(0);
      await tester.pumpAndSettle();
      expect(shows(heading('Sport')), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a trackpad moves it both ways at once, a mouse wheel goes '
        'sideways with Shift, and sideways at either end never reaches the '
        'browser', (tester) async {
      await open(tester, '/admin/teams');
      final at = tester.getCenter(find.text('Owner 3'));
      final answers = <bool>[];
      Future<void> scroll(Offset delta) async {
        tester.binding.handlePointerEvent(
          PointerScrollEvent(
            position: at,
            scrollDelta: delta,
            onRespond: ({required allowPlatformDefault}) =>
                answers.add(allowPlatformDefault),
          ),
        );
        await tester.pumpAndSettle();
      }

      // A swipe that's a little sideways goes both ways, not one.
      await scroll(const Offset(120, 90));
      expect((sideways(tester).pixels, upDown(tester).pixels), (120, 90));
      expect(answers.last, isFalse);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await scroll(const Offset(0, 100));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect((sideways(tester).pixels, upDown(tester).pixels), (220, 90));

      // Past the left end, with nowhere to go: kept, so the browser can't
      // take it as Back.
      sideways(tester).jumpTo(0);
      await tester.pumpAndSettle();
      await scroll(const Offset(-80, 0));
      expect(answers.last, isFalse);
      expect(sideways(tester).pixels, 0);
      // Past the right end too, as Forward.
      final end = sideways(tester).maxScrollExtent;
      sideways(tester).jumpTo(end);
      await tester.pumpAndSettle();
      await scroll(const Offset(80, 0));
      expect(answers.last, isFalse);
      expect(sideways(tester).pixels, end);
      // Up past the top is left alone.
      upDown(tester).jumpTo(0);
      await tester.pumpAndSettle();
      await scroll(const Offset(0, -80));
      expect(answers.last, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on an iPad a finger drags it any way at once', (tester) async {
      await open(tester, '/admin/teams', size: ipad);
      expect(tester.getRect(grid).bottom, lessThanOrEqualTo(ipad.height));
      await tester.dragFrom(
        tester.getCenter(find.text('Owner 5')),
        const Offset(-150, -150),
      );
      await tester.pumpAndSettle();
      expect(sideways(tester).pixels, greaterThan(0));
      expect(upDown(tester).pixels, greaterThan(0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row opens its team; its checkbox only checks it', (
      tester,
    ) async {
      await open(tester, '/admin/teams');
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is Checkbox && w.semanticLabel == 'Select Team 01',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(path(tester), '/admin/teams');
      await tester.tap(find.text('Owner 2'));
      await tester.pumpAndSettle();
      expect(path(tester), '/admin/teams/t2');
    });

    testWidgets('a screen reader opens a row from its first cell', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester, '/admin/teams');
      tester.semantics.tap(find.semantics.byLabel('Team 02'));
      await tester.pumpAndSettle();
      expect(path(tester), '/admin/teams/t2');
      handle.dispose();
    });

    testWidgets('at twice the text size, and on a short window, it still '
        'fits', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, '/admin/teams');
      expect(tester.takeException(), isNull);
      expect(shows(find.text('Team 00')), isTrue);
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      // Too short for the table under its filters: the page scrolls, and
      // the table keeps a height of its own.
      await open(tester, '/admin/teams', size: const Size(1280, 480));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(grid).height, greaterThan(300));
    });
  });

  group('resizing a column', () {
    testWidgets('dragging the edge of a heading, kept when the drag ends; a '
        'double-click puts it back', (tester) async {
      final store = await open(tester, '/admin/teams', size: ipad);
      final edge = find.bySemanticsLabel('Resize Sport');
      final before = tester.getRect(heading('Owner')).left;
      await tester.drag(edge, const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(store.load('teams').widths, {'sport': 190});
      expect(tester.getRect(heading('Owner')).left, before + 60);
      // Never narrower than a checkbox's room.
      await tester.drag(edge, const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(store.load('teams').widths, {'sport': adminColumnMinWidth});

      await tester.tap(edge);
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(edge);
      await tester.pumpAndSettle();
      expect(store.load('teams').widths, isEmpty);
      expect(tester.getRect(heading('Owner')).left, before);
    });

    testWidgets("a screen reader's increase and decrease widen and narrow it", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final store = await open(
        tester,
        '/admin/users',
        admin: FakeAdminRepository(
          users: [
            AdminUserRow(
              uid: const UserId('sam'),
              displayName: 'Sam Rivera',
              email: 'sam@example.com',
              createdAt: now,
            ),
          ],
        ),
      );
      tester.semantics.increase(find.semantics.byLabel('Resize Email'));
      await tester.pumpAndSettle();
      expect(store.load('users').widths, {'email': 250 + 24});
      tester.semantics.decrease(find.semantics.byLabel('Resize Email'));
      tester.semantics.decrease(find.semantics.byLabel('Resize Email'));
      await tester.pumpAndSettle();
      expect(store.load('users').widths, {'email': 250 - 24});
      handle.dispose();
    });
  });

  group('Columns', () {
    Future<void> pick(WidgetTester tester, String label) async {
      await tester.tap(find.widgetWithText(CheckboxMenuButton, label));
      await tester.pumpAndSettle();
    }

    Future<void> openColumns(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(OutlinedButton, 'Columns'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows and hides columns, more than the table had, kept for '
        'next time, and Reset columns puts them back', (tester) async {
      final store = await open(tester, '/admin/teams');
      expect(heading("Owner's email"), findsNothing);
      await openColumns(tester);
      // The name is always shown.
      expect(
        tester
            .widget<CheckboxMenuButton>(
              find.widgetWithText(CheckboxMenuButton, 'Name'),
            )
            .onChanged,
        isNull,
      );
      for (final label in [
        "Owner's email",
        'Plan',
        'Storage limit',
        'Team ID',
      ]) {
        expect(
          tester
              .widget<CheckboxMenuButton>(
                find.widgetWithText(CheckboxMenuButton, label),
              )
              .value,
          isFalse,
          reason: label,
        );
      }
      // It stays open while columns are picked.
      await pick(tester, "Owner's email");
      await pick(tester, 'Sport');
      await pick(tester, 'Last activity');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(heading("Owner's email"), findsOneWidget);
      expect(find.text('owner0@example.com'), findsOneWidget);
      expect(heading('Sport'), findsNothing);
      expect(heading('Last activity'), findsNothing);
      expect(store.load('teams').shown, {
        'ownerEmail': true,
        'sport': false,
        'activity': false,
      });

      // Opened again, as it was left.
      await open(tester, '/admin/teams', store: store);
      expect(heading("Owner's email"), findsOneWidget);
      expect(heading('Sport'), findsNothing);
      await openColumns(tester);
      await tester.tap(find.widgetWithText(MenuItemButton, 'Reset columns'));
      await tester.pumpAndSettle();
      expect(heading("Owner's email"), findsNothing);
      expect(heading('Sport'), findsOneWidget);
      expect(store.load('teams').isEmpty, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the plan column sorts by plan, Premium first to start', (
      tester,
    ) async {
      final admin = FakeAdminRepository(teams: teams());
      await open(tester, '/admin/teams', admin: admin);
      await openColumns(tester);
      await pick(tester, 'Plan');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      sideways(tester).jumpTo(sideways(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      final at = sideways(tester).pixels;
      await tester.tap(heading('Plan'));
      await tester.pumpAndSettle();
      expect(admin.teamQueries.last.sort, AdminTeamSort.plan);
      expect(admin.teamQueries.last.ascending, isFalse);
      // The sorted list is a new table, still scrolled to where the column
      // is.
      expect(sideways(tester).pixels, at);
      expect(shows(find.text('Free').first), isTrue);
    });

    testWidgets('each table keeps its own: Users can show how each person '
        'signs in and their ID', (tester) async {
      final admin = FakeAdminRepository(
        users: [
          AdminUserRow(
            uid: const UserId('sam'),
            displayName: 'Sam Rivera',
            email: 'sam@example.com',
            createdAt: now,
            signInMethods: const ['google.com', 'password'],
          ),
          AdminUserRow(
            uid: const UserId('old'),
            displayName: 'Old Timer',
            createdAt: now.subtract(const Duration(days: 1)),
          ),
        ],
      );
      final store = await open(tester, '/admin/users', admin: admin);
      await openColumns(tester);
      await pick(tester, 'Signs in with');
      await pick(tester, 'User ID');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // They're added at the end.
      sideways(tester).jumpTo(sideways(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('Google, Email and password'), findsOneWidget);
      expect(find.text('sam'), findsOneWidget);
      expect(store.load('users').shown, {'signInMethods': true, 'uid': true});
      expect(store.load('teams').isEmpty, isTrue);
    });

    testWidgets('the Audit log can show what each entry changed', (
      tester,
    ) async {
      final admin = FakeAdminRepository(
        audit: [
          AuditEntry(
            id: 'e1',
            actorId: 'sam',
            action: 'updateGroup',
            groupId: const GroupId('t1'),
            targetType: 'group',
            targetId: 't1',
            before: const {'name': 'Old', 'sport': 'soccer'},
            after: const {'name': 'New', 'sport': 'soccer'},
            createdAt: now,
          ),
        ],
      );
      await open(tester, '/admin/audit', admin: admin);
      await openColumns(tester);
      await pick(tester, 'What changed');
      await pick(tester, 'Entry ID');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // They're added at the end.
      sideways(tester).jumpTo(sideways(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(heading('What changed'), findsOneWidget);
      expect(find.text('name'), findsOneWidget);
      expect(find.text('e1'), findsOneWidget);
    });
  });

  test('what an audit entry changed: keys that differ, or only one side '
      'has, A to Z', () {
    AuditEntry entry({
      Map<String, Object?>? before,
      Map<String, Object?>? after,
    }) => AuditEntry(
      id: 'e',
      actorId: 'a',
      action: 'x',
      before: before,
      after: after,
    );
    expect(auditChanged(entry()), isEmpty);
    expect(
      auditChanged(
        entry(
          before: const {
            'same': {'a': 1},
            'name': 'A',
            'gone': true,
          },
          after: const {
            'same': {'a': 1},
            'name': 'B',
            'added': null,
          },
        ),
      ),
      ['added', 'gone', 'name'],
    );
    expect(auditChanged(entry(after: const {'b': 1, 'a': 2})), ['a', 'b']);
  });

  group('Play test teams (#204)', () {
    final robots = AdminTeamRow(
      id: const GroupId('r'),
      name: 'Robots',
      ownerName: 'Sam',
      ownerEmail: 'sam.48213@gmail.com',
      playTest: true,
      createdAt: now,
    );
    final people = AdminTeamRow(
      id: const GroupId('p'),
      name: 'People',
      ownerName: 'Pat',
      ownerEmail: 'pat@example.com',
      createdAt: now.subtract(const Duration(days: 1)),
    );

    testWidgets('the list labels a team whose owner looks like a Google Play '
        'tester, and says why on hover', (tester) async {
      await open(
        tester,
        '/admin/teams',
        admin: FakeAdminRepository(teams: [robots, people]),
      );
      final tag = find.descendant(of: grid, matching: find.text('Play test'));
      expect(tag, findsOneWidget);
      expect(
        tester.getCenter(tag).dy,
        moreOrLessEquals(tester.getCenter(find.text('Robots')).dy, epsilon: 2),
      );
      // Shown on hover; a screen reader hears the tag's own words with the
      // team's name instead.
      const note =
          "Its owner's email looks like a Google Play test account. It "
          "isn't blocked.";
      expect(
        find.byWidgetPredicate((w) => w is Tooltip && w.message == note),
        findsOneWidget,
      );
      final handle = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('^Robots')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp(note)), findsNothing);
      handle.dispose();
      await tester.longPress(tag);
      await tester.pumpAndSettle();
      expect(find.text(note), findsOneWidget);
    });

    testWidgets('so do the phone rows', (tester) async {
      await open(
        tester,
        '/admin/teams',
        admin: FakeAdminRepository(teams: [robots, people]),
        size: const Size(402, 874),
      );
      expect(grid, findsNothing);
      expect(find.text('Play test'), findsOneWidget);
      // On the name's row, or the next where the name leaves it no room, as
      // in the test's square letters; before the row's second line.
      final name = tester.getRect(find.text('Robots'));
      final tag = tester.getRect(find.text('Play test'));
      expect(tag.center.dy, greaterThanOrEqualTo(name.center.dy - 4));
      expect(tag.center.dy, lessThan(name.bottom + 24));
      expect(tester.takeException(), isNull);
    });
  });

  group('the layout as kept (#204)', () {
    test('only what was changed, and anything damaged left out', () {
      expect(AdminGridLayout.fromJson(null), const AdminGridLayout());
      expect(AdminGridLayout.fromJson('x').isEmpty, isTrue);
      final layout = AdminGridLayout.fromJson(const {
        'shown': {'a': true, 'b': 'yes', 3: false},
        'widths': {'a': 120, 'b': -4, 'c': double.nan, 'd': 'wide'},
      });
      expect(layout.shown, {'a': true});
      expect(layout.widths, {'a': 120.0});
      expect(AdminGridLayout.fromJson(layout.toJson()), layout);
      expect(
        layout
            .withShown('b', shown: false)
            .withWidth('b', 90)
            .withoutWidth('a'),
        const AdminGridLayout(
          shown: {'a': true, 'b': false},
          widths: {'b': 90},
        ),
      );
      expect(
        layout.hashCode,
        AdminGridLayout.fromJson(layout.toJson()).hashCode,
      );
    });

    test('widths stay between a checkbox and most of a screen', () async {
      final container = ProviderContainer(
        overrides: [
          adminGridLayoutStoreProvider.overrideWithValue(
            MemoryAdminGridLayoutStore(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final layouts = container.read(adminGridLayoutsProvider('t').notifier);
      await layouts.setWidth('a', 10);
      await layouts.setWidth('b', 5000);
      expect(container.read(adminGridLayoutsProvider('t')).widths, {
        'a': adminColumnMinWidth,
        'b': adminColumnMaxWidth,
      });
      await layouts.resetWidth('a');
      await layouts.reset();
      expect(container.read(adminGridLayoutsProvider('t')).isEmpty, isTrue);
    });
  });

  test('columns: the first is always shown; widths as resized, within '
      'bounds', () {
    AdminGridColumn<int> column(String id, {bool shown = true}) =>
        AdminGridColumn<int>(
          id: id,
          label: id,
          cell: (_, _) => const SizedBox(),
          width: 100,
          shownByDefault: shown,
        );
    final columns = [
      column('a', shown: false),
      column('b'),
      column('c', shown: false),
    ];
    expect(
      [
        for (final c in shownColumns(
          columns,
          const AdminGridLayout(shown: {'a': false, 'b': false, 'c': true}),
        ))
          c.id,
      ],
      ['a', 'c'],
    );
    expect(
      columnWidth(columns[1], const AdminGridLayout(widths: {'b': 2000})),
      adminColumnMaxWidth,
    );
    expect(columnWidth(columns[1], const AdminGridLayout()), 100);
  });
}
