// Special edition color schemes (#200, the owner 2026-12-20: "add theme #40
// the ugliest sweater green to a list of themes that only a super admin can
// see and allow super admins to make them available to teams temporarily.
// this is a special edition theme and once the team's default theme gets
// disabled the team should revert back to the theme is was before the
// switch. when this theme is applied to a theme it overrides the user's
// personal theme selection although they can then change it to whatever
// they want once the initial override happens."): Ugliest Sweater Green is
// in no picker; the Super Admin Panel's Themes lists it and turns it on and
// off for a team; while it's on everyone sees the team in it, over the
// team's default and a pick from before, until they pick another; and off
// puts back what was there, since nothing of the team's was changed.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_theme.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/back_chevron.dart';
import 'package:battleplan/core/widgets/camo.dart';
import 'package:battleplan/core/widgets/sweater_knit.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/theme_editor_screen.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/special_edition.dart';
import 'package:battleplan/features/plays/domain/play.dart';
import 'package:battleplan/features/plays/presentation/board_painter.dart';
import 'package:battleplan/features/plays/presentation/phone_board.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:battleplan/l10n/gen/app_localizations_en.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';
import 'helpers/scenes.dart';

const TeamScheme _sweater = TeamScheme.uglysweatergreen;
const _coach = AuthUser(
  uid: 'coach',
  email: 'coach@example.com',
  emailVerified: true,
);
const _boss = AuthUser(
  uid: 'boss',
  email: 'boss@example.com',
  displayName: 'Bea Boss',
  emailVerified: true,
  isSuperAdmin: true,
);

/// When the special edition was turned on.
final _since = DateTime(2026, 12, 20, 9);

/// Thunder with the special edition on since [_since], over its own
/// [teamDefault].
Group _special({TeamScheme? teamDefault = TeamScheme.army}) =>
    testGroup('a', 'Thunder').copyWith(
      colorScheme: teamDefault,
      specialScheme: _sweater,
      specialSchemeSince: _since,
    );

