// Rules tests for a read-only member (TEAM-18, #218): someone the team's
// admins let see everything a member sees and change nothing. Each write a
// member may make is tried twice, as a member and as the same member made
// read-only, so a refusal can only be the flag's doing. Then what they
// still have: reading, their own settings, and their private messages.
// The flag itself is updateGroupMember's to set (emulator/read_only.test.ts).
// Run with:
//   npm --prefix functions run emulators:test
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';

type Db = firebase.firestore.Firestore;
let env: RulesTestEnvironment;
const MB = 1024 * 1024;
const now = () => firebase.firestore.FieldValue.serverTimestamp();
const ts = (iso: string) => firebase.firestore.Timestamp.fromDate(new Date(iso));
const OLD = ts('2026-10-01T00:00:00Z');
const START = ts('2030-06-01T23:00:00Z');
const as = (uid: string): Db => env.authenticatedContext(uid).firestore();
const DM = 'dm_alice_bob';

const zeros = { going: 0, maybe: 0, notGoing: 0 };
/** An event as the app writes a new one. */
const event = (createdBy: string, extra: object = {}): Record<string, unknown> => ({
  groupId: 'teamA', type: 'practice', title: 'Practice', description: '',
  location: { name: 'Riverside Park', address: '' }, allDay: false,
  startAt: START, endAt: ts('2030-06-02T00:30:00Z'), startDate: null, endDate: null,
  timeZone: 'America/Chicago', arriveMinutesBefore: null, opponent: null, homeAway: null,
  rsvpEnabled: true, rsvpDeadline: null, reminderOffsets: [60], notifyTeam: true, postToChat: true,
  rsvpCounts: zeros, staffCounts: zeros, createdBy, createdAt: now(), updatedAt: now(), ...extra,
});
const play = (createdBy: string): Record<string, unknown> => ({
  groupId: 'teamA', board: 'baseball', variant: 'full', title: 'Bunt defense', note: '',
  steps: [{ elements: [{ k: 'm', id: 'a', x: 0.5, y: 0.5, s: 'team', l: 'P' }] }],
  createdBy, createdAt: now(), updatedAt: now(),
});
const link = (uploadedBy: string, uploaderName: string): Record<string, unknown> => ({
  groupId: 'teamA', kind: 'link', name: 'Sign-up form', nameLower: 'sign-up form', description: '',
  pinned: false, url: 'https://forms.example.com/fall', uploadedBy, uploaderName, notifyTeam: false,
  createdAt: now(), updatedAt: now(),
});

