import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/schemes.dart' show CandyFaces;
import 'package:battleplan/core/design/theme_readability.dart' show nearlySame;
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/features/admin/application/providers.dart'
    show appConfigProvider;
import 'package:battleplan/features/dues/application/providers.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/dues/domain/due_tags.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// [cents] as dollars: "$45" or "$45.50" (US only, DUES-1).
String formatDues(AppLocalizations l10n, int cents) {
  final whole = cents % 100 == 0;
  return NumberFormat.simpleCurrency(
    locale: 'en_US',
    name: 'USD',
    decimalDigits: whole ? 0 : 2,
  ).format(cents / 100);
}

/// "Nov 30" for a day stored as "2026-11-30".
String duesDay(AppLocalizations l10n, String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat.MMMd(l10n.localeName).format(d);
}

/// A due's date (DUES-2): "Due Nov 30", or "Past due since Nov 30" once
/// anyone on it is Past due (#153, #175): 10 days after the date, or as
/// [tags] set it (#176), by [today], with something still [owed].
String dueDateLine(
  AppLocalizations l10n,
  String dueOn, {
  required bool owed,
  required DateTime today,
  required DueTagSettings tags,
}) => owed && tags.pastDue(dueOn, today)
    ? l10n.duesPastDueSince(duesDay(l10n, dueOn))
    : l10n.duesDueOn(duesDay(l10n, dueOn));

/// Today, as the dues read it (#175): the date on this phone, or the
/// test's ([clockProvider]).
DateTime duesToday(WidgetRef ref) => ref.watch(clockProvider)();

/// The dues tags as super admins set them for everyone (#176), live: as
/// the app ships until they're set, and while the settings haven't loaded
/// (signed out, or offline with nothing kept on this phone).
DueTagSettings duesTags(WidgetRef ref) => ref.watch(
  appConfigProvider.select((c) => c.value?.dueTags ?? const DueTagSettings()),
);

/// A share's date while something's left on it, "Due Nov 30", whether or
/// not it has passed: its date tag says where it stands (#153, #175).
/// Null once it's paid or waived, or with no date.
String? shareDueLine(AppLocalizations l10n, DueCharge c) => switch (c.dueOn) {
  final on? when c.owedCents > 0 => l10n.duesDueOn(duesDay(l10n, on)),
  _ => null,
};

/// Whether I see and change every due on [groupId] (DUES-4, DUES-6): its
/// admins, its Dues Admins, and super admins ([canRunDues]).
bool isDuesAdmin(WidgetRef ref, GroupId groupId) =>
    ref.watch(canRunDuesProvider(groupId));

/// Reads every due's shares on [groupId] again, after [teamChargesProvider]
/// failed (#42): it's made from the dues and each one's shares, so those
/// are what load again.
void retryTeamCharges(WidgetRef ref, GroupId groupId) => ref
  ..invalidate(teamDuesProvider(groupId))
  ..invalidate(dueChargesProvider);

/// Shown where a list couldn't load, rather than a skeleton forever, with
/// Try again (#42): the full form for a page, [inline] for a section.
class DuesLoadError extends StatelessWidget {
  const new({required this.onRetry, this.inline = false, super.key});

  final VoidCallback onRetry;
  final bool inline;

  @override
  Widget build(BuildContext context) =>
      LoadError(onRetry: onRetry, inline: inline);
}

/// What [tag] says (DUES-2, #175): the words a super admin gave it in
/// this language (#176), or the app's own.
String dueTagName(
  AppLocalizations l10n,
  DueTag tag, [
  DueTagSettings tags = const DueTagSettings(),
]) =>
    tags.label(tag, l10n.localeName.split('_').first) ??
    shippedDueTagName(l10n, tag);

/// What [tag] says as the app ships it.
String shippedDueTagName(AppLocalizations l10n, DueTag tag) => switch (tag) {
  DueTag.unpaid => l10n.duesStatusOwed,
  DueTag.partlyPaid => l10n.duesStatusPartly,
  DueTag.paid => l10n.duesStatusPaid,
  DueTag.waived => l10n.duesStatusWaived,
  DueTag.dueSoon => l10n.duesStatusDueSoon,
  DueTag.dueToday => l10n.duesStatusDueToday,
  DueTag.pastDue => l10n.duesStatusPastDue,
};

