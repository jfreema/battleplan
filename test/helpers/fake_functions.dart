import 'package:cloud_functions/cloud_functions.dart';

/// Answers a callable: return its data, or throw a
/// [FirebaseFunctionsException] to fail it.
typedef CallableHandler = Object? Function(Object? data);

/// A [FirebaseFunctions] for data-layer tests (SPEC §8.1): records every
/// call and answers from [handlers].
///
/// The server's callables that run one of several ops, `{op, data}`
/// (#54: the Super Admin Panel's `admin` and `backups`, and the invites'
/// `invites`), are recorded and answered as the op, `admin.dashboard`,
/// with the op's own data, so a test reads like a call to that op. [sent] keeps what was
/// really sent.
class FakeFunctions implements FirebaseFunctions {
  new([Map<String, CallableHandler>? handlers]) : handlers = handlers ?? {};

  /// The callables that take `{op, data}`.
  static const opCallables = {'admin', 'backups', 'invites'};

  final Map<String, CallableHandler> handlers;

  /// Refuses the way the web SDK does, with the HTTP status after the
  /// server's message ("too-many-pins [400]").
  bool web = false;

  /// Every call, in order: the callable's name (or `callable.op`) and the
  /// data sent (the op's own).
  final calls = <(String, Object?)>[];

  /// Every call as it was sent: the callable's name and its data.
  final sent = <(String, Object?)>[];

  /// The data of the last call to [name].
  Object? lastData(String name) => calls.lastWhere((c) => c.$1 == name).$2;

  /// Makes [name] fail with [code].
  void fail(String name, String code, [String message = 'refused']) =>
      handlers[name] = (_) =>
          throw FirebaseFunctionsException(code: code, message: message);

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _FakeCallable(this, name);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCallable implements HttpsCallable {
  new(this._functions, this._name);

  final FakeFunctions _functions;
  final String _name;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    _functions.sent.add((_name, parameters));
    var name = _name;
    Object? data = parameters;
    if (FakeFunctions.opCallables.contains(_name) &&
        parameters is Map &&
        parameters['op'] is String) {
      name = '$_name.${parameters['op']}';
      data = parameters['data'];
    }
    _functions.calls.add((name, data));
    final handler = _functions.handlers[name];
    // Unanswered: null, or an empty map where the caller needs one.
    final Object? result;
    try {
      result = handler != null
          ? handler(data)
          : (null is T ? null : <String, dynamic>{});
    } on FirebaseFunctionsException catch (e) {
      if (!_functions.web) rethrow;
      throw FirebaseFunctionsException(
        code: e.code,
        message: '${e.message} [400]',
        details: e.details,
      );
    }
    return _FakeResult<T>(result as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResult<T> implements HttpsCallableResult<T> {
  new(this.data);

  @override
  final T data;
}
