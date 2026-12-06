// Google's place search from the app (SPEC SCHED-3, #145, #164, #165; ARCH
// §6.16): what's sent to Google, with each platform's key and its app's
// headers, near somewhere or nowhere, for places or for street addresses;
// how its answer is read; how its refusals come back; and a pinned
// place's address, asked of the server by its ID.
import 'dart:convert';

import 'package:battleplan/core/env.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/features/schedule/data/functions_place_repository.dart';
import 'package:battleplan/features/schedule/data/google_place_search_repository.dart';
import 'package:battleplan/features/schedule/domain/place_search_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/fake_functions.dart';

void main() {
  /// Google's answer for two places, and a suggestion that isn't a place.
  final answer = jsonEncode({
    'suggestions': [
      {
        'placePrediction': {
          'placeId': 'ChIJcentralms',
          'structuredFormat': {
            'mainText': {
              'text': 'Central Middle School',
              'matches': <Object>[],
            },
            'secondaryText': {'text': 'Sullivan Road, Baton Rouge, LA, USA'},
          },
          'types': ['school', 'point_of_interest', 'establishment'],
          'distanceMeters': 1616,
        },
      },
      {'queryPrediction': <String, Object>{}},
      {
        'placePrediction': {
          'placeId': 'ChIJpark',
          'structuredFormat': {
            'mainText': {'text': 'Central Sports Park'},
          },
        },
      },
    ],
  });

  GooglePlaceSearchRepository repo(
    PlacesPlatform platform,
    List<http.Request> sent, {
    int status = 200,
    String? body,
    FakeFunctions? functions,
  }) => GooglePlaceSearchRepository(
    apiKey: 'test-key',
    platform: platform,
    appId: 'app.getbattleplan.dev',
    functions: functions ?? FakeFunctions(),
    client: MockClient((request) async {
      sent.add(request);
      return http.Response(body ?? answer, status);
    }),
  );

  test('a search asks Google for places in the US and Canada, and reads '
      'each place and the rest of its line', () async {
    final sent = <http.Request>[];
    final places = await repo(PlacesPlatform.web, sent).search('central');
    final request = sent.single;
    expect(request.method, 'POST');
    expect(
      request.url.toString(),
      'https://places.googleapis.com/v1/places:autocomplete',
    );
    expect(request.headers['X-Goog-Api-Key'], 'test-key');
    // Only what the list shows: Google charges for no more.
    expect(
      request.headers['X-Goog-FieldMask'],
      'suggestions.placePrediction.placeId,'
      'suggestions.placePrediction.structuredFormat,'
      'suggestions.placePrediction.types,'
      'suggestions.placePrediction.distanceMeters',
    );
    // Near nowhere: Google goes by the connection.
    expect(jsonDecode(request.body), {
      'input': 'central',
      'includedRegionCodes': ['us', 'ca'],
      'languageCode': 'en',
    });
    // The browser says which site it is; no app headers.
    expect(request.headers.keys.where((k) => k.startsWith('X-Ios')), isEmpty);
    expect(
      request.headers.keys.where((k) => k.startsWith('X-Android')),
      isEmpty,
    );
    expect(places, const [
      FoundPlace(
        placeId: 'ChIJcentralms',
        name: 'Central Middle School',
        detail: 'Sullivan Road, Baton Rouge, LA, USA',
        meters: 1616,
      ),
      FoundPlace(placeId: 'ChIJpark', name: 'Central Sports Park'),
    ]);
    expect(places.first.isAddress, isFalse);
  });

  test('a search near somewhere leans 50 km around it and measures from '
      'it; a search for addresses asks for street addresses only', () async {
    final sent = <http.Request>[];
    const near = (lat: 30.55, lng: -91.04);
    await repo(PlacesPlatform.web, sent).search('central', near: near);
    expect(jsonDecode(sent.last.body), {
      'input': 'central',
      'includedRegionCodes': ['us', 'ca'],
      'languageCode': 'en',
      'locationBias': {
        'circle': {
          'center': {'latitude': 30.55, 'longitude': -91.04},
          'radius': 50000.0,
        },
      },
      'origin': {'latitude': 30.55, 'longitude': -91.04},
    });
    final addresses = jsonEncode({
      'suggestions': [
        {
          'placePrediction': {
            'placeId': 'ChIJ11526',
            'structuredFormat': {
              'mainText': {'text': '11526 Sullivan Road'},
              'secondaryText': {'text': 'Central, LA, USA'},
            },
            'types': ['premise', 'geocode'],
            'distanceMeters': 1583.4,
          },
        },
        {
          'placePrediction': {
            'placeId': 'ChIJcanada',
            'structuredFormat': {
              'mainText': {'text': '11526 Sullivan Street'},
              'secondaryText': {'text': 'Surrey, BC, Canada'},
            },
            'types': ['street_address', 'geocode'],
          },
        },
      ],
    });
    final found = await repo(
      PlacesPlatform.web,
      sent,
      body: addresses,
    ).search('11526 Su', addresses: true);
    expect((jsonDecode(sent.last.body) as Map)['includedPrimaryTypes'], [
      'street_address',
      'premise',
      'subpremise',
    ]);
    expect(found.map((p) => p.isAddress), [true, true]);
    expect(found.first.meters, 1583);
    // The whole line, as the Address box takes it: no country.
    expect(found.map((p) => p.line), [
      '11526 Sullivan Road, Central, LA',
      '11526 Sullivan Street, Surrey, BC',
    ]);
    expect(const FoundPlace(placeId: 'x', name: '5 Main St').line, '5 Main St');
  });

  test("the phones' keys say which app is asking", () async {
    final sent = <http.Request>[];
    await repo(PlacesPlatform.ios, sent).search('central');
    expect(
      sent.last.headers['X-Ios-Bundle-Identifier'],
      'app.getbattleplan.dev',
    );
    await repo(PlacesPlatform.android, sent).search('central');
    expect(sent.last.headers['X-Android-Package'], 'app.getbattleplan.dev');
    expect(
      sent.last.headers['X-Android-Cert'],
      GooglePlaceSearchRepository.androidCert,
    );
    expect(GooglePlaceSearchRepository.androidCert, hasLength(40));
  });

  test('at most five places, and none from an answer that has none', () {
    final many = jsonEncode({
      'suggestions': [
        for (var i = 0; i < 8; i++)
          {
            'placePrediction': {
              'placeId': 'id$i',
              'structuredFormat': {
                'mainText': {'text': 'Park $i'},
              },
            },
          },
      ],
    });
    expect(placesFromAutocomplete(many).map((p) => p.name), [
      'Park 0',
      'Park 1',
      'Park 2',
      'Park 3',
      'Park 4',
    ]);
    for (final body in [
      '',
      'oops',
      '{}',
      '{"suggestions": "none"}',
      '{"suggestions": [{"placePrediction": {"placeId": ""}}]}',
      '{"suggestions": [{"placePrediction": {"placeId": "x", "structuredFormat": {}}}]}',
    ]) {
      expect(placesFromAutocomplete(body), isEmpty, reason: body);
    }
  });

  test("Google's refusals come back as failures", () async {
    for (final (status, type) in [
      (429, RateLimited),
      (403, PermissionDenied),
      (500, UnknownFailure),
    ]) {
      await expectLater(
        repo(PlacesPlatform.web, [], status: status, body: '{}').search('x'),
        throwsA(isA<AppFailure>().having((f) => f.runtimeType, 'type', type)),
        reason: '$status',
      );
    }
    // No connection.
    final offline = GooglePlaceSearchRepository(
      apiKey: 'k',
      platform: PlacesPlatform.web,
      appId: 'a',
      functions: FakeFunctions(),
      client: MockClient((_) async => throw http.ClientException('down')),
    );
    await expectLater(offline.search('x'), throwsA(isA<Offline>()));
  });

  group("a pinned place's address, through the server (#165)", () {
    test('asks the placeAddress callable with the place ID alone, and reads '
        'the address whole and short', () async {
      final functions = FakeFunctions({
        'placeAddress': (_) => {
          'address': {
            'full': '10200 E Brookside Dr, Baton Rouge, LA 70818',
            'short': '10200 E Brookside Dr, Baton Rouge',
          },
        },
      });
      final sent = <http.Request>[];
      final address = await repo(
        PlacesPlatform.web,
        sent,
        functions: functions,
      ).addressOf('ChIJcentralhs');
      expect(functions.calls.single.$1, 'placeAddress');
      expect(functions.calls.single.$2, {'placeId': 'ChIJcentralhs'});
      // Nothing goes to Google from the app: its keys can't ask for it.
      expect(sent, isEmpty);
      expect(
        address,
        const PlaceAddress(
          full: '10200 E Brookside Dr, Baton Rouge, LA 70818',
          short: '10200 E Brookside Dr, Baton Rouge',
        ),
      );
      expect(address!.brief, '10200 E Brookside Dr, Baton Rouge');
    });

    test('an answer with one address, or none', () {
      expect(
        placeAddressFromServer({
          'address': {'full': '5 Main St', 'short': ''},
        }),
        const PlaceAddress(full: '5 Main St'),
      );
      expect(
        placeAddressFromServer({
          'address': {'full': ' 5 Main St '},
        })!.brief,
        '5 Main St',
      );
      // Only the short one: it's the whole of it too.
      expect(
        placeAddressFromServer({
          'address': {'short': '5 Main St'},
        }),
        const PlaceAddress(full: '5 Main St', short: '5 Main St'),
      );
      for (final data in <Object?>[
        null,
        'oops',
        <Object>[],
        <String, Object?>{},
        {'address': null},
        {'address': 'oops'},
        {
          'address': {'full': 5},
        },
        {
          'address': {'full': '  ', 'short': ''},
        },
      ]) {
        expect(placeAddressFromServer(data), isNull, reason: '$data');
      }
    });

    test("a place Google doesn't have has no address, and the server's "
        'refusals come back as failures', () async {
      final functions = FakeFunctions({
        'placeAddress': (_) => {'address': null},
      });
      final places = repo(PlacesPlatform.ios, [], functions: functions);
      expect(await places.addressOf('gone'), isNull);
      for (final (code, type) in [
        // The day's lookups, or this person's, used up.
        ('resource-exhausted', RateLimited),
        ('unavailable', Offline),
        ('deadline-exceeded', Offline),
        ('unauthenticated', PermissionDenied),
        // A server from before #165.
        ('not-found', NotFound),
        ('unimplemented', NotFound),
        ('invalid-argument', InvalidInput),
        ('internal', UnknownFailure),
      ]) {
        functions.fail('placeAddress', code);
        await expectLater(
          places.addressOf('x'),
          throwsA(isA<AppFailure>().having((f) => f.runtimeType, 'type', type)),
          reason: code,
        );
      }
    });

    test("desktop, with no key for Google's search, still asks the server "
        'for an address', () async {
      final functions = FakeFunctions({
        'placeAddress': (_) => {
          'address': {'full': '5 Main St, Central, LA 70818'},
        },
      });
      final desktop = FunctionsPlaceRepository(functions);
      expect(desktop.canSearch, isFalse);
      expect(await desktop.search('central'), isEmpty);
      expect(
        await desktop.addressOf('ChIJpark'),
        const PlaceAddress(full: '5 Main St, Central, LA 70818'),
      );
      expect(repo(PlacesPlatform.web, []).canSearch, isTrue);
    });

    test('with no search there is no address to ask for', () async {
      expect(const NoPlaceSearch().canSearch, isFalse);
      expect(await const NoPlaceSearch().addressOf('x'), isNull);
      expect(await const NoPlaceSearch().search('central'), isEmpty);
    });
  });
}
