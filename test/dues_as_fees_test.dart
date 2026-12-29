// A team that says Fees where the app says Dues (#241, TEAM-17; the owner,
// 2026-12-28: "add a toggle to the team admin that can switch the term
// "Dues" to "Fees"."). Only the word: what's owed, the dates it's due, and
// who sees what are the same.
import 'dart:convert';
import 'dart:io';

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

/// The dues words: "dues" anywhere, and "due" as the thing owed ("New due",
/// "this due"). A date's own ("Due Feb 1", "Past due", "Due date") isn't.
final _dues = RegExp(
  r'\bdues\b|\b(new|a|this|each|every|edit|delete|record) due\b|\bdue deleted',
  caseSensitive: false,
);

void main() {
  FakeGroupRepository thunder({bool fees = true}) => FakeGroupRepository({
    'a': testGroup(
      'a',
      'Thunder',
    ).copyWith(duesAsFees: fees, ledgerEnabled: true),
  });

  FakeDuesRepository uniforms() => FakeDuesRepository()
    ..dues.add(
      const Due(
        id: 'd0',
        groupId: _g,
        title: 'Uniforms',
        amountCents: 4500,
        dueOn: '2027-02-01',
      ),
    )
    ..charges.add(
      const DueCharge(
        id: 'd0_una',
        groupId: _g,
        dueId: 'd0',
        title: 'Uniforms',
        amountCents: 4500,
        dueOn: '2027-02-01',
        participantType: ParticipantType.member,
        participantId: 'una',
        participantName: 'Una Park',
      ),
    );

  FakeLedgerRepository ledger() => FakeLedgerRepository()
    ..entries.add(
      LedgerEntry(
        id: 'l1',
        groupId: _g,
        direction: LedgerDirection.moneyIn,
        amountCents: 4500,
        occurredOn: '2026-12-02',
        title: 'Uniforms',
        category: LedgerCategory.dues,
        source: LedgerSource.dues,
        createdBy: 'pat',
        createdAt: DateTime.utc(2026, 12, 2, 15),
      ),
    )
    ..duesUnpaid[_g] = 4500;

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  // Pat owns Thunder; Una is a member who owes for uniforms.
  Future<void> pumpAs(
    WidgetTester tester,
    String uid, {
    required FakeGroupRepository groups,
    List<Membership> more = const [],
  }) => pumpApp(
    tester,
    auth: FakeAuthRepository(
      user: AuthUser(uid: uid, email: '$uid@example.com', emailVerified: true),
    ),
    groupRepo: groups,
    memberships: [
      testMembership('a', 'pat', role: MemberRole.owner, name: 'Pat Owner'),
      testMembership('a', 'una', name: 'Una Park'),
      ...more,
    ],
    duesRepo: uniforms(),
    ledgerRepo: ledger(),
    // Tall, so a page's whole list is built.
    size: const Size(800, 4000),
  );

  /// Everything on the page that says dues, seen or read out.
  List<String> saysDues(WidgetTester tester) => [
    for (final t in tester.widgetList<RichText>(find.byType(RichText)))
      if (_dues.hasMatch(t.text.toPlainText())) t.text.toPlainText(),
    for (final s in tester.widgetList<Semantics>(find.byType(Semantics)))
      if (_dues.hasMatch(s.properties.label ?? '')) s.properties.label!,
    for (final t in tester.widgetList<Tooltip>(find.byType(Tooltip)))
      if (_dues.hasMatch(t.message ?? '')) t.message!,
  ];

  Finder fees() =>
      find.widgetWithText(SwitchListTile, 'Say Fees instead of Dues');

  testWidgets('Team admin has the switch under Dues: off to start, one field '
      'of its own, and gone while Dues is off', (tester) async {
    final groups = thunder(fees: false);
    await pumpAs(tester, 'pat', groups: groups);
    await go(tester, '/g/a/settings');
    expect(tester.widget<SwitchListTile>(fees()).value, isFalse);
    expect(find.widgetWithText(SwitchListTile, 'Dues'), findsOneWidget);

    await tester.tap(fees());
    await tester.pumpAndSettle();
    expect(groups.updates, ['duesAsFees true']);
    expect(tester.widget<SwitchListTile>(fees()).value, isTrue);
    // The feature's own switch says the word at once.
    expect(find.widgetWithText(SwitchListTile, 'Fees'), findsOneWidget);
    expect(find.widgetWithText(SwitchListTile, 'Dues'), findsNothing);

    // And back.
    await tester.tap(fees());
    await tester.pumpAndSettle();
    expect(groups.updates.last, 'duesAsFees false');
    expect(find.widgetWithText(SwitchListTile, 'Dues'), findsOneWidget);

    // Nothing to name while Dues is off.
    await tester.tap(find.widgetWithText(SwitchListTile, 'Dues'));
    await tester.pumpAndSettle();
    expect(fees(), findsNothing);
  });

  testWidgets('a member sees Fees on the Team tab and its page, and when '
      "it's due as before", (tester) async {
    final groups = thunder();
    await pumpAs(tester, 'una', groups: groups);
    await go(tester, '/g/a/team');
    expect(find.text('Fees'), findsOneWidget);
    expect(saysDues(tester), isEmpty);
    await tester.tap(find.text('Fees'));
    await tester.pumpAndSettle();
    expect(find.text('Fees'), findsOneWidget);
    expect(find.text(r'$45 · Due Feb 1'), findsOneWidget);
    expect(saysDues(tester), isEmpty);

    // The word changes under them when an admin changes it.
    groups.setGroup(groups.groups['a']!.copyWith(duesAsFees: false));
    await tester.pumpAndSettle();
    expect(find.text('Dues'), findsOneWidget);
    expect(find.text('Fees'), findsNothing);
  });

  testWidgets('no page of the team says Dues to its owner', (tester) async {
    await pumpAs(tester, 'pat', groups: thunder());
    for (final (path, says) in [
      ('/g/a/team', 'Fees'),
      ('/g/a/info', 'Manage fees'),
      ('/g/a/dues', 'Manage fees'),
      ('/g/a/dues/manage', 'New fee'),
      ('/g/a/dues/manage/new', 'New fee'),
      ('/g/a/dues/manage/admins', 'Fee Admins'),
      ('/g/a/dues/manage/people', 'Who owes what'),
      ('/g/a/dues/manage/as/member/una', 'Fees'),
      ('/g/a/dues/manage/d0', 'Uniforms'),
      ('/g/a/dues/manage/d0/edit', 'Edit fee'),
      ('/g/a/ledger', 'UNPAID FEES'),
      ('/g/a/ledger/l1', 'Fees collected'),
    ]) {
      await go(tester, path);
      expect(find.text(says), findsWidgets, reason: path);
      expect(saysDues(tester), isEmpty, reason: path);
    }
  });

  testWidgets('the Notifications switch, one for every team, says what my '
      'teams say', (tester) async {
    final groups = FakeGroupRepository({
      'a': testGroup('a', 'Thunder').copyWith(duesAsFees: true),
      'b': testGroup('b', 'Hawks').copyWith(duesEnabled: false),
    });
    await pumpAs(
      tester,
      'una',
      groups: groups,
      more: [testMembership('b', 'una', name: 'Una Park')],
    );
    await go(tester, '/settings/notifications');
    // Hawks has Dues off, so only Thunder's word counts.
    expect(find.widgetWithText(SwitchListTile, 'Fees'), findsOneWidget);
    groups.setGroup(groups.groups['b']!.copyWith(duesEnabled: true));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(SwitchListTile, 'Dues and fees'),
      findsOneWidget,
    );
  });

  test("every string that names dues has the team's word for it, but for "
      "the super admins' own pages", () {
    final arb = jsonDecode(
      File('lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final select = RegExp(r'^\{word, select, fees\{(.*)\} other\{.*\}\}$');
    for (final MapEntry(:key, :value) in arb.entries) {
      if (key.startsWith('@') || value is! String) continue;
      // The switch itself, and what isn't one team's.
      if (key.startsWith('admin') || key == 'duesAsFees') continue;
      if (!_dues.hasMatch(value)) continue;
      final asFees = select.firstMatch(value)?.group(1);
      expect(asFees, isNotNull, reason: '$key: $value');
      if (key != 'prefDues') {
        expect(_dues.hasMatch(asFees!), isFalse, reason: '$key: $asFees');
      }
    }
  });
}
