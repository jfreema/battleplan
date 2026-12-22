// The minimum app version in the Super Admin Panel (#193, owner's request
// 2026-12-12: "also add ability in super admin section to set minimum app
// version, with a drop-down of known versions. if possible, make it able
// to set minimum versions per platform unless that's a bad idea."; SPEC
// ADMIN-13): a page from Platform settings with a drop-down each for iOS,
// Android and the web, listing the versions people opened lately; raising
// one asks first and says how many people have to update.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/features/admin/domain/min_versions.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _boss = AuthUser(
  uid: 'boss',
  email: 'boss@example.com',
  displayName: 'Bea Boss',
  emailVerified: true,
  isSuperAdmin: true,
);
const _coach = AuthUser(
  uid: 'coach',
  email: 'coach@example.com',
  emailVerified: true,
);

/// Everyone on 1.5.9 or newer, three iPhones still on 1.5.8.
const _settings = MinVersionSettings(
  versions: {
    DevicePlatform.ios: '1.5.9',
    DevicePlatform.android: '1.5.9',
    DevicePlatform.web: '1.5.9',
  },
  choices: {
    DevicePlatform.ios: [
      MinVersionChoice(version: '1.5.11', people: 7),
      MinVersionChoice(version: '1.5.10', people: 4),
      MinVersionChoice(version: '1.5.9', people: 2),
      MinVersionChoice(version: '1.5.8', people: 3),
      MinVersionChoice(version: '0.0.0'),
    ],
    DevicePlatform.android: [
      MinVersionChoice(version: '1.5.12', people: 1),
      MinVersionChoice(version: '1.5.10', people: 5),
      MinVersionChoice(version: '1.5.9'),
      MinVersionChoice(version: '0.0.0'),
    ],
    DevicePlatform.web: [
      MinVersionChoice(version: '1.5.11', people: 9),
      MinVersionChoice(version: '1.5.9'),
      MinVersionChoice(version: '0.0.0'),
    ],
  },
);

