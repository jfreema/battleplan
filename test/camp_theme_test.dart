// The theme editor's Boot Camp Mix colors (#88): read from config/app,
// checked for colors nearly the same as what they sit on, and drawn in
// every scheme they change, except the Super Admin Panel's; and the header
// backgrounds drawn from its camouflage colors (#91).
import 'dart:ui' as ui;

import 'package:battleplan/core/camp_theme.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_theme.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/theme_readability.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/header_patterns.dart';
import 'package:battleplan/features/admin/data/functions_admin_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/two_letterings.dart';

const _coral = 0xFFF45B5B;

void main() {
  tearDown(() => ThemeCatalog.installCamp(const {}));

  group('config/app.campThemes', () {
    test("reads each scheme's tokens as colors, skipping anything else", () {
      final themes = campThemesFromConfig({
        'navy': {'red': '#f45b5b', 'mustard': '#FDD023', 'accent': '#000000'},
        'light': {'page': 'white', 'red': 12},
        'plaid': {'red': '#F45B5B'},
        'army': 'not a map',
      });
      expect(themes, {
        TeamScheme.navy: const CampTheme(
          colors: {CampColor.red: _coral, CampColor.mustard: 0xFFFDD023},
        ),
      });
      expect(campThemesFromConfig(null), isEmpty);
      expect(campColorsToConfig({CampColor.red: _coral}), {'red': '#F45B5B'});
    });

    // Noir and Nightfall took Black's and Graphite's stored values (#151,
    // owner 2026-12-03: "Replace Graphite with Nightfall, and then replace
    // Black with Noir."), so what the editor had saved for Black and
    // Graphite is still under `dark` and `graphite`, for the apps from
    // before, which still draw those two. Noir's and Nightfall's own are
    // under `noir` and `nightfall`.
    test("Noir's and Nightfall's are under their own keys, and what was "
        "saved for Black and Graphite isn't read (#151)", () {
      expect(campThemeKeys, {'dark': 'noir', 'graphite': 'nightfall'});
      for (final MapEntry(key: scheme, value: key) in campThemeKeys.entries) {
        // Each is for one of the twelve, and no key is a scheme's stored
        // value, so an entry is only ever one scheme's.
        expect(bootCampSchemes, contains(TeamScheme.tryParse(scheme)));
        expect(TeamScheme.tryParse(key), isNull, reason: key);
      }
      expect(schemeOfCampThemeKey('noir'), TeamScheme.dark);
      expect(schemeOfCampThemeKey('nightfall'), TeamScheme.graphite);
      expect(schemeOfCampThemeKey('dark'), isNull);
      expect(schemeOfCampThemeKey('graphite'), isNull);
      expect(schemeOfCampThemeKey('army'), TeamScheme.army);
      expect(schemeOfCampThemeKey('plaid'), isNull);
      final themes = campThemesFromConfig({
        // Prod's entries for Black and Graphite, as #127 left them.
        'dark': {
          'ink': '#23241F',
          'balloon': '#4F93B9',
          'header': 'topo',
          'sprinkles': false,
        },
        'graphite': {'header': 'halftone'},
        // What the editor saves for Noir and Nightfall.
        'noir': {'red': '#F45B5B'},
        'nightfall': {'header': 'stripes'},
        'navy': {'header': 'digital'},
      });
      expect(themes, {
        TeamScheme.dark: const CampTheme(colors: {CampColor.red: _coral}),
        TeamScheme.graphite: const CampTheme(header: HeaderStyle.stripes),
        TeamScheme.navy: const CampTheme(header: HeaderStyle.digital),
      });
      // With only what was saved for Black and Graphite, the two are as
      // they ship.
      expect(
        campThemesFromConfig({
          'dark': {'balloon': '#4F93B9', 'header': 'topo'},
          'graphite': {'header': 'halftone'},
        }),
        isEmpty,
      );
    });

    test('the app reads them with the rest of config/app, leaving the first '
        "editor's themes as they were", () {
      final config = appConfigFromFirestore({
        'campThemes': {
          'sky': {'red': '#F45B5B'},
        },
        'themes': {
          'army': {'accent': '#123456'},
        },
      });
      expect(config.campThemes, {
        TeamScheme.sky: const CampTheme(colors: {CampColor.red: _coral}),
      });
      expect(config.themes.keys, [TeamScheme.army]);
    });

    test('compares by what they hold', () {
      expect(
        campThemesEqual(
          {
            TeamScheme.dark: const CampTheme(colors: {CampColor.red: _coral}),
          },
          {
            TeamScheme.dark: const CampTheme(colors: {CampColor.red: _coral}),
          },
        ),
        isTrue,
      );
      expect(
        campThemesEqual(
          {
            TeamScheme.dark: const CampTheme(colors: {CampColor.red: _coral}),
          },
          {
            TeamScheme.dark: const CampTheme(colors: {CampColor.blue: _coral}),
          },
        ),
        isFalse,
      );
    });
  });

  group('see-through colors (#135)', () {
    test('reads only colors that can be see-through, as whole percents from '
        '50 to 99', () {
      expect(
        campOpacityFromConfig({
          'panel': 80,
          'mustard': 50,
          'camoBig': 95.0,
          // Words, icons and the page are never see-through.
          'text': 60,
          'page': 70,
          'ink': 60,
          // Solid, too see-through, a fraction, not a number, not a color.
          'answerRow': 100,
          'toolsRow': 49,
          'camoMid': 72.5,
          'red': '60',
          'teal': 60,
        }),
        {CampColor.panel: 80, CampColor.mustard: 50, CampColor.camoBig: 95},
      );
      expect(campOpacityFromConfig(null), isEmpty);
      expect(canSeeThrough(CampColor.balloon), isTrue);
      expect(canSeeThrough(CampColor.panelText), isFalse);
    });

    test(
      "a scheme's entry keeps them, and they're part of what it changes",
      () {
        final themes = campThemesFromConfig({
          'navy': {
            'opacity': {'panel': 80},
          },
        });
        expect(themes, {
          TeamScheme.navy: const CampTheme(opacity: {CampColor.panel: 80}),
        });
        expect(themes[TeamScheme.navy]!.isEmpty, isFalse);
        expect(
          const CampTheme(opacity: {CampColor.panel: 80}),
          isNot(const CampTheme(opacity: {CampColor.panel: 70})),
        );
      },
    );

    test('a see-through color is drawn as that much of it over what shows '
        'through it, worked out in order; words and the page stay as they '
        'are', () {
      const p = CampPalette.noir;
      final seen = p.seeThrough(const {
        CampColor.panel: 50,
        CampColor.answerRow: 50,
        CampColor.red: 50,
        CampColor.camoBig: 80,
      });
      Color mix(Color top, Color under, double a) => Color.fromARGB(
        0xFF,
        ((top.toARGB32() >> 16 & 0xFF) * a +
                (under.toARGB32() >> 16 & 0xFF) * (1 - a))
            .round(),
        ((top.toARGB32() >> 8 & 0xFF) * a +
                (under.toARGB32() >> 8 & 0xFF) * (1 - a))
            .round(),
        ((top.toARGB32() & 0xFF) * a + (under.toARGB32() & 0xFF) * (1 - a))
            .round(),
      );
      // Noir's near-black panel half over its black page.
      expect(seen.panel, const Color(0xFF0B0B0B));
      expect(seen.panel, mix(p.panel, p.page, 0.5));
      // The answer row over the panel as it now looks.
      expect(seen.answerRow, mix(p.answerRow, seen.panel, 0.5));
      expect(seen.red, mix(p.red, p.page, 0.5));
      expect(seen.camoBig, mix(p.camoBig, p.camoGround, 0.8));
      for (final solid in [
        CampColor.page,
        CampColor.text,
        CampColor.panelText,
        CampColor.ink,
        CampColor.mustard,
      ]) {
        expect(seen.colorOf(solid), p.colorOf(solid), reason: solid.value);
      }
      expect(p.seeThrough(const {}), same(p));
    });

    test("the accents' fills go see-through, but words in an accent color "
        'stay solid', () {
      final roles = SchemeRoles.edited(TeamScheme.dark, const {}, const {
        CampColor.red: 50,
        CampColor.green: 60,
      });
      final shipped = SchemeRoles.builtIn(TeamScheme.dark);
      expect(roles.palette.red, isNot(shipped.palette.red));
      expect(roles.solidPalette.red, shipped.palette.red);
      // Games' and Going's words, as shipped.
      expect(roles.gameText, shipped.gameText);
      expect(roles.typeGame, shipped.typeGame);
      expect(roles.goingText, shipped.goingText);
      expect(roles.cardGoingText, shipped.cardGoingText);
      // Their candies, see-through.
      expect(roles.candyLipCoral, isNot(shipped.candyLipCoral));
      // With nothing see-through, the solid palette is the palette.
      final plain = SchemeRoles.edited(TeamScheme.dark, const {
        CampColor.red: 0xFF404040,
      });
      expect(plain.solidPalette, same(plain.palette));
    });

    test('the readability check sees the colors as they look', () {
      // A gray balloon reads on Noir's page, but half see-through it's
      // nearly the page's color: refused; a quarter see-through, fine.
      const gray = {CampColor.balloon: 0xFF484848};
      expect(
        campThemeReads(TeamScheme.dark, const CampTheme(colors: gray)),
        isTrue,
      );
      expect(
        campThemeReads(
          TeamScheme.dark,
          const CampTheme(colors: gray, opacity: {CampColor.balloon: 50}),
        ),
        isFalse,
      );
      expect(
        campThemeReads(
          TeamScheme.dark,
          const CampTheme(colors: gray, opacity: {CampColor.balloon: 75}),
        ),
        isTrue,
      );
    });
  });

  group('config/app.campCustomColors (#128)', () {
    test('reads twelve slots for each scheme: padded, cut, malformed colors '
        'empty, and a scheme with none left out', () {
      final custom = campCustomColorsFromConfig({
        'dark': ['#4f93b9', null, 'red', '#F4EAD0'],
        'navy': [for (var i = 0; i < 14; i++) '#FF7F66'],
        'army': [null, null],
        'teal': ['#123456'],
        'light': 'not a list',
      });
      expect(custom.keys, unorderedEquals([TeamScheme.dark, TeamScheme.navy]));
      expect(custom[TeamScheme.dark], [
        0xFF4F93B9,
        null,
        null,
        0xFFF4EAD0,
        ...List<int?>.filled(8, null),
      ]);
      expect(custom[TeamScheme.navy], List<int?>.filled(12, 0xFFFF7F66));
      expect(campCustomColorsFromConfig(null), isEmpty);
      expect(emptyCampCustomColors(), List<int?>.filled(12, null));
    });

    test('writes them back slot by slot, and the app reads them with the '
        'rest of config/app', () {
      final slots = emptyCampCustomColors()
        ..[0] = 0xFF4F93B9
        ..[11] = 0xFFB08AE0;
      final written = campCustomColorsToConfig(slots);
      expect(written.first, '#4F93B9');
      expect(written.last, '#B08AE0');
      expect(written.where((c) => c == null), hasLength(10));
      final config = appConfigFromFirestore({
        'campCustomColors': {'dark': written},
      });
      expect(config.campCustomColors, {TeamScheme.dark: slots});
    });
  });

  group("a palette with the editor's colors", () {
    test('changes only what they set, the see-through dots and halftone '
        'kept', () {
      const base = CampPalette.noir;
      final edited = base.withColors({
        CampColor.red: const Color(_coral),
        CampColor.page: const Color(0xFF101010),
      });
      expect(edited.red, const Color(_coral));
      expect(edited.page, const Color(0xFF101010));
      for (final c in CampColor.values) {
        if (c == CampColor.red || c == CampColor.page) continue;
        expect(edited.colorOf(c), base.colorOf(c), reason: c.value);
      }
      expect(edited.pageDots, base.pageDots);
      expect(edited.headerHalftone, base.headerHalftone);
      expect(base.withColors(const {}), same(base));
    });
  });

  group('colors nearly the same as what they sit on', () {
    test('none in any scheme as it ships', () {
      for (final scheme in bootCampSchemes) {
        final p = SchemeRoles.builtIn(scheme).palette;
        expect(campThemeProblems(p, p), isEmpty, reason: scheme.value);
        expect(campThemeReads(scheme, const CampTheme()), isTrue);
      }
    });

    test('games, send and alerts can be any color that stands apart', () {
      expect(
        campThemeReads(
          TeamScheme.dark,
          const CampTheme(colors: {CampColor.red: _coral}),
        ),
        isTrue,
      );
      // Not the page's, nor the panels'.
      const army = CampPalette.army;
      final problems = campThemeProblems(
        army,
        army.withColors({CampColor.red: army.page}),
      );
      expect(problems.map((p) => (p.fg, p.bg)), [
        (CampColor.red, CampColor.page),
        (CampColor.red, CampColor.panel),
      ]);
    });

    test("the header's lettering on the page, where the scheme's own header "
        'is plain (True Royal, #117; Noir and Nightfall, #151)', () {
      const royal = CampPalette.trueRoyal;
      expect(
        campPairs(royal).map((p) => (p.fg, p.bg)),
        contains((CampColor.headerLettering, CampColor.page)),
      );
      // A page turned white under dark text leaves its white header
      // lettering on white.
      final problems = campThemeProblems(
        royal,
        royal.withColors(const {
          CampColor.page: Color(0xFFFFFFFF),
          CampColor.text: Color(0xFF101010),
        }),
      );
      expect(
        problems.map((p) => (p.fg, p.bg)),
        contains((CampColor.headerLettering, CampColor.page)),
      );
      // Noir's and Nightfall's headers are plain too (#151).
      const plain = {TeamScheme.candypop, TeamScheme.dark, TeamScheme.graphite};
      // Elsewhere the header's lettering is on the camouflage, whatever the
      // page is: Sky Blue's is white too.
      for (final scheme in bootCampSchemes) {
        final pairs = campPairs(SchemeRoles.builtIn(scheme).palette)
            .map((p) => (p.fg, p.bg));
        const onPage = (CampColor.headerLettering, CampColor.page);
        expect(
          pairs,
          plain.contains(scheme) ? contains(onPage) : isNot(contains(onPage)),
          reason: scheme.value,
        );
      }
    });

    test("text on its page, tab bar, text boxes and panels, the header's "
        "lettering, the tags' trim, the current tab, and your messages", () {
      List<(CampColor, CampColor)> problems(
        CampPalette p,
        Map<CampColor, Color> colors,
      ) => [
        for (final pair in campThemeProblems(p, p.withColors(colors)))
          (pair.fg, pair.bg),
      ];
      // Central Wildcats: a dark scheme with a camouflage header, whose ink
      // and tab bar are the same black (Black's place in this test until
      // Noir, whose header is plain, took it in #151).
      const dark = CampPalette.wildcat;
      expect(problems(dark, {CampColor.page: dark.text}), [
        (CampColor.text, CampColor.page),
      ]);
      expect(problems(dark, {CampColor.mustard: const Color(0xFF050505)}), [
        (CampColor.ink, CampColor.mustard),
        (CampColor.mustard, CampColor.tabBar),
      ]);
      expect(problems(dark, {CampColor.balloon: dark.page}), [
        (CampColor.balloon, CampColor.page),
      ]);
      expect(problems(dark, {CampColor.headerLettering: dark.camoGround}), [
        (CampColor.headerLettering, CampColor.camoGround),
      ]);
      // Where the panels have a lettering of their own (the editor's;
      // Tropic Blue shipped so until #106), text boxes are the
      // camouflage's ground.
      final two = twoLetteringsPalette;
      expect(two.panelText, isNot(two.text));
      expect(problems(two, {CampColor.camoGround: const Color(0xFFFFFFFF)}), [
        (CampColor.text, CampColor.camoGround),
        (CampColor.headerLettering, CampColor.camoGround),
      ]);
      // And the editor's own two letterings read, so they're drawn.
      expect(campThemeReads(twoLetteringsScheme, twoLetterings), isTrue);
      // Its ink is the tab bar's black as it ships: never refused for
      // that.
      expect(problems(dark, {CampColor.shadow: dark.ink}), isEmpty);
    });

    test('colors saved that would be hard to read are never drawn', () {
      final themes = readableCampThemes({
        TeamScheme.dark: const CampTheme(colors: {CampColor.red: _coral}),
        TeamScheme.light: CampTheme(
          colors: {CampColor.text: CampPalette.light.page.toARGB32()},
        ),
      });
      expect(themes.keys, [TeamScheme.dark]);
    });
  });

  group('drawing them', () {
    test('every scheme they change is drawn in them, built once per change; '
        'the Super Admin Panel keeps the colors as they ship', () {
      expect(SchemeRoles.of(TeamScheme.dark), same(SchemeRoles.dark));
      final before = ThemeCatalog.version;
      ThemeCatalog.installCamp({
        TeamScheme.dark: const CampTheme(colors: {CampColor.red: _coral}),
      });
      expect(ThemeCatalog.version, before + 1);
      final roles = SchemeRoles.of(TeamScheme.dark);
      expect(roles.palette.red, const Color(_coral));
      expect(SchemeRoles.of(TeamScheme.dark), same(roles));
      // A pick stored as an old scheme draws in its Boot Camp Mix one.
      expect(
        SchemeRoles.of(TeamScheme.scoreboard).palette.red,
        const Color(_coral),
      );
      // The other schemes, and the panel's colors, as they ship.
      expect(SchemeRoles.of(TeamScheme.light), same(SchemeRoles.light));
      expect(
        GumdropColors.forScheme(TeamScheme.dark, shipped: true).roles,
        same(SchemeRoles.dark),
      );
      expect(
        GumdropColors.forScheme(TeamScheme.dark).roles.palette.red,
        const Color(_coral),
      );
      // The same colors again change nothing.
      ThemeCatalog.installCamp({
        TeamScheme.dark: const CampTheme(colors: {CampColor.red: _coral}),
      });
      expect(ThemeCatalog.version, before + 1);
    });

    test("the app's theme is built again when they change, and follows a "
        'page made light', () {
      final darkBefore = AppTheme.of(TeamScheme.dark);
      expect(darkBefore.brightness, Brightness.dark);
      ThemeCatalog.installCamp({
        TeamScheme.dark: const CampTheme(
          colors: {
            CampColor.page: 0xFFF2EBE0,
            CampColor.text: 0xFF1A1A18,
            CampColor.tabBar: 0xFFFFFFFF,
            CampColor.panel: 0xFFFFFFFF,
            CampColor.panelText: 0xFF1A1A18,
            CampColor.headerLettering: 0xFF1A1A18,
            CampColor.camoGround: 0xFFC7B787,
          },
        ),
      });
      final after = AppTheme.of(TeamScheme.dark);
      expect(after, isNot(same(darkBefore)));
      expect(after.brightness, Brightness.light);
    });

    test("the editor's preview draws unsaved colors without installing "
        'them', () {
      final roles = SchemeRoles.edited(TeamScheme.purplegold, const {
        CampColor.red: 0xFFFDD023,
      });
      expect(roles.palette.red, const Color(0xFFFDD023));
      expect(
        SchemeRoles.of(TeamScheme.purplegold),
        same(SchemeRoles.purplegold),
      );
    });
  });

  group('sprinkles, turned off for a scheme (#98)', () {
    test('are on unless saved as off, and off alone is a change', () {
      final themes = campThemesFromConfig({
        'navy': {'sprinkles': false},
        'wildcat': {'red': '#F45B5B', 'header': 'topo', 'sprinkles': false},
        // On, or anything but false, is as it ships.
        'light': {'sprinkles': true},
        'army': {'sprinkles': 'no'},
      });
      expect(themes, {
        TeamScheme.navy: const CampTheme(sprinkles: false),
        TeamScheme.wildcat: const CampTheme(
          colors: {CampColor.red: _coral},
          header: HeaderStyle.topo,
          sprinkles: false,
        ),
      });
      expect(const CampTheme(sprinkles: false).isEmpty, isFalse);
      expect(const CampTheme(sprinkles: false), isNot(const CampTheme()));
      expect(
        const CampTheme().copyWith(sprinkles: false),
        const CampTheme(sprinkles: false),
      );
    });

    test("a scheme's headers follow it; the others keep theirs", () {
      expect(ThemeCatalog.sprinklesOf(TeamScheme.navy), isTrue);
      ThemeCatalog.installCamp({
        TeamScheme.navy: const CampTheme(sprinkles: false),
      });
      expect(ThemeCatalog.sprinklesOf(TeamScheme.navy), isFalse);
      expect(ThemeCatalog.sprinklesOf(TeamScheme.army), isTrue);
      // Sprinkles alone change no color.
      expect(SchemeRoles.of(TeamScheme.navy), same(SchemeRoles.navy));
    });

    test('Noir and Nightfall come without them, whatever is saved (#151)', () {
      for (final scheme in [TeamScheme.dark, TeamScheme.graphite]) {
        expect(ThemeCatalog.sprinklesOf(scheme), isFalse, reason: scheme.value);
      }
      // A saved entry leaves them off: there's no switch for them there.
      ThemeCatalog.installCamp({
        TeamScheme.dark: const CampTheme(header: HeaderStyle.topo),
      });
      expect(ThemeCatalog.sprinklesOf(TeamScheme.dark), isFalse);
      // The schemes drawn as them have none either: Scoreboard as Noir,
      // Teal Wave as Nightfall.
      expect(ThemeCatalog.sprinklesOf(TeamScheme.scoreboard), isFalse);
      expect(ThemeCatalog.sprinklesOf(TeamScheme.tealwave), isFalse);
      // Every other scheme has them as it ships.
      for (final scheme in bootCampSchemes) {
        if (scheme == TeamScheme.dark || scheme == TeamScheme.graphite) {
          continue;
        }
        expect(ThemeCatalog.sprinklesOf(scheme), isTrue, reason: scheme.value);
      }
    });
  });

  group('header backgrounds (#91)', () {
    test("are read and kept with the scheme's colors, the camouflage unless "
        'set', () {
      final themes = campThemesFromConfig({
        'wildcat': {'red': '#F45B5B', 'header': 'topo'},
        'light': {'header': 'stripes'},
        'army': {'header': 'plaid'},
        'sky': {'header': 'camo'},
      });
      expect(themes, {
        TeamScheme.wildcat: const CampTheme(
          colors: {CampColor.red: _coral},
          header: HeaderStyle.topo,
        ),
        TeamScheme.light: const CampTheme(header: HeaderStyle.stripes),
      });
      expect(const CampTheme().isEmpty, isTrue);
      expect(
        const CampTheme(header: HeaderStyle.digital),
        isNot(const CampTheme()),
      );
    });

    test('a scheme is drawn under its own; the panel under the camouflage', () {
      expect(ThemeCatalog.headerStyleOf(TeamScheme.dark), HeaderStyle.camo);
      ThemeCatalog.installCamp({
        TeamScheme.dark: const CampTheme(header: HeaderStyle.playbook),
      });
      expect(ThemeCatalog.headerStyleOf(TeamScheme.dark), HeaderStyle.playbook);
      expect(
        ThemeCatalog.headerStyleOf(TeamScheme.scoreboard),
        HeaderStyle.playbook,
      );
      expect(ThemeCatalog.headerStyleOf(TeamScheme.light), HeaderStyle.camo);
      // A header alone changes no color.
      expect(SchemeRoles.of(TeamScheme.dark), same(SchemeRoles.dark));
    });

    test(
      'a scheme with plain headers (True Royal, #117; Noir and Nightfall, '
      "#151) has the page's color under its dots there, with no "
      'camouflage; another pattern the editor picks is still drawn',
      () async {
        Future<Map<int, int>> colors(CampPalette p, HeaderStyle style) async {
          final recorder = ui.PictureRecorder();
          CamoPainter(
            p,
            style: style,
          ).paint(Canvas(recorder), const Size(400, 140));
          final image = await recorder.endRecording().toImage(400, 140);
          final bytes = (await image.toByteData())!;
          final counts = <int, int>{};
          for (var i = 0; i < bytes.lengthInBytes; i += 4) {
            final argb =
                bytes.getUint8(i + 3) << 24 |
                bytes.getUint8(i) << 16 |
                bytes.getUint8(i + 1) << 8 |
                bytes.getUint8(i + 2);
            counts[argb] = (counts[argb] ?? 0) + 1;
          }
          image.dispose();
          return counts;
        }

        const royal = CampPalette.trueRoyal;
        final plain = await colors(royal, HeaderStyle.camo);
        // Mostly the page's royal, and none of the camouflage's blotches.
        expect(plain[royal.page.toARGB32()]! / (400 * 140), greaterThan(0.8));
        for (final c in [royal.camoBig, royal.camoMid, royal.camoSmall]) {
          expect(plain[c.toARGB32()], isNull);
        }
        // The dots are there: something other than the page's color.
        expect(plain.length, greaterThan(1));
        // A camouflage scheme has its ground and blotches, and no page color.
        const army = CampPalette.army;
        final camo = await colors(army, HeaderStyle.camo);
        expect(camo[army.camoBig.toARGB32()], isNotNull);
        expect(camo[army.page.toARGB32()], isNull);
        // True Royal with another pattern: its camouflage colors.
        final stripes = await colors(royal, HeaderStyle.stripes);
        expect(stripes[royal.page.toARGB32()], isNull);
        expect(stripes[royal.camoGround.toARGB32()], isNotNull);
        // Nightfall's header is its charcoal page under the page's dots, and
        // Noir's its black one (#151). (Noir's biggest blotches are black
        // too, so only Nightfall's can be told from its page.)
        const nightfall = CampPalette.nightfall;
        final night = await colors(nightfall, HeaderStyle.camo);
        expect(
          night[nightfall.page.toARGB32()]! / (400 * 140),
          greaterThan(0.8),
        );
        for (final c in [
          nightfall.camoGround,
          nightfall.camoBig,
          nightfall.camoMid,
          nightfall.camoSmall,
        ]) {
          expect(night[c.toARGB32()], isNull);
        }
        const noir = CampPalette.noir;
        final black = await colors(noir, HeaderStyle.camo);
        expect(black[noir.page.toARGB32()]! / (400 * 140), greaterThan(0.8));
        expect(black[noir.camoGround.toARGB32()], isNull);
        expect(black[noir.camoMid.toARGB32()], isNull);
      },
    );

    for (final style in HeaderStyle.values.skip(1)) {
      test(
        '${style.value} is drawn in the four camouflage colors only',
        () async {
          const p = CampPalette.army;
          final recorder = ui.PictureRecorder();
          HeaderPatternPainter(
            style,
            p,
          ).paint(Canvas(recorder), HeaderPatternPainter.tile);
          final image = await recorder.endRecording().toImage(400, 140);
          final bytes = (await image.toByteData())!;
          final counts = <int, int>{};
          for (var i = 0; i < bytes.lengthInBytes; i += 4) {
            final argb =
                bytes.getUint8(i + 3) << 24 |
                bytes.getUint8(i) << 16 |
                bytes.getUint8(i + 1) << 8 |
                bytes.getUint8(i + 2);
            counts[argb] = (counts[argb] ?? 0) + 1;
          }
          image.dispose();
          final camo = {
            p.camoGround.toARGB32(),
            p.camoBig.toARGB32(),
            p.camoMid.toARGB32(),
            p.camoSmall.toARGB32(),
          };
          // Every color that covers a real share of it is one of the four (or
          // the halftone's 55% big-color wash), or, along the edges, a blend
          // of two of them.
          final colors = [
            ...camo,
            Color.alphaBlend(
              p.camoBig.withValues(alpha: 0.55),
              p.camoGround,
            ).toARGB32(),
          ];
          bool between(int c, int a, int b) {
            double? t;
            for (final shift in [16, 8, 0]) {
              final (x, y, z) = (
                c >> shift & 0xFF,
                a >> shift & 0xFF,
                b >> shift & 0xFF,
              );
              if (y == z) {
                if ((x - y).abs() > 2) return false;
                continue;
              }
              final u = (x - y) / (z - y);
              if (u < -0.02 || u > 1.02) return false;
              if (t != null && (u - t).abs() > 0.08) return false;
              t ??= u;
            }
            return true;
          }

          final main = [
            for (final MapEntry(:key, :value) in counts.entries)
              if (value > 400 * 140 * 0.01) key,
          ];
          expect(main, isNotEmpty);
          for (final argb in main) {
            expect(
              colors.any((a) => colors.any((b) => between(argb, a, b))),
              isTrue,
              reason: '${style.value}: ${argb.toRadixString(16)}',
            );
          }
          // And the ground shows, as on the camouflage.
          expect(counts[p.camoGround.toARGB32()] ?? 0, greaterThan(0));
        },
      );
    }
  });
}
