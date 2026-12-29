// Security-rules tests (ARCH §6.3, SPEC ENG-7). Run against the emulator:
//   npm --prefix functions run emulators:test
//
// This is also M0 spike 5: membership checks from a query's groupId filter,
// one RSVP per event and player, and the message rate limit.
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
import { CHAT_CANDY_COLORS } from '../../src/admin/inputs.js';
import { reactionValues, RETIRED_TEAM_COLORS, specialSchemeValues, TEAM_COLORS } from '../../src/shared/constants.js';

type Db = firebase.firestore.Firestore;

let env: RulesTestEnvironment;
const now = () => firebase.firestore.FieldValue.serverTimestamp();
const ts = (iso: string) => firebase.firestore.Timestamp.fromDate(new Date(iso));

// Team A has alice (owner) and bob (member). Team B (an old doc that still
// says teamType 'youth') has carol (admin) and two guardians of player
// emma: dan and erin. Frank is on team B with no player link.
const memberDoc = (groupId: string, uid: string, role: string, name: string) => ({
  groupId,
  uid,
  role,
  displayName: name,
  photoPath: null,
  notificationLevel: 'all',
  joinedAt: ts('2026-01-01T00:00:00Z'),
});

async function seed() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const settings = {
      membersCanCreateEvents: false,
      membersCanCreatePolls: true,
      membersCanUploadDocs: true,
      membersCanInvite: true,
      allowMaybe: true,
      defaultReminderOffsets: [1440],
    };
    await db.doc('groups/teamA').set({
      name: 'Thunder', nameLower: 'thunder', sport: 'softball', color: '#2F5BEA',
      photoPath: null, kind: 'team', settings, memberCount: 2,
    });
    await db.doc('groups/teamB').set({
      name: 'Lightning U10', nameLower: 'lightning u10', sport: 'soccer', color: null,
      photoPath: null, teamType: 'youth', settings, memberCount: 4,
    });
    await db.doc('groupMembers/teamA_alice').set(memberDoc('teamA', 'alice', 'owner', 'Alice'));
    await db.doc('groupMembers/teamA_bob').set(memberDoc('teamA', 'bob', 'member', 'Bob'));
    await db.doc('groupMembers/teamB_carol').set(memberDoc('teamB', 'carol', 'admin', 'Carol'));
    await db.doc('groupMembers/teamB_dan').set(memberDoc('teamB', 'dan', 'member', 'Dan'));
    await db.doc('groupMembers/teamB_erin').set(memberDoc('teamB', 'erin', 'member', 'Erin'));
    await db.doc('groupMembers/teamB_frank').set(memberDoc('teamB', 'frank', 'member', 'Frank'));
    await db.doc('players/emma').set({ groupId: 'teamB', displayName: 'Emma', displayNameLower: 'emma', jerseyNumber: '7' });
    await db.doc('playerGuardians/emma_dan').set({ playerId: 'emma', groupId: 'teamB', uid: 'dan' });
    await db.doc('playerGuardians/emma_erin').set({ playerId: 'emma', groupId: 'teamB', uid: 'erin' });
    await db.doc('messages/m1').set({ groupId: 'teamA', authorId: 'alice', type: 'text', text: 'Hi', reactions: {} });
    await db.doc('messages/m2').set({ groupId: 'teamB', authorId: 'carol', type: 'text', text: 'Hi', reactions: {} });
    // rsvpFor is only on events made before one team type.
    const event = (groupId: string, rsvpFor: string | null) => ({
      groupId,
      type: 'practice',
      title: 'Practice',
      rsvpEnabled: true,
      ...(rsvpFor ? { rsvpFor } : {}),
      startAt: ts('2030-06-01T18:00:00Z'),
      rsvpCounts: { going: 0, maybe: 0, notGoing: 0 },
    });
    await db.doc('events/eA').set(event('teamA', 'members'));
    await db.doc('events/eB').set(event('teamB', null));
    await db.doc('events/eLate').set({ ...event('teamA', 'members'), rsvpDeadline: ts('2020-01-01T00:00:00Z') });
  });
}

const as = (uid: string): Db => env.authenticatedContext(uid).firestore();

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

describe('team isolation', () => {
  it('lets a member query their team by groupId', async () => {
    await assertSucceeds(as('bob').collection('messages').where('groupId', '==', 'teamA').limit(50).get());
  });

  it("lets a member list their team's photo messages for Photos (DOC-7)", async () => {
    const photos = (db: ReturnType<typeof as>, groupId: string) =>
      db.collection('messages').where('groupId', '==', groupId).where('type', '==', 'image').orderBy('createdAt', 'desc').limit(30).get();
    await assertSucceeds(photos(as('bob'), 'teamA'));
    await assertFails(photos(as('bob'), 'teamB'));
  });

  it('blocks a member of team A from reading team B', async () => {
    await assertFails(as('bob').collection('messages').where('groupId', '==', 'teamB').limit(50).get());
    await assertFails(as('bob').doc('messages/m2').get());
    await assertFails(as('bob').doc('groups/teamB').get());
    await assertFails(as('bob').collection('groupMembers').where('groupId', '==', 'teamB').limit(50).get());
  });

  it('rejects queries without a groupId filter or a limit', async () => {
    await assertFails(as('bob').collection('messages').limit(50).get());
    await assertFails(as('bob').collection('messages').where('groupId', '==', 'teamA').get());
    await assertFails(as('bob').collection('messages').where('groupId', '==', 'teamA').limit(101).get());
  });

  it('lists only your own memberships for the team switcher', async () => {
    await assertSucceeds(as('dan').collection('groupMembers').where('uid', '==', 'dan').limit(100).get());
    await assertFails(as('dan').collection('groupMembers').where('uid', '==', 'alice').limit(100).get());
  });

  it('blocks everything for a signed-out visitor', async () => {
    const anon = env.unauthenticatedContext().firestore();
    await assertFails(anon.doc('groups/teamA').get());
    await assertFails(anon.collection('messages').where('groupId', '==', 'teamA').limit(50).get());
  });

  it('makes archived teams read-only', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertSucceeds(as('bob').doc('messages/m1').get());
    await assertFails(as('bob').doc('messages/m1').update({ 'reactions.bob': 'like' }));
    await assertFails(as('alice').doc('groups/teamA').update({ name: 'Renamed', nameLower: 'renamed' }));
  });

  it('blocks members of a suspended team', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ suspendedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertFails(as('bob').doc('messages/m1').get());
  });

  it("blocks members of a team archived from the Super Admin Panel, who can't take its mark off (#203)", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('groups/teamA').update({ hiddenAt: ts('2026-05-01T00:00:00Z'), hiddenBy: 'root' });
      await ctx.firestore().doc('groupMembers/teamA_bob').update({ teamHidden: true });
    });
    await assertFails(as('bob').doc('messages/m1').get());
    await assertFails(as('alice').doc('groups/teamA').get());
    await assertSucceeds(as('bob').doc('groupMembers/teamA_bob').get());
    await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ teamHidden: false }));
    await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ teamHidden: firebase.firestore.FieldValue.delete() }));
    // Nor can its admins put the team back, before or after.
    await assertFails(as('alice').doc('groups/teamA').update({ hiddenAt: null }));
  });
});

