import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/dues/application/providers.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/dues/presentation/dues_widgets.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/ledger/application/providers.dart'
    show canWriteLedgerProvider, duesLinePaymentsProvider;
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What an admin picked on a share's sheet.
sealed class _ShareAction {
  const new();
}

final class _Record extends _ShareAction {
  const new();
}

final class _PaidInFull extends _ShareAction {
  const new();
}

final class _SetStatus extends _ShareAction {
  const new(this.status);

  final DueStatus status;
}

final class _Undo extends _ShareAction {
  const new(this.payment);

  final DuePayment payment;
}

final class _WaivePart extends _ShareAction {
  const new();
}

final class _UndoWaiver extends _ShareAction {
  const new(this.waiver);

  final DueWaiver waiver;
}

/// Add to ledger on a payment recorded before (LEDGER-5).
final class _AddToLedger extends _ShareAction {
  const new(this.payment);

  final DuePayment payment;
}

/// [charge] as it will be after [next], for what screen readers hear.
DueCharge _after(DueCharge charge, DueChargePayments next) => charge.copyWith(
  payments: next.payments,
  recordedCents: next.paidCents,
  status: next.status,
);

/// [charge] as it will be after a change to its waivers ([next], #175).
DueCharge _afterWaivers(DueCharge charge, DueChargeWaivers next) =>
    charge.copyWith(
      waivers: next.waivers,
      waivedCents: next.waivedCents,
      amountCents: next.amountCents,
      status: next.status,
    );

/// One person's share of a due (DUES-2): where it stands, then, with
/// [canEdit] (its admins), Record a payment, Mark paid in full (what's
/// left, in one tap), Waive part (some of what's left, like a sibling
/// discount, #175), and Waive the rest, or Undo waive, or, on a share
/// marked paid before payments were recorded, Mark not paid; then its
/// payments and what was waived, each with who recorded it, its note,
/// and, with [canEdit], Undo. Screen readers hear each change. With
/// [mine], it's opened from What you owe, to see the payments and waivers
/// on your own share or your player's: headed by what it's for, and,
/// with [showName], whose it is. For an admin who writes the team's ledger
/// (its owner, or a Read and write treasurer, LEDGER-5), Add to ledger
/// sits above Record a payment and Mark paid in full, checked to start,
/// and puts the payment in the ledger with it; and each payment not in
/// the ledger yet has Add to ledger of its own.
Future<void> openShareSheet(
  BuildContext context,
  WidgetRef ref,
  DueCharge charge, {
  required bool canEdit,
  bool mine = false,
  bool showName = true,
}) async {
  final l10n = AppLocalizations.of(context);
  final picked = await showCardSheet<_ShareAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ShareSheet(
      charge: charge,
      canEdit: canEdit,
      mine: mine,
      showName: showName,
    ),
  );
  if (picked == null || !context.mounted) return;
  final uid = ref.read(authUserProvider).value?.uid;
  if (uid == null) return;
  final by = UserId(uid);
  final repo = ref.read(duesRepositoryProvider);
  // Add to ledger, as the box on the sheet was left (LEDGER-5).
  final ledger =
      canEdit &&
      ref.read(canWriteLedgerProvider(charge.groupId)) &&
      ref.read(duesAddToLedgerProvider(charge.groupId));
  void announce(DueCharge after) {
    if (!context.mounted) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        l10n.duesStatusAnnounce(
          charge.participantName,
          shareSpoken(l10n, after),
        ),
        Directionality.of(context),
      ),
    );
  }

  try {
    switch (picked) {
      case _Record():
        final after = await showCardDialog<DueCharge>(
          context: context,
          builder: (_) => _RecordPaymentDialog(charge: charge, ledger: ledger),
        );
        if (after != null) announce(after);
      case _PaidInFull():
        final payment = DuePayment(
          id: newRequestId(),
          amountCents: charge.owedCents,
          paidOn: dayKey(DateTime.now()),
          by: uid,
        );
        await repo.recordPayment(
          charge,
          id: payment.id,
          paidOn: payment.paidOn,
          by: by,
          ledger: ledger,
        );
        announce(_after(charge, addDuePayment(charge, payment)));
      case _AddToLedger(:final payment):
        try {
          await repo.addToLedger(charge, payment.id, by: by);
          if (context.mounted) showAppSnackBar(context, l10n.duesAddedToLedger);
        } on AppFailure {
          // In the ledger already, or the payment just taken back.
          if (context.mounted) {
            showAppSnackBar(context, l10n.duesAddToLedgerFailed);
          }
        }
      case _SetStatus(:final status):
        await repo.setStatus(charge, status, by: by);
        announce(
          charge.copyWith(
            status: status == DueStatus.owed && charge.recordsPayments
                ? unwaivedStatus(charge)
                : status,
          ),
        );
      case _Undo(:final payment):
        final ok = await showConfirmDialog(
          context,
          title: l10n.duesUndoPaymentTitle,
          message: l10n.duesUndoPaymentBody(
            formatDues(l10n, payment.amountCents),
            charge.participantName,
          ),
          confirmLabel: l10n.duesUndoPayment,
          cancelLabel: l10n.cancel,
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        await repo.undoPayment(charge, payment.id, by: by);
        announce(_after(charge, removeDuePayment(charge, payment.id)));
      case _WaivePart():
        final after = await showCardDialog<DueCharge>(
          context: context,
          builder: (_) => _WaivePartDialog(charge: charge),
        );
        if (after != null) announce(after);
      case _UndoWaiver(:final waiver):
        final ok = await showConfirmDialog(
          context,
          title: l10n.duesUndoWaiverTitle,
          message: l10n.duesUndoWaiverBody(
            charge.participantName,
            formatDues(l10n, waiver.amountCents),
          ),
          confirmLabel: l10n.duesUndoWaiver,
          cancelLabel: l10n.cancel,
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        await repo.undoWaiver(charge, waiver.id, by: by);
        announce(_afterWaivers(charge, removeDueWaiver(charge, waiver.id)));
    }
  } on InvalidInput catch (e) {
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      // At the cap, Mark paid in full is a payment too many.
      e.message == DuePaymentRefusal.full.name
          ? l10n.duesPaymentsFull(Limits.duePaymentsMax)
          // Changed since the sheet opened: another admin just recorded one.
          : l10n.duesPaymentChanged,
    );
  } on AppFailure {
    if (context.mounted) showAppSnackBar(context, l10n.duesSaveFailed);
  }
}

