import 'package:battleplan/core/bad_records.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/domain/message.dart' show PageCursor;
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/domain/website.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Events and series in Firestore (ARCH §6.2). One-off events are written
/// directly under the rules (counts start at 0, the server keeps them);
/// series go through the `saveEventSeries` callable.
class FirestoreEventRepository implements EventRepository {
  new(this._db, this._functions, {BadRecords? badRecords})
    : _bad = badRecords ?? BadRecords();

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// Leaves out an event or series that can't be read, and says so (#40).
  final BadRecords _bad;

  /// [d] as an event, or null, told, when it can't be read.
  Event? _event(DocumentSnapshot<Map<String, dynamic>> d) =>
      _bad.read('event', d.id, () => eventFromFirestore(d.id, d.data()!));

  CollectionReference<Map<String, dynamic>> get _events =>
      _db.collection(Collections.events);

  Query<Map<String, dynamic>> _team(GroupId groupId) =>
      _events.where('groupId', isEqualTo: groupId.value);

  // The cursor is the last record read, good or not, so a bad one at the
  // end of a page never stops Load more.
  EventPage _page(QuerySnapshot<Map<String, dynamic>> q, int limit) => (
    events: [for (final d in q.docs) ?_event(d)],
    next: q.docs.length < limit ? null : PageCursor(q.docs.last),
  );

  @override
  Stream<EventPage> watchUpcoming(
    GroupId groupId,
    DateTime from, {
    int limit = 50,
  }) =>
      _team(groupId)
          .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
          .orderBy('startAt')
          .limit(limit)
          .snapshots()
          .map((q) => _page(q, limit));

  @override
  Stream<EventPage> watchPast(
    GroupId groupId,
    DateTime before, {
    int limit = 50,
  }) =>
      _team(groupId)
          .where('startAt', isLessThan: Timestamp.fromDate(before))
          .orderBy('startAt', descending: true)
          .limit(limit)
          .snapshots()
          .map((q) => _page(q, limit));

  @override
  Future<EventPage> loadMore(
    GroupId groupId,
    PageCursor cursor, {
    required bool past,
    int limit = 50,
  }) async {
    final last = cursor.handle as DocumentSnapshot<Object?>;
    final q = await _team(groupId)
        .orderBy('startAt', descending: past)
        .startAfterDocument(last)
        .limit(limit)
        .get();
    return _page(q, limit);
  }

  @override
  Stream<List<Event>> watchRange(
    GroupId groupId,
    DateTime from,
    DateTime until,
  ) =>
      _team(groupId)
          .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
          .where('startAt', isLessThan: Timestamp.fromDate(until))
          .orderBy('startAt')
          .limit(Limits.queryLimitMax)
          .snapshots()
          .map((q) => [for (final d in q.docs) ?_event(d)]);