describe('message rate limit and create rule', () => {
  const send = (db: Db, uid: string, groupId: string, id: string, name: string, extra: object = {}) => {
    const batch = db.batch();
    batch.set(db.doc(`messages/${id}`), {
      groupId,
      authorId: uid,
      authorName: name,
      authorPhotoPath: null,
      type: 'text',
      text: 'On my way!',
      createdAt: now(),
      ...extra,
    });
    batch.update(db.doc(`groupMembers/${groupId}_${uid}`), {
      lastPostedAt: now(),
      lastPostedMessageId: id,
    });
    return batch.commit();
  };

  it('accepts a message with its lastPostedAt update', async () => {
    await assertSucceeds(send(as('bob'), 'bob', 'teamA', 'new1', 'Bob'));
  });

  it('rejects a second message within a second', async () => {
    await assertSucceeds(send(as('bob'), 'bob', 'teamA', 'new1', 'Bob'));
    await assertFails(send(as('bob'), 'bob', 'teamA', 'new2', 'Bob'));
  });

  it('accepts the next message once a second has passed', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groupMembers/teamA_bob').update({ lastPostedAt: ts('2026-01-01T00:00:00Z') }),
    );
    await assertSucceeds(send(as('bob'), 'bob', 'teamA', 'new2', 'Bob'));
  });

  it('rejects several messages in one batch', async () => {
    const db = as('bob');
    const batch = db.batch();
    for (const id of ['x1', 'x2']) {
      batch.set(db.doc(`messages/${id}`), {
        groupId: 'teamA', authorId: 'bob', authorName: 'Bob', authorPhotoPath: null,
        type: 'text', text: 'spam', createdAt: now(),
      });
    }
    batch.update(db.doc('groupMembers/teamA_bob'), { lastPostedAt: now(), lastPostedMessageId: 'x2' });
    await assertFails(batch.commit());
  });

  it('rejects a message without the lastPostedAt update', async () => {
    await assertFails(as('bob').doc('messages/solo').set({
      groupId: 'teamA', authorId: 'bob', authorName: 'Bob', authorPhotoPath: null,
      type: 'text', text: 'hi', createdAt: now(),
    }));
  });

  it("takes the author's icon color only as their member doc has it (SET-8), and none at all", async () => {
    // Without it, as builds from before SET-8 post.
    await assertSucceeds(send(as('bob'), 'bob', 'teamA', 'c0', 'Bob'));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('groupMembers/teamA_bob').update({ avatarColor: 'mint', lastPostedAt: ts('2026-01-01T00:00:00Z') });
    });
    await assertFails(send(as('bob'), 'bob', 'teamA', 'c1', 'Bob', { authorAvatarColor: 'grape' }));
    await assertFails(send(as('bob'), 'bob', 'teamA', 'c2', 'Bob', { authorAvatarColor: null }));
    await assertSucceeds(send(as('bob'), 'bob', 'teamA', 'c3', 'Bob', { authorAvatarColor: 'mint' }));
  });

  it('rejects a forged author name or another author', async () => {
    await assertFails(send(as('bob'), 'bob', 'teamA', 'f1', 'Coach Alice'));
    await assertFails(send(as('bob'), 'bob', 'teamA', 'f2', 'Bob', { authorId: 'alice' }));
  });

  it('rejects server-only types and fields', async () => {
    await assertFails(send(as('bob'), 'bob', 'teamA', 's1', 'Bob', { type: 'system' }));
    await assertFails(send(as('bob'), 'bob', 'teamA', 's2', 'Bob', { reactions: { bob: 'like' } }));
    await assertFails(send(as('bob'), 'bob', 'teamA', 's3', 'Bob', {
      replyPreview: { authorName: 'Alice', text: 'fake quote' },
    }));
  });

  it('rejects text over 4,000 characters', async () => {
    await assertFails(send(as('bob'), 'bob', 'teamA', 'long', 'Bob', { text: 'x'.repeat(4001) }));
  });

  it('rejects text that is not text, and photo fields of the wrong type, so one message cannot stop the chat', async () => {
    const db = as('bob');
    await assertFails(send(db, 'bob', 'teamA', 't1', 'Bob', { text: [] }));
    await assertFails(send(db, 'bob', 'teamA', 't2', 'Bob', { text: { a: 1 } }));
    const path = (id: string) => `groups/teamA/messages/${id}/0.jpg`;
    for (const [id, bad] of [
      ['b1', { path: path('b1'), contentType: 7 }],
      ['b2', { path: path('b2'), width: '10' }],
      ['b3', { path: path('b3'), height: true }],
      ['b4', { path: path('b4'), size: [] }],
      ['b5', 'not a photo'],
    ] as const) {
      await assertFails(send(db, 'bob', 'teamA', id, 'Bob', { type: 'image', attachments: [bad] }));
    }
    await assertFails(send(db, 'bob', 'teamA', 'b6', 'Bob', { type: 'image', attachments: { 0: { path: path('b6') } } }));
    await assertSucceeds(
      send(db, 'bob', 'teamA', 'b7', 'Bob', {
        type: 'image',
        attachments: [{ path: path('b7'), contentType: 'image/jpeg', width: 10, height: 10, size: 1234 }],
      }),
    );
  });

  it('rejects posting into another team', async () => {
    await assertFails(send(as('bob'), 'bob', 'teamB', 'cross', 'Bob'));
  });

  it('accepts photos stored under the message, up to 10 (CHAT-3)', async () => {
    const photo = (id: string, n: number) => ({ path: `groups/teamA/messages/${id}/${n}.jpg`, width: 10, height: 10 });
    await assertSucceeds(
      send(as('bob'), 'bob', 'teamA', 'p1', 'Bob', { type: 'image', text: '', attachments: [photo('p1', 0), photo('p1', 1)] }),
    );
  });

  it("rejects photos from another message or team, empty photo messages, and more than 10", async () => {
    const photo = (path: string) => ({ path, width: 10, height: 10 });
    const db = as('bob');
    await assertFails(send(db, 'bob', 'teamA', 'p2', 'Bob', { type: 'image', attachments: [photo('groups/teamB/messages/p2/0.jpg')] }));
    await assertFails(send(db, 'bob', 'teamA', 'p3', 'Bob', { type: 'image', attachments: [photo('groups/teamA/messages/other/0.jpg')] }));
    await assertFails(send(db, 'bob', 'teamA', 'p4', 'Bob', { type: 'image', attachments: [] }));
    await assertFails(send(db, 'bob', 'teamA', 'p5', 'Bob', { type: 'text', attachments: [photo('groups/teamA/messages/p5/0.jpg')] }));
    const eleven = Array.from({ length: 11 }, (_, i) => photo(`groups/teamA/messages/p6/${i}.jpg`));
    await assertFails(send(db, 'bob', 'teamA', 'p6', 'Bob', { type: 'image', attachments: eleven }));
  });
});

