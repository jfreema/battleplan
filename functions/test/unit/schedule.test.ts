// Repeating events, wording, reminders, and who hears about an event
// (SPEC SCHED-3, SCHED-6 to SCHED-9, PLAYER-6, PLAYER-7, NOTIF-5).
import { Timestamp } from 'firebase-admin/firestore';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { lastMessagePreviewOf } from '../../src/chat/service.js';
import {
  addDays,
  dateInZone,
  expandDates,
  isDate,
  isoWeekday,
  knownZone,
  lastAllowedDate,
  occurrenceOn,
  wallTimeToMs,
  type OccurrenceTimes,
  type Recurrence,
} from '../../src/schedule/recurrence.js';
import { followingRule, normalizeTemplate, SaveSeriesInput, withWebsite } from '../../src/schedule/series.js';
import { isWebsite, websiteOf } from '../../src/schedule/website.js';
import { hasGameFields } from '../../src/schedule/event_type.js';
import {
  askBody,
  askedCoaches,
  asksOf,
  asksCoaches,
  audienceOf,
  coachName,
  coachOrAdmin,
  cancelCardId,
  cancelNoteOf,
  cancelOptionsOf,
  countsOf,
  dueReminderOffset,
  eventCanceledBody,
  eventCardText,
  eventChangedBody,
  eventCreatedBody,
  eventNeedsFollowUp,
  eventsCreatedBody,
  eventView,
  inNotGoingAlertWindow,
  isCoach,
  locationLabel,
  notGoingAlertHoursOf,
  notGoingBody,
  noteFollowUpBody,
  noteTextOf,
  notGoingChange,
  startedBefore,
  nextReminderAtMs,
  editorOf,
  quietChange,
  reminderTimes,
  reminderBody,
  reminderDedupeKey,
  rsvpCountChanged,
  runOf,
  seriesCanceledBody,
  seriesChangedBody,
  seriesCreatedBody,
  seriesSummary,
  statusesOf,
  timeOrPlaceChanged,
  unansweredBody,
  type EventView,
} from '../../src/schedule/service.js';
import { Limits } from '../../src/shared/constants.js';

const rec = (r: Partial<Recurrence> & { startDate: string }): Recurrence => ({
  freq: 'weekly',
  interval: 1,
  byWeekday: [],
  untilDate: null,
  count: null,
  skipDates: [],
  ...r,
});
const iso = (ms: number) => new Date(ms).toISOString();
const CHI = 'America/Chicago';
const LON = 'Europe/London';

interface Vector {
  name: string;
  recurrence: Recurrence;
  times: OccurrenceTimes;
  expected: { date: string; startAt: string; endAt: string; startDate: string | null; endDate: string | null }[];
}

describe('shared series vectors (fixtures/series_vectors.json)', () => {
  const file = JSON.parse(readFileSync(resolve(process.cwd(), 'test/unit/fixtures/series_vectors.json'), 'utf8')) as {
    vectors: Vector[];
  };

  it('has vectors', () => expect(file.vectors.length).toBeGreaterThanOrEqual(8));

  for (const v of file.vectors) {
    it(v.name, () => {
      const got = expandDates(v.recurrence).map((date) => {
        const o = occurrenceOn(date, v.times);
        return { date, startAt: iso(o.startMs), endAt: iso(o.endMs), startDate: o.startDate, endDate: o.endDate };
      });
      expect(got).toEqual(v.expected);
    });
  }
});

describe('calendar dates', () => {
  it('validates, moves, and names weekdays', () => {
    expect(isDate('2026-02-29')).toBe(false);
    expect(isDate('2028-02-29')).toBe(true);
    expect(isDate('2026-1-01')).toBe(false);
    expect(addDays('2026-12-31', 1)).toBe('2027-01-01');
    expect(addDays('2026-03-01', -1)).toBe('2026-02-28');
    expect(isoWeekday('2026-10-12')).toBe(1); // Monday
    expect(isoWeekday('2026-10-18')).toBe(7); // Sunday
  });

  it('caps a series 12 months out, clamping month ends', () => {
    expect(lastAllowedDate('2026-10-13')).toBe('2027-10-13');
    expect(lastAllowedDate('2028-02-29')).toBe('2029-02-28');
    expect(lastAllowedDate('2026-01-31')).toBe('2027-01-31');
  });
});

describe('expandDates (SCHED-3)', () => {
  it('walks weekly days, never before the start date', () => {
    expect(expandDates(rec({ byWeekday: [2, 4], startDate: '2026-10-15', untilDate: '2026-10-22' }))).toEqual([
      '2026-10-15',
      '2026-10-20',
      '2026-10-22',
    ]);
  });

  it('counts every other week from the Monday of the first week', () => {
    // Starts on a Thursday; the Tuesday of week 1 is before the start.
    expect(expandDates(rec({ interval: 2, byWeekday: [2, 4], startDate: '2026-10-15', count: 5 }))).toEqual([
      '2026-10-15',
      '2026-10-27',
      '2026-10-29',
      '2026-11-10',
      '2026-11-12',
    ]);
  });

  it('ends on untilDate, inclusive', () => {
    const dates = expandDates(rec({ freq: 'daily', interval: 2, startDate: '2026-10-01', untilDate: '2026-10-09' }));
    expect(dates).toEqual(['2026-10-01', '2026-10-03', '2026-10-05', '2026-10-07', '2026-10-09']);
  });

  it('counts only kept dates, after skip dates', () => {
    const dates = expandDates(rec({ freq: 'daily', startDate: '2026-12-22', count: 3, skipDates: ['2026-12-24', '2026-12-25'] }));
    expect(dates).toEqual(['2026-12-22', '2026-12-23', '2026-12-26']);
  });

  it('drops skip dates with an end date too', () => {
    const dates = expandDates(rec({ byWeekday: [4], startDate: '2026-11-19', untilDate: '2026-12-03', skipDates: ['2026-11-26'] }));
    expect(dates).toEqual(['2026-11-19', '2026-12-03']);
  });

  it('stops 12 months after the start, whatever untilDate or count says', () => {
    const daily = expandDates(rec({ freq: 'daily', startDate: '2026-10-13', untilDate: '2028-01-01' }));
    expect(daily.at(-1)).toBe('2027-10-13');
    expect(daily).toHaveLength(366);
    const counted = expandDates(rec({ byWeekday: [1, 2, 3, 4, 5, 6, 7], startDate: '2026-10-13', count: 400 }));
    expect(counted).toHaveLength(366);
    expect(counted.at(-1)).toBe('2027-10-13');
  });

  it('produces nothing for a weekly rule without days, or an end before the start', () => {
    expect(expandDates(rec({ startDate: '2026-10-13', count: 3 }))).toEqual([]);
    expect(expandDates(rec({ freq: 'daily', startDate: '2026-10-13', untilDate: '2026-10-12' }))).toEqual([]);
  });
});

describe('wall-clock times across daylight saving (SCHED-3, SCHED-9)', () => {
  it('keeps 6 PM at 6 PM in Chicago when DST ends and starts', () => {
    expect(iso(wallTimeToMs('2026-10-29', '18:00', CHI))).toBe('2026-10-29T23:00:00.000Z'); // CDT
    expect(iso(wallTimeToMs('2026-11-03', '18:00', CHI))).toBe('2026-11-04T00:00:00.000Z'); // CST
    expect(iso(wallTimeToMs('2027-03-13', '18:00', CHI))).toBe('2027-03-14T00:00:00.000Z');
    expect(iso(wallTimeToMs('2027-03-15', '18:00', CHI))).toBe('2027-03-15T23:00:00.000Z');
  });

  it('keeps 6 PM at 6 PM in London when BST ends and starts', () => {
    expect(iso(wallTimeToMs('2026-10-24', '18:00', LON))).toBe('2026-10-24T17:00:00.000Z');
    expect(iso(wallTimeToMs('2026-10-26', '18:00', LON))).toBe('2026-10-26T18:00:00.000Z');
    expect(iso(wallTimeToMs('2027-03-27', '18:00', LON))).toBe('2027-03-27T18:00:00.000Z');
    expect(iso(wallTimeToMs('2027-03-29', '18:00', LON))).toBe('2027-03-29T17:00:00.000Z');
  });

  it('takes the first of a repeated hour and moves a skipped one ahead', () => {
    expect(iso(wallTimeToMs('2026-11-01', '01:30', CHI))).toBe('2026-11-01T06:30:00.000Z'); // 1:30 CDT
    expect(iso(wallTimeToMs('2026-10-25', '01:30', LON))).toBe('2026-10-25T00:30:00.000Z'); // 1:30 BST
    expect(iso(wallTimeToMs('2027-03-14', '02:30', CHI))).toBe('2027-03-14T08:30:00.000Z'); // 3:30 CDT
    expect(iso(wallTimeToMs('2027-03-28', '01:30', LON))).toBe('2027-03-28T01:30:00.000Z'); // 2:30 BST
  });

  it('reads the date back in the zone', () => {
    expect(dateInZone(Date.parse('2026-11-04T00:00:00Z'), CHI)).toBe('2026-11-03');
    expect(dateInZone(Date.parse('2026-11-04T00:00:00Z'), LON)).toBe('2026-11-04');
  });

  it('runs all-day events midnight to midnight, and late events into the next day', () => {
    const allDay = occurrenceOn('2026-11-01', { allDay: true, startTime: null, endTime: null, timeZone: CHI });
    expect(iso(allDay.startMs)).toBe('2026-11-01T05:00:00.000Z');
    expect(iso(allDay.endMs)).toBe('2026-11-02T06:00:00.000Z'); // 25 hours: DST ended
    expect([allDay.startDate, allDay.endDate]).toEqual(['2026-11-01', '2026-11-01']);
    const late = occurrenceOn('2026-10-13', { allDay: false, startTime: '22:00', endTime: '22:00', timeZone: CHI });
    expect(late.endMs - late.startMs).toBe(86_400_000);
  });
});

// ---- Wording ---------------------------------------------------------------

const view = (over: Partial<EventView> = {}): EventView => ({
  title: 'Practice',
  allDay: false,
  startMs: Date.parse('2026-10-13T23:00:00Z'), // Tue, Oct 13, 6:00 PM CDT
  endMs: Date.parse('2026-10-14T00:30:00Z'),
  startDate: null,
  timeZone: CHI,
  location: { name: 'Riverside Park', address: '1 River Rd' },
  reminderOffsets: [60, 1440],
  canceled: false,
  ...over,
});

