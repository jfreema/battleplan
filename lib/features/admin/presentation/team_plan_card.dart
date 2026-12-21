import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/text_lists.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/groups/groups.dart' show formatBytes;
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "Free", "Pro" or "Premium": a plan's name (#201), which only the Super
/// Admin Panel ever shows.
String planName(AppLocalizations l10n, TeamPlan plan) => switch (plan) {
  TeamPlan.free => l10n.adminPlanFree,
  TeamPlan.pro => l10n.adminPlanPro,
  TeamPlan.premium => l10n.adminPlanPremium,
};

/// A feature's name on the Plans page (#205): "Special edition themes".
String planFeatureName(AppLocalizations l10n, PlanFeature feature) =>
    switch (feature) {
      PlanFeature.specialSchemes => l10n.adminPlanSpecialSchemes,
      PlanFeature.pesterMode => l10n.pesterMode,
    };

/// A feature's name inside a sentence (#205): "special edition themes".
String planFeatureInSentence(AppLocalizations l10n, PlanFeature feature) =>
    switch (feature) {
      PlanFeature.specialSchemes => l10n.adminPlanSpecialSchemesInSentence,
      PlanFeature.pesterMode => l10n.pesterMode,
    };

/// A plan's features inside a sentence (#205): "special edition themes
/// and Pester mode", or "no extra features".
String planFeaturesInSentence(AppLocalizations l10n, PlanSettings settings) {
  final names = [
    for (final f in PlanFeature.values)
      if (settings.has(f)) planFeatureInSentence(l10n, f),
  ];
  return names.isEmpty
      ? l10n.adminPlanNoFeaturesInSentence
      : joinAnd(l10n, names);
}

/// A plan's features in a line (#205): "Has special edition themes and
/// Pester mode.", or that it has none.
String planFeaturesLine(AppLocalizations l10n, PlanSettings settings) =>
    settings.features.isEmpty
    ? l10n.adminPlanNoFeatures
    : l10n.adminPlanFeaturesLine(planFeaturesInSentence(l10n, settings));

/// The platform's default storage per team in MB (ADMIN-7), which a plan
/// with none of its own follows.
int platformStorageMb(WidgetRef ref) =>
    ref.watch(appConfigProvider).value?.defaultStorageQuotaMb ??
    Limits.defaultStorageQuotaMb;

/// What putting [group] on [plan] does (#201, #205), for the question
/// before it: what it loses that's on now, what it gains, its storage
/// limit when it follows the plan's, its players limit when that's
/// another, and that nobody's told.
String planChangeBody(
  AppLocalizations l10n,
  Group group,
  TeamPlan plan,
  Plans plans,
  int platformMb,
) {
  final from = plans.of(group.plan);
  final to = plans.of(plan);
  bool gains(PlanFeature f) => to.has(f) && !from.has(f);
  final toMb = to.storageMbOr(platformMb);
  return [
    if (!to.has(PlanFeature.specialSchemes) && group.specialScheme != null)
      l10n.adminPlanLosesSpecial,
    if (!to.has(PlanFeature.pesterMode) && group.pesterMode)
      l10n.adminPlanLosesPester,
    if (gains(PlanFeature.specialSchemes)) l10n.adminPlanGainsSpecial,
    // Only a team, not a basic group, has Pester mode.
    if (gains(PlanFeature.pesterMode) && group.hasPlayers)
      l10n.adminPlanGainsPester,
    // A team a super admin gave its own limit keeps it (STORE-6).
    if (!group.storageQuotaCustom &&
        toMb != from.storageMbOr(platformMb) &&
        toMb * bytesPerMb != group.storageQuotaBytes)
      l10n.adminPlanStorageChange(formatBytes(toMb * bytesPerMb)),
    if (group.hasPlayers && to.playersMax != from.playersMax)
      l10n.adminPlanPlayersChange(to.playersMax),
    l10n.adminPlanSetBody,
  ].join(' ');
}

/// A team's Plan card on its page in the panel (#201, the owner
/// 2026-12-20: "I want tiers of plans that are assigned to teams ... I
/// dont want any mention of there being tiers anywhere in the public
/// facing site or to anyone that isn't a super admin"): the plan the team
/// is on, picked from Free, Pro and Premium, with what each has now (#205)
/// and a button to Plans, where that's changed. Picking another asks
/// first, saying what the move turns off, gives and changes. The team is
/// read live, so the card and the Special edition theme card under it
/// follow the change. [onChanged] reads the panel's lists again.
class TeamPlanCard extends ConsumerWidget {
  const new({required this.group, this.onChanged, super.key});

  final Group group;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final plans = ref.watch(plansProvider);
    final platformMb = platformStorageMb(ref);

    Future<void> pick(TeamPlan plan) async {
      if (plan == group.plan) return;
      final name = planName(l10n, plan);
      final repo = ref.read(adminRepositoryProvider);
      final ok = await confirmAndRun(
        context,
        title: l10n.adminPlanSetTitle(group.name, name),
        message: planChangeBody(l10n, group, plan, plans, platformMb),
        confirmLabel: l10n.adminPlanSet(name),
        action: () => repo.setPlan(group.id, plan),
        done: l10n.adminPlanDone(group.name, name),
      );
      if (!ok) return;
      // A special edition that was on may have gone off with the move,
      // and the counts on Plans moved.
      ref
        ..invalidate(adminSpecialTeamsProvider)
        ..invalidate(adminPlanCountsProvider);
      onChanged?.call();
    }

    return AdminSectionCard(
      title: l10n.adminPlanTitle,
      children: [
        Text(l10n.adminPlanIntro),
        const SizedBox(height: Space.sm),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final plan in TeamPlan.values)
              ChoiceChip(
                key: ValueKey('plan-${plan.value}'),
                label: Text(planName(l10n, plan)),
                selected: group.plan == plan,
                onSelected: (_) => unawaited(pick(plan)),
              ),
          ],
        ),
        const SizedBox(height: Space.sm),
        // What each plan has now (#205).
        for (final plan in TeamPlan.values)
          Text(
            l10n.adminPlanSummary(
              planName(l10n, plan),
              planFeaturesInSentence(l10n, plans.of(plan)),
              plans.of(plan).playersMax,
              plans.of(plan).rsvpEmailsPerDay,
              formatBytes(plans.of(plan).storageMbOr(platformMb) * bytesPerMb),
            ),
            key: ValueKey('plan-summary-${plan.value}'),
            style: text.bodySmall,
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => unawaited(context.push(AdminSection.plans.path)),
            child: Text(l10n.adminPlanChangePlans),
          ),
        ),
      ],
    );
  }
}
