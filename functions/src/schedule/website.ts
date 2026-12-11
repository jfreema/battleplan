// An event's website (#185): a web address, http or https only, as the
// app saves it (lib/features/schedule/domain/website.dart) and the rules
// check it (`validEvent`). test/unit/fixtures/website_vectors.json holds
// all three to the same answers.
import { Limits } from '../shared/constants.js';

/**
 * "http://" or "https://", a host of plain letters, digits, hyphens and
 * dots with a dot in it, a port if any, and a path, query or fragment with
 * no spaces. No other scheme, no "name@host", and no host in look-alike
 * letters from another alphabet.
 */
const WEBSITE = /^https?:\/\/[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+(?::[0-9]{1,5})?(?:[/?#]\S*)?$/;

/** Whether [v] is a web address an event can keep. */
export function isWebsite(v: unknown): v is string {
  return typeof v === 'string' && v.length <= Limits.eventWebsiteMax && WEBSITE.test(v);
}

/** A stored `website` as the link to print, or null: none, or one that isn't a web address. */
export function websiteOf(v: unknown): string | null {
  return isWebsite(v) ? v : null;
}