describe('notification wording (NOTIF-5)', () => {
  it('asks at the end of a reminder that can be answered from it (#228)', () => {
    const noon = Date.parse('2026-10-13T17:00:00Z');
    const alex = { name: 'Alex', self: false };
    expect(askBody(view(), noon - 86_400_000, alex)).toBe('Practice tomorrow at 6:00 PM, Riverside Park. Is Alex going?');
    expect(askBody(view({ location: null }), noon, { name: 'Alex', self: true })).toBe('Practice today at 6:00 PM. Are you going?');
    // No double full stop after a place that ends in one.
    expect(askBody(view({ location: { name: 'Riverside Rd.', address: '' } }), noon, alex)).toBe(
      'Practice today at 6:00 PM, Riverside Rd. Is Alex going?',
    );
    expect(askBody(view({ allDay: true, startDate: '2026-10-14', title: 'Tournament', location: null }), noon, alex)).toBe(
      'Tournament tomorrow. Is Alex going?',
    );
  });

  it('never cuts the question: the place goes first, then the end of the title (#228)', () => {
    const noon = Date.parse('2026-10-13T17:00:00Z');
    const alex = { name: 'Alex', self: false };
    const far = view({ title: 'T'.repeat(40), location: { name: 'P'.repeat(100), address: '' } });
    expect(askBody(far, noon, alex)).toBe(`${'T'.repeat(40)} today at 6:00 PM. Is Alex going?`);
    const long = askBody(view({ title: '⚾'.repeat(100), location: null }), noon, { name: 'N'.repeat(40), self: false });
    expect([...long].length).toBe(Limits.notificationBodyMax);
    expect(long).toMatch(/⚾… today at 6:00 PM\. Is N{40} going\?$/);
  });

  it('words new, canceled, and card lines in the event zone', () => {
    expect(eventCreatedBody(view({ type: 'practice' }))).toBe('New practice: Practice · Tue Oct 13, 6:00 PM');
    expect(eventCanceledBody(view())).toBe('Canceled: Practice, Tue, Oct 13 at 6:00 PM');
    expect(eventCardText(view())).toBe('Practice · Tue, Oct 13 at 6:00 PM · Riverside Park');
    expect(eventCreatedBody(view({ timeZone: LON }))).toBe('New event: Practice · Wed Oct 14, 12:00 AM');
    // The SPEC's own example (NOTIF-5).
    const game = view({ type: 'game', title: 'vs. Eagles', startMs: Date.parse('2026-10-17T15:00:00Z') });
    expect(eventCreatedBody(game)).toBe('New game: vs. Eagles · Sat Oct 17, 10:00 AM');
    // A scrimmage says it's one (#183).
    const scrimmage = view({ type: 'scrimmage', title: 'Scrimmage @ Hawks', startMs: Date.parse('2026-10-17T15:00:00Z') });
    expect(eventCreatedBody(scrimmage)).toBe('New scrimmage: Scrimmage @ Hawks · Sat Oct 17, 10:00 AM');
  });

  it('says several new events in one line, soonest first (#224)', () => {
    const game = (title: string, at: string, over: object = {}) =>
      view({ type: 'game', title, startMs: Date.parse(at), ...over });
    const season = [
      game('vs. Hawks', '2027-01-16T16:00:00Z'),
      game('vs. Eagles', '2027-01-09T16:00:00Z'),
      game('@ Bears', '2027-03-13T16:00:00Z'),
    ];
    expect(eventsCreatedBody(season)).toBe('3 new games, Jan 9 – Mar 13 · First: vs. Eagles, Sat, Jan 9 at 10:00 AM');
    // Of more than one type, they're events, as one of type Other is.
    expect(eventsCreatedBody([season[0], view({ type: 'practice', startMs: Date.parse('2027-01-12T00:00:00Z') })])).toBe(
      '2 new events, Jan 11 – Jan 16 · First: Practice, Mon, Jan 11 at 6:00 PM',
    );
    // Both on one day, one of them all day, which never shifts to another.
    const day = { allDay: true, startDate: '2027-01-09', startMs: Date.parse('2027-01-09T06:00:00Z') };
    expect(eventsCreatedBody([season[1], game('Tournament', '2027-01-09T06:00:00Z', day)])).toBe(
      '2 new games, Jan 9 · First: Tournament, Sat, Jan 9',
    );
  });

  it('never shifts an all-day event to another day', () => {
    const tournament = view({ title: 'Tournament', allDay: true, startDate: '2026-10-17', startMs: Date.parse('2026-10-17T05:00:00Z') });
    expect(eventCreatedBody(tournament)).toBe('New event: Tournament · Sat Oct 17');
  });

  it('says what changed (SCHED-6), or nothing for other edits', () => {
    const later = view({ startMs: Date.parse('2026-10-13T23:30:00Z'), endMs: Date.parse('2026-10-14T01:00:00Z') });
    expect(eventChangedBody(view(), later)).toBe('Practice moved to Tue, Oct 13 at 6:30 PM');
    const elsewhere = view({ location: { name: '', address: '9 Elm St' } });
    expect(eventChangedBody(view(), elsewhere)).toBe('Practice location changed: 9 Elm St');
    expect(eventChangedBody(view(), view({ location: null }))).toBe('Practice location removed');
    expect(eventChangedBody(view(), { ...later, location: { name: 'Field 3' } })).toBe(
      'Practice moved to Tue, Oct 13 at 6:30 PM · Field 3',
    );
    expect(eventChangedBody(view(), view({ endMs: Date.parse('2026-10-14T01:00:00Z') }))).toBe('Practice now ends at 8:00 PM');
    expect(eventChangedBody(view(), view({ title: 'Practice!' }))).toBeNull();
    expect(eventChangedBody(view(), view({ canceled: true }))).toBe('Canceled: Practice, Tue, Oct 13 at 6:00 PM');
    expect(eventChangedBody(view({ canceled: true }), view({ canceled: true, location: null }))).toBeNull();
  });

  it('words reminders as today, tomorrow, or the day, naming players for guardians (SCHED-8, PLAYER-7)', () => {
    const noon = Date.parse('2026-10-13T17:00:00Z');
    expect(reminderBody(view(), noon)).toBe('Reminder: Practice today at 6:00 PM · Riverside Park');
    expect(reminderBody(view(), noon - 86_400_000)).toBe('Reminder: Practice tomorrow at 6:00 PM · Riverside Park');
    expect(reminderBody(view(), noon - 3 * 86_400_000)).toBe('Reminder: Practice on Tue, Oct 13 at 6:00 PM · Riverside Park');
    expect(reminderBody(view({ location: null }), noon, ['Emma', 'Liam'])).toBe('Emma, Liam: Practice today at 6:00 PM');
    // 11 PM Monday in Chicago is already Tuesday in UTC; the day follows the event zone.
    expect(reminderBody(view(), Date.parse('2026-10-13T04:00:00Z'))).toContain('tomorrow');
  });

  it("tells whoever hasn't RSVP'd that they haven't yet, naming a guardian's players (SCHED-8, #161)", () => {
    const noon = Date.parse('2026-10-13T17:00:00Z');
    expect(unansweredBody(view(), noon - 86_400_000)).toBe("You haven't RSVP'd yet: Practice tomorrow at 6:00 PM · Riverside Park");
    expect(unansweredBody(view({ location: null }), noon, ['Emma'])).toBe("Emma hasn't RSVP'd yet: Practice today at 6:00 PM");
    expect(unansweredBody(view(), noon, ['Emma', 'Liam'])).toBe(
      "Emma and Liam haven't RSVP'd yet: Practice today at 6:00 PM · Riverside Park",
    );
    // A player who is also a guardian.
    expect(unansweredBody(view(), noon, ['You', 'Emma'])).toBe(
      "You and Emma haven't RSVP'd yet: Practice today at 6:00 PM · Riverside Park",
    );
    expect(unansweredBody(view(), noon - 3 * 86_400_000, ['You', 'Emma', 'Liam'])).toBe(
      "You, Emma, and Liam haven't RSVP'd yet: Practice on Tue, Oct 13 at 6:00 PM · Riverside Park",
    );
    expect(unansweredBody(view({ allDay: true, startDate: '2026-10-14' }), noon)).toBe(
      "You haven't RSVP'd yet: Practice tomorrow · Riverside Park",
    );
  });

  it('sums up a series (SCHED-3)', () => {
    const times = { allDay: false, startTime: '18:00', timeZone: CHI };
    const dates = expandDates(rec({ byWeekday: [2, 4], startDate: '2026-10-13', untilDate: '2026-12-17' }));
    const summary = seriesSummary({ freq: 'weekly', interval: 1, byWeekday: [4, 2] }, times, dates);
    expect(summary).toBe('Tue and Thu at 6:00 PM, Oct 13 – Dec 17');
    expect(seriesCreatedBody('Practice', summary)).toBe('New: Practice, Tue and Thu at 6:00 PM, Oct 13 – Dec 17');
    expect(seriesChangedBody('Practice', summary)).toBe('Practice changed: Tue and Thu at 6:00 PM, Oct 13 – Dec 17');
    expect(seriesSummary({ freq: 'weekly', interval: 2, byWeekday: [1, 3, 5] }, times, ['2026-10-12', '2026-10-30'])).toBe(
      'Mon, Wed, and Fri every 2 weeks at 6:00 PM, Oct 12 – Oct 30',
    );
    expect(seriesSummary({ freq: 'daily', interval: 1, byWeekday: [] }, { ...times, startTime: '09:00' }, ['2026-07-06', '2026-07-10'])).toBe(
      'daily at 9:00 AM, Jul 6 – Jul 10',
    );
    expect(seriesSummary({ freq: 'daily', interval: 3, byWeekday: [] }, { allDay: true, startTime: null, timeZone: CHI }, ['2026-07-06', '2026-07-12'])).toBe(
      'every 3 days, Jul 6 – Jul 12',
    );
    expect(seriesSummary({ freq: 'daily', interval: 1, byWeekday: [] }, times, ['2026-10-13'])).toBe('Tue, Oct 13 at 6:00 PM');
    expect(seriesCanceledBody(view(), 9)).toBe('Canceled: Practice, 9 events from Tue, Oct 13');
    expect(seriesCanceledBody(view(), 1)).toBe('Canceled: Practice, Tue, Oct 13 at 6:00 PM');
  });

  it("adds what the person canceling said, when they said something (#171)", () => {
    const rained = view({ canceled: true, cancelNote: 'Rained out, makeup TBD' });
    expect(eventCanceledBody(rained)).toBe('Canceled: Practice, Tue, Oct 13 at 6:00 PM · Rained out, makeup TBD');
    expect(eventChangedBody(view(), rained)).toBe('Canceled: Practice, Tue, Oct 13 at 6:00 PM · Rained out, makeup TBD');
    expect(seriesCanceledBody(rained, 9)).toBe('Canceled: Practice, 9 events from Tue, Oct 13 · Rained out, makeup TBD');
    expect(seriesCanceledBody(rained, 1)).toBe('Canceled: Practice, Tue, Oct 13 at 6:00 PM · Rained out, makeup TBD');
    expect(eventCanceledBody(view({ canceled: true, cancelNote: '' }))).toBe('Canceled: Practice, Tue, Oct 13 at 6:00 PM');
  });

  it('reads a cancel note as one tidy line, and how the cancel asked to be done (#171)', () => {
    expect(cancelNoteOf('  Rained out,\n makeup   TBD ')).toBe('Rained out, makeup TBD');
    expect(cancelNoteOf('x'.repeat(300))).toHaveLength(200);
    // Cut between characters: 199 letters and an emoji keep the letters alone.
    expect(cancelNoteOf(`${'x'.repeat(199)}🌧️ off`)).toBe('x'.repeat(199));
    expect(cancelNoteOf(`${'x'.repeat(198)}🌧 off`)).toBe(`${'x'.repeat(198)}🌧`);
    for (const none of [undefined, null, 7, '', '   ']) expect(cancelNoteOf(none)).toBe('');
    expect(eventView({ title: 'Practice', cancelNote: ' Rained out ' }).cancelNote).toBe('Rained out');
    expect(eventView({ title: 'Practice' }).cancelNote).toBe('');
    // An app from before this writes neither: the team is told, and nothing is posted.
    expect(cancelOptionsOf({})).toEqual({ notify: true, postToChat: false });
    expect(cancelOptionsOf({ cancelNotify: false, cancelPost: true })).toEqual({ notify: false, postToChat: true });
    expect(cancelOptionsOf({ cancelNotify: true, cancelPost: false })).toEqual({ notify: true, postToChat: false });
    expect(cancelOptionsOf({ cancelNotify: 'no', cancelPost: 'yes' })).toEqual({ notify: true, postToChat: false });
    expect(cancelCardId('e1')).toBe('e1_canceled');
  });

  it('keeps quiet only about the edit that asked to, saved with Notify team unchecked (#179)', () => {
    const at = Timestamp.fromMillis(1_900_000_000_000);
    const later = Timestamp.fromMillis(1_900_000_060_000);
    expect(quietChange({ quietChangeAt: at, updatedAt: at })).toBe(true);
    // A later edit, from any app, moved updatedAt on: the team is told.
    expect(quietChange({ quietChangeAt: at, updatedAt: later })).toBe(false);
    // Never asked, or not a time (only the server could write one).
    expect(quietChange({ updatedAt: at })).toBe(false);
    expect(quietChange({ quietChangeAt: true, updatedAt: at })).toBe(false);
    expect(quietChange({ quietChangeAt: at })).toBe(false);
  });

  it('names the editor of this write only, not of an earlier one (#222)', () => {
    const at = Timestamp.fromMillis(1_900_000_000_000);
    const later = Timestamp.fromMillis(1_900_000_060_000);
    expect(editorOf({ editedBy: 'alex', editedAt: at, updatedAt: at })).toBe('alex');
    // A later edit from an app that doesn't say who: nobody is left out.
    expect(editorOf({ editedBy: 'alex', editedAt: at, updatedAt: later })).toBeNull();
    expect(editorOf({ updatedAt: at })).toBeNull();
    expect(editorOf({ editedBy: 'alex', updatedAt: at })).toBeNull();
    expect(editorOf({ editedBy: '', editedAt: at, updatedAt: at })).toBeNull();
  });

  it('previews an event card in the switcher', () => {
    expect(lastMessagePreviewOf({ authorName: 'Alex', type: 'event', text: 'Practice · Tue, Oct 13 at 6:00 PM' }).text).toBe(
      'Event: Practice · Tue, Oct 13 at 6:00 PM',
    );
    expect(lastMessagePreviewOf({ authorName: 'Alex', type: 'event', text: '' }).text).toBe('Event');
    // A cancel's card already says what it is (#171).
    expect(
      lastMessagePreviewOf({ authorName: 'Alex', type: 'event', text: 'Canceled: Practice, Tue, Oct 13 at 6:00 PM', canceledCount: 1 }).text,
    ).toBe('Canceled: Practice, Tue, Oct 13 at 6:00 PM');
  });

  it('reads an event document', () => {
    const v = eventView({
      title: ' ',
      startAt: Timestamp.fromMillis(1000),
      endAt: Timestamp.fromMillis(2000),
      canceledAt: Timestamp.now(),
      reminderOffsets: [15, 'x'],
    });
    expect(v).toMatchObject({ title: 'Event', startMs: 1000, endMs: 2000, canceled: true, reminderOffsets: [15], timeZone: 'UTC' });
  });
});

