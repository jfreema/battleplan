import 'dart:async';

import 'package:battleplan/app/app_services.dart';
import 'package:battleplan/app/services/browser_photo_drops.dart';
import 'package:battleplan/app/services/device_calendar_adder.dart';
import 'package:battleplan/app/services/file_picker_chooser.dart';
import 'package:battleplan/app/services/flutter_time_zones.dart';
import 'package:battleplan/app/services/gal_photo_saver.dart';
import 'package:battleplan/app/services/image_picker_photo_picker.dart';
import 'package:battleplan/app/services/share_plus_sharer.dart';
import 'package:battleplan/app/services/url_launcher_link_opener.dart';
import 'package:battleplan/app/services/web_browser_info.dart';
import 'package:battleplan/core/bad_records.dart';
import 'package:battleplan/core/env.dart';
import 'package:battleplan/core/links.dart';
import 'package:battleplan/core/services/analytics.dart';
import 'package:battleplan/core/services/browser_info.dart';
import 'package:battleplan/core/services/crash_reporter.dart';
import 'package:battleplan/core/services/photo_drops.dart';
import 'package:battleplan/core/services/photo_picker.dart';
import 'package:battleplan/core/services/remote_config.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/version.dart';
import 'package:battleplan/features/admin/application/backup_providers.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/data/functions_admin_repository.dart';
import 'package:battleplan/features/admin/data/functions_backup_repository.dart';
import 'package:battleplan/features/admin/data/prefs_admin_grid_layout_store.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/data/firebase_auth_repository.dart';
import 'package:battleplan/features/auth/data/firestore_user_repository.dart';
import 'package:battleplan/features/auth/data/native_google_sign_in.dart';
import 'package:battleplan/features/chat/application/emoji.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/chat/data/firestore_message_repository.dart';
import 'package:battleplan/features/chat/data/package_emoji_repository.dart';
import 'package:battleplan/features/chat/data/prefs_chat_queue_store.dart';
import 'package:battleplan/features/documents/application/providers.dart';
import 'package:battleplan/features/documents/data/firestore_document_repository.dart';
import 'package:battleplan/features/dues/application/providers.dart';
import 'package:battleplan/features/dues/data/firestore_dues_repository.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/data/firestore_group_repository.dart';
import 'package:battleplan/features/groups/data/functions_invite_repository.dart';
import 'package:battleplan/features/groups/data/functions_media_repository.dart';
import 'package:battleplan/features/imports/application/providers.dart';
import 'package:battleplan/features/imports/data/functions_import_repository.dart';
import 'package:battleplan/features/ledger/application/providers.dart';
import 'package:battleplan/features/ledger/data/firestore_ledger_repository.dart';
import 'package:battleplan/features/notifications/application/providers.dart';
import 'package:battleplan/features/notifications/data/apple_icon_number.dart';
import 'package:battleplan/features/notifications/data/fcm_push_repository.dart';
import 'package:battleplan/features/notifications/data/firestore_device_repository.dart';
import 'package:battleplan/features/notifications/data/firestore_notification_repository.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/players/data/firestore_player_repository.dart';
import 'package:battleplan/features/plays/application/providers.dart';
import 'package:battleplan/features/plays/data/firestore_play_repository.dart';
import 'package:battleplan/features/plays/data/prefs_whiteboard_store.dart';
import 'package:battleplan/features/polls/application/providers.dart';
import 'package:battleplan/features/polls/data/firestore_poll_repository.dart';
import 'package:battleplan/features/safety/application/providers.dart';
import 'package:battleplan/features/safety/data/firestore_safety_repository.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/data/firestore_assignment_repository.dart';
import 'package:battleplan/features/schedule/data/firestore_calendar_link_repository.dart';
import 'package:battleplan/features/schedule/data/firestore_event_plan_repository.dart';
import 'package:battleplan/features/schedule/data/firestore_event_repository.dart';
import 'package:battleplan/features/schedule/data/firestore_rsvp_repository.dart';
import 'package:battleplan/features/schedule/data/functions_place_repository.dart';
import 'package:battleplan/features/schedule/data/geolocator_device_location.dart';
import 'package:battleplan/features/schedule/data/google_place_search_repository.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:battleplan/features/settings/data/shared_prefs_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The one place repositories and services are constructed (ARCH §5.2 rule 4).
/// Unreadable events, answers, tasks, and documents, left out of their
/// lists, go to the crash log once each, as unreadable messages do (#40).
/// Each repository reads its own kind, so each has its own.
BadRecords _badRecords(CrashReporter crashReporter) =>
    BadRecords((e, stack) => unawaited(crashReporter.recordError(e, stack)));

