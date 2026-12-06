import 'package:battleplan/features/schedule/domain/places.dart';

/// Finds places for the event form's Find on Google Maps page and its
/// Address box (SCHED-3, #145, #164; ARCH §6.16): Google's place search,
/// asked by the app itself; and a pinned place's address to show with its
/// event (#165), which the server asks Google for. Google's terms let the
/// app show what it finds but keep only a place's ID, and a street address
/// someone typed ahead.
abstract interface class PlaceSearchRepository {
  /// Whether [search] can find anything: false where the app has no key
  /// for Google's search (desktop), whose form then offers the team's own
  /// places only.
  bool get canSearch;

  /// Up to five places for what was [typed] (three letters or more), in
  /// the US and Canada: the ones around [near] first, each with how far
  /// it is, or, with no [near], the ones around where the connection seems
  /// to be. With [addresses], street addresses only. Throws an
  /// `AppFailure` when the search can't be done: no connection, Google
  /// down, or the day's searches used up.
  Future<List<FoundPlace>> search(
    String typed, {
    Near? near,
    bool addresses = false,
  });

  /// The address Google has now for the place [placeId] (#165), to show
  /// and never to save. Null when Google has no such place or no address
  /// for it. Throws an `AppFailure` when it can't be asked: no
  /// connection, Google down, or the day's lookups used up (the server
  /// counts them, #165).
  Future<PlaceAddress?> addressOf(String placeId);
}

/// No place search and no addresses: what tests and previews start from.
class NoPlaceSearch implements PlaceSearchRepository {
  const new();

  @override
  bool get canSearch => false;

  @override
  Future<List<FoundPlace>> search(
    String typed, {
    Near? near,
    bool addresses = false,
  }) async => const [];

  @override
  Future<PlaceAddress?> addressOf(String placeId) async => null;
}
