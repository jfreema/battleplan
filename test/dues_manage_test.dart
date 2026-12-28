// Manage dues, Dues as everyone has it, and See as a family (#237, DUES-8;
// the owner, 2026-12-28: "list of dues should be ordered first to last, in
// that the one due the soonest should be on top when you go the dues listing.
// Also i need a way to test what the dues look like as a user without having
// to switch users. right now i see all the dues. Maybe the dues panel that i
// use now should be in the team settings page?").
import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/back_chevron.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/dues/application/providers.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/dues/domain/due_viewers.dart';
import 'package:battleplan/features/dues/dues.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/notifications/domain/notification_item.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _g = GroupId('a');

Player _player(String id, String name, String number) => Player(
  id: PlayerId(id),
  groupId: _g,
  displayName: name,
  jerseyNumber: number,
);

GuardianLink _link(String uid, String player) =>
    GuardianLink(playerId: PlayerId(player), groupId: _g, uid: UserId(uid));

Due _due(String id, String title, String? on) =>
    Due(id: id, groupId: _g, title: title, amountCents: 4500, dueOn: on);

DueCharge _share(
  Due due,
  String id,
  String name, {
  DueStatus status = DueStatus.owed,
  ParticipantType type = ParticipantType.player,
}) => DueCharge(
  id: '${due.id}_$id',
  groupId: _g,
  dueId: due.id,
  title: due.title,
  amountCents: due.amountCents,
  dueOn: due.dueOn,
  participantType: type,
  participantId: id,
  participantName: name,
  status: status,
);

