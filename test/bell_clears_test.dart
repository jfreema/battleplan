// The bell clears itself (#222, UX4 on the UX and feature ideas page; the
// owner, 2026-12-25: "then, do UX4"): answering, opening, or approving
// something takes what the bell has about it off the count, however I got
// there (SPEC NOTIF-11). That my own edits aren't news to me is the
// server's part (functions/src/schedule); here, an edit says whose it is.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/chat/domain/message.dart';
import 'package:battleplan/features/documents/domain/document.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/presentation/roster_requests.dart';
import 'package:battleplan/features/notifications/domain/bell_target.dart';
import 'package:battleplan/features/notifications/domain/notification_item.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/polls/domain/poll.dart';
import 'package:battleplan/features/safety/domain/safety.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/presentation/next_up.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _a = GroupId('a');

const _coach = AuthUser(
  uid: 'coach',
  email: 'coach@example.com',
  emailVerified: true,
);

/// An unread item about [type]/[id], on Thunder unless [team] says.
NotificationItem _item(
  String itemId,
  NotifyKind kind,
  String type,
  String id, {
  String team = 'a',
  String actor = 'sam',
  Duration age = const Duration(minutes: 5),
}) => NotificationItem(
  id: itemId,
  groupId: GroupId(team),
  kind: kind,
  title: 'Thunder',
  body: itemId,
  route: '/g/a/chat',
  actorId: actor,
  targetType: type,
  targetId: id,
  createdAt: DateTime.now().subtract(age),
);

