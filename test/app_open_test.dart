// Saving which app this is on the profile (#169), for the Super Admin
// Panel's users list and Versions in use (ADMIN-1, ADMIN-4).
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/version.dart';
import 'package:battleplan/features/auth/domain/app_open.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

void main() {
  const installId = 'test-install-0000000000000';
  const android = (
    platform: DevicePlatform.android,
    version: '1.0.0',
    build: '1',
  );
  final signedIn = DateTime.utc(2026, 12, 6, 9);
  final coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
    authTime: signedIn,
  );

  /// The app goes to the background and comes back.
  Future<void> leaveAndReturn(WidgetTester tester) async {
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pumpAndSettle();
  }

  /// A record of a save [age] ago for [uid], of [version], after [signedIn].
  AppOpenRecord saved(
    Duration age, {
    String uid = 'coach',
    String version = '1.0.0',
    String build = '1',
  }) => (
    uid: uid,
    version: version,
    build: build,
    at: DateTime.now().subtract(age),
    signedInAt: signedIn,
  );

  group('the app saves which it is (#169)', () {
    testWidgets('on start, once the account is set up: the app, its version '
        "and build, under a hash of the install's ID", (tester) async {
      final users = FakeUserRepository();
      final prefs = await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        users: users,
      );
      expect(users.appOpens, [
        (uid: 'coach', id: appOpenId(installId), app: android),
      ]);
      expect(prefs.appOpenRecord?.uid, 'coach');
      expect(prefs.appOpenRecord?.version, '1.0.0');
      expect(prefs.appOpenRecord?.build, '1');
      expect(prefs.appOpenRecord?.signedInAt, signedIn);
    });

    testWidgets('at most daily: not on a return the same day, and again a day '
        'later', (tester) async {
      final users = FakeUserRepository();
      final prefs = FakeLocalPrefs()
        ..appOpenRecord = saved(const Duration(hours: 3));
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        users: users,
        prefs: prefs,
      );
      expect(users.appOpens, isEmpty);
      await leaveAndReturn(tester);
      expect(users.appOpens, isEmpty);
      prefs.appOpenRecord = saved(const Duration(days: 1, minutes: 1));
      await leaveAndReturn(tester);
      expect(users.appOpens, hasLength(1));
      // Saved again just now, so the next return doesn't.
      await leaveAndReturn(tester);
      expect(users.appOpens, hasLength(1));
    });

    testWidgets('at once on a new version or build', (tester) async {
      for (final last in [
        saved(const Duration(hours: 1), version: '0.9.0'),
        saved(const Duration(hours: 1), build: '0'),
      ]) {
        final users = FakeUserRepository();
        await pumpApp(
          tester,
          auth: FakeAuthRepository(user: coach),
          users: users,
          prefs: FakeLocalPrefs()..appOpenRecord = last,
        );
        expect(users.appOpens.single.app, android);
      }
    });

    testWidgets('always right after a sign-in, or for someone else', (
      tester,
    ) async {
      for (final (last, who) in [
        // The last save was for an earlier sign-in.
        (
          (
            uid: 'coach',
            version: '1.0.0',
            build: '1',
            at: DateTime.now().subtract(const Duration(minutes: 5)),
            signedInAt: DateTime.utc(2026, 12),
          ),
          coach,
        ),
        // Someone else's.
        (saved(const Duration(minutes: 5), uid: 'sam'), coach),
      ]) {
        final users = FakeUserRepository();
        final prefs = await pumpApp(
          tester,
          auth: FakeAuthRepository(user: who),
          users: users,
          prefs: FakeLocalPrefs()..appOpenRecord = last,
        );
        expect(users.appOpens.single.uid, 'coach');
        expect(prefs.appOpenRecord?.signedInAt, signedIn);
      }
    });

    testWidgets('not before setup, and then at once', (tester) async {
      final users = FakeUserRepository(needsSetup: true);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        users: users,
      );
      expect(users.appOpens, isEmpty);
      users
        ..needsSetup = false
        ..changed();
      await tester.pumpAndSettle();
      expect(users.appOpens, hasLength(1));
    });

    testWidgets('nothing signed out, or for a build with no version', (
      tester,
    ) async {
      final users = FakeUserRepository();
      await pumpApp(tester, auth: FakeAuthRepository(), users: users);
      expect(users.appOpens, isEmpty);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        users: users,
        build: const AppBuild(version: '', number: '', commit: ''),
      );
      expect(users.appOpens, isEmpty);
    });

    testWidgets('a save that fails is tried again on return', (tester) async {
      final users = FakeUserRepository()..appOpenError = const Offline('x');
      final prefs = await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        users: users,
      );
      expect(users.appOpens, isEmpty);
      expect(prefs.appOpenRecord, isNull);
      users.appOpenError = null;
      await leaveAndReturn(tester);
      expect(users.appOpens, hasLength(1));
      expect(prefs.appOpenRecord, isNotNull);
    });
  });

  group('helpers', () {
    test("an install's key is 20 hex digits of a hash, never the ID", () {
      final key = appOpenId(installId);
      expect(key, matches(RegExp(r'^[0-9a-f]{20}$')));
      expect(appOpenId(installId), key);
      expect(appOpenId('another-install-000000000'), isNot(key));
      expect(installId, isNot(contains(key)));
    });

    test('saves only what the rules take', () {
      AppRelease app(String version, String build) =>
          (platform: DevicePlatform.ios, version: version, build: build);
      for (final ok in [app('1.5.4', '661'), app('1.5.4', ''), app('2', '1')]) {
        expect(recordable(ok), isTrue, reason: '$ok');
      }
      for (final bad in [
        app('', ''),
        app('1.5.4-beta', '1'),
        app('1.2.3.4.5', '1'),
        app('1.5.4', '66a'),
        app('1.5.4', '1234567890'),
      ]) {
        expect(recordable(bad), isFalse, reason: '$bad');
      }
    });

    test('is due for someone else, a sign-in, a new build, or a day on', () {
      final now = DateTime(2026, 12, 6, 12);
      bool due(AppOpenRecord? last, {DateTime? signedInAt}) => appOpenDue(
        last,
        uid: 'coach',
        app: android,
        now: now,
        signedInAt: signedInAt ?? signedIn,
      );
      AppOpenRecord last({
        String uid = 'coach',
        String build = '1',
        Duration age = const Duration(hours: 2),
        DateTime? signedInAt,
      }) => (
        uid: uid,
        version: '1.0.0',
        build: build,
        at: now.subtract(age),
        signedInAt: signedInAt ?? signedIn,
      );
      expect(due(null), isTrue);
      expect(due(last()), isFalse);
      expect(due(last(uid: 'sam')), isTrue);
      expect(due(last(build: '2')), isTrue);
      expect(due(last(signedInAt: DateTime.utc(2026))), isTrue);
      expect(due(last(age: const Duration(hours: 23))), isFalse);
      expect(due(last(age: const Duration(days: 1))), isTrue);
      // The device's clock went back past the last save.
      expect(due(last(age: const Duration(hours: -1))), isTrue);
    });

    test('drops the ones opened longest ago, past $appsKeptMax', () {
      final day = DateTime(2026, 11);
      Map<String, DateTime?> seen(int n) => {
        for (var i = 0; i < n; i++) 'k$i': day.add(Duration(days: i)),
      };
      expect(appOpensToDrop(seen(9), keep: 'new'), isEmpty);
      // The same install again, among ten.
      expect(appOpensToDrop(seen(10), keep: 'k3'), isEmpty);
      // A new one: the oldest goes.
      expect(appOpensToDrop(seen(10), keep: 'new'), ['k0']);
      // One with no time goes first; more than one past the most.
      expect(appOpensToDrop({...seen(11), 'odd': null}, keep: 'new'), [
        'odd',
        'k0',
        'k1',
      ]);
    });
  });
}
