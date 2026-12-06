// A pinned place's address from Google (SCHED-3, #165) and the Dashboard's
// count of searches (#166): reading Google's answers, Google's day, and
// the request for today's usage, with fetch faked.
import { describe, expect, it } from 'vitest';
import {
  googleDay,
  googleDayStart,
  PLACE_ID_PATTERN,
  placeAddressFromGeocode,
  placeLookupsDocId,
  placeLookupsPerDay,
  placeSearchesPerDay,
} from '../../src/schedule/place_address.js';
import { placeSearchesUsed } from '../../src/schedule/place_usage.js';

/** Google's answer for a school, as the Geocoding API words it. */
const school = {
  status: 'OK',
  results: [
    {
      formatted_address: '11526 Sullivan Rd, Central, LA 70818, USA',
      address_components: [
        { long_name: '11526', short_name: '11526', types: ['street_number'] },
        { long_name: 'Sullivan Road', short_name: 'Sullivan Rd', types: ['route'] },
        { long_name: 'Central', short_name: 'Central', types: ['locality', 'political'] },
        { long_name: 'Louisiana', short_name: 'LA', types: ['administrative_area_level_1', 'political'] },
        { long_name: 'United States', short_name: 'US', types: ['country', 'political'] },
        { long_name: '70818', short_name: '70818', types: ['postal_code'] },
      ],
      place_id: 'ChIJcentralmiddle',
      types: ['establishment', 'point_of_interest', 'school'],
    },
  ],
};

describe("a place's address in Google's answer", () => {
  it('is the whole address without the country, and the street and town for a card', () => {
    expect(placeAddressFromGeocode(school)).toEqual({
      full: '11526 Sullivan Rd, Central, LA 70818',
      short: '11526 Sullivan Rd, Central',
    });
    const canada = {
      results: [
        {
          formatted_address: '100 Queen St W, Toronto, ON M5H 2N2, Canada',
          address_components: [
            { long_name: '100', short_name: '100', types: ['street_number'] },
            { long_name: 'Queen Street West', short_name: 'Queen St W', types: ['route'] },
            { long_name: 'Toronto', short_name: 'Toronto', types: ['locality', 'political'] },
          ],
        },
      ],
    };
    expect(placeAddressFromGeocode(canada)).toEqual({
      full: '100 Queen St W, Toronto, ON M5H 2N2',
      short: '100 Queen St W, Toronto',
    });
    // Another country's name stays: it's part of where the place is.
    expect(
      placeAddressFromGeocode({ results: [{ formatted_address: '10 Downing St, London SW1A 2AA, UK' }] })?.full,
    ).toBe('10 Downing St, London SW1A 2AA, UK');
  });

  it('has no short form without a street, and uses what stands for a town', () => {
    // A park Google places by its town alone.
    const park = {
      results: [
        {
          formatted_address: 'Central, LA 70818, USA',
          address_components: [{ long_name: 'Central', short_name: 'Central', types: ['locality', 'political'] }],
        },
      ],
    };
    expect(placeAddressFromGeocode(park)).toEqual({ full: 'Central, LA 70818', short: '' });
    // A street with no number, in a place Google calls a postal town.
    const lane = {
      results: [
        {
          formatted_address: 'Mill Ln, Ely CB7 4AB, UK',
          address_components: [
            { long_name: 'Mill Lane', short_name: 'Mill Ln', types: ['route'] },
            { long_name: 'Ely', short_name: 'Ely', types: ['postal_town'] },
          ],
        },
      ],
    };
    expect(placeAddressFromGeocode(lane)?.short).toBe('Mill Ln, Ely');
    // A street and nothing else.
    const street = {
      results: [
        {
          formatted_address: '5 Elm St',
          address_components: [
            { long_name: '5', short_name: '5', types: ['street_number'] },
            { long_name: 'Elm Street', short_name: 'Elm St', types: ['route'] },
          ],
        },
      ],
    };
    expect(placeAddressFromGeocode(street)).toEqual({ full: '5 Elm St', short: '5 Elm St' });
  });

  it('is nothing when Google has no address, or the answer is not one', () => {
    expect(placeAddressFromGeocode({ status: 'ZERO_RESULTS', results: [] })).toBeNull();
    expect(placeAddressFromGeocode({ results: [{ formatted_address: '  ' }] })).toBeNull();
    expect(placeAddressFromGeocode({ results: [{ formatted_address: 12 }] })).toBeNull();
    expect(placeAddressFromGeocode(null)).toBeNull();
    expect(placeAddressFromGeocode('nope')).toBeNull();
    // Parts that aren't a list, or have no types, are passed over.
    expect(
      placeAddressFromGeocode({ results: [{ formatted_address: '5 Elm St', address_components: 'x' }] }),
    ).toEqual({ full: '5 Elm St', short: '' });
    expect(
      placeAddressFromGeocode({ results: [{ formatted_address: '5 Elm St', address_components: [{ long_name: 'x' }] }] }),
    ).toEqual({ full: '5 Elm St', short: '' });
  });
});

