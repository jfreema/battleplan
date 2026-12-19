// Copies of a message outside the message itself (CHAT-8, AUTH-10): the
// team switcher's preview after a message is erased, and the quotes,
// previews, and notification-center items naming someone who deleted their
// account, and a report's copy of what was reported once a team admin
// resolves it. And pinning (CHAT-15), hiding (#190), and the reminder to
// who hasn't seen a message (#50). Runs against the Auth, Firestore, and Storage emulators with
// FCM faked:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { deleteAccount } from '../../src/accounts/service.js';
import {
  DELETED_USER_NAME,
  eraseMessage,
  lastMessagePreviewOf,
  postRenamedLine,
  removeAttachment,
} from '../../src/chat/service.js';
import { clearPendingMemberships } from '../../src/accounts/service.js';
import { hideMessage, pinMessage, remindUnseen } from '../../src/chat/handlers.js';
import { resolveReport } from '../../src/safety/handlers.js';
import { db } from '../../src/shared/admin.js';
import { Collections } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';

vi.mock('../../src/shared/admin.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../src/shared/admin.js')>()),
  messaging: () => ({ sendEach: async () => ({ responses: [], successCount: 0, failureCount: 0 }) }),
}));

const G = 'teamA';
const H = 'teamB';
const messages = () => db().collection(Collections.messages);
const preview = async (groupId = G) =>
  (await db().collection(Collections.groups).doc(groupId).get()).get('lastMessagePreview') as unknown;
const at = (minute: number) => Timestamp.fromDate(new Date(Date.UTC(2030, 5, 1, 12, minute)));

/** A message in [groupId], [minute] minutes after noon, with the preview the trigger would leave. */
async function message(id: string, minute: number, fields: Record<string, unknown> = {}, groupId = G): Promise<void> {
  const data = {
    groupId, authorId: 'sam', authorName: 'Sam Rivera', authorPhotoPath: null, authorPlayerSummary: null,
    type: 'text', text: `Message ${id}`, attachments: [], reactions: {}, createdAt: at(minute), ...fields,
  };
  await messages().doc(id).set(data);
  await db().collection(Collections.groups).doc(groupId).set(
    {
      lastMessageAt: data.createdAt,
      lastMessagePreview: lastMessagePreviewOf(data),
    },
    { merge: true },
  );
}

/** A reply to [replyToId], with the quote writeReplyPreview would copy. */
async function reply(id: string, minute: number, replyToId: string, quoted: object): Promise<void> {
  await message(id, minute, {
    authorId: 'pat', authorName: 'Pat Lee', replyToId,
    replyPreview: { authorName: 'Sam Rivera', text: 'Quoted', type: 'text', deleted: false, ...quoted },
  });
}

async function centerItem(id: string, uid: string, actorId: string | null): Promise<void> {
  await db().collection(Collections.notifications).doc(id).set({
    uid, groupId: G, type: 'message', params: {}, title: 'Thunder', body: 'Sam Rivera: Hello', route: `/g/${G}`,
    actorId, targetType: 'message', targetId: 'm1', read: false, createdAt: at(0), expiresAt: at(59),
  });
}

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

beforeEach(async () => {
  const project = process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  for (const groupId of [G, H]) {
    await db().collection(Collections.groups).doc(groupId).set({ name: groupId, ownerId: 'pat', memberCount: 2 });
    for (const [uid, role] of [['pat', 'owner'], ['sam', 'member']]) {
      await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).set({ groupId, uid, role });
    }
  }
  await db().collection(Collections.users).doc('sam').set({ displayName: 'Sam Rivera', status: 'active' });
});

