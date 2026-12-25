// Thin entry points for the teams domain (ARCH §6.4).
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { randomUUID } from 'node:crypto';
import { z } from 'zod';
import { auth, db } from '../shared/admin.js';
import { onCall } from '../shared/callable.js';
import { Collections, Limits, sportValues } from '../shared/constants.js';
import { teamColor } from '../shared/team_color.js';
import { timeZoneId } from '../shared/time_zone.js';
import { requireAuth } from '../shared/guards.js';
import { consumeRateLimit } from '../shared/rate_limit.js';
import { parse } from '../shared/validate.js';
import { audit } from '../audit/service.js';
import { tryDeleteCalendarLinksOf } from '../calendar/service.js';
import { alertTeamCreated, alertTeamDeleted } from '../admin/alerts.js';
import { groupCreationConfig } from '../admin/service.js';
import { postSystemMessage } from '../chat/service.js';
import { groupMemberId } from '../shared/ids.js';
import {
  requireOpenTeam,
  requirePlayersTeam,
  requireRoomForAnotherTeam,
  requireTeamAdmin,
  requireTeamOwner,
  roleOf,
} from '../shared/roles.js';
import { accountContactOf, displayNameOf, sendSetupEmail } from '../accounts/service.js';
import { emailBlocked, isEmailBlocked } from '../email/blocklist.js';
import { resendApiKey } from '../email/service.js';
import { trySend } from '../notify/service.js';
import { hideReportsAbout } from '../safety/service.js';
import { tryClearAssignmentsOf } from '../schedule/assignments.js';
import {
  addMembersByEmail,
  canChangeRole,
  clearColorSchemePicks,
  canRemove,
  clearTeamNotifications,
  convertGroupToTeam,
  createGroup as create,
  deleteGroupNamed,
  deleteSharedContact,
  teamIdFor,
  refreshMemberCount,
  removeFromTeam,
  setGroupArchived,
  setSpecialScheme,
} from './service.js';
import { deleteMedia, listMedia } from './media.js';
import { deleteDuesAdmin } from '../dues/admins.js';
import { canReadLedger, deleteLedgerAccess, handOverLedger } from '../ledger/service.js';
import { copyTeamForSeason, seasonCopyId } from './season.js';
import { removeGuardianFromTeam } from '../players/service.js';
import { planOf, planQuotaMb, readPlans } from './plans.js';
import { endReadOnly, leaveKeepingReadOnly } from './read_only.js';
import { defaultQuotaMbOf, setGroupQuota, updateStorageAlert } from './storage.js';
import { markNewGroup } from './uploads.js';
import { requireSwitchOff } from '../admin/kill_switches.js';
import { SetSpecialSchemeInput } from '../admin/inputs.js';

const CreateGroupInput = z.object({
  name: z.string().trim().min(1).max(Limits.groupNameMax),
  // A team (the default, and all older apps send) or a basic group (TEAM-14).
  kind: z.enum(['team', 'group']).optional(),
  sport: z.enum(sportValues),
  color: teamColor.optional(),
  timeZone: timeZoneId,
  description: z.string().max(500).optional(),
  // The app's ID for this attempt, the same on every retry of it (TEAM-1).
  requestId: z.string().regex(/^[A-Za-z0-9_-]{8,64}$/).optional(),
});

/**
 * Creates a team with the caller as owner (TEAM-1). With a requestId, the
 * team's ID comes from it, so a retry of an attempt whose first request
 * arrived late (a phone can hold a request for minutes before sending it)
 * gets back the team that request made, not a second one.
 */