/// A share's state in a word or two (DUES-2): Unpaid (#153), Partly paid,
/// Paid, or Waived, or as [tags] name them (#176).
String shareStateName(
  AppLocalizations l10n,
  DueShareState s, [
  DueTagSettings tags = const DueTagSettings(),
]) => dueTagName(l10n, moneyTag(s), tags);

/// A share's date tag in a word or two (#175): Due soon, Due today, or
/// Past due, or as [tags] name them (#176).
String dateTagName(
  AppLocalizations l10n,
  DueDateTag t, [
  DueTagSettings tags = const DueTagSettings(),
]) => dueTagName(l10n, dateTagOf(t), tags);

/// What's still owed on a share, which leads wherever the share is shown,
/// in bold, over what was paid or waived of it (#240; the owner,
/// 2026-12-28: "The amount owed should be more prominent than the amount
/// waived."): "$45", or what's left once some of it was paid or waived,
/// "$25 left". Null once it's paid or waived: nothing is owed.
String? shareOwed(AppLocalizations l10n, DueCharge c) => switch (c.state) {
  DueShareState.owes when c.waivedCents == 0 => formatDues(l10n, c.amountCents),
  DueShareState.owes ||
  DueShareState.partlyPaid => l10n.duesLeft(formatDues(l10n, c.owedCents)),
  DueShareState.paid || DueShareState.waived => null,
};

/// The rest of where a share stands, quieter and after [shareOwed] (#240):
/// "$20 of $45 paid", "$45 paid", or on a waived share with some paid,
/// "$20 of $45 paid · rest waived". With part of it waived (#175), its
/// amount is what's left of the due's, and what was waived comes last:
/// "$10 waived", "$20 of $35 paid · $10 waived". Null on a share that's
/// owed in full, whose amount says it all.
String? shareRest(AppLocalizations l10n, DueCharge c) {
  String d(int cents) => formatDues(l10n, cents);
  final waived = c.waivedCents > 0
      ? l10n.duesAmountWaived(d(c.waivedCents))
      : null;
  return switch (c.state) {
    DueShareState.owes => waived,
    DueShareState.partlyPaid => [
      l10n.duesPaidOfAmount(d(c.paidCents), d(c.amountCents)),
      ?waived,
    ].join(' · '),
    DueShareState.paid => [
      l10n.duesAmountPaid(d(c.amountCents)),
      ?waived,
    ].join(' · '),
    // All of the rest let go, any waived part with it.
    DueShareState.waived when c.paidCents > 0 => [
      l10n.duesPaidOfAmount(d(c.paidCents), d(c.fullCents)),
      l10n.duesRestWaived,
    ].join(' · '),
    DueShareState.waived => d(c.fullCents),
  };
}

/// What was paid and waived of a share, for its card, where what's left
/// is over it with the due's original amount ("$40 left of $90", #240;
/// the owner, 2026-12-28: "Put the original amount of the dye in there as
/// well."): "$30 paid · $20 waived", which with what's left add up to that
/// amount. With nothing left there's no amount over it, so it's in here:
/// "$35 of $45 paid · $10 waived".
String? shareParts(AppLocalizations l10n, DueCharge c) {
  String d(int cents) => formatDues(l10n, cents);
  return switch (c.state) {
    DueShareState.partlyPaid => [
      l10n.duesAmountPaid(d(c.paidCents)),
      if (c.waivedCents > 0) l10n.duesAmountWaived(d(c.waivedCents)),
    ].join(' · '),
    DueShareState.paid when c.waivedCents > 0 => [
      l10n.duesPaidOfAmount(d(c.paidCents), d(c.fullCents)),
      l10n.duesAmountWaived(d(c.waivedCents)),
    ].join(' · '),
    _ => shareRest(l10n, c),
  };
}

/// How an amount owed is lettered among muted words (#240): bold, in the
/// full text color.
TextStyle duesOwedStyle(GumdropColors c) =>
    TextStyle(fontWeight: AppFonts.bold, color: c.textOnPage);

