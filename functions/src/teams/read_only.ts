// Read-only members (SPEC TEAM-18, ARCH §6.2, D129; #218, the owner,
// 2026-12-24: "add a "read-only" role that can be assigned to a member of a
// team that lets them see the chat, events, and what regular members
// normally see but restrict it so they cant chat, they can't vote, they
// can't modify plays, they can't upload to media, and they can't claim a
// player."). It's a switch on a plain member, groupMembers.readOnly, set by
// the team's admins (updateGroupMember) and by nothing else. What it stops
// is checked where each thing is written: the rules' takesPart, and
// isReadOnly in shared/roles.ts for what the server writes. This file is
// what happens to the switch itself: when it ends, and what leaving does.
import { FieldValue, type DocumentReference, type DocumentSnapshot } from 'firebase-admin/firestore';
import { db } from '../shared/admin.js';
import { Collections } from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';

/**
 * What to write with a new role of admin or owner: Read-only ends, since
 * the people who run the team can't be read-only. Nothing for anyone who
 * wasn't. Left on it would do nothing (isReadOnly looks at the role), until
 * the day they went back to being a member.
 */
export function endReadOnly(member: FirebaseFirestore.DocumentData | undefined): { readOnly?: false } {
  return member?.readOnly === true ? { readOnly: false } : {};
}

/**
 * leftReadOnly/{groupId}_{uid}: someone left the team while read-only. A
 * membership goes when its person leaves, the switch with it, so without
 * this a read-only member with the team's link could leave, join again, and
 * post. Written here; read here and by refuseReadOnly (shared/roles.ts).
 * No client sees it.
 */
export function leftReadOnlyRef(groupId: string, uid: string): DocumentReference {
  return db().collection(Collections.leftReadOnly).doc(groupMemberId(groupId, uid));
}

/**
 * Takes someone off [groupId] by their own doing, keeping that they were
 * read-only if they were. One transaction, so Read-only turned on at that
 * moment is either seen here or refused for want of a membership, and the
 * record never stays behind for someone still on the team. Returns the
 * membership as it was, undefined when there was none. [check] may throw to
 * stop it.
 */
export async function leaveKeepingReadOnly(
  groupId: string,
  uid: string,
  check: (member: FirebaseFirestore.DocumentData) => void = () => undefined,
): Promise<FirebaseFirestore.DocumentData | undefined> {
  const ref = db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid));
  return db().runTransaction(async (tx) => {
    const member = (await tx.get(ref)).data();
    if (!member) return undefined;
    check(member);
    if (member.readOnly === true) {
      tx.set(leftReadOnlyRef(groupId, uid), { groupId, uid, leftAt: FieldValue.serverTimestamp() });
    }
    tx.delete(ref);
    return member;
  });
}

/**
 * What a new membership starts with, given [left], their leftReadOnly
 * record: read-only again if they left that way, until an admin turns it
 * off. Whoever makes the membership deletes the record with it.
 */
export function readOnlyMarkOf(left: DocumentSnapshot): { readOnly?: true } {
  return left.exists ? { readOnly: true } : {};
}

/** Forgets every team someone left while read-only, with their account (AUTH-10). */
export async function forgetReadOnly(uid: string): Promise<void> {
  const records = await db().collection(Collections.leftReadOnly).where('uid', '==', uid).get();
  await Promise.all(records.docs.map((d) => d.ref.delete()));
}
