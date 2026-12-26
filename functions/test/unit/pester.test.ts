// Pester mode's timing, limits and email (SPEC SCHED-16, #202, the owner
// 2026-12-20: "it sends daily emails, notifications and chat reminders to
// those who havent RSVP'd daily when a certain threshold of number of days
// from the event happens. also, it sends hourly pushes within a certain
// threshold of hours before an event"; #207, 2026-12-21: the daily one at
// the event's own time of day, and the hourly pushes and emails up to 24
// hours before). Pure functions, no emulators.
import { Timestamp } from 'firebase-admin/firestore';
import { describe, expect, it } from 'vitest';
import { pesterEmail } from '../../src/email/templates.js';
import { wallTimeToMs } from '../../src/schedule/recurrence.js';
import {
  hourInZone,
  pesterAwake,
  pesterDailyHourOf,
  pesterDailyKey,
  pesterDue,
  pesterEmailRoom,
  pesterHourlyKey,
  planPesterEmails,
} from '../../src/schedule/pester.js';
import { takesAnswers } from '../../src/schedule/answerers.js';
import type { EventView } from '../../src/schedule/service.js';
import { Limits, PESTER_HOURS } from '../../src/shared/constants.js';

const CHICAGO = 'America/Chicago';
const HOUR = 3_600_000;
/** [time] on [date] in Chicago, as a millisecond time. */
const at = (date: string, time: string, zone = CHICAGO) => wallTimeToMs(date, time, zone);

/** A timed event at [date] [time] in Chicago, an hour and a half long. */
const timed = (date: string, time: string, over: Partial<EventView> = {}): EventView => {
  const startMs = at(date, time);
  return {
    title: 'Practice',
    allDay: false,
    startMs,
    endMs: startMs + 1.5 * HOUR,
    startDate: null,
    timeZone: CHICAGO,
    location: null,
    reminderOffsets: [],
    canceled: false,
    type: 'practice',
    ...over,
  };
};

/** An all-day event on [date] in Chicago. */
const allDay = (date: string, over: Partial<EventView> = {}): EventView => ({
  ...timed(date, '00:00'),
  allDay: true,
  startDate: date,
  endMs: at(date, '00:00') + 24 * HOUR,
  title: 'Tournament',
  ...over,
});

const SETTINGS = { days: 3, hours: 3 };

