// "Google Maps" beside the address it credits (#188; the owner,
// 2026-12-11, of the schedule's cards: "Remove the “Google maps” line from
// events cards on the events list. It takes up valuable space."). Google's
// terms keep the credit in the card, so CreditBeside puts it at the end of
// the address's last line, or under the address when it would take more
// than half the width. Fixed boxes stand in for the credit here, so the
// layout is checked apart from any font; the cards themselves are checked
// in schedule_test.dart and google_credit_real_fonts_test.dart.
import 'package:battleplan/features/schedule/presentation/google_address.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const address = Key('address');
  const credit = Key('credit');

  /// [CreditBeside] in a box [width] wide, its address the words of
  /// [words] at 10 (the test font draws each letter 10 wide), its credit
  /// a 60 × 12 box; sized by its intrinsic height, as the schedule's
  /// cards are.
  Future<void> pump(
    WidgetTester tester, {
    required double width,
    String words = 'Sullivan Rd',
    TextDirection direction = TextDirection.ltr,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: direction,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: IntrinsicHeight(
              child: CreditBeside(
                address: Text(
                  words,
                  key: address,
                  style: const TextStyle(fontSize: 10, height: 1),
                ),
                credit: const SizedBox(key: credit, width: 60, height: 12),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('beside the address, at its foot, at the end, when it takes '
      'half the width or less', (tester) async {
    await pump(tester, width: 200);
    final a = tester.getRect(find.byKey(address));
    final c = tester.getRect(find.byKey(credit));
    // The address has what the credit and the gap leave: 200 - 60 - 8.
    expect(a.width, 132);
    expect(c.right, 200);
    expect(c.left, a.right + CreditBeside.gap);
    // "Sullivan Rd" is 110 wide: one line, 10 high; the credit is taller,
    // and the two share a foot.
    expect(c.bottom, a.bottom);
    expect(tester.getSize(find.byType(CreditBeside)), const Size(200, 12));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long address wraps in what the credit leaves, and the '
      'credit sits at its last line', (tester) async {
    await pump(tester, width: 200, words: '12656 Sullivan Rd, Baton Rouge');
    final a = tester.getRect(find.byKey(address));
    final c = tester.getRect(find.byKey(credit));
    expect(a.height, 30, reason: 'three lines in 132');
    expect(c.bottom, a.bottom);
    expect(c.top, greaterThan(a.top));
    expect(tester.getSize(find.byType(CreditBeside)).height, 30);
  });

  testWidgets('under the address, at the end, when it would take more than '
      'half the width, so it never pushes past', (tester) async {
    // 60 + 8 is more than half of 120.
    await pump(tester, width: 120);
    final a = tester.getRect(find.byKey(address));
    final c = tester.getRect(find.byKey(credit));
    expect(a.width, 120);
    expect(c.top, a.bottom);
    expect(c.right, 120);
    expect(tester.getSize(find.byType(CreditBeside)), const Size(120, 22));
    expect(tester.takeException(), isNull);
  });

  testWidgets('right to left, the credit is at the left end', (tester) async {
    await pump(tester, width: 200, direction: TextDirection.rtl);
    final a = tester.getRect(find.byKey(address));
    final c = tester.getRect(find.byKey(credit));
    expect(c.left, 0);
    expect(a.right, 200);
    expect(a.left, c.right + CreditBeside.gap);
  });

  test('beside when the credit and the gap are half the width or less', () {
    expect(RenderCreditBeside.besideIn(136, 60), isTrue);
    expect(RenderCreditBeside.besideIn(135, 60), isFalse);
    expect(RenderCreditBeside.addressWidthIn(200, 60), 132);
    expect(RenderCreditBeside.addressWidthIn(120, 60), 120);
  });
}