void main() {
  group('what each thing clears', () {
    NotificationItem about(
      NotifyKind kind,
      String type,
      String id, {
      String team = 'a',
      String actor = 'sam',
    }) => _item('n', kind, type, id, team: team, actor: actor);

    test('opening an event clears all of it; answering, all but who '
        "can't go", () {
      const e1 = EventId('e1');
      for (final kind in [
        NotifyKind.eventCreated,
        NotifyKind.eventChanged,
        NotifyKind.eventReminder,
      ]) {
        final n = about(kind, 'event', 'e1');
        expect(BellTarget.event(e1).covers(n), isTrue, reason: '$kind');
        expect(BellTarget.answered(e1).covers(n), isTrue, reason: '$kind');
      }
      // Somebody else's answer (#197), which mine doesn't tell me about.
      final cantGo = about(NotifyKind.playerNotGoing, 'event', 'e1');
      expect(BellTarget.event(e1).covers(cantGo), isTrue);
      expect(BellTarget.answered(e1).covers(cantGo), isFalse);
      // Another event, and something else with the same ID.
      expect(
        BellTarget.event(e1)
            .covers(about(NotifyKind.eventReminder, 'event', 'e2')),
        isFalse,
      );
      expect(
        BellTarget.event(e1).covers(about(NotifyKind.reply, 'message', 'e1')),
        isFalse,
      );
    });

    test("a request is one person's for one player", () {
      const noah = PlayerId('noah');
      final pats = about(
        NotifyKind.guardianRequest,
        'player',
        'noah',
        actor: 'pat',
      );
      final request = BellTarget.request(noah, from: const UserId('pat'));
      expect(request.covers(pats), isTrue);
      expect(request.covers(pats.copyWith(actorId: 'kim')), isFalse);
      expect(request.covers(pats.copyWith(targetId: 'emma')), isFalse);
      // The player's page clears that mine was approved, not one waiting.
      expect(BellTarget.player(noah).covers(pats), isFalse);
      expect(
        BellTarget.player(noah)
            .covers(pats.copyWith(kind: NotifyKind.guardianApproved)),
        isTrue,
      );
      // So does the team's Schedule (#227), for every player of that team.
      final approved = pats.copyWith(kind: NotifyKind.guardianApproved);
      expect(const BellTarget.approvals(_a).covers(approved), isTrue);
      expect(
        const BellTarget.approvals(_a).covers(approved.copyWith(targetId: 'x')),
        isTrue,
      );
      expect(const BellTarget.approvals(_a).covers(pats), isFalse);
      expect(
        const BellTarget.approvals(GroupId('b')).covers(approved),
        isFalse,
      );
    });

    test("a team's reports, storage, and being added are that team's", () {
      final report = about(NotifyKind.contentReported, 'report', 'r1');
      expect(const BellTarget.reports(_a).covers(report), isTrue);
      expect(const BellTarget.reports(GroupId('b')).covers(report), isFalse);
      final storage = about(NotifyKind.storageWarning, 'group', 'a');
      final added = about(NotifyKind.addedToTeam, 'group', 'a');
      expect(BellTarget.storage(_a).covers(storage), isTrue);
      expect(BellTarget.storage(_a).covers(added), isFalse);
      expect(BellTarget.team(_a).covers(added), isTrue);
      expect(BellTarget.team(_a).covers(storage), isFalse);
    });

    test('the same thing is equal, so a rebuilt page clears once', () {
      expect(BellTarget.team(_a), BellTarget.team(_a));
      expect(BellTarget.team(_a).hashCode, BellTarget.team(_a).hashCode);
      expect(BellTarget.team(_a), isNot(BellTarget.storage(_a)));
      expect(BellTarget.team(_a), isNot(BellTarget.team(const GroupId('b'))));
    });

    test('reading the chat up to a message clears what came by then', () {
      final now = DateTime(2026, 12, 25, 12);
      NotificationItem at(NotifyKind kind, Duration after) =>
          about(kind, 'message', 'm').copyWith(createdAt: now.add(after));
      const second = Duration(seconds: 1);
      for (final kind in [
        NotifyKind.reply,
        NotifyKind.mention,
        NotifyKind.announcement,
        NotifyKind.pollCreated,
      ]) {
        // Written a moment after its message, which is what counts.
        expect(
          readInChat(at(kind, second), upTo: now, sentAt: now),
          isTrue,
          reason: '$kind',
        );
        // Not loaded: the item's own time.
        expect(readInChat(at(kind, -second), upTo: now), isTrue);
        expect(readInChat(at(kind, second), upTo: now), isFalse);
        expect(
          readInChat(at(kind, second), upTo: now, sentAt: now.add(second)),
          isFalse,
        );
      }
      // What happened to a poll since isn't in reading past it.
      for (final kind in [NotifyKind.pollClosed, NotifyKind.pollVoteReplaced]) {
        expect(readInChat(at(kind, -second), upTo: now, sentAt: now), isFalse);
      }
      // Nor is anything that isn't a message.
      expect(
        readInChat(
          about(NotifyKind.eventCreated, 'event', 'm'),
          upTo: now.add(second),
        ),
        isFalse,
      );
    });
  });

  group('in the app', () {
    Event event(String id, int days) {
      final day = DateTime.now().add(Duration(days: days));
      final start = DateTime(day.year, day.month, day.day, 16);
      return Event(
        id: EventId(id),
        groupId: _a,
        type: EventType.practice,
        title: 'Practice',
        startAt: start,
        endAt: start.add(const Duration(hours: 1)),
        timeZone: 'America/Chicago',
        createdBy: 'boss',
        location: const EventLocation(name: 'Field 3'),
      );
    }

    /// What's still unread.
    List<String> unread(FakeNotificationRepository n) => [
      for (final i in n.items)
        if (!i.read) i.id,
    ];

    /// The count on the bell in the header.
    Finder badge(String count) => find.descendant(
      of: find.byTooltip('Notifications'),
      matching: find.text(count),
    );

    Future<void> goTo(WidgetTester tester, String path) async {
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
      await tester.pumpAndSettle();
    }

    /// Two events, with a reminder, a new place and a "can't go" about the
    /// first, and the second one's new.
    FakeNotificationRepository aboutEvents() => FakeNotificationRepository([
      _item('new', NotifyKind.eventCreated, 'event', 'e2'),
      _item('cantGo', NotifyKind.playerNotGoing, 'event', 'e1'),
      _item('moved', NotifyKind.eventChanged, 'event', 'e1'),
      _item('remind', NotifyKind.eventReminder, 'event', 'e1'),
    ]);

    Future<FakeRsvpRepository> openEvents(
      WidgetTester tester,
      FakeNotificationRepository notifications, {
      MemberRole role = MemberRole.member,
      String path = '/g/a/chat',
    }) async {
      final events = FakeEventRepository([event('e1', 1), event('e2', 3)]);
      final rsvps = FakeRsvpRepository(events);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _coach),
        prefs: FakeLocalPrefs()..pushPrePromptShown = true,
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach', role: role)],
        eventRepo: events,
        rsvpRepo: rsvps,
        playerRepo:
            FakePlayerRepository([
                const Player(
                  id: PlayerId('p1'),
                  groupId: _a,
                  displayName: 'Mateo Diaz',
                ),
              ])
              ..links.add(
                const GuardianLink(
                  playerId: PlayerId('p1'),
                  groupId: _a,
                  uid: UserId('coach'),
                ),
              ),
        notifications: notifications,
        size: const Size(400, 1000),
      );
      await goTo(tester, path);
      return rsvps;
    }

    Finder answer(String label) => find.descendant(
      of: find.byType(NextUpStrip),
      matching: find.text(label),
    );

    testWidgets("answering from the chat's Next up lowers the bell, and "
        "leaves who can't go", (tester) async {
      final notifications = aboutEvents();
      final rsvps = await openEvents(tester, notifications);
      expect(badge('4'), findsOneWidget);
      await tester.tap(answer('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      expect(unread(notifications), ['new', 'cantGo']);
      expect(badge('2'), findsOneWidget);
    });

    testWidgets('a refused answer clears nothing', (tester) async {
      final notifications = aboutEvents();
      final rsvps = await openEvents(tester, notifications);
      rsvps.refuse = true;
      await tester.tap(answer('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps, isEmpty);
      expect(notifications.cleared, isEmpty);
      expect(badge('4'), findsOneWidget);
    });

    testWidgets("a bell that can't be read never gets in the way of the "
        'answer', (tester) async {
      final notifications = aboutEvents()..failLoadUnread = true;
      final rsvps = await openEvents(tester, notifications);
      await tester.tap(answer('Going'));
      await tester.pumpAndSettle();
      expect(rsvps.rsvps.single.status, RsvpStatus.going);
      expect(find.byType(SnackBar), findsNothing);
      expect(badge('4'), findsOneWidget);
    });

    testWidgets("opening an event clears all of it, and no other event's", (
      tester,
    ) async {
      final notifications = aboutEvents();
      await openEvents(tester, notifications, path: '/g/a/schedule/e/e1');
      expect(unread(notifications), ['new']);
      await goTo(tester, '/g/a/schedule');
      expect(badge('1'), findsOneWidget);
    });

    testWidgets("an event that isn't there clears nothing", (tester) async {
      final notifications = FakeNotificationRepository([
        _item('gone', NotifyKind.eventChanged, 'event', 'gone'),
      ]);
      await openEvents(tester, notifications, path: '/g/a/schedule/e/gone');
      expect(unread(notifications), ['gone']);
    });

    testWidgets("an event's edit says whose it is, so they aren't told of "
        'it', (tester) async {
      final rsvps = await openEvents(
        tester,
        FakeNotificationRepository(),
        role: MemberRole.admin,
        path: '/g/a/schedule/e/e1/edit',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Field 3'), 'Gym');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(rsvps.events.calls.last, 'update e1');
      expect(rsvps.events.lastEditBy, const UserId('coach'));
    });

    group('requests to join (PLAYER-4)', () {
      final requests = [
        for (final uid in ['pat', 'kim'])
          GuardianRequest(
            playerId: const PlayerId('emma'),
            groupId: _a,
            uid: UserId(uid),
            status: GuardianRequestStatus.pending,
            createdAt: DateTime.utc(2026, 12, uid == 'pat' ? 1 : 2),
          ),
      ];

      Future<(FakeNotificationRepository, FakePlayerRepository)> open(
        WidgetTester tester,
      ) async {
        final notifications = FakeNotificationRepository([
          for (final uid in ['pat', 'kim'])
            _item(
              uid,
              NotifyKind.guardianRequest,
              'player',
              'emma',
              actor: uid,
            ),
        ]);
        final players = FakePlayerRepository([
          const Player(
            id: PlayerId('emma'),
            groupId: _a,
            displayName: 'Emma Rodriguez',
          ),
        ])..requests.addAll(requests);
        await pumpApp(
          tester,
          auth: FakeAuthRepository(user: _coach),
          prefs: FakeLocalPrefs()..pushPrePromptShown = true,
          groups: {'a': testGroup('a', 'Thunder')},
          memberships: [
            testMembership('a', 'coach', role: MemberRole.owner),
            testMembership('a', 'pat', name: 'Pat Lee'),
            testMembership('a', 'kim', name: 'Kim Cole'),
          ],
          playerRepo: players,
          notifications: notifications,
        );
        await goTo(tester, '/g/a/team');
        return (notifications, players);
      }

      Finder patsRow(Finder matching) => find.descendant(
        of: find.ancestor(
          of: find.textContaining('Pat Lee', findRichText: true),
          matching: find.byType(RequestTile),
        ),
        matching: matching,
      );

      for (final (word, button) in [
        ('approving', find.widgetWithText(FilledButton, 'Approve')),
        ('declining', find.widgetWithText(OutlinedButton, 'Decline')),
      ]) {
        testWidgets("$word one clears that person's alone", (tester) async {
          final (notifications, _) = await open(tester);
          expect(badge('2'), findsOneWidget);
          await tester.tap(patsRow(button));
          await tester.pumpAndSettle();
          expect(unread(notifications), ['kim']);
          expect(badge('1'), findsOneWidget);
        });
      }

      testWidgets('opening one to review it clears it too', (tester) async {
        final (notifications, _) = await open(tester);
        await tester.tap(
          find.textContaining('Pat Lee', findRichText: true).first,
        );
        await tester.pumpAndSettle();
        expect(find.byType(RequestSheet), findsOneWidget);
        expect(unread(notifications), ['kim']);
      });
    });

    group('in the chat', () {
      Message message(
        String id, {
        MessageType type = MessageType.text,
        Duration age = const Duration(minutes: 5),
      }) => Message(
        id: id,
        groupId: _a,
        authorId: 'sam',
        authorName: 'Sam Rivera',
        type: type,
        text: type == MessageType.poll ? 'Saturday or Sunday?' : id,
        pollId: type == MessageType.poll ? id : null,
        createdAt: DateTime.now().subtract(age),
      );

      Poll poll({DateTime? closedAt}) => Poll(
        id: const PollId('p1'),
        groupId: _a,
        createdBy: 'sam',
        question: 'Saturday or Sunday?',
        options: const [
          PollOption(id: '0', text: 'Saturday'),
          PollOption(id: '1', text: 'Sunday'),
        ],
        closedAt: closedAt,
      );

      Future<void> openChat(
        WidgetTester tester,
        FakeNotificationRepository notifications, {
        required List<Message> messages,
        Poll? withPoll,
        DateTime? readAt,
        Group? team,
        String path = '/g/a/chat',
      }) async {
        final polls = FakePollRepository();
        if (withPoll != null) polls.put(withPoll);
        await pumpApp(
          tester,
          auth: FakeAuthRepository(user: _coach),
          prefs: FakeLocalPrefs()..pushPrePromptShown = true,
          groups: {'a': team ?? testGroup('a', 'Thunder')},
          memberships: [
            testMembership('a', 'coach').copyWith(lastReadAt: readAt),
            testMembership('a', 'sam', name: 'Sam Rivera'),
          ],
          messageRepo: FakeMessageRepository(messages),
          pollRepo: polls,
          notifications: notifications,
        );
        await goTo(tester, path);
      }

      testWidgets('reading a reply, a mention, an announcement, and a new '
          'poll clears them', (tester) async {
        final notifications = FakeNotificationRepository([
          _item('closed', NotifyKind.pollClosed, 'message', 'p1'),
          _item('event', NotifyKind.eventCreated, 'event', 'e9'),
          _item('elsewhere', NotifyKind.reply, 'message', 'm9', team: 'b'),
          for (final (i, kind) in [
            NotifyKind.reply,
            NotifyKind.mention,
            NotifyKind.announcement,
            NotifyKind.pollCreated,
          ].indexed)
            // Written just after its message, as the server does.
            _item(
              kind.name,
              kind,
              'message',
              'm$i',
              age: const Duration(minutes: 1),
            ),
        ]);
        await openChat(
          tester,
          notifications,
          messages: [for (var i = 0; i < 4; i++) message('m$i')],
        );
        expect(unread(notifications), ['closed', 'event', 'elsewhere']);
        expect(badge('2'), findsOneWidget);
      });

      testWidgets('what I read before the bell cleared itself goes when the '
          'chat opens again', (tester) async {
        final notifications = FakeNotificationRepository([
          _item('reply', NotifyKind.reply, 'message', 'm0'),
        ]);
        await openChat(
          tester,
          notifications,
          messages: [message('m0')],
          readAt: DateTime.now(),
        );
        expect(unread(notifications), isEmpty);
      });

      testWidgets("a direct conversation, which the bell doesn't list, reads "
          'nothing from it', (tester) async {
        final notifications = FakeNotificationRepository();
        await openChat(
          tester,
          notifications,
          messages: [message('m0')],
          team: testGroup('a', '').copyWith(kind: GroupKind.direct),
          path: '/messages/a',
        );
        expect(find.text('m0'), findsOneWidget);
        expect(notifications.unreadReads, isNot(contains('message')));
      });

      testWidgets('voting clears that the poll was posted and changed', (
        tester,
      ) async {
        final notifications = FakeNotificationRepository([
          _item('replaced', NotifyKind.pollVoteReplaced, 'message', 'p1'),
          _item('other', NotifyKind.pollVoteReplaced, 'message', 'p2'),
        ]);
        await openChat(
          tester,
          notifications,
          messages: [message('p1', type: MessageType.poll)],
          withPoll: poll(),
        );
        // Reading past the poll doesn't show whose vote replaced mine.
        expect(unread(notifications), ['replaced', 'other']);
        await tester.tap(find.text('Sunday'));
        await tester.pumpAndSettle();
        expect(unread(notifications), ['other']);
      });

      testWidgets("opening a closed poll's votes clears that it closed", (
        tester,
      ) async {
        final notifications = FakeNotificationRepository([
          _item('closed', NotifyKind.pollClosed, 'message', 'p1'),
        ]);
        await openChat(
          tester,
          notifications,
          messages: [message('p1', type: MessageType.poll)],
          withPoll: poll(closedAt: DateTime.now()),
        );
        expect(unread(notifications), ['closed']);
        await tester.tap(find.text('See votes'));
        await tester.pumpAndSettle();
        expect(unread(notifications), isEmpty);
      });
    });

    group('opening', () {
      Future<void> open(
        WidgetTester tester,
        FakeNotificationRepository notifications,
        String path, {
        AuthUser user = _coach,
        FakeDocumentRepository? documents,
        FakeSafetyRepository? safety,
        FakeAdminRepository? admin,
        FakePlayerRepository? players,
        FakeLinkOpener? links,
      }) async {
        await pumpApp(
          tester,
          auth: FakeAuthRepository(user: user),
          prefs: FakeLocalPrefs()..pushPrePromptShown = true,
          groups: {
            'a': testGroup('a', 'Thunder'),
            'b': testGroup('b', 'Lightning'),
          },
          memberships: [
            testMembership('a', user.uid, role: MemberRole.owner),
            testMembership('b', user.uid),
          ],
          documentRepo: documents,
          safety: safety,
          admin: admin,
          playerRepo: players,
          linkOpener: links,
          notifications: notifications,
        );
        await goTo(tester, path);
      }

      Document document(String id, {String? url}) => Document(
        id: DocumentId(id),
        groupId: _a,
        kind: url == null ? DocumentKind.file : DocumentKind.link,
        name: url == null ? 'Snack list' : 'Bracket',
        url: url,
        path: url == null ? 'groups/a/documents/$id/snacks.docx' : null,
        contentType: url == null ? 'application/msword' : null,
        size: 1000,
        uploadedBy: 'sam',
        uploaderName: 'Sam Rivera',
        createdAt: DateTime.now(),
      );

      testWidgets("a document's page, or a link in the browser", (
        tester,
      ) async {
        final notifications = FakeNotificationRepository([
          _item('file', NotifyKind.documentAdded, 'document', 'd1'),
          _item('link', NotifyKind.documentAdded, 'document', 'd2'),
        ]);
        final links = FakeLinkOpener();
        await open(
          tester,
          notifications,
          '/g/a/documents/d/d1',
          documents: FakeDocumentRepository([
            document('d1'),
            document('d2', url: 'https://example.com/bracket'),
          ]),
          links: links,
        );
        expect(unread(notifications), ['link']);
        await goTo(tester, '/g/a/documents');
        await tester.tap(find.text('Bracket'));
        await tester.pumpAndSettle();
        expect(links.opened, hasLength(1));
        expect(unread(notifications), isEmpty);
      });

      testWidgets("a team's Reports and Media, for its admins, each only its "
          'own', (tester) async {
        final notifications = FakeNotificationRepository([
          _item('report', NotifyKind.contentReported, 'report', 'r1'),
          _item('gone', NotifyKind.contentReported, 'report', 'r0'),
          _item('storage', NotifyKind.storageWarning, 'group', 'a'),
          _item('b', NotifyKind.contentReported, 'report', 'r2', team: 'b'),
        ]);
        final safety = FakeSafetyRepository()
          ..open.add(
            const Report(
              id: 'r1',
              groupId: _a,
              targetType: ReportTargetType.user,
              targetId: 'pat',
              reason: ReportReason.spam,
              subjectId: 'pat',
              subjectName: 'Pat Lee',
            ),
          );
        await open(tester, notifications, '/g/a/reports', safety: safety);
        expect(unread(notifications), ['storage', 'b']);
        await goTo(tester, '/g/a/media');
        expect(unread(notifications), ['b']);
      });

      testWidgets('the team I was added to, not another', (tester) async {
        final notifications = FakeNotificationRepository([
          _item('a', NotifyKind.addedToTeam, 'group', 'a'),
          _item('b', NotifyKind.addedToTeam, 'group', 'b', team: 'b'),
        ]);
        await open(tester, notifications, '/g/a/schedule');
        expect(unread(notifications), ['b']);
        // The shell stays as the team changes under it.
        await goTo(tester, '/g/b/schedule');
        expect(unread(notifications), isEmpty);
      });

      testWidgets("the player I'm now linked to", (tester) async {
        final notifications = FakeNotificationRepository([
          _item('ok', NotifyKind.guardianApproved, 'player', 'emma'),
          _item('ask', NotifyKind.guardianRequest, 'player', 'emma'),
        ]);
        await open(
          tester,
          notifications,
          '/g/a/team/players/emma',
          players: FakePlayerRepository([
            const Player(
              id: PlayerId('emma'),
              groupId: _a,
              displayName: 'Emma Rodriguez',
            ),
          ]),
        );
        expect(unread(notifications), ['ask']);
      });

      group('on the Schedule, where that notice leads (#227)', () {
        FakeNotificationRepository approved() => FakeNotificationRepository([
          _item('emma', NotifyKind.guardianApproved, 'player', 'emma'),
          _item('leo', NotifyKind.guardianApproved, 'player', 'leo'),
          _item('ask', NotifyKind.guardianRequest, 'player', 'emma'),
          _item('new', NotifyKind.eventCreated, 'event', 'e1'),
          _item(
            'other',
            NotifyKind.guardianApproved,
            'player',
            'max',
            team: 'b',
          ),
        ]);

        testWidgets("every player of the team's I'm linked to now, and "
            'nothing else', (tester) async {
          final notifications = approved();
          await open(tester, notifications, '/g/a/schedule');
          expect(unread(notifications), ['ask', 'new', 'other']);
          // The tab is the same page for the next team.
          await goTo(tester, '/g/b/schedule');
          expect(unread(notifications), ['ask', 'new']);
        });

        testWidgets('each time the tab is the one showing, not while it '
            'waits behind another', (tester) async {
          final notifications = FakeNotificationRepository([
            _item('new', NotifyKind.eventCreated, 'event', 'e1'),
          ]);
          await open(tester, notifications, '/g/a/schedule');
          await goTo(tester, '/g/a/documents');
          notifications.items.add(
            _item('emma', NotifyKind.guardianApproved, 'player', 'emma'),
          );
          await tester.pumpAndSettle();
          expect(unread(notifications), ['new', 'emma']);
          await goTo(tester, '/g/a/schedule');
          expect(unread(notifications), ['new']);
        });

        testWidgets('reads nothing while the bell has nothing', (tester) async {
          final notifications = FakeNotificationRepository();
          await open(tester, notifications, '/g/a/chat');
          notifications.unreadReads.clear();
          await goTo(tester, '/g/a/schedule');
          expect(notifications.unreadReads, isEmpty);
        });

        testWidgets('tapped in the bell, it opens there and is read', (
          tester,
        ) async {
          final notifications = FakeNotificationRepository([
            _item(
              "You're now Emma's guardian",
              NotifyKind.guardianApproved,
              'player',
              'emma',
            ).copyWith(route: '/g/a/schedule'),
          ]);
          await open(tester, notifications, '/g/a/activity');
          await tester.tap(find.text("You're now Emma's guardian"));
          await tester.pumpAndSettle();
          expect(
            GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri
                .toString(),
            '/g/a/schedule',
          );
          expect(unread(notifications), isEmpty);
          expect(notifications.markedRead, hasLength(1));
        });
      });

      testWidgets('Email problems, for a super admin', (tester) async {
        final notifications = FakeNotificationRepository([
          _item('f1', NotifyKind.emailFailed, 'emailFailure', 'f1', team: ''),
          _item('f2', NotifyKind.emailFailed, 'emailFailure', 'f2', team: ''),
        ]);
        await open(
          tester,
          notifications,
          '/admin/email-problems',
          user: _coach.copyWith(isSuperAdmin: true),
          admin: FakeAdminRepository(
            emailProblems: [
              const EmailFailure(
                id: 'f1',
                kind: EmailFailureKind.setup,
                to: 'pat@example.com',
                plain: "The day's email limit was reached.",
                code: '429',
              ),
            ],
          ),
        );
        expect(unread(notifications), isEmpty);
      });
    });
  });
}
