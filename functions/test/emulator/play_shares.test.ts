// Plays shared with another team on the server (SPEC BOARD-6, #141). The
// app writes and reads `playShares` under the rules
// (test/rules/plays.test.ts); Functions clear them away: once they're past
// their 30 days (dailyCleanup), and with their team (TEAM-9). Runs against
// the Firestore emulator:
//   npm --prefix functions run emulators:test
import { Timestamp } from 'firebase-admin/firestore';
import { beforeEach, describe, expect, it } from 'vitest';
import { prunePlayShares } from '../../src/plays/service.js';
import { db } from '../../src/shared/admin.js';
import { Collections, Limits } from '../../src/shared/constants.js';
import { deleteGroupData } from '../../src/teams/service.js';

const DAY = 86_400_000;
const project = () => process.env.GCLOUD_PROJECT ?? 'demo-battleplan';
const shares = () => db().collection(Collections.playShares);

/** A shared copy of a play of team [g], made [days] days ago. */
async function share(code: string, days: number, g = 'teamA'): Promise<void> {
  await shares().doc(code).set({
    groupId: g, board: 'baseball', variant: 'full', title: 'Bunt defense', note: '', steps: [{ elements: [] }],
    sharedBy: 'alex', sharedByName: 'Alex', createdAt: Timestamp.fromMillis(Date.now() - days * DAY),
  });
}

const codes = async () => (await shares().get()).docs.map((d) => d.id).sort();

beforeEach(async () => {
  const host = process.env.FIRESTORE_EMULATOR_HOST;
  await fetch(`http://${host}/emulator/v1/projects/${project()}/databases/(default)/documents`, { method: 'DELETE' });
});

describe('shared plays (BOARD-6, #141)', () => {
  it('are deleted once they are past their 30 days, and not before', async () => {
    await share('FRESH23456', Limits.playShareDays - 1);
    await share('STALE23456', Limits.playShareDays + 1);
    await share('ELDER23456', 90);
    expect(await prunePlayShares()).toBe(2);
    expect(await codes()).toEqual(['FRESH23456']);
    // Nothing left to take the next night.
    expect(await prunePlayShares()).toBe(0);
  });

  it('go with their team, and no other team\'s do', async () => {
    await share('AAAAA23456', 1);
    await share('BBBBB23456', 1, 'teamB');
    await deleteGroupData('teamA');
    expect(await codes()).toEqual(['BBBBB23456']);
  });
});
