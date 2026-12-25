import 'package:battleplan/core/bad_records.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:battleplan/features/schedule/domain/event_plan_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// The coaches' plans in Firestore (SCHED-17, ARCH §6.2): one document for
/// each event in `eventPlans`, under the event's ID, written straight from
/// the app; the rules let only coaches, admins and super admins see it.
class FirestoreEventPlanRepository implements EventPlanRepository {
  new(this._db, {BadRecords? badRecords}) : _bad = badRecords ?? BadRecords();

  /// Says so when a plan can't be read (#40).
  final BadRecords _bad;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _plans =>
      _db.collection(Collections.eventPlans);

  @override
  Stream<EventPlan?> watch(EventId eventId) => _plans
      .doc(eventId.value)
      // With the metadata's changes, so that one the phone took for missing
      // offline is told apart once the server says it really is.
      .snapshots(includeMetadataChanges: true)
      .where((d) => d.exists || !d.metadata.isFromCache)
      // One that can't be read errors, so its page says so rather than
      // offering an empty plan to write over it.
      .map(
        (d) => d.exists
            ? _bad.readOne(
                'eventPlan',
                d.id,
                () => eventPlanFromFirestore(d.id, d.data()!),
              )
            : null,
      )
      .distinct();

  @override
  Future<List<EventPlan>> recent(GroupId groupId) => _guarded(() async {
    final page = await _plans
        .where('groupId', isEqualTo: groupId.value)
        .orderBy('updatedAt', descending: true)
        .limit(recentPlansMax)
        .get();
    // Offline, a phone that has kept none can't say there are none.
    if (page.docs.isEmpty && page.metadata.isFromCache) {
      throw const Offline('unavailable');
    }
    return [
      for (final d in page.docs)
        ?_bad.read(
          'eventPlan',
          d.id,
          () => eventPlanFromFirestore(d.id, d.data()),
        ),
    ];
  });

  @override
  Future<void> save(
    EventPlan plan, {
    required Set<PlanPart> parts,
    required UserId by,
  }) => _guarded(() {
    final doc = _plans.doc(plan.eventId.value);
    return doc.set({
      'groupId': plan.groupId.value,
      'eventId': plan.eventId.value,
      if (parts.contains(PlanPart.activities))
        'activities': [
          for (final a in plan.activities.take(Limits.planActivitiesMax))
            {
              'id': a.id,
              'name': planText(a.name, Limits.planActivityNameMax),
              'minutes': a.minutes.clamp(0, Limits.planActivityMinutesMax),
              'note': _orNull(a.note, Limits.planActivityNoteMax),
            },
        ],
      if (parts.contains(PlanPart.lineup))
        'lineup': [
          for (final s in plan.lineup.take(Limits.planLineupMax))
            {
              'playerId': s.playerId.value,
              'position': _orNull(s.position, Limits.planPositionMax),
              'bench': s.bench,
            },
        ],
      if (parts.contains(PlanPart.notes))
        'notes': planText(plan.notes, Limits.planNotesMax),
      'updatedBy': by.value,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  });

  /// [text] as it's saved ([planText]), or null when blank.
  static String? _orNull(String? text, int max) {
    final t = planText(text ?? '', max);
    return t.isEmpty ? null : t;
  }

  /// Runs [work], turning Firestore's refusals into the app's failures.
  static Future<T> _guarded<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }
}

/// Reads an `eventPlans` document (ARCH §6.2). The rules don't look inside
/// its lists, so an entry with no name, or no player, is left out, and a
/// player counts once.
EventPlan eventPlanFromFirestore(String id, Map<String, dynamic> x) {
  List<Map<Object?, Object?>> maps(String key) => [
    for (final item in (x[key] as List?) ?? const <Object?>[])
      if (item is Map) item,
  ];
  String? text(Object? value) =>
      value is String && value.isNotEmpty ? value : null;
  final ids = <String>{};
  final seen = <String>{};
  return EventPlan(
    groupId: GroupId(x['groupId'] as String? ?? ''),
    eventId: EventId(id),
    activities: [
      for (final (i, a) in maps('activities').indexed)
        if (text(a['name']) case final name?)
          PlanActivity(
            // Its own, or its place when it has none or another has it: the
            // app tells activities apart by it.
            id: switch (text(a['id'])) {
              final id? when ids.add(id) => id,
              _ => '#$i',
            },
            name: name,
            minutes: switch (a['minutes']) {
              final num n when n > 0 => n.toInt().clamp(
                0,
                Limits.planActivityMinutesMax,
              ),
              _ => 0,
            },
            note: text(a['note']),
          ),
    ],
    lineup: [
      for (final s in maps('lineup'))
        if (text(s['playerId']) case final player? when seen.add(player))
          LineupSpot(
            playerId: PlayerId(player),
            position: text(s['position']),
            bench: s['bench'] == true,
          ),
    ],
    notes: x['notes'] as String? ?? '',
    updatedBy: x['updatedBy'] as String?,
    updatedAt: (x['updatedAt'] as Timestamp?)?.toDate(),
  );
}
