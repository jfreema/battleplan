import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/notifications/domain/notification_item.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

/// #39 (the owner, 2026-11-18: "I want it to have an in-app notification
/// that a user's email failed with info about which user, team, etc it was
/// and what the error was. the in-app notification should be sent to super
/// admins."): the item on Teams' bell under "BattlePlan admin" (NOTIF-11),
/// which opens the Super Admin Panel's Email problems page (ADMIN-14) at
/// that failure, the page's rows and details, and the Dashboard's tile.
void main() {
  // The app's real fonts: what fits a row is what fits on a phone.
  setUpAll(loadAppFonts);

  const boss = AuthUser(
    uid: 'boss',
    email: 'boss@example.com',
    displayName: 'Bea Boss',
    emailVerified: true,
    isSuperAdmin: true,
  );
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );

  const limit = "The day's email limit was reached.";
  const quota =
      '{"statusCode":429,"name":"daily_quota_exceeded","message":"You have '
      'reached your daily email sending quota."}';

  EmailFailure fail(
    String id,
    EmailFailureKind kind,
    String to, {
    String? uid,
    String? name,
    String? groupId,
    String? team,
    String? byUid,
    String? by,
    String plain = limit,
    String code = '429',
    String message = quota,
    Duration age = const Duration(minutes: 5),
  }) => EmailFailure(
    id: id,
    kind: kind,
    to: to,
    uid: uid == null ? null : UserId(uid),
    name: name,
    groupId: groupId == null ? null : GroupId(groupId),
    teamName: team,
    byUid: byUid == null ? null : UserId(byUid),
    byName: by,
    plain: plain,
    code: code,
    message: message,
    createdAt: DateTime.now().subtract(age),
  );

  /// Four that failed, newest first: a setup email with everything known,
  /// one Firebase wouldn't make a link for, an invite to someone with no
  /// account, and a password reset that couldn't reach the provider.
  List<EmailFailure> four() => [
    fail(
      'f1',
      EmailFailureKind.setup,
      'pat@example.com',
      uid: 'pat',
      name: 'Pat Lee',
      groupId: 'a',
      team: 'Thunder',
      byUid: 'sam',
      by: 'Sam Rivera',
      age: const Duration(minutes: 6),
    ),
    fail(
      'f2',
      EmailFailureKind.setup,
      'nia@example.com',
      uid: 'nia',
      name: 'Nia Cole',
      groupId: 'a',
      team: 'Thunder',
      byUid: 'sam',
      by: 'Sam Rivera',
      plain:
          "Firebase won't make sign-in links. Email link sign-in is off in "
          'Firebase Authentication.',
      code: 'auth/operation-not-allowed',
      message: 'OPERATION_NOT_ALLOWED',
      age: const Duration(minutes: 55),
    ),
    fail(
      'f3',
      EmailFailureKind.invite,
      'kim@example.com',
      groupId: 'b',
      team: 'Lightning',
      byUid: 'jo',
      by: 'Jo Park',
      plain: 'The provider rejected this address.',
      code: '422',
      message: '{"name":"validation_error","message":"Invalid `to` field."}',
      age: const Duration(hours: 3),
    ),
    fail(
      'f4',
      EmailFailureKind.passwordReset,
      'max@example.com',
      uid: 'max',
      name: 'Max Ortiz',
      plain: "Couldn't reach the email provider.",
      code: '',
      message: '',
      age: const Duration(days: 2),
    ),
  ];

  /// [count] more, each a day older than the last.
  List<EmailFailure> older(int count) => [
    for (var i = 0; i < count; i++)
      fail(
        'old$i',
        EmailFailureKind.addedToTeam,
        'p$i@example.com',
        name: 'Person $i',
        team: 'Thunder',
        age: Duration(days: 3 + i),
      ),
  ];

  NotificationItem note(
    String id,
    String body, {
    String groupId = '',
    NotifyKind kind = NotifyKind.emailFailed,
    String title = 'BattlePlan admin',
    String route = '/admin/email-problems',
    Duration age = const Duration(minutes: 5),
  }) => NotificationItem(
    id: id,
    groupId: GroupId(groupId),
    kind: kind,
    title: title,
    body: body,
    route: route,
    createdAt: DateTime.now().subtract(age),
  );
  const failedLine =
      'Setup email to Pat Lee (pat@example.com) for Thunder, from Sam '
      "Rivera, failed: the day's email limit was reached.";
  const moreLine =
      'More emails are failing: 6 in the last hour. Latest: the '
      "day's email limit was reached.";
  List<NotificationItem> notes() => [
    note(
      'n1',
      'Sam replied to you: Sounds good, see you at the field on Saturday '
          'morning with the cones and the pinnies',
      groupId: 'a',
      kind: NotifyKind.reply,
      title: 'Thunder',
      route: '/g/a/chat',
      age: const Duration(minutes: 2),
    ),
    note('n2', failedLine, route: '/admin/email-problems?id=f1'),
    note('n3', moreLine, age: const Duration(minutes: 50)),
  ];

  final teams = {
    'a': testGroup('a', 'Thunder', lastMessageAt: DateTime(2026, 10)),
    'b': testGroup('b', 'Lightning', lastMessageAt: DateTime(2026, 9)),
  };

  /// Where the app is: the page on top, pushed ones included.
  String path(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri
          .toString();

  /// Lets a page that was just opened read its list and tint the row it
  /// was opened at, without waiting out the tint (3 seconds).
  Future<void> opened(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> go(WidgetTester tester, String where) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(where);
    await tester.pumpAndSettle();
  }

  Future<(FakeAdminRepository, FakeNotificationRepository)> start(
    WidgetTester tester, {
    AuthUser user = boss,
    Size size = const Size(390, 844),
    double textScale = 1,
    List<EmailFailure>? problems,
    int problems7 = 3,
    TeamScheme scheme = TeamScheme.dark,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final admin = FakeAdminRepository(
      totalsValue: AdminTotals(users: 48, teams: 23, emailProblems: problems7),
      emailProblems: problems ?? four(),
    );
    final notifications = FakeNotificationRepository(notes());
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: user),
      prefs: FakeLocalPrefs()..defaultSchemeValue = scheme,
      groups: teams,
      memberships: [
        testMembership('a', user.uid, role: MemberRole.owner),
        testMembership('b', user.uid),
      ],
      notifications: notifications,
      admin: admin,
      size: size,
    );
    return (admin, notifications);
  }

  /// The row whose first line is [headline], as one tappable thing.
  Finder row(String headline) =>
      find.ancestor(of: find.text(headline), matching: find.byType(InkWell));

  /// The tint behind the row whose first line is [headline].
  Color? tintOf(WidgetTester tester, String headline) {
    final box = tester.widget<AnimatedContainer>(
      find
          .ancestor(
            of: find.text(headline),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    return (box.decoration as BoxDecoration?)?.color;
  }

  group("on Teams' bell (NOTIF-11)", () {
    testWidgets('an email that failed is listed under BattlePlan admin with '
        "the mail icon and its whole line, among the teams' news", (
      tester,
    ) async {
      await start(tester, size: const Size(402, 874), textScale: 1.35);
      await go(tester, '/notifications');
      expect(find.text('BattlePlan admin'), findsNWidgets(2));
      expect(find.text('Thunder'), findsOneWidget);
      // Why it failed is the end of the line: none of it is cut.
      for (final line in [failedLine, moreLine]) {
        final text = tester.widget<Text>(find.text(line));
        expect(text.maxLines, isNull, reason: line);
        expect(text.overflow, isNull, reason: line);
        final item = find.ancestor(
          of: find.text(line),
          matching: find.byType(ListTile),
        );
        expect(
          find.descendant(of: item, matching: find.byIcon(AppIcons.email)),
          findsOneWidget,
          reason: line,
        );
      }
      // A team's news is still cut at two lines.
      final reply = tester.widget<Text>(
        find.textContaining('Sam replied to you'),
      );
      expect(reply.maxLines, 2);
      expect(reply.overflow, TextOverflow.ellipsis);
    });

    testWidgets('its whole line shows on a 320-point phone at twice the text '
        'size', (tester) async {
      await start(tester, size: const Size(320, 640), textScale: 2);
      await go(tester, '/notifications');
      final line = tester.getSize(find.text(failedLine));
      // Ten lines or so of it, in the row's width.
      expect(line.height, greaterThan(200));
      expect(line.width, lessThan(320));
    });

    testWidgets("a team's own bell doesn't list it", (tester) async {
      await start(tester);
      await go(tester, '/g/a/activity');
      expect(find.textContaining('Sam replied to you'), findsOneWidget);
      expect(find.text(failedLine), findsNothing);
      expect(find.text(moreLine), findsNothing);
      expect(find.text('BattlePlan admin'), findsNothing);
    });

    testWidgets('a tap opens Email problems at that failure, marked read, '
        'its row tinted once', (tester) async {
      final (_, notifications) = await start(tester);
      await go(tester, '/notifications');
      await tester.tap(find.text(failedLine));
      await opened(tester);
      expect(path(tester), '/admin/email-problems?id=f1');
      expect(notifications.markedRead, ['n2']);
      final well = GumdropColors.of(
        tester.element(find.text('Setup email · Pat Lee')),
      ).well;
      expect(tintOf(tester, 'Setup email · Pat Lee'), well);
      // Only the one it opened.
      expect(tintOf(tester, 'Setup email · Nia Cole')?.a, 0);
      // It fades after a few seconds, and doesn't come back.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(tintOf(tester, 'Setup email · Pat Lee')?.a, 0);
      // Back returns to the notifications.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(path(tester), '/notifications');
    });

    testWidgets('the one that stands for the rest opens the page with no row '
        'tinted', (tester) async {
      await start(tester);
      await go(tester, '/notifications');
      await tester.tap(find.text(moreLine));
      await tester.pumpAndSettle();
      expect(path(tester), '/admin/email-problems');
      for (final f in ['Setup email · Pat Lee', 'Setup email · Nia Cole']) {
        expect(tintOf(tester, f)?.a, 0);
      }
    });

    testWidgets("someone who isn't a super admin is kept out of the page", (
      tester,
    ) async {
      // It's never sent to them; a made-up one still opens nothing.
      await start(tester, user: coach);
      await go(tester, '/notifications');
      await tester.tap(find.text(failedLine));
      await tester.pumpAndSettle();
      expect(find.text('Email problems'), findsNothing);
      expect(find.text('Setup email · Pat Lee'), findsNothing);
      expect(path(tester), isNot(startsWith('/admin')));
    });

    test("a notification may open the Super Admin Panel's pages, and "
        'nowhere outside the app', () {
      expect(isAllowedNotificationRoute('/admin/email-problems'), isTrue);
      expect(isAllowedNotificationRoute('/admin/email-problems?id=f1'), isTrue);
      // The panel's front page isn't a notification's.
      expect(isAllowedNotificationRoute('/admin'), isFalse);
      expect(isAllowedNotificationRoute('//admin/email-problems'), isFalse);
      expect(
        isAllowedNotificationRoute('https://x.test/admin/email-problems'),
        isFalse,
      );
      expect(isAllowedNotificationRoute('/administrator/x'), isFalse);
      // One with no team is no team's chat, so its banner always shows.
      expect(isTeamChatPath('/g/a/chat', ''), isFalse);
      expect(isTeamTabRoute('/admin/email-problems?id=f1'), isFalse);
    });
  });

  group('Email problems (ADMIN-14)', () {
    testWidgets('lists each failure newest first: what and who, the address '
        'with the team and who caused it, the error with its code, and '
        'when', (tester) async {
      await start(tester);
      await go(tester, '/admin/email-problems');
      expect(find.text('Email problems'), findsOneWidget);
      final lines = [
        (
          'Setup email · Pat Lee',
          'pat@example.com · Thunder · from Sam Rivera',
          '$limit  429',
          '6m',
        ),
        (
          'Setup email · Nia Cole',
          'nia@example.com · Thunder · from Sam Rivera',
          "Firebase won't make sign-in links. Email link sign-in is off in "
              'Firebase Authentication.  auth/operation-not-allowed',
          '55m',
        ),
        // No account, so the address is who, and isn't said twice.
        (
          'Invite · kim@example.com',
          'Lightning · from Jo Park',
          'The provider rejected this address.  422',
          '3h',
        ),
        // Nothing but the address is known, and there's no code.
        (
          'Password reset email · Max Ortiz',
          'max@example.com',
          "Couldn't reach the email provider.",
          '2d',
        ),
      ];
      double? above;
      for (final (headline, about, error, age) in lines) {
        final r = row(headline);
        expect(r, findsOneWidget, reason: headline);
        Finder inRow(Finder f) => find.descendant(of: r, matching: f);
        expect(inRow(find.text(about)), findsOneWidget, reason: headline);
        expect(
          inRow(find.text(error, findRichText: true)),
          findsOneWidget,
          reason: headline,
        );
        expect(inRow(find.text(age)), findsOneWidget, reason: headline);
        // The time is at the end of the first line.
        expect(
          tester.getRect(inRow(find.text(age))).right,
          greaterThan(tester.getRect(find.text(headline)).right),
        );
        final top = tester.getRect(r).top;
        if (above != null) expect(top, greaterThan(above), reason: headline);
        above = top;
      }
      // Plain rows between hairlines: one between each two.
      expect(find.byType(Divider), findsNWidgets(3));
    });

    testWidgets('a row is one button a screen reader hears whole', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await start(tester);
      await go(tester, '/admin/email-problems');
      final node = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Setup email · Pat Lee')),
      );
      expect(
        node.label,
        'Setup email · Pat Lee, pat@example.com · Thunder · from Sam Rivera, '
        '$limit, Code 429, 6m',
      );
      expect(node.hint, 'Shows the details');
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      // No code: none is read.
      expect(
        tester
            .getSemantics(
              find.bySemanticsLabel(RegExp('^Password reset email')),
            )
            .label,
        'Password reset email · Max Ortiz, max@example.com, '
        "Couldn't reach the email provider., 2d",
      );
      expect(
        tester.getSize(row('Setup email · Pat Lee')).height,
        greaterThan(48),
      );
      handle.dispose();
    });

    testWidgets('a row opens its details: who, the team, who caused it, '
        'when, and the whole error', (tester) async {
      await start(tester);
      await go(tester, '/admin/email-problems');
      await tester.tap(find.text('Setup email · Nia Cole'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('Setup email · Nia Cole'), findsOneWidget);
      for (final (label, value) in [
        ('To', 'nia@example.com'),
        ('Team', 'Thunder'),
        ('From', 'Sam Rivera'),
      ]) {
        expect(inSheet(label), findsOneWidget);
        expect(inSheet(value), findsOneWidget);
        expect(
          tester.getRect(inSheet(value)).top,
          greaterThan(tester.getRect(inSheet(label)).top),
        );
      }
      expect(inSheet('When'), findsOneWidget);
      expect(inSheet('Error'), findsOneWidget);
      expect(
        inSheet(
          "Firebase won't make sign-in links. Email link sign-in is off in "
          'Firebase Authentication.',
        ),
        findsOneWidget,
      );
      expect(inSheet('Code auth/operation-not-allowed'), findsOneWidget);
      expect(inSheet('OPERATION_NOT_ALLOWED'), findsOneWidget);
      for (final b in ['Open person', 'Open team', 'Copy details']) {
        expect(inSheet(b), findsOneWidget);
      }
    });

    testWidgets("leaves out what isn't known: no team or sender line, no "
        'code, and no button to a person or team', (tester) async {
      await start(tester);
      await go(tester, '/admin/email-problems');
      await tester.tap(find.text('Password reset email · Max Ortiz'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('Team'), findsNothing);
      expect(inSheet('From'), findsNothing);
      expect(inSheet('The provider gave no message.'), findsOneWidget);
      expect(find.textContaining('Code '), findsNothing);
      // They have an account, so their page is a tap away; no team is.
      expect(inSheet('Open person'), findsOneWidget);
      expect(inSheet('Open team'), findsNothing);
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      // An invite to someone with no account: the team, and no person.
      await tester.tap(find.text('Invite · kim@example.com'));
      await tester.pumpAndSettle();
      expect(inSheet('Open person'), findsNothing);
      expect(inSheet('Open team'), findsOneWidget);
    });

    testWidgets('Open person and Open team go to their pages in the panel, '
        'and Back returns', (tester) async {
      await start(tester);
      await go(tester, '/admin/email-problems');
      await tester.tap(find.text('Setup email · Pat Lee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open person'));
      await tester.pumpAndSettle();
      expect(path(tester), '/admin/users/pat');
      expect(find.byType(BottomSheet), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(path(tester), '/admin/email-problems');
      await tester.tap(find.text('Setup email · Pat Lee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open team'));
      await tester.pumpAndSettle();
      expect(path(tester), '/admin/teams/a');
    });

    testWidgets('Copy details copies all of it, closes the details, and says '
        'so', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await start(tester);
      await go(tester, '/admin/email-problems');
      await tester.tap(find.text('Invite · kim@example.com'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy details'));
      await tester.pumpAndSettle();
      final lines = copied!.split('\n');
      expect(lines.take(4), [
        'Invite · kim@example.com',
        'To: kim@example.com',
        'Team: Lightning',
        'From: Jo Park',
      ]);
      expect(lines[4], startsWith('When: '));
      expect(lines.skip(5), [
        'Error: The provider rejected this address.',
        'Code 422',
        '{"name":"validation_error","message":"Invalid `to` field."}',
      ]);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Copied.'), findsOneWidget);
    });

    testWidgets('on a wide screen the details drop down under the row, and '
        'the section sits after Reports on the rail', (tester) async {
      await start(tester, size: const Size(1280, 720));
      await go(tester, '/admin/email-problems');
      // Ten sections on a short window: nothing overflows (an overflow
      // fails the test), and the rail can scroll.
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.scrollable, isTrue);
      expect(rail.selectedIndex, AdminSection.emailProblems.index);
      double top(String label) => tester
          .getRect(
            find.descendant(
              of: find.byType(NavigationRail),
              matching: find.text(label),
            ),
          )
          .top;
      expect(top('Email problems'), greaterThan(top('Reports')));
      expect(top('Email problems'), lessThan(top('Audit log')));
      await tester.tap(find.text('Setup email · Nia Cole'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Copy details'), findsOneWidget);
      // Under its row.
      expect(
        tester.getRect(find.text('Copy details')).top,
        greaterThan(tester.getRect(row('Setup email · Nia Cole')).bottom),
      );
    });

    testWidgets('on a phone the section is in the menu after Reports', (
      tester,
    ) async {
      await start(tester);
      await go(tester, '/admin');
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      Finder inMenu(String label) => find.descendant(
        of: find.byType(NavigationDrawer),
        matching: find.text(label),
      );
      expect(
        tester.getRect(inMenu('Email problems')).top,
        greaterThan(tester.getRect(inMenu('Reports')).top),
      );
      expect(
        tester.getRect(inMenu('Email problems')).top,
        lessThan(tester.getRect(inMenu('Audit log')).top),
      );
      await tester.tap(inMenu('Email problems'));
      await tester.pumpAndSettle();
      expect(path(tester), '/admin/email-problems');
    });

    testWidgets('with none, says so', (tester) async {
      await start(tester, problems: []);
      await go(tester, '/admin/email-problems');
      expect(find.byType(EmptyState), findsOneWidget);
      expect(
        find.text('No email problems in the last 90 days.'),
        findsOneWidget,
      );
    });

    testWidgets('shows placeholder rows while it loads, never a spinner', (
      tester,
    ) async {
      final (admin, _) = await start(tester);
      admin.emailProblemsGate = Completer<void>();
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/email-problems');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SkeletonList), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      admin.emailProblemsGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(SkeletonList), findsNothing);
      expect(find.text('Setup email · Pat Lee'), findsOneWidget);
    });

    testWidgets('reads 30 at a time, and Load more brings the rest', (
      tester,
    ) async {
      final (admin, _) = await start(
        tester,
        size: const Size(390, 6000),
        problems: [...four(), ...older(30)],
      );
      await go(tester, '/admin/email-problems');
      expect(find.textContaining(' · Person '), findsNWidgets(26));
      expect(find.text('Added to team email · Person 26'), findsNothing);
      final reads = admin.reads;
      await tester.ensureVisible(find.text('Load more'));
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(admin.reads, reads + 1);
      expect(find.textContaining(' · Person '), findsNWidgets(30));
      expect(find.text('Added to team email · Person 29'), findsOneWidget);
      // That was the last of them.
      expect(find.text('Load more'), findsNothing);
    });

    testWidgets('a failure opened from a notification that is past the first '
        'page is read on its own, shown first and tinted, and listed once', (
      tester,
    ) async {
      final (admin, _) = await start(
        tester,
        size: const Size(390, 6000),
        problems: [...four(), ...older(30)],
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/email-problems?id=old28');
      await opened(tester);
      const first = 'Added to team email · Person 28';
      expect(find.text(first), findsOneWidget);
      expect(
        tester.getRect(find.text(first)).top,
        lessThan(tester.getRect(find.text('Setup email · Pat Lee')).top),
      );
      expect(tintOf(tester, first)?.a, greaterThan(0));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      // Its place in the list doesn't repeat it.
      await tester.ensureVisible(find.text('Load more'));
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(find.text(first), findsOneWidget);
      expect(find.text('Added to team email · Person 29'), findsOneWidget);
      // One read for it, beside the list's two.
      expect(admin.reads, greaterThanOrEqualTo(3));
    });

    testWidgets('one that is gone (kept 90 days) opens the page as it is', (
      tester,
    ) async {
      await start(tester);
      await go(tester, '/admin/email-problems?id=gone');
      expect(find.text('Setup email · Pat Lee'), findsOneWidget);
      expect(tintOf(tester, 'Setup email · Pat Lee')?.a, 0);
    });

    testWidgets('a read that fails can be tried again', (tester) async {
      final (admin, _) = await start(tester);
      admin.readFailures = 1 << 30;
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/email-problems');
      // The read is tried a few times, further apart each time, before
      // the page gives up.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(seconds: 7));
      }
      await tester.pumpAndSettle();
      expect(find.byType(LoadError), findsOneWidget);
      expect(find.text('Setup email · Pat Lee'), findsNothing);
      admin.readFailures = 0;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(LoadError), findsNothing);
      expect(find.text('Setup email · Pat Lee'), findsOneWidget);
    });

    for (final (name, size, scale) in [
      ('a 320-point phone at twice the text size', const Size(320, 640), 2.0),
      ("the owner's phone, text at 1.35", const Size(402, 874), 1.35),
      ('a 360-point phone', const Size(360, 740), 1.0),
    ]) {
      testWidgets("fits $name: the page and a row's details", (tester) async {
        // An overflow fails the test.
        await start(tester, size: size, textScale: scale);
        await go(tester, '/admin/email-problems');
        await tester.ensureVisible(find.text('Setup email · Nia Cole'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Setup email · Nia Cole'));
        await tester.pumpAndSettle();
        // Every button can be scrolled to and is tall enough to tap.
        for (final b in ['Open person', 'Open team', 'Copy details']) {
          await tester.ensureVisible(find.text(b));
          await tester.pumpAndSettle();
          final button = find.ancestor(
            of: find.text(b),
            matching: find.byType(OutlinedButton),
          );
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        }
      });
    }
  });

  group('the Dashboard (ADMIN-1)', () {
    testWidgets("counts the last 7 days' email problems in a tile that "
        'opens the page', (tester) async {
      await start(tester, size: const Size(390, 2400));
      await go(tester, '/admin');
      final tile = find.ancestor(
        of: find.text('Email problems (7 days)'),
        matching: find.byType(InkWell),
      );
      expect(tile, findsOneWidget);
      expect(
        find.descendant(of: tile, matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.text("Emails that didn't send"),
        ),
        findsOneWidget,
      );
      // Next to Open reports: right under it on a phone.
      expect(
        tester.getRect(find.text('Email problems (7 days)')).top,
        greaterThan(tester.getRect(find.text('Open reports')).top),
      );
      await tester.tap(find.text('Email problems (7 days)'));
      await tester.pumpAndSettle();
      expect(path(tester), '/admin/email-problems');
    });

    testWidgets('says None failed at 0', (tester) async {
      await start(tester, size: const Size(390, 2400), problems7: 0);
      await go(tester, '/admin');
      final tile = find.ancestor(
        of: find.text('Email problems (7 days)'),
        matching: find.byType(InkWell),
      );
      expect(
        find.descendant(of: tile, matching: find.text('0')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.text('None failed')),
        findsOneWidget,
      );
    });
  });
}