void main() {
  Future<FakeAdminRepository> open(
    WidgetTester tester, {
    String path = '/admin/settings/versions',
    AuthUser user = _boss,
    MinVersionSettings settings = _settings,
    Size size = const Size(1280, 2400),
    double textScale = 1,
  }) async {
    final admin = FakeAdminRepository()..minVersionsValue = settings;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: user),
      admin: admin,
      groups: {'a': testGroup('a', 'Thunder')},
      memberships: [testMembership('a', user.uid, role: MemberRole.owner)],
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
    return admin;
  }

  String location(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

  Finder field(DevicePlatform platform) =>
      find.byKey(Key('minVersion-${platform.value}'));

  /// What [platform]'s drop-down shows as picked.
  Finder picked(DevicePlatform platform, String text) =>
      find.descendant(of: field(platform), matching: find.text(text));

  /// Picks the row that reads [text] in [platform]'s drop-down.
  Future<void> pick(
    WidgetTester tester,
    DevicePlatform platform,
    String text,
  ) async {
    await tester.ensureVisible(field(platform));
    await tester.pumpAndSettle();
    await tester.tap(field(platform));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  FilledButton save(WidgetTester tester) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'));

  testWidgets('Platform settings opens the page, under its own Save', (
    tester,
  ) async {
    await open(tester, path: '/admin/settings');
    final link = find.byKey(const Key('minVersions'));
    await tester.ensureVisible(link);
    expect(
      find.descendant(
        of: link,
        matching: find.text('Set the minimum app version'),
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('for iOS, Android and the web each'),
      findsOneWidget,
    );
    // Platform settings' Save doesn't save it, so it sits below.
    expect(
      tester.getTopLeft(link).dy,
      greaterThan(
        tester.getBottomLeft(find.widgetWithText(FilledButton, 'Save')).dy,
      ),
    );
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(location(tester), '/admin/settings/versions');
    expect(field(DevicePlatform.ios), findsOneWidget);
    // Back is to Platform settings.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(location(tester), '/admin/settings');
  });

  testWidgets("shows each platform's minimum, the versions people opened and "
      'who is on an older one', (tester) async {
    final admin = await open(tester);
    // The title bar's is short enough for a phone at large text.
    expect(find.text('Minimum version'), findsOneWidget);
    expect(find.text('Minimum app version'), findsOneWidget);
    expect(
      find.textContaining('sees Update BattlePlan when they open it'),
      findsOneWidget,
    );
    expect(find.textContaining('in the last 30 days. Apps check'), findsOne);
    // The three platforms, as the Dashboard names them, each at 1.5.9.
    for (final (platform, name) in [
      (DevicePlatform.ios, 'iOS'),
      (DevicePlatform.android, 'Android'),
      (DevicePlatform.web, 'Web'),
    ]) {
      expect(
        find.descendant(of: field(platform), matching: find.text(name)),
        findsOneWidget,
      );
    }
    expect(picked(DevicePlatform.ios, '1.5.9 · 2 people'), findsOneWidget);
    expect(picked(DevicePlatform.android, '1.5.9'), findsOneWidget);
    expect(picked(DevicePlatform.web, '1.5.9'), findsOneWidget);
    // Three iPhones are on 1.5.8, under the minimum already.
    expect(
      find.text(
        '3 people opened an older version in the last 30 days and will '
        'have to update.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Nobody opened an older version in the last 30 days.'),
      findsNWidgets(2),
    );
    // Nothing to save yet.
    expect(save(tester).onPressed, isNull);
    // The list: newest first, with the people on each, then no minimum.
    await tester.tap(field(DevicePlatform.ios));
    await tester.pumpAndSettle();
    for (final row in [
      '1.5.11 · 7 people',
      '1.5.10 · 4 people',
      '1.5.9 · 2 people',
      '1.5.8 · 3 people',
      'No minimum',
    ]) {
      expect(find.text(row), findsWidgets, reason: row);
    }
    // Another platform's version isn't offered.
    expect(find.textContaining('1.5.12'), findsNothing);
    expect(admin.savedMinVersions, isEmpty);
  });

  testWidgets('raising a minimum says who has to update and asks first', (
    tester,
  ) async {
    final admin = await open(tester);
    await pick(tester, DevicePlatform.ios, '1.5.11 · 7 people');
    // 1.5.10, 1.5.9 and 1.5.8 are older: 4, 2 and 3 people.
    expect(
      find.text(
        '9 people opened an older version in the last 30 days and will '
        'have to update.',
      ),
      findsOneWidget,
    );
    expect(save(tester).onPressed, isNotNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Raise the minimum version?'), findsOneWidget);
    expect(
      find.textContaining(
        'iOS: 1.5.9 to 1.5.11. 9 people will have to update.',
      ),
      findsOneWidget,
    );
    // Only the platform that's raised is listed.
    expect(find.textContaining('Android: '), findsNothing);
    expect(
      find.textContaining('in the App Store, on Google Play, or live on'),
      findsOneWidget,
    );
    // Cancel saves nothing and keeps what's picked.
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(admin.savedMinVersions, isEmpty);
    expect(picked(DevicePlatform.ios, '1.5.11 · 7 people'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Raise it'));
    await tester.pumpAndSettle();
    expect(admin.savedMinVersions.single, {
      DevicePlatform.ios: '1.5.11',
      DevicePlatform.android: '1.5.9',
      DevicePlatform.web: '1.5.9',
    });
    expect(find.text('Minimum versions saved.'), findsOneWidget);
    // It's the saved minimum now, with nothing left to save.
    expect(picked(DevicePlatform.ios, '1.5.11 · 7 people'), findsOneWidget);
    expect(save(tester).onPressed, isNull);
  });

  testWidgets('raising two at once lists both, and a first minimum reads '
      'from No minimum', (tester) async {
    final admin = await open(
      tester,
      settings: _settings.copyWith(
        versions: {
          DevicePlatform.ios: '1.5.9',
          DevicePlatform.android: '0.0.0',
          DevicePlatform.web: '1.5.9',
        },
      ),
    );
    expect(picked(DevicePlatform.android, 'No minimum'), findsOneWidget);
    expect(find.text('Every version can open the app.'), findsOneWidget);
    await pick(tester, DevicePlatform.android, '1.5.10 · 5 people');
    await pick(tester, DevicePlatform.web, '1.5.11 · 9 people');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'Android: No minimum to 1.5.10. Nobody opened an older version '
        'lately.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Web: 1.5.9 to 1.5.11. Nobody opened an older version lately.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Raise it'));
    await tester.pumpAndSettle();
    expect(admin.savedMinVersions.single, {
      DevicePlatform.ios: '1.5.9',
      DevicePlatform.android: '1.5.10',
      DevicePlatform.web: '1.5.11',
    });
  });

  testWidgets('lowering a minimum, or taking it away, saves without asking', (
    tester,
  ) async {
    final admin = await open(tester);
    await pick(tester, DevicePlatform.ios, '1.5.8 · 3 people');
    await pick(tester, DevicePlatform.web, 'No minimum');
    expect(find.text('Every version can open the app.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Raise the minimum version?'), findsNothing);
    expect(admin.savedMinVersions.single, {
      DevicePlatform.ios: '1.5.8',
      DevicePlatform.android: '1.5.9',
      DevicePlatform.web: '0.0.0',
    });
    expect(find.text('Minimum versions saved.'), findsOneWidget);
    expect(save(tester).onPressed, isNull);
  });

  testWidgets('a save the server refuses says why and reads the minimums '
      'again', (tester) async {
    final admin = await open(tester);
    await pick(tester, DevicePlatform.ios, '1.5.8 · 3 people');
    // Someone raised Android's in the Firebase console meanwhile.
    admin
      ..failWith = const ActionRefused('min-versions-changed')
      ..minVersionsValue = _settings.copyWith(
        versions: {
          DevicePlatform.ios: '1.5.9',
          DevicePlatform.android: '1.5.10',
          DevicePlatform.web: '1.5.9',
        },
      );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The minimum versions changed while you were saving. Look at them '
        'again, then save.',
      ),
      findsOneWidget,
    );
    expect(admin.savedMinVersions, isEmpty);
    // The page shows them as they stand, and the pick is gone.
    expect(picked(DevicePlatform.ios, '1.5.9 · 2 people'), findsOneWidget);
    expect(picked(DevicePlatform.android, '1.5.10 · 5 people'), findsOneWidget);
    expect(save(tester).onPressed, isNull);
  });

  testWidgets("says so when the server isn't allowed to use Remote Config "
      'yet, with nothing to save', (tester) async {
    await open(
      tester,
      settings: const MinVersionSettings(status: MinVersionsStatus.notSetUp),
    );
    expect(
      find.textContaining('Firebase Remote Config Admin role'),
      findsOneWidget,
    );
    expect(find.textContaining('functions-runtime'), findsOneWidget);
    expect(field(DevicePlatform.ios), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Save'), findsNothing);
  });

  testWidgets('says the local emulators have no Remote Config', (tester) async {
    await open(
      tester,
      settings: const MinVersionSettings(status: MinVersionsStatus.unavailable),
    );
    expect(
      find.textContaining("which the local emulators don't have"),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Save'), findsNothing);
  });

  testWidgets("a list the server left a platform's own minimum out of still "
      'shows it', (tester) async {
    await open(
      tester,
      settings: const MinVersionSettings(
        versions: {DevicePlatform.ios: '1.4.0'},
      ),
    );
    expect(picked(DevicePlatform.ios, '1.4.0'), findsOneWidget);
    expect(picked(DevicePlatform.android, 'No minimum'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a phone at large text', (tester) async {
    await open(tester, size: const Size(402, 874), textScale: 1.35);
    expect(tester.takeException(), isNull);
    await pick(tester, DevicePlatform.ios, '1.5.11 · 7 people');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Raise the minimum version?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("isn't there for anyone but a super admin", (tester) async {
    final admin = await open(tester, user: _coach);
    expect(location(tester), isNot('/admin/settings/versions'));
    expect(field(DevicePlatform.ios), findsNothing);
    expect(admin.reads, 0);
  });

  group('who a minimum sends to update', () {
    test('is everyone on a version older than it, on that platform', () {
      expect(_settings.olderPeople(DevicePlatform.ios, '1.5.11'), 9);
      expect(_settings.olderPeople(DevicePlatform.ios, '1.5.9'), 3);
      expect(_settings.olderPeople(DevicePlatform.ios, '1.5.8'), 0);
      expect(_settings.olderPeople(DevicePlatform.ios, '0.0.0'), 0);
      expect(_settings.olderPeople(DevicePlatform.android, '1.5.12'), 5);
      // Compared as versions, not as text: 1.5.10 is newer than 1.5.9.
      expect(_settings.olderPeople(DevicePlatform.android, '1.5.10'), 0);
      expect(_settings.olderPeople(DevicePlatform.web, '1.5.11'), 0);
    });

    test('is nobody where nothing is known', () {
      const none = MinVersionSettings();
      expect(none.olderPeople(DevicePlatform.ios, '9.9.9'), 0);
      expect(none.versionOf(DevicePlatform.ios), noMinimumVersion);
      expect(none.status, MinVersionsStatus.ok);
      expect(none.days, 30);
    });
  });
}
