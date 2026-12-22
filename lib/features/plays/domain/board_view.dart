import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/features/plays/domain/board_layout.dart';
import 'package:battleplan/features/plays/domain/play.dart';

/// How a board is shown (BOARD-1, BOARD-2): where each point of its field is
/// drawn, and which point of the field a touch is on.
///
/// A play is saved in its field's own points (board_layout.dart), whatever
/// screen it was drawn on. A list, a picture, a GIF and a tablet show the
/// field [BoardView.flat], in its real proportions. A phone's full screen
/// ([BoardView.phone], #209) is much taller than a ball field or a football
/// field, so there the field is drawn to fill it, as a coach would sketch it
/// on a tall sheet: a bigger infield under a deep outfield, a court's side
/// zones drawn in. Everyone still stands where the play has them (the
/// shortstop on the dirt, the receiver on the hash mark), since the pieces
/// and the field go through the same view.
///
/// Views are measured in points on a phone 390 wide, as the mockups are:
/// the painters draw in them and scale the whole to the screen.
sealed class BoardView {
  const new({required this.height, required this.onPhone, double? pieces})
    : pieces = pieces ?? (onPhone ? 16 / 13 : 1);

  /// [board]'s whole field in its real proportions.
  factory flat(PlayBoard board, BoardVariant variant) => switch (board) {
    PlayBoard.baseball => BaseballView.flat(),
    PlayBoard.basketball => _flatField(
      BasketballCourt.aspectOf(variant),
      margin: 14,
    ),
    PlayBoard.soccer => _flatField(SoccerPitch.aspectOf(variant), margin: 14),
    PlayBoard.football ||
    PlayBoard.volleyball ||
    PlayBoard.blank => _flatField(fieldAspect(board, variant), margin: 0),
  };

  /// [board] filling a phone's room for it, [width] by [height] on screen.
  factory phone(
    PlayBoard board,
    BoardVariant variant, {
    required double width,
    required double height,
  }) {
    final tall = BoardView.width * height / math.max(1, width);
    return switch (board) {
      PlayBoard.baseball => BaseballView.filling(tall),
      PlayBoard.basketball => _phoneBasketball(variant, tall),
      PlayBoard.soccer => _phoneSoccer(variant, tall),
      PlayBoard.football => _phoneFootball(tall),
      PlayBoard.volleyball => _phoneVolleyball(variant, tall),
      PlayBoard.blank => AxisView(
        xs: const [(0, 0), (1, BoardView.width)],
        ys: [(0, 0), (1, tall)],
        height: tall,
        onPhone: true,
      ),
    };
  }

  /// How wide every view is, in its points.
  static const double width = 390;

  /// How tall this one is.
  final double height;

  /// On a phone's full screen, where the pieces and the lines are bigger
  /// ([pieces]) and the field carries on past the view to every edge.
  final bool onPhone;

  /// Width over height.
  double get aspect => width / height;

  /// How much bigger the pieces are drawn on a phone's full screen than on a
  /// flat board: a disc 32 across in place of 26, to read at arm's length.
  final double pieces;

  /// Where the field's point [p] is drawn, in the view's points.
  ({double x, double y}) place(BoardPoint p);

  /// Where a piece standing on the field's point [p] is drawn: in its place,
  /// or, where that's past the screen's sides, just inside them, so it can
  /// be seen and picked up.
  ({double x, double y}) stand(BoardPoint p) => place(p);

  /// The field's point drawn at [x], [y] in the view, before it's kept on
  /// the field.
  BoardPoint _find(double x, double y);

  /// The field's point [p] as the view shows it, 0 to 1 across and down.
  BoardPoint show(BoardPoint p) {
    final at = place(p);
    return (x: at.x / width, y: at.y / height);
  }

  /// The field's point under [shown], 0 to 1 across and down the view: on
  /// the field, however far off it a touch is.
  BoardPoint fieldAt(BoardPoint shown) {
    final p = _find(shown.x * width, shown.y * height);
    return (x: p.x.clamp(0.0, 1.0), y: p.y.clamp(0.0, 1.0));
  }

