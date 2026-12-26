import 'package:battleplan/app/app.dart';
import 'package:battleplan/app/app_services.dart';
import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/env.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/version.dart';
import 'package:battleplan/core/widgets/team_switcher_button.dart';
import 'package:battleplan/features/admin/application/backup_providers.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/application/emoji.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:battleplan/features/documents/application/providers.dart';
import 'package:battleplan/features/documents/presentation/document_screen.dart';
import 'package:battleplan/features/dues/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/presentation/shell_parts.dart';
import 'package:battleplan/features/imports/application/providers.dart';
import 'package:battleplan/features/ledger/application/providers.dart';
import 'package:battleplan/features/notifications/application/providers.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/plays/application/providers.dart';
import 'package:battleplan/features/polls/application/providers.dart';
import 'package:battleplan/features/safety/application/providers.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/device_location.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'fake_backups.dart';
import 'fakes.dart';

/// Pumps the whole app (router, theme, shell) on fake repositories.
Future<FakeLocalPrefs> pumpApp(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  // Against the emulators unless a test says otherwise; dev and prod
  // builds offer only Google and Apple on the sign-in screen (AUTH-1).
  AppEnv env = const AppEnv(flavor: AppFlavor.dev, useEmulators: true),
  Map<String, dynamic> groups = const {},
  List<dynamic> memberships = const [],
  FakeLocalPrefs? prefs,
  FakeUserRepository? users,
  FakePushRepository? push,
  FakeGroupRepository? groupRepo,
  FakeMemberRepository? memberRepo,
  FakeInviteRepository? invites,
  FakePlayerRepository? playerRepo,
  FakeMessageRepository? messageRepo,
  FakePollRepository? pollRepo,
  FakePhotoPicker? photoPicker,
  FakePhotoDrops? photoDrops,
  FakeSafetyRepository? safety,
  FakeMediaRepository? media,
  FakeDeviceRepository? devices,
  FakeIconNumber? iconNumber,
  FakeNotificationRepository? notifications,
  FakeBrowserInfo browser = const FakeBrowserInfo(),
  FakeEventRepository? eventRepo,
  FakeRsvpRepository? rsvpRepo,
  FakeAssignmentRepository? assignmentRepo,
  FakeEventPlanRepository? planRepo,
  FakeDuesRepository? duesRepo,
  FakeLedgerRepository? ledgerRepo,
  FakeCalendarLinkRepository? calendarLinks,
  FakePlaceSearchRepository? placeSearch,
  FakeDeviceLocation? deviceLocation,
  FakeCalendarAdder? calendar,
  FakeDocumentRepository? documentRepo,
  FakeFileChooser? fileChooser,
  FakeSharer? sharer,
  FakeLinkOpener? linkOpener,
  FakeAdminRepository? admin,
  FakeBackupRepository? backups,
  FakeImportRepository? importRepo,
  FakePlayRepository? playRepo,
  EmojiRepository? emojis,
  AppBuild build = const AppBuild(version: '1.0.0', number: '1', commit: ''),
  Size size = const Size(400, 1600),
  List<Override> overrides = const [],
}) async {
  // A tall phone-sized screen, so long settings lists fit without scrolling.
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final localPrefs = prefs ?? FakeLocalPrefs();
  // Posting a poll goes through the message repository, which puts it where
  // the poll repository reads it, as one batch does on the server.
  final polls = pollRepo ?? FakePollRepository();
  // Pinning a message lands on its team, as pinMessage writes it (CHAT-15).
  final teams = groupRepo ?? FakeGroupRepository(groups.cast());
  // Opening a conversation adds both people's memberships (CHAT-19).
  final members = memberRepo ?? FakeMemberRepository(memberships.cast());
  teams
    ..members ??= members
    ..me ??= () => auth.currentUser?.uid;
  final messages = (messageRepo ?? FakeMessageRepository())
    ..polls = polls
    ..groups ??= teams;
  final events = eventRepo ?? rsvpRepo?.events ?? FakeEventRepository();
  await tester.pumpWidget(
    ProviderScope(
      // A fresh app each call, so a test can pump twice (say, as an admin
      // and then as a member) without keeping the first one's providers.
      key: UniqueKey(),
      overrides: [
        appEnvProvider.overrideWithValue(env),
        appVersionProvider.overrideWithValue('1.0.0'),
        appBuildProvider.overrideWithValue(build),
        // As FakePushRepository says, an Android phone (#169).
        thisAppProvider.overrideWithValue((
          platform: DevicePlatform.android,
          version: build.version,
          build: build.number,
        )),
        playRepositoryProvider.overrideWithValue(
          playRepo ?? FakePlayRepository(),
        ),
        importRepositoryProvider.overrideWithValue(
          importRepo ?? FakeImportRepository(),
        ),
        authRepositoryProvider.overrideWithValue(auth),
        userRepositoryProvider.overrideWithValue(users ?? FakeUserRepository()),
        groupRepositoryProvider.overrideWithValue(teams),
        memberRepositoryProvider.overrideWithValue(members),
        localPrefsRepositoryProvider.overrideWithValue(localPrefs),
        playerRepositoryProvider.overrideWithValue(
          playerRepo ?? FakePlayerRepository(),
        ),
        mediaRepositoryProvider.overrideWithValue(
          media ?? FakeMediaRepository(),
        ),
        safetyRepositoryProvider.overrideWithValue(
          safety ?? FakeSafetyRepository(),
        ),
        photoPickerProvider.overrideWithValue(photoPicker ?? FakePhotoPicker()),
        if (photoDrops != null)
          photoDropsProvider.overrideWithValue(photoDrops),
        messageRepositoryProvider.overrideWithValue(messages),
        // A short emoji list unless a test brings the real one (#170).
        emojiRepositoryProvider.overrideWithValue(
          emojis ?? FakeEmojiRepository(),
        ),
        pollRepositoryProvider.overrideWithValue(polls),
        inviteRepositoryProvider.overrideWithValue(
          invites ?? FakeInviteRepository(),
        ),
        pushRepositoryProvider.overrideWithValue(push ?? FakePushRepository()),
        deviceRepositoryProvider.overrideWithValue(
          devices ?? FakeDeviceRepository(),
        ),
        iconNumberProvider.overrideWithValue(
          iconNumber ?? FakeIconNumber(shown: false),
        ),
        notificationRepositoryProvider.overrideWithValue(
          notifications ?? FakeNotificationRepository(),
        ),
        deviceAppVersionProvider.overrideWithValue('1.0.0'),
        browserInfoProvider.overrideWithValue(browser),
        eventRepositoryProvider.overrideWithValue(events),
        rsvpRepositoryProvider.overrideWithValue(
          rsvpRepo ?? FakeRsvpRepository(events),
        ),
        assignmentRepositoryProvider.overrideWithValue(
          assignmentRepo ?? FakeAssignmentRepository(),
        ),
        eventPlanRepositoryProvider.overrideWithValue(
          planRepo ?? FakeEventPlanRepository(),
        ),
        duesRepositoryProvider.overrideWithValue(
          duesRepo ?? FakeDuesRepository(),
        ),
        ledgerRepositoryProvider.overrideWithValue(
          ledgerRepo ?? FakeLedgerRepository(),
        ),
        calendarAdderProvider.overrideWithValue(
          calendar ?? FakeCalendarAdder(),
        ),
        calendarLinkRepositoryProvider.overrideWithValue(
          calendarLinks ?? FakeCalendarLinkRepository(),
        ),
        // No places from the map unless a test brings some (#140).
        placeSearchRepositoryProvider.overrideWithValue(
          placeSearch ?? FakePlaceSearchRepository(),
        ),
        // Nowhere to search near unless a test says where (#164).
        deviceLocationProvider.overrideWithValue(
          deviceLocation ?? FakeDeviceLocation(granted: LocationAccess.no),
        ),
        documentRepositoryProvider.overrideWithValue(
          documentRepo ?? FakeDocumentRepository(),
        ),
        fileChooserProvider.overrideWithValue(fileChooser ?? FakeFileChooser()),
        sharerProvider.overrideWithValue(sharer ?? FakeSharer()),
        linkOpenerProvider.overrideWithValue(linkOpener ?? FakeLinkOpener()),
        adminRepositoryProvider.overrideWithValue(
          admin ?? FakeAdminRepository(),
        ),
        backupRepositoryProvider.overrideWithValue(
          backups ?? FakeBackupRepository(),
        ),
        // PDFium doesn't run in tests; a stand-in names the file.
        pdfViewProvider.overrideWithValue(
          (bytes, name) => Text('PDF $name (${bytes.length} bytes)'),
        ),
        ...overrides,
      ],
      child: const BattleplanApp(),
    ),
  );
  await tester.pumpAndSettle();
  return localPrefs;
}

