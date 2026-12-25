// The notification pipeline end to end (ARCH §6.5, SPEC NOTIF-2, -3, -4,
// -10, -11): notify.send() and the chat hook against the Firestore
// emulator, with FCM faked. Covers who gets a push, who gets a center item,
// dedupe, and token cleanup. Run with:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import type { TokenMessage } from 'firebase-admin/messaging';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { eraseMessage, notifyNewMessage } from '../../src/chat/service.js';
import { onMessageCreated, onMessageUpdated } from '../../src/chat/triggers.js';
import { reportContent } from '../../src/safety/handlers.js';
import { removeMember, updateGroupMember } from '../../src/teams/handlers.js';
import {
  NOTIFY_GIVE_UP_MS,
  pruneDevices,
  pushRetry,
  removeDevices,
  removeTargetNotifications,
  removeTeamNotifications,
  retryDueNotifications,
  send,
  trySend,
  type NotifyInput,
} from '../../src/notify/service.js';
import { db } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';

// FCM stand-in: records every batch and answers by token. Tokens with
// "dead" are unknown to FCM, "badarg" are refused; allInvalid makes the
// whole batch fail the way a bad payload does. A token in `brief` fails
// with a passing error that many more times (#41); `down` makes the next
// that many calls throw, as when FCM can't be reached at all.
const fcm = vi.hoisted(() => ({
  batches: [] as TokenMessage[][],
  allInvalid: false,
  brief: new Map<string, number>(),
  down: 0,
}));
vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({
    sendEach: async (messages: TokenMessage[]) => {
      if (fcm.down > 0) {
        fcm.down--;
        throw new Error('fcm unavailable');
      }
      fcm.batches.push(messages);
      const responses = messages.map((m) => {
        const brief = fcm.brief.get(m.token) ?? 0;
        if (brief > 0) fcm.brief.set(m.token, brief - 1);
        const code = brief > 0
          ? 'messaging/server-unavailable'
          : fcm.allInvalid || m.token.includes('badarg')
          ? 'messaging/invalid-argument'
          : m.token.includes('dead')
            ? 'messaging/registration-token-not-registered'
            : null;
        return code ? { success: false, error: { code } } : { success: true, messageId: `id-${m.token}` };
      });
      const successCount = responses.filter((r) => r.success).length;
      return { responses, successCount, failureCount: responses.length - successCount };
    },
  }),
}));

const G = 'teamA';
const DAY = 86_400_000;
const pushed = () => fcm.batches.flat();
const pushes = () => pushed().map((m) => `${m.token}:${m.notification?.body}`).sort();
const pushedTokens = () => pushed().map((m) => m.token).sort();

interface Person {
  role?: 'owner' | 'admin' | 'member';
  level?: 'all' | 'important' | 'none';
  /** Mute ending this many ms from now (negative: already over). */
  mutedFor?: number;
  status?: 'active' | 'provisioned' | 'disabled';
  prefs?: Record<string, boolean>;
  device?: boolean;
}

async function person(uid: string, p: Person = {}, groupId = G): Promise<void> {
  await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).set({
    groupId,
    uid,
    role: p.role ?? 'member',
    displayName: uid,
    notificationLevel: p.level ?? 'all',
    mutedUntil: p.mutedFor === undefined ? null : Timestamp.fromMillis(Date.now() + p.mutedFor),
  });
  await db().collection(Collections.users).doc(uid).set({
    displayName: uid,
    status: p.status ?? 'active',
    notificationPrefs: p.prefs ?? {},
  });
  if (p.device !== false) await device(uid, `tok-${uid}`);
}

async function device(uid: string, token: string, updatedAt = Timestamp.now()): Promise<void> {
  await db().collection(Collections.devices).doc(`dev-${token}`).set({
    uid,
    token,
    platform: 'ios',
    appVersion: '1.0.0',
    updatedAt,
  });
}

async function exists(path: string): Promise<boolean> {
  return (await db().doc(path).get()).exists;
}

/** Who has a center item for [key], sorted. */
async function centerFor(key: string): Promise<string[]> {
  const snap = await db().collection(Collections.notifications).where('groupId', '==', G).get();
  return snap.docs
    .filter((d) => d.id === `${key}_${d.get('uid')}`)
    .map((d) => d.get('uid') as string)
    .sort();
}

