// Made by tools/make_brand.py from the same shapes as website/logo.svg;
// change the mark there and run it again rather than editing this file.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The BattlePlan mark (SPEC §7.1), Bubble Tank: a team chat as a tank, a
/// plain coral chat bubble on a yellow pill of a track with three white dots
/// on it, its straight gun up and to the right, every part in a thick ink edge
/// on a hard ink shadow, on no tile: the page shows around it, and the yellow
/// track shows on a black page as well as a light one. The same art as
/// `website/logo.svg`, painted from its shapes so it's sharp at any size and needs
/// no image to load.
/// Decorative: screen readers skip it, as the app's name is always written
/// next to it.
class BrandMark extends StatelessWidget {
  const new({this.size = 72, super.key});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  const new();

  // The art is drawn in the SVGs' 1024 coordinates.
  static const _tile = 1024.0;

  static final Path _p0 = _svgPath(
    'M300 190L620 190Q649.8 190 677.4 201.4Q705 212.8 726.1 233.9Q747.2 255 758.6 282.6Q770 310.2 770 340L770 446Q770 475.8 758.6 503.4Q747.2 531 726.1 552.1Q705 573.2 677.4 584.6Q649.8 596 620 596L400 596L122 786L230 596L300 596Q270.2 596 242.6 584.6Q215 573.2 193.9 552.1Q172.8 531 161.4 503.4Q150 475.8 150 446L150 340Q150 310.2 161.4 282.6Q172.8 255 193.9 233.9Q215 212.8 242.6 201.4Q270.2 190 300 190Z',
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _tile, size.height / _tile)
      ..save()
      ..translate(-35, 5)
      ..scaleAbout(1.1365, 547, 507)
      ..save()
      ..translate(0, 0)
      ..scaleAbout(1, 512, 512)
      ..save()
      ..translate(24, 24)
      ..drawPath(_p0, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p0, _stroke(const Color(0xFF0B0B0A), 44))
      ..drawRRect(
        _rrect(280, 612, 644, 240, 120),
        _fill(const Color(0xFF0B0B0A)),
      )
      ..drawRRect(
        _rrect(280, 612, 644, 240, 120),
        _stroke(const Color(0xFF0B0B0A), 44),
      )
      ..save()
      ..translate(640, 310)
      ..rotateAbout(-24, 0, 0)
      ..drawRRect(_rrect(0, -30, 268, 60, 7), _fill(const Color(0xFF0B0B0A)))
      ..drawRRect(
        _rrect(0, -30, 268, 60, 7),
        _stroke(const Color(0xFF0B0B0A), 44),
      )
      ..drawRRect(_rrect(246, -49, 72, 98, 9), _fill(const Color(0xFF0B0B0A)))
      ..drawRRect(
        _rrect(246, -49, 72, 98, 9),
        _stroke(const Color(0xFF0B0B0A), 44),
      )
      ..restore()
      ..restore()
      ..save()
      ..translate(640, 310)
      ..rotateAbout(-24, 0, 0)
      ..drawRRect(_rrect(0, -30, 268, 60, 7), _fill(const Color(0xFF0B0B0A)))
      ..drawRRect(
        _rrect(0, -30, 268, 60, 7),
        _stroke(const Color(0xFF0B0B0A), 44),
      )
      ..drawRRect(
        _rrect(0, -30, 268, 60, 7),
        _blend(
          const Offset(0, -30),
          const Offset(0, 30),
          const Color(0xFFFF9480),
          const Color(0xFFE9573F),
        ),
      )
      ..drawRRect(_rrect(246, -49, 72, 98, 9), _fill(const Color(0xFF0B0B0A)))
      ..drawRRect(
        _rrect(246, -49, 72, 98, 9),
        _stroke(const Color(0xFF0B0B0A), 44),
      )
      ..drawRRect(_rrect(246, -49, 72, 98, 9), _fill(const Color(0xFFF2644C)))
      ..restore()
      ..drawPath(_p0, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p0, _stroke(const Color(0xFF0B0B0A), 44))
      ..drawPath(
        _p0,
        _blend(
          const Offset(0, 190),
          const Offset(0, 786),
          const Color(0xFFFF9480),
          const Color(0xFFF2644C),
        ),
      )
      ..drawRRect(
        _rrect(280, 612, 644, 240, 120),
        _fill(const Color(0xFF0B0B0A)),
      )
      ..drawRRect(
        _rrect(280, 612, 644, 240, 120),
        _stroke(const Color(0xFF0B0B0A), 44),
      )
      ..drawRRect(
        _rrect(280, 612, 644, 240, 120),
        _blend(
          const Offset(0, 612),
          const Offset(0, 852),
          const Color(0xFFFFE266),
          const Color(0xFFF5BE14),
        ),
      )
      ..drawCircle(const Offset(400, 732), 46, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(400, 732),
        46,
        _stroke(const Color(0xFF0B0B0A), 24),
      )
      ..drawCircle(
        const Offset(400, 732),
        46,
        _blend(
          const Offset(0, 686),
          const Offset(0, 778),
          const Color(0xFFFFFFFF),
          const Color(0xFFEFE3C4),
        ),
      )
      ..drawCircle(const Offset(602, 732), 46, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(602, 732),
        46,
        _stroke(const Color(0xFF0B0B0A), 24),
      )
      ..drawCircle(
        const Offset(602, 732),
        46,
        _blend(
          const Offset(0, 686),
          const Offset(0, 778),
          const Color(0xFFFFFFFF),
          const Color(0xFFEFE3C4),
        ),
      )
      ..drawCircle(const Offset(804, 732), 46, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(804, 732),
        46,
        _stroke(const Color(0xFF0B0B0A), 24),
      )
      ..drawCircle(
        const Offset(804, 732),
        46,
        _blend(
          const Offset(0, 686),
          const Offset(0, 778),
          const Color(0xFFFFFFFF),
          const Color(0xFFEFE3C4),
        ),
      )
      ..restore()
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

/// A rounded rectangle from the SVG's x, y, width, height and corner radius.
RRect _rrect(double x, double y, double w, double h, double r) =>
    RRect.fromLTRBR(x, y, x + w, y + h, Radius.circular(r));

Paint _fill(Color color) => Paint()..color = color;

/// A fill that runs from one color at [from] into another at [to], as the
/// SVGs' linear gradients do: the bubble from its top to its tail, the barrel
/// across it.
Paint _blend(Offset from, Offset to, Color first, Color last) =>
    Paint()..shader = ui.Gradient.linear(from, to, [first, last]);

/// An outline centred on the shape's edge, with round joins and round ends
/// like the SVGs'.
Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

/// The SVGs' transforms, so the painter is one cascade.
extension on Canvas {
  /// SVG's rotate(degrees cx cy).
  void rotateAbout(double degrees, double cx, double cy) => this
    ..translate(cx, cy)
    ..rotate(degrees * math.pi / 180)
    ..translate(-cx, -cy);

