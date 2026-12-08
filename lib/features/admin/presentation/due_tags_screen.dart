import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/app_theme.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/theme_readability.dart' show nearlySame;
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/admin/presentation/theme_editor_screen.dart'
    show ColorDot, showCampColorChooser;
import 'package:battleplan/features/dues/domain/due_tags.dart';
import 'package:battleplan/features/dues/dues.dart'
    show DueTagPill, dueTagLook, dueTagName, shippedDueTagName, tagOnDark;
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

// The dues tags for everyone (#176, owner's go 2026-12-07: a Dues tags
// section in the Super Admin Panel where a super admin can change each
// tag's words and color and the days Due soon and Past due start,
// app-wide), with a color for light schemes and one for dark (the owner,
// the same evening: "would it be a bad idea to have dark and light color
// schemes separate to help avoid having pills disappear?", then "yes, add
// it"). The preview draws every tag in all twelve schemes as people see
// them, and says where two tags would look nearly the same. Saved through
// the panel's server action, which only super admins can call, checks the
// same ranges, and audits each save (ADMIN-8).

/// The Super Admin Panel's Dues tags, at `/admin/dues-tags` (ADMIN-12).
class AdminDueTagsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminDueTagsScreen> createState() => _AdminDueTagsScreenState();
}

class _AdminDueTagsScreenState extends ConsumerState<AdminDueTagsScreen> {
  /// Each tag's words in this app's language, blank for the app's own.
  final Map<DueTag, TextEditingController> _words = {
    for (final t in DueTag.values) t: TextEditingController(),
  };
  final _soon = TextEditingController();
  final _pastDue = TextEditingController();

  /// Each tag's own colors, on light and on dark schemes.
  Map<DueTag, int> _light = {};
  Map<DueTag, int> _dark = {};

  /// What was saved when the page opened: other languages' words are kept
  /// as they were.
  DueTagSettings _saved = const DueTagSettings();
  bool _loaded = false;
  bool _saving = false;
  Set<DueTagProblem> _problems = const {};

  @override
  void dispose() {
    for (final c in _words.values) {
      c.dispose();
    }
    _soon.dispose();
    _pastDue.dispose();
    super.dispose();
  }

  /// This app's language, which the words are kept under.
  String get _language =>
      AppLocalizations.of(context).localeName.split('_').first;

  void _load(DueTagSettings tags) {
    _loaded = true;
    _saved = tags;
    for (final t in DueTag.values) {
      _words[t]!.text = tags.label(t, _language) ?? '';
    }
    _light = Map.of(tags.lightColors);
    _dark = Map.of(tags.darkColors);
    _soon.text = '${tags.soonDays}';
    _pastDue.text = '${tags.pastDueDays}';
  }

  /// The settings as they stand on the page. Words the same as the app's
  /// own aren't kept, so they follow the app's if it changes them.
  DueTagSettings _edits() {
    final l10n = AppLocalizations.of(context);
    final mine = <DueTag, String>{
      for (final MapEntry(key: t, value: c) in _words.entries)
        if (c.text.trim() case final text
            when text.isNotEmpty && text != shippedDueTagName(l10n, t))
          t: text,
    };
    return DueTagSettings(
      labels: {
        for (final MapEntry(:key, :value) in _saved.labels.entries)
          if (key != _language) key: value,
        if (mine.isNotEmpty) _language: mine,
      },
      lightColors: Map.of(_light),
      darkColors: Map.of(_dark),
      // Blank or not a number fails the check below.
      soonDays: int.tryParse(_soon.text.trim()) ?? -1,
      pastDueDays: int.tryParse(_pastDue.text.trim()) ?? -1,
    );
  }

  /// How [tag] ships on light ([dark] false) or dark schemes: its face in
  /// Light or in Black, the first of each, or null for Waived's outline.
  Color? _shippedFace(DueTag tag, {required bool dark}) => dueTagLook(
    GumdropColors.forScheme(dark ? TeamScheme.dark : TeamScheme.light),
    tag,
  ).face;

  Future<void> _choose(DueTag tag, {required bool dark}) async {
    final l10n = AppLocalizations.of(context);
    final name = shippedDueTagName(l10n, tag);
    final colors = dark ? _dark : _light;
    final original = _shippedFace(tag, dark: dark);
    final picked = await showCampColorChooser(
      context,
      title: dark
          ? l10n.adminDueTagChooseDark(name)
          : l10n.adminDueTagChooseLight(name),
      current: switch (colors[tag]) {
        final own? => Color(own),
        null => original ?? const Color(0xFF9E9E9E),
      },
      original: original,
    );
    if (picked == null || !mounted) return;
    final argb = picked.toARGB32() | 0xFF000000;
    setState(() {
      // The original is as it ships, which follows each scheme's own green
      // for Paid.
      if (original != null && argb == original.toARGB32()) {
        colors.remove(tag);
      } else {
        colors[tag] = argb;
      }
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final edits = _edits();
    final problems = dueTagProblems(edits);
    setState(() => _problems = problems);
    if (problems.isNotEmpty) return;
    setState(() => _saving = true);
    final saved = await runAdminAction(
      context,
      () => ref.read(adminRepositoryProvider).saveDueTags(edits),
      done: l10n.adminDueTagsSaved,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) _saved = edits;
    });
  }

