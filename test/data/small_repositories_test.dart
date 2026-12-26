// Data-layer tests (SPEC §8.1 Maintainability: >= 80% coverage of the
// domain and data layers) against an in-memory Firestore and fake Functions.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/data/prefs_chat_queue_store.dart';
import 'package:battleplan/features/chat/domain/chat_queue_store.dart';
import 'package:battleplan/features/groups/data/functions_invite_repository.dart';
import 'package:battleplan/features/groups/data/functions_media_repository.dart';
import 'package:battleplan/features/groups/domain/invite.dart';
import 'package:battleplan/features/groups/domain/media.dart';
import 'package:battleplan/features/notifications/data/firestore_device_repository.dart';
import 'package:battleplan/features/notifications/data/firestore_notification_repository.dart';
import 'package:battleplan/features/polls/data/firestore_poll_repository.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/features/safety/data/firestore_safety_repository.dart';
import 'package:battleplan/features/safety/domain/safety.dart';
import 'package:battleplan/features/schedule/data/firestore_calendar_link_repository.dart';
import 'package:battleplan/features/schedule/domain/calendar_link.dart';
import 'package:battleplan/features/settings/data/shared_prefs_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../helpers/fake_functions.dart';

const _g = GroupId('g1');
const _me = UserId('u1');