describe('mentions, announcements, and pins (CHAT-14, CHAT-15)', () => {
  /** Posts as [uid], a while after their last message, so only [extra] decides. */
  const send = async (uid: string, name: string, id: string, extra: object, db: Db = as(uid)) => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc(`groupMembers/teamA_${uid}`).update({ lastPostedAt: ts('2026-01-01T00:00:00Z') }),
    );
    const batch = db.batch();
    batch.set(db.doc(`messages/${id}`), {
      groupId: 'teamA', authorId: uid, authorName: name, authorPhotoPath: null,
      type: 'text', text: '@Bob see you', createdAt: now(), ...extra,
    });
    batch.update(db.doc(`groupMembers/teamA_${uid}`), { lastPostedAt: now(), lastPostedMessageId: id });
    return batch.commit();
  };

  it('takes ten photos with every field, from someone who has posted before (the costliest path)', async () => {
    // Each photo's checks run per photo against the 1,000 expressions a
    // write gets; ten full ones must still fit, with a caption and mentions.
    const ten = Array.from({ length: 10 }, (_, i) => ({
      path: `groups/teamA/messages/p10/${i}.jpg`, contentType: 'image/jpeg', width: 2048, height: 1536, size: 345678,
    }));
    // A full 100 search words too (CHAT-20).
    const words = Array.from({ length: 100 }, (_, i) => `word${i}`);
    await assertSucceeds(
      send('bob', 'Bob', 'p10', {
        type: 'image', text: 'Game day photos @Alice', attachments: ten, mentions: ['alice'], replyToId: 'm1', words,
        // The icon color snapshot too (SET-8): none on Bob's member doc.
        authorAvatarColor: null,
      }),
    );
    const eleven = [...ten, { ...ten[0], path: 'groups/teamA/messages/p11/10.jpg' }].map((p, i) => ({
      ...p, path: `groups/teamA/messages/p11/${i}.jpg`,
    }));
    await assertFails(send('bob', 'Bob', 'p11', { type: 'image', attachments: eleven }));
  });

  it("still takes them from someone with every setting of their own saved (the membership's costliest checks)", async () => {
    // The send batch updates the member's doc, so its rule runs in the same
    // 1,000 expressions: with a color scheme (SET-2), a "Who are you here
    // for?" answer (PLAYER-3) and a closed setup card (TEAM-1) saved, each
    // is checked too. So is the switch that made them read-only once, off
    // again (TEAM-18).
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groupMembers/teamA_bob')
        .update({ colorScheme: 'skyblue', hereFor: 'nobody', setupClosed: true, readOnly: false }),
    );
    const ten = Array.from({ length: 10 }, (_, i) => ({
      path: `groups/teamA/messages/p12/${i}.jpg`, contentType: 'image/jpeg', width: 2048, height: 1536, size: 345678,
    }));
    const words = Array.from({ length: 100 }, (_, i) => `word${i}`);
    await assertSucceeds(
      send('bob', 'Bob', 'p12', {
        type: 'image', text: 'Game day photos @Alice', attachments: ten, mentions: ['alice'], replyToId: 'm1', words,
        authorAvatarColor: null,
      }),
    );
  });

  it("takes an admin's ten with @everyone, and everything else a message can carry", async () => {
    // An admin's 9 or 10 photos with @everyone went over the 1,000
    // expressions until 1.5.20, though nobody's without it did.
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groupMembers/teamA_bob').update({
        role: 'admin', colorScheme: 'skyblue', colorSchemeOver: 1766000000000, hereFor: 'nobody', setupClosed: true, readOnly: false,
      }),
    );
    const people = Array.from({ length: 20 }, (_, i) => `person${i}`);
    const photos = (id: string) => Array.from({ length: 10 }, (_, i) => ({
      path: `groups/teamA/messages/${id}/${i}.jpg`, contentType: 'image/jpeg', width: 2048, height: 1536, size: 345678,
    }));
    const extra = (id: string) => ({
      type: 'image', text: '@everyone game day photos', attachments: photos(id), replyToId: 'm1', authorAvatarColor: null,
      words: Array.from({ length: 100 }, (_, i) => `word${i}`), mentions: people,
      mentionNames: Object.fromEntries(people.map((p) => [p, 'Someone Else'])), mentionsEveryone: true,
    });
    await assertSucceeds(send('bob', 'Bob', 'p13', extra('p13')));
    // Still only from an admin.
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groupMembers/teamA_bob').update({ role: 'member' }));
    await assertFails(send('bob', 'Bob', 'p14', { type: 'image', text: '@everyone', attachments: photos('p14').slice(0, 1), mentionsEveryone: true }));
    await assertSucceeds(send('bob', 'Bob', 'p14', { type: 'image', text: 'All of us', attachments: photos('p14').slice(0, 1) }));
  });

  it('takes up to 100 search words, as a list (CHAT-20)', async () => {
    await assertSucceeds(send('bob', 'Bob', 'w1', { text: 'Tournament Saturday', words: ['tournament', 'saturday'] }));
    await assertSucceeds(
      send('bob', 'Bob', 'w2', { words: Array.from({ length: 100 }, (_, i) => `w${i}`) }),
    );
    await assertFails(send('bob', 'Bob', 'w3', { words: Array.from({ length: 101 }, (_, i) => `w${i}`) }));
    await assertFails(send('bob', 'Bob', 'w4', { words: 'tournament' }));
  });

  it('lets anyone name up to 20 people, on text and photos', async () => {
    await assertSucceeds(send('bob', 'Bob', 'n1', { mentions: ['alice'] }));
    await assertSucceeds(send('alice', 'Alice', 'n2', { mentions: Array.from({ length: 20 }, (_, i) => `u${i}`) }));
    const photo = { path: 'groups/teamA/messages/n6/0.jpg', width: 10, height: 10 };
    await assertSucceeds(send('bob', 'Bob', 'n6', { type: 'image', attachments: [photo], mentions: ['alice'] }));
  });

  it('takes the names of the people it names, and only theirs', async () => {
    await assertSucceeds(send('bob', 'Bob', 'mn1', { mentions: ['alice'], mentionNames: { alice: 'Alice' } }));
    await assertFails(send('bob', 'Bob', 'mn2', { mentions: ['alice'], mentionNames: { carol: 'Carol' } }));
    await assertFails(send('bob', 'Bob', 'mn3', { mentionNames: { alice: 'Alice' } }));
    await assertFails(send('bob', 'Bob', 'mn4', { mentions: ['alice'], mentionNames: ['Alice'] }));
  });

  it('refuses more than 20, and a list that is not a list', async () => {
    await assertFails(send('bob', 'Bob', 'n3', { mentions: Array.from({ length: 21 }, (_, i) => `u${i}`) }));
    await assertFails(send('bob', 'Bob', 'n4', { mentions: 'alice' }));
  });

  it('keeps @everyone for admins', async () => {
    await assertFails(send('bob', 'Bob', 'e1', { mentionsEveryone: true }));
    await assertSucceeds(send('bob', 'Bob', 'e2', { mentionsEveryone: false }));
    await assertSucceeds(send('alice', 'Alice', 'e3', { mentionsEveryone: true }));
    await assertFails(send('alice', 'Alice', 'e4', { mentionsEveryone: 'yes' }));
  });

  it('keeps announcements for admins, as text', async () => {
    await assertFails(send('bob', 'Bob', 'a1', { announcement: true }));
    await assertSucceeds(send('alice', 'Alice', 'a2', { announcement: true }));
    const photo = { path: 'groups/teamA/messages/a3/0.jpg', width: 10, height: 10 };
    await assertFails(send('alice', 'Alice', 'a3', { announcement: true, type: 'image', attachments: [photo] }));
    await assertFails(send('alice', 'Alice', 'a4', { announcement: 1 }));
  });

  it('lets a super admin on the team use @everyone and announcements (§3)', async () => {
    const root = env.authenticatedContext('bob', { superAdmin: true }).firestore();
    await assertSucceeds(send('bob', 'Bob', 's1', { mentionsEveryone: true }, root));
    await assertSucceeds(send('bob', 'Bob', 's2', { announcement: true }, root));
  });

  it("leaves a team's pins to pinMessage: not even admins write them", async () => {
    await assertFails(as('alice').doc('groups/teamA').update({ pinnedMessageIds: ['m1'] }));
    await assertFails(as('bob').doc('messages/m1').update({ pinnedAt: now() }));
  });
});

describe("the one reminder to who hasn't seen a message (#50)", () => {
  it('leaves when it was sent and who sent it to remindUnseen: not even admins or the author write them', async () => {
    for (const fields of [{ seenReminderAt: now() }, { seenReminderBy: 'alice' }]) {
      await assertFails(as('alice').doc('messages/m1').update(fields));
      await assertFails(as('alice').doc('messages/m1').update({ text: 'x', editedAt: now(), ...fields }));
      await assertFails(as('bob').doc('messages/m1').update(fields));
    }
  });

  it('never takes a message sent as already reminded', async () => {
    const send = (extra: object) => {
      const db = as('bob');
      const batch = db.batch();
      batch.set(db.doc('messages/new1'), {
        groupId: 'teamA', authorId: 'bob', authorName: 'Bob', authorPhotoPath: null,
        type: 'text', text: 'Hi', createdAt: now(), ...extra,
      });
      batch.update(db.doc('groupMembers/teamA_bob'), { lastPostedAt: now(), lastPostedMessageId: 'new1' });
      return batch.commit();
    };
    await assertFails(send({ seenReminderAt: now() }));
    await assertFails(send({ seenReminderBy: 'bob' }));
    await assertSucceeds(send({}));
  });
});

describe('hidden messages (#190)', () => {
  const dropped = firebase.firestore.FieldValue.delete();
  beforeEach(async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('messages/h1').set({
        groupId: 'teamA', authorId: 'bob', type: 'event', eventId: 'e1', reminder: true, text: 'Practice',
        reactions: {}, hidden: true, hiddenAt: ts('2026-05-01T00:00:00Z'),
      }),
    );
  });

  it("leaves hiding, showing, and a reminder card's time to hide to Functions: not even admins write them", async () => {
    for (const fields of [
      { hidden: true },
      { hiddenAt: now() },
      { hiddenBy: 'alice' },
      { hideAt: null },
      { hideAt: ts('2030-01-01T00:00:00Z') },
    ]) {
      await assertFails(as('alice').doc('messages/m1').update(fields));
      // Nor with an edit of its author's own text.
      await assertFails(as('alice').doc('messages/m1').update({ text: 'x', editedAt: now(), ...fields }));
    }
    for (const fields of [{ hidden: dropped }, { hiddenAt: dropped }, { hideAt: ts('2030-01-01T00:00:00Z') }]) {
      await assertFails(as('alice').doc('messages/h1').update(fields));
      await assertFails(as('bob').doc('messages/h1').update(fields));
    }
  });

  it('never takes a message sent hidden, or timed to hide', async () => {
    const send = (extra: object) => {
      const db = as('bob');
      const batch = db.batch();
      batch.set(db.doc('messages/new1'), {
        groupId: 'teamA', authorId: 'bob', authorName: 'Bob', authorPhotoPath: null,
        type: 'text', text: 'Hi', createdAt: now(), ...extra,
      });
      batch.update(db.doc('groupMembers/teamA_bob'), { lastPostedAt: now(), lastPostedMessageId: 'new1' });
      return batch.commit();
    };
    await assertFails(send({ hidden: true }));
    await assertFails(send({ hideAt: null }));
    await assertSucceeds(send({}));
  });

  it('still reads a hidden message, and still takes its reactions: the app leaves it out for members', async () => {
    await assertSucceeds(as('bob').doc('messages/h1').get());
    await assertSucceeds(as('alice').doc('messages/h1').get());
    await assertSucceeds(as('alice').doc('messages/h1').update({ 'reactions.alice': 'like' }));
  });
});

describe('posted plays (BOARD-5)', () => {
  /** Posts a play's picture as bob, a while after his last message, with [extra]. */
  const post = async (id: string, extra: object) => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await db.doc('groupMembers/teamA_bob').update({ lastPostedAt: ts('2026-01-01T00:00:00Z') });
      await db.doc('plays/relay').set({ groupId: 'teamA', title: 'Relay' });
      await db.doc('plays/corner').set({ groupId: 'teamB', title: 'Corner' });
    });
    const db = as('bob');
    const batch = db.batch();
    batch.set(db.doc(`messages/${id}`), {
      groupId: 'teamA', authorId: 'bob', authorName: 'Bob', authorPhotoPath: null,
      type: 'image', text: 'Relay', createdAt: now(),
      attachments: [{ path: `groups/teamA/messages/${id}/0.jpg`, width: 10, height: 10 }],
      ...extra,
    });
    batch.update(db.doc('groupMembers/teamA_bob'), { lastPostedAt: now(), lastPostedMessageId: id });
    return batch.commit();
  };

  it("lets a member post a picture that opens one of the team's plays", async () => {
    await assertSucceeds(post('pp1', { playId: 'relay' }));
  });

  it("refuses another team's play, a missing one, a link on text, and an ID that isn't text", async () => {
    await assertFails(post('pp2', { playId: 'corner' }));
    await assertFails(post('pp3', { playId: 'gone' }));
    await assertFails(post('pp4', { playId: 'relay', type: 'text', attachments: [] }));
    await assertFails(post('pp5', { playId: 7 }));
  });
});

