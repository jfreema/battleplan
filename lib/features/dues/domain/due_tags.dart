import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'due_tags.freezed.dart';

// The dues tags as super admins set them for everyone (#176, owner's go
// 2026-12-07: a Dues tags section in the Super Admin Panel to edit each
// tag's label and color and the Due soon and Past due days, app-wide).
// Kept in `config/app.dueTags`, which every signed-in app already reads
// live (ADMIN-7). Anything not set is as the app ships, so an app from
// before #176, which never reads it, shows the same tags with its own words
// and colors.

/// The tag [DueShareState] is shown as (DUES-2): Unpaid, Partly paid, Paid
/// or Waived.
DueTag moneyTag(DueShareState state) => switch (state) {
  DueShareState.owes => DueTag.unpaid,
  DueShareState.partlyPaid => DueTag.partlyPaid,
  DueShareState.paid => DueTag.paid,
  DueShareState.waived => DueTag.waived,
};

/// The tag [DueDateTag] is shown as (#175): Due soon, Due today or Past
/// due.
DueTag dateTagOf(DueDateTag tag) => switch (tag) {
  DueDateTag.dueSoon => DueTag.dueSoon,
  DueDateTag.dueToday => DueTag.dueToday,
  DueDateTag.pastDue => DueTag.pastDue,
};

/// The money tags, in the order a share's sheet tells them.
const List<DueTag> dueMoneyTags = [
  DueTag.unpaid,
  DueTag.partlyPaid,
  DueTag.paid,
  DueTag.waived,
];

/// The date tags, in the order of the days.
const List<DueTag> dueDateTags = [
  DueTag.dueSoon,
  DueTag.dueToday,
  DueTag.pastDue,
];

/// What super admins changed in the dues tags (#176). The default is how
/// the app ships.
@freezed
abstract class DueTagSettings with _$DueTagSettings {
  const factory({
    /// Each tag's own words, by language ("en") and then tag, trimmed and
    /// never blank: a tag with none says the app's own word in that
    /// language. Kept by language so the words typed in English never
    /// stand in for another language's when the app has one.
    @Default(<String, Map<DueTag, String>>{})
    Map<String, Map<DueTag, String>> labels,

    /// Each tag's own color on the light schemes (owner, 2026-12-07: "would
    /// it be a bad idea to have dark and light color schemes separate to
    /// help avoid having pills disappear?", then "yes, add it"), opaque
    /// `0xFFRRGGBB`: its face, which its lettering is picked to read on.
    /// A tag with none is drawn as it ships (Paid in the scheme's green,
    /// Waived in an outline). Light or dark goes by what the pill sits on:
    /// the scheme's page, or its cards, which every scheme ships the same
    /// way round.
    @Default(<DueTag, int>{}) Map<DueTag, int> lightColors,

    /// The same on the dark schemes.
    @Default(<DueTag, int>{}) Map<DueTag, int> darkColors,

    /// Due soon from this many days before the date (0 never says it),
    /// through the day before.
    @Default(Limits.dueSoonDays) int soonDays,

    /// Past due from this many days after the date (at least 1), until
    /// it's paid or waived.
    @Default(Limits.duePastDueDays) int pastDueDays,
  }) = _DueTagSettings;

  const new _();

  /// [tag]'s own words in [language] ("en"), or null for the app's.
  String? label(DueTag tag, String language) => labels[language]?[tag];

  /// [tag]'s own color on a [dark] or light scheme, or null for the one
  /// it ships with.
  int? color(DueTag tag, {required bool dark}) =>
      (dark ? darkColors : lightColors)[tag];

  /// Nothing changed: the app's own tags.
  bool get isShipped => this == const DueTagSettings();

  /// [charge]'s date tag on [today], on these days.
  DueDateTag? dateTag(DueCharge charge, DateTime today) =>
      charge.dateTag(today, soonDays: soonDays, pastDueDays: pastDueDays);

  /// Whether a share due on [dueOn] is Past due on [today], on these days.
  bool pastDue(String dueOn, DateTime today) =>
      dueDateTag(dueOn, today, soonDays: soonDays, pastDueDays: pastDueDays) ==
      DueDateTag.pastDue;
}

/// What's wrong with dues tag settings (#176), checked before saving; the
/// server checks the same.
enum DueTagProblem {
  /// Due soon: 0 to [Limits.dueSoonDaysMax] days before.
  soonDays,

