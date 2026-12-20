import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_colors.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/text_lists.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// "Tue and Thu", "Mon, Wed, and Fri": the schedule's files get it here.
export 'package:battleplan/core/text_lists.dart' show joinAnd;

/// How the schedule writes events: type names, colors, and icons, times
/// in the viewer's zone (SCHED-9), counts, and series lines.

String typeLabel(AppLocalizations l10n, EventType type) => switch (type) {
  EventType.game => l10n.eventTypeGame,
  EventType.scrimmage => l10n.eventTypeScrimmage,
  EventType.practice => l10n.eventTypePractice,
  EventType.meeting => l10n.eventTypeMeeting,
  EventType.social => l10n.eventTypeSocial,
  EventType.other => l10n.eventTypeOther,
};

/// The event-type color from the theme (ARCH §5.5). A scrimmage takes the
/// game's (#183), so every scheme and every team's theme colors it with no
/// new color to pick.
Color typeColor(BuildContext context, EventType type) {
  final c = AppColors.of(context);
  return switch (type) {
    EventType.game || EventType.scrimmage => c.game,
    EventType.practice => c.practice,
    EventType.meeting => c.meeting,
    EventType.social => c.social,
    EventType.other => c.otherEvent,
  };
}

/// The event type's candy (Gumdrop Pop): games and scrimmages tangerine,
/// practices grape, meetings blue raspberry, socials mint, other events
/// bubblegum, the same as [typeColor].
GumdropAccent typeAccent(BuildContext context, EventType type) {
  final g = GumdropColors.of(context);
  // Boot Camp Mix (#85): red games, blue practices and meetings, purple
  // socials, orange for anything else.
  return switch (type) {
    EventType.game || EventType.scrimmage => g.tangerine,
    EventType.practice => g.grape,
    EventType.meeting => g.blueRaspberry,
    EventType.social => g.bubblegum,
    EventType.other => g.lemon,
  };
}

/// An event's kind as its tag says it: "Game · Home", "Scrimmage · Away",
/// "Practice" (#85, SPEC §5.4.5).
String eventKindLabel(AppLocalizations l10n, Event event) => [
  typeLabel(l10n, event.type),
  if (event.hasGameFields && event.homeAway == HomeAway.home) l10n.eventHome,
  if (event.hasGameFields && event.homeAway == HomeAway.away) l10n.eventAway,
].join(' · ');

IconData typeIcon(EventType type) => switch (type) {
  EventType.game => AppIcons.game,
  EventType.scrimmage => AppIcons.scrimmage,
  EventType.practice => AppIcons.practice,
  EventType.meeting => AppIcons.meeting,
  EventType.social => AppIcons.social,
  EventType.other => AppIcons.event,
};

String filterLabel(AppLocalizations l10n, EventFilter f) => switch (f) {
  EventFilter.games => l10n.eventFilterGames,
  EventFilter.practices => l10n.eventFilterPractices,
  EventFilter.other => l10n.eventFilterOther,
};

String statusLabel(AppLocalizations l10n, RsvpStatus s) => switch (s) {
  RsvpStatus.going => l10n.rsvpGoing,
  RsvpStatus.maybe => l10n.rsvpMaybe,
  RsvpStatus.notGoing => l10n.rsvpNotGoing,
};

Color statusColor(BuildContext context, RsvpStatus s) {
  final c = AppColors.of(context);
  return switch (s) {
    RsvpStatus.going => c.going,
    RsvpStatus.maybe => c.maybe,
    RsvpStatus.notGoing => c.notGoing,
  };
}

/// The answer's candy (Gumdrop Pop): mint, lemon, or cherry, for a face
/// with ink on it.
GumdropAccent statusAccent(BuildContext context, RsvpStatus s) {
  final g = GumdropColors.of(context);
  return switch (s) {
    RsvpStatus.going => g.mint,
    RsvpStatus.maybe => g.lemon,
    // Can't go is its own salmon in Boot Camp Mix (#85), not the red.
    RsvpStatus.notGoing => g.cantGo,
  };
}

