// Made by tools/make_brand.py from the same shapes as website/logo.svg;
// change the mark there and run it again rather than editing this file.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The BattlePlan mark (SPEC §7.1), Bubble Tank: a team chat as a tank, a
/// coral chat bubble typing its three dots on a track whose four wheels are a
/// basketball, a soccer ball, a volleyball and a baseball, its straight gun up
/// and to the right, every part in a thick ink edge on a hard ink shadow, on
/// no tile: the page shows around it, so the track is Army green here (it's
/// black on the app icon's royal blue tile), to be seen on a black page. The
/// same art as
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

  static final Path _p1 = _svgPath(
    'M346 666L346 798M280 732L412 732M302.4 679.2Q332.8 732 302.4 784.8M389.6 679.2Q359.2 732 389.6 784.8',
  );

  static final Path _p2 = _svgPath(
    'M510 707.6L533.2 724.5L524.4 751.8L495.6 751.8L486.8 724.5ZM510 683.2L529.9 677.4L540.9 655.5L479.1 655.5L490.1 677.4ZM556.4 716.9L568 734L592.3 737.8L573.2 679L555.8 696.2ZM538.7 771.5L526 787.8L530 812L580 775.7L558.2 764.5ZM481.3 771.5L461.8 764.5L440 775.7L490 812L494 787.8ZM463.6 716.9L464.2 696.2L446.8 679L427.7 737.8L452 734Z',
  );

  static final Path _p3 = _svgPath(
    'M510 707.6L510 683.2M529.9 677.4L555.8 696.2M533.2 724.5L556.4 716.9M568 734L558.2 764.5M524.4 751.8L538.7 771.5M526 787.8L494 787.8M495.6 751.8L481.3 771.5M461.8 764.5L452 734M486.8 724.5L463.6 716.9M464.2 696.2L490.1 677.4',
  );

  static final Path _p4 = _svgPath(
    'M674 732Q705.7 761.1 741.1 750.5M687.2 771.2Q716.4 776.3 720.7 790.5M674 732Q633 745 624.4 780.8M633.5 723.8Q614.4 746.6 600 743.2M674 732Q683.3 690 656.5 664.6M701.3 701Q691.2 673.1 701.3 662.4',
  );

  static final Path _p5 = _svgPath(
    'M890 772.6L888.2 771.2L886.4 769.6L884.7 768L883 766.3L881.5 764.5L880 762.7L878.6 760.8L877.3 758.8L876.1 756.8L875 754.7L874 752.6L873.1 750.4L872.3 748.2L871.6 746L871 743.7L870.6 741.4L870.2 739L869.9 736.7L869.7 734.4L869.7 732L869.7 729.6L869.9 727.3L870.2 725L870.6 722.6L871 720.3L871.6 718L872.3 715.8L873.1 713.6L874 711.4L875 709.3L876.1 707.2L877.3 705.2L878.6 703.2L880 701.3L881.5 699.5L883 697.7L884.7 696L886.4 694.4L888.2 692.8L890 691.4M786 772.6L787.8 771.2L789.6 769.6L791.3 768L793 766.3L794.5 764.5L796 762.7L797.4 760.8L798.7 758.8L799.9 756.8L801 754.7L802 752.6L802.9 750.4L803.7 748.2L804.4 746L805 743.7L805.4 741.4L805.8 739L806.1 736.7L806.3 734.4L806.3 732L806.3 729.6L806.1 727.3L805.8 725L805.4 722.6L805 720.3L804.4 718L803.7 715.8L802.9 713.6L802 711.4L801 709.3L799.9 707.2L798.7 705.2L797.4 703.2L796 701.3L794.5 699.5L793 697.7L791.3 696L789.6 694.4L787.8 692.8L786 691.4',
  );

  static final Path _p6 = _svgPath(
    'M882.2 768.4L880.6 779.5M885.1 765.6L896.3 764.5M874.3 757.6L870 768M877.8 755.7L888.9 757.4M869.4 745.2L862.6 754.1M873.2 744.2L883.5 748.7M867.7 732L858.9 738.9M871.7 732L880.5 738.9M869.4 718.8L859.1 723.2M873.2 719.8L880 728.7M874.3 706.4L863.3 708.1M877.8 708.3L882.2 718.6M882.2 695.6L871.1 694.5M885.1 698.4L886.8 709.5M793.8 768.4L795.4 779.5M790.9 765.6L779.7 764.5M801.7 757.6L806 768M798.2 755.7L787.1 757.4M806.6 745.2L813.4 754.1M802.8 744.2L792.5 748.7M808.3 732L817.1 738.9M804.3 732L795.5 738.9M806.6 718.8L816.9 723.2M802.8 719.8L796 728.7M801.7 706.4L812.7 708.1M798.2 708.3L793.8 718.6M793.8 695.6L804.9 694.5M790.9 698.4L789.2 709.5',
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _tile, size.height / _tile)
      ..save()
      ..translate(-31, 6)
      ..scaleAbout(1.1264, 543, 506)
      ..save()
      ..translate(-8, 0)
      ..scaleAbout(1, 520, 512)
      ..save()
      ..translate(24, 24)
      ..drawPath(_p0, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p0, _stroke(const Color(0xFF0B0B0A), 44))
      ..drawRRect(
        _rrect(228, 614, 728, 236, 118),
        _fill(const Color(0xFF0B0B0A)),
      )
      ..drawRRect(
        _rrect(228, 614, 728, 236, 118),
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
      ..drawCircle(const Offset(304, 390), 50, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(304, 390),
        50,
        _stroke(const Color(0xFF0B0B0A), 28),
      )
      ..drawCircle(
        const Offset(304, 390),
        50,
        _blend(
          const Offset(0, 340),
          const Offset(0, 440),
          const Color(0xFFFFFFFF),
          const Color(0xFFEFE3C4),
        ),
      )
      ..drawCircle(const Offset(460, 390), 50, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(460, 390),
        50,
        _stroke(const Color(0xFF0B0B0A), 28),
      )
      ..drawCircle(
        const Offset(460, 390),
        50,
        _blend(
          const Offset(0, 340),
          const Offset(0, 440),
          const Color(0xFFFFFFFF),
          const Color(0xFFEFE3C4),
        ),
      )
      ..drawCircle(const Offset(616, 390), 50, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(616, 390),
        50,
        _stroke(const Color(0xFF0B0B0A), 28),
      )
      ..drawCircle(
        const Offset(616, 390),
        50,
        _blend(
          const Offset(0, 340),
          const Offset(0, 440),
          const Color(0xFFFFFFFF),
          const Color(0xFFEFE3C4),
        ),
      )
      ..drawRRect(
        _rrect(228, 614, 728, 236, 118),
        _fill(const Color(0xFF0B0B0A)),
      )
      ..drawRRect(
        _rrect(228, 614, 728, 236, 118),
        _stroke(const Color(0xFF0B0B0A), 44),
      )
      ..drawRRect(
        _rrect(228, 614, 728, 236, 118),
        _fill(const Color(0xFF4A5327)),
      )
      ..drawCircle(const Offset(346, 732), 66, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(346, 732),
        66,
        _stroke(const Color(0xFF0B0B0A), 12),
      )
      ..save()
      ..clipRRect(_rrect(280, 666, 132, 132, 66))
      ..drawCircle(const Offset(346, 732), 66, _fill(const Color(0xFFD9661A)))
      ..drawCircle(
        const Offset(340.1, 725.4),
        66,
        _fill(const Color(0xFFFF9A3C)),
      )
      ..save()
      ..rotateAbout(-24, 346, 732)
      ..drawPath(_p1, _stroke(const Color(0xFF2A1606), 7))
      ..restore()
      ..restore()
      ..drawCircle(const Offset(510, 732), 66, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(510, 732),
        66,
        _stroke(const Color(0xFF0B0B0A), 12),
      )
      ..save()
      ..clipRRect(_rrect(444, 666, 132, 132, 66))
      ..drawCircle(const Offset(510, 732), 66, _fill(const Color(0xFFD9DCE0)))
      ..drawCircle(
        const Offset(504.1, 725.4),
        66,
        _fill(const Color(0xFFFFFFFF)),
      )
      ..save()
      ..rotateAbout(14, 510, 732)
      ..drawPath(_p2, _fill(const Color(0xFF17181B)))
      ..drawPath(_p3, _stroke(const Color(0xFF17181B), 6))
      ..restore()
      ..restore()
      ..drawCircle(const Offset(674, 732), 66, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(674, 732),
        66,
        _stroke(const Color(0xFF0B0B0A), 12),
      )
      ..save()
      ..clipRRect(_rrect(608, 666, 132, 132, 66))
      ..drawCircle(const Offset(674, 732), 66, _fill(const Color(0xFFD6DCEA)))
      ..drawCircle(
        const Offset(668.1, 725.4),
        66,
        _fill(const Color(0xFFFFFFFF)),
      )
      ..save()
      ..rotateAbout(10, 674, 732)
      ..drawPath(_p4, _stroke(const Color(0xFF1748D4), 8))
      ..restore()
      ..restore()
      ..drawCircle(const Offset(838, 732), 66, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(838, 732),
        66,
        _stroke(const Color(0xFF0B0B0A), 12),
      )
      ..save()
      ..clipRRect(_rrect(772, 666, 132, 132, 66))
      ..drawCircle(const Offset(838, 732), 66, _fill(const Color(0xFFE6DAC0)))
      ..drawCircle(
        const Offset(832.1, 725.4),
        66,
        _fill(const Color(0xFFFFF8EA)),
      )
      ..save()
      ..rotateAbout(64, 838, 732)
      ..drawPath(_p5, _stroke(const Color(0xFFD92B2B), 7))
      ..drawPath(_p6, _stroke(const Color(0xFFD92B2B), 9))
      ..restore()
      ..restore()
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
