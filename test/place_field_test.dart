// The event form's Place box (SPEC SCHED-3): the team's past places come
// up at once (#139), and places Google finds come up under them a moment
// after the typing stops (#145, the owner's report 2026-12-01 of the
// OpenStreetMap search before it: "It spins for a while and doesn't find
// Central Middle School at all"). Picking one of the team's places fills
// in its name and address and its pin; picking one of Google's pins the
// event to it and leaves the boxes as typed, as Google's terms ask.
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
  const park = EventLocation(
    name: 'Riverside Park',
    address: '100 River Rd',
    placeId: 'ChIJriverside',
  );
  const gym = EventLocation(name: 'Central Gym', address: '5 Main St');
  const school = FoundPlace(
    placeId: 'ChIJcentralms',
    name: 'Central Middle School',
    detail: 'Sullivan Road, Baton Rouge, LA, USA',
  );

  /// The box and the Address box under it, with [search] behind it. The
  /// returned lists fill as things happen.
  Future<
    ({
      TextEditingController place,
      TextEditingController address,
      List<String> asked,
      List<(String?, FoundPlace?)> pinned,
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
    final pinned = <(String?, FoundPlace?)>[];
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
                  label: 'Place',
                  maxLength: 100,
                  places: places,
                  onChanged: () {},
                  search: noSearch
                      ? null
                      : (typed) {
                          asked.add(typed);
                          return search?.call(typed) ?? Future.value([school]);
                        },
                  onPinned: (id, found) => pinned.add((id, found)),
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
    return (place: place, address: address, asked: asked, pinned: pinned);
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

  testWidgets("the team's places come up at once, and Google's under them "
      'after a pause, with its name', (tester) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.pump();
    // Empty: the team's places, and nothing is searched for.
    expect(rows(tester), [
      ('Riverside Park', AppIcons.history),
      ('Central Gym', AppIcons.history),
    ]);
    await tester.enterText(box, 'cen');
    await tester.pump();
    // At once: the team's own match. No search yet.
    expect(rows(tester), [('Central Gym', AppIcons.history)]);
    expect(f.asked, isEmpty);
    expect(find.text('Google Maps'), findsNothing);
    await pause(tester);
    expect(f.asked, ['cen']);
    expect(find.text('Looking for places…'), findsNothing);
    expect(rows(tester), [
      ('Central Gym', AppIcons.history),
      ('Central Middle School', AppIcons.location),
    ]);
    expect(find.text('Sullivan Road, Baton Rouge, LA, USA'), findsOneWidget);
    // Whose they are, as Google's terms ask: its name, on one line.
    final credit = tester.widget<Text>(find.text('Google Maps'));
    expect(credit.maxLines, 1);
    expect(credit.softWrap, isFalse);
    expect(credit.style?.fontWeight, FontWeight.w400);
    expect(credit.style?.fontSize, inInclusiveRange(12, 16));
  });

  testWidgets("picking Google's place pins the event and leaves the boxes "
      'as typed', (tester) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.enterText(box, 'central midd');
    await pause(tester);
    await tester.tap(find.text('Central Middle School'));
    await tester.pump();
    expect(f.pinned, [('ChIJcentralms', school)]);
    // Google's name and address aren't copied (its terms).
    expect(f.place.text, 'central midd');
    expect(f.address.text, isEmpty);
    // The list is gone, and the words left aren't searched for again.
    expect(find.byType(ListTile), findsNothing);
    await tester.pump(PlaceField.pause * 2);
    expect(f.asked, ['central midd']);
  });

  testWidgets("picking one of the team's places fills in its name and "
      'address, and its pin, or none', (tester) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.pump();
    await tester.tap(find.text('Riverside Park'));
    await tester.pump();
    expect(f.place.text, 'Riverside Park');
    expect(f.address.text, '100 River Rd');
    expect(f.pinned, [('ChIJriverside', null)]);
    await tester.enterText(box, 'centr');
    await tester.pump();
    await tester.tap(find.text('Central Gym'));
    await tester.pump();
    expect(f.address.text, '5 Main St');
    // No pin: the pin comes off.
    expect(f.pinned.last, (null, null));
  });

  testWidgets('a search waits for the typing to stop, and for three letters', (
    tester,
  ) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.enterText(box, 'ce');
    await pause(tester);
    expect(f.asked, isEmpty);
    // A letter at a time, each before the pause is up: one search, for the
    // last of them.
    for (final typed in ['cen', 'cent', 'centr', 'central']) {
      await tester.enterText(box, typed);
      await tester.pump(PlaceField.pause ~/ 2);
    }
    expect(f.asked, isEmpty);
    await pause(tester);
    expect(f.asked, ['central']);
    // Spaces around it don't count as letters, and aren't sent.
    await tester.enterText(box, ' ab ');
    await pause(tester);
    await tester.enterText(box, ' abc ');
    await pause(tester);
    expect(f.asked, ['central', 'abc']);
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
    await tester.enterText(box, 'cen');
    await tester.pump(PlaceField.pause);
    await tester.enterText(box, 'central');
    await tester.pump(PlaceField.pause);
    expect(f.asked, ['cen', 'central']);
    // The first answer arrives late: dropped.
    answers['cen']!.complete([
      const FoundPlace(placeId: 'ChIJcenter', name: 'Centerville Hall'),
    ]);
    await tester.pump();
    expect(find.text('Centerville Hall'), findsNothing);
    expect(find.text('Looking for places…'), findsOneWidget);
    answers['central']!.complete([school]);
    await tester.pump();
    expect(rows(tester), [('Central Middle School', AppIcons.location)]);
  });

  testWidgets("a place the team has pinned before isn't listed twice, and "
      'found ones that no longer fit go as the typing goes on', (tester) async {
    await pump(
      tester,
      search: (_) async => [
        const FoundPlace(
          placeId: 'ChIJriverside',
          name: 'Riverside Park',
          detail: 'x',
        ),
        const FoundPlace(
          placeId: 'ChIJriverbend',
          name: 'Riverbend Fields',
          detail: 'y',
        ),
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
    await tester.enterText(box, 'central');
    await pause(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(ListTile), findsNothing);
    expect(find.text('Looking for places…'), findsNothing);
    expect(f.place.text, 'central');
  });

  testWidgets("with no search, only the team's places come up", (tester) async {
    final f = await pump(tester, noSearch: true);
    await tester.tap(box);
    await tester.enterText(box, 'central');
    await pause(tester);
    expect(f.asked, isEmpty);
    expect(rows(tester), [('Central Gym', AppIcons.history)]);
  });

  testWidgets('the arrow keys walk the list, Enter takes a row, and Escape '
      'closes it', (tester) async {
    final f = await pump(tester);
    await tester.tap(box);
    await tester.enterText(box, 'cent');
    await pause(tester);
    expect(rows(tester), hasLength(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(ListTile), findsNothing);
    // Typing opens it again.
    await tester.enterText(box, 'centr');
    await pause(tester);
    expect(rows(tester), hasLength(2));
    // Down, down: Google's place; down again stays on it.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(f.pinned, [('ChIJcentralms', school)]);
  });

  group('as the Address box (#164)', () {
    const home = FoundPlace(
      placeId: 'ChIJ11526',
      name: '11526 Sullivan Road',
      detail: 'Central, LA, USA',
      meters: 1616,
      isAddress: true,
    );

    Future<({TextEditingController address, List<String> asked})> pumpAddress(
      WidgetTester tester,
    ) async {
      final address = TextEditingController();
      final focus = FocusNode();
      addTearDown(address.dispose);
      addTearDown(focus.dispose);
      final asked = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: PlaceField(
                controller: address,
                focusNode: focus,
                label: 'Address',
                maxLength: 200,
                onChanged: () {},
                searches: startsAnAddress,
                fill: (place) => place.line,
                search: (typed) async {
                  asked.add(typed);
                  return [home];
                },
              ),
            ),
          ),
        ),
      );
      return (address: address, asked: asked);
    }

    final address = find.widgetWithText(TextField, 'Address');

    testWidgets('a number and the start of a street are searched for, and '
        'the address picked goes in the box, with how far it is beside it', (
      tester,
    ) async {
      final f = await pumpAddress(tester);
      await tester.tap(address);
      await tester.enterText(address, '11526 Su');
      await pause(tester);
      expect(f.asked, ['11526 Su']);
      expect(find.text('11526 Sullivan Road'), findsOneWidget);
      expect(find.text('Central, LA, USA'), findsOneWidget);
      // 1,616 meters.
      expect(find.text('1.0 mi'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('1.0 miles away')), findsOneWidget);
      expect(find.text('Google Maps'), findsOneWidget);
      await tester.tap(find.text('11526 Sullivan Road'));
      await tester.pump();
      // The whole line, with the country left off.
      expect(f.address.text, '11526 Sullivan Road, Central, LA');
      expect(find.byType(ListTile), findsNothing);
      // What a pick put there isn't searched for again.
      await pause(tester);
      expect(f.asked, hasLength(1));
    });

    testWidgets("words that aren't the start of a street address cost no "
        'search', (tester) async {
      final f = await pumpAddress(tester);
      await tester.tap(address);
      for (final typed in [
        'behind the church',
        'Sullivan Road',
        '11526',
        '11526 S',
        'PO Box 12',
      ]) {
        await tester.enterText(address, typed);
        await pause(tester);
      }
      expect(f.asked, isEmpty);
      expect(find.byType(ListTile), findsNothing);
    });
  });
}
