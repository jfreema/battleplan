import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/camp_palette.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/widgets/sweater_knit.dart';
import 'package:battleplan/features/plays/domain/board_layout.dart';
import 'package:battleplan/features/plays/domain/board_view.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:material_ui/material_ui.dart';

/// The colors of a board that follow the team's color scheme (#209, the
/// owner of the mockup's court in Navy Steel, 2026-12-21: "basketball plays
/// area looks cool like this"): what a gym paints in its team's colors.
/// Grass, dirt and wood are the same in every scheme.
@immutable
class BoardColors {
  const new({
    this.paint = const Color(0xFF1C1C20),
    this.gym = const Color(0xFFC08C52),
    this.court = const Color(0xFFDDB07A),
    this.front = const Color(0xFFD6A66C),
    this.net = const Color(0xFF111111),
    this.sweater,
  });

  /// [c]'s: the lane and the end zone in the panels' color, or, where the
  /// panels are too light for the white lines, the outlines'. Sugar Rush's
  /// volleyball court is pink on light blue, as the owner's picture has it
  /// ("make sure volleyball is full screen like this"); the others' is wood.
  factory of(GumdropColors c) {
    final solid = c.roles.solidPalette;
    final paint = [solid.panel, solid.ink].firstWhere(
      (color) => ColorMath.contrast(color, Colors.white) >= 4.5,
      orElse: () => const Color(0xFF1C1C20),
    );
    if (solid.touches.sweater) return BoardColors(paint: paint, sweater: solid);
    if (c.scheme != TeamScheme.sugarrush) return BoardColors(paint: paint);
    return BoardColors(
      paint: paint,
      gym: const Color(0xFFBFE4FF),
      court: const Color(0xFFFFB3C6),
      front: const Color(0xFFFF9DB7),
      net: const Color(0xFF2B1A4A),
    );
  }

  /// Basketball's lane, and football's end zone.
  final Color paint;

  /// Volleyball's floor around the court, the court, the front zones either
  /// side of the net, and the net's posts and mesh.
  final Color gym;
  final Color court;
  final Color front;
  final Color net;

  /// The scheme, where it's an ugly Christmas sweater (#200; the owner,
  /// 2026-12-22: "make sure the special edition ugly sweater christmas
  /// theme is handled adn looks good as well."): on a phone's full screen,
  /// what's around the field is knitted, as the pages are.
  final CampPalette? sweater;

  @override
  bool operator ==(Object other) =>
      other is BoardColors &&
      other.paint == paint &&
      other.gym == gym &&
      other.court == court &&
      other.front == front &&
      other.net == net &&
      other.sweater == sweater;

  @override
  int get hashCode => Object.hash(paint, gym, court, front, net, sweater);
}

/// Draws a board's field (BOARD-1) as the redesign's mockups draw them
/// (#209), from the real measurements in board_layout.dart: in [view]'s
/// points, over all of [area], which is more than the view on a phone's full
/// screen, where the ground runs to every edge.
class BoardField {
  const new({
    required this.board,
    required this.variant,
    required this.view,
    required this.area,
    required this.colors,
    required this.dark,
  });

  final PlayBoard board;
  final BoardVariant variant;
  final BoardView view;
  final Rect area;
  final BoardColors colors;

  /// The blank board follows the theme.
  final bool dark;

  // The mockups' grass, dirt, wood and wall.
  static const Color _grassLight = Color(0xFF4BA052);
  static const Color _grassDark = Color(0xFF43964A);
  static const Color _dirt = Color(0xFFC49A68);
  static const Color _park = Color(0xFF2C6233);
  static const Color _wall = Color(0xFF245229);
  static const Color _wallTop = Color(0xFFFFE240);
  static const Color _wood = Color(0xFFDDA969);
  static const Color _plank = Color(0xFFD09A5C);
  static const Color _floor = Color(0xFFB87A3E);
  static const Color _rim = Color(0xFFFF7A35);

  /// The field's lines: the mockups' 3.5 on a phone's full screen, thinner
  /// where the field is a picture.
  double get _line => view.onPhone ? 3.5 : 2.4;

  Paint get _chalk => _stroke(Colors.white, _line);

  static Paint _fill(Color c) => Paint()..color = c;

  static Paint _stroke(Color c, double width) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  Offset _at(BoardPoint p) {
    final v = view.place(p);
    return Offset(v.x, v.y);
  }

