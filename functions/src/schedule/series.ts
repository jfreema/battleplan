// Repeating events (SCHED-3, SCHED-6, SCHED-7): what saveEventSeries does.
// Every action is planned first and written after, so a dry run returns the
// same counts without writing (the form's "Removes 4 practices; 9 people
// had answered").
import { FieldValue, Timestamp, type DocumentData, type DocumentSnapshot, type WriteBatch } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { audit } from '../audit/service.js';
import { chunk, trySend } from '../notify/service.js';
import { db } from '../shared/admin.js';
import { markTeamCalendarChanged } from '../calendar/service.js';
import {
  Collections,
  eventTypeValues,
  homeAwayValues,
  Limits,
  REMINDER_OFFSETS_MINUTES,
} from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { isReadOnly } from '../shared/roles.js';
import { quotaBytesOf } from '../teams/storage.js';
import { deleteEventAssignments } from './assignments.js';
import { countEventPlans, deleteEventPlans, seesPlans } from './event_plans.js';
import { hasGameFields } from './event_type.js';
import {
  addDays,
  dateInZone,
  expandDates,
  isDate,
  isTimeZone,
  knownZone,
  occurrenceOn,
  type Occurrence,
  type Recurrence,
} from './recurrence.js';
import {
  cancelCardId,
  cancelNoteOf,
  changedFields,
  countEventRsvps,
  deleteEventRsvps,
  eventCanceledBody,
  eventChangedBody,
  eventRoute,
  eventView,
  nextReminderAtMs,
  notifyEventAudience,
  postEventCard,
  refreshReminderHideTimes,
  refreshRsvpStartTimes,
  REMINDER_GRACE_MS,
  seriesCanceledBody,
  seriesChangedBody,
  seriesCreatedBody,
  seriesSummary,
  timeOrPlaceChanged,
  withPlayers,
  ZERO_COUNTS,
  type CancelOptions,
  type EventView,
} from './service.js';
import { answersWaitingFor } from './waiting.js';
import { isWebsite, websiteOf } from './website.js';
import { isHidden } from '../teams/status.js';

// ---- Input (ARCH §6.4 rule 1) ---------------------------------------------

const DateString = z.string().refine(isDate);
const TimeString = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/);
const TimeZone = z.string().min(1).max(64).refine(isTimeZone);

const Location = z
  .object({
    name: z.string().max(Limits.locationNameMax).default(''),
    address: z.string().max(Limits.locationAddressMax).default(''),
    // #145: the Google Maps place it's pinned to, by Google's place ID only.
    placeId: z
      .string()
      .regex(/^[A-Za-z0-9_-]+$/)
      .max(Limits.placeIdMax)
      .nullable()
      .optional(),
    // #163: where exactly, once there ("Field 4"); it goes with a place.
    note: z.string().max(Limits.locationNoteMax).default(''),
  })
  .refine((l) => l.name.trim() !== '' || l.address.trim() !== '' || !!l.placeId);

/** A series' event fields minus dates (ARCH §6.2 eventSeries.template). */
const TemplateShape = z.object({
  type: z.enum(eventTypeValues),
  title: z.string().max(Limits.eventTitleMax).refine((t) => t.trim().length > 0),
  description: z.string().max(Limits.eventNotesMax).default(''),
  location: Location.nullable().default(null),
  // #185: the event's web page, an http or https link as the app saves it
  // (isWebsite). Null means none. An app from before the field sends
  // nothing, and its edits leave the links as they are (withWebsite).
  website: z.string().refine(isWebsite).nullable().optional(),
  allDay: z.boolean(),
  startTime: TimeString.nullable().default(null),
  endTime: TimeString.nullable().default(null),
  timeZone: TimeZone,
  arriveMinutesBefore: z.number().int().min(0).max(Limits.arriveMinutesMax).nullable().default(null),
  opponent: z.string().max(Limits.opponentMax).nullable().default(null),
  homeAway: z.enum(homeAwayValues).nullable().default(null),
  rsvpEnabled: z.boolean().default(true),
  reminderOffsets: z
    .array(z.number().int().refine((o) => (REMINDER_OFFSETS_MINUTES as readonly number[]).includes(o)))
    .max(Limits.eventRemindersMax)
    .refine((a) => new Set(a).size === a.length)
    .default([]),
  notifyTeam: z.boolean().default(true),
  // Opt-in, as the app's Post to chat (owner's request 2026-11-10): a
  // series sent without it posts no card.
  postToChat: z.boolean().default(false),
});

const timedOk = (t: { allDay: boolean; startTime: string | null; endTime: string | null }) =>
  t.allDay || (t.startTime !== null && t.endTime !== null);

const Template = TemplateShape.refine(timedOk);
/** "This event" may also move the event to another date. */
const TemplateWithDate = TemplateShape.extend({ date: DateString.optional() }).refine(timedOk);

