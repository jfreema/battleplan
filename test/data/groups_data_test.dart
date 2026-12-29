// Data-layer tests (SPEC §8.1): teams and memberships.
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/groups/data/firestore_group_repository.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/groups/domain/season.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import '../helpers/fake_functions.dart';

const _g = GroupId('g1');
const _me = UserId('alex');

FirebaseException _fs(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  late FakeFirebaseFirestore db;
  late FakeFunctions functions;
  late MockFirebaseStorage storage;

  setUp(() async {
    db = FakeFirebaseFirestore();
    functions = FakeFunctions();
    storage = MockFirebaseStorage();
    await db.doc('groups/g1').set({
      'name': 'Thunder',
      'sport': 'softball',
      'teamType': 'adult',
      'memberCount': 3,
      'color': '#2F5BEA',
      'lastMessageAt': Timestamp.fromDate(DateTime.utc(2026, 10)),
      'lastMessagePreview': {'authorName': 'Sam', 'text': 'See you there'},
      'ownerId': 'coach',
      'timeZone': 'America/Denver',
      'settings': {
        'membersCanCreateEvents': true,
        'defaultReminderOffsets': [60, 1440],
      },
      'storageBytes': 1024,
      'storageQuotaBytes': 0,
      'chatTheme': {'bubbleColor': '#0F8A5F', 'background': 'pattern'},
      'pinnedMessageIds': ['m1', 7, 'm2'],
    });
  });

  group('FirestoreGroupRepository', () {
    test('reads a team with its settings, quota, and chat look', () async {
      final repo = FirestoreGroupRepository(db, functions, storage);
      final g = (await repo.watchGroup(_g).first)!;
      expect(g.name, 'Thunder');
      expect(g.sport, Sport.softball);
      expect(g.color, 0xFF2F5BEA);
      expect(g.lastMessagePreview, 'Sam: See you there');
      // A system line is by nobody, whichever way it says so: the words
      // alone, with no colon before them (#236).
      for (final author in <Object?>['', null]) {
        await db.doc('groups/g1').update({
          'lastMessagePreview': {
            'authorName': author,
            'text': 'Sam Porter joined',
          },
        });
        expect(
          (await repo.watchGroup(_g).first)!.lastMessagePreview,
          'Sam Porter joined',
        );
      }
      expect(g.timeZone, 'America/Denver');
      expect(g.settings.membersCanCreateEvents, isTrue);
      expect(g.settings.membersCanCreatePolls, isTrue);
      expect(g.settings.defaultReminderOffsets, [60, 1440]);
      expect(g.storageQuotaBytes, Limits.defaultStorageQuotaMb * bytesPerMb);
      expect(g.chatTheme!.background, ChatBackground.pattern);
      expect(g.chatTheme!.bubbleColor, 0xFF0F8A5F);
      // Pinned messages, oldest pin first (CHAT-15); anything but an ID
      // is skipped.
      expect(g.pinnedMessageIds, ['m1', 'm2']);
      // An old team's teamType is ignored; a missing kind is a team.
      expect(g.kind, GroupKind.team);
      expect(await repo.watchGroup(const GroupId('none')).first, isNull);
      final sparse = groupFromFirestore('x', const {
        'color': 'blue',
        'storageQuotaBytes': 5,
        'storageQuotaCustom': true,
      });
      expect(sparse.color, isNull);
      expect(sparse.storageQuotaBytes, 5);
      expect(sparse.storageQuotaCustom, isTrue);
      expect(g.storageQuotaCustom, isFalse);
      expect(sparse.settings, const GroupSettings());
      expect(sparse.pinnedMessageIds, isEmpty);
    });

    test('reads when the team was made and its player count, for the setup '
        'card (TEAM-1)', () {
      final made = DateTime.utc(2026, 11, 18, 15);
      final g = groupFromFirestore('x', {
        'createdAt': Timestamp.fromDate(made),
        'playerCount': 12,
        'memberCount': 4,
      });
      expect(g.createdAt!.isAtSameMomentAs(made), isTrue);
      expect(g.playerCount, 12);
      expect(g.memberCount, 4);
      // A team read without them: no date, so no card, and no players.
      final old = groupFromFirestore('y', const {});
      expect(old.createdAt, isNull);
      expect(old.playerCount, 0);
    });

    test('reads when a super admin archived the team from the panel, and the '
        "membership's mark of it (#203)", () {
      final when = DateTime.utc(2026, 12, 20, 15);
      final g = groupFromFirestore('x', {'hiddenAt': Timestamp.fromDate(when)});
      expect(g.isHidden, isTrue);
      expect(g.hiddenAt!.isAtSameMomentAs(when), isTrue);
      expect(
        groupFromFirestore('y', const {'hiddenAt': null}).isHidden,
        isFalse,
      );
      expect(groupFromFirestore('z', const {}).isHidden, isFalse);
      expect(
        membershipFromFirestore(const {
          'groupId': 'x',
          'uid': 'alex',
          'teamHidden': true,
        }).teamHidden,
        isTrue,
      );
      // Restored (false), and from before #203 (none).
      for (final d in [
        const {'groupId': 'x', 'uid': 'alex', 'teamHidden': false},
        const {'groupId': 'x', 'uid': 'alex'},
      ]) {
        expect(membershipFromFirestore(d).teamHidden, isFalse);
      }
    });

    test('reads a retired team color as its replacement (TEAM-5)', () {
      // Royal blue reads as Blue, Violet as Purple, as the team color and
      // as the chat look's message color; the stored value stays.
      final royal = groupFromFirestore('x', const {
        'color': '#1D4ED8',
        'chatTheme': {'bubbleColor': '#9333EA'},
      });
      expect(royal.color, 0xFF2F5BEA);
      expect(royal.chatTheme!.bubbleColor, 0xFF7C3AED);
      expect(
        groupFromFirestore('x', const {'color': '#9333EA'}).color,
        0xFF7C3AED,
      );
      // Colors still in the palette read as they are.
      for (final argb in teamColorValues) {
        final hex =
            '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
        expect(groupFromFirestore('x', {'color': hex}).color, argb);
      }
    });

    test(
      'creates a basic group through createGroup, saying so (TEAM-14)',
      () async {
        functions.handlers['createGroup'] = (_) => {'groupId': 'g1'};
        final repo = FirestoreGroupRepository(db, functions, storage);
        await repo.createGroup(
          name: 'Book club',
          sport: Sport.other,
          timeZone: 'UTC',
          kind: GroupKind.group,
        );
        expect(functions.lastData('createGroup'), {
          'name': 'Book club',
          'kind': 'group',
          'sport': 'other',
          'timeZone': 'UTC',
        });
        expect(groupFromFirestore('g1', {'kind': 'group'}).isGroup, isTrue);
        expect(groupFromFirestore('t1', {}).hasPlayers, isTrue);
      },
    );

    test('creates a team through createGroup', () async {
      functions.handlers['createGroup'] = (_) => {'groupId': 'new1'};
      final repo = FirestoreGroupRepository(db, functions, storage);
      final id = await repo.createGroup(
        name: 'Hawks',
        sport: Sport.basketball,
        timeZone: 'America/Chicago',
        color: '#C2410C',
        description: '',
      );
      expect(id, const GroupId('new1'));
      expect(functions.lastData('createGroup'), {
        'name': 'Hawks',
        'sport': 'basketball',
        'timeZone': 'America/Chicago',
        'color': '#C2410C',
      });
      await repo.createGroup(
        name: 'H',
        sport: Sport.other,
        timeZone: 'UTC',
        description: 'Rec league',
      );
      expect(
        (functions.lastData('createGroup')! as Map)['description'],
        'Rec league',
      );
      // The attempt's ID goes along, so a retry can't make a second team.
      await repo.createGroup(
        name: 'H',
        sport: Sport.other,
        timeZone: 'UTC',
        requestId: 'attempt-0001',
      );
      expect(
        (functions.lastData('createGroup')! as Map)['requestId'],
        'attempt-0001',
      );
      // On the web too, where the message arrives with its status.
      for (final web in [false, true]) {
        functions.web = web;
        for (final (code, message, type) in [
          (
            'failed-precondition',
            'email-not-verified',
            isA<EmailNotVerified>(),
          ),
          ('failed-precondition', 'too-many-teams', isA<TooManyTeams>()),
          ('resource-exhausted', 'slow', isA<RateLimited>()),
          ('permission-denied', 'no', isA<PermissionDenied>()),
          ('invalid-argument', 'bad', isA<InvalidInput>()),
          ('unavailable', 'offline', isA<Offline>()),
          ('internal', 'boom', isA<UnknownFailure>()),
        ]) {
          functions.fail('createGroup', code, message);
          await expectLater(
            repo.createGroup(name: 'X', sport: Sport.other, timeZone: 'UTC'),
            throwsA(
              type.having((f) => f.message, 'message', isNot(contains('['))),
            ),
          );
        }
      }
    });

    test('updates details, settings, logo, and chat look', () async {
      final repo = FirestoreGroupRepository(db, functions, storage);
      await repo.updateGroup(
        _g,
        name: ' Thunder FC ',
        sport: Sport.soccer,
        description: ' Rec ',
        settings: const GroupSettings(
          allowMaybe: false,
          defaultReminderOffsets: [30],
        ),
      );
      var d = (await db.doc('groups/g1').get()).data()!;
      expect(d['name'], 'Thunder FC');
      expect(d['nameLower'], 'thunder fc');
      expect(d['description'], 'Rec');
      expect((d['settings'] as Map)['allowMaybe'], isFalse);
      expect(d['color'], '#2F5BEA');

      await repo.uploadLogo(_g, Uint8List.fromList([1]));
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['photoPath'], startsWith('groups/g1/avatar/'));
      expect(await repo.photoUrl(d['photoPath'] as String), isNotNull);
      expect(await repo.photoUrl('missing'), isNull);

      final background = await repo.uploadChatBackground(
        _g,
        Uint8List.fromList([2]),
      );
      expect(background, startsWith('groups/g1/theme/'));
      await repo.updateChatTheme(
        _g,
        ChatTheme(
          bubbleColor: 0xFF0A0B0C,
          background: ChatBackground.photo,
          backgroundPath: background,
        ),
      );
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['chatTheme'], {
        'bubbleColor': '#0A0B0C',
        'background': 'photo',
        'backgroundPath': background,
      });
      await repo.updateChatTheme(_g, const ChatTheme());
      expect(
        ((await db.doc('groups/g1').get()).data()!['chatTheme']
            as Map)['bubbleColor'],
        isNull,
      );
      // "Team color" is saved as itself and read back as itself (#34).
      await repo.updateChatTheme(
        _g,
        const ChatTheme(bubbleColor: chatBubbleTeamColor),
      );
      expect(
        ((await db.doc('groups/g1').get()).data()!['chatTheme']
            as Map)['bubbleColor'],
        'team',
      );
      expect(
        (await repo.watchGroup(_g).first)!.chatTheme!.bubbleColor,
        chatBubbleTeamColor,
      );
      // The team's default color scheme (SET-2), read back on the team.
      expect((await repo.watchGroup(_g).first)!.colorScheme, isNull);
      await repo.updateColorScheme(_g, TeamScheme.navy);
      expect((await db.doc('groups/g1').get()).data()!['colorScheme'], 'navy');
      expect((await repo.watchGroup(_g).first)!.colorScheme, TeamScheme.navy);
      // System default (#73): none, deleted.
      await repo.updateColorScheme(_g, null);
      expect(
        (await db.doc('groups/g1').get()).data()!.containsKey('colorScheme'),
        isFalse,
      );
      expect((await repo.watchGroup(_g).first)!.colorScheme, isNull);
      expect(
        groupFromFirestore('x', const {'colorScheme': 'olive'}).colorScheme,
        isNull,
      );
      // Where new members' notifications start (TEAM-5, NOTIF-3): All
      // activity until the admins pick another, written outside settings.
      expect(
        (await repo.watchGroup(_g).first)!.newMemberNotificationLevel,
        NotificationLevel.all,
      );
      await repo.updateNewMemberNotificationLevel(_g, NotificationLevel.none);
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['newMemberNotificationLevel'], 'none');
      expect(
        (d['settings'] as Map?)?.containsKey('newMemberNotificationLevel'),
        isNot(isTrue),
      );
      expect(
        (await repo.watchGroup(_g).first)!.newMemberNotificationLevel,
        NotificationLevel.none,
      );
      // A value the app doesn't know reads as All activity, as the server
      // reads it.
      expect(
        groupFromFirestore('x', const {
          'newMemberNotificationLevel': 'quiet',
        }).newMemberNotificationLevel,
        NotificationLevel.all,
      );
      // Dues and the ledger (TEAM-17): Dues on and the ledger off until
      // the admins turn them, each its own field outside settings.
      var team = (await repo.watchGroup(_g).first)!;
      expect(team.has(TeamFeature.dues), isTrue);
      expect(team.has(TeamFeature.ledger), isFalse);
      await repo.setFeature(_g, TeamFeature.ledger, on: true);
      await repo.setFeature(_g, TeamFeature.dues, on: false);
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['ledgerEnabled'], isTrue);
      expect(d['duesEnabled'], isFalse);
      expect(
        (d['settings'] as Map?)?.containsKey('ledgerEnabled'),
        isNot(isTrue),
      );
      team = (await repo.watchGroup(_g).first)!;
      expect(team.has(TeamFeature.ledger), isTrue);
      expect(team.has(TeamFeature.dues), isFalse);
      // A direct conversation has neither.
      final direct = groupFromFirestore('x', const {
        'kind': 'direct',
        'duesEnabled': true,
        'ledgerEnabled': true,
      });
      expect(direct.has(TeamFeature.dues), isFalse);
      expect(direct.has(TeamFeature.ledger), isFalse);
      // Fees for Dues (#241): off until the admins turn it on, its own
      // field outside settings; anything but true is Dues.
      expect(team.duesAsFees, isFalse);
      expect(team.duesWord, 'dues');
      await repo.setDuesAsFees(_g, on: true);
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['duesAsFees'], isTrue);
      expect((d['settings'] as Map?)?.containsKey('duesAsFees'), isNot(isTrue));
      team = (await repo.watchGroup(_g).first)!;
      expect(team.duesWord, 'fees');
      expect(
        groupFromFirestore('x', const {'duesAsFees': 'fees'}).duesAsFees,
        isFalse,
      );
      // Hide past event reminders (#190): on until the admins turn it
      // off, its own field outside settings; and when a message of the
      // team was last hidden, which Functions write.
      expect(team.hidePastReminders, isTrue);
      expect(team.lastHiddenAt, isNull);
      await repo.setHidePastReminders(_g, on: false);
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['hidePastReminders'], isFalse);
      expect(
        (d['settings'] as Map?)?.containsKey('hidePastReminders'),
        isNot(isTrue),
      );
      await db.doc('groups/g1').update({
        'lastHiddenAt': Timestamp.fromDate(DateTime.utc(2026, 12, 12, 9)),
      });
      team = (await repo.watchGroup(_g).first)!;
      expect(team.hidePastReminders, isFalse);
      expect(
        team.lastHiddenAt!.isAtSameMomentAs(DateTime.utc(2026, 12, 12, 9)),
        isTrue,
      );
      // How close to an event a player's Can't go tells the coaches
      // (#197): 24 hours until the admins pick, its own field outside
      // settings, and 0 is any time.
      expect(team.notGoingAlertHours, 24);
      await repo.setNotGoingAlertHours(_g, 48);
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['notGoingAlertHours'], 48);
      expect(
        (d['settings'] as Map?)?.containsKey('notGoingAlertHours'),
        isNot(isTrue),
      );
      expect((await repo.watchGroup(_g).first)!.notGoingAlertHours, 48);
      await repo.setNotGoingAlertHours(_g, 0);
      expect((await repo.watchGroup(_g).first)!.notGoingAlertHours, 0);
      // Anything that isn't one of the choices reads as 24, as the server
      // reads it.
      for (final bad in <Object?>[7, 36.5, '48', null, true]) {
        expect(
          groupFromFirestore('x', {
            'notGoingAlertHours': bad,
          }).notGoingAlertHours,
          24,
          reason: '$bad',
        );
      }
      expect(
        groupFromFirestore('x', const {
          'notGoingAlertHours': 12.0,
        }).notGoingAlertHours,
        12,
      );
    });

    test('Coaches RSVP too is its own field, off until the admins turn it '
        'on, with the time it was first turned on kept (#199)', () async {
      await db.doc('groups/g1').set({'name': 'Thunder', 'kind': 'team'});
      final repo = FirestoreGroupRepository(db, functions, storage);
      var team = (await repo.watchGroup(_g).first)!;
      expect(team.coachesRsvp, isFalse);
      expect(team.coachesRsvpSince, isNull);
      expect(team.asksCoaches, isFalse);

      await repo.setCoachesRsvp(_g, on: true);
      var d = (await db.doc('groups/g1').get()).data()!;
      expect(d['coachesRsvp'], isTrue);
      expect(d['coachesRsvpSince'], isA<Timestamp>());
      expect(d['updatedAt'], isA<Timestamp>());
      // Outside settings, which older apps overwrite whole.
      expect(
        (d['settings'] as Map?)?.containsKey('coachesRsvp'),
        isNot(isTrue),
      );
      team = (await repo.watchGroup(_g).first)!;
      expect(team.coachesRsvp, isTrue);
      expect(team.asksCoaches, isTrue);
      final first = team.coachesRsvpSince;
      expect(first, isNotNull);

      // Off keeps the time, and on again doesn't move it, so the answers
      // the coaches gave in between come back.
      await db.doc('groups/g1').update({
        'coachesRsvpSince': Timestamp.fromDate(DateTime.utc(2026, 12, 1, 18)),
      });
      await repo.setCoachesRsvp(_g, on: false);
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['coachesRsvp'], isFalse);
      expect(
        (d['coachesRsvpSince'] as Timestamp).toDate().toUtc(),
        DateTime.utc(2026, 12, 1, 18),
      );
      team = (await repo.watchGroup(_g).first)!;
      expect(team.asksCoaches, isFalse);
      await repo.setCoachesRsvp(_g, on: true);
      d = (await db.doc('groups/g1').get()).data()!;
      expect(d['coachesRsvp'], isTrue);
      team = (await repo.watchGroup(_g).first)!;
      expect(team.coachesRsvp, isTrue);
      expect(
        team.coachesRsvpSince!.isAtSameMomentAs(DateTime.utc(2026, 12, 1, 18)),
        isTrue,
      );
      // Anything but true reads as off, and a group never asks.
      for (final bad in <Object?>['true', 1, null]) {
        expect(
          groupFromFirestore('x', {'coachesRsvp': bad}).coachesRsvp,
          isFalse,
          reason: '$bad',
        );
      }
      expect(
        groupFromFirestore('x', const {
          'kind': 'group',
          'coachesRsvp': true,
        }).asksCoaches,
        isFalse,
      );
    });

    test("a team's plan reads as Free unless the server put it on Pro or "
        'Premium (#201)', () {
      expect(groupFromFirestore('x', const {}).plan, TeamPlan.free);
      expect(groupFromFirestore('x', const {'plan': 'pro'}).plan, TeamPlan.pro);
      final premium = groupFromFirestore('x', const {'plan': 'premium'});
      expect(premium.plan, TeamPlan.premium);
      for (final bad in <Object?>['gold', 'Premium', '', 2, true, null]) {
        expect(
          groupFromFirestore('x', {'plan': bad}).plan,
          TeamPlan.free,
          reason: '$bad',
        );
      }
    });

    test(
      'Pester mode is three fields of its own, off at 3 days and 3 '
      'hours until the admins of a team on Premium change them (#202)',
      () async {
        await db.doc('groups/g1').set({
          'name': 'Thunder',
          'kind': 'team',
          'plan': 'premium',
        });
        final repo = FirestoreGroupRepository(db, functions, storage);
        var team = (await repo.watchGroup(_g).first)!;
        expect(team.pesterMode, isFalse);
        expect((team.pesterDays, team.pesterHours), (3, 3));
        expect(team.canPester(const Plans()), isTrue);
        expect(team.pesters(const Plans()), isFalse);

        await repo.setPesterMode(_g, on: true);
        await repo.setPesterDays(_g, 7);
        await repo.setPesterHours(_g, 1);
        final d = (await db.doc('groups/g1').get()).data()!;
        expect(d['pesterMode'], isTrue);
        expect(d['pesterDays'], 7);
        expect(d['pesterHours'], 1);
        expect(d['updatedAt'], isA<Timestamp>());
        // Outside settings, which older apps overwrite whole.
        expect(d['settings'], isNull);
        team = (await repo.watchGroup(_g).first)!;
        expect(team.pesters(const Plans()), isTrue);
        expect((team.pesterDays, team.pesterHours), (7, 1));
        await repo.setPesterMode(_g, on: false);
        team = (await repo.watchGroup(_g).first)!;
        expect(team.pesters(const Plans()), isFalse);
        expect(team.pesterDays, 7);

        // Anything but true is off, and a time that isn't a choice reads as
        // the default, as the server reads it.
        for (final bad in <Object?>['true', 1, null]) {
          expect(
            groupFromFirestore('x', {'pesterMode': bad}).pesterMode,
            isFalse,
            reason: '$bad',
          );
        }
        for (final bad in <Object?>[0, 4, 14, '3', null, 2.5]) {
          expect(
            groupFromFirestore('x', {'pesterDays': bad}).pesterDays,
            3,
            reason: '$bad',
          );
        }
        for (final bad in <Object?>[0, 5, 25, 48, '3', null]) {
          expect(
            groupFromFirestore('x', {'pesterHours': bad}).pesterHours,
            3,
            reason: '$bad',
          );
        }
        // Up to 24 hours (#207).
        expect(
          groupFromFirestore('x', const {'pesterHours': 24}).pesterHours,
          24,
        );
        expect(
          groupFromFirestore('x', const {'pesterDays': 5.0}).pesterDays,
          5,
        );
        // Not on a plan with it (Premium, as it ships), or a basic group:
        // there's none.
        expect(
          groupFromFirestore('x', const {
            'pesterMode': true,
          }).pesters(const Plans()),
          isFalse,
        );
        expect(
          groupFromFirestore('x', const {
            'kind': 'group',
            'plan': 'premium',
            'pesterMode': true,
          }).pesters(const Plans()),
          isFalse,
        );
      },
    );

    test('maps write refusals to failures', () async {
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('unavailable', isA<Offline>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        final repo = FirestoreGroupRepository(db, functions, storage);
        whenCalling(Invocation.method(#update, null))
            .on(db.doc('groups/g1'))
            .thenThrow(_fs(code));
        await expectLater(repo.updateGroup(_g, name: 'X'), throwsA(type));
        if (code != 'unavailable') {
          await expectLater(
            repo.updateChatTheme(_g, const ChatTheme()),
            throwsA(type),
          );
          await expectLater(
            repo.updateColorScheme(_g, TeamScheme.dark),
            throwsA(type),
          );
          await expectLater(
            repo.updateNewMemberNotificationLevel(_g, NotificationLevel.none),
            throwsA(type),
          );
          await expectLater(repo.setNotGoingAlertHours(_g, 12), throwsA(type));
          await expectLater(repo.uploadLogo(_g, Uint8List(1)), throwsA(type));
        }
        // Coaches RSVP too (#199) reads the team in a transaction, which
        // is refused or fails as a whole.
        whenCalling(Invocation.method(#get, null))
            .on(db.doc('groups/g1'))
            .thenThrow(_fs(code));
        await expectLater(repo.setCoachesRsvp(_g, on: true), throwsA(type));
      }
    });

    test('runs owner actions through callables', () async {
      final repo = FirestoreGroupRepository(db, functions, storage);
      await repo.transferOwnership(_g, _me);
      await repo.leave(_g);
      await repo.setArchived(_g, archived: true);
      await repo.deleteGroup(_g, 'Thunder');
      await repo.setStorageQuota(_g, 750);
      expect(functions.calls.map((c) => c.$1), [
        'transferOwnership',
        'leaveGroup',
        'archiveGroup',
        'deleteGroup',
        'admin.setGroupQuota',
      ]);
      expect(functions.lastData('admin.setGroupQuota'), {
        'groupId': 'g1',
        'quotaMb': 750,
      });
      // Back on the default (STORE-6).
      await repo.setStorageQuota(_g, null);
      expect(functions.lastData('admin.setGroupQuota'), {
        'groupId': 'g1',
        'quotaMb': null,
      });
      for (final (code, message, type) in [
        (
          'failed-precondition',
          'owner-must-transfer',
          isA<OwnerMustTransfer>(),
        ),
        ('invalid-argument', 'bad', isA<InvalidInput>()),
        ('permission-denied', 'no', isA<PermissionDenied>()),
        ('not-found', 'gone', isA<NotFound>()),
        ('deadline-exceeded', 'late', isA<Offline>()),
        ('internal', 'boom', isA<UnknownFailure>()),
      ]) {
        functions.fail('leaveGroup', code, message);
        await expectLater(repo.leave(_g), throwsA(type));
      }
    });

    test('turns a special edition theme on and off through '
        'setTeamSpecialScheme (#208)', () async {
      final repo = FirestoreGroupRepository(db, functions, storage);
      await repo.setSpecialScheme(_g, TeamScheme.uglysweatergreen);
      expect(functions.lastData('setTeamSpecialScheme'), {
        'groupId': 'g1',
        'scheme': 'uglysweatergreen',
      });
      await repo.setSpecialScheme(_g, null);
      expect(functions.lastData('setTeamSpecialScheme'), {
        'groupId': 'g1',
        'scheme': null,
      });
      // The rules let no client write it, so nothing went to the team.
      expect((await db.doc('groups/g1').get()).data()?['specialScheme'], null);
      for (final (code, message, type) in [
        ('permission-denied', 'Team admins only.', isA<PermissionDenied>()),
        ('failed-precondition', 'not-in-plan', isA<UnknownFailure>()),
        ('invalid-argument', 'bad', isA<InvalidInput>()),
      ]) {
        functions.fail('setTeamSpecialScheme', code, message);
        await expectLater(
          repo.setSpecialScheme(_g, TeamScheme.uglysweatergreen),
          throwsA(type),
        );
      }
    });

    test('starts a new season through startNewSeason (TEAM-16)', () async {
      final repo = FirestoreGroupRepository(db, functions, storage);
      functions.handlers['startNewSeason'] = (_) => {
        'groupId': 'spring',
        'leftOut': 2,
      };
      final made = await repo.startNewSeason(
        _g,
        name: 'Thunder Spring',
        choices: const SeasonChoices(staff: false, documents: true),
        requestId: 'attempt-0001',
      );
      expect(made, (groupId: const GroupId('spring'), leftOut: 2));
      expect(functions.lastData('startNewSeason'), {
        'groupId': 'g1',
        'name': 'Thunder Spring',
        'players': true,
        'staff': false,
        'members': true,
        'documents': true,
        'plays': false,
        // The ledger's balance carries over only when asked (#182).
        'ledgerBalance': false,
        'requestId': 'attempt-0001',
      });
      // A retry of one that finished says nothing of who was left out.
      functions.handlers['startNewSeason'] = (_) => {'groupId': 'spring'};
      expect(
        (await repo.startNewSeason(
          _g,
          name: 'Thunder Spring',
          choices: const SeasonChoices(),
        )).leftOut,
        0,
      );
      for (final (code, message, type) in [
        ('failed-precondition', 'email-not-verified', isA<EmailNotVerified>()),
        ('failed-precondition', 'too-many-teams', isA<TooManyTeams>()),
        ('failed-precondition', 'team-archived', isA<PermissionDenied>()),
        ('resource-exhausted', 'slow', isA<RateLimited>()),
        ('permission-denied', 'no', isA<PermissionDenied>()),
        ('invalid-argument', 'bad', isA<InvalidInput>()),
        ('unavailable', 'offline', isA<Offline>()),
        ('internal', 'boom', isA<UnknownFailure>()),
      ]) {
        functions.fail('startNewSeason', code, message);
        await expectLater(
          repo.startNewSeason(_g, name: 'X', choices: const SeasonChoices()),
          throwsA(type),
        );
      }
    });

    test('reads the team its next season is (TEAM-16)', () async {
      final repo = FirestoreGroupRepository(db, functions, storage);
      expect((await repo.watchGroup(_g).first)!.nextSeasonId, isNull);
      await db.doc('groups/g1').update({'nextSeasonId': 'spring'});
      expect(
        (await repo.watchGroup(_g).first)!.nextSeasonId,
        const GroupId('spring'),
      );
    });
  });

  group('FirestoreMemberRepository', () {
    setUp(() async {
      await db.doc('groupMembers/g1_alex').set({
        'groupId': 'g1',
        'uid': 'alex',
        'role': 'admin',
        'displayName': 'Alex Kim',
        'notificationLevel': 'important',
        'title': 'Assistant coach',
      });
      await db.doc('groupMembers/g1_sam').set({
        'groupId': 'g1',
        'uid': 'sam',
        'displayName': 'Sam',
        'pending': true,
      });
      await db.doc('groupMembers/g2_alex').set({
        'groupId': 'g2',
        'uid': 'alex',
        'role': 'owner',
      });
    });

    test("reads the roster once, the phone's copy first and then the server's (#54)", () async {
      final repo = FirestoreMemberRepository(db, functions);
      final once = await repo.fetchRoster(_g);
      expect([for (final m in once) m.uid.value], ['alex', 'sam']);
      final lists = await repo.fetchRosterCacheFirst(_g).toList();
      // The server's comes last, everyone on the team; the device's copy,
      // when it has one, before it.
      expect(lists.length, inInclusiveRange(1, 2));
      expect([for (final m in lists.last) m.uid.value], ['alex', 'sam']);
      // A team with nobody on it here: the server's answer alone.
      final none = await repo
          .fetchRosterCacheFirst(const GroupId('none'))
          .toList();
      expect(none, hasLength(1));
      expect(none.single, isEmpty);
    });

    test('watches the roster and my memberships', () async {
      final repo = FirestoreMemberRepository(db, functions);
      final roster = await repo.watchRoster(_g).first;
      expect(roster.length, 2);
      final alex = roster.firstWhere((m) => m.uid == _me);
      expect(alex.role, MemberRole.admin);
      expect(alex.notificationLevel, NotificationLevel.important);
      expect(alex.title, 'Assistant coach');
      expect(roster.firstWhere((m) => m.uid != _me).pending, isTrue);
      final mine = await repo.watchMyMemberships(_me).first;
      expect(mine.map((m) => m.groupId.value), unorderedEquals(['g1', 'g2']));
    });

    test('reads who is read-only, and how many are (TEAM-18, #218)', () async {
      await db.doc('groupMembers/g1_sam').update({'readOnly': true});
      final roster = await FirestoreMemberRepository(
        db,
        functions,
      ).watchRoster(_g).first;
      expect(
        {for (final m in roster) m.uid.value: m.isReadOnly},
        // A mark missing is no mark.
        {'alex': false, 'sam': true},
      );
      final groups = FirestoreGroupRepository(db, functions, storage);
      await db.doc('groups/g1').set({'memberCount': 12});
      var group = (await groups.watchGroup(_g).first)!;
      expect((group.readOnlyCount, group.answeringCount), (0, 12));
      await db.doc('groups/g1').update({'readOnlyCount': 2});
      group = (await groups.watchGroup(_g).first)!;
      expect((group.readOnlyCount, group.answeringCount), (2, 10));
    });

    test('edits my own notification settings and read marker', () async {
      final repo = FirestoreMemberRepository(db, functions);
      await repo.setNotificationLevel(_g, _me, NotificationLevel.none);
      await repo.setMutedUntil(_g, _me, DateTime.utc(2026, 10, 13));
      await repo.markRead(_g, _me);
      var d = (await db.doc('groupMembers/g1_alex').get()).data()!;
      expect(d['notificationLevel'], 'none');
      expect(d['mutedUntil'], isA<Timestamp>());
      expect(d['lastReadAt'], isNotNull);
      await repo.setMutedUntil(_g, _me, null);
      d = (await db.doc('groupMembers/g1_alex').get()).data()!;
      expect(d['mutedUntil'], isNull);
    });

    test('shares and stops sharing my phone and email in its own record, '
        'clearing what the membership carried (TEAM-10, #45)', () async {
      final repo = FirestoreMemberRepository(db, functions);
      // A membership from before #45, still carrying a phone.
      await db.doc('groupMembers/g1_alex').update({'contactPhone': '555 0000'});
      await repo.setContact(
        _g,
        _me,
        phone: ' 555 0100 ',
        email: 'alex@example.com',
      );
      var record = (await db.doc('memberContacts/g1_alex').get()).data()!;
      expect(record['groupId'], 'g1');
      expect(record['uid'], 'alex');
      expect(record['phone'], '555 0100');
      expect(record['email'], 'alex@example.com');
      final d = (await db.doc('groupMembers/g1_alex').get()).data()!;
      expect(d.containsKey('contactPhone'), isFalse);
      expect(d.containsKey('contactEmail'), isFalse);
      expect(await repo.watchContact(_g, _me).first, (
        phone: '555 0100',
        email: 'alex@example.com',
      ));
      // Blank is the same as not shared.
      await repo.setContact(_g, _me, phone: '  ', email: 'alex@example.com');
      record = (await db.doc('memberContacts/g1_alex').get()).data()!;
      expect(record['phone'], isNull);
      expect(await repo.watchContact(_g, _me).first, (
        phone: null,
        email: 'alex@example.com',
      ));
      // Stopping both deletes the record.
      await repo.setContact(_g, _me);
      expect((await db.doc('memberContacts/g1_alex').get()).exists, isFalse);
      expect(await repo.watchContact(_g, _me).first, isNull);
      // A blank stored value reads as not shared.
      expect(
        sharedContactFromFirestore(const {'phone': ' ', 'email': ''}),
        isNull,
      );
      expect(
        membershipFromFirestore(const {
          'groupId': 'g1',
          'uid': 'x',
          'contactEmail': ' ',
        }).sharesContact,
        isFalse,
      );
    });

    test('saves the color scheme I see the team in, and reads my icon color '
        '(SET-2, SET-8)', () async {
      final repo = FirestoreMemberRepository(db, functions);
      await repo.setMyColorScheme(_g, _me, TeamScheme.navy);
      final d = (await db.doc('groupMembers/g1_alex').get()).data()!;
      expect(d['colorScheme'], 'navy');
      // Taking it back deletes the field, so the team default reaches me.
      await repo.clearMyColorScheme(_g, _me);
      expect(
        (await db.doc('groupMembers/g1_alex').get()).data(),
        isNot(contains('colorScheme')),
      );
      await repo.setMyColorScheme(_g, _me, TeamScheme.navy);
      await db.doc('groupMembers/g1_alex').update({'avatarColor': 'mint'});
      final alex = (await repo.watchRoster(_g).first).firstWhere(
        (m) => m.uid == _me,
      );
      expect(alex.colorScheme, TeamScheme.navy);
      expect(alex.avatarColor, AvatarColor.mint);
      // An unknown value reads as none: follow the default, the hashed color.
      final odd = membershipFromFirestore(const {
        'groupId': 'g1',
        'uid': 'x',
        'colorScheme': 'olive',
        'avatarColor': 'red',
      });
      expect(odd.colorScheme, isNull);
      expect(odd.avatarColor, isNull);
    });

    test('a pick made while a special edition scheme is on is saved as made '
        'over it, by when it was turned on (#200)', () async {
      final repo = FirestoreMemberRepository(db, functions);
      final since = DateTime.utc(2026, 12, 20, 15, 0, 0, 123);
      await repo.setMyColorScheme(_g, _me, TeamScheme.navy, over: since);
      var d = (await db.doc('groupMembers/g1_alex').get()).data()!;
      expect(d['colorScheme'], 'navy');
      expect(d['colorSchemeOver'], since.millisecondsSinceEpoch);
      final alex = (await repo.watchRoster(_g).first).firstWhere(
        (m) => m.uid == _me,
      );
      expect(alex.colorSchemeOver, since.millisecondsSinceEpoch);
      // A pick with none on names none, and takes the old mark away.
      await repo.setMyColorScheme(_g, _me, TeamScheme.sky);
      d = (await db.doc('groupMembers/g1_alex').get()).data()!;
      expect(d['colorScheme'], 'sky');
      expect(d, isNot(contains('colorSchemeOver')));
      // Taking the pick back takes the mark with it.
      await repo.setMyColorScheme(_g, _me, TeamScheme.navy, over: since);
      await repo.clearMyColorScheme(_g, _me);
      d = (await db.doc('groupMembers/g1_alex').get()).data()!;
      expect(d, isNot(contains('colorScheme')));
      expect(d, isNot(contains('colorSchemeOver')));
      // Anything but a number reads as no mark.
      expect(
        membershipFromFirestore(const {
          'groupId': 'g1',
          'uid': 'x',
          'colorSchemeOver': 'yesterday',
        }).colorSchemeOver,
        isNull,
      );
    });

    test("reads a team's special edition scheme and when it was turned on, "
        'and nothing that is not one (#200)', () {
      final since = DateTime.utc(2026, 12, 20, 15);
      final on = groupFromFirestore('x', {
        'colorScheme': 'army',
        'specialScheme': {
          'scheme': 'uglysweatergreen',
          'since': Timestamp.fromDate(since),
          'by': 'boss',
        },
      });
      expect(on.specialScheme, TeamScheme.uglysweatergreen);
      expect(on.specialSchemeSince!.toUtc(), since);
      // The team's own default is beside it, untouched.
      expect(on.colorScheme, TeamScheme.army);
      // None, a scheme anyone can pick, one this build doesn't know, or
      // something that isn't a map: no special edition.
      for (final value in [
        null,
        'uglysweatergreen',
        {'scheme': 'navy', 'since': Timestamp.fromDate(since)},
        {'scheme': 'ugliestsweaterred', 'since': Timestamp.fromDate(since)},
        {'since': Timestamp.fromDate(since)},
      ]) {
        final g = groupFromFirestore('x', {'specialScheme': value});
        expect(g.specialScheme, isNull, reason: '$value');
        expect(g.specialSchemeSince, isNull, reason: '$value');
      }
    });

    test('saves what I said to "Who are you here for?" without picking a '
        'player (PLAYER-3)', () async {
      final repo = FirestoreMemberRepository(db, functions);
      Future<HereFor?> mine() async => (await repo.watchRoster(_g).first)
          .firstWhere((m) => m.uid == _me)
          .hereFor;
      // Nothing said yet.
      expect(await mine(), isNull);
      await repo.setMyHereFor(_g, _me, HereFor.later);
      expect(
        (await db.doc('groupMembers/g1_alex').get()).data()!['hereFor'],
        'later',
      );
      expect(await mine(), HereFor.later);
      await repo.setMyHereFor(_g, _me, HereFor.nobody);
      expect(await mine(), HereFor.nobody);
      // An unknown value reads as not said, so the team asks again.
      expect(
        membershipFromFirestore(const {
          'groupId': 'g1',
          'uid': 'x',
          'hereFor': 'somebody',
        }).hereFor,
        isNull,
      );
    });

    test('puts away the setup card for me (TEAM-1)', () async {
      final repo = FirestoreMemberRepository(db, functions);
      Future<bool> closed() async => (await repo.watchRoster(_g).first)
          .firstWhere((m) => m.uid == _me)
          .setupClosed;
      expect(await closed(), isFalse);
      await repo.closeMySetup(_g, _me);
      expect(
        (await db.doc('groupMembers/g1_alex').get()).data()!['setupClosed'],
        isTrue,
      );
      expect(await closed(), isTrue);
      // Anything but true reads as open.
      expect(
        membershipFromFirestore(const {
          'groupId': 'g1',
          'uid': 'x',
          'setupClosed': 'yes',
        }).setupClosed,
        isFalse,
      );
    });

    test(
      'maps my-settings refusals to failures, and ignores a missed read marker',
      () async {
        for (final (code, type) in [
          ('permission-denied', isA<PermissionDenied>()),
          ('not-found', isA<NotFound>()),
          ('unavailable', isA<Offline>()),
          ('aborted', isA<UnknownFailure>()),
        ]) {
          final db = FakeFirebaseFirestore();
          final repo = FirestoreMemberRepository(db, functions);
          whenCalling(Invocation.method(#update, null))
              .on(db.doc('groupMembers/g1_alex'))
              .thenThrow(_fs(code));
          await expectLater(
            repo.setNotificationLevel(_g, _me, NotificationLevel.all),
            throwsA(type),
          );
          await repo.markRead(_g, _me);
        }
      },
    );

    test(
      'changes roles, removes, and adds by email through callables',
      () async {
        functions.handlers['addMemberByEmail'] = (_) => {
          'added': 1,
          'invited': 2,
          'alreadyMembers': 0,
          'problems': ['bad@'],
          'emailFailed': ['pat@example.com', 'bo@rival.com'],
          // BattlePlan never emails this one (#215).
          'emailBlocked': ['bo@rival.com'],
        };
        final repo = FirestoreMemberRepository(db, functions);
        await repo.updateMember(
          _g,
          _me,
          role: MemberRole.member,
          title: 'Coach',
        );
        expect(functions.lastData('updateGroupMember'), {
          'groupId': 'g1',
          'uid': 'alex',
          'role': 'member',
          'title': 'Coach',
        });
        await repo.updateMember(_g, _me, clearTitle: true);
        expect(functions.lastData('updateGroupMember'), {
          'groupId': 'g1',
          'uid': 'alex',
          'title': null,
        });
        // Read-only (TEAM-18): only that is sent; the server turns Coach
        // and Play maker off with it.
        await repo.updateMember(_g, const UserId('sam'), readOnly: true);
        expect(functions.lastData('updateGroupMember'), {
          'groupId': 'g1',
          'uid': 'sam',
          'readOnly': true,
        });
        await repo.removeMember(_g, const UserId('sam'));
        await repo.resendSetupEmail(_g, const UserId('sam'));
        // A member's profile phone and account email for an admin or a
        // coach (TEAM-3, tasks 621 and 622).
        functions.handlers['memberAccountContact'] = (_) => {
          'email': 'sam@example.com',
          'phone': '(225) 555-0123',
        };
        expect(await repo.accountContact(_g, const UserId('sam')), (
          phone: '(225) 555-0123',
          email: 'sam@example.com',
        ));
        expect(functions.lastData('memberAccountContact'), {
          'groupId': 'g1',
          'uid': 'sam',
        });
        for (final none in [
          {'email': null, 'phone': null},
          {'email': '', 'phone': ' '},
          <String, Object?>{},
          null,
        ]) {
          functions.handlers['memberAccountContact'] = (_) => none;
          expect(await repo.accountContact(_g, const UserId('sam')), (
            phone: null,
            email: null,
          ));
        }
        functions.fail('memberAccountContact', 'permission-denied');
        await expectLater(
          repo.accountContact(_g, const UserId('sam')),
          throwsA(isA<PermissionDenied>()),
        );
        // Reset for everyone (SET-2, #73): how many picks it took back.
        functions.handlers['resetColorSchemes'] = (_) => {'reset': 3};
        expect(await repo.resetColorSchemes(_g), 3);
        expect(functions.lastData('resetColorSchemes'), {'groupId': 'g1'});
        functions.handlers.remove('resetColorSchemes');
        expect(await repo.resetColorSchemes(_g), 0);
        functions.fail('resetColorSchemes', 'permission-denied');
        await expectLater(
          repo.resetColorSchemes(_g),
          throwsA(isA<PermissionDenied>()),
        );
        final added = await repo.addByEmail(_g, const [
          (name: 'Pat', email: 'pat@example.com'),
        ]);
        expect(added.invited, 2);
        expect(added.problems, ['bad@']);
        expect(added.emailFailed, ['pat@example.com', 'bo@rival.com']);
        expect(added.emailBlocked, ['bo@rival.com']);
        expect(added.emailLimited, isEmpty);
        functions.fail(
          'resendSetupEmail',
          'failed-precondition',
          'email-blocked',
        );
        await expectLater(
          repo.resendSetupEmail(_g, const UserId('sam')),
          throwsA(
            isA<ActionRefused>().having(
              (e) => e.reason,
              'reason',
              'email-blocked',
            ),
          ),
        );
        for (final (code, type) in [
          ('permission-denied', isA<PermissionDenied>()),
          ('not-found', isA<NotFound>()),
          ('invalid-argument', isA<InvalidInput>()),
          ('resource-exhausted', isA<RateLimited>()),
          ('unavailable', isA<Offline>()),
          ('internal', isA<UnknownFailure>()),
        ]) {
          functions.fail('removeMember', code);
          await expectLater(repo.removeMember(_g, _me), throwsA(type));
        }
        for (final (code, message, type) in [
          (
            'failed-precondition',
            'email-not-verified',
            isA<EmailNotVerified>(),
          ),
          ('resource-exhausted', 'slow', isA<RateLimited>()),
          ('permission-denied', 'no', isA<PermissionDenied>()),
          ('internal', 'boom', isA<UnknownFailure>()),
        ]) {
          functions.fail('addMemberByEmail', code, message);
          await expectLater(repo.addByEmail(_g, const []), throwsA(type));
        }
      },
    );
  });
}
