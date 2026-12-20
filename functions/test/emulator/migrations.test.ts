// The one-time change to reminders for teams made before Nov 1 (#48),
// against the Firestore emulator: only the teams still on the old default
// change, once, with a record to undo it and one audit entry. And the
// one-time move of shared contacts off memberships (#45), and the
// one-time naming of "Someone joined" lines (#101), the one-time
// filling of profile phones from shared ones (#157), and the one-time
// time to hide for reminder cards posted before #190, and the one-time
// move of notes on answers to their own records (#198). Run with:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';
import {
  REMINDERS_OFF_BEFORE,
  armOldReminderCards,
  fillProfilePhones,
  moveOldRsvpNotes,
  moveSharedContacts,
  nameOldJoinLines,
  turnOffOldReminderDefaults,
  undoReminderDefaultsOff,
} from '../../src/teams/migrations.js';
import { db } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';

const DAY = 86_400_000;
const before = (days: number) => Timestamp.fromMillis(REMINDERS_OFF_BEFORE.getTime() - days * DAY);
const after = (days: number) => Timestamp.fromMillis(REMINDERS_OFF_BEFORE.getTime() + days * DAY);

async function team(id: string, createdAt: Timestamp, offsets: number[] | undefined, extra: object = {}) {
  await db()
    .collection(Collections.groups)
    .doc(id)
    .set({
      name: id,
      kind: 'team',
      createdAt,
      settings: offsets === undefined ? { filterLanguage: true } : { filterLanguage: true, defaultReminderOffsets: offsets },
      ...extra,
    });
}
const offsetsOf = async (id: string) =>
  (await db().collection(Collections.groups).doc(id).get()).get('settings.defaultReminderOffsets') as number[] | undefined;
const marker = async () => (await db().collection(Collections.ops).doc('migrations').get()).data() ?? {};

