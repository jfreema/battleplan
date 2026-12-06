import 'dart:async';

import 'package:battleplan/core/logging.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/domain/app_open.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_open_recorder.g.dart';

/// Saves on the person's profile which app this is, its version and build,
/// and when (#169), for the Super Admin Panel's users list and Versions in
/// use (ADMIN-1, ADMIN-4): right after they sign in, at once for a new
/// version or build, and otherwise on start or return to the app at most
/// daily. Only once their account is set up (the terms accepted, AUTH-5).
/// Started from app.dart; a failed write is tried again on the next start
/// or return.
@Riverpod(keepAlive: true)
class AppOpenRecorder extends _$AppOpenRecorder {
  /// A write on its way: a return to the app meanwhile starts no other.
  bool _writing = false;

  @override
  void build() {
    final uid = ref.watch(authUserProvider.select((a) => a.value?.uid));
    final setUp = ref.watch(
      myProfileProvider.select(
        (p) => p.value != null && p.value!.uid == uid && !p.value!.needsSetup,
      ),
    );
    if (uid == null || !setUp) return;
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(_record(uid)),
    );
    ref.onDispose(lifecycle.dispose);
    unawaited(_record(uid));
  }

  Future<void> _record(String uid) async {
    final user = ref.read(authUserProvider).value;
    if (!ref.mounted || _writing || user?.uid != uid) return;
    final app = ref.read(thisAppProvider);
    if (!recordable(app)) return;
    final prefs = ref.read(localPrefsRepositoryProvider);
    final now = DateTime.now();
    final due = appOpenDue(
      prefs.appOpenRecord,
      uid: uid,
      app: app,
      now: now,
      signedInAt: user?.authTime,
    );
    if (!due) return;
    _writing = true;
    try {
      await ref
          .read(userRepositoryProvider)
          .recordAppOpen(uid, id: appOpenId(prefs.installId), app: app);
      await prefs.setAppOpenRecord((
        uid: uid,
        version: app.version,
        build: app.build,
        at: now,
        signedInAt: user?.authTime,
      ));
    } on Object catch (e) {
      Log.warn('Could not save which app this is', e);
    } finally {
      _writing = false;
    }
  }
}