IconData statusIcon(RsvpStatus s) => switch (s) {
  RsvpStatus.going => AppIcons.going,
  RsvpStatus.maybe => AppIcons.maybe,
  RsvpStatus.notGoing => AppIcons.notGoing,
};

/// How many are going on a card (PLAYER-6): "7/12 going" out of [total],
/// the active players on a team ([isTeam], true for every team, even one
/// with no players yet) or the members of a group, who answer for
/// themselves. Null on a team with no players.
String? eventCountsText(
  AppLocalizations l10n,
  Event event, {
  required bool isTeam,
  required int total,
}) {
  if (isTeam && total == 0) return null;
  return l10n.rsvpGoingShort(goingOf(event, isTeam: isTeam), total);
}

/// How many are going: players on a team, everyone in a group.
int goingOf(Event event, {required bool isTeam}) => isTeam
    ? event.rsvpCounts.going
    : (event.rsvpCounts + event.staffCounts).going;

/// The label over one set of answer buttons (PLAYER-6): the player's first
/// name ("Luke"), or "You" for the member's own player and for themselves
/// beside others; null when it's only me in a group ([count] rows in all).
String? rsvpRowLabel(AppLocalizations l10n, Participant p, int count) {
  if (!p.isPlayer) return count > 1 ? l10n.eventYou : null;
  return p.isMe ? l10n.eventYou : p.firstName;
}

/// The name on a card's RSVP row (6.2): the player's first name ("Luke"),
/// or "You" for my own player, in a group, and for a coach's own row on a
/// team whose coaches RSVP too (#199).
String cardRsvpLabel(AppLocalizations l10n, Participant p) =>
    p.isPlayer && !p.isMe ? p.firstName : l10n.eventYou;

/// The question over my answer buttons (PLAYER-6): "Are you going?" for
/// myself (my own player, or in a group), "Is Luke going?" for one player,
/// "Are your players going?" for several. A coach answering for themselves
/// (#199) is asked "Are you coaching?", and beside the players they're here
/// for, on a card where one question covers every row, "Are you and Luke
/// going?" or "Are you and your players going?". The event's page asks the
/// coach apart from the players, so it passes each on its own.
String rsvpHeading(AppLocalizations l10n, List<Participant> mine) {
  final players = [
    for (final p in mine)
      if (!p.isCoach) p,
  ];
  if (players.length < mine.length) {
    return switch (players) {
      [] => l10n.eventAreYouCoaching,
      [final p] => l10n.eventAreYouAndPlayerGoing(p.firstName),
      _ => l10n.eventAreYouAndPlayersGoing,
    };
  }
  if (mine.length > 1) return l10n.eventArePlayersGoing;
  final p = mine.single;
  return p.isPlayer && !p.isMe
      ? l10n.eventIsPlayerGoing(p.firstName)
      : l10n.eventAreYouGoing;
}

/// "6:00 PM" in [zone].
String timeIn(AppLocalizations l10n, DateTime instant, String zone) =>
    DateFormat.jm(l10n.localeName).format(ZonedTime.wallClock(zone, instant));

/// "Tue, Oct 13".
String dayLabel(AppLocalizations l10n, DateTime date) =>
    DateFormat.MMMEd(l10n.localeName).format(date);

/// "Oct 13".
String shortDate(AppLocalizations l10n, DateTime date) =>
    DateFormat.MMMd(l10n.localeName).format(date);

