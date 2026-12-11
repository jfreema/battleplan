// Calendar links' iCalendar (SPEC SCHED-11, ARCH §6.15): text escapes,
// line folding, times and all-day dates, titles and notes, and a round trip
// through the import parser, plus which event changes refresh a team's copy.
import { Timestamp } from 'firebase-admin/firestore';
import { describe, expect, it } from 'vitest';
import {
  buildCalendar,
  feedNotes,
  feedPlace,
  feedTitle,
  foldLine,
  icsDate,
  icsText,
  icsTime,
  type FeedEvent,
} from '../../src/calendar/ics.js';
import {
  calendarChanged,
  calendarEventOf,
  feedToken,
  newCalendarToken,
} from '../../src/calendar/service.js';
import { parseIcs } from '../../src/imports/ics.js';

const START = Date.UTC(2026, 9, 21, 23, 0); // Wed Oct 21, 6:00 PM in Chicago
const event = (extra: Partial<FeedEvent> = {}): FeedEvent => ({
  id: 'e1',
  title: 'Practice',
  type: 'practice',
  allDay: false,
  startMs: START,
  endMs: START + 90 * 60_000,
  startDate: null,
  endDate: null,
  location: { name: 'Riverside Park', address: '1 Park Rd, Springfield' },
  description: '',
  arriveMinutesBefore: null,
  canceled: false,
  updatedMs: Date.UTC(2026, 9, 1, 12, 0),
  team: null,
  url: 'https://getbattleplan.app/app/g/t1/schedule/e/e1',
  ...extra,
});

describe('iCalendar text', () => {
  it('escapes what RFC 5545 reserves', () => {
    expect(icsText('Bring cones, balls; and\\ water\nAt 6')).toBe('Bring cones\\, balls\\; and\\\\ water\\nAt 6');
  });

  it('folds long lines at 75 octets without splitting a character', () => {
    const short = 'SUMMARY:Practice';
    expect(foldLine(short)).toBe(short);
    const long = `DESCRIPTION:${'é'.repeat(60)}🏟️${'x'.repeat(40)}`;
    const folded = foldLine(long);
    const pieces = folded.split('\r\n');
    expect(pieces.length).toBeGreaterThan(1);
    pieces.forEach((p, i) => {
      expect(Buffer.byteLength(p, 'utf8')).toBeLessThanOrEqual(75);
      if (i > 0) expect(p.startsWith(' ')).toBe(true);
    });
    // Unfolding gives back the line, every character whole.
    expect(pieces.map((p, i) => (i === 0 ? p : p.slice(1))).join('')).toBe(long);
  });

  it('writes UTC times and dates, the day after the last as an all-day end', () => {
    expect(icsTime(START)).toBe('20261021T230000Z');
    expect(icsDate('2026-12-31')).toBe('20261231');
    expect(icsDate('2026-12-31', 1)).toBe('20270101');
  });
});

describe('what an event shows', () => {
  it('marks canceled events, and puts the team first on a link for all teams', () => {
    expect(feedTitle(event())).toBe('Practice');
    expect(feedTitle(event({ canceled: true }))).toBe('Canceled: Practice');
    expect(feedTitle(event({ team: 'Thunder', title: 'vs. Eagles' }))).toBe('Thunder · vs. Eagles');
    expect(feedTitle(event({ team: 'Thunder', canceled: true }))).toBe('Canceled: Thunder · Practice');
  });

  it("gives the place's name and address once", () => {
    expect(feedPlace(null)).toBe('');
    expect(feedPlace({ name: 'Riverside Park', address: '' })).toBe('Riverside Park');
    expect(feedPlace({ name: '', address: '1 Park Rd' })).toBe('1 Park Rd');
    expect(feedPlace({ name: 'Riverside Park', address: '1 Park Rd' })).toBe('Riverside Park, 1 Park Rd');
    expect(feedPlace({ name: 'Riverside Park', address: 'Riverside Park, 1 Park Rd' })).toBe('Riverside Park, 1 Park Rd');
  });

  it("says a place that's only a pin is pinned on Google Maps (#149)", () => {
    expect(feedPlace({ name: '', address: '', placeId: 'ChIJpin1' })).toBe('Pinned on Google Maps');
    expect(feedPlace({ name: ' ', address: ' ', placeId: 'ChIJpin1' })).toBe('Pinned on Google Maps');
    // The coach's own name and address still come first.
    expect(feedPlace({ name: 'Riverside Park', address: '', placeId: 'ChIJpin1' })).toBe('Riverside Park');
    expect(feedPlace({ name: 'Riverside Park', address: '1 Park Rd', placeId: 'ChIJpin1' })).toBe('Riverside Park, 1 Park Rd');
    expect(feedPlace({ name: '', address: '' })).toBe('');
  });

  it('notes the arrival time for games, the notes, and the way back to the app', () => {
    expect(feedNotes(event({ type: 'game', arriveMinutesBefore: 45, description: 'White jerseys.' }))).toBe(
      'Arrive 45 minutes early.\n\nWhite jerseys.\n\nOpen in BattlePlan: https://getbattleplan.app/app/g/t1/schedule/e/e1',
    );
    expect(feedNotes(event())).toBe('Open in BattlePlan: https://getbattleplan.app/app/g/t1/schedule/e/e1');
  });

  it('notes where exactly first, and keeps the location to the place a map can find (#163)', () => {
    const noted = event({
      type: 'game',
      arriveMinutesBefore: 45,
      description: 'White jerseys.',
      location: { name: 'Riverside Park', address: '1 Park Rd', note: 'Field 4' },
    });
    expect(feedNotes(noted)).toBe(
      'Where: Field 4\n\nArrive 45 minutes early.\n\nWhite jerseys.\n\nOpen in BattlePlan: https://getbattleplan.app/app/g/t1/schedule/e/e1',
    );
    expect(feedPlace(noted.location)).toBe('Riverside Park, 1 Park Rd');
    expect(feedNotes(event({ location: { name: 'Riverside Park', address: '', note: ' ' } }))).toBe(
      'Open in BattlePlan: https://getbattleplan.app/app/g/t1/schedule/e/e1',
    );
  });

  it("notes the event's website after its notes, before the way back to the app (#185)", () => {
    expect(feedNotes(event({ description: 'White jerseys.', website: 'https://example.com/cup?day=2' }))).toBe(
      'White jerseys.\n\nWebsite: https://example.com/cup?day=2\n\nOpen in BattlePlan: https://getbattleplan.app/app/g/t1/schedule/e/e1',
    );
    // None, as on a copy cached before the field: nothing about it.
    expect(feedNotes(event({ website: null }))).toBe('Open in BattlePlan: https://getbattleplan.app/app/g/t1/schedule/e/e1');
    // The entry's own URL stays the event in the app.
    const ics = buildCalendar('Thunder', [event({ website: 'https://example.com/cup' })], START);
    expect(ics).toContain('URL:https://getbattleplan.app/app/g/t1/schedule/e/e1');
    expect(ics).toContain('Website: https://example.com/cup');
  });
});

