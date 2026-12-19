import { Timestamp } from 'firebase-admin/firestore';
import { describe, expect, it } from 'vitest';
import { profilePhone } from '../../src/accounts/service.js';
import { phoneChanged, snapshotChanged } from '../../src/accounts/triggers.js';
import {
  announcementPushBody,
  hasSeen,
  hidesPastReminders,
  isAnnouncement,
  isNamelessJoinLine,
  joinedLine,
  lastMessagePreviewOf,
  mentionedUids,
  mentionPushBody,
  messagePushBody,
  notifiesAsMessage,
  pinnedIdsOf,
  renamedLine,
  replyPreviewOf,
  replyPushBody,
  replyRecipientOf,
  seenReminderBody,
  showsSeenBy,
} from '../../src/chat/service.js';
import { Limits } from '../../src/shared/constants.js';
import { reportedBody, teamSeesReport } from '../../src/safety/service.js';

describe('groups trigger early exit and system lines (CHAT-10)', () => {
  it('posts a rename line only when the name changed', () => {
    expect(renamedLine('Thunder', 'Thunder', 'Alex')).toBeNull();
    expect(renamedLine('Thunder', ' Thunder ', 'Alex')).toBeNull();
    expect(renamedLine('Thunder', undefined, 'Alex')).toBeNull();
    expect(renamedLine('Thunder', 'Thunder 12U', 'Alex')).toBe('Alex renamed the team to "Thunder 12U"');
    expect(renamedLine('Thunder', 'Thunder 12U', null)).toBe('The team was renamed to "Thunder 12U"');
  });

  it('words a joined line', () => {
    expect(joinedLine('Maria R.')).toBe('Maria R. joined');
    expect(joinedLine('')).toBe('Someone joined');
  });

  it('knows a join line that names nobody (#101)', () => {
    expect(isNamelessJoinLine('Someone joined')).toBe(true);
    expect(isNamelessJoinLine(' joined')).toBe(true);
    expect(isNamelessJoinLine('New member joined')).toBe(true);
    expect(isNamelessJoinLine('Maria R. joined')).toBe(false);
    expect(isNamelessJoinLine('Someone left')).toBe(false);
    expect(isNamelessJoinLine(undefined)).toBe(false);
  });
});

describe('users trigger early exit', () => {
  it('runs only when the name, photo, or icon color changed', () => {
    const base = { displayName: 'Sam', photoPath: null, themeMode: 'system' };
    expect(snapshotChanged(base, { ...base, themeMode: 'dark' })).toBe(false);
    expect(snapshotChanged(base, { ...base, displayName: 'Sam R' })).toBe(true);
    expect(snapshotChanged(base, { ...base, photoPath: 'users/u/avatar/1.jpg' })).toBe(true);
    // The icon color (SET-8), set and cleared.
    expect(snapshotChanged(base, { ...base, avatarColor: 'blueRaspberry' })).toBe(true);
    expect(snapshotChanged({ ...base, avatarColor: 'blueRaspberry' }, { ...base, avatarColor: 'blueRaspberry' })).toBe(false);
    expect(snapshotChanged({ ...base, avatarColor: 'blueRaspberry' }, { ...base, avatarColor: null })).toBe(true);
    expect(snapshotChanged(undefined, base)).toBe(false);
  });

  it('runs for the phone number (#157), set, changed, and cleared, and not for the same one', () => {
    const base = { displayName: 'Sam', photoPath: null, themeMode: 'system' };
    expect(phoneChanged(base, { ...base, themeMode: 'dark' })).toBe(false);
    expect(phoneChanged(base, { ...base, phone: '225 555 0100' })).toBe(true);
    expect(phoneChanged({ ...base, phone: '225 555 0100' }, { ...base, phone: '225 555 0199' })).toBe(true);
    expect(phoneChanged({ ...base, phone: '225 555 0100' }, { ...base, phone: null })).toBe(true);
    expect(phoneChanged({ ...base, phone: '225 555 0100' }, { ...base, phone: '225 555 0100' })).toBe(false);
    // Missing and null are the same: no number.
    expect(phoneChanged(base, { ...base, phone: null })).toBe(false);
    expect(phoneChanged(undefined, base)).toBe(false);
    // A phone change alone doesn't copy the name and photo.
    expect(snapshotChanged(base, { ...base, phone: '225 555 0100' })).toBe(false);
  });

  it("reads the profile's phone, trimmed, or null", () => {
    expect(profilePhone({ phone: ' 225 555 0100 ' })).toBe('225 555 0100');
    expect(profilePhone({ phone: '  ' })).toBeNull();
    expect(profilePhone({ phone: null })).toBeNull();
    expect(profilePhone({})).toBeNull();
    expect(profilePhone({ phone: 2255550100 })).toBeNull();
  });
});

