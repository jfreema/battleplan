// Place search (SPEC SCHED-3, #140; ARCH §6.16): what's asked of the search
// service, and how its places read in the app. Who may search and how
// often is in test/emulator/places.test.ts.
import { describe, expect, it } from 'vitest';
import { photonUrl, placeFrom, placesFrom } from '../../src/places/photon.js';
import { SearchPlacesInput } from '../../src/places/service.js';
import { Limits } from '../../src/shared/constants.js';

/** One of the service's places, as it sends them. */
const feature = (properties: object, at: unknown = [-91.1179, 30.3963]) => ({
  type: 'Feature',
  geometry: { type: 'Point', coordinates: at },
  properties,
});

const park = feature({
  name: 'Perkins Road Community Park',
  housenumber: '7122',
  street: 'Perkins Road',
  city: 'Baton Rouge',
  state: 'Louisiana',
  postcode: '70808',
  country: 'United States',
  countrycode: 'US',
  type: 'other',
});

describe('what the search service is asked', () => {
  it('for a few places by name: venues and addresses, not streets or towns', () => {
    const url = new URL(photonUrl('city park', null, 8));
    expect(url.origin + url.pathname).toBe('https://photon.komoot.io/api/');
    expect(url.searchParams.get('q')).toBe('city park');
    expect(url.searchParams.get('limit')).toBe('8');
    expect(url.searchParams.get('lang')).toBe('en');
    expect(url.searchParams.getAll('layer')).toEqual(['house', 'other']);
    // Nowhere to lean toward.
    expect(url.searchParams.has('lat')).toBe(false);
    expect(url.searchParams.has('lon')).toBe(false);
  });

  it('to look near a point first, to about a tenth of a mile', () => {
    const url = new URL(photonUrl('city park', { lat: 30.396312345, lng: -91.117987654 }, 8));
    expect(url.searchParams.get('lat')).toBe('30.3963');
    expect(url.searchParams.get('lon')).toBe('-91.1180');
    expect(url.searchParams.get('zoom')).toBe('10');
    expect(url.searchParams.get('location_bias_scale')).toBe('0.5');
  });

  it('with what was typed kept as typed, whatever is in it', () => {
    const url = photonUrl('St. Mary\'s & "The Rec" #2', null, 1);
    expect(new URL(url).searchParams.get('q')).toBe('St. Mary\'s & "The Rec" #2');
  });
});

describe('a place as the app shows and saves it', () => {
  it('has its name, its address on one line as mail is addressed, and where it is', () => {
    expect(placeFrom(park)).toEqual({
      name: 'Perkins Road Community Park',
      address: '7122 Perkins Road, Baton Rouge, LA 70808',
      lat: 30.3963,
      lng: -91.1179,
    });
  });

  it('has whatever parts of an address the map has', () => {
    // A park with no number; a field known only by its parish.
    expect(placeFrom(feature({ name: 'Central High School', street: 'Wax Road', city: 'Central', state: 'Louisiana', postcode: '70739', countrycode: 'US' }))?.address).toBe(
      'Wax Road, Central, LA 70739',
    );
    expect(placeFrom(feature({ name: 'Soccer Complex', county: 'Ascension Parish', state: 'Louisiana', countrycode: 'US' }))?.address).toBe(
      'Ascension Parish, LA',
    );
    expect(placeFrom(feature({ name: 'The Field' }))).toMatchObject({ name: 'The Field', address: '' });
    // A neighborhood stands in for a town the map doesn't give.
    expect(placeFrom(feature({ name: 'Rec Center', locality: 'Westchester', state: 'Louisiana', countrycode: 'US' }))?.address).toBe('Westchester, LA');
  });

  it("is named by its street line when it has no name: an address someone typed", () => {
    expect(placeFrom(feature({ housenumber: '14024', street: 'Highland Road', city: 'Baton Rouge', state: 'Louisiana', postcode: '70810', countrycode: 'US' }))).toMatchObject({
      name: '14024 Highland Road',
      address: '14024 Highland Road, Baton Rouge, LA 70810',
    });
  });

  it("has a Canadian province's letters, and the country anywhere else", () => {
    expect(placeFrom(feature({ name: 'Lamport Stadium', housenumber: '1151', street: 'King Street West', city: 'Toronto', state: 'Ontario', postcode: 'M6K 3C5', country: 'Canada', countrycode: 'CA' }))?.address).toBe(
      '1151 King Street West, Toronto, ON M6K 3C5',
    );
    expect(placeFrom(feature({ name: 'City Park', city: 'Budapest', country: 'Hungary', countrycode: 'HU' }))?.address).toBe('Budapest, Hungary');
    // A state the list doesn't know stays as the map writes it.
    expect(placeFrom(feature({ name: 'Plaza', city: 'Hagåtña', state: 'Guam', countrycode: 'US' }))?.address).toBe('Hagåtña, Guam');
  });

  it('is tidied and kept to the lengths an event takes', () => {
    const long = placeFrom(feature({ name: `  Big \n Park ${'x'.repeat(200)}`, street: 'y'.repeat(300) }))!;
    expect(long.name.startsWith('Big Park x')).toBe(true);
    expect(long.name).toHaveLength(Limits.locationNameMax);
    expect(long.address).toHaveLength(Limits.locationAddressMax);
  });

  it('is left out with nothing to call it, or nowhere to be', () => {
    expect(placeFrom(feature({ city: 'Baton Rouge', state: 'Louisiana' }))).toBeNull();
    for (const at of [null, [], [-91.1], ['-91.1', '30.4'], [-191, 30.4], [-91.1, 95], [Number.NaN, 30.4]]) {
      expect(placeFrom(feature({ name: 'Park' }, at))).toBeNull();
    }
    for (const junk of [null, undefined, 'park', 7, {}, { properties: { name: 'Park' } }]) {
      expect(placeFrom(junk)).toBeNull();
    }
  });
});

