// The Super Admin Panel's Dues tags (#176, owner's go 2026-12-07; SPEC
// ADMIN-12): each dues tag's words and its colors on light and on dark
// schemes, and the days Due soon and Past due start, for everyone; a
// preview in all twelve schemes that warns where two tags look nearly the
// same; checked before saving, and only for super admins.
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/color_math.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/theme_readability.dart' show nearlySame;
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/dues/domain/due_tags.dart';
import 'package:battleplan/features/dues/dues.dart'
    show DueTagPill, dueTagLook, tagOnDark;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

const _boss = AuthUser(
  uid: 'boss',
  email: 'boss@example.com',
  displayName: 'Bea Boss',
  emailVerified: true,
  isSuperAdmin: true,
);
const _coach = AuthUser(
  uid: 'coach',
  email: 'coach@example.com',
  emailVerified: true,
);

void main() {
  Future<FakeAdminRepository> open(
    WidgetTester tester, {
    String path = '/admin/dues-tags',
    AuthUser user = _boss,
    AppConfig config = const AppConfig(),
    Size size = const Size(800, 8000),
  }) async {
    final admin = FakeAdminRepository(config: config);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: user),
      admin: admin,
      groups: {'a': testGroup('a', 'Thunder')},
      memberships: [testMembership('a', user.uid, role: MemberRole.owner)],
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await tester.pumpAndSettle();
    return admin;
  }

  String location(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

  /// Picks [hex] for [tag] on light or [dark] schemes by its code.
  Future<void> setColor(
    WidgetTester tester,
    DueTag tag,
    String hex, {
    bool dark = false,
  }) async {
    final key = ValueKey('color-${tag.value}-${dark ? 'dark' : 'light'}');
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('colorCode')), hex);
    await tester.tap(find.widgetWithText(FilledButton, 'Use'));
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
  }

  testWidgets('Dues tags is a section of the Super Admin Panel, for super '
      'admins only', (tester) async {
    await open(tester, path: '/admin', size: const Size(1280, 3000));
    await tester.tap(find.text('Dues tags').first);
    await tester.pumpAndSettle();
    expect(location(tester), '/admin/dues-tags');
    expect(find.text('Money tags'), findsOneWidget);
    expect(find.text('Date tags'), findsOneWidget);
  });

  testWidgets("someone who isn't a super admin is sent away", (tester) async {
    await open(tester, user: _coach);
    expect(location(tester), isNot('/admin/dues-tags'));
    expect(find.text('Money tags'), findsNothing);
  });

  testWidgets('the preview draws every tag in all twelve schemes, and '
      'follows the words as they are typed', (tester) async {
    await open(tester);
    for (final scheme in bootCampSchemes) {
      final row = find.byKey(ValueKey('preview-${scheme.value}'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.byType(DueTagPill)),
        findsNWidgets(DueTag.values.length),
      );
    }
    // Light, Sky Blue, Desert Tan and Sugar Rush are the light schemes as
    // the app ships.
    expect(
      find.textContaining(
        'The light schemes (Light, Sky Blue, Desert Tan, Sugar Rush) use',
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const ValueKey('words-pastDue')), 'Late');
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('preview-army')),
        matching: find.text('Late'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('saves words, a color for light schemes and one for dark, and '
      'the days, for everyone', (tester) async {
    final admin = await open(tester);
    await tester.enterText(
      find.byKey(const ValueKey('words-pastDue')),
      '  Late ',
    );
    // The app's own word is the same as none.
    await tester.enterText(
      find.byKey(const ValueKey('words-unpaid')),
      'Unpaid',
    );
    await setColor(tester, DueTag.pastDue, '#B91C1C');
    await setColor(tester, DueTag.pastDue, '#FF6259', dark: true);
    expect(find.text('#B91C1C'), findsOneWidget);
    expect(find.text('#FF6259'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('days-soonDays')), '3');
    await tester.enterText(find.byKey(const ValueKey('days-pastDueDays')), '5');
    await tapSave(tester);
    const saved = DueTagSettings(
      labels: {
        'en': {DueTag.pastDue: 'Late'},
      },
      lightColors: {DueTag.pastDue: 0xFFB91C1C},
      darkColors: {DueTag.pastDue: 0xFFFF6259},
      soonDays: 3,
      pastDueDays: 5,
    );
    expect(admin.savedDueTags, [saved]);
    expect(admin.config.dueTags, saved);
    expect(find.text('Dues tags saved. Everyone sees them now.'), findsOne);
  });

  testWidgets("other languages' words stay as they were", (tester) async {
    final admin = await open(
      tester,
      config: const AppConfig(
        dueTags: DueTagSettings(
          labels: {
            'en': {DueTag.paid: 'Done'},
            'es': {DueTag.pastDue: 'Atrasado'},
          },
        ),
      ),
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-paid')))
          .controller!
          .text,
      'Done',
    );
    await tester.enterText(find.byKey(const ValueKey('words-paid')), '');
    await tapSave(tester);
    expect(admin.savedDueTags.single.labels, {
      'es': {DueTag.pastDue: 'Atrasado'},
    });
  });

  testWidgets('days out of range are refused before saving', (tester) async {
    final admin = await open(tester);
    await tester.enterText(find.byKey(const ValueKey('days-soonDays')), '31');
    await tester.enterText(find.byKey(const ValueKey('days-pastDueDays')), '0');
    await tapSave(tester);
    expect(find.text('Enter a whole number from 0 to 30.'), findsOneWidget);
    expect(find.text('Enter a whole number from 1 to 90.'), findsOneWidget);
    expect(admin.savedDueTags, isEmpty);
    // Blank is refused too; 0 turns Due soon off and is fine.
    await tester.enterText(find.byKey(const ValueKey('days-soonDays')), '0');
    await tester.enterText(find.byKey(const ValueKey('days-pastDueDays')), '');
    await tapSave(tester);
    expect(find.text('Enter a whole number from 0 to 30.'), findsNothing);
    expect(admin.savedDueTags, isEmpty);
    await tester.enterText(find.byKey(const ValueKey('days-pastDueDays')), '1');
    await tapSave(tester);
    expect(
      admin.savedDueTags.single,
      const DueTagSettings(soonDays: 0, pastDueDays: 1),
    );
  });

  testWidgets('a color like another tag on the same schemes is warned about, '
      'not refused; the original puts it back as it ships', (tester) async {
    final admin = await open(tester);
    // Due today in Past due's red on light schemes.
    await setColor(tester, DueTag.dueToday, '#D4343C');
    expect(
      find.text(
        'Due today and Past due look nearly the same on Light, Sky Blue, '
        'Desert Tan, Sugar Rush.',
      ),
      findsOneWidget,
    );
    await tapSave(tester);
    expect(admin.savedDueTags.single.lightColors, {
      DueTag.dueToday: 0xFFD4343C,
    });
    // Use the original: as it ships again, so no warning.
    final key = find.byKey(const ValueKey('color-dueToday-light'));
    await tester.ensureVisible(key);
    await tester.tap(key);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use the original'));
    await tester.pumpAndSettle();
    expect(find.textContaining('look nearly the same'), findsNothing);
    expect(find.text('As it ships'), findsNWidgets(14));
  });

  testWidgets('Put back as they ship asks, then puts every tag back for '
      'everyone', (tester) async {
    final admin = await open(
      tester,
      config: const AppConfig(
        dueTags: DueTagSettings(
          labels: {
            'en': {DueTag.paid: 'Done'},
          },
          darkColors: {DueTag.paid: 0xFF00AA00},
          pastDueDays: 3,
        ),
      ),
    );
    final back = find.widgetWithText(TextButton, 'Put back as they ship');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('Put the dues tags back as they ship?'), findsOneWidget);
    await tester.tap(
      find.widgetWithText(FilledButton, 'Put back as they ship'),
    );
    await tester.pumpAndSettle();
    expect(admin.savedDueTags, [const DueTagSettings()]);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('days-pastDueDays')))
          .controller!
          .text,
      '10',
    );
    expect(find.text('The dues tags are back as they ship.'), findsOneWidget);
  });

  test('light schemes are Light, Sky Blue, Desert Tan and Sugar Rush as the '
      'app ships; the rest are dark, page and cards alike', () {
    expect(
      [
        for (final s in bootCampSchemes)
          if (!tagOnDark(GumdropColors.forScheme(s))) s,
      ],
      [
        TeamScheme.light,
        TeamScheme.sky,
        TeamScheme.deserttan,
        TeamScheme.sugarrush,
      ],
    );
    for (final s in bootCampSchemes) {
      expect(
        tagOnDark(GumdropColors.forScheme(s, onCard: true)),
        tagOnDark(GumdropColors.forScheme(s)),
        reason: s.value,
      );
    }
  });

  test('a color a super admin picks is always lettered to read 4.5:1, and '
      'gets an edge where it nearly matches what it sits on', () {
    // A sweep of faces: greys from black to white, and the hue wheel at
    // three lightnesses.
    final faces = [
      for (var v = 0; v <= 255; v += 15) Color.fromARGB(255, v, v, v),
      for (final l in [30.0, 55.0, 85.0])
        for (var h = 0.0; h < 360; h += 30) ColorMath.fromLch(l, 60, h),
    ];
    for (final s in bootCampSchemes) {
      for (final onCard in [false, true]) {
        final c = GumdropColors.forScheme(s, onCard: onCard);
        final behind = onCard ? c.surface : c.page;
        for (final face in faces) {
          for (final tag in DueTag.values) {
            final tags = DueTagSettings(
              lightColors: {tag: face.toARGB32()},
              darkColors: {tag: face.toARGB32()},
            );
            final look = dueTagLook(c, tag, tags);
            final why =
                '${s.value} ${onCard ? 'card' : 'page'} '
                '${ColorMath.hex(face)}';
            expect(look.face, face, reason: why);
            expect(
              ColorMath.contrast(look.text, face),
              greaterThanOrEqualTo(4.5),
              reason: why,
            );
            final alike = ColorMath.deltaE(face, behind) < nearlySame;
            expect(look.edge != null, alike, reason: why);
            if (look.edge case final edge?) {
              expect(
                ColorMath.deltaE(edge, behind),
                greaterThan(ColorMath.deltaE(face, behind)),
                reason: why,
              );
            }
          }
        }
      }
    }
  });

  test('each tag takes the color for the kind of scheme it sits on, and '
      'its shipped look where none is set', () {
    const tags = DueTagSettings(
      lightColors: {DueTag.pastDue: 0xFF7F1D1D},
      darkColors: {DueTag.unpaid: 0xFF1E3A8A},
    );
    final light = GumdropColors.forScheme(TeamScheme.light);
    final dark = GumdropColors.forScheme(TeamScheme.dark);
    expect(
      dueTagLook(light, DueTag.pastDue, tags).face,
      const Color(0xFF7F1D1D),
    );
    expect(
      dueTagLook(dark, DueTag.pastDue, tags),
      dueTagLook(dark, DueTag.pastDue),
    );
    expect(dueTagLook(dark, DueTag.unpaid, tags).face, const Color(0xFF1E3A8A));
    expect(
      dueTagLook(light, DueTag.unpaid, tags),
      dueTagLook(light, DueTag.unpaid),
    );
    // The deep red reads only in white; the scheme's ink where it reads.
    expect(
      dueTagLook(light, DueTag.pastDue, tags).text,
      const Color(0xFFFFFFFF),
    );
    expect(
      dueTagLook(
        light,
        DueTag.paid,
        const DueTagSettings(lightColors: {DueTag.paid: 0xFFFFE08A}),
      ).text,
      light.ink,
    );
  });

  test('settings go to the server and come back as they were, and are '
      'checked before they go', () {
    const tags = DueTagSettings(
      labels: {
        'en': {DueTag.pastDue: 'Late', DueTag.unpaid: 'Owes'},
        'es': {DueTag.pastDue: 'Atrasado'},
      },
      lightColors: {DueTag.pastDue: 0xFFB91C1C, DueTag.paid: 0xFF15803D},
      darkColors: {DueTag.dueToday: 0xFFFF8FC8},
      soonDays: 0,
      pastDueDays: 90,
    );
    expect(dueTagsFromConfig(dueTagsToConfig(tags)), tags);
    expect(
      dueTagsFromConfig(dueTagsToConfig(const DueTagSettings())),
      const DueTagSettings(),
    );
    expect(const DueTagSettings().isShipped, isTrue);
    expect(tags.isShipped, isFalse);
    expect(tags.label(DueTag.pastDue, 'es'), 'Atrasado');
    expect(tags.label(DueTag.unpaid, 'es'), isNull);
    expect(tags.label(DueTag.paid, 'en'), isNull);
    expect(tags.color(DueTag.pastDue, dark: false), 0xFFB91C1C);
    expect(tags.color(DueTag.pastDue, dark: true), isNull);
    expect(dueTagProblems(tags), isEmpty);
    for (final (soon, past, problems) in [
      (-1, 10, {DueTagProblem.soonDays}),
      (31, 10, {DueTagProblem.soonDays}),
      (7, 0, {DueTagProblem.pastDueDays}),
      (7, 91, {DueTagProblem.pastDueDays}),
      (30, 1, <DueTagProblem>{}),
      (-1, 0, {DueTagProblem.soonDays, DueTagProblem.pastDueDays}),
    ]) {
      expect(
        dueTagProblems(DueTagSettings(soonDays: soon, pastDueDays: past)),
        problems,
        reason: '$soon $past',
      );
    }
    for (final bad in ['a\nb', 'tab\there', '\u007F']) {
      expect(dueTagLabelBad.hasMatch(bad), isTrue, reason: bad);
    }
    expect(dueTagLabelBad.hasMatch('Past due ⚠ ok'), isFalse);
  });
}