describe('reactions (CHAT-6)', () => {
  it('lets a member set and clear only their own reaction', async () => {
    const db = as('bob');
    await assertSucceeds(db.doc('messages/m1').update({ 'reactions.bob': 'love' }));
    await assertSucceeds(db.doc('messages/m1').update({ 'reactions.bob': firebase.firestore.FieldValue.delete() }));
    await assertFails(db.doc('messages/m1').update({ 'reactions.alice': 'like' }));
    await assertFails(db.doc('messages/m1').update({ text: 'edited by bob' }));
  });

  it('allows all 16 reactions on every team, and nothing else', async () => {
    for (const r of reactionValues) {
      await assertSucceeds(as('bob').doc('messages/m1').update({ 'reactions.bob': r }));
    }
    await assertSucceeds(as('dan').doc('messages/m2').update({ 'reactions.dan': 'trophy' }));
    await assertSucceeds(as('carol').doc('messages/m2').update({ 'reactions.carol': 'basketball' }));
    await assertFails(as('bob').doc('messages/m1').update({ 'reactions.bob': 'skull' }));
    await assertFails(as('bob').doc('messages/m2').update({ 'reactions.bob': 'like' }));
  });
});

describe('editing messages (CHAT-15)', () => {
  const edit = (uid: string, id: string, text = 'Edited') =>
    as(uid).doc(`messages/${id}`).update({ text, editedAt: now() });

  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await db.doc('messages/gone').set({
        groupId: 'teamA', authorId: 'alice', type: 'text', text: '', reactions: {},
        deletedAt: ts('2026-05-01T00:00:00Z'),
      });
      await db.doc('messages/pic').set({
        groupId: 'teamA', authorId: 'bob', type: 'image', text: 'Team pic', reactions: {},
        attachments: [{ path: 'groups/teamA/messages/pic/0.jpg' }],
      });
      // An admin removed every photo in Media (STORE-5); the caption stayed.
      await db.doc('messages/bare').set({
        groupId: 'teamA', authorId: 'bob', type: 'image', text: 'Team pic', reactions: {}, attachments: [],
      });
    });
  });

  it('lets authors edit the text of their own messages on every team', async () => {
    await assertSucceeds(edit('alice', 'm1'));
    await assertSucceeds(edit('carol', 'm2'));
    await assertSucceeds(edit('bob', 'pic', ''));
  });

  it('refuses other people, deleted messages, other fields, and backdated edits', async () => {
    await assertFails(edit('bob', 'm1'));
    await assertFails(edit('carol', 'm1'));
    await assertFails(edit('alice', 'gone'));
    await assertFails(edit('alice', 'm1', 'x'.repeat(4001)));
    await assertFails(as('alice').doc('messages/m1').update({ text: 'x', editedAt: ts('2020-01-01T00:00:00Z') }));
    await assertFails(as('alice').doc('messages/m1').update({ text: 'x', editedAt: now(), authorName: 'Boss' }));
  });

  it('never empties a message with no photos', async () => {
    await assertFails(edit('alice', 'm1', ''));
    await assertFails(edit('bob', 'bare', ''));
  });

  it('takes the new text\'s search words with it, up to 100 (CHAT-20)', async () => {
    const msg = as('alice').doc('messages/m1');
    await assertSucceeds(msg.update({ text: 'Tournament moved', words: ['tournament', 'moved'], editedAt: now() }));
    await assertSucceeds(msg.update({ text: 'Moved', words: firebase.firestore.FieldValue.delete(), editedAt: now() }));
    await assertFails(
      msg.update({ text: 'x', words: Array.from({ length: 101 }, (_, i) => `w${i}`), editedAt: now() }),
    );
    // Only the author's own.
    await assertFails(as('bob').doc('messages/m1').update({ text: 'x', words: ['x'], editedAt: now() }));
  });
});

describe('chat look (CHAT-18)', () => {
  const look = (uid: string, g: string, theme: object) => as(uid).doc(`groups/${g}`).update({ chatTheme: theme });
  const good = { bubbleColor: '#0F8A5F', background: 'pattern', backgroundPath: null };

  it("lets every team's admins set it", async () => {
    await assertSucceeds(look('alice', 'teamA', good));
    await assertSucceeds(look('carol', 'teamB', { bubbleColor: null, background: 'photo', backgroundPath: 'groups/teamB/theme/1.jpg' }));
  });

  it('refuses members, other teams, and bad values', async () => {
    await assertFails(look('bob', 'teamA', good));
    await assertFails(look('dan', 'teamB', good));
    await assertFails(look('alice', 'teamB', good));
    await assertFails(look('alice', 'teamA', { ...good, bubbleColor: '#FFFFFF' }));
    await assertFails(look('alice', 'teamA', { ...good, bubbleColor: 'Team' }));
    await assertFails(look('alice', 'teamA', { ...good, background: 'video' }));
    await assertFails(look('alice', 'teamA', { ...good, backgroundPath: 'groups/teamB/theme/1.jpg' }));
    await assertFails(look('alice', 'teamA', { ...good, extra: true }));
  });

  // The rules list the palette by hand; this keeps them in step with
  // shared/constants.json (TEAM-1).
  it('accepts every palette color as the team color and the bubble color', async () => {
    for (const color of TEAM_COLORS) {
      await assertSucceeds(look('alice', 'teamA', { ...good, bubbleColor: color }));
      await assertSucceeds(as('alice').doc('groups/teamA').update({ color }));
    }
    // And every Gumdrop candy as the bubble color (CHAT-18).
    for (const color of CHAT_CANDY_COLORS) {
      await assertSucceeds(look('alice', 'teamA', { ...good, bubbleColor: color }));
    }
    // And "Team color", which follows the team's color as it changes (#34).
    await assertSucceeds(look('alice', 'teamA', { ...good, bubbleColor: 'team' }));
    // A retired color (TEAM-5) still validates, so an old team can save
    // its other fields.
    for (const color of Object.keys(RETIRED_TEAM_COLORS)) {
      await assertSucceeds(look('alice', 'teamA', { ...good, bubbleColor: color }));
      await assertSucceeds(as('alice').doc('groups/teamA').update({ color }));
      await assertSucceeds(as('alice').doc('groups/teamA').update({ description: 'Still here' }));
    }
  });
});