const input = (over: Partial<NotifyInput>): NotifyInput => ({
  kind: 'message',
  groupId: G,
  recipients: { members: true },
  actor: { uid: 'alex', name: 'Alex' },
  target: { type: 'message', id: 'm1' },
  route: `/g/${G}/chat/m/m1`,
  params: {},
  body: 'Alex: Field 3 is open',
  dedupeKey: 'm1',
  ...over,
});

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
  fcm.batches.length = 0;
  fcm.allInvalid = false;
  fcm.brief.clear();
  fcm.down = 0;
  // Resends happen at once here (#41).
  pushRetry.sleep = async () => undefined;
  delete process.env.FUNCTIONS_EMULATOR;
  await db().collection(Collections.groups).doc(G).set({ name: 'Thunder' });
  await person('alex', { role: 'admin' });
});

describe('who gets a push (NOTIF-2, NOTIF-3, NOTIF-4)', () => {
  it('a message reaches members whose level, mute, account, and switch allow it', async () => {
    await person('sam');
    await person('old', { mutedFor: -60_000 }); // a mute that has ended
    await person('pat', { level: 'important' });
    await person('lee', { level: 'none' });
    await person('kim', { mutedFor: 3_600_000 });
    await person('kit', { mutedFor: Limits.mutedForeverMs - Date.now() }); // until unmuted
    await person('dee', { status: 'disabled' });
    await person('mo', { prefs: { messages: false } });
    await person('jo');
    await db().collection(Collections.userBlocks).doc('jo_alex').set({ uid: 'jo', blockedUid: 'alex' });
    await person('newbie', { status: 'provisioned', device: false });
    await person('outsider', {}, 'teamB'); // on another team

    const to = await send(input({}));

    expect(pushedTokens()).toEqual(['tok-old', 'tok-sam']);
    expect(to.sort()).toEqual(['newbie', 'old', 'sam']); // newbie has no device yet
    expect(await centerFor('m1')).toEqual([]); // plain messages have no center items
    const m = pushed()[0];
    expect(m.notification).toEqual({ title: 'Thunder', body: 'Alex: Field 3 is open' });
    expect(m.data).toEqual({ route: `/g/${G}/chat/m/m1`, groupId: G, kind: 'message', nkey: 'm1' });
    expect(m.android?.notification?.channelId).toBe('messages');
  });

  it('tells nobody about a team a super admin archived (#203), as for one that is gone', async () => {
    await person('sam');
    await db().collection(Collections.groups).doc(G).update({ hiddenAt: Timestamp.now() });
    expect(await send(input({}))).toEqual([]);
    expect(pushed()).toEqual([]);
    await db().collection(Collections.groups).doc(G).update({ hiddenAt: null });
    expect(await send(input({ dedupeKey: 'm2' }))).toEqual(['sam']);
  });

  it('center items land even when the push is muted or off; blocked and disabled get neither', async () => {
    await person('sam');
    await person('pat', { level: 'important' });
    await person('lee', { level: 'none' });
    await person('kim', { mutedFor: 3_600_000 });
    await person('dee', { status: 'disabled' });
    await person('jo');
    await db().collection(Collections.userBlocks).doc('jo_alex').set({ uid: 'jo', blockedUid: 'alex' });
    await person('outsider', {}, 'teamB');

    const uids = ['sam', 'pat', 'lee', 'kim', 'dee', 'jo', 'outsider', 'alex'];
    await send(input({ kind: 'addedToTeam', recipients: { uids }, dedupeKey: 'add1', body: 'Alex added you' }));

    // Important kinds push at Important only; Off and an active mute don't.
    expect(pushedTokens()).toEqual(['tok-pat', 'tok-sam']);
    // Not the actor, a blocker, a disabled account, or someone off the team.
    expect(await centerFor('add1')).toEqual(['kim', 'lee', 'pat', 'sam']);
    const item = await db().doc(`${Collections.notifications}/add1_kim`).get();
    expect(item.data()).toMatchObject({
      uid: 'kim',
      groupId: G,
      type: 'addedToTeam',
      title: 'Thunder',
      body: 'Alex added you',
      route: `/g/${G}/chat/m/m1`,
      actorId: 'alex',
      read: false,
    });
    expect((item.get('expiresAt') as Timestamp).toMillis()).toBeGreaterThan(Date.now() + 89 * DAY);
  });

  it('kinds with no switch ignore every global switch', async () => {
    const allOff = { messages: false, replies: false, polls: false, eventsNew: false, eventsChanged: false,
      reminders: false, documents: false, events: false };
    await person('sam', { prefs: allOff });
    await send(input({ kind: 'madeAdmin', recipients: { uids: ['sam'] }, dedupeKey: 'adm1' }));
    expect(pushedTokens()).toEqual(['tok-sam']);
  });

  it('a hidden actor (reports) skips the block check and leaves out who was excluded', async () => {
    await person('pat', { role: 'owner' });
    await person('jo', { role: 'admin' });
    await person('rep', { role: 'admin' }); // the reporter
    await person('sub', { role: 'admin' }); // the person reported
    await person('sam');
    await db().collection(Collections.userBlocks).doc('jo_rep').set({ uid: 'jo', blockedUid: 'rep' });

    await send(input({
      kind: 'contentReported',
      recipients: { admins: true },
      exclude: ['rep', 'sub'],
      actor: null,
      target: { type: 'report', id: 'r1' },
      dedupeKey: 'r1',
      body: 'A message was reported',
    }));

    expect(await centerFor('r1')).toEqual(['alex', 'jo', 'pat']);
    expect((await db().doc(`${Collections.notifications}/r1_jo`).get()).get('actorId')).toBeNull();
  });

  it('gives each person their own wording when the body is a function', async () => {
    await person('sam');
    await person('pat');
    await send(input({
      kind: 'addedToTeam',
      recipients: { uids: ['sam', 'pat'] },
      dedupeKey: 'per1',
      body: (uid) => `Hi ${uid}`,
    }));
    expect(pushed().map((m) => `${m.token}:${m.notification?.body}`).sort()).toEqual(['tok-pat:Hi pat', 'tok-sam:Hi sam']);
    expect((await db().doc(`${Collections.notifications}/per1_sam`).get()).get('body')).toBe('Hi sam');
  });
});

