// The website's color scheme script (WEB-5, #111, #118, #192):
// website/scheme.js runs in every page's <head> with the browser's globals,
// stubbed here.
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { runInNewContext } from 'node:vm';
import { describe, expect, it } from 'vitest';
import { websiteSchemeValues } from '../../src/admin/inputs.js';
import { websiteSchemeOf } from '../../src/site/service.js';

const source = readFileSync(resolve(process.cwd(), '../website/scheme.js'), 'utf8');
const PICK = 'battleplan-scheme';
const HEARD = 'battleplan-scheme-default';
const NOW = Date.UTC(2026, 11, 12, 18);
const DAY = 24 * 60 * 60 * 1000;

/** What the server answers: a body, a status that isn't OK, or no answer at all. */
type Answer = { scheme: unknown } | { status: number } | 'offline';

/**
 * Loads the script in a page whose markup says [markup], with [storage] in
 * the browser and the landing page's buttons for [buttons].
 */
function page({
  markup = 'army',
  storage = {},
  answer = { scheme: null },
  buttons = ['dark', 'army', 'light', 'navy'],
  now = NOW,
}: {
  markup?: string | null;
  storage?: Record<string, string>;
  answer?: Answer;
  buttons?: string[];
  now?: number;
} = {}) {
  const attrs: Record<string, string> = markup === null ? {} : { 'data-scheme': markup };
  const root = {
    getAttribute: (name: string) => attrs[name] ?? null,
    setAttribute: (name: string, value: string) => void (attrs[name] = value),
    removeAttribute: (name: string) => void delete attrs[name],
  };
  const store = new Map(Object.entries(storage));
  const localStorage = {
    getItem: (key: string) => store.get(key) ?? null,
    setItem: (key: string, value: string) => void store.set(key, value),
    removeItem: (key: string) => void store.delete(key),
  };
  const asked: { url: string; options: unknown }[] = [];
  let settle: () => void = () => {};
  const answered = new Promise<void>((done) => (settle = done));
  const fetch = (url: string, options: unknown) => {
    asked.push({ url, options });
    const reply =
      answer === 'offline'
        ? Promise.reject(new Error('offline'))
        : Promise.resolve(
            'status' in answer
              ? { ok: false, status: answer.status, json: async () => ({}) }
              : { ok: true, status: 200, json: async () => answer },
          );
    // Settled after the script's own handlers have run.
    void reply.then(
      () => setTimeout(settle, 0),
      () => setTimeout(settle, 0),
    );
    return reply;
  };
  const listeners: Record<string, ((event: unknown) => void)[]> = {};
  const listen = (type: string, fn: (event: unknown) => void) => void (listeners[type] ??= []).push(fn);
  const buttonEls = buttons.map((scheme) => {
    const own: Record<string, string> = { 'data-scheme': scheme };
    const el = {
      disabled: true,
      getAttribute: (name: string) => own[name] ?? null,
      setAttribute: (name: string, value: string) => void (own[name] = value),
      click: () => {},
      addEventListener: (_: string, fn: () => void) => void (el.click = () => fn.call(el)),
    };
    return el;
  });
  const hint = { hidden: true };
  const document = {
    documentElement: root,
    querySelector: (selector: string) => (selector === '.lp-try' ? hint : null),
    querySelectorAll: () => buttonEls,
    addEventListener: listen,
  };
  const window = { addEventListener: listen };
  runInNewContext(source, {
    document,
    window,
    localStorage,
    fetch,
    getComputedStyle: () => ({ colorScheme: 'dark', getPropertyValue: () => '#000000' }),
    Date: { now: () => now },
    Number,
    String,
    Error,
  });
  for (const fn of listeners.DOMContentLoaded ?? []) fn({});
  return {
    /** The scheme the page is in: Black has no data-scheme. */
    scheme: () => attrs['data-scheme'] ?? 'dark',
    store,
    asked,
    answered,
    hint,
    pressed: () => buttonEls.filter((b) => b.getAttribute('aria-pressed') === 'true').map((b) => b.getAttribute('data-scheme')),
    tap: (scheme: string) => buttonEls.find((b) => b.getAttribute('data-scheme') === scheme)!.click(),
    back: () => {
      for (const fn of listeners.pageshow ?? []) fn({ persisted: true });
    },
  };
}