const RecurrenceSchema = z
  .object({
    freq: z.enum(['daily', 'weekly']),
    interval: z.number().int().min(1).max(Limits.seriesIntervalMax),
    byWeekday: z.array(z.number().int().min(1).max(7)).max(7).default([]),
    startDate: DateString,
    untilDate: DateString.nullable().default(null),
    count: z.number().int().min(1).max(Limits.seriesEventsMax).nullable().default(null),
    skipDates: z.array(DateString).max(Limits.seriesSkipDatesMax).default([]),
  })
  .refine((r) => (r.untilDate === null) !== (r.count === null))
  .refine((r) => r.freq === 'daily' || r.byWeekday.length > 0)
  .refine((r) => r.untilDate === null || r.untilDate >= r.startDate);

const Id = z.string().min(1).max(64);
const Scope = z.enum(['this', 'following']);

export const SaveSeriesInput = z.discriminatedUnion('action', [
  z.object({ action: z.literal('create'), groupId: Id, recurrence: RecurrenceSchema, template: Template, dryRun: z.boolean().default(false) }),
  z.object({
    action: z.literal('update'),
    eventId: Id,
    scope: Scope,
    template: TemplateWithDate,
    recurrence: RecurrenceSchema.optional(),
    // Notify team on the edit form (#179): false tells nobody of the new
    // dates, times or places. An app from before this sends nothing, and
    // the team is told as always.
    notify: z.boolean().default(true),
    dryRun: z.boolean().default(false),
  }),
  // A cancel says how it's done (#171): whether the team is told (as
  // always, unless it says not), whether the chat gets the card, and a
  // note. An app from before this sends none of them.
  z.object({
    action: z.literal('cancel'),
    eventId: Id,
    scope: Scope,
    notify: z.boolean().default(true),
    postToChat: z.boolean().default(false),
    note: z.string().max(Limits.eventCancelNoteMax).default(''),
    dryRun: z.boolean().default(false),
  }),
  z.object({ action: z.literal('delete'), eventId: Id, scope: Scope, dryRun: z.boolean().default(false) }),
]);
export type SaveSeriesInput = z.infer<typeof SaveSeriesInput>;
type TemplateInput = z.infer<typeof Template>;

/** What saveEventSeries returns (and a dry run would do). */
export interface SeriesResult {
  /** '' for a dry-run create, which makes no series. */
  seriesId: string;
  created: number;
  updated: number;
  removed: number;
  removedRsvps: number;
  /**
   * How many of the removed events have a coaches' plan (#216), which goes
   * with them; 0 for someone who may not know of them, such as a member
   * who made the series and isn't a coach.
   */
  removedPlans: number;
  canceled: number;
}

export interface Caller {
  uid: string;
  superAdmin: boolean;
}

// ---- Event fields from a template -----------------------------------------

/** Template fields copied onto each event as they are. */
const DIRECT_FIELDS = [
  'type',
  'title',
  'description',
  'location',
  'website',
  'arriveMinutesBefore',
  'opponent',
  'homeAway',
  'rsvpEnabled',
  'reminderOffsets',
] as const;

/** The time fields; "This event" time edits mark them all with 'startAt'. */
const TIME_FIELDS = ['allDay', 'startAt', 'endAt', 'startDate', 'endDate', 'timeZone'] as const;
const TIME_OVERRIDE = 'startAt';

/** Game fields only on games and scrimmages (#183), and no times on all-day events (SCHED-3). */
export function normalizeTemplate<T extends TemplateInput>(t: T): T {
  const game = hasGameFields(t.type);
  return {
    ...t,
    title: t.title.trim(),
    location: t.location
      ? {
          name: t.location.name.trim(),
          address: t.location.address.trim(),
          ...(t.location.placeId ? { placeId: t.location.placeId } : {}),
          // Left out when empty, as the app writes it (#163).
          ...(t.location.note.trim() ? { note: t.location.note.trim() } : {}),
        }
      : null,
    startTime: t.allDay ? null : t.startTime,
    endTime: t.allDay ? null : t.endTime,
    arriveMinutesBefore: game ? t.arriveMinutesBefore : null,
    opponent: game ? (t.opponent?.trim() ?? null) : null,
    homeAway: game ? t.homeAway : null,
    reminderOffsets: [...t.reminderOffsets].sort((a, b) => a - b),
  };
}

/**
 * [t] with its website settled (#185): the link sent, null when it was
 * cleared, or, from an app older than the field, which sends none, the
 * one [kept] until now, so that app's edits never take a link away.
 */
export function withWebsite<T extends TemplateInput>(t: T, kept: unknown): T {
  return t.website === undefined ? { ...t, website: websiteOf(kept) } : t;
}

