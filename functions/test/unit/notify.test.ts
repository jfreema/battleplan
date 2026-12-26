import { Timestamp } from 'firebase-admin/firestore';
import type { TokenMessage } from 'firebase-admin/messaging';
import { afterEach, describe, expect, it } from 'vitest';
import {
  alreadyRead,
  buildPayload,
  canReceive,
  centerItemId,
  chunk,
  chunkByPerson,
  iconNumberMessage,
  inputFromRetry,
  isBriefFailure,
  keepsIconNumber,
  levelAllowsPush,
  memberSettingsOf,
  prefAllowsPush,
  pushRetry,
  sendWithRetries,
  shouldDeleteToken,
  tokensToDelete,
  truncate,
} from '../../src/notify/service.js';
import { Limits, NOTIFY_KINDS, notificationPrefValues, notifyKindValues } from '../../src/shared/constants.js';

const now = Date.parse('2026-10-11T12:00:00Z');
const unmuted = { level: 'all', mutedUntilMs: null };

describe('the kind table (NOTIF-2)', () => {
  it('lists every kind, with a known switch and only plain and direct messages left out of the center', () => {
    expect(Object.keys(NOTIFY_KINDS).sort()).toEqual([...notifyKindValues].sort());
    for (const info of Object.values(NOTIFY_KINDS)) {
      if (info.pref) expect(notificationPrefValues).toContain(info.pref);
    }
    // Unread counts cover both: the team's chat (CHAT-9) and Messages (CHAT-19).
    expect(notifyKindValues.filter((k) => !NOTIFY_KINDS[k].center)).toEqual(['message', 'directMessage']);
  });

  it('pushes a direct message even at Important only, with its own switch (CHAT-19)', () => {
    expect(NOTIFY_KINDS.directMessage).toEqual({ important: true, pref: 'directMessages', center: false, channel: 'messages' });
  });

  it("pushes a player's Can't go even at Important only, with its own switch, in the center (#197)", () => {
    expect(NOTIFY_KINDS.playerNotGoing).toEqual({ important: true, pref: 'playerNotGoing', center: true, channel: 'events' });
    expect(levelAllowsPush('playerNotGoing', { level: 'important', mutedUntilMs: null }, now)).toBe(true);
    expect(levelAllowsPush('playerNotGoing', { level: 'none', mutedUntilMs: null }, now)).toBe(false);
    expect(prefAllowsPush('playerNotGoing', {})).toBe(true);
    expect(prefAllowsPush('playerNotGoing', { playerNotGoing: false })).toBe(false);
    // Its own switch: Event changes and Reminders off leave it on.
    expect(prefAllowsPush('playerNotGoing', { eventsChanged: false, reminders: false, events: false })).toBe(true);
  });

  it('pushes what a family owes even at Important only, with its own switch, in the center (#231)', () => {
    // On a channel every Android app has, those from before this too.
    expect(NOTIFY_KINDS.due).toEqual({ important: true, pref: 'dues', center: true, channel: 'team' });
    expect(levelAllowsPush('due', { level: 'important', mutedUntilMs: null }, now)).toBe(true);
    expect(prefAllowsPush('due', {})).toBe(true);
    expect(prefAllowsPush('due', { dues: false })).toBe(false);
    expect(prefAllowsPush('due', { reminders: false })).toBe(true);
  });
});

