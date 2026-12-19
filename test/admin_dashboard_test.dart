import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/widgets/candy_box.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/fakes.dart';
import 'helpers/pump_app.dart';

/// #66 (owner's report 2026-11-18): the super admins' Dashboard totals as
/// cards across the page, in the look of the team cards on Teams: one
/// column on a phone, two or three on wider screens, the number at each
/// card's end, and waiting reports in the warning red (ADMIN-1).
void main() {
  const boss = AuthUser(
    uid: 'boss',
    email: 'boss@example.com',
    displayName: 'Bea Boss',
    emailVerified: true,
    isSuperAdmin: true,
  );

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    int reports = 0,
    int problems = 0,
    TeamScheme scheme = TeamScheme.dark,
    int? searches = 57,
    int lookups = 41,
    int placesMax = 320,
    List<AdminVersionCount>? versions = sampleVersions,
  }) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(user: boss),
      prefs: FakeLocalPrefs()..defaultSchemeValue = scheme,
      admin: FakeAdminRepository(
        totalsValue: AdminTotals(
          users: 48,
          teams: 23,
          newTeams: 4,
          activeTeams: 3,
          messages: 1312,
          storageBytes: 1024,
          openReports: reports,
          emailProblems: problems,
          placeSearches: searches,
          placeSearchesMax: placesMax,
          placeLookups: lookups,
          placeLookupsMax: placesMax == 0 ? 0 : 322,
          versions: versions,
        ),
      ),
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin');
    await tester.pumpAndSettle();
  }

  Rect card(WidgetTester tester, String label) => tester.getRect(
    find.ancestor(of: find.text(label), matching: find.byType(Material)).first,
  );

  testWidgets('on a phone each total is a card across the page, its number '
      'at the end', (tester) async {
    await open(tester);
    final users = card(tester, 'Users');
    expect(users.width, greaterThan(390 - 2 * 24));
    // The number sits at the row's end, right of its label.
    expect(
      tester.getRect(find.text('48')).left,
      greaterThan(tester.getRect(find.text('Users')).right),
    );
    expect(users.right - tester.getRect(find.text('48')).right, lessThan(60));
    // Every card the page's width, one under the other.
    expect(card(tester, 'Open reports').width, users.width);
    expect(card(tester, 'Teams').top, greaterThan(users.bottom));
  });

  for (final (width, columns) in [(700.0, 2), (1280.0, 3)]) {
    testWidgets('$columns columns at ${width.round()} px', (tester) async {
      await open(tester, size: Size(width, 900));
      // Labels only the cards have (the rail says Users and Teams too).
      final labels = ['New teams', 'Active teams', 'Messages', 'Storage'];
      final tops = [for (final l in labels) card(tester, l).top];
      if (columns == 2) {
        // New teams and Active teams share the second line.
        expect(tops[1], tops[0]);
        expect(tops[2], greaterThan(tops[0]));
      } else {
        // Active teams, Messages and Storage share the second line.
        expect(tops[2], tops[1]);
        expect(tops[3], tops[1]);
        expect(tops[1], greaterThan(tops[0]));
      }
    });
  }

  testWidgets('waiting reports stand out in the warning red; none, they '
      "don't", (tester) async {
    await open(tester, reports: 5);
    // A card's own number: two cards can show the same one.
    Color? numberColor(String label, String value) => tester
        .widget<Text>(
          find.descendant(
            of: find
                .ancestor(of: find.text(label), matching: find.byType(Row))
                .first,
            matching: find.text(value),
          ),
        )
        .style
        ?.color;
    // Salmon in an ink outline (#85).
    expect(numberColor('Open reports', '5'), CampPalette.cantGo);
    // No emails failed this week (#39): its 0 isn't.
    expect(
      numberColor('Email problems (7 days)', '0'),
      isNot(CampPalette.cantGo),
    );
    await open(tester, problems: 2);
    expect(numberColor('Open reports', '0'), isNot(CampPalette.cantGo));
    // Emails that failed stand out the same way.
    expect(numberColor('Email problems (7 days)', '2'), CampPalette.cantGo);
  });

  testWidgets('a row with a list opens it, with a chevron; the others have '
      'none', (tester) async {
    await open(tester);
    Finder chevronIn(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Row)).last,
      matching: find.byIcon(AppIcons.chevronRight),
    );
    expect(chevronIn('Users'), findsOneWidget);
    expect(chevronIn('New teams'), findsNothing);
    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    expect(
      GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri.path,
      '/admin/users',
    );
  });

  testWidgets('reads well: contrast and targets in every scheme, and '
      '200% text, the number under its label', (tester) async {
    for (final scheme in bootCampSchemes) {
      await open(tester, scheme: scheme, reports: 2);
      final handle = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel('Users: 48. Every account.'),
        findsOneWidget,
      );
      await expectLater(tester, meetsGuideline(textContrast));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    }
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 1600));
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.text('48')).top,
      greaterThanOrEqualTo(tester.getRect(find.text('Users')).bottom - 1),
    );
  });

  group("today's place searches and address lookups (#166)", () {
    /// A card's badge color: a candy drop's face (#98).
    Color badge(WidgetTester tester, String label) => tester
        .widget<CandyBox>(
          find.descendant(
            of: find
                .ancestor(of: find.text(label), matching: find.byType(Material))
                .first,
            matching: find.byType(CandyBox),
          ),
        )
        .color;

    testWidgets("each is counted against its day's most (ADMIN-1)", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester, size: const Size(390, 1400));
      expect(find.text('Place searches today'), findsOneWidget);
      expect(find.text('57 of 320'), findsOneWidget);
      expect(
        find.text(
          "Google's count, a few minutes behind. Starts over at midnight "
          'Pacific.',
        ),
        findsOneWidget,
      );
      expect(find.text('Address lookups today'), findsOneWidget);
      expect(find.text('41 of 322'), findsOneWidget);
      expect(
        find.text(
          'Addresses of pinned places. Starts over at midnight Pacific.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Place searches today: 57 of 320\.')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Address lookups today: 41 of 322\.')),
        findsOneWidget,
      );
      final c = GumdropColors.of(
        tester.element(find.text('Place searches today')),
      );
      expect(badge(tester, 'Place searches today'), c.mint.face);
      expect(badge(tester, 'Address lookups today'), c.mint.face);
      // They sit after the totals, before Open reports.
      expect(
        card(tester, 'Place searches today').top,
        greaterThan(card(tester, 'Storage').bottom),
      );
      expect(
        card(tester, 'Open reports').top,
        greaterThan(card(tester, 'Address lookups today').bottom),
      );
      handle.dispose();
    });

    testWidgets('a badge warns from four fifths, and turns red when the day '
        'is used up', (tester) async {
      await open(
        tester,
        size: const Size(390, 1400),
        searches: 256,
        lookups: 257,
      );
      var c = GumdropColors.of(
        tester.element(find.text('Place searches today')),
      );
      expect(badge(tester, 'Place searches today'), c.lemon.face);
      // 257 of 322 is just under four fifths.
      expect(badge(tester, 'Address lookups today'), c.mint.face);
      await open(
        tester,
        size: const Size(390, 1400),
        searches: 320,
        lookups: 322,
      );
      c = GumdropColors.of(tester.element(find.text('Place searches today')));
      expect(badge(tester, 'Place searches today'), c.cherry.face);
      expect(badge(tester, 'Address lookups today'), c.cherry.face);
    });

    testWidgets("says so when Google's count of searches can't be read", (
      tester,
    ) async {
      await open(tester, size: const Size(390, 1400), searches: null);
      expect(find.text('Not known'), findsOneWidget);
      expect(
        find.text(
          "Google's count couldn't be read just now. Retry in a minute.",
        ),
        findsOneWidget,
      );
      // The lookups, which the server counts itself, still show.
      expect(find.text('41 of 322'), findsOneWidget);
    });

    testWidgets('a server from before it has neither card', (tester) async {
      await open(tester, size: const Size(390, 1400), placesMax: 0);
      expect(find.text('Place searches today'), findsNothing);
      expect(find.text('Address lookups today'), findsNothing);
      expect(find.text('Open reports'), findsOneWidget);
    });
  });

  group('Versions in use (#169)', () {
    testWidgets('how many people opened each version of each app lately, '
        'under the totals, in the order the server sends', (tester) async {
      // Wide enough for the test font, whose letters are all as wide as tall.
      await open(tester, size: const Size(700, 2400));
      expect(find.text('Versions in use'), findsOneWidget);
      expect(
        find.text(
          'Phones, tablets and browsers that opened BattlePlan in the last '
          '30 days, each person once for each version. Older versions '
          "don't say which they are, so they aren't counted.",
        ),
        findsOneWidget,
      );
      final rows = [
        ('Android 1.5.4 (661)', '7 people'),
        ('iOS 1.5.4 (661)', '12 people'),
        ('iOS 1.5.2 (652)', '1 person'),
        ('Web 1.5.4 (662)', '20 people'),
      ];
      final handle = tester.ensureSemantics();
      double? above;
      for (final (label, people) in rows) {
        final version = tester.getRect(find.text(label));
        final count = tester.getRect(find.text(people));
        // On the same line, the count at its end.
        expect(count.center.dy, closeTo(version.center.dy, 1), reason: label);
        expect(count.left, greaterThan(version.right), reason: label);
        // Heard as one.
        expect(find.bySemanticsLabel('$label\n$people'), findsOneWidget);
        if (above != null) {
          expect(version.top, greaterThan(above), reason: label);
        }
        above = version.top;
      }
      handle.dispose();
      expect(
        tester.getRect(find.text('Versions in use')).top,
        greaterThan(card(tester, 'Open reports').bottom),
      );
    });

    testWidgets('none in the last 30 days says so', (tester) async {
      await open(tester, size: const Size(390, 2400), versions: const []);
      expect(find.text('Versions in use'), findsOneWidget);
      expect(
        find.text('No app has said which it is in the last 30 days.'),
        findsOneWidget,
      );
    });

    testWidgets('a server from before it has no card', (tester) async {
      await open(tester, size: const Size(390, 2400), versions: null);
      expect(find.text('Versions in use'), findsNothing);
      expect(find.text('Open reports'), findsOneWidget);
    });

    testWidgets('reads well at twice the text on a narrow phone', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, size: const Size(320, 1600));
      await tester.scrollUntilVisible(
        find.text('20 people'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      // The count goes under the version when they don't fit side by side.
      expect(
        tester.getRect(find.text('20 people')).top,
        greaterThanOrEqualTo(
          tester.getRect(find.text('Web 1.5.4 (662)')).bottom - 1,
        ),
      );
    });
  });
}

/// Versions in use as the server sends them (#169): Android, iOS, then
/// Web, each newest first.
const sampleVersions = [
  AdminVersionCount(
    platform: DevicePlatform.android,
    version: '1.5.4',
    build: '661',
    people: 7,
  ),
  AdminVersionCount(
    platform: DevicePlatform.ios,
    version: '1.5.4',
    build: '661',
    people: 12,
  ),
  AdminVersionCount(
    platform: DevicePlatform.ios,
    version: '1.5.2',
    build: '652',
    people: 1,
  ),
  AdminVersionCount(
    platform: DevicePlatform.web,
    version: '1.5.4',
    build: '662',
    people: 20,
  ),
];
