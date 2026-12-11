// Dues Admins (SPEC DUES-6, the owner, 2026-12-10, ARCH D105): someone the
// team's owner lets run its dues without making them a team admin. They see
// who owes what, add, edit, and delete dues, record payments, and waive
// them, as admins do. Each is a record, duesAdmins/{groupId}_{uid}, written
// only here (setDuesAdmin, the owner's), read by that person, the owner,
// and super admins, so nothing on the team card or the roster says who
// they are. The rules' duesReader takes the record as it takes an admin.
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { audit } from '../audit/service.js';
import { db } from '../shared/admin.js';
import { Collections, ID_SEPARATOR } from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { requireOpenTeam, requireTeamOwner, roleOf, type OpenTeamOptions } from '../shared/roles.js';

/** Who's asking: their uid, and whether they're a super admin (§3). */
export interface Actor {
  uid: string;
  superAdmin: boolean;
}

/** A document ID that can go in a composite ID (ARCH §6.2). */
const docId = z
  .string()
  .min(1)
  .max(128)
  .refine((s) => !s.includes('/') && !s.includes(ID_SEPARATOR));

/** setDuesAdmin's input: the team, the member, and whether they're one. */
export const SetDuesAdminInput = z.object({
  groupId: docId,
  uid: docId,
  on: z.boolean(),
});
export type SetDuesAdminInput = z.infer<typeof SetDuesAdminInput>;

/** duesAdmins/{groupId}_{uid}: a Dues Admin's record (ARCH §6.2). */
export const duesAdminId = (groupId: string, uid: string) => groupMemberId(groupId, uid);

const records = () => db().collection(Collections.duesAdmins);

/** Whether [uid] has a Dues Admin record on [groupId]. */
export async function hasDuesAdminRecord(groupId: string, uid: string): Promise<boolean> {
  return (await records().doc(duesAdminId(groupId, uid)).get()).exists;
}

/**
 * Throws unless the caller runs [groupId]'s dues: a team admin or its
 * owner, a Dues Admin who's still on the team, or a super admin; and the
 * team takes the change (requireOpenTeam: not suspended, not archived
 * unless [options.allowArchived], never a direct conversation). The rules'
 * duesAdmin(g) is the same test.
 */
export async function requireDuesManager(
  groupId: string,
  uid: string,
  superAdmin: boolean,
  options: OpenTeamOptions = {},
): Promise<void> {
  if (!superAdmin) {
    const role = await roleOf(groupId, uid);
    const ok = role === 'owner' || role === 'admin' || (role !== null && (await hasDuesAdminRecord(groupId, uid)));
    if (!ok) throw new HttpsError('permission-denied', 'Team admins and Dues Admins only.');
  }
  await requireOpenTeam(groupId, superAdmin, options);
}

/**
 * Makes [uid] a Dues Admin of [groupId], or, with [on] false, stops them
 * being one (DUES-6). The team's owner only (super admins too, for
 * support), on a team that isn't archived. They must be on the team, and
 * not its owner, who runs the dues anyway. Audited.
 */
export async function setDuesAdmin(groupId: string, uid: string, on: boolean, actor: Actor): Promise<void> {
  await requireTeamOwner(groupId, actor.uid, actor.superAdmin);
  const role = await roleOf(groupId, uid);
  if (role === null) throw new HttpsError('not-found', 'not-a-member');
  if (role === 'owner') throw new HttpsError('invalid-argument', 'dues-owner');
  const ref = records().doc(duesAdminId(groupId, uid));
  const was = (await ref.get()).exists;
  if (was === on) return;
  if (on) {
    await ref.set({ groupId, uid, grantedBy: actor.uid, createdAt: FieldValue.serverTimestamp() });
  } else {
    await ref.delete();
  }
  await audit({
    actorId: actor.uid,
    action: 'setDuesAdmin',
    groupId,
    targetType: 'member',
    targetId: uid,
    before: { duesAdmin: was },
    after: { duesAdmin: on },
  });
}

/**
 * Takes [uid]'s Dues Admin record on [groupId] away: they left or were
 * removed (TEAM-8), or became its owner, who runs the dues anyway.
 */
export async function deleteDuesAdmin(groupId: string, uid: string): Promise<void> {
  await records().doc(duesAdminId(groupId, uid)).delete();
}

/** Takes a deleted account's Dues Admin records away, on every team (AUTH-10). */
export async function removeAccountFromDuesAdmins(uid: string): Promise<void> {
  const mine = await records().where('uid', '==', uid).get();
  const batch = db().batch();
  mine.docs.forEach((d) => batch.delete(d.ref));
  if (mine.size) await batch.commit();
}

/**
 * The Dues Admins who come along to a new season stay Dues Admins there
 * (TEAM-16): [uids] are the people copied. Returns the records to write,
 * by ID.
 */
export async function seasonDuesAdmins(
  fromGroupId: string,
  toGroupId: string,
  uids: Set<string>,
  actorUid: string,
): Promise<Map<string, Record<string, unknown>>> {
  const old = await records().where('groupId', '==', fromGroupId).get();
  const out = new Map<string, Record<string, unknown>>();
  for (const r of old.docs) {
    const uid = String(r.get('uid') ?? '');
    if (!uids.has(uid)) continue;
    out.set(duesAdminId(toGroupId, uid), {
      groupId: toGroupId,
      uid,
      grantedBy: actorUid,
      createdAt: FieldValue.serverTimestamp(),
    });
  }
  return out;
}