describe('levelAllowsPush (NOTIF-3)', () => {
  it('All activity pushes every kind', () => {
    expect(levelAllowsPush('message', unmuted, now)).toBe(true);
    expect(levelAllowsPush('reply', unmuted, now)).toBe(true);
    expect(levelAllowsPush('documentAdded', unmuted, now)).toBe(true);
  });

  it('Important only pushes only the important kinds', () => {
    const important = { level: 'important', mutedUntilMs: null };
    expect(levelAllowsPush('message', important, now)).toBe(false);
    expect(levelAllowsPush('pollCreated', important, now)).toBe(false);
    expect(levelAllowsPush('eventCreated', important, now)).toBe(false);
    expect(levelAllowsPush('reply', important, now)).toBe(true);
    expect(levelAllowsPush('addedToTeam', important, now)).toBe(true);
    expect(levelAllowsPush('contentReported', important, now)).toBe(true);
    expect(levelAllowsPush('eventChanged', important, now)).toBe(true);
    expect(levelAllowsPush('eventReminder', important, now)).toBe(true);
  });

  it('Off pushes nothing, not even important kinds', () => {
    const off = { level: 'none', mutedUntilMs: null };
    expect(levelAllowsPush('message', off, now)).toBe(false);
    expect(levelAllowsPush('reply', off, now)).toBe(false);
    expect(levelAllowsPush('madeAdmin', off, now)).toBe(false);
  });

  it('a mute still ahead pushes nothing; one that has passed is ignored', () => {
    expect(levelAllowsPush('reply', { level: 'all', mutedUntilMs: now + 60_000 }, now)).toBe(false);
    expect(levelAllowsPush('reply', { level: 'important', mutedUntilMs: now + 60_000 }, now)).toBe(false);
    expect(levelAllowsPush('message', { level: 'all', mutedUntilMs: now - 60_000 }, now)).toBe(true);
    expect(levelAllowsPush('message', { level: 'all', mutedUntilMs: now }, now)).toBe(true);
  });

  it('"until unmuted" is a mute that never passes', () => {
    expect(levelAllowsPush('reply', { level: 'all', mutedUntilMs: Limits.mutedForeverMs }, now)).toBe(false);
  });
});

describe('prefAllowsPush (NOTIF-4)', () => {
  it('turns a kind off only when its switch is false; a missing key or profile is on', () => {
    expect(prefAllowsPush('message', { messages: false })).toBe(false);
    expect(prefAllowsPush('message', { messages: true })).toBe(true);
    expect(prefAllowsPush('message', {})).toBe(true);
    expect(prefAllowsPush('message', undefined)).toBe(true);
    expect(prefAllowsPush('reply', { messages: false })).toBe(true);
    expect(prefAllowsPush('reply', { replies: false })).toBe(false);
    expect(prefAllowsPush('pollClosed', { polls: false })).toBe(false);
    expect(prefAllowsPush('documentAdded', { documents: false })).toBe(false);
    expect(prefAllowsPush('eventReminder', { reminders: false })).toBe(false);
  });

  it('kinds with no switch always pass', () => {
    const allOff = Object.fromEntries(notificationPrefValues.map((k) => [k, false]));
    for (const kind of ['addedToTeam', 'madeAdmin', 'guardianRequest', 'guardianApproved', 'playerAdded',
      'contentReported', 'storageWarning'] as const) {
      expect(prefAllowsPush(kind, { ...allOff, events: false })).toBe(true);
    }
  });

  it('the old single events switch still turns off New events and Event changes', () => {
    expect(prefAllowsPush('eventCreated', { events: false })).toBe(false);
    expect(prefAllowsPush('eventChanged', { events: false })).toBe(false);
    expect(prefAllowsPush('eventCreated', { events: true })).toBe(true);
    // Reminders always had their own switch.
    expect(prefAllowsPush('eventReminder', { events: false })).toBe(true);
  });

  it('a new events switch, once set, wins over the old one', () => {
    expect(prefAllowsPush('eventCreated', { events: false, eventsNew: true })).toBe(true);
    expect(prefAllowsPush('eventChanged', { events: true, eventsChanged: false })).toBe(false);
    expect(prefAllowsPush('eventChanged', { events: false, eventsNew: true })).toBe(false);
  });
});

describe('canReceive', () => {
  it('skips missing and disabled accounts', () => {
    expect(canReceive(undefined)).toBe(false);
    expect(canReceive({ status: 'disabled' })).toBe(false);
    expect(canReceive({ status: 'active' })).toBe(true);
    expect(canReceive({ status: 'provisioned' })).toBe(true);
  });
});

describe('memberSettingsOf', () => {
  it('reads the level, mute and read marker, defaulting to All activity, unmuted and nothing read', () => {
    expect(
      memberSettingsOf('u1', {
        notificationLevel: 'important',
        mutedUntil: Timestamp.fromMillis(now),
        lastReadAt: Timestamp.fromMillis(now - 5),
      }),
    ).toEqual({ uid: 'u1', level: 'important', mutedUntilMs: now, lastReadMs: now - 5 });
    const plain = { level: 'all', mutedUntilMs: null, lastReadMs: null };
    expect(memberSettingsOf('u2', { mutedUntil: null, lastReadAt: null })).toEqual({ uid: 'u2', ...plain });
    expect(memberSettingsOf('u3', undefined)).toEqual({ uid: 'u3', ...plain });
  });
});

