import 'dart:async';
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/live_pages.dart';
import 'package:battleplan/core/url_cache.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/group_repository.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/domain/season.dart';
import 'package:battleplan/features/groups/domain/team_palette.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Owns `groups` (ARCH §5.2 collection ownership).
class FirestoreGroupRepository implements GroupRepository {
  new(this._db, this._functions, this._storage, {this.currentUid});

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseStorage _storage;

  /// Who's signed in, to tag the logo and chat background they upload so
  /// Media can say who added them (STORE-5).
  final String? Function()? currentUid;

  SettableMetadata _jpeg() => SettableMetadata(
    contentType: 'image/jpeg',
    customMetadata: switch (currentUid?.call()) {
      final uid? => {'uploadedBy': uid},
      null => null,
    },
  );

  @override
  Future<GroupId> createGroup({
    required String name,
    required Sport sport,
    required String timeZone,
    GroupKind kind = GroupKind.team,
    String? color,
    String? description,
    String? requestId,
  }) async {
    try {
      final result = await _functions
          .httpsCallable('createGroup')
          .call<Map<String, dynamic>>({
            'name': name,
            if (kind != GroupKind.team) 'kind': kind.value,
            'sport': sport.value,
            'timeZone': timeZone,
            'color': ?color,
            if (description != null && description.isNotEmpty)
              'description': description,
            'requestId': ?requestId,
          });
      return GroupId(result.data['groupId'] as String);
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch ((e.code, message)) {
        ('failed-precondition', 'email-not-verified') => EmailNotVerified(
          message,
        ),
        ('failed-precondition', 'too-many-teams') => TooManyTeams(message),
        ('resource-exhausted', _) => RateLimited(message),
        ('permission-denied', _) => PermissionDenied(message),
        ('invalid-argument', _) => InvalidInput(message),
        ('unavailable' || 'deadline-exceeded', _) => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Future<GroupId> openDirectChat(UserId other) async {
    try {
      final result = await _functions
          .httpsCallable('openDirectChat')
          .call<Map<String, dynamic>>({'uid': other.value});
      return GroupId(result.data['groupId'] as String);
    } on FirebaseFunctionsException catch (e) {
      // A kill switch a super admin turned on (#206).
      if (e.code == 'failed-precondition') {
        if (switchedOffFrom(e.message) case final off?) throw off;
      }
      final message = serverMessage(e.message);
      throw switch (e.code) {
        'failed-precondition' || 'invalid-argument' => InvalidInput(message),
        'permission-denied' => PermissionDenied(message),
        'resource-exhausted' => RateLimited(message),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Future<void> updateGroup(
    GroupId id, {
    String? name,
    Sport? sport,
    String? color,
    String? description,
    String? timeZone,
    GroupSettings? settings,
  }) async {
    final trimmed = name?.trim();
    try {
      await _db.collection(Collections.groups).doc(id.value).update({
        if (trimmed != null) ...{
          'name': trimmed,
          'nameLower': trimmed.toLowerCase(),
        },
        'sport': ?sport?.value,
        'color': ?color,
        'description': ?description?.trim(),
        'timeZone': ?timeZone,
        if (settings != null) 'settings': settingsToFirestore(settings),
        'updatedAt': FieldValue.serverTimestamp(),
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
  Future<String> uploadLogoFile(GroupId id, Uint8List jpegBytes) async {
    final path =
        'groups/${id.value}/avatar/${DateTime.now().millisecondsSinceEpoch}.jpg';
    try {
      await _storage.ref(path).putData(jpegBytes, _jpeg());
      return path;
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'unauthorized' || 'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> uploadLogo(GroupId id, Uint8List jpegBytes) async {
    final path = await uploadLogoFile(id, jpegBytes);
    try {
      await _db.collection(Collections.groups).doc(id.value).update({
        'photoPath': path,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'unauthorized' || 'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> updateChatTheme(GroupId id, ChatTheme theme) async {
    // "Team color" is saved as itself, not a copy of today's color (#34).
    String? hex(int? argb) => switch (argb) {
      null => null,
      chatBubbleTeamColor => chatBubbleTeamValue,
      _ =>
        '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
    };
    try {
      await _db.collection(Collections.groups).doc(id.value).update({
        'chatTheme': {
          'bubbleColor': hex(theme.bubbleColor),
          'background': theme.background.name,
          'backgroundPath': theme.backgroundPath,
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> updateColorScheme(GroupId id, TeamScheme? scheme) async {
    try {
      await _db.collection(Collections.groups).doc(id.value).update({
        // None: System default (#73), which the rules take as a delete.
        'colorScheme': scheme?.value ?? FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> setFeature(
    GroupId id,
    TeamFeature feature, {
    required bool on,
  }) async {
    try {
      // One field, top-level (TEAM-17): nothing else on the team changes,
      // and nothing in the feature is touched either way.
      await _db.collection(Collections.groups).doc(id.value).update({
        feature.field: on,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> setDuesAsFees(GroupId id, {required bool on}) async {
    try {
      // Top-level, like the features it's beside (TEAM-17). Only a word:
      // nothing in Dues changes (#241).
      await _db.collection(Collections.groups).doc(id.value).update({
        'duesAsFees': on,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> setHidePastReminders(GroupId id, {required bool on}) async {
    try {
      // Top-level, like the features (TEAM-17): older builds write
      // settings whole and would drop it. The server hides or shows the
      // team's past reminders as it changes (#190).
      await _db.collection(Collections.groups).doc(id.value).update({
        'hidePastReminders': on,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> setCoachesRsvp(GroupId id, {required bool on}) async {
    final ref = _db.collection(Collections.groups).doc(id.value);
    try {
      // Top-level too, for the same reason (#199). The first time it's
      // turned on, the time goes with it (coachesRsvpSince), which the
      // rules let be set once: a coach's answer counts from then on, and
      // turning it off and on again keeps the answers given in between.
      // Read in the same transaction, so two admins turning it on at once
      // don't both try to set it.
      await _db.runTransaction<void>((tx) async {
        final since = (await tx.get(ref)).data()?['coachesRsvpSince'];
        tx.update(ref, {
          'coachesRsvp': on,
          if (on && since == null)
            'coachesRsvpSince': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  /// Through the server (#208), which checks the plan and audits it: the
  /// rules let no client write `specialScheme`.
  @override
  Future<void> setSpecialScheme(GroupId id, TeamScheme? scheme) => _call(
    'setTeamSpecialScheme',
    {'groupId': id.value, 'scheme': scheme?.value},
  );

  @override
  Future<void> setPesterMode(GroupId id, {required bool on}) =>
      _setPester(id, {'pesterMode': on});

  @override
  Future<void> setPesterDays(GroupId id, int days) =>
      _setPester(id, {'pesterDays': days});

  @override
  Future<void> setPesterHours(GroupId id, int hours) =>
      _setPester(id, {'pesterHours': hours});

  /// Writes one of Pester mode's fields (#202): top-level, like the other
  /// switches, for the same reason. The rules take them only from a team
  /// on the plan that has it; the server's hourly job reads them, so a
  /// change counts from its next run.
  Future<void> _setPester(GroupId id, Map<String, Object> fields) async {
    try {
      await _db.collection(Collections.groups).doc(id.value).update({
        ...fields,
        'updatedAt': FieldValue.serverTimestamp(),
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
  Future<void> setNotGoingAlertHours(GroupId id, int hours) async {
    try {
      // Top-level too, for the same reason (#197). The server reads it as
      // each answer comes in; nothing already sent changes.
      await _db.collection(Collections.groups).doc(id.value).update({
        'notGoingAlertHours': hours,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> updateNewMemberNotificationLevel(
    GroupId id,
    NotificationLevel level,
  ) async {
    try {
      // Top-level, not in settings, which older builds write whole and
      // would drop (like colorScheme, ARCH D71).
      await _db.collection(Collections.groups).doc(id.value).update({
        'newMemberNotificationLevel': level.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<String> uploadChatBackground(GroupId id, Uint8List jpegBytes) async {
    final path =
        'groups/${id.value}/theme/${DateTime.now().millisecondsSinceEpoch}.jpg';
    try {
      await _storage.ref(path).putData(jpegBytes, _jpeg());
      return path;
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'unauthorized' || 'permission-denied' => PermissionDenied(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> transferOwnership(GroupId id, UserId newOwner) =>
      _call('transferOwnership', {'groupId': id.value, 'uid': newOwner.value});

  @override
  Future<void> leave(GroupId id) => _call('leaveGroup', {'groupId': id.value});

  @override
  Future<void> setArchived(GroupId id, {required bool archived}) =>
      _call('archiveGroup', {'groupId': id.value, 'archived': archived});

  @override
  Future<void> convertToTeam(GroupId id, Sport sport) =>
      _call('convertToTeam', {'groupId': id.value, 'sport': sport.value});

  @override
  Future<NewSeason> startNewSeason(
    GroupId id, {
    required String name,
    required SeasonChoices choices,
    String? requestId,
  }) async {
    try {
      final result = await _functions
          .httpsCallable(
            'startNewSeason',
            // A big team, its files with it, can take minutes; the server
            // allows nine.
            options: HttpsCallableOptions(timeout: const Duration(minutes: 9)),
          )
          .call<Map<String, dynamic>>({
            'groupId': id.value,
            'name': name,
            'players': choices.players,
            'staff': choices.staff,
            'members': choices.members,
            'documents': choices.documents,
            'plays': choices.plays,
            'ledgerBalance': choices.ledgerBalance,
            'requestId': ?requestId,
          });
      return (
        groupId: GroupId(result.data['groupId'] as String),
        leftOut: (result.data['leftOut'] as num?)?.toInt() ?? 0,
      );
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch ((e.code, message)) {
        ('failed-precondition', 'email-not-verified') => EmailNotVerified(
          message,
        ),
        ('failed-precondition', 'too-many-teams') => TooManyTeams(message),
        ('failed-precondition', 'team-archived') => PermissionDenied(message),
        ('resource-exhausted', _) => RateLimited(message),
        ('permission-denied', _) => PermissionDenied(message),
        ('invalid-argument', _) => InvalidInput(message),
        ('unavailable' || 'deadline-exceeded', _) => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Future<void> deleteGroup(GroupId id, String confirmName) => _call(
    'deleteGroup',
    {'groupId': id.value, 'confirmName': confirmName},
    // A big team can take minutes; the server allows nine (TEAM-9).
    timeout: const Duration(minutes: 9),
  );

  @override
  Future<void> setStorageQuota(GroupId id, int? quotaMb) => _call('admin', {
    'op': 'setGroupQuota',
    'data': {'groupId': id.value, 'quotaMb': quotaMb},
  });

  Future<void> _call(
    String name,
    Map<String, Object?> data, {
    Duration? timeout,
  }) async {
    try {
      await _functions
          .httpsCallable(
            name,
            options: timeout == null
                ? null
                : HttpsCallableOptions(timeout: timeout),
          )
          .call<void>(data);
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      throw switch ((e.code, message)) {
        ('failed-precondition', 'owner-must-transfer') => OwnerMustTransfer(
          message,
        ),
        ('invalid-argument', _) => InvalidInput(message),
        ('permission-denied', _) => PermissionDenied(message),
        ('not-found', _) => NotFound(message),
        ('unavailable' || 'deadline-exceeded', _) => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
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

  /// Logo and background links, kept for the run (ARCH §5.6).
  final _urls = UrlCache();

  @override
  Stream<Group?> watchGroup(GroupId id) => _db
      .collection(Collections.groups)
      .doc(id.value)
      .snapshots()
      .map((s) => s.exists ? groupFromFirestore(s.id, s.data()!) : null)
      // A team you can no longer read (removed, suspended) reads as gone.
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (error, stack, sink) => _isPermissionDenied(error)
              ? sink.add(null)
              : sink.addError(error, stack),
        ),
      );
}

/// Owns `groupMembers`. Role and removal changes go through callables.
class FirestoreMemberRepository implements MemberRepository {
  new(this._db, this._functions);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  @override
  Stream<List<Membership>> watchRoster(GroupId groupId) {
    // Every member, 100 to a page, each page live: a big team's roster
    // isn't cut at the query cap (TEAM-3).
    final q = _db
        .collection(Collections.groupMembers)
        .where('groupId', isEqualTo: groupId.value)
        .orderBy(FieldPath.documentId);
    return livePages<Membership, String>((after) {
      final page = after == null ? q : q.startAfter([after]);
      return page
          .limit(Limits.queryLimitMax)
          .snapshots()
          .map(
            (snap) => (
              items: [
                for (final d in snap.docs) membershipFromFirestore(d.data()),
              ],
              next: snap.docs.length < Limits.queryLimitMax
                  ? null
                  : snap.docs.last.id,
            ),
          );
    });
  }

  Query<Map<String, dynamic>> _rosterQuery(GroupId groupId) => _db
      .collection(Collections.groupMembers)
      .where('groupId', isEqualTo: groupId.value)
      .orderBy(FieldPath.documentId);

  @override
  Stream<List<Membership>> fetchRosterCacheFirst(GroupId groupId) async* {
    try {
      final cached = await _rosterQuery(groupId)
          .limit(Limits.queryLimitMax)
          .get(const GetOptions(source: Source.cache));
      if (cached.docs.isNotEmpty) {
        yield [for (final d in cached.docs) membershipFromFirestore(d.data())];
      }
    } on Object {
      // Nothing to read on this device: the server's, below.
    }
    yield await fetchRoster(groupId);
  }

  @override
  Future<List<Membership>> fetchRoster(GroupId groupId) async {
    final q = _rosterQuery(groupId);
    final all = <Membership>[];
    for (String? after; ;) {
      final page = await (after == null ? q : q.startAfter([after]))
          .limit(Limits.queryLimitMax)
          .get();
      all.addAll([
        for (final d in page.docs) membershipFromFirestore(d.data()),
      ]);
      if (page.docs.length < Limits.queryLimitMax) return all;
      after = page.docs.last.id;
    }
  }

  @override
  Future<void> updateMember(
    GroupId groupId,
    UserId uid, {
    MemberRole? role,
    String? title,
    bool clearTitle = false,
    bool? coach,
    bool? playMaker,
    bool? readOnly,
  }) => _call('updateGroupMember', {
    'groupId': groupId.value,
    'uid': uid.value,
    if (role != null) 'role': role.value,
    if (clearTitle) 'title': null else 'title': ?title,
    'coach': ?coach,
    'playMaker': ?playMaker,
    'readOnly': ?readOnly,
  });

  @override
  Future<void> markRead(GroupId groupId, UserId uid, {DateTime? upTo}) async {
    try {
      await _db
          .collection(Collections.groupMembers)
          .doc(CompositeIds.groupMember(groupId, uid))
          .update({
            'lastReadAt': upTo == null
                ? FieldValue.serverTimestamp()
                : Timestamp.fromDate(upTo),
          });
    } on FirebaseException {
      // A missed read marker only leaves a count up; the next one fixes it.
    }
  }

  @override
  Future<void> setNotificationLevel(
    GroupId groupId,
    UserId uid,
    NotificationLevel level,
  ) => _updateMine(groupId, uid, {'notificationLevel': level.value});

  @override
  Future<void> setMyColorScheme(
    GroupId groupId,
    UserId uid,
    TeamScheme scheme, {
    DateTime? over,
  }) => _updateMine(groupId, uid, {
    'colorScheme': scheme.value,
    // The special edition scheme it's picked over (#200), by when that
    // was turned on, so the pick shows while it's on; none otherwise.
    'colorSchemeOver': over?.millisecondsSinceEpoch ?? FieldValue.delete(),
  });

  @override
  Future<void> clearMyColorScheme(GroupId groupId, UserId uid) =>
      _updateMine(groupId, uid, {
        'colorScheme': FieldValue.delete(),
        'colorSchemeOver': FieldValue.delete(),
      });

  @override
  Future<int> resetColorSchemes(GroupId groupId) async {
    final data = await _callFor('resetColorSchemes', {
      'groupId': groupId.value,
    });
    return switch (data) {
      {'reset': final num reset} => reset.toInt(),
      _ => 0,
    };
  }

  @override
  Future<void> setMyHereFor(GroupId groupId, UserId uid, HereFor answer) =>
      _updateMine(groupId, uid, {'hereFor': answer.value});

  @override
  Future<void> closeMySetup(GroupId groupId, UserId uid) =>
      _updateMine(groupId, uid, {'setupClosed': true});

  @override
  Future<void> setMutedUntil(GroupId groupId, UserId uid, DateTime? until) =>
      _updateMine(groupId, uid, {
        'mutedUntil': until == null ? null : Timestamp.fromDate(until),
      });

  @override
  Stream<SharedContact?> watchContact(GroupId groupId, UserId uid) => _db
      .collection(Collections.memberContacts)
      .doc(CompositeIds.groupMember(groupId, uid))
      .snapshots()
      .map((s) => s.exists ? sharedContactFromFirestore(s.data()!) : null)
      // Hidden from me (#45), or they've left: nothing to show.
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (error, stack, sink) => _isPermissionDenied(error)
              ? sink.add(null)
              : sink.addError(error, stack),
        ),
      );

  @override
  Future<void> setContact(
    GroupId groupId,
    UserId uid, {
    String? phone,
    String? email,
  }) async {
    final id = CompositeIds.groupMember(groupId, uid);
    final record = _db.collection(Collections.memberContacts).doc(id);
    final shared = (phone: _shared(phone), email: _shared(email));
    final batch = _db.batch();
    // Stopping both deletes the record, which works on any team; sharing
    // needs an open one (the rules check).
    if (shared.phone == null && shared.email == null) {
      batch.delete(record);
    } else {
      batch.set(record, {
        'groupId': groupId.value,
        'uid': uid.value,
        'phone': shared.phone,
        'email': shared.email,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    // The fields memberships carried before #45, which every member can
    // read, go with the same save.
    batch.update(_db.collection(Collections.groupMembers).doc(id), {
      'contactPhone': FieldValue.delete(),
      'contactEmail': FieldValue.delete(),
    });
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'not-found' => NotFound(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  /// Members edit their own notification settings directly; rules allow
  /// only those fields (ARCH §6.3).
  Future<void> _updateMine(
    GroupId groupId,
    UserId uid,
    Map<String, Object?> fields,
  ) async {
    try {
      await _db
          .collection(Collections.groupMembers)
          .doc(CompositeIds.groupMember(groupId, uid))
          .update(fields);
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(e.code),
        'not-found' => NotFound(e.code),
        'unavailable' => Offline(e.code),
        _ => UnknownFailure(e.code),
      };
    }
  }

  @override
  Future<void> removeMember(GroupId groupId, UserId uid) =>
      _call('removeMember', {'groupId': groupId.value, 'uid': uid.value});

  @override
  Future<AddMembersResult> addByEmail(
    GroupId groupId,
    List<({String? name, String email})> entries,
  ) async {
    try {
      final r = await _functions
          .httpsCallable('addMemberByEmail')
          .call<Map<String, dynamic>>({
            'groupId': groupId.value,
            'entries': [
              for (final e in entries) {'name': e.name, 'email': e.email},
            ],
          });
      final d = r.data;
      return AddMembersResult(
        added: (d['added'] as num).toInt(),
        invited: (d['invited'] as num).toInt(),
        alreadyMembers: (d['alreadyMembers'] as num).toInt(),
        addedPeople: _people(d['addedPeople']),
        invitedPeople: _people(d['invitedPeople']),
        problems: [for (final p in (d['problems'] as List?) ?? const []) '$p'],
        emailFailed: [
          for (final e in (d['emailFailed'] as List?) ?? const []) '$e',
        ],
        emailLimited: [
          for (final e in (d['emailLimited'] as List?) ?? const []) '$e',
        ],
        emailBlocked: [
          for (final e in (d['emailBlocked'] as List?) ?? const []) '$e',
        ],
      );
    } on FirebaseFunctionsException catch (e) {
      // A kill switch a super admin turned on (#206).
      if (e.code == 'failed-precondition') {
        if (switchedOffFrom(e.message) case final off?) throw off;
      }
      final message = serverMessage(e.message);
      throw switch ((e.code, message)) {
        ('failed-precondition', 'email-not-verified') => EmailNotVerified(
          message,
        ),
        ('resource-exhausted', _) => RateLimited(message),
        ('permission-denied', _) => PermissionDenied(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Future<void> resendSetupEmail(GroupId groupId, UserId uid) =>
      _call('resendSetupEmail', {'groupId': groupId.value, 'uid': uid.value});

  @override
  Future<AccountContact> accountContact(GroupId groupId, UserId uid) async {
    final r = await _callFor('memberAccountContact', {
      'groupId': groupId.value,
      'uid': uid.value,
    });
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    return switch (r) {
      final Map<Object?, Object?> m => (
        phone: text(m['phone']),
        email: text(m['email']),
      ),
      _ => (phone: null, email: null),
    };
  }

  Future<void> _call(String name, Map<String, Object?> data) async {
    await _callFor(name, data);
  }

  /// [name] with [data], and what it returns.
  Future<Object?> _callFor(String name, Map<String, Object?> data) async {
    try {
      return (await _functions.httpsCallable(name).call<Object?>(data)).data;
    } on FirebaseFunctionsException catch (e) {
      final message = serverMessage(e.message);
      // A setup email to an address BattlePlan never emails (#215).
      if (e.code == 'failed-precondition' && message == 'email-blocked') {
        throw const ActionRefused('email-blocked');
      }
      throw switch (e.code) {
        'permission-denied' => PermissionDenied(message),
        'not-found' => NotFound(message),
        'invalid-argument' => InvalidInput(message),
        'resource-exhausted' => RateLimited(message),
        'unavailable' || 'deadline-exceeded' => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }

  @override
  Stream<List<Membership>> watchMyMemberships(UserId uid) => _db
      .collection(Collections.groupMembers)
      .where('uid', isEqualTo: uid.value)
      // Team roles only: direct conversations aren't teams (CHAT-19).
      .where('role', whereIn: teamRoles)
      .limit(Limits.groupsPerUserMax)
      .snapshots()
      .map((q) => [for (final d in q.docs) membershipFromFirestore(d.data())]);

  @override
  Stream<List<Membership>> watchMyDirectChats(UserId uid) => _db
      .collection(Collections.groupMembers)
      .where('uid', isEqualTo: uid.value)
      .where('role', isEqualTo: MemberRole.participant.value)
      .orderBy('lastMessageAt', descending: true)
      .limit(Limits.queryLimitMax)
      .snapshots()
      .map((q) => [for (final d in q.docs) membershipFromFirestore(d.data())]);

  @override
  Stream<Membership?> watchMember(GroupId groupId, UserId uid) => _db
      .collection(Collections.groupMembers)
      .doc(CompositeIds.groupMember(groupId, uid))
      .snapshots()
      .map((s) => s.exists ? membershipFromFirestore(s.data()!) : null)
      // A team I can no longer read shows nobody on it.
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (error, stack, sink) => _isPermissionDenied(error)
              ? sink.add(null)
              : sink.addError(error, stack),
        ),
      );
}

/// The roles people have on a team; a direct conversation's two people are
/// participants (CHAT-19).
final List<String> teamRoles = [
  for (final r in MemberRole.values)
    if (r != MemberRole.participant) r.value,
];

bool _isPermissionDenied(dynamic e) =>
    e is FirebaseException && e.code == 'permission-denied';

DateTime? _date(Object? v) => v is Timestamp ? v.toDate() : null;

/// A team's latest message in one line: who wrote it, then what it says.
/// A system line ("Sam Porter joined") is by nobody, so it's the words
/// alone, not ": Sam Porter joined" (#236).
String _previewLine(Map<String, dynamic> preview) {
  final author = preview['authorName'] as String? ?? '';
  final text = preview['text'] as String? ?? '';
  return author.isEmpty ? text : '$author: $text';
}

Group groupFromFirestore(String id, Map<String, dynamic> d) {
  final preview = d['lastMessagePreview'] as Map<String, dynamic>?;
  return Group(
    id: GroupId(id),
    name: d['name'] as String? ?? '',
    sport: Sport.tryParse(d['sport'] as String?) ?? Sport.other,
    kind: GroupKind.tryParse(d['kind'] as String?) ?? GroupKind.team,
    memberCount: (d['memberCount'] as num?)?.toInt() ?? 0,
    readOnlyCount: (d['readOnlyCount'] as num?)?.toInt() ?? 0,
    playerCount: (d['playerCount'] as num?)?.toInt() ?? 0,
    createdAt: _date(d['createdAt']),
    description: d['description'] as String?,
    color: _parseColor(d['color'] as String?),
    lastMessageAt: _date(d['lastMessageAt']),
    lastMessagePreview: preview == null ? null : _previewLine(preview),
    lastMessageAuthorId: preview?['authorId'] as String?,
    lastMessageText: preview?['text'] as String?,
    archivedAt: _date(d['archivedAt']),
    suspendedAt: _date(d['suspendedAt']),
    hiddenAt: _date(d['hiddenAt']),
    ownerId: d['ownerId'] as String?,
    photoPath: d['photoPath'] as String?,
    timeZone: d['timeZone'] as String? ?? 'America/Chicago',
    settings: settingsFromFirestore(d['settings'] as Map<String, dynamic>?),
    storageBytes: (d['storageBytes'] as num?)?.toInt() ?? 0,
    // A team written before limits existed has none; it gets the default
    // (STORE-1). A quota a super admin set is kept as is (STORE-6).
    storageQuotaBytes: switch (d['storageQuotaBytes']) {
      final num q when q > 0 => q.toInt(),
      _ => Limits.defaultStorageQuotaMb * bytesPerMb,
    },
    storageQuotaCustom: d['storageQuotaCustom'] as bool? ?? false,
    chatTheme: switch (d['chatTheme']) {
      final Map<String, dynamic> t => ChatTheme(
        // "Team color" (#34), or a hex: a candy, or a palette color saved
        // before #34, which stays as it was.
        bubbleColor: t['bubbleColor'] == chatBubbleTeamValue
            ? chatBubbleTeamColor
            : _parseColor(t['bubbleColor'] as String?),
        background:
            ChatBackground.values.asNameMap()[t['background']] ??
            ChatBackground.plain,
        backgroundPath: t['backgroundPath'] as String?,
      ),
      _ => null,
    },
    colorScheme: TeamScheme.tryParse(d['colorScheme'] as String?),
    // A special edition scheme a super admin turned on (#200), and when:
    // only one this build knows as special, so nothing else is ever drawn
    // from it.
    specialScheme: _special(d['specialScheme']),
    specialSchemeSince: _special(d['specialScheme']) == null
        ? null
        : _date((d['specialScheme'] as Map)['since']),
    // Missing, or not one of the three: All activity, as the server reads
    // it (TEAM-5).
    newMemberNotificationLevel:
        NotificationLevel.tryParse(
          d['newMemberNotificationLevel'] as String?,
        ) ??
        NotificationLevel.all,
    pinnedMessageIds: [
      for (final id in (d['pinnedMessageIds'] as List?) ?? const [])
        if (id is String) id,
    ],
    uids: [
      for (final u in (d['uids'] as List?) ?? const [])
        if (u is String) u,
    ],
    people: {
      for (final MapEntry(:key, :value)
          in ((d['people'] as Map?) ?? const {}).entries)
        if (key is String && value is Map)
          key: DirectPerson(
            name: value['name'] as String? ?? '',
            photoPath: value['photoPath'] as String?,
            avatarColor: AvatarColor.tryParse(value['avatarColor'] as String?),
          ),
    },
    nextSeasonId: switch (d['nextSeasonId']) {
      final String id => GroupId(id),
      _ => null,
    },
    // Missing: each feature's default, Dues on and the ledger off (TEAM-17).
    duesEnabled: d[TeamFeature.dues.field] as bool? ?? TeamFeature.dues.on,
    ledgerEnabled:
        d[TeamFeature.ledger.field] as bool? ?? TeamFeature.ledger.on,
    // Missing, or anything but true, is Dues, as the server reads it (#241).
    duesAsFees: d['duesAsFees'] == true,
    // Missing is on (#190).
    hidePastReminders: d['hidePastReminders'] as bool? ?? true,
    // Missing, or a number that isn't one of the choices, is 24 hours,
    // as the server reads it (#197).
    notGoingAlertHours: switch (d['notGoingAlertHours']) {
      final num h when notGoingAlertHourChoices.contains(h) => h.toInt(),
      _ => Limits.notGoingAlertHoursDefault,
    },
    // Missing, or anything but true, is off, as the server and the rules
    // read it (#199).
    coachesRsvp: d['coachesRsvp'] == true,
    coachesRsvpSince: _date(d['coachesRsvpSince']),
    // Missing, or a plan this build doesn't know, is Free, as the server
    // reads it (#201).
    plan: switch (d['plan']) {
      final String p => TeamPlan.tryParse(p) ?? TeamPlan.free,
      _ => TeamPlan.free,
    },
    // Missing, or anything but true, is off; a number that isn't one of
    // the choices is the default, as the server reads them (#202).
    pesterMode: d['pesterMode'] == true,
    pesterDays: switch (d['pesterDays']) {
      final num n when pesterDayChoices.contains(n) => n.toInt(),
      _ => Limits.pesterDaysDefault,
    },
    pesterHours: switch (d['pesterHours']) {
      final num n when pesterHourChoices.contains(n) => n.toInt(),
      _ => Limits.pesterHoursDefault,
    },
    lastHiddenAt: _date(d['lastHiddenAt']),
  );
}

/// The special edition scheme in a team's `specialScheme` (#200), or null:
/// `{ scheme, since, by }`, with a scheme this build knows as special.
TeamScheme? _special(Object? value) {
  if (value is! Map) return null;
  final scheme = switch (value['scheme']) {
    final String s => TeamScheme.tryParse(s),
    _ => null,
  };
  return specialEditionSchemes.contains(scheme) ? scheme : null;
}

Membership membershipFromFirestore(Map<String, dynamic> d) => Membership(
  groupId: GroupId(d['groupId'] as String),
  uid: UserId(d['uid'] as String),
  role: MemberRole.tryParse(d['role'] as String?) ?? MemberRole.member,
  displayName: d['displayName'] as String? ?? '',
  notificationLevel:
      NotificationLevel.tryParse(d['notificationLevel'] as String?) ??
      NotificationLevel.all,
  mutedUntil: _date(d['mutedUntil']),
  lastReadAt: _date(d['lastReadAt']),
  title: d['title'] as String?,
  photoPath: d['photoPath'] as String?,
  avatarColor: AvatarColor.tryParse(d['avatarColor'] as String?),
  colorScheme: TeamScheme.tryParse(d['colorScheme'] as String?),
  colorSchemeOver: switch (d['colorSchemeOver']) {
    final num n => n.toInt(),
    _ => null,
  },
  playerSummary: d['playerSummary'] as String?,
  pending: d['pending'] as bool? ?? false,
  contactPhone: _shared(d['contactPhone']),
  contactEmail: _shared(d['contactEmail']),
  coach: d['coach'] as bool?,
  playMaker: d['playMaker'] == true,
  readOnly: d['readOnly'] == true,
  hereFor: HereFor.tryParse(d['hereFor'] as String?),
  setupClosed: d['setupClosed'] == true,
  teamHidden: d['teamHidden'] == true,
  otherUid: d['otherUid'] as String?,
  lastMessageAt: _date(d['lastMessageAt']),
);

/// A shared contact record (TEAM-10, #45), or null when it shares nothing.
SharedContact? sharedContactFromFirestore(Map<String, dynamic> d) {
  final contact = (phone: _shared(d['phone']), email: _shared(d['email']));
  return contact.phone == null && contact.email == null ? null : contact;
}

/// A shared contact field (TEAM-10): its text, or null when it's missing
/// or blank.
String? _shared(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

/// A stored `#RRGGBB` as ARGB; a retired team color as its replacement
/// (TEAM-5).
int? _parseColor(String? hex) {
  if (hex == null || !hex.startsWith('#') || hex.length != 7) return null;
  final rgb = int.tryParse(hex.substring(1), radix: 16);
  return rgb == null ? null : currentTeamColor(0xFF000000 | rgb);
}

GroupSettings settingsFromFirestore(Map<String, dynamic>? d) {
  if (d == null) return const GroupSettings();
  bool flag(String key, {required bool fallback}) =>
      d[key] as bool? ?? fallback;
  return GroupSettings(
    membersCanCreateEvents: flag('membersCanCreateEvents', fallback: false),
    membersCanCreatePolls: flag('membersCanCreatePolls', fallback: true),
    membersCanUploadDocs: flag('membersCanUploadDocs', fallback: true),
    membersCanInvite: flag('membersCanInvite', fallback: true),
    allowMaybe: flag('allowMaybe', fallback: true),
    membersCanSeePeople: flag('membersCanSeePeople', fallback: true),
    filterLanguage: flag('filterLanguage', fallback: true),
    defaultReminderOffsets: [
      for (final m in (d['defaultReminderOffsets'] as List?) ?? const [])
        (m as num).toInt(),
    ],
  );
}

Map<String, Object> settingsToFirestore(GroupSettings s) => {
  'membersCanCreateEvents': s.membersCanCreateEvents,
  'membersCanCreatePolls': s.membersCanCreatePolls,
  'membersCanUploadDocs': s.membersCanUploadDocs,
  'membersCanInvite': s.membersCanInvite,
  'allowMaybe': s.allowMaybe,
  'membersCanSeePeople': s.membersCanSeePeople,
  'filterLanguage': s.filterLanguage,
  'defaultReminderOffsets': s.defaultReminderOffsets,
};

/// `[{name, email}]` from addMemberByEmail (TEAM-7).
List<({String name, String email})> _people(Object? list) => [
  for (final p in ((list as List?) ?? const []).cast<Map<Object?, Object?>>())
    (name: '${p['name'] ?? ''}', email: '${p['email'] ?? ''}'),
];