describe('big teams', () => {
  it('reaches every member, past the 500 a single read returns', async () => {
    // In batches of 200 people (400 writes), under Firestore's 500.
    for (let start = 0; start < Limits.membersPerGroupMax + 5; start += 200) {
      const batch = db().batch();
      for (let i = start; i < Math.min(start + 200, Limits.membersPerGroupMax + 5); i++) {
        const uid = `m${String(i).padStart(4, '0')}`;
        batch.set(db().collection(Collections.groupMembers).doc(groupMemberId(G, uid)), {
          groupId: G, uid, role: 'member', displayName: uid, notificationLevel: 'all', mutedUntil: null,
        });
        batch.set(db().collection(Collections.users).doc(uid), { displayName: uid, status: 'active', notificationPrefs: {} });
      }
      await batch.commit();
    }
    await send(input({ kind: 'reply', dedupeKey: 'big', recipients: { members: true } }));
    // Everyone but the actor gets the center item.
    expect((await centerFor('big')).length).toBe(Limits.membersPerGroupMax + 5);
  });
});

describe('dedupe and delivery (ARCH §6.5 steps 0 and 4)', () => {
  it('sends once per dedupe key, so a retried trigger stays quiet', async () => {
    await person('sam');
    expect(await send(input({}))).toEqual(['sam']);
    expect(await send(input({ body: 'again' }))).toEqual([]);
    expect(fcm.batches).toHaveLength(1);
    expect(await exists(`${Collections.notifyLog}/m1`)).toBe(true);
  });

  it('logs instead of sending on the emulators, and still writes center items', async () => {
    await person('sam');
    process.env.FUNCTIONS_EMULATOR = 'true';
    await send(input({ kind: 'reply', recipients: { uids: ['sam'] }, dedupeKey: 'm1_reply' }));
    expect(fcm.batches).toHaveLength(0);
    expect(await centerFor('m1_reply')).toEqual(['sam']);
  });

  it('forgets dead tokens, and refused ones only when others went through', async () => {
    await person('sam');
    await device('sam', 'tok-sam-dead');
    await device('sam', 'tok-sam-badarg');
    await send(input({}));
    expect(pushedTokens()).toEqual(['tok-sam', 'tok-sam-badarg', 'tok-sam-dead']);
    expect(await exists(`${Collections.devices}/dev-tok-sam`)).toBe(true);
    expect(await exists(`${Collections.devices}/dev-tok-sam-dead`)).toBe(false);
    expect(await exists(`${Collections.devices}/dev-tok-sam-badarg`)).toBe(false);
  });

  it('keeps every device when a bad payload fails the whole batch', async () => {
    await person('sam');
    await person('pat');
    fcm.allInvalid = true;
    await send(input({}));
    expect(await exists(`${Collections.devices}/dev-tok-sam`)).toBe(true);
    expect(await exists(`${Collections.devices}/dev-tok-pat`)).toBe(true);
  });

  it('pushes once to a token two device docs share', async () => {
    await person('sam');
    await db().collection(Collections.devices).doc('dev-copy').set({
      uid: 'sam', token: 'tok-sam', platform: 'ios', appVersion: '1.0.0', updatedAt: Timestamp.now(),
    });
    await send(input({}));
    expect(pushedTokens()).toEqual(['tok-sam']);
  });
});

