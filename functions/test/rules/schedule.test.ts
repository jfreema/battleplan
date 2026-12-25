// Security rules for the schedule (ARCH §6.3; SPEC SCHED-3 to SCHED-7,
// PLAYER-6, Q12, Q14, STORE-4, TEAM-9).
// Run against the emulator: npm --prefix functions run emulators:test
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';

type Db = firebase.firestore.Firestore;

let env: RulesTestEnvironment;
const now = () => firebase.firestore.FieldValue.serverTimestamp();
const ts = (iso: string) => firebase.firestore.Timestamp.fromDate(new Date(iso));
const as = (uid: string): Db => env.authenticatedContext(uid).firestore();
const zeros = { going: 0, maybe: 0, notGoing: 0 };
const START = '2030-06-01T23:00:00Z';

/**
 * A whole event as stored, for seeding. [rsvpFor] is only on events made
 * before one team type (null leaves it out, as new events are).
 */
const stored = (groupId: string, rsvpFor: string | null, extra: object = {}) => ({
  groupId,
  type: 'practice',
  title: 'Practice',
  description: '',
  location: { name: 'Riverside Park', address: '' },
  allDay: false,
  startAt: ts(START),
  endAt: ts('2030-06-02T00:30:00Z'),
  startDate: null,
  endDate: null,
  timeZone: 'America/Chicago',
  arriveMinutesBefore: null,
  opponent: null,
  homeAway: null,
  rsvpEnabled: true,
  ...(rsvpFor ? { rsvpFor } : {}),
  rsvpDeadline: null,
  reminderOffsets: [60],
  notifyTeam: true,
  postToChat: true,
  seriesId: null,
  seriesDate: null,
  seriesOverrides: [],
  rsvpCounts: zeros,
  staffCounts: zeros,
  nextReminderAt: null,
  messageId: null,
  canceledAt: null,
  canceledBy: null,
  createdBy: 'bob',
  createdAt: ts('2026-10-01T00:00:00Z'),
  updatedAt: ts('2026-10-01T00:00:00Z'),
  ...extra,
});

// teamA: alice owner, bob member who is the player jared ('self') and is
// marked Coach; its coaches RSVP too (#199), so alice (the owner coaches
// until someone says otherwise) and bob each have their own answer. teamY
// (an old doc still saying teamType 'youth') has the setting off: carol
// admin, dan guardian of emma, frank member who proposed the pending
// player pend, hank a coach who isn't an admin.
// teamB: gina. Events: eA (by bob, an old one with rsvpFor 'members') and
// eS (a series event) on teamA, eY on teamY (new: no rsvpFor), eGone
// (canceled) on teamA.
async function seed(settings: object = {}) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const s = { membersCanCreateEvents: false, membersCanCreatePolls: true, membersCanUploadDocs: true, ...settings };
    for (const g of ['teamA', 'teamY', 'teamB']) {
      const kind = g === 'teamY' ? { teamType: 'youth' } : { kind: 'team' };
      // Coaches RSVP too (#199) is on for teamA alone.
      const coaches = g === 'teamA' ? { coachesRsvp: true, coachesRsvpSince: ts('2026-12-01T00:00:00Z') } : {};
      await db.doc(`groups/${g}`).set({
        name: g, nameLower: g, ...kind, ...coaches, settings: s, storageBytes: 0, storageQuotaBytes: 100,
      });
    }
    const member = (g: string, uid: string, role: string) =>
      db.doc(`groupMembers/${g}_${uid}`).set({ groupId: g, uid, role, displayName: uid, photoPath: null });
    await member('teamA', 'alice', 'owner');
    await db.doc('groupMembers/teamA_bob').set({
      groupId: 'teamA', uid: 'bob', role: 'member', coach: true, displayName: 'bob', photoPath: null,
    });
    await member('teamY', 'carol', 'admin');
    await member('teamY', 'dan', 'member');
    await member('teamY', 'frank', 'member');
    // A coach who isn't an admin (TEAM-3), who reads notes (#198).
    await db.doc('groupMembers/teamY_hank').set({
      groupId: 'teamY', uid: 'hank', role: 'member', coach: true, displayName: 'hank', photoPath: null,
    });
    await member('teamB', 'gina', 'admin');
    await db.doc('players/emma').set({ groupId: 'teamY', displayName: 'Emma', displayNameLower: 'emma' });
    await db.doc('playerGuardians/emma_dan').set({ groupId: 'teamY', playerId: 'emma', uid: 'dan' });
    await db.doc('players/jared').set({ groupId: 'teamA', displayName: 'Jared', displayNameLower: 'jared', status: 'active' });
    await db.doc('playerGuardians/jared_bob').set({ groupId: 'teamA', playerId: 'jared', uid: 'bob', relation: 'self' });
    await db.doc('players/pend').set({
      groupId: 'teamY', displayName: 'Pending', displayNameLower: 'pending', status: 'pending', proposedBy: 'frank',
    });
    await db.doc('events/eA').set(stored('teamA', 'members'));
    await db.doc('events/eS').set(stored('teamA', 'members', { seriesId: 's1', seriesDate: '2030-06-01', createdBy: 'alice' }));
    await db.doc('events/eY').set(stored('teamY', null, { createdBy: 'carol' }));
    await db.doc('events/eGone').set(stored('teamA', 'members', { canceledAt: ts('2026-10-02T00:00:00Z'), canceledBy: 'alice' }));
    await db.doc('eventSeries/s1').set({ groupId: 'teamA', timeZone: 'America/Chicago', createdBy: 'alice' });
  });
}

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-battleplan',
    firestore: { rules: readFileSync(resolve(process.cwd(), '../firestore.rules'), 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await seed();
});

afterAll(async () => {
  await env?.cleanup();
});

const archive = (g: string) =>
  env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc(`groups/${g}`).update({ archivedAt: ts('2026-10-01T00:00:00Z') }));
/** Turns Coaches RSVP too on or off for [g], as an admin's switch does (#199). */
const coachesRsvp = (g: string, on: boolean) =>
  env.withSecurityRulesDisabled((ctx) =>
    ctx.firestore().doc(`groups/${g}`).update({ coachesRsvp: on, coachesRsvpSince: ts('2026-12-01T00:00:00Z') }),
  );
const allowMembers = () =>
  env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ 'settings.membersCanCreateEvents': true }));

