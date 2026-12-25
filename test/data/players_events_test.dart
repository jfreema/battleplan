// Data-layer tests (SPEC §8.1): players and the schedule.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/players/data/firestore_player_repository.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/domain/player_details.dart';
import 'package:battleplan/features/players/domain/player_repository.dart';
import 'package:battleplan/features/schedule/data/firestore_event_repository.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import '../helpers/fake_functions.dart';

const _g = GroupId('g1');

FirebaseException _fs(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  late FakeFirebaseFirestore db;
  late FakeFunctions functions;

  setUp(() {
    db = FakeFirebaseFirestore();
    functions = FakeFunctions();
  });

  group('FirestorePlayerRepository', () {
    test('watches active and pending players, links, and claims', () async {
      await db.doc('players/emma').set({
        'groupId': 'g1',
        'displayName': 'Emma',
        'jerseyNumber': '7',
        'position': 'Forward',
        'status': 'active',
      });
      await db.doc('players/noah').set({
        'groupId': 'g1',
        'displayName': 'Noah',
        'status': 'pending',
        'proposedBy': 'luis',
        'proposedRelation': 'guardian',
        'proposedGuardianTitle': 'parent',
      });
      await db.doc('players/sam').set({
        'groupId': 'g1',
        'displayName': 'Sam',
        'status': 'pending',
        'proposedBy': 'sam',
        'proposedRelation': 'self',
      });
      await db.doc('players/x').set({
        'groupId': 'g2',
        'displayName': 'Other',
        'status': 'active',
      });
      await db.doc('playerGuardians/emma_maria').set({
        'groupId': 'g1',
        'playerId': 'emma',
        'uid': 'maria',
      });
      await db.doc('playerGuardians/emma_dan').set({
        'groupId': 'g1',
        'playerId': 'emma',
        'uid': 'dan',
        'relation': 'guardian',
        'guardianTitle': 'parent',
      });
      await db.doc('playerGuardians/emma_emma1').set({
        'groupId': 'g1',
        'playerId': 'emma',
        'uid': 'emma1',
        'relation': 'self',
      });
      await db.doc('guardianRequests/emma_luis').set({
        'groupId': 'g1',
        'playerId': 'emma',
        'uid': 'luis',
        'status': 'pending',
        'guardianTitle': 'parent',
      });
      await db.doc('guardianRequests/emma_sam').set({
        'groupId': 'g1',
        'playerId': 'emma',
        'uid': 'sam',
        'status': 'declined',
        'relation': 'self',
      });
      final repo = FirestorePlayerRepository(db, functions);

      // Members ask for active players only (the rules hide pending ones).
      final players = await repo.watchPlayers(_g).first;
      expect(players.single.displayName, 'Emma');
      expect(players.single.jerseyNumber, '7');
      expect(players.single.status, PlayerStatus.active);
      final pending = await repo.watchPendingPlayers(_g).first;
      expect(pending.map((p) => p.displayName), ['Noah', 'Sam']);
      expect(pending.first.isPending, isTrue);
      expect(pending.first.proposedBy, 'luis');
      expect(pending.first.proposedRelation, PlayerRelation.guardian);
      expect(pending.first.proposedTitle, GuardianTitle.parent);
      expect(pending.last.proposedTitle, GuardianTitle.guardian);
      final mine = await repo
          .watchMyPendingPlayers(_g, const UserId('sam'))
          .first;
      expect(mine.single.proposedRelation, PlayerRelation.self);

      // Old links without a relation are guardians.
      final links = await repo.watchGuardianLinks(_g).first;
      expect(
        {for (final l in links) l.uid.value: l.relation},
        {
          'maria': PlayerRelation.guardian,
          'dan': PlayerRelation.guardian,
          'emma1': PlayerRelation.self,
        },
      );
      // Old links without a title, and unknown ones, read Guardian (#95).
      expect(
        {for (final l in links) l.uid.value: l.title},
        {
          'maria': GuardianTitle.guardian,
          'dan': GuardianTitle.parent,
          'emma1': GuardianTitle.guardian,
        },
      );
      expect(titleFromFirestore('aunt'), GuardianTitle.guardian);
      final open = (await repo.watchPendingRequests(_g).first).single;
      expect(open.uid, const UserId('luis'));
      expect(open.relation, PlayerRelation.guardian);
      expect(open.title, GuardianTitle.parent);
      final asked = await repo.watchMyRequests(_g, const UserId('sam')).first;
      expect(asked.single.status, GuardianRequestStatus.declined);
      expect(asked.single.relation, PlayerRelation.self);
    });

    test('reads a player without a status as active', () {
      final p = playerFromFirestore('old', _g, const {'displayName': 'Old'});
      expect(p.status, PlayerStatus.active);
      expect(p.proposedRelation, isNull);
      // When it joined the roster, for its RSVP history (PLAYER-11).
      expect(p.addedAt, isNull);
      expect(
        playerFromFirestore('new', _g, {
          'displayName': 'New',
          'createdAt': Timestamp.fromDate(DateTime.utc(2026, 9)),
        }).addedAt?.toUtc(),
        DateTime.utc(2026, 9),
      );
      expect(relationFromFirestore(null), PlayerRelation.guardian);
      expect(relationFromFirestore('self'), PlayerRelation.self);
    });

    test('edits a player, blanking an empty number', () async {
      await db.doc('players/emma').set({
        'groupId': 'g1',
        'displayName': 'Emma',
        'jerseyNumber': '7',
        // From before positions left the roster: kept, never shown.
        'position': 'Keeper',
      });
      final repo = FirestorePlayerRepository(db, functions);
      await repo.updatePlayer(
        const PlayerId('emma'),
        name: ' Emma R ',
        jerseyNumber: ' 9 ',
        walkUpSong: ' Thunderstruck, AC/DC ',
      );
      var d = (await db.doc('players/emma').get()).data()!;
      expect(d['displayName'], 'Emma R');
      expect(d['displayNameLower'], 'emma r');
      expect(d['jerseyNumber'], '9');
      expect(d['walkUpSong'], 'Thunderstruck, AC/DC');
      expect(d['position'], 'Keeper');
      expect(
        playerFromFirestore('emma', const GroupId('y'), d).walkUpSong,
        'Thunderstruck, AC/DC',
      );
      await repo.updatePlayer(const PlayerId('emma'), name: 'Emma R');
      d = (await db.doc('players/emma').get()).data()!;
      expect(d['jerseyNumber'], isNull);
      expect(d['walkUpSong'], isNull);
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        whenCalling(Invocation.method(#update, null))
            .on(db.doc('players/emma'))
            .thenThrow(_fs(code));
        await expectLater(
          FirestorePlayerRepository(
            db,
            functions,
          ).updatePlayer(const PlayerId('emma'), name: 'E'),
          throwsA(type),
        );
      }
    });

    test('adds players and guardians through the callables', () async {
      functions.handlers['addPlayers'] = (_) => {
        'playersAdded': 2,
        'guardiansLinked': 0,
        'guardiansInvited': 0,
        'problems': <String>[],
      };
      functions.handlers['inviteGuardian'] = (_) => {'invited': true};
      final repo = FirestorePlayerRepository(db, functions);
      final added = await repo.addPlayers(_g, const [
        NewPlayer(name: 'Emma', jerseyNumber: '7', dateOfBirth: '2016-04-01'),
        NewPlayer(name: 'Arjun'),
      ]);
      expect(added, 2);
      // A name, number, and date of birth only: who's linked comes from
      // claims (PLAYER-3).
      final sent = functions.lastData('addPlayers')! as Map;
      expect(sent['players'], [
        {'name': 'Emma', 'jerseyNumber': '7', 'dateOfBirth': '2016-04-01'},
        {'name': 'Arjun', 'jerseyNumber': null},
      ]);

      await repo.removePlayer(_g, const PlayerId('emma'));
      functions.handlers['claimPlayer'] = (_) => {'status': 'requested'};
      expect(
        await repo.claimPlayer(
          _g,
          const PlayerId('emma'),
          PlayerRelation.guardian,
        ),
        ClaimOutcome.requested,
      );
      // A guardian unless they pick parent (#95).
      expect(functions.lastData('claimPlayer'), {
        'groupId': 'g1',
        'playerId': 'emma',
        'relation': 'guardian',
        'title': 'guardian',
      });
      await repo.claimPlayer(
        _g,
        const PlayerId('emma'),
        PlayerRelation.guardian,
        title: GuardianTitle.parent,
      );
      expect((functions.lastData('claimPlayer')! as Map)['title'], 'parent');
      // An admin's claim is approved at once (PLAYER-3).
      functions.handlers['claimPlayer'] = (_) => {'status': 'linked'};
      expect(
        await repo.claimPlayer(_g, const PlayerId('emma'), PlayerRelation.self),
        ClaimOutcome.linked,
      );
      // The player's own claim has no title.
      expect(
        (functions.lastData('claimPlayer')! as Map).containsKey('title'),
        isFalse,
      );
      await repo.resolvePlayerClaim(
        _g,
        const PlayerId('emma'),
        const UserId('luis'),
        approve: true,
      );
      functions.handlers['proposePlayer'] = (_) => {
        'playerId': 'p9',
        'status': 'pending',
      };
      expect(
        await repo.proposePlayer(
          _g,
          name: ' Noah ',
          relation: PlayerRelation.guardian,
          jerseyNumber: '4',
        ),
        PlayerStatus.pending,
      );
      expect(functions.lastData('proposePlayer'), {
        'groupId': 'g1',
        'displayName': 'Noah',
        'jerseyNumber': '4',
        'relation': 'guardian',
        'title': 'guardian',
      });
      await repo.proposePlayer(
        _g,
        name: 'Noah',
        relation: PlayerRelation.guardian,
        title: GuardianTitle.parent,
      );
      expect((functions.lastData('proposePlayer')! as Map)['title'], 'parent');
      functions.handlers['proposePlayer'] = (_) => {'status': 'active'};
      expect(
        await repo.proposePlayer(
          _g,
          name: 'Jared',
          relation: PlayerRelation.self,
        ),
        PlayerStatus.active,
      );
      // Whether the member who added it got linked (PLAYER-4).
      functions.handlers['resolvePendingPlayer'] = (_) => {
        'ok': true,
        'linked': false,
      };
      expect(
        await repo.resolvePendingPlayer(
          _g,
          const PlayerId('p9'),
          approve: true,
        ),
        isFalse,
      );
      functions.handlers['resolvePendingPlayer'] = (_) => {
        'ok': true,
        'linked': true,
      };
      expect(
        await repo.resolvePendingPlayer(
          _g,
          const PlayerId('p9'),
          approve: true,
        ),
        isTrue,
      );
      await repo.resolvePendingPlayer(_g, const PlayerId('p9'), approve: false);
      expect(functions.lastData('resolvePendingPlayer'), {
        'groupId': 'g1',
        'playerId': 'p9',
        'approve': false,
      });
      expect(
        await repo.inviteGuardian(
          _g,
          const PlayerId('emma'),
          email: 'l@example.com',
        ),
        GuardianInvite.invited,
      );
      await repo.removeGuardian(
        _g,
        const PlayerId('emma'),
        const UserId('luis'),
      );
      // A guardian changes how they're listed (#95).
      functions.handlers['setGuardianTitle'] = (_) => {'ok': true};
      await repo.setGuardianTitle(
        _g,
        const PlayerId('emma'),
        GuardianTitle.parent,
      );
      expect(functions.lastData('setGuardianTitle'), {
        'groupId': 'g1',
        'playerId': 'emma',
        'title': 'parent',
      });
      expect(functions.lastData('resolvePlayerClaim'), {
        'groupId': 'g1',
        'playerId': 'emma',
        'uid': 'luis',
        'approve': true,
      });
      expect(
        functions.calls.map((c) => c.$1),
        containsAll(['removePlayer', 'removeGuardian']),
      );
      functions.handlers['inviteGuardian'] = (_) => <String, dynamic>{};
      expect(
        await repo.inviteGuardian(
          _g,
          const PlayerId('emma'),
          email: 'l@example.com',
        ),
        GuardianInvite.added,
      );
      functions.handlers['inviteGuardian'] = (_) => {
        'invited': true,
        'emailFailed': true,
      };
      expect(
        await repo.inviteGuardian(
          _g,
          const PlayerId('emma'),
          email: 'l@example.com',
        ),
        GuardianInvite.emailFailed,
      );
      // One BattlePlan never emails (#215).
      functions.handlers['inviteGuardian'] = (_) => {
        'invited': true,
        'emailFailed': true,
        'emailBlocked': true,
      };
      expect(
        await repo.inviteGuardian(
          _g,
          const PlayerId('emma'),
          email: 'l@rival.com',
        ),
        GuardianInvite.emailBlocked,
      );
      // Someone already on the team: by uid, with no email (PLAYER-5).
      await repo.addTeamMemberAsGuardian(
        _g,
        const PlayerId('emma'),
        const UserId('luis'),
      );
      expect(functions.lastData('inviteGuardian'), {
        'groupId': 'g1',
        'playerId': 'emma',
        'uid': 'luis',
      });
    });

    test('maps refusals to failures', () async {
      final repo = FirestorePlayerRepository(db, functions);
      for (final (code, message, type) in [
        ('failed-precondition', 'too-many-players', isA<InvalidInput>()),
        ('failed-precondition', 'too-many-guardians', isA<InvalidInput>()),
        ('failed-precondition', 'player-already-claimed', isA<InvalidInput>()),
        ('failed-precondition', 'already-a-player', isA<InvalidInput>()),
        ('failed-precondition', 'already-linked', isA<InvalidInput>()),
        ('failed-precondition', 'team-archived', isA<PermissionDenied>()),
        ('not-found', 'no-player', isA<NotFound>()),
        ('failed-precondition', 'other', isA<UnknownFailure>()),
        ('resource-exhausted', 'slow', isA<RateLimited>()),
        ('permission-denied', 'no', isA<PermissionDenied>()),
        ('invalid-argument', 'bad', isA<InvalidInput>()),
        ('unavailable', 'offline', isA<Offline>()),
      ]) {
        functions.fail('removePlayer', code, message);
        await expectLater(
          repo.removePlayer(_g, const PlayerId('emma')),
          throwsA(type),
        );
      }
    });
  });

  group('FirestorePlayerRepository player details (PLAYER-12)', () {
    const emma = PlayerId('emma');
    const maria = UserId('maria');
    const coach = UserId('coach');

    /// Exactly the keys the rules allow (ARCH §6.2 `playerDetails`): no
    /// medical notes or their consent.
    const allowed = {
      'groupId',
      'dateOfBirth',
      'emergencyContacts',
      'notes',
      'updatedBy',
      'updatedAt',
    };

    Future<Map<String, dynamic>> stored() async =>
        (await db.doc('playerDetails/emma').get()).data()!;

    test('saves the shape the rules want', () async {
      final repo = FirestorePlayerRepository(db, functions);
      await repo.savePlayerDetails(
        const PlayerDetails(
          playerId: emma,
          groupId: _g,
          dateOfBirth: '2014-03-03',
          emergencyContacts: [
            EmergencyContact(
              name: ' Maria R ',
              phone: ' 555-0100 ',
              relationship: 'Mom',
            ),
            // No relationship: the key is left out.
            EmergencyContact(name: 'Luis', phone: '555-0101', relationship: ''),
            // Nothing filled in: dropped.
            EmergencyContact(name: ' ', phone: ''),
          ],
          notes: 'Wears glasses',
        ),
        by: maria,
      );
      final d = await stored();
      expect(d.keys.toSet(), allowed);
      expect(d['groupId'], 'g1');
      expect(d['dateOfBirth'], '2014-03-03');
      expect(d['emergencyContacts'], [
        {'name': 'Maria R', 'phone': '555-0100', 'relationship': 'Mom'},
        {'name': 'Luis', 'phone': '555-0101'},
      ]);
      expect(d['notes'], 'Wears glasses');
      expect(d['updatedBy'], 'maria');
      expect(d['updatedAt'], isA<Timestamp>());
    });

    test('with nothing but notes, leaves the rest empty', () async {
      final repo = FirestorePlayerRepository(db, functions);
      await repo.savePlayerDetails(
        const PlayerDetails(playerId: emma, groupId: _g, notes: 'Lefty'),
        by: coach,
      );
      final d = await stored();
      expect(d.keys.toSet(), allowed);
      expect(d['dateOfBirth'], isNull);
      expect(d['emergencyContacts'], isEmpty);
    });

    test('deletes the medical notes and consent of a record saved before '
        'they were removed', () async {
      final first = Timestamp.fromDate(DateTime.utc(2026));
      await db.doc('playerDetails/emma').set({
        'groupId': 'g1',
        'dateOfBirth': null,
        'emergencyContacts': <Object>[],
        'medicalNotes': 'Peanut allergy',
        'medicalConsentAt': first,
        'medicalConsentBy': 'maria',
        'notes': null,
        'updatedBy': 'maria',
        'updatedAt': first,
      });
      final repo = FirestorePlayerRepository(db, functions);
      final before = (await repo.watchPlayerDetails(emma).first)!;
      await repo.savePlayerDetails(
        before.copyWith(notes: 'Wears glasses'),
        by: coach,
      );
      final d = await stored();
      expect(d.keys.toSet(), allowed);
      expect(d['notes'], 'Wears glasses');
      expect(d['updatedBy'], 'coach');
    });

    test("watches one player's details, and a team's", () async {
      await db.doc('playerDetails/emma').set({
        'groupId': 'g1',
        'dateOfBirth': '2014-03-03',
        'emergencyContacts': [
          {'name': 'Maria', 'phone': '555-0100', 'relationship': 'Mom'},
          {'name': 'Luis', 'phone': '555-0101'},
          'not a contact',
        ],
        // Left from before medical notes were removed: never read.
        'medicalNotes': 'Peanut allergy',
        'medicalConsentAt': Timestamp.fromDate(DateTime.utc(2026)),
        'medicalConsentBy': 'maria',
        'notes': 'Wears glasses',
        'updatedBy': 'maria',
        'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 2)),
      });
      await db.doc('playerDetails/noah').set({
        'groupId': 'g1',
        'dateOfBirth': '2015-06-01',
      });
      await db.doc('playerDetails/x').set({
        'groupId': 'g2',
        'dateOfBirth': '2010-01-01',
      });
      final repo = FirestorePlayerRepository(db, functions);
      final d = (await repo.watchPlayerDetails(emma).first)!;
      expect(d.playerId, emma);
      expect(d.groupId, _g);
      expect(d.dateOfBirth, '2014-03-03');
      expect(d.emergencyContacts, const [
        EmergencyContact(name: 'Maria', phone: '555-0100', relationship: 'Mom'),
        EmergencyContact(name: 'Luis', phone: '555-0101'),
      ]);
      expect(d.notes, 'Wears glasses');
      expect(d.updatedBy, 'maria');
      expect(d.updatedAt!.toUtc(), DateTime.utc(2026, 2));
      // A player with no details yet.
      expect(
        await repo.watchPlayerDetails(const PlayerId('liam')).first,
        isNull,
      );

      final team = await repo.watchTeamPlayerDetails(_g).first;
      expect(team.map((d) => d.playerId.value), ['emma', 'noah']);
      expect(team.last.emergencyContacts, isEmpty);
      expect(team.last.notes, isNull);
    });

    test('a missing field reads as empty', () {
      final d = playerDetailsFromFirestore('emma', const {});
      expect(d.groupId, const GroupId(''));
      expect(d.dateOfBirth, isNull);
      expect(d.emergencyContacts, isEmpty);
      expect(d.updatedAt, isNull);
      final contact = playerDetailsFromFirestore('emma', const {
        'emergencyContacts': [<String, Object?>{}],
      }).emergencyContacts.single;
      expect(contact, const EmergencyContact(name: '', phone: ''));
    });

    test('deletes them', () async {
      await db.doc('playerDetails/emma').set({'groupId': 'g1'});
      final repo = FirestorePlayerRepository(db, functions);
      await repo.deletePlayerDetails(emma);
      expect((await db.doc('playerDetails/emma').get()).exists, isFalse);
    });

    test('maps refused writes to failures', () async {
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('unavailable', isA<Offline>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        final doc = db.doc('playerDetails/emma');
        whenCalling(Invocation.method(#set, null)).on(doc).thenThrow(_fs(code));
        whenCalling(Invocation.method(#delete, null))
            .on(doc)
            .thenThrow(_fs(code));
        final repo = FirestorePlayerRepository(db, functions);
        await expectLater(
          repo.savePlayerDetails(
            const PlayerDetails(playerId: emma, groupId: _g, notes: 'Lefty'),
            by: maria,
          ),
          throwsA(type),
        );
        await expectLater(repo.deletePlayerDetails(emma), throwsA(type));
      }
    });
  });

  group('FirestoreEventRepository', () {
    const tz = 'America/Chicago';
    EventDraft draft({DateTime? date, bool allDay = false}) => EventDraft(
      timeZone: tz,
      type: EventType.game,
      opponent: 'Hawks',
      homeAway: HomeAway.home,
      locationName: 'Field 3',
      locationAddress: '1 Main St',
      date: date ?? DateTime(2026, 10, 20),
      allDay: allDay,
      arriveMinutesBefore: 30,
      rsvpDeadline: DateTime.utc(2026, 10, 19),
      reminderOffsets: const [60],
    );

    test('creates, reads, updates, cancels, and deletes an event', () async {
      final repo = FirestoreEventRepository(db, functions);
      final id = await repo.createEvent(
        _g,
        draft(),
        createdBy: const UserId('coach'),
      );
      final d = (await db.doc('events/${id.value}').get()).data()!;
      // One team type: every event takes per-player RSVPs, so it's not
      // written any more.
      expect(d.containsKey('rsvpFor'), isFalse);
      expect(d['rsvpCounts'], {'going': 0, 'maybe': 0, 'notGoing': 0});
      expect(d['startDate'], isNull);
      expect(d['location'], {'name': 'Field 3', 'address': '1 Main St'});
      // No chat card unless asked; the team still hears (2026-11-10).
      expect(d['notifyTeam'], isTrue);
      expect(d['postToChat'], isFalse);

      final e = (await repo.watchEvent(id).first)!;
      expect(e.type, EventType.game);
      expect(e.title, 'vs. Hawks');
      expect(e.location!.name, 'Field 3');
      expect(e.location!.placeId, isNull);
      // #145: a Google Maps pin goes along with the words, and comes back.
      final pinned = await repo.createEvent(
        _g,
        draft().copyWith(locationPlaceId: 'ChIJfield3'),
        createdBy: const UserId('coach'),
      );
      expect(
        (await db.doc('events/${pinned.value}').get()).data()!['location'],
        {'name': 'Field 3', 'address': '1 Main St', 'placeId': 'ChIJfield3'},
      );
      expect(
        (await repo.watchEvent(pinned).first)!.location!.placeId,
        'ChIJfield3',
      );
      // #163: a note on where exactly goes along too, and is left out when
      // there's none, as events from before it were.
      expect(e.location!.note, '');
      final noted = await repo.createEvent(
        _g,
        draft().copyWith(locationNote: ' Gate B '),
        createdBy: const UserId('coach'),
      );
      expect(
        (await db.doc('events/${noted.value}').get()).data()!['location'],
        {'name': 'Field 3', 'address': '1 Main St', 'note': 'Gate B'},
      );
      expect((await repo.watchEvent(noted).first)!.location!.note, 'Gate B');
      expect(e.homeAway, HomeAway.home);
      expect(e.reminderOffsets, [60]);
      expect(e.canceledAt, isNull);

      await repo.updateEvent(e, draft(allDay: true), by: const UserId('coach'));
      final updated = (await db.doc('events/${id.value}').get()).data()!;
      expect(updated['allDay'], isTrue);
      expect(updated['startDate'], '2026-10-20');
      // An edit tells the team of its change unless asked not to (#179).
      expect(updated.containsKey('quietChangeAt'), isFalse);
      // Whose edit it was, so they aren't told of it themselves (#222).
      expect(updated['editedBy'], 'coach');
      expect(updated['editedAt'], isA<Timestamp>());
      await repo.updateEvent(
        e,
        draft(),
        by: const UserId('sam'),
        notify: false,
      );
      final quiet = (await db.doc('events/${id.value}').get()).data()!;
      expect(quiet['quietChangeAt'], isA<Timestamp>());
      expect(quiet['editedBy'], 'sam');
      expect(quiet['allDay'], isFalse);

      await repo.cancelEvent(e, const UserId('coach'));
      expect((await repo.watchEvent(id).first)!.canceledBy, 'coach');
      // As a cancel always was (the team told, nothing posted, no note),
      // it writes none of how it's done (#171).
      final canceled = (await db.doc('events/${id.value}').get()).data()!;
      for (final k in ['cancelNotify', 'cancelPost', 'cancelNote']) {
        expect(canceled.containsKey(k), isFalse, reason: k);
      }
      expect((await repo.watchEvent(id).first)!.cancelNote, isEmpty);
      await repo.deleteEvent(e);
      expect(await repo.watchEvent(id).first, isNull);
    });

    test(
      'marks events added one after another with the first one and '
      'whether more are coming, and one by itself with neither (#224)',
      () async {
        final repo = FirestoreEventRepository(db, functions);
        Future<Map<String, dynamic>> saved(EventId id) async =>
            (await db.doc('events/${id.value}').get()).data()!;
        const coach = UserId('coach');
        final alone = await saved(
          await repo.createEvent(_g, draft(), createdBy: coach),
        );
        expect(alone.keys, isNot(contains('addedWith')));
        expect(alone.keys, isNot(contains('moreComing')));
        // The first goes by its own ID, and the rest by the first's.
        final first = await repo.createEvent(
          _g,
          draft(),
          createdBy: coach,
          more: true,
        );
        expect((await saved(first))['addedWith'], first.value);
        expect((await saved(first))['moreComing'], isTrue);
        final last = await repo.createEvent(
          _g,
          draft(),
          createdBy: coach,
          addedWith: first,
        );
        expect((await saved(last))['addedWith'], first.value);
        expect((await saved(last))['moreComing'], isFalse);
        // The form was closed instead of saving another.
        final before = await saved(first);
        await repo.finishAdding(first);
        final after = await saved(first);
        expect(after['moreComing'], isFalse);
        expect(
          after..removeWhere((k, _) => k == 'moreComing' || k == 'updatedAt'),
          before..removeWhere((k, _) => k == 'moreComing' || k == 'updatedAt'),
        );
        // Such an event reads as any other.
        expect((await repo.watchEvent(first).first)!.title, 'vs. Hawks');
      },
    );

    test(
      "writes an event's website only when it has one, takes it off "
      'when the box is emptied, and reads only a web address (#185)',
      () async {
        final repo = FirestoreEventRepository(db, functions);
        Future<Map<String, dynamic>> saved(EventId id) async =>
            (await db.doc('events/${id.value}').get()).data()!;
        // None: the field isn't written, as on an event from before it.
        final plain = await repo.createEvent(
          _g,
          draft(),
          createdBy: const UserId('coach'),
        );
        expect((await saved(plain)).containsKey('website'), isFalse);
        expect((await repo.watchEvent(plain).first)!.website, isNull);
        // Typed without https://, saved as a link.
        final id = await repo.createEvent(
          _g,
          draft().copyWith(website: ' example.com/cup '),
          createdBy: const UserId('coach'),
        );
        expect((await saved(id))['website'], 'https://example.com/cup');
        final e = (await repo.watchEvent(id).first)!;
        expect(e.website, 'https://example.com/cup');
        // An edit changes it, and one with the box emptied takes the field
        // off the event.
        await repo.updateEvent(
          e,
          draft().copyWith(website: 'http://example.com/new'),
          by: const UserId('coach'),
        );
        expect((await saved(id))['website'], 'http://example.com/new');
        await repo.updateEvent(e, draft(), by: const UserId('coach'));
        expect((await saved(id)).containsKey('website'), isFalse);
        expect((await repo.watchEvent(id).first)!.website, isNull);
        // Something that isn't a web address, however it got there, is never
        // a link to open.
        for (final bad in <Object?>['javascript:alert(1)', 'example.com', 7]) {
          expect(
            eventFromFirestore('x', {'website': bad}).website,
            isNull,
            reason: '$bad',
          );
        }
        // A series' template sends the link, and null for none, which
        // clears it.
        expect(
          templateToJson(
            draft().copyWith(website: 'example.com').template,
          )['website'],
          'https://example.com',
        );
        final none = templateToJson(draft().template);
        expect(none.containsKey('website'), isTrue);
        expect(none['website'], isNull);
      },
    );

    test(
      'a cancel writes how it asked to be done, with the cancel (#171)',
      () async {
        final repo = FirestoreEventRepository(db, functions);
        Future<Map<String, dynamic>> cancel(CancelOptions how) async {
          final id = await repo.createEvent(
            const GroupId('g1'),
            draft(),
            createdBy: const UserId('coach'),
          );
          final e = (await repo.watchEvent(id).first)!;
          await repo.cancelEvent(e, const UserId('coach'), options: how);
          return (await db.doc('events/${id.value}').get()).data()!;
        }

        final quiet = await cancel(
          const CancelOptions(
            notify: false,
            postToChat: true,
            note: '  Rained out,\n makeup   TBD ',
          ),
        );
        expect(quiet['canceledBy'], 'coach');
        expect(quiet['cancelNotify'], isFalse);
        expect(quiet['cancelPost'], isTrue);
        expect(quiet['cancelNote'], 'Rained out, makeup TBD');
        // Only what differs from the old cancel is written.
        final posted = await cancel(const CancelOptions(postToChat: true));
        expect(posted.containsKey('cancelNotify'), isFalse);
        expect(posted['cancelPost'], isTrue);
        expect(posted.containsKey('cancelNote'), isFalse);
        final silent = await cancel(const CancelOptions(notify: false));
        expect(silent['cancelNotify'], isFalse);
        expect(silent.containsKey('cancelPost'), isFalse);
      },
    );

    test('lists upcoming, past, ranges, and the next in a series', () async {
      for (var day = 1; day <= 6; day++) {
        await db.doc('events/e$day').set({
          'groupId': 'g1',
          'type': 'practice',
          'title': 'Practice $day',
          'startAt': Timestamp.fromDate(DateTime.utc(2026, 10, day, 18)),
          'endAt': Timestamp.fromDate(DateTime.utc(2026, 10, day, 19)),
          'seriesId': 's1',
          'rsvpCounts': {'going': day},
        });
      }
      final repo = FirestoreEventRepository(db, functions);
      final now = DateTime.utc(2026, 10, 3, 12);
      final upcoming = await repo.watchUpcoming(_g, now, limit: 2).first;
      expect(upcoming.events.map((e) => e.id.value), ['e3', 'e4']);
      expect(upcoming.events.first.rsvpCounts.going, 3);
      // A doc without postToChat reads as no card, as the server reads it.
      expect(upcoming.events.first.postToChat, isFalse);
      expect(upcoming.events.first.notifyTeam, isTrue);
      final more = await repo.loadMore(
        _g,
        upcoming.next!,
        past: false,
        limit: 2,
      );
      expect(more.events.map((e) => e.id.value), ['e5', 'e6']);
      final past = await repo.watchPast(_g, now).first;
      expect(past.events.map((e) => e.id.value), ['e2', 'e1']);
      expect(past.next, isNull);
      final range = await repo
          .watchRange(_g, DateTime.utc(2026, 10, 2), DateTime.utc(2026, 10, 4))
          .first;
      expect(range.map((e) => e.id.value), ['e2', 'e3']);
      final next = await repo.watchNextInSeries(_g, 's1', now).first;
      expect(next!.id.value, 'e3');
      expect(await repo.watchNextInSeries(_g, 'none', now).first, isNull);
    });

    test(
      'reads every event in a range, past the first 100 (PLAYER-11)',
      () async {
        for (var i = 0; i < 105; i++) {
          await db.doc('events/r${i.toString().padLeft(3, '0')}').set({
            'groupId': 'g1',
            'type': 'practice',
            'title': 'Practice $i',
            'startAt': Timestamp.fromDate(
              DateTime.utc(2026, 6).add(Duration(hours: i)),
            ),
            'endAt': Timestamp.fromDate(
              DateTime.utc(2026, 6).add(Duration(hours: i + 1)),
            ),
          });
        }
        final repo = FirestoreEventRepository(db, functions);
        final all = await repo.eventsBetween(
          _g,
          DateTime.utc(2026, 6),
          DateTime.utc(2026, 7),
        );
        expect(all.length, 105);
        expect(all.first.title, 'Practice 0');
        expect(all.last.title, 'Practice 104');
        expect(
          await repo.eventsBetween(
            const GroupId('other'),
            DateTime.utc(2026, 6),
            DateTime.utc(2026, 7),
          ),
          isEmpty,
        );
      },
    );

    test('reads a series', () async {
      await db.doc('eventSeries/s1').set({
        'groupId': 'g1',
        'timeZone': tz,
        'createdBy': 'coach',
        'recurrence': {
          'freq': 'weekly',
          'interval': 2,
          'byWeekday': [2, 4],
          'startDate': '2026-10-01',
          'count': 8,
          'skipDates': ['2026-10-15'],
        },
      });
      final repo = FirestoreEventRepository(db, functions);
      final s = (await repo.watchSeries('s1').first)!;
      expect(s.recurrence.byWeekday, [2, 4]);
      expect(s.recurrence.count, 8);
      expect(s.recurrence.skipDates, ['2026-10-15']);
      expect(await repo.watchSeries('none').first, isNull);
      final sparse = seriesFromFirestore('s', const {});
      expect(sparse.recurrence.startDate, '1970-01-01');
    });

    test('reads a sparse or locally canceled event', () {
      final e = eventFromFirestore('e', const {
        'canceledBy': 'coach',
        'rsvpEnabled': false,
      });
      expect(e.type, EventType.other);
      expect(e.canceledAt, isNotNull);
      expect(e.rsvpEnabled, isFalse);
      expect(e.rsvpCounts, const RsvpCounts());
      expect(e.cancelNote, isEmpty);
    });

    test("reads a cancel's note as one tidy line (#171)", () {
      Event read(Object? note) =>
          eventFromFirestore('e', {'canceledBy': 'coach', 'cancelNote': note});
      expect(
        read(' Rained out,\n makeup TBD ').cancelNote,
        'Rained out, makeup TBD',
      );
      expect(read(7).cancelNote, isEmpty);
      expect(read(null).cancelNote, isEmpty);
    });

    test('maps write refusals to failures', () async {
      final event = eventFromFirestore('e1', const {'groupId': 'g1'});
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('not-found', isA<NotFound>()),
        ('unavailable', isA<Offline>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        whenCalling(Invocation.method(#delete, null))
            .on(db.doc('events/e1'))
            .thenThrow(_fs(code));
        await expectLater(
          FirestoreEventRepository(db, functions).deleteEvent(event),
          throwsA(type),
        );
      }
    });

    test('saves series through saveEventSeries', () async {
      functions.handlers['saveEventSeries'] = (_) => {
        'seriesId': 's1',
        'created': 8,
        'removedRsvps': 2,
        'removedPlans': 1,
      };
      final repo = FirestoreEventRepository(db, functions);
      const rule = Recurrence(
        freq: RepeatFreq.weekly,
        startDate: '2026-10-01',
        byWeekday: [2],
        count: 8,
      );
      final template = draft().template;
      final created = await repo.createSeries(_g, rule, template, dryRun: true);
      expect(created.seriesId, 's1');
      expect(created.created, 8);
      expect(created.removedRsvps, 2);
      expect(created.removedPlans, 1);
      final sent = functions.lastData('saveEventSeries')! as Map;
      expect(sent['action'], 'create');
      expect(sent['dryRun'], isTrue);
      expect((sent['recurrence'] as Map)['byWeekday'], [2]);
      expect((sent['template'] as Map)['opponent'], 'Hawks');

      await repo.updateSeries(
        const EventId('e1'),
        SeriesScope.following,
        template,
        recurrence: rule,
        date: '2026-10-08',
      );
      final update = functions.lastData('saveEventSeries')! as Map;
      expect(update['scope'], 'following');
      expect((update['template'] as Map)['date'], '2026-10-08');
      expect(update.containsKey('recurrence'), isTrue);
      // Notify team, checked unless the edit unchecked it (#179).
      expect(update['notify'], isTrue);
      await repo.updateSeries(
        const EventId('e1'),
        SeriesScope.thisEvent,
        template,
        recurrence: rule,
        notify: false,
      );
      final quiet = functions.lastData('saveEventSeries')! as Map;
      expect(quiet.containsKey('recurrence'), isFalse);
      expect(quiet['notify'], isFalse);
      await repo.cancelSeries(const EventId('e1'), SeriesScope.thisEvent);
      expect(functions.lastData('saveEventSeries'), {
        'action': 'cancel',
        'eventId': 'e1',
        'scope': 'this',
        // As a cancel always was (#171).
        'notify': true,
        'postToChat': false,
        'note': '',
        'dryRun': false,
      });
      await repo.cancelSeries(
        const EventId('e1'),
        SeriesScope.following,
        options: const CancelOptions(
          notify: false,
          postToChat: true,
          note: ' Season  over ',
        ),
      );
      expect(functions.lastData('saveEventSeries'), {
        'action': 'cancel',
        'eventId': 'e1',
        'scope': 'following',
        'notify': false,
        'postToChat': true,
        'note': 'Season over',
        'dryRun': false,
      });
      functions.handlers.remove('saveEventSeries');
      final deleted = await repo.deleteSeries(
        const EventId('e1'),
        SeriesScope.following,
      );
      expect(deleted.created, 0);
      expect(
        recurrenceToJson(
          const Recurrence(
            freq: RepeatFreq.daily,
            startDate: '2026-10-01',
            byWeekday: [1],
          ),
        )['byWeekday'],
        isEmpty,
      );
    });

    test('maps series refusals to failures', () async {
      final repo = FirestoreEventRepository(db, functions);
      for (final (code, message, type) in [
        ('permission-denied', 'no', isA<PermissionDenied>()),
        ('not-found', 'gone', isA<NotFound>()),
        ('invalid-argument', 'bad', isA<InvalidInput>()),
        ('failed-precondition', 'Team storage is full', isA<StorageFull>()),
        ('resource-exhausted', 'storage full', isA<StorageFull>()),
        ('resource-exhausted', 'slow down', isA<RateLimited>()),
        ('deadline-exceeded', 'late', isA<Offline>()),
        ('internal', 'boom', isA<UnknownFailure>()),
      ]) {
        functions.fail('saveEventSeries', code, message);
        await expectLater(
          repo.cancelSeries(const EventId('e1'), SeriesScope.thisEvent),
          throwsA(type),
        );
      }
    });

    test('posts a reminder in chat and emails RSVPs through their '
        'callables (SCHED-8, SCHED-14)', () async {
      final repo = FirestoreEventRepository(db, functions);
      await repo.repostToChat(const EventId('e1'));
      expect(functions.lastData('repostEvent'), {
        'eventId': 'e1',
        'audience': 'everyone',
      });
      // Only whoever hasn't RSVP'd (#161).
      await repo.repostToChat(
        const EventId('e1'),
        audience: ReminderAudience.unanswered,
      );
      expect(functions.lastData('repostEvent'), {
        'eventId': 'e1',
        'audience': 'unanswered',
      });

      functions.handlers['emailRsvpReminder'] = (_) => {
        'people': 3,
        'players': 2,
        'unreachable': 1,
        'failed': 0,
        'skipped': 0,
      };
      final count = await repo.emailRsvpReminder(
        const EventId('e1'),
        dryRun: true,
      );
      expect(count, (
        people: 3,
        players: 2,
        unreachable: 1,
        failed: 0,
        skipped: 0,
      ));
      expect(functions.lastData('emailRsvpReminder'), {
        'eventId': 'e1',
        'dryRun': true,
      });
      // Anything missing reads as none.
      functions.handlers['emailRsvpReminder'] = (_) => {'people': 2};
      expect(await repo.emailRsvpReminder(const EventId('e1')), (
        people: 2,
        players: 0,
        unreachable: 0,
        failed: 0,
        skipped: 0,
      ));
      expect(
        (functions.lastData('emailRsvpReminder')! as Map)['dryRun'],
        isFalse,
      );
    });

    test('maps reminder and RSVP email refusals to failures', () async {
      final repo = FirestoreEventRepository(db, functions);
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('not-found', isA<NotFound>()),
        ('resource-exhausted', isA<RateLimited>()),
        ('unavailable', isA<Offline>()),
        ('internal', isA<UnknownFailure>()),
      ]) {
        functions.fail('repostEvent', code);
        await expectLater(
          repo.repostToChat(const EventId('e1')),
          throwsA(type),
        );
      }
      // Answers closed before only whoever hasn't RSVP'd were reminded,
      // with the server's reason (#161).
      functions.fail('repostEvent', 'failed-precondition', 'deadline-passed');
      await expectLater(
        repo.repostToChat(
          const EventId('e1'),
          audience: ReminderAudience.unanswered,
        ),
        throwsA(
          isA<InvalidInput>().having(
            (e) => e.message,
            'message',
            'deadline-passed',
          ),
        ),
      );
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('not-found', isA<NotFound>()),
        ('resource-exhausted', isA<RateLimited>()),
        ('failed-precondition', isA<InvalidInput>()),
        ('deadline-exceeded', isA<Offline>()),
        ('internal', isA<UnknownFailure>()),
      ]) {
        functions.fail('emailRsvpReminder', code);
        await expectLater(
          repo.emailRsvpReminder(const EventId('e1')),
          throwsA(type),
        );
      }
    });
  });
}
