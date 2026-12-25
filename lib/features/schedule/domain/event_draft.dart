import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/website.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'event_draft.freezed.dart';

/// The event form (SCHED-3): everything the person typed, before it
/// becomes an event, a series, or an edit. Dates are date-only values
/// (midnight UTC); times are minutes after midnight in [timeZone].
@freezed
abstract class EventDraft with _$EventDraft {
  const factory({
    required String timeZone,
    @Default(EventType.practice) EventType type,

    /// Left blank, a game becomes "vs. Opponent", a scrimmage "Scrimmage
    /// vs. Opponent", and a Practice, Meeting or Social its type's name
    /// (see [effectiveTitle]).
    @Default('') String title,
    @Default('') String description,
    @Default('') String locationName,
    @Default('') String locationAddress,

    /// The Google Maps place the event is pinned to (#145), or null.
    String? locationPlaceId,

    /// Where exactly, once there ("Field 4", #163); kept only with a place.
    @Default('') String locationNote,

    /// The Website box as typed (#185): "example.com/cup". Saved as a
    /// link ([savedWebsite]); '' for none.
    @Default('') String website,
    @Default(false) bool allDay,

    /// Empty on a duplicate until picked (SCHED-3 Duplicate).
    DateTime? date,

    /// An all-day event's last day; null means the same day as [date].
    DateTime? endDate,
    @Default(defaultStartMinutes) int startMinutes,
    @Default(19 * 60 + 30) int endMinutes,
    @Default('') String opponent,
    HomeAway? homeAway,
    int? arriveMinutesBefore,
    @Default(true) bool rsvpEnabled,

    /// A deadline picked while there's no [date] yet, as on a duplicate:
    /// the very day and time. [onDay] ties it to the date once one is
    /// picked. See [deadline].
    DateTime? rsvpDeadline,

    /// The deadline as days before [date] at a time of day in [timeZone],
    /// so an event that moves to another day takes its deadline along
    /// (#236): one left on the old day closed the RSVPs before the new day
    /// had come, or kept the event from saving.
    int? deadlineDaysBefore,
    int? deadlineMinutes,

    /// The [date] the deadline was set for: the event's as the form opened
    /// on it, or the one there when it was picked. Null on a duplicate,
    /// whose deadline comes from another event. See [deadlineMoved].
    DateTime? deadlineFor,
    @Default(<int>[]) List<int> reminderOffsets,
    @Default(true) bool notifyTeam,

    /// Off until the person checks Post to chat: a new event stays out of
    /// the chat unless asked, since the schedule and Notify team already
    /// cover it (owner's request 2026-11-10, SCHED-3).
    @Default(false) bool postToChat,

    /// Null: doesn't repeat (the default).
    RepeatRule? repeat,

    /// On a "This and following" edit, the edited event's series date: the
    /// new rule starts there, as the server starts it, even when the event
    /// was moved to another day (SCHED-6).
    String? seriesFrom,

    /// On a "This and following" edit, how many of the old series' events
    /// fall before [seriesFrom]. A rule that ends after N events counts
    /// the whole series, so the server leaves these out (SCHED-6).
    @Default(0) int countBefore,
  }) = _EventDraft;

  const new _();