describe('creating events (SCHED-3, Q12)', () => {
  /** A new one-off event as the app writes it. */
  const fresh = (uid: string, groupId = 'teamA', extra: object = {}) => {
    const e: Record<string, unknown> = {
      ...stored(groupId, null),
      createdBy: uid,
      createdAt: now(),
      updatedAt: now(),
      ...extra,
    };
    for (const k of ['seriesId', 'seriesDate', 'seriesOverrides', 'nextReminderAt', 'messageId', 'canceledAt', 'canceledBy']) {
      if (!(k in extra)) delete e[k];
    }
    return e;
  };
  const create = (uid: string, groupId = 'teamA', extra: object = {}) => as(uid).doc('events/new').set(fresh(uid, groupId, extra));

  it('lets admins create events, and members only when the team allows it', async () => {
    await assertSucceeds(create('alice'));
    await assertFails(as('bob').doc('events/new2').set(fresh('bob')));
    await allowMembers();
    await assertSucceeds(as('bob').doc('events/new2').set(fresh('bob')));
  });

  it("takes a scrimmage with a game's fields (#183)", async () => {
    await assertSucceeds(
      create('alice', 'teamA', {
        type: 'scrimmage',
        title: 'Scrimmage @ Hawks',
        opponent: 'Hawks',
        homeAway: 'away',
        arriveMinutesBefore: 45,
      }),
    );
    await assertFails(as('alice').doc('events/s2').set(fresh('alice', 'teamA', { type: 'scrimmage', arriveMinutesBefore: 241 })));
    await assertFails(as('alice').doc('events/s3').set(fresh('alice', 'teamA', { type: 'scrimmage', opponent: 'x'.repeat(61) })));
    await assertFails(as('alice').doc('events/s4').set(fresh('alice', 'teamA', { type: 'scrimmages' })));
  });

  it('takes game fields, all-day dates, a deadline, and up to 6 reminders', async () => {
    await assertSucceeds(
      create('alice', 'teamA', {
        type: 'game',
        title: 'vs. Eagles',
        opponent: 'Eagles',
        homeAway: 'home',
        arriveMinutesBefore: 30,
        rsvpDeadline: ts('2030-06-01T12:00:00Z'),
        reminderOffsets: [15, 60, 120, 1440, 2880, 10080],
        seriesId: null,
        nextReminderAt: null,
      }),
    );
    await assertSucceeds(
      as('alice').doc('events/allday').set(
        fresh('alice', 'teamA', {
          allDay: true,
          startDate: '2030-06-01',
          endDate: '2030-06-02',
          startAt: ts('2030-06-01T05:00:00Z'),
          endAt: ts('2030-06-03T05:00:00Z'),
          location: null,
        }),
      ),
    );
  });

  it('takes a place pinned on Google Maps, by its place ID, with or without words (#145)', async () => {
    for (const [id, location] of [
      ['pin1', { name: 'Central Middle School', address: '', placeId: 'ChIJ_central-ms1' }],
      ['pin2', { name: '', address: '', placeId: 'ChIJpinonly' }],
      ['pin3', { name: 'Park', address: '1 Main St', placeId: null }],
      ['pin4', { name: 'Park', address: '', placeId: 'x'.repeat(300) }],
    ] as const) {
      await assertSucceeds(as('alice').doc(`events/${id}`).set(fresh('alice', 'teamA', { location })));
    }
    // And a pin comes off, or goes on, when the event is edited.
    await assertSucceeds(as('alice').doc('events/pin1').update({ location: { name: 'Central Middle School', address: '' }, updatedAt: now() }));
    await assertSucceeds(as('alice').doc('events/pin3').update({ location: { name: 'Park', address: '1 Main St', placeId: 'ChIJpark' }, updatedAt: now() }));
  });

  it('takes a note on where exactly, up to 100 characters, with a place (#163)', async () => {
    for (const [id, location] of [
      ['note1', { name: 'Riverside Park', address: '100 River Rd', note: 'Field 4' }],
      ['note2', { name: '', address: '', placeId: 'ChIJpinonly', note: 'In the back' }],
      ['note3', { name: '', address: '1 Main St', note: 'x'.repeat(100) }],
    ] as const) {
      await assertSucceeds(as('alice').doc(`events/${id}`).set(fresh('alice', 'teamA', { location })));
    }
    // And it changes, or comes off, when the event is edited.
    await assertSucceeds(as('alice').doc('events/note1').update({ location: { name: 'Riverside Park', address: '100 River Rd', note: 'Field 2' }, updatedAt: now() }));
    await assertSucceeds(as('alice').doc('events/note1').update({ location: { name: 'Riverside Park', address: '100 River Rd' }, updatedAt: now() }));
  });

  it('takes a website only as a web address, and lets an edit change it or take it off (#185)', async () => {
    // The vectors the app's and the server's tests read too.
    const file = JSON.parse(readFileSync(resolve(process.cwd(), 'test/unit/fixtures/website_vectors.json'), 'utf8')) as {
      typed: { typed: string; saved: string | null }[];
      stored: { link: string; ok: boolean }[];
    };
    let n = 0;
    const add = (website: unknown) => as('alice').doc(`events/web${n++}`).set(fresh('alice', 'teamA', { website }));
    for (const v of file.stored) await (v.ok ? assertSucceeds(add(v.link)) : assertFails(add(v.link)));
    // Every link the app saves for what's typed.
    for (const v of file.typed) if (v.saved) await assertSucceeds(add(v.saved));
    // Up to 500 characters, and only text.
    const most = `https://example.com/${'a'.repeat(480)}`;
    await assertSucceeds(add(most));
    await assertFails(add(`${most}a`));
    await assertFails(add(7));
    await assertFails(add({ href: 'https://example.com' }));
    // None is none: left out, as the app writes it, or null, as a series' event has it.
    await assertSucceeds(add(null));

    const edit = (changes: object) => as('alice').doc('events/eA').update({ updatedAt: now(), ...changes });
    await assertSucceeds(edit({ website: 'https://example.com/cup' }));
    await assertSucceeds(edit({ website: 'http://example.com/new' }));
    await assertFails(edit({ website: 'javascript:alert(1)' }));
    await assertFails(edit({ website: 'example.com' }));
    // An app from before the field edits the event and leaves its link.
    await assertSucceeds(edit({ title: 'Fall Cup' }));
    // The box emptied: the field comes off.
    await assertSucceeds(edit({ website: firebase.firestore.FieldValue.delete() }));
    // Its creator can set one on their own event too, and nobody else's.
    await assertSucceeds(as('bob').doc('events/eA').update({ updatedAt: now(), website: 'https://example.com/cup' }));
    await assertFails(as('bob').doc('events/eY').update({ updatedAt: now(), website: 'https://example.com/cup' }));
  });

  it('refuses bad fields', async () => {
    const bad: object[] = [
      { title: '' },
      { title: 'x'.repeat(101) },
      { description: 'x'.repeat(2001) },
      { type: 'party' },
      { location: { name: '', address: '' } },
      { location: { name: 'x'.repeat(101), address: '' } },
      { location: { name: 'Park', address: 'x'.repeat(201) } },
      // #145: a Google Maps pin is its place ID, and nothing else of Google's.
      { location: { name: 'Park', address: '', placeId: '' } },
      { location: { name: 'Park', address: '', placeId: 'ChIJ abc' } },
      { location: { name: 'Park', address: '', placeId: 'x'.repeat(301) } },
      { location: { name: 'Park', address: '', placeId: 7 } },
      { location: { name: 'Park', address: '', placeId: 'ChIJabc', lat: 30.4 } },
      // #163: a note says where exactly, with a place, and briefly.
      { location: { name: '', address: '', note: 'Field 4' } },
      { location: { name: 'Park', address: '', note: 'x'.repeat(101) } },
      { location: { name: 'Park', address: '', note: 4 } },
      { endAt: ts(START) },
      { allDay: true },
      { startDate: '2030-06-01' },
      { opponent: 'Eagles' },
      { type: 'game', opponent: 'x'.repeat(61) },
      { type: 'game', arriveMinutesBefore: 241 },
      { type: 'game', homeAway: 'neutral' },
      { rsvpDeadline: ts('2030-06-02T00:00:00Z') },
      { reminderOffsets: [30] },
      { reminderOffsets: [60, 60] },
      { reminderOffsets: [15, 60, 120, 1440, 2880, 10080, 15] },
      { notifyTeam: 'yes' },
      { extra: true },
      { rsvpFor: 'players' },
      { rsvpCounts: { going: 3, maybe: 0, notGoing: 0 } },
      { staffCounts: { going: 1, maybe: 0, notGoing: 0 } },
      { seriesId: 's1' },
      { seriesDate: '2030-06-01' },
      { seriesOverrides: ['title'] },
      { nextReminderAt: ts(START) },
      { messageId: 'm1' },
      { canceledAt: now(), canceledBy: 'alice' },
      // How a cancel is done (#171) is written with the cancel, never before.
      { cancelNotify: false },
      { cancelPost: true },
      { cancelNote: 'Rained out' },
      // Only an edit can be quiet about its change (#179).
      { quietChangeAt: now() },
      // And only an edit says who made it (#222); createdBy says it here.
      { editedBy: 'alice', editedAt: now() },
      // More are coming (#224) only for one of several, by the first's ID.
      { moreComing: true },
      { moreComing: false },
      { addedWith: '' },
      { addedWith: 'a/b' },
      { addedWith: 'x'.repeat(129) },
      { addedWith: 7, moreComing: true },
      { addedWith: 'new', moreComing: 'yes' },
      { createdBy: 'bob' },
      { updatedAt: ts('2026-01-01T00:00:00Z') },
    ];
    for (const extra of bad) await assertFails(create('alice', 'teamA', extra));
  });

  it('takes several added together, by the first one\'s ID, and whether more are coming (#224)', async () => {
    await assertSucceeds(create('alice', 'teamA', { addedWith: 'new', moreComing: true }));
    await assertSucceeds(as('alice').doc('events/new2').set(fresh('alice', 'teamA', { addedWith: 'new', moreComing: false })));
    await assertSucceeds(as('alice').doc('events/new3').set(fresh('alice', 'teamA', { addedWith: 'new' })));
  });

  it("takes an IANA time zone, the team's or an away event's, and nothing else (#150)", async () => {
    for (const [i, timeZone] of ['America/New_York', 'America/Argentina/Buenos_Aires', 'Etc/GMT+5', 'UTC'].entries()) {
      await assertSucceeds(as('alice').doc(`events/z${i}`).set(fresh('alice', 'teamA', { timeZone })));
    }
    for (const timeZone of ['', ' America/Chicago', 'Central Time', '../x', '+05:00', '5/Five', 'A'.repeat(65), 7, null]) {
      await assertFails(create('alice', 'teamA', { timeZone }));
    }
    await assertSucceeds(as('alice').doc('events/eA').update({ timeZone: 'America/Denver', updatedAt: now() }));
    await assertFails(as('alice').doc('events/eA').update({ timeZone: 'Mountain Time', updatedAt: now() }));
  });

  it('lets super admins create events on any team (§3), not archived ones', async () => {
    const sam = env.authenticatedContext('sam', { superAdmin: true }).firestore();
    await assertSucceeds(sam.doc('events/bySam').set(fresh('sam')));
    await assertFails(sam.doc('events/bySam2').set(fresh('bob')));
    await archive('teamA');
    await assertFails(sam.doc('events/bySam3').set(fresh('sam')));
  });

  it('takes no rsvpFor on new events: one team type, per-player RSVPs everywhere (SCHED-5)', async () => {
    await assertSucceeds(create('carol', 'teamY'));
    await assertFails(as('carol').doc('events/new3').set(fresh('carol', 'teamY', { rsvpFor: 'members' })));
    await assertFails(as('alice').doc('events/new3').set(fresh('alice', 'teamA', { rsvpFor: 'players' })));
  });

  it("leaves an old event's rsvpFor alone on edits", async () => {
    await assertSucceeds(as('alice').doc('events/eA').update({ title: 'Scrimmage', updatedAt: now() }));
  });

  it('refuses another team, archived teams, and full teams (TEAM-9, STORE-4)', async () => {
    await assertFails(create('gina'));
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ storageBytes: 100 }));
    await assertFails(create('alice'));
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ storageBytes: 99 }));
    await assertSucceeds(create('alice'));
    await archive('teamA');
    await assertFails(as('alice').doc('events/new4').set(fresh('alice')));
  });
});

