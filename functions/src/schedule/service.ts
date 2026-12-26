// Schedule domain service: owns eventSeries, events, rsvps (ARCH §6.2).
import { FieldValue, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { db } from '../shared/admin.js';
import { forEachPage } from '../shared/batch.js';
import { Collections, Limits, NOT_GOING_ALERT_HOURS } from '../shared/constants.js';
import { groupMemberId, rsvpId } from '../shared/ids.js';
import { searchWords } from '../chat/search_words.js';
import {
  afterHiddenChange,
  hiddenFields,
  hidesPastReminders,
  REMINDER_HIDE_AFTER_MS,
  type HiddenChange,
} from '../chat/service.js';
import { questionOf } from '../answers/page.js';
import { chunk, NOTIFY_GIVE_UP_MS, trySend, truncate, type Ask } from '../notify/service.js';
import { consumeRateLimit } from '../shared/rate_limit.js';
import { isReadOnly, readOnlyRefusal, requireOpenTeam } from '../shared/roles.js';
import { restoreWrite } from '../backups/mark.js';
import { askedCoaches, asksCoaches, isCoach, takesAnswers } from './answerers.js';
import { deleteEventAssignments } from './assignments.js';
import { deleteEventPlans } from './event_plans.js';
import { placeWithNote, samePlace, type Place } from './place.js';
import { addDays, dateInZone, knownZone, wallTimeToMs, type Recurrence } from './recurrence.js';
import { answersWaitingFor } from './waiting.js';
import { closedToMembers, isHidden } from '../teams/status.js';

export { askedCoaches, asksCoaches, isCoach } from './answerers.js';

const MINUTE_MS = 60_000;
const HOUR_MS = 60 * MINUTE_MS;

/** gRPC ALREADY_EXISTS, what Firestore's create() throws when the doc is there. */
const ALREADY_EXISTS = 6;

/**
 * How late the events trigger still counts a reminder as ahead: one tick.
 * An edit just after a reminder fell due doesn't skip it; the dedupe key
 * keeps it from going twice. Only for reminders the event already had: one
 * the write itself made already past is skipped (#180).
 */
export const REMINDER_GRACE_MS = 5 * MINUTE_MS;

// ---- Counts (SCHED-1, PLAYER-6) -------------------------------------------

/** Going / Maybe / Not going counts (ARCH §6.2 events.rsvpCounts). */
export interface RsvpCounts {
  going: number;
  maybe: number;
  notGoing: number;
}

export const ZERO_COUNTS: RsvpCounts = { going: 0, maybe: 0, notGoing: 0 };

/** The parts of an RSVP that counting reads. */
export interface RsvpRow {
  participantType?: unknown;
  participantId?: unknown;
  status?: unknown;
}

/**
 * Counts an event's answers, the same on every team (SCHED-5, PLAYER-6):
 * rsvpCounts counts players, staffCounts everyone answering for themselves
 * ("coaches and others", D34). An old event's rsvpFor is ignored.
 */
export function countsOf(rsvps: RsvpRow[]): { rsvpCounts: RsvpCounts; staffCounts: RsvpCounts } {
  const rsvpCounts = { ...ZERO_COUNTS };
  const staffCounts = { ...ZERO_COUNTS };
  for (const r of rsvps) {
    const counts = r.participantType === 'player' ? rsvpCounts : r.participantType === 'member' ? staffCounts : null;
    if (!counts) continue;
    if (r.status === 'going') counts.going++;
    else if (r.status === 'maybe') counts.maybe++;
    else if (r.status === 'not_going') counts.notGoing++;
  }
  return { rsvpCounts, staffCounts };
}

function sameCounts(a: RsvpCounts, b: unknown): boolean {
  const c = (b ?? {}) as Partial<RsvpCounts>;
  return a.going === c.going && a.maybe === c.maybe && a.notGoing === c.notGoing;
}

/**
 * rsvps written → the event's counts (ARCH §6.4 trigger map). Recounts in
 * a transaction, like recountPoll, so a trigger that runs twice or out of
 * order still leaves the right numbers: with six count() queries (players
 * and members by answer), a read each however many answered, rather than
 * reading every answer (ARCH §10.2). The rules allow only these statuses
 * and participant types, so the counts match [countsOf].
 */
export async function recountEventRsvps(eventId: string): Promise<void> {
  const eventRef = db().collection(Collections.events).doc(eventId);
  const rsvps = db().collection(Collections.rsvps).where('eventId', '==', eventId);
  const kinds = [
    ['player', 'going'],
    ['player', 'maybe'],
    ['player', 'not_going'],
    ['member', 'going'],
    ['member', 'maybe'],
    ['member', 'not_going'],
  ] as const;
  await db().runTransaction(async (tx) => {
    const event = await tx.get(eventRef);
    if (!event.exists) return; // Deleted; its RSVPs go with it.
    const [pg, pm, pn, mg, mm, mn] = await Promise.all(
      kinds.map(async ([type, status]) => {
        const q = rsvps.where('participantType', '==', type).where('status', '==', status).count();
        return (await tx.get(q)).data().count;
      }),
    );
    const rsvpCounts = { going: pg, maybe: pm, notGoing: pn };
    const staffCounts = { going: mg, maybe: mm, notGoing: mn };
    if (sameCounts(rsvpCounts, event.get('rsvpCounts')) && sameCounts(staffCounts, event.get('staffCounts'))) return;
    tx.update(eventRef, { rsvpCounts, staffCounts });
  });
}

/** Whether an RSVP write changes what it counts: its status or who it's for. */
export function rsvpCountChanged(before: DocumentData | undefined, after: DocumentData | undefined): boolean {
  if (!before || !after) return true;
  return before.status !== after.status || before.participantType !== after.participantType;
}

// ---- Wording (NOTIF-5) ----------------------------------------------------

/** What the wording reads of an event. */
export interface EventView {
  title: string;
  allDay: boolean;
  startMs: number;
  endMs: number;
  /** All-day events: the first date, which never shifts (SCHED-9). */
  startDate: string | null;
  timeZone: string;
  location: Place | null;
  reminderOffsets: number[];
  canceled: boolean;
  /** What the person canceling it said (#171): "Rained out, makeup TBD". */
  cancelNote?: string;
  /** game, practice, meeting, social, or other; read by the new-event line. */
  type?: string;
}

function msOf(v: unknown): number {
  if (v instanceof Timestamp) return v.toMillis();
  if (v instanceof Date) return v.getTime();
  return typeof v === 'number' ? v : 0;
}

/** An event document as the wording and reminder code read it. */
export function eventView(d: DocumentData): EventView {
  return {
    title: String(d.title ?? '').trim() || 'Event',
    allDay: d.allDay === true,
    startMs: msOf(d.startAt),
    endMs: msOf(d.endAt),
    startDate: typeof d.startDate === 'string' ? d.startDate : null,
    // A zone the server doesn't know reads as UTC, as in the app (#150).
    timeZone: knownZone(d.timeZone),
    location: d.location && typeof d.location === 'object' ? (d.location as EventView['location']) : null,
    reminderOffsets: Array.isArray(d.reminderOffsets) ? d.reminderOffsets.filter((o): o is number => typeof o === 'number') : [],
    canceled: Boolean(d.canceledAt),
    cancelNote: cancelNoteOf(d.cancelNote),
    type: typeof d.type === 'string' ? d.type : 'other',
  };
}

/**
 * A cancel's note as it's sent and shown (#171): one line, its spaces
 * tidied, no longer than the app lets it be typed. A long one is cut
 * between characters, never through an emoji's two halves.
 */
export function cancelNoteOf(v: unknown): string {
  if (typeof v !== 'string') return '';
  const line = v.replace(/\s+/g, ' ').trim();
  if (line.length <= Limits.eventCancelNoteMax) return line;
  let kept = '';
  for (const ch of line) {
    if (kept.length + ch.length > Limits.eventCancelNoteMax) break;
    kept += ch;
  }
  return kept.trimEnd();
}

const formatters = new Map<string, Intl.DateTimeFormat>();

/** Intl output with plain spaces (newer ICU puts U+202F before "PM"). */
function format(ms: number, timeZone: string, options: Intl.DateTimeFormatOptions): string {
  const key = `${timeZone}|${JSON.stringify(options)}`;
  let f = formatters.get(key);
  if (!f) {
    f = new Intl.DateTimeFormat('en-US', { timeZone, ...options });
    formatters.set(key, f);
  }
  return f.format(new Date(ms)).replace(/[  ]/g, ' ');
}

function dateMs(date: string): number {
  const [y, m, d] = date.split('-').map(Number);
  return Date.UTC(y, m - 1, d);
}

/** "6:00 PM", in the event's own zone (SCHED-9). */
export function timeLabel(ms: number, timeZone: string): string {
  return format(ms, timeZone, { hour: 'numeric', minute: '2-digit' });
}

/** "Tue, Oct 13", in the event's own zone. */
export function dayLabel(ms: number, timeZone: string): string {
  return format(ms, timeZone, { weekday: 'short', month: 'short', day: 'numeric' });
}

/** "Oct 13". */
function shortDate(date: string): string {
  return format(dateMs(date), 'UTC', { month: 'short', day: 'numeric' });
}

/** "Tue". */
function weekdayName(isoWeekday: number): string {
  // 2024-01-01 was a Monday.
  return format(Date.UTC(2024, 0, isoWeekday), 'UTC', { weekday: 'short' });
}

/** The event's day: all-day dates never shift (SCHED-9). */
function eventDay(e: EventView): string {
  return e.allDay && e.startDate ? format(dateMs(e.startDate), 'UTC', { weekday: 'short', month: 'short', day: 'numeric' }) : dayLabel(e.startMs, e.timeZone);
}

/** "Tue, Oct 13 at 6:00 PM", or "Sat, Oct 17" for an all-day event. */
export function whenLabel(e: EventView): string {
  return e.allDay ? eventDay(e) : `${eventDay(e)} at ${timeLabel(e.startMs, e.timeZone)}`;
}

/**
 * The place's name, or its address when it has no name, or "Pinned on
 * Google Maps" for a pin alone (#149), with where exactly after it:
 * "Riverside Park (Field 4)" (#163).
 */
export function locationLabel(location: EventView['location']): string {
  return placeWithNote(location);
}

/** "game", "scrimmage", "practice", "meeting", or "event" for the new-event line. */
function typeWord(type: string | undefined): string {
  return type === 'game' || type === 'scrimmage' || type === 'practice' || type === 'meeting' ? type : 'event';
}

/**
 * "New game: vs. Eagles · Sat Oct 18, 10:00 AM" (NOTIF-5, NOTIF-2
 * eventCreated), "New scrimmage: Scrimmage @ Hawks · …" (#183), or "New
 * event: Tournament · Sat Oct 17" all day.
 */
export function eventCreatedBody(e: EventView): string {
  const day = eventDay(e).replace(',', '');
  const when = e.allDay ? day : `${day}, ${timeLabel(e.startMs, e.timeZone)}`;
  return `New ${typeWord(e.type)}: ${e.title} · ${when}`;
}

/**
 * Several new events in one line (#224), soonest first: "10 new games, Jan
 * 9 – Mar 13 · First: vs. Eagles, Sat, Jan 9 at 10:00 AM". "New events"
 * when they aren't all of one type, and one date when they share it.
 */
export function eventsCreatedBody(events: EventView[]): string {
  const sorted = [...events].sort((a, b) => a.startMs - b.startMs);
  const words = new Set(sorted.map((e) => typeWord(e.type)));
  const word = words.size === 1 ? [...words][0] : 'event';
  const dates = sorted.map((e) => shortDate(e.allDay && e.startDate ? e.startDate : dateInZone(e.startMs, e.timeZone)));
  const range = [...new Set([dates[0], dates[dates.length - 1]])].join(' – ');
  return `${sorted.length} new ${word}s, ${range} · First: ${sorted[0].title}, ${whenLabel(sorted[0])}`;
}

/**
 * "Canceled: Practice, Tue, Oct 13 at 6:00 PM" (SCHED-7), and what the
 * person canceling it said, if anything (#171): "… · Rained out".
 */
export function eventCanceledBody(e: EventView): string {
  return withCancelNote(`Canceled: ${e.title}, ${whenLabel(e)}`, e);
}

function withCancelNote(line: string, e: EventView): string {
  return e.cancelNote ? `${line} · ${e.cancelNote}` : line;
}

/** An event card's line in chat (CHAT-11): "Practice · Tue, Oct 13 at 6:00 PM". */
export function eventCardText(e: EventView): string {
  const place = locationLabel(e.location);
  return `${e.title} · ${whenLabel(e)}${place ? ` · ${place}` : ''}`;
}

/** The same place: name, address, and pin, so moving the pin is a place change (#149). */
function sameLocation(a: EventView['location'], b: EventView['location']): boolean {
  return samePlace(a, b);
}

/** Whether the date, time, or place changed (SCHED-6: those notify). */
export function timeOrPlaceChanged(before: EventView, after: EventView): boolean {
  return (
    before.startMs !== after.startMs ||
    before.endMs !== after.endMs ||
    before.allDay !== after.allDay ||
    !sameLocation(before.location, after.location)
  );
}

/**
 * The eventChanged line for an edit (SCHED-6, SCHED-7), or null when the
 * edit doesn't notify: "Practice moved to Tue, Oct 13 at 6:30 PM",
 * "Practice location changed: Riverside Park", "Canceled: Practice, …".
 */
export function eventChangedBody(before: EventView, after: EventView): string | null {
  if (!before.canceled && after.canceled) return eventCanceledBody(after);
  if (after.canceled) return null;
  const moved = before.startMs !== after.startMs || before.allDay !== after.allDay;
  const endMoved = before.endMs !== after.endMs;
  const placeChanged = !sameLocation(before.location, after.location);
  const place = locationLabel(after.location);
  if (moved) return `${after.title} moved to ${whenLabel(after)}${placeChanged && place ? ` · ${place}` : ''}`;
  if (endMoved && !after.allDay) {
    const ends = `${after.title} now ends at ${timeLabel(after.endMs, after.timeZone)}`;
    return placeChanged && place ? `${ends} · ${place}` : ends;
  }
  if (endMoved) return `${after.title} now ends ${dayLabel(after.endMs - 1, after.timeZone)}`;
  if (placeChanged) return place ? `${after.title} location changed: ${place}` : `${after.title} location removed`;
  return null;
}

/**
 * "today", "tomorrow", or "on Sat, Oct 17": the event's day as seen from
 * [nowMs], in the event's zone.
 */
export function relativeDay(e: EventView, nowMs: number): string {
  // Tomorrow by the calendar, not now + 24 h: days around a clock change
  // are 23 or 25 hours long.
  const today = dateInZone(nowMs, e.timeZone);
  const tomorrow = addDays(today, 1);
  const day = e.allDay && e.startDate ? e.startDate : dateInZone(e.startMs, e.timeZone);
  if (day === today) return 'today';
  if (day === tomorrow) return 'tomorrow';
  return `on ${eventDay(e)}`;
}

/** What a reminder says of the event: "Practice today at 6:00 PM · Riverside Park". */
function reminderLine(e: EventView, nowMs: number): string {
  const time = e.allDay ? '' : ` at ${timeLabel(e.startMs, e.timeZone)}`;
  const place = locationLabel(e.location);
  return `${e.title} ${relativeDay(e, nowMs)}${time}${place ? ` · ${place}` : ''}`;
}

/**
 * A reminder (SCHED-8): "Reminder: Practice today at 6:00 PM · Riverside
 * Park". A guardian's names their players instead (PLAYER-7): "Emma,
 * Liam: Practice today at 6:00 PM · Riverside Park". A member who is the
 * player gets the plain reminder.
 */
export function reminderBody(e: EventView, nowMs: number, playerNames: string[] = []): string {
  return withPlayers(playerNames, reminderLine(e, nowMs), 'Reminder: ');
}

/**
 * A reminder posted for whoever hasn't RSVP'd (SCHED-8), which tells them
 * so: "You haven't RSVP'd yet: Practice tomorrow at 6:00 PM · Riverside
 * Park". A guardian's names their players (PLAYER-7): "Emma hasn't RSVP'd
 * yet: …", "Emma and Liam haven't …", and "You and Emma haven't …" for a
 * player who is also a guardian.
 */
export function unansweredBody(e: EventView, nowMs: number, playerNames: string[] = []): string {
  const who = playerNames.length ? andList(playerNames) : 'You';
  const one = playerNames.length === 1 && playerNames[0] !== 'You';
  return `${who} ${one ? "hasn't" : "haven't"} RSVP'd yet: ${reminderLine(e, nowMs)}`;
}

/**
 * A reminder that can be answered where it's read (#228), so it asks:
 * "Practice tomorrow at 11:00 AM, Riverside Park. Is Alex going?", or "Are
 * you going?" for one's own answer. The question is what the buttons under
 * it answer, so it's never the part that's cut: past the length a
 * notification shows, the place goes first, and then the end of the title.
 */
export function askBody(e: EventView, nowMs: number, person: { name: string; self: boolean }): string {
  const max = Limits.notificationBodyMax;
  const question = questionOf(person);
  const when = `${relativeDay(e, nowMs)}${e.allDay ? '' : ` at ${timeLabel(e.startMs, e.timeZone)}`}`;
  const place = locationLabel(e.location).replace(/[.\s]+$/, '');
  const fits = (line: string) => [...line].length <= max;
  const full = `${e.title} ${when}${place ? `, ${place}` : ''}. ${question}`;
  if (fits(full)) return full;
  const rest = ` ${when}. ${question}`;
  return `${truncate(e.title, max - [...rest].length)}${rest}`;
}

/** "Emma, Liam: …" for a guardian (PLAYER-7), else [prefix] + the line. */
export function withPlayers(playerNames: string[], line: string, prefix = ''): string {
  return playerNames.length ? `${playerNames.join(', ')}: ${line}` : `${prefix}${line}`;
}

/** "Emma", "Emma and Liam", "You, Emma, and Liam". */
export function andList(items: string[]): string {
  if (items.length <= 1) return items[0] ?? '';
  if (items.length === 2) return `${items[0]} and ${items[1]}`;
  return `${items.slice(0, -1).join(', ')}, and ${items.at(-1)}`;
}

/** "Tue and Thu", "Mon, Wed, and Fri". */
function weekdaysPhrase(weekdays: number[]): string {
  return andList([...new Set(weekdays)].sort((a, b) => a - b).map(weekdayName));
}

/** The times a series template sets. */
export interface SeriesTimes {
  allDay: boolean;
  startTime: string | null;
  timeZone: string;
}

/** "6:00 PM" from 'HH:mm'. */
function clockLabel(hhmm: string): string {
  const [h, m] = hhmm.split(':').map(Number);
  return format(Date.UTC(2024, 0, 1, h, m), 'UTC', { hour: 'numeric', minute: '2-digit' });
}

/**
 * A series in a few words (SCHED-3): "Tue and Thu at 6:00 PM, Oct 13 –
 * Dec 17", "daily at 9:00 AM, Jul 6 – Jul 10", "Tue every 2 weeks …".
 * [dates] are the dates it produces.
 */
export function seriesSummary(r: Pick<Recurrence, 'freq' | 'interval' | 'byWeekday'>, t: SeriesTimes, dates: string[]): string {
  const time = t.allDay || !t.startTime ? '' : ` at ${clockLabel(t.startTime)}`;
  if (dates.length === 1) {
    const day = format(dateMs(dates[0]), 'UTC', { weekday: 'short', month: 'short', day: 'numeric' });
    return `${day}${time}`;
  }
  const days =
    r.freq === 'daily'
      ? r.interval > 1
        ? `every ${r.interval} days`
        : 'daily'
      : `${weekdaysPhrase(r.byWeekday)}${r.interval > 1 ? ` every ${r.interval} weeks` : ''}`;
  const range = dates.length ? `, ${shortDate(dates[0])} – ${shortDate(dates[dates.length - 1])}` : '';
  return `${days}${time}${range}`;
}

/** "New: Practice, Tue and Thu at 6:00 PM, Oct 13 – Dec 17" (SCHED-3). */
export function seriesCreatedBody(title: string, summary: string): string {
  return `New: ${title.trim() || 'Event'}, ${summary}`;
}

/** "Practice changed: Mon and Wed at 6:00 PM, Oct 19 – Dec 16" (SCHED-6). */
export function seriesChangedBody(title: string, summary: string): string {
  return `${title.trim() || 'Event'} changed: ${summary}`;
}

/** "Canceled: Practice, 9 events from Tue, Oct 13" (SCHED-7). */
export function seriesCanceledBody(first: EventView, count: number): string {
  return count === 1
    ? eventCanceledBody(first)
    : withCancelNote(`Canceled: ${first.title}, ${count} events from ${eventDay(first)}`, first);
}

// ---- Reminders (SCHED-8) --------------------------------------------------

/** When an all-day event's reminders go out, in the team's zone: the evening before, not midnight. */
export const ALL_DAY_REMINDER_TIME = '18:00';

const DAY_MINUTES = 1440;

/** The whole days before an all-day event a reminder of [offset] minutes goes out: anything under a day is the day before. */
export function allDayReminderDays(offset: number): number {
  return Math.max(1, Math.ceil(offset / DAY_MINUTES));
}

/**
 * Each reminder's offset and when it's due. A timed event's is its start
 * minus the offset. An all-day event starts at midnight, so its reminders
 * go out at [ALL_DAY_REMINDER_TIME] in the event's zone on the day they're
 * before (1 day before: 6 PM the evening before). A shorter one, from the
 * 1.0 app, an import, or an older event, goes out the evening before too,
 * and reminders landing at the same time go out once, as the shortest.
 */
export function reminderTimes(e: EventView): { offset: number; atMs: number }[] {
  if (!e.allDay) return e.reminderOffsets.map((o) => ({ offset: o, atMs: e.startMs - o * MINUTE_MS }));
  const first = e.startDate ?? dateInZone(e.startMs, e.timeZone);
  const byTime = new Map<number, number>();
  for (const o of e.reminderOffsets) {
    if (!(o > 0)) continue;
    const atMs = wallTimeToMs(addDays(first, -allDayReminderDays(o)), ALL_DAY_REMINDER_TIME, e.timeZone);
    byTime.set(atMs, Math.min(byTime.get(atMs) ?? o, o));
  }
  return [...byTime].map(([atMs, offset]) => ({ offset, atMs })).sort((a, b) => a.atMs - b.atMs);
}

/**
 * The write a reminder time is worked out after (#180): when it was made
 * ([atMs]) and the event as it was before it ([had], null for a new one).
 */
export interface ReminderWrite {
  atMs: number;
  had: EventView | null;
}

/**
 * When the next reminder is due: the earliest reminder time still after
 * [nowMs] - [graceMs], or null when the event is canceled, has no
 * reminders, or they've all passed. After a [write], a time at or before
 * it counts only when the event already had it (#180): the grace is for a
 * reminder that fell due just before an edit, which the tick, every 5
 * minutes, may not have sent yet. One the write made itself, by creating
 * the event or moving its start or reminders, was already past when it
 * was made (an event saved at 9:02 PM for 9 PM tomorrow with 1 day
 * before), and is never sent.
 */
export function nextReminderAtMs(e: EventView, nowMs: number, graceMs = 0, write?: ReminderWrite): number | null {
  if (e.canceled) return null;
  const had = new Set(write?.had && !write.had.canceled ? reminderTimes(write.had).map((r) => r.atMs) : []);
  const times = reminderTimes(e)
    .map((r) => r.atMs)
    .filter((t) => t > nowMs - graceMs)
    .filter((t) => !write || t > write.atMs || had.has(t));
  return times.length ? Math.min(...times) : null;
}

/**
 * The reminder to send now: the latest one whose time has come, while the
 * event hasn't started. Older missed ones aren't sent on top of it.
 */
export function dueReminderOffset(e: EventView, nowMs: number): number | null {
  if (e.canceled || e.startMs <= nowMs) return null;
  const due = reminderTimes(e)
    .filter((r) => r.atMs <= nowMs)
    .map((r) => r.offset);
  return due.length ? Math.min(...due) : null;
}

/** One reminder per event, offset, and start time: moving the event allows it again. */
export function reminderDedupeKey(eventId: string, offset: number, startMs: number): string {
  return `${eventId}_r${offset}_${Math.floor(startMs / 1000)}`;
}

// ---- Who hears about an event (SCHED-6, SCHED-8, PLAYER-7) ----------------

/** What choosing an event's audience reads. */
export interface AudienceInput {
  /**
   * [coach]: a coach of the team, as the app's Membership.isCoach decides
   * it. [readOnly]: a read-only member (#218), who answers for nobody.
   */
  members: { uid: string; coach: boolean; readOnly?: boolean }[];
  /** Player links; a missing relation is a guardian's. */
  links: { uid: string; playerId: string; relation?: string }[];
  /** Active players on the team, by ID (pending ones aren't on the roster). */
  playerNames: Map<string, string>;
  /** Each participant's answer, by participant ID. */
  statuses: Map<string, string>;
  /**
   * 'change': the team minus Not going. 'reminder': only those taking
   * part. 'unanswered': only whoever hasn't RSVP'd (SCHED-8).
   */
  mode: 'change' | 'reminder' | 'unanswered';
  /** A basic group (kind 'group'), where everyone answers for themselves; unset, a team. */
  group?: boolean;
  /**
   * The team's coaches who answer for themselves ([askedCoaches], #199):
   * unset or empty on a team that hasn't turned Coaches RSVP too on, and
   * in a group.
   */
  askedCoaches?: ReadonlySet<string>;
}

/**
 * The answers that decide who hears about an event (PLAYER-7), by
 * participant ID. On a team (any kind but 'group'; a missing kind is a
 * team) players have answers, and so do its coaches once it turns Coaches
 * RSVP too on ([coaches]: who they are, and when it was first turned on,
 * #199): a coach's own answer counts when it was given since then
 * ([updatedMs]; one with no time yet counts). Every other member's own
 * answer, as from before RSVPs were players only, is left out (PLAYER-6),
 * and all of them while it's off. In a group, everyone answers for
 * themselves.
 */
export function statusesOf(
  rsvps: { participantId: string; participantType: string; status: string; updatedMs?: number }[],
  kind: string | undefined,
  coaches?: { uids: ReadonlySet<string>; sinceMs: number },
): Map<string, string> {
  const team = kind !== 'group';
  const counts = (r: (typeof rsvps)[number]) =>
    !team ||
    r.participantType === 'player' ||
    (r.participantType === 'member' &&
      coaches?.uids.has(r.participantId) === true &&
      (r.updatedMs || Infinity) >= coaches.sinceMs);
  return new Map(rsvps.filter(counts).map((r) => [r.participantId, r.status]));
}

/**
 * Who hears about an event, each with the players to name (PLAYER-7). A
 * member linked to players hears for the ones who didn't say Not going: a
 * guardian named per player, the player themselves plainly ("You" when
 * they're also a guardian there). Coaches and members not linked to any
 * player go by their own answer, and no answer counts: on a team they
 * have none ([statusesOf]), so they always hear; in a group, a member who
 * said Not going doesn't. Linked members all of whose players said Not
 * going hear nothing, unless they're coaches. 'change' and 'reminder'
 * pick the same people.
 *
 * On a team whose coaches RSVP too ([AudienceInput.askedCoaches], #199),
 * a coach's own answer is in [statuses], so one who said Not going stops
 * hearing for themselves. They still hear for each player of theirs who
 * didn't, named for the player (the owner, 2026-12-19).
 *
 * 'unanswered' (SCHED-8) picks only whoever hasn't RSVP'd. On a team,
 * that's the members linked to players with no answer, named the same
 * way, and the coaches who answer for themselves and haven't ("You", or
 * "You and Emma" beside a player of theirs with no answer). Nobody else
 * for themselves, since only players and those coaches answer there
 * (PLAYER-6): other coaches and unlinked members hear nothing. In a
 * group, it's the members with no answer of their own. Never a read-only
 * member (#218), for themselves or a player: they can't RSVP, so nobody
 * asks them to. They hear of changes and get the plain reminders like
 * anyone else, and a player's other guardians are still asked.
 */
export function audienceOf(a: AudienceInput): Map<string, string[]> {
  const out = new Map<string, string[]>();
  const unanswered = a.mode === 'unanswered';
  // Whose turn it still is: no answer yet, or else anything but Not going.
  const counts = unanswered ? (id: string) => !a.statuses.has(id) : (id: string) => a.statuses.get(id) !== 'not_going';
  const linksOf = new Map<string, { playerId: string; self: boolean }[]>();
  for (const l of a.links) {
    if (!a.playerNames.has(l.playerId)) continue;
    linksOf.set(l.uid, [...(linksOf.get(l.uid) ?? []), { playerId: l.playerId, self: l.relation === 'self' }]);
  }
  for (const m of a.members) {
    if (unanswered && m.readOnly) continue;
    const links = linksOf.get(m.uid) ?? [];
    const counted = links.filter((l) => counts(l.playerId));
    const self = counted.some((l) => l.self);
    const names = counted
      .filter((l) => !l.self)
      .map((l) => a.playerNames.get(l.playerId)!)
      .sort((x, y) => x.localeCompare(y));
    // Still to answer for themselves: the player, or a coach who RSVPs
    // too and hasn't (#199).
    const own = self || (unanswered && a.askedCoaches?.has(m.uid) === true && counts(m.uid));
    if (names.length) out.set(m.uid, own ? ['You', ...names] : names);
    else if (own) out.set(m.uid, []);
    else if (counts(m.uid) && (unanswered ? a.group === true : m.coach || !links.length)) out.set(m.uid, []);
  }
  return out;
}

/** The one answer a reminder asks someone for (#228): whose, and how to ask. */
export interface OneAsk {
  participantId: string;
  name: string;
  self: boolean;
}

/**
 * Who a reminder can be answered from where it's read (#228): everyone it
 * reaches about just one player who has no answer yet, or about just their
 * own answer, in a group or as a coach the team asks (#199). A reminder
 * about two asks nothing, since its buttons couldn't say who they're for;
 * nor does one to a read-only member (#218), who answers for nobody, or
 * about someone who has answered. [AudienceInput.mode] is the reminder's,
 * so it's about the same players [audienceOf] names.
 */
export function asksOf(a: AudienceInput): Map<string, OneAsk> {
  const out = new Map<string, OneAsk>();
  for (const m of a.members) {
    if (m.readOnly) continue;
    const about = a.links
      .filter((l) => l.uid === m.uid && a.playerNames.has(l.playerId))
      .filter((l) => (a.mode === 'unanswered' ? !a.statuses.has(l.playerId) : a.statuses.get(l.playerId) !== 'not_going'))
      .map((l) => ({ participantId: l.playerId, name: a.playerNames.get(l.playerId)!, self: l.relation === 'self' }));
    if ((a.group === true || a.askedCoaches?.has(m.uid)) && !a.statuses.has(m.uid)) {
      about.push({ participantId: m.uid, name: '', self: true });
    }
    if (about.length === 1 && !a.statuses.has(about[0].participantId)) out.set(m.uid, about[0]);
  }
  return out;
}

/** First names, as the roster labels players (PLAYER-8). */
function firstName(name: string): string {
  return name.trim().split(/\s+/)[0] ?? name;
}

/** Reads who hears about one event ([audienceOf]). */
export async function eventAudience(
  groupId: string,
  eventId: string,
  mode: AudienceInput['mode'],
): Promise<Map<string, string[]>> {
  return audienceOf({ ...(await readAudience(groupId, eventId)).input, mode });
}

/** A reminder's recipients, and what each is told and asked. */
export interface ReminderPeople {
  uids: string[];
  body: (uid: string) => string;
  ask: (uid: string) => Ask | null;
}

/**
 * Who a reminder of event [data] goes to at [nowMs], and its words for
 * each (SCHED-8, PLAYER-7): for whoever is taking part ('reminder'), or
 * hasn't RSVP'd ('unanswered'). Someone it asks for one answer ([asksOf])
 * gets the question, which their iPhone answers from the notification
 * (#228), while the event and the team take answers.
 */
export async function reminderPeople(
  groupId: string,
  eventId: string,
  data: DocumentData,
  mode: 'reminder' | 'unanswered',
  nowMs: number,
): Promise<ReminderPeople> {
  const { input, group } = await readAudience(groupId, eventId);
  const view = eventView(data);
  const people = audienceOf({ ...input, mode });
  const open =
    takesAnswers(data, nowMs) &&
    !view.canceled &&
    !startedBefore(view, nowMs) &&
    group?.archivedAt == null &&
    !closedToMembers(group);
  const asks = open ? asksOf({ ...input, mode }) : new Map<string, OneAsk>();
  const maybe = (group?.settings as { allowMaybe?: unknown } | undefined)?.allowMaybe !== false;
  return {
    uids: [...people.keys()],
    body: (uid) => {
      const one = asks.get(uid);
      if (one) return askBody(view, nowMs, one);
      const names = people.get(uid) ?? [];
      return mode === 'unanswered' ? unansweredBody(view, nowMs, names) : reminderBody(view, nowMs, names);
    },
    ask: (uid) => {
      const one = asks.get(uid);
      return one ? { eventId, participantId: one.participantId, maybe } : null;
    },
  };
}

/** Reads what [audienceOf] and [asksOf] need for one event, and its team. */
async function readAudience(
  groupId: string,
  eventId: string,
): Promise<{ input: Omit<AudienceInput, 'mode'>; group: DocumentData | undefined }> {
  const [group, members, rsvps, links, players] = await Promise.all([
    db().collection(Collections.groups).doc(groupId).get(),
    db().collection(Collections.groupMembers).where('groupId', '==', groupId).select('uid', 'role', 'coach', 'readOnly').get(),
    db()
      .collection(Collections.rsvps)
      .where('eventId', '==', eventId)
      .select('participantId', 'participantType', 'status', 'updatedAt')
      .get(),
    db().collection(Collections.playerGuardians).where('groupId', '==', groupId).select('uid', 'playerId', 'relation').get(),
    db().collection(Collections.players).where('groupId', '==', groupId).select('displayName', 'status').get(),
  ]);
  const memberList = members.docs.map((d) => ({
    uid: String(d.get('uid')),
    coach: isCoach(d.data()),
    readOnly: isReadOnly(d.data()),
  }));
  const linkList = links.docs.map((d) => ({
    uid: String(d.get('uid')),
    playerId: String(d.get('playerId')),
    relation: d.get('relation') === 'self' ? 'self' : 'guardian',
  }));
  const playerNames = new Map(
    players.docs
      .filter((d) => d.get('status') !== 'pending')
      .map((d) => [d.id, firstName(String(d.get('displayName') ?? ''))]),
  );
  // The coaches with their own answer, where the team asks them (#199).
  const coaches = asksCoaches(group.data()) ? askedCoaches(memberList, linkList, playerNames) : new Set<string>();
  const input = {
    group: group.get('kind') === 'group',
    members: memberList,
    askedCoaches: coaches,
    statuses: statusesOf(
      rsvps.docs.map((d) => ({
        participantId: String(d.get('participantId')),
        participantType: String(d.get('participantType')),
        status: String(d.get('status')),
        updatedMs: msOf(d.get('updatedAt')),
      })),
      group.get('kind') as string | undefined,
      { uids: coaches, sinceMs: msOf(group.get('coachesRsvpSince')) },
    ),
    links: linkList,
    playerNames,
  };
  return { input, group: group.data() };
}

/** Where an event's notifications go (NOTIF-6). */
export function eventRoute(groupId: string, eventId: string): string {
  return `/g/${groupId}/schedule/e/${eventId}`;
}

/**
 * The team's Schedule, for a notification about several new events (#224),
 * and for one that says someone can answer for a player now (#227).
 */
export function scheduleRoute(groupId: string): string {
  return `/g/${groupId}/schedule`;
}

/**
 * Tells an event's audience of a change to it, naming each guardian's
 * players (PLAYER-7). [line] is the wording for the players named.
 */
export async function notifyEventAudience(input: {
  kind: 'eventChanged';
  groupId: string;
  eventId: string;
  event: EventView;
  mode: AudienceInput['mode'];
  line: (names: string[]) => string;
  actor: { uid: string; name: string } | null;
  /** Left out, though part of the audience: whoever made the change (#222). */
  exclude?: string[];
  dedupeKey: string;
}): Promise<string[]> {
  return trySend(async () => {
    const audience = await eventAudience(input.groupId, input.eventId, input.mode);
    if (!audience.size) return null;
    return {
      kind: input.kind,
      groupId: input.groupId,
      recipients: { uids: [...audience.keys()] },
      actor: input.actor,
      ...(input.exclude ? { exclude: input.exclude } : {}),
      target: { type: 'event', id: input.eventId },
      route: eventRoute(input.groupId, input.eventId),
      params: { title: input.event.title },
      body: (uid: string) => input.line(audience.get(uid) ?? []),
      waiting: answersWaitingFor,
      dedupeKey: input.dedupeKey,
    };
  });
}

/**
 * Sends a reminder of event [data] (SCHED-8): on the tick, or posted by
 * hand by [actor], to the people [reminderPeople] finds.
 */
async function sendReminder(input: {
  groupId: string;
  eventId: string;
  data: DocumentData;
  mode: 'reminder' | 'unanswered';
  actor: { uid: string; name: string } | null;
  dedupeKey: string;
  nowMs: number;
}): Promise<string[]> {
  return trySend(async () => {
    const people = await reminderPeople(input.groupId, input.eventId, input.data, input.mode, input.nowMs);
    if (!people.uids.length) return null;
    return {
      kind: 'eventReminder',
      groupId: input.groupId,
      recipients: { uids: people.uids },
      actor: input.actor,
      target: { type: 'event', id: input.eventId },
      route: eventRoute(input.groupId, input.eventId),
      params: { title: eventView(input.data).title },
      body: people.body,
      ask: people.ask,
      waiting: answersWaitingFor,
      dedupeKey: input.dedupeKey,
    };
  });
}

// ---- Coaches hear when a player can't go (#197) ---------------------------

/**
 * How close to an event's start a player's Can't go tells the team's
 * coaches and admins (#197, TEAM-5), in hours: what its admins picked
 * (`groups.notGoingAlertHours`, one of NOT_GOING_ALERT_HOURS, where 0 is
 * any time before the start), or 24 for a team that hasn't picked.
 */
export function notGoingAlertHoursOf(group: Record<string, unknown> | undefined): number {
  const picked = group?.notGoingAlertHours;
  return (NOT_GOING_ALERT_HOURS as readonly unknown[]).includes(picked)
    ? (picked as number)
    : Limits.notGoingAlertHoursDefault;
}

/** What an RSVP write tells the coaches: the answer it left, and the one before it (null for none). */
export interface NotGoingChange {
  from: 'going' | 'maybe' | null;
  to: 'not_going' | 'maybe';
}

/**
 * What a write to an RSVP means for the coaches (#197), or null when it
 * tells them nothing. A player who is now Not going does, whatever they
 * were before: Going, Maybe, or no answer (the owner, 2026-12-18: "if
 * somebody had no status and marked not going that would still be
 * something coaches would want more immediate notifications of"). So does
 * a player who went from Going to Maybe. Nothing else: not a first Maybe,
 * an answer cleared or changed back toward Going, or a note alone. A
 * member's own answer reads the same way, but tells them only when it's a
 * coach's on a team whose coaches RSVP too (#199), which
 * [alertCoachesOfNotGoing] decides: anyone else's, and everyone's in a
 * group, tells nobody.
 */
export function notGoingChange(before: DocumentData | undefined, after: DocumentData | undefined): NotGoingChange | null {
  if (!after || (after.participantType !== 'player' && after.participantType !== 'member')) return null;
  const was: unknown = before && before.participantType === after.participantType ? before.status : undefined;
  if (after.status === 'not_going' && was !== 'not_going') {
    return { from: was === 'going' || was === 'maybe' ? was : null, to: 'not_going' };
  }
  if (after.status === 'maybe' && was === 'going') return { from: 'going', to: 'maybe' };
  return null;
}

/**
 * Whether an answer given at [atMs] is close enough to the event's start
 * to tell the coaches (#197): before it starts, and no more than [hours]
 * before; 0 hours is any time before. An all-day event has no start time,
 * so it hasn't started until its first day is over ([startedBefore]).
 * Never for a canceled event, or once it has started: answers changed
 * then are attendance, which the coaches are there to see.
 */
export function inNotGoingAlertWindow(e: EventView, atMs: number, hours: number): boolean {
  if (e.canceled || !e.startMs) return false;
  if (e.allDay ? startedBefore(e, atMs) : e.startMs <= atMs) return false;
  return hours === 0 || e.startMs - atMs <= hours * HOUR_MS;
}

/** The answers as the app's buttons word them. */
const ANSWER_WORDS = { going: 'Going', maybe: 'Maybe', not_going: "Can't go" } as const;

/**
 * The line the coaches get (#197, NOTIF-5): "Sam Rivera can't go: Practice
 * today at 6:00 PM" for a first answer, and for a change what it was:
 * "Sam Rivera changed from Going to Can't go: Practice today at 6:00 PM",
 * "… from Going to Maybe: …". The day is as seen from [nowMs], in the
 * event's zone; an all-day event has no time.
 */
export function notGoingBody(
  playerName: string,
  change: NotGoingChange,
  e: EventView,
  nowMs: number,
  note = '',
): string {
  const who = playerName.trim() || 'A player';
  const what = whatAndWhen(e, nowMs);
  const line = change.from
    ? `${who} changed from ${ANSWER_WORDS[change.from]} to ${ANSWER_WORDS[change.to]}: ${what}`
    : `${who} can't go: ${what}`;
  // The answer's note rides along (#198): "… at 6:00 PM · "Out of town"".
  return note.trim() ? `${line} · "${note.trim()}"` : line;
}

/** "Practice today at 6:00 PM": the event as the coaches' lines name it, the day as seen from [nowMs]. */
function whatAndWhen(e: EventView, nowMs: number): string {
  const time = e.allDay ? '' : ` at ${timeLabel(e.startMs, e.timeZone)}`;
  return `${e.title} ${relativeDay(e, nowMs)}${time}`;
}

/**
 * The line the coaches get when a note follows the answer they were just
 * told of (#198): "Sam Rivera's note: "Out of town" · Practice today at
 * 6:00 PM".
 */
export function noteFollowUpBody(playerName: string, note: string, e: EventView, nowMs: number): string {
  const who = playerName.trim() || 'A player';
  return `${who}'s note: "${note.trim()}" · ${whatAndWhen(e, nowMs)}`;
}

/**
 * A coach as the coaches' lines name them (#199): "Coach Sam Rivera", so
 * nobody takes them for a player. A name that already starts with Coach
 * ("Coach Lee") is left as it is.
 */
export function coachName(name: unknown): string {
  const who = typeof name === 'string' ? name.trim() : '';
  if (!who) return 'A coach';
  return /^coach\b/i.test(who) ? who : `Coach ${who}`;
}

/**
 * Whether [uid] is one of [groupId]'s active players themselves (a 'self'
 * link, PLAYER-3): a coach who plays answers on the player's row, so
 * their own answer isn't a coach's (#199, [askedCoaches]).
 */
async function playsOn(groupId: string, uid: string): Promise<boolean> {
  const links = await db()
    .collection(Collections.playerGuardians)
    .where('groupId', '==', groupId)
    .where('uid', '==', uid)
    .select('playerId', 'relation')
    .get();
  const own = links.docs.filter((d) => d.get('relation') === 'self').map((d) => String(d.get('playerId')));
  if (!own.length) return false;
  const players = await db().getAll(...own.map((id) => db().collection(Collections.players).doc(id)));
  return players.some((p) => p.exists && p.get('groupId') === groupId && p.get('status') !== 'pending');
}

/**
 * Whether a membership is one of the team's coaches or admins, who hear
 * when a player can't go (#197): its owner and admins, and the members its
 * admins made coaches (TEAM-3). The owner, who coaches until someone says
 * otherwise, is here as the owner either way.
 */
export function coachOrAdmin(member: { role?: unknown; coach?: unknown }): boolean {
  return member.role === 'owner' || member.role === 'admin' || member.coach === true;
}

/**
 * rsvps written → the team's coaches and admins hear that a player can't
 * go, or went from Going to Maybe ([notGoingChange]), when the answer was
 * given inside the team's window before the event starts
 * ([inNotGoingAlertWindow], [notGoingAlertHoursOf]; #197, NOTIF-2). Only
 * them, never the rest of the team, and not whoever gave the answer: a
 * coach answering for a player, their own or anyone's, isn't told of it.
 * It's about the player, so it names nobody else and has no actor: a coach
 * who blocked the parent still hears. Each can turn it off for themselves
 * (the playerNotGoing switch, NOTIF-4).
 *
 * On a team whose coaches RSVP too (#199), a coach's own late Can't go
 * tells the other coaches and admins the same way, inside the same
 * window: "Coach Sam Rivera can't go: …". Not the coach, whoever gave the
 * answer. Only for a coach who answers for themselves ([askedCoaches]);
 * what they answered before the team asked its coaches isn't what it
 * "changed from". Any other member's own answer tells nobody.
 *
 * One notification per answer: the key is the RSVP's ID and the time it
 * was written, so a trigger that runs twice tells them once, and a second
 * change of mind tells them again. An answer more than 10 minutes old is
 * skipped: a restore putting old answers back (#162), or a trigger that
 * ran too late to be news. Returns who the push was for.
 */
export async function alertCoachesOfNotGoing(
  rsvpDocId: string,
  before: DocumentData | undefined,
  after: DocumentData | undefined,
  nowMs = Date.now(),
): Promise<string[]> {
  const change = notGoingChange(before, after);
  if (!change || !after) return [];
  const answeredMs = msOf(after.updatedAt) || nowMs;
  if (nowMs - answeredMs > NOTIFY_GIVE_UP_MS) return [];
  const eventId = typeof after.eventId === 'string' ? after.eventId : '';
  const groupId = typeof after.groupId === 'string' ? after.groupId : '';
  if (!eventId || !groupId) return [];
  return trySend(async () => {
    const [event, group, note] = await Promise.all([
      db().collection(Collections.events).doc(eventId).get(),
      db().collection(Collections.groups).doc(groupId).get(),
      // The answer's note (#198), saved with it or before it.
      db().collection(Collections.rsvpNotes).doc(rsvpDocId).get(),
    ]);
    if (!event.exists || !group.exists || event.get('groupId') !== groupId) return null;
    // A team a super admin archived (#203) tells nobody anything.
    if (isHidden(group.data())) return null;
    // A restore under way writes answers as they were (#162): old news.
    if (restoreWrite(undefined, group.data()) || restoreWrite(undefined, event.data())) return null;
    // A member's own answer is a coach's, where the team asks them (#199).
    const coach = after.participantType === 'member';
    if (coach && !asksCoaches(group.data())) return null;
    const view = eventView(event.data()!);
    if (!inNotGoingAlertWindow(view, answeredMs, notGoingAlertHoursOf(group.data()))) return null;
    // One from before #198 may still be on the answer, on its way over.
    const noteText = noteTextOf(note.get('note')) || noteTextOf(after.note);
    const members = await db()
      .collection(Collections.groupMembers)
      .where('groupId', '==', groupId)
      .select('uid', 'role', 'coach')
      .get();
    const exclude = typeof after.respondedBy === 'string' && after.respondedBy ? [after.respondedBy] : [];
    let told: NotGoingChange | null = change;
    let who = String(after.participantName ?? '');
    if (coach) {
      const uid = String(after.participantId ?? '');
      const theirs = members.docs.find((d) => d.get('uid') === uid);
      if (!theirs || !isCoach(theirs.data()) || (await playsOn(groupId, uid))) return null;
      // An answer from before the team asked its coaches was hidden: this one is their first.
      if (before && msOf(before.updatedAt) < msOf(group.get('coachesRsvpSince'))) told = notGoingChange(undefined, after);
      if (!told) return null;
      who = coachName(who);
      // The coach knows; it's for the others.
      exclude.push(uid);
    }
    const uids = members.docs.filter((d) => coachOrAdmin(d.data())).map((d) => String(d.get('uid')));
    if (!uids.length) return null;
    return {
      kind: 'playerNotGoing',
      groupId,
      recipients: { uids },
      exclude,
      actor: null,
      target: { type: 'event', id: eventId },
      route: eventRoute(groupId, eventId),
      params: { title: view.title },
      body: notGoingBody(who, told, view, answeredMs, noteText),
      dedupeKey: notGoingAlertKey(rsvpDocId, answeredMs),
      teamName: String(group.get('name') ?? ''),
    };
  });
}

/** The dedupe key of the coaches' alert for the answer [rsvpDocId] saved at [answeredMs] (#197). */
export function notGoingAlertKey(rsvpDocId: string, answeredMs: number): string {
  return `${rsvpDocId}_out_${answeredMs}`;
}

// ---- Notes on answers (#198) ----------------------------------------------

/** A note's words, trimmed, or '' when there are none. */
export function noteTextOf(v: unknown): string {
  return typeof v === 'string' ? v.trim() : '';
}

/**
 * rsvpNotes written → when the note follows an answer the coaches were
 * just told of (#197), they're told of the note too (#198): someone taps
 * Can't go, the alert goes at once, and a moment later they add "Out of
 * town". It goes only when the answer's alert went out ([notGoingAlertKey]'s
 * marker), the note is newer than the answer (one saved with it or before
 * it rode along on the alert), it has words that changed, it was saved
 * within 10 minutes (a restore's old notes are left alone), and the event
 * hasn't started or been canceled. Once for each alert: a second edit isn't
 * pushed, and the event's page has the latest. Not to whoever wrote it. A
 * coach's note on their own answer (#199) follows its alert the same way,
 * named as the alert named them, and isn't sent to that coach.
 * Returns who the push was for.
 */
export async function alertCoachesOfNote(
  noteDocId: string,
  before: DocumentData | undefined,
  after: DocumentData | undefined,
  nowMs = Date.now(),
): Promise<string[]> {
  const text = noteTextOf(after?.note);
  if (!after || !text || text === noteTextOf(before?.note)) return [];
  const notedMs = msOf(after.updatedAt) || nowMs;
  if (nowMs - notedMs > NOTIFY_GIVE_UP_MS) return [];
  const eventId = typeof after.eventId === 'string' ? after.eventId : '';
  const groupId = typeof after.groupId === 'string' ? after.groupId : '';
  // A player's, or a coach's own: only an answer that was alerted has a marker to follow.
  const coach = after.participantType === 'member';
  if (!eventId || !groupId || (after.participantType !== 'player' && !coach)) return [];
  return trySend(async () => {
    const answer = await db().collection(Collections.rsvps).doc(noteDocId).get();
    if (!answer.exists) return null;
    const answeredMs = msOf(answer.get('updatedAt'));
    // Saved with the answer, or before it: the alert carried it.
    if (!answeredMs || notedMs <= answeredMs) return null;
    const alertKey = notGoingAlertKey(noteDocId, answeredMs);
    const [alerted, event, group] = await Promise.all([
      db().collection(Collections.notifyLog).doc(alertKey).get(),
      db().collection(Collections.events).doc(eventId).get(),
      db().collection(Collections.groups).doc(groupId).get(),
    ]);
    if (!alerted.exists || !event.exists || !group.exists || event.get('groupId') !== groupId) return null;
    // A team a super admin archived (#203) tells nobody anything.
    if (isHidden(group.data())) return null;
    const view = eventView(event.data()!);
    if (view.canceled || (view.allDay ? startedBefore(view, notedMs) : view.startMs <= notedMs)) return null;
    const members = await db()
      .collection(Collections.groupMembers)
      .where('groupId', '==', groupId)
      .select('uid', 'role', 'coach')
      .get();
    const uids = members.docs.filter((d) => coachOrAdmin(d.data())).map((d) => String(d.get('uid')));
    if (!uids.length) return null;
    const name = answer.get('participantName');
    return {
      kind: 'playerNotGoing',
      groupId,
      recipients: { uids },
      exclude: [
        ...(typeof after.updatedBy === 'string' && after.updatedBy ? [after.updatedBy] : []),
        ...(coach ? [String(after.participantId ?? '')] : []),
      ],
      actor: null,
      target: { type: 'event', id: eventId },
      route: eventRoute(groupId, eventId),
      params: { title: view.title },
      body: noteFollowUpBody(coach ? coachName(name) : String(name ?? ''), text, view, notedMs),
      dedupeKey: `${alertKey}_note`,
      teamName: String(group.get('name') ?? ''),
    };
  });
}

/**
 * rsvps written → a note saved on the answer before #198 moves to its own
 * record (rsvpNotes, under the answer's ID), which only the person, whoever
 * answers for them, and the team's admins and coaches read, and comes off
 * the answer, which the whole team reads. A record already there (a newer
 * note) wins and the old one is dropped. A cleared answer's note moves
 * too, since a note stays when its answer is cleared. The nightly job
 * moves the ones nobody touches ([moveOldRsvpNotes]). Returns whether it
 * moved one.
 */
export async function moveOldRsvpNote(
  rsvpDocId: string,
  before: DocumentData | undefined,
  after: DocumentData | undefined,
): Promise<boolean> {
  const source = after ?? before;
  const text = noteTextOf(source?.note);
  if (!source || !text) return false;
  const answerRef = db().collection(Collections.rsvps).doc(rsvpDocId);
  const noteRef = db().collection(Collections.rsvpNotes).doc(rsvpDocId);
  return db().runTransaction(async (tx) => {
    const [answer, note] = await Promise.all([tx.get(answerRef), tx.get(noteRef)]);
    const current = answer.exists ? answer.data()! : after ? null : source;
    if (!current || noteTextOf(current.note) !== text) return false;
    if (!note.exists) tx.set(noteRef, rsvpNoteFrom(current, text));
    if (answer.exists) tx.update(answerRef, { note: '' });
    return true;
  });
}

/** A record in rsvpNotes for the answer [r] and its note [text]. */
export function rsvpNoteFrom(r: DocumentData, text: string): DocumentData {
  return {
    eventId: r.eventId,
    groupId: r.groupId,
    participantType: r.participantType,
    participantId: r.participantId,
    note: text,
    updatedBy: typeof r.respondedBy === 'string' ? r.respondedBy : '',
    updatedAt: r.updatedAt instanceof Timestamp ? r.updatedAt : FieldValue.serverTimestamp(),
    eventStartAt: r.eventStartAt ?? null,
  };
}

// ---- Event cards in chat (CHAT-11) ----------------------------------------

/** A member's name, photo, and icon color (SET-8) as messages carry them. */
export async function authorSnapshot(
  groupId: string,
  uid: string,
): Promise<{
  authorName: string;
  authorPhotoPath: string | null;
  authorAvatarColor: string | null;
  authorPlayerSummary: string | null;
}> {
  const m = await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).get();
  return {
    authorName: m.exists ? String(m.get('displayName') ?? '') : '',
    authorPhotoPath: m.exists ? ((m.get('photoPath') as string | null | undefined) ?? null) : null,
    authorAvatarColor: m.exists ? ((m.get('avatarColor') as string | null | undefined) ?? null) : null,
    authorPlayerSummary: m.exists ? ((m.get('playerSummary') as string | null | undefined) ?? null) : null,
  };
}