  /// A copy of [event] for editing it, or for Duplicate ([duplicate]):
  /// everything but the date, which stays empty, and nothing of its RSVPs,
  /// canceled state, or series (SCHED-3). A duplicate starts with Post to
  /// chat off, as a new event does, so it goes in the chat only when
  /// checked again.
  factory fromEvent(Event event, {bool duplicate = false}) {
    final start = ZonedTime.wallClock(event.timeZone, event.startAt);
    final end = ZonedTime.wallClock(event.timeZone, event.endAt);
    final firstDay = firstDayOf(event);
    final lastDay = event.allDay && event.endDate != null
        ? parseDateKey(event.endDate!)
        : null;
    final deadline = event.rsvpDeadline == null
        ? null
        : ZonedTime.wallClock(event.timeZone, event.rsvpDeadline!);
    final deadlineDay = deadline == null
        ? null
        : DateTime.utc(deadline.year, deadline.month, deadline.day);
    // An event titled as it would title itself stays automatic, so
    // changing the opponent changes a game's title ("duplicate last week's
    // game, change the date and opponent", SCHED-3 acceptance), and
    // changing a "Practice" to a Meeting makes it "Meeting".
    final auto = autoEventTitle(
      event.type,
      event.opponent ?? '',
      event.homeAway,
    );
    final autoTitle = auto.isNotEmpty && event.title.trim() == auto;
    return EventDraft(
      timeZone: event.timeZone,
      type: event.type,
      title: autoTitle ? '' : event.title,
      description: event.description,
      locationName: event.location?.name ?? '',
      locationAddress: event.location?.address ?? '',
      locationPlaceId: event.location?.placeId,
      locationNote: event.location?.note ?? '',
      // A copy keeps the link too, as it keeps the notes (#185).
      website: event.website ?? '',
      allDay: event.allDay,
      date: duplicate ? null : firstDay,
      endDate: duplicate || lastDay == firstDay ? null : lastDay,
      startMinutes: event.allDay ? 18 * 60 : start.hour * 60 + start.minute,
      endMinutes: event.allDay ? 19 * 60 + 30 : end.hour * 60 + end.minute,
      opponent: event.opponent ?? '',
      homeAway: event.homeAway,
      arriveMinutesBefore: event.arriveMinutesBefore,
      rsvpEnabled: event.rsvpEnabled,
      // As far before the date as it is now, whichever date that becomes:
      // a copy's own, or a new one for an event that moves (#236).
      deadlineDaysBefore: deadlineDay == null
          ? null
          : firstDay.difference(deadlineDay).inDays,
      deadlineMinutes: deadline == null
          ? null
          : deadline.hour * 60 + deadline.minute,
      deadlineFor: duplicate || deadline == null ? null : firstDay,
      reminderOffsets: event.allDay
          ? allDayReminders(event.reminderOffsets)
          : event.reminderOffsets,
      notifyTeam: event.notifyTeam,
      // Most events made before 2026-11-10 were posted only because the
      // box started checked, so a copy doesn't take it from the original.
      postToChat: !duplicate && event.postToChat,
    );
  }

  /// The next of several events added one after another (#224): this one
  /// a week on, with everything else as it is, so a coach only types who's
  /// next. A game's opponent is empty, and so is a title typed for one,
  /// which was about that game. The RSVP deadline stays as far before the
  /// start, and Post to chat goes back off, as on any new event.
  EventDraft next() => copyWith(
    title: hasGameFields ? '' : title,
    opponent: '',
    date: date == null ? null : addDays(date!, 7),
    endDate: endDate == null ? null : addDays(endDate!, 7),
    postToChat: false,
    repeat: null,
  );

  /// This event on [day], with its RSVP deadline as far before it as it
  /// was before the old date (#236). One picked for the day to come, while
  /// there was no date yet or the old one was already before it, stays
  /// where it was picked, and goes with the date from then on.
  EventDraft onDay(DateTime day) {
    final dated = copyWith(date: day);
    final start = startAt;
    final picked = deadline;
    if (picked == null || (start != null && picked.isBefore(start))) {
      return dated;
    }
    final wall = ZonedTime.wallClock(timeZone, picked);
    return dated.withDeadline(
      DateTime.utc(wall.year, wall.month, wall.day),
      wall.hour * 60 + wall.minute,
    );
  }

  /// This event with its RSVP deadline picked: [minutes] after midnight on
  /// [day], in [timeZone].
  EventDraft withDeadline(DateTime day, int minutes) {
    final on = date;
    return copyWith(
      rsvpDeadline: on == null
          ? ZonedTime.instantOf(timeZone, day, minutes)
          : null,
      deadlineDaysBefore: on?.difference(day).inDays,
      deadlineMinutes: on == null ? null : minutes,
      deadlineFor: on,
    );
  }

  /// This event with no RSVP deadline.
  EventDraft withoutDeadline() => copyWith(
    rsvpDeadline: null,
    deadlineDaysBefore: null,
    deadlineMinutes: null,
    deadlineFor: null,
  );

  /// Whether it has an RSVP deadline, though on a duplicate it's not known
  /// when until a date is picked ([deadline]).
  bool get hasDeadline => rsvpDeadline != null || deadlineDaysBefore != null;

