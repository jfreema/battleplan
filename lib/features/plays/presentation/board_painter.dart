import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/features/plays/domain/board_view.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/presentation/board_field.dart';
import 'package:material_ui/material_ui.dart';

/// Boot Camp Mix's board pieces (#87), as the mockup draws them (style 31's
/// Plays): every piece in a heavy ink edge, like the rest of Boot Camp. The
/// same on every board and in every scheme, as the fields are.
abstract final class BoardPieces {
  /// Every edge, and the lettering on the pieces.
  static const ink = Color(0xFF1A1A18);

  /// Our team's players.
  static const team = Color(0xFF7DB7DA);

  /// The other team's, and baseball's batter and runners.
  static const opponent = Color(0xFFEF6A52);

  /// Arrows, lines, notes, the ball, and football's X's and O's: chalk over
  /// the ink.
  static const chalk = Color(0xFFFFFFFF);

  /// What's picked in the editor.
  static const pick = Color(0xFFF2C230);
}

/// The order arrows and lines are drawn in, as the mockup draws them: what's
/// picked ringed in mustard, then the ink under every one, then the chalk
/// over them all, so where two cross their chalk runs over both.
enum _Pass { pick, ink, chalk }

/// Draws a play: its board's field ([BoardField]) and what's drawn on it
/// (BOARD-1, BOARD-2), through a [BoardView]. The same painter draws the
/// editor, the viewer, and the small pictures in lists and the chat (ARCH
/// §6.14).
class PlayPainter extends CustomPainter {
  const new({
    required this.board,
    required this.variant,
    required this.elements,
    this.view,
    this.colors = const BoardColors(),
    this.selectedId,
    this.draft,
    this.dark = false,
  });

  final PlayBoard board;
  final BoardVariant variant;
  final List<BoardElement> elements;

  /// How the board is shown; null shows it flat. On a phone's full screen
  /// ([BoardView.onPhone]) the field is already there, drawn to every edge
  /// by [BoardGroundPainter], and only the play is drawn here.
  final BoardView? view;
  final BoardColors colors;

  /// The element picked in the editor, ringed.
  final String? selectedId;

  /// An arrow or line being drawn, not yet added.
  final BoardElement? draft;

  /// The blank board follows the theme; fields keep their colors.
  final bool dark;

  BoardView get _view => view ?? BoardView.flat(board, variant);

  @override
  void paint(Canvas canvas, Size size) {
    final view = _view;
    // Everything is drawn in the view's points, on a board 390 wide.
    final scale = size.width / BoardView.width;
    canvas.save();
    if (!view.onPhone) canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    if (!view.onPhone) {
      BoardField(
        board: board,
        variant: variant,
        view: view,
        area: Offset.zero & (size / scale),
        colors: colors,
        dark: dark,
      ).paint(canvas);
    }
    _Pieces(
      canvas: canvas,
      board: board,
      view: view,
      scale: scale,
    ).paint(elements, draft: draft, selectedId: selectedId);
    canvas.restore();
  }

  /// A marker's radius on [board] in [view], in the view's points: 13 where
  /// the board is a picture and 16 on a phone's full screen, so a position
  /// reads at arm's length (Fresh Coat, #209; the mockup of #87 had 10.5).
  /// Football's are smaller, so a line's eleven stand side by side.
  static double markerRadius(BoardView view, PlayBoard board) =>
      board == PlayBoard.football
      ? (view.onPhone ? 12 : 5.85)
      : 13 * view.pieces;

  @override
  bool shouldRepaint(PlayPainter old) =>
      old.board != board ||
      old.variant != variant ||
      old.elements != elements ||
      old.view?.height != view?.height ||
      old.colors != colors ||
      old.selectedId != selectedId ||
      old.draft != draft ||
      old.dark != dark;
}

/// The field on a phone's full screen (#209): drawn at the board's own
/// place, out to [reach] past each of its edges, so it fills the phone, the
/// status bar's room and the buttons' too. It stays as it is while the play
/// is drawn over it.
class BoardGroundPainter extends CustomPainter {
  const new({
    required this.board,
    required this.variant,
    required this.view,
    required this.reach,
    this.colors = const BoardColors(),
    this.dark = false,
  });