/**
 * Posts an event card in the team's chat, from the event's creator, with
 * the ID [messageId] (the event's or series' own ID), so a retried trigger
 * can't post twice. Message type 'event' carries eventId, and seriesId for
 * a series card. A cancel's card (#171) is from the person who canceled,
 * under [cancelCardId], and says how many events were canceled. Returns
 * false when it was already there.
 */
export async function postEventCard(card: {
  messageId: string;
  groupId: string;
  authorId: string;
  text: string;
  eventId: string;
  seriesId: string | null;
  /** Posted again as a reminder, by hand (SCHED-8) or by Pester mode (#202). */
  reminder?: boolean;
  /**
   * Pester mode's daily reminder (#202): marked, so the next day's finds
   * it and hides it.
   */
  pester?: boolean;
  /**
   * A reminder's: when it hides itself, a day after its event ends
   * (#190), unless its team turned Hide past event reminders off by then.
   */
  hideAt?: Timestamp;
  /** A cancel's card (#171): how many events it canceled, this one first. */
  canceledCount?: number;
}): Promise<boolean> {
  const author = await authorSnapshot(card.groupId, card.authorId);
  // Chat search finds the card by its title, time, and place (CHAT-20).
  const words = searchWords(card.text);
  try {
    await db()
      .collection(Collections.messages)
      .doc(card.messageId)
      .create({
        groupId: card.groupId,
        authorId: card.authorId,
        ...author,
        type: 'event',
        text: card.text,
        ...(words.length ? { words } : {}),
        eventId: card.eventId,
        seriesId: card.seriesId,
        ...(card.reminder ? { reminder: true } : {}),
        ...(card.pester ? { pester: true } : {}),
        ...(card.hideAt ? { hideAt: card.hideAt } : {}),
        ...(card.canceledCount ? { canceledCount: card.canceledCount } : {}),
        attachments: [],
        reactions: {},
        createdAt: FieldValue.serverTimestamp(),
      });
    return true;
  } catch (e) {
    if ((e as { code?: unknown }).code === ALREADY_EXISTS) return false;
    throw e;
  }
}

