import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/dues/domain/due.dart' show dayKey;
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/ledger/application/providers.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:battleplan/features/ledger/presentation/ledger_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What the Ledger's menu picked.
enum _LedgerMenu { export, treasurers }

/// The ledger at `/g/:groupId/ledger` (LEDGER-1), for the team's owner and
/// the treasurers the owner adds: the balance, money in and money out at
/// the top, then every line by month, newest first, each month with its
/// own totals. Filter chips pick money in, money out, or a category, with
/// that pick's totals; Show removed brings back removed lines, struck
/// through. Writers add entries; the menu has Export CSV and, for the
/// owner, Treasurers. Anyone else is told it isn't theirs to see, and
/// never what's in it.
class LedgerScreen extends ConsumerWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final group = ref.watch(settledGroupProvider(groupId)).value;
    final level = ref.watch(myLedgerLevelProvider(groupId));
    final canWrite = ref.watch(canWriteLedgerProvider(groupId));
    final manage = ref.watch(canManageTreasurersProvider(groupId));
    final isGroup = group?.isGroup ?? false;
    final back = backLabelFrom(
      context,
      isGroup ? l10n.groupPeople : l10n.tabTeam,
    );
    // Until my records load, a treasurer looks like nobody; wait for them.
    final records = ref.watch(myLedgerRecordsProvider);
    // The roster, kept loaded for the CSV's names.
    ref.watch(rosterProvider(groupId));
    if (level == null) {
      return GumdropScaffold(
        maxWidth: 560,
        title: l10n.ledgerTitle,
        backLabel: back,
        body: records.isLoading || group == null
            ? const SkeletonList()
            : EmptyState(icon: AppIcons.ledger, message: l10n.notAllowed),
      );
    }
    return GumdropScaffold(
      maxWidth: 560,
      title: l10n.ledgerTitle,
      backLabel: back,
      actions: [
        PopupMenuButton<_LedgerMenu>(
          tooltip: l10n.ledgerMenu,
          icon: const Icon(AppIcons.more),
          onSelected: (v) => switch (v) {
            _LedgerMenu.export => unawaited(
              exportLedger(context, ref, groupId, group?.name ?? ''),
            ),
            _LedgerMenu.treasurers => unawaited(
              context.push('/g/${groupId.value}/ledger/treasurers'),
            ),
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: _LedgerMenu.export,
              child: Text(l10n.ledgerExport),
            ),
            if (manage)
              PopupMenuItem(
                value: _LedgerMenu.treasurers,
                child: Text(l10n.ledgerTreasurers),
              ),
          ],
        ),
      ],
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () =>
                  unawaited(context.push('/g/${groupId.value}/ledger/new')),
              icon: const Icon(AppIcons.add),
              label: Text(l10n.ledgerAdd),
            )
          : null,
      body: _LedgerList(
        groupId: groupId,
        canWrite: canWrite,
        owner:
            ref.watch(myMembershipProvider(groupId))?.role == MemberRole.owner,
      ),
    );
  }
}

class _LedgerList extends ConsumerWidget {
  const new({
    required this.groupId,
    required this.canWrite,
    required this.owner,
  });

  final GroupId groupId;
  final bool canWrite;

  /// The team's owner, who adds the treasurers.
  final bool owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final lines = ref.watch(ledgerLinesProvider(groupId));
    final summary = ref.watch(ledgerSummaryProvider(groupId)).value;
    // Unpaid dues only while Dues are turned on (TEAM-17); the server
    // keeps the total either way, for when they're back.
    final duesOn = ref.watch(
      settledGroupProvider(groupId)
          .select((g) => g.value?.has(TeamFeature.dues) ?? false),
    );
    final filter = ref.watch(ledgerFilterOptionsProvider(groupId));
    final options = ref.read(ledgerFilterOptionsProvider(groupId).notifier);
    final shown = lines.entries.where(filter.shows).toList();
    final months = ledgerMonths(shown);
    final picked = filter.direction != null || filter.category != null;
    final pickedTotals = ledgerTotals(shown);
    // The oldest month on screen may go on past the lines loaded so far:
    // its totals wait for the rest.
    final partial = !lines.reachedEnd && months.isNotEmpty
        ? months.last.month
        : null;