describe("the team switcher's preview after a message is erased (CHAT-8)", () => {
  beforeEach(async () => {
    await message('m1', 1, { authorId: 'pat', authorName: 'Pat Lee', text: 'Field 3 is open' });
    await message('m2', 2, { text: 'My secret plan\nsecond line' });
  });

  it("falls back to the newest message left, and keeps the team's last-message time", async () => {
    await eraseMessage('m2', 'sam', 'author');
    expect(await preview()).toEqual({ authorName: 'Pat Lee', text: 'Field 3 is open', type: 'text' });
    expect((await db().collection(Collections.groups).doc(G).get()).get('lastMessageAt')).toEqual(at(2));
  });

  it('blanks it when every message is deleted', async () => {
    await eraseMessage('m2', 'sam', 'author');
    await eraseMessage('m1', 'root', 'admin');
    expect(await preview()).toBeNull();
  });

  it('leaves it alone when an older message is erased', async () => {
    await eraseMessage('m1', 'pat', 'author');
    expect(await preview()).toEqual({ authorName: 'Sam Rivera', text: 'My secret plan', type: 'text' });
  });

  it("rebuilds it when Media takes a message's last photo", async () => {
    const path = `groups/${G}/messages/m3/a.jpg`;
    await message('m3', 3, { type: 'image', text: '', attachments: [{ path, thumbPath: null }] });
    expect(await preview()).toMatchObject({ text: 'Photo' });
    expect(await removeAttachment(G, 'm3', path, 'pat')).toBe('erased');
    expect(await preview()).toEqual({ authorName: 'Sam Rivera', text: 'My secret plan', type: 'text' });
  });
});

describe('deleting an account takes the name off copies of it (AUTH-10)', () => {
  beforeEach(async () => {
    await message('m1', 1, { text: 'Hello' });
    await message('m2', 2, { text: 'Gone now', deletedAt: at(3) });
    await reply('r1', 4, 'm1', {});
    await reply('r2', 5, 'm2', { authorName: '', text: '', deleted: true });
    await reply('r3', 6, 'other', { authorName: 'Lee Kim' });
    // In the other team, sam wrote the newest message.
    await message('h1', 1, { authorId: 'pat', authorName: 'Pat Lee', text: 'Earlier' }, H);
    await message('h2', 2, { text: 'Last word' }, H);
    await centerItem('n_pat_from_sam', 'pat', 'sam');
    await centerItem('n_pat_from_lee', 'pat', 'lee');
    await centerItem('n_pat_system', 'pat', null);
    await centerItem('n_sam', 'sam', 'pat');
  });

  const quote = async (id: string) => (await messages().doc(id).get()).get('replyPreview') as unknown;
  const centerItems = async () => (await db().collection(Collections.notifications).get()).docs.map((d) => d.id).sort();

  it('rewrites the quote on replies to their messages, and only those', async () => {
    await deleteAccount('sam');
    expect(await quote('r1')).toEqual({ authorName: DELETED_USER_NAME, text: 'Quoted', type: 'text', deleted: false });
    expect(await quote('r2')).toEqual({ authorName: '', text: '', type: 'text', deleted: true });
    expect(await quote('r3')).toMatchObject({ authorName: 'Lee Kim' });
  });

  it("rewrites a team's preview when they wrote its newest message, and only then", async () => {
    await deleteAccount('sam');
    expect(await preview(H)).toEqual({ authorName: DELETED_USER_NAME, text: 'Last word', type: 'text' });
    expect(await preview(G)).toMatchObject({ authorName: 'Pat Lee' });
  });

  it('clears the name, photo, and icon color (SET-8) on their messages', async () => {
    await messages().doc('m1').update({ authorPhotoPath: 'users/sam/avatar/1.jpg', authorAvatarColor: 'grape' });
    await deleteAccount('sam');
    expect((await messages().doc('m1').get()).data()).toMatchObject({
      authorName: DELETED_USER_NAME,
      authorPhotoPath: null,
      authorAvatarColor: null,
    });
  });

  it("removes other people's notification-center items about them, with their own", async () => {
    await deleteAccount('sam');
    expect(await centerItems()).toEqual(['n_pat_from_lee', 'n_pat_system']);
  });

  it('finishes the job when run again after stopping partway', async () => {
    // As if a first run renamed one message and stopped before the rest.
    await messages().doc('m2').update({ authorName: DELETED_USER_NAME });
    await deleteAccount('sam');
    await deleteAccount('sam');
    expect(await quote('r1')).toMatchObject({ authorName: DELETED_USER_NAME });
    expect(await preview(H)).toMatchObject({ authorName: DELETED_USER_NAME });
    const sams = await messages().where('authorId', '==', 'sam').get();
    expect(sams.docs.map((d) => d.get('authorName'))).toEqual(sams.docs.map(() => DELETED_USER_NAME));
  });
});

