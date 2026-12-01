// Place search on the server (SPEC SCHED-3, #140; ARCH §6.16): who may
// search, each person's limit and everyone's for the day, where the search
// looks first, and what happens when the search service can't be reached.
// The service itself is faked: nothing here goes out. Runs against the
// Firestore emulator:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { searchPlaces as searchPlacesCallable } from '../../src/places/handlers.js';
import type { Fetcher } from '../../src/places/photon.js';
import { EVERYONE, searchPlaces } from '../../src/places/service.js';
import { db } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import { groupMemberId } from '../../src/shared/ids.js';
import { rateLimitDocId } from '../../src/shared/rate_limit.js';

const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';

async function team(g: string, extra: object = {}): Promise<void> {
  await db().collection(Collections.groups).doc(g).set({
    name: g, nameLower: g, kind: 'team', ownerId: 'alex', archivedAt: null, suspendedAt: null, settings: {}, ...extra,
  });
}

async function person(g: string, uid: string, role = 'member'): Promise<void> {
  await db().collection(Collections.groupMembers).doc(groupMemberId(g, uid)).set({ groupId: g, uid, role, displayName: uid });
}

/** One of the service's places. */
const feature = (name: string, lng = -91.1, lat = 30.4) => ({
  geometry: { coordinates: [lng, lat] },
  properties: { name, city: 'Baton Rouge', state: 'Louisiana', countrycode: 'US' },
});

/** A search service that notes what it's asked and answers with [answer]. */
function service(answer: (url: URL) => unknown = () => ({ features: [feature('City Park')] })) {
  const asked: URL[] = [];
  const fetcher: Fetcher = async (url) => {
    asked.push(new URL(url));
    return answer(new URL(url));
  };
  return { asked, fetcher };
}

const SAM = { uid: 'sam', superAdmin: false };
const search = (data: object, caller = SAM, fetcher = service().fetcher) =>
  searchPlaces({ groupId: 'teamA', query: 'city park', ...data }, caller, fetcher);
const used = async (key: string, window: 'day' | 'hour') =>
  ((await db()
    .collection(Collections.rateLimits)
    .doc(rateLimitDocId({ key, action: 'placeSearch', max: 1, window }))
    .get()).get('count') as number | undefined) ?? 0;

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Run with npm run emulators:test');
});

// teamA: alex owner, sam member. teamB: pat member.
beforeEach(async () => {
  const res = await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project()}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  expect(res.ok).toBe(true);
  await team('teamA');
  await team('teamB');
  await person('teamA', 'alex', 'owner');
  await person('teamA', 'sam');
  await person('teamB', 'pat');
});

describe('who may search for places (#140)', () => {
  it('the people on the team, whatever their role, and super admins', async () => {
    const s = service();
    for (const caller of [SAM, { uid: 'alex', superAdmin: false }, { uid: 'root', superAdmin: true }]) {
      const out = await search({}, caller, s.fetcher);
      expect(out.places).toEqual([{ name: 'City Park', address: 'Baton Rouge, LA', lat: 30.4, lng: -91.1 }]);
    }
    expect(s.asked).toHaveLength(3);
  });

  it('nobody else, and nothing is asked of the service or counted for them', async () => {
    const s = service();
    await expect(search({}, { uid: 'pat', superAdmin: false }, s.fetcher)).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(search({ groupId: 'nowhere' }, SAM, s.fetcher)).rejects.toMatchObject({ code: 'not-found' });
    // A direct conversation has no schedule.
    await team('dm', { kind: 'direct' });
    await person('dm', 'sam', 'participant');
    await expect(search({ groupId: 'dm' }, SAM, s.fetcher)).rejects.toMatchObject({ code: 'not-found' });
    // A suspended team is closed to its members, not to a super admin.
    await team('teamA', { suspendedAt: Timestamp.now() });
    await expect(search({}, SAM, s.fetcher)).rejects.toMatchObject({ code: 'permission-denied', message: 'team-suspended' });
    await expect(search({}, { uid: 'root', superAdmin: true }, s.fetcher)).resolves.toBeTruthy();
    expect(s.asked).toHaveLength(1);
    expect(await used('pat', 'hour')).toBe(0);
    expect(await used('sam', 'hour')).toBe(0);
    expect(await used(EVERYONE, 'day')).toBe(1);
  });

  it('through the callable, signed in, with what was typed checked', async () => {
    const run = (uid: string | null, data: object) =>
      searchPlacesCallable.run({ data, auth: uid ? { uid, token: {} } : undefined, rawRequest: {} } as never);
    await expect(run(null, { groupId: 'teamA', query: 'city park' })).rejects.toMatchObject({ code: 'unauthenticated' });
    await expect(run('sam', { groupId: 'teamA', query: 'ab' })).rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(run('sam', { groupId: 'teamA' })).rejects.toMatchObject({ code: 'invalid-argument' });
    // Refused before anything is asked of the service, so nothing went out.
    await expect(run('pat', { groupId: 'teamA', query: 'city park' })).rejects.toMatchObject({ code: 'permission-denied' });
  });
});

