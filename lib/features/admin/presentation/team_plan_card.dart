import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// "Free", "Pro" or "Premium": a plan's name (#201), which only the Super
/// Admin Panel ever shows.
String planName(AppLocalizations l10n, TeamPlan plan) => switch (plan) {
  TeamPlan.free => l10n.adminPlanFree,
  TeamPlan.pro => l10n.adminPlanPro,
  TeamPlan.premium => l10n.adminPlanPremium,
};

/// A team's Plan card on its page in the panel (#201, the owner
/// 2026-12-20: "I want tiers of plans that are assigned to teams ... I
/// dont want any mention of there being tiers anywhere in the public
/// facing site or to anyone that isn't a super admin"): the plan the team
/// is on, picked from Free, Pro and Premium, with what each adds. Picking
/// another asks first, and says what leaving Premium turns off. The team
/// is read live, so the card and the Special edition theme card under it
/// follow the change. [onChanged] reads the panel's lists again.
class TeamPlanCard extends ConsumerWidget {
  const new({required this.group, this.onChanged, super.key});

  final Group group;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;

    Future<void> pick(TeamPlan plan) async {
      if (plan == group.plan) return;
      final name = planName(l10n, plan);
      final repo = ref.read(adminRepositoryProvider);
      final ok = await confirmAndRun(
        context,
        title: l10n.adminPlanSetTitle(group.name, name),
        // Leaving Premium takes away what it adds, so that's said first.
        message: group.hasPremium
            ? l10n.adminPlanLeavePremiumBody
            : plan == TeamPlan.premium
            ? l10n.adminPlanSetPremiumBody
            : l10n.adminPlanSetBody,
        confirmLabel: l10n.adminPlanSet(name),
        action: () => repo.setPlan(group.id, plan),
        done: l10n.adminPlanDone(group.name, name),
      );
      if (!ok) return;
      // A special edition that was on went off with Premium.
      ref.invalidate(adminSpecialTeamsProvider);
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
        for (final help in [
          l10n.adminPlanFreeHelp,
          l10n.adminPlanProHelp,
          l10n.adminPlanPremiumHelp,
        ])
          Text(help, style: text.bodySmall),
      ],
    );
  }
}
