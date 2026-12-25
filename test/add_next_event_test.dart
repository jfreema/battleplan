// A season typed in quickly (owner's go 2026-12-25, "then, do UX6", #224;
// SPEC SCHED-3): Save and add another, with one notification for all of
// them; Same as your last home game; the team's places a tap away; More
// options; and a copy's calendar a week after the original.
import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/presentation/event_form_screen.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

void main() {
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );
  const zone = 'America/Chicago';
  const addAnother = 'Save and add another';
  const likeLast = 'Same as your last home game';
  const park = EventLocation(
    name: 'Riverside Park',
    address: '100 River Rd',
    placeId: 'ChIJriverside',
    note: 'Field 2',
  );
  final l10n = AppLocalizationsEn();

  DateTime today() {
    final w = ZonedTime.wallClock(zone, DateTime.now());
    return DateTime.utc(w.year, w.month, w.day);
  }

  DateTime at(DateTime day, int hour) =>
      ZonedTime.instantOf(zone, day, hour * 60);

  /// A home game against the Eagles, [days] from today, at 10 AM.
  Event game(
    String id, {
    required int days,
    EventLocation? location = park,
    HomeAway? homeAway = HomeAway.home,
    EventType type = EventType.game,
  }) => Event(
    id: EventId(id),
    groupId: const GroupId('a'),
    type: type,
    title: homeAway == HomeAway.away ? '@ Eagles' : 'vs. Eagles',
    opponent: 'Eagles',
    homeAway: homeAway,
    arriveMinutesBefore: 45,
    location: location,
    startAt: at(addDays(today(), days), 10),
    endAt: at(addDays(today(), days), 12),
    timeZone: zone,
    createdBy: 'coach',
  );

  /// The app at 9 AM in the team's zone, on New event, or on [path].
  Future<FakeEventRepository> open(
    WidgetTester tester, {
    List<Event> events = const [],
    String path = '/g/a/schedule/new',
    FakePlaceSearchRepository? placeSearch,
    TimeZones? timeZones,
    Group? group,
    Size size = const Size(400, 1600),
  }) async {
    final repo = FakeEventRepository(events);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groups: {'a': group ?? testGroup('a', 'Thunder')},
      memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
      eventRepo: repo,
      placeSearch: placeSearch,
      overrides: [
        clockProvider.overrideWithValue(() => at(today(), 9)),
        if (timeZones != null) timeZonesProvider.overrideWithValue(timeZones),
      ],
      size: size,
    );
    final router = GoRouter.of(tester.element(find.byType(Navigator).first))
      ..go('/g/a/schedule');
    await tester.pumpAndSettle();
    unawaited(router.push(path));
    await tester.pumpAndSettle();
    return repo;
  }

  String location(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Navigator).first)).state.uri
          .toString();

  Finder field(String label) => find.widgetWithText(TextField, label);
  String text(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;
  Finder add() => find.widgetWithText(OutlinedButton, addAnother);
  bool canAdd(WidgetTester tester) =>
      tester.widget<OutlinedButton>(add()).onPressed != null;
  Finder snack(String message) =>
      find.descendant(of: find.byType(SnackBar), matching: find.text(message));

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  /// The day the form's Date row says.
  void expectDay(DateTime day) => expect(
    find.descendant(
      of: find.widgetWithText(ListTile, 'Date'),
      matching: find.text(dayLabel(l10n, day)),
    ),
    findsOneWidget,
    reason: 'the date',
  );

  /// The new events, in the order they were made.
  List<Event> made(FakeEventRepository repo) => [
    for (final e in repo.events.values)
      if (e.id.value.startsWith('new')) e,
  ];

  /// A first game at the park against [opponent], saved with another to
  /// come.
  Future<void> addFirst(WidgetTester tester, String opponent) async {
    await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
    await tester.enterText(field('Opponent'), opponent);
    await tap(tester, find.text('Home'));
    await tester.enterText(field('Place name'), 'Riverside Park');
    await tap(tester, add());
  }

  group('Save and add another', () {
    testWidgets('three games: each a week on at the same time and place, '
        'and only the last says no more are coming', (tester) async {
      final repo = await open(tester);
      await addFirst(tester, 'Eagles');
      expect(location(tester), '/g/a/schedule/new', reason: 'still here');
      await tester.enterText(field('Opponent'), 'Hawks');
      await tester.pump();
      await tap(tester, add());
      await tester.enterText(field('Opponent'), 'Bears');
      await tester.pump();
      await tap(tester, find.text('Save'));

      expect(made(repo).map((e) => e.title), [
        'vs. Eagles',
        'vs. Hawks',
        'vs. Bears',
      ]);
      for (final (i, e) in made(repo).indexed) {
        expect(e.startAt, at(addDays(today(), 7 * i), 18), reason: '$i');
        expect(e.homeAway, HomeAway.home);
        expect(e.location?.name, 'Riverside Park');
        expect(e.notifyTeam, isTrue);
      }
      // They go by the first one's ID, and the server tells the team once.
      expect(repo.created, [
        (addedWith: null, more: true),
        (addedWith: 'new0', more: true),
        (addedWith: 'new0', more: false),
      ]);
      expect(repo.calls, ['create', 'create', 'create']);
      // Back to the schedule, not to the last game's page.
      expect(location(tester), '/g/a/schedule');
      expect(snack('Added 3 games.'), findsOneWidget);
    });

    testWidgets('the next one waits for its opponent, with nothing to save '
        'until something is filled in', (tester) async {
      final repo = await open(tester);
      expect(find.text('Import a schedule'), findsOneWidget);
      await addFirst(tester, 'Eagles');
      expect(snack('Saved. Now the next one.'), findsOneWidget);
      expect(text(tester, 'Opponent'), '');
      expect(
        tester.widget<TextField>(field('Opponent')).focusNode!.hasFocus,
        isTrue,
      );
      expectDay(addDays(today(), 7));
      expect(text(tester, 'Place name'), 'Riverside Park');
      expect(find.text('Import a schedule'), findsNothing);
      expect(
        find.text("One notification for all of them, when you're done."),
        findsOneWidget,
      );
      // A second tap on the button would put a game against nobody on the
      // schedule, and so would Save, which is Done here.
      expect(canAdd(tester), isFalse);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Done'), findsOneWidget);
      await tester.enterText(field('Opponent'), 'H');
      await tester.pump();
      expect(canAdd(tester), isTrue);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Done'), findsNothing);
      expect(repo.calls, ['create']);
    });

    testWidgets('a practice has nothing to type, so its next can be saved '
        'as it is', (tester) async {
      final repo = await open(tester);
      await tap(tester, add());
      expect(canAdd(tester), isTrue);
      expect(find.text('Save'), findsOneWidget);
      await tap(tester, add());
      await tap(tester, find.text('Save'));
      expect(made(repo).map((e) => e.title), [
        'Practice',
        'Practice',
        'Practice',
      ]);
      expect(snack('Added 3 practices.'), findsOneWidget);
    });

    testWidgets('of more than one type, they are events', (tester) async {
      await open(tester);
      await tap(tester, add());
      await tap(tester, find.widgetWithText(ChoiceChip, 'Meeting'));
      await tap(tester, find.text('Save'));
      expect(snack('Added 2 events.'), findsOneWidget);
    });

    for (final (how, close) in <(String, Future<void> Function(WidgetTester))>[
      ('Done', (t) => t.tap(find.text('Done'))),
      ('its X', (t) => t.tap(find.byTooltip('Cancel'))),
      ("the phone's Back", (t) => t.binding.handlePopRoute()),
      (
        'a link to somewhere else',
        (t) async =>
            GoRouter.of(t.element(find.byType(EventFormScreen))).go('/teams'),
      ),
    ]) {
      testWidgets('closing the form with $how is being done: the team is '
          'told, once', (tester) async {
        final repo = await open(tester);
        await addFirst(tester, 'Eagles');
        await tester.enterText(field('Opponent'), 'Hawks');
        await tester.pump();
        await tap(tester, add());
        expect(repo.calls, ['create', 'create']);
        await close(tester);
        await tester.pumpAndSettle();
        expect(find.text('Discard this event?'), findsNothing);
        expect(find.byType(EventFormScreen), findsNothing);
        expect(repo.calls, ['create', 'create', 'finish new1']);
        if (how != 'a link to somewhere else') {
          expect(snack('Added 2 games.'), findsOneWidget);
        }
      });
    }

    testWidgets('closing it with another half typed in asks, and tells the '
        'team of the rest', (tester) async {
      final repo = await open(tester);
      await addFirst(tester, 'Eagles');
      await tester.enterText(field('Opponent'), 'Hawks');
      await tester.pump();
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this event?'), findsOneWidget);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(repo.calls, ['create'], reason: 'still adding');
      expect(text(tester, 'Opponent'), 'Hawks');
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['create', 'finish new0']);
      expect(snack('Added 1 game.'), findsOneWidget);
    });

    testWidgets('a slow save takes one tap, and one still going when the '
        'form is closed tells the team when it is in', (tester) async {
      final repo = await open(tester);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      await tester.enterText(field('Opponent'), 'Eagles');
      await tester.pump();
      repo.createGate = Completer();
      await tester.tap(add());
      await tester.pump();
      expect(canAdd(tester), isFalse);
      await tester.tap(add(), warnIfMissed: false);
      await tester.pump();
      GoRouter.of(tester.element(find.byType(EventFormScreen))).go('/teams');
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      repo.createGate!.complete();
      await tester.pumpAndSettle();
      expect(repo.calls, ['create', 'finish new0']);
    });

    testWidgets('one that is refused stays on the form, and can be tried '
        'again', (tester) async {
      final repo = await open(tester);
      repo.createFailure = const Offline('unavailable');
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      await tester.enterText(field('Opponent'), 'Eagles');
      await tester.pump();
      await tap(tester, add());
      expect(find.byType(SnackBar), findsOneWidget);
      expect(snack('Saved. Now the next one.'), findsNothing);
      expect(text(tester, 'Opponent'), 'Eagles');
      expectDay(today());
      repo.createFailure = null;
      await tap(tester, add());
      expect(repo.created, [(addedWith: null, more: true)]);
      expectDay(addDays(today(), 7));
    });

    testWidgets('one event saved by itself is as it always was', (
      tester,
    ) async {
      final repo = await open(tester);
      await tap(tester, find.text('Save'));
      expect(repo.created, [(addedWith: null, more: false)]);
      expect(location(tester), '/g/a/schedule/e/new0');
      expect(repo.calls, ['create']);
    });

    testWidgets('asks about the past as Save does', (tester) async {
      final repo = await open(
        tester,
        path: '/g/a/schedule/new?date=${dateKey(addDays(today(), -7))}',
      );
      await tap(tester, add());
      expect(find.text('This is in the past. Save anyway?'), findsOneWidget);
      await tester.tap(find.text('Save anyway'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['create']);
      expectDay(today());
    });

    testWidgets('is for new events and copies, not edits, nor one that '
        'repeats', (tester) async {
      await open(tester, events: [game('e1', days: 3)]);
      expect(add(), findsOneWidget);
      final repeat = find.byType(DropdownButtonFormField<RepeatFreq?>);
      await tap(tester, repeat);
      await tester.tap(find.text('Weekly').last);
      await tester.pumpAndSettle();
      expect(add(), findsNothing);
      final router = GoRouter.of(tester.element(find.byType(EventFormScreen)));
      for (final (path, there) in [
        ('/g/a/schedule/e/e1/edit', findsNothing),
        ('/g/a/schedule/new?from=e1', findsOneWidget),
      ]) {
        router.go(path);
        await tester.pumpAndSettle();
        expect(find.text('Save'), findsOneWidget, reason: path);
        expect(add(), there, reason: path);
      }
    });

    testWidgets('on a phone it stays over the keyboard, and goes to the '
        "form's end where the keyboard leaves no room", (tester) async {
      await open(tester, size: const Size(402, 874));
      expect(tester.getRect(add()).bottom, greaterThan(800));
      tester.view.viewInsets = FakeViewPadding(
        bottom: 336 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final over = tester.getRect(add());
      expect(over.bottom, inInclusiveRange(500, 874 - 336));
      expect(add().hitTestable(), findsOneWidget);

      // A phone on its side.
      tester.view.physicalSize =
          const Size(874, 402) * tester.view.devicePixelRatio;
      tester.view.viewInsets = FakeViewPadding(
        bottom: 210 * tester.view.devicePixelRatio,
      );
      await tester.pumpAndSettle();
      expect(add().hitTestable(), findsNothing);
      await tester.ensureVisible(add());
      await tester.pumpAndSettle();
      expect(add().hitTestable(), findsOneWidget);
    });
  });

  group('Same as your last home game', () {
    testWidgets('fills in the times, the arrival time and the place, on the '
        'same weekday to come, and asks who they play', (tester) async {
      final search = FakePlaceSearchRepository(const []);
      final repo = await open(
        tester,
        events: [
          game('old', days: -20, location: null),
          game('last', days: -3),
          // Not a home game, not a game, or not played.
          game('away', days: -2, homeAway: HomeAway.away),
          game('scrimmage', days: -1, type: EventType.scrimmage),
          game('off', days: -1).copyWith(canceledAt: DateTime.now()),
        ],
        placeSearch: search,
      );
      // A practice has no home game to copy.
      expect(find.text(likeLast), findsNothing);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      expect(
        find.text(
          '${timeRange(l10n, game('last', days: -3), zone)} · Riverside Park',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text(likeLast));
      expect(find.text(likeLast), findsNothing);
      expectDay(addDays(today(), 4));
      expect(find.text('10:00 AM'), findsOneWidget);
      expect(find.text('Arrive 45 min early'), findsOneWidget);
      expect(text(tester, 'Place name'), 'Riverside Park');
      expect(text(tester, 'Address'), '100 River Rd');
      // The note came along, so it's in sight with the place.
      expect(text(tester, 'Location note'), 'Field 2');
      expect(
        tester.widget<TextField>(field('Opponent')).focusNode!.hasFocus,
        isTrue,
      );
      await tester.enterText(field('Opponent'), 'Hawks');
      await tester.pump(const Duration(seconds: 1));
      await tap(tester, find.text('Save'));
      final saved = made(repo).single;
      expect(saved.title, 'vs. Hawks');
      expect(saved.startAt, at(addDays(today(), 4), 10));
      expect(saved.endAt, at(addDays(today(), 4), 12));
      expect(saved.location, park);
      // Filling in an address asks Google for nothing.
      expect(search.asked, isEmpty);
    });

    testWidgets('a season half in: the game after the last one added', (
      tester,
    ) async {
      await open(tester, events: [game('e1', days: 5), game('e2', days: 12)]);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      await tap(tester, find.text(likeLast));
      expectDay(addDays(today(), 19));
    });

    testWidgets('keeps a day picked on Calendar', (tester) async {
      final day = addDays(today(), 9);
      await open(
        tester,
        events: [game('e1', days: -3)],
        path: '/g/a/schedule/new?date=${dateKey(day)}',
      );
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      await tap(tester, find.text(likeLast));
      expectDay(day);
      expect(find.text('10:00 AM'), findsOneWidget);
    });

    testWidgets('is only there while it can help', (tester) async {
      // No home game yet.
      await open(
        tester,
        events: [game('away', days: -2, homeAway: HomeAway.away)],
      );
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      expect(find.text(likeLast), findsNothing);
    });

    testWidgets('not for an away game, over a place filled in, on a copy, or '
        'after the first', (tester) async {
      await open(tester, events: [game('e1', days: -3)]);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      expect(find.text(likeLast), findsOneWidget);
      await tap(tester, find.text('Away'));
      expect(find.text(likeLast), findsNothing);
      await tap(tester, find.text('Home'));
      expect(find.text(likeLast), findsOneWidget);
      await tester.enterText(field('Place name'), 'The gym');
      await tester.pump();
      expect(find.text(likeLast), findsNothing);
      await tester.enterText(field('Place name'), '');
      await tester.enterText(field('Opponent'), 'Hawks');
      await tester.pumpAndSettle();
      expect(find.text(likeLast), findsOneWidget);
      await tap(tester, add());
      expect(find.text(likeLast), findsNothing);
      GoRouter.of(tester.element(find.byType(EventFormScreen)))
          .go('/g/a/schedule/new?from=e1');
      await tester.pumpAndSettle();
      expect(find.text(likeLast), findsNothing);
    });
  });

  group('a place the form filled in goes with its side', () {
    testWidgets('an away game after a home one is not at the home field, and '
        'a home game after it is', (tester) async {
      final repo = await open(tester, events: [game('e1', days: -3)]);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      await tap(tester, find.text(likeLast));
      await tester.enterText(field('Opponent'), 'Hawks');
      await tester.pump();
      await tap(tester, add());

      await tester.enterText(field('Opponent'), 'Bears');
      await tap(tester, find.text('Away'));
      expect(text(tester, 'Place name'), '');
      expect(text(tester, 'Address'), '');
      // A slip: back to Home, and the field is back.
      await tap(tester, find.text('Home'));
      expect(text(tester, 'Place name'), 'Riverside Park');
      expect(text(tester, 'Location note'), 'Field 2');
      await tap(tester, find.text('Away'));
      await tester.enterText(field('Place name'), 'Bears Field');
      await tester.pump();
      await tap(tester, add());

      // The place carries on, until it's a home game again.
      expect(text(tester, 'Place name'), 'Bears Field');
      await tester.enterText(field('Opponent'), 'Lions');
      await tap(tester, find.text('Home'));
      expect(text(tester, 'Place name'), 'Riverside Park');
      await tap(tester, find.text('Save'));
      expect(made(repo).map((e) => (e.title, e.location)), [
        ('vs. Hawks', park),
        ('@ Bears', const EventLocation(name: 'Bears Field')),
        ('vs. Lions', park),
      ]);
    });

    testWidgets('one the person typed stays put, as on any event', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Game'));
      await tap(tester, find.text('Home'));
      await tester.enterText(field('Place name'), 'County Complex');
      await tap(tester, find.text('Away'));
      expect(text(tester, 'Place name'), 'County Complex');
      await tester.enterText(field('Opponent'), 'Hawks');
      await tester.pump();
      await tap(tester, add());
      // Changed for the next one: that's typed too.
      await tester.enterText(field('Place name'), 'Hawks Field');
      await tap(tester, find.text('Home'));
      expect(text(tester, 'Place name'), 'Hawks Field');
    });
  });

  testWidgets("the team's places are a tap, with their address and pin, "
      'while there is none', (tester) async {
    final search = FakePlaceSearchRepository(const []);
    final repo = await open(
      tester,
      events: [
        game('e1', days: -3),
        game('e2', days: -10),
        for (final (i, name) in ['The gym', 'Oak Field', 'Rosa’s'].indexed)
          game(
            'p$i',
            days: -20 - i,
            location: EventLocation(name: name),
          ),
      ],
      placeSearch: search,
    );
    Finder chip(String name) => find.widgetWithText(ActionChip, name);
    // The three used most, then latest.
    expect(find.byType(ActionChip), findsNWidgets(3));
    expect(chip('Rosa’s'), findsNothing);
    await tap(tester, chip('Riverside Park'));
    expect(text(tester, 'Place name'), 'Riverside Park');
    expect(text(tester, 'Address'), '100 River Rd');
    expect(find.text('Pinned on Google Maps'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(search.asked, isEmpty, reason: 'it costs no search');
    await tap(tester, find.text('Save'));
    // The place, not where at it they were the last time (#163).
    expect(made(repo).single.location, park.copyWith(note: ''));
  });

  group('More options', () {
    Finder row() => find.text('More options');

    testWidgets('holds what most events leave alone, closed on a new event '
        'and open on an edit', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, events: [game('e1', days: 3)]);
      const inside = ['Notes', 'Website', 'Location note'];
      expect(find.text('Notes, website, RSVPs, reminders'), findsOneWidget);
      for (final label in inside) {
        expect(field(label), findsNothing, reason: label);
      }
      for (final label in ['Time zone', 'Ask for RSVPs', 'Post to chat']) {
        expect(find.text(label), findsNothing, reason: label);
      }
      // Who hears of it stays in sight.
      expect(find.text('Notify team'), findsOneWidget);
      expect(
        tester.getSemantics(row()),
        isSemantics(isButton: true, hasExpandedState: true, isExpanded: false),
      );
      await tap(tester, row());
      expect(
        tester.getSemantics(row()),
        isSemantics(isButton: true, hasExpandedState: true, isExpanded: true),
      );
      for (final label in inside) {
        expect(field(label), findsOneWidget, reason: label);
      }
      for (final label in ['Time zone', 'Ask for RSVPs', 'Post to chat']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      GoRouter.of(tester.element(find.byType(EventFormScreen)))
          .go('/g/a/schedule/e/e1/edit');
      await tester.pumpAndSettle();
      expect(field('Notes'), findsOneWidget);
      expect(find.text('Ask for RSVPs'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('closed, says what in it was changed, and what a next event '
        'or a copy brought along', (tester) async {
      await open(tester);
      await tap(tester, row());
      await tester.enterText(field('Notes'), 'Snacks: the Riveras');
      await tester.enterText(field('Website'), 'example.com/cup');
      await tap(tester, find.text('Ask for RSVPs'));
      await tap(tester, find.widgetWithText(FilterChip, '1 day'));
      await tap(tester, find.text('Post to chat'));
      await tap(tester, row());
      const changed =
          'Notes added · Website added · No RSVPs · Reminders changed';
      expect(find.text('$changed · Posts to chat'), findsOneWidget);
      await tap(tester, add());
      // Post to chat is each event's own, and starts off.
      expect(find.text(changed), findsOneWidget);
      await tap(tester, row());
      expect(text(tester, 'Notes'), 'Snacks: the Riveras');
    });

    testWidgets('a deadline stays as far before the next event', (
      tester,
    ) async {
      final repo = await open(
        tester,
        events: [
          game(
            'e1',
            days: 3,
          ).copyWith(rsvpDeadline: at(addDays(today(), 1), 20)),
        ],
        path: '/g/a/schedule/new?from=e1',
      );
      await tap(tester, find.text('Pick a date'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tap(tester, add());
      expect(find.textContaining('RSVP deadline set'), findsOneWidget);
      await tester.enterText(field('Opponent'), 'Hawks');
      await tester.pump();
      await tap(tester, find.text('Save'));
      expect(made(repo).map((e) => e.rsvpDeadline), [
        at(addDays(today(), 8), 20),
        at(addDays(today(), 15), 20),
      ]);
    });

    testWidgets('opens for a problem in it when Save goes there', (
      tester,
    ) async {
      final repo = await open(tester);
      await tap(tester, row());
      await tester.enterText(field('Website'), 'the cup page');
      await tap(tester, row());
      expect(field('Website'), findsNothing);
      await tap(tester, add());
      expect(repo.calls, isEmpty);
      expect(field('Website'), findsOneWidget);
      expect(
        tester.widget<TextField>(field('Website')).focusNode!.hasFocus,
        isTrue,
      );
    });

    testWidgets("the time zone is out in the open when it isn't the "
        "phone's (#150)", (tester) async {
      await open(tester, timeZones: const FixedTimeZones('America/New_York'));
      expect(field('Notes'), findsNothing);
      expect(find.text('Time zone'), findsOneWidget);
      await tap(tester, row());
      expect(find.text('Time zone'), findsOneWidget);
    });
  });

  for (final (where, days, opensOn) in const [
    ('a week after the original', 3, 10),
    ('on its next weekday to come, once that has gone by', -23, 5),
  ]) {
    testWidgets("a copy's calendar opens $where", (tester) async {
      final repo = await open(
        tester,
        events: [game('e1', days: days)],
        path: '/g/a/schedule/new?from=e1',
      );
      // Still empty until it's picked (SCHED-3).
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      await tap(tester, find.widgetWithText(ListTile, 'Date'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expectDay(addDays(today(), opensOn));
    });
  }

  testWidgets('Starts and Ends share a line, and stack for large text', (
    tester,
  ) async {
    await open(tester, size: const Size(402, 874));
    double top(String label) =>
        tester.getTopLeft(find.widgetWithText(ListTile, label)).dy;
    expect(top('Starts'), top('Ends'));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(top('Ends'), greaterThan(top('Starts')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('iOS hears that it was saved, and how many were added', (
    tester,
  ) async {
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        if (message case {
          'type': 'announce',
          'data': {'message': final String m},
        }) {
          said.add(m);
        }
        return null;
      },
    );
    await open(tester);
    await addFirst(tester, 'Eagles');
    await tap(tester, find.text('Done'));
    expect(said, ['Saved. Now the next one.', 'Added 1 game.']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
