// The God admin panel (SPEC ADMIN-1 to ADMIN-8, STORE-6, SAFE-4) and what
// it changes elsewhere: the announcement banner everyone sees, and a super
// admin viewing a team's tabs.
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/back_chevron.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_grid.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/chat/presentation/composer.dart';
import 'package:battleplan/features/documents/domain/document.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/features/safety/domain/safety.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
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
  const wide = Size(1280, 1000);
  // Long forms fit without scrolling.
  const tall = Size(1280, 2400);
  final now = DateTime.now();

  AdminTeamRow row(
    String id,
    String name, {
    int members = 5,
    int mb = 10,
    int ageDays = 1,
    TeamStatus status = TeamStatus.active,
    String owner = 'Olive Owner',
  }) => AdminTeamRow(
    id: GroupId(id),
    name: name,
    sport: Sport.soccer,
    ownerName: owner,
    memberCount: members,
    storageBytes: mb * bytesPerMb,
    storageQuotaBytes: 500 * bytesPerMb,
    status: status,
    createdAt: now.subtract(Duration(days: ageDays)),
    lastMessageAt: now.subtract(Duration(hours: ageDays)),
  );

  /// Thunder (newest, 12 members), Lightning (8 members, most storage),
  /// and Hail (suspended, oldest).
  List<AdminTeamRow> teamRows() => [
    row('t1', 'Thunder', members: 12),
    row('t2', 'Lightning', members: 8, mb: 300, ageDays: 3),
    row('t3', 'Hail', members: 2, ageDays: 9, status: TeamStatus.suspended),
  ];

  /// Pumps the app signed in as [user] (on team "a"), then goes to [path].
  Future<void> open(
    WidgetTester tester,
    String path, {
    AuthUser user = boss,
    FakeAdminRepository? admin,
    FakeGroupRepository? groupRepo,
    FakeMemberRepository? memberRepo,
    FakeMessageRepository? messageRepo,
    FakePollRepository? pollRepo,
    FakeDocumentRepository? documentRepo,
    FakePlayerRepository? playerRepo,
    FakeInviteRepository? invites,
    FakeEventRepository? eventRepo,
    Size size = wide,
  }) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: user),
      admin: admin,
      groupRepo:
          groupRepo ??
          FakeGroupRepository({
            'a': testGroup('a', 'Home team'),
            't1': testGroup('t1', 'Thunder'),
          }),
      memberRepo:
          memberRepo ??
          FakeMemberRepository([
            testMembership('a', user.uid, role: MemberRole.owner),
          ]),
      messageRepo: messageRepo,
      pollRepo: pollRepo,
      documentRepo: documentRepo,
      playerRepo: playerRepo,
      invites: invites,
      eventRepo: eventRepo,
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  /// The panel's table on a wide screen (#204).
  final gridFinder = find.byWidgetPredicate((w) => w is AdminGrid);
  AdminGrid<Object?> grid(WidgetTester tester) =>
      tester.widget<AdminGrid<Object?>>(gridFinder);

  /// The heading the table is sorted by, and whether it's ascending.
  (String, bool) sortedBy(WidgetTester tester) => [
    for (final c in grid(tester).columns)
      if (c.sortedAscending case final up?) (c.label, up),
  ].single;

  /// Taps a table's column heading, scrolled into view first: the admin
  /// tables scroll sideways when their columns outgrow the page. The name
  /// column stays at the left with the rest passing under it, so a heading
  /// is looked for with the table scrolled to its start, then to its end.
  Future<void> tapHeading(WidgetTester tester, String label) async {
    final heading = find.descendant(of: gridFinder, matching: find.text(label));
    final sideways = tester
        .state<ScrollableState>(
          find.descendant(
            of: gridFinder,
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
            ),
          ),
        )
        .position;
    for (final to in [sideways.minScrollExtent, sideways.maxScrollExtent]) {
      sideways.jumpTo(to);
      await tester.pumpAndSettle();
      if (heading.hitTestable().evaluate().isNotEmpty) break;
    }
    await tester.tap(heading);
    await tester.pumpAndSettle();
  }

  group('access (ADMIN)', () {
    testWidgets('only super admins get in; others go back to their team', (
      tester,
    ) async {
      await open(tester, '/admin', user: coach);
      expect(find.text('Dashboard'), findsNothing);
      expect(find.text('Home team'), findsWidgets);

      await open(tester, '/admin/teams', user: coach);
      expect(find.text('Search teams by name'), findsNothing);
    });

    testWidgets('on a phone Back is at the top left of every page and the '
        'menu at the top right, also when the panel opened over a team '
        '(#68)', (tester) async {
      await open(
        tester,
        '/g/a/chat',
        admin: FakeAdminRepository(teams: teamRows()),
        size: const Size(400, 900),
      );
      String path() =>
          GoRouter.of(tester.element(find.byType(Scaffold).first))
              .state
              .uri
              .path;
      const menu = 'Open navigation menu';
      void sides(String where) {
        final back = find.byType(BackChevron);
        expect(back, findsOneWidget, reason: where);
        expect(tester.getRect(back).left, lessThan(60), reason: where);
        expect(
          tester.getRect(find.byTooltip(menu)).right,
          greaterThan(400 - 60),
          reason: where,
        );
      }

      // One tap from the team's header (SPEC §6.11 Access); Back returns
      // there.
      await tester.tap(find.byTooltip('Super Admin Panel'));
      await tester.pumpAndSettle();
      expect(path(), '/admin');
      sides('the dashboard');
      await tester.tap(find.byType(BackChevron));
      await tester.pumpAndSettle();
      expect(path(), '/g/a/chat');
      await tester.tap(find.byTooltip('Super Admin Panel'));
      await tester.pumpAndSettle();
      // Any section in two more: the menu, then the section.
      for (final (label, at) in [
        ('Audit log', '/admin/audit'),
        ('Platform settings', '/admin/settings'),
        ('Teams', '/admin/teams'),
      ]) {
        await tester.tap(find.byTooltip(menu));
        await tester.pumpAndSettle();
        // From the right, the menu's side.
        expect(tester.getRect(find.byType(NavigationDrawer)).right, 400);
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationDrawer),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
        expect(path(), at);
        sides(label);
      }
      // A team's page has both too, and Back goes to the list.
      await tester.tap(find.text('Thunder'));
      await tester.pumpAndSettle();
      expect(path(), '/admin/teams/t1');
      sides("a team's page");
      await tester.tap(find.byType(BackChevron));
      await tester.pumpAndSettle();
      expect(path(), '/admin/teams');
      // A section goes up to the Dashboard.
      await tester.tap(find.byType(BackChevron));
      await tester.pumpAndSettle();
      expect(path(), '/admin');
      // With no page before, Back leaves the panel, back to the team, and
      // says so.
      expect(
        tester.widget<BackChevron>(find.byType(BackChevron)).semanticLabel,
        'Leave the Super Admin Panel',
      );
      await tester.tap(find.byType(BackChevron));
      await tester.pumpAndSettle();
      expect(path(), '/g/a/chat');
    });
  });

  testWidgets('the dashboard shows every total and opens reports (ADMIN-1)', (
    tester,
  ) async {
    final admin = FakeAdminRepository(
      totalsValue: const AdminTotals(
        users: 1234,
        teams: 87,
        newTeams: 6,
        activeTeams: 40,
        messages: 5321,
        storageBytes: 3 * 1024 * bytesPerMb,
        openReports: 2,
      ),
    );
    await open(tester, '/admin', admin: admin);
    // Each heard as its total, then what it counts (#66).
    for (final (label, value, note) in [
      ('Users', '1,234', 'Every account'),
      ('Teams', '87', 'Teams and groups'),
      ('New teams', '6', 'Made in the last 7 days'),
      ('Active teams', '40', 'A message in the last 7 days'),
      ('Messages', '5,321', 'Sent in the last 7 days'),
      ('Storage', '3.0 GB', 'Photos and files'),
      ('Open reports', '2', 'Waiting for a decision'),
    ]) {
      expect(find.bySemanticsLabel('$label: $value. $note.'), findsOneWidget);
    }
    await tester.tap(
      find.bySemanticsLabel('Open reports: 2. Waiting for a decision.'),
    );
    await tester.pumpAndSettle();
    expect(find.text('No open reports.'), findsOneWidget);
  });

  group('teams (ADMIN-2)', () {
    List<String> shownNames(WidgetTester tester) =>
        [
          for (final name in ['Thunder', 'Lightning', 'Hail'])
            if (find.text(name).evaluate().isNotEmpty) name,
        ]..sort(
          (a, b) => tester
              .getTopLeft(find.text(a))
              .dy
              .compareTo(tester.getTopLeft(find.text(b)).dy),
        );

    testWidgets('a table on wide screens: search, sort, and filter', (
      tester,
    ) async {
      final admin = FakeAdminRepository(teams: teamRows());
      await open(tester, '/admin/teams', admin: admin);
      expect(gridFinder, findsOneWidget);
      // Newest first, with every column.
      expect(shownNames(tester), ['Thunder', 'Lightning', 'Hail']);
      expect(find.text('Olive Owner'), findsNWidgets(3));
      expect(find.text('300 MB'), findsOneWidget);
      expect(find.text('Suspended'), findsWidgets);

      // Storage starts largest first; Thunder and Hail tie, so by name.
      await tapHeading(tester, 'Storage');
      expect(shownNames(tester), ['Lightning', 'Hail', 'Thunder']);
      expect(admin.teamQueries.last.sort, AdminTeamSort.storage);
      expect(admin.teamQueries.last.ascending, isFalse);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Suspended'));
      await tester.pumpAndSettle();
      expect(shownNames(tester), ['Hail']);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'li');
      // The search waits for typing to pause.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(shownNames(tester), ['Lightning']);
      expect(admin.teamQueries.last.query, 'li');
    });

    testWidgets('sorts by any column either way (owner, 2026-11-14)', (
      tester,
    ) async {
      final admin = FakeAdminRepository(teams: teamRows());
      await open(tester, '/admin/teams', admin: admin);
      // Newest first, by Created.
      expect(sortedBy(tester), ('Created', false));
      await tapHeading(tester, 'Name');
      expect(shownNames(tester), ['Hail', 'Lightning', 'Thunder']);
      expect(sortedBy(tester), ('Name', true));
      await tapHeading(tester, 'Name');
      expect(shownNames(tester), ['Thunder', 'Lightning', 'Hail']);
      await tapHeading(tester, 'Members');
      expect(shownNames(tester), ['Thunder', 'Lightning', 'Hail']);
      await tapHeading(tester, 'Members');
      expect(shownNames(tester), ['Hail', 'Lightning', 'Thunder']);
      await tapHeading(tester, 'Status');
      expect(shownNames(tester), ['Lightning', 'Thunder', 'Hail']);
      await tapHeading(tester, 'Created');
      expect(shownNames(tester), ['Thunder', 'Lightning', 'Hail']);
      await tapHeading(tester, 'Created');
      expect(shownNames(tester), ['Hail', 'Lightning', 'Thunder']);
      expect(admin.teamQueries.last.sort, AdminTeamSort.created);
      expect(admin.teamQueries.last.ascending, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a phone, Sort by and the direction button sort it', (
      tester,
    ) async {
      await open(
        tester,
        '/admin/teams',
        admin: FakeAdminRepository(teams: teamRows()),
        size: const Size(390, 844),
      );
      expect(find.text('Descending'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<AdminTeamSort>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name').last);
      await tester.pumpAndSettle();
      expect(shownNames(tester), ['Hail', 'Lightning', 'Thunder']);
      await tester.tap(find.text('Ascending'));
      await tester.pumpAndSettle();
      expect(shownNames(tester), ['Thunder', 'Lightning', 'Hail']);
      expect(tester.takeException(), isNull);
    });
  });

  group('audit log (ADMIN-6)', () {
    AuditEntry entry(
      String id,
      String actor,
      String action, {
      required int hoursAgo,
      String? team,
      String target = 'group',
    }) => AuditEntry(
      id: id,
      actorId: actor,
      action: action,
      groupId: team == null ? null : GroupId(team),
      targetType: target,
      targetId: team ?? 'lee',
      createdAt: now.subtract(Duration(hours: hoursAgo)),
    );

    FakeAdminRepository logged() => FakeAdminRepository(
      audit: [
        entry('e1', 'sam', 'updateGroup', hoursAgo: 3, team: 't1'),
        entry('e2', 'ann', 'deleteUser', hoursAgo: 1, target: 'user'),
        entry('e3', 'bob', 'archiveGroup', hoursAgo: 2, team: 't2'),
      ],
    );

    testWidgets("what the server did by itself is under the app's name, as "
        "it's written now (#120)", (tester) async {
      // The entry stores the old spelling as its actor's id.
      final admin = FakeAdminRepository(
        audit: [entry('e1', 'Battleplan', 'reminderDefaultsOff', hoursAgo: 1)],
      );
      await open(tester, '/admin/audit', admin: admin);
      expect(find.text('BattlePlan'), findsOneWidget);
      expect(find.text('Battleplan'), findsNothing);
    });

    testWidgets('sorts by any column either way (owner, 2026-11-14)', (
      tester,
    ) async {
      final admin = logged();
      await open(tester, '/admin/audit', admin: admin);
      List<String> actions() => [
        for (final e in grid(tester).rows) (e! as AuditEntry).action,
      ];
      // Newest first.
      expect(actions(), ['deleteUser', 'archiveGroup', 'updateGroup']);
      await tapHeading(tester, 'Action');
      expect(actions(), ['archiveGroup', 'deleteUser', 'updateGroup']);
      await tapHeading(tester, 'Action');
      expect(actions(), ['updateGroup', 'deleteUser', 'archiveGroup']);
      expect(admin.auditFilters.last.sort, AuditSort.action);
      expect(admin.auditFilters.last.ascending, isFalse);
      // Entries for no team come last.
      await tapHeading(tester, 'Team');
      expect(actions(), ['updateGroup', 'archiveGroup', 'deleteUser']);
      await tapHeading(tester, 'When');
      expect(actions(), ['deleteUser', 'archiveGroup', 'updateGroup']);
      expect(admin.auditFilters.last.newestFirst, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a phone, Sort by and the direction button sort it', (
      tester,
    ) async {
      await open(
        tester,
        '/admin/audit',
        admin: logged(),
        size: const Size(390, 844),
      );
      List<String> actions() => [
        for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
          (tile.title! as Text).data!,
      ];
      expect(actions(), ['deleteUser', 'archiveGroup', 'updateGroup']);
      await tester.ensureVisible(find.byType(DropdownButton<AuditSort>));
      await tester.tap(find.byType(DropdownButton<AuditSort>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Action').last);
      await tester.pumpAndSettle();
      expect(actions(), ['archiveGroup', 'deleteUser', 'updateGroup']);
      await tester.ensureVisible(find.text('Ascending'));
      await tester.tap(find.text('Ascending'));
      await tester.pumpAndSettle();
      expect(actions(), ['updateGroup', 'deleteUser', 'archiveGroup']);
      expect(tester.takeException(), isNull);
    });
  });

  group('team detail (ADMIN-3)', () {
    Future<(FakeAdminRepository, FakeMemberRepository)> openTeam(
      WidgetTester tester, {
      Group? group,
      FakeMessageRepository? messageRepo,
    }) async {
      final admin = FakeAdminRepository(
        teams: teamRows(),
        teamDetails: {
          't1': AdminTeamDetail(
            id: const GroupId('t1'),
            ownerName: 'Olive Owner',
            createdAt: now.subtract(const Duration(days: 30)),
            members: [
              testMembership(
                't1',
                'olive',
                role: MemberRole.owner,
                name: 'Olive Owner',
              ),
              testMembership('t1', 'sam', name: 'Sam Rivera'),
            ],
            invites: const [AdminInvite(code: 'K7XPM2QR', useCount: 3)],
            recentMessages: [
              AdminMessage(
                id: 'm1',
                authorName: 'Sam Rivera',
                text: 'Buy cheap pills here',
                createdAt: now.subtract(const Duration(hours: 1)),
              ),
              const AdminMessage(
                id: 'm2',
                authorName: 'Olive Owner',
                photoCount: 2,
              ),
            ],
            eventCount: 4,
            documentCount: 2,
            pollCount: 1,
          ),
        },
      );
      final members = FakeMemberRepository([
        testMembership('a', 'boss', role: MemberRole.owner),
      ]);
      await open(
        tester,
        '/admin/teams/t1',
        admin: admin,
        memberRepo: members,
        messageRepo: messageRepo,
        // Its cards, Tags (#203) among them, fit without scrolling.
        size: tall,
        groupRepo: FakeGroupRepository({
          'a': testGroup('a', 'Home team'),
          't1':
              group ??
              testGroup('t1', 'Thunder').copyWith(
                storageBytes: 212 * bytesPerMb,
                storageQuotaBytes: 500 * bytesPerMb,
              ),
        }),
      );
      return (admin, members);
    }

    testWidgets('shows the team, its people, invites, and content', (
      tester,
    ) async {
      await openTeam(tester);
      expect(find.text('Owner: Olive Owner'), findsOneWidget);
      expect(find.text('Sam Rivera'), findsOneWidget);
      expect(find.text('K7XPM2QR · Used 3 times'), findsOneWidget);
      expect(find.text('4 events · 2 documents · 1 poll'), findsOneWidget);
      expect(find.text('212 MB of 500 MB used'), findsOneWidget);
    });

    testWidgets('recent messages can be reviewed and deleted after asking', (
      tester,
    ) async {
      final messages = FakeMessageRepository();
      await openTeam(tester, messageRepo: messages);
      final pills = find.text('Buy cheap pills here');
      // The page's own list: the rail beside it can scroll too (#39).
      await tester.scrollUntilVisible(
        pills,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(pills, findsOneWidget);
      expect(find.text('2 photos'), findsOneWidget);

      final delete = find.byTooltip('Delete message from Sam Rivera');
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle();
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(messages.deleted, isEmpty);

      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(messages.deleted, ['m1']);
      expect(find.text('Message deleted.'), findsOneWidget);
    });

    testWidgets('archive and suspend ask first, and canceling does nothing', (
      tester,
    ) async {
      final (admin, _) = await openTeam(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Archive team'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);

      // Archive hides the team (#203); Make read-only is the owner's archive.
      await tester.tap(find.widgetWithText(OutlinedButton, 'Archive team'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Archive team'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['hide t1 true']);
      expect(find.text('Team archived.'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Suspend'));
      await tester.pumpAndSettle();
      expect(find.text('Suspend Thunder?'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Spam ring',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Suspend'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'suspend t1 true Spam ring');
      expect(find.text('Team suspended.'), findsOneWidget);
    });

    testWidgets('a suspended team offers Unsuspend', (tester) async {
      final (admin, _) = await openTeam(
        tester,
        group: testGroup('t1', 'Thunder').copyWith(suspendedAt: now),
      );
      expect(find.text('Suspended'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Unsuspend'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Unsuspend'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['suspend t1 false']);
    });

    testWidgets('delete needs the name typed', (tester) async {
      final (admin, _) = await openTeam(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete team'));
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(FilledButton, 'Delete team');
      final field = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.enterText(field, 'Thunde');
      await tester.pump();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.enterText(field, 'Thunder');
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(admin.calls, ['delete t1 Thunder']);
      // Back to the teams list.
      expect(find.text('Search teams by name'), findsOneWidget);
    });

    testWidgets('people: roles and removal, removal asking first', (
      tester,
    ) async {
      final (_, members) = await openTeam(tester);
      // The people are under the Special edition theme card now (#200),
      // past the screen's foot until it's scrolled.
      await tester.ensureVisible(find.byTooltip('Actions for Sam Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Actions for Sam Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make admin'));
      await tester.pumpAndSettle();
      expect(members.calls, ['update sam admin']);

      await tester.tap(find.byTooltip('Actions for Sam Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from team'));
      await tester.pumpAndSettle();
      expect(find.text('Remove Sam Rivera from the team?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Remove from team'));
      await tester.pumpAndSettle();
      expect(members.calls.last, 'remove sam');

      // The owner can't be removed here; ownership moves by transfer.
      await tester.tap(find.byTooltip('Actions for Olive Owner'));
      await tester.pumpAndSettle();
      expect(find.text('Remove from team'), findsNothing);
      expect(find.text('Transfer ownership'), findsNothing);
    });

    testWidgets('storage limit and View team (STORE-6)', (tester) async {
      final groups = FakeGroupRepository({
        'a': testGroup('a', 'Home team'),
        't1': testGroup('t1', 'Thunder'),
      });
      await open(tester, '/admin/teams/t1', groupRepo: groups, size: tall);
      await tester.tap(find.text('Change storage limit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        '2048',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(groups.updates, ['quota t1 2048']);
      // On the default, there's nothing to go back to.
      expect(find.textContaining('Use the default'), findsNothing);
    });

    testWidgets('a team with its own limit goes back to the default '
        '(STORE-6)', (tester) async {
      final groups = FakeGroupRepository({
        'a': testGroup('a', 'Home team'),
        't1': testGroup('t1', 'Thunder').copyWith(
          storageQuotaBytes: 2048 * bytesPerMb,
          storageQuotaCustom: true,
        ),
      });
      await open(tester, '/admin/teams/t1', groupRepo: groups, size: tall);
      await tester.tap(find.text('Change storage limit'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('This team has its own limit'),
        findsOneWidget,
      );
      await tester.tap(find.text('Use the default (200 MB)'));
      await tester.pumpAndSettle();
      expect(groups.updates, ['quota t1 default']);
      expect(find.text('Storage limit is now 200 MB.'), findsOneWidget);
    });
  });

  group("a super admin on a team they aren't on (ADMIN-3)", () {
    FakeGroupRepository youthTeam() => FakeGroupRepository({
      'a': testGroup('a', 'Home team'),
      't1': testGroup('t1', 'Thunder'),
    });
    FakeMemberRepository thunderPeople() => FakeMemberRepository([
      testMembership('a', 'boss', role: MemberRole.owner),
      testMembership('t1', 'olive', role: MemberRole.owner, name: 'Olive'),
      testMembership('t1', 'sam', name: 'Sam Rivera'),
    ]);
    FakePlayerRepository emma() => FakePlayerRepository([
      const Player(
        id: PlayerId('emma'),
        groupId: GroupId('t1'),
        displayName: 'Emma Rodriguez',
        jerseyNumber: '7',
      ),
    ]);

    testWidgets('Team settings has no Color scheme, and its route goes back', (
      tester,
    ) async {
      await open(
        tester,
        '/g/t1/info',
        groupRepo: youthTeam(),
        memberRepo: thunderPeople(),
      );
      expect(find.text('Color scheme'), findsNothing);
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/t1/scheme');
      await tester.pumpAndSettle();
      expect(find.text('Army green'), findsNothing);
    });

    testWidgets('Roster and Member card: owner powers', (tester) async {
      final members = thunderPeople();
      await open(
        tester,
        '/g/t1/team',
        groupRepo: youthTeam(),
        memberRepo: members,
        playerRepo: emma(),
      );
      expect(find.byTooltip('Add players'), findsOneWidget);
      await tester.tap(find.text('Sam Rivera'));
      await tester.pumpAndSettle();
      expect(find.text('Remove from team'), findsOneWidget);
      await tester.tap(find.text('Make admin'));
      await tester.pumpAndSettle();
      expect(members.calls, ['update sam admin']);
    });

    testWidgets('Event: RSVP for a player; Admin settings: owner actions', (
      tester,
    ) async {
      final start = now.add(const Duration(days: 1));
      await open(
        tester,
        '/g/t1/schedule/e/e1',
        groupRepo: youthTeam(),
        memberRepo: thunderPeople(),
        playerRepo: emma(),
        eventRepo: FakeEventRepository([
          Event(
            id: const EventId('e1'),
            groupId: const GroupId('t1'),
            type: EventType.practice,
            title: 'Practice',
            startAt: start,
            endAt: start.add(const Duration(minutes: 90)),
            timeZone: 'America/Chicago',
            createdBy: 'olive',
          ),
        ]),
        size: tall,
      );
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      // On a team, for a player (PLAYER-6).
      expect(find.text('RSVP for a player'), findsOneWidget);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/t1/settings');
      await tester.pumpAndSettle();
      final transfer = find.text('Transfer ownership');
      await tester.ensureVisible(transfer);
      expect(find.text('Owner actions'), findsOneWidget);
      expect(transfer, findsOneWidget);
      // A new season would be the super admin's team (TEAM-16).
      expect(find.text('Start a new season'), findsNothing);
    });

    testWidgets('Invite: reset the link', (tester) async {
      final invites = FakeInviteRepository();
      await open(
        tester,
        '/g/t1/invite',
        memberRepo: thunderPeople(),
        invites: invites,
        size: tall,
      );
      // Reset is in Link settings (#16).
      await tester.tap(find.text('Link settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset link'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reset link'));
      await tester.pumpAndSettle();
      expect(invites.resets, 1);
    });

    testWidgets('Player card: edits go through the audited callable', (
      tester,
    ) async {
      final admin = FakeAdminRepository();
      final players = emma();
      await open(
        tester,
        '/g/t1/team/players/emma',
        admin: admin,
        groupRepo: youthTeam(),
        memberRepo: thunderPeople(),
        playerRepo: players,
      );
      expect(find.text('Remove player'), findsOneWidget);
      expect(find.text('Add a guardian'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit player'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'Emma Rodríguez');
      await tester.enterText(fields.at(1), '8');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['player emma Emma Rodríguez #8']);
      expect(players.calls, isEmpty);

      // A team admin still writes the player directly.
      final own = FakeAdminRepository();
      await open(
        tester,
        '/g/t1/team/players/emma',
        admin: own,
        groupRepo: youthTeam(),
        memberRepo: FakeMemberRepository([
          testMembership('a', 'boss', role: MemberRole.owner),
          testMembership('t1', 'boss', role: MemberRole.admin),
        ]),
        playerRepo: players,
      );
      await tester.tap(find.byTooltip('Edit player'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(players.calls, ['update emma Emma Rodriguez']);
      expect(own.calls, isEmpty);
    });

    testWidgets('Admin settings: edits go through the audited callable', (
      tester,
    ) async {
      final admin = FakeAdminRepository();
      final groups = youthTeam();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: boss),
        admin: admin,
        groupRepo: groups,
        memberRepo: thunderPeople(),
        photoPicker: FakePhotoPicker([
          (bytes: tinyPng, contentType: 'image/png'),
        ])..profilePhoto = tinyPng,
        size: tall,
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/t1/settings');
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Storm');
      // Save comes on once the name changes (#32).
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 name=Storm description=');

      await tester.tap(find.text('Change logo'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 photoPath=groups/t1/avatar/logo0.jpg');
      expect(groups.logosUploaded, 0);

      // The chat look, on its own page (#32).
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.ensureVisible(find.text('Chat look'));
      await tester.tap(find.text('Chat look'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sprinkles'));
      await tester.tap(find.text('Sprinkles'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 chatTheme=pattern');
      await tester.ensureVisible(find.text('Photo'));
      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      expect(
        admin.calls.last,
        'team t1 chatTheme=photo:groups/t1/theme/bg.jpg',
      );
      Navigator.of(tester.element(find.text('Sprinkles'))).pop();
      await tester.pumpAndSettle();

      final allowMaybe = find.text('Allow "Maybe" RSVPs');
      await tester.ensureVisible(allowMaybe);
      await tester.tap(allowMaybe);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 settings');

      // The team's default color scheme (SET-2), on its own page (#32).
      await tester.ensureVisible(find.text('Team color scheme'));
      await tester.tap(find.text('Team color scheme'));
      await tester.pumpAndSettle();
      final army = find.text('Army green');
      await tester.ensureVisible(army);
      await tester.tap(army);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 colorScheme=army');
      Navigator.of(tester.element(army)).pop();
      await tester.pumpAndSettle();

      // Where new members' notifications start (TEAM-5, NOTIF-3).
      final important = find.widgetWithText(ChoiceChip, 'Important only');
      await tester.ensureVisible(important);
      await tester.tap(important);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 newMemberNotificationLevel=important');

      // The ledger turned on (TEAM-17), audited like the rest.
      final ledger = find.widgetWithText(SwitchListTile, 'Ledger');
      await tester.ensureVisible(ledger);
      await tester.tap(ledger);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 ledgerEnabled=true');

      // Fees instead of Dues (#241).
      final fees = find.widgetWithText(
        SwitchListTile,
        'Say Fees instead of Dues',
      );
      await tester.ensureVisible(fees);
      await tester.tap(fees);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 duesAsFees=true');

      // Hide past event reminders turned off (#190).
      final hide = find.widgetWithText(
        SwitchListTile,
        'Hide past event reminders',
      );
      await tester.ensureVisible(hide);
      await tester.tap(hide);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 hidePastReminders=false');

      // How close to an event a player's Can't go tells the coaches
      // (#197).
      final anyTime = find.widgetWithText(ChoiceChip, 'Any time');
      await tester.ensureVisible(anyTime);
      await tester.tap(anyTime);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 notGoingAlertHours=0');

      // Coaches RSVP too turned on (#199), through the server too.
      final coachesRsvp = find.widgetWithText(
        SwitchListTile,
        'Coaches RSVP too',
      );
      await tester.ensureVisible(coachesRsvp);
      await tester.tap(coachesRsvp);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'team t1 coachesRsvp=true');

      // Nothing was written to the team directly, which the rules refuse.
      expect(groups.updates, isEmpty);
      expect(groups.savedTheme, isNull);
    });
  });

  group('users (ADMIN-4)', () {
    AdminUserRow person(
      String uid,
      String name, {
      UserStatus status = UserStatus.active,
      bool superAdmin = false,
    }) => AdminUserRow(
      uid: UserId(uid),
      displayName: name,
      email: '$uid@example.com',
      status: status,
      superAdmin: superAdmin,
      createdAt: now.subtract(const Duration(days: 40)),
    );

    FakeAdminRepository people() => FakeAdminRepository(
      teams: teamRows(),
      users: [
        person('boss', 'Bea Boss', superAdmin: true),
        person('sam', 'Sam Rivera'),
        person('ann', 'Ann Added', status: UserStatus.provisioned),
        person('dan', 'Dan Disabled', status: UserStatus.disabled),
      ],
      userDetails: {
        'sam': AdminUserDetail(
          user: person('sam', 'Sam Rivera'),
          signInMethods: const ['password', 'google.com'],
          teams: const [
            AdminUserTeam(
              groupId: GroupId('t1'),
              name: 'Thunder',
              role: MemberRole.admin,
            ),
          ],
        ),
      },
    );

    testWidgets('details, and every action asks first where it takes away', (
      tester,
    ) async {
      final admin = people();
      await open(tester, '/admin/users/sam', admin: admin);
      expect(
        find.text('Signs in with: Email and password, Google'),
        findsOneWidget,
      );
      expect(find.text('Thunder'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);

      Future<void> act(String button, String confirm) async {
        await tester.tap(find.widgetWithText(OutlinedButton, button));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, confirm));
        await tester.pumpAndSettle();
      }

      await act('Send password reset', 'Send reset link');
      expect(admin.calls, ['reset sam']);
      expect(find.text('Password reset email sent.'), findsOneWidget);

      await act('Sign out of all devices', 'Sign out of all devices');
      expect(admin.calls.last, 'signOut sam');

      await act('Disable', 'Disable');
      expect(admin.calls.last, 'disable sam true');
      // It reloads: now disabled, with Enable.
      expect(find.widgetWithText(OutlinedButton, 'Enable'), findsOneWidget);

      await act('Make super admin', 'Make super admin');
      expect(admin.calls.last, 'superAdmin sam true');
      expect(find.text('Sam Rivera is now a super admin.'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Edit name'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Samantha Rivera',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'rename sam Samantha Rivera');

      await tester.tap(find.widgetWithText(OutlinedButton, 'Add to a team'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lightning'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Admin').last);
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'addToTeam sam t2 admin');

      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, isNot('deleteUser sam'));
      await act('Delete account', 'Delete account');
      expect(admin.calls.last, 'deleteUser sam');
      expect(find.text('Search by name or email'), findsOneWidget);
    });

    testWidgets('revoking your own super admin reports it, then signs out', (
      tester,
    ) async {
      final admin = people();
      admin.users.add(person('ada', 'Ada Admin', superAdmin: true));
      // The server revokes your session with the claim, so the refresh
      // that follows fails and the session ends.
      final auth = FakeAuthRepository(user: boss)..reloadEndsSession = true;
      await pumpApp(
        tester,
        auth: auth,
        admin: admin,
        groups: {'a': testGroup('a', 'Home team')},
        memberships: [testMembership('a', 'boss', role: MemberRole.owner)],
        size: wide,
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/users/boss');
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Remove super admin'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove super admin'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['superAdmin boss false']);
      expect(find.text('Bea Boss is no longer a super admin.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.text('Continue with Google'), findsOneWidget);
    });

    testWidgets('sorts by any column either way (owner, 2026-11-14)', (
      tester,
    ) async {
      final admin = people();
      admin.users
        ..[0] = admin.users[0].copyWith(
          createdAt: now.subtract(const Duration(days: 40)),
          lastActiveAt: now.subtract(const Duration(days: 1)),
        )
        ..[1] = admin.users[1].copyWith(
          createdAt: now.subtract(const Duration(days: 3)),
          lastActiveAt: now.subtract(const Duration(days: 5)),
        )
        ..[2] = admin.users[2].copyWith(
          createdAt: now.subtract(const Duration(days: 1)),
        )
        ..[3] = admin.users[3].copyWith(
          createdAt: now.subtract(const Duration(days: 9)),
          lastActiveAt: now.subtract(const Duration(days: 2)),
        );
      await open(tester, '/admin/users', admin: admin);
      List<String> names() => [
        for (final u in grid(tester).rows) (u! as AdminUserRow).displayName,
      ];

      // Newest joined first, as before.
      expect(names(), ['Ann Added', 'Sam Rivera', 'Dan Disabled', 'Bea Boss']);
      expect(sortedBy(tester), ('Joined', false));
      await tapHeading(tester, 'Name');
      expect(names(), ['Ann Added', 'Bea Boss', 'Dan Disabled', 'Sam Rivera']);
      expect(sortedBy(tester), ('Name', true));
      await tapHeading(tester, 'Name');
      expect(names(), ['Sam Rivera', 'Dan Disabled', 'Bea Boss', 'Ann Added']);
      await tapHeading(tester, 'Status');
      expect(names(), ['Bea Boss', 'Sam Rivera', 'Ann Added', 'Dan Disabled']);
      // A date column starts newest first; Ann has never been active.
      await tapHeading(tester, 'Last active');
      expect(names(), ['Bea Boss', 'Dan Disabled', 'Sam Rivera', 'Ann Added']);
      await tapHeading(tester, 'Last active');
      expect(names(), ['Sam Rivera', 'Dan Disabled', 'Bea Boss', 'Ann Added']);
      await tapHeading(tester, 'Email');
      expect(names(), ['Ann Added', 'Bea Boss', 'Dan Disabled', 'Sam Rivera']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a phone, Sort by and the direction button sort it', (
      tester,
    ) async {
      await open(
        tester,
        '/admin/users',
        admin: people(),
        size: const Size(390, 844),
      );
      // Each row's name leads the words in its title, after the picture
      // (the tags wrap after it, #52).
      List<String> names() => [
        for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
          ((((tile.title! as Row).children.last as Expanded).child as Wrap)
                      .children
                      .first
                  as Text)
              .data!,
      ];
      expect(find.text('Sort by'), findsOneWidget);
      expect(find.text('Descending'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<AdminUserSort>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name').last);
      await tester.pumpAndSettle();
      expect(names(), ['Ann Added', 'Bea Boss', 'Dan Disabled', 'Sam Rivera']);
      expect(find.text('Ascending'), findsOneWidget);
      await tester.tap(find.text('Ascending'));
      await tester.pumpAndSettle();
      expect(names(), ['Sam Rivera', 'Dan Disabled', 'Bea Boss', 'Ann Added']);
      expect(find.text('Descending'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    group('the app each person opened last (#169)', () {
      AdminAppSeen app(
        DevicePlatform platform,
        String version, [
        String build = '',
        Duration age = const Duration(hours: 2),
      ]) => AdminAppSeen(
        platform: platform,
        version: version,
        build: build,
        at: now.subtract(age),
      );

      /// Bea on iOS, Sam on Android, Dan on the web, and Ann on none.
      FakeAdminRepository withApps() {
        final admin = people();
        admin.users
          ..[0] = admin.users[0].copyWith(
            app: app(DevicePlatform.ios, '1.5.4', '661'),
          )
          ..[1] = admin.users[1].copyWith(
            app: app(DevicePlatform.android, '1.5.2', '652'),
          )
          ..[3] = admin.users[3].copyWith(
            app: app(DevicePlatform.web, '1.5.4'),
          );
        return admin;
      }

      List<String> names(WidgetTester tester) => [
        for (final u in grid(tester).rows) (u! as AdminUserRow).displayName,
      ];

      testWidgets('in the table, the column before Tags, which sorts by it', (
        tester,
      ) async {
        await open(tester, '/admin/users', admin: withApps());
        final shown = [
          for (final c in grid(tester).columns)
            if (c.shownByDefault) c.label,
        ];
        expect(shown.skip(shown.length - 2), [
          'App',
          'Tags',
        ], reason: 'the last column but one, before Tags (#203)');
        expect(find.text('iOS 1.5.4 (661)'), findsOneWidget);
        expect(find.text('Android 1.5.2 (652)'), findsOneWidget);
        // A build with no number says only its version; no app, a dash.
        expect(find.text('Web 1.5.4'), findsOneWidget);
        await tapHeading(tester, 'App');
        // Android, iOS, then Web, and nobody's last.
        expect(names(tester), [
          'Sam Rivera',
          'Bea Boss',
          'Dan Disabled',
          'Ann Added',
        ]);
        expect(sortedBy(tester), ('App', true));
        await tapHeading(tester, 'App');
        expect(names(tester), [
          'Dan Disabled',
          'Bea Boss',
          'Sam Rivera',
          'Ann Added',
        ]);
        expect(tester.takeException(), isNull);
      });

      testWidgets('filters to iOS, Android or Web', (tester) async {
        final admin = withApps();
        await open(tester, '/admin/users', admin: admin);
        for (final (chip, name) in [
          ('iOS', 'Bea Boss'),
          ('Android', 'Sam Rivera'),
          ('Web', 'Dan Disabled'),
        ]) {
          await tester.tap(find.widgetWithText(ChoiceChip, chip));
          await tester.pumpAndSettle();
          expect(names(tester), [name], reason: chip);
        }
        await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
        await tester.pumpAndSettle();
        expect(names(tester), hasLength(4));
      });

      testWidgets('on a phone, under the email', (tester) async {
        await open(
          tester,
          '/admin/users',
          admin: withApps(),
          size: const Size(390, 844),
        );
        final tile = find.ancestor(
          of: find.text('sam@example.com'),
          matching: find.byType(ListTile),
        );
        expect(
          find.descendant(of: tile, matching: find.text('Android 1.5.2 (652)')),
          findsOneWidget,
        );
        expect(
          tester.getRect(find.text('Android 1.5.2 (652)')).top,
          greaterThan(tester.getRect(find.text('sam@example.com')).bottom - 1),
        );
        // Ann has none: no line for it.
        expect(
          find.descendant(
            of: find.ancestor(
              of: find.text('ann@example.com'),
              matching: find.byType(ListTile),
            ),
            matching: find.text('—'),
          ),
          findsNothing,
        );
      });

      testWidgets("a person's details list each phone or browser, the last "
          'first', (tester) async {
        final admin = withApps();
        admin.userDetails['sam'] = AdminUserDetail(
          user: admin.users[1],
          apps: [
            app(DevicePlatform.android, '1.5.2', '652'),
            app(DevicePlatform.web, '1.5.4', '662', const Duration(days: 3)),
          ],
        );
        await open(tester, '/admin/users/sam', admin: admin, size: tall);
        expect(find.text('Apps'), findsOneWidget);
        expect(
          find.text(
            "Each phone, tablet or browser they've opened BattlePlan on, "
            'the last first.',
          ),
          findsOneWidget,
        );
        final android = find.text('Android 1.5.2 (652)');
        final web = find.text('Web 1.5.4 (662)');
        expect(android, findsOneWidget);
        expect(web, findsOneWidget);
        expect(
          tester.getRect(web).top,
          greaterThan(tester.getRect(android).bottom),
        );
        expect(find.textContaining('Last opened '), findsNWidgets(2));
        expect(
          find.descendant(
            of: find.ancestor(of: web, matching: find.byType(ListTile)),
            matching: find.byIcon(AppIcons.appOn(DevicePlatform.web)),
          ),
          findsOneWidget,
        );
        // Ann has none yet.
        await open(tester, '/admin/users/ann', admin: admin, size: tall);
        expect(
          find.text(
            "No app recorded yet. Older versions of BattlePlan don't say "
            'which they are.',
          ),
          findsOneWidget,
        );
      });
    });

    testWidgets('create a user with a team and role', (tester) async {
      final admin = people();
      await open(tester, '/admin/users', admin: admin);
      await tester.tap(find.text('Create user').first);
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      // Name and a valid email first.
      await tester.tap(
        find.descendant(
          of: dialog,
          matching: find.widgetWithText(FilledButton, 'Create user'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Enter your name.'), findsOneWidget);
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      final fields = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'Nina New');
      await tester.enterText(fields.at(1), 'nina@example.com');
      await tester.tap(find.text('Add to a team (optional)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thunder').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SegmentedButton<MemberRole>),
          matching: find.text('Admin'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: dialog,
          matching: find.widgetWithText(FilledButton, 'Create user'),
        ),
      );
      await tester.pumpAndSettle();
      expect(admin.calls, ['create nina@example.com Nina New t1 admin']);
      // The new person's page opens.
      expect(find.text('Nina New'), findsWidgets);
      expect(find.text('Added'), findsOneWidget);
    });
  });

  group('reports (ADMIN-5)', () {
    AdminReport report(
      String id, {
      ReportTargetType type = ReportTargetType.message,
    }) => AdminReport(
      id: id,
      groupId: const GroupId('t1'),
      groupName: 'Thunder',
      targetType: type,
      targetId: 'm1',
      reason: ReportReason.harassment,
      subjectId: 'sam',
      subjectName: 'Sam Rivera',
      excerpt: 'You are all terrible',
      reporterId: 'pat',
      reporterName: 'Pat Kim',
      createdAt: now,
    );

    testWidgets('every team, with a required note for each resolution', (
      tester,
    ) async {
      final admin = FakeAdminRepository(
        reports: [
          report('r1'),
          report('r2', type: ReportTargetType.user),
        ],
      );
      await open(tester, '/admin/reports', admin: admin);
      expect(find.text('You are all terrible'), findsNWidgets(2));
      expect(find.text('Reported by Pat Kim'), findsNWidgets(2));
      expect(find.text('Thunder'), findsNWidgets(2));
      // A reported person has no content to delete.
      expect(find.text('Delete message'), findsOneWidget);

      await tester.tap(find.text('Suspend team').first);
      await tester.pumpAndSettle();
      final confirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Suspend team'),
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Repeated abuse',
      );
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(admin.calls, ['resolve r1 suspendTeam Repeated abuse']);
      expect(find.text('Report closed.'), findsOneWidget);
      expect(find.text('Delete message'), findsNothing);

      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Not abuse',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Dismiss'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'resolve r2 dismiss Not abuse');
      expect(find.text('No open reports.'), findsOneWidget);

      // Closed ones keep their note.
      await tester.tap(find.text('Actioned'));
      await tester.pumpAndSettle();
      expect(find.text('Note: Repeated abuse'), findsOneWidget);
    });
  });

  group('platform settings (ADMIN-7)', () {
    testWidgets('the alert emails to super admins can be turned off '
        '(ADMIN-9)', (tester) async {
      final admin = FakeAdminRepository(
        config: const AppConfig(supportEmail: 'help@getbattleplan.app'),
      );
      await open(tester, '/admin/settings', admin: admin, size: tall);
      final alerts = find.widgetWithText(
        SwitchListTile,
        'Email super admins about new accounts and teams',
      );
      await tester.ensureVisible(alerts);
      expect(tester.widget<SwitchListTile>(alerts).value, isTrue);
      await tester.tap(alerts);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(admin.savedConfigs.single.emailAdminAlerts, isFalse);
    });

    testWidgets("sets the color scheme new people see, or the app's own "
        '(#142)', (tester) async {
      final admin = FakeAdminRepository(
        config: const AppConfig(supportEmail: 'help@getbattleplan.app'),
      );
      await open(tester, '/admin/settings', admin: admin, size: tall);
      final scheme = find.byKey(const Key('defaultScheme'));
      await tester.ensureVisible(scheme);
      // None set: the app's own, named.
      expect(
        find.descendant(
          of: scheme,
          matching: find.text("The app's own (Black)"),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('until they pick a color scheme'),
        findsOneWidget,
      );
      await tester.tap(scheme);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light').last);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(admin.savedConfigs.single.defaultScheme, TeamScheme.light);
      // And back to the app's own.
      await tester.ensureVisible(scheme);
      await tester.tap(scheme);
      await tester.pumpAndSettle();
      await tester.tap(find.text("The app's own (Black)").last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(admin.savedConfigs.last.defaultScheme, isNull);
    });

    testWidgets('a save keeps the scheme set before (#142)', (tester) async {
      final admin = FakeAdminRepository(
        config: const AppConfig(
          supportEmail: 'help@getbattleplan.app',
          defaultScheme: TeamScheme.navy,
        ),
      );
      await open(tester, '/admin/settings', admin: admin, size: tall);
      final save = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(admin.savedConfigs.single.defaultScheme, TeamScheme.navy);
      // The website's is another setting, and stays its own.
      expect(admin.savedConfigs.single.websiteScheme, isNull);
    });

    testWidgets("sets the color scheme the website is in, or the website's "
        'own (#192)', (tester) async {
      final admin = FakeAdminRepository(
        config: const AppConfig(supportEmail: 'help@getbattleplan.app'),
      );
      await open(tester, '/admin/settings', admin: admin, size: tall);
      final scheme = find.byKey(const Key('websiteScheme'));
      await tester.ensureVisible(scheme);
      // None set: the website's own, named.
      expect(
        find.descendant(
          of: scheme,
          matching: find.text("The website's own (Army green)"),
        ),
        findsOneWidget,
      );
      expect(find.text('Website color scheme'), findsOneWidget);
      expect(
        find.textContaining('until a visitor taps a color scheme there'),
        findsOneWidget,
      );
      expect(find.textContaining('within about five minutes'), findsOneWidget);
      await tester.tap(scheme);
      await tester.pumpAndSettle();
      // The app's twelve, and the website's own.
      final l10n = AppLocalizationsEn();
      for (final scheme in bootCampSchemes) {
        expect(find.text(scheme.label(l10n)), findsWidgets);
      }
      await tester.tap(find.text('Navy Steel').last);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(admin.savedConfigs.single.websiteScheme, TeamScheme.navy);
      // The scheme new people see in the app is left alone.
      expect(admin.savedConfigs.single.defaultScheme, isNull);
      // And back to the website's own.
      await tester.ensureVisible(scheme);
      await tester.tap(scheme);
      await tester.pumpAndSettle();
      await tester.tap(find.text("The website's own (Army green)").last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(admin.savedConfigs.last.websiteScheme, isNull);
    });

    testWidgets("a save keeps the website's scheme set before, shown as the "
        "scheme it's drawn in (#192)", (tester) async {
      final admin = FakeAdminRepository(
        config: const AppConfig(
          supportEmail: 'help@getbattleplan.app',
          websiteScheme: TeamScheme.sugarrush,
          defaultScheme: TeamScheme.light,
        ),
      );
      await open(tester, '/admin/settings', admin: admin, size: tall);
      final scheme = find.byKey(const Key('websiteScheme'));
      await tester.ensureVisible(scheme);
      expect(
        find.descendant(of: scheme, matching: find.text('Sugar Rush')),
        findsOneWidget,
      );
      final save = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(admin.savedConfigs.single.websiteScheme, TeamScheme.sugarrush);
      expect(admin.savedConfigs.single.defaultScheme, TeamScheme.light);
    });

    testWidgets('saving says how many teams moved to the storage limit '
        '(STORE-1)', (tester) async {
      final admin = FakeAdminRepository(
        config: const AppConfig(supportEmail: 'help@getbattleplan.app'),
      )..teamsMoved = 3;
      await open(tester, '/admin/settings', admin: admin, size: tall);
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Settings saved. 3 teams now have 200 MB of storage.'),
        findsOneWidget,
      );
    });

    testWidgets('a banner needs text, and turning it off removes it', (
      tester,
    ) async {
      final admin = FakeAdminRepository(
        config: const AppConfig(supportEmail: 'help@getbattleplan.app'),
      );
      await open(tester, '/admin/settings', admin: admin, size: tall);
      await tester.tap(find.text('Show a banner to everyone'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter the banner text, up to 280 characters.'),
        findsOneWidget,
      );
      expect(
        find.text('Choose when the banner ends, in the future.'),
        findsOneWidget,
      );
      expect(admin.calls, isEmpty);

      await tester.tap(find.text('Show a banner to everyone'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(admin.savedConfigs.single.announcementBanner, isNull);
    });

    testWidgets('the upload limit and support address take effect', (
      tester,
    ) async {
      final admin = FakeAdminRepository(
        config: const AppConfig(
          maxUploadMb: 2,
          supportEmail: 'help@club.example',
        ),
      );
      final big = Uint8List(3 * bytesPerMb);
      final picker = FakePhotoPicker([
        (bytes: tinyPng, contentType: 'image/png'),
        (bytes: big, contentType: 'image/jpeg'),
      ])..profilePhoto = big;
      final messages = FakeMessageRepository();
      final docs = FakeDocumentRepository([]);
      final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
      final opener = FakeLinkOpener();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        admin: admin,
        groupRepo: groups,
        memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
        messageRepo: messages,
        documentRepo: docs,
        photoPicker: picker,
        fileChooser: FakeFileChooser(
          next: pickedFile('Roster.pdf', 3 * bytesPerMb),
        ),
        linkOpener: opener,
      );
      const tooBig = 'That file is 3.0 MB. Files can be up to 2 MB.';
      Future<void> snackBarGone() async {
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }

      // Chat: the photo under the limit goes; the big one is left out.
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photo library'));
      await tester.pumpAndSettle();
      expect(find.text(tooBig), findsOneWidget);
      // It waits above the box until Send (#26), once the message has gone
      // from over it.
      await snackBarGone();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(messages.photoBatches, [1]);

      // Documents ("Docs" on the phone's tab bar, #64).
      await tester.tap(find.text('Docs'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add a file or link'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Upload file'));
      await tester.pumpAndSettle();
      expect(find.text(tooBig), findsOneWidget);
      expect(docs.upload, isNull);
      await snackBarGone();

      // The team logo.
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/a/settings');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change logo'));
      await tester.pumpAndSettle();
      expect(find.text(tooBig), findsOneWidget);
      expect(groups.logosUploaded, 0);

      // Settings names the support address and writes to it.
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/settings');
      await tester.pumpAndSettle();
      expect(find.text('help@club.example'), findsOneWidget);
      await tester.tap(find.text('Contact support'));
      expect(opener.opened.single, Uri.parse('mailto:help@club.example'));
    });

    testWidgets('a disabled account is told where to write', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        users: FakeUserRepository(status: UserStatus.disabled),
        admin: FakeAdminRepository(
          config: const AppConfig(supportEmail: 'help@club.example'),
        ),
      );
      expect(
        find.text(
          'This account has been disabled. For help, write to '
          'help@club.example.',
        ),
        findsOneWidget,
      );
    });

    test('configProblems matches the server ranges', () {
      final ok = AppConfig(
        supportEmail: 'a@b.co',
        announcementBanner: Announcement(
          text: 'Hi',
          severity: BannerSeverity.info,
          expiresAt: now.add(const Duration(hours: 1)),
        ),
      );
      expect(configProblems(ok, now), isEmpty);
      expect(
        configProblems(
          ok.copyWith(
            maxGroupsCreatedPerUserPerDay: 101,
            defaultStorageQuotaMb: 0,
            maxUploadMb: 11,
            // The day's email budget (#47): 1 to 10000.
            emailsPerDay: 0,
            supportEmail: 'x',
            announcementBanner: Announcement(
              text: 'x' * 281,
              severity: BannerSeverity.info,
              expiresAt: now,
            ),
          ),
          now,
        ),
        ConfigProblem.values.toSet(),
      );
    });
  });

  group('announcement banner (ADMIN-7)', () {
    Future<FakeAdminRepository> openWithBanner(
      WidgetTester tester, {
      BannerSeverity severity = BannerSeverity.info,
      Duration lasts = const Duration(days: 2),
    }) async {
      final admin = FakeAdminRepository(
        config: AppConfig(
          announcementBanner: Announcement(
            text: 'Scheduled maintenance tonight',
            severity: severity,
            expiresAt: DateTime.now().add(lasts),
          ),
        ),
      );
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        admin: admin,
        groups: {'a': testGroup('a', 'Home team')},
        memberships: [testMembership('a', 'coach')],
      );
      return admin;
    }

    testWidgets('everyone signed in sees it, colored by severity', (
      tester,
    ) async {
      await openWithBanner(tester, severity: BannerSeverity.critical);
      expect(find.text('Scheduled maintenance tonight'), findsOneWidget);
      expect(find.byIcon(AppIcons.error), findsOneWidget);
      final banner = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Scheduled maintenance tonight'),
              matching: find.byType(Material),
            )
            .last,
      );
      final scheme = Theme.of(
        tester.element(find.text('Scheduled maintenance tonight')),
      ).colorScheme;
      expect(banner.color, scheme.errorContainer);

      await openWithBanner(tester, severity: BannerSeverity.warning);
      expect(find.byIcon(AppIcons.warning), findsOneWidget);

      // A routine notice is blue raspberry, never the coral of a critical
      // one, with readable text in every scheme.
      await openWithBanner(tester);
      final info = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Scheduled maintenance tonight'),
              matching: find.byType(Material),
            )
            .last,
      );
      final c = GumdropColors.of(
        tester.element(find.text('Scheduled maintenance tonight')),
      );
      expect(info.color, c.blueRaspberry.face);
      expect(info.color, isNot(scheme.errorContainer));
      for (final s in bootCampSchemes) {
        final g = GumdropColors.forScheme(s);
        expect(
          ColorMath.contrast(g.inkOn(g.blueRaspberry), g.blueRaspberry.face),
          greaterThanOrEqualTo(4.5),
          reason: s.name,
        );
      }
    });

    testWidgets('it goes away when it ends, and an ended one never shows', (
      tester,
    ) async {
      await openWithBanner(tester, lasts: const Duration(seconds: 5));
      expect(find.text('Scheduled maintenance tonight'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Scheduled maintenance tonight'), findsNothing);

      await openWithBanner(tester, lasts: const Duration(seconds: -1));
      expect(find.text('Scheduled maintenance tonight'), findsNothing);
    });
  });

  group('View team (ADMIN-3)', () {
    Message message(String id, String text) => Message(
      id: id,
      groupId: const GroupId('t1'),
      authorId: 'sam',
      authorName: 'Sam Rivera',
      type: MessageType.text,
      text: text,
      createdAt: now.subtract(const Duration(minutes: 5)),
    );

    testWidgets('the banner, moderation, the team menu, and an audit entry', (
      tester,
    ) async {
      final admin = FakeAdminRepository();
      final messages = FakeMessageRepository([
        message('m1', 'Buy cheap pills'),
      ]);
      await open(
        tester,
        '/admin/teams/t1',
        admin: admin,
        messageRepo: messages,
        size: const Size(400, 1000),
      );
      await tester.tap(find.text('View team'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Viewing as super admin. You can manage the team, but not post.',
        ),
        findsOneWidget,
      );
      expect(admin.opened, ['t1']);
      expect(find.text('Buy cheap pills'), findsOneWidget);
      expect(find.byType(Composer), findsNothing);
      expect(
        find.text(
          "You're viewing this team as a super admin. You can delete "
          'messages, but not post.',
        ),
        findsOneWidget,
      );
      // Team settings manages it, without Just for you or Leave: this
      // isn't one of their teams.
      await openTeamSettings(tester);
      for (final item in ['Admin settings', 'Media', 'Reports', 'Import']) {
        expect(find.text(item), findsOneWidget, reason: item);
      }
      expect(find.text('Just for you'), findsNothing);
      expect(find.text('Notifications for this team'), findsNothing);
      expect(find.text('Leave Team'), findsNothing);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      // The roster and Invite are on the Team tab, as for its admins.
      await openTeamTab(tester);
      expect(find.text('Invite'), findsOneWidget);
      await openTeamTab(tester, label: 'Chat');

      // The menu offers moderation only.
      await tester.longPress(find.text('Buy cheap pills'));
      await tester.pumpAndSettle();
      expect(find.text('Reply'), findsNothing);
      expect(find.text('Report'), findsNothing);
      expect(find.text('Copy text'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete message'));
      await tester.pumpAndSettle();
      expect(messages.deleted, ['m1']);

      // Documents: no adding, but deleting any.
      await tester.tap(find.text('Docs'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(admin.opened, ['t1']);

      // Back to the team's admin page.
      await tester.tap(find.text('Back to the Super Admin Panel'));
      await tester.pumpAndSettle();
      expect(find.text('View team'), findsOneWidget);
    });

    testWidgets('polls show results without voting; nothing is marked read', (
      tester,
    ) async {
      final polls = FakePollRepository()
        ..put(
          const Poll(
            id: PollId('p1'),
            groupId: GroupId('t1'),
            createdBy: 'sam',
            question: 'Saturday or Sunday?',
            options: [
              PollOption(id: '0', text: 'Saturday'),
              PollOption(id: '1', text: 'Sunday'),
            ],
          ),
        );
      final messages = FakeMessageRepository([
        Message(
          id: 'p1',
          groupId: const GroupId('t1'),
          authorId: 'sam',
          authorName: 'Sam Rivera',
          type: MessageType.poll,
          text: 'Saturday or Sunday?',
          pollId: 'p1',
          createdAt: now.subtract(const Duration(minutes: 5)),
        ),
      ]);
      final members = FakeMemberRepository([
        testMembership('a', 'boss', role: MemberRole.owner),
      ]);
      await open(
        tester,
        '/g/t1/chat',
        messageRepo: messages,
        pollRepo: polls,
        memberRepo: members,
        size: const Size(400, 1000),
      );
      expect(find.textContaining('Viewing as super admin'), findsOneWidget);
      // The newest message is on screen, which marks a member's chat read
      // (CHAT-9); a super admin has no marker on this team.
      expect(find.text('Saturday or Sunday?'), findsWidgets);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(members.reads, isEmpty);

      await tester.tap(find.text('Sunday'));
      await tester.pumpAndSettle();
      expect(polls.votes, isEmpty);
    });

    testWidgets('documents can be edited, pinned, and deleted, not added', (
      tester,
    ) async {
      final docs = FakeDocumentRepository([
        Document(
          id: const DocumentId('d1'),
          groupId: const GroupId('t1'),
          kind: DocumentKind.link,
          name: 'Bad link',
          url: 'https://spam.example.com',
          uploadedBy: 'sam',
          uploaderName: 'Sam Rivera',
          createdAt: now,
        ),
      ]);
      await open(tester, '/g/t1/documents', documentRepo: docs);
      expect(find.textContaining('Viewing as super admin'), findsOneWidget);
      expect(find.text('Bad link'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      await tester.tap(find.byTooltip('Document actions'));
      await tester.pumpAndSettle();
      expect(find.text('Report'), findsNothing);
      expect(find.text('Rename or edit description'), findsOneWidget);
      await tester.tap(find.text('Pin'));
      await tester.pumpAndSettle();
      expect(docs.docs['d1']!.pinned, isTrue);
      await tester.tap(find.byTooltip('Document actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete document'));
      await tester.pumpAndSettle();
      expect(find.text('Bad link'), findsNothing);
    });

    testWidgets("members of a suspended team are told so; they can't read it", (
      tester,
    ) async {
      await open(
        tester,
        '/g/t9/chat',
        user: coach,
        memberRepo: FakeMemberRepository([
          testMembership('a', 'coach'),
          testMembership('t9', 'coach'),
        ]),
      );
      expect(find.text('This team has been suspended.'), findsOneWidget);
    });

    testWidgets('a suspended team is never a dead end: other teams, Settings, '
        'and Sign out are there, and the app opens on a readable team', (
      tester,
    ) async {
      final memberRepo = FakeMemberRepository([
        testMembership('a', 'coach'),
        testMembership('t9', 'coach'),
      ]);
      await open(tester, '/g/t9/chat', user: coach, memberRepo: memberRepo);
      expect(find.text('This team has been suspended.'), findsOneWidget);
      // Never a dead end: back to Teams, with Profile beside it.
      expect(find.byTooltip('Back'), findsOneWidget);
      await tester.tap(find.text('Home team'));
      await tester.pumpAndSettle();
      expect(find.text('This team has been suspended.'), findsNothing);
      expect(find.text('Home team'), findsWidgets);

      // Remembered on the suspended team: '/' skips it.
      final prefs = FakeLocalPrefs()..lastTeamRoute = '/g/t9/schedule';
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        prefs: prefs,
        groupRepo: FakeGroupRepository({'a': testGroup('a', 'Home team')}),
        memberRepo: FakeMemberRepository([
          testMembership('a', 'coach'),
          testMembership('t9', 'coach'),
        ]),
        size: wide,
      );
      await tester.pumpAndSettle();
      expect(find.text('This team has been suspended.'), findsNothing);
      expect(
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .routerDelegate
            .currentConfiguration
            .uri
            .path,
        '/g/a/chat',
      );
    });

    testWidgets('members see the team again once it is unsuspended', (
      tester,
    ) async {
      Future<FakeGroupRepository> suspended() async {
        final groups = FakeGroupRepository({'a': testGroup('a', 'Home team')});
        await open(
          tester,
          '/g/t9/chat',
          user: coach,
          groupRepo: groups,
          memberRepo: FakeMemberRepository([
            testMembership('a', 'coach'),
            testMembership('t9', 'coach'),
          ]),
        );
        expect(find.text('This team has been suspended.'), findsOneWidget);
        // Lifted. Nothing tells members' devices: their read was refused
        // and ended.
        groups.groups['t9'] = testGroup('t9', 'Storm');
        await tester.pump(const Duration(seconds: 5));
        expect(find.text('This team has been suspended.'), findsOneWidget);
        return groups;
      }

      // It's read again after a wait...
      await suspended();
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('This team has been suspended.'), findsNothing);
      expect(find.text('Storm'), findsWidgets);

      // ...or when the app comes back to the foreground.
      await suspended();
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pumpAndSettle();
      expect(find.text('This team has been suspended.'), findsNothing);
      expect(find.text('Storm'), findsWidgets);
    });

    testWidgets("members and other users don't get it", (tester) async {
      await open(tester, '/g/t1/chat', user: coach);
      expect(find.text("You're not a member of this team."), findsOneWidget);
      expect(find.textContaining('Viewing as super admin'), findsNothing);
    });
  });
}