  /// [e] as the view shows it: every point through [show], and a piece
  /// where it [stand]s.
  BoardElement showElement(BoardElement e) => _through(e, switch (e) {
    MarkerElement() || NoteElement() => (p) {
      final at = stand(p);
      return (x: at.x / width, y: at.y / height);
    },
    ArrowElement() || LineElement() => show,
  });

  /// [e], drawn in the view's points, in the field's.
  BoardElement fieldElement(BoardElement e) => _through(e, fieldAt);

  static BoardElement _through(
    BoardElement e,
    BoardPoint Function(BoardPoint) to,
  ) => switch (e) {
    MarkerElement() => e.copyWith(at: to(e.at)),
    NoteElement() => e.copyWith(at: to(e.at)),
    ArrowElement() => e.copyWith(points: [for (final p in e.points) to(p)]),
    LineElement() => e.copyWith(points: [for (final p in e.points) to(p)]),
  };
}

/// Width over height of [board] in [variant] as a picture, in its real
/// proportions: what a list and the chat show.
double boardAspect(PlayBoard board, BoardVariant variant) =>
    BoardView.flat(board, variant).aspect;

/// A field [aspect] wide for its height, [margin] in from the view's edges,
/// so its outer lines show whole.
AxisView _flatField(double aspect, {required double margin}) {
  final wide = BoardView.width - 2 * margin;
  final deep = wide / aspect;
  return AxisView(
    xs: [(0, margin), (1, margin + wide)],
    ys: [(0, margin), (1, margin + deep)],
    height: deep + 2 * margin,
    onPhone: false,
  );
}

/// A view that's drawn across and down on its own scales: each a line of
/// (field, view) pairs, straight between them, so one part of a field can
/// have more of the screen than another.
final class AxisView extends BoardView {
  const new({
    required this.xs,
    required this.ys,
    required super.height,
    required super.onPhone,
    super.pieces,
  });

  final List<(double, double)> xs;
  final List<(double, double)> ys;

  static double _along(List<(double, double)> line, double at) {
    var i = 1;
    while (i < line.length - 1 && at > line[i].$1) {
      i++;
    }
    final (a0, b0) = line[i - 1];
    final (a1, b1) = line[i];
    return b0 + (at - a0) / (a1 - a0) * (b1 - b0);
  }

  static List<(double, double)> _back(List<(double, double)> line) => [
    for (final (a, b) in line) (b, a),
  ];

  @override
  ({double x, double y}) place(BoardPoint p) =>
      (x: _along(xs, p.x), y: _along(ys, p.y));

  @override
  BoardPoint _find(double x, double y) =>
      (x: _along(_back(xs), x), y: _along(_back(ys), y));
}

// ---- A phone's courts, pitches and fields ----------------------------------------

/// How much a circle on a court or a pitch may widen to fill a phone before
/// it looks wrong.
const double _roundEnough = 1.12;

/// The court nearly as wide as the phone, from the top (the mockup's): a
/// half court's other half runs on below it, under the buttons. A whole one is
/// as tall as its room.
AxisView _phoneBasketball(BoardVariant variant, double height) {
  const top = 8.0;
  final feet =
      BasketballCourt.halfFeet * (variant == BoardVariant.half ? 1 : 2);
  final down = math.min(
    (BoardView.width - 30) / BasketballCourt.widthFeet,
    (height - top - 8) / feet,
  );
  final across = math.min(
    (BoardView.width - 30) / BasketballCourt.widthFeet,
    down * _roundEnough,
  );
  final half = across * BasketballCourt.widthFeet / 2;
  return AxisView(
    xs: [(0, BoardView.width / 2 - half), (1, BoardView.width / 2 + half)],
    ys: [(0, top), (1, top + down * feet)],
    height: height,
    onPhone: true,
    // A whole court on a small phone: smaller discs, so a defender leaves
    // the player they guard in sight.
    pieces: (down / 6).clamp(0.9, 16 / 13),
  );
}