FirebaseException _fs(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  late FakeFirebaseFirestore db;
  late FakeFunctions functions;

  setUp(() {
    db = FakeFirebaseFirestore();
    functions = FakeFunctions();
  });

  group('FirestoreCalendarLinkRepository (SCHED-11)', () {
    test('lists my links live, each with its team and last check', () async {
      final checked = DateTime.utc(2026, 10, 16, 15, 40);
      await db.collection(Collections.calendarLinks).doc('tokenTeam').set({
        'uid': _me.value,
        'groupId': _g.value,
        'fetchedAt': Timestamp.fromDate(checked),
      });
      await db.collection(Collections.calendarLinks).doc('tokenAll').set({
        'uid': _me.value,
        'groupId': null,
      });
      await db.collection(Collections.calendarLinks).doc('tokenOther').set({
        'uid': 'someone-else',
        'groupId': _g.value,
      });
      final repo = FirestoreCalendarLinkRepository(db, functions);
      final links = await repo.watchMine(_me).first;
      final byToken = {for (final l in links) l.token: l};
      expect(byToken.keys, unorderedEquals(['tokenTeam', 'tokenAll']));
      expect(byToken['tokenTeam']!.groupId, _g);
      expect(byToken['tokenTeam']!.fetchedAt!.toUtc(), checked);
      expect(byToken['tokenAll']!.groupId, isNull);
      expect(byToken['tokenAll']!.fetchedAt, isNull);
    });

    test(
      'makes, resets, and turns off a link through setCalendarLink',
      () async {
        final repo = FirestoreCalendarLinkRepository(db, functions);
        functions.handlers['setCalendarLink'] = (_) => {'token': 'newToken'};
        expect(await repo.set(_g, CalendarLinkAction.reset), 'newToken');
        expect(functions.lastData('setCalendarLink'), {
          'groupId': 'g1',
          'action': 'reset',
        });
        functions.handlers['setCalendarLink'] = (_) => {'token': null};
        expect(await repo.set(null, CalendarLinkAction.off), isNull);
        expect(functions.lastData('setCalendarLink'), {
          'groupId': null,
          'action': 'off',
        });
      },
    );

    test('maps refusals to failures', () async {
      final repo = FirestoreCalendarLinkRepository(db, functions);
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('failed-precondition', isA<InvalidInput>()),
        ('invalid-argument', isA<InvalidInput>()),
        ('unavailable', isA<Offline>()),
        ('internal', isA<UnknownFailure>()),
      ]) {
        functions.fail('setCalendarLink', code);
        await expectLater(repo.set(_g, CalendarLinkAction.make), throwsA(type));
      }
    });
  });

  group('FirestoreDeviceRepository', () {
    test(
      'registers the device with a capped app version, and removes it',
      () async {
        final repo = FirestoreDeviceRepository(db);
        await repo.register(
          'install1',
          uid: 'u1',
          token: 't1',
          platform: DevicePlatform.android,
          appVersion: 'x' * 40,
        );
        final d = (await db.doc('devices/install1').get()).data()!;
        expect(d['uid'], 'u1');
        expect(d['platform'], 'android');
        expect((d['appVersion'] as String).length, 32);
        await repo.register(
          'install1',
          uid: 'u1',
          token: 't2',
          platform: DevicePlatform.web,
          appVersion: '1.0.0',
        );
        expect(
          (await db.doc('devices/install1').get()).data()!['appVersion'],
          '1.0.0',
        );
        await repo.remove('install1');
        expect((await db.doc('devices/install1').get()).exists, isFalse);
      },
    );

    test('maps refusals to failures', () async {
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('unavailable', isA<Offline>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        final repo = FirestoreDeviceRepository(db);
        final doc = db.doc('devices/x');
        whenCalling(Invocation.method(#delete, null))
            .on(doc)
            .thenThrow(_fs(code));
        await expectLater(repo.remove('x'), throwsA(type));
      }
    });
  });

  group('FirestoreNotificationRepository', () {
    Future<void> add(
      String id, {
      bool read = false,
      int minute = 0,
      String uid = 'u1',
      String groupId = 'g1',
      String target = 'message m1',
    }) => db.doc('notifications/$id').set({
      'uid': uid,
      'groupId': groupId,
      'type': 'message',
      'title': 'Thunder',
      'body': 'Alex: hi',
      'route': '/g/g1/chat',
      'actorId': 'alex',
      'targetType': target.split(' ').first,
      'targetId': target.split(' ').last,
      'read': read,
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 12, minute)),
    });

    test('pages newest first, counts unread, and marks read', () async {
      final repo = FirestoreNotificationRepository(db);
      for (var i = 0; i < 5; i++) {
        await add('n$i', minute: i, read: i == 0);
      }
      await add('other', uid: 'u2');

      final first = await repo.watchNewest(_me, limit: 3).first;
      expect(first.items.map((n) => n.id), ['n4', 'n3', 'n2']);
      expect(first.items.first.kind, NotifyKind.message);
      expect(first.items.first.actorId, 'alex');
      expect(
        first.items.first.createdAt?.toUtc(),
        DateTime.utc(2026, 10, 1, 12, 4),
      );
      expect(first.next, isNotNull);
      final older = await repo.loadOlder(_me, first.next!, limit: 3);
      expect(older.items.map((n) => n.id), ['n1', 'n0']);
      expect(older.next, isNull);

      expect(await repo.countUnread(_me), 4);
      await repo.markRead('n4');
      expect(await repo.countUnread(_me), 3);
      await repo.markAllRead(_me);
      expect(await repo.countUnread(_me), 0);
      expect(await repo.countUnread(const UserId('u2')), 1);
      // Nothing left: one empty round.
      await repo.markAllRead(_me);
    });

    test("reads, counts, and marks read one team's alone (NOTIF-11)", () async {
      final repo = FirestoreNotificationRepository(db);
      const g2 = GroupId('g2');
      for (var i = 0; i < 4; i++) {
        await add('a$i', minute: i);
        await add('b$i', minute: i, groupId: 'g2', read: i == 0);
      }
      await add('theirs', uid: 'u2', groupId: 'g2');

      final first = await repo.watchNewest(_me, groupId: g2, limit: 2).first;
      expect(first.items.map((n) => n.id), ['b3', 'b2']);
      final older = await repo.loadOlder(
        _me,
        first.next!,
        groupId: g2,
        limit: 2,
      );
      expect(older.items.map((n) => n.id), ['b1', 'b0']);

      expect(await repo.countUnread(_me, groupId: g2), 3);
      expect(await repo.countUnread(_me), 7);
      await repo.markAllRead(_me, groupId: g2);
      expect(await repo.countUnread(_me, groupId: g2), 0);
      // The other team's, and someone else's, stay unread.
      expect(await repo.countUnread(_me), 4);
      expect(await repo.countUnread(const UserId('u2'), groupId: g2), 1);
    });

    test('reads what is unread about one thing, and marks it read '
        '(#222)', () async {
      final repo = FirestoreNotificationRepository(db);
      await add('remind', target: 'event e1');
      await add('moved', target: 'event e1');
      await add('seen', target: 'event e1', read: true);
      await add('other', target: 'event e2');
      await add('b', target: 'event e2', groupId: 'g2');
      await add('reply', target: 'message e1');
      await add('theirs', target: 'event e1', uid: 'u2');

      final about = await repo.loadUnread(
        _me,
        targetType: 'event',
        targetId: 'e1',
      );
      expect(about.map((n) => n.id), unorderedEquals(['remind', 'moved']));
      expect(about.first.targetType, 'event');
      expect(about.first.targetId, 'e1');
      // Every event of one team.
      final team = await repo.loadUnread(
        _me,
        targetType: 'event',
        groupId: const GroupId('g1'),
      );
      expect(
        team.map((n) => n.id),
        unorderedEquals(['remind', 'moved', 'other']),
      );

      await repo.markManyRead([for (final n in about) n.id]);
      expect(await repo.countUnread(_me), 3);
      expect(await repo.countUnread(const UserId('u2')), 1);
    });

    test('marks more than one batch as read', () async {
      final repo = FirestoreNotificationRepository(db);
      for (var i = 0; i < 120; i++) {
        await add('n$i');
      }
      await repo.markAllRead(_me);
      expect(await repo.countUnread(_me), 0);
    });

    test('reads a sparse item with defaults', () {
      final n = notificationFromFirestore('x', const {});
      expect(n.title, '');
      expect(n.read, isFalse);
      expect(n.createdAt, isNull);
    });

    test('maps refusals to failures', () async {
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('not-found', isA<NotFound>()),
        ('unavailable', isA<Offline>()),
        ('internal', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        final repo = FirestoreNotificationRepository(db);
        final doc = db.collection('notifications').doc('n1');
        whenCalling(Invocation.method(#update, null))
            .on(doc)
            .thenThrow(_fs(code));
        await expectLater(repo.markRead('n1'), throwsA(type));
      }
    });
  });

  group('FunctionsMediaRepository', () {
    test('lists the team media largest first, and deletes', () async {
      functions.handlers['listTeamMedia'] = (_) => {
        'items': [
          {
            'path': 'a',
            'size': 10,
            'kind': 'photo',
            'createdAt': '2026-10-01T00:00:00Z',
          },
          {
            'path': 'b',
            'size': 30,
            'kind': 'brandNew',
            'createdAt': 1700000000000,
          },
          {'path': 'c', 'kind': 'document', 'documentName': 'Plan'},
        ],
        'truncated': true,
        'storageBytes': 40,
        'storageQuotaBytes': 100,
      };
      final repo = FunctionsMediaRepository(functions);
      final media = await repo.list(_g);
      expect(media.items.map((i) => i.path), ['b', 'a', 'c']);
      expect(media.items.first.kind, MediaKind.other);
      expect(media.items.first.createdAt, isNotNull);
      expect(media.items[1].createdAt, DateTime.utc(2026, 10));
      expect(media.items.last.createdAt, isNull);
      expect(media.truncated, isTrue);
      expect(media.storageQuotaBytes, 100);
      expect(functions.lastData('listTeamMedia'), {'groupId': 'g1'});

      await repo.delete(_g, 'groups/g1/x.jpg');
      expect(functions.lastData('deleteTeamMedia'), {
        'groupId': 'g1',
        'path': 'groups/g1/x.jpg',
      });
      expect(
        (await FunctionsMediaRepository(FakeFunctions()).list(_g)).items,
        isEmpty,
      );
    });

    test('maps refusals to failures', () async {
      final repo = FunctionsMediaRepository(functions);
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('not-found', isA<NotFound>()),
        ('invalid-argument', isA<InvalidInput>()),
        ('deadline-exceeded', isA<Offline>()),
        ('internal', isA<UnknownFailure>()),
      ]) {
        functions.fail('deleteTeamMedia', code);
        await expectLater(repo.delete(_g, 'p'), throwsA(type));
      }
    });
  });

  group('FunctionsInviteRepository', () {
    final inviteData = {
      'code': 'K7XPM2QR',
      'display': 'K7XP-M2QR',
      'url': 'https://example.com/join/K7XPM2QR',
      'useCount': 2,
      'expiresAt': '2026-11-01T00:00:00Z',
      'maxUses': 10,
    };

    test(
      'calls the one invites callable with the op and its data (#54)',
      () async {
        functions.handlers['invites.redeemInvite'] = (_) => {'groupId': 'g1'};
        await FunctionsInviteRepository(functions).redeem('K7XPM2QR');
        expect([for (final (name, _) in functions.sent) name], ['invites']);
        expect(functions.sent.single.$2, {
          'op': 'redeemInvite',
          'data': {'code': 'K7XPM2QR'},
        });
      },
    );

    test('gets and resets the team invite', () async {
      functions.handlers['invites.getTeamInvite'] = (_) => inviteData;
      functions.handlers['invites.resetGroupInvite'] = (_) => {
        ...inviteData,
        'expiresAt': null,
        'maxUses': null,
      };
      final repo = FunctionsInviteRepository(functions);
      final invite = await repo.teamInvite(_g);
      expect(invite.display, 'K7XP-M2QR');
      expect(invite.useCount, 2);
      expect(invite.expiresAt, DateTime.utc(2026, 11));
      expect(invite.maxUses, 10);
      final reset = await repo.resetTeamInvite(
        _g,
        expiry: InviteExpiry.sevenDays,
        maxUses: 5,
      );
      expect(reset.expiresAt, isNull);
      expect(functions.lastData('invites.resetGroupInvite'), {
        'groupId': 'g1',
        'expiresInDays': 7,
        'maxUses': 5,
      });
    });

    test('previews and redeems a code', () async {
      functions.handlers['invites.getInvitePreview'] = (_) => {
        'groupId': 'g1',
        'name': 'Thunder',
        'sport': 'softball',
        'memberCount': 12,
        'color': '#2F5BEA',
        'invitedBy': 'Jordan',
      };
      functions.handlers['invites.redeemInvite'] = (_) => {
        'groupId': 'g1',
        'alreadyMember': true,
      };
      final repo = FunctionsInviteRepository(functions);
      final preview = await repo.preview('K7XPM2QR');
      expect(preview.name, 'Thunder');
      expect(preview.sport, Sport.softball);
      expect(preview.color, 0xFF2F5BEA);
      functions.handlers['invites.getInvitePreview'] = (_) => {
        'groupId': 'g1',
        'name': 'X',
        'color': 'blue',
      };
      final sparse = await repo.preview('K7XPM2QR');
      expect(sparse.color, isNull);
      // A team on a retired color (Violet) previews in its replacement.
      functions.handlers['invites.getInvitePreview'] = (_) => {
        'groupId': 'g1',
        'name': 'X',
        'color': '#9333EA',
      };
      expect((await repo.preview('K7XPM2QR')).color, 0xFF7C3AED);
      expect(sparse.sport, Sport.other);
      expect(sparse.memberCount, 0);
      final joined = await repo.redeem('K7XPM2QR');
      expect(joined.alreadyMember, isTrue);
    });

    test('sends, lists, resends, and revokes email invites', () async {
      functions.handlers['invites.sendEmailInvites'] = (_) => {
        'invited': 2,
        'sent': 2,
        // Today's email limit had no room for this one (#47).
        'notSent': ['c@example.com'],
        // BattlePlan never emails this one (#215).
        'blocked': ['d@rival.com'],
      };
      functions.handlers['invites.listEmailInvites'] = (_) => {
        'invites': [
          {
            'code': 'A',
            'email': 'a@example.com',
            'status': 'pending',
            'createdAt': '2026-10-01T00:00:00Z',
          },
          {
            'code': 'B',
            'email': 'b@example.com',
            'status': 'joined',
            'createdAt': null,
          },
        ],
      };
      functions.handlers['invites.resendEmailInvite'] = (_) =>
          <String, dynamic>{};
      functions.handlers['invites.revokeInvite'] = (_) => <String, dynamic>{};
      final repo = FunctionsInviteRepository(functions);
      final sent = await repo.sendEmailInvites(_g, [
        'a@example.com',
        'b@example.com',
        'c@example.com',
      ], note: 'Hi');
      expect(sent.sent, 2);
      expect(sent.notSent, ['c@example.com']);
      expect(sent.blocked, ['d@rival.com']);
      expect(
        (functions.lastData('invites.sendEmailInvites')! as Map)['note'],
        'Hi',
      );
      await repo.sendEmailInvites(_g, ['a@example.com'], note: '');
      expect(
        (functions.lastData('invites.sendEmailInvites')! as Map).containsKey(
          'note',
        ),
        isFalse,
      );
      final list = await repo.emailInvites(_g);
      expect(list.map((i) => i.status), [
        EmailInviteStatus.pending,
        EmailInviteStatus.joined,
      ]);
      expect(list.last.createdAt, isNull);
      await repo.resendEmailInvite('A');
      await repo.revokeInvite('B');
      expect(
        functions.calls.map((c) => c.$1),
        containsAll(['invites.resendEmailInvite', 'invites.revokeInvite']),
      );
      // To an address BattlePlan never emails (#215).
      functions.fail(
        'invites.resendEmailInvite',
        'failed-precondition',
        'email-blocked',
      );
      await expectLater(
        repo.resendEmailInvite('A'),
        throwsA(
          isA<ActionRefused>().having(
            (e) => e.reason,
            'reason',
            'email-blocked',
          ),
        ),
      );
    });

    test('maps refusals to the INV-8 failures', () async {
      final repo = FunctionsInviteRepository(functions);
      Future<void> expectFailure(
        String code,
        String message,
        Matcher type,
      ) async {
        functions.fail('invites.redeemInvite', code, message);
        await expectLater(repo.redeem('X'), throwsA(type));
      }

      await expectFailure(
        'not-found',
        'expired',
        isA<InviteUnusable>().having((f) => f.reason, 'reason', 'expired'),
      );
      await expectFailure(
        'failed-precondition',
        'too-many-teams',
        isA<TooManyTeams>(),
      );
      await expectFailure(
        'failed-precondition',
        'email-not-verified',
        isA<EmailNotVerified>(),
      );
      await expectFailure(
        'resource-exhausted',
        'slow down',
        isA<RateLimited>(),
      );
      await expectFailure('permission-denied', 'no', isA<PermissionDenied>());
      await expectFailure('invalid-argument', 'bad', isA<InviteUnusable>());
      await expectFailure('unavailable', 'offline', isA<Offline>());
      await expectFailure('internal', 'boom', isA<UnknownFailure>());
    });
  });

  group('FirestoreSafetyRepository', () {
    test('blocks with a capped name, lists, and unblocks', () async {
      final repo = FirestoreSafetyRepository(db, functions);
      await repo.block(_me, const UserId('alex'), name: 'A' * 70);
      final d = (await db.doc('userBlocks/u1_alex').get()).data()!;
      expect((d['blockedName'] as String).length, 60);
      final blocked = await repo.watchBlocked(_me).first;
      expect(blocked.single.uid, const UserId('alex'));
      await repo.unblock(_me, const UserId('alex'));
      expect(await repo.watchBlocked(_me).first, isEmpty);
    });

    test('maps block refusals to failures', () async {
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        final repo = FirestoreSafetyRepository(db, functions);
        whenCalling(Invocation.method(#delete, null))
            .on(db.doc('userBlocks/u1_alex'))
            .thenThrow(_fs(code));
        await expectLater(
          repo.unblock(_me, const UserId('alex')),
          throwsA(type),
        );
      }
    });

    test('reports through reportContent and resolves', () async {
      final repo = FirestoreSafetyRepository(db, functions);
      await repo.report(
        _g,
        targetType: ReportTargetType.message,
        targetId: 'm1',
        reason: ReportReason.spam,
        details: '  ',
      );
      expect(functions.lastData('reportContent'), {
        'groupId': 'g1',
        'targetType': 'message',
        'targetId': 'm1',
        'reason': 'spam',
      });
      await repo.report(
        _g,
        targetType: ReportTargetType.user,
        targetId: 'alex',
        reason: ReportReason.harassment,
        details: 'Rude',
      );
      expect((functions.lastData('reportContent')! as Map)['details'], 'Rude');
      await repo.resolveReport(
        'r1',
        actioned: true,
        resolution: ReportResolution.deletedMessage,
      );
      expect(functions.lastData('resolveReport'), {
        'reportId': 'r1',
        'outcome': 'actioned',
        'resolution': 'deletedMessage',
      });
      await repo.resolveReport('r1', actioned: false);
      expect(
        (functions.lastData('resolveReport')! as Map)['outcome'],
        'dismissed',
      );

      for (final (code, type) in [
        ('resource-exhausted', isA<RateLimited>()),
        ('permission-denied', isA<PermissionDenied>()),
        ('unavailable', isA<Offline>()),
        ('internal', isA<UnknownFailure>()),
      ]) {
        functions.fail('resolveReport', code);
        await expectLater(
          repo.resolveReport('r1', actioned: true),
          throwsA(type),
        );
      }
    });

    test('lists open reports newest first', () async {
      final repo = FirestoreSafetyRepository(db, functions);
      await db.doc('reports/r1').set({
        'groupId': 'g1',
        'status': 'open',
        'targetType': 'document',
        'targetId': 'd1',
        'reason': 'inappropriate',
        'subjectId': 'alex',
        'subjectName': 'Alex',
        'excerpt': 'Plan.pdf',
        'teamVisible': true,
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10)),
      });
      await db.doc('reports/r2').set({
        'groupId': 'g1',
        'status': 'open',
        'targetType': 'mystery',
        'reason': 'mystery',
        'teamVisible': true,
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 2)),
      });
      // SAFE-1: a report about one of the team's admins is for super admins.
      await db.doc('reports/r4').set({
        'groupId': 'g1',
        'status': 'open',
        'teamVisible': false,
        'createdAt': Timestamp.now(),
      });
      await db.doc('reports/r3').set({
        'groupId': 'g1',
        'status': 'actioned',
        'createdAt': Timestamp.now(),
      });
      final reports = await repo.watchOpenReports(_g).first;
      expect(reports.map((r) => r.id), ['r2', 'r1']);
      expect(reports.first.targetType, ReportTargetType.message);
      expect(reports.first.reason, ReportReason.other);
      expect(reports.last.targetType, ReportTargetType.document);
      expect(reports.last.excerpt, 'Plan.pdf');
    });
  });

  group('FirestorePollRepository', () {
    const pollId = PollId('p1');
    Poll poll() => const Poll(
      id: pollId,
      groupId: _g,
      createdBy: 'coach',
      question: 'Pizza?',
      options: [
        PollOption(id: '0', text: 'Yes'),
        PollOption(id: '1', text: 'No'),
      ],
    );

    test('reads a poll, votes in option order, and removes the vote', () async {
      await db.doc('polls/p1').set({
        'groupId': 'g1',
        'createdBy': 'coach',
        'question': 'Pizza?',
        'options': [
          {'id': '0', 'text': 'Yes'},
          {'id': '1', 'text': 'No'},
          'junk',
        ],
        'allowMultiple': true,
        'closesAt': Timestamp.fromDate(DateTime.utc(2026, 10, 5)),
        'closedAt': null,
        'voteCounts': {'0': 2},
        'voterCount': 2,
      });
      final repo = FirestorePollRepository(db, functions);
      final p = await repo.watchPoll(pollId).first;
      expect(p!.options.length, 2);
      expect(p.allowMultiple, isTrue);
      expect(p.voteCounts, {'0': 2});
      expect(p.closesAt?.toUtc(), DateTime.utc(2026, 10, 5));
      expect(await repo.watchPoll(const PollId('gone')).first, isNull);

      await repo.setVote(poll(), _me, {'1', '0', 'unknown'});
      expect((await db.doc('pollVotes/p1_u1').get()).data()!['optionIds'], [
        '0',
        '1',
      ]);
      expect(await repo.watchMyVote(pollId, _me).first, ['0', '1']);
      await repo.setVote(poll(), _me, {});
      expect((await db.doc('pollVotes/p1_u1').get()).exists, isFalse);
      expect(await repo.watchMyVote(pollId, _me).first, isEmpty);
    });

    test('maps vote refusals to failures', () async {
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('unavailable', isA<Offline>()),
        ('aborted', isA<UnknownFailure>()),
      ]) {
        final db = FakeFirebaseFirestore();
        final repo = FirestorePollRepository(db, functions);
        final doc = db.doc('pollVotes/p1_u1');
        whenCalling(Invocation.method(#delete, null))
            .on(doc)
            .thenThrow(_fs(code));
        await expectLater(repo.setVote(poll(), _me, {}), throwsA(type));
      }
    });

    test('loads every vote', () async {
      for (var i = 0; i < 30; i++) {
        await db.doc('pollVotes/p1_u${i.toString().padLeft(3, '0')}').set({
          'pollId': 'p1',
          'uid': 'u$i',
          'optionIds': ['0', 7],
        });
      }
      await db.doc('pollVotes/p2_u1').set({
        'pollId': 'p2',
        'uid': 'u1',
        'optionIds': ['1'],
      });
      final votes = await FirestorePollRepository(
        db,
        functions,
      ).loadVotes(pollId);
      expect(votes.length, 30);
      expect(votes.first.optionIds, {'0'});
    });

    test('closes through closePoll', () async {
      final repo = FirestorePollRepository(db, functions);
      await repo.closePoll(pollId);
      expect(functions.lastData('closePoll'), {'pollId': 'p1'});
      for (final (code, type) in [
        ('permission-denied', isA<PermissionDenied>()),
        ('deadline-exceeded', isA<Offline>()),
        ('internal', isA<UnknownFailure>()),
      ]) {
        functions.fail('closePoll', code);
        await expectLater(repo.closePoll(pollId), throwsA(type));
      }
    });

    test('ranked (#178): reads points, votes in my order with places, and '
        "sends players' rankings in their order", () async {
      await db.doc('polls/p1').set({
        'groupId': 'g1',
        'question': 'Team name?',
        'options': [
          {'id': '0', 'text': 'Thunder'},
          {'id': '1', 'text': 'Storm'},
          {'id': '2', 'text': 'Lightning'},
        ],
        'ranked': true,
        'voteCounts': {'2': 1},
        'voterCount': 1,
        'points': {'0': 2, '1': 1, '2': 3},
      });
      final repo = FirestorePollRepository(db, functions);
      final p = (await repo.watchPoll(pollId).first)!;
      expect(p.ranked, isTrue);
      expect(p.points, {'0': 2, '1': 1, '2': 3});
      expect([for (final o in p.resultOrder) o.id], ['2', '0', '1']);

      await repo.setVote(p, _me, ['2', '0', '1']);
      final vote = (await db.doc('pollVotes/p1_u1').get()).data()!;
      expect(vote['optionIds'], ['2', '0', '1']);
      expect(vote['places'], ['2@1', '0@2', '1@3']);
      expect(await repo.watchMyVote(pollId, _me).first, ['2', '0', '1']);
      expect((await repo.loadVotes(pollId)).single.ranking, ['2', '0', '1']);

      functions.handlers['votePollForPlayers'] = (_) => {'ok': true};
      await repo.setPlayerVotes(p, {
        const PlayerId('luke'): ['1', '2', '0'],
      });
      expect(functions.lastData('votePollForPlayers'), {
        'pollId': 'p1',
        'votes': {
          'luke': ['1', '2', '0'],
        },
      });
      expect(
        playerPollVoteFromFirestore(const {
          'optionIds': ['1', '2', '0'],
        }).ranking,
        ['1', '2', '0'],
      );
      // A poll that isn't ranked keeps no places.
      await repo.setVote(poll(), _me, ['1', '0']);
      expect(
        (await db.doc('pollVotes/p1_u1').get()).data()!.containsKey('places'),
        isFalse,
      );
    });

    test('reads a sparse poll with defaults', () {
      final p = pollFromFirestore('p', const {});
      expect(p.question, '');
      expect(p.options, isEmpty);
      expect(p.voterCount, 0);
      expect(p.perPlayer, isFalse);
      expect(p.ranked, isFalse);
      expect(p.points, isEmpty);
      expect(
        pollFromFirestore('p', const {'perPlayer': true}).perPlayer,
        isTrue,
      );
    });

    group('one vote per player (#96)', () {
      const luke = PlayerId('luke');
      const alex = PlayerId('alex');

      test("watches my players' votes, live, a missing one left out", () async {
        await db.doc('pollPlayerVotes/p1_luke').set({
          'pollId': 'p1',
          'playerId': 'luke',
          'optionIds': ['1', 7],
          'uid': 'pat',
        });
        final repo = FirestorePollRepository(db, functions);
        expect(await repo.watchPlayerVotes(pollId, const []).first, isEmpty);
        final seen = <Map<PlayerId, PlayerPollVote>>[];
        final sub = repo
            .watchPlayerVotes(pollId, const [luke, alex])
            .listen(seen.add);
        await pumpEventQueue();
        // Once both are read: Luke's, and none for Alex.
        expect(seen.single.keys, [luke]);
        expect(seen.single[luke]!.optionIds, {'1'});
        expect(seen.single[luke]!.uid, 'pat');
        // A vote for Alex comes in.
        await db.doc('pollPlayerVotes/p1_alex').set({
          'pollId': 'p1',
          'playerId': 'alex',
          'optionIds': ['0'],
          'uid': 'u1',
        });
        await pumpEventQueue();
        expect(seen.last.keys.toSet(), {luke, alex});
        await sub.cancel();
      });

      test("loads every player's vote", () async {
        for (var i = 0; i < 30; i++) {
          await db
              .doc('pollPlayerVotes/p1_x${i.toString().padLeft(3, '0')}')
              .set({
                'pollId': 'p1',
                'playerId': 'x$i',
                'optionIds': ['0'],
                'uid': 'u1',
              });
        }
        await db.doc('pollPlayerVotes/p2_luke').set({
          'pollId': 'p2',
          'playerId': 'luke',
          'optionIds': ['1'],
          'uid': 'u1',
        });
        final votes = await FirestorePollRepository(
          db,
          functions,
        ).loadPlayerVotes(pollId);
        expect(votes.length, 30);
        expect(playerPollVoteFromFirestore(const {}).optionIds, isEmpty);
      });

      test('votes through votePollForPlayers, in option order', () async {
        functions.handlers['votePollForPlayers'] = (_) => {
          'ok': true,
          'replaced': 1,
        };
        final repo = FirestorePollRepository(db, functions);
        expect(
          await repo.setPlayerVotes(poll(), {
            luke: {'1', '0'},
            alex: <String>{},
          }),
          1,
        );
        expect(functions.lastData('votePollForPlayers'), {
          'pollId': 'p1',
          'votes': {
            'luke': ['0', '1'],
            'alex': <String>[],
          },
        });
        functions.handlers['votePollForPlayers'] = (_) => null;
        expect(
          await repo.setPlayerVotes(poll(), {
            luke: {'0'},
          }),
          0,
        );
        for (final (code, message, type) in [
          ('failed-precondition', 'poll-closed', isA<PermissionDenied>()),
          ('permission-denied', 'not-your-player', isA<PermissionDenied>()),
          ('unavailable', 'down', isA<Offline>()),
          ('failed-precondition', 'not-per-player', isA<UnknownFailure>()),
        ]) {
          functions.fail('votePollForPlayers', code, message);
          await expectLater(
            repo.setPlayerVotes(poll(), {
              luke: {'0'},
            }),
            throwsA(type),
          );
        }
      });
    });
  });

  group('SharedPrefsRepository', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    Future<SharedPrefsRepository> open() async => SharedPrefsRepository(
      await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: SharedPrefsRepository.keys,
        ),
      ),
    );

    test('keeps last team, pending email, and the pre-prompt', () async {
      final repo = await open();
      expect(repo.lastTeamRoute, isNull);
      await repo.setLastTeamRoute('/g/g1/chat');
      expect(repo.lastTeamRoute, '/g/g1/chat');
      await repo.setPendingSignInEmail('a@example.com');
      expect(repo.pendingSignInEmail, 'a@example.com');
      await repo.setPendingSignInEmail(null);
      expect(repo.pendingSignInEmail, isNull);
      expect(repo.pushPrePromptShown, isFalse);
      await repo.setPushPrePromptShown();
      expect(repo.pushPrePromptShown, isTrue);
      // Survives reopening.
      expect((await open()).lastTeamRoute, '/g/g1/chat');
    });

    test('keeps the color schemes per account (SET-2)', () async {
      final repo = await open();
      // Nothing yet: the default, Dark.
      expect(repo.defaultScheme(uid: 'u1'), TeamScheme.dark);
      await repo.setDefaultScheme('u1', TeamScheme.navy);
      expect(repo.defaultScheme(uid: 'u1'), TeamScheme.navy);
      // While auth restores, this device's last default.
      expect(repo.defaultScheme(), TeamScheme.navy);
      // Another account doesn't use it.
      expect(repo.defaultScheme(uid: 'u2'), TeamScheme.dark);
      await repo.setTeamSchemes('u1', {'g1': TeamScheme.skyblue});
      expect(repo.teamScheme('g1', uid: 'u1'), TeamScheme.skyblue);
      expect(repo.teamScheme('g1', uid: 'u2'), isNull);
      expect(repo.teamScheme('g2', uid: 'u1'), isNull);
      expect((await open()).teamScheme('g1', uid: 'u1'), TeamScheme.skyblue);
    });

    test('seeds the default from the old theme setting', () async {
      Future<TeamScheme> seeded(Map<String, Object> data) async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData(data);
        return (await open()).defaultScheme(uid: 'u1');
      }

      expect(await seeded({'themePreference': 'dark'}), TeamScheme.navy);
      expect(await seeded({'themePreference': 'arena'}), TeamScheme.dark);
      // Gumdrop Army was a pick; System wasn't, so it gets the default.
      expect(await seeded({'themePreference': 'olive'}), TeamScheme.army);
      expect(await seeded({'themePreference': 'system'}), TeamScheme.dark);
      expect(
        await seeded({
          'themePreference': 'dark',
          'defaultColorScheme': 'u1 skyblue',
        }),
        TeamScheme.skyblue,
      );
    });

    test('remembers which accounts set a password here (AUTH-7)', () async {
      final repo = await open();
      expect(repo.passwordSet('u1'), isFalse);
      await repo.setPasswordSet('u1', value: true);
      await repo.setPasswordSet('u2', value: true);
      expect((await open()).passwordSet('u1'), isTrue);
      await repo.setPasswordSet('u1', value: false);
      expect(repo.passwordSet('u1'), isFalse);
      expect(repo.passwordSet('u2'), isTrue);
    });

    test('makes one stable 24-character install ID', () async {
      final repo = await open();
      final id = repo.installId;
      expect(id, matches(RegExp(r'^[A-Za-z0-9]{24}$')));
      expect(repo.installId, id);
    });

    test('keeps the device registration, and ignores a corrupt one', () async {
      final repo = await open();
      expect(repo.deviceRegistration, isNull);
      final at = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      await repo.setDeviceRegistration((
        uid: 'u1',
        token: 't1',
        version: '1.5.21+1',
        at: at,
      ));
      expect(repo.deviceRegistration, (
        uid: 'u1',
        token: 't1',
        version: '1.5.21+1',
        at: at,
      ));
      await repo.setDeviceRegistration(null);
      expect(repo.deviceRegistration, isNull);

      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'deviceRegistration': 'not json',
          });
      expect((await open()).deviceRegistration, isNull);
    });

    test('keeps when this install last saved which app it is (#169), and '
        'ignores a corrupt one', () async {
      final repo = await open();
      expect(repo.appOpenRecord, isNull);
      final at = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      final signedInAt = DateTime.fromMillisecondsSinceEpoch(1690000000000);
      final record = (
        uid: 'u1',
        version: '1.5.4',
        build: '661',
        at: at,
        signedInAt: signedInAt,
      );
      await repo.setAppOpenRecord(record);
      expect((await open()).appOpenRecord, record);
      // No sign-in time (an ID token without one).
      await repo.setAppOpenRecord((
        uid: 'u1',
        version: '1.5.4',
        build: '',
        at: at,
        signedInAt: null,
      ));
      expect(repo.appOpenRecord?.signedInAt, isNull);
      expect(repo.appOpenRecord?.build, '');

      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({'appOpenRecord': '{"x":1}'});
      expect((await open()).appOpenRecord, isNull);
    });

    test("keeps the device's recent emoji (#170), the latest first", () async {
      final repo = await open();
      expect(repo.recentEmojis, isEmpty);
      await repo.setRecentEmojis(['🔥', '⚽', '👍']);
      expect(repo.recentEmojis, ['🔥', '⚽', '👍']);
      expect((await open()).recentEmojis, ['🔥', '⚽', '👍']);
      await repo.setRecentEmojis([]);
      expect((await open()).recentEmojis, isEmpty);
    });
  });

  group('PrefsChatQueueStore', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    Future<PrefsChatQueueStore> open() async => PrefsChatQueueStore(
      await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: {PrefsChatQueueStore.key},
        ),
      ),
    );

    test(
      "keeps each team's queued messages across restarts (CHAT-4)",
      () async {
        final store = await open();
        expect(store.load(_g, _me), isEmpty);
        await store.save(_g, _me, [
          const SavedText(id: 'm1', text: 'On my way', authorId: 'u1'),
          const SavedText(
            id: 'm2',
            text: 'Yes',
            authorId: 'u1',
            replyToId: 'm0',
            mentions: ['sam'],
            mentionNames: {'sam': 'Sam Rivera'},
            mentionsEveryone: true,
            announcement: true,
          ),
        ]);
        await store.save(const GroupId('g2'), _me, [
          const SavedText(id: 'm3', text: 'Hi', authorId: 'u1'),
        ]);
        final again = await open();
        // Mentions and announcements stay with the text (CHAT-14, CHAT-15).
        expect(again.load(_g, _me), [
          const SavedText(id: 'm1', text: 'On my way', authorId: 'u1'),
          const SavedText(
            id: 'm2',
            text: 'Yes',
            authorId: 'u1',
            replyToId: 'm0',
            mentions: ['sam'],
            mentionNames: {'sam': 'Sam Rivera'},
            mentionsEveryone: true,
            announcement: true,
          ),
        ]);
        await again.save(_g, _me, const []);
        expect(again.load(_g, _me), isEmpty);
        expect(again.load(const GroupId('g2'), _me), hasLength(1));
        await again.save(const GroupId('g2'), _me, const []);
        expect((await open()).load(const GroupId('g2'), _me), isEmpty);
      },
    );

    test("keeps each person's apart on a shared device (#214)", () async {
      const sam = UserId('sam');
      const mine = SavedText(id: 'm1', text: 'Mine', authorId: 'u1');
      const sams = SavedText(id: 's1', text: "Sam's", authorId: 'sam');
      final store = await open();
      await store.save(_g, _me, [mine]);
      expect(store.load(_g, sam), isEmpty);
      await store.save(_g, sam, [sams]);
      final again = await open();
      expect(again.load(_g, _me), [mine]);
      expect(again.load(_g, sam), [sams]);
      // Nobody signed in has nothing waiting.
      expect(again.load(_g, null), isEmpty);
      // Clearing one leaves the other.
      await again.save(_g, sam, const []);
      expect((await open()).load(_g, _me), [mine]);
      expect((await open()).load(_g, sam), isEmpty);
    });

    test('a message an older app saved has no writer, and stays that way '
        'until someone takes it (#214)', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            PrefsChatQueueStore.key:
                '{"g1":[{"id":"m1","text":"Old","replyToId":null}]}',
          });
      const old = SavedText(id: 'm1', text: 'Old');
      const mine = SavedText(id: 'm2', text: 'New', authorId: 'u1');
      final store = await open();
      expect(store.load(_g, _me), [old]);
      expect(store.load(_g, const UserId('sam')), [old]);
      await store.save(_g, _me, [old, mine]);
      final again = await open();
      expect(again.load(_g, _me), [old, mine]);
      expect(again.load(_g, const UserId('sam')), [old]);
    });

    test('ignores a corrupt queue and malformed items', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            PrefsChatQueueStore.key: 'not json',
          });
      expect((await open()).load(_g, _me), isEmpty);

      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            PrefsChatQueueStore.key:
                '{"g1":[{"id":"m1","text":"ok"},{"id":2},"x"],"g2":"nope"}',
          });
      final store = await open();
      expect(store.load(_g, _me), [const SavedText(id: 'm1', text: 'ok')]);
      expect(store.load(const GroupId('g2'), _me), isEmpty);
    });
  });
}