export const createGroup = onCall({ secrets: [resendApiKey] }, async (request) => {
  const uid = requireAuth(request);
  const input = parse(CreateGroupInput, request.data);
  const madeId = input.requestId ? teamIdFor(uid, input.requestId) : undefined;
  const alreadyMade = async () =>
    madeId !== undefined && (await db().collection(Collections.groups).doc(madeId).get()).get('createdBy') === uid;
  if (await alreadyMade()) return { groupId: madeId };

  // Verified email required (AUTH-3, SAFE-5); super admins can turn
  // team creation off for everyone else (Q3, ADMIN-7).
  const user = await auth().getUser(uid);
  if (!user.emailVerified) {
    throw new HttpsError('failed-precondition', 'email-not-verified');
  }
  const config = await groupCreationConfig();
  const superAdmin = request.auth?.token.superAdmin === true;
  if (!config.allowUserGroupCreation && !superAdmin) {
    throw new HttpsError('permission-denied', 'group-creation-off');
  }
  if (!superAdmin) {
    await consumeRateLimit(uid, 'createGroup', config.maxGroupsCreatedPerUserPerDay);
  }

  // A person can be on up to 100 teams (TEAM-2).
  await requireRoomForAnotherTeam(uid, Limits.groupsPerUserMax);

  const profile = (await db().collection(Collections.users).doc(uid).get()).data();
  let groupId: string;
  try {
    groupId = await create(
      uid,
      {
        displayName: (profile?.displayName as string | undefined) ?? user.displayName ?? 'Team owner',
        photoPath: (profile?.photoPath as string | null | undefined) ?? null,
        avatarColor: (profile?.avatarColor as string | null | undefined) ?? null,
      },
      input,
      // New teams start on Free, at its limit, which is the platform's
      // default unless Free has its own (STORE-1, ADMIN-7, #205).
      planQuotaMb('free', config.plans, config.defaultStorageQuotaMb),
      madeId,
    );
  } catch (e) {
    // Two copies of one attempt at the same moment: the other made it.
    if ((e as { code?: number }).code === 6 && (await alreadyMade())) return { groupId: madeId };
    throw e;
  }
  // Made while uploads are off (#206): closed to them like every team.
  await markNewGroup(groupId, config.killSwitches.uploads !== undefined);
  // ADMIN-9: super admins hear about every new team.
  await alertTeamCreated({
    groupId,
    name: input.name,
    kind: input.kind ?? 'team',
    sport: input.sport,
    ownerName: (profile?.displayName as string | undefined) ?? user.displayName ?? 'Someone',
    ownerEmail: user.email ?? '',
  });
  return { groupId };
});

const StartNewSeasonInput = z.object({
  groupId: z.string().min(1),
  name: z.string().trim().min(1).max(Limits.groupNameMax),
  // Who comes along (TEAM-16): the players with their links, the admins and
  // coaches, and everyone else; and whether the documents and plays do.
  players: z.boolean(),
  staff: z.boolean(),
  members: z.boolean(),
  documents: z.boolean(),
  plays: z.boolean(),
  // The ledger's balance as the new season's Starting balance (#182); older
  // apps leave it out.
  ledgerBalance: z.boolean().optional(),
  // The app's ID for this attempt, as for createGroup.
  requestId: z.string().regex(/^[A-Za-z0-9_-]{8,64}$/).optional(),
});

/**
 * Starts a new season from a team (TEAM-16), by its owner, on an open team:
 * a new team named [name] that copies the old one's look and settings, with
 * the people the owner brings already on it, told it's ready; then a line
 * in each chat, the old team archived (TEAM-9), and an audit entry. It
 * makes a team, so it's held to createGroup's checks. With a requestId,
 * a retry of an attempt that stopped partway finishes it, and one of an
 * attempt that finished gets its team back.
 */