describe("the website's color scheme script", () => {
  it("opens in the pages' own default, and asks the site's own server, sending nothing", async () => {
    const p = page();
    expect(p.scheme()).toBe('army');
    expect(p.asked).toEqual([{ url: '/site/scheme', options: { credentials: 'omit' } }]);
    await p.answered;
    expect(p.scheme()).toBe('army');
    expect(p.store.size).toBe(0);
    expect(p.pressed()).toEqual(['army']);
    expect(p.hint.hidden).toBe(false);
  });

  it('changes to the default a super admin set when the answer comes, and keeps it for the next page (#192)', async () => {
    const first = page({ answer: { scheme: 'navy' } });
    // Not heard yet: the pages' own, for a moment.
    expect(first.scheme()).toBe('army');
    await first.answered;
    expect(first.scheme()).toBe('navy');
    expect(first.pressed()).toEqual(['navy']);
    expect(first.store.get(HEARD)).toBe('navy');
    // The next page is in it from the start.
    const next = page({ storage: { [HEARD]: 'navy' }, answer: { scheme: 'navy' } });
    expect(next.scheme()).toBe('navy');
    await next.answered;
    expect(next.scheme()).toBe('navy');
  });

  it('Black, which the pages write as no scheme at all, can be the default', async () => {
    const p = page({ answer: { scheme: 'dark' } });
    await p.answered;
    expect(p.scheme()).toBe('dark');
    expect(p.pressed()).toEqual(['dark']);
  });

  it("goes back to the pages' own when the setting is taken away", async () => {
    const p = page({ storage: { [HEARD]: 'navy' }, answer: { scheme: null } });
    expect(p.scheme()).toBe('navy');
    await p.answered;
    expect(p.scheme()).toBe('army');
    expect(p.store.has(HEARD)).toBe(false);
  });

  it("a visitor's own pick wins over the default, for its day", async () => {
    const picked = { [PICK]: `light|${NOW - 60_000}` };
    const p = page({ storage: picked, answer: { scheme: 'navy' } });
    expect(p.scheme()).toBe('light');
    await p.answered;
    expect(p.scheme()).toBe('light');
    expect(p.store.get(HEARD)).toBe('navy');
    // A day on, the pick is gone and the site is the default again.
    const later = page({ storage: { [PICK]: `light|${NOW - DAY - 1}`, [HEARD]: 'navy' }, answer: { scheme: 'navy' } });
    expect(later.scheme()).toBe('navy');
    expect(later.store.has(PICK)).toBe(false);
  });

  it('keeps a pick of another scheme, and tapping the default takes the pick away', async () => {
    const p = page({ answer: { scheme: 'navy' } });
    await p.answered;
    p.tap('light');
    expect(p.scheme()).toBe('light');
    expect(p.store.get(PICK)).toBe(`light|${NOW}`);
    // Army green isn't the default here, so it's a pick like any other.
    p.tap('army');
    expect(p.store.get(PICK)).toBe(`army|${NOW}`);
    p.tap('navy');
    expect(p.scheme()).toBe('navy');
    expect(p.store.has(PICK)).toBe(false);
    expect(p.pressed()).toEqual(['navy']);
  });

  it('keeps the default it has when the server gives no answer', async () => {
    for (const answer of ['offline', { status: 500 }, { status: 404 }] as Answer[]) {
      const p = page({ storage: { [HEARD]: 'navy' }, answer });
      await p.answered;
      expect(p.scheme()).toBe('navy');
      expect(p.store.get(HEARD)).toBe('navy');
      const fresh = page({ answer });
      await fresh.answered;
      expect(fresh.scheme()).toBe('army');
    }
  });

  it("reads a scheme it doesn't have as none, from the server or from storage", async () => {
    const p = page({ answer: { scheme: 'plaid' } });
    await p.answered;
    expect(p.scheme()).toBe('army');
    expect(p.store.has(HEARD)).toBe(false);
    const stale = page({ storage: { [HEARD]: 'tealwave' }, answer: 'offline' });
    expect(stale.scheme()).toBe('army');
    expect(stale.store.has(HEARD)).toBe(false);
    for (const scheme of [7, null, undefined, {}]) {
      const odd = page({ storage: { [HEARD]: 'navy' }, answer: { scheme } });
      await odd.answered;
      expect(odd.scheme()).toBe('army');
    }
  });

  it('a page shown again by Back looks at the default again, and asks again', async () => {
    const p = page({ answer: { scheme: null } });
    await p.answered;
    // Another page heard a new default meanwhile.
    p.store.set(HEARD, 'light');
    p.back();
    expect(p.scheme()).toBe('light');
    expect(p.asked).toHaveLength(2);
  });

  it('works without fetch, in the default it has', () => {
    const attrs: Record<string, string> = { 'data-scheme': 'army' };
    runInNewContext(source, {
      document: {
        documentElement: {
          getAttribute: (name: string) => attrs[name] ?? null,
          setAttribute: (name: string, value: string) => void (attrs[name] = value),
          removeAttribute: (name: string) => void delete attrs[name],
        },
        addEventListener: () => {},
      },
      window: { addEventListener: () => {} },
      localStorage: { getItem: () => 'navy', setItem: () => {}, removeItem: () => {} },
      Date,
      Number,
      String,
    });
    expect(attrs['data-scheme']).toBe('navy');
  });

  it('knows every scheme the setting can name, by the name the server gives it', () => {
    const known = /var SCHEMES = (\[[^\]]+\]);/.exec(source)![1];
    const schemes = JSON.parse(known) as string[];
    expect(schemes).toHaveLength(12);
    expect(websiteSchemeValues).toHaveLength(12);
    for (const value of websiteSchemeValues) expect(schemes).toContain(websiteSchemeOf({ websiteScheme: value }));
    expect(new Set(websiteSchemeValues.map((value) => websiteSchemeOf({ websiteScheme: value }))).size).toBe(12);
  });
});

describe('websiteSchemeOf', () => {
  it("gives the website's name for the app's scheme: Sky Blue is skyblue there", () => {
    expect(websiteSchemeOf({ websiteScheme: 'navy' })).toBe('navy');
    expect(websiteSchemeOf({ websiteScheme: 'sky' })).toBe('skyblue');
    expect(websiteSchemeOf({ websiteScheme: 'dark' })).toBe('dark');
  });

  it('reads anything else as none', () => {
    expect(websiteSchemeOf(undefined)).toBeNull();
    expect(websiteSchemeOf({})).toBeNull();
    expect(websiteSchemeOf({ websiteScheme: null })).toBeNull();
    expect(websiteSchemeOf({ websiteScheme: 'tealwave' })).toBeNull();
    expect(websiteSchemeOf({ websiteScheme: 'custom1' })).toBeNull();
    expect(websiteSchemeOf({ websiteScheme: 7 })).toBeNull();
    // The app's default for new people is another setting.
    expect(websiteSchemeOf({ defaultScheme: 'navy' })).toBeNull();
  });
});
