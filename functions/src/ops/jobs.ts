// Frequent scheduled work (ARCH §6.4 scheduled jobs).
import { logger } from 'firebase-functions/v2';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { backfillSearchWords } from '../chat/search.js';
import { sendDueNotices } from '../dues/notices.js';
import { resendApiKey } from '../email/service.js';
import { closeDuePolls } from '../polls/service.js';
import { runPester } from '../schedule/pester.js';
import { hideEndedReminders, sendDueReminders, sendQuietRunNotices } from '../schedule/service.js';
import { iconNumbersByTheClock } from '../schedule/waiting.js';

/**
 * Every 5 minutes: close polls whose close time has passed and tell their
 * voters (POLL-4), send the event reminders that are due (SCHED-8), hide
 * the reminder cards in chat whose event ended a day ago (#190), tell teams
 * of new events whose notification was held for more that never came
 * (#224), give messages from before chat search their words, a page at a
 * time until all have them (CHAT-20), and put the number on people's icons
 * right for events that just started, closed or came inside the week (#228). Each step reads only what's due, so a
 * quiet tick costs one empty query or read per step, and one step failing
 * doesn't stop the others.
 */
export const tick = onSchedule({ schedule: 'every 5 minutes', timeZone: 'America/Chicago' }, async () => {
  const [pollsClosed, remindersSent, remindersHidden, heldEventsTold, messagesIndexed, iconNumbersSent] = await Promise.all([
    closeDuePolls().catch((e) => {
      logger.error('tick_polls_failed', { error: String(e) });
      return 0;
    }),
    sendDueReminders().catch((e) => {
      logger.error('tick_reminders_failed', { error: String(e) });
      return 0;
    }),
    hideEndedReminders().catch((e) => {
      logger.error('tick_reminder_cards_failed', { error: String(e) });
      return 0;
    }),
    sendQuietRunNotices().catch((e) => {
      logger.error('tick_held_notices_failed', { error: String(e) });
      return 0;
    }),
    backfillSearchWords().catch((e) => {
      logger.error('tick_search_words_failed', { error: String(e) });
      return 0;
    }),
    iconNumbersByTheClock().catch((e) => {
      logger.error('tick_icon_numbers_failed', { error: String(e) });
      return 0;
    }),
  ]);
  if (pollsClosed || remindersSent || remindersHidden || heldEventsTold || messagesIndexed || iconNumbersSent) {
    logger.info('tick', { pollsClosed, remindersSent, remindersHidden, heldEventsTold, messagesIndexed, iconNumbersSent });
  }
});

/**
 * Every hour, on the hour: Pester mode's reminders (#202, SCHED-16) for
 * the teams that turned it on. Each event's daily reminders go on the run
 * at its own hour in the team's time zone (#207), and its hourly pushes
 * and emails on the runs within the team's hours of it; a run with no
 * such team is one empty query. It
 * goes by the hour it was scheduled for, so a late start still sends that
 * hour's, and its keys keep a repeated run from sending twice. It sends
 * email, so it has the email key, and 9 minutes, the most a scheduled
 * function gets.
 *
 * Beside them, for every team, the notifications about a due that's due
 * soon or past due (#231, DUES-7), which go from 9 AM where the team is:
 * they need the same clock, so they have no job of their own. Either one
 * failing doesn't stop the other.
 */
export const pester = onSchedule(
  { schedule: '0 * * * *', timeZone: 'America/Chicago', timeoutSeconds: 540, secrets: [resendApiKey] },
  async (event) => {
    const scheduled = Date.parse(event.scheduleTime);
    const nowMs = Number.isFinite(scheduled) ? scheduled : Date.now();
    const dues = sendDueNotices(nowMs).catch((e) => {
      logger.error('due_notices_failed', { error: String(e) });
    });
    try {
      await runPester(nowMs);
    } finally {
      await dues;
    }
  },
);
