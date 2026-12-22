import 'dart:ui' as ui;

import 'package:battleplan/core/design/camp_palette.dart';
import 'package:flutter/rendering.dart';

/// Christmas lights (#200, `CandyTouches.lights`): a wire swagging across
/// the top of a header, dipping 7 between posts 104 apart, with a bulb
/// hanging every 26 in the scheme's bulb colors in turn, each in a soft
/// glow and tipped a little this way or that, as a string hung by hand is.
abstract final class LightString {
  /// Between bulbs, along the wire.
  static const double spacing = 26;

  /// One swag of the wire: four bulbs.
  static const double swag = 104;

  /// The room the wire and its bulbs' glow take, from the top.
  static const double height = 34;

  /// A bulb's glass, hanging from its socket at the origin: pointed at
  /// the bottom.
  static final Path _glass = Path()
    ..moveTo(0, 3.6)
    ..cubicTo(-5, 3.8, -4.4, 11.2, 0, 15)
    ..cubicTo(4.4, 11.2, 5, 3.8, 0, 3.6)
    ..close();

  /// How each bulb in a swag tips, in turn.
  static const List<double> _tips = [-0.22, 0.12, 0.28, -0.08];

  /// The wire's height at [x]: 2.5 at each post, 9.5 at the bottom of the
  /// swag between.
  static double wireAt(double x) {
    final t = (x % swag) / swag * 2 - 1;
    return 2.5 + 7 * (1 - t * t);
  }

  /// The wire across [size]'s top and its bulbs in [colors], on [wire].
  static void paint(Canvas canvas, Size size, List<Color> colors, Color wire) {
    final path = Path()..moveTo(0, wireAt(0));
    for (var x = 2.0; x <= size.width + 2; x += 2) {
      path.lineTo(x, wireAt(x));
    }
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = wire,
      );
    var i = 0;
    for (var x = spacing / 2; x < size.width + spacing; x += spacing, i++) {
      bulb(
        canvas,
        Offset(x, wireAt(x)),
        colors[i % colors.length],
        wire,
        turn: _tips[i % _tips.length],
      );
    }
    canvas.restore();
  }

  /// One bulb hanging from [top]: a socket in [wire], a pointed glass in
  /// [color] outlined in [wire] with a shine, in a glow of [color]; turned
  /// [turn] from hanging straight down and [scale] times the size.
  static void bulb(
    Canvas canvas,
    Offset top,
    Color color,
    Color wire, {
    double turn = 0,
    double scale = 1,
  }) {
    canvas
      ..save()
      ..translate(top.dx, top.dy)
      ..rotate(turn)
      ..scale(scale)
      ..drawCircle(
        const Offset(0, 9.5),
        8.5,
        Paint()
          ..color = color.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      )
      ..drawPath(_glass, Paint()..color = color)
      ..drawPath(
        _glass,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = wire,
      )
      ..drawRRect(
        RRect.fromLTRBR(-2.3, 0, 2.3, 4.4, const Radius.circular(0.9)),
        Paint()..color = wire,
      )
      ..drawOval(
        const Rect.fromLTWH(-2.2, 6, 1.5, 3.4),
        Paint()..color = const Color(0x8CFFFFFF),
      )
      ..restore();
  }
}

/// A [LightString] alone, over what isn't a header (a phone's whiteboard).
class LightStringPainter extends CustomPainter {
  const new(this.colors, this.wire);

  final List<Color> colors;
  final Color wire;

  @override
  void paint(Canvas canvas, Size size) =>
      LightString.paint(canvas, size, colors, wire);

  @override
  bool shouldRepaint(LightStringPainter old) =>
      old.colors != colors || old.wire != wire;
}

/// A knitted design (#200): rows of V stitches, each row's letters naming
/// its yarns and repeating across, the rows repeating down. Thousands of
/// stitches cover a page, so one repeat of the design is drawn once into an
/// image and that image is tiled, which costs a frame nothing more than a
/// picture would. The image is kept for as long as the app runs: there are
/// two designs (the page's and the headers') in one scheme.
final class KnitDesign {
  new({required this.rows, required this.stitch})
    : _across = rows.map((r) => r.length).reduce(_lcm);

