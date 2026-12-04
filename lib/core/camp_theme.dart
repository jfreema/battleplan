import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/theme_override.dart';
import 'package:freezed_annotation/freezed_annotation.dart' show immutable;

/// A Boot Camp Mix scheme's colors as a super admin set them in the theme
/// editor (#88, owner's request 2026-11-22: "can you put the theme editor
/// back in? only available to super admins, of course."): each a
/// `CampPalette` token by name, as opaque ARGB. Only what's set is here;
/// the rest stays as the scheme ships. Pure Dart, so domain code can hold
/// it.
typedef CampColors = Map<CampColor, int>;

/// How solid each of a scheme's see-through colors is (#135): percent, from
/// [Limits.campOpacityMinPercent] to 99, by token, only those in
/// `campSeeThroughOver`; a token not here is solid, as every scheme ships.
typedef CampOpacity = Map<CampColor, int>;

/// Whether [color] can be made see-through in the theme editor (#135):
/// cards, rows and the camouflage's blotches, never text, icons or the
/// page.
bool canSeeThrough(CampColor color) =>
    campSeeThroughOver.containsKey(color.value);

/// A Boot Camp Mix scheme as the theme editor changed it: its [colors]
/// (#88), its [header] background (#91, owner's request 2026-11-23:
/// "Add a few alternate backgrounds for the headers [in] the theme editor
/// that allows further customization to themes"), the camouflage unless
/// set, and whether its headers have the candy [sprinkles] (#98's, on
/// unless turned off; owner's question 2026-11-24: "WHy are there
/// sprinkles on the navy steel theme? how do i get rid of that? or add it
/// if i want it back?"), and the colors it made see-through ([opacity],
/// #135, owner's go 2026-11-30: "Do #135").
@immutable
final class CampTheme {
  const new({
    this.colors = const {},
    this.header = HeaderStyle.camo,
    this.sprinkles = true,
    this.opacity = const {},
  });

  final CampColors colors;
  final HeaderStyle header;

  /// Whether the headers are strewn with candy sprinkles, as the schemes
  /// that have them ship. Noir and Nightfall never have them, whatever is
  /// here (#151, `CandyTouches.noSprinkles`).
  final bool sprinkles;

  /// The see-through colors (#135); empty, every color solid, as every
  /// scheme ships.
  final CampOpacity opacity;

  /// Whether it changes nothing: the scheme as it ships.
  bool get isEmpty =>
      colors.isEmpty &&
      header == HeaderStyle.camo &&
      sprinkles &&
      opacity.isEmpty;

  CampTheme copyWith({
    CampColors? colors,
    HeaderStyle? header,
    bool? sprinkles,
    CampOpacity? opacity,
  }) => CampTheme(
    colors: colors ?? this.colors,
    header: header ?? this.header,
    sprinkles: sprinkles ?? this.sprinkles,
    opacity: opacity ?? this.opacity,
  );

  @override
  bool operator ==(Object other) =>
      other is CampTheme &&
      other.header == header &&
      other.sprinkles == sprinkles &&
      campColorsEqual(other.colors, colors) &&
      campColorsEqual(other.opacity, opacity);

  @override
  int get hashCode => Object.hash(
    header,
    sprinkles,
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in colors.entries)
        Object.hash(key, value),
    ]),
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in opacity.entries)
        Object.hash(key, value),
    ]),
  );

  @override
  String toString() {
    final hex = {
      for (final MapEntry(:key, :value) in colors.entries)
        key.value: hexOfColor(value),
    };
    final seeThrough = {
      for (final MapEntry(:key, :value) in opacity.entries) key.value: value,
    };
    return 'CampTheme(${header.value}, ${sprinkles ? 'sprinkles' : 'no sprinkles'}, $hex, $seeThrough)';
  }
}

/// The scheme whose theme editor changes `config/app.campThemes` keeps
/// under [key]: the scheme with that stored value, but for the two saved
/// under a key of their own (`campThemeKeys`, #151). Noir and Nightfall
/// took Black's and Graphite's stored values, so theirs are under `noir`
/// and `nightfall`; what's under `dark` and `graphite` was saved for Black
/// and Graphite (in prod, Black's ink and blue balloons, its topo map
/// header and Graphite's halftone one), which the apps from before still
/// draw and still read, so it stays there and is never read here: drawn
/// over the new schemes it would give Noir blue balloons and both another
/// header.
TeamScheme? schemeOfCampThemeKey(String key) {
  for (final MapEntry(key: scheme, value: saved) in campThemeKeys.entries) {
    if (saved == key) return TeamScheme.tryParse(scheme);
  }
  return campThemeKeys.containsKey(key) ? null : TeamScheme.tryParse(key);
}