/** The series doc's template: the input minus any date; no website is null. */
function storedTemplate(t: TemplateInput): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const k of Object.keys(TemplateShape.shape)) out[k] = (t as Record<string, unknown>)[k] ?? null;
  return out;
}

/** An event's own fields for [occ] (ARCH §6.2 events). */
function eventFields(t: TemplateInput, occ: Occurrence): Record<string, unknown> {
  return {
    type: t.type,
    title: t.title,
    description: t.description,
    location: t.location,
    website: t.website ?? null,
    arriveMinutesBefore: t.arriveMinutesBefore,
    opponent: t.opponent,
    homeAway: t.homeAway,
    rsvpEnabled: t.rsvpEnabled,
    reminderOffsets: t.reminderOffsets,
    allDay: t.allDay,
    startAt: Timestamp.fromMillis(occ.startMs),
    endAt: Timestamp.fromMillis(occ.endMs),
    startDate: occ.startDate,
    endDate: occ.endDate,
    timeZone: t.timeZone,
  };
}

/** [fields] minus the ones the event changed with "This event" (SCHED-6). */
function withoutOverrides(fields: Record<string, unknown>, overrides: string[]): Record<string, unknown> {
  const out = { ...fields };
  for (const k of overrides) {
    if (k === TIME_OVERRIDE) TIME_FIELDS.forEach((f) => delete out[f]);
    else delete out[k];
  }
  return out;
}

/**
 * With reminders computed, as the events trigger would (it skips series
 * events), with the same one-tick grace: an edit just after a reminder fell
 * due doesn't skip it. The grace is only for reminders the event [had]
 * before (null for a new one): one the write made already past, on a new
 * event or a moved one, is skipped (#180).
 */
function withReminder(data: Record<string, unknown>, nowMs: number, had: EventView | null = null): Record<string, unknown> {
  const next = nextReminderAtMs(eventView(data), nowMs, REMINDER_GRACE_MS, { atMs: nowMs, had });
  return { ...data, nextReminderAt: next === null ? null : Timestamp.fromMillis(next) };
}

/** The occurrence's date: seriesDate, or the date it starts in its zone. */
function seriesDateOf(d: DocumentData): string {
  if (typeof d.seriesDate === 'string') return d.seriesDate;
  if (d.allDay && typeof d.startDate === 'string') return d.startDate;
  return dateInZone((d.startAt as Timestamp).toMillis(), knownZone(d.timeZone));
}

/** The date an event is on now (it may have moved off its series date). */
function currentDateOf(d: DocumentData): string {
  if (d.allDay && typeof d.startDate === 'string') return d.startDate;
  return dateInZone((d.startAt as Timestamp).toMillis(), knownZone(d.timeZone));
}

function startMsOf(d: DocumentData): number {
  return d.startAt instanceof Timestamp ? d.startAt.toMillis() : 0;
}

// ---- Team checks (mirror the rules: isMember, active, Q12, STORE-4) -------

interface TeamContext {
  group: DocumentSnapshot;
  memberName: string;
  isMember: boolean;
  /** On the team and not read-only (#218), as the rules' takesPart. */
  takesPart: boolean;
  isAdmin: boolean;
  /** Whether they see the coaches' plans (#216). */
  seesPlans: boolean;
  membersCanCreate: boolean;
}

async function teamContext(groupId: string, caller: Caller): Promise<TeamContext> {
  const [group, member] = await Promise.all([
    db().collection(Collections.groups).doc(groupId).get(),
    db().collection(Collections.groupMembers).doc(groupMemberId(groupId, caller.uid)).get(),
  ]);
  if (!group.exists) throw new HttpsError('not-found', 'team-not-found');
  // Archived teams are read-only (TEAM-9); suspended ones are closed to
  // everyone on them but super admins, as the rules' eventCreatorOk and
  // eventEditorOk let super admins write single events there (§3).
  if (group.get('archivedAt')) throw new HttpsError('failed-precondition', 'team-archived');
  if (group.get('suspendedAt') && !caller.superAdmin) throw new HttpsError('failed-precondition', 'team-suspended');
  // Archived by a super admin (#203): gone for its people, open to super admins.
  if (isHidden(group.data()) && !caller.superAdmin) throw new HttpsError('permission-denied', 'team-hidden');
  if (!member.exists && !caller.superAdmin) throw new HttpsError('permission-denied', 'Members only.');
  const role = member.exists ? String(member.get('role')) : null;
  return {
    group,
    memberName: member.exists ? String(member.get('displayName') ?? '') : '',
    isMember: member.exists,
    takesPart: member.exists && !isReadOnly(member.data()),
    isAdmin: caller.superAdmin || role === 'owner' || role === 'admin',
    seesPlans: caller.superAdmin || seesPlans(member.data()),
    membersCanCreate: group.get('settings.membersCanCreateEvents') === true,
  };
}