/** The chat message a cancel posts (#171), named after its first event. */
export function cancelCardId(eventId: string): string {
  return `${eventId}_canceled`;
}

/** How an event is canceled (#171). */
export interface CancelOptions {
  /** Tell the team, as a cancel always did. */
  notify: boolean;
  /** Post the event's card in the chat, marked Canceled. */
  postToChat: boolean;
}

/**
 * How the cancel written on a one-off event asked to be done (#171): the
 * app writes cancelNotify and cancelPost with canceledAt. A cancel without
 * them, from an app from before this, tells the team and posts nothing, as
 * it always did.
 */
export function cancelOptionsOf(d: DocumentData): CancelOptions {
  return { notify: d.cancelNotify !== false, postToChat: d.cancelPost === true };
}

/**
 * Whether the write that left a one-off event as [d] asked for its change
 * of date, time or place to tell nobody (#179). The edit form writes
 * quietChangeAt with the edit when Notify team is unchecked, and the rules
 * hold it to the write's own time, as they hold updatedAt, so the two are
 * equal only on the write that set it. A later edit moves updatedAt on and
 * tells the team as always, from any app, an older one included, which
 * never writes the field.
 */
export function quietChange(d: DocumentData): boolean {
  return d.quietChangeAt instanceof Timestamp && d.updatedAt instanceof Timestamp && d.quietChangeAt.isEqual(d.updatedAt);
}