describe('when Pester mode sends (#202)', () => {
  it('reads the hour in the team zone, across a clock change', () => {
    expect(hourInZone(at('2026-12-21', '09:00'), CHICAGO)).toBe(9);
    expect(hourInZone(at('2026-12-21', '09:00'), 'America/New_York')).toBe(10);
    expect(hourInZone(at('2026-12-21', '23:30'), CHICAGO)).toBe(23);
    // Summer time, then winter time.
    expect(hourInZone(at('2026-07-04', '09:00'), CHICAGO)).toBe(9);
    expect(hourInZone(at('2026-11-01', '09:00'), CHICAGO)).toBe(9);
  });

  it('sends nothing before 8 AM or from 9 PM there', () => {
    expect(Limits.pesterFromHour).toBe(8);
    expect(Limits.pesterUntilHour).toBe(21);
    for (const time of ['00:00', '03:00', '07:00', '07:59', '21:00', '22:30', '23:59']) {
      expect(pesterAwake(at('2026-12-21', time), CHICAGO)).toBe(false);
    }
    for (const time of ['08:00', '09:00', '12:00', '20:00', '20:59']) {
      expect(pesterAwake(at('2026-12-21', time), CHICAGO)).toBe(true);
    }
    // 8 AM in Chicago is 6 AM in Los Angeles: asleep there.
    expect(pesterAwake(at('2026-12-21', '08:00'), 'America/Los_Angeles')).toBe(false);
  });

  it("the daily reminder goes at the event's hour, on each of the team days before it (#207)", () => {
    // The owner's example: a Friday 6 PM game, 2 days, has them on
    // Wednesday and Thursday at 6 PM.
    const friday = timed('2026-12-25', '18:00');
    const two = { days: 2, hours: 3 };
    expect(pesterDue(friday, CHICAGO, two, at('2026-12-23', '18:00'))).toBe('daily');
    expect(pesterDue(friday, CHICAGO, two, at('2026-12-24', '18:00'))).toBe('daily');
    // Not 3 days before, not at another hour, and not at 9 AM any more.
    expect(pesterDue(friday, CHICAGO, two, at('2026-12-22', '18:00'))).toBeNull();
    for (const time of ['09:00', '17:00', '19:00']) {
      expect(pesterDue(friday, CHICAGO, two, at('2026-12-23', time))).toBeNull();
    }
    // The game's own day has no daily one: its hourly ones have that day.
    expect(pesterDue(friday, CHICAGO, two, at('2026-12-25', '09:00'))).toBeNull();
    expect(pesterDue(friday, CHICAGO, two, at('2026-12-25', '15:00'))).toBe('hourly');
    // 6:30 PM goes at 6 PM, the hour it starts in.
    expect(pesterDue(timed('2026-12-25', '18:30'), CHICAGO, two, at('2026-12-24', '18:00'))).toBe('daily');
    // Three days (the default): Monday at 6 PM for Thursday, not for Friday.
    expect(pesterDue(timed('2026-12-24', '18:00'), CHICAGO, SETTINGS, at('2026-12-21', '18:00'))).toBe('daily');
    expect(pesterDue(friday, CHICAGO, SETTINGS, at('2026-12-21', '18:00'))).toBeNull();
    expect(pesterDue(friday, CHICAGO, { days: 5, hours: 3 }, at('2026-12-21', '18:00'))).toBe('daily');
    // One day: the day before only.
    expect(pesterDue(timed('2026-12-22', '11:00'), CHICAGO, { days: 1, hours: 3 }, at('2026-12-21', '11:00'))).toBe('daily');
    expect(pesterDue(timed('2026-12-23', '11:00'), CHICAGO, { days: 1, hours: 3 }, at('2026-12-21', '11:00'))).toBeNull();
  });

  it("an event in the quiet hours has its daily one at the nearest hour that isn't; an all-day event at 9 AM", () => {
    expect(Limits.pesterDailyHour).toBe(9);
    expect(pesterDailyHourOf(timed('2026-12-25', '18:00'), CHICAGO)).toBe(18);
    expect(pesterDailyHourOf(timed('2026-12-25', '08:00'), CHICAGO)).toBe(8);
    expect(pesterDailyHourOf(timed('2026-12-25', '20:45'), CHICAGO)).toBe(20);
    // Early: 8 AM. Late: 8 PM, the last hour that isn't quiet.
    for (const time of ['00:30', '06:00', '07:59']) expect(pesterDailyHourOf(timed('2026-12-25', time), CHICAGO)).toBe(8);
    for (const time of ['21:00', '22:00', '23:59']) expect(pesterDailyHourOf(timed('2026-12-25', time), CHICAGO)).toBe(20);
    expect(pesterDailyHourOf(allDay('2026-12-25'), CHICAGO)).toBe(9);
    // In the team's zone: 6 PM in Chicago is 7 PM in New York.
    expect(pesterDailyHourOf(timed('2026-12-25', '18:00'), 'America/New_York')).toBe(19);
    // A 7 AM game's day before is at 8 AM, and a 10 PM game's at 8 PM.
    expect(pesterDue(timed('2026-12-23', '07:00'), CHICAGO, SETTINGS, at('2026-12-22', '08:00'))).toBe('daily');
    expect(pesterDue(timed('2026-12-23', '22:00'), CHICAGO, SETTINGS, at('2026-12-22', '20:00'))).toBe('daily');
    expect(pesterDue(timed('2026-12-23', '22:00'), CHICAGO, SETTINGS, at('2026-12-22', '21:00'))).toBeNull();
  });

  it('days are counted in the team zone, not by 24 hours', () => {
    // Monday at 11 PM is asleep; an 8 PM Thursday game at 8 PM Monday is three days, by the calendar.
    expect(pesterDue(timed('2026-12-24', '23:59'), CHICAGO, SETTINGS, at('2026-12-21', '20:00'))).toBe('daily');
    // An all-day event's own date counts, whatever the zone, at 9 AM.
    expect(pesterDue(allDay('2026-12-24'), CHICAGO, SETTINGS, at('2026-12-21', '09:00'))).toBe('daily');
    expect(pesterDue(allDay('2026-12-24'), CHICAGO, SETTINGS, at('2026-12-23', '09:00'))).toBe('daily');
    expect(pesterDue(allDay('2026-12-24'), CHICAGO, SETTINGS, at('2026-12-21', '10:00'))).toBeNull();
    expect(pesterDue(allDay('2026-12-25'), CHICAGO, SETTINGS, at('2026-12-21', '09:00'))).toBeNull();
  });

  it("the hourly one goes within the team hours of a timed event, up to 24, but not at the event's daily hour", () => {
    expect(PESTER_HOURS).toEqual([1, 2, 3, 4, 6, 8, 12, 24]);
    const six = timed('2026-12-21', '18:00');
    expect(pesterDue(six, CHICAGO, SETTINGS, at('2026-12-21', '14:59'))).toBeNull();
    expect(pesterDue(six, CHICAGO, SETTINGS, at('2026-12-21', '15:00'))).toBe('hourly');
    expect(pesterDue(six, CHICAGO, SETTINGS, at('2026-12-21', '17:00'))).toBe('hourly');
    expect(pesterDue(six, CHICAGO, SETTINGS, at('2026-12-21', '17:59'))).toBe('hourly');
    expect(pesterDue(six, CHICAGO, { days: 3, hours: 1 }, at('2026-12-21', '16:00'))).toBeNull();
    expect(pesterDue(six, CHICAGO, { days: 3, hours: 6 }, at('2026-12-21', '12:00'))).toBe('hourly');
    // 24 hours: from 6 PM the day before, which is its daily one, then every hour that isn't quiet.
    const day = { days: 1, hours: 24 };
    expect(pesterDue(six, CHICAGO, day, at('2026-12-20', '17:00'))).toBeNull();
    expect(pesterDue(six, CHICAGO, day, at('2026-12-20', '18:00'))).toBe('daily');
    for (const time of ['19:00', '20:00']) expect(pesterDue(six, CHICAGO, day, at('2026-12-20', time))).toBe('hourly');
    for (const time of ['21:00', '23:00']) expect(pesterDue(six, CHICAGO, day, at('2026-12-20', time))).toBeNull();
    for (const time of ['00:00', '07:00']) expect(pesterDue(six, CHICAGO, day, at('2026-12-21', time))).toBeNull();
    for (const time of ['08:00', '09:00', '12:00', '17:00']) expect(pesterDue(six, CHICAGO, day, at('2026-12-21', time))).toBe('hourly');
    // 12 hours: from 6 AM, which is asleep, so 8 AM is the first.
    expect(pesterDue(six, CHICAGO, { days: 1, hours: 12 }, at('2026-12-21', '07:00'))).toBeNull();
    expect(pesterDue(six, CHICAGO, { days: 1, hours: 12 }, at('2026-12-21', '08:00'))).toBe('hourly');
    expect(pesterDue(six, CHICAGO, { days: 1, hours: 8 }, at('2026-12-21', '09:00'))).toBeNull();
    // An all-day event gets no hourly ones.
    expect(pesterDue(allDay('2026-12-22'), CHICAGO, day, at('2026-12-21', '15:00'))).toBeNull();
  });

  it('an early event gets no pushes at night, and nothing goes after the start or for a canceled event', () => {
    // A 7 AM game with 3 hours: 4, 5 and 6 AM are asleep.
    const seven = timed('2026-12-22', '07:00');
    for (const time of ['04:00', '05:00', '06:00']) expect(pesterDue(seven, CHICAGO, SETTINGS, at('2026-12-22', time))).toBeNull();
    // A 10 PM game with 3 hours: 7 and 8 PM, not 9 PM.
    const ten = timed('2026-12-21', '22:00');
    expect(pesterDue(ten, CHICAGO, SETTINGS, at('2026-12-21', '19:00'))).toBe('hourly');
    expect(pesterDue(ten, CHICAGO, SETTINGS, at('2026-12-21', '20:00'))).toBe('hourly');
    expect(pesterDue(ten, CHICAGO, SETTINGS, at('2026-12-21', '21:00'))).toBeNull();
    // Started, and canceled.
    const noon = timed('2026-12-21', '12:00');
    expect(pesterDue(noon, CHICAGO, SETTINGS, at('2026-12-21', '12:00'))).toBeNull();
    expect(pesterDue(noon, CHICAGO, SETTINGS, at('2026-12-21', '13:00'))).toBeNull();
    expect(pesterDue({ ...noon, canceled: true }, CHICAGO, SETTINGS, at('2026-12-21', '10:00'))).toBeNull();
    expect(pesterDue({ ...noon, canceled: true }, CHICAGO, SETTINGS, at('2026-12-20', '12:00'))).toBeNull();
    // An all-day event's day has started at its midnight.
    expect(pesterDue(allDay('2026-12-21'), CHICAGO, SETTINGS, at('2026-12-21', '09:00'))).toBeNull();
  });

  it('only for an event still taking answers: RSVPs on and before its deadline', () => {
    const now = at('2026-12-21', '10:00');
    expect(takesAnswers({}, now)).toBe(true);
    expect(takesAnswers({ rsvpEnabled: true }, now)).toBe(true);
    expect(takesAnswers({ rsvpEnabled: false }, now)).toBe(false);
    expect(takesAnswers({ rsvpDeadline: Timestamp.fromMillis(now + HOUR) }, now)).toBe(true);
    expect(takesAnswers({ rsvpDeadline: Timestamp.fromMillis(now) }, now)).toBe(false);
    expect(takesAnswers({ rsvpDeadline: Timestamp.fromMillis(now - HOUR) }, now)).toBe(false);
    expect(takesAnswers({ rsvpDeadline: null }, now)).toBe(true);
  });

  it('keys one card and push a day, and one push an hour, for an event', () => {
    expect(pesterDailyKey('e1', '2026-12-21')).toBe('e1_pester_2026-12-21');
    const ten = at('2026-12-21', '10:00');
    expect(pesterHourlyKey('e1', ten)).toBe(pesterHourlyKey('e1', ten + 59 * 60_000));
    expect(pesterHourlyKey('e1', ten)).not.toBe(pesterHourlyKey('e1', ten + HOUR));
    expect(pesterHourlyKey('e1', ten)).not.toBe(pesterHourlyKey('e2', ten));
  });
});

