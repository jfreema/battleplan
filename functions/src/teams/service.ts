// Teams domain service: owns groups and groupMembers (ARCH §6.4).
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';
import { HttpsError } from 'firebase-functions/v2/https';
import { createHash, randomUUID } from 'node:crypto';
import { findOrProvisionUser, sendSetupEmail } from '../accounts/service.js';
import { KILL_SWITCH_CODES, readKillSwitches, requireSwitchOff, stops } from '../admin/kill_switches.js';
import { tryDeleteCalendarLinksOf } from '../calendar/service.js';
import { joinedLine, nameJoinLines, postSystemMessage } from '../chat/service.js';
import { deleteDuesAdmin } from '../dues/admins.js';
import { renameDueCharges } from '../dues/service.js';
import { isEmailBlocked } from '../email/blocklist.js';
import { emailRoom } from '../email/budget.js';
import { deleteLedgerAccess, handOverLedger } from '../ledger/service.js';
import { sendEmail } from '../email/service.js';
import { addedToTeamEmail } from '../email/templates.js';
import { teamUrl } from '../links/service.js';
import { removeTeamNotifications, sendIconNumbers, trySend } from '../notify/service.js';
import { removeGuardianFromTeam } from '../players/service.js';
import { hideReportsAbout } from '../safety/service.js';
import { tryClearAssignmentsOf } from '../schedule/assignments.js';
import { answersWaitingFor } from '../schedule/waiting.js';
import { db, storage } from '../shared/admin.js';
import { forEachPage } from '../shared/batch.js';
import {
  Collections,
  Limits,
  notificationLevelValues,
  PESTER_DAYS,
  PESTER_HOURS,
  specialSchemeValues,
  type NotificationLevel,
  type SpecialScheme,
  type TeamPlan,
} from '../shared/constants.js';
import { groupMemberId } from '../shared/ids.js';
import { teamCountOf, teamMembershipsOf, type Role } from '../shared/roles.js';
import { leaveDirectChats, updateDirectPeople } from './direct.js';
import { planHas, planOf, planQuotaMb, readPlans, type Plans } from './plans.js';
import { endReadOnly, forgetReadOnly, leftReadOnlyRef, readOnlyMarkOf } from './read_only.js';
import { hiddenMarkOf, isHidden, teamStatus } from './status.js';
import { defaultQuotaMbOf, followsDefaultQuota, MB, quotaBytesOf } from './storage.js';

interface MemberRow {
  uid: string;
  role: string;
  joinedAt?: FirebaseFirestore.Timestamp;
  /** Added by email and hasn't signed in yet: "Not joined yet" (AUTH-6). */
  pending?: boolean;
}

/**
 * Picks who takes over a team when its owner leaves (AUTH-10): the
 * member the owner picked if they're still on the team, else the
 * longest-serving admin, else the longest-serving member, else nobody,
 * and the team is archived. Only people who have joined count: someone
 * added by email who never signed in ("Not joined yet") is never picked,
 * as the app's own pickers never offer them, and a team with nobody else
 * who has joined is archived, as the app's delete dialog says (#148).
 */
export function nextOwner(members: MemberRow[], leavingUid: string, picked?: string): string | null {
  const others = members.filter((m) => m.uid !== leavingUid && m.pending !== true);
  if (picked && others.some((m) => m.uid === picked)) return picked;
  const byTenure = (a: MemberRow, b: MemberRow) =>
    (a.joinedAt?.toMillis() ?? 0) - (b.joinedAt?.toMillis() ?? 0);
  const admins = others.filter((m) => m.role === 'admin').sort(byTenure);
  if (admins.length) return admins[0].uid;
  const rest = others.sort(byTenure);
  return rest.length ? rest[0].uid : null;
}

/**
 * Removes a deleted account from every team: owned teams pass to the next
 * owner (or are archived when nobody is left), then all memberships go.
 * [newOwners] maps a team ID to the member its owner picked (AUTH-10).
 * Their direct conversations go read-only for the other person, or are
 * deleted when nobody is left in them (CHAT-19).
 */
export async function removeAccountFromTeams(uid: string, newOwners: Record<string, string> = {}): Promise<void> {
  const memberships = await teamMembershipsOf(uid).get();

  for (const m of memberships.docs) {
    const groupId = m.get('groupId') as string;
    const groupRef = db().collection(Collections.groups).doc(groupId);
    if (m.get('role') === 'owner') {
      const members = await db()
        .collection(Collections.groupMembers)
        .where('groupId', '==', groupId)
        .limit(500)
        .get();
      const heir = nextOwner(
        members.docs.map((d) => d.data() as MemberRow),
        uid,
        newOwners[groupId],
      );
      if (heir) {
        await db().batch()
          .update(groupRef, { ownerId: heir, updatedAt: FieldValue.serverTimestamp() })
          .update(db().collection(Collections.groupMembers).doc(groupMemberId(groupId, heir)), {
            role: 'owner',
            // An owner isn't read-only (#218).
            ...endReadOnly(members.docs.find((d) => d.get('uid') === heir)?.data()),
          })
          .commit();
        // The heir sees the ledger as its owner (#182); the old owner is gone.
        // As owner they run the dues too, so a Dues Admin record goes.
        await handOverLedger(groupId, null, heir);
        await deleteDuesAdmin(groupId, heir);
        await hideReportsAbout(groupId, heir);
      } else {
        const team = (await groupRef.get()).data();
        await groupRef.update({
          archivedAt: FieldValue.serverTimestamp(),
          status: teamStatus({ archivedAt: true, suspendedAt: team?.suspendedAt, hiddenAt: team?.hiddenAt }),
          updatedAt: FieldValue.serverTimestamp(),
        });
      }
    }
    await m.ref.delete();
    await deleteSharedContact(groupId, uid);
    await deleteLedgerAccess(groupId, uid);
    await deleteDuesAdmin(groupId, uid);
    await refreshMemberCount(groupId).catch(() => undefined);
  }
  await forgetReadOnly(uid);
  // A conversation left empty is deleted, marked first so a Storage error
  // leaves it for finishTeamDeletions rather than half gone (TEAM-9).
  await leaveDirectChats(uid, async (groupId) => {
    await db()
      .collection(Collections.groups)
      .doc(groupId)
      .update({ deletingAt: FieldValue.serverTimestamp(), deletingBy: uid })
      .catch(() => undefined);
    await deleteGroupData(groupId);
  });
}


