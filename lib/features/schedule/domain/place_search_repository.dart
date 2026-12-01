import 'package:battleplan/features/schedule/domain/places.dart';

/// Finds places for the event form's Place box (SCHED-3, #145; ARCH §6.16):
/// Google's place search, asked by the app itself, so the places near the
/// person typing come first. Google's terms let the app show what it
/// finds but keep only a place's ID, so that's all a pick saves.
abstract interface class PlaceSearchRepository {
  /// Up to five places for what was [typed] (three letters or more), in
  /// the US and Canada. Throws an `AppFailure` when the search can't be
  /// done: no connection, Google down, or the day's searches used up.
  Future<List<FoundPlace>> search(String typed);
}

/// No place search: where the app has no key for it (desktop). The Place
/// box then offers the team's own places only.
class NoPlaceSearch implements PlaceSearchRepository {
  const new();

  @override
  Future<List<FoundPlace>> search(String typed) async => const [];
}
