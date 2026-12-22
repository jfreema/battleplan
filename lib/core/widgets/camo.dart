import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/candy_sprinkles.dart';
import 'package:battleplan/core/widgets/header_patterns.dart';
import 'package:battleplan/core/widgets/sweater_knit.dart';
import 'package:material_ui/material_ui.dart';

/// Boot Camp Mix's camouflage header (#85, SPEC §7.4): [child] on the
/// scheme's camouflage, three layers of soft blotches on its ground color
/// with a halftone fading in from the top right, candy sprinkles over it
/// (#98, [SprinkleLayer], off the clock, the title, and the buttons) unless
/// the theme editor turned them off for the scheme (in the Super Admin
/// Panel too) or the scheme comes without them (Noir and Nightfall, #151),
/// and a 2 px ink line under it. The pattern is our own, drawn here, never
/// a real one.
///
/// The team header, Teams, Profile, and every pushed screen's top bar sit
/// on it; with [top] it reaches up under the status bar.
class CampHeader extends StatelessWidget {
  const new({required this.child, this.top = true, super.key});

  final Widget child;

  /// Whether it fills the status bar's room above [child] too.
  final bool top;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final p = c.roles.palette;
    final status = top ? MediaQuery.paddingOf(context).top : 0.0;
    // The theme editor can turn a scheme's sprinkles off, the Super Admin
    // Panel's headers too (owner's ask 2026-11-24: "id like the admin
    // panel's header to follow the sprinkles switch like the rest of the
    // app"): they can't make anything hard to read, unlike its colors.
    final sprinkles = ThemeCatalog.sprinklesOf(c.scheme);
    // The ink line over the pattern, which fills to the bottom edge.
    return SprinkleScope(
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: p.ink, width: InkLine.width),
          ),
        ),
        child: CustomPaint(
          // The theme editor's header background, if it set one (#91); the
          // Super Admin Panel's is always the camouflage, as it ships.
          painter: CamoPainter(
            p,
            style: c.shipped
                ? HeaderStyle.camo
                : ThemeCatalog.headerStyleOf(c.scheme),
          ),
          child: Stack(
            children: [
              // The sprinkles over it, under the lettering (#98).
              if (sprinkles)
                Positioned.fill(
                  child: SprinkleLayer(palette: p, statusBar: status),
                ),
              Padding(
                padding: EdgeInsets.only(top: status, bottom: 3),
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: top,
                  child: CampHeaderTheme(child: child),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints the camouflage: blotches in [palette]'s three camouflage colors
/// over its ground, and the header's halftone. The same blotches every
/// time (a fixed seed), repeated across wide screens. With another [style]
/// (#91, the theme editor's header backgrounds), that pattern in the same
/// four colors instead of the blotches (`HeaderPatternPainter`), under the
/// same halftone.
class CamoPainter extends CustomPainter {
  new(this.palette, {this.style = HeaderStyle.camo});

  final CampPalette palette;
  final HeaderStyle style;

  /// One tile of the pattern, repeated across.
  static const Size tile = Size(260, 150);

  static final List<_Blot> _blots = _layout();

  static List<_Blot> _layout() {
    final random = math.Random(85);
    final blots = <_Blot>[];
    // Big, then mid, then small blotches, each layer over the last.
    for (final (layer, count, minR, maxR) in [
      (0, 7, 26.0, 42.0),
      (1, 9, 16.0, 28.0),
      (2, 12, 7.0, 15.0),
    ]) {
      for (var i = 0; i < count; i++) {
        final center = Offset(
          random.nextDouble() * tile.width,
          random.nextDouble() * tile.height,
        );
        final radius = minR + random.nextDouble() * (maxR - minR);
        final stretch = 1.2 + random.nextDouble() * 0.9;
        final turn = random.nextDouble() * math.pi;
        final points = 7 + random.nextInt(3);
        final wobble = [
          for (var k = 0; k < points; k++) 0.62 + random.nextDouble() * 0.5,
        ];
        blots.add(_Blot(layer, center, radius, stretch, turn, wobble));
      }
    }
    return blots;
  }

  @override
  void paint(Canvas canvas, Size size) {
    _ground(canvas, size);
    // Christmas lights strung across the top (#200, `CandyTouches.lights`).
    final lights = palette.touches.lights;
    if (lights != null) {
      LightString.paint(canvas, size, lights, palette.ink);
    }
  }

  /// The pattern, the camouflage, the knitting, or the plain page, with
  /// the halftone.
  void _ground(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    if (style != HeaderStyle.camo) {
      HeaderPatternPainter(style, palette).paint(canvas, size);
      _halftone(canvas, size);
      canvas.restore();
      return;
    }
    // An ugly Christmas sweater's knitting (#200, `CandyTouches.sweater`).
    if (palette.touches.sweater) {
      SweaterKnit.paint(canvas, size, palette);
      canvas.restore();
      return;
    }
    // A scheme with plain headers (True Royal, #117; Noir and Nightfall,
    // #151): the page's color, with no blotches, no halftone, and since
    // Fresh Coat (#209) no dots under its words.
    if (palette.touches.plainHeader) {
      canvas
        ..drawRect(Offset.zero & size, Paint()..color = palette.page)
        ..restore();
      return;
    }
    // The ground under the blotches, so it's whole wherever it's drawn
    // (the theme editor's swatches, #91, as well as the header).
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.camoGround);
    final colors = [palette.camoBig, palette.camoMid, palette.camoSmall];
    // From a tile up and left of the corner, so blots that spill over a
    // tile's edge show on its neighbor and tiles join without seams.
    for (final blot in _blots) {
      final paint = Paint()..color = colors[blot.layer];
      for (var x = -tile.width; x < size.width; x += tile.width) {
        for (var y = -tile.height; y < size.height; y += tile.height) {
          canvas.drawPath(blot.path(Offset(x, y)), paint);
        }
      }
    }
    _halftone(canvas, size);
    canvas.restore();
  }

  /// Dots on a 9 px grid, fading out from the top right corner.
  void _halftone(Canvas canvas, Size size) {
    const step = 9.0;
    final corner = Offset(size.width, 0);
    final reach = math.max(size.width * 0.66, 120);
    final paint = Paint();
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        final fade = 1 - (Offset(x, y) - corner).distance / reach;
        if (fade <= 0) continue;
        paint.color = palette.headerHalftone.withValues(
          alpha: palette.headerHalftone.a * fade.clamp(0, 1),
        );
        canvas.drawCircle(Offset(x, y), 1.7, paint);
      }
    }
  }

  @override
  bool shouldRepaint(CamoPainter old) =>
      old.palette != palette || old.style != style;
}

/// One blotch: a soft lump around [center], stretched and turned.
class _Blot {
  new(
    this.layer,
    this.center,
    this.radius,
    this.stretch,
    this.turn,
    this.wobble,
  );

  final int layer;
  final Offset center;
  final double radius;
  final double stretch;
  final double turn;
  final List<double> wobble;

  Path path(Offset origin) {
    final n = wobble.length;
    final points = [
      for (var k = 0; k < n; k++)
        () {
          final a = 2 * math.pi * k / n;
          final r = radius * wobble[k];
          final local = Offset(math.cos(a) * r * stretch, math.sin(a) * r);
          // Turned, then moved to its place.
          final x = local.dx * math.cos(turn) - local.dy * math.sin(turn);
          final y = local.dx * math.sin(turn) + local.dy * math.cos(turn);
          return origin + center + Offset(x, y);
        }(),
    ];
    // A smooth closed curve through the midpoints, the points as handles.
    final path = Path();
    Offset mid(int i) => (points[i % n] + points[(i + 1) % n]) / 2;
    path.moveTo(mid(0).dx, mid(0).dy);
    for (var i = 1; i <= n; i++) {
      final p = points[i % n];
      final m = mid(i);
      path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
    }
    return path..close();
  }
}

/// A grid of round dots (#85, SPEC §7.4): the halftone on an event's date
/// pennant, the one place words still sit on dots (Fresh Coat, #209, took
/// them off the page, the plain headers and the chat's event cards). Drawn
/// over whatever is under it.
class DotGridPainter extends CustomPainter {
  new({required this.color, this.spacing = 8, this.radius = 1.15});

  final Color color;

  /// From one dot's middle to the next.
  final double spacing;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    final paint = Paint()..color = color;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(DotGridPainter old) =>
      old.color != color || old.spacing != spacing || old.radius != radius;
}

/// [child] on what the scheme's page is made of: on Ugliest Sweater Green
/// the page knitted (#200, [KnitPainter]); on every other scheme nothing
/// more than its color. Until Fresh Coat (#209) the others had a grid of
/// dots here, and Sugar Rush its candy dots, under everything to be read.
///
/// The sweater's pictures are for the pages of cards and balloons (the chat,
/// the schedule, Teams); a page whose words are on the page itself is
/// [plain], knitted in its one color.
class PageGround extends StatelessWidget {
  const new({required this.child, this.plain = false, super.key});

  final Widget child;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final palette = GumdropColors.of(context).roles.palette;
    if (!palette.touches.sweater) return child;
    return CustomPaint(
      painter: KnitPainter(palette, plain: plain),
      child: child,
    );
  }
}