  @override
  Future<List<Event>> eventsBetween(
    GroupId groupId,
    DateTime from,
    DateTime until,
  ) async {
    final q = _team(groupId)
        .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
        .where('startAt', isLessThan: Timestamp.fromDate(until))
        .orderBy('startAt');
    final out = <Event>[];
    DocumentSnapshot<Object?>? last;
    try {
      for (;;) {
        final page = await (last == null ? q : q.startAfterDocument(last))
            .limit(Limits.queryLimitMax)
            .get();
        out.addAll([for (final d in page.docs) ?_event(d)]);
        if (page.docs.length < Limits.queryLimitMax) return out;
        last = page.docs.last;
      }
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Stream<Event?> watchEvent(EventId id) => _events
      .doc(id.value)
      // With metadata: once the phone has seen that an event is gone, the
      // server saying so again changes nothing but isFromCache, and without
      // it the page of one opened a second time loaded for good (#236).
      .snapshots(includeMetadataChanges: true)
      // Offline, an event that was never cached reads as missing; wait for
      // the server rather than call it deleted.
      .where((d) => d.exists || !d.metadata.isFromCache)
      // One that can't be read errors, so its page says so (#40).
      .map(
        (d) => d.exists
            ? _bad.readOne(
                'event',
                d.id,
                () => eventFromFirestore(d.id, d.data()!),
              )
            : null,
      )
      // Not the same event again when only its metadata changed.
      .distinct();

  @override
  Stream<Event?> watchNextInSeries(
    GroupId groupId,
    String seriesId,
    DateTime from,
  ) =>
      _team(groupId)
          .where('seriesId', isEqualTo: seriesId)
          .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
          .orderBy('startAt')
          .limit(1)
          .snapshots()
          .map((q) => q.docs.isEmpty ? null : _event(q.docs.first));

  @override
  Stream<EventSeries?> watchSeries(String seriesId) => _db
      .collection(Collections.eventSeries)
      .doc(seriesId)
      .snapshots()
      .map(
        (d) => d.exists
            ? _bad.readOne(
                'series',
                d.id,
                () => seriesFromFirestore(d.id, d.data()!),
              )
            : null,
      );

  /// The fields the form sets, as the rules expect them (ARCH §6.2).
  Map<String, Object?> _fields(EventDraft draft) {
    final t = draft.template;
    return {
      'type': t.type.value,
      'title': t.title,
      'description': t.description,
      'location': locationToFirestore(t.location),
      'allDay': t.allDay,
      'startAt': Timestamp.fromDate(draft.startAt!),
      'endAt': Timestamp.fromDate(draft.endAt!),
      'startDate': draft.allDay ? dateKey(draft.date!) : null,
      'endDate': draft.allDay ? dateKey(draft.lastDay!) : null,
      'timeZone': t.timeZone,
      'arriveMinutesBefore': t.arriveMinutesBefore,
      'opponent': t.opponent,
      'homeAway': t.homeAway?.value,
      'rsvpEnabled': t.rsvpEnabled,
      'rsvpDeadline': t.rsvpEnabled && draft.deadline != null
          ? Timestamp.fromDate(draft.deadline!)
          : null,
      'reminderOffsets': t.reminderOffsets,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  @override
  Future<EventId> createEvent(
    GroupId groupId,
    EventDraft draft, {
    required UserId createdBy,
    EventId? addedWith,
    bool more = false,
  }) async {
    const zero = {'going': 0, 'maybe': 0, 'notGoing': 0};
    final ref = _events.doc();
    await _write(
      () => ref.set({
        ..._fields(draft),
        // Left out when there's none (#185), as an event from before it
        // has none, so an app that's ahead of the rules can still save.
        'website': ?draft.savedWebsite,
        'groupId': groupId.value,
        'notifyTeam': draft.notifyTeam,
        'postToChat': draft.postToChat,
        'rsvpCounts': zero,
        'staffCounts': zero,
        'seriesId': null,
        'seriesDate': null,
        'nextReminderAt': null,
        'messageId': null,
        'canceledAt': null,
        'canceledBy': null,
        'createdBy': createdBy.value,
        'createdAt': FieldValue.serverTimestamp(),
        // One of several added together (#224), which the events trigger
        // reads to tell the team once. The first goes by its own ID. Left
        // out of an event added by itself.
        if (more || addedWith != null) ...{
          'addedWith': addedWith?.value ?? ref.id,
          'moreComing': more,
        },
      }),
    );
    return EventId(ref.id);
  }

  @override
  Future<void> finishAdding(EventId last) => _write(
    () => _events.doc(last.value).update({
      'moreComing': false,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  @override
  Future<void> updateEvent(
    Event event,
    EventDraft draft, {
    required UserId by,
    bool notify = true,
  }) => _write(() {
    // notifyTeam and postToChat are read once, on create; the rules keep
    // them as they were.
    final fields = _fields(draft);
    return _events.doc(event.id.value).update({
      ...fields,
      // The link, or none: the field goes when the box is emptied (#185).
      // An app from before it never writes the field, so its edits leave
      // an event's link as it was.
      'website': draft.savedWebsite ?? FieldValue.delete(),
      // Notify team unchecked (#179): the events trigger tells nobody of
      // this edit's new date, time, or place when quietChangeAt is the
      // write's own time, as updatedAt is. A later edit moves updatedAt
      // on, so it tells the team again unless it says so too.
      if (!notify) 'quietChangeAt': FieldValue.serverTimestamp(),
      // Whose edit it is, so the events trigger doesn't tell them of their
      // own change (#222). Read the same way: only while editedAt is the
      // write's own time, so an older app's later edit, which moves
      // updatedAt alone, isn't taken for this person's.
      'editedBy': by.value,
      'editedAt': FieldValue.serverTimestamp(),
    });
  });

  @override
  Future<void> cancelEvent(
    Event event,
    UserId by, {
    CancelOptions options = const CancelOptions(),
  }) {
    final note = cleanCancelNote(options.note);
    return _write(
      () => _events.doc(event.id.value).update({
        'canceledAt': FieldValue.serverTimestamp(),
        'canceledBy': by.value,
        // How it's done (#171), which the events trigger reads. Only what
        // differs from a cancel as it always was: the team told, nothing
        // posted, no note.
        if (!options.notify) 'cancelNotify': false,
        if (options.postToChat) 'cancelPost': true,
        if (note.isNotEmpty) 'cancelNote': note,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  @override
  Future<void> deleteEvent(Event event) =>
      _write(() => _events.doc(event.id.value).delete());

  @override
  Future<void> repostToChat(
    EventId eventId, {
    ReminderAudience audience = ReminderAudience.everyone,
  }) async {
    try {
      await _functions.httpsCallable('repostEvent').call<Object?>({
        'eventId': eventId.value,
        'audience': audience.value,
      });
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(message),
        'not-found' => NotFound(message),
        'resource-exhausted' => RateLimited(message),
        // Canceled, over, or no longer taking answers ('no-rsvps',
        // 'event-started', 'deadline-passed').
        'failed-precondition' => InvalidInput(message),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Future<RsvpEmailCount> emailRsvpReminder(
    EventId eventId, {
    bool dryRun = false,
  }) async {
    try {
      final result = await _functions
          .httpsCallable('emailRsvpReminder')
          .call<Map<String, dynamic>>({
            'eventId': eventId.value,
            'dryRun': dryRun,
          });
      int count(String key) => (result.data[key] as num?)?.toInt() ?? 0;
      return (
        people: count('people'),
        players: count('players'),
        unreachable: count('unreachable'),
        failed: count('failed'),
        skipped: count('skipped'),
      );
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(message),
        'not-found' => NotFound(message),
        'resource-exhausted' => RateLimited(message),
        'failed-precondition' || 'invalid-argument' => InvalidInput(message),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  Future<void> _write(Future<void> Function() write) async {
    try {
      await write();
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'not-found' => NotFound(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<SeriesResult> createSeries(
    GroupId groupId,
    Recurrence recurrence,
    EventTemplate template, {
    bool dryRun = false,
  }) => _callSeries({
    'action': 'create',
    'groupId': groupId.value,
    'recurrence': recurrenceToJson(recurrence),
    'template': templateToJson(template),
    'dryRun': dryRun,
  });

  @override
  Future<SeriesResult> updateSeries(
    EventId eventId,
    SeriesScope scope,
    EventTemplate template, {
    Recurrence? recurrence,
    String? date,
    bool notify = true,
    bool dryRun = false,
  }) => _callSeries({
    'action': 'update',
    'eventId': eventId.value,
    'scope': scope.value,
    'template': {...templateToJson(template), 'date': ?date},
    if (scope == SeriesScope.following && recurrence != null)
      'recurrence': recurrenceToJson(recurrence),
    // Notify team on the edit form (#179); a server from before it drops
    // the key and tells the team, as it always did.
    'notify': notify,
    'dryRun': dryRun,
  });

  @override
  Future<SeriesResult> cancelSeries(
    EventId eventId,
    SeriesScope scope, {
    CancelOptions options = const CancelOptions(),
    bool dryRun = false,
  }) => _callSeries({
    'action': 'cancel',
    'eventId': eventId.value,
    'scope': scope.value,
    // How it's done (#171).
    'notify': options.notify,
    'postToChat': options.postToChat,
    'note': cleanCancelNote(options.note),
    'dryRun': dryRun,
  });

  @override
  Future<SeriesResult> deleteSeries(
    EventId eventId,
    SeriesScope scope, {
    bool dryRun = false,
  }) => _callSeries({
    'action': 'delete',
    'eventId': eventId.value,
    'scope': scope.value,
    'dryRun': dryRun,
  });

  Future<SeriesResult> _callSeries(Map<String, Object?> input) async {
    try {
      final result = await _functions
          .httpsCallable('saveEventSeries')
          .call<Object?>(input);
      final x = (result.data as Map?) ?? const {};
      int n(String k) => (x[k] as num?)?.toInt() ?? 0;
      return SeriesResult(
        seriesId: x['seriesId'] as String?,
        created: n('created'),
        updated: n('updated'),
        removed: n('removed'),
        removedRsvps: n('removedRsvps'),
        removedPlans: n('removedPlans'),
        canceled: n('canceled'),
      );
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      final storage = (message ?? '').toLowerCase().contains('storage');
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(message),
        'not-found' => NotFound(message),
        'invalid-argument' => InvalidInput(message),
        'failed-precondition' ||
        'resource-exhausted' when storage => StorageFull(message),
        'resource-exhausted' => RateLimited(message),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }
}

/// The callable's `recurrence` (ARCH §6.2).
Map<String, Object?> recurrenceToJson(Recurrence r) => {
  'freq': r.freq.value,
  'interval': r.interval,
  'byWeekday': r.freq == RepeatFreq.weekly ? r.byWeekday : <int>[],
  'startDate': r.startDate,
  'untilDate': r.untilDate,
  'count': r.count,
  'skipDates': r.skipDates,
};

/// The callable's `template` (ARCH §6.2).
Map<String, Object?> templateToJson(EventTemplate t) => {
  'type': t.type.value,
  'title': t.title,
  'description': t.description,
  'location': locationToFirestore(t.location),
  // Null clears it (#185); the server leaves a series' links alone when an
  // app from before this sends none.
  'website': t.website,
  'allDay': t.allDay,
  'startTime': t.startTime,
  'endTime': t.endTime,
  'timeZone': t.timeZone,
  'arriveMinutesBefore': t.arriveMinutesBefore,
  'opponent': t.opponent,
  'homeAway': t.homeAway?.value,
  'rsvpEnabled': t.rsvpEnabled,
  'reminderOffsets': t.reminderOffsets,
  'notifyTeam': t.notifyTeam,
  'postToChat': t.postToChat,
};

RsvpCounts _counts(Object? x) => x is Map
    ? RsvpCounts(
        going: (x['going'] as num?)?.toInt() ?? 0,
        maybe: (x['maybe'] as num?)?.toInt() ?? 0,
        notGoing: (x['notGoing'] as num?)?.toInt() ?? 0,
      )
    : const RsvpCounts();

DateTime? _time(Object? x) => x is Timestamp ? x.toDate() : null;

/// An event's place as the rules check it: its name and address, and the
/// Google Maps place it's pinned to when it is (#145).
Map<String, Object?>? locationToFirestore(EventLocation? l) => l == null
    ? null
    : {
        'name': l.name,
        'address': l.address,
        'placeId': ?l.placeId,
        // Left out when empty, as events from before it were (#163).
        if (l.note.isNotEmpty) 'note': l.note,
      };

/// Reads an `events` document (ARCH §6.2).
Event eventFromFirestore(String id, Map<String, dynamic> x) {
  final location = x['location'];
  // A local write has no server times yet.
  final start = _time(x['startAt']) ?? DateTime.now();
  return Event(
    id: EventId(id),
    groupId: GroupId(x['groupId'] as String? ?? ''),
    type: EventType.tryParse(x['type'] as String?) ?? EventType.other,
    title: x['title'] as String? ?? '',
    description: x['description'] as String? ?? '',
    location: location is Map
        ? EventLocation(
            name: location['name'] as String? ?? '',
            address: location['address'] as String? ?? '',
            placeId: switch (location['placeId']) {
              final String id when id.isNotEmpty => id,
              _ => null,
            },
            note: location['note'] as String? ?? '',
          )
        : null,
    // Only a web address is ever shown and opened (#185).
    website: websiteOf(x['website']),
    allDay: x['allDay'] == true,
    startAt: start,
    endAt: _time(x['endAt']) ?? start,
    startDate: x['startDate'] as String?,
    endDate: x['endDate'] as String?,
    timeZone: x['timeZone'] as String? ?? 'America/Chicago',
    arriveMinutesBefore: (x['arriveMinutesBefore'] as num?)?.toInt(),
    opponent: x['opponent'] as String?,
    homeAway: HomeAway.tryParse(x['homeAway'] as String?),
    rsvpEnabled: x['rsvpEnabled'] != false,
    rsvpDeadline: _time(x['rsvpDeadline']),
    reminderOffsets: [
      for (final o in (x['reminderOffsets'] as List?) ?? const [])
        if (o is num) o.toInt(),
    ],
    notifyTeam: x['notifyTeam'] != false,
    // Only a true posts a card, as onEventWritten reads it.
    postToChat: x['postToChat'] == true,
    seriesId: x['seriesId'] as String?,
    seriesDate: x['seriesDate'] as String?,
    seriesOverrides: [
      for (final f in (x['seriesOverrides'] as List?) ?? const [])
        if (f is String) f,
    ],
    rsvpCounts: _counts(x['rsvpCounts']),
    staffCounts: _counts(x['staffCounts']),
    canceledAt:
        _time(x['canceledAt']) ??
        // Canceled offline: the server time isn't back yet.
        (x.containsKey('canceledBy') && x['canceledBy'] != null
            ? DateTime.now()
            : null),
    canceledBy: x['canceledBy'] as String?,
    cancelNote: switch (x['cancelNote']) {
      final String note => cleanCancelNote(note),
      _ => '',
    },
    createdBy: x['createdBy'] as String? ?? '',
    createdAt: _time(x['createdAt']),
    updatedAt: _time(x['updatedAt']),
  );
}

/// Reads an `eventSeries` document (ARCH §6.2).
EventSeries seriesFromFirestore(String id, Map<String, dynamic> x) {
  final r = (x['recurrence'] as Map?) ?? const {};
  return EventSeries(
    id: id,
    groupId: GroupId(x['groupId'] as String? ?? ''),
    timeZone: x['timeZone'] as String? ?? 'America/Chicago',
    createdBy: x['createdBy'] as String? ?? '',
    recurrence: Recurrence(
      freq: RepeatFreq.tryParse(r['freq'] as String?) ?? RepeatFreq.weekly,
      startDate: r['startDate'] as String? ?? '1970-01-01',
      interval: (r['interval'] as num?)?.toInt() ?? 1,
      byWeekday: [
        for (final d in (r['byWeekday'] as List?) ?? const [])
          if (d is num) d.toInt(),
      ],
      untilDate: r['untilDate'] as String?,
      count: (r['count'] as num?)?.toInt(),
      skipDates: [
        for (final d in (r['skipDates'] as List?) ?? const [])
          if (d is String) d,
      ],
    ),
  );
}
