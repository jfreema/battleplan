// The event time picker's dial in quarter hours (#137, owner's request
// 2026-12-01: "When selecting a minute hand, it should only be increments
// of 15 minutes. no numbers in between. it shoudl snap to the nearest 15
// mins."): the minute dial shows 00, 15, 30 and 45 only, a tap or drag
// snaps to the nearest of them, and typing still takes any minute.
import 'dart:math' as math;

import 'package:battleplan/core/widgets/quarter_hour_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// Opens the picker on [initial]; the returned list gets what it closes
  /// with (null for Cancel).
  Future<List<TimeOfDay?>> open(
    WidgetTester tester,
    TimeOfDay initial, {
    bool use24 = false,
  }) async {
    final closed = <TimeOfDay?>[];
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: use24),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => closed.add(
                  await showQuarterHourPicker(
                    context: context,
                    initialTime: initial,
                  ),
                ),
                child: const Text('Pick'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();
    return closed;
  }

  final face = find.byWidgetPredicate(
    (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_FacePainter',
  );

  /// A spot on the dial, [turn] of the way round clockwise from the top,
  /// on the outer ring of marks or a 24-hour clock's inner one.
  Offset spot(WidgetTester tester, double turn, {bool inner = false}) {
    final rect = tester.getRect(face);
    final r = rect.width / 2 - 28 - (inner ? 28 : 0);
    final a = turn * 2 * math.pi;
    return rect.center + Offset(r * math.sin(a), -r * math.cos(a));
  }

  Future<void> minutes(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel(RegExp('^Select minutes')));
    await tester.pumpAndSettle();
  }

  Future<void> ok(WidgetTester tester) async {
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
  }

  test('minutes snap to the nearest quarter hour', () {
    expect(
      [
        for (final m in [0, 7, 8, 22, 23, 37, 38, 52, 53, 59])
          nearestQuarter(m),
      ],
      [0, 0, 15, 15, 30, 30, 45, 45, 0, 0],
    );
  });

  testWidgets('the minute dial shows only 00, 15, 30 and 45', (tester) async {
    await open(tester, const TimeOfDay(hour: 18, minute: 30));
    await minutes(tester);
    final marks = [
      for (final t in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(QuarterHourPicker),
          matching: find.byType(Text),
        ),
      ))
        t.data,
    ];
    for (final m in ['00', '15', '45']) {
      expect(marks, contains(m));
    }
    for (final m in ['05', '10', '20', '25', '35', '40', '50', '55']) {
      expect(marks, isNot(contains(m)), reason: '$m is between quarters');
    }
  });

  testWidgets('a tap or a drag between marks snaps to the nearest quarter', (
    tester,
  ) async {
    final closed = await open(tester, const TimeOfDay(hour: 18, minute: 30));
    await minutes(tester);
    // 20 past is nearer 15 than 30.
    await tester.tapAt(spot(tester, 20 / 60));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Select minutes 15'), findsOneWidget);
    // A drag from 23 past round to 40 past lands on 45, passing only
    // quarters on the way.
    final drag = await tester.startGesture(spot(tester, 23 / 60));
    await tester.pump();
    for (final m in [26, 30, 34, 37, 40]) {
      await drag.moveTo(spot(tester, m / 60));
      await tester.pump();
      final shown = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .map((s) => s.properties.label)
          .whereType<String>()
          .where((l) => l.startsWith('Select minutes '))
          .single;
      expect([
        for (final q in quarterHours) 'Select minutes ${'$q'.padLeft(2, '0')}',
      ], contains(shown));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Select minutes 45'), findsOneWidget);
    await ok(tester);
    expect(closed, [const TimeOfDay(hour: 18, minute: 45)]);
  });

  testWidgets('the hour comes first, then the minutes, and AM or PM', (
    tester,
  ) async {
    final closed = await open(tester, const TimeOfDay(hour: 18, minute: 30));
    expect(find.bySemanticsLabel('Select hours 6'), findsOneWidget);
    // 9 o'clock: the dial moves on to the minutes.
    await tester.tapAt(spot(tester, 9 / 12));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Select hours 9'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    await tester.tap(find.text('AM'));
    await tester.pumpAndSettle();
    await ok(tester);
    expect(closed, [const TimeOfDay(hour: 9, minute: 30)]);
  });

  testWidgets('a time off the quarter hour shows as it is, and Cancel '
      'changes nothing', (tester) async {
    final closed = await open(tester, const TimeOfDay(hour: 18, minute: 10));
    await minutes(tester);
    expect(find.bySemanticsLabel('Select minutes 10'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(closed, [null]);
  });

  testWidgets('the keyboard takes any minute, in place of the dial', (
    tester,
  ) async {
    final closed = await open(tester, const TimeOfDay(hour: 18, minute: 30));
    await minutes(tester);
    await tester.tapAt(spot(tester, 45 / 60));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Switch to text input mode'));
    await tester.pumpAndSettle();
    // Material's typed entry, with the dial's time, and the dial gone.
    expect(find.byType(QuarterHourPicker), findsNothing);
    final fields = find.byType(TextField);
    expect(tester.widget<TextField>(fields.at(1)).controller?.text, '45');
    // Cancel there comes back to the dial, as it was left.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(closed, isEmpty);
    expect(find.byType(QuarterHourPicker), findsOneWidget);
    expect(find.bySemanticsLabel('Select hours 6'), findsOneWidget);
    await tester.tap(find.byTooltip('Switch to text input mode'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '6');
    await tester.enterText(find.byType(TextField).at(1), '10');
    await ok(tester);
    expect(closed, [const TimeOfDay(hour: 18, minute: 10)]);
    expect(find.byType(QuarterHourPicker), findsNothing);
  });

  testWidgets('a 24-hour clock has its afternoon inside, and no AM or PM', (
    tester,
  ) async {
    final closed = await open(
      tester,
      const TimeOfDay(hour: 9, minute: 0),
      use24: true,
    );
    expect(find.text('AM'), findsNothing);
    await tester.tapAt(spot(tester, 6 / 12, inner: true));
    await tester.pumpAndSettle();
    await tester.tapAt(spot(tester, 15 / 60));
    await tester.pumpAndSettle();
    await ok(tester);
    expect(closed, [const TimeOfDay(hour: 18, minute: 15)]);
  });
}