describe('one RSVP per event and participant', () => {
  const rsvp = (db: Db, eventId: string, participantType: string, participantId: string, uid: string, status: string) =>
    db.doc(`rsvps/${eventId}_${participantId}`).set({
      eventId,
      groupId: eventId === 'eB' ? 'teamB' : 'teamA',
      participantType,
      participantId,
      participantName: participantId,
      eventStartAt: ts('2030-06-01T18:00:00Z'),
      status,
      guests: 0,
      respondedBy: uid,
      updatedAt: now(),
    });

  /** teamA's coaches RSVP too (#199), and bob is one of them. */
  const bobCoaches = () =>
    env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('groups/teamA').update({ coachesRsvp: true, coachesRsvpSince: ts('2026-12-01T00:00:00Z') });
      await ctx.firestore().doc('groupMembers/teamA_bob').update({ coach: true });
    });

  it('lets a coach answer for themselves only, where coaches RSVP too (#199)', async () => {
    // Not until the team asks its coaches.
    await assertFails(rsvp(as('bob'), 'eA', 'member', 'bob', 'bob', 'going'));
    await bobCoaches();
    await assertSucceeds(rsvp(as('bob'), 'eA', 'member', 'bob', 'bob', 'going'));
    await assertFails(rsvp(as('bob'), 'eA', 'member', 'alice', 'bob', 'going'));
  });

  it('lets admins answer for a coach', async () => {
    await assertFails(rsvp(as('alice'), 'eA', 'member', 'bob', 'alice', 'maybe'));
    await bobCoaches();
    await assertSucceeds(rsvp(as('alice'), 'eA', 'member', 'bob', 'alice', 'maybe'));
  });

  it('has both guardians write the same record, latest answer winning', async () => {
    await assertSucceeds(rsvp(as('dan'), 'eB', 'player', 'emma', 'dan', 'going'));
    await assertSucceeds(rsvp(as('erin'), 'eB', 'player', 'emma', 'erin', 'not_going'));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const docs = await ctx.firestore().collection('rsvps').where('eventId', '==', 'eB').get();
      if (docs.size !== 1) throw new Error(`expected 1 RSVP, found ${docs.size}`);
      const d = docs.docs[0].data();
      if (d.status !== 'not_going' || d.respondedBy !== 'erin') throw new Error('latest answer should win');
    });
  });

  it('rejects a parent who is not the player’s guardian', async () => {
    await assertFails(rsvp(as('frank'), 'eB', 'player', 'emma', 'frank', 'going'));
  });

  it("lets a team admin answer for a player", async () => {
    await assertSucceeds(rsvp(as('carol'), 'eB', 'player', 'emma', 'carol', 'maybe'));
  });

  it('rejects a mismatched document ID', async () => {
    const db = as('dan');
    await assertFails(db.doc('rsvps/eB_dan').set({
      eventId: 'eB', groupId: 'teamB', participantType: 'player', participantId: 'emma',
      participantName: 'Emma', eventStartAt: ts('2030-06-01T18:00:00Z'), status: 'going',
      guests: 0, respondedBy: 'dan', updatedAt: now(),
    }));
  });

  it('on a team only players have answers, and its coaches when they RSVP too (PLAYER-6, #199)', async () => {
    // teamB never turned Coaches RSVP too on: no adult answers for themselves, and no admin for them.
    await assertFails(rsvp(as('carol'), 'eB', 'member', 'carol', 'carol', 'going'));
    await assertFails(rsvp(as('dan'), 'eB', 'member', 'dan', 'dan', 'going'));
    await assertFails(rsvp(as('carol'), 'eB', 'member', 'frank', 'carol', 'going'));
    await assertFails(rsvp(as('frank'), 'eB', 'member', 'dan', 'frank', 'going'));
    // On, with frank marked Coach: frank, and carol for him; still not the others.
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('groups/teamB').update({ coachesRsvp: true, coachesRsvpSince: ts('2026-12-01T00:00:00Z') });
      await ctx.firestore().doc('groupMembers/teamB_frank').update({ coach: true });
    });
    await assertSucceeds(rsvp(as('frank'), 'eB', 'member', 'frank', 'frank', 'going'));
    await assertSucceeds(rsvp(as('carol'), 'eB', 'member', 'frank', 'carol', 'maybe'));
    await assertFails(rsvp(as('carol'), 'eB', 'member', 'carol', 'carol', 'going'));
    await assertFails(rsvp(as('dan'), 'eB', 'member', 'dan', 'dan', 'going'));
    await assertFails(rsvp(as('frank'), 'eB', 'member', 'dan', 'frank', 'going'));
  });

  it("takes player answers on an old 'members' event (rsvpFor is ignored)", async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('players/ace').set({ groupId: 'teamA', displayName: 'Ace', displayNameLower: 'ace' }),
    );
    await assertSucceeds(rsvp(as('alice'), 'eA', 'player', 'ace', 'alice', 'going'));
    await assertFails(rsvp(as('bob'), 'eA', 'player', 'ace', 'bob', 'going'));
  });

  it('rejects answers given in someone else’s name', async () => {
    await assertFails(rsvp(as('dan'), 'eB', 'player', 'emma', 'erin', 'going'));
  });

  it('closes RSVPs after the deadline, except for admins', async () => {
    await bobCoaches();
    await assertFails(rsvp(as('bob'), 'eLate', 'member', 'bob', 'bob', 'going'));
    await assertSucceeds(rsvp(as('alice'), 'eLate', 'member', 'bob', 'alice', 'going'));
  });

  it('blocks other teams from answering', async () => {
    await assertFails(rsvp(as('bob'), 'eB', 'player', 'emma', 'bob', 'going'));
  });
});

describe('a team or a basic group (TEAM-1, TEAM-14)', () => {
  it('a group keeps its kind, and has no sport to set', async () => {
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ kind: 'group', sport: 'other' }));
    await assertFails(as('alice').doc('groups/teamA').update({ sport: 'soccer', updatedAt: now() }));
    await assertFails(as('alice').doc('groups/teamA').update({ kind: 'team', updatedAt: now() }));
    await assertSucceeds(as('alice').doc('groups/teamA').update({ name: 'Book club', nameLower: 'book club', updatedAt: now() }));
  });
});

describe('one team type (TEAM-1)', () => {
  it('has no type to switch: admins set neither teamType nor kind', async () => {
    await assertFails(as('alice').doc('groups/teamA').update({ teamType: 'youth', updatedAt: now() }));
    await assertFails(as('alice').doc('groups/teamA').update({ kind: 'group', updatedAt: now() }));
    await assertFails(as('bob').doc('groups/teamA').update({ teamType: 'youth' }));
  });

  it("still lets admins edit an old team that says teamType, which stays as it is", async () => {
    await assertSucceeds(as('carol').doc('groups/teamB').update({ name: 'Lightning', nameLower: 'lightning', updatedAt: now() }));
    await assertFails(as('carol').doc('groups/teamB').update({ teamType: 'adult', updatedAt: now() }));
  });
});

describe('cache and server-only fields', () => {
  it('rejects members editing team cache fields or other people’s memberships', async () => {
    await assertFails(as('alice').doc('groups/teamA').update({ memberCount: 99 }));
    await assertSucceeds(as('alice').doc('groups/teamA').update({ name: 'Thunder FC', nameLower: 'thunder fc' }));
    await assertFails(as('bob').doc('groups/teamA').update({ name: 'Bob’s team' }));
    await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ role: 'admin' }));
    await assertFails(as('bob').doc('groupMembers/teamA_alice').update({ lastReadAt: now() }));
    await assertSucceeds(as('bob').doc('groupMembers/teamA_bob').update({ lastReadAt: now() }));
  });

  it('validates team settings edits (TEAM-5)', async () => {
    const db = as('alice');
    await assertSucceeds(db.doc('groups/teamA').update({ name: 'Thunder FC', nameLower: 'thunder fc' }));
    await assertSucceeds(db.doc('groups/teamA').update({ 'settings.membersCanCreateEvents': true }));
    // Who sees the roster's people (TEAM-3): a yes or no, from admins.
    await assertSucceeds(db.doc('groups/teamA').update({ 'settings.membersCanSeePeople': false }));
    await assertFails(db.doc('groups/teamA').update({ 'settings.membersCanSeePeople': 'admins' }));
    await assertFails(as('bob').doc('groups/teamA').update({ 'settings.membersCanSeePeople': true }));
    // The language filter (SAFE-7): a yes or no, from admins.
    await assertSucceeds(db.doc('groups/teamA').update({ 'settings.filterLanguage': false }));
    await assertFails(db.doc('groups/teamA').update({ 'settings.filterLanguage': 'strict' }));
    await assertFails(as('bob').doc('groups/teamA').update({ 'settings.filterLanguage': true }));
    await assertSucceeds(db.doc('groups/teamA').update({ photoPath: 'groups/teamA/avatar/1.jpg' }));
    await assertFails(db.doc('groups/teamA').update({ name: 'Thunder FC', nameLower: 'other' }));
    await assertFails(db.doc('groups/teamA').update({ color: '#123456' }));
    await assertFails(db.doc('groups/teamA').update({ sport: 'chess' }));
    await assertFails(db.doc('groups/teamA').update({ 'settings.canDelete': true }));
    await assertFails(db.doc('groups/teamA').update({ photoPath: 'groups/teamB/avatar/1.jpg' }));
    // The team's time zone, which its new events start in (SCHED-9, #150):
    // an IANA ID.
    await assertSucceeds(db.doc('groups/teamA').update({ timeZone: 'America/Denver' }));
    for (const timeZone of ['', 'Mountain Time', '+05:00', 7, null]) {
      await assertFails(db.doc('groups/teamA').update({ timeZone }));
    }
  });

  it('keeps lastPostedAt at the request time', async () => {
    await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ lastPostedAt: ts('2020-01-01T00:00:00Z') }));
  });

  it('keeps invites and rate limits server-only', async () => {
    await assertFails(as('alice').doc('invites/K7XPM2QR').get());
    await assertFails(as('alice').doc('rateLimits/alice_send_1').set({ count: 0 }));
  });
});

describe("kids' privacy (PLAYER-10)", () => {
  const edit = { displayName: 'Emma R', displayNameLower: 'emma r', jerseyNumber: '8', position: 'Keeper' };

  it('lets a guardian or an admin edit name, number, position, and walk-up song', async () => {
    await assertSucceeds(as('dan').doc('players/emma').update(edit));
    await assertSucceeds(as('carol').doc('players/emma').update({ jerseyNumber: null }));
    // The walk-up song (PLAYER-2): up to 100 characters, or none.
    await assertSucceeds(as('dan').doc('players/emma').update({ walkUpSong: 'Thunderstruck, AC/DC' }));
    await assertSucceeds(as('carol').doc('players/emma').update({ walkUpSong: null }));
    await assertFails(as('dan').doc('players/emma').update({ walkUpSong: 'x'.repeat(101) }));
    await assertFails(as('dan').doc('players/emma').update({ walkUpSong: 7 }));
    await assertFails(as('frank').doc('players/emma').update({ walkUpSong: 'Jump Around' }));
  });

  it('blocks other parents and other teams', async () => {
    await assertFails(as('frank').doc('players/emma').update(edit));
    await assertFails(as('alice').doc('players/emma').update(edit));
  });

  it('never lets a player record hold more than a name, number, position, and walk-up song', async () => {
    await assertFails(as('dan').doc('players/emma').update({ birthdate: '2016-04-01' }));
    await assertFails(as('dan').doc('players/emma').update({ photoPath: 'x.jpg' }));
    await assertFails(as('dan').doc('players/emma').update({ jerseyNumber: '12345' }));
    await assertFails(as('dan').doc('players/emma').update({ displayName: '', displayNameLower: '' }));
    await assertFails(as('dan').doc('players/emma').update({ displayName: 'Emma', displayNameLower: 'someone else' }));
  });

  it('leaves creating players to Functions', async () => {
    await assertFails(as('carol').doc('players/new').set({ groupId: 'teamB', displayName: 'Liam', displayNameLower: 'liam' }));
  });
});