/** STORE-4: a full team can't schedule new events (the rules' hasRoom). */
function requireRoom(group: DocumentSnapshot): void {
  const bytes = Number(group.get('storageBytes') ?? 0);
  if (!(bytes < quotaBytesOf(group.data()))) throw new HttpsError('failed-precondition', 'storage-full');
}

/** Writes in batches of at most 400. */
async function commitAll(writes: ((b: WriteBatch) => void)[]): Promise<void> {
  for (const part of chunk(writes, 400)) {
    const batch = db().batch();
    part.forEach((w) => w(batch));
    await batch.commit();
  }
}

function autoId(): string {
  return db().collection(Collections.events).doc().id;
}

const events = () => db().collection(Collections.events);

// ---- The actions ----------------------------------------------------------

/** Runs one saveEventSeries call (ARCH §6.4). */
export async function saveSeries(input: SaveSeriesInput, caller: Caller, nowMs = Date.now()): Promise<SeriesResult> {
  if (input.action === 'create') {
    const created = await createSeries(input, caller, nowMs);
    // Calendar links (SCHED-11): once for the whole series.
    if (!input.dryRun) await markTeamCalendarChanged(input.groupId);
    return created;
  }
  const target = await events().doc(input.eventId).get();
  if (!target.exists) throw new HttpsError('not-found', 'event-not-found');
  const seriesId = target.get('seriesId') as string | null | undefined;
  if (!seriesId) throw new HttpsError('failed-precondition', 'not-in-series');
  const series = await db().collection(Collections.eventSeries).doc(seriesId).get();
  if (!series.exists) throw new HttpsError('not-found', 'series-not-found');
  const ctx = await teamContext(String(target.get('groupId')), caller);
  const isCreator = series.get('createdBy') === caller.uid && ctx.isMember;
  // SCHED-6, §3 "own only": admins, or the member who made the series, even
  // after the team stops letting members create events, but not once
  // they're read-only (#218).
  if (!ctx.isAdmin && !(isCreator && ctx.takesPart)) {
    throw new HttpsError('permission-denied', 'Only team admins can change this series.');
  }
  const run = { target, series, ctx, caller, nowMs };
  const result =
    input.action === 'update'
      ? input.scope === 'this'
        ? // An older app's edit keeps the event's own link, or the series' (#185).
          await updateThis(run, normalizeTemplate(withWebsite(input.template, target.get('website'))), input.dryRun, input.notify)
        : await updateFollowing(
            run,
            normalizeTemplate(withWebsite(input.template, series.get('template.website'))),
            input.recurrence,
            input.dryRun,
            input.notify,
          )
      : input.action === 'cancel'
        ? await cancelEvents(run, input.scope, input.dryRun, {
            notify: input.notify,
            postToChat: input.postToChat,
            note: cancelNoteOf(input.note),
          })
        : await deleteEvents(run, input.scope, input.dryRun);
  // Admins canceling or deleting someone else's events go in the audit log (ADMIN-6).
  if (!input.dryRun && !isCreator && (input.action === 'cancel' || input.action === 'delete')) {
    await audit({
      actorId: caller.uid,
      action: input.action === 'cancel' ? 'cancelEventSeries' : 'deleteEventSeries',
      groupId: String(target.get('groupId')),
      targetType: 'event',
      targetId: target.id,
      before: { seriesId, scope: input.scope, createdBy: series.get('createdBy') ?? null },
      after: { canceled: result.canceled, removed: result.removed },
    });
  }
  if (!input.dryRun) await markTeamCalendarChanged(String(target.get('groupId')));
  return result;
}

interface Run {
  target: DocumentSnapshot;
  series: DocumentSnapshot;
  ctx: TeamContext;
  caller: Caller;
  nowMs: number;
}

const emptyResult = (seriesId: string): SeriesResult => ({
  seriesId,
  created: 0,
  updated: 0,
  removed: 0,
  removedRsvps: 0,
  removedPlans: 0,
  canceled: 0,
});

/** A new event doc of [seriesId] on [date]. */
function newSeriesEvent(
  groupId: string,
  t: TemplateInput,
  occ: Occurrence,
  extra: { seriesId: string; createdBy: string; messageId: string | null },
  nowMs: number,
): Record<string, unknown> {
  const now = Timestamp.fromMillis(nowMs);
  return withReminder(
    {
      groupId,
      ...eventFields(t, occ),
      notifyTeam: t.notifyTeam,
      postToChat: t.postToChat,
      rsvpDeadline: null,
      seriesId: extra.seriesId,
      seriesDate: occ.date,
      seriesOverrides: [],
      rsvpCounts: ZERO_COUNTS,
      staffCounts: ZERO_COUNTS,
      messageId: extra.messageId,
      canceledAt: null,
      canceledBy: null,
      createdBy: extra.createdBy,
      createdAt: now,
      updatedAt: now,
    },
    nowMs,
  );
}

