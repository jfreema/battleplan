// The smallest text is bigger (#132, the owner 2026-12-19: "do #132", the
// tracker's "Make the smallest text bigger"), and bigger again in Fresh Coat
// (#209): nothing is under 14 (12 before), and the date pennants, the answer
// stamps and the starbursts follow the phone's text size, up to 1.3 times,
// where the words beside them keep their room. With the app's real fonts (they
// stay loaded for the whole file): the test font draws every glyph 1 em
// wide, and room is what's being checked.
import 'dart:io';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/features/groups/presentation/shell_parts.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/presentation/event_card.dart';
import 'package:battleplan/features/schedule/presentation/event_row.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden.dart';
import 'helpers/scenes.dart';

// His phone: 402 wide, with iOS's largest ordinary text.
const _his = (1.35, Size(402, 874));

/// The usual phone at the usual text size.
const _usual = (1.0, Size(390, 844));

/// A small phone with the text as large as the stickers follow it.
const _small = (1.3, Size(320, 640));

/// The scene's events years ago, on the same weekdays: the cards that still
/// have my answer's stamp, since nobody can answer them now (#209).
List<Event> get _past => [
  for (final e in sceneEvents)
    e.copyWith(
      startAt: e.startAt.copyWith(year: 2024),
      endAt: e.endAt.copyWith(year: 2024),
    ),
];

