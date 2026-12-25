// Thin entry points for the polls domain (ARCH §6.4).
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { audit } from '../audit/service.js';
import { db } from '../shared/admin.js';
import { onCall } from '../shared/callable.js';
import { Collections } from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { requireAuth } from '../shared/guards.js';
import { isReadOnly, readOnlyRefusal, requireOpenTeam } from '../shared/roles.js';
import { parse } from '../shared/validate.js';
import { closePollNow, setPlayerVotes, tellVotesReplaced } from './service.js';

/**
 * Closes a poll early (POLL-4): its creator, a team admin, or a super
 * admin. Voters get "Poll closed" with the result. An admin closing someone
 * else's poll goes in the audit log.
 */
export const closePoll = onCall(async (request) => {
  const uid = requireAuth(request);
  const { pollId } = parse(z.object({ pollId: z.string().min(1).max(64) }), request.data);
  const poll = await db().collection(Collections.polls).doc(pollId).get();
  if (!poll.exists) throw new HttpsError('not-found', 'poll-not-found');
  if (poll.get('closedAt')) return { ok: true };
  const groupId = poll.get('groupId') as string;
  const member = await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).get();
  const isCreator = poll.get('createdBy') === uid && member.exists;
  const superAdmin = request.auth?.token.superAdmin === true;
  const isAdmin = member.exists && ['owner', 'admin'].includes(member.get('role') as string);
  if (!isCreator && !isAdmin && !superAdmin) {
    throw new HttpsError('permission-denied', 'Only the poll creator or a team admin can close it.');
  }
  // Made read-only since they made it (#218): an admin closes it now.
  if (isReadOnly(member.data()) && !superAdmin) throw readOnlyRefusal();
  // A suspended team is closed to everyone on it but super admins, and an
  // archived one is read-only (§3, TEAM-9), as in every team callable.
  await requireOpenTeam(groupId, superAdmin);
  const name = member.exists ? String(member.get('displayName') ?? '') : '';
  await closePollNow(pollId, { uid, name });
  if (!isCreator) {
    await audit({
      actorId: uid,
      action: 'closePoll',
      groupId,
      targetType: 'poll',
      targetId: pollId,
      before: { createdBy: poll.get('createdBy') },
    });
  }
  return { ok: true };
});

/** A document ID: no slashes, and no '_', which joins the parts of a vote's ID. */
const DocId = z.string().regex(/^[^/_]{1,64}$/);

/**
 * Votes for my players on a one-vote-per-player poll (#96): Input
 * `{ pollId, votes: { playerId: optionIds } }`, an empty list taking that
 * player's vote back, and on a ranked poll (#178) every option in the
 * player's order, 1st place first; returns `{ ok, replaced }`, how many players' votes
 * it replaced that another guardian had cast. Each guardian whose vote it
 * replaced is told who changed it and to what (pollVoteReplaced). A parent,
 * guardian, or the player themselves votes, for their players on the
 * poll's team only, while it's open and the team is neither archived nor
 * suspended; super admins viewing the team can't (ADMIN-3).
 */
export const votePollForPlayers = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(
    z.object({
      pollId: DocId,
      votes: z.record(DocId, z.array(z.string().min(1).max(2)).max(10)),
    }),
    request.data,
  );
  const poll = await db().collection(Collections.polls).doc(input.pollId).get();
  if (!poll.exists) throw new HttpsError('not-found', 'poll-not-found');
  const groupId = String(poll.get('groupId'));
  await requireOpenTeam(groupId, false);
  const { poll: data, replaced } = await setPlayerVotes(input.pollId, uid, input.votes);
  if (replaced.length) {
    const member = await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).get();
    await tellVotesReplaced({
      pollId: input.pollId,
      poll: data,
      actor: { uid, name: String(member.get('displayName') ?? '') },
      replaced,
    });
  }
  return { ok: true, replaced: replaced.length };
});