describe("a place that's only a pin on Google Maps (#149)", () => {
  // A place picked on the map keeps only Google's place ID (#145), and
  // since 1.5.0 an event may have nothing else.
  const pin = (placeId = 'ChIJpin1') => ({ name: '', address: '', placeId });
  const named = (placeId?: string | null) => ({ name: 'Riverside Park', address: '', ...(placeId === undefined ? {} : { placeId }) });
  const noon = Date.parse('2026-10-13T17:00:00Z');

  it('says "Pinned on Google Maps" where the name would go', () => {
    expect(locationLabel(pin())).toBe('Pinned on Google Maps');
    expect(locationLabel({ placeId: 'ChIJpin1' })).toBe('Pinned on Google Maps');
    // The coach's own name or address still comes first.
    expect(locationLabel(named('ChIJpin1'))).toBe('Riverside Park');
    expect(locationLabel({ name: ' ', address: '1 River Rd', placeId: 'ChIJpin1' })).toBe('1 River Rd');
    // No pin, no place.
    expect(locationLabel({ name: '', address: '', placeId: null })).toBe('');
    expect(locationLabel({ name: '', address: '', placeId: '' })).toBe('');
    expect(locationLabel(null)).toBe('');
    // The chat card, the reminder, and the RSVP email's line (answers/service.ts) all read it.
    const pinned = view({ location: pin() });
    expect(eventCardText(pinned)).toBe('Practice · Tue, Oct 13 at 6:00 PM · Pinned on Google Maps');
    expect(reminderBody(pinned, noon)).toBe('Reminder: Practice today at 6:00 PM · Pinned on Google Maps');
    expect(reminderBody(pinned, noon, ['Emma'])).toBe('Emma: Practice today at 6:00 PM · Pinned on Google Maps');
    // As read from the event document.
    expect(locationLabel(eventView({ title: 'Practice', location: pin() }).location)).toBe('Pinned on Google Maps');
  });

  it('counts a new pin as a new place', () => {
    // A pin where there was a name and address.
    expect(eventChangedBody(view(), view({ location: pin() }))).toBe('Practice location changed: Pinned on Google Maps');
    // One pin to another, with no name: once, nothing changed.
    expect(eventChangedBody(view({ location: pin() }), view({ location: pin('ChIJpin2') }))).toBe(
      'Practice location changed: Pinned on Google Maps',
    );
    // The pin moved under the same name: Directions go somewhere else.
    expect(eventChangedBody(view({ location: named('ChIJpin1') }), view({ location: named('ChIJpin2') }))).toBe(
      'Practice location changed: Riverside Park',
    );
    expect(eventChangedBody(view({ location: named() }), view({ location: named('ChIJpin1') }))).toBe(
      'Practice location changed: Riverside Park',
    );
    expect(timeOrPlaceChanged(view({ location: named('ChIJpin1') }), view({ location: named('ChIJpin2') }))).toBe(true);
    // Moved, and to a new pin: the line names the place.
    const later = { startMs: Date.parse('2026-10-13T23:30:00Z'), endMs: Date.parse('2026-10-14T01:00:00Z') };
    expect(eventChangedBody(view({ location: pin() }), view({ ...later, location: pin('ChIJpin2') }))).toBe(
      'Practice moved to Tue, Oct 13 at 6:30 PM · Pinned on Google Maps',
    );
    // The pin taken away.
    expect(eventChangedBody(view({ location: pin() }), view({ location: null }))).toBe('Practice location removed');
  });

  it('is the same place when the pin is', () => {
    expect(eventChangedBody(view({ location: pin() }), view({ location: pin() }))).toBeNull();
    expect(eventChangedBody(view({ location: pin() }), view({ location: pin(), title: 'Practice!' }))).toBeNull();
    // No pin is no pin, however it's stored.
    expect(eventChangedBody(view({ location: named() }), view({ location: named(null) }))).toBeNull();
    expect(timeOrPlaceChanged(view({ location: named() }), view({ location: named(null) }))).toBe(false);
  });
});

describe('a note on where exactly, once there (#163)', () => {
  const park = (note?: string) => ({ name: 'Riverside Park', address: '1 River Rd', ...(note === undefined ? {} : { note }) });
  const noon = Date.parse('2026-10-13T17:00:00Z');

  it('follows the place in notices, emails and chat cards', () => {
    expect(locationLabel(park('Field 4'))).toBe('Riverside Park (Field 4)');
    expect(locationLabel({ name: '', address: '1 River Rd', note: ' In the back ' })).toBe('1 River Rd (In the back)');
    expect(locationLabel({ name: '', address: '', placeId: 'ChIJpin1', note: 'Gym B' })).toBe('Pinned on Google Maps (Gym B)');
    // No note, or a blank one, is the place alone; a note with no place is nothing.
    expect(locationLabel(park())).toBe('Riverside Park');
    expect(locationLabel(park('  '))).toBe('Riverside Park');
    expect(locationLabel({ name: '', address: '', note: 'Field 4' })).toBe('');
    const noted = view({ location: park('Field 4') });
    expect(eventCardText(noted)).toBe('Practice · Tue, Oct 13 at 6:00 PM · Riverside Park (Field 4)');
    expect(reminderBody(noted, noon)).toBe('Reminder: Practice today at 6:00 PM · Riverside Park (Field 4)');
    expect(unansweredBody(noted, noon, ['Emma'])).toBe("Emma hasn't RSVP'd yet: Practice today at 6:00 PM · Riverside Park (Field 4)");
    // As read from the event document.
    expect(locationLabel(eventView({ title: 'Practice', location: park('Field 4') }).location)).toBe('Riverside Park (Field 4)');
  });

  it('counts a new note as a new place, since it says where to go', () => {
    expect(eventChangedBody(view({ location: park('Field 4') }), view({ location: park('Field 2') }))).toBe(
      'Practice location changed: Riverside Park (Field 2)',
    );
    expect(eventChangedBody(view({ location: park() }), view({ location: park('Field 2') }))).toBe(
      'Practice location changed: Riverside Park (Field 2)',
    );
    expect(eventChangedBody(view({ location: park('Field 4') }), view({ location: park() }))).toBe(
      'Practice location changed: Riverside Park',
    );
    expect(timeOrPlaceChanged(view({ location: park('Field 4') }), view({ location: park('Field 2') }))).toBe(true);
    // Moved, with a new note: the line says where.
    const later = { startMs: Date.parse('2026-10-13T23:30:00Z'), endMs: Date.parse('2026-10-14T01:00:00Z') };
    expect(eventChangedBody(view({ location: park('Field 4') }), view({ ...later, location: park('Field 2') }))).toBe(
      'Practice moved to Tue, Oct 13 at 6:30 PM · Riverside Park (Field 2)',
    );
  });

  it('is the same place when the note is, however it is stored', () => {
    expect(eventChangedBody(view({ location: park('Field 4') }), view({ location: park('Field 4'), title: 'Practice!' }))).toBeNull();
    expect(eventChangedBody(view({ location: park() }), view({ location: park('') }))).toBeNull();
    expect(timeOrPlaceChanged(view({ location: park(' Field 4') }), view({ location: park('Field 4') }))).toBe(false);
  });
});

