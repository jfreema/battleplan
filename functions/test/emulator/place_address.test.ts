// A pinned place's address through the server (SCHED-3, #165) and the
// Dashboard's counts (#166), against the Firestore emulator with Google
// faked: placeAddress asks Google once per call and saves nothing of the
// answer, each lookup counts toward the day's 30 here (322 in prod) and
// the person's 40, and a day is Google's, midnight to midnight Pacific.
// Run with:
//   npm --prefix functions run emulators:test
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { placeAddress } from '../../src/schedule/handlers.js';
import {
  lookUpPlaceAddress,
  placeLookupsDocId,
  placeLookupsToday,
  takePlaceLookup,
} from '../../src/schedule/place_address.js';
import { placeUseToday } from '../../src/schedule/place_usage.js';
import { db } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';

const PIN = 'ChIJj61dQgK6j4AR4GeTYWZsKWw';
const now = new Date('2026-12-06T04:30:00Z');
const limits = () => db().collection(Collections.rateLimits);

/** Google's answer for [PIN]. */
const found = {
  status: 'OK',
  results: [
    {
      formatted_address: '11526 Sullivan Rd, Central, LA 70818, USA',
      address_components: [
        { long_name: '11526', short_name: '11526', types: ['street_number'] },
        { long_name: 'Sullivan Road', short_name: 'Sullivan Rd', types: ['route'] },
        { long_name: 'Central', short_name: 'Central', types: ['locality', 'political'] },
      ],
    },
  ],
};

/** A Google that answers [body], recording each request. */
const fakeGoogle = (body: unknown, asked: URL[] = []) =>
  (async (input: URL | string) => {
    asked.push(new URL(String(input)));
    return Response.json(body);
  }) as typeof fetch;

type CallRequest = Parameters<typeof placeAddress.run>[0];
const call = (uid: string | null, data: object) =>
  placeAddress.run({ data, auth: uid ? { uid, token: {} } : undefined, rawRequest: {} } as unknown as CallRequest);

beforeAll(() => {
  // Never point these tests at a real project.
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
  process.env.GEOCODING_API_KEY = 'test-key';
});

afterAll(() => {
  delete process.env.GEOCODING_API_KEY;
});

beforeEach(async () => {
  const project = process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
});