describe("a team's default color scheme (SET-2)", () => {
  const set = (uid: string, g: string, colorScheme: unknown) =>
    as(uid).doc(`groups/${g}`).update({ colorScheme, updatedAt: now() });

  it("lets every team's admins set it to one of the five, or none", async () => {
    for (const scheme of ['army', 'light', 'dark', 'navy', 'skyblue']) {
      await assertSucceeds(set('alice', 'teamA', scheme));
    }
    await assertSucceeds(set('carol', 'teamB', 'navy'));
    await assertSucceeds(set('alice', 'teamA', null));
    await assertSucceeds(
      as('alice').doc('groups/teamA').update({ colorScheme: firebase.firestore.FieldValue.delete() }),
    );
  });

  it('refuses members, other teams, and bad values', async () => {
    await assertFails(set('bob', 'teamA', 'navy'));
    await assertFails(set('dan', 'teamB', 'navy'));
    await assertFails(set('alice', 'teamB', 'navy'));
    for (const bad of ['olive', '', 'Navy', 1, true, { scheme: 'navy' }]) {
      await assertFails(set('alice', 'teamA', bad));
    }
    // Nor may a member take it away.
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ colorScheme: 'navy' }));
    await assertFails(set('bob', 'teamA', null));
    await assertFails(as('bob').doc('groups/teamA').update({ colorScheme: firebase.firestore.FieldValue.delete() }));
  });

  it('leaves a super admin who is not an admin to adminUpdateGroup', async () => {
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    await assertFails(root.doc('groups/teamA').update({ colorScheme: 'navy', updatedAt: now() }));
  });

  // #200, the owner 2026-12-20: "a list of themes that only a super admin
  // can see and allow super admins to make them available to teams
  // temporarily".
  it("a special edition scheme is never a team's own default, and only the server turns one on or off (#200)", async () => {
    for (const scheme of specialSchemeValues) await assertFails(set('alice', 'teamA', scheme));
    const special = (scheme: string) => ({ scheme, since: now(), by: 'alice' });
    // Not its owner, a member, or a super admin from a client: the admin callable's setSpecialScheme.
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    for (const db of [as('alice'), as('bob'), root]) {
      await assertFails(db.doc('groups/teamA').update({ specialScheme: special('uglysweatergreen'), updatedAt: now() }));
      await assertFails(db.doc('groups/teamA').update({ specialScheme: 'uglysweatergreen', updatedAt: now() }));
    }
    // Nor, once one is on, change it or take it away.
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ colorScheme: 'navy', specialScheme: special('uglysweatergreen') }),
    );
    for (const db of [as('alice'), as('bob'), root]) {
      await assertFails(db.doc('groups/teamA').update({ specialScheme: firebase.firestore.FieldValue.delete(), updatedAt: now() }));
      await assertFails(db.doc('groups/teamA').update({ specialScheme: null, updatedAt: now() }));
      await assertFails(db.doc('groups/teamA').update({ 'specialScheme.since': now(), updatedAt: now() }));
      await assertFails(db.doc('groups/teamA').update({ 'specialScheme.scheme': 'navy', updatedAt: now() }));
    }
    // The team's own default still changes under it, and every member reads the team with it.
    await assertSucceeds(set('alice', 'teamA', 'sky'));
    await assertSucceeds(set('alice', 'teamA', null));
    await assertSucceeds(as('bob').doc('groups/teamA').get());
  });

  it('is read-only on an archived team', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertFails(set('alice', 'teamA', 'navy'));
  });
});

describe("where new members' team notifications start (TEAM-5, NOTIF-3)", () => {
  const set = (uid: string, g: string, level: unknown) =>
    as(uid).doc(`groups/${g}`).update({ newMemberNotificationLevel: level, updatedAt: now() });

  it("lets every team's admins pick one of the three levels", async () => {
    for (const level of ['all', 'important', 'none']) {
      await assertSucceeds(set('alice', 'teamA', level));
    }
    await assertSucceeds(set('carol', 'teamB', 'none'));
    // Taking it away leaves All activity.
    await assertSucceeds(
      as('alice').doc('groups/teamA').update({ newMemberNotificationLevel: firebase.firestore.FieldValue.delete() }),
    );
    // Other edits still save with one picked.
    await assertSucceeds(set('alice', 'teamA', 'important'));
    await assertSucceeds(as('alice').doc('groups/teamA').update({ description: 'Spring', updatedAt: now() }));
  });

  it('refuses members, other teams, and bad values', async () => {
    await assertFails(set('bob', 'teamA', 'none'));
    await assertFails(set('dan', 'teamB', 'none'));
    await assertFails(set('alice', 'teamB', 'none'));
    for (const bad of ['off', '', 'None', null, 1, true, ['none'], { level: 'none' }]) {
      await assertFails(set('alice', 'teamA', bad));
    }
  });

  it('leaves a super admin who is not an admin to adminUpdateGroup', async () => {
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    await assertFails(root.doc('groups/teamA').update({ newMemberNotificationLevel: 'none', updatedAt: now() }));
  });

  it('is read-only on an archived team', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertFails(set('alice', 'teamA', 'none'));
  });
});

describe("how close to an event a player's Can't go tells the coaches (#197)", () => {
  const set = (uid: string, g: string, hours: unknown) =>
    as(uid).doc(`groups/${g}`).update({ notGoingAlertHours: hours, updatedAt: now() });

  it("lets every team's admins pick 12, 24 or 48 hours, or any time (0)", async () => {
    for (const hours of [12, 48, 0, 24]) await assertSucceeds(set('alice', 'teamA', hours));
    await assertSucceeds(set('carol', 'teamB', 48));
    await assertSucceeds(as('alice').doc('groups/teamA').update({ description: 'Spring', updatedAt: now() }));
  });

  it('refuses members, other teams, and anything that is not one of the choices', async () => {
    await assertFails(set('bob', 'teamA', 12));
    await assertFails(set('dan', 'teamB', 12));
    await assertFails(set('alice', 'teamB', 12));
    for (const bad of [6, 36, 72, -1, 12.5, '24', true, null, [24], { hours: 24 }]) await assertFails(set('alice', 'teamA', bad));
    // Not in settings, which older builds write whole.
    await assertFails(as('alice').doc('groups/teamA').update({ 'settings.notGoingAlertHours': 12, updatedAt: now() }));
  });

  it('leaves a super admin who is not an admin to adminUpdateGroup', async () => {
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    await assertFails(root.doc('groups/teamA').update({ notGoingAlertHours: 12, updatedAt: now() }));
  });

  it('is read-only on an archived team', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertFails(set('alice', 'teamA', 12));
  });
});

// #201, the owner 2026-12-20: "I want tiers of plans that are assigned to
// teams ... I dont want any mention of there being tiers anywhere in the
// public facing site or to anyone that isn't a super admin."
describe("a team's plan (#201)", () => {
  it('no client sets it, takes it away or changes it: only the server, for a super admin', async () => {
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    for (const db of [as('alice'), as('bob'), as('carol'), root]) {
      for (const plan of ['premium', 'pro', 'free', null]) {
        await assertFails(db.doc('groups/teamA').update({ plan, updatedAt: now() }));
      }
    }
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ plan: 'premium' }));
    for (const db of [as('alice'), as('bob'), root]) {
      await assertFails(db.doc('groups/teamA').update({ plan: 'pro', updatedAt: now() }));
      await assertFails(db.doc('groups/teamA').update({ plan: firebase.firestore.FieldValue.delete(), updatedAt: now() }));
    }
    // The team's own settings still save beside it, and every member reads the team.
    await assertSucceeds(as('alice').doc('groups/teamA').update({ description: 'Spring', updatedAt: now() }));
    await assertSucceeds(as('bob').doc('groups/teamA').get());
  });
});