describe('message hook (NOTIF-2, NOTIF-5, CHAT-13)', () => {
  const reply = { groupId: G, authorId: 'alex', authorName: 'Alex', type: 'text', text: 'Sounds good' };

  it('the person replied to gets only "replied to you"; everyone else gets the message', async () => {
    await person('sam', { level: 'important' });
    await person('pat');
    await notifyNewMessage('m1', reply, 'Thunder', 'sam');
    expect(pushed().map((m) => `${m.token}:${m.data?.kind}:${m.notification?.body}`).sort()).toEqual([
      'tok-pat:message:Alex: Sounds good',
      'tok-sam:reply:Alex replied to you: Sounds good',
    ]);
    expect(await centerFor('m1_reply')).toEqual(['sam']);
    expect(await centerFor('m1')).toEqual([]); // the plain message has none
  });

  it('with Replies off and Messages on, a reply still arrives as a message', async () => {
    await person('sam', { prefs: { replies: false, messages: true } });
    await notifyNewMessage('m1', reply, 'Thunder', 'sam');
    expect(pushed().map((m) => `${m.token}:${m.data?.kind}`)).toEqual(['tok-sam:message']);
    expect(await centerFor('m1_reply')).toEqual(['sam']); // the center item stays
  });

  it('an item about a message already read is written read, so the bell never counts it (#222)', async () => {
    const at = Timestamp.now();
    const readTo = (uid: string, ms: number) =>
      db().collection(Collections.groupMembers).doc(groupMemberId(G, uid)).update({ lastReadAt: Timestamp.fromMillis(ms) });
    const isRead = async (key: string, uid: string) =>
      (await db().collection(Collections.notifications).doc(`${key}_${uid}`).get()).get('read');
    // Sam has the chat open and Pat hasn't looked since before it; Lee never has.
    for (const uid of ['sam', 'pat', 'lee']) await person(uid);
    await readTo('sam', at.toMillis() + 300);
    await readTo('pat', at.toMillis() - 1);
    await notifyNewMessage('m1', { ...reply, createdAt: at }, 'Thunder', 'sam');
    await notifyNewMessage('m2', { ...reply, createdAt: at }, 'Thunder', 'pat');
    await notifyNewMessage('m3', { ...reply, createdAt: at, mentionsEveryone: true }, 'Thunder', null);
    expect(await isRead('m1_reply', 'sam')).toBe(true);
    expect(await isRead('m2_reply', 'pat')).toBe(false);
    expect(await Promise.all(['sam', 'pat', 'lee'].map((uid) => isRead('m3_mention', uid)))).toEqual([true, false, false]);
    // The push still goes: it's the phone's to show or not (NOTIF-7).
    expect(pushes()).toContain('tok-sam:Alex replied to you: Sounds good');
    // Anything that isn't a chat message is new to someone who's read the chat.
    await send(input({ kind: 'eventCreated', target: { type: 'event', id: 'e1' }, dedupeKey: 'e1_created' }));
    expect(await isRead('e1_created', 'sam')).toBe(false);
  });

  it('system lines and event cards notify nothing here', async () => {
    await person('sam');
    await notifyNewMessage('m2', { ...reply, type: 'system', authorId: 'system' }, 'Thunder', null);
    await notifyNewMessage('m3', { ...reply, type: 'event' }, 'Thunder', null);
    expect(fcm.batches).toHaveLength(0);
  });
});

