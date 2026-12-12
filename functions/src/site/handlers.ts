// Thin entry point for the website (#192, ARCH §6.4).
import { logger } from 'firebase-functions/v2';
import { onRequest } from 'firebase-functions/v2/https';
import { websiteScheme } from './service.js';

/**
 * How long browsers and Hosting's CDN keep the answer, in seconds. With the
 * minute an instance keeps its read, a change in Platform settings reaches
 * every visitor within about five minutes.
 */
export const SITE_SCHEME_MAX_AGE = 120;

/**
 * `/site/scheme` (Hosting rewrites it here): `{ "scheme": "navy" }`, the
 * color scheme the website is in for a visitor who hasn't picked one, by
 * the website's name for it, or `{ "scheme": null }` for the pages' own
 * (Army green). `website/scheme.js` asks on every page. No sign-in and no
 * App Check: it says nothing that the website doesn't show everyone, and
 * takes nothing from the request. Hosting's CDN answers most visitors
 * without calling it.
 */
export const siteScheme = onRequest({ invoker: 'public' }, async (req, res) => {
  res.set('X-Robots-Tag', 'noindex');
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    res.set('Allow', 'GET, HEAD').status(405).type('text/plain').send('Only GET.');
    return;
  }
  try {
    const body = JSON.stringify({ scheme: await websiteScheme() });
    res
      .status(200)
      .set('Cache-Control', `public, max-age=${SITE_SCHEME_MAX_AGE}, s-maxage=${SITE_SCHEME_MAX_AGE}`)
      .set('Content-Type', 'application/json; charset=utf-8')
      .send(req.method === 'HEAD' ? '' : body);
  } catch (e) {
    // The page keeps the scheme it has and asks again on the next view.
    logger.error('site_scheme_failed', { error: String(e) });
    res.status(500).set('Cache-Control', 'no-store').type('text/plain').send('Something went wrong.');
  }
});
