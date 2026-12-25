import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/links.dart';
import 'package:battleplan/core/live_pages.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/app_store_badge.dart';
import 'package:battleplan/core/widgets/google_play_badge.dart';
import 'package:battleplan/core/widgets/team_badge.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/application/providers.dart'
    show inviteRepositoryProvider;
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/invite.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/presentation/create_team_screen.dart';
import 'package:battleplan/features/groups/presentation/join_screen.dart';
import 'package:battleplan/features/groups/presentation/results_screen.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/domain/roster_parser.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

// Teams, roster, players and guardians, and invites: TEAM-1, TEAM-3,
// TEAM-5, TEAM-7, PLAYER-1, PLAYER-2, INV-2, INV-5, INV-7.
/// An email address as a person's card shows it, with a place to wrap
/// after the @ (TEAM-10, TEAM-3).
Finder cardEmail(String email) => find.text(email.replaceFirst('@', '@\u200B'));

void main() {
  const coach = AuthUser(
    uid: 'coach',
    email: 'coach@example.com',
    emailVerified: true,
  );

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
  }

  /// Opens [path] over the current screen, as the app's buttons do.
  Future<void> push(WidgetTester tester, String path) async {
    unawaited(
      GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path),
    );
    await tester.pumpAndSettle();
  }

  // One team type: any team has players (§6.3).
  final youth = {'y': testGroup('y', 'Lightning U10')};
  const emma = Player(
    id: PlayerId('emma'),
    groupId: GroupId('y'),
    displayName: 'Emma Rodriguez',
    jerseyNumber: '7',
  );
  GuardianLink link(String uid) => GuardianLink(
    playerId: emma.id,
    groupId: const GroupId('y'),
    uid: UserId(uid),
  );

  group('create a team (TEAM-1)', () {
    testWidgets('with a logo and no color', (tester) async {
      final groupRepo = FakeGroupRepository({});
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groupRepo: groupRepo,
        photoPicker: FakePhotoPicker()..profilePhoto = tinyPng,
      );
      await tester.tap(find.text('Create a Team'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Thunder');
      await pickSport(tester, 'Soccer');
      await tester.tap(find.text('Add logo'));
      await tester.pumpAndSettle();
      expect(find.text('Change logo'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('No color'));
      await tester.pump();
      final create = find.widgetWithText(FilledButton, 'Create a Team');
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(groupRepo.created, ['Thunder']);
      expect(groupRepo.groups.values.single.sport, Sport.soccer);
      // There's no team type to pick (TEAM-1).
      expect(find.text('Team type'), findsNothing);
      expect(groupRepo.createdColors, [null]);
      expect(groupRepo.logosUploaded, 1);
    });

    testWidgets('the sport starts at Choose a sport, and Create asks for '
        'one (#21)', (tester) async {
      final groupRepo = FakeGroupRepository({});
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groupRepo: groupRepo,
      );
      await tester.tap(find.text('Create a Team'));
      await tester.pumpAndSettle();
      // Not Baseball any more: a coach who missed the box got a baseball
      // diamond in Plays.
      expect(find.text('Choose a sport'), findsOneWidget);
      expect(find.text('Baseball'), findsNothing);
      await tester.enterText(find.byType(TextFormField).first, 'Hawks');
      final create = find.widgetWithText(FilledButton, 'Create a Team');
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(groupRepo.created, isEmpty);
      const required = "Choose your team's sport.";
      expect(find.text(required), findsOneWidget);
      // Picking one takes the error away at once.
      await pickSport(tester, 'Volleyball');
      expect(find.text(required), findsNothing);
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(groupRepo.created, ['Hawks']);
      expect(groupRepo.groups.values.single.sport, Sport.volleyball);
    });

    testWidgets('a color by default, and no logo unless one is added', (
      tester,
    ) async {
      final groupRepo = FakeGroupRepository({});
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groupRepo: groupRepo,
      );
      await tester.tap(find.text('Create a Team'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Hawks');
      await pickSport(tester, 'Hockey');
      final create = find.widgetWithText(FilledButton, 'Create a Team');
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(groupRepo.createdColors, ['#2F5BEA']);
      expect(groupRepo.logosUploaded, 0);
    });

    testWidgets('a create stuck on its way says so after 30 seconds, and '
        'trying again makes one team', (tester) async {
      final groupRepo = FakeGroupRepository({})..createHangs = true;
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groupRepo: groupRepo,
      );
      await tester.tap(find.text('Create a Team'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Hawks');
      await pickSport(tester, 'Hockey');
      final create = find.widgetWithText(FilledButton, 'Create a Team');
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pump();
      expect(tester.widget<FilledButton>(create).onPressed, isNull);
      await tester.pump(const Duration(seconds: 31));
      await tester.pump();
      expect(
        find.text(
          "Couldn't create the team. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isA<TimeoutException>());
      // The retry is the same attempt: had the stuck request arrived, the
      // server would hand back the team it made instead of a second one.
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(groupRepo.created, ['Hawks']);
      expect(groupRepo.createRequests, hasLength(1));
      expect(find.byType(CreateTeamScreen), findsNothing);
    });
  });

  group('team settings (TEAM-5)', () {
    Future<FakeGroupRepository> openSettings(WidgetTester tester) async {
      final groupRepo = FakeGroupRepository({
        'a': testGroup('a', 'Thunder').copyWith(timeZone: 'America/Denver'),
      });
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groupRepo: groupRepo,
        memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
      );
      await go(tester, '/g/a/settings');
      return groupRepo;
    }

    testWidgets('the time zone can be changed', (tester) async {
      final groupRepo = await openSettings(tester);
      // By the name people know it by; the ID is what's saved.
      await tester.tap(find.text('Mountain Time (Denver)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'central');
      await tester.pumpAndSettle();
      expect(find.text('Mountain Time (Denver)'), findsOneWidget);
      await tester.tap(find.text('Central Time (Chicago)'));
      await tester.pumpAndSettle();
      expect(groupRepo.updates, contains('timeZone America/Chicago'));
    });
  });

  group('the invite link (INV-2, §3)', () {
    Future<FakeInviteRepository> openInvite(WidgetTester tester) async {
      final invites = FakeInviteRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach', role: MemberRole.owner)],
        invites: invites,
      );
      await openTeamTab(tester);
      await tester.tap(find.text('Invite'));
      await tester.pumpAndSettle();
      return invites;
    }

    /// The link's settings are in a sheet behind Link settings (#16).
    Future<void> openLinkSettings(WidgetTester tester) async {
      final row = find.text('Link settings');
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    testWidgets('admins set expiry and uses on the link people have', (
      tester,
    ) async {
      final invites = await openInvite(tester);
      await openLinkSettings(tester);
      await tester.tap(find.text('Expiry and uses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Never'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('After 7 days').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '20');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(invites.expiry, InviteExpiry.sevenDays);
      expect(invites.maxUses, 20);
      expect(invites.resets, 0);
      // Same code: the link and QR already shared still work.
      expect(find.text('K7XP-M2QR'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Used 0 of 20 times'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('Used 0 of 20 times'), findsOneWidget);
    });

    testWidgets('admins turn the link off, and turn a new one on', (
      tester,
    ) async {
      final invites = await openInvite(tester);
      await openLinkSettings(tester);
      await tester.tap(find.text('Turn off link'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Turn off link'));
      await tester.pumpAndSettle();
      expect(invites.linkOff, isTrue);
      expect(
        find.text("The team's invite link is turned off."),
        findsOneWidget,
      );
      expect(find.text('K7XP-M2QR'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Turn on a new link'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Turn on a new link').last,
      );
      await tester.pumpAndSettle();
      expect(invites.linkOff, isFalse);
      expect(invites.resets, 1);
      expect(find.text('NEWC-QDE2'), findsOneWidget);
    });

    testWidgets("members see that it's off, without the switch", (
      tester,
    ) async {
      final invites = FakeInviteRepository()..linkOff = true;
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        invites: invites,
      );
      await go(tester, '/g/a/invite');
      expect(
        find.text("The team's invite link is turned off."),
        findsOneWidget,
      );
      expect(find.text('Turn on a new link'), findsNothing);
    });
  });

  testWidgets('adding by email lists who was invited (TEAM-7)', (tester) async {
    final members = FakeMemberRepository([
      testMembership('a', 'coach', role: MemberRole.owner, name: 'Jordan'),
    ]);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groups: {'a': testGroup('a', 'Thunder')},
      memberRepo: members,
    );
    await push(tester, '/g/a/members/add');
    // One person per line: the box takes Enter as a new line (on the web,
    // the email keyboard made it a one-line input; 2026-11-15).
    final box = tester.widget<TextField>(find.byType(TextField));
    expect(box.keyboardType, TextInputType.multiline);
    expect(box.maxLines, greaterThan(1));
    await tester.enterText(
      find.byType(TextField),
      'Nia Park, nia@example.com\nnot an email',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Add 1 person'));
    await tester.pumpAndSettle();
    expect(
      find.text('Invited (new accounts, sent a setup email) (1)'),
      findsOneWidget,
    );
    expect(find.text('Nia Park · nia@example.com'), findsOneWidget);
    expect(find.text('not an email'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    expect(find.text('Nia Park · nia@example.com'), findsNothing);
  });

  testWidgets("adding by email lists whose setup email didn't send, and "
      'says to try again tomorrow', (tester) async {
    final members = FakeMemberRepository([
      testMembership('a', 'coach', role: MemberRole.owner, name: 'Jordan'),
    ])..emailFails.add('lee@example.com');
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: coach),
      groups: {'a': testGroup('a', 'Thunder')},
      memberRepo: members,
    );
    await push(tester, '/g/a/members/add');
    await tester.enterText(
      find.byType(TextField),
      'Nia Park, nia@example.com\nLee Chen, lee@example.com',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Add 2 people'));
    await tester.pumpAndSettle();
    expect(
      find.text('Invited (new accounts, sent a setup email) (1)'),
      findsOneWidget,
    );
    expect(find.text('Nia Park · nia@example.com'), findsOneWidget);
    expect(
      find.text("Added, but the setup email didn't send (1)"),
      findsOneWidget,
    );
    expect(find.text('Lee Chen · lee@example.com'), findsOneWidget);
    expect(
      find.text(
        'Try again tomorrow when the limits are reset, with Resend setup '
        'email on their card.',
      ),
      findsOneWidget,
    );
  });

  group('adding players (PLAYER-1)', () {
    Future<FakePlayerRepository> openAdd(
      WidgetTester tester, {
      List<Player> there = const [],
      Stream<List<Player>>? playersStream,
      Size? size,
    }) async {
      final playerRepo = FakePlayerRepository([...there])
        ..playersStream = playersStream;
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: [testMembership('y', 'coach', role: MemberRole.owner)],
        playerRepo: playerRepo,
        size: size ?? const Size(400, 1600),
      );
      await push(tester, '/g/y/players/add');
      return playerRepo;
    }

    /// Maria's child, waiting for the coach to approve (PLAYER-4).
    const mia = Player(
      id: PlayerId('mia'),
      groupId: GroupId('y'),
      displayName: 'Mia Chen',
      status: PlayerStatus.pending,
      proposedBy: 'maria',
      proposedRelation: PlayerRelation.guardian,
    );

    /// Opens Paste a list and pastes [text].
    Future<void> paste(WidgetTester tester, String text) async {
      await tester.tap(find.text('Paste a list'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
    }

    testWidgets("a pasted list shows each player as they'll be saved (#236)", (
      tester,
    ) async {
      final playerRepo = await openAdd(tester);
      await paste(tester, '');
      expect(find.text('No players yet'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField),
        '12 Emma Smith\nPark, Leo\t4\nAva Shah\nNoah Kim, GK',
      );
      await tester.pump();
      expect(find.text('3 players to add'), findsOneWidget);
      for (final p in ['Emma Smith #12', 'Leo Park #4', 'Ava Shah']) {
        expect(find.text(p), findsOneWidget);
      }
      // GK was saved as a number.
      expect(find.text("Couldn't add:\nNoah Kim, GK"), findsOneWidget);
      await tester.tap(find.text('Add 3 players'));
      await tester.pumpAndSettle();
      expect(playerRepo.added.single, const [
        NewPlayer(name: 'Emma Smith', jerseyNumber: '12'),
        NewPlayer(name: 'Leo Park', jerseyNumber: '4'),
        NewPlayer(name: 'Ava Shah'),
      ]);
    });

    testWidgets("a pasted list leaves out who's on the team or waiting, and "
        'says so (#236)', (tester) async {
      final playerRepo = await openAdd(tester, there: [emma, mia]);
      await paste(tester, 'Rodriguez, emma, 9\nMia  Chen, 3\nLeo Park, 4\n@');
      expect(find.text('1 player to add'), findsOneWidget);
      expect(find.text('Leo Park #4'), findsOneWidget);
      expect(find.text('Already on the team: emma Rodriguez'), findsOneWidget);
      expect(
        find.text('Waiting for your approval on the Team tab: Mia Chen'),
        findsOneWidget,
      );
      await tester.tap(find.text('Add 1 player'));
      await tester.pumpAndSettle();
      expect(playerRepo.added.single, const [
        NewPlayer(name: 'Leo Park', jerseyNumber: '4'),
      ]);
      // With a line that couldn't be read, the results list them all.
      expect(find.text('Already on the team (1)'), findsOneWidget);
      expect(
        find.text('Waiting for your approval on the Team tab (1)'),
        findsOneWidget,
      );
      expect(find.text("Lines that couldn't be read (1)"), findsOneWidget);
    });

    testWidgets('a list the team has already has nobody to add (#236)', (
      tester,
    ) async {
      final playerRepo = await openAdd(tester, there: [emma]);
      await paste(tester, 'Emma Rodriguez, 7');
      expect(find.text('No new players'), findsOneWidget);
      expect(find.text('Already on the team: Emma Rodriguez'), findsOneWidget);
      final add = find.widgetWithText(FilledButton, 'Add 0 players');
      expect(tester.widget<FilledButton>(add).onPressed, isNull);
      expect(playerRepo.added, isEmpty);
    });

    testWidgets('the page stays as it was while the players join the roster '
        'one by one (#236)', (tester) async {
      final roster = StreamController<List<Player>>();
      addTearDown(roster.close);
      final playerRepo = await openAdd(tester, playersStream: roster.stream);
      final adding = playerRepo.adding = Completer<void>();
      roster.add([]);
      await paste(tester, 'Emma Rodriguez, 7\nLeo Park');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 2 players'));
      await tester.pump();
      roster.add([emma]);
      await tester.pumpAndSettle();
      expect(find.text('2 players to add'), findsOneWidget);
      expect(find.text('Emma Rodriguez #7'), findsOneWidget);
      expect(find.textContaining('Already on the team'), findsNothing);
      adding.complete();
      await tester.pumpAndSettle();
      expect(find.text('2 players added'), findsOneWidget);
    });

    testWidgets('one player with the name of one on the team is asked about '
        'first (#236)', (tester) async {
      final playerRepo = await openAdd(tester, there: [emma, mia]);
      final add = find.widgetWithText(FilledButton, 'Add player');
      await tester.enterText(find.byType(TextField).first, 'emma rodriguez');
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(
        find.text('emma rodriguez is already on the team'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      // Nothing added, and the form as it was.
      expect(playerRepo.added, isEmpty);
      expect(find.text('emma rodriguez'), findsOneWidget);

      // One a parent asked for is better approved.
      await tester.enterText(find.byType(TextField).first, 'Mia Chen');
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(
        find.text('Mia Chen is waiting for your approval'),
        findsOneWidget,
      );
      expect(
        find.textContaining("Approve it on the Team tab, and they're linked"),
        findsOneWidget,
      );
      // Two players can share a name.
      await tester.tap(find.text('Add anyway'));
      await tester.pumpAndSettle();
      expect(playerRepo.added.single, const [NewPlayer(name: 'Mia Chen')]);
      expect(find.text('1 player added'), findsOneWidget);
    });

    testWidgets("nobody is added before it's known who's there, unless that "
        "can't be (#236)", (tester) async {
      final loading = StreamController<List<Player>>();
      addTearDown(loading.close);
      await openAdd(tester, playersStream: loading.stream);
      FilledButton add(String label) =>
          tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));
      expect(add('Add player').onPressed, isNull);
      await paste(tester, 'Emma Rodriguez, 7\nLeo Park');
      expect(add('Add 2 players').onPressed, isNull);
      loading.add([emma]);
      await tester.pumpAndSettle();
      expect(add('Add 1 player').onPressed, isNotNull);

      await openAdd(tester, playersStream: Stream.error(const Offline()));
      expect(add('Add player').onPressed, isNotNull);
    });

    testWidgets('a pasted list reads well at 200% text on a small phone '
        '(#236)', (tester) async {
      await openAdd(tester, there: [emma, mia], size: const Size(390, 844));
      await paste(tester, 'Emma Rodriguez\nMia Chen\n12 Leo Park\nAva, x, y');
      await expectLater(tester, meetsGuideline(textContrast));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a name and a number; parents link themselves later', (
      tester,
    ) async {
      final playerRepo = await openAdd(tester);
      // No position, player email, or parents and guardians: who's linked
      // comes from claims (PLAYER-3).
      expect(find.byType(TextField), findsNWidgets(2));
      expect(
        find.text(
          'Parents, guardians, and adult players link themselves when they '
          'join the team and claim the player.',
        ),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField).at(0), 'Leo Park');
      await tester.enterText(find.byType(TextField).at(1), '9');
      await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
      await tester.pumpAndSettle();
      expect(playerRepo.added.single, const [
        NewPlayer(name: 'Leo Park', jerseyNumber: '9'),
      ]);
      expect(find.text('1 player added'), findsOneWidget);
      // Back on the roster.
      expect(find.text('Add players'), findsNothing);
    });

    testWidgets('opened from a link or a reload, it lands on the roster '
        'after adding, with nothing to go back to', (tester) async {
      final playerRepo = FakePlayerRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: [testMembership('y', 'coach', role: MemberRole.owner)],
        playerRepo: playerRepo,
      );
      // go, not push: the only screen, as after a reload.
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/g/y/players/add');
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.byType(Navigator).first));
      expect(router.canPop(), isFalse);
      await tester.enterText(find.byType(TextField).at(0), 'Leo Park');
      await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(playerRepo.added.single, const [NewPlayer(name: 'Leo Park')]);
      // The Team tab, where the roster is (SPEC §5.3).
      expect(router.state.uri.path, '/g/y/team');
    });

    /// Picks the 15th of this month in 2015 from the date-of-birth picker.
    Future<void> pickBirthday(WidgetTester tester) async {
      await tester.tap(find.text('Date of birth').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('2015'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    testWidgets("a player's date of birth is kept privately (PLAYER-12)", (
      tester,
    ) async {
      final playerRepo = await openAdd(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Mia Park');
      expect(find.textContaining("player's own people see it"), findsOneWidget);
      await pickBirthday(tester);
      expect(find.textContaining('2015'), findsWidgets);
      await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
      await tester.pumpAndSettle();
      expect(
        playerRepo.added.single.single.dateOfBirth,
        matches(RegExp(r'^2015-\d{2}-15$')),
      );
    });

    testWidgets(
      "a member's new player can have one too (PLAYER-4, PLAYER-12)",
      (tester) async {
        final playerRepo = FakePlayerRepository();
        await pumpApp(
          tester,
          auth: FakeAuthRepository(user: coach),
          groups: youth,
          memberships: [testMembership('y', 'coach')],
          playerRepo: playerRepo,
        );
        await push(tester, '/g/y/players/add');
        await tester.enterText(find.byType(TextField).at(0), 'Ava Park');
        await pickBirthday(tester);
        await tester.tap(find.text("I'm their parent or guardian"));
        await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
        await tester.pumpAndSettle();
        expect(
          playerRepo.calls.single,
          matches(RegExp(r'^propose Ava Park .* born 2015-\d{2}-15$')),
        );
      },
    );

    testWidgets('a guardian adding one picks how they are listed (#95)', (
      tester,
    ) async {
      final playerRepo = FakePlayerRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: [testMembership('y', 'coach')],
        playerRepo: playerRepo,
      );
      await push(tester, '/g/y/players/add');
      await tester.enterText(find.byType(TextField).at(0), 'Ava Park');
      expect(find.text('Listed as'), findsNothing);
      await tester.tap(find.text("I'm their parent or guardian"));
      await tester.pumpAndSettle();
      final listed = find.text('Guardian');
      await tester.ensureVisible(listed);
      await tester.tap(listed);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parent').last);
      await tester.pumpAndSettle();
      final add = find.widgetWithText(FilledButton, 'Add player');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(playerRepo.calls.single, 'propose Ava Park # guardian as parent');
    });

    test('problem lines name each refused link', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        [
          for (final code in [
            'too-many-teams',
            'player-already-claimed',
            'too-many-guardians',
            'already-linked',
            'other',
          ])
            describeAddProblem(l10n, 'E: e@x.com ($code)'),
        ],
        [
          'E: e@x.com: already on 100 teams',
          'E: e@x.com: someone is already this player',
          'E: e@x.com: the player has 4 guardians already',
          "E: e@x.com: given as both the player's and a guardian's email",
          'E: e@x.com (other)',
        ],
      );
    });

    testWidgets('the results list lines that could not be read', (
      tester,
    ) async {
      await openAdd(tester);
      await tester.tap(find.text('Paste a list'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'Arjun Shah, 12\nBad, Name, nope',
      );
      await tester.pump();
      await tester.tap(find.text('Add 1 player'));
      await tester.pumpAndSettle();
      expect(find.text('1 player added'), findsOneWidget);
      expect(find.text("Lines that couldn't be read (1)"), findsOneWidget);
      expect(find.text('Bad, Name, nope'), findsWidgets);
    });

    testWidgets('more than 200 lines are refused before sending', (
      tester,
    ) async {
      final playerRepo = await openAdd(tester);
      await tester.tap(find.text('Paste a list'));
      await tester.pumpAndSettle();
      final lines = [for (var i = 0; i < 201; i++) 'Player $i, $i'];
      await tester.enterText(find.byType(TextField), lines.join('\n'));
      await tester.pump();
      expect(find.text('Paste up to 200 lines at a time.'), findsOneWidget);
      final add = find.widgetWithText(FilledButton, 'Add 201 players');
      expect(tester.widget<FilledButton>(add).onPressed, isNull);
      expect(playerRepo.added, isEmpty);
    });

    test('the parser counts lines', () {
      expect(parsePastedRoster('A, 1\n\nB, 2').lines, 2);
    });
  });

  group('roster and player card (TEAM-3, PLAYER-2)', () {
    FakePlayerRepository withEmma() =>
        FakePlayerRepository([emma])..links.add(link('maria'));
    final people = [
      testMembership('y', 'coach', role: MemberRole.owner, name: 'Jordan'),
      testMembership('y', 'maria', name: 'Maria Rodriguez'),
    ];

    testWidgets('player rows show their guardians; cards list players', (
      tester,
    ) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: people,
        playerRepo: withEmma(),
      );
      await go(tester, '/g/y/team');
      expect(find.text('Maria Rodriguez'), findsWidgets);
      // Who's who on the row, from the player links (PLAYER-8).
      expect(find.text('Parent of Emma #7'), findsOneWidget);
      await tester.tap(find.text('Maria Rodriguez').last);
      await tester.pumpAndSettle();
      expect(find.text('Parent of Emma #7'), findsNWidgets(2));
    });

    testWidgets('a member who is a player shows once, on their player row, '
        'with their role (PLAYER-8, #8)', (tester) async {
      final repo =
          FakePlayerRepository([
              emma,
              const Player(
                id: PlayerId('jared'),
                groupId: GroupId('y'),
                displayName: 'Jared Freeman',
                jerseyNumber: '12',
              ),
              const Player(
                id: PlayerId('lee'),
                groupId: GroupId('y'),
                displayName: 'Lee Park',
              ),
            ])
            ..links.addAll([
              const GuardianLink(
                playerId: PlayerId('jared'),
                groupId: GroupId('y'),
                uid: UserId('coach'),
                relation: PlayerRelation.self,
              ),
              link('coach'),
              const GuardianLink(
                playerId: PlayerId('lee'),
                groupId: GroupId('y'),
                uid: UserId('maria'),
                relation: PlayerRelation.self,
              ),
            ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: people,
        playerRepo: repo,
      );
      await go(tester, '/g/y/team');
      // Jordan, the owner, is the player Jared #12: he's on Jared's row,
      // with his Owner tag, and not again under Admins, and the row
      // doesn't name him again.
      final jared = find.widgetWithText(ListTile, 'Jared Freeman');
      expect(jared, findsOneWidget);
      expect(
        find.descendant(of: jared, matching: find.text('Owner')),
        findsOneWidget,
      );
      expect(find.text('Jordan (player)'), findsNothing);
      expect(find.text('Player #12 · Parent of Emma #7'), findsNothing);
      expect(find.text('Admins'), findsNothing);
      // He's still Emma's guardian, on her row.
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Emma Rodriguez'),
          matching: find.text('Jordan'),
        ),
        findsOneWidget,
      );
      // Maria is the player Lee, who has no number: his initials on the
      // disc, and she isn't listed again under Members.
      final lee = find.widgetWithText(ListTile, 'Lee Park');
      expect(find.descendant(of: lee, matching: find.text('LP')), findsOne);
      expect(find.text('Members'), findsNothing);
      // Searching for her account's name finds her row, once.
      await tester.enterText(find.byType(TextField).first, 'maria');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Lee Park'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Maria Rodriguez'), findsNothing);
      // Her row opens Lee's page, where her own row opens her card.
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jared Freeman'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jordan').last);
      await tester.pumpAndSettle();
      expect(find.text('Player #12 · Parent of Emma #7'), findsOneWidget);
    });

    testWidgets(
      'with members kept from the roster, a member sees what they did: '
      'the players, the coaches, and themselves (#8)',
      (tester) async {
        final repo =
            FakePlayerRepository([
                emma,
                const Player(
                  id: PlayerId('jared'),
                  groupId: GroupId('y'),
                  displayName: 'Jared Freeman',
                  jerseyNumber: '12',
                ),
              ])
              ..links.add(
                const GuardianLink(
                  playerId: PlayerId('jared'),
                  groupId: GroupId('y'),
                  uid: UserId('coach'),
                  relation: PlayerRelation.self,
                ),
              );
        await pumpApp(
          tester,
          auth: FakeAuthRepository(
            user: const AuthUser(uid: 'maria', emailVerified: true),
          ),
          groups: {
            'y': testGroup('y', 'Lightning U10').copyWith(
              settings: const GroupSettings(membersCanSeePeople: false),
            ),
          },
          memberships: [
            testMembership('y', 'boss', role: MemberRole.owner, name: 'Pat'),
            // An admin who isn't a coach: an owner is one by default, and
            // members see the coaches.
            testMembership(
              'y',
              'coach',
              role: MemberRole.admin,
              name: 'Jordan',
            ),
            testMembership('y', 'maria', name: 'Maria Rodriguez'),
            testMembership('y', 'sam', name: 'Sam Lee'),
          ],
          playerRepo: repo,
        );
        await go(tester, '/g/y/team');
        // Jared's row as every player's, and no Admin tag: the admins are
        // kept from members here.
        final jared = find.widgetWithText(ListTile, 'Jared Freeman');
        expect(jared, findsOneWidget);
        expect(
          find.descendant(of: jared, matching: find.text('Admin')),
          findsNothing,
        );
        // Herself, and not Sam.
        expect(find.text('Maria Rodriguez'), findsOneWidget);
        expect(find.text('Sam Lee'), findsNothing);
        // And Jordan's card isn't opened from Jared's page either.
        await tester.tap(find.text('Jared Freeman'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Jordan').last);
        await tester.pumpAndSettle();
        expect(find.text('Player #12'), findsNothing);
      },
    );

    testWidgets("the team's card counts its players and its members (#8)", (
      tester,
    ) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'y': testGroup(
            'y',
            'Lightning U10',
          ).copyWith(playerCount: 2, memberCount: 1),
        },
        memberships: [testMembership('y', 'coach', role: MemberRole.owner)],
        playerRepo: FakePlayerRepository([emma]),
      );
      await go(tester, '/g/y/team');
      expect(find.textContaining('2 players · 1 member'), findsOneWidget);
    });

    testWidgets('the player card lists upcoming RSVPs', (tester) async {
      final start = DateTime.now().add(const Duration(days: 2));
      final events = FakeEventRepository([
        Event(
          id: const EventId('e1'),
          groupId: const GroupId('y'),
          type: EventType.game,
          title: 'vs. Eagles',
          startAt: start,
          endAt: start.add(const Duration(hours: 1)),
          timeZone: 'America/Chicago',
          createdBy: 'coach',
        ),
        Event(
          id: const EventId('e2'),
          groupId: const GroupId('y'),
          type: EventType.practice,
          title: 'Practice',
          startAt: start.add(const Duration(days: 1)),
          endAt: start.add(const Duration(days: 1, hours: 1)),
          timeZone: 'America/Chicago',
          createdBy: 'coach',
        ),
      ]);
      final rsvps = FakeRsvpRepository(events)
        ..rsvps.add(
          Rsvp(
            eventId: const EventId('e1'),
            groupId: const GroupId('y'),
            participantType: ParticipantType.player,
            participantId: 'emma',
            participantName: 'Emma',
            status: RsvpStatus.going,
            eventStartAt: start,
          ),
        );
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: people,
        playerRepo: withEmma(),
        eventRepo: events,
        rsvpRepo: rsvps,
      );
      await go(tester, '/g/y/team/players/emma');
      expect(find.text('Upcoming RSVPs'), findsOneWidget);
      expect(find.text('vs. Eagles'), findsOneWidget);
      expect(find.text('Going'), findsOneWidget);
      expect(find.text('Practice'), findsOneWidget);
      expect(find.text('No answer'), findsOneWidget);
      await tester.tap(find.text('vs. Eagles'));
      await tester.pumpAndSettle();
      expect(
        GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri
            .toString(),
        '/g/y/schedule/e/e1',
      );
    });

    testWidgets('links to the old Roster page open the Team tab, and its '
        'player cards (SPEC §5.3)', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: people,
        playerRepo: withEmma(),
      );
      // Where the router is, even on "Page not found".
      String location() =>
          GoRouter.of(tester.element(find.byType(Scaffold).last))
              .routerDelegate
              .currentConfiguration
              .uri
              .toString();
      await go(tester, '/g/y/roster');
      expect(location(), '/g/y/team');
      expect(headerEyebrow(tester), 'TEAM ROSTER');
      await go(tester, '/g/y/roster/players/emma');
      expect(location(), '/g/y/team/players/emma');
      expect(find.byTooltip('Edit player'), findsOneWidget);
      // With the web app's /app prefix too, as a Universal Link or an App
      // Link brings them to the phone app, and as the way back after
      // sign-in: one redirect hands the next a roster location.
      for (final (link, lands) in [
        ('/app/g/y/roster', '/g/y/team'),
        ('/app/g/y/roster/players/emma', '/g/y/team/players/emma'),
        (
          '/app/g/y/roster/players/emma/history',
          '/g/y/team/players/emma/history',
        ),
        ('/sign-in?from=%2Fg%2Fy%2Froster', '/g/y/team'),
      ]) {
        await go(tester, link);
        expect(location(), lands, reason: link);
        expect(find.text('Page not found'), findsNothing, reason: link);
      }
    });

    testWidgets('Edit player sets the date of birth in the details '
        '(PLAYER-12)', (tester) async {
      final repo = withEmma();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: people,
        playerRepo: repo,
      );
      await go(tester, '/g/y/team/players/emma');
      await tester.tap(find.byTooltip('Edit player'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Date of birth').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('2015'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(
        repo.details[emma.id]?.dateOfBirth,
        matches(RegExp(r'^2015-\d{2}-15$')),
      );
      // Clearing it leaves no details behind.
      await tester.tap(find.byTooltip('Edit player'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear date of birth').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(repo.details[emma.id], isNull);
    });

    testWidgets('Edit player sets the walk-up song, which the whole team '
        'sees (PLAYER-2)', (tester) async {
      final repo = withEmma();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: people,
        playerRepo: repo,
      );
      await go(tester, '/g/y/team/players/emma');
      // An admin sees the row before there's a song.
      expect(find.text('Walk-up song'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit player'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Walk-up song'),
        ' Thunderstruck, AC/DC ',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(repo.walkUpSongs['emma'], ' Thunderstruck, AC/DC ');

      // Someone on the team who isn't linked sees the song, and only once
      // there is one.
      Future<void> asSam(Player player) async {
        await pumpApp(
          tester,
          auth: FakeAuthRepository(
            user: const AuthUser(uid: 'sam', emailVerified: true),
          ),
          groups: youth,
          memberships: [...people, testMembership('y', 'sam')],
          playerRepo: FakePlayerRepository([player]),
        );
        await go(tester, '/g/y/team/players/emma');
      }

      await asSam(emma.copyWith(walkUpSong: 'Eye of the Tiger, Survivor'));
      expect(find.text('Eye of the Tiger, Survivor'), findsOneWidget);
      await asSam(emma);
      expect(find.text('Walk-up song'), findsNothing);
    });

    testWidgets("a player who isn't there says so", (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: people,
        playerRepo: withEmma(),
      );
      await go(tester, '/g/y/team/players/gone');
      expect(
        find.text("This player isn't on the team anymore."),
        findsOneWidget,
      );
    });
  });

  group('roster details and contact sharing (TEAM-10)', () {
    final people = [
      testMembership('y', 'coach', role: MemberRole.owner, name: 'Jordan'),
      testMembership('y', 'maria', name: 'Maria Rodriguez'),
      testMembership('y', 'ann', role: MemberRole.admin, name: 'Ann Admin'),
    ];
    FakePlayerRepository threePlayers() => FakePlayerRepository([
      emma,
      const Player(
        id: PlayerId('zed'),
        groupId: GroupId('y'),
        displayName: 'Zed Adams',
        jerseyNumber: '2',
      ),
      const Player(
        id: PlayerId('amy'),
        groupId: GroupId('y'),
        displayName: 'Amy Zhou',
      ),
    ]);

    /// The players' names in the order they're on screen.
    List<String> playerOrder(WidgetTester tester) {
      final names = ['Zed Adams', 'Emma Rodriguez', 'Amy Zhou'];
      return names.toList()..sort(
        (a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy),
      );
    }

    testWidgets('players by number, or by name; people by name, owner first', (
      tester,
    ) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: people,
        playerRepo: threePlayers(),
      );
      await go(tester, '/g/y/team');
      // By number, players without one last.
      expect(playerOrder(tester), ['Zed Adams', 'Emma Rodriguez', 'Amy Zhou']);
      final owner = tester.getTopLeft(find.text('Jordan')).dy;
      expect(owner, lessThan(tester.getTopLeft(find.text('Ann Admin')).dy));

      await tester.tap(find.byTooltip('Sort players'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('By name'));
      await tester.pumpAndSettle();
      expect(playerOrder(tester), ['Amy Zhou', 'Emma Rodriguez', 'Zed Adams']);
    });

    testWidgets('I share my phone and email; the team can call, text, and '
        'email me', (tester) async {
      final members = FakeMemberRepository([...people]);
      final links = FakeLinkOpener();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
        linkOpener: links,
      );
      await go(tester, '/g/y/team');
      await tester.tap(find.text('Jordan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share my phone and email'));
      await tester.pumpAndSettle();
      // The account's email is offered.
      expect(find.text('coach@example.com'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone'),
        '(555) 010-0199',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(members.calls, ['contact coach (555) 010-0199 coach@example.com']);
      expect(find.text('Shared with the team'), findsOneWidget);
      // The card shows them at once, with the buttons.
      expect(find.text('(555) 010-0199'), findsOneWidget);
      await tester.tap(find.byTooltip('Text Jordan'));
      await tester.tap(find.byTooltip('Call Jordan'));
      await tester.tap(find.byTooltip('Email Jordan'));
      expect(links.opened.map((u) => u.toString()), [
        'sms:5550100199',
        'tel:5550100199',
        'mailto:coach@example.com',
      ]);

      // Stop sharing from the same place.
      await tester.tap(find.text('Edit my phone and email'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop sharing'));
      await tester.pumpAndSettle();
      expect(members.calls.last, 'contact coach null null');
      expect(find.text('(555) 010-0199'), findsNothing);
    });

    testWidgets("Contact info offers my profile's phone, and a new one "
        "there is my profile's too (#157)", (tester) async {
      final members = FakeMemberRepository([...people]);
      final users = FakeUserRepository()..phone = '225 555 0100';
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
        users: users,
      );
      await go(tester, '/g/y/team');
      await tester.tap(find.text('Jordan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share my phone and email'));
      await tester.pumpAndSettle();
      // The profile's number and the account's email are offered, and the
      // phone says where it comes from.
      expect(
        find.widgetWithText(TextFormField, '225 555 0100'),
        findsOneWidget,
      );
      expect(
        find.text(
          'The one on your profile. A new number here changes it there and '
          'on your other teams.',
        ),
        findsOneWidget,
      );
      final save = find.widgetWithText(FilledButton, 'Save');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(members.calls, ['contact coach 225 555 0100 coach@example.com']);
      expect(users.phone, '225 555 0100');

      // A new number here goes on the profile.
      await tester.tap(find.text('Edit my phone and email'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone'),
        '225 555 0199',
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        members.calls.last,
        'contact coach 225 555 0199 coach@example.com',
      );
      expect(users.phone, '225 555 0199');

      // Blank keeps the phone off this team, and the profile's stays.
      await tester.tap(find.text('Edit my phone and email'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(members.calls.last, 'contact coach null coach@example.com');
      expect(users.phone, '225 555 0199');

      // So does Stop sharing.
      await tester.tap(find.text('Edit my phone and email'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop sharing'));
      await tester.pumpAndSettle();
      expect(members.calls.last, 'contact coach null null');
      expect(users.phone, '225 555 0199');
    });

    testWidgets("someone else's card shows what they share, and nothing to "
        'edit', (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberships: [
          people.first,
          people[1].copyWith(contactEmail: 'maria@example.com'),
        ],
      );
      await go(tester, '/g/y/team');
      await tester.tap(find.text('Maria Rodriguez'));
      await tester.pumpAndSettle();
      expect(cardEmail('maria@example.com'), findsOneWidget);
      expect(find.byTooltip('Email Maria Rodriguez'), findsOneWidget);
      // No phone shared, so no call or text.
      expect(find.byTooltip('Call Maria Rodriguez'), findsNothing);
      expect(find.text('Share my phone and email'), findsNothing);
    });

    testWidgets("someone's own contact record shows, and wins over what "
        'their membership carried before (#45)', (tester) async {
      final members = FakeMemberRepository([
        people.first,
        people[1].copyWith(contactEmail: 'old@example.com'),
      ])..contacts['y_maria'] = (phone: '555 0123', email: 'maria@example.com');
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await tester.tap(find.text('Maria Rodriguez'));
      await tester.pumpAndSettle();
      expect(cardEmail('maria@example.com'), findsOneWidget);
      expect(cardEmail('old@example.com'), findsNothing);
      expect(find.byTooltip('Call Maria Rodriguez'), findsOneWidget);
    });

    testWidgets('sharing saves my own record and clears what my membership '
        'carried before (#45)', (tester) async {
      final members = FakeMemberRepository([
        people.first.copyWith(contactPhone: '555 0100'),
        people[1],
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await tester.tap(find.text('Jordan'));
      await tester.pumpAndSettle();
      // The old field shows until the move, and fills the dialog.
      expect(find.text('555 0100'), findsOneWidget);
      await tester.tap(find.text('Edit my phone and email'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone'),
        '555 0199',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(members.contacts['y_coach']?.phone, '555 0199');
      expect(members.memberships.first.contactPhone, isNull);
      expect(find.text('555 0199'), findsOneWidget);
      expect(find.text('555 0100'), findsNothing);
    });

    testWidgets('bad entries are caught before saving', (tester) async {
      final members = FakeMemberRepository([...people]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await tester.tap(find.text('Jordan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share my phone and email'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone'),
        'call me',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'not an email',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a phone number, up to 30 characters'), findsOne);
      expect(find.text('Enter an email address'), findsOneWidget);
      expect(members.calls, isEmpty);
    });

    // #158 (owner, 2026-12-05: "In the team when I go to edit the phone
    // number and click on the phone number box it gets real messy with text
    // overlapping things"): on a phone with the keyboard up, the dialog ran
    // out of room and drew its counters and Stop sharing over each other.
    testWidgets('with the keyboard up on a phone, Contact info scrolls and '
        'nothing in it overlaps', (tester) async {
      final members = FakeMemberRepository([...people])
        ..contacts['y_coach'] = (
          phone: '2255550100',
          email: 'coach@example.com',
        );
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'y': testGroup('y', 'Cyclone 12U Black')},
        memberRepo: members,
        size: const Size(390, 844),
      );
      await go(tester, '/g/y/team');
      await tester.tap(find.text('Jordan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit my phone and email'));
      await tester.pumpAndSettle();
      // The phone's keyboard takes the bottom of the window.
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final dialog = find.byType(AlertDialog);
      // The parts in order down the dialog, none on another, as far as it
      // scrolls.
      final parts = [
        for (final part in [
          find.textContaining('Everyone on Cyclone 12U Black'),
          find.widgetWithText(TextFormField, 'Phone'),
          find.widgetWithText(TextFormField, 'Email'),
          find.widgetWithText(TextButton, 'Stop sharing'),
        ])
          find.descendant(of: dialog, matching: part),
      ];
      final scrollable = find.descendant(
        of: dialog,
        matching: find.byType(Scrollable),
      );
      for (var i = 1; i < parts.length; i++) {
        await tester.scrollUntilVisible(
          parts[i],
          40,
          scrollable: scrollable.first,
        );
        await tester.pumpAndSettle();
        expect(
          tester.getRect(parts[i]).top,
          greaterThanOrEqualTo(tester.getRect(parts[i - 1]).bottom),
          reason: '$i',
        );
      }
      // No character counts ("10/30") to crowd the boxes.
      expect(find.textContaining('/30'), findsNothing);
      expect(find.textContaining('/254'), findsNothing);
      // Cancel and Save share one row, above the keyboard.
      final cancel = tester.getRect(find.widgetWithText(TextButton, 'Cancel'));
      final save = tester.getRect(find.widgetWithText(FilledButton, 'Save'));
      expect(cancel.center.dy, closeTo(save.center.dy, 1));
      expect(save.bottom, lessThanOrEqualTo(844 - 336));
      // Stop sharing still stops.
      await tester.tap(find.widgetWithText(TextButton, 'Stop sharing'));
      await tester.pumpAndSettle();
      expect(members.calls, ['contact coach null null']);
    });

    testWidgets('on an archived team I can only stop sharing', (tester) async {
      final members = FakeMemberRepository([
        people.first.copyWith(contactPhone: '555 0100'),
        people[1],
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {
          'y': testGroup(
            'y',
            'Lightning U10',
          ).copyWith(archivedAt: DateTime(2026)),
        },
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await tester.tap(find.text('Jordan'));
      await tester.pumpAndSettle();
      expect(find.text('Edit my phone and email'), findsNothing);
      await tester.tap(find.text('Stop sharing'));
      await tester.pumpAndSettle();
      expect(members.calls, ['contact coach null null']);
    });
  });

  // TEAM-3, ROADMAP tasks 621 and 622 (the owner, 2026-12-21: "The card
  // for members and coaches should show their email address", "for team
  // admins and coaches, show phone number on the member and coach cards as
  // well", and "when a member puts their phone number in their profile it
  // is assumed that at least coaches and admins can see it"): the number
  // on their profile and the email of their account, which only the team's
  // admins and coaches, and super admins, are given.
  group("profile phone and account email on a person's card (TEAM-3)", () {
    final people = [
      testMembership('y', 'coach', role: MemberRole.owner, name: 'Jordan'),
      testMembership('y', 'maria', name: 'Maria Rodriguez'),
      testMembership('y', 'ann', role: MemberRole.admin, name: 'Ann Admin'),
    ];
    const label = 'Account email · only admins and coaches see this';
    const phoneLabel = 'Profile phone · only admins and coaches see this';
    FakeMemberRepository withEmails([List<Membership>? who]) =>
        FakeMemberRepository([...(who ?? people)])
          ..accountEmails.addAll({
            'coach': 'coach@example.com',
            'maria': 'maria.r@example.com',
            'ann': 'ann@example.com',
          });

    Future<void> openCard(WidgetTester tester, String name) async {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    testWidgets("an admin sees a member's, and can email it", (tester) async {
      final members = withEmails();
      final links = FakeLinkOpener();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
        linkOpener: links,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Maria Rodriguez');
      expect(cardEmail('maria.r@example.com'), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      expect(members.accountContactAsks, ['maria']);
      await tester.tap(find.byTooltip('Email Maria Rodriguez'));
      await tester.pumpAndSettle();
      expect(links.opened, [
        Uri(scheme: 'mailto', path: 'maria.r@example.com'),
      ]);
    });

    testWidgets("an admin sees another admin's, a coach's, and their own", (
      tester,
    ) async {
      final members = withEmails([
        people.first,
        people[1].copyWith(coach: true),
        people[2],
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      for (final (name, email) in [
        ('Ann Admin', 'ann@example.com'),
        ('Maria Rodriguez', 'maria.r@example.com'),
        ('Jordan', 'coach@example.com'),
      ]) {
        await openCard(tester, name);
        expect(cardEmail(email), findsOneWidget, reason: name);
        expect(find.text(label), findsOneWidget, reason: name);
        Navigator.of(tester.element(cardEmail(email))).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets("a member isn't shown it and never asks", (tester) async {
      final members = withEmails();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(
          user: const AuthUser(
            uid: 'maria',
            email: 'maria.r@example.com',
            emailVerified: true,
          ),
        ),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Ann Admin');
      expect(cardEmail('ann@example.com'), findsNothing);
      expect(find.text(label), findsNothing);
      expect(members.accountContactAsks, isEmpty);
    });

    // The owner, 2026-12-21: "for team admins and coaches".
    testWidgets('a coach sees it too, but not in a group, which has none', (
      tester,
    ) async {
      final members = withEmails([
        people.first,
        people[1].copyWith(coach: true),
        people[2],
      ]);
      const maria = AuthUser(
        uid: 'maria',
        email: 'maria.r@example.com',
        emailVerified: true,
      );
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: maria),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Ann Admin');
      expect(cardEmail('ann@example.com'), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      expect(members.accountContactAsks, ['ann']);

      // A basic group (TEAM-14): nobody coaches it, so Maria is a member.
      final groupMembers = withEmails([
        people.first,
        people[1].copyWith(coach: true),
        people[2],
      ]);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: maria),
        groups: {
          'y': testGroup('y', 'Book club').copyWith(kind: GroupKind.group),
        },
        memberRepo: groupMembers,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Ann Admin');
      expect(cardEmail('ann@example.com'), findsNothing);
      expect(groupMembers.accountContactAsks, isEmpty);
    });

    // The owner, 2026-12-21: "show phone number on the member and coach
    // cards as well with a link that will open it on a phone and get it
    // ready to dial".
    testWidgets("an admin sees a member's profile phone, and tapping it "
        'dials', (tester) async {
      final members = withEmails()..accountPhones['maria'] = '(225) 555-0123';
      final links = FakeLinkOpener();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
        linkOpener: links,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Maria Rodriguez');
      expect(find.text(phoneLabel), findsOneWidget);
      await tester.tap(find.text('(225) 555-0123'));
      await tester.pumpAndSettle();
      expect(links.opened, [Uri(scheme: 'tel', path: '2255550123')]);
      await tester.tap(find.byTooltip('Text Maria Rodriguez'));
      await tester.pumpAndSettle();
      expect(links.opened.last, Uri(scheme: 'sms', path: '2255550123'));
    });

    testWidgets("a member doesn't see a profile phone that isn't shared, "
        'and does see a shared one, which dials when tapped', (tester) async {
      final members =
          withEmails([...people, testMembership('y', 'sam', name: 'Sam')])
            ..accountPhones['ann'] = '225 555 0100'
            ..contacts['y_maria'] = (phone: '(225) 555-0123', email: null);
      final links = FakeLinkOpener();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(
          user: const AuthUser(
            uid: 'sam',
            email: 'sam@example.com',
            emailVerified: true,
          ),
        ),
        groups: youth,
        memberRepo: members,
        linkOpener: links,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Ann Admin');
      expect(find.text('225 555 0100'), findsNothing);
      Navigator.of(tester.element(find.text('Ann Admin').last)).pop();
      await tester.pumpAndSettle();
      await openCard(tester, 'Maria Rodriguez');
      await tester.tap(find.text('(225) 555-0123'));
      await tester.pumpAndSettle();
      expect(links.opened, [Uri(scheme: 'tel', path: '2255550123')]);
      expect(members.accountContactAsks, isEmpty);
    });

    testWidgets("one phone row when it's the number they share, written "
        "any way, two when it isn't", (tester) async {
      final members = withEmails()
        ..accountPhones.addAll({'maria': '225-555-0123', 'ann': '225 555 0100'})
        ..contacts['y_maria'] = (phone: '(225) 555-0123', email: null)
        ..contacts['y_ann'] = (phone: '225 555 0199', email: null);
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Maria Rodriguez');
      expect(find.text('(225) 555-0123'), findsOneWidget);
      expect(find.text('225-555-0123'), findsNothing);
      expect(find.text(phoneLabel), findsNothing);
      Navigator.of(tester.element(find.text('(225) 555-0123'))).pop();
      await tester.pumpAndSettle();
      await openCard(tester, 'Ann Admin');
      expect(find.text('225 555 0199'), findsOneWidget);
      expect(find.text('225 555 0100'), findsOneWidget);
      expect(find.text(phoneLabel), findsOneWidget);
    });

    testWidgets('the Contact info row says admins and coaches also see the '
        "profile's phone and the account's email", (tester) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: withEmails(),
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Jordan');
      expect(
        find.text(
          'Everyone on Lightning U10 sees them on your card. Its admins and '
          "coaches also see your profile's phone and your account's email.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('a super admin sees it on a team they only visit', (
      tester,
    ) async {
      final members = withEmails();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(
          user: const AuthUser(
            uid: 'root',
            email: 'root@example.com',
            emailVerified: true,
            isSuperAdmin: true,
          ),
        ),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Maria Rodriguez');
      expect(cardEmail('maria.r@example.com'), findsOneWidget);
    });

    testWidgets("one row when it's the email they share, two when it isn't", (
      tester,
    ) async {
      final members = withEmails()
        ..contacts['y_maria'] = (phone: null, email: 'Maria.R@example.com')
        ..contacts['y_ann'] = (phone: null, email: 'ann.work@example.com');
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Maria Rodriguez');
      // The shared one, which the whole team sees, stands for both.
      expect(cardEmail('Maria.R@example.com'), findsOneWidget);
      expect(cardEmail('maria.r@example.com'), findsNothing);
      expect(find.text(label), findsNothing);
      Navigator.of(tester.element(cardEmail('Maria.R@example.com'))).pop();
      await tester.pumpAndSettle();
      await openCard(tester, 'Ann Admin');
      expect(cardEmail('ann.work@example.com'), findsOneWidget);
      expect(cardEmail('ann@example.com'), findsOneWidget);
      expect(find.text(label), findsOneWidget);
    });

    testWidgets("the card is whole when the server won't say", (tester) async {
      final members = withEmails()
        ..accountContactFails = const PermissionDenied('no');
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: youth,
        memberRepo: members,
      );
      await go(tester, '/g/y/team');
      await openCard(tester, 'Maria Rodriguez');
      expect(find.text(label), findsNothing);
      expect(find.text('Make admin'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('joining (INV-5, INV-7)', () {
    testWidgets('the code box says Continue and what a code is; the preview '
        'is pushed over it, so Back keeps the code (#20)', (tester) async {
      final invites = FakeInviteRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        invites: invites,
      );
      await tester.tap(find.text('Join a Team or Group'));
      await tester.pumpAndSettle();
      expect(
        find.text('8 letters and numbers from whoever invited you'),
        findsOneWidget,
      );
      // No sample code that looks filled in, and no Join here.
      expect(find.text('K7XP-M2QR'), findsNothing);
      expect(find.text('Join team'), findsNothing);
      await tester.enterText(find.byType(TextField), 'k7xp-m2qr');
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();

      // One short confirmation: the team, one Join, and the way back.
      expect(find.text('Join Thunder?'), findsOneWidget);
      expect(find.text('Softball · 12 members'), findsOneWidget);
      expect(find.text('Invited by Alex Kim'), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Join team'), findsOneWidget);
      expect(find.text('Open in app'), findsNothing);
      expect(find.textContaining('Installing the app first'), findsNothing);
      expect(find.byType(AppStoreBadge), findsNothing);
      expect(find.byType(GooglePlayBadge), findsNothing);
      expect(find.text('Join a Team or Group'), findsOneWidget);

      // Back: the box, with the code still in it.
      await tester.tap(find.byTooltip('Back').first);
      await tester.pumpAndSettle();
      expect(find.text('k7xp-m2qr'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Continue'), findsOneWidget);

      // "Not this team?" goes back too.
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not this team? Enter another code'));
      await tester.pumpAndSettle();
      expect(find.text('k7xp-m2qr'), findsOneWidget);
      expect(invites.redeemed, isEmpty);
    });

    testWidgets('the confirmation reads well: one heading, 48 px targets, '
        'contrast, and 200% text', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        invites: FakeInviteRepository(),
        size: const Size(390, 844),
      );
      await tester.tap(find.text('Join a Team or Group'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'K7XPM2QR');
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      final headers = find.semantics.byPredicate(
        (node) => node.flagsCollection.isHeader,
      );
      expect(headers, findsOne);
      final title = tester.getSemantics(find.text('Join Thunder?'));
      expect(title.label, 'Join Thunder?');
      expect(title.flagsCollection.isHeader, isTrue);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrast));
      handle.dispose();

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Join team'));
      expect(find.text('Join team'), findsOneWidget);
    });

    testWidgets('people already on the team go straight to it', (tester) async {
      final invites = FakeInviteRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: {'a': testGroup('a', 'Thunder')},
        memberships: [testMembership('a', 'coach')],
        invites: invites,
      );
      await go(tester, '/join/K7XPM2QR');
      expect(find.text('Join team'), findsNothing);
      expect(find.byTooltip('Add photos or a poll'), findsOneWidget);
      expect(invites.redeemed, isEmpty);
    });

    testWidgets('a signed-out visitor signs in with Google and joins', (
      tester,
    ) async {
      final invites = FakeInviteRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(),
        groups: {'a': testGroup('a', 'Thunder')},
        invites: invites,
      );
      await go(tester, '/join/K7XPM2QR');
      await tester.tap(find.text('Sign in to join'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(invites.redeemed, ['K7XPM2QR']);
    });

    testWidgets("email sign-in's old address, /sign-in/email, goes to "
        '/emaillogin and back to the invite after signing in', (tester) async {
      final invites = FakeInviteRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(),
        groups: {'a': testGroup('a', 'Thunder')},
        invites: invites,
      );
      final back = Uri.encodeComponent('/join/K7XPM2QR?join=1');
      await go(tester, '/sign-in/email?from=$back');
      await tester.enterText(find.byType(TextField).at(0), 'coach@example.com');
      await tester.enterText(find.byType(TextField).at(1), 'password');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(invites.redeemed, ['K7XPM2QR']);
    });

    testWidgets('a new account goes on to the invite after setup', (
      tester,
    ) async {
      final users = FakeUserRepository(needsSetup: true);
      final invites = FakeInviteRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(),
        users: users,
        invites: invites,
      );
      await go(tester, '/join/K7XPM2QR');
      await tester.tap(find.text('Sign in to join'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.textContaining('set up your profile'), findsOneWidget);
      await tester.tap(find.text("I'm 18 or older"));
      await tester.tap(find.textContaining('I agree to the Terms'));
      await tester.pumpAndSettle();
      final next = find.widgetWithText(FilledButton, 'Continue');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(invites.redeemed, ['K7XPM2QR']);
    });

    testWidgets('signed out, one main button: Sign in to join in an app, '
        'Continue in browser on the web with the code, and Open in app only '
        'on phones (#20)', (tester) async {
      final invites = FakeInviteRepository()
        ..previewed = const InvitePreview(
          groupId: 'a',
          name: 'Thunder',
          sport: Sport.softball,
          memberCount: 12,
          logoUrl: 'https://example.com/logo.jpg',
        );
      final opener = FakeLinkOpener();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(),
        invites: invites,
        linkOpener: opener,
      );
      await go(tester, '/join/K7XPM2QR');
      // In an app: Sign in to join, and nothing about installing it.
      expect(find.widgetWithText(FilledButton, 'Sign in to join'), findsOne);
      expect(find.text('Open in app'), findsNothing);
      expect(find.text('K7XP-M2QR'), findsNothing);
      expect(find.textContaining('Installing the app first'), findsNothing);
      final badge = tester.widget<TeamBadge>(find.byType(TeamBadge));
      expect(badge.imageUrl, 'https://example.com/logo.jpg');

      Future<void> browser({required bool onPhone}) async {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
              inviteRepositoryProvider.overrideWithValue(invites),
              linkOpenerProvider.overrideWithValue(opener),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: JoinScreen(
                code: 'K7XPM2QR',
                inBrowser: true,
                onPhone: onPhone,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // A computer's browser: Continue in browser, coral, and the code to
      // type into the app later; no app to open.
      await browser(onPhone: false);
      expect(
        find.widgetWithText(FilledButton, 'Continue in browser'),
        findsOneWidget,
      );
      expect(find.text('Open in app'), findsNothing);
      expect(find.text('K7XP-M2QR'), findsOneWidget);
      expect(find.textContaining('Installing the app first'), findsOneWidget);
      // Android (the tests' platform): Google Play's badge, not Apple's
      // (#126).
      expect(find.byType(GooglePlayBadge), findsOneWidget);
      expect(find.byType(AppStoreBadge), findsNothing);

      // A phone's browser: Open in app too, a quiet outlined button.
      await browser(onPhone: true);
      expect(find.byType(FilledButton), findsOneWidget);
      final open = find.widgetWithText(OutlinedButton, 'Open in app');
      expect(open, findsOneWidget);
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pump();
      expect(opener.opened.single.path, '/join/K7XPM2QR');
    });

    testWidgets('signed in from a link: the short confirmation, with Open in '
        'app only in a phone browser (#20)', (tester) async {
      Future<void> open({required bool web, required bool onPhone}) async {
        await pumpApp(
          tester,
          auth: FakeAuthRepository(user: coach),
          invites: FakeInviteRepository(),
          browser: FakeBrowserInfo(isWeb: web, onPhone: onPhone),
        );
        await go(tester, '/join/K7XPM2QR');
      }

      await open(web: false, onPhone: false);
      expect(find.text('Join Thunder?'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Join team'), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.text('Open in app'), findsNothing);
      expect(find.text('K7XP-M2QR'), findsNothing);
      expect(find.textContaining('Installing the app first'), findsNothing);
      expect(find.byType(AppStoreBadge), findsNothing);
      expect(find.byType(GooglePlayBadge), findsNothing);
      // Not from the code box: no "Not this team?".
      expect(find.textContaining('Not this team?'), findsNothing);

      // A computer's browser: the same.
      await open(web: true, onPhone: false);
      expect(find.text('Join Thunder?'), findsOneWidget);
      expect(find.text('Open in app'), findsNothing);
      expect(find.text('K7XP-M2QR'), findsNothing);

      // A phone's browser: Open in app, quiet, under Join team.
      await open(web: true, onPhone: true);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Open in app'), findsOne);
      expect(find.text('K7XP-M2QR'), findsNothing);
      expect(find.byType(AppStoreBadge), findsNothing);
      expect(find.byType(GooglePlayBadge), findsNothing);
    });

    // A signed-out browser's join page, with the link opener to look at.
    Future<FakeLinkOpener> pumpSignedOutBrowser(WidgetTester tester) async {
      final opener = FakeLinkOpener();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
            inviteRepositoryProvider.overrideWithValue(
              FakeInviteRepository()
                ..previewed = const InvitePreview(
                  groupId: 'a',
                  name: 'Thunder',
                  sport: Sport.softball,
                  memberCount: 12,
                ),
            ),
            linkOpenerProvider.overrideWithValue(opener),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: JoinScreen(code: 'K7XPM2QR', inBrowser: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return opener;
    }

    testWidgets(
      "an iPhone or iPad browser gets Apple's App Store badge and its credit "
      "line, and not Google Play's",
      (tester) async {
        final opener = await pumpSignedOutBrowser(tester);
        expect(
          find.bySemanticsLabel('Download on the App Store'),
          findsOneWidget,
        );
        expect(
          find.textContaining('App Store is a service mark of Apple Inc.'),
          findsOneWidget,
        );
        expect(find.byType(GooglePlayBadge), findsNothing);
        final art = find.descendant(
          of: find.byType(AppStoreBadge),
          matching: find.byType(Image),
        );
        // Apple's minimum is 40 points tall.
        expect(tester.widget<Image>(art).height, greaterThanOrEqualTo(40));
        final link = find.descendant(
          of: find.byType(AppStoreBadge),
          matching: find.byType(InkWell),
        );
        // The link has the artwork's full size before the image loads, as
        // tests never load it.
        expect(
          tester.getSize(link).width,
          greaterThan(AppStoreBadge.height * 2.9),
        );
        await tester.ensureVisible(link);
        await tester.tap(link);
        await tester.pump();
        expect(opener.opened.single.toString(), contains('apps.apple.com'));
        expect(opener.opened.single, LinkService.appStoreListing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "an Android browser gets Google Play's badge and its credit line, and "
      "not Apple's (#126)",
      (tester) async {
        final opener = await pumpSignedOutBrowser(tester);
        expect(find.bySemanticsLabel('Get it on Google Play'), findsOneWidget);
        expect(
          find.text(
            'Google Play and the Google Play logo are trademarks of Google '
            'LLC.',
          ),
          findsOneWidget,
        );
        expect(find.byType(AppStoreBadge), findsNothing);
        final art = find.descendant(
          of: find.byType(GooglePlayBadge),
          matching: find.byType(Image),
        );
        // No smaller than Apple's beside it, which is over its 40 points.
        expect(tester.widget<Image>(art).height, AppStoreBadge.height);
        final link = find.descendant(
          of: find.byType(GooglePlayBadge),
          matching: find.byType(InkWell),
        );
        // The artwork's full size before the image loads (564 by 168).
        expect(
          tester.getSize(link).width,
          greaterThan(GooglePlayBadge.height * 3.3),
        );
        await tester.ensureVisible(link);
        await tester.tap(link);
        await tester.pump();
        expect(opener.opened.single, LinkService.googlePlayListing);
        expect(
          opener.opened.single.toString(),
          'https://play.google.com/store/apps/details?id=app.getbattleplan',
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      "a computer's browser gets both badges, the App Store's first (#126)",
      (tester) async {
        await pumpSignedOutBrowser(tester);
        final apple = find.byType(AppStoreBadge);
        final google = find.byType(GooglePlayBadge);
        expect(apple, findsOneWidget);
        expect(google, findsOneWidget);
        expect(
          tester.getTopLeft(apple).dy,
          lessThan(tester.getTopLeft(google).dy),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    test('Open in app uses the app link, or an intent on Android', () {
      final page = Uri.parse('https://getbattleplan.app/app/join/K7XPM2QR');
      expect(
        JoinScreen.openInAppLink(page, 'K7XPM2QR', android: false).toString(),
        'https://getbattleplan.app/join/K7XPM2QR',
      );
      final intent = JoinScreen.openInAppLink(
        page,
        'K7XPM2QR',
        android: true,
      ).toString();
      expect(
        intent,
        startsWith('intent://getbattleplan.app/join/K7XPM2QR#Intent;'),
      );
      expect(intent, contains('scheme=https'));
      expect(intent, contains(Uri.encodeComponent(page.toString())));
    });
  });

  group('live pages (TEAM-3, PLAYER-6 on big teams)', () {
    test('reads every page, and follows changes to any of them', () async {
      final pages = <String?, StreamController<LivePage<int, String>>>{};
      final stream = livePages<int, String>(
        (after) => (pages[after] = StreamController()).stream,
      );
      final seen = <List<int>>[];
      final sub = stream.listen(seen.add);
      await Future<void>.delayed(Duration.zero);
      pages[null]!.add((items: [1, 2], next: 'p1'));
      await Future<void>.delayed(Duration.zero);
      expect(seen, isEmpty); // waits for page 2
      pages['p1']!.add((items: [3], next: null));
      await Future<void>.delayed(Duration.zero);
      expect(seen.last, [1, 2, 3]);
      pages['p1']!.add((items: [3, 4], next: null));
      await Future<void>.delayed(Duration.zero);
      expect(seen.last, [1, 2, 3, 4]);
      // The first page's end moves: later pages start over from it.
      pages[null]!.add((items: [1], next: null));
      await Future<void>.delayed(Duration.zero);
      expect(seen.last, [1]);
      await sub.cancel();
    });
  });
}
