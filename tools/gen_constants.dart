// Generates the Dart and TypeScript copies of shared/constants.json, the
// words in shared/strong_language.json, and chat search's letters and
// skipped words in shared/search_words.json (SPEC ENG-8, SAFE-7, CHAT-20),
// so the app and Functions can't drift.
//
//   dart run tools/gen_constants.dart          # write both files
//   dart run tools/gen_constants.dart --check  # exit 1 if either is stale (CI)
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

const _source = 'shared/constants.json';
const _languageSource = 'shared/strong_language.json';
const _searchSource = 'shared/search_words.json';
const _dartOut = 'lib/core/constants.g.dart';
const _tsOut = 'functions/src/shared/constants.ts';
const _header =
    'GENERATED from shared/constants.json by tools/gen_constants.dart. '
    'Do not edit.';

void main(List<String> args) {
  final check = args.contains('--check');
  final json =
      jsonDecode(File(_source).readAsStringSync()) as Map<String, dynamic>;
  // The language filter's words (SAFE-7) live in their own file.
  final language = jsonDecode(
    File(_languageSource).readAsStringSync(),
  ) as Map<String, dynamic>;
  json['strongLanguage'] = language['words'];
  // Chat search's letters and skipped words (CHAT-20) too.
  final search = jsonDecode(
    File(_searchSource).readAsStringSync(),
  ) as Map<String, dynamic>;
  json['searchFolds'] = search['folds'];
  json['searchStopWords'] = search['stopWords'];
  final outputs = {_dartOut: _formatDart(_dart(json)), _tsOut: _ts(json)};

  var stale = false;
  outputs.forEach((path, content) {
    final file = File(path);
    final current = file.existsSync() ? file.readAsStringSync() : null;
    if (current == content) return;
    if (check) {
      print('$path is out of date. Run: dart run tools/gen_constants.dart');
      stale = true;
    } else {
      file
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
      print('Wrote $path');
    }
  });
  if (stale) exit(1);
}

/// Formats generated Dart the way `dart format` would, so CI's format check
/// and `--check` agree.
String _formatDart(String source) {
  final dir = Directory.systemTemp.createTempSync('gen_constants');
  try {
    final file = File('${dir.path}/constants.g.dart')
      ..writeAsStringSync(source);
    final result = Process.runSync('dart', ['format', file.path]);
    if (result.exitCode != 0) {
      throw StateError('dart format failed: ${result.stderr}');
    }
    return file.readAsStringSync();
  } finally {
    dir.deleteSync(recursive: true);
  }
}

String _pascal(String s) => s[0].toUpperCase() + s.substring(1);

String _camel(String s) {
  final parts = s.split('_');
  return parts.first +
      parts.skip(1).map((p) => p.isEmpty ? '' : _pascal(p)).join();
}