  /// Every row of the design, top down.
  final List<String> rows;

  /// One stitch, across and down.
  final double stitch;

  /// How many stitches across before every row is where it began.
  final int _across;

  /// One repeat of the design: where the tiles join.
  Size get repeat => Size(_across * stitch, rows.length * stitch);

  final _tiles = <String, ui.Image>{};

  static int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);

  static int _lcm(int a, int b) => a ~/ _gcd(a, b) * b;

  /// One stitch [stitch] across and down, a V: two slim ovals leaning in.
  static Path vOf(double stitch) {
    Path half(double x, double lean) {
      final oval = Path()
        ..addOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: stitch * 0.58,
            height: stitch * 1.08,
          ),
        );
      final turn = Matrix4.rotationZ(lean)
        ..setTranslationRaw(x, stitch * 0.5, 0);
      return oval.transform(turn.storage);
    }

    return Path()
      ..addPath(half(stitch * 0.29, -0.55), Offset.zero)
      ..addPath(half(stitch * 0.71, 0.55), Offset.zero);
  }

  /// The design over [size]: every stitch in its yarn's color from [yarns]
  /// (by the rows' letters, drawn in the map's order), on [between], which
  /// shows between the stitches.
  void paint(
    Canvas canvas,
    Size size,
    Map<String, Color> yarns,
    Color between,
  ) {
    // As sharp as the screen, and no sharper than a phone's 3 to 1.
    final view = ui.PlatformDispatcher.instance.implicitView;
    final ratio = (view?.devicePixelRatio ?? 1).clamp(1.0, 3.0);
    final width = (repeat.width * ratio).ceil();
    final height = (repeat.height * ratio).ceil();
    // A tile is its size in pixels and its colors, in order.
    final key = [
      width,
      height,
      between.toARGB32(),
      for (final MapEntry(:key, :value) in yarns.entries)
        '$key${value.toARGB32()}',
    ].join(' ');
    final tile = _tiles[key] ??= _tile(width, height, yarns, between);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.ImageShader(
          tile,
          TileMode.repeated,
          TileMode.repeated,
          // The image's pixels back to the design's size, so the tiles
          // join where the design repeats whatever the screen's ratio.
          Matrix4.diagonal3Values(
            repeat.width / width,
            repeat.height / height,
            1,
          ).storage,
          filterQuality: FilterQuality.medium,
        ),
    );
  }

  /// One repeat of the design, [width] by [height] pixels.
  ui.Image _tile(
    int width,
    int height,
    Map<String, Color> yarns,
    Color between,
  ) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(width / repeat.width, height / repeat.height)
      ..drawRect(Offset.zero & repeat, Paint()..color = between);
    final v = vOf(stitch);
    final paths = {for (final k in yarns.keys) k: Path()};
    for (var row = 0; row < rows.length; row++) {
      final line = rows[row];
      // A stitch leans a little past its place, so the column before the
      // first and the one after the last are drawn too, and the tiles
      // join without a seam.
      for (var col = -1; col <= _across; col++) {
        paths[line[col % line.length]]!.addPath(
          v,
          Offset(col * stitch, row * stitch),
        );
      }
    }
    for (final MapEntry(:key, :value) in paths.entries) {
      canvas.drawPath(value, Paint()..color = yarns[key]!);
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }
}

/// An ugly Christmas sweater's Fair Isle (#200, `CandyTouches.sweater`),
/// knitted across a header one V stitch every 3 px, top down: a stripe, a
/// row of teeth, dots, snowflakes, trees and reindeer, dots, the teeth
/// upside down, a stripe, and a checked row; then again. `B` is the
/// camouflage's big color, `M` its middle, `S` its small, and `.` its
/// ground.
abstract final class SweaterKnit {
  /// The motifs' seven rows: a snowflake, a tree, a reindeer, and a tree,
  /// each with two stitches after it (9 + 9 + 11 + 9 across).
  static const List<String> _motifs = [
    '...M........S.....M.M...........S.....',
    '.M.M.M.....BBB.....MM..........BBB....',
    '..MMM.....BBBBB...MMM.........BBBBB...',
    'MMMMMMM....BBB......MMMMMMM....BBB....',
    '..MMM.....BBBBB.....MMMMMMM...BBBBB...',
    '.M.M.M...BBBBBBB....M.M.M.M..BBBBBBB..',
    '...M........B.......M.M.M.M.....B.....',
  ];

