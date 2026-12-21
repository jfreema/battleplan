// The Super Admin Panel's kill switches (#206, ADMIN-20; the owner
// 2026-12-21: "add a kill switch section to the super admin panel ... I
// would like individual kill switch toggles", and then "add kill switches
// for each login type supported, instead of a single disable logins switch
// (google, apple, internal)"): reading config/app.killSwitches, whom each
// switch stops, which sign-in switch a session falls under, and when a
// sign-in switch turns a session away.
import { Timestamp } from 'firebase-admin/firestore';
import { describe, expect, it } from 'vitest';
import {
  KILL_SWITCH_CODES,
  killSwitchesOf,
  loginSwitchFor,
  loginTurnedAway,
  plainState,
  SetKillSwitchInput,
  STOPS_EVERYONE,
  stops,
  switchedOff,
} from '../../src/admin/kill_switches.js';
import { killSwitchValues } from '../../src/shared/constants.js';

const at = Timestamp.fromMillis(Date.UTC(2026, 11, 21, 15, 0, 0, 750));

describe('the switches (#206)', () => {
  it('are the eleven in the owner\'s words, sign-in split three ways, each with its own refusal code', () => {
    expect(killSwitchValues).toEqual([
      'pushes', 'emails', 'teamCreation', 'privateMessages', 'signups',
      'googleLogins', 'appleLogins', 'emailLogins', 'teamJoins', 'uploads', 'maps',
    ]);
    expect(Object.keys(KILL_SWITCH_CODES).sort()).toEqual([...killSwitchValues].sort());
    expect(new Set(Object.values(KILL_SWITCH_CODES)).size).toBe(killSwitchValues.length);
    // Team creation keeps the code apps from before already know.
    expect(KILL_SWITCH_CODES.teamCreation).toBe('group-creation-off');
    expect(switchedOff('appleLogins')).toMatchObject({ code: 'failed-precondition', message: 'apple-logins-off' });
  });

  it('reads the ones that are on, and leaves out what isn\'t a switch', () => {
    expect(killSwitchesOf(undefined)).toEqual({});
    expect(killSwitchesOf({})).toEqual({});
    expect(killSwitchesOf({ killSwitches: 'x' })).toEqual({});
    expect(
      killSwitchesOf({
        killSwitches: {
          pushes: { since: at, by: 'root' },
          maps: {},
          uploads: null,
          logins: { since: at, by: 'root' },
          emails: true,
          nope: { since: at, by: 'root' },
        },
      }),
    ).toEqual({ pushes: { since: at, by: 'root' }, maps: { since: null, by: null } });
  });

  it('reads Platform settings\' older "Anyone can create teams" turned off as team creation on', () => {
    expect(killSwitchesOf({ allowUserGroupCreation: false })).toEqual({ teamCreation: { since: null, by: null } });
    expect(killSwitchesOf({ allowUserGroupCreation: true })).toEqual({});
    // The switch's own time wins.
    expect(
      killSwitchesOf({ allowUserGroupCreation: false, killSwitches: { teamCreation: { since: at, by: 'root' } } }),
    ).toEqual({ teamCreation: { since: at, by: 'root' } });
  });

  it('stops pushes, emails and Google Maps for everyone, and nothing else for a super admin', () => {
    expect([...STOPS_EVERYONE].sort()).toEqual(['emails', 'maps', 'pushes']);
    const all = Object.fromEntries(killSwitchValues.map((n) => [n, { since: at, by: 'root' }]));
    for (const name of killSwitchValues) {
      expect(stops(all, name)).toBe(true);
      expect(stops(all, name, true)).toBe(STOPS_EVERYONE.has(name));
      expect(stops({}, name)).toBe(false);
    }
  });

  it('puts a session under Google, Apple or email by how it signed in', () => {
    expect(loginSwitchFor('google.com')).toBe('googleLogins');
    expect(loginSwitchFor('apple.com')).toBe('appleLogins');
    // BattlePlan's own accounts: a password, or an emailed sign-in link.
    expect(loginSwitchFor('password')).toBe('emailLogins');
    expect(loginSwitchFor('emailLink')).toBe('emailLogins');
    for (const other of [undefined, '', 'custom', 'anonymous', 'phone', 'facebook.com']) {
      expect(loginSwitchFor(other)).toBeNull();
    }
  });

  it('turns away sessions that signed in since the switch went on, to the second, and keeps older ones', () => {
    const second = Math.floor(at.toMillis() / 1000);
    expect(loginTurnedAway(undefined, second)).toBe(false);
    expect(loginTurnedAway({ since: at, by: 'root' }, second - 1)).toBe(false);
    expect(loginTurnedAway({ since: at, by: 'root' }, second)).toBe(true);
    expect(loginTurnedAway({ since: at, by: 'root' }, second + 3600)).toBe(true);
    // No time on either side: turned away.
    expect(loginTurnedAway({ since: null, by: null }, second - 1)).toBe(true);
    expect(loginTurnedAway({ since: at, by: 'root' }, undefined)).toBe(true);
  });

  it('keeps a switch for the audit log as plain text', () => {
    expect(plainState(undefined)).toBeNull();
    expect(plainState({ since: at, by: 'root' })).toEqual({ since: '2026-12-21T15:00:00.750Z', by: 'root' });
    expect(plainState({ since: null, by: null })).toEqual({ since: null, by: null });
  });

  it('takes a switch it knows and on or off, nothing else', () => {
    const ok = (input: unknown) => SetKillSwitchInput.safeParse(input).success;
    for (const name of killSwitchValues) {
      expect(ok({ name, on: true })).toBe(true);
      expect(ok({ name, on: false })).toBe(true);
    }
    for (const bad of [{}, { name: 'logins', on: true }, { name: 'pushes' }, { name: 'pushes', on: 'true' }, { name: 'Pushes', on: true }]) {
      expect(ok(bad)).toBe(false);
    }
  });
});
