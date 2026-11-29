// Pure helpers for adding players (PLAYER-1), kept free of Firebase.

export interface GuardianInput {
  name?: string | null;
  email?: string | null;
}

export interface PlayerInput {
  name: string;
  jerseyNumber?: string | null;
  position?: string | null;
  /** The player's own email (PLAYER-1, optional): they're linked as the player ('self'). */
  email?: string | null;
  /** 'YYYY-MM-DD' (optional), kept in the player's details, not on the roster (PLAYER-12). */
  dateOfBirth?: string | null;
  guardians: GuardianInput[];
}

/**
 * Whether [value] is a date of birth the rules take (PLAYER-12): a real
 * 'YYYY-MM-DD' day before today (UTC) and no more than
 * [maxYears] years before [now].
 */
export function validDateOfBirth(value: string, now: Date, maxYears: number): boolean {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  if (!m) return false;
  const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
  const day = new Date(Date.UTC(y, mo - 1, d));
  if (day.getUTCFullYear() !== y || day.getUTCMonth() !== mo - 1 || day.getUTCDate() !== d) return false;
  const today = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
  const earliest = Date.UTC(now.getUTCFullYear() - maxYears, now.getUTCMonth(), now.getUTCDate());
  return day.getTime() < today && day.getTime() >= earliest;
}

/** "Emma #7", or "Emma" without a number (PLAYER-8). */
export function playerLabel(name: string, jerseyNumber?: string | null): string {
  const first = name.trim().split(/\s+/)[0] ?? name;
  return jerseyNumber ? `${first} #${jerseyNumber}` : first;
}

/** "Emma", "Emma and Liam", "Emma, Liam, and Ava": players named in notifications (NOTIF-5). */
export function joinNames(names: string[]): string {
  if (names.length <= 1) return names[0] ?? '';
  if (names.length === 2) return `${names[0]} and ${names[1]}`;
  return `${names.slice(0, -1).join(', ')}, and ${names[names.length - 1]}`;
}

/** How a member is linked to a player (PLAYER-3): they are the player, or a parent or guardian. */
export type Relation = 'self' | 'guardian';

/** A player link's relation; links made before 'self' existed are guardians. */
export function relationOf(link: { relation?: unknown } | undefined): Relation {
  return link?.relation === 'self' ? 'self' : 'guardian';
}

/**
 * What a guardian is called on the player card and in the admins' requests
 * (#95): "Guardian", or "Parent" when they picked it. Purely a label: a
 * parent is a guardian everywhere else. Links, claims, and pending players
 * made before it existed are guardians.
 */
export type Title = 'guardian' | 'parent';

/** A link's or claim's title, from [field] ('guardianTitle', or 'proposedGuardianTitle' on a pending player). */
export function titleOf(doc: Record<string, unknown> | undefined, field = 'guardianTitle'): Title {
  return doc?.[field] === 'parent' ? 'parent' : 'guardian';
}

/** A player's status; players made before approvals existed are active. */
export function playerStatusOf(player: { status?: unknown } | undefined): 'active' | 'pending' {
  return player?.status === 'pending' ? 'pending' : 'active';
}

/**
 * A member's "Who's who" label from their links (PLAYER-8): a guardian's
 * players, "Emma #7, Liam #23"; a member who is a player, their number,
 * "#12", or nothing without one. Both when they're both, the number first.
 */
export function playerSummaryOf(links: { relation: Relation; name: string; jerseyNumber?: string | null }[]): string | null {
  const self = links.find((l) => l.relation === 'self');
  const guarded = links
    .filter((l) => l.relation !== 'self')
    .map((l) => playerLabel(l.name, l.jerseyNumber))
    .sort();
  const parts = [...(self?.jerseyNumber ? [`#${self.jerseyNumber}`] : []), ...guarded];
  return parts.length ? parts.join(', ') : null;
}

/**
 * Why [uid] can't be linked to a player as [relation] (PLAYER-3), or null
 * when they can: a player has at most one 'self' link, a member is 'self'
 * for at most one player per team, and a player has up to [maxGuardians]
 * guardians ('self' doesn't count). [playerLinks] are the player's links;
 * [selfPlayers] the players [uid] is 'self' for on the team.
 */
export function linkLimitProblem(
  uid: string,
  playerId: string,
  relation: Relation,
  playerLinks: { uid: string; relation: Relation }[],
  selfPlayers: string[],
  maxGuardians: number,
): 'player-already-claimed' | 'already-a-player' | 'too-many-guardians' | null {
  const others = playerLinks.filter((l) => l.uid !== uid);
  if (relation === 'self') {
    if (others.some((l) => l.relation === 'self')) return 'player-already-claimed';
    if (selfPlayers.some((p) => p !== playerId)) return 'already-a-player';
    return null;
  }
  return others.filter((l) => l.relation === 'guardian').length >= maxGuardians ? 'too-many-guardians' : null;
}

/**
 * Whether a players update changes what members' "Who's who" labels and
 * RSVP names read (PLAYER-8): an active player's name or number. The
 * players-updated trigger exits early otherwise.
 */
export function playerLabelChanged(
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
): boolean {
  if (!before || !after || playerStatusOf(after) !== 'active') return false;
  return before.displayName !== after.displayName || (before.jerseyNumber ?? null) !== (after.jerseyNumber ?? null);
}
