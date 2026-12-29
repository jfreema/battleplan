// Thin entry points for the God admin panel (SPEC §6.11, ARCH §6.4): one
// callable, `admin`, whose ops are the panel's actions (#54). It checks the
// superAdmin claim first, and every action (not the reads) writes an audit
// entry (ADMIN-8). Nobody's password is ever set or returned: admins send
// setup and reset emails only (AUTH-6).
import { HttpsError } from 'firebase-functions/v2/https';
import { audit } from '../audit/service.js';
import {
  authEmailOf,
  deleteAccount,
  displayNameOf,
  findOrProvisionUser,
  requireAccount,
  sendAccountSetupEmail,
  sendPasswordReset,
  setAccountDisabled,
  setDisplayName,
  setSuperAdminClaim,
  signOutEverywhere,
  uidForEmail,
} from '../accounts/service.js';
import { eraseMessage } from '../chat/service.js';
import { deleteDocumentOf } from '../documents/service.js';
import {
  BlockEmailInput,
  UnblockEmailInput,
  blockEmail,
  isEmailBlocked,
  listBlockedEmails,
  unblockEmail,
} from '../email/blocklist.js';
import { resendApiKey } from '../email/service.js';
import { alertTeamDeleted, alertTeamsDeleted } from './alerts.js';
import { editTags, listTags } from './tags.js';
import { SaveDueTagsInput, saveDueTags } from './due_tags.js';
import { SetKillSwitchInput, setKillSwitch } from './kill_switches.js';
import { minVersionsView, setMinVersions } from './min_versions_service.js';
import {
  ResetCampThemeInput,
  SaveCampCustomColorsInput,
  SaveCampThemeInput,
  resetCampTheme,
  saveCampCustomColors,
  saveCampTheme,
} from './themes.js';
import { updatePlayerProfile } from '../players/service.js';
import { closeReport, openReport, reopenReport } from '../safety/service.js';
import { auth, db, storage } from '../shared/admin.js';
import { onCall } from '../shared/callable.js';
import { runOp } from '../shared/ops.js';
import { Collections, type PlanFeature } from '../shared/constants.js';
import { requireSuperAdmin } from '../shared/guards.js';
import { roleOf } from '../shared/roles.js';
import { adminSetGroupQuota } from '../teams/handlers.js';
import { planCounts, samePlan, savePlan, SavePlanInput, type TurnedOff } from '../teams/plans.js';
import { updateStorageAlert } from '../teams/storage.js';
import { parse } from '../shared/validate.js';
import {
  addMembersByEmail,
  deleteGroupNamed,
  removeFromTeam,
  setGroupArchived,
  setGroupHidden,
  setGroupSuspended,
  setMemberRole,
  setPlan,
  setSpecialScheme,
  updateGroupProfile,
} from '../teams/service.js';
import {
  AlertTeamsDeletedInput,
  ArchiveInput,
  CreateUserInput,
  DeleteGroupInput,
  EditTagsInput,
  GroupInput,
  ListAuditInput,
  ListReportsInput,
  ListTeamsInput,
  ListUsersInput,
  OwnerEmailsInput,
  type ReportAction,
  resolutionFor,
  ResolveReportInput,
  SetDisabledInput,
  SetHiddenInput,
  SetMinVersionsInput,
  SetPlanInput,
  SetSpecialSchemeInput,
  SetSuperAdminInput,
  SetSuspendedInput,
  TagKindInput,
  plain,
  UidInput,
  UpdateConfigInput,
  UpdateGroupInput,
  UpdatePlayerInput,
  UpdateUserInput,
} from './inputs.js';
import {
  dashboard,
  getTeam,
  getUser,
  listAudit,
  listReports,
  listSpecialTeams,
  listTeams,
  listUsers,
  ownerEmails,
  requireCurrentSuperAdmin,
  updateConfig,
  withSuperAdminLock,
  wouldLeaveNoSuperAdmin,
} from './service.js';

/** The caller's name for emails they trigger ("Jordan added you to Thunder"). */
const actorName = (uid: string) => displayNameOf(uid, 'BattlePlan support');

/**
 * Throws unless the team exists. A direct conversation (CHAT-19) isn't a
 * team, so the panel's team actions never reach one.
 */
async function requireTeam(groupId: string): Promise<void> {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  if (!group.exists || group.get('kind') === 'direct') {
    throw new HttpsError('not-found', 'No such team.');
  }
}

/** Adds an existing account to a team as [role] (ADMIN-4), through the team's own add-by-email flow. */
async function addToTeam(
  groupId: string,
  uid: string,
  email: string,
  role: 'admin' | 'member',
  actor: string,
): Promise<void> {
  await requireTeam(groupId);
  if (await roleOf(groupId, uid)) throw new HttpsError('failed-precondition', 'already-member');
  const result = await addMembersByEmail(groupId, { uid: actor, name: await actorName(actor) }, [{ email }], {
    superAdmin: true,
  });
  if (result.problems.length) throw new HttpsError('internal', 'Could not add them to the team.');
  if (role === 'admin') await setMemberRole(groupId, uid, 'admin');
}

