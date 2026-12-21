// Tags a super admin puts on teams and people to sort them by (#203,
// ADMIN-2, ADMIN-4): short words like "test" or "school", kept apart from
// the team and the profile in `teamTags/{groupId}` and `userTags/{uid}`,
// which the rules let nobody read or write, since a team's people read its
// document and everyone reads their own profile. Only the admin callable
// reads and writes them; the lists filter and sort by them.
//
// A tag keeps the case it was typed in, and is matched without it: each
// document has `tags` as typed and `keys`, the same lowercased, which the
// filter queries (array-contains, a single-field index).
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';

/** Whose tags: a team's or a person's. */
export type TagKind = 'team' | 'user';
export const tagKindValues = ['team', 'user'] as const;

/** The longest tag, after its spaces are tidied. */
export const TAG_LENGTH_MAX = Limits.adminTagLengthMax;
/** The most tags one team or person has. */
export const TAGS_PER_ITEM_MAX = Limits.adminTagsPerItemMax;
/** The most teams or people one call tags at once. */
export const TAG_TARGETS_MAX = Limits.adminTagTargetsMax;
/**
 * The most tagged teams (or people) a list reads to sort and filter by
 * them. Only tagged ones have a document, so this is far more than are.
 */
export const TAGGED_MAX = 5000;

/** The tag collection for [kind]. */
export function tagCollection(kind: TagKind): string {
  return kind === 'team' ? Collections.teamTags : Collections.userTags;
}

/**
 * [text] as a tag: trimmed, each run of spaces one space, and null when
 * that's blank, longer than TAG_LENGTH_MAX, or holds a control character.
 */
export function normalizeTag(text: string): string | null {
  const tag = text.replace(/\s+/g, ' ').trim();
  if (!tag || [...tag].length > TAG_LENGTH_MAX || /\p{Cc}/u.test(tag)) return null;
  return tag;
}

/** How a tag is matched: lowercased. */
export function tagKey(tag: string): string {
  return tag.toLowerCase();
}

/**
 * [current] with [remove] taken off and [add] put on, matched without
 * case, A to Z. A tag already there keeps its spelling. More than
 * TAGS_PER_ITEM_MAX throws `too-many-tags`.
 */
export function mergeTags(current: readonly string[], add: readonly string[], remove: readonly string[]): string[] {
  const gone = new Set(remove.map(tagKey));
  const out = new Map<string, string>();
  for (const tag of current) if (!gone.has(tagKey(tag))) out.set(tagKey(tag), tag);
  for (const tag of add) if (!out.has(tagKey(tag))) out.set(tagKey(tag), tag);
  if (out.size > TAGS_PER_ITEM_MAX) throw new HttpsError('failed-precondition', 'too-many-tags');
  return [...out.entries()].sort(([a], [b]) => a.localeCompare(b)).map(([, tag]) => tag);
}

/** The tags in a tag document, as typed; none for a missing one. */
export function tagsIn(data: FirebaseFirestore.DocumentData | undefined): string[] {
  const tags = data?.tags;
  return Array.isArray(tags) ? tags.filter((t): t is string => typeof t === 'string' && t !== '') : [];
}

/** Every tagged team (or person) of [kind], by ID, up to TAGGED_MAX. */
export async function allTags(kind: TagKind): Promise<Map<string, string[]>> {
  const snap = await db().collection(tagCollection(kind)).limit(TAGGED_MAX).get();
  return new Map(snap.docs.map((d) => [d.id, tagsIn(d.data())]));
}

/** The IDs of the teams (or people) of [kind] tagged [tag], matched without case. */
export async function taggedIds(kind: TagKind, tag: string): Promise<string[]> {
  const snap = await db()
    .collection(tagCollection(kind))
    .where('keys', 'array-contains', tagKey(tag))
    .limit(TAGGED_MAX)
    .get();
  return snap.docs.map((d) => d.id);
}

/** The tags of one team or person. */
export async function tagsOf(kind: TagKind, id: string): Promise<string[]> {
  return tagsIn((await db().collection(tagCollection(kind)).doc(id).get()).data());
}

/** Each tag in use for [kind], with how many teams (or people) have it, A to Z. */
export async function listTags(kind: TagKind): Promise<{ tag: string; count: number }[]> {
  const counts = new Map<string, { tag: string; count: number }>();
  for (const tags of (await allTags(kind)).values()) {
    for (const tag of tags) {
      const seen = counts.get(tagKey(tag));
      if (seen) seen.count++;
      else counts.set(tagKey(tag), { tag, count: 1 });
    }
  }
  return [...counts.entries()].sort(([a], [b]) => a.localeCompare(b)).map(([, v]) => v);
}

/**
 * Puts [add] on and takes [remove] off each of [ids] (#203): teams (not
 * direct conversations) or people, every one of which must exist
 * (`not-found`). One with no tags left has its document deleted. Returns
 * each one whose tags changed, with them before and after, for the audit
 * log.
 */
export async function editTags(
  kind: TagKind,
  ids: readonly string[],
  add: readonly string[],
  remove: readonly string[],
  actorUid: string,
): Promise<{ id: string; before: string[]; after: string[] }[]> {
  const unique = [...new Set(ids)];
  const owners = await db().getAll(
    ...unique.map((id) => db().collection(kind === 'team' ? Collections.groups : Collections.users).doc(id)),
  );
  if (owners.some((d) => !d.exists || (kind === 'team' && d.get('kind') === 'direct'))) {
    throw new HttpsError('not-found', kind === 'team' ? 'No such team.' : 'No such user.');
  }
  const refs = unique.map((id) => db().collection(tagCollection(kind)).doc(id));
  return db().runTransaction(async (tx) => {
    const docs = await tx.getAll(...refs);
    const changed: { id: string; before: string[]; after: string[] }[] = [];
    docs.forEach((doc, i) => {
      const before = tagsIn(doc.data());
      const after = mergeTags(before, add, remove);
      if (before.join('\n') === after.join('\n')) return;
      if (after.length) {
        tx.set(refs[i], {
          tags: after,
          keys: after.map(tagKey),
          updatedAt: FieldValue.serverTimestamp(),
          updatedBy: actorUid,
        });
      } else {
        tx.delete(refs[i]);
      }
      changed.push({ id: doc.id, before, after });
    });
    return changed;
  });
}
