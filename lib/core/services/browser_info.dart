/// What the app needs to know about the browser it runs in, and the one
/// thing it asks of it, [reload]. Web only; on phones and in tests every
/// answer is "no" and a reload does nothing (ARCH §5.2 rule 8).
abstract interface class BrowserInfo {
  /// True in a browser tab. Widgets ask this instead of checking `kIsWeb`
  /// (ARCH §5.2 rule 8): web has no swipe-to-reply or double-tap love, opens
  /// links instead of dialing, and downloads photos.
  bool get isWeb;

  /// True on an iPhone or iPad browser tab, where web push works only once
  /// the app is added to the Home Screen (NOTIF-9).
  bool get pushNeedsHomeScreen;

  /// True in a phone or tablet's browser (iPhone, iPad, Android), where
  /// the app can be installed, so an invite offers Open in app (INV-7).
  bool get onPhone;

  /// Loads the page again, which brings the newest web app: Hosting tells
  /// browsers never to reuse `/app` without asking (firebase.json). It's
  /// what Update does on the web when this build is too old (#186).
  void reload();
}

/// Not a browser, or one without quirks the app cares about.
class PlainBrowserInfo implements BrowserInfo {
  const new();

  @override
  bool get isWeb => false;

  @override
  bool get pushNeedsHomeScreen => false;

  @override
  bool get onPhone => false;

  @override
  void reload() {}
}