  final PlayBoard board;
  final BoardVariant variant;
  final BoardView view;
  final double reach;
  final BoardColors colors;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / BoardView.width;
    canvas
      ..save()
      ..scale(scale);
    BoardField(
      board: board,
      variant: variant,
      view: view,
      area: (Offset.zero & (size / scale)).inflate(reach / scale),
      colors: colors,
      dark: dark,
    ).paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(BoardGroundPainter old) =>
      old.board != board ||
      old.variant != variant ||
      old.view.height != view.height ||
      old.reach != reach ||
      old.colors != colors ||
      old.dark != dark;
}

/// Draws what's on a board: arrows and lines, then players, the ball and
/// notes over them, in [view]'s points on a [canvas] scaled by [scale].
class _Pieces {
  const new({
    required this.canvas,
    required this.board,
    required this.view,
    required this.scale,
  });

  final Canvas canvas;
  final PlayBoard board;
  final BoardView view;
  final double scale;

  void paint(
    List<BoardElement> elements, {
    required BoardElement? draft,
    required String? selectedId,
  }) {
    final strokes = [
      for (final e in [...elements, ?draft])
        if (e is ArrowElement || e is LineElement) e,
    ];
    for (final pass in _Pass.values) {
      for (final e in strokes) {
        if (pass == _Pass.pick && e.id != selectedId) continue;
        switch (e) {
          case ArrowElement():
            _arrow(e, pass);
          case LineElement():
            _line(e, pass);
          case MarkerElement() || NoteElement():
            break;
        }
      }
    }
    for (final e in elements) {
      switch (e) {
        case MarkerElement():
          _marker(e, selected: e.id == selectedId);
        case NoteElement():
          _note(e, selected: e.id == selectedId);
        case ArrowElement() || LineElement():
          break;
      }
    }
  }

  Offset _at(BoardPoint p) {
    final v = view.place(p);
    return Offset(v.x, v.y);
  }

  // ---- Elements --------------------------------------------------------------------
  //
  // Sizes are the mockups', on their 390-wide board: #87's for a picture of
  // a board, #209's for a phone's full screen.

  void _marker(MarkerElement m, {required bool selected}) {
    final stand = view.stand(m.at);
    final c = Offset(stand.x, stand.y);
    final r = PlayPainter.markerRadius(view, board);
    // A 2.4 edge on football's 10.5 disc, and no heavier on the bigger ones
    // the other boards have.
    final edge = r * 2.4 / (board == PlayBoard.football ? 10.5 : 13);
    if (selected) {
      // Picked: a mustard ring in its own ink edge.
      _disc(c, r * 1.5, BoardPieces.pick, edge);
    }
    switch (m.side) {
      case MarkerSide.ball:
        // 6.3 in a 2.2 edge in a picture, a third bigger on a phone, or
        // football's share of its small markers.
        final ball = board == PlayBoard.football
            ? r / 10.5
            : view.onPhone
            ? 1.1 * view.pieces
            : 1.0;
        _disc(c, ball * 6.3, _ballColor, ball * 2.2);
      case MarkerSide.opponent when board == PlayBoard.football:
        // X's and O's: the defense is an X, chalk over ink, its label
        // under it.
        final arm = r * 0.72;
        final chalk = r * 0.34;
        for (final (color, width) in [
          (BoardPieces.ink, chalk + 2 * edge),
          (BoardPieces.chalk, chalk),
        ]) {
          final p = Paint()
            ..color = color
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round;
          canvas
            ..drawLine(c - Offset(arm, arm), c + Offset(arm, arm), p)
            ..drawLine(c + Offset(-arm, arm), c + Offset(arm, -arm), p);
        }
        _label(c + Offset(0, r * 1.5), m.label, r, outlined: true);
      case MarkerSide.team when board == PlayBoard.football:
        // The offense is an O: chalk in an ink edge.
        _disc(c, r, BoardPieces.chalk, edge);
        _label(c, m.label, r);
      case MarkerSide.team || MarkerSide.opponent:
        _disc(
          c,
          r,
          m.side == MarkerSide.team ? BoardPieces.team : BoardPieces.opponent,
          edge,
        );
        _label(c, m.label, r);
    }
  }

