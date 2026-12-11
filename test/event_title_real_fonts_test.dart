// The event page's title with the app's real fonts (#184, the owner
// 2026-12-11, with a screenshot of "Scrimmage vs. CHEF middle school" on
// four lines of his phone: "make the title of the event card take up much
// less vertical space on the screen so that i dont have to scroll down as
// far to get to the content", and then "the size of the text can be that
// big if it's a short title but has to shrink as more characters are
// added"): that title on his phone's width and text size is on two lines,
// in a third of the room, clear of the countdown over it, and a short
// title is as big as it was. The test font draws every glyph 1 em wide, so
// this file loads the real ones (they stay loaded for the whole file); the
// sizes and steps are in event_title_test.dart.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden.dart';
import 'helpers/scenes.dart';

void main() {
  setUpAll(loadAppFonts);

  /// The page of an event titled [name], a week off (so the countdown is
  /// over the title, as on his phone), at [text] times the text size.
  Future<void> open(
    WidgetTester tester,
    String name, {
    required double text,
    required Size size,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final start = DateTime.now().add(const Duration(days: 7));
    await pumpTeam(
      tester,
      scheme: TeamScheme.navy,
      size: size,
      events: [
        sceneEvent(
          'e1',
          day: 14,
          title: name,
          type: EventType.other,
        ).copyWith(startAt: start, endAt: start.add(const Duration(hours: 2))),
        ...sceneEvents.skip(1),
      ],
    );
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).first);
    await tester.pumpAndSettle();
  }

  /// The title's paragraph.
  RenderParagraph title(WidgetTester tester, String name) =>
      tester.renderObject<RenderParagraph>(
        find
            .descendant(
              of: find.byType(OutlinedText).first,
              matching: find.byWidgetPredicate(
                (w) => w is RichText && w.text.toPlainText() == name,
              ),
            )
            .first,
      );

  List<LineMetrics> linesOf(RenderParagraph p) {
    final painter = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
    )..layout(maxWidth: p.constraints.maxWidth);
    final lines = painter.computeLineMetrics();
    painter.dispose();
    return lines;
  }

  // His phone: 402 wide, with iOS's largest ordinary text.
  const his = (1.35, Size(402, 874));

  const name = 'Scrimmage vs. CHEF middle school';

  for (final (text, size) in [
    his,
    (1.0, const Size(390, 844)),
    (1.0, const Size(360, 760)),
  ]) {
    testWidgets('"$name" is on two lines at ${text}x, ${size.width} wide', (
      tester,
    ) async {
      await open(tester, name, text: text, size: size);
      final p = title(tester, name);
      final lines = linesOf(p);
      expect(lines, hasLength(2));
      expect(p.text.style?.fontSize, 29);
      // It was 46 on four lines, 281 tall on his phone.
      final lettering = find.byType(OutlinedText).first;
      expect(tester.getSize(lettering).height, lessThan(100 * text));
      // Its capitals, in their outline, at the end of the first line, are
      // clear of the countdown's row.
      final capitals = p.localToGlobal(
        Offset(
          lines.first.width,
          lines.first.ascent - 0.704 * 29 * text - 29 * 0.06,
        ),
      );
      final burst = tester.getRect(find.byType(Starburst));
      expect(capitals.dy, greaterThanOrEqualTo(burst.bottom + 5));
      // The date, the place and the notes follow in the first screenful.
      expect(
        tester.getRect(find.text('Riverside Park')).bottom,
        lessThan(size.height / 2),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a short title is as big as it was, 46 on one line, and a '
      'longer one steps down, on his phone', (tester) async {
    for (final (name, size, count) in [
      ('Practice', 46.0, 1),
      ('Team pictures', 40.0, 1),
      ('Parents meeting', 34.0, 1),
      ("Team dinner at Rosa's", 29.0, 2),
    ]) {
      await open(tester, name, text: his.$1, size: his.$2);
      final p = title(tester, name);
      expect(p.text.style?.fontSize, size, reason: name);
      expect(linesOf(p), hasLength(count), reason: name);
    }
  });
}