/// A share's words under its row's title (#240): what's owed in bold with
/// its date beside it, "$35 left · Due Nov 30", and under them, quieter,
/// [whom] it's for, what was paid or waived of it ([shareRest]), and the
/// due's [note]. With nothing owed, there's no bold line. The same words
/// plain and styled, as [PageRow] takes them.
({String text, TextSpan span}) shareSubtitle(
  AppLocalizations l10n,
  GumdropColors colors,
  DueCharge c, {
  String? whom,
  String note = '',
}) {
  final owed = shareOwed(l10n, c);
  final date = shareDueLine(l10n, c);
  final under = [
    [?whom, ?shareRest(l10n, c)].join(' · '),
    note,
  ].where((x) => x.isNotEmpty).join('\n');
  final after = [
    if (date != null) ' · $date',
    if (owed != null && under.isNotEmpty) '\n',
    under,
  ].join();
  return (
    text: '${owed ?? ''}$after',
    span: TextSpan(
      children: [
        if (owed != null) TextSpan(text: owed, style: duesOwedStyle(colors)),
        TextSpan(text: after),
      ],
    ),
  );
}

/// The same in words, for a screen reader's sentence: "$45 unpaid", "$25
/// left of $45", "$45 paid", "Waived", with what was waived of it after
/// (#175): "$35 unpaid, $10 waived".
String shareSpoken(AppLocalizations l10n, DueCharge c) {
  String d(int cents) => formatDues(l10n, cents);
  final waived = c.waivedCents > 0 && c.status != DueStatus.waived
      ? l10n.duesAmountWaived(d(c.waivedCents))
      : null;
  final where = switch (c.state) {
    DueShareState.owes => l10n.duesUnpaidAmount(d(c.amountCents)),
    DueShareState.partlyPaid => l10n.duesLeftOf(
      d(c.owedCents),
      d(c.amountCents),
    ),
    DueShareState.paid => l10n.duesAmountPaid(d(c.amountCents)),
    DueShareState.waived when c.paidCents > 0 =>
      '${l10n.duesAmountPaid(d(c.paidCents))}, ${l10n.duesRestWaived}',
    DueShareState.waived => l10n.duesStatusWaived,
  };
  return [where, ?waived].join(', ');
}

/// Muted text on a card or the page: reading text at 15/19.
TextStyle duesMuted(GumdropColors c) => TextStyle(
  fontFamily: AppFonts.body,
  fontWeight: AppFonts.reading,
  fontSize: 16,
  height: 20 / 16,
  color: c.textMuted,
);

/// A quiet line on the page.
class DuesQuiet extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: TextStyle(
        fontFamily: AppFonts.body,
        fontWeight: AppFonts.reading,
        fontSize: 16,
        color: GumdropColors.of(context).textMutedOnPage,
      ),
    ),
  );
}

/// The date tags' own colors (#175), the same in every scheme, lettered
/// in the scheme's ink, as Unpaid's tangerine and Partly paid's lemon are.
abstract final class DueTagColors {
  /// Due soon: a light grey, filled, so it's never Waived's outline, with
  /// a darker grey edge that keeps its shape on the light schemes' pages.
  static const soon = Color(0xFFDCDFE4);
  static const soonEdge = Color(0xFFA3A9B2);

  /// Due today: a pink, never Past due's red (cherry) or your own color
  /// (coral).
  static const pink = Color(0xFFF58BC2);
}

/// Whether a pill drawn in [c] sits on a dark page or card (#176), which
/// takes a tag's dark-scheme color: every scheme but Light, Sky Blue,
/// Desert Tan and Sugar Rush as they ship. Every scheme's cards are the
/// same way round as its page, so a tag takes the same color on both.
bool tagOnDark(GumdropColors c) =>
    ThemeData.estimateBrightnessForColor(c.onCard ? c.surface : c.page) ==
    Brightness.dark;

/// A tag's face, lettering and edge in a color a super admin gave it
/// (#176), on [c]'s page or card: lettered in the scheme's ink where that
/// reads 4.5:1, as the shipped tags are, else black or white, whichever
/// reads better (one always reads 4.5:1 or more); with an edge a shade
/// off its face where the face is nearly the color it sits on, so its
/// shape still shows, as Due soon's light grey has.
({Color face, Color text, Color? edge}) customTagLook(
  GumdropColors c,
  Color face,
) {
  final text = ColorMath.contrast(c.ink, face) >= 4.5
      ? c.ink
      : ColorMath.onColor(face, dark: const Color(0xFF000000));
  final behind = c.onCard ? c.surface : c.page;
  Color? edge;
  if (ColorMath.deltaE(face, behind) < nearlySame) {
    final lch = ColorMath.lch(face);
    // A darker or a lighter shade of the face, whichever stands further
    // from what it sits on (the darker on a tie, as on a white face), so
    // the edge never sinks into the page as a mid-tone face's could.
    final darker = ColorMath.fromLch(math.max(lch.l - 25, 0), lch.c, lch.h);
    final lighter = ColorMath.fromLch(math.min(lch.l + 30, 100), lch.c, lch.h);
    edge = ColorMath.deltaE(darker, behind) >= ColorMath.deltaE(lighter, behind)
        ? darker
        : lighter;
  }
  return (face: face, text: text, edge: edge);
}

