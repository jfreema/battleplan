// The Firestore ledger repository (LEDGER-1 to LEDGER-6, ARCH §6.2): what
// it writes for a typed-in line, an edit and a removal; how it reads lines,
// a page at a time, the summary, treasurers and my own records; receipts in
// Storage; what it sends setLedgerAccess; and Add to ledger from Dues,
// written beside the payment in one transaction.
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/dues/data/firestore_dues_repository.dart';
import 'package:battleplan/features/ledger/data/firestore_ledger_repository.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_functions.dart';

const _g = GroupId('g1');
const _me = UserId('coach');

void main() {
  late FakeFirebaseFirestore db;
  late FakeFunctions fns;
  late MockFirebaseStorage storage;
  late FirestoreLedgerRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    fns = FakeFunctions();
    storage = MockFirebaseStorage();
    repo = FirestoreLedgerRepository(db, fns, storage);
  });

  LedgerEntry line(String id, {String day = '2026-12-03', int cents = 4500}) =>
      LedgerEntry(
        id: id,
        groupId: _g,
        direction: LedgerDirection.moneyOut,
        amountCents: cents,
        occurredOn: day,
        title: 'Field rental',
        category: LedgerCategory.fields,
      );

  test('adds a typed-in line, edits it, and removes it with a stamp '
      '(LEDGER-3)', () async {
    final id = repo.newEntryId();
    final receipt = await repo.uploadReceipt(
      _g,
      id,
      fileName: 'Dec/receipt-1.jpg',
      bytes: Uint8List.fromList([1, 2, 3]),
      contentType: 'image/jpeg',
    );
    expect(receipt.path, 'groups/g1/ledger/$id/Dec_receipt-1.jpg');
    expect(receipt.sizeBytes, 3);
    expect(await repo.receiptBytes(receipt.path), [1, 2, 3]);
    expect(await repo.receiptBytes('groups/g1/ledger/x/missing.jpg'), isNull);

    await repo.add(
      line(id).copyWith(
        title: '  Field rental  ',
        party: 'Parks Dept',
        method: LedgerMethod.check,
        note: 'x' * 400,
        receipts: [receipt],
      ),
      by: _me,
    );
    var d = (await db.doc('ledgerEntries/$id').get()).data()!;
    expect(d['groupId'], 'g1');
    expect(d['direction'], 'moneyOut');
    expect(d['amountCents'], 4500);
    expect(d['occurredOn'], '2026-12-03');
    expect(d['title'], 'Field rental');
    expect(d['note'], hasLength(Limits.ledgerNoteMax));
    expect(d['category'], 'fields');
    expect(d['party'], 'Parks Dept');
    expect(d['method'], 'check');
    expect(d['source'], 'manual');
    expect(d['removedAt'], isNull);
    expect(d['removedBy'], isNull);
    expect(d['createdBy'], 'coach');
    expect(d['updatedBy'], 'coach');
    expect(d['receipts'], [
      {
        'path': receipt.path,
        'name': 'Dec_receipt-1.jpg',
        'contentType': 'image/jpeg',
        'sizeBytes': 3,
      },
    ]);

    final read = (await repo.watchEntry(id).first)!;
    expect(read.title, 'Field rental');
    expect(read.receipts.single.path, receipt.path);
    expect(read.fromDues, isFalse);
    expect(read.signedCents, -4500);

    await repo.edit(
      read.copyWith(amountCents: 5000, method: null, receipts: const []),
      by: const UserId('sam'),
    );
    d = (await db.doc('ledgerEntries/$id').get()).data()!;
    expect(d['amountCents'], 5000);
    expect(d['method'], isNull);
    expect(d['receipts'], isEmpty);
    expect(d['createdBy'], 'coach');
    expect(d['updatedBy'], 'sam');

    await repo.remove(read, by: const UserId('sam'));
    d = (await db.doc('ledgerEntries/$id').get()).data()!;
    expect(d['removedAt'], isA<Timestamp>());
    expect(d['removedBy'], 'sam');
    final removed = (await repo.watchEntry(id).first)!;
    expect(removed.removed, isTrue);
    expect(removed.signedCents, 0);
    // Never deleted.
    expect((await db.doc('ledgerEntries/$id').get()).exists, isTrue);
  });

  test('a missing line reads as none', () async {
    expect(await repo.watchEntry('nope').first, isNull);
  });

  test('lines come newest first, a page at a time, and all for the CSV '
      '(LEDGER-1, LEDGER-6)', () async {
    final at = Timestamp.fromDate(DateTime.utc(2026, 12));
    for (var i = 0; i < Limits.queryLimitMax + 5; i++) {
      await db.doc('ledgerEntries/l$i').set({
        'groupId': 'g1',
        'direction': i.isEven ? 'moneyIn' : 'moneyOut',
        'amountCents': 100,
        'occurredOn': '2026-${(i % 12 + 1).toString().padLeft(2, '0')}-01',
        'title': 'Line $i',
        'category': 'other',
        'source': 'manual',
        'createdAt': at,
        'createdBy': 'coach',
      });
    }
    // Another team's line never shows.
    await db.doc('ledgerEntries/other').set({
      'groupId': 'g2',
      'occurredOn': '2026-12-31',
      'createdAt': at,
    });
    final first = await repo.watchFirstPage(_g).first;
    expect(first.entries, hasLength(Limits.queryLimitMax));
    expect(first.entries.first.occurredOn, '2026-12-01');
    expect(first.next, isNotNull);
    final more = await repo.loadMore(_g, first.next!);
    expect(more.entries, hasLength(5));
    expect(more.next, isNull);
    final all = await repo.loadAll(_g);
    expect(all, hasLength(Limits.queryLimitMax + 5));
    expect(all.map((e) => e.groupId).toSet(), {_g});
  });

  test('the summary, treasurers, and my own records', () async {
    expect(await repo.watchSummary(_g).first, isNull);
    await db.doc('ledgerSummaries/g1').set({
      'groupId': 'g1',
      'inCents': 10000,
      'outCents': 2500,
      'balanceCents': 7500,
      'entryCount': 4,
    });
    expect(
      await repo.watchSummary(_g).first,
      const LedgerSummary(
        inCents: 10000,
        outCents: 2500,
        balanceCents: 7500,
        entryCount: 4,
      ),
    );

    await db.doc('ledgerAccess/g1_sam').set({
      'groupId': 'g1',
      'uid': 'sam',
      'level': 'read',
    });
    await db.doc('ledgerAccess/g1_pat').set({
      'groupId': 'g1',
      'uid': 'pat',
      'level': 'readWrite',
    });
    await db.doc('ledgerAccess/g2_sam').set({
      'groupId': 'g2',
      'uid': 'sam',
      'level': 'readWrite',
    });
    // A level from a newer app is left out.
    await db.doc('ledgerAccess/g3_sam').set({
      'groupId': 'g3',
      'uid': 'sam',
      'level': 'audit',
    });
    final treasurers = await repo.watchTreasurers(_g).first;
    expect(treasurers.map((t) => (t.uid.value, t.level)).toSet(), {
      ('sam', LedgerLevel.read),
      ('pat', LedgerLevel.readWrite),
    });
    expect(await repo.watchMyAccess(const UserId('sam')).first, {
      _g: LedgerLevel.read,
      const GroupId('g2'): LedgerLevel.readWrite,
    });
  });

  test('a treasurer is set and taken away through setLedgerAccess, and its '
      'refusals become failures (LEDGER-2)', () async {
    await repo.setAccess(_g, const UserId('sam'), LedgerLevel.readWrite);
    expect(fns.lastData('setLedgerAccess'), {
      'groupId': 'g1',
      'uid': 'sam',
      'level': 'readWrite',
    });
    await repo.setAccess(_g, const UserId('sam'), null);
    expect(fns.lastData('setLedgerAccess'), {
      'groupId': 'g1',
      'uid': 'sam',
      'level': null,
    });
    for (final (code, type) in [
      ('permission-denied', PermissionDenied),
      ('failed-precondition', PermissionDenied),
      ('not-found', NotFound),
      ('invalid-argument', InvalidInput),
      ('unauthenticated', Unauthenticated),
      ('unavailable', Offline),
      ('internal', UnknownFailure),
    ]) {
      fns.fail('setLedgerAccess', code);
      await expectLater(
        repo.setAccess(_g, const UserId('sam'), LedgerLevel.read),
        throwsA(isA<AppFailure>().having((f) => f.runtimeType, 'type', type)),
      );
    }
  });

  test(
    'reads unknown values safely, and leaves out a line it cannot read',
    () async {
      final e = ledgerEntryFromFirestore('x', {
        'groupId': 'g1',
        'direction': 'sideways',
        'category': 'snacks',
        'method': 'barter',
        'source': 'import',
        'removedReason': 'mystery',
        'receipts': [
          'not a map',
          {'name': 'no path'},
          {'path': 'groups/g1/ledger/x/a.jpg', 'sizeBytes': 9.0},
        ],
      });
      expect(e.direction, LedgerDirection.moneyOut);
      expect(e.category, LedgerCategory.other);
      expect(e.method, isNull);
      expect(e.source, LedgerSource.manual);
      expect(e.removedReason, isNull);
      expect(e.receipts.single.sizeBytes, 9);
      expect(e.amountCents, 0);
      expect(ledgerSummaryFromFirestore(const {}).balanceCents, 0);
      // Unpaid dues (DUES-6): none until the team has had dues.
      expect(ledgerSummaryFromFirestore(const {}).duesUnpaidCents, isNull);
      expect(
        ledgerSummaryFromFirestore(const {'duesUnpaidCents': 12000.0})
            .duesUnpaidCents,
        12000,
      );

      // A server-removed line counts as removed before its time arrives.
      final undone = ledgerEntryFromFirestore('y', {
        'groupId': 'g1',
        'removedReason': 'paymentUndone',
      });
      expect(undone.removed, isTrue);
      expect(undone.removedReason, LedgerRemovedReason.paymentUndone);

      await db.doc('ledgerEntries/bad').set({
        'groupId': 'g1',
        'occurredOn': '2026-12-02',
        'createdAt': Timestamp.now(),
        'amountCents': 'lots',
      });
      await db.doc('ledgerEntries/good').set({
        'groupId': 'g1',
        'occurredOn': '2026-12-01',
        'createdAt': Timestamp.now(),
        'amountCents': 100,
      });
      final page = await repo.watchFirstPage(_g).first;
      expect(page.entries.map((e) => e.id), ['good']);
    },
  );

  test('a page cursor past the last line ends the list', () async {
    await db.doc('ledgerEntries/a').set({
      'groupId': 'g1',
      'occurredOn': '2026-12-01',
      'createdAt': Timestamp.now(),
    });
    final snap = await db.doc('ledgerEntries/a').get();
    final more = await repo.loadMore(_g, PageCursor(snap));
    expect(more.entries, isEmpty);
    expect(more.next, isNull);
  });

  group('Add to ledger from Dues (LEDGER-5)', () {
    Map<String, Object?> share() => {
      'groupId': 'g1',
      'dueId': 'd1',
      'title': 'Uniform fee',
      'amountCents': 4500,
      'dueOn': '2026-11-30',
      'participantType': 'player',
      'participantId': 'emma',
      'participantName': 'Emma #7',
      'status': 'owed',
      'paidAt': null,
      'updatedBy': 'coach',
    };

    test('a payment recorded with Add to ledger writes its line beside it, '
        'once', () async {
      final dues = FirestoreDuesRepository(db, fns);
      await db.doc('dueCharges/d1_emma').set(share());
      final charge = (await dues.watchDueCharges(_g, 'd1').first).single;
      await dues.recordPayment(
        charge,
        id: 'pay-aaaaaaaa',
        amountCents: 2000,
        paidOn: '2026-11-05',
        note: ' Venmo ',
        by: _me,
        ledger: true,
      );
      final id = ledgerDuesLineId('d1_emma', 'pay-aaaaaaaa');
      expect(id, 'due_d1_emma_pay-aaaaaaaa');
      final d = (await db.doc('ledgerEntries/$id').get()).data()!;
      expect(d['groupId'], 'g1');
      expect(d['direction'], 'moneyIn');
      expect(d['amountCents'], 2000);
      expect(d['occurredOn'], '2026-11-05');
      expect(d['title'], 'Uniform fee');
      expect(d['party'], 'Emma #7');
      expect(d['category'], 'dues');
      expect(d['source'], 'dues');
      expect(d['method'], isNull);
      expect(d['receipts'], isEmpty);
      expect(d['note'], 'Venmo');
      expect(d['dueId'], 'd1');
      expect(d['chargeId'], 'd1_emma');
      // The payment exactly as the share holds it, which the rules compare.
      final stored =
          ((await db.doc('dueCharges/d1_emma').get()).data()!['payments']
                  as List)
              .single;
      expect(d['payment'], stored);
      expect(d['createdBy'], 'coach');

      // The line reads as from Dues, and the share's payments in the
      // ledger know it.
      final read = (await repo.watchEntry(id).first)!;
      expect(read.fromDues, isTrue);
      expect(read.paymentId, 'pay-aaaaaaaa');
      expect(await repo.watchDuesLinePayments(_g, 'd1_emma').first, {
        'pay-aaaaaaaa',
      });

      // A retry writes nothing more.
      await db.doc('ledgerEntries/$id').update({'title': 'kept'});
      await dues.recordPayment(
        charge,
        id: 'pay-aaaaaaaa',
        amountCents: 2000,
        paidOn: '2026-11-05',
        by: _me,
        ledger: true,
      );
      expect(
        (await db.doc('ledgerEntries/$id').get()).data()!['title'],
        'kept',
      );
    });

    test('without Add to ledger, no line', () async {
      final dues = FirestoreDuesRepository(db, fns);
      await db.doc('dueCharges/d1_emma').set(share());
      final charge = (await dues.watchDueCharges(_g, 'd1').first).single;
      await dues.recordPayment(
        charge,
        id: 'pay-bbbbbbbb',
        paidOn: '2026-11-05',
        by: _me,
      );
      expect((await db.collection('ledgerEntries').get()).docs, isEmpty);
    });

    test('an earlier payment goes in exactly as recorded; a gone one is not '
        'found', () async {
      final dues = FirestoreDuesRepository(db, fns);
      await db.doc('dueCharges/d1_emma').set({
        ...share(),
        'paidCents': 4500,
        'status': 'paid',
        'payments': [
          {
            'id': 'pay-cccccccc',
            'amountCents': 4500,
            'paidOn': '2026-10-01',
            'by': 'sam',
            'note': 'Cash',
          },
        ],
      });
      final charge = (await dues.watchDueCharges(_g, 'd1').first).single;
      await dues.addToLedger(charge, 'pay-cccccccc', by: _me);
      final d = (await db.doc('ledgerEntries/due_d1_emma_pay-cccccccc').get())
          .data()!;
      expect(d['amountCents'], 4500);
      expect(d['occurredOn'], '2026-10-01');
      expect(d['note'], 'Cash');
      expect(d['payment'], {
        'id': 'pay-cccccccc',
        'amountCents': 4500,
        'paidOn': '2026-10-01',
        'by': 'sam',
        'note': 'Cash',
      });
      // Added by whoever added it to the ledger.
      expect(d['createdBy'], 'coach');

      await expectLater(
        dues.addToLedger(charge, 'pay-gone', by: _me),
        throwsA(isA<NotFound>()),
      );
      await db.doc('dueCharges/d1_emma').delete();
      await expectLater(
        dues.addToLedger(charge, 'pay-cccccccc', by: _me),
        throwsA(isA<NotFound>()),
      );
    });
  });
}
