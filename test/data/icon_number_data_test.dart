// Data-layer tests (SPEC §8.1): the number on an iPhone's icon (#228).
import 'package:battleplan/features/notifications/data/apple_icon_number.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_functions.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('app.getbattleplan/notification_answers');
  late List<(String, Object?)> calls;

  setUp(() {
    calls = [];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      calls.add((c.method, c.arguments));
      return null;
    });
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
  });

  test('asks the server how many are waiting, and tells the phone', () async {
    final functions = FakeFunctions({
      'answersWaiting': (_) => {'waiting': 3},
    });
    final icon = AppleIconNumber(functions, emulatorHost: 'localhost');
    expect(icon.shown, isTrue);
    await icon.start();
    await icon.show(await icon.waiting());
    expect(calls, [('start', 'localhost'), ('setNumber', 3)]);
    expect(functions.calls, [('answersWaiting', null)]);
    await AppleIconNumber(functions).start();
    expect(calls.last, ('start', null));
  });

  test('Android and the web have no number of ours', () async {
    const none = NoIconNumber();
    expect(none.shown, isFalse);
    await none.start();
    await none.show(3);
    expect(await none.waiting(), 0);
    expect(calls, isEmpty);
  });
}
