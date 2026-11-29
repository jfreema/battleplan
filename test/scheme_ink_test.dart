// The theme editor's server check reads the Boot Camp Mix schemes' colors
// from shared/constants.json (#88). They must be the app's, or a theme the
// app allows could be refused (or the other way round).
import 'dart:convert';
import 'dart:io';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The theme editor's server check starts from each Boot Camp Mix
  // scheme's colors as it ships (#88): campPalettes, which must be the
  // app's CampPalette, every token the editor changes.
  test("campPalettes is each Boot Camp Mix scheme's colors as it ships", () {
    final json = jsonDecode(
      File('shared/constants.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final palettes = Map.of(json['campPalettes'] as Map<String, dynamic>)
      ..remove(r'$comment');
    expect(palettes.keys.toSet(), {for (final s in bootCampSchemes) s.value});
    for (final scheme in bootCampSchemes) {
      final p = SchemeRoles.builtIn(scheme).palette;
      expect(palettes[scheme.value], {
        for (final c in CampColor.values) c.value: ColorMath.hex(p.colorOf(c)),
      }, reason: '${scheme.value}: run the change through campPalettes too');
    }
  });

  // The server also checks the header's lettering against the page in the
  // schemes whose own header is plain (#117): campPlainHeaders, which must
  // be the schemes whose palette says so.
  test('campPlainHeaders is the schemes whose own header is plain', () {
    final json = jsonDecode(
      File('shared/constants.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final plain = json['campPlainHeaders'] as Map<String, dynamic>;
    expect(plain['schemes'], [
      for (final s in bootCampSchemes)
        if (SchemeRoles.builtIn(s).palette.touches.plainHeader) s.value,
    ]);
    expect(plain['schemes'], ['candypop']);
  });
}
