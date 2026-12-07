/// The emoji panel's groups (#170), in the order it lists them, the order
/// of a phone's own emoji keyboard.
enum EmojiCategory {
  smileys,
  animals,
  food,
  activities,
  travel,
  objects,
  symbols,
  flags,
}

/// One emoji in the panel (#170): the character itself, its name ("Fire"),
/// and the words a search finds it by, in small letters: the name's own
/// and its keywords ("flame", "hot", "lit").
class EmojiEntry {
  const new(this.char, this.name, this.words);

  /// From a [name] and its [keywords], as the emoji list has them.
  factory of(
    String char,
    String name, [
    Iterable<String> keywords = const [],
  ]) => EmojiEntry(
    char,
    name,
    {..._wordsOf(name), for (final k in keywords) ..._wordsOf(k)}.toList(),
  );

  final String char;
  final String name;
  final List<String> words;

  @override
  String toString() => '$char $name';
}

/// [text]'s words in small letters, split at anything but letters, digits
/// and + ("+1"): "Soccer Ball" gives soccer and ball, "Heart-Eyes" heart
/// and eyes.
Iterable<String> _wordsOf(String text) =>
    text.toLowerCase().split(RegExp('[^a-z0-9+]+')).where((w) => w.isNotEmpty);

/// Every emoji the panel offers (#170), by group.
class EmojiCatalog {
  const new(this.groups);

  final Map<EmojiCategory, List<EmojiEntry>> groups;

  Iterable<EmojiEntry> get all => groups.values.expand((g) => g);

  /// The name of [char] ("Fire"), for a recent emoji's tooltip; null for
  /// one the list doesn't have.
  String? nameOf(String char) {
    for (final e in all) {
      if (e.char == char) return e.name;
    }
    return null;
  }

  /// The emoji [query] finds, best first, at most [max]: every word of the
  /// query has to start one of the emoji's words ("soc ba" finds Soccer
  /// Ball). An emoji named exactly that comes first ("fire" is 🔥 before
  /// 🚒 Fire Engine), then one whose name has that whole word, then one
  /// whose name has a word starting with it, then one with that keyword,
  /// then the rest; within each, the ones in [first] (the device's recent
  /// ones, then the team's favorites) in its order, so ":tro" is 🏆 Trophy
  /// before 🧌 Troll, then the shorter name first (":fi" is 🔥 Fire before
  /// Hand With Fingers Splayed, "heart" ❤️ Red Heart before Heart With
  /// Arrow), then the list's own order. An underscore reads as a space, for
  /// ":soccer_ball".
  List<EmojiEntry> search(
    String query, {
    int max = emojiSearchMax,
    List<String> first = const [],
  }) {
    final terms = _wordsOf(query.replaceAll('_', ' ')).toList();
    if (terms.isEmpty) return const [];
    final whole = terms.join(' ');
    final preferred = <String, int>{};
    for (final char in first) {
      preferred.putIfAbsent(char, () => preferred.length);
    }
    final found = <(int, int, int, int, EmojiEntry)>[];
    var at = 0;
    for (final e in all) {
      final rank = _rank(e, terms, whole);
      if (rank != null) {
        final liked = preferred[e.char] ?? preferred.length;
        found.add((rank, liked, e.name.length, at, e));
      }
      at++;
    }
    found.sort((a, b) {
      for (final (x, y) in [(a.$1, b.$1), (a.$2, b.$2), (a.$3, b.$3)]) {
        if (x != y) return x.compareTo(y);
      }
      return a.$4.compareTo(b.$4);
    });
    return [for (final (_, _, _, _, e) in found.take(max)) e];
  }
}

/// How well [e] answers [terms] (smaller is better), or null when a term
/// starts none of its words: the worst of its terms.
int? _rank(EmojiEntry e, List<String> terms, String whole) {
  final nameWords = _wordsOf(e.name).toList();
  if (nameWords.join(' ') == whole) return 0;
  var worst = 1;
  for (final t in terms) {
    final int rank;
    if (nameWords.contains(t)) {
      rank = 1;
    } else if (nameWords.any((w) => w.startsWith(t))) {
      rank = 2;
    } else if (e.words.contains(t)) {
      rank = 3;
    } else if (e.words.any((w) => w.startsWith(t))) {
      rank = 4;
    } else {
      return null;
    }
    if (rank > worst) worst = rank;
  }
  return worst;
}

/// The most emoji a search shows.
const emojiSearchMax = 60;

/// The most emoji suggested under a ":word" being typed, as many as an @
/// suggests people (CHAT-14).
const emojiSuggestionsMax = 5;

/// How many letters a ":word" needs before it suggests anything, so ":D"
/// and ":p" stay as typed.
const emojiQueryMin = 2;

/// The most recent emoji kept on a device (#170).
const recentEmojisMax = 24;

/// The emoji the panel's Recent always starts with, in this order, used on
/// this device or not (owner, 2026-12-07: "Can you make sure the fire emoji
/// is always in there?", then "lol smiley face should be first, then thumbs
/// up, then thumbs down, then the fire icon.": 😂 is the LOL reaction).
const alwaysRecentEmojis = ['😂', '👍', '👎', '🔥'];

/// The panel's Recent (#170): [alwaysRecentEmojis] first, then [recents],
/// the newest first, without those again.
List<String> recentRow(List<String> recents) => [
  ...alwaysRecentEmojis,
  for (final e in recents)
    if (!alwaysRecentEmojis.contains(e)) e,
];

/// Where the panel's emoji come from (#170): the list, without the ones
/// this device can't draw.
abstract interface class EmojiRepository {
  Future<EmojiCatalog> load();
}

/// The ":word" being typed just before [cursor] in [text], if any (#170):
/// a colon at the start or after a space or a line break, then at least
/// [emojiQueryMin] characters up to the cursor, letters first (":fire",
/// ":soccer_ball", ":+1"). Never a time ("6:30"), a link ("https://") or
/// the colon after a word ("Note:fine"). Null when the cursor isn't in one.
({int start, String query})? emojiQueryAt(String text, int cursor) {
  if (cursor < 0 || cursor > text.length) return null;
  final before = text.substring(0, cursor);
  final colon = before.lastIndexOf(':');
  if (colon < 0) return null;
  if (colon > 0 && !_space.hasMatch(before[colon - 1])) return null;
  final query = before.substring(colon + 1);
  if (query.length < emojiQueryMin || !_shortcode.hasMatch(query)) return null;
  return (start: colon, query: query);
}

final _space = RegExp(r'\s');
final _shortcode = RegExp(r'^[A-Za-z+][A-Za-z0-9_+-]{0,30}$');

/// [text] with [emoji] in place of what's between [start] and [end] (the
/// selection, or the ":word" a suggestion completes), and where the cursor
/// goes, right after it. With no selection (the box never had the cursor),
/// the emoji goes at the end.
({String text, int cursor}) insertEmoji(
  String text,
  String emoji, {
  required int start,
  required int end,
}) {
  final valid = start >= 0 && end >= start && end <= text.length;
  final from = valid ? start : text.length;
  final to = valid ? end : text.length;
  return (
    text: text.replaceRange(from, to, emoji),
    cursor: from + emoji.length,
  );
}

/// [recents] with [char] used just now: first, once, and no more than
/// [max].
List<String> withRecentEmoji(
  List<String> recents,
  String char, {
  int max = recentEmojisMax,
}) => [
  char,
  for (final e in recents)
    if (e != char) e,
].take(max).toList();