/// The pitch from the top, with room for the goal behind its line. A half
/// pitch's other half runs on below it.
AxisView _phoneSoccer(BoardVariant variant, double height) {
  const top = 16.0;
  final meters =
      SoccerPitch.lengthMeters * (variant == BoardVariant.half ? 0.5 : 1);
  const wide = (BoardView.width - 32) / SoccerPitch.widthMeters;
  final down = math.min(wide, (height - top - 8) / meters);
  final half =
      math.min(wide, down * _roundEnough) * SoccerPitch.widthMeters / 2;
  return AxisView(
    xs: [(0, BoardView.width / 2 - half), (1, BoardView.width / 2 + half)],
    ys: [(0, top), (1, top + down * meters)],
    height: height,
    onPhone: true,
  );
}

/// The forty yards from the top of the room to its foot. The middle of the
/// field, where the lines stand two yards apart, has half the screen, so
/// their letters can be read; the split ends' sides have the rest.
AxisView _phoneFootball(double height) {
  const mid = FootballField.widthYards / 2;
  const inside = 7.0;
  const wide = 98.0;
  double x(double yards) => (mid + yards) / FootballField.widthYards;
  // Past twice its real depth the yards would look stretched.
  final deep = math.min(
    height,
    FootballField.windowYards * 2 * BoardView.width / FootballField.widthYards,
  );
  final top = (height - deep) / 2;
  return AxisView(
    xs: [
      (0, 0),
      (x(-inside), BoardView.width / 2 - wide),
      (x(inside), BoardView.width / 2 + wide),
      (1, BoardView.width),
    ],
    ys: [(0, top), (1, top + deep)],
    height: height,
    onPhone: true,
  );
}

/// The whole court filling the room (the owner, 2026-12-21, with the
/// mockup's: "make sure volleyball is full screen like this"): 300 wide, the
/// free zone around it drawn in to a player's width, with the most of it
/// behind the team's end line for the server.
AxisView _phoneVolleyball(BoardVariant variant, double height) {
  const zone = VolleyballCourt.sideZone / VolleyballCourt.widthMeters;
  final length = VolleyballCourt.lengthOf(variant);
  final endLine = 1 - VolleyballCourt.endZone / length;
  final half = variant == BoardVariant.half;
  return AxisView(
    xs: const [(0, 14), (zone, 45), (1 - zone, 345), (1, 376)],
    ys: [
      (0, half ? 0 : 6),
      if (!half) (VolleyballCourt.endZone / length, 22),
      (endLine, height - 44),
      (1, height - 14),
    ],
    height: height,
    onPhone: true,
  );
}

// ---- Baseball ----------------------------------------------------------------------

/// The ball field, measured from home plate: straight lines from home stay
/// straight, so the foul lines and base paths do. [BaseballView.flat] is the
/// field as it is. [BaseballView.filling] fills a phone (#210, the owner's
/// pick C of the mockups of 2026-12-22): the infield about half again its
/// real share, and past it each line from home drawn in to end at the
/// fence, one wide curve across the outfield. The screen's sides cut it a
/// little short of the foul poles, so the field is closer up; what stands
/// out there is drawn at the edge ([stand]).
final class BaseballView extends BoardView {
  factory flat() => BaseballView._scaled(1, 358, onPhone: false);

