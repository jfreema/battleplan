// The web app's font retry (#187): web/font_retry.js wraps the page's fetch()
// so a font whose download fails is tried again. It runs with the browser's
// window and document, stubbed here, and its waits are run by fake timers.
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { runInNewContext } from 'node:vm';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

const source = readFileSync(resolve(process.cwd(), '../web/font_retry.js'), 'utf8');
const APP = 'https://getbattleplan.app/app/';
const ICONS = 'assets/assets/fonts/material_symbols/MaterialSymbolsRounded.fab6d67a.ttf';

/** One answer from the stubbed network: a Response, or a failed download. */
type Answer = Response | 'fail';

/** The fetch() options the script reads and sets (Node's types lack cache). */
type Init = { method?: string; cache?: string; credentials?: string };

const font = () =>
  new Response(new Uint8Array([0, 1, 0, 0]), { status: 200, headers: { 'content-type': 'font/ttf' } });
const page = () =>
  new Response('<!DOCTYPE html>', { status: 200, headers: { 'content-type': 'text/html; charset=utf-8' } });
const missing = () => new Response('', { status: 404, headers: { 'content-type': 'text/html; charset=utf-8' } });

/**
 * Loads the script into a page whose network gives [answers] in turn, and
 * returns the page's fetch() after it, the calls the network saw, and a way
 * to show the page when it starts [hidden].
 */
function load(answers: Answer[], { hidden = false } = {}) {
  const calls: { url: string; init?: Init }[] = [];
  const listeners = new Set<() => void>();
  const document = {
    baseURI: APP,
    visibilityState: hidden ? 'hidden' : 'visible',
    addEventListener: (type: string, fn: () => void) => {
      if (type === 'visibilitychange') listeners.add(fn);
    },
    removeEventListener: (_: string, fn: () => void) => listeners.delete(fn),
  };
  const network = async (input: string | URL, init?: Init) => {
    calls.push({ url: String(input), init });
    const next = answers.shift() ?? font();
    if (next === 'fail') throw new TypeError('Failed to fetch');
    return next;
  };
  const window: { fetch: typeof network } = { fetch: network };
  runInNewContext(source, { window, document, URL, Promise, setTimeout, clearTimeout, Object, String });
  const show = () => {
    document.visibilityState = 'visible';
    for (const fn of [...listeners]) fn();
  };
  return { fetch: window.fetch, calls, show, listeners };
}

/** Runs the fetch to its end, through every wait. */
async function settle<T>(work: Promise<T>): Promise<T> {
  let done = false;
  void work.finally(() => (done = true)).catch(() => {});
  for (let i = 0; i < 50 && !done; i++) await vi.advanceTimersByTimeAsync(1000);
  return work;
}

describe('web font retry', () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  it("passes a font that downloads to the engine on the first try, with the engine's own options", async () => {
    const w = load([font()]);
    const init: Init = { credentials: 'same-origin' };
    const r = await settle(w.fetch(ICONS, init));
    expect(r.ok).toBe(true);
    expect(w.calls).toHaveLength(1);
    expect(w.calls[0].init).toBe(init);
  });

  it('tries a failed download again, skipping the cache, and hands over the font', async () => {
    const w = load(['fail', font()]);
    const r = await settle(w.fetch(ICONS));
    expect(r.headers.get('content-type')).toBe('font/ttf');
    expect(w.calls).toHaveLength(2);
    expect(w.calls[1].url).toBe(ICONS);
    expect(w.calls[1].init?.cache).toBe('reload');
  });

  it('tries again when Hosting answers with the app page or an error', async () => {
    for (const bad of [page, missing]) {
      const w = load([bad(), font()]);
      const r = await settle(w.fetch(`${APP}${ICONS}`));
      expect(r.headers.get('content-type')).toBe('font/ttf');
      expect(w.calls).toHaveLength(2);
    }
  });

  it('stops after three more tries and gives the engine the last error', async () => {
    const w = load(['fail', 'fail', 'fail', 'fail', font()]);
    await expect(settle(w.fetch(ICONS))).rejects.toThrow('Failed to fetch');
    expect(w.calls).toHaveLength(4);
  });

  it('gives the engine the last bad answer when no try gets the font', async () => {
    const w = load([page(), page(), page(), missing()]);
    const r = await settle(w.fetch(ICONS));
    expect(r.status).toBe(404);
    expect(w.calls).toHaveLength(4);
  });

  it('waits for a hidden page to be shown before trying again', async () => {
    const w = load(['fail', font()], { hidden: true });
    const work = w.fetch(ICONS);
    await vi.advanceTimersByTimeAsync(5000);
    expect(w.calls).toHaveLength(1);
    expect(w.listeners.size).toBe(1);
    w.show();
    const r = await settle(work);
    expect(r.ok).toBe(true);
    expect(w.calls).toHaveLength(2);
    expect(w.listeners.size).toBe(0);
  });

  it('tries anyway once a page has stayed hidden for 10 seconds', async () => {
    const w = load(['fail', font()], { hidden: true });
    const r = await settle(w.fetch(ICONS));
    expect(r.ok).toBe(true);
    expect(w.calls).toHaveLength(2);
  });

  it("leaves everything but the app's own fonts alone", async () => {
    for (const [input, init] of [
      ['main.dart.294d3afe.wasm', undefined],
      ['assets/FontManifest.json', undefined],
      ['https://www.gstatic.com/flutter-canvaskit/abc/fonts/x.ttf', undefined],
      [`${APP}${ICONS}`, { method: 'POST' }],
    ] as [string, Init | undefined][]) {
      const w = load(['fail', font()]);
      await expect(settle(w.fetch(input, init))).rejects.toThrow('Failed to fetch');
      expect(w.calls, input).toHaveLength(1);
    }
  });

  it("tries the engine's fallback fonts again too", async () => {
    const w = load(['fail', font()]);
    const r = await settle(w.fetch(`${APP}fonts/fallback/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2`));
    expect(r.ok).toBe(true);
    expect(w.calls).toHaveLength(2);
  });
});
