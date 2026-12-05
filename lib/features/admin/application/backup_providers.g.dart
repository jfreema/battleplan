// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backup_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Overridden in app/providers.dart (ADMIN-11, #162).

@ProviderFor(backupRepository)
final backupRepositoryProvider = BackupRepositoryProvider._();

/// Overridden in app/providers.dart (ADMIN-11, #162).

final class BackupRepositoryProvider
    extends
        $FunctionalProvider<
          BackupRepository,
          BackupRepository,
          BackupRepository
        >
    with $Provider<BackupRepository> {
  /// Overridden in app/providers.dart (ADMIN-11, #162).
  BackupRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backupRepositoryHash();

  @$internal
  @override
  $ProviderElement<BackupRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BackupRepository create(Ref ref) {
    return backupRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackupRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackupRepository>(value),
    );
  }
}

String _$backupRepositoryHash() => r'641807a075316e236e10e8d55dbd677671d0b5f9';

/// Whether backups are set up, where they go, and the last nightly run,
/// read when the Backups page opens.

@ProviderFor(backupStatus)
final backupStatusProvider = BackupStatusProvider._();

/// Whether backups are set up, where they go, and the last nightly run,
/// read when the Backups page opens.

final class BackupStatusProvider
    extends
        $FunctionalProvider<
          AsyncValue<BackupStatus>,
          BackupStatus,
          FutureOr<BackupStatus>
        >
    with $FutureModifier<BackupStatus>, $FutureProvider<BackupStatus> {
  /// Whether backups are set up, where they go, and the last nightly run,
  /// read when the Backups page opens.
  BackupStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupStatusProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backupStatusHash();

  @$internal
  @override
  $FutureProviderElement<BackupStatus> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<BackupStatus> create(Ref ref) {
    return backupStatus(ref);
  }
}

String _$backupStatusHash() => r'8ec452d800c9eff222466614c424d9a0d3ef34dd';

/// The environments with backups in the bucket, this one first.

@ProviderFor(backupEnvironments)
final backupEnvironmentsProvider = BackupEnvironmentsProvider._();

/// The environments with backups in the bucket, this one first.

final class BackupEnvironmentsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<String>>,
          List<String>,
          FutureOr<List<String>>
        >
    with $FutureModifier<List<String>>, $FutureProvider<List<String>> {
  /// The environments with backups in the bucket, this one first.
  BackupEnvironmentsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupEnvironmentsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backupEnvironmentsHash();

  @$internal
  @override
  $FutureProviderElement<List<String>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<String>> create(Ref ref) {
    return backupEnvironments(ref);
  }
}

String _$backupEnvironmentsHash() =>
    r'0e17d37f450f9df91fe34066dc54cc326ce91619';

/// The teams with backups in [env], newest backup first.

@ProviderFor(backedUpTeams)
final backedUpTeamsProvider = BackedUpTeamsFamily._();

/// The teams with backups in [env], newest backup first.

final class BackedUpTeamsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<BackedUpTeam>>,
          List<BackedUpTeam>,
          FutureOr<List<BackedUpTeam>>
        >
    with
        $FutureModifier<List<BackedUpTeam>>,
        $FutureProvider<List<BackedUpTeam>> {
  /// The teams with backups in [env], newest backup first.
  BackedUpTeamsProvider._({
    required BackedUpTeamsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'backedUpTeamsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$backedUpTeamsHash();

  @override
  String toString() {
    return r'backedUpTeamsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<BackedUpTeam>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<BackedUpTeam>> create(Ref ref) {
    final argument = this.argument as String;
    return backedUpTeams(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is BackedUpTeamsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$backedUpTeamsHash() => r'06749bc57b057af9c6f12da4fbecb07f2f1c7ba3';

/// The teams with backups in [env], newest backup first.

final class BackedUpTeamsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<BackedUpTeam>>, String> {
  BackedUpTeamsFamily._()
    : super(
        retry: null,
        name: r'backedUpTeamsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The teams with backups in [env], newest backup first.

  BackedUpTeamsProvider call(String env) =>
      BackedUpTeamsProvider._(argument: env, from: this);

  @override
  String toString() => r'backedUpTeamsProvider';
}

/// One team's backups in [env], newest first.

@ProviderFor(teamBackups)
final teamBackupsProvider = TeamBackupsFamily._();

/// One team's backups in [env], newest first.

final class TeamBackupsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<TeamBackup>>,
          List<TeamBackup>,
          FutureOr<List<TeamBackup>>
        >
    with $FutureModifier<List<TeamBackup>>, $FutureProvider<List<TeamBackup>> {
  /// One team's backups in [env], newest first.
  TeamBackupsProvider._({
    required TeamBackupsFamily super.from,
    required (String, GroupId) super.argument,
  }) : super(
         retry: null,
         name: r'teamBackupsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$teamBackupsHash();

  @override
  String toString() {
    return r'teamBackupsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<List<TeamBackup>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<TeamBackup>> create(Ref ref) {
    final argument = this.argument as (String, GroupId);
    return teamBackups(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is TeamBackupsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$teamBackupsHash() => r'1baadc8b9f147ce4f7bebbf0d9c398acd7b8cdf8';

/// One team's backups in [env], newest first.

final class TeamBackupsFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<TeamBackup>>,
          (String, GroupId)
        > {
  TeamBackupsFamily._()
    : super(
        retry: null,
        name: r'teamBackupsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One team's backups in [env], newest first.

  TeamBackupsProvider call(String env, GroupId groupId) =>
      TeamBackupsProvider._(argument: (env, groupId), from: this);

  @override
  String toString() => r'teamBackupsProvider';
}