describe('reminders (SCHED-8)', () => {
  const start = view().startMs;
  const min = 60_000;

  it('finds the next reminder still ahead', () => {
    expect(nextReminderAtMs(view(), start - 2 * 86_400_000)).toBe(start - 1440 * min);
    expect(nextReminderAtMs(view(), start - 1440 * min)).toBe(start - 60 * min);
    expect(nextReminderAtMs(view(), start - 30 * min)).toBeNull();
    expect(nextReminderAtMs(view({ canceled: true }), start - 2 * 86_400_000)).toBeNull();
    expect(nextReminderAtMs(view({ reminderOffsets: [] }), 0)).toBeNull();
  });

  it('keeps a just-due reminder within the grace', () => {
    expect(nextReminderAtMs(view(), start - 58 * min, 5 * min)).toBe(start - 60 * min);
    expect(nextReminderAtMs(view(), start - 50 * min, 5 * min)).toBeNull();
  });

  it("skips a reminder the write made that was already due, and keeps the grace for one the event had (#180)", () => {
    const grace = 5 * min;
    // Made 2 minutes after its 1-day reminder fell due: that one is skipped,
    // and the hour before is next; with no hour, there's none.
    const made = start - 1438 * min;
    expect(nextReminderAtMs(view(), made, grace, { atMs: made, had: null })).toBe(start - 60 * min);
    expect(nextReminderAtMs(view({ reminderOffsets: [1440] }), made, grace, { atMs: made, had: null })).toBeNull();
    // Without the write it would have gone out within a tick, as before #180.
    expect(nextReminderAtMs(view(), made, grace)).toBe(start - 1440 * min);
    // A title edit then: the event had it, and the tick may not have sent it yet.
    expect(nextReminderAtMs(view(), made, grace, { atMs: made, had: view({ title: 'Old' }) })).toBe(start - 1440 * min);
    // Moved from a day later, or the 1-day reminder just picked: the edit made it, already due.
    const dayLater = view({ startMs: start + 86_400_000, endMs: view().endMs + 86_400_000 });
    expect(nextReminderAtMs(view(), made, grace, { atMs: made, had: dayLater })).toBe(start - 60 * min);
    expect(nextReminderAtMs(view(), made, grace, { atMs: made, had: view({ reminderOffsets: [60] }) })).toBe(start - 60 * min);
    // A canceled event had none.
    expect(nextReminderAtMs(view(), made, grace, { atMs: made, had: view({ canceled: true }) })).toBe(start - 60 * min);
    // A time after the write still counts when the trigger runs a few minutes late.
    expect(nextReminderAtMs(view(), start - 1438 * min, grace, { atMs: start - 1441 * min, had: null })).toBe(start - 1440 * min);
  });

  it('sends the latest due reminder, only before the start', () => {
    expect(dueReminderOffset(view(), start - 2000 * min)).toBeNull();
    expect(dueReminderOffset(view(), start - 1440 * min)).toBe(1440);
    expect(dueReminderOffset(view(), start - 10 * min)).toBe(60);
    expect(dueReminderOffset(view(), start)).toBeNull();
    expect(dueReminderOffset(view({ canceled: true }), start - 10 * min)).toBeNull();
  });

  it('sends an all-day event\'s at 6 PM the evening before, never at midnight', () => {
    // Sat, Oct 17, 2026, all day in Chicago: midnight CDT is 05:00Z.
    const tournament = view({
      title: 'Tournament',
      allDay: true,
      startMs: Date.parse('2026-10-17T05:00:00Z'),
      endMs: Date.parse('2026-10-18T05:00:00Z'),
      startDate: '2026-10-17',
      location: null,
      reminderOffsets: [15, 60, 120, 1440, 2880, 10080],
    });
    // Fri 6 PM CDT is 23:00Z, once for 15 min to 1 day; Thu's and the
    // week before's at 6 PM too.
    expect(reminderTimes(tournament).map((r) => [r.offset, new Date(r.atMs).toISOString()])).toEqual([
      [10080, '2026-10-10T23:00:00.000Z'],
      [2880, '2026-10-15T23:00:00.000Z'],
      [15, '2026-10-16T23:00:00.000Z'],
    ]);
    const friday6pm = Date.parse('2026-10-16T23:00:00Z');
    expect(nextReminderAtMs(tournament, friday6pm - 60 * min)).toBe(friday6pm);
    expect(dueReminderOffset(tournament, friday6pm - min)).toBe(2880);
    expect(dueReminderOffset(tournament, friday6pm)).toBe(15);
    expect(reminderBody(tournament, friday6pm)).toBe('Reminder: Tournament tomorrow');
    // Midnight, when the old reminder went: nothing new is due.
    expect(nextReminderAtMs(tournament, friday6pm + min)).toBeNull();
    // An hour before, from the 1.0 app or an import: 6 PM the evening before.
    expect(nextReminderAtMs({ ...tournament, reminderOffsets: [60] }, 0)).toBe(friday6pm);
  });

  it('keeps 6 PM across a time change: the evening before the fall-back day', () => {
    // Sun, Nov 1, 2026 all day in Chicago; Sat 6 PM is still CDT (23:00Z).
    const fall = view({
      allDay: true,
      startMs: Date.parse('2026-11-01T05:00:00Z'),
      endMs: Date.parse('2026-11-02T06:00:00Z'),
      startDate: '2026-11-01',
      reminderOffsets: [1440, 10080],
    });
    expect(reminderTimes(fall).map((r) => new Date(r.atMs).toISOString())).toEqual([
      '2026-10-25T23:00:00.000Z',
      '2026-10-31T23:00:00.000Z',
    ]);
  });

  it("says tomorrow by the calendar, the evening before a spring-forward day", () => {
    // Sun, Mar 8, 2026 is 23 hours long in Chicago: 1:00 AM CST is 07:00Z.
    const early = view({ startMs: Date.parse('2026-03-08T07:00:00Z'), endMs: Date.parse('2026-03-08T08:00:00Z'), location: null });
    // Sat, Mar 7, 11:00 PM CST: now + 24 h is already Mar 9.
    expect(reminderBody(early, Date.parse('2026-03-08T05:00:00Z'))).toBe('Reminder: Practice tomorrow at 1:00 AM');
    // And the evening before a fall-back day (25 hours long).
    const fall = view({ startMs: Date.parse('2026-11-01T23:30:00Z'), endMs: Date.parse('2026-11-02T00:30:00Z'), location: null });
    expect(reminderBody(fall, Date.parse('2026-11-01T04:30:00Z'))).toBe('Reminder: Practice tomorrow at 5:30 PM');
  });

  it('dedupes per offset and start time', () => {
    expect(reminderDedupeKey('e1', 60, 1_700_000_000_500)).toBe('e1_r60_1700000000');
  });
});

describe("a time zone the server doesn't know (#150)", () => {
  // An all-day event in a zone only a modified app could save once stopped
  // every team's reminders: working out its reminder threw, on every tick.
  const tournament = {
    title: 'Tournament',
    allDay: true,
    startDate: '2026-10-17',
    endDate: '2026-10-17',
    startAt: Timestamp.fromMillis(Date.parse('2026-10-17T00:00:00Z')),
    endAt: Timestamp.fromMillis(Date.parse('2026-10-18T00:00:00Z')),
    reminderOffsets: [1440],
  };

  it('reads as UTC, as the app reads it', () => {
    expect(knownZone(CHI)).toBe(CHI);
    for (const z of ['Mars/Olympus', '', null, undefined, 42]) expect(knownZone(z)).toBe('UTC');
    expect(eventView({ ...tournament, timeZone: 'Mars/Olympus' }).timeZone).toBe('UTC');
    expect(eventView({ ...tournament, timeZone: CHI }).timeZone).toBe(CHI);
  });

  it("still gives the event's reminders and their wording", () => {
    const v = eventView({ ...tournament, timeZone: 'Mars/Olympus' });
    // 6 PM the evening before, in UTC.
    const at = Date.parse('2026-10-16T18:00:00Z');
    expect(reminderTimes(v)).toEqual([{ offset: 1440, atMs: at }]);
    expect(dueReminderOffset(v, at)).toBe(1440);
    expect(reminderBody(v, at)).toBe('Reminder: Tournament tomorrow');
    expect(startedBefore(v, at)).toBe(false);
    const timed = eventView({ title: 'Practice', startAt: Timestamp.fromMillis(Date.parse('2026-10-13T23:00:00Z')), timeZone: 'Mars/Olympus' });
    expect(reminderBody(timed, Date.parse('2026-10-13T22:00:00Z'))).toBe('Reminder: Practice today at 11:00 PM');
    // The zone as stored, as the server read it before: that threw.
    expect(() => reminderTimes({ ...v, timeZone: 'Mars/Olympus' })).toThrow(RangeError);
  });
});

describe('counts (SCHED-1, PLAYER-6)', () => {
  const rows = [
    { participantType: 'member', status: 'going' },
    { participantType: 'member', status: 'maybe' },
    { participantType: 'player', status: 'going' },
    { participantType: 'player', status: 'not_going' },
    { participantType: 'player', status: 'bogus' },
  ];

  it('counts players, and everyone else apart, on every event (D34)', () => {
    expect(countsOf(rows)).toEqual({
      rsvpCounts: { going: 1, maybe: 0, notGoing: 1 },
      staffCounts: { going: 1, maybe: 1, notGoing: 0 },
    });
  });

  it('counts members apart on an old adult event too: rsvpFor is gone', () => {
    // An old 'members' event's answers are all members' own: "others".
    expect(countsOf(rows.filter((r) => r.participantType === 'member'))).toEqual({
      rsvpCounts: { going: 0, maybe: 0, notGoing: 0 },
      staffCounts: { going: 1, maybe: 1, notGoing: 0 },
    });
  });

  it('recounts only when the answer changed', () => {
    const r = { status: 'going', participantType: 'member', note: '' };
    expect(rsvpCountChanged(r, { ...r, note: 'Late' })).toBe(false);
    expect(rsvpCountChanged(r, { ...r, eventStartAt: 1 })).toBe(false);
    expect(rsvpCountChanged(r, { ...r, status: 'maybe' })).toBe(true);
    expect(rsvpCountChanged(undefined, r)).toBe(true);
    expect(rsvpCountChanged(r, undefined)).toBe(true);
  });
});

