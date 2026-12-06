// Today's place searches and address lookups, for the Super Admin Panel's
// Dashboard (ADMIN-1, #166). Lookups go through this server, which counts
// each one (place_address.ts). Searches go from the app straight to Google
// (#145), so their count is Google's own: the usage it records against the
// project's cap, read from Cloud Monitoring, a few minutes behind.
import { logger } from 'firebase-functions/v2';
import { projectId } from '../shared/project.js';
import { googleDayStart, placeLookupsToday, placeSearchesPerDay } from './place_address.js';

/** The usage Google counts against the cap on searches (AutocompletePlacesRequest). */
const SEARCHES_FILTER =
  'metric.type="serviceruntime.googleapis.com/quota/rate/net_usage"' +
  ' AND resource.labels.service="places.googleapis.com"' +
  ' AND metric.labels.quota_metric="places.googleapis.com/AutocompletePlacesRequest"';

/**
 * How many place searches Google has counted since its day began (midnight
 * Pacific), or null when it can't be read: off Google Cloud (the emulators
 * have no metadata server to give a token) or when Monitoring doesn't
 * answer. The functions' own account may read it; nothing is written.
 */
export async function placeSearchesUsed(fetcher: typeof fetch = fetch, now = new Date()): Promise<number | null> {
  try {
    const token = await fetcher('http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token', {
      headers: { 'Metadata-Flavor': 'Google' },
      signal: AbortSignal.timeout(3000),
    });
    if (!token.ok) return null;
    const { access_token: accessToken } = (await token.json()) as { access_token: string };
    const url = new URL(`https://monitoring.googleapis.com/v3/projects/${projectId()}/timeSeries`);
    url.searchParams.set('filter', SEARCHES_FILTER);
    url.searchParams.set('interval.startTime', googleDayStart(now).toISOString());
    url.searchParams.set('interval.endTime', now.toISOString());
    const res = await fetcher(url, {
      headers: { authorization: `Bearer ${accessToken}` },
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) throw new Error(`Monitoring ${res.status}`);
    const body = (await res.json()) as { timeSeries?: { points?: { value?: { int64Value?: string } }[] }[] };
    let used = 0;
    for (const series of body.timeSeries ?? []) {
      for (const point of series.points ?? []) used += Number(point.value?.int64Value ?? 0) || 0;
    }
    return used;
  } catch (e) {
    logger.warn('place_searches_unreadable', { error: String(e).slice(0, 200) });
    return null;
  }
}

/** What the Dashboard shows of Google Maps today. */
export interface PlaceUse {
  /** Address lookups so far today, counted here, and the day's most. */
  lookups: number;
  lookupsMax: number;
  /** Searches so far today as Google counts them; null when it can't be read. */
  searches: number | null;
  searchesMax: number;
}

/** Today's lookups and searches against their caps; a day is Google's, midnight to midnight Pacific. */
export async function placeUseToday(fetcher: typeof fetch = fetch, now = new Date()): Promise<PlaceUse> {
  const [lookups, searches] = await Promise.all([placeLookupsToday(now), placeSearchesUsed(fetcher, now)]);
  return { lookups: lookups.used, lookupsMax: lookups.max, searches, searchesMax: placeSearchesPerDay() };
}
