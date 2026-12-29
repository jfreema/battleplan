# App Store listing

What to paste into App Store Connect for the iPhone and iPad app (roadmap task 129, store checklist 1.16, 1.17, and 3.2 to 3.8). The privacy answers are in [STORE-PRIVACY.md](STORE-PRIVACY.md). The Google Play listing (task 213) is [STORE-LISTING-PLAY.md](STORE-LISTING-PLAY.md).

Keep it true to the app: change this page when a feature it names changes. Don't name other apps anywhere in the listing, don't mention Android, and aim it at coaches and parents, never at kids (store checklist 5.5, 5.6).

## App information

| Field | Value |
|---|---|
| Name | `BattlePlan by Battle Sports` (27 of 30 characters; the owner's settled store name, #120). App Store Connect already has it, and the App Store shows it on 1.4.5 (looked up 2026-11-27). Under the icon the app is `BattlePlan` |
| Subtitle (30 characters) | `Team chat, schedule, and RSVPs` |
| Bundle ID | `app.getbattleplan` |
| SKU | `battleplan` |
| Primary language | English (U.S.) |
| Primary category | Sports |
| Secondary category | Social Networking |
| Price | Free |
| Availability | United States and Canada. The iPhone and iPad app leaves out Buy Jared a coffee, which links to Venmo, so it's allowed outside the US (store checklist 5.8) |
| Copyright | `2026` and your legal name, as on your Apple Account |
| Content rights | No third-party content: everything in the app is the team's own or ours |

## Age rating (store checklist 3.5)

Answer the questionnaire as the app is:

- **Messaging and chat, user-generated content:** yes. People post messages, photos, and files to their teams and message each other.
- **Advertising:** no. **In-app purchases:** no.
- **Unrestricted web access:** no. Links open in the browser, outside the app.
- **Violence, mature or suggestive themes, profanity, gambling, contests, alcohol, tobacco, drugs, medical treatment information:** none. A team's posts aren't the app's content, and the language filter is on for every team.
- **Age assurance:** people confirm they're 18 or older at sign-up, and the Terms require it (AUTH-5).

Don't pick the Kids category or "made for kids": accounts are for adults, and players don't get accounts.

## Version information

**No emoji in App Store text.** App Store Connect refuses emoji in What's New: 1.5.6's first line, written here with 😂 👍 👎 🔥, was entered on 2026-12-07 with the four written out as words. Keep them out of everything here that goes to App Store Connect: What's New, the description, the promotional text, the keywords, and the review notes. Google Play's console took them in 1.5.6's release notes ([STORE-LISTING-PLAY.md](STORE-LISTING-PLAY.md)).

**What's New in This Version** (1.2, approved by Apple by 2026-11-10; then 1.3, live since 2026-11-11, and 1.4.1, live since 2026-11-13, ROADMAP tasks 375 and 382, each with its What's New below; then 1.4.2, approved by Apple by 2026-11-19 (build 492), which closed it to new builds; then 1.4.3, approved by Apple by 2026-11-21, which closed it too (task 431); then 1.4.4, live by 2026-11-23 (task 452); then 1.4.5, submitted for review on 2026-11-24 with build 570 and live that day, task 463; then 1.4.6, submitted for review on 2026-11-27 with build 581 and live on 2026-11-28, which closed it to new builds, task 476; then 1.4.7, submitted for review on 2026-11-28 with build 600 and live on 2026-11-29, which closed it to new builds, tasks 495 and 496; then 1.4.8, submitted for review on 2026-11-29 with build 612, task 507; then 1.4.9, task 508; then 1.5.0, submitted for review on 2026-12-01 with build 632 and approved by 2026-12-04, which closed it to new builds; then 1.5.1, built as 641 from `b259bd2` and live on 2026-12-05, which closed it to new builds, task 534; then 1.5.2, built as 652 from `8c0a370` and live on 2026-12-05 at 18:08 UTC, which closed it to new builds, task 536; then 1.5.4, tasks 549 to 551, with no 1.5.3 (owner, 2026-12-05: "This release should be 1.5.4"), built as 661 from `53ed17fd` and live on 2026-12-06; then 1.5.5, task 560, built as 668 from `62b94630` and submitted for review on 2026-12-07; then 1.5.6, task 563, built as 679 from `461f9faa` and live by 2026-12-08; then 1.5.7, task 569, built as 683 from `18cc28ab`, submitted for review on 2026-12-08 and approved by 04:35 UTC on 2026-12-09, which closed it to new builds; then 1.5.8, task 574, built as 688 from `bd5883b6` and submitted for review on 2026-12-09; 4,000 characters). Version 1.1 went out on 2026-11-05, built on 2026-11-04 from `3d84c33` in Gumdrop Army; its What's New and description are in `git show 85053f7:docs/STORE-LISTING.md`.

```
A whole new look, Open Field, with five color schemes: Army green, the default, plus Light, Dark, Navy, and Light blue. Everyone picks the scheme they see for each team, and a default for the rest.

Also new:
• Dues: track who owes and who's paid for uniforms and team fees, partial payments included, and show everyone how to pay the team. Coaches see who owes what, person by person. People pay each other directly, outside the app
• Your icon: a photo, or your initials on a color you pick, beside your messages in chat
• On a team, RSVPs are for players, each on their own row: parents answer for each of their kids, and adult players answer for themselves
```

