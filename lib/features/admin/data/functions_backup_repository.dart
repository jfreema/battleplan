import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/backups.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// The Backups page's calls (ADMIN-11, #162), each an op of the server's
/// `backups` callable (`functions/src/backups`), which only super admins
/// may use. Times arrive as ISO 8601.
class FunctionsBackupRepository implements BackupRepository {
  new(this._functions);

  final FirebaseFunctions _functions;

  /// A list can open one small file per team in the bucket.
  static const _readTimeout = Duration(minutes: 2);

  /// The server gives a backup or a restore 9 minutes; the app waits a
  /// little longer, so it hears how it ended.
  static const _workTimeout = Duration(minutes: 9, seconds: 30);

  /// Runs [op] of the `backups` callable with [data].
  Future<Map<String, dynamic>> _call(
    String op, [
    Map<String, Object?> data = const {},
    Duration timeout = _readTimeout,
  ]) async {
    try {
      final r = await _functions
          .httpsCallable(
            'backups',
            options: HttpsCallableOptions(timeout: timeout),
          )
          .call<Object?>({'op': op, 'data': data});
      return _map(r.data);
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch ((e.code, message)) {
        // Refusals the page explains: not set up yet, a restore already
        // going, the team being deleted, the typed name not matching.
        (
          'invalid-argument',
          final reason? && ('name-mismatch' || 'bad-name'),
        ) =>
          ActionRefused(reason),
        ('failed-precondition', final reason?) => ActionRefused(reason),
        // Some of a restore's writes failed: the team is part restored,
        // and restoring again from the same backup finishes it.
        ('internal', 'restore-incomplete') => const ActionRefused(
          'restore-incomplete',
        ),
        ('invalid-argument' || 'failed-precondition', _) => InvalidInput(
          message,
        ),
        ('permission-denied' || 'unauthenticated', _) => PermissionDenied(
          message,
        ),
        ('not-found', _) => NotFound(message),
        ('unavailable' || 'deadline-exceeded', _) => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Future<BackupStatus> status() async {
    final r = await _call('status');
    final run = r['lastRun'];
    return BackupStatus(
      setUp: r['setUp'] == true,
      env: _str(r['env']),
      provider: _strOrNull(r['provider']),
      bucket: _strOrNull(r['bucket']),
      endpointHost: _strOrNull(r['endpointHost']),
      retentionDays: r['retentionDays'] is num ? _int(r['retentionDays']) : 7,
      lastRun: run is Map ? _run(_map(run)) : null,
    );
  }

  @override
  Future<List<String>> environments() async {
    final r = await _call('environments');
    return [
      for (final e in _list(r['environments']))
        if (e is String && e.isNotEmpty) e,
    ];
  }

  @override
  Future<List<BackedUpTeam>> teams(String env) async {
    final r = await _call('teams', {'env': env});
    return [
      for (final row in _list(r['rows']))
        if (_map(row) case final m when _str(m['groupId']).isNotEmpty)
          BackedUpTeam(
            groupId: GroupId(_str(m['groupId'])),
            name: _str(m['name']),
            kind: GroupKind.tryParse(_strOrNull(m['kind'])) ?? GroupKind.team,
            sport: Sport.tryParse(_strOrNull(m['sport'])),
            lastBackupAt: _date(m['lastBackupAt']),
            live: m['live'] is bool ? m['live'] as bool : null,
          ),
    ];
  }

  @override
  Future<List<TeamBackup>> teamBackups(String env, GroupId groupId) async {
    final r = await _call('teamBackups', {
      'env': env,
      'groupId': groupId.value,
    });
    return [for (final row in _list(r['rows'])) _backup(_map(row))];
  }

  @override
  Future<TeamBackup> backUpNow(GroupId groupId) async => _backup(
    await _call('backUpNow', {'groupId': groupId.value}, _workTimeout),
  );

  @override
  Future<BackupRun> runNow() async =>
      _run(await _call('runNow', const {}, _workTimeout));

  @override
  Future<RestoreOutcome> restore(RestoreRequest request) async {
    final r = await _call('restore', {
      'env': request.env,
      'groupId': request.groupId.value,
      'backupId': request.backupId,
      'target': switch (request.target) {
        RestoreTarget.same => 'same',
        RestoreTarget.copy => 'new',
      },
      'newName': ?request.newName?.trim(),
      'bringBackPeople': request.bringBackPeople,
      'confirmName': request.confirmName.trim(),
    }, _workTimeout);
    return RestoreOutcome(
      groupId: GroupId(_str(r['groupId'])),
      created: r['created'] == true,
      safetyBackupId: _strOrNull(r['safetyBackupId']),
      counts: _counts(r['counts']),
      removed: _int(r['removed']),
      filesRestored: _int(r['filesRestored']),
      filesMissing: _int(r['filesMissing']),
      peopleKept: _int(r['peopleKept']),
      peopleLeftOut: _int(r['peopleLeftOut']),
      peopleGone: _int(r['peopleGone']),
      peopleAdded: _int(r['peopleAdded']),
    );
  }
}

TeamBackup _backup(Map<String, dynamic> r) {
  final team = _map(r['team']);
  return TeamBackup(
    id: _str(r['id']),
    takenAt: _date(r['takenAt']),
    reason: BackupReason.parse(r['reason']),
    bytes: _int(r['bytes']),
    counts: _counts(r['counts']),
    teamName: _str(team['name']),
  );
}

BackupRun _run(Map<String, dynamic> r) => BackupRun(
  startedAt: r['startedAt'] == null ? null : _date(r['startedAt']),
  finishedAt: r['finishedAt'] == null ? null : _date(r['finishedAt']),
  teams: _int(r['teams']),
  failed: _int(r['failed']),
  pruned: _int(r['pruned']),
  cutShort: r['cutShort'] == true,
);

BackupCounts _counts(Object? v) => {
  for (final e in _map(v).entries)
    if (e.value is num) e.key: (e.value as num).toInt(),
};

/// Callable results arrive as `Map<Object?, Object?>`.
Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};

List<Object?> _list(Object? v) => v is List ? v : const [];

String _str(Object? v) => v is String ? v : '';

String? _strOrNull(Object? v) => v is String && v.isNotEmpty ? v : null;

int _int(Object? v) => v is num ? v.toInt() : 0;

/// A time as the server sends it (ISO 8601), in local time; the epoch if
/// it's missing.
DateTime _date(Object? v) =>
    (v is String ? DateTime.tryParse(v)?.toLocal() : null) ??
    DateTime.fromMillisecondsSinceEpoch(0);
