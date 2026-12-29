# Google Play listing

What to paste into the Play Console for the Android app (roadmap task 213, store checklist 1.16, 4.4, and 4.6). The App Store version is [STORE-LISTING.md](STORE-LISTING.md); the privacy answers both stores use are in [STORE-PRIVACY.md](STORE-PRIVACY.md).

Keep it true to the app: change this page when a feature it names changes. Don't name other apps anywhere in the listing, don't mention the iPhone or the App Store, and aim it at coaches and parents, never at kids (store checklist 5.5, 5.6).

## Create app

| Field | Value |
|---|---|
| App name (30 characters) | `BattlePlan by Battle Sports` (27 characters; the owner's settled store name, #120). The Main store listing with this name is live: Google approved it on 2026-11-27 (TODO.md). Under the icon the app is `BattlePlan` |
| Package name | `app.getbattleplan` (set by the first App Bundle) |
| Default language | English (United States), en-US |
| App or game | App |
| Free or paid | Free |
| Countries | United States and Canada, as on the App Store. The Android app leaves out Buy Jared a coffee (it's only on the web), so there's nothing to pay for and no Play billing question. Dues' **Open** buttons open the team's Venmo or Cash App page, for payments between members for real-world things (uniforms, team fees), not purchases from us or in the app. Play's Payments policy keeps those out of Play billing (section 3), so they're allowed in every country and Play takes no fee (store checklist 5.9 and Store payment rules) |

## Main store listing

**Short description** (80 characters at most; this one is 72. Google Play allows no price or promotion words here, and the Play Console flagged two in the one before, "Free team chat, schedule, and RSVPs for sports teams. No ads, ever.": "Free" and "No ads, ever." So this one has neither (#124; sent for review 2026-11-27, 8:47 PM Central). Free and no ads stay in the full description, where they're allowed):

```
Team chat, schedule, RSVPs, and a play whiteboard for every sports team.
```

**Full description** (4,000 characters at most; this one is about 2,400; since 1.5.0 (2026-12-01) its Schedule section says places are found on Google Maps and its Plays line says a play can go to another team's coach; the scheme list says True Royal since #125, 2026-11-29 (Royal & Yellow from #117, 2026-11-27, which the Play Console's copy still says until it's pasted again, TODO.md) and the app's name is written BattlePlan since #120. The Play Console still had its text of 2026-11-07, from before Boot Camp Mix ("Five color schemes: Army green, Light, Dark, Navy, and Light blue"); this text replaced it on 2026-11-27, when Google approved the listing sent that evening with the name, the icon and the feature graphic (TODO.md). The phone screenshots, retaken in Black's Noir look on 2026-12-06 (task 565), go up with 1.5.6):

```
BattlePlan is team chat and scheduling for sports teams, free for every team and with no ads. Coaches, players, and parents get the whole team in one app: the chat, the schedule, who's coming, and the team's files.

TEAM CHAT
• Photos, reactions, replies, @mentions, and pinned messages
• Every photo shared in the chat, in one place
• Announcements from coaches that everyone sees
• Direct messages with anyone you share a team with

SCHEDULE AND RSVPS
• Games, practices, and events with opponents, places, and reminders
• Find a place on Google Maps for exact directions, and places you've used come back in a tap
• Going, Maybe, or Can't go in one tap, for yourself or for each of your players, right from the schedule
• Assignments like snacks, drinks, and scorekeeper that families volunteer for
• Coaches see how many players are coming
• Coaches can email everyone who hasn't answered, and they can answer right from the email
• A private calendar link keeps your calendar app in sync

PLAYERS AND PARENTS
• Adult players answer for themselves
• Parents and guardians answer for their kids, who don't need accounts
• Coaches can keep each player's date of birth, emergency contacts, and notes, seen only by coaches and the player's own people

MORE FOR COACHES
• Polls for quick decisions
• Documents: lineups, rules, waivers, and links
• Plays: a whiteboard with real baseball, basketball, soccer, football, and volleyball fields and courts. Drag players and the ball, draw routes, play the steps back, and save the plays worth keeping, then post them to the chat, save or share them as animated GIFs, or share a play with another team's coach
• Dues: track who owes and who's paid for uniforms and fees, and show the team how to pay. Payments go person to person, outside the app
• Bring your team's messages, photos, files, and schedule over from the app or calendar you use now

MAKE IT YOURS
• Twelve color schemes, from Black and Army green to Sky Blue, Navy Steel, True Royal, and Sugar Rush
• Pick the scheme you see for each team, and a default
• Pick your icon: a photo, or your initials on a color
• Coaches pick the chat's message color and background

SAFE AND PRIVATE
• Teams are invite-only, by link, QR code, or code
• Report and block anyone, and a language filter on every team
• Accounts are for adults 18 and older
• No ads, and we never sell your data

Sign in with Google or Apple.
```

Check the counts after any edit: the short description must stay at 80 characters or fewer, the full description at 4,000 or fewer.

**Graphics** (`store/google-play/`):

| Asset | File | Size |
|---|---|---|
| App icon | `store/google-play/icon-512.png` (from `assets/brand/icon.png`, Bubble Tank since #174, 2026-12-07, as option 49, the yellow pill, since #189, 2026-12-12, which went up in the Main store listing with 1.5.12, with no AI label, and has been live on Google Play since Google published 711 (1.5.12) on 2026-12-12, TODO.md) | 512 × 512 PNG, no transparency |
| Feature graphic | `store/google-play/feature-graphic.png` (source: `feature-graphic.html` beside it, rendered with headless Chrome; the command is at its top. It draws the logo from `website/logo.svg`, BP Tank since #172 (2026-12-06; only the logo's square was drawn again in the picture, as for All Sports' coral B in #121, and again on 2026-12-07 for the P's longer stem, task 564), then Bubble Tank since #174 (2026-12-07, task 566, the logo's square drawn again the same way) and as option 49 since #189 (2026-12-12, task 592, the same way), and the name from `website/wordmark.svg`, and its fonts left `assets/fonts/` with #85: take them from git at `15cdd96^`. The one live on Google Play since 2026-11-27 is #120's, which reads BattlePlan and has the yellow B (the file as it was at 5dc1a5d, by its checksum); this one went for review in the Main store listing on 2026-12-07, with no AI label, TODO.md) | 1024 × 500 PNG, no transparency |
| Phone screenshots | `store/google-play/phone/01-chat.jpg` to `07-dues.jpg`, seven in all, in Boot Camp Mix's Black, the scheme for anyone who hasn't picked one, in Noir's look (#151), with the Plays board as the mockup draws it, with the candy finish and Team Shirt's lettering (#104), retaken on the evening of 2026-12-06 Central (ROADMAP task 565) from a build of `fda8668b`, version 1.5.6, with the message box's emoji button (#170), the addresses on the schedule's cards and the event (#163, #164), and Who's going's last initials (#173), seeded and browsed in `Asia/Dhaka` on a Monday morning (the set of 2026-11-28, task 496, had Black's look from before #151; Google Play still shows the set of 2026-11-07, and this one went for review in the Main store listing on 2026-12-07, with no AI label, TODO.md): the group Saturday Run Club's chat (only messages and a small photo, no events; scrolled 120 px up from its latest messages, so Rachel's photo post shows whole under her name), Thunder's schedule, its game against the Eagles with the RSVPs, its relay play on the whiteboard, its documents, Cyclone's roster, and Thunder's Dues as the coach (what's owed in all, paid, and left, Who owes what, the dues with one share partly paid, and How to pay, scrolled just past the screen's intro so How to pay fits, with Open as on Android), the same screens as the App Store set. Captures of the web app against the emulators with the seed and `store-shots.ts` (the coach lands in the run club's chat), signed in as `coach@example.com`, as website/README.md describes for the site's screenshots (each screen by its route: `/g/thunder/schedule`, `/g/thunder/schedule/e/thunder-game`, `/g/thunder/plays/thunder-relay-home`, `/g/thunder/documents`, `/g/cyclone/team`, `/g/thunder/dues`; the mouse moved off the page and the focus dropped before each, so no row is lit; the chat and Dues scrolled, by 120 and 125 px, with a `WheelEvent` sent to the page, since puppeteer's wheel doesn't always reach it), at 396 × 704 logical pixels with a device scale of 30 / 11 (at 360 wide the header cuts the group's name short), saved as JPEG at quality 90, with no device frame or status bar | 1080 × 1920 JPEG, 9:16 |
| Tablet screenshots | Optional (7-inch and 10-inch) | |

## Store settings

| Field | Value |
|---|---|
| App category | Sports |
| Tags (up to 5, from Play's list) | the closest of: Sports, Team management, Messaging, Calendar, Scheduling |
| Email address | `support@getbattleplan.app` |
| Website | `https://getbattleplan.app` |
| Phone number | Leave blank (optional) |
| External marketing | On |

## App content (Policy, App content)

**Privacy policy:** `https://getbattleplan.app/privacy`

**Ads:** No, the app doesn't contain ads.

**App access** (now **Sign in details**): All or some functionality is restricted. Add one set of instructions. Play's "Any other information" box holds only 500 characters, so the console has a shortened version of the notes below (what the app is, joining with Google and the team code, the demo account at getbattleplan.app/emaillogin, Report and Block, Delete account, and that Dues only record what members owe); set up 2026-11-07, with the password and team code typed in by the owner:

- Name: `Demo team`
- Username: `appreview@getbattleplan.app`
- Password: the demo account's password, typed into the Play Console only (it's in 1Password; never in this repo)
- Any other information:

```
BattlePlan is team chat and scheduling for sports teams. Teams are invite-only, so the demo account above already owns a team with players, events, chat, a poll, documents, and a play.

How to get in:
• Sign in with Google on the sign-in screen, then tap Join a Team or Group and enter the demo team's code: [the demo team's code, typed here in the Play Console only].
• Or use the demo account above. Email sign-in isn't on the sign-in screen, which offers Google and Apple; it's at getbattleplan.app/emaillogin. On the device, tap that address (for example from a note or an email) and the app opens its email sign-in.

Where things are:
• Report: press and hold someone's message, then Report.
• Block: press and hold their message and choose Block, or tap their photo to open their page and use the menu at the top (Block, Report).
• Delete account: Profile (at the bottom of the Teams screen), then Settings, then Delete account, or getbattleplan.app/delete-account.
• A language filter is on for every team.
• Dues (in a team, the Team tab at the bottom, then Dues): team admins record what players owe the team for real-world things like uniforms and league fees, and what each one has paid, all at once or a part at a time. BattlePlan takes no payments, sells nothing, takes no share, and holds no money, and paying unlocks nothing in the app. Under How to pay, admins and coaches list the team's own payment usernames: Copy copies one, and Open opens it in that payment service, where members pay the team directly. These are peer-to-peer payments for physical goods and services, outside Google Play billing (Payments policy, section 3).

Accounts are for adults 18 and older. Kids don't have accounts: parents and guardians answer for them.
```

The email sign-in link opens the app only once prod App Links verify (`hosting/well-known/prod/assetlinks.json`, task 212); until then it opens the web app in the browser, so the Google sign-in and team code route is the one that works.

**Content rating** (the IARC questionnaire). Email `support@getbattleplan.app`. Category: the one for social and communication apps, where people talk to each other and share content (not a game). Answer it as the app is:

- Violence, blood, fear, sexuality, nudity, crude humor, bad language, controlled substances (drugs, alcohol, tobacco), gambling or simulated gambling: no. A team's posts aren't the app's content, and the language filter is on for every team.
- Users can interact or exchange content with each other (chat, photos, files, direct messages): yes.
- Shares the user's current physical location with other users: no.
- Allows users to buy digital goods: no.
- Unrestricted internet access (a web browser or search engine in the app): no. Links open in the browser, outside the app.
- Is it a news app, or does it feature user-generated content about news: no.

Expect a rating with an "Users interact" notice. Don't pick anything aimed at children.

**Target audience and content:** 18 and over only. The app doesn't appeal to children and isn't designed for them: accounts are for adults (SAFE-6), and players under 18 never sign in. Store listing doesn't unintentionally appeal to children: yes.

**News app:** No.

**COVID-19 contact tracing and status:** Not one of these apps (if asked).

**Data safety:** Answer from [STORE-PRIVACY.md](STORE-PRIVACY.md), "Google Play: Data safety":

- Collects or shares required user data types: yes. Shared with third parties: none (Google Firebase, Apple, and Resend are service providers).
- Encrypted in transit: yes. People can ask for their data to be deleted: yes.
- Account deletion URL: `https://getbattleplan.app/delete-account` (also in the app: Profile, then Settings, then Delete account).
- Data types and purposes: the table in STORE-PRIVACY.md, row for row (name, email, user IDs, phone number, other financial info, photos, files and docs, other in-app messages, app interactions, other user-generated content, approximate location, crash logs, diagnostics, device or other IDs). Nothing is processed ephemerally, and nothing is used for advertising.
- **Financial info → Other financial info** is for Dues (2026-11-06): what each player or member owes and what they paid (since 2026-11-07, each payment's amount and day as an admin records it), and the team's payment usernames under How to pay. Check it: collected, not shared, optional, for App functionality. Leave **User payment info** and **Purchase history** unchecked: BattlePlan never sees a card, bank, or account number, nobody buys anything in or through the app, and a share marked paid is a debt settled outside it (STORE-PRIVACY.md, "Dues: what to change in the consoles").

**Government apps:** No, it isn't developed by or for a government.

**Financial features:** "My app doesn't provide any financial features." Dues only record what members owe and whether they've paid; BattlePlan never takes, sends, or holds money, and the **Open** buttons just open the team's Venmo or Cash App page, where people pay each other. It isn't a payment app, a wallet, or a money transfer service, so none of the form's categories fits. If review calls the answer inaccurate, reply with the Dues line in the App access notes; if it still objects, make the Android app copy only, like the iPhone app, rather than declare a payments feature (store checklist, Store payment rules).

**Health:** Not a health app (the Health apps declaration: none of the listed features). It stores no health data.

**Account deletion:** `https://getbattleplan.app/delete-account`.

## Release notes (internal and closed testing)

```
BattlePlan for Android: team chat, the schedule and RSVPs (each player on their own row), polls, documents, plays, and dues (partial payments, and who owes what). Thanks for testing: tell us what breaks at support@getbattleplan.app.
```

## Release notes (production)

Google Play's limit is 500 characters for each language. Release Android uploads a production build as a draft (`.github/workflows/release-android.yml`), with no notes: in the Play Console, open **Test and release → Production**, edit the draft, paste the newest notes below under en-US, then **Next** and send it for review.

**1.5.24** (ROADMAP task 653; 498 characters so far: what's owed standing out over what was waived in Dues, with a fee's original amount on its card (654, #240), Say Fees instead of Dues in Admin settings (655, #241), and all of 1.5.23 and 1.5.22: nothing hidden behind the phone's own bar (652, #239), dues in due-date order, Manage dues in Team settings, and See as a family (649, #237), and a ledger without monthly totals (650, #238). It follows 1.5.21 (`92bd1a5b`) on Google Play, since neither 1.5.22 nor 1.5.23 was ever released there or in the App Store. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• The bottom of a card or a page no longer hides behind your phone's own buttons
• Dues: what you owe is in bold, and a fee's card has its original amount
• Dues are in order: the one due soonest is on top
• Admins can say Fees instead of Dues, in Admin settings
• Dues shows admins just what their own family owes. Everyone's dues are in Manage dues, in Team settings
• Admins can see any family's Dues page as that family sees it
• Ledger: no more monthly totals between your entries and receipts
```

**1.5.23** (ROADMAP task 651; never released at either store: the owner stopped it on 2026-12-28 for 1.5.24, which has its lines; 427 characters: nothing hidden behind the phone's own bar (652, #239), and all of 1.5.22: dues in due-date order, Manage dues in Team settings, and See as a family (649, #237), and a ledger without monthly totals (650, #238). It follows 1.5.21 (`92bd1a5b`) on Google Play, since 1.5.22 was never released there or in the App Store. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• The bottom of a card or a page no longer hides behind your phone's own buttons
• Dues are in order: the one due soonest is on top, and what's paid is at the bottom
• Dues shows admins just what their own family owes. Everyone's dues are in Manage dues, in Team settings
• Admins can see any family's Dues page as that family sees it, without changing a thing
• Ledger: no more monthly totals between your entries and receipts
```

**1.5.22** (ROADMAP task 648; never released at either store: the owner stopped it on 2026-12-28 for 1.5.23, which has its lines; 346 characters: dues in due-date order, Manage dues in Team settings, and See as a family (649, #237), and a ledger without monthly totals (650, #238). It follows 1.5.21 (`92bd1a5b`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• Dues are in order: the one due soonest is on top, and what's paid is at the bottom
• Dues shows admins just what their own family owes. Everyone's dues are in Manage dues, in Team settings
• Admins can see any family's Dues page as that family sees it, without changing a thing
• Ledger: no more monthly totals between your entries and receipts
```

**1.5.21** (ROADMAP task 639; 498 characters, live on Google Play by 2026-12-28, built from `92bd1a5b`: nothing over the answer buttons on Schedule, and Add on the day picked on Calendar (640, #221), a bell that clears itself (641, #222), the top of the chat (642, #223), adding the next game in 3 taps (643, #224), Ask to link in reach for new parents (644, #227), seven bugs (645, #236), of which the notes have the two a coach would notice, and telling families what they owe (647, #231), whose line had the others shortened to fit. Answering from the notification (646, #228) is the iPhone's alone, so it isn't here. It follows `758 (1.5.20)` (`020a21ab`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines at their full length and that one's two. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• Nothing covers Schedule's answer buttons anymore
• On Calendar, the day you pick has an Add button
• The bell clears itself as you answer, open or approve things
• Answer for each kid at the top of the chat
• Save and add another: add a season fast, with one notification
• New parents: tick your child, then Ask to link
• Move a game and its RSVP deadline moves too
• Paste a roster more ways, and see who's already on it
• Dues: families get a notification, and Remind tells those who still owe
```

**1.5.20** (ROADMAP task 635; 460 characters, sent as `758 (1.5.20)` on 2026-12-25: practice plans (636, #216), game plans and lineups (637, #216), and read-only members (638, #218). It follows `755 (1.5.19)` (`0ad082a9`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• Coaches can add a practice plan to a practice: activities, start times worked out for you, and notes
• Coaches can add a game plan to a game: a lineup or batting order, positions, and notes, with a button that puts just the lineup in the team's chat for you to send
• Only the team's coaches and admins see practice plans and game plans
• Team admins can make a member read-only: they see everything on the team, but can't post, vote, RSVP, or claim a player
```

**1.5.19** (ROADMAP task 630; 194 characters, built as `755 (1.5.19)`: an unsent message waits for its writer (631, #214), and the last team's chat loads sooner (632, #211). It follows `750 (1.5.18)` (`4d66ccf4`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• A message you write with no connection now waits for you if you sign out first, and is never sent under someone else's name
• When you open the app, your last team's chat starts loading sooner
```

**1.5.18** (ROADMAP task 628; 124 characters, sent as `750 (1.5.18)` on 2026-12-22: the baseball field and the floating buttons (629, #210). It follows `748 (1.5.17)` (`0c089874`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• On phones, Plays has a closer baseball field with a real outfield fence, and buttons that float over every field and court
```

**1.5.17** (ROADMAP task 623; 174 characters, sent as `748 (1.5.17)` on 2026-12-22: the easier-to-read look and Plays on a phone's whole screen (625, #209). The Super Admin Panel's checkboxes on the Users list (624) are for super admins only, so they have no line. It follows `742 (1.5.16)` (`7e2a2de7`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• An easier-to-read look: bigger words, thinner lines, and calmer pages, in every color scheme
• Plays fills your phone's whole screen, with the tools floating over the field
```

**1.5.16** (ROADMAP task 614; 117 characters, sent as `742 (1.5.16)` on 2026-12-21: the phone number and email on a person's card (621, 622). It follows `734 (1.5.15)` (`d7d6481d`). The Super Admin Panel's checkboxes, Archive and tags (615, #203) its tables that keep the name in view, resize and pick their columns (616, #204), and Plans, where super admins change what each plan has (617, #205), are for super admins only, so they have no line. Pester mode's new timing and hourly emails (619, #207) and the Special edition theme row in a team's Admin settings (620, #208) show only on teams whose plan has them, so they have no line either. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• Team admins and coaches see each person's phone number and email on their card, and tapping a phone number dials it
```

**1.5.15** (ROADMAP tasks 607 to 613; 197 characters, sent as `734 (1.5.15)` on 2026-12-20; special edition themes, task 611 and #200, are turned on for a team by a super admin and have no line, and so is Pester mode, task 613 and #202, which shows only on the teams a super admin sets it up for; task 612 is in the Super Admin Panel only. It follows `728 (1.5.14)` (`77f0cce4`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines. Each feature's commit adds its line here; at most 500 characters, no emoji):

```
• Add a short note to an RSVP, like "Out of town", that only coaches and admins see
• New team setting, Coaches RSVP too: each coach answers Going, Maybe or Can't go, counted apart from the players
```

**1.5.14** (ROADMAP tasks 602 to 604 and 606; 316 characters. It follows `722 (1.5.13)` (`12c2657d`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines):

```
• Coaches and admins get a notification when a player can't go close to an event, with a team setting for how close
• Small labels are bigger, and the date flags and stickers on events grow with your phone's text size
• Admins can see who's seen an announcement or a pinned message, and remind the people who haven't
```

**1.5.13** (ROADMAP tasks 598, 600 and 601; 166 characters. It follows `711 (1.5.12)` (`06dfa605`). [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines):

```
• Event cards in chat are shorter, and a canceled event says CANCELED across its card
• Sky Blue: the Going, Maybe, and Can't go buttons sit on pale blue now, not tan
```

**1.5.12** (ROADMAP tasks 592 to 594; 80 characters. It follows `708 (1.5.11)` (`72d64879`). The Main store listing's icon and feature graphic (`store/google-play/icon-512.png`, `feature-graphic.png`) go up with it. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines):

```
• A new app icon: a chat bubble as a tank on a yellow track
• Chat tidy-up tools
```

**1.5.11** (ROADMAP tasks 583 to 588, 590 and 591; 465 characters. It follows `698 (1.5.10)` (`0b072df9`). Add anything else that lands before it's built, and count again. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines):

```
• Events can have a website: link a tournament page or sign-up form and open it from the event
• Scrimmage is a new event type, with an opponent, home or away and an arrival time, like a game
• A long event title takes less room, so who's going comes sooner
• Admins turn Dues and the Ledger on or off in Admin settings. The Ledger starts off; nothing is lost while one is off
• An Update button when your app is too old to open
• Tidier event cards on the schedule
```

**1.5.10** (ROADMAP tasks 579 to 582; 416 characters. It follows `693 (1.5.9)` (`cc9a38e3`). Release Android on `62ef6df2` built 697 as 1.5.9 before the bump; the 1.5.10 upload takes its draft's place. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines):

```
• Ledger: a team's owner can keep the team's money in and out, with receipt photos or PDFs, a running balance and a spreadsheet export. Only the owner and the treasurers they add see it, and a dues payment can go in it as it's recorded
• Dues Admins: a team's owner can let someone see who owes what, add dues, record payments and waive them, without making them an admin
• Dues totals now say Unpaid instead of Left
```

**1.5.9** (ROADMAP tasks 575, 577 and 578; 260 characters. It follows `688 (1.5.8)` (`bd5883b6`), available on Google Play by 2026-12-09. Full names in chat (577, #181) and Notify team when an event's date, time or place changes (575, #179); the reminders fix (576, #180) is the server's alone, so it's left out. Release `693 (1.5.9)` (Release Android on `cc9a38e3`) went for review with these notes (checked by SHA-256) at about 3:15 PM Central (21:15 UTC) on 2026-12-09, full rollout once approved, with no devices dropped. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines):

```
• Chat shows each person's full name, with their players beside it, like "Maria Rodriguez · Emma #7". Last initials are just for the RSVP card
• Changing an event's date, time or place shows Notify team: uncheck it to save the change without notifying the team
```

**1.5.8** (ROADMAP tasks 572 and 574; 193 characters. It follows `683 (1.5.7)` (`18cc28ab`), sent for review on 2026-12-08. Super admins seeing who voted on anonymous polls (571, #177) is for super admins only, and #5's security work (573) changes nothing in the app, so they're left out. Release `688 (1.5.8)` (Release Android on `bd5883b6`) went for review with these notes on 2026-12-09, full rollout once approved, with no devices dropped. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same line):

```
• Ranked choice polls: turn on Ranked choice when making a poll, and voters drag the options into order. 1st place gets the most points, and the results list each option's points, highest first
```

**1.5.7** (ROADMAP tasks 568 and 569; 156 characters; owner, 2026-12-07: "make this part of 1.5.7, which is the next release." It follows 676 (1.5.6, `5c287642`), published on 2026-12-07; release `683 (1.5.7)` (Release Android on `18cc28ab`) went for review with these notes on 2026-12-08, full rollout once approved, with no devices dropped. The Super Admin Panel's Dues tags (570, #176) are for super admins only, so they're left out. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New, the same lines):

```
• Team admins can waive part of what someone owes on a due, like a sibling discount
• Dues still owed show when they're due: Due soon, Due today or Past due
```

**1.5.6** (ROADMAP tasks 562 to 564 and 566; 184 characters; owner, 2026-12-07: "these updates can go in the next release, 1.5.6". It follows 668 (1.5.5, `62b94630`); release `676 (1.5.6)` (Release Android #39 on `5c287642`) went for review with these notes on 2026-12-07. The web app's font names (561) change nothing in the apps. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New):

```
• 😂 👍 👎 🔥 always lead your recent emojis in the emoji panel, ready to tap
• A new app icon: a chat bubble as a tank, rolling on a basketball, a soccer ball, a volleyball and a baseball
```

**1.5.5** (ROADMAP tasks 554, 556 to 560; 364 characters; owner, 2026-12-06: "this release that i just pushed out needs to be version 1.5.5". It follows 661 (1.5.4, `53ed17fd`), live on 2026-12-06, which dropped 8 devices without location hardware; 1.5.5 (668, `62b94630`, sent for review on 2026-12-07) installs on them again (554, #168). The Super Admin Panel's app versions (555) are for super admins only, so they're left out. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New):

```
• A new app icon
• An emoji button in the message box, with search, your recent emojis and the team's favorites
• Canceling an event asks how: add a note, choose whether to notify the team and post it in the chat, or cancel quietly
• Who's going shows each player's last initial, like "Easton L. #5"
• Installs again on phones and tablets without location hardware
```

**1.5.4** (ROADMAP tasks 545, 547, 548, 550 and 551; 404 characters. There's no 1.5.3, at the owner's word, 2026-12-05: "This release should be 1.5.4". Team backups (546) are for super admins only, so they're left out. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New):

```
• Events: Find on Google Maps is its own search, and Find places near me puts what's close first
• Pick a place and its address shows by itself; name the place your own way
• The schedule shows each event's address and a location note like "Field 4"
• A clearer first screen for new accounts, and a new team starts at Choose a sport
• Post a reminder in chat can notify only the people who haven't RSVP'd
```

**1.5.2** (ROADMAP tasks 529, 531, 533, 535, 537, 539 and 540, 542 to 544; 465 characters. Android never had a 1.5.1 in production: Release Android run 34 left `Build 642` (1.5.1) as a draft that was never sent, and 1.5.2 goes to production in its place (owner, 2026-12-05: "also release it to the google play store"). So these notes carry 1.5.1's Black and Graphite looks too, as 1.5.0's carried 1.4.9's; the pin-only place fix (529) is left out for room. [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New for each):

```
Messages has its own tab at the bottom, between Teams and Profile, with your unread count on it.

• New looks for Black (pure black, white trim) and Graphite (charcoal, blue trim)
• DJ is an assignment option
• Dues say Unpaid in orange, and Past due once the due date passes
• Add a phone number to your Profile once and share it with any team
• Leave Team is in Team settings, on a page that asks first
• Bigger Use Photo and Discard buttons when you crop a photo
```

**1.5.0** (ROADMAP tasks 508, 513, 515, 518 to 521 and 523 to 526; 406 characters. Android never had a 1.4.9: Release Android run 29 stopped when GitHub's runner shut down, and the owner then asked for everything made on 2026-12-01 to go out together as 1.5.0. So these notes carry 1.4.9's True Royal, quieter schedule cards and smaller download too, as 1.4.8's carried 1.4.7's; [STORE-LISTING.md](STORE-LISTING.md) has the App Store's What's New for each):

```
Making an event is quicker: pick a team event's title from a list, set times that snap to five minutes, and let the Place box remember where you've played or find a place on Google Maps for exact directions.

• Share a play with another team by link or code
• Royal & Yellow is now called True Royal, with the same colors
• Quieter schedule cards: only the answer you picked stands out
• A smaller download
```

**1.4.9** (never released on Android, see 1.5.0; ROADMAP tasks 508, 513 and 515; 276 characters; written for release `623 (1.4.9)`, Release Android run 29 on `9140512`, which failed in its build; the same What's New as the App Store's 1.4.9 in [STORE-LISTING.md](STORE-LISTING.md)):

```
Royal & Yellow is now called True Royal. If you picked it, you keep it, with the same colors.

Also new:
• Quieter schedule cards: only the answer you picked stands out, and the rest are simple outlines
• A smaller download: the app no longer carries icon styles it never used
```

**1.4.8** (ROADMAP task 507; 487 characters; release `612 (1.4.8)`, Release Android run 27, rolled out to everyone on 2026-11-29 with these notes). Android's production track had 1.4.6 (below), and no 1.4.7 was built for Android, so these carry 1.4.7's icon and colors too ([STORE-LISTING.md](STORE-LISTING.md) has both versions' App Store notes).

```
A new app icon: the B as a tank rolling on a basketball, a soccer ball, and a baseball. New colors: Black, Army green, and Graphite have coral tags and tabs and a yellow send button, and Royal & Gold is now Royal & Yellow.

• The Team tab lists each person once, with their role on their player row
• Players without a number show their initials
• Team cards count players and members
• Team colors are easier to tap, and TalkBack can pick one
• Typing @ in a chat shows names right away
```

**1.4.6** (build 581, the first production release, written in the Play Console and rolled out to everyone on 2026-11-28; 176 characters):

```
BattlePlan is now on Google Play! Team chat, schedules with RSVPs and reminders, attendance, polls, documents, dues tracking and a plays board for your team. Free, with no ads.
```
