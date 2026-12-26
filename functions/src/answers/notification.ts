// Answering from the notification itself (#228, NOTIF-2, ARCH §6.15): an
// iPhone's Going, Maybe and Can't go under a reminder call this without
// opening the app, so it checks what the app and the rules would have, and
// words its refusals to be read on the lock screen.
import { FieldValue, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { clearAnsweredEvent } from '../notify/service.js';
import { askedCoaches, asksCoaches, isCoach, takesAnswers } from '../schedule/answerers.js';
import { eventView, startedBefore } from '../schedule/service.js';
import { answersWaitingFor } from '../schedule/waiting.js';
import { db } from '../shared/admin.js';
import { Collections } from '../shared/constants.js';
import { groupMemberId, rsvpId } from '../shared/ids.js';
import { isReadOnly } from '../shared/roles.js';
import { closedToMembers } from '../teams/status.js';
import type { AnswerStatus } from './page.js';

/**
 * What came of an answer: saved, with how many more are waiting (for the
 * icon), or not, with [why] in the words the phone shows.
 */
export type NotificationAnswer = { saved: true; waiting: number } | { saved: false; why: string };

const refused = (why: string): NotificationAnswer => ({ saved: false, why: `Not saved: ${why}` });

const ANSWERS: Record<AnswerStatus, string> = { going: 'Going', maybe: 'Maybe', not_going: "Can't go" };

/**
 * Saves [uid]'s answer for [participantId] on an event, tapped on a
 * notification that may be hours old. Everything is read again: the event
 * has to be there, not canceled, not started and still taking answers; the
 * team open; and they have to be on it, not read-only (#218), and still
 * linked to the player, or answering for themselves in a group or as a
 * coach the team asks (#199). An admin may answer past the deadline, as in
 * the app (SCHED-5).
 *
 * It never changes an answer someone else gave in the meantime: the
 * notification asked because there was none, and whoever taps it can't see
 * that the other parent has said Can't go. Their own earlier answer it
 * does change.
 */
export async function answerFromNotification(
  uid: string,
  input: { eventId: string; participantId: string; status: AnswerStatus },
  nowMs = Date.now(),
): Promise<NotificationAnswer> {
  const { eventId, participantId, status } = input;
  const doc = (collection: string, id: string) => db().collection(collection).doc(id);
  const event = await doc(Collections.events, eventId).get();
  if (!event.exists) return refused('this event was deleted.');
  const data = event.data() as DocumentData;
  const groupId = String(data.groupId);
  const own = participantId === uid;
  const [team, member, user, player, link] = await db().getAll(
    doc(Collections.groups, groupId),
    doc(Collections.groupMembers, groupMemberId(groupId, uid)),
    doc(Collections.users, uid),
    doc(Collections.players, participantId),
    doc(Collections.playerGuardians, groupMemberId(participantId, uid)),
  );
  // Someone off the team hears nothing about its event.
  if (!team.exists || !member.exists || !user.exists || user.get('status') === 'disabled') {
    return refused("you're not on this team anymore.");
  }
  if (team.get('archivedAt') != null || closedToMembers(team.data())) return refused("this team isn't taking answers.");
  if (isReadOnly(member.data())) return refused("you're read-only on this team. Ask a team admin to answer.");

  const view = eventView(data);
  const isAdmin = member.get('role') === 'owner' || member.get('role') === 'admin';
  if (view.canceled) return refused(`${view.title} was canceled.`);
  if (startedBefore(view, nowMs)) return refused(`${view.title} has already started.`);
  if (data.rsvpEnabled === false || !(isAdmin || takesAnswers(data, nowMs))) {
    return refused(`RSVPs for ${view.title} are closed.`);
  }
  if (status === 'maybe' && team.get('settings.allowMaybe') === false) {
    return refused("this team doesn't take Maybe. Open BattlePlan to answer.");
  }

  const active = player.exists && player.get('groupId') === groupId && player.get('status') !== 'pending';
  if (own) {
    const answers =
      team.get('kind') === 'group' || (asksCoaches(team.data()) && (await answersAsCoach(groupId, uid, member.data())));
    if (!answers) return refused("this team doesn't ask you to RSVP anymore.");
  } else if (!active || !link.exists) {
    return refused("you don't answer for this player anymore.");
  }
  const name = String((own ? member : player).get('displayName') ?? '').trim();

  const ref = doc(Collections.rsvps, rsvpId(eventId, participantId));
  const other = await db().runTransaction(async (tx): Promise<DocumentData | null> => {
    const saved = (await tx.get(ref)).data();
    if (!own && saved && saved.respondedBy !== uid) return saved;
    // Merged, as the app's is, so a note still on an answer from before
    // notes had their own record stays until it's moved (#198).
    tx.set(
      ref,
      {
        eventId,
        groupId,
        participantType: own ? 'member' : 'player',
        participantId,
        participantName: name.slice(0, 60),
        eventStartAt: data.startAt as Timestamp,
        status,
        guests: 0,
        respondedBy: uid,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
    return null;
  });
  if (other && other.status !== status) {
    const by = await doc(Collections.groupMembers, groupMemberId(groupId, String(other.respondedBy))).get();
    const who = String(by.get('displayName') ?? '').trim() || 'Someone else';
    const answer = ANSWERS[other.status as AnswerStatus] ?? 'something else';
    return refused(`${who} already answered ${answer} for ${firstWord(name)}. Open BattlePlan to change it.`);
  }
  // Answered, so the reminder isn't news in their bell (#222).
  await clearAnsweredEvent(uid, eventId);
  return { saved: true, waiting: (await answersWaitingFor([uid], nowMs)).get(uid) ?? 0 };
}

function firstWord(name: string): string {
  return name.split(/\s+/)[0] || 'this player';
}

/** Whether [uid] answers for themselves as a coach, on a team that asks its coaches (#199). */
async function answersAsCoach(groupId: string, uid: string, member: DocumentData | undefined): Promise<boolean> {
  const links = await db()
    .collection(Collections.playerGuardians)
    .where('groupId', '==', groupId)
    .where('uid', '==', uid)
    .select('playerId', 'relation')
    .get();
  const mine = links.docs.map((d) => ({ uid, playerId: String(d.get('playerId')), relation: String(d.get('relation')) }));
  const players = mine.length
    ? await db().getAll(...mine.map((l) => db().collection(Collections.players).doc(l.playerId)))
    : [];
  const active = new Set(players.filter((p) => p.exists && p.get('status') !== 'pending').map((p) => p.id));
  return askedCoaches([{ uid, coach: isCoach(member ?? {}) }], mine, active).has(uid);
}