String _dart(Map<String, dynamic> json) {
  final b = StringBuffer()
    ..writeln('// $_header')
    ..writeln(
      '// ignore_for_file: public_member_api_docs, constant_identifier_names',
    )
    ..writeln()
    ..writeln("const String idSeparator = '${json['idSeparator']}';")
    ..writeln(
      "const String inviteCodeAlphabet = '${json['inviteCodeAlphabet']}';",
    )
    ..writeln()
    ..writeln('/// Firestore collection names.')
    ..writeln('abstract final class Collections {');
  (json['collections'] as Map<String, dynamic>).forEach((k, v) {
    b.writeln("  static const String $k = '$v';");
  });
  b
    ..writeln('}')
    ..writeln()
    ..writeln('/// Limits shared with the server and security rules.')
    ..writeln('abstract final class Limits {');
  (json['limits'] as Map<String, dynamic>).forEach((k, v) {
    b.writeln('  static const int $k = $v;');
  });
  b
    ..writeln('}')
    ..writeln()
    ..writeln('/// The team colors (TEAM-1), as ARGB.')
    ..writeln('const List<int> teamColorValues = [');
  for (final hex in (json['teamColors'] as List).cast<String>()) {
    b.writeln('  0xFF${hex.substring(1).toUpperCase()},');
  }
  b
    ..writeln('];')
    ..writeln()
    ..writeln(
      '/// Team colors taken out of the palette, as ARGB, each with the one it',
    )
    ..writeln('/// shows as now (TEAM-5).')
    ..writeln('const Map<int, int> retiredTeamColorValues = {');
  (json['retiredTeamColors'] as Map<String, dynamic>).forEach((old, now) {
    b.writeln(
      '  0xFF${old.substring(1).toUpperCase()}: '
      '0xFF${(now as String).substring(1).toUpperCase()},',
    );
  });
  b
    ..writeln('};')
    ..writeln()
    ..writeln(
      '/// The reminder times an event can have, in minutes before (SCHED-3).',
    )
    ..writeln(
      'const List<int> reminderOffsetsMinutes = '
      '[${(json['reminderOffsetsMinutes'] as List).join(', ')}];',
    )
    ..writeln()
    ..writeln(
      "/// How close to an event's start a player's Can't go tells the "
      "team's coaches and admins (#197), in hours, as a team's admins pick "
      'it: 0 is any time before the start.',
    )
    ..writeln(
      'const List<int> notGoingAlertHourChoices = '
      '[${(json['notGoingAlertHours'] as List).join(', ')}];',
    )
    ..writeln()
    ..writeln(
      '/// How many days before an event Pester mode starts its daily '
      "reminders (#202), as a team's admins pick it.",
    )
    ..writeln(
      'const List<int> pesterDayChoices = '
      '[${(json['pesterDays'] as List).join(', ')}];',
    )
    ..writeln()
    ..writeln(
      '/// How many hours before an event Pester mode starts its hourly '
      "pushes and emails (#202, #207: up to 24), as a team's admins pick it.",
    )
    ..writeln(
      'const List<int> pesterHourChoices = '
      '[${(json['pesterHours'] as List).join(', ')}];',
    )
    ..writeln()
    ..writeln(
      '/// The photo types the app uploads and the rules take (#131): no SVG, '
      'which can carry its own script.',
    )
    ..writeln(
      'const List<String> photoContentTypes = '
      "[${(json['photoContentTypes'] as List).map((t) => "'$t'").join(', ')}];",
    );

  (json['enums'] as Map<String, dynamic>).forEach((name, values) {
    final type = _pascal(name);
    b
      ..writeln()
      ..writeln('enum $type {');
    for (final v in (values as List).cast<String>()) {
      b.writeln("  ${_camel(v)}('$v'),");
    }
    b
      ..writeln('  ;')
      ..writeln()
      ..writeln('  const $type(this.value);')
      ..writeln()
      ..writeln('  /// The string stored in Firestore.')
      ..writeln('  final String value;')
      ..writeln()
      ..writeln('  static $type? tryParse(String? value) {')
      ..writeln('    for (final e in values) {')
      ..writeln('      if (e.value == value) return e;')
      ..writeln('    }')
      ..writeln('    return null;')
      ..writeln('  }')
      ..writeln('}');
  });
  _dartNotifyKinds(b, json);
  _dartCampSeeThrough(b, json);
  _dartCampThemeKeys(b, json);
  _dartSpecialSchemes(b, json);
  b
    ..writeln()
    ..writeln(
      "/// The words a team's language filter masks (SAFE-7), from "
      'shared/strong_language.json.',
    )
    ..writeln('const List<String> strongLanguage = [');
  for (final w in (json['strongLanguage'] as List).cast<String>()) {
    b.writeln("  '$w',");
  }
  b
    ..writeln('];')
    ..writeln()
    ..writeln(
      '/// The letters chat search reads as plain ones (CHAT-20), from '
      'shared/search_words.json.',
    )
    ..writeln('const Map<String, String> searchFolds = {');
  (json['searchFolds'] as Map<String, dynamic>).forEach((k, v) {
    b.writeln("  '$k': '$v',");
  });
  b
    ..writeln('};')
    ..writeln()
    ..writeln(
      '/// The words chat search skips (CHAT-20), from '
      'shared/search_words.json.',
    )
    ..writeln('const Set<String> searchStopWords = {');
  for (final w in (json['searchStopWords'] as List).cast<String>()) {
    b.writeln("  '$w',");
  }
  b.writeln('};');
  return b.toString();
}

/// The theme editor's see-through colors (#135), each with what shows
/// through it, in the order they're worked out.
void _dartCampSeeThrough(StringBuffer b, Map<String, dynamic> json) {
  final over =
      (json['campSeeThrough'] as Map<String, dynamic>?)?['over']
          as Map<String, dynamic>?;
  if (over == null) return;
  b
    ..writeln()
    ..writeln(
      "/// The theme editor's see-through colors (#135), each with what "
      'shows through it, in the order they are worked out.',
    )
    ..writeln('const Map<String, String> campSeeThroughOver = {');
  over.forEach((color, under) => b.writeln("  '$color': '$under',"));
  b.writeln('};');
}