/**
 * Creates a series and its events (SCHED-3), with one eventCreated for the
 * whole series, and one chat card when postToChat is checked.
 */
async function createSeries(
  input: Extract<SaveSeriesInput, { action: 'create' }>,
  caller: Caller,
  nowMs: number,
): Promise<SeriesResult> {
  const ctx = await teamContext(input.groupId, caller);
  if (!ctx.isAdmin && !(ctx.takesPart && ctx.membersCanCreate)) {
    throw new HttpsError('permission-denied', 'Only team admins can create events.');
  }
  requireRoom(ctx.group);
  const template = normalizeTemplate(input.template);
  const recurrence = input.recurrence as Recurrence;
  const dates = expandDates(recurrence);
  if (!dates.length) throw new HttpsError('invalid-argument', 'no-dates');
  if (input.dryRun) return { ...emptyResult(''), created: dates.length };

  const seriesRef = db().collection(Collections.eventSeries).doc();
  const seriesId = seriesRef.id;
  const now = Timestamp.fromMillis(nowMs);
  const messageId = template.postToChat ? seriesId : null;
  const created = dates.map((date) => ({
    ref: events().doc(),
    data: newSeriesEvent(
      input.groupId,
      template,
      occurrenceOn(date, template),
      { seriesId, createdBy: caller.uid, messageId },
      nowMs,
    ),
  }));
  await seriesRef.set({
    groupId: input.groupId,
    timeZone: template.timeZone,
    recurrence,
    template: storedTemplate(template),
    createdBy: caller.uid,
    createdAt: now,
    updatedAt: now,
  });
  await commitAll(created.map((e) => (b) => b.set(e.ref, e.data)));

  // The card and notification open the first event still ahead.
  const first = created.find((e) => startMsOf(e.data) >= nowMs) ?? created[0];
  const summary = seriesSummary(recurrence, template, dates);
  if (messageId) {
    await postEventCard({
      messageId,
      groupId: input.groupId,
      authorId: caller.uid,
      text: `${template.title} · ${summary}`,
      eventId: first.ref.id,
      seriesId,
    });
  }
  if (template.notifyTeam) {
    await trySend({
      kind: 'eventCreated',
      groupId: input.groupId,
      recipients: { members: true },
      actor: { uid: caller.uid, name: ctx.memberName },
      target: { type: 'event', id: first.ref.id },
      route: eventRoute(input.groupId, first.ref.id),
      params: { title: template.title },
      body: seriesCreatedBody(template.title, summary),
      waiting: answersWaitingFor,
      dedupeKey: `${seriesId}_created`,
    });
  }
  return { ...emptyResult(seriesId), created: created.length };
}

/**
 * "This event" (SCHED-6): changes only that event, which stays in the
 * series; the fields it changed go in seriesOverrides so later series
 * edits leave them alone. With [notify] false (Notify team unchecked,
 * #179), a new date, time or place tells nobody.
 */
async function updateThis(
  run: Run,
  template: z.infer<typeof TemplateWithDate>,
  dryRun: boolean,
  notify = true,
): Promise<SeriesResult> {
  const { target, nowMs } = run;
  const cur = target.data()!;
  const seriesId = String(cur.seriesId);
  const date = template.date ?? currentDateOf(cur);
  const fields = eventFields(template, occurrenceOn(date, template));
  const overrides = new Set<string>((cur.seriesOverrides as string[] | undefined) ?? []);
  for (const k of DIRECT_FIELDS) if (changedFields({ v: cur[k] ?? null }, { v: fields[k] }).length) overrides.add(k);
  const timeChanged = TIME_FIELDS.some((k) => changedFields({ v: cur[k] ?? null }, { v: fields[k] }).length > 0);
  if (timeChanged) overrides.add(TIME_OVERRIDE);
  const result = { ...emptyResult(seriesId), updated: 1 };
  if (dryRun) return result;

  const updates = withReminder(
    { ...cur, ...fields, seriesOverrides: [...overrides].sort(), updatedAt: Timestamp.fromMillis(nowMs) },
    nowMs,
    eventView(cur),
  );
  const changes: Record<string, unknown> = { ...fields, seriesOverrides: updates.seriesOverrides, updatedAt: updates.updatedAt, nextReminderAt: updates.nextReminderAt };
  await target.ref.update(changes);
  if (timeChanged) await refreshRsvpStartTimes(new Map([[target.id, fields.startAt as Timestamp]]));
  const before = eventView(cur);
  const after = eventView(updates);
  // Its reminder cards hide a day after its new end (#190).
  if (timeChanged && after.endMs) await refreshReminderHideTimes(new Map([[target.id, after.endMs]]));
  const line = eventChangedBody(before, after);
  if (line && notify) {
    await notifyEventAudience({
      kind: 'eventChanged',
      groupId: String(cur.groupId),
      eventId: target.id,
      event: after,
      mode: 'change',
      line: (names) => withPlayers(names, line),
      actor: { uid: run.caller.uid, name: run.ctx.memberName },
      dedupeKey: `${target.id}_changed_${autoId()}`,
    });
  }
  return result;
}

