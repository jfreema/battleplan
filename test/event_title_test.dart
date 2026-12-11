// The event page's title (#74, owner's report 2026-11-20: "makes event
// header too big", with "@ Springfield Isotopes" broken as "Springfie /
// ld"): the title is big outlined bubbly letters (46 since Team Shirt,
// #104; the stencil at 51 from #85), steps down for a long word, and never
// breaks a word in two; a longer one steps down to stay on a line while
// it's big and on two from 29 down, and takes more only at its smallest
// (#184, the owner 2026-12-11: "make the title of the event card take up
// much less vertical space", and "the size of the text can be that big if
// it's a short title but has to shrink as more characters are added");
// under the countdown it starts lower, clear of it; "vs." or "@" stays
// with the first word; and "Who's going" lets RSVP for a player go under
// it.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/scenes.dart';

void main() {
  List<Event> withOpponent(String opponent) => [
    sceneEvent(
      'e1',
      day: 14,
      title: autoGameTitle(opponent, HomeAway.away),
      type: EventType.game,
      counts: const RsvpCounts(going: 2, maybe: 1, notGoing: 1),
    ).copyWith(opponent: opponent, homeAway: HomeAway.away),
    ...sceneEvents.skip(1),
  ];

  Future<void> openEvent(
    WidgetTester tester,
    String opponent, {
    double text = 1,
    double width = 390,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpTeam(
      tester,
      scheme: TeamScheme.army,
      events: withOpponent(opponent),
      size: Size(width, 900),
    );
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(opponent).first);
    await tester.pumpAndSettle();
  }

  /// The scene with [title] on its first event, a practice a week from
  /// now when [soon] (so its page has the countdown), else years off.
  List<Event> withTitle(String title, {bool soon = false}) {
    final event = sceneEvent('e1', day: 14, title: title);
    final start = DateTime.now().add(const Duration(days: 7));
    return [
      if (soon)
        event.copyWith(
          startAt: start,
          endAt: start.add(const Duration(minutes: 90)),
        )
      else
        event,
      ...sceneEvents.skip(1),
    ];
  }

  /// The page of the event titled [title], on a 390 px phone.
  Future<void> openTitled(
    WidgetTester tester,
    String title, {
    bool soon = false,
  }) async {
    await pumpTeam(
      tester,
      scheme: TeamScheme.army,
      events: withTitle(title, soon: soon),
    );
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(title).first);
    await tester.pumpAndSettle();
  }

  /// The title's paragraph: "@ Springfield Isotopes", by how it ends.
  RenderParagraph title(WidgetTester tester, String opponent) =>
      tester.renderObject<RenderParagraph>(
        find
            .descendant(
              of: find.byType(OutlinedText),
              matching: find.byWidgetPredicate(
                (w) => w is RichText && w.text.toPlainText().endsWith(opponent),
              ),
            )
            .first,
      );

  /// [p]'s text laid out as it is, to ask about its lines.
  TextPainter painterOf(RenderParagraph p) => TextPainter(
    text: p.text,
    textDirection: p.textDirection,
    textScaler: p.textScaler,
  )..layout(maxWidth: p.constraints.maxWidth);

  TextRange lineOf(RenderParagraph p, int offset) {
    final painter = painterOf(p);
    final line = painter.getLineBoundary(TextPosition(offset: offset));
    painter.dispose();
    return line;
  }

  testWidgets('a long name never breaks a word, with large text or on a '
      'small phone, and "@" stays with its first word', (tester) async {
    const opponent = 'Springfield Isotopes';
    for (final (text, width) in [
      (1.0, 390.0),
      (1.3, 390.0),
      (2.0, 390.0),
      (1.0, 320.0),
    ]) {
      await openEvent(tester, opponent, text: text, width: width);
      final p = title(tester, opponent);
      final plain = p.text.toPlainText();
      expect(plain, '@ Springfield Isotopes');
      for (final word in ['Springfield', 'Isotopes']) {
        final start = plain.indexOf(word);
        expect(
          lineOf(p, start + word.length - 1),
          lineOf(p, start),
          reason: '$word whole at ${text}x, $width wide',
        );
      }
      expect(
        lineOf(p, plain.indexOf('Springfield')),
        lineOf(p, 0),
        reason: '"@" with Springfield at ${text}x, $width wide',
      );
      // Nothing runs past the side.
      expect(p.size.width, lessThanOrEqualTo(width));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a short name is in big outlined bubbly letters, 46, in their '
      'one weight (#104)', (tester) async {
    // Wide enough for the test font's 1 em letters.
    await openEvent(tester, 'Eagles', width: 1000);
    final style = title(tester, 'Eagles').text.style;
    expect(style?.fontSize, 46);
    expect(style?.fontFamily, 'Lilita One');
    // Never a heavier weight, which the engine would fake.
    expect(style?.fontWeight, FontWeight.w400);
  });

  testWidgets('a longer title steps down: on one line while it is big, on '
      'two from 29 down (#184)', (tester) async {
    // In the test font's 1 em letters, 342 across: 7 letters fit a line at
    // 46, 8 at 40, 9 at 34, 11 at 29, 13 at 26 and 14 at 24.
    for (final (name, size, lines) in [
      ('Banquet', 46.0, 1),
      ('Team day', 40.0, 1),
      ('Photo day', 34.0, 1),
      // Too long for a line at 34, and still on one at 29.
      ('Team photos', 29.0, 1),
      ('Spring team photos', 29.0, 2),
      ('Coaches and parents meet', 26.0, 2),
      ('Coaches and parents dinner', 24.0, 2),
    ]) {
      await openTitled(tester, name);
      final p = title(tester, name.split(' ').last);
      expect(p.text.style?.fontSize, size, reason: name);
      final painter = painterOf(p);
      expect(painter.computeLineMetrics(), hasLength(lines), reason: name);
      painter.dispose();
    }
  });

  testWidgets('a title too long for two lines is whole at the smallest '
      'size, on the lines it needs (#184)', (tester) async {
    const long = 'End of season party and awards night';
    await openTitled(tester, long);
    final p = title(tester, 'night');
    expect(p.text.style?.fontSize, 24);
    // Nothing cut off.
    expect(p.text.toPlainText(), long);
    expect(p.maxLines, isNull);
    expect(p.didExceedMaxLines, isFalse);
    final lines = painterOf(p);
    expect(lines.computeLineMetrics(), hasLength(3));
    lines.dispose();
    // And still no word broken in two.
    for (final word in long.split(' ')) {
      final start = long.indexOf(word);
      expect(lineOf(p, start + word.length - 1), lineOf(p, start));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('under the countdown a long first line starts lower, its '
      'capitals 3 clear of the row, and a short title stays put (#184)', (
    tester,
  ) async {
    // Where the title's top is under the tag.
    Future<double> top(String name, {required bool soon}) async {
      await openTitled(tester, name, soon: soon);
      expect(find.text('IN 7 DAYS!'), soon ? findsOneWidget : findsNothing);
      final tag = tester.getRect(find.byType(CampTag).first);
      return title(tester, name.split(' ').last).localToGlobal(Offset.zero).dy -
          tag.top;
    }

    // A short one ends left of the countdown: where it was.
    expect(await top('Gym', soon: true), await top('Gym', soon: false));

    // A long first line runs on under it, lifted by the turn.
    const name = 'Spring team photos';
    final plain = await top(name, soon: false);
    final under = await top(name, soon: true);
    expect(under, greaterThan(plain + 5));
    // The capitals' top, in their outline, at the end of the first line,
    // "Spring team" at 29: 3 under the countdown's row, which ends 1 under
    // the starburst, with 2 more above the title.
    final p = title(tester, 'photos');
    final painter = painterOf(p);
    final first = painter.computeLineMetrics().first;
    painter.dispose();
    final capitals = p.localToGlobal(
      Offset(first.width, first.ascent - 0.704 * 29 - 29 * 0.06),
    );
    final burst = tester.getRect(find.byType(Starburst));
    expect(capitals.dy, moreOrLessEquals(burst.bottom + 1 + 2 + 3, epsilon: 1));
  });

  testWidgets('RSVP for a player goes under "Who\'s going" when both '
      "don't fit, and beside it when they do", (tester) async {
    await openEvent(tester, 'Eagles');
    final heading = find.text("Who's going");
    final button = find.text('RSVP for a player');
    await tester.ensureVisible(heading);
    await tester.pumpAndSettle();
    // One line for the heading, the button under it.
    final lines = painterOf(tester.renderObject<RenderParagraph>(heading));
    expect(lines.computeLineMetrics(), hasLength(1));
    lines.dispose();
    expect(
      tester.getTopLeft(button).dy,
      greaterThan(tester.getBottomLeft(heading).dy),
    );

    await openEvent(tester, 'Eagles', width: 1000);
    await tester.ensureVisible(heading);
    await tester.pumpAndSettle();
    expect(
      (tester.getCenter(button).dy - tester.getCenter(heading).dy).abs(),
      lessThan(4),
    );
    expect(
      tester.getTopLeft(button).dx,
      greaterThan(tester.getTopRight(heading).dx),
    );
  });
}