/// Where `config/app.campThemes` keeps a scheme's theme editor changes when
/// that isn't under its stored value (#151: Noir and Nightfall, in Black's
/// and Graphite's stored values), for the app, which reads them.
void _dartCampThemeKeys(StringBuffer b, Map<String, dynamic> json) {
  final keys =
      (json['campThemeKeys'] as Map<String, dynamic>?)?['keys']
          as Map<String, dynamic>?;
  if (keys == null) return;
  b
    ..writeln()
    ..writeln(
      "/// Where config/app.campThemes keeps a scheme's theme editor changes "
      'when that is not under its stored value (#151), by stored value.',
    )
    ..writeln('const Map<String, String> campThemeKeys = {');
  keys.forEach((scheme, key) => b.writeln("  '$scheme': '$key',"));
  b.writeln('};');
}

/// The special edition color schemes (#200), for the app: the ones a super
/// admin turns on for a team, which no picker offers.
void _dartSpecialSchemes(StringBuffer b, Map<String, dynamic> json) {
  final special = json['specialSchemes'] as Map<String, dynamic>?;
  if (special == null) return;
  final schemes = (special['schemes'] as List)
      .cast<String>()
      .map((s) => 'TeamScheme.${_camel(s)}')
      .join(', ');
  b
    ..writeln()
    ..writeln(
      '/// The special edition color schemes (#200): a super admin turns one '
      'on for a team for a while, and no picker offers them.',
    )
    ..writeln('const List<TeamScheme> specialEditionSchemes = [$schemes];');
}

/// The special edition color schemes (#200), for the server, which takes
/// one only from a super admin turning it on for a team.
void _tsSpecialSchemes(StringBuffer b, Map<String, dynamic> json) {
  final special = json['specialSchemes'] as Map<String, dynamic>?;
  if (special == null) return;
  final schemes = (special['schemes'] as List)
      .cast<String>()
      .map((s) => "'$s'")
      .join(', ');
  b
    ..writeln()
    ..writeln(
      '/** The special edition color schemes (#200): a super admin turns one on for a team for a while. Never a pick or a default. */',
    )
    ..writeln('export const specialSchemeValues = [$schemes] as const;')
    ..writeln(
      'export type SpecialScheme = (typeof specialSchemeValues)[number];',
    );
}

/// The notification kind table (NOTIF-2) as a Dart map.
void _dartNotifyKinds(StringBuffer b, Map<String, dynamic> json) {
  final kinds = json['notifyKinds'] as Map<String, dynamic>?;
  if (kinds == null) return;
  b
    ..writeln()
    ..writeln('/// How a notification kind behaves (NOTIF-2).')
    ..writeln('class NotifyKindInfo {')
    ..writeln('  const NotifyKindInfo({')
    ..writeln('    required this.important,')
    ..writeln('    required this.pref,')
    ..writeln('    required this.center,')
    ..writeln('    required this.channel,')
    ..writeln('  });')
    ..writeln()
    ..writeln("  /// Pushes even at a team's \"Important only\" level.")
    ..writeln('  final bool important;')
    ..writeln()
    ..writeln('  /// The global switch that turns it off, if any (NOTIF-4).')
    ..writeln('  final NotificationPref? pref;')
    ..writeln()
    ..writeln('  /// Listed in the notification center (NOTIF-11).')
    ..writeln('  final bool center;')
    ..writeln('  final NotifyChannel channel;')
    ..writeln('}')
    ..writeln()
    ..writeln('const Map<NotifyKind, NotifyKindInfo> notifyKindInfo = {');
  kinds.forEach((name, v) {
    final info = v as Map<String, dynamic>;
    final pref = info['pref'] == null
        ? 'null'
        : 'NotificationPref.${_camel(info['pref'] as String)}';
    final kind = 'NotifyKind.${_camel(name)}';
    final channel = 'NotifyChannel.${_camel(info['channel'] as String)}';
    b.writeln(
      '  $kind: NotifyKindInfo(important: ${info['important']}, '
      'pref: $pref, center: ${info['center']}, channel: $channel),',
    );
  });
  b.writeln('};');
}

