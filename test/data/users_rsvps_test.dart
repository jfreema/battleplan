// Data-layer tests (SPEC §8.1): profiles and RSVPs.
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/scheme_defaults.dart';
import 'package:battleplan/features/auth/data/firestore_user_repository.dart';
import 'package:battleplan/features/auth/domain/app_open.dart';
import 'package:battleplan/features/schedule/data/firestore_rsvp_repository.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import '../helpers/fake_functions.dart';

FirebaseException _fs(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  group('FirestoreUserRepository', () {
    late FakeFirebaseFirestore db;
    late FakeFunctions functions;
    late MockFirebaseStorage storage;
    late FirestoreUserRepository repo;

    setUp(() async {
      db = FakeFirebaseFirestore();
      functions = FakeFunctions();
      storage = MockFirebaseStorage();
      repo = FirestoreUserRepository(db, functions, storage);
      await db.doc('users/u1').set({
        'displayName': 'Alex Kim',
        'status': 'active',
        'email': 'alex@example.com',
        'themeMode': 'dark',
        'signInMethods': ['password', 'google.com'],
        'adultConfirmedAt': Timestamp.fromDate(DateTime.utc(2026)),
        'notificationPrefs': {
          'events': false,
          'eventsNew': true,
          'polls': false,
          'junk': 'x',
        },
      });
    });

    test('watches the profile, and reads legacy event switches', () async {
      final p = await repo.watchProfile('u1').first;
      expect(p!.displayName, 'Alex Kim');
      expect(p.themeMode, ThemePreference.dark);
      expect(p.signInMethods, ['password', 'google.com']);
      expect(p.adultConfirmedAt, isNotNull);
      expect(p.notificationPrefs, {
        NotificationPref.eventsNew: true,
        NotificationPref.eventsChanged: false,
        NotificationPref.polls: false,
      });
      expect(await repo.watchProfile('nobody').first, isNull);
      expect(notificationPrefsFromFirestore(null), isEmpty);
      final sparse = userProfileFromFirestore('x', const {});
      expect(sparse.status, UserStatus.active);
      // A profile with no theme yet has picked none: it sees the
      // platform's default (#142), or the app's own, Dark.
      expect(sparse.themeMode, ThemePreference.system);
      expect(sparse.pickedScheme, isNull);
      expect(schemeForThemeMode(sparse.themeMode), TeamScheme.dark);
      expect(
        userProfileFromFirestore('z', const {'themeMode': 'olive'}).themeMode,
        ThemePreference.olive,
      );
      expect(
        userProfileFromFirestore('y', const {'themeMode': 'candy'}).themeMode,
        ThemePreference.candy,
      );
    });

    test(
      'creates and finishes the profile through ensureUserProfile',
      () async {
        await repo.ensureProfile();
        expect(functions.lastData('ensureUserProfile'), isEmpty);
        await repo.ensureProfile(displayName: 'Alex', finishSetup: true);
        expect(functions.lastData('ensureUserProfile'), {
          'setup': {
            'displayName': 'Alex',
            'confirmAdult': true,
            'acceptTerms': true,
          },
        });
        for (final (code, type) in [
          ('invalid-argument', isA<InvalidInput>()),
          ('unauthenticated', isA<Unauthenticated>()),
          ('unavailable', isA<Offline>()),
          ('internal', isA<UnknownFailure>()),
        ]) {
          functions.fail('ensureUserProfile', code);
          await expectLater(repo.ensureProfile(), throwsA(type));
        }
      },
    );

    test('updates the name, scheme, and notification switches', () async {
      await repo.updateDisplayName('u1', '  Alex K  ');
      await repo.setColorScheme('u1', TeamScheme.light);
      await repo.setNotificationPref(
        'u1',
        NotificationPref.reminders,
        enabled: false,
      );
      final d = (await db.doc('users/u1').get()).data()!;
      expect(d['displayName'], 'Alex K');
      expect(d['displayNameLower'], 'alex k');
      expect(d['colorScheme'], 'light');
      expect((d['notificationPrefs'] as Map)['reminders'], isFalse);
      expect(
        () => repo.updateDisplayName('u1', '  '),
        throwsA(isA<InvalidInput>()),
      );
      expect(
        () => repo.updateDisplayName('u1', 'x' * 51),
        throwsA(isA<InvalidInput>()),
      );
    });

    test('saves, reads, and removes the phone number (#157)', () async {
      await repo.setPhone('u1', '  (225) 555-0100 ');
      var d = (await db.doc('users/u1').get()).data()!;
      expect(d['phone'], '(225) 555-0100');
      expect(userProfileFromFirestore('u1', d).phone, '(225) 555-0100');
      // Blank removes it.
      await repo.setPhone('u1', '   ');
      d = (await db.doc('users/u1').get()).data()!;
      expect(d.containsKey('phone'), isTrue);
      expect(d['phone'], isNull);
      expect(userProfileFromFirestore('u1', d).phone, isNull);
      expect(userProfileFromFirestore('z', const {'phone': ' '}).phone, isNull);
      expect(userProfileFromFirestore('z', const {'phone': 42}).phone, isNull);
      // As the rules: a digit, up to 30 characters.
      expect(
        () => repo.setPhone('u1', 'call me'),
        throwsA(isA<InvalidInput>()),
      );
      expect(() => repo.setPhone('u1', '1' * 31), throwsA(isA<InvalidInput>()));
      await repo.setPhone('u1', '1' * 30);
      expect((await db.doc('users/u1').get()).data()!['phone'], '1' * 30);
    });

    test('saves and reads the default color scheme and the icon color '
        '(SET-2, SET-8)', () async {
      await repo.setColorScheme('u1', TeamScheme.skyblue);
      await repo.setAvatarColor('u1', AvatarColor.grape);
      final d = (await db.doc('users/u1').get()).data()!;
      expect(d['colorScheme'], 'skyblue');
      expect(d['avatarColor'], 'grape');
      final p = userProfileFromFirestore('u1', d);
      expect(p.colorScheme, TeamScheme.skyblue);
      expect(p.pickedScheme, TeamScheme.skyblue);
      expect(p.avatarColor, AvatarColor.grape);
      // None picked: the old theme's scheme; an unknown value reads as none.
      final old = userProfileFromFirestore('z', const {
        'themeMode': 'dark',
        'colorScheme': 'olive',
        'avatarColor': 'red',
      });
      expect(old.colorScheme, isNull);
      expect(old.pickedScheme, TeamScheme.navy);
      expect(old.avatarColor, isNull);
    });

    test('maps update refusals to failures', () async {
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('unavailable', isA<Offline>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        final repo = FirestoreUserRepository(db, functions, storage);
        whenCalling(Invocation.method(#update, null))
            .on(db.doc('users/u1'))
            .thenThrow(_fs(code));
        await expectLater(
          repo.setColorScheme('u1', TeamScheme.navy),
          throwsA(type),
        );
      }
    });

    test('uploads a photo, replaces the old one, and caches its URL', () async {
      await repo.uploadPhoto('u1', Uint8List.fromList([1, 2, 3]));
      final first =
          (await db.doc('users/u1').get()).data()!['photoPath'] as String;
      expect(first, startsWith('users/u1/avatar/'));
      final url = await repo.photoUrl(first);
      expect(url, contains('users/u1/avatar'));
      expect(await repo.photoUrl(first), url);
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await repo.uploadPhoto('u1', Uint8List.fromList([4]));
      final second =
          (await db.doc('users/u1').get()).data()!['photoPath'] as String;
      expect(second, isNot(first));
      expect(await repo.photoUrl('users/u1/avatar/missing.jpg'), isNull);
    });

    group('saving which app opened (#169)', () {
      const app = (
        platform: DevicePlatform.ios,
        version: '1.5.4',
        build: '661',
      );
      String key(int i) => '${'0' * 19}$i';

      test("as the latest and as its install's entry, nothing else", () async {
        await repo.recordAppOpen('u1', id: key(1), app: app);
        final d = (await db.doc('users/u1').get()).data()!;
        final latest = d['app'] as Map<String, dynamic>;
        expect(latest, containsPair('id', key(1)));
        expect(latest, containsPair('platform', 'ios'));
        expect(latest, containsPair('version', '1.5.4'));
        expect(latest, containsPair('build', '661'));
        expect(latest['at'], isA<Timestamp>());
        final apps = d['apps'] as Map<String, dynamic>;
        expect(apps.keys, [key(1)]);
        // The same, but for the time, which the server sets alike for both
        // (the fake sets each its own).
        Map<String, dynamic> untimed(Object? m) =>
            Map.of(m! as Map<String, dynamic>)..remove('at');
        final entry = apps[key(1)] as Map<String, dynamic>;
        expect(untimed(entry), untimed(latest));
        expect(entry['at'], isA<Timestamp>());
        // A write of its own: the profile's own fields stay as they were.
        expect(d.containsKey('updatedAt'), isFalse);
        expect(d['displayName'], 'Alex Kim');
        // Another phone, on an older build.
        await repo.recordAppOpen(
          'u1',
          id: key(2),
          app: (platform: DevicePlatform.android, version: '1.5.2', build: ''),
        );
        final again = (await db.doc('users/u1').get()).data()!;
        final appsAgain = again['apps'] as Map<String, dynamic>;
        expect(appsAgain.keys.toSet(), {key(1), key(2)});
        expect(again['app'], containsPair('platform', 'android'));
        expect(appsAgain[key(1)], entry);
      });

      test('deletes the one opened longest ago past $appsKeptMax', () async {
        await db.doc('users/u1').update({
          'apps': {
            for (var i = 0; i < appsKeptMax; i++)
              key(i): {
                'id': key(i),
                'at': Timestamp.fromDate(DateTime.utc(2026, 11, 20 - i)),
              },
          },
        });
        // The same phone again keeps them all.
        await repo.recordAppOpen('u1', id: key(3), app: app);
        var apps = (await db.doc('users/u1').get()).data()!['apps'] as Map;
        expect(apps, hasLength(appsKeptMax));
        // A new one takes the place of the oldest, key 9.
        await repo.recordAppOpen('u1', id: 'a' * 20, app: app);
        apps = (await db.doc('users/u1').get()).data()!['apps'] as Map;
        expect(apps, hasLength(appsKeptMax));
        expect(apps.keys, isNot(contains(key(9))));
        expect(apps.keys, contains('a' * 20));
      });

      test('maps refusals to failures', () async {
        for (final (code, type) in [
          ('permission-denied', isA<PermissionDenied>()),
          ('unavailable', isA<Offline>()),
          ('aborted', isA<UnknownFailure>()),
        ]) {
          final db = FakeFirebaseFirestore();
          final repo = FirestoreUserRepository(db, functions, storage);
          await db.doc('users/u1').set({'displayName': 'Alex Kim'});
          whenCalling(Invocation.method(#update, null))
              .on(db.doc('users/u1'))
              .thenThrow(_fs(code));
          await expectLater(
            repo.recordAppOpen('u1', id: key(1), app: app),
            throwsA(type),
          );
        }
      });
    });

    test('removes the photo, so the icon shows initials (SET-8)', () async {
      await repo.uploadPhoto('u1', Uint8List.fromList([1, 2, 3]));
      expect((await db.doc('users/u1').get()).data()!['photoPath'], isNotNull);
      await repo.removePhoto('u1');
      expect((await db.doc('users/u1').get()).data()!['photoPath'], isNull);
      // Nothing to remove is fine too.
      await repo.removePhoto('u1');
      expect((await db.doc('users/u1').get()).data()!['photoPath'], isNull);
    });
  });

  group('FirestoreRsvpRepository', () {
    late FakeFirebaseFirestore db;
    late FirestoreRsvpRepository repo;
    const g = GroupId('g1');

    Event event(String id, DateTime start) => Event(
      id: EventId(id),
      groupId: g,
      type: EventType.practice,
      title: 'Practice',
      startAt: start,
      endAt: start.add(const Duration(hours: 1)),
      timeZone: 'America/Chicago',
      createdBy: 'coach',
    );

    RsvpAnswer answer(String id, RsvpStatus status) => RsvpAnswer(
      participant: Participant(
        type: ParticipantType.member,
        id: id,
        name: 'P $id',
      ),
      status: status,
    );

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreRsvpRepository(db);
    });

    test(
      'writes one record per event and participant, and watches it',
      () async {
        final e = event('e1', DateTime.utc(2026, 10, 20, 18));
        await repo.setRsvp(
          e,
          answer('alex', RsvpStatus.maybe),
          by: const UserId('alex'),
        );
        await repo.setRsvp(
          e,
          answer('alex', RsvpStatus.going),
          by: const UserId('alex'),
        );
        await repo.setRsvp(
          e,
          answer('sam', RsvpStatus.notGoing),
          by: const UserId('sam'),
        );
        final d = (await db.doc('rsvps/e1_alex').get()).data()!;
        expect(d['status'], 'going');
        expect(d['respondedBy'], 'alex');

        final all = await repo.watchForEvent(g, e.id).first;
        expect(all.map((r) => r.participantId), ['alex', 'sam']);
        expect(all.last.status, RsvpStatus.notGoing);

        final mine = await repo
            .watchMine(
              g,
              ['alex'],
              from: DateTime.utc(2026, 10),
              until: DateTime.utc(2026, 11),
            )
            .first;
        expect(mine.single.participantName, 'P alex');
        expect(await repo.watchMine(g, const []).first, isEmpty);
        expect(
          await repo.watchMine(g, [
            'alex',
          ], until: DateTime.utc(2026, 10)).first,
          isEmpty,
        );
      },
    );

    test("each player's answer is its own record (PLAYER-11)", () async {
      final e = event('e1', DateTime.utc(2026, 10, 20, 18));
      await repo.setRsvp(
        e,
        answer('p1', RsvpStatus.going),
        by: const UserId('maria'),
      );
      await repo.setRsvp(
        e,
        answer('p2', RsvpStatus.notGoing),
        by: const UserId('maria'),
      );
      final p1 = (await db.doc('rsvps/e1_p1').get()).data()!;
      final p2 = (await db.doc('rsvps/e1_p2').get()).data()!;
      expect(p1['status'], 'going');
      expect(p1.containsKey('note'), isFalse);
      expect(p2['status'], 'not_going');
      expect(p2['respondedBy'], 'maria');
      expect(p2['eventStartAt'], Timestamp.fromDate(e.startAt));
      // Changing one leaves the other as it was.
      await repo.setRsvp(
        e,
        answer('p2', RsvpStatus.going),
        by: const UserId('maria'),
      );
      expect((await db.doc('rsvps/e1_p1').get()).data()!['status'], 'going');
      expect((await db.doc('rsvps/e1_p2').get()).data()!['status'], 'going');
      expect((await repo.watchForEvent(g, e.id).first).length, 2);
    });

    test(
      'an answer is merged, so a note saved before #198 stays on it',
      () async {
        final e = event('e1', DateTime.utc(2026, 10, 20, 18));
        await db.doc('rsvps/e1_alex').set({
          'eventId': 'e1',
          'groupId': 'g1',
          'participantType': 'member',
          'participantId': 'alex',
          'status': 'maybe',
          'note': 'Old note',
        });
        await repo.setRsvp(
          e,
          answer('alex', RsvpStatus.going),
          by: const UserId('alex'),
        );
        final d = (await db.doc('rsvps/e1_alex').get()).data()!;
        expect(d['status'], 'going');
        // The server moves it to rsvpNotes; the app never blanks it.
        expect(d['note'], 'Old note');
      },
    );

    group('notes (#198)', () {
      const p = Participant(
        type: ParticipantType.player,
        id: 'p1',
        name: 'Mia',
      );

      test('saves a note in its own record, trimmed, and watches it', () async {
        final e = event('e1', DateTime.utc(2026, 10, 20, 18));
        await repo.setNote(e, p, '  Out of town ', by: const UserId('maria'));
        final d = (await db.doc('rsvpNotes/e1_p1').get()).data()!;
        expect(d['note'], 'Out of town');
        expect(d['eventId'], 'e1');
        expect(d['groupId'], 'g1');
        expect(d['participantType'], 'player');
        expect(d['participantId'], 'p1');
        expect(d['updatedBy'], 'maria');
        expect(d['eventStartAt'], Timestamp.fromDate(e.startAt));
        expect(d.containsKey('updatedAt'), isTrue);

        final all = await repo.watchNotesForEvent(g, e.id).first;
        expect(all.single.note, 'Out of town');
        expect(all.single.participantType, ParticipantType.player);
        expect(all.single.updatedBy, 'maria');
        // A parent reads only their own players' notes.
        expect(
          (await repo.watchNotesForEvent(g, e.id, participantIds: ['p1']).first)
              .single
              .participantId,
          'p1',
        );
        expect(
          await repo.watchNotesForEvent(g, e.id, participantIds: ['p2']).first,
          isEmpty,
        );
        expect(
          await repo.watchNotesForEvent(g, e.id, participantIds: []).first,
          isEmpty,
        );
      });

      test('an empty note deletes the record', () async {
        final e = event('e1', DateTime.utc(2026, 10, 20, 18));
        await repo.setNote(e, p, 'Leaving early', by: const UserId('maria'));
        await repo.setNote(e, p, '   ', by: const UserId('maria'));
        expect((await db.doc('rsvpNotes/e1_p1').get()).exists, isFalse);
        // Deleting one that isn't there is fine.
        await repo.setNote(e, p, '', by: const UserId('maria'));
      });

      test('watches notes over a time window, by participant', () async {
        await repo.setNote(
          event('e1', DateTime.utc(2026, 10, 20, 18)),
          p,
          'One',
          by: const UserId('maria'),
        );
        await repo.setNote(
          event('e2', DateTime.utc(2026, 11, 20, 18)),
          p,
          'Two',
          by: const UserId('maria'),
        );
        final oct = await repo
            .watchNotes(
              g,
              from: DateTime.utc(2026, 10),
              until: DateTime.utc(2026, 11),
            )
            .first;
        expect(oct.map((n) => n.note), ['One']);
        expect((await repo.watchNotes(g).first).length, 2);
        expect(await repo.watchNotes(g, participantIds: ['p9']).first, isEmpty);
        expect(
          (await repo.watchNotes(g, participantIds: ['p1']).first).length,
          2,
        );
      });

      test('maps a refused note to a failure', () async {
        final db = FakeFirebaseFirestore();
        whenCalling(Invocation.method(#set, null))
            .on(db.doc('rsvpNotes/e1_p1'))
            .thenThrow(_fs('permission-denied'));
        await expectLater(
          FirestoreRsvpRepository(db).setNote(
            event('e1', DateTime.utc(2026)),
            p,
            'x',
            by: const UserId('a'),
          ),
          throwsA(isA<PermissionDenied>()),
        );
      });

      test('reads a sparse note with defaults', () {
        final n = rsvpNoteFromFirestore(const {});
        expect(n.note, '');
        expect(n.participantType, ParticipantType.member);
        expect(n.updatedAt, isNull);
      });
    });

    test('reads past the first 100 of my answers', () async {
      for (var i = 0; i < 105; i++) {
        await repo.setRsvp(
          event(
            'e${i.toString().padLeft(3, '0')}',
            DateTime.utc(2026, 10).add(Duration(hours: i)),
          ),
          answer('alex', RsvpStatus.going),
          by: const UserId('alex'),
        );
      }
      expect((await repo.watchMine(g, ['alex']).first).length, 105);
      expect(
        (await repo.watchForEvent(g, const EventId('e000')).first).length,
        1,
      );
    });

    test('maps refusals to failures', () async {
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('unavailable', isA<Offline>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        whenCalling(Invocation.method(#set, null))
            .on(db.doc('rsvps/e1_alex'))
            .thenThrow(_fs(code));
        await expectLater(
          FirestoreRsvpRepository(db).setRsvp(
            event('e1', DateTime.utc(2026)),
            answer('alex', RsvpStatus.going),
            by: const UserId('alex'),
          ),
          throwsA(type),
        );
      }
    });

    test('reads a sparse record with defaults', () {
      final r = rsvpFromFirestore(const {});
      expect(r.status, RsvpStatus.going);
      expect(r.participantType, ParticipantType.member);
      expect(r.eventStartAt, isNull);
    });
  });
}
