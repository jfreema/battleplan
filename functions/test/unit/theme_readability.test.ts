// The theme editor's server check (#83, owner's requests 2026-11-21: "put a
// protection in there that prevents text and background from being the
// same color", then "I only want to block colors that are nearly
// identical"): which colors over each Boot Camp Mix scheme sit on one that
// looks nearly the same, as the app draws it. No emulators needed.
import { describe, expect, it } from 'vitest';
import { campSchemeValues, deltaE, NEARLY_SAME, SaveCampThemeInput, unreadableCampParts } from '../../src/admin/themes.js';
import { CAMP_PALETTES, PLAIN_HEADER_SCHEMES } from '../../src/shared/constants.js';

describe('deltaE', () => {
  it('deltaE is the distance in CIE Lab, as the app has it', () => {
    expect(deltaE('#000000', '#FFFFFF')).toBeCloseTo(100, 1);
    expect(deltaE('#F45B5B', '#F45B5B')).toBe(0);
    // Near: Ice on white; far: cream on gold.
    expect(deltaE('#F2F6FF', '#FFFFFF')).toBeLessThan(NEARLY_SAME);
    expect(deltaE('#F4EAD0', '#FDD023')).toBeGreaterThan(NEARLY_SAME);
  });
});

describe('unreadableCampParts', () => {
  it('knows every Boot Camp Mix scheme, and each passes as it ships', () => {
    expect([...campSchemeValues].sort()).toEqual([
      'army', 'candypop', 'dark', 'darkarmy', 'deserttan', 'graphite', 'light', 'navy', 'purplegold', 'sky', 'sugarrush',
      'wildcat',
    ]);
    // Teal Wave (#105) and Tropic Blue (#106) left: neither can be edited.
    expect(unreadableCampParts('tealwave', {})).toEqual(['scheme']);
    expect(unreadableCampParts('tropicblue', {})).toEqual(['scheme']);
    for (const scheme of campSchemeValues) expect(unreadableCampParts(scheme, {})).toEqual([]);
  });

  it('lets games, send and alerts be any color that stands apart: coral on Black, gold on Geaux Tigahs', () => {
    expect(unreadableCampParts('dark', { red: '#F45B5B' })).toEqual([]);
    expect(unreadableCampParts('purplegold', { red: '#FDD023' })).toEqual([]);
  });

  it('refuses games, send and alerts nearly the color of the page or the panels', () => {
    const page = CAMP_PALETTES.army.page;
    expect(unreadableCampParts('army', { red: page })).toEqual(['red on page', 'red on panel']);
    // Sky Blue's panels are white on its sky-blue page.
    expect(unreadableCampParts('sky', { red: '#FFFFFE' })).toEqual(['red on panel']);
  });

  it('refuses text nearly the color of the page, tab bar, text boxes or panels', () => {
    expect(unreadableCampParts('dark', { page: CAMP_PALETTES.dark.text })).toEqual(['text on page']);
    expect(unreadableCampParts('light', { tabBar: '#1A1A1A' })).toEqual(['text on tabBar']);
    expect(unreadableCampParts('light', { panel: '#222222' })).toContain('panelText on panel');
    // Where an edit gives the panels a lettering of their own (as Tropic Blue
    // shipped until #106: white on its ocean-blue page, navy on its white
    // panels), text boxes are the camouflage's ground, where the page's
    // lettering has to read.
    const two = { page: '#0A7EAC', text: '#FFFFFF', tabBar: '#062A45', panelText: '#062033', camoGround: '#0A6E99' };
    expect(unreadableCampParts('sky', two)).toEqual([]);
    expect(unreadableCampParts('sky', { ...two, camoGround: '#FFFFFF' })).toEqual(
      expect.arrayContaining(['text on camoGround', 'headerLettering on camoGround']),
    );
    // With one lettering, they're the panels, whatever the camouflage is.
    expect(unreadableCampParts('sky', { camoGround: '#0B1531' })).toEqual([]);
  });

  it("checks the header's lettering against the page where the scheme's own header is plain (Royal & Yellow, #117)", () => {
    expect(PLAIN_HEADER_SCHEMES).toEqual(['candypop']);
    // Royal & Yellow's header is its page under its dots, so a page turned
    // white would leave its white header lettering on white.
    expect(unreadableCampParts('candypop', { page: '#FFFFFF', text: '#101010' })).toContain('headerLettering on page');
    expect(unreadableCampParts('candypop', { page: '#FFFFFF', text: '#101010', headerLettering: '#101010' })).not.toContain(
      'headerLettering on page',
    );
    // Elsewhere the header's lettering is on the camouflage, whatever the
    // page is: Sky Blue's is white too.
    expect(unreadableCampParts('sky', { page: '#FFFFFF' })).not.toContain('headerLettering on page');
  });

  it("refuses the tags' trim nearly the ink of their lettering, or the tab bar of the current tab", () => {
    expect(unreadableCampParts('dark', { mustard: '#050505' })).toEqual(['ink on mustard', 'mustard on tabBar']);
    expect(unreadableCampParts('army', { mustard: CAMP_PALETTES.army.tabBar })).toEqual(['mustard on tabBar']);
  });

  it('never refuses a pair the scheme ships with nearly the same', () => {
    // Black's ink is black on its near-black page, by design: its panels
    // stand off it on an olive shadow.
    expect(deltaE(CAMP_PALETTES.dark.ink, CAMP_PALETTES.dark.page)).toBeLessThan(NEARLY_SAME);
    expect(unreadableCampParts('dark', { shadow: '#000000' })).toEqual([]);
  });

  it('refuses an unknown scheme', () => {
    expect(unreadableCampParts('scoreboard', {})).toEqual(['scheme']);
  });

  it('takes a header background by name (#91)', () => {
    expect(SaveCampThemeInput.parse({ scheme: 'dark', colors: {}, header: 'halftone' }).header).toBe('halftone');
    expect(() => SaveCampThemeInput.parse({ scheme: 'dark', colors: {}, header: 'plaid' })).toThrow();
  });

  it('takes colors by token only, as #RRGGBB, upper-cased', () => {
    expect(SaveCampThemeInput.parse({ scheme: 'dark', colors: { red: '#f45b5b' } }).colors).toEqual({ red: '#F45B5B' });
    expect(() => SaveCampThemeInput.parse({ scheme: 'dark', colors: { accent: '#F45B5B' } })).toThrow();
    expect(() => SaveCampThemeInput.parse({ scheme: 'dark', colors: { red: 'red' } })).toThrow();
    expect(() => SaveCampThemeInput.parse({ scheme: 'scoreboard', colors: {} })).toThrow();
  });
});

