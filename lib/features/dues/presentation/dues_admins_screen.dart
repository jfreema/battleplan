import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/dues/application/providers.dart';
import 'package:battleplan/features/dues/presentation/dues_widgets.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Who can be made a Dues Admin (DUES-6): anyone on the team who has
/// joined, but the owner and the admins, who run the dues already, and
/// those who are Dues Admins now ([current]); by name.
List<Membership> duesAdminCandidates(
  Iterable<Membership> roster,
  Set<UserId> current,
) => [
  for (final m in roster)
    if (!m.pending && !m.isAdmin && !current.contains(m.uid)) m,
]..sort((a, b) => a.displayName.compareTo(b.displayName));

/// Dues Admins at `/g/:groupId/dues/manage/admins` (DUES-6), the owner's,
/// from Manage dues: who runs the dues without being an admin (the owner, 2026-12-10:
/// "should be another role called "Dues Admin" that can see who owes what
/// and be able to assign dues or waive them"), with Add a Dues Admin, and
/// a tap to remove one. Nobody else on the team sees who they are: no tag
/// on anyone's card or the roster.
class DuesAdminsScreen extends ConsumerWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  /// Makes [m] a Dues Admin ([on]) or no longer one, on the server.
  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    Membership m, {
    required bool on,
  }) async {
    final l10n = AppLocalizations.of(context);
    final word = ref.read(duesWordProvider(groupId));
    try {
      await ref
          .read(duesRepositoryProvider)
          .setDuesAdmin(groupId, m.uid, on: on);
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        on
            ? l10n.duesAdminSet(word, m.displayName)
            : l10n.duesAdminRemoved(word, m.displayName),
      );
    } on AppFailure catch (e) {
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        e is PermissionDenied ? l10n.notAllowed : l10n.duesSaveFailed,
      );
    }
  }

  /// Add a Dues Admin: who.
  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    List<Membership> candidates,
  ) async {
    final l10n = AppLocalizations.of(context);
    final word = ref.read(duesWordProvider(groupId));
    if (candidates.isEmpty) {
      showAppSnackBar(context, l10n.duesAdminNoOne(word));
      return;
    }
    final who = await showCardSheet<Membership>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                l10n.duesAdminPick,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final m in candidates)
              ListTile(
                title: Text(m.displayName),
                onTap: () => Navigator.of(context).pop(m),
              ),
          ],
        ),
      ),
    );
    if (who == null || !context.mounted) return;
    await _set(context, ref, who, on: true);
  }

  /// Asks, then takes [m]'s Dues Admin away.
  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    Membership m,
  ) async {
    final l10n = AppLocalizations.of(context);
    final word = ref.read(duesWordProvider(groupId));
    final ok = await showConfirmDialog(
      context,
      title: m.displayName,
      message: l10n.duesAdminRemoveBody(word),
      confirmLabel: l10n.duesAdminRemove(word),
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await _set(context, ref, m, on: false);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final word = ref.watch(duesWordProvider(groupId));
    final manage = ref.watch(canManageDuesAdminsProvider(groupId));
    final group = ref.watch(settledGroupProvider(groupId)).value;
    final archived = group?.isArchived ?? false;
    final back = backLabelFrom(context, l10n.duesManage(word));
    if (!manage) {
      return GumdropScaffold(
        maxWidth: 560,
        title: l10n.duesAdmins(word),
        backLabel: back,
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: DuesQuiet(l10n.notAllowed),
        ),
      );
    }
    final admins = ref.watch(duesAdminsProvider(groupId));
    final roster = ref.watch(rosterProvider(groupId));
    final Widget list;
    if (admins.hasError || roster.hasError) {
      list = LoadError(
        inline: true,
        onRetry: () => ref
          ..invalidate(duesAdminsProvider(groupId))
          ..invalidate(rosterProvider(groupId)),
      );
    } else if (!admins.hasValue || !roster.hasValue) {
      list = const SkeletonList(rows: 3);
    } else {
      final people = {for (final m in roster.requireValue) m.uid: m};
      final current = admins.requireValue.toSet();
      // A record of someone who has left shows nothing: it counts for
      // nothing either, and the server takes it away as they go.
      final rows = [for (final uid in current) ?people[uid]]
        ..sort((a, b) => a.displayName.compareTo(b.displayName));
      final candidates = duesAdminCandidates(roster.requireValue, current);
      list = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isEmpty)
            DuesQuiet(l10n.duesAdminsNone(word))
          else
            PageRows(
              children: [
                for (final m in rows)
                  PageRow(
                    icon: AppIcons.duesAdmins,
                    title: m.displayName,
                    // An admin now as well: they run the dues either way.
                    subtitle: m.role == MemberRole.admin
                        ? l10n.roleAdmin
                        : null,
                    chevron: false,
                    onTap: archived
                        ? null
                        : () => unawaited(_remove(context, ref, m)),
                  ),
              ],
            ),
          if (!archived) ...[
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: () => unawaited(_add(context, ref, candidates)),
                icon: const Icon(AppIcons.add),
                label: Text(l10n.duesAdminAdd(word)),
              ),
            ),
          ],
        ],
      );
    }
    return GumdropScaffold(
      maxWidth: 560,
      title: l10n.duesAdmins(word),
      backLabel: back,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              20,
              6,
              20,
              32,
            ).aboveSystemBar(context),
            children: [
              DuesQuiet(l10n.duesAdminsLede(word)),
              DuesQuiet(l10n.duesAdminsAdminsToo(word)),
              const SizedBox(height: 8),
              list,
            ],
          ),
        ),
      ),
    );
  }
}
