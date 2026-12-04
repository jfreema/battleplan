// The theme editor's saves (#88, owner's request 2026-11-22: "can you put
// the theme editor back in? only available to super admins, of course."),
// and the check that refuses a color nearly the same as what it's drawn on
// (#83, owner's requests 2026-11-21: "a protection in there that prevents
// text and background from being the same color", then "I only want to
// block colors that are nearly identical"), as the editor does before it
// sends one. The first editor's saves, config/app.themes (#82), went with
// #54: the app hasn't had their screens since Boot Camp Mix (#85), and still
// reads what was saved there.
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { db } from '../shared/admin.js';
import {
  CAMP_PALETTES,
  CAMP_SEE_THROUGH_OVER,
  CAMP_THEME_KEYS,
  PLAIN_HEADER_SCHEMES,
  type CampColor,
  Collections,
  Limits,
  campColorValues,
  headerStyleValues,
} from '../shared/constants.js';

// ---- Nearly the same colors (#83) ----------------------------------------

/** sRGB channel i of '#RRGGBB', linear, as the app's ColorMath has it. */
function linear(hex: string, i: number): number {
  const c = parseInt(hex.slice(i, i + 2), 16) / 255;
  return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

/** '#RRGGBB' in CIE Lab (D65), with the app's ColorMath constants. */
function lab(hex: string): [number, number, number] {
  const [r, g, b] = [linear(hex, 1), linear(hex, 3), linear(hex, 5)];
  const x = 0.4124 * r + 0.3576 * g + 0.1805 * b;
  const y = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  const z = 0.0193 * r + 0.1192 * g + 0.9505 * b;
  const epsilon = 216 / 24389;
  const kappa = 24389 / 27;
  const f = (t: number) => (t > epsilon ? Math.cbrt(t) : (kappa * t + 16) / 116);
  const [fx, fy, fz] = [f(x / 0.95047), f(y), f(z / 1.08883)];
  return [116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)];
}

/** How different two '#RRGGBB' colors look: CIE76 ΔE, the app's ColorMath.deltaE. */
export function deltaE(a: string, b: string): number {
  const [x, y] = [lab(a), lab(b)];
  return Math.hypot(x[0] - y[0], x[1] - y[1], x[2] - y[2]);
}

/** Under this ΔE two colors look nearly the same: the app's nearlySame. */
export const NEARLY_SAME = 15;

// ---- Boot Camp Mix (#88) -------------------------------------------------
//
// Every color a scheme is drawn from, games, send and alerts too, in
// config/app.campThemes under the scheme's value, token by token.

/** The Boot Camp Mix schemes the editor changes. */
export const campSchemeValues = Object.keys(CAMP_PALETTES) as [string, ...string[]];

/**
 * The key config/app.campThemes keeps [scheme]'s entry under: its stored
 * value, or a key of its own (#151). Noir and Nightfall took Black's and
 * Graphite's stored values, dark and graphite, so theirs are under noir and
 * nightfall. What was saved for Black and Graphite stays under dark and
 * graphite for the apps from before, which still draw those two and read
 * their entries there; this server never reads or writes them again.
 */
export function campThemeKey(scheme: string): string {
  return CAMP_THEME_KEYS[scheme] ?? scheme;
}

/** A scheme's changed colors, by token, as '#RRGGBB'. */
export type CampColors = Partial<Record<CampColor, string>>;

/** A scheme's see-through colors (#135): percent opaque, 50 to 99, by token. */
export type CampOpacity = Partial<Record<CampColor, number>>;

/**
 * A scheme's entry in config/app.campThemes: its colors, its header
 * background (#91) unless camouflage, `sprinkles: false` when its headers
 * have no candy sprinkles (#98's; on unless turned off), and the colors
 * made see-through (#135) under `opacity`, solid unless there.
 */
export type CampThemeEntry = CampColors & { header?: string; sprinkles?: false; opacity?: CampOpacity };

/** The colors the theme editor can make see-through (#135). */
export const campSeeThroughValues = Object.keys(CAMP_SEE_THROUGH_OVER) as [string, ...string[]];