  /// Past due: 1 to [Limits.duePastDueDaysMax] days after.
  pastDueDays,
}

/// A label's words as they're kept: trimmed, with no line breaks or other
/// control characters (which the server refuses).
final RegExp dueTagLabelBad = RegExp(r'[\u0000-\u001F\u007F]');

/// The problems with [settings], none when it can be saved. Labels are
/// kept to [Limits.dueTagLabelMax] by their box, and colors by the
/// chooser.
Set<DueTagProblem> dueTagProblems(DueTagSettings settings) => {
  if (settings.soonDays < 0 || settings.soonDays > Limits.dueSoonDaysMax)
    DueTagProblem.soonDays,
  if (settings.pastDueDays < 1 ||
      settings.pastDueDays > Limits.duePastDueDaysMax)
    DueTagProblem.pastDueDays,
};

/// `config/app.dueTags` as the app reads it (#176). Whatever isn't
/// readable is left out, so it shows as the app ships: a label that's
/// blank, too long or not text, a color that isn't `#RRGGBB`, a tag or
/// language this app doesn't know, and days out of range or not a number.
/// Colors are kept under `light` and `dark`, by tag.
/// Never throws: a bad value saved by hand can't break the dues screens.
DueTagSettings dueTagsFromConfig(Object? value) {
  if (value is! Map) return const DueTagSettings();
  const shipped = DueTagSettings();
  final labels = <String, Map<DueTag, String>>{};
  if (value['labels'] case final Map<Object?, Object?> byLanguage) {
    for (final MapEntry(key: language, value: words) in byLanguage.entries) {
      if (language is! String || words is! Map) continue;
      final own = <DueTag, String>{
        for (final MapEntry(:key, :value) in words.entries)
          if (_tag(key) case final tag?)
            if (value is String)
              if (value.trim() case final text
                  when text.isNotEmpty &&
                      text.length <= Limits.dueTagLabelMax &&
                      !dueTagLabelBad.hasMatch(text))
                tag: text,
      };
      if (own.isNotEmpty) labels[language] = own;
    }
  }
  final hex = RegExp(r'^#([0-9A-Fa-f]{6})$');
  final colors = value['colors'];
  Map<DueTag, int> colorsFor(String side) => <DueTag, int>{
    if (colors is Map ? colors[side] : null
        case final Map<Object?, Object?> byTag)
      for (final MapEntry(:key, :value) in byTag.entries)
        if (_tag(key) case final tag?)
          if (value is String)
            if (hex.firstMatch(value) case final m?)
              tag: 0xFF000000 | int.parse(m[1]!, radix: 16),
  };
  int days(Object? v, int min, int max, int fallback) =>
      v is num && v == v.roundToDouble() && v >= min && v <= max
      ? v.toInt()
      : fallback;
  return DueTagSettings(
    labels: labels,
    lightColors: colorsFor('light'),
    darkColors: colorsFor('dark'),
    soonDays: days(
      value['soonDays'],
      0,
      Limits.dueSoonDaysMax,
      shipped.soonDays,
    ),
    pastDueDays: days(
      value['pastDueDays'],
      1,
      Limits.duePastDueDaysMax,
      shipped.pastDueDays,
    ),
  );
}

/// [colors] as `#RRGGBB`, by tag.
Map<String, String> _hexes(Map<DueTag, int> colors) => {
  for (final MapEntry(:key, :value) in colors.entries)
    key.value:
        '#${(value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
};

/// The tag stored under [key], or null for one this app doesn't know.
DueTag? _tag(Object? key) => key is String ? DueTag.tryParse(key) : null;

/// [settings] as the server's saveDueTags takes them (#176): labels by
/// language and tag, colors as `#RRGGBB`, and the two days.
Map<String, Object?> dueTagsToConfig(DueTagSettings settings) => {
  'labels': {
    for (final MapEntry(key: language, value: words) in settings.labels.entries)
      language: {
        for (final MapEntry(:key, :value) in words.entries)
          key.value: value.trim(),
      },
  },
  'colors': {
    'light': _hexes(settings.lightColors),
    'dark': _hexes(settings.darkColors),
  },
  'soonDays': settings.soonDays,
  'pastDueDays': settings.pastDueDays,
};
