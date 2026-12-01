import 'package:battleplan/features/schedule/domain/event.dart';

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
/// bare.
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
    // As it was written the last time.
    if (!e.startAt.isBefore(used.last)) {
      used
        ..last = e.startAt
        ..place = EventLocation(name: name, address: address);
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

/// Where OpenStreetMap says whose its places are, which the credit under
/// found places opens (#140): its data is free to use and keep, with that
/// credit.
final Uri openStreetMapCredit = Uri.https(
  'www.openstreetmap.org',
  '/copyright',
);

/// A place the search service found for what was typed (#140): its name,
/// its address on one line, and where it is, when the service says.
typedef FoundPlace = ({String name, String address, double? lat, double? lng});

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

/// The address among the team's [places], the most used first, that says
/// where the team plays, for a search to look near (#140): the first with
/// a ZIP or postal code, or a state after its town ("…, Baton Rouge, LA").
/// "100 River Rd" alone could be anywhere, so it's passed over. Null when
/// no address says.
String? nearAddressOf(List<EventLocation> places) {
  final whole = RegExp(
    r'\b\d{5}(-\d{4})?\b|,\s*[A-Za-z]{2}\b|\b[A-Za-z]\d[A-Za-z] ?\d[A-Za-z]\d\b',
  );
  for (final place in places) {
    if (whole.hasMatch(place.address)) return place.address;
  }
  return null;
}

String _tidy(String text) => text.trim().replaceAll(RegExp(r'\s+'), ' ');

class _Used {
  new(this.place, this.last);

  EventLocation place;
  DateTime last;
  int count = 0;
}
