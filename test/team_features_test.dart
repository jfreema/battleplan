// Dues and the ledger, turned on or off in Team admin (TEAM-17; the owner,
// 2026-12-11: "make dues and ledger features that can be enabled or
// disabled per team in each team's team admin settings. by default dues
// should be enabled and ledger should be disabled. make sure disabling a
// feature doesnt cause data to be lost."). Off hides the feature from
// everyone and deletes nothing, so turning it back on finds it as it was.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _g = GroupId('a');

void main() {
  // Pat owns Thunder; Sam is an admin; Una is a member.
  List<Membership> people() => [
    testMembership('a', 'pat', role: MemberRole.owner, name: 'Pat Owner'),
    testMembership('a', 'sam', role: MemberRole.admin, name: 'Sam Rivera'),
    testMembership('a', 'una', name: 'Una Park'),
  ];

  const uniforms = Due(
    id: 'd0',
    groupId: _g,
    title: 'Uniform fee',
    amountCents: 4500,
  );

  /// Thunder's one due, with Una's own share.
  FakeDuesRepository thunderDues() => FakeDuesRepository()
    ..dues.add(uniforms)
    ..charges.add(
      const DueCharge(
        id: 'd0_una',
        groupId: _g,
        dueId: 'd0',
        title: 'Uniform fee',
        amountCents: 4500,
        participantType: ParticipantType.member,
        participantId: 'una',
        participantName: 'Una Park',
      ),
    );

  /// The ledger's one line, a field rental.
  FakeLedgerRepository thunderLedger() => FakeLedgerRepository()
    ..entries.add(
      LedgerEntry(
        id: 'l1',
        groupId: _g,
        direction: LedgerDirection.moneyOut,
        amountCents: 12000,
        occurredOn: '2026-12-02',
        title: 'Field rental',
        category: LedgerCategory.fields,
        createdBy: 'pat',
        createdAt: DateTime.utc(2026, 12, 2, 15),
      ),
    )
    ..duesUnpaid[_g] = 4500;

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  Future<void> pumpAs(
    WidgetTester tester,
    String uid, {
    required FakeGroupRepository groups,
    FakeDuesRepository? dues,
    FakeLedgerRepository? ledger,
  }) => pumpApp(
    tester,
    auth: FakeAuthRepository(
      user: AuthUser(uid: uid, email: '$uid@example.com', emailVerified: true),
    ),
    groupRepo: groups,
    memberships: people(),
    duesRepo: dues,
    ledgerRepo: ledger,
    size: const Size(800, 1600),
  );

  /// The switch in Team admin's Features titled [title].
  Finder feature(String title) => find.widgetWithText(SwitchListTile, title);

  bool isOn(WidgetTester tester, String title) =>
      tester.widget<SwitchListTile>(feature(title)).value;

  Future<void> flip(WidgetTester tester, String title) async {
    await tester.ensureVisible(feature(title));
    await tester.tap(feature(title));
    await tester.pumpAndSettle();
  }

  testWidgets('Team admin has Features: Dues on and the ledger off to '
      'start, each saved on its own', (tester) async {
    final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
    await pumpAs(tester, 'sam', groups: groups);
    await go(tester, '/g/a/settings');
    await tester.ensureVisible(find.text('Features'));
    expect(find.text('Features'), findsOneWidget);
    expect(isOn(tester, 'Dues'), isTrue);
    expect(isOn(tester, 'Ledger'), isFalse);
    expect(
      find.text(
        "Who owes what, and who's paid. Turning it off hides Dues from "
        'everyone and keeps every due and payment.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Money in and out, for the owner and the treasurers they add. '
        'Turning it off hides it and keeps every entry and receipt.',
      ),
      findsOneWidget,
    );
    await flip(tester, 'Ledger');
    await flip(tester, 'Dues');
    // One field each, and nothing else on the team.
    expect(groups.updates, ['ledgerEnabled true', 'duesEnabled false']);
    expect(isOn(tester, 'Ledger'), isTrue);
    expect(isOn(tester, 'Dues'), isFalse);
  });

  testWidgets('Dues off: no Dues on the Team card and "turned off" on its '
      'pages, then back on with everything as it was', (tester) async {
    final groups = FakeGroupRepository({
      'a': testGroup('a', 'Thunder').copyWith(duesEnabled: false),
    });
    final dues = thunderDues();
    await pumpAs(tester, 'una', groups: groups, dues: dues);
    await go(tester, '/g/a/team');
    expect(find.text('Dues'), findsNothing);
    // A link, or a page left open, says so; a member isn't told where.
    await go(tester, '/g/a/dues');
    expect(find.text('Dues are turned off for this team.'), findsOneWidget);
    expect(find.text('Uniform fee'), findsNothing);

    // An admin turns them back on: the due and Una's share are all there.
    groups.setGroup(groups.groups['a']!.copyWith(duesEnabled: true));
    await tester.pumpAndSettle();
    expect(find.text('Uniform fee'), findsOneWidget);
    expect(dues.dues.single.title, 'Uniform fee');
    expect(dues.charges.single.amountCents, 4500);
    // Nothing was deleted or changed while they were off.
    expect(dues.calls, isEmpty);
  });

  testWidgets('an admin who opens Dues while off is told where to turn them '
      'back on, and every Dues page is off with it', (tester) async {
    final groups = FakeGroupRepository({
      'a': testGroup('a', 'Thunder').copyWith(duesEnabled: false),
    });
    await pumpAs(tester, 'sam', groups: groups, dues: thunderDues());
    for (final path in [
      '/g/a/dues',
      '/g/a/dues/manage',
      '/g/a/dues/manage/as/member/una',
      '/g/a/dues/manage/people',
      '/g/a/dues/manage/d0',
    ]) {
      await go(tester, path);
      expect(
        find.text(
          'Dues are turned off for this team. Turn it back on in Team '
          'admin, under Features. Everything in it is still there.',
        ),
        findsOneWidget,
        reason: path,
      );
    }
  });

  testWidgets('the ledger is off to start: the owner has no Ledger on the '
      'Team card, its pages say so, and nothing in it is lost', (tester) async {
    final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
    final ledger = thunderLedger();
    await pumpAs(tester, 'pat', groups: groups, ledger: ledger);
    await go(tester, '/g/a/team');
    expect(find.text('Ledger'), findsNothing);
    for (final path in [
      '/g/a/ledger',
      '/g/a/ledger/l1',
      '/g/a/ledger/treasurers',
    ]) {
      await go(tester, path);
      expect(
        find.text(
          'The ledger is turned off for this team. Turn it back on in Team '
          'admin, under Features. Everything in it is still there.',
        ),
        findsOneWidget,
        reason: path,
      );
    }

    // Turned on, the Ledger pill comes, with the line as it was.
    groups.setGroup(groups.groups['a']!.copyWith(ledgerEnabled: true));
    await go(tester, '/g/a/team');
    expect(find.text('Ledger'), findsOneWidget);
    await go(tester, '/g/a/ledger');
    expect(find.text('Field rental'), findsOneWidget);
    expect(ledger.entries.single.amountCents, 12000);
  });

  testWidgets('with Dues off, the Ledger leaves out Unpaid dues', (
    tester,
  ) async {
    final groups = FakeGroupRepository({
      'a': testGroup(
        'a',
        'Thunder',
      ).copyWith(ledgerEnabled: true, duesEnabled: false),
    });
    await pumpAs(tester, 'pat', groups: groups, ledger: thunderLedger());
    await go(tester, '/g/a/ledger');
    expect(find.text('UNPAID DUES'), findsNothing);
    expect(
      find.bySemanticsLabel(r'Balance −$120. Money in $0. Money out $120.'),
      findsOneWidget,
    );
    // Back on, the total the server kept is there.
    groups.setGroup(groups.groups['a']!.copyWith(duesEnabled: true));
    await tester.pumpAndSettle();
    expect(find.text('UNPAID DUES'), findsOneWidget);
  });

  testWidgets("a new season doesn't offer the balance while the ledger is "
      'off', (tester) async {
    final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')});
    await pumpAs(tester, 'pat', groups: groups, ledger: thunderLedger());
    await go(tester, '/g/a/season');
    expect(find.text('Carry over the ledger balance'), findsNothing);
    await tester.enterText(find.byType(TextFormField), 'Thunder Spring');
    final start = find.widgetWithText(FilledButton, 'Start the new season');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start season'));
    await tester.pumpAndSettle();
    expect(groups.seasons.single.choices.ledgerBalance, isFalse);
  });
}