/// [child]'s words and icons as they stand on the page itself where
/// [PageGround] knits its pictures: outlined in ink, thinner than in the
/// headers, so a time or a heading reads across a red stripe. On every
/// other scheme it's [child] as it is.
class KnitWords extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final palette = c.roles.palette;
    if (c.onCard || !palette.touches.sweater) return child;
    final outline = CampHeaderTheme.outlineIn(palette.ink, 1.2);
    return DefaultTextStyle.merge(
      style: TextStyle(shadows: outline),
      child: IconTheme.merge(
        data: IconThemeData(shadows: outline),
        child: child,
      ),
    );
  }
}

/// Candy stripes over a colored block (#98, Sugar Rush's date pennants): white at 20%, 7 wide every 18, rising at 45°.
class CandyStripesPainter extends CustomPainter {
  const new();

  /// The stripes over [size], from the canvas's origin.
  static void paintStripes(Canvas canvas, Size size) {
    final reach = size.width + size.height;
    final paint = Paint()..color = const Color(0x33FFFFFF);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..rotate(math.pi / 4);
    for (var x = -reach; x < reach; x += 18) {
      canvas.drawRect(Rect.fromLTWH(x, -reach, 7, reach * 2), paint);
    }
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) => paintStripes(canvas, size);

  @override
  bool shouldRepaint(CandyStripesPainter old) => false;
}

