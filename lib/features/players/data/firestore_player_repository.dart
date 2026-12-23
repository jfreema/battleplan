import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/live_pages.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/domain/player_details.dart';
import 'package:battleplan/features/players/domain/player_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Players, player links, and claims from Firestore; adding, claiming,
/// deciding, and removing through callables. Player details are read and
/// written directly (PLAYER-12).
class FirestorePlayerRepository implements PlayerRepository {
  new(this._db, this._functions);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// Members see active players only, so they ask for them by status
  /// (the rules hide pending ones, PLAYER-4).
  @override
  Stream<List<Player>> watchPlayers(GroupId groupId) => _allPages(
    _players(groupId).where('status', isEqualTo: PlayerStatus.active.value),
    (d) => playerFromFirestore(d.id, groupId, d.data()),
  );

  @override
  Stream<List<Player>> watchPendingPlayers(GroupId groupId) => _allPages(
    _players(groupId).where('status', isEqualTo: PlayerStatus.pending.value),
    (d) => playerFromFirestore(d.id, groupId, d.data()),
  );

  @override
  Stream<List<Player>> watchMyPendingPlayers(GroupId groupId, UserId uid) =>
      _allPages(
        _players(groupId)
            .where('status', isEqualTo: PlayerStatus.pending.value)
            .where('proposedBy', isEqualTo: uid.value),
        (d) => playerFromFirestore(d.id, groupId, d.data()),
      );

  Query<Map<String, dynamic>> _players(GroupId groupId) => _db
      .collection(Collections.players)
      .where('groupId', isEqualTo: groupId.value);

  @override
  Stream<List<GuardianLink>> watchGuardianLinks(GroupId groupId) => _allPages(
    _db
        .collection(Collections.playerGuardians)
        .where('groupId', isEqualTo: groupId.value),
    (d) => GuardianLink(
      playerId: PlayerId(d.data()['playerId'] as String),
      groupId: groupId,
      uid: UserId(d.data()['uid'] as String),
      relation: relationFromFirestore(d.data()['relation']),
      title: titleFromFirestore(d.data()['guardianTitle']),
    ),
  );

  /// Every match, 100 to a page, each page live. A team can have 200
  /// players with 4 guardians each, past the query cap; a guardian missing
  /// from the list couldn't answer for their player (TEAM-3, PLAYER-6).
  Stream<List<T>> _allPages<T>(
    Query<Map<String, dynamic>> query,
    T Function(QueryDocumentSnapshot<Map<String, dynamic>> d) map,
  ) {
    final q = query.orderBy(FieldPath.documentId);
    return livePages<T, String>((after) {
      final page = after == null ? q : q.startAfter([after]);
      return page
          .limit(Limits.queryLimitMax)
          .snapshots()
          .map(
            (snap) => (
              items: [for (final d in snap.docs) map(d)],
              next: snap.docs.length < Limits.queryLimitMax
                  ? null
                  : snap.docs.last.id,
            ),
          );
    });
  }

  @override
  Future<int> addPlayers(GroupId groupId, List<NewPlayer> players) async {
    final data = await _call('addPlayers', {
      'groupId': groupId.value,
      'players': [
        for (final p in players)
          {
            'name': p.name,
            'jerseyNumber': p.jerseyNumber,
            'dateOfBirth': ?p.dateOfBirth,
          },
      ],
    });
    return (data['playersAdded'] as num).toInt();
  }

