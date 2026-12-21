import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/admin/presentation/team_plan_card.dart';
import 'package:battleplan/features/admin/presentation/theme_editor_screen.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Asks, then turns the special edition [scheme] on for a team, or off
/// (#200, the owner 2026-12-20: "allow super admins to make them available
/// to teams temporarily"), and says how it went. Returns whether it was
/// done. The lists that show which teams have one are read again.
Future<bool> turnSpecialScheme(
  BuildContext context,
  WidgetRef ref, {
  required GroupId id,
  required String name,
  required TeamScheme scheme,
  required bool on,
}) async {
  final l10n = AppLocalizations.of(context);
  final label = scheme.label(l10n);
  final repo = ref.read(adminRepositoryProvider);
  final ok = await confirmAndRun(
    context,
    title: on
        ? l10n.adminSpecialTurnOnTitle(label, name)
        : l10n.adminSpecialTurnOffTitle(label, name),
    message: on
        ? l10n.adminSpecialTurnOnBody(label)
        : l10n.adminSpecialTurnOffBody,
    confirmLabel: on ? l10n.adminSpecialTurnOn : l10n.adminSpecialTurnOff,
    action: () => repo.setSpecialScheme(id, on ? scheme : null),
    done: on
        ? l10n.adminSpecialTurnedOn(label, name)
        : l10n.adminSpecialTurnedOff(label, name),
  );
  if (ok) ref.invalidate(adminSpecialTeamsProvider);
  return ok;
}

/// Themes' second card (#200, the owner 2026-12-20: "a list of themes that
/// only a super admin can see"): the special edition schemes, which no
/// picker offers, each with its colors and how many teams it's on for. A
/// tap opens its page, where it's turned on and off.
class SpecialThemesCard extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final teams = ref.watch(adminSpecialTeamsProvider).value;
    return AdminSectionCard(
      title: l10n.adminSpecialThemes,
      children: [
        Text(l10n.adminSpecialThemesIntro),
        const SizedBox(height: Space.sm),
        for (final scheme in specialEditionSchemes)
          ListTile(
            key: ValueKey('special-${scheme.value}'),
            contentPadding: EdgeInsets.zero,
            leading: PaletteStrip(SchemeRoles.builtIn(scheme).palette),
            title: Text(scheme.label(l10n)),
            // How many teams it's on for, once that's read.
            subtitle: teams == null
                ? null
                : Text(
                    l10n.adminSpecialOnCount(
                      teams.where((t) => t.scheme == scheme).length,
                    ),
                  ),
            trailing: const Icon(AppIcons.chevronRight),
            onTap: () => context.go('/admin/themes/special/${scheme.value}'),
          ),
      ],
    );
  }
}

/// One special edition scheme (#200): a picture of it, the teams it's on
/// for, each with Turn off, and Turn on for a team, which finds a team by
/// name. Turning it on shows the team in it for everyone, over the team's
/// own default and each member's pick from before; turning it off puts
/// those back, since nothing of theirs was changed.
class AdminSpecialThemeScreen extends ConsumerWidget {
  const new({required this.scheme, super.key});

  /// One of [specialEditionSchemes].
  final TeamScheme scheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final teams = ref.watch(adminSpecialTeamsProvider);
    final on = [
      for (final t in teams.value ?? const <AdminSpecialTeam>[])
        if (t.scheme == scheme) t,
    ];

    Future<void> turnOn() async {
      final team = await showCardDialog<AdminTeamRow>(
        context: context,
        builder: (_) => _TeamPicker(on: {for (final t in on) t.id}),
      );
      if (team == null || !context.mounted) return;
      await turnSpecialScheme(
        context,
        ref,
        id: team.id,
        name: team.name,
        scheme: scheme,
        on: true,
      );
    }

