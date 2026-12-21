# Store privacy answers

The answers for the App Store's App Privacy section and Google Play's Data safety form, written once so both match the [Privacy Policy](../website/privacy.html) and the iPhone app's privacy manifest (`ios/Runner/PrivacyInfo.xcprivacy`). SPEC LEGAL-4; store checklist 1.15, then 3.4 and 4.4.

If the app starts collecting something new, change the Privacy Policy, the privacy manifest, and this page together, then both stores' answers.

## What BattlePlan collects

| Data | Where it comes from | Why | Required? |
|---|---|---|---|
| Name | Sign-in and setup; admins who add someone | Shown to the person's teams | Yes |
| Email address | Sign-in; admins and members who invite or add someone; an admin's or coach's Apple Cash email in How to pay (DUES-3) | Sign-in, setup links, invites, security notices; showing the team how to pay; shown to their teams' admins and coaches on the person's card (TEAM-3, task 621; App functionality, already declared) | Yes |
| Phone number | A person who keeps one on their profile, seen by their teams' admins and coaches (TEAM-3, task 622), or shares one with a team, seen by that team (TEAM-10, #157); players' emergency contacts (PLAYER-12); an admin's or coach's Apple Cash phone number in How to pay (DUES-3) | Shown to that team, or to the player's admins and linked people | No |
| Photos | Chat photos, profile photos, team logos and backgrounds | Shown to the team | No |
| Files and documents | Team documents | Shown to the team | No |
| Messages | Team chat | Shown to the team | No |
| Dues | Team admins add a due (what it's for, the amount, an optional date and note) and record what each player or member paid, all at once or a part at a time (each payment's amount, the day it was paid, who recorded it, and an optional short note), or waive a share or the rest of it, with the date a share was paid in full; they and the team's coaches share how to pay (a Venmo username, a Cash App $cashtag, an Apple Cash phone or email, a note) (DUES-1 to DUES-5) | Tracking who owes and who paid team fees, seen only by admins, the Dues Admins the owner adds, and each share's own people; How to pay is seen by the team. BattlePlan takes no payments | No |
| Ledger | A team's owner, and the treasurers the owner lets write in it, record the team's own money in and out: the amount, the day, what it was for, a category, who paid or was paid (a name they type), how, a note, up to 5 receipt photos (their location taken out) or PDFs, and who added, edited, or removed each entry; a dues payment added to it carries the due's title, the name on the share, and the payment (LEDGER-1 to LEDGER-6, #182) | The team's own books, seen only by its owner and treasurers. BattlePlan takes no payments | No |
| Other content | Polls and votes, events, RSVPs and their notes, players' records (name, jersey number, walk-up song, and the optional details), reports | The team's schedule, roster, and moderation | No |
| User ID | The account | Running the app; analytics and crash reports carry it | Yes |
| Device IDs | A notification token per phone or browser; Analytics' app instance ID (never the advertising ID) | Notifications; analytics | Yes |
| App interactions | Google Analytics for Firebase: app opens and screens | Understanding which features are used | Yes |
| Approximate location | Analytics infers the country from the IP address. Find places near me, in an event's place search (#164): the device's approximate location, asked for on that tap, rounded to two decimal places (about half a mile), sent to Google with the search, never saved | Analytics; finding places near the person | Analytics' yes; the search's only if they allow it |
| Crash logs and diagnostics | Firebase Crashlytics on phones; sampled error reports from the web app | Fixing bugs | Yes |