/**
 * How many of [removed] have a coaches' plan (#216), for the confirmation:
 * told only to whoever sees plans, since nobody else is to know of them.
 */
async function plansToTell(run: Run, removed: DocumentSnapshot[]): Promise<number> {
  return run.ctx.seesPlans ? countEventPlans(removed.map((e) => e.id)) : 0;
}

/** All of a series' events, in order (index seriesId + startAt). */
async function seriesEvents(seriesId: string): Promise<FirebaseFirestore.QueryDocumentSnapshot[]> {
  const snap = await events().where('seriesId', '==', seriesId).orderBy('startAt').get();
  return snap.docs;
}

/**
 * The rule a "This and following" edit from [from] writes. A series that
 * ends after N events counts all of them, before and after the edit: the
 * app sends the total it loaded, so the new part keeps what's left, N
 * minus the dates the old rule made before [from] (at least 1). The app's
 * preview works it out the same way. A rule that ends on a date is taken
 * as sent; with no rule sent, the old one carries on from [from].
 */
export function followingRule(old: Recurrence, input: Recurrence | undefined, from: string): Recurrence {
  const rule = { ...(input ?? old), startDate: from };
  if (rule.count === null) return rule;
  const before = expandDates(old).filter((d) => d < from).length;
  return { ...rule, count: Math.max(1, rule.count - before) };
}

/**
 * "This and following" (SCHED-6): the old series ends the day before this
 * event, and a new one starts on its date with the new rule and template.
 * Upcoming events on dates the new rule still produces keep their docs,
 * RSVPs, assignments, and plans (fields updated, except their own
 * overrides); the others go with theirs; new dates get new events.
 * Past events are never touched.
 * When nothing of the series comes before this event, the series itself
 * is updated instead of split. With [notify] false (Notify team unchecked,
 * #179), the team isn't told of the change.
 */