describe("coaches hear when a player can't go (#197)", () => {
  const HOUR = 3_600_000;
  const start = Date.parse('2026-10-13T23:00:00Z'); // Tue, Oct 13, 6:00 PM in Chicago
  const player = (status: string, extra: object = {}) => ({ participantType: 'player', participantId: 'sam', status, ...extra });

  it('tells them of Not going whatever the answer was before, and of Going turned to Maybe', () => {
    // The owner's case: Going, then Not going six hours before.
    expect(notGoingChange(player('going'), player('not_going'))).toEqual({ from: 'going', to: 'not_going' });
    expect(notGoingChange(player('maybe'), player('not_going'))).toEqual({ from: 'maybe', to: 'not_going' });
    // No answer before counts too (the owner, 2026-12-18).
    expect(notGoingChange(undefined, player('not_going'))).toEqual({ from: null, to: 'not_going' });
    expect(notGoingChange(player('going'), player('maybe'))).toEqual({ from: 'going', to: 'maybe' });
  });

  it('tells them nothing of any other write', () => {
    // A first Maybe, and Not going softened to Maybe.
    expect(notGoingChange(undefined, player('maybe'))).toBeNull();
    expect(notGoingChange(player('not_going'), player('maybe'))).toBeNull();
    // Toward Going, and no change at all (a note, a moved event's start).
    expect(notGoingChange(player('not_going'), player('going'))).toBeNull();
    expect(notGoingChange(player('maybe'), player('going'))).toBeNull();
    expect(notGoingChange(undefined, player('going'))).toBeNull();
    expect(notGoingChange(player('not_going'), player('not_going', { note: 'Sick' }))).toBeNull();
    expect(notGoingChange(player('maybe'), player('maybe', { eventStartAt: 1 }))).toBeNull();
    // A cleared answer is no answer, not Not going.
    expect(notGoingChange(player('going'), undefined)).toBeNull();
    expect(notGoingChange(undefined, undefined)).toBeNull();
  });

  it("reads a member's own answer the same way, for a coach where coaches RSVP too (#199), and no other kind", () => {
    // Whether it tells anyone is the alert's to decide: only a coach's, on
    // a team that asks its coaches.
    const own = (status: string) => ({ participantType: 'member', participantId: 'coach', status });
    expect(notGoingChange(own('going'), own('not_going'))).toEqual({ from: 'going', to: 'not_going' });
    expect(notGoingChange(undefined, own('not_going'))).toEqual({ from: null, to: 'not_going' });
    expect(notGoingChange(own('going'), own('maybe'))).toEqual({ from: 'going', to: 'maybe' });
    expect(notGoingChange(undefined, own('maybe'))).toBeNull();
    expect(notGoingChange(own('not_going'), own('going'))).toBeNull();
    // An answer of another kind under the same ID isn't what it changed from.
    expect(notGoingChange(player('going'), { ...own('not_going'), participantId: 'sam' })).toEqual({ from: null, to: 'not_going' });
    const guest = (status: string) => ({ participantType: 'guest', participantId: 'x', status });
    expect(notGoingChange(guest('going'), guest('not_going'))).toBeNull();
  });

  it("reads the team's window, 24 hours unless its admins picked one of the choices", () => {
    expect(notGoingAlertHoursOf(undefined)).toBe(24);
    expect(notGoingAlertHoursOf({})).toBe(24);
    for (const hours of [12, 24, 48, 0]) expect(notGoingAlertHoursOf({ notGoingAlertHours: hours })).toBe(hours);
    for (const bad of [6, 72, -1, '12', null, true]) expect(notGoingAlertHoursOf({ notGoingAlertHours: bad })).toBe(24);
  });

  it('counts an answer inside the window, up to the start and not after', () => {
    const e = view();
    // Six hours before, the owner's case, and at the window's edge.
    expect(inNotGoingAlertWindow(e, start - 6 * HOUR, 24)).toBe(true);
    expect(inNotGoingAlertWindow(e, start - 24 * HOUR, 24)).toBe(true);
    expect(inNotGoingAlertWindow(e, start - 24 * HOUR - 1, 24)).toBe(false);
    expect(inNotGoingAlertWindow(e, start - 1, 24)).toBe(true);
    // Started: changing answers then is taking attendance.
    expect(inNotGoingAlertWindow(e, start, 24)).toBe(false);
    expect(inNotGoingAlertWindow(e, start + HOUR, 24)).toBe(false);
  });

  it("goes by the hours the team's admins picked, and any time means any time before the start", () => {
    const e = view();
    expect(inNotGoingAlertWindow(e, start - 13 * HOUR, 12)).toBe(false);
    expect(inNotGoingAlertWindow(e, start - 11 * HOUR, 12)).toBe(true);
    expect(inNotGoingAlertWindow(e, start - 30 * HOUR, 48)).toBe(true);
    expect(inNotGoingAlertWindow(e, start - 49 * HOUR, 48)).toBe(false);
    expect(inNotGoingAlertWindow(e, start - 30 * 24 * HOUR, 0)).toBe(true);
    expect(inNotGoingAlertWindow(e, start + 1, 0)).toBe(false);
  });

  it('never counts a canceled event, or one with no start', () => {
    expect(inNotGoingAlertWindow(view({ canceled: true }), start - HOUR, 24)).toBe(false);
    expect(inNotGoingAlertWindow(view({ canceled: true }), start - HOUR, 0)).toBe(false);
    expect(inNotGoingAlertWindow(view({ startMs: 0 }), start - HOUR, 0)).toBe(false);
  });

  it("counts an all-day event through its first day, since it has no start time", () => {
    const chicago = (date: string, time: string) => wallTimeToMs(date, time, CHI);
    const tournament = view({ title: 'Tournament', allDay: true, startDate: '2026-10-17', startMs: chicago('2026-10-17', '00:00') });
    // The evening before, and that morning, with the bus about to leave.
    expect(inNotGoingAlertWindow(tournament, chicago('2026-10-16', '19:00'), 24)).toBe(true);
    expect(inNotGoingAlertWindow(tournament, chicago('2026-10-17', '07:00'), 24)).toBe(true);
    expect(inNotGoingAlertWindow(tournament, chicago('2026-10-17', '07:00'), 12)).toBe(true);
    // Two days before is outside 24 hours, and the day after is too late.
    expect(inNotGoingAlertWindow(tournament, chicago('2026-10-15', '19:00'), 24)).toBe(false);
    expect(inNotGoingAlertWindow(tournament, chicago('2026-10-18', '07:00'), 0)).toBe(false);
  });

  it("words the line with the app's answers, and what the answer was before (NOTIF-5)", () => {
    const e = view();
    const sixBefore = start - 6 * HOUR;
    expect(notGoingBody('Sam Rivera', { from: null, to: 'not_going' }, e, sixBefore)).toBe(
      "Sam Rivera can't go: Practice today at 6:00 PM",
    );
    expect(notGoingBody('Sam Rivera', { from: 'going', to: 'not_going' }, e, sixBefore)).toBe(
      "Sam Rivera changed from Going to Can't go: Practice today at 6:00 PM",
    );
    expect(notGoingBody('Sam Rivera', { from: 'maybe', to: 'not_going' }, e, sixBefore)).toBe(
      "Sam Rivera changed from Maybe to Can't go: Practice today at 6:00 PM",
    );
    expect(notGoingBody('Sam Rivera', { from: 'going', to: 'maybe' }, e, sixBefore)).toBe(
      'Sam Rivera changed from Going to Maybe: Practice today at 6:00 PM',
    );
  });

  it("carries the answer's note, trimmed, and words a note that follows (#198)", () => {
    const e = view();
    const sixBefore = start - 6 * HOUR;
    expect(notGoingBody('Sam Rivera', { from: 'going', to: 'not_going' }, e, sixBefore, '  Out of town ')).toBe(
      'Sam Rivera changed from Going to Can\'t go: Practice today at 6:00 PM · "Out of town"',
    );
    expect(notGoingBody('Sam Rivera', { from: null, to: 'not_going' }, e, sixBefore, '   ')).toBe(
      "Sam Rivera can't go: Practice today at 6:00 PM",
    );
    expect(noteFollowUpBody('Sam Rivera', ' Out of town ', e, sixBefore)).toBe(
      'Sam Rivera\'s note: "Out of town" · Practice today at 6:00 PM',
    );
    expect(noteFollowUpBody('', 'Sick', e, start - 20 * HOUR)).toBe('A player\'s note: "Sick" · Practice tomorrow at 6:00 PM');
    expect(noteTextOf('  Late ')).toBe('Late');
    expect(noteTextOf(undefined)).toBe('');
    expect(noteTextOf(5)).toBe('');
  });

  it("says the day as it is from when the answer was given, in the event's zone", () => {
    const e = view();
    expect(notGoingBody('Sam', { from: null, to: 'not_going' }, e, start - 20 * HOUR)).toBe(
      "Sam can't go: Practice tomorrow at 6:00 PM",
    );
    expect(notGoingBody('Sam', { from: null, to: 'not_going' }, e, start - 5 * 24 * HOUR)).toBe(
      "Sam can't go: Practice on Tue, Oct 13 at 6:00 PM",
    );
    const tournament = view({ title: 'Tournament', allDay: true, startDate: '2026-10-17', startMs: wallTimeToMs('2026-10-17', '00:00', CHI) });
    expect(notGoingBody('Sam', { from: 'going', to: 'not_going' }, tournament, wallTimeToMs('2026-10-16', '19:00', CHI))).toBe(
      "Sam changed from Going to Can't go: Tournament tomorrow",
    );
    // An answer with no name on it still says something.
    expect(notGoingBody('  ', { from: null, to: 'not_going' }, e, start - HOUR)).toBe("A player can't go: Practice today at 6:00 PM");
  });

  it('is for the owner, the admins, and the coaches the admins made, nobody else', () => {
    expect(coachOrAdmin({ role: 'owner' })).toBe(true);
    expect(coachOrAdmin({ role: 'admin' })).toBe(true);
    expect(coachOrAdmin({ role: 'member', coach: true })).toBe(true);
    // An owner or admin who isn't marked a coach still runs the team.
    expect(coachOrAdmin({ role: 'owner', coach: false })).toBe(true);
    expect(coachOrAdmin({ role: 'admin', coach: false })).toBe(true);
    expect(coachOrAdmin({ role: 'member' })).toBe(false);
    expect(coachOrAdmin({ role: 'member', coach: false })).toBe(false);
    expect(coachOrAdmin({ role: 'participant' })).toBe(false);
    expect(coachOrAdmin({})).toBe(false);
  });
});

describe('events trigger early exit (ARCH §6.4)', () => {
  const base = { groupId: 'g', title: 'Practice', startAt: Timestamp.fromMillis(1000), rsvpCounts: { going: 0 } };

  it('skips changes only Functions make', () => {
    expect(eventNeedsFollowUp(base, { ...base, rsvpCounts: { going: 1 } })).toBe(false);
    expect(eventNeedsFollowUp(base, { ...base, staffCounts: { going: 1 }, nextReminderAt: Timestamp.now() })).toBe(false);
    expect(eventNeedsFollowUp(base, { ...base, messageId: 'e1', updatedAt: Timestamp.now() })).toBe(false);
    expect(eventNeedsFollowUp(base, { ...base, startAt: Timestamp.fromMillis(1000) })).toBe(false);
  });

  it('follows up creates, real edits, and deletes', () => {
    expect(eventNeedsFollowUp(undefined, base)).toBe(true);
    expect(eventNeedsFollowUp(base, { ...base, title: 'Scrimmage' })).toBe(true);
    expect(eventNeedsFollowUp(base, { ...base, startAt: Timestamp.fromMillis(2000) })).toBe(true);
    expect(eventNeedsFollowUp(base, undefined)).toBe(true);
    expect(eventNeedsFollowUp(undefined, undefined)).toBe(false);
  });

  it('follows up the last of several added together, when the person is done (#224)', () => {
    const more = { ...base, addedWith: 'e1', moreComing: true };
    expect(eventNeedsFollowUp(more, { ...more, moreComing: false })).toBe(true);
    expect(runOf(more)).toEqual({ id: 'e1', more: true });
    expect(runOf({ ...more, moreComing: false })).toEqual({ id: 'e1', more: false });
    expect(runOf({ ...base, addedWith: 'e1' })).toEqual({ id: 'e1', more: false });
    for (const alone of [undefined, base, { ...base, addedWith: null }, { ...base, addedWith: '' }, { ...base, moreComing: true }]) {
      expect(runOf(alone)).toBeNull();
    }
  });

  it('leaves series events to saveEventSeries', () => {
    const series = { ...base, seriesId: 's1' };
    expect(eventNeedsFollowUp(undefined, series)).toBe(false);
    expect(eventNeedsFollowUp(series, { ...series, title: 'Scrimmage' })).toBe(false);
  });
});

describe('events made after they started (#17)', () => {
  const chicago = (date: string, time: string) => wallTimeToMs(date, time, 'America/Chicago');
  const now = chicago('2026-11-16', '18:30');
  const timed = (start: number) => eventView({ title: 'Practice', startAt: Timestamp.fromMillis(start), timeZone: 'America/Chicago' });
  const allDay = (date: string) =>
    eventView({ title: 'Tournament', allDay: true, startDate: date, startAt: Timestamp.fromMillis(chicago(date, '00:00')), timeZone: 'America/Chicago' });

  it('counts a timed event as started once its start has passed', () => {
    expect(startedBefore(timed(chicago('2026-11-16', '18:00')), now)).toBe(true);
    expect(startedBefore(timed(chicago('2026-11-16', '18:30')), now)).toBe(false);
    expect(startedBefore(timed(chicago('2026-11-17', '18:00')), now)).toBe(false);
  });

  it("counts an all-day event as started only on a day before today in its zone", () => {
    expect(startedBefore(allDay('2026-11-15'), now)).toBe(true);
    // Today is still ahead all day, though its midnight has passed.
    expect(startedBefore(allDay('2026-11-16'), now)).toBe(false);
    // 11:30 PM in Chicago is already the 17th in UTC: the event's zone decides.
    expect(startedBefore(allDay('2026-11-16'), chicago('2026-11-16', '23:30'))).toBe(false);
  });
});