/**
 * The profile fields a new membership copies (ARCH §6.2 `groupMembers`):
 * name, photo, and icon color (SET-8). Takes a profile or a FoundUser; no
 * color means the app's hashed one.
 */
export function memberSnapshotOf(p: {
  displayName: string;
  photoPath: string | null;
  avatarColor?: string | null;
}): { displayName: string; photoPath: string | null; avatarColor: string | null } {
  return { displayName: p.displayName, photoPath: p.photoPath, avatarColor: p.avatarColor ?? null };
}

/**
 * Where team notifications start for someone joining a team (TEAM-5,
 * NOTIF-3): the level its admins picked for new members
 * (`groups.newMemberNotificationLevel`), or All activity when they haven't
 * picked one or the stored value isn't one of the three. [group] is the
 * team document's data. Every way in uses it: the team link and email
 * invites, being added by email, and being linked to a player. The owner
 * who creates a team starts on All activity, and a new season keeps each
 * member's own level.
 */
export function newMemberLevelOf(group: FirebaseFirestore.DocumentData | undefined): NotificationLevel {
  const level: unknown = group?.newMemberNotificationLevel;
  return (notificationLevelValues as readonly unknown[]).includes(level) ? (level as NotificationLevel) : 'all';
}

/**
 * Copies a person's name, photo, and icon color onto their memberships, the
 * cache the roster and message author snapshots read (ARCH §6.2
 * `groupMembers`), and onto their direct conversations, for the other
 * person (CHAT-19). Every membership, teams and conversations alike, a
 * page at a time. Their own shares of a group's dues take the new name
 * too (DUES-2).
 */
export async function updateMemberSnapshots(
  uid: string,
  displayName: string,
  photoPath: string | null,
  avatarColor: string | null,
): Promise<void> {
  await forEachPage(db().collection(Collections.groupMembers).where('uid', '==', uid), (batch, d) =>
    batch.update(d.ref, { displayName, photoPath, avatarColor }),
  );
  await updateDirectPeople(uid, { name: displayName.trim(), photoPath, avatarColor });
  await renameDueCharges('member', uid, displayName);
  // Join lines from before they had a name say who joined (#101).
  await nameJoinLines(uid, displayName);
}

export interface NewGroup {
  name: string;
  /** A team, or a basic group: no players, guardians, or Plays (TEAM-14). */
  kind?: 'team' | 'group';
  sport: string;
  color?: string;
  timeZone: string;
  description?: string;
}

/** Defaults for a new team's settings (TEAM-5). */
export const DEFAULT_SETTINGS = {
  membersCanCreateEvents: false,
  membersCanCreatePolls: true,
  membersCanUploadDocs: true,
  membersCanInvite: true,
  allowMaybe: true,
  membersCanSeePeople: true,
  filterLanguage: true,
  // Reminders are off until a team or an event turns them on (owner's
  // request 2026-11-01).
  defaultReminderOffsets: [],
};

/**
 * The team ID for one create attempt (TEAM-1): the same for every retry of
 * it by the same person, and unguessable without their requestId. Twenty
 * hex characters, like Firestore's own IDs in length.
 */
export function teamIdFor(uid: string, requestId: string): string {
  return createHash('sha256').update(`${uid}:${requestId}`).digest('hex').slice(0, 20);
}

/**
 * Creates a team with its creator as owner (TEAM-1). Callers check who may
 * create teams; this only writes the group and the owner's membership.
 */
export async function createGroup(
  uid: string,
  owner: { displayName: string; photoPath: string | null; avatarColor?: string | null },
  input: NewGroup,
  quotaMb: number,
  id?: string,
): Promise<string> {
  // [id] (teamIdFor) makes a retried attempt land on the same team; create
  // fails with ALREADY_EXISTS (code 6) rather than overwrite it.
  const ref = id ? db().collection(Collections.groups).doc(id) : db().collection(Collections.groups).doc();
  const now = FieldValue.serverTimestamp();
  const name = input.name.trim();
  await db()
    .batch()
    .create(ref, {
      name,
      nameLower: name.toLowerCase(),
      description: input.description?.trim() ?? '',
      photoPath: null,
      color: input.color ?? null,
      // A group has no sport (TEAM-14).
      sport: input.kind === 'group' ? 'other' : input.sport,
      // A team has players; a basic group doesn't, and has no Plays
      // (TEAM-14).
      kind: input.kind ?? 'team',
      ownerId: uid,
      createdBy: uid,
      timeZone: input.timeZone,
      settings: DEFAULT_SETTINGS,
      memberCount: 1,
      playerCount: 0,
      lastMessageAt: null,
      lastMessagePreview: null,
      // Every team gets the same limit (STORE-1); only adminSetGroupQuota
      // changes it (STORE-6).
      storageBytes: 0,
      storageQuotaBytes: quotaMb * 1024 * 1024,
      storageAlert: 'none',
      archivedAt: null,
      suspendedAt: null,
      status: 'active',
      createdAt: now,
      updatedAt: now,
      schemaVersion: 1,
    })
    .set(db().collection(Collections.groupMembers).doc(groupMemberId(ref.id, uid)), {
      groupId: ref.id,
      uid,
      role: 'owner',
      title: null,
      // Nobody coaches a basic group (TEAM-14); a team's owner does unless
      // it says otherwise.
      ...(input.kind === 'group' ? { coach: false } : {}),
      ...memberSnapshotOf(owner),
      playerSummary: null,
      notificationLevel: 'all',
      mutedUntil: null,
      lastReadAt: now,
      lastPostedAt: null,
      joinedAt: now,
      addedBy: uid,
    })
    .commit();
  return ref.id;
}

