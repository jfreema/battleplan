# Security-rules test coverage

The roadmap task 104 review of `firestore.rules` and `storage.rules` against the rules tests in `functions/test/rules/` (run with `npm --prefix functions run emulators:test`). ARCH §9 asks for every collection and role to be tested. The Functions tests in `functions/test/emulator/` run as the Admin SDK, which skips rules, so they don't count here. There's no `test/emulator` in the Flutter app.

Reviewed 2026-10-12, and updated the same day for one team type (pending players, `self` links, and super admins' RSVPs and events) and for player details (`playerDetails`); updated 2026-10-13 for mentions, announcements, and pins (CHAT-14, CHAT-15) and contact sharing (TEAM-10), and for super admins on a team they've joined (§3: @everyone, announcements, polls, and documents whatever the team's switches). Updated 2026-11-06 for color schemes and icon colors (SET-2, SET-8), and for dues (DUES-1..DUES-4: `dues`, `dueCharges`, `duesPayments`); 2026-11-07 for partial payments on `dueCharges` (DUES-2); 2026-11-08 for a team's default color scheme (SET-2); 2026-12-08 for super admins reading who voted on anonymous polls (#177, POLL-3), and for ranked choice polls (#178, POLL-8); 2026-12-09 for an event edit saved with Notify team unchecked (#179, SCHED-6: `quietChangeAt` only as the edit's own time, never on create, in S); and 2026-12-10 for the team ledger (#182, LEDGER-1..LEDGER-6: `ledgerEntries`, `ledgerAccess`, `ledgerSummaries`, and receipts in Storage, in Ld), and for Dues Admins (DUES-6: `duesAdmins`, and their reads and writes of `dues`, `dueCharges` and `duesPayments`, in Du); and 2026-12-11 for scrimmages (#183, SCHED-3: `scrimmage` among the event types, with a game's opponent, home or away and arrival time and their limits, in S), and for an event's website (#185, SCHED-3: `website` left out or null, or an http or https link of up to 500 characters to a host with a dot in ASCII, by the vectors the app and the server also pass; changed or taken off by an edit; in S); and 2026-12-12 for hidden messages and Hide past event reminders (#190, CHAT-22: `hidden`, `hiddenAt`, `hiddenBy` and `hideAt` refused on create and update for everyone, admins too, and `hidePastReminders` true or false from admins, in F); and 2026-12-18 for Can't go alerts (#197, TEAM-5 and NOTIF-4: `notGoingAlertHours` one of 12, 24, 48 or 0 from admins, in F, and the `playerNotGoing` switch among `notificationPrefs`, which U's every-switch test covers from constants.json); and 2026-12-19 for the one reminder to who hasn't seen an announcement or a pinned message (#50, CHAT-23: `seenReminderAt` and `seenReminderBy` refused on create and update for everyone, admins and the author too, in F); and 2026-12-19 for emails that failed (#39, ADMIN-14: `emailFailures` read by super admins only, by get or a bounded list, and written by nobody, in A, with its place in C's every-collection sweep; `ops/emailFailureAlerts` refused to everyone, in C); and 2026-12-19 for notes on answers (#198, SCHED-5: `rsvpNotes` read only by the team's admins and coaches, the participant, the player's guardians and super admins, a parent's list naming their participants, written as an answer is with a note of 1 to 60, in S, with A's team sweep and C's every-collection sweep; and `rsvps.note` refused unless '', unchanged, or the note already in `rsvpNotes`, so older apps' answers still save, in S); updated 2026-12-20 for a team archived from the Super Admin Panel (#203, ADMIN-17: `groups.hiddenAt` closes the team to its members in Firestore's `isMember` and Storage's `closed(g)`, as `suspendedAt` does, in C's suspended-team tests run for both, F and A; the members' `teamHidden` mark and `hiddenAt` written by nobody but the server, in F) and for tags (ADMIN-18: `teamTags` and `userTags` read and written by nobody, super admins included, in C, with their place in C's every-collection sweep); updated 2026-12-19 for Coaches RSVP too (#199: `groups.coachesRsvp` and `coachesRsvpSince`, in F; a member's own answer on a team taken only from a coach while the team has it on, or from an admin for that coach, and refused from every other adult, which is task 349, in F and S, with St's full-team answer given by a coach; a hidden answer and its note neither changed nor deleted, and a coach's own note, in S); updated 2026-12-24 for the coaches' plans (#216: `eventPlans`, in Ep, with a plan refused to another team whose event was made under its ID, and its place in A's super admin reads and C's every-collection sweep) and for read-only members (#218, TEAM-18: `groupMembers.readOnly`, in R, with `leftReadOnly` in C's every-collection sweep, and ten photos in a private message in Dm); updated 2026-12-25 for who edited an event (#222, SCHED-6: `editedBy` and `editedAt` only as the signed-in person and the edit's own time, never on create, in S) and for a person reading their own unread notifications about one thing (#222, NOTIF-11, in N), and for events added one after another (#224, SCHED-3: `addedWith` and `moreComing` in shape, only together, `addedWith` never changed and `moreComing` only made false, in S; `heldNotices`, Functions only, in C), and for an event or a series that isn't there and sample events with a `schemaVersion` (#236, in S). Update this page whenever a rule or a rules test changes.

**Legend:** ✓ tested and allowed · ✗ tested and refused · ✓\* / ✗\* added in this review (`coverage.test.ts`) · `=` the rule can't tell this role from the column to its left, so that test covers it · `·` doesn't apply · **gap** not tested.

**Roles:** *Signed out* has no auth. *Other team* is an admin or member of another team. *Member* is on the team. *Guardian* is a member linked to the player, as a parent or guardian or as the player themselves (`self`); the rules treat both relations alike (`isGuardian`). A *proposer* is the member who added a pending player. A *read-only member* (TEAM-18) is a member whose admins turned `readOnly` on; there's no column for them, since the answer is the same in every row (see Read-only members, below). *Admin* has the team's `admin` role. *Owner* has `owner`; the rules treat it like admin everywhere (checked in `coverage.test.ts`). *Super admin* has the `superAdmin` claim and isn't on the team, except where a cell says "on the team".

**Value lists:** the rules write out by hand the values a field may hold (the sports, event types, RSVP answers, color schemes, team and bubble colors, document types, and the rest), since they can't read `shared/constants.json`. `functions/test/unit/rules_lists.test.ts` (#46, 2026-11-29; a unit test in `npm --prefix functions test`, no emulator) finds every `in [...]` and value `hasOnly([...])` in both files, 33 lists, and checks each against its master list in `shared/constants.json` or the app, so a value added to one and not the other fails there, with the rules line and the value, instead of in the app as permission-denied, and a list it doesn't know fails until it's added to its table. The tables below count only the emulator tests. The three lists of color schemes (a profile's, a team's default, a member's pick) leave out the special edition schemes (#200, `specialSchemes` in the constants), which nobody picks: the test compares them with every scheme but those.

**Test files:** F `firestore.test.ts`, T `teams.test.ts`, A `admin.test.ts`, P `polls.test.ts`, S `schedule.test.ts`, D `documents.test.ts`, N `notifications.test.ts`, U `users.test.ts`, St `storage.test.ts`, PD `player_details.test.ts`, As `assignments.test.ts`, Ep `event_plans.test.ts`, Du `dues.test.ts`, Ld `ledger.test.ts`, Dm `direct.test.ts`, R `read_only.test.ts`, C `coverage.test.ts`.

## Bugs found and fixed

1. **Storage ignored suspension.** `storage.rules`' `isMember` didn't check `suspendedAt`, unlike Firestore's, so members of a suspended team could still read its files and upload chat photos, documents, a logo, and a background. Fixed: membership needs an unsuspended team. Super admins still read (View team). Test: C "closes the team's files to its members, and takes no uploads".
2. **Storage took uploads on archived teams.** TEAM-9 makes archived teams read-only, but every Storage upload rule only checked the quota. Fixed: `underQuota` also needs `archivedAt == null`, for everyone, super admins included. Test: C "takes no uploads from anyone, super admins included, and still shows its files".
3. **Players stayed editable on archived teams.** The `players` update rule had no `active()`, so guardians and admins could rename players on an archived team. Fixed. Test: C "freezes the roster: guardians and admins edit no player".

Only those three tests fail against the old rules; they pass against the new ones. The rest of `coverage.test.ts` (signed-out visitors, the suspended team's Firestore reads and writes, "opens again when unsuspended", the archived team's mute and read marks, "edits players again once restored", and the spot checks) passes on the old rules too: it fills coverage gaps rather than proving a fix. Firestore's `isMember` already checked `suspendedAt`. The Storage fix stays within the two Firestore documents a Storage rule may read (the membership and the team).

## Team collections (Firestore)

| Collection | Operation | Signed out | Other team | Member | Guardian | Admin | Owner | Super admin | Tests |
|---|---|---|---|---|---|---|---|---|---|
| `groups` | get | ✗ | ✗ | ✓\* | ✓\* | ✓\* | ✓ | ✓ | F, A, C |
| | list | ✗\* | · | ✗\* | = | = | = | ✗\* | C |
| | create, delete | ✗\* | · | · | · | · | ✗ | · | T, C |
| | update (profile, settings, chat look) | ✗\* | ✗ | ✗ | ✗\* | ✓ | ✓ | ✗ | F, T, A, St, C |
| | update the team's default color scheme (SET-2; one of the five or null; archived teams refused; a super admin not on it uses the `admin` callable's `updateGroup`) | · | ✗ | ✗ | = | ✓ | = | ✗ | F |
| | update Dues or the ledger turned on or off, or Fees said for Dues (TEAM-17, #241; `duesEnabled`, `ledgerEnabled`, `duesAsFees`: true or false, never removed; archived teams refused; a super admin not on it uses the `admin` callable's `updateGroup`) | · | ✗ | ✗ | = | ✓ | = | ✗ | F |
| | update Hide past event reminders turned on or off (CHAT-22, #190; `hidePastReminders`: true or false, never removed, not in `settings`; `lastHiddenAt` is Functions only; archived teams refused; a super admin not on it uses the `admin` callable's `updateGroup`) | · | ✗ | ✗ | = | ✓ | = | ✗ | F |
| | update how close to an event a player's Can't go tells the coaches (TEAM-5, #197; `notGoingAlertHours`: 12, 24, 48 or 0, not in `settings`; archived teams refused; a super admin not on it uses the `admin` callable's `updateGroup`) | · | ✗ | ✗ | = | ✓ | = | ✗ | F |
| | update Coaches RSVP too turned on or off (TEAM-5, #199; `coachesRsvp`: true or false, on a team only, never removed, not in `settings`; `coachesRsvpSince`: `request.time`, only with the write that first turns it on, never changed or removed after; a basic group and archived teams refused; a super admin not on it uses the `admin` callable's `updateGroup`) | · | ✗ | ✗ | = | ✓ | = | ✗ | F |
| | update a special edition color scheme on or off (ADMIN-15, #200; `specialScheme` is in no list of fields a client may change, set, changed or removed: only the server's `setSpecialScheme`, from the `admin` callable or, for a team's admins since #208, `setTeamSpecialScheme`; nor is a special edition scheme a team's `colorScheme`; the team's own default still changes under one) | · | · | ✗ | = | ✗ | = | ✗ | F |
| | update the team's plan (ADMIN-16, #201; `plan` is in no list of fields a client may change, set, changed or removed: only the `admin` callable's `setPlan`) | · | · | ✗ | = | ✗ | = | ✗ | F |
| | update Pester mode on or off and its times (TEAM-5, SCHED-16, #202; `pesterMode`: true or false; `pesterDays`: 1, 2, 3, 5 or 7; `pesterHours`: 1, 2, 3, 4, 6, 8, 12 or 24 (8 to 24 since #207); turning it on or setting a time only on a team whose plan has it (`hasPester`: `config/app.plans.<plan>.pesterMode`, else Premium as the app ships; #205), off always; a basic group, archived teams and a super admin from a client refused; not in `settings`) | · | ✗ | ✗ | = | ✓ on a plan with it (Premium as shipped) / ✗ on one without, off ✓ | = | ✗ | F |
| | update `pinnedMessageIds` (`pinMessage` only) | · | · | · | · | · | ✗ | · | F |
| | update storage fields | · | · | ✗ | · | · | ✗ | ✗ | St |
| `groupMembers` | get, list (roster) | ✗\* | ✗ | ✓ | = | = | = | ✓ | T, A, F |
| | list own (switcher) | · | ✗ (others') | ✓ | = | = | = | · | F |
| | create, delete | ✗\* | ✗ | ✗ | · | · | ✗ | ✗ | T, A |
| | update own prefs and read marks | · | · | ✓ | = | = | = | · | F, N |
| | update own shared phone and email (TEAM-10; clear any time, set on an open team) | · | ✗ | ✓ | = | = | = | · | T |
| | update own color scheme (SET-2; one of the five, null, or deleted to follow the team default, archived teams too; `avatarColor` is Functions only) | · | ✗ | ✓ | = | = | = | · | F |
| | update which special edition scheme their pick was made over (SET-2, #200; `colorSchemeOver`: an int, or deleted, archived teams too; a special edition scheme is never a pick) | · | ✗ | ✓ | = | = | = | · | F |
| | update role or another's doc | ✗\* | · | ✗ | · | · | ✗ | ✗ | F, T, A |
| `players` | get, list (active) | ✗\* | ✗ | ✓ | ✓\* | = | = | ✓ | T, A, C |
| | get, list (pending) | · | ✗ | ✗ / ✓ (proposer) | · | ✓ | = | ✓ | T |
| | create, delete | ✗\* | · | ✗ (create) | · | ✗ (✗\* delete) | · | · | F, T, C |
| | update (name, number, position) | ✗\* | ✗ | ✗ (proposer too) | ✓ (`self` too) | ✓ (pending too) | ✓\* | ✗ | F, T, A, C |
| | update `status`, `proposedBy`, decisions | · | · | ✗ (proposer) | · | ✗ | = | · | T |
| `playerGuardians` | get, list | ✗\* | ✗ | ✓ | ✓\* | = | = | ✓ | T, A, C |
| | create, update, delete | ✗\* | · | ✗ | ✗ | ✗ (✗\* update) | · | · | T, C |
| `guardianRequests` | get, list | ✗\* | ✗ | ✗ (others'), ✓ (own) | = | ✓ | = | ✓ | T, A |
| | create, update, delete | ✗\* | · | ✗ (✗\* delete) | · | ✗ (✗\* delete) | · | · | T, C |
| `playerDetails` | get | ✗ | ✗ | ✗ | ✓ (own player only) | ✓ | ✓ | ✓ | PD, C |
| | list (by `groupId`, limit ≤ 100) | ✗ | ✗ | ✗ | ✗ | ✓ | ✓ | ✓ (team filter required) | PD, C |
| | create, update | ✗ | ✗ | ✗ | ✓ | ✓ | ✓ | ✗ | PD |
| | delete | ✗ | ✗ | ✗ | ✓ | ✓ | = | ✗ | PD |
| `messages` | get, list | ✗ | ✗ | ✓ | = | ✓ | = | ✓ | F, A |
| | create (rate limit, author snapshot with an optional icon color, photos) | ✗\* | ✗ | ✓ | = | = | ✓ | ✗ | F, P, St, A |
| | update reactions | ✗\* | ✗ | ✓ | ✓ | ✓ | = | ✗ | F, A |
| | update text (author only) | ✗\* | ✗ | ✓ / ✗ (others') | = | = | ✗\* (others') | · | F, C |
| | create with `mentions` (≤ 20; not on polls) | · | · | ✓ | = | ✓ | = | · | F, P |
| | create with `mentionsEveryone` or `announcement` (admins; announcements text only) | · | · | ✗ | = | ✓ | ✓ | ✓ on the team | F, P |
| | update pin fields (`pinMessage` only) | · | · | ✗ | = | = | = | · | F |
| | create or update `hidden`, `hiddenAt`, `hiddenBy` or `hideAt` (CHAT-22, #190: `hideMessage` and the tick only; a hidden message is still read, and still takes reactions) | · | · | ✗ | = | ✗ | = | · | F |
| | create or update `seenReminderAt` or `seenReminderBy` (CHAT-23, #50: `remindUnseen` only) | · | · | ✗ | = | ✗ | = | · | F |
| | create in a direct conversation while private messages are off (ADMIN-20, #206: the `config/privateMessagesOff` marker; team chat goes on, and the conversation still reads) | · | · | ✗ | = | = | = | ✓ in their own | Dm |
| | delete | ✗\* | · | ✗\* | · | · | ✗\* | ✗\* | C |
| `polls` | get, list | ✗\* | ✗ | ✓\* | = | = | = | ✓ | A, C |
| | create (with its message) | ✗\* | ✗ | ✓ | = | = | ✓ | ✗ / ✓ on the team (setting off too) | P |
| | create ranked (#178): never with `allowMultiple` | · | · | ✓ / ✗ (with multiple answers) | = | = | = | · | P |
| | update, delete | ✗\* | · | · | · | · | ✗ | · | P |
| `pollVotes` | get, list (open ballot) | ✗\* | ✗ | ✓ | = | = | = | ✓ | P, A |
| | get, list (anonymous: your own; super admins every vote, #177) | · | ✗ | ✓ own, ✗ others' | = | = | ✗ | ✓ / ✗ in a direct conversation | P, A |
| | create, update | ✗\* | ✗ | ✓ | = | = | = | ✗ | P, A |
| | create, update on a ranked poll (#178): every option once, with matching `places` | · | · | ✓ / ✗ (part of a ranking, a repeat, wrong or missing `places`, closed) | = | = | = | · | P |
| | delete (own, open poll) | ✗\* | · | ✓ / ✗ (others') | = | = | = | · | P |
| `eventSeries` | get, list | ✗\* | ✗ | ✓ | = | = | = | ✓ | S, A |
| | create, update, delete | ✗\* | · | · | · | · | ✗ | ✗\* | S, C |
| `events` | get, list | ✗\* | ✗ | ✓ | = | = | = | ✓ | S, A |
| | get an event or a series that isn't there (#236): not found | ✗ | ✓ | ✓ | = | = | = | = | S |
| | create | ✗\* | ✗ | ✓ / ✗ (setting) | = | ✓ | ✓\* | ✓\* | S, C |
| | update, cancel | ✗\* | ✗\* | ✓ creator / ✗ | = | = | ✓ | ✓ | S, C |
| | update, cancel a sample event that carries `schemaVersion` (#236); create with one, or add, change or remove it, is refused for everyone | · | ✗ | ✗ | = | · | ✓ | = | S |
| | delete | ✗\* | ✗ | ✓ creator / ✗ | = | ✓ | ✓ | ✓ | S |
| `rsvps` | get, list | ✗\* | ✗ | ✓\* | = | = | = | ✓ | A, C |
| | create, update | ✗\* | ✗ | ✓ self in a group / ✗ others | ✓ their player (guardian or `self`) / ✗ unlinked | ✓ anyone in a group, any player | ✓ | ✓ anyone / ✗ self | F, S, A |
| | create, update a member's own answer on a team (PLAYER-6, #199, task 349: only a coach's, `coach` true or the owner while it's unset, and only while the team has `coachesRsvp: true`) | · | ✗ | ✓ a coach's own, with it on / ✗ with it off, once un-marked, or not a coach | ✗ a parent's own | ✓ for a coach, with it on / ✗ their own unless marked Coach, or for anyone else | ✓ their own unless un-marked | ✓ for a coach / ✗ self | F, S, St |
| | update, delete a coach's answer while it's hidden (the setting off, or the coach un-marked: hidden, never deleted) | · | · | ✗ | · | ✗ | = | ✗ | S |
| | create, update for a pending player | · | · | ✗ (proposer) | · | ✗ | = | ✗ | S |
| | delete | ✗\* | · | ✗ | · | · | · | · | S |
| | a `note` (#198: '' or left out; the one already there; or the one in `rsvpNotes`, as an older app sends it back) | · | · | ✗ a new note / ✓ '' or unchanged | = | = | = | = | S |
| `rsvpNotes` (#198, SCHED-5: notes on answers) | get, list (list names the team, limit ≤ 100; a member or guardian's names their participants, `==` or `in`) | ✗\* | ✗ | ✗ others' / ✓ their own; ✓ all with `coach` | ✓ their player's (guardian or `self`) / ✗ others' | ✓ | ✓ | ✓ (✗ in a direct conversation) | S, A, C |
| | create, update (1 to 60, the RSVP write rule's writer, deadline, canceled and archived checks) | ✗\* | ✗ | ✓ self in a group / ✗ others | ✓ their player / ✗ unlinked | ✓ anyone | ✓ | ✓ anyone | S |
| | create, update a coach's own note on a team (#199: as their answer goes, only where coaches RSVP too) | · | · | ✓ a coach's own, with it on / ✗ with it off, or not a coach | · | ✓ for a coach, with it on | = | = | S |
| | delete | ✗\* | ✗ | ✓ self / ✗ others | ✓ their player | ✓ | ✓ | ✓ | S |
| `assignments` (SCHED-15) | get, list (list names the team, limit ≤ 100) | ✗ | ✗ | ✓ | = | = | = | ✓ | As, C |
| | create, delete, edit kind and label | ✗ | ✗ | ✗ | = | ✓ | = | ✓ (✗ archived team) | As, C |
| | assign someone on the team, or nobody | · | · | ✗ | = | ✓ | = | ✓ | As |
| | volunteer for an open task, give up your own | · | ✗ | ✓ / ✗ (taken, or someone else's) | = | ✓ | = | ✗ not on the team | As, C |
| `eventPlans` (SCHED-17, #216: the coaches' plans) | get (a missing one too), list (list names the team, limit ≤ 100) | ✗ | ✗ | ✗ / ✓ with `coach` | ✗ / ✓ with `coach` | ✓ | ✓ | ✓ (✗ in a direct conversation) | Ep, A, C |
| | create, update (the event's team, and the plan's own; an active team and not a group; keys, list lengths, notes ≤ 2,000, `updatedBy`, `updatedAt`) | ✗ | ✗ | ✗ / ✓ with `coach` | ✗ / ✓ with `coach` | ✓ | ✓ | ✓ | Ep, C |
| | delete (only Functions: an emptied plan is kept) | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | Ep, C |
| `dues` (DUES-1..DUES-4, DUES-6) | get, list (list names the team, limit ≤ 100) | ✗ | ✗ | ✗ / ✓ a Dues Admin | ✗ | ✓ (archived team too) | ✓ | ✓ | Du, C |
| | create, update, delete (only the `saveDue` and `deleteDue` callables) | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | Du |
| `dueCharges` | get, list (admins and Dues Admins list by team, limit ≤ 100) | ✗ | ✗ | ✗ / ✓ a Dues Admin | = | ✓ | ✓ | ✓ | Du, C |
| | get, list own (list names the team, `participantType`, and `participantId`) | · | ✗ | ✓ own (basic group) / ✗ others' | ✓ their player (guardian or `self`) / ✗ others' | · | · | · | Du, C |
| | create, delete (only the callables, with the due) | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | Du |
| | update (status only; `paidAt` only when paid; terms, name, team, due, and person fixed) | ✗ | ✗ | ✗ (own too) / ✓ a Dues Admin | ✗ (own too) | ✓ | ✓ | ✓ (✗ archived team) | Du, C |
| `duesPayments` (one per team, ID is the team's) | get, list | ✗ | ✗ | ✓ | = | = | = | ✓ | Du, C |
| | create, update, delete (handles ≤ 60, note ≤ 280; not in a direct conversation) | ✗ | ✗ | ✗ / ✓ a Dues Admin | = | ✓ | ✓ | ✓ (✗ archived team) | Du, C |
| `duesAdmins` (DUES-6, `{g}_{uid}`) | get, list | · | ✗ | ✗ / ✓ own record | = | ✗ | ✓ | ✓ | Du, C |
| | create, update, delete (only `setDuesAdmin`) | · | ✗ | ✗ | = | ✗ | ✗ | ✗ | Du |
| `ledgerEntries` (LEDGER-1, LEDGER-3, LEDGER-5) | get, list (list names the team, limit ≤ 100) | · | ✗ | ✗ / ✓ a treasurer | = | ✗ / ✓ a treasurer | ✓ | ✓ | Ld |
| | create a typed-in line (writer: the owner or a Read and write treasurer) | · | ✗ | ✗ / ✓ Read and write | = | ✗ / ✓ Read and write | ✓ | ✗ | Ld |
| | create a dues line (an admin who writes the ledger; the payment as its charge holds it) | · | ✗ | ✗ | = | ✗ / ✓ Read and write | ✓ | ✗ | Ld |
| | update (a typed-in line's fields; remove any line) | · | ✗ | ✗ / ✓ Read and write | = | ✗ / ✓ Read and write | ✓ | ✗ | Ld |
| | delete | · | ✗ | ✗ | = | ✗ | ✗ | ✗ | Ld |
| `ledgerAccess` (LEDGER-2, `{g}_{uid}`) | get, list | · | ✗ | ✗ / ✓ own record | = | ✗ / ✓ own record | ✓ | ✓ | Ld |
| | create, update, delete (only `setLedgerAccess`) | · | ✗ | ✗ | = | ✗ | ✗ | ✗ | Ld |
| `ledgerSummaries` (one per team) | get | · | ✗ | ✗ / ✓ a treasurer | = | ✗ / ✓ a treasurer | ✓ | ✓ | Ld |
| | list, create, update, delete | · | · | ✗ | = | ✗ | ✗ | ✗ | Ld |
| `groupDocuments` | get, list | ✗\* | ✗ | ✓ | = | = | = | ✓ | D, A |
| | create | ✗\* | ✗ | ✓ / ✗ (setting) | = | ✓ | ✓ | ✗ / ✓ on the team (setting off too) | D, A |
| | update | ✗\* | ✗ | ✓ uploader / ✗ | = | ✓ (pins) | ✓ | ✓ (pins) | D |
| | delete | ✗\* | ✗ | ✓ uploader / ✗ | = | ✓ | ✓ | ✓ | D |
| `reports` | get, list | ✗\* | ✗ | ✗ | ✗\* | ✓ | ✓ | ✓ | T, A, C |
| | create, update, delete | ✗\* | · | ✗ | · | ✗ | · | ✗ | T, A |

Team states, for every collection above: **archived** teams refuse every member and admin write (F, P, S, D, St, C), keep reads, and still take each person's own mute and read marks (C, on purpose). **Suspended** teams refuse members' reads and writes in every collection (F, C) while super admins still read (A); people still see their own membership and notifications (C). **Archived from the Super Admin Panel** (#203, ADMIN-17: `hiddenAt`) is closed to its members exactly as suspended is, every Firestore read and write and every file (C runs the suspended team's tests for it too, F, A), while super admins still read (A); members still read their own membership, and can't take its `teamHidden` mark off or clear `hiddenAt` (F).

**Read-only members** (#218, TEAM-18, all in R): they read what the Member column reads, and every ✓ in that column that writes to the team is a ✗ for them, the Guardian column's too, but for a Dues Admin's and a treasurer's, which stay ✓ (the owner gives those): messages, reactions and edits, polls and votes, events, RSVPs, their notes and clearing one, assignments, players and their details, documents, plays, and, for a membership marked both ways, a coach's plans and how to pay; and in Storage, a message's photos and a document's file. Each refusal is tested after the same write from the same person as an ordinary member, so none passes for another reason. What stays ✓: their own mute, level, color scheme, read marks, contact info, and private messages. They can't clear the mark themselves, nor can an admin outside the callable, and on an admin's or the owner's membership it changes nothing. An admin still answers for them and their players, and takes them off an assignment.

Players and RSVPs under one team type: members list players with `status == 'active'`, and proposers with `proposedBy` equal to themselves; an unfiltered list is refused, because a query can't prove that a missing status means active (T). A get still treats a player with no status as active (T). A member linked as the player (`self`) edits the player and answers on its row, like a guardian, but can't change the link (T, S). Nobody answers for a pending player, admins and super admins included (S). `groupMembers.playerSummary` and `linksUpdatedAt`, and `players.linksUpdatedAt`, are Functions only: neither update rule's field list includes them.

**Player details conditions** (all in PD): a pending player, a missing player, or a player on another team is refused for everyone (a pending player's missing doc reads as not found for admins); an archived team allows reads and refuses writes and deletes; a suspended team refuses everything for its members (also in C), while super admins still read; a wrong or changed `groupId`, a bad `updatedBy` or `updatedAt`, unknown keys, sizes over the limits, and bad contacts are refused; a date of birth with a bad format, an impossible date, or a future date is refused, and past dates and null are allowed; `medicalNotes`, `medicalConsentAt`, and `medicalConsentBy` are unknown keys and refused (no health data, 2026-10-20).

**Dues conditions** (all in Du): nobody but a due's admins and super admins sees what anyone else owes or paid, by get or by list; a list by team alone is refused for members and guardians, and a list naming another person or player is refused. Nobody creates, edits, or deletes a due, or creates or deletes a charge, in the app: the `saveDue` and `deleteDue` callables do, checking the team, its admins, who's charged, the amounts, and the cap (functions/test/emulator/dues.test.ts). On a charge, admins change only the status and its payments: `paidAt` on an owed or waived charge, an unknown status, and a changed title, amount, date, name, person, due, or team are refused. Payments (DUES-2): admins and super admins record them a part at a time until paid in full and then nothing more; an amount of 0, below 0, a fraction of a cent, a string, or more than what's left is refused, and so is a total that doesn't add up, Paid with some left or owed with none, payments without their total or the reverse, a payment in someone else's name, a bad day, a note over 60, an ID under 8, an extra field, two at once, one put in front, a changed or repeated one, the 51st, and a write made from an older list (two admins at once); a payment is taken back from anywhere in the list, alone, with the total down by its amount; a waived share takes none, keeps what was paid, goes back to owed (or paid when covered), and can have one taken back; a share marked paid before payments were recorded takes none until marked not paid; members, guardians, coaches, and other teams record or take back none, their own included; and an archived team takes none (from super admins either) until restored. A guardian who leaves the team loses their player's charges. A suspended team closes dues to its admins too (also in C), while super admins still read. Dues Admins (DUES-6): a member with a `duesAdmins/{g}_{uid}` record reads every due and share of that team, records payments, waives, and writes how to pay, as admins do, but never another team's dues, and a record on a team they aren't on counts for nothing; they write no due themselves (the callables do, for them too, functions/test/emulator/dues_admins.test.ts). Each reads their own record, the owner and super admins read all, and admins, members and coaches read none, so nobody else learns who they are; nobody writes one from the app, the owner and super admins included. An archived team keeps them reading and changing nothing, and a suspended one closes dues to them.

**Ledger conditions** (all in Ld): the ledger is the owner's and their treasurers' alone. Admins and members without a `ledgerAccess` record read no line, balance, or record, by get or by list, and nor does another team; a treasurer sees their own record but not another's, so nobody but the owner learns who the others are. A list must name the team and a limit. A suspended team closes it to the owner and treasurers (super admins still read); an archived one stays readable and takes no new line, edit, or removal. A typed-in line must be whole and valid: a direction, 1 cent to $100,000 in whole cents, a real day, a title of 1 to 60 not blank, a note up to 280, a party up to 80, a known category and method (or none), in the writer's own name, with `createdAt` and `updatedAt` now, counting (not removed), with nothing of a dues line's, and none on a direct conversation; up to 5 receipts, each in the line's own folder, the 6th refused. An edit can't change who made a line, its kind, or its team; a removal is in the remover's name, now, and can't be undone, and no line is deleted. A dues line goes in with its payment in one write, or later for one already recorded, by the owner or a Read and write treasurer who's an admin (not an admin without access, not a treasurer who isn't an admin), only under `due_{chargeId}_{paymentId}`, with the payment exactly as its charge holds it, its amount, day, and note, and the charge's title and name; it's never edited, only removed. Nobody writes `ledgerAccess` or `ledgerSummaries` from the app, the owner and super admins included: `setLedgerAccess` and the trigger do (functions/test/emulator/ledger.test.ts).

## Personal and platform collections (Firestore)

| Collection | Operation | Signed out | Yourself | Someone else | Super admin | Tests |
|---|---|---|---|---|---|---|
| `users` | get | ✗ | ✓ | ✗ | ✓ | U |
| | list | ✗\* | ✗ | · | · | U, C |
| | update | ✗\* | ✓ (own fields, valid values: the default color scheme and icon color too) | ✗ | ✗\* | U, N, A, C |
| | create, delete | ✗\* | ✗ | · | · | U |
| `devices` | get, delete | ✗\* | ✓ | ✗ | ✗\* | N, C |
| | create, update | ✗\* | ✓ (valid only) | ✗ (in another uid) | · | N |
| `userBlocks` | get | ✗\* | ✓ | ✗ | · | T |
| | list | ✗\* | ✓\* | ✗\* | ✗\* | C |
| | create, delete | ✗\* | ✓ | ✗ | ✗\* | T, C |
| `notifications` | get, list | ✗\* | ✓ | ✗ | ✗\* | N, C |
| | update (`read: true` only) | ✗\* | ✓ | ✗ | · | N |
| | create, delete | ✗\* | ✗ | · | · | N |
| `auditLogs` | get, list | ✗\* | · | ✗ (owner) | ✓ (bounded) | A, T |
| | write | ✗\* | · | ✗ | ✗ | A, T |
| `emailFailures` (ADMIN-14, #39: emails that failed) | get, list | ✗ | ✗ (the person it was to, by `uid`) | ✗ (a team's owner, by `groupId`) | ✓ (bounded: a page at a time, `limit <= 100`) | A, C |
| | write | ✗ | ✗ | ✗ | ✗ (Functions only) | A, C |
| `ops/emailFailureAlerts` (#39: the hour's count) | any | ✗ | ✗ | · | ✗ (Functions only) | C |
| `teamTags`, `userTags` (#203, ADMIN-18: a super admin's tags) | any | ✗ | ✗ (the person they're on) | ✗ (the team's owner) | ✗ (Functions only; the panel reads them through the admin callable) | C |
| `config/app` | get | ✗ | ✓ | · | ✓ | A |
| | write | ✗\* | ✗ | · | ✗ | A |
| `config/*` (others; the kill switches' markers, #206; `blockedEmails`, the addresses never emailed, #215) | any | · | ✗ | · | ✗ | A, Dm |
| `invites` | any | ✗ | · | ✗ (owner) | ✗\* | T, F, C |
| `rateLimits` | any | ✗\* | ✗ | · | ✗\* | F, T, C |

## Storage

| Path | Operation | Signed out | Other team | Member | Admin / owner | Super admin | Tests |
|---|---|---|---|---|---|---|---|
| `users/{uid}/avatar/*` | read | ✗ | ✓ (any signed in) | ✓ | = | = | U |
| | write | ✗\* | ✗ (another's folder) | ✓ own, images only | = | · | U |
| `groups/{g}/avatar/*` | read | ✗\* | ✗ | ✓ | = | ✓ | St, A, C |
| | upload | ✗\* | ✗ | ✗ | ✓ | ✓ | T, St, A |
| | delete | · | · | ✗ | ✗ | · | St |
| `groups/{g}/theme/*` | read | ✗\* | ✗ | ✓ | = | ✓ | St, A, C |
| | upload | ✗\* | ✗ | ✗ | ✓ | ✓ | St, A |
| | delete | · | · | ✗ | ✗ | · | St |
| `groups/{g}/messages/{m}/**` | read | ✗\* | ✗ | ✓ | = | ✓ | T, St, A |
| | upload (images ≤ 10 MB) | ✗\* | ✗ | ✓ | ✓ | ✗ | T, St, A |
| | delete | · | · | ✗ | ✗ | · | St |
| `groups/{g}/documents/{d}/*` | read | ✗\* | ✗ | ✓ | = | ✓ | St, A, D |
| | upload (types, ≤ 10 MB, setting) | ✗\* | ✗ | ✓ / ✗ (setting) | ✓ | ✗ / ✓ on the team (setting off too) | D, T, St, A |
| | delete | · | · | ✗ | ✗ | · | D, St |
| `groups/{g}/ledger/{entry}/*` (LEDGER-4) | read | · | ✗ | ✗ / ✓ a treasurer | ✗ admin / ✓ owner or a treasurer | ✓ | Ld |
| | upload (photos and PDFs, ≤ 10 MB) | · | ✗ | ✗ / ✓ Read and write | ✗ admin / ✓ owner or Read and write | ✗ | Ld |
| | delete | · | · | ✗ | ✗ | · | Ld |

Every upload under `groups/{g}/` is refused on a full team (St, D, A), an archived team (C), and, for members, a suspended team or one archived from the Super Admin Panel (C, `closed(g)`). While file uploads are turned off (ADMIN-20, #206), every upload, profile photos included, is refused but a super admin's, by the team's `uploadsOff` and the `config/uploadsOff` marker; other switches leave uploads alone (St). A guardian is a member here; Storage has no player paths.

## Remaining gaps

None of these is a known bug; each is a case the rules already refuse or allow through a path another test covers.

- A client writing `playerSummary` or `linksUpdatedAt` by name: the field lists refuse it, but no test tries. A super admin editing a pending player directly is refused the same way as an active one (A tests an active one).
- Size, type, and quota checks on the logo and background are tested for owners and super admins, not for a plain `admin` role (the rules don't distinguish them).
- `devices` update lets any signed-in person take over a device doc whose random ID they know (NOTIF-10, on purpose); the takeover itself isn't tested beyond the owner's refresh.