  factory filling(double height) {
    // Too short for an outfield past a bigger infield: the field as it is,
    // as big as fits.
    if (height < 260) {
      return BaseballView._scaled(height / 358, height, onPhone: true);
    }
    // A tall room has a little more of everything up the screen: the
    // foul lines steeper, and center field nearer its real depth.
    final steep = 1 + 0.1 * ((height - 380) / 100).clamp(0.0, 1.6);
    final depth = 1.56 + 0.15 * ((height - 480) / 100).clamp(0.0, 1.0);
    final feet = math.min<double>(1.46, (height - _above) / 340);
    final most = height - _above - _behindHome * feet;
    // Where the room is short the poles come in, so the fence still curves.
    final poleX = math.min<double>(214, most / (1.2 * steep));
    final centerUp = math.min<double>(most, poleX * steep * depth);
    // What's left over is mostly past the fence, and some behind home.
    final spare = most - centerUp;
    return BaseballView._(
      height: height,
      onPhone: true,
      feet: feet,
      homeY: height - _behindHome * feet - spare * 0.25,
      poleX: poleX,
      centerUp: centerUp,
      steep: steep,
      stretched: true,
      wall: 24,
      // Smaller where the infield is, so its discs stand apart.
      pieces: (feet * 1.3).clamp(1.0, 16 / 13),
    );
  }

  /// The field as it is, [scale] of the width.
  factory _scaled(double scale, double height, {required bool onPhone}) {
    final feet = 0.75 * scale;
    final across = (358 * scale - height) / 2;
    return BaseballView._(
      height: height,
      onPhone: onPhone,
      feet: feet,
      homeY: height + across - _behindHome * feet,
      poleX: _pole * feet,
      centerUp: _deep * feet,
      steep: 1,
      stretched: false,
      wall: 15 * scale,
      pieces: scale,
    );
  }

  const new _({
    required super.height,
    required super.onPhone,
    required this.feet,
    required this.homeY,
    required this.poleX,
    required this.centerUp,
    required this.steep,
    required this.stretched,
    required this.wall,
    required super.pieces,
  });

  /// How many points a foot of the infield is.
  final double feet;

  /// Home plate, down the middle.
  final double homeY;

  /// The foul poles, this far from the middle: past the screen's sides on
  /// all but the shortest phones.
  final double poleX;

  /// Center field's fence, this far up from home.
  final double centerUp;

  /// How much further up the view a foot is than across it.
  final double steep;

  /// Past the infield, stretched to the fence.
  final bool stretched;

  /// How tall the wall stands, up the view from its foot at the fence.
  final double wall;

  /// Room for the wall over center field's fence, on a phone.
  static const double _above = 30;

  /// Behind home, to the foot of the field, in feet: room for the pitcher
  /// backing up the plate.
  static const double _behindHome = 47;

  /// Each foul pole across from home, and as far out, in feet.
  static const double _pole = BaseballField.poleFeet * math.sqrt1_2;
  static const double _deep = 400;

  /// The fence's curve: part of a circle through both poles and dead
  /// center, [_curve] feet round a point [_curveFrom] feet straight out.
  static const double _curveFrom =
      (_deep * _deep - 2 * _pole * _pole) / (2 * (_deep - _pole));
  static const double _curve = _deep - _curveFrom;

  /// The infield, drawn to one scale all round, in feet from home.
  static const double _infield = 100;

  /// The least of the infield's scale that the rest is drawn at.
  static const double _least = 0.38;

  /// The poles, up from home.
  double get _poleUp => poleX * steep;

  /// The stretched fence's circle, through both poles and dead center.
  double get _round {
    final rise = centerUp - _poleUp;
    return (poleX * poleX + rise * rise) / (2 * rise);
  }

  /// From home to the fence at [angle] off straight out, in feet; in foul
  /// ground, to where the wall would be.
  static double _fenceFeet(double angle) {
    final a = angle.abs();
    final across = math.sin(a);
    if (a >= math.pi / 4) return _pole / across;
    return _curveFrom * math.cos(a) +
        math.sqrt(_curve * _curve - _curveFrom * _curveFrom * across * across);
  }

  /// How far up the view the stretched fence is, [x] from the middle, out
  /// to the poles.
  double _fenceUp(double x) {
    final across = math.min(x.abs(), poleX);
    return centerUp -
        _round +
        math.sqrt(math.max(0, _round * _round - across * across));
  }

