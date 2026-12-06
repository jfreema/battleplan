// An event's place in words (SCHED-4, #145, #149, #163), for the server's
// notices, emails, and calendar links. Pure, so the calendar feed's
// printer reads it too.

/**
 * An event's place as stored: the coach's name and address, the Google
 * Maps place it's pinned to (#145), and where exactly, once there (#163).
 */
export interface Place {
  name?: string;
  address?: string;
  placeId?: string | null;
  note?: string;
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

/** Where exactly, once there: "Field 4" (#163); '' for none. */
export function noteOf(place: Place | null | undefined): string {
  return typeof place?.note === 'string' ? place.note.trim() : '';
}

/**
 * The place as notices say it: its label with the note after it,
 * "Riverside Park (Field 4)" (#163), or the label alone; '' for no place.
 */
export function placeWithNote(place: Place | null | undefined): string {
  const label = placeLabel(place);
  const note = noteOf(place);
  return label && note ? `${label} (${note})` : label;
}

/**
 * Whether two places are the same one: a new pin is a new place (#149),
 * and a new note, which says where to go, counts as a change too (#163).
 */
export function samePlace(a: Place | null | undefined, b: Place | null | undefined): boolean {
  return (
    (a?.name ?? '') === (b?.name ?? '') &&
    (a?.address ?? '') === (b?.address ?? '') &&
    pinOf(a) === pinOf(b) &&
    noteOf(a) === noteOf(b)
  );
}