/**
 * Disables [uid]'s account (signing them out everywhere) unless that would
 * leave no super admin who can sign in (`last-super-admin`, ADMIN-4).
 * Returns their status before.
 */
async function disableAccount(actor: string, uid: string): Promise<string> {
  return withSuperAdminLock(actor, async () => {
    await requireCurrentSuperAdmin(actor);
    if (await wouldLeaveNoSuperAdmin(uid)) throw new HttpsError('failed-precondition', 'last-super-admin');
    return setAccountDisabled(uid, true);
  });
}

/** Throws `invalid-argument` unless each of [paths] is a file in Storage (an uploaded logo or background). */
async function requireFiles(...paths: (string | null | undefined)[]): Promise<void> {
  for (const path of paths) {
    if (path && !(await storage().bucket().file(path).exists())[0]) {
      throw new HttpsError('invalid-argument', 'no-such-file');
    }
  }
}

// ---- Dashboard and teams (ADMIN-1 to ADMIN-3) --------------------------------

/** The platform's totals (ADMIN-1). A read, so not audited. */
async function adminDashboard() {
  return dashboard();
}

/**
 * A page of teams (ADMIN-2): { rows, nextCursor }. Pass nextCursor back as
 * `cursor` for the next page; null means the end.
 */
async function adminListTeams(actor: string, data: unknown) {
  return listTeams(parse(ListTeamsInput, data ?? {}));
}

/** One team's detail page (ADMIN-3): the team, people, players, invites, and counts. */
async function adminGetTeam(actor: string, data: unknown) {
  return getTeam(parse(GroupInput, data).groupId);
}

/**
 * Records a super admin opening a team's tabs with "View team" (ADMIN-3):
 * one audit entry each time. The rules let super admins read the team
 * without joining it.
 */
async function adminOpenGroup(actor: string, data: unknown) {
  const { groupId } = parse(GroupInput, data);
  await requireTeam(groupId);
  await audit({ actorId: actor, action: 'viewGroup', groupId, targetType: 'group', targetId: groupId });
  return { ok: true };
}

/** Suspends or unsuspends a team (ADMIN-3, SAFE-4), with an optional note for the audit log. */
async function adminSetGroupSuspended(actor: string, data: unknown) {
  const input = parse(SetSuspendedInput, data);
  await requireTeam(input.groupId);
  const before = await setGroupSuspended(input.groupId, input.suspended);
  await audit({
    actorId: actor,
    action: input.suspended ? 'suspendGroup' : 'unsuspendGroup',
    groupId: input.groupId,
    targetType: 'group',
    targetId: input.groupId,
    before: { suspended: before },
    after: { suspended: input.suspended, note: input.note || null },
  });
  return { ok: true };
}

/** Archives (read-only) or restores any team (ADMIN-3, TEAM-9). */
async function adminArchiveGroup(actor: string, data: unknown) {
  const input = parse(ArchiveInput, data);
  await requireTeam(input.groupId);
  const before = await setGroupArchived(input.groupId, input.archived);
  await audit({
    actorId: actor,
    action: input.archived ? 'archiveGroup' : 'restoreGroup',
    groupId: input.groupId,
    targetType: 'group',
    targetId: input.groupId,
    before,
    after: { archived: input.archived },
  });
  return { ok: true };
}

/**
 * Archives a team from the Super Admin Panel, or restores it (#203,
 * ADMIN-17): archived, it's hidden from everyone on it and closed to them,
 * as if deleted, while nothing in it changes, so a super admin can restore
 * it if anyone asks for it back. Not the owner's read-only archive above,
 * which the panel calls Read-only. Audited with whether it was archived
 * before and after; archiving one that's archived, or restoring one that
 * isn't, writes nothing.
 */
async function adminSetGroupHidden(actor: string, data: unknown) {
  const input = parse(SetHiddenInput, data);
  await requireTeam(input.groupId);
  const before = await setGroupHidden(input.groupId, input.hidden, actor);
  if (before.hidden !== input.hidden) {
    await audit({
      actorId: actor,
      action: input.hidden ? 'hideGroup' : 'unhideGroup',
      groupId: input.groupId,
      targetType: 'group',
      targetId: input.groupId,
      before,
      after: { hidden: input.hidden },
    });
  }
  return { ok: true };
}

/**
 * Turns a special edition color scheme on for a team, or off (#200): the
 * team is drawn in it for everyone, over its own default and each member's
 * pick, until it's turned off, which puts all of those back. A basic group
 * takes one as a team does, and either only on a plan that has them
 * (#201, #205, `not-in-plan`). Audited with the scheme before and after; turning on the
 * one that's on, or off when none is, writes nothing.
 */