/** Who may change whom (SPEC §3): admins promote; only the owner or a super admin demotes. */
export function canChangeRole(
  actor: 'owner' | 'admin' | 'superAdmin',
  targetRole: 'owner' | 'admin' | 'member',
  newRole: 'admin' | 'member',
): boolean {
  if (targetRole === 'owner') return false; // ownership moves only by transfer
  if (newRole === 'admin') return true;
  return actor === 'owner' || actor === 'superAdmin';
}

/** Who may remove whom (SPEC §3): admins remove non-admins; the owner and super admins remove anyone but the owner. */
export function canRemove(
  actor: 'owner' | 'admin' | 'superAdmin',
  targetRole: 'owner' | 'admin' | 'member',
): boolean {
  if (targetRole === 'owner') return false;
  if (targetRole === 'admin') return actor === 'owner' || actor === 'superAdmin';
  return true;
}

/**
 * Deletes the phone and email someone shared with a team (TEAM-10, #45),
 * kept apart from their membership: leaving, being removed, and deleting
 * the account take it away with the membership.
 */
export async function deleteSharedContact(groupId: string, uid: string): Promise<void> {
  await db().collection(Collections.memberContacts).doc(groupMemberId(groupId, uid)).delete();
}

/**
 * Puts the phone number on someone's profile (#157) on every team they
 * share a phone with (TEAM-10), so it's one number wherever it shows,
 * archived teams too. With none on the profile any more, those teams stop
 * showing a phone, and a record left with neither phone nor email is
 * deleted, as Stop sharing does. Teams they share only an email with, or
 * nothing, stay as they are: sharing is still each team's choice. Returns
 * how many records changed.
 */
export async function updateSharedPhones(uid: string, phone: string | null): Promise<number> {
  let changed = 0;
  await forEachPage(db().collection(Collections.memberContacts).where('uid', '==', uid), (batch, d) => {
    const shared = d.get('phone') ?? null;
    if (shared == null || shared === phone) return;
    changed++;
    if (phone == null && d.get('email') == null) batch.delete(d.ref);
    else batch.update(d.ref, { phone, updatedAt: FieldValue.serverTimestamp() });
  });
  return changed;
}

/**
 * Takes back every member's own color scheme for a team (SET-2, #73): the
 * `colorScheme` each picked in Team settings → Color scheme, so everyone
 * sees the team's default, or with none their own default, until they pick
 * again. Pages through the team's memberships, 400 to a batch. Returns how
 * many it took back.
 */
export async function clearColorSchemePicks(groupId: string): Promise<number> {
  let cleared = 0;
  await forEachPage(db().collection(Collections.groupMembers).where('groupId', '==', groupId), (batch, doc) => {
    if (doc.get('colorScheme') == null) return;
    // And which special edition scheme the pick was made over (#200).
    batch.update(doc.ref, { colorScheme: FieldValue.delete(), colorSchemeOver: FieldValue.delete() });
    cleared++;
  });
  return cleared;
}

// ---- Plans (#201, #205) --------------------------------------------------------
// A team's plan is `groups.plan` (planOf, in ./plans.ts, with what each
// plan has).

/** A team's Pester mode (#202), as its admins set it. */
export interface PesterSettings {
  /** Turned on, on a team whose plan has it. */
  on: boolean;
  /** How many days before an event the daily reminders start. */
  days: number;
  /** How many hours before an event the hourly pushes and emails start, up to 24 (#207). */
  hours: number;
}

/**
 * A team's Pester mode (#202): on only for a team (a basic group has
 * none) whose plan has it in [plans] (#205; Premium as the app ships) that
 * turned it on (`groups.pesterMode`), with the days and hours its admins
 * picked (`pesterDays`, `pesterHours`, each one of the choices), or the
 * defaults, 3 and 3, where they haven't.
 */
export function pesterOf(group: FirebaseFirestore.DocumentData | undefined, plans: Plans): PesterSettings {
  const pick = (value: unknown, choices: readonly number[], fallback: number) =>
    typeof value === 'number' && choices.includes(value) ? value : fallback;
  return {
    on: group?.pesterMode === true && (group.kind ?? 'team') === 'team' && planHas(group, 'pesterMode', plans),
    days: pick(group?.pesterDays, PESTER_DAYS, Limits.pesterDaysDefault),
    hours: pick(group?.pesterHours, PESTER_HOURS, Limits.pesterHoursDefault),
  };
}

/**
 * What [setPlan] changed, for the audit log: the plan, what the new plan
 * hasn't got that was turned off, and the storage limit that followed.
 */
export interface PlanChange {
  plan: TeamPlan;
  /** The special edition scheme that was on, when the move turned it off. */
  specialScheme?: SpecialScheme | null;
  /** Pester mode, when the move turned it off. */
  pesterMode?: boolean;
  /** The team's storage limit in MB, when it followed the new plan's (#205). */
  storageMb?: number;
}

/**
 * Puts a team on a plan (#201). Free is no field at all, so a team that
 * was never given one is untouched. In the same write the team follows
 * what its new plan has (#205, config/app.plans): a feature the plan
 * hasn't got is turned off (the special edition scheme that's on, which
 * puts its colors back as [setSpecialScheme] does, and Pester mode, whose
 * days and hours stay for when it comes back), and a team without its own
 * storage limit (STORE-6) takes the new plan's. A feature the new plan has
 * is never turned on. The plan it's already on changes nothing. No client
 * writes the field (the rules leave it out). Returns what changed, before
 * and after; the caller updates the storage warning when the limit moved.
 */