/**
 * Who made the write that left a one-off event as [d], or null when it
 * doesn't say (#222). The edit form writes editedBy with editedAt, and the
 * rules hold them to whoever is signed in and the write's own time, so
 * they name this write's editor only while editedAt is its updatedAt: a
 * later edit from an app from before this moves updatedAt on and leaves
 * the last editor's name behind.
 */
export function editorOf(d: DocumentData): string | null {
  return typeof d.editedBy === 'string' &&
    d.editedBy &&
    d.editedAt instanceof Timestamp &&
    d.updatedAt instanceof Timestamp &&
    d.editedAt.isEqual(d.updatedAt)
    ? d.editedBy
    : null;
}

/** Who a reminder posted by hand notifies (SCHED-8). */
export type RepostAudience = 'everyone' | 'unanswered';

/**
 * Posts an event in the team's chat again, as a reminder by hand (SCHED-8):
 * a new card, marked as a reminder, with the event's live RSVPs, from
 * [caller]. [audience] says who hears about it: 'everyone' but Not going,
 * as with the scheduled reminders, or only whoever hasn't RSVP'd
 * ('unanswered'), told that they haven't, which needs an event still
 * taking answers: RSVPs on, not started, and before its deadline. Team
 * admins (super admins too) and the event's creator, on an open team, for
 * an event that isn't canceled or over; once an hour per event, so a team
 * isn't flooded.
 */