**What's New in 1.5.24** (ROADMAP task 653; made 2026-12-28, when the owner stopped 1.5.23 on its way to the stores to have this fix in: neither store released it or 1.5.22, so their lines are here too. What people see since 1.5.21 (`92bd1a5b`), live at both stores: what's owed standing out over what was waived in Dues, with a fee's original amount on its card (654, #240), Say Fees instead of Dues in Admin settings (655, #241), and all of 1.5.23 and 1.5.22: nothing hidden behind the phone's own bar (652, #239), dues in due-date order, Manage dues in Team settings, and See as a family (649, #237), and a ledger without monthly totals (650, #238). Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see, and don't advertise plans (Free, Pro and Premium, that is). No emoji. The review notes' Dues line below changed since 1.5.21, so paste that again too.)

```
• The bottom of a card or a page no longer hides behind your phone's own buttons
• Dues: what you owe is in bold, and a fee's card has its original amount
• Dues are in order: the one due soonest is on top
• Admins can say Fees instead of Dues, in Admin settings
• Dues shows admins just what their own family owes. Everyone's dues are in Manage dues, in Team settings
• Admins can see any family's Dues page as that family sees it
• Ledger: no more monthly totals between your entries and receipts
```

**What's New in 1.5.23** (ROADMAP task 651; never released at either store: the owner stopped it on 2026-12-28 for 1.5.24, above, which has its lines; made 2026-12-28, when the owner stopped 1.5.22 on its way to the stores to have this fix in: neither released it, so its lines are here too. What people see since 1.5.21 (`92bd1a5b`), live at both stores: nothing hidden behind the phone's own bar (652, #239), and all of 1.5.22: dues in due-date order, Manage dues in Team settings, and See as a family (649, #237), and a ledger without monthly totals (650, #238). Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see, and don't advertise plans (Free, Pro and Premium, that is). No emoji. The review notes' Dues line below changed since 1.5.21, so paste that again too.)

```
• The bottom of a card or a page no longer hides behind your phone's own buttons
• Dues are in order: the one due soonest is on top, and what's paid is at the bottom
• Dues shows admins just what their own family owes. Everyone's dues are in Manage dues, in Team settings
• Admins can see any family's Dues page as that family sees it, without changing a thing
• Ledger: no more monthly totals between your entries and receipts
```

**What's New in 1.5.22** (ROADMAP task 648; never released at either store: the owner stopped it on 2026-12-28 for 1.5.23, above, which has its lines; made 2026-12-28, with 1.5.21 (`92bd1a5b`) live at both stores, so main carried the version being worked on. What people see since 1.5.21: dues in due-date order, Manage dues in Team settings, and See as a family (649, #237), and a ledger without monthly totals (650, #238). Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see, and don't advertise plans (Free, Pro and Premium, that is). No emoji. The review notes' Dues line below changed with it, so paste that again too.)

```
• Dues are in order: the one due soonest is on top, and what's paid is at the bottom
• Dues shows admins just what their own family owes. Everyone's dues are in Manage dues, in Team settings
• Admins can see any family's Dues page as that family sees it, without changing a thing
• Ledger: no more monthly totals between your entries and receipts
```

**What's New in 1.5.21** (ROADMAP task 639; live in the App Store since 2026-12-26, built from `92bd1a5b`; made 2026-12-25, after 1.5.20 (758, `020a21ab`) was sent for review at both stores, so main carried the version being worked on. What people see since 1.5.20: nothing over the answer buttons on Schedule, and Add on the day picked on Calendar (640, #221), a bell that clears itself (641, #222), the top of the chat (642, #223), adding the next game in 3 taps (643, #224), Ask to link in reach for new parents (644, #227), seven bugs (645, #236), of which the notes have the two a coach would notice, answering from the notification, with the number on the icon (646, #228), which only the iPhone and iPad have, so the Play notes leave its two lines out, and telling families what they owe (647, #231). Each feature's commit adds its line below, in the same words as the Play notes, except where those are shortened to fit 500 characters; leave out what only super admins see, and don't advertise plans (Free, Pro and Premium, that is). No emoji.)

```
• Nothing covers the answer buttons on Schedule anymore
• On Calendar, the day you pick has its own Add button
• The bell clears itself as you answer, open or approve things, and skips your own event changes
• Answer for each kid at the top of the chat
• Add a season faster with Save and add another: the team gets one notification
• New parents: tick your child, and Ask to link is right there
• Move a game and its RSVP deadline moves too
• Paste a roster more ways, and see who's already on it
• Hold a reminder and tap Going, Maybe or Can't go, without opening the app
• The number on BattlePlan's icon is how many RSVPs are waiting for you
• Dues: families get a notification, and Remind reaches the ones who still owe
```

**What's New in 1.5.20** (ROADMAP task 635; sent for review as build 758 on 2026-12-25; made 2026-12-24, with 1.5.19 (755, `0ad082a9`) live at both stores, so main carried the version being worked on. What people see since 1.5.19: practice plans (636, #216), game plans and lineups (637, #216), and read-only members (638, #218). Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see, and don't advertise plans (Free, Pro and Premium, that is). No emoji.)

```
• Coaches can add a practice plan to a practice: activities, start times worked out for you, and notes
• Coaches can add a game plan to a game: a lineup or batting order, positions, and notes, with a button that puts just the lineup in the team's chat for you to send
• Only the team's coaches and admins see practice plans and game plans
• Team admins can make a member read-only: they see everything on the team, but can't post, vote, RSVP, or claim a player
```

**What's New in 1.5.19** (ROADMAP task 630; made 2026-12-22, after 1.5.18 (750, `4d66ccf4`) was sent for review at both stores, so main carries the version being worked on. What people see since 1.5.18: an unsent message waits for its writer (631, #214), and the last team's chat loads sooner (632, #211). Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see, and don't advertise plans. No emoji.)

```
• A message you write with no connection now waits for you if you sign out first, and is never sent under someone else's name
• When you open the app, your last team's chat starts loading sooner
```

**What's New in 1.5.18** (ROADMAP task 628; made 2026-12-22, after 1.5.17 (748, `0c089874`) was sent for review at both stores, so main carries the version being worked on. What people see since 1.5.17: the baseball field and the floating buttons in Plays (629, #210). Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see, and don't advertise plans. No emoji.)

```
• On phones, Plays has a closer baseball field with a real outfield fence, and buttons that float over every field and court
```

**What's New in 1.5.17** (ROADMAP task 623; made 2026-12-21, right after 1.5.16 (742, `7e2a2de7`) was sent for review at both stores, so main carries the version being worked on. What people see since 1.5.16: the easier-to-read look and Plays on a phone's whole screen (625, #209). The Super Admin Panel's checkboxes on the Users list (624) are for super admins only, so they have no line. Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see, and don't advertise plans. No emoji.)

```
• An easier-to-read look: bigger words, thinner lines, and calmer pages, in every color scheme
• Plays fills your phone's whole screen, with the tools floating over the field
```

**What's New in 1.5.16** (ROADMAP task 614; made 2026-12-20, right after 1.5.15 (734, `d7d6481d`) was sent for review at both stores, so main carries the version being worked on. What people see since 1.5.15: the profile phone and account email on a person's card for the team's admins and coaches, and phone numbers that dial when tapped (621, 622). The Super Admin Panel's checkboxes, Archive and tags (615, #203) its tables that keep the name in view, resize and pick their columns (616, #204), and Plans, where super admins change what each plan has (617, #205), are for super admins only, so they have no line. Pester mode's new timing and hourly emails (619, #207) and the Special edition theme row in a team's Admin settings (620, #208) show only on teams whose plan has them, so they have no line either. Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see, and don't advertise plans. No emoji.)

```
• Team admins and coaches see each person's phone number and email on their card, and tapping a phone number dials it
```

**What's New in 1.5.15** (ROADMAP task 607; made 2026-12-19, right after 1.5.14 (728, `77f0cce4`) was sent for review, so main carries the version being worked on. What people see since 1.5.14: notes on RSVPs that only coaches and admins see (608, #198), and Coaches RSVP too, a team setting that gives each coach their own answer (609, #199). Special edition themes (611, #200) are turned on for a team by a super admin and have no line, and so is Pester mode (613, #202), which shows only on the teams a super admin sets it up for; task 612 is in the Super Admin Panel only. Each feature's commit adds its line below, in the same words as the Play notes; leave out what only super admins see. No emoji.)

```
• Add a short note to an RSVP, like "Out of town", that only coaches and admins see
• New team setting, Coaches RSVP too: each coach answers Going, Maybe or Can't go, counted apart from the players
```

**What's New in 1.5.14** (ROADMAP task 606; the owner, 2026-12-19, after Release iOS on `6112323c` stopped at its version check because Apple had approved 1.5.13: "release iOS workflow failed." What people see since 1.5.13 (722, `12c2657d`): coaches and admins hear when a player can't go close to an event, with a team setting for how close (602, #197), the smallest text is bigger and the date pennants, answer stamps and starbursts follow the phone's text size (603, #132), and admins and an announcement's author see who's seen an announcement or a pinned message and can remind the rest once (604, #50). Not in the notes: the Super Admin Panel's Email problems page and its notification (605, #39), which only super admins see. No emoji: App Store Connect refuses them. The description stays as 1.5.2's):

```
• Coaches and admins get a notification when a player can't go close to an event, with a team setting for how close
• Small labels are bigger, and the date flags and stickers on events grow with your phone's text size
• Admins can see who's seen an announcement or a pinned message, and remind the people who haven't
```

**What's New in 1.5.13** (ROADMAP task 601; the owner, 2026-12-13: "1.5.12 was approved. I've run workflows for 1.5.13 Please get 1.5.13 published to ios and google app stores." What people see since 1.5.12 (711, `06dfa605`): the chat's event cards are shorter, with CANCELED across a canceled one (600, #196), and Sky Blue's answer row, the strip that holds Going, Maybe and Can't go, is a pale blue where it was tan (598, #194). Not in the notes: the Super Admin Panel's website color scheme and minimum app version settings (596 and 597, #192 and #193), which only super admins see, and the landing page's changes (595 and 599, #191 and #195), which are the website's. No emoji: App Store Connect refuses them. The description stays as 1.5.2's):

```
• Event cards in chat are shorter, and a canceled event says CANCELED across its card
• Sky Blue: the Going, Maybe, and Can't go buttons sit on pale blue now, not tan
```

**What's New in 1.5.12** (ROADMAP task 594; the owner, 2026-12-12: "can you release to ios and android when that is finished and get 10.5.12 out to the ios and google play app stores?", meaning 1.5.12. What people see since 1.5.11 (708, `72d64879`): the new app icon, option 49 (592, #189), and past event reminders hiding themselves, with admins hiding and unhiding messages (593, #190). The second line stays general, since only admins can hide a message. No emoji: App Store Connect refuses them. The description stays as 1.5.2's):

```
• A new app icon: a chat bubble as a tank on a yellow track
• Chat tidy-up tools
```

**What's New in 1.5.11** (ROADMAP task 588; the owner, 2026-12-11, of dev's build 702: "it does still show as version 1.5.10 and not 1.5.11", then "id like to bump it up to 1.5.11". What people see since 1.5.10 (698, `0b072df9`): a website on events, with the reminders and a team's assignments at the bottom of the event's page (586, #185), the Scrimmage event type (584, #183), a long event title stepping down in size (585, #184), Dues and the Ledger turned on or off in Admin settings (583, TEAM-17), the Update button on the screen an app too old to run shows (587, #186), and no address on the schedule's cards, so no "Google Maps" line (590, 591, #188). Add anything else that lands before it's built. No emoji: App Store Connect refuses them. The description stays as 1.5.2's):

```
• Events can have a website: link a tournament page or sign-up form and open it from the event
• Scrimmage is a new event type, with an opponent, home or away and an arrival time, like a game
• A long event title takes less room, so who's going comes sooner
• Admins turn Dues and the Ledger on or off in Admin settings. The Ledger starts off; nothing is lost while one is off
• An Update button when your app is too old to open
• Tidier event cards on the schedule
```

**What's New in 1.5.10** (ROADMAP task 582; Apple approved 1.5.9 (693), so Release iOS on `62ef6df2` stopped at its version check on 2026-12-11 ("Apple has already approved 1.5.9"). What people see since 1.5.9 (693, `cc9a38e3`): the team ledger with treasurers (579, #182), Dues Admins and the unpaid total on the Ledger (581), and Unpaid in the dues totals (580). No emoji: App Store Connect refuses them. The description stays as 1.5.2's):

```
• Ledger: a team's owner can keep the team's money in and out, with receipt photos or PDFs, a running balance and a spreadsheet export. Only the owner and the treasurers they add see it, and a dues payment can go in it as it's recorded
• Dues Admins: a team's owner can let someone see who owes what, add dues, record payments and waive them, without making them an admin
• Dues totals now say Unpaid instead of Left
```

**What's New in 1.5.9** (ROADMAP task 578; the owner, 2026-12-09: "Putting the full names back into the chat is a big deal so i would like to get that as part of 1.5.9 then push it to prod and release it to ios and google play stores. if 1.5.8 is still waiting for review it can be cancelled if thats what it takes to get 1.5.9 submitted for review." What people see since 1.5.8 (688, `bd5883b6`): full names in chat (577, #181) and Notify team when an event's date, time or place changes (575, #179). The reminders fix (576, #180) is the server's alone, so it isn't listed. Apple was already reviewing 1.5.8 when 1.5.9's build was ready, so it was left to finish (it went live at about 21:30 UTC on 2026-12-09) rather than pulled, and 1.5.9 doesn't repeat its ranked choice line. Built as 693 from `cc9a38e3`, entered in App Store Connect on 2026-12-09 as below (checked by SHA-256; the description and promotional text carried over and match) and submitted for review at about 3:35 PM Central (21:35 UTC), released automatically once approved. No emoji: App Store Connect refuses them. The description stays as 1.5.2's):

```
• Chat shows each person's full name, with their players beside it, like "Maria Rodriguez · Emma #7". Last initials are just for the RSVP card
• Changing an event's date, time or place shows Notify team: uncheck it to save the change without notifying the team
```

**What's New in 1.5.8** (ROADMAP task 574; the version after 1.5.7, which Apple approved by 04:35 UTC on 2026-12-09, so Release iOS on `56c02617` stopped at its version check before building. What people see since 1.5.7 (683, `18cc28ab`): ranked choice polls (572, #178). Super admins seeing who voted on anonymous polls (571, #177) is for super admins only, and #5's security work (573) changes nothing in the app, so neither is listed. Built as 688 from `bd5883b6`, entered in App Store Connect on 2026-12-09 as below (checked by SHA-256) and submitted for review, released automatically once approved. No emoji: App Store Connect refuses them. The description stays as 1.5.2's):

```
• Ranked choice polls: turn on Ranked choice when making a poll, and voters drag the options into order. 1st place gets the most points, and the results list each option's points, highest first
```

**What's New in 1.5.7** (ROADMAP task 569; owner, 2026-12-07: "make this part of 1.5.7, which is the next release." What people see since 1.5.6 (679 on iOS from `461f9faa`, 676 on Google Play from `5c287642`): waiving part of a share and the dues' date tags (568, #175). Built as 683 from `18cc28ab` (Release iOS, 2026-12-08); the Super Admin Panel's Dues tags (570, #176) are for super admins only, so they aren't listed. Entered in App Store Connect on 2026-12-08 as below (checked by SHA-256) and submitted for review, released automatically once approved. No emoji: App Store Connect refuses them. The description stays as 1.5.2's):

```
• Team admins can waive part of what someone owes on a due, like a sibling discount
• Dues still owed show when they're due: Due soon, Due today or Past due
```

**What's New in 1.5.6** (ROADMAP task 563; owner, 2026-12-07: "these updates can go in the next release, 1.5.6". What people see since 1.5.5 (668, `62b94630`): 😂 👍 👎 🔥 always first under Recent in the emoji panel (562), and the new app icon, Bubble Tank (566, #174; it replaces BP Tank, whose clearer P, 564, never reached the stores). The web app's font names (561) change nothing in the apps, so they aren't listed. Built as 679 from `461f9faa` (Release iOS on GitHub's `macos-26`, task 567). App Store Connect refused the emoji, so the first line names them in words, as entered on 2026-12-07. The description stays as 1.5.2's):

```
• Laughing, thumbs up, thumbs down and fire always lead your recent emojis in the emoji panel, ready to tap
• A new app icon: a chat bubble as a tank, rolling on a basketball, a soccer ball, a volleyball and a baseball
```

**What's New in 1.5.5** (ROADMAP task 560; owner, 2026-12-06: "this release that i just pushed out needs to be version 1.5.5". These are the changes people see since 1.5.4 (661, `53ed17fd`), live on 2026-12-06: the new app icon (556, #172), the emoji button and panel (558, #170), how an event is canceled (559, #171), and last initials in Who's going (557, #173). The Super Admin Panel's app versions (555, #169) are for super admins only, and Android installing on devices without location hardware (554, #168) is Android's alone, so neither is listed. The description stays as 1.5.2's):

```
A new app icon: BP on a tank, with four sports, on royal blue.

New in chat:
• An emoji button in the message box opens every emoji, with search, your recent ones and the team's favorites. On a computer, type a colon and a word, like :fire, for suggestions

New in events:
• Canceling an event asks how: add a note like "Rained out, makeup TBD", choose whether to notify the team, and post it in the team chat. Uncheck both to cancel quietly
• Who's going shows each player's last initial, like "Easton L. #5", so two players with the same first name are easy to tell apart
```

**What's New in 1.5.4** (ROADMAP task 549; the version after 1.5.2, which Apple put live on 2026-12-05 at 18:08 UTC; there's no 1.5.3, at the owner's word ("This release should be 1.5.4"). Everything made since the 1.5.2 build (652, `8c0a370`) that people see: the welcome's clear first step and Choose a sport (548, #21), the address's own block and the location note (547, #163), finding places near you with a name of your own and the address on the schedule's cards (550, #164), a picked place's address shown from Google Maps with nothing to type (551, #165, which needs the owner's daily cap on address lookups set first; if it stays at 0, take that bullet's first sentence out), and who a chat reminder notifies (545, #161). Team backups (546, #162) are for super admins only, so they aren't listed. The description stays as 1.5.2's):

```
A clearer start for new accounts: the first screen has one main button, Join a Team or Group, for anyone with a link or code from their coach, then Create a Team and Create a Group, each with a line on what it's for. A new team starts at Choose a sport, so you pick yours.

New in events:
• Find on Google Maps is a search of its own. Tap Find places near me and what's close to you comes first, with how far each place is
• Pick a place and its address shows by itself, from Google Maps, in the event and on the schedule. Or type your own, with suggestions as you type
• Name the place your own way, like "Home field"
• The schedule shows the address under each event's place, so parents see where to go at a glance
• On an event's page, the address has its own block under the place, ready to copy
• Add a location note, like "Field 4" or "In the back", to say where exactly. It shows with the place on the schedule, in chat, reminders, and your calendar

Post a reminder in chat now asks who gets the notification: only people who haven't RSVP'd, who are told they haven't answered yet, or everyone except Can't go.
```

**What's New in 1.5.2** (ROADMAP task 536; the version after 1.5.1, which Apple approved and put live on 2026-12-05 at 00:58 UTC, so Release iOS run 30 stopped at its version check before building. Everything made since the 1.5.1 build (641, `b259bd2`) that people see: DJ as an assignment option (535, #152), on Dues, Unpaid in orange and Past due (537, #153), Messages as a tab (539, #155, its name Messages again in 543, #160), Crop photo's buttons (540, #156), the phone number on Profile (542, #157), and Leave Team in Team settings (544, #159). The description stays as 1.5.1's):

```
Messages has its own tab at the bottom, between Teams and Profile, with your unread count on it.

New in assignments:
• DJ is now an assignment option, next to Snacks, Drinks, and Scorekeeper. Add details like "Warm-up playlist"

New in Dues:
• A share that hasn't been paid now says Unpaid, in orange, and a red Past due shows once its due date passes before it's paid in full

Your Profile has a Phone number now. Add it once, share it with any team from your card there, and change it in one place.

Leave Team has moved to Team settings, at the end of Just for you, and opens a page that says what leaving does before you confirm, so it can't be tapped by accident.

Also: when you crop a new profile photo, Use Photo and Discard are big buttons right under it.
```

**What's New in 1.5.1** (ROADMAP task 534; the version after 1.5.0, which Apple approved by 2026-12-04, so Release iOS runs 27 and 28 stopped at its version check before building. Everything made since the 1.5.0 build (632, `9556525`) that people see: Black's and Graphite's new looks (tasks 531 and 533, #151) and a place that's only a pin on Google Maps named everywhere (529, #149). The server's fixes (528, #150, and 530, #148) reach everyone with Release to prod, so they aren't listed. The description already says Black and Graphite, as 1.5.0's does):

```
New looks for two color schemes:
• Black is pure black with white trim and plain headers
• Graphite is charcoal with blue trim and plain headers

Also fixed:
• An event placed with only a pin on Google Maps says "Pinned on Google Maps" on the schedule, the chat card, Add to calendar, and reminders
```

**What's New in 1.5.0** (ROADMAP tasks 518 to 521 and 523 to 526; the owner's requests of 2026-12-01, and "Also once done I want it to be version 1.5.0". Everything made since the 1.4.9 build (622, `5ba3a99`) that people see: an event's times on a dial that snaps to five minutes (518, #137, and 525, #144), a team event's title from a list (519, #138), the Place box's past places (520, #139) and places from Google Maps (523, #140, and 526, #145), and sharing a play with another team (521, #141). The platform's default color scheme (522, #142) and the theme editor's See-through slider (516, #135) are for super admins only. 1.4.9 is still Waiting for Review as this is written, and App Store Connect takes no new version while one is in review, so 1.5.0 is made there once 1.4.9 is approved (or taken out of review), with this text and the description below, whose Schedule section says places are found on Google Maps and whose Plays line says a play can go to another team's coach; the review notes and screenshots carry over.)

```
Making an event is quicker:
• Pick a team event's title from a list: Practice, Game, Scrimmage, Meeting, or Other
• The Place box remembers where your team has played, and finds places on Google Maps, so Directions take everyone to the right spot
• Times snap to five minutes, so 6:30 is one tap. The keyboard button still takes any minute

Also new:
• Share a play with another team: send a link or a code, and their coach adds a copy to their own plays
```

**What's New in 1.4.9** (ROADMAP tasks 508, 513, 515 and 517; asked for on 2026-11-29: 'rename the Royal and Yellow theme to "True Royal"', then released at the owner's request on 2026-11-30: "you go ahead and deploy to the ios store and publish. id like it to be version 1.4.9". 1.4.8 went live in the App Store on 2026-11-30, so 1.4.9 waits on no review. Built by Release iOS run 25 from `5ba3a99` (build 622), which only adds to `11c7fca` the release workflow's fix for the private repo, after Release to prod run 92 put `11c7fca`'s server live, and sent with this text and the description below, whose scheme list says True Royal (App Store Connect's 1.4.7 and 1.4.8 say Royal & Yellow); the review notes and screenshots carry over. Everything made since the 1.4.8 build (612, `0f458de`) that the app shows: True Royal's name (task 508, #125), the schedule's quieter answer buttons (515, #133), and a smaller app without the unused icon fonts (513, #129). The new theme editor parts (#128, #135) are for super admins only; the colors of #127 were already live through prod's saved themes; the photo types (#131) change nothing anyone sees.)

```
Royal & Yellow is now called True Royal. If you picked it, you keep it, with the same colors.

Also new:
• Quieter schedule cards: only the answer you picked stands out, and the rest are simple outlines
• A smaller download: the app no longer carries icon styles it never used
```

**What's New in 1.4.8** (ROADMAP task 507, at the owner's request on 2026-11-29: "id like to release this as a new version. 1.4.8 if that's not already taken." It wasn't: the App Store had 1.4.7, live that day, so 1.4.8 waits on no review, and Google Play had never had a 1.4.7 or 1.4.8. It goes out with the build Release iOS makes from main after Release to prod (612 if nothing lands after task 507), this text, and the description, review notes and screenshots 1.4.7 has, which a new version in App Store Connect copies and which still fit the app; the one difference is the roster shot's team card, which reads "Soccer · 12 members" where 1.4.8 counts the players too. Everything made since the 1.4.7 build (600, `7f33aea`) that the app shows: the roster listing each person once, a player with their own account on their player row with their Owner, Admin or Coach tag, initials for players with no number, and the team's card counting its players (task 504, #8); team color dots each a finger's width to tap, which VoiceOver can press (503, #51); and the @ names from the phone first, with a chat message no longer redrawing the team's other tabs (502, #54). The rest is the server's, the web app's or the website's (tasks 497 to 501, 505 and 506), live with Release to prod, which goes first: 1.4.8 calls the `invites` and `admin` callables (tasks 499 and 500), which the server gets with it. Google Play's release notes, which also cover 1.4.7 since Android skipped it, are in STORE-LISTING-PLAY.md. Submitted for review that day with build 612 from `0f458de` (Release iOS run 23, after Release to prod run 87), this text and 1.4.7's description, review notes and screenshots, released automatically once Apple approves it; Release Android run 27 sent the same build to Google Play's production track, live there that evening.

```
The Team tab lists each person once. A player with their own account is on their player row, with their Owner, Admin, or Coach tag, and a player without a number shows their initials. A team's card counts its players as well as its members, like "2 players · 1 member".

Also new:
• Team colors are easier to tap, and VoiceOver can pick one
• Typing @ in a chat shows names right away
• The app does less work when chat messages come in, so the other tabs stay smooth
```

**What's New in 1.4.7** (ROADMAP tasks 488, 490 to 492, 494 to 496; submitted for review on 2026-11-28 with build 600 from `7f33aea` (Release iOS run 22), this text, the description and review notes below (the name written BattlePlan, Royal & Yellow, and in the notes the Dues line as the app has it now; the demo team's code stays only in App Store Connect), and the three screenshot sets retaken that day (below), at the owner's request: "please get 1.4.7 published to ios app store with updated screenshots." Released automatically once Apple approved it, as 1.4.6 was: live on 2026-11-29 (released at 18:24 UTC, the App Store's lookup says), so Apple takes no more 1.4.7 builds, and `pubspec.yaml` is 1.4.8 since (task 507). App Store Connect's name already read BattlePlan by Battle Sports. Everything made since the 1.4.6 build (581, `2ef3225`) that the app shows: Royal & Yellow and coral in four schemes (task 488), the All Sports icon (490) in coral with a yellow basketball (492), the name written BattlePlan (491), and Black's, Army green's and Graphite's coral trim and yellow for games, send and alerts, with your own messages yellow in Army green and light blue in Graphite (494).

```
A new app icon: the B as a tank rolling on a basketball, a soccer ball, and a baseball, because BattlePlan is for every sport. The name is written BattlePlan now, with a capital P.

New colors:
• Black, Army green, and Graphite have coral tags and tabs, and yellow for games and the send and + buttons
• Your own messages are yellow in Army green and light blue in Graphite
• Royal & Gold is now Royal & Yellow, with lemon yellow trim and plain royal blue headers. If you picked Royal & Gold, you keep it under the new name
• Sky Blue and Royal & Yellow use coral where they had red
```

**What's New in 1.4.6** (ROADMAP tasks 474 to 476, 479 and 480; submitted for review on 2026-11-27 with build 581 from `2ef3225` (Release iOS run 20), this text, the description below (twelve schemes), and the screenshots retaken in Team Shirt (task 480) in all three sets, at the owner's request that day: "Publish the latest iOS build to the iOS App Store"; released automatically once Apple approved it, on 2026-11-28, as 1.4.5 was, since Release to prod already ran on the same commit. 1.4.5 went live on 2026-11-24 as it was sent, with "bold stencil lettering" and fourteen schemes). With 1.4.6 approved, Apple takes no more 1.4.6 builds: Release iOS run 21's version check stopped on it that day, in 13 seconds, before the build, and `pubspec.yaml` is 1.4.7 since (task 495). 1.4.7 carries what 1.4.6 doesn't have: the description and review notes with the name written BattlePlan and the scheme named Royal & Yellow, and the screenshots retaken in the new colors (task 496). Everything made since the 1.4.5 build (570, `be7bc08`): Team Shirt's lettering (task 474, #104), and Teal Wave's and Tropic Blue's removal (475, #105, and 479, #106); the Super Admin Panel's headers following the Sprinkles switch (471) is for super admins only. With it, the description's Make it yours line says twelve color schemes (below), and the screenshots are the ones retaken in the new lettering (task 480, below).

```
Friendlier lettering that's easier to read. Titles are in rounded letters, buttons, tabs, and names in plain ones, and the stencil stays on tags and stamps.

There are twelve color schemes now. Teal Wave and Tropic Blue are gone: anyone who had picked Teal Wave sees Graphite, and anyone who had picked Tropic Blue sees Sky Blue.
```

**What's New in 1.4.5** (ROADMAP task 463; live in the App Store since 2026-11-24; submitted for review that day with build 570 from `be7bc08` and this text, the description below (fourteen schemes, volleyball, and Can't go), and the screenshots retaken in the candy finish (task 469) in all three sets; released automatically once Apple approves it). Everything made since the 1.4.4 build (544, `3dfa0dc`): Boot Camp Mix and its fourteen schemes (tasks 454, 455, 458, 459, and Sugar Rush in 468), the candy finish (468) and Nunito for reading text (467), the Sticker Pair app icon (470), the Plays board as the mockup draws it and the volleyball court (456), and the iPad's full-width headers (461), then one vote per player (466) and Guardian or Parent (465), whose callables went live on prod with Release to prod before 1.4.5 was submitted; the theme editor's changes (453, 457, 460, 471) are for super admins only.

```
A whole new look, Boot Camp Mix: camouflage headers, bold stencil lettering, glossy candy buttons, and fourteen color schemes. Black is the default, with Army green, Light, Sky Blue, Navy Steel, Forest, Graphite, Teal Wave, Tropic Blue, Desert Tan, Sugar Rush, Royal & Gold, Central Wildcats, and Geaux Tigahs. Pick the one you see for each team.

Also new:
• A new app icon: two candy dog tags on a ball chain
• Easier-to-read text in chats and on cards
• Polls can be one vote per player: parents and guardians vote for their players, and the results show each player
• Parents can be listed as Parent instead of Guardian on their player's card
• Plays: players, the ball, routes, and notes are redrawn to match, and there's a volleyball court, full or half
• On an iPad, page headers run the full width of the screen
```

**What's New in 1.3** (ROADMAP task 375; live in the App Store since 2026-11-11, build 459, `64b53eb`, with this text). Everything made since the 1.2 build (435, `00a098c`): the settings gear and Team tab (task 374), Dark as the default (373), where new members' notifications start (371), events in the chat only when asked (370), Approve and Decline answering once (369), and the team default color scheme, No reminders, and light blue group messages (365 to 367). The description, keywords, promotional text, and review notes stay as 1.2's; the screenshots still show Army green and four tabs until they're retaken.

```
Settings and your team's roster are easier to find.

• Team settings: the gear at the top of a team opens your own notification, color scheme, and calendar choices, and Admin settings for team admins
• A new Team tab: the team's roster, with Invite and Dues one tap away (People, in a group)
• Dark is now the default look. Anyone who picked a color scheme keeps it, and team admins can set their team's default
• New events go in the team chat only when you check Post to chat
• Team admins choose where new members' notifications start: All activity, Important only, or Off
• Events and team defaults can have No reminders
• Approve and Decline on a player request show they're working, and answer once
• A group's messages are light blue until you pick a color
```

**What's New in 1.4.1** (ROADMAP task 382; live in the App Store since 2026-11-13, build 469, `d1ed4ac`, with this text). Everything made since the 1.3 build (459, `64b53eb`): Your schedule on Teams, with a team's schedule showing only its own events (task 380), each team's own bell (377), and joining straight into a team's chat (376). The description, keywords, promotional text, and review notes stay as 1.3's.

```
Your schedule: what's next on every team, on the Teams screen.

• Your schedule: under your teams, the next events across every team and group you're on, each naming its team, with Going, Maybe, and Not going right there. See all opens the whole list, past events, and the calendar
• A team's schedule shows only that team's events. All my teams is gone from its filter, since Your schedule covers it
• Each team's bell shows only that team's notifications. The bell on Teams still has every team's, and a team's back arrow shows a dot when another team has something new
• Joining a team takes you straight into its chat. Claim or add your player later, from the Team tab
```

**Promotional text** (170 characters; can change without a new version):

```
Free for every team, with no ads. Chat with the team, schedule games and practices, see who's coming for every player, and keep files and plays in one place.
```

**Description** (4,000 characters; for 1.2, so it names Open Field's color schemes and Dues, which 1.1 doesn't have; the scheme list says True Royal since #125, 2026-11-29, which App Store Connect's 1.4.7 and 1.4.8 don't have: their text says Royal & Yellow, #117's name, so paste this with 1.4.9. 1.4.6, live from 2026-11-28, said Royal & Gold and started "Battleplan", as 1.4.5 did; 1.4.7 brought the app's own name written BattlePlan, #120, here and in the review notes, with the screenshots in the new coral):

```
BattlePlan is team chat and scheduling for sports teams, free for every team and with no ads. Coaches, players, and parents get the whole team in one app: the chat, the schedule, who's coming, and the team's files.

TEAM CHAT
• Photos, reactions, replies, @mentions, and pinned messages
• Every photo shared in the chat, in one place
• Search the chat for any message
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
• Start a new season from a team, bringing along the players, parents, and coaches you pick
• Groups for anything that isn't a team, with the same chat, schedule, and RSVPs

MAKE IT YOURS
• Twelve color schemes, from Black and Army green to Sky Blue, Navy Steel, True Royal, and Sugar Rush
• Pick the scheme you see for each team, and a default
• Pick your icon: a photo, or your initials on a color
• Coaches pick the chat's message color and background
• Your own time zone, which stays put when you travel

SAFE AND PRIVATE
• Teams are invite-only, by link, QR code, or code
• Report and block anyone, and a language filter on every team
• Accounts are for adults 18 and older
• No ads, and we never sell your data

Sign in with Apple or Google.
```

**Keywords** (100 characters; the name and subtitle already count, so they aren't repeated):

```
coach,sports,roster,attendance,practice,league,parents,baseball,softball,soccer,basketball,football
```

| Field | Value |
|---|---|
| Support URL | `https://getbattleplan.app/support` |
| Marketing URL | `https://getbattleplan.app` |
| Privacy Policy URL | `https://getbattleplan.app/privacy` |

**Screenshots**, in their file order:

| Folder | Display | Size | Screens |
|---|---|---|---|
| `store/app-store/iphone-6.9/` | iPhone 6.9-inch | 1320 × 2868 | group chat, schedule, an event's RSVPs, a play, documents, roster, Dues |
| `store/app-store/iphone-6.3/` | iPhone 6.3-inch, only if App Store Connect asks for it | 1206 × 2622 | the same seven, scaled down |
| `store/app-store/ipad-13/` | iPad 13-inch | 2064 × 2752 | group chat, schedule, an event's RSVPs, a play, documents, Dues |

They're captures of the app in Boot Camp Mix's Black, the scheme for anyone who hasn't picked one, in Noir's look (#151), with the Plays board drawn as the mockup draws it (#87), with the candy finish (sprinkles on the headers, twinkles on the good news) and Team Shirt's lettering (#104: bubbly titles, the stencil only on tags and stamps, Lato for the rest), retaken on the evening of 2026-12-06 Central (ROADMAP task 565, the owner's request: "update all the screenshots for the landing page and for the app stores.") from a build of `fda8668b`, version 1.5.6, so they show the app as it is now: Black in Noir's look, the message box's emoji button (#170), the addresses on the schedule's cards and the event's own address row (#163, #164), and Who's going's last initials (#173). None of them shows the logo, which only the sign-in screen draws, so they stand with Bubble Tank (#174). They were seeded and browsed in `Asia/Dhaka`, where it was Monday morning, so the week reads as the seed means it to (practice Wednesday, the game Saturday), and the iPad's status bar reads Mon Dec 7, set with `xcrun simctl status_bar <iPad> override --time 2026-12-07T15:41:00.000Z` (an ISO time with milliseconds sets the date too, shown in the Mac's zone). The set before it (2026-11-28, task 496, from `7f33aea`, version 1.4.7) had Black's look from before #151, with #121's coral trim and yellow for games, send and alerts, seeded in Central time with the scratch seed's days moved two on (the set of 2026-11-27, task 480, from `8628e87`, had Black's old yellow and red). The screens and framing are the set of 2026-11-23's (task 469, owner's go then: "yes, retake the store and website screenshots"), in the iOS Simulator (iPhone 18 Pro Max and iPad Pro 13-inch (M5)) against the Firebase emulators, with the seed data plus the sample players, events, documents, and photos `tools/seed/store-shots.ts` adds (no real people). The chat is the seeded group Saturday Run Club's (the owner's request 2026-11-06: only messages and a small photo, no events or polls), framed on the iPhone so no message is cut off at the top: it starts at Monica's reply, about 140 points up from the latest messages, dragged there slowly (a touch path that rests before it lifts, so the list doesn't coast). The event shows each player who answered on their own row. The roster is Cyclone's; the rest is Thunder's, the schedule on both devices Thunder's own. The play is Thunder's Relay home, opened from Saved plays (the Plays tab opens on a blank board). The last shot of each set, added 2026-11-07 since Dues is 1.2's headline feature, is Thunder's Dues as the coach (the Team tab → Dues): what's owed in all, paid, and left, Who owes what, the tournament fee and the uniforms with one share partly paid, and How to pay. It must come from the iPhone and iPad app, whose How to pay has Copy but no Open (store checklist, Store payment rules); the web app and Android have Open too. Retake them when the screens they show change: start the emulators fresh (restart rather than clearing), then run `npm --prefix tools/seed run seed` and `npm --prefix tools/seed run store-shots` (`-- --ipad` changes only Thunder's chat, which no shot shows, so one run serves both devices); build from a scratch copy with `bannerLabel` returning null (as website/README.md describes), and reinstall the app after re-seeding so its offline cache has no old messages; set the Simulator's status bar to 9:41 with full bars, and the iPad to Full Screen Apps so its status bar shows no app name; sign in as `coach@example.com`; and capture with `xcrun simctl io <device> screenshot`. After `store-shots` the coach lands in Saturday Run Club's chat, so take that first, then switch to Thunder (and to Cyclone for the roster). Take each set before midnight on the day it was seeded, since the seed's dates are relative to that day. The iPhone captures have a black speck, 4 × 4 with its shadow, in the top-left corner to paint over with the page color. Save them as JPEG at quality 90 (`sips -s format jpeg -s formatOptions 90`), and the 6.3-inch set as the 6.9-inch captures scaled to 1206 × 2622. Launch the app with `simctl launch` after the Home button, not from another app, or the status bar shows a ◀ back link to that app; a tap that misses is usually the first one after a launch, or one sent while the keyboard moves the page, so look before the next. A set taken at night can't use the seed as it is, since its chat times are counted back from the moment it runs: seed from a scratch copy of `tools/seed` in a zone where it's morning (its teams' and events' `timeZone`, and the `TZ` it runs under), and set the coach's `users.timeZone` to that zone through the emulator's REST API, so the Simulator, which keeps the Mac's clock, shows every time in it (SET-7). 2026-11-27's set was seeded so, on a Friday morning in `Europe/Berlin`, with the seed's event days three on, so the week reads as a Monday's seed does (practice Wednesday, the game Saturday). The iOS "Save Password?" sheet comes up after signing in: Not Now.

## App Review information (store checklist 1.14, 1.17, 3.8)

- **Sign-in required:** yes. Use the demo account from task 132 (made on prod; its password goes only in App Store Connect's sign-in fields, never in this repo).
- **Contact:** your name, phone, and `support@getbattleplan.app`.
- **Notes.** The demo login (`appreview@getbattleplan.app`, made on prod by `tools/seed/demo.ts --write-to-prod`; its password is only in App Store Connect and 1Password) works in the iPhone app once Universal Links are on (task 110): a tapped `getbattleplan.app/emaillogin` link opens the app's email sign-in, but a link typed into Safari opens the web app instead.

```
BattlePlan is team chat and scheduling for sports teams. Teams are invite-only, so the demo account above already owns a team with players, events, chat, a poll, documents, and a play, and you can sign in with it directly.

How to get in:
• Sign in with Apple or Google on the sign-in screen, then join the demo team with code [the demo team's code, kept only in App Store Connect] (Join a team).
• Or use the demo account above. Email sign-in isn't on the sign-in screen, which offers Apple and Google; it's at getbattleplan.app/emaillogin. On the device, paste that address into Notes and tap it, and the app opens its email sign-in.

Where things are:
• Report: press and hold someone's message, then Report.
• Block: press and hold their message and choose Block, or tap their photo to open their page and use the menu at the top (Block, Report).
• Delete account: Profile (the tab at the bottom of the Teams screen; from a team, tap the back arrow at the top left first), then Settings, then Delete account. Accounts that use Sign in with Apple sign in with Apple once more, and the app revokes Apple's tokens before deleting.
• A language filter is on for every team.
• Dues (in a team, the Team tab at the bottom, then Dues; what admins do is under Manage dues, at the top of that page and in Team settings): team admins record what players owe the team for real-world things like uniforms and league fees, and what each one has paid, all at once or a part at a time. BattlePlan takes no payments, sells nothing, takes no share, and holds no money, and paying unlocks nothing in the app. Admins and coaches can list the team's own payment usernames under How to pay; the iPhone and iPad app only lets people copy them and never opens a payment app. Members pay the team directly, outside the app, for goods and services used outside it (guideline 3.1.3(e)).

Accounts are for adults 18 and older. Kids don't have accounts: parents and guardians answer for them.
```
