// Data-layer tests (SPEC §8.1): the super-admin panel's callables and reads.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/theme_override.dart';
import 'package:battleplan/features/admin/data/functions_admin_repository.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/domain/min_versions.dart';
import 'package:battleplan/features/dues/domain/due_tags.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/plans.dart';
import 'package:battleplan/features/safety/domain/safety.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_functions.dart';

const _g = GroupId('g1');
const _u = UserId('alex');

void main() {
  late FakeFirebaseFirestore db;
  late FakeFunctions functions;
  late FunctionsAdminRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    functions = FakeFunctions();
    repo = FunctionsAdminRepository(db, functions);
  });

  test('calls one admin callable with the op and its data (#54)', () async {
    await repo.totals();
    await repo.openGroup(_g);
    expect([for (final (name, _) in functions.sent) name], ['admin', 'admin']);
    expect(
      [for (final (_, data) in functions.sent) data],
      [
        {'op': 'dashboard', 'data': <String, Object?>{}},
        {
          'op': 'openGroup',
          'data': {'groupId': 'g1'},
        },
      ],
    );
  });

  group('Blocked emails (ADMIN-21, #215)', () {
    /// The list as the server answers with it, and as it's read.
    const answer = {
      'entries': [
        {'pattern': '*rival.com', 'by': 'boss', 'at': '2026-12-22T15:05:00Z'},
        {'pattern': 'pat@thunder.org', 'by': null, 'at': null},
        {'pattern': ''},
      ],
      'always': ['*example.com', '*test'],
    };
    final list = BlockedEmails(
      entries: [
        BlockedEmail(
          pattern: '*rival.com',
          by: const UserId('boss'),
          at: DateTime.utc(2026, 12, 22, 15, 5).toLocal(),
        ),
        const BlockedEmail(pattern: 'pat@thunder.org'),
      ],
      always: const [
        BlockedEmail(pattern: '*example.com'),
        BlockedEmail(pattern: '*test'),
      ],
    );

    test('reads the list, and nothing at all as an empty one', () async {
      functions.handlers['admin.listBlockedEmails'] = (_) => answer;
      expect(await repo.blockedEmails(), list);
      functions.handlers['admin.listBlockedEmails'] = (_) =>
          <String, Object?>{};
      expect(await repo.blockedEmails(), const BlockedEmails());
    });

    test('an entry knows who it takes in', () {
      final [sub, one] = list.entries;
      expect((sub.domain, sub.subdomains), ('rival.com', true));
      expect((one.domain, one.subdomains), (null, false));
      const at = BlockedEmail(pattern: '*@rival.com');
      expect((at.domain, at.subdomains), ('rival.com', false));
    });

    test('blocks, saying they are sure only once they are, and '
        'unblocks', () async {
      functions.handlers['admin.blockEmail'] = (_) => {
        ...answer,
        'pattern': '*rival.com',
      };
      functions.handlers['admin.unblockEmail'] = (_) => answer;
      expect(await repo.blockEmail(' *Rival.com '), (
        pattern: '*rival.com',
        list: list,
      ));
      expect(functions.lastData('admin.blockEmail'), {'pattern': '*Rival.com'});
      await repo.blockEmail('gmail.com', sure: true);
      expect(functions.lastData('admin.blockEmail'), {
        'pattern': 'gmail.com',
        'sure': true,
      });
      expect(await repo.unblockEmail('*rival.com'), list);
      expect(functions.lastData('admin.unblockEmail'), {
        'pattern': '*rival.com',
      });
    });

    test('a refusal keeps its reason', () async {
      for (final reason in ['not-an-address', 'common-domain']) {
        functions.fail('admin.blockEmail', 'failed-precondition', reason);
        await expectLater(
          repo.blockEmail('*com'),
          throwsA(
            isA<ActionRefused>().having((e) => e.reason, 'reason', reason),
          ),
        );
      }
    });

    test('a new account says when its address is blocked', () async {
      functions.handlers['admin.createUser'] = (_) => {
        'uid': 'new1',
        'emailBlocked': true,
      };
      expect(await repo.createUser(email: 'p@rival.com', displayName: 'Pat'), (
        uid: const UserId('new1'),
        emailBlocked: true,
      ));
    });
  });

  group('Email problems (ADMIN-14, #39)', () {
    Future<void> put(String id, int minute, [Map<String, Object?>? more]) =>
        db.doc('emailFailures/$id').set({
          'kind': 'setup',
          'to': 'pat@example.com',
          'uid': 'pat',
          'name': 'Pat Lee',
          'groupId': 'g1',
          'teamName': 'Thunder',
          'byUid': 'sam',
          'byName': 'Sam Rivera',
          'source': 'provider',
          'code': '429',
          'message': 'daily quota',
          'plain': "The day's email limit was reached.",
          'createdAt': Timestamp.fromDate(
            DateTime.utc(2026, 12, 19, 15, minute),
          ),
          ...?more,
        });

    test('reads them straight from emailFailures, newest first, a page at a '
        'time', () async {
      for (var i = 0; i < 5; i++) {
        await put('f$i', i);
      }
      final first = await repo.emailFailures(limit: 2);
      expect([for (final f in first.items) f.id], ['f4', 'f3']);
      expect(first.next, isNotNull);
      final second = await repo.emailFailures(limit: 2, after: first.next);
      expect([for (final f in second.items) f.id], ['f2', 'f1']);
      final last = await repo.emailFailures(limit: 2, after: second.next);
      expect([for (final f in last.items) f.id], ['f0']);
      // A short page is the last one.
      expect(last.next, isNull);
      // No callable: the rules let only super admins list them.
      expect(functions.sent, isEmpty);
    });

    test('a page is 30 unless asked otherwise', () async {
      for (var i = 0; i < 31; i++) {
        await put('f${i.toString().padLeft(2, '0')}', i);
      }
      final page = await repo.emailFailures();
      expect(page.items, hasLength(emailFailurePageSize));
      expect(emailFailurePageSize, 30);
      expect(page.next, isNotNull);
    });

    test(
      'maps every field, and what its sender did not know to null',
      () async {
        await put('whole', 1);
        await put('bare', 0, {
          'kind': 'passwordReset',
          'uid': null,
          'name': null,
          'groupId': null,
          'teamName': '',
          'byUid': null,
          'byName': null,
          'code': '',
          'message': '',
        });
        final [whole, bare] = (await repo.emailFailures()).items;
        expect(
          whole,
          EmailFailure(
            id: 'whole',
            kind: EmailFailureKind.setup,
            to: 'pat@example.com',
            uid: const UserId('pat'),
            name: 'Pat Lee',
            groupId: _g,
            teamName: 'Thunder',
            byUid: const UserId('sam'),
            byName: 'Sam Rivera',
            plain: "The day's email limit was reached.",
            code: '429',
            message: 'daily quota',
            createdAt: DateTime.utc(2026, 12, 19, 15, 1).toLocal(),
          ),
        );
        expect(bare.kind, EmailFailureKind.passwordReset);
        expect([
          bare.uid,
          bare.name,
          bare.groupId,
          bare.teamName,
          bare.byUid,
        ], everyElement(isNull));
        expect(bare.byName, isNull);
        expect([bare.code, bare.message], ['', '']);
      },
    );

    test('a kind this build does not know reads as other', () async {
      await put('new', 0, {'kind': 'weeklyDigest'});
      await put('none', 1, {'kind': null});
      final items = (await repo.emailFailures()).items;
      expect(
        [for (final f in items) f.kind],
        [EmailFailureKind.other, EmailFailureKind.other],
      );
      expect(EmailFailureKind.parse('invite'), EmailFailureKind.invite);
      expect(EmailFailureKind.parse('other'), EmailFailureKind.other);
    });

    test('reads one by its id, or null when it is gone', () async {
      await put('f1', 1);
      expect((await repo.emailFailure('f1'))?.to, 'pat@example.com');
      expect(await repo.emailFailure('gone'), isNull);
    });

    test('the dashboard counts the last 7 days of them', () async {
      functions.handlers['admin.dashboard'] = (_) => <Object?, Object?>{
        'users': 1,
        'emailProblems': 7,
      };
      expect((await repo.totals()).emailProblems, 7);
      // A server from before it sends none.
      functions.handlers['admin.dashboard'] = (_) => <Object?, Object?>{
        'users': 1,
      };
      expect((await repo.totals()).emailProblems, 0);
    });
  });

  test('reads the dashboard totals (ADMIN-2)', () async {
    functions.handlers['admin.dashboard'] = (_) => <Object?, Object?>{
      'users': 10,
      'teams': 3,
      'openReports': 1,
      'storageBytes': 2048.0,
    };
    final t = await repo.totals();
    expect(t.users, 10);
    expect(t.teams, 3);
    expect(t.openReports, 1);
    expect(t.storageBytes, 2048);
    expect(t.messages, 0);
    // A server from before #166 sends no place counts.
    expect(t.placeSearchesMax, 0);
    expect(t.placeLookupsMax, 0);
    expect(t.placeSearches, isNull);
    // Nor versions in use (#169).
    expect(t.versions, isNull);
  });

  test('reads the versions in use (#169)', () async {
    functions.handlers['admin.dashboard'] = (_) => <Object?, Object?>{
      'versions': [
        {
          'platform': 'android',
          'version': '1.5.4',
          'build': '661',
          'people': 3,
        },
        {'platform': 'web', 'version': '1.5.4', 'build': '', 'people': 2.0},
        // One the app doesn't know is left out.
        {'platform': 'windows', 'version': '1.0', 'build': '1', 'people': 1},
        'junk',
      ],
    };
    var t = await repo.totals();
    expect(t.versions, const [
      AdminVersionCount(
        platform: DevicePlatform.android,
        version: '1.5.4',
        build: '661',
        people: 3,
      ),
      AdminVersionCount(
        platform: DevicePlatform.web,
        version: '1.5.4',
        people: 2,
      ),
    ]);
    functions.handlers['admin.dashboard'] = (_) => <Object?, Object?>{
      'versions': <Object?>[],
    };
    t = await repo.totals();
    expect(t.versions, isEmpty);
  });

  test("reads today's place searches and address lookups (#166)", () async {
    functions.handlers['admin.dashboard'] = (_) => <Object?, Object?>{
      'placeLookups': 41,
      'placeLookupsMax': 322,
      'placeSearches': 57.0,
      'placeSearchesMax': 320,
    };
    var t = await repo.totals();
    expect(t.placeLookups, 41);
    expect(t.placeLookupsMax, 322);
    expect(t.placeSearches, 57);
    expect(t.placeSearchesMax, 320);
    // Google's count of searches couldn't be read.
    functions.handlers['admin.dashboard'] = (_) => <Object?, Object?>{
      'placeLookups': 2,
      'placeLookupsMax': 30,
      'placeSearches': null,
      'placeSearchesMax': 30,
    };
    t = await repo.totals();
    expect(t.placeSearches, isNull);
    expect(t.placeSearchesMax, 30);
    expect(t.placeLookups, 2);
  });

  test('lists and opens teams (ADMIN-3)', () async {
    functions.handlers['admin.listTeams'] = (_) => {
      'rows': [
        {
          'id': 'g1',
          'name': 'Thunder',
          'sport': 'softball',
          'teamType': 'youth',
          'owner': {'uid': 'coach', 'name': 'Jordan'},
          'memberCount': 12,
          'lastMessageAt': '2026-10-01T12:00:00Z',
          'status': 'suspended',
          'createdAt': 1700000000000,
          'plan': 'premium',
        },
        {'id': 'g2', 'name': 'Other', 'ownerId': 'x', 'ownerName': 'Pat'},
      ],
      'nextCursor': 'g2',
    };
    final page = await repo.listTeams(
      const AdminTeamQuery(query: ' thu ', status: TeamStatus.suspended),
    );
    expect(page.items.first.ownerName, 'Jordan');
    expect(page.items.first.status, TeamStatus.suspended);
    expect(
      page.items.first.lastMessageAt?.toUtc(),
      DateTime.utc(2026, 10, 1, 12),
    );
    expect(page.items.last.ownerId, 'x');
    expect(page.items.last.status, TeamStatus.active);
    // The plan (#201), Free when there's none.
    expect(page.items.first.plan, TeamPlan.premium);
    expect(page.items.last.plan, TeamPlan.free);
    expect(page.next!.handle, 'g2');
    expect(functions.lastData('admin.listTeams'), {
      'query': 'thu',
      'sort': 'created',
      'direction': 'desc',
      'status': 'suspended',
      'limit': adminPageSize,
    });
    await repo.listTeams(
      const AdminTeamQuery(sort: AdminTeamSort.owner, ascending: true),
    );
    expect(functions.lastData('admin.listTeams'), {
      'sort': 'owner',
      'direction': 'asc',
      'limit': adminPageSize,
    });
    functions.handlers['admin.listTeams'] = (_) => {
      'rows': <Object?>[],
      'nextCursor': '',
    };
    final last = await repo.listTeams(const AdminTeamQuery(), after: page.next);
    expect(last.next, isNull);
    expect((functions.lastData('admin.listTeams')! as Map)['cursor'], 'g2');

    functions.handlers['admin.getTeam'] = (_) => {
      'team': {
        'ownerName': 'Jordan',
        'status': 'archived',
        'createdAt': '2026-01-01T00:00:00Z',
      },
      'members': [
        {
          'uid': 'coach',
          'role': 'owner',
          'displayName': 'Jordan',
          'title': 'Head coach',
        },
        {'uid': 'sam', 'displayName': 'Sam', 'pending': true},
      ],
      'players': [
        {'id': 'emma', 'displayName': 'Emma', 'jerseyNumber': '7'},
        {'id': 'jared', 'displayName': 'Jared', 'status': 'pending'},
      ],
      'guardians': [
        {'playerId': 'emma', 'uid': 'maria'},
        {'playerId': 'emma', 'uid': 'emma1', 'relation': 'self'},
      ],
      'invites': [
        {'id': 'K7XP', 'type': 'link', 'useCount': 3, 'maxUses': 10},
        {
          'code': 'EM1',
          'type': 'email',
          'email': 'a@example.com',
          'expiresAt': '2026-11-01T00:00:00Z',
        },
      ],
      'counts': {'events': 4, 'documents': 2, 'polls': 1},
    };
    final detail = await repo.team(_g);
    expect(detail.ownerName, 'Jordan');
    expect(detail.status, TeamStatus.archived);
    expect(detail.members.first.role, MemberRole.owner);
    expect(detail.members.last.pending, isTrue);
    expect(detail.players.first.jerseyNumber, '7');
    // Players without a status are active; links without a relation are
    // guardians (one team type).
    expect(detail.players.first.status, PlayerStatus.active);
    expect(detail.players.last.isPending, isTrue);
    expect(detail.guardians.first.uid, const UserId('maria'));
    expect(detail.guardians.first.relation, PlayerRelation.guardian);
    expect(detail.guardians.last.isSelf, isTrue);
    expect(detail.invites.first.isLink, isTrue);
    expect(detail.invites.first.code, 'K7XP');
    expect(detail.invites.last.email, 'a@example.com');
    expect(detail.eventCount, 4);
    expect(detail.pollCount, 1);
  });

  test(
    'changes teams and players through audited callables (ADMIN-3)',
    () async {
      await repo.openGroup(_g);
      await repo.setGroupSuspended(_g, suspended: true, note: ' spam ');
      expect(functions.lastData('admin.setGroupSuspended'), {
        'groupId': 'g1',
        'suspended': true,
        'note': 'spam',
      });
      await repo.setGroupSuspended(_g, suspended: false, note: ' ');
      expect(
        (functions.lastData('admin.setGroupSuspended')! as Map).containsKey(
          'note',
        ),
        isFalse,
      );
      await repo.setGroupArchived(_g, archived: true);
      await repo.deleteGroup(_g, 'Thunder');
      await repo.updateGroup(
        _g,
        name: ' Thunder ',
        sport: Sport.soccer,
        settings: const GroupSettings(allowMaybe: false),
        chatTheme: const ChatTheme(
          bubbleColor: 0xFF0F8A5F,
          background: ChatBackground.pattern,
        ),
        photoPath: 'groups/g1/avatar/1.jpg',
      );
      final sent = functions.lastData('admin.updateGroup')! as Map;
      expect(sent['name'], 'Thunder');
      expect(sent['sport'], 'soccer');
      expect((sent['settings'] as Map)['allowMaybe'], isFalse);
      expect(sent['chatTheme'], {
        'bubbleColor': '#0F8A5F',
        'background': 'pattern',
        'backgroundPath': null,
      });
      expect(sent.containsKey('description'), isFalse);
      expect(sent.containsKey('colorScheme'), isFalse);
      expect(sent.containsKey('newMemberNotificationLevel'), isFalse);
      // The team's default color scheme (SET-2).
      await repo.updateGroup(_g, colorScheme: TeamScheme.navy);
      expect(
        (functions.lastData('admin.updateGroup')! as Map)['colorScheme'],
        'navy',
      );
      // System default (#73): null, as the server and the rules take it.
      await repo.updateGroup(_g, clearColorScheme: true);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'colorScheme': null,
      });
      // Where new members' notifications start (TEAM-5, NOTIF-3).
      await repo.updateGroup(
        _g,
        newMemberNotificationLevel: NotificationLevel.important,
      );
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'newMemberNotificationLevel': 'important',
      });
      // Dues and the ledger turned on or off (TEAM-17), each only when
      // given.
      await repo.updateGroup(_g, ledgerEnabled: true);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'ledgerEnabled': true,
      });
      await repo.updateGroup(_g, duesEnabled: false);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'duesEnabled': false,
      });
      // Fees instead of Dues (#241).
      await repo.updateGroup(_g, duesAsFees: true);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'duesAsFees': true,
      });
      await repo.updateGroup(_g, hidePastReminders: false);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'hidePastReminders': false,
      });
      // How close to an event a player's Can't go tells the coaches
      // (#197); 0, any time, is sent like any other choice.
      await repo.updateGroup(_g, notGoingAlertHours: 48);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'notGoingAlertHours': 48,
      });
      await repo.updateGroup(_g, notGoingAlertHours: 0);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'notGoingAlertHours': 0,
      });
      // Coaches RSVP too (#199), on or off, only when given.
      await repo.updateGroup(_g, coachesRsvp: true);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'coachesRsvp': true,
      });
      await repo.updateGroup(_g, coachesRsvp: false);
      expect(functions.lastData('admin.updateGroup'), {
        'groupId': 'g1',
        'coachesRsvp': false,
      });
      await repo.updateGroup(_g, chatTheme: const ChatTheme());
      expect(
        ((functions.lastData('admin.updateGroup')! as Map)['chatTheme']
            as Map)['bubbleColor'],
        isNull,
      );
      // "Team color" goes as itself (#34).
      await repo.updateGroup(
        _g,
        chatTheme: const ChatTheme(bubbleColor: chatBubbleTeamColor),
      );
      expect(
        ((functions.lastData('admin.updateGroup')! as Map)['chatTheme']
            as Map)['bubbleColor'],
        'team',
      );
      await repo.updatePlayer(
        const PlayerId('emma'),
        name: ' Emma ',
        jerseyNumber: ' 7 ',
        walkUpSong: ' Jump Around ',
      );
      expect(functions.lastData('admin.updatePlayer'), {
        'playerId': 'emma',
        'displayName': 'Emma',
        'jerseyNumber': '7',
        'walkUpSong': 'Jump Around',
      });
      expect(
        functions.calls.map((c) => c.$1),
        containsAll([
          'admin.openGroup',
          'admin.archiveGroup',
          'admin.deleteGroup',
        ]),
      );
    },
  );

  test('turns a special edition scheme on and off for a team, and lists the '
      "teams it's on for (#200)", () async {
    await repo.setSpecialScheme(_g, TeamScheme.uglysweatergreen);
    expect(functions.lastData('admin.setSpecialScheme'), {
      'groupId': _g.value,
      'scheme': 'uglysweatergreen',
    });
    await repo.setSpecialScheme(_g, null);
    expect(functions.lastData('admin.setSpecialScheme'), {
      'groupId': _g.value,
      'scheme': null,
    });
    functions.handlers['admin.listSpecialTeams'] = (_) => {
      'rows': [
        {
          'id': 'g1',
          'name': 'Thunder',
          'scheme': 'uglysweatergreen',
          'since': '2026-12-20T15:00:00.000Z',
        },
        // One a newer server knows and this build doesn't is left out.
        {'id': 'g2', 'name': 'Comets', 'scheme': 'ugliestsweaterred'},
        // And so is anything that isn't special.
        {'id': 'g3', 'name': 'Hail', 'scheme': 'navy'},
      ],
    };
    final teams = await repo.specialTeams();
    expect(teams, hasLength(1));
    expect(teams.single.id, const GroupId('g1'));
    expect(teams.single.name, 'Thunder');
    expect(teams.single.scheme, TeamScheme.uglysweatergreen);
    expect(teams.single.since!.toUtc(), DateTime.utc(2026, 12, 20, 15));
    // None on anywhere.
    functions.handlers['admin.listSpecialTeams'] = (_) => {'rows': <Object>[]};
    expect(await repo.specialTeams(), isEmpty);
  });

  group("archiving, tags and owners' emails (#203)", () {
    test('archives a team from the panel and restores it, apart from making '
        'it read-only', () async {
      await repo.setGroupHidden(_g, hidden: true);
      expect(functions.lastData('admin.setGroupHidden'), {
        'groupId': 'g1',
        'hidden': true,
      });
      await repo.setGroupHidden(_g, hidden: false);
      expect(functions.lastData('admin.setGroupHidden'), {
        'groupId': 'g1',
        'hidden': false,
      });
      await repo.setGroupArchived(_g, archived: true);
      expect(functions.lastData('admin.archiveGroup'), {
        'groupId': 'g1',
        'archived': true,
      });
    });

    test(
      'reads an archived team as hidden, and a read-only one as archived',
      () async {
        functions.handlers['admin.listTeams'] = (_) => {
          'rows': [
            {
              'id': 'a',
              'name': 'A',
              'status': 'hidden',
              'tags': ['test'],
            },
            {'id': 'b', 'name': 'B', 'status': 'archived'},
            // A status this build doesn't know reads as active.
            {
              'id': 'c',
              'name': 'C',
              'status': 'gone',
              'tags': ['x', 3, ''],
            },
          ],
          'nextCursor': null,
        };
        final page = await repo.listTeams(
          const AdminTeamQuery(status: TeamStatus.hidden, tag: 'test'),
        );
        expect(functions.lastData('admin.listTeams'), {
          'sort': 'created',
          'direction': 'desc',
          'status': 'hidden',
          'tag': 'test',
          'limit': adminPageSize,
        });
        expect(
          [for (final t in page.items) t.status],
          [TeamStatus.hidden, TeamStatus.archived, TeamStatus.active],
        );
        expect(page.items[0].tags, ['test']);
        expect(page.items[1].tags, isEmpty);
        expect(page.items[2].tags, ['x']);
        await repo.listTeams(const AdminTeamQuery(sort: AdminTeamSort.tags));
        expect((functions.lastData('admin.listTeams')! as Map)['sort'], 'tags');
      },
    );

    test("reads a team's owner's email and tags", () async {
      functions.handlers['admin.getTeam'] = (_) => {
        'team': {'id': 'g1', 'name': 'Thunder', 'status': 'hidden'},
        'ownerName': 'Mara Edward',
        'ownerEmail': 'mara@example.com',
        'tags': ['test', 'School'],
      };
      final detail = await repo.team(_g);
      expect(detail.ownerEmail, 'mara@example.com');
      expect(detail.tags, ['test', 'School']);
      expect(detail.status, TeamStatus.hidden);
      // None the server knows, or a server from before #203.
      functions.handlers['admin.getTeam'] = (_) => {
        'team': {'id': 'g1', 'name': 'Thunder'},
        'ownerEmail': null,
      };
      final old = await repo.team(_g);
      expect(old.ownerEmail, isNull);
      expect(old.tags, isEmpty);
    });

    test('lists, puts on and takes off tags, for teams and people', () async {
      functions.handlers['admin.listTags'] = (_) => {
        'rows': [
          {'tag': 'School', 'count': 2},
          {'tag': '', 'count': 1},
          {'tag': 'test', 'count': 1},
        ],
      };
      final tags = await repo.tags(AdminTagKind.team);
      expect(functions.lastData('admin.listTags'), {'kind': 'team'});
      expect(tags, const [
        AdminTag(tag: 'School', count: 2),
        AdminTag(tag: 'test', count: 1),
      ]);
      functions.handlers['admin.editTags'] = (_) => {'changed': 2};
      expect(
        await repo.editTags(
          AdminTagKind.user,
          ['alex', 'sam'],
          add: ['coach'],
          remove: ['test'],
        ),
        2,
      );
      expect(functions.lastData('admin.editTags'), {
        'kind': 'user',
        'ids': ['alex', 'sam'],
        'add': ['coach'],
        'remove': ['test'],
      });
      functions.fail('admin.editTags', 'failed-precondition', 'too-many-tags');
      await expectLater(
        repo.editTags(AdminTagKind.team, ['g1'], add: ['x']),
        throwsA(isA<ActionRefused>()),
      );
    });

    test('filters and sorts people by tag, and reads theirs', () async {
      functions.handlers['admin.listUsers'] = (_) => {
        'rows': [
          {
            'uid': 'alex',
            'displayName': 'Alex',
            'tags': ['coach'],
          },
        ],
        'nextCursor': null,
      };
      final page = await repo.listUsers(
        const AdminUserQuery(tag: 'coach', sort: AdminUserSort.tags),
      );
      expect(functions.lastData('admin.listUsers'), {
        'sort': 'tags',
        'direction': 'desc',
        'tag': 'coach',
        'limit': adminPageSize,
      });
      expect(page.items.single.tags, ['coach']);
      functions.handlers['admin.getUser'] = (_) => {
        'uid': 'alex',
        'displayName': 'Alex',
        'tags': ['coach'],
      };
      expect((await repo.user(_u)).user.tags, ['coach']);
    });

    test("copies owners' emails, and deletes several with one email", () async {
      functions.handlers['admin.ownerEmails'] = (_) => {
        'rows': [
          {
            'groupId': 'g1',
            'name': 'Thunder',
            'ownerName': 'Mara Edward',
            'email': 'mara@example.com',
          },
          {'groupId': 'g2', 'name': 'Hail', 'ownerName': 'Kai', 'email': null},
        ],
      };
      final owners = await repo.ownerEmails([_g, const GroupId('g2')]);
      expect(functions.lastData('admin.ownerEmails'), {
        'groupIds': ['g1', 'g2'],
      });
      expect([for (final o in owners) o.email], ['mara@example.com', null]);
      expect(owners.first.ownerName, 'Mara Edward');

      await repo.deleteGroup(_g, 'Thunder', alert: false);
      expect(functions.lastData('admin.deleteGroup'), {
        'groupId': 'g1',
        'confirmName': 'Thunder',
        'alert': false,
      });
      // A delete of one sends what it always has.
      await repo.deleteGroup(_g, 'Thunder');
      expect(functions.lastData('admin.deleteGroup'), {
        'groupId': 'g1',
        'confirmName': 'Thunder',
      });
      await repo.alertTeamsDeleted([_g, const GroupId('g2')]);
      expect(functions.lastData('admin.alertTeamsDeleted'), {
        'groupIds': ['g1', 'g2'],
      });
    });
  });

  test("puts a team on a plan, and sets a team's Pester mode for a super "
      'admin who is not on it (#201, #202)', () async {
    for (final plan in TeamPlan.values) {
      await repo.setPlan(_g, plan);
      expect(functions.lastData('admin.setPlan'), {
        'groupId': _g.value,
        'plan': plan.value,
      });
    }
    await repo.updateGroup(_g, pesterMode: true, pesterDays: 5, pesterHours: 2);
    expect(functions.lastData('admin.updateGroup'), {
      'groupId': _g.value,
      'pesterMode': true,
      'pesterDays': 5,
      'pesterHours': 2,
    });
    await repo.updateGroup(_g, pesterMode: false);
    expect(functions.lastData('admin.updateGroup'), {
      'groupId': _g.value,
      'pesterMode': false,
    });
  });

  group('what each plan has (#205)', () {
    test(
      'saves a plan whole, and says what it did to the teams on it',
      () async {
        functions.handlers['admin.savePlan'] = (_) => {
          'turnedOff': {'specialSchemes': 1, 'pesterMode': 2},
          'storage': 3,
        };
        final r = await repo.savePlan(
          TeamPlan.pro,
          const PlanSettings(
            features: {PlanFeature.pesterMode},
            storageMb: 1000,
            playersMax: 50,
            rsvpEmailsPerDay: 30,
          ),
        );
        expect(functions.lastData('admin.savePlan'), {
          'plan': 'pro',
          'features': {'specialSchemes': false, 'pesterMode': true},
          'storageMb': 1000,
          'playersMax': 50,
          'rsvpEmailsPerDay': 30,
        });
        expect(r.turnedOff, {
          PlanFeature.specialSchemes: 1,
          PlanFeature.pesterMode: 2,
        });
        expect(r.storage, 3);
        // The platform default storage is sent as none; nothing back is
        // nothing done.
        functions.handlers['admin.savePlan'] = (_) => <String, Object?>{};
        final none = await repo.savePlan(TeamPlan.free, const PlanSettings());
        expect(
          (functions.lastData('admin.savePlan')! as Map)['storageMb'],
          isNull,
        );
        expect(none.turnedOff.values, everyElement(0));
        expect(none.storage, 0);
      },
    );

    test('counts the teams on each plan', () async {
      functions.handlers['admin.planCounts'] = (_) => {
        'free': 12,
        'pro': 1,
        'premium': 3,
      };
      expect(await repo.planCounts(), {
        TeamPlan.free: 12,
        TeamPlan.pro: 1,
        TeamPlan.premium: 3,
      });
    });

    test('reads config/app.plans over as the app ships, and never throws on '
        'a bad value', () async {
      expect(appConfigFromFirestore(const {}).plans, const Plans());
      final plans = appConfigFromFirestore(const {
        'plans': {
          'pro': {
            'specialSchemes': true,
            'pesterMode': false,
            'storageMb': 1000,
            'playersMax': 50,
            'rsvpEmailsPerDay': 30,
          },
          // A plan this build doesn't know is left out.
          'gold': {'pesterMode': true},
          // Anything but true or false, or a limit out of range or not a
          // whole number, is as it ships.
          'premium': {
            'specialSchemes': 'yes',
            'pesterMode': false,
            'storageMb': 0,
            'playersMax': 2.5,
            'rsvpEmailsPerDay': 101,
          },
          'free': 'not a map',
        },
      }).plans;
      expect(plans.saved.keys, {TeamPlan.pro, TeamPlan.premium});
      expect(
        plans.of(TeamPlan.pro),
        const PlanSettings(
          features: {PlanFeature.specialSchemes},
          storageMb: 1000,
          playersMax: 50,
          rsvpEmailsPerDay: 30,
        ),
      );
      expect(
        plans.of(TeamPlan.premium),
        const PlanSettings(features: {PlanFeature.specialSchemes}),
      );
      expect(plans.of(TeamPlan.free), const PlanSettings());
      expect(plansFromConfig('plans'), const Plans());
    });
  });

  test('lists, reads, and manages people (ADMIN-4)', () async {
    functions.handlers['admin.listUsers'] = (_) => {
      'rows': [
        {
          'id': 'alex',
          'displayName': 'Alex',
          'email': 'a@example.com',
          'status': 'disabled',
          'superAdmin': true,
          'app': {
            'platform': 'ios',
            'version': '1.5.4',
            'build': '661',
            'at': '2026-12-06T15:00:00.000Z',
          },
        },
      ],
    };
    final users = await repo.listUsers(
      const AdminUserQuery(query: 'al', filter: AdminUserFilter.disabled),
    );
    expect(users.items.single.uid, _u);
    // Newest joined first unless asked.
    expect(functions.lastData('admin.listUsers'), {
      'query': 'al',
      'filter': 'disabled',
      'sort': 'joined',
      'direction': 'desc',
      'limit': adminPageSize,
    });
    await repo.listUsers(
      const AdminUserQuery(sort: AdminUserSort.lastActive, ascending: true),
    );
    expect(functions.lastData('admin.listUsers'), {
      'sort': 'lastActive',
      'direction': 'asc',
      'limit': adminPageSize,
    });
    expect(users.items.single.status, UserStatus.disabled);
    expect(users.items.single.superAdmin, isTrue);
    // The app they opened last (#169).
    expect(
      users.items.single.app,
      AdminAppSeen(
        platform: DevicePlatform.ios,
        version: '1.5.4',
        build: '661',
        at: DateTime.utc(2026, 12, 6, 15).toLocal(),
      ),
    );
    expect(users.next, isNull);
    await repo.listUsers(
      const AdminUserQuery(
        filter: AdminUserFilter.android,
        sort: AdminUserSort.app,
        ascending: true,
      ),
    );
    expect(functions.lastData('admin.listUsers'), {
      'filter': 'android',
      'sort': 'app',
      'direction': 'asc',
      'limit': adminPageSize,
    });

    functions.handlers['admin.getUser'] = (_) => {
      'user': {'displayName': 'Alex', 'email': 'a@example.com'},
      'signInMethods': ['password'],
      'teams': [
        {'groupId': 'g1', 'groupName': 'Thunder', 'role': 'admin'},
        {'groupId': 'g2', 'name': 'Hawks'},
      ],
      // Each phone or browser (#169), the last first; a broken one left out.
      'apps': [
        {
          'platform': 'android',
          'version': '1.5.2',
          'build': '652',
          'at': '2026-12-05T15:00:00.000Z',
        },
        {'platform': 'web', 'version': '1.5.4'},
        {'platform': 'ios'},
        null,
      ],
    };
    final detail = await repo.user(_u);
    expect(detail.user.uid, _u);
    expect(detail.signInMethods, ['password']);
    expect(detail.teams.first.name, 'Thunder');
    expect(detail.teams.last.role, MemberRole.member);
    expect(detail.apps, [
      AdminAppSeen(
        platform: DevicePlatform.android,
        version: '1.5.2',
        build: '652',
        at: DateTime.utc(2026, 12, 5, 15).toLocal(),
      ),
      const AdminAppSeen(platform: DevicePlatform.web, version: '1.5.4'),
    ]);
    expect(detail.user.app, isNull);
    functions.handlers['admin.getUser'] = (_) => {'displayName': 'Flat'};
    expect((await repo.user(_u)).user.displayName, 'Flat');
    expect((await repo.user(_u)).apps, isEmpty);

    functions.handlers['admin.createUser'] = (_) => {'uid': 'new1'};
    expect(
      await repo.createUser(
        email: ' p@example.com ',
        displayName: ' Pat ',
        groupId: _g,
        role: MemberRole.admin,
      ),
      (uid: const UserId('new1'), emailBlocked: false),
    );
    expect(functions.lastData('admin.createUser'), {
      'email': 'p@example.com',
      'displayName': 'Pat',
      'groupId': 'g1',
      'role': 'admin',
    });
    await repo.createUser(
      email: 'q@example.com',
      displayName: 'Q',
      role: MemberRole.admin,
    );
    expect(
      (functions.lastData('admin.createUser')! as Map).containsKey('role'),
      isFalse,
    );

    await repo.renameUser(_u, ' Alex K ');
    await repo.addUserToGroup(_u, _g, MemberRole.member);
    expect(functions.lastData('admin.updateUser'), {
      'uid': 'alex',
      'addToGroup': {'groupId': 'g1', 'role': 'member'},
    });
    await repo.setUserDisabled(_u, disabled: true);
    await repo.revokeSessions(_u);
    await repo.sendPasswordReset(_u);
    await repo.deleteUser(_u);
    await repo.setSuperAdmin(_u, superAdmin: false);
    expect(
      functions.calls.map((c) => c.$1),
      containsAll([
        'admin.setUserDisabled',
        'admin.revokeSessions',
        'admin.sendPasswordReset',
        'admin.deleteUser',
        'admin.setSuperAdmin',
      ]),
    );
  });

  test('lists and resolves reports (ADMIN-5)', () async {
    functions.handlers['admin.listReports'] = (_) => {
      'rows': [
        {
          'id': 'r1',
          'groupId': 'g1',
          'groupName': 'Thunder',
          'targetType': 'user',
          'reason': 'harassment',
          'subjectName': 'Sam',
          'reporterName': 'Alex',
          'status': 'actioned',
          'resolution': 'removeMember',
        },
        {'id': 'r2', 'targetType': 'mystery', 'reason': 'mystery'},
      ],
    };
    final reports = await repo.listReports(ReportStatus.actioned);
    expect(reports.items.first.targetType, ReportTargetType.user);
    expect(reports.items.first.status, ReportStatus.actioned);
    expect(reports.items.last.targetType, ReportTargetType.message);
    expect(reports.items.last.reason, ReportReason.other);
    await repo.resolveReport('r1', AdminReportAction.dismiss, ' ok ');
    expect(functions.lastData('admin.resolveReport'), {
      'reportId': 'r1',
      'action': 'dismiss',
      'note': 'ok',
    });
  });

  test('maps refusals to failures', () async {
    for (final (code, message, type) in [
      ('failed-precondition', 'last-super-admin', isA<LastSuperAdmin>()),
      ('failed-precondition', 'owner-must-transfer', isA<OwnerMustTransfer>()),
      ('failed-precondition', 'team-archived', isA<ActionRefused>()),
      ('invalid-argument', 'bad', isA<InvalidInput>()),
      ('permission-denied', 'no', isA<PermissionDenied>()),
      ('not-found', 'gone', isA<NotFound>()),
      ('already-exists', 'taken', isA<EmailAlreadyInUse>()),
      ('resource-exhausted', 'slow', isA<RateLimited>()),
      ('unavailable', 'offline', isA<Offline>()),
      ('internal', 'boom', isA<UnknownFailure>()),
    ]) {
      functions.fail('admin.deleteUser', code, message);
      await expectLater(repo.deleteUser(_u), throwsA(type));
    }
  });

  test('reads the audit log with filters, newest first (ADMIN-6)', () async {
    for (var i = 0; i < 3; i++) {
      await db.doc('auditLogs/a$i').set({
        'actorId': 'admin',
        'action': i == 2 ? 'group.delete' : 'user.disable',
        'groupId': i == 2 ? 'g1' : null,
        'targetType': 'user',
        'targetId': 'alex',
        'before': {
          'status': 'active',
          'at': Timestamp.fromDate(DateTime.utc(2026)),
          'nested': <Object?, Object?>{'x': 1},
        },
        'after': {'status': 'disabled'},
        'createdAt': Timestamp.fromDate(DateTime(2026, 10, 1 + i, 12)),
      });
    }
    final all = await repo.auditLog(const AuditFilter(), limit: 2);
    expect(all.items.map((e) => e.id), ['a2', 'a1']);
    expect(all.items.first.groupId, _g);
    expect(all.items.last.groupId, isNull);
    expect(all.items.first.before!['at'], isA<String>());
    expect(all.items.first.before!['nested'], {'x': 1});
    expect(all.items.first.after, {'status': 'disabled'});
    final rest = await repo.auditLog(
      const AuditFilter(),
      after: all.next,
      limit: 2,
    );
    expect(rest.items.map((e) => e.id), ['a0']);
    final filtered = await repo.auditLog(
      AuditFilter(
        actorId: 'admin',
        action: 'user.disable',
        from: DateTime(2026, 10),
        until: DateTime(2026, 10, 2),
      ),
    );
    expect(filtered.items.map((e) => e.id), ['a0']);
    final byTeam = await repo.auditLog(const AuditFilter(groupId: _g));
    expect(byTeam.items.map((e) => e.id), ['a2']);
    // Read straight from auditLogs so far; any other sort asks the server.
    expect(functions.calls.where((c) => c.$1 == 'admin.listAudit'), isEmpty);
  });

  test('gets the audit log sorted another way from adminListAudit', () async {
    functions.handlers['admin.listAudit'] = (_) => {
      'rows': [
        {
          'id': 'a5',
          'actorId': 'admin',
          'actorName': 'Ada',
          'action': 'user.disable',
          'groupId': 'g1',
          'targetType': 'user',
          'targetId': 'sam',
          'before': {'status': 'active', 'at': '2026-10-01T12:00:00.000Z'},
          'after': {'status': 'disabled'},
          'createdAt': '2026-10-01T12:00:00.000Z',
        },
      ],
      'nextCursor': '50',
    };
    final page = await repo.auditLog(
      AuditFilter(
        actorId: 'admin',
        groupId: _g,
        from: DateTime.utc(2026, 10),
        until: DateTime.utc(2026, 10, 2),
        sort: AuditSort.who,
        ascending: true,
      ),
    );
    expect(functions.lastData('admin.listAudit'), {
      'actorId': 'admin',
      'groupId': _g.value,
      'from': '2026-10-01T00:00:00.000Z',
      'until': '2026-10-02T00:00:00.000Z',
      'sort': 'who',
      'direction': 'asc',
      'limit': adminPageSize,
    });
    final e = page.items.single;
    expect(
      (e.id, e.actorId, e.action, e.groupId),
      ('a5', 'admin', 'user.disable', const GroupId('g1')),
    );
    expect(e.before, {'status': 'active', 'at': '2026-10-01T12:00:00.000Z'});
    expect(e.createdAt?.toUtc(), DateTime.utc(2026, 10, 1, 12));
    expect(page.next!.handle, '50');
    await repo.auditLog(const AuditFilter(ascending: true), after: page.next);
    expect(functions.lastData('admin.listAudit'), {
      'sort': 'when',
      'direction': 'asc',
      'limit': adminPageSize,
      'cursor': '50',
    });
  });

  test('watches and updates config/app (ADMIN-7)', () async {
    expect(await repo.watchConfig().first, const AppConfig());
    await db.doc('config/app').set({
      'allowUserGroupCreation': false,
      'maxUploadMb': 5,
      'supportEmail': 'help@example.com',
      'emailAdminAlerts': false,
      'announcementBanner': {
        'text': 'Maintenance',
        'severity': 'warning',
        'expiresAt': Timestamp.fromDate(DateTime.utc(2026, 11)),
      },
    });
    final config = await repo.watchConfig().first;
    // Platform settings' older "Anyone can create teams" turned off reads
    // as the team creation kill switch on (#206).
    expect(config.killSwitches, {
      KillSwitch.teamCreation: const KillSwitchState(),
    });
    expect(config.maxUploadMb, 5);
    expect(config.emailAdminAlerts, isFalse);
    expect(const AppConfig().emailAdminAlerts, isTrue);
    expect(config.announcementBanner!.severity, BannerSeverity.warning);
    expect(
      appConfigFromFirestore(const {
        'announcementBanner': {'text': 'x'},
      }).announcementBanner,
      isNull,
    );

    // The schemes for new people (#142) and for the website (#192), each
    // null until set; one the app doesn't know reads as none.
    expect(config.defaultScheme, isNull);
    expect(config.websiteScheme, isNull);
    final schemes = appConfigFromFirestore(const {
      'defaultScheme': 'light',
      'websiteScheme': 'navy',
    });
    expect(schemes.defaultScheme, TeamScheme.light);
    expect(schemes.websiteScheme, TeamScheme.navy);
    expect(
      appConfigFromFirestore(const {'websiteScheme': 'plaid'}).websiteScheme,
      isNull,
    );

    await repo.updateConfig(
      config.copyWith(
        supportEmail: ' s@example.com ',
        websiteScheme: TeamScheme.sky,
      ),
    );
    final sent = functions.lastData('admin.updateConfig')! as Map;
    expect(sent['supportEmail'], 's@example.com');
    // By the app's stored value; the server gives the website its own name
    // for it.
    expect(sent['websiteScheme'], 'sky');
    expect(sent['defaultScheme'], isNull);
    expect(sent['emailAdminAlerts'], isFalse);
    // The kill switch took its place (#206): never sent from here.
    expect(sent.containsKey('allowUserGroupCreation'), isFalse);
    expect(
      (sent['announcementBanner'] as Map)['expiresAt'],
      '2026-11-01T00:00:00.000Z',
    );
    await repo.updateConfig(const AppConfig());
    final plain = functions.lastData('admin.updateConfig')! as Map;
    expect(plain['announcementBanner'], isNull);
    // Sent as null, which puts the website's own back.
    expect(plain.containsKey('websiteScheme'), isTrue);
    expect(plain['websiteScheme'], isNull);
    // How many teams moved to the storage limit (STORE-1).
    functions.handlers['admin.updateConfig'] = (_) => {
      'ok': true,
      'teamsUpdated': 4,
    };
    expect(await repo.updateConfig(const AppConfig()), 4);
  });

  // #206, the owner 2026-12-21: "add a kill switch section to the super
  // admin panel ... I would like individual kill switch toggles".
  test(
    'reads the kill switches that are on, and turns one on and off (#206)',
    () async {
      final at = DateTime.utc(2026, 12, 21, 15, 5);
      await db.doc('config/app').set({
        'allowUserGroupCreation': true,
        'killSwitches': {
          'uploads': {'since': Timestamp.fromDate(at), 'by': 'root'},
          'maps': <String, Object?>{},
          // Not a switch this app knows, or not a map: left out.
          'logins': {'since': Timestamp.fromDate(at), 'by': 'root'},
          'pushes': true,
        },
      });
      final config = await repo.watchConfig().first;
      expect(config.killSwitches, {
        KillSwitch.uploads: KillSwitchState(since: at.toLocal(), by: 'root'),
        KillSwitch.maps: const KillSwitchState(),
      });
      // Pushes, emails and Google Maps stop super admins too; the rest don't.
      expect(config.stops(KillSwitch.maps, superAdmin: true), isTrue);
      expect(config.stops(KillSwitch.uploads, superAdmin: true), isFalse);
      expect(config.stops(KillSwitch.uploads, superAdmin: false), isTrue);
      expect(config.stops(KillSwitch.pushes, superAdmin: false), isFalse);

      functions.handlers['admin.setKillSwitch'] = (_) => {
        'ok': true,
        'changed': true,
        'teams': 12,
      };
      expect(await repo.setKillSwitch(KillSwitch.uploads, on: true), 12);
      expect(functions.lastData('admin.setKillSwitch'), {
        'name': 'uploads',
        'on': true,
      });
      functions.handlers['admin.setKillSwitch'] = (_) => {
        'ok': true,
        'changed': false,
        'teams': 0,
      };
      expect(await repo.setKillSwitch(KillSwitch.googleLogins, on: false), 0);
      expect(functions.lastData('admin.setKillSwitch'), {
        'name': 'googleLogins',
        'on': false,
      });
    },
  );

  test("reads the first theme editor's themes (#82)", () async {
    await db.doc('config/app').set({
      'themes': {
        'army': {'accent': '#1E90FF', 'page': null, 'card': null},
        'custom1': {'name': 'Night Game', 'base': 'navy', 'card': '#202A44'},
        'custom2': {'name': 'No base'},
      },
    });
    expect((await repo.watchConfig().first).themes, {
      TeamScheme.army: const ThemeOverride(accent: 0xFF1E90FF),
      TeamScheme.custom1: const ThemeOverride(
        name: 'Night Game',
        base: TeamScheme.navy,
        card: 0xFF202A44,
      ),
    });
  });

  group('the dues tags (#176)', () {
    test('reads config/app.dueTags, leaving out whatever is unreadable, '
        'and the defaults without it', () async {
      expect((await repo.watchConfig().first).dueTags, const DueTagSettings());
      await db.doc('config/app').set({
        'dueTags': {
          'labels': {
            'en': {
              'pastDue': '  Late  ',
              'unpaid': '',
              'dueSoon': 'Way too long for a tag, really',
              'dueToday': 'Two\nlines',
              'paid': 7,
              'nope': 'Unknown tag',
            },
            'es': {'pastDue': 'Atrasado'},
            'fr': 'not a map',
          },
          'colors': {
            'light': {
              'pastDue': '#b91c1c',
              'paid': 'green',
              'waived': '#12345',
            },
            'dark': {'dueToday': '#FF8FC8'},
            'sepia': {'paid': '#000000'},
          },
          'soonDays': 3,
          'pastDueDays': 120,
        },
      });
      expect(
        (await repo.watchConfig().first).dueTags,
        const DueTagSettings(
          labels: {
            'en': {DueTag.pastDue: 'Late'},
            'es': {DueTag.pastDue: 'Atrasado'},
          },
          lightColors: {DueTag.pastDue: 0xFFB91C1C},
          darkColors: {DueTag.dueToday: 0xFFFF8FC8},
          soonDays: 3,
          // pastDueDays 120 is out of range, so it's as it ships (10).
        ),
      );
      // Not a map at all, or days that aren't whole numbers: as it ships.
      expect(dueTagsFromConfig('junk'), const DueTagSettings());
      expect(
        dueTagsFromConfig(const {
          'soonDays': 2.5,
          'pastDueDays': '4',
          'labels': 3,
          'colors': {'light': 'x'},
        }),
        const DueTagSettings(),
      );
    });

    test(
      'saves them through the admin callable, as the server takes them',
      () async {
        await repo.saveDueTags(
          const DueTagSettings(
            labels: {
              'en': {DueTag.pastDue: ' Late '},
            },
            lightColors: {DueTag.pastDue: 0xFFB91C1C},
            darkColors: {DueTag.dueToday: 0xFFFF8FC8},
            soonDays: 0,
            pastDueDays: 5,
          ),
        );
        expect(functions.lastData('admin.saveDueTags'), {
          'labels': {
            'en': {'pastDue': 'Late'},
          },
          'colors': {
            'light': {'pastDue': '#B91C1C'},
            'dark': {'dueToday': '#FF8FC8'},
          },
          'soonDays': 0,
          'pastDueDays': 5,
        });
        await repo.saveDueTags(const DueTagSettings());
        expect(functions.lastData('admin.saveDueTags'), {
          'labels': <String, Object?>{},
          'colors': {'light': <String, Object?>{}, 'dark': <String, Object?>{}},
          'soonDays': 7,
          'pastDueDays': 10,
        });
      },
    );
  });

  group('the minimum app versions (ADMIN-13, #193)', () {
    test("reads each platform's minimum and what it may be set to", () async {
      functions.handlers['admin.getMinVersions'] = (_) => <Object?, Object?>{
        'status': 'ok',
        'versions': <Object?, Object?>{
          'ios': '1.5.11',
          'android': '1.5.9',
          'web': '0.0.0',
        },
        'choices': <Object?, Object?>{
          'ios': [
            <Object?, Object?>{'version': '1.5.11', 'people': 7},
            <Object?, Object?>{'version': '1.5.8', 'people': 3.0},
            <Object?, Object?>{'version': '0.0.0', 'people': 0},
            // Not a choice: left out.
            <Object?, Object?>{'people': 4},
            'nonsense',
          ],
          'android': [
            <Object?, Object?>{'version': '1.5.9'},
          ],
          // A platform this app doesn't know is left out.
          'mac': [
            <Object?, Object?>{'version': '1.0.0', 'people': 1},
          ],
        },
        'days': 30,
      };
      final settings = await repo.minVersions();
      expect(functions.lastData('admin.getMinVersions'), <String, Object?>{});
      expect(settings.status, MinVersionsStatus.ok);
      expect(settings.versions, {
        DevicePlatform.ios: '1.5.11',
        DevicePlatform.android: '1.5.9',
        DevicePlatform.web: '0.0.0',
      });
      expect(settings.choices, {
        DevicePlatform.ios: const [
          MinVersionChoice(version: '1.5.11', people: 7),
          MinVersionChoice(version: '1.5.8', people: 3),
          MinVersionChoice(version: '0.0.0'),
        ],
        DevicePlatform.android: const [MinVersionChoice(version: '1.5.9')],
        DevicePlatform.web: const <MinVersionChoice>[],
      });
      expect(settings.days, 30);
      expect(settings.olderPeople(DevicePlatform.ios, '1.5.11'), 3);
    });

    test("reads why they can't be changed here", () async {
      functions.handlers['admin.getMinVersions'] = (_) => <Object?, Object?>{
        'status': 'not-set-up',
        'versions': null,
        'choices': null,
        'days': 30,
      };
      final notSetUp = await repo.minVersions();
      expect(notSetUp.status, MinVersionsStatus.notSetUp);
      expect(notSetUp.versions, isEmpty);
      expect(notSetUp.versionOf(DevicePlatform.ios), noMinimumVersion);
      functions.handlers['admin.getMinVersions'] = (_) => <Object?, Object?>{
        'status': 'unavailable',
      };
      expect((await repo.minVersions()).status, MinVersionsStatus.unavailable);
      // A status from a newer server reads as unavailable, with nothing
      // to save, and an answer with nothing in it does too.
      functions.handlers['admin.getMinVersions'] = (_) => <Object?, Object?>{
        'status': 'paused',
        'versions': <Object?, Object?>{'ios': '1.5.9'},
      };
      expect((await repo.minVersions()).status, MinVersionsStatus.unavailable);
      expect(
        minVersionsFromCallable(const {}).status,
        MinVersionsStatus.unavailable,
      );
      expect(minVersionsFromCallable(const {'status': 'ok'}).days, 30);
    });

    test('sends all three platforms and reads them back as saved', () async {
      functions.handlers['admin.setMinVersions'] = (data) => <Object?, Object?>{
        'status': 'ok',
        'versions': data,
        'choices': <Object?, Object?>{},
        'days': 30,
      };
      final saved = await repo.setMinVersions({
        DevicePlatform.ios: '1.5.11',
        DevicePlatform.android: '1.5.9',
      });
      // A platform left out is sent as no minimum, so the server always
      // gets all three.
      expect(functions.lastData('admin.setMinVersions'), {
        'ios': '1.5.11',
        'android': '1.5.9',
        'web': '0.0.0',
      });
      expect(saved.status, MinVersionsStatus.ok);
      expect(saved.versionOf(DevicePlatform.ios), '1.5.11');
      expect(saved.versionOf(DevicePlatform.web), '0.0.0');
    });

    test('a refused save is a failure that says why', () async {
      for (final reason in [
        'min-versions-changed',
        'min-versions-not-set-up',
        'min-versions-unavailable',
      ]) {
        functions.fail('admin.setMinVersions', 'failed-precondition', reason);
        await expectLater(
          repo.setMinVersions(const {}),
          throwsA(
            isA<ActionRefused>().having((f) => f.reason, 'reason', reason),
          ),
        );
      }
      functions.fail(
        'admin.setMinVersions',
        'invalid-argument',
        'unknown-version',
      );
      await expectLater(
        repo.setMinVersions(const {}),
        throwsA(isA<InvalidInput>()),
      );
    });
  });

  group("owners' emails, Play test teams and sign-in methods in the "
      'lists (#204)', () {
    test("reads each team row's owner's email, its Play test label and "
        'sorts by plan', () async {
      functions.handlers['admin.listTeams'] = (_) => {
        'rows': [
          {
            'id': 'a',
            'name': 'Robots',
            'ownerEmail': 'sam.48213@gmail.com',
            'playTest': true,
          },
          // No email, or an empty one, is none; a server from before #204
          // sends neither field.
          {'id': 'b', 'name': 'B', 'ownerEmail': '', 'playTest': 'yes'},
          {'id': 'c', 'name': 'C'},
        ],
        'nextCursor': null,
      };
      final page = await repo.listTeams(
        const AdminTeamQuery(sort: AdminTeamSort.plan),
      );
      expect((functions.lastData('admin.listTeams')! as Map)['sort'], 'plan');
      expect(
        [for (final t in page.items) (t.ownerEmail, t.playTest)],
        [('sam.48213@gmail.com', true), (null, false), (null, false)],
      );
    });

    test("reads how each person signs in, or that it's not known", () async {
      functions.handlers['admin.listUsers'] = (_) => {
        'rows': [
          {
            'id': 'alex',
            'signInMethods': ['google.com', 'password', 3],
          },
          {'id': 'old'},
        ],
      };
      final users = await repo.listUsers(const AdminUserQuery());
      expect(users.items[0].signInMethods, ['google.com', 'password']);
      expect(users.items[1].signInMethods, isEmpty);
    });
  });
}
