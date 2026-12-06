// The team color picker (#51): every row full, five across for the fifteen
// colors and four for sixteen with No color first, each swatch at least
// 48 × 48 to tap whatever the width, and pressable with a screen reader on
// Create a Team and in Admin settings' Look.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_theme.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart' show coach;

GoRouter router(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Scaffold).first));

/// The swatches' semantics nodes.
Iterable<SemanticsNode> _swatches(WidgetTester tester) => find.semantics
    .byPredicate((n) => n.flagsCollection.isInMutuallyExclusiveGroup)
    .evaluate();

void main() {
  test('every row full: five across for 15, four for 16', () {
    expect(teamColorValues, hasLength(15));
    expect(teamColorColumns(15), 5);
    expect(teamColorColumns(16), 4);
  });

  for (final width in [320.0, 390.0, 768.0]) {
    for (final allowNone in [false, true]) {
      testWidgets(
        '$width wide${allowNone ? ', with No color' : ''}: full rows, each swatch 48 × 48',
        (tester) async {
          final handle = tester.ensureSemantics();
          tester.view
            ..physicalSize = Size(width, 700)
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          int? picked;
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.of(TeamScheme.army),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Padding(
                  // A phone page's gutters.
                  padding: const EdgeInsets.all(16),
                  child: StatefulBuilder(
                    builder: (context, setState) => TeamColorGrid(
                      selected: picked,
                      allowNone: allowNone,
                      onPick: (argb) => setState(() => picked = argb),
                    ),
                  ),
                ),
              ),
            ),
          );
          final across = allowNone ? 4 : 5;
          final count = teamColorValues.length + (allowNone ? 1 : 0);
          final rows = <double, int>{};
          for (final node in _swatches(tester)) {
            final box = node.transform == null
                ? node.rect
                : MatrixUtils.transformRect(node.transform!, node.rect);
            rows.update(
              box.center.dy.roundToDouble(),
              (n) => n + 1,
              ifAbsent: () => 1,
            );
          }
          expect(rows.values.toList(), List.filled(count ~/ across, across));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          handle.dispose();
        },
      );
    }
  }

  testWidgets('a screen reader picks a color on Create a Team', (tester) async {
    final handle = tester.ensureSemantics();
    final groupRepo = FakeGroupRepository({});
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groupRepo: groupRepo,
    );
    await tester.tap(find.text('Create a Team'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Hawks');
    await pickSport(tester, 'Soccer');
    tester.semantics.tap(find.semantics.byLabel('No color'));
    await tester.pump();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('No color'))
          .flagsCollection
          .isSelected
          .toBoolOrNull(),
      isTrue,
    );
    final create = find.widgetWithText(FilledButton, 'Create a Team');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(groupRepo.createdColors, [null]);
    handle.dispose();
  });

  testWidgets("a screen reader picks a color in Admin settings' Look", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groupRepo: groups,
      memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
      size: const Size(400, 5000),
    );
    router(tester).go('/g/a/info');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Admin settings'));
    await tester.pumpAndSettle();
    expect(teamColorValues, contains(0xFF2F5BEA));
    tester.semantics.tap(find.semantics.byLabel('Blue'));
    await tester.pumpAndSettle();
    expect(groups.updates, contains('color #2F5BEA'));
    handle.dispose();
  });
}