  /// Scales by k about (cx, cy).
  void scaleAbout(double k, double cx, double cy) => this
    ..translate(cx, cy)
    ..scale(k)
    ..translate(-cx, -cy);
}

/// A path from SVG path data with absolute M, L, Q and Z commands only, which
/// is all the mark uses.
Path _svgPath(String d) {
  final path = Path();
  final tokens = RegExp('[MLQZ]|-?[0-9.]+').allMatches(d).map((m) => m[0]!);
  final it = tokens.iterator;
  double next() {
    it.moveNext();
    return double.parse(it.current);
  }

  while (it.moveNext()) {
    switch (it.current) {
      case 'M':
        path.moveTo(next(), next());
      case 'L':
        path.lineTo(next(), next());
      case 'Q':
        path.quadraticBezierTo(next(), next(), next(), next());
      case 'Z':
        path.close();
    }
  }
  return path;
}

/// The app's name as the logo writes it (SPEC §7.1): "BattlePlan" in Lilita
/// One's bubbly letters, white on a navy hard drop straight down, the look of
/// the Candy Pop scheme's header titles. [outlined] gives the letters a navy
/// edge as well, for a light page. Painted from the same outlines as
/// `website/wordmark.svg`; screen readers hear [label].
class BrandWordmark extends StatelessWidget {
  const new({
    required this.label,
    this.height = 44,
    this.outlined = false,
    super.key,
  });

  final String label;

  /// The box's height: the letters' cap height is two thirds of it.
  final double height;

  final bool outlined;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: CustomPaint(
      size: Size(height * _WordmarkPainter.aspect, height),
      painter: _WordmarkPainter(outlined: outlined),
    ),
  );
}

class _WordmarkPainter extends CustomPainter {
  const new({required this.outlined});

  final bool outlined;

  /// The box round the letters, their drop and their edge, in font units.
  static const _box = Rect.fromLTWH(16, -748, 4504, 1052);

  static double get aspect => _box.width / _box.height;