// #202, the owner 2026-12-20: "When a team is a premium tier team they get
// the option to enable 'Pester mode'".
describe('Pester mode turned on or off (#202, TEAM-5)', () => {
  const premium = () =>
    env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ plan: 'premium' }));
  const set = (uid: string, fields: object, g = 'teamA') => as(uid).doc(`groups/${g}`).update({ ...fields, updatedAt: now() });

  it("lets a Premium team's admins turn it on and off and pick its days and hours", async () => {
    await premium();
    await assertSucceeds(set('alice', { pesterMode: true }));
    await assertSucceeds(set('alice', { pesterDays: 7, pesterHours: 1 }));
    for (const days of [1, 2, 3, 5, 7]) await assertSucceeds(set('alice', { pesterDays: days }));
    // Up to 24 hours (#207).
    for (const hours of [1, 2, 3, 4, 6, 8, 12, 24]) await assertSucceeds(set('alice', { pesterHours: hours }));
    await assertSucceeds(set('alice', { pesterMode: false }));
    // Its times are kept while it's off, and can be changed then too.
    await assertSucceeds(set('alice', { pesterDays: 2 }));
  });

  it('a team on Free or Pro cannot turn it on or set its times, and can always turn it off', async () => {
    for (const plan of [null, 'pro', 'free', 'Premium']) {
      await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ plan }));
      await assertFails(set('alice', { pesterMode: true }));
      await assertFails(set('alice', { pesterDays: 3 }));
      await assertFails(set('alice', { pesterHours: 3 }));
      await assertSucceeds(set('alice', { pesterMode: false }));
    }
  });

  // #205: what each plan has is config/app.plans, which super admins change.
  it("follows what each plan has: a plan given it lets its teams' admins turn it on, and one without refuses", async () => {
    const plans = (saved: unknown) =>
      env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('config/app').set({ plans: saved }));
    const plan = (p: unknown) => env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ plan: p }));
    await plan('pro');
    await assertFails(set('alice', { pesterMode: true }));
    await plans({ pro: { pesterMode: true } });
    await assertSucceeds(set('alice', { pesterMode: true }));
    await assertSucceeds(set('alice', { pesterDays: 5, pesterHours: 2 }));
    // A team with no plan, or one the rules don't know, is on Free.
    for (const p of [firebase.firestore.FieldValue.delete(), 'gold']) {
      await plan(p);
      await assertFails(set('alice', { pesterHours: 3 }));
    }
    await plans({ free: { pesterMode: true } });
    await assertSucceeds(set('alice', { pesterHours: 3 }));
    // Premium without it refuses, and turning it off is always allowed.
    await plan('premium');
    await plans({ premium: { pesterMode: false } });
    await assertSucceeds(set('alice', { pesterMode: false }));
    await assertFails(set('alice', { pesterMode: true }));
    await assertFails(set('alice', { pesterDays: 2 }));
    // Anything but true or false there is as it ships: Premium has it.
    await plans({ premium: { pesterMode: 'no', playersMax: 30 } });
    await assertSucceeds(set('alice', { pesterMode: true }));
    await plans({ pro: { specialSchemes: true } });
    await assertSucceeds(set('alice', { pesterDays: 7 }));
  });

  it('refuses members, other teams, a super admin from a client, and anything but the choices', async () => {
    await premium();
    await assertFails(set('bob', { pesterMode: true }));
    await assertFails(set('carol', { pesterMode: true }));
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    await assertFails(root.doc('groups/teamA').update({ pesterMode: true, updatedAt: now() }));
    for (const bad of ['true', 1, null, [true]]) await assertFails(set('alice', { pesterMode: bad }));
    for (const bad of [0, 4, 6, 14, '3', null, 2.5]) await assertFails(set('alice', { pesterDays: bad }));
    for (const bad of [0, 5, 10, 25, 48, '3', null]) await assertFails(set('alice', { pesterHours: bad }));
    // Not in settings, which older builds write whole.
    await assertFails(set('alice', { 'settings.pesterMode': true }));
  });

  it("isn't a basic group's, and is read-only on an archived team", async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ plan: 'premium', kind: 'group', sport: 'other' }),
    );
    await assertFails(set('alice', { pesterMode: true }));
    await assertFails(set('alice', { pesterDays: 3 }));
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ kind: 'team', archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertFails(set('alice', { pesterMode: true }));
  });
});

describe('Coaches RSVP too turned on or off (#199, TEAM-5)', () => {
  const set = (uid: string, g: string, on: unknown, extra: object = {}) =>
    as(uid).doc(`groups/${g}`).update({ coachesRsvp: on, updatedAt: now(), ...extra });
  const sinceOf = async (g: string) => {
    let at: unknown;
    await env.withSecurityRulesDisabled(async (ctx) => {
      at = (await ctx.firestore().doc(`groups/${g}`).get()).get('coachesRsvpSince');
    });
    return at as firebase.firestore.Timestamp | undefined;
  };

  it("lets a team's admins turn it on with the time it was first turned on, then off and on again with that time kept", async () => {
    // On for the first time needs the time, as the write's own.
    await assertFails(set('alice', 'teamA', true));
    await assertFails(set('alice', 'teamA', true, { coachesRsvpSince: ts('2026-01-01T00:00:00Z') }));
    await assertSucceeds(set('alice', 'teamA', true, { coachesRsvpSince: now() }));
    const first = await sinceOf('teamA');
    if (!first) throw new Error('coachesRsvpSince should be set');
    // Off and on again: the time stays, and can't be moved or taken off.
    await assertSucceeds(set('alice', 'teamA', false));
    await assertSucceeds(set('alice', 'teamA', true));
    await assertFails(set('alice', 'teamA', true, { coachesRsvpSince: now() }));
    await assertFails(set('alice', 'teamA', false, { coachesRsvpSince: now() }));
    await assertFails(as('alice').doc('groups/teamA').update({ coachesRsvpSince: now(), updatedAt: now() }));
    await assertFails(
      as('alice').doc('groups/teamA').update({ coachesRsvpSince: firebase.firestore.FieldValue.delete(), updatedAt: now() }),
    );
    const after = await sinceOf('teamA');
    if (!after || !after.isEqual(first)) throw new Error('coachesRsvpSince should not move');
    // Another team's admins, theirs (an old doc with no kind is a team).
    await assertSucceeds(set('carol', 'teamB', true, { coachesRsvpSince: now() }));
    // Other settings still save beside it.
    await assertSucceeds(as('alice').doc('groups/teamA').update({ description: 'Spring', updatedAt: now() }));
  });

  it('takes off before it was ever on, with no time', async () => {
    await assertSucceeds(set('alice', 'teamA', false));
    // The time is only set as it's turned on.
    await assertFails(set('alice', 'teamA', false, { coachesRsvpSince: now() }));
    await assertFails(as('alice').doc('groups/teamA').update({ coachesRsvpSince: now(), updatedAt: now() }));
  });

  it('refuses members, other teams, and anything that is not true or false', async () => {
    await assertFails(set('bob', 'teamA', true, { coachesRsvpSince: now() }));
    await assertFails(set('dan', 'teamB', true, { coachesRsvpSince: now() }));
    await assertFails(set('alice', 'teamB', true, { coachesRsvpSince: now() }));
    for (const bad of ['true', 1, 0, null, [true], { on: true }]) {
      await assertFails(set('alice', 'teamA', bad, { coachesRsvpSince: now() }));
    }
    // Not in settings, which older builds write whole.
    await assertFails(as('alice').doc('groups/teamA').update({ 'settings.coachesRsvp': true, updatedAt: now() }));
  });

  it("isn't a basic group's: everyone there already answers for themselves (TEAM-14)", async () => {
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groups/teamA').update({ kind: 'group', sport: 'other' }));
    await assertFails(set('alice', 'teamA', true, { coachesRsvpSince: now() }));
    await assertFails(set('alice', 'teamA', false));
    await assertSucceeds(as('alice').doc('groups/teamA').update({ description: 'Readers', updatedAt: now() }));
  });

  it('leaves a super admin who is not an admin to adminUpdateGroup', async () => {
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    await assertFails(root.doc('groups/teamA').update({ coachesRsvp: true, coachesRsvpSince: now(), updatedAt: now() }));
  });

  it('is read-only on an archived team', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertFails(set('alice', 'teamA', true, { coachesRsvpSince: now() }));
  });
});