  /// The same from home, along [angle], as the view shows it before
  /// [steep].
  double _fenceShown(double angle) {
    final a = angle.abs();
    final across = math.sin(a);
    if (a >= math.pi / 4) return poleX / across;
    final out = math.cos(a) * steep;
    var lo = 0.0;
    var hi = across < 1e-6 ? 2 * centerUp : poleX / across;
    for (var i = 0; i < 40; i++) {
      final r = (lo + hi) / 2;
      if (r * out > _fenceUp(r * across)) {
        hi = r;
      } else {
        lo = r;
      }
    }
    return (lo + hi) / 2;
  }

  /// [r] feet from home along [angle], as far as the view shows it: the
  /// infield to scale, then easing to end at the fence.
  double _out(double r, double angle) {
    if (!stretched || angle.abs() > math.pi * 0.75) return r * feet;
    final fence = _fenceFeet(angle);
    final shown = _fenceShown(angle);
    // The infield ends a little sooner toward the sides, where there's
    // little room past it: what's left is never drawn at under [_least] of
    // its scale, so the curve below keeps rising.
    final infield = math.min(
      _infield,
      (shown / feet - fence * _least) / (1 - _least),
    );
    if (r <= infield) return r * feet;
    final from = infield * feet;
    final span = fence - infield;
    final average = (shown - from) / span;
    // A smooth curve that leaves the infield at its scale, and at the fence
    // still rises, faster than on the way: an outfielder stands well in
    // from the warning track.
    final last = 1.35 * average;
    if (r >= fence) return shown + (r - fence) * last;
    final t = (r - infield) / span;
    final t2 = t * t;
    final t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * from +
        (t3 - 2 * t2 + t) * span * feet +
        (3 * t2 - 2 * t3) * shown +
        (t3 - t2) * span * last;
  }

  @override
  ({double x, double y}) place(BoardPoint p) {
    final x = (p.x - BaseballField.home.x) * BaseballField.widthFeet;
    final up = (BaseballField.home.y - p.y) * BaseballField.widthFeet;
    final r = math.sqrt(x * x + up * up);
    if (r < 1e-9) return (x: BoardView.width / 2, y: homeY);
    final out = _out(r, math.atan2(x, up)) / r;
    return (x: BoardView.width / 2 + x * out, y: homeY - up * out * steep);
  }

  /// In from the screen's sides by a player's width, on a phone, where the
  /// far corners are past them.
  @override
  ({double x, double y}) stand(BoardPoint p) {
    final at = place(p);
    if (!onPhone) return at;
    final edge = 13 * pieces;
    return (x: at.x.clamp(edge, BoardView.width - edge), y: at.y);
  }

  @override
  BoardPoint _find(double x, double y) {
    final across = x - BoardView.width / 2;
    final up = (homeY - y) / steep;
    final shown = math.sqrt(across * across + up * up);
    if (shown < 1e-9) return BaseballField.home;
    final angle = math.atan2(across, up);
    var lo = 0.0;
    var hi = 1500.0;
    for (var i = 0; i < 50; i++) {
      final r = (lo + hi) / 2;
      if (_out(r, angle) > shown) {
        hi = r;
      } else {
        lo = r;
      }
    }
    final feetOut = (lo + hi) / 2 / shown;
    return (
      x: BaseballField.home.x + across * feetOut / BaseballField.widthFeet,
      y: BaseballField.home.y - up * feetOut / BaseballField.widthFeet,
    );
  }

  /// The fence in the view, from the left pole over center to the right.
  List<({double x, double y})> get fence => [
    for (var i = -40; i <= 40; i++)
      // Closer together toward the poles, where it falls away most.
      if (math.sin(i / 40 * math.pi / 2) * poleX case final x)
        (
          x: BoardView.width / 2 + x,
          y:
              homeY -
              (stretched
                  ? _fenceUp(x)
                  : (_curveFrom +
                            math.sqrt(
                              _curve * _curve - (x / feet) * (x / feet),
                            )) *
                        feet),
        ),
  ];
}
