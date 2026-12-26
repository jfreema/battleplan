// The dues tags for everyone (#176, owner's go 2026-12-07): each tag's
// words and color, and the days Due soon and Past due start, which super
// admins set in the Super Admin Panel's Dues tags. Kept in
// config/app.dueTags, which every signed-in app already reads live
// (ADMIN-7), apart from the platform settings: updateConfig merges its own
// fields, so a save from Platform settings, in any version of the app,
// never touches these. Apps from before #176 never read them.
//
// config/app.dueTags:
//   labels: { en: { pastDue: 'Late', ... } }   words by language, then tag
//   colors: { light: { pastDue: '#B91C1C' }, dark: { pastDue: '#FF6259' } }
//           each tag's face on the light schemes and on the dark ones
//           (owner, the same evening: "would it be a bad idea to have dark
//           and light color schemes separate to help avoid having pills
//           disappear?", then "yes, add it")
//   soonDays: 7       Due soon from this many days before (0: never)
//   pastDueDays: 10   Past due from this many days after
//           families are told on the first day of each (#231, DUES-7)
// Anything not there is as the app ships; all of it as the app ships takes
// the field away.
import { FieldValue } from 'firebase-admin/firestore';
import { z } from 'zod';
import { db } from '../shared/admin.js';
import { Collections, Limits, dueTagValues } from '../shared/constants.js';

/** A tag's words: trimmed, up to Limits.dueTagLabelMax, no line breaks or other control characters. Blank is the app's own. */
const Label = z
  .string()
  .trim()
  .max(Limits.dueTagLabelMax)
  .regex(/^[^\u0000-\u001F\u007F]*$/);

/** A tag's color, '#RRGGBB', kept upper-cased. */
const Hex = z
  .string()
  .regex(/^#[0-9A-Fa-f]{6}$/)
  .transform((s) => s.toUpperCase());

const ByTagColors = z.partialRecord(z.enum(dueTagValues), Hex);

export const SaveDueTagsInput = z.object({
  // By language ("en"), then tag. The app edits its own language's.
  labels: z
    .record(z.string().regex(/^[a-z]{2,3}$/), z.partialRecord(z.enum(dueTagValues), Label))
    .refine((byLanguage) => Object.keys(byLanguage).length <= Limits.dueTagLanguagesMax)
    .optional(),
  colors: z.object({ light: ByTagColors.optional(), dark: ByTagColors.optional() }).optional(),
  soonDays: z.number().int().min(0).max(Limits.dueSoonDaysMax),
  pastDueDays: z.number().int().min(1).max(Limits.duePastDueDaysMax),
});
export type SaveDueTagsInput = z.infer<typeof SaveDueTagsInput>;

type ByTag = Partial<Record<(typeof dueTagValues)[number], string>>;

/** config/app.dueTags as saved. */
export type DueTagsEntry = {
  labels?: Record<string, ByTag>;
  colors?: { light?: ByTag; dark?: ByTag };
  soonDays: number;
  pastDueDays: number;
};

/** [byTag] without its blank entries, or undefined when none is left. */
function filled(byTag: ByTag | undefined): ByTag | undefined {
  const kept = Object.fromEntries(Object.entries(byTag ?? {}).filter(([, v]) => typeof v === 'string' && v !== '')) as ByTag;
  return Object.keys(kept).length > 0 ? kept : undefined;
}

/**
 * The days Due soon and Past due start, from config/app's dueTags: as the
 * app ships them for anything that isn't a whole number in range, as the
 * app reads them (dueTagsFromConfig in due_tags.dart).
 */
export function dueTagDays(entry: unknown): { soonDays: number; pastDueDays: number } {
  const saved = (typeof entry === 'object' && entry !== null ? entry : {}) as Record<string, unknown>;
  const days = (v: unknown, min: number, max: number, shipped: number) =>
    typeof v === 'number' && Number.isInteger(v) && v >= min && v <= max ? v : shipped;
  return {
    soonDays: days(saved.soonDays, 0, Limits.dueSoonDaysMax, Limits.dueSoonDays),
    pastDueDays: days(saved.pastDueDays, 1, Limits.duePastDueDaysMax, Limits.duePastDueDays),
  };
}

/** The days in use now, for the notifications about a due's date (#231, dues/notices.ts). */
export async function readDueTagDays(): Promise<{ soonDays: number; pastDueDays: number }> {
  return dueTagDays((await db().collection(Collections.config).doc('app').get()).get('dueTags'));
}

/** What [input] saves: blank words and empty groups left out, or null when it's all as the app ships. */
export function dueTagsEntry(input: SaveDueTagsInput): DueTagsEntry | null {
  const labels = Object.fromEntries(
    Object.entries(input.labels ?? {})
      .map(([language, words]) => [language, filled(words)] as const)
      .filter(([, words]) => words !== undefined),
  ) as Record<string, ByTag>;
  const light = filled(input.colors?.light);
  const dark = filled(input.colors?.dark);
  const shippedDays = input.soonDays === Limits.dueSoonDays && input.pastDueDays === Limits.duePastDueDays;
  if (Object.keys(labels).length === 0 && light === undefined && dark === undefined && shippedDays) return null;
  return {
    ...(Object.keys(labels).length > 0 ? { labels } : {}),
    ...(light !== undefined || dark !== undefined
      ? { colors: { ...(light ? { light } : {}), ...(dark ? { dark } : {}) } }
      : {}),
    soonDays: input.soonDays,
    pastDueDays: input.pastDueDays,
  };
}

/**
 * Saves the dues tags in place of what was saved, or takes them away when
 * they're all as the app ships. The rest of config/app stays, and a fresh
 * project's is made. Returns them before and after, for the audit.
 */
export async function saveDueTags(input: SaveDueTagsInput): Promise<{
  before: DueTagsEntry | null;
  after: DueTagsEntry | null;
}> {
  const after = dueTagsEntry(input);
  const ref = db().collection(Collections.config).doc('app');
  return db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const before = (snap.get('dueTags') ?? null) as DueTagsEntry | null;
    if (after !== null) {
      // Replaced whole, so a tag put back as it ships goes.
      tx.set(ref, { dueTags: after, updatedAt: FieldValue.serverTimestamp() }, { mergeFields: ['dueTags', 'updatedAt'] });
    } else if (snap.exists) {
      tx.update(ref, { dueTags: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp() });
    }
    return { before, after };
  });
}