async function adminSetSpecialScheme(actor: string, data: unknown) {
  const input = parse(SetSpecialSchemeInput, data);
  await requireTeam(input.groupId);
  const { before, after } = await setSpecialScheme(input.groupId, input.scheme, actor);
  if (before !== after) {
    await audit({
      actorId: actor,
      action: 'setSpecialScheme',
      groupId: input.groupId,
      targetType: 'group',
      targetId: input.groupId,
      before: { specialScheme: before },
      after: { specialScheme: after },
    });
  }
  return { ok: true };
}

/**
 * Puts a team on a plan (#201): Free, Pro or Premium, a basic group as a
 * team. A feature the new plan hasn't got is turned off (the special
 * edition scheme that's on, Pester mode), and a team without its own
 * storage limit takes the new plan's, its warning following (#205).
 * Audited with the plan, and what followed it, before and after; the plan
 * it's already on writes nothing.
 */
async function adminSetPlan(actor: string, data: unknown) {
  const input = parse(SetPlanInput, data);
  await requireTeam(input.groupId);
  const { before, after } = await setPlan(input.groupId, input.plan);
  if (before.plan !== after.plan) {
    await audit({
      actorId: actor,
      action: 'setPlan',
      groupId: input.groupId,
      targetType: 'group',
      targetId: input.groupId,
      before: { ...before },
      after: { ...after },
    });
  }
  if (after.storageMb !== undefined) await updateStorageAlert(input.groupId);
  return { ok: true };
}

/**
 * Changes what a plan has (#205, ADMIN-19): its features and its limits,
 * for every team on it at once (savePlan). Audited as `savePlan`, with the
 * plan's settings before and after and the teams that followed; each team
 * a feature was turned off for gets its own `planFeatureOff` entry, so its
 * history says why. Saving what it has already writes and audits nothing,
 * unless that finished turning a feature off. Returns how many teams each
 * feature was turned off for, and how many teams' storage limits changed.
 */
async function adminSavePlan(actor: string, data: unknown) {
  const input = parse(SavePlanInput, data);
  const { before, after, followed } = await savePlan(input);
  const turnedOff = Object.entries(followed.turnedOff) as [PlanFeature, TurnedOff[]][];
  const any = turnedOff.some(([, teams]) => teams.length > 0);
  if (!samePlan(before, after) || any || followed.storage > 0) {
    await audit({
      actorId: actor,
      action: 'savePlan',
      targetType: 'config',
      targetId: `plans.${input.plan}`,
      before: { ...before },
      after: {
        ...after,
        turnedOff: Object.fromEntries(turnedOff.map(([f, teams]) => [f, teams.map((t) => t.id)])),
        storageTeams: followed.storage,
      },
    });
  }
  for (const [feature, teams] of turnedOff) {
    for (const team of teams) {
      await audit({
        actorId: actor,
        action: 'planFeatureOff',
        groupId: team.id,
        targetType: 'group',
        targetId: team.id,
        before:
          feature === 'specialSchemes' ? { plan: input.plan, specialScheme: team.was ?? null } : { plan: input.plan, pesterMode: true },
        after: feature === 'specialSchemes' ? { specialScheme: null } : { pesterMode: false },
      });
    }
  }
  return {
    turnedOff: Object.fromEntries(turnedOff.map(([f, teams]) => [f, teams.length])),
    storage: followed.storage,
  };
}

/** How many teams are on each plan (#205), for the Plans page. */
async function adminPlanCounts() {
  return planCounts();
}

/** The teams with a special edition color scheme on (#200), by name. */
async function adminListSpecialTeams() {
  return { rows: await listSpecialTeams() };
}

/**
 * Changes the profile and settings of a team the super admin isn't on
 * (ADMIN-3): any of name, description, color, sport, timeZone, settings
 * (merged), chatTheme, photoPath, backgroundPath (the chat look's photo),
 * Dues and the ledger turned on or off (TEAM-17), Fees instead of Dues
 * (#241), Hide past event reminders (#190), how close to an event a player's Can't go tells
 * the coaches (#197), Coaches RSVP too on a team (#199,
 * `not-a-team` in a basic group), and Pester mode with its days and hours
 * on a team whose plan has it (#202, #205, `not-a-team`, `not-in-plan`),
 * validated as the
 * rules validate its admins' writes. A new logo or
 * background is uploaded first; its path must name a file there
 * (`no-such-file`). An archived team is `archived`. Audited with each
 * changed field before and after.
 */
async function adminUpdateGroup(actor: string, data: unknown) {
  const { groupId, ...edit } = parse(UpdateGroupInput, data);
  await requireTeam(groupId);
  await requireFiles(edit.photoPath, edit.backgroundPath, edit.chatTheme?.backgroundPath);
  const { before, after } = await updateGroupProfile(groupId, edit);
  await audit({
    actorId: actor,
    action: 'updateGroup',
    groupId,
    targetType: 'group',
    targetId: groupId,
    before: plain(before) as Record<string, unknown>,
    after: plain(after) as Record<string, unknown>,
  });
  return { ok: true };
}

