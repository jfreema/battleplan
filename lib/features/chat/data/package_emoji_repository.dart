import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart'
    show
        Category,
        CategoryEmoji,
        EmojiPickerUtils,
        defaultEmojiSet,
        emojiSetEnglish;

/// Which of the emoji in [sets] this device can draw.
typedef EmojiSupport = Future<List<CategoryEmoji>> Function(
  List<CategoryEmoji> sets,
);

/// The emoji panel's list (#170, ARCH D101), from emoji_picker_flutter:
/// each emoji with its name ("Fire") from the package's own set and its
/// search words ("flame | hot | lit") from the package's English one,
/// each once, without the ones this device can't draw. Only an Android phone is
/// asked (the package's plugin, with the system's own font check): an old
/// one lacks the newer emoji, where an iPhone and the web's emoji font
/// have them all. Made once, on first use.
///
/// The package's picker itself isn't used, only its lists and that check:
/// its widgets are built on package:flutter/material.dart, not material_ui
/// (D30). Nothing here names its Config, whose default pulls in every
/// language's list.
class PackageEmojiRepository implements EmojiRepository {
  new({EmojiSupport? supported})
    : _supported = supported ?? EmojiPickerUtils().filterUnsupported;

  final EmojiSupport _supported;
  Future<EmojiCatalog>? _catalog;

  @override
  Future<EmojiCatalog> load() => _catalog ??= _load();

  Future<EmojiCatalog> _load() async {
    var sets = defaultEmojiSet;
    try {
      sets = await _supported(defaultEmojiSet);
    } on Object {
      // The check failed (no plugin, or an answer it couldn't read): all
      // of them, rather than none.
    }
    final words = {
      for (final set in emojiSetEnglish)
        for (final e in set.emoji) e.emoji: e.keywords,
    };
    // The package lists a dozen twice, in two groups (🧵 with clothes and
    // with crafts): each is kept where it comes first.
    final seen = <String>{};
    return EmojiCatalog({
      for (final category in EmojiCategory.values)
        category: [
          for (final set in sets)
            if (_categories[set.category] == category)
              for (final e in set.emoji)
                if (seen.add(e.emoji))
                  EmojiEntry.of(e.emoji, e.name, words[e.emoji] ?? const []),
        ],
    });
  }
}

/// The package's groups as the panel's; its "recent" isn't one of ours
/// (LocalPrefsRepository.recentEmojis keeps those).
const Map<Category, EmojiCategory> _categories = {
  Category.SMILEYS: EmojiCategory.smileys,
  Category.ANIMALS: EmojiCategory.animals,
  Category.FOODS: EmojiCategory.food,
  Category.ACTIVITIES: EmojiCategory.activities,
  Category.TRAVEL: EmojiCategory.travel,
  Category.OBJECTS: EmojiCategory.objects,
  Category.SYMBOLS: EmojiCategory.symbols,
  Category.FLAGS: EmojiCategory.flags,
};