  void paint(Canvas canvas) {
    switch (board) {
      case PlayBoard.baseball:
        _baseball(canvas, view as BaseballView);
      case PlayBoard.basketball:
        _basketball(canvas);
      case PlayBoard.soccer:
        _soccer(canvas);
      case PlayBoard.football:
        _football(canvas);
      case PlayBoard.volleyball:
        _volleyball(canvas);
      case PlayBoard.blank:
        _blank(canvas);
    }
  }

  /// What's around the field, over all of [area]: [color], or on a phone in
  /// a sweater scheme the page's knitting ([plain] with no pictures, where
  /// it's drawn on). True when it's knitted.
  bool _around(Canvas canvas, Color color, {bool plain = false}) {
    final sweater = colors.sweater;
    if (sweater == null || !view.onPhone) {
      canvas.drawRect(area, _fill(color));
      return false;
    }
    // From a whole repeat above the area, so a row of trees is always the
    // same way down from the field's top.
    final repeat = KnitPainter.design.repeat.height;
    final top = _knitTop + ((area.top - _knitTop) / repeat).floor() * repeat;
    canvas
      ..save()
      ..translate(area.left, top);
    KnitPainter(
      sweater,
      plain: plain,
    ).paint(canvas, Size(area.width, area.bottom - top));
    canvas.restore();
    return true;
  }

  /// Where the knitting's rows start, from the field's top: its trees and
  /// reindeer under the play's name.
  static const double _knitTop = -96;

  /// Mowed grass over [area]: bands [height] tall, one starting at [from].
  void _mow(Canvas canvas, double from, double height) {
    canvas.drawRect(area, _fill(_grassDark));
    for (
      var i = ((area.top - from) / height).floor();
      from + i * height < area.bottom;
      i++
    ) {
      if (i.isOdd) continue;
      canvas.drawRect(
        Rect.fromLTWH(area.left, from + i * height, area.width, height),
        _fill(_grassLight),
      );
    }
  }

  // ---- Baseball --------------------------------------------------------------------

