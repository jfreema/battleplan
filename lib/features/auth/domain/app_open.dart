import 'dart:convert';

import 'package:battleplan/core/constants.g.dart';
import 'package:crypto/crypto.dart';

/// Which app this is (#169): the platform, the version from pubspec
/// ("1.5.4"), and the build number ("661", or blank when the platform gave
/// none).
typedef AppRelease = ({DevicePlatform platform, String version, String build});

/// The last time this install saved which app it is on someone's profile
/// (#169): whose, which version and build, when, and the sign-in it was
/// for (the ID token's auth time).
typedef AppOpenRecord = ({
  String uid,
  String version,
  String build,
  DateTime at,
  DateTime? signedInAt,
});

/// The most phones and browsers one profile keeps (#169). Past this, the
/// app deletes the one opened longest ago; the rules allow no more
/// (firestore.rules, appOpenOk).
const int appsKeptMax = 10;

/// How long the same install waits to save it again for the same person,
/// sign-in and build.
const Duration appOpenRefresh = Duration(days: 1);

/// [installId]'s key on the profile: 20 hex digits of a one-way hash, so
/// the profile never holds the ID this install's `devices` doc is kept
/// under, which the rules rely on staying secret (ARCH §6.3).
String appOpenId(String installId) =>
    sha256.convert(utf8.encode('apps:$installId')).toString().substring(0, 20);

/// Whether the rules take [app]: a version of up to four dotted numbers,
/// and a build of digits or none. A build with no version isn't saved.
bool recordable(AppRelease app) =>
    RegExp(r'^[0-9]{1,4}(\.[0-9]{1,4}){0,3}$').hasMatch(app.version) &&
    RegExp(r'^[0-9]{0,9}$').hasMatch(app.build);

/// Whether to save [app] for [uid] now, after [last]: for someone else or
/// a new sign-in ([signedInAt]), at once for a new version or build, and
/// otherwise once a day, or when the device's clock went back past [last].
bool appOpenDue(
  AppOpenRecord? last, {
  required String uid,
  required AppRelease app,
  required DateTime now,
  DateTime? signedInAt,
}) =>
    last == null ||
    last.uid != uid ||
    last.version != app.version ||
    last.build != app.build ||
    (signedInAt != null && signedInAt != last.signedInAt) ||
    last.at.isAfter(now) ||
    now.difference(last.at) >= appOpenRefresh;

/// The entries of [seen] (each install's key, and when it last opened) to
/// delete so that, with [keep] saved, the profile holds no more than
/// [appsKeptMax]: those opened longest ago, and one with no time first.
List<String> appOpensToDrop(
  Map<String, DateTime?> seen, {
  required String keep,
}) {
  final others = [
    for (final e in seen.entries)
      if (e.key != keep) e,
  ];
  final excess = others.length + 1 - appsKeptMax;
  if (excess <= 0) return const [];
  others.sort((a, b) {
    final (x, y) = (a.value, b.value);
    if (x == null || y == null) return x == y ? 0 : (x == null ? -1 : 1);
    return x.compareTo(y);
  });
  return [for (final e in others.take(excess)) e.key];
}
