import 'package:battleplan/features/players/domain/player.dart';

/// A player's name as rosters compare it (PLAYER-1, PLAYER-4, IMPORT-11):
/// "Emma O'Brien" is "emma  o’brien" too, whichever apostrophe the phone
/// put in.
String rosterNameKey(String name) =>
    _tidy(name).toLowerCase().replaceAll('’', "'");

/// Sorts [adding] by who's there already (#236), by name: the ones to add,
/// and the ones the team has, on its roster ([players]) or waiting for an
/// admin to approve them ([pending]). A parent often adds their child
/// before the coach pastes the roster, and the child was on it twice.
({List<NewPlayer> fresh, List<NewPlayer> onTeam, List<NewPlayer> waiting})
checkRoster(
  List<NewPlayer> adding, {
  required List<Player> players,
  required List<Player> pending,
}) {
  final there = {for (final p in players) rosterNameKey(p.displayName)};
  final asked = {for (final p in pending) rosterNameKey(p.displayName)};
  final fresh = <NewPlayer>[];
  final onTeam = <NewPlayer>[];
  final waiting = <NewPlayer>[];
  for (final p in adding) {
    final key = rosterNameKey(p.name);
    (there.contains(key)
            ? onTeam
            : asked.contains(key)
            ? waiting
            : fresh)
        .add(p);
  }
  return (fresh: fresh, onTeam: onTeam, waiting: waiting);
}

