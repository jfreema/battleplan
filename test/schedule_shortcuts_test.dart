// Calendar sync and Import where you'd look for them (owner's go
// 2026-11-16, "do #22"; SPEC SCHED-1, SCHED-2, SCHED-11), and nothing over
// the answer buttons (owner's go 2026-12-25, "do ux3", #221): "Sync to my
// calendar" at the top of Upcoming, a team's and Your schedule's; "Import a
// schedule" at the end of a team's and in New event, for its admins; and on
// Calendar, New event on the day picked.
import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

/// Upcoming with more to load, and how many times it was listened to.
class _PagedEvents(super.events, {final bool more = true})
    extends FakeEventRepository {
  int subscriptions = 0;

  @override
  Stream<EventPage> watchUpcoming(
    GroupId groupId,
    DateTime from, {
    int limit = 50,
  }) {
    // The chat's Next up (#43) reads fewer, on its own.
    if (limit == 50) subscriptions++;
    return super
        .watchUpcoming(groupId, from, limit: limit)
        .map(
          (p) => (
            events: p.events,
            next: more ? const PageCursor('more') : p.next,
          ),
        );
  }
}

void main() {
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );
  const sync = 'Sync to my calendar';
  const import = 'Import a schedule';
  const zone = 'America/Chicago';
  final l10n = AppLocalizationsEn();

  /// Today in the team's zone, which is the phone's too in these tests.
  DateTime today() {
    final w = ZonedTime.wallClock(zone, DateTime.now());
    return DateTime.utc(w.year, w.month, w.day);
  }

  /// The first of next month, which Calendar goes to with its arrow.
  DateTime nextMonth() => DateTime.utc(today().year, today().month + 1);

  Event practice(String id, {int days = 2}) {
    final start = DateTime.now().toUtc().add(Duration(days: days));
    return Event(
      id: EventId(id),
      groupId: const GroupId('a'),
      type: EventType.practice,
      title: 'Practice',
      startAt: start,
      endAt: start.add(const Duration(hours: 1)),
      timeZone: 'America/Chicago',
      createdBy: 'coach',
    );
  }

  Future<void> open(
    WidgetTester tester, {
    MemberRole role = MemberRole.owner,
    AuthUser user = coach,
    List<Event>? events,
    FakeEventRepository? repo,
    Group? group,
    bool member = true,
    FakePlayerRepository? players,
    DateTime Function()? clock,
    Size size = const Size(400, 1600),
  }) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: user),
      groups: {'a': group ?? testGroup('a', 'Thunder')},
      memberships: [if (member) testMembership('a', user.uid, role: role)],
      eventRepo: repo ?? FakeEventRepository(events ?? [practice('e1')]),
      playerRepo: players,
      overrides: [if (clock != null) clockProvider.overrideWithValue(clock)],
      size: size,
    );
  }

  /// Emma, the coach's own player, so the cards have answer buttons.
  FakePlayerRepository emma() =>
      FakePlayerRepository([
          const Player(
            id: PlayerId('p1'),
            groupId: GroupId('a'),
            displayName: 'Emma Rivera',
          ),
        ])
        ..links.add(
          const GuardianLink(
            playerId: PlayerId('p1'),
            groupId: GroupId('a'),
            uid: UserId('coach'),
          ),
        );

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Navigator).first)).go(path);
    await tester.pumpAndSettle();
  }

  String location(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Navigator).first)).state.uri
          .toString();

  testWidgets("a team's Upcoming starts with Sync to my calendar, which "
      'opens its calendar link and comes back to Schedule', (tester) async {
    await open(tester, role: MemberRole.member);
    await go(tester, '/g/a/schedule');
    expect(find.text(sync), findsOneWidget);
    // Above the first event.
    expect(
      tester.getTopLeft(find.text(sync)).dy,
      lessThan(tester.getTopLeft(find.text('Practice')).dy),
    );
    await tester.tap(find.text(sync));
    await tester.pumpAndSettle();
    expect(location(tester), '/g/a/calendar');
    expect(
      find.textContaining("Keep Thunder's schedule in your calendar"),
      findsOneWidget,
    );
    expect(find.text('Schedule'), findsWidgets);

    // Not on Past.
    await go(tester, '/g/a/schedule');
    await tester.tap(find.text('Past'));
    await tester.pumpAndSettle();
    expect(find.text(sync), findsNothing);
  });

  testWidgets('the empty Upcoming has it too, above its message', (
    tester,
  ) async {
    await open(tester, role: MemberRole.member, events: const []);
    await go(tester, '/g/a/schedule');
    expect(find.text(sync), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(sync)).dy,
      lessThan(
        tester
            .getTopLeft(
              find.text('No upcoming events. Your coaches will add them here.'),
            )
            .dy,
      ),
    );
  });

  testWidgets("Your schedule's See all opens every team's calendar link", (
    tester,
  ) async {
    await open(tester);
    await go(tester, '/teams');
    unawaited(
      GoRouter.of(tester.element(find.byType(Navigator).first))
          .push('/teams/schedule'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(sync));
    await tester.pumpAndSettle();
    expect(location(tester), '/teams/calendar');
    expect(
      find.textContaining("Keep every team's schedule in your calendar"),
      findsOneWidget,
    );
    // Every team's alone: no choosing a team.
    expect(find.text('All my teams'), findsNothing);
    expect(find.text('Your schedule'), findsWidgets);
  });

  testWidgets('not for a super admin viewing a team', (tester) async {
    await open(
      tester,
      user: const AuthUser(
        uid: 'boss',
        email: 'boss@example.com',
        emailVerified: true,
        isSuperAdmin: true,
      ),
      member: false,
    );
    await go(tester, '/g/a/schedule');
    expect(find.text(sync), findsNothing);
  });

  testWidgets("an admin's Upcoming ends with Import a schedule, which opens "
      'Import and comes back to Schedule', (tester) async {
    await open(tester, events: [practice('e1'), practice('e2', days: 4)]);
    await go(tester, '/g/a/schedule');
    expect(find.text(import), findsOneWidget);
    // Under the last card.
    expect(
      tester.getTopLeft(find.text(import)).dy,
      greaterThan(tester.getBottomLeft(find.text('Practice').last).dy),
    );
    await tester.tap(find.text(import));
    await tester.pumpAndSettle();
    expect(location(tester), '/g/a/import');
    expect(find.text('Schedule'), findsWidgets);
    await tester.tap(find.byTooltip('Back').first);
    await tester.pumpAndSettle();
    expect(location(tester), '/g/a/schedule');

    // Upcoming's alone: a schedule is brought in for what's coming up, and
    // New event has it wherever the + is.
    for (final tab in ['Past', 'Calendar']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(find.text(import), findsNothing, reason: tab);
    }
  });

  testWidgets('nothing covers an answer button, wherever the list is (#221)', (
    tester,
  ) async {
    await open(
      tester,
      events: [for (var i = 1; i < 9; i++) practice('e$i', days: i)],
      players: emma(),
      size: const Size(402, 874),
    );
    await go(tester, '/g/a/schedule');
    // Import isn't there until the list ends.
    expect(find.text(import), findsNothing);
    final list = find.byType(ListView).last;
    final view = tester.getRect(list);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position;
    var seen = 0;
    void expectClear() {
      for (final answer in ['Going', 'Maybe', "Can't go"]) {
        final all = find.text(answer);
        for (var n = 0; n < all.evaluate().length; n++) {
          final button = all.at(n);
          if (!view.contains(tester.getCenter(button))) continue;
          seen++;
          expect(
            button.hitTestable(),
            findsOneWidget,
            reason: '$answer under something, ${position.pixels} down',
          );
        }
      }
    }

    expectClear();
    while (position.pixels < position.maxScrollExtent) {
      await tester.drag(list, const Offset(0, -60));
      await tester.pumpAndSettle();
      expectClear();
    }
    expect(seen, greaterThan(20));
    expect(find.text(import).hitTestable(), findsOneWidget);
    // Nor does anything float on the screen for the list to run under.
    for (final s in tester.widgetList<Scaffold>(find.byType(Scaffold))) {
      expect(s.floatingActionButton, isNull);
    }
  });

  testWidgets('Import comes after Load more, at the very end', (tester) async {
    await open(tester, repo: _PagedEvents([practice('e1')]));
    await go(tester, '/g/a/schedule');
    expect(
      tester.getTopLeft(find.text(import)).dy,
      greaterThan(tester.getBottomLeft(find.text('Load more')).dy),
    );
  });

  testWidgets('Upcoming stays loaded while Past and Calendar show', (
    tester,
  ) async {
    final events = _PagedEvents([practice('e1')], more: false);
    await open(tester, repo: events);
    await go(tester, '/g/a/schedule');
    for (final tab in ['Past', 'Calendar', 'Upcoming']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }
    expect(find.text('Practice'), findsOneWidget);
    expect(events.subscriptions, 1);
  });

  testWidgets('a member who can add events gets the + without Import, in the '
      'list and in New event; an empty Upcoming offers Import once', (
    tester,
  ) async {
    final open_ = testGroup(
      'a',
      'Thunder',
    ).copyWith(settings: const GroupSettings(membersCanCreateEvents: true));
    await open(tester, role: MemberRole.member, group: open_);
    await go(tester, '/g/a/schedule');
    expect(find.text(import), findsNothing);
    await tester.tap(find.byTooltip('New event'));
    await tester.pumpAndSettle();
    expect(location(tester), '/g/a/schedule/new');
    expect(find.text(import), findsNothing);

    await open(tester, events: const []);
    await go(tester, '/g/a/schedule');
    expect(find.text(import), findsOneWidget);
  });

  group('New event has Import a schedule (#221)', () {
    testWidgets('at the top, for an admin, and Back returns to the form', (
      tester,
    ) async {
      await open(tester);
      await go(tester, '/g/a/schedule');
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      // Before the first thing to fill in.
      expect(
        tester.getTopLeft(find.text(import)).dy,
        lessThan(tester.getTopLeft(find.text('Scrimmage')).dy),
      );
      await tester.tap(find.text(import));
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/import');
      // Nothing was filled in, so nothing to ask, and Back says where.
      expect(find.text('Discard this event?'), findsNothing);
      expect(find.text('New event'), findsOneWidget);
      await tester.tap(find.byTooltip('Back').first);
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/schedule/new');
      expect(find.text(import), findsOneWidget);
    });

    testWidgets('a form with something in it asks before it goes', (
      tester,
    ) async {
      await open(tester);
      await go(tester, '/g/a/schedule');
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Place name'),
        'Riverside Park',
      );
      await tester.tap(find.text(import));
      await tester.pumpAndSettle();
      expect(find.text('Discard this event?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/schedule/new');
      expect(find.text('Riverside Park'), findsOneWidget);

      await tester.tap(find.text(import));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/import');
      // The form is gone, so Back is the schedule.
      await tester.tap(find.byTooltip('Back').first);
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/schedule');
    });

    testWidgets('not when editing or duplicating an event', (tester) async {
      await open(tester);
      for (final path in [
        '/g/a/schedule/e/e1/edit',
        '/g/a/schedule/new?from=e1',
      ]) {
        await go(tester, path);
        expect(find.text('Save'), findsOneWidget, reason: path);
        expect(find.text(import), findsNothing, reason: path);
      }
    });
  });

  group('Calendar adds on the day picked (#221)', () {
    Finder addOn(DateTime day) =>
        find.widgetWithText(OutlinedButton, 'Add on ${shortDate(l10n, day)}');

    Future<void> toCalendar(WidgetTester tester) async {
      await go(tester, '/g/a/schedule');
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
    }

    /// A day on the grid, by its spoken name: its number can be there twice,
    /// since the months before and after fill the grid's ends.
    Finder cell(DateTime day) =>
        find.bySemanticsLabel(RegExp('^${dayLabel(l10n, day)}, '));

    /// The day New event is on, as its Date row says it.
    void expectFormOn(WidgetTester tester, DateTime day) => expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Date'),
        matching: find.text(dayLabel(l10n, day)),
      ),
      findsOneWidget,
    );

    testWidgets('its own Add opens New event there, and saves it there', (
      tester,
    ) async {
      final repo = FakeEventRepository();
      await open(tester, repo: repo);
      await toCalendar(tester);
      // Today to start with.
      expect(addOn(today()), findsOneWidget);
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(addOn(nextMonth()), findsOneWidget);
      final eighth = addDays(nextMonth(), 7);
      await tester.tap(cell(eighth));
      await tester.pumpAndSettle();
      expect(
        find.text(dayLabel(l10n, eighth)),
        findsOneWidget,
        reason: 'the day over its events',
      );
      await tester.tap(addOn(eighth));
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/schedule/new?date=${dateKey(eighth)}');
      expectFormOn(tester, eighth);

      // Nothing filled in yet, so closing it asks nothing, and Calendar is
      // where it was.
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this event?'), findsNothing);
      expect(addOn(eighth), findsOneWidget);

      await tester.tap(addOn(eighth));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        repo.events.values.single.startAt,
        ZonedTime.instantOf(zone, eighth, 18 * 60),
      );
    });

    testWidgets('the + is for that day too; with none picked, and on the '
        'other tabs, it goes by the clock (#17)', (tester) async {
      // 8 PM: a new event is tomorrow's.
      final now = ZonedTime.instantOf(zone, today(), 20 * 60);
      final tomorrow = addDays(today(), 1);
      await open(tester, clock: () => now);
      await toCalendar(tester);

      Future<void> expectPlusOn(DateTime day) async {
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        expectFormOn(tester, day);
        await tester.tap(find.byTooltip('Cancel'));
        await tester.pumpAndSettle();
      }

      await expectPlusOn(tomorrow);
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      await expectPlusOn(nextMonth());
      // Back on today, picked by hand, is the same as never leaving it.
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      await tester.tap(cell(today()));
      await tester.pumpAndSettle();
      expect(addOn(today()), findsOneWidget);
      await expectPlusOn(tomorrow);
      // Its own button says today, so today it is, whatever the time.
      await tester.tap(addOn(today()));
      await tester.pumpAndSettle();
      expectFormOn(tester, today());
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();

      // Off Calendar, the day picked there doesn't follow.
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Upcoming'));
      await tester.pumpAndSettle();
      await expectPlusOn(tomorrow);
    });

    testWidgets('only for whoever may add events, on one team; full storage '
        'says why (STORE-4)', (tester) async {
      await open(tester, role: MemberRole.member);
      await toCalendar(tester);
      expect(find.byTooltip('Next month'), findsOneWidget);
      expect(find.textContaining('Add on'), findsNothing);

      // Your schedule is no one team's to add to.
      await open(tester);
      await go(tester, '/teams/schedule');
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Next month'), findsOneWidget);
      expect(find.textContaining('Add on'), findsNothing);

      await open(
        tester,
        group: testGroup(
          'a',
          'Thunder',
        ).copyWith(storageBytes: 300, storageQuotaBytes: 200),
      );
      await toCalendar(tester);
      await tester.tap(addOn(today()));
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/schedule');
      expect(find.textContaining('Storage is full'), findsWidgets);
    });

    testWidgets("an address with a day that isn't one opens on the usual day, "
        'and one years off can still be changed', (tester) async {
      final now = ZonedTime.instantOf(zone, today(), 10 * 60);
      await open(tester, clock: () => now);
      for (final bad in ['2026-02-30', 'soon', '']) {
        await go(tester, '/g/a/schedule/new?date=$bad');
        expectFormOn(tester, today());
        await go(tester, '/g/a/schedule');
      }
      // The date picker goes two years on, and Calendar further.
      for (final years in [5, -5]) {
        final far = DateTime.utc(today().year + years, 5, 5);
        await go(tester, '/g/a/schedule/new?date=${dateKey(far)}');
        expectFormOn(tester, far);
        await tester.tap(find.widgetWithText(ListTile, 'Date'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(DatePickerDialog), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(DatePickerDialog),
            matching: find.text('Cancel'),
          ),
        );
        await tester.pumpAndSettle();
        await go(tester, '/g/a/schedule');
      }
    });
  });

  testWidgets('reads well: 48 px targets and 200% text', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    Future<void> targets() async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }

    await go(tester, '/g/a/schedule');
    await targets();
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    await targets();
    await go(tester, '/g/a/schedule/new');
    await targets();

    // The narrowest phone, with the largest text.
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Calendar is still the view picked, so back to Upcoming.
    await go(tester, '/g/a/schedule');
    await tester.tap(find.text('Upcoming'));
    await tester.pumpAndSettle();
    // The tab bar scrolls too, so say which.
    final list = find
        .descendant(
          of: find.byType(ListView).last,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(find.text(import), 200, scrollable: list);
    expect(tester.takeException(), isNull);
    // The whole name still, on as many lines as it takes.
    expect(tester.getSize(find.text(import)).width, lessThan(320));
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    final add = find.textContaining('Add on');
    await tester.scrollUntilVisible(add, 200, scrollable: list);
    expect(tester.takeException(), isNull);
    // Under the day it's for, there being no room beside it.
    expect(
      tester.getTopLeft(add).dy,
      greaterThan(tester.getTopLeft(find.text(dayLabel(l10n, today()))).dy),
    );
    semantics.dispose();
  });
}
