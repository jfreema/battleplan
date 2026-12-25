// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bell_clearer.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Kept alive, and to be taken from `ref` before awaiting: the screen is
/// often gone by the time what was done there is saved.

@ProviderFor(bellClearer)
final bellClearerProvider = BellClearerProvider._();

/// Kept alive, and to be taken from `ref` before awaiting: the screen is
/// often gone by the time what was done there is saved.

final class BellClearerProvider
    extends $FunctionalProvider<BellClearer, BellClearer, BellClearer>
    with $Provider<BellClearer> {
  /// Kept alive, and to be taken from `ref` before awaiting: the screen is
  /// often gone by the time what was done there is saved.
  BellClearerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bellClearerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bellClearerHash();

  @$internal
  @override
  $ProviderElement<BellClearer> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BellClearer create(Ref ref) {
    return bellClearer(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BellClearer value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BellClearer>(value),
    );
  }
}

String _$bellClearerHash() => r'aed6920b64d15445574b73b48cc7704d8ebaeb50';
