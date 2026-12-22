import 'dart:math' as math;

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/candy.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/team_theme.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/core/widgets/candy_box.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// ADMIN-1 at `/admin`: the platform's totals, each opening its list. Each
/// is a card across the page in the look of the team cards on Teams (#66,
/// owner's request 2026-11-18): its icon on a badge of its color, the
/// label over a muted line saying what it counts, and the number at the
/// end. One column on a phone, two or three on wider screens. Under them,
/// Versions in use (#169).
class AdminDashboardScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final totals = ref.watch(adminTotalsProvider);
    final number = NumberFormat.decimalPattern(l10n.localeName);
    return AdminScaffold(
      section: AdminSection.dashboard,
      title: l10n.adminDashboard,
      actions: [
        IconButton(
          tooltip: l10n.retry,
          icon: const Icon(AppIcons.retry),
          onPressed: () => ref.invalidate(adminTotalsProvider),
        ),
      ],
      body: switch (totals) {
        AsyncValue(:final AdminTotals value) => AdminBody(
          children: [
            _StatGrid(
              stats: [
                _Stat(
                  label: l10n.adminStatUsers,
                  note: l10n.adminStatUsersNote,
                  value: number.format(value.users),
                  icon: AppIcons.person,
                  accent: (c) => c.blueRaspberry,
                  route: AdminSection.users.path,
                ),
                _Stat(
                  label: l10n.adminStatTeams,
                  note: l10n.adminStatTeamsNote,
                  value: number.format(value.teams),
                  icon: AppIcons.group,
                  // Boot Camp Mix's colors (#85): purple.
                  accent: (c) => c.bubblegum,
                  route: AdminSection.teams.path,
                ),
                _Stat(
                  label: l10n.adminStatNewTeams,
                  note: l10n.adminStatNewTeamsNote,
                  value: number.format(value.newTeams),
                  icon: AppIcons.add,
                  accent: (c) => c.mint,
                ),
                _Stat(
                  label: l10n.adminStatActiveTeams,
                  note: l10n.adminStatActiveTeamsNote,
                  value: number.format(value.activeTeams),
                  icon: AppIcons.chat,
                  accent: (c) => c.lemon,
                ),
                _Stat(
                  label: l10n.adminStatMessages,
                  note: l10n.adminStatMessagesNote,
                  value: number.format(value.messages),
                  icon: AppIcons.send,
                  accent: (c) => c.tangerine,
                ),
                _Stat(
                  label: l10n.adminStatStorage,
                  note: l10n.adminStatStorageNote,
                  value: formatBytes(value.storageBytes),
                  icon: AppIcons.storage,
                  // Mustard.
                  accent: (c) => GumdropAccent(
                    face: c.roles.palette.mustard,
                    lip: Candy.lipOf(c.roles.palette.mustard),
                    text: c.textOnPage,
                  ),
                ),
                // The day's one email budget (#47): its warning color once
                // invites and RSVP emails have stopped, red when it's full.
                // A server from before it sends no budget: no card.
                if (value.emailBudget > 0)
                  _Stat(
                    label: l10n.adminStatEmails,
                    note: l10n.adminStatEmailsNote(
                      number.format(value.emailBulkLimit),
                    ),
                    value: l10n.adminStatEmailsValue(
                      number.format(value.emailsToday),
                      number.format(value.emailBudget),
                    ),
                    icon: AppIcons.email,
                    accent: (c) => value.emailsToday >= value.emailBulkLimit
                        ? c.lemon
                        : c.mint,
                    alert:
                        value.emailBudget > 0 &&
                        value.emailsToday >= value.emailBudget,
                  ),
                // Google Maps today (#166): the app's searches as Google
                // counts them, and the server's address lookups (#165),
                // each of its day's most; lemon from four fifths, red
                // when it's used up. A server from before it sends
                // neither: no cards.
                if (value.placeSearchesMax > 0)
                  _Stat(
                    label: l10n.adminStatPlaceSearches,
                    note: value.placeSearches == null
                        ? l10n.adminStatPlaceSearchesUnknownNote
                        : l10n.adminStatPlaceSearchesNote,
                    value: switch (value.placeSearches) {
                      final used? => l10n.adminStatEmailsValue(
                        number.format(used),
                        number.format(value.placeSearchesMax),
                      ),
                      null => l10n.adminStatPlaceSearchesUnknown,
                    },
                    icon: AppIcons.search,
                    accent: (c) =>
                        _nearlyUsedUp(
                          value.placeSearches ?? 0,
                          value.placeSearchesMax,
                        )
                        ? c.lemon
                        : c.mint,
                    alert: (value.placeSearches ?? 0) >= value.placeSearchesMax,
                  ),
                if (value.placeLookupsMax > 0)
                  _Stat(
                    label: l10n.adminStatPlaceLookups,
                    note: l10n.adminStatPlaceLookupsNote,
                    value: l10n.adminStatEmailsValue(
                      number.format(value.placeLookups),
                      number.format(value.placeLookupsMax),
                    ),
                    icon: AppIcons.address,
                    accent: (c) =>
                        _nearlyUsedUp(value.placeLookups, value.placeLookupsMax)
                        ? c.lemon
                        : c.mint,
                    alert: value.placeLookups >= value.placeLookupsMax,
                  ),
                _Stat(
                  label: l10n.adminStatOpenReports,
                  note: value.openReports > 0
                      ? l10n.adminStatReportsWaiting
                      : l10n.adminStatReportsNone,
                  value: number.format(value.openReports),
                  icon: AppIcons.report,
                  accent: (c) => c.blueRaspberry,
                  route: AdminSection.reports.path,
                  alert: value.openReports > 0,
                ),
                // Emails that failed in the last 7 days (ADMIN-14, #39).
                _Stat(
                  label: l10n.adminStatEmailProblems,
                  note: value.emailProblems > 0
                      ? l10n.adminStatEmailProblemsSome
                      : l10n.adminStatEmailProblemsNone,
                  value: number.format(value.emailProblems),
                  icon: AppIcons.email,
                  accent: (c) => c.blueRaspberry,
                  route: AdminSection.emailProblems.path,
                  alert: value.emailProblems > 0,
                ),
              ],
            ),
            // A server from before it sends none: no card.
            if (value.versions case final versions?)
              _Versions(versions: versions),
          ],
        ),
        AsyncError() => LoadError(
          onRetry: () => ref.invalidate(adminTotalsProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// Versions in use (#169): how many people opened each version of each
/// app in the last 30 days, Android, iOS, then Web, each newest first, so
/// it shows when an old version is gone.
class _Versions extends StatelessWidget {
  const new({required this.versions});

  final List<AdminVersionCount> versions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminSectionCard(
      title: l10n.adminVersionsInUse,
      trailing: const Icon(AppIcons.versions),
      children: [
        Text(l10n.adminVersionsNote),
        if (versions.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Space.md),
            child: Text(l10n.adminVersionsNone),
          ),
        const SizedBox(height: Space.sm),
        // The count at the row's end, or under the version when they don't
        // fit side by side (large text on a phone); heard together.
        for (final v in versions)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(AppIcons.appOn(v.platform)),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: Space.md,
                      children: [
                        Text(
                          appVersionLabel(
                            l10n,
                            platform: v.platform,
                            version: v.version,
                            build: v.build,
                          ),
                        ),
                        Text(l10n.adminVersionPeople(v.people)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Whether [used] is four fifths of [max] or more: the day's searches or
/// lookups are running out (#166).
bool _nearlyUsedUp(int used, int max) => used * 5 >= max * 4;

/// The totals in one column on a phone, two from 600 px, and three from
/// 900, the cards in a line the same height.
class _StatGrid extends StatelessWidget {
  const new({required this.stats});

  final List<_Stat> stats;

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 900
          ? 3
          : box.maxWidth >= 600
          ? 2
          : 1;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < stats.length; i += columns)
            Padding(
              padding: const EdgeInsets.only(bottom: _gap),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < columns; j++) ...[
                      if (j > 0) const SizedBox(width: _gap),
                      Expanded(
                        child: i + j < stats.length
                            ? stats[i + j]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// One total as a Boot Camp Mix panel (#85): a 44 px rounded badge in an
/// ink outline with its icon on [accent]'s face, the label in the plain
/// face's Black over [note], and the number in big outlined bubbly letters
/// (Team Shirt, #104) at the end, or under the
/// note with large text. A total with
/// a list ([route]) opens it, with the card's chevron.
class _Stat extends StatelessWidget {
  const new({
    required this.label,
    required this.note,
    required this.value,
    required this.icon,
    required this.accent,
    this.route,
    this.alert = false,
  });

  final String label;

  /// What it counts: "Made in the last 7 days".
  final String note;
  final String value;
  final IconData icon;
  final GumdropAccent Function(GumdropColors colors) accent;
  final String? route;

  /// Open reports waiting (SAFE-4's 24-hour goal): the warning red, on its
  /// badge and its number.
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final page = GumdropColors.of(context);
    final c = page.card;
    final style = GumdropStyle.of(context);
    final color = alert ? page.cherry : accent(page);
    final target = route;
    // The number under the words with large text, and a long one ("38 of
    // 90", #47) on a phone, where its big letters wouldn't fit beside them
    // (#85).
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) > 1.5 ||
        (value.length > 6 && MediaQuery.sizeOf(context).width < 600);
    // A tile's name in the plain face's Black (Team Shirt, #104).
    final name = Text(
      label,
      style: TextStyle(
        fontFamily: AppFonts.label,
        fontWeight: AppFonts.heavy,
        fontSize: 16,
        height: 22 / 16,
        color: c.textPrimary,
      ),
    );
    final what = Text(
      note,
      style: TextStyle(
        fontFamily: AppFonts.body,
        fontWeight: AppFonts.reading,
        fontSize: 16,
        height: 19 / 16,
        color: c.textMuted,
      ),
    );
    // On a light panel (Light's, Sky Blue's, Candy Pop's white) the numbers
    // are solid ink, the open reports' red in an ink outline; elsewhere
    // outlined in the text color (#85, #86).
    final light = c.brightness == Brightness.light;
    // Its number in the bubbly letters.
    final numberStyle = TextStyle(
      fontFamily: AppFonts.bubbly,
      fontFamilyFallback: AppFonts.bubblyFallback,
      fontWeight: AppFonts.displayWeight,
      fontSize: 27,
      height: 1,
      // As the outlined letters' ink is laid out (OutlinedText's stroke
      // takes no leading from the theme), so a solid number sits where an
      // outlined one does, whichever was laid out first: the text engine
      // keeps one layout for the same words in the same font, and without
      // this a solid number sat a point higher or lower by what was drawn
      // before it (#39, found with the Dashboard's pictures).
      leadingDistribution: TextLeadingDistribution.proportional,
      letterSpacing: 0,
      color: c.ink,
    );
    final total = light && !alert
        ? Text(value, style: numberStyle)
        : OutlinedText(
            value,
            fill: alert ? CampPalette.cantGo : c.textPrimary,
            shadow: 2.5,
            style: numberStyle,
          );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [name, what, if (stacked) total],
    );
    return Semantics(
      // One item each: "New teams: 4. Made in the last 7 days."
      container: true,
      button: target != null,
      label: '$label: $value. $note.',
      excludeSemantics: true,
      // The shadow outside the Material, which would clip it (#98).
      child: DecoratedBox(
        decoration: style.cardShadow(page.pageShadow, ink: c.ink),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: style.cardDecoration(
              c.surface,
              0,
              side: BorderSide(color: c.ink, width: InkLine.width),
              lip: 0,
            ),
            child: FocusRingInk(
              onTap: target == null ? null : () => context.go(target),
              child: GumdropSurface(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  child: Row(
                    children: [
                      // A candy drop on its lip (#98).
                      CandyBox(
                        color: color.face,
                        lip: color.lip,
                        radius: 11,
                        depth: 5,
                        shine: const Rect.fromLTWH(6, 4, 11, 3.5),
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        child: Icon(icon, size: 22, color: c.inkOn(color)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: words),
                      if (!stacked) ...[
                        const SizedBox(width: 12),
                        // Smaller rather than past the panel's edge.
                        ConstrainedBox(
                          // At most a third of the screen, 170 on the widest.
                          constraints: BoxConstraints(
                            maxWidth: math.min(
                              170,
                              MediaQuery.sizeOf(context).width / 3,
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: total,
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      // Room kept where there's no list, so the numbers line
                      // up.
                      SizedBox(
                        width: 20,
                        child: target == null
                            ? null
                            : Icon(
                                AppIcons.chevronRight,
                                size: 20,
                                weight: 700,
                                color: c.textMuted,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
