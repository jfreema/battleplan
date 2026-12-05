// The Super Admin Panel's Backups page (SPEC ADMIN-11, #162): where
// backups go and the last nightly run, every backed-up team, a team's
// backups, Back up now, and restoring in place or as a new team.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/backups.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_backups.dart';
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
  const here = 'demo-battleplan';
  const wide = Size(1280, 1400);

  TeamBackup backup(
    String id,
    DateTime at, {
    BackupReason reason = BackupReason.nightly,
  }) => TeamBackup(
    id: id,
    takenAt: at,
    reason: reason,
    bytes: 4096,
    counts: const {'people': 12, 'messages': 340, 'events': 25, 'plays': 1},
    teamName: 'Thunder',
  );

  /// Set up, with Thunder (here) and Hail (deleted), and Thunder's two
  /// backups.
  FakeBackupRepository repo() => FakeBackupRepository(
    status: BackupStatus(
      setUp: true,
      env: here,
      provider: 'S3',
      bucket: 'bp-backups',
      endpointHost: 's3.us-east-1.amazonaws.com',
      lastRun: BackupRun(
        startedAt: DateTime.utc(2026, 12, 5, 8),
        finishedAt: DateTime.utc(2026, 12, 5, 8, 3),
        teams: 2,
      ),
    ),
    environments: [here, 'battleplan-prod'],
    teams: {
      here: [
        BackedUpTeam(
          groupId: const GroupId('t1'),
          name: 'Thunder',
          kind: GroupKind.team,
          sport: Sport.softball,
          lastBackupAt: DateTime.utc(2026, 12, 5, 8),
          live: true,
        ),
        BackedUpTeam(
          groupId: const GroupId('t2'),
          name: 'Hail',
          kind: GroupKind.team,
          lastBackupAt: DateTime.utc(2026, 12, 3, 8),
          live: false,
        ),
      ],
      'battleplan-prod': [
        BackedUpTeam(
          groupId: const GroupId('p1'),
          name: 'Parents',
          kind: GroupKind.group,
          lastBackupAt: DateTime.utc(2026, 12, 5, 8),
        ),
      ],
    },
    backups: {
      '$here/t1': [
        backup('20261205T080000000Z-nightly', DateTime.utc(2026, 12, 5, 8)),
        backup(
          '20261204T150000000Z-manual',
          DateTime.utc(2026, 12, 4, 15),
          reason: BackupReason.manual,
        ),
      ],
      '$here/t2': [
        backup('20261203T080000000Z-nightly', DateTime.utc(2026, 12, 3, 8)),
      ],
    },
  );

  Future<void> open(
    WidgetTester tester,
    String path,
    FakeBackupRepository backups,
  ) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: boss),
      backups: backups,
      groupRepo: FakeGroupRepository({
        'a': testGroup('a', 'Home team'),
        't1': testGroup('t1', 'Thunder'),
      }),
      memberRepo: FakeMemberRepository([
        testMembership('a', boss.uid, role: MemberRole.owner),
      ]),
      size: wide,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  String path(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri
          .toString();

  testWidgets('says when backups are not set up yet', (tester) async {
    await open(tester, '/admin/backups', FakeBackupRepository());
    expect(find.textContaining("Backups aren't set up yet"), findsOneWidget);
    expect(find.text('Back up every team now'), findsNothing);
  });

  testWidgets('lists backed-up teams; Deleted ones are marked', (tester) async {
    final backups = repo();
    await open(tester, '/admin/backups', backups);
    expect(find.textContaining('the S3 bucket bp-backups'), findsOneWidget);
    expect(find.textContaining('2 teams backed up'), findsOneWidget);
    expect(find.text('Thunder'), findsOneWidget);
    expect(find.text('Hail'), findsOneWidget);
    expect(find.text('Deleted'), findsOneWidget);

    // The search narrows the list.
    await tester.enterText(find.byType(TextField), 'hai');
    await tester.pumpAndSettle();
    expect(find.text('Thunder'), findsNothing);
    expect(find.text('Hail'), findsOneWidget);

    // Another environment's backups.
    await tester.tap(find.text('battleplan-prod'));
    await tester.pumpAndSettle();
    expect(find.textContaining("another environment's backups"), findsOne);
    // The search stays as typed: nothing there matches "hai".
    expect(find.text('Parents'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Parents'), findsOneWidget);
    await tester.tap(find.text('Parents'));
    await tester.pumpAndSettle();
    expect(path(tester), '/admin/backups/battleplan-prod/p1');
  });

  testWidgets('Back up every team now asks, then says how it went', (
    tester,
  ) async {
    final backups = repo();
    await open(tester, '/admin/backups', backups);
    await tester.tap(find.text('Back up every team now'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Back up now'));
    await tester.pumpAndSettle();
    expect(backups.runs, 1);
    expect(find.text('4 teams backed up · 1 failed'), findsOneWidget);
  });

  testWidgets('a team page opens its backups; Back up now adds one', (
    tester,
  ) async {
    final backups = repo();
    await open(tester, '/admin/teams/t1', backups);
    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Backups'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Backups'));
    await tester.pumpAndSettle();
    expect(path(tester), '/admin/teams/t1/backups');
    expect(find.text('Restore'), findsNWidgets(2));
    expect(find.textContaining('12 people · 340 messages'), findsNWidgets(2));
    expect(find.textContaining('Nightly'), findsOneWidget);

    await tester.tap(find.text('Back up now'));
    await tester.pumpAndSettle();
    expect(backups.backedUp, [const GroupId('t1')]);
    expect(find.text('Backed up.'), findsOneWidget);
    expect(find.text('Restore'), findsNWidgets(3));
  });

  testWidgets('restores in place once the name is typed', (tester) async {
    final backups = repo()
      ..outcome = const RestoreOutcome(
        groupId: GroupId('t1'),
        created: false,
        safetyBackupId: '20261205T130000000Z-before-restore',
        counts: {'people': 12},
        removed: 3,
        peopleKept: 1,
        peopleLeftOut: 2,
        filesMissing: 1,
      );
    await open(tester, '/admin/backups/$here/t1', backups);
    await tester.tap(find.text('Restore').first);
    await tester.pumpAndSettle();
    expect(find.text('Restore Thunder?'), findsOneWidget);
    expect(find.textContaining('nobody rejoins'), findsOneWidget);

    // Off until the name matches.
    final restore = find.widgetWithText(FilledButton, 'Restore');
    expect(tester.widget<FilledButton>(restore).onPressed, isNull);
    await tester.tap(find.text('Bring back people who left since'));
    await tester.enterText(find.byType(TextField).last, 'Thunder');
    await tester.pumpAndSettle();
    await tester.tap(restore);
    await tester.pumpAndSettle();

    final sent = backups.restores.single;
    expect(sent.env, here);
    expect(sent.target, RestoreTarget.same);
    expect(sent.backupId, '20261205T080000000Z-nightly');
    expect(sent.confirmName, 'Thunder');
    expect(sent.bringBackPeople, isTrue);
    expect(find.text('Thunder is restored'), findsOneWidget);
    expect(find.textContaining('3 things added since'), findsOneWidget);
    expect(find.textContaining('1 person who joined since'), findsOneWidget);
    expect(find.textContaining('2 people who left since'), findsOneWidget);
    expect(find.textContaining("wasn't in the bucket"), findsOneWidget);
    expect(find.textContaining('as it was just before'), findsOneWidget);

    await tester.tap(find.text('Open team'));
    await tester.pumpAndSettle();
    expect(path(tester), '/admin/teams/t1');
  });

  testWidgets('restores a deleted team as a new one with its own name', (
    tester,
  ) async {
    final backups = repo()
      ..outcome = const RestoreOutcome(groupId: GroupId('t9'), created: true);
    await open(tester, '/admin/backups/$here/t2?deleted=1', backups);
    // A deleted team can't be backed up now.
    expect(find.text('Back up now'), findsNothing);
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.textContaining('The team was deleted'), findsOneWidget);
    expect(find.text('Bring back people who left since'), findsNothing);

    await tester.tap(find.text('Restore as a new team'));
    await tester.pumpAndSettle();
    expect(find.text('Thunder (restored)'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Thunder (restored)'),
      'Thunder 2',
    );
    await tester.enterText(find.byType(TextField).last, 'Thunder');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pumpAndSettle();
    final sent = backups.restores.single;
    expect(sent.target, RestoreTarget.copy);
    expect(sent.newName, 'Thunder 2');
    expect(sent.bringBackPeople, isFalse);
    expect(find.text('Thunder 2 is restored'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Thunder 2 is restored'), findsNothing);
  });

  testWidgets('a refused restore says why', (tester) async {
    final backups = repo();
    await open(tester, '/admin/backups/$here/t1', backups);
    await tester.tap(find.text('Restore').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Thunder');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pumpAndSettle();
    expect(find.textContaining('already going'), findsOneWidget);

    backups.failure = const ActionRefused('backups-not-set-up');
    await tester.tap(find.text('Back up now'));
    await tester.pumpAndSettle();
    expect(find.text("Backups aren't set up yet."), findsOneWidget);
  });
}