export const startNewSeason = onCall({ secrets: [resendApiKey], timeoutSeconds: 540 }, async (request) => {
  const uid = requireAuth(request);
  const input = parse(StartNewSeasonInput, request.data);
  const groups = db().collection(Collections.groups);
  const newId = teamIdFor(uid, input.requestId ?? randomUUID());
  const made = await groups.doc(newId).get();
  const retry = made.exists && made.get('createdBy') === uid && made.get('previousSeasonId') === input.groupId;
  if (made.exists && !retry) throw new HttpsError('invalid-argument', 'Use a new requestId.');
  if (retry && (await groups.doc(input.groupId).get()).get('nextSeasonId') === newId) {
    return { groupId: newId, leftOut: 0 };
  }
  // Only the owner: the new team is theirs. An attempt that stopped after
  // archiving the old team finishes on the archived team.
  await requireTeamOwner(input.groupId, uid, false, { allowArchived: retry });

  const config = await groupCreationConfig();
  const superAdmin = request.auth?.token.superAdmin === true;
  const user = await auth().getUser(uid);
  if (!retry) {
    if (!user.emailVerified) throw new HttpsError('failed-precondition', 'email-not-verified');
    if (!config.allowUserGroupCreation && !superAdmin) {
      throw new HttpsError('permission-denied', 'group-creation-off');
    }
    if (!superAdmin) await consumeRateLimit(uid, 'createGroup', config.maxGroupsCreatedPerUserPerDay);
    await requireRoomForAnotherTeam(uid, Limits.groupsPerUserMax);
  }

  const old = await groups.doc(input.groupId).get();
  const oldName = String(old.get('name') ?? '');
  const copy = await copyTeamForSeason(input.groupId, newId, uid, input.name, input, config.plans, config.defaultStorageQuotaMb);
  await markNewGroup(newId, config.killSwitches.uploads !== undefined);
  const name = await displayNameOf(uid, 'The owner');
  const newName = input.name.trim();
  // The lines' IDs come from the new team's, so a retry posts each once.
  await postSystemMessage(
    input.groupId,
    'newSeason',
    `${name} started the next season: ${newName}`,
    uid,
    newId,
    seasonCopyId(newId, `line:${input.groupId}`),
  );
  await postSystemMessage(
    newId,
    'newSeason',
    `${name} started this season from ${oldName}`,
    uid,
    input.groupId,
    seasonCopyId(newId, `line:${newId}`),
  );
  const before = await setGroupArchived(input.groupId, true);
  await audit({
    actorId: uid,
    action: 'startNewSeason',
    groupId: input.groupId,
    targetType: 'group',
    targetId: newId,
    before: { name: oldName, ...before },
    after: {
      groupId: newId,
      name: newName,
      archived: true,
      members: copy.uids.length,
      players: copy.players,
      documents: copy.documents,
      plays: copy.plays,
      leftOut: copy.leftOut.length,
    },
  });
  // Everyone it brought, not its owner, who did it (NOTIF-2).
  await trySend({
    kind: 'addedToTeam',
    groupId: newId,
    recipients: { members: true },
    actor: { uid, name },
    target: { type: 'group', id: newId },
    route: `/g/${newId}/chat`,
    params: { actorName: name },
    body: `${name} started the new season, and you're on the team`,
    dedupeKey: `${newId}_season`,
    teamName: newName,
  });
  // Last: a retry that finds it knows the season finished.
  await groups.doc(input.groupId).update({ nextSeasonId: newId });
  // ADMIN-9: super admins hear about every new team.
  if (!retry) {
    await alertTeamCreated({
      groupId: newId,
      name: newName,
      kind: String(old.get('kind') ?? 'team'),
      sport: String(old.get('sport') ?? 'other'),
      ownerName: name,
      ownerEmail: user.email ?? '',
    });
  }
  return { groupId: newId, leftOut: copy.leftOut.length };
});

const UpdateMemberInput = z.object({
  groupId: z.string().min(1),
  uid: z.string().min(1),
  role: z.enum(['admin', 'member']).optional(),
  title: z.string().trim().max(40).nullable().optional(),
  // A coach of the team (TEAM-3); unset, the owner counts as one.
  coach: z.boolean().optional(),
  // A play maker (BOARD-4, #63): draws and changes the team's plays.
  playMaker: z.boolean().optional(),
  // Read-only (TEAM-18, #218): sees everything, changes nothing.
  readOnly: z.boolean().optional(),
});

/**
 * Changes a member's role, title, whether they coach, whether they make
 * plays, or whether they're read-only (TEAM-3, TEAM-4, BOARD-4, TEAM-18).
 *
 * Read-only (#218) is for plain members, on a basic group too: an admin or
 * the owner is refused (`admins-not-read-only`), and making a read-only
 * member an admin ends it. It turns Coach and Play maker off, which are
 * both about changing things, and neither goes on while it's on
 * (`read-only`): an admin turns it off first, so nobody lifts it by
 * accident, as with an older app that doesn't show it.
 */