  /// Whether the deadline is where it is only because it went along with
  /// the event to another day: nobody picked it for this one.
  bool get deadlineMoved => deadlineFor != null && deadlineFor != date;

  /// This event as a home game like [game], the team's last one (#224):
  /// its times, arrival time, time zone and place, on [date]. Not its
  /// notes or website, which were about that game.
  EventDraft likeHomeGame(Event game, {required DateTime? date}) {
    final was = EventDraft.fromEvent(game, duplicate: true);
    return (date == null ? copyWith(date: null) : onDay(date)).copyWith(
      homeAway: HomeAway.home,
      endDate: null,
      timeZone: was.timeZone,
      allDay: was.allDay,
      startMinutes: was.startMinutes,
      endMinutes: was.endMinutes,
      arriveMinutesBefore: was.arriveMinutesBefore,
      locationName: was.locationName,
      locationAddress: was.locationAddress,
      locationPlaceId: was.locationPlaceId,
      locationNote: was.locationNote,
    );
  }

  /// A game or a scrimmage, with an opponent, home or away, and an
  /// arrival time (#183).
  bool get hasGameFields => type.hasGameFields;

  /// The title as saved: what was typed, or else [autoTitle].
  String get effectiveTitle {
    final typed = title.trim();
    return typed.isNotEmpty ? typed : autoTitle;
  }

  /// What a blank title saves as, which the Title field shows as its hint:
  /// "vs. Eagles" / "@ Eagles" for a game with an opponent, "Scrimmage vs.
  /// Eagles" or "Scrimmage" for a scrimmage (#183), the type's name for a
  /// Practice, Meeting or Social (#17), and nothing for Other, which needs
  /// one typed.
  String get autoTitle => autoEventTitle(type, opponent, homeAway);

  /// The RSVP deadline as saved: as many days before the date as it was
  /// picked, or as the original's on a duplicate. Null without one, or
  /// while a duplicate has no date.
  DateTime? get deadline {
    if (rsvpDeadline != null) return rsvpDeadline;
    final days = deadlineDaysBefore;
    final minutes = deadlineMinutes;
    if (days == null || minutes == null || date == null) return null;
    return ZonedTime.instantOf(timeZone, addDays(date!, -days), minutes);
  }

  /// The location, or null when it has no name, address, or pin: a note
  /// alone isn't a place, so it goes only with one (#163).
  EventLocation? get location {
    final name = locationName.trim();
    final address = locationAddress.trim();
    final pin = locationPlaceId;
    if (name.isEmpty && address.isEmpty && pin == null) return null;
    return EventLocation(
      name: name,
      address: address,
      placeId: pin,
      note: locationNote.trim(),
    );
  }

  /// The website as saved (#185): what's typed as a link, with
  /// "https://" before an address typed without it ([websiteFrom]), or
  /// null with nothing typed. [problemAt] refuses one that isn't a web
  /// address ([isWebsite]).
  String? get savedWebsite {
    final link = websiteFrom(website);
    return link.isEmpty ? null : link;
  }

  /// The last day of an all-day event.
  DateTime? get lastDay => endDate ?? date;

  /// Whether it starts before [now], so it would go straight under Past:
  /// a timed event whose start has passed, or an all-day one on a day
  /// before today in [timeZone]. Saving a new one asks first (#17).
  bool startsBefore(DateTime now) {
    final day = date;
    if (day == null) return false;
    if (allDay) return day.isBefore(upcomingDay(timeZone, now));
    return startAt!.isBefore(now);
  }

  /// When it starts: the time in [timeZone] on [date], or midnight there
  /// for all-day events. Null until a date is picked.
  DateTime? get startAt => date == null ? null : startOn(date!);

  /// When it ends: an end time at or before the start means the next day;
  /// all-day events end at the midnight after their last day.
  DateTime? get endAt => date == null ? null : endOn(date!, lastDay: lastDay);

  /// The start on [day], for each date of a series.
  DateTime startOn(DateTime day) =>
      ZonedTime.instantOf(timeZone, day, allDay ? 0 : startMinutes);