export const SaveCampThemeInput = z.object({
  scheme: z.enum(campSchemeValues),
  colors: z.partialRecord(
    z.enum(campColorValues),
    z
      .string()
      .regex(/^#[0-9A-Fa-f]{6}$/)
      .transform((s) => s.toUpperCase()),
  ),
  // The header's background (#91); camouflage, as every scheme ships, when absent.
  header: z.enum(headerStyleValues).optional(),
  // Whether the headers have the candy sprinkles (#98); on when absent, as the
  // schemes that have them ship. Noir and Nightfall never have them (#151),
  // whatever is saved, and their editor has no switch.
  sprinkles: z.boolean().optional(),
  // How solid each see-through color is (#135), in percent: 100, solid as
  // every scheme ships, when absent. Only the colors with nothing written
  // on them in the same color: never text, icons or the page.
  opacity: z
    .partialRecord(z.enum(campSeeThroughValues), z.number().int().min(Limits.campOpacityMinPercent).max(100))
    .optional(),
});
export type SaveCampThemeInput = z.infer<typeof SaveCampThemeInput>;

export const ResetCampThemeInput = z.object({ scheme: z.enum(campSchemeValues) });

/**
 * Saves the colors changed in a Boot Camp Mix scheme, its header
 * background (#91), and whether its headers have sprinkles, in place of
 * what was saved for it, or refuses with `unreadable-theme` when a color
 * would be nearly the same as what it sits on. No colors, the camouflage
 * and the sprinkles on puts it back as it ships. Returns the entry before
 * and after, for the audit.
 */
export async function saveCampTheme(input: SaveCampThemeInput): Promise<{
  before: CampThemeEntry | null;
  after: CampThemeEntry | null;
}> {
  const { scheme } = input;
  const colors = input.colors as CampColors;
  const header = input.header !== undefined && input.header !== 'camo' ? input.header : undefined;
  // Only turned off is kept: on is how the schemes that have them ship.
  const noSprinkles = input.sprinkles === false;
  // Only see-through is kept: solid is how every scheme ships.
  const opacity = Object.fromEntries(
    Object.entries(input.opacity ?? {}).filter(([, percent]) => percent !== undefined && percent < 100),
  ) as CampOpacity;
  const seeThrough = Object.keys(opacity).length > 0;
  const unreadable = unreadableCampParts(scheme, colors, opacity);
  if (unreadable.length > 0) {
    throw new HttpsError('failed-precondition', 'Some of those colors are nearly the same as what they sit on.', {
      reason: 'unreadable-theme',
      parts: unreadable,
    });
  }
  if (Object.keys(colors).length === 0 && header === undefined && !noSprinkles && !seeThrough) {
    const { before } = await resetCampTheme(scheme);
    return { before, after: null };
  }
  const entry: CampThemeEntry = {
    ...colors,
    ...(header === undefined ? {} : { header }),
    ...(noSprinkles ? { sprinkles: false as const } : {}),
    ...(seeThrough ? { opacity } : {}),
  };
  const ref = db().collection(Collections.config).doc('app');
  // Under the scheme's own key where it has one (#151).
  const key = campThemeKey(scheme);
  return db().runTransaction(async (tx) => {
    const before = (((await tx.get(ref)).get('campThemes') ?? {}) as Record<string, CampThemeEntry | undefined>)[key] ?? null;
    // The scheme's entry replaced whole, so a color put back to the
    // original goes; the other schemes and settings stay, and a fresh
    // project's config/app is made.
    tx.set(
      ref,
      { campThemes: { [key]: entry }, updatedAt: FieldValue.serverTimestamp() },
      { mergeFields: [`campThemes.${key}`, 'updatedAt'] },
    );
    return { before, after: entry };
  });
}

/**
 * Puts a Boot Camp Mix scheme back as it ships. Returns the entry before.
 * Noir's and Nightfall's are under their own keys (#151): what was saved for
 * Black and Graphite under dark and graphite stays, for the apps from before.
 */
export async function resetCampTheme(scheme: string): Promise<{ before: CampThemeEntry | null }> {
  const ref = db().collection(Collections.config).doc('app');
  const key = campThemeKey(scheme);
  const snap = await ref.get();
  const before = ((snap.get('campThemes') ?? {}) as Record<string, CampThemeEntry | undefined>)[key] ?? null;
  if (snap.exists) {
    await ref.update({ [`campThemes.${key}`]: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp() });
  }
  return { before };
}

// ---- Custom colors (#128) -----------------------------------------------

// Each scheme's twelve custom colors (owner's request 2026-11-29: "in the
// themes editor - add a custom colors panel for each theme with 12 color
// slots that can each be customized"), in config/app.campCustomColors
// under the scheme's value: a list of Limits.campCustomColorSlots, each
// '#RRGGBB' or null for an empty slot. They're colors to pick from in the
// editor, never drawn by themselves, so they're kept apart from the
// scheme's look in campThemes: putting a scheme back as it ships keeps
// them, and apps from before never see them.

export const SaveCampCustomColorsInput = z.object({
  scheme: z.enum(campSchemeValues),
  colors: z
    .array(
      z
        .string()
        .regex(/^#[0-9A-Fa-f]{6}$/)
        .transform((s) => s.toUpperCase())
        .nullable(),
    )
    .length(Limits.campCustomColorSlots),
});
export type SaveCampCustomColorsInput = z.infer<typeof SaveCampCustomColorsInput>;

/** A scheme's custom colors as saved: '#RRGGBB' or null, slot by slot. */
export type CampCustomColors = (string | null)[];

/**
 * Saves a Boot Camp Mix scheme's custom colors in place of what was saved;
 * all twelve empty takes its entry away. Returns the entry before and
 * after, for the audit.
 */
export async function saveCampCustomColors(input: SaveCampCustomColorsInput): Promise<{
  before: CampCustomColors | null;
  after: CampCustomColors | null;
}> {
  const { scheme, colors } = input;
  const after = colors.some((c) => c !== null) ? colors : null;
  const ref = db().collection(Collections.config).doc('app');
  return db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const before = (((snap.get('campCustomColors') ?? {}) as Record<string, CampCustomColors | undefined>)[scheme] ?? null);
    if (after !== null) {
      // The scheme's slots replaced whole; the other schemes and settings
      // stay, and a fresh project's config/app is made.
      tx.set(
        ref,
        { campCustomColors: { [scheme]: after }, updatedAt: FieldValue.serverTimestamp() },
        { mergeFields: [`campCustomColors.${scheme}`, 'updatedAt'] },
      );
    } else if (snap.exists) {
      tx.update(ref, { [`campCustomColors.${scheme}`]: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp() });
    }
    return { before, after };
  });
}