  void _baseball(Canvas canvas, BaseballView v) {
    // Points on the field, in feet across and up from home.
    Offset ft(double across, double up) => _at((
      x: BaseballField.home.x + across / BaseballField.widthFeet,
      y: BaseballField.home.y - up / BaseballField.widthFeet,
    ));
    // A shape on the field, its sides cut fine enough to bend with the view.
    Path shape(List<(double, double)> corners) => Path()
      ..addPolygon([
        for (final (i, (x0, y0)) in corners.indexed)
          if (corners[(i + 1) % corners.length] case (final x1, final y1))
            for (var t = 0; t < 12; t++)
              ft(x0 + (x1 - x0) * t / 12, y0 + (y1 - y0) * t / 12),
      ], true);
    Path circle(double up, double radius) => Path()
      ..addPolygon([
        for (var i = 0; i < 72; i++)
          ft(
            radius * math.cos(i * math.pi / 36),
            up + radius * math.sin(i * math.pi / 36),
          ),
      ], true);

    // The wall stands along the fence from pole to pole, and in foul ground
    // turns away past the board's sides, so grass runs on to every edge
    // below. It's drawn up the board from its foot, and its yellow top runs
    // from one foul pole to the other and no further (#210, the owner,
    // 2026-12-22: "the yellow to just be from foul pole to foul pole").
    // The warning track is inside it, the park past it.
    final wall = v.wall;
    final fence = [for (final p in v.fence) Offset(p.x, p.y)];
    final right = fence.last;
    final bend = right + const Offset(0.4, 1.6) * wall;
    final edge = Offset(
      BoardView.width + 60,
      bend.dy + (BoardView.width + 60 - right.dx) * 0.9,
    );
    // Well past the ground's own edges.
    final past = area.width + BoardView.width;
    final foul = [
      for (var i = 1; i <= 12; i++)
        if (i / 12 case final t)
          Offset.lerp(
            Offset.lerp(right, bend, t),
            Offset.lerp(bend, edge, t),
            t,
          )!,
      edge + Offset(past, past * 0.9),
    ];
    // The left side is the right one's, over the middle.
    Offset across(Offset p) => Offset(BoardView.width - p.dx, p.dy);
    final foot = [for (final p in foul.reversed) across(p), ...fence, ...foul];
    final top = Offset(0, -wall);
    final inside = Path()
      ..addPolygon([
        ...foot,
        Offset(foot.last.dx, area.bottom + past),
        Offset(foot.first.dx, area.bottom + past),
      ], true);
    _around(canvas, _park);
    canvas
      ..drawPath(
        Path()
          ..addPolygon([...foot, for (final p in foot.reversed) p + top], true),
        _fill(_wall),
      )
      ..drawPath(
        Path()..addPolygon([for (final p in fence) p + top], false),
        _stroke(_wallTop, wall * 0.21)..strokeJoin = StrokeJoin.round,
      )
      ..save()
      ..clipPath(inside);
    _mow(canvas, v.homeY - 4 * 52, 52);
    canvas
      ..drawPath(
        Path()..addPolygon(foot, false),
        // Its inner half: the outer is past the fence.
        _stroke(_dirt, wall * 1.7)..strokeJoin = StrokeJoin.round,
      )
      // The infield's dirt: an arc 95 feet from the rubber, to a stride
      // past the foul lines.
      ..save()
      ..clipPath(shape(const [(0, -6), (240, 234), (0, 474), (-240, 234)]))
      ..drawPath(
        circle(BaseballField.moundFeet, BaseballField.infieldArcFeet),
        _fill(_dirt),
      )
      ..restore();
    // The infield's grass: the diamond, a little inside the base paths.
    const base = BaseballField.baseFeet * math.sqrt1_2;
    canvas
      ..drawPath(
        shape([(0, 8), (base - 8, base), (0, 2 * base - 8), (8 - base, base)]),
        _fill(_grassLight),
      )
      ..drawPath(circle(0, 15), _fill(_dirt))
      ..drawPath(circle(BaseballField.moundFeet, 9), _fill(_dirt));
    // The rubber, the foul lines to the poles, the bases, and home.
    final scale = v.feet / 1.2;
    final home = ft(0, 0);
    final mound = ft(0, BaseballField.moundFeet);
    canvas
      ..drawRect(
        Rect.fromCenter(center: mound, width: 9 * scale, height: 3 * scale),
        _fill(Colors.white),
      )
      ..drawLine(home, fence.first, _chalk)
      ..drawLine(home, fence.last, _chalk);
    for (final (x, y) in [(base, base), (0.0, 2 * base), (-base, base)]) {
      final at = ft(x, y);
      final half = 7 * scale;
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(math.pi / 4)
        ..drawRect(Rect.fromLTRB(-half, -half, half, half), _fill(Colors.white))
        ..restore();
    }
    canvas
      ..drawPath(
        Path()..addPolygon([
          for (final (x, y) in const [
            (-7.0, -9.0), (7.0, -9.0), (7.0, -1.0), (0.0, 6.0), (-7.0, -1.0), //
          ])
            home + Offset(x, y) * scale,
        ], true),
        _fill(Colors.white),
      )
      ..restore();
    // The foul poles stand where the lines meet the fence.
    for (final pole in [fence.first, right]) {
      canvas.drawLine(
        pole,
        pole + top * 1.9,
        _stroke(_wallTop, wall * 0.21)..strokeCap = StrokeCap.round,
      );
    }
  }

  // ---- Basketball ------------------------------------------------------------------

