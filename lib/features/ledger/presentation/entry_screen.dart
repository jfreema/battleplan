import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/documents/documents.dart'
    show pdfViewProvider;
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/ledger/application/providers.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:battleplan/features/ledger/presentation/ledger_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One line at `/g/:groupId/ledger/:entryId` (LEDGER-3): its amount, what
/// it was for, the category, the day, who paid or was paid, how, its note,
/// its receipts (full screen at a tap), where it came from, "Added by
/// Coach Lee · Dec 3" and "Edited by Sam · Dec 5", then, for writers,
/// Edit and Remove. A removed line says who removed it, or why.
class LedgerEntryScreen extends ConsumerWidget {
  const new({required this.groupId, required this.entryId, super.key});

  final GroupId groupId;
  final String entryId;

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    LedgerEntry e,
  ) async {
    final l10n = AppLocalizations.of(context);
    final word = ref.read(duesWordProvider(groupId));
    final ok = await showConfirmDialog(
      context,
      title: l10n.ledgerRemoveTitle,
      message: e.fromDues
          ? l10n.ledgerRemoveBodyDues(word)
          : l10n.ledgerRemoveBody,
      confirmLabel: l10n.ledgerRemove,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    try {
      await ref.read(ledgerRepositoryProvider).remove(e, by: UserId(uid));
      if (context.mounted) showAppSnackBar(context, l10n.ledgerRemoved);
    } on AppFailure {
      if (context.mounted) showAppSnackBar(context, l10n.ledgerSaveFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final word = ref.watch(duesWordProvider(groupId));
    final c = GumdropColors.of(context);
    final async = ref.watch(ledgerEntryProvider(entryId));
    final e = async.value;
    final canWrite = ref.watch(canWriteLedgerProvider(groupId));
    final back = backLabelFrom(context, l10n.ledgerTitle);
    if (e == null || e.groupId != groupId) {
      return GumdropScaffold(
        maxWidth: 560,
        title: l10n.ledgerEntry,
        backLabel: back,
        body: async.isLoading
            ? const SkeletonList()
            : async.hasError
            ? LoadError(
                onRetry: () => ref.invalidate(ledgerEntryProvider(entryId)),
              )
            : Padding(
                padding: const EdgeInsets.all(20),
                child: Text(l10n.ledgerEntryGone, style: ledgerMuted(c)),
              ),
      );
    }
    String name(String uid) => ledgerPersonName(ref, l10n, groupId, uid);
    String when(DateTime? at) => at == null
        ? ''
        : MaterialLocalizations.of(context)
              .formatShortMonthDay(ViewerZone.wallClock(context, at));
    final editable = canWrite && !e.removed && !e.fromDues;
    final removable = canWrite && !e.removed;
    final strike = e.removed ? TextDecoration.lineThrough : null;
    final rows = <(String, String)>[
      (
        l10n.ledgerFieldCategory,
        ledgerCategoryName(l10n, e.category, word: word),
      ),
      (l10n.ledgerFieldDate, ledgerDay(l10n, e.occurredOn)),
      if (e.party.isNotEmpty)
        (e.isIn ? l10n.ledgerFieldFrom : l10n.ledgerFieldTo, e.party),
      if (e.method case final m?)
        (l10n.ledgerFieldMethod, ledgerMethodName(l10n, m)),
      if (e.note.isNotEmpty) (l10n.ledgerFieldNote, e.note),
    ];
    return GumdropScaffold(
      maxWidth: 560,
      title: l10n.ledgerEntry,
      backLabel: back,
      actions: [
        if (editable || removable)
          PopupMenuButton<String>(
            tooltip: l10n.ledgerMenu,
            icon: const Icon(AppIcons.more),
            onSelected: (v) => v == 'edit'
                ? unawaited(
                    context.push('/g/${groupId.value}/ledger/$entryId/edit'),
                  )
                : unawaited(_remove(context, ref, e)),
            itemBuilder: (_) => [
              if (editable)
                PopupMenuItem(value: 'edit', child: Text(l10n.ledgerEdit)),
              if (removable)
                PopupMenuItem(value: 'remove', child: Text(l10n.ledgerRemove)),
            ],
          ),
      ],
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
              Text(
                e.title,
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  fontWeight: AppFonts.bold,
                  fontSize: 20,
                  height: 26 / 20,
                  color: e.removed ? c.textMutedOnPage : c.textOnPage,
                  decoration: strike,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  ledgerSigned(l10n, e.isIn ? e.amountCents : -e.amountCents),
                  if (e.isIn) l10n.ledgerMoneyIn else l10n.ledgerMoneyOut,
                ].join(' · '),
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  fontWeight: AppFonts.bold,
                  fontSize: 24,
                  height: 30 / 24,
                  color: e.removed
                      ? c.textMutedOnPage
                      : e.isIn
                      ? c.successOnPage
                      : c.textOnPage,
                  decoration: strike,
                ),
              ),
              if (e.removed) ...[
                const SizedBox(height: 8),
                Text(
                  [
                    ledgerRemovedLine(l10n, e, name, word: word),
                    if (e.removedReason == null && e.removedAt != null)
                      when(e.removedAt),
                  ].join(' · '),
                  style: ledgerMuted(c).copyWith(color: c.cherry.text),
                ),
                Text(l10n.ledgerRemovedNote, style: ledgerMuted(c)),
              ],
              const SizedBox(height: 16),
              for (final (label, value) in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionLabel(label),
                      Text(
                        value,
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          fontWeight: AppFonts.reading,
                          fontSize: 16,
                          height: 21 / 16,
                          color: c.textOnPage,
                        ),
                      ),
                    ],
                  ),
                ),
              // A line from Dues says so, and where its amount is changed.
              if (e.fromDues) ...[
                Text(l10n.ledgerFromDues(word), style: ledgerMuted(c)),
                const SizedBox(height: 12),
              ],
              if (e.receipts.isNotEmpty) ...[
                SectionLabel(l10n.ledgerReceipts),
                for (final (i, r) in e.receipts.indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(r.isPdf ? AppIcons.pdf : AppIcons.photo),
                    title: Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(formatBytes(r.sizeBytes)),
                    trailing: const Icon(AppIcons.enlarge),
                    onTap: () =>
                        unawaited(ReceiptViewer.open(context, e.receipts, i)),
                  ),
                const SizedBox(height: 12),
              ],
              Text(
                [
                  l10n.ledgerAddedBy(name(e.createdBy)),
                  if (e.createdAt != null) when(e.createdAt),
                ].join(' · '),
                style: ledgerMuted(c),
              ),
              if (e.edited)
                Text(
                  [
                    l10n.ledgerEditedBy(name(e.updatedBy)),
                    if (e.updatedAt != null) when(e.updatedAt),
                  ].join(' · '),
                  style: ledgerMuted(c),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Receipts full screen (LEDGER-4): photos to pinch and zoom, PDFs in the
/// app's viewer, swiping between a line's receipts, and Share.
class ReceiptViewer extends ConsumerStatefulWidget {
  const new({required this.receipts, this.initial = 0, super.key});

  final List<LedgerReceipt> receipts;
  final int initial;

  static Future<void> open(
    BuildContext context,
    List<LedgerReceipt> receipts,
    int initial,
  ) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ReceiptViewer(receipts: receipts, initial: initial),
    ),
  );

  @override
  ConsumerState<ReceiptViewer> createState() => _ReceiptViewerState();
}