/**
 * Changes a player's name, number, or position on a team the super admin
 * isn't on (ADMIN-3, PLAYER-10). A blank number or position clears it.
 * Audited with each changed field before and after.
 */
async function adminUpdatePlayer(actor: string, data: unknown) {
  const { playerId, ...edit } = parse(UpdatePlayerInput, data);
  const { groupId, before, after } = await updatePlayerProfile(playerId, edit);
  await audit({
    actorId: actor,
    action: 'updatePlayer',
    groupId,
    targetType: 'player',
    targetId: playerId,
    before,
    after,
  });
  return { ok: true };
}

/** Permanently deletes any team once its name is typed (ADMIN-3, TEAM-9): `name-mismatch` otherwise. */
async function adminDeleteGroup(actor: string, data: unknown) {
  const input = parse(DeleteGroupInput, data);
  await requireTeam(input.groupId);
  const deleted: { before?: { name: string; memberCount: number } } = {};
  await deleteGroupNamed(input.groupId, input.confirmName, actor, (before) => {
    deleted.before = before;
    return audit({
      actorId: actor,
      action: 'deleteGroup',
      groupId: input.groupId,
      targetType: 'group',
      targetId: input.groupId,
      before,
    });
  });
  // ADMIN-9: super admins hear about every deleted team, in one email for a
  // delete of several (#203), which passes alert: false for each.
  if (deleted.before && input.alert) {
    await alertTeamDeleted({ groupId: input.groupId, ...deleted.before, actorUid: actor, bySuperAdmin: true });
  }
  return { ok: true };
}

/**
 * The one email for teams deleted together from the panel's list (#203,
 * ADMIN-9), sent after the last of them. Each team's name and member count
 * come from its deleteGroup entry in the audit log, by this super admin;
 * a team that still exists, or has no such entry, is left out. Returns how
 * many it named.
 */
async function adminAlertTeamsDeleted(actor: string, data: unknown) {
  const { groupIds } = parse(AlertTeamsDeletedInput, data);
  const teams: { name: string; memberCount: number }[] = [];
  for (const groupId of new Set(groupIds)) {
    const [group, entries] = await Promise.all([
      db().collection(Collections.groups).doc(groupId).get(),
      db()
        .collection(Collections.auditLogs)
        .where('groupId', '==', groupId)
        .orderBy('createdAt', 'desc')
        .limit(5)
        .get(),
    ]);
    if (group.exists) continue;
    const entry = entries.docs.find((d) => d.get('action') === 'deleteGroup' && d.get('actorId') === actor);
    if (!entry) continue;
    const before = (entry.get('before') ?? {}) as { name?: unknown; memberCount?: unknown };
    teams.push({
      name: typeof before.name === 'string' ? before.name : 'A team',
      memberCount: typeof before.memberCount === 'number' ? before.memberCount : 0,
    });
  }
  await alertTeamsDeleted({ teams, actorUid: actor });
  return { count: teams.length };
}

/**
 * The owner of each of [groupIds], with their email (#203): the profile's,
 * else the sign-in's, else null. For Copy owners' emails on the list.
 */
async function adminOwnerEmails(actor: string, data: unknown) {
  return { rows: await ownerEmails(parse(OwnerEmailsInput, data).groupIds) };
}

// ---- Tags (#203, ADMIN-18) ----------------------------------------------------

/** Every tag on teams, or on people, with how many have it, A to Z. */
async function adminListTags(actor: string, data: unknown) {
  return { rows: await listTags(parse(TagKindInput, data).kind) };
}

/**
 * Puts tags on and takes them off up to 100 teams or people at once (#203).
 * Each one whose tags changed gets an audit entry with them before and
 * after; nothing changed writes nothing. Returns how many changed.
 */
async function adminEditTags(actor: string, data: unknown) {
  const input = parse(EditTagsInput, data);
  const changed = await editTags(input.kind, input.ids, input.add, input.remove, actor);
  for (const c of changed) {
    await audit({
      actorId: actor,
      action: 'setTags',
      groupId: input.kind === 'team' ? c.id : undefined,
      targetType: input.kind === 'team' ? 'group' : 'user',
      targetId: c.id,
      before: { tags: c.before },
      after: { tags: c.after },
    });
  }
  return { changed: changed.length };
}

// ---- Audit log (ADMIN-6) -----------------------------------------------------

/**
 * The audit log sorted by any column either way (ADMIN-6): { rows,
 * nextCursor }. Newest first, the app reads auditLogs itself.
 */
async function adminListAudit(actor: string, data: unknown) {
  return listAudit(parse(ListAuditInput, data ?? {}));
}

