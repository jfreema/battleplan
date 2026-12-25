// Players domain service: owns players, playerGuardians ("player links"),
// and guardianRequests ("player claims"), on every team (TEAM-1, PLAYER).
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { findOrProvisionUser } from '../accounts/service.js';
import { KILL_SWITCH_CODES, readKillSwitches, stops } from '../admin/kill_switches.js';
import { joinedLine, postSystemMessage } from '../chat/service.js';
import { playerLabel, renameDueCharges } from '../dues/service.js';
import { db } from '../shared/admin.js';
import { Collections, Limits } from '../shared/constants.js';
import { forEachPage } from '../shared/batch.js';
import { compositeId, groupMemberId } from '../shared/ids.js';
import { teamCountOf } from '../shared/roles.js';
import { moveMemberRsvpsToPlayer, removeUpcomingRsvps, renameUpcomingRsvps } from '../schedule/service.js';
import {
  linkLimitProblem,
  playerLabelChanged,
  playerStatusOf,
  playerSummaryOf,
  relationOf,
  titleOf,
  type PlayerInput,
  type Relation,
  type Title,
} from './roster.js';
import { leftReadOnlyRef, readOnlyMarkOf } from '../teams/read_only.js';
import { memberSnapshotOf, newMemberLevelOf, refreshMemberCount } from '../teams/service.js';
import { removePlayerPollVotes } from '../polls/service.js';
import { hiddenMarkOf } from '../teams/status.js';

/** A player's details (PLAYER-12): same ID as the player. */
const detailsRef = (playerId: string) => db().collection(Collections.playerDetails).doc(playerId);

/**
 * Deletes a player's document and its details together (PLAYER-12): the
 * details belong to the player, so they go wherever a player goes. Callers
 * clear the player's links, claims, and answers.
 */
async function deletePlayerDoc(playerId: string): Promise<void> {
  const player = db().collection(Collections.players).doc(playerId);
  await db().batch().delete(detailsRef(playerId)).delete(player).commit();
}

/**
 * Deletes pending players by page, with their details (two writes each, so
 * half a page per batch). A pending player can't have details (the rules
 * refuse them), but they're cleared anyway, as on every player delete.
 */
async function deletePendingPlayers(query: FirebaseFirestore.Query): Promise<void> {
  await forEachPage(
    query,
    (b, d) => {
      b.delete(detailsRef(d.id));
      b.delete(d.ref);
    },
    200,
  );
}

/**
 * A deleted account stops being a player or guardian; its players stay
 * (AUTH-10), and so do their details (PLAYER-12: they belong to the
 * player, not to a link). Players it proposed that no admin approved yet
 * go with it.
 */
export async function removeAccountFromPlayers(uid: string): Promise<void> {
  for (const collection of [Collections.playerGuardians, Collections.guardianRequests]) {
    await forEachPage(db().collection(collection).where('uid', '==', uid), (b, d) => b.delete(d.ref));
  }
  await deletePendingPlayers(
    db().collection(Collections.players).where('proposedBy', '==', uid).where('status', '==', 'pending'),
  );
}

/**
 * Someone who leaves or is removed from a team stops being a player or
 * guardian there (TEAM-8, TEAM-3): their player links and claims on it go,
 * so coming back by link needs an admin's approval again (PLAYER-3, Q15)
 * and an old claim can't put them back on the team. Their players stay,
 * with their details (PLAYER-12), except pending ones they proposed, which
 * no admin approved.
 */
export async function removeGuardianFromTeam(groupId: string, uid: string): Promise<void> {
  for (const collection of [Collections.playerGuardians, Collections.guardianRequests]) {
    await forEachPage(
      db().collection(collection).where('groupId', '==', groupId).where('uid', '==', uid),
      (b, d) => b.delete(d.ref),
    );
  }
  await deletePendingPlayers(
    db()
      .collection(Collections.players)
      .where('groupId', '==', groupId)
      .where('proposedBy', '==', uid)
      .where('status', '==', 'pending'),
  );
}

export interface AddPlayersResult {
  playersAdded: number;
  guardiansLinked: number;
  guardiansInvited: number;
  /** Players linked by their own email to an account they already had (PLAYER-1). */
  selfLinked: number;
  /** Players whose own email got a new added account (PLAYER-1); linked as the player once they set it up. */
  selfInvited: number;
  /** Emails of people (guardians or players) who got a new added account (for setup emails). */
  invitedEmails: string[];
  /** Of those, the ones whose setup email didn't send, often past the day's email limit. */
  emailFailed: string[];
  /**
   * Guardians given a name but no email, "Emma: Maria R." (PLAYER-1: both
   * are optional). Nobody can be linked without an email, so the results
   * say so instead of dropping them.
   */
  guardiansWithoutEmail: string[];
  /**
   * "Emma: maria@example.com", with the reason when there is one:
   * " (too-many-teams)" on 100 teams (TEAM-2), " (already-a-player)" for a
   * player's email that is already a player on the team, " (already-linked)"
   * for one email given as both the player's and a guardian's (PLAYER-3).
   */
  problems: string[];
}

