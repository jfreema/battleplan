import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/backups.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'backup_providers.g.dart';

/// Overridden in app/providers.dart (ADMIN-11, #162).
@Riverpod(keepAlive: true)
BackupRepository backupRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Whether backups are set up, where they go, and the last nightly run,
/// read when the Backups page opens.
@riverpod
Future<BackupStatus> backupStatus(Ref ref) =>
    ref.watch(backupRepositoryProvider).status();

/// The environments with backups in the bucket, this one first.
@riverpod
Future<List<String>> backupEnvironments(Ref ref) =>
    ref.watch(backupRepositoryProvider).environments();

/// The teams with backups in [env], newest backup first.
@riverpod
Future<List<BackedUpTeam>> backedUpTeams(Ref ref, String env) =>
    ref.watch(backupRepositoryProvider).teams(env);

/// One team's backups in [env], newest first.
@riverpod
Future<List<TeamBackup>> teamBackups(Ref ref, String env, GroupId groupId) =>
    ref.watch(backupRepositoryProvider).teamBackups(env, groupId);