describe('mentions and announcements (CHAT-14, CHAT-15, NOTIF-2)', () => {
  const said = () => pushed().map((m) => `${m.token}:${m.data?.kind}:${m.notification?.body}`).sort();
  const text = (fields: object) => ({ groupId: G, authorId: 'alex', authorName: 'Alex', type: 'text', ...fields });

  it('the people named get "mentioned you", even at Important only; the rest get the message', async () => {
    await person('sam', { level: 'important' });
    await person('pat');
    await person('lee', { level: 'important' });
    await notifyNewMessage('m1', text({ text: '@sam can you drive?', mentions: ['sam', 'nobody'] }), 'Thunder', null);
    expect(said()).toEqual([
      'tok-pat:message:Alex: @sam can you drive?',
      'tok-sam:mention:Alex mentioned you: @sam can you drive?',
    ]);
    // Only the person named gets a center item; someone not on the team gets nothing.
    expect(await centerFor('m1_mention')).toEqual(['sam']);
  });

  it('someone both replied to and named gets only the reply', async () => {
    await person('sam');
    await notifyNewMessage('m1', text({ text: 'Yes @sam', mentions: ['sam'] }), 'Thunder', 'sam');
    expect(said()).toEqual(['tok-sam:reply:Alex replied to you: Yes @sam']);
    expect(await centerFor('m1_mention')).toEqual([]);
    expect(await centerFor('m1_reply')).toEqual(['sam']);
  });

  it('with Mentions off and Messages on, a mention arrives as a message, and keeps its center item', async () => {
    await person('sam', { prefs: { mentions: false } });
    await notifyNewMessage('m1', text({ text: '@sam hi', mentions: ['sam'] }), 'Thunder', null);
    expect(said()).toEqual(['tok-sam:message:Alex: @sam hi']);
    expect(await centerFor('m1_mention')).toEqual(['sam']);
  });

  it("an admin's @everyone reaches everyone as a mention; Off still means off", async () => {
    await person('sam', { level: 'important' });
    await person('lee', { level: 'none' });
    await notifyNewMessage('m1', text({ text: '@everyone 5pm', mentionsEveryone: true }), 'Thunder', null);
    expect(said()).toEqual(['tok-sam:mention:Alex mentioned everyone: @everyone 5pm']);
    // Center items for everyone but the author, Off included (NOTIF-3).
    expect(await centerFor('m1_mention')).toEqual(['lee', 'sam']);
  });

  it('an announcement reaches everyone who has not turned the team off or muted it, and nothing else is sent', async () => {
    await person('sam', { level: 'important' });
    await person('pat', { prefs: { messages: false, mentions: false } });
    await person('lee', { level: 'none' });
    await person('kim', { mutedFor: 60_000 });
    await notifyNewMessage(
      'm1',
      text({ text: 'No practice Friday', announcement: true, mentions: ['sam'] }),
      'Thunder',
      'sam',
    );
    expect(said()).toEqual([
      'tok-pat:announcement:Announcement from Alex: No practice Friday',
      'tok-sam:announcement:Announcement from Alex: No practice Friday',
    ]);
    expect(await centerFor('m1_announcement')).toEqual(['kim', 'lee', 'pat', 'sam']);
    expect(await centerFor('m1_reply')).toEqual([]);
    expect(await centerFor('m1_mention')).toEqual([]);
  });
});

describe('hooks (task 74)', () => {
  type CallRequest = Parameters<typeof reportContent.run>[0];
  const call = (uid: string, data: object) => ({ data, auth: { uid, token: {} }, rawRequest: {} }) as unknown as CallRequest;
  const message = (id: string, fields: object) =>
    db().collection(Collections.messages).doc(id).set({
      groupId: G, attachments: [], reactions: {}, createdAt: Timestamp.now(), ...fields,
    });

  it('deleting a message erases the notification-center items that quote it (CHAT-8)', async () => {
    await person('sam');
    await notifyNewMessage('m9', { groupId: G, authorId: 'alex', authorName: 'Alex', type: 'text', text: 'Rude words' }, 'Thunder', 'sam');
    expect(await centerFor('m9_reply')).toEqual(['sam']);
    await message('m9', { authorId: 'alex', authorName: 'Alex', type: 'text', text: 'Rude words', replyToId: 'm1' });
    await eraseMessage('m9', 'alex', 'author');
    expect(await centerFor('m9_reply')).toEqual([]);
  });

  it('the message trigger tells the quoted author and the rest of the team', async () => {
    await person('sam');
    await person('pat');
    await message('m1', { authorId: 'sam', authorName: 'sam', type: 'text', text: 'Field 3?' });
    await message('m2', { authorId: 'alex', authorName: 'Alex', type: 'text', text: 'Yes', replyToId: 'm1' });
    const snap = await db().collection(Collections.messages).doc('m2').get();
    await onMessageCreated.run({ data: snap, params: { messageId: 'm2' } } as unknown as Parameters<
      typeof onMessageCreated.run
    >[0]);
    expect(pushed().map((m) => `${m.token}:${m.data?.kind}`).sort()).toEqual(['tok-pat:message', 'tok-sam:reply']);
    expect(await centerFor('m2_reply')).toEqual(['sam']);
  });

  it('a report reaches the other admins and never names the reporter (SAFE-1)', async () => {
    await person('pat', { role: 'owner' });
    await person('sub', { role: 'admin' });
    await person('sam');
    await message('m1', { authorId: 'sam', authorName: 'sam', type: 'text', text: 'rude' });
    await reportContent.run(call('alex', { groupId: G, targetType: 'message', targetId: 'm1', reason: 'harassment' }));
    const items = await db().collection(Collections.notifications).get();
    // Admins only, minus the reporter (alex) and the person reported.
    expect(items.docs.map((d) => d.get('uid')).sort()).toEqual(['pat', 'sub']);
    expect(items.docs[0].get('actorId')).toBeNull();
    expect(JSON.stringify(items.docs.map((d) => d.data()))).not.toContain('alex');
    expect(pushedTokens().sort()).toEqual(['tok-pat', 'tok-sub']);
    expect(JSON.stringify(pushed())).not.toContain('alex');
  });

  it('a report about an admin goes to super admins only, so no team admin is told (SAFE-1)', async () => {
    await person('pat', { role: 'owner' });
    await person('sub', { role: 'admin' });
    await message('m1', { authorId: 'sub', authorName: 'sub', type: 'text', text: 'rude' });
    await reportContent.run(call('alex', { groupId: G, targetType: 'message', targetId: 'm1', reason: 'harassment' }));
    expect((await db().collection(Collections.notifications).get()).size).toBe(0);
    expect(pushed()).toEqual([]);
  });

  it('a new admin is told who made them one', async () => {
    await person('sam');
    await updateGroupMember.run(call('alex', { groupId: G, uid: 'sam', role: 'admin' }));
    expect(pushed().map((m) => `${m.token}:${m.data?.kind}:${m.notification?.body}`)).toEqual([
      'tok-sam:madeAdmin:alex made you an admin',
    ]);
  });

  it('someone removed loses that team\'s center items', async () => {
    await person('sam');
    await send(input({ kind: 'madeAdmin', recipients: { uids: ['sam'] }, dedupeKey: 'adm1' }));
    expect(await centerFor('adm1')).toEqual(['sam']);
    await removeMember.run(call('alex', { groupId: G, uid: 'sam' }));
    expect(await centerFor('adm1')).toEqual([]);
  });
});

