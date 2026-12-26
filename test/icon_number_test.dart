// The number on BattlePlan's icon (#228, NOTIF-12): how many answers are
// waiting, put right when the app is opened.
import 'dart:async';

import 'package:battleplan/features/notifications/domain/push_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart';

void main() {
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

  testWidgets('shows what the server counts on start, and asks again on '
      'return at most every five minutes', (tester) async {
    final icon = FakeIconNumber(count: 3);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      iconNumber: icon,
    );
    expect(icon.number, 3);
    expect(icon.starts, greaterThan(0));
    expect(icon.asked, 1);
    icon.count = 1;
    await leaveAndReturn(tester);
    expect(icon.asked, 1);
    expect(icon.number, 3);
  });

  testWidgets('asks again on return when it could not the last time', (
    tester,
  ) async {
    final icon = FakeIconNumber(count: 2)..fail = true;
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      iconNumber: icon,
    );
    // Nothing is known, so what's there stays.
    expect(icon.number, isNull);
    icon.fail = false;
    await leaveAndReturn(tester);
    expect(icon.number, 2);
  });

  testWidgets('asks nothing without permission, until it is given', (
    tester,
  ) async {
    final icon = FakeIconNumber(count: 2);
    final push = FakePushRepository(permission: PushPermission.denied);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      push: push,
      iconNumber: icon,
    );
    expect(icon.asked, 0);
    push.permission = PushPermission.authorized;
    await leaveAndReturn(tester);
    expect(icon.number, 2);
  });

  testWidgets('comes off signed out, even with a count on its way', (
    tester,
  ) async {
    final icon = FakeIconNumber(count: 4)..hold = Completer<void>();
    final auth = FakeAuthRepository(user: coach);
    await pumpApp(tester, auth: auth, iconNumber: icon);
    expect(icon.asked, 1);
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(icon.number, 0);
    icon.hold!.complete();
    await tester.pumpAndSettle();
    expect(icon.number, 0);
  });

  testWidgets('Android and the web ask for none', (tester) async {
    final icon = FakeIconNumber(shown: false, count: 4);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      iconNumber: icon,
    );
    expect([icon.starts, icon.asked, icon.number], [0, 0, null]);
  });
}
