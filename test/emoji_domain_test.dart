// The emoji panel's rules (#170): what a search finds and in what order,
// the ":word" being typed, where a picked emoji goes, and the recent ones.
import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = EmojiCatalog({
    EmojiCategory.smileys: [
      EmojiEntry.of('😀', 'Grinning Face', ['happy', 'smile']),
      EmojiEntry.of('😍', 'Smiling Face With Heart-Eyes', ['love', 'crush']),
      EmojiEntry.of('👍', 'Thumbs Up', ['+1', 'good', 'yes']),
    ],
    EmojiCategory.travel: [
      EmojiEntry.of('🚒', 'Fire Engine', ['truck']),
      EmojiEntry.of('🔥', 'Fire', ['flame', 'hot', 'lit']),
      EmojiEntry.of('🧯', 'Fire Extinguisher', ['quench']),
      EmojiEntry.of('🎆', 'Fireworks', ['celebration']),
      EmojiEntry.of('🌶️', 'Hot Pepper', ['spicy', 'fiery']),
    ],
    EmojiCategory.activities: [
      EmojiEntry.of('⚽', 'Soccer Ball', ['football', 'futbol']),
      EmojiEntry.of('🏀', 'Basketball', ['ball', 'hoop']),
      EmojiEntry.of('⚾', 'Baseball', ['ball']),
    ],
  });

  List<String> found(String query, {int? max}) => [
    for (final e
        in max == null
            ? catalog.search(query)
            : catalog.search(query, max: max))
      e.char,
  ];

  group('an emoji and the list', () {
    test("an emoji's words are its name's and its keywords', in small "
        'letters, each once', () {
      final e = EmojiEntry.of('😍', 'Smiling Face With Heart-Eyes', [
        'love',
        'Heart',
        'in love',
      ]);
      expect(e.words, [
        'smiling',
        'face',
        'with',
        'heart',
        'eyes',
        'love',
        'in',
      ]);
      expect(e.toString(), '😍 Smiling Face With Heart-Eyes');
      expect(EmojiEntry.of('🔥', 'Fire').words, ['fire']);
    });

    test("lists every emoji in its groups' order, and names one", () {
      expect(catalog.all.map((e) => e.char).take(4), ['😀', '😍', '👍', '🚒']);
      expect(catalog.all, hasLength(11));
      expect(catalog.nameOf('🔥'), 'Fire');
      expect(catalog.nameOf('🦄'), isNull);
    });
  });

  group('search (#170)', () {
    test('the emoji named exactly that comes first, then whole words of a '
        "name, then a name's word that starts with it, then keywords; the "
        'shorter name first within each', () {
      // 🔥 is named Fire; 🚒 and 🧯 have the word, the shorter name first;
      // Fireworks starts with it; Hot Pepper's keyword "fiery" doesn't
      // start with "fire".
      expect(found('fire'), ['🔥', '🚒', '🧯', '🎆']);
      // "fi" starts a word of four names, the shortest first, then a
      // keyword.
      expect(found('fi'), ['🔥', '🎆', '🚒', '🧯', '🌶️']);
    });

    test('finds by a keyword, whatever the capitals, after the names with '
        'the word', () {
      // Hot Pepper has the word in its name; Fire only as a keyword.
      expect(found('HOT'), ['🌶️', '🔥']);
      expect(found('love'), ['😍']);
      expect(found('+1'), ['👍']);
    });

    test('every word has to match, in any order, and an underscore is a '
        'space', () {
      expect(found('soc ba'), ['⚽']);
      expect(found('ball soccer'), ['⚽']);
      expect(found('soccer_ball'), ['⚽']);
      expect(found('soccer hoop'), isEmpty);
      // The word in a name, then the keyword, the shorter name first.
      expect(found('ball'), ['⚽', '⚾', '🏀']);
      expect(found('heart-eyes'), ['😍']);
    });

    test('within each, the recent ones and the favorites first, in their '
        'order, then the shorter name; never ahead of a better match', () {
      // "ba" starts a word of Baseball, Basketball and Soccer Ball: the
      // shorter name first, with nothing preferred.
      expect(found('ba'), ['⚾', '🏀', '⚽']);
      List<String> liked(String query, List<String> first) => [
        for (final e in catalog.search(query, first: first)) e.char,
      ];
      expect(liked('ba', ['🏀']), ['🏀', '⚾', '⚽']);
      expect(liked('ba', ['🏀', '⚽', '🏀']), ['🏀', '⚽', '⚾']);
      // 🎆 Fireworks only starts with "fire": liked, it still comes after
      // 🔥 named it and 🚒 and 🧯 with the whole word.
      expect(liked('fire', ['🎆']), ['🔥', '🚒', '🧯', '🎆']);
      expect(liked('fire', ['🧯']), ['🔥', '🧯', '🚒', '🎆']);
      // Something liked that the search doesn't find adds nothing.
      expect(liked('soccer', ['🔥']), ['⚽']);
    });

    test('nothing for an empty search or no match, and no more than the '
        'most', () {
      expect(found(''), isEmpty);
      expect(found('  _ '), isEmpty);
      expect(found('zebra'), isEmpty);
      expect(found('f', max: 2), ['🔥', '🎆']);
      expect(emojiSearchMax, 60);
    });
  });

  group('a ":word" being typed (#170)', () {
    ({int start, String query})? at(String text, [int? cursor]) =>
        emojiQueryAt(text, cursor ?? text.length);

    test('a colon at the start or after a space or a line break, with two '
        'or more characters', () {
      expect(at(':fi'), (start: 0, query: 'fi'));
      expect(at('nice :fire'), (start: 5, query: 'fire'));
      expect(at('nice\n:soccer_ball'), (start: 5, query: 'soccer_ball'));
      expect(at(':+1'), (start: 0, query: '+1'));
      expect(at('a :heart-eyes'), (start: 2, query: 'heart-eyes'));
      // Only up to the cursor.
      expect(at('go :fire now', 8), (start: 3, query: 'fire'));
      expect(at('go :fire now', 6), (start: 3, query: 'fi'));
    });

    test('not one letter, so ":D" and ":p" stay as typed', () {
      expect(at(':D'), isNull);
      expect(at('ok :p'), isNull);
      expect(at(':'), isNull);
    });

    test('never a time, a link, a colon after a word, or past a space', () {
      expect(at('6:30'), isNull);
      expect(at('at 6:30pm'), isNull);
      expect(at('https://example.com'), isNull);
      expect(at('Note:fine'), isNull);
      expect(at(':fire now'), isNull);
      expect(at(':12'), isNull);
      expect(at(':-)'), isNull);
      expect(at('no colon here'), isNull);
      expect(at(':fire:'), isNull);
    });

    test('nothing for a cursor outside the text', () {
      expect(emojiQueryAt(':fire', -1), isNull);
      expect(emojiQueryAt(':fire', 9), isNull);
      expect(emojiQueryAt(':fire', 0), isNull);
    });
  });

  group('putting an emoji in (#170)', () {
    test('at the cursor, with the cursor after it', () {
      expect(insertEmoji('Go team', '🔥', start: 2, end: 2), (
        text: 'Go🔥 team',
        cursor: 4,
      ));
      expect(insertEmoji('', '⚽', start: 0, end: 0), (text: '⚽', cursor: 1));
    });

    test('in place of the selection, or of a ":word"', () {
      expect(insertEmoji('Go team now', '🎉', start: 3, end: 7), (
        text: 'Go 🎉 now',
        cursor: 5,
      ));
      expect(insertEmoji('nice :fi', '🔥 ', start: 5, end: 8), (
        text: 'nice 🔥 ',
        cursor: 8,
      ));
    });

    test('at the end when the box never had the cursor', () {
      expect(insertEmoji('Go', '🔥', start: -1, end: -1), (
        text: 'Go🔥',
        cursor: 4,
      ));
      expect(insertEmoji('Go', '🔥', start: 5, end: 9), (
        text: 'Go🔥',
        cursor: 4,
      ));
      expect(insertEmoji('Go', '🔥', start: 2, end: 1), (
        text: 'Go🔥',
        cursor: 4,
      ));
    });
  });

  group('recent emoji (#170)', () {
    test('the one just used is first, once, and the oldest go past the '
        'most', () {
      expect(withRecentEmoji([], '🔥'), ['🔥']);
      expect(withRecentEmoji(['👍', '🔥', '⚽'], '🔥'), ['🔥', '👍', '⚽']);
      expect(withRecentEmoji(['👍', '🔥', '⚽'], '🎉', max: 3), [
        '🎉',
        '👍',
        '🔥',
      ]);
      final many = [for (var i = 0; i < 40; i++) 'e$i'];
      final kept = withRecentEmoji(many, '🔥');
      expect(kept, hasLength(recentEmojisMax));
      expect(kept.first, '🔥');
      expect(kept.last, 'e${recentEmojisMax - 2}');
    });

    test('Recent starts with 😂 👍 👎 🔥, always and in that order, then '
        'the ones used, the newest first, with none of the four twice', () {
      const four = ['😂', '👍', '👎', '🔥'];
      expect(alwaysRecentEmojis, four);
      expect(recentRow([]), four);
      expect(recentRow(['⚽', '🎉']), [...four, '⚽', '🎉']);
      expect(recentRow(['🔥', '⚽', '👍', '🎉', '😂']), [...four, '⚽', '🎉']);
      expect(recentRow(four.reversed.toList()), four);
    });
  });
}
