import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/url_cache.dart';
import 'package:battleplan/features/auth/domain/app_open.dart';
import 'package:battleplan/features/auth/domain/user_profile.dart';
import 'package:battleplan/features/auth/domain/user_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Reads `users/{uid}` from Firestore and writes it through the
/// `ensureUserProfile` callable.
class FirestoreUserRepository implements UserRepository {
  new(this._db, this._functions, this._storage);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseStorage _storage;
  final _urls = UrlCache();

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection(Collections.users).doc(uid);

  @override
  Stream<UserProfile?> watchProfile(String uid) => _db
      .collection(Collections.users)
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? userProfileFromFirestore(s.id, s.data()!) : null);

  @override
  Future<void> ensureProfile({
    String? displayName,
    bool finishSetup = false,
    bool signInChosen = false,
  }) async {
    try {
      await _functions.httpsCallable('ensureUserProfile').call<void>({
        if (signInChosen) 'signInChosen': true,
        if (finishSetup)
          'setup': {
            'displayName': displayName,
            'confirmAdult': true,
            'acceptTerms': true,
          },
      });
    } on FirebaseFunctionsException catch (e) {
      // Signups, or this way of signing in, turned off (#206): the app
      // signs out and says so.
      if (e.code == 'failed-precondition') {
        if (switchedOffFrom(e.message) case final off?) throw off;
      }
      final message = serverMessage(e.message);
      throw switch (e.code) {
        'invalid-argument' => InvalidInput(message),
        'unauthenticated' => Unauthenticated(message),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Future<void> updateDisplayName(String uid, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 50) {
      throw const InvalidInput('Names are 1 to 50 characters.');
    }
    return _update(uid, {
      'displayName': trimmed,
      'displayNameLower': trimmed.toLowerCase(),
    });
  }

  @override
  Future<void> setColorScheme(String uid, TeamScheme scheme) =>
      _update(uid, {'colorScheme': scheme.value});

  @override
  Future<void> setAvatarColor(String uid, AvatarColor color) =>
      _update(uid, {'avatarColor': color.value});

  @override
  Future<void> setTimeZone(String uid, String? zone) =>
      _update(uid, {'timeZone': zone});

  @override
  Future<void> setPhone(String uid, String? phone) {
    final trimmed = phone?.trim() ?? '';
    if (trimmed.isNotEmpty &&
        (!RegExp('[0-9]').hasMatch(trimmed) ||
            trimmed.length > Limits.contactPhoneMax)) {
      throw const InvalidInput(
        'A phone number has a digit, up to 30 characters.',
      );
    }
    return _update(uid, {'phone': trimmed.isEmpty ? null : trimmed});
  }

  @override
  Future<void> setNotificationPref(
    String uid,
    NotificationPref pref, {
    required bool enabled,
  }) => _update(uid, {'notificationPrefs.${pref.value}': enabled});

  @override
  Future<void> uploadPhoto(String uid, Uint8List jpegBytes) async {
    final previous = (await _doc(uid).get()).data()?['photoPath'] as String?;
    // The crop step (SET-1) makes a PNG; the picker alone makes a JPEG.
    final png = isPng(jpegBytes);
    final path =
        'users/$uid/avatar/${DateTime.now().millisecondsSinceEpoch}'
        '.${png ? 'png' : 'jpg'}';
    try {
      await _storage
          .ref(path)
          .putData(
            jpegBytes,
            SettableMetadata(contentType: png ? 'image/png' : 'image/jpeg'),
          );
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'unauthorized' => PermissionDenied(e.code),
        'retry-limit-exceeded' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
    await _update(uid, {'photoPath': path});
    if (previous != null && previous != path) {
      await _storage.ref(previous).delete().catchError((Object _) {});
    }
  }

  @override
  Future<void> removePhoto(String uid) async {
    final previous = (await _doc(uid).get()).data()?['photoPath'] as String?;
    await _update(uid, {'photoPath': null});
    if (previous != null) {
      await _storage.ref(previous).delete().catchError((Object _) {});
    }
  }

  /// Reads the profile's entries first, to know which are the oldest. A
  /// write of its own, without updatedAt, which the rules allow apart from
  /// the profile's fields (appOpenOk).
  @override
  Future<void> recordAppOpen(
    String uid, {
    required String id,
    required AppRelease app,
  }) async {
    try {
      final apps = (await _doc(uid).get()).data()?['apps'];
      final seen = <String, DateTime?>{
        if (apps is Map)
          for (final e in apps.entries)
            '${e.key}': switch (e.value) {
              {'at': final Timestamp at} => at.toDate(),
              _ => null,
            },
      };
      final opened = {
        'id': id,
        'platform': app.platform.value,
        'version': app.version,
        'build': app.build,
        'at': FieldValue.serverTimestamp(),
      };
      await _doc(uid).update(<Object, Object?>{
        'app': opened,
        FieldPath(['apps', id]): opened,
        for (final old in appOpensToDrop(seen, keep: id))
          FieldPath(['apps', old]): FieldValue.delete(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<String?> photoUrl(String path) => _urls.get(path, () async {
    try {
      return await _storage.ref(path).getDownloadURL();
    } on FirebaseException {
      return null;
    }
  });
}

extension on FirestoreUserRepository {
  Future<void> _update(String uid, Map<String, Object?> fields) async {
    try {
      await _doc(uid)
          .update({...fields, 'updatedAt': FieldValue.serverTimestamp()});
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }
}

DateTime? _date(Object? v) => v is Timestamp ? v.toDate() : null;

UserProfile userProfileFromFirestore(String uid, Map<String, dynamic> d) =>
    UserProfile(
      uid: uid,
      displayName: d['displayName'] as String? ?? '',
      status: UserStatus.tryParse(d['status'] as String?) ?? UserStatus.active,
      email: d['email'] as String?,
      photoPath: d['photoPath'] as String?,
      themeMode:
          ThemePreference.tryParse(d['themeMode'] as String?) ??
          ThemePreference.system,
      colorScheme: TeamScheme.tryParse(d['colorScheme'] as String?),
      avatarColor: AvatarColor.tryParse(d['avatarColor'] as String?),
      timeZone: switch (d['timeZone']) {
        final String zone when zone.isNotEmpty => zone,
        _ => null,
      },
      phone: switch (d['phone']) {
        final String phone when phone.trim().isNotEmpty => phone.trim(),
        _ => null,
      },
      signInMethods: [
        for (final m in (d['signInMethods'] as List?) ?? const []) '$m',
      ],
      adultConfirmedAt: _date(d['adultConfirmedAt']),
      acceptedTermsAt: _date(d['acceptedTermsAt']),
      chooseSignIn: d['chooseSignIn'] == true,
      sessionsRevokedAt: _date(d['sessionsRevokedAt']),
      notificationPrefs: notificationPrefsFromFirestore(d['notificationPrefs']),
    );

/// The switches that are set. Before New events and Event changes were
/// split, one `events` key covered both, so an old `events: false` turns
/// both off until either is set on its own.
Map<NotificationPref, bool> notificationPrefsFromFirestore(Object? raw) {
  if (raw is! Map) return const {};
  final legacyEvents = raw['events'];
  return {
    if (legacyEvents is bool) ...{
      NotificationPref.eventsNew: legacyEvents,
      NotificationPref.eventsChanged: legacyEvents,
    },
    for (final MapEntry(:key, :value) in raw.entries)
      if (NotificationPref.tryParse('$key') case final pref? when value is bool)
        pref: value,
  };
}

/// Whether [bytes] start with the PNG signature.
bool isPng(Uint8List bytes) =>
    bytes.length > 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;
