// The ledger's rules in Dart (LEDGER-1 to LEDGER-6): who sees it at what
// level, the totals and months, the filter, the CSV export and its cells,
// and the export's file name.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/dues/domain/due.dart' show parseDollars;
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:flutter_test/flutter_test.dart';

const _g = GroupId('g1');

LedgerEntry _line(
  String id, {
  bool moneyIn = false,
  int cents = 1000,
  String day = '2026-12-03',
  DateTime? at,
  String title = 'Line',
  LedgerCategory category = LedgerCategory.other,
  bool removed = false,
}) => LedgerEntry(
  id: id,
  groupId: _g,
  direction: moneyIn ? LedgerDirection.moneyIn : LedgerDirection.moneyOut,
  amountCents: cents,
  occurredOn: day,
  title: title,
  category: category,
  createdAt: at ?? DateTime.utc(2026, 12, 3, 9),
  createdBy: 'coach',
  updatedAt: at ?? DateTime.utc(2026, 12, 3, 9),
  updatedBy: 'coach',
  removedBy: removed ? 'coach' : null,
);

void main() {
  test('the owner writes, a treasurer as their record says, a super admin '
      'reads, and nobody else sees it (LEDGER-2)', () {
    expect(ledgerLevelOf(owner: true, record: null), LedgerLevel.readWrite);
    expect(
      ledgerLevelOf(owner: false, record: LedgerLevel.read),
      LedgerLevel.read,
    );
    expect(
      ledgerLevelOf(owner: false, record: LedgerLevel.readWrite),
      LedgerLevel.readWrite,
    );
    expect(
      ledgerLevelOf(owner: false, record: null, superAdmin: true),
      LedgerLevel.read,
    );
    // A super admin who is also a treasurer keeps the treasurer's level.
    expect(
      ledgerLevelOf(
        owner: false,
        record: LedgerLevel.readWrite,
        superAdmin: true,
      ),
      LedgerLevel.readWrite,
    );
    expect(ledgerLevelOf(owner: false, record: null), isNull);
  });

  test('a line counts unless removed; edited only after a minute', () {
    final out = _line('a');
    expect(out.signedCents, -1000);
    expect(_line('b', moneyIn: true).signedCents, 1000);
    expect(_line('c', removed: true).signedCents, 0);
    expect(_line('c', removed: true).removed, isTrue);
    expect(out.month, '2026-12');
    expect(out.edited, isFalse);
    expect(
      out.copyWith(updatedAt: DateTime.utc(2026, 12, 3, 9, 0, 30)).edited,
      isFalse,
    );
    expect(out.copyWith(updatedAt: DateTime.utc(2026, 12, 5)).edited, isTrue);
    // A removal isn't an edit.
    expect(
      out
          .copyWith(updatedAt: DateTime.utc(2026, 12, 5), removedBy: 'coach')
          .edited,
      isFalse,
    );
    expect(ledgerDuesLineId('d1_emma', 'pay-1'), 'due_d1_emma_pay-1');
  });

  test('totals leave out removed lines; months come newest first, a new '
      'line on top (LEDGER-1)', () {
    final lines = [
      _line('nov', day: '2026-11-20', cents: 500, moneyIn: true),
      _line('dec1', day: '2026-12-01', cents: 2000, moneyIn: true),
      _line('dec3', cents: 750),
      _line('gone', day: '2026-12-04', cents: 9999, removed: true),
      _line('early', at: DateTime.utc(2026, 12, 3, 8)),
    ];
    expect(ledgerTotals(lines), (inCents: 2500, outCents: 1750));
    final months = ledgerMonths([
      ...lines,
      // Just added: no server time yet.
      _line('new').copyWith(createdAt: null),
    ]);
    expect(months.map((m) => m.month), ['2026-12', '2026-11']);
    expect(months.first.entries.map((e) => e.id), [
      'gone',
      'new',
      'dec3',
      'early',
      'dec1',
    ]);
    expect(months.last.entries.single.id, 'nov');
  });

  test('the filter shows a direction or a category, and removed lines only '
      'when asked', () {
    final fee = _line('fee', category: LedgerCategory.fees);
    final dues = _line('dues', moneyIn: true, category: LedgerCategory.dues);
    final gone = _line('gone', removed: true);
    const all = LedgerFilter();
    expect([fee, dues, gone].where(all.shows), [fee, dues]);
    expect([fee, dues, gone].where(all.copyWith(showRemoved: true).shows), [
      fee,
      dues,
      gone,
    ]);
    expect(
      [
        fee,
        dues,
      ].where(const LedgerFilter(direction: LedgerDirection.moneyIn).shows),
      [dues],
    );
    expect(
      [
        fee,
        dues,
      ].where(const LedgerFilter(category: LedgerCategory.fees).shows),
      [fee],
    );
  });

  group('CSV export (LEDGER-6)', () {
    final words = (
      headers: const ['Date', 'In or out', 'Amount', 'Balance after'],
      direction: (LedgerEntry e) => e.isIn ? 'In' : 'Out',
      category: (LedgerCategory c) => c.value,
      method: (LedgerMethod m) => m.value,
      source: (LedgerSource s) => s.value,
      name: (String uid) => uid == 'coach' ? 'Coach Lee' : 'a former member',
      amount: (int cents) =>
          '${cents < 0 ? '-' : ''}${(cents.abs() / 100).toStringAsFixed(2)}',
    );

    test('oldest first, with the balance over every line, removed lines left '
        'out, and a range that keeps the balance it had', () {
      final lines = [
        _line('a', day: '2026-11-01', cents: 10000, moneyIn: true),
        _line('b', day: '2026-11-15', cents: 2550).copyWith(
          title: 'Ref, fees',
          method: LedgerMethod.cash,
          note: 'Paid "cash"',
          receipts: const [
            LedgerReceipt(
              path: 'p',
              name: 'r.jpg',
              contentType: 'image/jpeg',
              sizeBytes: 1,
            ),
          ],
        ),
        _line('gone', day: '2026-11-20', cents: 999, removed: true),
        _line(
          'c',
          day: '2026-12-02',
          cents: 1250,
        ).copyWith(updatedAt: DateTime.utc(2026, 12, 9), updatedBy: 'sam'),
      ];
      final csv = ledgerCsv(lines, words);
      final rows = csv.split('\r\n');
      expect(rows.last, '');
      expect(rows.first, 'Date,In or out,Amount,Balance after');
      expect(rows[1], startsWith('2026-11-01,In,other,Line,,,100.00,100.00,'));
      expect(rows[1], endsWith(',manual,0,,Coach Lee,'));
      expect(
        rows[2],
        // ignore: missing_whitespace_between_adjacent_strings, a CSV row
        '2026-11-15,Out,other,"Ref, fees",,cash,-25.50,74.50,manual,1,'
        '"Paid ""cash""",Coach Lee,',
      );
      expect(
        rows[3],
        endsWith(',-12.50,62.00,manual,0,,Coach Lee,a former member'),
      );
      expect(rows, hasLength(5));

      // December alone still starts from November's balance.
      final dec = ledgerCsv(
        lines,
        words,
        from: '2026-12-01',
        to: '2026-12-31',
      ).split('\r\n');
      expect(dec, hasLength(3));
      expect(dec[1], contains(',-12.50,62.00,'));
    });

    test('a cell that starts like a formula is led by an apostrophe; a '
        'number is left alone', () {
      expect(csvCell('=HYPERLINK("x")'), '"\'=HYPERLINK(""x"")"');
      expect(csvCell('+1 555'), "'+1 555");
      expect(csvCell('-cmd'), "'-cmd");
      expect(csvCell('@SUM(A1)'), "'@SUM(A1)");
      expect(csvCell('\tx'), "'\tx");
      expect(csvCell('-12.50'), '-12.50');
      expect(csvCell(r'-$1,250.00'), r'"-$1,250.00"');
      expect(csvCell('Snacks'), 'Snacks');
      expect(csvCell(''), '');
      expect(csvCell('two\nlines'), '"two\nlines"');
    });

    test("an export's file name says what it covers", () {
      expect(
        const LedgerExportRange().fileName('Tigers 12U!'),
        'tigers-12u-ledger.csv',
      );
      expect(const LedgerExportRange().fileName('???'), 'ledger.csv');
      expect(
        ledgerThisMonth(DateTime(2026, 2, 14)).fileName('Tigers'),
        'tigers-ledger-2026-02.csv',
      );
      expect(ledgerThisMonth(DateTime(2028, 2, 3)).to, '2028-02-29');
      expect(
        const LedgerExportRange(
          from: '2026-11-03',
          to: '2026-11-30',
        ).fileName('Tigers'),
        'tigers-ledger-2026-11-03-to-2026-11-30.csv',
      );
      expect(
        const LedgerExportRange(from: '2026-11-01').fileName('Tigers'),
        'tigers-ledger-2026-11-01-to-now.csv',
      );
      expect(
        const LedgerExportRange(to: '2026-11-30').fileName('Tigers'),
        'tigers-ledger-start-to-2026-11-30.csv',
      );
      // The last day of October is a clock change in Europe in 2027.
      expect(
        const LedgerExportRange(
          from: '2027-10-01',
          to: '2027-10-31',
        ).fileName('Tigers'),
        'tigers-ledger-2027-10.csv',
      );
    });
  });

  test(r'an amount is 1 cent to $100,000 (LEDGER-3)', () {
    const max = Limits.ledgerAmountMaxCents;
    expect(max, 10000000);
    expect(parseDollars('100000', max: max), max);
    expect(parseDollars('100000.01', max: max), isNull);
    expect(parseDollars('0.01', max: max), 1);
    expect(parseDollars('0', max: max), isNull);
    expect(parseDollars(r'$1,250.50', max: max), 125050);
  });
}