class _ShareSheet extends ConsumerWidget {
  const new({
    required this.charge,
    required this.canEdit,
    required this.mine,
    required this.showName,
  });

  final DueCharge charge;
  final bool canEdit;

  /// Opened from What you owe: headed by what it's for.
  final bool mine;
  final bool showName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final left = formatDues(l10n, charge.owedCents);
    final owing = charge.status == DueStatus.owed && charge.owedCents > 0;
    final owed = shareOwed(l10n, charge);
    final parts = shareParts(l10n, charge);
    void pick(_ShareAction a) => Navigator.of(context).pop(a);
    Widget action(
      IconData icon,
      String title,
      _ShareAction a, {
      String? subtitle,
    }) => ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      onTap: () => pick(a),
    );
    String recorder(String uid, {bool waiver = false}) {
      final m = ref.watch(memberProvider(charge.groupId, UserId(uid)));
      if (!m.hasValue) return '';
      final who = m.value;
      return switch ((who, waiver)) {
        (null, false) => l10n.duesPaymentByFormer,
        (null, true) => l10n.duesWaiverByFormer,
        (final w?, false) => l10n.duesPaymentBy(w.displayName),
        (final w?, true) => l10n.duesWaiverBy(w.displayName),
      };
    }

    final tags = duesTags(ref);
    final tag = tags.dateTag(charge, duesToday(ref));
    // Only an admin who writes the ledger learns there is one (LEDGER-5).
    final writesLedger =
        canEdit && ref.watch(canWriteLedgerProvider(charge.groupId));
    final inLedger = writesLedger
        ? ref.watch(duesLinePaymentsProvider(charge.groupId, charge.id)).value
        : null;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Whose share, and where it stands: a heading, not a choice.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: MergeSemantics(
              child: Semantics(
                header: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mine ? charge.title : charge.participantName,
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontWeight: AppFonts.bold,
                        fontSize: 18,
                        height: 22 / 18,
                        color: c.textPrimary,
                      ),
                    ),
                    // What's owed is the biggest thing on the card (#240):
                    // the payments and waivers under it are titled in bold.
                    // Once some was paid or waived, the due's original
                    // amount follows, smaller: "$70 left of $90".
                    if (owed != null)
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: owed),
                            if (charge.fullCents != charge.owedCents)
                              TextSpan(
                                text: [
                                  ' ',
                                  l10n.duesOfAmount(
                                    formatDues(l10n, charge.fullCents),
                                  ),
                                ].join(),
                                style: TextStyle(
                                  fontWeight: AppFonts.reading,
                                  fontSize: 18,
                                  color: c.textMuted,
                                ),
                              ),
                          ],
                        ),
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          fontWeight: AppFonts.bold,
                          fontSize: 26,
                          height: 32 / 26,
                          color: c.textPrimary,
                        ),
                      ),
                    Text(
                      [
                        if (mine && showName)
                          l10n.duesFor(charge.participantName),
                        // Its state belongs to the amount over it, so what
                        // was waived comes last. With nothing owed, what
                        // was paid or waived is what the state is about.
                        if (owed == null) ?parts,
                        shareStateName(l10n, charge.state, tags),
                        if (tag != null) dateTagName(l10n, tag, tags),
                        if (owed != null) ?parts,
                      ].join(' · '),
                      style: duesMuted(c),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (canEdit) ...[
            if (owing) ...[
              if (writesLedger)
                CheckboxListTile(
                  value: ref.watch(duesAddToLedgerProvider(charge.groupId)),
                  onChanged: (v) => unawaited(
                    ref
                        .read(duesAddToLedgerProvider(charge.groupId).notifier)
                        .set(value: v ?? true),
                  ),
                  secondary: const Icon(AppIcons.ledger),
                  title: Text(l10n.duesAddToLedger),
                  subtitle: Text(l10n.duesAddToLedgerSub),
                ),
              action(
                AppIcons.payments,
                l10n.duesRecordPayment,
                const _Record(),
              ),
              action(
                AppIcons.check,
                l10n.duesPaidInFull,
                const _PaidInFull(),
                subtitle: l10n.duesPaidInFullSub(left),
              ),
              // Some of what's left, never all of it: that's Waive.
              if (charge.owedCents > 1)
                action(
                  AppIcons.waivePart,
                  l10n.duesWaivePart,
                  const _WaivePart(),
                  subtitle: l10n.duesWaivePartSub,
                ),
              action(
                AppIcons.block,
                charge.partlyPaid || charge.waivedCents > 0
                    ? l10n.duesWaiveRest
                    : l10n.duesWaive,
                const _SetStatus(DueStatus.waived),
              ),
            ],
            if (charge.status == DueStatus.waived)
              action(
                AppIcons.undo,
                l10n.duesUnwaive,
                const _SetStatus(DueStatus.owed),
              ),
            // Marked paid before payments were recorded: no payment to
            // take back, so it's marked not paid.
            if (charge.paid && !charge.recordsPayments)
              action(
                AppIcons.payments,
                l10n.duesMarkOwed,
                const _SetStatus(DueStatus.owed),
              ),
          ],
          if (charge.payments.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SectionLabel(l10n.duesPayments),
            ),
            for (final p in charge.payments.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: PageRow(
                  title: [
                    formatDues(l10n, p.amountCents),
                    duesDay(l10n, p.paidOn),
                  ].join(' · '),
                  subtitle: [
                    if (p.by.isNotEmpty) recorder(p.by),
                    if (p.note.isNotEmpty) p.note,
                  ].where((x) => x.isNotEmpty).join('\n'),
                  subtitleMaxLines: null,
                  icon: AppIcons.payments,
                  chevron: false,
                  trailingActions: canEdit,
                  trailing: canEdit
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Recorded before, and not in the ledger yet.
                            if (inLedger != null && !inLedger.contains(p.id))
                              IconButton(
                                tooltip: l10n.duesAddToLedgerTip(
                                  formatDues(l10n, p.amountCents),
                                ),
                                icon: const Icon(AppIcons.ledger, size: 22),
                                onPressed: () => pick(_AddToLedger(p)),
                              ),
                            IconButton(
                              tooltip: l10n.duesUndoPaymentTip(
                                formatDues(l10n, p.amountCents),
                              ),
                              icon: const Icon(AppIcons.undo, size: 22),
                              onPressed: () => pick(_Undo(p)),
                            ),
                          ],
                        )
                      : null,
                ),
              ),
          ],
          // Parts let go (#175), each with who waived it and its note,
          // which whoever owes it sees too.
          if (charge.waivers.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SectionLabel(l10n.duesWaivers),
            ),
            for (final w in charge.waivers.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: PageRow(
                  title: [
                    l10n.duesAmountWaived(formatDues(l10n, w.amountCents)),
                    duesDay(l10n, w.waivedOn),
                  ].join(' · '),
                  subtitle: [
                    if (w.by.isNotEmpty) recorder(w.by, waiver: true),
                    if (w.note.isNotEmpty) w.note,
                  ].where((x) => x.isNotEmpty).join('\n'),
                  subtitleMaxLines: null,
                  icon: AppIcons.waivePart,
                  chevron: false,
                  trailingActions: canEdit,
                  trailing: canEdit
                      ? IconButton(
                          tooltip: l10n.duesUndoWaiverTip(
                            formatDues(l10n, w.amountCents),
                          ),
                          icon: const Icon(AppIcons.undo, size: 22),
                          onPressed: () => pick(_UndoWaiver(w)),
                        )
                      : null,
                ),
              ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// What's left on a share, over the amount to type: "$25 left" in bold,
/// then [rest], what was paid or waived of it ("$20 of $45 paid", #240).
class _LeftLine extends StatelessWidget {
  const new({required this.left, required this.rest});

  final String left;
  final String? rest;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: AppLocalizations.of(context).duesLeft(left),
            style: duesOwedStyle(c),
          ),
          if (rest case final rest?) TextSpan(text: ' · $rest'),
        ],
      ),
      style: duesMuted(c),
    );
  }
}

