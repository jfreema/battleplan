import 'dart:convert';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/env.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/features/schedule/domain/place_search_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:http/http.dart' as http;

/// Google's place search (Places API (New) Autocomplete) from the app
/// (SCHED-3, #145; ARCH §6.16). The app asks Google itself, so Google
/// leans toward where the person typing is, by their connection, with no
/// location permission. Each platform has its own key, which Google
/// checks against this site (the browser's referrer) or this app (the
/// headers below); the project's daily cap stops runaway use.
///
/// Only Autocomplete is asked, never a place's details: a found place's
/// name and the rest of its line are shown as Google sends them, and a
/// pick saves the place ID alone (Google's terms, D94).
class GooglePlaceSearchRepository implements PlaceSearchRepository {
  const new({
    required this.apiKey,
    required this.platform,
    required this.appId,
    this.client,
  });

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

  @override
  Future<List<FoundPlace>> search(String typed) async {
    final client = this.client ?? http.Client();
    final http.Response res;
    try {
      res = await client
          .post(
            _url,
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': apiKey,
              // Only what the list shows.
              'X-Goog-FieldMask':
                  'suggestions.placePrediction.placeId,'
                  'suggestions.placePrediction.structuredFormat',
              if (platform == PlacesPlatform.ios)
                'X-Ios-Bundle-Identifier': appId,
              if (platform == PlacesPlatform.android) ...{
                'X-Android-Package': appId,
                'X-Android-Cert': androidCert,
              },
            },
            body: jsonEncode({
              'input': typed,
              'includedRegionCodes': ['us', 'ca'],
              'languageCode': 'en',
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
/// Limits.placeSearchResultsMax, each with its ID, its name, and the rest
/// of its line ("Sullivan Road, Baton Rouge, LA, USA").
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
    places.add((
      placeId: id,
      name: name,
      detail: text(format['secondaryText']),
    ));
    if (places.length == Limits.placeSearchResultsMax) break;
  }
  return places;
}
