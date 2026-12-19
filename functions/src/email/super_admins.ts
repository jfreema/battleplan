// Email to the people who run BattlePlan, the super admins: report alerts
// (SAFE-4) and the platform alerts for new accounts and teams (ADMIN-9).
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { Limits } from '../shared/constants.js';
import { consumeRateLimit } from '../shared/rate_limit.js';
import { sendEmail, type Email } from './service.js';
import { superAdminAccounts } from './super_admin_accounts.js';

/** The sign-in emails of the super admins ([superAdminAccounts]) who have one. */
export async function superAdminEmails(): Promise<string[]> {
  return (await superAdminAccounts()).flatMap((a) => (a.email ? [a.email] : []));
}

/**
 * Sends [make]'s email to every super admin. At most 50 alerts a day go
 * out, all kinds together (SAFE-5), so a flood of sign-ups or reports can't
 * use up the day's email for setup links and invites; past that they're
 * logged, and the daily report reminder still goes. Never throws: a failed
 * alert mustn't fail what it's about, so it's logged instead.
 */
export async function emailSuperAdmins(what: string, make: (to: string) => Email): Promise<void> {
  try {
    await consumeRateLimit('platform', 'superAdminEmail', Limits.superAdminEmailsPerDay);
  } catch (e) {
    if (e instanceof HttpsError && e.code === 'resource-exhausted') {
      logger.warn('super_admin_emails_capped', { what });
    } else {
      logger.error('super_admin_email_failed', { what, error: String(e) });
    }
    return;
  }
  try {
    for (const to of await superAdminEmails()) await sendEmail(make(to), 'superAdminAlert');
  } catch (e) {
    logger.error('super_admin_email_failed', { what, error: String(e) });
  }
}
