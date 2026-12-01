// The event form's Place box (SPEC SCHED-3): the team's past places come
// up at once (#139), and places the search service finds come up under
// them a moment after the typing stops (#140, owner's request 2026-12-01:
// "i would like typing into the Location box to start a google search for
// nearby locations that can be selected so that the address can be
// autofilled in."). Picking either fills in the place and its address.
import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/presentation/place_field.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const park = EventLocation(name: 'Riverside Park', address: '100 River Rd');
  const gym = EventLocation(name: 'Central Gym', address: '5 Main St');
  const FoundPlace found = (
    name: 'Riverbend Fields',
    address: '42 Levee Rd, Baton Rouge, LA 70802',
    lat: 30.4,
    lng: -91.2,
  );

  /// The box and the Address box under it, with [search] behind it. The
  /// returned lists fill as things happen.
  Future<
    ({
      TextEditingController place,
      TextEditingController address,
      List<String> asked,
      List<FoundPlace> picked,
    })
  >
  pump(
    WidgetTester tester, {
    List<EventLocation> places = const [park, gym],
    Future<List<FoundPlace>> Function(String typed)? search,
    bool noSearch = false,
  }) async {
    final place = TextEditingController();
    final address = TextEditingController();
    final focus = FocusNode();
    addTearDown(place.dispose);
    addTearDown(address.dispose);
    addTearDown(focus.dispose);
    final asked = <String>[];
    final picked = <FoundPlace>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                PlaceField(
                  controller: place,
                  address: address,
                  focusNode: focus,
                  places: places,
                  onChanged: () {},
                  search: noSearch
                      ? null
                      : (typed) {
                          asked.add(typed);
                          return search?.call(typed) ?? Future.value([found]);
                        },
                  onFound: picked.add,
                  credit: '© OpenStreetMap',
                  onCredit: () => asked.add('credit'),
                ),
                TextField(
                  controller: address,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return (place: place, address: address, asked: asked, picked: picked);
  }

  final box = find.widgetWithText(TextField, 'Place');

  /// The rows' names, top to bottom, with each one's icon.
  List<(String, IconData)> rows(WidgetTester tester) => [
    for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
      ((tile.title! as Text).data!, (tile.leading! as Icon).icon!),
  ];

  /// Lets the typing pause run out, and the search answer.
  Future<void> pause(WidgetTester tester) async {
    await tester.pump(PlaceField.pause);
    await tester.pump();
  }

  testWidgets("the team's places come up at once, and found ones under them "
      'after a pause', (tester) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.pump();
    // Empty: the team's places, and nothing is searched for.
    expect(rows(tester), [
      ('Riverside Park', AppIcons.history),
      ('Central Gym', AppIcons.history),
    ]);
    await tester.enterText(box, 'riv');
    await tester.pump();
    // At once: the team's own match. No search yet.
    expect(rows(tester), [('Riverside Park', AppIcons.history)]);
    expect(f.asked, isEmpty);
    expect(find.text('© OpenStreetMap'), findsNothing);
    await pause(tester);
    // The search went out, and its answer is in.
    expect(f.asked, ['riv']);
    expect(find.text('Looking for places…'), findsNothing);
    expect(rows(tester), [
      ('Riverside Park', AppIcons.history),
      ('Riverbend Fields', AppIcons.location),
    ]);
    expect(find.text('42 Levee Rd, Baton Rouge, LA 70802'), findsOneWidget);
    // Whose places the found ones are; a tap says more, and leaves the
    // list open.
    await tester.tap(find.text('© OpenStreetMap'));
    await tester.pump();
    expect(f.asked, ['riv', 'credit']);
    expect(rows(tester), hasLength(2));
    // And it's tall enough to tap.
    expect(
      tester
          .getSize(
            find.ancestor(
              of: find.text('© OpenStreetMap'),
              matching: find.byType(InkWell),
            ),
          )
          .height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('picking a found place fills in the place and its address', (
    tester,
  ) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.enterText(box, 'riverb');
    await pause(tester);
    await tester.tap(find.text('Riverbend Fields'));
    await tester.pump();
    expect(f.place.text, 'Riverbend Fields');
    expect(f.address.text, '42 Levee Rd, Baton Rouge, LA 70802');
    expect(f.picked, [found]);
    // The list is gone, and the name it put there isn't searched for.
    expect(find.byType(ListTile), findsNothing);
    await tester.pump(PlaceField.pause * 2);
    expect(f.asked, ['riverb']);
  });

  testWidgets('a search waits for the typing to stop, and for three letters', (
    tester,
  ) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.enterText(box, 'ri');
    await pause(tester);
    expect(f.asked, isEmpty);
    // A letter at a time, each before the pause is up: one search, for the
    // last of them.
    for (final typed in ['riv', 'rive', 'river', 'riverb']) {
      await tester.enterText(box, typed);
      await tester.pump(PlaceField.pause ~/ 2);
    }
    expect(f.asked, isEmpty);
    await pause(tester);
    expect(f.asked, ['riverb']);
    // Spaces around it don't count as letters, and aren't sent.
    await tester.enterText(box, ' ab ');
    await pause(tester);
    await tester.enterText(box, ' abc ');
    await pause(tester);
    expect(f.asked, ['riverb', 'abc']);
  });

  testWidgets("an answer that comes after more typing isn't shown", (
    tester,
  ) async {
    final answers = <String, Completer<List<FoundPlace>>>{};
    final f = await pump(
      tester,
      places: const [],
      search: (typed) => (answers[typed] = Completer()).future,
    );
    await tester.tap(box);
    await tester.enterText(box, 'lev');
    await tester.pump(PlaceField.pause);
    await tester.enterText(box, 'levee');
    await tester.pump(PlaceField.pause);
    expect(f.asked, ['lev', 'levee']);
    // The first answer arrives late: dropped.
    answers['lev']!.complete([
      (name: 'Levittown Hall', address: '', lat: null, lng: null),
    ]);
    await tester.pump();
    expect(find.text('Levittown Hall'), findsNothing);
    expect(find.text('Looking for places…'), findsOneWidget);
    answers['levee']!.complete([found]);
    await tester.pump();
    expect(rows(tester), [('Riverbend Fields', AppIcons.location)]);
  });

  testWidgets("a found place the team already has isn't listed twice, and "
      'found ones that no longer fit go as the typing goes on', (tester) async {
    await pump(
      tester,
      search: (_) async => [
        (name: 'riverside park', address: '100 RIVER RD', lat: 1, lng: 2),
        found,
      ],
    );
    await tester.tap(box);
    await tester.enterText(box, 'river');
    await pause(tester);
    expect(rows(tester), [
      ('Riverside Park', AppIcons.history),
      ('Riverbend Fields', AppIcons.location),
    ]);
    // "rivers" is no longer Riverbend: it goes at once, before any search.
    await tester.enterText(box, 'rivers');
    await tester.pump();
    expect(rows(tester), [('Riverside Park', AppIcons.history)]);
  });

  testWidgets('a search that fails shows nothing, and the box still works', (
    tester,
  ) async {
    final f = await pump(
      tester,
      places: const [],
      search: (_) async => throw StateError('offline'),
    );
    await tester.tap(box);
    await tester.enterText(box, 'riverbend');
    await pause(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(ListTile), findsNothing);
    expect(find.text('Looking for places…'), findsNothing);
    expect(f.place.text, 'riverbend');
  });

  testWidgets("with no search service, only the team's places come up", (
    tester,
  ) async {
    final f = await pump(tester, noSearch: true);
    await tester.tap(box);
    await tester.enterText(box, 'central');
    await pause(tester);
    expect(f.asked, isEmpty);
    expect(rows(tester), [('Central Gym', AppIcons.history)]);
    await tester.tap(find.text('Central Gym'));
    await tester.pump();
    expect(f.place.text, 'Central Gym');
    expect(f.address.text, '5 Main St');
    expect(f.picked, isEmpty);
  });

  testWidgets('the arrow keys walk the list, Enter takes a row, and Escape '
      'closes it', (tester) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.enterText(box, 'ri');
    await tester.pump();
    await tester.enterText(box, 'riv');
    await pause(tester);
    expect(rows(tester), hasLength(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(ListTile), findsNothing);
    // Typing opens it again.
    await tester.enterText(box, 'rive');
    await pause(tester);
    expect(rows(tester), hasLength(2));
    // Down, down: the found place; up and down again stay in the list.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(f.place.text, 'Riverbend Fields');
    expect(f.picked, [found]);
  });
}