describe('alreadyRead (#222)', () => {
  it('is for a chat message at or before the read marker, and nothing else', () => {
    expect(alreadyRead({ messageAtMs: now }, { lastReadMs: now + 1 })).toBe(true);
    expect(alreadyRead({ messageAtMs: now }, { lastReadMs: now })).toBe(true);
    expect(alreadyRead({ messageAtMs: now }, { lastReadMs: now - 1 })).toBe(false);
    expect(alreadyRead({ messageAtMs: now }, { lastReadMs: null })).toBe(false);
    // Not about a message: an event, a document, a request.
    expect(alreadyRead({}, { lastReadMs: now })).toBe(false);
  });
});

describe('truncate', () => {
  it('keeps short text and flattens it to one line', () => {
    expect(truncate('Alex: See you at 6')).toBe('Alex: See you at 6');
    expect(truncate('  Alex: Bring\ncleats\n\nand  water ')).toBe('Alex: Bring cleats and water');
  });

  it('cuts long text to the limit with an ellipsis', () => {
    const out = truncate(`Alex: ${'word '.repeat(60)}`);
    expect([...out].length).toBeLessThanOrEqual(Limits.notificationBodyMax);
    expect(out.endsWith('…')).toBe(true);
    expect(truncate('x'.repeat(Limits.notificationBodyMax))).toBe('x'.repeat(Limits.notificationBodyMax));
    expect(truncate('x'.repeat(Limits.notificationBodyMax + 1))).toBe(`${'x'.repeat(Limits.notificationBodyMax - 1)}…`);
  });

  it('never splits an emoji', () => {
    const out = truncate('😀'.repeat(200), 10);
    expect([...out]).toEqual([...'😀'.repeat(9), '…']);
    expect(out).not.toMatch(/[\uD800-\uDBFF](?![\uDC00-\uDFFF])/);
  });
});

describe('chunk', () => {
  it('splits into runs of at most the size', () => {
    expect(chunk([1, 2, 3, 4, 5], 2)).toEqual([[1, 2], [3, 4], [5]]);
    expect(chunk([], 30)).toEqual([]);
    expect(chunk(Array.from({ length: 61 }, (_, i) => i), 30).map((c) => c.length)).toEqual([30, 30, 1]);
  });
});

describe('centerItemId', () => {
  it('is the dedupe key and the person, so the app can find it from a push', () => {
    expect(centerItemId('m123_reply', 'u9')).toBe('m123_reply_u9');
  });
});

