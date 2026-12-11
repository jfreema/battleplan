import 'dart:async';
import 'dart:typed_data';

import 'package:battleplan/core/bad_records.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/documents/domain/document_rules.dart'
    show storageFileName;
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:battleplan/features/ledger/domain/ledger_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// The ledger in Firestore and its receipts in Storage (LEDGER-1 to
/// LEDGER-6, ARCH §6.2, §6.11). A receipt goes up first, into its line's
/// own folder; then the line is written under the rules, which check every
/// field, that only the owner and Read and write treasurers write, and
/// that a receipt is in the line's folder. Lines are never deleted:
/// removing one stamps it. Treasurers change through `setLedgerAccess`;
/// `onLedgerEntryWritten` keeps the summary and deletes a receipt taken
/// off a line.
class FirestoreLedgerRepository implements LedgerRepository {
  new(this._db, this._functions, this._storage, {BadRecords? badRecords})
    : _bad = badRecords ?? BadRecords();

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseStorage _storage;

  /// Leaves out a line that can't be read, and says so (#40).
  final BadRecords _bad;

  CollectionReference<Map<String, dynamic>> get _entries =>
      _db.collection(Collections.ledgerEntries);
  CollectionReference<Map<String, dynamic>> get _access =>
      _db.collection(Collections.ledgerAccess);

  @override
  Stream<Map<GroupId, LedgerLevel>> watchMyAccess(UserId uid) => _access
      .where('uid', isEqualTo: uid.value)
      .limit(Limits.queryLimitMax)
      .snapshots()
      .map(
        (q) => {
          for (final d in q.docs)
            GroupId(d.data()['groupId'] as String? ?? ''):
                ?LedgerLevel.tryParse(d.data()['level'] as String?),
        },
      );

  @override
  Stream<List<LedgerTreasurer>> watchTreasurers(GroupId groupId) => _access
      .where('groupId', isEqualTo: groupId.value)
      .limit(Limits.queryLimitMax)
      .snapshots()
      .map(
        (q) => [
          for (final d in q.docs)
            if (LedgerLevel.tryParse(d.data()['level'] as String?)
                case final level?)
              (uid: UserId(d.data()['uid'] as String? ?? ''), level: level),
        ],
      );

