// Thin entry points for the chat domain (ARCH §6.4).
import { HttpsError } from 'firebase-functions/v2/https';
import { z } from 'zod';
import { audit } from '../audit/service.js';
import { db } from '../shared/admin.js';
import { onCall } from '../shared/callable.js';
import { Collections, Limits } from '../shared/constants.js';
import { requireAuth } from '../shared/guards.js';
import { consumeRateLimit } from '../shared/rate_limit.js';
import { groupMemberId } from '../shared/ids.js';
import { isReadOnly, readOnlyRefusal, refuseReadOnly, requireOpenTeam, requireTeamAdmin, roleOf } from '../shared/roles.js';
import { parse } from '../shared/validate.js';
import { callerIsSuperAdmin, readKillSwitches, requireSwitchOff, type KillSwitches } from '../admin/kill_switches.js';
import { openDirectChat as open } from '../teams/direct.js';
import { markNewGroup } from '../teams/uploads.js';
import { eraseMessage, remindUnseen as remind, setMessageHidden, setPinned } from './service.js';

/**
 * Opens the caller's direct conversation with someone (CHAT-19), making it
 * the first time: someone they share a team with, who has joined, and whom
 * they haven't blocked. `{ groupId }`, the conversation's ID. New ones count
 * toward Limits.directChatsPerUserPerDay; opening one again is free.
 */
export const openDirectChat = onCall(async (request) => {
  const uid = requireAuth(request);
  const { uid: other } = parse(z.object({ uid: z.string().min(1).max(128).regex(/^[^/_]+$/) }), request.data);
  let switches: KillSwitches = {};
  const { groupId, created } = await open(uid, other, async () => {
    // No new conversations while private messages are off (#206), but for
    // a super admin; one that's already there still opens, to read.
    switches = await readKillSwitches();
    await requireSwitchOff('privateMessages', callerIsSuperAdmin(request), switches);
    await consumeRateLimit(uid, 'openDirectChat', Limits.directChatsPerUserPerDay);
  });
  // Made while uploads are off (#206): closed to photos like the rest.
  if (created) await markNewGroup(groupId, switches.uploads !== undefined);
  return { groupId };
});

/**
 * Deletes a message (CHAT-8): its author, a team admin, or a super admin.
 * System messages can't be deleted. Admin deletions go in the audit log.
 * Not on a suspended team, nor an archived (read-only) one, except by a
 * super admin moderating it (§3, TEAM-9). In a direct conversation
 * (CHAT-19) only the author, or a super admin acting on a report, deletes,
 * and the author still can once it's read-only (the other person deleted
 * their account). Someone a team's admins made read-only (#218) doesn't
 * delete what they wrote there before: it's a change to the chat like any
 * other, and an admin can make it.
 */
export const deleteMessage = onCall(async (request) => {
  const uid = requireAuth(request);
  const { messageId } = parse(z.object({ messageId: z.string().min(1).max(64) }), request.data);
  const message = await db().collection(Collections.messages).doc(messageId).get();
  if (!message.exists || message.get('deletedAt')) return { ok: true };
  const groupId = message.get('groupId') as string;
  if (message.get('type') === 'system') throw new HttpsError('failed-precondition', 'system-message');
  const isAuthor = message.get('authorId') === uid;
  const superAdmin = request.auth?.token.superAdmin === true;
  const group = await requireOpenTeam(groupId, superAdmin, { allowArchived: true, allowDirect: true });
  const direct = group.get('kind') === 'direct';
  if (group.get('archivedAt') != null && !superAdmin && !(direct && isAuthor)) {
    throw new HttpsError('failed-precondition', 'team-archived');
  }
  if (!isAuthor && !superAdmin) {
    const role = await roleOf(groupId, uid);
    if (role !== 'owner' && role !== 'admin') {
      throw new HttpsError('permission-denied', 'Only the author or a team admin can delete this.');
    }
  }
  if (isAuthor && !direct) await refuseReadOnly(groupId, uid, superAdmin);
  await eraseMessage(messageId, uid, isAuthor ? 'author' : 'admin');
  if (!isAuthor) {
    await audit({
      actorId: uid,
      action: 'deleteMessage',
      groupId,
      targetType: 'message',
      targetId: messageId,
      before: { authorId: message.get('authorId'), type: message.get('type') },
    });
  }
  return { ok: true };
});

