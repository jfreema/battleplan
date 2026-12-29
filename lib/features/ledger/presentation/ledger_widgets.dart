import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/dues/dues.dart' show duesDay, formatDues;
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// [cents] as dollars, as Dues write them: "$45" or "$45.50" (US only).
String ledgerMoney(AppLocalizations l10n, int cents) => formatDues(l10n, cents);

/// [cents] with its sign (LEDGER-1): "+$20" for money in, "−$12.50" for
/// money out, with a true minus sign.
String ledgerSigned(AppLocalizations l10n, int cents) => cents < 0
    ? '−${ledgerMoney(l10n, -cents)}'
    : '+${ledgerMoney(l10n, cents)}';

/// A balance (LEDGER-1): "$1,240", or "−$80" when more went out than in.
String ledgerBalance(AppLocalizations l10n, int cents) =>
    cents < 0 ? '−${ledgerMoney(l10n, -cents)}' : ledgerMoney(l10n, cents);

/// "Dec 3" for a day stored as "2026-12-03".
String ledgerDay(AppLocalizations l10n, String day) => duesDay(l10n, day);

/// "December 2026" for a month stored as "2026-12".
String ledgerMonthName(AppLocalizations l10n, String month) {
  final d = DateTime.tryParse('$month-01');
  return d == null ? month : DateFormat.yMMMM(l10n.localeName).format(d);
}

/// A category in words (LEDGER-1). [word] is the team's for dues (#241):
/// on one that says Fees, what families pay it is "Fees collected", apart
/// from "Fees and registration", which the team pays.
String ledgerCategoryName(
  AppLocalizations l10n,
  LedgerCategory c, {
  required String word,
}) => switch (c) {
  LedgerCategory.dues => l10n.ledgerCategoryDues(word),
  LedgerCategory.fees => l10n.ledgerCategoryFees,
  LedgerCategory.tournaments => l10n.ledgerCategoryTournaments,
  LedgerCategory.uniforms => l10n.ledgerCategoryUniforms,
  LedgerCategory.equipment => l10n.ledgerCategoryEquipment,
  LedgerCategory.fields => l10n.ledgerCategoryFields,
  LedgerCategory.officials => l10n.ledgerCategoryOfficials,
  LedgerCategory.travel => l10n.ledgerCategoryTravel,
  LedgerCategory.food => l10n.ledgerCategoryFood,
  LedgerCategory.fundraising => l10n.ledgerCategoryFundraising,
  LedgerCategory.sponsorship => l10n.ledgerCategorySponsorship,
  LedgerCategory.donation => l10n.ledgerCategoryDonation,
  LedgerCategory.refund => l10n.ledgerCategoryRefund,
  LedgerCategory.startingBalance => l10n.ledgerCategoryStartingBalance,
  LedgerCategory.other => l10n.ledgerCategoryOther,
};

/// How it was paid, in words (LEDGER-3).
String ledgerMethodName(AppLocalizations l10n, LedgerMethod m) => switch (m) {
  LedgerMethod.cash => l10n.ledgerMethodCash,
  LedgerMethod.check => l10n.ledgerMethodCheck,
  LedgerMethod.venmo => l10n.ledgerMethodVenmo,
  LedgerMethod.cashApp => l10n.ledgerMethodCashApp,
  LedgerMethod.zelle => l10n.ledgerMethodZelle,
  LedgerMethod.paypal => l10n.ledgerMethodPaypal,
  LedgerMethod.card => l10n.ledgerMethodCard,
  LedgerMethod.bankTransfer => l10n.ledgerMethodBankTransfer,
  LedgerMethod.other => l10n.ledgerMethodOther,
};

/// A treasurer's level in words (LEDGER-2): Read, or Read and write.
String ledgerLevelName(AppLocalizations l10n, LedgerLevel level) =>
    switch (level) {
      LedgerLevel.read => l10n.ledgerLevelRead,
      LedgerLevel.readWrite => l10n.ledgerLevelReadWrite,
    };

/// Who [uid] is on [groupId], for "Added by", "Edited by", and the CSV
/// (LEDGER-3): their name, or "a former member" once they've left or
/// deleted their account, as Dues say it; empty while it loads.
String ledgerPersonName(
  WidgetRef ref,
  AppLocalizations l10n,
  GroupId groupId,
  String uid,
) {
  if (uid.isEmpty) return l10n.ledgerFormerMember;
  final m = ref.watch(memberProvider(groupId, UserId(uid)));
  if (!m.hasValue) return '';
  return m.value?.displayName ?? l10n.ledgerFormerMember;
}

