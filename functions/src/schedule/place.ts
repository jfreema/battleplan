// An event's place in words (SCHED-4, #145, #149), for the server's
// notices, emails, and calendar links. Pure, so the calendar feed's
// printer reads it too.

/** An event's place as stored: the coach's name and address, and the Google Maps place it's pinned to (#145). */
export interface Place {
  name?: string;
  address?: string;
  placeId?: string | null;
}

/**
 * Where a place's name goes when it's only a pin on Google Maps, with no
 * name or address of the coach's own (#149), as the app says it
 * (placePinned; test/schedule_domain_test.dart checks they match, so CI
 * runs the App job for this file too).
 */
export const PINNED_PLACE = 'Pinned on Google Maps';

/** The Google place ID [place] is pinned to, or '' when it isn't. */
export function pinOf(place: Place | null | undefined): string {
  return typeof place?.placeId === 'string' ? place.placeId : '';
}

/** The place's name, its address when it has no name, or [PINNED_PLACE] for a pin alone; '' for no place. */
export function placeLabel(place: Place | null | undefined): string {
  return (place?.name ?? '').trim() || (place?.address ?? '').trim() || (pinOf(place) ? PINNED_PLACE : '');
}

/** Whether two places are the same one: a new pin is a new place (#149). */
export function samePlace(a: Place | null | undefined, b: Place | null | undefined): boolean {
  return (a?.name ?? '') === (b?.name ?? '') && (a?.address ?? '') === (b?.address ?? '') && pinOf(a) === pinOf(b);
}
