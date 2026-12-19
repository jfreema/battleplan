# BattlePlan — Setup TODO

Things only you can do (accounts, payments, decisions), organized by phase. **Nothing is bought until the phase that needs it,** except the domain, which was worth securing early. We build and test against Firebase's local emulators first, which need no account and cost nothing.

Go-live happens in six phases, web first (decided 2026-10-12; [docs/ROADMAP.md](docs/ROADMAP.md), ARCH D60). Apple sign-in, the App Store, Google Play, and Facebook each wait for a phase of their own.

| Phase | When | Spend |
|---|---|---|
| **0 · Get ready to build** | Done | $8.20: the domain's first year (it renews at $14.20/year) |
| **During development** | When a feature needs it | $0. A card is on file for the dev project's Blaze plan, but usage is ≈ $0. |
| **1 · Website and web app go-live** | Before our team moves over | ≈ $0–3/month for Firebase at a few teams. Email $0: Firebase Auth sends signup emails, Resend Free sends invites |
| **2 · GDPR and EU, backups, security** | Right after Phase 1 | Backups under $1/month (team backups in Amazon S3 are cents a month at our size) |
| **3 · Sign in with Apple** | After Phase 2 | $99/year: Apple Developer |
| **4 · iPhone and iPad on the App Store** | After Phase 3 | $0 more (the same Apple membership) |
| **5 · Android on Google Play** | After Phase 4 | $25: Google Play (one time) |
| **6 · Facebook sign-in and SSO** | After Phase 5 | $0 for Facebook |

Some approvals take days or weeks, so each phase says how far ahead to start.

---

## Phase 0 · Get ready to build (done; free except the domain)

### Install the dev tools

Updated 2026-10-11: everything is installed, and `flutter doctor` is clean for iOS, Android, and Chrome.

| Tool | Status |
|---|---|
| Homebrew, git, GitHub CLI | ✅ |
| GitHub repo | ✅ `jfreema/battleplan`, private |
| VS Code extensions: Dart, Flutter, ESLint, Prettier | ✅ |
| Google Chrome | ✅ |
| Node 22 | ✅ 22.23.3 |
| Firebase CLI | ✅ 15.33.0 |
| Flutter SDK | ✅ 3.47.6 |
| FlutterFire CLI | ✅ 1.4.1 |
| CocoaPods | ✅ 1.17.0 |
| Google Cloud CLI | ✅ 588.0.0 |
| Java runtime (not the language) | ✅ Bundled with Android Studio |
| Android Studio and the Android SDK | ✅ |
| Xcode | ✅ |

Your `~/.zshrc` now puts Node 22, Android Studio's Java runtime, and the FlutterFire CLI on your PATH. Open a new terminal to pick them up.

You won't write any Java. Android's build tools and Firebase's local database emulator run on the Java runtime, the way iOS builds need Xcode.

**Your steps**

- [x] **1. Xcode.** Install it from the Mac App Store (~15 GB) and open it once to accept the license. Then run this in Terminal; it asks for your Mac password:

  ```sh
  sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer && sudo xcodebuild -runFirstLaunch
  ```

- [x] **2. Android SDK.** Open Android Studio and click through the setup wizard, choosing *Standard*. It downloads the Android SDK and an emulator.
- [x] **3. Tell me when both are done.** I accepted the Android licenses and ran `flutter doctor` until iOS, Android, and Chrome all showed ✓ (2026-10-11).

### Accounts and decisions

- [x] **Use your personal Gmail** for BattlePlan's services. Without the LLC, a separate account isn't needed. 2-Step Verification confirmed on 2026-10-10.
  - It owns the Firebase projects, and later the billing account and Google Play.
  - Whoever can sign in controls the app's servers, billing, and Play listing, so keep 2-Step Verification on and your recovery phone and email current (myaccount.google.com/security).
  - Google's sign-in screen shows the project's support email. When you turn on Google sign-in, pick `battleplan-help@googlegroups.com` there, not your Gmail.
  - Optional: after creating the dev project, add a second Google account you control as an owner (*Project settings → Users and permissions*). Losing access to one account then never locks you out.
- [x] **Create a Google Group for that support email**: `battleplan-help@googlegroups.com`, created and tested 2026-10-09.
- [x] **Make a BattlePlan vault in the family 1Password** for every login and 2FA recovery code. Don't share it with the family. *Done 2026-10-11: the "Battle" vault.*
- [x] **Bought `getbattleplan.app` at Cloudflare** (SPEC Q8) on 2026-10-10: $8.20 the first year, then $14.20/year. It expires 2027-10-10 unless auto-renew (on by default) renews it, so leave auto-renew on.
  - The Cloudflare account signs in with Google, so your Gmail's 2-Step Verification protects it. Cloudflare's own two-factor (*My Profile → Authentication*) is an optional extra layer.
  - [x] **Verify the domain's contact email if Cloudflare asks.** No verification email came; the Cloudflare account signs in with Google, so its email is already verified (checked 2026-10-11).
  - Until Phase 1, the app uses the free `battleplan-dev-ecce4.web.app` address. The domain is for the website, the web app at `/app`, invite links, email, and the privacy and support pages.
  - `battleplan.app`, `.io`, and `.com` are taken. `.io` would have cost the most ($50/year to renew).
- [x] **Created both Firebase projects** on 2026-10-10, on the free Spark plan. IDs are permanent:
  - dev: **`battleplan-dev-ecce4`** ("the dev project" in these docs)
  - prod: **`battleplan-prod`**. It stays on Spark until Phase 1.
- [x] **Log in from the terminal** so I can run setup commands as you: `firebase login`, then `gcloud auth login` and `gcloud auth application-default login`.
- [x] **App ID** (iOS bundle ID / Android package name): `app.getbattleplan`, the domain reversed, so it stays with the app if an LLC takes it over later. Dev builds use `app.getbattleplan.dev`. It can change until the first TestFlight upload (Phase 4).

**What this unlocks.** M0 through M3 run entirely on the local emulators, for free:

- sign-in (email, plus simulated Google);
- chat, polls, schedule, and documents;
- the server functions and security rules.

iOS runs in the Simulator, and Android runs in an emulator or on your own phone.

---

## During development (free; when a feature needs it)

