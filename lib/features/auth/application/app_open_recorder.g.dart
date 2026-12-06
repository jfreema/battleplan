// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_open_recorder.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Saves on the person's profile which app this is, its version and build,
/// and when (#169), for the Super Admin Panel's users list and Versions in
/// use (ADMIN-1, ADMIN-4): right after they sign in, at once for a new
/// version or build, and otherwise on start or return to the app at most
/// daily. Only once their account is set up (the terms accepted, AUTH-5).
/// Started from app.dart; a failed write is tried again on the next start
/// or return.

@ProviderFor(AppOpenRecorder)
final appOpenRecorderProvider = AppOpenRecorderProvider._();

/// Saves on the person's profile which app this is, its version and build,
/// and when (#169), for the Super Admin Panel's users list and Versions in
/// use (ADMIN-1, ADMIN-4): right after they sign in, at once for a new
/// version or build, and otherwise on start or return to the app at most
/// daily. Only once their account is set up (the terms accepted, AUTH-5).
/// Started from app.dart; a failed write is tried again on the next start
/// or return.
final class AppOpenRecorderProvider
    extends $NotifierProvider<AppOpenRecorder, void> {
  /// Saves on the person's profile which app this is, its version and build,
  /// and when (#169), for the Super Admin Panel's users list and Versions in
  /// use (ADMIN-1, ADMIN-4): right after they sign in, at once for a new
  /// version or build, and otherwise on start or return to the app at most
  /// daily. Only once their account is set up (the terms accepted, AUTH-5).
  /// Started from app.dart; a failed write is tried again on the next start
  /// or return.
  AppOpenRecorderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appOpenRecorderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appOpenRecorderHash();

  @$internal
  @override
  AppOpenRecorder create() => AppOpenRecorder();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$appOpenRecorderHash() => r'371396be5789724b09da2793ef63699f3b8c7077';

/// Saves on the person's profile which app this is, its version and build,
/// and when (#169), for the Super Admin Panel's users list and Versions in
/// use (ADMIN-1, ADMIN-4): right after they sign in, at once for a new
/// version or build, and otherwise on start or return to the app at most
/// daily. Only once their account is set up (the terms accepted, AUTH-5).
/// Started from app.dart; a failed write is tried again on the next start
/// or return.

abstract class _$AppOpenRecorder extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
