// The time zone a team takes (TEAM-1, TEAM-5, ADMIN-3), in the shape the
// rules take for teams, events, and profiles (#150).
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { UpdateGroupInput } from '../../src/admin/inputs.js';
import { TIME_ZONE_PATTERN, timeZoneId } from '../../src/shared/time_zone.js';

describe('timeZoneId', () => {
  it('takes IANA IDs', () => {
    for (const z of ['America/Chicago', 'America/Argentina/Buenos_Aires', 'America/Port-au-Prince', 'Etc/GMT+5', 'Etc/GMT-14', 'UTC']) {
      expect(timeZoneId.parse(z)).toBe(z);
    }
  });

  it('refuses anything else', () => {
    for (const z of ['', ' America/Chicago', 'America Chicago', '../etc', '+05:00', '5/Five', 'A'.repeat(65), 7, null]) {
      expect(timeZoneId.safeParse(z).success).toBe(false);
    }
    expect(UpdateGroupInput.safeParse({ groupId: 'g1', timeZone: 'Mars Olympus' }).success).toBe(false);
    expect(UpdateGroupInput.parse({ groupId: 'g1', timeZone: 'America/Denver' }).timeZone).toBe('America/Denver');
  });

  it('is the shape firestore.rules checks', () => {
    const rules = readFileSync(resolve(process.cwd(), '../firestore.rules'), 'utf8');
    expect(rules).toContain(`function zoneId(z) { return z is string && z.matches('${TIME_ZONE_PATTERN}'); }`);
  });
});