// teamA lets members do everything a team can let them do. alice owns it.
// bob is a member with every reason to write: marked Coach where coaches
// RSVP too (#199), a play maker (#63), Emma's guardian, and the maker of an
// event, a document, a message, a vote, an answer, and a task. alice and
// bob also have a private conversation.
async function seed() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await db.doc('groups/teamA').set({
      name: 'Thunder', nameLower: 'thunder', sport: 'baseball', kind: 'team', coachesRsvp: true, coachesRsvpSince: OLD,
      settings: { membersCanCreateEvents: true, membersCanCreatePolls: true, membersCanUploadDocs: true },
      storageBytes: 0, storageQuotaBytes: 100 * MB,
    });
    await db.doc(`groups/${DM}`).set({
      name: '', nameLower: '', sport: 'other', kind: 'direct', uids: ['alice', 'bob'],
      settings: { membersCanCreatePolls: false, membersCanUploadDocs: false }, storageBytes: 0, storageQuotaBytes: 50 * MB,
    });
    const member = (g: string, uid: string, role: string, displayName: string, extra: object = {}) =>
      db.doc(`groupMembers/${g}_${uid}`).set({ groupId: g, uid, role, displayName, photoPath: null, notificationLevel: 'all', ...extra });
    await member('teamA', 'alice', 'owner', 'Alice');
    await member('teamA', 'bob', 'member', 'Bob', { coach: true, playMaker: true });
    await member(DM, 'alice', 'participant', 'Alice', { otherUid: 'bob' });
    await member(DM, 'bob', 'participant', 'Bob', { otherUid: 'alice' });
    await db.doc('players/emma').set({ groupId: 'teamA', displayName: 'Emma', displayNameLower: 'emma', status: 'active' });
    await db.doc('playerGuardians/emma_bob').set({ groupId: 'teamA', playerId: 'emma', uid: 'bob', relation: 'guardian' });
    await db.doc('playerDetails/emma').set({ groupId: 'teamA', emergencyContacts: [], updatedBy: 'alice', updatedAt: OLD });
    await db.doc('messages/hers').set({ groupId: 'teamA', authorId: 'alice', authorName: 'Alice', type: 'text', text: 'Hi', reactions: {} });
    await db.doc('messages/his').set({ groupId: 'teamA', authorId: 'bob', authorName: 'Bob', type: 'text', text: 'Hey', reactions: { bob: 'like' } });
    await db.doc('messages/d1').set({ groupId: DM, authorId: 'alice', authorName: 'Alice', type: 'text', text: 'Private', reactions: {} });
    const poll = {
      groupId: 'teamA', createdBy: 'alice', question: 'Saturday or Sunday?', allowMultiple: false, anonymous: false,
      options: [{ id: '0', text: 'Saturday' }, { id: '1', text: 'Sunday' }], closesAt: null, closedAt: null, voteCounts: {}, voterCount: 0,
    };
    await db.doc('polls/open').set({ ...poll, messageId: 'open' });
    await db.doc('polls/voted').set({ ...poll, messageId: 'voted' });
    await db.doc('pollVotes/voted_bob').set({ pollId: 'voted', groupId: 'teamA', uid: 'bob', optionIds: ['0'] });
    await db.doc('events/e1').set(event('alice', { createdAt: OLD, updatedAt: OLD }));
    await db.doc('events/his').set(event('bob', { createdAt: OLD, updatedAt: OLD }));
    await db.doc('rsvps/his_emma').set({
      eventId: 'his', groupId: 'teamA', participantType: 'player', participantId: 'emma', participantName: 'Emma',
      status: 'going', guests: 0, respondedBy: 'bob', eventStartAt: START, updatedAt: OLD,
    });
    const task = { groupId: 'teamA', eventId: 'e1', kind: 'snacks', label: null, createdBy: 'alice', createdAt: OLD, updatedAt: OLD };
    await db.doc('assignments/open').set({ ...task, assigneeUid: null, assignedBy: null });
    await db.doc('assignments/his').set({ ...task, assigneeUid: 'bob', assignedBy: 'bob' });
    await db.doc('eventPlans/e1').set({ groupId: 'teamA', eventId: 'e1', activities: [], notes: 'Cones', updatedBy: 'alice', updatedAt: OLD });
    await db.doc('duesPayments/teamA').set({ groupId: 'teamA', venmo: '', cashApp: '', appleCash: '', note: '', updatedBy: 'alice', updatedAt: OLD });
    await db.doc('groupDocuments/his').set({ ...link('bob', 'Bob'), createdAt: OLD, updatedAt: OLD });
    await db.doc('plays/pl1').set({ ...play('alice'), createdAt: OLD, updatedAt: OLD });
  });
}

/** Makes [uid] read-only on [g], as updateGroupMember stores it. */
const makeReadOnly = (uid = 'bob', g = 'teamA') =>
  env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc(`groupMembers/${g}_${uid}`).update({ readOnly: true }));

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-battleplan',
    firestore: { rules: readFileSync(resolve(process.cwd(), '../firestore.rules'), 'utf8') },
    storage: { rules: readFileSync(resolve(process.cwd(), '../storage.rules'), 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await seed();
});

afterAll(async () => {
  await env?.cleanup();
});