export async function repostEventToChat(
  eventId: string,
  caller: { uid: string; superAdmin: boolean },
  audience: RepostAudience = 'everyone',
  nowMs = Date.now(),
): Promise<{ messageId: string }> {
  const snap = await db().collection(Collections.events).doc(eventId).get();
  if (!snap.exists) throw new HttpsError('not-found', 'event-not-found');
  const data = snap.data()!;
  const groupId = String(data.groupId);
  await requireOpenTeam(groupId, caller.superAdmin);
  const member = await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, caller.uid)).get();
  if (!member.exists) throw new HttpsError('permission-denied', 'Members only.');
  const role = String(member.get('role'));
  const isAdmin = caller.superAdmin || role === 'owner' || role === 'admin';
  if (!isAdmin && data.createdBy !== caller.uid) {
    throw new HttpsError('permission-denied', 'Only team admins can post a reminder.');
  }
  // The event's creator, made read-only since (#218), posts nothing.
  if (!isAdmin && isReadOnly(member.data())) throw readOnlyRefusal();
  const view = eventView(data);
  if (view.canceled) throw new HttpsError('failed-precondition', 'event-canceled');
  if (view.endMs <= nowMs) throw new HttpsError('failed-precondition', 'event-over');
  const unanswered = audience === 'unanswered';
  if (unanswered) {
    // As "Email people who haven't RSVP'd" asks (SCHED-14), before the
    // hour's one reminder is used.
    const deadlineMs = msOf(data.rsvpDeadline);
    if (data.rsvpEnabled === false) throw new HttpsError('failed-precondition', 'no-rsvps');
    if (view.startMs <= nowMs) throw new HttpsError('failed-precondition', 'event-started');
    if (deadlineMs && deadlineMs <= nowMs) throw new HttpsError('failed-precondition', 'deadline-passed');
  }
  await consumeRateLimit(eventId, 'eventRepost', 1, 'hour');
  const messageId = db().collection(Collections.messages).doc().id;
  await postEventCard({
    messageId,
    groupId,
    authorId: caller.uid,
    text: eventCardText(view),
    eventId,
    seriesId: null,
    reminder: true,
    hideAt: Timestamp.fromMillis(view.endMs + REMINDER_HIDE_AFTER_MS),
  });
  await sendReminder({
    groupId,
    eventId,
    data,
    mode: unanswered ? 'unanswered' : 'reminder',
    actor: { uid: caller.uid, name: String(member.get('displayName') ?? '') },
    dedupeKey: `${eventId}_repost_${messageId}`,
    nowMs,
  });
  return { messageId };
}

