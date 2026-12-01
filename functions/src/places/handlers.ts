// Thin entry point for place search (ARCH §6.4).
import { onCall } from '../shared/callable.js';
import { requireAuth } from '../shared/guards.js';
import { parse } from '../shared/validate.js';
import { SearchPlacesInput, searchPlaces as search } from './service.js';

/**
 * Finds places for the event form's Place box (SCHED-3, #140): input
 * `{ groupId, query, near?, nearText? }`, output `{ places: [{ name,
 * address, lat, lng }], near }`. Members of the team and super admins;
 * limited per person an hour and for everyone a day.
 */
export const searchPlaces = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(SearchPlacesInput, request.data);
  return search(input, { uid, superAdmin: request.auth?.token.superAdmin === true });
});