- [x] **Upgrade the dev project (`battleplan-dev-ecce4`) to the Blaze plan** when we first need server functions or photo storage running in the cloud. *Done in M1, with a budget alert at $5.*
  - It needs a card, but expected cost at testing volume is ≈ $0.
  - Budget alerts: Cloud Billing → *Budgets & alerts*, at $5, $25, $50, and $100.
- [x] **Email-sending service** for setup emails, team invites, and security notices (Firebase can't send these): Resend's free tier, with `getbattleplan.app` verified. *Done 2026-10-11: the API key is in Secret Manager as `RESEND_API_KEY` and in the Battle vault. The DMARC record is part of Phase 1.*

- [ ] **Raise the oldest app version that may open BattlePlan, so the old invite functions can go** (#54, 2026-11-29). The invites are one callable now, `invites`, and the ten old ones (`getTeamInvite`, `redeemInvite`, and the rest) stay deployed only for app versions from before it: iPhone and Android 1.4.7 and earlier. Run **Release to prod** before the next phone build goes out, so the server has `invites` before any phone calls it. That build is 1.4.8 (task 507). Once nearly everyone is on it (App Store Connect's App Analytics and the Play Console's Statistics show versions), set Remote Config's `min_supported_version` in prod to 1.4.8 and tell me, and I'll take the ten out (10 fewer functions on every deploy). Raising it shows everyone on an older version a Please update screen, so the timing is yours. That screen has an **Update** button to the store from 1.5.11 on (#186); on 1.5.10 and earlier it only says to update, and people find BattlePlan in the App Store or Google Play themselves. Since #193 (ROADMAP task 597) the minimum is set in the Super Admin Panel, for iOS, Android and the web each: Platform settings, **Set the minimum app version**, once the step under 1.5.13 below is done; the Firebase console still works too.

**Testing on your own phones is free.**

- **Android:** install test builds directly on your phone.
- **iPhone:** a free Apple ID can install builds for basic testing. Push notifications, Sign in with Apple, and invite links that open the iPhone app wait for Phases 3 and 4. Until then, use the web app in Safari or from the Home Screen.

---

## Phase 1 · Website and web app go-live (before our team moves over)

The website and the web app at `getbattleplan.app/app`, in desktop and phone browsers. No Apple, App Store, or Google Play steps yet.

**Email, the cheapest way** (ARCH §6.7, D61): Firebase Auth sends every signup and account email for $0 (Cloudflare's sending would cost at least $5/month). Resend Free keeps sending invites and setup emails for $0, up to 100 a day. Cloudflare Email Routing receives `support@` and `privacy@` for free.

- [x] **Set up the production project, `battleplan-prod`** (created 2026-10-10). *Done 2026-10-13: Blaze with budget alerts, and `getbattleplan.app` live on its Hosting (ROADMAP tasks 114 to 116).*
  - Its region is decided: `us-central1` (SPEC Q11). The database's region is permanent.
  - Upgrade it to Blaze and set budget alerts the same day, at $5, $25, $50, and $100.
  - Connect `getbattleplan.app` on its Hosting page (*Add custom domain*). In Cloudflare, add the records Firebase shows and set each to **DNS only** (grey cloud). A proxied (orange) record points the domain at Cloudflare instead of Firebase, so Firebase can't verify it or issue the certificate.
  - Our team's data on prod carries straight into every later phase.
- [x] **Support address.** In Cloudflare, turn on Email Routing for `getbattleplan.app` (*Compute → Email Service → Email Routing*), verify your Gmail as the destination, and forward `support@getbattleplan.app` and `privacy@getbattleplan.app` to it. *Done (ROADMAP task 111).*
- [ ] **Firebase's built-in emails from your domain**, after the domain is connected to prod Hosting. In prod, go to *Authentication → Templates → Customize domain* and add the records it lists, with the CNAMEs set to DNS only. Merge Firebase's SPF entry into the one apex `v=spf1` record; a domain can have only one. Set the sender to "BattlePlan" `<noreply@getbattleplan.app>` and the reply-to to `support@getbattleplan.app`. Verification can take up to 24 hours. *Deferred 2026-10-13 at your choice: Firebase's own sender is fine while it's our team; do it before inviting other teams (ROADMAP task 112). Not set up yet as of 2026-10-15.*
- [x] **DMARC record.** Add `_dmarc` with `v=DMARC1; p=none; rua=...` and turn on Cloudflare DMARC Management to read the reports. It gets stricter in Phase 2. *Done 2026-10-13 (ROADMAP task 190).*
- [x] **Bootstrap yourself as prod's first super admin.** I'll give you the one command to run. *Done 2026-10-13 (ROADMAP task 118).*
- [x] **Fill in the legal pages.** The Privacy Policy, Terms of Use, and delete-account drafts have bracketed placeholders for your legal name, governing law, and effective date. *Done 2026-10-13 (ROADMAP task 121).*
- [ ] **Move our team over:** beta on the web with our team, then post the invite link in GroupMe and show the QR code at practice. Run both apps for about two weeks.
- [ ] **Check the bill** after those two weeks: Cloud Billing → *Reports*, by service. I'll compare it with the cost model.

---

## Phase 2 · GDPR and EU, backups, security (right after Phase 1)

- [ ] **Data processing terms.** Accept Google's data processing terms for both Firebase projects (in the Firebase console's project settings), and keep copies of Resend's and Cloudflare's.
- [ ] **Decide whether BattlePlan serves EU teams on purpose.** If it does, GDPR Art. 27 asks for a representative in the EU, which is a paid service.
- [ ] **Team backups' bucket** (#162, SPEC ADMIN-11, ARCH §6.12, D97; replaces the R2 bucket). The code is built; backups start once there's a bucket. 1) In the AWS console (aws.amazon.com, an account of BattlePlan's own), *S3 → Create bucket*: a name of lowercase letters, digits and dashes with no dots (`battleplan-team-backups`, or with a few digits after if it's taken), region `us-east-1`, *Block all public access* left on, versioning off, no lifecycle rule (the backups delete themselves on time, and a rule would delete files backups still need). 2) *IAM → Users → Create user* `battleplan-backups`, no console access, with an inline policy that allows `s3:ListBucket` on the bucket and `s3:GetObject`, `s3:PutObject` and `s3:DeleteObject` on `bucket/*`, and nothing else; then *Security credentials → Create access key*, "Application running outside AWS". 3) Say OK in chat, and I start `tools/setup_backups.sh dev`, then `prod`, in a Terminal tab on the Mac; at its prompts, press Return for Amazon S3 and `us-east-1`, then paste the bucket's name, the access key ID and the secret access key (the secret isn't shown). The key goes from AWS straight into the terminal, never a website or me; the script checks it against the bucket and saves everything as the `BACKUPS` secret. 4) Save the encryption key it makes in the Battle vault, with an offline copy: without it no backup can be read. It's the `encryptionKey` in the Google Cloud console's *Security → Secret Manager → BACKUPS*, the latest version's *View secret value* (the run ends with the link). Wasabi works too (type it at the first prompt in step 3), but bills $7.99 a month at least and each object for 90 days. The privacy policy names Amazon S3; tell me if you pick Wasabi.
- [x] **App Check on the web: a key, then blocking** (#5). *Set aside 2026-12-08 (ROADMAP task 573), nothing to do:* blocking would refuse phones on older builds, devices that fail Apple's or Google's check, and web visitors reCAPTCHA scores low (VPNs, privacy settings), with no way through, and the web key alone adds a reCAPTCHA badge and Google's script to the web app for numbers no one acts on. Sign-in and the security rules already guard every team's data. App Check stays in monitor mode on the phones; it's worth another look only if scripted abuse shows up (ARCH §6.9).
- [x] **The functions on an account of their own** (#5). *Done 2026-12-08 (ROADMAP task 573):* I ran `tools/setup_functions_service_account.sh` in dev and prod, and the functions name `functions-runtime@<project>`; they move to it with the next deploy (dev on your push, prod at Release to prod).
- [x] **Library security alerts** (#5). *Done 2026-12-08 (ROADMAP task 573):* Dependabot alerts are on. The first 40 were all in the server's and the demo seed's npm libraries: 38 are fixed by updates and close when they're pushed, and 2 are dismissed (a gRPC server flaw in a library only the rules tests use). New alerts are rare and come by email: forward one to me and I'll update it.
- [x] **Firestore delete protection** (#5). *Done 2026-12-08 (ROADMAP task 573):* on for prod's database, which now can't be deleted until it's turned off.
- [ ] **Two-factor everywhere.** Turn on 2-Step Verification on every BattlePlan account: Google, Cloudflare, GitHub, Resend, and 1Password.
- [ ] **DNSSEC.** Turn it on for `getbattleplan.app` in Cloudflare (*DNS → Settings*).
- [ ] **Stricter DMARC.** After 2 to 4 weeks of reports showing Firebase and Resend passing, change the record to `p=quarantine`, then `p=reject`.

---

## Phase 3 · Sign in with Apple (buy about a week before)

**Start about a week before this phase.** Apple usually approves an individual in a day or two, but it can take longer if Apple asks for ID.

- [ ] **Check your legal name and address** on your Apple Account at account.apple.com → *Personal Information*, and fix any nickname or old address. Apple's enrollment uses this name as the App Store seller.
- **You publish under your own name** (SPEC Q13, decided). The LLC is no longer registered, so both stores list you as an individual, with your legal name as the seller. No D-U-N-S number or company website is needed.
  - Without an LLC, you're personally liable for the apps.
  - If you form or reinstate an LLC later, both stores upgrade the account in place and keep the apps: Apple through a membership update request, and Google Play under *Developer account → About you → Change account type*. Both need the LLC's D-U-N-S number (free, 1–2 weeks).
- [ ] **Apple Developer Program** ($99/year): developer.apple.com/programs/enroll.
  - Enroll as an individual with your own Apple Account. Enter your legal name exactly as on your ID, and pay with a card in your name; otherwise Apple asks for a photo ID, which slows approval.
  - One membership covers every app on every Apple platform, including Mac apps signed for download outside the App Store.
  - Needed for Sign in with Apple now, and for TestFlight, iOS push notifications, and invite links that open the iPhone app in Phase 4.
  - [ ] Create the **Sign in with Apple key** and Services ID. I'll walk you through it. The key file downloads only once, so save it to the password manager right away.
- [ ] **Apple's private email relay.** Register `getbattleplan.app` and `send.getbattleplan.app` as email sources so email reaches people who use "Hide My Email".

---

## Phase 4 · iPhone and iPad on the App Store

- [ ] Create the **APNs key** (push). I'll walk you through it. The key file downloads only once, so save it to the password manager right away.
- [ ] **Invite our team's iPhone and iPad users to TestFlight.**
- [ ] **EU trader status** in App Store Connect. Apple asks even if you skip the EU.
  - A trader's address and phone number appear on EU store pages. Apple lets an individual show a P.O. box instead of a home address.
  - A free app with no business behind it may count as non-trader, which shows nothing. Revisit if BattlePlan ever charges (SPEC Q4).
- [ ] **Release iOS back on Xcode 27 before April 2027** (ROADMAP task 567): since 2026-12-07 it builds on GitHub's `macos-26` (Xcode 26, the iOS 26 SDK), because the `xcode-27` beta stopped taking its job, and App Store Connect refuses iOS 26 SDK builds from April 2027. In `.github/workflows/release-ios.yml`, move `runs-on` to `macos-27` once GitHub offers it (or back to `xcode-27` if it's reliable again) and set `MIN_IOS_SDK` to 27.
- [ ] **The rest of the Phase 4 checklist** in [docs/SPEC.md](docs/SPEC.md) §10: the store listing, screenshots, the age rating, and the App Review demo account.

---

## Phase 5 · Android on Google Play (done)

*Done: BattlePlan has been on Google Play since 2026-11-28 (1.4.6, then 1.4.8 on 2026-11-29), and the website and the web app's invite page link to the listing since #126 (ROADMAP task 509).*

- [x] **Check your legal name and address** on your Google payments profile at pay.google.com → *Settings*. Google Play's personal account takes your name and address from it and checks them against your ID.
- [x] **Google Play Console** ($25, one time): play.google.com/console/signup.
  - Create a **personal** account with your Gmail. Google verifies your legal name and address, which takes a few days, and you confirm you have a real Android phone (Android 10 or later) with the Play Console app. Borrow one if you need to.
  - Google Play shows your legal name, your country, and a developer email on the app's page. Use `support@getbattleplan.app` for that email, not your Gmail.
  - Personal accounts then need a **closed test with 12+ testers who stay opted in for 14 days in a row**, and Google takes up to a week to review the request for production access. Start **3–4 weeks before** you want to be on Google Play.
- [x] **Android upload key.** I'll generate it at the first Play upload. Store the keystore file and its passwords in the password manager, plus an offline backup.
- [x] **EU trader status** in the Play Console, as for Apple in Phase 4.
- [x] **The rest of the Phase 5 checklist** in [docs/SPEC.md](docs/SPEC.md) §10: the listing, the Data safety form, and the content rating.

---

## Phase 6 · Facebook sign-in and SSO

- [ ] **Meta developer account and app** at developers.facebook.com, with business verification if Meta asks. I'll walk you through the app settings and Meta's App Review.
- [ ] **Decide which single sign-on options teams want**, such as Microsoft accounts or a club's own login. SAML or OIDC sign-in needs Firebase's paid Identity Platform upgrade past its free tier, so we'll check the price first.

---

## Where keys and secrets go

**Nothing secret goes in the git repo.** Turn on two-factor sign-in for every account as you create it.

| Item | Phase | Secret? | Where it lives |
|---|---|---|---|
| Firebase app config (`firebase_options_*.dart`, `google-services.json`, `GoogleService-Info.plist`) | 0 | **No.** It only identifies the project; security comes from rules and App Check. | Committed to the repo |
| GitHub Actions deploy access | 0 | Yes | Keyless Workload Identity Federation, which I'll set up. No key file. |
| Service-account JSON key files | — | Avoid creating them | Local admin scripts use your `gcloud auth application-default login` instead |
| Web push key, reCAPTCHA site key | 1 | No (public) | App config in the repo |
| Email service API key | During development | Yes | Google Secret Manager as `RESEND_API_KEY` (dev, set 2026-10-11; prod in Phase 1), plus the Battle vault in 1Password |
| The server's Google key for address lookups (#165) | 2 | Yes | Google Secret Manager as `GEOCODING_API_KEY` (dev and prod, a key of each project's own, limited to the Geocoding API). It can be made again at Google at any time, so there's no other copy. |
| Team backups' access key and encryption key (#162) | 2 | Yes | Google Secret Manager as `BACKUPS` (dev and prod, the same encryption key in both), plus the Battle vault; an offline copy of the encryption key |
| Sign in with Apple key (`.p8`) | 3 | Yes. Downloads only once. | Entered in Firebase's Apple sign-in settings; the original in the password manager |
| APNs key (`.p8`) | 4 | Yes. **Downloads only once.** | Uploaded to Firebase (*Project settings → Cloud Messaging*); the original file in the password manager |
| App Store Connect upload credentials (automated releases) | 4 | Yes | Password manager and GitHub Actions secrets |
| Android upload keystore and passwords | 5 | Yes | Password manager, plus an offline backup |
| Play upload credentials (automated releases) | 5 | Yes | Password manager and GitHub Actions secrets |
| Meta app secret | 6 | Yes | Entered in Firebase's Facebook sign-in settings; the original in the password manager |

---

## Open questions

Every question in SPEC §12 is decided as of 2026-10-12.

---

## What I'll do once Phase 0 is done

- Create the Flutter project (iOS, Android, web) with dev and prod flavors, connected to the dev project, `battleplan-dev-ecce4`.
- Set up the emulators with seed data, so the whole app runs locally for free.
- Add starter security rules, indexes, and TTL policies, plus the GitHub Actions workflows, the import-boundary check, and `.gitignore` rules for key files. Cloud deploys of server functions switch on when dev moves to Blaze.
- Tell you when an item in a later phase becomes necessary, and walk you through the console-only steps.

## The name is BattlePlan (2026-11-27, #120)

The app, the emails, and the website write it BattlePlan now. These names live in consoles only you can change:

- [x] **App Store Connect:** *Done: 1.4.7, live since 2026-11-29, has the description and review notes in the new spelling, and 1.4.8 copies them.* The Name already read `BattlePlan by Battle Sports` (the App Store showed it on 1.4.5), so there was nothing to do for it. 1.4.6, live from 2026-11-28, had both in the old spelling, and neither could change without a new version.
- [x] **Play Console:** Main store listing → App name `BattlePlan by Battle Sports`, the description from docs/STORE-LISTING-PLAY.md, and the new `store/google-play/icon-512.png` and `feature-graphic.png`. *Sent for review 2026-11-27, 8:07 PM Central, with no AI label: the name, the description, the icon and the feature graphic. Live: Google had approved it by 8:44 PM.*
  - [x] Upload the seven phone screenshots retaken on 2026-11-28 (`store/google-play/phone/`, in the new colors and spelling) with the same listing edit. Since task 565 (2026-12-06) they're the set taken from 1.5.6; Google Play still shows the set of 2026-11-07. *2026-12-07: Claude put task 565's seven in the Main store listing, in order, in place of the live seven, with the icon and the feature graphic below, and sent them for review (below).*
  - [x] The icon and the feature graphic that are live have #119's yellow B (the feature graphic is #120's, so it already reads BattlePlan). Since #172 (2026-12-06) both show BP Tank, the new icon on royal blue: upload `store/google-play/icon-512.png` and `feature-graphic.png` once it's released (this replaces the #121 upload below). Since 2026-12-07 (ROADMAP task 564) their P has a longer stem, so it doesn't read as a D: upload these, not 1.5.5's. Later on 2026-12-07 (#174, ROADMAP task 566) both show Bubble Tank, the chat bubble as a tank, which replaces BP Tank: upload these two files as they are now, once 1.5.6 is released. *2026-12-07: Claude put both, as they are now, in a saved draft of the Main store listing, with task 565's seven phone screenshots, and the listing's Review step asked for an AI asset declaration (Don't label assets, or Label assets as created or edited using AI). At the owner's OK (2026-12-07, to "Don't label assets": "Yes that's OK"), as on 2026-11-27, Claude saved it with no AI label and sent the three changes (app icon, phone screenshots, feature graphic) for review at about 11:18 AM Central (17:18 UTC); Google restarted 676 (1.5.6)'s review to take them together.* #121, later that evening, drew both again with the coral B and the yellow basketball: upload `store/google-play/icon-512.png` and `feature-graphic.png`.
  - [x] Since #189 (2026-12-12, ROADMAP task 592) both show option 49, the chat bubble on a yellow pill of a track, which replaces option 44: upload `store/google-play/icon-512.png` and `feature-graphic.png` in the Main store listing with 1.5.12. Uploaded on 2026-12-12 (as icon-512-option49.png and feature-graphic-option49.png, which replace option 44's) and sent for review with 711 (1.5.12).
  - [ ] Paste the full description from docs/STORE-LISTING-PLAY.md again, in the same listing edit: its scheme list says True Royal since #125 (2026-11-29), where the live one says Royal & Yellow, and since 1.5.0 (2026-12-01) it has the Place box's Google Maps search and sharing a play with another team. App Store Connect's description changed with 1.4.9 and took 1.5.0's two lines with 1.5.0.
  - The short description went for review at 8:47 PM Central without "Free" and "No ads, ever.", which Play flags as price and promotion words (#124; docs/STORE-LISTING-PLAY.md has the new one).
- [x] **Google's sign-in screen:** Google Cloud console → Google Auth Platform → Branding (the OAuth consent screen) → App name `BattlePlan`, in the prod and the dev project. *Done 2026-11-27: the name reads BattlePlan in both.*
  - Google shows no app name on its sign-in screen until the branding is verified, which has never been done, so the screen still says "continue to battleplan-prod.firebaseapp.com", not BattlePlan.
- [x] **Firebase's own emails:** Firebase console → Project settings → General → Public-facing name `BattlePlan`, in both projects. Password reset and sign-in link emails use it. *Done 2026-11-27, 7:25 PM Central, in prod and dev.*

## Releasing 1.5.0 (2026-12-01)

Everything asked for on 2026-12-01 (#137 to #142, #144, #145) is in, and the app is 1.5.0. Sent to both stores that afternoon; what's left is the stores' review.

- [x] **Push `main`** and **CI**: CI run 291 on `9556525`, which deployed to dev.
- [x] **Release to prod**: run 93 on `9556525`.
- [x] **Release Android**, track `production`: run 31 on `05b5bff` built `633 (1.5.0)` (runs 29 and 30 ran GitHub's machine out of memory, fixed in `05b5bff`, ROADMAP task 527). In the Play Console it has the 1.5.0 notes from docs/STORE-LISTING-PLAY.md and was sent for review, full rollout once approved.
- [x] **iOS**: Apple approved 1.4.9 (622) while it was in review, so it's live. Release iOS run 26 on `9556525` built 632, and version 1.5.0 in App Store Connect, with the What's New and description from docs/STORE-LISTING.md, was submitted for review, released automatically once approved.
- [x] Apple approved 1.5.0 by 2026-12-04, so Release iOS runs 27 and 28 stopped at the version check; the app is 1.5.1 (ROADMAP task 534), whose What's New is in docs/STORE-LISTING.md.
- [x] Apple approved 1.5.1 (641) and put it live on 2026-12-05, so Release iOS run 30 stopped at the version check; the app is 1.5.2 (ROADMAP task 536), whose What's New is in docs/STORE-LISTING.md.
- [ ] Apple put 1.5.2 (652) live on 2026-12-05 at 18:08 UTC. The app is 1.5.4 (ROADMAP task 549; no 1.5.3, at the owner's word), with its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md. Release iOS and Release Android (track production) ran on `53ed17fd` on 2026-12-06 and built 661, which went to both stores' review.
- [x] **1.5.5** (ROADMAP task 560, owner 2026-12-06: "this release that i just pushed out needs to be version 1.5.5"): everything pushed since 661 (tasks 554 to 559), with its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md. 1.5.4 (661) was live at both stores by then. At the owner's word ("Can you push it for me from my MacBook and also get it released to iOS and Google play?", 2026-12-07), Claude pushed `62b94630` and ran Release iOS #33 and Release Android #37 (production), which built 668; Release to prod #102 had already put the server, rules and web app live from `9b773db1`, which the 1.5.5 commit changes only in its version and docs. Google Play: `668 (1.5.5)` with its notes, sent for review, full rollout, and available on Google Play by 7:51 PM Central that evening. App Store Connect: version 1.5.5 with its What's New and build 668, submitted for review, released automatically once approved. The web app says 1.5.4 until the next Release to prod.
- [x] **1.5.6** (ROADMAP task 563, owner 2026-12-07: "these updates can go in the next release, 1.5.6"): everything after 668 (1.5.5, `62b94630`), so far 😂 👍 👎 🔥 always first in the emoji panel's Recent (task 562) and the new icon, Bubble Tank (task 566, #174, in place of BP Tank and its clearer P, task 564) and the web app's hashed font names (task 561, web only), with its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md. Its screenshots are retaken (task 565): with 1.5.6, upload `store/app-store/iphone-6.9/`, `iphone-6.3/` and `ipad-13/` to App Store Connect's 1.5.6 version (it copies 1.5.5's old ones) and `store/google-play/phone/` to Play's main store listing. The owner held it back at first (2026-12-07: "i dont want to release 1.5.6 to stores yet."), then pushed `5c287642` and ran Release to prod #104 (success) and Release Android #39 (production) on it, which built `676 (1.5.6)`. Google Play: at the owner's word (2026-12-07: "Release android workflow just completed. Please get 1.5.6 released to the google play store. Use my MacBook"), Claude named the draft `676 (1.5.6)`, pasted its notes from docs/STORE-LISTING-PLAY.md, and sent it for review at about 11:11 AM Central (17:11 UTC), full rollout once approved; its review step showed no devices dropped. The listing's new icon, feature graphic and phone screenshots went for review with no AI label at the owner's OK, at about 11:18 AM Central (17:18 UTC), which restarted 676's review so both are reviewed together ("The name is BattlePlan" above). iOS isn't done: Release iOS on `5c287642` failed twice (16:44 and 17:17 UTC), both times because GitHub's `xcode-27` machine never took the build job, which was cancelled after 15 minutes; since ROADMAP task 567 the job builds on `macos-26`, and Release iOS on `461f9faa` built 679 there and uploaded it that evening. By 20:30 UTC Apple had approved 1.5.5 (Ready for Distribution), and App Store Connect had version 1.5.6 in Prepare for Submission with its What's New, the emoji written out as words, since App Store Connect refuses emoji (docs/STORE-LISTING.md). Left for iOS, unless it's done in App Store Connect already: attaching build 679, the retaken App Store screenshots (above), and Submit for Review, at the owner's word. Done: by 2026-12-08 Apple had 1.5.6 (679) Ready for Distribution, with the retaken screenshots (their checksums match `store/app-store/`), and Google Play had published 676 on 2026-12-07.
- [x] **1.5.7** (ROADMAP task 569, owner 2026-12-07: "make this part of 1.5.7, which is the next release."): everything after 1.5.6 (676 on Google Play from `5c287642`, 679 on iOS from `461f9faa`), so far waiving part of a share and the dues' date tags (task 568, #175), and the Super Admin Panel's Dues tags (task 570, #176; super admins only, so not in the stores' notes), with its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md (add anything else that lands before it's built). Release to prod, Release iOS and Release Android (track production) from the commit to release, when the owner says so. Run Release to prod first, or with them: until its rules are live, Waive part in a 1.5.7 app is refused, and until its `saveDue` is live, editing a due would undo what was waived (task 568). Until its `saveDueTags` op is live, Save on Dues tags is refused ("That didn't work. Check what you entered and try again.") and the tags stay as they ship (task 570). 1.5.6 has to be out of review at each store before 1.5.7 can go to it. On 2026-12-08 the owner pushed `18cc28ab` and ran Release to prod, Release iOS and Release Android (production) on it, which built 683; 1.5.6 was live at both stores. At his word (2026-12-08: "please release 1.5.7 to google play store and the apple app store using this macbook.", then "Yes, submit 1.5.7 to both stores"), Claude made version 1.5.7 in App Store Connect with its What's New and build 683 and submitted it for review at about 10:40 AM Central (16:40 UTC), released automatically once approved, and named the Play draft `683 (1.5.7)`, pasted its notes and sent it for review then too, full rollout in the US and Canada once approved, no devices dropped. What's left is the stores' review; after Apple approves it, the next version is 1.5.8. Apple approved it by 04:35 UTC on 2026-12-09 (READY_FOR_SALE), so Release iOS on `56c02617` stopped at the version check; the app is 1.5.8 (below).
- [x] **1.5.8** (ROADMAP task 574): everything after 683 (1.5.7, `18cc28ab`): ranked choice polls (task 572, #178), super admins seeing who voted on anonymous polls (task 571, #177; super admins only, so not in the stores' notes) and #5's security work (task 573, no app change), with its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md. Release to prod already ran on `56c02617` (2026-12-09, 04:14 UTC), so the rules, the two poll indexes and the web app with ranked polls are live, and phones on 1.5.7 and before can't vote in a ranked poll until they have 1.5.8. Left: push the 1.5.8 commit, let CI pass, then Release iOS and Release Android (track production) on it, so both stores get the same build. Release Android on `56c02617` (started 04:35 UTC) builds 687 as 1.5.7; if it left a production draft, the 1.5.8 upload takes its place. Then, at the owner's word, version 1.5.8 in App Store Connect with its What's New and the new build, and the Play draft named `<build> (1.5.8)` with its notes, each sent for review once 1.5.7 is out of that store's review. After Apple approves 1.5.8, the next version is 1.5.9. Done: the owner pushed `bd5883b6` and ran Release iOS and Release Android (production) on it, which built 688 (Release Android's 688 took the place of 687's draft); 1.5.7 was live at both stores. At his word (2026-12-08: "release android and release ios both finished. please get 1.4.8 released to the apple app store and google play store. you can use the browser on this macbook.", 1.4.8 meaning the 1.5.8 builds just finished), Claude made version 1.5.8 in App Store Connect with its What's New (checked by SHA-256; the description and promotional text carried over and match) and build 688 and submitted it for review at about 11:50 PM Central (05:50 UTC on 2026-12-09), released automatically once approved, and named the Play draft `688 (1.5.8)`, pasted its notes (checked by SHA-256) and sent it for review then too, full rollout in the US and Canada once approved, no devices dropped. What's left is the stores' review.
- [x] **1.5.9** (ROADMAP task 578; the owner, 2026-12-09: "Putting the full names back into the chat is a big deal so i would like to get that as part of 1.5.9 then push it to prod and release it to ios and google play stores. if 1.5.8 is still waiting for review it can be cancelled if thats what it takes to get 1.5.9 submitted for review."): everything after 688 (1.5.8, `bd5883b6`): Notify team when editing an event (task 575, #179), no reminder that was already due when its event was saved (task 576, #180, server only) and full names in chat (task 577, #181), with its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md. Push, let CI pass, then Release to prod first or together with Release iOS and Release Android (track production) on the 1.5.9 commit: until its rules are live, a 1.5.9 phone's quiet edit (Notify team unchecked) is refused. Google Play has 688 (1.5.8) live, so its 1.5.9 draft goes for review as is. Apple had 1.5.8 waiting for review: if it still is when 1.5.9's build is ready, take it out of review and make that version 1.5.9 with the new build and What's New (with 1.5.8's ranked choice line first), then submit; if Apple approved it first, make a new version 1.5.9. After Apple approves 1.5.9, the next version is 1.5.10. Done 2026-12-09: Claude pushed `25ea347c` and `cc9a38e3` and ran Release to prod, Release iOS and Release Android (production) on `cc9a38e3`, all passing, which built 693. Google Play: `693 (1.5.9)` with its notes (checked by SHA-256) sent for review at 21:15 UTC, full rollout, no devices dropped. App Store: 1.5.8 had moved into review, so it was left to finish (live at about 21:30 UTC); version 1.5.9 with its What's New (checked by SHA-256; the description and promotional text carried over and match) and build 693 submitted for review at 21:35 UTC, released automatically once approved. What's left is the stores' review.
- [ ] **1.5.10** (ROADMAP task 582): everything after 693 (1.5.9, `cc9a38e3`): the team ledger with treasurers (task 579, #182), Unpaid in the dues totals (task 580), and Dues Admins with the unpaid total on the Ledger (task 581), with its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md. Apple approved 1.5.9, so Release iOS on `62ef6df2` stopped at the version check (2026-12-11). Release to prod already ran on `62ef6df2`, so the rules, indexes, Functions and web app for these are live. Left: push the 1.5.10 commit, let CI pass, then Release iOS and Release Android (track production) on it, so both stores get the same build; Release Android's 697 (built as 1.5.9 on `62ef6df2`) is replaced by the 1.5.10 upload. Then, at the owner's word, version 1.5.10 in App Store Connect with its What's New and the new build, and the Play draft named `<build> (1.5.10)` with its notes, each sent for review. After Apple approves 1.5.10, the next version is 1.5.11.
- [ ] **1.5.11** (ROADMAP task 588; the owner, 2026-12-11, of dev still saying 1.5.10: "id like to bump it up to 1.5.11"): everything after 698 (1.5.10, `0b072df9`), so far Dues and the Ledger turned on or off in Admin settings (task 583, TEAM-17), the Scrimmage event type (task 584, #183), a long event title stepping down in size (task 585, #184), a website on events, with the reminders and a team's assignments at the bottom of the event's page (task 586, #185), the Update button on the screen an app too old to run shows (task 587, #186), and no address on the schedule's cards, so no "Google Maps" line either (tasks 590 and 591, #188), with its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md (add anything else that lands before it's built). The number was raised while 1.5.10 was still in Apple's review: dev and the web app say 1.5.11 from the next deploy, and the 1.5.10 builds already at the stores aren't touched. Pushed with task 591 (2026-12-11, at the owner's word). Left: let CI pass, then, when the owner says so, Release to prod first or together with Release iOS and Release Android (track production) on the commit to release. Until its rules are live, a scrimmage or an event with a website saved from a 1.5.11 phone is refused (tasks 584 and 586). 1.5.10 has to be out of review at each store before 1.5.11 can go to it. After Apple approves 1.5.11, the next version is 1.5.12.
- [x] **1.5.12** (the owner, 2026-12-12, of icon 49: "make #49 the updated icon. this will go into 1.5.12"): the new app icon, option 49 (ROADMAP task 592, #189), applied after 1.5.11's builds so they keep option 44; and past event reminders hiding themselves, with admins hiding and unhiding messages (ROADMAP task 593, #190, CHAT-22). When 1.5.12 is made, its What's New in docs/STORE-LISTING.md and Play notes in docs/STORE-LISTING-PLAY.md get the lines "• A new app icon: a chat bubble as a tank on a yellow track" and "• Chat tidy-up tools", and the Play icon and feature graphic go up with it (above). Release to prod should go out first or with it: until #190's rules and Functions are live, the Hide past event reminders switch is refused and Hide from members fails with "Couldn't change that message". The website shows it from the next Release to prod. Made 2026-12-12 (ROADMAP task 594, at the owner's word: "get 10.5.12 out to the ios and google play app stores"): pubspec is 1.5.12+1, with both lines in What's New and the Play notes, after Apple put 1.5.11 (708) live; Release to prod ran on `84b1dcc3`, the commit before the bump, so the web app says 1.5.11 until the next one. Release iOS and Release Android (production) on `06dfa605` built 711, and on 2026-12-12 at about 21:05 UTC both went for review: App Store Connect 1.5.12 (711) Waiting for Review, released automatically once approved; Google Play `711 (1.5.12)`, full rollout, 0 devices dropped. The Play icon and feature graphic (option 49) went with it: at the owner's "Yes pick "Dont label assets"" (2026-12-12) the listing's AI asset declaration says Don't label assets, and its two changes were sent at about 21:10 UTC, restarting 711's minutes-old review so all three are reviewed together. Live at both stores: Google Play published 711 (1.5.12), with the icon and feature graphic, on 2026-12-12 at 3:41 PM Central (21:41 UTC), and Apple approved 1.5.12 (711) on 2026-12-13 at 10:51 AM Central (16:51 UTC) and released it automatically.
- [ ] **1.5.13** (ROADMAP task 601; the owner, 2026-12-13: "1.5.12 was approved. I've run workflows for 1.5.13 Please get 1.5.13 published to ios and google app stores."): everything after 711 (1.5.12, `06dfa605`): the Website color scheme setting in Platform settings (ROADMAP task 596, #192), which is for super admins only, so not in the stores' notes. The website, the `siteScheme` function and the web app's panel go out with the next Release to prod; until then the website stays Army green, and the phones' panel has the setting from 1.5.13. Also the minimum app version page in Platform settings (ROADMAP task 597, #193, ADMIN-13), super admins only too, which goes out the same way: the web app's panel and the Functions with the next Release to prod, the phones' panel from 1.5.13. And the first change in it that everyone sees: Sky Blue's answer row, the strip under each schedule card, is a pale blue where it was tan (ROADMAP task 598, #194). For the stores' notes when 1.5.13 is written up: "Sky Blue: the Going, Maybe, and Can't go buttons sit on pale blue now, not tan". The web app and the website's two Sky Blue pictures go out with the next Release to prod. And the chat's event cards are shorter, with CANCELED across a canceled one (ROADMAP task 600, #196): no address or "Google Maps" and no count of who's going on the card, which the event's page has. For the stores' notes: "Event cards in chat are shorter, and a canceled event says CANCELED across its card". The web app gets it with the next Release to prod. Made 2026-12-13 (ROADMAP task 601, at the owner's word above): pubspec is 1.5.13+1, a patch bump, with both lines in What's New (docs/STORE-LISTING.md) and the Play notes (docs/STORE-LISTING-PLAY.md, 166 characters). The Release iOS and Release Android runs the owner started on `2344f240` (2026-12-13, 06:49 UTC) built 1.5.12 as build 721, since nothing was bumped yet, so neither is 1.5.13. Release to prod ran on `2344f240` too (05:47 UTC), so the server, the website and the web app already have everything above; the web app says 1.5.12 until the next Release to prod. Done 2026-12-13: CI passed on `12c2657d`, and Claude ran Release to prod, Release iOS and Release Android (production) on it at 08:02 UTC, all passing, which built 722; the web app says 1.5.13 since Release to prod finished (08:21 UTC). Google Play: the draft renamed `722 (1.5.13)`, with the notes from docs/STORE-LISTING-PLAY.md, full rollout, 0 devices dropped, sent for review at 2:31 AM Central (08:31 UTC) and published at 3:09 AM Central (09:09 UTC). App Store Connect: once Apple had approved 1.5.12 (above), version 1.5.13 with its What's New from docs/STORE-LISTING.md and build 722, released automatically once approved, to all users at once, submitted for review at 11:29 AM Central (17:29 UTC), at the owner's word (2026-12-13: "Im logged into app store connect now. Can you please get 1.5.13 published to the apple app store?"): Waiting for Review. Build 721 (1.5.12, from `2344f240`) went nowhere: its TestFlight build was left unused, and its Play draft was replaced by 722. After Apple approves 1.5.13, the next version is 1.5.14. Apple approved 1.5.13 by 2026-12-19, when Release iOS on `6112323c` found it no longer takes 1.5.13 builds; 1.5.14 is made (below).
- [ ] **1.5.14** (ROADMAP task 606; the owner, 2026-12-19, after Release iOS on `6112323c` stopped at its version check because Apple had approved 1.5.13: "release iOS workflow failed."): everything after 722 (1.5.13, `12c2657d`), so far coaches hearing when a player can't go (ROADMAP task 602, #197). The server's part (the alert itself, the rules for the team's choice and the new switch) goes out with the next **Release to prod**, and from then every team's coaches and admins get the alerts on whatever app version they have, at 24 hours. Admin settings' **Can't go alerts** and Notification settings' **Players who can't go** come to the web app with that same release and to phones with 1.5.14. For the stores' notes when 1.5.14 is written up: "Coaches and admins get a notification when a player can't go close to an event, with a team setting for how close". And the smallest text is bigger (ROADMAP task 603, #132): nothing under 12 point, and the date pennants, answer stamps and starbursts follow the phone's text size up to 1.3 times. App only, so the web app has it with the next Release to prod and phones with 1.5.14. For the stores' notes: "Small labels are bigger, and the date flags and stickers on events grow with your phone's text size". And admins see who's seen an announcement or a pinned message (ROADMAP task 604, #50): "Seen by 14 of 18" under it, the people who haven't, and Remind them, once for each message. The server's part (the reminder) goes out with the next **Release to prod**; the line and its sheet come to the web app with that release and to phones with 1.5.14, and nothing shows on older apps. For the stores' notes: "Admins can see who's seen an announcement or a pinned message, and remind the people who haven't". And super admins are told in the app when an email fails (ROADMAP task 605, #39): a notification on Teams' bell under "BattlePlan admin", the Super Admin Panel's **Email problems** page, and the Dashboard's **Email problems (7 days)**. The server's part (keeping each failure for 90 days and sending the notification, at most 5 an hour and then one for the rest) goes out with the next **Release to prod**, which also sets the 90-day cleanup (a TTL in `firestore.indexes.json`, set by the deploy; nothing to do in the Firebase console). From then every super admin gets the notification on whatever app version they have; the page comes to the web app with that release and to phones with 1.5.14, and an older app that taps the notification says "Page not found". It's for super admins only, so there's nothing for the stores' notes. Made 2026-12-19 (ROADMAP task 606, at the owner's word above): pubspec is 1.5.14+1, a patch bump, with the three lines for #197, #132 and #50 in What's New (docs/STORE-LISTING.md) and the Play notes (docs/STORE-LISTING-PLAY.md, 316 characters). Release iOS on `6112323c` stopped at its version check, since Apple had approved 1.5.13 and takes no more 1.5.13 builds. Left: push the 1.5.14 commit, let CI pass, then Release iOS again, and Release Android (production) and Release to prod so both stores and the web app get the same build.
- [x] **Let the server change the minimum app versions** (#193, ROADMAP task 597). The Minimum version page publishes to Firebase Remote Config through the functions' account, which needed one more role there: **Firebase Remote Config Admin** (`roles/cloudconfig.admin`). *Done 2026-12-12:* at the owner's word ("yes, please grant the firebase remote config admin role"), Claude granted that one role to `functions-runtime@battleplan-dev-ecce4.iam.gserviceaccount.com` and `functions-runtime@battleplan-prod.iam.gserviceaccount.com` from the Mac, and read each project's policy back to see it there. `tools/setup_functions_service_account.sh` grants the same role, so a project set up again from the script has it. Still to see, once the code is pushed and dev has deployed: the page on the dev site showing a drop-down each for iOS, Android and the Web (No minimum in dev; 1.5.9 for all three in prod after the next Release to prod), not the message that the server isn't allowed. Before raising a minimum in prod, check that version is out in that store: the page lists a version as soon as anyone has opened it, testers included.
- [x] **Approximate location's purpose in Google Play's Data safety** (Find places near me, ROADMAP task 550, #164): at the owner's word (2026-12-07, "yes, please add app functionality there."), Claude added **App functionality** beside Analytics for Approximate location (collected, not shared, not ephemeral, required, as before) and sent the change for review on 2026-12-07. App Store Connect's App Privacy already listed Coarse Location as used for App Functionality.
- [ ] **Check App Store Connect's App Privacy purposes against docs/STORE-PRIVACY.md**: on 2026-12-07 the App Privacy page said "Used for App Functionality" for all 16 data types, including ones the table lists for Analytics (Product Interaction; Coarse Location as Analytics and App Functionality). Open each one's Edit, without saving, to see whether Analytics is really missing; if it is, add it and Publish (needs the owner's OK and his App Store Connect sign-in).
- [x] **The next Android release for every device** (ROADMAP task 554, #168): Google Play warned that production release 661 (1.5.4) no longer supports 8 devices without location hardware (2 phones, 6 tablets), which #164's location permission made it require. 661 went to review that way; the manifest now says location is optional, so the next Android release (1.5.5) installs on them again. When its draft is sent, check that Play's review step no longer warns about devices it drops. Done with 668 (1.5.5): its review step showed 0 devices no longer supported and 8 newly supported (2 phones, 6 tablets).
- [x] **Address lookups at Google** (a pinned place's address, ROADMAP task 551, #165): the owner said OK (2026-12-06), "a max of 340 searches a day in prod", then "do number 1 route lookups through the server". Set up by Claude with gcloud, the same in `battleplan-dev-ecce4` and `battleplan-prod`: the Geocoding API turned on; a key named "Place address lookups (server)" limited to it, stored in Secret Manager as `GEOCODING_API_KEY` and nowhere else; the Geocoding API's own cap at 30 a day in dev and 322 in prod (its v4 methods at 0); and Place Details (`GetPlaceRequest`) left at 0, since no key in the app should reach it. 322 and not 340 because 322 a day can't pass Google's 10,000 free a month; to raise it, change `placeLookupsPerDayProd` in `shared/constants.json` and the cap at Google Cloud → APIs & Services → Geocoding API → Quotas, both.