// ---- Past reminders (#190) ------------------------------------------------

/** When a reminder card for an event ending at [endMs] hides itself (#190). */
export function reminderHideAt(endMs: number): Timestamp {
  return Timestamp.fromMillis(endMs + REMINDER_HIDE_AFTER_MS);
}

/**
 * Keeps moved events' reminder cards hiding a day after their new end
 * (#190): [endsById] is each moved event's end. Only cards still waiting
 * to hide (hideAt set) change; one hidden, shown again by an admin, or
 * kept by a team with Hide past event reminders off stays as it is. A
 * card moved later than this would still be put right when it falls due
 * (hideEndedReminders), but one moved earlier needs this. Returns how many
 * cards changed.
 */
export async function refreshReminderHideTimes(endsById: Map<string, number>): Promise<number> {
  let changed = 0;
  for (const part of chunk([...endsById.keys()], 30)) {
    const snap = await db().collection(Collections.messages).where('eventId', 'in', part).get();
    const batch = db().batch();
    let writes = 0;
    for (const d of snap.docs) {
      const hideAt = d.get('hideAt');
      const endMs = endsById.get(String(d.get('eventId')));
      if (d.get('reminder') !== true || !(hideAt instanceof Timestamp) || !endMs) continue;
      const at = reminderHideAt(endMs);
      if (hideAt.isEqual(at)) continue;
      batch.update(d.ref, { hideAt: at });
      writes++;
    }
    if (writes) await batch.commit();
    changed += writes;
  }
  return changed;
}

/**
 * Hides the reminder cards whose time has come (#190), up to [limit] a
 * run, on the 5-minute tick: each a day after its event ends. Each event
 * and team is read once. A team with Hide past event reminders off keeps
 * its reminders (hideAt null, so turning it on hides them); an event that
 * moved later puts its card's time off; a deleted event's card hides; a
 * deleted card, or a deleted team's, is left alone. Then each team's quotes, pins and
 * preview follow (afterHiddenChange). A quiet tick costs one empty query.
 * Returns how many it hid.
 */
export async function hideEndedReminders(nowMs = Date.now(), limit = 200): Promise<number> {
  const due = await db()
    .collection(Collections.messages)
    .where('hideAt', '<=', Timestamp.fromMillis(nowMs))
    .orderBy('hideAt')
    .limit(limit)
    .get();
  if (due.empty) return 0;
  const ids = (field: string) => [
    ...new Set(due.docs.map((d) => d.get(field)).filter((id): id is string => typeof id === 'string' && id.length > 0)),
  ];
  const read = async (collection: string, docIds: string[]) =>
    new Map(
      (docIds.length ? await db().getAll(...docIds.map((id) => db().collection(collection).doc(id))) : []).map((d) => [
        d.id,
        d,
      ]),
    );
  const events = await read(Collections.events, ids('eventId'));
  const groups = await read(Collections.groups, ids('groupId'));
  const batch = db().batch();
  const hidden = new Map<string, HiddenChange[]>();
  for (const d of due.docs) {
    const groupId = String(d.get('groupId') ?? '');
    const group = groups.get(groupId);
    // A deleted card, or a deleted team's, is left alone.
    if (!group?.exists || d.get('deletedAt')) {
      batch.update(d.ref, { hideAt: FieldValue.delete() });
      continue;
    }
    if (!hidesPastReminders(group.data())) {
      batch.update(d.ref, { hideAt: null });
      continue;
    }
    const event = events.get(String(d.get('eventId') ?? ''));
    const endMs = event?.exists ? msOf(event.get('endAt')) : 0;
    if (endMs && endMs + REMINDER_HIDE_AFTER_MS > nowMs) {
      batch.update(d.ref, { hideAt: reminderHideAt(endMs) });
      continue;
    }
    batch.update(d.ref, hiddenFields(null));
    const data: Record<string, unknown> = { ...d.data(), hidden: true };
    delete data.hideAt;
    hidden.set(groupId, [...(hidden.get(groupId) ?? []), { id: d.id, createdAt: d.get('createdAt'), data }]);
  }
  await batch.commit();
  let count = 0;
  for (const [groupId, changes] of hidden) {
    await afterHiddenChange(groupId, changes, true);
    count += changes.length;
  }
  return count;
}

// ---- One notification for events added together (#224) --------------------

/**
 * How long after the last of them the notification waits for another, when
 * whoever is adding them never says they're done: the app closed, the
 * phone died, a call came. The tick then sends it on its next run, so
 * families hear within 15 minutes of the last event saved.
 */
export const NOTICE_HOLD_MS = 10 * MINUTE_MS;

/** An event made longer ago than this is no news, whatever its run says. */
const NOTICE_STALE_MS = 24 * HOUR_MS;

/**
 * How long a run's record is kept after its last event, well past
 * [NOTICE_STALE_MS], so an event it has told of is never told of again.
 */
const NOTICE_KEPT_MS = 7 * 24 * HOUR_MS;

/**
 * The run of events [d] was added in with "Save and add another" (#224),
 * or null for one added by itself: `addedWith` is the first event's ID,
 * the same on each of them, and `moreComing` stays true until whoever is
 * adding them is done.
 */