Not collected: health information (medical notes were removed on 2026-10-20), precise location, contacts (the system calendar sheet reads them, not BattlePlan), browsing or search history, purchases, payment details (no card, bank, or payment account numbers: BattlePlan takes no payments, and a due's amount and the payments admins record against it, with their amounts and dates, are the only financial information), the advertising ID, and audio. Nothing is used for tracking or advertising, and nothing is sold.

**Place search** (#145, 2026-12-01; #164, 2026-12-05). What's typed in an event's Find on Google Maps, and a street address typed in its Address box, goes from the app to Google's place search (Google Maps Platform), with the device's internet address, as any request has, which Google uses to put nearby places first. BattlePlan keeps only the Google place ID of a place someone picks, on the event, and a street address they pick while typing it. Google processes it as a service provider, as with Firebase; the Privacy Policy names it among the companies that help run BattlePlan (effective December 1, 2026).

**A pinned place's address** (#165, from 1.5.4). An event pinned to a place on Google Maps with no address typed shows the address Google has for it: every member's app asks BattlePlan's server for it the first time it shows such an event after opening, and keeps it in memory until the app closes; the server asks Google (the Geocoding API) with the place's ID alone. Google gets the place's ID from the server and nothing about the person or their device, and BattlePlan saves nothing of the answer, since Google's terms let an app keep a place's ID and not its address; the server keeps only a count of the day's lookups, for everyone and for each person, which expires in two days. No store answer changes: a place's ID isn't data about a person, and nothing new is collected. The Privacy Policy says so under the companies that help run BattlePlan.

**Find places near me** (#164, from 1.5.4). The search can go near the device: tapping Find places near me asks the phone's or the browser's own question for location (iPhone: While Using the App, approximate by default; Android: approximate only, `ACCESS_COARSE_LOCATION`), and from then on a search carries the device's location rounded to two decimal places. It's held in memory while the app is open and never saved, by BattlePlan or on the event. That's approximate location used for the app's own work, so the coarse location line in each store gains **App Functionality** beside Analytics (the tables below, the privacy manifest, and the steps at the foot of this page), and the Privacy Policy says so under What we collect (effective December 5, 2026). Precise location is still not collected.

**Which app each person opens** (#169, the web app with the next Release to prod, the phones from the release after 1.5.4). Each time the app opens or comes back, at most once a day and always right after a sign-in, it saves on the person's profile which app it is (iPhone or iPad, Android, or web), its version and build, and when, under a one-way hash of the install's ID, up to 10 phones, tablets and browsers. Only the Super Admin Panel reads it (the users list's App column, a person's Apps, the Dashboard's Versions in use). No store answer changes: the app version is already declared under Diagnostics (Apple's Other Diagnostic Data, Play's Diagnostics), the account under User ID, and nothing new about the device is collected. The Privacy Policy says so under What we collect, Devices (effective December 6, 2026).

## App Store: App Privacy

- **Do you or your third-party partners collect data from this app?** Yes.
- **Tracking:** no data is used to track. BattlePlan never asks for App Tracking Transparency.
- **Linked to the user:** everything below. Analytics and Crashlytics carry the account's user ID.

| App Store data type | Collected | Linked | Purposes |
|---|---|---|---|
| Contact Info: Name | Yes | Yes | App Functionality |
| Contact Info: Email Address | Yes | Yes | App Functionality |
| Contact Info: Phone Number | Yes | Yes | App Functionality |
| Financial Info: Other Financial Info | Yes | Yes | App Functionality |
| User Content: Photos or Videos | Yes | Yes | App Functionality |
| User Content: Other User Content | Yes | Yes | App Functionality |
| Identifiers: User ID | Yes | Yes | App Functionality, Analytics |
| Identifiers: Device ID | Yes | Yes | App Functionality, Analytics |
| Usage Data: Product Interaction | Yes | Yes | Analytics |
| Location: Coarse Location | Yes | Yes | Analytics, App Functionality |
| Diagnostics: Crash Data | Yes | Yes | App Functionality |
| Diagnostics: Other Diagnostic Data | Yes | Yes | App Functionality |

Everything else: not collected. These match the manifest's `NSPrivacyCollectedDataTypes` one for one.

## Google Play: Data safety

- **Does your app collect or share any of the required user data types?** Yes.
- **Is all of the user data collected by your app encrypted in transit?** Yes (HTTPS only).
- **Do you provide a way for users to request that their data is deleted?** Yes: in the app (Settings → Delete account) and at `https://getbattleplan.app/delete-account`.
- **Shared with third parties:** none. Google (Firebase), Apple, Resend, and Amazon Web Services (encrypted team backups in Amazon S3, #162) process data for BattlePlan as service providers, which Play doesn't count as sharing. Nothing in the forms changes for the backups: they hold the same data, encrypted, for 7 days.
- **Processed ephemerally:** no.

| Play category: type | Collected | Optional? | Purposes |
|---|---|---|---|
| Personal info: Name | Yes | Required | App functionality, Account management |
| Personal info: Email address | Yes | Required | App functionality, Account management, Developer communications |
| Personal info: User IDs | Yes | Required | App functionality, Analytics, Account management |
| Personal info: Phone number | Yes | Optional | App functionality |
| Financial info: Other financial info | Yes | Optional | App functionality |
| Photos and videos: Photos | Yes | Optional | App functionality |
| Files and docs: Files and docs | Yes | Optional | App functionality |
| Messages: Other in-app messages | Yes | Optional | App functionality |
| App activity: App interactions | Yes | Required | Analytics |
| App activity: Other user-generated content | Yes | Optional | App functionality |
| Location: Approximate location | Yes | Required | Analytics, App functionality |
| App info and performance: Crash logs | Yes | Required | App functionality, Analytics |
| App info and performance: Diagnostics | Yes | Required | App functionality, Analytics |
| Device or other IDs | Yes | Required | App functionality, Analytics |

"Developer communications" is the security notices, setup links, and invites; there are no marketing emails.

## Dues: what to change in the consoles

Dues (2026-11-06, the web app now; iOS from 1.2, ROADMAP task 352) record what each player or member owes and what they paid, since 2026-11-07 a part at a time (the amount and day of each payment an admin records, who recorded it, and a short note; task 361): Apple's "Other Financial Info" (which covers debts) and Play's "Other financial info", unchanged by partial payments. The ways to pay come under Contact Info (an Apple Cash phone or email) and Other User Content (usernames and the note), which are already declared, and Other Financial Info covers them too. They're usernames the team chooses to show, not card, bank, or account numbers, so Apple's Payment Info and Play's User payment info stay unchecked, as do Purchase History and Play's Purchase history: nobody buys anything in or through the app, and a share marked paid is a debt settled outside it, which Other Financial Info covers ([store payment rules](STORE-CHECKLIST.md#store-payment-rules)). The manifest has the new type. Change the consoles by hand, before or with 1.2's submission:

- **App Store Connect → the app → App Privacy → Edit:** check **Financial Info → Other Financial Info**, then answer: collected for **App Functionality** only; **linked to the user's identity: Yes**; **used for tracking: No**. Leave every other answer as it is, then **Publish**.
- **Play Console → App content → Data safety** (when the Android app is set up, task 213): under **Financial info**, check **Other financial info**: collected, not shared, not processed ephemerally, **optional** (users can choose), for **App functionality**.

## Ledger: nothing to change in the consoles

The ledger (#182, phones from 1.5.10, the web app with the Release to prod before it) records a team's own money in and out with receipts. That's Apple's Other Financial Info and Play's Other financial info, which Dues already declared for App Functionality, optional; receipts are photos and files, under Photos (or User Content: Photos or Videos) and Files and docs, already declared too. No card, bank, or account numbers are asked for, and nothing is bought or paid through the app, so Payment Info and Purchase History stay unchecked. The manifest needs no new type. The Privacy Policy has the ledger in what it records, who sees it, and how long it's kept. Dues Admins (DUES-6, the same release) are a record of who the owner lets run the dues; they add no data type, and the Privacy Policy says they see dues as admins do.

## Find places near me: what to change in the consoles

With the release that has it (1.5.4, #164), before it's sent for review. Done: App Store Connect listed Coarse Location for App Functionality by 2026-12-07, and Google Play's Data safety got App functionality on 2026-12-07 (sent for review that day):

- **App Store Connect → the app → App Privacy → Edit → Location → Coarse Location:** add **App Functionality** to its purposes, beside Analytics. Linked to the user: Yes, tracking: No, as now. Then **Publish**.
- **Play Console → App content → Data safety → Location → Approximate location:** add **App functionality** to why it's collected, beside Analytics. Collected, not shared, not processed ephemerally, as now. The new `ACCESS_COARSE_LOCATION` permission needs no declaration of its own (only background location does).

## Elsewhere in the consoles

- **Privacy Policy URL:** `https://getbattleplan.app/privacy`. **Account deletion URL** (Play): `https://getbattleplan.app/delete-account`.
- **Play target audience:** adults, 18 and over. Accounts are for adults (SAFE-6); youth players never sign in.
- **Play Health apps declaration:** BattlePlan isn't a health app and collects no health data.
- **App Store age rating:** say yes to people chatting and sharing content, which comes with Report, Block, and the language filter (SAFE-1, SAFE-2, SAFE-7).
