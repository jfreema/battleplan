import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/ledger/domain/ledger.dart';

/// A page of a team's lines, newest first, and where the next one starts
/// (null at the end).
typedef LedgerPage = ({List<LedgerEntry> entries, PageCursor? next});

/// Owns `ledgerEntries`, `ledgerAccess`, and `ledgerSummaries` (LEDGER-1
/// to LEDGER-6, ARCH §6.2), and receipts under `groups/{g}/ledger/`. Lines
/// are written straight to Firestore, which checks who may and what each
/// holds; treasurers change only through the `setLedgerAccess` callable,
/// the owner's; the server keeps the summary. Dues lines (LEDGER-5) are
/// the dues repository's to write, in the same transaction as their
/// payment. Each write throws a failure when refused.
abstract interface class LedgerRepository {
  /// The teams where [uid] is a treasurer, and at what level (LEDGER-2):
  /// their own records, which tell the app where to show the Ledger.
  Stream<Map<GroupId, LedgerLevel>> watchMyAccess(UserId uid);

  /// The team's treasurers (the owner, LEDGER-2).
  Stream<List<LedgerTreasurer>> watchTreasurers(GroupId groupId);

  /// Makes [uid] a treasurer at [level], changes it, or with null ends it,
  /// on the server (the owner only).
  Future<void> setAccess(GroupId groupId, UserId uid, LedgerLevel? level);

  /// The balance, money in, and money out (LEDGER-1); null until the team
  /// has a line.
  Stream<LedgerSummary?> watchSummary(GroupId groupId);

  /// The newest lines, up to [Limits.queryLimitMax], live.
  Stream<LedgerPage> watchFirstPage(GroupId groupId);

  /// The next page after [cursor], once.
  Future<LedgerPage> loadMore(GroupId groupId, PageCursor cursor);

  /// Every line of the team, page after page, for a CSV export (LEDGER-6).
  Future<List<LedgerEntry>> loadAll(GroupId groupId);

  /// One line, live; null once it can't be read.
  Stream<LedgerEntry?> watchEntry(String id);

  /// The payments on share [chargeId] that are in the ledger, removed or
  /// not (LEDGER-5): Add to ledger offers the rest.
  Stream<Set<String>> watchDuesLinePayments(GroupId groupId, String chargeId);

  /// A new line's ID, which its receipts' folder takes before it's saved.
  String newEntryId();

  /// Uploads a receipt for line [entryId], which may not be saved yet,
  /// and returns it as the line keeps it.
  Future<LedgerReceipt> uploadReceipt(
    GroupId groupId,
    String entryId, {
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  });

  /// A receipt's bytes, for the viewer and Share; null if it can't be read.
  Future<Uint8List?> receiptBytes(String path);

  /// Saves [entry] as a new line typed in on the Ledger, in [by]'s name.
  Future<void> add(LedgerEntry entry, {required UserId by});

  /// Saves [entry]'s new fields over the line it was (a typed-in one).
  Future<void> edit(LedgerEntry entry, {required UserId by});

  /// Removes [entry]: it stays, struck through, and counts for nothing.
  Future<void> remove(LedgerEntry entry, {required UserId by});
}