describe('editing, canceling, and deleting events (SCHED-6, SCHED-7)', () => {
  const edit = (uid: string, id: string, changes: object) =>
    as(uid).doc(`events/${id}`).update({ updatedAt: now(), ...changes });

  it('lets admins edit any one-off event', async () => {
    await assertSucceeds(edit('alice', 'eA', { title: 'Scrimmage', startAt: ts('2030-06-01T22:00:00Z') }));
    await assertSucceeds(edit('alice', 'eA', { location: null, description: 'Bring water' }));
  });

  it('lets the creator edit their own, even once members may no longer create events (§3)', async () => {
    await assertSucceeds(edit('bob', 'eA', { title: 'Scrimmage' }));
    await allowMembers();
    await assertSucceeds(edit('bob', 'eA', { title: 'Scrimmage 2' }));
    // Not someone else's.
    await assertFails(edit('bob', 'eS', { title: 'Scrimmage' }));
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('events/eA').update({ createdBy: 'alice' }));
    await assertFails(edit('bob', 'eA', { title: 'Scrimmage 3' }));
  });

  it('keeps computed, series, and fixed fields out of reach', async () => {
    for (const changes of [
      { rsvpCounts: { going: 9, maybe: 0, notGoing: 0 } },
      { staffCounts: { going: 9, maybe: 0, notGoing: 0 } },
      { nextReminderAt: ts(START) },
      { messageId: 'm1' },
      { seriesId: 's1' },
      { groupId: 'teamB' },
      { rsvpFor: 'players' },
      { createdBy: 'alice' },
      { notifyTeam: false },
      { postToChat: false },
      { title: '' },
    ]) {
      await assertFails(edit('alice', 'eA', changes));
    }
    await assertFails(as('alice').doc('events/eA').update({ title: 'No timestamp' }));
  });

  it('cancels once, as now, by the person canceling, and never uncancels', async () => {
    await assertFails(edit('alice', 'eA', { canceledAt: ts('2026-10-01T00:00:00Z'), canceledBy: 'alice' }));
    await assertFails(edit('alice', 'eA', { canceledAt: now(), canceledBy: 'bob' }));
    await assertSucceeds(edit('alice', 'eA', { canceledAt: now(), canceledBy: 'alice' }));
    await assertFails(edit('alice', 'eGone', { canceledAt: null, canceledBy: null }));
    await assertFails(edit('alice', 'eGone', { canceledAt: now(), canceledBy: 'alice' }));
  });

  it('says how a cancel is done with the cancel, and never before or after (#171)', async () => {
    const cancel = { canceledAt: now(), canceledBy: 'alice' };
    // Not on an event that isn't being canceled.
    for (const how of [{ cancelNotify: false }, { cancelPost: true }, { cancelNote: 'Rained out' }]) {
      await assertFails(edit('alice', 'eA', how));
    }
    // Each has to be what it says: two switches and a note of up to 200.
    for (const how of [
      { cancelNotify: 'no' },
      { cancelPost: 1 },
      { cancelNote: 7 },
      { cancelNote: 'x'.repeat(201) },
      { cancelQuiet: true },
    ]) {
      await assertFails(edit('alice', 'eA', { ...cancel, ...how }));
    }
    // Quietly, with a card in the chat and a note; or the team told and no card.
    await assertSucceeds(
      edit('alice', 'eA', { ...cancel, cancelNotify: false, cancelPost: true, cancelNote: 'x'.repeat(200) }),
    );
    await assertSucceeds(
      edit('carol', 'eY', { canceledAt: now(), canceledBy: 'carol', cancelNotify: true, cancelPost: false }),
    );
    // Once canceled, none of it changes, though the rest can still be edited.
    for (const how of [{ cancelNotify: true }, { cancelPost: false }, { cancelNote: 'Makeup Friday' }, { cancelNote: null }]) {
      await assertFails(edit('alice', 'eA', how));
    }
    await assertSucceeds(edit('alice', 'eA', { description: 'Makeup Friday' }));
    for (const how of [{ cancelNotify: false }, { cancelPost: true }, { cancelNote: 'Late' }]) {
      await assertFails(edit('alice', 'eGone', how));
    }
  });

  it("takes a quiet change only as the edit's own time, and leaves it alone otherwise (#179)", async () => {
    const moved = { startAt: ts('2030-06-01T22:00:00Z'), endAt: ts('2030-06-01T23:30:00Z') };
    // Notify team unchecked: the time of the write, as updatedAt.
    await assertSucceeds(edit('alice', 'eA', { ...moved, quietChangeAt: now() }));
    // Any other time, or anything else, is refused: an earlier time would
    // make a later edit quiet, and a later one is no write's.
    for (const quietChangeAt of [ts('2026-10-01T00:00:00Z'), ts('2030-01-01T00:00:00Z'), true, 'now']) {
      await assertFails(edit('alice', 'eA', { ...moved, quietChangeAt }));
    }
    // An edit that says nothing of it, as an older app's, leaves it be,
    // and the server tells the team about that one.
    await assertSucceeds(edit('alice', 'eA', { startAt: ts('2030-06-01T21:00:00Z') }));
    // A member's own event (§3 "own only"); someone else's can't be edited at all.
    await assertSucceeds(edit('bob', 'eA', { ...moved, quietChangeAt: now() }));
    await assertFails(edit('frank', 'eY', { ...moved, quietChangeAt: now() }));
    // Series events change through saveEventSeries, which takes notify instead.
    await assertFails(edit('alice', 'eS', { quietChangeAt: now() }));
  });

  it('lets one added with others go from more coming to done, and never back or to other events (#224)', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('events/eA').update({ addedWith: 'eA', moreComing: true }));
    // An edit meanwhile leaves both be.
    await assertSucceeds(edit('bob', 'eA', { title: 'vs. Hawks' }));
    await assertFails(edit('bob', 'eA', { addedWith: 'eB' }));
    await assertFails(edit('bob', 'eA', { addedWith: null, moreComing: null }));
    await assertFails(edit('bob', 'eA', { moreComing: 'no' }));
    // Whoever is adding them is done.
    await assertSucceeds(edit('bob', 'eA', { moreComing: false }));
    await assertFails(edit('bob', 'eA', { moreComing: true }));
    // One added by itself never joins others.
    await assertFails(edit('carol', 'eY', { addedWith: 'eA', moreComing: false }));
    await assertFails(edit('carol', 'eY', { moreComing: false }));
  });

  it("takes an edit's editor only as whoever is signed in, at the edit's own time (#222)", async () => {
    const moved = { startAt: ts('2030-06-01T22:00:00Z'), endAt: ts('2030-06-01T23:30:00Z') };
    await assertSucceeds(edit('alice', 'eA', { ...moved, editedBy: 'alice', editedAt: now() }));
    // Never someone else, who would then miss the change, nor another time,
    // which would make a later edit look like theirs.
    await assertFails(edit('alice', 'eA', { ...moved, editedBy: 'bob', editedAt: now() }));
    for (const editedAt of [ts('2026-10-01T00:00:00Z'), ts('2030-01-01T00:00:00Z'), true]) {
      await assertFails(edit('alice', 'eA', { ...moved, editedBy: 'alice', editedAt }));
    }
    await assertFails(edit('bob', 'eA', { ...moved, editedAt: now() }));
    // An older app's edit says nothing of it and leaves the last one's be.
    await assertSucceeds(edit('bob', 'eA', { startAt: ts('2030-06-01T21:00:00Z') }));
    // The next editor takes its place, with Notify team unchecked or not.
    await assertSucceeds(edit('bob', 'eA', { ...moved, editedBy: 'bob', editedAt: now(), quietChangeAt: now() }));
  });

  it('leaves series events to saveEventSeries', async () => {
    await assertFails(edit('alice', 'eS', { title: 'Scrimmage' }));
    await assertFails(edit('alice', 'eS', { canceledAt: now(), canceledBy: 'alice' }));
    await assertFails(as('alice').doc('events/eS').delete());
  });

  it('lets admins delete, and the creator their own (§3 "own only")', async () => {
    await assertFails(as('frank').doc('events/eY').delete());
    await assertSucceeds(as('bob').doc('events/eA').delete());
    await assertSucceeds(as('alice').doc('events/eGone').delete());
    await assertFails(as('gina').doc('events/eY').delete());
  });

  it('lets super admins edit, cancel, and delete one-off events, as saveEventSeries does', async () => {
    const sam = env.authenticatedContext('sam', { superAdmin: true }).firestore();
    await assertSucceeds(sam.doc('events/eA').update({ title: 'Scrimmage', updatedAt: now() }));
    await assertSucceeds(sam.doc('events/eA').update({ canceledAt: now(), canceledBy: 'sam', updatedAt: now() }));
    await assertFails(sam.doc('events/eS').update({ title: 'Scrimmage', updatedAt: now() }));
    await assertSucceeds(sam.doc('events/eY').delete());
    await archive('teamA');
    await assertFails(sam.doc('events/eGone').delete());
  });

  it('takes edits and a cancel on a sample event, whose schemaVersion stays as it is (#236)', async () => {
    // As the App Review team's were seeded before #236 (tools/seed/demo-data.ts).
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('events/eDemo').set({
        groupId: 'teamA',
        type: 'game',
        title: 'vs. Hawks',
        description: '',
        location: { name: 'Lincoln Park, Field 1', address: '2200 Park Ave' },
        allDay: false,
        startAt: ts(START),
        endAt: ts('2030-06-02T00:30:00Z'),
        timeZone: 'America/Chicago',
        opponent: 'Hawks',
        homeAway: 'home',
        rsvpEnabled: true,
        reminderOffsets: [1440],
        rsvpCounts: zeros,
        staffCounts: zeros,
        notifyTeam: false,
        postToChat: false,
        seriesId: null,
        canceledAt: null,
        canceledBy: null,
        createdBy: 'alice',
        createdAt: ts('2026-10-01T00:00:00Z'),
        updatedAt: ts('2026-10-01T00:00:00Z'),
        schemaVersion: 1,
      }),
    );
    // Still only by whoever may edit any other of the team's.
    for (const uid of ['bob', 'gina']) await assertFails(edit(uid, 'eDemo', { title: 'Mine' }));
    await assertFails(as('gina').doc('events/eDemo').get());
    await assertSucceeds(edit('alice', 'eDemo', { title: '@ Hawks', homeAway: 'away', startAt: ts('2030-06-01T22:00:00Z') }));
    await assertFails(edit('alice', 'eDemo', { schemaVersion: 2 }));
    await assertFails(edit('alice', 'eDemo', { schemaVersion: firebase.firestore.FieldValue.delete() }));
    await assertSucceeds(edit('alice', 'eDemo', { canceledAt: now(), canceledBy: 'alice' }));
    await assertSucceeds(as('alice').doc('events/eDemo').delete());
    // No app puts one on an event, new or old.
    await assertFails(edit('alice', 'eA', { schemaVersion: 1 }));
    const one: Record<string, unknown> = stored('teamA', null, { createdBy: 'alice', createdAt: now(), updatedAt: now() });
    delete one.seriesOverrides;
    await assertFails(as('alice').doc('events/eNew').set({ ...one, schemaVersion: 1 }));
    await assertSucceeds(as('alice').doc('events/eNew').set(one));
  });

  it('makes archived teams read-only (TEAM-9)', async () => {
    await archive('teamA');
    await assertFails(edit('alice', 'eA', { title: 'Scrimmage' }));
    await assertFails(as('alice').doc('events/eA').delete());
    await assertSucceeds(as('bob').doc('events/eA').get());
  });
});

