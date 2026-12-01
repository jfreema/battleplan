import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/schedule/domain/places.dart';

/// A point on the map: degrees north and east.
typedef PlacePoint = ({double lat, double lng});

/// A search's places, and where it looked first, to send with the next
/// search so it doesn't have to be worked out again.
typedef PlaceSearchResult = ({List<FoundPlace> places, PlacePoint? near});

/// Finds places for the event form's Place box (SCHED-3, #140) through the
/// `searchPlaces` callable (ARCH §6.16): OpenStreetMap's places, whose
/// names and addresses may be saved on an event. Members of the team; the
/// server limits each person's searches an hour and everyone's a day.
abstract interface class PlaceSearchRepository {
  /// Up to five places for what was [typed] (three letters or more), the
  /// ones near [near] first, or else near where [nearText], an address the
  /// team has been to, is found. Throws an `AppFailure` when the search
  /// can't be done: no connection, the service down, or the limits used up.
  Future<PlaceSearchResult> search(
    GroupId groupId,
    String typed, {
    PlacePoint? near,
    String? nearText,
  });
}