  static final Path _letters = _svgPath(
    'M541 -519Q541 -415 451 -361Q500 -343 533 -299Q566 -255 566 -174Q566 -94 506 -47Q447 0 336 0L100 0Q83 0 72 -12Q61 -23 61 -42L61 -682Q61 -693 64 -696Q68 -700 79 -700L307 -700Q541 -700 541 -519ZM253 -538L253 -407L258 -407Q354 -407 354 -471Q354 -506 336 -522Q317 -538 274 -538ZM253 -289L253 -159L271 -159Q314 -159 334 -175Q354 -191 354 -226Q354 -261 336 -275Q317 -289 274 -289ZM702 -363Q674 -413 674 -444Q674 -476 691 -485Q748 -510 848 -510Q947 -510 988 -464Q1029 -417 1029 -326L1029 -168L1063 -168Q1080 -168 1090 -148Q1099 -128 1099 -93Q1099 -58 1082 -24Q1064 10 1034 10Q980 10 947 -19Q932 -31 924 -48Q878 10 781 10Q708 10 658 -42Q608 -94 608 -165Q608 -328 803 -328L858 -328L858 -338Q858 -364 850 -372Q841 -379 810 -379Q772 -379 702 -363ZM782 -179Q782 -157 794 -146Q806 -134 824 -134Q843 -134 858 -149L858 -226L830 -226Q782 -226 782 -179ZM1386 -6Q1386 6 1302 6Q1202 2 1202 -7L1202 -361L1151 -361Q1131 -361 1131 -430Q1131 -448 1135 -474Q1138 -500 1149 -500L1202 -500L1202 -588Q1202 -608 1287 -608Q1371 -608 1371 -592L1371 -528L1372 -500L1457 -500Q1474 -500 1474 -430Q1474 -360 1457 -360L1386 -360ZM1754 -6Q1754 6 1670 6Q1570 2 1570 -7L1570 -361L1519 -361Q1499 -361 1499 -430Q1499 -448 1503 -474Q1506 -500 1517 -500L1570 -500L1570 -588Q1570 -608 1655 -608Q1739 -608 1739 -592L1739 -528L1740 -500L1825 -500Q1842 -500 1842 -430Q1842 -360 1825 -360L1754 -360ZM2074 -8Q2074 1 1972 1Q1892 0 1892 -7L1892 -688Q1892 -703 1989 -703Q2074 -700 2074 -693ZM2542 -27Q2479 10 2380 10Q2281 10 2213 -58Q2145 -125 2145 -244Q2145 -364 2211 -437Q2276 -510 2376 -510Q2476 -510 2531 -459Q2585 -408 2585 -335Q2585 -173 2399 -173L2330 -173Q2330 -143 2347 -132Q2363 -120 2395 -120Q2465 -120 2528 -152Q2529 -153 2537 -138Q2561 -95 2561 -66Q2561 -36 2542 -27ZM2417 -316Q2417 -358 2376 -358Q2357 -358 2343 -346Q2330 -335 2330 -313L2330 -282L2384 -282Q2417 -282 2417 -316ZM2742 2Q2651 2 2651 -18L2651 -666Q2651 -700 2682 -700L2858 -700Q3006 -700 3071 -639Q3137 -578 3137 -462Q3137 -366 3075 -286Q3044 -246 2984 -222Q2924 -198 2844 -198L2844 -19Q2844 -7 2807 -2Q2769 2 2742 2ZM2844 -526L2844 -368L2857 -368Q2892 -368 2916 -390Q2940 -412 2940 -452Q2940 -492 2923 -509Q2907 -526 2865 -526ZM3402 -8Q3402 1 3300 1Q3220 0 3220 -7L3220 -688Q3220 -703 3317 -703Q3402 -700 3402 -693ZM3555 -363Q3527 -413 3527 -444Q3527 -476 3544 -485Q3601 -510 3701 -510Q3800 -510 3841 -464Q3882 -417 3882 -326L3882 -168L3916 -168Q3933 -168 3943 -148Q3952 -128 3952 -93Q3952 -58 3935 -24Q3917 10 3887 10Q3833 10 3800 -19Q3785 -31 3777 -48Q3731 10 3634 10Q3561 10 3511 -42Q3461 -94 3461 -165Q3461 -328 3656 -328L3711 -328L3711 -338Q3711 -364 3703 -372Q3694 -379 3663 -379Q3625 -379 3555 -363ZM3635 -179Q3635 -157 3647 -146Q3659 -134 3677 -134Q3696 -134 3711 -149L3711 -226L3683 -226Q3635 -226 3635 -179ZM4218 -6Q4218 1 4146 1Q4046 -2 4046 -10L4046 -334L4020 -334Q3994 -334 3986 -378Q3984 -391 3984 -404Q3984 -435 3996 -466Q4014 -510 4052 -510Q4090 -510 4120 -492Q4150 -474 4160 -456Q4223 -510 4310 -510Q4397 -510 4436 -463Q4475 -416 4475 -309L4475 -9Q4475 3 4390 3Q4304 3 4304 -9L4304 -298Q4304 -348 4269 -348Q4259 -348 4241 -340Q4223 -331 4218 -327Z',
  );

  @override
  void paint(Canvas canvas, Size size) {
    final drop = _letters.shift(const Offset(0, 70));
    canvas
      ..save()
      ..scale(size.width / _box.width, size.height / _box.height)
      ..translate(-_box.left, -_box.top);
    if (outlined) {
      canvas
        ..drawPath(drop, _stroke(const Color(0xFF0B1640), 90))
        ..drawPath(_letters, _stroke(const Color(0xFF0B1640), 90));
    }
    canvas
      ..drawPath(drop, _fill(const Color(0xFF0B1640)))
      ..drawPath(_letters, _fill(const Color(0xFFFFFFFF)))
      ..restore();
  }

  @override
  bool shouldRepaint(_WordmarkPainter oldDelegate) =>
      oldDelegate.outlined != outlined;
}