describe('reading the schedule', () => {
  it('shows events and series to members only', async () => {
    await assertSucceeds(as('bob').doc('events/eA').get());
    await assertSucceeds(as('bob').collection('events').where('groupId', '==', 'teamA').orderBy('startAt').limit(50).get());
    await assertFails(as('bob').collection('events').where('groupId', '==', 'teamA').get());
    await assertFails(as('gina').doc('events/eA').get());
    await assertSucceeds(as('bob').doc('eventSeries/s1').get());
    await assertFails(as('gina').doc('eventSeries/s1').get());
  });

  it("answers that a deleted event isn't there, and nothing about one that is (#236)", async () => {
    const guest = env.unauthenticatedContext().firestore();
    // Anyone signed in: nothing says whose it was.
    for (const uid of ['bob', 'gina', 'nobody']) {
      const gone = await assertSucceeds(as(uid).doc('events/deleted1').get());
      expect(gone.exists).toBe(false);
    }
    await assertFails(guest.doc('events/deleted1').get());
    // Nor is its series, which its chat card asks for next.
    expect((await assertSucceeds(as('bob').doc('eventSeries/deleted1').get())).exists).toBe(false);
    await assertFails(guest.doc('eventSeries/deleted1').get());
    // One that's there stays its team's, whoever asks.
    for (const db of [as('gina'), as('nobody'), guest]) {
      for (const path of ['events/eA', 'eventSeries/s1']) await assertFails(db.doc(path).get());
    }

    // Open on someone's screen as it's deleted: told it's gone, not refused.
    const seen: boolean[] = [];
    await new Promise<void>((done, fail) => {
      const stop = as('bob').doc('events/eA').onSnapshot((d) => {
        seen.push(d.exists);
        if (d.exists) void as('alice').doc('events/eA').delete().catch(fail);
        else {
          stop();
          done();
        }
      }, fail);
    });
    expect(seen).toEqual([true, false]);
    // And then it's as gone for everyone.
    expect((await as('gina').doc('events/eA').get()).exists).toBe(false);
  });

  it('never lets clients write series', async () => {
    await assertFails(as('alice').doc('eventSeries/s1').update({ timeZone: 'Europe/London' }));
    await assertFails(as('alice').doc('eventSeries/s2').set({ groupId: 'teamA', createdBy: 'alice' }));
    await assertFails(as('alice').doc('eventSeries/s1').delete());
  });
});