describe('who hears about an event (SCHED-6, SCHED-8, PLAYER-7, Q14)', () => {
  const members = [
    { uid: 'coach', coach: true },
    { uid: 'maria', coach: false },
    { uid: 'dan', coach: false },
    { uid: 'aunt', coach: false },
  ];
  const links = [
    { uid: 'maria', playerId: 'emma' },
    { uid: 'maria', playerId: 'liam', relation: 'guardian' },
    { uid: 'dan', playerId: 'ava' },
  ];
  const playerNames = new Map([['emma', 'Emma'], ['liam', 'Liam'], ['ava', 'Ava']]);
  const sorted = (m: Map<string, string[]>) => Object.fromEntries([...m.entries()].sort());

  it('on a team, only players\' answers decide (PLAYER-6); in a group, everyone\'s', () => {
    const rsvps = [
      { participantId: 'coach', participantType: 'member', status: 'not_going' },
      { participantId: 'aunt', participantType: 'member', status: 'not_going' },
      { participantId: 'ava', participantType: 'player', status: 'not_going' },
    ];
    expect([...statusesOf(rsvps, 'team')]).toEqual([['ava', 'not_going']]);
    // A missing kind is a team.
    expect([...statusesOf(rsvps, undefined)]).toEqual([['ava', 'not_going']]);
    expect(statusesOf(rsvps, 'group').size).toBe(3);
    // A coach and an unlinked member whose old member answer is Not going
    // still hear on a team; Dan, whose player said Not going, doesn't.
    for (const mode of ['change', 'reminder'] as const) {
      expect(sorted(audienceOf({ members, links, playerNames, statuses: statusesOf(rsvps, 'team'), mode }))).toEqual({
        aunt: [],
        coach: [],
        maria: ['Emma', 'Liam'],
      });
    }
    // In a group, a member who said Not going doesn't.
    const inGroup = audienceOf({
      members,
      links: [],
      playerNames: new Map(),
      statuses: statusesOf(rsvps, 'group'),
      mode: 'reminder',
    });
    expect(inGroup.has('aunt')).toBe(false);
    expect(inGroup.has('maria')).toBe(true);
  });

  it('with no player links: everyone but Not going, no answer counting', () => {
    const statuses = new Map([['maria', 'not_going'], ['dan', 'maybe']]);
    for (const mode of ['change', 'reminder'] as const) {
      expect(sorted(audienceOf({ members, links: [], playerNames, statuses, mode }))).toEqual({
        aunt: [],
        coach: [],
        dan: [],
      });
    }
  });

  it('guardians named per player still coming; coaches and unlinked members by their own answer', () => {
    const statuses = new Map([['liam', 'not_going'], ['ava', 'not_going'], ['coach', 'going']]);
    for (const mode of ['change', 'reminder'] as const) {
      // Dan's only player said Not going; the aunt isn't linked and didn't say Not going.
      expect(sorted(audienceOf({ members, links, playerNames, statuses, mode }))).toEqual({
        aunt: [],
        coach: [],
        maria: ['Emma'],
      });
    }
    expect(audienceOf({ members, links, playerNames, statuses: new Map([['aunt', 'not_going']]), mode: 'reminder' }).has('aunt')).toBe(false);
  });

  it('a member who is the player hears plainly, by the player\'s answer, not their own', () => {
    const asPlayer = [...links, { uid: 'aunt', playerId: 'zoe', relation: 'self' }];
    const names = new Map([...playerNames, ['zoe', 'Zoe']]);
    expect(audienceOf({ members, links: asPlayer, playerNames: names, statuses: new Map(), mode: 'reminder' }).get('aunt')).toEqual([]);
    // Zoe said Not going: the aunt hears nothing, whatever she said herself.
    const out = audienceOf({
      members,
      links: asPlayer,
      playerNames: names,
      statuses: new Map([['zoe', 'not_going'], ['aunt', 'going']]),
      mode: 'change',
    });
    expect(out.has('aunt')).toBe(false);
  });

  it('a player who is also a guardian hears "You" and their players', () => {
    const both = [...links, { uid: 'dan', playerId: 'dad', relation: 'self' }];
    const names = new Map([...playerNames, ['dad', 'Dan']]);
    expect(audienceOf({ members, links: both, playerNames: names, statuses: new Map(), mode: 'reminder' }).get('dan')).toEqual(['You', 'Ava']);
  });

  it('asks in the notification only when it is about one person with no answer (#228)', () => {
    const asks = (over: Partial<Parameters<typeof asksOf>[0]>) =>
      Object.fromEntries(
        [...asksOf({ members, links, playerNames, statuses: new Map(), mode: 'reminder', ...over })].map(([uid, a]) => [uid, a.participantId]),
      );
    // Dan has one player; Maria has two, so hers could be for either.
    expect(asks({})).toEqual({ dan: 'ava' });
    // Once Liam can't go, the reminder is about Emma alone.
    expect(asks({ statuses: new Map([['liam', 'not_going']]) })).toEqual({ dan: 'ava', maria: 'emma' });
    // Emma is going: the plain reminder still names both, so it doesn't ask;
    // one for whoever hasn't RSVP'd is about Liam alone.
    expect(asks({ statuses: new Map([['emma', 'going']]) })).toEqual({ dan: 'ava' });
    expect(asks({ statuses: new Map([['emma', 'going']]), mode: 'unanswered' })).toEqual({ dan: 'ava', maria: 'liam' });
    // Answered: nothing to ask, whatever the answer.
    for (const s of ['going', 'maybe', 'not_going']) expect(asks({ statuses: new Map([['ava', s]]) })).toEqual({});
    // Nobody read-only (#218), who can't answer.
    expect(asks({ members: members.map((m) => ({ ...m, readOnly: m.uid === 'dan' })) })).toEqual({});
  });

  it("asks people for their own answer: a player, everyone in a group, a coach the team asks (#228)", () => {
    const base = { members, links: [], playerNames, statuses: new Map<string, string>(), mode: 'reminder' as const };
    expect([...asksOf(base).keys()]).toEqual([]);
    expect([...asksOf({ ...base, group: true }).keys()]).toEqual(['coach', 'maria', 'dan', 'aunt']);
    expect(asksOf({ ...base, links: [{ uid: 'aunt', playerId: 'ava', relation: 'self' }] }).get('aunt')).toEqual({
      participantId: 'ava', name: 'Ava', self: true,
    });
    const coaches = { ...base, askedCoaches: new Set(['coach']) };
    expect(asksOf(coaches).get('coach')).toMatchObject({ participantId: 'coach', self: true });
    // A coach who hasn't answered, with a player who hasn't either: that's two.
    const both = { ...coaches, links: [{ uid: 'coach', playerId: 'ava' }] };
    expect(asksOf(both).has('coach')).toBe(false);
    expect(asksOf({ ...both, statuses: new Map([['coach', 'going']]) }).get('coach')?.participantId).toBe('ava');
  });

  it('asks no read-only member to answer (TEAM-18), who still hears of the event', () => {
    // Emma has two guardians; maria, one of them, is read-only.
    const people = members.map((m) => (m.uid === 'maria' ? { ...m, readOnly: true } : m));
    const both = [...links, { uid: 'dan', playerId: 'emma' }];
    const of = (mode: 'change' | 'reminder' | 'unanswered') =>
      sorted(audienceOf({ members: people, links: both, playerNames, statuses: new Map(), mode }));
    expect(of('unanswered')).toEqual({ dan: ['Ava', 'Emma'] });
    for (const mode of ['change', 'reminder'] as const) expect(Object.keys(of(mode))).toContain('maria');
    // In a group they'd answer for themselves, and don't.
    const group = audienceOf({ members: people, links: [], playerNames, statuses: new Map(), mode: 'unanswered', group: true });
    expect([...group.keys()].sort()).toEqual(['aunt', 'coach', 'dan']);
    // Nor are they one of the coaches a team asks (#199), if marked both ways.
    expect([...askedCoaches([{ uid: 'coach', coach: true }, { uid: 'maria', coach: true, readOnly: true }], [], playerNames)]).toEqual(['coach']);
  });

  it('ignores links to players not on the roster (pending or removed)', () => {
    const pending = [{ uid: 'aunt', playerId: 'pending1', relation: 'self' }];
    // The aunt counts as unlinked, so her own answer decides.
    expect(audienceOf({ members, links: pending, playerNames, statuses: new Map(), mode: 'reminder' }).get('aunt')).toEqual([]);
  });

  it('leaves out a coach who said Not going, unless they guard a player who is coming', () => {
    const statuses = new Map([['coach', 'not_going']]);
    const asGuardian = [...links, { uid: 'coach', playerId: 'ava' }];
    expect(audienceOf({ members, links, playerNames, statuses, mode: 'change' }).has('coach')).toBe(false);
    expect(audienceOf({ members, links: asGuardian, playerNames, statuses, mode: 'reminder' }).get('coach')).toEqual(['Ava']);
  });

  it("a parent who isn't a coach goes by their players only, even an admin (PLAYER-6)", () => {
    // Maria's players both said Not going: she hears nothing, whatever her
    // role, as she has no answer of her own to give.
    const statuses = new Map([['emma', 'not_going'], ['liam', 'not_going']]);
    expect(audienceOf({ members, links, playerNames, statuses, mode: 'reminder' }).has('maria')).toBe(false);
    // Made a coach, she goes by her own answer too.
    const asCoach = members.map((m) => (m.uid === 'maria' ? { ...m, coach: true } : m));
    expect(audienceOf({ members: asCoach, links, playerNames, statuses, mode: 'reminder' }).get('maria')).toEqual([]);
  });

  it('names both players with no answers yet, alphabetically', () => {
    const out = audienceOf({ members, links, playerNames, statuses: new Map(), mode: 'reminder' });
    expect(out.get('maria')).toEqual(['Emma', 'Liam']);
  });

  it("'unanswered' on a team: only the people of players with no answer, named per player (SCHED-8, #161)", () => {
    // Emma said Maybe and Ava Not going; Liam hasn't answered. The coach's
    // own answer doesn't count on a team (PLAYER-6).
    const statuses = statusesOf(
      [
        { participantId: 'emma', participantType: 'player', status: 'maybe' },
        { participantId: 'ava', participantType: 'player', status: 'not_going' },
        { participantId: 'coach', participantType: 'member', status: 'going' },
      ],
      'team',
    );
    expect(sorted(audienceOf({ members, links, playerNames, statuses, mode: 'unanswered' }))).toEqual({ maria: ['Liam'] });
    // Nobody has answered: each guardian for their players, and still not
    // the coach or the aunt, who answer for nobody.
    expect(sorted(audienceOf({ members, links, playerNames, statuses: new Map(), mode: 'unanswered' }))).toEqual({
      dan: ['Ava'],
      maria: ['Emma', 'Liam'],
    });
    const everyone = new Map([['emma', 'going'], ['liam', 'not_going'], ['ava', 'maybe']]);
    expect(audienceOf({ members, links, playerNames, statuses: everyone, mode: 'unanswered' }).size).toBe(0);
  });

  it("'unanswered': a player hears plainly, \"You\" beside their players, and a coach for a player they guard", () => {
    const more = [
      ...links,
      { uid: 'aunt', playerId: 'zoe', relation: 'self' },
      { uid: 'dan', playerId: 'dad', relation: 'self' },
      { uid: 'coach', playerId: 'liam' },
    ];
    const names = new Map([...playerNames, ['zoe', 'Zoe'], ['dad', 'Dan']]);
    const statuses = new Map([['emma', 'going']]);
    expect(sorted(audienceOf({ members, links: more, playerNames: names, statuses, mode: 'unanswered' }))).toEqual({
      aunt: [],
      coach: ['Liam'],
      dan: ['You', 'Ava'],
      maria: ['Liam'],
    });
    // Once Zoe and Dan's own player answer, only Ava is left for Dan.
    const later = new Map([...statuses, ['zoe', 'not_going'], ['dad', 'going']]);
    const out = audienceOf({ members, links: more, playerNames: names, statuses: later, mode: 'unanswered' });
    expect(out.has('aunt')).toBe(false);
    expect(out.get('dan')).toEqual(['Ava']);
  });

  it("'unanswered' in a group: the members with no answer of their own (TEAM-14)", () => {
    const statuses = statusesOf(
      [
        { participantId: 'coach', participantType: 'member', status: 'going' },
        { participantId: 'aunt', participantType: 'member', status: 'not_going' },
      ],
      'group',
    );
    const input = { members, links: [], playerNames: new Map<string, string>(), statuses, mode: 'unanswered' as const };
    expect(sorted(audienceOf({ ...input, group: true }))).toEqual({ dan: [], maria: [] });
    // On a team the same members hear nothing: only players answer there.
    expect(audienceOf(input).size).toBe(0);
  });
});