export async function setPlan(groupId: string, plan: TeamPlan): Promise<{ before: PlanChange; after: PlanChange }> {
  const ref = db().collection(Collections.groups).doc(groupId);
  const { plans, config } = await readPlans();
  const platformMb = defaultQuotaMbOf(config);
  return db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) throw new HttpsError('not-found', 'No such team.');
    const before: PlanChange = { plan: planOf(group.data()) };
    const after: PlanChange = { plan };
    if (before.plan === plan) return { before, after };
    const update: Record<string, unknown> = {
      plan: plan === 'free' ? FieldValue.delete() : plan,
      updatedAt: FieldValue.serverTimestamp(),
    };
    const has = plans[plan].features;
    const special = specialSchemeOf(group.data());
    if (!has.specialSchemes && special !== null) {
      before.specialScheme = special;
      after.specialScheme = null;
      update.specialScheme = FieldValue.delete();
    }
    if (!has.pesterMode && group.get('pesterMode') === true) {
      before.pesterMode = true;
      after.pesterMode = false;
      update.pesterMode = false;
    }
    // The storage limit follows the plan's, unless the team has its own.
    const fromMb = planQuotaMb(before.plan, plans, platformMb);
    const toMb = planQuotaMb(plan, plans, platformMb);
    if (fromMb !== toMb) {
      const follows = followsDefaultQuota(group.data(), [fromMb, platformMb, toMb]);
      if (follows === 'mark') update.storageQuotaCustom = true;
      if (follows === 'follows' && quotaBytesOf(group.data()) !== toMb * MB) {
        before.storageMb = Math.round(quotaBytesOf(group.data()) / MB);
        after.storageMb = toMb;
        update.storageQuotaBytes = toMb * MB;
      }
    }
    tx.update(ref, update);
    return { before, after };
  });
}

/** The special edition scheme that's on for a team (#200), from its `specialScheme`, or null. */
export function specialSchemeOf(group: FirebaseFirestore.DocumentData | undefined): SpecialScheme | null {
  const scheme: unknown = (group?.specialScheme as FirebaseFirestore.DocumentData | undefined)?.scheme;
  return (specialSchemeValues as readonly unknown[]).includes(scheme) ? (scheme as SpecialScheme) : null;
}

/**
 * Turns a special edition color scheme on for a team, or off with null
 * (#200, the owner 2026-12-20: "allow super admins to make them available
 * to teams temporarily ... once the team's default theme gets disabled the
 * team should revert back to the theme is was before the switch"). It's
 * kept apart from the team's own default (`colorScheme`) and every
 * member's pick, which are never touched: `specialScheme` is
 * `{ scheme, since, by }`, the apps draw the team in it while it's there,
 * and taking it away is the whole revert. `since` is to the millisecond,
 * so a member's pick made over it (`groupMembers.colorSchemeOver`, that
 * time as a number) names it the same on every platform: a pick from
 * before is overridden, and one made after shows again. Turning on the one
 * that's already on changes nothing, so it doesn't override picks a second
 * time. No client writes the field (the rules leave it out). Only a team
 * whose plan has them takes one (#201, #205, `not-in-plan`); turning one
 * off is always allowed. A super admin turns one on through the admin
 * callable, and the team's own admins through `setTeamSpecialScheme`
 * (#208), the same switch. Returns the scheme before and after.
 */
export async function setSpecialScheme(
  groupId: string,
  scheme: SpecialScheme | null,
  by: string,
): Promise<{ before: SpecialScheme | null; after: SpecialScheme | null }> {
  const ref = db().collection(Collections.groups).doc(groupId);
  const { plans } = await readPlans();
  return db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) throw new HttpsError('not-found', 'No such team.');
    const before = specialSchemeOf(group.data());
    // The special editions come with a plan that has them (#201, #205).
    if (scheme !== null && before !== scheme && !planHas(group.data(), 'specialSchemes', plans)) {
      throw new HttpsError('failed-precondition', 'not-in-plan');
    }
    if (before !== scheme) {
      tx.update(ref, {
        specialScheme: scheme === null ? FieldValue.delete() : { scheme, since: Timestamp.fromMillis(Date.now()), by },
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    return { before, after: scheme };
  });
}

/**
 * Recomputes a team's member count (D12: recompute, never increment), and
 * how many of them are read-only (#218), whom a basic group's "7/12 going"
 * and "3 haven't answered" leave out, since nobody there answers for them.
 */
export async function refreshMemberCount(groupId: string): Promise<void> {
  const members = db().collection(Collections.groupMembers).where('groupId', '==', groupId);
  const [all, readOnly] = await Promise.all([
    members.count().get(),
    members.where('readOnly', '==', true).count().get(),
  ]);
  await db()
    .collection(Collections.groups)
    .doc(groupId)
    .update({ memberCount: all.data().count, readOnlyCount: readOnly.data().count });
}

/**
 * Clears a former member's notification-center items for the team, and
 * takes the answers it waited for off their icon (#228); a failure only
 * logs.
 */
export async function clearTeamNotifications(groupId: string, uid: string): Promise<void> {
  await removeTeamNotifications(groupId, uid).catch((e) =>
    logger.warn('team_notifications_cleanup_failed', { groupId, uid, error: String(e) }),
  );
  await sendIconNumbers([uid], answersWaitingFor);
}

/**
 * Takes someone off a team (TEAM-3, SAFE-4): the membership, their
 * guardian links and requests there, the member count, "Sam was removed" in chat, and their center items for the team.
 * Their tasks on the team's events open again (SCHED-15).
 * Callers check who may remove whom (canRemove). Returns the role they had,
 * or null when they weren't on the team.
 */
export async function removeFromTeam(groupId: string, uid: string, actorUid: string): Promise<Role | null> {
  const ref = db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid));
  const target = await ref.get();
  if (!target.exists) return null;
  await ref.delete();
  await deleteSharedContact(groupId, uid);
  // Their ledger access goes too (#182), and their Dues Admin record.
  await deleteLedgerAccess(groupId, uid);
  await deleteDuesAdmin(groupId, uid);
  await removeGuardianFromTeam(groupId, uid);
  await refreshMemberCount(groupId);
  const name = (target.get('displayName') as string) || 'Someone';
  await postSystemMessage(groupId, 'removed', `${name} was removed`, actorUid, uid);
  await clearTeamNotifications(groupId, uid);
  await tryDeleteCalendarLinksOf(uid, groupId);
  await tryClearAssignmentsOf(uid, groupId);
  return target.get('role') as Role;
}