  /// The end for an event starting on [day].
  DateTime endOn(DateTime day, {DateTime? lastDay}) {
    if (allDay) {
      return ZonedTime.instantOf(timeZone, addDays(lastDay ?? day, 1), 0);
    }
    final nextDay = endMinutes <= startMinutes;
    return ZonedTime.instantOf(
      timeZone,
      nextDay ? addDays(day, 1) : day,
      endMinutes,
    );
  }

  /// The series rule as sent, starting on [date] (on a "This and
  /// following" edit, on [seriesFrom]); null when it doesn't repeat or has
  /// no date yet. Its count is the whole series' (see [savedRecurrence]).
  Recurrence? get recurrence {
    final r = repeat;
    final d = date;
    if (r == null || d == null) return null;
    return Recurrence(
      freq: r.freq,
      startDate: seriesFrom ?? dateKey(d),
      interval: r.interval,
      byWeekday: r.freq == RepeatFreq.weekly
          ? ([...r.byWeekday]..sort())
          : const [],
      untilDate: r.endsOnDate ? r.untilDate : null,
      count: r.endsOnDate ? null : r.count,
      skipDates: [...r.skipDates]..sort(),
    );
  }

  /// The rule as the server saves it: on a "This and following" edit, a
  /// rule that ends after N events keeps only those left after the
  /// [countBefore] that came before this one, at least one (SCHED-6).
  Recurrence? get savedRecurrence {
    final r = recurrence;
    if (r == null || seriesFrom == null || r.count == null) return r;
    return r.copyWith(count: math.max(1, r.count! - countBefore));
  }

  /// The series' dates for the form's preview (SCHED-3): exactly what
  /// saving makes.
  SeriesDates? get seriesDates =>
      savedRecurrence == null ? null : expandRecurrence(savedRecurrence!);

  /// The event's fields without dates (`eventSeries.template`).
  EventTemplate get template => EventTemplate(
    type: type,
    title: effectiveTitle,
    description: description.trim(),
    location: location,
    website: savedWebsite,
    allDay: allDay,
    startTime: allDay ? null : hhmm(startMinutes),
    endTime: allDay ? null : hhmm(endMinutes),
    timeZone: timeZone,
    arriveMinutesBefore: hasGameFields ? arriveMinutesBefore : null,
    opponent: hasGameFields && opponent.trim().isNotEmpty
        ? opponent.trim()
        : null,
    homeAway: hasGameFields ? homeAway : null,
    rsvpEnabled: rsvpEnabled,
    reminderOffsets: allDay
        ? allDayReminders(reminderOffsets)
        : [
            for (final o in reminderOffsetsMinutes)
              if (reminderOffsets.contains(o)) o,
          ],
    notifyTeam: notifyTeam,
    postToChat: postToChat,
  );

  /// What keeps it from saving at [now], or null when it's ready. Each
  /// check matches a rule the server enforces too, except
  /// [DraftProblem.deadlinePassed], which is only the form's.
  DraftProblem? problemAt(DateTime now) {
    final t = effectiveTitle;
    if (t.isEmpty) return DraftProblem.title;
    if (tooLong(t, Limits.eventTitleMax)) return DraftProblem.title;
    if (tooLong(description, Limits.eventNotesMax)) {
      return DraftProblem.notes;
    }
    // Only a web address, http or https, is kept (#185).
    if (savedWebsite case final link? when !isWebsite(link)) {
      return DraftProblem.website;
    }
    if (tooLong(locationName, Limits.locationNameMax) ||
        tooLong(locationAddress, Limits.locationAddressMax) ||
        tooLong(locationNote, Limits.locationNoteMax)) {
      return DraftProblem.location;
    }
    if (hasGameFields && tooLong(opponent, Limits.opponentMax)) {
      return DraftProblem.opponent;
    }
    if (date == null) return DraftProblem.date;
    if (allDay && endDate != null && endDate!.isBefore(date!)) {
      return DraftProblem.date;
    }
    if (reminderOffsets.length > Limits.eventRemindersMax) {
      return DraftProblem.reminders;
    }
    if (rsvpEnabled && repeat == null && deadline != null) {
      if (!deadline!.isBefore(startAt!)) return DraftProblem.deadline;
      // An event moved to a day so near that its deadline has gone by
      // would take no answers, and nobody chose that (#236). One picked
      // for this day in the past is a way to close RSVPs now.
      if (deadlineMoved && !now.isBefore(deadline!) && startAt!.isAfter(now)) {
        return DraftProblem.deadlinePassed;
      }
    }
    if (repeat != null) {
      final rule = savedRecurrence!;
      if (!rule.isValid) return DraftProblem.repeat;
      if (expandRecurrence(rule).dates.isEmpty) return DraftProblem.repeat;
    }
    return null;
  }
}

