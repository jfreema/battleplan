// The uploads kill switch's mark on teams (#206, ADMIN-20): while a super
// admin has uploads turned off, every team, basic group and conversation
// has groups.uploadsOff, which storage.rules check (they read only the
// team and the membership, so config/app itself is out of their reach).
// Functions only: no client rule lets anyone write it.
import { FieldValue } from 'firebase-admin/firestore';
import { db } from '../shared/admin.js';
import { forEachPage } from '../shared/batch.js';
import { Collections } from '../shared/constants.js';

/**
 * Puts groups.uploadsOff on every team, basic group and conversation
 * ([off]), or takes it off every one that has it. Returns how many it
 * changed.
 */
export async function markUploads(off: boolean): Promise<number> {
  let changed = 0;
  const groups = db().collection(Collections.groups);
  if (off) {
    await forEachPage(groups.select('uploadsOff'), (batch, team) => {
      if (team.get('uploadsOff') === true) return;
      batch.update(team.ref, { uploadsOff: true });
      changed++;
    });
  } else {
    await forEachPage(groups.where('uploadsOff', '==', true).select(), (batch, team) => {
      batch.update(team.ref, { uploadsOff: FieldValue.delete() });
      changed++;
    });
  }
  return changed;
}

/**
 * Marks [groupId], just made, when uploads are off ([off]), so a team made
 * while the switch is on is closed to uploads like the rest.
 */
export async function markNewGroup(groupId: string, off: boolean): Promise<void> {
  if (off) await db().collection(Collections.groups).doc(groupId).update({ uploadsOff: true });
}
