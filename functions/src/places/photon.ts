// Place search (SPEC SCHED-3, #140; ARCH §6.16): the one file that talks to
// the search service. It's Photon (photon.komoot.io), an open-source
// search over OpenStreetMap's data that komoot runs for anyone, free and
// without a key, "please be fair". OpenStreetMap's data may be kept (ODbL),
// which is why it's this and not Google's (D94): a picked place's name
// and address are saved on the event.
import { Limits } from '../shared/constants.js';

/** A place on the map: degrees north and east. */
export interface Point {
  lat: number;
  lng: number;
}

/** A place the search found: its name, its address on one line, and where it is. */
export interface FoundPlace extends Point {
  name: string;
  address: string;
}

/** Gets [url] and returns its JSON, or throws. Tests pass their own. */
export type Fetcher = (url: string) => Promise<unknown>;

const PHOTON = 'https://photon.komoot.io/api/';

/** How long a search may take before it counts as failed. */
const TIMEOUT_MS = 5_000;

/**
 * Photon's address for a search: [limit] places for [query], English
 * names, only buildings, venues and addresses (`house`, `other`), not
 * streets, towns or states. With [near], places around it come first:
 * zoom 10 is about a metro area, and the scale leans on nearness over how
 * well known a place is ("City Park" is Budapest's without it).
 */
export function photonUrl(query: string, near: Point | null, limit: number): string {
  const params = new URLSearchParams({ q: query, limit: String(limit), lang: 'en' });
  params.append('layer', 'house');
  params.append('layer', 'other');
  if (near) {
    params.set('lat', near.lat.toFixed(4));
    params.set('lon', near.lng.toFixed(4));
    params.set('zoom', '10');
    params.set('location_bias_scale', '0.5');
  }
  return `${PHOTON}?${params.toString()}`;
}

/** The default [Fetcher]: says who's asking, as OpenStreetMap's services want, and gives up after 5 seconds. */
export async function fetchJson(url: string): Promise<unknown> {
  const res = await fetch(url, {
    headers: { 'User-Agent': 'BattlePlan/1.0 (+https://getbattleplan.app)', Accept: 'application/json' },
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  if (!res.ok) throw new Error(`photon ${res.status}`);
  return res.json();
}

// As mail is addressed: "LA", "ON".
const US_STATES: Record<string, string> = {
  Alabama: 'AL', Alaska: 'AK', Arizona: 'AZ', Arkansas: 'AR', California: 'CA', Colorado: 'CO', Connecticut: 'CT',
  Delaware: 'DE', 'District of Columbia': 'DC', Florida: 'FL', Georgia: 'GA', Hawaii: 'HI', Idaho: 'ID',
  Illinois: 'IL', Indiana: 'IN', Iowa: 'IA', Kansas: 'KS', Kentucky: 'KY', Louisiana: 'LA', Maine: 'ME',
  Maryland: 'MD', Massachusetts: 'MA', Michigan: 'MI', Minnesota: 'MN', Mississippi: 'MS', Missouri: 'MO',
  Montana: 'MT', Nebraska: 'NE', Nevada: 'NV', 'New Hampshire': 'NH', 'New Jersey': 'NJ', 'New Mexico': 'NM',
  'New York': 'NY', 'North Carolina': 'NC', 'North Dakota': 'ND', Ohio: 'OH', Oklahoma: 'OK', Oregon: 'OR',
  Pennsylvania: 'PA', 'Puerto Rico': 'PR', 'Rhode Island': 'RI', 'South Carolina': 'SC', 'South Dakota': 'SD',
  Tennessee: 'TN', Texas: 'TX', Utah: 'UT', Vermont: 'VT', Virginia: 'VA', Washington: 'WA',
  'West Virginia': 'WV', Wisconsin: 'WI', Wyoming: 'WY',
};
const CA_PROVINCES: Record<string, string> = {
  Alberta: 'AB', 'British Columbia': 'BC', Manitoba: 'MB', 'New Brunswick': 'NB',
  'Newfoundland and Labrador': 'NL', 'Northwest Territories': 'NT', 'Nova Scotia': 'NS', Nunavut: 'NU',
  Ontario: 'ON', 'Prince Edward Island': 'PE', Quebec: 'QC', Saskatchewan: 'SK', Yukon: 'YT',
};

const text = (v: unknown): string => (typeof v === 'string' ? v.trim().replace(/\s+/g, ' ') : '');

/**
 * One of Photon's places as the app shows and saves it, or null for one
 * with nothing to show or nowhere to be. The address is one line as it's
 * written in the US and Canada, "7122 Perkins Road, Baton Rouge, LA
 * 70808", with whatever parts the map has (a park often has no number),
 * and the country only outside those two. A place with no name of its
 * own, an address, is named by its street line.
 */
export function placeFrom(feature: unknown): FoundPlace | null {
  const f = feature as { properties?: Record<string, unknown>; geometry?: { coordinates?: unknown } } | null;
  const p = f?.properties ?? {};
  const at = f?.geometry?.coordinates;
  const [lng, lat] = Array.isArray(at) ? (at as unknown[]) : [];
  if (typeof lat !== 'number' || typeof lng !== 'number' || !Number.isFinite(lat) || !Number.isFinite(lng)) return null;
  if (Math.abs(lat) > 90 || Math.abs(lng) > 180) return null;
  const street = [text(p.housenumber), text(p.street)].filter(Boolean).join(' ');
  const town = text(p.city) || text(p.locality) || text(p.district) || text(p.county);
  const country = text(p.countrycode).toUpperCase();
  const state = text(p.state);
  const region = (country === 'US' ? US_STATES[state] : country === 'CA' ? CA_PROVINCES[state] : undefined) ?? state;
  const address = [
    street,
    town,
    [region, text(p.postcode)].filter(Boolean).join(' '),
    country === 'US' || country === 'CA' ? '' : text(p.country),
  ]
    .filter(Boolean)
    .join(', ');
  const name = text(p.name) || street;
  if (!name) return null;
  return {
    name: name.slice(0, Limits.locationNameMax),
    address: address.slice(0, Limits.locationAddressMax),
    lat,
    lng,
  };
}

/** The places in Photon's answer [body], each once, in its order. */
export function placesFrom(body: unknown): FoundPlace[] {
  const features = (body as { features?: unknown } | null)?.features;
  if (!Array.isArray(features)) return [];
  const seen = new Set<string>();
  const places: FoundPlace[] = [];
  for (const feature of features) {
    const place = placeFrom(feature);
    if (!place) continue;
    const key = `${place.name.toLowerCase()}\n${place.address.toLowerCase()}`;
    if (seen.has(key)) continue;
    seen.add(key);
    places.push(place);
  }
  return places;
}