/** A message from [uid] with its rate-limit update, as the app sends one. */
const send = (uid: string, name: string, extra: object = {}, g = 'teamA') => {
  const db = as(uid);
  const batch = db.batch();
  batch.set(db.doc('messages/new'), {
    groupId: g, authorId: uid, authorName: name, authorPhotoPath: null, type: 'text', text: 'On my way!', createdAt: now(), ...extra,
  });
  batch.update(db.doc(`groupMembers/${g}_${uid}`), { lastPostedAt: now(), lastPostedMessageId: 'new' });
  return batch.commit();
};
/** A poll from bob with its message, in the app's one batch. */
const postPoll = () => {
  const db = as('bob');
  const batch = db.batch();
  batch.set(db.doc('polls/new'), {
    groupId: 'teamA', messageId: 'new', createdBy: 'bob', question: 'Team dinner?',
    options: [{ id: '0', text: 'Yes' }, { id: '1', text: 'No' }], allowMultiple: false, anonymous: false,
    closesAt: null, closedAt: null, voteCounts: {}, voterCount: 0, createdAt: now(),
  });
  batch.set(db.doc('messages/new'), {
    groupId: 'teamA', authorId: 'bob', authorName: 'Bob', authorPhotoPath: null, type: 'poll', text: 'Team dinner?',
    attachments: [], pollId: 'new', createdAt: now(),
  });
  batch.update(db.doc('groupMembers/teamA_bob'), { lastPostedAt: now(), lastPostedMessageId: 'new' });
  return batch.commit();
};
/** [by]'s answer on e1, for Emma or for a member. */
const answer = (by: string, participantType: string, participantId: string) =>
  as(by).doc(`rsvps/e1_${participantId}`).set({
    eventId: 'e1', groupId: 'teamA', participantType, participantId, participantName: participantId, status: 'going',
    guests: 0, respondedBy: by, eventStartAt: START, updatedAt: now(),
  });
const put = (uid: string, path: string, contentType: string) =>
  env.authenticatedContext(uid).storage().ref(path).put(new Uint8Array([0xff, 0xd8, 0xff, 0xe0]), { contentType }).then(() => undefined);

/** Everything on a team a member may write, as bob. */
const WRITES: [what: string, write: () => Promise<unknown>][] = [
  ['posting a message', () => send('bob', 'Bob')],
  ['reacting to one', () => as('bob').doc('messages/hers').update({ 'reactions.bob': 'love' })],
  ['taking a reaction back', () => as('bob').doc('messages/his').update({ 'reactions.bob': firebase.firestore.FieldValue.delete() })],
  ['editing their own', () => as('bob').doc('messages/his').update({ text: 'Edited', editedAt: now() })],
  ['posting a poll', postPoll],
  ['voting', () => as('bob').doc('pollVotes/open_bob').set({ pollId: 'open', groupId: 'teamA', uid: 'bob', optionIds: ['1'], updatedAt: now() })],
  ['changing a vote', () => as('bob').doc('pollVotes/voted_bob').set({ pollId: 'voted', groupId: 'teamA', uid: 'bob', optionIds: ['1'], updatedAt: now() })],
  ['taking a vote back', () => as('bob').doc('pollVotes/voted_bob').delete()],
  ['making an event', () => as('bob').doc('events/new').set(event('bob'))],
  ['changing one they made', () => as('bob').doc('events/his').update({ title: 'Scrimmage night', updatedAt: now() })],
  ['deleting one they made', () => as('bob').doc('events/his').delete()],
  ['answering for themselves', () => answer('bob', 'member', 'bob')],
  ['answering for their player', () => answer('bob', 'player', 'emma')],
  ['clearing an answer', () => as('bob').doc('rsvps/his_emma').delete()],
  ['a note on an answer', () => as('bob').doc('rsvpNotes/his_emma').set({
    eventId: 'his', groupId: 'teamA', participantType: 'player', participantId: 'emma', note: 'Late', updatedBy: 'bob',
    updatedAt: now(), eventStartAt: START,
  })],
  ['taking a task', () => as('bob').doc('assignments/open').update({ assigneeUid: 'bob', assignedBy: 'bob', updatedAt: now() })],
  ['giving one up', () => as('bob').doc('assignments/his').update({ assigneeUid: null, assignedBy: null, updatedAt: now() })],
  ['changing a plan', () => as('bob').doc('eventPlans/e1').set({ groupId: 'teamA', eventId: 'e1', notes: 'Bases', updatedBy: 'bob', updatedAt: now() }, { merge: true })],
  ['changing how to pay', () => as('bob').doc('duesPayments/teamA').set({ groupId: 'teamA', venmo: '@bob', cashApp: '', appleCash: '', note: '', updatedBy: 'bob', updatedAt: now() })],
  ['adding a document', () => as('bob').doc('groupDocuments/new').set(link('bob', 'Bob'))],
  ['changing their own document', () => as('bob').doc('groupDocuments/his').update({ name: 'Form', nameLower: 'form', updatedAt: now() })],
  ['deleting their own document', () => as('bob').doc('groupDocuments/his').delete()],
  ['drawing a play', () => as('bob').doc('plays/new').set(play('bob'))],
  ['changing a play', () => as('bob').doc('plays/pl1').update({ title: 'Squeeze', updatedAt: now() })],
  ['deleting a play', () => as('bob').doc('plays/pl1').delete()],
  ["changing their player", () => as('bob').doc('players/emma').update({ jerseyNumber: '8' })],
  ["changing their player's details", () => as('bob').doc('playerDetails/emma').set({ groupId: 'teamA', emergencyContacts: [], notes: 'Glasses', updatedBy: 'bob', updatedAt: now() }, { merge: true })],
  ['uploading a chat photo', () => put('bob', 'groups/teamA/messages/new/0.jpg', 'image/jpeg')],
  ['uploading a document', () => put('bob', 'groups/teamA/documents/new/a.pdf', 'application/pdf')],
];

