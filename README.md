# BattlePlan

Team chat and scheduling for sports teams, free for every team and with no ads. BattlePlan does in one app what GroupMe (chat) and TeamReach (schedules and RSVPs) do separately. It's [on the App Store](https://apps.apple.com/app/id6823884728) for iPhone and iPad and [on Google Play](https://play.google.com/store/apps/details?id=app.getbattleplan) for Android, and runs in any modern browser.

- **Teams, Messages and Profile**, the three tabs at the bottom: every team you're on in one list, with **Your schedule** under them (what's next across every team and group, answered right there, and the whole of it one tap away); each team with a back arrow home, a bell for that team's notifications (the one on Teams has every team's, and the back arrow shows a dot when another team has some unread), a Team tab for its roster, invites, and dues, and a gear for Team settings: the color scheme you see it in, its notifications and calendar link, and Admin settings for its admins; your default color scheme on Teams; your icon (a photo, or your initials on a color you pick), name, a time zone that stays put when you travel, your notification settings and default color scheme, and settings on Profile.
- **Team chat:** photos, reactions, replies, @mentions, pinned messages, announcements, and search by the words in a message; admins see who's seen an announcement or a pinned message, and can remind the people who haven't, once; event reminders posted in the chat tuck themselves away a day after the event (a team can turn that off), and admins can hide any message from members and bring it back.
- **Private messages:** one-to-one conversations with anyone you share a team with, from the Messages tab, a team's header, or their profile.
- **Profiles:** tap someone's photo to see the teams you share with them, and whether they coach.
- **Schedule and RSVPs:** games, scrimmages, practices, and events with opponents, places, and reminders; Going, Maybe, or Not going in one tap, or from an email a coach sends to whoever hasn't answered; a notification to the coaches when a player can't go close to an event; assignments like snacks, drinks, and scorekeeper that families volunteer for; and a private calendar link that keeps Google, Apple, or Outlook Calendar in sync.
- **Dues:** admins track who owes and who's paid for uniforms, team fees, and the like, in full or a part at a time, see who owes what by due and by person, and share how to pay with Venmo, Cash App, or Apple Cash; the money goes person to person, never through BattlePlan, and only admins, and the Dues Admins the owner adds, see what anyone else owes. On for every team until its admins turn it off in Admin settings. Super admins can change the dues tags' words, colors, and days for everyone in the Super Admin Panel.
- **Ledger:** the team's own money in and out, such as tournament fees, uniforms, and sponsorships, with receipt photos or PDFs, a balance, and a spreadsheet export, seen only by the team's owner and the treasurers the owner adds (Read, or Read and write), with what's unpaid across every due as one figure; a dues payment can go in the ledger as it's recorded. Off until a team's admins turn it on in Admin settings; turning Dues or the ledger off hides it and keeps everything in it.
- **Polls** (ranked choice too, scored by points), **Documents**, and **Photos** (every photo shared in the chat) for each team.
- **Plays:** directly below Documents in the main navigation, the coach's whiteboard (for a team's admins and the play makers they pick), made for an iPad and good with a mouse, with real baseball, basketball, soccer, and football fields and a volleyball court: drag players and the ball to show how a play unfolds, draw routes, play the steps back, and save the plays worth keeping for the team, then post one to the chat, save or share it as an animated GIF, or share it with another team's coach, who adds a copy to their own plays.
- **Players and parents:** on a team, RSVPs are for players: adult players answer for themselves, and parents and guardians answer for their kids, who don't need accounts. A team can have its coaches RSVP too, counted apart from the players.
- **Groups:** besides teams, plain groups for anything else, as simple as they can be: the same chat, schedule, RSVPs, and documents, but no players or Plays, and everyone answers for themselves. A group's owner can make it a team later.
- **New seasons:** a team's owner starts the next season as a new team, bringing the players, parents, coaches, and anyone else they choose, who are on it at once with nothing to accept; the old season is archived with its chat, photos, and schedule.
- **Sign-in:** Continue with Google or Apple; an email and password, or an emailed link, for whoever needs one.
- **Color schemes:** one look, Boot Camp Mix (rounded, friendly lettering with stencil only on tags and stamps, ink outlines, glossy candy buttons, tags and dog tags on their lips, camouflage headers with candy sprinkles), in twelve schemes: Black (the default), Army green, Light, Sky Blue, True Royal, Central Wildcats, Geaux Tigahs, Graphite, Navy Steel, Forest, Desert Tan, and Sugar Rush. A team's admins set its default, or System default, and can reset everyone to it; each person can pick their own for a team or group, and a default for the rest. Picks of the older schemes show in the closest of the twelve. Super admins can change any scheme's colors and header background (camouflage, digital, topo map, playbook, hazard stripes, or halftone) in the Super Admin Panel's theme editor. They can also turn a special edition theme on for a team for a while (the first is Ugliest Sweater Green, a knitted sweater under a string of lights): everyone on the team sees it until they pick another, and turning it off puts everything back as it was.
- **Super Admin Panel:** for whoever runs BattlePlan: every team and person, searchable and sortable, with tags to sort and filter them by; checkboxes to archive, restore, tag, or delete many teams at once; and Archive, which hides a team from everyone on it, as if it were deleted, until it's restored.
- **Team backups:** every team is backed up each night, encrypted, to an Amazon S3 or Wasabi bucket and kept a week; from the Super Admin Panel a super admin can put a team back as it was (nobody rejoins), restore it as a new team, or bring it over from another environment.
- **Import:** bring a team over from GroupMe (messages, photos, files, and events) or TeamSnap (schedule, players, and files), and schedules from TeamReach, GameChanger, or Google Calendar.

