// The coaches' plans for practices and games (SCHED-17, #216): a
// practice's activities, or a game's lineup, and notes, one for each event
// under the event's own ID. The app writes them directly under the rules,
// which let only the team's coaches and admins, and super admins, see
// them; Functions delete them with their event (deleted by hand, by
// saveEventSeries, or with the team).
import type { DocumentData } from 'firebase-admin/firestore';
import { chunk } from '../notify/service.js';
import { db } from '../shared/admin.js';
import { forEachPage } from '../shared/batch.js';
import { Collections } from '../shared/constants.js';

const plansOf = (eventIds: string[]) => db().collection(Collections.eventPlans).where('eventId', 'in', eventIds);

/** Deletes the plans of [eventIds] (the events were deleted). Returns how many went. */
export async function deleteEventPlans(eventIds: string[]): Promise<number> {
  let total = 0;
  // A query takes up to 30 values for 'in'.
  for (const part of chunk(eventIds, 30)) total += await forEachPage(plansOf(part), (b, d) => b.delete(d.ref));
  return total;
}

/**
 * How many of [eventIds] have a plan with something in it, for
 * saveEventSeries' confirmation. One a coach emptied is kept with nothing in
 * it (the app deletes none), and counts as none, as it does in the app.
 */
export async function countEventPlans(eventIds: string[]): Promise<number> {
  let total = 0;
  for (const part of chunk(eventIds, 30)) {
    const plans = await plansOf(part).select('activities', 'lineup', 'notes').get();
    total += plans.docs.filter((d) => ['activities', 'lineup', 'notes'].some((key) => d.get(key)?.length > 0)).length;
  }
  return total;
}

/**
 * Whether [member], a groupMembers document, may know of the team's plans,
 * as the rules' planReader has it: its admins, and a member its admins
 * marked Coach. Super admins may too; whoever asks for one checks that.
 */
export function seesPlans(member: DocumentData | undefined): boolean {
  return member?.role === 'owner' || member?.role === 'admin' || (member !== undefined && member.coach === true);
}