/**
 * Changes a member's role (TEAM-4) for a caller that already checked it may
 * (an admin panel add, ADMIN-4). Ownership moves only by transfer. An
 * admin isn't read-only (#218).
 */
export async function setMemberRole(groupId: string, uid: string, role: 'admin' | 'member'): Promise<void> {
  const ref = db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid));
  await db().runTransaction(async (tx) => {
    const member = await tx.get(ref);
    if (!member.exists) throw new HttpsError('not-found', 'Not a member.');
    if (member.get('role') === 'owner') throw new HttpsError('failed-precondition', 'owner');
    tx.update(ref, { role, ...(role === 'admin' ? endReadOnly(member.data()) : {}) });
  });
  if (role === 'admin') {
    await hideReportsAbout(groupId, uid);
    await refreshMemberCount(groupId);
  }
}

/**
 * Makes a basic group a team (TEAM-14): it gets players, guardians,
 * coaches, Plays, and [sport]. Its people, chat, schedule, answers, and
 * documents stay as they are, and everyone's answers so far stay their
 * own. Its owner coaches from now on, as a team's does by default. A
 * team can't become a group (its players would have nowhere to go), so
 * anything but a group is `failed-precondition`, `not-a-group`.
 */
export async function convertGroupToTeam(groupId: string, sport: string): Promise<void> {
  const ref = db().collection(Collections.groups).doc(groupId);
  await db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) throw new HttpsError('not-found', 'No such team.');
    if (group.get('kind') !== 'group') throw new HttpsError('failed-precondition', 'not-a-group');
    // A group's owner was made with coach: false; a team's coaches unless
    // it says otherwise (TEAM-3).
    const ownerId = group.get('ownerId') as string | undefined;
    const owner = ownerId ? db().collection(Collections.groupMembers).doc(groupMemberId(groupId, ownerId)) : null;
    const ownerDoc = owner ? await tx.get(owner) : null;
    tx.update(ref, { kind: 'team', sport, updatedAt: FieldValue.serverTimestamp() });
    if (owner && ownerDoc?.exists && ownerDoc.get('coach') === false) {
      tx.update(owner, { coach: FieldValue.delete() });
    }
  });
}

/**
 * Archives (read-only) or restores a team (TEAM-9). Archiving a team that's
 * already archived keeps the date it was first archived. Returns whether it
 * was archived before, and since when (ISO 8601), for the audit log
 * (ADMIN-6).
 */
export async function setGroupArchived(
  groupId: string,
  archived: boolean,
): Promise<{ archived: boolean; archivedAt: string | null }> {
  const ref = db().collection(Collections.groups).doc(groupId);
  return db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) throw new HttpsError('not-found', 'No such team.');
    const was = group.get('archivedAt') as FirebaseFirestore.Timestamp | null | undefined;
    tx.update(ref, {
      archivedAt: archived ? (was ?? FieldValue.serverTimestamp()) : null,
      status: teamStatus({
        archivedAt: archived || null,
        suspendedAt: group.get('suspendedAt'),
        hiddenAt: group.get('hiddenAt'),
      }),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { archived: was != null, archivedAt: was ? was.toDate().toISOString() : null };
  });
}

/** What a super admin may change on a team's profile and settings (ADMIN-3); the same fields team admins write (TEAM-5, CHAT-18, SET-2). */
export interface GroupEdit {
  name?: string;
  description?: string;
  color?: string | null;
  sport?: string;
  timeZone?: string;
  settings?: Record<string, unknown>;
  chatTheme?: { bubbleColor?: string | null; background?: string; backgroundPath?: string | null };
  /** The team's default color scheme (SET-2), or null for none. */
  colorScheme?: string | null;
  /** Where team notifications start for people who join (TEAM-5, NOTIF-3). */
  newMemberNotificationLevel?: NotificationLevel;
  /** Dues turned on or off (TEAM-17). */
  duesEnabled?: boolean;
  /** The ledger turned on or off (TEAM-17). */
  ledgerEnabled?: boolean;
  /** Fees instead of Dues on the team, or Dues again (#241). */
  duesAsFees?: boolean;
  /** Hide past event reminders turned on or off (#190). */
  hidePastReminders?: boolean;
  /** How close to an event's start a player's Can't go tells the coaches and admins (#197), in hours; 0 is any time. */
  notGoingAlertHours?: number;
  /** Coaches RSVP too turned on or off (#199), on a team. */
  coachesRsvp?: boolean;
  /** Pester mode turned on or off (#202), on a team whose plan has it. */
  pesterMode?: boolean;
  /** How many days before an event Pester mode's daily reminders start (#202). */
  pesterDays?: number;
  /** How many hours before an event Pester mode's hourly pushes start (#202). */
  pesterHours?: number;
  photoPath?: string | null;
  backgroundPath?: string | null;
}

/**
 * Changes a team's profile and settings for a super admin who isn't on it
 * (ADMIN-3); its admins write the same fields directly under the rules'
 * validGroup. Callers validate [edit] the same way. Settings merge into the
 * team's; a background path replaces the chat look's. An archived team is
 * read-only (`archived`, TEAM-9). Returns each changed field before and
 * after, for the audit log.
 */