describe("a pinned place's address (#165)", () => {
  it('asks Google with the place ID and the server key, and counts the lookup', async () => {
    const asked: URL[] = [];
    expect(await lookUpPlaceAddress('coach', PIN, fakeGoogle(found, asked), now)).toEqual({
      full: '11526 Sullivan Rd, Central, LA 70818',
      short: '11526 Sullivan Rd, Central',
    });
    expect(asked).toHaveLength(1);
    expect(asked[0].origin + asked[0].pathname).toBe('https://maps.googleapis.com/maps/api/geocode/json');
    expect(asked[0].searchParams.get('place_id')).toBe(PIN);
    expect(asked[0].searchParams.get('key')).toBe('test-key');
    expect(asked[0].searchParams.get('language')).toBe('en');
    expect(await placeLookupsToday(now)).toEqual({ used: 1, max: 30 });
    // Nothing of Google's answer is kept: only the two counters, which expire.
    const docs = (await limits().get()).docs;
    expect(docs.map((d) => d.id).sort()).toEqual(['coach_placeLookup_2026-12-05', 'placeLookups_2026-12-05']);
    for (const d of docs) expect(Object.keys(d.data()).sort()).toEqual(['count', 'expiresAt']);
    expect(JSON.stringify(docs.map((d) => d.data()))).not.toContain('Sullivan');
  });

  it("is nothing for a place Google doesn't have, which still counts", async () => {
    expect(await lookUpPlaceAddress('coach', PIN, fakeGoogle({ status: 'ZERO_RESULTS', results: [] }), now)).toBeNull();
    expect(await lookUpPlaceAddress('coach', PIN, fakeGoogle({ status: 'INVALID_REQUEST' }), now)).toBeNull();
    expect(await lookUpPlaceAddress('coach', PIN, fakeGoogle({ status: 'NOT_FOUND' }), now)).toBeNull();
    expect((await placeLookupsToday(now)).used).toBe(3);
  });

  it("says so when Google is over its cap, refuses, or can't be reached", async () => {
    await expect(lookUpPlaceAddress('coach', PIN, fakeGoogle({ status: 'OVER_QUERY_LIMIT' }), now)).rejects.toMatchObject({
      code: 'resource-exhausted',
    });
    await expect(lookUpPlaceAddress('coach', PIN, fakeGoogle({ status: 'OVER_DAILY_LIMIT' }), now)).rejects.toMatchObject({
      code: 'resource-exhausted',
    });
    await expect(lookUpPlaceAddress('coach', PIN, fakeGoogle({ status: 'REQUEST_DENIED' }), now)).rejects.toMatchObject({
      code: 'unavailable',
    });
    await expect(lookUpPlaceAddress('coach', PIN, fakeGoogle(null), now)).rejects.toMatchObject({ code: 'unavailable' });
    const down = (async () => {
      throw new TypeError('fetch failed: https://maps.googleapis.com/?key=test-key');
    }) as unknown as typeof fetch;
    await expect(lookUpPlaceAddress('coach', PIN, down, now)).rejects.toMatchObject({ code: 'unavailable' });
  });

  it("stops at the day's most, counting nothing more, and starts again on Google's next day", async () => {
    await limits().doc(placeLookupsDocId(now)).set({ count: 29 });
    const asked: URL[] = [];
    expect(await lookUpPlaceAddress('coach', PIN, fakeGoogle(found, asked), now)).not.toBeNull();
    await expect(lookUpPlaceAddress('parent', PIN, fakeGoogle(found, asked), now)).rejects.toMatchObject({
      code: 'resource-exhausted',
    });
    // The refused one never reached Google and counted nothing, for the day or the person.
    expect(asked).toHaveLength(1);
    expect(await placeLookupsToday(now)).toEqual({ used: 30, max: 30 });
    expect((await limits().doc('parent_placeLookup_2026-12-05').get()).exists).toBe(false);
    // 08:00 UTC is midnight in California: a new day.
    const next = new Date('2026-12-06T08:00:00Z');
    expect(await lookUpPlaceAddress('parent', PIN, fakeGoogle(found, asked), next)).not.toBeNull();
    expect(await placeLookupsToday(next)).toEqual({ used: 1, max: 30 });
  });

  it("keeps one person from using everyone's", async () => {
    await limits().doc('coach_placeLookup_2026-12-05').set({ count: Limits.placeLookupsPerUserPerDay });
    expect(await takePlaceLookup('coach', now)).toBe(false);
    expect(await takePlaceLookup('parent', now)).toBe(true);
    expect((await placeLookupsToday(now)).used).toBe(1);
  });

  it('needs a key: with none (the emulators) there is no lookup and nothing counts', async () => {
    delete process.env.GEOCODING_API_KEY;
    try {
      const asked: URL[] = [];
      expect(await lookUpPlaceAddress('coach', PIN, fakeGoogle(found, asked), now)).toBeNull();
      expect(asked).toHaveLength(0);
      expect((await placeLookupsToday(now)).used).toBe(0);
    } finally {
      process.env.GEOCODING_API_KEY = 'test-key';
    }
  });

  it('is for people signed in, with a place ID that looks like one', async () => {
    await expect(call(null, { placeId: PIN })).rejects.toMatchObject({ code: 'unauthenticated' });
    await expect(call('coach', {})).rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(call('coach', { placeId: 'x' })).rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(call('coach', { placeId: `${PIN}&key=mine` })).rejects.toMatchObject({ code: 'invalid-argument' });
    expect((await limits().get()).size).toBe(0);
  });
});

describe("the Dashboard's place counts (#166)", () => {
  it("has today's lookups from the server's count and searches from Google's", async () => {
    await lookUpPlaceAddress('coach', PIN, fakeGoogle(found), now);
    await lookUpPlaceAddress('parent', PIN, fakeGoogle(found), now);
    const google = (async (input: URL | string) =>
      String(input).startsWith('http://metadata.google.internal/')
        ? Response.json({ access_token: 'tok' })
        : Response.json({ timeSeries: [{ points: [{ value: { int64Value: '12' } }] }] })) as typeof fetch;
    expect(await placeUseToday(google, now)).toEqual({ lookups: 2, lookupsMax: 30, searches: 12, searchesMax: 30 });
    // Off Google Cloud the searches aren't known; the lookups still are.
    const offline = (async () => {
      throw new Error('ENOTFOUND');
    }) as unknown as typeof fetch;
    expect(await placeUseToday(offline, now)).toEqual({ lookups: 2, lookupsMax: 30, searches: null, searchesMax: 30 });
  });
});