describe('the language filter (SAFE-7)', () => {
  const messages = () => db().collection(Collections.messages);
  const message = (id: string, fields: object) =>
    messages().doc(id).set({ groupId: G, attachments: [], reactions: {}, createdAt: Timestamp.now(), ...fields });
  const created = async (id: string) =>
    onMessageCreated.run({ data: await messages().doc(id).get(), params: { messageId: id } } as unknown as Parameters<
      typeof onMessageCreated.run
    >[0]);
  const edited = async (id: string, before: object) =>
    onMessageUpdated.run({
      data: { before: { data: () => before }, after: await messages().doc(id).get() },
      params: { messageId: id },
    } as unknown as Parameters<typeof onMessageUpdated.run>[0]);
  const textOf = async (id: string) => (await messages().doc(id).get()).get('text');

  it('masks what an older app sent, before the preview and the push', async () => {
    await person('sam');
    await message('m1', { authorId: 'alex', authorName: 'Alex', type: 'text', text: 'What the fuck, ref' });
    await created('m1');
    expect(await textOf('m1')).toBe('What the f***, ref');
    expect(JSON.stringify((await db().collection(Collections.groups).doc(G).get()).data())).toContain('What the f***, ref');
    expect(pushedTokens()).toEqual(['tok-sam']);
    expect(JSON.stringify(pushed())).not.toContain('fuck');
  });

  it("masks a poll's question and options", async () => {
    await message('m2', { authorId: 'alex', authorName: 'Alex', type: 'poll', pollId: 'm2', text: 'Shit or bust?' });
    await db().collection(Collections.polls).doc('m2').set({
      groupId: G, messageId: 'm2', question: 'Shit or bust?', options: [{ id: '0', text: 'Fuck yes' }, { id: '1', text: 'No' }],
    });
    await created('m2');
    expect(await textOf('m2')).toBe('S*** or bust?');
    const poll = (await db().collection(Collections.polls).doc('m2').get()).data();
    expect(poll).toMatchObject({ question: 'S*** or bust?', options: [{ id: '0', text: 'F*** yes' }, { id: '1', text: 'No' }] });
  });

  it('masks an edit', async () => {
    await message('m3', { authorId: 'alex', authorName: 'Alex', type: 'text', text: 'Bullshit call' });
    await edited('m3', { groupId: G, type: 'text', text: 'Bad call' });
    expect(await textOf('m3')).toBe('B******* call');
  });

  it('leaves a team that turned it off alone', async () => {
    await db().collection(Collections.groups).doc(G).update({ 'settings.filterLanguage': false });
    await message('m4', { authorId: 'alex', authorName: 'Alex', type: 'text', text: 'What the fuck, ref' });
    await created('m4');
    await edited('m4', { groupId: G, type: 'text', text: 'Bad call' });
    expect(await textOf('m4')).toBe('What the fuck, ref');
  });
});