export async function updateGroupProfile(
  groupId: string,
  edit: GroupEdit,
): Promise<{ before: Record<string, unknown>; after: Record<string, unknown> }> {
  const ref = db().collection(Collections.groups).doc(groupId);
  return db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) throw new HttpsError('not-found', 'No such team.');
    if (group.get('archivedAt') != null) throw new HttpsError('failed-precondition', 'archived');
    const after: Record<string, unknown> = {};
    for (const key of [
      'name',
      'description',
      'color',
      'sport',
      'timeZone',
      'photoPath',
      'colorScheme',
      'newMemberNotificationLevel',
      'duesEnabled',
      'ledgerEnabled',
      'duesAsFees',
      'hidePastReminders',
      'notGoingAlertHours',
      'coachesRsvp',
      'pesterMode',
      'pesterDays',
      'pesterHours',
    ] as const) {
      if (edit[key] !== undefined) after[key] = edit[key];
    }
    // A basic group has no sport (TEAM-14).
    if (group.get('kind') === 'group' && after.sport !== undefined && after.sport !== group.get('sport')) {
      throw new HttpsError('failed-precondition', 'no-sport');
    }
    // Only a team's coaches are asked (#199), as the rules have it: in a
    // basic group everyone already answers for themselves.
    if (after.coachesRsvp !== undefined && (group.get('kind') ?? 'team') !== 'team') {
      throw new HttpsError('failed-precondition', 'not-a-team');
    }
    // Pester mode is a team's too (#202), and comes with a plan that has
    // it (#201, #205), as the rules have it: turning it off is always
    // allowed.
    const pester = after.pesterMode === true || after.pesterDays !== undefined || after.pesterHours !== undefined;
    if (pester && (group.get('kind') ?? 'team') !== 'team') throw new HttpsError('failed-precondition', 'not-a-team');
    if (pester && !planHas(group.data(), 'pesterMode', (await readPlans()).plans)) {
      throw new HttpsError('failed-precondition', 'not-in-plan');
    }
    if (edit.settings) {
      after.settings = { ...((group.get('settings') as Record<string, unknown> | undefined) ?? {}), ...edit.settings };
    }
    if (edit.chatTheme || edit.backgroundPath !== undefined) {
      const theme: Record<string, unknown> = {
        ...(edit.chatTheme ?? (group.get('chatTheme') as Record<string, unknown> | undefined) ?? {}),
      };
      if (edit.backgroundPath !== undefined) theme.backgroundPath = edit.backgroundPath;
      after.chatTheme = theme;
    }
    const before = Object.fromEntries(Object.keys(after).map((k) => [k, group.get(k) ?? null]));
    tx.update(ref, {
      ...after,
      ...(edit.name !== undefined ? { nameLower: edit.name.toLowerCase() } : {}),
      // The first time Coaches RSVP too is turned on, when (#199): a
      // coach's answer counts from then, through off and on again.
      ...(after.coachesRsvp === true && group.get('coachesRsvpSince') == null
        ? { coachesRsvpSince: FieldValue.serverTimestamp() }
        : {}),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { before, after };
  });
}

/**
 * Suspends or unsuspends a team (ADMIN-3, SAFE-4). While suspendedAt is set
 * the rules' isMember fails for everyone on it, so members can't read or
 * write anything and the app shows "This team has been suspended"; only
 * super admins still see it. Returns whether it was suspended before.
 */
export async function setGroupSuspended(groupId: string, suspended: boolean): Promise<boolean> {
  const ref = db().collection(Collections.groups).doc(groupId);
  return db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) throw new HttpsError('not-found', 'No such team.');
    tx.update(ref, {
      suspendedAt: suspended ? FieldValue.serverTimestamp() : null,
      status: teamStatus({
        archivedAt: group.get('archivedAt'),
        suspendedAt: suspended || null,
        hiddenAt: group.get('hiddenAt'),
      }),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return group.get('suspendedAt') != null;
  });
}

/**
 * Archives a team from the Super Admin Panel, or restores it (#203,
 * ADMIN-3): `hiddenAt` and `hiddenBy` on the team, and `teamHidden` on each
 * membership. While it's set the rules' isMember fails for everyone on it
 * (like a suspension), the server takes nothing from them
 * (requireOpenTeam's `team-hidden`), and their apps leave the team out
 * everywhere, from the membership's mark, as if it were deleted. Nothing in
 * it is changed or deleted, and only super admins see it, in the panel.
 * Restoring takes both marks off, so it's back as it was: read-only if its
 * owner had archived it, suspended if it was. Archiving one that's already
 * archived keeps when and by whom. Returns whether it was hidden before,
 * and since when (ISO 8601), for the audit log (ADMIN-6).
 */