  Future<void> _putBack() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.adminDueTagsBackTitle,
      message: l10n.adminDueTagsBackBody,
      confirmLabel: l10n.adminDueTagsBackToShipped,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    final done = await runAdminAction(
      context,
      () =>
          ref.read(adminRepositoryProvider).saveDueTags(const DueTagSettings()),
      done: l10n.adminDueTagsBackDone,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _problems = const {};
      if (done) _load(const DueTagSettings());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    if (!_loaded && config.value != null) _load(config.value!.dueTags);
    final edits = _loaded ? _edits() : const DueTagSettings();

    Widget days(
      TextEditingController c,
      String label,
      String help,
      DueTagProblem problem,
      int min,
      int max,
    ) => Padding(
      padding: const EdgeInsets.only(top: Space.md),
      child: TextField(
        key: ValueKey('days-${problem.name}'),
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: label,
          helperText: help,
          helperMaxLines: 3,
          errorText: _problems.contains(problem)
              ? l10n.adminRangeError(min, max)
              : null,
          errorMaxLines: 3,
        ),
        onChanged: (_) => setState(() {}),
      ),
    );

    Widget row(DueTag tag) => _TagRow(
      tag: tag,
      words: _words[tag]!,
      light: _light[tag],
      dark: _dark[tag],
      shippedLight: _shippedFace(tag, dark: false),
      shippedDark: _shippedFace(tag, dark: true),
      onWords: () => setState(() {}),
      onChoose: (dark) => unawaited(_choose(tag, dark: dark)),
      onReset: (dark) => setState(() => (dark ? _dark : _light).remove(tag)),
    );