// ---- Users (ADMIN-4) ---------------------------------------------------------

/** A page of people (ADMIN-4): { rows, nextCursor }; a search returns one page of matches. */
async function adminListUsers(actor: string, data: unknown) {
  return listUsers(parse(ListUsersInput, data ?? {}));
}

/** One person's details (ADMIN-4): profile, status, sign-in methods, teams and roles, dates. */
async function adminGetUser(actor: string, data: unknown) {
  return getUser(parse(UidInput, data).uid);
}

/**
 * Creates an added account (ADMIN-4, AUTH-6): a name and an email, no
 * password, and a setup email. With a team, they're added to it (as a
 * member or an admin) and the setup email names the team. An email that
 * already has an account is `already-exists` (add them to a team with
 * adminUpdateUser instead).
 */
async function adminCreateUser(actor: string, data: unknown) {
  const input = parse(CreateUserInput, data);
  if (await uidForEmail(input.email)) throw new HttpsError('already-exists', 'user-exists');
  let uid: string;
  if (input.groupId) {
    await requireTeam(input.groupId);
    // The team's flow creates the account, adds them, and sends the
    // setup email that names the team.
    const result = await addMembersByEmail(
      input.groupId,
      { uid: actor, name: await actorName(actor) },
      [{ name: input.displayName, email: input.email }],
      { superAdmin: true },
    );
    uid = (await uidForEmail(input.email)) ?? '';
    if (result.problems.length || !uid) throw new HttpsError('internal', 'Could not create the account.');
    if (input.role === 'admin') await setMemberRole(input.groupId, uid, 'admin');
  } else {
    uid = (await findOrProvisionUser(input.email, input.displayName)).uid;
    await sendAccountSetupEmail(input.email, await actorName(actor), { uid, name: input.displayName, byUid: actor });
  }
  await audit({
    actorId: actor,
    action: 'createUser',
    groupId: input.groupId,
    targetType: 'user',
    targetId: uid,
    after: {
      email: input.email,
      displayName: input.displayName,
      groupId: input.groupId ?? null,
      role: input.groupId ? (input.role ?? 'member') : null,
    },
  });
  // The app says a setup email went, unless the address is blocked (#215).
  return { uid, emailBlocked: await isEmailBlocked(input.email) };
}

/** Renames someone and/or adds them to a team (ADMIN-4); `already-member` if they're on it. */
async function adminUpdateUser(actor: string, data: unknown) {
  const input = parse(UpdateUserInput, data);
  const before: Record<string, unknown> = {};
  const after: Record<string, unknown> = {};
  if (input.addToGroup) {
    // Checked first, so a refused add doesn't leave a half-made change.
    const email = await authEmailOf(input.uid);
    await addToTeam(input.addToGroup.groupId, input.uid, email, input.addToGroup.role, actor);
    after.addedTo = input.addToGroup;
  }
  if (input.displayName !== undefined) {
    before.displayName = await setDisplayName(input.uid, input.displayName);
    after.displayName = input.displayName;
  }
  await audit({
    actorId: actor,
    action: 'updateUser',
    groupId: input.addToGroup?.groupId,
    targetType: 'user',
    targetId: input.uid,
    before,
    after,
  });
  return { ok: true };
}

/**
 * Disables (signing them out everywhere) or re-enables an account
 * (ADMIN-4). You can't disable yourself (`cannot-disable-self`), nor the
 * last super admin who can sign in (`last-super-admin`).
 */
async function adminSetUserDisabled(actor: string, data: unknown) {
  const input = parse(SetDisabledInput, data);
  if (input.disabled && input.uid === actor) throw new HttpsError('failed-precondition', 'cannot-disable-self');
  const before = input.disabled
    ? await disableAccount(actor, input.uid)
    : await setAccountDisabled(input.uid, false);
  await audit({
    actorId: actor,
    action: input.disabled ? 'disableUser' : 'enableUser',
    targetType: 'user',
    targetId: input.uid,
    before: { status: before },
    after: { disabled: input.disabled },
  });
  return { ok: true };
}

/** Signs someone out on every device (ADMIN-4, AUTH-9). */
async function adminRevokeSessions(actor: string, data: unknown) {
  const { uid } = parse(UidInput, data);
  await requireAccount(uid);
  await signOutEverywhere(uid);
  await audit({ actorId: actor, action: 'revokeSessions', targetType: 'user', targetId: uid });
  return { ok: true };
}

/** Emails someone a link to choose a new password (ADMIN-4, AUTH-6). The link is never returned. */
async function adminSendPasswordReset(actor: string, data: unknown) {
  const { uid } = parse(UidInput, data);
  await sendPasswordReset(uid, { uid: actor, name: await actorName(actor) });
  await audit({ actorId: actor, action: 'sendPasswordReset', targetType: 'user', targetId: uid });
  return { ok: true };
}

