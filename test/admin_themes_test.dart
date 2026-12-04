// The theme editor, back for Boot Camp Mix (#88, owner's request
// 2026-11-22: "can you put the theme editor back in? only available to
// super admins, of course."; SPEC ADMIN-10): Themes in the Super Admin
// Panel lists every scheme; each opens to every color it's drawn
// from, the games, send and alerts color first, with a preview; colors
// nearly the same as what they sit on can't be saved; what's saved is
// drawn everywhere but the panel itself.
import 'package:battleplan/core/camp_theme.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/widgets/back_chevron.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/candy_sprinkles.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/domain/color_groups.dart';
import 'package:battleplan/features/admin/presentation/theme_editor_screen.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _boss = AuthUser(
  uid: 'boss',
  email: 'boss@example.com',
  displayName: 'Bea Boss',
  emailVerified: true,
  isSuperAdmin: true,
);
const _coach = AuthUser(
  uid: 'coach',
  email: 'coach@example.com',
  emailVerified: true,
);
const _coral = 0xFFF45B5B;

void main() {
  tearDown(() => ThemeCatalog.installCamp(const {}));

  Future<FakeAdminRepository> open(
    WidgetTester tester, {
    String path = '/admin/themes',
    AuthUser user = _boss,
    AppConfig config = const AppConfig(),
    // Tall enough for the whole editor, its see-through sliders (#135) too.
    Size size = const Size(800, 6000),
  }) async {
    final admin = FakeAdminRepository(config: config);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: user),
      admin: admin,
      groups: {'a': testGroup('a', 'Thunder')},
      memberships: [testMembership('a', user.uid, role: MemberRole.owner)],
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
    return admin;
  }

  String location(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

  FilledButton save(WidgetTester tester) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'));

  /// Picks [hex] for [color] by its code.
  Future<void> setColor(
    WidgetTester tester,
    CampColor color,
    String hex,
  ) async {
    await tester.tap(find.byKey(ValueKey('color-${color.value}')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('colorCode')), hex);
    await tester.tap(find.widgetWithText(FilledButton, 'Use'));
    await tester.pumpAndSettle();
  }

  testWidgets('Themes is in the Super Admin Panel, with every scheme and '
      'how many of its colors are changed', (tester) async {
    await open(
      tester,
      path: '/admin',
      // The rail of sections, as on a laptop.
      size: const Size(1280, 3000),
      config: const AppConfig(
        campThemes: {
          TeamScheme.dark: CampTheme(
            colors: {CampColor.red: _coral, CampColor.mustard: 0xFFFDD023},
            header: HeaderStyle.topo,
          ),
        },
      ),
    );
    await tester.tap(find.text('Themes').first);
    await tester.pumpAndSettle();
    expect(location(tester), '/admin/themes');
    for (final scheme in bootCampSchemes) {
      expect(find.byKey(ValueKey('theme-${scheme.value}')), findsOneWidget);
    }
    expect(find.text('Topo map header · 2 colors changed'), findsOneWidget);
    expect(find.text('As it ships'), findsNWidgets(bootCampSchemes.length - 1));
    await tester.tap(find.byKey(const ValueKey('theme-dark')));
    await tester.pumpAndSettle();
    expect(location(tester), '/admin/themes/dark');
  });

  testWidgets('cards, rows, the camouflage and the accents have a '
      'See-through slider; words, icons and the page never (#135)', (
    tester,
  ) async {
    final admin = await open(tester, path: '/admin/themes/dark');
    for (final color in CampColor.values) {
      expect(
        find.byKey(ValueKey('seeThrough-${color.value}')),
        canSeeThrough(color) ? findsOneWidget : findsNothing,
        reason: color.value,
      );
    }
    for (final color in [
      CampColor.panel,
      CampColor.mustard,
      CampColor.balloon,
      CampColor.answerRow,
      CampColor.camoBig,
    ]) {
      expect(canSeeThrough(color), isTrue, reason: color.value);
    }
    for (final color in [
      CampColor.page,
      CampColor.text,
      CampColor.panelText,
      CampColor.ink,
      CampColor.headerLettering,
    ]) {
      expect(canSeeThrough(color), isFalse, reason: color.value);
    }
    expect(find.text('See-through 0%'), findsWidgets);
    // A fifth see-through panel: the preview's panel is mixed with the
    // page, and it saves as 80% solid.
    final slider = find.byKey(const ValueKey('seeThrough-panel'));
    await tester.ensureVisible(slider);
    tester.widget<Slider>(slider).onChanged!(20);
    await tester.pumpAndSettle();
    expect(find.text('See-through 20%'), findsOneWidget);
    expect(
      tester
          .widget<CampThemePreview>(find.byType(CampThemePreview))
          .palette
          .panel,
      CampPalette.noir.seeThrough(const {CampColor.panel: 80}).panel,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(
      admin.savedCampThemes.single.$2,
      const CampTheme(opacity: {CampColor.panel: 80}),
    );
  });

  testWidgets('a see-through color that makes something nearly the color '
      'under it is marked and blocks Save (#135)', (tester) async {
    await open(tester, path: '/admin/themes/dark');
    await setColor(tester, CampColor.balloon, '#484848');
    expect(save(tester).onPressed, isNotNull);
    final slider = find.byKey(const ValueKey('seeThrough-balloon'));
    await tester.ensureVisible(slider);
    tester.widget<Slider>(slider).onChanged!(50);
    await tester.pumpAndSettle();
    expect(
      find.text('Fix the colors marked above, then save.'),
      findsOneWidget,
    );
    expect(save(tester).onPressed, isNull);
    tester.widget<Slider>(slider).onChanged!(25);
    await tester.pumpAndSettle();
    expect(save(tester).onPressed, isNotNull);
  });

  testWidgets('the Themes list counts the see-through colors (#135)', (
    tester,
  ) async {
    await open(
      tester,
      size: const Size(1280, 3000),
      config: const AppConfig(
        campThemes: {
          TeamScheme.sky: CampTheme(
            opacity: {CampColor.panel: 80, CampColor.mustard: 60},
          ),
        },
      ),
    );
    expect(find.text('2 colors see-through'), findsOneWidget);
  });

  testWidgets("a saved color the scheme now ships with isn't counted as "
      'changed (#127)', (tester) async {
    await open(
      tester,
      size: const Size(1280, 3000),
      config: AppConfig(
        campThemes: {
          // As prod's Black was after #127: two colors the scheme ships
          // with, a header and no sprinkles.
          TeamScheme.dark: CampTheme(
            colors: {
              CampColor.balloon: CampPalette.noir.balloon.toARGB32(),
              CampColor.ink: CampPalette.noir.ink.toARGB32(),
            },
            header: HeaderStyle.topo,
            sprinkles: false,
          ),
          // Only colors it ships with: as it ships.
          TeamScheme.navy: CampTheme(
            colors: {CampColor.red: CampPalette.navySteel.red.toARGB32()},
          ),
          // One color of its own among them.
          TeamScheme.candypop: CampTheme(
            colors: {
              CampColor.balloon: CampPalette.trueRoyal.balloon.toARGB32(),
              CampColor.red: _coral,
            },
          ),
        },
      ),
    );
    expect(find.text('Topo map header · No sprinkles'), findsOneWidget);
    expect(find.text('1 color changed'), findsOneWidget);
    expect(find.text('As it ships'), findsNWidgets(bootCampSchemes.length - 2));
  });

  testWidgets('each scheme has twelve custom colors, each set by its code '
      'and saved at once, apart from the look (#128)', (tester) async {
    final admin = await open(tester, path: '/admin/themes/dark');
    expect(find.text('Custom colors'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      expect(find.byKey(ValueKey('custom-$i')), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Custom color 3, empty'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('custom-2')));
    await tester.tap(find.byKey(const ValueKey('custom-2')));
    await tester.pumpAndSettle();
    expect(find.text('Choose a color: Custom color 3'), findsNothing);
    expect(find.text('Custom color 3'), findsOneWidget);
    // A slot has no original to go back to, and an empty one nothing to
    // empty.
    expect(find.text('Use the original'), findsNothing);
    expect(find.byKey(const ValueKey('emptySlot')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('colorCode')), '#4f93b9');
    await tester.tap(find.widgetWithText(FilledButton, 'Use'));
    await tester.pumpAndSettle();
    final (scheme, slots) = admin.savedCustomColors.single;
    expect(scheme, TeamScheme.dark);
    expect(slots, emptyCampCustomColors()..[2] = 0xFF4F93B9);
    expect(find.text('Custom colors saved.'), findsOneWidget);
    expect(find.bySemanticsLabel('Custom color 3, #4F93B9'), findsOneWidget);
    // The look is untouched: nothing to save, nothing saved.
    expect(admin.savedCampThemes, isEmpty);
    expect(save(tester).onPressed, isNull);
  });

  testWidgets('a custom color can be emptied, and picking the same color '
      'again saves nothing (#128)', (tester) async {
    final admin = await open(
      tester,
      path: '/admin/themes/navy',
      config: AppConfig(
        campCustomColors: {
          TeamScheme.navy: emptyCampCustomColors()
            ..[0] = 0xFFFF7F66
            ..[1] = 0xFFB08AE0,
        },
      ),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('custom-0')));
    await tester.tap(find.byKey(const ValueKey('custom-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Use'));
    await tester.pumpAndSettle();
    expect(admin.savedCustomColors, isEmpty);
    await tester.tap(find.byKey(const ValueKey('custom-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('emptySlot')));
    await tester.pumpAndSettle();
    expect(
      admin.savedCustomColors.single.$2,
      emptyCampCustomColors()..[0] = 0xFFFF7F66,
    );
    expect(find.bySemanticsLabel('Custom color 2, empty'), findsOneWidget);
  });

  testWidgets("Choose a color offers the scheme's custom colors first, and "
      "ColorChute's groups behind drop-downs (#128)", (tester) async {
    final admin = await open(
      tester,
      path: '/admin/themes/dark',
      config: AppConfig(
        campCustomColors: {
          TeamScheme.dark: emptyCampCustomColors()..[4] = 0xFF2B5EF0,
          // Another scheme's aren't offered here.
          TeamScheme.navy: emptyCampCustomColors()..[0] = 0xFF123456,
        },
      ),
    );
    await tester.tap(find.byKey(const ValueKey('color-red')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Custom color 1, #2B5EF0'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('#123456')), findsNothing);
    // ColorChute's eight groups, each closed until opened.
    expect(find.text("ColorChute's colors"), findsOneWidget);
    for (final group in colorChuteGroups) {
      expect(find.byKey(ValueKey('group-${group.id}')), findsOneWidget);
    }
    expect(find.text('The 40 colors Epic prints · 40 colors'), findsOneWidget);
    expect(find.bySemanticsLabel('Royal Blue, #0047BB'), findsNothing);
    await tester.tap(find.text('Epic Sports'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Royal Blue, #0047BB'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(admin.savedCampThemes.single.$2.colors, {CampColor.red: 0xFF0047BB});
  });

  test("ColorChute's groups are its eight print color groups, every color "
      'named and opaque (#128)', () {
    expect(
      [for (final g in colorChuteGroups) g.id],
      [
        'epic',
        'common',
        'ninja',
        'custom',
        'pastels',
        '1980s',
        '1970s',
        'beastprime',
      ],
    );
    expect(colorChuteGroups.fold<int>(0, (n, g) => n + g.colors.length), 197);
    for (final group in colorChuteGroups) {
      expect(group.name, isNotEmpty);
      expect(group.about, isNotEmpty);
      for (final (:name, :argb) in group.colors) {
        expect(name, isNotEmpty);
        expect(argb >>> 24, 0xFF, reason: '${group.name}: $name');
      }
    }
  });

  testWidgets('only super admins get there; any other address goes to the '
      'list', (tester) async {
    await open(tester, user: _coach);
    expect(location(tester), isNot(startsWith('/admin')));
  });

  testWidgets("a scheme that isn't a Boot Camp Mix one goes to the list", (
    tester,
  ) async {
    await open(tester, path: '/admin/themes/scoreboard');
    expect(location(tester), '/admin/themes');
  });

  testWidgets('every color is there, games, send and alerts first, and a '
      'new one saves for everyone and shows in the preview', (tester) async {
    final admin = await open(tester, path: '/admin/themes/dark');
    for (final color in CampColor.values) {
      expect(find.byKey(ValueKey('color-${color.value}')), findsOneWidget);
    }
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('color-red'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey('color-page'))).dy),
    );
    expect(find.text('Games, send and alerts'), findsOneWidget);
    expect(save(tester).onPressed, isNull);
    await setColor(tester, CampColor.red, '#f45b5b');
    expect(
      tester
          .widget<CampThemePreview>(find.byType(CampThemePreview))
          .palette
          .red,
      const Color(_coral),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(admin.savedCampThemes.single.$1, TeamScheme.dark);
    expect(admin.savedCampThemes.single.$2.colors, {CampColor.red: _coral});
    expect(admin.savedCampThemes.single.$2.header, HeaderStyle.camo);
    expect(find.textContaining('Everyone using Black sees'), findsOneWidget);
    expect(save(tester).onPressed, isNull);
  });

  testWidgets('a color nearly the same as what it sits on is marked on both '
      "and can't be saved", (tester) async {
    final admin = await open(tester, path: '/admin/themes/army');
    await setColor(tester, CampColor.red, '#474C2B');
    expect(
      find.text('Nearly the same color as Page. Pick one that stands apart.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Nearly the same color as Games, send and alerts. Pick one that '
        'stands apart.',
      ),
      findsWidgets,
    );
    expect(
      find.text('Fix the colors marked above, then save.'),
      findsOneWidget,
    );
    expect(save(tester).onPressed, isNull);
    expect(admin.savedCampThemes, isEmpty);
    // Back to the original: nothing's changed.
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('color-red')),
        matching: find.byTooltip('Use the original'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fix the colors marked above, then save.'), findsNothing);
    expect(save(tester).onPressed, isNull);
  });

  testWidgets("a color can come from any scheme's own, or the team colors", (
    tester,
  ) async {
    final admin = await open(tester, path: '/admin/themes/purplegold');
    await tester.tap(find.byKey(const ValueKey('color-red')));
    await tester.pumpAndSettle();
    expect(find.text("Geaux Tigahs's colors"), findsOneWidget);
    expect(find.text('Team colors'), findsOneWidget);
    // Geaux Tigahs' gold: its trim.
    await tester.tap(find.bySemanticsLabel('Trim, #FDD023').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(admin.savedCampThemes.single.$2.colors, {CampColor.red: 0xFFFDD023});
  });

  testWidgets('a header background comes from the six, each drawn in the '
      "scheme's colors, shows in the preview, and saves with them (#91)", (
    tester,
  ) async {
    final admin = await open(tester, path: '/admin/themes/graphite');
    expect(find.text('Header background'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('header-style')));
    await tester.pumpAndSettle();
    expect(find.text('Choose a header background'), findsOneWidget);
    for (final style in HeaderStyle.values) {
      expect(find.byKey(ValueKey('header-${style.value}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('header-halftone')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CampThemePreview>(find.byType(CampThemePreview)).header,
      HeaderStyle.halftone,
    );
    expect(find.text('Halftone'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(
      admin.savedCampThemes.single.$2,
      const CampTheme(header: HeaderStyle.halftone),
    );
  });

  testWidgets("True Royal's own header is named Plain, where the others' "
      'is Camouflage (#117)', (tester) async {
    await open(tester, path: '/admin/themes/candypop');
    // The row's own words: the Camouflage section of colors is still there.
    Finder inRow(String text) => find.descendant(
      of: find.byKey(const ValueKey('header-style')),
      matching: find.text(text),
    );
    expect(inRow('Plain'), findsOneWidget);
    expect(inRow('Camouflage'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('header-style')));
    await tester.pumpAndSettle();
    // The chooser's first tile.
    Finder inTile(String text) => find.descendant(
      of: find.byKey(const ValueKey('header-camo')),
      matching: find.text(text),
    );
    expect(inTile('Plain'), findsOneWidget);
    expect(inTile('Camouflage'), findsNothing);
    expect(find.text('Digital'), findsOneWidget);
  });

  testWidgets('sprinkles turn off and on, in the preview, and save with the '
      'rest (#98)', (tester) async {
    final admin = await open(tester, path: '/admin/themes/navy');
    expect(find.text('Sprinkles'), findsOneWidget);
    CampThemePreview preview() =>
        tester.widget<CampThemePreview>(find.byType(CampThemePreview));
    Finder layers() => find.descendant(
      of: find.byType(CampThemePreview),
      matching: find.byType(SprinkleLayer),
    );
    expect(preview().sprinkles, isTrue);
    expect(layers(), findsOneWidget);
    expect(save(tester).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('sprinkles')));
    await tester.pumpAndSettle();
    expect(preview().sprinkles, isFalse);
    expect(layers(), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(admin.savedCampThemes.single.$2, const CampTheme(sprinkles: false));
    // The list says so.
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go('/admin/themes');
    await tester.pumpAndSettle();
    expect(find.text('No sprinkles'), findsOneWidget);
    // Turned back on, it's the scheme as it ships.
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go('/admin/themes/navy');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sprinkles')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(admin.resetCampThemes, [TeamScheme.navy]);
  });

  testWidgets('a bad code says how to write one', (tester) async {
    await open(tester, path: '/admin/themes/light');
    await tester.tap(find.byKey(const ValueKey('color-red')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('colorCode')), 'coral');
    await tester.tap(find.widgetWithText(FilledButton, 'Use'));
    await tester.pumpAndSettle();
    expect(
      find.text('Use # and six digits or letters A to F, like #DB442F.'),
      findsOneWidget,
    );
  });

  testWidgets('Put back as it ships asks first, then takes them all away', (
    tester,
  ) async {
    final admin = await open(
      tester,
      path: '/admin/themes/sky',
      config: const AppConfig(
        campThemes: {
          TeamScheme.sky: CampTheme(colors: {CampColor.red: _coral}),
        },
      ),
    );
    expect(
      tester
          .widget<CampThemePreview>(find.byType(CampThemePreview))
          .palette
          .red,
      const Color(_coral),
    );
    await tester.tap(find.text('Put back as it ships'));
    await tester.pumpAndSettle();
    expect(find.text('Put Sky Blue back as it ships?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Put back as it ships'));
    await tester.pumpAndSettle();
    expect(admin.resetCampThemes, [TeamScheme.sky]);
    expect(find.text('Sky Blue is back as it ships.'), findsOneWidget);
    expect(find.text('Put back as it ships'), findsNothing);
  });

  testWidgets('leaving with changes asks first', (tester) async {
    await open(tester, path: '/admin/themes/candypop');
    await setColor(tester, CampColor.red, '#F45B5B');
    await tester.tap(find.byType(BackChevron));
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(location(tester), '/admin/themes/candypop');
  });

  testWidgets('what is saved is drawn in the app, but the Super Admin Panel '
      'keeps the colors as they ship', (tester) async {
    // Its header too (#91).
    await open(
      tester,
      path: '/g/a/chat',
      config: const AppConfig(
        campThemes: {
          TeamScheme.dark: CampTheme(
            colors: {CampColor.red: _coral},
            header: HeaderStyle.topo,
          ),
          // Hard to read, so never drawn.
          TeamScheme.light: CampTheme(colors: {CampColor.text: 0xFFF2EBE0}),
        },
      ),
    );
    Iterable<HeaderStyle> headers() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p) => p.painter)
        .whereType<CamoPainter>()
        .map((p) => p.style);
    expect(ThemeCatalog.campThemes.keys, [TeamScheme.dark]);
    final chat = GumdropColors.of(tester.element(find.byType(Scaffold).last));
    expect(chat.roles.palette.red, const Color(_coral));
    expect(headers(), contains(HeaderStyle.topo));
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin');
    await tester.pumpAndSettle();
    final panel = GumdropColors.of(tester.element(find.byType(Scaffold).last));
    expect(panel.roles.palette.red, SchemeRoles.dark.palette.red);
    expect(headers(), isNot(contains(HeaderStyle.topo)));
  });

  testWidgets("a scheme's sprinkles turned off leave its headers plain, the "
      "Super Admin Panel's too (#100)", (tester) async {
    await open(
      tester,
      path: '/g/a/chat',
      // Army as the platform's default (#142): Noir, the app's own, comes
      // without sprinkles (#151), so it has none to turn off.
      config: const AppConfig(
        defaultScheme: TeamScheme.army,
        campThemes: {TeamScheme.army: CampTheme(sprinkles: false)},
      ),
    );
    // The camouflage is there, with nothing strewn over it.
    bool camouflage() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .any((p) => p.painter is CamoPainter);
    expect(camouflage(), isTrue);
    expect(find.byType(SprinkleLayer), findsNothing);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/teams');
    await tester.pumpAndSettle();
    expect(camouflage(), isTrue);
    expect(find.byType(SprinkleLayer), findsNothing);
    // The panel keeps the colors as they ship, but follows the switch
    // (owner's ask 2026-11-24).
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin');
    await tester.pumpAndSettle();
    expect(camouflage(), isTrue);
    expect(find.byType(SprinkleLayer), findsNothing);
  });

  testWidgets("the Super Admin Panel's headers have sprinkles while the "
      "scheme's are on (#100)", (tester) async {
    await open(
      tester,
      path: '/admin',
      // A scheme that has them: Noir, the app's own default, has none.
      config: const AppConfig(defaultScheme: TeamScheme.army),
    );
    expect(find.byType(SprinkleLayer), findsWidgets);
  });

  testWidgets('Noir and Nightfall come without sprinkles, in the app and in '
      'the Super Admin Panel, and the editor has no switch for them (#151)', (
    tester,
  ) async {
    // Noir is the app's own default, so nothing is set here.
    await open(tester, path: '/g/a/chat');
    expect(find.byType(SprinkleLayer), findsNothing);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/teams');
    await tester.pumpAndSettle();
    expect(find.byType(SprinkleLayer), findsNothing);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin');
    await tester.pumpAndSettle();
    expect(find.byType(SprinkleLayer), findsNothing);
    // Their own header is named Plain, as True Royal's is (#117).
    Finder inRow(String text) => find.descendant(
      of: find.byKey(const ValueKey('header-style')),
      matching: find.text(text),
    );
    for (final scheme in [TeamScheme.dark, TeamScheme.graphite]) {
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/themes/${scheme.value}');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sprinkles')), findsNothing);
      expect(find.text('Sprinkles'), findsNothing);
      expect(
        tester
            .widget<CampThemePreview>(find.byType(CampThemePreview))
            .sprinkles,
        isFalse,
      );
      expect(
        find.descendant(
          of: find.byType(CampThemePreview),
          matching: find.byType(SprinkleLayer),
        ),
        findsNothing,
      );
      expect(inRow('Plain'), findsOneWidget);
      expect(inRow('Camouflage'), findsNothing);
    }
    // A scheme with them keeps its switch.
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go('/admin/themes/army');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sprinkles')), findsOneWidget);
    expect(inRow('Camouflage'), findsOneWidget);
  });
}
