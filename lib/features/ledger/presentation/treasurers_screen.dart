import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/ledger/application/providers.dart';
import 'package:battleplan/features/ledger/presentation/ledger_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Treasurers at `/g/:groupId/ledger/treasurers` (LEDGER-2), the owner's:
/// who besides the owner sees the ledger, each at Read or Read and write,
/// with Add a treasurer, and a level changed or taken away at a tap.
/// Nobody else on the team sees who they are: no tag on anyone's card or
/// the roster.
class TreasurersScreen extends ConsumerWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  /// Changes [m]'s level, or takes it away, on the server.
  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    Membership m,
    LedgerLevel? level,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(ledgerRepositoryProvider).setAccess(groupId, m.uid, level);
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        level == null
            ? l10n.ledgerTreasurerRemoved(m.displayName)
            : l10n.ledgerTreasurerSet(
                m.displayName,
                ledgerLevelName(l10n, level),
              ),
      );
    } on AppFailure catch (e) {
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        e is PermissionDenied ? l10n.notAllowed : l10n.ledgerSaveFailed,
      );
    }
  }

  /// Add a treasurer: who, then at what level.
  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    List<Membership> candidates,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (candidates.isEmpty) {
      showAppSnackBar(context, l10n.ledgerTreasurerNoOne);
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
                l10n.ledgerTreasurerPick,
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
    final level = await _pickLevel(context, ref, who, null);
    if (level == null || !context.mounted) return;
    await _set(context, ref, who, level);
  }

  /// Read, or Read and write, for [m]; with [current], also Remove.
  Future<LedgerLevel?> _pickLevel(
    BuildContext context,
    WidgetRef ref,
    Membership m,
    LedgerLevel? current,
  ) => showCardDialog<LedgerLevel>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      final word = ref.read(duesWordProvider(groupId));
      return AlertDialog(
        title: Text(m.displayName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final level in LedgerLevel.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  level == current ? AppIcons.check : null,
                  semanticLabel: level == current ? l10n.ledgerLevelNow : null,
                ),
                title: Text(ledgerLevelName(l10n, level)),
                subtitle: Text(
                  level == LedgerLevel.read
                      ? l10n.ledgerLevelReadHelp
                      : l10n.ledgerLevelReadWriteHelp(word),
                ),
                onTap: () => Navigator.of(context).pop(level),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final manage = ref.watch(canManageTreasurersProvider(groupId));
    final archived =
        ref.watch(settledGroupProvider(groupId)).value?.isArchived ?? false;
    final back = backLabelFrom(context, l10n.ledgerTitle);
    if (!manage) {
      return GumdropScaffold(
        maxWidth: 560,
        title: l10n.ledgerTreasurers,
        backLabel: back,
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(l10n.notAllowed, style: ledgerMuted(c)),
        ),
      );
    }
    final treasurers = ref.watch(ledgerTreasurersProvider(groupId));
    final roster = ref.watch(rosterProvider(groupId));
    final Widget list;
    if (treasurers.hasError || roster.hasError) {
      list = LoadError(
        inline: true,
        onRetry: () => ref
          ..invalidate(ledgerTreasurersProvider(groupId))
          ..invalidate(rosterProvider(groupId)),
      );
    } else if (!treasurers.hasValue || !roster.hasValue) {
      list = const SkeletonList(rows: 3);
    } else {
      final people = {for (final m in roster.requireValue) m.uid: m};
      final levels = {for (final t in treasurers.requireValue) t.uid: t.level};
      final rows = [
        for (final t in treasurers.requireValue)
          if (people[t.uid] case final m?) (m, t.level),
      ]..sort((a, b) => a.$1.displayName.compareTo(b.$1.displayName));
      // Anyone on the team who has joined, but the owner, who always sees
      // it, and those already treasurers.
      final candidates = [
        for (final m in roster.requireValue)
          if (!m.pending &&
              m.role != MemberRole.owner &&
              !levels.containsKey(m.uid))
            m,
      ]..sort((a, b) => a.displayName.compareTo(b.displayName));
      list = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l10n.ledgerTreasurersNone, style: ledgerMuted(c)),
            )
          else
            PageRows(
              children: [
                for (final (m, level) in rows)
                  PageRow(
                    icon: AppIcons.treasurers,
                    title: m.displayName,
                    subtitle: ledgerLevelName(l10n, level),
                    onTap: archived
                        ? null
                        : () async {
                            final picked = await showCardSheet<_Change>(
                              context: context,
                              builder: (context) => _ChangeSheet(
                                name: m.displayName,
                                level: level,
                                word: ref.read(duesWordProvider(groupId)),
                              ),
                            );
                            if (picked == null || !context.mounted) return;
                            await _set(context, ref, m, picked.level);
                          },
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
                label: Text(l10n.ledgerTreasurerAdd),
              ),
            ),
          ],
        ],
      );
    }
    return GumdropScaffold(
      maxWidth: 560,
      title: l10n.ledgerTreasurers,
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
              Text(l10n.ledgerTreasurersLede, style: ledgerMuted(c)),
              const SizedBox(height: 8),
              Text(l10n.ledgerTreasurersLevels, style: ledgerMuted(c)),
              const SizedBox(height: 16),
              list,
            ],
          ),
        ),
      ),
    );
  }
}

/// A new level for a treasurer, or none.
typedef _Change = ({LedgerLevel? level});

/// A treasurer's sheet: Read, Read and write, or Remove as treasurer.
class _ChangeSheet extends StatelessWidget {
  const new({required this.name, required this.level, required this.word});

  final String name;
  final LedgerLevel level;

  /// The team's word for dues (#241).
  final String word;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(name, style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final l in LedgerLevel.values)
            ListTile(
              leading: Icon(
                l == level ? AppIcons.check : null,
                semanticLabel: l == level ? l10n.ledgerLevelNow : null,
              ),
              title: Text(ledgerLevelName(l10n, l)),
              subtitle: Text(
                l == LedgerLevel.read
                    ? l10n.ledgerLevelReadHelp
                    : l10n.ledgerLevelReadWriteHelp(word),
              ),
              // The level they have already: nothing to change.
              onTap: () =>
                  Navigator.of(context).pop(l == level ? null : (level: l)),
            ),
          ListTile(
            leading: Icon(
              AppIcons.delete,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(l10n.ledgerTreasurerRemove),
            onTap: () => Navigator.of(context).pop<_Change>((level: null)),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