describe("Pester mode's emails stay inside the day's limits (#202)", () => {
  it('stops at 70% of the bulk emails, counting every email sent today', () => {
    expect(Limits.pesterEmailBulkPercent).toBe(70);
    // Prod: 90 a day, 63 of them bulk, 44 of those for Pester mode.
    expect(pesterEmailRoom(63, 0)).toBe(44);
    expect(pesterEmailRoom(63, 40)).toBe(4);
    expect(pesterEmailRoom(63, 44)).toBe(0);
    expect(pesterEmailRoom(63, 80)).toBe(0);
    // Dev: 10 a day, 7 bulk, 4 for Pester mode.
    expect(pesterEmailRoom(7, 0)).toBe(4);
  });

  it("emails each person once an hour for a team, within the team's 15 and the room left (#207)", () => {
    const want = ['a', 'b', 'c', 'd'];
    const hour = at('2026-12-21', '15:00');
    const none = new Map<string, number>();
    expect(planPesterEmails(want, none, hour, { team: 0, room: 44 })).toEqual({ send: want, skipped: 0 });
    // b was emailed this hour; a and c in earlier hours, which doesn't stop them.
    const last = new Map([['a', hour - HOUR], ['b', hour + 60_000], ['c', hour - 2 * HOUR]]);
    expect(planPesterEmails(want, last, hour, { team: 0, room: 44 })).toEqual({ send: ['d', 'c', 'a'], skipped: 0 });
    expect(planPesterEmails(want, none, hour, { team: 13, room: 44 })).toEqual({ send: ['a', 'b'], skipped: 2 });
    expect(planPesterEmails(want, none, hour, { team: 0, room: 1 })).toEqual({ send: ['a'], skipped: 3 });
    expect(planPesterEmails(want, none, hour, { team: Limits.rsvpEmailsPerTeamPerDay, room: 44 })).toEqual({
      send: [],
      skipped: 4,
    });
    expect(planPesterEmails([], none, hour, { team: 0, room: 44 })).toEqual({ send: [], skipped: 0 });
  });

  it("when there isn't room for everyone, whoever has waited longest goes first", () => {
    const hour = at('2026-12-21', '15:00');
    // a and b were emailed at 1 PM, c at noon, d never today: d, then c, then a and b in the order given.
    const last = new Map([['a', hour - 2 * HOUR], ['b', hour - 2 * HOUR], ['c', hour - 3 * HOUR]]);
    expect(planPesterEmails(['a', 'b', 'c', 'd'], last, hour, { team: 13, room: 44 })).toEqual({ send: ['d', 'c'], skipped: 2 });
    expect(planPesterEmails(['a', 'b', 'c', 'd'], last, hour, { team: 11, room: 44 })).toEqual({
      send: ['d', 'c', 'a', 'b'],
      skipped: 0,
    });
  });
});

