// Place search's data layer (SPEC SCHED-3, #140; ARCH §6.16): what the
// `searchPlaces` callable is sent, how its answer is read, and how its
// refusals come back.
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/data/functions_place_search_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_functions.dart';

void main() {
  late FakeFunctions functions;
  late FunctionsPlaceSearchRepository repo;
  const team = GroupId('a');

  setUp(() {
    functions = FakeFunctions();
    repo = FunctionsPlaceSearchRepository(functions);
  });

  test('a search sends the team and what was typed, and reads the places '
      'and where the server looked', () async {
    functions.handlers['searchPlaces'] = (_) => {
      'places': [
        {
          'name': 'Perkins Road Community Park',
          'address': '7122 Perkins Road, Baton Rouge, LA 70808',
          'lat': 30.3963,
          'lng': -91.1179,
        },
        // With only a name, and where it is as whole numbers.
        {'name': 'The Field', 'lat': 30, 'lng': -91},
        // Not places: left out.
        {'address': 'No name'},
        {'name': ''},
        'oops',
        null,
      ],
      'near': {'lat': 30.4, 'lng': -91.1},
    };
    final result = await repo.search(team, 'perkins');
    expect(functions.lastData('searchPlaces'), {
      'groupId': 'a',
      'query': 'perkins',
    });
    expect(result.places, const [
      (
        name: 'Perkins Road Community Park',
        address: '7122 Perkins Road, Baton Rouge, LA 70808',
        lat: 30.3963,
        lng: -91.1179,
      ),
      (name: 'The Field', address: '', lat: 30.0, lng: -91.0),
    ]);
    expect(result.near, (lat: 30.4, lng: -91.1));
  });

  test('where to look first goes along: a point, or else an address', () async {
    await repo.search(
      team,
      'park',
      near: (lat: 30.4, lng: -91.1),
      nearText: '100 River Rd, Baton Rouge, LA',
    );
    // The point is enough: the address isn't looked up again.
    expect(functions.lastData('searchPlaces'), {
      'groupId': 'a',
      'query': 'park',
      'near': {'lat': 30.4, 'lng': -91.1},
    });
    await repo.search(team, 'park', nearText: '100 River Rd, Baton Rouge, LA');
    expect(functions.lastData('searchPlaces'), {
      'groupId': 'a',
      'query': 'park',
      'nearText': '100 River Rd, Baton Rouge, LA',
    });
    await repo.search(team, 'park', nearText: '');
    expect(functions.lastData('searchPlaces'), {
      'groupId': 'a',
      'query': 'park',
    });
  });

  test('an answer with nothing in it is no places, nowhere', () async {
    for (final answer in <Object?>[
      <String, dynamic>{},
      {'places': 'none', 'near': 'here'},
      {
        'places': <Object?>[],
        'near': {'lat': '30', 'lng': -91},
      },
    ]) {
      functions.handlers['searchPlaces'] = (_) => answer;
      final result = await repo.search(team, 'park');
      expect(result.places, isEmpty);
      expect(result.near, isNull);
    }
  });

  test("the server's refusals come back as failures", () async {
    for (final (code, type) in [
      ('permission-denied', PermissionDenied),
      ('resource-exhausted', RateLimited),
      ('invalid-argument', InvalidInput),
      ('unavailable', Offline),
      ('deadline-exceeded', Offline),
      ('internal', UnknownFailure),
    ]) {
      functions.fail('searchPlaces', code);
      await expectLater(
        repo.search(team, 'park'),
        throwsA(isA<AppFailure>().having((f) => f.runtimeType, 'type', type)),
        reason: code,
      );
    }
  });
}