/// Why a removed line was removed, or by whom (LEDGER-3, LEDGER-5):
/// "Payment undone in Dues", "Due deleted in Dues", or "Removed by Sam".
String ledgerRemovedLine(
  AppLocalizations l10n,
  LedgerEntry e,
  String Function(String uid) name, {
  required String word,
}) => switch (e.removedReason) {
  LedgerRemovedReason.paymentUndone => l10n.ledgerRemovedPaymentUndone(word),
  LedgerRemovedReason.dueDeleted => l10n.ledgerRemovedDueDeleted(word),
  null => l10n.ledgerRemovedBy(name(e.removedBy ?? '')),
};

/// Muted reading text, 15/19, as Dues use it.
TextStyle ledgerMuted(GumdropColors c) => TextStyle(
  fontFamily: AppFonts.body,
  fontWeight: AppFonts.reading,
  fontSize: 16,
  height: 20 / 16,
  color: c.textMutedOnPage,
);

/// One line on the Ledger (LEDGER-1): what it was for; who paid or was
/// paid, how, and the day; and the amount, plus for money in and minus for
/// money out, with a clip when it has a receipt. A removed line is struck
/// through and muted.
class LedgerRow extends StatelessWidget {
  const new({required this.entry, required this.onTap, super.key});

  final LedgerEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final e = entry;
    final removed = e.removed;
    final strike = removed ? TextDecoration.lineThrough : null;
    final amount = ledgerSigned(l10n, e.isIn ? e.amountCents : -e.amountCents);
    final details = [
      if (e.party.isNotEmpty && e.isIn)
        l10n.ledgerFromParty(e.party)
      else if (e.party.isNotEmpty)
        l10n.ledgerToParty(e.party),
      if (e.method case final m?) ledgerMethodName(l10n, m),
      ledgerDay(l10n, e.occurredOn),
      if (removed) l10n.ledgerRemovedTag,
    ].join(' · ');
    final amountColor = removed
        ? c.textMutedOnPage
        : e.isIn
        ? c.successOnPage
        : c.textOnPage;
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: [
          e.title,
          if (e.isIn)
            l10n.ledgerSpokenIn(ledgerMoney(l10n, e.amountCents))
          else
            l10n.ledgerSpokenOut(ledgerMoney(l10n, e.amountCents)),
          details,
          if (e.receipts.isNotEmpty) l10n.ledgerReceiptCount(e.receipts.length),
        ].join(', '),
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppFonts.body,
                            fontWeight: AppFonts.bold,
                            fontSize: 16,
                            height: 21 / 16,
                            color: removed ? c.textMutedOnPage : c.textOnPage,
                            decoration: strike,
                          ),
                        ),
                        Text(
                          details,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ledgerMuted(c).copyWith(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (e.receipts.isNotEmpty) ...[
                    Icon(AppIcons.attach, size: 18, color: c.textMutedOnPage),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    amount,
                    style: TextStyle(
                      fontFamily: AppFonts.body,
                      fontWeight: AppFonts.bold,
                      fontSize: 16,
                      color: amountColor,
                      decoration: strike,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The balance, money in, and money out at the top of the Ledger
/// (LEDGER-1): "$1,240 balance · $3,100 in · $1,860 out", and what's
/// unpaid across every due once the team has had dues.
class LedgerTotalsPanel extends StatelessWidget {
  const new({required this.summary, required this.word, super.key});

  final LedgerSummary summary;

  /// The team's word for dues (#241).
  final String word;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    Widget figure(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: AppFonts.bold,
            // 12 on the 15 px line it had (#132; 11 before).
            fontSize: TypeScale.label,
            height: 15 / TypeScale.label,
            letterSpacing: 0.6,
            color: c.textMutedOnPage,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: AppFonts.bold,
            fontSize: 22,
            height: 28 / 22,
            color: c.textOnPage,
          ),
        ),
      ],
    );
    final balance = ledgerBalance(l10n, summary.balanceCents);
    final moneyIn = ledgerMoney(l10n, summary.inCents);
    final moneyOut = ledgerMoney(l10n, summary.outCents);
    // What's unpaid across every due, as one figure (the owner, 2026-12-10:
    // "the accounting role only give access to the ledger and the overall
    // unpaid amount"): never whose it is. Not on a team that never had dues.
    final unpaid = switch (summary.duesUnpaidCents) {
      final cents? => ledgerMoney(l10n, cents),
      null => null,
    };
    return Semantics(
      container: true,
      label: unpaid == null
          ? l10n.ledgerTotalsSentence(balance, moneyIn, moneyOut)
          : l10n.ledgerTotalsSentenceDues(
              word,
              balance,
              moneyIn,
              moneyOut,
              unpaid,
            ),
      excludeSemantics: true,
      child: Wrap(
        spacing: 24,
        runSpacing: 8,
        children: [
          figure(l10n.ledgerBalance, balance),
          figure(l10n.ledgerMoneyIn, moneyIn),
          figure(l10n.ledgerMoneyOut, moneyOut),
          if (unpaid != null) figure(l10n.ledgerUnpaidDues(word), unpaid),
        ],
      ),
    );
  }
}