  @override
  Future<void> updatePlayer(
    PlayerId id, {
    required String name,
    String? jerseyNumber,
    String? walkUpSong,
  }) async {
    final trimmed = name.trim();
    String? blankToNull(String? v) =>
        (v?.trim().isEmpty ?? true) ? null : v!.trim();
    try {
      await _db.collection(Collections.players).doc(id.value).update({
        'displayName': trimmed,
        'displayNameLower': trimmed.toLowerCase(),
        'jerseyNumber': blankToNull(jerseyNumber),
        'walkUpSong': blankToNull(walkUpSong),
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
  Future<void> removePlayer(GroupId groupId, PlayerId id) =>
      _call('removePlayer', {'groupId': groupId.value, 'playerId': id.value});

  @override
  Stream<List<GuardianRequest>> watchPendingRequests(GroupId groupId) =>
      _requests(
        _db
            .collection(Collections.guardianRequests)
            .where('groupId', isEqualTo: groupId.value)
            .where('status', isEqualTo: 'pending'),
      );

  @override
  Stream<List<GuardianRequest>> watchMyRequests(GroupId groupId, UserId uid) =>
      _requests(
        _db
            .collection(Collections.guardianRequests)
            .where('groupId', isEqualTo: groupId.value)
            .where('uid', isEqualTo: uid.value),
      );

  Stream<List<GuardianRequest>> _requests(Query<Map<String, dynamic>> query) =>
      query
          .limit(Limits.queryLimitMax)
          .snapshots()
          .map(
            (q) => [
              for (final d in q.docs)
                GuardianRequest(
                  playerId: PlayerId(d.data()['playerId'] as String),
                  groupId: GroupId(d.data()['groupId'] as String),
                  uid: UserId(d.data()['uid'] as String),
                  status:
                      GuardianRequestStatus.values.asNameMap()[d
                          .data()['status']] ??
                      GuardianRequestStatus.pending,
                  relation: relationFromFirestore(d.data()['relation']),
                  title: titleFromFirestore(d.data()['guardianTitle']),
                  createdAt: switch (d.data()['createdAt']) {
                    final Timestamp t => t.toDate(),
                    _ => null,
                  },
                ),
            ],
          );

  @override
  Future<ClaimOutcome> claimPlayer(
    GroupId groupId,
    PlayerId playerId,
    PlayerRelation relation, {
    GuardianTitle title = GuardianTitle.guardian,
  }) async {
    final d = await _call('claimPlayer', {
      'groupId': groupId.value,
      'playerId': playerId.value,
      'relation': relation.value,
      if (relation == PlayerRelation.guardian) 'title': title.value,
    });
    return d['status'] == 'linked'
        ? ClaimOutcome.linked
        : ClaimOutcome.requested;
  }

  @override
  Future<void> resolvePlayerClaim(
    GroupId groupId,
    PlayerId playerId,
    UserId uid, {
    required bool approve,
  }) => _call('resolvePlayerClaim', {
    'groupId': groupId.value,
    'playerId': playerId.value,
    'uid': uid.value,
    'approve': approve,
  });

  @override
  Future<PlayerStatus> proposePlayer(
    GroupId groupId, {
    required String name,
    required PlayerRelation relation,
    GuardianTitle title = GuardianTitle.guardian,
    String? jerseyNumber,
    String? dateOfBirth,
  }) async {
    String? blankToNull(String? v) =>
        (v?.trim().isEmpty ?? true) ? null : v!.trim();
    final d = await _call('proposePlayer', {
      'groupId': groupId.value,
      'displayName': name.trim(),
      'jerseyNumber': blankToNull(jerseyNumber),
      'dateOfBirth': ?blankToNull(dateOfBirth),
      'relation': relation.value,
      if (relation == PlayerRelation.guardian) 'title': title.value,
    });
    return PlayerStatus.tryParse(d['status'] as String?) ??
        PlayerStatus.pending;
  }

  @override
  Future<bool> resolvePendingPlayer(
    GroupId groupId,
    PlayerId playerId, {
    required bool approve,
  }) async {
    final d = await _call('resolvePendingPlayer', {
      'groupId': groupId.value,
      'playerId': playerId.value,
      'approve': approve,
    });
    return d['linked'] as bool? ?? false;
  }

  @override
  Future<GuardianInvite> inviteGuardian(
    GroupId groupId,
    PlayerId playerId, {
    required String email,
    String? name,
  }) async {
    final d = await _call('inviteGuardian', {
      'groupId': groupId.value,
      'playerId': playerId.value,
      'email': email,
      'name': name,
    });
    if (d['invited'] != true) return GuardianInvite.added;
    if (d['emailBlocked'] == true) return GuardianInvite.emailBlocked;
    return d['emailFailed'] == true
        ? GuardianInvite.emailFailed
        : GuardianInvite.invited;
  }

  @override
  Future<void> addTeamMemberAsGuardian(
    GroupId groupId,
    PlayerId playerId,
    UserId uid,
  ) => _call('inviteGuardian', {
    'groupId': groupId.value,
    'playerId': playerId.value,
    'uid': uid.value,
  });

  @override
  Future<void> removeGuardian(GroupId groupId, PlayerId playerId, UserId uid) =>
      _call('removeGuardian', {
        'groupId': groupId.value,
        'playerId': playerId.value,
        'uid': uid.value,
      });

  @override
  Future<void> setGuardianTitle(
    GroupId groupId,
    PlayerId playerId,
    GuardianTitle title,
  ) => _call('setGuardianTitle', {
    'groupId': groupId.value,
    'playerId': playerId.value,
    'title': title.value,
  });

  DocumentReference<Map<String, dynamic>> _details(PlayerId playerId) =>
      _db.collection(Collections.playerDetails).doc(playerId.value);

  /// A missing document is a player without details: the rules let the
  /// team's admins and linked members ask either way.
  @override
  Stream<PlayerDetails?> watchPlayerDetails(PlayerId playerId) =>
      _details(playerId).snapshots().map(
        (s) => s.exists ? playerDetailsFromFirestore(s.id, s.data()!) : null,
      );

  /// The rules let only the team's admins list by team.
  @override
  Stream<List<PlayerDetails>> watchTeamPlayerDetails(GroupId groupId) =>
      _allPages(
        _db
            .collection(Collections.playerDetails)
            .where('groupId', isEqualTo: groupId.value),
        (d) => playerDetailsFromFirestore(d.id, d.data()),
      );

  /// One merge write with exactly the keys the rules allow (ARCH §6.2
  /// `playerDetails`). The medical notes and their consent the app once
  /// kept are deleted, so a save leaves no health data behind and the
  /// merged record has only keys the rules allow.
  @override
  Future<void> savePlayerDetails(
    PlayerDetails details, {
    required UserId by,
  }) async {
    final d = details.cleaned;
    try {
      await _details(d.playerId).set({
        'groupId': d.groupId.value,
        'dateOfBirth': d.dateOfBirth,
        'emergencyContacts': [
          for (final c in d.emergencyContacts)
            {
              'name': c.name,
              'phone': c.phone,
              // Left out when blank, as the rules allow.
              'relationship': ?c.relationship,
            },
        ],
        'medicalNotes': FieldValue.delete(),
        'medicalConsentAt': FieldValue.delete(),
        'medicalConsentBy': FieldValue.delete(),
        'notes': d.notes,
        'updatedBy': by.value,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw _writeFailure(e);
    }
  }

  @override
  Future<void> deletePlayerDetails(PlayerId playerId) async {
    try {
      await _details(playerId).delete();
    } on FirebaseException catch (e) {
      throw _writeFailure(e);
    }
  }

  AppFailure _writeFailure(FirebaseException e) => switch (e.code) {
    'permission-denied' => PermissionDenied(e.code),
    'unavailable' => Offline(e.code),
    _ => UnknownFailure(e.code),
  };

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, Object?> data,
  ) async {
    try {
      final result = await _functions
          .httpsCallable(name)
          .call<Map<String, dynamic>>(data);
      return result.data;
    } on FirebaseFunctionsException catch (e) {
      // A kill switch a super admin turned on (#206).
      if (e.code == 'failed-precondition') {
        if (switchedOffFrom(e.message) case final off?) throw off;
      }
      final message = serverMessage(e.message);
      throw switch ((e.code, message)) {
        (
          'failed-precondition',
          'too-many-players' ||
              'too-many-guardians' ||
              'player-already-claimed' ||
              'already-a-player' ||
              'already-linked',
        ) =>
          InvalidInput(message),
        ('failed-precondition', 'too-many-teams') => TooManyTeams(message),
        ('failed-precondition', 'email-not-verified') => EmailNotVerified(
          message,
        ),
        // The team was archived (TEAM-9).
        ('failed-precondition', 'team-archived') => PermissionDenied(message),
        // The player was removed, or a pending one was decided (PLAYER-4).
        ('not-found', _) => NotFound(message),
        ('resource-exhausted', _) => RateLimited(message),
        ('permission-denied', _) => PermissionDenied(message),
        ('invalid-argument', _) => InvalidInput(message),
        ('unavailable' || 'deadline-exceeded', _) => Offline(message),
        _ => UnknownFailure('${e.code}: $message'),
      };
    }
  }
}

/// A player from its Firestore fields (ARCH §6.2 `players`).
Player playerFromFirestore(
  String id,
  GroupId groupId,
  Map<String, dynamic> d,
) => Player(
  id: PlayerId(id),
  groupId: groupId,
  displayName: d['displayName'] as String? ?? '',
  jerseyNumber: d['jerseyNumber'] as String?,
  walkUpSong: d['walkUpSong'] as String?,
  status: PlayerStatus.tryParse(d['status'] as String?) ?? PlayerStatus.active,
  proposedBy: d['proposedBy'] as String?,
  proposedRelation: PlayerRelation.tryParse(d['proposedRelation'] as String?),
  proposedTitle: titleFromFirestore(d['proposedGuardianTitle']),
  addedAt: switch (d['createdAt']) {
    final Timestamp t => t.toDate(),
    _ => null,
  },
);

/// A link's or claim's relation; old ones without it are guardians.
PlayerRelation relationFromFirestore(Object? value) =>
    PlayerRelation.tryParse(value as String?) ?? PlayerRelation.guardian;

/// What a guardian is called (#95); old links and claims without it, and
/// anything unknown, are "Guardian".
GuardianTitle titleFromFirestore(Object? value) =>
    GuardianTitle.tryParse(value is String ? value : null) ??
    GuardianTitle.guardian;

/// A player's details from their Firestore fields (ARCH §6.2
/// `playerDetails`). Timestamps still being written read as null.
PlayerDetails playerDetailsFromFirestore(String id, Map<String, dynamic> d) =>
    PlayerDetails(
      playerId: PlayerId(id),
      groupId: GroupId(d['groupId'] as String? ?? ''),
      dateOfBirth: d['dateOfBirth'] as String?,
      emergencyContacts: [
        for (final c in (d['emergencyContacts'] as List?) ?? const [])
          if (c is Map)
            EmergencyContact(
              name: c['name'] as String? ?? '',
              phone: c['phone'] as String? ?? '',
              relationship: c['relationship'] as String?,
            ),
      ],
      notes: d['notes'] as String?,
      updatedBy: d['updatedBy'] as String?,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
