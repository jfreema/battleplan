// Schedule triggers (ARCH §6.4 trigger map).
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { calendarChanged, markTeamCalendarChanged } from '../calendar/service.js';
import {
  alertCoachesOfNote,
  alertCoachesOfNotGoing,
  followUpEventWrite,
  moveOldRsvpNote,
  noteTextOf,
  recountEventRsvps,
  rsvpCountChanged,
} from './service.js';
import { iconNumbersAfterAnswer, iconNumbersAfterEvent } from './waiting.js';

/**
 * events written → for one-off events: the chat card (only when
 * postToChat is true) and eventCreated on create (one for all the events
 * added together, when the last is in, #224), eventChanged on a time
 * or place change or a cancel, and nextReminderAt on any change; the
 * RSVPs, assignments and coaches' plan on delete.
 * Exits early for changes only Functions make and for series events
 * (saveEventSeries follows those up itself). A change calendar links print
 * marks the team's cached calendar (SCHED-11). One that starts or stops
 * waiting for answers, a series event included, changes the number on the
 * team's icons (#228).
 */
export const onEventWritten = onDocumentWritten('events/{eventId}', async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  const groupId = (after?.groupId ?? before?.groupId) as string | undefined;
  await Promise.all([
    followUpEventWrite(event.params.eventId, before, after),
    groupId && calendarChanged(event.params.eventId, before, after) ? markTeamCalendarChanged(groupId) : null,
    iconNumbersAfterEvent(before, after),
  ]);
});

/**
 * rsvps written → the event's rsvpCounts and staffCounts (SCHED-1,
 * PLAYER-6), and, when a player can't go close to the event's start, a
 * notification to the team's coaches and admins (#197, NOTIF-2). A note
 * still on the answer from before #198 moves to its own record
 * (moveOldRsvpNote). Otherwise exits early when the answer didn't change
 * (a moved event's eventStartAt, a renamed player). The notification never
 * fails the count: it logs and queues its own retry (trySend). An answer
 * given or cleared changes the number on the icons of whoever answers for
 * that person (#228).
 */
export const onRsvpWritten = onDocumentWritten('rsvps/{rsvpId}', async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  const oldNote = noteTextOf((after ?? before)?.note) ? moveOldRsvpNote(event.params.rsvpId, before, after) : null;
  const iconNumbers = iconNumbersAfterAnswer(before, after);
  if (!rsvpCountChanged(before, after)) {
    await Promise.all([oldNote, iconNumbers]);
    return;
  }
  const eventId = (after?.eventId ?? before?.eventId) as string | undefined;
  await Promise.all([
    oldNote,
    iconNumbers,
    typeof eventId === 'string' && eventId ? recountEventRsvps(eventId) : null,
    alertCoachesOfNotGoing(event.params.rsvpId, before, after),
  ]);
});

/**
 * rsvpNotes written → a note that follows the answer the coaches were just
 * told of goes to them too (#198, alertCoachesOfNote). It never throws:
 * the send logs and queues its own retry (trySend).
 */
export const onRsvpNoteWritten = onDocumentWritten('rsvpNotes/{noteId}', async (event) => {
  await alertCoachesOfNote(event.params.noteId, event.data?.before.data(), event.data?.after.data());
});