/**
 * Pins or unpins a message on the bar at the top of the chat (CHAT-15):
 * team admins, and super admins. Up to Limits.pinnedMessagesMax are pinned
 * at once; one more is refused with `too-many-pins`. Deleted messages and
 * system lines can't be pinned, nor hidden ones (#190), but any can be
 * unpinned. Not on a suspended or archived team (requireTeamAdmin). Each
 * change is audited.
 */
export const pinMessage = onCall(async (request) => {
  const uid = requireAuth(request);
  const { messageId, pinned } = parse(
    z.object({ messageId: z.string().min(1).max(64), pinned: z.boolean() }),
    request.data,
  );
  const message = await db().collection(Collections.messages).doc(messageId).get();
  if (!message.exists) throw new HttpsError('not-found', 'No such message.');
  const groupId = message.get('groupId') as string;
  await requireTeamAdmin(groupId, uid, request.auth?.token.superAdmin === true);
  // A hidden message (#190) isn't pinned either: members would see it on
  // the bar. Unhide it first.
  if (
    pinned &&
    (message.get('deletedAt') || message.get('type') === 'system' || message.get('hidden') === true)
  ) {
    throw new HttpsError('failed-precondition', 'not-pinnable');
  }
  if (await setPinned(groupId, messageId, pinned)) {
    await audit({
      actorId: uid,
      action: pinned ? 'pinMessage' : 'unpinMessage',
      groupId,
      targetType: 'message',
      targetId: messageId,
      before: { authorId: message.get('authorId'), type: message.get('type') },
    });
  }
  return { ok: true };
});

/**
 * Hides or shows a message in a team's chat (#190): team admins, and super
 * admins. A hidden message is kept as it is; members' apps leave it out,
 * and its admins see it marked hidden, with Unhide. Not in a direct
 * conversation (no admins there), nor on a suspended or archived team
 * (requireTeamAdmin). System lines and deleted messages can't be hidden
 * (`not-hideable`). Each change is audited.
 */
export const hideMessage = onCall(async (request) => {
  const uid = requireAuth(request);
  const { messageId, hidden } = parse(
    z.object({ messageId: z.string().min(1).max(64), hidden: z.boolean() }),
    request.data,
  );
  const message = await db().collection(Collections.messages).doc(messageId).get();
  if (!message.exists) throw new HttpsError('not-found', 'No such message.');
  const groupId = message.get('groupId') as string;
  await requireTeamAdmin(groupId, uid, request.auth?.token.superAdmin === true);
  if (await setMessageHidden(messageId, hidden, uid)) {
    await audit({
      actorId: uid,
      action: hidden ? 'hideMessage' : 'unhideMessage',
      groupId,
      targetType: 'message',
      targetId: messageId,
      before: { authorId: message.get('authorId'), type: message.get('type') },
    });
  }
  return { ok: true };
});

/**
 * Reminds everyone who hasn't seen an announcement or a pinned message
 * (#50): `{ messageId }`, once per message. The team's owner and admins,
 * and the message's author while still on the team and not read-only
 * (#218); nobody else, super
 * admins included, who aren't on it. Not on a suspended or archived team,
 * nor in a direct conversation. `{ reminded }`, how many people it went
 * to: 0 when everyone has seen it, which doesn't use the one reminder up.
 * Refused with `already-reminded` once one was sent, and `not-remindable`
 * for any other message (remindUnseen in the service).
 */
export const remindUnseen = onCall(async (request) => {
  const uid = requireAuth(request);
  const { messageId } = parse(z.object({ messageId: z.string().min(1).max(64) }), request.data);
  const message = await db().collection(Collections.messages).doc(messageId).get();
  if (!message.exists) throw new HttpsError('not-found', 'No such message.');
  const groupId = message.get('groupId') as string;
  const member = await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).get();
  const role = member.exists ? (member.get('role') as unknown) : null;
  const admin = role === 'owner' || role === 'admin';
  if (!admin && !(role === 'member' && message.get('authorId') === uid)) {
    throw new HttpsError('permission-denied', "Only a team admin or the message's author can send this.");
  }
  if (isReadOnly(member.data())) throw readOnlyRefusal();
  const group = await requireOpenTeam(groupId, false);
  const name = String(member.get('displayName') ?? '').trim() || 'Someone';
  return { reminded: await remind(message, group, { uid, name }) };
});