void main() {
  group('Ugliest Sweater Green, the scheme', () {
    test('is special: known to every list of schemes but no picker', () {
      expect(specialEditionSchemes, [_sweater]);
      expect(TeamScheme.values, contains(_sweater));
      expect(bootCampSchemes, isNot(contains(_sweater)));
      expect(ThemeCatalog.available, isNot(contains(_sweater)));
      // Not a saved theme's slot, and the slots still come last.
      expect(_sweater.isCustom, isFalse);
      expect(TeamScheme.values, [...builtInSchemes, ...customSchemes]);
    });

    test('is drawn as itself, named, and dark', () {
      final l10n = AppLocalizationsEn();
      expect(_sweater.look, _sweater);
      expect(_sweater.label(l10n), 'Ugliest Sweater Green');
      expect(
        _sweater.shortLabel(l10n),
        'Knitted green sweater, red trim, a string of lights',
      );
      expect(_sweater.isDark, isTrue);
      expect(
        SchemeRoles.of(_sweater).palette,
        same(CampPalette.uglySweaterGreen),
      );
      expect(SchemeRoles.of(_sweater).page, const Color(0xFF14522A));
      // Its own touches: knitted, with lights.
      const touches = CandyTouches.uglySweaterGreen;
      expect(touches.sweater, isTrue);
      expect(touches.knit, hasLength(3));
      expect(touches.lights, hasLength(5));
      // The others have none of them.
      for (final scheme in bootCampSchemes) {
        final other = SchemeRoles.builtIn(scheme).palette.touches;
        expect(other.sweater, isFalse, reason: scheme.value);
        expect(other.knit, isNull, reason: scheme.value);
        expect(other.lights, isNull, reason: scheme.value);
      }
    });

    test("the page's words read on the page and on each yarn knitted into "
        'it (4.5 to 1)', () {
      final roles = SchemeRoles.of(_sweater);
      const p = CampPalette.uglySweaterGreen;
      for (final under in [p.page, ...p.touches.knit!]) {
        for (final (name, color) in [
          ('text', roles.text),
          ('muted', roles.pageMuted),
        ]) {
          expect(
            ColorMath.contrast(color, under),
            greaterThanOrEqualTo(4.5),
            reason: '$name on $under',
          );
        }
      }
    });

    test('a knitted design repeats where every row is back where it began', () {
      // The page: rows of 1, 2, 4, 8 and 38 stitches, 5 px each.
      expect(KnitPainter.design.repeat, const Size(760, 180));
      // The headers: the same widths, 3 px each, 25 rows.
      expect(SweaterKnit.design.repeat, const Size(456, 75));
      // The wire swags between posts 104 apart.
      expect(LightString.wireAt(0), 2.5);
      expect(LightString.wireAt(52), 9.5);
      expect(LightString.wireAt(104), 2.5);
    });

    testWidgets('the page is knitted, and the headers under a string of '
        'lights, at any size and pixel ratio', (tester) async {
      for (final ratio in [1.0, 2.625, 3.0]) {
        tester.view.devicePixelRatio = ratio;
        tester.view.physicalSize = const Size(402, 874) * ratio;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.of(_sweater),
            home: const Scaffold(
              body: Column(
                children: [
                  CampHeader(child: SizedBox(height: 56, width: 402)),
                  Expanded(child: PageGround(child: SizedBox.expand())),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: '$ratio');
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is KnitPainter,
          ),
          findsOneWidget,
          reason: '$ratio',
        );
      }
    });

    // Whether the words of [text] are outlined, by their shadows.
    bool outlined(WidgetTester tester, Finder text) =>
        tester
            .renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)),
            )
            .text
            .style
            ?.shadows
            ?.isNotEmpty ??
        false;

    testWidgets("a page of words is knitted in the page's one color, and the "
        'words on a header are outlined (#209)', (tester) async {
      for (final scheme in [_sweater, TeamScheme.army]) {
        final sweater = scheme == _sweater;
        await goldenScreens['dues']!(tester, scheme: scheme);
        final knits = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<KnitPainter>();
        expect(knits, sweater ? isNotEmpty : isEmpty, reason: scheme.value);
        expect(knits.every((k) => k.plain), isTrue, reason: scheme.value);
        // "‹ Dues", the way back from Manage dues.
        expect(
          outlined(
            tester,
            find.descendant(
              of: find.byType(BackChevron),
              matching: find.text('Dues'),
            ),
          ),
          sweater,
          reason: scheme.value,
        );
      }
    });

    testWidgets('the words on its pictures are outlined, and nobody '
        "else's (#209)", (tester) async {
      for (final scheme in [_sweater, TeamScheme.army]) {
        await pumpSchedule(tester, scheme: scheme);
        final sweater = scheme == _sweater;
        for (final words in ['Past', 'Sync to my calendar']) {
          expect(
            outlined(tester, find.text(words)),
            sweater,
            reason: '$words, ${scheme.value}',
          );
        }
        // Not on the picked view's own tile.
        expect(outlined(tester, find.text('Upcoming')), isFalse);
      }
    });

    testWidgets("a phone's board is on the sweater, under its lights "
        '(#209)', (tester) async {
      // The knit is around the field, so every board's draws; a phone's
      // boards alone, since a picture of a play is seen in other schemes.
      for (final board in PlayBoard.values) {
        for (final scheme in [_sweater, TeamScheme.army]) {
          await pumpWhiteboard(
            tester,
            scheme: scheme,
            sport: Sport.soccer,
            board: board,
            variant: BoardVariant.full,
            elements: const [],
          );
          final why = '${board.name}, ${scheme.value}';
          expect(tester.takeException(), isNull, reason: why);
          final painters = tester
              .widgetList<CustomPaint>(find.byType(CustomPaint))
              .map((w) => w.painter);
          expect(
            painters.whereType<LightStringPainter>(),
            hasLength(scheme == _sweater ? 1 : 0),
            reason: why,
          );
          final ground = painters.whereType<BoardGroundPainter>().single;
          expect(
            ground.colors.sweater,
            scheme == _sweater ? same(CampPalette.uglySweaterGreen) : isNull,
            reason: why,
          );
          // The clock over a knitted top is white, over wood dark.
          final wood =
              board == PlayBoard.basketball || board == PlayBoard.volleyball;
          if (wood) {
            expect(
              tester
                  .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
                    find
                        .descendant(
                          of: find.byType(PhoneBoard),
                          matching: find.byType(
                            AnnotatedRegion<SystemUiOverlayStyle>,
                          ),
                        )
                        .first,
                  )
                  .value,
              scheme == _sweater
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              reason: why,
            );
          }
        }
      }
    });

    testWidgets("the panel's picture of it is knitted too", (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: CampThemePreview(palette: CampPalette.uglySweaterGreen),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is KnitPainter,
        ),
        findsOneWidget,
      );
    });
  });

  group('over a team (the domain)', () {
    final mine = testMembership('a', 'coach');

    test("with none on, a pick is a pick and the default is the admins'", () {
      final team = testGroup(
        'a',
        'Thunder',
      ).copyWith(colorScheme: TeamScheme.army);
      expect(team.shownDefault, TeamScheme.army);
      expect(team.pickOf(mine), isNull);
      expect(
        team.pickOf(mine.copyWith(colorScheme: TeamScheme.navy)),
        TeamScheme.navy,
      );
      // What it was picked over means nothing once the special is off.
      expect(
        team.pickOf(
          mine.copyWith(colorScheme: TeamScheme.navy, colorSchemeOver: 1),
        ),
        TeamScheme.navy,
      );
    });

    test('with one on, it is the default, a pick from before is set aside, '
        'and one made since counts', () {
      final team = _special();
      expect(team.shownDefault, _sweater);
      expect(team.pickOf(mine), isNull);
      // From before it was turned on: no mark, or an earlier one's.
      expect(team.pickOf(mine.copyWith(colorScheme: TeamScheme.navy)), isNull);
      expect(
        team.pickOf(
          mine.copyWith(
            colorScheme: TeamScheme.navy,
            colorSchemeOver: _since.millisecondsSinceEpoch - 1,
          ),
        ),
        isNull,
      );
      // Made over this one.
      expect(
        team.pickOf(
          mine.copyWith(
            colorScheme: TeamScheme.navy,
            colorSchemeOver: _since.millisecondsSinceEpoch,
          ),
        ),
        TeamScheme.navy,
      );
      // One turned on with no time (never written so) overrides every pick.
      expect(
        team
            .copyWith(specialSchemeSince: null)
            .pickOf(mine.copyWith(colorScheme: TeamScheme.navy)),
        isNull,
      );
    });

    test('resolveTeamScheme: my pick that counts, else the special, else '
        'the team default, else mine', () {
      expect(
        resolveTeamScheme(
          pick: TeamScheme.navy,
          special: _sweater,
          teamDefault: TeamScheme.army,
          mine: TeamScheme.light,
        ),
        TeamScheme.navy,
      );
      expect(
        resolveTeamScheme(
          pick: null,
          special: _sweater,
          teamDefault: TeamScheme.army,
          mine: TeamScheme.light,
        ),
        _sweater,
      );
      expect(
        resolveTeamScheme(
          pick: null,
          teamDefault: TeamScheme.army,
          mine: TeamScheme.light,
        ),
        TeamScheme.army,
      );
    });
  });

  group('a member of a team with one on', () {
    /// The scheme the screen with [text] on it is drawn in.
    TeamScheme drawnIn(WidgetTester tester, String text) =>
        GumdropColors.of(tester.element(find.text(text).first)).scheme;

    /// Whether [row] is the checked one.
    void expectPicked(
      WidgetTester tester,
      String row, {
      required bool picked,
    }) => expect(
      tester.getSemantics(
        find.bySemanticsLabel(RegExp('^${RegExp.escape(row)}, ')),
      ),
      isSemantics(isSelected: picked, isButton: true, hasTapAction: true),
    );

    /// Opens Thunder's Color scheme as the coach, my default Light.
    Future<void> open(
      WidgetTester tester, {
      required FakeGroupRepository groups,
      required FakeMemberRepository members,
      String path = '/g/a/scheme',
    }) async {
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: _coach),
        prefs: FakeLocalPrefs()..defaultSchemeValue = TeamScheme.light,
        users: FakeUserRepository()..colorScheme = TeamScheme.light,
        groupRepo: groups,
        memberRepo: members,
        size: const Size(400, 2200),
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
      await tester.pumpAndSettle();
    }

    testWidgets('sees the team in it, named as the team default for a '
        'limited time, over a pick from before', (tester) async {
      final groups = FakeGroupRepository({'a': _special()});
      final members = FakeMemberRepository([
        testMembership(
          'a',
          'coach',
          role: MemberRole.owner,
        ).copyWith(colorScheme: TeamScheme.navy),
      ]);
      await open(tester, groups: groups, members: members);
      expect(drawnIn(tester, 'Color scheme'), _sweater);
      expectPicked(
        tester,
        'Team default (Ugliest Sweater Green)',
        picked: true,
      );
      expect(find.text('Special edition, for a limited time'), findsOneWidget);
      expect(find.text('Set by the admins'), findsNothing);
      // The pick from before isn't checked, and isn't offered as special.
      expectPicked(tester, 'Navy Steel', picked: false);
      expect(find.text('Ugliest Sweater Green'), findsNothing);
      expect(
        find.textContaining('A special edition is on for a limited time.'),
        findsOneWidget,
      );
      // The checked row writes nothing, so the old pick is kept.
      await tester.tap(find.text('Team default (Ugliest Sweater Green)'));
      await tester.pumpAndSettle();
      expect(members.calls.where((c) => c.startsWith('scheme')), isEmpty);
      expect(members.memberships.single.colorScheme, TeamScheme.navy);
    });

    testWidgets('picks another, which shows from then on, and can go back '
        'to the special edition', (tester) async {
      final groups = FakeGroupRepository({'a': _special()});
      final members = FakeMemberRepository([
        testMembership('a', 'coach', role: MemberRole.owner),
      ]);
      await open(tester, groups: groups, members: members);
      await tester.tap(find.text('Navy Steel'));
      await tester.pumpAndSettle();
      expect(members.calls, contains('scheme a navy'));
      // Saved as made over this special edition.
      expect(
        members.memberships.single.colorSchemeOver,
        _since.millisecondsSinceEpoch,
      );
      expect(drawnIn(tester, 'Color scheme'), TeamScheme.navy);
      expectPicked(tester, 'Navy Steel', picked: true);
      expectPicked(
        tester,
        'Team default (Ugliest Sweater Green)',
        picked: false,
      );

      await tester.tap(find.text('Team default (Ugliest Sweater Green)'));
      await tester.pumpAndSettle();
      expect(members.calls, contains('scheme a cleared'));
      expect(members.memberships.single.colorSchemeOver, isNull);
      expect(drawnIn(tester, 'Color scheme'), _sweater);
    });

    testWidgets('picking the scheme they had before counts as a new pick', (
      tester,
    ) async {
      final groups = FakeGroupRepository({'a': _special()});
      final members = FakeMemberRepository([
        testMembership(
          'a',
          'coach',
          role: MemberRole.owner,
        ).copyWith(colorScheme: TeamScheme.navy),
      ]);
      await open(tester, groups: groups, members: members);
      await tester.tap(find.text('Navy Steel'));
      await tester.pumpAndSettle();
      expect(members.calls, contains('scheme a navy'));
      expect(drawnIn(tester, 'Color scheme'), TeamScheme.navy);
    });

    testWidgets('when it is turned off, sees what was there before: their '
        'pick, or the team default', (tester) async {
      final groups = FakeGroupRepository({'a': _special()});
      final members = FakeMemberRepository([
        testMembership('a', 'coach', role: MemberRole.owner),
      ]);
      await open(tester, groups: groups, members: members);
      expect(drawnIn(tester, 'Color scheme'), _sweater);
      // A super admin turns it off: the server takes the field away.
      groups.setGroup(
        groups.groups['a']!.copyWith(
          specialScheme: null,
          specialSchemeSince: null,
        ),
      );
      await tester.pumpAndSettle();
      expect(drawnIn(tester, 'Color scheme'), TeamScheme.army);
      expectPicked(tester, 'Team default (Army green)', picked: true);
      expect(find.text('Set by the admins'), findsOneWidget);
      expect(find.text('Special edition, for a limited time'), findsNothing);
    });

    testWidgets('when it is turned off, a pick from before it comes back', (
      tester,
    ) async {
      final groups = FakeGroupRepository({'a': _special()});
      final members = FakeMemberRepository([
        testMembership(
          'a',
          'coach',
          role: MemberRole.owner,
        ).copyWith(colorScheme: TeamScheme.sky),
      ]);
      await open(tester, groups: groups, members: members);
      expect(drawnIn(tester, 'Color scheme'), _sweater);
      groups.setGroup(
        groups.groups['a']!.copyWith(
          specialScheme: null,
          specialSchemeSince: null,
        ),
      );
      await tester.pumpAndSettle();
      expect(drawnIn(tester, 'Color scheme'), TeamScheme.sky);
      expectPicked(tester, 'Sky Blue', picked: true);
      // Nothing was written to put it back.
      expect(members.calls.where((c) => c.startsWith('scheme')), isEmpty);
    });

    testWidgets('Team settings names it on the Color scheme row', (
      tester,
    ) async {
      final groups = FakeGroupRepository({'a': _special()});
      final members = FakeMemberRepository([
        testMembership(
          'a',
          'coach',
          role: MemberRole.owner,
        ).copyWith(colorScheme: TeamScheme.navy),
      ]);
      await open(tester, groups: groups, members: members, path: '/g/a/info');
      expect(find.text('Team default (Ugliest Sweater Green)'), findsOneWidget);
      expect(find.text('Navy Steel'), findsNothing);
    });

    testWidgets("the team's admin is told it's on, on Team color scheme, "
        'and Reset for everyone names it', (tester) async {
      final groups = FakeGroupRepository({'a': _special()});
      final members = FakeMemberRepository([
        testMembership('a', 'coach', role: MemberRole.owner),
      ]);
      await open(
        tester,
        groups: groups,
        members: members,
        path: '/g/a/settings/color-scheme',
      );
      expect(find.byKey(const ValueKey('special-scheme-note')), findsOneWidget);
      expect(
        find.textContaining(
          'Ugliest Sweater Green, a special edition, is on for Thunder for a '
          'limited time.',
        ),
        findsOneWidget,
      );
      // The team's own default is still the one checked, and can change.
      expectPicked(tester, 'Army green', picked: true);
      expect(find.text('Ugliest Sweater Green'), findsNothing);
      await tester.tap(find.text('Sky Blue'));
      await tester.pumpAndSettle();
      expect(groups.groups['a']!.colorScheme, TeamScheme.sky);
      // Still the special edition for everyone.
      expect(drawnIn(tester, 'Reset for everyone'), _sweater);

      await tester.ensureVisible(find.text('Reset for everyone'));
      await tester.tap(find.text('Reset for everyone'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Everyone will see Thunder in Ugliest Sweater Green while the '
          'special edition is on, and in the choice here after it ends. They '
          'can still pick their own afterward.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a team with none on has no note', (tester) async {
      final groups = FakeGroupRepository({
        'a': testGroup('a', 'Thunder').copyWith(colorScheme: TeamScheme.army),
      });
      await open(
        tester,
        groups: groups,
        members: FakeMemberRepository([
          testMembership('a', 'coach', role: MemberRole.owner),
        ]),
        path: '/g/a/settings/color-scheme',
      );
      expect(find.byKey(const ValueKey('special-scheme-note')), findsNothing);
    });
  });

  group('the Super Admin Panel', () {
    AdminTeamRow row(String id, String name, {TeamPlan plan = .free}) =>
        AdminTeamRow(
          id: GroupId(id),
          name: name,
          sport: Sport.soccer,
          ownerName: 'Olive Owner',
          createdAt: DateTime(2026, 12),
          plan: plan,
        );

    /// Opens [path] as a super admin, on team "a" themselves.
    Future<(FakeAdminRepository, FakeGroupRepository)> open(
      WidgetTester tester,
      String path, {
      AuthUser user = _boss,
      Map<String, Group>? teams,
      Size size = const Size(1280, 2400),
    }) async {
      final groups = FakeGroupRepository(
        teams ??
            {
              'a': testGroup('a', 'Home team'),
              // On Premium, which the special editions come with (#201).
              't1': testGroup(
                't1',
                'Thunder',
              ).copyWith(colorScheme: TeamScheme.army, plan: TeamPlan.premium),
              't2': testGroup('t2', 'Lightning'),
            },
      );
      final admin = FakeAdminRepository(
        teams: [
          row('t1', 'Thunder', plan: .premium),
          row('t2', 'Lightning'),
        ],
      )..groups = groups;
      await pumpApp(
        tester,
        auth: FakeAuthRepository(user: user),
        admin: admin,
        groupRepo: groups,
        memberRepo: FakeMemberRepository([
          testMembership('a', user.uid, role: MemberRole.owner),
        ]),
        size: size,
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
      await tester.pumpAndSettle();
      return (admin, groups);
    }

    String location(WidgetTester tester) =>
        GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

    testWidgets('Themes lists the special edition themes under the twelve, '
        'with how many teams each is on for', (tester) async {
      final (admin, _) = await open(tester, '/admin/themes');
      expect(find.text('Special edition themes'), findsOneWidget);
      expect(find.textContaining('Only super admins see these.'), findsOne);
      expect(find.text('Ugliest Sweater Green'), findsOneWidget);
      expect(find.text('Not on for any team'), findsOneWidget);
      // Not among the twelve the editor changes.
      expect(
        find.byKey(const ValueKey('theme-uglysweatergreen')),
        findsNothing,
      );

      await tester.tap(find.text('Ugliest Sweater Green'));
      await tester.pumpAndSettle();
      expect(location(tester), '/admin/themes/special/uglysweatergreen');
      expect(find.byType(CampThemePreview), findsOneWidget);
      expect(find.text('Not on for any team.'), findsOneWidget);
      expect(admin.calls, isEmpty);
    });

    testWidgets('turns it on for a team found by name, after asking, and '
        'off again', (tester) async {
      final (admin, groups) = await open(
        tester,
        '/admin/themes/special/uglysweatergreen',
      );
      await tester.tap(find.text('Turn on for a team'));
      await tester.pumpAndSettle();
      expect(find.text('Turn on for which team?'), findsOneWidget);
      // The newest teams until something is typed.
      expect(find.byKey(const ValueKey('pick-team-t1')), findsOneWidget);
      expect(find.byKey(const ValueKey('pick-team-t2')), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'thu');
      // Once the typing stops for a moment.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pick-team-t2')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('pick-team-t1')));
      await tester.pumpAndSettle();

      expect(
        find.text('Turn on Ugliest Sweater Green for Thunder?'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Turning it off puts everything back as it was.'),
        findsOneWidget,
      );
      // Nothing yet.
      expect(admin.calls, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Turn on'));
      await tester.pumpAndSettle();
      expect(admin.calls, ['special t1 uglysweatergreen']);
      expect(
        find.text('Ugliest Sweater Green is on for Thunder.'),
        findsOneWidget,
      );
      expect(groups.groups['t1']!.specialScheme, _sweater);
      // The team's own default is as it was.
      expect(groups.groups['t1']!.colorScheme, TeamScheme.army);
      // Listed, with when.
      expect(find.byKey(const ValueKey('special-team-t1')), findsOneWidget);
      expect(find.textContaining('Since '), findsOneWidget);

      // It can't be picked a second time.
      await tester.tap(find.text('Turn on for a team'));
      await tester.pumpAndSettle();
      expect(find.text('Already on'), findsOneWidget);
      expect(
        tester
            .widget<ListTile>(find.byKey(const ValueKey('pick-team-t1')))
            .enabled,
        isFalse,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, 'Turn off'));
      await tester.pumpAndSettle();
      expect(
        find.text('Turn off Ugliest Sweater Green for Thunder?'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Turn off'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'special t1 off');
      expect(groups.groups['t1']!.specialScheme, isNull);
      expect(groups.groups['t1']!.colorScheme, TeamScheme.army);
      expect(find.text('Not on for any team.'), findsOneWidget);
    });

    testWidgets('Cancel turns nothing on, and a failure says so', (
      tester,
    ) async {
      final (admin, groups) = await open(
        tester,
        '/admin/themes/special/uglysweatergreen',
      );
      await tester.tap(find.text('Turn on for a team'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pick-team-t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);

      admin.failWith = const Offline();
      await tester.tap(find.text('Turn on for a team'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pick-team-t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Turn on'));
      await tester.pumpAndSettle();
      expect(admin.calls, isEmpty);
      expect(groups.groups['t1']!.specialScheme, isNull);
      expect(find.text('Not on for any team.'), findsOneWidget);
    });

    testWidgets("a team's page turns it on and off too, and says since when", (
      tester,
    ) async {
      final (admin, groups) = await open(tester, '/admin/teams/t1');
      expect(find.text('Special edition theme'), findsOneWidget);
      expect(find.textContaining('None is on.'), findsOneWidget);
      await tester.tap(find.text('Turn on Ugliest Sweater Green'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Turn on'));
      await tester.pumpAndSettle();
      expect(admin.calls, contains('special t1 uglysweatergreen'));
      expect(
        find.textContaining('Ugliest Sweater Green is on, since '),
        findsOneWidget,
      );
      expect(find.text('Turn on Ugliest Sweater Green'), findsNothing);

      await tester.tap(find.text('Turn off Ugliest Sweater Green'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Turn off'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'special t1 off');
      expect(groups.groups['t1']!.specialScheme, isNull);
      expect(find.textContaining('None is on.'), findsOneWidget);
    });

    // #201: "The only two things added to the premium tier is to add the
    // special edition themes, which includes the ugly sweater theme".
    testWidgets('only a team whose plan has them can have one turned on', (
      tester,
    ) async {
      final (admin, _) = await open(
        tester,
        '/admin/themes/special/uglysweatergreen',
      );
      await tester.tap(find.text('Turn on for a team'));
      await tester.pumpAndSettle();
      // Lightning is on Free: listed, says why, and can't be picked.
      expect(find.text('Not in its plan, Free'), findsOneWidget);
      expect(
        tester
            .widget<ListTile>(find.byKey(const ValueKey('pick-team-t2')))
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<ListTile>(find.byKey(const ValueKey('pick-team-t1')))
            .enabled,
        isTrue,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Its page has no button, and says to change its plan first.
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/admin/teams/t2');
      await tester.pumpAndSettle();
      expect(find.text('Special edition theme'), findsOneWidget);
      expect(
        find.textContaining("Its plan, Free, doesn't have special edition"),
        findsOneWidget,
      );
      expect(find.text('Turn on Ugliest Sweater Green'), findsNothing);
      expect(admin.calls, isEmpty);
    });

    testWidgets('one left on a team that is not on Premium can still be '
        'turned off', (tester) async {
      final (admin, groups) = await open(
        tester,
        '/admin/teams/t2',
        teams: {
          'a': testGroup('a', 'Home team'),
          't1': testGroup('t1', 'Thunder'),
          't2': testGroup(
            't2',
            'Lightning',
          ).copyWith(specialScheme: _sweater, specialSchemeSince: _since),
        },
      );
      expect(
        find.textContaining('Ugliest Sweater Green is on, since '),
        findsOneWidget,
      );
      await tester.tap(find.text('Turn off Ugliest Sweater Green'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Turn off'));
      await tester.pumpAndSettle();
      expect(admin.calls.last, 'special t2 off');
      expect(groups.groups['t2']!.specialScheme, isNull);
      expect(find.text('Turn on Ugliest Sweater Green'), findsNothing);
    });

    testWidgets('an address for a scheme that is not special goes to '
        'Themes, and nobody but a super admin gets in', (tester) async {
      await open(tester, '/admin/themes/special/navy');
      expect(location(tester), '/admin/themes');
    });

    testWidgets('a coach is kept out', (tester) async {
      await open(
        tester,
        '/admin/themes/special/uglysweatergreen',
        user: _coach,
      );
      expect(find.text('Turn on for a team'), findsNothing);
      expect(location(tester), isNot(startsWith('/admin')));
    });
  });
}
