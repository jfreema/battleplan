// Thin entry points for the dues domain (ARCH §6.4).
import { onCall } from '../shared/callable.js';
import { requireAuth } from '../shared/guards.js';
import { parse } from '../shared/validate.js';
import { setDuesAdmin as setAdmin, SetDuesAdminInput } from './admins.js';
import { createDue, DeleteDueInput, deleteDueAndCharges, dueTerms, editDue, SaveDueInput } from './service.js';

/**
 * Adds a due with a charge for each person on it, or, with a dueId, edits
 * one, copies its terms to every charge, keeping what each person paid
 * and what was waived for them (#175; an amount below those together is
 * refused), and adds a charge for each of
 * participantIds not on it yet (DUES-1, DUES-2): team admins, Dues Admins
 * (DUES-6), and super admins, on a team that isn't archived. With a requestId, a retried add
 * gets back the due it made (TEAM-1's pattern). Returns the due's ID.
 */
export const saveDue = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(SaveDueInput, request.data);
  const actor = { uid, superAdmin: request.auth?.token.superAdmin === true };
  const terms = dueTerms(input);
  if (input.dueId) {
    await editDue(input.groupId, input.dueId, terms, actor, input.participantIds ?? []);
    return { dueId: input.dueId };
  }
  return { dueId: await createDue(input.groupId, terms, input.participantIds ?? [], actor, input.requestId) };
});

/** Deletes a due and all its charges (DUES-1): team admins, Dues Admins, and super admins. */
export const deleteDue = onCall(async (request) => {
  const uid = requireAuth(request);
  const { dueId } = parse(DeleteDueInput, request.data);
  await deleteDueAndCharges(dueId, { uid, superAdmin: request.auth?.token.superAdmin === true });
  return { ok: true };
});

/**
 * Makes a member a Dues Admin, or stops them being one (DUES-6): the team's
 * owner only, on a team that isn't archived. Audited.
 */
export const setDuesAdmin = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(SetDuesAdminInput, request.data);
  await setAdmin(input.groupId, input.uid, input.on, {
    uid,
    superAdmin: request.auth?.token.superAdmin === true,
  });
  return { ok: true };
});
