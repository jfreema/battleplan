// Tries a font's download again when it fails (#187). The engine asks for
// each font in assets/FontManifest.json once as it starts, and one whose
// download fails is left out for as long as the page stays open: without the
// icon font every icon draws as an empty box, on every screen, until the
// page is loaded again (the owner's phone, 2026-12-11, on its first load
// after a deploy whose only new font was the icon font; loading the page
// again brought the icons back). A phone loses a download easily: the
// browser put in the background while the app loads, or a bad moment on the
// mobile network. The icon font is the one most at risk, since any release
// that adds an icon gives it a new name (tools/build_hosting.sh), so it's
// the one font a returning phone has to download.
//
// So the page's fetch() gives a font from the app's own folder up to three
// more tries, a little further apart each time, when the download fails,
// the server answers with an error, or the answer is a web page (Hosting
// sends the app's page for a file that isn't there). The later tries skip
// the browser's cache, so a bad answer kept there isn't read again. A page
// that's hidden waits to be shown before the next try, since a browser in
// the background would only fail again. After the last try the engine gets
// what it would have had without this: the error, or the bad answer.
// Everything that isn't one of the app's fonts goes to the browser's fetch
// untouched.
//
// In a file of its own, which index.html loads before flutter_bootstrap.js,
// so the server's font_retry test can run it (functions/test/unit) and the
// app's Content-Security-Policy needs no exception for it (#5).
(function () {
  'use strict';

  const plainFetch = window.fetch;
  if (typeof plainFetch !== 'function') return;

  // How long to wait before each further try, in milliseconds.
  const WAITS_MS = [500, 1500, 3000];
  // The longest a hidden page waits to be shown before trying anyway.
  const HIDDEN_WAIT_MS = 10000;
  // The app's own folder, /app/ on Hosting: its fonts are under it, the
  // bundled ones in assets/ and the engine's fallback fonts in
  // fonts/fallback/ (ARCH §5.5).
  const appFolder = new URL('.', document.baseURI).href;

  /** The address of the app's font that a fetch() asks for, or null. */
  function fontAddress(input, init) {
    if (typeof input !== 'string' && !(input instanceof URL)) return null;
    if (init && init.method && String(init.method).toUpperCase() !== 'GET') return null;
    let url;
    try {
      url = new URL(String(input), document.baseURI);
    } catch (_) {
      return null;
    }
    if (!url.href.startsWith(appFolder)) return null;
    return /\.(ttf|otf|woff2?)$/i.test(url.pathname) ? url.href : null;
  }

  /** Whether an answer can't be the font: an error, or a web page. */
  function bad(response) {
    const type = response.headers.get('content-type') || '';
    return !response.ok || /^text\/html\b/i.test(type);
  }

  function pause(ms) {
    return new Promise(function (resolve) {
      setTimeout(resolve, ms);
    });
  }

  /** Waits until the page is shown, for HIDDEN_WAIT_MS at most. */
  function shown() {
    if (document.visibilityState !== 'hidden') return Promise.resolve();
    return new Promise(function (resolve) {
      const done = function () {
        document.removeEventListener('visibilitychange', done);
        clearTimeout(timer);
        resolve();
      };
      const timer = setTimeout(done, HIDDEN_WAIT_MS);
      document.addEventListener('visibilitychange', done);
    });
  }

  async function fetchFont(input, init) {
    let answer;
    let error;
    for (let attempt = 0; ; attempt++) {
      try {
        // The first try is the engine's own request, unchanged.
        answer = await plainFetch.call(
          window,
          input,
          attempt === 0 ? init : Object.assign({}, init, { cache: 'reload' }),
        );
        error = undefined;
        if (!bad(answer)) return answer;
      } catch (e) {
        error = e;
      }
      if (attempt === WAITS_MS.length) break;
      await shown();
      await pause(WAITS_MS[attempt]);
    }
    if (error !== undefined) throw error;
    return answer;
  }

  window.fetch = function (input, init) {
    return fontAddress(input, init)
      ? fetchFont(input, init)
      : plainFetch.apply(window, arguments);
  };
})();
