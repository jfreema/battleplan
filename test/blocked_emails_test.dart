// Blocked emails (ADMIN-21, #215; the owner 2026-12-22: "add a blacklist of
// outbound emails in the super admin panel in the emails section", "i should
// be able to add actual emails or wildcards for domains (*@example.com
// and/or *example.com)"): the list under Email problems, where a super admin
// blocks and unblocks, Block this address on a problem's details, and what
// the app says wherever an email wasn't sent because its address is on it
// (a guardian's is in app_flow_test, with its other answers).
import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/invite.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/golden.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart' show boss, coach;

void main() {
  // The app's real fonts: what fits a row is what fits on a phone.
  setUpAll(loadAppFonts);

  Future<void> go(WidgetTester tester, String path, {bool push = false}) async {
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    if (push) {
      unawaited(router.push(path));
    } else {
      router.go(path);
    }
    await tester.pumpAndSettle();
  }

  String location(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri
          .toString();

  /// Lets a message at the bottom go, so what's under it can be tapped.
  Future<void> messageGone(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  group('the list, in the Super Admin Panel', () {
    const page = '/admin/email-problems/blocked';

    /// One of each kind of entry, newest first.
    BlockedEmails three() => BlockedEmails(
      entries: [
        BlockedEmail(
          pattern: '*rival.com',
          by: const UserId('boss'),
          at: DateTime(2026, 12, 22, 9, 5),
        ),
        BlockedEmail(
          pattern: '*@thunder.org',
          by: const UserId('sam'),
          at: DateTime(2026, 12, 21, 15),
        ),
        const BlockedEmail(pattern: 'pat@lightning.org'),
      ],
      always: const [
        BlockedEmail(pattern: '*example.com'),
        BlockedEmail(pattern: '*test'),
      ],
    );

    Future<FakeAdminRepository> open(
      WidgetTester tester, {
      BlockedEmails? blocked,
      AuthUser user = boss,
      Size size = const Size(390, 1400),
      double textScale = 1,
      String? at = page,
    }) async {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final admin = FakeAdminRepository(
        emailProblems: [
          EmailFailure(
            id: 'f1',
            kind: EmailFailureKind.setup,
            to: 'jordan@rival.com',
            name: 'Jordan Lee',
            plain: 'The provider rejected this address.',
            createdAt: DateTime.now().subtract(const Duration(minutes: 6)),
          ),
        ],
      );
      if (blocked != null) admin.blocked = blocked;
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: user),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', user.uid, role: MemberRole.owner)],
        admin: admin,
        size: size,
      );
      if (at != null) await go(tester, at);
      return admin;
    }

    final box = find.byKey(const Key('blockEmail'));
    final block = find.widgetWithText(FilledButton, 'Block');

    /// What's in the box, and what's said is wrong with it.
    TextField field(WidgetTester tester) => tester.widget<TextField>(box);

    testWidgets("opens from Email problems, and that's where Back goes", (
      tester,
    ) async {
      await open(tester, at: '/admin/email-problems');
      expect(find.text('Addresses BattlePlan never emails'), findsOneWidget);
      await tester.tap(find.byKey(const Key('blockedEmails')));
      await tester.pumpAndSettle();
      expect(location(tester), page);
      expect(find.text('Block an address or domain'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(location(tester), '/admin/email-problems');
    });

    testWidgets('says who each entry takes in, when it was added and by '
        "whom, and what's always blocked", (tester) async {
      await open(tester, blocked: three());
      expect(find.text('*rival.com'), findsOneWidget);
      expect(
        find.textContaining(
          RegExp(
            r'^Everyone at rival\.com and its subdomains\n'
            r'Added Dec 22, 2026.* by you$',
          ),
        ),
        findsOneWidget,
      );
      // Not subdomains, and by another super admin, by name.
      expect(
        find.textContaining(
          RegExp(
            r'^Everyone at thunder\.org\nAdded Dec 21, 2026.* by Jordan Coach$',
          ),
        ),
        findsOneWidget,
      );
      // One address needs no explaining.
      expect(find.text('pat@lightning.org'), findsOneWidget);
      expect(find.text('Unblock'), findsNWidgets(3));
      double top(String text) => tester.getRect(find.text(text)).top;
      expect(top('*rival.com'), lessThan(top('*@thunder.org')));
      expect(top('*@thunder.org'), lessThan(top('pat@lightning.org')));
      // The test domains are always on it, with no way off.
      expect(
        find.text(
          "Any address at example.com, .test. They're set aside for testing, "
          'so nobody has a mailbox there.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Firebase sends three emails itself'),
        findsOneWidget,
      );
    });

    testWidgets('blocks what was typed, by the button or by Done', (
      tester,
    ) async {
      final admin = await open(tester);
      expect(find.text('Nothing yet.'), findsOneWidget);
      // Nothing to block yet.
      expect(tester.widget<FilledButton>(block).onPressed, isNull);
      await tester.enterText(box, '*@rival.com');
      await tester.pump();
      await tester.tap(block);
      await tester.pumpAndSettle();
      expect(admin.calls, ['block *@rival.com']);
      expect(
        find.text("BattlePlan won't email *@rival.com anymore."),
        findsOneWidget,
      );
      expect(find.text('Nothing yet.'), findsNothing);
      expect(find.text('*@rival.com'), findsOneWidget);
      // Ready for the next one.
      expect(field(tester).controller!.text, isEmpty);
      await tester.enterText(box, 'pat@thunder.org');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'block pat@thunder.org');
      expect(find.text('Unblock'), findsNWidgets(2));
    });

    testWidgets("says under the box why something can't go on the list, "
        "until it's changed", (tester) async {
      final admin = await open(tester);
      for (final (reason, said) in [
        ('not-an-address', 'Type an address, *@example.com, or *example.com.'),
        ('already-blocked', "That's blocked already."),
        ('list-full', 'The list is full, at 500. Unblock one first.'),
      ]) {
        admin.failWith = ActionRefused(reason);
        await tester.enterText(box, '*com');
        await tester.pump();
        await tester.tap(block);
        await tester.pumpAndSettle();
        expect(field(tester).decoration!.errorText, said);
        // What was typed is still there to fix.
        expect(field(tester).controller!.text, '*com');
        await tester.enterText(box, '*rival.com');
        await tester.pump();
        expect(field(tester).decoration!.errorText, isNull);
      }
      expect(admin.calls, isEmpty);
      // Being offline isn't about what was typed.
      admin.failWith = const Offline();
      await tester.tap(block);
      await tester.pumpAndSettle();
      expect(field(tester).decoration!.errorText, isNull);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('asks before blocking everyone at a big email provider', (
      tester,
    ) async {
      final admin = await open(tester);
      admin.blockAsks = true;
      await tester.enterText(box, '*@Gmail.com');
      await tester.pump();
      await tester.tap(block);
      await tester.pumpAndSettle();
      expect(find.text('Block everyone at gmail.com?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);
      expect(find.text('Nothing yet.'), findsOneWidget);
      await tester.tap(block);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Block'),
        ),
      );
      await tester.pumpAndSettle();
      expect(admin.calls, ['block! *@Gmail.com']);
      expect(find.text('Unblock'), findsOneWidget);
    });

    testWidgets('unblocks at a tap', (tester) async {
      final admin = await open(tester, blocked: three());
      await tester.tap(find.text('Unblock').at(1));
      await tester.pumpAndSettle();
      expect(admin.calls, ['unblock *@thunder.org']);
      expect(find.text('*@thunder.org'), findsNothing);
      expect(find.text('*rival.com'), findsOneWidget);
      expect(
        find.text('BattlePlan can email *@thunder.org again.'),
        findsOneWidget,
      );
    });

    testWidgets("a problem's details block its address, once they've said "
        'yes', (tester) async {
      final admin = await open(tester, at: '/admin/email-problems');
      Future<void> tapBlock() async {
        await tester.tap(find.text('Setup email · Jordan Lee'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Block this address'));
        await tester.tap(find.text('Block this address'));
        await tester.pumpAndSettle();
      }

      await tapBlock();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Block jordan@rival.com?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);
      await tapBlock();
      await tester.tap(find.text('Block'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['block jordan@rival.com']);
      expect(
        find.text("BattlePlan won't email jordan@rival.com anymore."),
        findsOneWidget,
      );
      // It's on the list.
      await messageGone(tester);
      await tester.tap(find.byKey(const Key('blockedEmails')));
      await tester.pumpAndSettle();
      expect(find.text('jordan@rival.com'), findsOneWidget);
      // One that's on it already says so.
      await tester.pageBack();
      await tester.pumpAndSettle();
      admin.failWith = const ActionRefused('already-blocked');
      await tapBlock();
      await tester.tap(find.text('Block'));
      await tester.pumpAndSettle();
      expect(find.text("That's blocked already."), findsOneWidget);
    });

    testWidgets('fits a 320-point phone at twice the text size', (
      tester,
    ) async {
      // An overflow fails the test.
      await open(
        tester,
        size: const Size(320, 640),
        textScale: 2,
        blocked: BlockedEmails(
          entries: [
            BlockedEmail(
              pattern: 'a.very.long.name.for.an.address@mail.thunder.org',
              by: const UserId('boss'),
              at: DateTime(2026, 12, 22, 9, 5),
            ),
          ],
          always: const [BlockedEmail(pattern: '*example.com')],
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Unblock'),
        200,
        // The page, not the box's own scrolling.
        scrollable: find
            .ancestor(of: box, matching: find.byType(Scrollable))
            .first,
      );
      await tester.ensureVisible(find.text('Unblock'));
      await tester.pumpAndSettle();
      expect(find.text('Unblock').hitTestable(), findsOneWidget);
    });

    testWidgets("someone who isn't a super admin is kept out", (tester) async {
      final admin = await open(tester, user: coach);
      expect(find.text('Blocked emails'), findsNothing);
      expect(location(tester), isNot(startsWith('/admin')));
      expect(admin.reads, 0);
    });

    testWidgets("a new account at a blocked address doesn't say it was "
        'emailed (ADMIN-4)', (tester) async {
      final admin = await open(
        tester,
        at: '/admin/users',
        size: const Size(1280, 1000),
      );
      admin.blocked = const BlockedEmails(
        entries: [BlockedEmail(pattern: 'nina@rival.com')],
      );
      await tester.tap(find.text('Create user').first);
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'Nina New');
      await tester.enterText(fields.at(1), 'nina@rival.com');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Create user'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Account created. nina@rival.com is on the Blocked emails list, so '
          'no setup email was sent.',
        ),
        findsOneWidget,
      );
      expect(location(tester), startsWith('/admin/users/new-'));
    });
  });

  group("on a team, says BattlePlan can't email a blocked address", () {
    Future<void> openTeam(
      WidgetTester tester, {
      FakeInviteRepository? invites,
      FakeMemberRepository? members,
    }) => pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groups: {'a': testGroup('a', 'Thunder')},
      memberships: members == null
          ? [testMembership('a', 'coach', role: MemberRole.owner)]
          : const [],
      memberRepo: members,
      invites: invites,
    );

    testWidgets('to Add people by email, apart from what can be resent '
        '(TEAM-7)', (tester) async {
      final members =
          FakeMemberRepository([
              testMembership('a', 'coach', role: MemberRole.owner),
            ])
            ..emailFails.add('lee@thunder.org')
            ..emailBlocks.add('bo@rival.com');
      await openTeam(tester, members: members);
      await go(tester, '/g/a/members/add', push: true);
      await tester.enterText(
        find.byType(TextField),
        'Nia Park, nia@thunder.org\nLee Chen, lee@thunder.org\n'
        'Bo Diaz, bo@rival.com',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Add 3 people'));
      await tester.pumpAndSettle();
      expect(
        find.text('Invited (new accounts, sent a setup email) (1)'),
        findsOneWidget,
      );
      expect(
        find.text("Added, but the setup email didn't send (1)"),
        findsOneWidget,
      );
      expect(
        find.text("Added, but BattlePlan can't email this address (1)"),
        findsOneWidget,
      );
      expect(
        find.text(
          "They won't get a setup email. Check the address for a mistake.",
        ),
        findsOneWidget,
      );
      expect(find.textContaining('bo@rival.com'), findsOneWidget);
    });

    testWidgets('to email invites, which send the rest (INV-4)', (
      tester,
    ) async {
      final invites = FakeInviteRepository()
        ..emailBlocks.addAll(['bo@rival.com', 'cy@rival.com']);
      await openTeam(tester, invites: invites);
      await go(tester, '/g/a/invite/email', push: true);
      Future<void> send(String emails) async {
        await tester.enterText(find.byType(TextField).first, emails);
        await tester.pump();
        await tester.tap(find.textContaining(RegExp(r'^Send \d+ invites?$')));
        await tester.pumpAndSettle();
      }

      await send('nia@thunder.org bo@rival.com');
      expect(
        find.text(
          "BattlePlan can't send email to bo@rival.com, so it wasn't "
          'invited. Invite sent',
        ),
        findsOneWidget,
      );
      expect(invites.sent.map((i) => i.email), ['nia@thunder.org']);
      // It isn't one to try again, so it doesn't wait in the box.
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      await messageGone(tester);
      await send('bo@rival.com cy@rival.com');
      expect(
        find.text(
          "BattlePlan can't send email to these, so they weren't invited: "
          'bo@rival.com, cy@rival.com.',
        ),
        findsOneWidget,
      );
      expect(invites.sent, hasLength(1));
    });

    testWidgets('to an invite sent again', (tester) async {
      final invites = FakeInviteRepository()
        ..sent.add(
          const EmailInvite(
            code: 'EMAIL001',
            email: 'bo@rival.com',
            status: EmailInviteStatus.pending,
          ),
        )
        ..resendFails = const ActionRefused('email-blocked');
      await openTeam(tester, invites: invites);
      await go(tester, '/g/a/invite/email', push: true);
      await tester.ensureVisible(find.text('Resend'));
      await tester.tap(find.text('Resend'));
      await tester.pumpAndSettle();
      expect(
        find.text("BattlePlan can't send email to that address."),
        findsOneWidget,
      );
    });

    testWidgets('to a setup email sent again', (tester) async {
      final members = FakeMemberRepository([
        testMembership('a', 'coach', role: MemberRole.owner, name: 'Jordan'),
        testMembership('a', 'ann', name: 'Ann Lee').copyWith(pending: true),
      ])..resendBlocked = true;
      await openTeam(tester, members: members);
      await openTeamTab(tester);
      await tester.tap(find.text('Ann Lee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resend setup email'));
      await tester.pumpAndSettle();
      expect(
        find.text("BattlePlan can't send email to that address."),
        findsOneWidget,
      );
    });
  });
}
