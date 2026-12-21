// A team's status (ADMIN-2, ARCH §6.2 groups.status): active, archived,
// suspended, or hidden. archivedAt, suspendedAt and hiddenAt say when;
// `status` is kept beside them so the admin panel can filter teams with one
// indexed query, in any sort, instead of scanning. Only Functions write the
// four fields.
//
// Two states read alike but aren't: `archived` is an owner's archive
// (TEAM-9), read-only and still in its people's switcher, which the Super
// Admin Panel calls Read-only; `hidden` is the panel's own Archive (#203),
// which takes the team away from everyone but super admins, as if it were
// deleted, with everything kept, until a super admin restores it.

export const teamStatusValues = ['active', 'archived', 'suspended', 'hidden'] as const;
export type TeamStatus = (typeof teamStatusValues)[number];

/**
 * A team's status from its hiddenAt, suspendedAt and archivedAt. Hidden
 * wins over suspended, which wins over archived: a hidden team is gone for
 * its people whatever else it is, and a suspended one is closed to them.
 */
export function teamStatus(group: { archivedAt?: unknown; suspendedAt?: unknown; hiddenAt?: unknown }): TeamStatus {
  if (group.hiddenAt != null) return 'hidden';
  if (group.suspendedAt != null) return 'suspended';
  if (group.archivedAt != null) return 'archived';
  return 'active';
}

/**
 * Whether a super admin archived the team from the Super Admin Panel
 * (#203): hidden from everyone on it, unreadable to them (the rules'
 * isMember), and taking nothing from them, until it's restored.
 */
export function isHidden(group: { hiddenAt?: unknown } | undefined): boolean {
  return group?.hiddenAt != null;
}

/**
 * Whether the team is closed to its people: suspended (ADMIN-3, SAFE-4) or
 * hidden (#203). Either way the rules' isMember fails for everyone on it,
 * so the server takes nothing from them either.
 */
export function closedToMembers(group: { suspendedAt?: unknown; hiddenAt?: unknown } | undefined): boolean {
  return group?.suspendedAt != null || group?.hiddenAt != null;
}

/**
 * The mark a membership made on [group] starts with (#203): `teamHidden`
 * while a super admin has archived it, so someone a super admin adds to
 * an archived team doesn't see it either. Nothing otherwise.
 */
export function hiddenMarkOf(group: { hiddenAt?: unknown } | undefined): { teamHidden?: true } {
  return isHidden(group) ? { teamHidden: true } : {};
}