void main() {
  setUpAll(loadAppFonts);

  /// The team's chat at [text] times the text size on a phone of [size].
  Future<void> pump(
    WidgetTester tester, {
    required double text,
    required Size size,
    List<Event>? events,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpTeam(tester, scheme: TeamScheme.navy, size: size, events: events);
  }

  /// The team's schedule: what's past, whose cards have stamps.
  Future<void> schedule(
    WidgetTester tester, {
    required double text,
    required Size size,
  }) async {
    await pump(tester, text: text, size: size, events: _past);
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Past'));
    await tester.pumpAndSettle();
  }

  /// The page of an event of [type] titled [name], [days] off, so its
  /// countdown is over its title.
  Future<void> event(
    WidgetTester tester, {
    required double text,
    required Size size,
    String name = 'vs. Eagles',
    EventType type = EventType.game,
    int days = 7,
  }) async {
    final start = DateTime.now().add(Duration(days: days));
    await pump(
      tester,
      text: text,
      size: size,
      events: [
        sceneEvent(
          'e1',
          day: 14,
          title: name,
          type: type,
        ).copyWith(startAt: start, endAt: start.add(const Duration(hours: 2))),
        ...sceneEvents.skip(1),
      ],
    );
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).first);
    await tester.pumpAndSettle();
  }

  /// The lettering that reads [text] (a title's outline and fill are
  /// both lettering: the first), in [of] where it's given; in [anyCase]
  /// for the stencil's words, which are capitals in some places by their
  /// letters and in others by their font.
  Finder lettering(Pattern text, {Finder? of, bool anyCase = false}) {
    final rich = find.byWidgetPredicate((w) {
      if (w is! RichText) return false;
      final plain = w.text.toPlainText();
      if (text is RegExp) return text.hasMatch(plain);
      return anyCase
          ? plain.toLowerCase() == '$text'.toLowerCase()
          : plain == text;
    });
    return (of == null ? rich : find.descendant(of: of, matching: rich)).first;
  }

  RenderParagraph paragraph(WidgetTester tester, Finder lettering) =>
      tester.renderObject<RenderParagraph>(lettering);

  /// Whether the words at [lettering] are all drawn: on one line, with no
  /// "…" and none faded off its end.
  bool whole(WidgetTester tester, Finder lettering) {
    final p = paragraph(tester, lettering);
    return !p.didExceedMaxLines && p.textSize.width <= p.size.width + 0.01;
  }

  /// An event's time, whatever space the locale puts before "PM".
  final time = RegExp(r'^6:00.7:30.PM$');

  group('StickerScale', () {
    test('grows as far as asked where there is room, less where there is '
        'not, and not at all where the words are short of it', () {
      expect(StickerScale.within(1.3, spare: 100, grows: 40), 1.3);
      expect(StickerScale.within(1.3, spare: 12, grows: 40), 1.3);
      expect(
        StickerScale.within(1.3, spare: 6, grows: 40),
        closeTo(1.15, 1e-9),
      );
      expect(StickerScale.within(1.3, spare: 0, grows: 40), 1);
      expect(StickerScale.within(1.3, spare: -26, grows: 40), 1);
      // The usual text size asks for nothing.
      expect(StickerScale.within(1, spare: 100, grows: 40), 1);
    });

    testWidgets('follows the text size from 1.0 up to 1.3', (tester) async {
      for (final (text, sticker) in [
        (0.85, 1.0),
        (1.0, 1.0),
        (1.15, 1.15),
        (1.3, 1.3),
        (1.35, 1.3),
        (2.0, 1.3),
      ]) {
        late double of;
        late double words;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(text)),
            child: Builder(
              builder: (context) {
                of = StickerScale.of(context);
                words = StickerScale.wordsOf(context);
                return const SizedBox();
              },
            ),
          ),
        );
        expect(of, closeTo(sticker, 1e-9), reason: 'at $text');
        // The words themselves follow it all the way.
        expect(words, closeTo(text, 1e-9), reason: 'at $text');
      }
    });
  });

  group("the schedule's cards", () {
    test('a card with no room to spare keeps its pennant and its stamp', () {
      // A card is 32 px narrower than its phone: 288 on a 320-point one.
      final small = EventRow.stickerScales(width: 288, asked: 1.3, words: 1.3);
      expect(small.pennant, 1);
      expect(small.stamp, 1);
      // On his phone it's 370: both grow all the way.
      final his = EventRow.stickerScales(width: 370, asked: 1.3, words: 1.35);
      expect(his.pennant, 1.3);
      expect(his.stamp, 1.3);
      // Between them the pennant grows first, and the stamp has what's
      // left.
      final between = EventRow.stickerScales(
        width: 343,
        asked: 1.3,
        words: 1.3,
      );
      expect(between.pennant, 1.3);
      expect(between.stamp, closeTo(1 + 4.4 / 57, 1e-9));
      // Your schedule's cards name their team over the title, which needs
      // more: on his phone they stay as they are.
      final team = EventRow.stickerScales(
        width: 370,
        asked: 1.3,
        words: 1.35,
        teamLine: true,
      );
      expect(team.pennant, 1);
      expect(team.stamp, 1);
      // And nothing grows at the usual text size, however wide.
      final usual = EventRow.stickerScales(width: 900, asked: 1, words: 1);
      expect(usual.pennant, 1);
      expect(usual.stamp, 1);
    });

    testWidgets('on his phone the pennant and the stamp are 1.3 times as '
        'big, and the time and the place are whole', (tester) async {
      await schedule(tester, text: _his.$1, size: _his.$2);
      final card = find
          .ancestor(
            of: find.text('vs. Eagles'),
            matching: find.byType(EventRow),
          )
          .first;
      final pennant = find.descendant(
        of: card,
        matching: find.byType(DatePennant),
      );
      expect(tester.getSize(pennant).width, closeTo(78 + 40 * 0.3, 0.01));
      // Its weekday and its day are drawn 1.3 times as big.
      for (final text in ['MON', '14']) {
        expect(
          paragraph(
            tester,
            lettering(text, of: pennant, anyCase: true),
          ).textScaler,
          const TextScaler.linear(1.3),
        );
      }
      final stamp = find.descendant(
        of: card,
        matching: find.byType(AnswerStamp),
      );
      expect(tester.widget<AnswerStamp>(stamp).scale, 1.3);
      expect(
        paragraph(
          tester,
          lettering('GOING!', of: stamp, anyCase: true),
        ).textScaler,
        const TextScaler.linear(1.3),
      );
      // Beside the stamp the time keeps its letters; the place and the
      // count start under it and run to the card's edge (the count ended
      // "2/4 g…" at the stamp's old size).
      expect(whole(tester, lettering(time, of: card)), isTrue);
      final where = lettering('Riverside Park · 2/4 going', of: card);
      expect(whole(tester, where), isTrue);
      expect(
        tester.getRect(where).right,
        greaterThan(tester.getRect(stamp).left),
      );
      expect(tester.getRect(where).top, greaterThan(tester.getRect(stamp).top));
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a 320-point phone at 1.3 times the text they stay as '
        'they are, and nothing overflows', (tester) async {
      await schedule(tester, text: _small.$1, size: _small.$2);
      expect(tester.getSize(find.byType(DatePennant).first).width, 78);
      expect(
        tester.widget<AnswerStamp>(find.byType(AnswerStamp).first).scale,
        1,
      );
      // The place has the room under the stamp there too.
      expect(
        tester.getRect(lettering(RegExp('^Riverside Park'))).right,
        greaterThan(tester.getRect(find.byType(AnswerStamp).first).left),
      );
      expect(tester.takeException(), isNull);
    });

    for (final (width, pennant, stamp) in [
      // The pennant first, then the stamp.
      (360.0, 1.035, 1.0),
      (375.0, 1.3, 1.077),
      (390.0, 1.3, 1.3),
    ]) {
      testWidgets('at 1.3 times the text on a phone $width wide the pennant '
          'is $pennant times as big and the stamp $stamp', (tester) async {
        await schedule(tester, text: 1.3, size: Size(width, 800));
        expect(
          tester.getSize(find.byType(DatePennant).first).width,
          closeTo(78 + 40 * (pennant - 1), 0.01),
        );
        expect(
          tester.widget<AnswerStamp>(find.byType(AnswerStamp).first).scale,
          closeTo(stamp, 0.001),
        );
        // The time beside them keeps its letters.
        expect(whole(tester, lettering(time)), isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('at the usual text size nothing has changed', (tester) async {
      await schedule(tester, text: _usual.$1, size: _usual.$2);
      expect(tester.getSize(find.byType(DatePennant).first).width, 78);
      expect(
        tester.widget<AnswerStamp>(find.byType(AnswerStamp).first).scale,
        1,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets("Your schedule's cards on his phone keep their pennants, "
        "since the team's line is short of room as it is, and the place "
        'is whole', (tester) async {
      await pump(tester, text: _his.$1, size: _his.$2);
      await goTo(tester, '/teams');
      expect(tester.getSize(find.byType(DatePennant).first).width, 78);
      // The answer row under them says my answer, so there's no stamp.
      expect(find.byType(AnswerStamp), findsNothing);
      final where = lettering('Riverside Park · 2/4 going');
      expect(whole(tester, where), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('and on a phone 430 wide at 1.3 times the text they do too, '
        "with all of the team's line beside them", (tester) async {
      await pump(tester, text: 1.3, size: const Size(430, 932));
      await goTo(tester, '/teams');
      expect(tester.getSize(find.byType(DatePennant).first).width, 78);
      expect(whole(tester, lettering('Thunder U14 · For Noah')), isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group("the event's page", () {
    testWidgets('on his phone the countdown is 1.3 times as big, beside a '
        'tag with all its letters', (tester) async {
      await event(tester, text: _his.$1, size: _his.$2);
      final burst = find.byType(Starburst);
      expect(tester.getSize(burst).width, closeTo(112 * 1.3, 0.01));
      expect(tester.getSize(burst).height, closeTo(49 * 1.3, 0.01));
      expect(
        paragraph(tester, lettering('IN 7 DAYS!', of: burst)).textScaler,
        const TextScaler.linear(1.3),
      );
      expect(whole(tester, lettering('GAME')), isTrue);
      expect(tester.takeException(), isNull);
    });

    for (final (text, size) in [_his, _small]) {
      testWidgets('a scrimmage tomorrow at ${text}x, ${size.width} wide: the '
          'tag keeps its letters beside the bigger countdown', (tester) async {
        await event(
          tester,
          text: text,
          size: size,
          name: 'Scrimmage vs. CHEF middle school',
          type: EventType.scrimmage,
          days: 1,
        );
        // At these sizes the tag was cut at half the row ("SCRIMM…") with
        // room to spare.
        final tag = find.byType(CampTag).first;
        expect(whole(tester, lettering('SCRIMMAGE', of: tag)), isTrue);
        final burst = find.byType(Starburst);
        expect(tester.getSize(burst).width, closeTo(112 * 1.3, 0.01));
        expect(
          tester.getRect(burst).left,
          greaterThanOrEqualTo(tester.getRect(tag).right),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('at the usual text size the countdown is as it was', (
      tester,
    ) async {
      await event(tester, text: _usual.$1, size: _usual.$2);
      expect(tester.getSize(find.byType(Starburst)), const Size(112, 49));
      expect(tester.takeException(), isNull);
    });

    for (final (text, size) in [_his, _usual]) {
      testWidgets("Who's going's labels are 16, each on a line and apart, "
          'at ${text}x, ${size.width} wide', (tester) async {
        await event(tester, text: text, size: size);
        await tester.scrollUntilVisible(
          find.text('No reply').first,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final labels = [
          for (final label in ['Going', 'Maybe', "Can't go", 'No reply'])
            // Not the answer buttons', which say the same.
            find.byWidgetPredicate(
              (w) =>
                  w is RichText &&
                  w.text.toPlainText() == label &&
                  w.text.style?.height == 20 / 16,
            ),
        ];
        for (final label in labels) {
          final p = paragraph(tester, label);
          expect(p.text.style?.fontSize, 16);
          // One 20 px line, as big as the text size makes it.
          expect(p.size.height, closeTo(20 * text, 0.5));
        }
        // On his phone, in four equal shares, "Can't go" ran into "No
        // reply".
        for (var i = 1; i < labels.length; i++) {
          expect(
            tester.getRect(labels[i]).left -
                tester.getRect(labels[i - 1]).right,
            greaterThanOrEqualTo(9),
            reason: 'label $i',
          );
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('on a 320-point phone at 1.3 times the text nothing '
        'overflows', (tester) async {
      await event(tester, text: _small.$1, size: _small.$2);
      await tester.scrollUntilVisible(
        find.text('No reply').first,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group("the chat's event card", () {
    testWidgets('on his phone its date is on a starburst 1.3 times as big, '
        'its weekday at 17', (tester) async {
      await pump(tester, text: _his.$1, size: _his.$2);
      final card = find.byType(EventCard).first;
      final burst = find.descendant(of: card, matching: find.byType(Starburst));
      expect(tester.getSize(burst).width, closeTo(92 * 1.3, 0.01));
      expect(tester.getSize(burst).height, closeTo(74 * 1.3, 0.01));
      final line = paragraph(
        tester,
        lettering('MON', of: burst, anyCase: true),
      );
      expect(line.text.style?.fontSize, EventCard.dateSize);
      expect(EventCard.dateSize, 17);
      expect(line.textScaler, const TextScaler.linear(1.3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('at the usual text size the starburst is as it was', (
      tester,
    ) async {
      await pump(tester, text: _usual.$1, size: _usual.$2);
      final burst = find.descendant(
        of: find.byType(EventCard).first,
        matching: find.byType(Starburst),
      );
      expect(tester.getSize(burst), const Size(92, 74));
    });
  });

  group('the tabs', () {
    // 14 on a phone 360 wide or more (Fresh Coat, #209; 12 before), and a
    // little under it on the narrowest, all five together.
    for (final (width, least) in [
      (320.0, 13.0),
      (360.0, 14.0),
      (390.0, 14.0),
    ]) {
      testWidgets("five tabs' names are $least on a phone $width wide, each on "
          'one line and apart', (tester) async {
        await pump(tester, text: 1, size: Size(width, 700));
        final bar = find.byType(OpenFieldTabBar);
        final names = [
          for (final name in ['Chat', 'Schedule', 'Docs', 'Plays', 'Team'])
            lettering(name, of: bar),
        ];
        for (final name in names) {
          final p = paragraph(tester, name);
          expect(p.text.style?.fontSize, TypeScale.label);
          // Stepped down to fit its tab (#64) only where it has to be, not
          // shrunk into it, and on its one 17 px line.
          expect(p.textScaler.scale(14), greaterThanOrEqualTo(least));
          expect(p.textScaler.scale(14), lessThanOrEqualTo(14));
          expect(tester.getRect(name).width, closeTo(p.size.width, 0.1));
          expect(p.size.height, closeTo(17, 1.5));
          expect(whole(tester, name), isTrue);
        }
        for (var i = 1; i < names.length; i++) {
          expect(
            tester.getRect(names[i]).left - tester.getRect(names[i - 1]).right,
            greaterThanOrEqualTo(7),
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  test('no text size in the app is under 14', () {
    expect(TypeScale.label, 14);
    // Sizes written out: `fontSize: 13`, `stencil(12, …)`, `…Size = 13.5;`.
    // The ones worked out from a widget's own size (the initials on an
    // icon, a dog tag or a badge) aren't text to read and aren't counted.
    final written = RegExp(
      r'(?:fontSize:\s*|stencil\(|Size\s*=\s*)(\d+(?:\.\d+)?)\s*[,;)]',
    );
    final files = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('.g.dart'))
          file,
    ]..sort((a, b) => a.path.compareTo(b.path));
    final small = <String>[];
    for (final file in files) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final match in written.allMatches(lines[i])) {
          if (double.parse(match.group(1)!) < 14) {
            small.add('${file.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
    }
    expect(small, [
      // Not text: the GIF reader's code size (twice) and the team dot's.
      contains('lib/core/gif.dart'),
      contains('lib/core/gif.dart'),
      contains('lib/core/widgets/team_dot.dart'),
    ]);
  });
}
