import { Timestamp } from 'firebase-admin/firestore';
import { describe, expect, it } from 'vitest';
import { nextOwner } from '../../src/teams/service.js';

const at = (ms: number) => Timestamp.fromMillis(ms);

describe('nextOwner', () => {
  it('prefers the longest-serving admin', () => {
    expect(nextOwner([
      { uid: 'owner', role: 'owner', joinedAt: at(1) },
      { uid: 'm1', role: 'member', joinedAt: at(2) },
      { uid: 'a2', role: 'admin', joinedAt: at(9) },
      { uid: 'a1', role: 'admin', joinedAt: at(5) },
    ], 'owner')).toBe('a1');
  });

  it('falls back to the longest-serving member, then nobody', () => {
    expect(nextOwner([
      { uid: 'owner', role: 'owner', joinedAt: at(1) },
      { uid: 'm2', role: 'member', joinedAt: at(8) },
      { uid: 'm1', role: 'member', joinedAt: at(3) },
    ], 'owner')).toBe('m1');
    expect(nextOwner([{ uid: 'owner', role: 'owner' }], 'owner')).toBeNull();
  });

  it('takes the member the owner picked while they are still on the team (AUTH-10)', () => {
    const members = [
      { uid: 'owner', role: 'owner', joinedAt: at(1) },
      { uid: 'a1', role: 'admin', joinedAt: at(2) },
      { uid: 'm1', role: 'member', joinedAt: at(3) },
    ];
    expect(nextOwner(members, 'owner', 'm1')).toBe('m1');
    expect(nextOwner(members, 'owner', 'gone')).toBe('a1');
    expect(nextOwner(members, 'owner', 'owner')).toBe('a1');
  });

  it("never picks someone who hasn't joined yet (#148)", () => {
    // Added by email and never signed in: "Not joined yet".
    const members = [
      { uid: 'owner', role: 'owner', joinedAt: at(1) },
      { uid: 'a0', role: 'admin', joinedAt: at(2), pending: true },
      { uid: 'm0', role: 'member', joinedAt: at(3), pending: true },
      { uid: 'm1', role: 'member', joinedAt: at(4), pending: false },
      { uid: 'm2', role: 'member', joinedAt: at(5) },
    ];
    // Passed over, admin or not, for the longest-serving member who has joined.
    expect(nextOwner(members, 'owner')).toBe('m1');
    // Not even when picked: the app never offers them.
    expect(nextOwner(members, 'owner', 'm0')).toBe('m1');
    expect(nextOwner(members, 'owner', 'a0')).toBe('m1');
    // A joined admin still comes first.
    expect(nextOwner([...members, { uid: 'a1', role: 'admin', joinedAt: at(9) }], 'owner')).toBe('a1');
    // With nobody else who has joined there's nobody, and the team is archived.
    expect(nextOwner(members.slice(0, 3), 'owner')).toBeNull();
  });
});

import { canChangeRole, canRemove } from '../../src/teams/service.js';

describe('role rules (SPEC §3)', () => {
  it('lets admins promote, but only owners and super admins demote', () => {
    expect(canChangeRole('admin', 'member', 'admin')).toBe(true);
    expect(canChangeRole('admin', 'admin', 'member')).toBe(false);
    expect(canChangeRole('owner', 'admin', 'member')).toBe(true);
    expect(canChangeRole('superAdmin', 'admin', 'member')).toBe(true);
    expect(canChangeRole('owner', 'owner', 'member')).toBe(false);
  });

  it('lets admins remove members, and owners remove admins, never the owner', () => {
    expect(canRemove('admin', 'member')).toBe(true);
    expect(canRemove('admin', 'admin')).toBe(false);
    expect(canRemove('owner', 'admin')).toBe(true);
    expect(canRemove('superAdmin', 'owner')).toBe(false);
  });
});
