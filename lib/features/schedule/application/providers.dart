import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zone_names.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/my_team.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/schedule/domain/assignment.dart';
import 'package:battleplan/features/schedule/domain/assignment_repository.dart';
import 'package:battleplan/features/schedule/domain/calendar_link.dart';
import 'package:battleplan/features/schedule/domain/device_location.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/domain/event_plan_repository.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/place_search_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/rsvp_repository.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.freezed.dart';
part 'providers.g.dart';

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
EventRepository eventRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
RsvpRepository rsvpRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
CalendarLinkRepository calendarLinkRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
PlaceSearchRepository placeSearchRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Roughly where the device is, for the place search (#164). Overridden
/// in app/providers.dart; nothing where it isn't.
@Riverpod(keepAlive: true)
DeviceLocation deviceLocation(Ref ref) => const NoDeviceLocation();

/// Where the place search looks near (#164): the device's rough location,
/// once someone allows it, kept while the app is open so every search
/// that follows has it. It's never saved, and goes nowhere but to Google
/// with a search.
@Riverpod(keepAlive: true)
class SearchNear extends _$SearchNear {
  @override
  Near? build() => null;

  /// Where the device is when that's already allowed, without asking
  /// anyone; what was found before when it can't be found now.
  Future<Near?> find() async {
    final at = await ref.read(deviceLocationProvider).where();
    if (at != null) state = at;
    return state;
  }

  /// Asks to use the device's location, with the system's own question.
  /// Null when it's turned down or can't be found.
  Future<Near?> ask() async {
    final at = await ref.read(deviceLocationProvider).ask();
    if (at != null) state = at;
    return at;
  }
}

/// How long until a pinned place's address is asked for again after it
/// couldn't be (#165): no connection, or the day's lookups used up.
const placeAddressRetry = Duration(minutes: 5);

/// The address Google has for the place [placeId] (#165): asked once,
/// the first time an event pinned there is shown with no address of its
/// own, and kept in memory while the app is open, so a schedule of twenty
/// practices at one field costs one lookup. It's never saved (Google's
/// terms, D99), so it's asked again the next time the app opens. Null
/// while it's asked, when Google has no address for the place, and when
/// it can't be asked just now, which is tried again after
/// [placeAddressRetry]: the event then shows as it does with no address.
@Riverpod(keepAlive: true)
Future<PlaceAddress?> placeAddress(Ref ref, String placeId) async {
  try {
    return await ref.watch(placeSearchRepositoryProvider).addressOf(placeId);
  } on AppFailure {
    final again = Timer(placeAddressRetry, ref.invalidateSelf);
    ref.onDispose(again.cancel);
    return null;
  }
}

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
AssignmentRepository assignmentRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// An event's tasks (snacks, drinks, scorekeeper...), live (SCHED-15).
@riverpod
Stream<List<Assignment>> eventAssignments(
  Ref ref,
  GroupId groupId,
  EventId eventId,
) => ref.watch(assignmentRepositoryProvider).watchForEvent(groupId, eventId);

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
EventPlanRepository eventPlanRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// An event's coaches' plan, live; null while it has none (SCHED-17). Only
/// for someone who sees plans ([canSeePlan]): the rules refuse anyone else.
@riverpod
Stream<EventPlan?> eventPlan(Ref ref, EventId eventId) =>
    ref.watch(eventPlanRepositoryProvider).watch(eventId);

/// A plan another one can be copied from, and its event.
typedef PlanToCopy = ({Event event, EventPlan plan});

/// The team's other practices, or games, that have a plan, the latest
/// first, for Copy from another practice (SCHED-17). Goes through the
/// plans changed last ([recentPlansMax]); one whose event is gone, or can't
/// be read, is left out, and it fails when that leaves nothing because of
/// the ones that couldn't be read, rather than saying there are none.
@riverpod
Future<List<PlanToCopy>> plansToCopy(
  Ref ref,
  GroupId groupId,
  EventId eventId,
  PlanKind kind,
) async {
  final events = ref.watch(eventRepositoryProvider);
  final plans = await ref.watch(eventPlanRepositoryProvider).recent(groupId);
  Object? unread;
  Future<PlanToCopy?> read(EventPlan plan) async {
    try {
      final event = await events
          .watchEvent(plan.eventId)
          .first
          .timeout(const Duration(seconds: 10));
      return event == null ? null : (event: event, plan: plan);
    } on Object catch (e) {
      unread = e;
      return null;
    }
  }

  final found = await Future.wait([
    for (final plan in plans)
      if (plan.eventId != eventId && plan.hasAny(kind)) read(plan),
  ]);
  final list = [
    for (final p in found)
      if (p != null && PlanKind.of(p.event.type) == kind) p,
  ]..sort((a, b) => b.event.startAt.compareTo(a.event.startAt));
  if (list.isEmpty && unread != null) {
    throw Offline('plansToCopy: $unread');
  }
  return list;
}

/// The signed-in person's calendar links, live (SCHED-11).
@riverpod
Stream<List<CalendarLink>> myCalendarLinks(Ref ref) {
  final uid = ref.watch(authUserProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(calendarLinkRepositoryProvider).watchMine(UserId(uid));
}

/// This device's time zone, which Automatic follows (SET-7). Asked again
/// on each return to the app and each minute while it's open, so a trip
/// shows whether the app was in the background or on screen.
@Riverpod(keepAlive: true)
Future<String> deviceTimeZone(Ref ref) async {
  final zones = ref.watch(timeZonesProvider);
  String? seen;
  Future<void> check() async {
    final zone = await zones.deviceTimeZone();
    if (ref.mounted && seen != null && zone != seen) ref.invalidateSelf();
  }

  final lifecycle = AppLifecycleListener(onResume: () => unawaited(check()));
  final timer = Timer.periodic(
    const Duration(minutes: 1),
    (_) => unawaited(check()),
  );
  ref.onDispose(() {
    lifecycle.dispose();
    timer.cancel();
  });
  final zone = seen = await zones.deviceTimeZone();
  return ZonedTime.isKnown(zone) ? zone : zoneLikeDevice(DateTime.now());
}

/// A zone with this device's offset every day of the coming year, for a
/// device zone the database doesn't know ("Etc/Unknown"), so times still
/// show in the device's time and not in UTC. US and Canadian zones come
/// first. [offsetAt] is the device's offset at an instant.
String zoneLikeDevice(
  DateTime now, {
  Duration Function(DateTime instant) offsetAt = _deviceOffsetAt,
}) {
  final days = [for (var d = 0; d <= 365; d++) now.add(Duration(days: d))];
  return TimeZoneNames.ordered(ZonedTime.names, at: now).firstWhere(
    (zone) => days.every((t) => ZonedTime.offsetAt(zone, t) == offsetAt(t)),
    orElse: () => 'Etc/UTC',
  );
}

Duration _deviceOffsetAt(DateTime instant) => instant.toLocal().timeZoneOffset;

/// The viewer's time zone: every time shows in it (SCHED-9). The one they
/// picked under Profile → Time zone (SET-7), which stays put as they
/// travel, or this device's (Automatic, and until the profile arrives).
@Riverpod(keepAlive: true)
Future<String> viewerTimeZone(Ref ref) async {
  final picked = ref.watch(myProfileProvider.select((p) => p.value?.timeZone));
  if (picked != null && ZonedTime.isKnown(picked)) return picked;
  return await ref.watch(deviceTimeZoneProvider.future);
}

/// The instant today began in [zone]: Upcoming starts here, Past ends here.
DateTime startOfDay(String zone, DateTime now) {
  final wall = ZonedTime.wallClock(zone, now);
  return ZonedTime.instantOf(zone, wall, 0);
}

/// The time now, for what goes by the time of day (when today began, which
/// events are over): read again each minute and on each return to the app,
/// so a screen left open, like Teams overnight, catches up.
@riverpod
DateTime minuteClock(Ref ref) {
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(() {
    lifecycle.dispose();
    timer.cancel();
  });
  return DateTime.now();
}

/// The instant today began for the viewer ([startOfDay]), which moves at
/// midnight; null until their time zone is known.
@riverpod
DateTime? viewerToday(Ref ref) {
  final zone = ref.watch(viewerTimeZoneProvider).value;
  if (zone == null) return null;
  return startOfDay(zone, ref.watch(minuteClockProvider));
}

/// The day [e] starts on in [zone], as a date-only value; all-day
/// events use their own date, which never shifts (SCHED-9).
DateTime dayOf(Event e, String zone) {
  if (e.allDay && e.startDate != null) return parseDateKey(e.startDate!);
  final w = ZonedTime.wallClock(zone, e.startAt);
  return DateTime.utc(w.year, w.month, w.day);
}

/// One event, live (SCHED-4). Null once it's deleted.
@riverpod
Stream<Event?> event(Ref ref, EventId id) =>
    ref.watch(eventRepositoryProvider).watchEvent(id);

/// Whether the team has any event at all, upcoming or past, live: the setup
/// card's last step (TEAM-1, #3). One event read, the oldest.
@riverpod
Stream<bool> teamHasEvents(Ref ref, GroupId groupId) => ref
    .watch(eventRepositoryProvider)
    .watchUpcoming(groupId, DateTime.utc(1970), limit: 1)
    .map((page) => page.events.isNotEmpty);

/// A series' next event from now on, live, for its chat card once the
/// card's own event is gone (CHAT-11). Null when none is left.
@riverpod
Stream<Event?> nextSeriesEvent(Ref ref, GroupId groupId, String seriesId) => ref
    .watch(eventRepositoryProvider)
    .watchNextInSeries(groupId, seriesId, DateTime.now());

/// A repeating series, live, for "Repeats weekly…" (SCHED-4).
@riverpod
Stream<EventSeries?> eventSeries(Ref ref, String seriesId) =>
    ref.watch(eventRepositoryProvider).watchSeries(seriesId);

/// Everyone's answers on an event, live (SCHED-4).
@riverpod
Stream<List<Rsvp>> eventRsvps(Ref ref, GroupId groupId, EventId eventId) =>
    ref.watch(rsvpRepositoryProvider).watchForEvent(groupId, eventId);

/// In a basic group with read-only members (TEAM-18): how many can answer
/// an event (`total`), and how many of them haven't (`open`), as the
/// event's page has it. A read-only member counts only with an answer, from
/// before or set by an admin, which the event's own counts can't tell apart,
/// so this reads the answers and the members. Null everywhere else, where
/// those counts and the group's member count say it with nothing more to
/// read, and until both are here.
@riverpod
({int open, int total})? groupAnswering(
  Ref ref,
  GroupId groupId,
  EventId eventId,
) {
  final needed = ref.watch(
    groupProvider(
      groupId,
    ).select((g) => (g.value?.isGroup ?? false) && g.value!.readOnlyCount > 0),
  );
  if (!needed) return null;
  final rsvps = ref.watch(eventRsvpsProvider(groupId, eventId)).value;
  final roster = ref.watch(rosterProvider(groupId)).value;
  if (rsvps == null || roster == null) return null;
  final all = unansweredOf(rsvps, roster, const [], isTeam: false);
  return (open: all.open, total: all.total);
}

/// The people the signed-in person answers for (PLAYER-6): on a team, the
/// players they're linked to, as the player or a guardian, and themselves
/// when they coach it and its coaches RSVP too (#199); in a basic group
/// (TEAM-14), only themselves ([participantsFor]).
@riverpod
List<Participant> myParticipants(Ref ref, GroupId groupId) {
  final me = ref.watch(myMembershipProvider(groupId));
  if (me == null) return const [];
  if (ref.watch(groupProvider(groupId).select((g) => g.value?.isGroup)) ??
      false) {
    return participantsFor(me: me, isTeam: false);
  }
  final players = ref.watch(playersProvider(groupId));
  final links = ref.watch(guardianLinksProvider(groupId));
  return participantsFor(
    me: me,
    isTeam: true,
    players: players.value ?? const [],
    links: links.value ?? const [],
    // A coach's own row waits for the players and links: one who is a
    // player answers on that row, and mustn't be offered both for a moment.
    coachesRsvp:
        !players.isLoading &&
        !links.isLoading &&
        (ref.watch(
              groupProvider(groupId).select((g) => g.value?.asksCoaches),
            ) ??
            false),
  );
}

/// Whether [myParticipants] is final for [groupId]: the team's players
/// and my links to them have arrived (or failed). A basic group needs
/// neither. Lets a card wait for its RSVP rows rather than grow them.
@riverpod
bool myParticipantsReady(Ref ref, GroupId groupId) {
  final group = ref.watch(settledGroupProvider(groupId)).value;
  if (group == null) return false;
  if (group.isGroup) return true;
  return !ref.watch(playersProvider(groupId)).isLoading &&
      !ref.watch(guardianLinksProvider(groupId)).isLoading;
}

/// My answers (and my players') on a team's events starting in
/// [from, until), by event ID then participant ID (ARCH §6.2 "My RSVPs").
@riverpod
Stream<Map<String, Map<String, Rsvp>>> myRsvps(
  Ref ref,
  GroupId groupId, {
  DateTime? from,
  DateTime? until,
}) {
  final ids = [
    for (final p in ref.watch(myParticipantsProvider(groupId))) p.id,
  ];
  // A coach's own answers count from when the team turned Coaches RSVP too
  // on (#199): what they answered before RSVPs were players only stays
  // hidden ([countedAnswers]). Only that part of the team is watched, so a
  // chat message doesn't read the answers again.
  final team = ref.watch(
    groupProvider(groupId).select(
      (g) => switch (g.value) {
        final g? => (
          isTeam: g.hasPlayers,
          coachesRsvp: g.coachesRsvp,
          since: g.coachesRsvpSince,
        ),
        null => null,
      },
    ),
  );
  return ref
      .watch(rsvpRepositoryProvider)
      .watchMine(groupId, ids, from: from, until: until)
      .map((list) {
        final byEvent = <String, Map<String, Rsvp>>{};
        final counted = team == null
            ? list
            : countedAnswers(
                list,
                isTeam: team.isTeam,
                coachesRsvp: team.coachesRsvp,
                since: team.since,
              );
        for (final r in counted) {
          (byEvent[r.eventId.value] ??= {})[r.participantId] = r;
        }
        return byEvent;
      });
}

/// The coaches who answer for themselves on [groupId]'s events (#199), by
/// uid ([answersAsCoach]): nobody unless it's a team that turned Coaches
/// RSVP too on, and then the roster is read only where this is watched.
@riverpod
Set<String> coachesWhoAnswer(Ref ref, GroupId groupId) {
  final asks =
      ref.watch(groupProvider(groupId).select((g) => g.value?.asksCoaches)) ??
      false;
  if (!asks) return const {};
  final players = ref.watch(playersProvider(groupId)).value ?? const [];
  final links = ref.watch(guardianLinksProvider(groupId)).value ?? const [];
  final roster = ref.watch(rosterProvider(groupId)).value ?? const [];
  return {
    for (final m in roster)
      if (answersAsCoach(m, coachesRsvp: true, players: players, links: links))
        m.uid.value,
  };
}

/// What decides which of [groupId]'s notes show ([countedNotes]): whether
/// it's a team, its coaches who answer for themselves, and since when.
/// Null until the team is in.
({bool isTeam, Set<String> coaches, DateTime? since})? _noteRule(
  Ref ref,
  GroupId groupId,
) {
  final team = ref.watch(
    groupProvider(groupId).select(
      (g) => switch (g.value) {
        final g? => (isTeam: g.hasPlayers, since: g.coachesRsvpSince),
        null => null,
      },
    ),
  );
  if (team == null) return null;
  return (
    isTeam: team.isTeam,
    coaches: ref.watch(coachesWhoAnswerProvider(groupId)),
    since: team.since,
  );
}

/// Whether I read every note on [groupId]'s answers (#198), as the rules
/// say: its admins and coaches (TEAM-3; the owner is an admin), and super
/// admins. Everyone else reads only their own and their players'.
@riverpod
bool readsAllRsvpNotes(Ref ref, GroupId groupId) {
  if (ref.watch(authUserProvider).value?.isSuperAdmin ?? false) return true;
  final me = ref.watch(myMembershipProvider(groupId));
  return me != null && (me.isAdmin || me.isCoach);
}

/// Whose notes I read on [groupId] when not all of them (#198): me, for my
/// own answers, and the people I answer for. Null when I read every one.
List<String>? _myNoteIds(Ref ref, GroupId groupId) {
  if (ref.watch(readsAllRsvpNotesProvider(groupId))) return null;
  final uid = ref.watch(authUserProvider).value?.uid;
  return {
    ?uid,
    for (final p in ref.watch(myParticipantsProvider(groupId))) p.id,
  }.toList();
}

/// The notes I may read on an event's answers, live, by participant ID
/// (#198, SCHED-4): every one for the team's admins and coaches, else my
/// own and my players'. Only the ones on answers that count
/// ([countedNotes]).
@riverpod
Stream<Map<String, RsvpNote>> eventRsvpNotes(
  Ref ref,
  GroupId groupId,
  EventId eventId,
) {
  final rule = _noteRule(ref, groupId);
  return ref
      .watch(rsvpRepositoryProvider)
      .watchNotesForEvent(
        groupId,
        eventId,
        participantIds: _myNoteIds(ref, groupId),
      )
      .map(
        (list) => {
          for (final n
              in rule == null
                  ? list
                  : countedNotes(
                      list,
                      isTeam: rule.isTeam,
                      coaches: rule.coaches,
                      since: rule.since,
                    ))
            n.participantId: n,
        },
      );
}

/// How many notes I may read on each of a team's events starting in
/// [from, until), by event ID, for the schedule's cards (#198): the ones
/// the event's page shows ([countedNotes]).
@riverpod
Stream<Map<String, int>> rsvpNoteCounts(
  Ref ref,
  GroupId groupId, {
  DateTime? from,
  DateTime? until,
}) {
  final rule = _noteRule(ref, groupId);
  return ref
      .watch(rsvpRepositoryProvider)
      .watchNotes(
        groupId,
        participantIds: _myNoteIds(ref, groupId),
        from: from,
        until: until,
      )
      .map((list) {
        final counts = <String, int>{};
        final counted = rule == null
            ? list
            : countedNotes(
                list,
                isTeam: rule.isTeam,
                coaches: rule.coaches,
                since: rule.since,
              );
        for (final n in counted) {
          if (n.note.isEmpty) continue;
          counts[n.eventId.value] = (counts[n.eventId.value] ?? 0) + 1;
        }
        return counts;
      });
}

/// Whether [e] belongs in Upcoming for a viewer in [zone] at [now]: timed
/// events from the start of today; all-day events through their last day,
/// by their own dates, which never shift (SCHED-9). The rest is Past.
bool isUpcoming(Event e, String zone, DateTime now) {
  if (e.allDay && e.startDate != null) {
    final today = dateKey(ZonedTime.wallClock(zone, now));
    return (e.endDate ?? e.startDate!).compareTo(today) >= 0;
  }
  return !e.startAt.isBefore(startOfDay(zone, now));
}

/// Schedule order (SCHED-1): by day in [zone], all-day events by their own
/// dates, all-day ones first within a day, then by start. [past] reverses
/// it, newest first.
int compareEvents(Event a, Event b, String zone, {bool past = false}) {
  var c = dayOf(a, zone).compareTo(dayOf(b, zone));
  if (c == 0 && a.allDay != b.allDay) c = a.allDay ? -1 : 1;
  if (c == 0) c = a.startAt.compareTo(b.startAt);
  return past ? -c : c;
}

/// A schedule list (Upcoming or Past, SCHED-1).
@freezed
abstract class EventListState with _$EventListState {
  const factory({
    /// Upcoming: soonest first. Past: newest first.
    @Default(<Event>[]) List<Event> events,
    @Default(true) bool loading,
    @Default(false) bool loadingMore,

    /// True once there's nothing more to load.
    @Default(false) bool reachedEnd,

    /// The live list stopped (#40): "Couldn't load" with Try again while
    /// nothing shows, else the events kept under "Couldn't refresh." Gone
    /// with the next answer.
    @Default(false) bool failed,

    /// Load more failed: the end of the list says so, with Try again.
    @Default(false) bool moreFailed,
  }) = _EventListState;
}

/// One team's Upcoming (from the start of today) or Past (before it, newest
/// first): the first [limit] live (50, or fewer for Your schedule on Teams,
/// [yourScheduleLive]), then pages of 50 (ARCH §5.3). All-day events go by
/// their dates instead (see [isUpcoming]). It starts over when the day
/// changes ([viewerToday]).
@riverpod
class TeamEvents extends _$TeamEvents {
  final Map<String, Event> _known = {};

  /// All-day events from the other side of the start of today that belong
  /// here, live: in Upcoming, ones still running or dated today or later
  /// that start before it (a tournament since Saturday, or a day dated in
  /// a zone further east); in Past, ones already over that start after it
  /// (dated in a zone far to the west).
  Map<String, Event> _edge = {};
  Set<String> _liveIds = {};
  PageCursor? _liveCursor;
  PageCursor? _moreCursor;
  bool _loadedMore = false;

  /// The last event of the latest page loaded.
  Event? _tail;

  /// True once the live page has answered. Until then the list is still
  /// loading, whatever the edge found: a cached edge ahead of the page
  /// would otherwise show an empty Upcoming for a moment.
  bool _loaded = false;
  String _zone = 'UTC';
  DateTime _now = DateTime.now();

  @override
  EventListState build(GroupId groupId, {required bool past, int limit = 50}) {
    final zone = ref.watch(viewerTimeZoneProvider).value;
    final today = ref.watch(viewerTodayProvider);
    if (zone == null || today == null) return const EventListState();
    _zone = zone;
    // The day the queries start from, so the two never disagree.
    _now = today;
    _loaded = false;
    final repo = ref.watch(eventRepositoryProvider);
    final stream = past
        ? repo.watchPast(groupId, today, limit: limit)
        : repo.watchUpcoming(groupId, today, limit: limit);
    final edge = past
        // Zones are at most 26 hours apart.
        ? repo.watchRange(groupId, today, today.add(const Duration(days: 2)))
        : repo.watchPast(groupId, today, limit: limit).map((p) => p.events);
    final sub = stream.listen(
      (page) {
        _loaded = true;
        final ids = {for (final e in page.events) e.id.value};
        final gone = _liveIds.difference(ids);
        _liveIds = ids;
        for (final e in page.events) {
          _known[e.id.value] = e;
        }
        _liveCursor = page.next;
        if (_loadedMore) {
          // Deleted and moved events leave the live page, but so do ones
          // that slid past its end as others arrived; ask which.
          if (gone.isNotEmpty) unawaited(_recheck(gone));
        } else {
          gone.forEach(_known.remove);
        }
        _publish(
          reachedEnd: _loadedMore ? _moreCursor == null : page.next == null,
          failed: false,
        );
      },
      // Said, not shown as an empty list nobody can tell from "Nothing
      // coming up" (#40).
      onError: (Object _) {
        _loaded = true;
        _publish(failed: true);
      },
    );
    final edgeSub = edge.listen((events) {
      _edge = {for (final e in events) e.id.value: e};
      if (_loaded) _publish();
    }, onError: (Object _) {});
    ref.onDispose(() {
      unawaited(sub.cancel());
      unawaited(edgeSub.cancel());
    });
    return const EventListState();
  }

  bool _belongs(Event e) =>
      e.groupId == groupId && isUpcoming(e, _zone, _now) != past;

  int _compare(Event a, Event b) => compareEvents(a, b, _zone, past: past);

  /// Keeps the events that left the live page only if they still exist,
  /// still belong here, and fall within what's loaded.
  Future<void> _recheck(Set<String> ids) async {
    final repo = ref.read(eventRepositoryProvider);
    for (final id in ids) {
      Event? now;
      try {
        now = await repo.watchEvent(EventId(id)).first;
      } on Object {
        continue;
      }
      if (!ref.mounted) return;
      if (_liveIds.contains(id)) continue;
      final tail = _tail;
      final keep =
          now != null &&
          _belongs(now) &&
          (_moreCursor == null || tail == null || _compare(now, tail) <= 0);
      if (keep) {
        _known[id] = now;
      } else {
        _known.remove(id);
      }
    }
    _publish();
  }

  void _publish({bool? loadingMore, bool? reachedEnd, bool? failed}) {
    final all = {..._known, ..._edge};
    final sorted = [
      for (final e in all.values)
        if (_belongs(e)) e,
    ]..sort(_compare);
    state = state.copyWith(
      events: sorted,
      loading: false,
      loadingMore: loadingMore ?? state.loadingMore,
      reachedEnd: reachedEnd ?? state.reachedEnd,
      failed: failed ?? state.failed,
    );
  }

  /// Loads the next 50.
  Future<void> loadMore() async {
    if (state.loadingMore || state.reachedEnd || state.loading) return;
    final cursor = _loadedMore ? _moreCursor : _liveCursor;
    if (cursor == null) {
      state = state.copyWith(reachedEnd: true);
      return;
    }
    state = state.copyWith(loadingMore: true, moreFailed: false);
    try {
      final page = await ref
          .read(eventRepositoryProvider)
          .loadMore(groupId, cursor, past: past);
      for (final e in page.events) {
        _known.putIfAbsent(e.id.value, () => e);
      }
      _loadedMore = true;
      _moreCursor = page.next;
      if (page.events.isNotEmpty) _tail = page.events.last;
      _publish(loadingMore: false, reachedEnd: page.next == null);
    } on Object {
      // The end of the list says so, with Try again (#40).
      state = state.copyWith(loadingMore: false, moreFailed: true);
    }
  }
}

/// Every team I'm on, archived ones too: a calendar link's All my teams
/// is offered with more than one (SCHED-11).
@riverpod
List<Group> scheduleTeams(Ref ref) => [
  for (final t in ref.watch(myTeamsProvider).value ?? const <MyTeam>[]) t.group,
];

/// How many events Your schedule shows on Teams (SCHED-2), so Join and
/// Create stay within reach under them.
const yourScheduleShown = 5;

/// How many events of each team Teams listens to for them, each way (ARCH
/// §10.2): enough for the next [yourScheduleShown] with some already over
/// today, and for an all-day tournament still running after a few of its
/// games. Teams is the app's home, so not a schedule's 50.
const yourScheduleLive = 10;

/// The teams and groups Your schedule covers (SCHED-2): the active ones
/// I'm on. An archived team's events stay on its own schedule.
@riverpod
List<Group> yourScheduleTeams(Ref ref) => [
  for (final g in ref.watch(scheduleTeamsProvider))
    if (!g.isArchived) g,
];

/// Your schedule (SCHED-2): the Upcoming or Past of every team in
/// [yourScheduleTeams] merged, one query per team, each listening to its
/// first [limit]. The merged list stops where the team with the least
/// loaded runs out, so loading more never fills in a gap above what's
/// shown.
@riverpod
EventListState yourScheduleEvents(
  Ref ref, {
  required bool past,
  int limit = 50,
}) {
  final teams = ref.watch(yourScheduleTeamsProvider);
  final lists = [
    for (final g in teams)
      ref.watch(teamEventsProvider(g.id, past: past, limit: limit)),
  ];
  if (lists.isEmpty) {
    // No team: nothing to load, and nothing more to.
    final loading = ref.watch(myTeamsProvider).isLoading;
    return EventListState(loading: loading, reachedEnd: !loading);
  }
  final zone = ref.watch(viewerTimeZoneProvider).value;
  if (zone == null) return const EventListState();
  int compare(Event a, Event b) => compareEvents(a, b, zone, past: past);
  final all = [for (final l in lists) ...l.events]..sort(compare);
  Event? cut;
  for (final l in lists) {
    if (l.reachedEnd || l.events.isEmpty) continue;
    final last = l.events.last;
    if (cut == null || compare(last, cut) < 0) cut = last;
  }
  return EventListState(
    events: cut == null
        ? all
        : [
            for (final e in all)
              if (compare(e, cut) <= 0) e,
          ],
    loading: lists.any((l) => l.loading),
    loadingMore: lists.any((l) => l.loadingMore),
    reachedEnd: lists.every((l) => l.reachedEnd),
    failed: lists.any((l) => l.failed),
    moreFailed: lists.any((l) => l.moreFailed),
  );
}

/// What the calendar reads for [month] (any day in it, date-only): every
/// cell of its grid, which shows days of the months either side whatever
/// the first day of the week, and a day more each way, since all-day
/// events are dated in their own zone (SCHED-1).
({DateTime from, DateTime until, String firstDay}) calendarWindow(
  String zone,
  DateTime month,
) {
  final first = DateTime.utc(month.year, month.month);
  final next = DateTime.utc(month.year, month.month + 1);
  final firstDay = addDays(first, -7);
  return (
    from: ZonedTime.instantOf(zone, firstDay, 0),
    until: ZonedTime.instantOf(zone, addDays(next, 8), 0),
    firstDay: dateKey(firstDay),
  );
}

/// A team's events starting in [from, until), live.
@riverpod
Stream<List<Event>> eventsInRange(
  Ref ref,
  GroupId groupId,
  DateTime from,
  DateTime until,
) => ref.watch(eventRepositoryProvider).watchRange(groupId, from, until);

/// Every event of a team starting in [from, until), read once (PLAYER-11).
@riverpod
Future<List<Event>> eventsBetween(
  Ref ref,
  GroupId groupId,
  DateTime from,
  DateTime until,
) => ref.watch(eventRepositoryProvider).eventsBetween(groupId, from, until);

/// A team's (or group's) next 100 events and its latest 100, read once when
/// the event form opens, for what it can offer from them: [pastPlaces] and
/// [lastHomeGame].
@riverpod
Future<List<Event>> eventsForForm(Ref ref, GroupId groupId) async {
  final repo = ref.watch(eventRepositoryProvider);
  final now = ref.watch(clockProvider)();
  final pages = await Future.wait([
    repo.watchUpcoming(groupId, now, limit: Limits.queryLimitMax).first,
    repo.watchPast(groupId, now, limit: Limits.queryLimitMax).first,
  ]);
  return [for (final page in pages) ...page.events];
}

/// The places a team's (or group's) events have been at, for the event
/// form's Place box (#139), from [eventsForForm] ([placesOf]). Empty while
/// it loads, and if it can't be read: the box is still there to type in.
@riverpod
Future<List<EventLocation>> pastPlaces(Ref ref, GroupId groupId) async =>
    placesOf(await ref.watch(eventsForFormProvider(groupId).future));

/// The home game a new one can copy (#224), from [eventsForForm]
/// ([lastHomeGameOf]).
@riverpod
Future<Event?> lastHomeGame(Ref ref, GroupId groupId) async =>
    lastHomeGameOf(await ref.watch(eventsForFormProvider(groupId).future));

/// A team's latest 50 events starting before [before], live.
@riverpod
Stream<List<Event>> eventsBefore(Ref ref, GroupId groupId, DateTime before) =>
    ref
        .watch(eventRepositoryProvider)
        .watchPast(groupId, before)
        .map((p) => p.events);

/// A month of one team's events for the calendar (SCHED-1), for every cell
/// of its grid (see [calendarWindow]), with the all-day events that began
/// before and run into it, such as a tournament from the last days of the
/// month before.
@riverpod
AsyncValue<List<Event>> monthEvents(Ref ref, GroupId groupId, DateTime month) {
  final zone = ref.watch(viewerTimeZoneProvider).value;
  if (zone == null) return const AsyncLoading();
  final w = calendarWindow(zone, month);
  final inRange = ref.watch(eventsInRangeProvider(groupId, w.from, w.until));
  final before = ref.watch(eventsBeforeProvider(groupId, w.from));
  if (inRange.hasError) {
    return AsyncError(inRange.error!, inRange.stackTrace ?? StackTrace.current);
  }
  // The days before it failing is a failed month too, not one that never
  // finishes loading (#40).
  if (before.hasError && !before.hasValue) {
    return AsyncError(before.error!, before.stackTrace ?? StackTrace.current);
  }
  if (!inRange.hasValue || !before.hasValue) return const AsyncLoading();
  return AsyncData(
    [
      for (final e in before.value!)
        if (e.allDay &&
            e.startDate != null &&
            (e.endDate ?? e.startDate!).compareTo(w.firstDay) >= 0)
          e,
      ...inRange.value!,
    ]..sort((a, b) => a.startAt.compareTo(b.startAt)),
  );
}

/// A month of Your schedule for its calendar (SCHED-2): every team's in
/// [yourScheduleTeams].
@riverpod
AsyncValue<List<Event>> yourScheduleMonthEvents(Ref ref, DateTime month) {
  final teams = ref.watch(yourScheduleTeamsProvider);
  final months = [
    for (final g in teams) ref.watch(monthEventsProvider(g.id, month)),
  ];
  // One team's month failing fails the whole, rather than loading forever
  // (#40).
  for (final m in months) {
    if (m.hasError && !m.hasValue) {
      return AsyncError(m.error!, m.stackTrace ?? StackTrace.current);
    }
  }
  if (months.any((m) => !m.hasValue)) return const AsyncLoading();
  return AsyncData(
    [for (final m in months) ...m.value!]
      ..sort((a, b) => a.startAt.compareTo(b.startAt)),
  );
}

/// The schedule's type filter (SCHED-2), kept while the app runs and
/// shared by every team's schedule and Your schedule's page.
@freezed
abstract class ScheduleOptions with _$ScheduleOptions {
  const factory({
    /// Empty shows everything.
    @Default(<EventFilter>{}) Set<EventFilter> filters,
  }) = _ScheduleOptions;

  const new _();

  bool shows(Event e) =>
      filters.isEmpty || filters.contains(EventFilter.of(e.type));
}

/// The schedule's type filter (SCHED-2), set from the filter sheet.
@Riverpod(keepAlive: true)
class ScheduleView extends _$ScheduleView {
  @override
  ScheduleOptions build() {
    ref.watch(authUserProvider.select((a) => a.value?.uid));
    return const ScheduleOptions();
  }

  void toggleFilter(EventFilter f) => state = state.copyWith(
    filters: state.filters.contains(f)
        ? ({...state.filters}..remove(f))
        : {...state.filters, f},
  );
}

/// The day picked on a team's Calendar, or on Your schedule's with no
/// [groupId] (SCHED-1): what its Add button and the + beside it open New
/// event on (#221). Null while Calendar is on today, when the + goes by
/// the clock as it does everywhere else (#17), and once Calendar isn't
/// showing, since the pick goes away with the view.
@riverpod
class CalendarDay extends _$CalendarDay {
  @override
  DateTime? build(GroupId? groupId) => null;

  // ignore: use_setters_to_change_properties, Riverpod notifiers expose methods.
  void pick(DateTime? day) => state = day;
}

/// A link to an event in the web app, for Share (SCHED-4).
@riverpod
Uri eventLink(Ref ref, GroupId groupId, EventId eventId) => ref
    .watch(linkServiceProvider)
    .app('/g/${groupId.value}/schedule/e/${eventId.value}');
