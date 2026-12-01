// Place search for the event form's Place box (SPEC SCHED-3, #140; ARCH
// §6.16): who may search, how often, and where the search looks first.
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { db } from '../shared/admin.js';
import { Collections, ID_SEPARATOR, Limits } from '../shared/constants.js';
import { consumeRateLimits } from '../shared/rate_limit.js';
import { roleOf } from '../shared/roles.js';
import { fetchJson, photonUrl, placesFrom, type Fetcher, type FoundPlace, type Point } from './photon.js';

const NearPoint = z.object({ lat: z.number().min(-90).max(90), lng: z.number().min(-180).max(180) });

/**
 * searchPlaces' input: the team the event is for, what was typed, and
 * where to look first: `near`, a point the app already knows (a place
 * found earlier in the same form), or else `nearText`, the address of a
 * place the team has been to, which is looked up first.
 */
export const SearchPlacesInput = z.object({
  groupId: z
    .string()
    .min(1)
    .max(128)
    .refine((s) => !s.includes('/') && !s.includes(ID_SEPARATOR)),
  query: z.string().trim().min(Limits.placeSearchMinLetters).max(Limits.locationNameMax),
  near: NearPoint.nullable().optional(),
  nearText: z.string().trim().max(Limits.locationAddressMax).optional(),
});
export type SearchPlacesInput = z.infer<typeof SearchPlacesInput>;

export interface SearchPlacesResult {
  places: FoundPlace[];
  /** Where the search looked first, for the app to send back with the next one. */
  near: Point | null;
}

/** The day's searches by everyone, one counter (ARCH §6.9's rateLimits). */
export const EVERYONE = 'everyone';

/**
 * Finds places for the event form (#140). For the people on the team (or
 * a super admin), on a team that isn't suspended; a direct conversation
 * has no schedule. Each person gets Limits.placeSearchesPerUserPerHour, and
 * everyone together Limits.placeSearchesPerDay, the owner's cap: the
 * search service is free and asks for fair use. Past either, and when the
 * service can't be reached, it throws, and the app's box simply offers
 * nothing more.
 *
 * Nearby places come first: around `near`, or else around where
 * `nearText` is found (one more look-up, whose failure only means no
 * leaning). Nothing about the person goes to the service: only the words
 * typed and that point, from the server.
 */
export async function searchPlaces(
  input: SearchPlacesInput,
  caller: { uid: string; superAdmin: boolean },
  fetcher: Fetcher = fetchJson,
): Promise<SearchPlacesResult> {
  const [group, role] = await Promise.all([
    db().collection(Collections.groups).doc(input.groupId).get(),
    caller.superAdmin ? null : roleOf(input.groupId, caller.uid),
  ]);
  if (!group.exists || group.get('kind') === 'direct') throw new HttpsError('not-found', 'No such team.');
  if (!caller.superAdmin && role === null) throw new HttpsError('permission-denied', 'Members only.');
  if (!caller.superAdmin && group.get('suspendedAt') != null) throw new HttpsError('permission-denied', 'team-suspended');
  await consumeRateLimits([
    { key: caller.uid, action: 'placeSearch', max: Limits.placeSearchesPerUserPerHour, window: 'hour' },
    { key: EVERYONE, action: 'placeSearch', max: Limits.placeSearchesPerDay },
  ]);

  let near: Point | null = input.near ?? null;
  if (!near && input.nearText) {
    try {
      const [first] = placesFrom(await fetcher(photonUrl(input.nearText, null, 1)));
      if (first) near = { lat: first.lat, lng: first.lng };
    } catch (e) {
      logger.info('place_search_near_failed', { error: String(e) });
    }
  }
  let body: unknown;
  try {
    body = await fetcher(photonUrl(input.query, near, Limits.placeSearchResultsMax + 3));
  } catch (e) {
    logger.warn('place_search_failed', { error: String(e) });
    throw new HttpsError('unavailable', 'place-search-down');
  }
  return { places: placesFrom(body).slice(0, Limits.placeSearchResultsMax), near };
}
