import 'package:battleplan/features/schedule/domain/places.dart';

/// Whether the app may ask where the device is.
enum LocationAccess {
  /// Allowed: [DeviceLocation.where] answers without asking anyone.
  allowed,

  /// Not asked yet, or not allowed this time: [DeviceLocation.ask] can ask.
  canAsk,

  /// Turned down for good, switched off, or not something this device
  /// does: nothing to ask.
  no,
}

/// Roughly where the device is, for the place search to put what's nearby
/// first (SCHED-3, #164; ARCH §6.16). Asked only when someone taps Find
/// places near me, and then used only for searching: it goes to Google
/// with what's typed, rounded to about half a mile, and nowhere else. It's
/// never saved.
abstract interface class DeviceLocation {
  Future<LocationAccess> access();

  /// Asks to use the device's location, with the system's own question
  /// when it hasn't been answered, and gives where it is, rounded; null
  /// when it's turned down or can't be found.
  Future<Near?> ask();

  /// Where the device is, rounded, when that's already allowed; null
  /// otherwise, without asking anyone.
  Future<Near?> where();
}

/// No device location: desktop, and tests that don't care.
class NoDeviceLocation implements DeviceLocation {
  const new();

  @override
  Future<LocationAccess> access() async => LocationAccess.no;

  @override
  Future<Near?> ask() async => null;

  @override
  Future<Near?> where() async => null;
}

/// [lat] and [lng] to two decimal places, about half a mile: near enough
/// to find what's close, and no nearer than that.
Near roughly(double lat, double lng) => (
  lat: (lat * 100).roundToDouble() / 100,
  lng: (lng * 100).roundToDouble() / 100,
);
