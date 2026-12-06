import 'package:battleplan/features/schedule/domain/places.dart';

/// Finds places for the event form's Find on Google Maps page and its
/// Address box (SCHED-3, #145, #164; ARCH §6.16): Google's place search,
/// asked by the app itself. Google's terms let the app show what it finds
/// but keep only a place's ID, and a street address someone typed ahead.
abstract interface class PlaceSearchRepository {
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
}

/// No place search: where the app has no key for it (desktop). The form
/// then offers the team's own places only.
class NoPlaceSearch implements PlaceSearchRepository {
  const new();

  @override
  Future<List<FoundPlace>> search(
    String typed, {
    Near? near,
    bool addresses = false,
  }) async => const [];
}
