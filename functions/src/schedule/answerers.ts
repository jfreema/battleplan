// Who answers for whom on a team, and which events take answers (PLAYER-6,
// SCHED-5): pure, shared by the notifications (service.ts), Pester mode
// (pester.ts) and the number on BattlePlan's icon (waiting.ts).
import { Timestamp, type DocumentData } from 'firebase-admin/firestore';

/**
 * Whether a membership is one of the team's coaches (TEAM-3), as the app's
 * Membership.isCoach decides it: marked Coach by its admins, and until
 * someone says otherwise the owner coaches.
 */
export function isCoach(member: { role?: unknown; coach?: unknown }): boolean {
  return typeof member.coach === 'boolean' ? member.coach : member.role === 'owner';
}

/** Whether a team asks its coaches to RSVP (#199, `groups.coachesRsvp`): only a team does, never a basic group. */
export function asksCoaches(group: DocumentData | undefined): boolean {
  return group?.coachesRsvp === true && (group.kind ?? 'team') === 'team';
}

/**
 * The coaches who answer for themselves on a team that turned Coaches
 * RSVP too on (#199, PLAYER-6): each member marked Coach ([coach], as the
 * app's Membership.isCoach decides it), unless they're one of its active
 * players themselves (a 'self' link to a player in [activePlayers]), who
 * answer once, on the player's row, and count as a player. Nor a read-only
 * member (#218), whom updateGroupMember never leaves marked Coach.
 */
export function askedCoaches(
  members: { uid: string; coach: boolean; readOnly?: boolean }[],
  links: { uid: string; playerId: string; relation?: string }[],
  activePlayers: { has(id: string): boolean },
): Set<string> {
  const players = new Set(links.filter((l) => l.relation === 'self' && activePlayers.has(l.playerId)).map((l) => l.uid));
  return new Set(members.filter((m) => m.coach && !m.readOnly && !players.has(m.uid)).map((m) => m.uid));
}

/**
 * Whether an event still takes answers at [nowMs]: RSVPs on, and before
 * its deadline, as "Only people who haven't RSVP'd" asks of a reminder
 * posted by hand (SCHED-8).
 */
export function takesAnswers(event: DocumentData, nowMs: number): boolean {
  const deadline: unknown = event.rsvpDeadline;
  const deadlineMs = deadline instanceof Timestamp ? deadline.toMillis() : 0;
  return event.rsvpEnabled !== false && !(deadlineMs && deadlineMs <= nowMs);
}
