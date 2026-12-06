// Google's place search from the app (SPEC SCHED-3, #145, #164; ARCH
// §6.16): what's sent to Google, with each platform's key and its app's
// headers, near somewhere or nowhere, for places or for street addresses;
// how its answer is read; and how its refusals come back.
import 'dart:convert';

import 'package:battleplan/core/env.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/features/schedule/data/google_place_search_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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
  }) => GooglePlaceSearchRepository(
    apiKey: 'test-key',
    platform: platform,
    appId: 'app.getbattleplan.dev',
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
      client: MockClient((_) async => throw http.ClientException('down')),
    );
    await expectLater(offline.search('x'), throwsA(isA<Offline>()));
  });

  test('every flavor and platform has its own key', () {
    const dev = AppEnv(flavor: AppFlavor.dev, useEmulators: false);
    const prod = AppEnv(flavor: AppFlavor.prod, useEmulators: false);
    final keys = {
      for (final env in [dev, prod])
        for (final p in PlacesPlatform.values) env.placesApiKey(p),
    };
    expect(keys, hasLength(6));
    expect(keys.every((k) => k != null && k.startsWith('AIza')), isTrue);
    expect(dev.appId, 'app.getbattleplan.dev');
    expect(prod.appId, 'app.getbattleplan');
  });
}