  Color get _ballColor => switch (board) {
    PlayBoard.basketball => const Color(0xFFE8590C),
    PlayBoard.football => const Color(0xFF8B4513),
    _ => BoardPieces.chalk,
  };

  /// A disc of [fill] in an ink edge [edge] wide, on its rim as the mockup
  /// strokes it.
  void _disc(Offset c, double r, Color fill, double edge) => canvas
    ..drawCircle(c, r, Paint()..color = fill)
    ..drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = edge
        ..color = BoardPieces.ink,
    );

  /// [text] on a piece of radius [r] centered on [at], in ink in the
  /// reading font as the mockup letters them: 9.4 for one letter and 8.2
  /// for more on a 10.5 disc, shrunk to fit. [outlined] is chalk in an ink
  /// edge, for a label beside a piece (under football's X's).
  void _label(Offset at, String text, double r, {bool outlined = false}) {
    if (text.isEmpty) return;
    var fontSize = r * (text.characters.length == 1 ? 9.4 : 8.2) / 10.5;
    TextPainter painter(double size, {Paint? stroke}) => TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppFonts.body,
          fontSize: size,
          fontWeight: AppFonts.heavy,
          height: 1,
          color: stroke != null
              ? null
              : outlined
              ? BoardPieces.chalk
              : BoardPieces.ink,
          foreground: stroke,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    var fill = painter(fontSize);
    // A long label (a roster player's name) shrinks to fit the disc, or a
    // little wider beside it.
    final room = r * (outlined ? 2.6 : 1.62);
    if (fill.width > room) {
      fontSize *= room / fill.width;
      fill = painter(fontSize);
    }
    // The capitals' middle on [at]: the baseline 0.36 of the size below
    // it, where the mockup sets it.
    final baseline = fill.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final topLeft = at - Offset(fill.width / 2, baseline - fontSize * 0.36);
    if (outlined) {
      painter(
        fontSize,
        stroke: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = fontSize * 0.3
          ..strokeJoin = StrokeJoin.round
          ..color = BoardPieces.ink,
      ).paint(canvas, topLeft);
    }
    fill.paint(canvas, topLeft);
  }

  /// An arrow's chalk line: 2.8 wide in a picture, never thinner than reads
  /// in a list's, and 4.5 on a phone's full screen.
  double get _chalk => view.onPhone ? 4.5 : math.max(2.8, 1.6 / scale);

  /// The ink under a chalk line [w] wide: the mockups' 6.4 under 2.8, and
  /// 8.5 under 4.5.
  double _edgeFor(double w) => w * (view.onPhone ? 8.5 / 4.5 : 6.4 / 2.8);

  /// A round-ended stroke.
  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// What's picked: a wide mustard glow under the ink.
  static Paint _pickStroke(double edge) =>
      _stroke(BoardPieces.pick.withValues(alpha: 0.7), edge * 2.2);

  /// One [pass] of an arrow: a run (solid), a pass (dashed), or a block or
  /// screen (ending in a T), each chalk over ink with its head to match.
  void _arrow(ArrowElement a, _Pass pass) {
    final pts = [for (final p in a.points) _at(p)];
    if (pts.length < 2) return;
    final w = _chalk;
    final edge = _edgeFor(w);
    final smooth = _smooth(pts);
    if (pass == _Pass.pick) {
      canvas.drawPath(smooth, _pickStroke(edge));
      return;
    }
    final ink = pass == _Pass.ink;
    final end = pts.last;
    final from = pts[pts.length - 2];
    final angle = math.atan2(end.dy - from.dy, end.dx - from.dx);
    final dir = Offset(math.cos(angle), math.sin(angle));
    final across = Offset(-dir.dy, dir.dx);
    final block = a.kind == ArrowKind.block;
    // The mockup's head: 11 long and 9 wide on a 2.8 line.
    final head = w * 11 / 2.8;
    // A head's line stops inside it, so the line's round end stays under
    // the point.
    var path = block ? smooth : _trim(smooth, head * 0.2);
    if (a.kind == ArrowKind.pass) {
      // The mockup's dashes: 7.5 on, 8 off, the same on both layers.
      path = _dashed(path, w * 7.5 / 2.8, w * 8 / 2.8);
    }
    final line = _stroke(
      ink ? BoardPieces.ink : BoardPieces.chalk,
      ink ? edge : w,
    );
    canvas.drawPath(path, line);
    if (block) {
      // A block or screen ends in a T.
      final half = w * 2.6;
      canvas.drawLine(end - across * half, end + across * half, line);
      return;
    }
    final base = end - dir * head;
    final wing = across * (head * 4.5 / 11);
    final tip = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo((base + wing).dx, (base + wing).dy)
      ..lineTo((base - wing).dx, (base - wing).dy)
      ..close();
    // Under the chalk, the head's ink runs as far past it as the line's.
    final rim = w * 0.6 / 2.8;
    canvas
      ..drawPath(
        tip,
        Paint()..color = ink ? BoardPieces.ink : BoardPieces.chalk,
      )
      ..drawPath(
        tip,
        _stroke(
          ink ? BoardPieces.ink : BoardPieces.chalk,
          ink ? edge - w + rim : rim,
        ),
      );
  }

  /// One [pass] of a freehand line: chalk over ink, like the arrows.
  void _line(LineElement l, _Pass pass) {
    final pts = [for (final p in l.points) _at(p)];
    if (pts.length < 2) return;
    final w = _chalk;
    canvas.drawPath(_smooth(pts), switch (pass) {
      _Pass.pick => _pickStroke(_edgeFor(w)),
      _Pass.ink => _stroke(BoardPieces.ink, _edgeFor(w)),
      _Pass.chalk => _stroke(BoardPieces.chalk, w),
    });
  }

  /// A note: ink lettering on a chalk tag in an ink edge, on a hard ink
  /// shadow, like Boot Camp's panels.
  void _note(NoteElement n, {required bool selected}) {
    final stand = view.stand(n.at);
    final c = Offset(stand.x, stand.y);
    // 14 on a phone's full screen; in a picture, by its size, 9 to 20
    // pixels.
    final fontSize = view.onPhone
        ? 14.0
        : (8.4 * scale).clamp(9.0, 20.0) / scale;
    final p = TextPainter(
      text: TextSpan(
        text: n.text,
        style: TextStyle(
          fontFamily: AppFonts.body,
          color: BoardPieces.ink,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.15,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 4,
    )..layout(maxWidth: BoardView.width * 0.33);
    final box = Rect.fromCenter(
      center: c,
      width: p.width + fontSize,
      height: p.height + fontSize * 0.6,
    );
    final edge = _chalk;
    if (selected) {
      canvas
        ..drawRect(box.inflate(fontSize * 0.35), _fill(BoardPieces.pick))
        ..drawRect(box.inflate(fontSize * 0.35), _rim(edge * 0.85));
    }
    canvas
      ..drawRect(box.shift(Offset(edge, edge)), _fill(BoardPieces.ink))
      ..drawRect(box, _fill(BoardPieces.chalk))
      ..drawRect(box, _rim(edge));
    p.paint(canvas, box.topLeft + Offset(fontSize / 2, fontSize * 0.3));
  }

  /// A smooth path through [pts]: each corner rounded through the midpoints.
  static Path _smooth(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 2) return path..lineTo(pts.last.dx, pts.last.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = (pts[i] + pts[i + 1]) / 2;
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    return path..lineTo(pts.last.dx, pts.last.dy);
  }

  /// [source] without its last [by] pixels.
  static Path _trim(Path source, double by) {
    final out = Path();
    final metrics = source.computeMetrics().toList();
    for (final (i, metric) in metrics.indexed) {
      final keep = i == metrics.length - 1
          ? math.max<double>(0, metric.length - by)
          : metric.length;
      out.addPath(metric.extractPath(0, keep), Offset.zero);
    }
    return out;
  }

  /// [source] as dashes [dash] long, [gap] apart.
  static Path _dashed(Path source, double dash, double gap) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        out.addPath(
          metric.extractPath(d, math.min(d + dash, metric.length)),
          Offset.zero,
        );
        d += dash + gap;
      }
    }
    return out;
  }

  static Paint _fill(Color c) => Paint()..color = c;

  /// A note's edge.
  static Paint _rim(double width) => Paint()
    ..color = BoardPieces.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;
}