describe('a read-only member changes nothing on the team (TEAM-18)', () => {
  it.each(WRITES)('refuses %s, which a member may do', async (_, write) => {
    await assertSucceeds(write());
    await env.clearFirestore();
    await env.clearStorage();
    await seed();
    await makeReadOnly();
    await assertFails(write());
  });

  it("refuses them whatever else they're marked: a coach, a play maker, or nothing", async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groupMembers/teamA_bob').update({ readOnly: true, coach: false, playMaker: false }));
    await assertFails(send('bob', 'Bob'));
    await assertFails(as('bob').doc('plays/new').set(play('bob')));
    await assertFails(answer('bob', 'player', 'emma'));
  });

  it("can't be lifted, or put on anyone, from the app", async () => {
    await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ readOnly: true }));
    await makeReadOnly();
    await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ readOnly: false }));
    await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ readOnly: firebase.firestore.FieldValue.delete() }));
    // Not even its admins, by hand: updateGroupMember records who did.
    await assertFails(as('alice').doc('groupMembers/teamA_bob').update({ readOnly: false }));
    // What the server keeps on one who left is nobody's to see or clear.
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('leftReadOnly/teamA_bob').set({ groupId: 'teamA', uid: 'bob' }));
    await assertFails(as('bob').doc('leftReadOnly/teamA_bob').get());
    await assertFails(as('bob').doc('leftReadOnly/teamA_bob').delete());
  });

  it('counts for a member alone: one left on an admin or the owner changes nothing', async () => {
    await makeReadOnly('alice');
    await assertSucceeds(send('alice', 'Alice'));
    await assertSucceeds(as('alice').doc('plays/pl1').update({ title: 'Squeeze', updatedAt: now() }));
    await assertSucceeds(put('alice', 'groups/teamA/messages/new/0.jpg', 'image/jpeg'));

    // An admin who isn't the owner.
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groupMembers/teamA_bob').update({ role: 'admin', readOnly: true }));
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('messages/new').delete());
    await assertSucceeds(send('bob', 'Bob'));
    await assertSucceeds(as('bob').doc('plays/pl1').update({ title: 'Steal', updatedAt: now() }));
    await assertSucceeds(put('bob', 'groups/teamA/messages/new/1.jpg', 'image/jpeg'));
  });

  it('leaves an admin able to do it for them', async () => {
    await makeReadOnly();
    await assertSucceeds(answer('alice', 'player', 'emma'));
    await assertSucceeds(answer('alice', 'member', 'bob'));
    await assertSucceeds(as('alice').doc('assignments/his').update({ assigneeUid: null, assignedBy: null, updatedAt: now() }));
  });
});

