// The time zone a callable accepts for a team (TEAM-1, TEAM-5, ADMIN-3):
// an IANA ID such as "America/Chicago" (SCHED-9), in the shape
// firestore.rules accepts for teams, events, and profiles (#150). It isn't
// checked against the server's own list of zones, so a zone the app knows
// and this server doesn't yet still makes a team; the server reads such a
// zone as UTC (knownZone in schedule/recurrence.ts).
import { z } from 'zod';

/** An IANA ID's shape, as zoneId in firestore.rules spells it. */
export const TIME_ZONE_PATTERN = '[A-Za-z][A-Za-z0-9_+/-]{0,63}';

export const timeZoneId = z.string().regex(new RegExp(`^${TIME_ZONE_PATTERN}$`));