/// "6:00–7:30 PM" (SPEC §7.3): the times of one day joined by a closed-up
/// en dash, with AM or PM said once when both share it; "11:00 AM–12:30
/// PM" when they don't. A 24-hour locale gives "18:00–19:30".
String _sameDayRange(AppLocalizations l10n, DateTime start, DateTime end) {
  final full = DateFormat.jm(l10n.localeName);
  final pattern = full.pattern ?? '';
  // The pattern without its AM/PM field and the space beside it (a narrow
  // no-break space in English, which \s covers); only for a plain
  // pattern, with no quoted text that could hold an "a".
  final bare = pattern.replaceAll(RegExp(r'\s*a\s*'), '');
  final period = DateFormat('a', l10n.localeName);
  final shared =
      pattern.contains('a') &&
      !pattern.contains("'") &&
      bare.isNotEmpty &&
      period.format(start) == period.format(end);
  final first = shared
      ? DateFormat(bare, l10n.localeName).format(start)
      : full.format(start);
  return '$first–${full.format(end)}';
}

/// When an event happens, in the viewer's zone (SCHED-9): "6:00–7:30 PM",
/// or "All day". Without [withDay] the day is left to the row's date
/// block.
String timeRange(
  AppLocalizations l10n,
  Event e,
  String viewerZone, {
  bool withDay = false,
}) {
  if (e.allDay) {
    final first = e.startDate == null ? null : parseDateKey(e.startDate!);
    final last = e.endDate == null ? null : parseDateKey(e.endDate!);
    if (!withDay || first == null) return l10n.eventAllDay;
    if (last == null || last == first) {
      return '${dayLabel(l10n, first)} · ${l10n.eventAllDay}';
    }
    return '${dayLabel(l10n, first)} – ${dayLabel(l10n, last)} · '
        '${l10n.eventAllDay}';
  }
  final start = ZonedTime.wallClock(viewerZone, e.startAt);
  final end = ZonedTime.wallClock(viewerZone, e.endAt);
  final sameDay =
      start.year == end.year &&
      start.month == end.month &&
      start.day == end.day;
  final range = sameDay
      ? _sameDayRange(l10n, start, end)
      : '${timeIn(l10n, e.startAt, viewerZone)} – '
            '${dayLabel(l10n, end)} ${timeIn(l10n, e.endAt, viewerZone)}';
  return withDay ? '${dayLabel(l10n, start)} · $range' : range;
}

/// Where an event is, in words: the place's name, its address when it has
/// no name, or "Pinned on Google Maps" for a place that's only a pin
/// (#149), which 1.5.0 lets a coach save. Null for no place.
String? placeLabel(AppLocalizations l10n, EventLocation? location) {
  if (location == null) return null;
  if (location.label.isNotEmpty) return location.label;
  return location.placeId != null ? l10n.placePinned : null;
}

/// Whether distances are in miles where the device is set to
/// [countryCode]: the US, the UK, Liberia and Myanmar, and anywhere that
/// doesn't say. Kilometers everywhere else, Canada included.
bool usesMiles(String? countryCode) =>
    countryCode == null ||
    countryCode.isEmpty ||
    const {'US', 'GB', 'LR', 'MM'}.contains(countryCode.toUpperCase());

/// How far [meters] is: "0.3 mi", "12 mi", "1,605 mi", or the same in
/// kilometers; [spoken], "0.3 miles away".
String distanceLabel(
  AppLocalizations l10n,
  int meters, {
  required bool miles,
  bool spoken = false,
}) {
  final far = meters / (miles ? 1609.344 : 1000);
  final n = far < 10
      ? NumberFormat('0.0', l10n.localeName).format(far)
      : NumberFormat.decimalPattern(l10n.localeName).format(far.round());
  return switch ((miles, spoken)) {
    (true, false) => l10n.placeMiles(n),
    (true, true) => l10n.placeMilesAway(n),
    (false, false) => l10n.placeKm(n),
    (false, true) => l10n.placeKmAway(n),
  };
}