describe('RSVPs (SCHED-5, PLAYER-6, Q14)', () => {
  const answer = (uid: string, eventId: string, participantType: string, participantId: string, extra: object = {}) =>
    as(uid)
      .doc(`rsvps/${eventId}_${participantId}`)
      .set({
        eventId,
        groupId: eventId === 'eY' ? 'teamY' : 'teamA',
        participantType,
        participantId,
        participantName: participantId,
        eventStartAt: ts(START),
        status: 'going',
        note: '',
        guests: 0,
        respondedBy: uid,
        updatedAt: now(),
        ...extra,
      });

  it('takes no note: notes are their own records since #198', async () => {
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { note: '' }));
    await assertFails(answer('bob', 'eA', 'member', 'bob', { note: 'Leaving early' }));
    await assertFails(answer('bob', 'eA', 'member', 'bob', { note: 5 }));
  });

  it("keeps a note saved before #198 as it was while the answer changes, and won't take a new one", async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('rsvps/eA_bob').set({
        eventId: 'eA', groupId: 'teamA', participantType: 'member', participantId: 'bob', participantName: 'bob',
        eventStartAt: ts(START), status: 'going', note: 'Old note', guests: 0, respondedBy: 'bob',
        updatedAt: ts('2026-10-01T00:00:00Z'),
      }),
    );
    // An older app sends it back with the new answer.
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { status: 'maybe', note: 'Old note' }));
    await assertFails(answer('bob', 'eA', 'member', 'bob', { status: 'maybe', note: 'New note' }));
    // Taking it off is fine; putting it back isn't.
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { note: '' }));
    await assertFails(answer('bob', 'eA', 'member', 'bob', { note: 'Old note' }));
  });

  it('takes back from an older app the note already moved to rsvpNotes, so its answers still save (#198)', async () => {
    // The server moved Bob's note: the answer has none, rsvpNotes has it.
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('rsvps/eA_bob').set({
        eventId: 'eA', groupId: 'teamA', participantType: 'member', participantId: 'bob', participantName: 'bob',
        eventStartAt: ts(START), status: 'going', note: '', guests: 0, respondedBy: 'bob',
        updatedAt: ts('2026-10-01T00:00:00Z'),
      });
      await ctx.firestore().doc('rsvpNotes/eA_bob').set({
        eventId: 'eA', groupId: 'teamA', participantType: 'member', participantId: 'bob', note: 'Moved note',
        updatedBy: 'bob', updatedAt: ts('2026-10-01T00:00:00Z'), eventStartAt: ts(START),
      });
    });
    // An older app that read the note before it moved sends it back with an answer.
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { status: 'maybe', note: 'Moved note' }));
    // Undo after a clear: the answer is made again with its note.
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('rsvps/eA_bob').delete());
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { note: 'Moved note' }));
    // A new or changed note from an older app is still refused.
    await assertFails(answer('bob', 'eA', 'member', 'bob', { note: 'Something else' }));
    // As is another participant's note.
    await assertFails(answer('alice', 'eA', 'member', 'alice', { note: 'Moved note' }));
  });

  it('takes no guests yet (SCHED-12 is v1.1), and works without the field', async () => {
    await assertFails(answer('bob', 'eA', 'member', 'bob', { guests: 2 }));
    const db = as('bob');
    await assertSucceeds(
      db.doc('rsvps/eA_bob').set({
        eventId: 'eA', groupId: 'teamA', participantType: 'member', participantId: 'bob', participantName: 'Bob',
        eventStartAt: ts(START), status: 'maybe', respondedBy: 'bob', updatedAt: now(),
      }),
    );
  });

  it('lets a coach answer for themselves and an admin for a coach, where coaches RSVP too (#199)', async () => {
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob'));
    await assertSucceeds(answer('alice', 'eA', 'member', 'bob', { status: 'not_going' }));
    // The owner coaches until someone says otherwise (TEAM-3).
    await assertSucceeds(answer('alice', 'eA', 'member', 'alice'));
    await assertFails(answer('bob', 'eA', 'member', 'alice'));
  });

  it("on a team a member's own answer is a coach's: nobody has one while Coaches RSVP too is off (#199, PLAYER-6)", async () => {
    // teamY never turned it on: not its coach, its admin, a guardian or anyone else.
    await assertFails(answer('hank', 'eY', 'member', 'hank'));
    await assertFails(answer('carol', 'eY', 'member', 'carol'));
    await assertFails(answer('carol', 'eY', 'member', 'hank'));
    await assertFails(answer('dan', 'eY', 'member', 'dan'));
    await assertFails(answer('frank', 'eY', 'member', 'frank'));
    // Nor a super admin for them.
    const sam = env.authenticatedContext('sam', { superAdmin: true }).firestore();
    const forHank = () =>
      sam.doc('rsvps/eY_hank').set({
        eventId: 'eY', groupId: 'teamY', participantType: 'member', participantId: 'hank', participantName: 'hank',
        eventStartAt: ts(START), status: 'going', note: '', guests: 0, respondedBy: 'sam', updatedAt: now(),
      });
    await assertFails(forHank());
    // Players' answers are as they were.
    await assertSucceeds(answer('dan', 'eY', 'player', 'emma'));

    // On: the coach, an admin for the coach, and a super admin for the coach.
    await coachesRsvp('teamY', true);
    await assertSucceeds(answer('hank', 'eY', 'member', 'hank'));
    await assertSucceeds(answer('carol', 'eY', 'member', 'hank', { status: 'maybe' }));
    await assertSucceeds(forHank());
    // Being an admin isn't being a coach, and nobody else has an answer.
    await assertFails(answer('carol', 'eY', 'member', 'carol'));
    await assertFails(answer('dan', 'eY', 'member', 'dan'));
    await assertFails(answer('frank', 'eY', 'member', 'frank'));
    await assertFails(answer('carol', 'eY', 'member', 'dan'));
    // One coach can't answer for another.
    await assertFails(answer('hank', 'eY', 'member', 'carol'));
    await assertFails(answer('dan', 'eY', 'member', 'hank'));
    // An admin marked Coach has one.
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groupMembers/teamY_carol').update({ coach: true }));
    await assertSucceeds(answer('carol', 'eY', 'member', 'carol'));
  });

  it('hides, and never deletes, when the team turns it off or a coach is un-marked (#199)', async () => {
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob'));
    await assertSucceeds(answer('alice', 'eA', 'member', 'alice'));
    // Off: no new answers, changes or clears, even by an admin; the answers stay to be read.
    await coachesRsvp('teamA', false);
    await assertFails(answer('bob', 'eA', 'member', 'bob', { status: 'not_going' }));
    await assertFails(answer('alice', 'eA', 'member', 'bob', { status: 'not_going' }));
    await assertFails(as('bob').doc('rsvps/eA_bob').delete());
    await assertFails(as('alice').doc('rsvps/eA_bob').delete());
    await assertSucceeds(as('bob').doc('rsvps/eA_bob').get());
    // A player's row is untouched by it.
    await assertSucceeds(answer('bob', 'eA', 'player', 'jared'));
    // On again: as before.
    await coachesRsvp('teamA', true);
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { status: 'not_going' }));
    // Un-marked: bob has no answer of his own, and an admin can't give him one.
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groupMembers/teamA_bob').update({ coach: false }));
    await assertFails(answer('bob', 'eA', 'member', 'bob'));
    await assertFails(answer('alice', 'eA', 'member', 'bob'));
    await assertFails(as('bob').doc('rsvps/eA_bob').delete());
    // An owner un-marked as coach isn't asked either.
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groupMembers/teamA_alice').update({ coach: false }));
    await assertFails(answer('alice', 'eA', 'member', 'alice', { status: 'maybe' }));
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groupMembers/teamA_alice').update({ coach: true }));
    await assertSucceeds(answer('alice', 'eA', 'member', 'alice', { status: 'maybe' }));
  });

  it('players on every team: their guardians and admins answer, other members don\'t', async () => {
    await assertSucceeds(answer('dan', 'eY', 'player', 'emma'));
    await assertSucceeds(answer('carol', 'eY', 'player', 'emma', { status: 'maybe' }));
    await assertFails(answer('frank', 'eY', 'player', 'emma'));
    // A coach who isn't an admin doesn't answer for a player.
    await assertFails(answer('hank', 'eY', 'player', 'emma'));
  });

  it('refuses a build from before RSVPs were players only: no adult answers for themselves on a team (task 349)', async () => {
    // Linked to a player or not, with Coaches RSVP too off (teamY) or on (teamA).
    await assertFails(answer('dan', 'eY', 'member', 'dan'));
    await assertFails(answer('frank', 'eY', 'member', 'frank'));
    await assertFails(answer('frank', 'eY', 'member', 'dan'));
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groupMembers/teamA_pat').set({ groupId: 'teamA', uid: 'pat', role: 'member', displayName: 'pat', photoPath: null }),
    );
    await assertFails(answer('pat', 'eA', 'member', 'pat'));
    await assertFails(answer('alice', 'eA', 'member', 'pat'));
  });

  it("lets a member who is the player answer on the player's row, on an old 'members' event too", async () => {
    await assertSucceeds(answer('bob', 'eA', 'player', 'jared'));
    await assertSucceeds(answer('alice', 'eA', 'player', 'jared', { status: 'not_going' }));
    // A player of another team can't be answered for here.
    await assertFails(answer('alice', 'eA', 'player', 'emma'));
  });

  it('takes no answers for a pending player, even from admins or its proposer (PLAYER-4)', async () => {
    await assertFails(answer('carol', 'eY', 'player', 'pend'));
    await assertFails(answer('frank', 'eY', 'player', 'pend'));
    const sam = env.authenticatedContext('sam', { superAdmin: true }).firestore();
    await assertFails(
      sam.doc('rsvps/eY_pend').set({
        eventId: 'eY', groupId: 'teamY', participantType: 'player', participantId: 'pend', participantName: 'P',
        eventStartAt: ts(START), status: 'going', note: '', guests: 0, respondedBy: 'sam', updatedAt: now(),
      }),
    );
  });

  it('refuses an unknown participant type', async () => {
    await assertFails(answer('bob', 'eA', 'guest', 'bob'));
  });

  it('closes after the deadline except for admins, and on canceled events', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('events/eA').update({ rsvpDeadline: ts('2026-01-01T00:00:00Z') }),
    );
    await assertFails(answer('bob', 'eA', 'member', 'bob'));
    await assertSucceeds(answer('alice', 'eA', 'member', 'bob'));
    await assertFails(answer('alice', 'eGone', 'member', 'alice'));
  });

  it('refuses answers on archived teams and a stale event time', async () => {
    await assertFails(answer('bob', 'eA', 'member', 'bob', { eventStartAt: ts('2030-06-02T23:00:00Z') }));
    await archive('teamA');
    await assertFails(answer('bob', 'eA', 'member', 'bob'));
  });

  it('takes a participant name up to 60 characters', async () => {
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { participantName: 'x'.repeat(60) }));
    await assertFails(answer('bob', 'eA', 'member', 'bob', { participantName: 'x'.repeat(61) }));
    await assertFails(answer('bob', 'eA', 'member', 'bob', { participantName: 7 }));
  });

  it('lets an answer change after the event moved, with the new time only', async () => {
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob'));
    const moved = ts('2030-06-02T00:00:00Z');
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('events/eA').update({ startAt: moved, endAt: ts('2030-06-02T01:30:00Z') }),
    );
    await assertFails(answer('bob', 'eA', 'member', 'bob', { status: 'not_going' }));
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { status: 'not_going', eventStartAt: moved }));
  });

  it('keeps working when storage is full (STORE-4)', async () => {
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ storageBytes: 100 }));
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob'));
  });

  it('lets super admins answer for any member or player, never for themselves (§3)', async () => {
    const sam = env.authenticatedContext('sam', { superAdmin: true }).firestore();
    const by = (eventId: string, type: string, id: string, extra: object = {}) =>
      sam.doc(`rsvps/${eventId}_${id}`).set({
        eventId, groupId: eventId === 'eY' ? 'teamY' : 'teamA', participantType: type, participantId: id,
        participantName: id, eventStartAt: ts(START), status: 'going', note: '', guests: 0, respondedBy: 'sam',
        updatedAt: now(), ...extra,
      });
    await assertSucceeds(by('eA', 'member', 'bob'));
    await assertSucceeds(by('eY', 'player', 'emma'));
    await assertFails(by('eA', 'member', 'sam'));
    await assertFails(by('eA', 'member', 'gina'));
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('events/eA').update({ rsvpDeadline: ts('2026-01-01T00:00:00Z') }),
    );
    await assertSucceeds(by('eA', 'member', 'bob', { status: 'not_going' }));
  });

  it('takes no new Maybe when the team turned Maybe off (TEAM-5, SCHED-5)', async () => {
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { status: 'maybe' }));
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ 'settings.allowMaybe': false }));
    // One given before stays while it's written again; new ones are refused.
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { status: 'maybe' }));
    await assertFails(answer('alice', 'eA', 'member', 'alice', { status: 'maybe' }));
    await assertSucceeds(answer('alice', 'eA', 'member', 'alice', { status: 'going' }));
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob', { status: 'not_going' }));
    await assertFails(answer('bob', 'eA', 'member', 'bob', { status: 'maybe' }));
  });

  it('lets whoever may give an answer clear it, and nobody else (SCHED-5)', async () => {
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob'));
    await assertSucceeds(answer('dan', 'eY', 'player', 'emma'));
    // Not from another team, nor a player you don't answer for.
    await assertFails(as('gina').doc('rsvps/eA_bob').delete());
    await assertFails(as('frank').doc('rsvps/eY_emma').delete());
    await assertSucceeds(as('bob').doc('rsvps/eA_bob').delete());
    await assertSucceeds(as('dan').doc('rsvps/eY_emma').delete());
    // Admins clear anyone's.
    await assertSucceeds(answer('dan', 'eY', 'player', 'emma'));
    await assertSucceeds(as('carol').doc('rsvps/eY_emma').delete());
  });

  it('keeps answers after the deadline except for admins, and on canceled events', async () => {
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob'));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('events/eA').update({ rsvpDeadline: ts('2026-01-01T00:00:00Z') });
      await ctx.firestore().doc('rsvps/eGone_alice').set({
        eventId: 'eGone', groupId: 'teamA', participantType: 'member', participantId: 'alice',
        participantName: 'alice', eventStartAt: ts(START), status: 'going', note: '', guests: 0,
        respondedBy: 'alice', updatedAt: ts('2026-10-01T00:00:00Z'),
      });
    });
    await assertFails(as('bob').doc('rsvps/eA_bob').delete());
    await assertFails(as('alice').doc('rsvps/eGone_alice').delete());
    await assertSucceeds(as('alice').doc('rsvps/eA_bob').delete());
  });

  it('in a basic group, everyone answers for themselves: no players (TEAM-14)', async () => {
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ kind: 'group' }));
    await assertSucceeds(answer('bob', 'eA', 'member', 'bob'));
    await assertSucceeds(answer('alice', 'eA', 'member', 'bob', { status: 'maybe' }));
    await assertFails(answer('bob', 'eA', 'player', 'jared'));
    await assertFails(answer('alice', 'eA', 'player', 'jared'));
  });
});

