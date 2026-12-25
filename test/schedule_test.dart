// The schedule in the app (SPEC SCHED-1 to SCHED-10, PLAYER-6, PLAYER-9,
// CHAT-11, STORE-4, Q12).
import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/avatar.dart';
import 'package:battleplan/core/widgets/candy_box.dart';
import 'package:battleplan/core/widgets/dog_tag.dart';
import 'package:battleplan/core/widgets/event_time_picker.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/domain/device_location.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:battleplan/features/schedule/presentation/event_card.dart';
import 'package:battleplan/features/schedule/presentation/event_details_screen.dart';
import 'package:battleplan/features/schedule/presentation/event_form_screen.dart';
import 'package:battleplan/features/schedule/presentation/place_field.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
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

  /// Today in the team's zone. The viewer's zone is the machine's, so on a
  /// UTC machine (CI) the two days differ in Chicago's evening.
  DateTime today() {
    final w = ZonedTime.wallClock(zone, DateTime.now());
    return DateTime.utc(w.year, w.month, w.day);
  }

  /// The Title list on a team's event form (#138), and what it's on.
  final titleList = find.byType(DropdownButtonFormField<TitleChoice>);
  TitleChoice titlePicked(WidgetTester tester) => tester
      .widget<DropdownButtonFormField<TitleChoice>>(titleList)
      .initialValue!;

  /// Picks [label] from the Title list.
  Future<void> pickTitle(WidgetTester tester, String label) async {
    await tester.ensureVisible(titleList);
    await tester.tap(titleList);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  /// On a team a title is typed under Other, in its own box (#138).
  final titleBox = find.widgetWithText(TextField, 'What is it?');

  /// A game's or a scrimmage's Arrival list (#183).
  final arrival = find.byType(DropdownButtonFormField<int?>);
  Future<void> typeTitle(WidgetTester tester, String text) async {
    await pickTitle(tester, 'Other');
    await tester.enterText(titleBox, text);
  }

  /// Opens the event form's More options (#224), where its notes, website,
  /// RSVPs, reminders, location note, time zone and Post to chat are.
  Future<void> moreOptions(WidgetTester tester) async {
    final row = find.text('More options');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  /// An event [days] from today at [hour] in Chicago, 90 minutes long.
  Event event(
    String id, {
    int days = 1,
    int hour = 18,
    String title = 'Practice',
    EventType type = EventType.practice,
    String groupId = 'a',
    String? seriesId,
    DateTime? canceledAt,
    DateTime? rsvpDeadline,
    RsvpCounts counts = const RsvpCounts(),
  }) {
    final start = ZonedTime.instantOf(zone, addDays(today(), days), hour * 60);
    return Event(
      id: EventId(id),
      groupId: GroupId(groupId),
      type: type,
      title: title,
      startAt: start,
      endAt: start.add(const Duration(minutes: 90)),
      timeZone: zone,
      createdBy: 'coach',
      location: const EventLocation(
        name: 'Riverside Park',
        address: '100 River Rd',
      ),
      seriesId: seriesId,
      seriesDate: seriesId == null ? null : dateKey(addDays(today(), days)),
      canceledAt: canceledAt,
      rsvpDeadline: rsvpDeadline,
      rsvpCounts: counts,
      reminderOffsets: const [1440],
    );
  }

  Future<FakeRsvpRepository> openSchedule(
    WidgetTester tester, {
    List<Event> events = const [],
    MemberRole role = MemberRole.member,
    GroupSettings settings = const GroupSettings(),
    bool storageFull = false,
    FakePlayerRepository? players,
    Map<String, Group> extraGroups = const {},
    FakeCalendarAdder? calendar,
    FakeMessageRepository? messages,
    List<Membership> extraMembers = const [],
    bool tapSchedule = true,
    // A basic group, where everyone answers for themselves (TEAM-14); on a
    // team only players have answers (PLAYER-6).
    bool basicGroup = false,
    bool archived = false,
    // What the member said to "Who are you here for?" without picking a
    // player, and whether an admin marked them a coach (PLAYER-3).
    HereFor? hereFor,
    bool? isCoach,
    // What time the form thinks it is (#17); the device's by default.
    DateTime Function()? clock,
    // The map's places for the Place box (#140); none by default.
    FakePlaceSearchRepository? placeSearch,
    // Where the device is, for the place search (#164); nowhere by
    // default.
    FakeDeviceLocation? deviceLocation,
    FakeLinkOpener? linkOpener,
    // The phone's own time zone; Chicago, the team's, by default.
    TimeZones? timeZones,
    Size size = const Size(400, 1600),
  }) async {
    final eventRepo = FakeEventRepository(events);
    final rsvps = FakeRsvpRepository(eventRepo);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groups: {
        'a': testGroup('a', 'Thunder').copyWith(
          kind: basicGroup ? GroupKind.group : GroupKind.team,
          memberCount: 20,
          settings: settings,
          storageBytes: storageFull ? 500 * bytesPerMb : 0,
          storageQuotaBytes: 500 * bytesPerMb,
          archivedAt: archived ? DateTime.utc(2026) : null,
        ),
        ...extraGroups,
      },
      memberships: [
        testMembership(
          'a',
          'coach',
          role: role,
          name: 'Coach Lee',
        ).copyWith(hereFor: hereFor, coach: isCoach),
        testMembership('a', 'sam', name: 'Sam Rivera'),
        for (final id in extraGroups.keys)
          testMembership(id, 'coach', name: 'Coach Lee'),
        ...extraMembers,
      ],
      rsvpRepo: rsvps,
      playerRepo: players,
      calendar: calendar,
      messageRepo: messages,
      placeSearch: placeSearch,
      deviceLocation: deviceLocation,
      linkOpener: linkOpener,
      overrides: [
        if (clock != null) clockProvider.overrideWithValue(clock),
        if (timeZones != null) timeZonesProvider.overrideWithValue(timeZones),
      ],
      size: size,
    );
    if (tapSchedule) {
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();
    }
    return rsvps;
  }

  Future<void> openDetails(WidgetTester tester, String title) async {
    await tester.tap(find.text(title).first);
    await tester.pumpAndSettle();
  }

  /// Where the router is, pushed screens included.
  String location(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Navigator).first)).state.uri
          .toString();

  /// Emma Rivera #7, an active player on team a, linked to [linkedTo].
  FakePlayerRepository emma({
    String? linkedTo,
    PlayerRelation relation = PlayerRelation.guardian,
  }) {
    final repo = FakePlayerRepository([
      const Player(
        id: PlayerId('p1'),
        groupId: GroupId('a'),
        displayName: 'Emma Rivera',
        jerseyNumber: '7',
      ),
    ]);
    if (linkedTo != null) {
      repo.links.add(
        GuardianLink(
          playerId: const PlayerId('p1'),
          groupId: const GroupId('a'),
          uid: UserId(linkedTo),
          relation: relation,
        ),
      );
    }
    return repo;
  }

  Future<void> menu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  group('the schedule tab (SCHED-1)', () {
    testWidgets('Upcoming groups by day with times, places, counts, and '
        'my answer', (tester) async {
      final rsvps = await openSchedule(
        tester,
        basicGroup: true,
        events: [
          event('e1', title: 'vs. Eagles', type: EventType.game),
          event('e2', hour: 20, title: 'Team dinner'),
          event(
            'e3',
            days: 3,
            counts: const RsvpCounts(going: 12, maybe: 3, notGoing: 2),
          ),
          event('old', days: -2, title: 'Last game'),
        ],
      );
      expect(find.text('vs. Eagles'), findsOneWidget);
      expect(find.text('Team dinner'), findsOneWidget);
      expect(find.text('Last game'), findsNothing);
      // The time, then the place with the count (#85).
      expect(find.text('6:00–7:30 PM'), findsNWidgets(2));
      expect(find.textContaining('Riverside Park'), findsNWidgets(3));
      // Out of the group's 20 members.
      expect(find.text('Riverside Park · 12/20 going'), findsOneWidget);
      // No address under the place: it's on the event's page (#188).
      expect(find.text('100 River Rd'), findsNothing);
      // Each upcoming event has the answer buttons.
      expect(find.byType(RsvpChoice), findsNWidgets(3));
      // Each card has its date block, so tomorrow's two show the day twice.
      expect(find.text('${addDays(today(), 1).day}'), findsNWidgets(2));

      rsvps.put(
        const Rsvp(
          eventId: EventId('e1'),
          groupId: GroupId('a'),
          participantType: ParticipantType.member,
          participantId: 'coach',
          participantName: 'Coach Lee',
          status: RsvpStatus.going,
        ),
      );
      await tester.pumpAndSettle();
      // e1's Going is the chosen one.
      final chosen = tester.widget<SegmentedButton<RsvpStatus>>(
        find.byType(SegmentedButton<RsvpStatus>).first,
      );
      expect(chosen.selected, {RsvpStatus.going});
      expect(find.text('Riverside Park · 1/20 going'), findsOneWidget);
      // The picked button says it, and nothing says it twice (Fresh Coat,
      // #209; the panel was stamped "GOING!" too before).
      expect(find.text('Going!'), findsNothing);
    });

    testWidgets('screen readers hear the card count in words, not "7/12"', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openSchedule(
        tester,
        players: emma(),
        events: [event('e1', counts: const RsvpCounts(going: 1))],
      );
      expect(find.text('Riverside Park · 1/1 going'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('1 of 1 players going')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('1/1')), findsNothing);

      await openSchedule(
        tester,
        basicGroup: true,
        events: [event('e1', counts: const RsvpCounts(going: 12))],
      );
      expect(find.bySemanticsLabel(RegExp('12 of 20 going')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Past is newest first', (tester) async {
      await openSchedule(
        tester,
        events: [
          event('p1', days: -10, title: 'Older game'),
          event('p2', days: -3, title: 'Newer game'),
          event('u1', days: 2, title: 'Next practice'),
        ],
      );
      await tester.tap(find.text('Past'));
      await tester.pumpAndSettle();
      expect(find.text('Next practice'), findsNothing);
      final newer = tester.getTopLeft(find.text('Newer game')).dy;
      final older = tester.getTopLeft(find.text('Older game')).dy;
      expect(newer, lessThan(older));
    });

    testWidgets("Calendar shows dots and the picked day's events", (
      tester,
    ) async {
      // Today, so it's in this month's grid whatever the date.
      await openSchedule(
        tester,
        events: [event('t', days: 0, hour: 23, title: 'Late practice')],
      );
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.text('Late practice'), findsOneWidget);
      expect(find.byKey(const ValueKey('dot-t')), findsOneWidget);
      // Today is picked: its number and dot in candy ink on coral, as on
      // every candy face.
      final dot = find.byKey(const ValueKey('dot-t'));
      final c = GumdropColors.of(tester.element(dot));
      Color dotColor() =>
          (tester.widget<Container>(dot).decoration! as BoxDecoration).color!;
      // The number on the dot's day.
      Color? number() => tester
          .widget<Text>(
            find
                .descendant(
                  of: find
                      .ancestor(of: dot, matching: find.byType(Column))
                      .first,
                  matching: find.byType(Text),
                )
                .first,
          )
          .style
          ?.color;
      expect(dotColor(), c.ink);
      expect(number(), c.ink);
      // Another day of the month has nothing.
      final other = today().day == 1 ? 2 : 1;
      await tester.tap(find.text('$other').first);
      await tester.pumpAndSettle();
      expect(find.text('Late practice'), findsNothing);
      expect(find.text('Nothing on this day.'), findsOneWidget);
      // Not picked, the dot is the practice color on the page (SPEC A.3),
      // not washed out to white.
      expect(dotColor(), c.grape.text);
      expect(number(), isNot(c.ink));
    });

    testWidgets('canceled events are struck through with a badge (SCHED-7)', (
      tester,
    ) async {
      // In a group, where I answer for myself, so an open event would have
      // buttons on its card.
      await openSchedule(
        tester,
        basicGroup: true,
        events: [event('c', canceledAt: DateTime.now())],
      );
      expect(find.text('Canceled'), findsOneWidget);
      final title = tester.widget<Text>(find.text('Practice'));
      expect(title.style?.decoration, TextDecoration.lineThrough);
      // RSVPs are closed: no answer buttons on the card.
      expect(find.byType(RsvpButtons), findsNothing);
    });

    testWidgets('a long title is cut short on its line, and the kind is the '
        "pennant's color and its spoken name (#85)", (tester) async {
      final semantics = tester.ensureSemantics();
      await openSchedule(
        tester,
        events: [
          event(
            's',
            title: 'Season kickoff BBQ and awards night at the park',
            type: EventType.social,
          ),
        ],
      );
      final title = tester.widget<Text>(
        find.text('Season kickoff BBQ and awards night at the park'),
      );
      expect(title.maxLines, 1);
      expect(title.overflow, TextOverflow.ellipsis);
      expect(find.bySemanticsLabel(RegExp('Social, ')), findsOneWidget);
      final pennant = tester.widget<DatePennant>(find.byType(DatePennant));
      expect(
        pennant.color,
        GumdropColors.of(tester.element(find.byType(DatePennant)))
            .bubblegum
            .face,
      );
      semantics.dispose();
    });

    testWidgets("a scrimmage's pennant is the game's color, its kind is "
        'spoken, and its page says when to arrive (#183)', (tester) async {
      final semantics = tester.ensureSemantics();
      await openSchedule(
        tester,
        events: [
          event(
            's',
            title: 'Scrimmage @ Hawks',
            type: EventType.scrimmage,
          ).copyWith(
            opponent: 'Hawks',
            homeAway: HomeAway.away,
            arriveMinutesBefore: 45,
          ),
        ],
      );
      expect(find.bySemanticsLabel(RegExp('Scrimmage, ')), findsOneWidget);
      final pennant = tester.widget<DatePennant>(find.byType(DatePennant));
      expect(
        pennant.color,
        GumdropColors.of(tester.element(find.byType(DatePennant)))
            .tangerine
            .face,
      );
      semantics.dispose();
      await openDetails(tester, 'Scrimmage @ Hawks');
      expect(find.text('Arrive 45 min early'), findsOneWidget);
      expect(
        find.textContaining(RegExp('Scrimmage · Away', caseSensitive: false)),
        findsWidgets,
      );
    });

    testWidgets('the type filter (SCHED-2); a scrimmage is with the games '
        '(#183)', (tester) async {
      await openSchedule(
        tester,
        events: [
          event('g', title: 'vs. Eagles', type: EventType.game),
          event('p', days: 2),
          event(
            's',
            days: 3,
            title: 'Scrimmage @ Hawks',
            type: EventType.scrimmage,
          ),
        ],
      );
      // One filter icon opens the sheet, and its dot shows a filter is on.
      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Games'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ModalBarrier).last);
      await tester.pumpAndSettle();
      expect(find.text('vs. Eagles'), findsOneWidget);
      expect(find.text('Scrimmage @ Hawks'), findsOneWidget);
      expect(find.text('Practice'), findsNothing);
      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byTooltip('Filter')),
        isSemantics(value: 'On', isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });
  });

  group('answering from the list (SCHED-4)', () {
    /// The answer [label] on the row's buttons.
    Finder answer(String label) => find.descendant(
      of: find.byType(RsvpChoice),
      matching: find.text(label),
    );

    testWidgets("Going, Maybe, and Can't go are on the row; a second tap "
        'on the chosen one clears it', (tester) async {
      final rsvps = await openSchedule(
        tester,
        basicGroup: true,
        events: [event('e1')],
      );
      expect(answer('Going'), findsOneWidget);
      expect(answer('Maybe'), findsOneWidget);
      expect(answer("Can't go"), findsOneWidget);
      await tester.tap(answer('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      expect(rsvps.rsvps.single.participantId, 'coach');
      // Another answer replaces it.
      await tester.tap(answer('Maybe'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.maybe);
      // The chosen one again: back to no answer, and it says so with
      // Undo (#44), which puts Maybe back.
      await tester.tap(answer('Maybe'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps, isEmpty);
      expect(find.text('Answer cleared'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.maybe);
      // The rest of the card opens the event.
      await tester.tap(find.text('Practice'));
      await tester.pumpAndSettle();
      expect(find.text('100 River Rd'), findsOneWidget);
    });

    testWidgets('on the cards only the picked answer is a candy; the rest '
        'are flat outlined pills (#133)', (tester) async {
      await openSchedule(tester, basicGroup: true, events: [event('e1')]);

      /// The candies on the answer row.
      Finder candies() => find.descendant(
        of: find.byType(RsvpChoice),
        matching: find.byType(CandyBox),
      );
      // Nothing picked: three flat pills, no candy, no shine.
      expect(candies(), findsNothing);
      await tester.tap(answer('Going'));
      await tester.pumpAndSettle();
      // Picked: Going alone is a candy, the other two stay flat.
      expect(candies(), findsOneWidget);
      expect(
        find.descendant(of: candies(), matching: find.text('Going')),
        findsOneWidget,
      );
    });

    testWidgets('Maybe only where the team allows it', (tester) async {
      await openSchedule(
        tester,
        basicGroup: true,
        events: [event('e1')],
        settings: const GroupSettings(allowMaybe: false),
      );
      expect(answer('Going'), findsOneWidget);
      expect(answer('Maybe'), findsNothing);
    });

    testWidgets('on a narrow phone the name stays beside two pills, and '
        'moves above three (SPEC §7.3)', (tester) async {
      // A short name, 46 wide with the test font, and a 360 wide screen:
      // three pills would be under 84 each, two aren't.
      FakePlayerRepository al() =>
          FakePlayerRepository([
              const Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Al Kim',
              ),
            ])
            ..links.add(
              const GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
            );
      bool beside() =>
          tester.getCenter(find.text('Al?')).dy >
          tester.getTopLeft(find.byType(RsvpChoice)).dy;

      await openSchedule(
        tester,
        players: al(),
        events: [event('e1')],
        settings: const GroupSettings(allowMaybe: false),
      );
      tester.view.physicalSize = const Size(360, 1600);
      await tester.pumpAndSettle();
      expect(answer('Maybe'), findsNothing);
      expect(beside(), isTrue);

      await openSchedule(tester, players: al(), events: [event('e1')]);
      tester.view.physicalSize = const Size(360, 1600);
      await tester.pumpAndSettle();
      expect(answer('Maybe'), findsOneWidget);
      expect(beside(), isFalse);
    });

    testWidgets('guardians answer for each of their players on the row', (
      tester,
    ) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Emma Rivera',
                jerseyNumber: '7',
              ),
              Player(
                id: PlayerId('p2'),
                groupId: GroupId('a'),
                displayName: 'Liam Rivera',
              ),
            ])
            ..links.addAll(const [
              GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
              GuardianLink(
                playerId: PlayerId('p2'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
            ]);
      final rsvps = await openSchedule(
        tester,
        players: players,
        events: [event('e1')],
      );
      expect(find.text('Emma?'), findsOneWidget);
      expect(find.text('Liam?'), findsOneWidget);
      expect(answer('Going'), findsNWidgets(2));
      await tester.tap(answer('Going').first);
      await tester.pumpAndSettle();
      await tester.tap(answer("Can't go").last);
      await tester.pumpAndSettle();
      expect(
        {for (final r in rsvps.rsvps) r.participantId: r.status},
        {'p1': RsvpStatus.going, 'p2': RsvpStatus.notGoing},
      );
      // Emma's again clears hers only.
      await tester.tap(answer('Going').first);
      await tester.pumpAndSettle();
      expect(
        {for (final r in rsvps.rsvps) r.participantId: r.status},
        {'p2': RsvpStatus.notGoing},
      );
    });

    testWidgets('only where I can answer now: not past, canceled, or closed', (
      tester,
    ) async {
      final passed = DateTime.now().subtract(const Duration(hours: 1));
      await openSchedule(
        tester,
        basicGroup: true,
        events: [
          event('c', canceledAt: DateTime.now()),
          event('d', days: 2, title: 'Closed', rsvpDeadline: passed),
          event('p', days: -2, title: 'Last game'),
        ],
      );
      // Only the closed event keeps its row, to show my answer, which
      // can't change; the canceled one has none.
      expect(find.byType(RsvpChoice), findsOneWidget);
      expect(
        tester.widget<RsvpChoice>(find.byType(RsvpChoice)).onChanged,
        isNull,
      );
      await tester.tap(find.text('Past'));
      await tester.pumpAndSettle();
      expect(find.text('Last game'), findsOneWidget);
      expect(find.byType(RsvpChoice), findsNothing);
    });
  });

  group('who sees + (Q12, STORE-4)', () {
    testWidgets('only admins by default', (tester) async {
      await openSchedule(tester);
      expect(find.byTooltip('New event'), findsNothing);
      await openSchedule(tester, role: MemberRole.admin);
      expect(find.byTooltip('New event'), findsOneWidget);
    });

    testWidgets('members too when the team allows it', (tester) async {
      await openSchedule(
        tester,
        settings: const GroupSettings(membersCanCreateEvents: true),
      );
      expect(find.byTooltip('New event'), findsOneWidget);
    });

    testWidgets('full storage says why instead of opening the form', (
      tester,
    ) async {
      await openSchedule(tester, role: MemberRole.admin, storageFull: true);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.textContaining('Storage is full.'),
        ),
        findsOneWidget,
      );
    });
  });

  group('making events (SCHED-3)', () {
    testWidgets('a game fills in its title and opens when saved', (
      tester,
    ) async {
      final rsvps = await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Game'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Opponent'),
        'Eagles',
      );
      await tester.tap(find.text('Away'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Place name'),
        'Riverside Park',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final saved = rsvps.events.events.values.single;
      expect(saved.title, '@ Eagles');
      expect(saved.homeAway, HomeAway.away);
      expect(saved.location?.name, 'Riverside Park');
      // Off unless the team or the event turns them on.
      expect(saved.reminderOffsets, isEmpty);
      expect(saved.seriesId, isNull);
      expect(saved.rsvpEnabled, isTrue);
      expect(saved.notifyTeam, isTrue);
      // It stays out of the chat unless asked (owner's request 2026-11-10).
      expect(saved.postToChat, isFalse);
      // The event's page, "@" kept with the name by a no-break space (#74).
      expect(find.text('@\u00A0Eagles'), findsOneWidget);
      expect(find.text('Directions'), findsOneWidget);
    });

    testWidgets('a location note waits for a place, then saves with it and '
        'shows under it (#163)', (tester) async {
      final rsvps = await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      Finder noteBox() => find.widgetWithText(TextField, 'Location note');
      await moreOptions(tester);
      await tester.ensureVisible(noteBox());
      // No place yet: a note alone isn't one.
      expect(tester.widget<TextField>(noteBox()).enabled, isFalse);
      expect(find.text('Add a place or address first'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Address'),
        '100 River Rd',
      );
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(noteBox()).enabled, isTrue);
      expect(find.text('Add a place or address first'), findsNothing);
      await tester.enterText(noteBox(), '  Field 4 ');
      await tester.enterText(
        find.widgetWithText(TextField, 'Place name'),
        'Riverside Park',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = rsvps.events.events.values.single;
      expect(
        saved.location,
        const EventLocation(
          name: 'Riverside Park',
          address: '100 River Rd',
          note: 'Field 4',
        ),
      );
      // The event's page: the note under the place, the address below.
      expect(find.text('Field 4'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Field 4')).dy,
        lessThan(tester.getTopLeft(find.text('100 River Rd')).dy),
      );
    });

    testWidgets('editing keeps the location note, changes it, and takes it '
        'off with the place (#163)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event('e1').copyWith(
            location: const EventLocation(
              name: 'Riverside Park',
              address: '100 River Rd',
              note: 'Field 4',
            ),
          ),
        ],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Edit');
      final note = find.widgetWithText(TextField, 'Field 4');
      await tester.ensureVisible(note);
      await tester.enterText(note, 'Field 2');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.events['e1']!.location?.note, 'Field 2');
      expect(find.text('Field 2'), findsOneWidget);

      // No place, no note: the box waits again, and nothing is saved.
      await menu(tester, 'Edit');
      await tester.enterText(
        find.widgetWithText(TextField, 'Riverside Park'),
        '',
      );
      await tester.enterText(
        find.widgetWithText(TextField, '100 River Rd'),
        '',
      );
      await tester.pumpAndSettle();
      final box = find.widgetWithText(TextField, 'Location note');
      await tester.ensureVisible(box);
      expect(tester.widget<TextField>(box).enabled, isFalse);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.events['e1']!.location, isNull);
      expect(find.text('Field 2'), findsNothing);
    });

    testWidgets('RSVPs, Notify team, and Post to chat are checkboxes, and '
        'only Post to chat starts off', (tester) async {
      final rsvps = await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      await typeTitle(tester, 'Dinner');
      await moreOptions(tester);
      // An event goes in the chat only when its creator checks Post to
      // chat (owner's request 2026-11-10).
      for (final (label, on) in [
        ('Ask for RSVPs', true),
        ('Notify team', true),
        ('Post to chat', false),
      ]) {
        final box = find.widgetWithText(CheckboxListTile, label);
        await tester.ensureVisible(box);
        expect(tester.widget<CheckboxListTile>(box).value, on);
        await tester.tap(box);
        await tester.pumpAndSettle();
        expect(tester.widget<CheckboxListTile>(box).value, !on);
      }
      expect(find.byType(SwitchListTile), findsOneWidget); // All day
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = rsvps.events.events.values.single;
      expect(saved.rsvpEnabled, isFalse);
      expect(saved.notifyTeam, isFalse);
      expect(saved.postToChat, isTrue);
    });

    testWidgets('an all-day event offers only whole-day reminders, sent at '
        '6 PM', (tester) async {
      final rsvps = await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      await typeTitle(tester, 'Tournament');
      await moreOptions(tester);
      Finder chip(String label) => find.widgetWithText(FilterChip, label);
      // A timed event: every choice, and No reminders on (the default).
      await tester.ensureVisible(chip('15 min'));
      expect(chip('15 min'), findsOneWidget);
      expect(chip('2 h'), findsOneWidget);
      expect(
        tester
            .widgetList<FilterChip>(find.byType(FilterChip))
            .where((c) => c.selected)
            .map((c) => (c.label as Text).data),
        ['No reminders'],
      );
      await tester.tap(chip('1 h'));
      await tester.pumpAndSettle();
      await tester.tap(chip('1 day'));
      await tester.pumpAndSettle();
      final allDay = find.byType(SwitchListTile);
      await tester.ensureVisible(allDay);
      await tester.tap(allDay);
      await tester.pumpAndSettle();
      // All day: whole days only, and when they go out.
      expect(chip('15 min'), findsNothing);
      expect(chip('1 h'), findsNothing);
      expect(chip('1 day'), findsOneWidget);
      expect(chip('1 week'), findsOneWidget);
      expect(find.textContaining('At 6 PM the day before'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = rsvps.events.events.values.single;
      expect(saved.allDay, isTrue);
      // The hour picked before it was all day is dropped.
      expect(saved.reminderOffsets, [1440]);
    });

    testWidgets("the Place box offers the team's past places, and picking "
        'one fills in its address (#139)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          // Riverside Park, 100 River Rd, twice: the most used.
          event('e1'),
          event('e2', days: -7),
          event('e3', days: -3).copyWith(
            location: const EventLocation(
              name: 'Central Gym',
              address: '5 Main St',
            ),
          ),
        ],
      );
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      final place = find.widgetWithText(TextField, 'Place name');
      String text(String label) => tester
          .widget<TextField>(find.widgetWithText(TextField, label))
          .controller!
          .text;
      await tester.ensureVisible(place);
      // Only as chips over the box (#224) until it's in use.
      expect(find.widgetWithText(ActionChip, 'Central Gym'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Central Gym'), findsNothing);
      await tester.tap(place);
      await tester.pumpAndSettle();
      // Empty: every place, the most used first, each over its address.
      final offered = find
          .byType(ListTile)
          .evaluate()
          .where((e) => (e.widget as ListTile).leading is Icon);
      expect(
        [for (final e in offered) ((e.widget as ListTile).title! as Text).data]
            .where((t) => t == 'Riverside Park' || t == 'Central Gym'),
        ['Riverside Park', 'Central Gym'],
      );
      expect(find.text('100 River Rd'), findsOneWidget);
      // Typing narrows them.
      await tester.enterText(place, 'cen');
      await tester.pumpAndSettle();
      expect(find.text('Riverside Park'), findsNothing);
      await tester.tap(find.text('Central Gym'));
      await tester.pumpAndSettle();
      expect(text('Place name'), 'Central Gym');
      expect(text('Address'), '5 Main St');
      // Picked, the list is gone.
      expect(find.text('5 Main St'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = rsvps.events.events.values.firstWhere(
        (e) => !{'e1', 'e2', 'e3'}.contains(e.id.value),
      );
      expect(
        saved.location,
        const EventLocation(name: 'Central Gym', address: '5 Main St'),
      );
    });

    group('Find on Google Maps (#145, #164)', () {
      const school = FoundPlace(
        placeId: 'ChIJcentralms',
        name: 'Central Middle School',
        detail: 'Sullivan Road, Baton Rouge, LA, USA',
      );
      const house = FoundPlace(
        placeId: 'ChIJ11526',
        name: '11526 Sullivan Road',
        detail: 'Central, LA, USA',
        isAddress: true,
      );
      const central = (lat: 30.55, lng: -91.04);
      final place = find.widgetWithText(TextField, 'Place name');
      final address = find.widgetWithText(TextField, 'Address');
      final query = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'School, park, gym, or address',
      );
      String text(WidgetTester tester, String label) => tester
          .widget<TextField>(find.widgetWithText(TextField, label))
          .controller!
          .text;

      /// Opens Find on Google Maps from the form's button, or from the
      /// pinned place's search button.
      Future<void> openFind(WidgetTester tester) async {
        final button = find.text('Find on Google Maps');
        final again = find.byTooltip('Find a different place');
        final open = button.evaluate().isNotEmpty ? button : again;
        await tester.ensureVisible(open);
        await tester.pumpAndSettle();
        await tester.tap(open);
        await tester.pumpAndSettle();
      }

      /// Types [typed] in the search and waits out the pause and the
      /// search.
      Future<void> type(WidgetTester tester, String typed) async {
        await tester.enterText(query, typed);
        await tester.pump(PlaceField.pause);
        await tester.pumpAndSettle();
      }

      Event saved(FakeRsvpRepository rsvps) =>
          rsvps.events.events.values.single;

      testWidgets('a search of its own: a pick pins the event, the words '
          "typed name the place until it's named, the address is the "
          "coach's to type, and Directions opens it", (tester) async {
        final search = FakePlaceSearchRepository([school]);
        final links = FakeLinkOpener();
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
          linkOpener: links,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        // Nothing typed yet: what to type.
        expect(find.textContaining("Type a place's name"), findsOneWidget);
        // Location can't be asked for here: no row for it.
        expect(find.text('Find places near me'), findsNothing);
        await type(tester, 'Central Middle');
        expect(search.asked, ['Central Middle']);
        // Asked near nowhere.
        expect(search.nears, [null]);
        expect(find.text('Central Middle School'), findsOneWidget);
        expect(find.text('Google Maps'), findsOneWidget);
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        // The search has closed. Google's words show while the form is
        // open, and aren't copied: the place is named as it was typed.
        expect(query, findsNothing);
        expect(text(tester, 'Place name'), 'Central Middle');
        expect(text(tester, 'Address'), isEmpty);
        expect(find.text('Pinned on Google Maps'), findsOneWidget);
        expect(
          find.text(
            'Central Middle School · Sullivan Road, Baton Rouge, LA, USA',
          ),
          findsOneWidget,
        );
        // Why the address is empty, and what it's for.
        expect(
          find.textContaining('To show the address on the schedule'),
          findsOneWidget,
        );
        // Directions open that very place.
        await tester.tap(find.byTooltip('Open in Maps').first);
        await tester.pumpAndSettle();
        final maps = links.opened.single;
        expect(maps.host, 'www.google.com');
        expect(maps.queryParameters['query_place_id'], 'ChIJcentralms');
        expect(maps.queryParameters['query'], 'Central Middle');
        // The name is the coach's own, and changing it searches nothing.
        await tester.enterText(place, 'Home field');
        await tester.pump(PlaceField.pause);
        await tester.pumpAndSettle();
        expect(search.asked, hasLength(1));
        expect(find.text('Pinned on Google Maps'), findsOneWidget);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        // Saved: the coach's words and Google's place ID, nothing of
        // Google's own.
        expect(
          saved(rsvps).location,
          const EventLocation(name: 'Home field', placeId: 'ChIJcentralms'),
        );
      });

      testWidgets("a place that's named already keeps its name", (
        tester,
      ) async {
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: FakePlaceSearchRepository([school]),
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(place);
        await tester.enterText(place, 'Home field');
        await openFind(tester);
        await type(tester, 'central');
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        expect(text(tester, 'Place name'), 'Home field');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          saved(rsvps).location,
          const EventLocation(name: 'Home field', placeId: 'ChIJcentralms'),
        );
      });

      testWidgets('Find places near me asks once, and then what is near '
          'comes first, with how far each place is', (tester) async {
        final search = FakePlaceSearchRepository([school]);
        final location = FakeDeviceLocation(at: central);
        await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
          deviceLocation: location,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        // Not asked for until it's tapped.
        expect(location.asks, 0);
        expect(find.text('Find places near me'), findsOneWidget);
        expect(
          find.text("Uses your location to put what's close first"),
          findsOneWidget,
        );
        await type(tester, 'Central Middle');
        expect(search.nears, [null]);
        search.places = [
          const FoundPlace(
            placeId: 'ChIJcentralms',
            name: 'Central Middle School',
            detail: 'Sullivan Road, Baton Rouge, LA, USA',
            meters: 1616,
          ),
        ];
        await tester.tap(find.text('Find places near me'));
        await tester.pumpAndSettle();
        expect(location.asks, 1);
        // Asked again, near here, without more typing.
        expect(search.asked, ['Central Middle', 'Central Middle']);
        expect(search.nears.last, central);
        expect(find.text('Find places near me'), findsNothing);
        expect(find.text("What's near you comes first"), findsOneWidget);
        expect(find.text('1.0 mi'), findsOneWidget);
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        // Kept while the app is open: the next search is near here at
        // once, and nobody is asked again.
        await openFind(tester);
        expect(find.text('Find places near me'), findsNothing);
        await type(tester, 'Central Mid');
        expect(search.nears.last, central);
        expect(location.asks, 1);
      });

      testWidgets('once location is allowed, a search is near here without '
          'asking', (tester) async {
        final search = FakePlaceSearchRepository([school]);
        final location = FakeDeviceLocation(
          granted: LocationAccess.allowed,
          at: central,
        );
        await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
          deviceLocation: location,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        expect(find.text('Find places near me'), findsNothing);
        expect(find.text("What's near you comes first"), findsOneWidget);
        await type(tester, 'Central');
        expect(search.nears, [central]);
        expect(location.asks, 0);
      });

      testWidgets('location turned down: it says so, and the search still '
          'works', (tester) async {
        final search = FakePlaceSearchRepository([school]);
        final location = FakeDeviceLocation(at: central, allows: false);
        await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
          deviceLocation: location,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        await tester.tap(find.text('Find places near me'));
        await tester.pumpAndSettle();
        expect(location.asks, 1);
        expect(find.text('Find places near me'), findsNothing);
        expect(
          find.textContaining("Couldn't get your location"),
          findsOneWidget,
        );
        await type(tester, 'Central');
        expect(search.nears, [null]);
        expect(find.text('Central Middle School'), findsOneWidget);
      });

      testWidgets('a street address that was picked goes in the Address '
          'box, and goes again when another place is picked', (tester) async {
        final search = FakePlaceSearchRepository([house, school]);
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        await type(tester, '11526 Sul');
        await tester.tap(find.text('11526 Sullivan Road'));
        await tester.pumpAndSettle();
        // An address typed ahead is the coach's to keep, country left off.
        expect(text(tester, 'Address'), '11526 Sullivan Road, Central, LA');
        expect(text(tester, 'Place name'), isEmpty);
        expect(find.text('Pinned on Google Maps'), findsOneWidget);
        expect(
          find.textContaining('To show the address on the schedule'),
          findsNothing,
        );
        // Another place: that address was the last one's.
        await openFind(tester);
        await type(tester, 'Central Middle');
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        expect(text(tester, 'Address'), isEmpty);
        expect(text(tester, 'Place name'), 'Central Middle');
        // And back to the address, which keeps the name.
        await openFind(tester);
        await type(tester, '11526 Sul');
        await tester.tap(find.text('11526 Sullivan Road'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          saved(rsvps).location,
          const EventLocation(
            name: 'Central Middle',
            address: '11526 Sullivan Road, Central, LA',
            placeId: 'ChIJ11526',
          ),
        );
      });

      testWidgets('the Address box offers street addresses as one is '
          'typed, near here, and keeps the pin a place already has', (
        tester,
      ) async {
        final search = FakePlaceSearchRepository([house, school]);
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
          deviceLocation: FakeDeviceLocation(
            granted: LocationAccess.allowed,
            at: central,
          ),
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        await type(tester, 'Central Middle');
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        search.asked.clear();
        await tester.ensureVisible(address);
        await tester.tap(address);
        // Not an address yet: nothing asked.
        await tester.enterText(address, 'Sullivan');
        await tester.pump(PlaceField.pause);
        await tester.pumpAndSettle();
        expect(search.asked, isEmpty);
        await tester.enterText(address, '11526 Su');
        await tester.pump(PlaceField.pause);
        await tester.pumpAndSettle();
        // Addresses only, near here.
        expect(search.askedAddresses, ['11526 Su']);
        expect(search.nears.last, central);
        expect(find.text('Central Middle School'), findsNothing);
        await tester.tap(find.text('11526 Sullivan Road'));
        await tester.pumpAndSettle();
        expect(text(tester, 'Address'), '11526 Sullivan Road, Central, LA');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        // The school's pin stays: Directions go to the school.
        expect(
          saved(rsvps).location,
          const EventLocation(
            name: 'Central Middle',
            address: '11526 Sullivan Road, Central, LA',
            placeId: 'ChIJcentralms',
          ),
        );
      });

      testWidgets('an address picked under the Address box pins an event '
          'with no pin, and is looked for near here when that is allowed '
          'already', (tester) async {
        final search = FakePlaceSearchRepository([house]);
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
          deviceLocation: FakeDeviceLocation(
            granted: LocationAccess.allowed,
            at: central,
          ),
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(address);
        await tester.tap(address);
        await tester.enterText(address, '11526 Su');
        await tester.pump(PlaceField.pause);
        await tester.pumpAndSettle();
        // Find on Google Maps was never opened, and it's near here still.
        expect(search.nears.single, central);
        await tester.tap(find.text('11526 Sullivan Road'));
        await tester.pumpAndSettle();
        expect(find.text('Pinned on Google Maps'), findsOneWidget);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          saved(rsvps).location,
          const EventLocation(
            address: '11526 Sullivan Road, Central, LA',
            placeId: 'ChIJ11526',
          ),
        );
      });

      testWidgets('the Address box never asks for the location itself', (
        tester,
      ) async {
        final search = FakePlaceSearchRepository([house]);
        final device = FakeDeviceLocation(at: central);
        await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
          deviceLocation: device,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(address);
        await tester.tap(address);
        await tester.enterText(address, '11526 Su');
        await tester.pump(PlaceField.pause);
        await tester.pumpAndSettle();
        expect(search.askedAddresses, ['11526 Su']);
        expect(search.nears.single, isNull);
        expect(device.asks, 0);
        expect(find.text('11526 Sullivan Road'), findsOneWidget);
      });

      testWidgets('the pin comes off with its button, and a pin alone is '
          'enough to save', (tester) async {
        final search = FakePlaceSearchRepository([school]);
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        await type(tester, 'cent');
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Take the pin off'));
        await tester.pumpAndSettle();
        expect(find.text('Pinned on Google Maps'), findsNothing);
        // The button is back.
        await openFind(tester);
        await type(tester, 'centr');
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        // The words cleared: the pin alone.
        await tester.enterText(place, '');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          saved(rsvps).location,
          const EventLocation(placeId: 'ChIJcentralms'),
        );
      });

      testWidgets("an event's pin shows when it's edited, and on its page, "
          'whose Directions open the place', (tester) async {
        final links = FakeLinkOpener();
        await openSchedule(
          tester,
          role: MemberRole.admin,
          events: [
            event(
              'e1',
            ).copyWith(location: const EventLocation(placeId: 'ChIJcentralms')),
          ],
          linkOpener: links,
        );
        await openDetails(tester, 'Practice');
        // No words of the coach's own: it says it's pinned.
        expect(find.text('Pinned on Google Maps'), findsOneWidget);
        await tester.tap(find.text('Directions'));
        await tester.pumpAndSettle();
        expect(
          links.opened.single.queryParameters['query_place_id'],
          'ChIJcentralms',
        );
        await menu(tester, 'Edit');
        await tester.scrollUntilVisible(
          find.text('Pinned on Google Maps'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Pinned on Google Maps'), findsOneWidget);
        // In place of the button, with a search of its own.
        expect(find.text('Find on Google Maps'), findsNothing);
        expect(find.byTooltip('Find a different place'), findsOneWidget);
      });

      testWidgets("the team's places come first in the search, and one "
          'Google finds again brings its name and address', (tester) async {
        final search = FakePlaceSearchRepository([
          const FoundPlace(
            placeId: 'ChIJgym',
            name: 'Central Community Gymnasium',
            detail: 'Main Street, Baton Rouge, LA, USA',
          ),
          school,
        ]);
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          events: [
            event('e1', days: -7).copyWith(
              location: const EventLocation(
                name: 'The gym',
                address: '5 Main St, Baton Rouge, LA',
                placeId: 'ChIJgym',
              ),
            ),
            event('e2', days: -3).copyWith(
              location: const EventLocation(
                name: 'Riverside Park',
                address: '100 River Rd',
              ),
            ),
          ],
          placeSearch: search,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        // Before anything is typed: the places used before.
        expect(find.text('Used before'), findsOneWidget);
        expect(find.widgetWithText(ListTile, 'The gym'), findsOneWidget);
        expect(find.widgetWithText(ListTile, 'Riverside Park'), findsOneWidget);
        expect(search.asked, isEmpty);
        // Google finds the gym under its own name: it's the team's gym.
        await type(tester, 'Central');
        expect(find.text('Used before'), findsNothing);
        await tester.tap(find.text('Central Community Gymnasium'));
        await tester.pumpAndSettle();
        expect(text(tester, 'Place name'), 'The gym');
        expect(text(tester, 'Address'), '5 Main St, Baton Rouge, LA');
        expect(find.text('Pinned on Google Maps'), findsOneWidget);
        // One of the team's own, picked from the list.
        await openFind(tester);
        await tester.tap(find.text('Riverside Park'));
        await tester.pumpAndSettle();
        expect(text(tester, 'Place name'), 'Riverside Park');
        expect(text(tester, 'Address'), '100 River Rd');
        // It had no pin, so the event has none.
        expect(find.text('Pinned on Google Maps'), findsNothing);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          rsvps.events.events.values
              .firstWhere((e) => !{'e1', 'e2'}.contains(e.id.value))
              .location,
          const EventLocation(name: 'Riverside Park', address: '100 River Rd'),
        );
      });

      testWidgets("a search that can't be done says why, and the form "
          'still takes a place typed by hand', (tester) async {
        final search = FakePlaceSearchRepository([school])
          ..failure = const RateLimited('place-search-cap');
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        await type(tester, 'cent');
        expect(tester.takeException(), isNull);
        expect(search.asked, hasLength(1));
        expect(find.text('Central Middle School'), findsNothing);
        expect(find.text('Google Maps'), findsNothing);
        expect(
          find.textContaining("Place search has reached today's limit"),
          findsOneWidget,
        );
        // Anything else that goes wrong: try again, or type it.
        search.failure = const Offline('no connection');
        await type(tester, 'centr');
        expect(find.textContaining("Couldn't search just now"), findsOneWidget);
        // Nothing found at all.
        search
          ..failure = null
          ..places = [];
        await type(tester, 'centra');
        expect(find.textContaining('Nothing found'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Pinned on Google Maps'), findsNothing);
        await tester.ensureVisible(place);
        await tester.enterText(place, 'Central Gym');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(rsvps.events.calls, ['create']);
        expect(saved(rsvps).location, const EventLocation(name: 'Central Gym'));
      });

      // The address Google has for a pinned place, shown and never saved
      // (#165).
      const schoolAddress = PlaceAddress(
        full: '11526 Sullivan Rd, Baton Rouge, LA 70818',
        short: '11526 Sullivan Rd, Baton Rouge',
      );
      final fromGoogle = find.textContaining(
        'To show a different address, type it here.',
        findRichText: true,
      );
      String? hint(WidgetTester tester) =>
          tester.widget<TextField>(address).decoration?.hintText;

      testWidgets("a picked place's address from Google shows in the empty "
          'Address box at once, and only the pin is saved', (tester) async {
        final search = FakePlaceSearchRepository([school])
          ..addresses[school.placeId] = schoolAddress;
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        // No pin yet: nothing to ask Google.
        expect(search.lookedUp, isEmpty);
        expect(hint(tester), isNull);
        await openFind(tester);
        await type(tester, 'Central Middle');
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        expect(search.lookedUp, [school.placeId]);
        // In the box, whole, with whose it is under it; the box's own
        // text is still the coach's to type.
        expect(text(tester, 'Address'), '');
        expect(hint(tester), schoolAddress.full);
        expect(find.text(schoolAddress.full), findsOneWidget);
        expect(fromGoogle, findsOneWidget);
        // Google's name leads that line as a span of it, scaled once with
        // the person's text size, not as a widget in it, which was scaled
        // twice (#188).
        final helper = tester.widget<RichText>(fromGoogle);
        expect(
          helper.text.toPlainText(),
          startsWith('Google\u00A0Maps  ·  To show'),
        );
        var widgetSpans = 0;
        helper.text.visitChildren((span) {
          if (span is WidgetSpan) widgetSpans++;
          return true;
        });
        expect(widgetSpans, 0);
        expect(find.textContaining('Directions open the pin'), findsNothing);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        // Google's address isn't saved: the pin is.
        expect(
          saved(rsvps).location,
          EventLocation(name: 'Central Middle', placeId: school.placeId),
        );
        // The event's page, opened on saving, shows it from the same lookup.
        expect(
          find.textContaining(schoolAddress.short, findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Google Maps'), findsOneWidget);
        expect(search.lookedUp, [school.placeId]);
      });

      testWidgets("an address typed in the box is the coach's: it's saved "
          "and shown, and Google's comes back when it's cleared", (
        tester,
      ) async {
        final search = FakePlaceSearchRepository([school])
          ..addresses[school.placeId] = schoolAddress;
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        await type(tester, 'Central Middle');
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        expect(hint(tester), schoolAddress.full);
        await tester.enterText(address, 'Gym door, 1 Wildcat Way');
        await tester.pumpAndSettle();
        expect(hint(tester), isNull);
        expect(fromGoogle, findsNothing);
        expect(find.text('Google Maps'), findsNothing);
        // Cleared: Google's again.
        await tester.enterText(address, '');
        await tester.pumpAndSettle();
        expect(hint(tester), schoolAddress.full);
        expect(fromGoogle, findsOneWidget);
        await tester.enterText(address, 'Gym door, 1 Wildcat Way');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          saved(rsvps).location,
          EventLocation(
            name: 'Central Middle',
            address: 'Gym door, 1 Wildcat Way',
            placeId: school.placeId,
          ),
        );
        // The event's page shows the coach's, with no credit to Google.
        expect(find.text('Gym door, 1 Wildcat Way'), findsOneWidget);
        expect(
          find.textContaining(schoolAddress.short, findRichText: true),
          findsNothing,
        );
        expect(find.text('Google Maps'), findsNothing);
      });

      testWidgets("when Google can't be asked, or has no address, the box "
          'says to type it', (tester) async {
        final search = FakePlaceSearchRepository([school])
          ..addressFailure = const RateLimited('place-address-cap');
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          placeSearch: search,
        );
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        await openFind(tester);
        await type(tester, 'Central Middle');
        await tester.tap(find.text('Central Middle School'));
        await tester.pumpAndSettle();
        expect(search.lookedUp, [school.placeId]);
        expect(hint(tester), isNull);
        expect(fromGoogle, findsNothing);
        expect(find.textContaining('Directions open the pin'), findsOneWidget);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          saved(rsvps).location,
          EventLocation(name: 'Central Middle', placeId: school.placeId),
        );
        // The event's page is as before #165: the place, no address.
        expect(find.textContaining('Central Middle'), findsWidgets);
        expect(find.text('Google Maps'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets("a parent sees a pinned place's address from Google on "
          "the event's page, not on the schedule's cards, and an event with "
          "an address of the coach's own asks Google nothing", (tester) async {
        final search = FakePlaceSearchRepository()
          ..addresses['ChIJcentralms'] = schoolAddress;
        await openSchedule(
          tester,
          events: [
            // Pinned, named by the coach, no address typed.
            event('e1').copyWith(
              location: const EventLocation(
                name: 'Central Middle',
                placeId: 'ChIJcentralms',
                note: 'Field 2',
              ),
            ),
            // Only a pin, at the same place: one lookup for both.
            event(
              'e2',
              days: 2,
              title: 'Scrimmage',
            ).copyWith(location: const EventLocation(placeId: 'ChIJcentralms')),
            // Pinned, with the coach's own address.
            event('e3', days: 3, title: 'Game').copyWith(
              location: const EventLocation(
                name: 'The gym',
                address: '5 Main St',
                placeId: 'ChIJgym',
              ),
            ),
            // No pin at all.
            event(
              'e4',
              days: 4,
              title: 'Party',
            ).copyWith(location: const EventLocation(name: "Sam's house")),
          ],
          placeSearch: search,
        );
        // The cards have no address, Google's or the coach's, so nothing
        // is asked of Google for them (#188; the owner, 2026-12-11: "If
        // they want to look at the address and/or google maps they can
        // click on the card and go to the event page where all that
        // lives."). The coach's note keeps its line.
        expect(search.lookedUp, isEmpty);
        expect(
          find.textContaining(schoolAddress.short, findRichText: true),
          findsNothing,
        );
        expect(find.text('Google Maps'), findsNothing);
        expect(find.text('Field 2'), findsOneWidget);
        expect(find.text('5 Main St'), findsNothing);
        // The event's page: the whole address in a block of its own, with
        // Google's name under it.
        await tester.tap(find.text('Practice'));
        await tester.pumpAndSettle();
        expect(find.text(schoolAddress.full), findsOneWidget);
        expect(
          find.bySemanticsLabel(
            'Address from Google Maps: ${schoolAddress.full}',
          ),
          findsOneWidget,
        );
        expect(find.text('Google Maps', findRichText: true), findsWidgets);
        await tester.pageBack();
        await tester.pumpAndSettle();
        // The gym's page has the coach's address, and nothing of Google's.
        await tester.tap(find.text('Game'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Address: 5 Main St'), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('^Address from Google Maps')),
          findsNothing,
        );
        expect(search.lookedUp, ['ChIJcentralms']);
      });
    });

    testWidgets("an event's times are picked on a dial of five-minute "
        'marks (#144)', (tester) async {
      await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      final starts = find.widgetWithText(ListTile, 'Starts');
      await tester.ensureVisible(starts);
      await tester.tap(starts);
      await tester.pumpAndSettle();
      expect(find.byType(EventTimePicker), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(RegExp('^Select minutes')));
      await tester.pumpAndSettle();
      // Every five minutes is on the dial, and nothing between.
      final picker = find.byType(EventTimePicker);
      Finder mark(String minute) =>
          find.descendant(of: picker, matching: find.text(minute));
      expect(mark('05'), findsOneWidget);
      expect(mark('35'), findsOneWidget);
      expect(mark('33'), findsNothing);
      await tester.tap(mark('35'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: starts, matching: find.textContaining(':35')),
        findsOneWidget,
      );
    });

    testWidgets('No reminders is a choice, the default, and clears the '
        'times picked', (tester) async {
      final rsvps = await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      // A team's new event is a Practice until another is picked (#138).
      expect(titlePicked(tester), TitleChoice.practice);
      await moreOptions(tester);
      Finder chip(String label) => find.widgetWithText(FilterChip, label);
      bool on(String label) => tester.widget<FilterChip>(chip(label)).selected;
      await tester.ensureVisible(chip('No reminders'));
      expect(on('No reminders'), isTrue);
      await tester.tap(chip('1 h'));
      await tester.pumpAndSettle();
      await tester.tap(chip('1 day'));
      await tester.pumpAndSettle();
      expect(on('No reminders'), isFalse);
      await tester.tap(chip('No reminders'));
      await tester.pumpAndSettle();
      expect(on('No reminders'), isTrue);
      expect(on('1 h'), isFalse);
      expect(on('1 day'), isFalse);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.events.values.single.reminderOffsets, isEmpty);
    });

    testWidgets("an older all-day event's hour reminder shows, and edits, "
        'as the evening before at 6 PM', (tester) async {
      final start = ZonedTime.instantOf(zone, addDays(today(), 3), 0);
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event('t').copyWith(
            title: 'Tournament',
            allDay: true,
            startAt: start,
            endAt: start.add(const Duration(days: 1)),
            reminderOffsets: const [60, 2880],
          ),
        ],
      );
      await openDetails(tester, 'Tournament');
      expect(
        find.text('Reminders 1 day and 2 days before, at 6 PM'),
        findsOneWidget,
      );
      await menu(tester, 'Edit');
      expect(
        tester
            .widgetList<FilterChip>(find.byType(FilterChip))
            .where((c) => c.selected)
            .map((c) => (c.label as Text).data),
        ['1 day', '2 days'],
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.events['t']!.reminderOffsets, [1440, 2880]);
    });

    testWidgets('weekly practices with a skipped date make one series', (
      tester,
    ) async {
      // In the morning, so the new event starts today (from 6 PM it's
      // tomorrow, #17).
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        clock: () => ZonedTime.instantOf(zone, today(), 10 * 60),
      );
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      // A team's new event is a Practice until another is picked (#138).
      expect(titlePicked(tester), TitleChoice.practice);
      await tester.tap(find.text("Doesn't repeat"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weekly').last);
      await tester.pumpAndSettle();
      // Today's weekday, for 8 weeks.
      expect(find.textContaining('8 practices · '), findsOneWidget);
      final chips = find.byType(ActionChip);
      expect(chips, findsNWidgets(8));
      await tester.ensureVisible(chips.at(1));
      await tester.tap(chips.at(1));
      await tester.pumpAndSettle();
      expect(find.textContaining('7 practices · '), findsOneWidget);
      expect(find.text('Skipped'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final repo = rsvps.events;
      expect(repo.calls, ['createSeries 7']);
      expect(repo.lastTemplate?.title, 'Practice');
      expect(repo.lastTemplate?.startTime, '18:00');
      // No card in the chat unless Post to chat is checked; the team still
      // hears (owner's request 2026-11-10).
      expect(repo.lastTemplate?.postToChat, isFalse);
      expect(repo.lastTemplate?.notifyTeam, isTrue);
      expect(repo.series.values.single.recurrence.skipDates, [
        dateKey(addDays(today(), 7)),
      ]);
      expect(find.text('Added 7 practices.'), findsOneWidget);
    });

    testWidgets('closing after typing asks first', (tester) async {
      await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      await typeTitle(tester, 'Half');
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this event?'), findsOneWidget);
    });

    // #17: a save that doesn't fail out of sight.
    TextField field(WidgetTester tester, String label) =>
        tester.widget<TextField>(find.widgetWithText(TextField, label));

    /// Whether [label]'s field is on screen.
    bool onScreen(WidgetTester tester, String label) {
      final found = find.widgetWithText(TextField, label);
      // Scrolled far enough away, the list lets it go.
      if (found.evaluate().isEmpty) return false;
      final rect = tester.getRect(found);
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      return rect.top >= 0 && rect.bottom <= size.height;
    }

    testWidgets('on a group, a Practice, Meeting or Social left untitled '
        'saves as its type, which the Title field shows, following the type '
        '(#17)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        basicGroup: true,
      );
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      // A group's title is typed, as it always was (#138).
      expect(titleList, findsNothing);
      expect(field(tester, 'Title').decoration?.hintText, 'Practice');
      await tester.tap(find.text('Meeting'));
      await tester.pumpAndSettle();
      expect(field(tester, 'Title').decoration?.hintText, 'Meeting');
      // Other still needs one: no hint, and Save says so.
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      expect(field(tester, 'Title').decoration?.hintText, isNull);
      await tester.tap(find.text('Social'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.events.values.single.title, 'Social');
    });

    group("a team's title is picked from a list (#138)", () {
      Finder typeChip(String label) => find.widgetWithText(ChoiceChip, label);
      bool chipOn(WidgetTester tester, String label) =>
          tester.widget<ChoiceChip>(typeChip(label)).selected;

      Future<FakeRsvpRepository> newEvent(WidgetTester tester) async {
        final rsvps = await openSchedule(tester, role: MemberRole.admin);
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        return rsvps;
      }

      Future<Event> save(WidgetTester tester, FakeRsvpRepository rsvps) async {
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        return rsvps.events.events.values.single;
      }

      testWidgets('Practice, Game, Scrimmage, Meeting and Other, with no '
          'box to type in until Other', (tester) async {
        final rsvps = await newEvent(tester);
        expect(titlePicked(tester), TitleChoice.practice);
        expect(find.widgetWithText(TextField, 'Title'), findsNothing);
        expect(titleBox, findsNothing);
        await tester.tap(titleList);
        await tester.pumpAndSettle();
        // The open list's rows (the box itself shows the one picked).
        final rows = tester
            .widgetList<DropdownMenuItem<TitleChoice>>(
              find.byType(DropdownMenuItem<TitleChoice>),
            )
            .map((item) => (item.child as Text).data);
        expect(rows.toSet().toList(), [
          'Practice',
          'Game',
          'Scrimmage',
          'Meeting',
          'Other',
        ]);
        await tester.tap(find.text('Meeting').last);
        await tester.pumpAndSettle();
        // The type follows the title.
        expect(chipOn(tester, 'Meeting'), isTrue);
        final saved = await save(tester, rsvps);
        expect(saved.title, 'Meeting');
        expect(saved.type, EventType.meeting);
      });

      testWidgets('a Game is "Game" until it has an opponent, then "vs. '
          'Eagles", which the list says', (tester) async {
        final rsvps = await newEvent(tester);
        await pickTitle(tester, 'Game');
        expect(chipOn(tester, 'Game'), isTrue);
        expect(find.textContaining('Shows as'), findsNothing);
        await tester.enterText(
          find.widgetWithText(TextField, 'Opponent'),
          'Eagles',
        );
        await tester.pumpAndSettle();
        expect(find.text('Shows as “vs. Eagles”'), findsOneWidget);
        final saved = await save(tester, rsvps);
        expect(saved.title, 'vs. Eagles');
        expect(saved.type, EventType.game);
      });

      testWidgets('a Game without an opponent saves as "Game"', (tester) async {
        final rsvps = await newEvent(tester);
        await pickTitle(tester, 'Game');
        final saved = await save(tester, rsvps);
        expect(saved.title, 'Game');
        expect(saved.type, EventType.game);
      });

      testWidgets('a Scrimmage is its own type, with an opponent, home or '
          'away, and an arrival time, as a game has (#183)', (tester) async {
        final rsvps = await newEvent(tester);
        // A practice has none of them.
        expect(find.widgetWithText(TextField, 'Opponent'), findsNothing);
        expect(arrival, findsNothing);
        await pickTitle(tester, 'Scrimmage');
        expect(chipOn(tester, 'Scrimmage'), isTrue);
        expect(chipOn(tester, 'Game'), isFalse);
        await tester.enterText(
          find.widgetWithText(TextField, 'Opponent'),
          'Eagles',
        );
        await tester.tap(find.text('Away'));
        await tester.pumpAndSettle();
        expect(find.text('Shows as “Scrimmage @ Eagles”'), findsOneWidget);
        await tester.ensureVisible(arrival);
        await tester.tap(arrival);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Arrive 30 min early').last);
        await tester.pumpAndSettle();
        final saved = await save(tester, rsvps);
        expect(saved.title, 'Scrimmage @ Eagles');
        expect(saved.type, EventType.scrimmage);
        expect(saved.opponent, 'Eagles');
        expect(saved.homeAway, HomeAway.away);
        expect(saved.arriveMinutesBefore, 30);
      });

      testWidgets('the Scrimmage chip picks Scrimmage on the list, and '
          'Game picks Game, keeping the opponent (#183)', (tester) async {
        final rsvps = await newEvent(tester);
        await tester.tap(typeChip('Scrimmage'));
        await tester.pumpAndSettle();
        expect(titlePicked(tester), TitleChoice.scrimmage);
        await tester.enterText(
          find.widgetWithText(TextField, 'Opponent'),
          'Eagles',
        );
        await tester.pumpAndSettle();
        expect(find.text('Shows as “Scrimmage vs. Eagles”'), findsOneWidget);
        await tester.tap(typeChip('Game'));
        await tester.pumpAndSettle();
        expect(titlePicked(tester), TitleChoice.game);
        final saved = await save(tester, rsvps);
        expect(saved.title, 'vs. Eagles');
        expect(saved.type, EventType.game);
        expect(saved.opponent, 'Eagles');
      });

      testWidgets('Other shows a box for the title, and needs one', (
        tester,
      ) async {
        final rsvps = await newEvent(tester);
        await pickTitle(tester, 'Other');
        expect(chipOn(tester, 'Other'), isTrue);
        // The box is there, with the cursor in it.
        expect(tester.widget<TextField>(titleBox).focusNode?.hasFocus, isTrue);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(rsvps.events.calls, isEmpty);
        expect(
          tester.widget<TextField>(titleBox).decoration?.errorText,
          'Add a title',
        );
        await tester.enterText(titleBox, 'Picture day');
        final saved = await save(tester, rsvps);
        expect(saved.title, 'Picture day');
        expect(saved.type, EventType.other);
      });

      testWidgets('the type chips move the list, but not off Other, so a '
          'game can have its own name', (tester) async {
        final rsvps = await newEvent(tester);
        await tester.tap(typeChip('Meeting'));
        await tester.pumpAndSettle();
        expect(titlePicked(tester), TitleChoice.meeting);
        await tester.tap(typeChip('Game'));
        await tester.pumpAndSettle();
        expect(titlePicked(tester), TitleChoice.game);
        // A Social isn't on the list: it's an Other, titled "Social"
        // unless it's named.
        await tester.tap(typeChip('Social'));
        await tester.pumpAndSettle();
        expect(titlePicked(tester), TitleChoice.other);
        expect(
          tester.widget<TextField>(titleBox).decoration?.hintText,
          'Social',
        );
        await tester.enterText(titleBox, 'Championship');
        await tester.tap(typeChip('Game'));
        await tester.pumpAndSettle();
        expect(titlePicked(tester), TitleChoice.other);
        final saved = await save(tester, rsvps);
        expect(saved.title, 'Championship');
        expect(saved.type, EventType.game);
      });

      testWidgets('an event opens on its own title: a named one on Other '
          'with the name, a scrimmage on Scrimmage', (tester) async {
        final scrimmage = event(
          'e2',
          days: 2,
          title: 'Scrimmage vs. Eagles',
          type: EventType.scrimmage,
        ).copyWith(opponent: 'Eagles');
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          events: [
            event('e1', title: 'Hitting practice'),
            scrimmage,
          ],
        );
        await openDetails(tester, 'Hitting practice');
        await menu(tester, 'Edit');
        expect(titlePicked(tester), TitleChoice.other);
        expect(
          tester.widget<TextField>(titleBox).controller?.text,
          'Hitting practice',
        );
        // It's still a practice, and saving changes nothing of it.
        expect(chipOn(tester, 'Practice'), isTrue);
        await tester.enterText(
          find.widgetWithText(TextField, 'Notes'),
          'Bring a bat',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(rsvps.events.events['e1']!.title, 'Hitting practice');
        expect(rsvps.events.events['e1']!.type, EventType.practice);

        unawaited(
          GoRouter.of(tester.element(find.byType(Navigator).first))
              .push('/g/a/schedule/e/e2/edit'),
        );
        await tester.pumpAndSettle();
        expect(titlePicked(tester), TitleChoice.scrimmage);
        // A new opponent renames it.
        await tester.enterText(
          find.widgetWithText(TextField, 'Opponent'),
          'Hawks',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(rsvps.events.events['e2']!.title, 'Scrimmage vs. Hawks');
        expect(rsvps.events.events['e2']!.type, EventType.scrimmage);
      });
    });

    testWidgets('Save goes to the field with the problem: it scrolls there, '
        'puts the cursor in it, and says what is wrong (#17)', (tester) async {
      // A phone, where the form with More options open (#224) is over two
      // screens long.
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        size: const Size(390, 844),
      );
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      // The form's own list, outside its fields' scrolling.
      final form = find
          .descendant(
            of: find.byType(EventFormScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      await moreOptions(tester);
      // Down at the end, the title is out of sight.
      await tester.scrollUntilVisible(
        find.text('Post to chat'),
        300,
        scrollable: form,
      );
      expect(onScreen(tester, 'What is it?'), isFalse);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text('Add a title'),
        ),
        findsOneWidget,
      );
      expect(onScreen(tester, 'What is it?'), isTrue);
      expect(field(tester, 'What is it?').focusNode?.hasFocus, isTrue);
      await tester.enterText(titleBox, 'Fun');
      // Too long, as an old event or a paste could be: each field in turn.
      for (final (label, max) in [
        ('Place name', Limits.locationNameMax),
        ('Address', Limits.locationAddressMax),
        ('Notes', Limits.eventNotesMax),
      ]) {
        await tester.scrollUntilVisible(
          find.text('Title'),
          -300,
          scrollable: form,
        );
        field(tester, label).controller!.text = 'x' * (max + 1);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(onScreen(tester, label), isTrue, reason: label);
        expect(field(tester, label).focusNode?.hasFocus, isTrue, reason: label);
        field(tester, label).controller!.text = '';
      }
      expect(rsvps.events.calls, isEmpty);
    });

    testWidgets('fields show no counter until they are 80% full (#17)', (
      tester,
    ) async {
      await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      expect(find.textContaining(RegExp(r'^\d+/\d+$')), findsNothing);
      const max = Limits.eventTitleMax;
      // A team types a title only under Other (#138).
      await pickTitle(tester, 'Other');
      final title = titleBox;
      await tester.enterText(title, 'x' * (max * 0.8 - 1).ceil());
      await tester.pump();
      expect(find.textContaining(RegExp(r'^\d+/\d+$')), findsNothing);
      await tester.enterText(title, 'x' * (max * 0.8).ceil());
      await tester.pump();
      expect(find.text('${(max * 0.8).ceil()}/$max'), findsOneWidget);
    });

    testWidgets("from 6 PM in the team's zone a new event starts tomorrow "
        '(#17)', (tester) async {
      final now = ZonedTime.instantOf(zone, today(), 18 * 60);
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        clock: () => now,
      );
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      // Not in the past, so nothing to ask.
      expect(find.text('This is in the past. Save anyway?'), findsNothing);
      expect(
        rsvps.events.events.values.single.startAt,
        ZonedTime.instantOf(zone, addDays(today(), 1), 18 * 60),
      );
    });

    testWidgets("a coach away on a trip still makes 6 PM in the team's "
        "time, not the phone's (#150)", (tester) async {
      // The phone is in Honolulu, four or five hours behind the team in
      // Chicago; it's 10 AM in Chicago.
      final now = ZonedTime.instantOf(zone, today(), 10 * 60);
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        clock: () => now,
        timeZones: const FixedTimeZones('Pacific/Honolulu'),
      );
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      // The form's times are the team's, and it says so.
      final starts = find.widgetWithText(ListTile, 'Starts');
      expect(
        find.descendant(of: starts, matching: find.textContaining('6:00')),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(ListTile, 'Central Time (Chicago)'),
        findsOneWidget,
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = rsvps.events.events.values.single;
      expect(saved.timeZone, zone);
      expect(saved.startAt, ZonedTime.instantOf(zone, today(), 18 * 60));
      // Its page gives the team's 6 PM, and the coach's own time beside it.
      unawaited(
        GoRouter.of(tester.element(find.byType(Navigator).first))
            .push('/g/a/schedule/e/${saved.id.value}'),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          RegExp(r'^6:00\sPM C[SD]T · [12]:00\sPM your time$'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('saving a new event that has already started asks first, '
        "and editing a past one doesn't (#17)", (tester) async {
      // The form opens at 10 AM and is saved at 8 PM, after today's 6 PM.
      var now = ZonedTime.instantOf(zone, today(), 10 * 60);
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        clock: () => now,
        events: [event('old', days: -7, title: 'Scrimmage')],
      );
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      now = ZonedTime.instantOf(zone, today(), 20 * 60);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('This is in the past. Save anyway?'), findsOneWidget);
      // Change date goes to the date, and opens its picker.
      await tester.tap(find.text('Change date'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.text('Cancel'),
        ),
      );
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, isEmpty);
      // Past events are allowed: Save anyway saves it.
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save anyway'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['create']);

      // Fixing last week's notes asks nothing.
      unawaited(
        GoRouter.of(tester.element(find.byType(Navigator).first))
            .push('/g/a/schedule/e/old/edit'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit event'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Notes'),
        'Bring water',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('This is in the past. Save anyway?'), findsNothing);
      expect(rsvps.events.calls, ['create', 'update old']);
    });

    /// Opens [title]'s form, and picks the day [days] from today for it.
    Future<void> moveTo(WidgetTester tester, String title, int days) async {
      await openDetails(tester, title);
      await menu(tester, 'Edit');
      await tester.tap(
        find.ancestor(of: find.text('Date'), matching: find.byType(ListTile)),
      );
      await tester.pumpAndSettle();
      final day = addDays(today(), days);
      tester
          .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
          .onDateChanged(DateTime(day.year, day.month, day.day));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    testWidgets('a game moved a week takes its RSVP deadline along (#236)', (
      tester,
    ) async {
      // Answers are due two days before, at 8:00 PM.
      DateTime due(int days) =>
          ZonedTime.instantOf(zone, addDays(today(), days - 2), 20 * 60);
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event(
            'e1',
            title: 'vs. Eagles',
            type: EventType.game,
            days: 10,
            hour: 19,
            rsvpDeadline: due(10),
          ),
        ],
      );
      await moveTo(tester, 'vs. Eagles', 17);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['update e1']);
      final saved = rsvps.events.events['e1']!;
      expect(
        saved.startAt,
        ZonedTime.instantOf(zone, addDays(today(), 17), 19 * 60),
      );
      expect(saved.rsvpDeadline, due(17));
    });

    testWidgets('moved so near that its deadline has gone by, a game says so '
        'before it saves (#236)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event(
            'e1',
            title: 'vs. Eagles',
            type: EventType.game,
            days: 10,
            hour: 19,
            rsvpDeadline: ZonedTime.instantOf(
              zone,
              addDays(today(), 8),
              20 * 60,
            ),
          ),
        ],
      );
      // To tomorrow: answers would have been due yesterday.
      await moveTo(tester, 'vs. Eagles', 1);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, isEmpty);
      expect(
        find.text(
          'The RSVP deadline moved with the date and has already passed. '
          'Pick a new one, or clear it.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Remove deadline'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['update e1']);
      expect(rsvps.events.events['e1']!.rsvpDeadline, isNull);
    });

    testWidgets("an evening game's deadline opens on the day before it, and "
        'saves (#236)', (tester) async {
      // 7:00 PM in Chicago is the next day in UTC.
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event(
            'e1',
            title: 'vs. Eagles',
            type: EventType.game,
            days: 10,
            hour: 19,
          ),
        ],
      );
      await openDetails(tester, 'vs. Eagles');
      await menu(tester, 'Edit');
      final none = find.text('No deadline');
      await tester.ensureVisible(none);
      await tester.tap(none);
      await tester.pumpAndSettle();
      final before = addDays(today(), 9);
      expect(
        tester
            .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
            .initialDate,
        DateTime(before.year, before.month, before.day),
      );
      // Its day, then the game's own time.
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['update e1']);
      expect(
        rsvps.events.events['e1']!.rsvpDeadline,
        ZonedTime.instantOf(zone, before, 19 * 60),
      );
    });

    testWidgets('Duplicate copies all but the date, which must be picked', (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1', title: 'vs. Eagles', type: EventType.game)],
      );
      await openDetails(tester, 'vs. Eagles');
      await menu(tester, 'Duplicate');
      expect(find.text('Pick a date'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'vs. Eagles'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, isEmpty);
      expect(find.text('Pick a date'), findsWidgets);
    });

    testWidgets("duplicating last week's game takes a new date and opponent "
        '(SCHED-3 acceptance)', (tester) async {
      final original = event(
        'e1',
        days: -7,
        title: 'vs. Eagles',
        type: EventType.game,
      ).copyWith(opponent: 'Eagles', homeAway: HomeAway.home);
      // Answers were due the evening before, at 8:00 PM.
      final game = original.copyWith(
        rsvpDeadline: ZonedTime.instantOf(zone, addDays(today(), -8), 20 * 60),
      );
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [game],
      );
      await tester.tap(find.text('Past'));
      await tester.pumpAndSettle();
      await openDetails(tester, 'vs. Eagles');
      await menu(tester, 'Duplicate');
      // The title stays automatic, so it follows the new opponent.
      expect(titlePicked(tester), TitleChoice.game);
      expect(find.text('Shows as “vs. Eagles”'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Opponent'),
        'Hawks',
      );
      await tester.pumpAndSettle();
      expect(find.text('Shows as “vs. Hawks”'), findsOneWidget);
      // The deadline waits for the date, then lands as far before it. The
      // closed More options say it came along (#224).
      expect(find.textContaining('RSVP deadline set'), findsOneWidget);
      await moreOptions(tester);
      await tester.scrollUntilVisible(
        find.text('Set from the date you pick'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.scrollUntilVisible(
        find.text('Pick a date'),
        -200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Pick a date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final saved = rsvps.events.events.values.firstWhere(
        (e) => e.id.value != 'e1',
      );
      expect(saved.title, 'vs. Hawks');
      expect(saved.opponent, 'Hawks');
      // The picker opens on the first weekday like the original's when the
      // game's 6:00 PM is still ahead (#224): last week's game was on
      // today's, so today, or in the evening a week from today.
      final next = upcomingDay(zone, DateTime.now(), startMinutes: 18 * 60);
      final picked = next == today() ? next : addDays(today(), 7);
      expect(
        saved.rsvpDeadline,
        ZonedTime.instantOf(zone, addDays(picked, -1), 20 * 60),
      );
    });

    testWidgets('a copy starts with Post to chat off, even of an event that '
        "went in the chat (owner's request 2026-11-10)", (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1', title: 'Team dinner').copyWith(postToChat: true)],
      );
      await openDetails(tester, 'Team dinner');
      await menu(tester, 'Duplicate');
      Finder box(String label) => find.widgetWithText(CheckboxListTile, label);
      bool checked(String label) =>
          tester.widget<CheckboxListTile>(box(label)).value!;
      await moreOptions(tester);
      await tester.ensureVisible(box('Post to chat'));
      expect(checked('Post to chat'), isFalse);
      // Notify team is copied as it was.
      expect(checked('Notify team'), isTrue);
      await tester.scrollUntilVisible(
        find.text('Pick a date'),
        -200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Pick a date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final copy = rsvps.events.events.values.firstWhere(
        (e) => e.id.value != 'e1',
      );
      expect(copy.title, 'Team dinner');
      expect(copy.postToChat, isFalse);
      expect(copy.notifyTeam, isTrue);
    });
  });

  group('event details and RSVPs (SCHED-4, SCHED-5)', () {
    testWidgets('the back label names the opener, and a link has the '
        'chevron alone', (tester) async {
      await openSchedule(tester, events: [event('e1')]);
      final semantics = tester.ensureSemantics();
      await openDetails(tester, 'Practice');
      expect(find.bySemanticsLabel('Back, Schedule'), findsOneWidget);
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/a/schedule/e/e1');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('^Back, ')), findsNothing);
      semantics.dispose();
    });

    testWidgets('a member answers Going with a note', (tester) async {
      final rsvps = await openSchedule(
        tester,
        basicGroup: true,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('Riverside Park'), findsOneWidget);
      expect(find.text('100 River Rd'), findsOneWidget);
      expect(find.text('Reminders 1 day before'), findsOneWidget);
      await tester.tap(find.text('Going').first);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      expect(rsvps.rsvps.single.participantId, 'coach');
      expect(find.text('GOING · 1'), findsOneWidget);

      await tester.tap(find.text('Add a note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Leaving early');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      // The note is its own record, not on the answer (#198).
      expect(rsvps.notes.single.note, 'Leaving early');
      expect(rsvps.notes.single.participantId, 'coach');
      expect(rsvps.notes.single.updatedBy, 'coach');
      expect(find.text('Leaving early'), findsWidgets);
      // Sam hasn't answered.
      expect(find.text('NO REPLY · 1'), findsOneWidget);
    });

    testWidgets('Maybe is hidden when the team turns it off', (tester) async {
      await openSchedule(
        tester,
        basicGroup: true,
        events: [event('e1')],
        settings: const GroupSettings(allowMaybe: false),
      );
      await openDetails(tester, 'Practice');
      expect(find.text('Going'), findsWidgets);
      expect(find.text('Maybe'), findsNothing);
    });

    testWidgets('after the deadline only admins can answer', (tester) async {
      final past = DateTime.now().subtract(const Duration(hours: 1));
      await openSchedule(
        tester,
        basicGroup: true,
        events: [event('e1', rsvpDeadline: past)],
      );
      await openDetails(tester, 'Practice');
      expect(find.textContaining('deadline has passed'), findsOneWidget);
      // A member's answer is one flat tag, not buttons (#53).
      expect(find.byType(SegmentedButton<RsvpStatus>), findsNothing);
      expect(find.text('No reply'), findsWidgets);

      await openSchedule(
        tester,
        basicGroup: true,
        role: MemberRole.admin,
        events: [event('e1', rsvpDeadline: past)],
      );
      await openDetails(tester, 'Practice');
      final adminButtons = tester.widget<SegmentedButton<RsvpStatus>>(
        find.byType(SegmentedButton<RsvpStatus>),
      );
      expect(adminButtons.onSelectionChanged, isNotNull);
    });

    testWidgets('canceled events close RSVPs', (tester) async {
      await openSchedule(
        tester,
        basicGroup: true,
        events: [event('e1', canceledAt: DateTime.now())],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('Canceled'), findsOneWidget);
      expect(find.text('RSVPs are closed.'), findsOneWidget);
      expect(find.byType(SegmentedButton<RsvpStatus>), findsNothing);
    });

    testWidgets('an admin of a team with no players is told to add them '
        '(PLAYER-6, spec 6.3)', (tester) async {
      await openSchedule(tester, role: MemberRole.admin, events: [event('e1')]);
      await openDetails(tester, 'Practice');
      expect(find.text('RSVPs'), findsOneWidget);
      expect(find.text('Add players to take RSVPs'), findsOneWidget);
      expect(find.byType(SegmentedButton<RsvpStatus>), findsNothing);
      expect(find.text("Who's going"), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Add players'));
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/players/add');
    });

    testWidgets('an archived team gets no Add players (TEAM-9)', (
      tester,
    ) async {
      await openSchedule(
        tester,
        role: MemberRole.admin,
        archived: true,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('Add players to take RSVPs'), findsNothing);
      expect(find.widgetWithText(TextButton, 'Add players'), findsNothing);
      // Nor a bare heading: there's nothing to do there.
      expect(find.text('RSVPs'), findsNothing);
    });

    testWidgets('a member of a team with no players sees no RSVP section '
        '(spec 6.3)', (tester) async {
      final soon = DateTime.now().add(const Duration(hours: 6));
      await openSchedule(tester, events: [event('e1', rsvpDeadline: soon)]);
      await openDetails(tester, 'Practice');
      expect(find.text('Riverside Park'), findsOneWidget);
      expect(find.text('RSVPs'), findsNothing);
      expect(find.textContaining('RSVP by'), findsNothing);

      await openSchedule(
        tester,
        events: [event('e1', canceledAt: DateTime.now())],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('Canceled'), findsOneWidget);
      expect(find.text('RSVPs'), findsNothing);
      expect(find.text('RSVPs are closed.'), findsNothing);
    });

    testWidgets('a member with nobody to answer for gets the next step, as a '
        'real button (PLAYER-3, spec 6.3; owner, 2026-11-16)', (tester) async {
      await openSchedule(tester, players: emma(), events: [event('e1')]);
      await openDetails(tester, 'Practice');
      expect(find.text('RSVPs'), findsOneWidget);
      expect(find.text('Pick your player to answer RSVPs'), findsOneWidget);
      // Not the rule it used to state, with a small link.
      expect(find.text('On a team, only players have RSVPs.'), findsNothing);
      expect(find.byType(SegmentedButton<RsvpStatus>), findsNothing);
      // The counts and the people show as for everyone.
      expect(find.text('0 of 1 players going'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Pick my player'));
      await tester.pumpAndSettle();
      expect(location(tester), '/g/a/who');
    });

    testWidgets('Not now keeps the button there; a coach, or "a coach or '
        'another adult", gets the rule and a quiet link (PLAYER-3)', (
      tester,
    ) async {
      await openSchedule(
        tester,
        players: emma(),
        events: [event('e1')],
        hereFor: HereFor.later,
      );
      await openDetails(tester, 'Practice');
      expect(find.widgetWithText(FilledButton, 'Pick my player'), findsOne);

      for (final (hereFor, isCoach) in [(HereFor.nobody, null), (null, true)]) {
        await openSchedule(
          tester,
          players: emma(),
          events: [event('e1')],
          hereFor: hereFor,
          isCoach: isCoach,
        );
        await openDetails(tester, 'Practice');
        expect(find.text('Pick my player'), findsNothing);
        expect(
          find.text('On a team, only players have RSVPs.'),
          findsOneWidget,
        );
        await tester.tap(
          find.widgetWithText(TextButton, 'Who are you here for?'),
        );
        await tester.pumpAndSettle();
        expect(location(tester), '/g/a/who');
      }
    });

    testWidgets('a member whose claim waits is told so instead (spec 6.3)', (
      tester,
    ) async {
      // A claim on Emma.
      final claimed = emma()
        ..requests.add(
          const GuardianRequest(
            playerId: PlayerId('p1'),
            groupId: GroupId('a'),
            uid: UserId('coach'),
            status: GuardianRequestStatus.pending,
          ),
        );
      await openSchedule(tester, players: claimed, events: [event('e1')]);
      await openDetails(tester, 'Practice');
      // By name, as the chat's card and the Team tab say it.
      expect(
        find.text('Waiting for the coach to approve Emma'),
        findsOneWidget,
      );
      expect(find.text('Pick my player'), findsNothing);
      expect(find.text('Who are you here for?'), findsNothing);

      // A player they added, waiting, on a team with no players yet: the
      // section stays, to say so.
      await openSchedule(
        tester,
        players: FakePlayerRepository([
          const Player(
            id: PlayerId('p2'),
            groupId: GroupId('a'),
            displayName: 'Noah Park',
            status: PlayerStatus.pending,
            proposedBy: 'coach',
          ),
        ]),
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('RSVPs'), findsOneWidget);
      expect(
        find.text('Waiting for the coach to approve Noah'),
        findsOneWidget,
      );
    });

    // From the details' last hairline down to [what].
    double below(WidgetTester tester, Finder what) =>
        tester.getTopLeft(what).dy -
        tester.getBottomLeft(find.byType(PageRows).first).dy;

    testWidgets('an admin with nobody to answer for sees no RSVP section, '
        "and Who's going with RSVP for a player (spec 6.3)", (tester) async {
      await openSchedule(
        tester,
        role: MemberRole.admin,
        players: emma(),
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('RSVPs'), findsNothing);
      expect(find.text('On a team, only players have RSVPs.'), findsNothing);
      expect(find.text('Add players to take RSVPs'), findsNothing);
      expect(find.byType(SegmentedButton<RsvpStatus>), findsNothing);
      expect(find.text("Who's going"), findsOneWidget);
      expect(find.text('RSVP for a player'), findsOneWidget);
      expect(find.text('0 of 1 players going'), findsOneWidget);
      // Straight under the details, with no second line or gap: its row
      // sits under their line as it does under its own after a section.
      // A Wrap, so the button can go under the heading (#74).
      final whosGoingRow = find
          .ancestor(of: find.text("Who's going"), matching: find.byType(Wrap))
          .first;
      expect(below(tester, whosGoingRow), 6);

      // On an archived team there's no RSVP for a player to set it.
      await openSchedule(
        tester,
        role: MemberRole.admin,
        archived: true,
        players: emma(),
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('RSVPs'), findsNothing);
      expect(find.text('RSVP for a player'), findsNothing);
      expect(below(tester, find.text("Who's going")), 14);
    });

    testWidgets('the section stays for an admin with a deadline or a '
        'canceled event, and for a guardian (spec 6.3)', (tester) async {
      final soon = DateTime.now().add(const Duration(hours: 6));
      await openSchedule(
        tester,
        role: MemberRole.admin,
        players: emma(),
        events: [event('e1', rsvpDeadline: soon)],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('RSVPs'), findsOneWidget);
      expect(find.textContaining('RSVP by'), findsOneWidget);
      expect(below(tester, find.text('RSVPs')), 14);
      expect(find.text("Who's going"), findsOneWidget);
      expect(find.text('RSVP for a player'), findsOneWidget);

      // To say RSVPs are closed; nobody sets answers on a canceled event.
      await openSchedule(
        tester,
        role: MemberRole.admin,
        players: emma(),
        events: [event('e1', canceledAt: DateTime.now())],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('RSVPs'), findsOneWidget);
      expect(find.text('RSVPs are closed.'), findsOneWidget);
      expect(below(tester, find.text('RSVPs')), 14);
      expect(find.text("Who's going"), findsOneWidget);
      expect(find.text('RSVP for a player'), findsNothing);

      await openSchedule(
        tester,
        players: emma(linkedTo: 'coach'),
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('Is Emma going?'), findsOneWidget);
      expect(below(tester, find.text('Is Emma going?')), 14);
      expect(find.byType(SegmentedButton<RsvpStatus>), findsOneWidget);
      expect(find.text("Who's going"), findsOneWidget);
      expect(find.text('RSVP for a player'), findsNothing);
    });

    testWidgets('nothing shows under RSVPs until the players and links are '
        'in', (tester) async {
      final links = StreamController<List<GuardianLink>>.broadcast();
      addTearDown(links.close);
      await openSchedule(
        tester,
        role: MemberRole.admin,
        players: FakePlayerRepository()..linksStream = links.stream,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('Riverside Park'), findsOneWidget);
      expect(find.text('RSVPs'), findsNothing);
      expect(find.text('Add players to take RSVPs'), findsNothing);
      links.add(const []);
      await tester.pumpAndSettle();
      expect(find.text('Add players to take RSVPs'), findsOneWidget);
    });

    testWidgets("Who's going still shows when the links fail to load", (
      tester,
    ) async {
      await openSchedule(
        tester,
        role: MemberRole.admin,
        players: emma()
          ..linksStream = Stream.error(const PermissionDenied('links')),
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      // An admin who answers for nobody has no section above it.
      expect(find.text('RSVPs'), findsNothing);
      expect(find.text("Who's going"), findsOneWidget);
      expect(find.text('RSVP for a player'), findsOneWidget);
    });

    testWidgets('an adult player who answered for themselves has no '
        '"Answered by" (PLAYER-6)', (tester) async {
      final players = emma(linkedTo: 'sam', relation: PlayerRelation.self)
        ..players.add(
          const Player(
            id: PlayerId('p2'),
            groupId: GroupId('a'),
            displayName: 'Liam Rivera',
          ),
        );
      final rsvps = await openSchedule(
        tester,
        players: players,
        events: [event('e1')],
      );
      for (final (id, name) in [('p1', 'Emma Rivera'), ('p2', 'Liam Rivera')]) {
        rsvps.put(
          Rsvp(
            eventId: const EventId('e1'),
            groupId: const GroupId('a'),
            participantType: ParticipantType.player,
            participantId: id,
            participantName: name,
            status: RsvpStatus.going,
            respondedBy: id == 'p1' ? 'sam' : 'coach',
          ),
        );
      }
      await openDetails(tester, 'Practice');
      expect(find.text('GOING · 2'), findsOneWidget);
      // The coach answered for Liam; Emma is Sam, who answered.
      expect(find.text('Answered by Coach L.'), findsOneWidget);
      expect(find.text('Answered by Sam R.'), findsNothing);
    });

    testWidgets("Who's going shows people's picked icon colors (§7.2)", (
      tester,
    ) async {
      // Their dog tag's color (#85): the one they picked.
      Color fillOf(String id) {
        final tag = tester.widget<DogTag>(
          find.byWidgetPredicate((w) => w is DogTag && w.colorKey == id),
        );
        return Avatar.faceOf(
          GumdropColors.forScheme(TeamScheme.army),
          tag.color ?? AvatarColor.blueRaspberry,
        );
      }

      // A player: their self-linked member's color.
      await openSchedule(
        tester,
        players: emma(linkedTo: 'jim', relation: PlayerRelation.self),
        extraMembers: [
          testMembership(
            'a',
            'jim',
            name: 'Emma Rivera',
          ).copyWith(avatarColor: AvatarColor.grape),
        ],
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(fillOf('p1'), CandyFaces.grape);

      // A group member: their own.
      await openSchedule(
        tester,
        basicGroup: true,
        extraMembers: [
          testMembership(
            'a',
            'mia',
            name: 'Mia Kim',
          ).copyWith(avatarColor: AvatarColor.lemon),
        ],
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(fillOf('mia'), CandyFaces.lemon);
    });

    testWidgets('guardians answer once per player; counts are players '
        '(PLAYER-6)', (tester) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Emma Rivera',
                jerseyNumber: '7',
              ),
              Player(
                id: PlayerId('p2'),
                groupId: GroupId('a'),
                displayName: 'Liam Rivera',
              ),
              Player(
                id: PlayerId('p3'),
                groupId: GroupId('a'),
                displayName: 'Ava Kim',
              ),
            ])
            ..links.addAll(const [
              GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
              GuardianLink(
                playerId: PlayerId('p2'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
            ]);
      final rsvps = await openSchedule(
        tester,
        players: players,
        events: [event('e1')],
      );
      // The list has the answer buttons per player.
      expect(find.byType(RsvpChoice), findsNWidgets(2));
      expect(find.text('Emma?'), findsOneWidget);
      expect(find.text('Liam?'), findsOneWidget);
      await openDetails(tester, 'Practice');
      // One row per player, and no All my players row (PLAYER-11).
      expect(find.byType(SegmentedButton<RsvpStatus>), findsNWidgets(2));
      expect(find.text('All my players'), findsNothing);
      expect(find.text('Emma R. #7'), findsWidgets);
      await tester.tap(find.text('Going').first);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p1');
      expect(rsvps.rsvps.single.participantType, ParticipantType.player);
      // The counts, the players' line under them, and who by answer.
      expect(find.text('GOING · 1'), findsOneWidget);
      expect(find.text('1 of 3 players going'), findsOneWidget);
      expect(find.text('Answered by Coach L.'), findsOneWidget);
    });

    testWidgets('a guardian of two players answers each on their own row, '
        'with no All my players row (PLAYER-11)', (tester) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Emma Rivera',
                jerseyNumber: '7',
              ),
              Player(
                id: PlayerId('p2'),
                groupId: GroupId('a'),
                displayName: 'Liam Rivera',
              ),
            ])
            ..links.addAll(const [
              GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
              GuardianLink(
                playerId: PlayerId('p2'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
            ]);
      // The owner, who coaches, has no answer of their own (PLAYER-6).
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.owner,
        players: players,
        events: [event('e1')],
      );
      rsvps
        ..put(
          const Rsvp(
            eventId: EventId('e1'),
            groupId: GroupId('a'),
            participantType: ParticipantType.player,
            participantId: 'p1',
            participantName: 'Emma Rivera',
            status: RsvpStatus.maybe,
            respondedBy: 'coach',
          ),
        )
        ..putNote(
          const RsvpNote(
            eventId: EventId('e1'),
            groupId: GroupId('a'),
            participantType: ParticipantType.player,
            participantId: 'p1',
            note: 'Might be late',
          ),
        );
      await openDetails(tester, 'Practice');
      expect(find.text('Are your players going?'), findsOneWidget);
      // Two rows, each named by first name, and nothing for all of them.
      expect(find.text('All my players'), findsNothing);
      expect(find.byType(RsvpButtons), findsNWidgets(2));
      expect(find.byType(SegmentedButton<RsvpStatus>), findsNWidgets(2));
      Finder row(String id) => find.byWidgetPredicate(
        (w) => w is RsvpButtons && w.participant.id == id,
      );
      expect(
        find.descendant(of: row('p1'), matching: find.text('Emma')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row('p2'), matching: find.text('Liam')),
        findsOneWidget,
      );
      Set<RsvpStatus> selected(String id) => tester
          .widget<SegmentedButton<RsvpStatus>>(
            find.descendant(
              of: row(id),
              matching: find.byType(SegmentedButton<RsvpStatus>),
            ),
          )
          .selected;
      expect(selected('p1'), {RsvpStatus.maybe});
      expect(selected('p2'), isEmpty);
      Rsvp? answerOf(String id) =>
          rsvps.rsvps.where((r) => r.participantId == id).firstOrNull;

      // Liam's Going answers for Liam alone; Emma keeps her Maybe and note.
      await tester.tap(
        find.descendant(of: row('p2'), matching: find.text('Going')),
      );
      await tester.pumpAndSettle();
      expect(answerOf('p2')?.status, RsvpStatus.going);
      expect(answerOf('p1')?.status, RsvpStatus.maybe);
      expect(rsvps.notes.single.note, 'Might be late');
      expect(rsvps.rsvps.any((r) => r.participantId == 'coach'), isFalse);
      expect(selected('p1'), {RsvpStatus.maybe});
      expect(selected('p2'), {RsvpStatus.going});

      // Emma's Can't go changes only Emma's, and keeps her note.
      await tester.tap(
        find.descendant(of: row('p1'), matching: find.text("Can't go")),
      );
      await tester.pumpAndSettle();
      expect(answerOf('p1')?.status, RsvpStatus.notGoing);
      expect(rsvps.notes.single.note, 'Might be late');
      expect(answerOf('p2')?.status, RsvpStatus.going);
      expect(rsvps.rsvps, hasLength(2));
      expect(find.text('GOING · 1'), findsOneWidget);
    });

    testWidgets('an admin who is a parent but not a coach answers only for '
        'their player (PLAYER-6, TEAM-3)', (tester) async {
      FakePlayerRepository emma() =>
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Emma Rivera',
                jerseyNumber: '7',
              ),
            ])
            ..links.add(
              const GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
            );
      // An admin who is a parent, not a coach: just their player.
      await openSchedule(
        tester,
        role: MemberRole.admin,
        players: emma(),
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.byType(SegmentedButton<RsvpStatus>), findsOneWidget);
      expect(find.text('You'), findsNothing);
    });

    testWidgets('a coach who is a parent answers only for their player '
        '(PLAYER-6)', (tester) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Emma Rivera',
                jerseyNumber: '7',
              ),
            ])
            ..links.add(
              const GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
            );
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.owner,
        players: players,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      // One row, Emma's: on a team, coaches have no answer of their own.
      expect(find.byType(SegmentedButton<RsvpStatus>), findsOneWidget);
      expect(find.text('Is Emma going?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(RsvpButtons),
          matching: find.text('Going'),
        ),
      );
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p1');
    });

    testWidgets('tapping the chosen answer again takes it back to No '
        'reply, with Undo putting back the answer, and the note kept '
        '(SCHED-5, #44, #198)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        basicGroup: true,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      Finder going() => find.descendant(
        of: find.byType(RsvpButtons),
        matching: find.text('Going'),
      );
      await tester.tap(going());
      await tester.pumpAndSettle();
      expect(rsvps.rsvps, hasLength(1));
      // No separate Clear link any more: one rule everywhere.
      expect(find.text('Clear'), findsNothing);
      // A note, so Undo has more than the answer to put back.
      await tester.tap(find.text('Add a note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Leaving at halftime');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.notes.single.note, 'Leaving at halftime');

      await tester.tap(going());
      await tester.pumpAndSettle();
      expect(rsvps.cleared, ['coach']);
      expect(rsvps.rsvps, isEmpty);
      expect(find.text('Answer cleared'), findsOneWidget);
      final buttons = tester.widget<SegmentedButton<RsvpStatus>>(
        find.byType(SegmentedButton<RsvpStatus>),
      );
      expect(buttons.selected, isEmpty);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      // The note was never cleared with the answer (#198).
      expect(rsvps.notes.single.note, 'Leaving at halftime');
    });

    testWidgets('a member who is a player answers on their own row, with no '
        'Me row (PLAYER-6)', (tester) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Coach Lee',
                jerseyNumber: '12',
              ),
              Player(
                id: PlayerId('p2'),
                groupId: GroupId('a'),
                displayName: 'Noah Park',
                status: PlayerStatus.pending,
                proposedBy: 'coach',
              ),
            ])
            ..links.add(
              const GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
                relation: PlayerRelation.self,
              ),
            );
      final rsvps = await openSchedule(
        tester,
        players: players,
        events: [event('e1')],
      );
      // One row on the list: theirs, as You.
      expect(find.byType(RsvpChoice), findsOneWidget);
      expect(find.text('You?'), findsOneWidget);
      await openDetails(tester, 'Practice');
      // One set of buttons: their player's. The pending player isn't there.
      expect(find.byType(SegmentedButton<RsvpStatus>), findsOneWidget);
      expect(find.text('Are you going?'), findsOneWidget);
      expect(find.textContaining('Noah'), findsNothing);
      await tester.tap(find.text('Going').first);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p1');
      expect(rsvps.rsvps.single.participantType, ParticipantType.player);
      expect(find.text('GOING · 1'), findsOneWidget);
    });

    testWidgets('an admin who is a player has one answer of their own, on '
        'their player, on the list, the chat card, and the event (PLAYER-6)', (
      tester,
    ) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Pat Lee',
                jerseyNumber: '12',
              ),
            ])
            ..links.add(
              const GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
                relation: PlayerRelation.self,
              ),
            );
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.owner,
        players: players,
        events: [event('e1')],
        tapSchedule: false,
        messages: FakeMessageRepository([
          Message(
            id: 'm-e1',
            groupId: const GroupId('a'),
            authorId: 'coach',
            authorName: 'Coach Lee',
            type: MessageType.event,
            text: 'Practice',
            eventId: 'e1',
            createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
          ),
        ]),
      );
      // The chat card: one set of buttons, the player's (Next up at the
      // top of the chat has its own, #43).
      expect(
        find.descendant(
          of: find.byType(EventCard),
          matching: find.byType(SegmentedButton<RsvpStatus>),
        ),
        findsOneWidget,
      );
      // One person: the card asks the question instead of naming them.
      expect(find.text('Are you going?'), findsOneWidget);
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();
      // Never two answers of their own.
      expect(find.byType(RsvpChoice), findsOneWidget);
      await openDetails(tester, 'Practice');
      expect(find.byType(SegmentedButton<RsvpStatus>), findsOneWidget);
      // One row, named by the heading.
      expect(find.text('Are you going?'), findsOneWidget);
      // Nobody but players is listed on a team.
      expect(find.text('Coach Lee'), findsNothing);
      await tester.tap(find.text('Going').first);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p1');
    });

    testWidgets('an answer of my own from before RSVPs were players only '
        'is hidden on a team, and left as it was (PLAYER-6)', (tester) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Coach Lee',
                jerseyNumber: '12',
              ),
            ])
            ..links.add(
              const GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
                relation: PlayerRelation.self,
              ),
            );
      final rsvps = await openSchedule(
        tester,
        players: players,
        events: [event('e1')],
        tapSchedule: false,
      );
      rsvps.rsvps.add(
        const Rsvp(
          eventId: EventId('e1'),
          groupId: GroupId('a'),
          participantType: ParticipantType.member,
          participantId: 'coach',
          participantName: 'Coach Lee',
          status: RsvpStatus.going,
        ),
      );
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();
      await openDetails(tester, 'Practice');
      // Only the player's row; the old answer isn't shown or counted.
      expect(find.byType(SegmentedButton<RsvpStatus>), findsOneWidget);
      expect(find.text('GOING · 1'), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byType(RsvpButtons),
          matching: find.text("Can't go"),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        rsvps.rsvps.singleWhere((r) => r.participantId == 'p1').status,
        RsvpStatus.notGoing,
      );
      // The old one is still there, untouched.
      expect(
        rsvps.rsvps
            .singleWhere((r) => r.participantType == ParticipantType.member)
            .status,
        RsvpStatus.going,
      );
    });

    testWidgets('an admin posts a reminder in chat from the event, once an '
        'hour (SCHED-8)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Post a reminder in chat');
      expect(find.text('Post a reminder in chat?'), findsOneWidget);
      // A team with no players yet has nobody to answer: no choice, the
      // reminder goes to everyone but Can't go.
      expect(find.byType(RadioListTile<ReminderAudience>), findsNothing);
      await tester.tap(find.text('Post reminder'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, contains('repost e1 everyone'));
      expect(find.text('Reminder posted in chat'), findsOneWidget);
      // Again within the hour: it says so.
      rsvps.events.repostLimited = true;
      await menu(tester, 'Post a reminder in chat');
      await tester.tap(find.text('Post reminder'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'A reminder for this event went out in the last hour. Try again '
          'later.',
        ),
        findsOneWidget,
      );
    });

    group("who a reminder notifies: only who hasn't RSVP'd, or everyone "
        "but Can't go (#161)", () {
      const onlyUnanswered = "Only people who haven't RSVP'd";
      const everyone = "Everyone except Can't go";
      final choices = find.byType(RadioGroup<ReminderAudience>);
      ReminderAudience? picked(WidgetTester tester) =>
          tester.widget<RadioGroup<ReminderAudience>>(choices).groupValue;
      RadioListTile<ReminderAudience> tile(WidgetTester tester, String t) =>
          tester.widget(
            find.widgetWithText(RadioListTile<ReminderAudience>, t),
          );

      /// Emma, Liam, and Ava on team a.
      FakePlayerRepository three() => FakePlayerRepository([
        for (final (id, name) in [
          ('p1', 'Emma Rivera'),
          ('p2', 'Liam Rivera'),
          ('p3', 'Ava Lee'),
        ])
          Player(
            id: PlayerId(id),
            groupId: const GroupId('a'),
            displayName: name,
          ),
      ]);
      Rsvp answer(String id, {ParticipantType type = ParticipantType.player}) =>
          Rsvp(
            eventId: const EventId('e1'),
            groupId: const GroupId('a'),
            participantType: type,
            participantId: id,
            participantName: id,
            status: RsvpStatus.going,
          );

      /// The event's page, for an admin, with [answered] answers in.
      Future<FakeRsvpRepository> open(
        WidgetTester tester, {
        List<Rsvp> answered = const [],
        bool basicGroup = false,
        DateTime? rsvpDeadline,
      }) async {
        final rsvps = await openSchedule(
          tester,
          role: MemberRole.admin,
          players: basicGroup ? null : three(),
          basicGroup: basicGroup,
          events: [event('e1', rsvpDeadline: rsvpDeadline)],
          tapSchedule: false,
        );
        rsvps.rsvps.addAll(answered);
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        await openDetails(tester, 'Practice');
        await menu(tester, 'Post a reminder in chat');
        return rsvps;
      }

      testWidgets("asks, with only who hasn't RSVP'd picked and counted, and "
          'reminds only them', (tester) async {
        final rsvps = await open(tester, answered: [answer('p1')]);
        expect(find.text('Post a reminder in chat?'), findsOneWidget);
        expect(
          find.text(
            'This event goes in the team chat with its RSVPs. Who should get '
            'a notification?',
          ),
          findsOneWidget,
        );
        expect(find.text(onlyUnanswered), findsOneWidget);
        expect(find.text("2 players haven't answered"), findsOneWidget);
        expect(find.text(everyone), findsOneWidget);
        expect(picked(tester), ReminderAudience.unanswered);
        // The choices come first, in that order.
        expect(
          tester.getTopLeft(find.text(onlyUnanswered)).dy,
          lessThan(tester.getTopLeft(find.text(everyone)).dy),
        );
        await tester.tap(find.text('Post reminder'));
        await tester.pumpAndSettle();
        expect(rsvps.events.calls, contains('repost e1 unanswered'));
        expect(find.text('Reminder posted in chat'), findsOneWidget);
      });

      testWidgets("Everyone except Can't go reminds everyone, as before", (
        tester,
      ) async {
        final rsvps = await open(tester, answered: [answer('p1')]);
        await tester.tap(find.text(everyone));
        await tester.pumpAndSettle();
        expect(picked(tester), ReminderAudience.everyone);
        await tester.tap(find.text('Post reminder'));
        await tester.pumpAndSettle();
        expect(rsvps.events.calls, contains('repost e1 everyone'));
        expect(rsvps.events.calls, isNot(contains('repost e1 unanswered')));
      });

      testWidgets('with everyone answered, only everyone can be picked', (
        tester,
      ) async {
        final rsvps = await open(
          tester,
          answered: [answer('p1'), answer('p2'), answer('p3')],
        );
        expect(find.text('Everyone has answered'), findsOneWidget);
        expect(tile(tester, onlyUnanswered).enabled, isFalse);
        expect(picked(tester), ReminderAudience.everyone);
        await tester.tap(find.text(onlyUnanswered));
        await tester.pumpAndSettle();
        expect(picked(tester), ReminderAudience.everyone);
        await tester.tap(find.text('Post reminder'));
        await tester.pumpAndSettle();
        expect(rsvps.events.calls, contains('repost e1 everyone'));
      });

      testWidgets('in a group it counts people, each answering for '
          'themselves (TEAM-14)', (tester) async {
        final rsvps = await open(
          tester,
          basicGroup: true,
          answered: [answer('coach', type: ParticipantType.member)],
        );
        // Sam hasn't answered.
        expect(find.text("1 person hasn't answered"), findsOneWidget);
        expect(picked(tester), ReminderAudience.unanswered);
        await tester.tap(find.text('Post reminder'));
        await tester.pumpAndSettle();
        expect(rsvps.events.calls, contains('repost e1 unanswered'));
      });

      testWidgets('once answers close, it asks only whether to post, for '
          "everyone but Can't go", (tester) async {
        final rsvps = await open(
          tester,
          rsvpDeadline: DateTime.now().subtract(const Duration(hours: 1)),
        );
        expect(find.text('Post a reminder in chat?'), findsOneWidget);
        expect(
          find.text(
            'This event goes in the team chat with its RSVPs, and everyone '
            "who hasn't said Can't go gets a reminder.",
          ),
          findsOneWidget,
        );
        expect(choices, findsNothing);
        await tester.tap(find.text('Post reminder'));
        await tester.pumpAndSettle();
        expect(rsvps.events.calls, contains('repost e1 everyone'));
      });

      testWidgets('Cancel posts nothing, and answers closing meanwhile say '
          'so', (tester) async {
        final rsvps = await open(tester);
        expect(find.text("3 players haven't answered"), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(choices, findsNothing);
        expect(
          rsvps.events.calls.where((c) => c.startsWith('repost')),
          isEmpty,
        );
        rsvps.events.repostRefused = 'deadline-passed';
        await menu(tester, 'Post a reminder in chat');
        await tester.tap(find.text('Post reminder'));
        await tester.pumpAndSettle();
        expect(find.text('RSVPs are closed for this event.'), findsOneWidget);
      });
    });

    testWidgets('no reminder for a canceled event', (tester) async {
      await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1', canceledAt: DateTime.now())],
      );
      await openDetails(tester, 'Practice');
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      expect(find.text('Post a reminder in chat'), findsNothing);
    });

    testWidgets("an admin emails people who haven't RSVP'd, after saying "
        'how many (SCHED-14)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1')],
      );
      rsvps.events.rsvpEmailCount = (
        people: 3,
        players: 2,
        unreachable: 0,
        failed: 0,
        skipped: 0,
      );
      await openDetails(tester, 'Practice');
      await menu(tester, "Email people who haven't RSVP'd");
      expect(find.text("Email 3 people who haven't RSVP'd?"), findsOneWidget);
      expect(find.text('They can RSVP right from the email.'), findsOneWidget);
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(
        rsvps.events.calls,
        containsAllInOrder(['count rsvps e1', 'email rsvps e1']),
      );
      expect(find.text('Emailed 3 people.'), findsOneWidget);
      // Again within the week: it says so, without asking.
      rsvps.events.rsvpEmailLimited = 'emailed-this-week';
      await menu(tester, "Email people who haven't RSVP'd");
      expect(
        find.text(
          "Everyone who hasn't RSVP'd got an email about this in the last "
          'week.',
        ),
        findsOneWidget,
      );
      expect(find.text('Send'), findsNothing);
    });

    testWidgets("today's email limits: some wait for tomorrow, then none "
        'go (SCHED-14)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1')],
      );
      rsvps.events.rsvpEmailCount = (
        people: 15,
        players: 15,
        unreachable: 0,
        failed: 0,
        skipped: 4,
      );
      await openDetails(tester, 'Practice');
      await menu(tester, "Email people who haven't RSVP'd");
      expect(find.text("Email 15 people who haven't RSVP'd?"), findsOneWidget);
      const rest =
          'Try again tomorrow when the limits are reset to email 4 more.';
      expect(
        find.text('They can RSVP right from the email. $rest'),
        findsOneWidget,
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Emailed 15 people. $rest'), findsOneWidget);
      // Nothing left today.
      rsvps.events.rsvpEmailLimited = 'email-limit';
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await menu(tester, "Email people who haven't RSVP'd");
      expect(
        find.text(
          "Today's RSVP emails are used up. Try again tomorrow when the "
          'limits are reset.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('with nobody to email it says why, without asking', (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, "Email people who haven't RSVP'd");
      expect(find.text("Everyone has RSVP'd."), findsOneWidget);
      expect(rsvps.events.calls.where((c) => c.startsWith('email')), isEmpty);
      rsvps.events.rsvpEmailCount = (
        people: 0,
        players: 0,
        unreachable: 2,
        failed: 0,
        skipped: 0,
      );
      await menu(tester, "Email people who haven't RSVP'd");
      expect(
        find.text('No one to email. Nobody is linked to those players.'),
        findsOneWidget,
      );
    });

    testWidgets('no RSVP email once RSVPs are closed or for members', (
      tester,
    ) async {
      final past = DateTime.now().subtract(const Duration(hours: 1));
      await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event('e1', canceledAt: DateTime.now()),
          event('e2', days: 2, title: 'Late', rsvpDeadline: past),
        ],
      );
      for (final title in ['Practice', 'Late']) {
        await openDetails(tester, title);
        await tester.tap(find.byTooltip('More actions'));
        await tester.pumpAndSettle();
        expect(find.text("Email people who haven't RSVP'd"), findsNothing);
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      // Started events, and members who didn't make the event.
      final team = testGroup('a', 'Thunder');
      final started = event('e3', days: 0, hour: 0);
      expect(
        canEmailRsvpReminder(
          started,
          team,
          testMembership('a', 'coach', role: MemberRole.admin),
          now: started.startAt.add(const Duration(minutes: 5)),
        ),
        isFalse,
      );
      expect(
        canEmailRsvpReminder(
          event('e4').copyWith(createdBy: 'pat'),
          team,
          testMembership('a', 'sam'),
        ),
        isFalse,
      );
      expect(
        canEmailRsvpReminder(
          event('e4'),
          team,
          testMembership('a', 'coach', role: MemberRole.admin),
        ),
        isTrue,
      );
    });

    testWidgets('admins set an answer for someone else', (tester) async {
      final rsvps = await openSchedule(
        tester,
        basicGroup: true,
        role: MemberRole.admin,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      await tester.tap(find.text('Sam Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text("Can't go").last);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'sam');
      expect(rsvps.rsvps.single.status, RsvpStatus.notGoing);
      expect(rsvps.rsvps.single.respondedBy, 'coach');
    });

    testWidgets('Add to calendar hands the event to the calendar (SCHED-10)', (
      tester,
    ) async {
      final calendar = FakeCalendarAdder();
      await openSchedule(tester, events: [event('e1')], calendar: calendar);
      await openDetails(tester, 'Practice');
      await tester.tap(find.byTooltip('Add to calendar'));
      await tester.pumpAndSettle();
      expect(calendar.added.single.title, 'Practice');
      expect(calendar.added.single.location, 'Riverside Park, 100 River Rd');
      expect(
        calendar.added.single.url.toString(),
        'https://getbattleplan.app/app/g/a/schedule/e/e1',
      );
    });

    testWidgets('the address is a block of its own between the place and '
        'Assignments, and the note sits under the place (#163)', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = FakeCalendarAdder();
      await openSchedule(
        tester,
        role: MemberRole.admin,
        calendar: calendar,
        events: [
          event('e1').copyWith(
            description: 'Bring water',
            location: const EventLocation(
              name: 'Riverside Park',
              address: '100 River Rd',
              note: 'Field 4',
            ),
          ),
        ],
      );
      await openDetails(tester, 'Practice');
      Finder rowOf(String text) =>
          find.ancestor(of: find.text(text), matching: find.byType(PageRow));
      // The place, with its note and Directions, in one row.
      expect(rowOf('Riverside Park'), findsOneWidget);
      expect(
        find.descendant(
          of: rowOf('Riverside Park'),
          matching: find.text('Field 4'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: rowOf('Riverside Park'),
          matching: find.text('Directions'),
        ),
        findsOneWidget,
      );
      // The address in the next, with its own icon, to read or copy.
      final address = rowOf('100 River Rd');
      expect(address, findsOneWidget);
      expect(
        find.descendant(of: address, matching: find.text('Riverside Park')),
        findsNothing,
      );
      expect(
        find.descendant(of: address, matching: find.byIcon(AppIcons.address)),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: address, matching: find.byType(SelectionArea)),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Address: 100 River Rd'), findsOneWidget);
      // In that order, down to Assignments.
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Riverside Park'), lessThan(top('Field 4')));
      expect(top('Field 4'), lessThan(top('100 River Rd')));
      expect(top('100 River Rd'), lessThan(top('Bring water')));
      expect(top('Bring water'), lessThan(top('Assignments')));
      // Add to calendar: the place is the location, and the note leads the
      // notes.
      await tester.tap(find.byTooltip('Add to calendar'));
      await tester.pumpAndSettle();
      expect(calendar.added.single.location, 'Riverside Park, 100 River Rd');
      expect(
        calendar.added.single.description,
        'Where: Field 4\n\nBring water',
      );
      semantics.dispose();
    });

    testWidgets('a place with no name shows its address once, with its note '
        '(#163)', (tester) async {
      await openSchedule(
        tester,
        events: [
          event('e1').copyWith(
            location: const EventLocation(
              address: '100 River Rd',
              note: 'In the back',
            ),
          ),
        ],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('100 River Rd'), findsOneWidget);
      expect(find.text('In the back'), findsOneWidget);
      expect(find.byIcon(AppIcons.address), findsNothing);
    });

    testWidgets("a place that's only a pin on Google Maps says so in chat, "
        'on the schedule, and in the calendar, not nothing (#149)', (
      tester,
    ) async {
      final calendar = FakeCalendarAdder();
      final pinned = event('e1')
          .copyWith(location: const EventLocation(placeId: 'ChIJpinonly'));
      final card = Message(
        id: 'm-e1',
        groupId: const GroupId('a'),
        authorId: 'coach',
        authorName: 'Coach Lee',
        type: MessageType.event,
        text: 'Practice',
        eventId: 'e1',
        createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      await openSchedule(
        tester,
        tapSchedule: false,
        events: [pinned],
        messages: FakeMessageRepository([card]),
        calendar: calendar,
      );
      // The chat's card, and Next up over the chat.
      expect(
        find.textContaining('· Pinned on Google Maps', findRichText: true),
        findsWidgets,
      );
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pinned on Google Maps'), findsOneWidget);
      await openDetails(tester, 'Practice');
      expect(find.text('Pinned on Google Maps'), findsOneWidget);
      await tester.tap(find.byTooltip('Add to calendar'));
      await tester.pumpAndSettle();
      expect(calendar.added.single.location, 'Pinned on Google Maps');
    });

    testWidgets("members can't edit, cancel, or delete someone else's", (
      tester,
    ) async {
      await openSchedule(
        tester,
        events: [event('e1').copyWith(createdBy: 'sam')],
      );
      await openDetails(tester, 'Practice');
      expect(find.byTooltip('More actions'), findsNothing);
    });

    testWidgets("an event's website is the last row of its page, only when "
        'it has one, and opens in the browser (#185)', (tester) async {
      final semantics = tester.ensureSemantics();
      final links = FakeLinkOpener();
      final calendar = FakeCalendarAdder();
      await openSchedule(
        tester,
        players: emma(linkedTo: 'coach'),
        linkOpener: links,
        calendar: calendar,
        events: [
          event('e1', title: 'Hitting'),
          event('e2', days: 2, title: 'Fall Cup').copyWith(
            description: 'Bring water',
            website: 'https://example.com/cup?day=2',
          ),
        ],
      );
      // None on the event: no row, and nothing about it in the calendar.
      await openDetails(tester, 'Hitting');
      expect(find.text("Who's going"), findsOneWidget);
      expect(find.text('Website'), findsNothing);
      expect(find.byIcon(AppIcons.link), findsNothing);
      await tester.tap(find.byTooltip('Add to calendar'));
      await tester.pumpAndSettle();
      expect(calendar.added.single.description, isNot(contains('Website')));
      await tester.pageBack();
      await tester.pumpAndSettle();

      // One on the event: a row at the very bottom, under who's going,
      // with the address written without its https://.
      await openDetails(tester, 'Fall Cup');
      final row = find.ancestor(
        of: find.text('Website'),
        matching: find.byType(PageRow),
      );
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('example.com/cup?day=2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.byIcon(AppIcons.openInNew)),
        findsOneWidget,
      );
      double top(String text) => tester.getTopLeft(find.text(text).last).dy;
      expect(top('Bring water'), lessThan(top("Who's going")));
      expect(top("Who's going"), lessThan(top('Website')));
      expect(top('Emma R. #7'), lessThan(top('Website')));
      expect(
        find.bySemanticsLabel(
          'Website, example.com/cup?day=2. Opens in your browser.',
        ),
        findsOneWidget,
      );
      // A tap opens the link itself, outside the app.
      await tester.tap(find.text('Website'));
      await tester.pumpAndSettle();
      expect(links.opened.single.toString(), 'https://example.com/cup?day=2');
      // Add to calendar: the link after the notes.
      await tester.tap(find.byTooltip('Add to calendar'));
      await tester.pumpAndSettle();
      expect(
        calendar.added.last.description,
        'Bring water\n\nWebsite: https://example.com/cup?day=2',
      );
      semantics.dispose();
    });

    testWidgets("a team's assignments, then the reminders, then the website "
        "are at the bottom of the event's page; a group's assignments stay "
        'with the details (#185)', (tester) async {
      final cup = event('e1', title: 'Fall Cup').copyWith(
        description: 'Bring water',
        website: 'https://example.com/cup',
      );
      const reminders = 'Reminders 1 day before';
      Finder panelOf(String text) =>
          find.ancestor(of: find.text(text), matching: find.byType(PageRows));
      Finder inPanelOf(String row, String text) =>
          find.descendant(of: panelOf(row), matching: find.text(text));
      double top(String text) => tester.getTopLeft(find.text(text).last).dy;

      // A team, as its admin, who always has the Assignments row.
      await openSchedule(
        tester,
        role: MemberRole.admin,
        players: emma(),
        events: [cup],
      );
      await openDetails(tester, 'Fall Cup');
      expect(top('Bring water'), lessThan(top("Who's going")));
      expect(top("Who's going"), lessThan(top('Assignments')));
      expect(top('Emma R. #7'), lessThan(top('Assignments')));
      expect(top('Assignments'), lessThan(top(reminders)));
      expect(top(reminders), lessThan(top('Website')));
      // One panel for the three of them, apart from the details'.
      expect(inPanelOf('Website', 'Assignments'), findsOneWidget);
      expect(inPanelOf('Website', reminders), findsOneWidget);
      expect(inPanelOf('Bring water', 'Assignments'), findsNothing);
      expect(inPanelOf('Bring water', reminders), findsNothing);
      // With no website, the reminders are last, under the assignments.
      await tester.pumpWidget(const SizedBox());
      await openSchedule(
        tester,
        role: MemberRole.admin,
        players: emma(),
        events: [cup.copyWith(website: null)],
      );
      await openDetails(tester, 'Fall Cup');
      expect(find.text('Website'), findsNothing);
      expect(top("Who's going"), lessThan(top('Assignments')));
      expect(top('Assignments'), lessThan(top(reminders)));
      expect(inPanelOf('Assignments', reminders), findsOneWidget);

      // A group: the assignments where they were, under the notes, and
      // the reminders and the website at the bottom.
      await tester.pumpWidget(const SizedBox());
      await openSchedule(
        tester,
        role: MemberRole.admin,
        basicGroup: true,
        events: [cup],
      );
      await openDetails(tester, 'Fall Cup');
      expect(top('Bring water'), lessThan(top('Assignments')));
      expect(top('Assignments'), lessThan(top("Who's going")));
      expect(top("Who's going"), lessThan(top(reminders)));
      expect(top(reminders), lessThan(top('Website')));
      expect(inPanelOf('Bring water', 'Assignments'), findsOneWidget);
      expect(inPanelOf('Bring water', reminders), findsNothing);
      expect(inPanelOf('Website', reminders), findsOneWidget);
      expect(inPanelOf('Website', 'Assignments'), findsNothing);

      // A group's event with no reminders and no website has nothing
      // under who's going.
      await tester.pumpWidget(const SizedBox());
      await openSchedule(
        tester,
        role: MemberRole.admin,
        basicGroup: true,
        events: [cup.copyWith(website: null, reminderOffsets: const [])],
      );
      await openDetails(tester, 'Fall Cup');
      expect(find.text(reminders), findsNothing);
      expect(find.text('Website'), findsNothing);
      expect(find.byType(PageRows), findsOneWidget);
    });

    testWidgets('the Website box saves what is typed as an https link, '
        "refuses what isn't a web address, and an edit can take it off "
        '(#185)', (tester) async {
      final rsvps = await openSchedule(tester, role: MemberRole.admin);
      await tester.tap(find.byTooltip('New event'));
      await tester.pumpAndSettle();
      Finder box() => find.widgetWithText(TextField, 'Website');
      await moreOptions(tester);
      await tester.ensureVisible(box());
      // Not a web address: Save stops at the box and says so.
      await tester.enterText(box(), 'the cup page');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.events, isEmpty);
      expect(find.text('Enter a web address, like example.com'), findsWidgets);
      // Typed the way people say it: saved with https:// before it.
      await tester.enterText(box(), ' example.com/cup ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        rsvps.events.events.values.single.website,
        'https://example.com/cup',
      );
      expect(find.text('Website'), findsOneWidget);
      expect(find.text('example.com/cup'), findsOneWidget);
      // An edit opens with the link, and emptying the box takes it off.
      await menu(tester, 'Edit');
      expect(
        tester.widget<TextField>(box()).controller!.text,
        'https://example.com/cup',
      );
      await tester.enterText(box(), '');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.events.values.single.website, isNull);
      expect(find.text('Website'), findsNothing);
    });
  });

  group('cancel and delete (SCHED-6, SCHED-7)', () {
    /// A box of the Cancel event question (#171).
    bool checked(WidgetTester tester, String label) => tester
        .widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, label))
        .value!;
    final noteBox = find.widgetWithText(TextField, 'Note (optional)');

    testWidgets('canceling asks how: a note, Notify team checked, and Post '
        'to chat checked for an event within a week (#171)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1', days: 3)],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Cancel event');
      expect(
        find.text('It stays on the schedule, struck through, and RSVPs close.'),
        findsOneWidget,
      );
      expect(checked(tester, 'Notify team'), isTrue);
      expect(checked(tester, 'Post to chat'), isTrue);
      expect(tester.widget<TextField>(noteBox).maxLength, 200);
      await tester.enterText(noteBox, '  Rained out,   makeup TBD ');
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel event'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['cancel e1']);
      expect(
        rsvps.events.lastCancel,
        const CancelOptions(postToChat: true, note: 'Rained out, makeup TBD'),
      );
      // The event's page says it's off, and why.
      expect(find.text('Canceled'), findsOneWidget);
      expect(find.text('Rained out, makeup TBD'), findsOneWidget);
    });

    testWidgets('an event over a week off starts with Post to chat '
        'unchecked, and with Notify team unchecked too it cancels silently '
        '(#171)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1', days: 10)],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Cancel event');
      expect(checked(tester, 'Notify team'), isTrue);
      expect(checked(tester, 'Post to chat'), isFalse);
      await tester.tap(find.text('Notify team'));
      await tester.pump();
      expect(checked(tester, 'Notify team'), isFalse);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel event'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['cancel e1']);
      expect(rsvps.events.lastCancel, const CancelOptions(notify: false));
      // No note: the page says Canceled and nothing more.
      expect(find.text('Canceled'), findsOneWidget);
      expect(rsvps.events.events['e1']!.cancelNote, isEmpty);
    });

    testWidgets('checking Post to chat on a far-off event posts it, and '
        'Keep cancels nothing (#171)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1', days: 30)],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Cancel event');
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, isEmpty);
      expect(rsvps.events.lastCancel, isNull);
      await menu(tester, 'Cancel event');
      await tester.tap(find.text('Post to chat'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel event'));
      await tester.pumpAndSettle();
      expect(rsvps.events.lastCancel, const CancelOptions(postToChat: true));
    });

    testWidgets('the rest of a series asks the same, once for all of them '
        '(#171)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event('s-1', days: 2, seriesId: 's'),
          event('s-2', days: 4, seriesId: 's', title: 'Thursday practice'),
        ],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Cancel event');
      await tester.tap(find.text('This and following events'));
      await tester.pumpAndSettle();
      expect(
        find.text('Cancel this and the following events?'),
        findsOneWidget,
      );
      expect(checked(tester, 'Notify team'), isTrue);
      expect(checked(tester, 'Post to chat'), isTrue);
      await tester.enterText(noteBox, 'Season over');
      await tester.tap(find.text('Notify team'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel event'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['cancelSeries following']);
      expect(
        rsvps.events.lastCancel,
        const CancelOptions(
          notify: false,
          postToChat: true,
          note: 'Season over',
        ),
      );
      for (final id in ['s-1', 's-2']) {
        expect(rsvps.events.events[id]!.isCanceled, isTrue);
        expect(rsvps.events.events[id]!.cancelNote, 'Season over');
      }
    });

    testWidgets("the chat's card of a canceled event says why, and a "
        "cancel's card for the rest of a series how many went with it "
        '(#171)', (tester) async {
      final off = event('e1', days: 2).copyWith(
        canceledAt: DateTime.now(),
        canceledBy: 'coach',
        cancelNote: 'Rained out, makeup TBD',
      );
      Message card(String id, {int canceledCount = 0}) => Message(
        id: id,
        groupId: const GroupId('a'),
        authorId: 'coach',
        authorName: 'Coach Lee',
        type: MessageType.event,
        text: 'Canceled: Practice',
        eventId: 'e1',
        canceledCount: canceledCount,
        createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      await openSchedule(
        tester,
        tapSchedule: false,
        events: [off],
        messages: FakeMessageRepository([card('m1', canceledCount: 9)]),
      );
      final inCard = find.descendant(
        of: find.byType(EventCard),
        matching: find.text('Rained out, makeup TBD'),
      );
      expect(inCard, findsOneWidget);
      // CANCELED across the card, over the reason (#196).
      final band = find.descendant(
        of: find.byType(EventCard),
        matching: find.text('CANCELED'),
      );
      expect(band, findsOneWidget);
      expect(tester.getRect(band).bottom, lessThan(tester.getRect(inCard).top));
      expect(
        find.text('9 practices canceled, starting with this one.'),
        findsOneWidget,
      );
    });

    testWidgets('a card for one canceled event, or any other card of it, '
        'says nothing about more (#171)', (tester) async {
      final off = event(
        'e1',
        days: 2,
      ).copyWith(canceledAt: DateTime.now(), canceledBy: 'coach');
      await openSchedule(
        tester,
        tapSchedule: false,
        events: [off],
        messages: FakeMessageRepository([
          Message(
            id: 'm1',
            groupId: const GroupId('a'),
            authorId: 'coach',
            authorName: 'Coach Lee',
            type: MessageType.event,
            text: 'Canceled: Practice',
            eventId: 'e1',
            canceledCount: 1,
            createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
          ),
        ]),
      );
      expect(
        find.descendant(
          of: find.byType(EventCard),
          matching: find.text('CANCELED'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('starting with this one'), findsNothing);
    });

    testWidgets('canceling a one-off event keeps it, struck through', (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1', days: 10)],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Cancel event');
      expect(find.text('Cancel this event?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel event'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['cancel e1']);
      expect(find.text('Canceled'), findsOneWidget);
    });

    testWidgets('deleting within a week suggests canceling instead', (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Delete');
      expect(find.text('Cancel instead'), findsOneWidget);
      await tester.tap(find.text('Cancel instead'));
      await tester.pumpAndSettle();
      // It asks how, as Cancel event does (#171), and Keep changes nothing.
      expect(find.text('Cancel this event?'), findsOneWidget);
      expect(checked(tester, 'Notify team'), isTrue);
      expect(checked(tester, 'Post to chat'), isTrue);
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, isEmpty);
      expect(find.text('Canceled'), findsNothing);
      await menu(tester, 'Delete');
      await tester.tap(find.text('Cancel instead'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Notify team'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel event'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['cancel e1']);
      expect(
        rsvps.events.lastCancel,
        const CancelOptions(notify: false, postToChat: true),
      );

      await tester.pageBack();
      await tester.pumpAndSettle();
      await openDetails(tester, 'Practice');
      await menu(tester, 'Delete');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls.last, 'delete e1');
      expect(find.text('Event deleted.'), findsOneWidget);
    });

    testWidgets('a series asks "This and following" and says what goes', (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event('s-1', days: 10, seriesId: 's'),
          event('s-2', days: 12, seriesId: 's'),
        ],
      );
      rsvps.events
        ..dryRunResult = const SeriesResult(removed: 4, removedRsvps: 9)
        ..series['s'] = const EventSeries(
          id: 's',
          groupId: GroupId('a'),
          timeZone: zone,
          createdBy: 'coach',
          recurrence: Recurrence(
            freq: RepeatFreq.weekly,
            startDate: '2026-10-13',
            byWeekday: [2, 4],
            untilDate: '2026-12-17',
          ),
        );
      await openDetails(tester, 'Practice');
      expect(
        find.text('Repeats weekly on Tue and Thu until Dec 17'),
        findsOneWidget,
      );
      await menu(tester, 'Delete');
      expect(find.text('This event'), findsOneWidget);
      await tester.tap(find.text('This and following events'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Removes 4 practices; 9 people had answered.'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, [
        'deleteSeries following dry',
        'deleteSeries following',
      ]);
      expect(rsvps.events.events, isEmpty);
    });

    testWidgets('canceling one event of a series leaves the rest', (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event('s-1', days: 10, seriesId: 's'),
          event('s-2', days: 12, seriesId: 's', title: 'Thursday practice'),
        ],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Cancel event');
      await tester.tap(find.text('This event'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel event'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['cancelSeries this']);
      expect(rsvps.events.events['s-1']!.isCanceled, isTrue);
      expect(rsvps.events.events['s-2']!.isCanceled, isFalse);
    });

    testWidgets('editing a series asks which events first (SCHED-6)', (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('s-1', days: 10, seriesId: 's')],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Edit');
      await tester.tap(find.text('This event'));
      await tester.pumpAndSettle();
      expect(find.text('Edit event'), findsOneWidget);
      // One event of a series doesn't get its own repeat rule.
      expect(find.text('Repeat'), findsNothing);
      await typeTitle(tester, 'Hitting');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, ['updateSeries this']);
      expect(rsvps.events.lastTemplate?.title, 'Hitting');
    });

    testWidgets('an edit shows Notify team once the place or time changes, '
        'checked; unchecked, the change tells nobody (#179)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1')],
      );
      final box = find.widgetWithText(CheckboxListTile, 'Notify team');
      Future<void> place(String from, String to) async {
        await tester.enterText(find.widgetWithText(TextField, from), to);
        await tester.pumpAndSettle();
      }

      await openDetails(tester, 'Practice');
      await menu(tester, 'Edit');
      // Nothing the team would hear about has changed yet, and Post to
      // chat is only for new events.
      expect(box, findsNothing);
      expect(find.text('Post to chat'), findsNothing);
      await place('Riverside Park', 'Field 3');
      await tester.ensureVisible(box);
      expect(tester.widget<CheckboxListTile>(box).value, isTrue);
      // Put back as it was, there's nothing to tell.
      await place('Field 3', 'Riverside Park');
      expect(box, findsNothing);
      await place('Riverside Park', 'Field 3');
      await tester.ensureVisible(box);
      await tester.tap(box);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(box).value, isFalse);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls.last, 'update e1');
      expect(rsvps.events.lastNotify, isFalse);
      expect(rsvps.events.events['e1']!.location?.name, 'Field 3');

      // The next edit starts checked again: a move tells the team unless
      // it's unchecked each time.
      await menu(tester, 'Edit');
      await place('Field 3', 'Field 4');
      await tester.ensureVisible(box);
      expect(tester.widget<CheckboxListTile>(box).value, isTrue);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.lastNotify, isTrue);

      // A new title tells nobody anyway: no box.
      await menu(tester, 'Edit');
      await typeTitle(tester, 'Hitting');
      await tester.pumpAndSettle();
      expect(box, findsNothing);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.events['e1']!.title, 'Hitting');
      expect(rsvps.events.lastNotify, isTrue);
    });

    testWidgets("a canceled event's edit tells nobody, so it shows no Notify "
        'team (#179)', (tester) async {
      await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('e1', canceledAt: DateTime.utc(2026))],
      );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Edit');
      await tester.enterText(
        find.widgetWithText(TextField, 'Riverside Park'),
        'Field 3',
      );
      await tester.pumpAndSettle();
      expect(find.text('Notify team'), findsNothing);
    });

    testWidgets('a series edit, of this event or the following ones, keeps '
        'quiet when Notify team is unchecked (#179)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [
          event('s-1', days: 10, seriesId: 's'),
          event('s-2', days: 12, seriesId: 's'),
        ],
      );
      final box = find.widgetWithText(CheckboxListTile, 'Notify team');
      await openDetails(tester, 'Practice');
      // Saving goes back to the event's page, where the next edit starts.
      for (final scope in ['This event', 'This and following events']) {
        await menu(tester, 'Edit');
        await tester.tap(find.text(scope));
        await tester.pumpAndSettle();
        expect(box, findsNothing);
        await tester.enterText(
          find.widgetWithText(TextField, 'Riverside Park'),
          'Field 3',
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(box);
        await tester.tap(box);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(rsvps.events.lastNotify, isFalse, reason: scope);
        rsvps.events.lastNotify = null;
      }
      expect(rsvps.events.calls, [
        'updateSeries this',
        'updateSeries following dry',
        'updateSeries following',
      ]);
    });
  });

  testWidgets("a team's schedule shows only its own events, and its filter "
      'has no All my teams (SCHED-2)', (tester) async {
    // Both start now: today on the calendar, whatever the date.
    final now = DateTime.now();
    Event starting(Event e) =>
        e.copyWith(startAt: now, endAt: now.add(const Duration(minutes: 90)));
    await openSchedule(
      tester,
      extraGroups: {'b': testGroup('b', 'Lightning U10')},
      events: [
        starting(event('a1', title: 'Thunder practice')),
        starting(event('b1', title: 'Lightning game', groupId: 'b')),
      ],
    );
    expect(find.text('Thunder practice'), findsOneWidget);
    expect(find.text('Lightning game'), findsNothing);
    // The sheet keeps the type chips; every team's events are Your
    // schedule's, on Teams (test/your_schedule_test.dart).
    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    expect(find.byType(FilterChip), findsNWidgets(EventFilter.values.length));
    expect(find.text('All my teams'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    await tester.tap(find.byType(ModalBarrier).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dot-a1')), findsOneWidget);
    expect(find.byKey(const ValueKey('dot-b1')), findsNothing);
    expect(find.text('Lightning game'), findsNothing);
  });

  group('event cards in chat (CHAT-11)', () {
    Message card(
      String eventId, {
      String? seriesId,
      String text = 'Practice',
    }) => Message(
      id: 'm-$eventId',
      groupId: const GroupId('a'),
      authorId: 'coach',
      authorName: 'Coach Lee',
      type: MessageType.event,
      text: text,
      eventId: eventId,
      seriesId: seriesId,
      createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
    );

    testWidgets('shows the event and opens it', (tester) async {
      await openSchedule(
        tester,
        tapSchedule: false,
        events: [event('e1', title: 'vs. Eagles', type: EventType.game)],
        messages: FakeMessageRepository([card('e1')]),
      );
      expect(find.text('vs. Eagles'), findsOneWidget);
      // The time, and the place under it: in the tests' font, wider than the
      // app's, both don't fit on one line (#209).
      expect(find.text('6:00–7:30 PM\nRiverside Park'), findsOneWidget);
      await tester.tap(find.text('vs. Eagles'));
      await tester.pumpAndSettle();
      expect(find.text('Directions'), findsOneWidget);
    });

    testWidgets('a reminder posted by hand says so, and how many players '
        "haven't answered (SCHED-8)", (tester) async {
      await openSchedule(
        tester,
        tapSchedule: false,
        events: [event('e1', counts: const RsvpCounts(going: 1))],
        players: FakePlayerRepository(const [
          Player(
            id: PlayerId('p1'),
            groupId: GroupId('a'),
            displayName: 'Emma',
          ),
          Player(
            id: PlayerId('p2'),
            groupId: GroupId('a'),
            displayName: 'Liam',
          ),
          Player(id: PlayerId('p3'), groupId: GroupId('a'), displayName: 'Ava'),
        ]),
        messages: FakeMessageRepository([card('e1').copyWith(reminder: true)]),
      );
      expect(find.text('Reminder'), findsOneWidget);
      // How many on the team are still to answer, which is what it's
      // for; how many are going isn't on a card in the chat (#196).
      expect(find.text("2 haven't answered"), findsOneWidget);
      expect(find.textContaining('/3 going', findRichText: true), findsNothing);
    });

    testWidgets('answers Going right on the card, which has no count of '
        "who's going (#196)", (tester) async {
      final rsvps = await openSchedule(
        tester,
        basicGroup: true,
        tapSchedule: false,
        events: [event('e1', title: 'vs. Eagles', type: EventType.game)],
        messages: FakeMessageRepository([card('e1')]),
      );
      // The card's buttons; Next up at the top of the chat has its own (#43).
      Finder onCard(Finder f) =>
          find.descendant(of: find.byType(EventCard), matching: f);
      expect(onCard(find.byType(SegmentedButton<RsvpStatus>)), findsOneWidget);
      expect(onCard(find.text('Are you going?')), findsOneWidget);
      // The count is on the schedule's cards and the event's page (the
      // owner, 2026-12-12: "remove the line for who is going when it is
      // posted to chat as well.").
      final count = find.textContaining('/20 going', findRichText: true);
      expect(count, findsNothing);
      await tester.tap(onCard(find.text('Going')));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      expect(rsvps.rsvps.single.participantId, 'coach');
      expect(count, findsNothing);
      // Still in the chat: answering doesn't open the event.
      expect(find.text('Directions'), findsNothing);
      // Going again clears it, as on the schedule (#44).
      await tester.tap(onCard(find.text('Going')));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps, isEmpty);
      expect(find.text('Answer cleared'), findsOneWidget);
    });

    testWidgets('guardians answer for each player on the card (PLAYER-6)', (
      tester,
    ) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Emma Rivera',
                jerseyNumber: '7',
              ),
              Player(
                id: PlayerId('p2'),
                groupId: GroupId('a'),
                displayName: 'Liam Rivera',
              ),
            ])
            ..links.addAll(const [
              GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
              GuardianLink(
                playerId: PlayerId('p2'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
            ]);
      final rsvps = await openSchedule(
        tester,
        tapSchedule: false,
        players: players,
        events: [event('e1')],
        messages: FakeMessageRepository([card('e1')]),
      );
      // One row per player, by first name, and no All my players row
      // (PLAYER-11). Only the card: Next up above the chat asks about Emma
      // too (#223).
      Finder onCard(Finder what) =>
          find.descendant(of: find.byType(EventCard), matching: what);
      expect(
        onCard(find.byType(SegmentedButton<RsvpStatus>)),
        findsNWidgets(2),
      );
      expect(find.text('All my players'), findsNothing);
      expect(onCard(find.text('Emma?')), findsOneWidget);
      expect(onCard(find.text('Liam?')), findsOneWidget);
      await tester.tap(onCard(find.text('Going')).last);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p2');
      // The question, with no count beside it (#196); the dot by Emma's
      // name says she's still to answer (#85).
      expect(find.textContaining('/2 going', findRichText: true), findsNothing);
      expect(find.text('Are your players going?'), findsOneWidget);
    });

    testWidgets('a guardian of two players answers each on their own row on '
        'the card, with no All my players row (PLAYER-11)', (tester) async {
      final players =
          FakePlayerRepository(const [
              Player(
                id: PlayerId('p1'),
                groupId: GroupId('a'),
                displayName: 'Emma',
              ),
              Player(
                id: PlayerId('p2'),
                groupId: GroupId('a'),
                displayName: 'Liam',
              ),
            ])
            ..links.addAll(const [
              GuardianLink(
                playerId: PlayerId('p1'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
              GuardianLink(
                playerId: PlayerId('p2'),
                groupId: GroupId('a'),
                uid: UserId('coach'),
              ),
            ]);
      final rsvps = await openSchedule(
        tester,
        tapSchedule: false,
        players: players,
        events: [event('e1')],
        messages: FakeMessageRepository([card('e1')]),
      );
      expect(find.text('All my players'), findsNothing);
      Finder row(String id) => find.byWidgetPredicate(
        (w) => w is RsvpButtons && w.participant.id == id,
      );
      expect(find.byType(RsvpButtons), findsNWidgets(2));
      expect(
        find.descendant(of: row('p1'), matching: find.text('Emma?')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row('p2'), matching: find.text('Liam?')),
        findsOneWidget,
      );
      // Emma's Can't go answers for Emma alone.
      await tester.tap(
        find.descendant(of: row('p1'), matching: find.text("Can't go")),
      );
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p1');
      expect(rsvps.rsvps.single.status, RsvpStatus.notGoing);
      // Then Liam's Going, for Liam alone; Emma's stays.
      await tester.tap(
        find.descendant(of: row('p2'), matching: find.text('Going')),
      );
      await tester.pumpAndSettle();
      expect(rsvps.rsvps, hasLength(2));
      expect(
        rsvps.rsvps.firstWhere((r) => r.participantId == 'p1').status,
        RsvpStatus.notGoing,
      );
      expect(
        rsvps.rsvps.firstWhere((r) => r.participantId == 'p2').status,
        RsvpStatus.going,
      );
      // No count of who's going on the card (#196).
      expect(find.textContaining('/2 going', findRichText: true), findsNothing);
    });

    testWidgets('canceled and RSVP-off cards take no answers', (tester) async {
      await openSchedule(
        tester,
        tapSchedule: false,
        events: [
          event('e1', title: 'Drill', canceledAt: DateTime.now()),
          event('e2', title: 'Dinner').copyWith(rsvpEnabled: false),
        ],
        messages: FakeMessageRepository([card('e1'), card('e2')]),
      );
      expect(find.text('Drill'), findsOneWidget);
      expect(find.text('Dinner'), findsOneWidget);
      expect(find.byType(SegmentedButton<RsvpStatus>), findsNothing);
    });

    testWidgets('says when the event was deleted', (tester) async {
      await openSchedule(
        tester,
        tapSchedule: false,
        messages: FakeMessageRepository([card('gone')]),
      );
      expect(find.text('Event deleted'), findsOneWidget);
    });

    testWidgets("a series' card shows the next event once its own is gone", (
      tester,
    ) async {
      final messages = FakeMessageRepository([
        card(
          'gone',
          seriesId: 's',
          text: 'Practice · Tue and Thu, Oct 13 – Dec 17',
        ),
      ]);
      final rsvps = await openSchedule(
        tester,
        tapSchedule: false,
        events: [
          event('s-old', days: -3, seriesId: 's', title: 'Old practice'),
          event('s-2', days: 2, seriesId: 's', title: 'Thursday practice'),
          event('s-3', days: 4, seriesId: 's', title: 'Later practice'),
        ],
        messages: messages,
      );
      rsvps.events.series['s'] = const EventSeries(
        id: 's',
        groupId: GroupId('a'),
        timeZone: zone,
        createdBy: 'coach',
        recurrence: Recurrence(
          freq: RepeatFreq.daily,
          startDate: '2026-10-13',
          count: 10,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Event deleted'), findsNothing);
      expect(find.text('Thursday practice'), findsOneWidget);
      await tester.tap(find.text('Thursday practice'));
      await tester.pumpAndSettle();
      expect(find.text('Directions'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // With nothing ahead, it shows the series as posted.
      for (final id in ['s-2', 's-3']) {
        await rsvps.events.deleteEvent(rsvps.events.events[id]!);
      }
      await tester.pumpAndSettle();
      expect(
        find.text('Practice · Tue and Thu, Oct 13 – Dec 17'),
        findsOneWidget,
      );
      expect(find.text('Event deleted'), findsNothing);
    });
  });

  group('review fixes', () {
    testWidgets('two players with one first name are told apart by their '
        "last name's initial in Who's going and RSVP for a player (#173)", (
      tester,
    ) async {
      final players = FakePlayerRepository(const [
        Player(
          id: PlayerId('p1'),
          groupId: GroupId('a'),
          displayName: 'Easton Lewis',
          jerseyNumber: '5',
        ),
        Player(
          id: PlayerId('p2'),
          groupId: GroupId('a'),
          displayName: 'Easton Moore',
          jerseyNumber: '11',
        ),
        Player(id: PlayerId('p3'), groupId: GroupId('a'), displayName: 'Ava'),
      ]);
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        players: players,
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('NO REPLY · 3'), findsOneWidget);
      for (final name in ['Easton L. #5', 'Easton M. #11', 'Ava']) {
        await tester.ensureVisible(find.text(name));
        expect(find.text(name), findsOneWidget, reason: name);
      }
      // Each dog tag has both initials.
      expect(find.text('EL'), findsOneWidget);
      expect(find.text('EM'), findsOneWidget);
      // Picking one to answer for names them the same way.
      await tester.ensureVisible(find.text('RSVP for a player'));
      await tester.tap(find.text('RSVP for a player'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Easton M. #11').last);
      await tester.pumpAndSettle();
      expect(find.text('RSVP for Easton M. #11'), findsOneWidget);
      await tester.tap(find.text('Going').last);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p2');
      // What's saved is still the player's whole name.
      expect(rsvps.rsvps.single.participantName, 'Easton Moore');
    });

    testWidgets('admins set answers for players only on a team; nobody '
        'else is listed (SCHED-4, PLAYER-6)', (tester) async {
      final players = FakePlayerRepository(const [
        Player(
          id: PlayerId('p1'),
          groupId: GroupId('a'),
          displayName: 'Emma Rivera',
        ),
      ]);
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        players: players,
        extraMembers: [
          testMembership('a', 'pat', role: MemberRole.admin, name: 'Pat Kim'),
        ],
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      expect(find.text('Pat Kim'), findsNothing);
      expect(find.text('NO REPLY · 1'), findsWidgets);
      // A player's row sets their answer.
      await tester.ensureVisible(find.text('Emma R.'));
      await tester.tap(find.text('Emma R.'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Going').last);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.participantId, 'p1');
      expect(find.text('GOING · 1'), findsOneWidget);
      // "RSVP for a player", by Who's going, lists the players and no
      // members; the menu doesn't have it.
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      expect(find.text('RSVP for a player'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('RSVP for a player'));
      await tester.tap(find.text('RSVP for a player'));
      await tester.pumpAndSettle();
      expect(find.text('Pat Kim'), findsNothing);
      await tester.tap(find.text('Emma R.').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text("Can't go").last);
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.notGoing);
    });

    Event allDay(
      String id, {
      required int firstDay,
      int lastDay = 0,
      String timeZone = zone,
      String title = 'Tournament',
      String? seriesId,
    }) {
      final first = addDays(today(), firstDay);
      final last = addDays(today(), lastDay < firstDay ? firstDay : lastDay);
      return event(id, title: title, seriesId: seriesId).copyWith(
        allDay: true,
        timeZone: timeZone,
        startDate: dateKey(first),
        endDate: dateKey(last),
        startAt: ZonedTime.instantOf(timeZone, first, 0),
        endAt: ZonedTime.instantOf(timeZone, addDays(last, 1), 0),
      );
    }

    testWidgets('all-day events stay in Upcoming through their last day, '
        'whatever their zone (SCHED-9)', (tester) async {
      final rsvps = await openSchedule(
        tester,
        basicGroup: true,
        events: [
          // Midnight in New York is before midnight in Chicago.
          allDay(
            'ny',
            firstDay: 0,
            timeZone: 'America/New_York',
            title: 'Jamboree',
          ),
          allDay('t', firstDay: -2, lastDay: 1),
          allDay('done', firstDay: -3, lastDay: -1, title: 'Camp'),
          event('p'),
        ],
      );
      rsvps.put(
        Rsvp(
          eventId: const EventId('ny'),
          groupId: const GroupId('a'),
          participantType: ParticipantType.member,
          participantId: 'coach',
          participantName: 'Coach Lee',
          status: RsvpStatus.going,
          eventStartAt: rsvps.events.events['ny']!.startAt,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Jamboree'), findsOneWidget);
      expect(find.text('Tournament'), findsOneWidget);
      expect(find.text('Camp'), findsNothing);
      // Its answer is read too, though it starts before today here: the
      // ongoing events show their rows, which can't change, and only
      // Practice's can.
      final choices = tester
          .widgetList<RsvpChoice>(find.byType(RsvpChoice))
          .toList();
      expect(choices.where((c) => c.onChanged != null), hasLength(1));
      // Between midnight in New York and midnight in Chicago, the Jamboree
      // is over where it is, so it shows no answer row (its day is still
      // today here, so it stays in Upcoming).
      final nyOver = DateTime.now().isAfter(rsvps.events.events['ny']!.endAt);
      if (!nyOver) {
        expect(choices.where((c) => c.current == RsvpStatus.going), isNotEmpty);
      }
      // By day: the tournament began two days ago, then today, then
      // tomorrow.
      final y = [
        for (final t in ['Tournament', 'Jamboree', 'Practice'])
          tester.getTopLeft(find.text(t)).dy,
      ];
      expect(y[0], lessThan(y[1]));
      expect(y[1], lessThan(y[2]));

      await tester.tap(find.text('Past'));
      await tester.pumpAndSettle();
      expect(find.text('Camp'), findsOneWidget);
      expect(find.text('Tournament'), findsNothing);
      expect(find.text('Jamboree'), findsNothing);
    });

    testWidgets('Past reads the answers on the events it shows, not the '
        'oldest', (tester) async {
      final rsvps = await openSchedule(
        tester,
        events: [
          event('p1', days: -10, title: 'Older game'),
          event('p2', days: -3, title: 'Newer game'),
        ],
      );
      await tester.tap(find.text('Past'));
      await tester.pumpAndSettle();
      final oldest = rsvps.events.events['p1']!.startAt;
      final todayStart = ZonedTime.instantOf(zone, today(), 0);
      expect(rsvps.windows.last, (from: oldest, until: todayStart));
    });

    testWidgets('a "This event" edit of an all-day series event has no '
        'last day', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [allDay('s-1', firstDay: 10, seriesId: 's')],
      );
      await openDetails(tester, 'Tournament');
      await menu(tester, 'Edit');
      await tester.tap(find.text('This event'));
      await tester.pumpAndSettle();
      expect(find.text('Edit event'), findsOneWidget);
      expect(find.text('Last day'), findsNothing);
      expect(rsvps.events.calls, isEmpty);
    });

    testWidgets('"This and following" on a series that ends after N events '
        'previews what saving makes, and says what it adds (SCHED-6)', (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        events: [event('s-5', days: 7, seriesId: 's')],
      );
      // Daily, 10 events; the 5th is a week from today, 4 come before it.
      rsvps.events
        ..dryRunResult = const SeriesResult(created: 2, updated: 4)
        ..series['s'] = EventSeries(
          id: 's',
          groupId: const GroupId('a'),
          timeZone: zone,
          createdBy: 'coach',
          recurrence: Recurrence(
            freq: RepeatFreq.daily,
            startDate: dateKey(addDays(today(), 3)),
            count: 10,
          ),
        );
      await openDetails(tester, 'Practice');
      await menu(tester, 'Edit');
      await tester.tap(find.text('This and following events'));
      await tester.pumpAndSettle();
      // The whole series' count, as it was made...
      expect(find.text('10 events'), findsOneWidget);
      // ...and the 6 left from this one on, as the server keeps them.
      await tester.scrollUntilVisible(
        find.textContaining('6 practices · '),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('6 practices · '), findsOneWidget);
      expect(find.byType(ActionChip), findsNWidgets(6));

      await tester.tap(find.text('Save'));
      // The saving bar runs while the dialog is open, so it never settles;
      // pump through the dialog's entrance instead.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Adds 2 practices.'), findsOneWidget);
      await tester.tap(find.text('Save').last);
      await tester.pumpAndSettle();
      expect(rsvps.events.calls, [
        'updateSeries following dry',
        'updateSeries following',
      ]);
    });
  });

  group('time zones (SCHED-9)', () {
    testWidgets("rows and chat cards show the event's time and mine", (
      tester,
    ) async {
      // A game in New York, seen from Chicago.
      final away = event(
        'e1',
        title: 'vs. Eagles',
        type: EventType.game,
      ).copyWith(timeZone: 'America/New_York');
      final msg = Message(
        id: 'm-e1',
        groupId: const GroupId('a'),
        authorId: 'coach',
        authorName: 'Coach Lee',
        type: MessageType.event,
        text: 'vs. Eagles',
        eventId: 'e1',
        createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      await openSchedule(
        tester,
        tapSchedule: false,
        events: [away],
        messages: FakeMessageRepository([msg]),
      );
      // Times have a (narrow) space before PM.
      expect(
        find.textContaining(RegExp(r'^7:00\sPM E[DS]T · 6:00\sPM your time$')),
        findsOneWidget,
      );
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(RegExp(r'6:00\sPM your time')),
        findsOneWidget,
      );
    });
  });

  group('notes on answers (#198, SCHED-4, SCHED-5)', () {
    RsvpNote note(String id, String text, {String eventId = 'e1'}) => RsvpNote(
      eventId: EventId(eventId),
      groupId: const GroupId('a'),
      participantType: ParticipantType.player,
      participantId: id,
      note: text,
    );
    Rsvp answer(String id, String name, RsvpStatus status) => Rsvp(
      eventId: const EventId('e1'),
      groupId: const GroupId('a'),
      participantType: ParticipantType.player,
      participantId: id,
      participantName: name,
      status: status,
    );
    // Emma (Coach Lee's) and Liam (not), on the roster.
    FakePlayerRepository two() =>
        FakePlayerRepository(const [
            Player(
              id: PlayerId('p1'),
              groupId: GroupId('a'),
              displayName: 'Emma Rivera',
            ),
            Player(
              id: PlayerId('p2'),
              groupId: GroupId('a'),
              displayName: 'Liam Park',
            ),
          ])
          ..links.add(
            const GuardianLink(
              playerId: PlayerId('p1'),
              groupId: GroupId('a'),
              uid: UserId('coach'),
            ),
          );
    void seed(FakeRsvpRepository rsvps) => rsvps
      ..put(answer('p1', 'Emma Rivera', RsvpStatus.notGoing))
      ..put(answer('p2', 'Liam Park', RsvpStatus.going))
      ..putNote(note('p1', 'Out of town'))
      ..putNote(note('p2', 'Have to leave early'));

    testWidgets("an admin reads every note, under each name in Who's "
        'going, and the card counts them', (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        players: two(),
        events: [event('e1')],
      );
      seed(rsvps);
      await tester.pumpAndSettle();
      final semantics = tester.ensureSemantics();
      // The card: a note icon and how many, said as words.
      expect(find.byIcon(AppIcons.rsvpNote), findsOneWidget);
      // The card is one button for a screen reader, which says it.
      expect(find.bySemanticsLabel(RegExp(r'\b2 notes\b')), findsOneWidget);
      // Every note was asked for, not just mine.
      expect(rsvps.noteAsks, everyElement(isNull));

      await openDetails(tester, 'Practice');
      expect(find.text('Out of town'), findsWidgets);
      expect(find.text('Have to leave early'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Note: Have to leave early')),
        findsOneWidget,
      );
      expect(rsvps.noteAsks, everyElement(isNull));
      semantics.dispose();
    });

    testWidgets("a coach who isn't an admin reads every note too", (
      tester,
    ) async {
      final rsvps = await openSchedule(
        tester,
        isCoach: true,
        players: two(),
        events: [event('e1')],
      );
      seed(rsvps);
      await tester.pumpAndSettle();
      await openDetails(tester, 'Practice');
      expect(find.text('Have to leave early'), findsOneWidget);
      expect(rsvps.noteAsks, everyElement(isNull));
    });

    testWidgets("a parent reads only their own player's note", (tester) async {
      final rsvps = await openSchedule(
        tester,
        players: two(),
        events: [event('e1')],
      );
      seed(rsvps);
      await tester.pumpAndSettle();
      // Only Emma's note counts on the card.
      expect(find.byIcon(AppIcons.rsvpNote), findsOneWidget);
      expect(find.text('1'), findsWidgets);
      await openDetails(tester, 'Practice');
      expect(find.text('Out of town'), findsWidgets);
      expect(find.text('Have to leave early'), findsNothing);
      // The reads asked only for mine and my player's, which the rules
      // require (#198): never the whole event's.
      expect(rsvps.noteAsks, isNotEmpty);
      for (final ask in rsvps.noteAsks) {
        expect(ask, unorderedEquals(['coach', 'p1']));
      }
    });

    testWidgets('the note box takes 60 characters and says who sees it, and '
        'Edit note changes it', (tester) async {
      final rsvps = await openSchedule(
        tester,
        players: emma(linkedTo: 'coach'),
        events: [event('e1')],
      );
      await openDetails(tester, 'Practice');
      // No answer, no note: nothing to add a note to yet.
      expect(find.text('Add a note'), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byType(RsvpButtons),
          matching: find.text("Can't go"),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a note'));
      await tester.pumpAndSettle();
      expect(
        find.text('Only coaches, admins, and whoever answers for them see it.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField).last, 'x' * 70);
      await tester.pumpAndSettle();
      expect(find.text('60/60'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.notes.single.note, 'x' * 60);
      expect(rsvps.notes.single.participantId, 'p1');
      expect(rsvps.notes.single.updatedBy, 'coach');

      await tester.tap(find.text('Edit note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Out of town');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.notes.single.note, 'Out of town');

      // Emptied, it's gone, and Add a note is back.
      await tester.tap(find.text('Edit note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.notes, isEmpty);
      expect(find.text('Add a note'), findsOneWidget);
    });

    testWidgets('a note stays when the answer is cleared, and can still be '
        'edited', (tester) async {
      final rsvps = await openSchedule(
        tester,
        players: emma(linkedTo: 'coach'),
        events: [event('e1')],
      );
      rsvps
        ..put(answer('p1', 'Emma Rivera', RsvpStatus.notGoing))
        ..putNote(note('p1', 'Out of town'));
      await openDetails(tester, 'Practice');
      await tester.tap(
        find.descendant(
          of: find.byType(RsvpButtons),
          matching: find.text("Can't go"),
        ),
      );
      await tester.pumpAndSettle();
      expect(rsvps.rsvps, isEmpty);
      expect(rsvps.notes.single.note, 'Out of town');
      expect(
        find.descendant(
          of: find.byType(RsvpButtons),
          matching: find.text('Out of town'),
        ),
        findsOneWidget,
      );
      expect(find.text('Edit note'), findsOneWidget);
    });

    testWidgets("a note that fails to save says so, and one that's refused "
        'says the RSVPs are closed', (tester) async {
      final rsvps = await openSchedule(
        tester,
        players: emma(linkedTo: 'coach'),
        events: [event('e1')],
      );
      rsvps.put(answer('p1', 'Emma Rivera', RsvpStatus.going));
      await openDetails(tester, 'Practice');
      rsvps.failNotes = true;
      await tester.tap(find.text('Add a note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Late');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          "Couldn't save the note. Check your connection and try "
          'again.',
        ),
        findsOneWidget,
      );
      expect(rsvps.notes, isEmpty);
    });

    testWidgets("a canceled event's card shows no note icon", (tester) async {
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        players: two(),
        events: [event('e1', canceledAt: DateTime.utc(2026))],
      );
      rsvps.putNote(note('p1', 'Out of town'));
      await tester.pumpAndSettle();
      expect(find.byIcon(AppIcons.rsvpNote), findsNothing);
    });

    testWidgets("on Jared's phone (402 wide, text at 1.35) a long note wraps "
        'to two lines under the name, and the card fits', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final rsvps = await openSchedule(
        tester,
        role: MemberRole.admin,
        players: two(),
        events: [event('e1')],
        size: const Size(402, 874),
      );
      const long = 'Has to leave at halftime for a recital across town, sorry';
      rsvps
        ..put(answer('p1', 'Emma Rivera', RsvpStatus.notGoing))
        ..putNote(note('p1', long));
      await tester.pumpAndSettle();
      expect(find.byIcon(AppIcons.rsvpNote), findsOneWidget);
      await openDetails(tester, 'Practice');
      // Under Emma's answer, which Coach Lee gives, and in Who's going.
      expect(find.text(long), findsNWidgets(2));
      await tester.ensureVisible(find.text(long).last);
      await tester.pumpAndSettle();
      // Two lines: it wraps rather than running off the row.
      final box = tester.getSize(find.text(long).last);
      expect(box.height, greaterThan(30));
      expect(
        tester.getRect(find.text(long).last).right,
        lessThanOrEqualTo(402),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