    Widget chip(String label, {required bool selected, VoidCallback? onTap}) =>
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) => onTap?.call(),
          ),
        );

    final children = <Widget>[
      Text(
        owner ? l10n.ledgerLede : l10n.ledgerLedeRead,
        style: ledgerMuted(c),
      ),
      const SizedBox(height: 16),
      LedgerTotalsPanel(
        summary: duesOn
            ? summary ?? const LedgerSummary()
            : (summary ?? const LedgerSummary()).copyWith(
                duesUnpaidCents: null,
              ),
      ),
      const SizedBox(height: 16),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            chip(
              l10n.ledgerFilterAll,
              selected: !picked,
              onTap: () => options.setDirection(null),
            ),
            chip(
              l10n.ledgerMoneyIn,
              selected: filter.direction == LedgerDirection.moneyIn,
              onTap: () => options.setDirection(LedgerDirection.moneyIn),
            ),
            chip(
              l10n.ledgerMoneyOut,
              selected: filter.direction == LedgerDirection.moneyOut,
              onTap: () => options.setDirection(LedgerDirection.moneyOut),
            ),
            for (final cat in LedgerCategory.values)
              chip(
                ledgerCategoryName(l10n, cat),
                selected: filter.category == cat,
                onTap: () => options.setCategory(cat),
              ),
          ],
        ),
      ),
      if (picked) ...[
        const SizedBox(height: 8),
        Text(
          l10n.ledgerPickedTotals(
            ledgerMoney(l10n, pickedTotals.inCents),
            ledgerMoney(l10n, pickedTotals.outCents),
          ),
          style: ledgerMuted(c),
        ),
      ],
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.ledgerShowRemoved),
        value: filter.showRemoved,
        onChanged: (v) => options.setShowRemoved(value: v),
      ),
    ];

    if (lines.loading) {
      children.add(const SkeletonList());
    } else if (lines.failed && lines.entries.isEmpty) {
      children.add(
        LoadError(
          inline: true,
          onRetry: () => ref.invalidate(ledgerLinesProvider(groupId)),
        ),
      );
    } else if (months.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            lines.entries.isEmpty
                ? (canWrite ? l10n.ledgerEmpty : l10n.ledgerEmptyRead)
                : l10n.ledgerNoneShown,
            style: ledgerMuted(c),
          ),
        ),
      );
    } else {
      for (final m in months) {
        final totals = ledgerTotals(m.entries);
        children
          ..add(const SizedBox(height: 12))
          ..add(
            _MonthHeading(
              month: m.month,
              totals: m.month == partial ? null : totals,
            ),
          );
        for (final (i, e) in m.entries.indexed) {
          children.add(
            PageListRow(
              index: i,
              child: LedgerRow(
                entry: e,
                onTap: () => unawaited(
                  context.push('/g/${groupId.value}/ledger/${e.id}'),
                ),
              ),
            ),
          );
        }
      }
      if (!lines.reachedEnd) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Center(
              child: lines.loadingMore
                  ? const CircularProgressIndicator()
                  : TextButton(
                      onPressed: () => unawaited(
                        ref
                            .read(ledgerLinesProvider(groupId).notifier)
                            .loadMore()
                            .catchError((Object _) {
                              if (context.mounted) {
                                showAppSnackBar(context, l10n.loadMoreFailed);
                              }
                            }),
                      ),
                      child: Text(l10n.ledgerLoadMore),
                    ),
            ),
          ),
        );
      }
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          // Clear of Add entry at the end.
          padding: EdgeInsets.fromLTRB(20, 6, 20, canWrite ? 96 : 32),
          children: children,
        ),
      ),
    );
  }
}

/// A month's heading (LEDGER-1): "December 2026", and "$300 in · $125.50
/// out · net $174.50" once all its lines are loaded.
class _MonthHeading extends StatelessWidget {
  const new({required this.month, required this.totals});

  final String month;
  final LedgerTotals? totals;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final t = totals;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              ledgerMonthName(l10n, month),
              style: TextStyle(
                fontFamily: AppFonts.body,
                fontWeight: AppFonts.bold,
                fontSize: 17,
                height: 22 / 17,
                color: c.textOnPage,
              ),
            ),
            if (t != null)
              Text(
                l10n.ledgerMonthTotals(
                  ledgerMoney(l10n, t.inCents),
                  ledgerMoney(l10n, t.outCents),
                  ledgerBalance(l10n, t.inCents - t.outCents),
                ),
                style: ledgerMuted(c).copyWith(fontSize: 14),
              ),
          ],
        ),
      ),
    );
  }
}

