// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'icon_number_keeper.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Keeps the number on BattlePlan's icon right (#228, NOTIF-12). Pushes
/// change it while the app is closed; this asks the server on start and on
/// return to the app, for whatever a push missed, and takes the number off
/// when nobody is signed in. Started from app.dart.

@ProviderFor(IconNumberKeeper)
final iconNumberKeeperProvider = IconNumberKeeperProvider._();

/// Keeps the number on BattlePlan's icon right (#228, NOTIF-12). Pushes
/// change it while the app is closed; this asks the server on start and on
/// return to the app, for whatever a push missed, and takes the number off
/// when nobody is signed in. Started from app.dart.
final class IconNumberKeeperProvider
    extends $NotifierProvider<IconNumberKeeper, void> {
  /// Keeps the number on BattlePlan's icon right (#228, NOTIF-12). Pushes
  /// change it while the app is closed; this asks the server on start and on
  /// return to the app, for whatever a push missed, and takes the number off
  /// when nobody is signed in. Started from app.dart.
  IconNumberKeeperProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'iconNumberKeeperProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$iconNumberKeeperHash();

  @$internal
  @override
  IconNumberKeeper create() => IconNumberKeeper();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$iconNumberKeeperHash() => r'238f37544d84da085a97d8aeed0102fd9ec72c4a';

/// Keeps the number on BattlePlan's icon right (#228, NOTIF-12). Pushes
/// change it while the app is closed; this asks the server on start and on
/// return to the app, for whatever a push missed, and takes the number off
/// when nobody is signed in. Started from app.dart.

abstract class _$IconNumberKeeper extends $Notifier<void> {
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