List<Override> buildOverrides({
  required AppEnv env,
  required AppBuild build,
  required FirebaseAuth auth,
  required FirebaseFirestore firestore,
  required FirebaseFunctions functions,
  required FirebaseStorage storage,
  required FirebaseMessaging? messaging,
  required SharedPreferencesWithCache prefs,
  required Analytics analytics,
  required CrashReporter crashReporter,
  required RemoteConfig remoteConfig,
  PhotoPicker photoPicker = const ImagePickerPhotoPicker(),
  String? emulatorHost,
}) => [
  appEnvProvider.overrideWithValue(env),
  appVersionProvider.overrideWithValue(build.version),
  appBuildProvider.overrideWithValue(build),
  thisAppProvider.overrideWithValue((
    platform: currentDevicePlatform(),
    version: build.version,
    build: build.number,
  )),
  analyticsProvider.overrideWithValue(analytics),
  crashReporterProvider.overrideWithValue(crashReporter),
  remoteConfigProvider.overrideWithValue(remoteConfig),
  photoPickerProvider.overrideWithValue(
    LocationStrippingPhotoPicker(photoPicker),
  ),
  photoDropsProvider.overrideWithValue(
    LocationStrippingPhotoDrops(browserPhotoDrops()),
  ),
  linkOpenerProvider.overrideWithValue(const UrlLauncherLinkOpener()),
  timeZonesProvider.overrideWithValue(const FlutterTimeZones()),
  sharerProvider.overrideWithValue(const SharePlusSharer()),
  calendarAdderProvider.overrideWithValue(const DeviceCalendarAdder()),
  fileChooserProvider.overrideWithValue(const FilePickerChooser()),
  importRepositoryProvider.overrideWithValue(
    FunctionsImportRepository(functions, storage),
  ),
  playRepositoryProvider.overrideWithValue(FirestorePlayRepository(firestore)),
  whiteboardStoreProvider.overrideWithValue(PrefsWhiteboardStore(prefs)),
  adminGridLayoutStoreProvider.overrideWithValue(
    PrefsAdminGridLayoutStore(prefs),
  ),
  linkServiceProvider.overrideWithValue(LinkService.forEnv(isProd: env.isProd)),
  browserInfoProvider.overrideWithValue(
    kIsWeb ? WebBrowserInfo() : const PlainBrowserInfo(),
  ),
  photoSaverProvider.overrideWithValue(const GalPhotoSaver()),
  playerRepositoryProvider.overrideWithValue(
    FirestorePlayerRepository(firestore, functions),
  ),
  safetyRepositoryProvider.overrideWithValue(
    FirestoreSafetyRepository(firestore, functions),
  ),
  messageRepositoryProvider.overrideWithValue(
    FirestoreMessageRepository(
      firestore,
      storage,
      functions,
      onBadMessage: (e, stack) =>
          unawaited(crashReporter.recordError(e, stack)),
    ),
  ),
  chatQueueStoreProvider.overrideWithValue(PrefsChatQueueStore(prefs)),
  emojiRepositoryProvider.overrideWithValue(PackageEmojiRepository()),
  pollRepositoryProvider.overrideWithValue(
    FirestorePollRepository(firestore, functions),
  ),
  documentRepositoryProvider.overrideWithValue(
    FirestoreDocumentRepository(
      firestore,
      storage,
      badRecords: _badRecords(crashReporter),
    ),
  ),
  eventRepositoryProvider.overrideWithValue(
    FirestoreEventRepository(
      firestore,
      functions,
      badRecords: _badRecords(crashReporter),
    ),
  ),
  rsvpRepositoryProvider.overrideWithValue(
    FirestoreRsvpRepository(firestore, badRecords: _badRecords(crashReporter)),
  ),
  assignmentRepositoryProvider.overrideWithValue(
    FirestoreAssignmentRepository(
      firestore,
      badRecords: _badRecords(crashReporter),
    ),
  ),
  eventPlanRepositoryProvider.overrideWithValue(
    FirestoreEventPlanRepository(
      firestore,
      badRecords: _badRecords(crashReporter),
    ),
  ),
  duesRepositoryProvider.overrideWithValue(
    FirestoreDuesRepository(firestore, functions),
  ),
  ledgerRepositoryProvider.overrideWithValue(
    FirestoreLedgerRepository(
      firestore,
      functions,
      storage,
      badRecords: _badRecords(crashReporter),
    ),
  ),
  calendarLinkRepositoryProvider.overrideWithValue(
    FirestoreCalendarLinkRepository(firestore, functions),
  ),
  // Google's place search, asked from the app (#145): the web's key, or
  // the phone's. Desktop has none, so its Place box offers the team's own
  // places only. A pinned place's address comes through the server on
  // every platform (#165).
  placeSearchRepositoryProvider.overrideWithValue(switch (_placesPlatform()) {
    final platform? => GooglePlaceSearchRepository(
      apiKey: env.placesApiKey(platform)!,
      platform: platform,
      appId: env.appId,
      functions: functions,
    ),
    null => FunctionsPlaceRepository(functions),
  }),
  // Where the search looks near, once someone allows it (#164): the
  // phone's or the browser's rough location. Desktop has no search.
  if (_placesPlatform() != null)
    deviceLocationProvider.overrideWithValue(const GeolocatorDeviceLocation()),
  inviteRepositoryProvider.overrideWithValue(
    FunctionsInviteRepository(functions),
  ),
  mediaRepositoryProvider.overrideWithValue(
    FunctionsMediaRepository(functions),
  ),
  adminRepositoryProvider.overrideWithValue(
    FunctionsAdminRepository(firestore, functions),
  ),
  backupRepositoryProvider.overrideWithValue(
    FunctionsBackupRepository(functions),
  ),
  authRepositoryProvider.overrideWithValue(
    FirebaseAuthRepository(
      auth,
      functions,
      links: LinkService.forEnv(isProd: env.isProd),
      // A non-fatal error, so a sign-in that only says "Something went
      // wrong" still leaves a trace (SPEC AUTH-1, ARCH §9).
      onSignInError: (e, stack) =>
          unawaited(crashReporter.recordError(e, stack)),
      // Google in Android's own account sheet, not a browser tab that can
      // lose its place on the way back from Google (2026-11-18).
      googleNative: switch (env.googleServerClientId) {
        final id?
            when !kIsWeb && defaultTargetPlatform == TargetPlatform.android =>
          AndroidGoogleSignIn(id),
        _ => null,
      },
    ),
  ),
  userRepositoryProvider.overrideWithValue(
    FirestoreUserRepository(firestore, functions, storage),
  ),
  groupRepositoryProvider.overrideWithValue(
    FirestoreGroupRepository(
      firestore,
      functions,
      storage,
      currentUid: () => auth.currentUser?.uid,
    ),
  ),
  memberRepositoryProvider.overrideWithValue(
    FirestoreMemberRepository(firestore, functions),
  ),
  pushRepositoryProvider.overrideWithValue(
    messaging == null
        ? const UnavailablePushRepository()
        : FcmPushRepository(messaging),
  ),
  deviceRepositoryProvider.overrideWithValue(
    FirestoreDeviceRepository(firestore),
  ),
  iconNumberProvider.overrideWithValue(
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
        ? AppleIconNumber(functions, emulatorHost: emulatorHost)
        : const NoIconNumber(),
  ),
  notificationRepositoryProvider.overrideWithValue(
    FirestoreNotificationRepository(firestore),
  ),
  deviceAppVersionProvider.overrideWithValue(build.full),
  localPrefsRepositoryProvider.overrideWithValue(SharedPrefsRepository(prefs)),
];

/// Which of Google's place search keys this build uses (#145).
PlacesPlatform? _placesPlatform() => kIsWeb
    ? PlacesPlatform.web
    : switch (defaultTargetPlatform) {
        TargetPlatform.iOS => PlacesPlatform.ios,
        TargetPlatform.android => PlacesPlatform.android,
        _ => null,
      };
