// The team palette (TEAM-1) lives in shared/constants.json, and
// firestore.rules lists it by hand twice: the team color, and the CHAT-18
// bubble color, which also takes the Gumdrop candies (CHAT_CANDY_COLORS,
// the ChatCandy enum in the app). Both rules lists also keep the retired
// colors (RETIRED_TEAM_COLORS, TEAM-5), so an old team still validates.
// test/unit/rules_lists.test.ts checks both rules lists against these, in
// both directions, with every other list in the rules (#46). This checks
// the palette itself, and that the candies are the app's.
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { CHAT_CANDY_COLORS } from '../../src/admin/inputs.js';
import { RETIRED_TEAM_COLORS, TEAM_COLORS } from '../../src/shared/constants.js';

describe('team palette', () => {
  it('retires Royal blue and Violet for Blue and Purple', () => {
    expect(RETIRED_TEAM_COLORS).toEqual({ '#1D4ED8': '#2F5BEA', '#9333EA': '#7C3AED' });
    for (const [old, now] of Object.entries(RETIRED_TEAM_COLORS)) {
      expect(TEAM_COLORS).not.toContain(old);
      expect(TEAM_COLORS).toContain(now);
    }
    // The new colors, Maroon and Black, are in.
    expect(TEAM_COLORS).toContain('#7F1D1D');
    expect(TEAM_COLORS).toContain('#111111');
    expect(TEAM_COLORS).toHaveLength(15);
  });

  it("the candies match the app's ChatCandy enum", () => {
    const dart = readFileSync(
      resolve(process.cwd(), '../lib/features/groups/domain/chat_colors.dart'),
      'utf8',
    );
    const candies = [...dart.matchAll(/\w+\(0xFF([0-9A-F]{6})\)/g)].map((m) => `#${m[1]}`);
    expect(candies).toEqual([...CHAT_CANDY_COLORS]);
  });
});