export const updateGroupMember = onCall(async (request) => {
  const actorUid = requireAuth(request);
  const input = parse(UpdateMemberInput, request.data);
  const actor = await requireTeamAdmin(input.groupId, actorUid, request.auth?.token.superAdmin === true);
  const ref = db().collection(Collections.groupMembers).doc(groupMemberId(input.groupId, input.uid));
  const target = await ref.get();
  if (!target.exists) throw new HttpsError('not-found', 'Not a member.');
  const targetRole = target.get('role') as 'owner' | 'admin' | 'member';
  const update: Record<string, unknown> = {};
  if (input.role && input.role !== targetRole) {
    if (!canChangeRole(actor, targetRole, input.role)) {
      throw new HttpsError('permission-denied', 'Only the owner can remove an admin.');
    }
    update.role = input.role;
  }
  if (input.title !== undefined) update.title = input.title || null;
  // Nobody coaches a basic group (TEAM-14); an older app may still ask.
  if (input.coach !== undefined || input.playMaker !== undefined) {
    const group = await db().collection(Collections.groups).doc(input.groupId).get();
    if (group.get('kind') !== 'group') {
      if (input.coach !== undefined) update.coach = input.coach;
      // A basic group has no plays either (TEAM-14).
      if (input.playMaker !== undefined) update.playMaker = input.playMaker;
    }
  }
  const wasReadOnly = target.get('readOnly') === true;
  if (update.role === 'admin') {
    if (input.readOnly === true) throw new HttpsError('failed-precondition', 'admins-not-read-only');
    Object.assign(update, endReadOnly(target.data()));
  } else if (targetRole === 'member' || update.role === 'member') {
    const readOnly = input.readOnly ?? wasReadOnly;
    if (readOnly && (update.coach === true || update.playMaker === true)) {
      throw new HttpsError('failed-precondition', 'read-only');
    }
    if (readOnly !== wasReadOnly) update.readOnly = readOnly;
    if (readOnly && target.get('coach') === true) update.coach = false;
    if (readOnly && target.get('playMaker') === true) update.playMaker = false;
  } else if (input.readOnly === true) {
    throw new HttpsError('failed-precondition', 'admins-not-read-only');
  }
  if (Object.keys(update).length === 0) return { ok: true };
  await ref.update(update);
  if (update.readOnly !== undefined) await refreshMemberCount(input.groupId);
  await audit({
    actorId: actorUid,
    action: 'updateGroupMember',
    groupId: input.groupId,
    targetType: 'user',
    targetId: input.uid,
    before: {
      role: targetRole,
      title: target.get('title') ?? null,
      coach: target.get('coach') ?? null,
      playMaker: target.get('playMaker') ?? null,
      readOnly: target.get('readOnly') ?? null,
    },
    after: update,
  });
  if (update.role === 'admin') {
    await hideReportsAbout(input.groupId, input.uid);
    const name = (target.get('displayName') as string) || 'Someone';
    await postSystemMessage(input.groupId, 'madeAdmin', `${name} is now an admin`, actorUid, input.uid);
    // NOTIF-2: the new admin is told, even at Important only.
    await trySend(async () => {
      const actorName = await displayNameOf(actorUid, 'A team admin');
      return {
        kind: 'madeAdmin',
        groupId: input.groupId,
        recipients: { uids: [input.uid] },
        actor: { uid: actorUid, name: actorName },
        target: { type: 'user', id: input.uid },
        route: `/g/${input.groupId}/chat`,
        params: { actorName },
        body: `${actorName} made you an admin`,
        dedupeKey: randomUUID(),
      };
    });
  }
  return { ok: true };
});

const RemoveMemberInput = z.object({ groupId: z.string().min(1), uid: z.string().min(1) });

/** Removes someone from a team (TEAM-3). Leaving yourself is leaveGroup. */
export const removeMember = onCall(async (request) => {
  const actorUid = requireAuth(request);
  const input = parse(RemoveMemberInput, request.data);
  if (input.uid === actorUid) throw new HttpsError('invalid-argument', 'Use leave team instead.');
  const actor = await requireTeamAdmin(input.groupId, actorUid, request.auth?.token.superAdmin === true);
  const targetRole = await roleOf(input.groupId, input.uid);
  if (!targetRole) return { ok: true };
  if (!canRemove(actor, targetRole)) {
    throw new HttpsError('permission-denied', 'Only the owner can remove an admin.');
  }
  await removeFromTeam(input.groupId, input.uid, actorUid);
  await audit({
    actorId: actorUid,
    action: 'removeMember',
    groupId: input.groupId,
    targetType: 'user',
    targetId: input.uid,
    before: { role: targetRole },
  });
  return { ok: true };
});

const GroupOnly = z.object({ groupId: z.string().min(1) });

