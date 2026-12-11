import 'package:battleplan/core/services/link_opener.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:url_launcher/url_launcher.dart';

/// `url_launcher` behind [LinkOpener].
class UrlLauncherLinkOpener implements LinkOpener {
  const new({this.launch = _launch});

  /// Hands a link to the system; tests bring their own.
  final Future<bool> Function(Uri uri) launch;

  /// False where nothing on the device opens [uri]. iOS and the web answer
  /// false themselves; url_launcher on Android throws instead
  /// (`ACTIVITY_NOT_FOUND`), as for the Google Play app's `market://` link
  /// on a phone without Google Play, and that's false here too, so a caller
  /// can say so or try another link (#186).
  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launch(uri);
    } on PlatformException {
      return false;
    }
  }

  /// In the app that owns the link (the browser, the mail app, a store),
  /// never in a web view inside BattlePlan.
  static Future<bool> _launch(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