describe('cleanup (ARCH §6.5 devices)', () => {
  it('removes a person\'s devices when they sign out everywhere', async () => {
    await person('sam');
    await device('sam', 'tok-sam-2');
    expect(await removeDevices('sam')).toBe(2);
    expect(await exists(`${Collections.devices}/dev-tok-alex`)).toBe(true);
  });

  it('prunes devices not updated in 60 days', async () => {
    await device('sam', 'tok-stale', Timestamp.fromMillis(Date.now() - (Limits.deviceStaleDays + 1) * DAY));
    await device('sam', 'tok-fresh', Timestamp.fromMillis(Date.now() - (Limits.deviceStaleDays - 1) * DAY));
    expect(await pruneDevices()).toBe(1);
    expect(await exists(`${Collections.devices}/dev-tok-stale`)).toBe(false);
    expect(await exists(`${Collections.devices}/dev-tok-fresh`)).toBe(true);
  });

  it('removes only that team\'s center items when someone leaves', async () => {
    const item = (id: string, uid: string, groupId: string) =>
      db().collection(Collections.notifications).doc(id).set({ uid, groupId, type: 'reply', read: false });
    await item('a', 'sam', G);
    await item('b', 'sam', 'teamB');
    await item('c', 'pat', G);
    expect(await removeTeamNotifications(G, 'sam')).toBe(1);
    expect(await exists(`${Collections.notifications}/a`)).toBe(false);
    expect(await exists(`${Collections.notifications}/b`)).toBe(true);
    expect(await exists(`${Collections.notifications}/c`)).toBe(true);
  });

  it('removes everyone\'s center items about an erased message or deleted document (ENG-4)', async () => {
    const item = (id: string, targetType: string, targetId: string) =>
      db().collection(Collections.notifications).doc(id).set({ uid: 'sam', groupId: G, type: 'reply', targetType, targetId, read: false });
    await item('m1-sam', 'message', 'm1');
    await item('m1-pat', 'message', 'm1');
    await item('m2-sam', 'message', 'm2');
    await item('d1-sam', 'document', 'm1');
    expect(await removeTargetNotifications('message', 'm1')).toBe(2);
    expect(await exists(`${Collections.notifications}/m1-pat`)).toBe(false);
    expect(await exists(`${Collections.notifications}/m2-sam`)).toBe(true);
    expect(await exists(`${Collections.notifications}/d1-sam`)).toBe(true);
    expect(await removeTargetNotifications('document', 'm1')).toBe(1);
  });
});