describe('buildPayload (ARCH §6.5)', () => {
  const content = {
    teamName: 'Thunder',
    body: 'Alex replied to you: Sounds good',
    route: '/g/g1/chat/m/m1',
    groupId: 'g1',
    kind: 'reply' as const,
    nkey: 'm1_reply',
  };

  it('titles with the team, carries the route and center key, and stacks by team on iOS', () => {
    expect(buildPayload(content)).toEqual({
      notification: { title: 'Thunder', body: 'Alex replied to you: Sounds good' },
      data: { route: '/g/g1/chat/m/m1', groupId: 'g1', kind: 'reply', nkey: 'm1_reply' },
      apns: { payload: { aps: { 'thread-id': 'g1', sound: 'default' } } },
      android: { priority: 'high', notification: { channelId: 'replies' } },
      webpush: {
        // The web app is under /app (D40), so the click opens /app<route>.
        notification: { icon: 'https://demo-battleplan.web.app/app/icons/Icon-192.png' },
        fcmOptions: { link: 'https://demo-battleplan.web.app/app/g/g1/chat/m/m1' },
      },
    });
  });

  it('sends only strings in data', () => {
    for (const v of Object.values(buildPayload(content).data ?? {})) expect(typeof v).toBe('string');
  });

  it('for one that belongs to no team, has no team id and its own stack on iOS (#39)', () => {
    const p = buildPayload({
      teamName: 'BattlePlan admin',
      body: "Setup email to pat@example.com for Thunder failed: the day's email limit was reached.",
      route: '/admin/email-problems?id=f1',
      groupId: null,
      kind: 'emailFailed',
      nkey: 'emailFailure_f1',
    });
    expect(p.notification?.title).toBe('BattlePlan admin');
    expect(p.data).toEqual({ route: '/admin/email-problems?id=f1', groupId: '', kind: 'emailFailed', nkey: 'emailFailure_f1' });
    expect(p.apns).toEqual({ payload: { aps: { 'thread-id': 'admin', sound: 'default' } } });
    expect(p.android?.notification).toEqual({ channelId: 'team' });
    expect(p.webpush?.fcmOptions).toEqual({ link: 'https://demo-battleplan.web.app/app/admin/email-problems?id=f1' });
  });

  it("puts what an iPhone needs to answer from it beside aps, and the icon's number in it (#228)", () => {
    const ask = { eventId: 'e1', participantId: 'emma', maybe: true, uid: 'maria' };
    const apns = (over: object) => buildPayload({ ...content, kind: 'eventReminder', ...over }).apns?.payload;
    expect(apns({ ask, badge: 3 })).toEqual({
      aps: { 'thread-id': 'g1', sound: 'default', category: 'RSVP', badge: 3 },
      rsvpEventId: 'e1',
      rsvpParticipantId: 'emma',
      rsvpUid: 'maria',
    });
    // A team that doesn't take Maybe has two buttons.
    expect(apns({ ask: { ...ask, maybe: false } })?.aps.category).toBe('RSVP_NO_MAYBE');
    // None waiting takes the number off; no number leaves it as it is.
    expect(apns({ badge: 0 })?.aps).toEqual({ 'thread-id': 'g1', sound: 'default', badge: 0 });
    expect(apns({ ask: null })).toEqual({ aps: { 'thread-id': 'g1', sound: 'default' } });
    // Android and the web get neither.
    expect(buildPayload({ ...content, ask, badge: 3 }).data).toEqual(buildPayload(content).data);
  });

  it('uses no tag, which would replace earlier notifications instead of stacking (NOTIF-8)', () => {
    const p = buildPayload(content);
    expect(p.android?.notification).not.toHaveProperty('tag');
    expect(p.webpush?.notification).not.toHaveProperty('tag');
    expect(p.webpush?.notification).not.toHaveProperty('renotify');
  });

  it('picks the Android channel by kind', () => {
    const channel = (kind: (typeof notifyKindValues)[number]) => buildPayload({ ...content, kind }).android?.notification?.channelId;
    expect(channel('message')).toBe('messages');
    expect(channel('reply')).toBe('replies');
    expect(channel('addedToTeam')).toBe('team');
    expect(channel('contentReported')).toBe('team');
    expect(channel('storageWarning')).toBe('team');
    expect(channel('pollCreated')).toBe('polls');
    expect(channel('eventReminder')).toBe('events');
    expect(channel('documentAdded')).toBe('documents');
  });

  it('shortens the body to the limit', () => {
    const p = buildPayload({ ...content, body: `Alex: ${'x'.repeat(500)}` });
    expect([...(p.notification?.body ?? '')].length).toBe(Limits.notificationBodyMax);
  });
});

describe("the number on BattlePlan's icon (#228, NOTIF-12)", () => {
  it('goes to iPhones and iPads on 1.5.21 or later', () => {
    for (const v of ['1.5.21+760.abc1234', '1.5.21', '1.5.22+1', '1.6.0+1', '2.0.0+1', '1.10.0']) {
      expect(keepsIconNumber('ios', v), v).toBe(true);
    }
    for (const v of ['1.5.20+758.f5832424', '1.4.99', '0.9.30', '', 'dev', undefined, null]) {
      expect(keepsIconNumber('ios', v), String(v)).toBe(false);
    }
    expect(keepsIconNumber('android', '1.5.21+760')).toBe(false);
    expect(keepsIconNumber('web', '1.5.21+760')).toBe(false);
  });

  it('is sent alone with nothing to show, and never kept for a phone that is off, where it would replace a reminder', () => {
    const m = iconNumberMessage(2);
    expect(m.notification).toBeUndefined();
    expect(m.apns?.payload).toEqual({ aps: { badge: 2 }, kind: 'iconNumber' });
    expect(m.apns?.headers).toMatchObject({ 'apns-expiration': '0', 'apns-push-type': 'alert' });
  });
});