/**
 * Deletes an account and its data as AUTH-10 does (ADMIN-4). Not your own
 * (`cannot-delete-self`; use Settings), and never the last super admin
 * (`last-super-admin`).
 */
async function adminDeleteUser(actor: string, data: unknown) {
  const { uid } = parse(UidInput, data);
  if (uid === actor) throw new HttpsError('failed-precondition', 'cannot-delete-self');
  // Their super admin goes first, under the lock, so the check and the
  // change happen together; the slow data deletion runs after.
  await withSuperAdminLock(actor, async () => {
    await requireCurrentSuperAdmin(actor);
    if (await wouldLeaveNoSuperAdmin(uid)) throw new HttpsError('failed-precondition', 'last-super-admin');
    const user = await auth().getUser(uid).catch(() => undefined);
    if (user?.customClaims?.superAdmin === true) await setSuperAdminClaim(uid, false);
  });
  const profile = await db().collection(Collections.users).doc(uid).get();
  await audit({
    actorId: actor,
    action: 'deleteUser',
    targetType: 'user',
    targetId: uid,
    before: {
      displayName: (profile.get('displayName') as string | undefined) ?? null,
      email: (profile.get('email') as string | undefined) ?? null,
    },
  });
  await deleteAccount(uid);
  return { ok: true };
}

/**
 * Grants or revokes super admin (ADMIN-4). The caller's claim is checked
 * in Auth too, as a revoked super admin's token keeps it for up to an hour
 * (`permission-denied`). The last super admin who can sign in can't be
 * removed (`last-super-admin`); changes happen one at a time, so two
 * super admins stepping down together can't both go. The app
 * force-refreshes the person's token when it's the caller's own.
 */
async function adminSetSuperAdmin(actor: string, data: unknown) {
  const input = parse(SetSuperAdminInput, data);
  const before = await withSuperAdminLock(actor, async () => {
    await requireCurrentSuperAdmin(actor);
    if (!input.superAdmin && (await wouldLeaveNoSuperAdmin(input.uid))) {
      throw new HttpsError('failed-precondition', 'last-super-admin');
    }
    return setSuperAdminClaim(input.uid, input.superAdmin);
  });
  await audit({
    actorId: actor,
    action: input.superAdmin ? 'grantSuperAdmin' : 'revokeSuperAdmin',
    targetType: 'user',
    targetId: input.uid,
    before: { superAdmin: before },
    after: { superAdmin: input.superAdmin },
  });
  return { ok: true };
}

// ---- Reports (ADMIN-5) -------------------------------------------------------

/** A page of reports from every team with one status, newest first (ADMIN-5): { rows, nextCursor }. */
async function adminListReports(actor: string, data: unknown) {
  return listReports(parse(ListReportsInput, data ?? {}));
}

/**
 * Acts on a report from any team and closes it with a note (ADMIN-5,
 * SAFE-4): delete the reported message or document, remove the person from
 * the team, disable their account, suspend the team, or dismiss. The
 * report is closed first, in a transaction, so a second resolve is refused
 * (`already-resolved`) before it can act; if the action then fails, the
 * report goes back to open. The action goes through its own domain; the
 * report records it. A refused or failed attempt is audited too
 * (resolveReportRefused, with why).
 */
async function adminResolveReport(actor: string, data: unknown) {
  const input = parse(ResolveReportInput, data);
  try {
    return await resolveReport(actor, input);
  } catch (e) {
    await audit({
      actorId: actor,
      action: 'resolveReportRefused',
      targetType: 'report',
      targetId: input.reportId,
      after: { action: input.action, note: input.note, refused: e instanceof HttpsError ? e.message : 'error' },
    });
    throw e;
  }
}