export async function setGroupHidden(
  groupId: string,
  hidden: boolean,
  actorUid: string,
): Promise<{ hidden: boolean; hiddenAt: string | null }> {
  const ref = db().collection(Collections.groups).doc(groupId);
  const before = await db().runTransaction(async (tx) => {
    const group = await tx.get(ref);
    if (!group.exists) throw new HttpsError('not-found', 'No such team.');
    const was = group.get('hiddenAt') as FirebaseFirestore.Timestamp | null | undefined;
    if (hidden !== (was != null)) {
      tx.update(ref, {
        hiddenAt: hidden ? FieldValue.serverTimestamp() : null,
        hiddenBy: hidden ? actorUid : null,
        status: teamStatus({
          archivedAt: group.get('archivedAt'),
          suspendedAt: group.get('suspendedAt'),
          hiddenAt: hidden || null,
        }),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    return { hidden: was != null, hiddenAt: was ? was.toDate().toISOString() : null };
  });
  // The team first, so its people lose it at once; then the marks, which
  // a retry finishes when this is cut short.
  await syncHiddenMarks(groupId);
  return before;
}

/**
 * Makes every membership of [groupId] carry `teamHidden` exactly when the
 * team is hidden (#203): set on each one while it is, deleted from each
 * once it isn't. Only the memberships that differ are written, so it's
 * safe to run again; restoring a backup runs it too.
 */
export async function syncHiddenMarks(groupId: string): Promise<number> {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  if (!group.exists) return 0;
  const hidden = isHidden(group.data());
  let changed = 0;
  await forEachPage(db().collection(Collections.groupMembers).where('groupId', '==', groupId), (b, d) => {
    if ((d.get('teamHidden') === true) === hidden) return;
    b.update(d.ref, { teamHidden: hidden ? true : FieldValue.delete() });
    changed++;
  });
  return changed;
}

/**
 * Deletes a team once [confirmName] matches its name (TEAM-9, ADMIN-3), or
 * throws `name-mismatch`. [beforeDelete] runs first with what the audit log
 * keeps, so the entry is written even if the delete is cut short and
 * retried. A team that's already gone is left alone.
 */
export async function deleteGroupNamed(
  groupId: string,
  confirmName: string,
  actorUid: string,
  beforeDelete: (before: { name: string; memberCount: number }) => Promise<void>,
): Promise<void> {
  const group = await db().collection(Collections.groups).doc(groupId).get();
  if (!group.exists) return;
  const name = (group.get('name') as string | undefined) ?? '';
  if (confirmName.trim() !== name.trim()) {
    throw new HttpsError('invalid-argument', 'name-mismatch');
  }
  // Marked first, so a delete that runs out of time is finished by
  // finishTeamDeletions, and whoever started it can try again even once
  // their membership is gone. A retry isn't audited or announced again.
  if (group.get('deletingAt') == null) {
    await beforeDelete({ name, memberCount: (group.get('memberCount') as number | undefined) ?? 0 });
    await group.ref.update({ deletingAt: FieldValue.serverTimestamp(), deletingBy: actorUid });
  }
  await deleteGroupData(groupId);
}

/** Every team-owned collection, for deleting a team (TEAM-9). */
export const TEAM_COLLECTIONS = [
  Collections.messages,
  Collections.polls,
  Collections.pollVotes,
  // One vote per player (#96).
  Collections.pollPlayerVotes,
  Collections.rsvps,
  // Notes on answers (#198).
  Collections.rsvpNotes,
  // The coaches' plans for practices and games (#216).
  Collections.eventPlans,
  Collections.assignments,
  // Dues and who paid them (DUES-1 to DUES-3).
  Collections.dueCharges,
  Collections.dues,
  Collections.duesPayments,
  // The ledger (#182): its lines, then the balance (whose trigger leaves
  // a team being deleted alone), and who could see it.
  Collections.ledgerEntries,
  Collections.ledgerSummaries,
  Collections.ledgerAccess,
  // Who runs the dues without being an admin (DUES-6).
  Collections.duesAdmins,
  Collections.events,
  Collections.eventSeries,
  Collections.groupDocuments,
  Collections.plays,
  // Copies of its plays shared with other teams (#141).
  Collections.playShares,
  Collections.playerGuardians,
  Collections.guardianRequests,
  // Before players: a player's details carry its team's groupId (PLAYER-12).
  Collections.playerDetails,
  Collections.players,
  Collections.invites,
  Collections.notifications,
  Collections.reports,
  // Calendar links to the team, and its cached calendar (SCHED-11), after
  // events, whose triggers only mark a cache that still exists.
  Collections.calendarLinks,
  Collections.teamCalendars,
  // What members shared with the team (TEAM-10, #45).
  Collections.memberContacts,
  // Who left it while read-only (#218).
  Collections.leftReadOnly,
];

/**
 * Permanently deletes a team: every document that carries its groupId, its
 * files in Storage, then its memberships and the team itself (TEAM-9). Safe
 * to retry: a Storage error throws, so the team is left to try again rather
 * than gone with its files still shared.
 */
export async function deleteGroupData(groupId: string): Promise<void> {
  const deleteAll = (collection: string) =>
    forEachPage(db().collection(collection).where('groupId', '==', groupId), (b, d) => b.delete(d.ref));
  for (const collection of TEAM_COLLECTIONS) await deleteAll(collection);
  await storage().bucket().deleteFiles({ prefix: `groups/${groupId}/` });
  // A super admin's tags on the team (#203), kept apart from it.
  await db().collection(Collections.teamTags).doc(groupId).delete();
  // Memberships last: they're how the owner can try again.
  await deleteAll(Collections.groupMembers);
  await db().collection(Collections.groups).doc(groupId).delete();
}

/**
 * Finishes team deletions that stopped partway, from a timeout or an error
 * (TEAM-9): teams marked `deletingAt` more than 15 minutes ago, oldest
 * first. Returns how many it finished; one that fails again waits for the
 * next run.
 */
export async function finishTeamDeletions(nowMs = Date.now(), max = 20): Promise<number> {
  const stuck = await db()
    .collection(Collections.groups)
    .where('deletingAt', '<=', Timestamp.fromMillis(nowMs - 15 * 60_000))
    .orderBy('deletingAt')
    .limit(max)
    .get();
  let finished = 0;
  for (const team of stuck.docs) {
    try {
      await deleteGroupData(team.id);
      finished++;
    } catch (e) {
      logger.error('team_delete_unfinished', { groupId: team.id, error: String(e) });
    }
  }
  return finished;
}

/**
 * Deletes files under `groups/{id}/` whose team (or direct conversation)
 * is gone, for any a delete left behind (TEAM-9, LEGAL-6). Returns the
 * team IDs it cleared.
 */
export async function sweepOrphanTeamFiles(): Promise<string[]> {
  const bucket = storage().bucket();
  const prefixes: string[] = [];
  let pageToken: string | undefined;
  do {
    const [, next, response] = await bucket.getFiles({ prefix: 'groups/', delimiter: '/', autoPaginate: false, pageToken });
    prefixes.push(...(((response as { prefixes?: string[] } | undefined)?.prefixes) ?? []));
    pageToken = (next as { pageToken?: string } | null)?.pageToken;
  } while (pageToken);
  const ids = prefixes.map((p) => p.split('/')[1]).filter((id) => id);
  const cleared: string[] = [];
  for (let i = 0; i < ids.length; i += 100) {
    const part = ids.slice(i, i + 100);
    const teams = await db().getAll(...part.map((id) => db().collection(Collections.groups).doc(id)));
    for (const team of teams.filter((t) => !t.exists)) {
      await bucket.deleteFiles({ prefix: `groups/${team.id}/` });
      cleared.push(team.id);
    }
  }
  if (cleared.length) logger.info('orphan_team_files_deleted', { teams: cleared.length });
  return cleared;
}

export interface AddedPerson {
  name: string;
  email: string;
}

export interface AddMembersResult {
  added: number;
  invited: number;
  alreadyMembers: number;
  /** Who was added (had an account) and who was invited (got one), for the results screen (TEAM-7). */
  addedPeople: AddedPerson[];
  invitedPeople: AddedPerson[];
  /** Emails that couldn't be added; "email (too-many-teams)" when the person is on 100 teams (TEAM-2). */
  problems: string[];
  /** Invited people whose setup email didn't send, often past the day's email limit; the admin can resend. */
  emailFailed: string[];
  /** Of [emailFailed], those refused because today's email budget ran out (#47): resend tomorrow. */
  emailLimited: string[];
  /** Of [emailFailed], the blocked addresses (#215), which BattlePlan never emails: resending won't help. */
  emailBlocked: string[];
}

/**
 * Tells people they were added to a team (NOTIF-2): "Alex added you to
 * Thunder". People who haven't signed in yet get the center item and see it
 * once they do; they have no devices to push to.
 */
export async function notifyAddedToTeam(
  groupId: string,
  teamName: string,
  actor: { uid: string; name: string },
  uids: string[],
): Promise<void> {
  if (!uids.length) return;
  await trySend({
    kind: 'addedToTeam',
    groupId,
    recipients: { uids },
    actor,
    target: { type: 'group', id: groupId },
    route: `/g/${groupId}/chat`,
    params: { actorName: actor.name },
    body: `${actor.name} added you to ${teamName}`,
    // Callables aren't retried; someone removed and added again is told again.
    dedupeKey: randomUUID(),
    teamName,
  });
}

/**
 * Adds people to a team by email (TEAM-7): people with accounts are added
 * and told; new emails get an added account and a setup email (AUTH-6).
 * The kill switches (#206) stop it for anyone but a super admin
 * ([options.superAdmin]): while joins are off, nobody is added
 * (`joins-off`), and while signups are off, an email with no account is
 * left out, "lee@example.com (signups-off)" among the problems.
 */
export async function addMembersByEmail(
  groupId: string,
  actor: { uid: string; name: string },
  entries: { name?: string | null; email: string }[],
  options: { superAdmin: boolean },
): Promise<AddMembersResult> {
  const switches = await readKillSwitches();
  await requireSwitchOff('teamJoins', options.superAdmin, switches);
  const refuseNew = stops(switches, 'signups', options.superAdmin) ? ('signups' as const) : undefined;
  const result: AddMembersResult = {
    added: 0,
    invited: 0,
    alreadyMembers: 0,
    addedPeople: [],
    invitedPeople: [],
    problems: [],
    emailFailed: [],
    emailLimited: [],
    emailBlocked: [],
  };
  const group = await db().collection(Collections.groups).doc(groupId).get();
  const teamName = group.get('name') as string;
  // Everyone added starts where the team's admins picked (TEAM-5, NOTIF-3).
  const level = newMemberLevelOf(group.data());
  const addedUids: string[] = [];
  for (const entry of entries) {
    try {
      const user = await findOrProvisionUser(entry.email, entry.name ?? null, { refuseNew });
      const ref = db().collection(Collections.groupMembers).doc(groupMemberId(groupId, user.uid));
      if ((await ref.get()).exists) {
        result.alreadyMembers++;
        continue;
      }
      // A person can be on up to 100 teams (TEAM-2).
      if ((await teamCountOf(user.uid)) >= Limits.groupsPerUserMax) {
        result.problems.push(`${entry.email} (too-many-teams)`);
        continue;
      }
      const now = FieldValue.serverTimestamp();
      // Left while read-only (#218): still read-only until an admin says.
      const left = await leftReadOnlyRef(groupId, user.uid).get();
      await ref.set({
        groupId,
        uid: user.uid,
        role: 'member',
        ...readOnlyMarkOf(left),
        title: null,
        ...memberSnapshotOf(user),
        playerSummary: null,
        notificationLevel: level,
        mutedUntil: null,
        lastReadAt: now,
        lastPostedAt: null,
        joinedAt: now,
        addedBy: actor.uid,
        pending: user.provisioned,
        ...hiddenMarkOf(group.data()),
      });
      if (left.exists) await left.ref.delete();
      addedUids.push(user.uid);
      const person = { name: user.displayName, email: entry.email.trim().toLowerCase() };
      if (user.provisioned) {
        result.invited++;
        result.invitedPeople.push(person);
        // Setup emails are essential (#47): they use the room bulk email
        // leaves. Still added when it's gone, to resend tomorrow.
        const sent = await sendSetupEmail(person.email, teamName, actor.name, {
          uid: user.uid,
          name: user.displayName,
          groupId,
          byUid: actor.uid,
        }).catch(() => false);
        if (!sent) {
          result.emailFailed.push(person.email);
          if (await isEmailBlocked(person.email)) result.emailBlocked.push(person.email);
          else if ((await emailRoom('essential').catch(() => 1)) < 1) result.emailLimited.push(person.email);
        }
      } else {
        // An added account joins when it first signs in (clearPendingMemberships).
        await postSystemMessage(groupId, 'joined', joinedLine(user.displayName), user.uid);
        await sendEmail(addedToTeamEmail(entry.email, teamName, actor.name, teamUrl(groupId)), 'addedToTeam', {
          uid: user.uid,
          name: user.displayName,
          groupId,
          teamName,
          byUid: actor.uid,
          byName: actor.name,
        });
        result.added++;
        result.addedPeople.push(person);
      }
    } catch (e) {
      // Signups off (#206) says why; anything else just lists the email.
      const off = e instanceof HttpsError && e.message === KILL_SWITCH_CODES.signups;
      result.problems.push(off ? `${entry.email} (${e.message})` : entry.email);
    }
  }
  await refreshMemberCount(groupId);
  await notifyAddedToTeam(groupId, teamName, actor, addedUids);
  return result;
}
