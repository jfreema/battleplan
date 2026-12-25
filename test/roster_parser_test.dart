import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/domain/roster_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('one player per line: a name, and a number if there is one', () {
    final r = parsePastedRoster(
      'Emma Rodriguez, 7\n'
      '\n'
      'Arjun Shah\t#12\n'
      'Mia Chen,\n'
      '  Noah Kim , # 4  ',
    );
    expect(r.players, const [
      NewPlayer(name: 'Emma Rodriguez', jerseyNumber: '7'),
      NewPlayer(name: 'Arjun Shah', jerseyNumber: '12'),
      NewPlayer(name: 'Mia Chen'),
      NewPlayer(name: 'Noah Kim', jerseyNumber: '4'),
    ]);
    expect(r.problems, isEmpty);
    // Blank lines don't count.
    expect(r.lines, 4);
  });

  test('lines it cannot read, and repeated names, are listed (PLAYER-1)', () {
    final r = parsePastedRoster(
      // The old "player, guardian, email" lines: who's linked comes from
      // claims now (PLAYER-3).
      'Emma Rodriguez, Maria Rodriguez, maria@example.com\n'
      'Jared Freeman, jared@example.com\n'
      ', 9\n'
      '${'x' * 61}\n'
      'Arjun Shah, 12\n'
      'arjun shah, 13',
    );
    expect(r.players, const [
      NewPlayer(name: 'Arjun Shah', jerseyNumber: '12'),
    ]);
    expect(r.problems, [
      'Emma Rodriguez, Maria Rodriguez, maria@example.com',
      'Jared Freeman, jared@example.com',
      ', 9',
      'x' * 61,
      'arjun shah, 13',
    ]);
    expect(r.lines, 6);
  });

  /// Each player [text] is read as, "Name #number" or "Name", then what
  /// couldn't be.
  List<List<String>> read(String text) {
    final r = parsePastedRoster(text);
    return [
      [
        for (final p in r.players)
          [p.name, if (p.jerseyNumber case final n?) '#$n'].join(' '),
      ],
      r.problems,
    ];
  }

  test('the ways a roster writes one player (#236)', () {
    for (final (line, player) in [
      // The number after a comma or tab, or before one.
      ('Emma Smith, 12', 'Emma Smith #12'),
      ('Emma Smith\t#12', 'Emma Smith #12'),
      ('12, Emma Smith', 'Emma Smith #12'),
      ('12\tEmma Smith', 'Emma Smith #12'),
      ('#12\tEmma\tSmith', 'Emma Smith #12'),
      ('Emma Smith, 7A', 'Emma Smith #7A'),
      ('Emma Smith, 00', 'Emma Smith #00'),
      // Beside the name.
      ('12 Emma Smith', 'Emma Smith #12'),
      ('#12 Emma Smith', 'Emma Smith #12'),
      ('# 12 Emma Smith', 'Emma Smith #12'),
      ('(12) Emma Smith', 'Emma Smith #12'),
      ('12 - Emma Smith', 'Emma Smith #12'),
      ('12. Emma Smith', 'Emma Smith #12'),
      ('7a Emma Smith', 'Emma Smith #7a'),
      ('Emma Smith 12', 'Emma Smith #12'),
      ('Emma Smith #12', 'Emma Smith #12'),
      ('Emma Smith (12)', 'Emma Smith #12'),
      ('Emma Smith (#12)', 'Emma Smith #12'),
      ('Emma Smith - 12', 'Emma Smith #12'),
      ('Emma Smith-Jones 12', 'Emma Smith-Jones #12'),
      // Whatever sets it apart goes with it, not with the name.
      ('Emma Smith — 12', 'Emma Smith #12'),
      ('12 — Emma Smith', 'Emma Smith #12'),
      ('Emma Smith | 12', 'Emma Smith #12'),
      ('Emma Smith No. 12', 'Emma Smith #12'),
      ('Emma Smith, No. 12', 'Emma Smith #12'),
      ('No. 12 Emma Smith', 'Emma Smith #12'),
      ('Bruno 12', 'Bruno #12'),
      // The last name first, wherever the number is.
      ('Smith, Emma', 'Emma Smith'),
      ('Smith,Emma', 'Emma Smith'),
      ('Smith, Emma Rose', 'Emma Rose Smith'),
      ('Smith, Emma, 12', 'Emma Smith #12'),
      ('12, Smith, Emma', 'Emma Smith #12'),
      ('Smith, Emma\t12', 'Emma Smith #12'),
      ('12 Smith, Emma', 'Emma Smith #12'),
      ('Smith, Emma 12', 'Emma Smith #12'),
      ('Smith, Emma #12', 'Emma Smith #12'),
      // A column for each name, in their order.
      ('Emma\tSmith', 'Emma Smith'),
      ('Emma\tSmith\t12', 'Emma Smith #12'),
      // A suffix stays last, and isn't a name of its own.
      ('John Smith Jr. 4', 'John Smith Jr. #4'),
      ('John Smith, Jr.', 'John Smith Jr.'),
      ('Smith Jr., John', 'John Smith Jr.'),
      ('Smith, John Jr., 4', 'John Smith Jr. #4'),
      ('Smith, John, III', 'John Smith III'),
      // No number, however it's left out.
      ('Emma Smith', 'Emma Smith'),
      ('Emma', 'Emma'),
      ('Emma Smith,', 'Emma Smith'),
      ('Emma Smith\t\t', 'Emma Smith'),
      ('Emma Smith, #', 'Emma Smith'),
      ('Emma Smith, -', 'Emma Smith'),
      ('Emma Smith, TBD', 'Emma Smith'),
      ('Emma, no number', 'Emma'),
      // Tidied, as it's saved.
      ('  Emma   Smith ,  12 ', 'Emma Smith #12'),
      ('• Emma Smith', 'Emma Smith'),
      ('- Emma Smith 12', 'Emma Smith #12'),
      // Names in other letters, and with marks in them.
      ('José Núñez 9', 'José Núñez #9'),
      ('9 Αλέξης', 'Αλέξης #9'),
      ("D'Angelo O’Brien, 3", "D'Angelo O’Brien #3"),
      ('J.R. Smith', 'J.R. Smith'),
      ('山田太郎, ７', '山田太郎 #７'),
      // Quotes a file put around a cell, and a nickname's.
      ('"Smith, Emma",12', 'Emma Smith #12'),
      ('"Emma Smith","12"', 'Emma Smith #12'),
      ('Emma "Em" Smith, 12', 'Emma "Em" Smith #12'),
      // Stand-ins for names not known yet.
      ('Player 12', 'Player 12'),
      ('Player 12, 4', 'Player 12 #4'),
      ('Player #12', 'Player #12'),
      ('New Player 2', 'New Player 2'),
      ('Guest 2', 'Guest 2'),
    ]) {
      expect(read(line), [
        [player],
        <String>[],
      ], reason: line);
    }
  });

  test('what might not be a player is left for the coach to see (#236)', () {
    for (final line in [
      // Words where the number goes used to be saved as the number.
      'Emma Smith, GK',
      'Emma Smith, Goalie',
      'Emma Smith\tGK',
      'Emma Smith, 12, GK',
      'Emma Smith, GK, 12',
      'Emma, Goalie',
      'Emma\tGK',
      // The number is blank, so what's after it is a grade or an age.
      'Emma Smith\t\t5',
      'Emma\tSmith\t\t10',
      'Emma Smith,,5',
      'Emma Smith\t-\t5',
      // A guardian's name, a phone, an email.
      'Emma Smith, Maria Smith',
      'Emma Smith\tMaria Smith',
      'Emma Smith, 12, Maria Smith',
      'Emma Smith, 555-123-4567',
      'Emma Smith 555-1234',
      'emma@example.com',
      // Two numbers, or one that isn't a jersey's.
      '3 Emma Smith 12',
      '3 Emma Smith, 12',
      '3\tEmma Smith\t12',
      'Emma Smith 2014',
      'Emma Smith 5th',
      'Emma Smith, 12345',
      // Nobody.
      '12',
      '#12',
      ',',
      '---',
      'Name, Number',
      'Player Name\tJersey #',
      'First\tLast\tNo.',
      '"Name","Number"',
      '#\tName\tNotes',
      'Athlete\tJersey',
      'Name\tPosition',
      'Surname, First Name',
      'Roster',
    ]) {
      expect(read(line), [
        <String>[],
        [line],
      ], reason: line);
    }
  });

  test('a list numbered from 1 has no jersey numbers in its counting '
      '(#236)', () {
    expect(read('1. Emma Smith\n2. Mia Chen, 12\n3. Noah Kim 4'), [
      ['Emma Smith', 'Mia Chen #12', 'Noah Kim #4'],
      <String>[],
    ]);
    expect(read('Tigers\n1) Emma Smith\n2) Mia Chen'), [
      ['Tigers', 'Emma Smith', 'Mia Chen'],
      <String>[],
    ]);
    // With no space after the dot, and starting over for another squad.
    expect(read('1.Emma Smith\n2.Mia Chen\n1.Noah Kim\n2.Ava Lee'), [
      ['Emma Smith', 'Mia Chen', 'Noah Kim', 'Ava Lee'],
      <String>[],
    ]);
    // One that skips about is jersey numbers.
    expect(read('4. Emma Smith\n12. Mia Chen'), [
      ['Emma Smith #4', 'Mia Chen #12'],
      <String>[],
    ]);
  });

  test('a last name of two words, where the list is last name first '
      '(#236)', () {
    expect(read('Smith, Emma\nVan Dyke, Mia, 4\nLee, Bo'), [
      ['Emma Smith', 'Mia Van Dyke #4', 'Bo Lee'],
      <String>[],
    ]);
    // Not where most of them look like something else.
    expect(read('Lee, Emma\nMia Chen, Goalie\nAva Park, Forward'), [
      ['Emma Lee'],
      ['Mia Chen, Goalie', 'Ava Park, Forward'],
    ]);
  });

  test('a heading says which name is first (#236)', () {
    for (final (text, players) in [
      ('Last Name\tFirst Name\tNumber\nSmith\tEmma\t12', ['Emma Smith #12']),
      ('#\tLast\tFirst\n12\tSmith\tEmma', ['Emma Smith #12']),
      ('First Name,Last Name,Jersey\nEmma,Smith,12', ['Emma Smith #12']),
      ('First\tLast\nMary Kate\tOlsen', ['Mary Kate Olsen']),
      ('Last, First\nVan Dyke, Mia', ['Mia Van Dyke']),
      ('Name\tNumber\nEmma Smith\t12', ['Emma Smith #12']),
    ]) {
      expect(read(text), [
        players,
        [text.split('\n').first],
      ], reason: text);
    }
  });

  test('in a list of first names, what follows a comma is no name (#236)', () {
    expect(read('Emma, 7\nMia, 12\nNoah, left foot\nAva, TBD'), [
      ['Emma #7', 'Mia #12', 'Ava'],
      ['Noah, left foot'],
    ]);
  });

  test("a name twice in the list, however it's written (#236)", () {
    expect(read("Emma O'Brien, 7\nO’Brien,  emma\n7 EMMA O'BRIEN"), [
      ["Emma O'Brien #7"],
      ['O’Brien,  emma', "7 EMMA O'BRIEN"],
    ]);
    expect(rosterNameKey(' Emma  O’Brien '), "emma o'brien");
    expect(rosterNameKey('Emma Brien'), isNot(rosterNameKey('Emma Briena')));
  });

  test('a member is one player at most, counting what waits (PLAYER-3)', () {
    const me = UserId('jared');
    const g = GroupId('g');
    expect(canStillBeAPlayer(me), isTrue);
    // A guardian link, a declined claim, or someone else's don't count.
    expect(
      canStillBeAPlayer(
        me,
        links: const [
          GuardianLink(playerId: PlayerId('a'), groupId: g, uid: me),
          GuardianLink(
            playerId: PlayerId('b'),
            groupId: g,
            uid: UserId('ann'),
            relation: PlayerRelation.self,
          ),
        ],
        requests: const [
          GuardianRequest(
            playerId: PlayerId('c'),
            groupId: g,
            uid: me,
            status: GuardianRequestStatus.declined,
            relation: PlayerRelation.self,
          ),
          GuardianRequest(
            playerId: PlayerId('d'),
            groupId: g,
            uid: me,
            status: GuardianRequestStatus.pending,
          ),
        ],
        pendingPlayers: const [
          Player(
            id: PlayerId('e'),
            groupId: g,
            displayName: 'Kid',
            status: PlayerStatus.pending,
            proposedBy: 'jared',
            proposedRelation: PlayerRelation.guardian,
          ),
        ],
      ),
      isTrue,
    );
    expect(
      canStillBeAPlayer(
        me,
        links: const [
          GuardianLink(
            playerId: PlayerId('a'),
            groupId: g,
            uid: me,
            relation: PlayerRelation.self,
          ),
        ],
      ),
      isFalse,
    );
    expect(
      canStillBeAPlayer(
        me,
        requests: const [
          GuardianRequest(
            playerId: PlayerId('c'),
            groupId: g,
            uid: me,
            status: GuardianRequestStatus.pending,
            relation: PlayerRelation.self,
          ),
        ],
      ),
      isFalse,
    );
    expect(
      canStillBeAPlayer(
        me,
        pendingPlayers: const [
          Player(
            id: PlayerId('e'),
            groupId: g,
            displayName: 'Jared',
            status: PlayerStatus.pending,
            proposedBy: 'jared',
            proposedRelation: PlayerRelation.self,
          ),
        ],
      ),
      isFalse,
    );
  });
}