beforeAll(() => {
  // Never point these tests at a real project.
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

beforeEach(async () => {
  const project = process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  await team('old', before(30), [1440]);
  await team('oldHour', before(30), [60]);
  await team('oldBoth', before(30), [1440, 60]);
  await team('oldNone', before(30), []);
  await team('oldUnset', before(30), undefined);
  await team('new', after(3), [1440]);
  await team('archived', before(60), [1440], { archivedAt: before(10) });
  await team('deleting', before(60), [1440], { deletingAt: before(1) });
  await db().collection(Collections.events).doc('e1').set({ groupId: 'old', title: 'Practice', reminderOffsets: [1440] });
});

describe('reminders off for teams made before Nov 1 (#48)', () => {
  it('turns off only the old default on old, open teams', async () => {
    expect(await turnOffOldReminderDefaults()).toEqual(['old']);
    expect(await offsetsOf('old')).toEqual([]);
    // Left alone: other choices, newer teams, archived and deleted ones.
    expect(await offsetsOf('oldHour')).toEqual([60]);
    expect(await offsetsOf('oldBoth')).toEqual([1440, 60]);
    expect(await offsetsOf('oldNone')).toEqual([]);
    expect(await offsetsOf('oldUnset')).toBeUndefined();
    expect(await offsetsOf('new')).toEqual([1440]);
    expect(await offsetsOf('archived')).toEqual([1440]);
    expect(await offsetsOf('deleting')).toEqual([1440]);
    // Events already made keep their reminders.
    expect((await db().collection(Collections.events).doc('e1').get()).get('reminderOffsets')).toEqual([1440]);
  });

  it('records what it changed, once, and writes one audit entry', async () => {
    await turnOffOldReminderDefaults(new Date('2026-11-20T10:00:00Z'));
    expect((await marker()).reminderDefaultsOff).toMatchObject({ count: 1, teamIds: ['old'] });
    const entries = await db().collection(Collections.auditLogs).where('action', '==', 'reminderDefaultsOff').get();
    expect(entries.size).toBe(1);
    expect(entries.docs[0].data()).toMatchObject({
      actorId: 'Battleplan',
      after: {
        teams: 1,
        note: 'Reminders turned off by default for 1 team made before Nov 1 (#48). Events already made keep theirs.',
      },
    });
    // A second night does nothing, even to a team back on the old default.
    await team('old', before(30), [1440]);
    expect(await turnOffOldReminderDefaults()).toBeNull();
    expect(await offsetsOf('old')).toEqual([1440]);
    expect((await db().collection(Collections.auditLogs).get()).size).toBe(1);
  });

  it('can be undone, for the recorded teams still on No reminders', async () => {
    await team('old2', before(5), [1440]);
    expect((await turnOffOldReminderDefaults())?.sort()).toEqual(['old', 'old2']);
    // An admin picked something else for one since.
    await db().collection(Collections.groups).doc('old2').update({ 'settings.defaultReminderOffsets': [60] });
    expect(await undoReminderDefaultsOff()).toEqual(['old']);
    expect(await offsetsOf('old')).toEqual([1440]);
    expect(await offsetsOf('old2')).toEqual([60]);
    expect((await marker()).reminderDefaultsOffUndone).toMatchObject({ teamIds: ['old'] });
  });
});

describe('shared contacts move off memberships (#45)', () => {
  const members = () => db().collection(Collections.groupMembers);
  const contacts = () => db().collection(Collections.memberContacts);
  beforeEach(async () => {
    await members().doc('old_sam').set({ groupId: 'old', uid: 'sam', role: 'member', contactPhone: '555 0100', contactEmail: 'sam@example.com' });
    await members().doc('old_una').set({ groupId: 'old', uid: 'una', role: 'member', contactEmail: ' una@example.com ' });
    await members().doc('old_pat').set({ groupId: 'old', uid: 'pat', role: 'owner' });
    // Already saved by a newer app, which wins over the old field.
    await members().doc('old_lee').set({ groupId: 'old', uid: 'lee', role: 'member', contactPhone: '555 0000' });
    await contacts().doc('old_lee').set({ groupId: 'old', uid: 'lee', phone: '555 0199', email: null });
  });

  it('moves each one to its own record and clears the membership, once', async () => {
    expect(await moveSharedContacts()).toBe(3);
    expect((await contacts().doc('old_sam').get()).data()).toMatchObject({
      groupId: 'old', uid: 'sam', phone: '555 0100', email: 'sam@example.com',
    });
    expect((await contacts().doc('old_una').get()).data()).toMatchObject({ uid: 'una', phone: null, email: 'una@example.com' });
    expect((await contacts().doc('old_lee').get()).data()).toMatchObject({ phone: '555 0199' });
    expect((await contacts().doc('old_pat').get()).exists).toBe(false);
    for (const id of ['old_sam', 'old_una', 'old_lee']) {
      const m = (await members().doc(id).get()).data()!;
      expect(m.contactPhone).toBeUndefined();
      expect(m.contactEmail).toBeUndefined();
    }
    expect((await marker()).sharedContactsMoved).toMatchObject({ count: 3 });
    const entries = await db().collection(Collections.auditLogs).where('action', '==', 'sharedContactsMoved').get();
    expect(entries.size).toBe(1);
    expect(entries.docs[0].get('actorId')).toBe('Battleplan');
    // A second night does nothing.
    await members().doc('old_pat').update({ contactPhone: '555 0123' });
    expect(await moveSharedContacts()).toBeNull();
    expect((await contacts().doc('old_pat').get()).exists).toBe(false);
  });
});

describe('"Someone joined" lines say who joined (#101)', () => {
  const messages = () => db().collection(Collections.messages);
  const textOf = async (id: string) => (await messages().doc(id).get()).get('text');
  const line = (groupId: string, kind: string, actorId: string, text: string, minutesAgo: number) => ({
    groupId, type: 'system', authorId: 'system', authorName: '', text,
    systemEvent: { kind, actorId, targetId: null },
    createdAt: Timestamp.fromMillis(Date.now() - minutesAgo * 60_000),
  });
  beforeEach(async () => {
    const users = db().collection(Collections.users);
    await users.doc('nia').set({ displayName: 'Nia Park' });
    await users.doc('kai').set({ displayName: '' });
    await users.doc('dan').set({ displayName: 'Deleted user' });
    await messages().doc('nia1').set(line('old', 'joined', 'nia', 'Someone joined', 1));
    await messages().doc('kai1').set(line('old', 'joined', 'kai', 'Someone joined', 2));
    await messages().doc('nia2').set(line('new', 'joined', 'nia', ' joined', 5));
    // Nobody to name: no profile, or a deleted account.
    await messages().doc('gone1').set(line('new', 'joined', 'gone', 'Someone joined', 6));
    await messages().doc('dan1').set(line('new', 'joined', 'dan', 'Someone joined', 7));
    // Already named, or not a join line.
    await messages().doc('sam1').set(line('old', 'joined', 'sam', 'Sam Rivera joined', 9));
    await messages().doc('nia3').set(line('old', 'left', 'nia', 'Someone left', 10));
  });

  it('names the ones whose people have names now, once, and writes one audit entry', async () => {
    expect(await nameOldJoinLines(new Date('2026-11-26T10:00:00Z'))).toBe(2);
    expect(await textOf('nia1')).toBe('Nia Park joined');
    expect(await textOf('nia2')).toBe('Nia Park joined');
    for (const [id, text] of [['kai1', 'Someone joined'], ['gone1', 'Someone joined'], ['dan1', 'Someone joined'],
      ['sam1', 'Sam Rivera joined'], ['nia3', 'Someone left']]) {
      expect(await textOf(id)).toBe(text);
    }
    // The team whose newest line it was shows the name in its preview.
    expect((await db().collection(Collections.groups).doc('old').get()).get('lastMessagePreview')).toMatchObject({
      text: 'Nia Park joined',
    });
    expect((await marker()).joinLinesNamed).toMatchObject({ count: 2 });
    const entries = await db().collection(Collections.auditLogs).where('action', '==', 'joinLinesNamed').get();
    expect(entries.size).toBe(1);
    expect(entries.docs[0].get('actorId')).toBe('Battleplan');
    // A second night does nothing.
    await db().collection(Collections.users).doc('kai').set({ displayName: 'Kai Lee' });
    expect(await nameOldJoinLines()).toBeNull();
    expect(await textOf('kai1')).toBe('Someone joined');
  });
});

describe('profiles get the phone their people shared with a team (#157)', () => {
  const users = () => db().collection(Collections.users);
  const contacts = () => db().collection(Collections.memberContacts);
  const ago = (minutes: number) => Timestamp.fromMillis(Date.now() - minutes * 60_000);
  const phoneOf = async (uid: string) => (await users().doc(uid).get()).get('phone');
  beforeEach(async () => {
    for (const uid of ['sam', 'una', 'lee', 'kai', 'bo']) await users().doc(uid).set({ displayName: uid });
    // Two numbers: the one saved last wins.
    await contacts().doc('old_sam').set({ groupId: 'old', uid: 'sam', phone: '225 555 0100', email: null, updatedAt: ago(90) });
    await contacts().doc('new_sam').set({ groupId: 'new', uid: 'sam', phone: ' 225 555 0111 ', email: null, updatedAt: ago(5) });
    // Only an email: nothing to fill.
    await contacts().doc('old_una').set({ groupId: 'old', uid: 'una', phone: null, email: 'una@example.com', updatedAt: ago(5) });
    // A phone on the profile already stays.
    await users().doc('lee').update({ phone: '225 555 0199' });
    await contacts().doc('old_lee').set({ groupId: 'old', uid: 'lee', phone: '225 555 0000', email: null, updatedAt: ago(5) });
    // A number the profile's rules wouldn't take.
    await contacts().doc('old_kai').set({ groupId: 'old', uid: 'kai', phone: 'ask me', email: null, updatedAt: ago(5) });
    // No account any more.
    await contacts().doc('old_gone').set({ groupId: 'old', uid: 'gone', phone: '225 555 0123', email: null, updatedAt: ago(5) });
  });

  it('fills each profile without one from its newest shared phone, once, with one audit entry', async () => {
    expect(await fillProfilePhones(new Date('2026-12-06T10:00:00Z'))).toBe(1);
    expect(await phoneOf('sam')).toBe('225 555 0111');
    expect(await phoneOf('una')).toBeUndefined();
    expect(await phoneOf('lee')).toBe('225 555 0199');
    expect(await phoneOf('kai')).toBeUndefined();
    expect((await users().doc('gone').get()).exists).toBe(false);
    expect((await marker()).profilePhonesFilled).toMatchObject({ count: 1 });
    const entries = await db().collection(Collections.auditLogs).where('action', '==', 'profilePhonesFilled').get();
    expect(entries.size).toBe(1);
    expect(entries.docs[0].get('actorId')).toBe('Battleplan');
    // A second night does nothing.
    await contacts().doc('old_bo').set({ groupId: 'old', uid: 'bo', phone: '225 555 0155', email: null, updatedAt: ago(1) });
    expect(await fillProfilePhones()).toBeNull();
    expect(await phoneOf('bo')).toBeUndefined();
  });
});

describe('reminder cards posted before #190 get a time to hide', () => {
  const messages = () => db().collection(Collections.messages);
  const card = (id: string, extra: object = {}) =>
    messages()
      .doc(id)
      .set({ groupId: 'old', type: 'event', eventId: 'e1', reminder: true, text: 'Practice', createdAt: before(1), ...extra });
  const hideAtOf = async (id: string) => (await messages().doc(id).get()).get('hideAt') as unknown;
  const now = new Date('2026-12-13T08:00:00Z');
  beforeEach(async () => {
    await card('old1');
    await card('old2');
    // The first card of an event isn't a reminder: it stays.
    await messages().doc('e1').set({ groupId: 'old', type: 'event', eventId: 'e1', text: 'Practice', createdAt: before(2) });
    // Already hidden, already timed, kept by its team, or deleted: left alone.
    await card('hidden', { hidden: true, hiddenBy: 'pat' });
    await card('timed', { hideAt: after(10) });
    await card('kept', { hideAt: null });
    await card('deleted', { deletedAt: before(1), text: '' });
  });

  it('times every untimed reminder card for now, once, with one audit entry', async () => {
    expect(await armOldReminderCards(now)).toBe(2);
    for (const id of ['old1', 'old2']) expect(await hideAtOf(id)).toEqual(Timestamp.fromDate(now));
    expect(await hideAtOf('e1')).toBeUndefined();
    expect(await hideAtOf('hidden')).toBeUndefined();
    expect(await hideAtOf('timed')).toEqual(after(10));
    expect(await hideAtOf('kept')).toBeNull();
    expect(await hideAtOf('deleted')).toBeUndefined();
    expect((await marker()).reminderCardsArmed).toMatchObject({ count: 2 });
    const entries = await db().collection(Collections.auditLogs).where('action', '==', 'reminderCardsArmed').get();
    expect(entries.size).toBe(1);
    expect(entries.docs[0].get('after')).toMatchObject({ cards: 2 });
    // A second night does nothing.
    await card('later');
    expect(await armOldReminderCards()).toBeNull();
    expect(await hideAtOf('later')).toBeUndefined();
  });
});

describe('notes on answers move to their own records (#198)', () => {
  const answers = () => db().collection(Collections.rsvps);
  const notes = () => db().collection(Collections.rsvpNotes);
  const answer = (id: string, note: string, extra: object = {}) =>
    answers()
      .doc(`e1_${id}`)
      .set({
        eventId: 'e1', groupId: 'old', participantType: 'player', participantId: id, participantName: id,
        eventStartAt: after(30), status: 'going', note, guests: 0, respondedBy: 'pat', updatedAt: before(1), ...extra,
      });
  beforeEach(async () => {
    await answer('emma', 'Leaving at halftime');
    await answer('liam', 'x'.repeat(150));
    await answer('ava', '');
    await answer('noah', 'Old words');
    // A newer note, saved since, wins.
    await notes().doc('e1_noah').set({ eventId: 'e1', groupId: 'old', participantType: 'player', participantId: 'noah', note: 'New words' });
  });

  it('moves each note, whole, keeps a newer one, and takes them off the answers, once, with one audit entry', async () => {
    expect(await moveOldRsvpNotes(new Date('2026-12-20T08:00:00Z'))).toBe(3);
    for (const id of ['emma', 'liam', 'ava', 'noah']) expect((await answers().doc(`e1_${id}`).get()).get('note')).toBe('');
    expect((await notes().doc('e1_emma').get()).data()).toMatchObject({
      eventId: 'e1', groupId: 'old', participantType: 'player', participantId: 'emma', note: 'Leaving at halftime',
      updatedBy: 'pat', updatedAt: before(1), eventStartAt: after(30),
    });
    expect((await notes().doc('e1_liam').get()).get('note')).toBe('x'.repeat(150));
    expect((await notes().doc('e1_ava').get()).exists).toBe(false);
    expect((await notes().doc('e1_noah').get()).get('note')).toBe('New words');
    expect((await marker()).rsvpNotesMoved).toMatchObject({ count: 3 });
    const entries = await db().collection(Collections.auditLogs).where('action', '==', 'rsvpNotesMoved').get();
    expect(entries.size).toBe(1);
    expect(entries.docs[0].get('after')).toMatchObject({ notes: 3 });
    // A second night does nothing.
    await answer('later', 'Late');
    expect(await moveOldRsvpNotes()).toBeNull();
    expect((await notes().doc('e1_later').get()).exists).toBe(false);
  });
});
