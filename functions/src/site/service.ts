// What the website asks the server (#192): the color scheme a super admin
// set for visitors who haven't picked one (ADMIN-7, WEB-5). The website is
// static and its pages can't read Firestore (config/app is for signed-in
// apps, and the pages' Content-Security-Policy allows only their own
// origin), so it asks here, through Hosting.
import { websiteSchemeValues } from '../admin/inputs.js';
import { db } from '../shared/admin.js';
import { Collections } from '../shared/constants.js';
import { TtlCache } from '../shared/ttl_cache.js';

/** What each instance read last, kept a minute (shared/ttl_cache.ts). */
const kept = new TtlCache<{ scheme: string | null }>();

/**
 * The website's name for config/app's `websiteScheme`, or null for none (the
 * pages' own, Army green): the app's twelve by their stored values, which
 * are `website/scheme.js`'s but for Sky Blue, `sky` in the app and
 * `skyblue` on the website. Anything else reads as none.
 */
export function websiteSchemeOf(config: Record<string, unknown> | undefined): string | null {
  const value = config?.websiteScheme;
  if (typeof value !== 'string' || !(websiteSchemeValues as readonly string[]).includes(value)) return null;
  return value === 'sky' ? 'skyblue' : value;
}

/**
 * The scheme the website is in for a visitor who hasn't picked one, read
 * from config/app at most once a minute by each instance: the page asks on
 * every view, and nothing here is secret or guards anything.
 */
export async function websiteScheme(now = Date.now()): Promise<string | null> {
  const read = await kept.getMany(
    ['app'],
    async () => {
      const config = (await db().collection(Collections.config).doc('app').get()).data();
      return new Map([['app', { scheme: websiteSchemeOf(config) }]]);
    },
    now,
  );
  return read.get('app')?.scheme ?? null;
}
