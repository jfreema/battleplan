import 'package:battleplan/core/failure.dart';
import 'package:battleplan/features/schedule/domain/place_search_repository.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// A pinned place's address, asked of the server (SCHED-3, #165; ARCH
/// §6.16, D99): the `placeAddress` callable asks Google with a key only
/// the server holds, counts the lookup toward the day's, and saves
/// nothing of the answer. No key in the app can ask Google for a place's
/// details.
///
/// By itself this is the desktop's, which has no key for Google's search:
/// its form offers the team's own places only, and a place pinned on a
/// phone still shows its address.
class FunctionsPlaceRepository implements PlaceSearchRepository {
  const new(this.functions);

  final FirebaseFunctions functions;

  @override
  bool get canSearch => false;

  @override
  Future<List<FoundPlace>> search(
    String typed, {
    Near? near,
    bool addresses = false,
  }) async => const [];

  @override
  Future<PlaceAddress?> addressOf(String placeId) async {
    try {
      final r = await functions
          .httpsCallable(
            'placeAddress',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 12)),
          )
          .call<Object?>({'placeId': placeId});
      return placeAddressFromServer(r.data);
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch (e.code) {
        // The day's lookups, or this person's, are used up.
        'resource-exhausted' => RateLimited(message ?? 'place-address-cap'),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        'unauthenticated' || 'permission-denied' => PermissionDenied(message),
        // A server from before #165 has no such callable: no address.
        'not-found' || 'unimplemented' => NotFound(message),
        'invalid-argument' => InvalidInput(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }
}

/// The address in the server's answer, `{address: {full, short}}`: null
/// when it has none.
PlaceAddress? placeAddressFromServer(Object? data) {
  final address = data is Map ? data['address'] : null;
  if (address is! Map) return null;
  String text(Object? value) => value is String ? value.trim() : '';
  final full = text(address['full']);
  final short = text(address['short']);
  if (full.isEmpty && short.isEmpty) return null;
  return PlaceAddress(full: full.isEmpty ? short : full, short: short);
}