/// Record a payment (DUES-2): how much, up to what's left, the day it was
/// paid (today unless changed), and a short note. It saves itself, trying
/// again with the same payment if a try fails, so it's never recorded
/// twice, and closes with the share as it will be.
class _RecordPaymentDialog extends ConsumerStatefulWidget {
  const new({required this.charge, this.ledger = false});

  final DueCharge charge;

  /// Add to ledger was checked (LEDGER-5).
  final bool ledger;

  @override
  ConsumerState<_RecordPaymentDialog> createState() =>
      _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends ConsumerState<_RecordPaymentDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();

  /// One per payment, the same on every try (DUES-2).
  final String _id = newRequestId();
  String _paidOn = dayKey(DateTime.now());
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_paidOn) ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (picked != null) setState(() => _paidOn = dayKey(picked));
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final charge = widget.charge;
    final left = formatDues(l10n, charge.owedCents);
    final cents = parseDollars(_amount.text);
    if (cents == null || cents > charge.owedCents) {
      setState(() => _error = l10n.duesPaymentTooMuch(left));
      return;
    }
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final payment = DuePayment(
      id: _id,
      amountCents: cents,
      paidOn: _paidOn,
      by: uid,
      note: _note.text.trim(),
    );
    try {
      await ref
          .read(duesRepositoryProvider)
          .recordPayment(
            charge,
            id: _id,
            amountCents: cents,
            paidOn: _paidOn,
            note: payment.note,
            by: UserId(uid),
            ledger: widget.ledger,
          );
      if (mounted) {
        Navigator.of(context)
            .pop(_after(charge, addDuePayment(charge, payment)));
      }
    } on InvalidInput catch (e) {
      if (mounted) {
        setState(
          () => _error = e.message == DuePaymentRefusal.full.name
              ? l10n.duesPaymentsFull(Limits.duePaymentsMax)
              : l10n.duesPaymentChanged,
        );
      }
    } on AppFailure {
      if (mounted) setState(() => _error = l10n.duesSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final charge = widget.charge;
    final left = formatDues(l10n, charge.owedCents);
    final today = dayKey(DateTime.now());
    return AlertDialog(
      title: Text(l10n.duesRecordPayment),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [charge.participantName, charge.title].join(' · '),
              style: duesMuted(c),
            ),
            _LeftLine(
              left: left,
              rest: charge.partlyPaid ? shareRest(l10n, charge) : null,
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: l10n.duesFieldAmount,
              child: TextField(
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,$]')),
                ],
                style: gumdropFieldText(context),
                decoration: gumdropField(
                  hint: l10n.duesPaymentAmountHint(left),
                ),
                onSubmitted: (_) => unawaited(_save()),
              ),
            ),
            const SizedBox(height: 8),
            PageRows(
              children: [
                PageRow(
                  icon: AppIcons.schedule,
                  title: l10n.duesPaymentDate,
                  subtitle: _paidOn == today
                      ? l10n.duesToday
                      : duesDay(l10n, _paidOn),
                  onTap: () => unawaited(_pickDate()),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: l10n.duesPaymentNote,
              child: TextField(
                controller: _note,
                maxLength: Limits.duePaymentNoteMax,
                textCapitalization: TextCapitalization.sentences,
                style: gumdropFieldText(context),
                decoration: gumdropField(hint: l10n.duesPaymentNoteHint),
              ),
            ),
            Text(
              l10n.duesPaymentNoteWho,
              style: duesMuted(c).copyWith(fontSize: 16),
            ),
            if (_error case final e?) ...[
              const SizedBox(height: 8),
              Text(e, style: TextStyle(color: c.cherry.text)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : () => unawaited(_save()),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// Waive part (#175): some of what's left on a share, less than all of it
/// (that's Waive), like a sibling discount, with a short note whoever owes
/// it sees. The share's amount goes down by it, and the waiver is kept
/// beside it, dated today. It saves itself, trying again with the same
/// waiver if a try fails, so it's never waived twice, and closes with the
/// share as it will be.
class _WaivePartDialog extends ConsumerStatefulWidget {
  const new({required this.charge});

  final DueCharge charge;

  @override
  ConsumerState<_WaivePartDialog> createState() => _WaivePartDialogState();
}

class _WaivePartDialogState extends ConsumerState<_WaivePartDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();

  /// One per waiver, the same on every try.
  final String _id = newRequestId();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final charge = widget.charge;
    final left = formatDues(l10n, charge.owedCents);
    final cents = parseDollars(_amount.text);
    if (cents == null || cents >= charge.owedCents) {
      setState(() => _error = l10n.duesWaivePartTooMuch(left));
      return;
    }
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final waiver = DueWaiver(
      id: _id,
      amountCents: cents,
      waivedOn: dayKey(ref.read(clockProvider)()),
      by: uid,
      note: _note.text.trim(),
    );
    try {
      await ref
          .read(duesRepositoryProvider)
          .waivePart(
            charge,
            id: _id,
            amountCents: cents,
            waivedOn: waiver.waivedOn,
            note: waiver.note,
            by: UserId(uid),
          );
      if (mounted) {
        Navigator.of(context)
            .pop(_afterWaivers(charge, addDueWaiver(charge, waiver)));
      }
    } on InvalidInput catch (e) {
      if (mounted) {
        setState(
          () => _error = e.message == DuePaymentRefusal.full.name
              ? l10n.duesWaiversFull(Limits.dueWaiversMax)
              : l10n.duesPaymentChanged,
        );
      }
    } on AppFailure {
      if (mounted) setState(() => _error = l10n.duesSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final charge = widget.charge;
    final left = formatDues(l10n, charge.owedCents);
    return AlertDialog(
      title: Text(l10n.duesWaivePart),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [charge.participantName, charge.title].join(' · '),
              style: duesMuted(c),
            ),
            _LeftLine(left: left, rest: shareRest(l10n, charge)),
            const SizedBox(height: 12),
            LabeledField(
              label: l10n.duesFieldAmount,
              child: TextField(
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,$]')),
                ],
                style: gumdropFieldText(context),
                decoration: gumdropField(hint: l10n.duesWaivePartHint(left)),
                onSubmitted: (_) => unawaited(_save()),
              ),
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: l10n.duesPaymentNote,
              child: TextField(
                controller: _note,
                maxLength: Limits.duePaymentNoteMax,
                textCapitalization: TextCapitalization.sentences,
                style: gumdropFieldText(context),
                decoration: gumdropField(hint: l10n.duesWaivePartNoteHint),
              ),
            ),
            Text(
              l10n.duesPaymentNoteWho,
              style: duesMuted(c).copyWith(fontSize: 16),
            ),
            if (_error case final e?) ...[
              const SizedBox(height: 8),
              Text(e, style: TextStyle(color: c.cherry.text)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : () => unawaited(_save()),
          child: Text(l10n.duesWaivePart),
        ),
      ],
    );
  }
}
