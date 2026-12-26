import 'dart:async';

import 'package:battleplan/core/logging.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/notifications/application/providers.dart';
import 'package:battleplan/features/notifications/domain/push_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'icon_number_keeper.g.dart';

/// Keeps the number on BattlePlan's icon right (#228, NOTIF-12). Pushes
/// change it while the app is closed; this asks the server on start and on
/// return to the app, for whatever a push missed, and takes the number off
/// when nobody is signed in. Started from app.dart.
@Riverpod(keepAlive: true)
class IconNumberKeeper extends _$IconNumberKeeper {
  /// Going back and forth between apps asks only this often.
  static const askAgainAfter = Duration(minutes: 5);

  DateTime? _askedAt;

  @override
  void build() {
    final icon = ref.watch(iconNumberProvider);
    if (!icon.shown) return;
    _askedAt = null;
    unawaited(_try(icon.start));
    final auth = ref.watch(
      authUserProvider.select(
        (a) => (settled: a.hasValue || a.hasError, uid: a.value?.uid),
      ),
    );
    if (auth.uid == null) {
      if (auth.settled) unawaited(_try(() => icon.show(0)));
      return;
    }
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(_refresh()),
    );
    ref.onDispose(lifecycle.dispose);
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final now = DateTime.now();
    final last = _askedAt;
    if (last != null && now.difference(last) < askAgainAfter) return;
    _askedAt = now;
    final uid = ref.read(authUserProvider).value?.uid;
    // Without permission the icon can't have a number.
    final allowed = await ref.read(pushRepositoryProvider).permissionStatus();
    if (!ref.mounted) return;
    if (allowed != PushPermission.authorized) {
      // They may allow it any moment.
      _askedAt = null;
      return;
    }
    final icon = ref.read(iconNumberProvider);
    final done = await _try(() async {
      final waiting = await icon.waiting();
      // Signed out meanwhile, or someone else is in.
      if (!ref.mounted || ref.read(authUserProvider).value?.uid != uid) return;
      await icon.show(waiting);
    });
    if (!done) _askedAt = null;
  }

  /// Best effort: the next push or return to the app puts it right.
  Future<bool> _try(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on Object catch (e) {
      Log.warn("Could not update the icon's number", e);
      return false;
    }
  }
}
