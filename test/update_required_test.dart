// The screen an app too old to run shows (ARCH §9, #186): Remote Config's
// min_supported_version is past this build, nothing else opens, and its one
// button, Update, goes where the newer app is: BattlePlan's listing in
// Google Play on Android, in the App Store on iPhone and iPad, and the page
// loaded again on the web.
import 'package:battleplan/app/app_services.dart';
import 'package:battleplan/app/services/url_launcher_link_opener.dart';
import 'package:battleplan/app/update_required_screen.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/links.dart';
import 'package:battleplan/core/services/remote_config.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _coach = AuthUser(
  uid: 'coach',
  email: 'coach@example.com',
  emailVerified: true,
);

/// Remote Config with the oldest app allowed at [minSupportedVersion]. The
/// tests' app is 1.0.0 (pumpApp).
class _Floor implements RemoteConfig {
  new(this.minSupportedVersion);

  @override
  String minSupportedVersion;

  @override
  Future<void> refresh() async {}
}

/// A phone that opens only the links [opens] says it can, and answers false
/// for the rest, as [UrlLauncherLinkOpener] does. [opened] is every link it
/// was asked to open, in order, whether or not it could.
class _Phone extends FakeLinkOpener {
  new({required this.opens});

  final bool Function(Uri uri) opens;

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return opens(uri);
  }
}