/// "6:00 PM CDT · 7:00 PM your time" when the event's zone shows a
/// different clock than the viewer's; null when they agree or it's all
/// day (SCHED-9).
String? otherZoneLine(AppLocalizations l10n, Event e, String viewerZone) {
  if (e.allDay) return null;
  if (ZonedTime.offsetAt(e.timeZone, e.startAt) ==
      ZonedTime.offsetAt(viewerZone, e.startAt)) {
    return null;
  }
  final theirs =
      '${timeIn(l10n, e.startAt, e.timeZone)} '
      '${ZonedTime.abbreviation(e.timeZone, e.startAt)}';
  return '$theirs · ${l10n.eventYourTime(timeIn(l10n, e.startAt, viewerZone))}';
}

/// "Tue" for ISO weekday [day] (Monday = 1).
String weekdayShort(AppLocalizations l10n, int day) =>
    // 2024-01-01 was a Monday.
    DateFormat.E(l10n.localeName).format(DateTime(2024, 1, day));

String weekdaysText(AppLocalizations l10n, List<int> days) => joinAnd(l10n, [
  for (final d in [...days]..sort()) weekdayShort(l10n, d),
]);

/// "24 practices", "1 game", "3 scrimmages" (SCHED-3).
String eventCount(AppLocalizations l10n, EventType type, int count) =>
    switch (type) {
      EventType.game => l10n.countGames(count),
      EventType.scrimmage => l10n.countScrimmages(count),
      EventType.practice => l10n.countPractices(count),
      EventType.meeting => l10n.countMeetings(count),
      EventType.social => l10n.countSocials(count),
      EventType.other => l10n.countEvents(count),
    };

/// The rule part of a series: "Tue and Thu", "Every 2 weeks on Tue",
/// "Every day", "Every 3 days".
String ruleText(AppLocalizations l10n, Recurrence r) => switch (r.freq) {
  RepeatFreq.daily =>
    r.interval == 1 ? l10n.repeatEveryDay : l10n.repeatEveryNDays(r.interval),
  RepeatFreq.weekly =>
    r.interval == 1
        ? weekdaysText(l10n, r.byWeekday)
        : l10n.repeatEveryNWeeksOn(r.interval, weekdaysText(l10n, r.byWeekday)),
};

/// The form's line under Repeat: "24 practices · Tue and Thu · Oct 13 –
/// Dec 17" (SCHED-3).
String seriesSummary(
  AppLocalizations l10n,
  EventType type,
  Recurrence rule,
  List<String> dates,
) {
  if (dates.isEmpty) return l10n.repeatNoDates;
  final first = shortDate(l10n, parseDateKey(dates.first));
  final last = shortDate(l10n, parseDateKey(dates.last));
  return [
    eventCount(l10n, type, dates.length),
    ruleText(l10n, rule),
    if (dates.length == 1) first else '$first – $last',
  ].join(' · ');
}

/// "Repeats weekly on Tue and Thu until Dec 17" (SCHED-4).
String repeatsLine(AppLocalizations l10n, Recurrence r) {
  final rule = switch (r.freq) {
    RepeatFreq.daily =>
      r.interval == 1 ? l10n.repeatsDaily : l10n.repeatsEveryNDays(r.interval),
    RepeatFreq.weekly =>
      r.interval == 1
          ? l10n.repeatsWeekly(weekdaysText(l10n, r.byWeekday))
          : l10n.repeatsEveryNWeeks(
              r.interval,
              weekdaysText(l10n, r.byWeekday),
            ),
  };
  if (r.untilDate != null) {
    // Arguments by name: date, then rule.
    return l10n.repeatsUntil(shortDate(l10n, parseDateKey(r.untilDate!)), rule);
  }
  if (r.count != null) return l10n.repeatsTimes(r.count!, rule);
  return rule;
}

/// "15 min", "1 h", "1 day", "1 week" before (SCHED-3).
String reminderLabel(AppLocalizations l10n, int minutes) {
  if (minutes % 10080 == 0) return l10n.reminderWeeks(minutes ~/ 10080);
  if (minutes % 1440 == 0) return l10n.reminderDays(minutes ~/ 1440);
  if (minutes % 60 == 0) return l10n.reminderHours(minutes ~/ 60);
  return l10n.reminderMinutes(minutes);
}
