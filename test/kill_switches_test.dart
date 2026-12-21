// The Super Admin Panel's Kill switches (#206, ADMIN-20; the owner
// 2026-12-21: "add a kill switch section to the super admin panel that
// allows a super admin to disable push notifications globally. I would like
// individual kill switch toggles for the following", and then "add kill
// switches for each login type supported, instead of a single disable
// logins switch (google, apple, internal)"): the page with a switch for
// each, and the app saying what's turned off where people meet it, before
// the server refuses: a sign-in turned away, a closed conversation, photos,
// place search, and the refusals from joining and adding people.
import 'dart:async';
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/features/groups/groups.dart' show describeAddProblem;
import 'package:battleplan/features/groups/presentation/join_screen.dart'
    show inviteProblemMessage;
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart';

/// Switches on as of a morning, by Bea Boss.
Map<KillSwitch, KillSwitchState> _on(Iterable<KillSwitch> which) => {
  for (final w in which)
    w: KillSwitchState(since: DateTime(2026, 12, 21, 9, 5), by: 'boss'),
};

void main() {
  final l10n = AppLocalizationsEn();

  group('the switches', () {
    test('pushes, emails and Google Maps stop super admins too; the rest '
        "don't", () {
      final all = _on(KillSwitch.values);
      for (final which in KillSwitch.values) {
        expect(switchStops(all, which, superAdmin: false), isTrue);
        expect(
          switchStops(all, which, superAdmin: true),
          stopsEveryone.contains(which),
          reason: which.value,
        );
        expect(switchStops(const {}, which, superAdmin: false), isFalse);
      }
      expect(stopsEveryone, {
        KillSwitch.pushes,
        KillSwitch.emails,
        KillSwitch.maps,
      });
    });

    test("reads the server's refusals as the switch that made them", () {
      expect(killSwitchCodes.keys.toSet(), KillSwitch.values.toSet());
      expect(
        killSwitchCodes.values.toSet(),
        hasLength(KillSwitch.values.length),
      );
      for (final MapEntry(:key, :value) in killSwitchCodes.entries) {
        expect(killSwitchForCode(value), key);
        expect(switchedOffFrom(value)?.which, key);
      }
      expect(switchedOffFrom('uploads-off')?.code, 'switchedOff');
      expect(switchedOffFrom('email-not-verified'), isNull);
      expect(switchedOffFrom(null), isNull);
    });

    test('each way of signing in has its own switch', () {
      expect(loginSwitchFor('google.com'), KillSwitch.googleLogins);
      expect(loginSwitchFor('apple.com'), KillSwitch.appleLogins);
      // Email is BattlePlan's own accounts: a password, or a link.
      expect(loginSwitchFor('password'), KillSwitch.emailLogins);
      expect(loginSwitchFor('emailLink'), KillSwitch.emailLogins);
      expect(loginSwitchFor('custom'), isNull);
      expect(loginSwitchFor(null), isNull);
    });

    test('each says what is off, for now, and never names a kill switch', () {
      final said = {
        for (final which in KillSwitch.values)
          which: switchedOffText(l10n, which),
      };
      expect(said.values.toSet(), hasLength(KillSwitch.values.length));
      for (final text in said.values) {
        expect(text.toLowerCase(), isNot(contains('kill')));
        expect(text.toLowerCase(), isNot(contains('admin')));
      }
      // Team creation's is the one the server's refusal always had.
      expect(said[KillSwitch.teamCreation], l10n.createTeamTurnedOff);
    });

    test('reads config/app, with the older team creation setting', () {
      final at = DateTime.utc(2026, 12, 21);
      DateTime? date(Object? v) => v is DateTime ? v : null;
      expect(
        killSwitchesFromConfig(
          {
            'maps': {'since': at, 'by': 'boss'},
            'emails': <String, Object?>{'by': 7},
            'logins': {'since': at},
            'uploads': 'yes',
          },
          date: date,
          allowUserGroupCreation: true,
        ),
        {
          KillSwitch.maps: KillSwitchState(since: at, by: 'boss'),
          KillSwitch.emails: const KillSwitchState(),
        },
      );
      expect(killSwitchesFromConfig(null, date: date), isEmpty);
      expect(
        killSwitchesFromConfig(null, date: date, allowUserGroupCreation: false),
        {KillSwitch.teamCreation: const KillSwitchState()},
      );
    });
  });

  group('the Kill switches page', () {
    Future<FakeAdminRepository> open(
      WidgetTester tester, {
      AppConfig config = const AppConfig(),
      Size size = const Size(1280, 2400),
    }) async {
      final admin = FakeAdminRepository(config: config);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: boss),
        admin: admin,
        groupRepo: FakeGroupRepository({'a': testGroup('a', 'Thunder')}),
        memberRepo: FakeMemberRepository([
          testMembership('a', boss.uid, role: MemberRole.owner),
        ]),
        size: size,
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/kill-switches');
      await tester.pumpAndSettle();
      return admin;
    }

    Finder tile(KillSwitch which) =>
        find.byKey(ValueKey('kill-${which.value}'));

    testWidgets('lists a switch for each, in three groups, all off', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Kill switches'), findsWidgets);
      for (final group in [
        'What BattlePlan sends',
        'Accounts and sign-in',
        'Teams, messages and files',
      ]) {
        expect(find.text(group), findsOneWidget);
      }
      // The owner's own words, with sign-in split three ways.
      for (final (which, name) in [
        (KillSwitch.pushes, 'Disable push notifications globally'),
        (KillSwitch.emails, 'Disable outbound emails'),
        (KillSwitch.teamCreation, 'Disable new team/group creations'),
        (KillSwitch.privateMessages, 'Disable new private messages'),
        (KillSwitch.signups, 'Disable new user signups'),
        (KillSwitch.googleLogins, 'Disable Google sign-in'),
        (KillSwitch.appleLogins, 'Disable Apple sign-in'),
        (KillSwitch.emailLogins, 'Disable email sign-in'),
        (KillSwitch.teamJoins, 'Disable new users from being added to teams'),
        (KillSwitch.uploads, 'Disable file uploads'),
        (KillSwitch.maps, 'Disable Google Maps integration'),
      ]) {
        await tester.ensureVisible(tile(which));
        expect(
          find.descendant(of: tile(which), matching: find.text(name)),
          findsOneWidget,
        );
        expect(tester.widget<SwitchListTile>(tile(which)).value, isFalse);
      }
      expect(find.textContaining('On since'), findsNothing);
      // The section is in the panel's menu, chosen.
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.selectedIndex, AdminSection.killSwitches.index);
      expect(find.byIcon(AppIcons.killSwitches), findsOneWidget);
    });

    testWidgets('turning one on asks first; off goes at once', (tester) async {
      final admin = await open(tester);
      admin.killSwitchTeams = 12;
      await tester.ensureVisible(tile(KillSwitch.uploads));
      await tester.tap(tile(KillSwitch.uploads));
      await tester.pumpAndSettle();
      expect(find.text('Disable file uploads?'), findsOneWidget);
      expect(
        find.textContaining('and lasts until you turn it off here'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);
      expect(
        tester.widget<SwitchListTile>(tile(KillSwitch.uploads)).value,
        isFalse,
      );

      await tester.tap(tile(KillSwitch.uploads));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Turn on'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['killSwitch uploads on']);
      expect(
        find.text(
          'Turned on: Disable file uploads. 12 teams and conversations '
          'updated.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<SwitchListTile>(tile(KillSwitch.uploads)).value,
        isTrue,
      );
      // When, and that it was me.
      expect(
        find.descendant(
          of: tile(KillSwitch.uploads),
          matching: find.textContaining(RegExp(r'^On since .*, by you$')),
        ),
        findsOneWidget,
      );

      admin.killSwitchTeams = 0;
      await tester.tap(tile(KillSwitch.uploads));
      await tester.pumpAndSettle();
      expect(find.text('Disable file uploads?'), findsNothing);
      expect(admin.calls.last, 'killSwitch uploads off');
      expect(find.text('Turned off: Disable file uploads.'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(tile(KillSwitch.uploads)).value,
        isFalse,
      );
    });

    testWidgets('one on from before shows when, and one from the older '
        'setting shows just that it is on', (tester) async {
      await open(
        tester,
        config: AppConfig(
          killSwitches: {
            ..._on([KillSwitch.maps]),
            KillSwitch.teamCreation: const KillSwitchState(),
          },
        ),
      );
      await tester.ensureVisible(tile(KillSwitch.maps));
      expect(
        tester.widget<SwitchListTile>(tile(KillSwitch.maps)).value,
        isTrue,
      );
      expect(
        find.descendant(
          of: tile(KillSwitch.maps),
          matching: find.textContaining('On since Dec 21, 2026'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile(KillSwitch.teamCreation),
          matching: find.text('On'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a refused switch says why and stays as it was', (
      tester,
    ) async {
      final admin = await open(tester)
        ..failWith = const PermissionDenied('not-super-admin');
      await tester.ensureVisible(tile(KillSwitch.maps));
      await tester.tap(tile(KillSwitch.maps));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Turn on'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);
      expect(
        tester.widget<SwitchListTile>(tile(KillSwitch.maps)).value,
        isFalse,
      );
      expect(find.textContaining('Turned on'), findsNothing);
    });

    testWidgets('Platform settings sends team creation here', (tester) async {
      await open(tester);
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/settings');
      await tester.pumpAndSettle();
      expect(find.text('Anyone can create teams'), findsNothing);
      expect(find.textContaining('is in Kill switches now'), findsOneWidget);
    });
  });

  group('where people meet them', () {
    testWidgets('a sign-in turned away signs out and says why, until the '
        'next try', (tester) async {
      final users = FakeUserRepository()
        ..turnAway = switchedOffFrom('google-logins-off');
      final auth = FakeAuthRepository(user: coach);
      await pumpApp(tester, auth: auth, users: users);
      await tester.pumpAndSettle();
      expect(auth.log, contains('auth signOut'));
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(
        find.text(
          'Signing in with Google is turned off for now. Try another way to '
          'sign in, or try again later.',
        ),
        findsOneWidget,
      );
      // Trying again clears it; this time the server lets it through.
      users.turnAway = null;
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('turned-away')), findsNothing);
      expect(find.text('Continue with Google'), findsNothing);
    });

    testWidgets('a new account turned away says new accounts are off', (
      tester,
    ) async {
      final users = FakeUserRepository()
        ..turnAway = switchedOffFrom('signups-off');
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        users: users,
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          "New accounts can't be made right now. Please try again later.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('private messages off: a conversation can be read, not '
        'written in', (tester) async {
      final id = FakeGroupRepository.directId('coach', 'sam');
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'a': testGroup('a', 'Thunder'),
          id: testDirectChat(id, {'coach': 'Coach Lee', 'sam': 'Sam Rivera'}),
        },
        memberRepo: FakeMemberRepository([
          testMembership('a', 'coach', role: MemberRole.owner),
          testMembership('a', 'sam', name: 'Sam Rivera'),
          testParticipant(id, 'coach', 'sam', name: 'Coach Lee'),
          testParticipant(id, 'sam', 'coach', name: 'Sam Rivera'),
        ]),
        admin: FakeAdminRepository(
          config: AppConfig(killSwitches: _on([KillSwitch.privateMessages])),
        ),
        size: phoneSize,
      );
      unawaited(
        GoRouter.of(tester.element(find.byType(Navigator).first))
            .push('/messages/$id'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Private messages are turned off for now. You can still read this '
          'conversation.',
        ),
        findsOneWidget,
      );
      expect(find.text('Message Sam Rivera…'), findsNothing);
      // The team's own chat isn't a private message.
      GoRouter.of(tester.element(find.byType(Navigator).first)).go('/g/a/chat');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('private-messages-off')), findsNothing);
      expect(find.text('Message Thunder…'), findsOneWidget);
    });

    testWidgets('Message says private messages are off when the server '
        'refuses a new conversation', (tester) async {
      final groups = FakeGroupRepository({'a': testGroup('a', 'Thunder')})
        ..openDirectFailure = switchedOffFrom('private-messages-off');
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groupRepo: groups,
        memberRepo: FakeMemberRepository([
          testMembership('a', 'coach', role: MemberRole.owner),
          testMembership('a', 'sam', name: 'Sam Rivera'),
        ]),
        size: phoneSize,
      );
      unawaited(
        GoRouter.of(tester.element(find.byType(Navigator).first))
            .push('/people/sam?team=a'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Message'));
      await tester.pumpAndSettle();
      expect(find.text('Private messages are turned off for now.'), findsOne);
    });

    testWidgets('uploads off: photos say so instead of opening the picker', (
      tester,
    ) async {
      final picker = FakePhotoPicker([
        (bytes: Uint8List(4), contentType: 'image/jpeg'),
      ]);
      final repo = FakeMessageRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
        messageRepo: repo,
        photoPicker: picker,
        admin: FakeAdminRepository(
          config: AppConfig(killSwitches: _on([KillSwitch.uploads])),
        ),
      );
      await tester.tap(find.byTooltip('Add photos or a poll'));
      await tester.pumpAndSettle();
      // Polls still work.
      expect(find.text('Create poll'), findsOneWidget);
      await tester.tap(find.text('Photo library'));
      await tester.pumpAndSettle();
      expect(find.text('Uploads are turned off for now.'), findsOneWidget);
      expect(picker.opened, 0);
      expect(repo.photoBatches, isEmpty);
    });

    testWidgets('Google Maps off: no place search on the event form, for '
        'super admins too', (tester) async {
      for (final user in [coach, boss]) {
        await pumpTeam(
          tester,
          scheme: TeamScheme.light,
          user: user,
          placeSearch: FakePlaceSearchRepository(const []),
          overrides: [
            appConfigProvider.overrideWith(
              (ref) =>
                  Stream.value(AppConfig(killSwitches: _on([KillSwitch.maps]))),
            ),
          ],
        );
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('New event'));
        await tester.pumpAndSettle();
        expect(find.text('Find on Google Maps'), findsNothing);
        // The place's own name and address are still there.
        expect(find.text('Place name'), findsOneWidget);
      }
    });

    test('joining and adding people say nobody new can join', () {
      expect(
        inviteProblemMessage(l10n, switchedOffFrom('joins-off')!),
        'Nobody new can join a team right now. Please try again later.',
      );
      expect(
        describeAddProblem(l10n, 'lee@example.com (joins-off)'),
        'lee@example.com: nobody new can join a team right now',
      );
      expect(
        describeAddProblem(l10n, 'lee@example.com (signups-off)'),
        "lee@example.com: new accounts can't be made right now",
      );
    });
  });
}
