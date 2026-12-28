// Dues Admins (DUES-6; the owner, 2026-12-10: "should be another role
// called "Dues Admin" that can see who owes what and be able to assign
// dues or waive them"): the owner makes a member one from Dues, and they
// see every due and who owes what, add dues, record payments, and waive
// them, as admins do, without being admins. Nobody else sees who they
// are. Treasurers, for their part, see the unpaid total on the Ledger,
// never whose it is (LEDGER-1).
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/dues/domain/due.dart';
import 'package:battleplan/features/dues/presentation/dues_admins_screen.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _g = GroupId('a');

void main() {
  // Pat owns Thunder; Sam is an admin; Dana and Una are members; Nia is
  // invited.
  List<Membership> people() => [
    testMembership('a', 'pat', role: MemberRole.owner, name: 'Pat Owner'),
    testMembership('a', 'sam', role: MemberRole.admin, name: 'Sam Rivera'),
    testMembership('a', 'dana', name: 'Dana Cole'),
    testMembership('a', 'una', name: 'Una Park'),
    testMembership('a', 'nia', name: 'Nia Lee').copyWith(pending: true),
  ];

  final players = FakePlayerRepository(const [
    Player(
      id: PlayerId('emma'),
      groupId: _g,
      displayName: 'Emma Rivera',
      jerseyNumber: '7',
    ),
    Player(
      id: PlayerId('liam'),
      groupId: _g,
      displayName: 'Liam Park',
      jerseyNumber: '9',
    ),
  ]);

  DueCharge share(String id, String name) => DueCharge(
    id: 'd0_$id',
    groupId: _g,
    dueId: 'd0',
    title: 'Uniform fee',
    amountCents: 4500,
    participantType: ParticipantType.player,
    participantId: id,
    participantName: name,
  );

  const uniforms = Due(
    id: 'd0',
    groupId: _g,
    title: 'Uniform fee',
    amountCents: 4500,
  );

  /// Thunder's one due, with Emma's and Liam's shares, and Dana a Dues
  /// Admin.
  FakeDuesRepository thunderDues() => FakeDuesRepository()
    ..dues.add(uniforms)
    ..charges.addAll([share('emma', 'Emma #7'), share('liam', 'Liam #9')])
    ..duesAdmins[_g] = [const UserId('dana')];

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
    FakeLedgerRepository? ledger,
    Group? team,
  }) => pumpApp(
    tester,
    auth: FakeAuthRepository(
      user: AuthUser(uid: uid, email: '$uid@example.com', emailVerified: true),
    ),
    // The ledger turned on (TEAM-17), for the treasurer's Unpaid dues.
    groups: {
      'a': team ?? testGroup('a', 'Thunder').copyWith(ledgerEnabled: true),
    },
    memberships: people(),
    playerRepo: players,
    duesRepo: dues,
    ledgerRepo: ledger,
    size: const Size(800, 1600),
  );

  test('anyone who has joined can be one, but the owner, admins, and those '
      'who are already', () {
    final picked = duesAdminCandidates(people(), {const UserId('dana')});
    expect(picked.map((m) => m.displayName), ['Una Park']);
  });

  testWidgets('a Dues Admin sees every due and who owes what, and records '
      'and waives as admins do', (tester) async {
    final dues = thunderDues();
    await pumpAs(tester, 'dana', dues: dues);
    await go(tester, '/g/a/dues/manage');
    expect(find.text('Who owes what'), findsOneWidget);
    expect(find.text('New due'), findsOneWidget);
    expect(find.text(r'0 of 2 paid · $90 left'), findsOneWidget);
    // The owner's alone: no Dues Admins for her.
    expect(find.byTooltip('Dues Admins'), findsNothing);

    await go(tester, '/g/a/dues/manage/d0');
    await tester.tap(find.text('Emma #7'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Waive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liam #9'));
    await tester.pumpAndSettle();
    // Not a treasurer: no Add to ledger.
    expect(find.text('Add to ledger'), findsNothing);
    await tester.tap(find.text('Mark paid in full'));
    await tester.pumpAndSettle();
    expect(dues.calls, ['status d0_emma waived', 'pay d0_liam rest']);

    await go(tester, '/g/a/dues/manage/people');
    expect(find.text('Emma #7'), findsOneWidget);
    expect(find.text('Liam #9'), findsOneWidget);
  });

  testWidgets("a member who isn't one sees only their own, as does one "
      'made a Dues Admin of another team', (tester) async {
    final dues = thunderDues()
      ..duesAdmins[const GroupId('b')] = [const UserId('una')];
    await pumpAs(tester, 'una', dues: dues);
    await go(tester, '/g/a/dues');
    expect(find.text('Who owes what'), findsNothing);
    expect(find.text('New due'), findsNothing);
    await go(tester, '/g/a/dues/manage/admins');
    expect(find.text("You can't do that on this team."), findsOneWidget);
  });

  testWidgets('the owner makes a member a Dues Admin and takes it back; '
      'admins, the owner, and people still invited are not offered', (
    tester,
  ) async {
    final dues = FakeDuesRepository()..dues.add(uniforms);
    await pumpAs(tester, 'pat', dues: dues);
    await go(tester, '/g/a/dues/manage');
    await tester.tap(find.byTooltip('Dues Admins'));
    await tester.pumpAndSettle();
    expect(path(tester), '/g/a/dues/manage/admins');
    expect(find.text('No Dues Admins yet.'), findsOneWidget);

    await tester.tap(find.text('Add a Dues Admin'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    Finder inSheet(String name) =>
        find.descendant(of: sheet, matching: find.text(name));
    expect(inSheet('Dana Cole'), findsOneWidget);
    expect(inSheet('Una Park'), findsOneWidget);
    expect(inSheet('Sam Rivera'), findsNothing);
    expect(inSheet('Pat Owner'), findsNothing);
    expect(inSheet('Nia Lee'), findsNothing);
    await tester.tap(inSheet('Una Park'));
    await tester.pumpAndSettle();
    expect(dues.calls, ['duesAdmin una true']);
    expect(find.text('Una Park is a Dues Admin.'), findsOneWidget);
    expect(find.text('No Dues Admins yet.'), findsNothing);

    await tester.tap(find.text('Una Park'));
    await tester.pumpAndSettle();
    expect(find.text("They'll see only their own dues again."), findsOne);
    await tester.tap(find.text('Remove as Dues Admin'));
    await tester.pumpAndSettle();
    expect(dues.calls.last, 'duesAdmin una false');
    expect(find.text('Una Park is no longer a Dues Admin.'), findsOneWidget);
    expect(find.text('No Dues Admins yet.'), findsOneWidget);
  });

  testWidgets('an admin has no Dues Admins, and the roster never says who '
      'one is', (tester) async {
    await pumpAs(tester, 'sam', dues: thunderDues());
    await go(tester, '/g/a/dues/manage');
    expect(find.text('Who owes what'), findsOneWidget);
    expect(find.byTooltip('Dues Admins'), findsNothing);
    await go(tester, '/g/a/team');
    expect(find.textContaining('Dues Admin'), findsNothing);
  });

  testWidgets("a treasurer sees what's unpaid in all on the Ledger, and "
      'nothing of whose it is', (tester) async {
    final ledger = FakeLedgerRepository()
      ..mine = {_g: LedgerLevel.read}
      ..duesUnpaid[_g] = 9000;
    await pumpAs(tester, 'una', dues: thunderDues(), ledger: ledger);
    await go(tester, '/g/a/ledger');
    expect(find.text('UNPAID DUES'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        r'Balance $0. Money in $0. Money out $0. Unpaid dues $90.',
      ),
      findsOneWidget,
    );
    // Dues, for a treasurer, are their own.
    await go(tester, '/g/a/dues');
    expect(find.text('Who owes what'), findsNothing);
    expect(find.text('Emma #7'), findsNothing);
  });

  testWidgets('a team that never had dues shows no unpaid figure', (
    tester,
  ) async {
    await pumpAs(
      tester,
      'pat',
      dues: FakeDuesRepository(),
      ledger: FakeLedgerRepository(),
    );
    await go(tester, '/g/a/ledger');
    expect(find.text('UNPAID DUES'), findsNothing);
    expect(
      find.bySemanticsLabel(r'Balance $0. Money in $0. Money out $0.'),
      findsOneWidget,
    );
  });
}
