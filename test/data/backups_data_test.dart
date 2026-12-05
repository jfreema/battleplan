// Data-layer tests (SPEC §8.1): the Backups page's callable (ADMIN-11,
// #162).
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/data/functions_backup_repository.dart';
import 'package:battleplan/features/admin/domain/backups.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_functions.dart';

const _g = GroupId('g1');

void main() {
  late FakeFunctions functions;
  late FunctionsBackupRepository repo;

  setUp(() {
    functions = FakeFunctions();
    repo = FunctionsBackupRepository(functions);
  });

  test('calls one backups callable with the op and its data', () async {
    await repo.status();
    await repo.teams('demo-battleplan');
    expect(
      [for (final (name, _) in functions.sent) name],
      ['backups', 'backups'],
    );
    expect(
      [for (final (_, data) in functions.sent) data],
      [
        {'op': 'status', 'data': <String, Object?>{}},
        {
          'op': 'teams',
          'data': {'env': 'demo-battleplan'},
        },
      ],
    );
  });

  test('reads whether backups are set up, and the last run', () async {
    functions.handlers['backups.status'] = (_) => {
      'setUp': true,
      'provider': 'Wasabi',
      'bucket': 'bp-backups',
      'endpointHost': 's3.us-east-1.wasabisys.com',
      'env': 'battleplan-prod',
      'retentionDays': 7,
      'lastRun': {
        'startedAt': '2026-12-05T08:00:00.000Z',
        'finishedAt': null,
        'teams': 40,
        'failed': 2,
        'pruned': 80,
        'cutShort': true,
      },
    };
    final s = await repo.status();
    expect(s.setUp, isTrue);
    expect(s.provider, 'Wasabi');
    expect(s.bucket, 'bp-backups');
    expect(s.endpointHost, 's3.us-east-1.wasabisys.com');
    expect(s.env, 'battleplan-prod');
    expect(s.lastRun!.startedAt!.toUtc(), DateTime.utc(2026, 12, 5, 8));
    expect(s.lastRun!.finishedAt, isNull);
    expect(s.lastRun!.teams, 40);
    expect(s.lastRun!.failed, 2);
    expect(s.lastRun!.pruned, 80);
    expect(s.lastRun!.cutShort, isTrue);

    functions.handlers['backups.status'] = (_) => {
      'setUp': false,
      'provider': null,
      'env': 'demo-battleplan',
      'lastRun': null,
    };
    final off = await repo.status();
    expect(off.setUp, isFalse);
    expect(off.provider, isNull);
    expect(off.retentionDays, 7);
    expect(off.lastRun, isNull);
  });

  test("lists environments, teams, and a team's backups", () async {
    functions.handlers['backups.environments'] = (_) => {
      'env': 'battleplan-dev-ecce4',
      'environments': ['battleplan-dev-ecce4', 'battleplan-prod', 7, ''],
    };
    expect(await repo.environments(), [
      'battleplan-dev-ecce4',
      'battleplan-prod',
    ]);

    functions.handlers['backups.teams'] = (_) => {
      'rows': [
        {
          'groupId': 'g1',
          'name': 'Thunder',
          'kind': 'team',
          'sport': 'softball',
          'lastBackupAt': '2026-12-05T08:00:00.000Z',
          'live': false,
        },
        {
          'groupId': 'g2',
          'name': 'Parents',
          'kind': 'group',
          'sport': null,
          'lastBackupAt': '2026-12-04T08:00:00.000Z',
          'live': null,
        },
        {'name': 'No ID'},
      ],
    };
    final teams = await repo.teams('battleplan-prod');
    expect(teams, hasLength(2));
    expect(teams.first.groupId, _g);
    expect(teams.first.sport, Sport.softball);
    expect(teams.first.kind, GroupKind.team);
    expect(teams.first.live, isFalse);
    expect(teams.first.lastBackupAt.toUtc(), DateTime.utc(2026, 12, 5, 8));
    expect(teams.last.kind, GroupKind.group);
    expect(teams.last.sport, isNull);
    expect(teams.last.live, isNull);

    functions.handlers['backups.teamBackups'] = (_) => {
      'rows': [
        {
          'id': '20261205T080000000Z-nightly',
          'takenAt': '2026-12-05T08:00:00.000Z',
          'reason': 'nightly',
          'bytes': 4096,
          'counts': {'people': 12, 'messages': 340, 'odd': 'x'},
          'team': {'name': 'Thunder', 'kind': 'team', 'sport': 'softball'},
        },
        {
          'id': '20261204T120000000Z-before-restore',
          'takenAt': '2026-12-04T12:00:00.000Z',
          'reason': 'before-restore',
          'team': <String, Object?>{},
        },
      ],
    };
    final rows = await repo.teamBackups('battleplan-prod', _g);
    expect(functions.lastData('backups.teamBackups'), {
      'env': 'battleplan-prod',
      'groupId': 'g1',
    });
    expect(rows.first.reason, BackupReason.nightly);
    expect(rows.first.bytes, 4096);
    expect(rows.first.counts, {'people': 12, 'messages': 340});
    expect(rows.first.teamName, 'Thunder');
    expect(rows.last.reason, BackupReason.beforeRestore);
    expect(rows.last.counts, isEmpty);
    expect(BackupReason.parse('manual'), BackupReason.manual);
    expect(BackupReason.parse('later'), BackupReason.manual);
  });

  test('backs up a team, or every team, now', () async {
    functions.handlers['backups.backUpNow'] = (_) => {
      'id': '20261205T120000000Z-manual',
      'takenAt': '2026-12-05T12:00:00.000Z',
      'reason': 'manual',
      'bytes': 10,
      'counts': {'people': 3},
      'team': {'name': 'Thunder'},
    };
    final b = await repo.backUpNow(_g);
    expect(functions.lastData('backups.backUpNow'), {'groupId': 'g1'});
    expect(b.reason, BackupReason.manual);
    expect(b.takenAt.toUtc(), DateTime.utc(2026, 12, 5, 12));

    functions.handlers['backups.runNow'] = (_) => {
      'setUp': true,
      'teams': 4,
      'failed': 1,
      'pruned': 2,
      'cutShort': false,
    };
    final run = await repo.runNow();
    expect(run.teams, 4);
    expect(run.failed, 1);
    expect(run.pruned, 2);
    expect(run.startedAt, isNull);
  });

  test('restores in place or as a new team, and reads how it went', () async {
    functions.handlers['backups.restore'] = (_) => {
      'groupId': 'g1',
      'created': false,
      'safetyBackupId': '20261205T130000000Z-before-restore',
      'counts': {'people': 12},
      'removed': 5,
      'filesRestored': 3,
      'filesMissing': 1,
      'peopleKept': 2,
      'peopleLeftOut': 1,
      'peopleGone': 1,
      'peopleAdded': 0,
    };
    final done = await repo.restore(
      const RestoreRequest(
        env: 'battleplan-prod',
        groupId: _g,
        backupId: '20261205T080000000Z-nightly',
        target: RestoreTarget.same,
        confirmName: ' Thunder ',
        bringBackPeople: true,
      ),
    );
    expect(functions.lastData('backups.restore'), {
      'env': 'battleplan-prod',
      'groupId': 'g1',
      'backupId': '20261205T080000000Z-nightly',
      'target': 'same',
      'bringBackPeople': true,
      'confirmName': 'Thunder',
    });
    expect(done.groupId, _g);
    expect(done.created, isFalse);
    expect(done.safetyBackupId, isNotNull);
    expect(done.counts, {'people': 12});
    expect(done.removed, 5);
    expect(done.filesRestored, 3);
    expect(done.filesMissing, 1);
    expect(done.peopleKept, 2);
    expect(done.peopleLeftOut, 1);
    expect(done.peopleGone, 1);
    expect(done.peopleAdded, 0);

    functions.handlers['backups.restore'] = (_) => {
      'groupId': 'g9',
      'created': true,
      'safetyBackupId': null,
    };
    final copy = await repo.restore(
      const RestoreRequest(
        env: 'battleplan-prod',
        groupId: _g,
        backupId: '20261205T080000000Z-nightly',
        target: RestoreTarget.copy,
        confirmName: 'Thunder',
        newName: ' Thunder (restored) ',
      ),
    );
    expect(functions.lastData('backups.restore'), {
      'env': 'battleplan-prod',
      'groupId': 'g1',
      'backupId': '20261205T080000000Z-nightly',
      'target': 'new',
      'newName': 'Thunder (restored)',
      'bringBackPeople': false,
      'confirmName': 'Thunder',
    });
    expect(copy.groupId, const GroupId('g9'));
    expect(copy.created, isTrue);
    expect(copy.safetyBackupId, isNull);
  });

  test("the server's refusals become failures the page explains", () async {
    Future<void> refused(String code, String message, Matcher matcher) async {
      functions.fail('backups.status', code, message);
      await expectLater(repo.status(), throwsA(matcher));
    }

    bool reason(Object? e, String r) => e is ActionRefused && e.reason == r;
    await refused(
      'failed-precondition',
      'backups-not-set-up',
      predicate((e) => reason(e, 'backups-not-set-up')),
    );
    await refused(
      'invalid-argument',
      'name-mismatch',
      predicate((e) => reason(e, 'name-mismatch')),
    );
    await refused(
      'invalid-argument',
      'bad-name',
      predicate((e) => reason(e, 'bad-name')),
    );
    await refused(
      'internal',
      'restore-incomplete',
      predicate((e) => reason(e, 'restore-incomplete')),
    );
    await refused('invalid-argument', 'bad input', isA<InvalidInput>());
    await refused('permission-denied', 'no', isA<PermissionDenied>());
    await refused('not-found', 'No such backup.', isA<NotFound>());
    await refused('deadline-exceeded', 'slow', isA<Offline>());
    await refused('internal', 'boom', isA<UnknownFailure>());
  });
}