describe('what a read-only member keeps (TEAM-18)', () => {
  beforeEach(() => makeReadOnly());

  it('sees what any member sees', async () => {
    const db = as('bob');
    for (const path of [
      'groups/teamA', 'groupMembers/teamA_alice', 'messages/hers', 'polls/open', 'pollVotes/voted_bob', 'events/e1',
      'rsvps/his_emma', 'assignments/open', 'groupDocuments/his', 'plays/pl1', 'players/emma', 'playerDetails/emma',
      'duesPayments/teamA',
    ]) {
      await assertSucceeds(db.doc(path).get());
    }
    for (const list of ['groupMembers', 'messages', 'polls', 'events', 'rsvps', 'assignments', 'groupDocuments', 'plays']) {
      await assertSucceeds(db.collection(list).where('groupId', '==', 'teamA').limit(50).get());
    }
  });

  it('keeps their own settings: notifications, read place, color scheme, and shared contact info', async () => {
    const mine = as('bob').doc('groupMembers/teamA_bob');
    await assertSucceeds(mine.update({ notificationLevel: 'none' }));
    await assertSucceeds(mine.update({ mutedUntil: START }));
    await assertSucceeds(mine.update({ lastReadAt: now() }));
    await assertSucceeds(mine.update({ colorScheme: 'skyblue' }));
    await assertSucceeds(as('bob').doc('memberContacts/teamA_bob').set({
      groupId: 'teamA', uid: 'bob', phone: '555-0100', email: null, updatedAt: now(),
    }));
  });

  // The owner gives these to one person, and only the owner takes them
  // away: an admin's switch doesn't (DUES-6, LEDGER-2).
  it("keeps the team's money, when the owner made them a Dues Admin or a treasurer", async () => {
    const pay = () => as('bob').doc('duesPayments/teamA').set({
      groupId: 'teamA', venmo: '@bob', cashApp: '', appleCash: '', note: '', updatedBy: 'bob', updatedAt: now(),
    });
    const line = () => as('bob').doc('ledgerEntries/l1').set({
      groupId: 'teamA', direction: 'moneyOut', amountCents: 12500, occurredOn: '2026-12-01', title: 'Referee fees', note: '',
      category: 'officials', party: '', method: 'check', receipts: [], source: 'manual', removedAt: null, removedBy: null,
      createdBy: 'bob', createdAt: now(), updatedBy: 'bob', updatedAt: now(),
    });
    await assertFails(pay());
    await assertFails(line());
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('duesAdmins/teamA_bob').set({ groupId: 'teamA', uid: 'bob', grantedBy: 'alice' });
      await ctx.firestore().doc('ledgerAccess/teamA_bob').set({ groupId: 'teamA', uid: 'bob', level: 'readWrite', grantedBy: 'alice' });
    });
    await assertSucceeds(pay());
    await assertSucceeds(line());
  });

  it("keeps their private messages, which aren't the team's", async () => {
    await assertSucceeds(send('bob', 'Bob', {}, DM));
    await assertSucceeds(as('bob').doc('messages/d1').update({ 'reactions.bob': 'love' }));
    await assertSucceeds(put('bob', `groups/${DM}/messages/new/0.jpg`, 'image/jpeg'));
    // Nor would a flag on a conversation's own membership stop one.
    await makeReadOnly('bob', DM);
    await assertSucceeds(as('bob').doc('messages/d1').update({ 'reactions.bob': 'like' }));
  });
});