describe('notes on answers (#198, SCHED-5)', () => {
  const sam = () => env.authenticatedContext('sam', { superAdmin: true }).firestore();
  const noteDoc = (eventId: string, participantType: string, participantId: string, by: string, extra: object = {}) => ({
    eventId,
    groupId: eventId === 'eY' ? 'teamY' : 'teamA',
    participantType,
    participantId,
    note: 'Have to leave early',
    updatedBy: by,
    updatedAt: now(),
    eventStartAt: ts(START),
    ...extra,
  });
  const write = (uid: string, eventId: string, participantType: string, participantId: string, extra: object = {}) =>
    as(uid).doc(`rsvpNotes/${eventId}_${participantId}`).set(noteDoc(eventId, participantType, participantId, uid, extra));
  /** emma's note on eY, written by her guardian dan. */
  const seedEmma = () =>
    env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('rsvpNotes/eY_emma').set({
        ...noteDoc('eY', 'player', 'emma', 'dan'),
        updatedAt: ts('2026-10-01T00:00:00Z'),
      }),
    );

  it('lets whoever gives the answer write the note: the member, the player and guardians, admins', async () => {
    await assertSucceeds(write('dan', 'eY', 'player', 'emma'));
    await assertSucceeds(write('carol', 'eY', 'player', 'emma', { note: 'Out of town' }));
    await assertSucceeds(write('bob', 'eA', 'member', 'bob'));
    await assertSucceeds(write('bob', 'eA', 'player', 'jared'));
    await assertSucceeds(write('alice', 'eA', 'member', 'bob'));
    await assertSucceeds(sam().doc('rsvpNotes/eY_emma').set(noteDoc('eY', 'player', 'emma', 'sam')));
  });

  it("refuses everyone else: a coach who isn't an admin, other members, other teams", async () => {
    await assertFails(write('hank', 'eY', 'player', 'emma'));
    await assertFails(write('frank', 'eY', 'player', 'emma'));
    await assertFails(write('frank', 'eY', 'member', 'dan'));
    await assertFails(write('gina', 'eY', 'player', 'emma'));
    await assertFails(write('bob', 'eA', 'member', 'alice'));
    await assertFails(write('carol', 'eY', 'player', 'pend'));
  });

  it("takes a coach's own note as their answer goes: only where coaches RSVP too (#199)", async () => {
    // teamY has it off: its coach has no answer of their own, so no note.
    await assertFails(write('hank', 'eY', 'member', 'hank'));
    await assertFails(write('carol', 'eY', 'member', 'hank'));
    await coachesRsvp('teamY', true);
    await assertSucceeds(write('hank', 'eY', 'member', 'hank'));
    await assertSucceeds(write('carol', 'eY', 'member', 'hank', { note: 'Out of town' }));
    // Not an admin who isn't a coach, nor a parent.
    await assertFails(write('carol', 'eY', 'member', 'carol'));
    await assertFails(write('dan', 'eY', 'member', 'dan'));
    // Read by the coach, the admins and super admins; not by a parent.
    await assertSucceeds(as('hank').doc('rsvpNotes/eY_hank').get());
    await assertSucceeds(as('carol').doc('rsvpNotes/eY_hank').get());
    await assertSucceeds(sam().doc('rsvpNotes/eY_hank').get());
    await assertFails(as('dan').doc('rsvpNotes/eY_hank').get());
    await assertFails(as('frank').doc('rsvpNotes/eY_hank').get());
    // Off again: kept as it is, hidden with the answer.
    await coachesRsvp('teamY', false);
    await assertFails(write('hank', 'eY', 'member', 'hank', { note: 'Back in town' }));
    await assertFails(as('hank').doc('rsvpNotes/eY_hank').delete());
    await assertFails(as('carol').doc('rsvpNotes/eY_hank').delete());
    await assertSucceeds(as('hank').doc('rsvpNotes/eY_hank').get());
    // On: the coach removes it.
    await coachesRsvp('teamY', true);
    await assertSucceeds(as('hank').doc('rsvpNotes/eY_hank').delete());
  });

  it('takes 1 to 60 characters, and only its own fields', async () => {
    await assertSucceeds(write('dan', 'eY', 'player', 'emma', { note: 'x'.repeat(60) }));
    await assertFails(write('dan', 'eY', 'player', 'emma', { note: 'x'.repeat(61) }));
    await assertFails(write('dan', 'eY', 'player', 'emma', { note: '' }));
    await assertFails(write('dan', 'eY', 'player', 'emma', { note: 5 }));
    await assertFails(write('dan', 'eY', 'player', 'emma', { status: 'going' }));
    await assertFails(write('dan', 'eY', 'player', 'emma', { updatedBy: 'carol' }));
    await assertFails(write('dan', 'eY', 'player', 'emma', { eventStartAt: ts('2030-06-02T23:00:00Z') }));
    await assertFails(write('dan', 'eY', 'player', 'emma', { groupId: 'teamA' }));
    await assertFails(as('dan').doc('rsvpNotes/eY_dan').set(noteDoc('eY', 'player', 'emma', 'dan')));
    await assertFails(write('bob', 'eA', 'guest', 'bob'));
  });

  it('changes only the words, who wrote them, when, and the event time', async () => {
    await seedEmma();
    await assertSucceeds(write('dan', 'eY', 'player', 'emma', { note: 'Out of town' }));
    await assertFails(
      as('dan').doc('rsvpNotes/eY_emma').set({ ...noteDoc('eY', 'player', 'emma', 'dan'), participantType: 'member' }),
    );
  });

  it('closes with the answers: after the deadline except for admins, on canceled events and archived teams', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('events/eY').update({ rsvpDeadline: ts('2026-01-01T00:00:00Z') }),
    );
    await assertFails(write('dan', 'eY', 'player', 'emma'));
    await assertSucceeds(write('carol', 'eY', 'player', 'emma'));
    await assertFails(write('alice', 'eGone', 'member', 'alice'));
    await archive('teamA');
    await assertFails(write('bob', 'eA', 'member', 'bob'));
  });

  it('takes no player notes in a basic group, where everyone answers for themselves (TEAM-14)', async () => {
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ kind: 'group' }));
    await assertSucceeds(write('bob', 'eA', 'member', 'bob'));
    await assertFails(write('bob', 'eA', 'player', 'jared'));
  });

  it('is read by the player, their guardians, the admins, the coaches and super admins only', async () => {
    await seedEmma();
    await assertSucceeds(as('dan').doc('rsvpNotes/eY_emma').get());
    await assertSucceeds(as('carol').doc('rsvpNotes/eY_emma').get());
    await assertSucceeds(as('hank').doc('rsvpNotes/eY_emma').get());
    await assertSucceeds(sam().doc('rsvpNotes/eY_emma').get());
    await assertFails(as('frank').doc('rsvpNotes/eY_emma').get());
    await assertFails(as('gina').doc('rsvpNotes/eY_emma').get());
    // A member's own, and the member who is the player.
    await assertSucceeds(write('bob', 'eA', 'member', 'bob'));
    await assertSucceeds(write('bob', 'eA', 'player', 'jared'));
    await assertSucceeds(as('bob').doc('rsvpNotes/eA_bob').get());
    await assertSucceeds(as('bob').doc('rsvpNotes/eA_jared').get());
    await assertSucceeds(as('alice').doc('rsvpNotes/eA_jared').get());
  });

  it("lists a team's for its admins and coaches, and someone's own by participant", async () => {
    await seedEmma();
    const byEvent = (uid: string) =>
      as(uid).collection('rsvpNotes').where('groupId', '==', 'teamY').where('eventId', '==', 'eY').limit(100).get();
    await assertSucceeds(byEvent('carol'));
    await assertSucceeds(byEvent('hank'));
    await assertFails(byEvent('dan'));
    await assertFails(byEvent('frank'));
    await assertFails(as('carol').collection('rsvpNotes').where('groupId', '==', 'teamY').get());
    const own = (uid: string, ids: string | string[]) =>
      as(uid)
        .collection('rsvpNotes')
        .where('groupId', '==', 'teamY')
        .where('participantId', Array.isArray(ids) ? 'in' : '==', ids)
        .limit(100)
        .get();
    await assertSucceeds(own('dan', 'emma'));
    await assertSucceeds(own('dan', 'dan'));
    // A guardian's players and themselves in one list, as the app asks;
    // one that isn't theirs spoils it.
    await assertSucceeds(own('dan', ['emma', 'dan']));
    await assertFails(own('dan', ['emma', 'frank']));
    await assertFails(own('frank', ['emma']));
    await assertFails(own('frank', 'emma'));
    await assertFails(own('frank', 'dan'));
    // A whole team's, by time, for the schedule's cards.
    const window = (uid: string) =>
      as(uid)
        .collection('rsvpNotes')
        .where('groupId', '==', 'teamY')
        .where('eventStartAt', '>=', ts('2030-01-01T00:00:00Z'))
        .orderBy('eventStartAt')
        .limit(100)
        .get();
    await assertSucceeds(window('carol'));
    await assertSucceeds(window('hank'));
    await assertFails(window('dan'));
  });

  it('is removed by whoever may clear the answer, while the event takes answers', async () => {
    await seedEmma();
    await assertFails(as('frank').doc('rsvpNotes/eY_emma').delete());
    await assertFails(as('hank').doc('rsvpNotes/eY_emma').delete());
    await assertSucceeds(as('dan').doc('rsvpNotes/eY_emma').delete());
    await seedEmma();
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('events/eY').update({ rsvpDeadline: ts('2026-01-01T00:00:00Z') }),
    );
    await assertFails(as('dan').doc('rsvpNotes/eY_emma').delete());
    await assertSucceeds(as('carol').doc('rsvpNotes/eY_emma').delete());
  });
});
