import 'package:battleplan/app/app_services.dart';
import 'package:battleplan/app/opening_team.dart';
import 'package:battleplan/app/push_handler.dart';
import 'package:battleplan/app/router.dart';
import 'package:battleplan/core/design/app_theme.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/admin/admin.dart';
import 'package:battleplan/features/admin/application/providers.dart'
    show campThemesProvider, themeOverridesProvider;
import 'package:battleplan/features/auth/application/app_open_recorder.dart';
import 'package:battleplan/features/auth/application/session_service.dart';
import 'package:battleplan/features/auth/presentation/verify_email_banner.dart';
import 'package:battleplan/features/notifications/application/icon_number_keeper.dart';
import 'package:battleplan/features/notifications/application/push_registration.dart';
import 'package:battleplan/features/notifications/presentation/push_banner.dart';
import 'package:battleplan/features/schedule/application/providers.dart'
    show viewerTimeZoneProvider;
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The root widget: theme, localization, and the router.
///
/// Dev builds are wrapped in a corner ribbon ("EMU" or "DEV") so they're
/// never mistaken for prod.
class BattleplanApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // App-wide push work (ARCH §6.5): keeping this device registered, and
    // handling taps and foreground pushes.
    ref
      ..watch(pushRegistrationProvider)
      ..watch(pushHandlerProvider)
      // How many answers are waiting, on the app's icon (NOTIF-12).
      ..watch(iconNumberKeeperProvider)
      // Signs out when this account's sessions were ended elsewhere (AUTH-9).
      ..watch(sessionRevocationWatcherProvider)
      // Which app and version this is, on the profile for the Super Admin
      // Panel (#169).
      ..watch(appOpenRecorderProvider)
      // The chat the app opens on, read while my memberships load.
      ..watch(warmOpeningTeamProvider)
      // This device's copy of my team schemes, for a cold start (SET-2).
      ..watch(teamSchemeCacheProvider);
    final banner = ref.watch(appEnvProvider).bannerLabel;
    // The theme editors' colors, in place before any scheme is drawn: the
    // first one's (#82), which only an old pick of a saved theme reads now,
    // and Boot Camp Mix's (#88), which every scheme is drawn in.
    ThemeCatalog.install(ref.watch(themeOverridesProvider));
    ThemeCatalog.installCamp(ref.watch(campThemesProvider));
    final scheme = ref.watch(appSchemeProvider);
    final zone = ref.watch(viewerTimeZoneProvider).value;
    final app = MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      debugShowCheckedModeBanner: false,
      // Open Field in my default color scheme (SET-2), never the system's
      // light or dark mode. A team's screens are in its own (router).
      theme: AppTheme.of(scheme),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(routerProvider),
      // The email verification banner sits above every screen (AUTH-3),
      // the super admins' announcement above it (ADMIN-7), and in-app push
      // banners above that (NOTIF-7).
      // Every time shows in the viewer's zone (SET-7), below all of it.
      builder: (context, child) => ViewerZone(
        zone: zone,
        child: PushBannerHost(
          onOpen: (m) => ref.read(pushHandlerProvider.notifier).open(m),
          child: AnnouncementBanner.wrap(
            VerifyEmailBanner.wrap(
              // The pages get a screen-reader node of their own. Each page's
              // route has a modal barrier whose BlockSemantics hides
              // everything painted before it up to the nearest such node,
              // which was the whole app, banners included, so neither
              // banner was ever read (#33).
              Semantics(
                container: true,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
    if (banner == null) return app;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Banner(
        message: banner,
        location: BannerLocation.topEnd,
        child: app,
      ),
    );
  }
}
