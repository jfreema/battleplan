// The schedule's pure rules (SPEC SCHED-1, SCHED-3, SCHED-9, SCHED-10):
// series expansion against the server's vectors, time zones, the game
// title, counts, and the .ics file.
import 'dart:convert';
import 'dart:io';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/calendar.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:battleplan/features/schedule/domain/website.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

const _ninetyMinutes = Duration(minutes: 90);

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  group('series expansion matches the server (shared vectors)', () {
    // Written by the backend next to its own tests; both sides must produce
    // `expected` from the same rule.
    final file = File('functions/test/unit/fixtures/series_vectors.json');
    final vectors =
        (jsonDecode(file.readAsStringSync()) as Map)['vectors'] as List;
    int minutes(String? hhmm) => hhmm == null
        ? 0
        : int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3));

    for (final v in vectors.cast<Map<String, dynamic>>()) {
      test(v['name'] as String, () {
        final r = v['recurrence'] as Map<String, dynamic>;
        final t = v['times'] as Map<String, dynamic>;
        final rule = Recurrence(
          freq: RepeatFreq.tryParse(r['freq'] as String)!,
          startDate: r['startDate'] as String,
          interval: r['interval'] as int,
          byWeekday: (r['byWeekday'] as List).cast<int>(),
          untilDate: r['untilDate'] as String?,
          count: r['count'] as int?,
          skipDates: (r['skipDates'] as List).cast<String>(),
        );
        final expected = (v['expected'] as List).cast<Map<String, dynamic>>();
        final dates = expandRecurrence(rule).dates;
        expect(dates, [for (final e in expected) e['date']]);

        final draft = EventDraft(
          timeZone: t['timeZone'] as String,
          allDay: t['allDay'] as bool,
          startMinutes: minutes(t['startTime'] as String?),
          endMinutes: minutes(t['endTime'] as String?),
        );
        for (final e in expected) {
          final day = parseDateKey(e['date'] as String);
          expect(
            draft.startOn(day).toIso8601String(),
            DateTime.parse(e['startAt'] as String).toIso8601String(),
            reason: 'start on ${e['date']}',
          );
          expect(
            draft.endOn(day).toIso8601String(),
            DateTime.parse(e['endAt'] as String).toIso8601String(),
            reason: 'end on ${e['date']}',
          );
        }
      });
    }

    test('skip dates that fall on the rule are listed apart', () {
      final out = expandRecurrence(
        const Recurrence(
          freq: RepeatFreq.weekly,
          startDate: '2026-10-13',
          byWeekday: [2, 4],
          untilDate: '2026-10-22',
          skipDates: ['2026-10-15', '2026-10-16'],
        ),
      );
      expect(out.dates, ['2026-10-13', '2026-10-20', '2026-10-22']);
      expect(out.skipped, ['2026-10-15']);
    });

    test('a rule needs days, an end, and an interval of 1 to 8', () {
      const ok = Recurrence(
        freq: RepeatFreq.weekly,
        startDate: '2026-10-13',
        byWeekday: [2],
        count: 4,
      );
      expect(ok.isValid, isTrue);
      expect(ok.copyWith(byWeekday: []).isValid, isFalse);
      expect(ok.copyWith(count: null).isValid, isFalse);
      expect(ok.copyWith(untilDate: '2026-12-01').isValid, isFalse);
      expect(ok.copyWith(interval: 9).isValid, isFalse);
      expect(
        ok.copyWith(count: null, untilDate: '2026-10-01').isValid,
        isFalse,
      );
    });
  });

  test('a day in an address is read only when it is one (#221)', () {
    expect(tryParseDateKey('2026-12-29'), DateTime.utc(2026, 12, 29));
    expect(tryParseDateKey('2028-02-29'), DateTime.utc(2028, 2, 29));
    for (final bad in [
      null,
      '',
      'tomorrow',
      '2026-2-9',
      '2026-02-30',
      '2027-02-29',
      '2026-13-01',
      '2026-12-29T18:00',
      ' 2026-12-29',
      '2026-12-29\n',
    ]) {
      expect(tryParseDateKey(bad), isNull, reason: '$bad');
    }
  });

  group('time zones (SCHED-9)', () {
    test('wall-clock time in a zone becomes the right instant', () {
      // 6 PM in Chicago: CDT (UTC-5) in October, CST (UTC-6) in November.
      expect(
        ZonedTime.instantOf(
          'America/Chicago',
          DateTime.utc(2026, 10, 13),
          18 * 60,
        ),
        DateTime.utc(2026, 10, 13, 23),
      );
      expect(
        ZonedTime.instantOf(
          'America/Chicago',
          DateTime.utc(2026, 11, 3),
          18 * 60,
        ),
        DateTime.utc(2026, 11, 4),
      );
      final wall = ZonedTime.wallClock(
        'America/New_York',
        DateTime.utc(2026, 10, 13, 23),
      );
      expect((wall.hour, wall.minute), (19, 0));
      expect(
        ZonedTime.abbreviation('America/Chicago', DateTime.utc(2026, 10, 13)),
        'CDT',
      );
    });

    test('"6:00 PM CDT · 7:00 PM your time" only when the zones differ', () {
      final l10n = AppLocalizationsEn();
      final e = Event(
        id: const EventId('e'),
        groupId: const GroupId('a'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 10, 13, 23),
        endAt: DateTime.utc(2026, 10, 14, 0, 30),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
      );
      expect(
        otherZoneLine(l10n, e, 'America/New_York'),
        '6:00 PM CDT · 7:00 PM your time',
      );
      expect(otherZoneLine(l10n, e, 'America/Chicago'), isNull);
      expect(
        timeRange(l10n, e, 'America/Chicago', withDay: true),
        'Tue, Oct 13 · 6:00–7:30 PM',
      );
    });

    test('a time range says AM or PM once when both times share it, '
        'with a closed-up dash (SPEC §7.3)', () {
      final l10n = AppLocalizationsEn();
      Event at(DateTime start, Duration length) => Event(
        id: const EventId('e'),
        groupId: const GroupId('a'),
        type: EventType.game,
        title: 'Game',
        startAt: start,
        endAt: start.add(length),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
      );
      const zone = 'America/Chicago';
      // 10:00 AM CDT is 15:00 UTC.
      expect(
        timeRange(
          l10n,
          at(DateTime.utc(2026, 10, 31, 15), _ninetyMinutes),
          zone,
        ),
        '10:00–11:30 AM',
      );
      expect(
        timeRange(
          l10n,
          at(DateTime.utc(2026, 10, 31, 16), _ninetyMinutes),
          zone,
        ),
        '11:00 AM–12:30 PM',
      );
      // Past midnight: the day is said, as before.
      expect(
        timeRange(l10n, at(DateTime.utc(2026, 11, 1, 4), _ninetyMinutes), zone),
        '11:00 PM – Sun, Nov 1 12:30 AM',
      );
    });

    test('all-day events keep their dates in any zone', () {
      final l10n = AppLocalizationsEn();
      final e = Event(
        id: const EventId('e'),
        groupId: const GroupId('a'),
        type: EventType.other,
        title: 'Camp',
        allDay: true,
        startDate: '2026-07-06',
        endDate: '2026-07-08',
        startAt: DateTime.utc(2026, 7, 6, 5),
        endAt: DateTime.utc(2026, 7, 9, 5),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
      );
      expect(
        timeRange(l10n, e, 'Asia/Tokyo', withDay: true),
        'Mon, Jul 6 – Wed, Jul 8 · All day',
      );
      expect(otherZoneLine(l10n, e, 'Asia/Tokyo'), isNull);
    });
  });

  group('the event form (SCHED-3)', () {
    test('a "This and following" preview starts on the series date and '
        "keeps a count series' total, as the server saves it (SCHED-6)", () {
      // Tue and Thu, 10 events, Oct 20 skipped: Oct 13, 15, 22, 27, 29,
      // Nov 3, 5, 10, 12, 17.
      const old = Recurrence(
        freq: RepeatFreq.weekly,
        startDate: '2026-10-13',
        byWeekday: [2, 4],
        count: 10,
        skipDates: ['2026-10-20'],
      );
      expect(datesBefore(old, '2026-10-27'), 3);
      // The Oct 27 event was moved to Wed Oct 28 with "This event".
      final draft = EventDraft(
        timeZone: 'America/Chicago',
        title: 'Practice',
        date: DateTime.utc(2026, 10, 28),
        repeat: RepeatRule.fromRecurrence(old),
        seriesFrom: '2026-10-27',
        countBefore: datesBefore(old, '2026-10-27'),
      );
      // Sent: the whole series' count, from the series date.
      expect(draft.recurrence?.startDate, '2026-10-27');
      expect(draft.recurrence?.count, 10);
      // Shown: the 7 the server keeps from there on.
      expect(draft.savedRecurrence?.count, 7);
      expect(draft.seriesDates?.dates, [
        '2026-10-27',
        '2026-10-29',
        '2026-11-03',
        '2026-11-05',
        '2026-11-10',
        '2026-11-12',
        '2026-11-17',
      ]);
      expect(draft.problemAt(DateTime.utc(2026, 10, 2)), isNull);
      // At least one, even when the count is lowered below what's past.
      final fewer = draft.copyWith(repeat: draft.repeat!.copyWith(count: 2));
      expect(fewer.seriesDates?.dates, ['2026-10-27']);
      // A rule that ends on a date is left as it is.
      final until = draft.copyWith(
        repeat: draft.repeat!.copyWith(
          endsOnDate: true,
          untilDate: '2026-11-05',
        ),
      );
      expect(until.seriesDates?.dates.length, 4);
    });

    test('a location note goes with a place, trimmed, and is checked for '
        'length (#163)', () {
      final now = DateTime.utc(2026, 10, 2);
      final draft = EventDraft(
        timeZone: 'America/Chicago',
        date: DateTime.utc(2026, 10, 13),
        locationName: ' Riverside Park ',
        locationNote: '  Field 4 ',
      );
      expect(
        draft.location,
        const EventLocation(name: 'Riverside Park', note: 'Field 4'),
      );
      expect(draft.template.location?.note, 'Field 4');
      // With an address alone, or a pin alone, too.
      expect(
        draft
            .copyWith(locationName: '', locationAddress: '1 River Rd')
            .location,
        const EventLocation(address: '1 River Rd', note: 'Field 4'),
      );
      expect(
        draft.copyWith(locationName: '', locationPlaceId: 'ChIJpin').location,
        const EventLocation(placeId: 'ChIJpin', note: 'Field 4'),
      );
      // A note alone isn't a place.
      expect(draft.copyWith(locationName: '').location, isNull);
      expect(draft.problemAt(now), isNull);
      expect(
        draft
            .copyWith(locationNote: 'x' * Limits.locationNoteMax)
            .problemAt(now),
        isNull,
      );
      expect(
        draft
            .copyWith(locationNote: 'x' * (Limits.locationNoteMax + 1))
            .problemAt(now),
        DraftProblem.location,
      );
      // An edit, and a duplicate, keep it.
      final e = Event(
        id: const EventId('e'),
        groupId: const GroupId('a'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 10, 13, 23),
        endAt: DateTime.utc(2026, 10, 14, 0, 30),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
        location: const EventLocation(name: 'Riverside Park', note: 'Field 4'),
      );
      expect(EventDraft.fromEvent(e).locationNote, 'Field 4');
      expect(
        EventDraft.fromEvent(e, duplicate: true).location?.note,
        'Field 4',
      );
      expect(EventDraft.fromEvent(e.copyWith(location: null)).locationNote, '');
    });

    // The vectors the server's and the rules' tests read too, so the three
    // can't come to take different links (#185).
    final websites = jsonDecode(
      File('functions/test/unit/fixtures/website_vectors.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;

    test('what is typed in the Website box saves as a web address, with '
        'https:// put before one typed without it, or not at all (#185)', () {
      for (final v
          in (websites['typed'] as List).cast<Map<String, dynamic>>()) {
        final typed = v['typed'] as String;
        final link = websiteFrom(typed);
        final saved = link.isEmpty || isWebsite(link) ? link : null;
        expect(saved, v['saved'], reason: 'typed "$typed"');
      }
    });

    test('a saved website is taken only as a web address, as the server '
        'and the rules take it (#185)', () {
      for (final v
          in (websites['stored'] as List).cast<Map<String, dynamic>>()) {
        final link = v['link'] as String;
        expect(isWebsite(link), v['ok'], reason: '"$link"');
        expect(websiteOf(link), v['ok'] == true ? link : null);
      }
      // As long as the limit, and no longer.
      final most = 'https://example.com/${'a' * (Limits.eventWebsiteMax - 20)}';
      expect(most.length, Limits.eventWebsiteMax);
      expect(isWebsite(most), isTrue);
      expect(isWebsite('${most}a'), isFalse);
      // Nothing saved, or something that isn't text, is no link.
      expect(websiteOf(null), isNull);
      expect(websiteOf(7), isNull);
    });

    test("an event's website is shown without https://, and without the "
        'slash after a bare host (#185)', () {
      expect(websiteLabel('https://example.com'), 'example.com');
      expect(websiteLabel('https://example.com/'), 'example.com');
      expect(websiteLabel('http://www.example.com/cup'), 'www.example.com/cup');
      expect(websiteLabel('https://example.com/cup/'), 'example.com/cup/');
      expect(
        websiteLabel('https://example.com/a?b=https://c.example'),
        'example.com/a?b=https://c.example',
      );
    });

    test('a website goes on the event as a link, is refused when it is not '
        'a web address, and comes with an edit and a duplicate (#185)', () {
      final now = DateTime.utc(2026, 10, 2);
      final draft = EventDraft(
        timeZone: 'America/Chicago',
        title: 'Fall Cup',
        date: DateTime.utc(2026, 10, 13),
        website: '  example.com/cup ',
      );
      expect(draft.savedWebsite, 'https://example.com/cup');
      expect(draft.template.website, 'https://example.com/cup');
      expect(draft.problemAt(now), isNull);
      // None typed: none saved, and nothing to fix.
      final none = draft.copyWith(website: '  ');
      expect(none.savedWebsite, isNull);
      expect(none.template.website, isNull);
      expect(none.problemAt(now), isNull);
      // Anything but a web address stops the save, at the Website box.
      for (final bad in ['example', 'mailto:coach@example.com', 'a b.com']) {
        expect(
          draft.copyWith(website: bad).problemAt(now),
          DraftProblem.website,
          reason: bad,
        );
      }
      // An edit, and a duplicate, keep it.
      final e = Event(
        id: const EventId('e'),
        groupId: const GroupId('a'),
        type: EventType.other,
        title: 'Fall Cup',
        startAt: DateTime.utc(2026, 10, 13, 23),
        endAt: DateTime.utc(2026, 10, 14, 0, 30),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
        website: 'https://example.com/cup',
      );
      expect(EventDraft.fromEvent(e).website, 'https://example.com/cup');
      expect(
        EventDraft.fromEvent(e, duplicate: true).template.website,
        'https://example.com/cup',
      );
      expect(EventDraft.fromEvent(e.copyWith(website: null)).website, '');
    });

    test('a game left untitled is "vs. Eagles" or "@ Eagles"', () {
      expect(autoGameTitle(' Eagles ', null), 'vs. Eagles');
      expect(autoGameTitle('Eagles', HomeAway.home), 'vs. Eagles');
      expect(autoGameTitle('Eagles', HomeAway.away), '@ Eagles');
      expect(autoGameTitle(' ', HomeAway.away), '');
      const game = EventDraft(
        timeZone: 'America/Chicago',
        type: EventType.game,
        opponent: 'Eagles',
        homeAway: HomeAway.away,
      );
      expect(game.effectiveTitle, '@ Eagles');
      expect(game.copyWith(title: 'Final').effectiveTitle, 'Final');
      // Turned into a practice, it's "Practice" (#17).
      expect(
        game.copyWith(type: EventType.practice).effectiveTitle,
        'Practice',
      );
    });

    test('a scrimmage left untitled is "Scrimmage vs. Eagles", "Scrimmage @ '
        'Eagles", or "Scrimmage", and keeps its game fields (#183)', () {
      expect(autoScrimmageTitle(' Eagles ', null), 'Scrimmage vs. Eagles');
      expect(autoScrimmageTitle('Eagles', HomeAway.away), 'Scrimmage @ Eagles');
      expect(autoScrimmageTitle(' ', HomeAway.away), 'Scrimmage');
      const scrimmage = EventDraft(
        timeZone: 'America/Chicago',
        type: EventType.scrimmage,
        opponent: 'Eagles',
        homeAway: HomeAway.away,
        arriveMinutesBefore: 45,
      );
      expect(scrimmage.hasGameFields, isTrue);
      expect(scrimmage.effectiveTitle, 'Scrimmage @ Eagles');
      final kept = scrimmage.template;
      expect(kept.title, 'Scrimmage @ Eagles');
      expect(kept.opponent, 'Eagles');
      expect(kept.homeAway, HomeAway.away);
      expect(kept.arriveMinutesBefore, 45);
      // Turned into a game, it titles itself as one; into a practice, it
      // loses the game fields, as the rules want.
      expect(
        scrimmage.copyWith(type: EventType.game).effectiveTitle,
        '@ Eagles',
      );
      final practice = scrimmage.copyWith(type: EventType.practice);
      expect(practice.hasGameFields, isFalse);
      expect(practice.template.opponent, isNull);
      expect(practice.template.homeAway, isNull);
      expect(practice.template.arriveMinutesBefore, isNull);
      // Only a game and a scrimmage have them.
      expect(
        [
          for (final t in EventType.values)
            if (t.hasGameFields) t,
        ],
        [EventType.game, EventType.scrimmage],
      );
      // An opponent's name too long stops a scrimmage as it does a game.
      expect(
        scrimmage
            .copyWith(
              opponent: 'x' * (Limits.opponentMax + 1),
              date: DateTime.utc(2026, 12),
            )
            .problemAt(DateTime.utc(2026, 11)),
        DraftProblem.opponent,
      );
    });

    test('a scrimmage goes with the games: the Games filter, and "Scrimmage '
        '· Away" on its tag (#183)', () {
      expect(EventFilter.of(EventType.scrimmage), EventFilter.games);
      expect(EventFilter.of(EventType.game), EventFilter.games);
      expect(EventFilter.of(EventType.practice), EventFilter.practices);
      expect(EventFilter.of(EventType.meeting), EventFilter.other);
      final l10n = AppLocalizationsEn();
      expect(typeLabel(l10n, EventType.scrimmage), 'Scrimmage');
      expect(eventCount(l10n, EventType.scrimmage, 1), '1 scrimmage');
      expect(eventCount(l10n, EventType.scrimmage, 3), '3 scrimmages');
      expect(typeIcon(EventType.scrimmage), AppIcons.scrimmage);
      final away = Event(
        id: const EventId('s'),
        groupId: const GroupId('a'),
        type: EventType.scrimmage,
        title: 'Scrimmage @ Hawks',
        startAt: DateTime.utc(2026, 12, 12, 16),
        endAt: DateTime.utc(2026, 12, 12, 18),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
        opponent: 'Hawks',
        homeAway: HomeAway.away,
      );
      expect(eventKindLabel(l10n, away), 'Scrimmage · Away');
      expect(away.hasGameFields, isTrue);
    });

    test('a Practice, Scrimmage, Meeting or Social left untitled is its type, '
        'and Other still needs a title (#17)', () {
      const blank = EventDraft(timeZone: 'America/Chicago');
      final l10n = AppLocalizationsEn();
      for (final (type, title) in [
        (EventType.practice, 'Practice'),
        // No opponent yet (#183).
        (EventType.scrimmage, 'Scrimmage'),
        (EventType.meeting, 'Meeting'),
        (EventType.social, 'Social'),
        (EventType.other, ''),
        // No opponent yet: nothing to title it with.
        (EventType.game, ''),
      ]) {
        final d = blank.copyWith(type: type, date: DateTime.utc(2026, 12));
        expect(d.effectiveTitle, title, reason: '$type');
        expect(d.autoTitle, title, reason: '$type');
        // As the schedule writes the type.
        if (title.isNotEmpty) expect(typeLabel(l10n, type), title);
        expect(
          d.problemAt(DateTime.utc(2026, 11)),
          title.isEmpty ? DraftProblem.title : isNull,
          reason: '$type',
        );
        // Saved with it, so the schedule and notifications have it too.
        expect(d.template.title, title, reason: '$type');
      }
      // Typed wins.
      expect(blank.copyWith(title: ' Scrimmage ').effectiveTitle, 'Scrimmage');
    });

    test("a team's past places: each once, the most used first, and a bare "
        'name with its address (#139)', () {
      var n = 0;
      Event at(String name, String address, {int day = 1}) => Event(
        id: EventId('e${n++}'),
        groupId: const GroupId('a'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 11, day, 18),
        endAt: DateTime.utc(2026, 11, day, 19, 30),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
        location: name.isEmpty && address.isEmpty
            ? null
            : EventLocation(name: name, address: address),
      );
      final places = placesOf([
        at('Riverside Park', '100 River Rd', day: 2),
        // The same place, whatever its capitals and spacing; the latest
        // way it was written is kept.
        at('riverside  park ', '100 river rd', day: 3),
        at('Riverside Park', '100 River Rd', day: 9),
        // Used bare: it counts for the park, not as a place of its own.
        at('Riverside Park', '', day: 4),
        at('Central Gym', '5 Main St', day: 20),
        at('Central Gym', '5 Main St', day: 21),
        // Used as often as the gym, but longer ago.
        at('Eagles Field', '9 Oak Ave', day: 5),
        at('Eagles Field', '9 Oak Ave', day: 6),
        // An address alone, and a name alone with no address anywhere.
        at('', '77 Elm St', day: 7),
        at('Pizza place', '', day: 8),
        // No place.
        at('', ''),
      ]);
      expect(places, const [
        EventLocation(name: 'Riverside Park', address: '100 River Rd'),
        EventLocation(name: 'Central Gym', address: '5 Main St'),
        EventLocation(name: 'Eagles Field', address: '9 Oak Ave'),
        EventLocation(name: 'Pizza place'),
        EventLocation(address: '77 Elm St'),
      ]);
      // Nothing typed: all of them, up to the most that fit.
      expect(matchingPlaces(places, ' '), places);
      expect(matchingPlaces(places, '', max: 2), places.take(2));
      // Typed: names that start with it first, then names and addresses
      // with it anywhere.
      expect(matchingPlaces(places, 'e'), const [
        EventLocation(name: 'Eagles Field', address: '9 Oak Ave'),
        EventLocation(name: 'Riverside Park', address: '100 River Rd'),
        EventLocation(name: 'Central Gym', address: '5 Main St'),
        EventLocation(name: 'Pizza place'),
        EventLocation(address: '77 Elm St'),
      ]);
      expect(matchingPlaces(places, 'MAIN'), const [
        EventLocation(name: 'Central Gym', address: '5 Main St'),
      ]);
      expect(matchingPlaces(places, 'zoo'), isEmpty);
    });

    test('a past place keeps its latest Google Maps pin (#145)', () {
      Event at(String id, int day, String? pin) => Event(
        id: EventId(id),
        groupId: const GroupId('a'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 11, day, 18),
        endAt: DateTime.utc(2026, 11, day, 19, 30),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
        location: EventLocation(
          name: 'Central Gym',
          address: '5 Main St',
          placeId: pin,
        ),
      );
      // Pinned once, then used again without the pin: it keeps the pin.
      expect(
        placesOf([at('a', 1, 'ChIJgym'), at('b', 2, null)]).single,
        const EventLocation(
          name: 'Central Gym',
          address: '5 Main St',
          placeId: 'ChIJgym',
        ),
      );
      // An older pin goes to a place first used later without one.
      expect(
        placesOf([at('b', 5, null), at('a', 1, 'ChIJold')]).single.placeId,
        'ChIJold',
      );
      // The latest pin wins.
      expect(
        placesOf([at('a', 1, 'ChIJold'), at('b', 9, 'ChIJnew')]).single.placeId,
        'ChIJnew',
      );
    });

    test("a team's title list: what each choice saves, its type, and the "
        'choice an event opens on (#138)', () {
      const zone = 'America/Chicago';
      // What each saves as the draft's title, by opponent.
      for (final (choice, none, home, away) in [
        (TitleChoice.practice, 'Practice', 'Practice', 'Practice'),
        (TitleChoice.meeting, 'Meeting', 'Meeting', 'Meeting'),
        (TitleChoice.game, 'Game', 'vs. Eagles', '@ Eagles'),
        (
          TitleChoice.scrimmage,
          'Scrimmage',
          'Scrimmage vs. Eagles',
          'Scrimmage @ Eagles',
        ),
      ]) {
        for (final (opponent, side, title) in [
          ('', null, none),
          (' Eagles ', HomeAway.home, home),
          ('Eagles', HomeAway.away, away),
        ]) {
          final d = EventDraft(
            timeZone: zone,
            type: choice.type,
            opponent: opponent,
            homeAway: side,
            title: choice.titleWith(opponent, side),
          );
          expect(d.effectiveTitle, title, reason: '$choice "$opponent"');
          // And it opens on the same choice again.
          expect(TitleChoice.of(d), choice, reason: '$choice "$opponent"');
        }
      }
      // Other saves what's typed.
      expect(
        TitleChoice.other.titleWith('Eagles', null, typed: 'Final'),
        'Final',
      );
      // A scrimmage is its own type (#183); a Social goes to Other.
      expect(TitleChoice.scrimmage.type, EventType.scrimmage);
      expect(TitleChoice.forType(EventType.social), TitleChoice.other);
      for (final c in TitleChoice.values) {
        expect(TitleChoice.forType(c.type), c);
      }
      // An event with a name of its own opens on Other, whatever its type,
      // and so does a word from the list on another type.
      for (final d in [
        const EventDraft(timeZone: zone, title: 'Hitting practice'),
        const EventDraft(timeZone: zone, type: EventType.game, title: 'Final'),
        const EventDraft(
          timeZone: zone,
          type: EventType.game,
          opponent: 'Eagles',
          title: 'Game',
        ),
        const EventDraft(
          timeZone: zone,
          type: EventType.game,
          opponent: 'Eagles',
          title: 'Scrimmage vs. Hawks',
        ),
        // A scrimmage made before #183 was a game with this title: it stays
        // a game, named as it was.
        const EventDraft(
          timeZone: zone,
          type: EventType.game,
          opponent: 'Eagles',
          title: 'Scrimmage vs. Eagles',
        ),
        const EventDraft(
          timeZone: zone,
          type: EventType.other,
          title: 'Practice',
        ),
        const EventDraft(timeZone: zone, type: EventType.social),
        const EventDraft(
          timeZone: zone,
          type: EventType.meeting,
          title: 'Parents',
        ),
      ]) {
        expect(TitleChoice.of(d), TitleChoice.other, reason: '$d');
      }
    });

    test('an event titled as its type stays untitled when edited or '
        'duplicated, so its title follows the type (#17)', () {
      Event event(EventType type, String title) => Event(
        id: const EventId('e1'),
        groupId: const GroupId('a'),
        type: type,
        title: title,
        startAt: DateTime.utc(2026, 11, 17),
        endAt: DateTime.utc(2026, 11, 17, 1, 30),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
      );
      final practice = EventDraft.fromEvent(
        event(EventType.practice, 'Practice'),
      );
      expect(practice.title, '');
      expect(
        practice.copyWith(type: EventType.meeting).effectiveTitle,
        'Meeting',
      );
      // A practice named anything else keeps its name.
      expect(
        EventDraft.fromEvent(event(EventType.practice, 'Meeting')).title,
        'Meeting',
      );
      expect(
        EventDraft.fromEvent(event(EventType.other, 'Other')).title,
        'Other',
      );
    });

    test('the next of several is a week on, all but the opponent, with its '
        'deadline as far before it (#224)', () {
      const zone = 'America/Chicago';
      final first = EventDraft(
        timeZone: zone,
        type: EventType.game,
        // Typed for this game (its Title is on Other).
        title: 'Homecoming',
        opponent: 'Eagles',
        homeAway: HomeAway.home,
        description: 'White jerseys',
        website: 'example.com/league',
        locationName: 'Field 3',
        locationPlaceId: 'ChIJfield3',
        locationNote: 'Gate B',
        // The Saturday before the clocks go back.
        date: DateTime.utc(2026, 10, 31),
        startMinutes: 10 * 60,
        endMinutes: 12 * 60,
        arriveMinutesBefore: 45,
        reminderOffsets: const [1440],
        notifyTeam: false,
        postToChat: true,
      ).withDeadline(DateTime.utc(2026, 10, 29), 20 * 60);
      final next = first.next();
      expect(
        next,
        first.copyWith(
          title: '',
          opponent: '',
          date: DateTime.utc(2026, 11, 7),
          postToChat: false,
        ),
      );
      expect(next.deadlineDaysBefore, 2);
      // 10 AM and 8 PM on the wall, either side of the change.
      expect(
        next.startAt,
        ZonedTime.instantOf(zone, DateTime.utc(2026, 11, 7), 10 * 60),
      );
      expect(
        next.next().deadline,
        ZonedTime.instantOf(zone, DateTime.utc(2026, 11, 12), 20 * 60),
      );
      // A practice keeps its name, and a tournament its length.
      final cup = EventDraft(
        timeZone: zone,
        type: EventType.other,
        title: 'Tournament',
        allDay: true,
        date: DateTime.utc(2026, 12, 26),
        endDate: DateTime.utc(2026, 12, 27),
      ).next();
      expect(cup.title, 'Tournament');
      expect(cup.date, DateTime.utc(2027, 1, 2));
      expect(cup.endDate, DateTime.utc(2027, 1, 3));
      expect(cup.deadline, isNull);
      // A copy whose date isn't picked has none to move.
      expect(const EventDraft(timeZone: zone).next().date, isNull);
    });

    test('the last home game is the latest one on, and a new game goes a '
        'week after it, or on its next weekday to come (#224)', () {
      const zone = 'America/Chicago';
      Event game(
        String id,
        DateTime day, {
        HomeAway? homeAway = HomeAway.home,
        EventType type = EventType.game,
        bool canceled = false,
        bool allDay = false,
      }) => Event(
        id: EventId(id),
        groupId: const GroupId('a'),
        type: type,
        title: id,
        homeAway: homeAway,
        description: 'Bring snacks',
        website: 'https://example.com/game',
        location: const EventLocation(name: 'Field 3', note: 'Gate B'),
        allDay: allDay,
        startDate: allDay ? dateKey(day) : null,
        endDate: allDay ? dateKey(day) : null,
        startAt: ZonedTime.instantOf(zone, day, allDay ? 0 : 10 * 60),
        endAt: ZonedTime.instantOf(zone, day, allDay ? 24 * 60 : 12 * 60),
        timeZone: zone,
        canceledAt: canceled ? DateTime.utc(2026) : null,
        createdBy: 'coach',
      );
      final sat = DateTime.utc(2026, 10, 3);
      final last = game('last', sat);
      expect(
        lastHomeGameOf([
          game('first', DateTime.utc(2026, 9, 5)),
          last,
          game('away', DateTime.utc(2026, 10, 10), homeAway: HomeAway.away),
          game('neither', DateTime.utc(2026, 10, 11), homeAway: null),
          game('off', DateTime.utc(2026, 10, 12), canceled: true),
          game('new', DateTime.utc(2026, 10, 13), type: EventType.scrimmage),
        ])?.id.value,
        'last',
      );
      expect(lastHomeGameOf(const []), isNull);

      DateTime after(Event e, DateTime day, int minutes) =>
          weekAfter(e, ZonedTime.instantOf(zone, day, minutes));
      // Before it, on it, and in the week after it: a week after.
      for (final day in [1, 3, 9]) {
        expect(
          after(last, DateTime.utc(2026, 10, day), 12 * 60),
          DateTime.utc(2026, 10, 10),
          reason: 'Oct $day',
        );
      }
      // The next Saturday, until 10 AM comes, and then the one after.
      expect(
        after(last, DateTime.utc(2026, 10, 10), 9 * 60 + 59),
        DateTime.utc(2026, 10, 10),
      );
      expect(
        after(last, DateTime.utc(2026, 10, 10), 10 * 60),
        DateTime.utc(2026, 10, 17),
      );
      // A year later it's still a Saturday, across the clock changes.
      final later = after(last, DateTime.utc(2027, 9), 0);
      expect(later, DateTime.utc(2027, 9, 4));
      expect(later.weekday, DateTime.saturday);
      // All day, that day will do until it's over.
      expect(
        after(
          game('cup', sat, allDay: true),
          DateTime.utc(2026, 10, 10),
          20 * 60,
        ),
        DateTime.utc(2026, 10, 10),
      );

      // What it copies: when and where, not what was said about it.
      final draft = EventDraft(
        timeZone: 'America/New_York',
        type: EventType.game,
        date: sat,
        reminderOffsets: const [60],
      ).likeHomeGame(last, date: DateTime.utc(2026, 10, 10));
      expect(
        draft,
        EventDraft(
          timeZone: zone,
          type: EventType.game,
          homeAway: HomeAway.home,
          date: DateTime.utc(2026, 10, 10),
          startMinutes: 10 * 60,
          endMinutes: 12 * 60,
          locationName: 'Field 3',
          locationNote: 'Gate B',
          reminderOffsets: const [60],
        ),
      );
    });

    test('a new event starts today, or tomorrow once 6 PM has come in the '
        "team's zone, whatever the phone's (#17)", () {
      DateTime at(String zone, int day, int h, int m) =>
          ZonedTime.instantOf(zone, DateTime.utc(2026, 11, day), h * 60 + m);
      const chicago = 'America/Chicago';
      DateTime start(String zone, DateTime now) =>
          upcomingDay(zone, now, startMinutes: defaultStartMinutes);
      expect(
        start(chicago, at(chicago, 16, 17, 59)),
        DateTime.utc(2026, 11, 16),
      );
      expect(
        start(chicago, at(chicago, 16, 18, 0)),
        DateTime.utc(2026, 11, 17),
      );
      expect(
        start(chicago, at(chicago, 16, 23, 59)),
        DateTime.utc(2026, 11, 17),
      );
      // Just after midnight it's today again.
      expect(start(chicago, at(chicago, 17, 0, 5)), DateTime.utc(2026, 11, 17));
      // A Tokyo team at 6 PM there: tomorrow there, though it's still the
      // morning of the 16th in Chicago (and the 16th in UTC, where these
      // tests run).
      const tokyo = 'Asia/Tokyo';
      final tokyoEvening = at(tokyo, 16, 18, 0);
      expect(tokyoEvening.toUtc().day, 16);
      expect(start(tokyo, tokyoEvening), DateTime.utc(2026, 11, 17));
      expect(start(tokyo, at(tokyo, 16, 17, 59)), DateTime.utc(2026, 11, 16));
      // All day: today.
      expect(
        upcomingDay(chicago, at(chicago, 16, 23, 0)),
        DateTime.utc(2026, 11, 16),
      );
    });

    test('an event starting before now is in the past; all day, only a day '
        'before today (#17)', () {
      const chicago = 'America/Chicago';
      final now = ZonedTime.instantOf(
        chicago,
        DateTime.utc(2026, 11, 16),
        18 * 60 + 30,
      );
      final d = EventDraft(timeZone: chicago, date: DateTime.utc(2026, 11, 16));
      // 6 PM today, half an hour ago.
      expect(d.startsBefore(now), isTrue);
      expect(d.copyWith(startMinutes: 19 * 60).startsBefore(now), isFalse);
      expect(d.copyWith(allDay: true).startsBefore(now), isFalse);
      expect(
        d
            .copyWith(allDay: true, date: DateTime.utc(2026, 11, 15))
            .startsBefore(now),
        isTrue,
      );
      // No date yet (a duplicate): nothing to say.
      expect(const EventDraft(timeZone: chicago).startsBefore(now), isFalse);
    });

    test('times: end at or before the start is the next day; all day is '
        'midnight to midnight', () {
      final d = EventDraft(
        timeZone: 'America/Chicago',
        date: DateTime.utc(2026, 10, 30),
        startMinutes: 22 * 60,
        endMinutes: 60,
      );
      expect(d.startAt, DateTime.utc(2026, 10, 31, 3));
      expect(d.endAt, DateTime.utc(2026, 10, 31, 6));
      final allDay = d.copyWith(allDay: true, endDate: DateTime.utc(2026, 11));
      expect(allDay.startAt, DateTime.utc(2026, 10, 30, 5));
      // Clocks fall back on Nov 1, so the next midnight is UTC-6.
      expect(allDay.endAt, DateTime.utc(2026, 11, 2, 6));
    });

    test('what keeps it from saving', () {
      final now = DateTime.utc(2026, 10, 12);
      final ok = EventDraft(
        timeZone: 'America/Chicago',
        title: 'Practice',
        date: DateTime.utc(2026, 10, 13),
      );
      expect(ok.problemAt(now), isNull);
      // A blank Practice is "Practice" now (#17); an Other still needs one.
      expect(ok.copyWith(title: ' ').problemAt(now), isNull);
      expect(
        ok.copyWith(title: ' ', type: EventType.other).problemAt(now),
        DraftProblem.title,
      );
      expect(ok.copyWith(date: null).problemAt(now), DraftProblem.date);
      expect(
        ok.copyWith(rsvpDeadline: DateTime.utc(2026, 10, 14)).problemAt(now),
        DraftProblem.deadline,
      );
      expect(
        ok.copyWith(repeat: const RepeatRule()).problemAt(now),
        DraftProblem.repeat,
      );
      expect(
        ok
            .copyWith(
              repeat: const RepeatRule(byWeekday: [2], untilDate: '2026-11-03'),
            )
            .problemAt(now),
        isNull,
      );
    });

    test('Duplicate copies everything but the date (SCHED-3)', () {
      final e = Event(
        id: const EventId('e'),
        groupId: const GroupId('a'),
        type: EventType.game,
        title: 'vs. Eagles',
        opponent: 'Eagles',
        homeAway: HomeAway.home,
        arriveMinutesBefore: 30,
        startAt: DateTime.utc(2026, 10, 13, 23),
        endAt: DateTime.utc(2026, 10, 14, 0, 30),
        timeZone: 'America/Chicago',
        createdBy: 'coach',
        reminderOffsets: const [60],
        rsvpDeadline: DateTime.utc(2026, 10, 12),
        seriesId: 's1',
        canceledAt: DateTime.utc(2026, 10, 2),
        postToChat: true,
      );
      final copy = EventDraft.fromEvent(e, duplicate: true);
      expect(copy.date, isNull);
      // Notify team is copied; Post to chat starts off, as on a new event,
      // even from one that went in the chat (owner's request 2026-11-10).
      expect(copy.notifyTeam, isTrue);
      expect(copy.postToChat, isFalse);
      expect(copy.template.postToChat, isFalse);
      expect(copy.startMinutes, 18 * 60);
      expect(copy.endMinutes, 19 * 60 + 30);
      expect(copy.opponent, 'Eagles');
      expect(copy.arriveMinutesBefore, 30);
      expect(copy.reminderOffsets, [60]);
      expect(copy.rsvpDeadline, isNull);
      expect(copy.repeat, isNull);
      // The automatic title stays automatic: a new opponent retitles it.
      expect(copy.title, '');
      expect(copy.effectiveTitle, 'vs. Eagles');
      expect(copy.copyWith(opponent: 'Hawks').effectiveTitle, 'vs. Hawks');
      // The deadline (Sun 7:00 PM, two days before) waits for a date...
      expect(copy.deadline, isNull);
      // ...and keeps its place before the new one, across the DST change.
      final dated = copy.copyWith(date: DateTime.utc(2026, 11, 10));
      expect(dated.deadline, DateTime.utc(2026, 11, 9, 1));
      expect(dated.problemAt(DateTime.utc(2026, 11)), isNull);
      // Picking or clearing a deadline replaces it.
      expect(
        dated.withDeadline(DateTime.utc(2026, 11, 8), 12 * 60).deadline,
        DateTime.utc(2026, 11, 8, 18),
      );
      expect(copy.withoutDeadline().hasDeadline, isFalse);
      expect(dated.withoutDeadline().deadline, isNull);
      final edit = EventDraft.fromEvent(e);
      expect(edit.date, DateTime.utc(2026, 10, 13));
      // An edit keeps what the event was made with.
      expect(edit.postToChat, isTrue);
      expect(edit.deadline, DateTime.utc(2026, 10, 12));
      expect(edit.effectiveTitle, 'vs. Eagles');
      // A title typed by hand stays as typed.
      final named = EventDraft.fromEvent(
        e.copyWith(title: 'Homecoming'),
        duplicate: true,
      );
      expect(named.copyWith(opponent: 'Hawks').effectiveTitle, 'Homecoming');
    });
  });

  group("an event's RSVP deadline goes with its date (#236)", () {
    const zone = 'America/Chicago';
    // Saturday at 7:00 PM, which is Sunday in UTC, with answers due on
    // Thursday at 8:00 PM.
    final game = Event(
      id: const EventId('e'),
      groupId: const GroupId('a'),
      type: EventType.game,
      title: 'vs. Eagles',
      opponent: 'Eagles',
      startAt: ZonedTime.instantOf(zone, DateTime.utc(2026, 10, 24), 19 * 60),
      endAt: ZonedTime.instantOf(zone, DateTime.utc(2026, 10, 24), 21 * 60),
      timeZone: zone,
      createdBy: 'coach',
      rsvpDeadline: ZonedTime.instantOf(
        zone,
        DateTime.utc(2026, 10, 22),
        20 * 60,
      ),
    );
    final now = ZonedTime.instantOf(zone, DateTime.utc(2026, 10, 14), 9 * 60);
    DateTime at8(int month, int day) =>
        ZonedTime.instantOf(zone, DateTime.utc(2026, month, day), 20 * 60);

    test('as far before the new day as before the old, on the same clock', () {
      final edit = EventDraft.fromEvent(game);
      // Opened and left alone, it's as it was.
      expect(edit.deadline, game.rsvpDeadline);
      expect(edit.deadlineMoved, isFalse);
      // Two weeks on, past the clocks going back: Thursday at 8:00 PM.
      final later = edit.onDay(DateTime.utc(2026, 11, 7));
      expect(later.deadline, at8(11, 5));
      expect(later.problemAt(now), isNull);
      // A week sooner, when the old one would be after the game starts.
      final sooner = edit.onDay(DateTime.utc(2026, 10, 17));
      expect(sooner.deadline, at8(10, 15));
      expect(sooner.problemAt(now), isNull);
      // There and back is where it was.
      expect(later.onDay(DateTime.utc(2026, 10, 24)), edit);
      // Only a new time of day leaves the deadline alone.
      expect(edit.copyWith(startMinutes: 9 * 60).deadline, game.rsvpDeadline);
      // One without a deadline gets none.
      final none = EventDraft.fromEvent(game.copyWith(rsvpDeadline: null));
      expect(none.hasDeadline, isFalse);
      expect(none.onDay(DateTime.utc(2026, 11, 7)).deadline, isNull);
    });

    test('moved so near that its deadline has gone by, it asks for a new '
        'one', () {
      final edit = EventDraft.fromEvent(game);
      // To Thursday the 15th: answers would have been due yesterday.
      final near = edit.onDay(DateTime.utc(2026, 10, 15));
      final thatMorning = now.add(const Duration(days: 1));
      expect(near.deadline, at8(10, 13));
      expect(near.problemAt(thatMorning), DraftProblem.deadlinePassed);
      // A new one or none will do.
      expect(near.withoutDeadline().problemAt(thatMorning), isNull);
      expect(
        near
            .withDeadline(DateTime.utc(2026, 10, 15), 12 * 60)
            .problemAt(thatMorning),
        isNull,
      );
      // So will no RSVPs, which leave it out.
      expect(near.copyWith(rsvpEnabled: false).problemAt(thatMorning), isNull);
      // Picked for the day in the past, it closes RSVPs on purpose, and an
      // edit after the deadline that leaves the day alone saves as before.
      expect(
        near
            .withDeadline(DateTime.utc(2026, 10, 14), 12 * 60)
            .problemAt(thatMorning),
        isNull,
      );
      expect(edit.problemAt(at8(10, 23)), isNull);
      // Moved into the past, to put a record right, it asks nothing.
      expect(edit.onDay(DateTime.utc(2026, 10, 3)).problemAt(now), isNull);
    });

    test(
      'picked before there is a date, it goes with the date from then on',
      () {
        final copy = EventDraft.fromEvent(
          game,
          duplicate: true,
        ).withDeadline(DateTime.utc(2026, 11, 5), 20 * 60);
        expect(copy.deadline, at8(11, 5));
        final dated = copy.onDay(DateTime.utc(2026, 11, 7));
        expect(dated.deadline, at8(11, 5));
        expect(dated.deadlineMoved, isFalse);
        expect(dated.onDay(DateTime.utc(2026, 11, 14)).deadline, at8(11, 12));
      },
    );

    test('picked for the new day before the event is moved to it, it stays '
        'where it was picked', () {
      // Answers by the 5th, for a game still on October 24th, which then
      // moves to November 7th: not two weeks after the 5th.
      final edit = EventDraft.fromEvent(game)
          .withDeadline(DateTime.utc(2026, 11, 5), 20 * 60);
      expect(edit.problemAt(now), DraftProblem.deadline);
      final moved = edit.onDay(DateTime.utc(2026, 11, 7));
      expect(moved.deadline, at8(11, 5));
      expect(moved.deadlineMoved, isFalse);
      expect(moved.problemAt(now), isNull);
      // From then on it goes with the date.
      expect(moved.onDay(DateTime.utc(2026, 11, 14)).deadline, at8(11, 12));
      // A new event too, whose date starts out as today.
      final fresh = EventDraft(
        timeZone: zone,
        title: 'Practice',
        date: DateTime.utc(2026, 10, 14),
      ).withDeadline(DateTime.utc(2026, 10, 20), 20 * 60);
      expect(fresh.onDay(DateTime.utc(2026, 10, 22)).deadline, at8(10, 20));
    });

    test("an all-day event's too", () {
      final cup = EventDraft(
        timeZone: zone,
        type: EventType.other,
        title: 'Tournament',
        allDay: true,
        date: DateTime.utc(2026, 10, 24),
        endDate: DateTime.utc(2026, 10, 25),
      ).withDeadline(DateTime.utc(2026, 10, 22), 20 * 60);
      expect(cup.deadline, at8(10, 22));
      expect(cup.onDay(DateTime.utc(2026, 10, 31)).deadline, at8(10, 29));
    });
  });

  group('text', () {
    final l10n = AppLocalizationsEn();

    test("a place in words: its name, else its address, else a pin's words, "
        "which are the server's too (#149)", () {
      expect(placeLabel(l10n, null), isNull);
      expect(
        placeLabel(
          l10n,
          const EventLocation(
            name: 'Riverside Park',
            address: '1 River Rd',
            placeId: 'ChIJpin',
          ),
        ),
        'Riverside Park',
      );
      expect(
        placeLabel(
          l10n,
          const EventLocation(address: '1 River Rd', placeId: 'ChIJpin'),
        ),
        '1 River Rd',
      );
      expect(
        placeLabel(l10n, const EventLocation(placeId: 'ChIJpin')),
        'Pinned on Google Maps',
      );
      expect(placeLabel(l10n, const EventLocation()), isNull);
      // The server's chat card, notices, emails and calendar links say it
      // the same way.
      final server = File('functions/src/schedule/place.ts').readAsStringSync();
      expect(
        RegExp("PINNED_PLACE = '([^']*)'").firstMatch(server)?[1],
        l10n.placePinned,
      );
    });

    test('how far a found place is, in miles or kilometers by where the '
        'device is set (#164)', () {
      for (final code in [null, '', 'US', 'us', 'GB', 'LR', 'MM']) {
        expect(usesMiles(code), isTrue, reason: '$code');
      }
      for (final code in ['CA', 'MX', 'FR', 'AU']) {
        expect(usesMiles(code), isFalse, reason: code);
      }
      expect(distanceLabel(l10n, 1616, miles: true), '1.0 mi');
      expect(distanceLabel(l10n, 120, miles: true), '0.1 mi');
      expect(distanceLabel(l10n, 19500, miles: true), '12 mi');
      expect(distanceLabel(l10n, 2583000, miles: true), '1,605 mi');
      expect(
        distanceLabel(l10n, 1616, miles: true, spoken: true),
        '1.0 miles away',
      );
      expect(distanceLabel(l10n, 1616, miles: false), '1.6 km');
      expect(distanceLabel(l10n, 19500, miles: false), '20 km');
      expect(
        distanceLabel(l10n, 1616, miles: false, spoken: true),
        '1.6 kilometers away',
      );
    });

    test('an address starts with its number and some of its street, which '
        'is when the Address box asks Google (#164)', () {
      for (final typed in [
        '11526 Su',
        '  100 River Rd',
        '12B Baker St',
        '5 Main',
      ]) {
        expect(startsAnAddress(typed), isTrue, reason: typed);
      }
      for (final typed in [
        '',
        '115',
        '11526 ',
        '11526 S',
        'Sullivan Road',
        'Central Middle School',
        'Field 4',
      ]) {
        expect(startsAnAddress(typed), isFalse, reason: typed);
      }
    });

    test("a pin's address is asked of Google only when the coach typed "
        'none (#165)', () {
      expect(placeIdToLookUp(null), isNull);
      // A place with no pin has nothing to ask about.
      expect(
        placeIdToLookUp(const EventLocation(name: 'Riverside Park')),
        isNull,
      );
      // A pin alone, or with the coach's name for it and a note.
      expect(placeIdToLookUp(const EventLocation(placeId: 'hs')), 'hs');
      expect(
        placeIdToLookUp(
          const EventLocation(
            name: 'Central High',
            placeId: 'hs',
            note: 'Field 2',
          ),
        ),
        'hs',
      );
      // The coach's own address comes first: nothing is asked.
      expect(
        placeIdToLookUp(
          const EventLocation(
            name: 'Central High',
            address: '10200 E Brookside Dr',
            placeId: 'hs',
          ),
        ),
        isNull,
      );
      expect(
        placeIdToLookUp(const EventLocation(address: '  ', placeId: 'hs')),
        'hs',
      );
      // The short one for a card, or the whole of it when that's all
      // there is.
      const both = PlaceAddress(
        full: '10200 E Brookside Dr, Baton Rouge, LA 70818',
        short: '10200 E Brookside Dr, Baton Rouge',
      );
      expect(both.brief, '10200 E Brookside Dr, Baton Rouge');
      expect(const PlaceAddress(full: '5 Main St').brief, '5 Main St');
      expect(
        both,
        const PlaceAddress(
          full: '10200 E Brookside Dr, Baton Rouge, LA 70818',
          short: '10200 E Brookside Dr, Baton Rouge',
        ),
      );
      expect(both.hashCode, isNot(const PlaceAddress(full: 'x').hashCode));
      expect('$both', contains('10200 E Brookside Dr'));
    });

    test('event counts: players only on a team, everyone in a group '
        '(PLAYER-6)', () {
      final e = Event(
        id: const EventId('e'),
        groupId: const GroupId('g'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 10, 13, 23),
        endAt: DateTime.utc(2026, 10, 14),
        timeZone: 'America/Chicago',
        createdBy: 'a',
        rsvpCounts: const RsvpCounts(going: 12, maybe: 1),
        staffCounts: const RsvpCounts(going: 2, notGoing: 1),
      );
      // Old member answers on a team don't count.
      expect(eventCountsText(l10n, e, isTeam: true, total: 15), '12/15 going');
      // A team with no players has no count.
      expect(eventCountsText(l10n, e, isTeam: true, total: 0), isNull);
      // A group counts everyone together.
      expect(eventCountsText(l10n, e, isTeam: false, total: 20), '14/20 going');
      expect(goingOf(e, isTeam: true), 12);
      expect(goingOf(e, isTeam: false), 14);
      expect(
        const RsvpCounts(going: 1) + const RsvpCounts(maybe: 2, notGoing: 3),
        const RsvpCounts(going: 1, maybe: 2, notGoing: 3),
      );
    });

    test('cards name whose answer it is (6.2)', () {
      const luke = Participant(
        type: ParticipantType.player,
        id: 'p1',
        name: 'Luke Dunphy',
      );
      const mine = Participant(
        type: ParticipantType.player,
        id: 'p2',
        name: 'Ann Lee',
        isMe: true,
      );
      expect(cardRsvpLabel(l10n, luke), 'Luke');
      expect(cardRsvpLabel(l10n, mine), 'You');
    });

    test('answer rows say whose they are (PLAYER-6)', () {
      const me = Participant(
        type: ParticipantType.member,
        id: 'u',
        name: 'Jared',
      );
      const emma = Participant(
        type: ParticipantType.player,
        id: 'p1',
        name: 'Emma R',
        label: 'Emma #7',
      );
      const self = Participant(
        type: ParticipantType.player,
        id: 'p2',
        name: 'Jared F',
        label: 'Jared #12',
        isMe: true,
      );
      expect(rsvpRowLabel(l10n, me, 1), isNull);
      expect(rsvpRowLabel(l10n, me, 2), 'You');
      // A player by their first name, my own player as You.
      expect(rsvpRowLabel(l10n, emma, 1), 'Emma');
      expect(rsvpRowLabel(l10n, self, 1), 'You');
      // The question over my buttons on the event screen.
      expect(rsvpHeading(l10n, [me]), 'Are you going?');
      expect(rsvpHeading(l10n, [self]), 'Are you going?');
      expect(rsvpHeading(l10n, [emma]), 'Is Emma going?');
      expect(rsvpHeading(l10n, [self, emma]), 'Are your players going?');
    });

    test('the series summary and repeat line (SCHED-3, SCHED-4)', () {
      const rule = Recurrence(
        freq: RepeatFreq.weekly,
        startDate: '2026-10-13',
        byWeekday: [4, 2],
        untilDate: '2026-12-17',
      );
      final dates = expandRecurrence(rule).dates;
      expect(
        seriesSummary(l10n, EventType.practice, rule, dates),
        '20 practices · Tue and Thu · Oct 13 – Dec 17',
      );
      expect(
        repeatsLine(l10n, rule),
        'Repeats weekly on Tue and Thu until Dec 17',
      );
      expect(
        repeatsLine(
          l10n,
          rule.copyWith(byWeekday: [1, 3, 5], untilDate: null, count: 10),
        ),
        'Repeats weekly on Mon, Wed, and Fri, 10 times',
      );
      expect(
        repeatsLine(
          l10n,
          const Recurrence(
            freq: RepeatFreq.daily,
            startDate: '2026-07-06',
            interval: 2,
            untilDate: '2026-07-20',
          ),
        ),
        'Repeats every 2 days until Jul 20',
      );
      expect(
        [for (final m in reminderOffsetsMinutes) reminderLabel(l10n, m)],
        ['15 min', '1 h', '2 h', '1 day', '2 days', '1 week'],
      );
    });
  });

  group("a player's last-name initial in an event's lists (#173)", () {
    Player player(String name, [String? number]) => Player(
      id: const PlayerId('p1'),
      groupId: const GroupId('a'),
      displayName: name,
      jerseyNumber: number,
    );

    test("the first name, the last name's initial and the number", () {
      expect(player('Easton Lewis', '5').eventLabel, 'Easton L. #5');
      expect(player('Easton Lewis').eventLabel, 'Easton L.');
      expect(player('Easton Lewis', '').eventLabel, 'Easton L.');
      // The last word's initial, upper-cased, whatever comes between.
      expect(player('Mary Ann  smith ', '12').eventLabel, 'Mary S. #12');
      expect(player("Liam O'Neil").firstAndInitial, 'Liam O.');
      expect(player('Ana Smith-Jones').firstAndInitial, 'Ana S.');
      expect(player('Zoë Ålund').firstAndInitial, 'Zoë Å.');
      // The roster's own label is unchanged (PLAYER-8).
      expect(player('Easton Lewis', '5').label, 'Easton #5');
    });

    test('a one-word name as it is, and a suffix skipped', () {
      expect(player('Easton', '5').eventLabel, 'Easton #5');
      expect(player('  Easton ').firstAndInitial, 'Easton');
      expect(player('Mike Smith Jr.').firstAndInitial, 'Mike S.');
      expect(player('Mike Smith jr').firstAndInitial, 'Mike S.');
      expect(player('Henry Ford III', '3').eventLabel, 'Henry F. #3');
      expect(player('Max Jr').firstAndInitial, 'Max');
    });

    test('two players with one first name are told apart', () {
      final a = playerParticipant(player('Easton Lewis', '5'));
      final b = playerParticipant(player('Easton Moore', '11'));
      expect(a.shownName, 'Easton L. #5');
      expect(b.shownName, 'Easton M. #11');
      // Their answer rows still say just the first name.
      expect(a.firstName, 'Easton');
    });
  });

  group('who may do what (Q12, PLAYER-6, Q14)', () {
    test('everyone on an event: the active players on a team, everyone in '
        'a group (SCHED-4, PLAYER-6)', () {
      Membership m(String uid, {MemberRole role = MemberRole.member}) =>
          Membership(
            groupId: const GroupId('g'),
            uid: UserId(uid),
            role: role,
            displayName: uid,
          );
      const players = [
        Player(id: PlayerId('p1'), groupId: GroupId('g'), displayName: 'Emma'),
        Player(
          id: PlayerId('p2'),
          groupId: GroupId('g'),
          displayName: 'Noah',
          status: PlayerStatus.pending,
        ),
      ];
      final roster = [
        m('coach', role: MemberRole.admin).copyWith(coach: true),
        m('maria'),
        m('sam'),
      ];
      // On a team, players only; pending players can't be answered for
      // (PLAYER-4), and coaches and other adults have no answer.
      final team = eventParticipants(roster, players, isTeam: true);
      expect(team.main.map((p) => p.id), ['p1']);
      expect(team.staff, isEmpty);
      // A team with no players yet has nobody to answer for.
      final empty = eventParticipants(roster, const [], isTeam: true);
      expect(empty.main, isEmpty);
      expect(empty.staff, isEmpty);
      // In a group, everyone answers for themselves.
      final group = eventParticipants(roster, const [], isTeam: false);
      expect(group.main, isEmpty);
      expect(group.staff.map((p) => p.id), ['coach', 'maria', 'sam']);
      expect(group.staff.every((p) => !p.isPlayer), isTrue);
    });

    const group = Group(
      id: GroupId('a'),
      name: 'Thunder',
      sport: Sport.soccer,
      memberCount: 3,
    );
    Membership member(String uid, {MemberRole role = MemberRole.member}) =>
        Membership(
          groupId: const GroupId('a'),
          uid: UserId(uid),
          role: role,
          displayName: uid,
        );

    test('only admins make events unless the team allows members', () {
      expect(canCreateEvents(group, member('sam')), isFalse);
      expect(
        canCreateEvents(group, member('lee', role: MemberRole.admin)),
        isTrue,
      );
      final open = group.copyWith(
        settings: const GroupSettings(membersCanCreateEvents: true),
      );
      expect(canCreateEvents(open, member('sam')), isTrue);
      expect(
        canCreateEvents(
          open.copyWith(archivedAt: DateTime(2026)),
          member('sam'),
        ),
        isFalse,
      );
    });

    test('Import a schedule is offered to the admins, on a team that '
        "isn't archived (#22, #221)", () {
      final open = group.copyWith(
        settings: const GroupSettings(membersCanCreateEvents: true),
      );
      // Someone who may add events adds them one by one.
      expect(canImportSchedule(open, member('sam')), isFalse);
      for (final role in [MemberRole.admin, MemberRole.owner]) {
        expect(canImportSchedule(group, member('lee', role: role)), isTrue);
        expect(
          canImportSchedule(
            group.copyWith(archivedAt: DateTime(2026)),
            member('lee', role: role),
          ),
          isFalse,
        );
      }
      expect(canImportSchedule(group, null), isFalse);
    });

    test('a super admin makes events on a team they are not on (§3)', () {
      expect(canCreateEvents(group, null), isFalse);
      expect(canCreateEvents(group, null, superAdmin: true), isTrue);
      expect(
        canCreateEvents(
          group.copyWith(archivedAt: DateTime(2026)),
          null,
          superAdmin: true,
        ),
        isFalse,
      );
    });

    test('a reminder in chat: whoever manages the event, while it is on and '
        'not over (SCHED-8)', () {
      final now = DateTime.utc(2026, 10, 20, 12);
      final event = Event(
        id: const EventId('e1'),
        groupId: const GroupId('a'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 10, 20, 17),
        endAt: DateTime.utc(2026, 10, 20, 18),
        timeZone: 'America/New_York',
        createdBy: 'sam',
      );
      bool can(Event e, Membership? me, {bool superAdmin = false}) =>
          canRepost(e, group, me, superAdmin: superAdmin, now: now);
      expect(can(event, member('lee', role: MemberRole.admin)), isTrue);
      expect(can(event, member('sam')), isTrue);
      expect(can(event, member('kim')), isFalse);
      expect(can(event, null), isFalse);
      expect(
        can(
          event.copyWith(canceledAt: now),
          member('lee', role: MemberRole.admin),
        ),
        isFalse,
      );
      expect(
        canRepost(
          event,
          group,
          member('sam'),
          now: DateTime.utc(2026, 10, 20, 19),
        ),
        isFalse,
      );
    });

    test("a reminder for only who hasn't RSVP'd: while the event takes "
        'answers, in a group too (SCHED-8, #161)', () {
      final now = DateTime.utc(2026, 10, 20, 12);
      final event = Event(
        id: const EventId('e1'),
        groupId: const GroupId('a'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 10, 20, 17),
        endAt: DateTime.utc(2026, 10, 20, 18),
        timeZone: 'America/New_York',
        createdBy: 'sam',
      );
      final admin = member('lee', role: MemberRole.admin);
      bool can(Event e, {Group on = group, Membership? me, DateTime? at}) =>
          canRemindUnanswered(e, on, me ?? admin, now: at ?? now);
      expect(can(event), isTrue);
      expect(can(event, me: member('sam')), isTrue);
      expect(can(event, me: member('kim')), isFalse);
      // In a basic group too, unlike the RSVP email (TEAM-14).
      final basic = group.copyWith(kind: GroupKind.group);
      expect(can(event, on: basic), isTrue);
      expect(canEmailRsvpReminder(event, basic, admin, now: now), isFalse);
      expect(canEmailRsvpReminder(event, group, admin, now: now), isTrue);
      // Not with RSVPs off, once it has started, or past its deadline,
      // while a reminder for everyone still goes until it's over.
      expect(can(event.copyWith(rsvpEnabled: false)), isFalse);
      final started = DateTime.utc(2026, 10, 20, 17, 30);
      expect(can(event, at: started), isFalse);
      expect(canRepost(event, group, admin, now: started), isTrue);
      final closed = event.copyWith(
        rsvpDeadline: DateTime.utc(2026, 10, 20, 11),
      );
      expect(can(closed), isFalse);
      expect(can(closed, at: DateTime.utc(2026, 10, 20, 10)), isTrue);
      expect(can(event.copyWith(canceledAt: now)), isFalse);
    });

    test("who hasn't answered: active players on a team, members in a "
        'group (SCHED-8, #161)', () {
      const players = [
        Player(id: PlayerId('p1'), groupId: GroupId('a'), displayName: 'Emma'),
        Player(id: PlayerId('p2'), groupId: GroupId('a'), displayName: 'Liam'),
        Player(
          id: PlayerId('p3'),
          groupId: GroupId('a'),
          displayName: 'Noah',
          status: PlayerStatus.pending,
        ),
      ];
      final roster = [member('coach'), member('maria'), member('sam')];
      Rsvp answer(String id, ParticipantType type) => Rsvp(
        eventId: const EventId('e1'),
        groupId: const GroupId('a'),
        participantType: type,
        participantId: id,
        participantName: id,
        status: RsvpStatus.notGoing,
      );
      final rsvps = [
        answer('p1', ParticipantType.player),
        // An adult's own answer, as from before RSVPs were players only.
        answer('maria', ParticipantType.member),
      ];
      // On a team: Liam hasn't; pending Noah isn't counted (PLAYER-4).
      expect(unansweredOf(rsvps, roster, players, isTeam: true), (
        open: 1,
        coaches: 0,
        total: 2,
      ));
      // In a group: Coach and Sam haven't.
      expect(unansweredOf(rsvps, roster, const [], isTeam: false), (
        open: 2,
        coaches: 0,
        total: 3,
      ));
      // A team with no players has nobody to answer.
      expect(unansweredOf(rsvps, roster, const [], isTeam: true), (
        open: 0,
        coaches: 0,
        total: 0,
      ));
    });

    test("Next up's no-reply count goes by the event's own counts, for the "
        "team's coaches and admins (CHAT-21, #223)", () {
      final event = Event(
        id: const EventId('e1'),
        groupId: const GroupId('a'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 10, 20, 17),
        endAt: DateTime.utc(2026, 10, 20, 18),
        timeZone: 'America/New_York',
        createdBy: 'sam',
        rsvpCounts: const RsvpCounts(going: 5, maybe: 1, notGoing: 2),
        // Coaches' own answers aren't players'.
        staffCounts: const RsvpCounts(going: 2),
      );
      expect(playersNotAnswered(event, 12), 4);
      expect(playersNotAnswered(event, 8), 0);
      // Someone who answered has left the roster since.
      expect(playersNotAnswered(event, 7), 0);

      expect(seesNoReplies(group, member('sam')), isFalse);
      expect(seesNoReplies(group, null), isFalse);
      expect(seesNoReplies(group, member('sam').copyWith(coach: true)), isTrue);
      // An admin who doesn't coach runs the team all the same.
      final admin = member('sam').copyWith(role: MemberRole.admin);
      expect(seesNoReplies(group, admin.copyWith(coach: false)), isTrue);
      // It's something to read, so a read-only coach has it (TEAM-18).
      expect(
        seesNoReplies(
          group,
          member('sam').copyWith(coach: true, readOnly: true),
        ),
        isTrue,
      );
      // A basic group has no coaches (TEAM-14).
      final basic = group.copyWith(kind: GroupKind.group);
      expect(seesNoReplies(basic, admin), isFalse);
    });

    test('members manage their own events, even once members may no longer '
        'make them (§3 "own only")', () {
      final event = Event(
        id: const EventId('e1'),
        groupId: const GroupId('a'),
        type: EventType.practice,
        title: 'Practice',
        startAt: DateTime.utc(2026, 10, 20, 17),
        endAt: DateTime.utc(2026, 10, 20, 18),
        timeZone: 'America/New_York',
        createdBy: 'sam',
      );
      // The team doesn't let members make events (any more).
      expect(group.settings.membersCanCreateEvents, isFalse);
      expect(canManageEvent(event, group, member('sam')), isTrue);
      expect(canManageEvent(event, group, member('kim')), isFalse);
      expect(
        canManageEvent(event, group, member('lee', role: MemberRole.admin)),
        isTrue,
      );
      expect(canManageEvent(event, group, null, superAdmin: true), isTrue);
      expect(canManageEvent(event, group, null), isFalse);
      expect(
        canManageEvent(
          event,
          group.copyWith(archivedAt: DateTime(2026)),
          member('sam'),
        ),
        isFalse,
      );
    });

    test('linked members answer for their players first; coaches and '
        'unlinked members also for themselves, after them (PLAYER-6)', () {
      const players = [
        Player(
          id: PlayerId('p1'),
          groupId: GroupId('a'),
          displayName: 'Emma R',
          jerseyNumber: '7',
        ),
        Player(
          id: PlayerId('p2'),
          groupId: GroupId('a'),
          displayName: 'Liam R',
        ),
        Player(
          id: PlayerId('p3'),
          groupId: GroupId('a'),
          displayName: 'Jared F',
          jerseyNumber: '12',
        ),
        Player(
          id: PlayerId('p4'),
          groupId: GroupId('a'),
          displayName: 'Ava R',
          status: PlayerStatus.pending,
        ),
      ];
      const links = [
        GuardianLink(
          playerId: PlayerId('p1'),
          groupId: GroupId('a'),
          uid: UserId('maria'),
        ),
        GuardianLink(
          playerId: PlayerId('p3'),
          groupId: GroupId('a'),
          uid: UserId('jared'),
          relation: PlayerRelation.self,
        ),
        GuardianLink(
          playerId: PlayerId('p2'),
          groupId: GroupId('a'),
          uid: UserId('jared'),
        ),
        GuardianLink(
          playerId: PlayerId('p4'),
          groupId: GroupId('a'),
          uid: UserId('maria'),
        ),
      ];
      // A guardian answers only for their (active) players.
      final parent = participantsFor(
        me: member('maria'),
        isTeam: true,
        players: players,
        links: links,
      );
      expect(parent.map((p) => p.shownName), ['Emma R. #7']);
      expect(parent.single.isMe, isFalse);
      expect(parent.single.firstName, 'Emma');
      // A coach, admin, or owner guardian too: no answer of their own.
      for (final me in [
        member('maria').copyWith(coach: true),
        member('maria', role: MemberRole.admin),
        member('maria', role: MemberRole.owner),
      ]) {
        final mine = participantsFor(
          me: me,
          isTeam: true,
          players: players,
          links: links,
        );
        expect(mine.map((p) => p.type), [ParticipantType.player]);
      }
      // A member who is a player answers on their own player's row, first,
      // then for the players they're here for.
      final player = participantsFor(
        me: member('jared', role: MemberRole.owner),
        isTeam: true,
        players: players,
        links: links,
      );
      expect(player.map((p) => p.id), ['p3', 'p2']);
      expect(player.first.isMe, isTrue);
      expect(player.last.isMe, isFalse);
      // A member linked to nobody has nobody to answer for on a team...
      expect(
        participantsFor(me: member('sam'), isTeam: true, players: players),
        isEmpty,
      );
      // ...and in a group answers for themselves.
      final self = participantsFor(me: member('sam'), isTeam: false);
      expect(self.single.id, 'sam');
      expect(self.single.isPlayer, isFalse);
    });
  });

  // Coaches RSVP too (#199; the owner, 2026-12-19: "do #199"): a team's
  // setting, off to start. With it on, everyone marked Coach has their own
  // answer on every event, counted apart from the players.
  group('coaches RSVP too (#199)', () {
    final l10n = AppLocalizationsEn();
    Membership m(String uid, {MemberRole role = MemberRole.member}) =>
        Membership(
          groupId: const GroupId('a'),
          uid: UserId(uid),
          role: role,
          displayName: uid,
        );
    const players = [
      Player(id: PlayerId('p1'), groupId: GroupId('a'), displayName: 'Luke D'),
      Player(id: PlayerId('p2'), groupId: GroupId('a'), displayName: 'Ann L'),
      Player(
        id: PlayerId('p3'),
        groupId: GroupId('a'),
        displayName: 'Kit P',
        status: PlayerStatus.pending,
      ),
    ];
    GuardianLink link(String uid, String player, {bool self = false}) =>
        GuardianLink(
          playerId: PlayerId(player),
          groupId: const GroupId('a'),
          uid: UserId(uid),
          relation: self ? PlayerRelation.self : PlayerRelation.guardian,
        );
    // Pat owns the team, so coaches until someone says otherwise; Lee is
    // marked Coach and is Luke's parent; Ann is marked Coach and plays; Kit
    // is marked Coach and has asked to be a player; Adi is an admin who
    // isn't a coach; Sam is a parent.
    final roster = [
      m('pat', role: MemberRole.owner),
      m('lee').copyWith(coach: true),
      m('ann').copyWith(coach: true),
      m('kit').copyWith(coach: true),
      m('adi', role: MemberRole.admin),
      m('sam'),
    ];
    final links = [
      link('lee', 'p1'),
      link('ann', 'p2', self: true),
      link('kit', 'p3', self: true),
      link('sam', 'p1'),
    ];
    final on = DateTime.utc(2026, 12, 19, 18);
    Rsvp answer(
      String id, {
      bool member = true,
      DateTime? at,
      RsvpStatus status = RsvpStatus.going,
    }) => Rsvp(
      eventId: const EventId('e1'),
      groupId: const GroupId('a'),
      participantType: member ? ParticipantType.member : ParticipantType.player,
      participantId: id,
      participantName: id,
      status: status,
      updatedAt: at,
    );

    test('who answers as a coach: everyone marked Coach and the owner, not '
        'other admins, and not a coach who plays', () {
      bool asks(String uid, {bool setting = true}) => answersAsCoach(
        roster.firstWhere((x) => x.uid.value == uid),
        coachesRsvp: setting,
        players: players,
        links: links,
      );
      expect(asks('pat'), isTrue);
      expect(asks('lee'), isTrue);
      // Ann plays: she answers once, on her player's row.
      expect(asks('ann'), isFalse);
      // Kit's player isn't on the team yet, so Kit is still asked as a
      // coach.
      expect(asks('kit'), isTrue);
      expect(asks('adi'), isFalse);
      expect(asks('sam'), isFalse);
      // An owner un-marked as coach isn't asked.
      expect(
        answersAsCoach(
          m('pat', role: MemberRole.owner).copyWith(coach: false),
          coachesRsvp: true,
        ),
        isFalse,
      );
      // Off, nobody is.
      for (final x in roster) {
        expect(asks(x.uid.value, setting: false), isFalse);
      }
    });

    test('an event lists its coaches apart from its players, in the '
        "roster's order, and only with the setting on", () {
      final off = eventParticipants(
        roster,
        players,
        isTeam: true,
        links: links,
      );
      expect(off.main.map((p) => p.id), ['p1', 'p2']);
      expect(off.coaches, isEmpty);
      final shown = eventParticipants(
        roster,
        players,
        isTeam: true,
        links: links,
        coachesRsvp: true,
      );
      expect(shown.main.map((p) => p.id), ['p1', 'p2']);
      expect(shown.staff, isEmpty);
      expect(shown.coaches.map((p) => p.id), ['pat', 'lee', 'kit']);
      expect(
        shown.coaches.every((p) => p.isCoach && !p.isPlayer && !p.isMe),
        isTrue,
      );
      // A group has no coaches to ask, whatever the field says.
      final group = eventParticipants(
        roster,
        const [],
        isTeam: false,
        coachesRsvp: true,
      );
      expect(group.coaches, isEmpty);
      expect(group.staff, hasLength(roster.length));
      expect(group.staff.any((p) => p.isCoach), isFalse);
    });

    test('a coach answers for themselves after their players; a coach who '
        'plays only on their own row', () {
      List<Participant> mine(String uid, {bool setting = true}) =>
          participantsFor(
            me: roster.firstWhere((x) => x.uid.value == uid),
            isTeam: true,
            players: players,
            links: links,
            coachesRsvp: setting,
          );
      // A coach with no player: just themselves.
      expect(mine('pat').map((p) => (p.id, p.isCoach)), [('pat', true)]);
      // A parent who coaches: their player, then themselves.
      expect(mine('lee').map((p) => (p.id, p.isCoach)), [
        ('p1', false),
        ('lee', true),
      ]);
      // A coach who plays: their own player's row, and nothing more.
      expect(mine('ann').map((p) => (p.id, p.isMe, p.isCoach)), [
        ('p2', true, false),
      ]);
      // Someone waiting to be a player has no player row yet.
      expect(mine('kit').map((p) => (p.id, p.isCoach)), [('kit', true)]);
      // An admin who isn't a coach, and a parent: as before.
      expect(mine('adi'), isEmpty);
      expect(mine('sam').map((p) => p.id), ['p1']);
      // Off: nobody has a row of their own.
      expect(mine('pat', setting: false), isEmpty);
      expect(mine('lee', setting: false).map((p) => p.id), ['p1']);
      // In a group everyone answers for themselves, and not as a coach.
      final self = participantsFor(
        me: roster.first,
        isTeam: false,
        coachesRsvp: true,
      );
      expect(self.single.id, 'pat');
      expect(self.single.isCoach, isFalse);
    });

    test("a member's own answer on a team counts only with the setting on, "
        'and only from since it was first turned on', () {
      final before = on.subtract(const Duration(days: 40));
      final all = [
        answer('p1', member: false, at: before),
        answer('pat', at: on.add(const Duration(hours: 1))),
        // From before RSVPs were players only: stays hidden.
        answer('lee', at: before),
        // Still on its way to the server: no time yet.
        answer('kit'),
        // Given the moment it was turned on.
        answer('sam', at: on),
      ];
      List<String> ids(List<Rsvp> rsvps) => [
        for (final r in rsvps) r.participantId,
      ];
      expect(
        ids(countedAnswers(all, isTeam: true, coachesRsvp: false, since: on)),
        ['p1'],
      );
      expect(
        ids(countedAnswers(all, isTeam: true, coachesRsvp: true, since: on)),
        ['p1', 'pat', 'kit', 'sam'],
      );
      // On with no time kept (the write hasn't come back): every one.
      expect(ids(countedAnswers(all, isTeam: true, coachesRsvp: true)), [
        'p1',
        'pat',
        'lee',
        'kit',
        'sam',
      ]);
      // A group's answers are everyone's, as they were.
      expect(
        countedAnswers(all, isTeam: false, coachesRsvp: false),
        hasLength(all.length),
      );
      // For a team as it is.
      const team = Group(
        id: GroupId('a'),
        name: 'Thunder',
        sport: Sport.soccer,
        memberCount: 6,
      );
      expect(ids(countedAnswersOn(team, all)), ['p1']);
      expect(team.asksCoaches, isFalse);
      final asking = team.copyWith(coachesRsvp: true, coachesRsvpSince: on);
      expect(asking.asksCoaches, isTrue);
      expect(ids(countedAnswersOn(asking, all)), ['p1', 'pat', 'kit', 'sam']);
      // Turned off again: hidden, with the time kept for when it's back.
      final hidden = asking.copyWith(coachesRsvp: false);
      expect(ids(countedAnswersOn(hidden, all)), ['p1']);
      // A group never asks its coaches.
      final basic = asking.copyWith(kind: GroupKind.group);
      expect(basic.asksCoaches, isFalse);
      expect(countedAnswersOn(basic, all), hasLength(all.length));
    });

    test("a coach's note shows as their answer does", () {
      RsvpNote note(String id, {bool member = true, DateTime? at}) => RsvpNote(
        eventId: const EventId('e1'),
        groupId: const GroupId('a'),
        participantType: member
            ? ParticipantType.member
            : ParticipantType.player,
        participantId: id,
        note: 'Out of town',
        updatedAt: at,
      );
      final notes = [
        note('p1', member: false),
        note('pat', at: on.add(const Duration(minutes: 5))),
        note('lee', at: on.subtract(const Duration(days: 40))),
        note('kit'),
        // Not a coach who's asked.
        note('sam', at: on.add(const Duration(minutes: 5))),
      ];
      List<String> ids(List<RsvpNote> all) => [
        for (final n in all) n.participantId,
      ];
      const asked = {'pat', 'lee', 'kit'};
      expect(ids(countedNotes(notes, isTeam: true)), ['p1']);
      expect(
        ids(countedNotes(notes, isTeam: true, coaches: asked, since: on)),
        ['p1', 'pat', 'kit'],
      );
      expect(ids(countedNotes(notes, isTeam: true, coaches: asked)), [
        'p1',
        'pat',
        'lee',
        'kit',
      ]);
      expect(countedNotes(notes, isTeam: false), hasLength(notes.length));
    });

    test("who hasn't answered counts the coaches apart (SCHED-8)", () {
      final rsvps = [answer('p1', member: false), answer('lee')];
      expect(
        unansweredOf(
          rsvps,
          roster,
          players,
          isTeam: true,
          links: links,
          coachesRsvp: true,
        ),
        // Ann L hasn't; Pat and Kit haven't; two players and three coaches.
        (open: 1, coaches: 2, total: 5),
      );
      // Off: the players, as before.
      expect(unansweredOf(rsvps, roster, players, isTeam: true, links: links), (
        open: 1,
        coaches: 0,
        total: 2,
      ));
      // A team with no players yet still asks its coaches.
      expect(
        unansweredOf(
          const [],
          roster,
          const [],
          isTeam: true,
          coachesRsvp: true,
        ),
        // With no players, Ann and Kit are asked as coaches too.
        (open: 0, coaches: 4, total: 4),
      );
    });

    test('a coach is asked "Are you coaching?", and with their players on '
        'one card, about them all', () {
      final coach = coachParticipant(
        m('lee').copyWith(displayName: 'Lee Tran'),
      );
      const luke = Participant(
        type: ParticipantType.player,
        id: 'p1',
        name: 'Luke Dunphy',
      );
      const ann = Participant(
        type: ParticipantType.player,
        id: 'p2',
        name: 'Ann Lee',
      );
      expect(coach.isCoach, isTrue);
      expect(coach.isPlayer, isFalse);
      expect(coach.name, 'Lee Tran');
      expect(rsvpHeading(l10n, [coach]), 'Are you coaching?');
      expect(rsvpHeading(l10n, [luke, coach]), 'Are you and Luke going?');
      expect(
        rsvpHeading(l10n, [luke, ann, coach]),
        'Are you and your players going?',
      );
      // On a card's rows the coach is You.
      expect(cardRsvpLabel(l10n, coach), 'You');
      expect(cardRsvpLabel(l10n, luke), 'Luke');
      expect(rsvpRowLabel(l10n, coach, 2), 'You');
      // The count under the players' on the event's page.
      expect(l10n.rsvpCoachesGoing(2, 3), '2 of 3 coaches going');
      expect(l10n.rsvpCoachesGoing(0, 1), '0 of 1 coach going');
      // Who a reminder would notify.
      expect(
        l10n.eventRepostUnansweredBoth(3, 1),
        "3 players and 1 coach haven't answered",
      );
      expect(
        l10n.eventRepostUnansweredBoth(1, 2),
        "1 player and 2 coaches haven't answered",
      );
      expect(l10n.eventRepostUnansweredCoaches(1), "1 coach hasn't answered");
      expect(
        l10n.eventRepostUnansweredCoaches(2),
        "2 coaches haven't answered",
      );
    });
  });

  group('canceling (SCHED-7, #171)', () {
    final now = DateTime.utc(2026, 10, 13, 12);
    Event starting(Duration from, {Duration length = _ninetyMinutes}) => Event(
      id: const EventId('e'),
      groupId: const GroupId('g'),
      type: EventType.practice,
      title: 'Practice',
      startAt: now.add(from),
      endAt: now.add(from + length),
      timeZone: 'America/Chicago',
      createdBy: 'coach',
    );

    test('Post to chat starts checked for an event within a week that '
        "isn't over, and unchecked further off", () {
      expect(cancelPostWithin, const Duration(days: 7));
      expect(
        starting(const Duration(days: 3)).cancelPostsByDefault(now),
        isTrue,
      );
      expect(
        starting(const Duration(days: 7)).cancelPostsByDefault(now),
        isTrue,
      );
      expect(
        starting(const Duration(days: 7, minutes: 1)).cancelPostsByDefault(now),
        isFalse,
      );
      expect(
        starting(const Duration(days: 30)).cancelPostsByDefault(now),
        isFalse,
      );
      // Under way: the team is there, or on its way.
      expect(
        starting(const Duration(minutes: -30)).cancelPostsByDefault(now),
        isTrue,
      );
      // Over: nobody is waiting on it.
      expect(
        starting(const Duration(hours: -3)).cancelPostsByDefault(now),
        isFalse,
      );
      expect(
        starting(const Duration(minutes: -90)).cancelPostsByDefault(now),
        isFalse,
      );
    });

    test('a cancel tells the team and posts nothing unless it says '
        'otherwise', () {
      const how = CancelOptions();
      expect(how.notify, isTrue);
      expect(how.postToChat, isFalse);
      expect(how.note, isEmpty);
      expect(
        const CancelOptions(notify: false, note: 'Rained out'),
        const CancelOptions(notify: false, note: 'Rained out'),
      );
    });

    test('a note is one tidy line, no longer than the most, cut between '
        'characters', () {
      expect(
        cleanCancelNote('  Rained out,\n makeup   TBD '),
        'Rained out, makeup TBD',
      );
      expect(cleanCancelNote('   '), isEmpty);
      expect(Limits.eventCancelNoteMax, 200);
      expect(cleanCancelNote('x' * 200), 'x' * 200);
      expect(cleanCancelNote('x' * 300), 'x' * 200);
      // An emoji is two of the server's units: it's kept whole or not at
      // all.
      expect(cleanCancelNote('${'x' * 199}🌧 off'), 'x' * 199);
      expect(cleanCancelNote('${'x' * 198}🌧 off'), '${'x' * 198}🌧');
      expect(cleanCancelNote('${'x' * 195} rain today'), '${'x' * 195} rain');
      expect(cleanCancelNote('${'x' * 199} rain'), 'x' * 199);
    });
  });

  test('the .ics file for the web download (SCHED-10)', () {
    final ics = buildIcs(
      CalendarEntry(
        id: 'e1',
        title: 'Practice, Field 2',
        start: DateTime.utc(2026, 10, 13, 23),
        end: DateTime.utc(2026, 10, 14, 0, 30),
        timeZone: 'America/Chicago',
        location: 'Riverside Park',
      ),
      now: DateTime.utc(2026, 10, 12, 9),
    );
    expect(ics, contains('DTSTART:20261013T230000Z\r\n'));
    expect(ics, contains('DTEND:20261014T003000Z\r\n'));
    expect(ics, contains(r'SUMMARY:Practice\, Field 2'));
    expect(ics, contains('UID:e1@getbattleplan.app'));
    final allDay = buildIcs(
      CalendarEntry(
        id: 'e2',
        title: 'Camp',
        start: DateTime.utc(2026, 7, 6, 5),
        end: DateTime.utc(2026, 7, 9, 5),
        timeZone: 'America/Chicago',
        allDay: true,
        startDate: DateTime.utc(2026, 7, 6),
        endDate: DateTime.utc(2026, 7, 9),
      ),
      now: DateTime.utc(2026, 7, 2),
    );
    expect(allDay, contains('DTSTART;VALUE=DATE:20260706'));
    expect(allDay, contains('DTEND;VALUE=DATE:20260709'));
  });
}
