import 'dart:convert';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/env.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/features/schedule/data/functions_place_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:http/http.dart' as http;

/// Google's place search (Places API (New) Autocomplete) from the app
/// (SCHED-3, #145, #164; ARCH §6.16). The app asks Google itself, with its
/// own key for each platform, which Google checks against this site (the
/// browser's referrer) or this app (the headers below); the project's
/// daily cap stops runaway use.
///
/// Asked near somewhere (the device's rough location, once someone allows
/// it), Google puts what's within 50 km first and says how far each place
/// is. Asked near nowhere, it leans toward where the connection seems to
/// be, which can be states away.
///
/// A found place's name and the rest of its line are shown as Google
/// sends them, and a pick saves the place ID alone, or a street address
/// typed ahead (Google's terms, D94). A pinned place's address isn't
/// asked for with these keys: the server asks ([FunctionsPlaceRepository],
/// #165, D99), so no key in the app can ask Google for a place's details.
class GooglePlaceSearchRepository extends FunctionsPlaceRepository {
  const new({
    required this.apiKey,
    required this.platform,
    required this.appId,
    required FirebaseFunctions functions,
    this.client,
  }) : super(functions);

  final String apiKey;
  final PlacesPlatform platform;

  /// The app's ID, which the iOS and Android keys check.
  final String appId;

  /// A test's own; otherwise one per search.
  final http.Client? client;

  /// The upload key's certificate (SHA-1), which Google's Android keys
  /// list with Play's own (docs/DEVELOPMENT.md, Android builds).
  static const androidCert = '95A1C3ACE218465E14731A3D127EA8FE0B844CA1';

  static final _url = Uri.https(
    'places.googleapis.com',
    '/v1/places:autocomplete',
  );

  /// How far around [search]'s `near` Google leans, in meters: the most
  /// its circle takes.
  static const double nearMeters = 50000;

  /// Street addresses: a building's, with or without a unit.
  static const addressTypes = ['street_address', 'premise', 'subpremise'];

  /// The key, the fields wanted ([mask]: Google bills by them), and which
  /// app is asking, for the phones' keys.
  Map<String, String> _headers(String mask) => {
    'X-Goog-Api-Key': apiKey,
    'X-Goog-FieldMask': mask,
    if (platform == PlacesPlatform.ios) 'X-Ios-Bundle-Identifier': appId,
    if (platform == PlacesPlatform.android) ...{
      'X-Android-Package': appId,
      'X-Android-Cert': androidCert,
    },
  };

  @override
  bool get canSearch => true;

  @override
  Future<List<FoundPlace>> search(
    String typed, {
    Near? near,
    bool addresses = false,
  }) async {
    final client = this.client ?? http.Client();
    final center = near == null
        ? null
        : {'latitude': near.lat, 'longitude': near.lng};
    final http.Response res;
    try {
      res = await client
          .post(
            _url,
            headers: {
              'Content-Type': 'application/json',
              // Only what the list shows.
              ..._headers(
                'suggestions.placePrediction.placeId,'
                'suggestions.placePrediction.structuredFormat,'
                'suggestions.placePrediction.types,'
                'suggestions.placePrediction.distanceMeters',
              ),
            },
            body: jsonEncode({
              'input': typed,
              'includedRegionCodes': ['us', 'ca'],
              'languageCode': 'en',
              if (addresses) 'includedPrimaryTypes': addressTypes,
              if (center != null) ...{
                'locationBias': {
                  'circle': {'center': center, 'radius': nearMeters},
                },
                // What each place's distance is measured from.
                'origin': center,
              },
            }),
          )
          .timeout(const Duration(seconds: 8));
    } on Object catch (e) {
      throw Offline('$e');
    } finally {
      if (this.client == null) client.close();
    }
    if (res.statusCode == 429) throw const RateLimited('place-search-cap');
    if (res.statusCode == 403) throw const PermissionDenied('place-search-key');
    if (res.statusCode != 200) throw UnknownFailure('places ${res.statusCode}');
    return placesFromAutocomplete(res.body);
  }
}

/// The places in Google's Autocomplete answer [body], at most
/// Limits.placeSearchResultsMax, each with its ID, its name, the rest of
/// its line ("Sullivan Road, Baton Rouge, LA, USA"), how far it is when
/// the search was asked near somewhere, and whether it's a street address.
List<FoundPlace> placesFromAutocomplete(String body) {
  final Object? data;
  try {
    data = jsonDecode(body);
  } on FormatException {
    return const [];
  }
  final suggestions = data is Map ? data['suggestions'] : null;
  if (suggestions is! List) return const [];
  final places = <FoundPlace>[];
  for (final s in suggestions) {
    final p = s is Map ? s['placePrediction'] : null;
    if (p is! Map) continue;
    final id = p['placeId'];
    final format = p['structuredFormat'];
    if (id is! String || id.isEmpty || format is! Map) continue;
    String text(Object? part) =>
        part is Map && part['text'] is String ? part['text'] as String : '';
    final name = text(format['mainText']);
    if (name.isEmpty) continue;
    final types = p['types'];
    final meters = p['distanceMeters'];
    places.add(
      FoundPlace(
        placeId: id,
        name: name,
        detail: text(format['secondaryText']),
        meters: meters is num ? meters.round() : null,
        isAddress:
            types is List &&
            types.any(GooglePlaceSearchRepository.addressTypes.contains),
      ),
    );
    if (places.length == Limits.placeSearchResultsMax) break;
  }
  return places;
}
