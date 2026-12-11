// Thin entry points for the ledger domain (ARCH §6.4).
import { onCall } from '../shared/callable.js';
import { requireAuth } from '../shared/guards.js';
import { parse } from '../shared/validate.js';
import { setLedgerAccess as setAccess, SetLedgerAccessInput } from './service.js';

/**
 * Makes a member a treasurer at Read or Read and write, changes their
 * level, or takes it away (level null) (LEDGER-2, #182): the team's owner
 * only, on a team that isn't archived. Audited.
 */
export const setLedgerAccess = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(SetLedgerAccessInput, request.data);
  await setAccess(input.groupId, input.uid, input.level, {
    uid,
    superAdmin: request.auth?.token.superAdmin === true,
  });
  return { ok: true };
});
