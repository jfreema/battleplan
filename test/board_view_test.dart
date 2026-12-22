// How a play's board is shown (SPEC BOARD-1, BOARD-2; Fresh Coat, #209):
// flat in lists and pictures, and drawn to fill a phone, with a touch
// always landing on the point of the field that's drawn under it.
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/features/plays/domain/board_layout.dart';
import 'package:battleplan/features/plays/domain/board_view.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/presentation/board_field.dart';
import 'package:battleplan/features/plays/presentation/board_painter.dart';
import 'package:flutter_test/flutter_test.dart';

/// The room a board has between what floats over it, by phone: from an
/// iPhone SE showing a play with notes to the biggest one's whiteboard.
const _rooms = [
  (320.0, 240.0),
  (320.0, 300.0),
  (375.0, 430.0),
  (390.0, 560.0),
  (390.0, 610.0),
  (440.0, 720.0),
];

/// Every board in every view it has.
Iterable<(String, PlayBoard, BoardVariant, BoardView)> get _views sync* {
  for (final board in PlayBoard.values) {
    for (final v in boardVariants(board)) {
      yield ('$board $v flat', board, v, BoardView.flat(board, v));
      for (final (width, height) in _rooms) {
        yield (
          '$board $v on a phone, $width by $height',
          board,
          v,
          BoardView.phone(board, v, width: width, height: height),
        );
      }
    }
  }
}

void main() {
  test("a touch lands on the field's point that's drawn under it", () {
    for (final (name, _, _, view) in _views) {
      for (var i = 0; i <= 20; i++) {
        for (var j = 0; j <= 20; j++) {
          final p = (x: i / 20, y: j / 20);
          final back = view.fieldAt(view.show(p));
          expect(back.x, closeTo(p.x, 1e-4), reason: '$name $p');
          expect(back.y, closeTo(p.y, 1e-4), reason: '$name $p');
        }
      }
      // However far off the field a finger goes, what it draws stays on.
      for (final off in const [(x: -3.0, y: -3.0), (x: 4.0, y: 4.0)]) {
        final at = view.fieldAt(off);
        expect(at.x, inInclusiveRange(0, 1), reason: name);
        expect(at.y, inInclusiveRange(0, 1), reason: name);
      }
    }
  });

  test('every formation stands whole on the board, and nobody hides a '
      'teammate', () {
    for (final (name, board, variant, view) in _views) {
      final r = PlayPainter.markerRadius(view, board);
      for (final f in [
        ...teamFormations(board, variant),
        ...opponentFormations(board, variant),
      ]) {
        final at = [for (final s in f.spots) view.place(s.at)];
        for (final (i, a) in at.indexed) {
          final who = '$name: ${f.id} ${f.spots[i].label}';
          expect(a.x, inInclusiveRange(r, BoardView.width - r), reason: who);
          expect(a.y, inInclusiveRange(r, view.height - r), reason: who);
          for (final b in at.skip(i + 1)) {
            final apart = math.sqrt(
              math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2),
            );
            // Under center, a quarterback stands right behind it.
            expect(apart, greaterThan(r * 0.9), reason: who);
          }
        }
      }
    }
  });

  group("baseball on a phone (the owner's \"dont cut off the outfield corners "
      'in right field and left field")', () {
    for (final (width, height) in _rooms) {
      final view = BoardView.phone(
        PlayBoard.baseball,
        BoardVariant.full,
        width: width,
        height: height,
      ) as BaseballView;

      test('shows the whole fence in $width by $height', () {
        final left = view.place(BaseballField.leftPole);
        final right = view.place(BaseballField.rightPole);
        final center = view.place(BaseballField.center);
        // Both corners and dead center, with room for the wall past them.
        for (final p in [left, right, center, ...view.fence]) {
          expect(p.x, inInclusiveRange(16, BoardView.width - 16));
          expect(p.y, inInclusiveRange(16, view.height));
        }
        // The fence is drawn where the field has it.
        expect(view.fence.first.x, closeTo(left.x, 0.5));
        expect(view.fence.first.y, closeTo(left.y, 0.5));
        expect(view.fence.last.x, closeTo(right.x, 0.5));
        expect(view.fence[40].y, closeTo(center.y, 0.5));
        // The corners are at the screen's sides, but on the shortest.
        if (view.stretched) {
          expect(left.x, lessThan(30));
          expect(right.x, greaterThan(BoardView.width - 30));
        }
      });

      test('keeps the foul lines and base paths straight, and everyone in '
          'their place, in $width by $height', () {
        final home = view.place(BaseballField.home);
        final first = view.place(BaseballField.first);
        final pole = view.place(BaseballField.rightPole);
        expect(
          (first.y - home.y) / (first.x - home.x),
          closeTo((pole.y - home.y) / (pole.x - home.x), 1e-6),
        );
        // Farther from home is always farther out, all the way to the wall.
        for (var angle = -45.0; angle <= 45; angle += 7.5) {
          var last = 0.0;
          for (var feet = 5.0; feet <= 330; feet += 5) {
            final p = view.place(BaseballField.fromHome(feet, angle));
            final out = math.sqrt(
              math.pow(p.x - home.x, 2) + math.pow(p.y - home.y, 2),
            );
            expect(out, greaterThan(last), reason: '$feet feet at $angle');
            last = out;
          }
        }
      });
    }
  });

  test('volleyball fills a phone, end line to end line (the owner\'s "make '
      'sure volleyball is full screen like this")', () {
    for (final (width, height) in _rooms) {
      final view = BoardView.phone(
        PlayBoard.volleyball,
        BoardVariant.full,
        width: width,
        height: height,
      );
      final far = view.place(
        VolleyballCourt.at(
          VolleyballCourt.sideZone,
          VolleyballCourt.endZone,
          BoardVariant.full,
        ),
      );
      final near = view.place(
        VolleyballCourt.at(
          VolleyballCourt.sideZone + VolleyballCourt.courtWidth,
          VolleyballCourt.endZone + VolleyballCourt.courtLength,
          BoardVariant.full,
        ),
      );
      // The mockup's: 300 of the 390 across.
      expect(near.x - far.x, closeTo(300, 1e-6));
      // Down, all but the room for a server behind the line.
      expect(far.y, lessThan(30));
      expect(view.height - near.y, lessThan(50));
    }
  });

  test('a flat board is the field in its real proportions', () {
    // Pictures, lists and tablets: a circle on the field is a circle.
    final diamond = BaseballView.flat();
    final home = diamond.place(BaseballField.home);
    final first = diamond.place(BaseballField.first);
    final second = diamond.place(BaseballField.second);
    expect(first.x - home.x, closeTo(home.y - first.y, 1e-6));
    expect(home.y - second.y, closeTo(2 * (home.y - first.y), 1e-6));
    expect(
      boardAspect(PlayBoard.volleyball, BoardVariant.full),
      closeTo(13 / 24, 1e-9),
    );
    for (final (name, _, _, view) in _views) {
      // The pieces are the mockup's 13 on a flat board, bigger on a phone's
      // full screen where there's room.
      if (!view.onPhone) expect(view.pieces, 1, reason: name);
    }
  });

  test("a court's lane reads in every scheme's colors, white line and all", () {
    for (final scheme in TeamScheme.values) {
      final paint = BoardColors.of(GumdropColors.forScheme(scheme)).paint;
      expect(
        1.05 / (paint.computeLuminance() + 0.05),
        greaterThanOrEqualTo(4.5),
        reason: '${scheme.value}: $paint',
      );
      expect(paint.a, 1, reason: 'solid, on any floor');
    }
  });
}