describe('replyPreviewOf', () => {
  it('quotes the author and first line', () => {
    expect(replyPreviewOf({ authorName: 'Sam', text: 'Bring cleats\nand water', type: 'text' })).toEqual({
      authorName: 'Sam',
      text: 'Bring cleats',
      type: 'text',
      deleted: false,
    });
  });

  it('shortens long lines and keeps the type for photos', () => {
    const p = replyPreviewOf({ authorName: 'Sam', text: 'x'.repeat(200), type: 'image' });
    expect(p.text.length).toBe(120);
    expect(p.type).toBe('image');
  });

  it('reads a missing or deleted original as deleted', () => {
    expect(replyPreviewOf(undefined).deleted).toBe(true);
    expect(replyPreviewOf({ authorName: 'Sam', text: 'hi', deletedAt: new Date() }).deleted).toBe(true);
  });

  it('marks a hidden original, keeping its quote for its admins (#190)', () => {
    expect(replyPreviewOf({ authorName: 'Sam', text: 'hi', type: 'text', hidden: true })).toEqual({
      authorName: 'Sam',
      text: 'hi',
      type: 'text',
      deleted: false,
      hidden: true,
    });
    expect(replyPreviewOf({ authorName: 'Sam', text: 'hi', hidden: false })).not.toHaveProperty('hidden');
  });
});

describe('hidesPastReminders (#190)', () => {
  it('is on unless the team turned it off', () => {
    expect(hidesPastReminders(undefined)).toBe(true);
    expect(hidesPastReminders({})).toBe(true);
    expect(hidesPastReminders({ hidePastReminders: true })).toBe(true);
    expect(hidesPastReminders({ hidePastReminders: false })).toBe(false);
  });
});

describe('lastMessagePreviewOf', () => {
  it('uses the first line, or Photo for a photo without text', () => {
    expect(lastMessagePreviewOf({ authorName: 'Sam', text: 'Game moved\nto 6', type: 'text' }).text).toBe('Game moved');
    expect(lastMessagePreviewOf({ authorName: 'Sam', text: '', type: 'image' }).text).toBe('Photo');
  });

  it('names a posted play (BOARD-5)', () => {
    expect(lastMessagePreviewOf({ authorName: 'Sam', text: 'Relay', type: 'image', playId: 'p1' }).text).toBe(
      'Play: Relay',
    );
    expect(lastMessagePreviewOf({ authorName: 'Sam', text: '', type: 'image', playId: 'p1' }).text).toBe('Play');
  });
});