describe('a Google place ID', () => {
  it('is letters, digits, dashes and underscores, as a search gives it', () => {
    expect(PLACE_ID_PATTERN.test('ChIJj61dQgK6j4AR4GeTYWZsKWw')).toBe(true);
    expect(PLACE_ID_PATTERN.test('Ei0xMTUyNiBTdWxsaXZhbiBSZCwgQ2VudHJhbCwgTEE_-x')).toBe(true);
    expect(PLACE_ID_PATTERN.test('short')).toBe(false);
    expect(PLACE_ID_PATTERN.test('ChIJ with spaces in it')).toBe(false);
    expect(PLACE_ID_PATTERN.test('ChIJj61dQgK6j4AR&key=other')).toBe(false);
    expect(PLACE_ID_PATTERN.test('a'.repeat(301))).toBe(false);
  });
});

describe("Google's day", () => {
  it('starts at midnight Pacific, winter and summer', () => {
    // 04:30 UTC on Dec 6 is still the evening of Dec 5 in California.
    expect(googleDay(new Date('2026-12-06T04:30:00Z'))).toBe('2026-12-05');
    expect(googleDay(new Date('2026-12-06T08:00:00Z'))).toBe('2026-12-06');
    expect(googleDayStart(new Date('2026-12-06T04:30:00Z')).toISOString()).toBe('2026-12-05T08:00:00.000Z');
    expect(googleDayStart(new Date('2026-12-06T08:00:00Z')).toISOString()).toBe('2026-12-06T08:00:00.000Z');
    // Daylight time: midnight is 07:00 UTC.
    expect(googleDay(new Date('2026-07-01T06:59:59Z'))).toBe('2026-06-30');
    expect(googleDayStart(new Date('2026-07-01T20:00:00Z')).toISOString()).toBe('2026-07-01T07:00:00.000Z');
    expect(placeLookupsDocId(new Date('2026-12-06T04:30:00Z'))).toBe('placeLookups_2026-12-05');
  });
});

describe("a day's most", () => {
  it('is 322 lookups and 320 searches in prod, 30 of each in dev', () => {
    expect(placeLookupsPerDay('battleplan-prod')).toBe(322);
    expect(placeLookupsPerDay('battleplan-dev-ecce4')).toBe(30);
    expect(placeLookupsPerDay('demo-battleplan')).toBe(30);
    // Never past Google's free 10,000 a month, in the longest month.
    expect(placeLookupsPerDay('battleplan-prod') * 31).toBeLessThanOrEqual(10_000);
    expect(placeSearchesPerDay('battleplan-prod')).toBe(320);
    expect(placeSearchesPerDay('battleplan-dev-ecce4')).toBe(30);
    expect(placeSearchesPerDay('battleplan-prod') * 31).toBeLessThanOrEqual(10_000);
  });
});

describe("today's place searches, from Google's own count (#166)", () => {
  const now = new Date('2026-12-06T04:30:00Z');
  /** A fetch for the metadata server and Monitoring, recording what was asked. */
  const fakeGoogle = (monitoring: () => Response, asked: URL[] = []) =>
    (async (input: URL | string, init?: RequestInit) => {
      const url = new URL(String(input));
      if (url.host === 'metadata.google.internal') return Response.json({ access_token: 'tok' });
      expect(url.origin + url.pathname).toMatch(/^https:\/\/monitoring\.googleapis\.com\/v3\/projects\/[^/]+\/timeSeries$/);
      expect(new Headers(init?.headers).get('authorization')).toBe('Bearer tok');
      asked.push(url);
      return monitoring();
    }) as typeof fetch;

  it("adds up the usage since Google's day began", async () => {
    const asked: URL[] = [];
    const points = (...n: number[]) => ({ points: n.map((v) => ({ value: { int64Value: String(v) } })) });
    const used = await placeSearchesUsed(
      fakeGoogle(() => Response.json({ timeSeries: [points(2, 4, 4), points(1)] }), asked),
      now,
    );
    expect(used).toBe(11);
    expect(asked).toHaveLength(1);
    expect(asked[0].searchParams.get('interval.startTime')).toBe('2026-12-05T08:00:00.000Z');
    expect(asked[0].searchParams.get('interval.endTime')).toBe('2026-12-06T04:30:00.000Z');
    const filter = asked[0].searchParams.get('filter') ?? '';
    expect(filter).toContain('serviceruntime.googleapis.com/quota/rate/net_usage');
    expect(filter).toContain('places.googleapis.com/AutocompletePlacesRequest');
  });

  it('is zero on a day with no searches', async () => {
    expect(await placeSearchesUsed(fakeGoogle(() => Response.json({})), now)).toBe(0);
    expect(await placeSearchesUsed(fakeGoogle(() => Response.json({ timeSeries: [{}, { points: [{}] }] })), now)).toBe(0);
  });

  it("is unknown when Google can't be asked", async () => {
    expect(await placeSearchesUsed(fakeGoogle(() => new Response('', { status: 403 })), now)).toBeNull();
    // Off Google Cloud (the emulators) there's no metadata server.
    const offline = (async () => {
      throw new Error('ENOTFOUND');
    }) as unknown as typeof fetch;
    expect(await placeSearchesUsed(offline, now)).toBeNull();
    const noToken = (async () => new Response('', { status: 404 })) as unknown as typeof fetch;
    expect(await placeSearchesUsed(noToken, now)).toBeNull();
  });
});
