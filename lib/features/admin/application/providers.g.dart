// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Overridden in app/providers.dart.

@ProviderFor(adminRepository)
final adminRepositoryProvider = AdminRepositoryProvider._();

/// Overridden in app/providers.dart.

final class AdminRepositoryProvider
    extends
        $FunctionalProvider<AdminRepository, AdminRepository, AdminRepository>
    with $Provider<AdminRepository> {
  /// Overridden in app/providers.dart.
  AdminRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminRepositoryHash();

  @$internal
  @override
  $ProviderElement<AdminRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AdminRepository create(Ref ref) {
    return adminRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AdminRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AdminRepository>(value),
    );
  }
}

String _$adminRepositoryHash() => r'eb0973e2274b9560dac7ee2791260521326e2911';

/// Where the panel's table layouts are kept (#204): this device's
/// SharedPreferences, wired in app/providers.dart; in memory until then.

@ProviderFor(adminGridLayoutStore)
final adminGridLayoutStoreProvider = AdminGridLayoutStoreProvider._();

/// Where the panel's table layouts are kept (#204): this device's
/// SharedPreferences, wired in app/providers.dart; in memory until then.

final class AdminGridLayoutStoreProvider
    extends
        $FunctionalProvider<
          AdminGridLayoutStore,
          AdminGridLayoutStore,
          AdminGridLayoutStore
        >
    with $Provider<AdminGridLayoutStore> {
  /// Where the panel's table layouts are kept (#204): this device's
  /// SharedPreferences, wired in app/providers.dart; in memory until then.
  AdminGridLayoutStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminGridLayoutStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminGridLayoutStoreHash();

  @$internal
  @override
  $ProviderElement<AdminGridLayoutStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AdminGridLayoutStore create(Ref ref) {
    return adminGridLayoutStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AdminGridLayoutStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AdminGridLayoutStore>(value),
    );
  }
}

String _$adminGridLayoutStoreHash() =>
    r'5fd0fdddf405528edc3d936ffdfce4ceb8025e63';

/// How one of the panel's tables is laid out on this device (#204): the
/// columns shown or hidden in Columns, and the widths they were dragged to.
/// Changes show at once; widths are kept when a drag ends, not on every
/// step of it.

@ProviderFor(AdminGridLayouts)
final adminGridLayoutsProvider = AdminGridLayoutsFamily._();