/// A team event's title, picked from a list instead of typed (#138, owner's
/// request 2026-12-01; SCHED-3): Practice, Game, Scrimmage, Meeting, or
/// Other, which shows a box to type it. A group's events keep the typed
/// title. Each choice is a type and a title, both saved as they always
/// were: nothing new is stored. Since #183 Scrimmage is a type of its own;
/// before, it was a Game titled "Scrimmage vs. Eagles", and those stay
/// games.
enum TitleChoice {
  practice,
  game,
  scrimmage,
  meeting,
  other;

  /// The type picking this sets. A scrimmage is its own type (#183), with
  /// an opponent, home or away, and an arrival time, as a game has.
  EventType get type => switch (this) {
    practice => EventType.practice,
    game => EventType.game,
    scrimmage => EventType.scrimmage,
    meeting => EventType.meeting,
    other => EventType.other,
  };

  /// Where the list goes when [type]'s chip is picked: a Social has no
  /// place on it, so it's an Other.
  static TitleChoice forType(EventType type) => switch (type) {
    EventType.practice => practice,
    EventType.game => game,
    EventType.scrimmage => scrimmage,
    EventType.meeting => meeting,
    EventType.social || EventType.other => other,
  };

  /// The title this saves with [opponent], as [EventDraft.title]: empty
  /// where the draft titles itself ("Practice", "Meeting", a game's "vs.
  /// Eagles", a scrimmage's "Scrimmage vs. Eagles" or "Scrimmage"), and
  /// "Game" for a game without an opponent yet. [typed] for Other. Saved
  /// as text, so in English, as [autoTypeTitle]'s are.
  String titleWith(String opponent, HomeAway? homeAway, {String typed = ''}) {
    final versus = autoGameTitle(opponent, homeAway);
    return switch (this) {
      practice || scrimmage || meeting => '',
      game => versus.isEmpty ? 'Game' : '',
      other => typed,
    };
  }

  /// The choice [draft] stands for, as when an event is opened for
  /// editing: the one of its type that would save its very title, or else
  /// Other, with the title in the box. So a practice called "Hitting
  /// practice" opens on Other and keeps its name and its type.
  static TitleChoice of(EventDraft draft) {
    final title = draft.effectiveTitle;
    for (final c in [practice, game, scrimmage, meeting]) {
      if (c.type != draft.type) continue;
      final saved = draft.copyWith(
        title: c.titleWith(draft.opponent, draft.homeAway),
      );
      if (saved.effectiveTitle == title) return c;
    }
    return other;
  }
}

/// When a new event starts unless changed: 6 PM (SCHED-3).
const int defaultStartMinutes = 18 * 60;

/// The first day an event at [startMinutes] in [timeZone] is still ahead
/// at [now]: today there, or tomorrow once that time has come. Without
/// [startMinutes] (all day), today. A new event starts on it, so one made
/// in the evening isn't over before it's saved (#17, 2026-11-16: after
/// 6 PM a new event opened on today, already past).
DateTime upcomingDay(String timeZone, DateTime now, {int? startMinutes}) {
  final w = ZonedTime.wallClock(timeZone, now);
  final today = DateTime.utc(w.year, w.month, w.day);
  if (startMinutes == null || w.hour * 60 + w.minute < startMinutes) {
    return today;
  }
  return addDays(today, 1);
}

/// The first day of [event], in its own zone.
DateTime firstDayOf(Event event) {
  if (event.allDay && event.startDate != null) {
    return parseDateKey(event.startDate!);
  }
  final start = ZonedTime.wallClock(event.timeZone, event.startAt);
  return DateTime.utc(start.year, start.month, start.day);
}