async function updateFollowing(
  run: Run,
  template: TemplateInput,
  input: Recurrence | undefined,
  dryRun: boolean,
  notify = true,
): Promise<SeriesResult> {
  const { target, series, ctx, caller, nowMs } = run;
  const groupId = String(target.get('groupId'));
  const oldId = series.id;
  const from = seriesDateOf(target.data()!);
  const old = series.get('recurrence') as Recurrence;
  const all = await seriesEvents(oldId);
  const affected = all.filter((e) => seriesDateOf(e.data()) >= from && startMsOf(e.data()) >= nowMs);
  const recurrence = followingRule(old, input, from);
  const dates = expandDates(recurrence);
  if (!dates.length) throw new HttpsError('invalid-argument', 'no-dates');
  const split = all.some((e) => seriesDateOf(e.data()) < from);
  const newId = split ? db().collection(Collections.eventSeries).doc().id : oldId;

  const byDate = new Map(affected.map((e) => [seriesDateOf(e.data()), e]));
  // A date that already has an event of the series, even a past one (an
  // edit from today's practice after it started), gets no second one.
  const taken = new Set(all.map((e) => seriesDateOf(e.data())));
  const keep = new Set(dates);
  const updates: { doc: FirebaseFirestore.QueryDocumentSnapshot; data: Record<string, unknown> }[] = [];
  const creates: Record<string, unknown>[] = [];
  const messageId = (target.get('messageId') as string | null | undefined) ?? null;
  let changed = false;
  const now = Timestamp.fromMillis(nowMs);
  for (const date of dates) {
    const occ = occurrenceOn(date, template);
    const existing = byDate.get(date);
    if (existing) {
      const cur = existing.data();
      const fields = withoutOverrides(eventFields(template, occ), (cur.seriesOverrides as string[] | undefined) ?? []);
      const next = withReminder(
        { ...cur, ...fields, notifyTeam: template.notifyTeam, postToChat: template.postToChat, seriesId: newId, updatedAt: now },
        nowMs,
        eventView(cur),
      );
      if (timeOrPlaceChanged(eventView(cur), eventView(next))) changed = true;
      updates.push({ doc: existing, data: next });
    } else if (!taken.has(date) && occ.startMs >= nowMs) {
      creates.push(
        newSeriesEvent(
          groupId,
          template,
          occ,
          { seriesId: newId, createdBy: String(series.get('createdBy') ?? caller.uid), messageId },
          nowMs,
        ),
      );
    }
  }
  const removed = affected.filter((e) => !keep.has(seriesDateOf(e.data())));
  if (creates.length) requireRoom(ctx.group);
  const removedRsvps = await countEventRsvps(removed.map((e) => e.id));
  const removedPlans = await plansToTell(run, removed);
  const result: SeriesResult = {
    seriesId: newId,
    created: creates.length,
    updated: updates.length,
    removed: removed.length,
    removedRsvps,
    removedPlans,
    canceled: 0,
  };
  if (dryRun) return result;

  const seriesFields = { groupId, timeZone: template.timeZone, recurrence, template: storedTemplate(template), updatedAt: now };
  const writes: ((b: WriteBatch) => void)[] = [];
  if (split) {
    writes.push((b) =>
      b.update(series.ref, { 'recurrence.untilDate': addDays(from, -1), 'recurrence.count': null, updatedAt: now }),
    );
    writes.push((b) =>
      b.set(db().collection(Collections.eventSeries).doc(newId), {
        ...seriesFields,
        createdBy: series.get('createdBy') ?? caller.uid,
        createdAt: now,
      }),
    );
  } else {
    writes.push((b) => b.update(series.ref, seriesFields));
  }
  for (const u of updates) {
    // The counts belong to the RSVP trigger.
    const data = { ...u.data };
    delete data.rsvpCounts;
    delete data.staffCounts;
    writes.push((b) => b.update(u.doc.ref, data));
  }
  const createdRefs = creates.map((data) => ({ ref: events().doc(), data }));
  createdRefs.forEach((c) => writes.push((b) => b.set(c.ref, c.data)));
  removed.forEach((e) => writes.push((b) => b.delete(e.ref)));
  await commitAll(writes);
  await deleteEventRsvps(removed.map((e) => e.id));
  await deleteEventAssignments(removed.map((e) => e.id));
  await deleteEventPlans(removed.map((e) => e.id));
  if (split && messageId) await followSplit(messageId, oldId, newId, new Set(affected.map((e) => e.id)));
  const moved = new Map(
    updates
      .filter((u) => changedFields({ v: u.doc.get('startAt') }, { v: u.data.startAt }).length > 0)
      .map((u) => [u.doc.id, u.data.startAt as Timestamp]),
  );
  if (moved.size) await refreshRsvpStartTimes(moved);
  // Reminder cards hide a day after their event's new end (#190).
  const ended = new Map(
    updates
      .filter((u) => changedFields({ v: u.doc.get('endAt') }, { v: u.data.endAt }).length > 0)
      .map((u) => [u.doc.id, eventView({ ...u.doc.data(), ...u.data }).endMs] as const)
      .filter(([, endMs]) => endMs > 0),
  );
  if (ended.size) await refreshReminderHideTimes(ended);

  // One notification for the whole change (SCHED-6), when the dates,
  // times, or places changed, unless the edit said not to (#179).
  const upcoming = [...updates.map((u) => ({ id: u.doc.id, data: u.data })), ...createdRefs.map((c) => ({ id: c.ref.id, data: c.data }))].sort(
    (a, b) => startMsOf(a.data) - startMsOf(b.data),
  );
  if (notify && (changed || creates.length || removed.length) && upcoming.length) {
    const summary = seriesSummary(
      recurrence,
      template,
      upcoming.map((u) => String(u.data.seriesDate)).sort(),
    );
    await trySend({
      kind: 'eventChanged',
      groupId,
      recipients: { members: true },
      actor: { uid: caller.uid, name: ctx.memberName },
      target: { type: 'event', id: upcoming[0].id },
      route: eventRoute(groupId, upcoming[0].id),
      params: { title: template.title },
      body: seriesChangedBody(template.title, summary),
      waiting: answersWaitingFor,
      dedupeKey: `${newId}_changed_${autoId()}`,
    });
  }
  return result;
}

/**
 * After a split, the series card (message seriesId) follows the new series
 * when its event moved there or went, so the app's fallback to the series'
 * next event finds the events still ahead. A card on a past event stays.
 */
async function followSplit(messageId: string, oldId: string, newId: string, affectedIds: Set<string>): Promise<void> {
  const ref = db().collection(Collections.messages).doc(messageId);
  const card = await ref.get();
  if (!card.exists || card.get('seriesId') !== oldId || !affectedIds.has(String(card.get('eventId')))) return;
  await ref.update({ seriesId: newId });
}

/**
 * Cancels this event, or this and every later upcoming one (SCHED-7): they
 * stay on the schedule as Canceled, RSVPs close, and the team hears once,
 * unless the cancel says not to tell it (#171). With postToChat, the chat
 * gets one card, the first canceled event's, from the person canceling,
 * saying how many were canceled; it sends no push of its own. The note
 * goes on every canceled event, in the card, and in what the team hears.
 */