/// The Boot Camp Mix schemes whose own header is plain (#117), for the theme
/// editor's server check. The app reads `CandyTouches.plainHeader`, which a
/// test checks against this.
void _tsCampPlainHeaders(StringBuffer b, Map<String, dynamic> json) {
  final plain = json['campPlainHeaders'] as Map<String, dynamic>?;
  if (plain == null) return;
  final schemes = (plain['schemes'] as List)
      .cast<String>()
      .map((s) => "'$s'")
      .join(', ');
  b
    ..writeln()
    ..writeln(
      "/** The Boot Camp Mix schemes whose own header has no camouflage, the page's color under its dots (#117): their header lettering is checked against the page too. */",
    )
    ..writeln(
      'export const PLAIN_HEADER_SCHEMES: readonly string[] = [$schemes];',
    );
}

/// Where `config/app.campThemes` keeps a scheme's theme editor changes when
/// that isn't under its stored value (#151), for the server, which writes
/// them.
void _tsCampThemeKeys(StringBuffer b, Map<String, dynamic> json) {
  final keys =
      (json['campThemeKeys'] as Map<String, dynamic>?)?['keys']
          as Map<String, dynamic>?;
  if (keys == null) return;
  b
    ..writeln()
    ..writeln(
      "/** Where config/app.campThemes keeps a scheme's theme editor changes when that isn't under its stored value (#151), by stored value. */",
    )
    ..writeln(
      'export const CAMP_THEME_KEYS: Readonly<Record<string, string>> = {',
    );
  keys.forEach((scheme, key) => b.writeln("  $scheme: '$key',"));
  b.writeln('};');
}

/// Each Boot Camp Mix scheme's colors the theme editor can change, as they
/// ship (#88), for its server check. The app reads its own `CampPalette`,
/// which a test checks against this.
void _tsCampPalettes(StringBuffer b, Map<String, dynamic> json) {
  final palettes = json['campPalettes'] as Map<String, dynamic>?;
  if (palettes == null) return;
  b
    ..writeln()
    ..writeln(
      "/** Each Boot Camp Mix scheme's colors as they ship, by campColor, as '#RRGGBB' (#88): the theme editor's server check. */",
    )
    ..writeln(
      'export const CAMP_PALETTES: Readonly<Record<string, Readonly<Record<CampColor, string>>>> = {',
    );
  palettes.forEach((scheme, v) {
    if (scheme.startsWith(r'$')) return;
    final colors = (v as Map<String, dynamic>).entries
        .map((e) => "${e.key}: '${e.value}'")
        .join(', ');
    b.writeln('  $scheme: { $colors },');
  });
  b.writeln('};');
}