async function resolveReport(
  actor: string,
  input: { reportId: string; action: ReportAction; note: string },
): Promise<{ ok: true; resolution: string }> {
  // A quick refusal for a report that's gone or closed; closeReport makes
  // the same check in its transaction.
  const report = await openReport(input.reportId);
  const groupId = String(report.groupId ?? '');
  const subjectId = String(report.subjectId ?? '');
  const resolution = resolutionFor(input.action, String(report.targetType));
  if (!resolution) throw new HttpsError('failed-precondition', 'nothing-to-delete');
  if (input.action === 'disableUser') {
    if (!subjectId) throw new HttpsError('failed-precondition', 'no-subject');
    if (subjectId === actor) throw new HttpsError('failed-precondition', 'cannot-disable-self');
  }
  // A direct conversation (CHAT-19) has nobody to remove and no team to
  // suspend: deleting the message, disabling the person, or dismissing.
  if (input.action === 'removeMember' || input.action === 'suspendTeam') {
    const group = await db().collection(Collections.groups).doc(groupId).get();
    if (group.get('kind') === 'direct') throw new HttpsError('failed-precondition', 'direct-message');
  }

  // Claim it: only one resolve gets past this.
  await closeReport(input.reportId, {
    status: input.action === 'dismiss' ? 'dismissed' : 'actioned',
    resolution,
    note: input.note,
    resolvedBy: actor,
  });
  try {
    switch (input.action) {
      case 'deleteContent':
        if (report.targetType === 'message') {
          const message = await db().collection(Collections.messages).doc(String(report.targetId)).get();
          if (message.exists && message.get('groupId') === groupId && message.get('type') !== 'system') {
            await eraseMessage(message.id, actor, 'admin');
          }
        } else {
          await deleteDocumentOf(groupId, String(report.targetId));
        }
        break;
      case 'removeMember': {
        const role = await roleOf(groupId, subjectId);
        if (role === 'owner') throw new HttpsError('failed-precondition', 'owner');
        if (role) await removeFromTeam(groupId, subjectId, actor);
        break;
      }
      case 'disableUser':
        await disableAccount(actor, subjectId);
        break;
      case 'suspendTeam':
        await setGroupSuspended(groupId, true);
        break;
      case 'dismiss':
        break;
    }
  } catch (e) {
    await reopenReport(input.reportId, actor, String(report.excerpt ?? ''));
    throw e;
  }

  await audit({
    actorId: actor,
    action: input.action === 'dismiss' ? 'dismissReport' : 'actionReport',
    groupId,
    targetType: 'report',
    targetId: input.reportId,
    before: { status: 'open', targetType: report.targetType, targetId: report.targetId, subjectId },
    after: { action: input.action, resolution, note: input.note },
  });
  return { ok: true, resolution };
}

// ---- Platform settings (ADMIN-7) ---------------------------------------------

/**
 * Saves the platform settings to config/app (ADMIN-7): who may create
 * teams and how many a day, the default storage limit, the largest upload,
 * the support email, and the announcement banner (null removes it).
 */
async function adminUpdateConfig(actor: string, data: unknown) {
  const input = parse(UpdateConfigInput, data);
  const { before, after, teamsUpdated } = await updateConfig(input);
  await audit({ actorId: actor, action: 'updateConfig', targetType: 'config', targetId: 'app', before, after });
  return { ok: true, teamsUpdated };
}

/** #88: saves the colors a super admin changed in a Boot Camp Mix scheme. */
async function adminSaveCampTheme(actor: string, data: unknown) {
  const input = parse(SaveCampThemeInput, data);
  const { before, after } = await saveCampTheme(input);
  await audit({
    actorId: actor,
    action: 'saveCampTheme',
    targetType: 'theme',
    targetId: input.scheme,
    before: before ?? undefined,
    after: after ?? undefined,
  });
  return { ok: true };
}

/** #88: puts a Boot Camp Mix scheme back as it ships. */
async function adminResetCampTheme(actor: string, data: unknown) {
  const { scheme } = parse(ResetCampThemeInput, data);
  const { before } = await resetCampTheme(scheme);
  await audit({ actorId: actor, action: 'resetCampTheme', targetType: 'theme', targetId: scheme, before: before ?? undefined });
  return { ok: true };
}

/** #128: saves a Boot Camp Mix scheme's twelve custom colors. */
async function adminSaveCampCustomColors(actor: string, data: unknown) {
  const input = parse(SaveCampCustomColorsInput, data);
  const { before, after } = await saveCampCustomColors(input);
  await audit({
    actorId: actor,
    action: 'saveCampCustomColors',
    targetType: 'theme',
    targetId: input.scheme,
    before: before === null ? undefined : { colors: before },
    after: after === null ? undefined : { colors: after },
  });
  return { ok: true };
}

/** #176: saves the dues tags' words, colors and days for everyone. */
async function adminSaveDueTags(actor: string, data: unknown) {
  const input = parse(SaveDueTagsInput, data);
  const { before, after } = await saveDueTags(input);
  await audit({
    actorId: actor,
    action: 'saveDueTags',
    targetType: 'config',
    targetId: 'dueTags',
    before: before ?? undefined,
    after: after ?? undefined,
  });
  return { ok: true };
}

/**
 * #206, ADMIN-20: turns one kill switch on or off. Audited when it moves,
 * and when a save of the uploads switch marked or unmarked teams that a
 * save before it missed.
 */
async function adminSetKillSwitch(actor: string, data: unknown) {
  const input = parse(SetKillSwitchInput, data);
  const r = await setKillSwitch(input, actor);
  if (r.changed || r.teams > 0) {
    await audit({
      actorId: actor,
      action: 'setKillSwitch',
      targetType: 'config',
      targetId: `killSwitches.${input.name}`,
      before: { on: r.before !== null, since: r.before?.since ?? null, by: r.before?.by ?? null },
      after: {
        on: r.after !== null,
        since: r.after?.since ?? null,
        by: r.after?.by ?? null,
        ...(input.name === 'uploads' ? { teams: r.teams } : {}),
      },
    });
  }
  return { ok: true, changed: r.changed, teams: r.teams };
}