async function cancelEvents(
  run: Run,
  scope: 'this' | 'following',
  dryRun: boolean,
  how: CancelOptions & { note: string },
): Promise<SeriesResult> {
  const { target, series, ctx, caller, nowMs } = run;
  const groupId = String(target.get('groupId'));
  const from = seriesDateOf(target.data()!);
  const targets =
    scope === 'this'
      ? target.get('canceledAt')
        ? []
        : [target]
      : (await seriesEvents(series.id)).filter(
          (e) => seriesDateOf(e.data()) >= from && startMsOf(e.data()) >= nowMs && !e.get('canceledAt'),
        );
  const result = { ...emptyResult(series.id), canceled: targets.length };
  if (dryRun || !targets.length) return result;

  const now = Timestamp.fromMillis(nowMs);
  await commitAll(
    targets.map(
      (e) => (b) =>
        b.update(e.ref, {
          canceledAt: now,
          canceledBy: caller.uid,
          ...(how.note ? { cancelNote: how.note } : {}),
          nextReminderAt: null,
          updatedAt: now,
        }),
    ),
  );
  const first = eventView({ ...targets[0].data()!, canceledAt: now, cancelNote: how.note });
  if (how.postToChat) {
    await postEventCard({
      messageId: cancelCardId(targets[0].id),
      groupId,
      authorId: caller.uid,
      text: seriesCanceledBody(first, targets.length),
      eventId: targets[0].id,
      seriesId: null,
      canceledCount: targets.length,
    });
  }
  if (!how.notify) return result;
  const actor = { uid: caller.uid, name: ctx.memberName };
  if (targets.length === 1) {
    // One event: everyone but Not going, guardians named per player.
    const line = eventCanceledBody(first);
    await notifyEventAudience({
      kind: 'eventChanged',
      groupId,
      eventId: targets[0].id,
      event: first,
      mode: 'change',
      line: (names) => withPlayers(names, line),
      actor,
      dedupeKey: `${targets[0].id}_canceled`,
    });
  } else {
    await trySend({
      kind: 'eventChanged',
      groupId,
      recipients: { members: true },
      actor,
      target: { type: 'event', id: targets[0].id },
      route: eventRoute(groupId, targets[0].id),
      params: { title: first.title },
      body: seriesCanceledBody(first, targets.length),
      waiting: answersWaitingFor,
      dedupeKey: `${targets[0].id}_canceled_${targets.length}`,
    });
  }
  return result;
}

/**
 * Skips [date] in a series. A series that ends after N events (skip dates
 * don't count) also drops to N - 1, so it doesn't grow a replacement after
 * its last date; its last event gone, it ends on that date instead.
 */
async function skipDate(ref: FirebaseFirestore.DocumentReference, date: string, now: Timestamp): Promise<void> {
  await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return;
    const r = snap.get('recurrence') as Recurrence;
    const skips = r.skipDates ?? [];
    if (skips.includes(date) || skips.length >= Limits.seriesSkipDatesMax) return;
    const changes: Record<string, unknown> = { 'recurrence.skipDates': FieldValue.arrayUnion(date), updatedAt: now };
    if (typeof r.count === 'number') {
      if (r.count > 1) changes['recurrence.count'] = r.count - 1;
      else Object.assign(changes, { 'recurrence.count': null, 'recurrence.untilDate': date });
    }
    tx.update(ref, changes);
  });
}

/**
 * Deletes this event, or this and every later upcoming one, with their
 * RSVPs, assignments and plans, and no notification (SCHED-7). Deleting one event
 * skips its date in the series, so a later "this and following" edit
 * doesn't bring it back; deleting the rest ends the series the day before.
 */
async function deleteEvents(run: Run, scope: 'this' | 'following', dryRun: boolean): Promise<SeriesResult> {
  const { target, series, nowMs } = run;
  const from = seriesDateOf(target.data()!);
  const all = scope === 'this' ? [] : await seriesEvents(series.id);
  const targets =
    scope === 'this' ? [target] : all.filter((e) => seriesDateOf(e.data()) >= from && startMsOf(e.data()) >= nowMs);
  const removedRsvps = await countEventRsvps(targets.map((e) => e.id));
  const removedPlans = await plansToTell(run, targets);
  const result = { ...emptyResult(series.id), removed: targets.length, removedRsvps, removedPlans };
  if (dryRun || !targets.length) return result;

  const now = Timestamp.fromMillis(nowMs);
  await commitAll(targets.map((e) => (b) => b.delete(e.ref)));
  await deleteEventRsvps(targets.map((e) => e.id));
  await deleteEventAssignments(targets.map((e) => e.id));
  await deleteEventPlans(targets.map((e) => e.id));
  if (scope === 'this') {
    await skipDate(series.ref, from, now);
  } else if (all.length === targets.length) {
    await series.ref.delete();
  } else {
    await series.ref.update({ 'recurrence.untilDate': addDays(from, -1), 'recurrence.count': null, updatedAt: now });
  }
  return result;
}