describe('a whole calendar', () => {
  const now = Date.UTC(2026, 9, 16, 15, 0);
  const text = buildCalendar(
    'Thunder',
    [
      event(),
      event({
        id: 'e2',
        title: 'Tournament, day one; bring lunch',
        allDay: true,
        startDate: '2026-11-07',
        endDate: '2026-11-08',
        location: null,
        canceled: true,
      }),
    ],
    now,
  );

  it('is RFC 5545: CRLF lines, a named calendar that asks for hourly checks', () => {
    expect(text.endsWith('\r\n')).toBe(true);
    expect(text.split('\r\n').every((l) => Buffer.byteLength(l, 'utf8') <= 75)).toBe(true);
    expect(text).toContain('X-WR-CALNAME:Thunder\r\n');
    expect(text).toContain('REFRESH-INTERVAL;VALUE=DURATION:PT1H\r\n');
    expect(text).toContain('X-PUBLISHED-TTL:PT1H\r\n');
    expect(text).toContain('UID:e1@getbattleplan.app\r\n');
    expect(text).toContain('DTSTART;VALUE=DATE:20261107\r\n');
    expect(text).toContain('DTEND;VALUE=DATE:20261109\r\n');
    expect(text).toContain('STATUS:CANCELLED\r\n');
  });

  it('reads back as written', () => {
    const cal = parseIcs(text);
    expect(cal.name).toBe('Thunder');
    expect(cal.events).toHaveLength(2);
    const [practice, tournament] = cal.events;
    expect(practice.summary).toBe('Practice');
    expect(practice.location).toBe('Riverside Park, 1 Park Rd, Springfield');
    expect(practice.start).toEqual({ kind: 'utc', ms: START });
    expect(practice.end).toEqual({ kind: 'utc', ms: START + 90 * 60_000 });
    expect(practice.status).toBe('CONFIRMED');
    expect(tournament.summary).toBe('Canceled: Tournament, day one; bring lunch');
    expect(tournament.start).toEqual({ kind: 'date', date: '2026-11-07' });
    expect(tournament.end).toEqual({ kind: 'date', date: '2026-11-09' });
    expect(tournament.status).toBe('CANCELLED');
  });

  it('is an empty calendar with no events, so calendars drop a team you left', () => {
    const empty = parseIcs(buildCalendar('Thunder', [], now));
    expect(empty.events).toHaveLength(0);
    expect(empty.name).toBe('Thunder');
  });
});

