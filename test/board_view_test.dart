// How a play's board is shown (SPEC BOARD-1, BOARD-2; Fresh Coat, #209):
// flat in lists and pictures, and drawn to fill a phone, with a touch
// always landing on the point of the field that's drawn under it.
import 'dart:math' as math;
import 'dart:ui';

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

  group("baseball on a phone (#210, the owner's pick of the field with the "
      'foul poles just past the edge)', () {
    for (final (width, height) in _rooms) {
      final view = BoardView.phone(
        PlayBoard.baseball,
        BoardVariant.full,
        width: width,
        height: height,
      ) as BaseballView;

      test('is one wide curve of fence, over all but the very corners, in '
          '$width by $height', () {
        final left = view.place(BaseballField.leftPole);
        final right = view.place(BaseballField.rightPole);
        final center = view.place(BaseballField.center);
        // Its top is in sight, with room for the wall over it.
        expect(center.y, greaterThanOrEqualTo(view.wall));
        // The poles are at the screen's sides or a little past them, and
        // the corners' height is on it: "zoom out a little bit and it would
        // show more of the outfield corners".
        expect(left.x, inInclusiveRange(-20, 20));
        expect(right.x, closeTo(BoardView.width - left.x, 1e-6));
        expect(left.y, inInclusiveRange(center.y, view.height));
        // The fence is drawn where the field has it, falling away from
        // center to each pole.
        expect(view.fence.first.x, closeTo(left.x, 0.5));
        expect(view.fence.first.y, closeTo(left.y, 0.5));
        expect(view.fence.last.x, closeTo(right.x, 0.5));
        expect(view.fence[40].y, closeTo(center.y, 0.5));
        for (var i = 41; i < view.fence.length; i++) {
          expect(view.fence[i].y, greaterThan(view.fence[i - 1].y));
        }
      });

      test('draws whoever is past the edge whole, just inside it, in $width '
          'by $height', () {
        final r = PlayPainter.markerRadius(view, PlayBoard.baseball);
        for (final at in [
          BaseballField.leftPole,
          BaseballField.rightPole,
          (x: 0.0, y: 0.9),
          (x: 1.0, y: 0.5),
        ]) {
          expect(
            view.stand(at).x,
            inInclusiveRange(r - 1e-9, BoardView.width - r + 1e-9),
          );
          // A finger finds it where it's drawn.
          final shown = view.showElement(
            BoardElement.marker(id: 'm', at: at, side: MarkerSide.team),
          );
          expect(
            (shown as MarkerElement).at.x * BoardView.width,
            closeTo(view.stand(at).x, 1e-9),
          );
        }
        // Everyone else stands in their own place.
        expect(
          view.stand(BaseballField.second),
          view.place(BaseballField.second),
        );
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

  testWidgets("the fence's yellow runs from foul pole to foul pole and no "
      'further (#210)', (tester) async {
    const yellow = Color(0xFFFFE240);
    for (final view in [
      BaseballView.flat(),
      for (final (width, height) in _rooms)
        BoardView.phone(
          PlayBoard.baseball,
          BoardVariant.full,
          width: width,
          height: height,
        ) as BaseballView,
    ]) {
      final size = Size(BoardView.width, view.height);
      final recorder = PictureRecorder();
      BoardField(
        board: PlayBoard.baseball,
        variant: BoardVariant.full,
        view: view,
        area: Offset.zero & size,
        colors: const BoardColors(),
        dark: false,
      ).paint(Canvas(recorder));
      final picture = recorder.endRecording();
      final (width, height) = (size.width.ceil(), size.height.ceil());
      final pixels = (await tester.runAsync(() async {
        final image = await picture.toImage(width, height);
        return await image.toByteData();
      }))!;
      var over = 0;
      final foot = view.fence.first.y + 4;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          if (pixels.getUint32((y * width + x) * 4) >> 8 !=
              yellow.toARGB32() & 0xFFFFFF) {
            continue;
          }
          over++;
          expect(y, lessThan(foot), reason: 'yellow at $x, $y');
        }
      }
      expect(over, greaterThan(BoardView.width), reason: 'the line is there');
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