describe('Hide past event reminders turned on or off (#190)', () => {
  const set = (uid: string, g: string, on: unknown) =>
    as(uid).doc(`groups/${g}`).update({ hidePastReminders: on, updatedAt: now() });

  it("lets every team's admins turn it off and on", async () => {
    await assertSucceeds(set('alice', 'teamA', false));
    await assertSucceeds(set('alice', 'teamA', true));
    await assertSucceeds(set('carol', 'teamB', false));
    await assertSucceeds(as('alice').doc('groups/teamA').update({ description: 'Spring', updatedAt: now() }));
  });

  it('refuses members, other teams, values that are not true or false, and taking it away', async () => {
    await assertFails(set('bob', 'teamA', false));
    await assertFails(set('dan', 'teamB', false));
    await assertFails(set('alice', 'teamB', false));
    for (const bad of ['false', 0, null, [false], { on: false }]) await assertFails(set('alice', 'teamA', bad));
    await assertSucceeds(set('alice', 'teamA', false));
    await assertFails(
      as('alice').doc('groups/teamA').update({ hidePastReminders: firebase.firestore.FieldValue.delete(), updatedAt: now() }),
    );
    // Not in settings, which older builds write whole.
    await assertFails(as('alice').doc('groups/teamA').update({ 'settings.hidePastReminders': false, updatedAt: now() }));
    // lastHiddenAt is Functions'.
    await assertFails(as('alice').doc('groups/teamA').update({ lastHiddenAt: now(), updatedAt: now() }));
  });

  it('leaves a super admin who is not an admin to adminUpdateGroup', async () => {
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    await assertFails(root.doc('groups/teamA').update({ hidePastReminders: false, updatedAt: now() }));
  });

  it('is read-only on an archived team', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertFails(set('alice', 'teamA', false));
  });
});

describe('Dues and the ledger turned on or off (TEAM-17), and Fees for Dues (#241)', () => {
  const set = (uid: string, g: string, field: string, on: unknown) =>
    as(uid).doc(`groups/${g}`).update({ [field]: on, updatedAt: now() });
  const fields = ['duesEnabled', 'ledgerEnabled', 'duesAsFees'];

  it("lets every team's admins turn each on and off", async () => {
    for (const field of fields) {
      await assertSucceeds(set('alice', 'teamA', field, false));
      await assertSucceeds(set('alice', 'teamA', field, true));
      await assertSucceeds(set('carol', 'teamB', field, false));
    }
    // Both at once, and other edits still save with them set.
    await assertSucceeds(
      as('alice').doc('groups/teamA').update({ duesEnabled: false, ledgerEnabled: true, updatedAt: now() }),
    );
    await assertSucceeds(as('alice').doc('groups/teamA').update({ description: 'Spring', updatedAt: now() }));
  });

  it('refuses members, other teams, values that are not true or false, and taking one away', async () => {
    for (const field of fields) {
      await assertFails(set('bob', 'teamA', field, true));
      await assertFails(set('dan', 'teamB', field, true));
      await assertFails(set('alice', 'teamB', field, true));
      for (const bad of ['true', 1, 0, null, [true], { on: true }]) {
        await assertFails(set('alice', 'teamA', field, bad));
      }
      // Once set, it stays true or false.
      await assertSucceeds(set('alice', 'teamA', field, true));
      await assertFails(
        as('alice').doc('groups/teamA').update({ [field]: firebase.firestore.FieldValue.delete(), updatedAt: now() }),
      );
    }
    // Not in settings, which older builds write whole.
    await assertFails(
      as('alice')
        .doc('groups/teamA')
        .update({ 'settings.ledgerEnabled': true, updatedAt: now() }),
    );
    await assertFails(as('alice').doc('groups/teamA').update({ 'settings.duesAsFees': true, updatedAt: now() }));
  });

  it('leaves a super admin who is not an admin to adminUpdateGroup', async () => {
    const root = env.authenticatedContext('zed', { superAdmin: true }).firestore();
    await assertFails(root.doc('groups/teamA').update({ ledgerEnabled: true, updatedAt: now() }));
  });

  it('is read-only on an archived team', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    for (const field of fields) await assertFails(set('alice', 'teamA', field, true));
  });
});

describe('a member picks how a team looks to them (SET-2)', () => {
  it('takes their pick back by deleting it, so the team default reaches them', async () => {
    const db = as('bob');
    await assertSucceeds(db.doc('groupMembers/teamA_bob').update({ colorScheme: 'dark' }));
    await assertSucceeds(
      db.doc('groupMembers/teamA_bob').update({ colorScheme: firebase.firestore.FieldValue.delete() }),
    );
  });

  it('sets and clears their own color scheme, even on an archived team', async () => {
    const db = as('bob');
    for (const scheme of ['army', 'light', 'dark', 'navy', 'skyblue']) {
      await assertSucceeds(db.doc('groupMembers/teamA_bob').update({ colorScheme: scheme }));
    }
    await assertSucceeds(db.doc('groupMembers/teamA_bob').update({ colorScheme: null }));
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertSucceeds(db.doc('groupMembers/teamA_bob').update({ colorScheme: 'navy' }));
  });

  it('says which special edition scheme a pick was made over, by when it was turned on (#200)', async () => {
    const db = as('bob');
    const over = Date.UTC(2026, 11, 20, 15, 0, 0, 123);
    await assertSucceeds(db.doc('groupMembers/teamA_bob').update({ colorScheme: 'navy', colorSchemeOver: over }));
    // A pick with none on names none, and takes the old one away.
    await assertSucceeds(
      db.doc('groupMembers/teamA_bob').update({ colorScheme: 'sky', colorSchemeOver: firebase.firestore.FieldValue.delete() }),
    );
    await assertSucceeds(db.doc('groupMembers/teamA_bob').update({ colorScheme: 'navy', colorSchemeOver: over }));
    // Taking the pick back takes it too.
    await assertSucceeds(
      db.doc('groupMembers/teamA_bob').update({
        colorScheme: firebase.firestore.FieldValue.delete(),
        colorSchemeOver: firebase.firestore.FieldValue.delete(),
      }),
    );
    // On an archived team too, as the pick is.
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertSucceeds(db.doc('groupMembers/teamA_bob').update({ colorScheme: 'dark', colorSchemeOver: over }));
    // A whole number of milliseconds, and nothing else.
    for (const bad of ['1766242800123', 1.5, true, null, now(), { ms: over }, [over]]) {
      await assertFails(db.doc('groupMembers/teamA_bob').update({ colorScheme: 'navy', colorSchemeOver: bad }));
    }
    // Nobody sets someone else's.
    await assertFails(as('alice').doc('groupMembers/teamA_bob').update({ colorSchemeOver: over }));
    await assertFails(as('alice').doc('groupMembers/teamA_bob').update({ colorScheme: 'navy', colorSchemeOver: over }));
  });

  it('nobody picks a special edition scheme (#200)', async () => {
    for (const scheme of specialSchemeValues) {
      await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ colorScheme: scheme }));
      await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ colorScheme: scheme, colorSchemeOver: 1 }));
    }
  });

  it("checks the value, and nobody sets someone else's", async () => {
    for (const bad of ['olive', '', 'Navy', 1]) {
      await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ colorScheme: bad }));
    }
    await assertFails(as('alice').doc('groupMembers/teamA_bob').update({ colorScheme: 'dark' }));
    // An admin can't take a member's pick back for them either.
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('groupMembers/teamA_bob').update({ colorScheme: 'dark' }));
    await assertFails(
      as('alice').doc('groupMembers/teamA_bob').update({ colorScheme: firebase.firestore.FieldValue.delete() }),
    );
  });

  it('leaves the icon color to Functions (SET-8)', async () => {
    await assertFails(as('bob').doc('groupMembers/teamA_bob').update({ avatarColor: 'mint' }));
  });
});

describe("an admin puts away their team's setup card (TEAM-1)", () => {
  it('saves it on their own membership, and only theirs', async () => {
    await assertSucceeds(as('alice').doc('groupMembers/teamA_alice').update({ setupClosed: true }));
    // Beside a read marker, as any of their own settings.
    await assertSucceeds(
      as('alice').doc('groupMembers/teamA_alice').update({ setupClosed: true, lastReadAt: ts('2026-01-01T00:00:00Z') }),
    );
    for (const bad of ['yes', 1, null]) {
      await assertFails(as('alice').doc('groupMembers/teamA_alice').update({ setupClosed: bad }));
    }
    await assertFails(as('bob').doc('groupMembers/teamA_alice').update({ setupClosed: true }));
  });
});

describe('a member says who they are here for without picking a player (PLAYER-3)', () => {
  const mine = () => as('bob').doc('groupMembers/teamA_bob');

  it('saves Not now, or a coach or another adult, and changes their mind', async () => {
    await assertSucceeds(mine().update({ hereFor: 'later' }));
    await assertSucceeds(mine().update({ hereFor: 'nobody' }));
    await assertSucceeds(mine().update({ hereFor: null }));
    await assertSucceeds(mine().update({ hereFor: firebase.firestore.FieldValue.delete() }));
  });

  it('on an archived team too, and beside their other settings', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      ctx.firestore().doc('groups/teamA').update({ archivedAt: ts('2026-05-01T00:00:00Z') }),
    );
    await assertSucceeds(mine().update({ hereFor: 'later', notificationLevel: 'important' }));
  });

  it("checks the value, and nobody sets someone else's", async () => {
    for (const bad of ['adult', '', 'Later', 1, true]) {
      await assertFails(mine().update({ hereFor: bad }));
    }
    // Not a team admin for a member, and not someone on another team.
    await assertFails(as('alice').doc('groupMembers/teamA_bob').update({ hereFor: 'nobody' }));
    await assertFails(as('carol').doc('groupMembers/teamA_bob').update({ hereFor: 'later' }));
  });

});