/// How one of the panel's tables is laid out on this device (#204): the
/// columns shown or hidden in Columns, and the widths they were dragged to.
/// Changes show at once; widths are kept when a drag ends, not on every
/// step of it.
final class AdminGridLayoutsProvider
    extends $NotifierProvider<AdminGridLayouts, AdminGridLayout> {
  /// How one of the panel's tables is laid out on this device (#204): the
  /// columns shown or hidden in Columns, and the widths they were dragged to.
  /// Changes show at once; widths are kept when a drag ends, not on every
  /// step of it.
  AdminGridLayoutsProvider._({
    required AdminGridLayoutsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'adminGridLayoutsProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminGridLayoutsHash();

  @override
  String toString() {
    return r'adminGridLayoutsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AdminGridLayouts create() => AdminGridLayouts();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AdminGridLayout value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AdminGridLayout>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AdminGridLayoutsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminGridLayoutsHash() => r'83be37a120ab0e67ce2b050e9ac9850766c55a18';

/// How one of the panel's tables is laid out on this device (#204): the
/// columns shown or hidden in Columns, and the widths they were dragged to.
/// Changes show at once; widths are kept when a drag ends, not on every
/// step of it.

final class AdminGridLayoutsFamily extends $Family
    with
        $ClassFamilyOverride<
          AdminGridLayouts,
          AdminGridLayout,
          AdminGridLayout,
          AdminGridLayout,
          String
        > {
  AdminGridLayoutsFamily._()
    : super(
        retry: null,
        name: r'adminGridLayoutsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// How one of the panel's tables is laid out on this device (#204): the
  /// columns shown or hidden in Columns, and the widths they were dragged to.
  /// Changes show at once; widths are kept when a drag ends, not on every
  /// step of it.

  AdminGridLayoutsProvider call(String table) =>
      AdminGridLayoutsProvider._(argument: table, from: this);

  @override
  String toString() => r'adminGridLayoutsProvider';
}

/// How one of the panel's tables is laid out on this device (#204): the
/// columns shown or hidden in Columns, and the widths they were dragged to.
/// Changes show at once; widths are kept when a drag ends, not on every
/// step of it.

abstract class _$AdminGridLayouts extends $Notifier<AdminGridLayout> {
  late final _$args = ref.$arg as String;
  String get table => _$args;

  AdminGridLayout build(String table);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AdminGridLayout, AdminGridLayout>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AdminGridLayout, AdminGridLayout>,
              AdminGridLayout,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// Where each of the panel's tables was scrolled sideways when it last
/// went away (#204), by its name. A sort, a filter or a search loads a new
/// list, which builds a new table; it starts where the last one was, so
/// the column just sorted by is still on the screen. Up and down starts at
/// the top, where the new order starts. Not kept past the app closing.

@ProviderFor(adminGridSidewaysAt)
final adminGridSidewaysAtProvider = AdminGridSidewaysAtProvider._();

/// Where each of the panel's tables was scrolled sideways when it last
/// went away (#204), by its name. A sort, a filter or a search loads a new
/// list, which builds a new table; it starts where the last one was, so
/// the column just sorted by is still on the screen. Up and down starts at
/// the top, where the new order starts. Not kept past the app closing.

final class AdminGridSidewaysAtProvider
    extends
        $FunctionalProvider<
          Map<String, double>,
          Map<String, double>,
          Map<String, double>
        >
    with $Provider<Map<String, double>> {
  /// Where each of the panel's tables was scrolled sideways when it last
  /// went away (#204), by its name. A sort, a filter or a search loads a new
  /// list, which builds a new table; it starts where the last one was, so
  /// the column just sorted by is still on the screen. Up and down starts at
  /// the top, where the new order starts. Not kept past the app closing.
  AdminGridSidewaysAtProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminGridSidewaysAtProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminGridSidewaysAtHash();

  @$internal
  @override
  $ProviderElement<Map<String, double>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<String, double> create(Ref ref) {
    return adminGridSidewaysAt(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, double> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, double>>(value),
    );
  }
}

String _$adminGridSidewaysAtHash() =>
    r'a8cec33c1fd67d5d5e7bbd2b265157cc86a3dcd1';

/// Platform settings, live while someone is signed in (ADMIN-7). Signed
/// out, the defaults: `config/app` needs a sign-in to read.

@ProviderFor(appConfig)
final appConfigProvider = AppConfigProvider._();

/// Platform settings, live while someone is signed in (ADMIN-7). Signed
/// out, the defaults: `config/app` needs a sign-in to read.

final class AppConfigProvider
    extends
        $FunctionalProvider<AsyncValue<AppConfig>, AppConfig, Stream<AppConfig>>
    with $FutureModifier<AppConfig>, $StreamProvider<AppConfig> {
  /// Platform settings, live while someone is signed in (ADMIN-7). Signed
  /// out, the defaults: `config/app` needs a sign-in to read.
  AppConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appConfigProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appConfigHash();

  @$internal
  @override
  $StreamProviderElement<AppConfig> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<AppConfig> create(Ref ref) {
    return appConfig(ref);
  }
}

String _$appConfigHash() => r'd1b65630e089e29f4fb7029e8d1ea7dda8320dc8';

/// Every theme in `config/app.themes` (#82), as saved: the Super Admin
/// Panel's Themes page lists them all, even one that's hard to read, so it
/// can be put right. None signed out.

@ProviderFor(allThemes)
final allThemesProvider = AllThemesProvider._();

/// Every theme in `config/app.themes` (#82), as saved: the Super Admin
/// Panel's Themes page lists them all, even one that's hard to read, so it
/// can be put right. None signed out.

final class AllThemesProvider
    extends
        $FunctionalProvider<
          Map<TeamScheme, ThemeOverride>,
          Map<TeamScheme, ThemeOverride>,
          Map<TeamScheme, ThemeOverride>
        >
    with $Provider<Map<TeamScheme, ThemeOverride>> {
  /// Every theme in `config/app.themes` (#82), as saved: the Super Admin
  /// Panel's Themes page lists them all, even one that's hard to read, so it
  /// can be put right. None signed out.
  AllThemesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'allThemesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$allThemesHash();

  @$internal
  @override
  $ProviderElement<Map<TeamScheme, ThemeOverride>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<TeamScheme, ThemeOverride> create(Ref ref) {
    return allThemes(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<TeamScheme, ThemeOverride> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<TeamScheme, ThemeOverride>>(
        value,
      ),
    );
  }
}

String _$allThemesHash() => r'7d3bcdaeb2ec91b16c7838b070ea69c2aa36c5ea';

/// The themes the app draws (#82): [allThemes] but any that's hard to read
/// (#83, `themeReads`), which the editor and the server refused but one saved
/// by hand, or before the checks, could be. What the app root installs in
/// `ThemeCatalog`, and what decides which saved themes the pickers offer
/// and a pick may use.

@ProviderFor(themeOverrides)
final themeOverridesProvider = ThemeOverridesProvider._();

/// The themes the app draws (#82): [allThemes] but any that's hard to read
/// (#83, `themeReads`), which the editor and the server refused but one saved
/// by hand, or before the checks, could be. What the app root installs in
/// `ThemeCatalog`, and what decides which saved themes the pickers offer
/// and a pick may use.

final class ThemeOverridesProvider
    extends
        $FunctionalProvider<
          Map<TeamScheme, ThemeOverride>,
          Map<TeamScheme, ThemeOverride>,
          Map<TeamScheme, ThemeOverride>
        >
    with $Provider<Map<TeamScheme, ThemeOverride>> {
  /// The themes the app draws (#82): [allThemes] but any that's hard to read
  /// (#83, `themeReads`), which the editor and the server refused but one saved
  /// by hand, or before the checks, could be. What the app root installs in
  /// `ThemeCatalog`, and what decides which saved themes the pickers offer
  /// and a pick may use.
  ThemeOverridesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'themeOverridesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$themeOverridesHash();

  @$internal
  @override
  $ProviderElement<Map<TeamScheme, ThemeOverride>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<TeamScheme, ThemeOverride> create(Ref ref) {
    return themeOverrides(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<TeamScheme, ThemeOverride> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<TeamScheme, ThemeOverride>>(
        value,
      ),
    );
  }
}

String _$themeOverridesHash() => r'fee80604dd5c8ed89de07b0d45e440a8f0edb028';

/// Every scheme's changes in `config/app.campThemes` (#88, #91), as saved: the
/// Super Admin Panel's Themes page shows them all, even colors that are
/// hard to read, so they can be put right. None signed out.

@ProviderFor(allCampThemes)
final allCampThemesProvider = AllCampThemesProvider._();

/// Every scheme's changes in `config/app.campThemes` (#88, #91), as saved: the
/// Super Admin Panel's Themes page shows them all, even colors that are
/// hard to read, so they can be put right. None signed out.

final class AllCampThemesProvider
    extends
        $FunctionalProvider<
          Map<TeamScheme, CampTheme>,
          Map<TeamScheme, CampTheme>,
          Map<TeamScheme, CampTheme>
        >
    with $Provider<Map<TeamScheme, CampTheme>> {
  /// Every scheme's changes in `config/app.campThemes` (#88, #91), as saved: the
  /// Super Admin Panel's Themes page shows them all, even colors that are
  /// hard to read, so they can be put right. None signed out.
  AllCampThemesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'allCampThemesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$allCampThemesHash();

  @$internal
  @override
  $ProviderElement<Map<TeamScheme, CampTheme>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<TeamScheme, CampTheme> create(Ref ref) {
    return allCampThemes(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<TeamScheme, CampTheme> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<TeamScheme, CampTheme>>(value),
    );
  }
}

String _$allCampThemesHash() => r'715cdb9cbd273f8117b855ac0a63719e5a404c73';

/// Every scheme's custom colors in the theme editor (#128),
/// `config/app.campCustomColors`, slot by slot. None signed out.

@ProviderFor(campCustomColors)
final campCustomColorsProvider = CampCustomColorsProvider._();

/// Every scheme's custom colors in the theme editor (#128),
/// `config/app.campCustomColors`, slot by slot. None signed out.

final class CampCustomColorsProvider
    extends
        $FunctionalProvider<
          Map<TeamScheme, CampCustomColors>,
          Map<TeamScheme, CampCustomColors>,
          Map<TeamScheme, CampCustomColors>
        >
    with $Provider<Map<TeamScheme, CampCustomColors>> {
  /// Every scheme's custom colors in the theme editor (#128),
  /// `config/app.campCustomColors`, slot by slot. None signed out.
  CampCustomColorsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'campCustomColorsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$campCustomColorsHash();

  @$internal
  @override
  $ProviderElement<Map<TeamScheme, CampCustomColors>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<TeamScheme, CampCustomColors> create(Ref ref) {
    return campCustomColors(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<TeamScheme, CampCustomColors> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<TeamScheme, CampCustomColors>>(
        value,
      ),
    );
  }
}

String _$campCustomColorsHash() => r'73b44152490e2e2dc28fbd6508b405a93b2b685c';

/// The theme editor's colors the app draws (#88): [allCampThemes] but any
/// that's hard to read (`campThemeReads`), which the editor and the server
/// refuse but colors saved by hand could be. What the app root installs in
/// `ThemeCatalog`.

@ProviderFor(campThemes)
final campThemesProvider = CampThemesProvider._();

/// The theme editor's colors the app draws (#88): [allCampThemes] but any
/// that's hard to read (`campThemeReads`), which the editor and the server
/// refuse but colors saved by hand could be. What the app root installs in
/// `ThemeCatalog`.

final class CampThemesProvider
    extends
        $FunctionalProvider<
          Map<TeamScheme, CampTheme>,
          Map<TeamScheme, CampTheme>,
          Map<TeamScheme, CampTheme>
        >
    with $Provider<Map<TeamScheme, CampTheme>> {
  /// The theme editor's colors the app draws (#88): [allCampThemes] but any
  /// that's hard to read (`campThemeReads`), which the editor and the server
  /// refuse but colors saved by hand could be. What the app root installs in
  /// `ThemeCatalog`.
  CampThemesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'campThemesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$campThemesHash();

  @$internal
  @override
  $ProviderElement<Map<TeamScheme, CampTheme>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<TeamScheme, CampTheme> create(Ref ref) {
    return campThemes(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<TeamScheme, CampTheme> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<TeamScheme, CampTheme>>(value),
    );
  }
}

String _$campThemesHash() => r'ee322653a7d43e64871ed1d390c0d8c2b30343b4';

/// The upload limit in bytes for documents and photos (ADMIN-7): the
/// platform setting, capped at the storage rules' limit, which the server
/// enforces whatever this says.

@ProviderFor(maxUploadBytes)
final maxUploadBytesProvider = MaxUploadBytesProvider._();

/// The upload limit in bytes for documents and photos (ADMIN-7): the
/// platform setting, capped at the storage rules' limit, which the server
/// enforces whatever this says.

final class MaxUploadBytesProvider extends $FunctionalProvider<int, int, int>
    with $Provider<int> {
  /// The upload limit in bytes for documents and photos (ADMIN-7): the
  /// platform setting, capped at the storage rules' limit, which the server
  /// enforces whatever this says.
  MaxUploadBytesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'maxUploadBytesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$maxUploadBytesHash();

  @$internal
  @override
  $ProviderElement<int> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int create(Ref ref) {
    return maxUploadBytes(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$maxUploadBytesHash() => r'4fab6562d1eb54acfab7cb65424e8e54f00300e7';

/// What each plan has (#205): its features and limits, from
/// `config/app.plans`, each as the app ships until a super admin changes
/// it. Watched by what a plan decides (Pester mode's switch, the players
/// limit), so a change in the Super Admin Panel's Plans reaches every app
/// at once. As shipped signed out.

@ProviderFor(plans)
final plansProvider = PlansProvider._();

/// What each plan has (#205): its features and limits, from
/// `config/app.plans`, each as the app ships until a super admin changes
/// it. Watched by what a plan decides (Pester mode's switch, the players
/// limit), so a change in the Super Admin Panel's Plans reaches every app
/// at once. As shipped signed out.

final class PlansProvider extends $FunctionalProvider<Plans, Plans, Plans>
    with $Provider<Plans> {
  /// What each plan has (#205): its features and limits, from
  /// `config/app.plans`, each as the app ships until a super admin changes
  /// it. Watched by what a plan decides (Pester mode's switch, the players
  /// limit), so a change in the Super Admin Panel's Plans reaches every app
  /// at once. As shipped signed out.
  PlansProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'plansProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$plansHash();

  @$internal
  @override
  $ProviderElement<Plans> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Plans create(Ref ref) {
    return plans(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Plans value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Plans>(value),
    );
  }
}

String _$plansHash() => r'664170db29cb7619738c8b59b918bbbf26afca2b';

/// Whether the kill switch [which] stops the signed-in person right now
/// (#206, ADMIN-20): it's on, and isn't one that lets super admins through
/// when they're one. Live, so a switch reaches every open app at once.
/// Off signed out, where `config/app` can't be read.

@ProviderFor(switchedOff)
final switchedOffProvider = SwitchedOffFamily._();

/// Whether the kill switch [which] stops the signed-in person right now
/// (#206, ADMIN-20): it's on, and isn't one that lets super admins through
/// when they're one. Live, so a switch reaches every open app at once.
/// Off signed out, where `config/app` can't be read.

final class SwitchedOffProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the kill switch [which] stops the signed-in person right now
  /// (#206, ADMIN-20): it's on, and isn't one that lets super admins through
  /// when they're one. Live, so a switch reaches every open app at once.
  /// Off signed out, where `config/app` can't be read.
  SwitchedOffProvider._({
    required SwitchedOffFamily super.from,
    required KillSwitch super.argument,
  }) : super(
         retry: null,
         name: r'switchedOffProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$switchedOffHash();

  @override
  String toString() {
    return r'switchedOffProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as KillSwitch;
    return switchedOff(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SwitchedOffProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$switchedOffHash() => r'292f2dddc5e6f1b8e49c8ade9d61ec87701ad8d6';

/// Whether the kill switch [which] stops the signed-in person right now
/// (#206, ADMIN-20): it's on, and isn't one that lets super admins through
/// when they're one. Live, so a switch reaches every open app at once.
/// Off signed out, where `config/app` can't be read.

final class SwitchedOffFamily extends $Family
    with $FunctionalFamilyOverride<bool, KillSwitch> {
  SwitchedOffFamily._()
    : super(
        retry: null,
        name: r'switchedOffProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the kill switch [which] stops the signed-in person right now
  /// (#206, ADMIN-20): it's on, and isn't one that lets super admins through
  /// when they're one. Live, so a switch reaches every open app at once.
  /// Off signed out, where `config/app` can't be read.

  SwitchedOffProvider call(KillSwitch which) =>
      SwitchedOffProvider._(argument: which, from: this);

  @override
  String toString() => r'switchedOffProvider';
}

/// Where people write for help (ADMIN-7): the platform setting, or the
/// default address.

@ProviderFor(supportEmail)
final supportEmailProvider = SupportEmailProvider._();

/// Where people write for help (ADMIN-7): the platform setting, or the
/// default address.

final class SupportEmailProvider
    extends $FunctionalProvider<String, String, String>
    with $Provider<String> {
  /// Where people write for help (ADMIN-7): the platform setting, or the
  /// default address.
  SupportEmailProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'supportEmailProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$supportEmailHash();

  @$internal
  @override
  $ProviderElement<String> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String create(Ref ref) {
    return supportEmail(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }
}

String _$supportEmailHash() => r'21258ae4318f2f510a942071be0c91a79f9446af';

/// Announcements dismissed (or ended) this session (ADMIN-7). Each one is
/// its own, so a new or edited banner shows again. A new sign-in starts
/// over.

@ProviderFor(DismissedAnnouncements)
final dismissedAnnouncementsProvider = DismissedAnnouncementsProvider._();

/// Announcements dismissed (or ended) this session (ADMIN-7). Each one is
/// its own, so a new or edited banner shows again. A new sign-in starts
/// over.
final class DismissedAnnouncementsProvider
    extends $NotifierProvider<DismissedAnnouncements, Set<Announcement>> {
  /// Announcements dismissed (or ended) this session (ADMIN-7). Each one is
  /// its own, so a new or edited banner shows again. A new sign-in starts
  /// over.
  DismissedAnnouncementsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dismissedAnnouncementsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dismissedAnnouncementsHash();

  @$internal
  @override
  DismissedAnnouncements create() => DismissedAnnouncements();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<Announcement> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<Announcement>>(value),
    );
  }
}

String _$dismissedAnnouncementsHash() =>
    r'36707dc0d6bb565851c773c3e2676eda13fa508c';

/// Announcements dismissed (or ended) this session (ADMIN-7). Each one is
/// its own, so a new or edited banner shows again. A new sign-in starts
/// over.

abstract class _$DismissedAnnouncements extends $Notifier<Set<Announcement>> {
  Set<Announcement> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Set<Announcement>, Set<Announcement>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Set<Announcement>, Set<Announcement>>,
              Set<Announcement>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The banner to show at the top of the app right now, if any (ADMIN-7):
/// set, not expired, and not dismissed this session. It goes away on its
/// own when it expires.

@ProviderFor(liveAnnouncement)
final liveAnnouncementProvider = LiveAnnouncementProvider._();

/// The banner to show at the top of the app right now, if any (ADMIN-7):
/// set, not expired, and not dismissed this session. It goes away on its
/// own when it expires.

final class LiveAnnouncementProvider
    extends $FunctionalProvider<Announcement?, Announcement?, Announcement?>
    with $Provider<Announcement?> {
  /// The banner to show at the top of the app right now, if any (ADMIN-7):
  /// set, not expired, and not dismissed this session. It goes away on its
  /// own when it expires.
  LiveAnnouncementProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'liveAnnouncementProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$liveAnnouncementHash();

  @$internal
  @override
  $ProviderElement<Announcement?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Announcement? create(Ref ref) {
    return liveAnnouncement(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Announcement? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Announcement?>(value),
    );
  }
}

String _$liveAnnouncementHash() => r'1a35035b1cf3a038ce12bd8055fb8aadd98084ab';

/// Records a super admin opening a team's tabs (ADMIN-3), once while the
/// "Viewing as super admin" banner is up.

@ProviderFor(adminGroupOpened)
final adminGroupOpenedProvider = AdminGroupOpenedFamily._();

/// Records a super admin opening a team's tabs (ADMIN-3), once while the
/// "Viewing as super admin" banner is up.

final class AdminGroupOpenedProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Records a super admin opening a team's tabs (ADMIN-3), once while the
  /// "Viewing as super admin" banner is up.
  AdminGroupOpenedProvider._({
    required AdminGroupOpenedFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'adminGroupOpenedProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminGroupOpenedHash();

  @override
  String toString() {
    return r'adminGroupOpenedProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    final argument = this.argument as GroupId;
    return adminGroupOpened(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AdminGroupOpenedProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminGroupOpenedHash() => r'80ddea8ad505ef2d0b0118853085426e947b098d';

/// Records a super admin opening a team's tabs (ADMIN-3), once while the
/// "Viewing as super admin" banner is up.

final class AdminGroupOpenedFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<void>, GroupId> {
  AdminGroupOpenedFamily._()
    : super(
        retry: null,
        name: r'adminGroupOpenedProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Records a super admin opening a team's tabs (ADMIN-3), once while the
  /// "Viewing as super admin" banner is up.

  AdminGroupOpenedProvider call(GroupId groupId) =>
      AdminGroupOpenedProvider._(argument: groupId, from: this);

  @override
  String toString() => r'adminGroupOpenedProvider';
}

/// ADMIN-1 totals, read when the dashboard opens.

@ProviderFor(adminTotals)
final adminTotalsProvider = AdminTotalsProvider._();

/// ADMIN-1 totals, read when the dashboard opens.

final class AdminTotalsProvider
    extends
        $FunctionalProvider<
          AsyncValue<AdminTotals>,
          AdminTotals,
          FutureOr<AdminTotals>
        >
    with $FutureModifier<AdminTotals>, $FutureProvider<AdminTotals> {
  /// ADMIN-1 totals, read when the dashboard opens.
  AdminTotalsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminTotalsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminTotalsHash();

  @$internal
  @override
  $FutureProviderElement<AdminTotals> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AdminTotals> create(Ref ref) {
    return adminTotals(ref);
  }
}

String _$adminTotalsHash() => r'11a30a9ac06b67df0b4404ef2f951f5332e452b1';

/// ADMIN-13: the oldest version of each app that may still open, read
/// when its page opens.

@ProviderFor(adminMinVersions)
final adminMinVersionsProvider = AdminMinVersionsProvider._();

/// ADMIN-13: the oldest version of each app that may still open, read
/// when its page opens.

final class AdminMinVersionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<MinVersionSettings>,
          MinVersionSettings,
          FutureOr<MinVersionSettings>
        >
    with
        $FutureModifier<MinVersionSettings>,
        $FutureProvider<MinVersionSettings> {
  /// ADMIN-13: the oldest version of each app that may still open, read
  /// when its page opens.
  AdminMinVersionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminMinVersionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminMinVersionsHash();

  @$internal
  @override
  $FutureProviderElement<MinVersionSettings> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<MinVersionSettings> create(Ref ref) {
    return adminMinVersions(ref);
  }
}

String _$adminMinVersionsHash() => r'4f87b24499a15de8d7ce509e6da337a1580776d1';

/// ADMIN-3: one team's people, players, invites, and counts.

@ProviderFor(adminTeam)
final adminTeamProvider = AdminTeamFamily._();

/// ADMIN-3: one team's people, players, invites, and counts.

final class AdminTeamProvider
    extends
        $FunctionalProvider<
          AsyncValue<AdminTeamDetail>,
          AdminTeamDetail,
          FutureOr<AdminTeamDetail>
        >
    with $FutureModifier<AdminTeamDetail>, $FutureProvider<AdminTeamDetail> {
  /// ADMIN-3: one team's people, players, invites, and counts.
  AdminTeamProvider._({
    required AdminTeamFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'adminTeamProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminTeamHash();

  @override
  String toString() {
    return r'adminTeamProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<AdminTeamDetail> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AdminTeamDetail> create(Ref ref) {
    final argument = this.argument as GroupId;
    return adminTeam(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AdminTeamProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminTeamHash() => r'a2e80f99a717851988e5095afcf38f1b6ca66dbf';

/// ADMIN-3: one team's people, players, invites, and counts.

final class AdminTeamFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<AdminTeamDetail>, GroupId> {
  AdminTeamFamily._()
    : super(
        retry: null,
        name: r'adminTeamProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// ADMIN-3: one team's people, players, invites, and counts.

  AdminTeamProvider call(GroupId groupId) =>
      AdminTeamProvider._(argument: groupId, from: this);

  @override
  String toString() => r'adminTeamProvider';
}

/// The teams with a special edition color scheme on (#200), by name, read
/// when the Themes page or a special edition's page opens.

@ProviderFor(adminSpecialTeams)
final adminSpecialTeamsProvider = AdminSpecialTeamsProvider._();

/// The teams with a special edition color scheme on (#200), by name, read
/// when the Themes page or a special edition's page opens.

final class AdminSpecialTeamsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<AdminSpecialTeam>>,
          List<AdminSpecialTeam>,
          FutureOr<List<AdminSpecialTeam>>
        >
    with
        $FutureModifier<List<AdminSpecialTeam>>,
        $FutureProvider<List<AdminSpecialTeam>> {
  /// The teams with a special edition color scheme on (#200), by name, read
  /// when the Themes page or a special edition's page opens.
  AdminSpecialTeamsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminSpecialTeamsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminSpecialTeamsHash();

  @$internal
  @override
  $FutureProviderElement<List<AdminSpecialTeam>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<AdminSpecialTeam>> create(Ref ref) {
    return adminSpecialTeams(ref);
  }
}

String _$adminSpecialTeamsHash() => r'3355d5225bc0ccaef2385f9ba87d28204353b635';

/// How many teams and basic groups are on each plan (#205), read when the
/// Plans page or a plan's page opens.

@ProviderFor(adminPlanCounts)
final adminPlanCountsProvider = AdminPlanCountsProvider._();

/// How many teams and basic groups are on each plan (#205), read when the
/// Plans page or a plan's page opens.

final class AdminPlanCountsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<TeamPlan, int>>,
          Map<TeamPlan, int>,
          FutureOr<Map<TeamPlan, int>>
        >
    with
        $FutureModifier<Map<TeamPlan, int>>,
        $FutureProvider<Map<TeamPlan, int>> {
  /// How many teams and basic groups are on each plan (#205), read when the
  /// Plans page or a plan's page opens.
  AdminPlanCountsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminPlanCountsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminPlanCountsHash();

  @$internal
  @override
  $FutureProviderElement<Map<TeamPlan, int>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<TeamPlan, int>> create(Ref ref) {
    return adminPlanCounts(ref);
  }
}

String _$adminPlanCountsHash() => r'4b4c7f08d3601dba7294bff18e0792b29b13997d';

/// Every tag on teams or on people (#203), A to Z with how many have it:
/// the tag filter's choices and the tag picker's suggestions. Read when
/// a list or a page that shows them opens, and again after a change.

@ProviderFor(adminTags)
final adminTagsProvider = AdminTagsFamily._();

/// Every tag on teams or on people (#203), A to Z with how many have it:
/// the tag filter's choices and the tag picker's suggestions. Read when
/// a list or a page that shows them opens, and again after a change.

final class AdminTagsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<AdminTag>>,
          List<AdminTag>,
          FutureOr<List<AdminTag>>
        >
    with $FutureModifier<List<AdminTag>>, $FutureProvider<List<AdminTag>> {
  /// Every tag on teams or on people (#203), A to Z with how many have it:
  /// the tag filter's choices and the tag picker's suggestions. Read when
  /// a list or a page that shows them opens, and again after a change.
  AdminTagsProvider._({
    required AdminTagsFamily super.from,
    required AdminTagKind super.argument,
  }) : super(
         retry: null,
         name: r'adminTagsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminTagsHash();

  @override
  String toString() {
    return r'adminTagsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<AdminTag>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<AdminTag>> create(Ref ref) {
    final argument = this.argument as AdminTagKind;
    return adminTags(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AdminTagsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminTagsHash() => r'd57d4cfaeb904a4c4acd12cf9b4402172cadb18e';

/// Every tag on teams or on people (#203), A to Z with how many have it:
/// the tag filter's choices and the tag picker's suggestions. Read when
/// a list or a page that shows them opens, and again after a change.

final class AdminTagsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<AdminTag>>, AdminTagKind> {
  AdminTagsFamily._()
    : super(
        retry: null,
        name: r'adminTagsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Every tag on teams or on people (#203), A to Z with how many have it:
  /// the tag filter's choices and the tag picker's suggestions. Read when
  /// a list or a page that shows them opens, and again after a change.

  AdminTagsProvider call(AdminTagKind kind) =>
      AdminTagsProvider._(argument: kind, from: this);

  @override
  String toString() => r'adminTagsProvider';
}

/// ADMIN-4: one person's details.

@ProviderFor(adminUser)
final adminUserProvider = AdminUserFamily._();

/// ADMIN-4: one person's details.

final class AdminUserProvider
    extends
        $FunctionalProvider<
          AsyncValue<AdminUserDetail>,
          AdminUserDetail,
          FutureOr<AdminUserDetail>
        >
    with $FutureModifier<AdminUserDetail>, $FutureProvider<AdminUserDetail> {
  /// ADMIN-4: one person's details.
  AdminUserProvider._({
    required AdminUserFamily super.from,
    required UserId super.argument,
  }) : super(
         retry: null,
         name: r'adminUserProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminUserHash();

  @override
  String toString() {
    return r'adminUserProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<AdminUserDetail> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AdminUserDetail> create(Ref ref) {
    final argument = this.argument as UserId;
    return adminUser(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AdminUserProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminUserHash() => r'30d5f5beb64e6081b64cf3f39fa90a23fa9e4287';

/// ADMIN-4: one person's details.

final class AdminUserFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<AdminUserDetail>, UserId> {
  AdminUserFamily._()
    : super(
        retry: null,
        name: r'adminUserProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// ADMIN-4: one person's details.

  AdminUserProvider call(UserId uid) =>
      AdminUserProvider._(argument: uid, from: this);

  @override
  String toString() => r'adminUserProvider';
}

/// A person's name for the audit log, from their profile (super admins
/// may read any). Their uid until it loads, or if they're gone.

@ProviderFor(adminPersonName)
final adminPersonNameProvider = AdminPersonNameFamily._();

/// A person's name for the audit log, from their profile (super admins
/// may read any). Their uid until it loads, or if they're gone.

final class AdminPersonNameProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, Stream<String?>>
    with $FutureModifier<String?>, $StreamProvider<String?> {
  /// A person's name for the audit log, from their profile (super admins
  /// may read any). Their uid until it loads, or if they're gone.
  AdminPersonNameProvider._({
    required AdminPersonNameFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'adminPersonNameProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminPersonNameHash();

  @override
  String toString() {
    return r'adminPersonNameProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<String?> create(Ref ref) {
    final argument = this.argument as String;
    return adminPersonName(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AdminPersonNameProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminPersonNameHash() => r'00e5fe93682f9ac807cdf72bfb8b0fd8013e8356';

/// A person's name for the audit log, from their profile (super admins
/// may read any). Their uid until it loads, or if they're gone.

final class AdminPersonNameFamily extends $Family
    with $FunctionalFamilyOverride<Stream<String?>, String> {
  AdminPersonNameFamily._()
    : super(
        retry: null,
        name: r'adminPersonNameProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A person's name for the audit log, from their profile (super admins
  /// may read any). Their uid until it loads, or if they're gone.

  AdminPersonNameProvider call(String uid) =>
      AdminPersonNameProvider._(argument: uid, from: this);

  @override
  String toString() => r'adminPersonNameProvider';
}

/// ADMIN-2: teams matching [query], 50 at a time.

@ProviderFor(AdminTeams)
final adminTeamsProvider = AdminTeamsFamily._();

/// ADMIN-2: teams matching [query], 50 at a time.
final class AdminTeamsProvider
    extends $AsyncNotifierProvider<AdminTeams, AdminList<AdminTeamRow>> {
  /// ADMIN-2: teams matching [query], 50 at a time.
  AdminTeamsProvider._({
    required AdminTeamsFamily super.from,
    required AdminTeamQuery super.argument,
  }) : super(
         retry: null,
         name: r'adminTeamsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminTeamsHash();

  @override
  String toString() {
    return r'adminTeamsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AdminTeams create() => AdminTeams();

  @override
  bool operator ==(Object other) {
    return other is AdminTeamsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminTeamsHash() => r'7a0b127702999721750a000b17cdf13cde440dd9';

/// ADMIN-2: teams matching [query], 50 at a time.

final class AdminTeamsFamily extends $Family
    with
        $ClassFamilyOverride<
          AdminTeams,
          AsyncValue<AdminList<AdminTeamRow>>,
          AdminList<AdminTeamRow>,
          FutureOr<AdminList<AdminTeamRow>>,
          AdminTeamQuery
        > {
  AdminTeamsFamily._()
    : super(
        retry: null,
        name: r'adminTeamsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// ADMIN-2: teams matching [query], 50 at a time.

  AdminTeamsProvider call(AdminTeamQuery query) =>
      AdminTeamsProvider._(argument: query, from: this);

  @override
  String toString() => r'adminTeamsProvider';
}

/// ADMIN-2: teams matching [query], 50 at a time.

abstract class _$AdminTeams extends $AsyncNotifier<AdminList<AdminTeamRow>> {
  late final _$args = ref.$arg as AdminTeamQuery;
  AdminTeamQuery get query => _$args;

  FutureOr<AdminList<AdminTeamRow>> build(AdminTeamQuery query);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<AdminList<AdminTeamRow>>,
              AdminList<AdminTeamRow>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<AdminList<AdminTeamRow>>,
                AdminList<AdminTeamRow>
              >,
              AsyncValue<AdminList<AdminTeamRow>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// ADMIN-4: people matching [query], 50 at a time.

@ProviderFor(AdminUsers)
final adminUsersProvider = AdminUsersFamily._();

/// ADMIN-4: people matching [query], 50 at a time.
final class AdminUsersProvider
    extends $AsyncNotifierProvider<AdminUsers, AdminList<AdminUserRow>> {
  /// ADMIN-4: people matching [query], 50 at a time.
  AdminUsersProvider._({
    required AdminUsersFamily super.from,
    required AdminUserQuery super.argument,
  }) : super(
         retry: null,
         name: r'adminUsersProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminUsersHash();

  @override
  String toString() {
    return r'adminUsersProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AdminUsers create() => AdminUsers();

  @override
  bool operator ==(Object other) {
    return other is AdminUsersProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminUsersHash() => r'0bf8d6433580f9a7bde2dfde92066adf3d1c3f88';

/// ADMIN-4: people matching [query], 50 at a time.

final class AdminUsersFamily extends $Family
    with
        $ClassFamilyOverride<
          AdminUsers,
          AsyncValue<AdminList<AdminUserRow>>,
          AdminList<AdminUserRow>,
          FutureOr<AdminList<AdminUserRow>>,
          AdminUserQuery
        > {
  AdminUsersFamily._()
    : super(
        retry: null,
        name: r'adminUsersProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// ADMIN-4: people matching [query], 50 at a time.

  AdminUsersProvider call(AdminUserQuery query) =>
      AdminUsersProvider._(argument: query, from: this);

  @override
  String toString() => r'adminUsersProvider';
}

/// ADMIN-4: people matching [query], 50 at a time.

abstract class _$AdminUsers extends $AsyncNotifier<AdminList<AdminUserRow>> {
  late final _$args = ref.$arg as AdminUserQuery;
  AdminUserQuery get query => _$args;

  FutureOr<AdminList<AdminUserRow>> build(AdminUserQuery query);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<AdminList<AdminUserRow>>,
              AdminList<AdminUserRow>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<AdminList<AdminUserRow>>,
                AdminList<AdminUserRow>
              >,
              AsyncValue<AdminList<AdminUserRow>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// ADMIN-5: reports in [status] from every team, newest first.

@ProviderFor(AdminReports)
final adminReportsProvider = AdminReportsFamily._();

/// ADMIN-5: reports in [status] from every team, newest first.
final class AdminReportsProvider
    extends $AsyncNotifierProvider<AdminReports, AdminList<AdminReport>> {
  /// ADMIN-5: reports in [status] from every team, newest first.
  AdminReportsProvider._({
    required AdminReportsFamily super.from,
    required ReportStatus super.argument,
  }) : super(
         retry: null,
         name: r'adminReportsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminReportsHash();

  @override
  String toString() {
    return r'adminReportsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AdminReports create() => AdminReports();

  @override
  bool operator ==(Object other) {
    return other is AdminReportsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminReportsHash() => r'7e9938f29d3454b06c5b574b1e03e4489e0e4087';

/// ADMIN-5: reports in [status] from every team, newest first.

final class AdminReportsFamily extends $Family
    with
        $ClassFamilyOverride<
          AdminReports,
          AsyncValue<AdminList<AdminReport>>,
          AdminList<AdminReport>,
          FutureOr<AdminList<AdminReport>>,
          ReportStatus
        > {
  AdminReportsFamily._()
    : super(
        retry: null,
        name: r'adminReportsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// ADMIN-5: reports in [status] from every team, newest first.

  AdminReportsProvider call(ReportStatus status) =>
      AdminReportsProvider._(argument: status, from: this);

  @override
  String toString() => r'adminReportsProvider';
}

/// ADMIN-5: reports in [status] from every team, newest first.

abstract class _$AdminReports extends $AsyncNotifier<AdminList<AdminReport>> {
  late final _$args = ref.$arg as ReportStatus;
  ReportStatus get status => _$args;

  FutureOr<AdminList<AdminReport>> build(ReportStatus status);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<AdminList<AdminReport>>, AdminList<AdminReport>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<AdminList<AdminReport>>,
                AdminList<AdminReport>
              >,
              AsyncValue<AdminList<AdminReport>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// ADMIN-14: every email that failed in the last 90 days, newest first,
/// 30 at a time.

@ProviderFor(AdminEmailProblems)
final adminEmailProblemsProvider = AdminEmailProblemsProvider._();

/// ADMIN-14: every email that failed in the last 90 days, newest first,
/// 30 at a time.
final class AdminEmailProblemsProvider
    extends
        $AsyncNotifierProvider<AdminEmailProblems, AdminList<EmailFailure>> {
  /// ADMIN-14: every email that failed in the last 90 days, newest first,
  /// 30 at a time.
  AdminEmailProblemsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminEmailProblemsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminEmailProblemsHash();

  @$internal
  @override
  AdminEmailProblems create() => AdminEmailProblems();
}

String _$adminEmailProblemsHash() =>
    r'b0b30ede266fd913c6f4dca9e23b53dbb29d019a';

/// ADMIN-14: every email that failed in the last 90 days, newest first,
/// 30 at a time.

abstract class _$AdminEmailProblems
    extends $AsyncNotifier<AdminList<EmailFailure>> {
  FutureOr<AdminList<EmailFailure>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<AdminList<EmailFailure>>,
              AdminList<EmailFailure>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<AdminList<EmailFailure>>,
                AdminList<EmailFailure>
              >,
              AsyncValue<AdminList<EmailFailure>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// ADMIN-14: the one email problem a notification opened, or null when
/// it's gone.

@ProviderFor(adminEmailProblem)
final adminEmailProblemProvider = AdminEmailProblemFamily._();

/// ADMIN-14: the one email problem a notification opened, or null when
/// it's gone.

final class AdminEmailProblemProvider
    extends
        $FunctionalProvider<
          AsyncValue<EmailFailure?>,
          EmailFailure?,
          FutureOr<EmailFailure?>
        >
    with $FutureModifier<EmailFailure?>, $FutureProvider<EmailFailure?> {
  /// ADMIN-14: the one email problem a notification opened, or null when
  /// it's gone.
  AdminEmailProblemProvider._({
    required AdminEmailProblemFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'adminEmailProblemProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminEmailProblemHash();

  @override
  String toString() {
    return r'adminEmailProblemProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<EmailFailure?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<EmailFailure?> create(Ref ref) {
    final argument = this.argument as String;
    return adminEmailProblem(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AdminEmailProblemProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminEmailProblemHash() => r'633b82faf39012a74349217c27591a37462cc0da';

/// ADMIN-14: the one email problem a notification opened, or null when
/// it's gone.

final class AdminEmailProblemFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<EmailFailure?>, String> {
  AdminEmailProblemFamily._()
    : super(
        retry: null,
        name: r'adminEmailProblemProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// ADMIN-14: the one email problem a notification opened, or null when
  /// it's gone.

  AdminEmailProblemProvider call(String id) =>
      AdminEmailProblemProvider._(argument: id, from: this);

  @override
  String toString() => r'adminEmailProblemProvider';
}

/// ADMIN-21 (#215): the addresses BattlePlan never emails. Read when the
/// page opens; each change answers with the list as it is after it.

@ProviderFor(AdminBlockedEmails)
final adminBlockedEmailsProvider = AdminBlockedEmailsProvider._();

/// ADMIN-21 (#215): the addresses BattlePlan never emails. Read when the
/// page opens; each change answers with the list as it is after it.
final class AdminBlockedEmailsProvider
    extends $AsyncNotifierProvider<AdminBlockedEmails, BlockedEmails> {
  /// ADMIN-21 (#215): the addresses BattlePlan never emails. Read when the
  /// page opens; each change answers with the list as it is after it.
  AdminBlockedEmailsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adminBlockedEmailsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adminBlockedEmailsHash();

  @$internal
  @override
  AdminBlockedEmails create() => AdminBlockedEmails();
}

String _$adminBlockedEmailsHash() =>
    r'fb56116556068d5e01de031a2e3d9557949f2146';

/// ADMIN-21 (#215): the addresses BattlePlan never emails. Read when the
/// page opens; each change answers with the list as it is after it.

abstract class _$AdminBlockedEmails extends $AsyncNotifier<BlockedEmails> {
  FutureOr<BlockedEmails> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<BlockedEmails>, BlockedEmails>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<BlockedEmails>, BlockedEmails>,
              AsyncValue<BlockedEmails>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// ADMIN-6: the audit log matching [filter], newest first.

@ProviderFor(AdminAudit)
final adminAuditProvider = AdminAuditFamily._();

/// ADMIN-6: the audit log matching [filter], newest first.
final class AdminAuditProvider
    extends $AsyncNotifierProvider<AdminAudit, AdminList<AuditEntry>> {
  /// ADMIN-6: the audit log matching [filter], newest first.
  AdminAuditProvider._({
    required AdminAuditFamily super.from,
    required AuditFilter super.argument,
  }) : super(
         retry: null,
         name: r'adminAuditProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$adminAuditHash();

  @override
  String toString() {
    return r'adminAuditProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AdminAudit create() => AdminAudit();

  @override
  bool operator ==(Object other) {
    return other is AdminAuditProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$adminAuditHash() => r'e49c0f0c35f501ad459ebb29c1bf4bf0e7457a62';

/// ADMIN-6: the audit log matching [filter], newest first.

final class AdminAuditFamily extends $Family
    with
        $ClassFamilyOverride<
          AdminAudit,
          AsyncValue<AdminList<AuditEntry>>,
          AdminList<AuditEntry>,
          FutureOr<AdminList<AuditEntry>>,
          AuditFilter
        > {
  AdminAuditFamily._()
    : super(
        retry: null,
        name: r'adminAuditProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// ADMIN-6: the audit log matching [filter], newest first.

  AdminAuditProvider call(AuditFilter filter) =>
      AdminAuditProvider._(argument: filter, from: this);

  @override
  String toString() => r'adminAuditProvider';
}

/// ADMIN-6: the audit log matching [filter], newest first.

abstract class _$AdminAudit extends $AsyncNotifier<AdminList<AuditEntry>> {
  late final _$args = ref.$arg as AuditFilter;
  AuditFilter get filter => _$args;

  FutureOr<AdminList<AuditEntry>> build(AuditFilter filter);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<AdminList<AuditEntry>>, AdminList<AuditEntry>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<AdminList<AuditEntry>>,
                AdminList<AuditEntry>
              >,
              AsyncValue<AdminList<AuditEntry>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
