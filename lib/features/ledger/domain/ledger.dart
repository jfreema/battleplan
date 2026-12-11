import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'ledger.freezed.dart';

/// One receipt on a line (LEDGER-4): a photo or a PDF in the line's own
/// folder, `groups/{groupId}/ledger/{entryId}/{file}`, with its name, type,
/// and size as the app read them when it uploaded it.
@freezed
abstract class LedgerReceipt with _$LedgerReceipt {
  const factory({
    required String path,
    required String name,
    required String contentType,
    required int sizeBytes,
  }) = _LedgerReceipt;

  const new _();

  bool get isPdf => contentType == receiptPdfType;
}

/// The one file type a receipt may be besides a photo (storage.rules'
/// ledger match, LEDGER-4).
const String receiptPdfType = 'application/pdf';

/// One line of a team's ledger (LEDGER-1, ARCH §6.2 `ledgerEntries`):
/// money in or out, what it was for, its category, who paid or was paid,
/// how, and its receipts. A line typed in on the Ledger is
/// [LedgerSource.manual]; one copied from a dues payment by Add to ledger
/// (LEDGER-5) is [LedgerSource.dues] and names its payment. A removed line
/// stays, with who removed it and when, and counts for nothing.
@freezed
abstract class LedgerEntry with _$LedgerEntry {
  const factory({
    required String id,
    required GroupId groupId,
    required LedgerDirection direction,

    /// 1 cent to [Limits.ledgerAmountMaxCents].
    required int amountCents,

    /// The day it happened, "2026-12-03", so it never moves a day between
    /// time zones.
    required String occurredOn,
    required String title,
    @Default('') String note,
    @Default(LedgerCategory.other) LedgerCategory category,

    /// Paid to (money out) or received from (money in); may be empty.
    @Default('') String party,
    LedgerMethod? method,
    @Default(<LedgerReceipt>[]) List<LedgerReceipt> receipts,
    @Default(LedgerSource.manual) LedgerSource source,

    /// A dues line's due, share, and payment (LEDGER-5).
    String? dueId,
    String? chargeId,
    String? paymentId,

    /// Removed (LEDGER-3): when, by whom (a uid), and, when the server did
    /// it because the payment was taken back or its due deleted in Dues,
    /// why. [removedBy] is set the moment the app removes it, before the
    /// server's time comes back.
    DateTime? removedAt,
    String? removedBy,
    LedgerRemovedReason? removedReason,
    @Default('') String createdBy,
    DateTime? createdAt,
    @Default('') String updatedBy,
    DateTime? updatedAt,
  }) = _LedgerEntry;

  const new _();

  bool get isIn => direction == LedgerDirection.moneyIn;

  /// What it does to the balance: plus for money in, minus for money out,
  /// nothing once removed.
  int get signedCents => removed ? 0 : (isIn ? amountCents : -amountCents);

  bool get removed =>
      removedAt != null || removedBy != null || removedReason != null;

  bool get fromDues => source == LedgerSource.dues;

  /// Changed after it was added (LEDGER-3: "Edited by Sam · Dec 5"): saved
  /// again more than a minute later. Removing it is said on its own.
  bool get edited {
    final made = createdAt;
    final changed = updatedAt;
    if (made == null || changed == null || removed) return false;
    return changed.difference(made) > const Duration(minutes: 1);
  }

  /// "2026-12" for its month (LEDGER-1).
  String get month =>
      occurredOn.length >= 7 ? occurredOn.substring(0, 7) : occurredOn;
}

/// A team's balance, money in, money out, and how many lines count, as the
/// server keeps it (`ledgerSummaries/{groupId}`, a cache of the team's
/// lines, LEDGER-1).
@freezed
abstract class LedgerSummary with _$LedgerSummary {
  const factory({
    @Default(0) int inCents,
    @Default(0) int outCents,
    @Default(0) int balanceCents,
    @Default(0) int entryCount,

    /// What's still unpaid across every due (DUES-5's Unpaid), kept beside
    /// the balance for the owner and the treasurers, who don't see whose
    /// it is (LEDGER-1); null on a team that has never had dues.
    int? duesUnpaidCents,
  }) = _LedgerSummary;
}

/// A treasurer (LEDGER-2): someone the owner lets see the ledger, at
/// [LedgerLevel.read], or add, edit, and remove lines too, at
/// [LedgerLevel.readWrite]. Only the owner sees who they are.
typedef LedgerTreasurer = ({UserId uid, LedgerLevel level});

/// How much of the ledger someone may do (LEDGER-2), by [owner], [record]
/// and [superAdmin]: the owner reads and writes it always, with no record
/// (ARCH D104); a treasurer as their record says; a super admin reads it;
/// anyone else, nothing.
LedgerLevel? ledgerLevelOf({
  required bool owner,
  required LedgerLevel? record,
  bool superAdmin = false,
}) {
  if (owner) return LedgerLevel.readWrite;
  if (record != null) return record;
  return superAdmin ? LedgerLevel.read : null;
}

/// The ID of the line that copies dues payment [paymentId] on share
/// [chargeId] into the ledger (LEDGER-5): one per payment, which the rules
/// check, so a payment is never in it twice.
String ledgerDuesLineId(String chargeId, String paymentId) =>
    'due_${chargeId}_$paymentId';

/// Which lines the Ledger shows (LEDGER-1): all, money in, money out, or
/// one category; removed ones only with Show removed.
@freezed
abstract class LedgerFilter with _$LedgerFilter {
  const factory({
    LedgerDirection? direction,
    LedgerCategory? category,
    @Default(false) bool showRemoved,
  }) = _LedgerFilter;

