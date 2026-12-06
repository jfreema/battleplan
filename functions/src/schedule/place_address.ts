// A pinned place's address, asked of Google for the app (SCHED-3, #165,
// D99). Google's terms let an app keep a place's ID and nothing else of a
// school or a park (D94), so its address is asked for each time it's
// shown, and never saved or logged here. The app asks this server, not
// Google: the key is a secret only the server holds, limited at Google to
// the Geocoding API, which answers a place ID with its address at one
// price. No key in the app can ask Google for a place's details at all.
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { defineSecret } from 'firebase-functions/params';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';
import { projectId } from '../shared/project.js';

/** The server's Google key, in Secret Manager. Only placeAddress declares it. */
export const geocodingApiKey = defineSecret('GEOCODING_API_KEY');

/** A place's address as Google has it: whole, and as short as a card needs. */
export interface PlaceAddress {
  /** "11526 Sullivan Rd, Central, LA 70818" */
  full: string;
  /** "11526 Sullivan Rd, Central", or '' when Google has no street for it. */
  short: string;
}

/** A Google place ID's shape: what the app saved from a search (#145). */
export const PLACE_ID_PATTERN = /^[A-Za-z0-9_-]{10,300}$/;

/**
 * The most lookups a day: 322 in prod and 30 in dev. Google's first 10,000
 * a month are free, and 322 a day can't pass that in a 31-day month, so
 * lookups never cost anything. Google holds each project to the same number
 * (the Geocoding API's own cap), whatever this code does.
 */
export function placeLookupsPerDay(project = projectId()): number {
  return project === 'battleplan-prod' ? Limits.placeLookupsPerDayProd : Limits.placeLookupsPerDayDev;
}

/** The most searches a day Google takes from the app: 320 in prod, 30 in dev (its cap, set there). */
export function placeSearchesPerDay(project = projectId()): number {
  return project === 'battleplan-prod' ? Limits.placeSearchesPerDayProd : Limits.placeSearchesPerDayDev;
}

/**
 * [now]'s day as Google counts a day's requests, which starts at midnight
 * Pacific time: "2026-12-05".
 */
export function googleDay(now = new Date()): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Los_Angeles',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(now);
}

/** When [now]'s Google day began. */
export function googleDayStart(now = new Date()): Date {
  const day = googleDay(now);
  // Midnight Pacific is 07:00 or 08:00 UTC: the later of the two that is
  // still the same Pacific day.
  for (const hour of [7, 8]) {
    const at = new Date(`${day}T0${hour}:00:00Z`);
    if (googleDay(at) === day && googleDay(new Date(at.getTime() - 1)) !== day) return at;
  }
  return new Date(`${day}T08:00:00Z`);
}

/** The day's counter for everyone: `rateLimits/placeLookups_2026-12-05`, server only. */
export function placeLookupsDocId(now = new Date()): string {
  return `placeLookups_${googleDay(now)}`;
}

const dayRef = (now: Date) => db().collection(Collections.rateLimits).doc(placeLookupsDocId(now));
const userRef = (uid: string, now: Date) =>
  db().collection(Collections.rateLimits).doc(`${uid}_placeLookup_${googleDay(now)}`);

/**
 * Takes one of the day's lookups for [uid], in a transaction: false,
 * counting nothing, when the day's are used up or this person has had
 * theirs, so one account can't use everyone's.
 */
export async function takePlaceLookup(uid: string, now = new Date()): Promise<boolean> {
  const refs = [dayRef(now), userRef(uid, now)];
  const max = [placeLookupsPerDay(), Limits.placeLookupsPerUserPerDay];
  return db().runTransaction(async (tx) => {
    const snaps = await Promise.all(refs.map((r) => tx.get(r)));
    if (snaps.some((s, i) => (((s.get('count') as number | undefined) ?? 0) + 1 > max[i]))) return false;
    for (const ref of refs) {
      tx.set(
        ref,
        {
          count: FieldValue.increment(1),
          expiresAt: Timestamp.fromMillis(now.getTime() + Limits.rateLimitTtlDays * 86_400_000),
        },
        { merge: true },
      );
    }
    return true;
  });
}