  @override
  Future<void> setAccess(
    GroupId groupId,
    UserId uid,
    LedgerLevel? level,
  ) async {
    try {
      await _functions.httpsCallable('setLedgerAccess').call<Object?>({
        'groupId': groupId.value,
        'uid': uid.value,
        'level': level?.value,
      });
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(message),
        'failed-precondition' => PermissionDenied(message),
        'not-found' => NotFound(message),
        'invalid-argument' => InvalidInput(message),
        'unauthenticated' => Unauthenticated(message),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Stream<LedgerSummary?> watchSummary(GroupId groupId) => _db
      .collection(Collections.ledgerSummaries)
      .doc(groupId.value)
      .snapshots()
      .map((d) => d.exists ? ledgerSummaryFromFirestore(d.data()!) : null);

  /// The team's lines, newest first (the index on groupId, occurredOn
  /// descending, createdAt descending).
  Query<Map<String, dynamic>> _ordered(GroupId groupId) => _entries
      .where('groupId', isEqualTo: groupId.value)
      .orderBy('occurredOn', descending: true)
      .orderBy('createdAt', descending: true);

  // The cursor is the last record read, good or not, so a bad one at the
  // end of a page never stops Load more.
  LedgerPage _page(QuerySnapshot<Map<String, dynamic>> q) => (
    entries: [
      for (final d in q.docs) ?_bad.read('ledger line', d.id, () => _read(d)),
    ],
    next: q.docs.length < Limits.queryLimitMax ? null : PageCursor(q.docs.last),
  );

  LedgerEntry _read(DocumentSnapshot<Map<String, dynamic>> d) =>
      ledgerEntryFromFirestore(d.id, d.data()!);

  @override
  Stream<LedgerPage> watchFirstPage(GroupId groupId) =>
      _ordered(groupId).limit(Limits.queryLimitMax).snapshots().map(_page);

  @override
  Future<LedgerPage> loadMore(GroupId groupId, PageCursor cursor) async {
    final last = cursor.handle as DocumentSnapshot<Object?>;
    try {
      return _page(
        await _ordered(groupId)
            .startAfterDocument(last)
            .limit(Limits.queryLimitMax)
            .get(),
      );
    } on FirebaseException catch (e) {
      throw _failure(e);
    }
  }

  @override
  Future<List<LedgerEntry>> loadAll(GroupId groupId) async {
    final all = <LedgerEntry>[];
    try {
      var q = await _ordered(groupId).limit(Limits.queryLimitMax).get();
      while (true) {
        final page = _page(q);
        all.addAll(page.entries);
        final next = page.next;
        if (next == null) return all;
        q = await _ordered(groupId)
            .startAfterDocument(next.handle as DocumentSnapshot<Object?>)
            .limit(Limits.queryLimitMax)
            .get();
      }
    } on FirebaseException catch (e) {
      throw _failure(e);
    }
  }

  @override
  Stream<LedgerEntry?> watchEntry(String id) {
    final controller = StreamController<LedgerEntry?>();
    final sub = _entries
        .doc(id)
        .snapshots()
        // Offline, a line that was never cached reads as missing; wait for
        // the server rather than call a live one gone.
        .where((d) => d.exists || !d.metadata.isFromCache)
        .listen(
          (d) {
            if (!d.exists) return controller.add(null);
            try {
              controller.add(_bad.readOne('ledger line', d.id, () => _read(d)));
            } on Object catch (e, stack) {
              controller.addError(e, stack);
            }
          },
          // A line someone may no longer see (access taken away), or one
          // that never was: the rules can't check a missing line's team.
          onError: (Object e) =>
              e is FirebaseException && e.code == 'permission-denied'
              ? controller.add(null)
              : controller.addError(e),
        );
    controller.onCancel = sub.cancel;
    return controller.stream;
  }

  @override
  Stream<Set<String>> watchDuesLinePayments(GroupId groupId, String chargeId) =>
      _entries
          // Two equality filters need no composite index.
          .where('groupId', isEqualTo: groupId.value)
          .where('chargeId', isEqualTo: chargeId)
          .limit(Limits.queryLimitMax)
          .snapshots()
          .map(
            (q) => {
              for (final d in q.docs)
                if ((d.data()['payment'] as Map?)?['id'] case final String id)
                  id,
            },
          );

  @override
  String newEntryId() => _entries.doc().id;

  @override
  Future<LedgerReceipt> uploadReceipt(
    GroupId groupId,
    String entryId, {
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final name = storageFileName(fileName);
    final path = 'groups/${groupId.value}/ledger/$entryId/$name';
    try {
      await _storage
          .ref(path)
          .putData(bytes, SettableMetadata(contentType: contentType));
    } on FirebaseException catch (e) {
      throw _failure(e);
    }
    return LedgerReceipt(
      path: path,
      name: name,
      contentType: contentType,
      sizeBytes: bytes.length,
    );
  }

  @override
  Future<Uint8List?> receiptBytes(String path) async {
    try {
      // getData's own cap is 10 MB, the largest receipt there is.
      return await _storage.ref(path).getData();
    } on FirebaseException {
      return null;
    }
  }

  @override
  Future<void> add(LedgerEntry entry, {required UserId by}) => _write(
    () => _entries.doc(entry.id).set({
      ...ledgerEntryFields(entry),
      'groupId': entry.groupId.value,
      'source': LedgerSource.manual.value,
      'removedAt': null,
      'removedBy': null,
      'createdBy': by.value,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedBy': by.value,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  @override
  Future<void> edit(LedgerEntry entry, {required UserId by}) => _write(
    () => _entries.doc(entry.id).update({
      ...ledgerEntryFields(entry),
      'updatedBy': by.value,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  @override
  Future<void> remove(LedgerEntry entry, {required UserId by}) => _write(
    () => _entries.doc(entry.id).update({
      'removedAt': FieldValue.serverTimestamp(),
      'removedBy': by.value,
      'updatedBy': by.value,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  /// Runs a write, turning Firestore's refusals into the app's failures.
  static Future<void> _write(Future<void> Function() write) async {
    try {
      await write();
    } on FirebaseException catch (e) {
      throw _failure(e);
    }
  }
}

AppFailure _failure(FirebaseException e) => switch (e.code) {
  'permission-denied' || 'unauthorized' => PermissionDenied(e.code),
  'unavailable' || 'retry-limit-exceeded' => Offline(e.code),
  'not-found' => const NotFound(),
  'canceled' => UploadCanceled(e.code),
  _ => UnknownFailure(e.code),
};

String _clip(String s, int max) {
  final t = s.trim();
  return t.length <= max ? t : t.substring(0, max);
}

/// The fields of a typed-in line that Add entry and Edit write (LEDGER-3),
/// trimmed to their limits.
Map<String, Object?> ledgerEntryFields(LedgerEntry e) => {
  'direction': e.direction.value,
  'amountCents': e.amountCents,
  'occurredOn': e.occurredOn,
  'title': _clip(e.title, Limits.ledgerTitleMax),
  'note': _clip(e.note, Limits.ledgerNoteMax),
  'category': e.category.value,
  'party': _clip(e.party, Limits.ledgerPartyMax),
  'method': e.method?.value,
  'receipts': [
    for (final r in e.receipts.take(Limits.ledgerReceiptsMax))
      {
        'path': r.path,
        'name': r.name,
        'contentType': r.contentType,
        'sizeBytes': r.sizeBytes,
      },
  ],
};

DateTime? _time(Object? v) => v is Timestamp ? v.toDate() : null;

/// Reads a `ledgerEntries` document (ARCH §6.2). Unknown values read as
/// the safest ones, so a newer app's line never breaks the list.
LedgerEntry ledgerEntryFromFirestore(
  String id,
  Map<String, dynamic> x,
) => LedgerEntry(
  id: id,
  groupId: GroupId(x['groupId'] as String? ?? ''),
  direction:
      LedgerDirection.tryParse(x['direction'] as String?) ??
      LedgerDirection.moneyOut,
  amountCents: (x['amountCents'] as num?)?.toInt() ?? 0,
  occurredOn: x['occurredOn'] as String? ?? '',
  title: x['title'] as String? ?? '',
  note: x['note'] as String? ?? '',
  category:
      LedgerCategory.tryParse(x['category'] as String?) ?? LedgerCategory.other,
  party: x['party'] as String? ?? '',
  method: LedgerMethod.tryParse(x['method'] as String?),
  receipts: [
    for (final r in x['receipts'] as List? ?? const [])
      if (r is Map && r['path'] is String)
        LedgerReceipt(
          path: r['path'] as String,
          name: r['name'] as String? ?? '',
          contentType: r['contentType'] as String? ?? '',
          sizeBytes: (r['sizeBytes'] as num?)?.toInt() ?? 0,
        ),
  ],
  source: LedgerSource.tryParse(x['source'] as String?) ?? LedgerSource.manual,
  dueId: x['dueId'] as String?,
  chargeId: x['chargeId'] as String?,
  paymentId: (x['payment'] as Map?)?['id'] as String?,
  removedAt: _time(x['removedAt']),
  removedBy: x['removedBy'] as String?,
  removedReason: LedgerRemovedReason.tryParse(x['removedReason'] as String?),
  createdBy: x['createdBy'] as String? ?? '',
  createdAt: _time(x['createdAt']),
  updatedBy: x['updatedBy'] as String? ?? '',
  updatedAt: _time(x['updatedAt']),
);

/// Reads a `ledgerSummaries` document.
LedgerSummary ledgerSummaryFromFirestore(Map<String, dynamic> x) =>
    LedgerSummary(
      inCents: (x['inCents'] as num?)?.toInt() ?? 0,
      outCents: (x['outCents'] as num?)?.toInt() ?? 0,
      balanceCents: (x['balanceCents'] as num?)?.toInt() ?? 0,
      entryCount: (x['entryCount'] as num?)?.toInt() ?? 0,
      duesUnpaidCents: (x['duesUnpaidCents'] as num?)?.toInt(),
    );