export function runOf(d: DocumentData | undefined): { id: string; more: boolean } | null {
  return typeof d?.addedWith === 'string' && d.addedWith ? { id: d.addedWith, more: d.moreComing === true } : null;
}

/** A run's record. Named for its creator too, so nobody can hold or send another person's. */
function heldNoticeRef(uid: string, run: string): FirebaseFirestore.DocumentReference {
  return db().collection(Collections.heldNotices).doc(`${uid}_${run}`);
}

/**
 * Whether the team is told of new event [d], made at [madeMs]: not with
 * Notify team unchecked, not once it's canceled, and not when it had
 * already started, which put it straight under Past (#17).
 */
function tellsOfNew(d: DocumentData, madeMs: number): boolean {
  const view = eventView(d);
  return d.notifyTeam !== false && !view.canceled && !startedBefore(view, madeMs);
}

/**
 * Holds the notification of a run's event [eventId] until the run is done
 * or goes quiet (#224). Does nothing when the run's notification has gone
 * out with it already: triggers can run out of order, so the last event's
 * may have come first.
 */
async function holdNotice(eventId: string, groupId: string, uid: string, run: string, nowMs: number): Promise<void> {
  const ref = heldNoticeRef(uid, run);
  await db().runTransaction(async (tx) => {
    const held = await tx.get(ref);
    if ((held.get('told') as string[] | undefined)?.includes(eventId)) return;
    tx.set(
      ref,
      {
        groupId,
        uid,
        run,
        sendAt: Timestamp.fromMillis(nowMs + NOTICE_HOLD_MS),
        expiresAt: Timestamp.fromMillis(nowMs + NOTICE_KEPT_MS),
      },
      { merge: true },
    );
  });
}

/**
 * Tells the team of every event in [uid]'s run [run] it hasn't been told
 * of, in one notification (#224): when the run is done, and from the tick
 * when it went quiet. The events are read fresh, so one deleted, canceled
 * or changed since is told of as it is now, or not at all. Which events
 * go is settled in a transaction, so the tick and a trigger running at
 * once never tell of one twice; a run picked up again after it was told of
 * (someone came back to the form) gets one more, with only the new ones.
 * One event alone gets the notification any new event does. Returns how
 * many events it told of.
 */
export async function sendRunNotice(groupId: string, uid: string, run: string, nowMs = Date.now()): Promise<number> {
  const ref = heldNoticeRef(uid, run);
  const claimed = await db().runTransaction(async (tx) => {
    const held = await tx.get(ref);
    const made = await tx.get(
      db().collection(Collections.events).where('addedWith', '==', run).where('createdBy', '==', uid),
    );
    const told = (held.get('told') as string[] | undefined) ?? [];
    const fresh = made.docs.filter((d) => {
      const madeMs = msOf(d.get('createdAt'));
      return (
        d.get('groupId') === groupId && !told.includes(d.id) && nowMs - madeMs < NOTICE_STALE_MS && tellsOfNew(d.data(), madeMs)
      );
    });
    if (!fresh.length) {
      if (held.get('sendAt')) tx.update(ref, { sendAt: null });
      return null;
    }
    const sends = Number(held.get('sends') ?? 0) + 1;
    tx.set(ref, {
      groupId,
      uid,
      run,
      told: [...told, ...fresh.map((d) => d.id)],
      sends,
      sendAt: null,
      expiresAt: Timestamp.fromMillis(nowMs + NOTICE_KEPT_MS),
    });
    return { sends, events: fresh.map((d) => ({ id: d.id, view: eventView(d.data()) })) };
  });
  if (!claimed) return 0;
  const events = claimed.events.sort((a, b) => a.view.startMs - b.view.startMs);
  const [first] = events;
  const several = events.length > 1;
  await trySend(async () => ({
    kind: 'eventCreated',
    groupId,
    recipients: { members: true },
    actor: { uid, name: (await authorSnapshot(groupId, uid)).authorName },
    // The first event, as a series' is, so opening or answering it clears
    // the bell (#222); a tap shows them all.
    target: { type: 'event', id: first.id },
    route: several ? scheduleRoute(groupId) : eventRoute(groupId, first.id),
    params: { title: first.view.title },
    body: several ? eventsCreatedBody(events.map((e) => e.view)) : eventCreatedBody(first.view),
    waiting: answersWaitingFor,
    dedupeKey: several ? `${uid}_${run}_created_${claimed.sends}` : `${first.id}_created`,
  }));
  return events.length;
}

/**
 * Sends the notifications of runs that went quiet (#224), for the `tick`
 * job: whoever was adding the events closed the app or left the form open.
 * One that fails is tried again on the next tick, and doesn't hold up the
 * rest. A quiet tick costs one empty query. Returns how many events the
 * teams were told of.
 */
export async function sendQuietRunNotices(nowMs = Date.now(), limit = 100): Promise<number> {
  const due = await db()
    .collection(Collections.heldNotices)
    .where('sendAt', '<=', Timestamp.fromMillis(nowMs))
    .orderBy('sendAt')
    .limit(limit)
    .get();
  let told = 0;
  for (const d of due.docs) {
    try {
      told += await sendRunNotice(String(d.get('groupId')), String(d.get('uid')), String(d.get('run')), nowMs);
    } catch (e) {
      logger.error('held_notice_failed', { id: d.id, error: String(e) });
    }
  }
  return told;
}

/**
 * Whether the team has yet to hear that event [eventId] exists (#224): its
 * run's notification is still held. A change or a cancel meanwhile tells
 * nobody, since that notification will say how the event is by then.
 */
async function awaitsNotice(eventId: string, d: DocumentData): Promise<boolean> {
  const run = runOf(d);
  if (!run || d.notifyTeam === false) return false;
  const held = await heldNoticeRef(String(d.createdBy ?? ''), run.id).get();
  return held.get('sendAt') instanceof Timestamp && !((held.get('told') as string[] | undefined) ?? []).includes(eventId);
}

// ---- The events trigger ---------------------------------------------------

/** Fields whose change alone needs no follow-up: Functions write them. */
// `restoring`: a restore taking its mark off (#162).
const QUIET_FIELDS = new Set(['rsvpCounts', 'staffCounts', 'nextReminderAt', 'messageId', 'updatedAt', 'restoring']);

function sameValue(a: unknown, b: unknown): boolean {
  if (a instanceof Timestamp || b instanceof Timestamp) {
    return a instanceof Timestamp && b instanceof Timestamp && a.isEqual(b);
  }
  return JSON.stringify(a ?? null) === JSON.stringify(b ?? null);
}

/** The fields that differ between two versions of a document. */
export function changedFields(before: DocumentData, after: DocumentData): string[] {
  const keys = new Set([...Object.keys(before), ...Object.keys(after)]);
  return [...keys].filter((k) => !sameValue(before[k], after[k]));
}

/**
 * Whether an events write needs the trigger (ARCH §6.4 trigger map): not
 * when only counts, the reminder time, the card, or updatedAt changed, and
 * not for series events, which saveEventSeries follows up itself.
 * Deletes always do (their RSVPs, assignments and plan go).
 */
export function eventNeedsFollowUp(before: DocumentData | undefined, after: DocumentData | undefined): boolean {
  if (!after) return before !== undefined;
  if (after.seriesId) return false;
  if (!before) return true;
  return changedFields(before, after).some((k) => !QUIET_FIELDS.has(k));
}

/** Deletes an event's RSVPs and their notes (#198) (the event was deleted). Returns how many answers went. */
export async function deleteEventRsvps(eventIds: string[]): Promise<number> {
  let total = 0;
  for (const part of chunk(eventIds, 30)) {
    total += await forEachPage(db().collection(Collections.rsvps).where('eventId', 'in', part), (b, d) =>
      b.delete(d.ref),
    );
    await forEachPage(db().collection(Collections.rsvpNotes).where('eventId', 'in', part), (b, d) => b.delete(d.ref));
  }
  return total;
}

/** How many RSVPs [eventIds] have, for saveEventSeries' confirmation. */
export async function countEventRsvps(eventIds: string[]): Promise<number> {
  let total = 0;
  for (const part of chunk(eventIds, 30)) {
    const snap = await db().collection(Collections.rsvps).where('eventId', 'in', part).count().get();
    total += snap.data().count;
  }
  return total;
}

/** Keeps rsvps.eventStartAt and rsvpNotes.eventStartAt (#198) (cache ← events) in step with moved events. */
export async function refreshRsvpStartTimes(startAtById: Map<string, Timestamp>): Promise<void> {
  for (const part of chunk([...startAtById.keys()], 30)) {
    for (const collection of [Collections.rsvps, Collections.rsvpNotes]) {
      const snap = await db().collection(collection).where('eventId', 'in', part).get();
      const stale = snap.docs.filter((d) => !sameValue(d.get('eventStartAt'), startAtById.get(String(d.get('eventId')))));
      for (const docs of chunk(stale, 400)) {
        const batch = db().batch();
        docs.forEach((d) => batch.update(d.ref, { eventStartAt: startAtById.get(String(d.get('eventId'))) }));
        await batch.commit();
      }
    }
  }
}

/**
 * Whether [e] had started by [nowMs]: a timed event whose start has
 * passed, or an all-day one on a day before today in its zone (#17).
 */
export function startedBefore(e: EventView, nowMs: number): boolean {
  if (!e.allDay) return e.startMs < nowMs;
  const first = e.startDate ?? dateInZone(e.startMs, e.timeZone);
  return first < dateInZone(nowMs, e.timeZone);
}

/**
 * events written → the follow-up for one-off events (ARCH §6.4): on
 * create, the chat card only when postToChat is true (the app's Post to
 * chat, off unless checked: owner's request 2026-11-10) and eventCreated
 * unless notifyTeam is false or the event had already started (#17); on
 * a time or place change or a cancel,
 * eventChanged to everyone but Not going; on any change, nextReminderAt;
 * on delete, the RSVPs, the assignments (SCHED-15) and the coaches' plan
 * (SCHED-17). The card stays when an event is deleted; the app shows it as
 * deleted. A cancel says how it
 * wants to be done (#171, [cancelOptionsOf]): with cancelNotify false
 * nobody is told, and with cancelPost true the chat gets the event's card
 * again, from the person who canceled it; that card sends no push of its
 * own. An edit saved with Notify team unchecked ([quietChange], #179)
 * tells nobody of its new date, time or place either, and any other tells
 * everyone but whoever made it ([editorOf], #222). Events added one after
 * another with "Save and add another" (#224, [runOf]) share one
 * eventCreated, sent when the last is in ([sendRunNotice]).
 */
