import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/logging.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/scheme_swatch.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/admin/application/providers.dart'
    show themeOverridesProvider;
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/special_edition.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The first row of a team's Color scheme (SET-2): "Team default (Navy)"
/// when its admins set one, else "Your default (Dark)", my own.
String schemeDefaultLabel(
  AppLocalizations l10n, {
  required bool isGroup,
  required TeamScheme? teamDefault,
  required TeamScheme mine,
}) => teamDefault == null
    ? l10n.colorSchemeYourDefault(mine.label(l10n))
    : isGroup
    ? l10n.colorSchemeGroupDefault(teamDefault.label(l10n))
    : l10n.colorSchemeTeamDefault(teamDefault.label(l10n));

/// Picks a color scheme (SET-2): my default at `/teams/scheme`, or how I see
/// one team at `/g/:groupId/scheme`. A tap applies it at once; the checked
/// row does nothing.
///
/// For a team, the first row is its default (owner's request 2026-11-08):
/// the team's, set by its admins, or mine when they haven't set one. It's
/// checked while I have no pick of my own; tapping it takes my pick back,
/// so later changes to the default reach me. Only tapping one of the five
/// saves a pick.
///
/// While a special edition scheme is on for the team (#200), the first row
/// is that scheme, "Special edition, for a limited time", and it's checked
/// until I pick another: a pick of mine from before it was turned on is
/// kept but doesn't count, and comes back when the special edition ends.
/// A pick made now is saved as made over it, so it shows.
class ColorSchemeScreen extends ConsumerWidget {
  /// My default: Teams, Profile, and every team I haven't picked for.
  const new defaultScheme({super.key}) : groupId = null;

  /// How I see [groupId]: the team's default, or my own pick.
  const new team(GroupId this.groupId, {super.key});

