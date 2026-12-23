// One callable for several actions (#54, shared/ops.ts): the Super Admin
// Panel's `admin` and the invites' `invites` take `{ op, data }`.
import { HttpsError } from 'firebase-functions/v2/https';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { admin, ADMIN_OPS } from '../../src/admin/handlers.js';
import * as inviteHandlers from '../../src/invites/handlers.js';
import { runOp } from '../../src/shared/ops.js';

type Op = (data: unknown) => Promise<unknown>;
const ops: Record<string, Op> = {
  echo: async (data) => data,
  refuse: async () => {
    throw new HttpsError('failed-precondition', 'nope');
  },
  crash: async () => {
    throw new Error('broken');
  },
};
const call = (c: unknown) => runOp('test', ops, c, (op, data) => op(data));

describe('runOp', () => {
  it('runs the op the call names, with its data', async () => {
    await expect(call({ op: 'echo', data: { groupId: 'g1' } })).resolves.toEqual({ groupId: 'g1' });
    // No data is passed on as none, for the op to read as its callable did.
    await expect(call({ op: 'echo' })).resolves.toBeUndefined();
  });

  it("refuses an op it doesn't have, the names every object has too", async () => {
    for (const op of ['nope', 'toString', 'constructor', 'hasOwnProperty', '__proto__', 'Echo']) {
      await expect(call({ op, data: {} })).rejects.toMatchObject({ code: 'invalid-argument', message: 'unknown-op' });
    }
  });

  it('refuses a call that isn\'t { op, data }', async () => {
    for (const c of [undefined, null, 'echo', {}, { op: '' }, { op: 7 }, { op: 'x'.repeat(65) }, { data: {} }]) {
      await expect(call(c)).rejects.toMatchObject({ code: 'invalid-argument', message: 'Invalid request.' });
    }
  });

  it("throws an op's failure on as it was", async () => {
    await expect(call({ op: 'refuse' })).rejects.toMatchObject({ code: 'failed-precondition', message: 'nope' });
    await expect(call({ op: 'crash' })).rejects.toThrow('broken');
  });
});

// The admin ops added since #54, which were never callables of their own.
const ADMIN_OPS_SINCE = [
  'saveCampCustomColors', 'saveDueTags', 'getMinVersions', 'setMinVersions',
  // Special edition color schemes (#200).
  'setSpecialScheme', 'listSpecialTeams',
  // Plans (#201), and what each has (#205).
  'setPlan', 'savePlan', 'planCounts',
  // Archiving teams from the panel, owners' emails, and tags (#203).
  'setGroupHidden', 'alertTeamsDeleted', 'ownerEmails', 'listTags', 'editTags',
  // Kill switches (#206).
  'setKillSwitch',
  // Blocked emails (#215).
  'listBlockedEmails', 'blockEmail', 'unblockEmail',
];
const ADMIN_OPS_THEN = () => Object.keys(ADMIN_OPS).filter((op) => !ADMIN_OPS_SINCE.includes(op));

