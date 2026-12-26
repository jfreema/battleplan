// Thin entry points for answering from an email (SPEC SCHED-14) and from a
// notification (#228, NOTIF-2), ARCH §6.15.
import { logger } from 'firebase-functions/v2';
import { onRequest } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { resendApiKey } from '../email/service.js';
import { answersWaitingFor } from '../schedule/waiting.js';
import { onCall } from '../shared/callable.js';
import { Limits } from '../shared/constants.js';
import { requireAuth } from '../shared/guards.js';
import { consumeRateLimit } from '../shared/rate_limit.js';
import { parse } from '../shared/validate.js';
import { answerFromNotification as answerFrom } from './notification.js';
import { answerPage as pageFor, emailRsvpReminder as emailReminder } from './service.js';

const EmailRsvpReminderInput = z.object({
  eventId: z.string().min(1).max(128),
  dryRun: z.boolean().default(false),
});

/**
 * "Email people who haven't RSVP'd" (SCHED-14): emails everyone linked to
 * a player with no answer on the event, with a link for each answer. Team
 * admins and the event's creator; once an hour per event. With dryRun it
 * only counts, for the app's question. Returns { people, players,
 * unreachable, failed }.
 */
export const emailRsvpReminder = onCall({ secrets: [resendApiKey] }, async (request) => {
  const uid = requireAuth(request);
  const input = parse(EmailRsvpReminderInput, request.data);
  return emailReminder(input.eventId, { uid, superAdmin: request.auth?.token.superAdmin === true }, input.dryRun);
});

const id = z.string().min(1).max(128).regex(/^[^/]+$/);
const AnswerFromNotificationInput = z.object({
  eventId: id,
  participantId: id,
  status: z.enum(['going', 'maybe', 'not_going']),
});

/**
 * Going, Maybe or Can't go tapped on a held notification on an iPhone
 * (#228): saves the answer without the app being opened. Returns { saved:
 * true, waiting } with the number for the icon, or { saved: false, why }
 * in words the phone shows, since nobody is looking at a screen that could
 * say so. Its own callable, not a write from the phone, because that write
 * would wait on the phone for a connection and look saved.
 */
export const answerFromNotification = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(AnswerFromNotificationInput, request.data);
  await consumeRateLimit(uid, 'notificationAnswer', Limits.notificationAnswersPerHour, 'hour');
  return answerFrom(uid, input);
});

/**
 * How many answers are waiting for the caller (#228, NOTIF-12), which the
 * iPhone app asks on opening and puts on its icon. Returns { waiting }.
 */
export const answersWaiting = onCall(async (request) => {
  const uid = requireAuth(request);
  return { waiting: (await answersWaitingFor([uid])).get(uid) ?? 0 };
});

/**
 * `/a/<token>` (Hosting rewrites it here): the page an RSVP email's answer
 * links open. GET shows the answer picked and Send; only the POST answers,
 * since email services open links to check them (D67). No sign-in: the
 * token in the link is the key.
 */
export const answerPage = onRequest({ invoker: 'public' }, async (req, res) => {
  res.set('Cache-Control', 'no-store');
  res.set('X-Robots-Tag', 'noindex');
  // The token is in the address: links on the page don't pass it along.
  res.set('Referrer-Policy', 'no-referrer');
  res.set(
    'Content-Security-Policy',
    "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
  );
  if (req.method !== 'GET' && req.method !== 'HEAD' && req.method !== 'POST') {
    res.set('Allow', 'GET, POST').status(405).type('text/plain').send('Only GET or POST.');
    return;
  }
  try {
    const form = req.body && typeof req.body === 'object' ? (req.body as Record<string, unknown>) : {};
    const out = await pageFor(req.path, req.method, req.query as Record<string, unknown>, form);
    res.status(out.status).type('text/html; charset=utf-8').send(req.method === 'HEAD' ? '' : out.html);
  } catch (e) {
    logger.error('answer_page_failed', { error: String(e) });
    res.status(500).type('text/plain').send('Something went wrong. Try again in a minute.');
  }
});
