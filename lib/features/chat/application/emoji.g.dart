// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'emoji.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Where the emoji panel's list comes from (#170). Overridden in
/// app/providers.dart.

@ProviderFor(emojiRepository)
final emojiRepositoryProvider = EmojiRepositoryProvider._();

/// Where the emoji panel's list comes from (#170). Overridden in
/// app/providers.dart.

final class EmojiRepositoryProvider
    extends
        $FunctionalProvider<EmojiRepository, EmojiRepository, EmojiRepository>
    with $Provider<EmojiRepository> {
  /// Where the emoji panel's list comes from (#170). Overridden in
  /// app/providers.dart.
  EmojiRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'emojiRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$emojiRepositoryHash();

  @$internal
  @override
  $ProviderElement<EmojiRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  EmojiRepository create(Ref ref) {
    return emojiRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EmojiRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EmojiRepository>(value),
    );
  }
}

String _$emojiRepositoryHash() => r'38507ea37852f3d7123fdbddc431d01007571130';

/// Every emoji the panel offers (#170), made once: the first time the
/// panel opens, or a ":word" is typed.

@ProviderFor(emojiCatalog)
final emojiCatalogProvider = EmojiCatalogProvider._();

/// Every emoji the panel offers (#170), made once: the first time the
/// panel opens, or a ":word" is typed.

final class EmojiCatalogProvider
    extends
        $FunctionalProvider<
          AsyncValue<EmojiCatalog>,
          EmojiCatalog,
          FutureOr<EmojiCatalog>
        >
    with $FutureModifier<EmojiCatalog>, $FutureProvider<EmojiCatalog> {
  /// Every emoji the panel offers (#170), made once: the first time the
  /// panel opens, or a ":word" is typed.
  EmojiCatalogProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'emojiCatalogProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$emojiCatalogHash();

  @$internal
  @override
  $FutureProviderElement<EmojiCatalog> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<EmojiCatalog> create(Ref ref) {
    return emojiCatalog(ref);
  }
}

String _$emojiCatalogHash() => r'5ee15d569633ed12766880bb38d92364cade50ad';

/// The emoji last picked on this device, the latest first (#170).

@ProviderFor(RecentEmojis)
final recentEmojisProvider = RecentEmojisProvider._();

/// The emoji last picked on this device, the latest first (#170).
final class RecentEmojisProvider
    extends $NotifierProvider<RecentEmojis, List<String>> {
  /// The emoji last picked on this device, the latest first (#170).
  RecentEmojisProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentEmojisProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentEmojisHash();

  @$internal
  @override
  RecentEmojis create() => RecentEmojis();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<String>>(value),
    );
  }
}

String _$recentEmojisHash() => r'd314287ebcd22ccaff3a21046d6ff5baa1f11b7c';

/// The emoji last picked on this device, the latest first (#170).

abstract class _$RecentEmojis extends $Notifier<List<String>> {
  List<String> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<List<String>, List<String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<String>, List<String>>,
              List<String>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
