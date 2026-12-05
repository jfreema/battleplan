// Sheets never cover the header with the back on it (#154, owner: "fix
// that please so that the profile card/edit screen doesnt. block the top
// header that has the back button on it").

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_theme.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A screen with [appBar] (or none) whose Open button opens a sheet over
/// the whole app, taller than the window.
Future<void> _pump(WidgetTester tester, {PreferredSizeWidget? appBar}) async {
  tester.view.physicalSize = const Size(390, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(TeamScheme.dark),
      home: Scaffold(
        appBar: appBar,
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showCardSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              useRootNavigator: true,
              builder: (_) => ListView(
                shrinkWrap: true,
                children: [for (var i = 0; i < 40; i++) Text('Row $i')],
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a tall sheet stops below the header, which stays in view, '
      'and still closes with a tap there or a swipe down', (tester) async {
    await _pump(tester, appBar: AppBar(title: const Text('Header')));
    final header = tester.getRect(find.byType(AppBar));
    final sheet = tester.getRect(find.byType(BottomSheet));
    expect(sheet.top, header.bottom);
    expect(sheet.bottom, 700);
    // A tap on the header, under the sheet's shade, closes it.
    await tester.tapAt(header.center);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    // And a swipe down on its handle does too.
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.flingFrom(
      Offset(sheet.center.dx, sheet.top + 10),
      const Offset(0, 500),
      2000,
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('with no header, it reaches the top as before', (tester) async {
    await _pump(tester);
    expect(tester.getRect(find.byType(BottomSheet)).top, 0);
  });

  testWidgets('under a tall header, it keeps at least half the window', (
    tester,
  ) async {
    await _pump(
      tester,
      appBar: AppBar(toolbarHeight: 500, title: const Text('Header')),
    );
    expect(tester.getRect(find.byType(BottomSheet)).top, 350);
  });
}