describe('coaches RSVP too (#199)', () => {
  // Pat owns the team; Lee is marked Coach and is Emma's parent; Ann is
  // marked Coach and plays; Dana is an admin who isn't a coach; Sam is
  // Liam's parent.
  const members = [
    { uid: 'pat', coach: true },
    { uid: 'lee', coach: true },
    { uid: 'ann', coach: true },
    { uid: 'dana', coach: false },
    { uid: 'sam', coach: false },
  ];
  const links = [
    { uid: 'lee', playerId: 'emma' },
    { uid: 'ann', playerId: 'annp', relation: 'self' },
    { uid: 'sam', playerId: 'liam' },
  ];
  const playerNames = new Map([['emma', 'Emma'], ['liam', 'Liam'], ['annp', 'Ann']]);
  const asked = askedCoaches(members, links, playerNames);
  const sorted = (m: Map<string, string[]>) => Object.fromEntries([...m.entries()].sort());
  const SINCE = Date.parse('2026-12-01T18:00:00Z');
  const own = (uid: string, status: string, updatedMs?: number) => ({ participantId: uid, participantType: 'member', status, updatedMs });
  const player = (id: string, status: string) => ({ participantId: id, participantType: 'player', status });

  it('is a team setting: on only when it is true, and never in a basic group', () => {
    expect(asksCoaches({ coachesRsvp: true, kind: 'team' })).toBe(true);
    // An old team doc with no kind is a team.
    expect(asksCoaches({ coachesRsvp: true })).toBe(true);
    expect(asksCoaches({ coachesRsvp: true, kind: 'group' })).toBe(false);
    expect(asksCoaches({ coachesRsvp: true, kind: 'direct' })).toBe(false);
    for (const off of [false, undefined, null, 'true', 1]) expect(asksCoaches({ coachesRsvp: off, kind: 'team' })).toBe(false);
    expect(asksCoaches({})).toBe(false);
    expect(asksCoaches(undefined)).toBe(false);
  });

  it("a coach is whoever the admins marked Coach, and the owner until someone says otherwise, as the app's Membership.isCoach reads it", () => {
    expect(isCoach({ role: 'member', coach: true })).toBe(true);
    expect(isCoach({ role: 'owner' })).toBe(true);
    expect(isCoach({ role: 'owner', coach: false })).toBe(false);
    expect(isCoach({ role: 'admin' })).toBe(false);
    expect(isCoach({ role: 'admin', coach: true })).toBe(true);
    expect(isCoach({ role: 'member' })).toBe(false);
    expect(isCoach({ role: 'member', coach: 'yes' })).toBe(false);
    expect(isCoach({})).toBe(false);
  });

  it('asks every coach but one who plays, who answers on their player\'s row', () => {
    expect([...asked].sort()).toEqual(['lee', 'pat']);
    // A link to a player who isn't on the roster (pending or removed) doesn't make them a player.
    expect([...askedCoaches(members, links, new Map([['emma', 'Emma']]))].sort()).toEqual(['ann', 'lee', 'pat']);
    // A guardian's link never does.
    expect(askedCoaches([{ uid: 'lee', coach: true }], [{ uid: 'lee', playerId: 'emma', relation: 'guardian' }], playerNames).has('lee')).toBe(true);
    expect(askedCoaches([], links, playerNames).size).toBe(0);
  });

  it("counts a coach's own answer only from a coach who's asked, and only one given since the team turned it on", () => {
    const rsvps = [
      player('emma', 'going'),
      own('pat', 'not_going', SINCE + 1000),
      // From before RSVPs were players only: hidden.
      own('lee', 'not_going', SINCE - 86_400_000),
      // A coach who plays, an admin, and a parent: nobody asks them.
      own('ann', 'not_going', SINCE + 1000),
      own('dana', 'not_going', SINCE + 1000),
      own('sam', 'not_going', SINCE + 1000),
    ];
    const coaches = { uids: asked, sinceMs: SINCE };
    expect(sorted(new Map([...statusesOf(rsvps, 'team', coaches)].map(([k, v]) => [k, [v]])))).toEqual({
      emma: ['going'],
      pat: ['not_going'],
    });
    // Given the moment it was turned on, and one with no time yet, count.
    expect(statusesOf([own('lee', 'maybe', SINCE)], 'team', coaches).get('lee')).toBe('maybe');
    expect(statusesOf([own('lee', 'maybe')], 'team', coaches).get('lee')).toBe('maybe');
    expect(statusesOf([own('lee', 'maybe', 0)], 'team', coaches).get('lee')).toBe('maybe');
    // Off (no coaches passed), or nobody asked: players alone, as before.
    expect([...statusesOf(rsvps, 'team').keys()]).toEqual(['emma']);
    expect([...statusesOf(rsvps, 'team', { uids: new Set<string>(), sinceMs: 0 }).keys()]).toEqual(['emma']);
    // A group is as it was, whatever is passed.
    expect(statusesOf(rsvps, 'group', coaches).size).toBe(rsvps.length);
  });

  it("a coach's own Can't go stops that event's reminders and change notices for them, except for a player of theirs who isn't Can't go", () => {
    const coaches = { uids: asked, sinceMs: SINCE };
    const input = { members, links, playerNames, askedCoaches: asked };
    for (const mode of ['change', 'reminder'] as const) {
      // Pat can't go and has no player: nothing. Lee can't go, but Emma hasn't said: Lee hears, named for Emma.
      const some = statusesOf([own('pat', 'not_going', SINCE + 1), own('lee', 'not_going', SINCE + 1)], 'team', coaches);
      expect(sorted(audienceOf({ ...input, statuses: some, mode }))).toEqual({ ann: [], dana: [], lee: ['Emma'], sam: ['Liam'] });
      // Emma is going: the same.
      const going = statusesOf([own('lee', 'not_going', SINCE + 1), player('emma', 'going')], 'team', coaches);
      expect(audienceOf({ ...input, statuses: going, mode }).get('lee')).toEqual(['Emma']);
      // Emma can't go either: Lee hears nothing.
      const neither = statusesOf([own('lee', 'not_going', SINCE + 1), player('emma', 'not_going')], 'team', coaches);
      expect(audienceOf({ ...input, statuses: neither, mode }).has('lee')).toBe(false);
      // Lee is going and Emma can't: Lee hears plainly, as a coach.
      const coaching = statusesOf([own('lee', 'going', SINCE + 1), player('emma', 'not_going')], 'team', coaches);
      expect(audienceOf({ ...input, statuses: coaching, mode }).get('lee')).toEqual([]);
      // Maybe and no answer both still hear.
      const maybe = statusesOf([own('pat', 'maybe', SINCE + 1)], 'team', coaches);
      expect(audienceOf({ ...input, statuses: maybe, mode }).get('pat')).toEqual([]);
      // With it off, a coach's old Can't go is no answer: they hear, as before.
      const off = statusesOf([own('pat', 'not_going', SINCE + 1)], 'team');
      expect(audienceOf({ members, links, playerNames, statuses: off, mode }).get('pat')).toEqual([]);
    }
  });

  it("'unanswered' includes the coaches with no answer of their own, \"You\" beside a player of theirs", () => {
    const coaches = { uids: asked, sinceMs: SINCE };
    const input = { members, links, playerNames, askedCoaches: asked, mode: 'unanswered' as const };
    // Nobody has answered: Pat for themselves, Lee for themselves and Emma, Ann for her own player, Sam for Liam.
    expect(sorted(audienceOf({ ...input, statuses: new Map() }))).toEqual({ ann: [], lee: ['You', 'Emma'], pat: [], sam: ['Liam'] });
    // Lee answered for themselves, not for Emma; Pat answered.
    const some = statusesOf([own('lee', 'going', SINCE + 1), own('pat', 'not_going', SINCE + 1)], 'team', coaches);
    expect(sorted(audienceOf({ ...input, statuses: some }))).toEqual({ ann: [], lee: ['Emma'], sam: ['Liam'] });
    // Emma answered, Lee hasn't: Lee, for themselves.
    const emma = statusesOf([player('emma', 'going')], 'team', coaches);
    expect(audienceOf({ ...input, statuses: emma }).get('lee')).toEqual([]);
    // An answer of Lee's from before the team asked is no answer.
    const old = statusesOf([own('lee', 'going', SINCE - 1), player('emma', 'going')], 'team', coaches);
    expect(audienceOf({ ...input, statuses: old }).get('lee')).toEqual([]);
    // An admin who isn't a coach is never asked; with it off, no coach is.
    expect(audienceOf({ ...input, statuses: new Map() }).has('dana')).toBe(false);
    expect(sorted(audienceOf({ members, links, playerNames, statuses: new Map(), mode: 'unanswered' }))).toEqual({
      ann: [],
      lee: ['Emma'],
      sam: ['Liam'],
    });
    // The wording they get.
    const e = eventView({ title: 'Practice', startAt: { toMillis: () => SINCE }, timeZone: CHI });
    expect(unansweredBody(e, SINCE - 3_600_000, ['You', 'Emma'])).toMatch(/^You and Emma haven't RSVP'd yet: Practice /);
    expect(unansweredBody(e, SINCE - 3_600_000, [])).toMatch(/^You haven't RSVP'd yet: Practice /);
  });

  it('names a coach as one in the alert, and leaves a name that already says so', () => {
    expect(coachName('Sam Rivera')).toBe('Coach Sam Rivera');
    expect(coachName('  Sam Rivera ')).toBe('Coach Sam Rivera');
    expect(coachName('Coach Lee')).toBe('Coach Lee');
    expect(coachName('coach lee')).toBe('coach lee');
    // Not a word that only starts with it.
    expect(coachName('Coachman Dan')).toBe('Coach Coachman Dan');
    expect(coachName('')).toBe('A coach');
    expect(coachName(undefined)).toBe('A coach');
    expect(coachName(7)).toBe('A coach');
  });
});

