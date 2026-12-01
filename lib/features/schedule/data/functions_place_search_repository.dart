import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/domain/place_search_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Place search through the `searchPlaces` callable (SCHED-3, #140; ARCH
/// §6.16). The server asks the search service, so nothing about the person
/// goes to it, and one place holds the limits.
class FunctionsPlaceSearchRepository implements PlaceSearchRepository {
  const new(this._functions);

  final FirebaseFunctions _functions;

  @override
  Future<PlaceSearchResult> search(
    GroupId groupId,
    String typed, {
    PlacePoint? near,
    String? nearText,
  }) async {
    final Map<String, dynamic> data;
    try {
      final result = await _functions
          .httpsCallable('searchPlaces')
          .call<Map<String, dynamic>>({
            'groupId': groupId.value,
            'query': typed,
            if (near != null) 'near': {'lat': near.lat, 'lng': near.lng},
            if (near == null && nearText != null && nearText.isNotEmpty)
              'nearText': nearText,
          });
      data = result.data;
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(message),
        'resource-exhausted' => RateLimited(message),
        'invalid-argument' => InvalidInput(message),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
    final places = data['places'];
    return (
      places: [
        for (final p in places is List ? places : const <Object?>[])
          if (p case final Map<Object?, Object?> place) ?_place(place),
      ],
      near: _point(data['near']),
    );
  }

  static FoundPlace? _place(Map<Object?, Object?> p) {
    final name = p['name'];
    final address = p['address'];
    if (name is! String || name.isEmpty) return null;
    final at = _point(p);
    return (
      name: name,
      address: address is String ? address : '',
      lat: at?.lat,
      lng: at?.lng,
    );
  }

  static PlacePoint? _point(Object? raw) {
    if (raw is! Map) return null;
    final lat = raw['lat'];
    final lng = raw['lng'];
    return lat is num && lng is num
        ? (lat: lat.toDouble(), lng: lng.toDouble())
        : null;
  }
}
