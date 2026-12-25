// The coaches' plans in Firestore (SCHED-17, #216): what the app writes and
// reads, and how a refused write reads in the app.
import 'package:battleplan/core/bad_records.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/data/firestore_event_plan_repository.dart';
import 'package:battleplan/features/schedule/domain/event_plan.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

const _g = GroupId('g1');
const _e = EventId('e1');
const _coach = UserId('coach');
const _plan = EventPlan(groupId: _g, eventId: _e);

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreEventPlanRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreEventPlanRepository(db);
  });

  Future<Map<String, dynamic>?> doc() async =>
      (await db.doc('${Collections.eventPlans}/e1').get()).data();

  test(
    'writes only the part that changed, with what the rules expect',
    () async {
      await repo.save(
        _plan.copyWith(
          activities: const [
            PlanActivity(id: 'a1', name: ' Warm-up ', minutes: 10),
            PlanActivity(
              id: 'a2',
              name: 'Hitting',
              minutes: 999,
              note: ' Two stations ',
            ),
            PlanActivity(id: 'a3', name: 'Cool down', note: '  '),
          ],
          // Not said to have changed, so not written.
          notes: 'Unsaved',
        ),
        parts: {PlanPart.activities},
        by: _coach,
      );
      var x = (await doc())!;
      expect(x.keys.toSet(), {
        'groupId',
        'eventId',
        'activities',
        'updatedBy',
        'updatedAt',
      });
      expect(x['groupId'], 'g1');
      expect(x['eventId'], 'e1');
      expect(x['updatedBy'], 'coach');
      expect(x['updatedAt'], isA<Timestamp>());
      expect(x['activities'], [
        {'id': 'a1', 'name': 'Warm-up', 'minutes': 10, 'note': null},
        {
          'id': 'a2',
          'name': 'Hitting',
          'minutes': Limits.planActivityMinutesMax,
          'note': 'Two stations',
        },
        {'id': 'a3', 'name': 'Cool down', 'minutes': 0, 'note': null},
      ]);

      // Another part goes in beside it.
      await repo.save(
        _plan.copyWith(
          lineup: const [
            LineupSpot(playerId: PlayerId('p1'), position: 'SS'),
            LineupSpot(playerId: PlayerId('p2'), bench: true),
          ],
          notes: ' Bring cones ',
        ),
        parts: {PlanPart.lineup, PlanPart.notes},
        by: const UserId('sam'),
      );
      x = (await doc())!;
      expect(x['activities'], hasLength(3));
      expect(x['lineup'], [
        {'playerId': 'p1', 'position': 'SS', 'bench': false},
        {'playerId': 'p2', 'position': null, 'bench': true},
      ]);
      expect(x['notes'], 'Bring cones');
      expect(x['updatedBy'], 'sam');
    },
  );

  test('emptying a plan leaves what another coach has just added', () async {
    await repo.save(
      _plan.copyWith(
        activities: const [PlanActivity(id: 'a', name: 'Run')],
      ),
      parts: {PlanPart.activities},
      by: _coach,
    );
    // Saved from another phone, before this one has heard of it.
    await repo.save(
      _plan.copyWith(notes: 'Bring cones'),
      parts: {PlanPart.notes},
      by: const UserId('sam'),
    );
    await repo.save(_plan, parts: {PlanPart.activities}, by: _coach);
    final x = (await doc())!;
    expect(x['activities'], isEmpty);
    expect(x['notes'], 'Bring cones');
    // Emptied altogether, it reads as a plan with nothing in it.
    await repo.save(_plan, parts: {PlanPart.notes}, by: _coach);
    expect((await repo.watch(_e).first)!.isEmpty, isTrue);
  });

  test('keeps to the limits the rules check', () async {
    await repo.save(
      _plan.copyWith(
        activities: [
          for (var i = 0; i < 40; i++)
            PlanActivity(id: '$i', name: 'x' * 100, note: 'y' * 500),
        ],
        lineup: [
          for (var i = 0; i < 70; i++)
            LineupSpot(playerId: PlayerId('p$i'), position: 'z' * 50),
        ],
        notes: 'n' * 3000,
      ),
      parts: PlanPart.values.toSet(),
      by: _coach,
    );
    final x = (await doc())!;
    final activities = x['activities'] as List;
    expect(activities, hasLength(Limits.planActivitiesMax));
    final first = activities.first as Map;
    expect(first['name'], hasLength(Limits.planActivityNameMax));
    expect(first['note'], hasLength(Limits.planActivityNoteMax));
    final lineup = x['lineup'] as List;
    expect(lineup, hasLength(Limits.planLineupMax));
    expect(
      (lineup.first as Map)['position'],
      hasLength(Limits.planPositionMax),
    );
    expect(x['notes'], hasLength(Limits.planNotesMax));
  });

  test('watches a plan: null while there is none', () async {
    final seen = <EventPlan?>[];
    final sub = repo.watch(_e).listen(seen.add);
    await pumpEventQueue();
    expect(seen, [null]);
    await repo.save(
      _plan.copyWith(notes: 'Bring cones'),
      parts: {PlanPart.notes},
      by: _coach,
    );
    await pumpEventQueue();
    expect(seen.last?.notes, 'Bring cones');
    expect(seen.last?.updatedBy, 'coach');
    expect(seen.last?.updatedAt, isNotNull);
    await sub.cancel();
  });

  test("lists the team's plans, the last changed first", () async {
    for (final (id, group, day) in [
      ('e1', 'g1', 1),
      ('e2', 'g1', 3),
      ('e3', 'g2', 4),
      ('e4', 'g1', 2),
    ]) {
      await db.doc('eventPlans/$id').set({
        'groupId': group,
        'eventId': id,
        'notes': id,
        'updatedBy': 'coach',
        'updatedAt': Timestamp.fromDate(DateTime.utc(2030, 1, day)),
      });
    }
    final plans = await repo.recent(_g);
    expect([for (final p in plans) p.eventId.value], ['e2', 'e4', 'e1']);
  });

  test('leaves out list entries it cannot use, and reads the rest', () {
    final p = eventPlanFromFirestore('e1', const {
      'groupId': 'g1',
      'activities': [
        {'id': 'a1', 'name': 'Warm-up', 'minutes': 10.0, 'note': ''},
        {'id': 'a2', 'minutes': 5},
        'Hitting',
        {'name': 'Scrimmage', 'minutes': -5},
        {'id': 'a1', 'name': 'Same ID'},
        {'id': 'a4', 'name': 'Long one', 'minutes': 5000},
      ],
      'lineup': [
        {'playerId': 'p1', 'position': 'SS'},
        {'playerId': 'p1', 'position': 'P'},
        {'position': 'C'},
        7,
        {'playerId': 'p2', 'bench': true, 'position': ''},
      ],
    });
    expect(p.activities, const [
      PlanActivity(id: 'a1', name: 'Warm-up', minutes: 10),
      PlanActivity(id: '#2', name: 'Scrimmage'),
      PlanActivity(id: '#3', name: 'Same ID'),
      PlanActivity(
        id: 'a4',
        name: 'Long one',
        minutes: Limits.planActivityMinutesMax,
      ),
    ]);
    expect(p.lineup, const [
      LineupSpot(playerId: PlayerId('p1'), position: 'SS'),
      LineupSpot(playerId: PlayerId('p2'), bench: true),
    ]);
    expect(p.notes, '');
    expect(p.updatedAt, isNull);
  });

  test(
    "a plan that can't be read is told, and errors on its own page",
    () async {
      final told = <String>[];
      final repo = FirestoreEventPlanRepository(
        db,
        badRecords: BadRecords((e, _) => told.add('$e')),
      );
      for (final (id, notes) in [('e1', 42), ('e2', 'Bring cones')]) {
        await db.doc('eventPlans/$id').set({
          'groupId': 'g1',
          'eventId': id,
          'notes': notes,
          'updatedAt': Timestamp.fromDate(DateTime.utc(2030)),
        });
      }
      expect([for (final p in await repo.recent(_g)) p.notes], ['Bring cones']);
      await expectLater(repo.watch(_e).first, throwsA(anything));
      expect(told.single, contains('Unreadable eventPlan e1'));
    },
  );

  test('maps refusals to failures', () async {
    for (final (code, type) in [
      ('permission-denied', isA<PermissionDenied>()),
      ('unavailable', isA<Offline>()),
      ('aborted', isA<UnknownFailure>()),
    ]) {
      final db = FakeFirebaseFirestore();
      whenCalling(Invocation.method(#set, null))
          .on(db.doc('eventPlans/e1'))
          .thenThrow(FirebaseException(plugin: 'cloud_firestore', code: code));
      await expectLater(
        FirestoreEventPlanRepository(db)
            .save(_plan, parts: {PlanPart.notes}, by: _coach),
        throwsA(type),
      );
    }
  });
}
