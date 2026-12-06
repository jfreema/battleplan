// The emoji panel's list (#170, ARCH D101): the package's emoji with
// their names and search words, in our groups, without the ones the
// device can't draw.
import 'package:battleplan/features/chat/data/package_emoji_repository.dart';
import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart'
    show Category, CategoryEmoji, defaultEmojiSet, emojiSetEnglish;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// How many emoji the package lists, each counted once: it has a dozen
  /// in two groups.
  final total = {
    for (final set in defaultEmojiSet)
      for (final e in set.emoji) e.emoji,
  }.length;

  test("every emoji of the package, in the panel's eight groups in a "
      "phone keyboard's order, each with its name and search words", () async {
    final catalog = await PackageEmojiRepository().load();
    expect(catalog.groups.keys, EmojiCategory.values);
    for (final group in catalog.groups.values) {
      expect(group, isNotEmpty);
    }
    expect(total, greaterThan(1500));
    expect(catalog.all, hasLength(total));
    // No emoji twice, so a search shows it once: 🧵 is with the clothes,
    // where the package has it first, and not again with the crafts.
    expect({for (final e in catalog.all) e.char}, hasLength(total));
    expect(
      catalog.groups[EmojiCategory.smileys]!.map((e) => e.char),
      contains('🧵'),
    );
    expect(
      catalog.groups[EmojiCategory.activities]!.map((e) => e.char),
      isNot(contains('🧵')),
    );

    expect(catalog.groups[EmojiCategory.smileys]!.first.char, '😀');
    expect(catalog.groups[EmojiCategory.smileys]!.first.name, 'Grinning Face');
    expect(catalog.nameOf('🔥'), 'Fire');
    final fire = catalog.all.firstWhere((e) => e.char == '🔥');
    // The name's own word and the English list's.
    expect(fire.words, containsAll(['fire', 'flame', 'hot']));
    expect(
      catalog.groups[EmojiCategory.activities]!.map((e) => e.char),
      containsAll(['⚽', '🏀', '⚾', '🏆']),
    );
    expect(
      catalog.groups[EmojiCategory.flags]!.map((e) => e.char),
      contains('🇺🇸'),
    );
  });

  test('a search finds what people type', () async {
    final catalog = await PackageEmojiRepository().load();
    String? first(String query) => catalog.search(query).firstOrNull?.char;
    expect(first('fire'), '🔥');
    expect(first('soccer'), '⚽');
    expect(first('thumbs up'), '👍');
    expect(first('trophy'), '🏆');
    expect(first('party'), isNotNull);
    expect(catalog.search('basket').map((e) => e.char), contains('🏀'));
    expect(catalog.search('qqqq'), isEmpty);
  });

  test("the package's two lists line up: every emoji has search words, "
      'and every group is one of ours', () {
    final words = {
      for (final set in emojiSetEnglish)
        for (final e in set.emoji) e.emoji,
    };
    for (final set in defaultEmojiSet) {
      expect(set.category, isNot(Category.RECENT));
      for (final e in set.emoji) {
        expect(words, contains(e.emoji), reason: '${e.emoji} ${e.name}');
        expect(e.name.trim(), isNotEmpty, reason: e.emoji);
      }
    }
    expect({
      for (final set in defaultEmojiSet) set.category,
    }, hasLength(EmojiCategory.values.length));
  });

  test("without the ones the device can't draw, and the list is made "
      'once', () async {
    var asked = 0;
    final repo = PackageEmojiRepository(
      supported: (sets) async {
        asked++;
        return [
          for (final set in sets)
            CategoryEmoji(set.category, [
              for (final e in set.emoji)
                if (e.emoji != '🫠' && e.emoji != '🔥') e,
            ]),
        ];
      },
    );
    final catalog = await repo.load();
    expect(catalog.nameOf('🫠'), isNull);
    expect(catalog.nameOf('🔥'), isNull);
    expect(catalog.nameOf('😀'), 'Grinning Face');
    expect(catalog.search('fire').map((e) => e.char), isNot(contains('🔥')));
    expect(await repo.load(), same(catalog));
    expect(asked, 1);
  });

  test('all of them when the check fails', () async {
    final catalog = await PackageEmojiRepository(
      supported: (_) => throw StateError('no plugin'),
    ).load();
    expect(catalog.nameOf('🫠'), 'Melting Face');
    expect(catalog.all, hasLength(total));
  });
}