describe('retries (#41)', () => {
  const retries = () => db().collection(Collections.notifyRetries);
  const marker = async (key: string) => (await db().collection(Collections.notifyLog).doc(key).get()).data() ?? {};
  const markRead = (key: string, uid: string) =>
    db().collection(Collections.notifications).doc(`${key}_${uid}`).update({ read: true });
  const read = async (key: string, uid: string) =>
    (await db().collection(Collections.notifications).doc(`${key}_${uid}`).get()).get('read');

  it('resends a push that hit a brief error, once it goes through, and only it', async () => {
    await person('sam');
    await person('pat');
    await device('pat', 'tok-pat-dead');
    fcm.brief.set('tok-sam', 2);
    expect((await send(input({}))).sort()).toEqual(['pat', 'sam']);
    // Sam's phone twice more, nobody else again, and the dead token never.
    expect(fcm.batches.map((b) => b.map((m) => m.token).sort())).toEqual([
      ['tok-pat', 'tok-pat-dead', 'tok-sam'],
      ['tok-sam'],
      ['tok-sam'],
    ]);
    expect(await exists(`${Collections.devices}/dev-tok-pat-dead`)).toBe(false);
    expect((await marker('m1')).state).toBe('done');
  });

  it('a send that fails is queued, and the retry finishes it without doubling anything', async () => {
    await person('sam');
    await person('pat');
    fcm.down = 1;
    const kind = input({ kind: 'documentAdded', dedupeKey: 'd1_added', body: 'Coach added Roster' });
    // Who the push will be for, so a caller's second push leaves them out.
    expect((await trySend(kind)).sort()).toEqual(['pat', 'sam']);
    expect(fcm.batches).toHaveLength(0);
    const queued = await retries().doc('d1_added').get();
    expect(queued.data()).toMatchObject({ body: 'Coach added Roster', bodies: null, tries: 0 });
    expect([...queued.get('recipients.uids')].sort()).toEqual(['pat', 'sam']);
    expect((await marker('d1_added')).state).toBe('sending');
    // The center items went in before the push failed; Sam reads his meanwhile.
    expect(await centerFor('d1_added')).toEqual(['pat', 'sam']);
    await markRead('d1_added', 'sam');

    expect(await retryDueNotifications()).toEqual({ sent: 1, gaveUp: 0, waiting: 0 });
    expect(pushedTokens()).toEqual(['tok-pat', 'tok-sam']);
    expect(await read('d1_added', 'sam')).toBe(true); // still read
    expect((await marker('d1_added')).state).toBe('done');
    expect((await retries().doc('d1_added').get()).exists).toBe(false);
  });

  it('finishing a send pushes only to the people not pushed yet, and writes only the missing center items', async () => {
    await person('sam');
    await person('pat');
    const now = Date.now();
    // A send that wrote Sam's item, pushed to Sam, and stopped.
    await db().collection(Collections.notifyLog).doc('d2_added').set({
      kind: 'documentAdded', groupId: G, state: 'sending', startedAt: Timestamp.fromMillis(now - 60_000),
      leaseUntil: Timestamp.fromMillis(0), pushed: ['sam'],
    });
    await db().collection(Collections.notifications).doc('d2_added_sam').set({ uid: 'sam', groupId: G, read: true });
    await retries().doc('d2_added').set({
      kind: 'documentAdded', groupId: G, recipients: { uids: ['sam', 'pat'] }, exclude: [], actor: null,
      target: { type: 'document', id: 'd2' }, route: `/g/${G}/documents/d/d2`, params: {}, body: 'Roster',
      bodies: null, teamName: 'Thunder', tries: 1, nextAt: Timestamp.fromMillis(now - 1_000),
      createdAt: Timestamp.fromMillis(now - 60_000),
    });
    await retryDueNotifications();
    expect(pushedTokens()).toEqual(['tok-pat']);
    expect(await centerFor('d2_added')).toEqual(['pat', 'sam']);
    expect(await read('d2_added', 'sam')).toBe(true);
    expect(await read('d2_added', 'pat')).toBe(false);
    expect(await marker('d2_added')).toMatchObject({ state: 'done' });
  });

  it("keeps each person's own wording for the retry", async () => {
    await person('sam');
    await person('pat');
    fcm.down = 1;
    await trySend(
      input({
        kind: 'eventChanged',
        dedupeKey: 'e1_changed',
        target: { type: 'event', id: 'e1' },
        body: (uid) => (uid === 'sam' ? 'For Emma: Practice moved to 5:00' : 'Practice moved to 5:00'),
      }),
    );
    expect((await retries().doc('e1_changed').get()).get('bodies')).toEqual({
      sam: 'For Emma: Practice moved to 5:00',
      pat: 'Practice moved to 5:00',
    });
    await retryDueNotifications();
    expect(pushes()).toEqual(['tok-pat:Practice moved to 5:00', 'tok-sam:For Emma: Practice moved to 5:00']);
  });

  it('gives up on one 10 minutes old, and sends nothing', async () => {
    await person('sam');
    fcm.down = 1;
    await trySend(input({}));
    expect(await retryDueNotifications(Date.now() + NOTIFY_GIVE_UP_MS)).toEqual({ sent: 0, gaveUp: 1, waiting: 0 });
    expect(fcm.batches).toHaveLength(0);
    expect((await marker('m1')).state).toBe('gaveUp');
    expect((await retries().doc('m1').get()).exists).toBe(false);
    // A late second send of the key stops too.
    expect(await send(input({}))).toEqual([]);
  });

  it('gives up after the fifth failed try', async () => {
    await person('sam');
    fcm.down = 1;
    await trySend(input({}));
    fcm.down = 99;
    for (let i = 1; i <= 4; i++) {
      const at = Date.now() + i * 61_000; // due, and never too late
      await retries().doc('m1').update({ createdAt: Timestamp.fromMillis(at - 60_000) });
      expect(await retryDueNotifications(at)).toEqual({ sent: 0, gaveUp: 0, waiting: 1 });
      expect((await retries().doc('m1').get()).get('tries')).toBe(i);
    }
    const last = Date.now() + 5 * 61_000;
    await retries().doc('m1').update({ createdAt: Timestamp.fromMillis(last - 60_000) });
    expect(await retryDueNotifications(last)).toEqual({ sent: 0, gaveUp: 1, waiting: 0 });
    expect((await retries().doc('m1').get()).exists).toBe(false);
    expect((await marker('m1')).state).toBe('gaveUp');
  });

  it('a second send while the first holds the marker waits, and pushes nothing', async () => {
    await person('sam');
    await db().collection(Collections.notifyLog).doc('m1').set({
      kind: 'message', groupId: G, state: 'sending', startedAt: Timestamp.now(),
      leaseUntil: Timestamp.fromMillis(Date.now() + 60_000),
    });
    expect(await send(input({}))).toEqual([]);
    expect(fcm.batches).toHaveLength(0);
  });

  it('with nothing queued, does nothing', async () => {
    expect(await retryDueNotifications()).toEqual({ sent: 0, gaveUp: 0, waiting: 0 });
    expect(fcm.batches).toHaveLength(0);
  });

  it('a marker from before retries, with no state, still means sent', async () => {
    await person('sam');
    await db().collection(Collections.notifyLog).doc('m1').set({ kind: 'message', groupId: G });
    expect(await send(input({}))).toEqual([]);
    expect(fcm.batches).toHaveLength(0);
  });
});