describe('links and the team copy', () => {
  it('makes 43-character base64url tokens and finds them in the path', () => {
    const token = newCalendarToken();
    expect(token).toMatch(/^[A-Za-z0-9_-]{43}$/);
    expect(feedToken(`/cal/${token}.ics`)).toBe(token);
    expect(feedToken(`/cal/${token}`)).toBe(token);
    expect(feedToken(`/${token}.ics`)).toBe(token);
    expect(feedToken('/cal/short.ics')).toBeNull();
    expect(feedToken(`/cal/${token}.ics/extra`)).toBeNull();
  });

  it('refreshes for added, deleted, and printed changes, not counts or series or imports', () => {
    const base = { groupId: 't1', title: 'Practice', startAt: Timestamp.fromMillis(START), rsvpCounts: { going: 1 } };
    expect(calendarChanged('e1', undefined, base)).toBe(true);
    expect(calendarChanged('e1', base, undefined)).toBe(true);
    expect(calendarChanged('e1', base, { ...base, title: 'Late practice' })).toBe(true);
    expect(calendarChanged('e1', base, { ...base, startAt: Timestamp.fromMillis(START + 3_600_000) })).toBe(true);
    expect(calendarChanged('e1', base, { ...base, canceledAt: Timestamp.now() })).toBe(true);
    expect(calendarChanged('e1', base, { ...base, rsvpCounts: { going: 2 }, nextReminderAt: Timestamp.now() })).toBe(false);
    expect(calendarChanged('e1', { ...base, seriesId: 's1' }, { ...base, seriesId: 's1', title: 'Moved' })).toBe(false);
    expect(calendarChanged('imp-abc', undefined, base)).toBe(false);
    expect(calendarChanged('imp-abc', base, { ...base, title: 'Edited after import' })).toBe(true);
    // A new pin is a new place (#149).
    const at = (placeId: string) => ({ ...base, location: { name: 'Field 3', address: '', placeId } });
    expect(calendarChanged('e1', at('ChIJpin1'), at('ChIJpin2'))).toBe(true);
    expect(calendarChanged('e1', at('ChIJpin1'), at('ChIJpin1'))).toBe(false);
    // So is a new note (#163).
    const noted = (note: string) => ({ ...base, location: { name: 'Field 3', address: '', note } });
    expect(calendarChanged('e1', noted('Gate B'), noted('Gate C'))).toBe(true);
    expect(calendarChanged('e1', noted('Gate B'), noted('Gate B'))).toBe(false);
    // And a website added, changed or taken off, which the notes print (#185).
    const site = (website?: string | null) => ({ ...base, ...(website === undefined ? {} : { website }) });
    expect(calendarChanged('e1', site(), site('https://example.com/cup'))).toBe(true);
    expect(calendarChanged('e1', site('https://example.com/cup'), site('https://example.com/new'))).toBe(true);
    expect(calendarChanged('e1', site('https://example.com/cup'), site())).toBe(true);
    expect(calendarChanged('e1', site('https://example.com/cup'), site('https://example.com/cup'))).toBe(false);
    // None is none, written as null (a series' event) or left out.
    expect(calendarChanged('e1', site(), site(null))).toBe(false);
  });

  it("keeps what a feed prints, and a game's arrival time only", () => {
    const doc = {
      title: ' vs. Eagles ',
      type: 'game',
      allDay: false,
      startAt: Timestamp.fromMillis(START),
      endAt: Timestamp.fromMillis(START + 7_200_000),
      location: { name: 'Field 3', address: '' },
      description: 'White jerseys',
      arriveMinutesBefore: 30,
      canceledAt: null,
      updatedAt: Timestamp.fromMillis(START - 1000),
      rsvpCounts: { going: 4 },
    };
    expect(calendarEventOf('e9', doc)).toEqual({
      id: 'e9',
      title: 'vs. Eagles',
      type: 'game',
      allDay: false,
      startMs: START,
      endMs: START + 7_200_000,
      startDate: null,
      endDate: null,
      location: { name: 'Field 3', address: '' },
      description: 'White jerseys',
      arriveMinutesBefore: 30,
      canceled: false,
      updatedMs: START - 1000,
    });
    expect(calendarEventOf('e9', { ...doc, type: 'practice' }).arriveMinutesBefore).toBeNull();
    // A scrimmage's too (#183).
    expect(calendarEventOf('e9', { ...doc, type: 'scrimmage' }).arriveMinutesBefore).toBe(30);
    // The pin, so a place that's only a pin still prints (#149).
    const pinned = calendarEventOf('e9', { ...doc, location: { name: '', address: '', placeId: 'ChIJpin1' } });
    expect(pinned.location).toEqual({ name: '', address: '', placeId: 'ChIJpin1' });
    expect(feedPlace(pinned.location)).toBe('Pinned on Google Maps');
    expect(calendarEventOf('e9', { ...doc, location: { name: 'Field 3', address: '', placeId: null } }).location).toStrictEqual({
      name: 'Field 3',
      address: '',
    });
    // The note, trimmed, for the notes; none when it's blank (#163).
    expect(calendarEventOf('e9', { ...doc, location: { name: 'Field 3', address: '', note: ' Gate B ' } }).location).toStrictEqual({
      name: 'Field 3',
      address: '',
      note: 'Gate B',
    });
    expect(calendarEventOf('e9', { ...doc, location: { name: 'Field 3', address: '', note: ' ' } }).location).toStrictEqual({
      name: 'Field 3',
      address: '',
    });
    // The website, only a web address; left out when there's none (#185).
    expect(calendarEventOf('e9', { ...doc, website: 'https://example.com/cup' }).website).toBe('https://example.com/cup');
    for (const none of [null, '', 'javascript:alert(1)', 'example.com']) {
      expect('website' in calendarEventOf('e9', { ...doc, website: none })).toBe(false);
    }
  });
});