/** Hands the team to another member; the old owner becomes an admin (TEAM-6). */
export const transferOwnership = onCall(async (request) => {
  const actorUid = requireAuth(request);
  const input = parse(GroupOnly.extend({ uid: z.string().min(1) }), request.data);
  await requireTeamOwner(input.groupId, actorUid, request.auth?.token.superAdmin === true);
  const groupRef = db().collection(Collections.groups).doc(input.groupId);
  const ownerId = (await groupRef.get()).get('ownerId') as string;
  if (input.uid === ownerId) return { ok: true };
  const newRef = db().collection(Collections.groupMembers).doc(groupMemberId(input.groupId, input.uid));
  const heir = await newRef.get();
  if (!heir.exists) throw new HttpsError('not-found', 'Not a member.');
  await db()
    .batch()
    // An owner isn't read-only (#218).
    .update(newRef, { role: 'owner', ...endReadOnly(heir.data()) })
    .update(db().collection(Collections.groupMembers).doc(groupMemberId(input.groupId, ownerId)), { role: 'admin' })
    .update(groupRef, { ownerId: input.uid, updatedAt: FieldValue.serverTimestamp() })
    .commit();
  if (heir.get('readOnly') === true) await refreshMemberCount(input.groupId);
  // The old owner stays a Read and write treasurer (#182, LEDGER-2). The
  // new owner runs the dues as owner, so a Dues Admin record goes.
  await handOverLedger(input.groupId, ownerId, input.uid);
  await deleteDuesAdmin(input.groupId, input.uid);
  await hideReportsAbout(input.groupId, input.uid);
  await audit({
    actorId: actorUid,
    action: 'transferOwnership',
    groupId: input.groupId,
    targetType: 'group',
    targetId: input.groupId,
    before: { ownerId },
    after: { ownerId: input.uid },
  });
  return { ok: true };
});

/**
 * Leaves a team (TEAM-8). The owner transfers ownership first. Their tasks
 * on the team's events open again (SCHED-15). A read-only member who comes
 * back is read-only still (#218, leaveKeepingReadOnly).
 */
export const leaveGroup = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(GroupOnly, request.data);
  const me = await leaveKeepingReadOnly(input.groupId, uid, (member) => {
    if (member.role === 'owner') throw new HttpsError('failed-precondition', 'owner-must-transfer');
  });
  if (!me) return { ok: true };
  // What they shared with the team goes with them (TEAM-10, #45).
  await deleteSharedContact(input.groupId, uid);
  // And any ledger access (#182), and their Dues Admin record (DUES-6).
  await deleteLedgerAccess(input.groupId, uid);
  await deleteDuesAdmin(input.groupId, uid);
  // They stop being a guardian here too (TEAM-8, PLAYER-3).
  await removeGuardianFromTeam(input.groupId, uid);
  await refreshMemberCount(input.groupId);
  const name = (me.displayName as string) || 'Someone';
  await postSystemMessage(input.groupId, 'left', `${name} left`, uid);
  await clearTeamNotifications(input.groupId, uid);
  await tryDeleteCalendarLinksOf(uid, input.groupId);
  await tryClearAssignmentsOf(uid, input.groupId);
  return { ok: true };
});

/**
 * Archives (read-only) or restores a team (TEAM-9). Not while it's
 * suspended, except by a super admin (§3).
 */
export const archiveGroup = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(GroupOnly.extend({ archived: z.boolean() }), request.data);
  await requireTeamOwner(input.groupId, uid, request.auth?.token.superAdmin === true, { allowArchived: true });
  const before = await setGroupArchived(input.groupId, input.archived);
  await audit({
    actorId: uid,
    action: input.archived ? 'archiveGroup' : 'restoreGroup',
    groupId: input.groupId,
    targetType: 'group',
    targetId: input.groupId,
    before,
    after: { archived: input.archived },
  });
  return { ok: true };
});

/**
 * Resets everyone's color scheme for a team (SET-2, #73, owner's request
 * 2026-11-20): takes back each member's own pick, so all see the team's
 * default, or with none (System default) their own default, and can pick
 * again. Its admins, or a super admin, on an open team. Audited with how
 * many picks it took back, which it returns as `reset`.
 */
export const resetColorSchemes = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(GroupOnly, request.data);
  await requireTeamAdmin(input.groupId, uid, request.auth?.token.superAdmin === true);
  const reset = await clearColorSchemePicks(input.groupId);
  await audit({
    actorId: uid,
    action: 'resetColorSchemes',
    groupId: input.groupId,
    targetType: 'group',
    targetId: input.groupId,
    after: { reset },
  });
  return { reset };
});