/// Opens email sign-in at `/emaillogin` (AUTH-2), which the sign-in screen
/// doesn't link to.
Future<void> openEmailSignIn(WidgetTester tester, {String query = ''}) async {
  GoRouter.of(tester.element(find.byType(Navigator).first))
      .go('/emaillogin$query');
  await tester.pumpAndSettle();
}

/// On Create a Team, picks [sport] in the Sport box, which starts at
/// "Choose a sport" (#21).
Future<void> pickSport(WidgetTester tester, String sport) async {
  await tester.ensureVisible(find.text('Choose a sport'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose a sport'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(sport).last);
  await tester.pumpAndSettle();
}

/// The team header's arrow back to Teams, by what it says: "Back to
/// Teams", and ", news in your other teams" while its dot shows (#13).
Finder backToTeams() => find.byTooltip(RegExp('^Back to Teams'));

/// The team header's stencil eyebrow, as shown ("TEAM ROSTER"): read from
/// the switcher, since it steps aside while a long name takes two lines
/// (#13), which the test font's wide letters make most names do.
String? headerEyebrow(WidgetTester tester) => tester
    .widget<TeamSwitcherButton>(find.byType(TeamSwitcherButton))
    .eyebrow
    ?.toUpperCase();

/// From a team's page to Profile (SPEC §5.1): the back arrow to Teams, then
/// the Profile tab.
Future<void> openProfile(WidgetTester tester) async {
  await tester.tap(backToTeams());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Profile'));
  await tester.pumpAndSettle();
}

/// From Teams to Settings (SPEC §5.1): the Profile tab, then Settings.
Future<void> openAppSettings(WidgetTester tester) async {
  await tester.tap(find.text('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
}

/// From a team's page to its Team tab (SPEC §5.3): the team's card with
/// Invite and Dues, then the roster. A group calls it People.
Future<void> openTeamTab(WidgetTester tester, {String label = 'Team'}) async {
  await tester.tap(
    find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is OpenFieldTabBar || w is OpenFieldRail,
      ),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

/// From a team's page to Team settings (SPEC §5.1): the gear in its header.
/// A group's is Group settings.
Future<void> openTeamSettings(
  WidgetTester tester, {
  String tooltip = 'Team settings',
}) async {
  await tester.tap(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
}