/** ADMIN-13 (#193): each platform's minimum app version, and what it may be set to. */
async function adminGetMinVersions() {
  return minVersionsView();
}

/**
 * ADMIN-13 (#193): publishes the minimum app versions to Remote Config.
 * A minimum set too high shuts everyone on that platform out of the app,
 * so the caller's claim is checked in Auth, not only in a token that may
 * be an hour old.
 */
async function adminSetMinVersions(actor: string, data: unknown) {
  const input = parse(SetMinVersionsInput, data);
  await requireCurrentSuperAdmin(actor);
  const { before, after, changed, view } = await setMinVersions(input);
  if (changed) {
    await audit({ actorId: actor, action: 'setMinVersions', targetType: 'config', targetId: 'minVersions', before, after });
  }
  return view;
}

// ---- Blocked emails (ADMIN-21, #215) -------------------------------------------

/** The addresses and domains BattlePlan never emails: { entries, always }. */
async function adminListBlockedEmails() {
  return listBlockedEmails();
}

/**
 * Blocks an address or a domain, and returns it as it was kept (`pattern`)
 * with the whole list. `common-domain` asks for `sure` first (blockEmail).
 */
async function adminBlockEmail(actor: string, data: unknown) {
  const { pattern, view } = await blockEmail(parse(BlockEmailInput, data), actor);
  await audit({ actorId: actor, action: 'blockEmail', targetType: 'config', targetId: 'blockedEmails', after: { pattern } });
  return { pattern, ...view };
}

/** Takes an entry off the list, and returns the whole list. Audited when it was there. */
async function adminUnblockEmail(actor: string, data: unknown) {
  const { pattern } = parse(UnblockEmailInput, data);
  const { removed, view } = await unblockEmail(pattern);
  if (removed) {
    await audit({ actorId: actor, action: 'unblockEmail', targetType: 'config', targetId: 'blockedEmails', before: { pattern } });
  }
  return view;
}

// ---- The one callable (#54) ----------------------------------------------------

/**
 * The panel's actions, by the name the app sends as `op`: each was its own
 * callable, named `admin` and the op, until #54. Each takes the caller (a
 * super admin) and the data that callable took, which it validates itself.
 */
export const ADMIN_OPS: Record<string, (actor: string, data: unknown) => Promise<unknown>> = {
  dashboard: adminDashboard,
  listTeams: adminListTeams,
  getTeam: adminGetTeam,
  openGroup: adminOpenGroup,
  setGroupSuspended: adminSetGroupSuspended,
  archiveGroup: adminArchiveGroup,
  setGroupHidden: adminSetGroupHidden,
  updateGroup: adminUpdateGroup,
  setSpecialScheme: adminSetSpecialScheme,
  setPlan: adminSetPlan,
  savePlan: adminSavePlan,
  planCounts: adminPlanCounts,
  listSpecialTeams: adminListSpecialTeams,
  updatePlayer: adminUpdatePlayer,
  deleteGroup: adminDeleteGroup,
  alertTeamsDeleted: adminAlertTeamsDeleted,
  ownerEmails: adminOwnerEmails,
  listTags: adminListTags,
  editTags: adminEditTags,
  setGroupQuota: adminSetGroupQuota,
  listAudit: adminListAudit,
  listUsers: adminListUsers,
  getUser: adminGetUser,
  createUser: adminCreateUser,
  updateUser: adminUpdateUser,
  setUserDisabled: adminSetUserDisabled,
  revokeSessions: adminRevokeSessions,
  sendPasswordReset: adminSendPasswordReset,
  deleteUser: adminDeleteUser,
  setSuperAdmin: adminSetSuperAdmin,
  listReports: adminListReports,
  resolveReport: adminResolveReport,
  updateConfig: adminUpdateConfig,
  saveCampTheme: adminSaveCampTheme,
  resetCampTheme: adminResetCampTheme,
  saveCampCustomColors: adminSaveCampCustomColors,
  saveDueTags: adminSaveDueTags,
  setKillSwitch: adminSetKillSwitch,
  getMinVersions: adminGetMinVersions,
  setMinVersions: adminSetMinVersions,
  listBlockedEmails: adminListBlockedEmails,
  blockEmail: adminBlockEmail,
  unblockEmail: adminUnblockEmail,
};

/**
 * The Super Admin Panel's one callable (#54): `{ op, data }`, op one of
 * ADMIN_OPS. Super admins only, checked before the op is looked at. Its
 * options are the widest any op needs: the email key (adding people,
 * password resets) and 9 minutes for deleteGroup.
 */
export const admin = onCall({ secrets: [resendApiKey], timeoutSeconds: 540 }, async (request) => {
  const actor = requireSuperAdmin(request);
  return runOp('admin', ADMIN_OPS, request.data, (op, data) => op(actor, data));
});