/// A week after [event], or, when that has gone by, the first same weekday
/// it could still start on at [now]: where a game like it probably goes
/// (#224). A Saturday game's is a Saturday.
DateTime weekAfter(Event event, DateTime now) {
  final day = firstDayOf(event);
  final start = ZonedTime.wallClock(event.timeZone, event.startAt);
  final from = upcomingDay(
    event.timeZone,
    now,
    startMinutes: event.allDay ? null : start.hour * 60 + start.minute,
  );
  final weeks = (from.difference(day).inDays + 6) ~/ 7;
  return addDays(day, math.max(1, weeks) * 7);
}

/// The team's last home game among [events], for a new one to copy (#224):
/// the latest on the schedule, so with half a season in, it's the last one
/// added. Null when it has had none, or only canceled ones.
Event? lastHomeGameOf(Iterable<Event> events) {
  Event? last;
  for (final e in events) {
    if (e.type != EventType.game || e.homeAway != HomeAway.home) continue;
    if (e.isCanceled) continue;
    if (last == null || e.startAt.isAfter(last.startAt)) last = e;
  }
  return last;
}

/// Why an event can't be saved yet; the form marks that field.
enum DraftProblem {
  title,
  notes,
  website,
  location,
  opponent,
  date,

  /// The RSVP deadline isn't before the start.
  deadline,

  /// The RSVP deadline went along with the date to a time that's gone by
  /// ([EventDraft.deadlineMoved]).
  deadlinePassed,
  reminders,
  repeat,
}

/// The form's Repeat section (SCHED-3).
@freezed
abstract class RepeatRule with _$RepeatRule {
  const factory({
    @Default(RepeatFreq.weekly) RepeatFreq freq,
    @Default(1) int interval,
    @Default(<int>[]) List<int> byWeekday,

    /// Ends on a date ([untilDate]) or after [count] events.
    @Default(true) bool endsOnDate,
    String? untilDate,
    @Default(10) int count,
    @Default(<String>[]) List<String> skipDates,
  }) = _RepeatRule;

  const new _();

  /// A rule from a series' recurrence, for "This and following" edits.
  factory fromRecurrence(Recurrence r) => RepeatRule(
    freq: r.freq,
    interval: r.interval,
    byWeekday: r.byWeekday,
    endsOnDate: r.untilDate != null,
    untilDate: r.untilDate,
    count: r.count ?? 10,
    skipDates: r.skipDates,
  );
}

/// An event's fields without its dates (`eventSeries.template`, ARCH
/// §6.2): every occurrence gets these, on its own date.
@freezed
abstract class EventTemplate with _$EventTemplate {
  const factory({
    required EventType type,
    required String title,
    required String description,
    required bool allDay,
    required String timeZone,
    required bool rsvpEnabled,
    required List<int> reminderOffsets,
    required bool notifyTeam,
    required bool postToChat,
    EventLocation? location,

    /// The link as saved (#185), or null for none.
    String? website,

    /// 'HH:mm' in [timeZone]; null on all-day events.
    String? startTime,
    String? endTime,
    int? arriveMinutesBefore,
    String? opponent,
    HomeAway? homeAway,
  }) = _EventTemplate;
}

/// 'HH:mm' for [minutes] after midnight.
String hhmm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Whether [text] is over [max] characters as the rules count them (code
/// points).
bool tooLong(String text, int max) => text.trim().runes.length > max;

/// The reminders an event offers (SCHED-8): every choice for a timed one;
/// whole days for an all-day one, whose reminders go out at 6 PM in the
/// event's zone on the day they're before (the server does the same).
List<int> reminderChoicesFor({required bool allDay}) => [
  for (final o in reminderOffsetsMinutes)
    if (!allDay || o % 1440 == 0) o,
];

/// An all-day event's [offsets] as the whole days they go out, as the
/// server sends them: anything under a day (from the 1.0 app, an import,
/// or before it was all day) is the evening before.
List<int> allDayReminders(Iterable<int> offsets) {
  final days = {
    for (final o in offsets)
      if (o > 0) (o < 1440 ? 1 : (o + 1439) ~/ 1440) * 1440,
  };
  return [
    for (final o in reminderChoicesFor(allDay: true))
      if (days.contains(o)) o,
  ];
}