/**
 * Turns a special edition color scheme on for the team, or off with null,
 * by its own admins (#208, the owner 2026-12-21: "once in premium mode, the
 * special edition themes like the ugly sweater theme should be handled and
 * applied in the team's admin settings."), or a super admin, on an open
 * team: the same switch as the Super Admin Panel's (`setSpecialScheme`,
 * #200), so the team is drawn in it for everyone, over its default and
 * each member's pick, until it's turned off, which puts those back. Only a
 * team whose plan has special edition themes takes one (#201, #205,
 * `not-in-plan`); turning one off is always allowed. Audited with the
 * scheme before and after; turning on the one that's on, or off when none
 * is, writes nothing. Returns the scheme that's on now.
 */
export const setTeamSpecialScheme = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(SetSpecialSchemeInput, request.data);
  await requireTeamAdmin(input.groupId, uid, request.auth?.token.superAdmin === true);
  const { before, after } = await setSpecialScheme(input.groupId, input.scheme, uid);
  if (before !== after) {
    await audit({
      actorId: uid,
      action: 'setTeamSpecialScheme',
      groupId: input.groupId,
      targetType: 'group',
      targetId: input.groupId,
      before: { specialScheme: before },
      after: { specialScheme: after },
    });
  }
  return { scheme: after };
});

/**
 * Makes a basic group a team (TEAM-14), by its owner or a super admin, on
 * an open group: it gets players, guardians, coaches, Plays, and [sport],
 * keeping everything it had. Says so in the chat, and is audited. One way
 * only: `not-a-group` for a team.
 */
export const convertToTeam = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(GroupOnly.extend({ sport: z.enum(sportValues) }), request.data);
  await requireTeamOwner(input.groupId, uid, request.auth?.token.superAdmin === true);
  await convertGroupToTeam(input.groupId, input.sport);
  await audit({
    actorId: uid,
    action: 'convertToTeam',
    groupId: input.groupId,
    targetType: 'group',
    targetId: input.groupId,
    before: { kind: 'group' },
    after: { kind: 'team', sport: input.sport },
  });
  const name = await displayNameOf(uid, 'The owner');
  await postSystemMessage(input.groupId, 'madeTeam', `${name} made this group a team`, uid);
  return { ok: true };
});

/**
 * Permanently deletes a team after the owner types its name (TEAM-9). An
 * archived team can be deleted; a suspended one only by a super admin, so
 * its owner can't erase what it was suspended for (§3).
 */
export const deleteGroup = onCall({ secrets: [resendApiKey], timeoutSeconds: 540 }, async (request) => {
  const uid = requireAuth(request);
  const input = parse(GroupOnly.extend({ confirmName: z.string() }), request.data);
  const superAdmin = request.auth?.token.superAdmin === true;
  const group = await db().collection(Collections.groups).doc(input.groupId).get();
  // The owner, or whoever started a delete that stopped partway, after
  // their membership went with it.
  const owner = (await roleOf(input.groupId, uid)) === 'owner' || (group.exists && group.get('deletingBy') === uid);
  if (!superAdmin && !owner) {
    throw new HttpsError('permission-denied', 'Only the team owner can do that.');
  }
  // A team that's already gone is left alone (deleteGroupNamed).
  if (group.exists) await requireOpenTeam(input.groupId, superAdmin, { allowArchived: true });
  const deleted: { before?: { name: string; memberCount: number } } = {};
  await deleteGroupNamed(input.groupId, input.confirmName, uid, (before) => {
    deleted.before = before;
    return audit({
      actorId: uid,
      action: 'deleteGroup',
      groupId: input.groupId,
      targetType: 'group',
      targetId: input.groupId,
      before,
    });
  });
  // ADMIN-9: super admins hear about every deleted team.
  if (deleted.before) {
    await alertTeamDeleted({ groupId: input.groupId, ...deleted.before, actorUid: uid, bySuperAdmin: !owner });
  }
  return { ok: true };
});

const AddByEmailInput = z.object({
  groupId: z.string().min(1),
  entries: z
    .array(z.object({ name: z.string().trim().max(60).nullable().optional(), email: z.string().trim().email().max(200) }))
    .min(1)
    .max(Limits.pastedMembersMax),
});

