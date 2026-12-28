// The team ledger (LEDGER-1 to LEDGER-6, #182): only the owner and the
// treasurers the owner adds see it, from a Ledger pill on the Team card;
// Read and write treasurers add, edit and remove entries with receipts;
// the owner picks treasurers, which nobody else sees; dues payments go in
// with Add to ledger; the CSV export; a new season's carried balance; and
// receipts in Media.
import 'dart:convert';
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/groups/domain/media.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/season.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _g = GroupId('a');

void main() {
  // Pat owns Thunder; Sam is an admin; Una is a member; Nia is invited.
  List<Membership> people() => [
    testMembership('a', 'pat', role: MemberRole.owner, name: 'Pat Owner'),
    testMembership('a', 'sam', role: MemberRole.admin, name: 'Sam Rivera'),
    testMembership('a', 'una', name: 'Una Park'),
    testMembership('a', 'nia', name: 'Nia Lee').copyWith(pending: true),
  ];

  LedgerEntry line(
    String id, {
    String title = 'Field rental',
    int cents = 4500,
    bool moneyIn = false,
    String day = '2026-12-03',
    LedgerCategory category = LedgerCategory.fields,
  }) => LedgerEntry(
    id: id,
    groupId: _g,
    direction: moneyIn ? LedgerDirection.moneyIn : LedgerDirection.moneyOut,
    amountCents: cents,
    occurredOn: day,
    title: title,
    category: category,
    createdBy: 'pat',
    createdAt: DateTime.utc(2026, 12, 3, 9),
    updatedBy: 'pat',
    updatedAt: DateTime.utc(2026, 12, 3, 9),
  );

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  String path(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri.path;

  Future<FakeLedgerRepository> pumpAs(
    WidgetTester tester,
    String uid, {
    FakeLedgerRepository? ledger,
    bool superAdmin = false,
    FakeDuesRepository? dues,
    FakePhotoPicker? photoPicker,
    FakeFileChooser? fileChooser,
    FakeSharer? sharer,
    FakeGroupRepository? groupRepo,
    FakeMediaRepository? media,
    FakeLocalPrefs? prefs,
  }) async {
    final repo = ledger ?? FakeLedgerRepository();
    await pumpApp(
      tester,
      auth: FakeAuthRepository(
        user: AuthUser(
          uid: uid,
          email: '$uid@example.com',
          emailVerified: true,
          isSuperAdmin: superAdmin,
        ),
      ),
      groups: groupRepo == null
          ? {'a': testGroup('a', 'Thunder').copyWith(ledgerEnabled: true)}
          : const {},
      groupRepo: groupRepo,
      memberships: people(),
      ledgerRepo: repo,
      duesRepo: dues,
      photoPicker: photoPicker,
      fileChooser: fileChooser,
      sharer: sharer,
      media: media,
      prefs: prefs,
      size: const Size(800, 1600),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 10, 9)),
      ],
    );
    return repo;
  }

  group('who sees it (LEDGER-1, LEDGER-2)', () {
    testWidgets('the owner has Ledger on the Team card; a member and an '
        'admin who are not treasurers have neither the pill nor the page', (
      tester,
    ) async {
      await pumpAs(tester, 'pat');
      await go(tester, '/g/a/team');
      expect(find.text('Ledger'), findsOneWidget);
      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      expect(path(tester), '/g/a/ledger');
      expect(
        find.text(
          "The team's money in and out. Only you and the treasurers you add "
          'see it.',
        ),
        findsOneWidget,
      );
      expect(find.text('Add entry'), findsOneWidget);
    });

    for (final uid in ['sam', 'una']) {
      testWidgets('$uid, not a treasurer, sees no ledger', (tester) async {
        await pumpAs(tester, uid);
        await go(tester, '/g/a/team');
        expect(find.text('Ledger'), findsNothing);
        await go(tester, '/g/a/ledger');
        expect(find.text("You can't do that on this team."), findsOneWidget);
        expect(find.text('Add entry'), findsNothing);
        await go(tester, '/g/a/ledger/new');
        expect(find.text('Save'), findsNothing);
        expect(find.text('Amount'), findsNothing);
      });
    }

    testWidgets('a Read treasurer sees it and exports, but adds nothing and '
        "can't pick treasurers", (tester) async {
      final ledger = FakeLedgerRepository()
        ..mine = {_g: LedgerLevel.read}
        ..entries.add(line('l1'));
      await pumpAs(tester, 'una', ledger: ledger);
      await go(tester, '/g/a/team');
      expect(find.text('Ledger'), findsOneWidget);
      await go(tester, '/g/a/ledger');
      expect(
        find.text(
          "The team's money in and out. Only the owner and the treasurers "
          'they add see it.',
        ),
        findsOneWidget,
      );
      expect(find.text('Field rental'), findsOneWidget);
      expect(find.text('Add entry'), findsNothing);
      await tester.tap(find.byTooltip('Ledger options'));
      await tester.pumpAndSettle();
      expect(find.text('Export'), findsOneWidget);
      expect(find.text('Treasurers'), findsNothing);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      // An entry has no Edit or Remove for them.
      await tester.tap(find.text('Field rental'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ledger options'), findsNothing);
      await go(tester, '/g/a/ledger/treasurers');
      expect(find.text("You can't do that on this team."), findsOneWidget);
    });

    testWidgets('a Read and write treasurer adds entries', (tester) async {
      final ledger = FakeLedgerRepository()..mine = {_g: LedgerLevel.readWrite};
      await pumpAs(tester, 'sam', ledger: ledger);
      await go(tester, '/g/a/ledger');
      expect(find.text('Add entry'), findsOneWidget);
      expect(
        find.text(
          'Nothing here yet. Add what the team takes in and spends, or check '
          'Add to ledger when you record a dues payment.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('an archived team keeps its ledger to read', (tester) async {
      final ledger = FakeLedgerRepository()..entries.add(line('l1'));
      final groupRepo = FakeGroupRepository({
        'a': testGroup(
          'a',
          'Thunder',
        ).copyWith(archivedAt: DateTime(2026), ledgerEnabled: true),
      });
      await pumpAs(tester, 'pat', ledger: ledger, groupRepo: groupRepo);
      await go(tester, '/g/a/ledger');
      expect(find.text('Field rental'), findsOneWidget);
      expect(find.text('Add entry'), findsNothing);
    });
  });

  testWidgets('the list: the balance, months by name alone, the filter, and '
      'removed lines only when asked (LEDGER-1)', (tester) async {
    final ledger = FakeLedgerRepository()
      ..entries.addAll([
        line(
          'dues',
          title: 'Uniform fee',
          moneyIn: true,
          category: LedgerCategory.dues,
        ).copyWith(party: 'Emma #7', method: LedgerMethod.venmo),
        line('field', day: '2026-12-02', cents: 2000),
        line(
          'ref',
          title: 'Referees',
          day: '2026-11-20',
          cents: 1500,
        ).copyWith(category: LedgerCategory.officials, party: 'League'),
        line(
          'gone',
          title: 'Typo',
          day: '2026-12-01',
        ).copyWith(removedBy: 'pat', removedAt: DateTime.utc(2026, 12, 2)),
      ]);
    await pumpAs(tester, 'pat', ledger: ledger);
    await go(tester, '/g/a/ledger');
    // The panel: $45 in, $35 out, $10 balance.
    expect(
      find.bySemanticsLabel(r'Balance $10. Money in $45. Money out $35.'),
      findsOneWidget,
    );
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    // No month has totals of its own (#238).
    expect(find.textContaining(' net'), findsNothing);
    expect(find.textContaining(' in · '), findsNothing);
    expect(find.text(r'+$45'), findsOneWidget);
    expect(find.text(r'−$20'), findsOneWidget);
    expect(find.text('From Emma #7 · Venmo · Dec 3'), findsOneWidget);
    expect(find.text('To League · Nov 20'), findsOneWidget);
    expect(find.text('Typo'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Money out'));
    await tester.pumpAndSettle();
    expect(find.text('Uniform fee'), findsNothing);
    expect(find.text(r'Shown: $0 in, $35 out'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Officials'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Officials'));
    await tester.pumpAndSettle();
    expect(find.text('Referees'), findsOneWidget);
    expect(find.text('Field rental'), findsNothing);
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'All'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Show removed entries'));
    await tester.pumpAndSettle();
    expect(find.text('Typo'), findsOneWidget);
    expect(find.text('Dec 1 · Removed'), findsOneWidget);
  });

  group('entries (LEDGER-3, LEDGER-4)', () {
    testWidgets('Add entry checks the amount and what it is for, then saves '
        'with photos and a PDF uploaded as they are picked', (tester) async {
      final png = Uint8List.fromList(base64Decode(_tinyPng));
      final ledger = await pumpAs(
        tester,
        'pat',
        photoPicker: FakePhotoPicker([(bytes: png, contentType: 'image/png')])
          ..cameraPhoto = (bytes: png, contentType: 'image/jpeg'),
        fileChooser: FakeFileChooser(
          next: (
            name: 'invoice.pdf',
            size: 4,
            readBytes: () async => Uint8List.fromList([1, 2, 3, 4]),
          ),
        ),
      );
      await go(tester, '/g/a/ledger/new');
      Finder field(String label) => find.descendant(
        of: _labeled(label),
        matching: find.byType(TextField),
      );
      final add = find.widgetWithText(FilledButton, 'Add entry');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text(r'Enter an amount from $0.01 to $100,000.'), findsOne);
      await tester.enterText(field('Amount'), '100000.01');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text(r'Enter an amount from $0.01 to $100,000.'), findsOne);
      await tester.enterText(field('Amount'), r'$125.50');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text("Say what it's for."), findsOneWidget);
      expect(ledger.calls, isEmpty);

      await tester.enterText(field("What it's for"), 'Tournament entry');
      await tester.enterText(field('Paid to'), 'Summit Cup');
      // Picking Dues points to Add to ledger in Dues.
      await tester.tap(find.text('Other').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dues').last);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'To add a dues payment, check Add to ledger when you record it in '
          'Manage dues.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Dues').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tournaments').last);
      await tester.pumpAndSettle();

      for (final label in ['Take photo', 'Choose photos', 'Add PDF']) {
        final button = find.text(label);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }
      expect(ledger.calls.where((c) => c.startsWith('upload')), hasLength(3));
      expect(ledger.calls.last, 'upload groups/a/ledger/line1/invoice.pdf');
      expect(find.text('invoice.pdf'), findsOneWidget);
      // One taken back before saving.
      await tester.tap(find.byTooltip('Remove this receipt').first);
      await tester.pumpAndSettle();

      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(ledger.calls.last, 'add Tournament entry 12550');
      final saved = ledger.entries.single;
      expect(saved.id, 'line1');
      expect(saved.direction, LedgerDirection.moneyOut);
      expect(saved.category, LedgerCategory.tournaments);
      expect(saved.party, 'Summit Cup');
      expect(saved.occurredOn, '2026-12-10');
      expect(saved.receipts, hasLength(2));
      expect(saved.receipts.last.isPdf, isTrue);
      expect(path(tester), '/g/a/ledger');
      expect(find.text('Entry added.'), findsOneWidget);
    });

    testWidgets("an entry's details, Edit, and Remove struck through, never "
        'gone', (tester) async {
      final ledger = FakeLedgerRepository()
        ..entries.add(
          line('l1').copyWith(
            party: 'Parks Dept',
            method: LedgerMethod.check,
            note: 'Two fields',
            receipts: const [
              LedgerReceipt(
                path: 'groups/a/ledger/l1/r.pdf',
                name: 'r.pdf',
                contentType: 'application/pdf',
                sizeBytes: 2048,
              ),
            ],
          ),
        )
        ..files['groups/a/ledger/l1/r.pdf'] = Uint8List.fromList([1, 2]);
      await pumpAs(tester, 'pat', ledger: ledger);
      await go(tester, '/g/a/ledger/l1');
      expect(find.text('Field rental'), findsOneWidget);
      expect(find.text(r'−$45 · Money out'), findsOneWidget);
      expect(find.text('Parks Dept'), findsOneWidget);
      expect(find.text('Check'), findsOneWidget);
      expect(find.text('Two fields'), findsOneWidget);
      expect(find.text('Fields and facilities'), findsOneWidget);
      expect(find.text('Added by Pat Owner · Dec 3'), findsOneWidget);

      // The receipt opens full screen.
      await tester.tap(find.text('r.pdf'));
      await tester.pumpAndSettle();
      expect(find.text('PDF r.pdf (2 bytes)'), findsOneWidget);
      Navigator.of(tester.element(find.text('PDF r.pdf (2 bytes)'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ledger options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit entry'));
      await tester.pumpAndSettle();
      expect(path(tester), '/g/a/ledger/l1/edit');
      final amount = find.descendant(
        of: _labeled('Amount'),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(amount).controller!.text, '45');
      await tester.enterText(amount, '50');
      final save = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(ledger.calls.last, 'edit l1 Field rental 5000');
      expect(path(tester), '/g/a/ledger/l1');
      expect(find.text(r'−$50 · Money out'), findsOneWidget);
      expect(find.textContaining('Edited by Pat Owner · Dec '), findsOne);

      await tester.tap(find.byTooltip('Ledger options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove entry'));
      await tester.pumpAndSettle();
      expect(find.text('Remove this entry?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Remove entry'));
      await tester.pumpAndSettle();
      expect(ledger.calls.last, 'remove l1');
      expect(find.textContaining('Removed by Pat Owner · Dec '), findsOne);
      expect(
        find.text(
          "A removed entry stays in the ledger but doesn't count toward the "
          'balance.',
        ),
        findsOneWidget,
      );
      // Nothing more to do with it.
      expect(find.byTooltip('Ledger options'), findsNothing);
    });

    testWidgets("a line from Dues is removed, not edited, and says where it's "
        'changed', (tester) async {
      final ledger = FakeLedgerRepository()
        ..entries.add(
          line(
            'due_d1_emma_pay-1',
            title: 'Uniform fee',
            moneyIn: true,
            category: LedgerCategory.dues,
          ).copyWith(
            source: LedgerSource.dues,
            dueId: 'd1',
            chargeId: 'd1_emma',
            paymentId: 'pay-1',
          ),
        );
      await pumpAs(tester, 'pat', ledger: ledger);
      await go(tester, '/g/a/ledger/due_d1_emma_pay-1');
      expect(
        find.text('From Dues. Its amount and date change there.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Ledger options'));
      await tester.pumpAndSettle();
      expect(find.text('Edit entry'), findsNothing);
      expect(find.text('Remove entry'), findsOneWidget);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      await go(tester, '/g/a/ledger/due_d1_emma_pay-1/edit');
      expect(find.text('Save'), findsNothing);
    });

    testWidgets('a line removed in Dues says why', (tester) async {
      final ledger = FakeLedgerRepository()
        ..entries.add(
          line('x', moneyIn: true).copyWith(
            source: LedgerSource.dues,
            removedReason: LedgerRemovedReason.paymentUndone,
          ),
        );
      await pumpAs(tester, 'pat', ledger: ledger);
      await go(tester, '/g/a/ledger/x');
      expect(find.text('Payment undone in Dues'), findsOneWidget);
    });

    testWidgets('a refused save says so and keeps the form', (tester) async {
      final ledger = FakeLedgerRepository()
        ..failWrites = const PermissionDenied('rules');
      await pumpAs(tester, 'pat', ledger: ledger);
      await go(tester, '/g/a/ledger/new');
      Finder field(String label) => find.descendant(
        of: _labeled(label),
        matching: find.byType(TextField),
      );
      await tester.enterText(field('Amount'), '12');
      await tester.enterText(field("What it's for"), 'Snacks');
      final add = find.widgetWithText(FilledButton, 'Add entry');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't save. Check your connection and try again."),
        findsOneWidget,
      );
      expect(path(tester), '/g/a/ledger/new');
    });

    testWidgets('a missing entry says so', (tester) async {
      await pumpAs(tester, 'pat');
      await go(tester, '/g/a/ledger/nope');
      expect(find.text("This entry isn't here."), findsOneWidget);
    });
  });

  group('treasurers (LEDGER-2)', () {
    testWidgets('the owner adds one at a level, changes it, and takes it '
        'away; nobody pending, the owner, or a treasurer already is offered', (
      tester,
    ) async {
      final ledger = await pumpAs(tester, 'pat');
      await go(tester, '/g/a/ledger');
      await tester.tap(find.byTooltip('Ledger options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Treasurers'));
      await tester.pumpAndSettle();
      expect(path(tester), '/g/a/ledger/treasurers');
      expect(find.text('No treasurers yet.'), findsOneWidget);

      await tester.tap(find.text('Add a treasurer'));
      await tester.pumpAndSettle();
      expect(find.text('Sam Rivera'), findsOneWidget);
      expect(find.text('Una Park'), findsOneWidget);
      expect(find.text('Nia Lee'), findsNothing);
      expect(find.text('Pat Owner'), findsNothing);
      await tester.tap(find.text('Sam Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Read and write'));
      await tester.pumpAndSettle();
      expect(ledger.calls, ['access sam readWrite']);
      expect(
        find.text('Sam Rivera is a treasurer: Read and write.'),
        findsOneWidget,
      );
      expect(find.text('No treasurers yet.'), findsNothing);

      // Change Sam to Read.
      await tester.tap(find.text('Sam Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Read').last);
      await tester.pumpAndSettle();
      expect(ledger.calls.last, 'access sam read');

      // Sam isn't offered again.
      await tester.tap(find.text('Add a treasurer'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Sam Rivera'),
        ),
        findsNothing,
      );
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sam Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove as treasurer'));
      await tester.pumpAndSettle();
      expect(ledger.calls.last, 'access sam null');
      expect(find.text('Sam Rivera no longer sees the ledger.'), findsOne);
      expect(find.text('No treasurers yet.'), findsOneWidget);
    });

    testWidgets('a treasurer never shows on the roster', (tester) async {
      final ledger = FakeLedgerRepository()
        ..treasurers[_g] = [
          (uid: const UserId('una'), level: LedgerLevel.readWrite),
        ];
      await pumpAs(tester, 'sam', ledger: ledger);
      await go(tester, '/g/a/team');
      expect(find.textContaining('reasurer'), findsNothing);
    });
  });

  group('dues (LEDGER-5)', () {
    DueCharge share({List<DuePayment> payments = const []}) => DueCharge(
      id: 'd0_emma',
      groupId: _g,
      dueId: 'd0',
      title: 'Uniform fee',
      amountCents: 4500,
      participantType: ParticipantType.player,
      participantId: 'emma',
      participantName: 'Emma #7',
      payments: payments,
      recordedCents: payments.fold<int>(0, (a, p) => a + p.amountCents),
    );
    const uniforms = Due(
      id: 'd0',
      groupId: _g,
      title: 'Uniform fee',
      amountCents: 4500,
    );

    testWidgets('Add to ledger is checked to start, and an uncheck is kept '
        'for the team', (tester) async {
      final dues = FakeDuesRepository()
        ..dues.add(uniforms)
        ..charges.add(share());
      final prefs = FakeLocalPrefs();
      await pumpAs(tester, 'pat', dues: dues, prefs: prefs);
      await go(tester, '/g/a/dues/manage/d0');
      await tester.tap(find.text('Emma #7'));
      await tester.pumpAndSettle();
      final box = find.widgetWithText(CheckboxListTile, 'Add to ledger');
      expect(tester.widget<CheckboxListTile>(box).value, isTrue);
      await tester.tap(box);
      await tester.pumpAndSettle();
      expect(prefs.duesLedgerOffTeams, {'a'});
      expect(tester.widget<CheckboxListTile>(box).value, isFalse);
      await tester.tap(find.text('Mark paid in full'));
      await tester.pumpAndSettle();
      expect(dues.calls.last, 'pay d0_emma rest');
    });

    testWidgets('an earlier payment not in the ledger has Add to ledger', (
      tester,
    ) async {
      final dues = FakeDuesRepository()
        ..dues.add(uniforms)
        ..charges.add(
          share(
            payments: const [
              DuePayment(
                id: 'pay-1',
                amountCents: 2000,
                paidOn: '2026-11-05',
                by: 'pat',
              ),
              DuePayment(
                id: 'pay-2',
                amountCents: 1000,
                paidOn: '2026-11-06',
                by: 'pat',
              ),
            ],
          ),
        );
      final ledger = FakeLedgerRepository()..duesLines['d0_emma'] = {'pay-2'};
      await pumpAs(tester, 'pat', dues: dues, ledger: ledger);
      await go(tester, '/g/a/dues/manage/d0');
      await tester.tap(find.text('Emma #7'));
      await tester.pumpAndSettle();
      expect(
        find.byTooltip(r'Add the $10 payment to the ledger'),
        findsNothing,
      );
      await tester.tap(find.byTooltip(r'Add the $20 payment to the ledger'));
      await tester.pumpAndSettle();
      expect(dues.calls.last, 'ledger d0_emma pay-1');
      expect(find.text('Added to the ledger.'), findsOneWidget);
    });

    testWidgets("an admin who doesn't write the ledger never learns of it", (
      tester,
    ) async {
      final dues = FakeDuesRepository()
        ..dues.add(uniforms)
        ..charges.add(
          share(
            payments: const [
              DuePayment(id: 'pay-1', amountCents: 2000, paidOn: '2026-11-05'),
            ],
          ),
        );
      final ledger = FakeLedgerRepository()..mine = {_g: LedgerLevel.read};
      await pumpAs(tester, 'sam', dues: dues, ledger: ledger);
      await go(tester, '/g/a/dues/manage/d0');
      await tester.tap(find.text('Emma #7'));
      await tester.pumpAndSettle();
      expect(find.text('Add to ledger'), findsNothing);
      expect(
        find.byTooltip(r'Add the $20 payment to the ledger'),
        findsNothing,
      );
      await tester.tap(find.text('Mark paid in full'));
      await tester.pumpAndSettle();
      expect(dues.calls.last, 'pay d0_emma rest');
    });
  });

  testWidgets('Export makes this month a CSV with the balance it had '
      '(LEDGER-6)', (tester) async {
    final sharer = FakeSharer();
    final ledger = FakeLedgerRepository()
      ..entries.addAll([
        line('old', day: '2026-11-01', cents: 10000, moneyIn: true),
        line('now', title: '=cmd', cents: 2550),
      ]);
    await pumpAs(tester, 'pat', ledger: ledger, sharer: sharer);
    await go(tester, '/g/a/ledger');
    await tester.tap(find.byTooltip('Ledger options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(find.text('This month'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Export'));
    await tester.pumpAndSettle();
    expect(sharer.shared, ['file thunder-ledger-2026-12.csv text/csv']);
    final rows = utf8.decode(sharer.files.single).split('\r\n');
    expect(rows.first, startsWith('Date,In or out,Category,'));
    expect(rows, hasLength(3));
    expect(
      rows[1],
      // ignore: missing_whitespace_between_adjacent_strings, a CSV row
      "2026-12-03,Out,Fields and facilities,'=cmd,,,-25.50,74.50,Entered,0,,"
      'Pat Owner,',
    );
  });

  group('a new season (LEDGER-6)', () {
    testWidgets('carries the balance over when asked, checked to start', (
      tester,
    ) async {
      final groupRepo = FakeGroupRepository({
        'a': testGroup('a', 'Thunder Fall').copyWith(ledgerEnabled: true),
      });
      final ledger = FakeLedgerRepository()
        ..summaries[_g] = const LedgerSummary(
          inCents: 50000,
          outCents: 12000,
          balanceCents: 38000,
          entryCount: 6,
        );
      await pumpAs(tester, 'pat', ledger: ledger, groupRepo: groupRepo);
      await go(tester, '/g/a/season');
      final box = find.widgetWithText(
        CheckboxListTile,
        'Carry over the ledger balance',
      );
      await tester.ensureVisible(box);
      expect(find.text(r"$380, as the new team's starting balance"), findsOne);
      expect(tester.widget<CheckboxListTile>(box).value, isTrue);
      await tester.enterText(find.byType(TextFormField), 'Thunder Spring');
      final start = find.widgetWithText(FilledButton, 'Start the new season');
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start season'));
      await tester.pumpAndSettle();
      expect(groupRepo.seasons.single.choices.ledgerBalance, isTrue);
    });

    testWidgets('with no balance, nothing to ask', (tester) async {
      final groupRepo = FakeGroupRepository({
        'a': testGroup('a', 'Thunder Fall').copyWith(ledgerEnabled: true),
      });
      await pumpAs(tester, 'pat', groupRepo: groupRepo);
      await go(tester, '/g/a/season');
      expect(find.text('Carry over the ledger balance'), findsNothing);
      expect(const SeasonChoices().ledgerBalance, isFalse);
    });
  });

  testWidgets('Media lists receipts for those who see the ledger, and counts '
      'the rest (LEDGER-4)', (tester) async {
    final media = FakeMediaRepository([
      const MediaItem(
        path: 'groups/a/ledger/l1/r.jpg',
        size: 2048,
        kind: MediaKind.receipt,
        entryId: 'l1',
        entryTitle: 'Field rental',
        current: true,
      ),
    ])..hiddenReceipts = (count: 3, bytes: 3 * 1024 * 1024);
    await pumpAs(tester, 'pat', media: media);
    await go(tester, '/g/a/media');
    expect(find.textContaining('Receipt · Field rental'), findsOneWidget);
    expect(find.text('3 ledger receipts · 3.0 MB'), findsOneWidget);
  });
}

/// A field by its label, which shows in capitals.
Finder _labeled(String label) =>
    find.byWidgetPredicate((w) => w is LabeledField && w.label == label);

/// A 1×1 PNG.
const _tinyPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