describe('message notifications (NOTIF-2, NOTIF-5)', () => {
  it('notifies text and photos; system lines, event cards, and polls notify elsewhere', () => {
    expect(notifiesAsMessage({ type: 'text' })).toBe(true);
    expect(notifiesAsMessage({ type: 'image' })).toBe(true);
    expect(notifiesAsMessage({ type: 'system' })).toBe(false);
    expect(notifiesAsMessage({ type: 'event' })).toBe(false);
    expect(notifiesAsMessage({ type: 'poll' })).toBe(false);
  });

  it('tells the quoted author about a reply, unless it is their own, a system line, or deleted', () => {
    expect(replyRecipientOf({ authorId: 'sam', deleted: false }, 'alex')).toBe('sam');
    expect(replyRecipientOf({ authorId: 'alex', deleted: false }, 'alex')).toBeNull();
    expect(replyRecipientOf({ authorId: 'system', deleted: false }, 'alex')).toBeNull();
    expect(replyRecipientOf({ authorId: 'sam', deleted: true }, 'alex')).toBeNull();
    expect(replyRecipientOf({ authorId: '', deleted: false }, 'alex')).toBeNull();
    expect(replyRecipientOf(null, 'alex')).toBeNull();
  });

  it('words a message push', () => {
    expect(messagePushBody({ authorName: 'Alex', type: 'text', text: 'Field 3 is open' })).toBe('Alex: Field 3 is open');
    expect(messagePushBody({ authorName: 'Alex', type: 'image', text: '', attachments: [{}] })).toBe('Alex sent a photo');
    expect(messagePushBody({ authorName: 'Alex', type: 'image', text: '', attachments: [{}, {}, {}] })).toBe(
      'Alex sent 3 photos',
    );
    expect(messagePushBody({ authorName: 'Alex', type: 'image', text: 'Team pic', attachments: [{}] })).toBe(
      'Alex: Team pic',
    );
    expect(messagePushBody({ authorName: '', type: 'text', text: 'hi' })).toBe('Someone: hi');
    expect(messagePushBody({ authorName: 'Alex', type: 'image', text: 'Relay', playId: 'p1', attachments: [{}] })).toBe(
      'Alex posted a play: Relay',
    );
    expect(messagePushBody({ authorName: 'Alex', type: 'image', text: '', playId: 'p1', attachments: [{}] })).toBe(
      'Alex posted a play',
    );
  });

  it('words a reply push', () => {
    expect(replyPushBody({ authorName: 'Alex', type: 'text', text: 'Sounds good' })).toBe('Alex replied to you: Sounds good');
    expect(replyPushBody({ authorName: 'Alex', type: 'image', text: '', attachments: [{}] })).toBe(
      'Alex replied to you with a photo',
    );
  });
});

describe('mentions, announcements, and pins (CHAT-14, CHAT-15)', () => {
  it('words a mention push, for one person or everyone', () => {
    expect(mentionPushBody({ authorName: 'Alex', type: 'text', text: '@Sam can you drive?' })).toBe(
      'Alex mentioned you: @Sam can you drive?',
    );
    expect(mentionPushBody({ authorName: 'Alex', type: 'text', text: '@everyone 5pm', mentionsEveryone: true })).toBe(
      'Alex mentioned everyone: @everyone 5pm',
    );
    expect(mentionPushBody({ authorName: 'Alex', type: 'image', text: '', attachments: [{}, {}] })).toBe(
      'Alex mentioned you with 2 photos',
    );
  });

  it('words an announcement push', () => {
    expect(announcementPushBody({ authorName: 'Coach', type: 'text', text: 'No practice Friday' })).toBe(
      'Announcement from Coach: No practice Friday',
    );
  });

  it('counts only text marked as an announcement', () => {
    expect(isAnnouncement({ type: 'text', announcement: true })).toBe(true);
    expect(isAnnouncement({ type: 'text', announcement: 'yes' })).toBe(false);
    expect(isAnnouncement({ type: 'image', announcement: true })).toBe(false);
    expect(isAnnouncement({ type: 'text' })).toBe(false);
  });

  it('reads who a message names: IDs only, once each, never the author, up to the limit', () => {
    expect(mentionedUids({ authorId: 'alex', mentions: ['sam', 'sam', 'alex', 7, '', 'a/b', 'x_y', 'pat'] })).toEqual([
      'sam',
      'pat',
    ]);
    expect(mentionedUids({ authorId: 'alex', mentions: 'sam' })).toEqual([]);
    expect(mentionedUids({ authorId: 'alex' })).toEqual([]);
    const many = Array.from({ length: 30 }, (_, i) => `u${i}`);
    expect(mentionedUids({ authorId: 'alex', mentions: many })).toHaveLength(Limits.mentionsMax);
  });

  it("reads a team's pins, skipping anything that isn't an ID", () => {
    expect(pinnedIdsOf(['m1', 3, 'm2'])).toEqual(['m1', 'm2']);
    expect(pinnedIdsOf(undefined)).toEqual([]);
    expect(pinnedIdsOf('m1')).toEqual([]);
  });
});

