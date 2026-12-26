import 'package:battleplan/features/notifications/domain/icon_number.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/services.dart';

/// The icon's number on iPhone and iPad, through
/// ios/Runner/NotificationAnswers.swift.
class AppleIconNumber implements IconNumber {
  const new(this._functions, {this.emulatorHost});

  final FirebaseFunctions _functions;

  /// Where the emulators are, for an answer given with the app closed.
  /// Null with the real Firebase.
  final String? emulatorHost;

  static const _channel = MethodChannel(
    'app.getbattleplan/notification_answers',
  );

  @override
  bool get shown => true;

  @override
  Future<void> start() => _channel.invokeMethod<void>('start', emulatorHost);

  @override
  Future<int> waiting() async {
    final reply = await _functions
        .httpsCallable('answersWaiting')
        .call<Object?>();
    return ((reply.data! as Map)['waiting'] as num).toInt();
  }

  @override
  Future<void> show(int number) =>
      _channel.invokeMethod<void>('setNumber', number);
}

/// Android and the web, which keep no number of ours.
class NoIconNumber implements IconNumber {
  const new();

  @override
  bool get shown => false;

  @override
  Future<void> start() async {}

  @override
  Future<int> waiting() async => 0;

  @override
  Future<void> show(int number) async {}
}
