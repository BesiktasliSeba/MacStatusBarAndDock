// MacStatusBar&Dock web apps: the web engine's start-up file (Gecko AutoConfig; Gecko skips this first line).
// Made by tools/stage-webapps.py from webapps/cookies/msbd-webapps.cfg.js + optout-rules.json; put into each engine copy by msbdwebapp.
//
// Cookie banners (KT 15 Dec: "When opening web apps like youtube etc this should not come up. It breaks the immersion of an app").
// Gecko's own Cookie Banner Handling is not built into this engine (Reynard 0.22.1: no cookiebanners service, prefs or rules list), so
// this does what its cookie injector does in its REJECT mode (cookiebanners.service.mode 1): just before a top-level page of a site in the
// bundled list is requested, that site's own "reject" (opt-out) consent cookies are set, when the site has none of them yet. Never an
// "accept" cookie, never a click on the page, nothing sent anywhere: the rules ship with the package (offline, no remote fetch).
// Rules: the opt-out cookie rules of Mozilla's cookie-banner-rules-list (https://github.com/mozilla/cookie-banner-rules-list, commit
// 7a68fd23729932a6dbd168b33b58b23442bc4754), Mozilla Public License 2.0 (https://mozilla.org/MPL/2.0/).
// It runs in the web app's own engine only (one app's process and data), never in the Reynard app.
// The person's own choice on the page always stands (291c: La Vanguardia's pay-or-accept wall, "Rechazar y suscribirse / Aceptar y continuar",
// where rejecting means subscribing, so no reject cookie can answer it: the wall shows and the person chooses there). A cookie the site already
// has is never replaced; and when the site keeps its own answer for one of these names next to ours (under another host, e.g. www.), ours is
// taken away, so the site only ever reads the person's own answer.
// What it did is kept in the app's own Gecko profile, msbd-cookies.json (rule count, per rule site how many cookies were set; WA6: where the
// site's icon came from). WA6 (291b): it also fetches the website's own icon for the app's Home Screen icon (below).
(function () {
  "use strict";
  let S = null, C = null;
  try { S = Services; C = Components; } catch (e) { return; }   // (a sandboxed start-up file has neither: then nothing is done)
  if (!S || !C || !S.obs || !S.cookies || !S.eTLD) return;
  const Ci = C.interfaces;
  const RULES = /*MSBD_RULES*/[];
  const byDomain = new Map();
  for (const r of RULES) for (const d of r.domains) byDomain.set(d, r);
  const state = { v: 1, privileged: true, rules: RULES.length, started: Date.now(), sites: {} };
  const seen = new Set();
  let timer = null;
  // Ours beside the site's own answer for the same name (another host, or another value under ours): ours goes (the person's choice stands).
  // `all`: the site's cookies in this jar, when already read. Returns how many of ours were taken away.
  function stepAside(base, rule, oa, all) {
    let n = 0;
    try {
      if (!all) all = Array.from(S.cookies.getCookiesFromHost(base, oa));
      for (const c of rule.optOut) {
        const host = c.host || ("." + base), path = c.path || "/";
        const ours = all.find(x => x.name === c.name && x.host === host && x.path === path && x.value === c.value);
        if (!ours) continue;
        const theirs = all.some(x => x !== ours && x.name === c.name && (c.unsetValue === undefined || x.value !== c.unsetValue));
        if (!theirs) continue;
        try { S.cookies.remove(ours.host, ours.name, ours.path, oa); n++; } catch (e) {}
      }
    } catch (e) {}
    return n;
  }
  function writeNow() {
    try {
      const f = S.dirsvc.get("ProfD", Ci.nsIFile);
      f.append("msbd-cookies.json");
      const out = C.classes["@mozilla.org/network/safe-file-output-stream;1"].createInstance(Ci.nsIFileOutputStream);
      out.init(f, 0x02 | 0x08 | 0x20, 0o600, 0);
      const text = JSON.stringify(state);
      out.write(text, text.length);
      out.QueryInterface(Ci.nsISafeOutputStream).finish();
    } catch (e) {}
  }
  function writeSoon() {
    if (timer) return;
    try {
      timer = C.classes["@mozilla.org/timer;1"].createInstance(Ci.nsITimer);
      timer.initWithCallback({ notify() { timer = null; writeNow(); } }, 2000, Ci.nsITimer.TYPE_ONE_SHOT);
    } catch (e) { timer = null; writeNow(); }
  }
  const observer = {
    observe(subject) {
      try {
        const ch = subject.QueryInterface(Ci.nsIHttpChannel);
        const li = ch.loadInfo;
        if (!li || li.externalContentPolicyType !== Ci.nsIContentPolicy.TYPE_DOCUMENT) return;   // (top-level pages only, as Gecko's injector)
        const uri = ch.URI;
        if (!uri || (uri.scheme !== "https" && uri.scheme !== "http")) return;
        let base = "";
        try { base = S.eTLD.getBaseDomain(uri); } catch (e) { return; }
        const rule = byDomain.get(base);
        if (!rule) return;
        const oa = li.originAttributes || {};
        const key = base + "|" + JSON.stringify(oa);
        if (seen.has(key)) {   // (set once per site and cookie jar while the app runs; later pages: ours only steps aside for the site's own answer)
          const gone = stepAside(base, rule, oa, null);
          if (gone) { const s0 = state.sites[base] || (state.sites[base] = { set: 0, kept: 0 }); s0.aside = (s0.aside || 0) + gone; writeSoon(); }
          return;
        }
        seen.add(key);
        let existing = [];
        try { existing = Array.from(S.cookies.getCookiesFromHost(base, oa)); } catch (e) { existing = []; }
        let set = 0, kept = 0;
        for (const c of rule.optOut) {
          const host = c.host || ("." + base), path = c.path || "/";
          // (the site already has this cookie -- its own answer, or ours from before: left alone, unless it holds the rule's "unset" value)
          if (existing.some(x => x.name === c.name && x.path === path && (c.unsetValue === undefined || x.value !== c.unsetValue))) { kept++; continue; }
          let expiry = Date.now() + 2592000 * 1000;   // (30 days, Gecko's injector's default; milliseconds in this engine)
          try { if (typeof S.cookies.maybeCapExpiry === "function") expiry = S.cookies.maybeCapExpiry(expiry); } catch (e) {}
          const sameSite = c.sameSite !== undefined ? c.sameSite : Ci.nsICookie.SAMESITE_LAX;
          try {
            const v = S.cookies.add(host, path, c.name, c.value, true, false, false, expiry, oa, sameSite, Ci.nsICookie.SCHEME_HTTPS);
            if (!v || v.result === undefined || v.result === Ci.nsICookieValidation.eOK) set++;
          } catch (e) {}
        }
        const gone = stepAside(base, rule, oa, existing);   // (both there since an earlier start: the person's answer stands)
        const s = state.sites[base] || (state.sites[base] = { set: 0, kept: 0 });
        s.set += set; s.kept += kept;
        if (gone) s.aside = (s.aside || 0) + gone;
        writeSoon();
      } catch (e) {}
    },
  };
  try { S.obs.addObserver(observer, "http-on-modify-request-before-cookies"); state.watching = true; } catch (e) { state.watching = false; }
  globalThis.__msbdCookieRules = observer;   // (kept alive with the engine)
  // ---- WA6 (291b): the website's own icon, fetched by this web app itself --------------------------------------------------------------------
  // After the app's first page has loaded (its own site, its own network and cookies), at most once every 30 days: the page's apple-touch-icon,
  // else the largest icon of its web app manifest, else /apple-touch-icon.png -- drawn square on white at 167, 152 and 120 px by Gecko (this
  // app's own process) into the app's Library/Caches/msbd-site-icon-<side>.png. MacStatusBar&Dock puts them in as the app's icon when the app
  // leaves the front (its root tool only checks the PNG headers and copies the files: root never decodes a picture). Any failure: no icon change.
  const ICON_SIDES = [120, 152, 167];   // (the 167 last: its time is the one SpringBoard compares)
  const ICON_MAX = 2 * 1024 * 1024, ICON_AGE = 30 * 86400 * 1000;
  function attrsOf(tag) {
    const out = {};
    const re = /([a-zA-Z_:][-a-zA-Z0-9_:.]*)\s*(?:=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+)))?/g;
    let m;
    const body = tag.replace(/^<\s*link\b/i, "").replace(/\/?>$/, "");
    while ((m = re.exec(body))) out[m[1].toLowerCase()] = m[2] !== undefined ? m[2] : m[3] !== undefined ? m[3] : m[4] !== undefined ? m[4] : "";
    return out;
  }
  function sideOf(sizes, fallback) {
    let best = 0;
    for (const t of String(sizes || "").toLowerCase().split(/\s+/)) {
      if (t === "any") return 1024;
      const m = /^(\d+)x(\d+)$/.exec(t);
      if (m && m[1] === m[2]) best = Math.max(best, +m[1]);
    }
    return best || fallback;
  }
  // The page's icon links, best first: apple-touch-icon (largest), then the manifest's address (to be read) -- each made absolute.
  function iconLinks(html, pageURL) {
    const touch = [], manifests = [];
    for (const m of String(html).slice(0, 512 * 1024).matchAll(/<link\b[^>]*>/gi)) {
      const a = attrsOf(m[0]);
      const rel = (a.rel || "").toLowerCase().split(/\s+/);
      if (!a.href) continue;
      let u;
      try { u = new URL(a.href, pageURL); } catch (e) { continue; }
      if (u.protocol !== "https:" && u.protocol !== "http:") continue;
      if (rel.includes("apple-touch-icon") || rel.includes("apple-touch-icon-precomposed")) touch.push({ url: u.href, side: sideOf(a.sizes, 180) });
      else if (rel.includes("manifest")) manifests.push(u.href);
    }
    touch.sort((x, y) => y.side - x.side);
    return { touch: touch.map(x => x.url), manifest: manifests[0] || null };
  }
  // A manifest's icons, best first: square, "any" purpose (or none) before maskable, the largest of 120 px or more; never monochrome.
  function manifestIcons(json, manifestURL) {
    const icons = Array.isArray(json && json.icons) ? json.icons : [];
    const out = [];
    for (const i of icons) {
      if (!i || typeof i.src !== "string") continue;
      const purpose = String(i.purpose || "any").toLowerCase().split(/\s+/);
      if (!purpose.includes("any") && !purpose.includes("maskable")) continue;
      const side = sideOf(i.sizes, 0);
      if (side && side < 120) continue;
      let u;
      try { u = new URL(i.src, manifestURL); } catch (e) { continue; }
      if (u.protocol !== "https:" && u.protocol !== "http:") continue;
      out.push({ url: u.href, rank: (purpose.includes("any") ? 2048 : 0) + (side || 160) });
    }
    out.sort((x, y) => y.rank - x.rank);
    return out.map(x => x.url);
  }
  globalThis.__msbdSiteIcon = { iconLinks, manifestIcons, sideOf };   // (for the Mac test)
  function cacheFile(name) {
    const f = S.dirsvc.get("Home", Ci.nsIFile);
    for (const p of ["Library", "Caches", name]) f.append(p);
    return f;
  }
  function iconFresh() {
    try { const f = cacheFile("msbd-site-icon-167.png"); return f.exists() && Date.now() - f.lastModifiedTime < ICON_AGE; } catch (e) { return false; }
  }
  function writeBytes(name, bytes) {
    const f = cacheFile(name);
    const out = C.classes["@mozilla.org/network/safe-file-output-stream;1"].createInstance(Ci.nsIFileOutputStream);
    out.init(f, 0x02 | 0x08 | 0x20, 0o600, 0);
    const bin = C.classes["@mozilla.org/binaryoutputstream;1"].createInstance(Ci.nsIBinaryOutputStream);
    bin.setOutputStream(out);
    bin.writeByteArray(Array.from(bytes));
    out.QueryInterface(Ci.nsISafeOutputStream).finish();
  }
  const timers = new Set();   // (Gecko timers, kept alive until they fire: this scope has no setTimeout)
  function later(ms, fn) {
    const t = C.classes["@mozilla.org/timer;1"].createInstance(Ci.nsITimer);
    timers.add(t);
    t.initWithCallback({ notify() { timers.delete(t); fn(); } }, ms, Ci.nsITimer.TYPE_ONE_SHOT);
    return t;
  }
  // One address's bytes (this app's own network and cookies), at most 2 MB, 15 s; null when it is not there.
  function getBytes(url, accept) {
    return new Promise(done => {
      try {
        const x = new XMLHttpRequest();   // (the WebIDL one, imported below: this Gecko has no XPCOM contract for it any more)
        x.mozBackgroundRequest = true;    // (never a sign-in prompt of its own)
        x.open("GET", url, true);
        x.responseType = "arraybuffer";
        x.timeout = 15000;
        x.setRequestHeader("Accept", accept);
        x.onload = () => {
          const b = x.response;
          done(x.status === 200 && b && b.byteLength > 0 && b.byteLength <= ICON_MAX ? { bytes: new Uint8Array(b), type: x.getResponseHeader("content-type") || "" } : null);
        };
        x.onerror = x.ontimeout = x.onabort = () => done(null);
        x.send();
      } catch (e) { done(null); }
    });
  }
  // Draws one picture square on white at each size in a windowless page of this app's own engine; the PNGs, or null (not a picture).
  async function drawSizes(pic) {
    const wb = S.appShell.createWindowlessBrowser(true);
    try {
      const doc = wb.document, win = doc.defaultView;
      const img = doc.createElementNS("http://www.w3.org/1999/xhtml", "img");
      const blobURL = win.URL.createObjectURL(new win.Blob([pic.bytes], { type: pic.type.split(";")[0] || "image/png" }));
      await new Promise((ok, no) => { img.onload = ok; img.onerror = no; img.src = blobURL; later(10000, no); });
      win.URL.revokeObjectURL(blobURL);
      const w = img.naturalWidth, h = img.naturalHeight;
      if (!(w >= 32 && h >= 32)) return null;   // (a favicon-sized picture would be a blur on the Home Screen)
      const out = [];
      for (const side of ICON_SIDES) {
        const cv = doc.createElementNS("http://www.w3.org/1999/xhtml", "canvas");
        cv.width = side; cv.height = side;
        const g = cv.getContext("2d");
        g.fillStyle = "#ffffff"; g.fillRect(0, 0, side, side);
        const k = Math.min(side / w, side / h);   // (the whole picture, centred: an icon is never cut)
        g.imageSmoothingQuality = "high";
        g.drawImage(img, (side - w * k) / 2, (side - h * k) / 2, w * k, h * k);
        const blob = await new Promise(ok => cv.toBlob(ok, "image/png"));
        if (!blob) return null;
        out.push(new Uint8Array(await blob.arrayBuffer()));
      }
      return out;
    } finally { try { wb.close(); } catch (e) {} }
  }
  async function fetchSiteIcon(pageURL) {
    const page = await getBytes(pageURL, "text/html");
    const links = page ? iconLinks(new TextDecoder().decode(page.bytes), pageURL) : { touch: [], manifest: null };
    const tries = links.touch.map(u => ["apple-touch-icon", u]);
    if (links.manifest) {
      try {
        const m = await getBytes(links.manifest, "application/manifest+json, application/json");
        if (m) for (const u of manifestIcons(JSON.parse(new TextDecoder().decode(m.bytes)), links.manifest)) tries.push(["manifest", u]);
      } catch (e) {}
    }
    tries.push(["default", new URL("/apple-touch-icon.png", pageURL).href]);
    for (const [from, url] of tries.slice(0, 6)) {
      try {
        const pic = await getBytes(url, "image/png, image/*");
        const pngs = pic ? await drawSizes(pic) : null;
        if (!pngs) continue;
        ICON_SIDES.forEach((side, i) => writeBytes("msbd-site-icon-" + side + ".png", pngs[i]));
        state.icon = { from, at: Date.now() };
        writeSoon();
        return;
      } catch (e) {}
    }
    state.icon = { from: "none", at: Date.now() };
    writeSoon();
  }
  let iconAsked = false;
  try {
    const need = ["URL", "TextDecoder", "XMLHttpRequest"].filter(n => typeof globalThis[n] === "undefined");
    if (need.length) C.utils.importGlobalProperties(need);
    S.obs.addObserver({
      observe(subject) {
        try {
          if (iconAsked) return;
          const ch = subject.QueryInterface(Ci.nsIHttpChannel);
          if (!ch.loadInfo || ch.loadInfo.externalContentPolicyType !== Ci.nsIContentPolicy.TYPE_DOCUMENT || ch.responseStatus !== 200) return;
          if (ch.URI.scheme !== "https" && ch.URI.scheme !== "http") return;
          iconAsked = true;   // (the app's first page: its own site)
          if (iconFresh()) return;
          const pageURL = ch.URI.spec;
          later(8000, () => { fetchSiteIcon(pageURL).catch(() => {}); });   // (after the page itself)
        } catch (e) {}
      },
    }, "http-on-examine-response");
  } catch (e) {}
  try {
    S.obs.addObserver({ observe() { writeNow(); } }, "profile-after-change");
  } catch (e) {}
  writeNow();
})();