/// How [tag] is drawn on [c]'s page or card: its face (null for an
/// outline), lettering, and edge. As it ships: Paid in the scheme's green;
/// Partly paid lemon and Unpaid tangerine, the same in every scheme, so the
/// two never look alike and neither looks like Past due's red (#153,
/// owner: "make the Unpaid bubble orange"); Waived quiet, in an outline;
/// Due soon light grey, Due today pink, lettered in the scheme's ink; Past
/// due (#153) cherry, lettered white, in every scheme, even where the
/// scheme's warnings aren't red (Army green's are yellow, Geaux Tigahs'
/// purple), so it's always the red asked for (owner: "Add another red
/// bubble with "past due"") and never near Partly paid's lemon. A color a
/// super admin gave it for light or dark schemes wins ([tags], #176), drawn
/// as [customTagLook] has it.
({Color? face, Color text, Color? edge}) dueTagLook(
  GumdropColors c,
  DueTag tag, [
  DueTagSettings tags = const DueTagSettings(),
]) {
  if (tags.color(tag, dark: tagOnDark(c)) case final own?) {
    return customTagLook(c, Color(own));
  }
  return switch (tag) {
    DueTag.paid => (face: c.mint.face, text: c.ink, edge: null),
    DueTag.partlyPaid => (face: CandyFaces.lemon, text: c.ink, edge: null),
    DueTag.unpaid => (face: CandyFaces.tangerine, text: c.ink, edge: null),
    DueTag.waived => (face: null, text: c.textMutedOnPage, edge: null),
    DueTag.dueSoon => (
      face: DueTagColors.soon,
      text: c.ink,
      edge: DueTagColors.soonEdge,
    ),
    DueTag.dueToday => (face: DueTagColors.pink, text: c.ink, edge: null),
    DueTag.pastDue => (
      face: CandyFaces.cherry,
      text: CandyFaces.cherryInk,
      edge: null,
    ),
  };
}

/// One of the dues tags as a pill (DUES-2, #175), in its words and colors
/// ([dueTagName], [dueTagLook]), as [tags] set them (#176).
class DueTagPill extends StatelessWidget {
  const new({required this.tag, this.tags = const DueTagSettings(), super.key});

  final DueTag tag;
  final DueTagSettings tags;

  @override
  Widget build(BuildContext context) {
    final look = dueTagLook(GumdropColors.of(context), tag, tags);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: look.face,
        borderRadius: BorderRadius.circular(12),
        border: look.face == null
            ? Border.all(color: GumdropColors.of(context).outline, width: 1.5)
            : look.edge == null
            ? null
            : Border.all(color: look.edge!),
      ),
      child: Text(
        dueTagName(AppLocalizations.of(context), tag, tags),
        // The plain face's Black at 12 (Team Shirt, #104).
        style: GumdropStyle.of(context)
            .label(TextStyle(fontSize: 14, height: 19 / 14, color: look.text)),
      ),
    );
  }
}

/// A share's state as a pill (DUES-2): Unpaid, Partly paid, Paid or
/// Waived ([dueTagLook]).
class DueStatePill extends StatelessWidget {
  const new({
    required this.state,
    this.tags = const DueTagSettings(),
    super.key,
  });

  final DueShareState state;
  final DueTagSettings tags;

  @override
  Widget build(BuildContext context) =>
      DueTagPill(tag: moneyTag(state), tags: tags);
}

/// A share's date tag as a pill (#175): Due soon, Due today or Past due
/// ([dueTagLook]).
class DueDateTagPill extends StatelessWidget {
  const new({required this.tag, this.tags = const DueTagSettings(), super.key});

  final DueDateTag tag;
  final DueTagSettings tags;

  @override
  Widget build(BuildContext context) =>
      DueTagPill(tag: dateTagOf(tag), tags: tags);
}

/// A share's tags (DUES-2, #175): one for its money (Unpaid, Partly paid,
/// Paid, or Waived), and under it one for its date while something's
/// still left on it (Due soon, Due today, or Past due), by the date on
/// this phone ([duesToday]), in the words, colors and days super admins
/// set (#176, [duesTags]).
class DueSharePills extends ConsumerWidget {
  const new({required this.charge, super.key});