class _ReceiptViewerState extends ConsumerState<ReceiptViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    final r = widget.receipts[_index];
    final bytes = await ref.read(ledgerReceiptBytesProvider(r.path).future);
    final shared =
        bytes != null &&
        await ref
            .read(sharerProvider)
            .shareFile(bytes, name: r.name, mimeType: r.contentType);
    if (!shared && mounted) showAppSnackBar(context, l10n.documentShareFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = widget.receipts.length;
    final photo = !widget.receipts[_index].isPdf;
    const onBlack = Colors.white;
    final titleStyle = Theme.of(context).appBarTheme.titleTextStyle;
    return Scaffold(
      backgroundColor: photo ? Colors.black : null,
      appBar: CampAppBar(
        backgroundColor: photo ? Colors.black : null,
        foregroundColor: photo ? onBlack : null,
        iconTheme: photo ? const IconThemeData(color: onBlack) : null,
        actionsIconTheme: photo ? const IconThemeData(color: onBlack) : null,
        titleTextStyle: photo
            ? titleStyle?.copyWith(color: onBlack, shadows: const [])
            : null,
        systemOverlayStyle: photo ? SystemUiOverlayStyle.light : null,
        title: Text(
          count > 1
              ? l10n.photoCount(_index + 1, count)
              : widget.receipts[_index].name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: l10n.share,
            icon: const Icon(AppIcons.share),
            onPressed: () => unawaited(_share()),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: count,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => _ReceiptPage(receipt: widget.receipts[i]),
      ),
    );
  }
}

class _ReceiptPage extends ConsumerWidget {
  const new({required this.receipt});

  final LedgerReceipt receipt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final bytes = ref.watch(ledgerReceiptBytesProvider(receipt.path));
    return switch (bytes) {
      AsyncData(:final value?) when receipt.isPdf => ref.watch(pdfViewProvider)(
        value,
        receipt.name,
      ),
      AsyncData(:final value?) => InteractiveViewer(
        maxScale: 5,
        child: Center(
          child: Image.memory(
            value,
            fit: BoxFit.contain,
            semanticLabel: receipt.name,
            errorBuilder: (_, _, _) => Center(
              child: Text(
                l10n.documentImageFailed,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      ),
      AsyncError() || AsyncData() => LoadError(
        onRetry: () => ref.invalidate(ledgerReceiptBytesProvider(receipt.path)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