  const new _();

  bool shows(LedgerEntry e) =>
      (showRemoved || !e.removed) &&
      (direction == null || e.direction == direction) &&
      (category == null || e.category == category);
}

/// Money in and out of a ledger's lines that count, for a month or a
/// category (LEDGER-1).
typedef LedgerTotals = ({int inCents, int outCents});

LedgerTotals ledgerTotals(Iterable<LedgerEntry> entries) {
  var inCents = 0;
  var outCents = 0;
  for (final e in entries) {
    if (e.removed) continue;
    if (e.isIn) {
      inCents += e.amountCents;
    } else {
      outCents += e.amountCents;
    }
  }
  return (inCents: inCents, outCents: outCents);
}

/// One month of the Ledger (LEDGER-1): its lines, newest first, and its
/// money in and out.
typedef LedgerMonth = ({String month, List<LedgerEntry> entries});

/// Newest first: the later day, then the later added (one just added, with
/// no server time yet, on top).
int compareLedgerEntries(LedgerEntry a, LedgerEntry b) {
  final day = b.occurredOn.compareTo(a.occurredOn);
  if (day != 0) return day;
  int at(LedgerEntry e) => e.createdAt?.millisecondsSinceEpoch ?? 1 << 53;
  return at(b).compareTo(at(a));
}

/// [entries] by month, newest first (LEDGER-1).
List<LedgerMonth> ledgerMonths(Iterable<LedgerEntry> entries) {
  final sorted = entries.toList()..sort(compareLedgerEntries);
  final months = <LedgerMonth>[];
  for (final e in sorted) {
    if (months.isEmpty || months.last.month != e.month) {
      months.add((month: e.month, entries: [e]));
    } else {
      months.last.entries.add(e);
    }
  }
  return months;
}

/// The words a CSV export uses (LEDGER-6), from the app's language.
typedef LedgerCsvWords = ({
  List<String> headers,
  String Function(LedgerEntry e) direction,
  String Function(LedgerCategory c) category,
  String Function(LedgerMethod m) method,
  String Function(LedgerSource s) source,
  String Function(String uid) name,
  String Function(int cents) amount,
});

/// The ledger as CSV (LEDGER-6): a header, then each line that counts from
/// [from] to [to] (days, "2026-12-01", either open), oldest first, with
/// the balance after it. The balance runs over every line in [all], so a
/// month's export carries the balance it really had. Removed lines are
/// left out, receipts are a count (their links never leave the app), and
/// every cell is safe to open in a spreadsheet ([csvCell]).
String ledgerCsv(
  Iterable<LedgerEntry> all,
  LedgerCsvWords words, {
  String? from,
  String? to,
}) {
  final counted = all.where((e) => !e.removed).toList()
    ..sort((a, b) => compareLedgerEntries(b, a));
  final rows = <List<String>>[words.headers];
  var balance = 0;
  for (final e in counted) {
    balance += e.signedCents;
    if (from != null && e.occurredOn.compareTo(from) < 0) continue;
    if (to != null && e.occurredOn.compareTo(to) > 0) continue;
    rows.add([
      e.occurredOn,
      words.direction(e),
      words.category(e.category),
      e.title,
      e.party,
      if (e.method case final m?) words.method(m) else '',
      words.amount(e.signedCents),
      words.amount(balance),
      words.source(e.source),
      '${e.receipts.length}',
      e.note,
      words.name(e.createdBy),
      if (e.edited) words.name(e.updatedBy) else '',
    ]);
  }
  return '${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';
}

/// One CSV cell (RFC 4180): quoted when it holds a comma, quote, or line
/// break, and, when it starts as a spreadsheet formula would ("=", "+",
/// "-", "@", a tab, or a carriage return), led by an apostrophe so Excel
/// and Sheets show it as text and never run it (LEDGER-6). A plain number
/// such as "-12.50" stays a number.
String csvCell(String s) {
  var v = s;
  final number = RegExp(r'^-?\$?[0-9][0-9,]*(\.[0-9]+)?$').hasMatch(v);
  if (!number && v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
  if (v.contains(RegExp('[",\r\n]'))) v = '"${v.replaceAll('"', '""')}"';
  return v;
}

/// What a CSV export covers (LEDGER-6): this month, everything, or the
/// days from one to another.
@freezed
abstract class LedgerExportRange with _$LedgerExportRange {
  const factory({String? from, String? to}) = _LedgerExportRange;

  const new _();

  /// "ledger-2026-12.csv", "ledger.csv", or "ledger-2026-11-01-to-2026-11-30.csv".
  String fileName(String team) {
    final base = _slug(team);
    final name = base.isEmpty ? 'ledger' : '$base-ledger';
    if (from == null && to == null) return '$name.csv';
    if (from != null && to != null && from!.length >= 7) {
      final month = from!.substring(0, 7);
      if (from == '$month-01' && to!.startsWith(month) && _lastDay(to!)) {
        return '$name-$month.csv';
      }
    }
    return '$name-${from ?? 'start'}-to-${to ?? 'now'}.csv';
  }

  // In UTC, so a clock change on the last day never moves it.
  static bool _lastDay(String day) {
    final d = DateTime.tryParse(day);
    return d != null && DateTime.utc(d.year, d.month, d.day + 1).day == 1;
  }

  static String _slug(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

/// This month, "2026-12-01" to "2026-12-31", on [today].
LedgerExportRange ledgerThisMonth(DateTime today) {
  final first = DateTime(today.year, today.month);
  final last = DateTime(today.year, today.month + 1, 0);
  String day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
  return LedgerExportRange(from: day(first), to: day(last));
}