describe("a report's copy of what was reported (SAFE-4)", () => {
  type CallRequest = Parameters<typeof resolveReport.run>[0];
  const call = (uid: string, data: object) => ({ data, auth: { uid, token: {} }, rawRequest: {} }) as unknown as CallRequest;
  const report = () => db().collection(Collections.reports).doc('rep1');

  beforeEach(async () => {
    await message('m1', 1, { text: 'Buy now at spam.example' });
    await report().set({
      reporterId: 'pat', groupId: G, targetType: 'message', targetId: 'm1', reason: 'spam', details: null,
      subjectId: 'sam', subjectName: 'Sam Rivera', excerpt: 'Buy now at spam.example', status: 'open',
      resolvedBy: null, resolution: null, createdAt: at(2),
    });
  });

  it('keeps it while the report is open, even after the message is deleted', async () => {
    await eraseMessage('m1', 'sam', 'author');
    expect((await report().get()).get('excerpt')).toBe('Buy now at spam.example');
  });

  it('erases it when a team admin resolves the report', async () => {
    await eraseMessage('m1', 'pat', 'admin');
    await resolveReport.run(call('pat', { reportId: 'rep1', outcome: 'actioned', resolution: 'deletedMessage' }));
    expect((await report().get()).data()).toMatchObject({ status: 'actioned', resolvedBy: 'pat', excerpt: '' });
  });
});

describe('system lines (CHAT-10)', () => {
  const lines = async () =>
    (await messages().where('groupId', '==', G).where('type', '==', 'system').get()).docs.map((d) => d.get('text') as string);

  it('posts one rename line naming the admin, even when the trigger runs twice', async () => {
    await db().collection(Collections.groupMembers).doc(groupMemberId(G, 'pat')).update({ displayName: 'Pat Lee' });
    expect(await postRenamedLine(G, 'Thunder', 'Thunder 12U', 'pat', 'evt1')).toBe(true);
    expect(await postRenamedLine(G, 'Thunder', 'Thunder 12U', 'pat', 'evt1')).toBe(true);
    expect(await postRenamedLine(G, 'Thunder 12U', 'Thunder 12U', 'pat', 'evt2')).toBe(false);
    expect(await lines()).toEqual(['Pat Lee renamed the team to "Thunder 12U"']);
  });

  it('leaves the name out when nobody on the team made the change', async () => {
    await postRenamedLine(G, 'Thunder', 'Storm', 'functions@example.iam.gserviceaccount.com', 'evt3');
    expect(await lines()).toEqual(['The team was renamed to "Storm"']);
  });

  it('says an added account joined when it first signs in', async () => {
    await db().collection(Collections.groupMembers).doc(groupMemberId(G, 'kim')).set({
      groupId: G, uid: 'kim', role: 'member', displayName: 'Kim Park', pending: true,
    });
    await clearPendingMemberships('kim');
    expect(await lines()).toEqual(['Kim Park joined']);
    expect((await db().collection(Collections.groupMembers).doc(groupMemberId(G, 'kim')).get()).get('pending')).toBe(false);
  });
});