/// [child] lettered for the camouflage (#86): where the scheme's header
/// lettering isn't its page's text (Sky Blue's white on its blue
/// camouflage, over a page lettered in navy), the page's text colors, the
/// icons, and the app bar's lettering take the header's. Elsewhere it's
/// [child] as it is. On a sweater's knitting (#200) the plain words and the
/// icons are outlined in ink, as the titles are everywhere, so "Schedule"
/// beside a back button reads over snowflakes and reindeer.
class CampHeaderTheme extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  /// An outline in [ink], [width] wide, for words and icons, drawn as
  /// their shadows: eight copies around them, and a last one a little
  /// lower.
  static List<Shadow> outlineIn(Color ink, [double width = 1.7]) => [
    for (var i = 0; i < 8; i++)
      Shadow(color: ink, offset: Offset.fromDirection(i * math.pi / 4, width)),
    Shadow(color: ink, offset: Offset(0, width * 1.5)),
  ];

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final palette = c.roles.palette;
    if (c.onCard || !palette.touches.sweater) return _lettered(context);
    final theme = Theme.of(context);
    final outline = outlineIn(palette.ink);
    final bar = theme.appBarTheme;
    IconThemeData outlined(IconThemeData? icons) =>
        (icons ?? theme.iconTheme).copyWith(shadows: outline);
    return Theme(
      data: theme.copyWith(
        iconTheme: outlined(theme.iconTheme),
        appBarTheme: bar.copyWith(
          iconTheme: outlined(bar.iconTheme),
          titleTextStyle: bar.titleTextStyle?.copyWith(shadows: outline),
        ),
        textButtonTheme: TextButtonThemeData(
          style: ButtonStyle(
            textStyle: WidgetStateProperty.resolveWith(
              (s) =>
                  (theme.textButtonTheme.style?.textStyle?.resolve(s) ??
                          theme.textTheme.labelLarge)
                      ?.copyWith(shadows: outline),
            ),
          ).merge(theme.textButtonTheme.style),
        ),
      ),
      child: IconTheme.merge(
        data: IconThemeData(shadows: outline),
        child: Builder(builder: _lettered),
      ),
    );
  }

  Widget _lettered(BuildContext context) {
    final theme = Theme.of(context);
    final c = GumdropColors.of(context);
    final lettering = c.roles.palette.headerLettering;
    if (c.onCard || lettering == c.textOnPage) return child;
    final muted = lettering.withValues(alpha: 0.86);
    final header = c.copyWith(
      textOnPage: lettering,
      textPrimary: lettering,
      headingText: lettering,
      textMutedOnPage: muted,
    );
    return Theme(
      data: theme.copyWith(
        extensions: [
          for (final e in theme.extensions.values)
            if (e is GumdropColors) header else e,
        ],
        iconTheme: theme.iconTheme.copyWith(color: lettering),
        appBarTheme: theme.appBarTheme.copyWith(
          foregroundColor: lettering,
          iconTheme: IconThemeData(color: lettering),
          actionsIconTheme: IconThemeData(color: lettering),
          titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(
            color: lettering,
          ),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: lettering),
        child: IconTheme.merge(
          data: IconThemeData(color: lettering),
          child: child,
        ),
      ),
    );
  }
}