/// `config/app.campThemes` as the app reads it: under each scheme's value
/// (or its own key, [schemeOfCampThemeKey]), its tokens as `#RRGGBB`,
/// `header` for its header background, and `sprinkles: false` when its
/// headers have none (anything else is on). Unknown schemes, tokens,
/// styles, and malformed colors are skipped, so one bad entry can't break
/// the rest. The old editor's `config/app.themes` is left alone: its fields
/// were the schemes before Boot Camp Mix (#85).
Map<TeamScheme, CampTheme> campThemesFromConfig(Object? raw) {
  if (raw is! Map) return const {};
  final out = <TeamScheme, CampTheme>{};
  for (final MapEntry(:key, :value) in raw.entries) {
    final scheme = key is String ? schemeOfCampThemeKey(key) : null;
    if (scheme == null || value is! Map) continue;
    final colors = <CampColor, int>{};
    for (final MapEntry(:key, :value) in value.entries) {
      final color = key is String ? CampColor.tryParse(key) : null;
      final argb = colorFromHex(value);
      if (color != null && argb != null) colors[color] = argb;
    }
    final header = value['header'];
    final theme = CampTheme(
      colors: Map.unmodifiable(colors),
      header:
          (header is String ? HeaderStyle.tryParse(header) : null) ??
          HeaderStyle.camo,
      sprinkles: value['sprinkles'] != false,
      opacity: campOpacityFromConfig(value['opacity']),
    );
    if (!theme.isEmpty) out[scheme] = theme;
  }
  return Map.unmodifiable(out);
}

/// A scheme's `opacity` in `config/app.campThemes` (#135): only colors that
/// can be see-through, as whole percents from
/// [Limits.campOpacityMinPercent] to 99; anything else, and 100 (solid),
/// is left out. Apps from before #135 skip the field and draw every color
/// solid.
CampOpacity campOpacityFromConfig(Object? raw) {
  if (raw is! Map) return const {};
  return Map.unmodifiable({
    for (final MapEntry(:key, :value) in raw.entries)
      if (key is String ? CampColor.tryParse(key) : null case final color?
          when canSeeThrough(color) &&
              value is num &&
              value == value.roundToDouble() &&
              value >= Limits.campOpacityMinPercent &&
              value < 100)
        color: value.toInt(),
  });
}

/// [colors] as `config/app.campThemes` keeps a scheme's: token to
/// `#RRGGBB`.
Map<String, String> campColorsToConfig(CampColors colors) => {
  for (final MapEntry(:key, :value) in colors.entries)
    key.value: hexOfColor(value)!,
};

/// Whether [a] and [b] hold the same themes for the same schemes.
bool campThemesEqual(
  Map<TeamScheme, CampTheme> a,
  Map<TeamScheme, CampTheme> b,
) => a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

/// Whether [a] and [b] set the same tokens to the same colors.
bool campColorsEqual(CampColors a, CampColors b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

/// A Boot Camp Mix scheme's custom colors (#128, owner's request
/// 2026-11-29: "in the themes editor - add a custom colors panel for each
/// theme with 12 color slots that can each be customized"): exactly
/// [Limits.campCustomColorSlots] slots, each an opaque ARGB color or null
/// when empty. Colors to pick from in the theme editor, never drawn.
typedef CampCustomColors = List<int?>;

/// Twelve empty slots.
CampCustomColors emptyCampCustomColors() =>
    List<int?>.filled(Limits.campCustomColorSlots, null);

/// `config/app.campCustomColors` as the app reads it: under each scheme's
/// value, a list of `#RRGGBB` or null, slot by slot. A short list is
/// padded with empty slots and a long one cut; unknown schemes and
/// malformed colors are skipped, and a scheme with every slot empty is
/// left out.
Map<TeamScheme, CampCustomColors> campCustomColorsFromConfig(Object? raw) {
  if (raw is! Map) return const {};
  final out = <TeamScheme, CampCustomColors>{};
  for (final MapEntry(:key, :value) in raw.entries) {
    final scheme = key is String ? TeamScheme.tryParse(key) : null;
    if (scheme == null || value is! List) continue;
    final slots = emptyCampCustomColors();
    for (var i = 0; i < slots.length && i < value.length; i++) {
      slots[i] = colorFromHex(value[i]);
    }
    if (slots.any((c) => c != null)) out[scheme] = List.unmodifiable(slots);
  }
  return Map.unmodifiable(out);
}

/// [slots] as `config/app.campCustomColors` keeps a scheme's: `#RRGGBB` or
/// null, slot by slot.
List<String?> campCustomColorsToConfig(CampCustomColors slots) => [
  for (final argb in slots) hexOfColor(argb),
];