describe('the admin callable (#54)', () => {
  const run = (data: unknown, auth?: object) => admin.run({ data, auth, rawRequest: {} } as never);
  const root = { uid: 'root', token: { superAdmin: true } };

  it("has the actions that were each their own callable, named 'admin' and the op", () => {
    // 27 then, less the first theme editor's two, which nothing called (#54),
    // and the ops added since.
    expect(ADMIN_OPS_THEN()).toHaveLength(25);
    expect(Object.keys(ADMIN_OPS)).toEqual(expect.arrayContaining(ADMIN_OPS_SINCE));
    expect(Object.keys(ADMIN_OPS)).toEqual(expect.arrayContaining(['dashboard', 'listUsers', 'deleteGroup', 'setGroupQuota']));
  });

  it('refuses anyone but a super admin before it looks at the op', async () => {
    await expect(run({ op: 'dashboard' })).rejects.toMatchObject({ code: 'unauthenticated' });
    await expect(run({ op: 'dashboard' }, { uid: 'pat', token: {} })).rejects.toMatchObject({ code: 'permission-denied' });
    await expect(run({ op: 'nope' }, { uid: 'pat', token: { superAdmin: 'true' } })).rejects.toMatchObject({
      code: 'permission-denied',
    });
  });

  it("refuses a super admin's op it doesn't know, or none", async () => {
    await expect(run({ op: 'nope' }, root)).rejects.toMatchObject({ code: 'invalid-argument', message: 'unknown-op' });
    await expect(run({ op: 'adminDashboard' }, root)).rejects.toMatchObject({ code: 'invalid-argument', message: 'unknown-op' });
    await expect(run({}, root)).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it("checks an op's data as its own callable did", async () => {
    await expect(run({ op: 'getTeam', data: {} }, root)).rejects.toMatchObject({ code: 'invalid-argument' });
    await expect(run({ op: 'setGroupQuota', data: { groupId: 'g1', quotaMb: -5 } }, root)).rejects.toMatchObject({
      code: 'invalid-argument',
    });
  });
});

describe('the invites callable (#54)', () => {
  const run = (data: unknown, auth?: object) =>
    inviteHandlers.invites.run({ data, auth, rawRequest: { ip: '1.2.3.4' } } as never);

  it("refuses an op it doesn't know before anything else, signed out too", async () => {
    await expect(run({ op: 'nope' })).rejects.toMatchObject({ code: 'invalid-argument', message: 'unknown-op' });
    await expect(run({ op: 'admin' }, { uid: 'pat', token: {} })).rejects.toMatchObject({ message: 'unknown-op' });
    await expect(run('getTeamInvite')).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it('leaves signing in to each op, as its own callable did', async () => {
    await expect(run({ op: 'getTeamInvite', data: { groupId: 'g1' } })).rejects.toMatchObject({ code: 'unauthenticated' });
    await expect(run({ op: 'sendEmailInvites', data: {} })).rejects.toMatchObject({ code: 'unauthenticated' });
    // A preview works signed out: its data is checked, not who's asking.
    await expect(run({ op: 'getInvitePreview', data: { code: 'x' } })).rejects.toMatchObject({ code: 'invalid-argument' });
  });

  it('keeps the ten old names, for apps from before it', () => {
    const names = ['getTeamInvite', 'updateGroupInvite', 'revokeGroupInvite', 'resetGroupInvite', 'getInvitePreview',
      'redeemInvite', 'sendEmailInvites', 'listEmailInvites', 'revokeInvite', 'resendEmailInvite'];
    for (const name of names) expect(typeof (inviteHandlers as Record<string, unknown>)[name], name).toBe('function');
  });
});

describe('the functions the deploys delete (tools/delete_retired_functions.sh)', () => {
  const read = (path: string) => readFileSync(resolve(process.cwd(), path), 'utf8');
  const script = read('../tools/delete_retired_functions.sh');
  const retired = [...script.slice(script.indexOf('RETIRED=('), script.indexOf('\n)\n', script.indexOf('RETIRED=('))).matchAll(/^\s+([a-zA-Z][\w ]*)$/gm)]
    .flatMap((m) => m[1].trim().split(/\s+/));
  const exported = [...read('src/index.ts').matchAll(/export \{([^}]*)\}/g)].flatMap((m) =>
    m[1].split(',').map((n) => n.trim()).filter(Boolean),
  );

  it('names the 27 admin callables #54 took out, and the place search #145 did', () => {
    const ops = ADMIN_OPS_THEN().map((op) => `admin${op[0].toUpperCase()}${op.slice(1)}`);
    // The first theme editor's two went with the callables (#54), and the
    // OpenStreetMap place search, on dev for a morning, with #145.
    expect(retired).toEqual([...ops, 'adminDeleteTheme', 'adminSaveTheme', 'searchPlaces'].sort());
  });

  it('never names a function the code still deploys, or the codebase', () => {
    expect(exported).toContain('admin');
    expect(retired.filter((name) => exported.includes(name) || name === 'default')).toEqual([]);
  });
});