void main() {
  // A tap that misses the button fails the test rather than testing nothing.
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

  /// The coach's app, 1.0.0, with the oldest one allowed at [floor].
  Future<_Floor> pump(
    WidgetTester tester, {
    String floor = '2.0.0',
    FakeAuthRepository? auth,
    FakeLinkOpener? links,
    FakeBrowserInfo browser = const FakeBrowserInfo(),
  }) async {
    final config = _Floor(floor);
    await pumpApp(
      tester,
      auth: auth ?? FakeAuthRepository(user: _coach),
      groups: {'a': testGroup('a', 'Thunder')},
      memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
      browser: browser,
      linkOpener: links,
      overrides: [remoteConfigProvider.overrideWithValue(config)],
    );
    return config;
  }

  GoRouter router(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Navigator).first));

  final update = find.widgetWithText(FilledButton, 'Update');

  group('too old to run (ARCH §9)', () {
    testWidgets('an app older than the oldest one allowed shows only Update '
        'BattlePlan, with Update, wherever it goes', (tester) async {
      await pump(tester);
      expect(find.byType(UpdateRequiredScreen), findsOneWidget);
      expect(find.text('Update BattlePlan'), findsOneWidget);
      expect(
        find.text(
          'This version is no longer supported. Update to keep using '
          'BattlePlan.',
        ),
        findsOneWidget,
      );
      expect(update, findsOneWidget);
      expect(find.text('Thunder'), findsNothing);

      // No way around it: every address comes back here.
      router(tester).go('/teams');
      await tester.pumpAndSettle();
      expect(find.byType(UpdateRequiredScreen), findsOneWidget);
      router(tester).go('/g/a/chat');
      await tester.pumpAndSettle();
      expect(find.byType(UpdateRequiredScreen), findsOneWidget);
    });

    testWidgets('signed out too, ahead of sign-in', (tester) async {
      await pump(tester, auth: FakeAuthRepository());
      expect(find.byType(UpdateRequiredScreen), findsOneWidget);
      expect(update, findsOneWidget);
    });

    testWidgets('the oldest one allowed itself runs, and so does a newer '
        'one', (tester) async {
      await pump(tester, floor: '1.0.0');
      expect(find.byType(UpdateRequiredScreen), findsNothing);
      await pump(tester, floor: '0.9.12');
      expect(find.byType(UpdateRequiredScreen), findsNothing);
    });

    testWidgets('once the app is new enough, the screen gives way to the '
        'app: a browser that loaded the page again is still at its '
        'address', (tester) async {
      final config = await pump(tester);
      expect(find.byType(UpdateRequiredScreen), findsOneWidget);
      // The newer web app, loaded at /app/update-required.
      config.minSupportedVersion = '1.0.0';
      router(tester).go('/update-required');
      await tester.pumpAndSettle();
      expect(find.byType(UpdateRequiredScreen), findsNothing);
      expect(router(tester).state.uri.path, isNot('/update-required'));
      expect(find.text('Thunder'), findsWidgets);
    });

    testWidgets('Update is big enough to tap, labeled, and readable', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrast));
      handle.dispose();
    });
  });

  group('Update (#186)', () {
    testWidgets(
      "on Android it opens BattlePlan's listing in the Google Play app, "
      'and nothing else',
      (tester) async {
        final phone = _Phone(opens: (_) => true);
        await pump(tester, links: phone);
        await tester.tap(update);
        await tester.pumpAndSettle();
        expect(phone.opened, [LinkService.googlePlayApp]);
        expect(
          phone.opened.single.toString(),
          'market://details?id=app.getbattleplan',
        );
        expect(find.byType(SnackBar), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets("an Android phone that can't open the Google Play app gets the "
        "listing's web page", (tester) async {
      final phone = _Phone(opens: (uri) => uri.scheme == 'https');
      await pump(tester, links: phone);
      await tester.tap(update);
      await tester.pumpAndSettle();
      expect(phone.opened, [
        LinkService.googlePlayApp,
        LinkService.googlePlayListing,
      ]);
      expect(
        phone.opened.last.toString(),
        'https://play.google.com/store/apps/details?id=app.getbattleplan',
      );
      expect(find.byType(SnackBar), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'an Android phone that can open neither is told where to look',
      (tester) async {
        final phone = _Phone(opens: (_) => false);
        await pump(tester, links: phone);
        await tester.tap(update);
        await tester.pumpAndSettle();
        expect(phone.opened, hasLength(2));
        expect(
          find.text(
            "Couldn't open Google Play. Search for BattlePlan there to "
            'update.',
          ),
          findsOneWidget,
        );
        // Still there to try again.
        expect(update, findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'on an iPhone or iPad it opens the App Store listing, and never '
      'Google Play',
      (tester) async {
        final phone = _Phone(opens: (_) => true);
        await pump(tester, links: phone);
        await tester.tap(update);
        await tester.pumpAndSettle();
        expect(phone.opened, [LinkService.appStoreListing]);
        expect(
          phone.opened.single.toString(),
          'https://apps.apple.com/app/id6823884728',
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "an iPhone that can't open the App Store is told where to look",
      (tester) async {
        final phone = _Phone(opens: (_) => false);
        await pump(tester, links: phone);
        await tester.tap(update);
        await tester.pumpAndSettle();
        expect(phone.opened, [LinkService.appStoreListing]);
        expect(
          find.text(
            "Couldn't open the App Store. Search for BattlePlan there to "
            'update.',
          ),
          findsOneWidget,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'on the web it loads the page again, whatever the device, and opens '
      'no store',
      (tester) async {
        var reloads = 0;
        final phone = _Phone(opens: (_) => true);
        await pump(
          tester,
          links: phone,
          browser: FakeBrowserInfo(isWeb: true, onReload: () => reloads++),
        );
        await tester.tap(update);
        await tester.pumpAndSettle();
        expect(reloads, 1);
        expect(phone.opened, isEmpty);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );

    testWidgets(
      "a computer's own build, which has no store, has no button",
      (tester) async {
        await pump(tester);
        expect(find.byType(UpdateRequiredScreen), findsOneWidget);
        expect(update, findsNothing);
        expect(find.byType(FilledButton), findsNothing);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      }),
    );
  });

  group('UrlLauncherLinkOpener', () {
    test('a link nothing on an Android phone opens is false, not the '
        "plugin's exception, so Update can try the next one", () async {
      final opener = UrlLauncherLinkOpener(
        launch: (uri) => throw PlatformException(
          code: 'ACTIVITY_NOT_FOUND',
          message: 'No Activity found to handle intent { $uri }',
        ),
      );
      expect(await opener.open(LinkService.googlePlayApp), isFalse);
    });

    test('what the system answers is passed on', () async {
      final asked = <Uri>[];
      final opener = UrlLauncherLinkOpener(
        launch: (uri) async {
          asked.add(uri);
          return uri.scheme == 'https';
        },
      );
      expect(await opener.open(LinkService.googlePlayListing), isTrue);
      expect(await opener.open(LinkService.googlePlayApp), isFalse);
      expect(asked, [LinkService.googlePlayListing, LinkService.googlePlayApp]);
    });
  });
}