  void _basketball(Canvas canvas) {
    const feetWide = BasketballCourt.widthFeet;
    const whole = 2 * BasketballCourt.halfFeet;
    final feetShown = variant == BoardVariant.half
        ? BasketballCourt.halfFeet
        : whole;
    final corner = _at((x: 0, y: 0));
    final far = _at((x: 1, y: 1));
    final ux = (far.dx - corner.dx) / feetWide;
    final uy = (far.dy - corner.dy) / feetShown;
    // The whole court, the half that's out of play too: it runs on below.
    final court = Rect.fromLTWH(
      corner.dx,
      corner.dy,
      far.dx - corner.dx,
      whole * uy,
    );
    if (_around(canvas, _floor)) {
      canvas.drawRect(court.inflate(7), _fill(_floor));
    }
    canvas.drawRect(court, _fill(_wood));
    // Fifteen boards up the court, some wider, some darker.
    final board = court.width / 15;
    for (var i = 0; i < 15; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          court.left + i * board,
          court.top,
          i % 3 == 0 ? board : board / 2,
          court.height,
        ),
        _fill(_plank.withValues(alpha: 0.35 + (i % 4) * 0.16)),
      );
    }
    final chalk = _chalk;
    for (final flip in [false, true]) {
      double y(double feet) => court.top + (flip ? whole - feet : feet) * uy;
      double x(double feet) => court.left + feet * ux;
      final sign = flip ? -1.0 : 1.0;
      Rect around(double cx, double cy, double feet) => Rect.fromCenter(
        center: Offset(x(cx), y(cy)),
        width: 2 * feet * ux,
        height: 2 * feet * uy,
      );
      const middle = feetWide / 2;
      const side = BasketballCourt.laneWidthFeet / 2;
      final lane = Rect.fromPoints(
        Offset(x(middle - side), y(0)),
        Offset(x(middle + side), y(BasketballCourt.laneLengthFeet)),
      );
      // The three-point line: straight in the corners, then the arc.
      const reach = middle - BasketballCourt.threeCornerFeet;
      final down = math.sqrt(
        BasketballCourt.threeRadiusFeet * BasketballCourt.threeRadiusFeet -
            reach * reach,
      );
      final start = math.atan2(down, reach);
      final bend = BasketballCourt.hoopFeet + down;
      canvas
        ..drawRect(lane, _fill(colors.paint))
        ..drawRect(lane, chalk)
        ..drawOval(
          around(
            middle,
            BasketballCourt.laneLengthFeet,
            BasketballCourt.freeThrowRadiusFeet,
          ),
          chalk,
        )
        ..drawPath(
          Path()
            ..moveTo(x(middle + reach), y(0))
            ..lineTo(x(middle + reach), y(bend))
            ..arcTo(
              around(
                middle,
                BasketballCourt.hoopFeet,
                BasketballCourt.threeRadiusFeet,
              ),
              sign * start,
              sign * (math.pi - 2 * start),
              false,
            )
            ..lineTo(x(middle - reach), y(0)),
          chalk,
        )
        // The backboard, and the rim.
        ..drawLine(
          Offset(x(22), y(4)),
          Offset(x(28), y(4)),
          _stroke(Colors.white, _line * 1.5),
        )
        ..drawCircle(
          Offset(x(middle), y(BasketballCourt.hoopFeet)),
          0.95 * ux,
          _stroke(_rim, _line * 1.15),
        );
    }
    canvas
      ..drawRect(court, chalk)
      ..drawLine(
        Offset(court.left, court.center.dy),
        Offset(court.right, court.center.dy),
        chalk,
      )
      ..drawOval(
        Rect.fromCenter(
          center: court.center,
          width: 2 * BasketballCourt.centerRadiusFeet * ux,
          height: 2 * BasketballCourt.centerRadiusFeet * uy,
        ),
        chalk,
      );
  }

  // ---- Soccer ----------------------------------------------------------------------

  void _soccer(Canvas canvas) {
    const wide = SoccerPitch.widthMeters;
    const long = SoccerPitch.lengthMeters;
    final corner = _at((x: 0, y: 0));
    final far = _at((x: 1, y: 1));
    final ux = (far.dx - corner.dx) / wide;
    final uy =
        (far.dy - corner.dy) / (variant == BoardVariant.half ? long / 2 : long);
    // The whole pitch: a half one's other half runs on below it.
    final pitch = Rect.fromLTWH(
      corner.dx,
      corner.dy,
      far.dx - corner.dx,
      long * uy,
    );
    if (_around(canvas, _grassDark)) {
      canvas
        ..save()
        ..clipRect(pitch.inflate(9));
      _mow(canvas, pitch.top, pitch.height / 12);
      canvas.restore();
    } else {
      _mow(canvas, pitch.top, pitch.height / 12);
    }
    final chalk = _chalk;
    canvas.drawRect(pitch, chalk);
    for (final flip in [false, true]) {
      final sign = flip ? -1.0 : 1.0;
      double y(double meters) =>
          flip ? pitch.bottom - meters * uy : pitch.top + meters * uy;
      final middle = pitch.center.dx;
      Rect box(double width, double from, double to) => Rect.fromPoints(
        Offset(middle - width / 2 * ux, y(from)),
        Offset(middle + width / 2 * ux, y(to)),
      );
      // The penalty arc, outside the box.
      const past = SoccerPitch.penaltyDepth - SoccerPitch.penaltySpot;
      final a = math.asin(past / SoccerPitch.circleRadius);
      canvas
        ..drawRect(
          box(SoccerPitch.penaltyWidth, 0, SoccerPitch.penaltyDepth),
          chalk,
        )
        ..drawRect(
          box(SoccerPitch.goalAreaWidth, 0, SoccerPitch.goalAreaDepth),
          chalk,
        )
        ..drawArc(
          Rect.fromCenter(
            center: Offset(middle, y(SoccerPitch.penaltySpot)),
            width: 2 * SoccerPitch.circleRadius * ux,
            height: 2 * SoccerPitch.circleRadius * uy,
          ),
          sign * a,
          sign * (math.pi - 2 * a),
          false,
          chalk,
        )
        ..drawCircle(
          Offset(middle, y(SoccerPitch.penaltySpot)),
          _line * 1.15,
          _fill(Colors.white),
        )
        // The goal, behind its line.
        ..drawRect(
          Rect.fromPoints(
            Offset(middle - SoccerPitch.goalWidth / 2 * ux, y(0)),
            Offset(
              middle + SoccerPitch.goalWidth / 2 * ux,
              y(0) - sign * (view.onPhone ? 11 : 9),
            ),
          ),
          _stroke(Colors.white, _line * 1.3),
        );
      // Corner arcs, inside the corners.
      for (final (x, from) in [
        (pitch.left, flip ? -math.pi / 2 : 0.0),
        (pitch.right, flip ? math.pi : math.pi / 2),
      ]) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset(x, y(0)), radius: 2.6 * ux),
          from,
          math.pi / 2,
          false,
          chalk,
        );
      }
    }
    // The halfway line, the center circle, and its spot.
    canvas
      ..drawLine(
        Offset(pitch.left, pitch.center.dy),
        Offset(pitch.right, pitch.center.dy),
        chalk,
      )
      ..drawOval(
        Rect.fromCenter(
          center: pitch.center,
          width: 2 * SoccerPitch.circleRadius * ux,
          height: 2 * SoccerPitch.circleRadius * uy,
        ),
        chalk,
      )
      ..drawCircle(pitch.center, _line * 1.15, _fill(Colors.white));
  }

  // ---- Football --------------------------------------------------------------------

  void _football(Canvas canvas) {
    double y(double yards) =>
        _at((x: 0, y: yards / FootballField.windowYards)).dy;
    double x(double yards) =>
        _at((x: yards / FootballField.widthYards, y: 0)).dx;
    final yard = y(1) - y(0);
    _mow(canvas, y(0), 10 * yard);
    // The forty yards run from the ten past midfield; the end zone is ten
    // more, above them.
    final goal = y(-10);
    if (goal > area.top) {
      canvas
        ..drawRect(
          Rect.fromLTRB(area.left, area.top, area.right, goal),
          _fill(colors.paint),
        )
        ..drawLine(
          Offset(area.left, goal),
          Offset(area.right, goal),
          _stroke(Colors.white, _line * 1.7),
        );
    }
    final first = math.max(-9, ((area.top - y(0)) / yard).floor());
    final last = ((area.bottom - y(0)) / yard).ceil();
    final five = _stroke(Colors.white.withValues(alpha: 0.6), _line * 0.55);
    final ten = _stroke(Colors.white.withValues(alpha: 0.95), _line * 0.85);
    final tick = view.onPhone ? 9.0 : 5.0;
    for (var i = first; i <= last; i++) {
      final at = y(i.toDouble());
      if (i % 5 == 0) {
        canvas.drawLine(
          Offset(area.left, at),
          Offset(area.right, at),
          i % 10 == 0 ? ten : five,
        );
        continue;
      }
      // Hash marks, and the ticks along each sideline.
      for (final from in [
        x(FootballField.leftHash) - tick / 2,
        x(FootballField.rightHash) - tick / 2,
        0.0,
        BoardView.width - tick,
      ]) {
        canvas.drawLine(Offset(from, at), Offset(from + tick, at), five);
      }
    }
    // The yard numbers, up both sides, facing out: only whole ones, not
    // the halves a picture's top and foot would cut.
    final size = view.onPhone ? 27.0 : 19.0;
    for (var i = (first / 10).ceil() * 10; i <= last; i += 10) {
      final from = 10 + i;
      final number = from > 50 ? 100 - from : from;
      if (number <= 0) continue;
      final text = TextPainter(
        text: TextSpan(
          text: '$number',
          style: TextStyle(
            fontFamily: AppFonts.bubbly,
            fontWeight: AppFonts.displayWeight,
            fontSize: size,
            letterSpacing: size * 0.18,
            height: 1,
            color: Colors.white.withValues(alpha: 0.55),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = y(i.toDouble());
      if (at - text.width / 2 < area.top || at + text.width / 2 > area.bottom) {
        text.dispose();
        continue;
      }
      for (final (across, turn) in [
        (size * 1.05, math.pi / 2),
        (BoardView.width - size * 1.05, -math.pi / 2),
      ]) {
        canvas
          ..save()
          ..translate(across, at)
          ..rotate(turn);
        text.paint(
          canvas,
          Offset(-text.width / 2 + size * 0.09, -text.height / 2),
        );
        canvas.restore();
      }
      text.dispose();
    }
    // The line of scrimmage, and the line to gain.
    for (final (yards, color) in const [
      (FootballField.scrimmageYards, Color(0xFF3B82F6)),
      (FootballField.scrimmageYards - 10, Color(0xFFFACC15)),
    ]) {
      canvas.drawLine(
        Offset(area.left, y(yards)),
        Offset(area.right, y(yards)),
        _stroke(color, _line * 1.15),
      );
    }
  }

  // ---- Volleyball ------------------------------------------------------------------

  void _volleyball(Canvas canvas) {
    const net = VolleyballCourt.netMeters;
    const left = VolleyballCourt.sideZone;
    const right = left + VolleyballCourt.courtWidth;
    Offset m(double x, double y) => _at(VolleyballCourt.at(x, y, variant));
    // A half court's far end runs on above it.
    final court = Rect.fromPoints(
      m(left, net - VolleyballCourt.courtLength / 2),
      m(right, net + VolleyballCourt.courtLength / 2),
    );
    final front = Rect.fromPoints(
      m(left, net - VolleyballCourt.attackMeters),
      m(right, net + VolleyballCourt.attackMeters),
    );
    final phone = view.onPhone;
    final chalk = _stroke(Colors.white, phone ? 5 : 3.4);
    // The net, a meter past each sideline to its posts: white, with its
    // mesh, over its own shadow.
    final a = m(left - 1, net);
    final b = m(right + 1, net);
    final band = phone ? 9.0 : 6.0;
    final post = phone ? 9.0 : 6.0;
    if (_around(canvas, colors.gym)) {
      canvas.drawRect(court.inflate(12), _fill(colors.gym));
    }
    canvas
      ..drawRect(court, _fill(colors.court))
      ..drawRect(front, _fill(colors.front))
      ..drawRect(court, chalk)
      ..drawLine(front.topLeft, front.topRight, chalk)
      ..drawLine(front.bottomLeft, front.bottomRight, chalk)
      ..drawLine(
        a + Offset(0, band * 0.85),
        b + Offset(0, band * 0.85),
        _stroke(colors.net.withValues(alpha: 0.16), band * 0.8),
      )
      ..drawLine(a, b, _stroke(Colors.white, band));
    for (var x = a.dx; x < b.dx; x += band) {
      canvas.drawRect(
        Rect.fromLTWH(x, a.dy - band / 2, band * 0.22, band),
        _fill(colors.net),
      );
    }
    canvas
      ..drawCircle(a, post, _fill(colors.net))
      ..drawCircle(b, post, _fill(colors.net));
  }

  // ---- Blank -----------------------------------------------------------------------

  void _blank(Canvas canvas) {
    _around(
      canvas,
      dark ? const Color(0xFF1F2933) : const Color(0xFFF8F6F0),
      plain: true,
    );
    final grid = _stroke(
      dark ? const Color(0x1AFFFFFF) : const Color(0x14000000),
      1,
    );
    const step = BoardView.width / 16;
    for (var i = (area.left / step).ceil(); i * step < area.right; i++) {
      canvas.drawLine(
        Offset(i * step, area.top),
        Offset(i * step, area.bottom),
        grid,
      );
    }
    for (var i = (area.top / step).ceil(); i * step < area.bottom; i++) {
      canvas.drawLine(
        Offset(area.left, i * step),
        Offset(area.right, i * step),
        grid,
      );
    }
  }
}