/// Export CSV (LEDGER-6): this month, everything, or the days from one
/// to another, then the phone's share sheet, or a download on the web.
Future<void> exportLedger(
  BuildContext context,
  WidgetRef ref,
  GroupId groupId,
  String teamName,
) async {
  final l10n = AppLocalizations.of(context);
  final today = ref.read(clockProvider)();
  final range = await showCardDialog<LedgerExportRange>(
    context: context,
    builder: (_) => _ExportDialog(today: today),
  );
  if (range == null || !context.mounted) return;
  final repo = ref.read(ledgerRepositoryProvider);
  final Map<String, String> names;
  List<LedgerEntry> all;
  try {
    all = await repo.loadAll(groupId);
    // Who added or edited a line, by the name the team knows; anyone no
    // longer on it is a former member. The Ledger keeps the roster loaded.
    names = {
      for (final m in await ref.read(rosterProvider(groupId).future))
        m.uid.value: m.displayName,
    };
  } on AppFailure {
    if (context.mounted) showAppSnackBar(context, l10n.ledgerExportFailed);
    return;
  }
  if (!context.mounted) return;
  final csv = ledgerCsv(
    all,
    (
      headers: [
        l10n.ledgerCsvDate,
        l10n.ledgerCsvDirection,
        l10n.ledgerFieldCategory,
        l10n.ledgerFieldTitle,
        l10n.ledgerCsvParty,
        l10n.ledgerFieldMethod,
        l10n.ledgerFieldAmount,
        l10n.ledgerCsvBalanceAfter,
        l10n.ledgerCsvSource,
        l10n.ledgerCsvReceipts,
        l10n.ledgerFieldNote,
        l10n.ledgerCsvAddedBy,
        l10n.ledgerCsvEditedBy,
      ],
      direction: (e) => e.isIn ? l10n.ledgerCsvIn : l10n.ledgerCsvOut,
      category: (cat) => ledgerCategoryName(l10n, cat),
      method: (m) => ledgerMethodName(l10n, m),
      source: (s) => s == LedgerSource.dues
          ? l10n.ledgerCsvSourceDues
          : l10n.ledgerCsvSourceManual,
      name: (uid) => uid.isEmpty ? '' : names[uid] ?? l10n.ledgerFormerMember,
      // Plain numbers a spreadsheet adds up: "-12.50".
      amount: (cents) => (cents / 100).toStringAsFixed(2),
    ),
    from: range.from,
    to: range.to,
  );
  final bytes = Uint8List.fromList(utf8.encode(csv));
  final name = range.fileName(teamName);
  const type = 'text/csv';
  final chooser = ref.read(fileChooserProvider);
  final bool done;
  if (chooser.downloadsInsteadOfOpening) {
    done = await chooser.saveFile(bytes, name: name, mimeType: type);
  } else {
    done =
        await ref
            .read(sharerProvider)
            .shareFile(bytes, name: name, mimeType: type) ||
        await chooser.saveFile(bytes, name: name, mimeType: type);
  }
  if (!done && context.mounted) {
    showAppSnackBar(context, l10n.ledgerExportFailed);
  }
}

/// Export CSV's choice (LEDGER-6): this month, everything, or a date range
/// picked as two days.
class _ExportDialog extends StatefulWidget {
  const new({required this.today});

  final DateTime today;

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

enum _Span { month, all, range }

class _ExportDialogState extends State<_ExportDialog> {
  _Span _span = _Span.month;
  String? _from;
  String? _to;

  Future<void> _pick({required bool start}) async {
    final today = widget.today;
    final current = DateTime.tryParse((start ? _from : _to) ?? '') ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(today.year - 10),
      lastDate: DateTime(today.year + 1, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _from = dayKey(picked);
      } else {
        _to = dayKey(picked);
      }
      _span = _Span.range;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready =
        _span != _Span.range ||
        (_from != null && _to != null && _from!.compareTo(_to!) <= 0);
    return AlertDialog(
      title: Text(l10n.ledgerExport),
      content: SingleChildScrollView(
        child: RadioGroup<_Span>(
          groupValue: _span,
          onChanged: (v) => setState(() => _span = v ?? _span),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RadioListTile(
                value: _Span.month,
                title: Text(l10n.ledgerExportMonth),
              ),
              RadioListTile(
                value: _Span.all,
                title: Text(l10n.ledgerExportAll),
              ),
              RadioListTile(
                value: _Span.range,
                title: Text(l10n.ledgerExportRange),
              ),
              if (_span == _Span.range) ...[
                PageRows(
                  children: [
                    PageRow(
                      icon: AppIcons.schedule,
                      title: l10n.ledgerExportFrom,
                      subtitle: _from == null
                          ? l10n.ledgerExportPickDay
                          : ledgerDay(l10n, _from!),
                      onTap: () => unawaited(_pick(start: true)),
                    ),
                    PageRow(
                      icon: AppIcons.schedule,
                      title: l10n.ledgerExportTo,
                      subtitle: _to == null
                          ? l10n.ledgerExportPickDay
                          : ledgerDay(l10n, _to!),
                      onTap: () => unawaited(_pick(start: false)),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                l10n.ledgerExportNote,
                style: ledgerMuted(GumdropColors.of(context))
                    .copyWith(fontSize: 14),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: ready
              ? () => Navigator.of(context).pop(switch (_span) {
                  _Span.month => ledgerThisMonth(widget.today),
                  _Span.all => const LedgerExportRange(),
                  _Span.range => LedgerExportRange(from: _from, to: _to),
                })
              : null,
          child: Text(l10n.ledgerExportShare),
        ),
      ],
    );
  }
}
