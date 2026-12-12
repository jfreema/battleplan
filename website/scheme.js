/* The website in any of the app's twelve color schemes (#111, owner's
   request 2026-11-27: "What if clicking on the color scheme changed the
   entire website's color scheme to that scheme?").

   Army green is the site's default (#118, owner's request the same day:
   "let's make the army green one the default theme for now. dont change
   the order theyre displayed on the site, just have the army green one
   selected by default. it should clear for a user on the website after a
   while and not persist for more than a day if possible."). Every page's
   <html> says data-scheme="army", so that holds with scripts off too, and
   this script takes the default from there.

   A super admin can set another default in the app's Platform settings
   (#192, owner's request 2026-12-12: "Add a feature in the super admin
   section, at least for the web app, to be able to change which theme is
   the default theme on the landing page."). The pages are static, so this
   script asks the site's own server for it (/site/scheme, which answers
   { "scheme": "navy" }, or null for the pages' own) on every page, keeps
   the answer in this browser, and uses it from the first frame on the
   next page. Until a browser has heard, on its first page here, the page
   opens in the pages' own default and changes when the answer comes. A
   visitor's own pick still wins.

   Loaded in every page's <head>, before the page draws, so a scheme picked
   earlier is in place on the first frame: it sets data-scheme on <html>,
   which site.css's generated blocks (tools/make_web_schemes.py) turn into
   that scheme's colors (no data-scheme is Black, the app's default, dark,
   in Noir's look since #151: the colors site.css is written in), and
   points the browser's own color-scheme and
   theme-color at it. On the landing page it makes the twelve pictures in
   the color schemes band into buttons that pick one; the default takes the
   stored pick away. The pick is kept in this browser only (localStorage),
   never sent anywhere, with the time it was made, and for a day at most:
   after that it is taken away and the site is the default again. Without
   this script, the site is the pages' default. Asking the server sends
   nothing about the visitor: no pick, no cookie. The screenshots don't
   change: they show the app as it is. */
(function () {
  var KEY = "battleplan-scheme";
  // The default the server last gave this browser (#192).
  var HEARD_KEY = "battleplan-scheme-default";
  // Where the server says it: the site's own origin, by a Hosting rewrite.
  var DEFAULT_URL = "/site/scheme";
  // How long a pick lasts: a day.
  var KEEP_MS = 24 * 60 * 60 * 1000;
  var SCHEMES = ["dark", "army", "light", "skyblue", "candypop", "graphite", "navy", "darkarmy", "wildcat", "purplegold", "deserttan", "sugarrush"];
  var root = document.documentElement;
  // The pages' own default: what the markup says, or Black (dark) if it
  // says nothing (or names a scheme that's gone).
  var PAGE_DEFAULT = SCHEMES.indexOf(root.getAttribute("data-scheme")) < 0 ? "dark" : root.getAttribute("data-scheme");

  // The default the server gave this browser on an earlier page, if any.
  function heard() {
    try {
      var value = localStorage.getItem(HEARD_KEY);
      if (SCHEMES.indexOf(value) >= 0) return value;
      if (value !== null) localStorage.removeItem(HEARD_KEY);
    } catch (e) { /* Storage blocked: the pages' own. */ }
    return null;
  }

  // The site's default: the one a super admin set, as last heard, or the
  // pages' own.
  var DEFAULT = heard() || PAGE_DEFAULT;

  // The pick, if one was made in the last day. It's stored as
  // "<scheme>|<when it was picked, in milliseconds>"; anything else (a pick
  // from before picks had a time, a time in the future, a scheme that's
  // gone) is taken away, as one older than a day is.
  function stored() {
    try {
      var raw = localStorage.getItem(KEY);
      if (raw === null) return null;
      var parts = raw.split("|");
      var age = Date.now() - Number(parts[1]);
      if (parts.length === 2 && SCHEMES.indexOf(parts[0]) >= 0 && age >= 0 && age < KEEP_MS) return parts[0];
      localStorage.removeItem(KEY);
    } catch (e) { /* Storage blocked: the default. */ }
    return null;
  }

  function store(value) {
    try {
      if (value === DEFAULT) localStorage.removeItem(KEY);
      else localStorage.setItem(KEY, value + "|" + Date.now());
    } catch (e) { /* Storage blocked: the pick lasts for this page. */ }
  }

  // The browser's own colors: the scroll bars and form controls, and the
  // phone's bar over the page, follow the scheme.
  function syncMeta() {
    var css = getComputedStyle(root);
    var cs = document.querySelector('meta[name="color-scheme"]');
    var tc = document.querySelector('meta[name="theme-color"]');
    if (cs) cs.setAttribute("content", (css.colorScheme || "dark").trim());
    if (tc) tc.setAttribute("content", css.getPropertyValue("--band").trim() || "#000000");
  }

  // Puts the page in [value], or in the default when it isn't a scheme.
  function apply(value) {
    if (SCHEMES.indexOf(value) < 0) value = DEFAULT;
    if (value === "dark") root.removeAttribute("data-scheme");
    else root.setAttribute("data-scheme", value);
  }

  function current() {
    return root.getAttribute("data-scheme") || "dark";
  }

  // Marks the band's button for the scheme the page is in; set once the
  // page has its buttons.
  var mark = function () {};

  // Asks the server for the default (#192) and keeps the answer for the
  // next page. When it isn't the default the page opened with, the page
  // changes to it, unless the visitor has a pick of their own. With no
  // answer (offline, a server error) the default stays as it is.
  function ask() {
    if (typeof fetch !== "function") return;
    fetch(DEFAULT_URL, { credentials: "omit" })
      .then(function (response) {
        if (!response.ok) throw new Error("no answer");
        return response.json();
      })
      .then(function (answer) {
        // A scheme this script doesn't have reads as none.
        var value = answer && SCHEMES.indexOf(answer.scheme) >= 0 ? answer.scheme : null;
        try {
          if (value === null) localStorage.removeItem(HEARD_KEY);
          else localStorage.setItem(HEARD_KEY, value);
        } catch (e) { /* Storage blocked: asked again on the next page. */ }
        var next = value || PAGE_DEFAULT;
        if (next === DEFAULT) return;
        DEFAULT = next;
        if (stored() !== null) return;
        apply(DEFAULT);
        syncMeta();
        mark();
      })
      .catch(function () { /* The default it has. */ });
  }

  apply(stored());
  ask();

  // Again once the stylesheet is in: at DOMContentLoaded it may still be
  // loading.
  window.addEventListener("load", syncMeta);

  // A page the browser kept and shows again (Back, Forward) looks at the
  // pick again: it may have run out, or changed on another page. The
  // default may have changed too.
  window.addEventListener("pageshow", function (event) {
    if (!event.persisted) return;
    DEFAULT = heard() || PAGE_DEFAULT;
    apply(stored());
    syncMeta();
    mark();
    ask();
  });

  document.addEventListener("DOMContentLoaded", function () {
    syncMeta();
    var buttons = document.querySelectorAll(".lp-look[data-scheme]");
    if (!buttons.length) return;
    var hint = document.querySelector(".lp-try");
    if (hint) hint.hidden = false;
    mark = function () {
      for (var i = 0; i < buttons.length; i++) {
        buttons[i].setAttribute("aria-pressed", String(buttons[i].getAttribute("data-scheme") === current()));
      }
    };
    for (var i = 0; i < buttons.length; i++) {
      buttons[i].disabled = false;
      buttons[i].addEventListener("click", function () {
        var value = this.getAttribute("data-scheme");
        apply(value);
        store(value);
        syncMeta();
        mark();
      });
    }
    mark();
  });
})();