/** Adds people by email, one or a pasted list (TEAM-7). Admins with a verified email. */
export const addMemberByEmail = onCall({ secrets: [resendApiKey] }, async (request) => {
  const uid = requireAuth(request);
  const input = parse(AddByEmailInput, request.data);
  await requireTeamAdmin(input.groupId, uid, request.auth?.token.superAdmin === true);
  if (request.auth?.token.email_verified !== true) {
    throw new HttpsError('failed-precondition', 'email-not-verified');
  }
  // Refused before it counts toward the day while joins are off (#206).
  await requireSwitchOff('teamJoins', request.auth?.token.superAdmin === true);
  await consumeRateLimit(input.groupId, 'addByEmail', Limits.addByEmailPerGroupPerDay, 'day', input.entries.length);
  const profile = (await db().collection(Collections.users).doc(uid).get()).data();
  const result = await addMembersByEmail(
    input.groupId,
    { uid, name: (profile?.displayName as string | undefined) ?? 'A team admin' },
    input.entries,
    // The kill switches never stop a super admin (#206).
    { superAdmin: request.auth?.token.superAdmin === true },
  );
  await audit({
    actorId: uid,
    action: 'addMemberByEmail',
    groupId: input.groupId,
    targetType: 'group',
    targetId: input.groupId,
    after: { added: result.added, invited: result.invited },
  });
  return result;
});

/**
 * Sends a fresh setup email to someone who hasn't joined yet (AUTH-6).
 * Admins only. A blocked address (#215) gets none: `email-blocked`.
 */
export const resendSetupEmail = onCall({ secrets: [resendApiKey] }, async (request) => {
  const uid = requireAuth(request);
  const input = parse(z.object({ groupId: z.string().min(1), uid: z.string().min(1) }), request.data);
  await requireTeamAdmin(input.groupId, uid, request.auth?.token.superAdmin === true);
  const member = await db().collection(Collections.groupMembers).doc(groupMemberId(input.groupId, input.uid)).get();
  const target = await db().collection(Collections.users).doc(input.uid).get();
  if (!member.exists || target.get('status') !== 'provisioned') {
    throw new HttpsError('failed-precondition', 'already-joined');
  }
  if (await isEmailBlocked(target.get('email') as string)) throw emailBlocked();
  await consumeRateLimit(input.groupId, 'addByEmail', Limits.addByEmailPerGroupPerDay);
  const group = await db().collection(Collections.groups).doc(input.groupId).get();
  const actor = await db().collection(Collections.users).doc(uid).get();
  const sent = await sendSetupEmail(
    target.get('email') as string,
    group.get('name') as string,
    (actor.get('displayName') as string | undefined) ?? 'A team admin',
    {
      uid: input.uid,
      name: (target.get('displayName') as string | undefined) ?? null,
      groupId: input.groupId,
      byUid: uid,
    },
  );
  // Most often the day's email limit: the app says to try again tomorrow.
  if (!sent) throw new HttpsError('resource-exhausted', 'email-not-sent');
  return { ok: true };
});

/**
 * How to reach a member, for their card (TEAM-3, ROADMAP tasks 621 and 622;
 * the owner, 2026-12-21: "The card for members and coaches should show their
 * email address", "for team admins and coaches, show phone number on the
 * member and coach cards as well with a link that will open it on a phone
 * and get it ready to dial.", and "when a member puts their phone number in
 * their profile it is assumed that at least coaches and admins can see
 * it"): `{ email, phone }`, their account's email (the profile's, else the
 * sign-in's) and the number on their profile, each null when there's none
 * (accountContactOf). Only the team's owner and admins, its coaches (marked
 * Coach, on a team with players: a basic group has none, TEAM-14), and
 * super admins, on a team they can read, archived ones too; [uid] must be
 * on the team (`not-found`, `no-member`). It only reads, so nothing is
 * audited. The rules keep `users/{uid}` to the person and super admins, so
 * this is the only way anyone on a team sees them, apart from what the
 * person shares with the team (TEAM-10).
 */