describe('token cleanup (ARCH §6.5 step 4)', () => {
  const ok = { success: true };
  const fail = (code: string) => ({ success: false, error: { code } });

  it('always forgets unregistered and malformed tokens', () => {
    expect(shouldDeleteToken('messaging/registration-token-not-registered', false)).toBe(true);
    expect(shouldDeleteToken('messaging/invalid-registration-token', false)).toBe(true);
  });

  it('forgets on invalid-argument only when other tokens in the batch went through', () => {
    expect(shouldDeleteToken('messaging/invalid-argument', true)).toBe(true);
    expect(shouldDeleteToken('messaging/invalid-argument', false)).toBe(false);
  });

  it('keeps tokens on passing trouble', () => {
    for (const code of ['messaging/internal-error', 'messaging/server-unavailable', 'messaging/message-rate-exceeded',
      'messaging/third-party-auth-error', 'messaging/mismatched-credential']) {
      expect(shouldDeleteToken(code, true)).toBe(false);
    }
    expect(shouldDeleteToken(undefined, true)).toBe(false);
  });

  it('picks the positions to forget in a batch', () => {
    expect(tokensToDelete([ok, fail('messaging/registration-token-not-registered'), fail('messaging/invalid-argument'),
      fail('messaging/internal-error')])).toEqual([1, 2]);
  });

  it('keeps every device when a bad payload fails the whole batch', () => {
    expect(tokensToDelete([fail('messaging/invalid-argument'), fail('messaging/invalid-argument')])).toEqual([]);
    expect(tokensToDelete([fail('messaging/invalid-argument'), fail('messaging/invalid-registration-token')])).toEqual([1]);
  });
});

describe('resending brief failures (#41)', () => {
  const real = { ...pushRetry };
  afterEach(() => Object.assign(pushRetry, real));

  /** A clock the waits move, and FCM answering by token: [plan] lists each try's error, or null for through. */
  function fake(plan: Record<string, (string | null)[]>) {
    let clock = 0;
    const waits: number[] = [];
    pushRetry.now = () => clock;
    pushRetry.sleep = async (ms) => {
      waits.push(ms);
      clock += ms;
    };
    const sends: string[][] = [];
    const tries = new Map<string, number>();
    const sendEach = async (messages: TokenMessage[]) => {
      sends.push(messages.map((m) => m.token));
      const responses = messages.map((m) => {
        const n = tries.get(m.token) ?? 0;
        tries.set(m.token, n + 1);
        const code = plan[m.token]?.[n] ?? null;
        return code ? { success: false, error: { code } as never } : { success: true, messageId: m.token };
      });
      return { responses, successCount: responses.filter((r) => r.success).length };
    };
    const messages = Object.keys(plan).map((token) => ({ token }) as TokenMessage);
    return { sendEach, sends, waits, messages, advance: (ms: number) => (clock += ms) };
  }

  it('knows the brief errors from the rest', () => {
    for (const code of ['messaging/internal-error', 'messaging/server-unavailable', 'messaging/unknown-error',
      'messaging/message-rate-exceeded', 'messaging/quota-exceeded', 'unavailable', 'deadline-exceeded',
      'app/network-timeout-deadline']) {
      expect(isBriefFailure(code)).toBe(true);
    }
    for (const code of ['messaging/registration-token-not-registered', 'messaging/invalid-registration-token',
      'messaging/invalid-argument', 'messaging/third-party-auth-error', undefined]) {
      expect(isBriefFailure(code)).toBe(false);
    }
  });

  it('resends only what failed briefly, so nobody gets it twice, and never a dead token', async () => {
    const f = fake({
      ok: [],
      brief: ['messaging/server-unavailable', null],
      dead: ['messaging/registration-token-not-registered'],
    });
    const out = await sendWithRetries(f.messages, f.sendEach, 0);
    expect(f.sends).toEqual([['ok', 'brief', 'dead'], ['brief']]);
    expect(f.waits).toEqual([1_000]);
    expect(out).toEqual({ sent: 2, failed: 1, retried: 1, gaveUp: 0, dead: [2] });
  });

  it('tries three more times, waiting 1, 4 and 15 seconds, then gives up', async () => {
    const busy = 'messaging/internal-error';
    const f = fake({ ok: [], stuck: [busy, busy, busy, busy, busy] });
    const out = await sendWithRetries(f.messages, f.sendEach, 0);
    expect(f.sends).toEqual([['ok', 'stuck'], ['stuck'], ['stuck'], ['stuck']]);
    expect(f.waits).toEqual([1_000, 4_000, 15_000]);
    expect(out).toEqual({ sent: 1, failed: 1, retried: 3, gaveUp: 1, dead: [] });
  });

  it('starts no retry that would end past its 40 seconds', async () => {
    const f = fake({ slow: ['messaging/quota-exceeded', null] });
    f.advance(39_500); // the send's reads took this long
    const out = await sendWithRetries(f.messages, f.sendEach, 0);
    expect(f.sends).toHaveLength(1);
    expect(out.gaveUp).toBe(1);
  });

  it("forgets a token that dies on a resend, by its place in the whole list", async () => {
    const f = fake({ a: [], b: ['messaging/server-unavailable', 'messaging/registration-token-not-registered'] });
    const out = await sendWithRetries(f.messages, f.sendEach, 0);
    expect(out.dead).toEqual([1]);
    expect(out.failed).toBe(1);
  });
});