describe('pinning messages (CHAT-15)', () => {
  type CallRequest = Parameters<typeof pinMessage.run>[0];
  const call = (uid: string, data: object, token: object = {}) =>
    ({ data, auth: { uid, token }, rawRequest: {} }) as unknown as CallRequest;
  const pin = (uid: string, messageId: string, pinned = true, token: object = {}) =>
    pinMessage.run(call(uid, { messageId, pinned }, token));
  const pins = async (groupId = G) =>
    ((await db().collection(Collections.groups).doc(groupId).get()).get('pinnedMessageIds') as string[] | undefined) ?? [];

  beforeEach(async () => {
    for (const [id, minute] of [['m1', 1], ['m2', 2], ['m3', 3], ['m4', 4]] as const) await message(id, minute);
  });

  it('team admins pin up to three, oldest pin first, and unpin; each change is audited', async () => {
    for (const id of ['m1', 'm2', 'm3']) await pin('pat', id);
    expect(await pins()).toEqual(['m1', 'm2', 'm3']);
    await expect(pin('pat', 'm4')).rejects.toMatchObject({ code: 'failed-precondition', message: 'too-many-pins' });
    // Pinning a pinned message again changes nothing, and isn't audited.
    await pin('pat', 'm2');
    await pin('pat', 'm2', false);
    expect(await pins()).toEqual(['m1', 'm3']);
    await pin('pat', 'm4');
    expect(await pins()).toEqual(['m1', 'm3', 'm4']);
    const audited = await db().collection(Collections.auditLogs).where('actorId', '==', 'pat').get();
    expect(audited.docs.map((d) => `${d.get('action')} ${d.get('targetId')}`).sort()).toEqual([
      'pinMessage m1',
      'pinMessage m2',
      'pinMessage m3',
      'pinMessage m4',
      'unpinMessage m2',
    ]);
  });

  it('members, other teams, system lines, and deleted messages are refused', async () => {
    await expect(pin('sam', 'm1')).rejects.toMatchObject({ code: 'permission-denied' });
    await message('h1', 5, {}, H);
    await db().collection(Collections.groupMembers).doc(groupMemberId(H, 'pat')).delete();
    await expect(pin('pat', 'h1')).rejects.toMatchObject({ code: 'permission-denied' });
    await message('sys', 6, { type: 'system', authorId: 'system' });
    await expect(pin('pat', 'sys')).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-pinnable' });
    await eraseMessage('m1', 'sam', 'author');
    await expect(pin('pat', 'm1')).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-pinnable' });
    await expect(pin('pat', 'nope')).rejects.toMatchObject({ code: 'not-found' });
    expect(await pins()).toEqual([]);
  });

  it('deleting a pinned message takes it off the bar', async () => {
    await pin('pat', 'm1');
    await pin('pat', 'm2');
    await eraseMessage('m1', 'sam', 'author');
    expect(await pins()).toEqual(['m2']);
  });

  it('archived teams are read-only; super admins pin on any open team', async () => {
    await db().collection(Collections.groups).doc(G).update({ archivedAt: Timestamp.now() });
    await expect(pin('pat', 'm1')).rejects.toMatchObject({ code: 'failed-precondition', message: 'team-archived' });
    await db().collection(Collections.groups).doc(G).update({ archivedAt: null });
    await pin('boss', 'm1', true, { superAdmin: true });
    expect(await pins()).toEqual(['m1']);
  });
});