/** Today's lookups so far and the day's most: the Dashboard's card (#166). */
export async function placeLookupsToday(now = new Date()): Promise<{ used: number; max: number }> {
  return { used: ((await dayRef(now).get()).get('count') as number | undefined) ?? 0, max: placeLookupsPerDay() };
}

interface GeocodeComponent {
  long_name?: string;
  short_name?: string;
  types?: string[];
}

/**
 * The address in Google's answer to a place ID, or null when it has none.
 * The whole address drops a trailing ", USA" or ", Canada", as people
 * write one; the short one is the street and the town, in Google's words.
 */
export function placeAddressFromGeocode(body: unknown): PlaceAddress | null {
  const first = (body as { results?: { formatted_address?: unknown; address_components?: GeocodeComponent[] }[] } | null)
    ?.results?.[0];
  const formatted = typeof first?.formatted_address === 'string' ? first.formatted_address.trim() : '';
  if (!formatted) return null;
  const parts = Array.isArray(first?.address_components) ? first.address_components : [];
  const part = (type: string, short = false) => {
    const found = parts.find((c) => Array.isArray(c.types) && c.types.includes(type));
    return ((short ? found?.short_name : found?.long_name) ?? '').trim();
  };
  const street = [part('street_number'), part('route', true)].filter(Boolean).join(' ');
  const town =
    part('locality') || part('postal_town') || part('sublocality') || part('administrative_area_level_3');
  return {
    full: formatted.replace(/, (USA|Canada)$/, ''),
    short: part('route') ? [street, town].filter(Boolean).join(', ') : '',
  };
}

/**
 * The address of the Google place [placeId] for [uid], or null when Google
 * has none for it, or when no key is set (the emulators, unless a local
 * `functions/.secret.local` has one). `resource-exhausted` once the day's
 * lookups, or this person's, are used up; `unavailable` when Google can't
 * be asked. A lookup counts when Google is asked, answered or not.
 */
export async function lookUpPlaceAddress(
  uid: string,
  placeId: string,
  fetcher: typeof fetch = fetch,
  now = new Date(),
): Promise<PlaceAddress | null> {
  let key = '';
  try {
    key = geocodingApiKey.value();
  } catch {
    key = '';
  }
  if (!key) return null;
  if (!(await takePlaceLookup(uid, now))) {
    throw new HttpsError('resource-exhausted', 'place-address-cap');
  }
  const url = new URL('https://maps.googleapis.com/maps/api/geocode/json');
  url.searchParams.set('place_id', placeId);
  url.searchParams.set('language', 'en');
  url.searchParams.set('key', key);
  let body: { status?: string } | null = null;
  try {
    const res = await fetcher(url, { signal: AbortSignal.timeout(8000) });
    body = (await res.json()) as { status?: string };
  } catch (e) {
    // The URL holds the key, so only the error's name is logged.
    logger.warn('place_address_unreachable', { error: e instanceof Error ? e.name : 'error' });
    throw new HttpsError('unavailable', 'place-address-unavailable');
  }
  switch (body?.status) {
    case 'OK':
      return placeAddressFromGeocode(body);
    // A place Google no longer has, or an ID that isn't one.
    case 'ZERO_RESULTS':
    case 'NOT_FOUND':
    case 'INVALID_REQUEST':
      return null;
    case 'OVER_QUERY_LIMIT':
    case 'OVER_DAILY_LIMIT':
      logger.warn('place_address_google_cap', { status: body.status });
      throw new HttpsError('resource-exhausted', 'place-address-cap');
    default:
      logger.error('place_address_failed', { status: String(body?.status ?? '').slice(0, 40) });
      throw new HttpsError('unavailable', 'place-address-unavailable');
  }
}
