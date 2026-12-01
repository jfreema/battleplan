/// Which Firebase project and app ID a build talks to (ARCH §5.7).
enum AppFlavor { dev, prod }

/// Where the app runs, for Google's place search keys (#145).
enum PlacesPlatform { web, ios, android }

/// Build-time environment, chosen by the entry point (`main_dev.dart`,
/// `main_prod.dart`) and `--dart-define=USE_EMULATORS=true`.
class AppEnv {
  const new({required this.flavor, required this.useEmulators});

  final AppFlavor flavor;

  /// Talk to the local Emulator Suite instead of a cloud project.
  final bool useEmulators;

  bool get isProd => flavor == AppFlavor.prod;

  /// Sign in with Apple (AUTH-1, roadmap task 109): on in dev and on the
  /// emulators, and in prod while [appleSignInInProd] is on.
  bool get appleSignIn => !isProd || appleSignInInProd;

  /// On since prod's Firebase project got Apple's Services ID and key
  /// (2026-10-17, ARCH §6.1). Turning it off hides Apple in prod again, so
  /// prod never shows a button that can't work.
  static const appleSignInInProd = true;

  /// The project's web OAuth client ("Web client (auto created by Google
  /// Service)"), which Android's own Google sign-in asks for an ID token
  /// for, so Firebase accepts it (AUTH-1, ARCH §6.1). Not a secret: it's in
  /// every google-services.json. Null on the emulators, whose fake Google
  /// page needs Firebase's own flow.
  String? get googleServerClientId => useEmulators
      ? null
      : switch (flavor) {
          AppFlavor.dev =>
            '814215990622-eaimmmv1ki0luj2dbr9gucd6f8lqr84f'
                '.apps.googleusercontent.com',
          AppFlavor.prod =>
            '628123687470-5ean303f7qcev52tbg9hqjmrul2f5qi9'
                '.apps.googleusercontent.com',
        };

  /// Google's place search key for [platform] (#145, ARCH §6.16), or null
  /// where there's none (desktop). Not secrets, like Firebase's own: each
  /// works only for Places API (New), only from this flavor's website or
  /// app (an HTTP referrer, an iOS bundle ID, an Android package and
  /// signing certificate), and each project's searches are capped at
  /// Google, 320 a day in prod and 30 in dev. The emulators use dev's.
  String? placesApiKey(PlacesPlatform platform) => switch ((flavor, platform)) {
    (AppFlavor.prod, PlacesPlatform.web) =>
      'AIzaSyDLi07f0wrBMbYLXglSeEKSUnfnmOoOJ4s',
    (AppFlavor.prod, PlacesPlatform.ios) =>
      'AIzaSyAk7-Zd5OMZGYCoVR4Se4MJZYb1VvMTPDw',
    (AppFlavor.prod, PlacesPlatform.android) =>
      'AIzaSyCQL-DaXoag9SGADViacY9j7fBQM6MWaxY',
    (AppFlavor.dev, PlacesPlatform.web) =>
      'AIzaSyAJS8V95hhj3B9raxAmVZpr5M_EFx4tGU8',
    (AppFlavor.dev, PlacesPlatform.ios) =>
      'AIzaSyD3sFrlDLbEtW-Y7JUJFAik0Qqavcv4I3w',
    (AppFlavor.dev, PlacesPlatform.android) =>
      'AIzaSyAyuM8Z5eZjvFf7uixL3pH2iljno8r0a5s',
  };

  /// The app's ID on iPhone and Android, which Google's iOS and Android
  /// keys check (`ios/Runner.xcodeproj`, `android/app/build.gradle.kts`).
  String get appId => isProd ? 'app.getbattleplan' : 'app.getbattleplan.dev';

  /// Shown as a small banner so dev builds are never mistaken for prod.
  String? get bannerLabel => switch ((flavor, useEmulators)) {
    (AppFlavor.prod, _) => null,
    (AppFlavor.dev, true) => 'EMU',
    (AppFlavor.dev, false) => 'DEV',
  };
}