/// [text] with single spaces, and none at its ends.
String _tidy(String text) => text.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Parses a pasted roster (PLAYER-1, #236): one player per line, their
/// name and their jersey number if they have one, the ways rosters write
/// them:
/// - "Emma Rodriguez, 7" and "Emma Rodriguez, #7", or with a tab, as a
///   spreadsheet's columns paste;
/// - "7 Emma Rodriguez", "Emma Rodriguez 7", "Emma Rodriguez (7)";
/// - "Rodriguez, Emma", or a column each for the first and last name, with
///   a number before or after them. A heading says which name is first;
///   without one it's the last name before a comma, and columns as they're
///   read.
///
/// A number has a digit in it, and up to 4 characters after a comma or
/// tab, or up to 3 digits (and a letter) beside a name. "1. Emma" and
/// "2. Mia" are a numbered list, not numbers 1 and 2.
///
/// Lines that can't be read (no name, a name over 60 characters, a heading,
/// or more than a name and a number, such as an email or a column for the
/// position) and repeated names are listed as problems: a coach can fix a
/// line they're told of, but not a wrong player they don't notice. `lines`
/// counts the lines that aren't blank, of which there can be up to 200
/// (`Limits.pastedRosterLinesMax`).
({List<NewPlayer> players, List<String> problems, int lines}) parsePastedRoster(
  String text,
) {
  final lines = [
    for (final line in text.split(RegExp(r'\r?\n')))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final numbered = _isNumberedList(lines);
  final lastFirst = _headingLastFirst(lines);
  final read = [
    for (final line in lines)
      _readLine(
        numbered ? line.replaceFirst(_listNumber, '') : line,
        lastFirst: lastFirst,
      ),
  ];
  // "Smith, Emma" is one player's name, but "Emma, left foot" isn't, in a
  // list of first names with their numbers. "Van Dyke, Mia" is one too, but
  // "Emma Smith, Maria Smith" isn't: a name like that is read only where
  // more of the lines have one word before the comma, or a heading says
  // the names are in two parts.
  int count(_Parts parts) => read.where((r) => r?.parts == parts).length;
  final two = count(_Parts.two);
  bool isPlayer(_Parts parts) => switch (parts) {
    _Parts.one || _Parts.firstName => true,
    _Parts.two => lastFirst != null || two >= count(_Parts.firstName),
    _Parts.maybeTwo => lastFirst != null || two > count(_Parts.maybeTwo),
  };

  final players = <NewPlayer>[];
  final names = <String>{};
  final problems = <String>[];
  for (final (i, r) in read.indexed) {
    if (r == null || !isPlayer(r.parts) || !names.add(rosterNameKey(r.name))) {
      problems.add(lines[i]);
      continue;
    }
    players.add(NewPlayer(name: r.name, jerseyNumber: r.number));
  }
  return (players: players, problems: problems, lines: lines.length);
}

/// Whether a line has its name in one part, one word with its number after
/// a comma ("Emma, 7"), in two parts ("Smith, Emma"), or maybe in two ("Van
/// Dyke, Mia", which "Emma Smith, Maria Smith" looks like).
enum _Parts { one, firstName, two, maybeTwo }

typedef _Line = ({String name, String? number, _Parts parts});

/// What a comma or tab sets apart on a line: its text, its place among
/// them, blank ones too, and the column it's in, by the tabs alone.
typedef _Part = ({int column, int place, String text});

/// "1. " or "1)" before a name, a list's own number.
final _listNumber = RegExp(r'^(\d{1,3})[.)]\s*(?=\D)');

/// What can stand between a name and its number.
const _between = r'\s:–—|/;=-';

/// A number before a name ("7 Emma", "#7 Emma", "(7) Emma", "7 - Emma"),
/// and one after it ("Emma 7", "Emma #7", "Emma (7)", "Emma No. 7").
final _numberBefore = RegExp(
  '^\\(?(?:no\\.?\\s*)?#?\\s*(\\d{1,3}[a-z]?)[.)$_between]+',
  caseSensitive: false,
);
final _numberAfter = RegExp(
  '(?:[($_between]+(?:no|num|number|jersey)\\b\\.?[(#$_between]*'
  '|[(#$_between]+)(\\d{1,3}[a-z]?)\\)?\$',
  caseSensitive: false,
);

/// "#" or "No. " before a number in a part of its own.
final _numberSign = RegExp(
  r'^(?:(?:no|num|number|jersey)\b\.?\s*)?#?\s*',
  caseSensitive: false,
);

/// "Player 1" to "Player 12" and "Guest 2" stand in for names not known
/// yet: their number is part of the name.
final _standIn = RegExp(
  r'(?:^|\s)(?:player|guest|sub|tbd)\s*#?\d+$',
  caseSensitive: false,
);

final _digit = RegExp(r'\p{Nd}', unicode: true);
final _letter = RegExp(r'\p{L}', unicode: true);

/// What follows a last name: "John Smith Jr.", though a roster may have it
/// as "Smith Jr., John" or "Smith, John Jr.".
final _suffix = RegExp(r'^(jr|sr|ii|iii|iv)\.?$', caseSensitive: false);

/// The words of a heading, "Player Name, Jersey #": a part of only these
/// is nobody's name.
const _headingWords = {
  ...{'name', 'names', 'player', 'players', 'first', 'last', 'full'},
  ...{'surname', 'roster', 'team', 'jersey', 'uniform', 'number', 'num'},
  ...{'no', '#'},
};

/// What's written where there's no number.
const _noNumber = {'tbd', 'tba', 'none', 'n/a', 'no number', 'no #'};

/// Positions, which look like a first name after "Emma, ".
const _positions = {
  ...{'gk', 'goalie', 'goalkeeper', 'keeper', 'defender', 'defense'},
  ...{'midfield', 'midfielder', 'forward', 'striker', 'winger', 'guard'},
  ...{'center', 'pitcher', 'catcher', 'shortstop', 'infield', 'outfield'},
  ...{'captain', 'coach'},
};

/// [part]'s words, to look for a heading's.
Iterable<String> _words(String part) =>
    part.toLowerCase().replaceAll(RegExp('[.():]'), '').split(' ');

/// Whether [parts] are a heading, not a player: "Name", tab, "Notes".
bool _isHeading(List<_Part> parts) =>
    parts.any((p) => _words(p.text).every(_headingWords.contains));

/// Whether the last name comes before the first, as the list's heading has
/// them ("Last Name", tab, "First Name"), or null when none says.
bool? _headingLastFirst(List<String> lines) {
  for (final line in lines) {
    final parts = _partsOf(line);
    if (!_isHeading(parts)) continue;
    int at(Set<String> words) =>
        parts.indexWhere((p) => _words(p.text).any(words.contains));
    final first = at({'first', 'given'});
    final last = at({'last', 'surname', 'family'});
    if (first >= 0 && last >= 0 && first != last) return last < first;
  }
  return null;
}

/// Whether [lines] are a numbered list: each "1." or "2)" counts up from 1,
/// and may start over, as for a second squad.
bool _isNumberedList(List<String> lines) {
  final numbers = [
    for (final line in lines)
      if (_listNumber.firstMatch(line) case final m?) int.parse(m[1]!),
  ];
  return numbers.length > 1 &&
      numbers.indexed.every(
        (n) => n.$2 == 1 || (n.$1 > 0 && n.$2 == numbers[n.$1 - 1] + 1),
      );
}

/// The parts of [line] with something in them: not a blank, or a dash, "#"
/// or "TBD" in place of a number.
List<_Part> _partsOf(String line) {
  final cells = line
      .replaceFirst(RegExp(r'^[•·*–-]\s+'), '')
      // A cell a file put quotes around: "Smith, Emma",12.
      .replaceAllMapped(
        RegExp(r'(^|[,\t])"([^"]*)"(?=$|[,\t])'),
        (m) => '${m[1]}${m[2]}',
      )
      .split('\t');
  final all = [
    for (final (column, cell) in cells.indexed)
      for (final text in cell.split(',')) (column: column, text: _tidy(text)),
  ];
  return [
    for (final (place, p) in all.indexed)
      if ((p.text.contains(_letter) || p.text.contains(_digit)) &&
          !_noNumber.contains(p.text.toLowerCase()))
        (column: p.column, place: place, text: p.text),
  ];
}

/// One line's player, or null when it isn't a name with a number or none.
/// [lastFirst] is what the list's heading says of its names.
_Line? _readLine(String line, {required bool? lastFirst}) {
  // An email isn't a name: those lines had who's linked, which comes from
  // claims now (PLAYER-3).
  if (line.contains('@')) return null;
  final parts = _partsOf(line);
  if (parts.isEmpty || _isHeading(parts)) return null;
  void put(int i, String text) =>
      parts[i] = (column: parts[i].column, place: parts[i].place, text: text);

  String? number;
  // A part of its own: "Emma Smith, 7", or "7", tab, "Emma Smith". First or
  // last, and only one of them.
  final alone = [
    for (final (i, p) in parts.indexed)
      if (_numberAlone(p.text) != null) i,
  ];
  final apart = parts.length > 1 && alone.isNotEmpty;
  if (apart) {
    if (alone.length > 1) return null;
    final at = alone.single;
    if (at != 0 && at != parts.length - 1) return null;
    // With a blank between them, the blank is the number's column, and this
    // is the next one: a grade, or an age.
    final beside = parts[at == 0 ? 1 : at - 1];
    if ((parts[at].place - beside.place).abs() > 1) return null;
    number = _numberAlone(parts.removeAt(at).text);
    // "3 Emma, 7": which one is it? "Player 3, 7" is a name with a number.
    if (parts.first.text.startsWith(_digit)) return null;
  } else {
    // Beside the name, before it or after it.
    final (first, last) = (parts.first.text, parts.last.text);
    if (_numberBefore.firstMatch(first) case final m?) {
      number = m[1];
      put(0, first.substring(m.end));
    } else if (_numberAfter.firstMatch(last) case final m?
        when !_standIn.hasMatch(last)) {
      number = m[1];
      put(parts.length - 1, last.substring(0, m.start));
    }
    // Another number is something else: a grade, a birth year, a phone.
    if (parts.any(
      (p) => p.text.contains(_digit) && !_standIn.hasMatch(p.text),
    )) {
      return null;
    }
  }

  // "John Smith, Jr." has one name in it.
  for (var i = parts.length - 1; i > 0; i--) {
    if (!_suffix.hasMatch(parts[i].text)) continue;
    put(i - 1, '${parts[i - 1].text} ${parts[i].text}');
    parts.removeAt(i);
  }
  if (parts.length > 2 ||
      parts.any((p) => !p.text.contains(_letter)) ||
      parts.skip(1).any((p) => _positions.contains(p.text.toLowerCase()))) {
    return null;
  }
  final words = [for (final p in parts) p.text.split(' ')];
  if (words.length == 2) {
    final suffixes = [
      for (final w in words)
        if (w.length > 1 && _suffix.hasMatch(w.last)) w.removeLast(),
    ];
    // Without a heading to say, the last name is before a comma, and two
    // columns are in the order they're read.
    if (lastFirst ?? (parts.first.column == parts.last.column)) {
      words.add(words.removeAt(0));
    }
    words.add(suffixes);
  }
  final name = words.expand((w) => w).join(' ');
  if (name.length > 60) return null;
  return (
    name: name,
    number: number,
    parts: switch (parts) {
      [final one] when apart && !_twoWords(one.text) => _Parts.firstName,
      [_] => _Parts.one,
      [final first, _] when !_twoWords(first.text) => _Parts.two,
      _ => _Parts.maybeTwo,
    },
  );
}

/// Whether [name] is more than one word, not counting a "Jr.".
bool _twoWords(String name) =>
    name.split(' ').where((w) => !_suffix.hasMatch(w)).length > 1;

/// The jersey number [part] is, without its "#": up to 4 characters with a
/// digit among them. Null when it's something else, such as a position.
String? _numberAlone(String part) {
  final n = part.replaceFirst(_numberSign, '');
  return n.length <= 4 && !n.contains(' ') && n.contains(_digit) ? n : null;
}