export async function followUpEventWrite(
  eventId: string,
  before: DocumentData | undefined,
  after: DocumentData | undefined,
  nowMs = Date.now(),
): Promise<void> {
  if (!eventNeedsFollowUp(before, after)) return;
  if (!after) {
    await deleteEventRsvps([eventId]);
    await deleteEventAssignments([eventId]);
    await deleteEventPlans([eventId]);
    return;
  }
  const groupId = String(after.groupId);
  const view = eventView(after);
  const updates: Record<string, unknown> = {};
  // A restore (#162) puts back what was: nobody is told, and the card is
  // in the backup's chat already. Its reminder time is still worked out.
  const restored = restoreWrite(before, after);
  if (!before && !restored) {
    const author = String(after.createdBy ?? '');
    // Opt-in: a missing postToChat posts nothing, as an unchecked box.
    if (after.postToChat === true && !after.messageId && author) {
      await postEventCard({ messageId: eventId, groupId, authorId: author, text: eventCardText(view), eventId, seriesId: null });
      updates.messageId = eventId;
    }
    // An event made after it started went straight under Past: telling
    // the whole team about it is noise (#17, 2026-11-16: after 6 PM the
    // app's new event opened on today, already over, with Notify team on).
    // The server decides, so every app version agrees.
    const run = runOf(after);
    if (run) {
      // One of several added together (#224): the team hears once, when
      // the last is in.
      if (!run.more) await sendRunNotice(groupId, author, run.id, nowMs);
      else if (tellsOfNew(after, nowMs)) await holdNotice(eventId, groupId, author, run.id, nowMs);
    } else if (tellsOfNew(after, nowMs)) {
      await trySend(async () => ({
        kind: 'eventCreated',
        groupId,
        recipients: { members: true },
        actor: { uid: author, name: (await authorSnapshot(groupId, author)).authorName },
        target: { type: 'event', id: eventId },
        route: eventRoute(groupId, eventId),
        params: { title: view.title },
        body: eventCreatedBody(view),
        waiting: answersWaitingFor,
        dedupeKey: `${eventId}_created`,
      }));
    }
  } else if (before) {
    const was = eventView(before);
    if (was.startMs !== view.startMs && after.startAt instanceof Timestamp) {
      await refreshRsvpStartTimes(new Map([[eventId, after.startAt]]));
    }
    // Its reminder cards hide a day after its new end (#190).
    if (was.endMs !== view.endMs && view.endMs) await refreshReminderHideTimes(new Map([[eventId, view.endMs]]));
    const line = restored ? null : eventChangedBody(was, view);
    const canceling = !restored && view.canceled && !was.canceled;
    const canceledBy = canceling && typeof after.canceledBy === 'string' && after.canceledBy ? after.canceledBy : null;
    const how = cancelOptionsOf(after);
    if (canceledBy && how.postToChat) {
      await postEventCard({
        messageId: cancelCardId(eventId),
        groupId,
        authorId: canceledBy,
        text: eventCanceledBody(view),
        eventId,
        seriesId: null,
        canceledCount: 1,
      });
    }
    // A cancel is quiet when the person canceling it said so (#171), and
    // a change of date, time or place when the person editing it
    // unchecked Notify team (#179).
    const quiet = canceling ? !how.notify : quietChange(after);
    // Whoever made the change knows of it (#222). Left out rather than
    // named as the actor, which would also keep a new time or place from
    // anyone who blocked them.
    const editor = canceling ? null : editorOf(after);
    if (line && !quiet && !(await awaitsNotice(eventId, after))) {
      await notifyEventAudience({
        kind: 'eventChanged',
        groupId,
        eventId,
        event: view,
        mode: 'change',
        line: (names) => withPlayers(names, line),
        actor: canceledBy ? { uid: canceledBy, name: '' } : null,
        ...(editor ? { exclude: [editor] } : {}),
        dedupeKey: `${eventId}_changed_${msOf(after.updatedAt) || nowMs}`,
      });
    }
    // The app says a run is done on its last event, when the form is closed
    // rather than saved (#224).
    const run = runOf(after);
    if (!restored && run && !run.more && runOf(before)?.more) {
      await sendRunNotice(groupId, String(after.createdBy ?? ''), run.id, nowMs);
    }
  }
  const ref = db().collection(Collections.events).doc(eventId);
  if (Object.keys(updates).length) {
    await ref.update(updates).catch((e) => logger.warn('event_follow_up_update_failed', { eventId, error: String(e) }));
  }
  // A reminder this write made that was already due isn't sent (#180):
  // the write's time is its updatedAt (a restore's is now, since it puts
  // back an old one), and only reminders the event had before keep the
  // grace.
  const write: ReminderWrite = {
    atMs: (!restored && msOf(after.updatedAt)) || nowMs,
    had: before && !restored ? eventView(before) : null,
  };
  await settleNextReminder(ref, null, nowMs, REMINDER_GRACE_MS, write).catch((e) =>
    logger.warn('event_follow_up_update_failed', { eventId, error: String(e) }),
  );
}

/**
 * Writes an event's nextReminderAt from a fresh read, in a transaction, so
 * a trigger that runs late or a tick racing an edit never stores a time
 * worked out from old data. [handled] is the version the tick just sent a
 * reminder for: when the start, reminders, or cancel have changed since,
 * the edit's own write already set the time, and this leaves it alone.
 * [write] is the trigger's write, whose own past-due reminders are
 * skipped (#180, [nextReminderAtMs]).
 */
export async function settleNextReminder(
  ref: FirebaseFirestore.DocumentReference,
  handled: EventView | null,
  nowMs: number,
  graceMs: number,
  write?: ReminderWrite,
): Promise<void> {
  await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return;
    const data = snap.data()!;
    const view = eventView(data);
    if (handled && !sameReminderInputs(handled, view)) return;
    const next = nextReminderAtMs(view, nowMs, graceMs, write);
    if (msOf(data.nextReminderAt) === (next ?? 0)) return;
    tx.update(ref, { nextReminderAt: next === null ? null : Timestamp.fromMillis(next) });
  });
}

function sameReminderInputs(a: EventView, b: EventView): boolean {
  return a.startMs === b.startMs && a.canceled === b.canceled && JSON.stringify(a.reminderOffsets) === JSON.stringify(b.reminderOffsets);
}

/**
 * How long after a reminder falls due the tick keeps trying it when it
 * fails, before it takes the event out of the queue (#150): long enough to
 * ride out a passing outage. The event's next edit works its reminder time
 * out again.
 */
export const REMINDER_GIVE_UP_MS = 60 * MINUTE_MS;

/**
 * Sends the reminders that are due (SCHED-8), for the `tick` job. Reads
 * only due events through the nextReminderAt index (ARCH §10.2 rule 11),
 * a page at a time, then moves each one's nextReminderAt on to its next
 * reminder, so it leaves the query. One event that fails never holds up
 * the rest (#150): the run carries on past it, the next tick tries it
 * again, and after [REMINDER_GIVE_UP_MS] it leaves the queue. Returns how
 * many reminders went out.
 */
export async function sendDueReminders(now = Timestamp.now(), pageSize = 100): Promise<number> {
  const nowMs = now.toMillis();
  let sent = 0;
  let last: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  for (;;) {
    let query = db().collection(Collections.events).where('nextReminderAt', '<=', now).orderBy('nextReminderAt').limit(pageSize);
    // After the last one read: one still due because it failed isn't read twice.
    if (last) query = query.startAfter(last);
    const due = await query.get();
    for (const doc of due.docs) {
      try {
        const data = doc.data();
        const view = eventView(data);
        const offset = dueReminderOffset(view, nowMs);
        if (offset !== null) {
          await sendReminder({
            groupId: String(data.groupId),
            eventId: doc.id,
            data,
            mode: 'reminder',
            actor: null,
            dedupeKey: reminderDedupeKey(doc.id, offset, view.startMs),
            nowMs,
          });
          sent++;
        }
        await settleNextReminder(doc.ref, view, nowMs, 0);
      } catch (e) {
        logger.error('event_reminder_failed', { eventId: doc.id, error: String(e) });
        await dropFailingReminder(doc, nowMs);
      }
    }
    if (due.size < pageSize) return sent;
    last = due.docs[due.docs.length - 1];
  }
}

/**
 * Takes an event out of the queue when its reminder still fails
 * [REMINDER_GIVE_UP_MS] after it fell due (#150). Only as the tick read it:
 * an edit since then has worked out its own reminder time.
 */
async function dropFailingReminder(doc: FirebaseFirestore.QueryDocumentSnapshot, nowMs: number): Promise<void> {
  if (nowMs - msOf(doc.get('nextReminderAt')) < REMINDER_GIVE_UP_MS) return;
  try {
    await doc.ref.update({ nextReminderAt: null }, { lastUpdateTime: doc.updateTime });
    logger.warn('event_reminder_dropped', { eventId: doc.id });
  } catch (e) {
    logger.error('event_reminder_not_dropped', { eventId: doc.id, error: String(e) });
  }
}

/**
 * A participant's RSVPs for upcoming events go, and their notes (#198);
 * past ones stay: a deleted account (AUTH-10) or a removed player
 * (PLAYER-2). The RSVP trigger then recounts each event.
 */
export async function removeUpcomingRsvps(participantId: string): Promise<void> {
  for (const collection of [Collections.rsvps, Collections.rsvpNotes]) {
    await forEachPage(
      db()
        .collection(collection)
        .where('participantId', '==', participantId)
        .where('eventStartAt', '>=', Timestamp.now()),
      (b, d) => b.delete(d.ref),
    );
  }
}

/**
 * A member who becomes linked as a player answers on their player's row
 * from then on (PLAYER-6: the app stops offering them a Me row). Each of
 * their own answers ('member') to upcoming events on [groupId] moves to the
 * player's row when that row is empty, and is dropped when the player
 * already has an answer. Each changed event is recounted at once (the RSVP
 * trigger does it too). Returns how many answers were moved or dropped.
 */
export async function moveMemberRsvpsToPlayer(
  groupId: string,
  uid: string,
  player: { id: string; name: string },
): Promise<number> {
  const own = await db()
    .collection(Collections.rsvps)
    .where('groupId', '==', groupId)
    .where('participantId', '==', uid)
    .where('eventStartAt', '>=', Timestamp.now())
    .get();
  const events = new Set<string>();
  for (const answer of own.docs) {
    if (answer.get('participantType') !== 'member') continue;
    const eventId = String(answer.get('eventId'));
    const playerRef = db().collection(Collections.rsvps).doc(rsvpId(eventId, player.id));
    // The answer's note (#198) goes with it, unless the player has one.
    const myNoteRef = db().collection(Collections.rsvpNotes).doc(answer.id);
    const theirNoteRef = db().collection(Collections.rsvpNotes).doc(rsvpId(eventId, player.id));
    await db().runTransaction(async (tx) => {
      const [mine, theirs, myNote, theirNote] = await Promise.all([
        tx.get(answer.ref),
        tx.get(playerRef),
        tx.get(myNoteRef),
        tx.get(theirNoteRef),
      ]);
      if (!mine.exists) return;
      if (!theirs.exists) {
        tx.set(playerRef, {
          ...mine.data(),
          participantType: 'player',
          participantId: player.id,
          participantName: player.name,
          updatedAt: FieldValue.serverTimestamp(),
        });
        if (myNote.exists && !theirNote.exists) {
          tx.set(theirNoteRef, { ...myNote.data(), participantType: 'player', participantId: player.id });
        }
      }
      tx.delete(answer.ref);
      if (myNote.exists) tx.delete(myNoteRef);
    });
    events.add(eventId);
  }
  for (const eventId of events) await recountEventRsvps(eventId);
  return events.size;
}

/** Keeps rsvps.participantName (cache ← players) in step with a renamed player, on upcoming events. */
export async function renameUpcomingRsvps(participantId: string, name: string): Promise<void> {
  await forEachPage(
    db()
      .collection(Collections.rsvps)
      .where('participantId', '==', participantId)
      .where('eventStartAt', '>=', Timestamp.now()),
    (b, d) => {
      if (d.get('participantName') !== name) b.update(d.ref, { participantName: name });
    },
  );
}