  /// Every row of the yoke, top down; each repeats across.
  static final KnitDesign design = KnitDesign(
    stitch: 3,
    rows: const [
      'B',
      'B',
      '...MM...',
      '..MMMM..',
      '.MMMMMM.',
      '.',
      '..S.',
      '.',
      ..._motifs,
      '.',
      '..S.',
      '.',
      '.MMMMMM.',
      '..MMMM..',
      '...MM...',
      'B',
      'B',
      'S.',
      'B',
    ],
  );

  /// The knitting over [size], in [palette]'s camouflage colors, on a
  /// shade of its ground between the stitches.
  static void paint(Canvas canvas, Size size, CampPalette palette) {
    final ground = palette.camoGround;
    design.paint(canvas, size, {
      '.': ground,
      'B': palette.camoBig,
      'M': palette.camoMid,
      'S': palette.camoSmall,
    }, Color.lerp(ground, const Color(0xFF000000), 0.28)!);
  }
}

/// The page knitted (#200, `CandyTouches.sweater`), one V stitch every 5 px
/// in the page's color over a shade of it. Where the scheme names its three
/// yarns (`CandyTouches.knit`), a sweater's design is knitted in, band
/// after band down the page: stripes, teeth, dots, a row of snowflakes,
/// trees and reindeer, more stripes, and a row of diamonds. `L` is the
/// light yarn, `B` the second color, `D` the dark one, and `.` the page.
class KnitPainter extends CustomPainter {
  const new(this.palette, {this.plain = false});

  /// The scheme: its page color and its yarns.
  final CampPalette palette;

  /// Knitted in the page's own color alone, with no pictures: under a page
  /// of words, which stay as easy to read as on the color itself.
  final bool plain;

  /// Every row of the design, top down; each repeats across, and the lot
  /// repeats down the page.
  static final KnitDesign design = KnitDesign(
    stitch: 5,
    rows: const [
      'B',
      'B',
      '...LL...',
      '..LLLL..',
      '.LLLLLL.',
      '.',
      '..D.',
      '.',
      // A snowflake, a tree, a reindeer, and a tree (9 + 9 + 11 + 9
      // across).
      '...L........L.....L.L...........L.....',
      '.L.L.L.....BBB.....LL..........BBB....',
      '..LLL.....BBBBB...LLL.........BBBBB...',
      'LLLLLLL....BBB......LLLLLLL....BBB....',
      '..LLL.....BBBBB.....LLLLLLL...BBBBB...',
      '.L.L.L...BBBBBBB....L.L.L.L..BBBBBBB..',
      '...L........D.......L.L.L.L.....D.....',
      '.',
      '..D.',
      '.',
      '.LLLLLL.',
      '..LLLL..',
      '...LL...',
      'B',
      'B',
      'D.',
      'B',
      '.',
      '.',
      // Diamonds.
      '...L....',
      '..LBL...',
      '.LB.BL..',
      'LB.D.BL.',
      '.LB.BL..',
      '..LBL...',
      '...L....',
      '.',
      '.',
    ],
  );

  /// A page with no design named: every stitch in the page's color.
  static final KnitDesign _plain = KnitDesign(stitch: 5, rows: const ['.']);

  @override
  void paint(Canvas canvas, Size size) {
    final yarns = palette.touches.knit;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    (yarns == null || plain ? _plain : design).paint(
      canvas,
      size,
      {
        '.': palette.page,
        if (yarns != null && !plain) ...{
          'L': yarns[0],
          'B': yarns[1],
          'D': yarns[2],
        },
      },
      // Between the stitches, a shade of the page.
      Color.lerp(palette.page, const Color(0xFF000000), 0.16)!,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(KnitPainter old) =>
      old.palette != palette || old.plain != plain;
}
