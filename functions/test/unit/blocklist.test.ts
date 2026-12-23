// Blocked emails (#215, ADMIN-21): what an entry may be, and what each one
// blocks. The owner's two wildcards, *@example.com and *example.com, never
// reach a longer name that only ends the same way.
import { Timestamp } from 'firebase-admin/firestore';
import { describe, expect, it } from 'vitest';
import {
  ALWAYS_BLOCKED,
  blockPatternOf,
  blockedEntriesOf,
  blocksEmail,
  coversPattern,
} from '../../src/email/blocklist.js';
import { Limits } from '../../src/shared/constants.js';

describe('blockPatternOf', () => {
  it('keeps an address and both kinds of domain, trimmed and in lower case', () => {
    expect(blockPatternOf(' Pat@Thunder.com ')).toBe('pat@thunder.com');
    expect(blockPatternOf('pat+fall@mail.thunder.com')).toBe('pat+fall@mail.thunder.com');
    expect(blockPatternOf('*@Thunder.com')).toBe('*@thunder.com');
    expect(blockPatternOf('*Thunder.com')).toBe('*thunder.com');
    expect(blockPatternOf('*mail.thunder.co.uk')).toBe('*mail.thunder.co.uk');
  });

  it('takes a domain on its own, or after an @, as everyone at it', () => {
    expect(blockPatternOf('thunder.com')).toBe('*@thunder.com');
    expect(blockPatternOf('@thunder.com')).toBe('*@thunder.com');
  });

  it("refuses what isn't an address or a domain, and a star that would block nearly everyone", () => {
    for (const text of [
      '', '  ', '*', '*@', '@', 'pat', 'pat@', 'pat@thunder', '*com', '*.com', '*@com', 'com',
      '*.thunder.com', 'pat*@thunder.com', 'p*@thunder.com', '*@*.com', '*@thunder.*', '**thunder.com',
      'pat@thunder.com, sam@thunder.com', 'pat @thunder.com', '*@-thunder.com', '*@thunder..com', '*@1.2.3.4',
      `*@${'a.'.repeat(Limits.blockedEmailLengthMax / 2)}com`,
    ]) {
      expect(blockPatternOf(text), text).toBeNull();
    }
  });
});

describe('blocksEmail', () => {
  it('an address blocks itself alone, in any case', () => {
    expect(blocksEmail('pat@thunder.com', ' Pat@THUNDER.com ')).toBe(true);
    expect(blocksEmail('pat@thunder.com', 'spat@thunder.com')).toBe(false);
    expect(blocksEmail('pat@thunder.com', 'pat@thunder.com.au')).toBe(false);
    expect(blocksEmail('pat@thunder.com', 'pat+fall@thunder.com')).toBe(false);
  });

  it('*@thunder.com blocks everyone at thunder.com and nowhere else', () => {
    expect(blocksEmail('*@thunder.com', 'Pat@Thunder.com')).toBe(true);
    expect(blocksEmail('*@thunder.com', 'pat@mail.thunder.com')).toBe(false);
    expect(blocksEmail('*@thunder.com', 'pat@notthunder.com')).toBe(false);
  });

  it('*thunder.com blocks its subdomains too, but never a name that only ends the same way', () => {
    expect(blocksEmail('*thunder.com', 'pat@thunder.com')).toBe(true);
    expect(blocksEmail('*thunder.com', 'pat@mail.thunder.com')).toBe(true);
    expect(blocksEmail('*thunder.com', 'pat@a.b.thunder.com')).toBe(true);
    expect(blocksEmail('*thunder.com', 'pat@notthunder.com')).toBe(false);
    expect(blocksEmail('*thunder.com', 'thunder.com@gmail.com')).toBe(false);
  });
});

describe('ALWAYS_BLOCKED', () => {
  const always = (email: string) => ALWAYS_BLOCKED.some((p) => blocksEmail(p, email));

  it('is the addresses set aside for tests and examples', () => {
    for (const email of [
      'jordan@example.com', 'jordan@mail.example.com', 'a@example.org', 'a@example.net',
      'a@team.test', 'a@nope.invalid', 'a@team.example', 'a@example', 'A@EXAMPLE.COM',
    ]) {
      expect(always(email), email).toBe(true);
    }
  });

  it('is nobody real, however close the name', () => {
    for (const email of [
      'pat@notexample.com', 'pat@example.co', 'pat@example.com.au', 'pat@example.io', 'pat@test.com', 'pat@latest',
      'pat@contest.org', 'example.com@gmail.com', 'test@gmail.com', 'pat@invalid.com',
    ]) {
      expect(always(email), email).toBe(false);
    }
  });
});

describe('coversPattern', () => {
  it('says whether an entry already blocks all another would', () => {
    // [entry, another, covered]
    const cases: [string, string, boolean][] = [
      ['pat@thunder.com', 'pat@thunder.com', true],
      ['pat@thunder.com', '*@thunder.com', false],
      ['*@thunder.com', 'pat@thunder.com', true],
      ['*@thunder.com', '*@thunder.com', true],
      ['*@thunder.com', '*thunder.com', false],
      ['*@thunder.com', '*@mail.thunder.com', false],
      ['*thunder.com', 'pat@mail.thunder.com', true],
      ['*thunder.com', '*@mail.thunder.com', true],
      ['*thunder.com', '*mail.thunder.com', true],
      ['*mail.thunder.com', '*thunder.com', false],
      ['*thunder.com', '*@notthunder.com', false],
      ['*example.com', '*@example.com', true],
    ];
    for (const [entry, other, covered] of cases) expect(coversPattern(entry, other), `${entry} over ${other}`).toBe(covered);
  });
});

describe('blockedEntriesOf', () => {
  it("reads what was saved, leaving out anything that isn't an entry", () => {
    const at = Timestamp.fromMillis(1_798_000_000_000);
    expect(blockedEntriesOf({ entries: [{ pattern: '*@thunder.com', by: 'root', at }, { pattern: 'pat@thunder.com' }] })).toEqual([
      { pattern: '*@thunder.com', by: 'root', at },
      { pattern: 'pat@thunder.com', by: null, at: null },
    ]);
    expect(blockedEntriesOf({ entries: [null, 'pat@thunder.com', {}, { pattern: 7 }, { pattern: '' }] })).toEqual([]);
    expect(blockedEntriesOf({ entries: 'nope' })).toEqual([]);
    expect(blockedEntriesOf(undefined)).toEqual([]);
  });
});
