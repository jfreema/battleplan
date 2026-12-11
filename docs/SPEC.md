# BattlePlan — Product Spec

| | |
|---|---|
| **Status** | Draft v0.3 |
| **Owner** | Jared Freeman |
| **Last updated** | 2026-11-12 |
| **Companion doc** | [ARCHITECTURE.md](ARCHITECTURE.md): how it's built ("ARCH §n" below) |

---

## 1. Overview

BattlePlan is a messaging and scheduling app for sports teams, doing in one app what **GroupMe** (chat) and **TeamReach** (schedules and RSVPs) do. It runs on **iOS, Android, and the web**.

**How it's organized:**

- Any coach or manager can create a **team**. Each team has its own members, admins, chat, schedule, and documents.
- People can belong to many teams and switch between them.
- **Every account belongs to an adult (18+).** Every team has a roster of **players**. A member can be a player themselves, or a parent or guardian who answers for a player who doesn't use the app, such as a kid (§6.3).
- Platform **super admins** ("God admins") oversee every team.

**Rollout.** Go-live happens in phases, web first (§9). Phase 1 is the website and the web app in desktop and phone browsers. The iPhone and iPad app follows in Phase 4 and the Android app in Phase 5. Our own team uses it first. Then sign-up opens to any team, and every team is **invite-only**.

### Glossary

| Term | Meaning |
|---|---|
| **Team** | A group of people with its own chat, schedule, and documents. Stored as a `group` (ARCH §1). |
| **Member** | A person with an account who belongs to a team |
| **Team admin** | A member who manages the team: a coach, manager, or team parent |
| **Owner** | The one admin per team who created it, or was given it |
| **Super admin** | A platform operator who can see and manage every team and user (the "God admin") |
| **Added account** | An account created by an admin before the person first signs in (the "local account") |
| **Player** | Someone on a team's roster, with a name and jersey number. A member can be a player ("I am this player"). Players that others answer for, such as kids, never have accounts. |
| **Guardian** | A member linked to a player as their parent or guardian, who answers RSVPs for that player |
| **Player link** | How a member is linked to a player: as the player (`self`) or as a guardian. A member claims a player, and a team admin approves (§6.3). |
| **Storage limit** | How much a team can store in photos and files: 200 MB unless a super admin gives it its own limit (STORE-1, STORE-6) |

### Release tags

| Tag | Meaning |
|---|---|
| **MVP** | Needed to launch (on the web at Phase 1; in the native apps at Phases 4 and 5) |
| **v1.1** | Next, after the MVP. The web parts are built before the Phase 1 go-live (ROADMAP). |
| **Later** | Backlog |

### MVP success criteria

- Our team moves completely off GroupMe and TeamReach.
- A new coach can sign up, create a team, and have members chatting **within 10 minutes**, without help.
- A coach can paste in a roster of players with their emails or their parents' emails, then see per-player RSVP counts for the next practice.
- Every MVP feature works in desktop and phone browsers at Phase 1, and the same on iOS and Android once they ship in Phases 4 and 5 (§4).
- Push notifications typically arrive **within 5 seconds**.
- The monthly bill stays within the cost model (ARCH §10).

---

## 2. Requirements coverage

### 2.1 Stated requirements

| # | Requirement | Where it's covered |
|---|---|---|
| 1 | App name: BattlePlan | §7.1; ARCH §5.7 (app IDs) |
| 2 | Built in Flutter and Dart in VS Code | ARCH §4, §5, §8 |
| 3 | Deployed to Firebase | ARCH §4 ("Deployed to Firebase, precisely"), §9 |
| 4 | Firebase NoSQL now; Cloud SQL later if usage justifies it | ARCH §6.2, §10, §12 |
| 5 | iOS, Android, and web, fully functional and consistent | §4; web in Phase 1, iOS in Phase 4, Android in Phase 5 (§9) |
| 6 | Group messaging | §6.5 (CHAT) |
| 7 | Push notifications | §6.9 (NOTIF); ARCH §6.5 |
| 8 | Polls in group messaging | §6.6 (POLL) |
| 9 | Scheduling events with going / not going | §6.7 (SCHED-3 to SCHED-5); PLAYER-6 |
| 10 | Sign in with Google, Apple, or email, on top of local accounts that admins can add | AUTH-1 (Apple in Phase 3), AUTH-6 to AUTH-8, AUTH-12; ARCH §6.1 |
| 11 | Password reset by email | AUTH-4 |
| 12 | Email invites | INV-4 |
| 13 | Shareable invite links and QR codes | INV-1 to INV-3, INV-6, INV-7 |
| 14 | Light mode and dark mode | SET-2; §7.4 (Boot Camp Mix's twelve color schemes) |
| 15 | God admin panel for managing all teams | §6.11 (ADMIN) |
| 16 | Admins in each team | §3; TEAM-4 |
| 17 | Admins can delete messages | CHAT-8 |
| 18 | 👍 ❤️ 👎 😂 reactions on messages | CHAT-6 |
| 19 | Modern, clean UI | §7 |
| 20 | Bottom tabs: Chat, Schedule, Documents, Plays | §5.3 |
| 21 | Many sports teams, each with its own members, chat, and schedule | TEAM-1, TEAM-2, SCHED-2, §5.2; ARCH §1, §3 |
| 22 | Youth players don't use the app; their adult parents and guardians do (adult players can be members themselves) | AUTH-5, §6.3 (PLAYER), SAFE-6; ARCH §1 |
| 23 | Parent/guardian → player relationships, so parents RSVP for their child, not themselves | §6.3 (PLAYER-1 to PLAYER-6), on every team; ARCH §6.2 |
| 24 | One RSVP per event and player, so two parents can't create conflicting records | PLAYER-6; ARCH §6.2 |
| 25 | Multiple teams per person | TEAM-2 |
| 26 | Switching between teams | §5.2, TEAM-2 |
| 27 | BattlePlan profiles separate from Google and Apple identities | AUTH-12; ARCH §6.1 |
| 28 | Admin-created accounts set up by email; admins never know passwords | AUTH-6; ARCH §6.1 |
| 29 | Safe linking between Google, Apple, and email sign-ins | AUTH-7, AUTH-8; ARCH §6.1 |
| 30 | Unread message counts | CHAT-9 |
| 31 | Message pagination | CHAT-1; ARCH §5.3 |
| 32 | Reply to a message | CHAT-13 |
| 33 | In-app notification center | NOTIF-11; ARCH §6.5 |
| 34 | Per-team notification and mute settings | NOTIF-3 |
| 35 | Rate limiting and abuse controls | SAFE-5; ARCH §6.9 |
| 36 | Account deletion | AUTH-10, LEGAL-3 |
| 37 | Firestore cost-efficiency rules | ENG-5; ARCH §10.2 |
| 38 | No Firebase Dynamic Links: HTTPS URLs with Universal Links and App Links | INV-9, ENG-6; ARCH §6.6 |
| 39 | SQL-shaped Firestore model without deep nesting | ENG-3; ARCH §6.2, §12 |
| 40 | Firebase calls only in the data/repository layer | ENG-1; ARCH §5.2 |
| 41 | No architectural spaghetti | ENG-2, ENG-4; ARCH §5.2, §6.4 |

### 2.2 Additions in this spec

| Addition | Why |
|---|---|
| Photos in chat (CHAT-3) | Core to GroupMe; teams share game photos constantly |
| "Maybe" RSVP, reminders, repeating events, time zones, add to calendar, game details (SCHED) | What makes TeamReach useful for weekly practices and away games |
| "Your schedule" on Teams (SCHED-2) | Parents and players on several teams need one calendar |
| Unread indicators and offline support (CHAT-4, CHAT-9) | Expected in any chat app |
| Report, block, and Terms acceptance (SAFE) | **Required** by the App Store for apps with user content |
| In-app account deletion (AUTH-10) | **Required** by the App Store and Google Play |
| One team type with players on every team: members claim a player as themselves or as a guardian, members propose players, and admins approve (§6.3) | Kids don't use the app, but coaches still need to know which *players* are coming, not which parents answered. Adult teams work the same way, with each player answering for themselves. |
| Adults-only accounts, 18+ (AUTH-5) | Matches who actually uses the app, and keeps us from collecting data from children |
| Pasted rosters with setup emails (TEAM-7) | Turns "admins can add local accounts" into a fast way for coaches to load a team |
| Spam controls, storage quotas, team suspension (SAFE-5, ADMIN-3) | Needed once anyone can create a team |
| Audit log (ADMIN-6) | Accountability for admin deletions and other admin actions |
| Forced app update (ARCH §9) | Lets us retire old app versions safely, including during a future SQL move |
| Privacy Policy, Terms, store disclosures (LEGAL) | **Required** to publish |
| Accessibility and translation-ready text (§7.6, §7.7) | Good practice, and cheap if done from the start |
| An explainer website at `getbattleplan.app`, with the web app at `/app` (§4.3) | A place to explain BattlePlan, host the legal pages, and send people to the stores or the web app |
| Everything free with no ads, and a 200 MB storage limit per team with a Media section to free space (§6.14, [PLANS.md](PLANS.md)) | Keeps adoption easy while capping what one team can cost (Q4); ads may come once adoption justifies them |
| Direct messages and a page for each person (CHAT-19, TEAM-15) | The owner's request (2026-10-16): coaches and parents message one to one, as they did in GroupMe, and see who's who across the teams they share |

---

## 3. Roles and permissions

| Role | Who |
|---|---|
| **Member** | Anyone on the team |
| **Guardian** | A member linked to one or more players as their parent or guardian, who answers RSVPs for them |
| **Player (member)** | A member linked to a player as themselves ("I am this player"), who answers RSVPs on that player's row, never as themselves (admins included) |
| **Play maker** | A member the team's admins let draw, save, change, and delete the team's plays (BOARD-4, #63): an assistant coach or a captain who shouldn't manage the team. Not a role of its own: a switch on their card, beside Coach |
| **Team admin** | Manages the team: coaches, managers, team parents |
| **Owner** | The admin who created the team, or was given it. Exactly one per team. |
| **Treasurer** | Someone the owner lets see the team's ledger (LEDGER-2), at **Read** or **Read and write**, with what's unpaid across every due as one figure, never whose it is (LEDGER-1). Not a role anyone else sees: no tag on the Team card or the roster, and only the owner sees who they are |
| **Dues Admin** | Someone the owner lets run the team's dues without making them an admin (DUES-6): they see who owes what, add, change and delete dues, record payments, waive them, and set how to pay, as admins do. Not a role anyone else sees: no tag on the Team card or the roster, and only the owner sees who they are |
| **Super admin** | Runs the platform. Can see and manage every team and user. |
| **Signed-out visitor** | Sees only the sign-in screens and a team's invite preview |

**Permission matrix.** "Setting" means the action is controlled by a per-team permission toggle (TEAM-5), shown with its default.

| Action | Member | Team admin | Owner | Super admin |
|---|:-:|:-:|:-:|:-:|
| Read the team's chat, schedule, documents, members | ✓ | ✓ | ✓ | ✓ any team |
| Send messages and photos, react, vote; RSVP for self | ✓ | ✓ | ✓ | in teams they've joined |
| Delete own messages | ✓ | ✓ | ✓ | ✓ |
| Share your own phone and email with the team (TEAM-10) | ✓ | ✓ | ✓ | in teams they've joined |
| **Delete anyone's message** | — | ✓ | ✓ | ✓ |
| Mention people with @ (CHAT-14) | ✓ | ✓ | ✓ | in teams they've joined |
| Message someone you share a team with, one to one (CHAT-19) | ✓ | ✓ | ✓ | on teams they've joined |
| Read a direct conversation (CHAT-19) | their own | their own | their own | their own; others' only what's reported (SAFE-1) |
| Mention @everyone; send announcements; pin messages (CHAT-14, CHAT-15) | — | ✓ | ✓ | pin any team; others in teams they've joined |
| Create polls | setting (on) | ✓ | ✓ | in teams they've joined |
| Close any poll | — | ✓ | ✓ | ✓ |
| Create events | setting (off) | ✓ | ✓ | ✓ |
| Edit, cancel, or delete events | own only | ✓ | ✓ | ✓ |
| RSVP for your linked players (as the player or a guardian) | approved links | ✓ | ✓ | ✓ |
| RSVP for any member or player | — | ✓ | ✓ | ✓ |
| Volunteer for an open assignment, or drop out of your own (SCHED-15) | ✓ | ✓ | ✓ | in teams they've joined |
| Add, edit, and remove assignments; assign anyone on the team (SCHED-15) | — | ✓ | ✓ | ✓ |
| See what you owe, or your players owe, what's been paid, and how to pay (DUES-2, DUES-3) | ✓ | ✓ | ✓ | ✓ any team |
| Add, edit, and delete dues; record what each person paid, in full or a part at a time; waive it; see who owes what; set how to pay (DUES-1 to DUES-3, DUES-5) | Dues Admins (a team's coaches set how to pay) | ✓ | ✓ | ✓ |
| Make someone a Dues Admin, or take it away (DUES-6) | — | — | ✓ | ✓ |
| See the team's ledger, with what's unpaid across every due, and export it (LEDGER-1, LEDGER-6) | Read and Read and write treasurers | treasurers | ✓ | ✓ read, never said in the app |
| Add, edit, and remove ledger entries; add dues payments to it (LEDGER-3, LEDGER-5) | Read and write treasurers | Read and write treasurers | ✓ | — |
| Add treasurers, change their level, or take it away (LEDGER-2) | — | — | ✓ | ✓ |
| Claim a player ("I am this player" or parent/guardian) | needs admin approval | ✓ at once | ✓ at once | at once, in teams they've joined |
| Add players | pending until an admin approves | ✓ | ✓ | ✓ |
| Add a guardian to a player | players they're linked to (as the player or a guardian) | ✓ | ✓ | ✓ |
| Remove player links; approve or decline claims and pending players | their own link only | ✓ | ✓ | ✓ |
| See and edit a player's details: date of birth, emergency contacts, notes (PLAYER-12) | players they're linked to | ✓ | ✓ | see only |
| Upload documents and add links | setting (on) | ✓ | ✓ | in teams they've joined |
| Delete any document; pin documents | — | ✓ | ✓ | ✓ |
| Share the invite link, QR, or code; send email invites | setting (on) | ✓ | ✓ | ✓ |
| Add people by email (creates accounts) | — | ✓ | ✓ | ✓ |
| Reset or revoke invite links | — | ✓ | ✓ | ✓ |
| Remove members | — | non-admins | ✓ | ✓ |
| Make someone an admin | — | ✓ | ✓ | ✓ |
| Draw, save, change, and delete the team's plays (BOARD-2, BOARD-4) | play makers | ✓ | ✓ | ✓ |
| Make someone a play maker, or stop (#63) | — | ✓ | ✓ | ✓ |
| Remove someone's admin role | — | — | ✓ | ✓ |
| Edit team profile and settings | — | ✓ | ✓ | ✓ |
| Turn Dues or the ledger on or off (TEAM-17) | — | ✓ | ✓ | ✓ |
| See and act on reports in the team | — | ✓ | ✓ | ✓ |
| Transfer ownership | — | — | ✓ | ✓ |
| Archive or delete the team | — | — | ✓ | ✓ |
| Start a new season from the team (TEAM-16) | — | — | ✓ | — |
| Leave the team | ✓ | ✓ | after transferring | — |
| See all teams and users; suspend teams; disable users; create users anywhere | — | — | — | ✓ |
| Grant or revoke super admin | — | — | — | ✓ |
| See storage used; delete photos and files in Media (STORE-2, STORE-5) | — | ✓ | ✓ | ✓ |
| Raise or lower a team's storage limit (STORE-6) | — | — | — | ✓ |

These rules are enforced on the server (Firestore rules and Functions), never only in the UI. The matrix is the source of truth if the backend ever moves to SQL (ARCH §12.2).

---

## 4. Platforms and parity

### 4.1 Supported platforms

| Platform | Minimum | Distribution | Goes live |
|---|---|---|---|
| Web, desktop and mobile | Latest two versions of Chrome, Edge, Firefox, Safari | Firebase Hosting at **`getbattleplan.app/app`**, linked from the website (§4.3). Installable as a home-screen app (PWA). | Phase 1 |
| iPhone and iPad | iOS 15 | App Store | Phase 4 |
| Android phones and tablets | Android 8.0 (API 26) | Google Play | Phase 5 |

**Phase 1 ships the web only.** The iOS and Android apps keep building and passing their tests in CI, but they reach the stores only in Phases 4 and 5 (§9). Until then, iPhone and Android users use the web app in their phone's browser or from their home screen.

### 4.3 The website (WEB)

`getbattleplan.app` is a small explainer website; the web app lives under it at **`getbattleplan.app/app`**. The site's source is the `website/` folder in the repo (ARCH §5.1, §6.6).

- **WEB-1 · MVP · Landing page.** In few words, what BattlePlan is, for groups and sports teams (group chat, schedule and RSVPs, polls, documents, Your schedule across every team, the coach's whiteboard, players and guardians, dues, and switching from other apps; Dues sits below Plays and Players first, owner's request 2026-11-07), that it's free with no ads, a short FAQ, screenshots in all five color schemes, and clear ways in: **Get Started** (the web app's sign-up page, `/app/sign-up`) and **Login** (`/app`), and the stores' badges, Apple's **Download on the App Store** and Google's **Get it on Google Play** (since #126, 2026-11-29: 'Update the landing page so that it has a link to the Google play store instead of the testing link.'), each with its credit line, as their guidelines ask. Ends with a **Donate to Support This Project** button linking to Jared's Venmo (`https://venmo.com/u/Jared-D-Freeman`), with the handle shown below it. Support is voluntary and unlocks nothing. The Team chat screen's screenshot is a baseball team's chat as its coach sees it: only messages and one small photo, with no events or polls (owner's request 2026-11-07: "On the landing page there's screenshot of the group chat but it's too generic. Replace it with one about baseball from the perspective of a team chat."). The hero shows the fan of five phones from the Facebook cover, one in each color scheme, with the coach's whiteboard in front, a schedule and a team chat on either side of it, and a group chat and a poll at the ends (owner's request 2026-11-07: "on the landing page use the multi-screenshot image that we used for the facebook background image. the one that has plays and messages."). Picking a color scheme brings that scheme's phone to the front, the others turning around it in the fan's order (owner's request 2026-11-07: "at the top of the page, selecting a color used to change which screen shot was at the front of the image of all the color schemes. they no longer rotate out when you change colors. can you fix that?"). The Light blue phone is Cyclone's team chat, only messages and one post of the owner's two team photos side by side, like the Group chat tile's (owner's request 2026-11-07: "use the images i gave you to turn the light blue screen shot into a screenshot of a Cyclone team chat. should be able to re-use what you did further down the page where you showed a screen shot of the group chat."); the photos show players, so they're never committed to the repo. Beside it, seven feature pages written for what people search for (owner's request 2026-11-09: "find a good SEO skill and use that to give the battleplan landing page good SEO for things like team chat, team messaging, group messaging, baseball team play whiteboard, and things that will help direct potential customers to the site."; [SEO.md](SEO.md)): `/team-chat`, `/baseball-whiteboard`, `/team-schedule`, `/team-dues`, `/groups`, `/teamsnap-alternative`, and `/groupme-alternative`, each with real detail and screenshots from the app, an FAQ, **Get Started**, and both stores' badges (Google's since #126), linked from the landing page, `/switch`, and every footer. The landing page was redone shorter on 2026-11-12 (owner's request: "make a cooler, cleaner, more polished, less wordy, and less AI looking version of the landing page. You can re-imagine the page to accomplish the goal. Let's push it to dev and see if I like it. If i do i will push it to prod if i dont we'll roll it back."): the hero; a strip of five screens (Team chat, Schedule and RSVPs, Polls, Documents, and the schedule across every team); Plays, Players first, and Dues, each a title, a line or two, and a phone rising out of a candy panel; switching in one line; seven questions; and **Free for every team** with **Get Started**. No eyebrows over every section, no chips, no tiles of numbers. Later the same day it was sharpened (owner's request: "i liked the color picker better the way it was before. bring back the color list to choose from so its more obvious what the buttons do. go ahead and try to spruce the page up a bit and make it look less AI generated, make it look more polished and cooler."): the picker is a named chip for each scheme again, and the page is five numbered plays (Team chat, Schedule, the whiteboard, Dues, Switching) joined by dashed routes, each a short title, a line or two, and real screens; the Schedule play shows Your schedule on Teams (SCHED-2), not All my teams.
- **WEB-2 · MVP · Support and legal pages.** `/privacy`, `/terms`, and `/delete-account` (LEGAL-1, LEGAL-3), and `/support` with the support email. These are the URLs the store listings and Firebase settings use.
- **WEB-3 · MVP · The web app at `/app`.** The Flutter web app is served under `/app/` and linked from every page of the site. Signed-in people who open `/app` go straight to their teams.
- **WEB-4 · MVP · Short links still work.** Invite links and QR codes keep the short form `getbattleplan.app/join/K7XP-M2QR`. With the app installed they open it; otherwise the browser lands in the web app's join page under `/app`. Email and notification links also open the app if installed, or the web app. So does email sign-in's address, `getbattleplan.app/emaillogin` (AUTH-2).
- **WEB-5 · MVP · Fast and plain.** Static pages with no ads, no tracking, and no cookie banner needed; the app's Boot Camp Mix look (§7.4) in Army green (#118, owner's request 2026-11-27: "i like the way the theme picker is layed out. let's make the army green one the default theme for now. dont change the order theyre displayed on the site, just have the army green one selected by default. it should clear for a user on the website after a while and not persist for more than a day if possible."; in Black, the app's default then, until then; the app's default doesn't change), or whichever of the twelve the visitor taps in the landing page's color schemes band (#111, owner's request 2026-11-27: "What if clicking on the color scheme changed the entire website's color scheme to that scheme? would that be too hard? i am not saying that the images and screenshots should change."; every page then takes that scheme's colors from the app's own palettes, the pick is kept in that browser only and for a day at most, after which the site is Army green again (#118), the band's order stays as it was with the scheme in use marked, and the screenshots stay as they are) (Camo HQ, #94, owner's pick 2026-11-23: "put option A - Camo HQ in place."): outlined titles in Lilita One, caption tags in the stencil, panels with ink edges and hard shadows, candy push buttons on a lip, and camouflage under the heroes (True Royal's, Black's and Graphite's are plain, as their headers are in the app, #117 and #151); every scheme's colors are the app's, so in Army green (and in Black and Graphite, until they took Noir's and Nightfall's looks, #151) the website's trim (tags, buttons, the starburst, links, the word BattlePlan in the heading) is coral, the logo's, and its red face (the closing slab, a card's stripe) is yellow (#121, owner's go 2026-11-27 on seeing it mocked up: "Go ahead make the change from yellow to coral. Where it was previously red change it to yellow.", and for the app's schemes the same evening), with the landing page's hero showing the app on three phones, a team chat with no poll in front (owner's note 2026-11-27: "on the screenshots on the website, the chat screen without polls should be the most prominent screenshot."), and the app in each of the twelve schemes, the top of the schedule with its name under it (#110, owner's request 2026-11-27: "I dont like the color scheme section of the website that is just dog tags. Do something where the screenshots you already made (attached) are used to show all 12 color schemes."; dog tags in each scheme's colors before), and no script but that one small one of its own (`scheme.js`), without which the site is Army green and the band's pictures are plain pictures; the app's own fonts (Team Shirt, #104), Lilita One for titles, Battleplan Sans (Lato: Regular to read, Bold for labels, Black for buttons) and Battleplan Stencil for stamped lettering only, served from the site itself, not Google Fonts (LEGAL-2); readable on every phone, tablet, and computer from 320 px wide, iPhone safe areas included, and WCAG 2 AA; indexed by search engines and open to AI crawlers, with a title, description, Open Graph tags, structured data (JSON-LD: the organization, the site, the app, and the FAQ on the landing page; the page, its breadcrumbs, and its FAQ on each feature page, every FAQ repeated word for word), a sitemap, and `llms.txt`, while `/app` and the whole dev site aren't indexed.

### 4.2 The parity rule

- **From Phase 4 on**, every feature ships on every live platform **in the same release**, with the same behavior, layout, and wording: iOS and the web from Phase 4, and Android too from Phase 5.
- A feature is done only after it's been tested on:
  - an iPhone (from Phase 4);
  - an Android phone (from Phase 5);
  - a desktop browser;
  - a phone browser: Safari on an iPhone and Chrome on an Android phone. Until Phase 4 this is the only phone test, so it covers every flow, not just joining.
- Differences are allowed only where the platform forces them:

| Capability | iOS | Android | Web |
|---|---|---|---|
| Push notifications | Yes | Yes | Yes, after browser permission. On iPhone/iPad, only once added to the Home Screen. |
| Sign in with Apple (from Phase 3) | Native sheet | Web sign-in flow | Popup |
| Scan a QR code | Camera | Camera | Camera, with browser permission |
| Add photos | Library or camera | Library or camera | File picker, drag and drop, or paste |
| Add to calendar | Calendar sheet | Calendar app | Downloads an .ics file |
| Share | Share sheet | Share sheet | Web Share where supported, otherwise copy link |
| Invite links | Open the app (Universal Links) | Open the app (App Links) | Open the site |
| Save files | Files or Photos | Downloads | Browser download |
| Haptics | Yes | Yes | — |
| Dues' How to pay (DUES-3) | Copy only: a precaution, not a store rule ([Store payment rules](STORE-CHECKLIST.md#store-payment-rules)) | Copy, or open Venmo and Cash App | Copy, or open Venmo and Cash App |
| Keyboard | — | — | Enter sends, Shift+Enter new line, Esc closes, Ctrl/⌘+K opens the team switcher |
| Offline | Full offline cache | Full offline cache | Offline cache in the browser (lost if site data is cleared) |

---

## 5. Navigation and layout

### 5.1 App map

```
Sign in
 ├─ First time → Profile setup (name, photo, 18+ confirmation, terms)
 ├─ The top: tabs Teams ⌂ | Messages ✉ | Profile (rail on wide screens: Super Admin Panel** at its foot)
 │    ├─ Teams:    your teams (each opens where you left it) · Your schedule
 │    │            (what's next across them, and See all) · Join a Team or
 │    │            Group · Create a Team · Create a Group · Default color
 │    │            scheme · About · Super Admin Panel** · bell
 │    │            (no team yet: a welcome with Join first, then Create)
 │    ├─ Messages: your direct conversations → one of them (CHAT-19) · New message
 │    └─ Profile:  Your icon · Name · Phone number · Time zone ·
 │                 Notifications · Color scheme · Settings ·
 │                 Super Admin Panel** · Sign out
 │                                                       (** super admins)
 └─ Team view (the app opens where you left it: the last team and tab, or Teams)
      ├─ Header:     ‹ back to Teams ("‹ Teams" on wide screens; a dot while other teams have news: unread messages or notifications) · team switcher ▾ · Super Admin Panel** · Messages ✉ · this team's notification bell · Team settings ⚙
      │              (wide screens: Teams, Profile and Super Admin Panel** at the foot of the rail instead)
      ├─ Messages: over the team, back to it by name (CHAT-19)
      ├─ A person:   their page, from their photo in chat or the Team tab (TEAM-15)
      ├─ Tabs:       Chat | Schedule | Documents | Plays | Team (a group: Chat | Schedule | Documents | People)
      │    └─ Team:  the team's card with Invite, Dues, and Ledger (its owner and treasurers) · the roster, with + to add players
      └─ Team settings (⚙): the team · Just for you: Notifications for this team · Color scheme ·
                     Calendar link · Leave Team (→ its page, TEAM-8) ·
                     For admins*: Admin settings · Media · Reports · Import    (* admins)
```

- **The top** (owner's request 2026-10-27). **Teams**, **Messages** and **Profile**, with tabs at the bottom on phones and a rail on wide screens. Messages, an envelope, sits between the other two (#155, owner's request 2026-12-05: "make the Messages a primary icon at the bottom when the user is, inbetween Teams and Profile - at the home screen that shows the list of groups/teams. the way it currently is when the user is inside a group/team is fine. I do want "Messages" to be renamed to "Private Messages" unless that's a bad idea"; named Messages again the same day, #160, owner: "Change "Private Messages" back to just "Messages"."); it was an envelope in the Teams header, beside the bell, which is gone from there. Its tab counts the conversations with unread messages, as a team's Chat tab counts its own, and screen readers hear "Messages, 1 unread, Tab 2 of 3". Its page has the top's bar, as Teams and Profile do, with no back, and **New message** over the bar. A team's header keeps its envelope, which opens Messages over the team as before. The three labels fit the bar at its usual size, even on a 320-point phone; at larger text sizes they step down together, as the Tabs bullet below says. A direct conversation is read only by its two people, never by a team's admins or a super admin (SAFE-1 aside: what's reported). Teams' icon is a house, the top of the app, and the welcome on an empty Teams has it too; a team's Team tab keeps its three people, so Teams and Team never look alike (#18, 2026-11-16: both had the three people). Teams lists your teams as cards (logo, name with Team or Group, last message, unread count; the team's next event in the next two weeks, "Next: Practice · Sat 4:00 PM", muted, with a coral dot in front and "· Needs your answer" while someone you answer for hasn't (#43, CHAT-21; no line with nothing coming up or on an archived team, and no buttons: the card stays one target); and for a team's admins, "2 requests waiting" in coral when roster requests wait for them, PLAYER-4, its own 48 px button that opens the team's Team tab while the rest of the card opens the team where you left it, #23), with archived teams under an **Archived** row that expands, then **Your schedule** (SCHED-2): the next five events across your teams and groups as the schedule's cards, and **See all**. Then Join a team and Create a team as plain rows, then **Default color scheme** under a Color scheme label (SET-2), and last **About**, a card under its own label with the version and build ("Version 1.5.4 (build 659)"), "Developed by Jared Freeman", and on the web **Buy Jared a coffee** (#167, owner's request 2026-12-06: "The info about the app version is buried in the admin settings page, which i think most users cant get to? also add an "About" card to the main top-level screen that shows all the teams/groups. it can be at the bottom."). It's the card Admin settings ends with (TEAM-5), which only a team's admins can open; the version, with the commit it was built from, is also in Settings, from Profile. Someone with no team yet sees a welcome with Join, Create, and the color scheme, and no schedule or About (the next bullet). Profile is plain rows: **Your icon** (your photo: add, change, or remove it), **Name** (the name your teams see, changed in a dialog), **Phone number** (the one number you share with any team, SET-1, #157), **Time zone** (SET-7), **Notifications** (Notification settings, SET-3), **Color scheme** (your Default color scheme, naming the one picked, SET-2), **Settings**, the **Super Admin Panel** for super admins, and **Sign out**, the app's one plain Sign out (#28, owner's go 2026-11-16: Notifications sat two levels down, under Settings, and Sign out was on both pages).
- **The welcome: a clear first step** (#21, owner's go 2026-12-06: "now do #21 please"; first suggested 2026-11-01 in a UI review, since it showed Join a Team or Group, Create a Team and Create a Group as three equal plain rows, and said what a group is only inside its form). Someone on no team yet sees the house, "Welcome to BattlePlan" and its line, then **Join a Team or Group** as the page's one main button, in the scheme's coral, with "Got a link or code from your coach? Start here." under it: most new accounts are parents a coach invited. **Create a Team** and **Create a Group** follow, in that order, as outlined buttons, each with a line on what it's for: "For a sports team: players, parents, and Plays." and "No players: everyone answers for themselves." Screen readers hear each button with its line ("Join a Team or Group, Got a link or code from your coach? Start here., button"). An email account not verified yet has its line (AUTH-3) over the Create buttons, which it's about, rather than before Join, which doesn't need it. The Default color scheme stays at the foot, quietly: a small swatch and "Default color scheme · Black" in muted text, with no Color scheme heading or hairlines, opening the same page. Once someone is on a team, Teams keeps Join and Create as plain rows under Your schedule, and the color scheme under its label, as before; so does the team switcher.
- **The Super Admin Panel, one tap away** (owner's request 2026-11-07: "make admin panel easier to get to with fewer steps to get there"). A super admin has an **Super Admin Panel** button, a shield, in the Teams header and in a team's header on every tab, before Messages; on wide screens it's at the foot of the rail instead, on Teams, Profile, and a team's tabs. Profile keeps its row. It opens the panel over the page they were on, so Back comes back there. From a team it took three taps (back to Teams, Profile, Super Admin Panel); now it's one. Nobody else sees any of it: their headers and rail are as they were (§6.11).
- **A team's back arrow** (‹ at the top left of the header) goes to Teams; screen readers and its tooltip say "Back to Teams". On wide screens it reads "‹ Teams", as every other back names where it goes; phones keep the arrow alone, since the team's name needs the room for its two lines (#18). Android's Back in a team goes to Teams too, rather than closing the app: first it closes whatever is over the team (a sheet or dialog, a page opened on top, or a tab's own page such as Saved plays), and while viewing a team as a super admin it goes where the banner's Done does. Back on Messages or Profile goes to Teams, as Android's bottom bars go to their first tab; on Teams it leaves the app. The web's Back follows the browser's history. Inside a tab, on a page with its own back button (Saved plays, a play), the header leaves its arrow out, so only one back shows. Every back is a plain chevron; on a pushed page it's followed by the name of the page it returns to ("‹ Team settings", "‹ Team" on a player card or a person's page opened from the Team tab) when that's known, with the page's title on its own line below. The back row stays at the top; the big title scrolls away with the page, giving its room back (owner's request 2026-11-05: headers that take less room; #14, 2026-11-16), and once it's out of sight the page's name shows small in the back row's middle, where it fits without crowding the back label, with a hairline under the row. Every page opened on top has this one frame, and keeps its rows and text 20 px from the edge (§7.3); where a page keeps to a centered column (on a wide screen or in a side panel), its big title stands at the column's edge, lined up with the rows under it, not at the window's. A long title takes two lines, stepping down in size before it would split a word; one too long even for that ends in "…" on its second line (#16). Team settings goes back into the team by its name ("‹ Thunder"); its pages (Notifications for this team, Calendar link, Media, Reports, Import) go back to "‹ Team settings" ("‹ Group settings" in a group), or name whatever else opened them (Notification settings, Admin settings, the storage warning, the admin panel). Admin settings' Chat look and Team color scheme pages go back to "‹ Admin settings" (#32). A team's bell opens "Notifications" with the team's name as its back; the bell on Teams goes back to "‹ Teams". Notification settings goes back to "‹ Profile", or to "‹ Notifications" from the bell's gear, or to the team's notifications page whose link opened it; the Default color scheme goes back to "‹ Teams" or "‹ Profile". Invite's Email invites and Add people by email go back to "‹ Invite", and a player's RSVP history to the player by first name ("‹ Mia"). Messages from a team's header goes back to the team by name (on Teams it's a tab, with no back); Join a Team or Group and Create a Team go back to "‹ Teams" or to the team whose switcher opened them; Add players to "‹ Team", or to the event whose RSVP section opened it; Team photos to "‹ Documents"; and an event's Assignments to the event by name ("‹ vs. Eagles"), naming the event on the page only when opened from a link. Every "more" menu on these pages shows the app's three dots. Left on purpose, as they work differently: the player's Details and the other X-and-Save forms, as forms are; Who are you here for, a step-by-step flow whose back goes to the step before; the join page an invite link opens, which comes before sign-in; the "Done" summary after adding people or players; the code scanner's camera view; the admin panel, its own console with a rail; chats; and photo and file viewers. A page opened with nothing under it (a link, a web reload, a notification on a cold start) still has the chevron, alone: it goes up to the team's chat, Profile for Settings and Profile's pages, Messages for a conversation, or else Teams. Android's Back goes up with it, rather than closing the app; a dialog or a page over it keeps Back for itself (#14, 2026-11-16: seven pages had no way back at all, among them Reports from a "reported" notification).
- **Tabs** are a bar docked along the bottom, full width under a 3 px ink rule, the current tab's icon on a mustard tile in an ink outline, turned a little (#85); from 840 px wide they're a rail down the side. Their labels share one size (#64, owner's request 2026-11-17: "the words collide with each other"): the text size asked for, or smaller where the longest label wouldn't fit its tab with 4 px on each side, so neighbors are always at least 8 px apart and no label is smaller than the others; the rail's labels share one size too. On the bar, Documents is **Docs**, so five labels keep their size on a 320-point phone; screen readers and the rail still say Documents.
- **Team settings** (the gear ⚙ at the right of the header) is a page with nothing but settings on it (owner's request 2026-11-10: "the icon to get to settings looks like an info icon. i would rather it be obvious that it's settings and configuration for the team"). Under the team's card (logo, name, sport, and how many players and members: "2 players · 1 member", the players left out while there are none, and a group's only its members, #8) come **Just for you**, what changes the app for you alone: **Notifications for this team**, **Color scheme** (the scheme you see this team in: the team's default, or your own pick, SET-2), **Calendar link** (SCHED-11), and last **Leave Team** in red (**Leave Group** in a group), which opens its own page (TEAM-8, #159); then, for the team's admins and super admins, **For admins**: **Admin settings** (TEAM-5), **Media**, **Reports**, and **Import**. A super admin viewing a team they aren't on gets For admins only. A group's is **Group settings**. Until 2026-11-10 it was **Team info**, behind an ⓘ, with the roster, Invite, and Dues on it too; they're the Team tab now (§5.3). Its route is still `/g/{groupId}/info`.
- **Your avatar** left the team's header: what it held is on Profile.

### 5.2 Team switcher

- **Header.** One row: the tab's stencil eyebrow in muted text (coral until 2026-11-16, §7.2) ("TEAM CHAT", "FALL SCHEDULE", "TEAM DOCUMENTS", "PLAYBOOK", "TEAM ROSTER"; a group's "GROUP CHAT", "GROUP SCHEDULE", "GROUP DOCUMENTS", "GROUP MEMBERS") over the team name in outlined bubbly letters, as it's written (§7.3; Team Shirt, #104), and ▾. The name steps down in size to fit one line (31 to 21); a longer one takes two lines at 21, or at 18, breaking only between words and as evenly as it can, and only one too long even for that ends in "…". While the name takes two lines the eyebrow steps aside, so the header stays one slim row (#13, owner's go 2026-11-16: names over about 15 letters used to be cut, and the eyebrow kept was tried and looked cramped); screen readers still hear it. At the largest text sizes, where two lines would make the header taller than 96 px, the name stays on one line. Screen readers hear the eyebrow, then "Switch team: {name}". News in your other teams is the back arrow's one dot (NOTIF-11); there's no dot by the name, and the switcher's list has each team's count. The header has no logo; logos are on the Teams cards, in the switcher, and on the team's card (the Team tab and Team settings).
- **Opening it.** A bottom sheet on phones; a dropdown panel on wide screens.
- **Contents.**
  - Your teams, most recent activity first.
  - Each team shows its logo, name, sport icon, last-message preview, unread message count, and muted icon.
  - **In the app's own rows** (#25, owner's go 2026-11-17: it was a stock list, with the current team's name and check in blue, the groups' color, and the stock red count): "Your teams" as a heading, then each team a row at least 64 tall between hairlines: the 40 px badge, the name in Fredoka in the text color with its sport's icon (a group's own) in muted text, and the last message, muted, on one line. The team I'm on has a faint tint, a bold name, and a coral check at the end; screen readers hear "Thunder, Soccer, current team, 3 unread messages". Unread is Teams' coral count (1 to 99+), an outlined gray one beside the muted icon for a muted team (CHAT-9), or a coral dot before the count loads.
  - Archived teams collapse into an "Archived" row whose chevron turns as it opens them.
  - At the bottom: **Join a Team or Group** (code or QR), **Create a Team**, and below it **Create a Group** (TEAM-14); the team switcher has the same three.
- **Switching** keeps you on the same tab: from one team's Schedule to the other team's Schedule. The other tabs then open on the new team too, at their start, never back on the team you left, and a sheet or dialog left open (a person's card, a message's menu) closes, whatever changed the team: the switcher, a notification or link, or leaving a team for another. Within a team, each tab keeps its place.
- **Memory.** The app remembers the last team and tab on each device, or Teams when you left from there, and opens there. Teams opens each team at the tab you last had in it.

### 5.3 Bottom tabs

| Tab | Icon | Badge |
|---|---|---|
| **Chat** | Speech bubble | Unread message count for this team (CHAT-9) |
| **Schedule** | Calendar | — |
| **Documents** | Folder | — |
| **Plays** | A coach's play, after the Play Call app icon design: an O at the bottom left, its dotted route arcing up to an arrowhead, and an X at the bottom right. Drawn, as no icon font has one; one color in the tabs, and in color on the empty Plays screens (a lemon O and a coral X) | — |
| **Team** (**People** in a group) | Three people | Requests waiting for approval (admins only, PLAYER-4): new players and claims, in coral as Chat's; screen readers hear "Team, 2 waiting for approval". Members and a super admin viewing the team see none (#23) |

- Labels are always visible. The tabs, order, and icons are the same everywhere. On wide screens, Plays sits directly below Documents in the left navigation rail, and Team below Plays; on a window too short for every tab, such as a phone on its side with large text, the rail scrolls. A group has no Plays, so its People tab follows Documents. All five labels fit on a 360-point phone; with larger text, a label too long for its tab shrinks to fit rather than being cut off.
- **Team** (owner's request 2026-11-10: "make it easier to use. re-think and re-imagine the UI layout and navigation if you have to"): the team's card (logo, name, sport, and how many players and members: "2 players · 1 member", the players left out while there are none, and a group's only its members, #8) with **Invite** and **Dues** under it as outlined buttons sharing its width (one above the other with large text); then the roster (TEAM-3): search by name with the sort beside it (TEAM-10), pending players and claims for admins, then Players, Coaches, Admins, and Members. A person's card opens over the whole screen, header and tabs included, and scrolls when its rows don't fit (a small phone with large text). A coral **+** at the bottom right adds players (PLAYER-1, PLAYER-4), as Schedule's adds an event. With no players yet, the Players section says "No players yet." with a coral button right under it, where the players go, so the card, Invite and Dues stay above: **Add your players** for admins, and **Add your player** for members (PLAYER-4) (#3). In a group it's **People**: the card, then its admins and members. Its route is `/g/{groupId}/team`. Until 2026-11-10 the roster was a page in Team info (`/g/{groupId}/roster`); links to it and its player cards, such as older notifications and web app links that open the phone app, open the Team tab.
- Each tab keeps its scroll position when you switch away and back.

### 5.4 Phone layout (Chat tab)

```
┌────────────────────────────────────┐
│ (TU) Thunder U14 v [M] (!) ...(JF) │
├────────────────────────────────────┤
│ ─────────── TUE, OCT 14 ────────── │
│ (AK) Alex Kim #3  5:58 PM          │
│      Field 3 is open. See you      │
│      at 6!                         │
│      👍 4  ❤️ 1                     │
│               ┌──────────────────┐ │
│               │ On my way!       │ │
│               └──────────────────┘ │
│                              Sent  │
│ (AK) ┌───────────────────────────┐ │
│      ┃ vs. Eagles            GAME│ │
│      ┃ Sat 9:00 AM · Riverside   │ │
│      ┃ Emma (Going)(Maybe)(No)   │ │
│      ┃ ▬▬▬▭▭  2/4 going          │ │
│      └───────────────────────────┘ │
├────────────────────────────────────┤
│ (+)  Message Thunder U14...    (>) │
├────────────────────────────────────┤
│ [Chat] Schedule Documents Plays Team│
└────────────────────────────────────┘
```

### 5.5 Wide screens (web and tablets, 840 px and up)

- **Navigation.** The tabs move to a **left rail**: Chat, Schedule, Documents, Plays, and Team, and at its foot **Teams** and **Profile**, then for super admins the **Super Admin Panel**, in place of the header's button (§5.1). Those are buttons, not tabs: no selected state, and not counted among the tabs (#18, 2026-11-16: until then only the header's small, unlabeled arrow led out of a team). The team switcher stays in the header beside the rail. The order, icons, and labels match phones.
- **Chat** is centered at a readable width (about 840 px).
- **One column per page** (#29, owner's go 2026-11-20: on a laptop or iPad, Teams, Profile and the settings pages sat in a 560 px strip in the middle while their title stood at the far left and their icons at the far right; the team header spanned the window over an 840 px chat; Messages and Notifications stretched across the window, with "1h" at its far right). Each page keeps its title, icons and content in one centered column: 560 px for Teams, Profile, Settings and the pages opened on top that are lists or settings, Messages and Notifications among them, with the back row's chevron at the column's left, its icons at the column's right, and a page's floating button (New message) at the column's corner; 840 px for a team's header and its chat and schedule, with nothing taken out of the header. The back row's camouflage and its ink line still run the window's whole width, only the chevron, the title and the icons keeping to the column (#92, 2026-11-23: in Boot Camp Mix the narrowed bar left a strip of camouflage floating mid-page on an iPad). Phones are unchanged. Messages and Notifications still open over the whole window, without the rail, as Settings does.
- **Panels.** Event details, member cards, and settings open as side panels or dialogs instead of full screens, Invite and its two email pages, and Team settings' Media, Reports and Import among them (#14, 2026-11-16; they opened full screen).
- **v1.1.** On very wide screens (1200 px and up), a persistent team list column, like Slack's.

---

## 6. Features

Each requirement has an ID, a release tag, and a short description. IDs are stable; reference them in issues and PRs.

### 6.1 Accounts and sign-in (AUTH)

- **AUTH-1 · MVP · Sign-in screen.**
  - Buttons in this order: Continue with Google, then Continue with Apple. Single sign-on is the way in, at the owner's request.
  - **No email button.** Email sign-in (AUTH-2) is at `/emaillogin`, which nothing on the sign-in screens or the website links to. It's for special cases: someone without a Google or Apple account, App Review's demo account, and testing. Builds that run against the emulators also show Continue with email, so developers can sign in to the seeded accounts.
  - Logo and a one-line tagline above them.
  - Footer: "By continuing you agree to the Terms and Privacy Policy", with links.
  - A link to the sign-up page: "New here? Sign up, it's free". The sign-up page (`/sign-up`, where the website's Sign up button goes) is the same screen saying "Create your free account", with Sign up with Google (and Apple once it's on), and "Already have an account? Sign in". Google and Apple make the account the first time either way.
  - **Under the buttons on sign-in**, one line says so: "First time? Google and Apple also create your free account." ("First time? Google also creates your free account." where Apple is hidden), so new people don't tap Sign up only to find the same buttons (#24, owner's go 2026-11-20). The sign-up page leaves it out: its buttons say Sign up.
  - **On the way to an invite** (sign-in's `from` is `/join/<code>`, INV-5 step 2), a card above the buttons shows the team's badge and "Join Hornets: sign in or create a free account", on sign-in and sign-up alike (in place of sign-up's "Create your free account"). It reads the invite's preview; while that loads, or if the invite can't be used, the screen is the plain one, and the invite page says what was wrong (#24).
  - **The stores allow it.** Neither store asks for email sign-in. Apple's guideline 4.8 does ask an app that offers Google sign-in to offer one that can keep the email private beside it, which Sign in with Apple does, so the iPhone app ships with Apple on (store checklist 2.1). Reviewers sign in with Apple or Google and join the demo team with its code, or use the demo account at `/emaillogin`, which the review notes describe, as Apple's guideline 2.3.1 asks of anything not on screen (store checklist 1.14, 1.17).
  - Google always asks which Google account to use (its account chooser), so a browser signed in to one Google account never picks it silently.
  - **On Android, Google is the phone's own account sheet**, the one other Android apps show, never a browser tab, and so are linking Google in Sign-in methods (AUTH-8) and confirming it's you with Google. Signing in through a browser tab failed for a Google Play tester with "Unable to process request due to missing initial state", because some browsers lose the tab's place on the way back from Google (2026-11-18, ARCH §6.1). The web keeps its popup, the iPhone app its system sheet, and Apple works as before everywhere.
  - The screen is identical on every platform. The Apple button follows Apple's design rules, and the Google button Google's: Google's "G", in its own colors and unaltered, on a white disc before the title, on every Continue with Google button (the owner's request, 2026-10-26).
  - **Continue with Apple** (Phase 3, §9) is on in dev, on the emulators, and in prod since 2026-10-17, when both Firebase projects got Apple's Services ID and key. A switch in the app (`AppEnv.appleSignInInProd`) can hide it in prod again, so prod never offers a button that can't work; hidden, prod shows Google only, and Sign-in methods (AUTH-8) offers Apple only to an account that already has it.
  - Apple asks for the email and, the first time, the name, which prefill the profile (AUTH-12). With Hide My Email, Apple shares a private relay address instead (`…@privaterelay.appleid.com`), which reaches the person as long as our sending domains are registered with Apple (task 207).
  - **A failed sign-in leaves a trace.** When signing in with Google or Apple, linking one in Sign-in methods, or confirming it's you with one fails with "Something went wrong", the app records a non-fatal error with the provider and Firebase's code and message, never the person's email or name: in Crashlytics on iOS and Android, and through `logClientError` on web, sampled like other web errors (ARCH §9). Closing the sheet isn't reported, nor are the failures the screen explains (a blocked popup, no connection, a disabled account, an email that signs in another way). The owner's go (2026-11-10), after a tester's Google sign-in on Android failed with nothing logged, because the prod Firebase project didn't know the key Google Play signs the app with.
  - Continue with Facebook joins in Phase 6, with single sign-on (Q16).
- **AUTH-2 · MVP · Email and password.**
  - At `/emaillogin`, not linked from the sign-in screen (AUTH-1). `getbattleplan.app/emaillogin` works too: Hosting redirects it into the web app, and the phone apps open it. `/sign-in/email`, its old address, redirects there, keeping where to go back to.
  - Sign in, or create an account with name, email, and password, or have a sign-in link emailed.
  - The app shows the address only to people who use a password: their password's row in Sign-in methods (AUTH-8) and the choose-how-to-sign-in screen (AUTH-6) say where it works. The support page asks people with a password to email support.
  - Passwords need 8+ characters, enforced by Firebase's password policy.
  - Show/hide password toggle.
- **AUTH-3 · MVP · Email verification.**
  - Google and Apple sign-ins arrive verified. Email sign-ins get a verification link, and a banner stays up until it's tapped: "Verify your email: we sent a link to pat@example.com." with **Resend** and **I've verified**, in the info color (blue raspberry, as routine announcements are), above every screen.
  - A verified email is required to create a team, send email invites, or add people by email.
  - **Said before it's needed** (owner's go 2026-11-18, "Do #33"), not only when Create fails at the end:
    - **Welcome** (Teams with no teams) has one muted line over its Create a Team and Create a Group buttons (under its words, before Join, until #21): "To create a team, first verify your email. We sent a link to pat@example.com." Joining doesn't need it.
    - **Create a Team** and **Create a Group** start with a calm notice card: "Verify your email to create a team" (or "a group"), "We sent a link to pat@example.com. Open it, then come back here.", with **Resend email** and **I've verified**. The form stays usable and Create stays on.
    - **Create tapped too soon** checks with the server first. Still unverified, the card turns to the warning look, "Your email isn't verified yet. Open the link we sent to pat@example.com.", with no second error under the button, and Create waits.
  - **The app checks again by itself:** whenever it comes back to the front (on the web, when its tab is shown again), the usual way back from the email, and every 10 seconds while Create a Team waits, for a link opened on another device. Once verified, the banner and the card go, and a snackbar says "Email verified. You can create your team now." A Create that waited goes ahead by itself, with the same request so it can't make two teams, if the form didn't change meanwhile; otherwise Create is simply ready.
  - **I've verified** checks by hand and says "Not verified yet. Open the link we sent to pat@example.com." when it isn't. **Resend** says "Sent. Check your inbox.", or "Try again in a few minutes." at Firebase's limit.
  - The banner keeps the app's layout the same shape whether it shows or not, so verifying never rebuilds the screens under it.
- **AUTH-4 · MVP · Password reset by email.**
  - "Forgot password?" → enter email → "If an account exists for that email, we've sent a reset link."
  - The link opens the reset page; then the user signs in with the new password at `/emaillogin` (AUTH-2), where "Forgot password?" is. A reset a super admin sends continues there.
  - The screen notes that people who use Google or Apple don't have a BattlePlan password.
- **AUTH-5 · MVP · First-run setup.**
  - Name and photo, prefilled once from the sign-in provider (AUTH-12), or with the name typed at an email sign-up (AUTH-2), and Terms acceptance.
  - Confirm "I'm 18 or older". Accounts are for adults only. Adult players use the app themselves, and youth players never sign in: their parents and guardians use the app for them (§6.3).
  - Only the confirmation and its date are stored.
  - On the way to an invite, a card at the top shows the team's badge and "Finish setting up, then you'll join Hornets" (#24).
  - It says which account is signed in ("Signed in as …"), with **Use a different account**, which signs out and goes back to the sign-in choices: for a Google account picked by mistake.
  - **Continue** shows a spinner while it saves. A save that fails, or gets no answer within 30 seconds, says so ("Couldn't save your profile. Check your connection and try again.") and Continue works again; the error is reported like other app errors.
  - **Setup comes first, always.** A new account goes to setup even before the server has made its profile (a request can sit on a phone for minutes before it's sent): Continue makes the profile with the answers. Nobody gets into the app, or creates a team, before confirming 18+ and accepting the Terms.
- **AUTH-6 · MVP · Accounts added by admins.**
  - Team admins and super admins add people with just a **name and email** (TEAM-7, PLAYER-1, ADMIN-4).
  - **Admins never set, see, or know anyone's password.** No screen or tool lets them. They can only send setup and password-reset emails.
  - The person gets a **setup email**. Its link signs them in, verifies their email, and asks how they want to sign in from now on: Google (the main button), Apple (where it's on, AUTH-1), or **Use a password instead**, whose dialog says they'll sign in with it at `/emaillogin` (AUTH-2).
  - A setup or sign-in link that's expired or broken says so, and **Back to sign-in** opens email sign-in, where "Email me a sign-in link instead" sends a new one.
  - Setup links expire, and admins can resend a fresh one.
  - Until setup, the person appears on the roster as "Not joined yet", and admins can RSVP for them.
- **AUTH-7 · MVP · Safe account linking.**
  - **Prove both sides.** A sign-in method is added only when the person is signed in to their BattlePlan account (recently) and completes the provider's own sign-in.
  - **No merging just because emails match.** If someone tries a new method with an email that already has an account, the app explains ("You've signed in with Google before. We sent you a link to confirm it's you.") and links the new method only after that emailed link is opened, offering to finish adding it (Google, or Apple where it's on). The exceptions are the providers Firebase trusts to vouch for an address themselves: Google for a Gmail address, and Apple, whose addresses Firebase always treats as verified. Signing in with either joins the account with that email and adds the method, and replaces a password whose email was never verified. A Hide My Email relay address matches no account, so it starts a new one; to use Apple on an existing account, link it from Sign-in methods (AUTH-8).
  - **Security emails.** Adding or removing a sign-in method, or changing the email or password, sends a notice: "Google sign-in was added to your BattlePlan account. Not you? Contact support." That includes a method Firebase adds or replaces at sign-in by itself (the exceptions above).
  - **A fresh sign-in is required** for linking, unlinking, changing the email or password, and deleting the account.
  - **Two separate accounts are never merged automatically.** Support can move memberships by hand.
- **AUTH-8 · MVP · Sign-in methods screen.**
  - Settings → Sign-in methods lists the linked methods (Google, Apple, password). A linked password says where it works: "Linked. Sign in with it at getbattleplan.app/emaillogin." Apple is listed where it's on (AUTH-1), and on any account that already has it.
  - Link another, unlink one (never the last), or set or change a password. Linking uses the provider's own sign-in: Apple's sheet on an iPhone, iPad, or Mac, and a popup on the web. Closing it links nothing and says nothing.
  - Change the account email, confirmed through a link sent to the new address. The old address gets a notice.
- **AUTH-9 · MVP · Sessions.**
  - Stay signed in across app restarts and browser sessions.
  - Sign out from Profile; that stops push notifications on that device.
  - "Sign out of all devices" ends every session at once.
- **AUTH-10 · MVP · Delete account.**
  - Settings → Account → Delete account explains what will happen, asks the user to sign in again, then deletes everything.
  - In the iPhone, iPad, and Mac apps, an account with Apple sign-in signs in with Apple once more, so the app can revoke Apple's tokens first (App Review 5.1.1(v)). Closing Apple's sheet deletes nothing. The web and Android can't revoke; people there can remove BattlePlan under Sign in with Apple in their Apple Account settings.
  - Owners pick a new owner for each team they own, from the people who have joined it. If they skip it, ownership goes to the longest-serving admin, otherwise the longest-serving member. Teams nobody else has joined are archived, and the picker says so: "Nobody else has joined this team, so it will be archived".
  - **Never to someone who hasn't joined** (#148, found in the 2026-12-02 bug hunt; the owner's go that day: "do #148"). A person added by email who has never signed in ("Not joined yet", AUTH-6) is never the new owner, picked or automatic. Until #148 the automatic pick could hand a team to one, who had never opened the app, while the picker already left them out.
  - Their player links end (as a player or a guardian). A player left with no links stays on the roster for admins to manage. Their player claims, and the players they added that no admin approved yet, are deleted.
  - Their past messages stay, shown from "Deleted user".
  - Their own shares of a group's dues stay with its admins, shown from "Deleted user", and how to pay they saved for a team is removed (DUES-2, DUES-3).
  - Required by the App Store and Google Play. A web page also explains how to request deletion (LEGAL-3).
- **AUTH-11 · MVP · Disabled accounts.** Signing in shows only "This account has been disabled. Contact support@…".
- **AUTH-12 · MVP · BattlePlan profile, separate from sign-in methods.**
  - The profile (name, photo, contact email, preferences) belongs to the BattlePlan account, not to Google or Apple.
  - Provider details are used once, to prefill the profile at first sign-in, and the photo is copied into BattlePlan then.
  - After that, only the person changes their profile. Linking or unlinking a sign-in method, or changes made at Google or Apple, never change it.
  - Teams, roles, messages, and RSVPs belong to the BattlePlan account, so they survive any change of sign-in method.

**Edge cases**

- Cancelling the Google or Apple sheet returns to sign-in with no error.
- If a browser blocks the sign-in popup, explain how to allow popups.
- Apple "Hide My Email" works normally. People added by an admin are told to use the link in their setup email first (ARCH §6.1).
- Offline: an inline error with Retry.

### 6.2 Teams and membership (TEAM)

- **TEAM-1 · MVP · Create a team.**
  - **Who:** any signed-in user with a verified email. Super admins can turn this off, and each person can create up to 5 teams a day (super admins can change the limit, ADMIN-7). An email account not verified yet sees a notice at the top of the form saying so, with Resend email and I've verified; a Create tapped too soon waits and goes ahead by itself once the email is verified (AUTH-3, #33).
  - **Fields:**
    - Name (required, ≤ 50 characters).
    - Sport: Baseball, Basketball, Football, Hockey, Lacrosse, Soccer, Softball, Volleyball, or Other. It starts at "Choose a sport", and Create asks for one ("Choose your team's sport.", gone as soon as one is picked); it started on Baseball until #21, so a soccer coach who missed the box got a baseball diamond in Plays.
    - Logo or photo (optional).
    - Team color (optional). Chosen from 15 colors, navy and gold among them. It's on the team's badge, in the team switcher, and as its dot in Your schedule, and doesn't tint the pages (§7.4); badges show white or black text on it, whichever reads better.
    - Time zone (defaults to the device's).
    - Description (optional).
  - The creator becomes the **owner**, and the next screen is Invite, titled "Hornets is ready!" (INV-1, #16).
  - **The setup card** (owner's go 2026-11-16, #3): **Continue** lands in the new team's chat, where its admins (the owner and admins; not members, and not a super admin viewing it) find a card at the top of the history, above the first message: **Get Hornets ready**, then three steps in the order to do them, each a row opening its screen:
    1. **Add your players**, "So parents can pick theirs when they join" (Add players).
    2. **Invite families**, "Share the link or QR code" (Invite).
    3. **Add your first practice or game** (the new event form; full storage says why, STORE-4).
    - Under them a quiet link, **Coming from TeamSnap or GroupMe? Import your team**, opens Import (IMPORT), which stays in Team settings under For admins.
    - **The steps tick themselves off**, with no button to press: a player on the roster, someone else on the team (more than one member), and any event, upcoming or past. An import that brings players or events ticks those too. A done step has a mint check in place of its empty circle, goes muted, and still opens its screen. The first step not done has a coral circle and a bold name, the only coral on the card.
    - With every step done it says **Hornets is ready**, with **Done**. Done, or leaving the chat once it says so, puts it away for good; so does its **X** ("Hide setup") at the top right, at any time. Putting it away is saved on the admin's own membership (`setupClosed`), so it stays away on every device and for that admin only.
    - It shows only on teams made on or after 17 Nov 2026, when it shipped, and for their first 30 days, so no existing team suddenly gets one. Not on archived or suspended teams.
    - It's a true card (§7.5) as wide as a message can be (520 px) and scrolls away with the oldest messages as the chat fills, so it never takes room from a busy chat. While the chat is empty it takes the empty chat's place, right under the header, so there's never a second Invite. Screen readers hear its title as a heading and each step as "Add your players, not done" (or "done") with its hint.
  - **Create a team** shows a spinner while it saves. One that fails, or gets no answer within 30 seconds, says so ("Couldn't create the team. Check your connection and try again."), and is reported. Trying again is safe: a first request that arrives late and the retry make one team between them.
  - **Create a Team** and **Create a Group** (TEAM-14) are separate entries. A team has a roster of players and works for adult and youth teams alike (§6.3); a group is for anything else, with no players. Create a Group asks only for the name and an optional color, as simply as it can: the time zone is the device's, and a logo and description can be added in Admin settings.
  - **Goal:** create a team and share an invite in under 2 minutes.
- **TEAM-2 · MVP · Many teams per person.**
  - A person can be on up to 100 teams and switches between them with the team switcher (§5.2).
  - Each team has its own chat, schedule, documents, members, admins, settings, and notification level.
  - Teams are walled off from each other. Nothing shows which other teams a member belongs to: a person's page (TEAM-15) lists only the teams you share with them.
- **TEAM-3 · MVP · Roster (the Team tab).**
  - The roster is the **Team** tab (§5.3), under the team's card with Invite and Dues.
  - A **Players** section on every team (jersey number on a plain disc, or the player's initials a size smaller where there's no number, the name, and their guardians), then sections for **Coaches**, Admins, and Members. Each member shows their players: a guardian shows "Emma #7" (PLAYER-8).
  - **Each person once** (owner's go 2026-11-29: "do #51, then #8", #8): a player with their own account (linked as the player, PLAYER-3) is listed only as the player, with their account's Owner, Admin or Coach tag on that row, and not again under Coaches, Admins or Members; their row doesn't repeat their name. Search finds them by either name. The player's page lists them first among the people linked, and their row there opens their card, as each linked person's does (where the viewer may see that person on the roster), so their role, what they share, and Leave team on their own stay a tap away. One whose player is pending or removed is listed as a member. With "Everyone can see who's on the team" off, members see that player as they see every player, without the tag of an admin who isn't a coach.
  - **Who sees the people:** with the team setting "Everyone can see who's on the team" off (TEAM-5), members see the players, the coaches, and their own card, and a line saying the admins keep the rest private; admins see everyone. Names still show where people act, as authors in chat and on RSVPs. The phone and email people share (TEAM-10) follow the same rule in the database, not just on screen (#45, owner's go 2026-11-19: "do #24, #34, and #44, #45, and #29"): with the setting off, only the admins, super admins, and the person can read a member's, and everyone a coach's.
  - **Coaches:** team admins turn on **Coach** on a person's card, for a parent who coaches too, for example. Coaches are listed together, their Owner or Admin badge kept. Until someone sets it, the owner counts as a coach.
  - **Play makers** (owner's request 2026-11-17, #63): under Coach, team admins turn on **Play maker** ("Can draw, save, and change the team's plays") on a member's card, so an assistant coach or a captain makes plays without managing the team (BOARD-4). Their card shows a Play maker tag beside Coach. Admins make plays anyway, so an admin's card has no switch; a group (TEAM-14) has no plays, so none there. It's set through `updateGroupMember`, audited, and a play maker brought into a new season stays one (TEAM-16).
  - Admins see pending players and claims at the top, with Approve and Decline (PLAYER-4).
  - Each person row shows a photo or initials, name, title, role badge (Owner/Admin), and "Not joined yet" for added accounts.
  - Search by name.
  - Tap a person to open their card: photo, name, title, role, Coach, their players, and only the actions you're allowed. Actions: Make admin / Remove admin, Edit title, Coach (on or off), Remove from team, Resend setup email, Report, Block.
  - Someone else's card also has **Message** (CHAT-19), when they've joined and you haven't blocked them, and **Profile**, their page (TEAM-15).
  - Tap a player to open the player card (PLAYER-2).
- **TEAM-4 · MVP · Team admins.**
  - The owner and admins run the team (§3).
  - Admins can make other members admins. Only the owner, or a super admin, can take admin away.
  - Every team has exactly one owner.
- **TEAM-5 · MVP · Admin settings (admins).** Called Team settings until 2026-10-27, and Team admin until 2026-11-10; it opens from Team settings (the gear), under For admins.
  - **The order** (#32, owner's go 2026-11-17: it was about five phone screens, with three look-alike color settings far apart and three ways of saving): the team's panel (logo, name, sport, description, Save); a card with **Time zone** and **Manage invite link**; **Look**, with the team color, then **Chat look** and **Team color scheme** ("Group color scheme" in a group) as rows that open their own pages; then member permissions, Language, default event reminders, notifications for new members, Storage, Owner actions (owners and super admins), and About last. At 390 px it's 2,238 px from the team's panel to About's end, from 3,376.
  - Edit name, sport, logo, color, description, and time zone.
  - **One Save for the name and description** (#32): the panel's coral Save saves both together, and is on only while one differs from what's saved and the name isn't empty; Enter in the name does the same. The sport, logo, color, switches, and chips save as soon as they're touched. If another admin renames the team meanwhile, the fields follow unless I've typed in them.
  - **"Save your changes?"** (#32): leaving with the name or description changed and not saved asks first, from the back chevron, Android's Back, the iOS back swipe, and on wide screens the rail and the team header: "Your changes to the team's name and description aren't saved yet." ("the group's" in a group), with Discard in the warning red and a coral Save, which saves, then leaves (or stays, saying why, if the save fails). Closing it stays with the text as typed; with nothing changed, leaving never asks.
  - **Team color:** the 15 colors as swatches, in this order: Blue (new teams start on it), Light blue, Navy, Teal, Green, Olive, Yellow, Mustard, Orange, Red, Maroon, Pink, Purple, Gray, and Black, under "Your team color is on the team's badge and in the team switcher." (TEAM-1, §7.4); a group's says "The color is on the group's badge and in the switcher." Royal blue and Violet were taken out in 1.1 as too close to Blue and Purple: a team still set to one keeps it, and the app shows it as Blue or Purple (its swatch picked and its badge in that color).
  - **Member permissions** (defaults in brackets):
    - create events [off]
    - create polls [on]
    - upload documents [on]
    - invite others [on]
    - allow "Maybe" RSVPs [on]
    - everyone can see who's on the team [on]: off, only admins see all the people on the roster (TEAM-3), and the phone numbers and emails members share (TEAM-10, #45)
  - **Features** (TEAM-17): **Dues** [on] and **Ledger** [off], each a switch with what turning it off does.
  - **Language:** filter strong language [on] (SAFE-7).
  - Default event reminders: none, so reminders are off until a team or an event turns them on (owner's request 2026-11-01).
  - **Notifications for new members:** All activity [default], Important only, or Off: where the team notification level (NOTIF-3) starts for people who join from then on, whether by the team link, an email invite, being added by email, or being linked to a player. Each person can still change their own, people already on the team keep theirs, and the owner who creates a team starts on All activity (owner's request 2026-11-10: "Turn off notifications on the tester teams. Allow them to opt in if they want.").
  - **Manage invite link** opens Link settings (INV-2) over Admin settings: the link's expiry and uses, Reset, and Turn off, or Turn on a new link while it's off (#16).
  - See storage used, e.g. "112 MB of 200 MB", and open Media to free space (STORE-2, STORE-5).
  - **About**, at the end, at the owner's request: the version and build, "Developed by Jared Freeman", and **Buy Jared a coffee**, which shows his Venmo card (a QR code to scan) and **Open Venmo** for paying from the same phone. A tip is voluntary and unlocks nothing. The same card is last on Teams (§5.1, #167), where people who aren't admins find it. It had a line saying BattlePlan is free and Jared builds it as a volunteer until 2026-12-06, when the owner asked for it gone from the card: "Remove the "BattlePlan is free. Jared builds it as a volunteer and doesn't charge for it." line from the About card. Keep everything else." (The website's "Made by a volunteer" is separate, WEB-1.)
- **TEAM-6 · MVP · Transfer ownership.** The owner picks a member to take over and becomes an admin.
- **TEAM-7 · MVP · Add members by email (admins).**
  - Add one person at a time, or paste a list of "Name, email" lines (up to 100).
  - People who already have accounts are added and notified. New emails get an account and a setup email (AUTH-6).
  - A results screen lists who was added, who was invited, and any problems. People whose setup email didn't send (most often past the day's email limit) are added all the same and listed under **Added, but the setup email didn't send**, with "Try again tomorrow when the limits are reset, with Resend setup email on their card." Adding a guardian by email (PLAYER-5) and **Resend setup email** say the same when the email doesn't send.
  - **Today's email limit** (#47): setup emails are essential, so they use the room kept back from invites and RSVP emails; past the whole day's budget they wait, the people are still added, and the results say "2 setup emails couldn't be sent today because of the daily email limit. Use Resend setup email on each tomorrow." "Added to team" notes are bulk: when they can't go, the person is still added and gets the in-app notification.
  - To fill the Players section, admins add players with the player's or their parents' emails instead (PLAYER-1).
- **TEAM-8 · MVP · Leave a team.**
  - Anyone can leave, from **Team settings** → **Leave Team**, the last row of Just for you, right under Calendar link, in red as Delete team is (**Leave Group** in a group). It opens the **Leave Team** page, which is the asking (#159, owner's request 2026-12-05: "Leave team is too easy to tap in the proifle section while in a team. Please tuck the "leave team" feature away on the team settings. create another item in the "Just for you" section called "Leave Team" right under "calendar link", and then make the "Leave Team" button go to a Leave Team page that confirms that you want to leave the team."): the team's card, "Leave Thunder?", what leaving does ("You'll stop seeing its chat, schedule, and people, and stop getting its notifications."; on a team "You'll stop answering for its players, and come off any assignments you signed up for.", in a group "You'll come off any assignments you signed up for."; "Its chat will say you left. You can rejoin with an invite."), then **Cancel**, back to Team settings, and **Leave Team** in red, which leaves and goes home; the page stays as it is, its buttons waiting, until the server answers. Until #159 it was on your own card on the roster, and before 2026-10-15 in the team menu, where it was too easy to tap by mistake.
  - The owner must transfer ownership first: their Leave Team page says so, with **Admin settings** in place of Leave Team. If they're the only member, they archive or delete the team instead.
- **TEAM-9 · MVP · Archive or delete (owner, super admins).**
  - **Archive** makes the team read-only and moves it to "Archived" in the switcher. It can be restored.
  - **Delete** requires typing the team name. It permanently removes all messages, events, documents, and files. A big team can take minutes; if it stops partway, whoever started it can try again, and the server finishes it within the hour either way.
- **TEAM-10 · v1.1 · Roster details.** Built (task 136).
  - Sort the roster's players by jersey number (the default; players without one come last) or by name, from the sort button. (Numbers live on players, PLAYER-1, and a member who is a player shows theirs.) Admins and members are listed by name, the owner first.
  - Optional contact sharing: on their own card, members share a phone number and email with that team ("Share my phone and email"; the account's email is offered), and change them or stop sharing at any time. The **Contact info** dialog scrolls when a phone's keyboard leaves it too little room, keeps room between its help and the two boxes, shows no character counts (the limits hold, and the errors name them), and has **Stop sharing** under the boxes, so Cancel and Save keep one row (#158, owner 2026-12-05: "In the team when I go to edit the phone number and click on the phone number box it gets real messy with text overlapping things"; on an iPhone the counters and Stop sharing were drawn over each other). They appear on their card with call, text, and email buttons for everyone who sees that card (TEAM-3): the whole team, or with "Everyone can see who's on the team" off, the admins, and everyone for a coach. They're kept in a record of their own that the database shows only to those people (#45), since anyone on the team could read the membership they were on before, with a little technical effort; the first night after the release moves what was shared before, and until then the card still shows it. Each team decides on its own whether it gets them. The phone is the one on your profile (SET-1, #157): **Share my phone and email** offers it, under the Phone box it says "The one on your profile. A new number here changes it there and on your other teams.", and saving a new one there makes it the profile's. A change to the profile's number reaches every team you share a phone with, archived ones too, and removing it there takes the phone off them (a team left with nothing shared stops sharing). A team you share only an email with, or nothing, gets no phone, and leaving the phone blank on a team leaves the profile's as it is. Before #157 each team had its own number; the first night after the release, each profile without one gets the number its person saved last, which then goes to their other teams that show a phone. Sharing needs an open team; stopping works even on an archived or suspended one. Leaving the team or deleting the account removes them.
- **TEAM-11 · MVP · Players on every team.** Players, guardians, and claims are specified in §6.3 (PLAYER).
- **TEAM-12 · v1.1 · Announcement-only mode.** Only admins can post in chat. Everyone can still react, vote, and RSVP.
- **TEAM-14 · v1.1 · Groups beside teams.** (Owner's request 2026-10-29.) Created from **Create a Team** or **Create a Group** (TEAM-1). Its owner (or a super admin) can **Make it a team** in Admin settings, picking its sport (the box starts at "Choose a sport", and Make it a team waits for one, #21): it gets players, the parents who answer for them, coaches, and Plays, keeps its people, chat, schedule, answers, and documents, its owner coaches from then on, and the chat says "Pat made this group a team" (owner's request 2026-10-29). A team can't become a group. A group is for extreme simplicity; a team has everything. A group has every feature a team has (chat, schedule and RSVPs, assignments, dues, polls, documents and photos, invites, admins, notifications, imports, calendar links) except what's about players: no roster players, guardians, claims, "Who are you here for?", coaches, player details, or **Plays**, and no sport. Everyone in a group chats and answers RSVPs for themselves, and counts are of its members ("4/8 going"). In a group, as on a team, its admins set the default color scheme and each person can pick their own (SET-2). Its roster is the **People** tab (admins and members), its card says "Group · 8 members", **Group settings** and **Admin settings** have no sport, it has a group icon in Teams and the switcher, joining one (Join group) goes straight to its chat, and its tabs are Chat, Schedule, Documents, and People. The TeamSnap import has no Players box for a group. **Group words throughout** (#30, owner's go 2026-11-16): a group's settings say "Notifications for this group" (and its pushes "from this group"); Admin settings says Group name, Color with "The color is on the group's badge and in the switcher.", "Everyone can see who's in the group" ("Off: only admins see everyone in the group. Members see only themselves."), a chat look whose preview is a friend's message ("Sam: Moved to 7 tonight, same place."), not a coach's, and Group color among the message colors; and **Archive group**, **Restore group**, and **Delete group** ("Type the group name to confirm"). A group keeps **Start a new season**, since groups get everything that isn't about players, in group words: "A new group for the next season, with the people you choose", New group name, and "They're in the new group at once". Media names the group logo, and a member's own card has **Leave group**. A new group's setup card (TEAM-1) has no players step: **Get Book club ready**, **Invite people** and **Add your first event**, and the link says **Coming from GroupMe? Import**; its empty chat says "Only you so far. Invite people.", and its empty Schedule tells members "Admins will add them here." Versions of the app before groups show a group as a team, so the server and rules refuse players, guardians, player answers, coaches, a sport, and plays in a group whatever app asks.
- **TEAM-13 · Later.**
  - Join requests that need admin approval.
  - Organizations and leagues with club admins.
  - Sub-chats within a team ("Parents", "Coaches").

- **TEAM-15 · MVP · A person's page.** Owner's request (2026-10-16): "click on another user's icon to get to their user profile page… show what teams they're a member of and if they're a coach show that as well."
  - **Opening it:** tap someone's photo beside their messages in a team's chat or a direct conversation, **Profile** on their roster card (TEAM-3), or their name at the top of a direct conversation (CHAT-19).
  - **What it shows:** their photo and name, **Message** (CHAT-19), and **Teams in common**: each team you're both on, with its badge and what they are there: Coach, Owner or Admin, their title, and who's who from their players ("Player #12", "Parent of Emma #7", PLAYER-8), or Member. Teams they coach come first. Tapping a team opens their card on that team, with what they share there (TEAM-10) and the actions you have there.
  - **Only teams you share.** Teams stay walled off (TEAM-2): a team you're not on never shows. A team that keeps its people to its admins (TEAM-3) shows only when they coach it, you're one of its admins, or you opened the page from that team, where you've already seen them.
  - Its menu has **Block** or **Unblock** (SAFE-2), and **Report** on a team you share (SAFE-1).
  - **Your own page** lists all your teams, with **Edit profile** (SET-1).
  - Someone you share no team or conversation with shows only "This person isn't on any of your teams."
- **TEAM-16 · v1.1 · Start a new season.** A team starts its next season without inviting everyone again, which is where families drop off between seasons.
  - **Who:** the owner, on an open team, from **Start a new season** in Admin settings' owner actions. A super admin can't: the new team would be theirs.
  - **The screen:** the new team's name (it starts as this team's, and must change, "Thunder U15 · Spring 2027"), then **Who comes along**, all checked to start, each with its count:
    - **Players and their parents:** the active players, with their links, so parents and players answer as before without claiming them again. Their details (PLAYER-12) come too. Players waiting for approval stay behind.
    - **Coaches and admins**, keeping their roles, Coach, and titles. A coach who's also a parent comes as a parent when this box is off and the players' is on.
    - **Everyone else**, people added by email who haven't joined yet included.
  - **Also copy**, both off to start: **Documents** (files and links, without notifying anyone) and **Saved plays**. A group (TEAM-14) has no players or plays to bring.
  - **Carry over the ledger balance** ("$250, as the new team's starting balance"), checked to start, shows only when this team's ledger (LEDGER-6) has a balance: the new team's ledger starts with one Starting balance entry. Treasurers who come along keep their levels (LEDGER-2).
  - The new team gets this team's logo, color, sport, description, time zone, settings, chat look, default color scheme, and default reminders, and a storage limit a super admin gave it (STORE-6). Everyone brought along keeps their notification level, what they share (TEAM-10), their color scheme (SET-2), and what they said to "Who are you here for?" without picking a player (PLAYER-3), so the new season doesn't ask again.
  - After a confirmation, everyone brought along is on the new team at once, with nothing to accept, and gets a notification: "Pat started the new season, and you're on the team." The owner lands in its chat, which says "Pat started this season from Thunder".
  - This team is archived (TEAM-9), its chat, photos, schedule, and results kept. Its chat says "Pat started the next season: Thunder U15 · Spring 2027", and its archived footer has **Go to Thunder U15 · Spring 2027** for people on the new team.
  - It counts as creating a team: a verified email, the day's limit and the on/off switch (TEAM-1, ADMIN-7), and the 100-team limit (TEAM-2). Someone already on 100 teams stays behind, and the owner is told how many.
  - Calendar links for this team go empty, as for any archived team; links for all my teams pick up the new one (SCHED-11).
  - It's audited, and super admins hear about the new team (ADMIN-9).

- **TEAM-17 · v1.1 · Turn Dues and the ledger on or off.** The owner's request (2026-12-11): "make dues and ledger features that can be enabled or disabled per team in each team's team admin settings. by default dues should be enabled and ledger should be disabled. make sure disabling a feature doesnt cause data to be lost. if a team admin disables a feature they keep their data so if they re-enable it the accounting data is still there."
  - **Where:** Admin settings' **Features**, after Member permissions: **Dues** ("Who owes what, and who's paid. Turning it off hides Dues from everyone and keeps every due and payment.") and **Ledger** ("Money in and out, for the owner and the treasurers they add. Turning it off hides it and keeps every entry and receipt."). The team's admins, the owner among them, and super admins (audited, ADMIN-3) turn them; on an archived team they're read only, like the rest of the page.
  - **To start:** Dues on and the ledger off, for every team and group, the teams from before the switches included (the ledger, new on the web on 2026-12-11, is off for them until an admin turns it on, with every entry still there). Direct conversations have neither.
  - **Off hides it, for everyone on the team, super admins too:** Dues off takes the Dues button off the Team card (the People card in a group), and every Dues page (a due, Who owes what, Dues Admins, New due) says "Dues are turned off for this team." The ledger off takes the Ledger button away from the owner and the treasurers, every ledger page (an entry, Add entry, Treasurers) says "The ledger is turned off for this team.", a dues payment has no **Add to ledger** (LEDGER-5), and a new season doesn't offer to carry the balance over (LEDGER-6). With Dues off, the ledger leaves out **Unpaid dues** (LEDGER-1). An admin reading those pages is also told "Turn it back on in Team admin, under Features. Everything in it is still there."
  - **Nothing is lost:** turning one off deletes and changes nothing. Every due, share, payment, waiver and How to pay, every ledger entry and receipt, the treasurers and Dues Admins, and the totals the server keeps stay as they were, and the server keeps the totals up to date while it's off, so turning it back on shows everything as it was, live for anyone with a page open. Receipts still count toward storage and show in Media (LEDGER-4) to those with ledger access, so an owner can still free space.
  - A new season keeps both as they were (TEAM-16). Each is its own field on the team, outside the settings older app builds write whole, so an older build saving other settings never turns one back. Phones on 1.5.10 or earlier don't know the switches (they come to phones in the release after 1.5.10, and to the web with Release to prod): until they update, they still show Dues while it's off, and 1.5.10 shows the ledger to the owner and treasurers while it's off (1.5.9 and earlier have no ledger).

### 6.3 Players, guardians, and claims (PLAYER)

Every team has a roster of players. There's one kind of team, so this works the same for adult and youth teams. A member can be linked to a player in one of two ways:

- **As the player** ("I am this player", relation `self`). An adult player answers RSVPs for themselves on their player's row.
- **As a parent or guardian** (relation `guardian`). They answer RSVPs for a player who doesn't use the app, such as a kid.

Players that others answer for never get accounts, and every account belongs to an adult (18+).

- **PLAYER-1 · MVP · Add players (admins).**
  - Add one at a time: name (required), jersey number, and date of birth (optional, kept in the player's details, PLAYER-12).
  - Or paste a list with one player per line: "Player name, jersey number", the number optional. Lines that can't be read, such as ones with more than a name and a number, and names given twice are listed afterward. Up to 200 lines.
  - Players that admins add are active right away. Nobody is linked to them here: parents, guardians, and adult players link themselves when they join the team and claim the player (PLAYER-3), and admins can still add a guardian from the player card, from the team or by email (PLAYER-5). The form says so.
  - Afterward the app says how many players were added; a pasted list with lines it couldn't read shows them on a results screen.
- **PLAYER-2 · MVP · Player card.**
  - Shows the name, jersey number, walk-up song, date of birth and age (for the people who see the player's details, PLAYER-12), who's linked, each marked "Player", "Guardian", or "Parent" ("Not joined yet" where it applies), and upcoming RSVPs. The player's linked members and the team's admins also open its RSVP history (PLAYER-11).
  - **Guardian or Parent** (#95, owner's request 2026-11-23: "By default when a parent claims a player they are listed as a guardian. Add a dropdown that lets them change it to “parent” if they want but treat it the same throughout the app. Guardians and parents are functionally the same as far as the app is concerned. It's purely cosmetic for now."). A guardian is listed as "Guardian" unless they pick "Parent": when they claim the player or add one who isn't listed (a **Listed as** dropdown, Guardian first, saying it's only how their name is labeled), and afterward from their own row on the player card, which is a Guardian / Parent dropdown for them and plain text for everyone else. It's only a label: a parent can do everything a guardian can, counts toward the 4 guardians, and is a guardian in every other place in the app. Guardians someone else adds (PLAYER-1, PLAYER-5) start as "Guardian" and can change it the same way. The admins' requests and their notifications say it too (PLAYER-4).
  - The player's linked members can edit the name and number, and, with admins, the date of birth in the same Edit player dialog (PLAYER-12).
  - A member who isn't linked sees **Claim this player** (PLAYER-3).
  - Linked members and admins can add a guardian (PLAYER-5). Admins can also unlink anyone and remove the player, and a linked member can unlink themselves (PLAYER-5).
  - **Upcoming RSVPs** (#37, owner's go 2026-11-17: "do #25, #36, and #37"): each event's title and when, with the player's answer at the end in its color with its icon (Going, Maybe, Not going), as RSVP history shows answers; "No answer" and "Canceled" are muted, with no icon. With large text the answer goes under the event, and the day and time wrap rather than end in "…". Screen readers hear each event as one line: "vs. Eagles, Mon, Oct 14 · 6:00 PM, Maybe". Tapping one opens the event. While they load, placeholder rows show, not a spinner.
- **PLAYER-3 · MVP · Claim a player.** Any member can claim an active player and say how they're linked: **"I am this player"** or **"I'm their parent or guardian"**.
  - A claim needs a team admin's approval (Q15). Until then, the member can chat but can't answer RSVPs for that player.
  - When an admin claims a player, it's approved at once, and so is a claim by a super admin who's on the team. A super admin who isn't on the team can't claim a player.
  - A player has at most one `self` link, and a member is `self` for at most one player per team. A player can have up to 4 guardians; the `self` link doesn't count toward the 4.
  - **Who are you here for?** Joining a team goes straight into its chat, with no questions first (owner's request 2026-11-10: "When people get invited to and join a team, let them go directly into the team without having to answer the questions about if they are claiming a player or need to add a player. They can claim a player once they're into the team."). A member who isn't linked to a player yet finds **Who are you here for?** from the prompts below, and it has three choices:
    - **I'm a player.** Pick yourself from the roster (a claim as yourself), or add yourself if you're not listed (a pending player linked to you as yourself, PLAYER-4).
    - **I'm here for a player.** Pick your player from the roster, or several (a claim as guardian), or add a player who isn't listed (a pending player with you as guardian). Either way, **Listed as** Guardian or Parent (PLAYER-2, #95).
    - **I'm a coach or another adult.** Nothing claimed, and remembered for that team.
  - **The prompts that lead there** (owner's go 2026-11-16: "Do #11", the usability review's "New parents can't tell how to answer RSVPs"), so someone who just joined learns how to answer RSVPs. They're for a team's members who aren't linked to a player: never its admins, super admins, a group, or an archived team.
    - **A card at the top of the team's chat:** "Here for a player? Pick who's yours so you can answer RSVPs." with **Pick my player** and **Not now**. It never has to be answered, and one tap closes it. A coach doesn't get it.
    - **A line on schedule cards** that show a count and no answer buttons, in a team's Schedule and in Your schedule: **Pick your player to answer**, on a team with players to pick from. The one-tap Going, Maybe, and Not going buttons stay for everyone who's linked.
    - **The event page** (PLAYER-6) and **Dues**, where they'd answer or pay.
    - **The Team tab's row,** above the roster, which always stays, so they can link later; it's bold only until they've answered.
    - **Remembered for each team, on every device:** **Not now** (or closing the card) and **I'm a coach or another adult** are saved on their membership (`hereFor`), and after either the card and the schedule's line don't come back. A new season (TEAM-16) brings the answer along.
    - **Asking comes back to where they were** (the chat, the schedule, an event, the Team tab, Teams, or Dues), with "Request sent to the team admins". Opened by its address, it goes to the team's chat.
    - **While a claim or a player they added waits,** each of those places says who for, instead of going quiet: "Waiting for the coach to approve Max" ("Max and Sofia" for two). The chat's card can still be closed, and the Team tab's row still opens the screen, for a second player. Once a team admin approves, all of it goes and the answer buttons show.
  - People whose email an admin already entered for a player (PLAYER-1) are linked automatically and never see it.
- **PLAYER-4 · MVP · Add a player (members), and admin approval.**
  - Any member can add a player: name, jersey number, date of birth (optional, PLAYER-12), and how they're linked (the player or a guardian).
  - A member's new player is **pending** until a team admin approves or declines it. A player an admin adds is active at once (PLAYER-1).
  - Pending players are shown only to admins and to the person who added them. They're not on the roster for everyone else, and can't get RSVPs or be claimed.
  - Claims and pending players appear at the top of the Team tab under **Waiting for approval**, oldest first, and admins get a notification for each one (NOTIF-2). The person is notified when it's approved. Admins also see how many wait on the Team tab's icon and on the team's card on Teams (§5.1, §5.3; #23, owner's go 2026-11-16). Schedule still has no count, and nothing reminds anyone later.
  - **Each request is one plain sentence** beside the requester's photo, with **Decline** (outlined) and **Approve** (coral) on their own line under it, each a full 48 px target, so the buttons never squeeze the words (#23). Nobody's pronouns are guessed:
    - a new player, as the player: "**Claire Dunphy** wants to join the roster as a player." (or "as player #7.");
    - a new player, as a guardian: "**Maria Rodriguez** wants to add **Emma Rodriguez #7** to the roster, as Emma's guardian." ("as Emma's parent." when they picked Parent, #95);
    - a claim, as a guardian: "**Phil Dunphy** says they're a guardian of **Noah #4**." ("a parent of", #95);
    - a claim, as the player: "**Jared Freeman** says they're **Jared #12** on the roster."
  - **Tapping a request** opens it over the whole app (a dialog on wide screens), titled "Add this player?" or "Approve this link?". A new player's **Name** and **Number** are filled in and editable (a name of 1 to 60 characters, a number of up to 4); Approve saves a change first and then approves, and if the save fails it doesn't approve and says so. A claim shows who's **already linked** to the player ("Claire Dunphy, guardian", or "parent", #95), so the coach can tell a real parent from a mistake. Decline and Approve work as on the row; closing it changes nothing. Screen readers hear each row as its sentence, with "double tap to review".
  - **After deciding**, a snackbar says what changed for the person: "Phil can answer Noah's RSVPs now." for a claim; "Emma is on the roster. Maria can answer Emma's RSVPs now." for a new player ("Claire is on the roster." for a player who added themselves), with **Add number**, which opens the player, when it has no number; and "Declined. Phil can ask again."

  - Once an admin taps Approve or Decline, both buttons turn off and the tapped one spins until the server answers. Each claim and pending player is decided once: tapping again, or a second admin deciding at the same moment, changes nothing, so the person is notified once (owner's report 2026-11-10).
  - Admins can correct a pending player's name and number before deciding.
  - Approving a pending player makes it active with its link. Declining deletes the pending player and its link. A declined member can ask again.
  - Approving checks the PLAYER-3 limits again when the link is made. If they no longer allow it (say the member became a player meanwhile, or someone else is already this player), a claim isn't approved and the app says why, so the admin can decline it. A pending player is still added, without the link, and the app says so.
- **PLAYER-5 · MVP · Add another guardian.** From the player card, a linked member (the player themselves or a guardian) or an admin can add a guardian: someone already on the team, picked from a list, or anyone by email. An existing link is vouching for them, so no admin approval is needed. Someone picked from the team gets no email, only a notification that they're now the player's guardian. The list leaves out the people already linked to the player, and members of a team that keeps its people to its admins (TEAM-3) get only the email. New emails get an added account and a setup email. A player has up to 4 guardians, and the player can't also be their own guardian.
  - **Unlinking** (#37, owner's go 2026-11-17: "do #25, #36, and #37"). Each link someone may remove (any, for an admin; their own, for a linked member) ends in a worded **Unlink**, heard as "Unlink Sam Rivera", where a bare X didn't say what it does. With large text it goes under the name, so the name and "Guardian" keep the row's width. It asks first, saying who stops answering and seeing what, and that they stay on the team, with **Unlink** as the red button:
    - a guardian's own link: "Stop answering for Leo?" and "You won't answer Leo's RSVPs or see their details any more. You'll stay on the team, and you can claim Leo again later.";
    - the player's own link: "Unlink yourself from Leo #9?" and "You won't answer this player's RSVPs or see their details any more. You'll stay on the team, and you can claim the player again later.";
    - an admin unlinking someone else: "Unlink Sam Rivera from Leo?" and "Sam won't answer Leo's RSVPs or see their details any more. They'll stay on the team."
    - Afterward a snackbar says "You're no longer linked to Leo." or "Sam is no longer linked to Leo.", and claiming again works as any claim does (PLAYER-3).
- **PLAYER-6 · MVP · RSVPs per player, on every event.**
  - **On a team, only players have RSVPs** (owner's request 2026-11-06: "Let's not even track status of parents or coaches for now. Let's focus on players."). **Exactly one RSVP per event and player.** In a group, which has no players, everyone answers for themselves (TEAM-14).
  - A player's RSVP can be answered by the member who is that player, by its guardians, or by admins. When two people answer, they update the same record instead of creating two. The latest answer counts and shows who gave it ("Answered by Maria"), so attendance never conflicts or double-counts.
  - Guardians see one RSVP row per player, named by first name ("Luke"); an adult player answers on their own player's row, through their self link, named "You". There's no Me row: coaches and other adults have no answer of their own. Team admins and super admins can still answer for a player ("RSVP for a player").
  - Someone on a team with players who has nobody to answer for (a parent not linked yet, an adult player who hasn't claimed themselves) gets the next step where the answer buttons would be: "Pick your player to answer RSVPs" and a **Pick my player** button, which opens **Who are you here for?** (PLAYER-3; owner's go 2026-11-16: "Do #11", the usability review's "New parents can't tell how to answer RSVPs"; until then it stated the rule, with a small link). A coach who isn't an admin, and anyone who said **I'm a coach or another adult**, still gets the rule, "On a team, only players have RSVPs.", with the small **Who are you here for?** link. Someone whose claim is waiting is told who for: "Waiting for the coach to approve Max". Admins with nobody to answer for see no RSVP section, not even its heading, so Who's going follows the event's details with "RSVP for a player" beside it; the section shows only to give the deadline or say "RSVPs are closed." A team with no players shows its admins "Add players to take RSVPs" and nobody any buttons or counts; others, and everyone on an archived team, see no RSVP section, unless their claim is waiting.
  - When a member becomes linked as the player, their own answers to upcoming events move to the player's row. Where the player already has an answer, the player's answer stays and theirs is dropped.
  - Counts are players only: "12 of 15 players going". A team with no players shows none. A group counts everyone: "12 going · 3 maybe · 2 no".
  - Members' own answers from before (2026-11-06) are hidden on teams, not deleted, and don't count or decide who hears (PLAYER-7). Old builds may still write them until task 349.
- **PLAYER-7 · MVP · Reminders and changes.** Event reminders and event changes go to the member who is the player and to the guardians of the affected players, as one notification per person naming their players: "Emma, Liam: Practice today at 6:00 PM". For a member's own player, there's no name prefix. On a team, coaches and members not linked to any player have no answer, so they hear every change and reminder; in a group, members go by their own answer.
- **PLAYER-8 · MVP · Who's who.** In chat and on the roster, each member's name shows their players. A guardian shows "Maria Rodriguez · Emma #7". A member who is a player shows their number when it's set: "Jared Freeman #12". Chat and everywhere else name a member in full, as do a poll's "Maria Rodriguez asked", the pinned row and a poll's votes; the first name and last initial ("Maria R.") is for the RSVP card alone, its players ("Easton L. #5", #173) and "Answered by Tasha R." (#181, owner 2026-12-09: "I only wanted the lastname initial to be for the RSVP card. It should be full name in the chat and most other places.").
- **PLAYER-9 · MVP · Players on several teams.** A person on two teams is a separate player on each team. In Your schedule (SCHED-2), each event shows which of a member's players it's for.
- **PLAYER-10 · MVP · Players' privacy.** This applies to every player record.
  - The roster record everyone on the team sees holds only a name, jersey number, and walk-up song: no photos, birthdates, or contact details. (Players added before positions left the roster may still carry one, which the app no longer shows.)
  - **Walk-up song:** the song played as the player comes up, "Thunderstruck, AC/DC", up to 100 characters, set in Edit player by the player's linked members and the team's admins (and super admins, ADMIN-3). The whole team sees it on the player card, and the people who edit the player see the row before there's one.
  - Optional details for running the team (PLAYER-12) are kept apart from the roster record and seen only by the team's admins and the people linked to that player.
  - Players never get accounts of their own. Accounts are for adults only (18+), and a `self` link just means that member is the player.
  - Player records that others manage may be children's, so we treat every record this way (LEGAL-1).
  - Photos shared in team chat may still show kids. They're visible only to the team's members, and anyone can report one.
- **PLAYER-12 · MVP · Player details for coaches.** Owner's request (2026-10-12): "store player info, like date of birth, and such for easy administration as a coach." On 2026-10-20, at the owner's request, medical notes and their consent stamp were removed, so BattlePlan collects no health data.
  - Each player can have optional details: date of birth, up to 2 emergency contacts (name, phone, relationship), and notes for coaches (up to 500 characters). There are no medical notes: BattlePlan doesn't collect health data.
  - Who sees and edits them: the team's admins and the members linked to that player (the player themselves or a parent or guardian). Other members never see them, not even that they exist. Super admins can see them for support but can't change them.
  - The date of birth can also be given when a player is added (PLAYER-1, PLAYER-4) and changed in Edit player on the card; it's still stored only in the details. A member's pending player keeps it, and a decline deletes it with the player.
  - On the player card, the Details section shows the age and date of birth, the emergency contacts with tap to call, and the notes, with Edit. On the roster, admins see each player's age.
  - Details are deleted with the player or the team. Removing a guardian or deleting a linked account doesn't delete them, since they belong to the player. They never appear in notifications, chat, search, logs, or analytics.
  - Archived teams are read-only.
- **PLAYER-11 · v1.1 · Answering for several players, and RSVP history.** Built (task 137); the all-players shortcut was taken out on 2026-11-06 (task 358).
  - **Each player on their own row.** The owner's request (2026-11-06): "Remove the “all my players” option. Each player should be individually listed and addressed in the RSVP section." A member who answers for two or more players gets a row for each of them, named by first name ("Emma", or "You" for an adult player's own row), with that player's own Going / Maybe / Not going, wherever RSVPs are answered: the event's page, its chat card, the schedule list (a team's and Your schedule, SCHED-2), and an RSVP email and its answer page (SCHED-14). A tap answers for that player alone, and each keeps their own note. Nothing answers for all of them at once: the "All my players" row from task 137 is gone, and the RSVP email no longer asks "Are Emma and Liam going?" with one answer for both.
  - **RSVP history.** From the player card, the player's linked members (the player and their parents or guardians), the team's admins, and super admins open the player's RSVP history: the team's past events that took RSVPs in the last 3 months (or 6, or 12), newest first, each with the player's answer (Going, Maybe, Not going, or No answer) and opening its event, under totals for those events ("12 past events: Going · 9, Not going · 2, No answer · 1"). Canceled events are listed but not counted, and events from before the player was added to the roster aren't shown. Other members don't see it.

**Acceptance (MVP)**

- A coach pastes a roster of 15 players and their parents' emails, and every parent who finishes setup is linked to the right player.
- An adult player who joins by link picks "I'm a player", claims themselves on the roster, and answers RSVPs for themselves once an admin approves.
- A parent who scans the team's QR code at practice can claim their player, and is linked once an admin approves.
- A member who adds a missing player sees it as pending; it shows on the roster for everyone only after an admin approves, and a decline removes it.
- A parent with two players on the team answers for each one separately, and the coach sees accurate player counts.

### 6.4 Invites and joining (INV)

- **INV-1 · MVP · Invite screen.** It says what to do, with one main button (owner's go 2026-11-17, #16: it used to be titled just "Invite", with Copy link coral and checked before a tap, the QR code twice, and the link's settings out in the open).
  - Opens from **Invite** on the Team tab's card ("‹ Team", "‹ People" in a group), the setup card and the empty chat ("‹ Chat", #3), and right after creating a team.
  - **The title and a line under it**, muted, the page's first line:
    - Right after Create (TEAM-1), and only then: **"Hornets is ready!"** and "Send this link to your families so they can join." A group's says "Send this link to the people you want in the group."
    - Opened any other way, a web reload or a link included: **"Invite to Hornets"** and "Anyone with this link or code can join."
    - A long name takes two lines, as every page's title does (§5.1).
  - **The QR code**, black on white in every scheme so any camera reads it. Tapping it opens it full screen, to hold up at practice; a small round badge with an expand icon on its corner, half off the card and clear of the code's white margin, says so. Screen readers hear "QR code for the team's invite link, button, show full screen". Then the invite code (e.g. `K7XP-M2QR`) and the link as text, which can be selected.
  - **Share**, the one coral button, full width (at most 400 px on a wide screen or in the side panel): the system share sheet, or Web Share in a browser. **Copy link** is outlined under it. Copy link shows no check until it's tapped; then its icon becomes a check and it says **Copied** for 2 seconds, and screen readers hear "Link copied." (no snackbar). In a browser without Web Share (most computers), Share isn't shown and Copy link is the coral button. A share that fails anyway copies the link and says "Link copied."
  - **Email invites**, "Email each person their own link. They join when they're ready." (INV-4), and for admins **Add people by email**, "Put people on the team now. New people get an email to set up their account." ("on the group now" in a group, TEAM-7). Neither is bold, so the coral button is the page's one main action. They stay while the link is turned off, as neither needs it.
  - **Link settings**, for admins only: one row with the link's summary ("Never expires · Used 3 times", or "Expires Nov 30 · Used 3 of 20 times"), which opens the link's settings (INV-2).
  - **Continue to Hornets ›**, whenever the page has nothing under it (right after Create, or a reload): the third button, right under Share and Copy link, as wide and outlined like Copy link, so Share stays the one coral button, into the team's chat, where the setup card waits (#3). It was plain text pinned at the bottom of the page until the owner's report of 2026-11-19 (#69: "the continue to group/team button is not as obvious. it should be a 3rd button under share and copy link"); the bottom keeps it only while there's no link to show (loading, refused, or the link turned off).
- **INV-2 · MVP · Team invite link.**
  - Reusable.
  - Admins manage it in **Link settings** (#16), a sheet (a dialog on wide screens) opened from the Invite screen's Link settings row or Admin settings' Manage invite link (TEAM-5): the heading, the link's summary, then **Expiry and uses**, "How long the link works, and how many people can use it"; **Reset link**, "A new link and QR code. The old ones stop working."; and **Turn off link**, "Nobody can join with it until an admin turns on a new one.", in the warning red. Each closes the sheet, then asks as before. While the link is off the sheet says "The team's invite link is turned off." with **Turn on a new link**.
  - Admins can set an expiration (never, 1 day, 7 days, or 30 days) and a maximum number of uses.
  - **Reset link** turns the old link off immediately.
  - Members see the link only when "Members can invite" is on, and never see Link settings.
- **INV-3 · MVP · QR code.** Encodes the invite link. Works with the phone's camera app or the in-app scanner.
- **INV-4 · MVP · Email invites.**
  - Type or paste up to 50 addresses at a time, separated by commas or new lines, plus an optional note.
  - Each address gets its own single-use link that expires in 14 days.
  - A list shows Pending, Joined, and Expired invites, with Resend and Revoke.
  - Requires a verified email. Daily limits apply per person and per team.
  - **Today's email limit** (#47): invites are bulk email, so they send only as many as today's room allows, and the rest stay in the box for tomorrow, not invited and not counted: "Sent 12. Today's email limit is reached, so the other 8 weren't sent. Try again tomorrow." With no room, nothing is sent ("Today's email limit is reached. Try again tomorrow."), and a Resend says the same.
- **INV-5 · MVP · Joining.**
  1. Open a link. It opens the app if installed, otherwise the web app (WEB-4).
  2. Sign in or create an account if needed; the app continues automatically afterward. Sign-in, sign-up and first-run setup show the team on the way (its badge and "Join Hornets: sign in or create a free account", AUTH-1, AUTH-5, #24), so nobody wonders whether the invite was lost.
  3. See the team preview: logo, name, sport, member count, "Invited by Alex". Signed in (the apps, or the web app), it's a short confirmation on the app's frame (#20, owner's go 2026-11-16): **Join Thunder?** over the team's card (its badge, name, "Soccer · 12 members" (no sport in a group), and "Invited by Alex"), one coral **Join team** (**Join group**), and nothing about installing the app. It's the check that the code is for the right team, so a mistyped code never drops anyone into a stranger's team.
  4. Tap **Join team**: they're in the team's chat, whose card at the top says how to answer RSVPs. Claiming or adding a player waits until they want to, through **Pick my player** there or **Who are you here for?** on the Team tab (PLAYER-3).
  5. Land in the team's chat, where "Sam joined" appears.

  People who are already members just go to the team.
- **INV-6 · MVP · Join without a link.** "Join a team" (on Teams and in the team switcher) offers **Enter code** and **Scan QR code**, using the camera on phones and in the browser.
  - The code box is labeled "Invite code", with "8 letters and numbers from whoever invited you" under it (no sample code, which looked filled in). It takes the code with or without the dash, in any case, or a pasted link.
  - Its button says **Continue** (#20): it opens the preview (INV-5) over the box, so "Join team" is tapped once, on the real decision. The preview's back row says "‹ Join a Team or Group", and a quiet **Not this team? Enter another code** under Join also goes back; either way the code is still in the box, to fix a typo. A wrong code's message (INV-8) has the same way back.
- **INV-7 · MVP · Web join page.**
  - `/join/<code>` (served by the web app under `/app`, WEB-4) shows the team preview with one coral button for whoever opens it (#20):

    | Who | Coral button | Quiet button | Code and "Installing the app first?" | Store badges |
    |---|---|---|---|---|
    | Signed in, any app, from the code box or a link | Join team | Not this team? (from the box) | no | no |
    | Signed in, phone browser, from a link | Join team | Open in app | no | no |
    | Signed out, phone browser | Continue in browser | Open in app | yes | the App Store's on iPhone and iPad, Google Play's on Android |
    | Signed out, computer browser | Continue in browser | none | yes | both, the App Store's first |
    | Signed out, phone app | Sign in to join | none | no | no |

    Open in app is an outlined button, only in phone and tablet browsers (iPhone, iPad, Android), where the app can be installed. Apple's App Store badge and its credit line show in browsers not on Android, and Google's Google Play badge and its credit line in browsers not on iPhone or iPad (#126, the app on Google Play since 2026-11-28), so a computer shows both. Signed in from a link, with nothing under the page, its chevron goes up to Teams.
  - Shared in a messaging app (iMessage, WhatsApp, Messenger, Slack, Discord, and others), the link's preview says "Join Thunder U14 on BattlePlan" and who sent the invite, with the team's logo, or BattlePlan's card when the team has none or the link no longer works (1.1, ARCH §6.6).
  - Signed out in a browser, the invite code is shown large, so people can type it in after installing the app.
- **INV-8 · MVP · Problems.**
  - Expired, revoked, used-up, or unknown codes get a plain explanation and "Ask a team admin for a new link."
  - Too many attempts: "Try again in a few minutes."

- **INV-9 · MVP · Standard links, no Dynamic Links.**
  - Invite links, QR codes, and email links are plain HTTPS addresses on BattlePlan's own domain, such as `https://getbattleplan.app/join/K7XP-M2QR`.
  - With the app installed, iOS Universal Links and Android App Links open it directly. Otherwise the same address opens the web app.
  - **BattlePlan doesn't use Firebase Dynamic Links**, which Google shut down on August 25, 2025. Firebase Hosting serves the domain and the Apple and Android verification files (ARCH §6.6).

**Acceptance (MVP)**

- On a phone with the app installed, tapping an invite link opens the app on the team preview.
- On a phone without the app, the same link opens the web app, where the person can join and chat right away.
- A new coach can create a team and get three people in, by link, QR, and email, in under 10 minutes in total.

### 6.5 Chat (CHAT)

- **CHAT-1 · MVP · Message list and paging.**
  - One chat per team, newest messages at the bottom.
  - **Paging.** The chat loads the newest 50 messages and keeps them live. Scrolling up loads 50 older messages at a time, so a chat with years of history opens as fast as a new one.
  - With unread messages, the chat opens at the first unread message and loads newer ones as you scroll down.
  - Day lines: small spaced capitals between hairlines (TODAY, YESTERDAY, SAT, MAR 8, 2025).
  - **Every message is a speech balloon** (Boot Camp Mix, #85, owner's pick 2026-11-22): a rounded box (corner 19) in a 3 px ink outline with a pointed tail. **Others'** are in the panel color, on the left, the first of a run with its tail pointing from near the top toward their **dog tag**: a 42 × 30 tag in their color (SET-8) with a punched hole and their initials in ink stencil (or their photo), in an ink outline on a hard shadow, turned -7°. Above the balloon, on the first of a run, their name in stencil capitals, their players or number muted ("Maria Rodriguez · Emma #7", or "Jared Freeman #12" for a member who is a player, PLAYER-8; the whole name, #181) and the time. Photos sit inside the balloon, above the caption. A person's run of messages (within 5 minutes) shows the tag and name on the first. In a direct conversation (CHAT-19) the other person's messages have no tag or name beside them. An admin's announcement (CHAT-15) is a mustard balloon. A deleted message is an empty outline.
  - **Mine** are balloons on the right in my own color (mustard, or white in Black), or the one the chat look picks (CHAT-18), with ink text, the last of a run with its tail from near the bottom right, fitting their text up to 75% of the column (at most 520 px). "Sent" shows under my newest. "edited" and "Pinned" go beside the time.
  - Message text is Lato Regular (bundled as Battleplan Sans, #104; Nunito SemiBold from #97), 17 points on 23, the same on every platform (§7.3).
  - Times appear on tap (phones), on hover (web), and at the start of each group.
  - **An empty chat** says "No messages yet. Say hi to the team!" A team admin who is its only member is told "Only you so far. Invite your team." ("Invite people" in a group), with a coral **Invite** button (#3). While a new team's setup card shows (TEAM-1), the card takes the empty chat's place. Once the chat has messages, the card sits above the first one, at the very top of the history. A direct conversation's empty chat is unchanged.
- **CHAT-2 · MVP · Composer.**
  - Multi-line text up to 4,000 characters, with a counter near the limit, and a Send button.
  - One rounded panel (corner 27) in a 3 px ink outline on a hard shadow, with the **+** inside its left edge, the hint "Message Thunder U14…", and Send inside its right edge: a 36 px red round button in an ink outline with a white arrow, faded while there's nothing to send (#85).
  - The **+** menu: Photo library, Camera (phones), Create poll.
  - On web, Enter sends, Shift+Enter adds a line, and images can be pasted or dragged in; they wait in the tray above the box until Send (CHAT-3).
  - **Emojis** (#170, owner 2026-12-06: "another feature to add later is make it easier to add emojiis to chat messages"). A smiley inside the box, beside Send, opens the emoji panel: a search box, then the emojis under headings. **Recent** comes first: 😂 👍 👎 🔥, always and in that order, used on this device or not (owner 2026-12-07: "Can you make sure the fire emoji is always in there?", then "lol smiley face should be first, then thumbs up, then thumbs down, then the fire icon."), then the ones last used on this device, the newest first, two rows at most in all (the device keeps 24); then **Team favorites**, the 16 reactions of CHAT-6, sports balls included; then every emoji in eight groups (Smileys and people, Animals and nature, Food and drink, Activities, Travel and places, Objects, Symbols, Flags), with a bar of the eight that jumps to a group and marks the one showing. A tap puts the emoji where the cursor is and the panel stays open, so a few can go in. Search finds by name and by keyword, and every word typed has to match: "fire" lists 🔥 Fire first, then 🚒 Fire Engine and 🧯 Fire Extinguisher. Among equally good matches, the ones used on this device and the team favorites come first, so ":tro" is 🏆 Trophy before 🧌 Troll.
    - **On a phone or tablet** (the apps, and a phone's browser), the panel takes the keyboard's place under the box, as tall as the keyboard was (280 points before one has been seen) and over a team's tabs as the keyboard is, and the smiley becomes a keyboard: it, or a tap on the box, brings the keyboard back. The box stays where it is while the two swap. The panel's ⌄ closes it with no keyboard, and so does Android's Back, before it leaves the team; the tabs come back with it closed. Typing in the panel's search box brings the keyboard up; the panel is then its search box and one row to swipe, right above the keyboard, and the keyboard's search key adds the first one found. The keyboard doesn't correct what's typed there ("soc" finds the soccer ball). Sending leaves the panel open, as it leaves a keyboard.
    - **On a computer**, the panel is a pop-up above the box (400 × 420, less in a small window), its right edge on the box's, and the box keeps the cursor for typing. The smiley again, a click outside, Escape, or sending closes it. Typing a colon and two or more letters (":fire", ":soccer_ball") lists up to 5 matching emojis above the box, as an @ lists people (CHAT-14): the arrows and Enter or Tab pick one, a click picks any, and Escape closes the list until the word changes; the one picked goes in with a space after it. A time ("6:30"), a link, a colon right after a word, and ":D" suggest nothing. Phones don't suggest, their keyboards having emojis of their own.
    - The same in a direct conversation (CHAT-19) and for a photo's caption (CHAT-3).
    - The emojis are the emoji_picker_flutter package's list (ARCH D101): 1,611 of them, through Emoji 14 (2021), without the ones an Android phone can't draw. Newer ones can still be typed from a phone's own keyboard. No skin tones yet.
    - Each emoji is at least a 48 px target, named for screen readers and for a pointer resting on it ("Fire"), and grows with the text size (§7.6); the row Enter would pick in either list has a fill behind it.
- **CHAT-3 · MVP · Photos.**
  - Up to 10 per message, resized before upload, with progress shown on each photo.
  - **A preview before sending** (#26, owner's go 2026-11-16): photos from the library, the camera, or pasted or dropped on the web wait in a tray above the message box, nothing reaching the team until **Send**: 72 px thumbnails, each with an **X** to take it out ("Remove photo 2"), and a tile to add more from the library until there are 10 (more say "A message holds up to 10 photos."). The box's hint becomes "Add a caption…": what's typed goes with them as their caption, and Send works with no caption too. Taking the last one out leaves the box as it was. They start uploading as they're added, with a ring on each until it's up, so Send is quick; one whose upload failed (offline, say) is marked and uploads again on Send. Before, a picked photo went to every family at once, and deleting it left "This message was deleted." after the push had gone out. A photo taken out, or a tray never sent, has its upload deleted by the daily cleanup after a day (ARCH §6.4).
  - Shown as a grid. Tap for a full-screen viewer with pinch-zoom, swipe between photos, save/download, and share.
- **CHAT-4 · MVP · Delivery states.**
  - Each message shows sending, sent, or failed (tap to retry or delete).
  - Offline, text messages queue and send by themselves when the connection returns. Photos wait for a connection.
  - The send queue spaces messages at least 1 second apart, which keeps everyone under the posting limit (SAFE-5) without noticing.
- **CHAT-5 · MVP · Links.** URLs are tappable and open in the browser. On phones, phone numbers and email addresses are tappable too.
- **CHAT-6 · MVP · Reactions: 👍 Like · ❤️ Love · 👎 Dislike · 😂 LOL, plus 🔥 👏 🎉 💯 🙏 😮 😢 😡 ⚾ 🏀 ⚽ 🏆.**
  - Open the picker with a long-press (phones), the hover button, or a right-click (web). Double-tap a message to ❤️ it (phones).
  - The picker, at the top of the message menu: the four favorites on one row, then the other 12 in two rows of 6, each emoji centered in an equal cell, so they sit in straight columns with no ragged last row; where 6 won't fit with 48 px targets (a narrow phone with large text), three rows of 4. Every target is at least 48 × 48 (§7.6), and the dialog on wide screens has the same grid (#19, 2026-11-16: a wrap made rows of 4, 8 and 4).
  - **One reaction per person per message.** Picking another replaces yours; picking the same one removes it.
  - Under the message, each reaction is a pill chip (#85): the emoji and its count in bold, on the panel color, yours on your own color, in a 2.5 px ink outline, 6 px apart, set in from the balloon's edge and overlapping its bottom: its 48 px tap area reaches up over the balloon rather than pushing the layout down. Tap one to add that reaction, or to take yours back if it's yours. Long-press or right-click one, or choose See who reacted in the message menu, to see who reacted.
  - ❤️ is always red, on fonts that only have a plain heart too.
- **CHAT-7 · MVP · Message menu** (long-press or right-click), from anywhere on the message's row: its full width and the padding between messages, not only the words, since others' messages have no bubble and a press beside a short one did nothing (#19, 2026-11-16). With a mouse, the hover button and the time show while the pointer is anywhere on the row, and the row is faintly tinted (5% of the text color) so it's clear whose button it is; the row keeps the tint while its menu is open, which also shows a long-press registered. Tap (the time), double-tap ❤️, swipe to reply, the keyboard, and a screen reader's action stay on the message, and the photo, reaction chips, links, and poll and event cards keep their own presses. A deleted message has no menu.
  - React, Reply, Edit (your own, CHAT-15), Copy text, Pin and Unpin (admins, CHAT-15), Delete (your own; admins can delete any), Report (other people's).
- **CHAT-8 · MVP · Deleting messages.**
  - Always asks for confirmation.
  - When the author deletes, everyone sees "This message was deleted." When an admin deletes, everyone sees "Removed by a team admin."
  - The text, photos, and reactions are **erased from the server**, not just hidden, and the placeholder updates live on every device.
  - Replies that quoted it show "Original message was deleted".
  - Admin deletions are recorded in the audit log. Super admins can delete in any team.
  - Deleting a poll's message deletes the poll. Deleting an event card removes only the card; the event stays on the schedule.
- **CHAT-9 · MVP · Unread counts.**
  - **Team switcher.** Each team shows its unread message count (1–99, then "99+"). Muted teams show the count in gray.
  - **Chat tab.** A badge shows the current team's count. Another team's unread messages put a dot on the header's arrow back to Teams, the one sign of news in your other teams (NOTIF-11); a muted team's don't. Until 2026-11-16 they put a second dot by the team name.
  - **Inside the chat.** A "New messages" divider marks the first unread message, and a "↓ 12 new" button appears while scrolled up.
  - Messages count as read once they're on screen, and sending a message marks the chat read.
  - Read position syncs across devices: reading on the phone clears the count on the web.
- **CHAT-10 · MVP · System messages.** Small, centered lines for: joined, left, removed, made admin, team renamed. A join line names who joined ("Maria Lopez joined"): their name, or the name from Google or Apple while their profile has none yet (#101, owner's report 2026-11-25: the chat "said “someone joined” instead of being specific about who joined"). "Someone joined" is only for someone with no name at all, and it takes their name as soon as they have one, in the chat and in the team's preview; lines from before that say "Someone joined" take the name the person has now, on the first night after the release that brought this.
- **CHAT-11 · MVP · Cards in chat.**
  - New polls appear as interactive poll cards (POLL-2).
  - New events appear as event cards when their creator checks "Post to chat" (off by default, SCHED-3): the schedule's card (SCHED-1) beside the author's icon, with its type's edge, the title and type, the time and place, the location note and address under them ("Field 2 · 100 River Rd", #164; for a pinned place with no address typed, Google's address on a line of its own with "Google Maps" after it, #165), the schedule's attendance line (the mini bar, "2/4 going", and "Luke hasn't answered" for someone you answer for), and an RSVP row per person you answer for. Polls are as wide as the column allows, up to 420 px; yours sit on the right in your bubble. Members linked to players answer for each of their players right on the card (PLAYER-6).
- **CHAT-12 · MVP · Blocked people.** Their messages are collapsed ("Message from someone you blocked · Show"), and they don't notify you.
- **CHAT-13 · MVP · Reply to a message.**
  - Reply from the message menu, or swipe right on a message (phones).
  - The composer shows the quoted message (the author and first line, or "Photo" or "Poll") with ✕ to cancel.
  - The sent message shows the quote above the reply: on the page for others' replies, and in your bubble in its own colors for yours, readable in every scheme and Chat look color. Tapping the quote jumps to the original, loading older messages if needed.
  - The server creates quotes from the original message, so they can't be faked.
  - If the original is deleted, the quote shows "Original message was deleted".
  - The person replied to gets a notification, even at "Important only", and a notification-center item (NOTIF-11).
- **CHAT-14 · v1.1 · @mentions.** Built (task 135).
  - Typing @ suggests team members whose name, or a word of it, starts with what's typed, up to 5, never yourself. Tap one, or use the arrow keys and Enter or Tab on a keyboard; Escape closes the list. Picking one puts "@Full Name " in the message.
  - A message names whoever's full name follows an @, matched without regard to case, with the longest name winning ("@Mary Ann Lee" over "Mary Ann"). An @ inside an email address never counts. Up to 20 people per message, on text messages and photo captions.
  - Mentions are shown in bold, with the name the person had when it was sent, and a mention of you, or @everyone, is highlighted. They reach the person even at "Important only", with a notification-center item ("Alex mentioned you: …"). Someone who is both replied to and mentioned gets only the reply. The Mentions switch (NOTIF-4) turns the push off; the message then reaches them like any other.
  - @everyone is for admins only, and reaches everyone on the team as a mention. A member typing "@everyone" names nobody.
  - Editing a message doesn't notify anyone new.
- **CHAT-15 · Edit (MVP), pin and announce (v1.1).** All built: editing in the MVP, pins and announcements in task 135.
  - **Edit** your own messages; edited messages are marked "edited", and quotes in replies follow.
  - Admins can **pin** up to 3 messages to a bar at the top of the chat, from the message menu (Pin, Unpin). The bar shows the newest pin first, "Pinned 1 of 3" when there are several; tapping it opens that message, loading older messages if needed, and moves on to the next pin. Pinned messages say "Pinned" beside their time. A fourth pin is refused with "Unpin one first." Deleting a pinned message takes it off the bar. Not on an archived team.
  - Admins can send **announcements**: + → Announcement, then the next text message is one ("Announcement: notifies everyone on the team, even at Important only", with ✕ to cancel). It shows as a lemon card with a lip, a megaphone and "Announcement" at its head, in the chat, and notifies everyone who hasn't turned the team off or muted it, even at "Important only", with a notification-center item ("Announcement from Coach: …"). It stands in for the reply and mention notifications. There's no switch to turn announcements off; muting the team or setting it to Off does.
- **CHAT-16 · v1.1 · Files in chat.** Attach any document type; it's also saved to the Documents tab.
- **CHAT-17 · Later.**
  - Searching all of a person's chats at once, or for part of a word, which needs a search service or SQL (ARCH §12). Searching one chat by whole words is built (CHAT-20).
  - Link previews, GIFs, video, voice notes.
  - Typing indicators and read receipts.

- **CHAT-18 · MVP · Chat look.** On its own page, from Admin settings → Look → **Chat look** (#32; until 2026-11-17 a section near the bottom of Admin settings), which says the color and background ("Cherry, plain background"). Team admins choose the chat's message color and background (Plain; Sprinkles, small candy-colored dashes; or a photo), which everyone on the team sees, with text kept readable (WCAG AA): the sprinkles and the photo sit under the page color, as much of it as keeps the scheme's text and muted text at 4.5:1 over any sprinkle or a photo's white or black (a photo at least 78%). The colors are seven candies, Blue raspberry, Bubblegum, Grape, Mint, Lemon, Tangerine, and Cherry, and the team color last. Each color scheme draws a candy in its own shade, with dark text on it; the team color has white or dark text, whichever reads better. Nothing picked is coral (Cherry), every scheme's "you" color, listed first, on a team; in a group (TEAM-14) it's light blue, Blue raspberry (owner's request 2026-11-08: "make light blue the default message color for groups."), shown as picked until an admin picks another. Team color is saved as that choice, not a copy of today's color, so the bubbles change when the team color does, and a team with no color gets coral (#34, owner's go 2026-11-20). A palette color saved before #34 (by Team color then, or from the old 13-color palette before 1.1) stays as it was and shows as a swatch of its own after Team color, named for its color ("Green") and marked as picked; it goes away once an admin picks something else, and Admin settings names it the same way ("Green, plain background").
- **CHAT-19 · MVP · Direct messages.** Owner's request (2026-10-16): "add a direct messaging feature that allows users to directly message each other." Q5 had put them after launch.
  - **The same chat, for two.** A conversation works as a team's chat does: text, photos (CHAT-3), replies (CHAT-13), reactions (CHAT-6), editing and deleting your own (CHAT-8, CHAT-15), delivery states and the offline queue (CHAT-4), links (CHAT-5), the read position across devices, and the language filter (SAFE-7). What belongs to a team isn't there: polls, announcements, @mentions, pins, the chat look, and system lines.
  - **Who you can message:** anyone you share a team with who has joined (not "Not joined yet"), from **Message** on their page (TEAM-15) or their roster card (TEAM-3), or from **New message** in Messages, which lists the people your rosters show you (TEAM-3) with the teams you share, searchable by name. A suspended team doesn't count. Once started, a conversation stays, even when you no longer share a team.
  - **Messages** (Private Messages from #155 until #160, both 2026-12-05; owner: "Change "Private Messages" back to just "Messages"."): a tab of the top, between Teams and Profile (§5.1), and the envelope button in a team's header, beside the bell, on every screen size (two speech bubbles until 2026-11-16, which looked like the Chat tab's; it was in the Teams header too until #155). The same envelope marks Messages, a conversation's header, and direct-message notifications. The tab and the button count the conversations with unread messages, muted ones left out, and open Messages: your conversations, newest first, each with the other person's photo and name, the newest message ("You: …" for yours), when, and how many you haven't read (gray when muted). A conversation shows there once it has a message. **New message** starts one.
  - **A conversation:** the other person's photo and name at the top, which open their page, and a menu with Profile, Mute or Unmute (pushes only; unread counts stay, NOTIF-3), and Block or Unblock. An empty one says "Say hi to Jordan. Only the two of you see this conversation."
  - **Private.** Only the two people read it, not super admins, who can read team content (LEGAL-1). A report (SAFE-1) shows super admins what was reported, and they act on it from the admin panel.
  - **Blocking (SAFE-2).** You can't message someone you blocked: the composer says so, with Unblock. Someone you blocked can still send, unknowing, but nothing reaches you: their conversation leaves your Messages, their messages are collapsed if you open it, and you get no notification. Nobody is told they're blocked.
  - **A deleted account (AUTH-10).** The other person keeps the conversation, read-only, with the messages from "Deleted user", and can still delete their own. A conversation nobody is left in is deleted with everything in it.
  - **Photos:** a conversation holds up to 50 MB of photos, apart from any team's storage (STORE-1). Once full it says so, and text still sends.
  - **Limits (SAFE-5):** 20 new conversations per person per day; sending is spaced as in team chat, 1 message a second.
- **CHAT-20 · v1.1 · Search.** Owner's request (2026-11-02, from the list of features to add: "implement feature #5, search in the chat"). A chat's messages, found by the words in them, in a team's chat and in a direct conversation.
  - **Where:** the magnifier on the Chat tab's pinned row, at the top of the chat (with nothing pinned, the row is a quiet "Search {team}" entry that opens the search), the magnifier in a conversation's header, or Ctrl/⌘+F on web and desktop.
  - **Searching:** type words and press Enter (Search on a phone's keyboard). The results are the messages with every word, newest first, 20 at a time with more as the list nears its end: who sent each, its day ("Today", "Mon, Oct 6"), a mark for a photo, poll, or event, and its text from a little before the first word found, with the words found in bold. It searches text, photo captions, poll questions, and event cards (their title, time, and place), not system lines, and leaves out deleted messages and messages from people I blocked (SAFE-2). Nothing found: `No messages with "pizza".`
  - **Words, not letters:** "tournament" finds "Tournament!", "tournaments", and "TOURNAMENT"; accents don't matter ("jose" finds "José"), nor apostrophes ("obrien" finds "O'Brien's"). Part of a word doesn't ("tourn"). One letter and everyday words ("the", "and") aren't searched; a search of only those says to try a longer word. The steps and the list of everyday words are in `shared/search_words.json`.
  - **Opening a result:** tapping one opens the chat at that message, briefly highlighted. One from long ago opens the chat there in a page: newer messages load as you scroll down, older ones as you scroll up, and **Newest messages** goes back down.
  - **Coming back:** search keeps the last search and its results while the app is open; Clear starts over.
  - **Offline:** it searches the messages the device has, and says so.

- **CHAT-21 · MVP · Next up.** Owner's go (2026-11-19, #43): the next practice or game showed in a team's chat only if its card happened to be in view, and answering took three taps. At the very top of a team's or group's chat, under the header and above the pinned row (and the player pick card, PLAYER-3), one slim row on the page with a hairline under it, not a card and never a message: nothing is posted, and "Post to chat" stays off by default (SCHED-3).
  - **What it names:** the team's next event that hasn't ended, within the next 14 days: a muted calendar icon, "Next up", the title (the type alone for a plain "Practice", the type before a "vs." title: "Game vs. Hornets"), when ("Today 4:00 PM", "Tomorrow", "Sat 4:00 PM", "Sat, Nov 28" after this week, "All day"), and the place, on one line or two with large text, cut with "…". Nothing coming up in 14 days: no row and no gap.
  - **Answering in one tap:** while the one person I answer for hasn't answered, **Going** and **Not going** as the cards' pills, at the end of the row on a wide screen and under it on a phone or with large text; a tap saves as the Schedule's buttons do and turns into the answer as a flat tag in its color with its icon. Maybe is on the event's page. Answering for several people (a guardian of two players, PLAYER-6): a coral dot and "Answer for Leo and Noah" ("for 3 people" past two) instead, which opens the event, where each has a row.
  - **No buttons and no coral dot** past the deadline (for members) or once it starts, for a member not linked to a player yet (the pick card under it says how), and for a super admin viewing (ADMIN-3); a canceled event says Canceled in a muted tag. An archived team has no row.
  - **A tap** anywhere but the buttons opens the event; Back returns to the chat. It isn't in a direct conversation, and it's gone while the keyboard is up.
  - **Screen readers** hear "Next up: Practice, Saturday 4:00 PM, Field 3. Needs your answer." (or "Your answer: Going."), then the buttons.
  - **One source:** the row and the line on the team's card on Teams (§5.1) read the same next event and answers as the Schedule, so the three always agree.

**Acceptance (MVP)**

- With cached data, a team's chat opens in under 0.5 seconds.
- A chat with 10,000+ messages opens as fast as a new one, and scrolling back stays smooth.
- A sent message appears on other open devices in about 1 second.
- Unread counts match on phone and web within a few seconds of reading.
- Tapping a reply's quote jumps to the original, even when it's hundreds of messages back.

### 6.6 Polls (POLL)

- **POLL-1 · MVP · Create a poll.**
  - From the chat **+** menu, if you're allowed.
  - Question (≤ 200 characters) and 2–10 options (≤ 80 characters each, reorderable).
  - Settings: Ranked choice (off; POLL-8, and while it's on Allow multiple answers is hidden), Allow multiple answers (off), Anonymous voting (off), One vote per player (off; only on a team, which has players, POLL-7), Close automatically at a date and time (optional).
  - The poll posts to chat as a card.
- **POLL-2 · MVP · Poll card.**
  - **Shows:** the question; each option with a live result bar, count, and percentage; checkmarks on your choices; the number of voters; and the status ("Closes Fri 5:00 PM" or "Closed").
  - **Look** (Open Field, 1.1): my own poll is drawn inside my coral bubble in dark text: a POLL head with the time, the question in bold, each option a row with a ring (filled, with a check, when chosen), its votes and share ("8 votes · 73%") and a 6 px bar, and a footer rule with "11 people voted" and underlined See votes and Close poll links. Others' polls are Open Field cards (rim, lip, corner 18) beside the author's icon.
  - **A closed poll reads as a result** (owner's go 2026-11-17, #53: it kept the rings of an open poll, and its winner was barely bolder): no rings or squares, only a plain check on my own choices, with the ring's room kept so the options line up; a filled trophy right after the option or options with the most votes (a tie marks each, no votes marks none), which stay bold and keep their mint bar while the other bars go quiet gray (in my bubble, ink and faded ink). The rows aren't buttons; the count still shows who chose it, as does a long-press (POLL-3). Screen readers hear "Saturday, 8 votes, 73%, your choice, most votes". A poll nobody can vote in yet (an archived team, a super admin viewing) drops its rings the same way and keeps my check, with no winner marked. With large text an option's count goes under it, and who asked and when go under POLL, so no word is split or cut off.
  - **Voting:** tap an option to vote and tap again to remove the vote. You can change your vote until the poll closes.
  - Results are always visible.
- **POLL-3 · MVP · Who voted.**
  - On regular polls, tap an option to see who chose it, and see who hasn't voted yet.
  - On anonymous polls members and team admins see only counts; the Anonymous voting switch says "Only counts are shown." Super admins still see who chose what, with See votes and an option's count as on a regular poll, so the switch no longer promises that nobody can (#177, the owner, 2026-12-08: "it is standard practice for administrators to be able to see activity and not normal to spell it out at every turn."). Not in a direct conversation, which super admins don't read (CHAT-19).
- **POLL-4 · MVP · Closing.**
  - The creator or an admin can close a poll early. Polls with a close time close by themselves.
  - Voters get a "Poll closed" notification with the result.
  - Closed polls can't be reopened.
- **POLL-5 · MVP · Deleting.** Deleting the poll's chat message deletes the poll. The creator or an admin can do this.
- **POLL-6 · v1.1.**
  - A list of the team's open and closed polls.
  - Reminders to people who haven't voted.
  - Members adding options.
  - Hiding results until the poll closes.
- **POLL-7 · One vote per player** (#96, owner's request 2026-11-23: "add a toggle to poll creation that lets the poll be one vote per player on the roster. When enabled, guardians vote on behalf of players. If one guardian has already voted, another guardian can cast a vote and get prompted that they will be overriding the other guaradian's vote (if it's a different answer than what was already voted for the player). The other guardian should get a notification in the app letting them know another guardian voted on behalf of your player along with info about which guardian it was and what the answer was. If a guardian has multiple players then they vote for all their players. When toggled on, the results shows breakdown by players instead of users.").
  - **Making one:** a **One vote per player** switch when creating a poll on a team, saying each player on the roster gets one vote, parents and guardians vote for their players, adult players vote for themselves, and the results show each player. A basic group, which has no players, doesn't offer it. The card's head says "One vote per player".
  - **Who votes:** each player's parents and guardians, and the player themselves when they're a member (PLAYER-3). A tap votes for all of the person's players at once ("Voting for Luke and Alex" under the question): on a one-answer poll it picks that answer for each, or takes their votes back when it's already every one's; with multiple answers it adds that option to each one's, or takes it off when every one has it. Where their players' votes differ, because another guardian voted for one of them, each shows: "Luke: Sunday · Alex: no vote". Someone with no players on the team, such as a coach, sees "Players and their parents or guardians vote." and can't vote. Admins answer for nobody here, unlike RSVPs.
  - **Replacing another guardian's vote:** when a tap would change a vote another of the player's people cast (a different answer, or taking it back), it asks first: "Replace Pat's vote?", "Pat Kim voted Sunday for Luke.", "They'll get a notification that you changed it.", with **Replace vote** (or **Take back vote**) and Cancel. The same answer changes nothing and asks nothing, and the vote stays theirs.
  - **The other guardian is told,** in the notification center and as a push (NOTIF-2): "Sam Rivera voted Saturday for Luke on “Which day?”, replacing your vote (Sunday)", or "… took back the vote for Luke on “Which day?” (yours was Sunday)", one notification for siblings changed alike ("for Luke and Alex"), opening the poll.
  - **Results:** counts are players ("2 of 12 players voted"); See votes, and an option's count, list the players under each option, "Luke #7" with "Voted by Claire Dunphy", then the roster's players who haven't voted. An anonymous one shows only counts, as POLL-3 says, though a player's people still see their own player's vote, and super admins see every player's (#177).
  - Closing works as POLL-4; whoever cast a player's vote gets "Poll closed". A player taken off the roster loses their votes on open polls; closed polls keep theirs.

- **POLL-8 · Ranked choice** (#178, the owner, 2026-12-08: "What do you think about adding an option to turn a poll into "ranked choice" mode?", then "For the ranked choice, what if we didn't do runoff rounds but instead just showed the score from the ranked choice?" and "and results would be masked from other members if anonymous is picked?").
  - **Making one:** a **Ranked choice** switch, first among the settings, saying "Voters drag the options into order. 1st place gets the most points, and the results list each option's points." While it's on, Allow multiple answers is hidden and off, since a ranking already uses every option; the rules refuse the two together. It works with Anonymous voting, One vote per player and Close automatically. The card's head says "Ranked choice".
  - **Voting:** **Rank options** under the options (**Change ranking** once I've ranked), or a tap on any option, opens a sheet with the question, "Drag to put your favorite first. 1st place gets 3 points and last gets 1.", and the options numbered in order, each with its points; a handle or a long-press drags one, and screen readers get move actions (to the start, up, down, to the end). It starts in my ranking, or the poll's order before I've ranked. **Submit ranking** (**Save ranking** once I've ranked) votes; **Take back vote** removes mine; closing the sheet changes nothing. A ranking always has every option, so there's no partial ballot to count.
  - **Points, no runoff:** with N options 1st place gets N points, 2nd N − 1, down to 1 for last, and each option's points are added up across everyone (a Borda count). The results list the options by points, high to low (ties keep the poll's order), each with "19 points" and a bar filled to its share of the most it could get (every voter ranking it 1st). My own place for each option sits in its ring ("2"); screen readers hear "Storm, 19 points, you ranked it 2 of 3". Once closed, the option or tied options with the most points get the trophy and "most points" as in POLL-2, and the "Poll closed" notification names it with its points: "Poll closed: New team name? Storm Chasers (19 points)".
  - **Who voted:** See votes lists each voter once with their ranking, "1. Storm · 2. Hawks · 3. Lightning"; an option's points open the same list headed "Lightning · 4 points", by where each person put it. On an anonymous ranked poll members and team admins see only the points, as POLL-3 says, and super admins see the rankings.
  - **One vote per player:** a guardian's ranking goes to all their players at once ("Voting for Luke and Alex"), and where the players' rankings differ the card shows each: "Luke: Storm, Hawks, Lightning · Alex: no vote". Changing a ranking another guardian put in asks first as in POLL-7, with their ranking ("Pat Kim's ranking for Luke: Hawks, Storm, Lightning."), and they're told: "Sam Rivera ranked Storm, Hawks, Lightning for Luke on “New team name?”, replacing your ranking (Hawks, Storm, Lightning)". The same ranking in the same order changes nothing.
  - **Older apps** (1.5.7 and before) don't know ranked polls: they show one as a plain poll whose counts are how many people ranked each option 1st, and the rules refuse their votes on it, since they'd send a single choice, so their people need the update to rank.

### 6.7 Schedule and RSVPs (SCHED)

- **SCHED-1 · MVP · Schedule tab.** Three views:
  - **Upcoming** (default): a list of event panels under month labels (an ink block with the month in mustard bubbly letters and a mustard star, turned a little). Each panel (Boot Camp Mix, #85) has a **date pennant** down its left side in the event's color (red game and scrimmage, blue practice and meeting, purple social, orange other) under a halftone, ending in a point, with the weekday in small stencil over the day in big outlined bubbly letters; then the title in bubbly letters ("vs. Eagles"; Team Shirt, #104), the time, and the place with how many are going, out of the players on a team or the members of a group ("Riverside Park · 7/12 going", no count on a team with no players), and under it where exactly and the address, when the event has them ("Field 2 · 100 River Rd", #164, SCHED-3). A pinned place with no address typed shows the address Google has for it instead, on a line of its own with "Google Maps" after it ("10200 E Brookside Dr, Baton Rouge  Google Maps", #165). Your answer is stamped at its top right ("GOING!", "MAYBE", "CAN'T GO") where everyone you answer for gave the same one. Under a 3 px ink rule, on the answer row's own color, an RSVP row per person you answer for (SCHED-4, PLAYER-6): their name with a question mark ("Noah?", in the trim's color on Army green and Black, ink on Light), with a dot in your own color while they haven't answered, and the push buttons.
  - **Past**: the same list, newest first.
  - **Calendar**: a month grid with a dot for each event; tap a day to see its events.
  - **The + and the filter** (#85): round buttons in an ink outline at the right of the Upcoming, Past and Calendar row, the + red with a white plus; the current view is on a mustard tile, turned a little. **Import a schedule** (#22): for the team's admins, a quiet outlined button floating at the bottom right opens Import, which stays in Team settings under For admins. Not while the empty Upcoming offers it already (below), so it's never on the screen twice, and not before the schedule has loaded. On a narrow screen with large text its words are cut short rather than crowding the +.
  - **Nothing coming up** (#3): a team's Upcoming, with no filter on, says "No upcoming events." with a coral **Add an event**, which does what the **+** does (full storage says why, STORE-4), for anyone who can make events (SCHED-3), and under it, for the team's admins, a quiet **Import a schedule** link to Import. People who can't make events read "No upcoming events. Your coaches will add them here." ("Admins will add them here." in a group). Past, a filtered view, an archived team, and Your schedule just say there's nothing.
  - **When it can't load** (#40): an event the app can't read (a field of the wrong type) is left out and reported once to the crash log by its id, so one damaged event never hides the rest; RSVPs and assignments too. A list that stops before showing anything says "Couldn't load this. Check your connection and try again." with **Try again**, which starts it over with placeholder rows, and never the empty state, so nobody mistakes a failure for "No upcoming events". One that stops after showing events keeps them, under a slim "Couldn't refresh. Try again" in the scheme's warning look, gone with the next fresh read. This holds for Upcoming, Past, the calendar, and Your schedule's See all; Your schedule on Teams says it in one muted line with Try again, so it doesn't take over Teams. A Load more that fails says "Couldn't load more. Try again" at the end of the list, and an event's page that can't read its event says it couldn't load, with Try again.
- **SCHED-2 · MVP · Your schedule.** Every team's events in one place, at the top of the app and not inside a team (the owner's request, 2026-11-12: "Im not real fond of the "All my teams Every team you're on, in one schedule." feature. not sure people want that because it can be confusing if you have another team's event on the team's schedule. rethink that and the screenshots. maybe add an overall consolidated schedule at the top level where you choose teams, below the teams it could be like "your schedule" that shows the consolidated schedule and events of all teams and groups you are a member of.").
  - **The same next event everywhere** (#43): each team's card above it says the team's next event and whether it needs your answer, and the team's chat starts with it (CHAT-21), from the same reads, so they agree with Your schedule.
  - **On Teams**, below your teams and above Join and Create (§5.1): the heading **Your schedule** and what's next across every team and group you're on, soonest first, as the schedule's cards (SCHED-1). Each card names its team beside its color dot and, for members linked to players on several teams, their player ("Lightning U10 · For Emma", PLAYER-9), and you answer right on it, a row per person you answer for, exactly as on a team's schedule (SCHED-4). Tapping a card opens the event in its own team, in that team's color scheme; Back returns to Teams.
  - **The next five**, so Join and Create stay within reach, then a **See all** row. Next means not over yet: an event that has ended today is left off here (See all still has it, under Upcoming, which runs from the start of today like a team's). The five always show every type, whatever the type filter is set to.
  - **Archived teams are left out**; their events stay on their own Schedule tab. A person on one team still gets Your schedule: it's their what's next. Someone with no team (the welcome), or only archived ones, doesn't see it.
  - **With nothing coming up** it says "No upcoming events." in one quiet line, and still offers See all, for the past.
  - **See all** opens Your schedule as a page of its own (`/teams/schedule`) in your default color scheme, with "‹ Teams": **Upcoming**, **Past** (Load more), and **Calendar** across the same teams, with the type filter, each event naming its team and opening in it (Back returns to the page). There's no **+**: events are made in a team.
  - **A team's own schedule shows only that team's events.** Until 2026-11-12 an All my teams switch in its filter sheet merged every team's into it, which put another team's events on a team's schedule. The calendar link's All my teams (SCHED-11) is a different thing and stays.
  - Built for parents with kids on several teams, and for players on several teams.
  - **Filter by type:** Games, Practices, Other. Games has the scrimmages too (#183), and Other the meetings, socials and other events. One filter icon at the right of the Upcoming / Past / Calendar row opens a sheet with the type filters; changes apply at once, and the icon shows a coral dot while one is on. The filter is one setting, shared by every team's schedule and Your schedule's page, so a filter left on in a team can make the page show fewer events than Teams' five; the dot says why.
- **SCHED-3 · MVP · Create an event.** The **+** button, if you're allowed.
  - **Type:** Game, Scrimmage, Practice, Meeting, Social, or Other. **Scrimmage** (#183, owner's request 2026-12-11: "Add an event type to teams. Scrimmage which is similar to a game and there should also be an arrival time option just like games have.") is a game against another team that doesn't count: it has a game's fields (opponent, home or away, arrival time), shows in the game's color with crossed swords for its icon, tags as "Scrimmage · Away", goes with Games in the filter, and its push says "New scrimmage: …". Groups have it too, as they have Game. An app from before #183 shows a scrimmage as Other, without its game fields, and saving it there makes it an Other; phones get it with the next store version, and the rules must be live first (Release to prod).
  - **Basics:**
    - Title. **On a team it's picked from a list**: Practice, Game, Scrimmage, Meeting, or Other, and Other shows a box, "What is it?", to type it, with the cursor in it (#138, owner's request 2026-12-01: "in the event Title box, have it be a drop-down. Options are Practice, Game, Scrimmage, Meeting and Other. If you select "Other" you are then presented with a text box to type in what it is. This is for Teams only, not for groups."). The list and the type chips move together: picking a title sets the type (Scrimmage is the Scrimmage type since #183; until then it was a Game titled as below, and those stay games), and picking a type moves the list (a Social goes to Other), except off Other, so a game can have a name of its own ("Championship"). A Game saves as "vs. Opponent" or "@ Opponent", or "Game" without one; a Scrimmage as "Scrimmage vs. Opponent", "Scrimmage @ Opponent" or "Scrimmage", so a calendar or a push that shows only the title still says it's a scrimmage; the list says so under it (Shows as “vs. Eagles”). An event opens on the choice that would save its very title, and otherwise on Other with its title in the box, keeping its type. Nothing new is stored: a title and a type, as before. **A group's title is typed**, as below, which is also how Other's box works.
    - A typed title left blank: a game fills itself in as "vs. Opponent" or "@ Opponent", a scrimmage as "Scrimmage vs. Opponent", "Scrimmage @ Opponent" or "Scrimmage" (#183), and a Practice, Meeting or Social is saved as its type ("Practice"); the field shows that in grey before Save, following the type picked. Only Other needs one typed (#17, 2026-11-16: Practice, Meeting and Social always needed one, and Save said so out of sight).
    - Date; start and end time, or all-day; time zone, defaulting to the team's. The times, and an RSVP deadline's, are picked on a clock dial: the hour, then the minute, whose dial marks every five minutes (00, 05 … 55), and a tap or a drag snaps to the nearest of them; the keyboard button swaps the dial for typed entry, which takes any minute, for a start like 6:12 (#144, owner's request 2026-12-01: "I made the minute hand in the event time scheduler too rigid by limiting it to 15 minute increments. can you change it to 5 minute increments?"). From #137 that morning until then it had only 00, 15, 30 and 45. A time between marks shows as it is until it's changed. A new event starts today at 6 PM in the team's time zone, or **tomorrow** at 6 PM once it's 6 PM there, so one made in the evening isn't already over (#17).
    - Location (a place name, an address and a location note, with Open in Maps). The **Place name** box ("Your name for it, like Home field"; called Place until #164) offers the places the team's (or group's) events have been at: all of them, the most used first, when it's empty, and the ones matching what's typed (names that start with it first); each shows its address under it, and picking one fills in the place and its address (#139, owner's request 2026-12-01: "save previous locations+addresses, and make them available to re-select in the location box"). They're read from the events themselves, the next 100 and the latest 100, when the form opens, so every place already used is there and nothing new is stored; a place used without its address counts as the same place with one.
    - **Finding a place on Google Maps** (#145, the owner's report 2026-12-01 of #140's OpenStreetMap search: "The search does not work well in dev. It spins for a while and doesn't find Central Middle School at all. For a search of Central Sports Park it just gives a generic city location or recommends locations far away from where I'm at, even in other countries which is crazy. It's slow.", then "Maybe Google would work better but do it within confines of TOS by not saving them?"). **This is how it shipped in 1.5.0; #164, below, moved the search out of the Place box into Find on Google Maps and made it near the device.** Under the team's own places, the Place box lists up to five places Google finds for what's typed, in the US and Canada, nearest the person typing first (Google judges where they are by their connection; nothing asks for their location), each with the rest of its line ("Sullivan Road, Baton Rouge, LA, USA") and "Google Maps" below them. A search goes out once three letters are typed and the typing has stopped for 0.6 s, and takes about a quarter second. **Picking a place pins the event to it:** "Pinned on Google Maps" shows under the Address box, with Google's name and line for it while the form is open, a Directions button and a button to take the pin off. The Place and Address boxes keep what the coach typed: Google's terms let an app keep a place's ID, not its name or address, so the event saves the coach's words and the pin. **Directions**, on the event's page and in the form, open that exact place in Google Maps; an event pinned with no words of its own reads "Pinned on Google Maps". Picking one of the team's own places brings its pin along. When a search can't be done (no connection, or the day's searches used up) the box offers the team's own places, and typing works as before. **Limits:** 350 searches a day in all, the owner's cap, set at Google (320 for prod, 30 for dev). Before #145 (task 523, never released) the search was OpenStreetMap's, through Photon, which saved names and addresses but took 6 to 10 seconds and knew the town's middle school by another name.
    - **A place that's only a pin says so everywhere** (#149, found in the 2026-12-02 bug hunt; the owner's go that day: "do #149"). Since 1.5.0 an event can be saved with a pin and nothing typed in the Place and Address boxes. Until #149 only its page said "Pinned on Google Maps"; everywhere else it looked like it had no place (the schedule, the chat card and Next up, Add to calendar and calendar links, reminders, change notices and RSVP emails), and changing a named place to a pin alone told the team "location removed". Now each of them says "Pinned on Google Maps" where the place's name would go, and **moving the pin is a change of place** (SCHED-6): "Practice location changed: Pinned on Google Maps", or the place's own name when only the pin moved. The coach's own name, or else address, still comes first wherever there is one.
    - **Find on Google Maps, near you; a name of your own; the address on the cards** (#164, the owner's report 2026-12-05 of 1.5.4 on dev: "searching for "Central Middle School" would not show the one nearest to me which is on Sullivan Road in Central, LA. Once it finds a place it doesnt seem to also show the address separately. I would like to be able to name the location independently of what google finds and i want the address to show on the schedule cards. This whole thing needs to work better and be easier to use and easier for parents to quickly see where to go."). Google was judging where the coach is by their connection, which put Central Middle Schools in Texas, Minnesota and Oklahoma first; and the Place box was both the place's name and the search, so a name of the coach's own found nothing.
      - **Find on Google Maps** is a button over the Place name box that opens a search of its own ("School, park, gym, or address"), so the place's name is the coach's and never a search. It lists the team's own places first, under **Used before**, each with its name and address, one tap; then up to five that Google finds, once three letters are typed and the typing has stopped for 0.6 s, each with the rest of its line, and "Google Maps" under them. With no connection, or the day's searches used up, it says so and the team's own places still work.
      - **Find places near me**, in that search, asks to use the device's location, and only on that tap (the phone's or the browser's own question; on a phone, "approximate" and "while using the app"). With it, places within about 30 miles (50 km) come first and each says how far it is ("1.0 mi", or kilometers where the device isn't set to the US, the UK, Liberia or Myanmar): the school on Sullivan Road is first. The location is rounded to two decimal places (about half a mile), kept while the app is open, sent only to Google with a search, and never saved. Once allowed, later searches are near the device without asking, and the search says "What's near you comes first". Refused or not found: "Couldn't get your location. Add the city to find a place.", and the search goes by the connection as before. Where location is switched off, or the device has none (some Android tablets), the search doesn't offer it and goes by the connection; on Android the app doesn't need location to install (#168, owner 2026-12-06: "fix it", after Google Play said 1.5.4 would no longer install on 8 devices without it).
      - **Picking a place pins the event to it.** The row over the boxes shows Google's name and line for it while the form is open, with Find a different place and Take the pin off. *A school, a park, a business:* the Place name box, if it's empty, gets the words the coach typed to find it, theirs to change ("Home field"); the Address box is left to them and says "Directions open the pin. To show the address on the schedule, type it here.", because Google's terms let an app keep a place's ID but not its name or address. *A street address* ("11526 Sullivan Road"): the Address box is filled with it, which the terms do allow for an address the person was typing. *One the team has used before:* its name, address, and pin, as saved.
      - **The Address box suggests street addresses** once a number and the start of a street are typed ("11526 Su"), near the device when that's known, with how far each is; picking one fills the box, and pins the event when it has no pin yet. So a school's address is typed once, a few letters of it, and comes with the place from Used before from then on.
      - **On the schedule's cards and the chat's event card**, a second line under the place has where exactly and the address: "Field 2 · 100 River Rd", the location note and then the address, whichever the event has; the address only under a place name, since without one it is the first line already (SCHED-1).
      - **What it adds to what the app collects:** approximate location, only when Find places near me is tapped, for finding places. The privacy policy and both stores' privacy answers say so (STORE-PRIVACY.md). The searches count against the same 350 a day.
    - **A pinned place's address, from Google, with nothing to type** (#165, the owner's report 2026-12-05 of #164 on dev: "when i search and select a location in the google search, i would like it to auto-populate the address field below it instead of leaving it blank and requiring another button click to pull it down."). Google's terms keep an app from saving a place's address ("You must not pre-fetch, cache, or store Places API content", the place's ID excepted), so the address can't be copied into the event. It's asked of Google each time it's shown instead, which the terms allow and Google's own guide recommends ("Store exempt identifiers such as the place ID to fetch fresh details").
      - **In the form**, as soon as a place is picked, the empty Address box shows the address Google has for it, whole ("10200 E Brookside Dr, Baton Rouge, LA 70818"), with "Google Maps · To show a different address, type it here." under it. It's shown in the box, not typed into it: typing an address replaces it, and that one is the coach's, saved and shown everywhere as before; clearing the box brings Google's back. An event that's edited shows it the same way.
      - **For everyone on the team**, an event pinned to a place with no address typed shows Google's: on the event's page in the address's block, with "Google Maps" under it; and on the schedule's cards and the chat's event card, the short one ("10200 E Brookside Dr, Baton Rouge") on a line of its own under the location note's, with "Google Maps" after it, wrapping to a second line rather than being cut. An address the coach typed always comes first, and then Google is asked nothing.
      - **Where it isn't:** notifications, reminders, RSVP emails, calendar links and Add to calendar, which would be saving it; they have the place's name, as before. With no connection, once the day's lookups are used up, or for a place Google has no address for, the event shows as it did before, and the form says "Directions open the pin. To show the address on the schedule, type it here."
      - **What it costs:** nothing. It's one lookup a place for each person each time they open the app (kept in memory until it closes, never saved), and the server allows 322 a day for everyone together (30 on dev) and 40 a day for one person, which can't pass the 10,000 a month Google gives free; the owner allowed up to 340 (2026-12-06), which could by a little. Once a day's lookups are used up, events show as before until midnight Pacific. Super admins see the day's count (ADMIN-1).
      - **What it sends:** the app asks BattlePlan's server, and the server asks Google with the place's ID and nothing else (the owner's pick, 2026-12-06: "do number 1 route lookups through the server"), so Google learns nothing of who is looking, not even their internet address, and the key that asks can't be copied out of the app. The privacy policy says so; no store answer changes (STORE-PRIVACY.md).
    - **A location note** (#163, owner's request 2026-12-05: "on the events card, I would like it to be so that the  address is an additional block inbetween location and assignments, and also there should be an option to add an additional note to the location like if we want to indicate more specifics about where to go, like "field 4" or "in the back" or something like that."). Under Address, an optional **Location note** box, "Like Field 4 or In the back", up to 100 characters, for where exactly once there. It goes with a place: until the event has a name, an address, or a pin, the box is off and says "Add a place or address first", and a place taken away takes its note with it. It's saved with the place, trimmed (left out when empty), comes with an edit and a duplicate, and isn't offered again with the team's past places, since a field or a door changes from one event to the next. Where it shows: SCHED-4.
    - Notes.
  - **Game fields:** opponent, home or away, arrival time ("Arrive 30 min early"), on a game or a scrimmage (#183) and no other type. The event page shows the opponent's crest beside "vs. Eagles", "@ Eagles" or "Scrimmage vs. Eagles".
  - **RSVP:** on or off (default on), with an optional deadline.
  - **Reminders:** defaults from Admin settings. **No reminders** (picked while no time is, and the default for new teams) or any of 15 min, 1 h, 2 h, 1 day, 2 days, or 1 week before; tapping No reminders clears the times picked. Admin settings' Default event reminders offers the same No reminders choice (owner's request 2026-11-08: "make sure it's possible to set events to have no reminders and to have it set to no reminders as a default"). Teams made before 2026-11-01, when new teams started with No reminders, kept the old default of a reminder the day before; those still on exactly that were switched to No reminders once, on the first night after the release that brought #48 (owner's go 2026-11-19). Teams whose admins had chosen anything else, and every event already made, kept theirs; nobody was told, and admins can turn reminders back on in Admin settings.
  - **Counters** (0/100 and the like) show under a field only once its text reaches 80% of the limit (#17).
  - **Saving.** When something keeps it from saving (a title for Other, a date, a deadline after the start, the repeat settings, or text over a limit), Save scrolls to the first field with the problem, puts the cursor there, and says what's wrong in a message screen readers hear. A **new** event (or a duplicate) whose start has already passed (all day: a day before today) asks first: "This is in the past. Save anyway?" with **Save anyway** and **Change date**, which goes to the date and opens its picker. Past events stay allowed, as for last season's games; editing one, as to fix last week's notes, doesn't ask.
  - **Notify team** (default on) and **Post to chat** (default off). The team isn't notified about an event made after it started: the server leaves out the "new event" push however the box is set, while Post to chat still posts its card (#17). An event goes in the chat only when its creator checks Post to chat, since the schedule and Notify team already cover it (owner's request 2026-11-10: "events dont need to go to the chat by default. that makes it too cluttered and redundant. only put event info in the chat when the user explicitly checks the “notify team in chat” option, or something similar to that."). Builds of the app from before then still start it checked.
  - **Repeat:** doesn't repeat (default), or:
    - **Daily**, every N days, for tournaments and camps.
    - **Weekly** on selected days, every N weeks, for practices.
    - **Ends** on a date or after a number of events, no more than 12 months out.
    - **Skip dates** for holidays and breaks: the form lists the dates it will create ("24 practices · Tue and Thu · Oct 13 – Dec 17"), and tapping one removes it.
    - Times stay the same in the event's time zone across daylight-saving changes.
    - Creating a series sends **one** notification for the whole series ("New: Practice, Tue and Thu at 6:00 PM, Oct 13 – Dec 17") and, with Post to chat checked, posts **one** event card to chat.
  - **Duplicate:** from an event's details, anyone who can create events can tap **Duplicate**. It opens this form filled in from that event.
    - Everything is copied except the date: type, title, times, time zone, location, notes, game fields, RSVP settings, reminders, and Notify team. Post to chat starts off, as on a new event, even when the original went in the chat.
    - The date is empty and gets focus, so it can't be saved as an accidental copy on the same day.
    - Nothing else carries over: no RSVPs, no Canceled state, and no link to the original's series. The copy is a new one-off event, unless Repeat is set on it.
    - Works on past and canceled events too, which covers "same game as last season".
- **SCHED-4 · MVP · Event details.**
  - Every field from creation.
  - **The place, then its address** (#163, owner's request 2026-12-05, SCHED-3). The place's block has its name, the location note under it ("Field 4"), and Directions beside them; the address has a block of its own right under it, with a map icon, clear of Directions, and can be selected to copy (screen readers hear "Address: 100 River Rd"). A place with no name shows its address in the place's block, once. A place that's only a Google Maps pin has no address of the coach's own to show (#145: Google's terms let the app keep only the pin); since #165 a pinned place with no address typed, named or not, shows the address Google has for it in the address's block, asked for when the page opens, with "Google Maps" under it (screen readers hear "Address from Google Maps: 10200 E Brookside Dr, Baton Rouge, LA 70818"), and has no address block when Google can't be asked or has none. Elsewhere the place's words carry the note in parentheses: the chat card's text, reminders, change notices and RSVP emails ("Practice today at 6:00 PM · Riverside Park (Field 4)"); Add to calendar and calendar links (SCHED-10, SCHED-11) put "Where: Field 4" first in the notes and keep the location to the place a map can find. The schedule's cards, the chat's event card and Next up show the place alone.
  - **A past event** (#35, owner's go 2026-11-16): once it has ended, a quiet **Ended** pill sits where "In 3 days" would (Canceled wins over it), the list is titled **Who said they'd go**, and the reminder line is gone. The header is as designed. In the event's menu, **Cancel event** and **Delete** come last, under a line, in the warning red (§7.2); both still ask first.
  - **The layout** (Open Field, 2026-11-06): a back row with the chevron and the screen it came from ("Schedule" from the Schedule tab, "Chat" from a chat card, "Teams" from Your schedule on Teams and "Your schedule" from its page (SCHED-2), the player's first name from a player card or RSVP history; the chevron alone from a notification, a link or a reload), with Add to calendar, Share and More on the right as round buttons in an ink outline, and no title row. Then (Boot Camp Mix, #85) the kind on a mustard tag ("GAME · HOME") with "IN 5 DAYS!" on a mustard starburst on the right; for a game against an opponent, a round red crest in an ink outline with the opponent's initial beside the title, which is white bubbly letters in a thick ink outline on a hard shadow, turned a little ("vs. Eagles", 46; Team Shirt, #104; stencil capitals at 51 before it); it steps down (to 40, 34, 29, 26, then 24) until each word fits a line whole, so a long name with large text or on a small phone wraps between words, never inside one, and "vs." or "@" stays with the first word (#74, owner's report 2026-11-20: "makes event header too big", "@ Springfield Isotopes" broken as "Springfie / ld"); a longer title steps down the same way, to take little more room than a short one: it keeps to one line at 46, 40 and 34 and to two from 29 down, so "Practice" is 46 and "Scrimmage vs. CHEF middle school" is 29 on two lines, and only a title too long for two lines at 24 takes more, never cut short (#184, the owner 2026-12-11, of that title at 46 on four lines of his phone: "make the title of the event card take up much less vertical space on the screen so that i dont have to scroll down as far to get to the content", then "the size of the text can be that big if it's a short title but has to shrink as more characters are added"); under the countdown's starburst a title whose first line runs on under it starts a few px lower, so the lettering its turn lifts stays clear of it (#184); "Who's going" keeps RSVP for a player beside it while both fit and puts it under the heading when they don't; when, in bubbly letters in an ink-outlined box, turned a little ("Sat, Oct 31 · 10:00–11:30 AM"); and one ink panel of detail rows, split by ink lines, each with its icon on a mustard round badge (the other zone's time and arrival, the place with **Directions** as a blue push button, repeats, opponent, reminders, notes, and Assignments, where an open slot's "open" is underlined). Under the answers, the counts are four big bubbly numbers in an ink outline, Going green, Maybe orange, Can't go salmon, No reply white (ink-free on Light: the text color), each labeled under it in small capitals; then "10 of 12 players going", and for each answer an ink label in its color ("GOING · 10"), and its people, each on a row ruled off by a ball chain from which their dog tag hangs (in their color when going, plain while maybe, can't go or not answered), their name, and a round badge in the answer's color with its icon.
  - Large **Going / Maybe / Not going** buttons, three outlined across the width with the picked one in its candy color, and under them **Add a note** ("Leaving at halftime"). Tapping the chosen answer again clears it, as everywhere the buttons show (below). On a team, one set per player you answer for, under "Is Luke going?", "Are you going?" for your own player, or "Are your players going?"; in a group, your own (PLAYER-6). Someone with nobody to answer for gets the PLAYER-6 empty states instead.
  - The same buttons without opening the event (the owner's request, 2026-10-26; on the card since 2026-10-28): on the schedule list, and on Your schedule (SCHED-2), an upcoming event I can still answer has **Going**, **Maybe** (where the team allows it), and **Not going** across the bottom of its card, under the counts, a row per person I answer for, named ("Emma", or "You" for my own player and in a group), with a coral dot while it's unanswered. The buttons are pills: the chosen answer is filled in its color (mint, lemon, or the warning red with white text); with no answer all three are outlined; tapping the chosen one again clears it, back to No response, as on the event's page and the chat's event card. Closed or ongoing events show the answer but it can't be changed there; canceled and past events have no row. Notes are on the event's page. The rest of the card opens the event.
  - **Who's going:** four big counts (Going, Maybe, Not going, No reply; three with Maybe off), then "10 of 12 players going" on a team (none with no players) or "6 of 9 going" in a group, then the people grouped by answer ("GOING · 10"), a row each with their icon, name and number, their note in quotes, "Answered by Tasha R.", and the answer's mark. On a team, the lists show players only; in a group, everyone. A player is named by their first name and their last name's initial, "Easton L. #5", with both initials on the dog tag, so two players with one first name can be told apart without the number (#173, owner 2026-12-06: "add a feature that adds lastname initial to the list of players in the event cards so i can more easily tell which player it is when two players have the same first name, other than by looking at the number."); RSVP for a player names them the same way. A one-word name stays as it is, and a suffix (Jr., Sr., II to V) is skipped. Their own answer rows still say just the first name ("Is Easton going?").
  - Actions for everyone: Add to calendar, Share, Directions.
  - Admin actions: Edit, Cancel event, Delete in the More menu, and, for team admins and super admins, **RSVP for a player** (on a team) or **Set RSVP for someone** (in a group) beside the Who's going heading.
  - **Duplicate**, for anyone who can create events (SCHED-3).
  - Events in a series show "Repeats weekly on Tue and Thu until Dec 17".
- **SCHED-5 · MVP · RSVPs.**
  - The answers are **Going**, **Maybe**, and **Can't go** (called Not going until Boot Camp Mix, #85, whose design names it so; the reminder emails and the answer page say it too). They're push buttons: the panel color in an ink outline on a hard shadow; picked, the answer's color (green, orange, or Can't go's salmon `#FF8A80`) with its icon, pressed onto its shadow; 50 tall on the event's page and 36 on the cards. On the cards (the schedule's, Your schedule's, and the chat's event cards and Next up) an answer that isn't picked is a flat pill in the page's outline color, with no fill, shadow, or shine, so each card shows one candy, the answer picked (#133, owner's go 2026-11-30: "do #133"); the event's page keeps three push buttons.
  - One tap, instant, and it works offline.
  - Change your answer any time before the deadline; after it, only admins can change answers.
  - **A locked answer is drawn flat** (owner's go 2026-11-17, #53): where it can't change (past the deadline for members, once the event has started on the schedule, on an archived team, or for a super admin viewing), the three buttons give way to one tag at the start of the row: the answer's icon and word on its candy (green, orange, or Can't go's salmon), with no lip, raise, or outline, or "No reply" in muted text, outlined. The row keeps its height, so nothing moves when the deadline passes. A locked row on a schedule card has no "yours to answer" dot. Screen readers hear "Going. RSVPs are closed." Admins keep the buttons until the event starts.
  - The requirement was Going / Not going. **Maybe** is a recommended addition: on by default, and each team can turn it off (TEAM-5).
  - Not answering shows as "No reply". One rule wherever the buttons show (the event's page, the chat's event card, the schedule list, and Your schedule): tapping the chosen answer again takes it back to No reply, and a snack bar says **Answer cleared** with **Undo**, which puts the answer and its note back (#44, owner's go 2026-11-19: "do #44"). There's no separate Clear link, and a double tap that clears an answer is never silent. Whoever may give the answer may clear it, under the same deadline; if the deadline passes before Undo, Undo says RSVPs are closed.
  - On a team, there's one RSVP per event and player, answered by the member who is the player, its guardians, or admins; in a group, one per member, their own (PLAYER-6).
- **SCHED-6 · MVP · Editing.**
  - Changing the date, time, or location notifies everyone except people who said Not going ("Practice moved to 6:30 PM"). Moving the place's pin on Google Maps is changing the location, even under the same name (#149), and so is changing its location note (#163): "Practice location changed: Riverside Park (Field 2)".
  - **Notify team on an edit** (#179, owner's go 2026-12-09: "do #179", after asking how to add an event late at night without disturbing anyone). Once an edit changes the date, start or end time, all day, or the place (its pin and location note too), and on "This and following" the repeat days or end, the form shows **Notify team** under the reminders, checked, as such a change always told the team. Unchecked, nobody is told of that change; its RSVPs and reminders still follow it. Each edit starts checked again, and putting the change back hides the box. Edits to anything else (title, notes, RSVPs, reminders), and any edit of a canceled event, tell nobody, so they show no box, and Post to chat stays a new event's alone. A single event, "This event", and "This and following" all take it. Apps from before it show no box and tell the team as always.
  - For repeating events, admins choose "This event" or "This and following events".
    - **This event** changes only that event. It stays in the series, and later series edits leave its changed fields alone.
    - **This and following** applies the change to that event and every later one, including the repeat days and end date. Extending the end date is how a season that runs long gets more practices.
    - Events that still fall on a repeat day keep their RSVPs. Changing the days or shortening the series removes events, and their RSVPs go with them. The confirmation says so: "Removes 4 practices; 9 people had answered."
    - Past events are never changed by a series edit.
    - A series edit notifies the team once, not once per event.
- **SCHED-7 · MVP · Cancel vs. delete.**
  - **Cancel** keeps the event on the schedule, struck through with a "Canceled" badge, closes RSVPs, and notifies the team.
  - **Delete** removes the event without notifying anyone. Its confirmation suggests canceling instead if the event is within 7 days.
  - For repeating events, both ask "This event" or "This and following events". Canceling or deleting the rest of a series notifies the team once.
  - **How it's canceled** (#171, owner 2026-12-06: "give the option to post to chat when an event is cancelled", and "an option, so it can be checked or unchecked. sometimes events should be able to be canceled silently"). The Cancel event question (from the event's menu, Delete's **Cancel instead**, and a series' "This and following events") has a **Note (optional)**, one line of up to 200 characters ("Rained out, makeup TBD"), and two checkboxes:
    - **Notify team**, checked: the cancel push goes out as before, with the note after it ("Canceled: Practice, Tue 6:00 PM · Rained out, makeup TBD"). Unchecked, nobody is notified.
    - **Post to chat**: the chat gets the event's card marked Canceled, with the note, sent by the person who canceled it; it sends no push of its own, so nobody hears twice. It starts checked when the event hasn't ended and starts within 7 days, and unchecked further out, so far-off changes don't clutter the chat. A series posts one card for all of them: "9 practices canceled, starting with this one."
    - Unchecking both cancels silently. The note shows on the event's page under its time, on its card, and in the chat preview. Apps from before this ask nothing and cancel as before: the push, no chat post, no note.
- **SCHED-8 · MVP · Reminders.** A push at each reminder time to people who said Going or Maybe or haven't answered, but not Not going: "Reminder: Practice today at 6:00 PM · Riverside Park". On a team, reminders go to each player's member and guardians, and always to coaches and members not linked to a player; in a group, to members by their own answer (PLAYER-7).
  - **A reminder already due when it's saved isn't sent** (#180, owner's go 2026-12-09: "do #180"). An event made, imported, or moved so that one of its reminder times has already passed skips that reminder: saved at 9:02 PM for 9 PM tomorrow with 1 day before, nobody gets "Reminder: … tomorrow" a few minutes later. The next reminder still ahead goes out as usual. An edit that doesn't move a reminder (a new title or notes) keeps one that fell due a moment before it and hasn't gone out yet, since reminders go out every 5 minutes.
  - **All-day events** start at midnight, so their reminders go out at **6 PM** in the event's time zone instead: 1 day before is 6 PM the evening before, and 2 days or a week before, 6 PM that day. The form offers them only 1 day, 2 days, and 1 week. A minute or hour reminder an all-day event carries anyway (from the 1.0 app, an import, or an older event) goes out at 6 PM the evening before too, once, and its page says "Reminders 1 day before, at 6 PM" (owner's request 2026-11-01).
  - **A reminder by hand:** the event's menu has **Post a reminder in chat** for team admins and the event's creator, after asking. It posts the event in the chat, marked Reminder, with its live RSVPs, the answer buttons, and how many players haven't answered, and the same people get the reminder push. Not on a canceled or finished event; once an hour per event.
    - **Who gets the push** (#161, owner's request 2026-12-05): while the event still takes answers (RSVPs on, not started, before its deadline), the question asks: **Only people who haven't RSVP'd**, picked first, with how many haven't ("3 players haven't answered" on a team, "3 people haven't answered" in a group), or **Everyone except Can't go**, the reminder as above. With everyone answered, the first is off ("Everyone has answered") and the second picked. Once answers close, or on a team with no players, it only asks whether to post, for everyone except Can't go.
    - **Only people who haven't RSVP'd** reaches, on a team, the members and guardians of each player with no answer, and nobody for themselves, so not coaches or members not linked to a player; in a group, the members with no answer of their own. Its push tells them they haven't answered: "You haven't RSVP'd yet: Practice tomorrow at 6:00 PM · Riverside Park", or for a guardian "Emma hasn't RSVP'd yet: …", "Emma and Liam haven't RSVP'd yet: …", and "You and Emma haven't …" for a player who is also a guardian. The card in the chat is the same either way. Answers closing while the question is up: "RSVPs are closed for this event." Apps from before it send no choice and get everyone except Can't go.
  - **One event never holds up the rest** (#150): reminders go out every 5 minutes, and an event whose reminder can't be worked out or sent is passed over and tried again on the next run; still failing an hour after it fell due, it's left without that reminder until it's next edited. Before, the run stopped at the first event that failed, which came first again on every run, so one bad event could stop every team's reminders.
- **SCHED-9 · MVP · Time zones.**
  - Times show in the viewer's time zone: the one they picked under **Profile → Time zone** (SET-7), or, on Automatic (the default), the device's.
  - If the event's time zone is different, both appear: "6:00 PM CDT · 7:00 PM your time".
  - All-day events never shift to another day.
  - **An event keeps its team's time** (the owner's request, 2026-12-02): a new event starts in its team's time zone, never the device's or the viewer's, so a coach away on a trip who makes a 6 PM practice makes it 6 PM where the team is, and sees that beside their own time. The form's Time zone row can still set another zone for one event, such as an away tournament. Teams and events store an IANA ID and the rules refuse anything not shaped like one; a zone the server doesn't know reads as UTC there, as it does in the app (#150).
  - Time zones are shown by the names people know them by (the owner's request, 2026-10-26): the US and Canada's first, as "Central Time (Chicago)" or "Mountain Time (Phoenix)", then the rest of the world by city and offset from GMT, "Berlin (GMT+1)", in Create team, Team settings, and the event form. Search finds a zone by its name, city, or ID. What's stored is still the IANA ID ("America/Chicago").
- **SCHED-10 · MVP · Add to calendar.** The native calendar sheet on iOS and Android; an .ics download on web.
- **SCHED-11 · v1.1 · Calendar subscription.** Built (task 138). A private link that keeps Google, Apple, or Outlook Calendar in sync with the schedule, so a time change or a rainout reaches the calendar a player or guardian already checks (ARCH §6.15).
  - **Where:** **Calendar link** in Team settings, under Just for you: a link for that team, or, under **All my teams**, one for every team you're on, including teams you join later. A link is made only when asked (**Make my calendar link**).
  - **Sync to my calendar** (#22, owner's go 2026-11-16): a quiet row at the top of Upcoming, a muted icon, words, and chevron, which scrolls away with the list. On a team's Schedule it opens that team's calendar link ("‹ Schedule"); on Your schedule's See all (SCHED-2), the link for every team ("‹ Your schedule"), with no team to choose. Not on Past or Calendar, and not for a super admin viewing a team they aren't on.
  - **Adding it:** buttons for Google Calendar, Apple Calendar (on an iPhone, iPad, or Mac, where its links open), and Outlook, and **Copy link** for anything else. Google Calendar adds links on its website, not in its phone app: on a phone the button opens the website, and once it's added the calendar shows in the app too.
  - **What's in it:** every event from 60 days back through the next 12 months, with its title (a canceled one starts "Canceled:"), time (all-day events stay on their dates, SCHED-9), place, notes, arrival time for games and scrimmages, and a link that opens it in BattlePlan. A link for all your teams puts the team's name before each title. Nothing else: no names, answers, or roster.
  - **Staying in sync:** each calendar app checks the link on its own schedule. Apple Calendar and Outlook check about every hour; Google Calendar can take up to a day. The screen says so, and when a calendar last checked the link.
  - **It's private:** anyone with the link sees that schedule, so the screen says not to share it. **Reset link** turns off the old link (calendars using it stop updating) and makes a new one; **Turn off** stops it. Each person has at most one link per team and one for all teams.
  - **Leaving:** once you leave a team or are removed, its events drop out of your links. A disabled or deleted account's links stop working.
- **SCHED-12 · v1.1 · Follow-ups.**
  - Admins can "Nudge" people who haven't answered; it also happens automatically 24 h before the RSVP deadline.
  - Guest counts (+1, +2).
- **SCHED-13 · Later.**
  - Attendance tracking: who actually came.
  - RSVP and attendance reports with CSV export.
  - Game scores.
  - Volunteer and snack sign-ups (built as assignments, SCHED-15).
  - Carpools.
  - Season availability surveys.
- **SCHED-14 · v1.1 · Answering without opening the app.** The people who don't answer tend to be the ones who rarely open the app, so they can answer from an email (ARCH §6.15). Built for now as a button (task 286), at the owner's request: emails go out only when a coach sends them.
  - **Email people who haven't RSVP'd**, in the event's menu, for team admins and the event's creator, while the event takes RSVPs, hasn't started, and is before its deadline. It emails everyone linked to a player with no answer yet (the player, when they're on the team, and their guardians), one email per person naming their players, but not the person sending. It asks first, with the count ("Email 3 people who haven't RSVP'd?"), and says when there's no one to email. Each person gets at most one a week per event; sending again that week emails only people who haven't had one (2026-11-01, the owner's request).
  - **Daily limits:** 15 RSVP emails a day per team, within the bulk room left in the day's one email budget (#47, ADMIN-7), which keeps the rest for setup and account emails. An email that doesn't send doesn't count: that person can be emailed again. When today's limit leaves some out, the question and the result say so ("Try again tomorrow when the limits are reset to email 4 more."), and sending again on a later day emails only the people left out. With none left today: "Today's RSVP emails are used up. Try again tomorrow when the limits are reset."
  - **The email** names the team, the event, its time and place, and asks about each of the person's players on their own (PLAYER-11): "Is Emma going?" ("Are you going?" for their own player), each with their own **Going**, **Maybe** (when the team allows it, TEAM-5), and **Not going**, and says who sent it.
  - **Answering:** each answer opens a small page on getbattleplan.app that lists each player on their own, with their own answers and optional note: the answer tapped is picked for that player, and the others show what's saved. **Send** saves each player given an answer and leaves the rest as they were. Opening the link never answers by itself, because email services open links to check them; Send does. No sign-in: the link works only for that person, that event, and the players it names, until the event starts or its deadline passes, and it can change the answer until then. The page says who's answering, and offers to open the event in BattlePlan.
  - Every answer follows SCHED-5 (the deadline, whether Maybe is allowed, who may answer for whom) and is recorded as that person's answer.
  - **Later** (tasks 287 to 290): Going, Maybe, and Not going buttons on event notifications (the iPhone and Android apps show all three; Chrome and Edge show Going and Not going), and reminder emails sent on their own to people who can't get notifications, with **Stop these emails** and a Settings switch.
- **SCHED-15 · 1.1 · Assignments.** An event can have assignments: tasks such as **Snacks**, **Drinks**, **Scorekeeper**, **DJ** (#152, owner 2026-12-05: "Under assignments, the options are Snacks, Drinks, Scorekeeper, and Other. Keep those but add "DJ" as an option."), or **Other** (the admin names it, "Field setup"), each with optional details ("Halftime oranges") and at most one person. They're a secondary part of the event, so an **Assignments** row sits last among the event's detail rows, above the RSVPs: "3 of 4 taken", "2 open", or "You: Snacks" for your own. It shows for members once the event has assignments, and always for admins, to add the first. It opens the list (route `/g/{groupId}/schedule/e/{eventId}/assignments`).
  - **Volunteering:** anyone on the team taps **Volunteer** on an open task, and **Drop out** on their own. Guardians volunteer as themselves. If someone else took it a moment before, the app says so.
  - **Admins** (and super admins, §3) add assignments (up to 20 an event), assign anyone on the team (or assign someone as they add it), make a task open again, edit its kind and details, and remove it.
  - Each task shows who has it: "Open", "You", "Alex Kim volunteered", or "Assigned to Alex Kim".
  - Each kind has its own icon on a candy color: Snacks a cookie, Drinks a cup, Scorekeeper a scoreboard, DJ headphones (on bubblegum, which none of the others use), and Other a check. An app from before #152 knows no DJ, so it shows a DJ task as Other: by its details if it has some ("Warm-up playlist"), else as "Other", and an admin who edits one there saves it as one of that app's kinds.
  - Assignments go with their event when it's deleted, and with the team. Someone who leaves the team, or deletes their account, comes off their tasks, which are open again.
  - No notifications yet (a reminder for the person on a task would be a later addition).

**Acceptance (MVP)**

- A coach can create a weekly practice through the end of the season in under a minute, skipping holiday dates, and the team gets one chat card and one notification for it.
- A coach can duplicate last week's game, change the date and opponent, and save it in under 30 seconds.
- Canceling one practice in a series leaves the others unchanged; moving the rest of a series from Tue/Thu to Mon/Wed removes the remaining Tue/Thu practices with their RSVPs and leaves past practices untouched.
- An RSVP made on a phone shows on the web within a few seconds.
- A canceled event is clearly marked everywhere and notifies everyone who hadn't said Not going.

### 6.8 Documents (DOC)

- **DOC-1 · MVP · Documents tab.**
  - Pinned items first, then everything else.
  - Each row shows a type icon or image thumbnail, the name, size, who added it, and when.
  - Sort by Recent or Name, and filter by typing part of a name.
  - Empty state: "Share schedules, forms, and playbooks with your team."
  - **When it can't load** (#40): a document the app can't read is left out and reported once, so the rest show. A list that stops before showing anything says "Couldn't load this" with **Try again**; one that stops after keeps its documents under a slim "Couldn't refresh. Try again". A document's page that can't read its document says it couldn't load, with Try again.
- **DOC-2 · MVP · Upload files** (if you're allowed).
  - PDF, images, Word, Excel, PowerPoint, text, and CSV, up to 10 MB each (STORE-1).
  - Rename before uploading, add an optional description, and see progress with Cancel.
  - If the team's storage is full, uploading is disabled with the message from STORE-4.
- **DOC-3 · MVP · Add links.** A name and a URL, such as a Google Drive folder, a sign-up form, or a league website. Links open in the browser.
- **DOC-4 · MVP · Open.**
  - PDFs and images open in an in-app viewer. A photo shows on black, and its bar is black with the name, Back, Download, Share, and the menu in white, with no title drop, in every color scheme (#71, owner's report 2026-11-20: in Light blue the name was navy with a white outline on the black bar, and Back nearly invisible).
  - Other types open in the phone's default app, or download in the browser.
  - Share and Download work everywhere.
- **DOC-5 · MVP · Manage.**
  - The uploader and admins can rename, edit the description, and delete (with confirmation).
  - Admins can pin and unpin.
- **DOC-6 · MVP · Notify.** Uploading sends a "New document: Fall roster.pdf" notification, following each member's notification level. The uploader can switch "Notify team" off.
- **DOC-7 · v1.1.** Folders (one level deep), and a Photos section that collects every photo shared in the team's chat.
  - **Photos** is built (the owner's go, 2026-10-26): the first row of the Documents tab opens every photo shared in the team's chat, newest first, as a grid of squares, without deleted messages or people I blocked. A tap opens the chat's photo viewer, which swipes through them, with Share and Save. Folders aren't built yet.
- **DOC-8 · Later.** Version history, comments, and e-signatures for waivers.

### 6.9 Notifications (NOTIF)

- **NOTIF-1 · MVP · Asking permission.**
  - Ask after the person joins or creates their first team, never on first launch.
  - Show a short explainer first: "Get notified about messages, schedule changes, and reminders."
  - If they decline, Profile → Notifications explains how to turn notifications on.
- **NOTIF-2 · MVP · What sends a notification.**

  | Activity | Who gets it | Push at "Important only"? | In notification center | Release |
  |---|---|:-:|:-:|---|
  | New message or photo | Everyone except the sender | No | — | MVP |
  | Reply to your message | The person replied to | **Yes** | ✓ | MVP |
  | New poll | Everyone except the creator | No | ✓ | MVP |
  | Poll closed | Voters (on one vote per player, whoever cast a player's vote) | No | ✓ | MVP |
  | Your player's vote replaced by another guardian (POLL-7, #96) | The guardian whose vote it was | **Yes** | ✓ | MVP |
  | New event | Everyone | No | ✓ | MVP |
  | Event changed or canceled | Everyone except Not going\* | **Yes** | ✓ | MVP |
  | Event reminder | Going, Maybe, No response\* | **Yes** | ✓ | MVP |
  | New document | Everyone except the uploader | No | ✓ | MVP |
  | Added to a team; made an admin | That person | **Yes** | ✓ | MVP |
  | Player request: a claim or a pending player (PLAYER-3, PLAYER-4) | Team admins | **Yes** | ✓ | MVP |
  | Player request approved | The member who asked | **Yes** | ✓ | MVP |
  | Content reported | Team admins | **Yes** | ✓ | MVP |
  | Storage 90% full, or full (STORE-3, STORE-4) | Team admins | **Yes** | ✓ | MVP |
  | @mention (CHAT-14) | The people mentioned; everyone, for an admin's @everyone | **Yes** | ✓ | v1.1 (built) |
  | Announcement (CHAT-15) | Everyone except the sender | **Yes** | ✓ | v1.1 (built) |
  | Direct message (CHAT-19) | The other person in the conversation | **Yes** | — | MVP |
  | RSVP nudge | People who haven't answered\* | **Yes** | ✓ | v1.1 |

  \* For players, these go to the member who is the player and to the guardians of the matching players, and to coaches and unlinked members; in a group, to members who answered for themselves (PLAYER-7).

  Plain chat messages and direct messages don't appear in the notification center; unread counts and Messages cover them (CHAT-9, CHAT-19).

  Admins can email the people who haven't RSVP'd, who answer from the email (SCHED-14). Answer buttons on pushes, and reminder emails sent on their own, come later.
- **NOTIF-3 · MVP · Notification settings for each team.**
  - Set them from Team settings ("Notifications for this team") or from Notification settings (Profile → Notifications), which every team's page links to at its foot as **Notification settings for all teams** (#28). They sync across your devices.
  - **Level:** All activity, Important only, or Off. It starts where the team's admins set Notifications for new members (TEAM-5), All activity unless they picked another, and the person can change it any time.
  - **Mute** for 1 hour, 8 hours, 1 week, or until unmuted. Muted teams show a muted icon, and their unread counts turn gray.
  - These settings control pushes only. Notification-center items and unread counts still appear, so nothing is lost.
- **NOTIF-4 · MVP · Global switches.** Notification settings (Profile → Notifications, or the gear on the bell's page) has switches for Messages, Direct messages (CHAT-19), Replies, Mentions (v1.1, CHAT-14), Polls, New events, Event changes, Reminders, and Documents. They apply to every team. Announcements have no switch (CHAT-15).
- **NOTIF-5 · MVP · Wording.** The title is the team name, or for a direct message the sender's name, with the message alone as the text ("See you at 6", "Sent a photo", CHAT-19). Examples:
  - "Alex: Field 3 is open"
  - "Alex replied to you: Sounds good"
  - "Alex mentioned you: Can you bring the cones?" (CHAT-14)
  - "Announcement from Coach: No practice Friday" (CHAT-15)
  - "Alex sent a photo"
  - "Alex created a poll: Pizza after the game?"
  - "New game: vs. Eagles · Sat Oct 18, 10:00 AM" ("New scrimmage: Scrimmage @ Hawks · …" for a scrimmage, #183)
  - "Emma, Liam: Practice today at 6:00 PM" (to a guardian; no names for a member's own player)
- **NOTIF-6 · MVP · Tap to open.** Tapping a notification opens the exact message, poll, event, or document, switching teams if needed.
- **NOTIF-7 · MVP · While the app is open.** A small in-app banner appears instead of a system notification. Nothing appears if you're already in that team's chat, or in that conversation (CHAT-19).
- **NOTIF-8 · MVP · Grouping.** The phone's notification list groups BattlePlan notifications by team.
- **NOTIF-9 · MVP · Web.**
  - Browser notifications work after permission is granted, even with the tab closed.
  - On iPhone and iPad they work only after "Add to Home Screen". iOS Safari users see a tip saying so. Once the iPhone app is listed (Phase 4), the tip also links to the App Store.
- **NOTIF-10 · MVP · Multiple devices.** Every signed-in device gets notifications. Signing out stops them on that device.
- **NOTIF-11 · MVP · Notification center.**
  - A **bell** in the header, on every platform, with a count of unread items (up to 99+).
  - **Where you are decides what it covers** (owner's request 2026-11-10: "when the user is in the team or group, would it be a good idea to have the notifications bell only show notifications related to the group, but when the user backs out to the higher level view it shows all notifications?", then "go"):
    - **On Teams**, the bell counts and opens activity **across all your teams**, newest first, loading 30 at a time. Each item shows the team, an icon, a one-line summary, and the time, as plain rows between hairlines.
    - **In a team or group**, its header's bell counts and opens **only that team's** activity, in the team's color scheme. The team is the same on every row, so each row shows the summary (up to two lines) in the team name's place.
    - While another team has news, the **arrow back to Teams** has a small coral dot: unread items the bell on Teams counts that this team's bell doesn't, or another team's unread messages (CHAT-9; a muted team's don't count). It's the header's one dot (#13, owner's go 2026-11-16). Screen readers hear "Back to Teams", and "Back to Teams, news in your other teams" while the dot shows, and its tooltip says the same.
  - The rows are plain: every icon on a quiet disc and every time in muted text. An unread item has a small coral dot by its time and a bolder title (#12, 2026-11-16; until then a coral icon disc and a coral time).
  - Tapping an item opens the exact place, switching teams if needed, and marks it read. "Mark all as read" clears the rest of the list it's on: every team's on Teams, or only that team's.
  - A gear beside Mark all as read, "Notification settings", opens Notification settings (NOTIF-4), so what you're told about is one tap from what you were told (#28).
  - It lists everything marked "In notification center" in NOTIF-2. Plain chat messages aren't listed.
  - Items appear even when pushes are muted or off for that team. Activity from people you blocked never appears.
  - Read state syncs across devices. Items older than 90 days are removed automatically.
- **NOTIF-12 · v1.1.**
  - App icon badge: the number of unread notification-center items.
  - Mention notifications. Built with CHAT-14 (task 135).
  - A "Hide message text in notifications" option.
- **NOTIF-13 · Later.**
  - Quiet hours.
  - Email for anything beyond event reminders and nudges (SCHED-14), or a daily digest.
  - SMS, which costs money per message.
- **NOTIF-14 · MVP · Delivery that doesn't drop or repeat** (#41). A push that hits a passing error is sent again, a few times over about 20 seconds, only to the phones it missed, so nobody gets the same push twice. A notification that fails partway is finished within a minute or two: the notification-center items not written yet (one already read stays read) and pushes to the people not reached yet. One that can't go out within 10 minutes isn't pushed at all, since a late "Practice moved to 5:00" is worse than none; its center item, if written, still shows.

### 6.10 Profile and settings (SET)

- **SET-1 · MVP · Profile.** Photo (cropped to a circle) and display name, used on every team. The photo is on **Profile → Your icon** (SET-8), at 96 px with Add a photo, or Change photo and Remove photo. A picked photo opens **Crop photo**: drag it and pinch to zoom inside the circle, which is what others see; right under the photo, the zoom slider and that line of help, then **Discard** and **Use Photo** side by side, the page's own buttons (#156, owner's request 2026-12-05: "make the "use photo" button more prominent instead of tucked away in the corner on camoflage. I suggest moving the pinch or slide to zoom feature up so its right under the photo and then put a "Use Photo" button under that, along side a "Discard" button that sends you back to the "your icon" page"; Use photo was small text in the header's corner). Discard, like the header's ✕, goes back to Your icon, or to setup's photo step, with nothing saved. Setup's photo goes through the same step. Removing or changing a photo deletes the old one, so earlier messages that showed it show initials instead; the name changes in **Name**'s dialog on Profile (§5.1). The email shows on Sign out ("Signed in as …"); it changes in Sign-in methods. **Phone number** (#157, owner's request 2026-12-05: "add the ability to add a phone number to your user profile at the top level and when you go to add a phone number to your profile on the group/team it should edit it for the user's overall profile"): one number on your profile, under Name. Its row shows it, or "Add it once and share it with any team"; its dialog takes a number with a digit, up to 30 characters, says that no team sees it until you share it there and that a new number changes it on every team you share it with, and has **Remove my phone number** when there is one. Sharing it is still each team's choice (TEAM-10).
- **SET-2 · MVP · Color schemes.** The app has one look, **Boot Camp Mix**, in twelve color schemes: **Army green**, **Black** (the default, in Noir's look since #151; owner's request 2026-11-10: "make the dark theme the default theme", stored as `dark`), **Light**, **Sky Blue**, **True Royal** (Royal & Yellow until #125, Royal & Gold until #117, Candy Pop until #90), **Central Wildcats**, **Geaux Tigahs**, **Graphite** (in Nightfall's look since #151), **Navy Steel**, **Forest**, **Desert Tan**, and **Sugar Rush** (§7.4; #85, owner's pick 2026-11-22: "let's replace the existing themes with these 3 themes", then #86 the same day: "add 4 new themes to the UI", then #89 the next: "add Slate & Coral theme but call it "Graphite". Also add the Teal Wave theme.", "Add Navy Steel theme to the app, as well", "also add the Forest & White theme, but call it "Forest" and make the forest green a tiny bit darker.", then #90: "update the sky blue theme to be like the new mockup with the white boxes and replace the candy pop theme with the Royal and Gold theme.", "Add the Tropic Blue theme to the app as well.", "also add the Desert Tan theme to the app if it's not already in there.", then #98: "also add the Sugar Rush theme as another theme option.", then #105, 2026-11-27, which took #89's Teal Wave out: "You can get rid of Teal Wave.", then #106 the same day, which took #90's Tropic Blue out: "Remove the tropic blue theme so that there's 12 themes, an even number.", then #117 the same day, which made Royal & Gold Royal & Yellow and put Graphite's coral where four schemes had red: "change the royal and gold theme to royal and yellow - make the gold a little bit more of a candy/lemon yellow color. on the themes, i like how the graphite theme has coral instead of red. Replace the red with coral on the black, army green, sky blue, and royal blue themes.", then #151, 2026-12-03, which put two new schemes in the places of two: "Replace two themes in the app. Replace Graphite with Nightfall, and then replace Black with Noir."). Sky Blue, Central Wildcats and Geaux Tigahs keep the stored values they had in Open Field (`sky`, `wildcat`, `purplegold`), and Navy Steel and Forest take Open Field's Navy and Forest green's (`navy`, `darkarmy`), so whoever had picked one gets it back as it is now; True Royal has Candy Pop's place and its stored value (`candypop`: Royal & Gold took it in #90, #117 renamed it Royal & Yellow, and #125 True Royal), so a pick of Candy Pop, Royal & Gold or Royal & Yellow shows True Royal and is never rewritten; Black and Graphite keep their names and stored values (`dark`, and `graphite`, new with #89) in Noir's and Nightfall's looks, so the default and every pick of either show the new look with nothing rewritten, and an app from before #151 still draws the old ones (#151, ARCH D96; the names went back the next day, owner 2026-12-04: "Even though we replaced the Black and Graphite themes i didnt want to get rid of the names. Please rename Noir to "Black" and then rename Nightfall to "Graphite""); Desert Tan and Sugar Rush are new (`deserttan`, `sugarrush`). Each is drawn as the app ships it unless a super admin changes its colors in the Super Admin Panel's **Themes** (ADMIN-10, #88). The other Open Field schemes, Teal Wave (`tealwave`, #89 to #105), Tropic Blue (`tropicblue`, #90 to #106), and the themes saved in the Super Admin Panel's Themes (ADMIN-10) left the pickers. A pick of one of them is read as the closest of the twelve and never rewritten: Scoreboard as Black (in Noir's look since #151); Sky Blue Pop as Sky Blue; Teal Wave as Graphite, the closest to it by color when it left (#105); Tropic Blue as Sky Blue, the closest to it by color (Royal & Gold, now True Royal, was next), which keeps its white panels under navy lettering, its yellow trim, and a blue camouflage; and a saved theme as Light when its page is light, else Black (and Black when it's gone). So someone who picked Scoreboard sees Black, and an app from before #85 still shows them Scoreboard; an app from before #89 shows a pick of `graphite` (or, before #90, Tropic Blue or Desert Tan, or, before #98, Sugar Rush) as their default. `tealwave` and `tropicblue` stay values the server accepts, since an app from #89 to #105 still offers Teal Wave, and one from #90 to #106 Tropic Blue, draws it, and saves a pick of it; the theme editor no longer lists either, and colors saved for them are never read again. A team's admins (and super admins) set the **team's default color scheme** in **Admin settings → Look → Team color scheme** (Group color scheme in a group), its own page, whose row says the default ("Army green") or "System default" (#32, #73), next to the chat look (owner's request 2026-11-08: "make sure the team admin sets the default theme for the team and that users can override but only if they explicitly choose a different theme."). Its page lists **System default** first ("Everyone sees their own default": no team default, so each member sees their own Default color scheme; checked until one is set, and tapping it takes the team's default away), then the twelve (#73, owner's request 2026-11-20: "allow a team admin to be able to set the theme to system default which means if you reset it, each user just gets their theme for that team reset to their default theme they have in the overall app."). Under them, **Reset for everyone** (owner's request the same day: "a team admin can reset it for everyone if they want. add a button for that with a confirmation to the team admin settings") asks "Reset everyone's color scheme?" ("Everyone will see Thunder in Army green. They can still pick their own afterward.", or with System default "in their own default color scheme"), then takes back every member's own pick for the team, the admin's too, and says how many ("Reset for 2 people."; "Nobody had picked their own."); everyone then sees the team's default, or with System default their own default, and can pick their own again. It's audited, and a super admin can do it on any team. A new team has none set, so nothing changes for anyone until an admin picks one; a new season keeps it (TEAM-16). What each member sees on a team is, in order: their own **explicit pick** for it, else the team's default, else their personal **Default color scheme**, else Black. **Team settings → Color scheme** lists the team's default first, as "Team default (Army green)" ("Group default" in a group), checked while they have no pick of their own, then the twelve with a short line under each; tapping one of them is an explicit pick, which only changes how that team looks for them, and tapping the default row takes the pick back, so later changes an admin makes reach them again, live. With no team default set, the first row reads "Your default (Black)" and follows their Default color scheme. Only that tap saves a pick: nothing writes one on joining, on opening the screen, or by migration, and picks saved before 2026-11-08 stay as they are. The **Default color scheme** on Teams (and Profile's **Color scheme** row, which names it, #28) themes Teams, Profile, Messages, and settings, and every team or group without a pick or a team default, including ones they join later. A super admin looking at a team they aren't on has no Color scheme row there and sees it in their default. Accounts from before 1.1 start from their old theme: Gumdrop Army becomes Army green, Gumdrop Pop Dark becomes Navy (Black from #85, Navy Steel since #89), Gumdrop Pop Light and Gumdrop Candy become Light, and Gumdrop Arena becomes Black (in Noir's look since #151). Accounts that never picked one (System, or nothing set) and new accounts start on the default, Black (Army green until 2026-11-10; then Dark, called Black from #85, until it took Noir's look in #151). Nothing is stored for them, so anyone who picked a scheme, Army green included, keeps it; app builds from before the change still show Army green for them until they update. A change applies instantly, is remembered on the device so the app opens in it, and syncs to the account. Signed-out screens (sign-in and setup) are Black, and the splash screens are the near-black they were (`#0E0E0D`, §7.1).
- **SET-3 · MVP · Notifications.** **Notification settings**, from Profile → **Notifications** (in Settings until 2026-11-17, #28), the bell's gear (NOTIF-11), or the foot of a team's notifications page: global switches (NOTIF-4) and each team's level (NOTIF-3). Later, **Email reminders when I can't get notifications** (SCHED-14). Calendar links are in each team's menu (SCHED-11).
- **SET-4 · MVP · Sign-in methods** (AUTH-8).
- **SET-5 · MVP · Blocked people.** View the list and unblock.
- **SET-6 · MVP · About and account.**
  - App version, Terms, Privacy Policy, open-source licenses.
  - Contact support.
  - Sign out of all devices; Delete account (AUTH-10). Sign out itself is on Profile (§5.1), and not here too since 2026-11-17 (#28).
- **SET-7 · v1.1 · Time zone.** (The owner's request, 2026-11-01: "i want the user to be able to select their timezone and it always adhere to that instead of adjusting automatically as they travel".) On Profile: **Automatic: Central Time (Chicago)**, following the device as it does today, or a zone picked from the same list as Create team's, which stays put wherever the person is. It's saved to the account, so it follows them to every device. Every time the app shows uses it: the schedule and events (with the event's own time beside it when that differs, SCHED-9), message times and the chat's day lines, poll close times, mute and notification times, document, media, play, report, and invite dates, a player's events, import previews, and the admin panel. Times picked in the app (a poll's close time, an announcement's end, the audit log's days) are in it too. A new team starts in it. New events still start in their team's zone, and push notifications still give the event's time in its own zone.
- **SET-8 · v1.1 · Your icon.** (The owner's request, 2026-11-06: "Let each user pick a color they want their icon to be if they don't choose an image. Show the icon in the bubble next to their messages in chat.") Everyone's icon is their photo, or their initials on one of seven candy colors they pick: **Blue raspberry**, **Lemon**, **Mint**, **Grape**, **Bubblegum**, **Tangerine**, or **Cherry**. **Profile → Your icon** says "A photo, or your initials on a color you pick. People see it next to your messages in chat.", then the photo controls (SET-1), the seven swatches ("Or pick a color", or "Color when there's no photo" with a photo), and an **In chat** preview of a message as others see it. Each tap saves. Until someone picks, their icon keeps the color it always had, shown as picked. Profile's Your icon row says **Photo** or the color's name. The icon shows beside their messages (CHAT-1), on the roster, person pages, reactions, poll voters, and Messages; each message keeps the color it was sent with, so changing it doesn't recolor older messages. The admin console, @mention suggestions, and Blocked people keep the default color. In Light blue, every icon has a thin ring.

### 6.11 God admin panel (ADMIN)

This is for platform operators (super admins) to manage every team and user.

**Access and layout**

- **It's called the Super Admin Panel** (owner's request 2026-11-18, #67: it was the "Admin panel", easy to mix up with a team's own admins and Team settings): on Profile's row, the header's button and the rail's link (which wraps, "Super Admin / Panel"), its menu's heading, Leave the Super Admin Panel, Back to the Super Admin Panel, what screen readers hear, and the alert emails' Open in the Super Admin Panel.
- Only super admins see it, at `/admin`, one tap from where they usually are (owner's request 2026-11-07: "make admin panel easier to get to with fewer steps to get there"; §5.1): the **Super Admin Panel** button in the Teams header and a team's header on phones, **Super Admin Panel** at the foot of the rail on wide screens, and the Super Admin Panel row on Profile. Viewing a team they aren't on (ADMIN-3), the phone header has no button, since the banner has **Back to the Super Admin Panel**. It opens over the page they were on, so Back returns there. **Back is at the top left of every page of the panel**, as everywhere in the app (owner's request 2026-11-18, #68: on phones the menu sat there, and the way out was an icon at the top right): to the page before (a team's or a person's page goes to its list, a section to the Dashboard), or, with none, out of the panel to the team and tab they were last on, or Teams, heard as "Leave the Super Admin Panel". On phones the menu is at the top right, on every page, and its sections slide in from that side.
- It's designed for a desktop browser but works on phones, where tables become lists.
- **Its sections** (Dashboard, Teams, Users, Reports, Audit log, Themes, Dues tags, Backups, Platform settings) are a rail on wide screens and a menu (☰) on phones. Every section has the menu, also when the panel opened over another page, so any section is two taps from any other; a team's or a person's page in the panel, and a person's or a team's audit entries opened from it, have Back instead. On the dashboard, the Users, Teams, and Open reports totals open their lists.
- It's loaded separately, so regular users never download it. The buttons that lead to it are part of the app, not the panel.

**Requirements**

- **ADMIN-1 · MVP · Dashboard.** Totals for:
  - users and teams (direct conversations, CHAT-19, aren't teams and don't count);
  - new teams this week;
  - active teams (a message in the last 7 days);
  - messages in the last 7 days;
  - total storage;
  - open reports;
  - **Emails today** (#47): "38 of 90" of the day's budget, saying "Invites and RSVP emails stop at 63. Setup emails can use the rest." Its badge is mint, the warning yellow once invites and RSVP emails have stopped, and red with the number when the day is full.
  - **Place searches today** and **Address lookups today** (#166, owner 2026-12-06: "can the admin panel track the search count?"): the day's Find on Google Maps searches, "57 of 320", as Google counts them against its cap, a few minutes behind ("Not known" when Google's count can't be read, with "Retry in a minute"); and the day's lookups of pinned places' addresses (SCHED-3, #165), "41 of 322", which the server counts itself as it makes them. Both start over at midnight Pacific, Google's day, and each card says so. A badge is mint, the warning yellow from four fifths of the day's most, and red with the number once it's used up, when searches find only the team's own places and pinned places show no address until the next day.
  - **Versions in use** (#169): under the totals, how many people opened each version in the last 30 days, Android first, then iPhone and iPad, then web, newest version first, each "Android 1.5.4 (661)" with "412 people", so it's plain when an old version is gone. Each person counts once for each platform, version and build they opened. Apps built before this (#169) don't say which they are, so they aren't counted; the card says so, and "No app has said which it is in the last 30 days." when there are none. A server from before it sends none and there's no card.
  - **The Boot Camp Mix look** (#85): the panel's name on a mustard tag over Dashboard in outlined bubbly letters on the camouflage, with refresh and the menu as round buttons; each total a square ink panel on a hard shadow, with a 44 px rounded badge in its color (Users blue, Teams purple, New teams green, Active teams orange, Messages red, Storage mustard), the label in bold over the muted line, and the number in big outlined bubbly letters (solid ink on Light; open reports in salmon in an ink outline), with a chevron where it opens a list.
  - **Each total is a card across the page** (owner's report 2026-11-18, #66: the cards filled only half a phone's width; then "the teams listing may be a better example of the look"), in the look of the team cards on Teams: its icon on a 48 px badge of its color, the label (Users, Teams, New teams, Active teams, Messages, Storage, Open reports) over a muted line saying what it counts ("Made in the last 7 days"), and the number at the card's end, or under the line with large text. One column on a phone, two from 600 px, three from 900, so all seven fit on one phone screen. Users, Teams, and Open reports open their lists, with the card's chevron; waiting reports turn that badge and number the warning red, and its line says "Waiting for a decision" (else "None waiting"). Screen readers hear each as "New teams: 4. Made in the last 7 days."
- **ADMIN-2 · MVP · Teams.**
  - Search by name.
  - Sort by any column either way (owner's request 2026-11-14: "similarly, in the admin panel make the teams and audit logs both sortable by each column"), as the users list does (ADMIN-4): tap a heading on a computer, or **Sort by** and the direction button on a phone. Newest first by default. Names, sports, owners, and status start A to Z (Active, Archived, Suspended), members, storage, and the dates largest or newest first; teams with no owner or no messages yet come last.
  - Filter by Active, Archived, or Suspended.
  - Columns: name, sport, owner, members, last activity, storage, status, created.
- **ADMIN-3 · MVP · Team detail.**
  - **Edit:** the team's profile and settings.
  - **People:** change roles, remove members, add by email, transfer ownership, manage players and guardians.
  - **Content:** revoke invite links; review recent messages (delete any), events, and documents.
  - **Storage:** see usage, open the team's Media, and raise or lower its limit (STORE-6).
  - **Actions:**
    - **View team**: opens its tabs without joining, with a "Viewing as super admin" banner, and recorded in the audit log. Team settings, the Team tab, schedule, documents, and Admin settings work as §3 gives super admins; posting, voting, and RSVPing for themselves need them to join.
    - Archive or Restore.
    - Suspend or Unsuspend (members see "This team has been suspended").
    - Delete (type the name to confirm).
- **ADMIN-4 · MVP · Users.**
  - **Find:** search by name or email; filter by Added (not joined yet), Active, Disabled, or Super admin, or by the app they opened last: iPhone and iPad, Android, or Web (#169).
  - **App** (#169, from tracker item 169: "The Super Admin users list gets an App column ("Android 1.5.4 (661)") that it can sort and filter by, and a person's details list every phone or browser they use with its version and last seen"): the app each person opened last, its platform, version and build, in the table's last column and on a line under the email on a phone; "—" before they've opened a version that says. Each time the app opens or comes back, at most once a day, always right after a sign-in and at once on a new version or build, and only once their account is set up (AUTH-5), it saves which it is on their profile: `app`, the latest, and `apps`, one for each phone, tablet or browser under a one-way hash of the install's ID, up to 10 (the one opened longest ago goes). The rules let only the person themselves write those two fields, and only this app's entry, stamped with the server's time. Nothing else reads them.
  - **Sort:** by any column, Name, Email, Status, Joined, Last active, or App, either way (owner's request 2026-11-14: "In the admin panel, allow me to sort users by any of the fields."). On a computer, tap a column's heading, and tap it again to flip it; on a phone, **Sort by** and the Ascending/Descending button. A column starts A to Z (Status as Active, Added, Disabled), or newest first for the dates; App goes Android, iPhone and iPad, then web, and in each the oldest version first, so who's behind comes to the top; people without a value come last. It covers everyone the filter matches, not just the loaded page, and a search's matches sort the same way. Newest joined first by default.
  - **Details:** profile, status, sign-in methods, teams and roles, joined date, last active, and **Apps** (#169): each phone, tablet or browser they've opened BattlePlan on, the last first, with its app and version and "Last opened" when.
  - **Google Play's test accounts** (owner's go 2026-11-18, "Do #33 and #52"): after every Android upload, Google Play's automatic checks sign up with throwaway accounts. An email at Google's test lab (`@cloudtestlabaccounts.com`), or a Gmail address shaped like `name.12345@gmail.com`, gets a flat, muted **Play test** tag beside the name, in the table and the phone rows, heard as "likely Google Play test account", and its own page says "Likely a Google Play test account. It isn't blocked." It's a guess for a label only: nothing about the account is blocked, hidden, or treated differently (the owner's rule). The app and Functions share the one rule (`likelyPlayTestAccount`).
  - **Actions:**
    - Create a user (with an optional team and role).
    - Edit name; add to a team.
    - Send a password reset; sign out everywhere.
    - Disable or enable; delete.
    - Grant or revoke super admin. This needs confirmation, and the last super admin can't be removed.
- **ADMIN-5 · MVP · Reports.**
  - Open reports from every team, with a content preview, the reporter, and the team.
  - Actions: delete the content, remove the person from the team, disable the person, suspend the team, or dismiss.
  - Each resolution saves a note.
  - A report from a direct conversation (CHAT-19) says **Direct message** instead of a team, and offers delete the message, disable the person, or dismiss: there's no team to remove anyone from or suspend.
- **ADMIN-6 · MVP · Audit log.**
  - Records every admin or destructive action: who, what, which team, when, and before/after values.
  - Filter by person, action, team, or date.
  - Sort by any column, When, Who, Action, Team, or Target, either way (owner's request 2026-11-14: "similarly, in the admin panel make the teams and audit logs both sortable by each column"), the same way as the users and teams. Newest first by default; Who sorts by the person's name, or their ID once they're gone; entries for no team come last.
  - Read-only, kept for 1 year.
- **ADMIN-7 · MVP · Platform settings.**
  - Whether anyone can create teams, and the teams-per-person-per-day limit.
  - Storage per team, for every team without its own limit (STORE-1, STORE-6), and maximum upload size.
  - Support email.
  - Whether super admins get alert emails about new accounts and teams (ADMIN-9).
  - **Color scheme for new people** (#142, owner's request 2026-12-01: "add ability in the super admin console to set overall default color scheme that new users get"): one of the twelve schemes, or "The app's own (Black)". It's what anyone who hasn't picked a default scheme sees, at the top level and in every team that sets none: new accounts, mostly, and it follows a change at once. A person's own pick always wins, and so does a team's default (SET-2); nobody's pick is touched. Signed out, the app is in its own Black. On the Default color scheme page the row checked is the platform's until it's tapped; a tap makes it the person's own, so it stays if the platform's changes.
  - **Emails a day** (#47): the email plan's daily limit for this project, "Dev and prod share Resend's 100": 90 in prod and 10 in dev until set, 1 to 10,000. Every email the server sends counts toward it, one total per UTC day. Essential emails (setup and account setup links, password resets, security notices, super admins' alerts) may use all of it; bulk ones (email invites, "added to team" notes, RSVP emails) stop at 70%, so the rest is always there for the emails that let people in. An email past its room doesn't go out, and a refused one still counts, as the provider counts.
  - A banner announcement for all users, with text, severity, and an end date. Screen readers read it, and its Dismiss, before the page, and announce it when it appears (§7.6).
- **ADMIN-8 · MVP · Safeguards.**
  - Destructive actions require confirmation.
  - Every admin action writes an audit entry.
  - Nobody can set or see another person's password. Admins can only send setup and password-reset emails (AUTH-6).
  - The Privacy Policy states that super admins can access team content for moderation and support (LEGAL-1).
- **ADMIN-9 · MVP · Alert emails.** Every super admin gets an email, at the owner's request:
  - **New account:** when someone finishes first-run setup (AUTH-5), once: their name, email, how they sign in, and whether a team admin added them first (AUTH-6), linking to them in the Super Admin Panel. Someone who signs in but never finishes setup isn't counted. A likely Google Play test account (ADMIN-4) is said in the subject, "New account (likely Google Play test): Pat Lee", and a first line: "This looks like one of Google Play's test accounts, from its automatic checks after an Android upload. Nothing needs doing." (#52)
  - **Sign-up spike** (#52): when 10 or more people finish first-run setup within any 60 minutes, one email, "Sign-up spike: 10 new accounts in the last hour", naming the newest 20 ("and 7 more" past that), with "If these look like bots, you can disable them on the Users page. Google Play test accounts aren't counted." and **Open Users**. Then none for 6 hours, however many more arrive. Accounts an admin added (TEAM-7) and likely Google Play test accounts don't count. It always sends, like report alerts, since it's a safety alert and rare. The count is a server-only document (`ops/signupBursts`) holding the last hour's sign-ups (who and when) and when the last spike email went. App Check (SAFE-5) is what stops bots; this only says when something looks unusual.
  - **New team:** who created it and its sport, linking to it in the Super Admin Panel.
  - **Team deleted:** who deleted it (the owner, or a super admin) and how many members it had, linking to its audit entries.
  - Platform settings (ADMIN-7) has **Email super admins about new accounts and teams**, on by default. Report alerts (SAFE-4) and the sign-up spike always email.
  - An email that fails never stops what it's about; it's logged.

- **ADMIN-10 · MVP · Themes** (#82, owner's request 2026-11-20: "make the app's default buttons and whatever is always coral colored, customizable for the theme. To do that I want you to create a theme editor in the super admin menu that makes those adjustable so that each theme doesnt have to have coral text boxes. Allow the background and the background of the bubbles to be changed in the theme editor and allow new themes to be saved.").
  - **Back for Boot Camp Mix** (#88, owner's request 2026-11-22: "can you put the theme editor back in? only available to super admins, of course."; the same evening he'd asked of a theme's red: "does that have to be red in every theme? can it be changed in the theme editor?"). #85 had taken **Themes** out of the Super Admin Panel, since its five colors were Open Field's. Now it changes the colors each Boot Camp Mix scheme is drawn from, for everyone using it.
  - **Themes**, a section of the Super Admin Panel (for super admins only, as all of it is), lists every scheme, each with a strip of its colors as drawn and "As it ships", "2 colors changed", or "Turned off: some of its colors are nearly the same as what they sit on. Open it to fix them." for colors the app won't draw. Each opens its editor.
  - The editor has a **Preview** (the camouflage header with the team's name and an unread dot, someone's balloon and yours, a game with its tag and the three answers, the message box's send button, and the tab bar with its current tab), then every color, in groups, each with its swatch, name, code, and what it changes: **Accents** (**Games, send and alerts** first: games, warnings, unread counts and dots, and the send and + buttons; **Trim**: tags, the current tab, month labels, row badges and starbursts; **Your messages**; **Practices**; **Going**; **Maybe**; **Social events**), **Page and panels** (Page, Panels, Tab bar, Outlines, Shadows), **Lettering** (Text, Second lines, Text on panels, Second lines on panels, Header lettering), **Camouflage** (Ground and three sizes of blotches), and **Details** (No answer yet, Answer row, Whiteboard tools, Icons not in use, Ball chain). Can't go's salmon, a title's white fill, the page's dot grid, and the header's halftone stay as they are.
  - **Header background** (#91, owner's request 2026-11-23: "Add a few alternate backgrounds for the headers [in] the theme editor that allows further customization to themes in the theme editor."): under the preview, a row naming the scheme's header background with a swatch of it; a tap opens **Choose a header background**, six chips each drawn in the scheme's own colors: **Camouflage** (as every scheme ships but True Royal, Black and Graphite, whose own headers are plain, the page's color under its dots, and whose first chip is named **Plain**, #117 and #151), **Digital** (square-pixel camouflage), **Topo map** (contour lines, every fourth heavier), **Playbook** (X's, O's and dashed routes on a chalkboard), **Hazard stripes** (diagonal bands with a thin stripe between), and **Halftone** (comic dots swelling toward one corner). Each is drawn from only the scheme's four camouflage colors (its ground and three blotch colors, which the editor changes too), so the header's lettering reads on it as on the camouflage; the header's halftone, its ink line and its lettering stay. The preview follows it, Save keeps it with the colors, and it's drawn behind the team's header, Teams, Profile and every page's top bar, everywhere but the Super Admin Panel. The patterns are the mockups' (spec section 16).
  - **Sprinkles** (owner's question 2026-11-24: "WHy are there sprinkles on the navy steel theme? how do i get rid of that? or add it if i want it back?"): under the header background, a **Sprinkles** switch ("Candy sprinkles over the header. Turn them off for a plain header."), on as every scheme ships but Black and Graphite, which never have sprinkles and so have no switch (#151: the two plain dark schemes, as the owner picked them). Off, the scheme's headers (the team's header, Teams, Profile, and every page's top bar) have no candy sprinkles, the Super Admin Panel's too (owner's ask 2026-11-24: "id like the admin panel's header to follow the sprinkles switch like the rest of the app"; the panel still keeps the colors and header background as they ship, since only those could make it hard to read), and the preview shows it; on again brings them back. Save keeps it with the colors and header background.
  - A tap opens **Choose a color**: a **Color code** box with the original's code under it and **Use**, **Use the original**, then each scheme's own colors and the team colors as swatches, each named for screen readers and by a long press ("Trim, #FDD023"). A changed color has **Use the original** on its row. A bad code says "Use # and six digits or letters A to F, like #DB442F."
  - **No same-color pairs** (as in #83): a color that looks nearly the same as what it sits on (closer than 15 in CIE Lab, ΔE) is refused: the text on the page, the tab bar and text boxes (the camouflage's ground where the colors give the panels a lettering of their own, as Tropic Blue shipped until #106), the panels' text on them, the header's lettering on the camouflage (and on the page in True Royal, Black and Graphite, whose own headers are the page, #117 and #151), the tags' ink lettering on the trim, the current tab's trim on the tab bar, games, send and alerts on the page and on panels, and your messages on the page. Never for a pair the scheme ships with nearly the same (Black's ink on its page). Both colors' rows say "Nearly the same color as Page. Pick one that stands apart.", Save waits, with "Fix the colors marked above, then save." The server checks the same pairs and refuses ("Some of those colors are nearly the same as what they sit on, so the theme wasn't saved."). Colors that fail anyway (saved by hand) are never drawn. Second lines, colored words, and the lettering on colored blocks are made to read by themselves.
  - **See-through** (#135, owner's question 2026-11-30: "What do you think about adding a transparency slider to the theme editor so that colors can be adjusted from 0% transparent (default) up to 50% transparency? is that hard to do? would it be a bad idea?"; then "Do #135" and "Cover accent colors."): under each card, row, camouflage and accent color (the panel, the answer and tools rows, the camouflage's blotches, the trim, your balloons, games, send and alerts, the answer and event colors, the unanswered tag and the ball chain), a **See-through** slider from 0% (solid, as it ships) to 50% in fives, the preview following it. A see-through color is drawn as the eye would see it, that much of it over what shows through it (a card over the page, the answer row over its card, the blotches over the camouflage's ground, an accent over the page), so a card's shadow and a candy's lip never show through. Words, icons and the page are never see-through: a word in an accent color (a game's type, Going, the month labels) keeps the solid color. The readability check sees the colors as they look, so a slider that makes something nearly the color under it is marked and blocks Save. The Themes list says "2 colors see-through". Apps from before draw them solid.
  - **Custom colors** (#128, owner's request 2026-11-29: "in the themes editor - add a custom colors panel  for each theme with 12 color slots that can each be customized. Also add additional color groups that are static colors that are available to use for each theme in the theme editor. use the color groups that are currently in the ColorChute project. put them behind drop-downs so they dont take up a lot of room in the UI. Make sure only super admins can customize themes."): under Sprinkles, a **Custom colors** card with twelve slots for the scheme, in full rows (six across where they fit at 48 points each, else four), each a color of the super admin's own or an empty ring with a plus. A tap opens Choose a color for the slot (no original to go back to; **Empty this slot** on a set one), and the slot is saved at once ("Custom colors saved."), apart from the scheme's look and its Save; putting the scheme back as it ships keeps them. Screen readers hear "Custom color 3, #4F93B9" or "Custom color 3, empty".
  - **Choose a color** offers, under the code box, the scheme's own custom colors first (the set slots, "Custom color 1"…), then **ColorChute's colors**: ColorChute's eight print color groups, each a drop-down closed until tapped, with what it is and how many colors (Epic Sports, "The 40 colors Epic prints"; Common colors; Ninja Transfers; ColorChute Custom, the custom colors ColorChute ships with; Pastels; 1980s; 1970s; BeastPrime), each color named as ColorChute names it; then every scheme's colors and the team colors, as before. Only super admins can open the editor or change any of it: the server's `admin` callable refuses anyone else, and nobody can write `config/app` directly.
  - The Themes list says what's changed: "Topo map header · No sprinkles · 2 colors changed", counting only the colors that differ from what the scheme ships with (#127).
  - **Saved colors made the schemes' own** (#127, owner 2026-11-29: "i made some small color changes to some of the themes. can you make the current state of production theme colors the default/factory colors?"): the colors saved in prod's editor that day became the schemes' own (Black's ink and balloon, True Royal's trim and balloon, Navy Steel's and Geaux Tigahs' games, send and alerts; SET-2), so putting a scheme back as it ships keeps them. Prod's saved entries stay as they were, for the apps from before, which still draw the old colors under them; the header backgrounds and sprinkle switches saved there stay saved settings.
  - **Black's and Graphite's changes since #151 are kept apart from what was saved for their old looks** (#151, owner's go 2026-12-03: "Replace two themes in the app. Replace Graphite with Nightfall, and then replace Black with Noir."). The two took Black's and Graphite's stored values (`dark`, `graphite`; SET-2), under which prod's editor had saved changes for Black (its ink and blue balloon, a topo map header, no sprinkles) and for Graphite (a halftone header). Drawn over the new looks those would have given Black blue balloons and both another header, so what the editor saves for Black and Graphite is kept under keys of their own (`config/app.campThemes.noir` and `.nightfall`), and both start as they ship. What was saved for Black and Graphite stays where it was, never read by this app or changed by this server again: the apps from before still draw Black and Graphite, and still read it there. Their twelve custom colors stay with the stored value, so Black's slots are the ones it had (colors to pick from, never drawn).
  - **Save** changes the scheme for everyone using it at once, live, everywhere but the Super Admin Panel, which keeps the colors as the app ships, so a change can always be put back. **Put back as it ships** asks "Put Sky Blue back as it ships?" first. Leaving with changes asks "Leave without saving?". Each save and reset is audited (ADMIN-8).
  - The first editor's colors (#82, `config/app.themes`) were Open Field's, so they're left as they were and no longer drawn; a pick of a theme saved then reads as Light or Black (SET-2).

- **ADMIN-11 · Phase 2 · Team backups** (#162, owner's request 2026-12-05: "Can you create a process to backup team settings, events, messages, and plays where if a team gets deleted or corrupted, I can restore the entire team from a point in time? id like that to be a super admin feature and to be able to use S3 or Wasabi."; then "The backup restore process should be able to restore to a team in place without requiring anyone to rejoin and it should also be able to restore to a brand new team, and even to a different environment"):
  - **What's backed up:** every team and group, each on its own: its settings, people, players and their details and guardians, schedule, RSVPs, assignments, chat, polls and votes, plays, documents, dues and payments, invites and calendar links, with its photos and files. Direct messages, notifications, and reports aren't.
  - **When and where:** every night at 2 AM Central, and whenever a super admin asks, to an S3-compatible bucket outside Google: Amazon S3 (recommended) or Wasabi, set up once per environment with `tools/setup_backups.sh`. Every backup is encrypted, and each is deleted before it's 7 days old (LEGAL-6), a deleted team's too. Until the bucket is set up, the page says "Backups aren't set up yet." and nothing is backed up.
  - **Backups**, a section of the Super Admin Panel: where backups go (provider, bucket, how long they're kept), the last nightly run ("Last nightly run: Dec 5, 2026 2:00 AM · 42 teams backed up · 1 failed"), **Back up every team now**, and every team with backups, newest first, searchable by name, each with its last backup and **Deleted** once it's gone. When the bucket holds another environment's backups too, a picker shows them ("These are another environment's backups. Restoring one makes the team here, with its people matched by their email."). A team's page in the panel has **Backups** too.
  - **A team's backups:** **Back up now** ("Backed up."), and each backup with its time, why it was taken (Nightly, Back up now, Just before a restore), its size, and what it holds ("12 people · 340 messages · 25 events · 8 plays · 30 photos and files"), with **Restore**.
  - **Restore** asks "Restore Thunder?" with two choices:
    - **Put the team back as it was:** the same team, so everyone stays in and nobody rejoins. Anything added since the backup is taken away and anything deleted since comes back. People who joined since stay; people who left since stay out unless **Bring back people who left since** is checked; accounts deleted since never come back, and what they wrote says "Deleted user". A team that's here keeps its invite links. A deleted team comes back where it was, with everyone who was in it. The team as it is now is backed up first, so a restore can be undone.
    - **Restore as a new team:** a separate team beside the original, named "Thunder (restored)" to start (up to 50 characters), with its people in it straight away and its own copy of every file; no invite links until its admins make them.
    - From another environment either way, people are matched by email, and anyone with no account here gets one that signs in with that email (no email is sent).
    - The team's name must be typed to confirm. A wait that can't be closed says "Restoring. This can take a few minutes, so keep this page open.", then "Thunder is restored" says what came back and who's in or out ("2 people who left since stayed out."), with **Open team**.
  - A restore sends no notifications, posts nothing in chat, and doesn't count toward storage warnings. Only one restore of a team runs at a time. Backups made by hand, restores, and refused restores are audited (ADMIN-8).
  - Restoring a prod team into dev puts real people's data in dev, so it's for recovering from losing prod, not for testing.

- **ADMIN-12 · v1.1 · Dues tags** (#176, owner's go 2026-12-07 for 1.5.7: a Dues tags section in the Super Admin Panel where super admins edit each dues tag's words, its color and the days, for the whole app; then, of its colors: "would it be a bad idea to have dark and light color schemes separate to help avoid having pills disapppear?", and "yes, add it"):
  - **Dues tags**, a section of the Super Admin Panel after Themes (`/admin/dues-tags`), changes the dues tags (DUES-2) for everyone on every team: **Money tags**, Unpaid, Partly paid, Paid and Waived, which say where a share's money stands, and **Date tags**, Due soon, Due today and Past due, which say where its date stands. Only super admins can open it or save it, as all of the panel.
  - A **Preview** at the top draws all seven tags in each of the twelve color schemes, each on its own page, as they'll look with what's on the page now, before saving. Under it, a warning names any two tags with a color picked that look nearly the same (closer than 15 in CIE Lab, the theme editor's measure, ADMIN-10) and the schemes they do on ("Past due and Unpaid look nearly the same on Light, Sky Blue."). It's a warning, not a refusal.
  - Each tag has its **Words** (up to 20 characters, with no line breaks; blank is the app's own word: "Left blank, it says “Past due”."), and a color for **light schemes** and one for **dark schemes**, each saying "As it ships" until one is picked, and opening ADMIN-10's Choose a color; picking the original there puts it back as it ships. The light schemes are those with light pages as the app ships them: Light, Sky Blue, Desert Tan and Sugar Rush; the other eight are dark, and every scheme's panels are the same way round as its page, so a tag takes the same color on both. Two colors keep a tag from disappearing: a pale one that reads on Black can have a darker one on Light.
  - A picked color is always drawn so it reads: its words in the scheme's ink where that reads 4.5:1, as the shipped tags are, else in black or white, whichever reads better; and where its face is nearly the color of what it sits on, an edge a shade darker or lighter, whichever stands further from it, so its shape still shows, as Due soon's light grey has.
  - **Due soon starts** (days before the due date, 0 to 30; 0 turns Due soon off) and **Past due starts** (days after, 1 to 90), 7 and 10 as the app ships. "Past due since" on a due starts the same day Past due does (DUES-2). Days out of range are refused before anything is saved.
  - **Save** ("Dues tags saved. Everyone sees them now.") changes them for everyone at once, live. **Put back as they ship** asks first ("Put the dues tags back as they ship?"), then puts every tag's words and colors, and the days, back. Words are kept by language: the page edits those of the app's own language and leaves any saved for others as they were. Each save is audited (ADMIN-8).
  - Apps from before 1.5.7 never read them and keep the tags as they shipped. Anything saved that the app can't read (a bad color, words too long, days out of range) is left out, so that tag, or those days, show as the app ships them. The setting rides on the platform settings the app already reads (ADMIN-7), so it costs no reads of its own.

### 6.12 Safety and moderation (SAFE)

The App Store requires these for apps with user-generated content (guideline 1.2), and they matter more once anyone can create a team.

- **SAFE-1 · MVP · Report.**
  - Report a message, document, or person.
  - Reasons: Spam, Harassment or bullying, Inappropriate content, or Other, plus optional details.
  - The report goes to the team's admins (Team settings → Reports) and to the super-admin queue; a report about one of the team's admins goes to the super-admin queue only (SAFE-4). The form says so before it's sent.
  - The reporter gets a confirmation that it will be reviewed within 24 hours. The reported person is never told who reported them.
  - A report from a direct conversation (CHAT-19) goes to the super-admin queue only, since a conversation has no admins. The form says so.
- **SAFE-2 · MVP · Block.**
  - Hides that person's messages from you (collapsed) and stops notifications from them, in every team.
  - They aren't told.
  - Blocking doesn't remove anyone from a team.
  - In direct messages (CHAT-19) you can't message someone you blocked, and what they send never reaches you: their conversation leaves your Messages, and you aren't notified.
- **SAFE-3 · MVP · Terms.** Everyone accepts the Terms of Use at sign-up, including zero tolerance for objectionable content and abusive behavior.
- **SAFE-4 · MVP · Acting on reports.**
  - Team admins act in their own team: delete content, remove members.
  - Super admins act anywhere: disable accounts, suspend teams.
  - Goal: act on every report within 24 hours.
  - Every super admin gets an email for each new report, about any team: the team, what was reported (a message, a person, or a document), and the reason, never who reported it or what was said, with a link to the reports queue. A report about one of the team's admins says only super admins see it.
  - While any report has been open more than 12 hours, super admins get one reminder email a day saying how many are waiting and how old the oldest is. It's the night's first job, so nothing that runs long before it can stop it (#41).
- **SAFE-5 · MVP · Rate limits and abuse controls.**
  - **Limits**, defined in one place (full table in ARCH §6.9):

    | Action | Limit |
    |---|---|
    | Sending messages | 1 per second per person per team |
    | Creating teams | 5 per person per day (super admins can change it, ADMIN-7) |
    | Email invites | 50 per person and 200 per team per day |
    | Adding people or players by email | 200 per team per day |
    | Invite code attempts | 20 per person per hour |
    | Player claims and added players | 10 per person per day |
    | Reports | 20 per person per day |
    | Starting direct conversations (CHAT-19) | 20 per person per day |
    | Reposting an event to chat | 1 per event per hour |
    | Web error reports | 30 per IP address per hour |
    | Security notice emails | 10 per person per day |
    | Alert emails to super admins | 50 a day in all (the daily report reminder always goes) |
    | Profile photos | The newest 3 per person, plus the one in use |

  - Real people shouldn't notice them. The app spaces messages automatically, and anyone who hits a limit sees "Slow down, try again in a minute" without losing what they typed.
  - A verified email is required to create teams, send email invites, or add people by email.
  - App Check blocks traffic that doesn't come from the real apps.
  - Every team has a storage limit (STORE-1).
  - Super admins can disable people and suspend teams (ADMIN-3, ADMIN-4).
- **SAFE-6 · MVP · Adults only.**
  - Accounts are for adults 18 and older (AUTH-5, Terms of Use).
  - Players never get accounts of their own. Youth players never sign in. The roster shows only a name and number, and optional details are seen only by admins and the player's linked people (PLAYER-10, PLAYER-12).
- **SAFE-7 · MVP · Language filter.** Apple asks apps where people post content for a way to filter objectionable material (guideline 1.2).
  - Swear words and slurs in chat messages, photo captions, and polls are masked when they're posted, keeping the first letter: "What the f***".
  - Whole words only, ignoring case, so "Scunthorpe" and "cockpit" stay as they are; links are left alone.
  - The words are listed once, in `shared/strong_language.json`, for the app and the server.
  - On for every team; admins can turn it off in Admin settings (TEAM-5). It applies to what's posted, or edited, while it's on.
  - The app masks before it sends, so the sender sees the masked text at once. The server masks anything that gets past an older app before the chat preview and the push are written, and masks imported chat history (IMPORT-9) too.

### 6.13 Privacy and legal (LEGAL)

- **LEGAL-1 · MVP · Policies.**
  - Privacy Policy at `/privacy` and Terms of Use at `/terms`, on the website (WEB-2).
  - Linked from sign-in, Settings, the store listings, and the Apple developer settings.
  - The Privacy Policy covers:
    - what we collect: name, email, photo, messages, files, the phone number and email members choose to share with a team (TEAM-10), device tokens, usage analytics, crash reports, and the player records members enter on any team (name, jersey number, walk-up song, plus the optional details in PLAYER-12: date of birth, emergency contacts, and notes, seen only by the team's admins and the player's linked people). Some player records are managed by parents and may be children's. BattlePlan collects no health information;
    - that super admins can access team content for moderation and support, and see a direct message (CHAT-19) only when it's reported;
    - how long data is kept;
    - how to delete it.
  - The Terms of Use require account holders to be 18 or older.
- **LEGAL-2 · MVP · No tracking.**
  - No ads, no selling data, no cross-app tracking, so no App Tracking Transparency prompt.
  - Analytics runs without advertising IDs.
- **LEGAL-3 · MVP · Deletion.** In-app account deletion (AUTH-10), plus a public `/delete-account` page explaining how to request deletion (required by Google Play).
- **LEGAL-4 · MVP · Store disclosures.** The App Store privacy labels (Phase 4) and the Google Play Data safety form (Phase 5) match LEGAL-1, with the answers written once in [STORE-PRIVACY.md](STORE-PRIVACY.md), and so does the iPhone app's privacy manifest (`ios/Runner/PrivacyInfo.xcprivacy`): no tracking, the data types the policy lists, and the reasons for the APIs Apple asks about (stored preferences, file timestamps in the app's own container, and elapsed time). Info.plist also declares no non-exempt encryption (`ITSAppUsesNonExemptEncryption` false): the app's only encryption is HTTPS.
- **LEGAL-5 · Phase 6 · Facebook data deletion.** Facebook's data-deletion URL comes back with Facebook sign-in in Phase 6 (Q16).
- **LEGAL-6 · MVP · Retention.**
  - Content stays until its author, an admin, or the team's deletion removes it.
  - Deleted content is erased from the database immediately and from backups within 7 days. No backup, in Google Cloud or off-site (team backups, ADMIN-11), is kept longer than 7 days (ARCH §6.12).
- **LEGAL-7 · Phase 2 · GDPR and EU.** Done in Phase 2, after the web go-live (§9):
  - the Privacy Policy's EU sections: who the controller is, the lawful basis for each use, people's rights (access, correction, erasure, portability, objection), how to complain to a data protection authority, and transfers to the US under each provider's data processing terms;
  - **Download my data** in Settings → Account, a file with the person's profile, memberships, messages, RSVPs, and player links, plus the details of the players they're linked to (PLAYER-12);
  - no special-category data: player details (PLAYER-12) hold no health information, since medical notes were removed on 2026-10-20 at the owner's request;
  - no cookie banner needed: the website sets no cookies, the web app stores only what sign-in and the offline cache need, and Google Analytics on the web is off for EU visitors or asks first;
  - the EU Digital Services Act basics: a point of contact, Report as the way to flag content, and a reason given when content is removed;
  - a data breach plan, with notice to the authority within 72 hours.

### 6.14 Free for everyone, and team storage (STORE)

**Everything is free, with no ads.** Every team gets every feature. Ads may come later, once enough teams use BattlePlan to justify the work; any ads plan has to respect children's privacy rules, because parents and guardians manage youth players' records in the app (ROADMAP "Ads, later"). [PLANS.md](PLANS.md) summarizes this.

What does cost money as teams grow is storage, so each team has a limit, and admins can see and free their space.

**Requirements**

- **STORE-1 · MVP · A storage limit per team.**
  - Each team can store **200 MB** (500 MB until 2026-10-15), the default for every team without its own limit (STORE-6), which super admins change in platform settings (ADMIN-7): chat photos, documents, the team logo, and the chat background all count (ARCH §6.8).
  - Saving platform settings puts every team without its own limit on the default, existing teams too, and says how many moved. A team already using more than its new limit is full until it frees space (STORE-4), and its admins are told.
  - A single file can be at most **10 MB** (chat photos are resized well under that before upload).
- **STORE-2 · MVP · Storage used.** Admin settings shows "112 MB of 200 MB used" with a meter, for the team's admins.
- **STORE-3 · MVP · Nearly full.** At **90%**, the meter turns amber, the team's admins see a warning at the top of the team ("Storage is 90% full. Free up space in Media."), and they get a notification (NOTIF-2).
- **STORE-4 · MVP · Full.**
  - New uploads (chat photos, documents, the team logo, a chat background), attachments, and **scheduling new events** are disabled until storage is freed up.
  - Everyone on the team sees: "Storage is full. Uploads, attachments, and scheduling new events are disabled until storage is freed up." Admins also get a notification.
  - Nothing else turns off: text messages, replies, reactions, polls, RSVPs, and existing events keep working. Nothing is ever deleted automatically.
- **STORE-5 · MVP · Media (admins).**
  - Team settings → **Media** lists every photo, attachment, document, the team logo, and the chat background, largest first, with a preview, size, who added it, and when.
  - Admins delete items to free space, after confirming. Deleting a chat photo removes it from its message, and a message left with no text or photos reads "Photo removed by a team admin"; deleting the logo or background resets it.
  - Ledger receipts (LEDGER-4) show only to the owner and treasurers, as "Receipt · Field rental"; other admins see one line with how many there are and their size, and can't open or delete them.
- **STORE-6 · MVP · A team's own limit.** A super admin can give one team its own limit, higher or lower than the default, from the admin panel (ADMIN-3) or from Admin settings while signed in as a super admin, and put it back on the default with **Use the default**. A team with its own limit keeps it when the default changes. The option isn't announced or advertised anywhere.
- **STORE-7 · Later · Ads.** See ROADMAP "Ads, later".

**Acceptance (MVP)**

- A team at 90% sees the warning and its admins are notified once.
- A full team can't upload or attach, even by calling the database directly, and still chats.
- Deleting photos in Media frees space within seconds, and uploads work again.
- A super admin raises one team to 2 GB and only that team can store more.

---

### 6.15 Import and migration (IMPORT) · GroupMe, TeamSnap, TeamReach, GameChanger, and Google Calendar built

Requested 2026-10-13. Built at the owner's request: GameChanger's events (2026-10-15, IMPORT-7, ROADMAP task 241), then GroupMe's messages, documents, and events, TeamReach's events, Google Calendar's events, and TeamSnap's events, players, and documents (2026-10-15, IMPORT-8 to IMPORT-11, tasks 249, 250, 252, and 254). This does not block the initial go-live. The website's Questions explain each app's steps (task 253).

- **IMPORT-1 · Source and destination.** Team admins choose a supported source and a BattlePlan team they administer. Each adapter documents the verified export format or API, required permissions, supported categories, and known losses. Importing history does not create accounts, memberships, or invitations automatically.
- **IMPORT-2 · Independent choices.** Messages, Documents, and Events/calendar have separate selections. A category is selectable only when both the adapter and the supplied export or connection can provide usable data. Unavailable categories explain why. Documents and events do not depend on selecting messages; message photos are identified separately from documents.
- **IMPORT-3 · Preview.** Before importing, show available categories, counts, sample content, date ranges, destination, storage estimate, and skipped or unsupported data. Require at least one available category and explicit confirmation. Do not infer structured events from ordinary message text.
- **IMPORT-4 · Preserve history.** Keep source IDs, original timestamps, and author names where available; distinguish imported authors from signed-in BattlePlan users. Preserve event time zones. Copy supported accessible files into team storage within existing limits. Explain any loss of reactions, replies, recurrence, RSVPs, or attachments. Never overwrite unrelated existing content.
- **IMPORT-5 · Jobs and results.** Show progress, cancellation, and a completion report with imported, skipped, and failed counts per category. Retries and repeat imports must not duplicate previously imported source items. Imports enforce team permissions and storage limits and suppress historical chat, mention, email, and reminder notifications; future imported events use normal reminder behavior after completion.
- **IMPORT-6 · Discovery first.** Each source's export or API is checked before it's built: what it holds, what it needs, and what can't come along. GroupMe's [data export](https://support.microsoft.com/en-us/groupme/how-do-i-export-my-groupme-data) was checked against a real export published on GitHub and GroupMe's own web app (IMPORT-9); its [API](https://dev.groupme.com/docs/v3) isn't used, since its terms limit exports to a person's own content.
- **IMPORT-7 · GameChanger events (built).** GameChanger has no export file or public API. Its supported path is the team's calendar link, an iCalendar feed: in the GameChanger app, open the team, tap the gear, then **Schedule Sync**, **Sync Schedule to Your Calendar**, and **Copy Calendar Link**. Coaches, players, and parents get every event from it; followers get only games. Team admins open **Import** in Team settings, paste the link or choose a downloaded `.ics` file (up to 1 MB), and preview before anything is added. Only **Events** can be chosen: GameChanger exports no chat and has no team documents, and RSVPs and attendance aren't imported.
  - Each event keeps its title, notes, place and address, start and end or all-day dates, and time zone: the event's own, then the calendar's, then the team's. GameChanger's own feeds (checked with a real team's link, 2026-10-15) give times in UTC with no zone, so they show in the team's zone, and put the team's name before every title ("Thunder 12U Practice"), which is dropped ("Practice"); other calendars' titles stay as people wrote them.
  - Games are found by "vs." (home) or "@" (away), and the opponent comes from the title. A title with the word scrimmage is a Scrimmage (#183), titled as the app titles one when it has an opponent ("Scrimmage vs. Eagles"). Practices, meetings, and social events are found by keywords; anything else is Other.
  - Daily and weekly repeats become single events, from a year back to a year ahead. Other repeat patterns, canceled events, and past events (unless **Include past events** is checked) are left out, and the preview lists them with the reason.
  - Imported events don't post to the chat or send a new-event notification. They have RSVPs on and the team's default reminders, so future ones remind as usual.
  - Importing again adds only events that are new. Events imported before stay as they are, including any changes made in BattlePlan.
  - One import adds up to 500 events and runs while the screen waits, so it needs no job, progress, or cancellation (IMPORT-5's jobs are for message imports). A team can import or preview 30 times a day. A full team can preview but not add.
- **IMPORT-8 · TeamReach events (built).** TeamReach has no public API or export file. Its terms forbid copying "roster data, contact information, schedules, message history" without its written permission (checked 2026-10-13, ROADMAP task 225); the owner chose to offer the schedule anyway, read from the calendar (iCal) link TeamReach gives its users for calendar apps, and nothing else. It imports exactly as IMPORT-7, under TeamReach's name: canceled events say "Canceled in TeamReach". Messages and Documents show as unavailable, with why. The menu path to TeamReach's link hasn't been checked against a real team yet, so the app's steps describe it generally.
- **IMPORT-9 · GroupMe messages, documents, and events (built).** From GroupMe's data export: on a computer, at web.groupme.com, the profile picture, **Export my data**, then **Create export**, choosing only the team's group if GroupMe asks which chats to include (GroupMe's help shows a chat picker; on 2026-10-15 the export took every chat). It's downloaded from **Export my data** when it's ready; a large export comes in parts, each imported on its own. An export of every chat is fine: only the picked group is read and uploaded, and the rest never leaves the device. The admin chooses the export's `.zip` in Import; the app reads it on their device (up to 2 GB), lists its group chats (direct messages are left out), and the admin picks the group. Messages, Documents, and Events are chosen separately, each available only when the export has some.
  - **Messages** keep their writer's GroupMe name and their original time, in order, and show "from GroupMe" beside the name; no BattlePlan account wrote them, so they can be reported but their writers can't be blocked. Replies keep their quote. Photos come too (a choice of their own), into the team's storage. A shared place keeps its name. GroupMe's notices (who joined, who renamed the group), likes, polls' options and votes, videos, deleted messages, and GroupMe's own emoji are left out, and the preview counts what's left out.
  - **Documents** are the files shared in the group, of the kinds and sizes Documents takes (PDF, Office files, text, CSV, and pictures, up to 10 MB each). "Added by" names who shared it in GroupMe, and each keeps the date it was shared.
  - **Events** come from the export's calendar data, as IMPORT-7 imports them. GroupMe's chat names events but doesn't say when they are, so an export without calendar data offers no events, and says why.
  - The preview shows the counts, the dates, the latest messages, the files, the events, the photos' and files' size against the team's free space, and what's left out. Importing shows its progress and can be stopped between batches; what's done stays. A team whose storage fills partway keeps getting messages, without the photos and files that didn't fit.
  - Nothing imported notifies anyone. Importing again adds only what's new, and leaves what came before as it is.
- **IMPORT-11 · TeamSnap events, players, and documents (built).** Checked 2026-10-15 against TeamSnap's help center, real feeds, and its API (live, but its docs are offline and new apps may not be able to register, so it isn't used). **Events**, **Players**, and **Documents** are chosen separately; **Chat** shows as unavailable, because TeamSnap has no way to export chat. One preview covers all of them, then one import.
  - **Events** come from the schedule's calendar link (on the web: Schedule, **Settings**, **Sync Calendar / Export**; on an iPhone: Schedule, the share button, **Subscribe**), up to 6 months back, imported as IMPORT-7. TeamSnap puts the team's name before every title: "Thunder at Eagles" is an away game (@ Eagles), "Thunder vs Hawks" a home one, and "Thunder - Practice" is "Practice". The place's name comes from the notes' "Location:" line, its address from the feed.
  - **Players** come from the roster's **Export**, **Export CSV File** (on the web). The admin chooses the file; names, jersey numbers, and birthdates (MM/DD/YYYY) come along, as the Add players form takes them (PLAYER-1, PLAYER-12). Coaches, managers, volunteers, and other non-players (TeamSnap's Non-Player or Member Type columns) stay behind, and so do contact details: parents and adult players link themselves by claiming players (PLAYER-3). A player already on the roster, by name, is left as it is; the preview counts them.
  - **Documents** are files the admin downloads from TeamSnap's **Media**, **Files** (TeamSnap has no download-all) and chooses together, of the kinds and sizes Documents takes. "Added by" names the admin, and choosing the same file again adds nothing.
- **IMPORT-10 · Google Calendar events (built).** A team that keeps its schedule in Google Calendar imports it from the calendar's **Secret address in iCal format** (Google Calendar **Settings**, the calendar under **Settings for my calendars**, **Integrate calendar**), or from a calendar file from **Import & export**. It imports exactly as IMPORT-7, under Google Calendar's name, with Google's repeats (daily and weekly) and time zones. Messages and Documents show as unavailable.

**Acceptance**

- Every available category can be selected alone or in combination; unavailable categories cannot be submitted.
- A preview makes unsupported and missing data clear before any team content is written.
- Importing twice or resuming after interruption creates no duplicate content and sends no historical notifications.
- A non-admin cannot import; a job cannot write to another team or exceed storage limits.
- Original author names and event times are preserved, and imported history grants nobody account access.

---

### 6.16 Whiteboard (BOARD) · Built

Requested 2026-10-15; built the same day (ROADMAP tasks 242–248). The coach's whiteboard, in **Plays** (directly after Documents in the main navigation; Coach's whiteboard until 2026-10-15), made for an iPad's touch and a laptop's mouse alike: plays are mostly drawn, shown to the team, and erased, like a real whiteboard. Saving one is optional. Plays are visual aids only: they aren't attached to events, but a saved play can be posted to the team's chat or saved as a GIF (BOARD-5). This does not block any go-live phase.

- **BOARD-1 · Five boards.** Each is drawn from a real field's measurements, with its own starting positions:
  - **Baseball** (also softball's): the field itself, with striped outfield grass, the warning track and fence, the infield dirt and grass, base paths, bases, home plate, the mound and rubber, batter's boxes, and foul lines. The board is cut to the fence, so the field fills it: the fence runs to the board's edges, and there's room behind home for the pitcher backing up the plate. The nine stand at P, C, 1B, 2B, 3B, SS, LF, CF, and RF; the other side can start with a batter, or the bases loaded.
  - **Basketball**: a half or full court, with the lane, free-throw circle, three-point line, and hoop; the five at PG, SG, SF, PF, and C, and the other side in man-to-man or a 2-3 zone.
  - **Soccer**: a full or half pitch with its boxes, arcs, and goals; 4-4-2, 4-3-3, 3-5-2, 9v9, and 7v7, for either side.
  - **Football (American), X's and O's**: yard lines, hash marks, the line of scrimmage, and the line to gain; the offense as O's in the I formation or shotgun, the defense as X's in a 4-3 or 3-4.
  - **Volleyball** (indoor, owner's request 2026-11-22, #87: "please add a volleyball board option"): the 9 by 18 meter court up the board on a tan floor, in a darker free zone (2 meters at the sides, 3 behind the end lines for the server), with its lines, the attack lines 3 meters from the net run on past the sidelines as broken lines, the service zone's marks, and the net across the middle, chalk over ink like the arrows, from post to post. A full court, or a half court: the team's side, with the far side to just past its attack line. Six a side, the team below the net and the other side above it, facing it: in their rotation spots 1 to 6 (4, 3, and 2 across the front, 5, 6, and 1 behind; 1 serves) or a 5-1 (S, OH, MB, OPP, OH, L); on the half court only the other side's front row shows. A volleyball team's plays start on it.
  - Every board starts with the ball in play: in the pitcher's hand, with the point guard, on the center spot, on the line of scrimmage, behind the end line where the server serves from. Teams of other sports get a blank board, and any board can be picked.
- **BOARD-2 · The whiteboard.** **Plays** in the main navigation opens it for the team's admins and play makers (TEAM-3, #63): the team's sport's board, ready to draw. Drag players, opponents, and the ball with a finger, a pencil, or a mouse to show how a play unfolds; add more; label one with a number, a position, or a roster player; draw run (solid), pass (dashed), and block or screen (T) arrows, freehand lines, and text; erase; undo and redo (and ⌘/Ctrl+Z, Delete, and Escape on a keyboard). The tools sit beside the board on a tablet or laptop and below it on a phone, each big enough for a finger. On a phone the board runs the screen's width, under one bar: the step's controls (or, with something picked, what to do with it), undo, redo, and More, which holds **Save to plays**, **New board**, **Saved plays**, and whatever else has no room. Players, arrows, and text stay the same size however big the board is drawn. A drag moves a player; a tap picks one. The drawing stays on that device until it's cleared, so leaving never loses it; **New board** starts over (asking first) on any board.
  - **The Boot Camp Mix look** (#85): the header's tag says PLAYBOOK; on a phone the bar over the board has **Saved** and **Add step** as push buttons and undo, redo and More as round buttons in an ink outline on a hard shadow (redo greyed with nothing to redo; More's dots in the panel's lettering, navy on a white panel); the board sits on the page's dot grid, edge to edge and ruled off in ink above and below (a board too tall for that, like volleyball's full court, and any board on a tablet or laptop, framed in ink all round, square); the tools sit on their own row's color under an ink rule, each a round button in an ink outline on a hard shadow with a slightly bolder icon, the one in hand mustard and turned a little. The ball tool is the board's sport's ball, and the pass tool a dashed arrow. The field drawing is unchanged.
  - **The board's pieces** (owner's request 2026-11-22, #87: "they look better in the templates you have mocked up than they are actually in the app. can you update the app so that it has the play elements you mocked up?"), as the mockup (style 31's Plays) draws them, the same on every board and in every scheme, as the fields are, and scaled with the board (the sizes are on a 390-wide board): the team's players light blue (#7DB7DA) and the other team's coral (#EF6A52), discs of radius 10.5 in a 2.4 ink edge, lettered in ink in bold (9.4 for one letter, 8.2 for more, shrunk to fit a longer label); the ball white in an ink edge (basketball's orange, football's brown). Football keeps its X's and O's: the O's chalk in an ink edge, the X's chalk over ink with their labels under them in chalk outlined in ink. Arrows and freehand lines are chalk 2.8 wide over ink 6.4 wide, round-ended, with heads to match (about 11 long and 9 wide); a pass is dashed (7.5 on, 8 off) on both; a block or screen ends in a T. All the ink goes down first and the chalk over it, so where two cross, their chalk runs over both. A note is ink lettering on a white tag in an ink edge on a hard shadow. What's picked is ringed in mustard.
- **BOARD-3 · Steps.** A play can have up to 10 steps. A new step starts where everyone stands; **Play** moves the players and the ball smoothly from each step to the next.
- **BOARD-4 · Saved plays.** **Save to plays** keeps a copy, named, for the team: everyone on the team opens Plays to see them (for them it shows the saved plays, starting right under the team's header with the list, or "No plays yet. Your coaches' plays will show up here.", with no back row or second Plays title of its own; #31, owner's go 2026-11-16), step by step. The whiteboard's bar has **Saved** (on a phone) or **Saved plays** to open them. Admins edit, duplicate, delete, or put a saved play back on the whiteboard. Positions are only labels on the drawing; nothing is saved on a player (players have no position field, ROADMAP task 234).
- **BOARD-5 · Sharing a play.** Under a saved play's steps, for everyone on the team (owner's request 2026-10-27, ROADMAP task 315):
  - **Post to chat** posts a picture of the play's last step to the team's chat, with the play's name, and goes to the chat. The picture carries an **Open play** sticker: a tap opens that play in Plays, where anyone can play its steps and stop them. A deleted play opens to "This play was deleted." The switcher's preview reads "Play: Relay", and the push "Alex posted a play: Relay". Photos (DOC-7) leaves posted plays out. Versions of the app before 1.1 show the picture and name as a photo. Archived teams don't post.
  - **Save as GIF** makes an animated GIF of the play: the first step for 1.5 seconds, each later step gliding into place over 1.5 seconds (20 frames a second), and the last step held for 3 seconds before it starts over, forever. 720 pixels on its longer side. On a phone it's saved to the photo library (asking for add-only access the first time); in a browser it's shared where the browser can, or downloaded. It's named for the play.
  - **Share** makes the same GIF and opens the share sheet with it, to send in a text, an email, or another app (owner's request 2026-10-28, ROADMAP task 318). A browser without a share sheet downloads it. A play goes to another team through BOARD-6.
- **BOARD-6 · Sharing a play with another team.** A coach gives a play to a coach of another team, who adds a copy to their own team's plays (#141, owner's request 2026-12-01: "come up with a way for plays to be shared across teams. Like if one coach wants to share his play with others that they can then import into their own Team's playbook.").
  - **Share with another team**, in a saved play's More menu, for those who draw the team's plays (admins, play makers, super admins). It saves a copy of the play as it is now under a new code, and shows what to send: **Share** opens the share sheet with a link (**Copy link** where there's no share sheet), and under it the code itself, ten letters and digits shown in two halves (`7K3F9-QXM2B`), with none that's mistaken for another (no I, O, 0 or 1). The link and the code work for 30 days. The copy leaves the roster behind: no marker is tied to a player, and a marker that was keeps its label only if it's a number, so a player's name never goes to another team. Changing or deleting the play afterwards changes nothing already shared; sharing again makes a new code.
  - **The link** opens the shared play in the app (or the web app): the board, step by step, its notes, and "Shared by" the coach's name on their team. Under it, **Add to** each team the person draws plays for; someone who draws none is told it takes an admin or a play maker. Adding saves the play to that team as its own, with the same name, and opens it there. Signed out, the link goes through sign-in first.
  - **Import a play**, the button at the top of a coach's Saved plays, takes the code typed in (any capitals, with or without the dash) and opens the same page, to add to that team.
  - A code that was never one, or is past its 30 days, says the play isn't shared anymore. Whoever has the code sees that one copy and nothing else: not the team, its name, its other plays, or its people, and nobody can list shared plays. Versions of the app before this one don't know the link.

**Acceptance**

- Each board looks like its field or court, with its starting positions and the ball, on a tablet, a laptop, and a phone. On a phone the board, and a saved play for the team, run the screen's width.
- A coach drags players and the ball to show a play unfolding, draws arrows, adds steps, plays them back, and saves only when they want to keep one.
- Members view saved plays but can't change them, unless an admin made them a play maker; people not on the team can't read them; archived teams' plays are read-only.
- Anyone on the team posts a saved play to the chat, where its picture opens the play, and saves it as a GIF that plays its steps, holds the last for 3 seconds, and repeats, or shares that GIF through the share sheet.
- A coach shares a play with another team by link or code; a coach there adds a copy to their own team's plays within 30 days, with no player's name in it, and sees nothing else of the first team.

---

### 6.17 Dues (DUES) · Built

The owner's request (2026-11-06): team admins assign dues and fees, such as uniforms or the team fee, to players on a team or to people in a group, and track who paid and who still owes. Admins can share how to pay with Venmo, Cash App, or Apple Cash, but BattlePlan never takes or sends money: paying is person to person, outside the app. Nobody but the admins, and the Dues Admins the owner adds (DUES-6), sees what anyone else owes or paid.

The owner's request (2026-11-07): "In the dues section, allow for and account for partial payments for items. In the admin page make sure there's a good breakdown of who owes what." Admins record what each person paid, a part at a time or all of it (DUES-2), and see who owes what by due and by person (DUES-5). It's still a record of payments made outside the app: BattlePlan never takes or moves money.

The owner's request (2026-12-10): "make it so the accounting role only give access to the ledger and the overall unpaid amount. should be another role called "Dues Admin" that can see who owes what and be able to assign dues or waive them." Treasurers see the ledger and what's unpaid across every due, as one figure (LEDGER-1), and Dues Admins run the dues as admins do (DUES-6).

**Dues** is a button on the Team tab's card (the People tab's in a group), beside Invite, for everyone: admins and Dues Admins see every due, and everyone else sees only what they owe (route `/g/{groupId}/dues`). It's on for every team until its admins turn it off in Admin settings' Features, which hides it and keeps everything in it (TEAM-17, 2026-12-11).

- **DUES-1 · v1.1 · Adding a due.** Team admins, Dues Admins (DUES-6), and super admins (§3) tap **New due** (`/g/{groupId}/dues/new`): **What it's for** (up to 60 characters, "Uniform fee"), the **Amount** in US dollars, from 1 cent up to $10,000, an optional **Due date**, an optional **Note** (up to 280) that each person who owes it sees with their own share ("Each person who owes it sees this."), and **Who owes it**: on a team, every active player, and in a group, every member, each checked to start and any unchecked (up to 100 people a due). Checking someone charges them; it shows nobody what anyone else owes, which the form says under the heading ("Each person sees only their own share. Only admins and Dues Admins see everyone's.", #153, owner: "make sure that if i check "everyone who owes it sees this" doesn't mean they can see what other people owe as well"; DUES-4). Saving again after a lost connection never adds the due twice. Admins see each due on the Dues screen with how it's going: "4 of 12 paid · 1 partly paid · $90 left", with a bar for how much of the money is in, or "All waived". **Edit due** (`/g/{groupId}/dues/{dueId}/edit`) changes what it's for, the amount, the date, and the note, and everyone's share changes with it, keeping every payment recorded on it and what was waived for each person (#175): each share is the new amount less its own waivers, a share whose payments cover that is Paid, and one they don't owes the rest. When the amount changes and someone has paid anything, it asks first ("1 person has paid some or all of it. What they paid stays recorded, and anyone who paid less than $50 will owe the rest."), adding "What was waived for anyone stays waived, so they owe the new amount less that." when anyone has part waived. An amount below what someone already paid is refused ("Emma #7 has already paid $30. Undo a payment on their share first, or keep the amount at least that.", or for a share marked paid before payments were recorded, "Emma #7 is marked paid at $45. Mark their share not paid first, or keep the amount at least that."), and so is one below what someone paid plus what was waived for them ("Emma #7 has paid $20, and $10 of their share is waived. Undo a payment or the waiver first, or keep the amount at least $30.", or with nothing paid, one no more than what was waived: "$10 of Emma #7's share is waived. Undo the waiver first, or keep the amount more than that."), in the app and again on the server, which checks every share in the same transaction as the edit, so a payment recorded at that moment can't slip past it; the app doesn't cap or rewrite a payment, since it records money that really changed hands. A share marked paid before payments were recorded (2026-11-07) counts as paid in full at its amount: when the amount changes, it becomes one payment of that amount, on the day it was marked paid. On a due's screen, admins **Add people** it left out, such as a player who joins mid-season; their share starts owed. Waive takes someone off. **Delete due** asks first ("Everyone's record of it goes too.") and removes the due and every share of it.
- **DUES-2 · v1.1 · Who paid, in full or a part at a time.** Each person on a due has their own share: a player on a team, or a member in a group. Admins open a due (`/g/{groupId}/dues/{dueId}`) to see **Owed in all**, **Paid**, and **Unpaid** on it (the owner, 2026-12-10: "change left to unpaid"), then everyone on it, who owes most first (by what's left, then by name), then who paid, then who's waived. Above the shares, admins read "Tap someone to record a payment, mark them paid, or waive some or all of what's left.", and each share they can change has a chevron beside where it stands, so it's plain the row opens (2026-11-07: the owner couldn't find how to record a partial payment). Each share says where it stands, in words and a pill: **Unpaid** ("$45"; Owes until #153, owner: "Change "owes" to "unpaid" if it's unpaid"), **Partly paid** ("$20 of $45 paid · $25 left"), **Paid** ("$45 paid"), or **Waived** ("$20 of $45 paid · rest waived" when some was paid first). With part waived (#175, below) the line says so apart from what was paid: "$10 waived · $35 left", "$20 of $35 paid · $15 left · $10 waived", or "$35 paid · $10 waived". Paid's pill is the scheme's green, Partly paid's lemon and Unpaid's tangerine, the same in every scheme so the two never look alike (owner: "make the Unpaid bubble orange"), and Waived's an outline (§7.2). While something's still owed on a share with a date, all of it or the rest, a second pill under its own says how near the date is, by the date on the viewer's phone (#175, owner 2026-12-07: "add a light grey "due soon" tag that is there 7 days before a payment is due, but not the day of. Then add a pink "due today" button on the day that it is due, and a red "past due" that is there 10 days after it was due."): **Due soon**, filled light grey with a darker edge so it never looks like Waived's outline, from 7 days before the date through the day before; **Due today**, pink, on the date; none from the day after through the 9th day after, so the share shows only Unpaid or Partly paid (owner, 2026-12-07, after the first build: "it should just say "unpaid" or "partly paid" on days 1 to 9. On day 10 it starts adding the more aggressive looking tag like "past due" in red."); and **Past due**, red (cherry in every scheme, even Army green's, whose warnings are yellow; #153, owner: "Add another red bubble with "past due" when the deadline passes and the payment isn't paid in full yet"), from the 10th day after until it's paid or waived. Paid and Waived shares, and dues with no date, have none, and nothing is sent: the pills are only in the app. These are the tags as the app ships them: super admins can change each tag's words and colors, and the days Due soon and Past due start, for everyone (ADMIN-12, #176). A row reads its date as before ("Due Nov 13"), its sheet says where it stands ("$45 · Unpaid · Past due"), and screen readers hear the date pill last ("Emma #7, $45 unpaid, Due Nov 13, Past due"). Partly paid stays the one money pill while some is paid and some is left, as the 12-07 red team recommended over showing Unpaid beside it (the owner had asked that "partly paid should be independent from unpaid and paid status"), so a row has at most two pills: where its money stands and where its date stands. Tapping one opens it: **Record a payment** (any amount from 1 cent up to what's left, the day it was paid, today unless changed, and a short note of up to 60 characters, like "Venmo" or "Cash at practice", which whoever owes it can see too), **Mark paid in full** (records what's left, today, in one tap), **Waive part** ("Lowers what's owed, like a sibling discount": any amount from 1 cent up to less than what's left, since waiving all of it is Waive, the day, today unless changed, and a note of up to 60 characters, like "Sibling discount", which whoever owes it can see too; #175, owner 2026-12-07: "yes add the waive part of it option"), and **Waive** (or **Waive the rest** once some is paid: what was paid stays, and nothing more is owed); a waived share has **Undo waive**, back to Paid if its payments cover it, or owing the rest. Its **Payments**, newest first, show the amount, the day, who recorded it ("Recorded by Coach Lee", or "a former member"), and the note, each with **Undo** for a mistake, which asks first ("$20 comes off what Emma #7 has paid.") and owes that much again. Its **Waived** list, under Payments, shows each part waived the same way ("$10 waived · Dec 1", "Waived by Coach Lee", its note), each with **Undo waiver**, which asks first ("Emma #7 owes $10 more again.") and puts it back on what's owed, Paid no more if it was. A waived part lowers that person's share and never counts as money paid; a share whose payments cover the lowered amount is Paid. A share can hold up to 20 waivers ("This share has 20 waivers, the most it can hold. Undo one and waive both together, or waive the rest."), apart from its payments. A share can hold up to 50 payments; one more, Mark paid in full included, says so ("Undo one and record it again with this one added, or waive the rest."). Screen readers hear each change ("Emma #7: $25 left of $45"), and each share as one sentence ("Emma #7, $25 left of $45, Due Nov 30"). A share marked paid before payments were recorded (2026-11-07) reads Paid, as paid in full, with **Mark not paid** instead of Undo; one owed counts nothing paid, and waived stays waived. Two admins recording at once both count: each payment is added to the share as it is when saved, never to an older copy, and nothing is ever more than what's owed. On an archived team, admins can still open a share to see its payments, and change nothing. Everyone else sees only their own, under **What you owe** with the total still owed ("$70 owed", "All paid. Thanks!", or "Nothing owed."), each share with what's been paid and what's left ("$20 of $45 paid · $25 left") and its pills, where its money and its date stand, and the due's note; a share with payments opens to show each one, its amount, the day, who recorded it, and its note, with nothing to change: in a group, the member's own share; on a team, the shares of the players they answer for, as a parent or guardian or as the player themselves ("For Emma" when the shares are for more than one person), and on a team that was a group (TEAM-14) their own shares from before. On a team, someone not linked to a player yet is pointed to **Who are you here for?** (PLAYER-3), or told their claim is waiting. A due that anyone still owes from the 10th day after its date reads "Past due since Nov 13" on the Dues screen and its own ("Overdue since" until #153; from the day after until #175), and each share still owed has its date pill (above). Shares keep the player's or member's current name. Nobody else sees them, not even that they exist. With **Add to ledger** checked, a payment recorded also goes in the team's ledger (LEDGER-5), for admins who write in it.
- **DUES-3 · v1.1 · How to pay.** Admins and Dues Admins, and on a team its coaches (TEAM-3; owner's request: "the team admin or coach"), **Edit how to pay** on the Dues screen: a Venmo username, a Cash App $cashtag (a pasted profile link saves as the handle it names), an Apple Cash phone number or email, and a note ("Put your player's name in the note"), any of them left empty. Dues and who paid stay the admins' and Dues Admins'. Everyone on the team sees them, with who saved them last ("Updated by Coach Lee", or "a former member") and "Pay the team directly. BattlePlan doesn't handle payments." Each has **Copy**; on the web and in the Android app, Venmo and Cash App also have **Open**, which opens the person's Venmo or Cash App page. The iPhone app only copies, as a precaution; Apple's rules would allow Open too. Paying never happens in BattlePlan, and nothing is marked paid on its own: an admin records each payment once the money arrives.
- **DUES-4 · v1.1 · Privacy.** Enforced by the server's rules, not only the app: a due itself is seen only by the team's admins, its Dues Admins (DUES-6), and super admins; a share by them, the member it's for, or the people linked to its player (a parent or guardian, or the player themselves); how to pay by everyone on the team. Only the team's admins, its Dues Admins, and super admins add, change, and delete them, except that a team's coaches also change how to pay: a due and everyone's share of it are added, changed, and deleted together on the server, which checks who's asking and who's charged, while admins record payments and waive shares in the app, where the rules accept only one payment added (in their own name, from 1 cent up to what's left, at most 50 a share) or one taken back, with the share's total and status to match, or one part waived (in their own name, less than what's left, at most 20 a share) or one waiver taken back, with the share's amount moved by it, so a share's amount and what's waived on it always add up to the due's (#175). Members, guardians, and coaches record none, their own included. Archived teams are read-only. Dues go with the team when it's deleted (TEAM-9). Direct conversations have no dues.
- **DUES-5 · v1.1 · Who owes what.** For admins and Dues Admins only (owner's request, 2026-11-07, above). The Dues screen opens with **Owed in all**, **Paid**, and **Unpaid** across every due ("$270 owed in all, $150 paid, $120 unpaid" to screen readers), and once anything's waived, what was waived, kept apart from what was paid (#175), with a bar for what's paid, read by screen readers as one sentence ("$270 owed in all, $150 paid, $120 unpaid", and "$10 waived" after it once anything is), and **Who owes what** under it (`/g/{groupId}/dues/people`), one tap away. Who owes what has the same totals, then each person (a player on a team, a member in a group), who owes most first, then by name: their name and what's left ("$65 left", or "Nothing left"), what they've paid of what they owe in all ("$10 of $75 paid"), and a row for each due they're on, with what it's for, where it stands, its date while something's left, and its pills. Each person reads as one heading ("Ava #12, $65 left of $75"), and each row as one sentence ("Ava #12, Tournament fee, $20 left of $30"). Tapping a row opens that due, to record a payment, with **Who owes what** to go back. A due's own screen has its totals the same way (DUES-2). Members who open the address are told "Only admins and Dues Admins see what everyone owes." and read nothing; What you owe shows them only their own (DUES-2). It fits every color scheme, phones and wide screens (up to 560 points wide, centered), and text at 200%.
- **DUES-6 · v1.1 · Dues Admins.** The owner's request (2026-12-10, above). From the Dues screen, the owner's **Dues Admins** button (`/g/{groupId}/dues/admins`), the owner's alone (and super admins', for support), lists them ("Dues Admins see who owes what, add, change and delete dues, record payments and waive them, as admins do, without being admins. Only you see who they are."; "Admins run the dues already, so they aren't listed here."). **Add a Dues Admin** offers anyone who has joined but the owner, the admins and those already Dues Admins; tapping one asks before **Remove as Dues Admin** ("They'll see only their own dues again."). A Dues Admin sees the Dues screen as admins do: the totals, Who owes what, every due and share, New due, Edit due and Delete due, Record a payment, Mark paid in full, Waive part, Waive and their undos, and Edit how to pay; Add to ledger (LEDGER-5) only if they also write in the ledger. They're not team admins: nothing else on the team changes for them. Nobody else sees who they are: there's no tag on anyone's card, the roster, or their page, and each one's record is readable only by them, the owner and super admins; Dues' line under the title says "Only admins and Dues Admins see what everyone owes." A record counts only while its person is on the team. A Dues Admin who leaves or is removed, or deletes their account, stops being one, and one given the team needs none, as its owner. A new season (TEAM-16) keeps the Dues Admins who come along. Archived teams are read-only for them too.

Store payment rules: dues are paid person to person, outside the app, for real-world things like uniforms and team fees, so neither store's in-app billing applies and neither takes a cut. The guidelines, with links and the date they were read, are in [STORE-CHECKLIST.md, Store payment rules](STORE-CHECKLIST.md#store-payment-rules).

**Acceptance**

- An admin adds a $45 uniform fee for the whole roster in under a minute, and marks people paid as the money comes in, seeing "4 of 12 paid · $90 owed".
- The owner, or a Read and write treasurer, records a payment with Add to ledger checked, and it's in the ledger as money in (LEDGER-5); undoing it in Dues takes it out of the balance there.
- A parent sees what their own players owe, the total, and how to pay, and never what anyone else owes or paid; a member of a group sees only their own.
- Venmo and Cash App copy everywhere and open on the web and Android; no payment is made or recorded by BattlePlan itself.
- Someone not an admin can't read another person's share or any due through the server, whatever app asks, unless the owner made them a Dues Admin.
- The owner makes a parent a Dues Admin, who then adds a due, records a payment and waives a share, without being a team admin; nobody else on the team can tell (DUES-6).
- An admin turns Dues off and back on in Admin settings (TEAM-17), and every due, share and payment is as it was, with nothing deleted while it was off.

### 6.18 Ledger (LEDGER) · Built

The owner's request (2026-12-10, #182): a ledger of the team's own money in and out, such as tournament fees, uniforms, field rental and sponsorships, with receipts, that only certain people see. Asked the same day: "the ledger would have its own access roles?", then "can treasurer roles not be seen by others on the team card? would like for only team owner to be able to add treasurer roles. should be a read role and a read/write role. Would also like for there to be an option to add a payment record to the ledger when i mark a parent's due as being paid or partially paid." Then: "great. do #182". Like Dues, it's a record of money that changed hands outside the app: BattlePlan never takes or moves money.

**Ledger** is a button on the Team tab's card (the People tab's in a group), beside Invite and Dues, for the team's owner and its treasurers only; nobody else sees the button or learns there's a ledger (route `/g/{groupId}/ledger`). Direct conversations have none. It's off for every team until its admins turn it on in Admin settings' Features, and turning it off again hides it and keeps every entry (TEAM-17, 2026-12-11).

- **LEDGER-1 · v1.1 · The ledger.** At the top, the **Balance**, **Money in** and **Money out**, kept by the server from every entry that counts, and once the team has had dues, **Unpaid dues**: what's still unpaid across every due (DUES-5's Unpaid), kept by the server as shares change, one figure that never says whose it is (the owner, 2026-12-10, above: treasurers get "the ledger and the overall unpaid amount"). Screen readers hear them as one sentence ("Balance $250. Money in $630. Money out $380. Unpaid dues $120."). Then filter chips: **All**, **Money in**, **Money out**, and each category, with what the pick shows ("Shown: $0 in, $180 out"); then **Show removed entries**, off to start. Then the entries by month, newest first ("December 2026", with "$45 in · $120 out · −$75 net"; the oldest month on screen leaves its totals out until all of it has loaded), each entry with what it was for, who paid or was paid, how, and the day ("To Parks Dept · Check · Nov 21"), a clip when it has a receipt, and the amount, plus in green for money in and minus for money out ("+$45", "−$120"). 100 entries load at a time, with **Show older entries** for more. The owner's line under the title says "Only you and the treasurers you add see it."; a treasurer's, "Only the owner and the treasurers they add see it." On an archived team it's read only. It fits every color scheme, phones and wide screens (up to 560 points wide, centered), and text at 200%.
- **LEDGER-2 · v1.1 · Who sees it: treasurers.** The owner always sees and writes it. From the ledger's ⋯ menu, **Treasurers** (`/g/{groupId}/ledger/treasurers`), the owner's alone, lists the treasurers, each at **Read** ("Sees the ledger and exports it") or **Read and write** ("Also adds, edits and removes entries, and adds dues payments to it"); **Add a treasurer** offers anyone who has joined the team but the owner and those already treasurers, then the level; tapping one changes the level or **Remove as treasurer**. Nobody else sees who the treasurers are: there's no tag on anyone's card, the roster, or their page, and a treasurer's own record is readable only by them, the owner and super admins (the server's rules). A treasurer who leaves or is removed, or deletes their account, stops being one. When the owner gives the team to someone else, the old owner stays on as a Read and write treasurer, which the new owner can change. A new season (TEAM-16) keeps the treasurers who come along at their levels. Super admins can read any team's ledger for moderation, as with the rest of a team (§3); the app never says so.
- **LEDGER-3 · v1.1 · Entries.** **Add entry** (`/g/{groupId}/ledger/new`), for the owner and Read and write treasurers: **Money in** or **Money out** (out to start), the **Amount** in US dollars, from 1 cent up to $100,000, **What it's for** (up to 60 characters), a **Category** (Dues, Fees and registration, Tournaments, Uniforms, Equipment, Fields and facilities, Officials, Travel, Food, Fundraising, Sponsorship, Donation, Refund, Starting balance, or Other, to start), the **Date** (today unless changed), **Paid to** or **Received from** (optional, up to 80), **How** (Cash, Check, Venmo, Cash App, Zelle, PayPal, Card, Bank transfer, Other, or Not said), a **Note** (optional, up to 280), and up to 5 receipts (LEDGER-4). Picking Dues says "To add a dues payment, check Add to ledger when you record it in Dues.", so a payment isn't counted twice; it can still be picked. An entry's page (`/g/{groupId}/ledger/{entryId}`) shows all of it, its receipts, "Added by Coach Lee · Dec 3", and "Edited by Sam Rivera · Dec 5" once it's changed (anyone no longer on the team is "a former member"). Its ⋯ menu has **Edit entry** and **Remove entry** for writers. Remove asks first ("It stays in the ledger, struck through, and stops counting toward the balance. It can't be put back."): entries are never deleted, so the record keeps every mistake and who fixed it. A removed entry says who removed it, and when. An entry from Dues (LEDGER-5) isn't edited here ("From Dues. Its amount and date change there."), only removed.
- **LEDGER-4 · v1.1 · Receipts.** Up to 5 an entry, each a photo (**Take photo**, on a phone with a camera, or **Choose photos**) or a PDF (**Add PDF**), up to 10 MB each, uploaded as they're picked and counted toward the team's storage (STORE-1); a photo's location is taken out first, as in chat. They open full screen, swiping between an entry's receipts, photos to pinch and zoom and PDFs in the app's viewer, with **Share**. Only those who see the ledger can open them (the server's Storage rules). A receipt taken off an entry is deleted with it; one uploaded for an entry that was never saved is deleted within two days. In **Media** (STORE-5), the owner and treasurers see receipts as "Receipt · Field rental"; other admins don't see them, only a line that says how many there are and the room they take ("3 ledger receipts · 2.4 MB"), so the storage meter still adds up. Deleting one there takes it off its entry; only someone who sees the ledger can.
- **LEDGER-5 · v1.1 · Dues payments in the ledger.** On a share's sheet in Dues (DUES-2), an admin who writes the ledger (the owner, or a Read and write treasurer who's an admin) sees **Add to ledger** ("Also put this payment in the team's ledger") above Record a payment and Mark paid in full, checked to start. Recording a payment with it checked puts the payment in the ledger as money in under Dues, with the due's title, whose share it is, the amount, the day and the note, saved in the same write as the payment, so there's never one without the other; a retry adds nothing twice. Unchecking it is remembered for that team on that phone or browser. Each earlier payment not in the ledger yet has its own **Add to ledger** on the sheet, which adds it exactly as recorded. Undoing a payment in Dues removes its entry ("Payment undone in Dues"), and deleting a due removes those of its payments ("Due deleted in Dues"); both stay in the ledger, struck through, and stop counting. Waivers never go in: no money changed hands. Admins who don't write the ledger see none of this.
- **LEDGER-6 · v1.1 · Export, backups, and a new season.** **Export** in the ⋯ menu makes a spreadsheet file (CSV) of **This month**, **Everything**, or **Pick dates**, oldest first: the date, In or out, the category, what it was for, from or to, how, the amount ("-25.50"), the balance after it (carried from every entry before, so a month starts from the balance it really had), where it came from (Dues or Entered), how many receipts, the note, and who added and edited it. Removed entries are left out, and a cell that would run as a spreadsheet formula is written as text. The web downloads it; phones share it, or save it. The ledger, its treasurers and receipts are in team backups (ADMIN-11). **Start a new season** (TEAM-16) asks **Carry over the ledger balance** ("$250, as the new team's starting balance"), checked to start, when the ledger has a balance: the new team's ledger starts with one Starting balance entry; the old team keeps its ledger, read only. The ledger goes with the team when it's deleted (TEAM-9).

**Acceptance**

- The owner adds a treasurer at Read and write in three taps, and nobody else on the team can tell who it is, from the app or the server.
- A treasurer adds a $120 field rental with a photo of the receipt in under a minute, and the balance changes at once.
- A member or an admin who isn't a treasurer can't read a ledger entry, a receipt, the balance, or who the treasurers are through the server, whatever app asks.
- A removed entry stays, struck through, and the balance leaves it out; nothing in the ledger can be deleted from the app.
- A treasurer sees "Unpaid dues $120" on the Ledger, the same as Dues' Unpaid, and still can't read any due or anyone's share (DUES-6).
- A new team has no Ledger until an admin turns it on in Admin settings (TEAM-17); turned off and on again, every entry, receipt and treasurer is still there.

## 7. Design system and UI

### 7.1 Brand

- **Name:** **BattlePlan**, one word with a capital B and a capital P (#120, owner 2026-11-27: 'change everything on the website and app to reflect "BattlePlan" instead'; spelled "Battleplan" before). Every screen, email, notification, web page, and store text writes it that way, and it is the name under the app's icon; in the stores the app is "BattlePlan by Battle Sports". Web addresses, the package and bundle ids, the repository, and the Firebase projects stay lowercase (`battleplan`). Names in code and the bundled fonts' family names (Battleplan Sans, Battleplan Stencil) keep the old spelling, since nobody reads them in the app. Nothing stored is rewritten: the audit log's actor id for what the server does by itself is still `Battleplan`, and the log shows BattlePlan for it.
- **Logo:** Bubble Tank (owner's pick, 2026-12-07, option 44 of the third round of icon options, picture icons with no letters; #174: "make 44 the new icon on the site, favorites, ios app store, and google play store app icons."): a team chat as a tank. A chat bubble in the app's coral, lighter at the top (`#FF9480` to `#F2644C`), typing its three cream dots, is its body, its tail out behind, riding a pill-shaped track whose four wheels are a basketball (a basketball's own orange, `#FF9A3C`), a soccer ball, a volleyball (white with royal blue seams), and a baseball, because the app is for every sport, with its gun out of the bubble's shoulder, 24 degrees up and to the right: a straight, flat-sided barrel with a square muzzle (the owner, of the round's first bubble tanks, whose gun had round ends and whose track had three wheels: "can you make the cannon barrel straighter and less bubbly? can you add variants that have 4 "wheels" instead of 3?"). Every part is in a thick ink (`#0B0B0A`) edge on a hard ink shadow, down and to the right, as the app's own candy pieces are, and nothing has a thin light outline (the owner turned down an earlier tank as a sticker in a cream border: "dont think #26 fits everything else because of the thin outline"). It has no letters (the owner's ask for the round: "Doesnt have to have any letters on it, but also it needs to be simple and catchy."): the bubble says chat, the tank says battle, the balls say every sport, and the name is written beside or under it wherever the logo is shown. It follows BP Tank (2026-12-06 to 2026-12-07, #172, option 26 of the second round): a heavy leaning coral B and P (Kanit Black Italic's outlines, the P's bowl raised so it couldn't be read as a D) as the tank's body, on a longer track with lugs and the same four balls, on the same royal blue tile and see-through wherever it could be (the owner: "transparent where possible but royal blue background where not possible and where it wont conflict. the app icons on iOS and android should be the royal blue backgrounds. the background on the getbattleplan.app landing page should be transparent to blend in with the website."), all of which Bubble Tank keeps. Before that, All Sports (2026-11-27 to 2026-12-06, #119 and #121): the same tank with a coral B alone on a basketball in yellow, a soccer ball and a baseball, on an Army green tile (`#4A5327`). Plus the wordmark: "BattlePlan" in Lilita One's bubbly letters, white on a navy hard drop straight down (0.07 em), the look of the Candy Pop scheme's header titles before Boot Camp Mix (owner's ask, 2026-11-24: "Text look for "BattlePlan" on those should be the original bubbly look that Candy Pop used for the header."), drawn from the letters' outlines rather than a font (`website/wordmark.svg`, and the sign-in screen's `BrandWordmark`, which adds a navy edge on a light page); it sits beside the logo in the website's header and the link preview and Play feature graphic, and under it on the sign-in and web loading screens. The logo is the tank on no tile, the page showing around it (`website/logo.svg`; owner's question, 2026-11-24: "whhy wouldnt the tile behind the tags be transparent?"): the website's header mark, the sign-in screen's, the web app's loading screen's, and the link preview's and Play feature graphic's. The landing page shows it the same way, see-through, where five apps run to one (#172: "transparent to blend in with the website"; it showed the icon on its tile until then). Off the tile its track is Army green (`#4A5327`) where the app icon's is black: most of those pages are black, and a black track in a black edge couldn't be seen on them. Only what has to be an app icon sits on a tile, Candy Pop's royal blue (`#1748D4`) with a lighter blue behind the tank and a faint navy dot grid, since Apple refuses an app icon with any transparency and Android draws every icon on a background layer: the iOS and Android icons (Android's adaptive icon has the tile as its background picture, and its themed icon is the gun, the bubble, and the track as one shape, the typing dots holes in the bubble and each ball a disc in a hole in the track), the Play listing's icon, the web app's icons, the Apple bookmark icon, and the PNG favicons. The splash screens show the logo on Dark's page. The browser tab draws a simpler copy for 16 px (`favicon-small.svg`: the bubble and its dots, the gun, the track, and the four balls as plain discs, with heavy edges and no shadow or tile). All of them are drawn by `tools/make_brand.py`. From 2026-11-24 to 2026-11-27 the mark was the Sticker Pair, two candy dog tags on a white ball chain, a lemon one with a white stencil B in front of a coral one, on a Candy Pop royal blue tile (`#1748D4`); store builds made before All Sports keep it, store builds made before BP Tank keep All Sports, and 1.5.5's keep BP Tank. From 2026-11-06 to 2026-11-24 the mark was the Stencil Crest, an upright team-patch shield with a cream stencil B and a coral hem on an Army green tile (store builds made before it keep it); from 2026-10-26 to 2026-11-06 it was the Sticker Crest, a tilted lemon shield with a B in a chat bubble on blue raspberry (iOS 1.1 keeps it); before that, a white flag on a pole with an angular B cut out of it (2026-10-14), which the 1.0 build keeps.
- **Primary color:** Army green `#474C2B`, the Army green scheme's and the Play feature graphic's; it was the app icon's background (a radial gradient from `#50552F` to `#3D4124`) until the Sticker Pair (2026-11-24), whose tile was Candy Pop's royal blue `#1748D4`; the icon was on Army green again with All Sports, a little brighter (`#4A5327`), and is on the royal blue again with BP Tank (#172) and with Bubble Tank (#174). The splash screens are on `#0E0E0D`, Dark's page from when Dark became the default color scheme (2026-11-10, SET-2), near Black's old `#0D0D0C` and, since #151, its new black; they were Army green before. Blue raspberry `#4D9BFF` was the 1.1 icon's background and is still a candy; deep blue `#2F5BEA` (Q9) was the 1.0 mark's color and is still the first team color.
- **Team colors** mark which team is which: the color is on the team's logo or initials badge, in the switcher, and as its dot in Your schedule. It doesn't tint the pages, which follow the color scheme each person sees (SET-2, §7.4). My chat balloons keep the scheme's own color (mustard, or white in Black) unless the chat look picks the team color (CHAT-18).

### 7.2 Look and feel

**Boot Camp Mix**, from #85 (the owner's pick, 2026-11-22: "let's replace the existing themes with these 3 themes", from the Boot Camp Mix mockups; Open Field before it, from 1.1, and Gumdrop Pop before that): a comic-book boot camp, loud and friendly:

- three kinds of lettering (**Team Shirt**, #104, the owner's pick 2026-11-27 from the less-stencil mockups: "update the site and app to do look 56 Team Shirt with the Lato font"): rounded, bubbly letters for names of things, titles and date numbers, written as they're typed; the stencil, in capitals, only where something is stamped on (tags, stamps, dog tags, a date's weekday, a starburst); and a plain font, Lato, for buttons, labels, tabs, people's names, and everything you read. From #85 until then the stencil was on every title, label, button, tab, and count, over Nunito to read;
- ink everywhere: a 3 px ink outline on every panel, button, field, and balloon, and hard offset shadows with no blur, down and to the right;
- square panels on the page, a dot grid behind them, and rows split by 3 px ink lines;
- camouflage only in headers: our own soft blotches, never a real pattern or insignia, with a halftone fading in from the top right;
- push buttons: a rounded face on a hard shadow that shifts down and right onto it when pressed or picked;
- mustard tags, turned a little, over titles ("TEAM CHAT", "GAME · HOME"), and big outlined titles in white with an ink stroke and a hard shadow;
- your own balloon and reactions in the scheme's trim (mustard; white in Black, blue in Graphite, silver in Central Wildcats, gold in Geaux Tigahs); others' balloons in the panel color;
- colors with meanings: green for Going, orange for Maybe, `#FF8A80` for Can't go, red for games, warnings, and the send and + buttons, blue for practices and Directions, purple for social events; and on Dues, lemon (`#F8D84A`) for Partly paid, tangerine (`#EE8131`) for Unpaid, cherry (`#D4343C`, lettered white) for Past due, pink (`#F58BC2`, lettered ink) for Due today, and light grey (`#DCDFE4`, edged `#A3A9B2`, lettered ink) for Due soon, the same in every scheme, Past due red even where the scheme's warnings aren't (#153, #175), as the app ships them (super admins can give each tag a color for light schemes and one for dark, ADMIN-12);
- dog tags for players; the current tab's icon on a mustard tile.

Today's layout and wording stay; the content still carries the visual weight.

### 7.3 Design tokens

| Token | Values |
|---|---|
| **Color** | Twelve color schemes (§7.4), each a `CampPalette`: ink, shadow, page and its dots, panel, tab bar, the lettering on the page and on panels (the same in every scheme as it ships since Tropic Blue left in #106; the theme editor can set them apart, as Tropic Blue's white on its blue page and navy on its white panels were, and Candy Pop's until #90) with their muted shades, the trim (mustard, silver, gold, or coral), your balloon, red, blue, green, orange, purple, the unanswered dog tag, the answer row, the tools row, the disabled icon, four camouflage colors, the header's halftone and lettering (white on Sky Blue's blue camouflage, over its navy-lettered page), and the ball chain. Can't go (`#FF8A80`), Dues' Partly paid lemon, Unpaid tangerine, Past due cherry (#153), and Due today pink and Due soon grey (#175), and a title's white fill are the same in every scheme. Lettering on any bright block (the trim, green, orange, light blue) is ink; on the red, the ink or white, whichever reads. Every text color is contrast-checked in all twelve, and in a scheme edited to have two letterings. |
| **Type** | Bundled with the app, the same on every platform, three families (Team Shirt, #104; `tools/make_fonts.sh` builds them): **Lilita One**, the wordmark's bubbly letters, in its one weight, for names of things, titles and date numbers: the team's name, a screen's title, an event's title, the question on a card ("Are you going?"), month labels, the date on a pennant and on a starburst, big counts, section headings, dialog and sheet titles, and a team's initials on its badge; as written, not capitals, spaced 0.01 em. **Battleplan Stencil** (Big Shoulders Stencil at weight 900, always capitals) only for lettering that is stamped on: tags, the Going!, Maybe and Can't go stamps, initials on dog tags and avatars, the weekday on a pennant, the small line and the countdown on a starburst, and the event page's crest letter; spaced 0.05 em (tags 0.09 em). **Battleplan Sans**, which is Lato cut to Latin letters (Vietnamese included; without small capitals, old-style figures or hinting, about 100 KB a weight) and renamed, as its license asks of a changed copy, for everything else: **Black** for buttons, people's names, counts and badges, the picked view or segment, and small capital labels ("NEXT UP", "POLL", a day divider, a field's label: 11 px, spaced 0.08 em, put in capitals in code and read in plain case by screen readers); **Bold** for tab names, the schedule's views, segments, chips, row labels, links, reaction counts, and bold spans (a row's title, a place's name, an amount, a name in a sentence, unread); **Regular** for messages, the message box, fields, second lines, and times. Lilita One is always asked for its own weight, since the engine would fake a heavier one; a letter it lacks (it has Latin-1 and a little more: no Polish, Czech, Turkish or Vietnamese letters) draws in Battleplan Sans's Black, as heavy as the title around it, and Cyrillic and other scripts draw in the platform's fallback font. All three are under the SIL Open Font License, bundled with their OFL.txt and listed in Licenses as Lilita One, Battleplan Sans (Lato), and Battleplan Stencil (Big Shoulders Stencil). Before #104 the stencil set every title, label, button, tab, and count (#85), over Nunito to read (#97, in place of #85's Comic Neue). Sizes, about a tenth under the stencil's, as the bubbly letters are wider: the team name 31 (stepping down to 27, 24, 21, then two lines at 21 or 18 to fit, §5.2), page titles 45 stepping down to 23, a screen's title 29, section headings 22, dialog and pushed screens' titles 23, an event's title 20 in the schedule and 28 on its chat card, push buttons 15 (the schedule's answer buttons 13.5), a person's name over a message 14.5, labels 14 and 12, tab names 11, tags 11. Nothing is under 11 (12 until #104). Layouts survive system text scaling up to 200%. |
| **Buttons** | The candy finish (#98): glossy gumdrops. Push buttons: 41 tall (48 with the lip), corners of 17 (14 on small ones, 20 on the event page's RSVP buttons; pills on Sugar Rush), a 3 px ink outline, a face on a lip of its own darker shade (lightness × 0.66 and saturation × 0.85, × 0.46 under a face darker than 0.2) 7 px deep with the ink carried round under it (6 under the schedule's answer row, 8 under the event page's RSVP buttons), a 2.5 px white highlight along the top of the face (45%, 9% on a dark face) and a white shine streak near its top left (75%, 17% on a dark face); picked or pressed, the face sinks 3 px (4 on the RSVP buttons) onto its lip, 4 deep. An unpicked button is a licorice gumdrop, the panel color on its darker shade. The main action's face is your color (the trim; white in Black, blue in Graphite, yellow in Army green). Round icon buttons (the header's, +, send, the row badges, the crest): glossy balls, a 36 px circle in a 2.5 px ink outline on a 4 px lip, with a tilted oval shine; an unread count is a red drop on a red lip. What can't be pressed doesn't look pressable: a locked RSVP answer is one flat tag, and a closed poll has no rings (#53). |
| **Spacing** | 4-point grid: 4, 8, 12, 16, 24, 32, 48. Teams, Profile, and pushed screens keep their rows and text 20 from the edge, level with their titles; elsewhere side padding is 16 on phones and 24 on wide screens. |
| **Corners** | 15 for panels, cards, sheets, and dialogs (20 on Sugar Rush), square for menus; 17 for push buttons; 19 for speech balloons; 14 for the current tab's tile, 11 for the picked view and the When box, 10 for stamps and chat dog tags, 12 for hanging dog tags, 7 for tags, 8 for month and answer labels; round for icon buttons, row badges, and avatars (#98). |
| **Elevation** | No soft shadows. Panels stand on a hard 4/4 offset shadow (Sugar Rush's on a lavender lip, 7 deep), titles on a 3/3 drop; every candy piece (buttons, tags, stamps, the tab tile, badges, dog tags) on its lip, straight down (#98). |
| **Icons** | Material Symbols Rounded, the same set on every platform |
| **Motion** | 150–250 ms with standard easing. Respect the system "reduce motion" setting. |

### 7.4 Boot Camp Mix and its color schemes

From #85 the app has one look, **Boot Camp Mix**, in twelve color schemes (three from #85, four from #86, three of #89's four, Desert Tan from #90, which also put Royal & Gold, Royal & Yellow since #117 and True Royal since #125, in Candy Pop's place, and Sugar Rush from #98; #89's Teal Wave left in #105 and #90's Tropic Blue in #106; #151 put Noir's look in Black and Nightfall's in Graphite); they share every shape, font, and part, and differ only in color, but for Sugar Rush's own touches, True Royal's plain headers, and Black's and Graphite's plain headers with no sprinkles. The lettering (**Team Shirt**, #104: bubbly titles, the stencil only on what's stamped on, Lato for the rest; §7.2, §7.3 Type) is the same in every one.

**The candy finish** (#98, owner's go 2026-11-23: "Go ahead and implement thse changes to all the themes", mockup 51 Lemon Drop on every scheme in its own colors): every push button, tag, badge, stamp, and dog tag is a glossy gumdrop on a lip of its own darker shade with the ink carried round under it, a white highlight along its top, and a shine at its top left (§7.3 Buttons); round buttons are glossy balls; the date pennants have a soft white highlight near their top left; the starbursts sit on a darker copy of themselves 9% of their height lower, with an oval shine; panels have corners of 15; your own balloon and the reactions you added have the highlight alone. A few **twinkles**, four-point stars in ink (lemon and sky; the scheme's mustard and pink on a light scheme), mark the good news only, never over text, and still: two by the Teams title, one on the first card's Going! stamp, two on the event's countdown burst, two on the chat game card's date burst, and one by the event's Going count. **Sprinkles**, rounded candy rods (lemon, pink, sky, mint, tangerine, grape; at 90% on a dark header, on ink rods on a light one), are strewn over every camouflage header (and True Royal's plain ones; never over Black's or Graphite's, #151), the theme editor's preview too, kept off the status bar's clock and icons, the title and its tag, the back button, and the round buttons; the theme editor can turn them off for a scheme that has them (ADMIN-10, **Sprinkles**). **Black** is the default (owner's request 2026-11-10: "make the dark theme the default theme"; the default was called Dark until #85 and Black since, in Noir's look since #151, still stored as `dark`). In list order:

- **Army green** (`army`; olive page, cream lettering, woodland camouflage): an olive page (`#474C2B`) under a dark dot grid, panels a shade lighter (`#575A3A`), a deeper olive tab bar, cream lettering (`#F4EAD0`), ink (`#1A1A18`) outlines and shadows, and Graphite's coral (`#FF7F66`) for tags, and yellow (`#F2C230`) for your balloon and for games, send and alerts, since #121 (owner 2026-11-27: "the app's color scheme with the yellow-coral swap should change as well for black, army green, and graphite"): mustard for tags and your balloon and Graphite's deeper coral (`#F26A50`) for games before, from #117, and red (`#DB442F`) before that. Your balloon kept the yellow (owner 2026-11-27: "make the user's chat messages yellow in the army green theme, light blue in the graphite theme.").
- **Black** (`dark`, in Noir's look since #151, owner's go 2026-12-03: "Replace two themes in the app. Replace Graphite with Nightfall, and then replace Black with Noir.", after he'd looked at the two side by side: "show me Noir next to the Black theme that is currently on the app so I can compare them."; scheme 2 of the fourteen previewed that day): a pure black page (`#000000`) under a faint white dot grid, near-black panels (`#151516`) and a black tab bar, white lettering with gray second lines (`#A1A1A6`), dark gray outlines (`#1E1E20`) on lighter gray shadows (`#2C2C30`) so panels still stand off the page, white (`#F5F5F7`) trim and balloons, and bright accents: games, send and alerts red (`#FF6259`), practices blue (`#62AEFF`), Going green (`#5EDC7F`), Maybe orange (`#FFB347`), and social events purple (`#B692FF`). Its headers are plain, as True Royal's are (the page's black under the page's dots, with the same white lettering), and never have sprinkles: it's one of the two plain dark schemes, and that's fixed with it, so the theme editor has no Sprinkles switch for it and names its own header **Plain** (ADMIN-10). Its four camouflage colors stay for the theme editor's other header backgrounds. It keeps Black's name, place in the list and stored value (the name from 2026-12-04: "Even though we replaced the Black and Graphite themes i didnt want to get rid of the names. Please rename Noir to "Black" and then rename Nightfall to "Graphite""; the app called it Noir from #151 until then), so it's the default, and whoever was on Black, by default, by pick, or through a pick of Scoreboard, sees the new look with nothing rewritten; an app from before #151 still draws the old one for them. Before #151 Black (#85; Dark before it) was a near-black page (`#0D0D0C`) with cream lettering, charcoal panels (`#252522`), coral trim and yellow for games since #121, blue balloons since #127, and a night camouflage.
- **Light** (`light`; sand page, white panels, desert camouflage): a sand page (`#F2EBE0`), white panels and tab bar, black lettering (`#1A1A18`) for every word and outline, and mustard (`#EFBE2B`) for tags and your balloon. On the admin dashboard, numbers are solid ink, and the open-reports number red with an ink outline.
- **Sky Blue** (`sky`; #86, owner's request 2026-11-22: "Sky Blue (with sky blue also being the background color of the boxes)"; since #90, 2026-11-23: "update the sky blue theme to be like the new mockup with the white boxes", the mockups' style 49): a sky-blue page (`#BCD9F5`) under a navy dot grid, white boxes, balloons, buttons, and tab bar (the page's sky blue until #90), set off by navy (`#0B1531`) outlines and hard shadows, navy for every word, mustard (`#F5C731`) trim, and a navy and sky camouflage lettered in white. Games, send and alerts are Graphite's coral (`#F26A50`) since #117; red (`#E2463A`) before. Admin dashboard numbers are solid ink. Sky Blue Pop's picks show as Sky Blue.
- **True Royal** (`candypop`, Candy Pop's; Royal & Gold from #90, "replace the candy pop theme with the Royal and Gold theme", style 45, until #117, owner 2026-11-27: "change the royal and gold theme to royal and yellow - make the gold a little bit more of a candy/lemon yellow color."; Royal & Yellow until #125, owner 2026-11-29: 'rename the Royal and Yellow theme to "True Royal"', a new name only): a royal-blue page (`#17307F`), panels a shade lighter (`#22409E`), a deep navy tab bar, white lettering, cream (`#F4EAD0`) trim and blue (`#4F93B9`) balloons since #127 (the owner's theme editor colors in prod, made the scheme's own; candy lemon yellow, `#FFE240`, both from #117, which the ball chain keeps, and gold, `#F5C431`, before), practices in sky blue (`#6FC0FF`) so they show on the royal, and games, send and alerts in Graphite's coral (`#F26A50`; red, `#E8473A`, before). Its headers have no camouflage (#117: "and on the royal blue, instead of having a camo background on the headers, just use the lighter royal blue with the texture that you have throughout the website like attached."): they're the page's royal blue under the page's dot grid, with the sprinkles over them and the same white lettering, the first scheme whose headers are plain (Black's and Graphite's are too since #151, with no sprinkles). Its four camouflage colors stay for the theme editor's other header backgrounds, where its own is named **Plain** (ADMIN-10). It replaced Candy Pop (#86: a bright blue page under white lettering, white panels under navy), whose picks, like Royal & Gold's and Royal & Yellow's, show as True Royal.
- **Central Wildcats** (`wildcat`; #86: "Central Wildcats (maroon)"): a maroon page (`#5E1224`), panels a shade lighter (`#701C30`), white lettering, black (`#0B0B0B`) ink and tab bar, silver (`#C9CED6`) where the others have mustard (tags, stars, the current tab, your balloon, the ball chain), and a maroon and black camouflage. Colors only: no school's name, logo, or mark.
- **Geaux Tigahs** (`purplegold`; #86: "Geaux Tigahs (purple)"): a purple page (`#461D7C`), panels a shade lighter (`#55278F`), white lettering, a deeper purple tab bar, gold (`#FDD023`) trim, social events in lavender (`#C7A6FF`) so they show on the purple, games, send and alerts in a lavender (`#B08AE0`; red, `#E8473A`, until #127, the owner's theme editor color in prod made the scheme's own), and a purple camouflage. Colors only: no school's name, logo, or mark.
- **Graphite** (`graphite`, in Nightfall's look since #151, the same go, after "show me Nightfall next to the existing Graphite theme so i can compare them."; scheme 1 of the fourteen): a charcoal page (`#23252A`), panels a shade lighter (`#31343A`), a deeper charcoal tab bar (`#191A1E`), near-white lettering (`#F4F5F7`) with gray second lines (`#A9AEB8`), near-black (`#0B0C0E`) outlines and shadows, soft blue (`#7DB5FF`) trim and balloons, games, send and alerts red (`#FF6259`), practices teal (`#4FD1D9`), Going green (`#6FD67A`), Maybe orange (`#FFB454`), and social events purple (`#C98BFF`). Plain headers with no sprinkles, as Black's: the other plain dark scheme. It keeps Graphite's name (2026-12-04, as Black's; the app called it Nightfall until then), place in the list and stored value, so a pick of Graphite, or of Teal Wave before it, shows the new look and is never rewritten; an app from before #151 still draws the old one for them. Before #151 Graphite (#89, owner's request 2026-11-23: "add Slate & Coral theme but call it "Graphite"", the mockups' style 47) was a slate page (`#2B323B`) with coral (`#FF7F66`) trim, light blue balloons, and yellow for games, send and alerts since #121. Its corals stay where they went: the trim's is Army green's trim (#121), and the deeper one (`#F26A50`) is Sky Blue's and True Royal's color for games, send and alerts (#117, owner 2026-11-27: "i like how the graphite theme has coral instead of red. Replace the red with coral on the black, army green, sky blue, and royal blue themes.").
- **Navy Steel** (`navy`, Open Field's Navy's; #89: "Add Navy Steel theme to the app, as well, if it's not already added.", style 39): a deep navy page (`#101D3A`), steel-gray panels (`#2B3850`), white lettering (`#F2F6FF`), crisp white trim and balloons (`#F2F5FA`), games, send and alerts in the site's coral (`#FF7F66`; red, `#E2463A`, until #127, the owner's theme editor color in prod made the scheme's own), and a steel camouflage.
- **Sugar Rush** (`sugarrush`; #98, owner's go 2026-11-23: "also add the Sugar Rush theme as another theme option.", mockup 53): a vanilla page (`#FFF4EA`) under four-color candy dots (pink, sky, lemon, and mint on an 18 px grid), white panels and tab bar, deep grape (`#2B1A4A`) lettering and outlines, bubblegum (`#FF8CC6`) trim and balloons, the candy brights (red `#F2473D`, blue `#35B0FF`, green `#5ED36A`, orange `#FF9A2E`, purple `#B58BFF`), and a cotton-candy camouflage (`#FFC4DD`, `#FF9FCB`, `#A9DCFF`, `#FFE27D`) lettered in grape. A light scheme. Its own touches, fixed with it (the theme editor has no roles for them): a bubblegum (`#FF5FA8`) drop under outlined titles, lemon (`#FFD43A`) starbursts, panels with corners of 20 on a lavender (`#E3D7F7`) lip 7 deep in place of the hard shadow (the message box's 6, the When box's 5), pill buttons whose unpicked white faces sit on the lavender lip, candy stripes (white at 20%, 7 wide every 18, at 135°) on the date pennants and the chat's game header, lemon and sky twinkles in grape ink, and its own sprinkles (red, sky, mint, grape, tangerine, and white) on grape rods.
- **Desert Tan** (`deserttan`; #90: "also add the Desert Tan theme to the app if it's not already in there.", style 38): a sand page (`#E4D6B4`), khaki-cream panels and tab bar (`#F4ECD8`), dark (`#24231B`) lettering and outlines, olive (`#A3A95A`) trim and balloons, and a khaki camouflage lettered in ink. A light scheme, so the status bar's icons are dark; admin dashboard numbers are solid ink.
- **Forest** (`darkarmy`, Open Field's Forest green's; #89: "add the Forest & White theme, but call it "Forest" and make the forest green a tiny bit darker.", style 48, Forest & White's greens about 10% darker): a forest-green page (`#0F2E1F`), panels a shade lighter (`#183E2C`), white lettering, trim and balloons, and a forest camouflage.

Dark, Sky Blue Pop, Scoreboard, Teal Wave, and Tropic Blue, and saved themes, are gone from the pickers; a pick of one reads as the scheme in its place, or the closest of the twelve (SET-2). Teal Wave (`tealwave`; #89: "Also add the Teal Wave theme.", a deep teal page with aqua trim and coral balloons) left in #105 (owner, 2026-11-27: "You can get rid of Teal Wave.") and was drawn as Graphite, the closest then, so since #151 it's drawn in Nightfall's look. Tropic Blue (`tropicblue`; #90: "Add the Tropic Blue theme to the app as well.", style 50: Candy Pop's arrangement in ocean blue, an ocean-blue page (`#0A7EAC`) under white lettering, white panels and balloons under deep-sea navy (`#062033`) lettering, a deep navy tab bar, sunny yellow (`#FFD23F`) trim, and a blue camouflage) left in #106 (owner, the same day: "Remove the tropic blue theme so that there's 12 themes, an even number.") and is drawn as Sky Blue, the closest of the twelve by measured color distance (27 in CIE Lab on average over its colors; Royal & Gold, now True Royal, the next then, 32), which keeps its white panels under navy lettering, its yellow trim, and a blue camouflage; its page goes from ocean blue under white lettering to sky blue under navy. No scheme ships with two letterings now. The theme editor can still give a scheme's panels a lettering of their own (ADMIN-10): its text boxes and menus opened from the page then take the camouflage's ground, where the page's lettering has to read. Open Field's Navy and Forest green came back in #89 as Navy Steel and Forest.

**Who picks.** A team's admins set its default scheme in Admin settings; each person can pick their own for a team or group in Team settings → Color scheme, which wins over the team's default, plus a default on Teams for the top level and every team with neither (SET-2). Someone who has picked no default sees the platform's, which super admins set in Platform settings (ADMIN-7, #142), or Black when it sets none.

**Team colors** don't tint the pages: a team's color is on its badge, in the switcher, and as its dot in Your schedule (TEAM-1, §7.1). The dot is the team's true color, never lightened, 10 px; where it stands out from the card under it by less than 3:1, a 1.5 px ring in the card's muted text outlines it, one rule in every scheme (#36). It's decorative; the name beside it says the team.

- A team still on a retired color (Royal blue or Violet) shows as its replacement (Blue or Purple) everywhere (TEAM-5).

Photos are never dimmed. Every scheme meets **WCAG AA contrast** (4.5:1 for body text). Every key screen has golden images in every scheme, for reviewing changes by eye (they don't fail CI), and accessibility checks, including contrast, in every one.

### 7.5 Components

Build these once in `core/` and reuse them everywhere:

- Team header with switcher, on camouflage (`CampHeader`, `CampAppBar`)
- Navigation bar and rail
- Avatar (photo, or initials on the color the person picked, SET-8, else a consistent one)
- Message tile (others' on the page, mine in a bubble)
- Reactions row and picker
- Poll card
- Event card and event row
- RSVP button group
- Document row (a plain row between hairlines, like the settings rows)
- Member row
- Settings rows (Boot Camp Mix, #85): one square ink panel of rows on a hard shadow, the rows split by 3 px ink lines, each with its icon in ink on a 36 px mustard round badge in an ink outline, a title and muted subtitle, and a chevron; a destructive row's badge is red and its title in the accent text. Section headings over them are in the bubbly letters ("Just for you", "For admins"; stencil capitals until #104), and page titles white bubbly letters in a thick ink outline, turned a little ("Team settings"). A true card (the team's card on the Team tab and in Team settings, a player card) is the same square ink panel.
- Headings: page headings, section headings and card headings in the bubbly letters; small capital labels in the plain face's Black; big titles outlined (`OutlinedText`), and tags in the stencil (`CampTag`), §7.2, §7.3
- Empty state (a 64 px muted icon, one sentence, one coral button, and at most one quiet link under it: the team's empty Schedule's Import a schedule, SCHED-1)
- Load error (#40, #42): every "Couldn't load" says it this one way and offers Try again, the full form for a page or tab and the inline form for a section within one; never a bare sentence. The chat, its search, and Messages keep their own sentences in it. The empty state's look with the error icon, "Couldn't load this. Check your connection and try again." and a coral **Try again**, read once to screen readers; inline, one muted "Couldn't load this." and a quiet **Try again**, for a section within a page; and over a list that keeps what it shows, a slim band in the scheme's warning look, "Couldn't refresh. Try again". Try again starts the list over, with its placeholder rows meanwhile
- Skeleton loaders (no spinners for lists): placeholder rows for lists, and for grids placeholder tiles in the grid's own columns, as Saved plays and Team photos load (#25)
- Snackbar
- Confirm dialog (destructive actions in red, with the verb on the button: "Delete message")
- Bottom sheet on phones, dialog or popover on wide screens. A tall sheet stops below the header of the screen it opens from, so the header and its back stay in view under the sheet's shade, even for one over the whole app, tabs included, like a person's card (#154, owner: "Its cool that the user profile card can be swiped down but i dont like how it hides the header board that makes it more obvious how to back out"); a tap there closes it, as a swipe down does. Never under half the window.

Sheets, dialogs, menus, snack bars, inputs, buttons, chips, and switches take their look from the app theme, so every screen the Boot Camp Mix mockups don't draw (Docs, Team, profile, sign-in, dialogs, sheets) follows the same rules on today's layout and wording; dialogs and sheets are panels.

### 7.6 Accessibility

- Screen-reader labels on every icon button and image. Photos read as "Photo from Alex".
- The banners above every screen, the email verification banner (AUTH-3) and the super admins' announcement (ADMIN-7), are read before the page, with their buttons, and announced when they appear. They sit above the navigator, so the pages are one screen-reader node of their own; without it, each page's modal barrier hid them (#33).
- Logical focus order, a visible focus ring, and full keyboard navigation on web.
- Touch targets at least 48 × 48.
- Outlined lettering (page titles, the event's title and counts, the team's name; Boot Camp Mix, #85) reads by its thick ink outline on a light page and by its fill on a dark one: in every scheme one or the other stands at least 3:1 from the page, the panels, and the camouflage (#86).
- Color is never the only signal: RSVP states also use icons and words.
- Text contrast meets WCAG AA in all twelve color schemes (§7.4), checked by the accessibility tests.
- Test with VoiceOver and TalkBack: in phone browsers before Phase 1, and in the native apps before Phases 4 and 5.

### 7.7 Writing

- Plain, friendly, and short, in sentence case.
- Buttons are verbs: "Join team", "Send invites".
- Error messages say what happened and what to do next.
- All text lives in ARB files (English at launch), so other languages can be added later.

---

## 8. Non-functional and engineering requirements

### 8.1 Quality targets

| Area | Requirement |
|---|---|
| **Speed** | Signed-in launch to content in **< 2 s** on a mid-range phone. Web first load **< 4 s** on broadband; repeat visits **< 2 s**. A cached chat opens in **< 0.5 s**. Scrolling stays at 60 fps with photos. Messages reach open devices in **~1 s**; push notifications in **≤ 5 s** typically. |
| **Reliability** | Nothing is lost on flaky connections (offline queue). Server functions are safe to retry. Point-in-time recovery, daily backups, and encrypted team backups outside Google (ADMIN-11), none kept longer than 7 days (ARCH §6.12). |
| **Security** | Deny-by-default rules, tested for every collection and role. App Check enforced (from Phase 2). Secrets in Secret Manager. HTTPS only. No message content or personal data in logs or analytics. |
| **Team isolation** | A member of one team can **never** read or change another team's data. Covered by automated rules tests. |
| **Scale** | Meets the ARCH §2 targets without design changes. |
| **Cost** | Stays within the ARCH §10.1 model, with budget alerts. Every query follows the cost rules (ENG-5). |
| **Accessibility** | §7.6 |
| **Supported versions** | iOS 15+, Android 8.0+, latest two versions of Chrome, Edge, Firefox, and Safari |
| **Maintainability** | Lints and formatting enforced; tests run in CI; ≥ 80% coverage of the domain and data layers. The engineering rules below are enforced in CI and code review. |

### 8.2 Engineering rules (ENG)

These are requirements on how BattlePlan is built. Pull requests that break them don't merge.

- **ENG-1 · Firebase only in the data layer.**
  - Firebase calls (Firestore, Auth, Storage, Functions, Messaging) live only in each feature's repository implementations and in app bootstrap.
  - Screens, widgets, and controllers never import Firebase. A CI check fails the build if they do (ARCH §5.2).
- **ENG-2 · Clear layers, no spaghetti.**
  - Every feature has the same layers: presentation → application → domain ← data.
  - Each Firestore collection has exactly one owning repository. Other features go through it.
  - Features use each other only through domain models and interfaces.
  - There's one way to do each thing (routing, state, errors, logging, links). A second way needs a decision-log entry (ARCH §5.2).
- **ENG-3 · SQL-shaped data model.**
  - Top-level Firestore collections only, one per future SQL table; no subcollections.
  - Relationships are explicit ID fields. One-per-pair records use composite IDs, such as `rsvps/{eventId}_{participantId}`.
  - Only small, bounded lists owned by a document are embedded in it (ARCH §6.2, §12).
- **ENG-4 · Predictable server logic.**
  - Thin entry points call domain services, and each service owns its collections.
  - Callables do their own follow-up work. Triggers only react to direct client writes, and every trigger is listed in the trigger map.
  - All push notifications and notification-center items go through one pipeline (ARCH §6.4, §6.5).
- **ENG-5 · Firestore cost rules.** Every query follows the cost-efficiency rules and stays within its screen's read budget (ARCH §10.2):
  - every query has a limit;
  - pages use cursors;
  - listeners only for what's on screen;
  - no per-row lookups;
  - counts are capped;
  - TTL cleanup and index exemptions.
- **ENG-6 · Standard links only.**
  - Invites, QR codes, and email links are HTTPS URLs on BattlePlan's domain, opened by iOS Universal Links and Android App Links, with the web app as the fallback.
  - **No Firebase Dynamic Links** (shut down August 25, 2025).
  - Firebase Hosting serves the domain and the Apple and Android verification files (ARCH §6.6).
- **ENG-7 · Tests with every rule and server change.**
  - Security-rule changes ship with rules tests, including cross-team isolation and one RSVP per event and player.
  - Functions changes ship with tests, including every trigger's early-exit conditions (ARCH §9).
- **ENG-8 · One source for shared constants.** Enums, limits, and collection names are defined once in `shared/constants.json` and generated for Dart and TypeScript (ARCH §4).
- **ENG-9 · Decisions are written down.** New libraries or patterns get a decision-log entry (ARCH §14), and data-model changes update ARCH §6.2 in the same PR.

---

## 9. Delivery plan

Milestones M0 to M8 each ended with their features working on **iOS, Android, and web**, and with rules tests updated. Go-live then happens in six phases, web first (below). The task-level order is in [ROADMAP.md](ROADMAP.md).

### M0 · Foundation

- [ ] Create the Firebase projects on the free plan (done 2026-10-10: dev `battleplan-dev-ecce4`, prod `battleplan-prod`) and build against the Emulator Suite. Paid plans and purchases wait until a phase needs them ([TODO.md](../TODO.md)): dev moves to Blaze when we first deploy Functions or Storage, and prod gets Blaze and its database, in its permanent region (ARCH §6.10), in Phase 1.
- [x] `flutter create` with the org ID; dev and prod flavors. `flutterfire configure` for each waits on `firebase login`.
- [x] Repo layout, lints, CI, and VS Code launch configs.
- [x] Emulator Suite with seed data: several teams, with some people on more than one.
- [x] Design tokens, light and dark themes, core components.
- [x] The three-tab shell with placeholder screens, and go_router with its guards.
- [x] Remote Config minimum-version check, Crashlytics, Analytics, web error reporting (wired; live once the cloud config exists).
- [x] The import-boundary check in CI (ENG-1), Firestore index exemptions, and TTL policies (ARCH §6.2).
- [ ] **Spikes**, each with a short written result ([docs/spikes/M0.md](spikes/M0.md); 4 and 5 done):
  1. The sign-in matrix: provider × platform × new / existing / admin-added account.
  2. Universal Links, App Links, and email-link sign-in (`linkDomain`) on our Hosting domain, with no Dynamic Links.
  3. Web push on Chrome, macOS Safari, and an iPhone home-screen web app.
  4. A WASM web build with our plugins.
  5. Security rules on the flat collections: membership checks from a query's `groupId` filter, one RSVP per event and player, and the message rate limit.

  Apple sign-in and iOS Universal Links need the paid Apple Developer membership. Apple sign-in joins the matrix in Phase 3, and Universal Links in Phase 4.

**Done when:** the empty app, with tabs and a theme switch, runs on iOS (Simulator or your iPhone), an Android phone, and Chrome, and every PR gets a web preview link.

### M1 · Accounts

- [ ] All four sign-in options, email verification, and password reset.
- [ ] First-run setup with the 18+ confirmation and Terms; `ensureUserProfile`.
- [ ] Account linking (AUTH-7, AUTH-8), account deletion, disabled accounts.
- [ ] The super-admin bootstrap script.
- [ ] Rules and tests for `users`.

**Done when:** the M0 sign-in matrix passes on all three platforms. Apple sign-in is verified in Phase 3, once the Apple Developer membership is active.

### M2 · Teams and invites

- [ ] Create team, team switcher, welcome screen.
- [ ] Roster screen, roles, team settings; transfer, leave, archive, delete.
- [ ] Add by email, with account creation and setup emails. Set up the email provider and sending domain.
- [ ] Invite link, QR, and code; email invites; the `/join` page; `getInvitePreview` and `redeemInvite`; Universal Links and App Links.
- [ ] Players on every team: pasted rosters, claims (as the player or a guardian), member-added players with admin approval, who's-who labels (PLAYER-1 to PLAYER-5, PLAYER-8).
- [ ] Storage quota accounting.
- [ ] Rules and tests, including **cross-team isolation**.

**Done when:** a new coach can create a team and get three people in by link, QR, and email; a person on two teams can switch between them; and a pasted roster links each player or parent to the right player.

### M3 · Chat

- [x] Message list with paging, composer, photos and viewer, reactions.
- [x] Replies, delete (through a Function), unread counts, system messages, links.
- [x] Report, block, offline states.

**Done when:** the CHAT acceptance criteria pass.

### Free for everyone and team storage · after M4

- [x] Remove the paid tier; its features are free for everyone (edit messages, 16 reactions, chat look).
- [x] 200 MB per team (500 MB until 2026-10-15) and 10 MB files; the 90% warning; full blocks uploads, attachments, and new events (STORE-1 to STORE-4).
- [x] Media for admins and the unannounced super-admin limit (STORE-5, STORE-6).

**Done when:** the STORE acceptance criteria pass.

### M4 · Notifications

- [x] Device registration and the fan-out Function.
- [x] Per-team level and mute; global switches.
- [x] Tap-to-open and in-app banners.
- [x] The notification center (NOTIF-11), on the same server pipeline as push.
- [x] Web push and the iOS Safari tip.

From here on, each feature ships with its own notifications.

### M5 · Polls

- [ ] POLL-1 to POLL-5.

### M6 · Schedule

- [ ] Events with types and game fields.
- [ ] RSVPs, including Maybe and admins answering for members; per-player RSVPs, and notifications to players and guardians (PLAYER-6, PLAYER-7, PLAYER-9).
- [ ] Upcoming, Past, and Calendar views; Your schedule.
- [ ] Repeating events (daily and weekly, skip dates, this-and-following edits, cancel, and delete) and Duplicate.
- [ ] Reminders; event cards in chat.
- [ ] Add to calendar; time zones.

**Done when:** the SCHED and PLAYER acceptance criteria pass.

### M7 · Documents

- [ ] DOC-1 to DOC-6, including the storage-full message.

### M8 · God admin panel

- [ ] ADMIN-1 to ADMIN-8.

### Go-live phases

Decided 2026-10-12, at the owner's request (ARCH D60). The first go-live is the website and the web app only. Each phase finishes before the next starts.

### Phase 1 · Website and web app

- [ ] The website at `getbattleplan.app` and the web app at `/app` (§4.3) on the prod project, working well in desktop and phone browsers (§4.2).
- [ ] Accessibility, performance (§8), and golden-test passes, and a web proof pass of every MVP flow.
- [ ] Prod on Blaze with budget alerts, and two weeks of measured bills that match the cost model (ARCH §10.1).
- [ ] Signup and account emails sent by Firebase Auth from `noreply@getbattleplan.app`; setup links, invites, and notices by Resend; `support@` and `privacy@` received through Cloudflare Email Routing (ARCH §6.7).
- [ ] The legal and support pages (LEGAL-1 to LEGAL-3).
- [x] Continue with Apple hidden (AUTH-1), and no store badges yet.
- [ ] Beta with our team on the web; move our team over (below); then the production deploy and open sign-up on the web.

**Done when:** our team runs on the web app on prod in desktop and phone browsers, signup emails arrive from our domain, and the bills match the cost model.

### Phase 2 · GDPR and EU, backup and restore, security hardening

- [ ] GDPR and EU readiness (LEGAL-7).
- [ ] Backup and restore (ARCH §6.12): team backups and restores built (ADMIN-11, #162); the bucket set up in dev and prod, and a restore drill from it.
- [ ] App Check enforced on the web; a security review; security headers; prod locked down; DMARC enforced.

### Phase 3 · Sign in with Apple

- [ ] The Apple Developer Program (individual, Q13); Sign in with Apple on the web; Continue with Apple shown again; Apple's private email relay set up.

### Phase 4 · iPhone and iPad on the App Store

- [ ] iOS push, Universal Links, iPad layouts, a TestFlight beta, the App Store listing and privacy labels (LEGAL-4), and an App Review demo account; then submit.

**Done when:** the app is on the App Store. The parity rule (§4.2) covers iOS and the web from here on.

### Phase 5 · Android on Google Play

- [x] The Play Console (a personal account, Q13), the 14-day closed test with 12+ testers, App Links on prod, and the Data safety form (LEGAL-4); then submit. *On Google Play since 2026-11-28 (1.4.6, build 581), and the website and the web app's join page link to its listing since #126; Play Console's check of App Links is ROADMAP task 212.*

**Done when:** the app is on Google Play. The parity rule covers all three platforms from here on.

### Phase 6 · Facebook sign-in and SSO

- [ ] Continue with Facebook (Q16), Meta App Review, the data-deletion URL (LEGAL-5), and single sign-on for the providers teams ask for.

### Moving our team over (Phase 1)

1. Create our team and paste in the roster (TEAM-7, or players with their own or their parents' emails, PLAYER-1).
2. Recreate upcoming events, using repeating events for practices.
3. Post the invite link in the old GroupMe and show the QR code at practice.
4. Run both apps for about two weeks, then announce the switch.
5. Bring the chat, files, and events over from GroupMe; the schedule, players, and files from TeamSnap; and the schedule from TeamReach, GameChanger, or Google Calendar, with **Import** (IMPORT-7 to IMPORT-11).

### v1.1 backlog, in priority order

The web parts are built before the Phase 1 go-live (ROADMAP). Native-only parts, such as app icon badges, come with Phases 4 and 5.


1. @mentions, pins, announcements (CHAT-14, CHAT-15). Built (task 135).
2. Roster details and contact sharing (TEAM-10); answering for several players, each on their own row, and RSVP history (PLAYER-11). Built (tasks 136 and 137).
3. Calendar subscription (SCHED-11)
4. RSVP nudges and guest counts (SCHED-12)
5. Team-specific link previews for invites (ARCH §6.6). Built (task 140).
6. Folders and the chat photo gallery (DOC-7). The gallery is built (task 141); folders aren't.
7. Announcement-only mode (TEAM-12), polls list (POLL-6)
8. App icon badges, hidden notification text (NOTIF-12), files in chat (CHAT-16)
9. Persistent team list on very wide screens (§5.5)
10. Attendance history and CSV exports of RSVPs and the roster for admins
11. A branded invite page with the team's logo and color (`/join`)

**Built 2026-10-29:** groups beside teams (TEAM-14). **Built 2026-11-02:** search in the chat (CHAT-20), and starting a new season from a team (TEAM-16).

---

## 10. Launch checklist

When to buy or set up each item is in [TODO.md](../TODO.md). Purchases happen just in time, not up front. Items are grouped by the go-live phase that needs them (§9).

**Phase 1 · Website and web app**

- [x] A domain name: `getbattleplan.app` (Q8).
- [x] An email provider account: Resend (Q10).
- [ ] Prod on Blaze, with budget alerts, point-in-time recovery, and daily backups on.
- [ ] `getbattleplan.app` connected to prod's Hosting, with DNS-only records.
- [ ] Firebase Auth email templates branded and sent from `noreply@getbattleplan.app`; SPF, DKIM, and a DMARC record for the domain.
- [ ] Web push VAPID key on prod; the reCAPTCHA Enterprise key registered for App Check, in monitor mode.
- [ ] Rules and indexes deployed; Remote Config minimum version set; first super admin bootstrapped.
- [ ] Privacy Policy, Terms of Use, `/delete-account` page, support email.

**Phase 2 · GDPR, backups, security**

- [ ] The Privacy Policy's EU sections, Download my data, and the providers' data processing terms (LEGAL-7).
- [ ] Team backups set up in dev and prod (`tools/setup_backups.sh`, ADMIN-11) and a restore drill that worked (ARCH §6.12).
- [ ] App Check enforced on the web; DMARC at `p=reject`.

**Phase 3 · Sign in with Apple**

- [ ] Apple Developer Program, $99/year, as an individual (Q13). The App Store shows your legal name as the seller; no D-U-N-S number or company website is needed.
- [ ] Sign in with Apple capability, and a Services ID for the web and Android.
- [ ] The sending domains registered with Apple's private email relay.

**Phase 4 · App Store**

- [ ] APNs key uploaded to Firebase.
- [ ] `apple-app-site-association` served from Hosting, and the Associated Domains entitlement.
- [ ] App icons, splash screens, and screenshots for each required iPhone and iPad size.
- [ ] Description, keywords, support URL, privacy URL.
- [ ] Age-rating questionnaire (chat and user-generated content).
- [ ] App Review notes: a demo account with a seeded team, and an explanation that teams are invite-only.
- [ ] Privacy labels (LEGAL-4).
- [ ] EU trader status declared in App Store Connect.

**Phase 5 · Google Play**

- [ ] Google Play Console, $25 once, as a personal account (Q13). Google Play shows your legal name, and production access needs a 14-day closed test with 12+ testers.
- [ ] Android SHA-1 and SHA-256 fingerprints (debug, upload, and Play App Signing) in Firebase, for Google sign-in and App Links.
- [ ] `assetlinks.json` with the prod fingerprints, and Android intent filters with `autoVerify`.
- [ ] Screenshots, description, content rating, the Data safety form (LEGAL-4), and EU trader status in the Play Console.

**Phase 6 · Facebook sign-in and SSO**

- [ ] A Meta developer app through Meta App Review, with the data-deletion URL (LEGAL-5).

---

## 11. Out of scope for v1

Not in v1; some may come later:

- Sub-chats or channels within a team
- Organizations and leagues
- A public team directory
- Searching all chats at once, or for part of a word (searching one chat by its words is CHAT-20)
- Link previews in chat, GIFs, video, voice notes
- Voice and video calls
- SMS
- Email digests (reminders by email for people who can't get notifications are SCHED-14)
- Typing indicators and read receipts
- Attendance tracking, stats, and scores
- Taking payments in the app (DUES tracks who paid, in full or in part, and shows how to pay the team; the money moves person to person, outside BattlePlan)
- Volunteer and snack sign-ups beyond assignments (SCHED-15 has one person a task, chosen in the app)
- Carpools
- Importing chat from TeamSnap, which doesn't export it. GroupMe, TeamSnap, TeamReach, GameChanger, and Google Calendar imports are built (§6.15; ROADMAP tasks 241, 249, 250, 252, 254).
- Languages other than English
- Native desktop apps (the web app covers desktop)
- Widgets and watch apps
- Cloud SQL (ARCH §12)

---

## 12. Open questions

Each question has a default. The build follows the default until someone decides otherwise.

| # | Question | Default until decided |
|---|---|---|
| Q1 | ~~Should the app say "Team" or "Group"?~~ **Decided 2026-10-11:** "Team". | — |
| Q2 | ~~Will youth players use BattlePlan?~~ **Decided:** no. Accounts are for adults (18+), and parents and guardians answer for youth players (§6.3). **2026-10-12:** adult players can be members and claim their own player ("I am this player"). | — |
| Q3 | ~~Who can create teams?~~ **Decided 2026-10-11:** anyone with a verified email; super admins can turn it off. | — |
| Q4 | ~~How will the platform be paid for once there are hundreds of teams?~~ **Decided 2026-10-12:** everything is free with no ads for now; ads may come once adoption justifies them (ROADMAP "Ads, later"). Each team has a storage limit, 200 MB since 2026-10-15 (500 MB before), that a super admin can change for every team or give one team its own (§6.14). A paid plan was planned on 2026-10-11 and dropped. | — |
| Q5 | ~~Are direct messages needed at launch?~~ **Decided 2026-10-12 (the recommended default):** later, not at launch. **2026-10-16 (the owner's request):** built (CHAT-19). | — |
| Q6 | ~~Reactions: one per person per message, or several?~~ **Decided 2026-10-12 (the recommended default):** one. | — |
| Q7 | ~~On wide screens, bottom tabs or a side rail?~~ **Decided 2026-10-12 (the recommended default):** a side rail at 840 px and wider. | — |
| Q8 | ~~What domain name for invite links and email?~~ **Decided:** `getbattleplan.app`, registered at Cloudflare ($8.20 the first year, then $14.20/year). battleplan.com, .app, and .io are taken. App ID `app.getbattleplan` (`.dev` for dev builds). | — |
| Q9 | ~~Logo and primary color?~~ **Decided 2026-10-12:** blue `#2F5BEA`; **2026-10-14:** the flag-and-B mark (§7.1). | — |
| Q10 | ~~Which email provider?~~ **Decided 2026-10-12:** Resend, for the emails Functions send. Firebase Auth sends signup and account emails itself, for free (ARCH §6.7, D61). | — |
| Q11 | ~~Where are most teams located?~~ **Decided 2026-10-12:** the US, so prod's database is in `us-central1` (permanent). | — |
| Q12 | ~~Can members create events by default?~~ **Decided 2026-10-12:** only admins create events by default; each team can let members create them in Team settings (TEAM-5). | — |
| Q13 | ~~Apple developer account as an individual or an organization?~~ **Decided:** individual, for now. The LLC is no longer registered, so the apps are published under your own name in both stores. Both stores can upgrade the account to an organization in place later (it needs the LLC's D-U-N-S number) and keep the apps. | — |
| Q14 | ~~On youth teams, should coaches and staff also RSVP for themselves?~~ **Decided 2026-10-11:** yes. Team admins RSVP for themselves and are counted apart from players (PLAYER-6). **2026-10-12:** on every team, admins and members not linked to a player answer for themselves, counted apart as "others". A member who is a player answers on their player's row instead, admins included. **2026-11-06:** on a team, only players have RSVPs (PLAYER-6, task 347). | — |
| Q15 | ~~When a parent picks an existing player, must an admin approve the link?~~ **Decided 2026-10-11:** yes (PLAYER-3). **2026-10-12:** this covers every claim, as the player or a guardian; an admin's own claim is approved at once. | — |
| Q16 | ~~Is Facebook sign-in needed at launch?~~ **Decided 2026-10-11:** not for now. Launch with Google, Apple, and email. **2026-10-12:** Facebook sign-in was removed from the plan. **Later on 2026-10-12:** it returns as go-live Phase 6, with single sign-on (§9, ARCH D60). | — |
| Q17 | ~~Should there be separate adult and youth team types?~~ **Decided 2026-10-12 (the owner's request):** no. There's one team type. Every team has players; any member can claim a player as "I am this player" or as a parent or guardian, and any member can add a player. Team admins approve or decline claims and members' new players (§6.3). | — |
| Q18 | ~~Should we store player details such as date of birth?~~ **Decided 2026-10-12 (the owner's request):** yes, as optional details seen only by the team's admins and the player's linked people, with consent for medical notes (PLAYER-12, ARCH D63). **2026-10-20 (the owner's request):** medical notes and their consent stamp were removed, so no health data is stored. Date of birth, emergency contacts, and notes stay. | — |