String _ts(Map<String, dynamic> json) {
  final b = StringBuffer()
    ..writeln('// $_header')
    ..writeln()
    ..writeln("export const ID_SEPARATOR = '${json['idSeparator']}';")
    ..writeln(
      "export const INVITE_CODE_ALPHABET = '${json['inviteCodeAlphabet']}';",
    )
    ..writeln()
    ..writeln('export const Collections = {');
  (json['collections'] as Map<String, dynamic>).forEach((k, v) {
    b.writeln("  $k: '$v',");
  });
  b
    ..writeln('} as const;')
    ..writeln()
    ..writeln('export const Limits = {');
  (json['limits'] as Map<String, dynamic>).forEach((k, v) {
    b.writeln('  $k: $v,');
  });
  b
    ..writeln('} as const;')
    ..writeln()
    ..writeln('export const TEAM_COLORS = [');
  for (final hex in (json['teamColors'] as List).cast<String>()) {
    b.writeln("  '$hex',");
  }
  b
    ..writeln('] as const;')
    ..writeln()
    ..writeln(
      '/** Team colors taken out of the palette, each with the one it shows as '
      'now (TEAM-5). Never written; firestore.rules still accepts them. */',
    )
    ..writeln('export const RETIRED_TEAM_COLORS = {');
  (json['retiredTeamColors'] as Map<String, dynamic>).forEach((old, now) {
    b.writeln("  '$old': '$now',");
  });
  b
    ..writeln('} as const;')
    ..writeln()
    ..writeln(
      'export const REMINDER_OFFSETS_MINUTES = '
      '[${(json['reminderOffsetsMinutes'] as List).join(', ')}] as const;',
    )
    ..writeln()
    ..writeln(
      "/** How close to an event's start a player's Can't go tells the team's coaches and admins (#197), in hours, as a team's admins pick it: 0 is any time before the start. */",
    )
    ..writeln(
      'export const NOT_GOING_ALERT_HOURS = '
      '[${(json['notGoingAlertHours'] as List).join(', ')}] as const;',
    )
    ..writeln()
    ..writeln(
      "/** How many days before an event Pester mode starts its daily reminders (#202), as a team's admins pick it. */",
    )
    ..writeln(
      'export const PESTER_DAYS = '
      '[${(json['pesterDays'] as List).join(', ')}] as const;',
    )
    ..writeln()
    ..writeln(
      "/** How many hours before an event Pester mode starts its hourly pushes and emails (#202, #207: up to 24), as a team's admins pick it. */",
    )
    ..writeln(
      'export const PESTER_HOURS = '
      '[${(json['pesterHours'] as List).join(', ')}] as const;',
    )
    ..writeln()
    ..writeln(
      '/** The photo types the app uploads and the rules take (#131): no SVG, which can carry its own script. */',
    )
    ..writeln(
      'export const PHOTO_CONTENT_TYPES = '
      "[${(json['photoContentTypes'] as List).map((t) => "'$t'").join(', ')}] as const;",
    );
  (json['enums'] as Map<String, dynamic>).forEach((name, values) {
    final list = (values as List).cast<String>();
    b
      ..writeln()
      ..writeln(
        'export const ${name}Values = [${list.map((v) => "'$v'").join(', ')}] as const;',
      )
      ..writeln(
        'export type ${_pascal(name)} = (typeof ${name}Values)[number];',
      );
  });
  _tsCampPalettes(b, json);
  _tsCampPlainHeaders(b, json);
  _tsSpecialSchemes(b, json);
  _tsCampThemeKeys(b, json);
  final over =
      (json['campSeeThrough'] as Map<String, dynamic>?)?['over']
          as Map<String, dynamic>?;
  if (over != null) {
    b
      ..writeln()
      ..writeln(
        "/** The theme editor's see-through colors (#135), each with what shows through it, in the order they're worked out. */",
      )
      ..writeln(
        'export const CAMP_SEE_THROUGH_OVER: Readonly<Record<string, CampColor>> = {',
      );
    over.forEach((color, under) => b.writeln("  $color: '$under',"));
    b.writeln('};');
  }
  final kinds = json['notifyKinds'] as Map<String, dynamic>?;
  if (kinds != null) {
    b
      ..writeln()
      ..writeln(
        '/** How each notification kind behaves (NOTIF-2): pushes at "Important only", its global switch, center, channel. */',
      )
      ..writeln('export const NOTIFY_KINDS = {');
    kinds.forEach((name, v) {
      final info = v as Map<String, dynamic>;
      final pref = info['pref'] == null ? 'null' : "'${info['pref']}'";
      b.writeln(
        "  $name: { important: ${info['important']}, "
        'pref: $pref as NotificationPref | null, '
        "center: ${info['center']}, "
        "channel: '${info['channel']}' as NotifyChannel },",
      );
    });
    b.writeln('} as const;');
  }
  b
    ..writeln()
    ..writeln(
      "/** The words a team's language filter masks (SAFE-7), from shared/strong_language.json. */",
    )
    ..writeln('export const STRONG_LANGUAGE: readonly string[] = [');
  for (final w in (json['strongLanguage'] as List).cast<String>()) {
    b.writeln("  '$w',");
  }
  b
    ..writeln('];')
    ..writeln()
    ..writeln(
      '/** The letters chat search reads as plain ones (CHAT-20), from shared/search_words.json. */',
    )
    ..writeln(
      'export const SEARCH_FOLDS: Readonly<Record<string, string>> = {',
    );
  (json['searchFolds'] as Map<String, dynamic>).forEach((k, v) {
    b.writeln("  '$k': '$v',");
  });
  b
    ..writeln('};')
    ..writeln()
    ..writeln(
      '/** The words chat search skips (CHAT-20), from shared/search_words.json. */',
    )
    ..writeln(
      'export const SEARCH_STOP_WORDS: ReadonlySet<string> = new Set([',
    );
  for (final w in (json['searchStopWords'] as List).cast<String>()) {
    b.writeln("  '$w',");
  }
  b.writeln(']);');
  return b.toString();
}