    return AdminScaffold(
      section: AdminSection.dues,
      title: l10n.adminDueTags,
      body: !_loaded
          ? config.hasError
                ? LoadError(onRetry: () => ref.invalidate(appConfigProvider))
                : const Center(child: CircularProgressIndicator())
          : AdminBody(
              maxWidth: 720,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.lg),
                  child: Text(l10n.adminDueTagsIntro),
                ),
                AdminSectionCard(
                  title: l10n.adminDueTagsPreview,
                  children: [_Preview(tags: edits)],
                ),
                AdminSectionCard(
                  title: l10n.adminDueTagsMoney,
                  children: [for (final t in dueMoneyTags) row(t)],
                ),
                AdminSectionCard(
                  title: l10n.adminDueTagsDates,
                  children: [
                    for (final t in dueDateTags) row(t),
                    days(
                      _soon,
                      l10n.adminDueTagSoonDays,
                      l10n.adminDueTagSoonDaysHelp(Limits.dueSoonDaysMax),
                      DueTagProblem.soonDays,
                      0,
                      Limits.dueSoonDaysMax,
                    ),
                    days(
                      _pastDue,
                      l10n.adminDueTagPastDueDays,
                      l10n.adminDueTagPastDueDaysHelp(Limits.duePastDueDaysMax),
                      DueTagProblem.pastDueDays,
                      1,
                      Limits.duePastDueDaysMax,
                    ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: [
                    TextButton.icon(
                      icon: const Icon(AppIcons.reset),
                      label: Text(l10n.adminDueTagsBackToShipped),
                      onPressed: _saving || _saved.isShipped && edits.isShipped
                          ? null
                          : () => unawaited(_putBack()),
                    ),
                    FilledButton(
                      onPressed: _saving ? null : () => unawaited(_save()),
                      child: Text(l10n.save),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// One tag: its name as the app ships it, its words, and its colors on
/// light and on dark schemes, each a tap from Choose a color and, once
/// changed, from going back.
class _TagRow extends StatelessWidget {
  const new({
    required this.tag,
    required this.words,
    required this.light,
    required this.dark,
    required this.shippedLight,
    required this.shippedDark,
    required this.onWords,
    required this.onChoose,
    required this.onReset,
  });

  final DueTag tag;
  final TextEditingController words;
  final int? light;
  final int? dark;
  final Color? shippedLight;
  final Color? shippedDark;
  final VoidCallback onWords;
  final ValueChanged<bool> onChoose;
  final ValueChanged<bool> onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = shippedDueTagName(l10n, tag);

    Widget color({required bool dark}) {
      final own = dark ? this.dark : light;
      final shipped = dark ? shippedDark : shippedLight;
      final side = dark ? l10n.adminDueTagDark : l10n.adminDueTagLight;
      final value = own == null
          ? l10n.adminDueTagAsShips
          : ColorMath.hex(Color(own));
      return Semantics(
        button: true,
        label: l10n.adminDueTagColorRow(name, side, value),
        excludeSemantics: true,
        child: ListTile(
          key: ValueKey('color-${tag.value}-${dark ? 'dark' : 'light'}'),
          contentPadding: EdgeInsets.zero,
          leading: switch (own ?? shipped?.toARGB32()) {
            final argb? => ColorDot(color: Color(argb), size: 32),
            // Waived ships as an outline.
            null => Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // The card's quiet lettering, which reads on it, where the
                // outline all but vanishes on a dark scheme's card.
                border: Border.all(
                  color: theme.colorScheme.onSurfaceVariant,
                  width: 2,
                ),
              ),
            ),
          },
          title: Text(side),
          subtitle: Text(value),
          trailing: own == null
              ? const Icon(AppIcons.chevronRight)
              : IconButton(
                  tooltip: l10n.adminThemeUseOriginal,
                  icon: const Icon(AppIcons.reset),
                  onPressed: () => onReset(dark),
                ),
          onTap: () => onChoose(dark),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, style: theme.textTheme.titleSmall),
          const SizedBox(height: Space.sm),
          TextField(
            key: ValueKey('words-${tag.value}'),
            controller: words,
            maxLength: Limits.dueTagLabelMax,
            // One line, and nothing the server refuses.
            inputFormatters: [FilteringTextInputFormatter.deny(dueTagLabelBad)],
            decoration: InputDecoration(
              labelText: l10n.adminDueTagWords,
              hintText: name,
              helperText: l10n.adminDueTagWordsHelp(name),
              helperMaxLines: 2,
            ),
            onChanged: (_) => onWords(),
          ),
          color(dark: false),
          color(dark: true),
        ],
      ),
    );
  }
}

/// Every tag as [tags] draw it in each of the twelve schemes, on the
/// scheme's own page, as people see them (the theme editor's colors
/// included); then where two tags would look nearly the same.
class _Preview extends StatelessWidget {
  const new({required this.tags});

  final DueTagSettings tags;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = [
      for (final s in bootCampSchemes)
        if (!tagOnDark(GumdropColors.forScheme(s))) s.label(l10n),
    ].join(', ');
    final alike = _alike(tags);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.adminDueTagsPreviewHelp(light)),
        const SizedBox(height: Space.md),
        for (final scheme in bootCampSchemes)
          Theme(
            key: ValueKey('preview-${scheme.value}'),
            data: AppTheme.of(scheme),
            child: Builder(
              builder: (context) {
                final c = GumdropColors.of(context);
                return Container(
                  color: c.page,
                  padding: const EdgeInsets.all(Space.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scheme.label(l10n),
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(color: c.textOnPage),
                      ),
                      const SizedBox(height: Space.xs),
                      Wrap(
                        spacing: Space.xs,
                        runSpacing: Space.xs,
                        children: [
                          for (final t in DueTag.values)
                            DueTagPill(tag: t, tags: tags),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        for (final (first, second, schemes) in alike)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  AppIcons.warning,
                  size: 20,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Text(
                    l10n.adminDueTagsAlike(
                      schemes.map((s) => s.label(l10n)).join(', '),
                      dueTagName(l10n, first, tags),
                      dueTagName(l10n, second, tags),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// [tags]'s pairs of tags whose faces look nearly the same (closer than
/// [nearlySame], as the theme editor's check), with the schemes where they
/// do; only pairs where a super admin gave either one a color, so the
/// tags as they ship never warn. A warning, never a refusal: the words
/// still tell them apart.
List<(DueTag, DueTag, List<TeamScheme>)> _alike(DueTagSettings tags) {
  final found = <(DueTag, DueTag), List<TeamScheme>>{};
  for (final scheme in bootCampSchemes) {
    final c = GumdropColors.forScheme(scheme);
    final dark = tagOnDark(c);
    for (final (i, a) in DueTag.values.indexed) {
      for (final b in DueTag.values.skip(i + 1)) {
        if (tags.color(a, dark: dark) == null &&
            tags.color(b, dark: dark) == null) {
          continue;
        }
        final fa = dueTagLook(c, a, tags).face;
        final fb = dueTagLook(c, b, tags).face;
        if (fa == null || fb == null) continue;
        if (ColorMath.deltaE(fa, fb) < nearlySame) {
          (found[(a, b)] ??= []).add(scheme);
        }
      }
    }
  }
  return [
    for (final MapEntry(key: (a, b), value: schemes) in found.entries)
      (a, b, schemes),
  ];
}
