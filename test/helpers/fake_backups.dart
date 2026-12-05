import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/backups.dart';

/// A [BackupRepository] for widget tests (ADMIN-11, #162): answers from
/// what it's given and records what it was asked.
class FakeBackupRepository implements BackupRepository {
  new({
    BackupStatus? status,
    List<String>? environments,
    Map<String, List<BackedUpTeam>>? teams,
    Map<String, List<TeamBackup>>? backups,
    this.outcome,
  }) : statusValue =
           status ?? const BackupStatus(setUp: false, env: 'demo-battleplan'),
       environmentsValue = environments,
       teamsByEnv = teams ?? {},
       backupsByTeam = backups ?? {};

  BackupStatus statusValue;
  List<String>? environmentsValue;

  /// Teams by environment.
  final Map<String, List<BackedUpTeam>> teamsByEnv;

  /// Backups by `<env>/<groupId>`.
  final Map<String, List<TeamBackup>> backupsByTeam;

  /// What [restore] answers; null fails it with [failure] or an
  /// [ActionRefused] `restore-running`.
  RestoreOutcome? outcome;

  /// Makes the next calls fail.
  AppFailure? failure;

  final backedUp = <GroupId>[];
  final restores = <RestoreRequest>[];
  int runs = 0;

  void _check() {
    if (failure case final f?) throw f;
  }

  @override
  Future<BackupStatus> status() async {
    _check();
    return statusValue;
  }

  @override
  Future<List<String>> environments() async {
    _check();
    return environmentsValue ?? [statusValue.env];
  }

  @override
  Future<List<BackedUpTeam>> teams(String env) async {
    _check();
    return teamsByEnv[env] ?? const [];
  }

  @override
  Future<List<TeamBackup>> teamBackups(String env, GroupId groupId) async {
    _check();
    return backupsByTeam['$env/${groupId.value}'] ?? const [];
  }

  @override
  Future<TeamBackup> backUpNow(GroupId groupId) async {
    _check();
    backedUp.add(groupId);
    final backup = TeamBackup(
      id: '20261205T120000000Z-manual',
      takenAt: DateTime.utc(2026, 12, 5, 12),
      reason: BackupReason.manual,
      bytes: 2048,
      counts: const {'people': 3},
      teamName: 'Thunder',
    );
    backupsByTeam
        .putIfAbsent('${statusValue.env}/${groupId.value}', () => [])
        .insert(0, backup);
    return backup;
  }

  @override
  Future<BackupRun> runNow() async {
    _check();
    runs++;
    return const BackupRun(teams: 4, failed: 1);
  }

  @override
  Future<RestoreOutcome> restore(RestoreRequest request) async {
    _check();
    restores.add(request);
    return outcome ?? (throw const ActionRefused('restore-running'));
  }
}