  final DueCharge charge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = duesTags(ref);
    final state = DueStatePill(state: charge.state, tags: tags);
    final tag = tags.dateTag(charge, duesToday(ref));
    if (tag == null) return state;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        state,
        const SizedBox(height: 4),
        DueDateTagPill(tag: tag, tags: tags),
      ],
    );
  }
}

/// A bar [width] wide and 5 tall, mint for what's paid.
class DuesBar extends StatelessWidget {
  const new({required this.fraction, this.width = 40, super.key});

  final double fraction;

  /// Null to fill the width it's given.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          width: width ?? double.infinity,
          height: 5,
          child: ColoredBox(
            color: c.cardTrack,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: fraction.clamp(0, 1),
                heightFactor: 1,
                child: ColoredBox(color: c.mint.face),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What's owed in all, paid, and left, across [totals]' shares (DUES-5),
/// and what was waived once anything was (#175), quieter (#240) and apart
/// from what was paid, on a card, with a bar for what's paid. Screen
/// readers hear it as one sentence. With [onWhoOwesWhat], a row under it
/// opens Who owes what.
class DuesTotalsPanel extends StatelessWidget {
  const new({
    required this.totals,
    required this.word,
    this.onWhoOwesWhat,
    super.key,
  });

  final DueTotals totals;

  /// The team's word for dues (#241).
  final String word;
  final VoidCallback? onWhoOwesWhat;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String d(int cents) => formatDues(l10n, cents);
    final open = onWhoOwesWhat;
    return SettingsPanel(
      padding: EdgeInsets.zero,
      child: Builder(
        builder: (context) {
          final c = GumdropColors.of(context);
          // [quiet] for what was waived, so it never reads as loud as what's
          // still owed (#240).
          Widget figure(String label, int cents, {bool quiet = false}) =>
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // A small label in the plain face's capitals (#104), at 12
                  // on the 15 px line it had (#132; 11 before).
                  Text(
                    label.toUpperCase(),
                    style: GumdropStyle.caps(
                      TextStyle(
                        fontSize: TypeScale.label,
                        height: 15 / TypeScale.label,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                  Text(
                    d(cents),
                    style: TextStyle(
                      fontFamily: AppFonts.body,
                      fontWeight: quiet ? AppFonts.reading : AppFonts.bold,
                      fontSize: 22,
                      height: 28 / 22,
                      color: quiet ? c.textMuted : c.textPrimary,
                    ),
                  ),
                ],
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                container: true,
                label: totals.waivedCents > 0
                    ? l10n.duesTotalsWaivedSentence(
                        d(totals.chargedCents),
                        d(totals.paidCents),
                        d(totals.owedCents),
                        d(totals.waivedCents),
                      )
                    : l10n.duesTotalsSentence(
                        d(totals.chargedCents),
                        d(totals.paidCents),
                        d(totals.owedCents),
                      ),
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        children: [
                          figure(l10n.duesOwedInAll, totals.chargedCents),
                          figure(l10n.duesPaidInAll, totals.paidCents),
                          figure(l10n.duesLeftInAll, totals.owedCents),
                          if (totals.waivedCents > 0)
                            figure(
                              l10n.duesWaivedInAll,
                              totals.waivedCents,
                              quiet: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DuesBar(
                        width: null,
                        fraction: totals.chargedCents == 0
                            ? 0
                            : totals.paidCents / totals.chargedCents,
                      ),
                    ],
                  ),
                ),
              ),
              if (open != null) ...[
                Container(height: 1, color: c.divider),
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    child: FocusRingInk(
                      onTap: open,
                      radius: const BorderRadius.vertical(
                        bottom: Radius.circular(18),
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                          child: Row(
                            children: [
                              Icon(
                                AppIcons.roster,
                                size: 22,
                                color: c.textPrimary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.duesWhoOwesWhat,
                                      style: TextStyle(
                                        fontFamily: AppFonts.body,
                                        fontWeight: AppFonts.bold,
                                        fontSize: 16,
                                        height: 21 / 16,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      l10n.duesWhoOwesWhatSub(word),
                                      style: duesMuted(c)
                                          .copyWith(fontSize: 16),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                AppIcons.chevronRight,
                                size: 20,
                                weight: 700,
                                color: c.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