describe("the service's answer", () => {
  it('is its places in its order, each once whatever its capitals', () => {
    const body = {
      features: [
        park,
        feature({ name: 'PERKINS ROAD COMMUNITY PARK', housenumber: '7122', street: 'perkins road', city: 'Baton Rouge', state: 'Louisiana', postcode: '70808', countrycode: 'US' }),
        feature({ city: 'Nameless' }),
        feature({ name: 'YMCA', housenumber: '8382', street: 'Perkins Road', city: 'Baton Rouge', state: 'Louisiana', postcode: '70836', countrycode: 'US' }, [-91.09, 30.38]),
      ],
    };
    expect(placesFrom(body).map((p) => p.name)).toEqual(['Perkins Road Community Park', 'YMCA']);
  });

  it('is no places when it is anything else', () => {
    for (const body of [null, undefined, 'error', {}, { features: 'none' }, { features: [] }]) {
      expect(placesFrom(body)).toEqual([]);
    }
  });
});

describe('searchPlaces input', () => {
  const ok = (data: object) => SearchPlacesInput.safeParse({ groupId: 'teamA', query: 'park', ...data }).success;

  it('takes what was typed, trimmed, from three letters to a place name\'s length', () => {
    expect(SearchPlacesInput.parse({ groupId: 'teamA', query: '  city park ' }).query).toBe('city park');
    expect(ok({ query: 'ab' })).toBe(false);
    expect(ok({ query: ' ab ' })).toBe(false);
    expect(ok({ query: 'abc' })).toBe(true);
    expect(ok({ query: 'x'.repeat(Limits.locationNameMax) })).toBe(true);
    expect(ok({ query: 'x'.repeat(Limits.locationNameMax + 1) })).toBe(false);
    expect(ok({ query: 7 })).toBe(false);
  });

  it('takes a point on the map, or an address, to look near', () => {
    expect(ok({ near: { lat: 30.4, lng: -91.1 } })).toBe(true);
    expect(ok({ near: null, nearText: '7122 Perkins Road, Baton Rouge, LA 70808' })).toBe(true);
    for (const near of [{ lat: 91, lng: 0 }, { lat: 0, lng: -181 }, { lat: '30', lng: -91 }, { lat: 30 }]) {
      expect(ok({ near })).toBe(false);
    }
    expect(ok({ nearText: 'x'.repeat(Limits.locationAddressMax + 1) })).toBe(false);
  });

  it('needs a team, by an ID that can be one', () => {
    for (const groupId of ['', 'a/b', 'a_b', 'x'.repeat(129), undefined]) {
      expect(ok({ groupId })).toBe(false);
    }
  });
});
