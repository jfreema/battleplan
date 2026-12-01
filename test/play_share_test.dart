// Sharing a play with another team (SPEC BOARD-6, #141, owner's request
// 2026-12-01: "come up with a way for plays to be shared across teams.
// Like if one coach wants to share his play with others that they can then
// import into their own Team's playbook."): a coach shares a copy under a
// code, as a link; another coach opens it, or types the code under Saved
// plays, and adds a copy of their own to a team they draw plays for.
import 'dart:async';
import 'dart:math';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/plays/data/firestore_play_repository.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/domain/play_share.dart';
import 'package:battleplan/features/plays/presentation/shared_play_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

void main() {
  // Emma is on the roster, labeled by name; 12 is a roster player's
  // number; SS is a position typed by hand.
  final play = Play(
    id: const PlayId('p9'),
    groupId: const GroupId('a'),
    board: PlayBoard.baseball,
    variant: BoardVariant.full,
    title: 'Bunt defense',
    note: 'Corners crash.',
    steps: const [
      PlayStep(
        elements: [
          BoardElement.marker(
            id: 'm1',
            at: (x: 0.5, y: 0.5),
            side: MarkerSide.team,
            label: 'Emma',
            playerId: PlayerId('emma'),
          ),
          BoardElement.marker(
            id: 'm2',
            at: (x: 0.4, y: 0.5),
            side: MarkerSide.team,
            label: '12',
            playerId: PlayerId('noah'),
          ),
          BoardElement.marker(
            id: 'm3',
            at: (x: 0.3, y: 0.5),
            side: MarkerSide.team,
            label: 'SS',
          ),
          BoardElement.note(id: 'n1', at: (x: 0.2, y: 0.2), text: 'Go'),
        ],
      ),
      PlayStep(),
    ],
    updatedAt: DateTime(2026, 12),
  );

  group('the rules (BOARD-6)', () {
    test("a code is ten letters and digits that can't be mistaken", () {
      final codes = {for (var i = 0; i < 200; i++) newShareCode()};
      // No two alike.
      expect(codes, hasLength(200));
      for (final code in codes) {
        expect(code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{10}$')));
        expect(parseShareCode(code), code);
      }
      expect(Limits.playShareCodeLength, 10);
      // With its own dice, it's the same each time.
      expect(newShareCode(Random(1)), newShareCode(Random(1)));
    });

    test('a typed code is read whatever its capitals, spaces and dashes', () {
      expect(parseShareCode(' 7k3f9-qxm2b '), '7K3F9QXM2B');
      expect(parseShareCode('7K3F9 QXM2B'), '7K3F9QXM2B');
      expect(showShareCode('7K3F9QXM2B'), '7K3F9-QXM2B');
      for (final bad in [
        '',
        '7K3F9',
        '7K3F9QXM2B2',
        // O, 0, I and 1 are never in one.
        '7K3F9QXM2O',
        '7K3F9QXM20',
        '7K3F9QXM2I',
        '7K3F9QXM21',
        '7K3F9_QXM2',
      ]) {
        expect(parseShareCode(bad), isNull, reason: bad);
      }
    });

    test("a shared copy has none of the team's players in it", () {
      final copy = shareablePlay(play);
      expect(copy.title, 'Bunt defense');
      expect(copy.note, 'Corners crash.');
      expect(copy.steps, hasLength(2));
      final markers = copy.steps.first.elements.whereType<MarkerElement>();
      expect(markers.map((m) => m.playerId), everyElement(isNull));
      // A name is dropped; a number and a position typed by hand stay.
      expect(markers.map((m) => m.label), ['', '12', 'SS']);
      expect(copy.steps.first.elements.last, play.steps.first.elements.last);
    });
  });

  group('saving (BOARD-6, data)', () {
    test('a copy is saved under its code, and read back by it', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestorePlayRepository(db, newCode: () => 'ABCDE23456');
      final code = await repo.share(play, const UserId('coach'), 'Coach Pat');
      expect(code, 'ABCDE23456');
      final raw = (await db.collection('playShares').doc(code).get()).data()!;
      expect(raw.keys.toSet(), {
        'groupId',
        'board',
        'variant',
        'title',
        'note',
        'steps',
        'sharedBy',
        'sharedByName',
        'createdAt',
      });
      expect(raw['groupId'], 'a');
      expect(raw['sharedBy'], 'coach');
      expect(raw['sharedByName'], 'Coach Pat');
      // No roster player in what's stored.
      final elements =
          ((raw['steps'] as List).first as Map)['elements'] as List;
      expect(elements.map((e) => (e as Map)['p']), everyElement(isNull));
      expect(elements.map((e) => (e as Map)['l']), [null, '12', 'SS', null]);

      final shared = (await repo.shared(code))!;
      expect(shared.code, code);
      expect(shared.sharedByName, 'Coach Pat');
      final copy = shareablePlay(play);
      expect(shared.play.board, copy.board);
      expect(shared.play.variant, copy.variant);
      expect(shared.play.title, copy.title);
      expect(shared.play.note, copy.note);
      expect(shared.play.steps, copy.steps);
      final created = (raw['createdAt'] as dynamic).toDate() as DateTime;
      expect(
        shared.expiresAt,
        created.add(const Duration(days: Limits.playShareDays)),
      );
      // Another code has nothing.
      expect(await repo.shared('ZZZZZ99999'), isNull);
    });
  });

  group('the screens (BOARD-6)', () {
    const coach = AuthUser(
      uid: 'coach',
      email: 'coach@example.com',
      emailVerified: true,
    );
    final teams = {
      'a': testGroup('a', 'Thunder').copyWith(sport: Sport.softball),
      'b': testGroup('b', 'Lightning').copyWith(sport: Sport.softball),
      'c': testGroup('c', 'Storm').copyWith(sport: Sport.softball),
    };
    // Pat's play, from another team.
    SharedPlay pats() => (
      code: 'PATSS23456',
      play: (
        board: PlayBoard.baseball,
        variant: BoardVariant.full,
        title: 'Squeeze',
        note: 'On the first pitch.',
        steps: const [PlayStep(), PlayStep()],
      ),
      sharedByName: 'Pat Lee',
      expiresAt: DateTime(2027),
    );

    /// The coach: Thunder's admin, a play maker on Lightning, and only a
    /// member of Storm.
    Future<void> open(
      WidgetTester tester, {
      required FakePlayRepository plays,
      required String path,
      FakeSharer? sharer,
    }) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: teams,
        memberships: [
          testMembership('a', 'coach', role: MemberRole.admin, name: 'Coach J'),
          testMembership('b', 'coach').copyWith(playMaker: true),
          testMembership('c', 'coach'),
        ],
        playRepo: plays,
        sharer: sharer,
        size: const Size(1024, 1366),
      );
      unawaited(
        GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a coach shares a play: a link to send, and its code', (
      tester,
    ) async {
      final plays = FakePlayRepository([play]);
      final sharer = FakeSharer();
      await open(tester, plays: plays, path: '/g/a/plays/p9', sharer: sharer);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share with another team'));
      await tester.pumpAndSettle();
      // Shared as the coach, by their name on the team.
      expect(plays.calls, ['share p9 by Coach J']);
      expect(find.byType(ShareWithTeamDialog), findsOneWidget);
      expect(find.text('ABCDE-23456'), findsOneWidget);
      expect(find.textContaining('30 days'), findsOneWidget);
      expect(
        find.textContaining("players' names are left off"),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Share'));
      await tester.pumpAndSettle();
      expect(sharer.shared, hasLength(1));
      expect(sharer.shared.single, endsWith('/teams/play/ABCDE23456'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.byType(ShareWithTeamDialog), findsNothing);
    });

    testWidgets("where a link can't be shared, it's copied", (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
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
      await open(
        tester,
        plays: FakePlayRepository([play]),
        path: '/g/a/plays/p9',
        sharer: FakeSharer()..linksShare = false,
      );
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share with another team'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Share'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Copy link'));
      await tester.pumpAndSettle();
      expect(copied.single, endsWith('/teams/play/ABCDE23456'));
      expect(find.text('Link copied.'), findsOneWidget);
    });

    testWidgets('a share that fails says so, and shows no code', (
      tester,
    ) async {
      final plays = FakePlayRepository([play])
        ..failure = const Offline('unavailable');
      await open(tester, plays: plays, path: '/g/a/plays/p9');
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share with another team'));
      await tester.pumpAndSettle();
      expect(find.byType(ShareWithTeamDialog), findsNothing);
      expect(find.textContaining("Couldn't share the play"), findsOneWidget);
    });

    testWidgets('a member has no Share with another team, and no Import', (
      tester,
    ) async {
      final plays = FakePlayRepository([
        play.copyWith(groupId: const GroupId('c')),
      ]);
      await open(tester, plays: plays, path: '/g/c/plays/p9');
      expect(find.text('Bunt defense'), findsWidgets);
      expect(find.byTooltip('More'), findsNothing);
      unawaited(
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .push('/g/c/plays/saved'),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Import a play'), findsNothing);
    });

    testWidgets('a link opens the play, to add to a team the coach draws '
        'plays for', (tester) async {
      final plays = FakePlayRepository()..shares['PATSS23456'] = pats();
      await open(tester, plays: plays, path: sharedPlayPath('PATSS23456'));
      expect(find.text('Squeeze'), findsOneWidget);
      expect(find.text('Shared by Pat Lee'), findsOneWidget);
      expect(find.text('On the first pitch.'), findsOneWidget);
      expect(find.text('Step 1 of 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Next step'));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 2'), findsOneWidget);
      // The admin's team and the play maker's; not the one they're only
      // a member of.
      expect(find.text('Add to Thunder'), findsOneWidget);
      expect(find.text('Add to Lightning'), findsOneWidget);
      expect(find.text('Add to Storm'), findsNothing);
      await tester.tap(find.text('Add to Lightning'));
      await tester.pumpAndSettle();
      // A play of Lightning's own, as it was shared, and it's open.
      final added = plays.plays.single;
      expect(added.groupId, const GroupId('b'));
      expect(added.title, 'Squeeze');
      expect(added.note, 'On the first pitch.');
      expect(added.steps, hasLength(2));
      expect(added.createdBy, 'coach');
      expect(
        GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path,
        '/g/b/plays/${added.id.value}',
      );
    });

    testWidgets('Import a play takes the code, and adds the play to that '
        'team', (tester) async {
      final plays = FakePlayRepository()..shares['PATSS23456'] = pats();
      await open(tester, plays: plays, path: '/g/a/plays/saved');
      await tester.tap(find.byTooltip('Import a play'));
      await tester.pumpAndSettle();
      // Not a code: it says so, and stays.
      await tester.enterText(find.widgetWithText(TextField, 'Code'), 'squeeze');
      await tester.tap(find.text('Find play'));
      await tester.pumpAndSettle();
      expect(find.textContaining('10 letters and numbers'), findsOneWidget);
      expect(plays.calls, isEmpty);
      // As it's read off a text: lowercase, with its dash.
      await tester.enterText(
        find.widgetWithText(TextField, 'Code'),
        'patss-23456',
      );
      await tester.tap(find.text('Find play'));
      await tester.pumpAndSettle();
      expect(find.text('Shared by Pat Lee'), findsOneWidget);
      // Only the team it was opened from.
      expect(find.text('Add to Thunder'), findsOneWidget);
      expect(find.text('Add to Lightning'), findsNothing);
      await tester.tap(find.text('Add to Thunder'));
      await tester.pumpAndSettle();
      expect(plays.plays.single.groupId, const GroupId('a'));
      expect(find.textContaining("Added to Thunder's plays"), findsOneWidget);
    });

    testWidgets("a code that's past its days, or was never one, says the "
        "play isn't shared anymore", (tester) async {
      final plays = FakePlayRepository();
      await open(tester, plays: plays, path: sharedPlayPath('GGGGG23456'));
      expect(find.textContaining("isn't shared anymore"), findsOneWidget);
      expect(find.textContaining('Add to'), findsNothing);
    });

    testWidgets("a play that can't be read offers to try again", (
      tester,
    ) async {
      final plays = FakePlayRepository()
        ..shares['PATSS23456'] = pats()
        ..failure = const Offline('unavailable');
      await open(tester, plays: plays, path: sharedPlayPath('PATSS23456'));
      expect(find.textContaining("Couldn't open the play"), findsOneWidget);
      plays.failure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Shared by Pat Lee'), findsOneWidget);
    });

    testWidgets("someone who draws no team's plays is told what it takes", (
      tester,
    ) async {
      final plays = FakePlayRepository()..shares['PATSS23456'] = pats();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: coach),
        groups: teams,
        memberships: [testMembership('c', 'coach')],
        playRepo: plays,
      );
      unawaited(
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .push(sharedPlayPath('PATSS23456')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Squeeze'), findsOneWidget);
      expect(find.textContaining('admins or play makers'), findsOneWidget);
      expect(find.textContaining('Add to'), findsNothing);
    });
  });
}