describe('saveEventSeries input', () => {
  const template = {
    type: 'practice',
    title: 'Practice',
    allDay: false,
    startTime: '18:00',
    endTime: '19:30',
    timeZone: CHI,
    reminderOffsets: [60],
  };
  const recurrence = { freq: 'weekly', interval: 1, byWeekday: [2, 4], startDate: '2026-10-13', untilDate: '2026-12-17' };
  const ok = (data: unknown) => SaveSeriesInput.safeParse(data).success;

  it("takes a create with defaults filled in: no chat card unless asked (owner's request 2026-11-10)", () => {
    const parsed = SaveSeriesInput.parse({ action: 'create', groupId: 'g', recurrence, template });
    expect(parsed).toMatchObject({ dryRun: false, template: { notifyTeam: true, postToChat: false, description: '' } });
  });

  it('refuses bad rules and templates', () => {
    expect(ok({ action: 'create', groupId: 'g', recurrence: { ...recurrence, count: 5 }, template })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence: { ...recurrence, untilDate: null }, template })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence: { ...recurrence, byWeekday: [] }, template })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence: { ...recurrence, interval: 9 }, template })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence: { ...recurrence, startDate: '2026-02-30' }, template })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence: { ...recurrence, untilDate: '2026-10-01' }, template })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence, template: { ...template, timeZone: 'Mars/Base' } })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence, template: { ...template, reminderOffsets: [30] } })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence, template: { ...template, reminderOffsets: [60, 60] } })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence, template: { ...template, endTime: null } })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence, template: { ...template, title: '  ' } })).toBe(false);
    expect(ok({ action: 'create', groupId: 'g', recurrence, template: { ...template, location: { name: '', address: '' } } })).toBe(false);
    // #145: a Google Maps pin is its place ID alone, which will do by itself.
    const pinned = (placeId: unknown, name = '') => ({
      action: 'create', groupId: 'g', recurrence, template: { ...template, location: { name, address: '', placeId } },
    });
    expect(ok(pinned('ChIJ_central-ms1'))).toBe(true);
    expect(ok(pinned(null, 'Park'))).toBe(true);
    expect(ok(pinned('ChIJ abc', 'Park'))).toBe(false);
    expect(ok(pinned('x'.repeat(301), 'Park'))).toBe(false);
    expect(ok(pinned(''))).toBe(false);
    expect(ok({ action: 'cancel', eventId: 'e1', scope: 'all' })).toBe(false);
    expect(ok({ action: 'delete', eventId: 'e1', scope: 'following', dryRun: true })).toBe(true);
  });

  it('takes a cancel as an app from before #171 sends it: the team told, nothing posted, no note', () => {
    expect(SaveSeriesInput.parse({ action: 'cancel', eventId: 'e1', scope: 'this' })).toEqual({
      action: 'cancel', eventId: 'e1', scope: 'this', notify: true, postToChat: false, note: '', dryRun: false,
    });
    expect(
      SaveSeriesInput.parse({ action: 'cancel', eventId: 'e1', scope: 'following', notify: false, postToChat: true, note: 'Rained out' }),
    ).toMatchObject({ notify: false, postToChat: true, note: 'Rained out' });
    expect(ok({ action: 'cancel', eventId: 'e1', scope: 'this', note: 'x'.repeat(200) })).toBe(true);
    expect(ok({ action: 'cancel', eventId: 'e1', scope: 'this', note: 'x'.repeat(201) })).toBe(false);
    expect(ok({ action: 'cancel', eventId: 'e1', scope: 'this', notify: 'no' })).toBe(false);
    expect(ok({ action: 'cancel', eventId: 'e1', scope: 'this', postToChat: 1 })).toBe(false);
  });

  it('takes Notify team with an edit, and tells the team when an older app sends none (#179)', () => {
    const update = { action: 'update', eventId: 'e1', scope: 'this', template };
    expect(SaveSeriesInput.parse(update)).toMatchObject({ notify: true });
    expect(SaveSeriesInput.parse({ ...update, scope: 'following', notify: false })).toMatchObject({ notify: false });
    expect(ok({ ...update, notify: 'no' })).toBe(false);
  });

  it('keeps game fields to games and times off all-day events', () => {
    const parsed = SaveSeriesInput.parse({
        action: 'create',
        groupId: 'g',
        recurrence,
      template: { ...template, allDay: true, opponent: 'Eagles', homeAway: 'home', arriveMinutesBefore: 30 },
    });
    if (parsed.action !== 'create') throw new Error('expected a create');
    const t = normalizeTemplate(parsed.template);
    expect(t).toMatchObject({ startTime: null, endTime: null, opponent: null, homeAway: null, arriveMinutesBefore: null });
  });

  it('keeps game fields on games and scrimmages, and only those (#183)', () => {
    const withGameFields = { ...template, opponent: ' Eagles ', homeAway: 'away', arriveMinutesBefore: 30 };
    for (const type of ['game', 'scrimmage'] as const) {
      const parsed = SaveSeriesInput.parse({ action: 'create', groupId: 'g', recurrence, template: { ...withGameFields, type } });
      if (parsed.action !== 'create') throw new Error('expected a create');
      expect(normalizeTemplate(parsed.template)).toMatchObject({ opponent: 'Eagles', homeAway: 'away', arriveMinutesBefore: 30 });
    }
    for (const type of ['practice', 'meeting', 'social', 'other'] as const) {
      const parsed = SaveSeriesInput.parse({ action: 'create', groupId: 'g', recurrence, template: { ...withGameFields, type } });
      if (parsed.action !== 'create') throw new Error('expected a create');
      expect(normalizeTemplate(parsed.template)).toMatchObject({ opponent: null, homeAway: null, arriveMinutesBefore: null });
    }
    expect(hasGameFields('scrimmage')).toBe(true);
    expect(hasGameFields('game')).toBe(true);
    expect(hasGameFields('practice')).toBe(false);
    expect(hasGameFields(undefined)).toBe(false);
  });

  it("keeps a place's Google Maps pin, and writes none when there isn't one (#145)", () => {
    const parse = (location: object) => {
      const parsed = SaveSeriesInput.parse({ action: 'create', groupId: 'g', recurrence, template: { ...template, location } });
      if (parsed.action !== 'create') throw new Error('expected a create');
      return normalizeTemplate(parsed.template).location;
    };
    expect(parse({ name: ' Gym ', address: '', placeId: 'ChIJgym' })).toEqual({ name: 'Gym', address: '', placeId: 'ChIJgym' });
    expect(parse({ name: 'Gym', address: '' })).toEqual({ name: 'Gym', address: '' });
    expect(parse({ name: 'Gym', address: '', placeId: null })).toEqual({ name: 'Gym', address: '' });
  });

  it("keeps a place's note, trimmed, and writes none when it's blank (#163)", () => {
    const parse = (location: object) => {
      const parsed = SaveSeriesInput.parse({ action: 'create', groupId: 'g', recurrence, template: { ...template, location } });
      if (parsed.action !== 'create') throw new Error('expected a create');
      return normalizeTemplate(parsed.template).location;
    };
    expect(parse({ name: 'Gym', address: '', note: ' Court 2 ' })).toEqual({ name: 'Gym', address: '', note: 'Court 2' });
    expect(parse({ name: 'Gym', address: '', note: '  ' })).toEqual({ name: 'Gym', address: '' });
    expect(parse({ name: '', address: '', placeId: 'ChIJgym', note: 'Court 2' })).toEqual({
      name: '',
      address: '',
      placeId: 'ChIJgym',
      note: 'Court 2',
    });
    const accepted = (location: object) =>
      SaveSeriesInput.safeParse({ action: 'create', groupId: 'g', recurrence, template: { ...template, location } }).success;
    // A note alone isn't a place, and a long one is refused.
    expect(accepted({ name: '', address: '', note: 'Court 2' })).toBe(false);
    expect(accepted({ name: 'Gym', address: '', note: 'x'.repeat(101) })).toBe(false);
    expect(accepted({ name: 'Gym', address: '', note: 'x'.repeat(100) })).toBe(true);
  });
});

describe("an event's website (#185)", () => {
  // The vectors the app's and the rules' tests read too, so the three
  // can't come to take different links.
  const file = JSON.parse(readFileSync(resolve(process.cwd(), 'test/unit/fixtures/website_vectors.json'), 'utf8')) as {
    typed: { typed: string; saved: string | null }[];
    stored: { link: string; ok: boolean }[];
  };
  const template = { type: 'other', title: 'Fall Cup', allDay: true, timeZone: CHI };
  const recurrence = { freq: 'daily', interval: 1, startDate: '2026-10-13', untilDate: '2026-10-15' };
  const create = (website: unknown) => ({ action: 'create', groupId: 'g', recurrence, template: { ...template, website } });

  it('is taken only as a web address, as the app and the rules take it', () => {
    expect(file.stored.length).toBeGreaterThanOrEqual(20);
    for (const v of file.stored) {
      expect(isWebsite(v.link), v.link).toBe(v.ok);
      expect(websiteOf(v.link), v.link).toBe(v.ok ? v.link : null);
      expect(SaveSeriesInput.safeParse(create(v.link)).success, v.link).toBe(v.ok);
    }
    // Every link the app saves for what's typed is one the server takes.
    for (const v of file.typed) if (v.saved) expect(isWebsite(v.saved), v.saved).toBe(true);
    // As long as the limit, and no longer.
    const most = `https://example.com/${'a'.repeat(480)}`;
    expect(most.length).toBe(500);
    expect(isWebsite(most)).toBe(true);
    expect(isWebsite(`${most}a`)).toBe(false);
    // Nothing saved, or something that isn't text, is no link.
    for (const none of [null, undefined, 7, { href: 'https://example.com' }]) expect(websiteOf(none)).toBeNull();
  });

  it("goes with a series' template: a link, null for none, or left out by an app from before it", () => {
    const sent = (website: unknown) => {
      const parsed = SaveSeriesInput.parse(website === undefined ? { ...create(null), template } : create(website));
      if (parsed.action !== 'create') throw new Error('expected a create');
      return normalizeTemplate(parsed.template).website;
    };
    expect(sent('https://example.com/cup')).toBe('https://example.com/cup');
    expect(sent(null)).toBeNull();
    expect(sent(undefined)).toBeUndefined();
    expect(SaveSeriesInput.safeParse(create(7)).success).toBe(false);
  });

  it("keeps the link there was when an older app's edit sends none, and takes a new one or a clear", () => {
    const parsed = SaveSeriesInput.parse({ action: 'update', eventId: 'e1', scope: 'this', template });
    if (parsed.action !== 'update') throw new Error('expected an update');
    const old = parsed.template;
    expect(withWebsite(old, 'https://example.com/cup').website).toBe('https://example.com/cup');
    // Nothing kept, or something that was never a web address: none.
    expect(withWebsite(old, undefined).website).toBeNull();
    expect(withWebsite(old, 'javascript:alert(1)').website).toBeNull();
    // An app that knows the field says what it wants.
    expect(withWebsite({ ...old, website: null }, 'https://example.com/cup').website).toBeNull();
    expect(withWebsite({ ...old, website: 'https://example.com/new' }, 'https://example.com/cup').website).toBe('https://example.com/new');
  });

  it("is no reason to tell the team: only a new date, time or place is (SCHED-6)", () => {
    const base = { title: 'Fall Cup', startAt: Timestamp.fromMillis(Date.parse('2026-10-13T23:00:00Z')) };
    expect(eventChangedBody(eventView(base), eventView({ ...base, website: 'https://example.com/cup' }))).toBeNull();
    // The trigger still follows the edit up, as it does one of the notes.
    expect(eventNeedsFollowUp(base, { ...base, website: 'https://example.com/cup' })).toBe(true);
  });
});

describe('"This and following" on a series that ends after N events (SCHED-6)', () => {
  // Daily from Oct 1, 10 events: Oct 1 to Oct 10.
  const old = rec({ freq: 'daily', startDate: '2026-10-01', count: 10 });

  it('keeps the total the app sends: N minus the dates before the edit', () => {
    const r = followingRule(old, { ...old, startDate: '2026-10-05' }, '2026-10-05');
    expect(r).toMatchObject({ startDate: '2026-10-05', count: 6 });
    expect(expandDates(r)).toEqual(['2026-10-05', '2026-10-06', '2026-10-07', '2026-10-08', '2026-10-09', '2026-10-10']);
  });

  it('counts the old dates after skip dates, and with no rule sent', () => {
    // Oct 3 was deleted, so the series runs to Oct 10 with count 9.
    const skipped = { ...old, count: 9, skipDates: ['2026-10-03'] };
    expect(followingRule(skipped, { ...skipped, startDate: '2026-10-05' }, '2026-10-05').count).toBe(6);
    expect(followingRule(skipped, undefined, '2026-10-05')).toMatchObject({ startDate: '2026-10-05', count: 6 });
  });

  it('applies the rest to a new rule, never below 1, and leaves end dates alone', () => {
    const weekly = rec({ startDate: '2026-10-05', byWeekday: [1, 3], count: 10 });
    expect(followingRule(old, weekly, '2026-10-05').count).toBe(6);
    expect(followingRule(old, { ...old, count: 2 }, '2026-10-08').count).toBe(1);
    const until = rec({ freq: 'daily', startDate: '2026-10-01', untilDate: '2026-10-20' });
    expect(followingRule(old, until, '2026-10-05')).toMatchObject({ startDate: '2026-10-05', untilDate: '2026-10-20', count: null });
  });
});