describe('report notifications (NOTIF-2)', () => {
  it('says what was reported, never by whom', () => {
    expect(reportedBody('message')).toBe('A message was reported');
    expect(reportedBody('user')).toBe('A person was reported');
    expect(reportedBody('document')).toBe('A document was reported');
  });

  it("keeps a report about one of the team's admins from the team (SAFE-1)", () => {
    expect(teamSeesReport('owner')).toBe(false);
    expect(teamSeesReport('admin')).toBe(false);
    expect(teamSeesReport('member')).toBe(true);
    expect(teamSeesReport(null)).toBe(true);
  });
});

describe("who's seen an announcement or a pinned message (#50)", () => {
  const sent = Timestamp.fromMillis(1_800_000_000_000);

  it('counts a read marker at or past the message as seen, by the millisecond', () => {
    expect(hasSeen(Timestamp.fromMillis(sent.toMillis()), sent.toMillis())).toBe(true);
    expect(hasSeen(Timestamp.fromMillis(sent.toMillis() + 60_000), sent.toMillis())).toBe(true);
    expect(hasSeen(Timestamp.fromMillis(sent.toMillis() - 1), sent.toMillis())).toBe(false);
    // Read up to it in a browser: its time cut to the millisecond, a few
    // hundred microseconds short of the message's own.
    const precise = new Timestamp(1_800_000_000, 123_456_000);
    expect(hasSeen(new Timestamp(1_800_000_000, 123_000_000), precise.toMillis())).toBe(true);
    expect(hasSeen(new Timestamp(1_800_000_000, 122_999_000), precise.toMillis())).toBe(false);
    // Never opened the chat, or not joined yet.
    for (const none of [undefined, null, '2030-01-01', 1_800_000_000_000]) expect(hasSeen(none, sent.toMillis())).toBe(false);
  });

  it('is for announcements and pinned messages that members can read', () => {
    const text = { type: 'text', text: 'Practice moves to 5:00', createdAt: sent };
    expect(showsSeenBy('m1', { ...text, announcement: true }, undefined)).toBe(true);
    expect(showsSeenBy('m1', text, ['m0', 'm1'])).toBe(true);
    expect(showsSeenBy('m1', { type: 'image', text: '', createdAt: sent }, ['m1'])).toBe(true);
    expect(showsSeenBy('m1', { type: 'poll', text: 'Pizza?', createdAt: sent }, ['m1'])).toBe(true);
    // An ordinary message, or one pinned no longer.
    expect(showsSeenBy('m1', text, undefined)).toBe(false);
    expect(showsSeenBy('m1', text, ['m2'])).toBe(false);
    // Deleted, hidden, a system line, or not on the server yet.
    expect(showsSeenBy('m1', { ...text, announcement: true, deletedAt: sent }, ['m1'])).toBe(false);
    expect(showsSeenBy('m1', { ...text, announcement: true, hidden: true }, ['m1'])).toBe(false);
    expect(showsSeenBy('m1', { type: 'system', text: 'Sam joined', createdAt: sent }, ['m1'])).toBe(false);
    expect(showsSeenBy('m1', { type: 'text', text: 'Hi', announcement: true }, ['m1'])).toBe(false);
  });

  it('words the reminder', () => {
    expect(seenReminderBody({ authorName: 'Coach', type: 'text', text: 'No practice Friday', announcement: true })).toBe(
      'Reminder: Announcement from Coach: No practice Friday',
    );
    expect(seenReminderBody({ authorName: 'Alex', type: 'text', text: 'Bring both jerseys' })).toBe(
      'Reminder: Pinned message from Alex: Bring both jerseys',
    );
    expect(seenReminderBody({ authorName: 'Alex', type: 'image', text: '', attachments: [{}] })).toBe(
      'Reminder: Pinned message from Alex',
    );
    expect(seenReminderBody({ type: 'text', text: 'Hi' })).toBe('Reminder: Pinned message from Someone: Hi');
  });
});