describe("Pester mode's email (#202)", () => {
  const ask = (question: string, maybe = true) => ({
    question,
    going: `https://x/a/t?s=going`,
    maybe: maybe ? `https://x/a/t?s=maybe` : null,
    notGoing: `https://x/a/t?s=not_going`,
  });
  const event = (title: string, when: string, asks = [ask('Is Emma going?')]) => ({
    title,
    when,
    place: 'Riverside Park',
    asks,
    eventUrl: `https://x/app/g/t/schedule/e/${title}`,
  });

  it('names one event in its subject, and asks about each player with a button for each answer', () => {
    const email = pesterEmail({
      to: 'pat@example.com',
      team: 'Thunder',
      events: [event('Practice', 'Tue, Dec 22 at 6:00 PM', [ask('Are you going?'), ask('Is Emma going?', false)])],
    });
    expect(email.to).toBe('pat@example.com');
    expect(email.subject).toBe('Thunder: RSVP for Practice, Tue, Dec 22 at 6:00 PM');
    expect(email.text).toContain('Are you going?');
    expect(email.text).toContain('Is Emma going?');
    expect(email.text).toContain('Going: https://x/a/t?s=going');
    expect(email.text).toContain("Can't go: https://x/a/t?s=not_going");
    // The second player's team has no Maybe.
    expect(email.text.match(/Maybe: /g)).toHaveLength(1);
    expect(email.html).toContain('Riverside Park');
    expect(email.html).toContain('Can&#39;t go');
  });

  it('counts several events in its subject, soonest first in the body, and says how to stop', () => {
    const email = pesterEmail({
      to: 'pat@example.com',
      team: 'Thunder',
      events: [event('Practice', 'Tue, Dec 22 at 6:00 PM'), event('Game', 'Thu, Dec 24 at 10:00 AM')],
    });
    expect(email.subject).toBe('Thunder: 2 events need your RSVP');
    expect(email.text.indexOf('Practice')).toBeLessThan(email.text.indexOf('Game'));
    expect(email.text).toContain("Thunder keeps reminding everyone who hasn't RSVP'd as an event gets close. Answer and these stop.");
    expect(email.text).toContain("turn off the team's notifications in BattlePlan");
    // It never names a plan.
    expect(`${email.subject} ${email.text} ${email.html}`).not.toMatch(/premium|\bplans?\b|\btiers?\b/i);
  });

  it('escapes what people typed', () => {
    const email = pesterEmail({ to: 'pat@example.com', team: '<b>T</b>', events: [event('<script>', 'Tue')] });
    expect(email.html).not.toContain('<script>');
    expect(email.html).toContain('&lt;script&gt;');
    expect(email.html).toContain('&lt;b&gt;T&lt;/b&gt;');
  });
});