/**
 * [palette] as it looks with [opacity] (#135): each see-through color drawn
 * as that much of it over what shows through it (CAMP_SEE_THROUGH_OVER, in
 * order, so a row over a see-through panel is over the panel as it looks),
 * as the app's CampPalette.seeThrough does, channel by channel in sRGB.
 */
export function seeThrough(palette: Record<CampColor, string>, opacity: CampOpacity): Record<CampColor, string> {
  const out = { ...palette };
  for (const [color, under] of Object.entries(CAMP_SEE_THROUGH_OVER) as [CampColor, CampColor][]) {
    const percent = opacity[color];
    if (percent === undefined || percent >= 100) continue;
    const a = percent / 100;
    const channel = (hex: string, i: number) => parseInt(hex.slice(i, i + 2), 16);
    const mixed = [1, 3, 5].map((i) => Math.round(channel(out[color], i) * a + channel(out[under], i) * (1 - a)));
    out[color] = `#${mixed.map((v) => v.toString(16).padStart(2, '0')).join('').toUpperCase()}`;
  }
  return out;
}

/**
 * Where [colors] over the Boot Camp Mix scheme [scheme] would put a color
 * on one nearly the same as it, as "fg on bg"; none when there's nowhere.
 * The pairs are the app's campPairs: the text on the page, the tab bar and
 * text boxes (Candy Pop's are the camouflage's ground, where its page's
 * white reads), the panels' text on them, the header's lettering on the
 * camouflage, the tags' ink lettering on the trim, the current tab's trim
 * on the tab bar, games, send and alerts on the page and on panels, your
 * messages on the page, and, in a scheme whose own header is plain (True
 * Royal, #117; Noir and Nightfall, #151), the header's lettering on the
 * page, which is what it sits on there. Never refused for what the scheme
 * ships with.
 */
export function unreadableCampParts(scheme: string, colors: CampColors, opacity: CampOpacity = {}): string[] {
  const base = CAMP_PALETTES[scheme];
  if (base === undefined) return ['scheme'];
  const themed = seeThrough({ ...base, ...colors }, opacity);
  const pairs = (p: Record<CampColor, string>): [CampColor, CampColor][] => [
    ['text', 'page'],
    ['text', 'tabBar'],
    ['text', p.panelText !== p.text ? 'camoGround' : 'panel'],
    ['panelText', 'panel'],
    ['headerLettering', 'camoGround'],
    ['ink', 'mustard'],
    ['mustard', 'tabBar'],
    ['red', 'page'],
    ['red', 'panel'],
    ['balloon', 'page'],
    ...(PLAIN_HEADER_SCHEMES.includes(scheme) ? ([['headerLettering', 'page']] as [CampColor, CampColor][]) : []),
  ];
  const before = pairs(base);
  return pairs(themed)
    .filter(([fg, bg], i) => {
      const [shippedFg, shippedBg] = before[i];
      return deltaE(themed[fg], themed[bg]) < NEARLY_SAME && deltaE(base[shippedFg], base[shippedBg]) >= NEARLY_SAME;
    })
    .map(([fg, bg]) => `${fg} on ${bg}`);
}

