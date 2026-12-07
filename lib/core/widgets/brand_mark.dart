// Made by tools/make_brand.py from the same shapes as website/logo.svg;
// change the mark there and run it again rather than editing this file.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The BattlePlan mark (SPEC §7.1), BP Tank: the app's initials as a tank, a
/// heavy leaning coral B and P on a track whose four wheels are a basketball,
/// a soccer ball, a volleyball and a baseball, its gun up and to the right,
/// every part in a thick ink edge on a hard ink shadow, on no tile: the page
/// shows around it, so the track is Army green here (it's black on the app
/// icon's royal blue tile), to be seen on a black page. The same art as
/// `website/logo.svg`, painted from its shapes so it's sharp at any size and
/// needs no image to load.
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
    'M82.9 630L162.5 170L386.3 170Q431.4 170 459.8 198.6Q488.2 227.1 488.2 273.6Q488.2 287.9 485.8 300Q480 334.3 466.2 358.6Q452.4 382.9 433.7 397.1Q449.5 407.1 458.9 421.8Q468.3 436.4 468.3 461.4Q468.3 467.9 467.4 475.4Q466.5 482.9 465.3 490.7Q454.2 555.7 416.4 592.9Q378.6 630 309 630ZM265 346.4L317.7 346.4Q345.9 346.4 351.1 315.7Q351.7 312.9 351.7 308.6Q351.7 287.1 328.3 287.1L275.6 287.1ZM235.7 512.9L288.5 512.9Q316.6 512.9 321.8 482.1Q322.4 480 322.4 477.9Q322.4 475.7 322.4 474.3Q322.4 453.6 299 453.6L246.3 453.6Z',
  );

  static final Path _p1 = _svgPath(
    'M459.5 630L539.1 170L751.2 170Q790.4 170 816.8 182.4Q843.1 194.8 857.5 216.3Q872 237.8 873.9 265.1Q874.5 272.6 874.2 280.5Q873.8 288.4 872.1 296.9Q865.8 332.4 845.9 360.9Q826 389.5 791.2 406.1Q756.3 422.9 704.8 422.9L636.8 422.9L601.2 630ZM653.5 327.3L688 327.3Q705 327.3 715.3 319.2Q725.5 311.1 728 296.9Q729.3 290.9 729 286.3Q727.6 265.6 701.2 265.6L664.3 265.6Z',
  );

  static final Path _p2 = _svgPath(
    'M75.5 626.8Q106.9 602 146.9 602L853.1 602Q893.1 602 924.5 626.8L935.1 635.2Q977.1 668.5 948.8 721.4L944.1 730.3Q911.1 792 841.1 792L162.9 792Q92.9 792 58.4 731.1L52.5 720.7Q22.9 668.5 64.9 635.2Z',
  );

  static final Path _p3 = _svgPath('M90 -20L220 -20');

  static final Path _p4 = _svgPath(
    'M75.5 626.8L83.5 621L91.8 616L94 614.9M108.6 608.4L109.1 608.2L118.1 605.5L127.4 603.6L129.9 603.3M145.9 602L146.9 602L167.9 602M183.9 602L205.9 602M221.9 602L243.9 602M259.9 602L281.9 602M297.9 602L319.9 602M335.9 602L357.9 602M373.9 602L395.9 602M411.9 602L433.9 602M449.9 602L471.9 602M487.9 602L509.9 602M525.9 602L547.9 602M563.9 602L585.9 602M601.9 602L623.9 602M639.9 602L661.9 602M677.9 602L699.9 602M715.9 602L737.9 602M753.9 602L775.9 602M791.9 602L813.9 602M829.9 602L851.9 602M867.8 603L872.6 603.6L881.9 605.5L889.3 607.7M904 613.8L908.2 616L916.5 621L922.6 625.5M935.2 635.4L944.5 643.9L950.3 651.3M957.4 665.5L959.5 673.4L960.1 684.5L959.8 687.2M956.5 702.8L954.8 708.5L948.8 721.4L948 723M940 736.9L935.3 744.7L927.3 754.8M916 766.1L914.1 767.9L901.8 776.6L897.9 778.5M883.4 785L873.8 788.1L862.1 790.3M846.1 791.7L841.1 792L824.1 792M808.1 792L786.1 792M770.1 792L748.1 792M732.1 792L710.1 792M694.1 792L672.1 792M656.1 792L634.1 792M618.1 792L596.1 792M580.1 792L558.1 792M542.1 792L520.1 792M504.1 792L482.1 792M466.1 792L444.1 792M428.1 792L406.1 792M390.1 792L368.1 792M352.1 792L330.1 792M314.1 792L292.1 792M276.1 792L254.1 792M238.1 792L216.1 792M200.1 792L178.1 792M162.1 792L146 791L140.3 790M124.7 786.4L115.4 783.4L104.4 778.1M91 769.4L89.3 768.2L77.9 757.7L75 754.4M65.2 741.7L58.4 731.1L53.8 723M46.6 708.7L46.2 707.9L42.2 695.8L40.9 687.5M41.2 671.6L43.5 662.9L48.4 653.1L49.6 651.5M60.2 639.6L64.9 635.2L75.5 626.8',
  );

  static final Path _p5 = _svgPath(
    'M142.9 625L142.9 773M68.9 699L216.9 699M94.1 639.8Q128.1 699 94.1 758.2M191.7 639.8Q157.7 699 191.7 758.2',
  );

  static final Path _p6 = _svgPath(
    'M381 671.6L407 690.5L397.1 721.2L364.9 721.2L355 690.5ZM381 644.2L403.3 637.8L415.7 613.2L346.3 613.2L358.7 637.8ZM433.1 682.1L446.1 701.3L473.3 705.5L451.9 639.5L432.3 658.9ZM413.2 743.3L398.9 761.6L403.4 788.8L459.4 748L435 735.4ZM348.8 743.3L327 735.4L302.6 748L358.6 788.8L363.1 761.6ZM328.9 682.1L329.7 658.9L310.1 639.5L288.7 705.5L315.9 701.3Z',
  );

  static final Path _p7 = _svgPath(
    'M381 671.6L381 644.2M403.3 637.8L432.3 658.9M407 690.5L433.1 682.1M446.1 701.3L435 735.4M397.1 721.2L413.2 743.3M398.9 761.6L363.1 761.6M364.9 721.2L348.8 743.3M327 735.4L315.9 701.3M355 690.5L328.9 682.1M329.7 658.9L358.7 637.8',
  );

  static final Path _p8 = _svgPath(
    'M619 699Q654.6 731.6 694.2 719.8M633.8 742.9Q666.6 748.7 671.3 764.6M619 699Q573 713.5 563.4 753.8M573.6 689.8Q552.1 715.4 536.1 711.5M619 699Q629.4 651.9 599.4 623.5M649.7 664.2Q638.3 632.9 649.6 620.9',
  );

  static final Path _p9 = _svgPath(
    'M915.4 744.6L913.3 742.9L911.3 741.2L909.4 739.4L907.6 737.5L905.9 735.5L904.2 733.4L902.7 731.3L901.2 729.1L899.9 726.8L898.6 724.5L897.5 722.1L896.5 719.6L895.6 717.2L894.8 714.6L894.1 712.1L893.6 709.5L893.2 706.9L892.9 704.3L892.7 701.6L892.6 699L892.7 696.4L892.9 693.7L893.2 691.1L893.6 688.5L894.1 685.9L894.8 683.4L895.6 680.8L896.5 678.4L897.5 675.9L898.6 673.5L899.9 671.2L901.2 668.9L902.7 666.7L904.2 664.6L905.9 662.5L907.6 660.5L909.4 658.6L911.3 656.8L913.3 655.1L915.4 653.4M798.8 744.6L800.9 742.9L802.9 741.2L804.8 739.4L806.6 737.5L808.3 735.5L810 733.4L811.5 731.3L813 729.1L814.3 726.8L815.6 724.5L816.7 722.1L817.7 719.6L818.6 717.2L819.4 714.6L820.1 712.1L820.6 709.5L821 706.9L821.3 704.3L821.5 701.6L821.6 699L821.5 696.4L821.3 693.7L821 691.1L820.6 688.5L820.1 685.9L819.4 683.4L818.6 680.8L817.7 678.4L816.7 675.9L815.6 673.5L814.3 671.2L813 668.9L811.5 666.7L810 664.6L808.3 662.5L806.6 660.5L804.8 658.6L802.9 656.8L800.9 655.1L798.8 653.4',
  );

  static final Path _p10 = _svgPath(
    'M906.7 739.8L904.9 752.2M909.9 736.7L922.4 735.5M897.8 727.7L892.9 739.3M901.7 725.6L914.2 727.5M892.3 713.8L884.6 723.8M896.6 712.7L908.1 717.7M890.4 699L880.5 706.7M894.8 699L904.8 706.7M892.3 684.2L880.8 689.2M896.6 685.3L904.2 695.3M897.8 670.3L885.4 672.2M901.7 672.4L906.6 684M906.7 658.2L894.2 657M909.9 661.3L911.8 673.7M807.5 739.8L809.3 752.2M804.3 736.7L791.8 735.5M816.4 727.7L821.3 739.3M812.5 725.6L800 727.5M821.9 713.8L829.6 723.8M817.6 712.7L806.1 717.7M823.8 699L833.7 706.7M819.4 699L809.4 706.7M821.9 684.2L833.4 689.2M817.6 685.3L810 695.3M816.4 670.3L828.8 672.2M812.5 672.4L807.6 684M807.5 658.2L820 657M804.3 661.3L802.4 673.7',
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _tile, size.height / _tile)
      ..save()
      ..translate(-4.5, -2.5)
      ..scaleAbout(1.1719, 516.5, 514.5)
      ..save()
      ..translate(-57, 67.2)
      ..scaleAbout(0.7725, 569, 444.8)
      ..save()
      ..translate(22, 26)
      ..drawPath(_p0, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p0, _stroke(const Color(0xFF0B0B0A), 52))
      ..drawPath(_p1, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p1, _stroke(const Color(0xFF0B0B0A), 52))
      ..drawPath(_p2, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p2, _stroke(const Color(0xFF0B0B0A), 52))
      ..save()
      ..translate(787.1, 266)
      ..rotateAbout(-28, 0, 0)
      ..drawRRect(_rrect(0, -34, 260, 68, 8), _fill(const Color(0xFF0B0B0A)))
      ..drawRRect(
        _rrect(0, -34, 260, 68, 8),
        _stroke(const Color(0xFF0B0B0A), 52),
      )
      ..drawRRect(_rrect(236, -50, 84, 100, 16), _fill(const Color(0xFF0B0B0A)))
      ..drawRRect(
        _rrect(236, -50, 84, 100, 16),
        _stroke(const Color(0xFF0B0B0A), 52),
      )
      ..restore()
      ..restore()
      ..save()
      ..translate(787.1, 266)
      ..rotateAbout(-28, 0, 0)
      ..drawRRect(_rrect(0, -34, 260, 68, 8), _fill(const Color(0xFF0B0B0A)))
      ..drawRRect(
        _rrect(0, -34, 260, 68, 8),
        _stroke(const Color(0xFF0B0B0A), 52),
      )
      ..drawRRect(
        _rrect(0, -34, 260, 68, 8),
        _blend(
          const Offset(0, -34),
          const Offset(0, 34),
          const Color(0xFFFF9480),
          const Color(0xFFE9573F),
        ),
      )
      ..drawPath(_p3, _stroke(const Color(0x80FFFFFF), 9))
      ..drawRRect(_rrect(236, -50, 84, 100, 16), _fill(const Color(0xFF0B0B0A)))
      ..drawRRect(
        _rrect(236, -50, 84, 100, 16),
        _stroke(const Color(0xFF0B0B0A), 52),
      )
      ..drawRRect(_rrect(236, -50, 84, 100, 16), _fill(const Color(0xFFF2644C)))
      ..restore()
      ..drawPath(_p0, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p0, _stroke(const Color(0xFF0B0B0A), 52))
      ..drawPath(
        _p0,
        _blend(
          const Offset(0, 170),
          const Offset(0, 630),
          const Color(0xFFFF9480),
          const Color(0xFFF2644C),
        ),
      )
      ..drawPath(_p1, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p1, _stroke(const Color(0xFF0B0B0A), 52))
      ..drawPath(
        _p1,
        _blend(
          const Offset(0, 170),
          const Offset(0, 630),
          const Color(0xFFFF9480),
          const Color(0xFFF2644C),
        ),
      )
      ..drawPath(_p2, _fill(const Color(0xFF0B0B0A)))
      ..drawPath(_p2, _stroke(const Color(0xFF0B0B0A), 52))
      ..drawPath(_p2, _fill(const Color(0xFF4A5327)))
      ..save()
      ..clipPath(_p2)
      ..drawPath(_p4, _stroke(const Color(0xFF2F3619), 34))
      ..restore()
      ..drawCircle(const Offset(142.9, 699), 74, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(142.9, 699),
        74,
        _stroke(const Color(0xFF0B0B0A), 12),
      )
      ..save()
      ..clipRRect(_rrect(68.9, 625, 148, 148, 74))
      ..drawCircle(const Offset(142.9, 699), 74, _fill(const Color(0xFFD9661A)))
      ..drawCircle(
        const Offset(136.2, 691.6),
        74,
        _fill(const Color(0xFFFF9A3C)),
      )
      ..save()
      ..rotateAbout(-24, 142.9, 699)
      ..drawPath(_p5, _stroke(const Color(0xFF2A1606), 7))
      ..restore()
      ..restore()
      ..drawCircle(const Offset(381, 699), 74, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(381, 699),
        74,
        _stroke(const Color(0xFF0B0B0A), 12),
      )
      ..save()
      ..clipRRect(_rrect(307, 625, 148, 148, 74))
      ..drawCircle(const Offset(381, 699), 74, _fill(const Color(0xFFD9DCE0)))
      ..drawCircle(
        const Offset(374.3, 691.6),
        74,
        _fill(const Color(0xFFFFFFFF)),
      )
      ..save()
      ..rotateAbout(14, 381, 699)
      ..drawPath(_p6, _fill(const Color(0xFF17181B)))
      ..drawPath(_p7, _stroke(const Color(0xFF17181B), 6))
      ..restore()
      ..restore()
      ..drawCircle(const Offset(619, 699), 74, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(619, 699),
        74,
        _stroke(const Color(0xFF0B0B0A), 12),
      )
      ..save()
      ..clipRRect(_rrect(545, 625, 148, 148, 74))
      ..drawCircle(const Offset(619, 699), 74, _fill(const Color(0xFFD6DCEA)))
      ..drawCircle(
        const Offset(612.3, 691.6),
        74,
        _fill(const Color(0xFFFFFFFF)),
      )
      ..save()
      ..rotateAbout(10, 619, 699)
      ..drawPath(_p8, _stroke(const Color(0xFF1748D4), 8))
      ..restore()
      ..restore()
      ..drawCircle(const Offset(857.1, 699), 74, _fill(const Color(0xFF0B0B0A)))
      ..drawCircle(
        const Offset(857.1, 699),
        74,
        _stroke(const Color(0xFF0B0B0A), 12),
      )
      ..save()
      ..clipRRect(_rrect(783.1, 625, 148, 148, 74))
      ..drawCircle(const Offset(857.1, 699), 74, _fill(const Color(0xFFE6DAC0)))
      ..drawCircle(
        const Offset(850.4, 691.6),
        74,
        _fill(const Color(0xFFFFF8EA)),
      )
      ..save()
      ..rotateAbout(64, 857.1, 699)
      ..drawPath(_p9, _stroke(const Color(0xFFD92B2B), 7))
      ..drawPath(_p10, _stroke(const Color(0xFFD92B2B), 9))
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
/// SVGs' linear gradients do: the B from its top to its foot, the barrel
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