void main() {
  // Pat owns Thunder and is here for Noah; Dana, a member, has Emma and Luke;
  // Una has nobody; Liam's family isn't on the app, and Ava's mom, Nia, is
  // invited and hasn't signed in.
  List<Membership> people() => [
    testMembership('a', 'pat', role: MemberRole.owner, name: 'Pat Owner'),
    testMembership('a', 'dana', name: 'Dana Cole'),
    testMembership('a', 'una', name: 'Una Park'),
    testMembership('a', 'nia', name: 'Nia Lee').copyWith(pending: true),
  ];
  final roster = [
    _player('noah', 'Noah Owner', '4'),
    _player('emma', 'Emma Cole', '7'),
    _player('luke', 'Luke Cole', '8'),
    _player('liam', 'Liam Park', '9'),
    _player('ava', 'Ava Lee', '12'),
  ];
  final links = [
    _link('pat', 'noah'),
    _link('dana', 'emma'),
    _link('dana', 'luke'),
    _link('nia', 'ava'),
  ];

  final uniforms = _due('d0', 'Uniform fee', '2027-02-01');
  final league = _due('d1', 'League fee', '2027-01-05');
  final snacks = _due('d2', 'Snacks', null);
  final photos = _due('d3', 'Photos', '2026-11-01');
  final fall = _due('d4', 'Fall fee', '2026-12-01');

  /// Every due, added in that order: Photos is paid by everyone on it, and
  /// Fall fee is past its date and still owed.
  FakeDuesRepository fiveDues() => FakeDuesRepository()
    ..payments = const DuesPayments(venmo: '@thunder')
    ..dues.addAll([uniforms, league, snacks, photos, fall])
    ..charges.addAll([
      _share(uniforms, 'emma', 'Emma #7'),
      _share(uniforms, 'liam', 'Liam #9'),
      _share(uniforms, 'noah', 'Noah #4'),
      _share(league, 'luke', 'Luke #8'),
      _share(snacks, 'emma', 'Emma #7'),
      _share(photos, 'emma', 'Emma #7', status: DueStatus.paid),
      _share(photos, 'liam', 'Liam #9', status: DueStatus.waived),
      _share(fall, 'liam', 'Liam #9'),
    ]);

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  String path(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri.path;

  Future<void> pumpAs(
    WidgetTester tester,
    String uid, {
    required FakeDuesRepository dues,
    Group? team,
    List<Membership>? members,
    bool superAdmin = false,
    FakeNotificationRepository? notifications,
    List<Override> overrides = const [],
  }) => pumpApp(
    tester,
    auth: FakeAuthRepository(
      user: AuthUser(
        uid: uid,
        email: '$uid@example.com',
        emailVerified: true,
        isSuperAdmin: superAdmin,
      ),
    ),
    groups: {'a': team ?? testGroup('a', 'Thunder')},
    memberships: members ?? people(),
    playerRepo: FakePlayerRepository(roster)..links.addAll(links),
    duesRepo: dues,
    notifications: notifications,
    size: const Size(500, 2000),
    overrides: overrides,
  );

  /// The dues or shares named, from the top of the screen down.
  List<String> topDown(WidgetTester tester, List<String> titles) =>
      [...titles]..sort(
        (a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy),
      );

  group('the order dues are listed in', () {
    test('what is still owed first, the earliest date on top, then no date, '
        'then what is settled', () {
      final repo = fiveDues();
      List<DueCharge>? shares(Due d) => [
        for (final c in repo.charges)
          if (c.dueId == d.id) c,
      ];
      expect(duesInOrder(repo.dues, shares).map((d) => d.title), [
        'Fall fee',
        'League fee',
        'Uniform fee',
        'Snacks',
        'Photos',
      ]);
      // While the shares load nothing is known to be settled, nor is a due
      // with nobody on it: by date alone.
      for (final none in [null, const <DueCharge>[]]) {
        expect(duesInOrder(repo.dues, (_) => none).first.title, 'Photos');
      }
    });

    test('by title, then ID, on the same day, whatever order they came in', () {
      final same = [
        _due('z', 'banners', '2027-01-05'),
        _due('b', 'Hats', '2027-01-05'),
        _due('a', 'Hats', '2027-01-05'),
        _due('c', 'Art', '2027-01-05'),
      ];
      for (final list in [same, same.reversed.toList()]) {
        expect(duesInOrder(list, (_) => null).map((d) => d.id), [
          'c',
          'z',
          'a',
          'b',
        ]);
      }
    });

    test("a family's shares go the same way: one paid is under one with no "
        'date', () {
      final shares = [
        _share(photos, 'emma', 'Emma #7', status: DueStatus.paid),
        _share(snacks, 'emma', 'Emma #7'),
        _share(uniforms, 'emma', 'Emma #7'),
        _share(fall, 'emma', 'Emma #7'),
      ];
      expect(sharesInOrder(shares).map((c) => c.title), [
        'Fall fee',
        'Uniform fee',
        'Snacks',
        'Photos',
      ]);
    });

    testWidgets('Manage dues lists them so, not newest first', (tester) async {
      await pumpAs(tester, 'pat', dues: fiveDues());
      await go(tester, '/g/a/dues/manage');
      expect(
        topDown(tester, [
          'Uniform fee',
          'League fee',
          'Snacks',
          'Photos',
          'Fall fee',
        ]),
        ['Fall fee', 'League fee', 'Uniform fee', 'Snacks', 'Photos'],
      );
    });

    testWidgets("the list waits for everyone's shares, so a due never moves "
        'as it loads; one that fails does not hold it up', (tester) async {
      final late = StreamController<List<DueCharge>>();
      addTearDown(late.close);
      final repo = fiveDues();
      await pumpAs(
        tester,
        'pat',
        dues: repo,
        overrides: [
          dueChargesProvider(_g, 'd3').overrideWith((ref) => late.stream),
          dueChargesProvider(
            _g,
            'd1',
          ).overrideWith((ref) => Stream.error(Exception('no'))),
        ],
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/a/dues/manage');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SkeletonList), findsOneWidget);
      expect(find.text('Photos'), findsNothing);

      late.add([_share(photos, 'emma', 'Emma #7', status: DueStatus.paid)]);
      await tester.pumpAndSettle();
      expect(find.byType(SkeletonList), findsNothing);
      expect(topDown(tester, ['Photos', 'League fee', 'Snacks']), [
        'League fee',
        'Snacks',
        'Photos',
      ]);
    });

    testWidgets('a new due takes its place by its date', (tester) async {
      final repo = fiveDues();
      await pumpAs(tester, 'pat', dues: repo);
      await go(tester, '/g/a/dues/manage');
      await repo.create(
        _g,
        title: 'Hats',
        amountCents: 1000,
        dueOn: '2027-01-20',
        note: '',
        payers: [(type: ParticipantType.player, id: 'emma', name: 'Emma #7')],
      );
      await tester.pumpAndSettle();
      expect(topDown(tester, ['Hats', 'League fee', 'Uniform fee']), [
        'League fee',
        'Hats',
        'Uniform fee',
      ]);
    });
  });

  group('Dues is the same page for everyone', () {
    testWidgets('an admin sees only what they owe, with Manage dues at the '
        'top', (tester) async {
      await pumpAs(tester, 'pat', dues: fiveDues());
      await go(tester, '/g/a/dues');
      expect(find.text('What you owe'), findsOneWidget);
      expect(find.text(r'$45 owed'), findsOneWidget);
      expect(find.text('Uniform fee'), findsOneWidget);
      // Nobody else's, and nothing of the admins' page.
      for (final gone in [
        'League fee',
        'Who owes what',
        'New due',
        'Edit how to pay',
        'See as a family',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(find.byTooltip('Dues Admins'), findsNothing);
      await tester.tap(find.text('Manage dues'));
      await tester.pumpAndSettle();
      expect(path(tester), '/g/a/dues/manage');
      expect(find.text('Who owes what'), findsOneWidget);
      expect(find.text('Edit how to pay'), findsOneWidget);
      expect(find.byTooltip('Dues Admins'), findsOneWidget);
      // Back goes to Dues, and says so.
      expect(
        find.descendant(
          of: find.byType(BackChevron),
          matching: find.text('Dues'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a member has no way to Manage dues, and its address tells '
        'them whose it is', (tester) async {
      await pumpAs(tester, 'dana', dues: fiveDues());
      await go(tester, '/g/a/dues');
      expect(find.text('Manage dues'), findsNothing);
      for (final page in ['', '/as/player/liam', '/as/member/pat']) {
        await go(tester, '/g/a/dues/manage$page');
        expect(
          find.text('Only admins and Dues Admins see what everyone owes.'),
          findsOneWidget,
          reason: page,
        );
        expect(find.textContaining('Liam'), findsNothing);
        expect(find.text(r'$45 owed'), findsNothing);
      }
    });

    testWidgets("a super admin who isn't on the team isn't asked who they're "
        'here for', (tester) async {
      await pumpAs(tester, 'boss', dues: fiveDues(), superAdmin: true);
      await go(tester, '/g/a/dues');
      expect(find.text('Manage dues'), findsOneWidget);
      expect(find.text('Who are you here for?'), findsNothing);
      await go(tester, '/g/a/dues/manage');
      expect(find.text('Who owes what'), findsOneWidget);
    });

    testWidgets('the old addresses go to the pages where they are now', (
      tester,
    ) async {
      await pumpAs(tester, 'pat', dues: fiveDues());
      for (final page in ['new', 'people', 'admins', 'd0', 'd0/edit']) {
        await go(tester, '/g/a/dues/$page');
        expect(path(tester), '/g/a/dues/manage/$page');
      }
      expect(find.byType(NewDueScreen), findsOneWidget);
    });
  });

  group('Manage dues in Team settings', () {
    testWidgets('is a row for admins, and goes back there', (tester) async {
      await pumpAs(tester, 'pat', dues: fiveDues());
      await go(tester, '/g/a/info');
      expect(find.text('Admin settings'), findsOneWidget);
      await tester.tap(find.text('Manage dues'));
      await tester.pumpAndSettle();
      expect(find.byType(DuesManageScreen), findsOneWidget);
      final back = find.byType(BackChevron);
      expect(
        find.descendant(of: back, matching: find.text('Team settings')),
        findsOneWidget,
      );
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('Just for you'), findsOneWidget);
    });

    testWidgets("is a Dues Admin's only row for admins (DUES-6)", (
      tester,
    ) async {
      final dues = fiveDues()..duesAdmins[_g] = [const UserId('una')];
      await pumpAs(tester, 'una', dues: dues);
      await go(tester, '/g/a/info');
      expect(find.text('For admins'), findsOneWidget);
      for (final row in ['Admin settings', 'Media', 'Reports', 'Import']) {
        expect(find.text(row), findsNothing, reason: row);
      }
      await tester.tap(find.text('Manage dues'));
      await tester.pumpAndSettle();
      expect(find.text('Who owes what'), findsOneWidget);
    });

    testWidgets("isn't there for a member, or while Dues are off (TEAM-17)", (
      tester,
    ) async {
      await pumpAs(tester, 'dana', dues: fiveDues());
      await go(tester, '/g/a/info');
      expect(find.text('Manage dues'), findsNothing);
      expect(find.text('For admins'), findsNothing);
      await pumpAs(
        tester,
        'pat',
        dues: fiveDues(),
        team: testGroup('a', 'Thunder').copyWith(duesEnabled: false),
      );
      await go(tester, '/g/a/info');
      expect(find.text('Admin settings'), findsOneWidget);
      expect(find.text('Manage dues'), findsNothing);
    });
  });

  group('See as a family (DUES-8)', () {
    test('offers each family by name, then the players with none on the app; '
        'not me, and nobody linked to no one', () {
      final viewers = dueViewers(
        isTeam: true,
        roster: people(),
        me: const UserId('pat'),
        players: [
          ...roster,
          _player('max', 'Max New', '3').copyWith(status: PlayerStatus.pending),
        ],
        links: links,
      );
      expect(
        [for (final v in viewers) (v.type.value, v.id, v.name, v.nobody)],
        [
          ('member', 'dana', 'Dana Cole', false),
          // Her mom's been invited, so it isn't said that nobody is on it.
          ('player', 'ava', 'Ava #12', false),
          ('player', 'liam', 'Liam #9', true),
        ],
      );
      expect(viewers.first.players, ['Emma #7', 'Luke #8']);
    });

    test('in a group, offers everyone who has joined but me', () {
      final viewers = dueViewers(
        isTeam: false,
        roster: people(),
        me: const UserId('pat'),
      );
      expect(viewers.map((v) => v.name), ['Dana Cole', 'Una Park']);
      expect(viewers.every((v) => v.type == ParticipantType.member), isTrue);
    });

    /// What's on the Dues page itself, under what's above it.
    List<String> below(WidgetTester tester, String first) {
      final texts = [
        for (final t in tester.widgetList<Text>(
          find.descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Text),
          ),
        ))
          t.data ?? '',
      ];
      return texts.sublist(texts.indexWhere((t) => t.startsWith(first)));
    }

    testWidgets("an admin picks a family and sees that family's own page, "
        'word for word', (tester) async {
      // Dana's own page first.
      await pumpAs(tester, 'dana', dues: fiveDues());
      await go(tester, '/g/a/dues');
      final theirs = below(tester, 'Fees and dues');
      expect(theirs, contains(r'$135 owed'));
      expect(theirs, contains('League fee'));

      final bell = FakeNotificationRepository([
        NotificationItem(
          id: 'n1',
          groupId: _g,
          kind: NotifyKind.due,
          title: 'Thunder',
          body: 'New due for Noah: Uniform fee, due Feb 1. Tap to see it.',
          route: '/g/a/dues',
          targetType: 'due',
          targetId: 'd0',
          createdAt: DateTime.utc(2026, 12, 28),
        ),
      ]);
      final dues = fiveDues();
      await pumpAs(tester, 'pat', dues: dues, notifications: bell);
      await go(tester, '/g/a/info');
      await tester.tap(find.text('Manage dues'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See as a family'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('Whose Dues page?'), findsOneWidget);
      expect(inSheet('Emma #7, Luke #8'), findsOneWidget);
      expect(inSheet('Nobody on the app yet'), findsOneWidget);
      expect(inSheet('Una Park'), findsNothing);
      await tester.tap(inSheet('Dana Cole'));
      await tester.pumpAndSettle();

      expect(find.byType(DuesPreviewScreen), findsOneWidget);
      expect(
        find.text(
          "This is what Dana Cole sees in Dues. It's only to look at: "
          "nothing here changes anything, and they aren't told.",
        ),
        findsOneWidget,
      );
      expect(below(tester, 'Fees and dues'), theirs);
      expect(find.text('Manage dues'), findsOneWidget, reason: 'the back');
      expect(find.text('Edit how to pay'), findsNothing);
      // Looking does nothing: not to the dues, nor to my own bell.
      expect(dues.calls, isEmpty);
      expect(bell.items.single.read, isFalse);
    });

    testWidgets("a player whose family isn't on the app yet has a page to look "
        'at too', (tester) async {
      await pumpAs(tester, 'pat', dues: fiveDues());
      await go(tester, '/g/a/dues/manage');
      await tester.tap(find.text('See as a family'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Liam #9').last);
      await tester.pumpAndSettle();
      expect(path(tester), '/g/a/dues/manage/as/player/liam');
      expect(find.textContaining("Liam #9's family sees"), findsOneWidget);
      // His uniform and fall fees; Photos was waived.
      expect(find.text(r'$90 owed'), findsOneWidget);
      expect(topDown(tester, ['Uniform fee', 'Photos', 'Fall fee']), [
        'Fall fee',
        'Uniform fee',
        'Photos',
      ]);
    });

    testWidgets('their payments open to see, with nothing to change', (
      tester,
    ) async {
      final dues = fiveDues();
      dues.charges[0] = dues.charges[0].copyWith(
        payments: const [
          DuePayment(
            id: 'pay-0001',
            amountCents: 2000,
            paidOn: '2026-12-20',
            by: 'pat',
          ),
        ],
        recordedCents: 2000,
      );
      await pumpAs(tester, 'pat', dues: dues);
      await go(tester, '/g/a/dues/manage/as/member/dana');
      await tester.tap(find.text('Uniform fee'));
      await tester.pumpAndSettle();
      expect(find.text(r'$20 · Dec 20'), findsOneWidget);
      expect(find.text('Record a payment'), findsNothing);
      expect(find.byTooltip(r'Undo the $20 payment'), findsNothing);
    });

    testWidgets('in a group it is See as a member, and shows theirs alone', (
      tester,
    ) async {
      final repo = FakeDuesRepository()
        ..dues.add(snacks)
        ..charges.addAll([
          for (final (id, name) in [('dana', 'Dana Cole'), ('una', 'Una Park')])
            _share(snacks, id, name, type: ParticipantType.member),
        ]);
      await pumpAs(
        tester,
        'pat',
        dues: repo,
        team: testGroup('a', 'Book club').copyWith(kind: GroupKind.group),
      );
      await go(tester, '/g/a/dues/manage');
      await tester.tap(find.text('See as a member'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Una Park'));
      await tester.pumpAndSettle();
      expect(find.text(r'$45 owed'), findsOneWidget);
      expect(find.textContaining('Una Park sees'), findsOneWidget);
    });

    testWidgets('a team with no players says to add some, and an address for '
        'nobody goes back to Manage dues', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(
          user: const AuthUser(
            uid: 'pat',
            email: 'pat@example.com',
            emailVerified: true,
          ),
        ),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: people(),
        playerRepo: FakePlayerRepository(const []),
        duesRepo: FakeDuesRepository(),
      );
      await go(tester, '/g/a/dues/manage');
      await tester.tap(find.text('See as a family'));
      await tester.pumpAndSettle();
      expect(find.text('Add players to the roster first.'), findsOneWidget);
      await go(tester, '/g/a/dues/manage/as/coach/pat');
      expect(path(tester), '/g/a/dues/manage');
      // Someone who has left: nothing of theirs, and no name to give.
      await go(tester, '/g/a/dues/manage/as/member/gone');
      expect(find.textContaining('This is only to look at.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