describe("reminding who hasn't seen an announcement or a pinned message (#50)", () => {
  type CallRequest = Parameters<typeof remindUnseen.run>[0];
  const call = (uid: string, data: object, token: object = {}) =>
    ({ data, auth: { uid, token }, rawRequest: {} }) as unknown as CallRequest;
  const remind = (uid: string, messageId: string, token: object = {}) =>
    remindUnseen.run(call(uid, { messageId }, token));
  const pin = (uid: string, messageId: string, pinned = true) =>
    pinMessage.run(call(uid, { messageId, pinned }) as unknown as Parameters<typeof pinMessage.run>[0]);
  const member = (uid: string, fields: Record<string, unknown> = {}) =>
    db()
      .collection(Collections.groupMembers)
      .doc(groupMemberId(G, uid))
      .set({ groupId: G, uid, role: 'member', displayName: uid, ...fields });
  const doc = async (id: string) => (await messages().doc(id).get()).data() ?? {};
  /** The reminder's notification-center items for a message, by who got one. */
  const items = async (messageId: string) => {
    const snap = await db().collection(Collections.notifications).where('targetId', '==', messageId).get();
    return snap.docs.map((d) => d.data()).sort((a, b) => String(a.uid).localeCompare(String(b.uid)));
  };

  beforeEach(async () => {
    // Pat, the owner, announced at 12:10. Ana (an admin) and Lee have read
    // past it or up to it; Kim read up to 12:05; Sam never opened the chat;
    // Jo was added by email and hasn't joined.
    await message('a1', 10, {
      authorId: 'pat', authorName: 'Pat Lee', announcement: true, text: 'Practice moves to 5:00',
    });
    await member('pat', { role: 'owner', displayName: 'Pat Lee', lastReadAt: at(10) });
    await member('ana', { role: 'admin', displayName: 'Ana Cruz', lastReadAt: at(30) });
    await member('lee', { lastReadAt: at(10) });
    await member('kim', { lastReadAt: at(5) });
    await member('sam', { displayName: 'Sam Rivera' });
    await member('jo', { pending: true });
    for (const uid of ['pat', 'ana', 'lee', 'kim', 'jo']) {
      await db().collection(Collections.users).doc(uid).set({ displayName: uid, status: 'active' });
    }
  });

  it("an admin reminds the people who haven't seen an announcement, once", async () => {
    expect(await remind('ana', 'a1')).toEqual({ reminded: 3 });
    const got = await items('a1');
    expect(got.map((i) => i.uid)).toEqual(['jo', 'kim', 'sam']);
    for (const item of got) {
      expect(item).toMatchObject({
        groupId: G,
        type: 'announcement',
        title: G,
        body: 'Reminder: Announcement from Pat Lee: Practice moves to 5:00',
        route: `/g/${G}/chat/m/a1`,
        actorId: 'ana',
        targetType: 'message',
        read: false,
      });
    }
    const reminded = await doc('a1');
    expect(reminded.seenReminderBy).toBe('ana');
    expect(reminded.seenReminderAt).toBeInstanceOf(Timestamp);
    // Once per message, whoever asks next: its author, or the same admin.
    for (const uid of ['pat', 'ana']) {
      await expect(remind(uid, 'a1')).rejects.toMatchObject({ code: 'failed-precondition', message: 'already-reminded' });
    }
    expect(await items('a1')).toHaveLength(3);
    expect((await doc('a1')).seenReminderAt).toEqual(reminded.seenReminderAt);
  });

  it("a pinned message's author reminds too; a member who didn't write it can't", async () => {
    await message('p1', 12, { text: 'Bring both jerseys' });
    await pin('pat', 'p1');
    await expect(remind('kim', 'p1')).rejects.toMatchObject({ code: 'permission-denied' });
    // Only Ana has read past 12:12. Sam wrote it and isn't reminded of it.
    expect(await remind('sam', 'p1')).toEqual({ reminded: 4 });
    const got = await items('p1');
    expect(got.map((i) => i.uid)).toEqual(['jo', 'kim', 'lee', 'pat']);
    expect(got[0]).toMatchObject({
      type: 'announcement',
      body: 'Reminder: Pinned message from Sam Rivera: Bring both jerseys',
      route: `/g/${G}/chat/m/p1`,
      actorId: 'sam',
    });
    expect(await doc('p1')).toMatchObject({ seenReminderBy: 'sam' });
  });

  it('only announcements and pinned messages that members can read take one', async () => {
    const refused = { code: 'failed-precondition', message: 'not-remindable' };
    // An ordinary message, its author asking or an admin.
    await message('m1', 11, { text: 'Field 3 is open' });
    await expect(remind('sam', 'm1')).rejects.toMatchObject(refused);
    await expect(remind('pat', 'm1')).rejects.toMatchObject(refused);
    // Pinned it takes one; unpinned again, no more.
    await pin('pat', 'm1');
    await pin('pat', 'm1', false);
    await expect(remind('pat', 'm1')).rejects.toMatchObject(refused);
    // A hidden announcement, and a deleted one.
    await message('a2', 13, { authorId: 'pat', authorName: 'Pat Lee', announcement: true, hidden: true });
    await expect(remind('pat', 'a2')).rejects.toMatchObject(refused);
    await eraseMessage('a1', 'pat', 'author');
    await expect(remind('pat', 'a1')).rejects.toMatchObject(refused);
    await expect(remind('pat', 'nope')).rejects.toMatchObject({ code: 'not-found' });
    for (const id of ['m1', 'a1', 'a2']) {
      expect(await items(id)).toEqual([]);
      expect(await doc(id)).not.toHaveProperty('seenReminderAt');
    }
  });

  it('with everyone caught up it sends nothing, and the one reminder is kept', async () => {
    for (const uid of ['kim', 'sam', 'jo']) {
      await db().collection(Collections.groupMembers).doc(groupMemberId(G, uid)).update({ lastReadAt: at(11) });
    }
    expect(await remind('pat', 'a1')).toEqual({ reminded: 0 });
    expect(await items('a1')).toEqual([]);
    expect(await doc('a1')).not.toHaveProperty('seenReminderAt');
    // Someone joins and hasn't read it: now it goes, to them alone.
    await member('max');
    await db().collection(Collections.users).doc('max').set({ displayName: 'max', status: 'active' });
    expect(await remind('pat', 'a1')).toEqual({ reminded: 1 });
    expect((await items('a1')).map((i) => i.uid)).toEqual(['max']);
  });

  it("not on an archived or suspended team, nor from someone who isn't on it", async () => {
    const group = db().collection(Collections.groups).doc(G);
    await group.update({ archivedAt: Timestamp.now() });
    await expect(remind('pat', 'a1')).rejects.toMatchObject({ code: 'failed-precondition', message: 'team-archived' });
    await group.update({ archivedAt: null, suspendedAt: Timestamp.now() });
    await expect(remind('pat', 'a1')).rejects.toMatchObject({ code: 'permission-denied', message: 'team-suspended' });
    await group.update({ suspendedAt: null });
    // A super admin who isn't on the team, and an author who left it.
    await expect(remind('boss', 'a1', { superAdmin: true })).rejects.toMatchObject({ code: 'permission-denied' });
    await message('p1', 12, { text: 'Bring both jerseys' });
    await pin('pat', 'p1');
    await db().collection(Collections.groupMembers).doc(groupMemberId(G, 'sam')).delete();
    await expect(remind('sam', 'p1')).rejects.toMatchObject({ code: 'permission-denied' });
    expect(await items('a1')).toEqual([]);
    expect(await items('p1')).toEqual([]);
  });
});

