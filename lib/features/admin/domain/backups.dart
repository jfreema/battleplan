import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';

/// Team backups (SPEC ADMIN-11, #162): each team's settings, people,
/// players, schedule, RSVPs, chat, plays, documents, and dues, saved
/// nightly and on demand to an S3-compatible bucket (Amazon S3 or Wasabi),
/// encrypted, kept 7 days, and restorable by a super admin: in place, as a
/// new team, or into another environment. The server does the work
/// (`functions/src/backups`); this is what the Super Admin Panel's Backups
/// page reads and asks for.

/// Why a backup was taken.
enum BackupReason {
  /// The nightly run, at 2 AM Central.
  nightly,

  /// A super admin's Back up now, or Back up every team now.
  manual,

  /// Taken just before a restore replaced the team, so the restore can be
  /// undone by restoring this one.
  beforeRestore;

  /// The server's name for [raw], or [manual] for one this app doesn't
  /// know.
  static BackupReason parse(Object? raw) => switch (raw) {
    'nightly' => nightly,
    'before-restore' => beforeRestore,
    _ => manual,
  };
}

/// The last nightly run (or Back up every team now) in this environment.
final class BackupRun {
  const new({
    this.startedAt,
    this.finishedAt,
    this.teams = 0,
    this.failed = 0,
    this.pruned = 0,
    this.cutShort = false,
  });

  final DateTime? startedAt;

  /// Null while it's still going, or if it stopped partway.
  final DateTime? finishedAt;

  /// Teams backed up, and teams that failed.
  final int teams;
  final int failed;

  /// Backups deleted for being older than the 7 days kept.
  final int pruned;

  /// It ran out of time before every team; the next run starts where it
  /// stopped.
  final bool cutShort;
}

/// Whether backups are set up and where they go: the provider, bucket,
/// and host, never a key. [env] is this environment's Firebase project ID,
/// the name its backups are filed under in the bucket.
final class BackupStatus {
  const new({
    required this.setUp,
    required this.env,
    this.provider,
    this.bucket,
    this.endpointHost,
    this.retentionDays = 7,
    this.lastRun,
  });

  final bool setUp;
  final String env;

  /// "S3" or "Wasabi", as the setup named it.
  final String? provider;
  final String? bucket;
  final String? endpointHost;
  final int retentionDays;
  final BackupRun? lastRun;
}

/// A team with backups in an environment's part of the bucket.
final class BackedUpTeam {
  const new({
    required this.groupId,
    required this.name,
    required this.kind,
    required this.lastBackupAt,
    this.sport,
    this.live,
  });

  /// Its ID where it was backed up, which may be another environment.
  final GroupId groupId;
  final String name;
  final GroupKind kind;
  final Sport? sport;
  final DateTime lastBackupAt;

  /// In this environment, whether the team is still here (false once it's
  /// deleted); null for another environment's teams.
  final bool? live;
}

/// What a backup holds, counted: the keys are the server's (people,
/// players, messages, events, polls, plays, documents, dues, files).
typedef BackupCounts = Map<String, int>;

/// One of a team's backups.
final class TeamBackup {
  const new({
    required this.id,
    required this.takenAt,
    required this.reason,
    required this.bytes,
    required this.counts,
    required this.teamName,
  });

  /// The name the server knows it by: its time and why it was taken.
  final String id;
  final DateTime takenAt;
  final BackupReason reason;

  /// Its size in the bucket, its files (photos, documents) not counted:
  /// each file is kept once, however many backups list it.
  final int bytes;
  final BackupCounts counts;

  /// The team's name when it was taken: what a restore asks to have typed.
  final String teamName;
}

/// Where a restore goes.
enum RestoreTarget {
  /// Over the team itself, keeping its ID: everyone stays in and nobody
  /// rejoins. A deleted team comes back where it was.
  same,

  /// A new team, alongside any that's there, with new IDs throughout.
  copy,
}

/// A restore's choices (ADMIN-11).
final class RestoreRequest {
  const new({
    required this.env,
    required this.groupId,
    required this.backupId,
    required this.target,
    required this.confirmName,
    this.newName,
    this.bringBackPeople = false,
  });

  /// The environment the backup came from, and the team's ID there.
  final String env;
  final GroupId groupId;
  final String backupId;
  final RestoreTarget target;

  /// The backup's team name, typed to confirm.
  final String confirmName;

  /// The new team's name, for [RestoreTarget.copy].
  final String? newName;

  /// Also bring back people who left the team since the backup. Off by
  /// default: someone who left, or was removed, stays out.
  final bool bringBackPeople;
}

/// How a restore went.
final class RestoreOutcome {
  const new({
    required this.groupId,
    required this.created,
    this.safetyBackupId,
    this.counts = const {},
    this.removed = 0,
    this.filesRestored = 0,
    this.filesMissing = 0,
    this.peopleKept = 0,
    this.peopleLeftOut = 0,
    this.peopleGone = 0,
    this.peopleAdded = 0,
  });

  /// The team restored, in this environment.
  final GroupId groupId;

  /// The team wasn't here: it was deleted, came from another environment,
  /// or is a new copy.
  final bool created;

  /// The backup taken of the team just before, when it was here.
  final String? safetyBackupId;
  final BackupCounts counts;

  /// Things made since the backup, taken away.
  final int removed;
  final int filesRestored;

  /// Files the backup listed that the bucket no longer had.
  final int filesMissing;

  /// People who joined since, kept.
  final int peopleKept;

  /// People who left since, kept out.
  final int peopleLeftOut;

  /// People whose accounts were deleted since, kept out.
  final int peopleGone;

  /// People with no account in this environment, added as accounts that
  /// sign in with their email (another environment's backup).
  final int peopleAdded;
}

/// The Backups page's calls, each an op of the server's `backups`
/// callable, for super admins only.
abstract interface class BackupRepository {
  Future<BackupStatus> status();

  /// The environments with backups in the bucket, this one first.
  Future<List<String>> environments();

  /// The teams with backups in [env], newest backup first.
  Future<List<BackedUpTeam>> teams(String env);

  /// One team's backups, newest first.
  Future<List<TeamBackup>> teamBackups(String env, GroupId groupId);

  /// Backs up one of this environment's teams now.
  Future<TeamBackup> backUpNow(GroupId groupId);

  /// Runs the nightly backups now.
  Future<BackupRun> runNow();

  Future<RestoreOutcome> restore(RestoreRequest request);
}