/** Link refusals the results name (PLAYER-3). */
const LINK_PROBLEMS = new Set([
  'already-a-player',
  'player-already-claimed',
  'too-many-guardians',
  'already-linked',
  // The kill switches (#206).
  KILL_SWITCH_CODES.teamJoins,
  KILL_SWITCH_CODES.signups,
]);

/**
 * An admin adds players to a team (PLAYER-1), each with the player's own
 * email (optional) and up to 4 guardians. Admins' players are active at
 * once. People with accounts are linked now: the player's email as the
 * player ('self', within the PLAYER-3 limits), guardians' as guardians.
 * New emails get an added account (AUTH-6), linked the same way, which
 * they take over at setup. Everyone linked becomes a team member.
 */
export async function addPlayers(
  groupId: string,
  actorUid: string,
  players: PlayerInput[],
  options: { superAdmin: boolean },
): Promise<{ result: AddPlayersResult; newMembers: string[] }> {
  // The kill switches (#206), which never stop a super admin: the players
  // are still added, but nobody new comes onto the team with them while
  // joins are off, and no new account is made while signups are; each
  // email left out is a problem that says why ("Sam: lee@example.com
  // (joins-off)").
  const switches = await readKillSwitches();
  const joinsOff = stops(switches, 'teamJoins', options.superAdmin);
  const refuseNew = joinsOff ? 'teamJoins' : stops(switches, 'signups', options.superAdmin) ? 'signups' : undefined;
  const result: AddPlayersResult = {
    playersAdded: 0,
    guardiansLinked: 0,
    guardiansInvited: 0,
    selfLinked: 0,
    selfInvited: 0,
    invitedEmails: [],
    emailFailed: [],
    guardiansWithoutEmail: [],
    problems: [],
  };
  const touched = new Set<string>();
  // People who weren't on the team yet, to be told they were added (NOTIF-2).
  const newMembers = new Set<string>();
  for (const input of players) {
    const playerRef = db().collection(Collections.players).doc();
    const name = input.name.trim().slice(0, 60);
    const batch = db().batch();
    batch.set(playerRef, {
      groupId,
      displayName: name,
      displayNameLower: name.toLowerCase(),
      jerseyNumber: input.jerseyNumber?.trim() || null,
      position: input.position?.trim() || null,
      status: 'active',
      createdBy: actorUid,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    setDateOfBirth(batch, playerRef.id, groupId, input.dateOfBirth, actorUid);
    await batch.commit();
    result.playersAdded++;
    // The player first, so their own email is never taken as a guardian's.
    const people: { email: string; name: string | null; relation: Relation }[] = [];
    if (input.email?.trim()) people.push({ email: input.email, name, relation: 'self' });
    for (const g of input.guardians) {
      if (!g.email) {
        // A name alone can't be linked; the results list it (PLAYER-1).
        if (g.name?.trim()) result.guardiansWithoutEmail.push(`${name}: ${g.name.trim()}`);
        continue;
      }
      people.push({ email: g.email, name: g.name ?? null, relation: 'guardian' });
    }
    for (const person of people) {
      try {
        const user = await findOrProvisionUser(person.email, person.name, { refuseNew });
        // A person can be on up to 100 teams (TEAM-2).
        const member = await db().collection(Collections.groupMembers).doc(groupMemberId(groupId, user.uid)).get();
        if (!member.exists) {
          if (joinsOff) {
            result.problems.push(`${name}: ${person.email} (${KILL_SWITCH_CODES.teamJoins})`);
            continue;
          }
          if ((await teamCountOf(user.uid)) >= Limits.groupsPerUserMax) {
            result.problems.push(`${name}: ${person.email} (too-many-teams)`);
            continue;
          }
        }
        if (await linkGuardian(groupId, playerRef.id, user, actorUid, 'admin', person.relation)) newMembers.add(user.uid);
        touched.add(user.uid);
        const self = person.relation === 'self';
        if (user.provisioned) {
          if (self) result.selfInvited++;
          else result.guardiansInvited++;
          result.invitedEmails.push(person.email.trim().toLowerCase());
        } else if (self) {
          result.selfLinked++;
        } else {
          result.guardiansLinked++;
        }
      } catch (e) {
        const reason = e instanceof HttpsError && LINK_PROBLEMS.has(e.message) ? ` (${e.message})` : '';
        result.problems.push(`${name}: ${person.email}${reason}`);
      }
    }
  }
  for (const uid of touched) await refreshPlayerSummary(groupId, uid);
  await refreshPlayerCount(groupId);
  return { result, newMembers: [...newMembers] };
}

/**
 * How a link was made: an admin's roster ('admin'), an approved claim
 * ('request'), a co-parent added by a guardian ('guardian'), an admin's own
 * claim ('claim'), or an approved or admin's proposed player ('proposal').
 * Links from before claims may say 'self' (the old "add my player").
 */
export type LinkVia = 'admin' | 'request' | 'guardian' | 'claim' | 'proposal';

export interface LinkOptions {
  /**
   * Approval paths: when the person has left the team since asking, stop
   * ('left-team') instead of adding them back (TEAM-8). Default false: an
   * admin's roster and an added guardian make them a member.
   */
  requireMember?: boolean;
  /**
   * The claim this link approves (PLAYER-4). It's read in the transaction
   * that writes the link and marked approved by `addedBy` in it, so the
   * link and the decision land together and a claim is approved once: when
   * it isn't pending any more (an earlier tap, or another admin, decided
   * it), nothing is written and this throws `already-decided`.
   */
  claim?: FirebaseFirestore.DocumentReference;
  /**
   * What a guardian is called (#95): 'parent' when they picked it, else a
   * guardian. Only a guardian's link carries it; the player's own never
   * does.
   */
  title?: Title;
}

/** What a claim records when an admin decides it (PLAYER-4). */
function claimDecision(approve: boolean, actorUid: string) {
  return {
    status: approve ? 'approved' : 'declined',
    decidedBy: actorUid,
    decidedAt: FieldValue.serverTimestamp(),
  };
}

/**
 * Marks a pending claim approved or declined by [actorUid], in a
 * transaction, so it's decided once (PLAYER-4). Returns false, changing
 * nothing, when it isn't pending any more: an earlier tap, or another
 * admin, decided it first.
 */
async function decideClaim(
  ref: FirebaseFirestore.DocumentReference,
  approve: boolean,
  actorUid: string,
): Promise<boolean> {
  return db().runTransaction(async (tx) => {
    if ((await tx.get(ref)).get('status') !== 'pending') return false;
    tx.update(ref, claimDecision(approve, actorUid));
    return true;
  });
}

/**
 * Links a member to a player, as the player ('self') or a parent or
 * guardian (the default), and makes them a team member if needed. Returns
 * whether it made them a member, so callers can tell them they were added.
 *
 * The PLAYER-3 limits are checked in the transaction that writes the link
 * (linkLimitProblem), against the player's links and the person's 'self'
 * links on the team as they are at commit, so approvals that run at the
 * same time can't both get past them. Every link write also touches the
 * player (and, for 'self', the membership) with linksUpdatedAt, so two
 * such transactions always conflict and one retries and sees the other's
 * link. Throws `no-player` for a player that's gone or pending,
 * `already-linked` when they're linked another way, and the limit's code.
 * Linking someone the same way again changes nothing (but still closes
 * [LinkOptions.claim], when one is given).
 *
 * A member (admins too) who becomes the player answers on the player's
 * row from then on, so their own upcoming answers move to it
 * (moveMemberRsvpsToPlayer, PLAYER-6).
 */
export async function linkGuardian(
  groupId: string,
  playerId: string,
  user: {
    uid: string;
    displayName: string;
    photoPath: string | null;
    avatarColor?: string | null;
    provisioned?: boolean;
  },
  addedBy: string,
  via: LinkVia,
  relation: Relation = 'guardian',
  options: LinkOptions = {},
): Promise<boolean> {
  const now = FieldValue.serverTimestamp();
  const links = db().collection(Collections.playerGuardians);
  const playerRef = db().collection(Collections.players).doc(playerId);
  const memberRef = db().collection(Collections.groupMembers).doc(groupMemberId(groupId, user.uid));
  const linkRef = links.doc(compositeId(playerId, user.uid));
  const outcome = await db().runTransaction(async (tx) => {
    const [player, member, existing, playerLinks, selfLinks, claim, left] = await Promise.all([
      tx.get(playerRef),
      tx.get(memberRef),
      tx.get(linkRef),
      tx.get(links.where('playerId', '==', playerId).limit(50)),
      relation === 'self'
        ? tx.get(links.where('groupId', '==', groupId).where('uid', '==', user.uid).where('relation', '==', 'self').limit(5))
        : null,
      options.claim ? tx.get(options.claim) : null,
      tx.get(leftReadOnlyRef(groupId, user.uid)),
    ]);
    // Decided since the caller read it (PLAYER-4): an earlier tap or
    // another admin got there first, so neither the link nor the claim
    // changes. Checked first, so a second approval never links again.
    if (claim && claim.get('status') !== 'pending') throw new HttpsError('failed-precondition', 'already-decided');
    if (!player.exists || player.get('groupId') !== groupId || playerStatusOf(player.data()) !== 'active') {
      throw new HttpsError('not-found', 'no-player');
    }
    if (existing.exists) {
      if (relationOf(existing.data()) === relation) {
        // Already linked this way: the claim being approved still closes.
        if (claim) tx.update(claim.ref, claimDecision(true, addedBy));
        return { linked: false, created: false, role: null, playerName: '' };
      }
      throw new HttpsError('failed-precondition', 'already-linked');
    }
    const problem = linkLimitProblem(
      user.uid,
      playerId,
      relation,
      playerLinks.docs.map((d) => ({ uid: String(d.get('uid')), relation: relationOf(d.data()) })),
      (selfLinks?.docs ?? []).map((d) => String(d.get('playerId'))),
      Limits.guardiansPerPlayerMax,
    );
    if (problem) throw new HttpsError('failed-precondition', problem);
    if (!member.exists && options.requireMember) throw new HttpsError('failed-precondition', 'left-team');
    tx.set(linkRef, {
      playerId,
      groupId,
      uid: user.uid,
      relation,
      // A guardian's label (#95); a parent is a guardian everywhere else.
      ...(relation === 'guardian' ? { guardianTitle: options.title ?? 'guardian' } : {}),
      addedBy,
      via,
      createdAt: now,
    });
    tx.update(playerRef, { linksUpdatedAt: now });
    // The claim's approval commits with its link, or not at all.
    if (claim) tx.update(claim.ref, claimDecision(true, addedBy));
    if (member.exists) {
      if (relation === 'self') tx.update(memberRef, { linksUpdatedAt: now });
    } else {
      // Their team notifications start where the team's admins picked for
      // new members (TEAM-5, NOTIF-3). A plain read, not the
      // transaction's, so the team (written with every chat message) isn't
      // held while this runs.
      const team = await db().collection(Collections.groups).doc(groupId).get();
      if (left.exists) tx.delete(left.ref);
      tx.set(memberRef, {
        groupId,
        uid: user.uid,
        role: 'member',
        // Left while read-only (#218): still read-only until an admin says.
        ...readOnlyMarkOf(left),
        title: null,
        ...memberSnapshotOf(user),
        playerSummary: null,
        notificationLevel: newMemberLevelOf(team.data()),
        mutedUntil: null,
        lastReadAt: now,
        lastPostedAt: null,
        joinedAt: now,
        addedBy,
        pending: user.provisioned === true,
        linksUpdatedAt: now,
        // Someone a super admin links on an archived team (#203) doesn't see it either.
        ...hiddenMarkOf(team.data()),
      });
    }
    return {
      linked: true,
      created: !member.exists,
      role: member.exists ? String(member.get('role')) : 'member',
      playerName: String(player.get('displayName') ?? ''),
    };
  });
  if (!outcome.linked) return false;
  if (outcome.created) await refreshMemberCount(groupId);
  // "Maria joined" (CHAT-10). An added account joins when it first signs
  // in (clearPendingMemberships).
  if (outcome.created && user.provisioned !== true) {
    await postSystemMessage(groupId, 'joined', joinedLine(user.displayName), user.uid);
  }
  // Anyone who is the player, admins included, answers on the player's row
  // from then on (PLAYER-6: the app shows no Me row to a member who is a
  // player), so their own upcoming answers move there.
  if (relation === 'self' && !outcome.created) {
    await moveMemberRsvpsToPlayer(groupId, user.uid, { id: playerId, name: outcome.playerName });
  }
  return outcome.created;
}

/**
 * Rewrites a member's "Who's who" label on their membership (PLAYER-8): a
 * guardian's "Emma #7, Liam #23", a player's own "#12".
 */
export async function refreshPlayerSummary(groupId: string, uid: string): Promise<void> {
  const links = await db()
    .collection(Collections.playerGuardians)
    .where('groupId', '==', groupId)
    .where('uid', '==', uid)
    .limit(20)
    .get();
  const labels: Parameters<typeof playerSummaryOf>[0] = [];
  for (const link of links.docs) {
    const player = await db().collection(Collections.players).doc(link.get('playerId') as string).get();
    if (!player.exists || playerStatusOf(player.data()) !== 'active') continue;
    labels.push({
      relation: relationOf(link.data()),
      name: player.get('displayName') as string,
      jerseyNumber: (player.get('jerseyNumber') as string | null | undefined) ?? null,
    });
  }
  await db()
    .collection(Collections.groupMembers)
    .doc(groupMemberId(groupId, uid))
    .update({ playerSummary: playerSummaryOf(labels) })
    .catch(() => undefined);
}

/**
 * players updated → the labels that copy a player's name and number (ARCH
 * §6.4 trigger map): each linked member's "Who's who" (PLAYER-8, "Emma #7"
 * or "#12"), the name on the player's dues (DUES-2, "Emma #7"), and, after
 * a rename, participantName on upcoming RSVPs. Exits early unless an active
 * player's name or number changed (playerLabelChanged), so link writes
 * (linksUpdatedAt) and approvals cost nothing.
 */
export async function followUpPlayerUpdate(
  playerId: string,
  before: FirebaseFirestore.DocumentData | undefined,
  after: FirebaseFirestore.DocumentData | undefined,
): Promise<void> {
  if (!after || !playerLabelChanged(before, after)) return;
  const groupId = String(after.groupId ?? '');
  if (!groupId) return;
  const links = await db().collection(Collections.playerGuardians).where('playerId', '==', playerId).limit(50).get();
  for (const uid of new Set(links.docs.map((d) => String(d.get('uid'))))) await refreshPlayerSummary(groupId, uid);
  await renameDueCharges('player', playerId, playerLabel(after.displayName, after.jerseyNumber));
  if (before?.displayName !== after.displayName && typeof after.displayName === 'string') {
    await renameUpcomingRsvps(playerId, after.displayName);
  }
}

/** Recomputes groups.playerCount (D12): the roster's active players. */
export async function refreshPlayerCount(groupId: string): Promise<void> {
  const players = await db()
    .collection(Collections.players)
    .where('groupId', '==', groupId)
    .select('status')
    .get();
  const active = players.docs.filter((d) => playerStatusOf(d.data()) === 'active').length;
  await db().collection(Collections.groups).doc(groupId).update({ playerCount: active });
}

/**
 * Every player on the team, pending ones included, for the 200-player
 * limit (PLAYER-1): proposals count, so members can't pile them up.
 */
export async function playersOnTeam(groupId: string): Promise<number> {
  const count = await db().collection(Collections.players).where('groupId', '==', groupId).count().get();
  return count.data().count;
}

/**
 * Removes a player, their details (PLAYER-12), links and claims, and their
 * answers to upcoming events, so those events' counts drop (PLAYER-2,
 * PLAYER-6).
 */
export async function removePlayer(groupId: string, playerId: string): Promise<void> {
  const links = await db().collection(Collections.playerGuardians).where('playerId', '==', playerId).limit(20).get();
  const guardians = links.docs.map((d) => d.get('uid') as string);
  for (const collection of [Collections.playerGuardians, Collections.guardianRequests]) {
    await forEachPage(db().collection(collection).where('playerId', '==', playerId), (b, d) => b.delete(d.ref));
  }
  await deletePlayerDoc(playerId);
  await removeUpcomingRsvps(playerId);
  // Their votes on open one-vote-per-player polls go too (#96).
  await removePlayerPollVotes(playerId);
  for (const uid of guardians) await refreshPlayerSummary(groupId, uid);
  await refreshPlayerCount(groupId);
}

/** How [uid] is linked to [playerId], or null when they aren't. */
export async function linkOf(playerId: string, uid: string): Promise<Relation | null> {
  const link = await db().collection(Collections.playerGuardians).doc(compositeId(playerId, uid)).get();
  return link.exists ? relationOf(link.data()) : null;
}

/** How many guardians a player has; the player's own 'self' link doesn't count (PLAYER-3: up to 4). */
export async function guardianCount(playerId: string): Promise<number> {
  const links = await db().collection(Collections.playerGuardians).where('playerId', '==', playerId).limit(20).get();
  return links.docs.filter((d) => relationOf(d.data()) === 'guardian').length;
}

/** Whether a member is linked as the player to [playerId]. */
async function selfLinkOf(playerId: string): Promise<string | null> {
  const links = await db()
    .collection(Collections.playerGuardians)
    .where('playerId', '==', playerId)
    .where('relation', '==', 'self')
    .limit(1)
    .get();
  return links.empty ? null : String(links.docs[0].get('uid'));
}

/** Whether [uid] is already a player on [groupId] (PLAYER-3: one per member per team). */
async function isPlayerOnTeam(groupId: string, uid: string): Promise<boolean> {
  const links = await db()
    .collection(Collections.playerGuardians)
    .where('groupId', '==', groupId)
    .where('uid', '==', uid)
    .where('relation', '==', 'self')
    .limit(1)
    .get();
  return !links.empty;
}

/**
 * Throws unless [uid] may be linked to [playerId] as [relation] now
 * (PLAYER-3): a player has at most one 'self' link, a member is 'self'
 * for at most one player per team, and a player has up to 4 guardians.
 */
export async function requireLinkAllowed(
  groupId: string,
  playerId: string,
  uid: string,
  relation: Relation,
): Promise<void> {
  if (relation === 'self') {
    const self = await selfLinkOf(playerId);
    if (self && self !== uid) throw new HttpsError('failed-precondition', 'player-already-claimed');
    if (await isPlayerOnTeam(groupId, uid)) throw new HttpsError('failed-precondition', 'already-a-player');
  } else if ((await guardianCount(playerId)) >= Limits.guardiansPerPlayerMax) {
    throw new HttpsError('failed-precondition', 'too-many-guardians');
  }
}

async function profileOf(
  uid: string,
  fallback: string,
): Promise<{ uid: string; displayName: string; photoPath: string | null; avatarColor: string | null }> {
  const profile = await db().collection(Collections.users).doc(uid).get();
  return {
    uid,
    displayName: (profile.get('displayName') as string | undefined) ?? fallback,
    photoPath: (profile.get('photoPath') as string | null | undefined) ?? null,
    avatarColor: (profile.get('avatarColor') as string | null | undefined) ?? null,
  };
}

export interface ClaimResult {
  /** 'linked' when an admin claimed (approved at once), else 'requested'. */
  status: 'linked' | 'requested';
  playerName: string;
}

/**
 * A member claims a player (PLAYER-3, Q15): "I am this player" ('self') or
 * "I'm their parent or guardian". A claim waits for an admin's approval
 * (PLAYER-4); an admin's own claim is approved at once. Only active players
 * on the team can be claimed. A declined claim can be sent again.
 */
export async function claimPlayer(
  groupId: string,
  uid: string,
  playerId: string,
  relation: Relation,
  admin: boolean,
  title: Title = 'guardian',
): Promise<ClaimResult> {
  const player = await db().collection(Collections.players).doc(playerId).get();
  if (!player.exists || player.get('groupId') !== groupId || playerStatusOf(player.data()) !== 'active') {
    throw new HttpsError('not-found', 'no-player');
  }
  const playerName = (player.get('displayName') as string | undefined) || 'a player';
  if (await linkOf(playerId, uid)) throw new HttpsError('failed-precondition', 'already-linked');
  await requireLinkAllowed(groupId, playerId, uid, relation);
  const requestRef = db().collection(Collections.guardianRequests).doc(compositeId(playerId, uid));
  if (admin) {
    await linkGuardian(groupId, playerId, await profileOf(uid, 'Member'), uid, 'claim', relation, {
      requireMember: true,
      title,
    });
    await requestRef.delete();
    await refreshPlayerSummary(groupId, uid);
    return { status: 'linked', playerName };
  }
  await requestRef.set({
    playerId,
    groupId,
    uid,
    relation,
    // What they'll be called once approved (#95); the player's own claim has none.
    ...(relation === 'guardian' ? { guardianTitle: title } : {}),
    status: 'pending',
    decidedBy: null,
    decidedAt: null,
    createdAt: FieldValue.serverTimestamp(),
  });
  return { status: 'requested', playerName };
}

/** A claim an admin just decided (PLAYER-4). */
export interface ClaimDecision {
  relation: Relation;
  /** What the guardian picked to be called (#95). */
  title: Title;
  /** The player's name, for the member's notification. */
  playerName: string;
}

/**
 * An admin approves or declines a claim (PLAYER-4). Approving links the
 * member as the claim says, if the limits still allow it (else it throws
 * and the claim stays for a decline); either way the claim records who
 * decided. A claim is decided once: an approval is marked in the
 * transaction that writes its link (linkGuardian's `claim`), a decline in
 * one of its own (decideClaim), so a second tap, or another admin deciding
 * at the same moment, finds it decided and changes nothing. Returns the
 * claim's relation and the player's name when this call decided it, or
 * null when there was nothing to decide.
 */
export async function resolvePlayerClaim(
  groupId: string,
  playerId: string,
  uid: string,
  approve: boolean,
  actorUid: string,
): Promise<ClaimDecision | null> {
  const ref = db().collection(Collections.guardianRequests).doc(compositeId(playerId, uid));
  // Read together rather than one after another: the admin waits on each
  // round trip.
  const [request, member, player] = await Promise.all([
    ref.get(),
    db().collection(Collections.groupMembers).doc(groupMemberId(groupId, uid)).get(),
    db().collection(Collections.players).doc(playerId).get(),
  ]);
  if (!request.exists || request.get('groupId') !== groupId || request.get('status') !== 'pending') return null;
  const relation = relationOf(request.data());
  const title = titleOf(request.data());
  const playerName = (player.get('displayName') as string | undefined) || 'a player';
  // Someone who has left the team since asking isn't put back on it (TEAM-8).
  if (!member.exists) {
    await ref.delete();
    return null;
  }
  if (!approve) return (await decideClaim(ref, false, actorUid)) ? { relation, title, playerName } : null;
  if (!player.exists || playerStatusOf(player.data()) !== 'active') {
    await ref.delete();
    return null;
  }
  const [link, profile] = await Promise.all([linkOf(playerId, uid), profileOf(uid, 'Member')]);
  if (link) {
    // Linked some other way meanwhile: the claim only needs closing.
    if (!(await decideClaim(ref, true, actorUid))) return null;
  } else {
    try {
      // The PLAYER-3 limits are checked, and the claim marked approved, in
      // the transaction that writes the link.
      await linkGuardian(groupId, playerId, profile, actorUid, 'request', relation, {
        requireMember: true,
        claim: ref,
        title,
      });
    } catch (e) {
      if (!(e instanceof HttpsError)) throw e;
      // An earlier tap, or another admin, decided it first.
      if (e.message === 'already-decided') return null;
      // They left, or the player went, while this ran: nothing to decide.
      if (e.message !== 'left-team' && e.message !== 'no-player') throw e;
      await ref.delete();
      return null;
    }
  }
  await refreshPlayerSummary(groupId, uid);
  return { relation, title, playerName };
}

export interface NewPlayerInput {
  displayName: string;
  jerseyNumber?: string | null;
  position?: string | null;
  /** 'YYYY-MM-DD' (optional), checked by the handler (PLAYER-12). */
  dateOfBirth?: string | null;
  relation: Relation;
  /** What a guardian picked to be called (#95); ignored for the player themselves. */
  title?: Title;
}

/**
 * Starts a new player's details with their date of birth (PLAYER-12), in
 * the batch that creates the player, when one was given. The details stay
 * apart from the roster record (PLAYER-10), so only the team's admins and
 * the player's linked members see it.
 */
function setDateOfBirth(
  batch: FirebaseFirestore.WriteBatch,
  playerId: string,
  groupId: string,
  dateOfBirth: string | null | undefined,
  by: string,
): void {
  if (!dateOfBirth) return;
  batch.set(detailsRef(playerId), {
    groupId,
    dateOfBirth,
    updatedBy: by,
    updatedAt: FieldValue.serverTimestamp(),
  });
}

/**
 * A member adds a player who isn't on the roster (PLAYER-3), saying how
 * they're linked: themselves ('self') or their child ('guardian'). A
 * member's player is pending until an admin approves it (PLAYER-4); its
 * link is made then, from proposedRelation. An admin's is active at once,
 * linked now. Returns the player's ID and status.
 */
export async function proposePlayer(
  groupId: string,
  uid: string,
  input: NewPlayerInput,
  admin: boolean,
): Promise<{ playerId: string; status: 'active' | 'pending' }> {
  if (input.relation === 'self') {
    const pendingSelf = await db()
      .collection(Collections.players)
      .where('groupId', '==', groupId)
      .where('proposedBy', '==', uid)
      .where('status', '==', 'pending')
      .where('proposedRelation', '==', 'self')
      .limit(1)
      .get();
    if (!pendingSelf.empty || (await isPlayerOnTeam(groupId, uid))) {
      throw new HttpsError('failed-precondition', 'already-a-player');
    }
  }
  const ref = db().collection(Collections.players).doc();
  const name = input.displayName.trim().slice(0, 60);
  const status = admin ? 'active' : 'pending';
  const now = FieldValue.serverTimestamp();
  const batch = db().batch();
  batch.set(ref, {
    groupId,
    displayName: name,
    displayNameLower: name.toLowerCase(),
    jerseyNumber: input.jerseyNumber?.trim() || null,
    position: input.position?.trim() || null,
    status,
    proposedBy: uid,
    proposedRelation: input.relation,
    // What its guardian picked to be called (#95), for the request and the link.
    ...(input.relation === 'guardian' ? { proposedGuardianTitle: input.title ?? 'guardian' } : {}),
    decidedBy: admin ? uid : null,
    decidedAt: admin ? now : null,
    createdBy: uid,
    createdAt: now,
    updatedAt: now,
  });
  // Kept with a pending player too: declining deletes them with it.
  setDateOfBirth(batch, ref.id, groupId, input.dateOfBirth, uid);
  await batch.commit();
  if (admin) {
    try {
      await linkGuardian(groupId, ref.id, await profileOf(uid, 'Member'), uid, 'proposal', input.relation, {
        requireMember: true,
        title: input.title,
      });
    } catch (e) {
      // Became a player meanwhile (PLAYER-3): no unlinked duplicate is left.
      await deletePlayerDoc(ref.id);
      throw e;
    }
    await refreshPlayerSummary(groupId, uid);
    await refreshPlayerCount(groupId);
  }
  return { playerId: ref.id, status };
}

export interface PendingDecision {
  playerName: string;
  proposedBy: string | null;
  relation: Relation;
  /** What its guardian picked to be called (#95). */
  title: Title;
  /** Whether the proposer was linked on approval (false if they left, or the limits no longer allow it). */
  linked: boolean;
}

/**
 * An admin approves or declines a pending player (PLAYER-4). Approving
 * makes it active and links its proposer as they said, if they're still on
 * the team and the limits allow it; declining deletes it (and any details,
 * though a pending player can't have them). The decision is made in a
 * transaction that finds the player still pending, so it's made once: a
 * second tap, or another admin deciding at the same moment, gets null and
 * changes and announces nothing. Returns null when there's no pending
 * player to decide.
 */
export async function resolvePendingPlayer(
  groupId: string,
  playerId: string,
  approve: boolean,
  actorUid: string,
): Promise<PendingDecision | null> {
  const ref = db().collection(Collections.players).doc(playerId);
  const player = await db().runTransaction(async (tx) => {
    const pending = await tx.get(ref);
    if (!pending.exists || pending.get('groupId') !== groupId || playerStatusOf(pending.data()) !== 'pending') {
      return null;
    }
    if (approve) {
      tx.update(ref, { status: 'active', decidedBy: actorUid, decidedAt: FieldValue.serverTimestamp() });
    } else {
      // With its details, as deletePlayerDoc does.
      tx.delete(detailsRef(playerId));
      tx.delete(ref);
    }
    return pending;
  });
  if (!player) return null;
  const proposedBy = (player.get('proposedBy') as string | null | undefined) ?? null;
  const relation = relationOf({ relation: player.get('proposedRelation') });
  const title = titleOf(player.data(), 'proposedGuardianTitle');
  const playerName = (player.get('displayName') as string | undefined) || 'a player';
  if (!approve) {
    // Anything left pointing at it goes too, though a pending player can't
    // be linked or claimed.
    for (const collection of [Collections.playerGuardians, Collections.guardianRequests]) {
      await forEachPage(db().collection(collection).where('playerId', '==', playerId), (b, d) => b.delete(d.ref));
    }
    return { playerName, proposedBy, relation, title, linked: false };
  }
  let linked = false;
  if (proposedBy) {
    const [member, profile] = await Promise.all([
      db().collection(Collections.groupMembers).doc(groupMemberId(groupId, proposedBy)).get(),
      profileOf(proposedBy, 'Member'),
    ]);
    if (member.exists) {
      try {
        // The PLAYER-3 limits are checked in the transaction that writes the link.
        await linkGuardian(groupId, playerId, profile, actorUid, 'proposal', relation, { requireMember: true, title });
        linked = true;
      } catch (e) {
        if (!(e instanceof HttpsError)) throw e;
      }
      await refreshPlayerSummary(groupId, proposedBy);
    }
  }
  await refreshPlayerCount(groupId);
  return { playerName, proposedBy, relation, title, linked };
}

/**
 * Removes one link from a player, a guardian's or the player's own
 * (PLAYER-2). They stay on the team; only the link and its label go. The
 * player's details stay too: they belong to the player (PLAYER-12).
 */
export async function removeGuardianLink(groupId: string, playerId: string, uid: string): Promise<void> {
  await db().collection(Collections.playerGuardians).doc(compositeId(playerId, uid)).delete();
  await db().collection(Collections.guardianRequests).doc(compositeId(playerId, uid)).delete();
  await refreshPlayerSummary(groupId, uid);
}

/**
 * A guardian changes what they're called on a player's card (#95):
 * "Guardian" or "Parent". Only their own link, and only as a guardian: the
 * player's own link has no title. Purely a label, so nothing else changes.
 * Throws not-found when they aren't the player's guardian.
 */
export async function setGuardianTitle(playerId: string, uid: string, title: Title): Promise<void> {
  const ref = db().collection(Collections.playerGuardians).doc(compositeId(playerId, uid));
  await db().runTransaction(async (tx) => {
    const link = await tx.get(ref);
    if (!link.exists || relationOf(link.data()) !== 'guardian') throw new HttpsError('not-found', 'not-linked');
    if (titleOf(link.data()) !== title) tx.update(ref, { guardianTitle: title });
  });
}

/** What a super admin may change on a player (ADMIN-3): the same fields the rules' validPlayer allows (PLAYER-10). */
export interface PlayerEdit {
  displayName?: string;
  jerseyNumber?: string | null;
  position?: string | null;
  walkUpSong?: string | null;
}

/**
 * Changes a player's name, number, position, or walk-up song for a super
 * admin who isn't on the team (ADMIN-3); its admins and guardians write them directly.
 * Callers validate [edit] as validPlayer does. Returns the player's team
 * and each changed field before and after, for the audit log.
 */
export async function updatePlayerProfile(
  playerId: string,
  edit: PlayerEdit,
): Promise<{ groupId: string; before: Record<string, unknown>; after: Record<string, unknown> }> {
  const ref = db().collection(Collections.players).doc(playerId);
  return db().runTransaction(async (tx) => {
    const player = await tx.get(ref);
    if (!player.exists) throw new HttpsError('not-found', 'No such player.');
    const after: Record<string, unknown> = {};
    for (const key of ['displayName', 'jerseyNumber', 'position', 'walkUpSong'] as const) {
      if (edit[key] !== undefined) after[key] = edit[key];
    }
    const before = Object.fromEntries(Object.keys(after).map((k) => [k, player.get(k) ?? null]));
    tx.update(ref, {
      ...after,
      ...(edit.displayName !== undefined ? { displayNameLower: edit.displayName.toLowerCase() } : {}),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { groupId: String(player.get('groupId') ?? ''), before, after };
  });
}
