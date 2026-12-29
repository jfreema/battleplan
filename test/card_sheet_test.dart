// Sheets never cover the header with the back on it (#154, owner: "fix
// that please so that the profile card/edit screen doesnt. block the top
// header that has the back button on it"), and neither a sheet nor a page
// ends under the phone's own bar (#239).

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_theme.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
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

  group("the phone's own bar at the bottom (#239)", () {
    /// Opens a short sheet of [content] on a phone whose own bar takes the
    /// bottom [bar].
    Future<void> open(
      WidgetTester tester, {
      required double bar,
      required Widget content,
    }) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = FakeViewPadding(bottom: bar);
      tester.view.viewPadding = FakeViewPadding(bottom: bar);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(TeamScheme.light),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showCardSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => content,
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

    const last = SizedBox(height: 40, child: Text('Last'));
    const plain = SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: [last]),
    );
    // Android's three buttons, its gesture bar, and the iPhone's home bar.
    for (final (name, bar) in [
      ("Android's three buttons", 48.0),
      ("Android's gesture bar", 24.0),
      ("the iPhone's home bar", 34.0),
    ]) {
      testWidgets("a sheet that doesn't make room itself stays above $name", (
        tester,
      ) async {
        await open(tester, bar: bar, content: plain);
        expect(tester.getRect(find.byWidget(last)).bottom, 700 - bar);
        // The sheet's own color still goes down behind it.
        expect(tester.getRect(find.byType(BottomSheet)).bottom, 700);
      });
    }

    testWidgets('a sheet that makes room itself gets it once', (tester) async {
      await open(tester, bar: 48, content: const SafeArea(child: plain));
      expect(tester.getRect(find.byWidget(last)).bottom, 700 - 48);
      Navigator.of(tester.element(find.byWidget(last))).pop();
      await tester.pumpAndSettle();
      // A list with no padding of its own makes room too.
      await open(
        tester,
        bar: 48,
        content: ListView(shrinkWrap: true, children: const [last]),
      );
      expect(tester.getRect(find.byWidget(last)).bottom, 700 - 48);
    });

    testWidgets('with no bar, as on the web, there is no gap', (tester) async {
      await open(tester, bar: 0, content: plain);
      expect(tester.getRect(find.byWidget(last)).bottom, 700);
    });

    testWidgets("a page's list goes on behind it, and ends above it", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(bottom: 48);
      addTearDown(tester.view.reset);
      Future<double> endOf(Widget? bar) async {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.of(TeamScheme.light),
            home: Scaffold(
              bottomNavigationBar: bar,
              body: const PageList(children: [SizedBox(height: 2000), last]),
            ),
          ),
        );
        expect(
          tester.getRect(find.byType(ListView)).bottom,
          bar == null ? 700 : 600,
        );
        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await tester.pumpAndSettle();
        return tester.getRect(find.byWidget(last)).bottom;
      }

      expect(await endOf(null), 700 - 48 - 24);
      // Over a tab bar, which makes its own room, it's as it was.
      expect(await endOf(const SizedBox(height: 100)), 600 - 24);
    });
  });
}
