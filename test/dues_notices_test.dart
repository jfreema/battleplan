// Telling families what they owe (#231, SPEC DUES-7; the owner,
// 2026-12-25: "also do F4."), the app's part: Remind on a due says how many
// families it will tell, and tells only the ones who still owe, once a day;
// who has nobody on the app; New due says people will hear; the Dues switch;
// and opening Dues clears the bell. Who is told, and when, is the server's
// (functions/test/emulator/due_notices.test.ts).
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/dues/domain/due_reach.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/notifications/domain/bell_target.dart';
import 'package:battleplan/features/notifications/domain/notification_item.dart';
import 'package:battleplan/features/notifications/presentation/notification_labels.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _a = GroupId('a');
const _coach = UserId('coach');

Player _player(String id, String name) =>
    Player(id: PlayerId(id), groupId: _a, displayName: name);

GuardianLink _link(String uid, String player, {bool self = false}) =>
    GuardianLink(
      playerId: PlayerId(player),
      groupId: _a,
      uid: UserId(uid),
      relation: self ? PlayerRelation.self : PlayerRelation.guardian,
    );

DueCharge _share(
  String id,
  String name, {
  DueStatus status = DueStatus.owed,
  ParticipantType type = ParticipantType.player,
}) => DueCharge(
  id: 'd0_$id',
  groupId: _a,
  dueId: 'd0',
  title: 'Fall league fee',
  amountCents: 6000,
  dueOn: '2027-01-01',
  participantType: type,
  participantId: id,
  participantName: name,
  status: status,
);

