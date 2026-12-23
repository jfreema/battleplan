// Email sending (ARCH §6.7): the only code that calls the email provider.
// Firebase Auth sends verification and password-reset emails itself.
import { defineSecret } from 'firebase-functions/params';
import { logger } from 'firebase-functions/v2';
import { readKillSwitchesOrNone, stops } from '../admin/kill_switches.js';
import { isEmailBlocked } from './blocklist.js';
import { emailTier, takeEmailSlot, type EmailKind } from './budget.js';
import { recordEmailFailure, type EmailContext } from './failures.js';

/** The Resend API key, in Secret Manager. Callables that send declare it. */
export const resendApiKey = defineSecret('RESEND_API_KEY');

const FROM = 'BattlePlan <noreply@getbattleplan.app>';
const REPLY_TO = 'support@getbattleplan.app';

export interface Email {
  to: string;
  subject: string;
  text: string;
  html: string;
}

/**
 * Sends one email about [about] (#47). Every email counts toward the day's
 * one budget ([takeEmailSlot]): with no room left for its tier it doesn't
 * go out, and this returns false, logging `email_budget_full`. On the
 * emulators (no key), it logs the email instead and counts nothing, so
 * flows can be tested locally without sending anything.
 *
 * An email that doesn't go out is a failure (ADMIN-14, #39): no room in
 * the day's budget, the provider refusing it, or the request to the
 * provider failing, which no longer throws to the caller. Each is kept for
 * the Email problems page and told to the super admins in the app
 * ([recordEmailFailure]), with [who] it was to, which team it was about
 * and who caused it, as far as the caller knows. The emulators' logged
 * emails aren't failures, and neither is one to a blocked address (#215,
 * blocklist.ts), which is never tried.
 */
export async function sendEmail(email: Email, about: EmailKind, who: EmailContext = {}): Promise<boolean> {
  // A super admin turned outbound email off (#206, ADMIN-20): nothing goes
  // out, of any kind, and nothing counts toward the day's budget. It isn't
  // an email problem (ADMIN-14): they know, so it's only logged. Read
  // fresh, so the switch works at once.
  if (stops(await readKillSwitchesOrNone(), 'emails')) {
    logger.info('email_switched_off', { about });
    return false;
  }
  // An address super admins blocked, or one set aside for testing (#215,
  // ADMIN-21): never tried, so it takes nothing of the day's budget and
  // isn't an email problem. Logged without the address.
  if (await isEmailBlocked(email.to)) {
    logger.info('email_blocked', { about });
    return false;
  }
  let key = '';
  try {
    key = resendApiKey.value();
  } catch {
    key = '';
  }
  if (!key || process.env.FUNCTIONS_EMULATOR === 'true') {
    logger.info('email_not_sent_emulator', { to: email.to, subject: email.subject, text: email.text, about });
    return false;
  }
  if (!(await takeEmailSlot(about))) {
    const tier = emailTier(about);
    logger.warn('email_budget_full', { about, tier });
    await recordEmailFailure(about, email.to, who, {
      source: 'budget',
      code: '',
      message: `Today's email budget has no room left for ${tier} emails.`,
    });
    return false;
  }
  let res: Response;
  try {
    res = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ from: FROM, reply_to: REPLY_TO, ...email }),
    });
  } catch (e) {
    // The network, most often. Caught here so that no caller has to.
    logger.error('email_send_failed', { about, error: String(e) });
    await recordEmailFailure(about, email.to, who, { source: 'network', code: '', message: String(e) });
    return false;
  }
  if (!res.ok) {
    const body = (await res.text().catch(() => '')).slice(0, 300);
    logger.error('email_send_failed', { status: res.status, about, body });
    await recordEmailFailure(about, email.to, who, { source: 'provider', code: String(res.status), message: body });
    return false;
  }
  return true;
}

/** Escapes text for the HTML part. */
export function escapeHtml(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!);
}

/** A plain, readable email body: a paragraph or two and one button. */
export function layout(paragraphs: string[], button?: { label: string; url: string }): { text: string; html: string } {
  const text = [...paragraphs, ...(button ? [`${button.label}: ${button.url}`] : []), '', '— BattlePlan'].join('\n\n');
  const html =
    '<div style="font-family:-apple-system,Segoe UI,Roboto,sans-serif;font-size:16px;line-height:1.5;color:#1a1c22;max-width:520px">' +
    paragraphs.map((p) => `<p>${escapeHtml(p)}</p>`).join('') +
    (button
      ? `<p><a href="${escapeHtml(button.url)}" style="display:inline-block;background:#2F5BEA;color:#fff;padding:12px 20px;border-radius:999px;text-decoration:none;font-weight:600">${escapeHtml(button.label)}</a></p>`
      : '') +
    '<p style="color:#5b5f6b;font-size:14px">— BattlePlan</p></div>';
  return { text, html };
}
