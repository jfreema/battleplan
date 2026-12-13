import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:freezed_annotation/freezed_annotation.dart' show immutable;

/// The places a team's events have been at, for the event form's Place box
/// to offer again (#139, owner's request 2026-12-01: "save previous
/// locations+addresses, and make them available to re-select in the
/// location box"). They're read from the events themselves, so every place
/// already used is there and nothing new is stored: each place and address
/// once, whatever its capitals or spacing, the most used first, and among
/// those used as often the one used latest.
///
/// A place used without its address counts toward the same place with one
/// (its most used address), so "Riverside Park" isn't offered twice, once
/// bare. A place keeps the Google Maps pin it had the last time it was
/// used with one (#145), so picking it pins the event there again.
List<EventLocation> placesOf(Iterable<Event> events) {
  final found = <String, _Used>{};
  for (final e in events) {
    final place = e.location;
    if (place == null) continue;
    final name = _tidy(place.name);
    final address = _tidy(place.address);
    if (name.isEmpty && address.isEmpty) continue;
    final key = '${name.toLowerCase()}\n${address.toLowerCase()}';
    final used = found.putIfAbsent(
      key,
      () => _Used(EventLocation(name: name, address: address), e.startAt),
    );
    used.count++;
    // As it was written the last time, with the last pin it had.
    final pin = used.place.placeId;
    if (!e.startAt.isBefore(used.last)) {
      used
        ..last = e.startAt
        ..place = EventLocation(
          name: name,
          address: address,
          placeId: place.placeId ?? pin,
        );
    } else if (pin == null && place.placeId != null) {
      used.place = used.place.copyWith(placeId: place.placeId);
    }
  }
  int byUse(_Used a, _Used b) {
    final count = b.count.compareTo(a.count);
    return count != 0 ? count : b.last.compareTo(a.last);
  }

  // A name used bare goes to that name's most used address.
  for (final bare in found.values.toList()) {
    if (bare.place.name.isEmpty || bare.place.address.isNotEmpty) continue;
    final name = bare.place.name.toLowerCase();
    final withAddress = [
      for (final u in found.values)
        if (u.place.address.isNotEmpty && u.place.name.toLowerCase() == name) u,
    ]..sort(byUse);
    if (withAddress.isEmpty) continue;
    final keep = withAddress.first..count += bare.count;
    if (bare.last.isAfter(keep.last)) keep.last = bare.last;
    found.remove('$name\n');
  }
  return [for (final u in found.values.toList()..sort(byUse)) u.place];
}

/// A place Google's search found for what was typed (#145, #164): its
/// Google place ID, its name, and the rest of its line ("Sullivan Road,
/// Baton Rouge, LA, USA"), as Google sends them, to show; how far it is
/// from where the search was asked near, when it was asked near
/// somewhere; and whether it's a street address rather than a named place.
///
/// Only the ID is saved, with one exception Google's terms make: a street
/// address someone typed ahead and picked is theirs to keep ([line]).
@immutable
class FoundPlace {
  const new({
    required this.placeId,
    required this.name,
    this.detail = '',
    this.meters,
    this.isAddress = false,
  });

  final String placeId;
  final String name;
  final String detail;

  /// How far it is, in meters, when the search was asked near somewhere.
  final int? meters;

  /// A street address ("11526 Sullivan Road"), not a school or a park.
  final bool isAddress;

  /// The whole line: "11526 Sullivan Road, Central, LA", with the country
  /// left off the end, since the search only looks in the US and Canada.
  String get line {
    final whole = detail.isEmpty ? name : '$name, $detail';
    return whole.replaceFirst(RegExp(r',\s*(USA|Canada)$'), '');
  }

  @override
  bool operator ==(Object other) =>
      other is FoundPlace &&
      other.placeId == placeId &&
      other.name == name &&
      other.detail == detail &&
      other.meters == meters &&
      other.isAddress == isAddress;

  @override
  int get hashCode => Object.hash(placeId, name, detail, meters, isAddress);

  @override
  String toString() => 'FoundPlace($placeId, $name, $detail)';
}

/// The address Google has for a pinned place right now (#165): the whole
/// of it, "10200 E Brookside Dr, Baton Rouge, LA 70818", which the event's
/// page and the form show, and the short one the server sends with it,
/// "10200 E Brookside Dr, Baton Rouge", which the cards showed until they
/// lost their addresses (#188, #196). It's asked for each time the app is
/// opened, shown with Google's name beside it, and never saved: Google's
/// terms let an app keep a place's ID, not its address (D94, D99).
@immutable
class PlaceAddress {
  const new({required this.full, this.short = ''});

  final String full;

  /// Without the state and ZIP; empty when Google sends none.
  final String short;

  /// The short one, or the whole of it when there's no short one.
  String get brief => short.isEmpty ? full : short;

  @override
  bool operator ==(Object other) =>
      other is PlaceAddress && other.full == full && other.short == short;

  @override
  int get hashCode => Object.hash(full, short);

  @override
  String toString() => 'PlaceAddress($full)';
}

/// The place ID to ask Google the address of, for [location] (#165): its
/// pin, when the coach hasn't typed an address of their own, which always
/// comes first. Null when there's nothing to ask.
String? placeIdToLookUp(EventLocation? location) =>
    location != null && location.address.trim().isEmpty
    ? location.placeId
    : null;

/// Somewhere to search near: a latitude and a longitude.
typedef Near = ({double lat, double lng});

/// The [places] to offer for what's [typed] in the Place box, at most
/// [max]: all of them, in order, while it's empty, and otherwise the ones
/// with it in their name or address, those whose name starts with it
/// first. A place just as typed isn't offered when it's the only one: it's
/// already there.
List<EventLocation> matchingPlaces(
  List<EventLocation> places,
  String typed, {
  int max = 6,
}) {
  final q = _tidy(typed).toLowerCase();
  if (q.isEmpty) return places.take(max).toList();
  final starts = <EventLocation>[];
  final has = <EventLocation>[];
  for (final p in places) {
    final name = p.name.toLowerCase();
    if (name.startsWith(q)) {
      starts.add(p);
    } else if (name.contains(q) || p.address.toLowerCase().contains(q)) {
      has.add(p);
    }
  }
  return [...starts, ...has].take(max).toList();
}

/// Whether what's [typed] in the Address box looks like the start of a
/// street address, worth asking Google to finish (#164): a house number
/// and the first letters of a street, "11526 Su". Anything else is left
/// alone, so a P.O. box or "behind the church" costs no search.
bool startsAnAddress(String typed) =>
    RegExp(r'^\d+[A-Za-z]?\s+\S{2,}').hasMatch(typed.trim());

String _tidy(String text) => text.trim().replaceAll(RegExp(r'\s+'), ' ');

class _Used {
  new(this.place, this.last);

  EventLocation place;
  DateTime last;
  int count = 0;
}