describe('chunkByPerson (#41)', () => {
  const d = (uid: string, n: number) => Array.from({ length: n }, (_, i) => ({ uid, token: `${uid}${i}` }));

  it("keeps each person's devices in one run of at most the size", () => {
    const runs = chunkByPerson([...d('a', 2), ...d('b', 3), ...d('c', 1)], 4);
    expect(runs.map((r) => r.map((x) => x.token))).toEqual([['a0', 'a1'], ['b0', 'b1', 'b2', 'c0']]);
  });

  it('keeps people together even when the devices come mixed', () => {
    const runs = chunkByPerson([{ uid: 'a', token: '1' }, { uid: 'b', token: '2' }, { uid: 'a', token: '3' }], 2);
    expect(runs.map((r) => r.map((x) => x.token))).toEqual([['1', '3'], ['2']]);
  });

  it('never sends more than the size, even for someone with more devices', () => {
    const runs = chunkByPerson(d('a', 5), 2);
    expect(runs.map((r) => r.length)).toEqual([2, 2, 1]);
  });
});

describe('inputFromRetry (#41)', () => {
  const stored = {
    kind: 'eventChanged',
    groupId: 'g1',
    recipients: { uids: ['sam', 'pat'] },
    exclude: [],
    actor: { uid: 'alex', name: 'Alex' },
    target: { type: 'event', id: 'e1' },
    route: '/g/g1/schedule/e/e1',
    params: { title: 'Practice' },
    teamName: 'Thunder',
  };

  it("gives each person the body rendered for them when it was per person", () => {
    const input = inputFromRetry('e1_changed', { ...stored, body: null, bodies: { sam: 'For Emma: moved', pat: 'Moved' } });
    expect(typeof input.body).toBe('function');
    const body = input.body as (uid: string) => string;
    expect([body('sam'), body('pat'), body('nobody')]).toEqual(['For Emma: moved', 'Moved', '']);
    expect(input).toMatchObject({ dedupeKey: 'e1_changed', teamName: 'Thunder', recipients: { uids: ['sam', 'pat'] } });
  });

  it('keeps one body for all, and leaves out a team name it never learned', () => {
    const input = inputFromRetry('m1', { ...stored, body: 'Alex: hi', bodies: null, teamName: null, actor: null });
    expect(input.body).toBe('Alex: hi');
    expect(input.actor).toBeNull();
    expect('teamName' in input).toBe(false);
  });

  it('keeps what each person was asked, and counts afresh for the icon on an event (#228)', async () => {
    const ask = { eventId: 'e1', participantId: 'emma', maybe: true };
    const waiting = async () => new Map([['sam', 2]]);
    const input = inputFromRetry('e1_r60', { ...stored, kind: 'eventReminder', body: '', bodies: {}, asks: { sam: ask } }, waiting);
    expect([input.ask?.('sam'), input.ask?.('pat')]).toEqual([ask, null]);
    expect(input.waiting).toBe(waiting);
    // A chat message carries no number, and one queued before this asks nothing.
    const message = inputFromRetry('m1', { ...stored, target: { type: 'message', id: 'm1' }, body: 'hi' }, waiting);
    expect([message.waiting, message.ask]).toEqual([undefined, undefined]);
  });
});