void main() {
  group('who Remind reaches', () {
    final players = [
      for (final (id, name) in [
        ('luke', 'Luke Ray'),
        ('emma', 'Emma Ray'),
        ('noah', 'Noah Fox'),
        ('ava', 'Ava Cole'),
      ])
        _player(id, name),
    ];
    final roster = [
      for (final uid in ['coach', 'dana', 'mia', 'lukeself'])
        testMembership('a', uid),
      testMembership('a', 'invited').copyWith(pending: true),
    ];
    DueReach reach(List<DueCharge> charges, List<GuardianLink> links) =>
        dueReach(
          charges: charges,
          roster: roster,
          players: players,
          links: links,
          me: _coach,
        );

    test('only shares with something left, brothers and sisters once', () {
      final links = [
        _link('dana', 'luke'),
        _link('mia', 'luke'),
        _link('dana', 'emma'),
        _link('lukeself', 'luke', self: true),
      ];
      final both = [_share('luke', 'Luke #7'), _share('emma', 'Emma #9')];
      final r = reach(both, links);
      expect((r.families, r.areFamilies), (1, true));
      expect(r.nobody, isEmpty);
      // Not one family: nobody is a guardian of both.
      expect(
        reach(both, [_link('dana', 'luke'), _link('mia', 'emma')]).families,
        2,
      );
      // A third share joins the two that had nobody in common.
      expect(
        reach(
          [...both, _share('ava', 'Ava')],
          [
            _link('dana', 'luke'),
            _link('mia', 'emma'),
            _link('dana', 'ava'),
            _link('mia', 'ava'),
          ],
        ).families,
        1,
      );
      expect(
        reach([
          _share('luke', 'Luke #7', status: DueStatus.paid),
          _share('emma', 'Emma #9', status: DueStatus.waived),
        ], links).families,
        0,
      );
    });

    test('names the players with nobody who has joined, still on the team', () {
      final r = reach(
        [
          _share('noah', 'Noah #3'),
          _share('luke', 'Luke #7'),
          _share('ava', 'Ava'),
          _share('emma', 'Emma', status: DueStatus.paid),
          _share('left', 'Zed #1'),
        ],
        [_link('invited', 'noah'), _link('dana', 'luke'), _link('gone', 'ava')],
      );
      expect(r.families, 1);
      expect(r.nobody, ['Ava', 'Noah']);
    });

    test("my own player isn't one to remind, and isn't said to have nobody; "
        'their other parent is', () {
      final mine = [_share('luke', 'Luke #7')];
      final r = reach(mine, [_link('coach', 'luke')]);
      expect(r.families, 0);
      expect(r.nobody, isEmpty);
      expect(
        reach(mine, [_link('coach', 'luke'), _link('mia', 'luke')]).families,
        1,
      );
    });

    test(
      "players with their own phones, and a group's members, are people",
      () {
        final r = reach(
          [_share('luke', 'Luke #7')],
          [_link('lukeself', 'luke', self: true)],
        );
        expect((r.families, r.areFamilies), (1, false));
        DueCharge member(String uid) =>
            _share(uid, uid, type: ParticipantType.member);
        final g = reach([
          member('dana'),
          member('mia'),
          member('coach'),
          member('left'),
        ], const []);
        expect((g.families, g.areFamilies), (2, false));
        expect(g.nobody, isEmpty);
      },
    );
  });

  group('on a due', () {
    const due = Due(
      id: 'd0',
      groupId: _a,
      title: 'Fall league fee',
      amountCents: 6000,
      dueOn: '2027-01-01',
    );

    /// Thunder's due, as [uid] sees it: Luke and Noah owe it and Emma has
    /// paid; Dana is Luke's mom, Mia Emma's, and Noah has nobody.
    Future<void> open(
      WidgetTester tester,
      FakeDuesRepository dues, {
      String path = '/g/a/dues/manage/d0',
      Group? team,
      MemberRole role = MemberRole.owner,
      List<GuardianLink>? links,
      List<Membership> more = const [],
      DateTime? now,
      FakeNotificationRepository? notifications,
    }) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(
          user: const AuthUser(
            uid: 'coach',
            email: 'coach@example.com',
            emailVerified: true,
          ),
        ),
        groups: {'a': team ?? testGroup('a', 'Thunder')},
        memberships: [
          testMembership('a', 'coach', role: role),
          testMembership('a', 'dana'),
          testMembership('a', 'mia'),
          ...more,
        ],
        playerRepo: FakePlayerRepository(
          [
            _player('luke', 'Luke Ray'),
            _player('emma', 'Emma Cole'),
            _player('noah', 'Noah Fox'),
            for (final n in ['Ava', 'Ben', 'Cal', 'Dee'])
              _player(n.toLowerCase(), n),
          ],
        )..links.addAll(links ?? [_link('dana', 'luke'), _link('mia', 'emma')]),
        duesRepo: dues,
        notifications: notifications,
        overrides: [
          // Noon in Chicago, the team's zone.
          clockProvider.overrideWithValue(
            () => now ?? DateTime.utc(2026, 11, 10, 18),
          ),
        ],
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
      await tester.pumpAndSettle();
    }

    FakeDuesRepository leagueFee() => FakeDuesRepository()
      ..dues.add(due)
      ..charges.addAll([
        _share('luke', 'Luke #7'),
        _share('emma', 'Emma #9', status: DueStatus.paid),
        _share('noah', 'Noah #3'),
      ]);
    Finder button(String label) => find.widgetWithText(FilledButton, label);
    bool enabled(WidgetTester tester, String label) =>
        tester.widget<FilledButton>(button(label)).enabled;

    testWidgets('one tap reminds the families who still owe, once a day, and '
        'says who has nobody', (tester) async {
      final dues = leagueFee();
      await open(tester, dues);
      expect(enabled(tester, 'Remind 1 family'), isTrue);
      expect(
        find.descendant(
          of: button('Remind 1 family'),
          matching: find.byIcon(AppIcons.notifications),
        ),
        findsOneWidget,
      );
      expect(find.text('Nobody is on the app for Noah yet.'), findsOneWidget);
      // Under what's left, over how to record a payment.
      double top(Finder f) => tester.getTopLeft(f).dy;
      expect(
        top(button('Remind 1 family')),
        greaterThan(top(find.textContaining('1 of 3 paid'))),
      );
      expect(
        top(button('Remind 1 family')),
        lessThan(top(find.textContaining('Tap someone to record'))),
      );
      await tester.tap(button('Remind 1 family'));
      await tester.pumpAndSettle();
      expect(dues.calls, ['remind d0']);
      expect(find.text('Reminder sent.'), findsOneWidget);
      expect(enabled(tester, 'Reminded today'), isFalse);
      await tester.tap(button('Reminded today'), warnIfMissed: false);
      expect(dues.calls, hasLength(1));
    });

    testWidgets("today is the team's day, not this phone's", (tester) async {
      final dues = leagueFee();
      dues.dues[0] = due.copyWith(remindedOn: '2026-11-10');
      // 1 AM on the 11th in London, still the 10th for the team.
      await open(tester, dues, now: DateTime.utc(2026, 11, 11, 1));
      expect(enabled(tester, 'Reminded today'), isFalse);
    });

    testWidgets('and the next day it is there again', (tester) async {
      final dues = leagueFee();
      dues.dues[0] = due.copyWith(remindedOn: '2026-11-09');
      await open(tester, dues);
      expect(enabled(tester, 'Remind 1 family'), isTrue);
    });

    testWidgets('it waits while it sends, and says when it could not, or when '
        'another admin just did', (tester) async {
      final dues = leagueFee()..failWrites = const Offline();
      await open(tester, dues);
      await tester.tap(button('Remind 1 family'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          "Couldn't send the reminder. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      expect(enabled(tester, 'Remind 1 family'), isTrue);
      dues.failWrites = const InvalidInput('already-reminded');
      await tester.tap(button('Remind 1 family'));
      await tester.pumpAndSettle();
      expect(find.text('Reminded today'), findsOneWidget);
      dues
        ..failWrites = null
        ..reminds = 0;
      await tester.tap(button('Remind 1 family'));
      await tester.pumpAndSettle();
      expect(find.text('Nobody who still owes is on the app.'), findsOneWidget);
    });

    testWidgets('with everyone paid there is nothing to remind', (
      tester,
    ) async {
      final dues = FakeDuesRepository()
        ..dues.add(due)
        ..charges.addAll([
          _share('luke', 'Luke #7', status: DueStatus.paid),
          _share('noah', 'Noah #3', status: DueStatus.waived),
        ]);
      await open(tester, dues);
      expect(find.textContaining('Remind'), findsNothing);
      expect(find.textContaining('Nobody is on the app'), findsNothing);
    });

    testWidgets('a long list of names is shortened', (tester) async {
      final dues = FakeDuesRepository()
        ..dues.add(due)
        ..charges.addAll([
          for (final n in ['Ava', 'Ben', 'Cal', 'Dee', 'Noah'])
            _share(n.toLowerCase(), n),
        ]);
      await open(tester, dues);
      expect(
        find.text('Nobody is on the app for Ava, Ben, Cal, and 2 more yet.'),
        findsOneWidget,
      );
      expect(find.byIcon(AppIcons.notifications), findsNothing);
    });

    testWidgets("nothing of it on an archived team, or until it's known who "
        'would be told', (tester) async {
      await open(
        tester,
        leagueFee(),
        team: testGroup('a', 'Thunder').copyWith(archivedAt: DateTime(2026, 6)),
      );
      expect(find.text('Luke #7'), findsOneWidget);
      expect(find.textContaining('Remind'), findsNothing);
      expect(find.textContaining('Nobody is on the app'), findsNothing);
    });

    testWidgets('in a basic group it is people', (tester) async {
      final dues = FakeDuesRepository()
        ..dues.add(due)
        ..charges.addAll([
          for (final uid in ['coach', 'dana', 'mia'])
            _share(uid, uid, type: ParticipantType.member),
        ]);
      await open(
        tester,
        dues,
        team: testGroup('a', 'Book club').copyWith(kind: GroupKind.group),
      );
      expect(enabled(tester, 'Remind 2 people'), isTrue);
    });

    testWidgets('New due says who will hear, without the amount', (
      tester,
    ) async {
      await open(tester, FakeDuesRepository(), path: '/g/a/dues/manage/new');
      final line = find.text(
        "Each family gets a notification when you save. It doesn't say the "
        'amount.',
      );
      await tester.dragUntilVisible(
        line,
        find.byType(ListView).last,
        const Offset(0, -200),
      );
      expect(line, findsOneWidget);
    });

    testWidgets('an edit, which tells nobody, says nothing of it', (
      tester,
    ) async {
      await open(tester, leagueFee(), path: '/g/a/dues/manage/d0/edit');
      expect(find.text('Save'), findsOneWidget);
      expect(find.textContaining('gets a notification'), findsNothing);
    });

    group('the bell', () {
      NotificationItem item(String id, {String team = 'a'}) => NotificationItem(
        id: id,
        groupId: GroupId(team),
        kind: NotifyKind.due,
        title: 'Thunder',
        body: 'New due for Luke: Fall league fee, due Jan 1. Tap to see it.',
        route: '/g/$team/dues',
        targetType: 'due',
        targetId: id,
        createdAt: DateTime.utc(2026, 11, 10),
      );
      List<String> unread(FakeNotificationRepository n) => [
        for (final i in n.items)
          if (!i.read) i.id,
      ];

      test('Dues covers every due of its team, and nothing else', () {
        const target = BellTarget.dues(_a);
        expect(target.covers(item('d0')), isTrue);
        expect(target.covers(item('d1')), isTrue);
        expect(target.covers(item('d0', team: 'b')), isFalse);
        expect(
          target.covers(item('d0').copyWith(targetType: 'event')),
          isFalse,
        );
        expect(target, isNot(const BellTarget.reports(_a)));
      });

      for (final role in [MemberRole.member, MemberRole.owner]) {
        testWidgets("opening Dues as ${role.value} clears the team's, however "
            'I got there', (tester) async {
          final bell = FakeNotificationRepository([
            item('d0'),
            item('d1'),
            item('x', team: 'b'),
          ]);
          await open(
            tester,
            leagueFee(),
            path: '/g/a/chat',
            role: role,
            links: [_link('coach', 'luke')],
            notifications: bell,
          );
          expect(unread(bell), ['d0', 'd1', 'x']);
          GoRouter.of(tester.element(find.byType(Scaffold).first))
              .go('/g/a/dues');
          await tester.pumpAndSettle();
          expect(unread(bell), ['x']);
        });
      }

      testWidgets("dues that couldn't load leave it", (tester) async {
        final bell = FakeNotificationRepository([item('d0')]);
        await open(
          tester,
          FakeDuesRepository()..failReads = true,
          path: '/g/a/dues',
          notifications: bell,
        );
        expect(unread(bell), ['d0']);
      });
    });
  });

  test('Dues has a switch of its own for everyone, a label, and an icon', () {
    final l10n = AppLocalizationsEn();
    expect(shownNotificationPrefs.last, NotificationPref.dues);
    expect(notificationPrefLabel(l10n, NotificationPref.dues), 'Dues');
    expect(notificationIcon(NotifyKind.due), AppIcons.payments);
    // Important only lets it through, and says so.
    expect(notifyKindInfo[NotifyKind.due]!.important, isTrue);
    expect(
      notificationLevelHelp(l10n, NotificationLevel.important),
      contains('dues'),
    );
    // On a team that says Fees (#241), and for someone on one of each.
    String label(String word) =>
        notificationPrefLabel(l10n, NotificationPref.dues, duesWord: word);
    expect(label('fees'), 'Fees');
    expect(label('both'), 'Dues and fees');
    expect(
      notificationLevelHelp(
        l10n,
        NotificationLevel.important,
        duesWord: 'fees',
      ),
      'Replies to you, event changes, reminders, fees, and admin alerts.',
    );
  });

  testWidgets('the Dues switch turns the pushes off', (tester) async {
    final users = FakeUserRepository();
    await pumpApp(
      tester,
      auth: FakeAuthRepository(
        user: const AuthUser(uid: 'sam', emailVerified: true),
      ),
      groups: {'a': testGroup('a', 'Thunder')},
      memberships: [testMembership('a', 'sam')],
      users: users,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go('/settings/notifications');
    await tester.pumpAndSettle();
    final dues = find.widgetWithText(SwitchListTile, 'Dues');
    await tester.ensureVisible(dues);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(dues).value, isTrue);
    await tester.tap(dues);
    await tester.pumpAndSettle();
    expect(users.notificationPrefs, {NotificationPref.dues: false});
  });
}