  final GroupId? groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final text = Theme.of(context).textTheme;
    final id = groupId;
    // A super admin viewing a team they aren't on has no membership to save
    // a pick on: back to Team settings (the router does this too, once their
    // teams have loaded).
    if (id != null && ref.watch(viewingAsSuperAdminProvider(id))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/g/${id.value}/info');
      });
      return const Scaffold();
    }
    final group = id == null ? null : ref.watch(settledGroupProvider(id)).value;
    final isGroup = group?.isGroup ?? false;
    // Each pick as the Boot Camp Mix scheme it's drawn in (#85), so a pick
    // the app no longer offers checks its closest; a saved theme that isn't
    // there counts as none.
    final themes = ref.watch(themeOverridesProvider);
    final mine =
        (usableScheme(ref.watch(defaultSchemeControllerProvider), themes) ??
                defaultTeamScheme)
            .look;
    // The team's special edition scheme while one is on (#200): its
    // default for now, over the one its admins set.
    final special = group?.specialScheme;
    final teamDefault =
        special ?? usableScheme(group?.colorScheme, themes)?.look;
    // My explicit pick for this team, or null when I follow the default:
    // while a special edition scheme is on, only a pick made since.
    final membership = id == null ? null : ref.watch(myMembershipProvider(id));
    final pick = id == null
        ? mine
        : usableScheme(
            group == null ? membership?.colorScheme : group.pickOf(membership),
            themes,
          )?.look;
    final title = id == null ? l10n.defaultColorScheme : l10n.colorScheme;
    final lede = id == null
        ? l10n.defaultColorSchemeLede
        : isGroup
        ? l10n.colorSchemeGroupLede(group?.name ?? '')
        : l10n.colorSchemeTeamLede(group?.name ?? '');
    final note = id == null
        ? l10n.defaultColorSchemeNote
        : special != null
        ? l10n.colorSchemeNoteSpecial
        : teamDefault == null
        ? l10n.colorSchemeNoteNoTeamDefault
        : l10n.colorSchemeNote;

    // My default while I've picked none is only the platform's, or the
    // app's (#142): tapping it makes it mine, so it stays if that changes.
    final unpicked =
        id == null &&
        ref.watch(myProfileProvider.select((p) => p.value?.pickedScheme)) ==
            null;

    // [scheme] null takes my pick back (a team only).
    Future<void> choose(TeamScheme? scheme) async {
      if (scheme == pick && !unpicked) return;
      final messenger = ScaffoldMessenger.of(context);
      try {
        if (id == null) {
          if (scheme == null) return;
          await ref.read(defaultSchemeControllerProvider.notifier).set(scheme);
        } else {
          final uid = ref.read(authUserProvider).value?.uid;
          if (uid == null) return;
          final members = ref.read(memberRepositoryProvider);
          await (scheme == null
              ? members.clearMyColorScheme(id, UserId(uid))
              : members.setMyColorScheme(
                  id,
                  UserId(uid),
                  scheme,
                  // Over the special edition scheme, while one is on.
                  over: group?.specialSchemeSince,
                ));
        }
      } on Object catch (e) {
        Log.warn('Color scheme save failed', e);
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.colorSchemeSaveFailed)),
        );
      }
    }

    return GumdropScaffold(
      maxWidth: 560,
      title: title,
      // Teams or Profile open the default (#28); each names itself.
      backLabel: id == null
          ? backLabelFrom(context, l10n.tabTeams)
          : isGroup
          ? l10n.groupSettings
          : l10n.teamSettings,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            // Level with the title.
            padding: const EdgeInsets.fromLTRB(
              Space.page,
              6,
              Space.page,
              Space.xl,
            ).aboveSystemBar(context),
            children: [
              Text(
                lede,
                style: text.bodyMedium?.copyWith(
                  fontSize: 16,
                  height: 22 / 16,
                  fontWeight: AppFonts.reading,
                  color: c.textMutedOnPage,
                ),
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: c.divider),
              if (id != null) ...[
                SchemeRow(
                  scheme: teamDefault ?? mine,
                  title: schemeDefaultLabel(
                    l10n,
                    isGroup: isGroup,
                    teamDefault: teamDefault,
                    mine: mine,
                  ),
                  subtitle: special != null
                      ? l10n.colorSchemeSpecialSubtitle
                      : teamDefault == null
                      ? (isGroup
                            ? l10n.colorSchemeYourDefaultSubtitleGroup
                            : l10n.colorSchemeYourDefaultSubtitle)
                      : l10n.colorSchemeTeamDefaultSubtitle,
                  selected: pick == null,
                  onTap: () => unawaited(choose(null)),
                ),
                Container(height: 1, color: c.divider),
              ],
              for (final scheme in ThemeCatalog.available) ...[
                SchemeRow(
                  scheme: scheme,
                  title: scheme.label(l10n),
                  subtitle: scheme.shortLabel(l10n),
                  selected: scheme == pick,
                  onTap: () => unawaited(choose(scheme)),
                ),
                Container(height: 1, color: c.divider),
              ],
              const SizedBox(height: 16),
              Text(
                note,
                style: text.bodyMedium?.copyWith(
                  fontSize: 16,
                  height: 22 / 16,
                  fontWeight: AppFonts.reading,
                  color: c.textMutedOnPage,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row with a scheme's swatch, a title and a line under it: a scheme in
/// the picker ([selected] checks it), or the Default color scheme row on
/// Teams (a chevron).
class SchemeRow extends StatelessWidget {
  const new({
    required this.scheme,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.selected,
    super.key,
  });

  final TeamScheme scheme;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Null for a row that opens something (a chevron); otherwise whether
  /// it's the picked one (a check).
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final text = Theme.of(context).textTheme;
    final picked = selected;
    final row = FocusRingInk(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 69),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              SchemeSwatch(scheme),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: text.bodyLarge?.copyWith(
                        fontSize: 16,
                        height: 21 / 16,
                        fontWeight: AppFonts.bold,
                        color: c.textOnPage,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        fontSize: 16,
                        height: 22 / 16,
                        fontWeight: AppFonts.reading,
                        color: c.textMutedOnPage,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              if (picked == null)
                Icon(
                  AppIcons.chevronRight,
                  size: 20,
                  weight: 700,
                  color: c.textMutedOnPage,
                )
              else
                SizedBox(
                  width: 22,
                  child: picked
                      ? Icon(
                          AppIcons.check,
                          size: 22,
                          weight: 800,
                          color: c.you.text,
                        )
                      : null,
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) {
      return Semantics(
        button: true,
        label: '$title, $subtitle',
        onTap: onTap,
        excludeSemantics: true,
        child: row,
      );
    }
    return Semantics(
      button: true,
      selected: picked,
      inMutuallyExclusiveGroup: true,
      label: '$title, $subtitle',
      onTap: onTap,
      excludeSemantics: true,
      child: row,
    );
  }
}