describe('hiding messages (#190)', () => {
  type CallRequest = Parameters<typeof hideMessage.run>[0];
  const call = (uid: string, data: object, token: object = {}) =>
    ({ data, auth: { uid, token }, rawRequest: {} }) as unknown as CallRequest;
  const hide = (uid: string, messageId: string, hidden = true, token: object = {}) =>
    hideMessage.run(call(uid, { messageId, hidden }, token));
  const pin = (uid: string, messageId: string) =>
    pinMessage.run(call(uid, { messageId, pinned: true }) as unknown as Parameters<typeof pinMessage.run>[0]);
  const doc = async (id: string) => (await messages().doc(id).get()).data() ?? {};
  const group = async () => (await db().collection(Collections.groups).doc(G).get()).data() ?? {};

  beforeEach(async () => {
    await message('m1', 1, { text: 'Field 3 is open' });
    await reply('r1', 2, 'm1', { text: 'Field 3 is open' });
    await message('m2', 3, { text: 'Carpool from the school' });
  });

  it('team admins hide a message, kept as it was, and show it again; each change is audited', async () => {
    await pin('pat', 'm2');
    await hide('pat', 'm2');
    const hidden = await doc('m2');
    expect(hidden).toMatchObject({ hidden: true, hiddenBy: 'pat', text: 'Carpool from the school' });
    expect(hidden.hiddenAt).toBeInstanceOf(Timestamp);
    // Off the pinned bar, and the switcher's preview is the newest shown.
    expect((await group()).pinnedMessageIds).toEqual([]);
    expect(await preview()).toEqual({ authorName: 'Pat Lee', text: 'Message r1', type: 'text' });
    expect((await group()).lastHiddenAt).toEqual(at(3));
    // Hiding again changes nothing, and isn't audited.
    await hide('pat', 'm2');
    // A hidden message can't be pinned; shown again, it can.
    await expect(pin('pat', 'm2')).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-pinnable' });
    await hide('pat', 'm2', false);
    const shown = await doc('m2');
    for (const field of ['hidden', 'hiddenAt', 'hiddenBy', 'hideAt']) expect(shown).not.toHaveProperty(field);
    expect(await preview()).toEqual({ authorName: 'Sam Rivera', text: 'Carpool from the school', type: 'text' });
    // lastHiddenAt stays: it only says when the newest hide was.
    expect((await group()).lastHiddenAt).toEqual(at(3));
    await pin('pat', 'm2');
    const audited = await db().collection(Collections.auditLogs).where('actorId', '==', 'pat').get();
    expect(audited.docs.map((d) => `${d.get('action')} ${d.get('targetId')}`).sort()).toEqual([
      'hideMessage m2',
      'pinMessage m2',
      'pinMessage m2',
      'unhideMessage m2',
    ]);
  });

  it('marks the quotes on replies to it, and takes the mark off again', async () => {
    await hide('pat', 'm1');
    expect((await doc('r1')).replyPreview).toMatchObject({ hidden: true, text: 'Field 3 is open', deleted: false });
    await hide('pat', 'm1', false);
    expect((await doc('r1')).replyPreview).not.toHaveProperty('hidden');
  });

  it('an admin unhiding a reminder keeps it from hiding itself again', async () => {
    await message('c1', 4, { type: 'event', eventId: 'e1', reminder: true, hideAt: at(30) });
    await hide('pat', 'c1');
    expect(await doc('c1')).not.toHaveProperty('hideAt');
    await hide('pat', 'c1', false);
    expect(await doc('c1')).not.toHaveProperty('hideAt');
  });

  it('members, other teams, direct conversations, system lines, and deleted messages are refused', async () => {
    await expect(hide('sam', 'm1')).rejects.toMatchObject({ code: 'permission-denied' });
    await message('h1', 5, {}, H);
    await db().collection(Collections.groupMembers).doc(groupMemberId(H, 'pat')).delete();
    await expect(hide('pat', 'h1')).rejects.toMatchObject({ code: 'permission-denied' });
    await message('sys', 6, { type: 'system', authorId: 'system' });
    await expect(hide('pat', 'sys')).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-hideable' });
    await eraseMessage('m2', 'sam', 'author');
    await expect(hide('pat', 'm2')).rejects.toMatchObject({ code: 'failed-precondition', message: 'not-hideable' });
    await expect(hide('pat', 'nope')).rejects.toMatchObject({ code: 'not-found' });
    await db().collection(Collections.groups).doc(H).update({ kind: 'direct' });
    await db().collection(Collections.groupMembers).doc(groupMemberId(H, 'pat')).set({ groupId: H, uid: 'pat', role: 'owner' });
    // A direct conversation has no admins: no such team.
    await expect(hide('pat', 'h1')).rejects.toMatchObject({ code: 'not-found' });
    expect(await doc('m1')).not.toHaveProperty('hidden');
  });

  it('archived teams are read-only; super admins hide on any open team', async () => {
    await db().collection(Collections.groups).doc(G).update({ archivedAt: Timestamp.now() });
    await expect(hide('pat', 'm1')).rejects.toMatchObject({ code: 'failed-precondition', message: 'team-archived' });
    await db().collection(Collections.groups).doc(G).update({ archivedAt: null });
    await hide('boss', 'm1', true, { superAdmin: true });
    expect(await doc('m1')).toMatchObject({ hidden: true, hiddenBy: 'boss' });
  });
});
