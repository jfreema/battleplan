import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Every Dues and ledger screen, behind its feature's switch (TEAM-17): the
/// screen itself while the feature is on, and "turned off" while it's off,
/// for everyone, super admins too, so a link or a screen left open shows
/// nothing of it. Admins are told where to turn it back on, and that
/// everything in it is still there; nothing is deleted either way.
///
/// The screen shows while the team loads, as it did before the switches,
/// and handles its own loading.
class TeamFeatureGate extends ConsumerWidget {
  const new({
    required this.groupId,
    required this.feature,
    required this.child,
    super.key,
  });

  final GroupId groupId;
  final TeamFeature feature;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(settledGroupProvider(groupId)).value;
    if (group == null || group.has(feature)) return child;
    final l10n = AppLocalizations.of(context);
    final isGroup = group.isGroup;
    final admin =
        (ref.watch(myMembershipProvider(groupId))?.isAdmin ?? false) ||
        ref.watch(authUserProvider.select((a) => a.value?.isSuperAdmin)) ==
            true;
    final off = switch (feature) {
      TeamFeature.dues =>
        isGroup
            ? l10n.featureDuesOffGroup(group.duesWord)
            : l10n.featureDuesOff(group.duesWord),
      TeamFeature.ledger =>
        isGroup ? l10n.featureLedgerOffGroup : l10n.featureLedgerOff,
    };
    final hint = isGroup ? l10n.featureOffAdminGroup : l10n.featureOffAdmin;
    return GumdropScaffold(
      maxWidth: 560,
      title: switch (feature) {
        TeamFeature.dues => l10n.duesTitle(group.duesWord),
        TeamFeature.ledger => l10n.ledgerTitle,
      },
      // Both are opened from the Team tab's card (SPEC §5.3).
      backLabel: backLabelFrom(
        context,
        isGroup ? l10n.groupPeople : l10n.tabTeam,
      ),
      body: EmptyState(
        icon: switch (feature) {
          TeamFeature.dues => AppIcons.payments,
          TeamFeature.ledger => AppIcons.ledger,
        },
        message: admin ? '$off $hint' : off,
      ),
    );
  }
}
