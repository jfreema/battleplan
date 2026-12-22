// The key screens with real fonts (the bundled Lilita One, Battleplan Sans
// and Battleplan Stencil, Material Symbols for icons) in every color scheme
// ([bootCampSchemes]), at a phone size (one at a wide size), at 2x, to look
// at in review (ARCH §9). Fonts rasterize a little differently on each operating
// system, so these compare only on the one that made them
// ([readableGoldensOs]), and CI (Linux) skips them: they're for looking at
// a change, not for catching one.
//
// Update after an intended change (on that system):
//   flutter test --tags golden --update-goldens
@Tags(['golden'])
library;

import 'dart:io';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/golden.dart';
import '../helpers/scenes.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    useTolerantGoldens();
  });

  final skip = Platform.operatingSystem == readableGoldensOs
      ? null
      : 'Readable goldens compare on $readableGoldensOs only';

  /// [pump]'s screen in [scheme], drawn at 2x so the text is sharp, with
  /// real shadows rather than the test's solid outlines (reset before the
  /// test ends, as the test framework checks).
  Future<void> shoot(
    WidgetTester tester,
    String name,
    Future<void> Function(WidgetTester, {required TeamScheme scheme}) pump,
    TeamScheme scheme,
  ) async {
    await pump(tester, scheme: scheme);
    debugDisableShadows = false;
    final logical = tester.view.physicalSize / tester.view.devicePixelRatio;
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = logical * 2;
    try {
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('readable/${name}_${scheme.value}.png'),
      );
    } finally {
      debugDisableShadows = true;
    }
  }

  for (final MapEntry(key: name, value: pump) in goldenScreens.entries) {
    // The five color schemes (SET-2).
    for (final scheme in bootCampSchemes) {
      testWidgets('$name (${scheme.value})', skip: skip != null, (
        tester,
      ) async {
        await shoot(tester, name, pump, scheme);
      });
    }
  }

  // A special edition scheme (#200) on the screens that show the most of
  // it: the knitted page, the knitted headers under their lights, the
  // cards, the bars and the boards on a sweater (#209). Not every screen,
  // since each picture of knitting is a big file.
  for (final scheme in specialEditionSchemes) {
    for (final name in const [
      'chat',
      'schedule',
      'event_details',
      'teams',
      'team_settings',
      'plays_volleyball',
      'play_baseball',
    ]) {
      testWidgets('$name (${scheme.value})', skip: skip != null, (
        tester,
      ) async {
        await shoot(tester, name, goldenScreens[name]!, scheme);
      });
    }
  }

  // As a computer shows them (a Mac's browser).
  for (final MapEntry(key: name, value: pump) in computerScreens.entries) {
    for (final scheme in bootCampSchemes) {
      testWidgets(
        '$name (${scheme.value})',
        skip: skip != null,
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        (tester) async {
          await shoot(tester, name, pump, scheme);
        },
      );
    }
  }
}