describe('how often (the cap of 350 a day)', () => {
  it('each person has so many an hour, and their next waits', async () => {
    await db()
      .collection(Collections.rateLimits)
      .doc(rateLimitDocId({ key: 'sam', action: 'placeSearch', max: 1, window: 'hour' }))
      .set({ count: Limits.placeSearchesPerUserPerHour - 1 });
    const s = service();
    await search({}, SAM, s.fetcher);
    await expect(search({}, SAM, s.fetcher)).rejects.toMatchObject({ code: 'resource-exhausted' });
    expect(s.asked).toHaveLength(1);
    // Someone else on the team still can.
    await expect(search({}, { uid: 'alex', superAdmin: false }, s.fetcher)).resolves.toBeTruthy();
  });

  it('everyone together has 350 a day, and past it nobody searches until tomorrow', async () => {
    expect(Limits.placeSearchesPerDay).toBe(350);
    await db()
      .collection(Collections.rateLimits)
      .doc(rateLimitDocId({ key: EVERYONE, action: 'placeSearch', max: 1 }))
      .set({ count: Limits.placeSearchesPerDay - 1 });
    const s = service();
    await search({}, SAM, s.fetcher);
    expect(await used(EVERYONE, 'day')).toBe(Limits.placeSearchesPerDay);
    for (const caller of [SAM, { uid: 'alex', superAdmin: false }, { uid: 'root', superAdmin: true }]) {
      await expect(search({}, caller, s.fetcher)).rejects.toMatchObject({ code: 'resource-exhausted' });
    }
    expect(s.asked).toHaveLength(1);
    // A refused search uses up none of the person's own hour.
    expect(await used('alex', 'hour')).toBe(0);
  });
});

describe('where it looks first', () => {
  it('near the point the app sends, and says so back', async () => {
    const s = service();
    const out = await search({ near: { lat: 30.45, lng: -91.15 }, nearText: 'ignored' }, SAM, s.fetcher);
    expect(s.asked).toHaveLength(1);
    expect(s.asked[0].searchParams.get('q')).toBe('city park');
    expect(s.asked[0].searchParams.get('lat')).toBe('30.4500');
    expect(s.asked[0].searchParams.get('lon')).toBe('-91.1500');
    expect(out.near).toEqual({ lat: 30.45, lng: -91.15 });
  });

  it("or near an address of the team's, looked up first", async () => {
    const s = service((url) =>
      url.searchParams.get('q') === '7122 Perkins Road, Baton Rouge, LA 70808'
        ? { features: [feature('Perkins Road Community Park', -91.1179, 30.3963), feature('Another', 0, 0)] }
        : { features: [feature('City Park')] },
    );
    const out = await search({ nearText: '7122 Perkins Road, Baton Rouge, LA 70808' }, SAM, s.fetcher);
    expect(s.asked.map((u) => [u.searchParams.get('q'), u.searchParams.get('limit'), u.searchParams.get('lat')])).toEqual([
      ['7122 Perkins Road, Baton Rouge, LA 70808', '1', null],
      ['city park', String(Limits.placeSearchResultsMax + 3), '30.3963'],
    ]);
    expect(out.near).toEqual({ lat: 30.3963, lng: -91.1179 });
    expect(out.places.map((p) => p.name)).toEqual(['City Park']);
    // One search, however many times the service was asked.
    expect(await used('sam', 'hour')).toBe(1);
    expect(await used(EVERYONE, 'day')).toBe(1);
  });

  it('or nowhere, when the address is not found or its look-up fails', async () => {
    const unknown = service((url) => (url.searchParams.get('limit') === '1' ? { features: [] } : { features: [feature('City Park')] }));
    const out = await search({ nearText: 'the field behind the school' }, SAM, unknown.fetcher);
    expect(unknown.asked).toHaveLength(2);
    expect(unknown.asked[1].searchParams.has('lat')).toBe(false);
    expect(out).toMatchObject({ near: null, places: [{ name: 'City Park' }] });

    const failing = service((url) => {
      if (url.searchParams.get('limit') === '1') throw new Error('timeout');
      return { features: [feature('City Park')] };
    });
    await expect(search({ nearText: '1 Main St' }, SAM, failing.fetcher)).resolves.toMatchObject({ near: null, places: [{ name: 'City Park' }] });
  });
});

describe("the service's answer", () => {
  it('is at most five places', async () => {
    const s = service(() => ({ features: Array.from({ length: 8 }, (_, i) => feature(`Park ${i + 1}`)) }));
    const out = await search({}, SAM, s.fetcher);
    expect(out.places.map((p) => p.name)).toEqual(['Park 1', 'Park 2', 'Park 3', 'Park 4', 'Park 5']);
    expect(Limits.placeSearchResultsMax).toBe(5);
  });

  it('when the service is down, the search fails as unavailable, and nothing else breaks', async () => {
    const down = service(() => {
      throw new Error('photon 503');
    });
    await expect(search({}, SAM, down.fetcher)).rejects.toMatchObject({ code: 'unavailable', message: 'place-search-down' });
    // And an answer that isn't places is no places.
    await expect(search({}, SAM, service(() => 'oops').fetcher)).resolves.toEqual({ places: [], near: null });
  });
});
