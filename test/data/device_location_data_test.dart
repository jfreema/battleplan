// Where the device is, from the system's location service (SPEC SCHED-3,
// #164; ARCH §6.16): what's allowed, the system's question, a rough fix
// rounded to about half a mile, and nothing when it's off or turned down.
import 'package:battleplan/features/schedule/data/geolocator_device_location.dart';
import 'package:battleplan/features/schedule/domain/device_location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

/// The system's location service, in memory.
class _Geo extends GeolocatorPlatform {
  bool serviceOn = true;
  LocationPermission permission = LocationPermission.denied;

  /// What the person answers when asked.
  LocationPermission answer = LocationPermission.whileInUse;
  int asked = 0;

  /// The last place the system knew; the web has none and throws.
  Position? last;
  bool lastThrows = false;
  Position? now;
  LocationSettings? settings;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceOn;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    asked++;
    return permission = answer;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async {
    if (lastThrows) throw UnsupportedError('getLastKnownPosition');
    return last;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    settings = locationSettings;
    final at = now;
    if (at == null) throw const LocationServiceDisabledException();
    return at;
  }
}

/// Noon on the test's day, which is when its fixes are from unless they
/// say otherwise.
final _noon = DateTime.utc(2026, 12, 5, 12);

Position _at(double lat, double lng, {DateTime? at}) => Position(
  latitude: lat,
  longitude: lng,
  timestamp: at ?? _noon,
  accuracy: 2000,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  test('what may be asked: allowed, not asked yet, or never', () async {
    final geo = _Geo();
    final location = GeolocatorDeviceLocation(
      geolocator: geo,
      clock: () => _noon,
    );
    for (final (permission, access) in [
      (LocationPermission.whileInUse, LocationAccess.allowed),
      (LocationPermission.always, LocationAccess.allowed),
      (LocationPermission.denied, LocationAccess.canAsk),
      // A browser that can't say can still ask.
      (LocationPermission.unableToDetermine, LocationAccess.canAsk),
      (LocationPermission.deniedForever, LocationAccess.no),
    ]) {
      geo.permission = permission;
      expect(await location.access(), access, reason: '$permission');
    }
    // Location switched off for the whole device, or a device with none
    // (#168): Android installs the app on those too.
    geo
      ..permission = LocationPermission.whileInUse
      ..serviceOn = false;
    expect(await location.access(), LocationAccess.no);
    expect(await location.where(), isNull);
    expect(await location.ask(), isNull);
  });

  test("asking puts the system's question once, and gives a rough fix, "
      'rounded to two places', () async {
    final geo = _Geo()..now = _at(30.547812, -91.036944);
    final location = GeolocatorDeviceLocation(
      geolocator: geo,
      clock: () => _noon,
    );
    // Not allowed yet: nothing without asking.
    expect(await location.where(), isNull);
    expect(geo.asked, 0);
    expect(await location.ask(), (lat: 30.55, lng: -91.04));
    expect(geo.asked, 1);
    // A rough fix is all that's asked for, and it doesn't wait long.
    expect(geo.settings?.accuracy, LocationAccuracy.low);
    expect(geo.settings?.timeLimit, const Duration(seconds: 8));
    // Allowed now: no more questions.
    expect(await location.where(), (lat: 30.55, lng: -91.04));
    expect(await location.ask(), (lat: 30.55, lng: -91.04));
    expect(geo.asked, 1);
  });

  test('the last place the system knew is used while it is fresh, an old '
      "one only when no fix comes, and a browser's lack of one doesn't "
      'matter', () async {
    final geo = _Geo()
      ..permission = LocationPermission.whileInUse
      ..last = _at(
        30.4401,
        -91.1899,
        at: _noon.subtract(const Duration(minutes: 59)),
      )
      ..now = _at(30.547812, -91.036944);
    final location = GeolocatorDeviceLocation(
      geolocator: geo,
      clock: () => _noon,
    );
    // Within the hour: there at once.
    expect(await location.where(), (lat: 30.44, lng: -91.19));
    expect(geo.settings, isNull);
    // From this morning, before the drive to the away game: look again.
    geo.last = _at(
      32.7767,
      -96.797,
      at: _noon.subtract(const Duration(hours: 5)),
    );
    expect(await location.where(), (lat: 30.55, lng: -91.04));
    // No fix in time: the old place beats the connection's guess.
    geo.now = null;
    expect(await location.where(), (lat: 32.78, lng: -96.8));
    // The web has no last place.
    geo
      ..last = null
      ..lastThrows = true
      ..now = _at(30.547812, -91.036944);
    expect(await location.where(), (lat: 30.55, lng: -91.04));
    expect(GeolocatorDeviceLocation.fresh, const Duration(hours: 1));
  });

  test('turned down, or nowhere to be found: nothing', () async {
    final geo = _Geo()..answer = LocationPermission.deniedForever;
    final location = GeolocatorDeviceLocation(
      geolocator: geo,
      clock: () => _noon,
    );
    expect(await location.ask(), isNull);
    expect(geo.asked, 1);
    // Never asked again.
    expect(await location.ask(), isNull);
    expect(geo.asked, 1);
    expect(await location.access(), LocationAccess.no);
    // Allowed, but no fix comes.
    geo.permission = LocationPermission.whileInUse;
    expect(await location.where(), isNull);
    expect(await location.ask(), isNull);
  });

  test('with no location, nothing is asked and nothing is found', () async {
    const none = NoDeviceLocation();
    expect(await none.access(), LocationAccess.no);
    expect(await none.ask(), isNull);
    expect(await none.where(), isNull);
  });

  test('roughly: two decimal places, about half a mile', () {
    expect(roughly(30.547812, -91.036944), (lat: 30.55, lng: -91.04));
    expect(roughly(-33.8688, 151.2093), (lat: -33.87, lng: 151.21));
    expect(roughly(0, 0), (lat: 0.0, lng: 0.0));
  });
}