## Sites

| | Website | Web app |
|---|---|---|
| **Production** | [getbattleplan.app](https://getbattleplan.app) | [getbattleplan.app/app](https://getbattleplan.app/app) |
| **Dev** | [battleplan-dev-ecce4.web.app](https://battleplan-dev-ecce4.web.app) | [battleplan-dev-ecce4.web.app/app](https://battleplan-dev-ecce4.web.app/app) |

Every push to `main` deploys what it changed to dev once CI passes, server functions included, so dev always matches `main`; **Release to dev** in GitHub Actions deploys everything by hand, for any branch. Production changes only when someone runs **Release to prod**. **Release iOS** uploads the iPhone and iPad app to TestFlight. **Release Android** uploads the Android app to a Google Play testing track, or to production as a draft.

## Built with

Flutter (web, iOS, and Android from one codebase) and Firebase: Authentication, Firestore, Cloud Functions in TypeScript, Storage, and Hosting, with team backups in an S3-compatible bucket. The website in `website/` is plain HTML and CSS with one small script (tap a color scheme on the landing page and the whole site takes it for a day), in the app's Boot Camp Mix look, Army green unless you pick another (Camo HQ). The app bundles its fonts, Lilita One, Lato and Big Shoulders Stencil, and the website serves the same ones itself, as the web app serves its fonts for emoji and other scripts: never from Google Fonts.

## Docs

- [SPEC.md](docs/SPEC.md): what the app does, feature by feature.
- [ARCHITECTURE.md](docs/ARCHITECTURE.md): how it's built.
- [ROADMAP.md](docs/ROADMAP.md): what's done and what's next.
- [DEVELOPMENT.md](docs/DEVELOPMENT.md): running it locally with the Firebase emulators, testing, and releasing.
- [STORE-CHECKLIST.md](docs/STORE-CHECKLIST.md): what has to be done before the App Store and Google Play will approve the apps.
- [STORE-LISTING.md](docs/STORE-LISTING.md): the App Store listing, age rating answers, and App Review notes, ready to paste in.
- [STORE-LISTING-PLAY.md](docs/STORE-LISTING-PLAY.md): the Google Play listing, App content answers, and release notes, ready to paste in.
