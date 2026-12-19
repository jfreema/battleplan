// Who runs BattlePlan: the super admins, for the emails (SAFE-4, ADMIN-9)
// and the in-app notifications (ADMIN-14) that go to them. On its own, so
// both can read it without importing each other.
import { auth, db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';

/**
 * The super admins who hold the claim in Auth now and aren't disabled, with
 * their sign-in email ('' when they have none). users.superAdmin only finds
 * the candidates, as in wouldLeaveNoSuperAdmin, so a stale flag never gets
 * anything.
 */
export async function superAdminAccounts(): Promise<{ uid: string; email: string }[]> {
  const flagged = await db()
    .collection(Collections.users)
    .where('superAdmin', '==', true)
    .select()
    .limit(Limits.queryLimitMax)
    .get();
  const accounts: { uid: string; email: string }[] = [];
  const ids = flagged.docs.map((d) => d.id);
  for (let i = 0; i < ids.length; i += 100) {
    const result = await auth().getUsers(ids.slice(i, i + 100).map((uid) => ({ uid })));
    for (const u of result.users) {
      if (u.customClaims?.superAdmin === true && !u.disabled) accounts.push({ uid: u.uid, email: u.email ?? '' });
    }
  }
  return accounts;
}