    return AdminScaffold(
      section: AdminSection.themes,
      title: scheme.label(l10n),
      body: AdminBody(
        maxWidth: 720,
        children: [
          Text(l10n.adminSpecialThemeIntro, style: text.bodyMedium),
          const SizedBox(height: Space.lg),
          Center(
            child: CampThemePreview(
              palette: SchemeRoles.builtIn(scheme).palette,
            ),
          ),
          const SizedBox(height: Space.lg),
          AdminSectionCard(
            title: l10n.adminSpecialTeamsTitle,
            children: [
              switch (teams) {
                AsyncValue(hasValue: true) when on.isEmpty => Text(
                  l10n.adminSpecialNoTeams,
                ),
                AsyncValue(hasValue: true) => Column(
                  children: [
                    for (final t in on)
                      ListTile(
                        key: ValueKey('special-team-${t.id.value}'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.name),
                        subtitle: Text(
                          l10n.adminSpecialSince(
                            adminDate(
                              l10n,
                              t.since,
                              zone: ViewerZone.of(context),
                            ),
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: () => unawaited(
                            turnSpecialScheme(
                              context,
                              ref,
                              id: t.id,
                              name: t.name,
                              scheme: scheme,
                              on: false,
                            ),
                          ),
                          child: Text(l10n.adminSpecialTurnOff),
                        ),
                        // The team's own page in the panel.
                        onTap: () => unawaited(
                          context.push('/admin/teams/${t.id.value}'),
                        ),
                      ),
                  ],
                ),
                AsyncError() => LoadError(
                  inline: true,
                  onRetry: () => ref.invalidate(adminSpecialTeamsProvider),
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
              const SizedBox(height: Space.sm),
              FilledButton.icon(
                onPressed: () => unawaited(turnOn()),
                icon: const Icon(AppIcons.add),
                label: Text(l10n.adminSpecialTurnOnForTeam),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Finds a team by name to turn a special edition scheme on for (#200):
/// the newest teams until something is typed, then the teams whose names
/// start with it, as the Teams list searches. A team it's already on for
/// says so and can't be picked, and neither can one that isn't on
/// Premium, which the special editions come with (#201).
class _TeamPicker extends ConsumerStatefulWidget {
  const new({required this.on});

  /// The teams the scheme is already on for.
  final Set<GroupId> on;

  @override
  ConsumerState<_TeamPicker> createState() => _TeamPickerState();
}

class _TeamPickerState extends ConsumerState<_TeamPicker> {
  final _search = TextEditingController();
  Timer? _wait;
  var _query = const AdminTeamQuery();

  @override
  void dispose() {
    _wait?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Searches once the typing stops for a moment.
  void _typed(String value) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = AdminTeamQuery(query: value.trim()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final teams = ref.watch(adminTeamsProvider(_query));
    final plans = ref.watch(plansProvider);
    return AlertDialog(
      title: Text(l10n.adminSpecialPickTeam),
      content: SizedBox(
        width: 420,
        height: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _search,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.adminSearchTeams,
                prefixIcon: const Icon(AppIcons.search),
              ),
              onChanged: _typed,
            ),
            const SizedBox(height: Space.sm),
            Expanded(
              child: switch (teams) {
                AsyncValue(:final AdminList<AdminTeamRow> value)
                    when value.items.isEmpty =>
                  Center(child: Text(l10n.adminNoTeams)),
                AsyncValue(:final AdminList<AdminTeamRow> value) => ListView(
                  children: [
                    for (final t in value.items)
                      ListTile(
                        key: ValueKey('pick-team-${t.id.value}'),
                        contentPadding: EdgeInsets.zero,
                        enabled:
                            !widget.on.contains(t.id) &&
                            plans.of(t.plan).has(PlanFeature.specialSchemes),
                        title: Text(t.name),
                        subtitle: Text(
                          widget.on.contains(t.id)
                              ? l10n.adminSpecialAlreadyOn
                              : plans.of(t.plan).has(PlanFeature.specialSchemes)
                              ? t.ownerName
                              : l10n.adminSpecialNotInPlan(
                                  planName(l10n, t.plan),
                                ),
                        ),
                        onTap: () => Navigator.of(context).pop(t),
                      ),
                  ],
                ),
                AsyncError() => LoadError(
                  inline: true,
                  onRetry: () => ref.invalidate(adminTeamsProvider(_query)),
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}

/// A team's Special edition theme card on its page in the panel (#200):
/// which special edition scheme is on for it and since when, with Turn
/// off; or none, with a button to turn each one on. They come with a plan
/// that has them (#201; Premium as the app ships, #205): a team on another
/// plan has no buttons, and is told to change its plan, or the plan.
class TeamSpecialThemeCard extends ConsumerWidget {
  const new({required this.group, super.key});

  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final on = group.specialScheme;
    // They come with a plan that has them (#201, #205).
    final hasThem = group
        .planIn(ref.watch(plansProvider))
        .has(PlanFeature.specialSchemes);

    Future<void> turn(TeamScheme scheme, {required bool on}) =>
        turnSpecialScheme(
          context,
          ref,
          id: group.id,
          name: group.name,
          scheme: scheme,
          on: on,
        );

    return AdminSectionCard(
      title: l10n.adminSpecialCardTitle,
      children: [
        Text(
          on == null
              ? hasThem
                    ? l10n.adminSpecialNone
                    : l10n.adminSpecialNeedsPlan(planName(l10n, group.plan))
              : l10n.adminSpecialOnSince(
                  on.label(l10n),
                  adminDate(
                    l10n,
                    group.specialSchemeSince,
                    zone: ViewerZone.of(context),
                  ),
                ),
        ),
        const SizedBox(height: Space.sm),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            if (on != null)
              OutlinedButton.icon(
                onPressed: () => unawaited(turn(on, on: false)),
                icon: const Icon(AppIcons.colorScheme),
                label: Text(l10n.adminSpecialTurnOffNamed(on.label(l10n))),
              )
            else if (hasThem)
              for (final scheme in specialEditionSchemes)
                OutlinedButton.icon(
                  key: ValueKey('special-on-${scheme.value}'),
                  onPressed: () => unawaited(turn(scheme, on: true)),
                  icon: const Icon(AppIcons.colorScheme),
                  label: Text(l10n.adminSpecialTurnOnNamed(scheme.label(l10n))),
                ),
          ],
        ),
      ],
    );
  }
}