export const memberAccountContact = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(z.object({ groupId: z.string().min(1), uid: z.string().min(1) }), request.data);
  const superAdmin = request.auth?.token.superAdmin === true;
  const membersOf = db().collection(Collections.groupMembers);
  const me = superAdmin ? null : await membersOf.doc(groupMemberId(input.groupId, uid)).get();
  const role = me?.get('role');
  const staff = role === 'owner' || role === 'admin';
  if (me && !staff && me.get('coach') !== true) {
    throw new HttpsError('permission-denied', 'Team admins and coaches only.');
  }
  const group = await requireOpenTeam(input.groupId, superAdmin, { allowArchived: true });
  if (me && !staff) requirePlayersTeam(group);
  const member = await membersOf.doc(groupMemberId(input.groupId, input.uid)).get();
  if (!member.exists) throw new HttpsError('not-found', 'no-member');
  return await accountContactOf(input.uid);
});

// ---- Team storage (STORE-5, STORE-6, ARCH §6.11) ----------------------------

/** A team ID as it appears in a Storage path: no slashes. */
const GroupId = z.string().min(1).max(128).regex(/^[^/]+$/);

const SetQuotaInput = z.object({
  groupId: GroupId,
  // Null puts the team back on the default (ADMIN-7).
  quotaMb: z.number().int().min(1).max(Limits.storageQuotaMaxMb).nullable(),
});

/**
 * Gives one team its own storage limit, higher or lower, or puts it back
 * on the default, its plan's or the platform's (STORE-6, #205). Super admins only, and the option isn't shown
 * to anyone else. Audited, and the team's warning follows the new limit
 * right away.
 */
export async function adminSetGroupQuota(actor: string, data: unknown) {
  const input = parse(SetQuotaInput, data);
  // Teams only: a direct conversation keeps its own limit (CHAT-19).
  await requireOpenTeam(input.groupId, true, { allowArchived: true });
  // Back on the default is its plan's limit, else the platform's (#205).
  const { plans, config } = await readPlans();
  const { before, after, custom } = await setGroupQuota(input.groupId, input.quotaMb, (group) =>
    planQuotaMb(planOf(group), plans, defaultQuotaMbOf(config)),
  );
  await audit({
    actorId: actor,
    action: 'setGroupQuota',
    groupId: input.groupId,
    targetType: 'group',
    targetId: input.groupId,
    before: { storageQuotaBytes: before },
    after: { storageQuotaBytes: after, storageQuotaCustom: custom },
  });
  await updateStorageAlert(input.groupId);
  return { storageQuotaBytes: after };
}

/** Every file the team stores, largest first, with what uses it (STORE-5). Team admins. */
export const listTeamMedia = onCall(async (request) => {
  const uid = requireAuth(request);
  const { groupId } = parse(z.object({ groupId: GroupId }), request.data);
  // Reading is fine on an archived team; deleting isn't (TEAM-9).
  const superAdmin = request.auth?.token.superAdmin === true;
  await requireTeamAdmin(groupId, uid, superAdmin, { allowArchived: true });
  // Ledger receipts only for those who see the ledger (#182); the rest
  // see how many there are and the space they take.
  return listMedia(groupId, { receipts: await canReadLedger(groupId, uid, superAdmin) });
});

const DeleteMediaInput = z.object({ groupId: GroupId, path: z.string().min(1).max(1024) });

/**
 * Deletes one team file to free space (STORE-5): a chat photo leaves its
 * message, the logo or background in use is reset, and a document's file
 * takes its document with it (the response's `fixed` is 'deletedDocument').
 * Team admins; audited.
 */
export const deleteTeamMedia = onCall(async (request) => {
  const uid = requireAuth(request);
  const input = parse(DeleteMediaInput, request.data);
  const superAdmin = request.auth?.token.superAdmin === true;
  await requireTeamAdmin(input.groupId, uid, superAdmin);
  const deleted = await deleteMedia(input.groupId, input.path, uid, {
    receipts: () => canReadLedger(input.groupId, uid, superAdmin),
  });
  await audit({
    actorId: uid,
    action: 'deleteTeamMedia',
    groupId: input.groupId,
    targetType: 'file',
    targetId: input.path,
    before: {
      kind: deleted.kind,
      size: deleted.size,
      messageId: deleted.messageId ?? null,
      documentId: deleted.documentId ?? null,
      entryId: deleted.entryId ?? null,
    },
    after: { fixed: deleted.fixed },
  });
  return { ok: true, kind: deleted.kind, fixed: deleted.fixed };
});
