import 'package:battleplan/features/schedule/domain/device_location.dart';
import 'package:battleplan/features/schedule/domain/places.dart';
import 'package:geolocator/geolocator.dart';

/// Where the device is, from the system's location service (SCHED-3,
/// #164; ARCH §6.16): the phone's, or the browser's. Only its rough
/// location is asked for, and only while the app is in use; what comes
/// back is rounded before anything else sees it.
class GeolocatorDeviceLocation implements DeviceLocation {
  const new({this.geolocator, this.clock});

  /// A test's own; otherwise the platform's.
  final GeolocatorPlatform? geolocator;

  /// A test's clock; otherwise the device's.
  final DateTime Function()? clock;

  /// How old the last place the system knew can be and still count as
  /// where the device is, so a coach who has since driven to an away
  /// game is found again.
  static const fresh = Duration(hours: 1);

  GeolocatorPlatform get _geo => geolocator ?? GeolocatorPlatform.instance;

  /// A rough fix is enough, and shouldn't keep a search waiting.
  static const _settings = LocationSettings(
    accuracy: LocationAccuracy.low,
    timeLimit: Duration(seconds: 8),
  );

  @override
  Future<LocationAccess> access() async {
    try {
      if (!await _geo.isLocationServiceEnabled()) return LocationAccess.no;
      return _access(await _geo.checkPermission());
    } on Object {
      // A browser with no location, or a platform with no service.
      return LocationAccess.no;
    }
  }

  @override
  Future<Near?> ask() async {
    try {
      if (!await _geo.isLocationServiceEnabled()) return null;
      var permission = await _geo.checkPermission();
      if (_access(permission) == LocationAccess.canAsk) {
        permission = await _geo.requestPermission();
      }
      if (_access(permission) != LocationAccess.allowed) return null;
      return await _fix();
    } on Object {
      return null;
    }
  }

  @override
  Future<Near?> where() async {
    try {
      if (await access() != LocationAccess.allowed) return null;
      return await _fix();
    } on Object {
      return null;
    }
  }

  /// The last place the system knew, when that's [fresh], since it's
  /// there at once; else where the device is now; and when no fix comes
  /// in time, the last place however old, which still beats a guess from
  /// the connection.
  Future<Near?> _fix() async {
    Position? last;
    try {
      last = await _geo.getLastKnownPosition();
    } on Object {
      // The web has no last place.
    }
    final now = (clock ?? DateTime.now)();
    if (last != null && now.difference(last.timestamp).abs() <= fresh) {
      return roughly(last.latitude, last.longitude);
    }
    try {
      final at = await _geo.getCurrentPosition(locationSettings: _settings);
      return roughly(at.latitude, at.longitude);
    } on Object {
      if (last == null) rethrow;
      return roughly(last.latitude, last.longitude);
    }
  }

  static LocationAccess _access(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccess.allowed,
        // A browser that can't say whether it's allowed can still ask.
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAccess.canAsk,
        LocationPermission.deniedForever => LocationAccess.no,
      };
}
