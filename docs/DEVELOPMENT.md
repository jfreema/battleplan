# Developing BattlePlan

How to run the app and backend locally. The design is in [ARCHITECTURE.md](ARCHITECTURE.md); the features are in [SPEC.md](SPEC.md).

## Run it locally (no Firebase login needed)

Everything runs against the Firebase Emulator Suite under the project ID `demo-battleplan`. A `demo-` ID can't reach any cloud project, so nothing here touches `battleplan-dev-ecce4` or costs money.

1. **Start the emulators** (Auth, Firestore, Functions, Storage, and the UI at http://localhost:4000):

   ```sh
   npm --prefix functions install && npm --prefix functions run build
   firebase emulators:start --project demo-battleplan --import=./.emulator-data --export-on-exit
   ```

   In VS Code this is the **Emulators** task. `--export-on-exit` keeps your data between runs in `.emulator-data/` (git-ignored).

2. **Load sample data** in a second terminal (first time, or whenever you want a reset):

   ```sh
   npm --prefix tools/seed install
   npm --prefix tools/seed run seed
   ```

   It creates four teams (Thunder, adult softball players; Cyclone, kids' soccer; Rally Possums, kids' basketball; and Riverside Sluggers, kids' baseball, with no events or polls: its chat is only messages and one small photo of a scoreboard, for the landing page's chat screenshot) and a group, Saturday Run Club (TEAM-14: no players, events, or plays; its chat is only messages and one small photo too, for the store screenshots), with the photos uploaded to the Storage emulator (so start Storage too), common American names and TV characters for people, parents with players on two teams, adults linked to their own players, a pending player to approve, events, RSVPs, polls, documents, two saved plays on Thunder (the relay home from right-center on the diamond, for the landing page's whiteboard screenshot, and the pick and roll on the half court), messages, and a direct conversation between Andy Bernard and Claire Dunphy (read by both, so Messages shows it with nothing unread). These are also the landing page's screenshots (`website/README.md`). Every password is `password`:

   | Email | Who |
   |---|---|
   | `coach@example.com` | Andy Bernard, owner of Thunder (adult players), Cyclone, and Riverside Sluggers (kids), in Saturday Run Club |
   | `claire@example.com` | Claire Dunphy, parent on Thunder, Cyclone, and Rally Possums, with players on two (Luke and Alex on Cyclone, Haley on Rally Possums); asked to join Thunder's roster as a player (pending) |
   | `rachel@example.com` | Rachel Green, owner of Rally Possums, parent on Cyclone, admin of Saturday Run Club |
   | `jim@example.com`, `andy@example.com` | Jim Halpert and Andy Dwyer, players on Thunder, linked to their own players (Jim is also an admin) |
   | `phil@example.com` | Phil Dunphy, parent and assistant coach on Cyclone, in Saturday Run Club |
   | `monica@example.com`, `chandler@example.com` | Monica Geller and Chandler Bing, parents on Rally Possums, in Saturday Run Club (Monica owns it) |
   | `tony@example.com` | Tony Russo, parent, assistant coach, and admin on Riverside Sluggers |
   | `kelly@example.com`, `dave@example.com`, `jen@example.com` | Kelly Ortiz, Dave Morgan, and Jen Hayes, parents on Riverside Sluggers |
   | `admin@example.com` | Super admin |

   Against the emulators the sign-in screen also shows **Continue with email** for these. Dev and prod builds offer only Google and Apple there, and email sign-in is at `/emaillogin` (SPEC AUTH-1, AUTH-2).

3. **Run the app** with the emulator flag. In VS Code pick **Dev (emulators)** or **Web (Chrome, emulators)**, or:

   ```sh
   flutter run -d chrome -t lib/main_dev.dart --dart-define=USE_EMULATORS=true
   flutter run -d <iphone-simulator> --flavor dev -t lib/main_dev.dart --dart-define=USE_EMULATORS=true
   flutter run -d <android-device> --flavor dev -t lib/main_dev.dart --dart-define=USE_EMULATORS=true
   ```

   The Android emulator reaches your Mac at `10.0.2.2` automatically. For a real phone on your Wi-Fi, add `--dart-define=EMULATOR_HOST=<your Mac's IP>`, and set each emulator's `"host": "0.0.0.0"` in `firebase.json` locally (don't commit that).

Dev builds show a small **EMU** (emulators) or **DEV** ribbon in the corner. Prod builds show nothing.

**Team backups on the emulators** (#162, ARCH §6.12). The emulators have no Secret Manager, so the Super Admin Panel's Backups page says they aren't set up. To try them, give the Functions emulator the secret's JSON in `BACKUPS_CONFIG`, pointing at a bucket of your own or a local S3-compatible server (MinIO's `http://127.0.0.1:9000` works, with `"pathStyle": true`); the key is any 32 random bytes in base64 (`openssl rand -base64 32`):

```sh
export BACKUPS_CONFIG='{"provider":"MinIO","endpoint":"http://127.0.0.1:9000","region":"us-east-1","bucket":"bp-backups","accessKeyId":"minioadmin","secretAccessKey":"minioadmin","pathStyle":true,"encryptionKey":"<base64 key>"}'
firebase emulators:start --project demo-battleplan
```

The server's tests use a bucket in memory instead (`functions/test/emulator/backups.test.ts`).

**A pinned place's address on the emulators** (#165, ARCH §6.16). The Functions emulator has no `GEOCODING_API_KEY`, so `placeAddress` answers with no address and counts nothing, and pinned events show as they do with no address. To try it against Google, put the dev project's key in `functions/.secret.local` (git ignores it) as one line, `GEOCODING_API_KEY=<the key>`, and restart the emulators; each lookup then counts against dev's 30 a day at Google. The server's tests fake Google instead (`functions/test/emulator/place_address.test.ts`).

The web app gets the engine's fallback fonts (Roboto, the emoji, and Noto for other scripts) from its own site, not Google's (ARCH §5.5). `tools/build_hosting.sh` downloads them into the build; for `flutter run -d chrome`, which serves `web/`, run this once or emoji show as boxes (the files are git-ignored):

```sh
dart run tools/fetch_fallback_fonts.dart web/fonts/fallback
```

## Flavors

| | Dev | Prod |
|---|---|---|
| App ID | `app.getbattleplan.dev` ("BattlePlan Dev") | `app.getbattleplan` ("BattlePlan") |
| Entry point | `lib/main_dev.dart` | `lib/main_prod.dart` |
| Android | `--flavor dev` | `--flavor prod` |
| iOS | Xcode scheme `dev` (configs `Debug-dev`, `Release-dev`, `Profile-dev`) | scheme `prod` |
| Firebase | `battleplan-dev-ecce4`, or the emulators with `USE_EMULATORS=true` | `battleplan-prod`; never the emulators |

The two can be installed side by side. Plain `flutter run` with no flavor uses dev.

## The cloud projects

`lib/app/firebase_options_dev.dart` and `firebase_options_prod.dart` hold the Firebase config for `battleplan-dev-ecce4` and `battleplan-prod` (registered with `firebase apps:create`). The config isn't secret and is committed (TODO.md, "Where keys and secrets go"). Run without `USE_EMULATORS` to use the dev project:

```sh
flutter run -d chrome -t lib/main_dev.dart
```

Sign-in on the dev project works once Authentication is turned on in the Firebase console.

Photos load in the browser only from origins the Storage bucket allows (CORS). `tools/storage-cors.json` lists them, including `http://localhost:5055`, so run the web app on that port (`--web-port 5055`) against the dev project. After changing the list:

```sh
gcloud storage buckets update gs://battleplan-dev-ecce4.firebasestorage.app --cors-file=tools/storage-cors.json
```

**One-time permission per project:** Storage rules check team membership in Firestore, which needs the Storage service agent to hold `roles/firebaserules.firestoreServiceAgent` (the Firebase console offers this on the Storage rules page). Without it, team logos and chat photos fail with "permission denied".

## Deploying to dev

Every push to `main` deploys to `battleplan-dev-ecce4` through GitHub Actions once CI passes: Firestore rules and indexes, Storage rules, Functions, then the web app, so dev's app and server always match (2026-11-07: a new Dues build once met three-week-old Functions on dev). A push sends only the parts whose files it changed, and the rest stays as the last passing run left it ([What a push to main runs](#what-a-push-to-main-runs)). For another branch, or to redeploy everything by hand, run **Release to dev** from the Actions tab (`.github/workflows/release-dev.yml`). It waits for CI to pass on the commit (or skips that with `skip_ci_check`), builds the site and the app for dev, and deploys rules, indexes, Storage rules, Functions, and Hosting, in that order. It can run on a branch too.

PDFium in CI: pdfrx's `pdfium_dart` build hook downloads PDFium from GitHub's release downloads during every build, and those sometimes answer 504 for many minutes (2026-11-09). So CI, Android build, and the releases cache `.dart_tool/hooks_runner/shared/pdfium_dart` and first run `tools/fill_pdfium.sh`, which fetches the same archive through the GitHub API into the folder the hook skips its download for; a release's web build also tries again twice, 90 seconds apart, when only that download fails. When `pdfium_dart` is upgraded, update `release` in that script to its new `_pdfiumRelease`.

From your Mac instead:

```sh
npm --prefix functions run build
firebase deploy --only functions,storage --project battleplan-dev-ecce4
```

A deploy from a Mac asks before deleting a function the code no longer has; CI and the releases can't ask, so they first delete the names listed in `tools/delete_retired_functions.sh` (#54). When you take a function out of `functions/src/index.ts`, add its name there in the same commit, and only take out what no app in use still calls.

CI can't see a deploy made from a Mac, and a later push sends only what that push changed. So after one, start **CI** from the Actions tab (**Run workflow**, on `main`): it deploys everything, and dev matches `main` again.

## Releasing to prod

Prod (`battleplan-prod`) serves the website and the web app at `getbattleplan.app` (Phase 1). Nothing deploys there automatically.

1. **Once:** after the project is on Blaze, run `tools/setup_prod.sh`. It creates the Firestore database in `us-central1` with point-in-time recovery, daily backups kept 7 days and delete protection, the TTL policies, the Storage bucket, the Resend key (copied from dev's Secret Manager), the function-image cleanup policy, the sign-in providers (Email/Password with **Email link (passwordless sign-in)** on, which setup emails and emailed sign-in links need: without it Auth answers `auth/operation-not-allowed` and nobody added by email gets their setup email, as in prod until 2026-11-16, ROADMAP task 386) and authorized domains, and the custom domains, and prints the DNS records to add in Cloudflare (DNS only).
2. **Once per project, outside GitHub:** `tools/setup_github_deploys.sh dev` and `tools/setup_github_deploys.sh prod`, run as the projects' owner (Claude runs them from the owner's Mac). They give each project's `github-deployer` service account what a release needs and let GitHub Actions use it without a key (Workload Identity Federation). Prod accepts only **Release to prod**, started by hand on `main`. This can't be a workflow: GitHub can't give itself access to Google. The workflows name the provider and the account themselves, so there's nothing to copy into GitHub.
3. **Each release:** push main, then run **Release to prod** from the Actions tab (`.github/workflows/release-prod.yml`). Starting it is the approval. It waits for CI to pass on the commit (`skip_ci_check` skips that, say for a fix during an outage), refuses anything but `main`, builds the site and the app for prod, and deploys rules, indexes, Storage rules, Functions (retrying, up to three tries 90 seconds apart, if Google's quota trips or Google hands back an updated function before its service is ready: "This deployment is in an unexpected state - please re-deploy"), and Hosting, in that order. CI's deploy to dev retries the same way. Once App Check has a reCAPTCHA site key, add it in GitHub (Settings → Secrets and variables → Actions → Variables) as `APP_CHECK_WEB_KEY_PROD`, and `APP_CHECK_WEB_KEY_DEV` for dev; it isn't a secret.

   From your Mac instead, `tools/release_prod.sh` does the same checks and deploys.
4. **Once, after your first sign-in on prod:** `npm --prefix tools/seed run super-admin -- battleplan-prod <your email>`.
5. **One-time changes to data** run on their own at the first 4 AM Central after the release that brings them, from `dailyCleanup` (`functions/src/teams/migrations.ts`, ARCH §6.4), each once: `ops/migrations` records what each changed, and the audit log (ADMIN-6) has an entry from "BattlePlan". The first, #48, turned reminders off by default for teams made before Nov 1 still on a reminder the day before. Should it ever need undoing, Claude runs `tools/undo_reminder_defaults.sh battleplan-prod` from the owner's Mac (after `gcloud auth application-default login`): it puts the reminder back on the recorded teams still on No reminders. The second, #45, moves the phone numbers and emails members shared off their memberships into private records (`memberContacts`); it needs no undo, since the app reads both until it has run.

## iPhone and iPad builds

**Release iOS** in the Actions tab (`.github/workflows/release-ios.yml`) builds the prod app (`app.getbattleplan`) on GitHub's macOS machines (or on the owner's Mac, once the repository is private: Building on your Mac, below) and uploads it to App Store Connect, where it shows in TestFlight once Apple has processed it. It builds on GitHub's `macos-26` machine (Xcode 26.6 and the iOS 26 SDK), which App Store Connect takes until April 2027 and no longer after (Apple's ITMS-90725 notice on 1.4.3 build 531): from 2026-11-20 it built on GitHub's `xcode-27` machine (macOS 27 with Xcode 27, a public preview), until on 2026-12-07 that machine stopped taking the job (two runs waited 15 minutes and were cancelled: "The job was not acquired by Runner of type hosted even after multiple attempts"). Its Xcode step stops the run at once if the machine's iOS SDK is older than the workflow's `MIN_IOS_SDK` (26 now), and the run's summary names the SDK. Before April 2027, move `runs-on` to `macos-27` once GitHub offers that label (or back to `xcode-27` if it's reliable again), with `MIN_IOS_SDK` at 27 (TODO.md), and then drop `xcode-27` from `.github/actionlint.yaml`. Start it on `main`; it waits for CI on the commit (`skip_ci_check` skips that) before it starts the macOS machine. While the repository is public, GitHub counts no Actions minutes for this machine either; in a private repository it is billed at about ten times a Linux machine ($0.062 a minute on 2026-11-27, so about $1.10 for a run of 17 minutes), and a run that fails is billed for the minutes it ran (ARCH §9, Minutes). A run takes 15 to 19 minutes. The build number is the commit count, as on the web. The version name is pubspec's `version`, and Apple takes no build with a version it has already approved (error 90062, "must contain a higher version than that of the previously approved version"; 90186 says the version's train is closed): once App Store review approves a version, raise `version` in `pubspec.yaml` before the next Release iOS. Release iOS checks this itself before it starts the Mac: its first job, on Linux, asks App Store Connect for the app's versions (`tools/check_ios_version.py`, with the same API key) and stops in seconds, naming the version to change to, if Apple has already approved this version or a higher one. Until 2026-11-27 only the upload, the last step on the Mac, found that out, after 15 minutes (runs #15 and #17). If App Store Connect can't be asked, the check warns and the run goes on, and the upload still catches it. 1.2.0 was approved by 2026-11-10, so the app was 1.3.0 from then (ROADMAP task 375); 1.3.0 went live on 2026-11-11, so the app was 1.4.1 from 2026-11-12 (task 382); 1.4.1 went live on 2026-11-13, so the app was 1.4.2; Apple approved 1.4.2 by 2026-11-19 and App Store Connect then refused a new 1.4.2 build ("train version '1.4.2' is closed"), so the app is 1.4.3 (task 431). Raise only the last number (1.4.1, 1.4.2, …) unless the owner calls it a major release (owner's rule 2026-11-12: "from here out do x.x.1 version number bumps so the next one should be 1.4.1 unless i say its a major release.").

Signing is automatic: `xcodebuild` signs in to App Store Connect with the API key in the repository's secrets, `APP_STORE_CONNECT_PRIVATE_KEY` (the `.p8` file's contents), `APP_STORE_CONNECT_KEY_ID`, and `APP_STORE_CONNECT_ISSUER_ID` (a Team key with the Admin role, kept in 1Password), and makes or reuses the distribution certificate and profile for team `885XHF7XLL`. Nothing else is stored. The archive itself is signed with an Apple Development certificate that Xcode makes on each run through the key (named "Created via API"), since GitHub's machine starts empty and is thrown away after. Apple allows an account only so many, and by 2026-11-12 the runs' leftovers had filled it ("Your account has reached the maximum number of certificates", task 382), so the workflow revokes them before the archive and its own after the upload (`tools/revoke_ci_certificates.py`). It revokes only development certificates named "Created via API", never a distribution or Developer ID certificate or one made in Xcode on a Mac, and a failure there only warns. If a run still stops at that error, revoke old development certificates at developer.apple.com, under Certificates, Identifiers & Profiles.

**Building on your Mac.** Once the repository is private, GitHub's Mac costs about $1.10 a Release iOS (ARCH §9, Minutes), so Release iOS can build on the owner's Mac instead, free, through GitHub's runner app (a "self-hosted runner", ROADMAP task 485). Nothing else changes: the same button in the Actions tab, the same checks on Linux first, the same signing with the API key and the same upload. To set it up, once the repository is private, run `tools/setup_mac_runner.sh` from Terminal on the Mac, in the repository. It needs the GitHub CLI signed in as the owner (`brew install gh`, then `gh auth login`), and it checks the repository is private, checks Xcode (the iOS SDK `MIN_IOS_SDK` asks for) and CocoaPods, downloads GitHub's runner app into `~/actions-runner-battleplan` and checks its SHA-256, registers it with the label `battleplan` as a login item, and sets the repository variable `IOS_ON_MAC` to `on`. From then on Release iOS builds on the Mac whenever `IOS_ON_MAC` is `on` and the repository is private; tick **on_github_mac** when starting it to send one run to GitHub's Mac (billed). `tools/setup_mac_runner.sh --ci` also turns on `CI_ON_MAC`, which runs CI's tests and builds on the Mac (task 486, [On your Mac](#what-a-push-to-main-runs)), and `--ci-off` turns that off again. `--off` switches everything back to GitHub's machines, `--on` back again, and `--remove` unregisters the runner and deletes its folder. While the repository is public the workflow never uses the Mac, whatever `IOS_ON_MAC` says, and the script won't set it up: a runner on someone's own computer shouldn't take a public repository's jobs. Things to know: the run waits for the Mac while it's asleep or nobody is logged in (a locked screen is fine), for up to a day before GitHub gives up on it; the job runs as the owner, with the login keychain, so the first run there may ask whether `codesign` may use a key (click **Always Allow**); the Mac keeps the development certificate its first run makes and later runs reuse it, so the revoke steps run only on GitHub's Mac, and a run on GitHub's Mac revokes the Mac's too, after which the Mac's next run makes another; the first run also installs Flutter (the workflow's version) in the runner's folder, and Xcode's build files stay in DerivedData between runs, so later builds there are quicker; and the runner takes its PATH from the Terminal the script ran in (its `env.sh`), so run the script again after moving CocoaPods or Xcode.

With release set to Manual, an approved version waits as **Pending Developer Release** until someone clicks **Release This Version** on its page in App Store Connect (Distribution, the version under iOS App). That button appears only once the version leaves **In Review**, which usually happens a minute after Apple's "Review of your submission is complete" email; for 1.4.1 it took about eight hours (approved 2026-11-12 at 3:04 PM CST, released by the owner that night). Never use "remove this version from review" while waiting: it throws away the approval. `ios/ExportOptions-AppStore.plist` says how the archive is exported: for the App Store, uploaded, with symbols, keeping the build number.

To check a build on your Mac without signing: `flutter build ios --release --flavor prod -t lib/main_prod.dart --no-codesign`.

## Android builds

Android builds run only in GitHub Actions, never on a Mac (no Java or Gradle locally). **Android build** in the Actions tab takes the app (dev or prod) and makes an App Bundle for Google Play and an APK to install, both signed with the Play upload key, with its SHA-1 and SHA-256 in the run's summary (Firebase needs them for Google sign-in). Download them from the run's Artifacts within three days, which is how long the run keeps them. The build number is the commit count, as on the web.

CI doesn't build Android, so when `FLUTTER_VERSION` changes, check `android/settings.gradle.kts` against the new Flutter's minimum Android Gradle Plugin, Kotlin and Gradle versions (`packages/flutter_tools/gradle/src/main/kotlin/DependencyVersionChecker.kt` in the Flutter SDK), or run **Android build** (dev) once before a release. Flutter 3.50.0 stopped Release Android on 2026-11-16 until the Android Gradle Plugin went to 9.1.1 and Kotlin to 2.4.10; it still warns below 9.3.1, 2.4.20 and Gradle 9.5.0, which are worth taking with the next Flutter update.

The upload key lives in the repository's secrets: `ANDROID_UPLOAD_KEYSTORE_BASE64` (a PKCS #12 keystore), `ANDROID_UPLOAD_KEYSTORE_PASSWORD` (the keystore's and the key's), and `ANDROID_UPLOAD_KEY_ALIAS`. `android/app/build.gradle.kts` signs release builds with it when the workflow provides it, and with the debug key otherwise; the workflow refuses a prod build without it. Keep the keystore and password in 1Password too (ROADMAP task 126). If it's lost, Google Play can reset the upload key, since Google holds the app signing key (Play App Signing). The prod build checks that the key's owner name contains "BattlePlan", so make it with a name like `CN=BattlePlan`.

**Release Android** in the Actions tab (`.github/workflows/release-android.yml`) builds prod the same way (it runs Android build) and uploads the App Bundle to Google Play. Start it on `main`; it waits for CI on the commit (`skip_ci_check` skips that). Pick the track: **internal** (the default) or **closed** testing roll out to their testers once Play has processed the bundle; **production** is always uploaded as a draft, with no release notes: in the Play Console, paste the newest notes from [STORE-LISTING-PLAY.md](STORE-LISTING-PLAY.md) (Release notes, production) into it, check it, and send it for review. Tick **draft** for any track while the app has never been published, since Play takes only drafts until then. It needs, besides the upload key:

- Google Play access: keyless sign-in (2026-11-09): GitHub's token through battleplan-prod's workload identity pool, provider `github-android` (accepts only `release-android.yml` on main), as `play-release@battleplan-prod.iam.gserviceaccount.com`, which has no Google Cloud roles and is invited in the Play Console with Release apps to testing tracks and Release to production for BattlePlan; battleplan-prod has the Google Play Android Developer API on. No JSON key or `PLAY_SERVICE_ACCOUNT_JSON` secret.

Google Play takes uploads from the workflow only after the app exists in the Play Console and its first App Bundle was uploaded there by hand (any Android build artifact for prod), which also turns on Play App Signing.

**App Links** need `hosting/well-known/<flavor>/assetlinks.json` with the SHA-256 of every key that signs that app, or Android won't open `getbattleplan.app` links in it. Since 2026-11-10 dev's file lists the upload key's, and prod's lists the upload key's and Play App Signing's: the four SHA-256s on the prod Android app in Firebase, which were read from Play Console that day. They come from:

- the upload key: the `SHA256:` line in an Android build run's summary (it signs both dev and prod);
- Play App Signing's keys (prod only, what Play-installed apps are signed with): Play Console, Test and release, App integrity, App signing, "App signing key certificate", SHA-256, and any earlier signing key the page lists.

When a key is added or changes, add its SHA-256 to the flavor's file and its SHA-1 and SHA-256 to that flavor's Android app in Firebase (Project settings), which Google sign-in needs. Never guess a fingerprint. Both Android apps in Firebase have the upload key's SHA-1 and SHA-256 (dev's since 2026-11-10, beside the old debug key's), so Google sign-in works in the builds it signs, and prod's also has Play App Signing's. To check a key without a phone, ask Identity Toolkit's `getProjectConfig` with the app's API key, `androidPackageName`, and the key's `sha1Cert`: it answers `INVALID_CERT_HASH` for a key Firebase doesn't know, the error Android shows as "Something went wrong" on Continue with Google. `tools/build_hosting.sh` warns while a flavor has no `assetlinks.json`. Play Console's Deep links page checks the file once it's live.

## End-to-end test

`integration_test/e2e_test.dart` runs the real app against the emulators (store checklist 1.13): the seeded coach opens a team's invite code, then a new parent signs up with email, finishes setup (which must start from the name they typed), joins with the code, picks their player from the card at the top of the chat and asks to be linked, chats, posts a photo, and sees who they're waiting on; the coach approves the claim on the Team tab; and the parent answers an RSVP (PLAYER-3, since 2026-11-16; on a team only players have answers, so a parent can't RSVP before they're linked). Last, it checks the navigation suits the screen: the side rail from 840 points wide, the tab bar below (an iPad can't be turned by a test, so its orientations and Split View are in `test/ipad_layout_test.dart`). Any error fails it. Google sign-up needs a real Google account and the system photo picker can't be tapped by a test, so those are checked by hand; a stand-in picker hands the app one photo, which uploads and posts like any other.

With the emulators running and the seed loaded (steps 1 and 2 above):

```sh
flutter test integration_test/e2e_test.dart -d <iPhone or iPad simulator> \
  --flavor dev --dart-define=USE_EMULATORS=true
```

On Android, tick **End-to-end test APK** in **Android build**, install the `-e2e.apk` on an Android emulator (`adb install`), and open it: the test runs as the app starts, against the emulators on this Mac at `10.0.2.2`, and prints its result to `adb logcat` under `flutter`.

## App Check

App Check proves requests come from the real apps (ARCH §6.9). It runs in **monitor mode**, and stays there (decided 2026-12-08, #5): enforcing would refuse phones on older builds, devices that fail App Attest or Play Integrity, and web visitors reCAPTCHA scores low, with no way through, while sign-in and the rules already guard the data. Neither project has a web reCAPTCHA Enterprise key, so the repository has no `APP_CHECK_WEB_KEY_PROD` or `APP_CHECK_WEB_KEY_DEV` variable and the web app sends no tokens. The steps below are for a later look, only if scripted abuse shows up.

**The app** (`lib/app/app_check.dart`, started in `bootstrap.dart` right after `Firebase.initializeApp`, with token auto-refresh on):

| Build | Provider |
|---|---|
| Emulators (`USE_EMULATORS=true`) | None. The `demo-` project has no App Check backend, and the emulators don't check tokens. |
| Dev on a phone or simulator | Debug provider. Pass `--dart-define=APP_CHECK_DEBUG_TOKEN=<token>` to use a registered token (CI); without it the SDK makes one up and prints it in the native log (Xcode console or `adb logcat`, "debug token" / "debug secret"). |
| Prod on Android / iOS | Play Integrity / App Attest, falling back to DeviceCheck before iOS 14. Never the debug provider. |
| Web | reCAPTCHA Enterprise with `--dart-define=APP_CHECK_WEB_KEY=<site key>`. A dev web build can take `APP_CHECK_DEBUG_TOKEN` instead (generate one under Manage debug tokens). Without either, App Check is off on that build and the startup log says so; it never crashes. |

The web SDK remembers the last provider in the browser's local storage and reuses it on the next load, so after switching keys clear the site data.

**Functions** (`functions/src/shared/callable.ts`): every callable imports `onCall` from there, which sets `enforceAppCheck` from one switch (a unit test fails if a handler imports firebase-functions' `onCall` directly). `getInvitePreview` and `logClientError` still need no sign-in (and `invites`, for its `getInvitePreview` op, #54); once enforced, they need an App Check token like every other callable. In monitor mode a request without a valid token still runs, and each call logs `Callable request verification` with `verifications.app` = `VALID`, `MISSING`, or `INVALID`.

**The one-line switch:** in `functions/src/shared/callable.ts`, change

```ts
const enforceAppCheckByDefault = false;
```

to `true`, then deploy Functions. To enforce on one project first, put `ENFORCE_APP_CHECK=true` in `functions/.env.<project id>` (git-ignored, so on the machine that deploys) instead; `false` there turns it back off for that project.

**Console steps, per project** (`battleplan-dev-ecce4` first, then `battleplan-prod`):

1. **Register the apps** in Firebase console → App Check → Apps:
   - Android (`app.getbattleplan.dev`, `app.getbattleplan`): Play Integrity. Add the SHA-256 of the upload key and the Play app signing key in Project settings, and link the Play Console app to the Cloud project (Play Console → App integrity).
   - iOS: App Attest (and DeviceCheck for the fallback). Needs the Team ID. Turn on the App Attest capability for `app.getbattleplan` in the Apple Developer portal; the prod configs already sign with `ios/Runner/RunnerProd.entitlements` (`appattest-environment` = `production`). DeviceCheck needs a DeviceCheck key (.p8) uploaded.
   - Web: create a reCAPTCHA Enterprise key (Google Cloud console → Security → reCAPTCHA, type Website, domains `getbattleplan.app`, `battleplan-dev-ecce4.web.app`, the preview-channel domain, and `localhost`), register it as the web app's provider, and build with `--dart-define=APP_CHECK_WEB_KEY=<site key>`. The key isn't secret; it goes in the build script or CI variables.
2. **Debug tokens** (Apps → ⋮ → Manage debug tokens), dev project only: one per developer machine or simulator (copy it from the native log or browser console on first run), and one for CI, stored as a GitHub secret and passed as `--dart-define=APP_CHECK_DEBUG_TOKEN=${{ secrets.APP_CHECK_DEBUG_TOKEN }}`. Never register debug tokens on prod. The emulator runs need none.
3. **Monitor**: App Check → APIs shows verified, unverified-outdated, and unverified-invalid requests for Firestore and Storage. For Functions, filter Logs Explorer on `jsonPayload.message="Callable request verification passed"` or `"…failed"` and compare `jsonPayload.verifications.app`. Wait until old app versions without App Check have mostly updated (Remote Config `min_supported_version` can force it).
4. **Enforce**: flip the switch above and deploy Functions, then App Check → APIs → **Enforce** for Cloud Firestore and Cloud Storage. Enforcement takes up to 15 minutes. To back out, unenforce in the console and set the switch to `false`.

## Super admins

Grant the `superAdmin` claim to someone who has signed in at least once:

```sh
npm --prefix tools/seed run super-admin -- battleplan-dev-ecce4 someone@example.com
npm --prefix tools/seed run super-admin -- battleplan-dev-ecce4 someone@example.com --revoke
```

## App Review demo account

App Review needs a demo account with a seeded team (SPEC §10). `tools/seed/demo.ts` makes one on the **dev** project (`--write-to-dev`), on **prod** (`--project battleplan-prod --write-to-prod`; App Review uses prod, since Release iOS builds point there), or on the emulators, and refuses every other project. It uses your gcloud sign-in (`gcloud auth application-default login`, then `gcloud auth application-default set-quota-project battleplan-dev-ecce4`), so there's no key file:

```sh
DEMO_PASSWORD='<at least 12 characters>' npm --prefix tools/seed run demo -- \
  --project battleplan-dev-ecce4 --write-to-dev
```

It creates or updates `appreview@getbattleplan.app` (or `DEMO_EMAIL`), which owns *Thunder*, a team of adult players with one player linked to its own member and a pending player to approve, and is a parent on the kids' team *Cyclone*, with messages, events, RSVPs, and a pinned link. Running it again resets the password and rewrites the same `demo-` documents. Put the email and password in the App Review notes, never in the repo, with where to sign in: the sign-in screen offers only Google and Apple (SPEC AUTH-1), so the demo account signs in at `getbattleplan.app/emaillogin` (on dev, `battleplan-dev-ecce4.web.app/emaillogin`). To try it locally, start the emulators and run `npm --prefix tools/seed run demo:emulators`. The prod demo account was made this way on 2026-10-17; its team's invite code is in docs/STORE-LISTING.md.

## App icons and splash screens

The icons and splash screens come from the brand mark (SPEC §7.1), Bubble Tank on royal blue, which `tools/make_brand.py` draws from one list of shapes: it writes `assets/brand/*.svg` (`background.svg` is the tile alone, Android's adaptive icon background, drawn at two thirds because Android shows the middle two thirds of that layer), `website/logo.svg` (the logo on no tile, its track in Army green: the website's header), `website/wordmark.svg` (the name in Lilita One's letters, kept in the script as outlines), `website/favicon.svg` (on its rounded tile) and `website/favicon-small.svg` (the browser-tab icon, also written to `web/`), the inline mark and name in `web/index.html`'s loading screen, and the sign-in screen's painters, `BrandMark` and `BrandWordmark` in `lib/core/widgets/brand_mark.dart` (generated: don't edit it by hand). To change the mark, edit `tools/make_brand.py`, run `python3 tools/make_brand.py` (it formats the Dart if `dart` is on the path), then run `tools/brand_icons.sh` (it needs Google Chrome to render the SVGs, and macOS's `sips` to size the web icons) and commit what they write under `assets/brand/`, `android/`, `ios/`, `lib/`, `web/`, and `website/`; the Play listing's `store/google-play/icon-512.png` is `assets/brand/icon.png` at 512, and its feature graphic and the website's `images/og.jpg` show `website/logo.svg` and `website/wordmark.svg`, so retake those too. The splash screens put the mark on Dark's page, `#0E0E0D`, the default color scheme's (ARCH D73): the colors are `flutter_native_splash`'s in `pubspec.yaml` and the loading screen's `--bg` in `web/index.html`.

## Everyday commands

| What | Command |
|---|---|
| Regenerate code after editing a model or provider | `dart run build_runner build` (or the **Code generation (watch)** task) |
| Regenerate shared constants after editing `shared/constants.json` | `dart run tools/gen_constants.dart` |
| Strings | Edit `lib/l10n/app_en.arb`; `flutter gen-l10n` (also run by `flutter run` and `flutter build`) writes `lib/l10n/gen/`, which isn't committed |
| App tests | `flutter test` |
| App coverage (at least 80% of domain and data layers) | `flutter test --coverage && dart run tools/check_coverage.dart` |
| Lints | `flutter analyze` and `tools/check_imports.sh` |
| Functions tests | `npm --prefix functions test` |
| Security-rules tests | `npm --prefix functions run emulators:test` (starts its own emulators) |
| Functions coverage (at least 80%, all functions tests) | `npm --prefix functions run emulators:coverage` |
| Seed and demo-seed tests | `npm --prefix tools/seed test` |

CI runs all of these on every PR, and on a push to `main` the ones the push can affect (`.github/workflows/ci.yml`). Generated model and provider files (`*.g.dart`, `*.freezed.dart`) and `constants.g.dart` are committed, and CI fails if they're stale.

### What a push to main runs

A push doesn't wait for jobs it can't affect. CI's first job, **What changed** (`tools/ci_changes.sh`), lists every file that a commit touched since the last commit CI passed on, and the run's summary page says what it found and which jobs run:

| Files | App (format, analyze, test) | Functions and security rules | Web build | Deploy to dev |
|---|---|---|---|---|
| `docs/`, `store/`, `README.md` and the other notes at the top, `.vscode/`, `.claude/`, `website/README.md`, and the workflows started by hand (`.github/workflows/` except `ci.yml`) | | | | |
| `website/`, `hosting/`, `web/` | | | runs | Hosting |
| `lib/`, `assets/`, `pubspec.yaml`, `pubspec.lock`, `l10n.yaml`, `build.yaml` | runs | | runs | Hosting |
| `test/`, `integration_test/`, `dart_test.yaml`, `analysis_options.yaml`, `ios/`, `android/` | runs | | | |
| `functions/` | | runs | | Functions (not for `functions/test/`) |
| `firestore.rules`, `storage.rules`, `firestore.indexes.json` | | runs | | the rules |
| `tools/seed/` | | runs | | |
| Anything else: `shared/`, `tools/`, `firebase.json`, `.github/workflows/ci.yml`, a new folder | runs | runs | runs | everything |

A few files are read from both sides and run both: `functions/src/shared/constants.ts` and `functions/test/unit/fixtures/` (the app's tests read them), and, which the server's tests read, `web/firebase-messaging-sw.js`, `lib/features/groups/domain/chat_colors.dart`, and the three app files whose lists the rules repeat by hand: `groups/domain/group.dart` (the chat backgrounds), `plays/domain/play.dart` (the board variants), and `documents/domain/document.dart` (the document types).

- **It compares with the last commit CI passed on, not with the push before.** A push whose run failed or was canceled stays in the comparison until a run passes, and a file counts even if a later commit put it back as it was, since the failed run may have deployed it. So "CI passed on this commit", which the releases wait for, still means every check passed on the files as they are, and dev holds `main`.
- **It runs everything when it can't be sure:** on a pull request, on a run started by hand, when a path isn't in the table, when CI hasn't passed in the last month or GitHub doesn't answer, when the branch's history was rewritten, after a **Release to dev** (dev may hold another branch), and after a CI run on a commit that isn't part of the push (an old run started again, say).
- **A fix to a release doesn't wait for the tests.** Release to dev, Release to prod, Release iOS, Release Android and the Android build are started by hand, and no job of CI's reads their workflow files or checks them. So a push that changes only those passes in seconds, and the release can start. That holds while `ci.yml` uses none of them, which `test/tools/ci_changes_test.dart` checks.
- **To run and deploy everything again,** start **CI** from the Actions tab (**Run workflow**). **Re-run all jobs** on a push's run compares again and may skip the same jobs.
- **When a test starts reading a file from another part of the repo,** its job has to be on that file's line in `needs_of` in `tools/ci_changes.sh`. `test/tools/ci_changes_test.dart` and `functions/test/unit/ci_changes.test.ts` look for every file the tests open by name and fail when a rule would skip their job, but they can't see a path put together at run time.
- **Settings → About on dev** shows the build number and commit of the last push that changed the app or the website: a push that changes neither doesn't build or deploy Hosting. The run's summary page says what each push ran and deployed.
- **By hand:** `tools/ci_changes.sh --base <commit>` says what a push of `HEAD` would run if CI last passed on that commit.

The App job runs its checks first and then the tests, a test file on each of the machine's cores at once (`--concurrency`), the biggest files first, which is how CI's command differs from a plain `flutter test`. GitHub's Linux machines have four cores for a public repository and two for a private one, and in a private repository each job is billed for its minutes, rounded up (ARCH §9, Minutes), so what a push leaves out is also what it isn't billed for.

**On your Mac.** With the repository private and the repository variable `CI_ON_MAC` set to `on` (`tools/setup_mac_runner.sh --ci`, [Building on your Mac](#iphone-and-ipad-builds)), the App job, the Web build and the Functions job run on the owner's Mac, free, on all of its cores (ROADMAP task 486). What changed and the deploy to dev stay on GitHub's machines, so the sign-in to Google never happens on the Mac, and so do pull requests' runs. The Mac runs one job at a time, so the three take turns, and a push waits while the Mac is asleep or nobody is logged in (for up to a day; then the run fails). Before a few days away from the Mac, run `tools/setup_mac_runner.sh --ci-off`, or set `CI_ON_MAC` to `off` in the repository's settings (Secrets and variables, Actions, Variables), and pushes run on GitHub's machines again. The Functions job starts the Firebase emulators on their usual ports, so it fails if emulators are already running on the Mac for something else. The jobs' commands work on both machines: `getconf` and `wc` where they used `nproc` and `find -printf`, and the Mac's own PDFium.

## Security alerts and the server's account

- **Dependabot alerts** (#5): on since 2026-12-08. GitHub emails an alert when a library the app (pub), the server (npm) or a workflow uses has a known hole; read them with `gh api repos/jfreema/battleplan/dependabot/alerts?state=open`. When one comes: update just that package (`flutter pub upgrade <package>`, or `npm --prefix functions update <package>`, or the action's version in the workflow), run CI's checks, and commit; an update the package's own range won't take is a version bump in `pubspec.yaml` or `functions/package.json`. There's no Dependabot version-update file: its pull requests would each run CI.
- **The functions' own account** (#5): every function runs as `functions-runtime@<project>` (`setGlobalOptions` in `functions/src/index.ts`), which `tools/setup_functions_service_account.sh dev|prod` made on 2026-12-08 with only what the functions use (its comment lists each role and why). When a function starts using another Google service, or reads a secret by hand instead of declaring it with `defineSecret` (the deploy grants declared ones), add its role to the script and run it in dev and prod before that code is pushed; otherwise the call is refused in the deployed functions though every emulator test passes. `firebase deploy --only functions --dry-run --project <project>` shows the deploy's own account checks without changing anything.

## Where code goes

- `lib/features/<feature>/` has `domain/` (models and repository interfaces, pure Dart), `data/` (the only Firebase code), `application/` (providers and multi-repository services), and `presentation/` (screens and controllers).
- Repository providers are declared in each feature's `application/providers.dart` and wired to Firebase implementations in one place, `lib/app/providers.dart`. Tests override them with fakes (`test/helpers/fakes.dart`).
- Widgets import `package:material_ui/material_ui.dart`, Flutter's standalone Material library, not `package:flutter/material.dart`.
- **A new value in `shared/constants.json`** (a sport, an event type, an RSVP answer, a color scheme): run `dart run tools/gen_constants.dart`, and add it to the rules too wherever they list that enum by hand. `functions/test/unit/rules_lists.test.ts` names every list in `firestore.rules` and `storage.rules` and the list each must match, so `npm --prefix functions test` says which rules lines must change with it, and fails until they do. The same goes for the three app lists the rules repeat: the chat backgrounds (`ChatBackground`), the play board variants (`BoardVariant`), and the document types (`documentContentTypes`). A list newly written into the rules needs a line in that test's table.
- **Watching a team:** `ref.watch(settledGroupProvider(id))`, the team without its newest message, or `groupProvider(id).select((g) => g.value?.field)` for one field. A whole `groupProvider` watch draws the screen again on every chat message; keep it for a screen that shows the newest message, and say so beside it (#54, `test/redraw_test.dart`).
- **Super-admin actions** are ops of one callable, `admin` (`functions/src/admin/handlers.ts`, #54): a new one is a plain function there and a line in `ADMIN_OPS`, called from the app as `_call('<op>', data)` in `FunctionsAdminRepository`, and from a server test as `adminOp('<op>').run(request)` (`functions/test/ops.ts`). Every deployed function slows every deploy, so add a callable of its own only for something new in kind.
- Icons come from `AppIcons` (Material Symbols Rounded; a new one is named `Symbols.<name>_rounded` there, then `python3 tools/make_app_icons.py` adds it to the app's own `Symbols`, #129), spacing and sizes from `core/design/tokens.dart`, and colors from the theme: `GumdropColors.of(context)` for the scheme's roles and candies (or the older `AppColors`), never a hard-coded hex (ARCH §5.5).
