// test-webappcookies.js -- Web Apps 291b (ADD 3): the web engine's start-up script (webapps/cookies, staged as msbd-webapps.cfg) run in Node
// with stand-ins for the Gecko services it uses. Usage: node test-webappcookies.js <msbd-webapps.cfg> [--quiet]  (exit 0 = all PASS)
// Checks: it registers for the topic Gecko's own cookie injector uses; a top-level page of a listed site gets that site's REJECT (opt-out)
// cookies exactly as Gecko's injector sets them (domain cookie, "/", secure, not HttpOnly, not session, 30 days, the rule's SameSite, https,
// the channel's cookie jar); never for a sub-resource, a non-web scheme or an unlisted site; once per site and jar; a cookie the site
// already has is kept (unless it holds the rule's "unset" value); a sandboxed start (no Services) does nothing and throws nothing; what it
// did is written to msbd-cookies.json in the profile.
"use strict";
const fs = require("fs"), vm = require("vm"), path = require("path"), os = require("os");
const cfgPath = process.argv[2];
const quiet = process.argv.includes("--quiet");
const src = fs.readFileSync(cfgPath, "utf8");
let fails = 0;
function check(ok, what) { if (!ok) fails++; if (!quiet || !ok) console.log((ok ? "PASS  " : "FAIL  ") + what); }

const TYPE_DOCUMENT = 6, TYPE_IMAGE = 3;
function world(opts = {}) {
  const added = [], removed = [], observers = {}, files = {}, opened = [], notifications = [], pagesAsked = [], gaveBack = [], prefSaves = [], registeredActors = {}, pendingTimers = [], notifyStarts = [];
  let forceGCCalls = 0;
  const jar = opts.jar || [];   // existing cookies: {host, path, name, value, oa}
  const profDir = opts.profDir || fs.mkdtempSync(path.join(os.tmpdir(), "wacookies-"));
  const defaultPrefs = Object.assign({ "browser.safebrowsing.malware.enabled": true, "browser.safebrowsing.phishing.enabled": true, "browser.safebrowsing.update.enabled": true }, opts.defaultPrefs || {});
  const userPrefs = Object.assign({}, opts.userPrefs || {});
  function mkNSFile(initP) {
    let cur = initP;
    return {
      initWithPath(p0) { cur = p0; },
      append(n) { cur = path.join(cur, n); },
      clone() { return mkNSFile(cur); },
      get path() { return cur; },
      get leafName() { return path.basename(cur); },
      exists() { try { fs.lstatSync(cur); return true; } catch (e) { return false; } },
      isSymlink() { try { return fs.lstatSync(cur).isSymbolicLink(); } catch (e) { return false; } },
      isDirectory() { try { return fs.statSync(cur).isDirectory(); } catch (e) { return false; } },
      isFile() { try { return fs.statSync(cur).isFile(); } catch (e) { return false; } },
      get fileSize() { return fs.statSync(cur).size; },
      get lastModifiedTime() { return fs.statSync(cur).mtimeMs; },
      create(t, mode) { fs.mkdirSync(cur, { recursive: true, mode: mode || 0o700 }); },
      remove(rec) { if (rec) fs.rmSync(cur, { recursive: true, force: true }); else fs.unlinkSync(cur); },
      copyTo(destDir, name) { fs.copyFileSync(cur, path.join(destDir.path, name)); },
      moveTo(destDir, name) { fs.renameSync(cur, path.join(destDir.path, name)); cur = path.join(destDir.path, name); },
      QueryInterface() { return this; },
      get directoryEntries() {
        const list = fs.existsSync(cur) ? fs.readdirSync(cur).map(n => mkNSFile(path.join(cur, n))) : [];
        let idx = 0;
        return { hasMoreElements() { return idx < list.length; }, getNext() { return list[idx++]; } };
      },
    };
  }
  const Ci = {
    nsIHttpChannel: "nsIHttpChannel", nsIFile: { DIRECTORY_TYPE: 1 }, nsIFileOutputStream: "nsIFileOutputStream", nsISafeOutputStream: "nsISafeOutputStream",
    nsIFileInputStream: "nsIFileInputStream", nsIBinaryInputStream: "nsIBinaryInputStream",
    nsITimer: { TYPE_ONE_SHOT: 0 }, nsIContentPolicy: { TYPE_DOCUMENT, TYPE_IMAGE },
    nsICookie: { SAMESITE_NONE: 0, SAMESITE_LAX: 1, SAMESITE_STRICT: 2, SCHEME_HTTPS: 2 }, nsICookieValidation: { eOK: 0 },
  };
  const prefsObj = opts.withPrefs ? {
    getDefaultBranch(pfx) {
      const b = pfx || "";
      return {
        setIntPref(k, v) { defaultPrefs[b + k] = v; },
        getIntPref(k, d) { return (b + k) in defaultPrefs ? defaultPrefs[b + k] : d; },
        setBoolPref(k, v) { defaultPrefs[b + k] = !!v; },
        getBoolPref(k, d) { return (b + k) in defaultPrefs ? defaultPrefs[b + k] : d; },
      };
    },
    getBranch(pfx) {
      const b = pfx || "";
      return {
        getChildList(sub) {
          const pre = b + (sub || "");
          const keys = new Set([...Object.keys(defaultPrefs), ...Object.keys(userPrefs)]);
          return [...keys].filter(k => k.startsWith(pre)).map(k => k.slice(b.length));
        },
        getCharPref(k, d) { const fk = b + k; return fk in userPrefs ? String(userPrefs[fk]) : (fk in defaultPrefs ? String(defaultPrefs[fk]) : d); },
      };
    },
    getCharPref(k, d) { return k in userPrefs ? String(userPrefs[k]) : (k in defaultPrefs ? String(defaultPrefs[k]) : d); },
    setCharPref(k, v) { userPrefs[k] = String(v); },
    getIntPref(k, d) { return k in userPrefs ? Number(userPrefs[k]) : (k in defaultPrefs ? Number(defaultPrefs[k]) : d); },
    setIntPref(k, v) { userPrefs[k] = Number(v); },
    getBoolPref(k, d) { return k in userPrefs ? !!userPrefs[k] : (k in defaultPrefs ? !!defaultPrefs[k] : d); },
    setBoolPref(k, v) { userPrefs[k] = !!v; },
    savePrefFile() { prefSaves.push(Object.assign({}, userPrefs)); },
    prefHasUserValue(k) { return Object.prototype.hasOwnProperty.call(userPrefs, k); },
    clearUserPref(k) { delete userPrefs[k]; },
  } : undefined;
  const Services = {
    obs: {
      addObserver(o, topic) { observers[topic] = o; },
      notifyObservers(subj, topic, data) { notifications.push({ topic, data }); if (observers[topic]) observers[topic].observe(subj, topic, data); },
    },
    prefs: prefsObj || (opts.env ? { getDefaultBranch() { return { setIntPref(k, v) { defaultPrefs[k] = v; } }; } } : undefined),
    eTLD: { getBaseDomainFromHost(h0) { const h = h0.split("."); if (h.length < 2) throw new Error("no base"); const two = h.slice(-2).join("."); return ["co.uk", "com.au"].includes(two) ? h.slice(-3).join(".") : two; },
      getBaseDomain(uri) { const h = uri.host.split("."); if (h.length < 2) throw new Error("no base"); const two = h.slice(-2).join("."); return ["co.uk", "com.au"].includes(two) ? h.slice(-3).join(".") : two; } },
    cookies: {
      add(host, p, name, value, secure, httpOnly, session, expiry, oa, sameSite, scheme) {
        added.push({ host, path: p, name, value, secure, httpOnly, session, expiry, oa, sameSite, scheme });
        if (opts.live) { for (let i = jar.length - 1; i >= 0; i--) if (jar[i].host === host && jar[i].name === name && jar[i].path === p && JSON.stringify(jar[i].oa || {}) === JSON.stringify(oa)) jar.splice(i, 1);
          jar.push({ host, path: p, name, value, oa }); }   // (291c: the jar as Gecko keeps it -- same host, name and path: replaced)
        return { result: 0 };
      },
      remove(host, name, p, oa) {
        removed.push({ host, name, path: p, oa });
        for (let i = jar.length - 1; i >= 0; i--) if (jar[i].host === host && jar[i].name === name && jar[i].path === p && JSON.stringify(jar[i].oa || {}) === JSON.stringify(oa)) jar.splice(i, 1);
      },
      getCookiesFromHost(base, oa) { return jar.filter(c => (c.host === base || c.host === "." + base || c.host.endsWith("." + base)) && JSON.stringify(c.oa || {}) === JSON.stringify(oa)); },
      maybeCapExpiry(e) { return Math.min(e, Date.now() + 400 * 86400 * 1000); },
    },
    dirsvc: { get() { return mkNSFile(profDir); } },
    appShell: { createWindowlessBrowser() { opened.push("windowless"); throw new Error("no windowless browser in this test"); } },
    env: opts.env ? { get(k) { return Object.prototype.hasOwnProperty.call(opts.env, k) ? String(opts.env[k]) : ""; } } : undefined,
  };
  const classes = {
    "@mozilla.org/file/local;1": { createInstance() { return mkNSFile(""); } },
    "@mozilla.org/network/file-input-stream;1": { createInstance() { let buf = Buffer.alloc(0); return {
      init(file) { buf = fs.readFileSync(file.path); }, close() {}, _buf() { return buf; } }; } },
    "@mozilla.org/binaryinputstream;1": { createInstance() { let s = null; return {
      setInputStream(x) { s = x; }, available() { return s._buf().length; }, readByteArray(n) { return Array.from(s._buf().subarray(0, n)); } }; } },
    "@mozilla.org/network/safe-file-output-stream;1": { createInstance() { let f, buf = ""; return {
      init(file) { f = file; }, write(t) { buf += t; }, QueryInterface() { return this; }, finish() { fs.writeFileSync(f.path, buf); files[f.path] = buf; } }; } },
    "@mozilla.org/timer;1": { createInstance() { return { initWithCallback(cb, ms) {
      if (opts.manualTimers) pendingTimers.push({ ms, run: () => cb.notify() });
      else setImmediate(() => cb.notify());
    } }; } },
    "@mozilla.org/binaryoutputstream;1": { createInstance() { let o; return { setOutputStream(x) { o = x; }, writeByteArray(a) { o.write(Buffer.from(a).toString("latin1")); } }; } },
  };
  if (opts.perms) Services.perms = { getAllByTypes: t => opts.perms.filter(p => t.includes(p.type)), removePermission(p) { opts.perms.splice(opts.perms.indexOf(p), 1); } };
  const ASK_URL = "moz-src:///mobile/shared/components/geckoview/GeckoViewPermission.sys.mjs";   // (as the engine's own list of parts has it)
  class AskPrompt { asked = 0; async promptPermission() { this.asked++; return { allow: true }; } }
  const ChromeUtils = { registerWindowActor(name, spec) { if (opts.noActors) throw new Error("no actors in this start"); registeredActors[name] = spec; },
    importESModule(url) { if (/GeckoViewPermission/.test(url)) return url === ASK_URL ? { GeckoViewPermission: AskPrompt } : (() => { throw new Error("no such module " + url); })();
      return { EventDispatcher: { instance: "line" }, notifyStart(s, bus) { notifyStarts.push([s === Services, bus]); }, pagesHidden() { pagesAsked.push("hidden"); }, pagesShown() { pagesAsked.push("shown"); }, giveBackFreed() { gaveBack.push(notifications.filter(n => n.data === "heap-minimize").length); } }; } };
  const ctx = opts.sandboxed ? { ChromeUtils: {} } : {
    Services, ChromeUtils,
    Components: { interfaces: Ci, classes, utils: { importGlobalProperties() {}, forceGC() { forceGCCalls++; } } },
    URL, TextDecoder,
  };
  if (opts.sbBase) ctx.__msbdSafeBrowsingBase = opts.sbBase;
  ctx.globalThis = ctx;
  vm.createContext(ctx);
  let threw = null;
  try { vm.runInContext(src.split("\n").slice(1).join("\n"), ctx, { filename: "msbd-webapps.cfg" }); } catch (e) { threw = e; }
  return { added, removed, jar, observers, profDir, threw, Ci, Services, siteIcon: ctx.__msbdSiteIcon, phase0: ctx.__msbdPhase0, ctx, opened,
    defaultPrefs, userPrefs, notifications, pagesAsked, gaveBack, prefSaves, registeredActors, pendingTimers, AskPrompt, notifyStarts, forceGCCalls: () => forceGCCalls,
    load(url, type = TYPE_DOCUMENT, oa = {}) {
      const o = observers["http-on-modify-request-before-cookies"];
      if (!o) return;
      const u = new URL(url);
      o.observe({ QueryInterface() { return this; }, loadInfo: { externalContentPolicyType: type, originAttributes: oa }, URI: { scheme: u.protocol.replace(":", ""), host: u.hostname } });
    },
    state() { try { return JSON.parse(fs.readFileSync(path.join(profDir, "msbd-cookies.json"), "utf8")); } catch (e) { return null; } } };
}

(async () => {
  const w = world();
  check(!w.threw && !!w.observers["http-on-modify-request-before-cookies"], "registers for http-on-modify-request-before-cookies (Gecko's cookie injector's topic)" + (w.threw ? " -- threw " + w.threw : ""));
  const t0 = Date.now();
  w.load("https://www.youtube.com/");
  const yt = w.added.filter(c => c.host === ".youtube.com");
  check(yt.length === 2 && yt.some(c => c.name === "SOCS") && yt.some(c => c.name === "CONSENT" && c.value === "PENDING+742"),
    "YouTube page: its two opt-out cookies (SOCS, CONSENT=PENDING+742) on .youtube.com");
  check(yt.every(c => c.path === "/" && c.secure === true && c.httpOnly === false && c.session === false && c.scheme === 2 && c.sameSite === 0
    && c.expiry >= t0 + 2592000 * 1000 - 5000 && c.expiry <= Date.now() + 2592000 * 1000 + 5000 && JSON.stringify(c.oa) === "{}"),
    "... set as Gecko's injector sets them: '/', secure, not HttpOnly, not session, 30 days (ms), the rule's SameSite (None), https, the page's jar");
  const n1 = w.added.length;
  w.load("https://m.youtube.com/watch?v=x");
  check(w.added.length === n1, "a second YouTube page while the app runs: nothing set again (once per site and jar)");
  w.load("https://i.ytimg.youtube.com/x.png", TYPE_IMAGE);
  w.load("https://www.google.com/maps", TYPE_IMAGE);
  check(w.added.length === n1, "a sub-resource never sets cookies (top-level pages only)");
  w.load("https://www.google.com/maps");
  const g = w.added.slice(n1);
  check(g.length === 1 && g[0].name === "SOCS" && g[0].host === ".google.com" && g[0].sameSite === 1, "Google Maps page: Google's SOCS (opt-out) on .google.com, SameSite Lax (the default)");
  const n2 = w.added.length;
  w.load("https://www.lavanguardia.com/");
  check(w.added.length === n2 + 1 && w.added[n2].name === "euconsent-v2" && w.added[n2].host === ".lavanguardia.com", "an EU news site in the list (La Vanguardia): its opt-out consent string");
  const n3 = w.added.length;
  w.load("https://example.com/"); w.load("https://en.wikipedia.org/wiki/Main_Page");
  check(w.added.length === n3, "a site not in the list: nothing set");
  w.load("https://www.youtube.com/", TYPE_DOCUMENT, { userContextId: 3 });
  check(w.added.length === n3 + 2 && w.added.slice(n3).every(c => c.oa.userContextId === 3), "another cookie jar of the same site: its own cookies, in that jar");
  await new Promise(r => setTimeout(r, 30));
  const st = w.state();
  check(st && st.privileged === true && st.rules === 150 && st.sites["youtube.com"].set === 4 && st.sites["google.com"].set === 1 && !st.sites["example.com"],
    "msbd-cookies.json in the profile: rule count, per listed site how many were set (no address, no unlisted site)");

  const w2 = world({ jar: [{ host: ".google.com", path: "/", name: "SOCS", value: "the user's own answer" }] });
  w2.load("https://www.google.com/");
  check(w2.added.length === 0, "a site that already has the cookie (the user's own answer): kept, nothing set");
  const w3 = world({ jar: [{ host: "ok.ru", path: "/", name: "cookieChoice", value: '""' }] });
  w3.load("https://ok.ru/");
  check(w3.added.length === 1 && w3.added[0].value === "PRIVACY" && w3.added[0].host === "ok.ru", "a cookie holding the rule's 'unset' value is replaced (rule host kept as given)");
  w.load("ftp://www.youtube.com/");
  const w4 = world({ sandboxed: true });
  check(!w4.threw && Object.keys(w4.observers).length === 0 && w4.state() === null, "a sandboxed start (no Services / Components): nothing done, nothing thrown");
  check(!/optIn|"click"/.test(src), "the script holds no opt-in cookie and no click rule");
  // ---- 291c (ADD 3, La Vanguardia's pay-or-accept wall): the person's own choice on the page always stands
  const LV = "euconsent-v2";
  const w5 = world({ live: true });
  w5.load("https://www.lavanguardia.com/");
  const ours = w5.jar.find(c => c.name === LV && c.host === ".lavanguardia.com");
  check(!!ours && w5.removed.length === 0, "La Vanguardia, first page: our reject string is set (the wall still shows: rejecting there means subscribing)");
  w5.jar.push({ host: "www.lavanguardia.com", path: "/", name: LV, value: "the person's Aceptar y continuar", oa: {} });   // (the CMP's answer, host-only)
  w5.load("https://www.lavanguardia.com/noticias");
  check(w5.removed.length === 1 && w5.removed[0].host === ".lavanguardia.com" && !w5.jar.some(c => c.host === ".lavanguardia.com" && c.name === LV)
    && w5.jar.some(c => c.value === "the person's Aceptar y continuar"),
    "the person chose on the page (stored under www.): the next page takes ours away, theirs stays (never shadowed by ours)");
  const n5 = w5.added.length;
  w5.load("https://www.lavanguardia.com/");
  check(w5.added.length === n5, "... and ours is not set again while the app runs");
  await new Promise(r => setTimeout(r, 30));
  const st5 = w5.state();
  check(st5 && st5.sites["lavanguardia.com"] && st5.sites["lavanguardia.com"].aside === 1, "msbd-cookies.json counts ours taken away (aside)");
  const w6 = world({ live: true, jar: [{ host: ".lavanguardia.com", path: "/", name: LV, value: ours ? ours.value : "?", oa: {} },
    { host: "www.lavanguardia.com", path: "/", name: LV, value: "the person's answer from an earlier start", oa: {} }] });
  w6.load("https://www.lavanguardia.com/");
  check(w6.added.length === 0 && w6.removed.length === 1 && w6.removed[0].host === ".lavanguardia.com", "at a later start with both there: ours goes at the first page, nothing set");
  const w7 = world({ live: true });
  w7.load("https://www.lavanguardia.com/");
  w7.jar.find(c => c.name === LV).value = "the CMP replaced ours in place";   // (same host and path: Gecko replaces it)
  w7.jar.push({ host: "www.lavanguardia.com", path: "/", name: LV, value: "a second answer", oa: {} });
  w7.load("https://www.lavanguardia.com/x");
  check(w7.removed.length === 0, "never takes away a cookie that is not ours (a site's own value under our host stays)");
  const w8 = world({ live: true });
  w8.load("https://www.lavanguardia.com/"); w8.load("https://www.lavanguardia.com/y");
  check(w8.removed.length === 0, "ours alone (the person has not chosen yet): it stays");
  // ---- WA6 (291b): the website's own icon -- which links, in which order (the fetch and the drawing are Gecko's: device rows)
  check(!!w.observers["http-on-examine-response"], "WA6: watches the app's first page (http-on-examine-response) for its site's icon");
  check(!src.includes("@mozilla.org/xmlextras/xmlhttprequest;1") && /importGlobalProperties\(need\)/.test(src) && /"XMLHttpRequest"\]/.test(src),
    "WA6: fetches with the imported XMLHttpRequest (the pinned engine has no XPCOM XHR contract)");
  const SI = w.siteIcon;
  const html = '<html><head><link rel="icon" href="/favicon.ico"><link rel="apple-touch-icon" sizes="120x120" href="/t120.png">' +
    "<LINK REL='apple-touch-icon-precomposed' href='https://cdn.example.net/t180.png' sizes='180x180'><link rel=\"manifest\" href=\"/app.webmanifest\">" +
    '<link rel="apple-touch-icon" href="data:image/png;base64,AAAA"><link rel="apple-touch-icon" href="javascript:alert(1)"></head>';
  const L = SI ? SI.iconLinks(html, "https://www.example.org/home") : { touch: [], manifest: null };
  check(JSON.stringify(L.touch) === JSON.stringify(["https://cdn.example.net/t180.png", "https://www.example.org/t120.png"]) && L.manifest === "https://www.example.org/app.webmanifest",
    "WA6: apple-touch-icons largest first (precomposed too), made absolute; the manifest's address; never a data: or javascript: link, never the favicon");
  const M = SI ? SI.manifestIcons({ icons: [{ src: "i/48.png", sizes: "48x48" }, { src: "i/mono.png", sizes: "512x512", purpose: "monochrome" },
    { src: "i/mask.png", sizes: "512x512", purpose: "maskable" }, { src: "i/192.png", sizes: "192x192" }, { src: "i/any.svg", sizes: "any", purpose: "any maskable" },
    { src: "i/wide.png", sizes: "300x150" }] }, "https://www.example.org/m/app.webmanifest") : [];
  check(JSON.stringify(M) === JSON.stringify(["https://www.example.org/m/i/any.svg", "https://www.example.org/m/i/192.png", "https://www.example.org/m/i/wide.png", "https://www.example.org/m/i/mask.png"]),
    "WA6: manifest icons -- 'any' before maskable, largest first, never monochrome or under 120 px (" + JSON.stringify(M) + ")");

  // ---- 314 (review 311 S2): the icon fetch runs in the app's privileged engine process, so it takes less: https only, never a loopback,
  // private, link-local or .local host (by name, and by the address the answer came from), at most 2 MB (refused at the stated length or as
  // it arrives, never read whole first), a redirect that leaves https dropped before its body is used, another site's address without the
  // app's cookies; only PNG, JPEG, GIF or WebP by their own first bytes (never the server's type, never SVG) of 32..2048 px a side, looked at
  // before anything decodes them; a try is marked first, so an app that dies in it is not made to try at every start (once a day)
  const SI2 = w.siteIcon || {};
  const L2 = SI2.iconLinks ? SI2.iconLinks('<head><link rel="apple-touch-icon" sizes="180x180" href="http://www.example.org/plain.png">' +
    '<link rel="apple-touch-icon" href="https://127.0.0.1/a.png"><link rel="apple-touch-icon" href="https://100.64.0.9/b.png"><link rel="apple-touch-icon" href="https://router.local/c.png">' +
    '<link rel="apple-touch-icon" href="https://localhost/d.png"><link rel="apple-touch-icon" href="https://[::1]/e.png"><link rel="apple-touch-icon" href="https://10.1.2.3/f.png">' +
    '<link rel="apple-touch-icon" href="https://172.20.0.1/g.png"><link rel="apple-touch-icon" href="https://169.254.169.254/h.png"><link rel="apple-touch-icon" href="https://[fd00::1]/i.png">' +
    '<link rel="apple-touch-icon" href="https://2130706433/j.png"><link rel="apple-touch-icon" href="https://0.0.0.0/k.png"><link rel="apple-touch-icon" href="https://[fe80::1]/l.png">' +
    '<link rel="apple-touch-icon" sizes="152x152" href="https://cdn.example.net/ok.png"><link rel="manifest" href="http://www.example.org/m.json"></head>', "https://www.example.org/") : { touch: [], manifest: null };
  check(JSON.stringify(L2.touch) === JSON.stringify(["https://cdn.example.net/ok.png"]) && L2.manifest === null,
    "314 S2: page links: only https on a public host (no http, loopback, private, shared, link-local, .local, localhost, 0.0.0.0, numeric loopback) (" + JSON.stringify(L2) + ")");
  const M2 = SI2.manifestIcons ? SI2.manifestIcons({ icons: [{ src: "http://www.example.org/p.png", sizes: "512x512" }, { src: "https://10.0.0.8/q.png", sizes: "512x512" }, { src: "/r.png", sizes: "192x192" }] }, "https://www.example.org/m.json") : [];
  check(JSON.stringify(M2) === JSON.stringify(["https://www.example.org/r.png"]), "314 S2: manifest icons: the same rule (" + JSON.stringify(M2) + ")");
  const L3 = SI2.iconLinks ? SI2.iconLinks('<head><!-- <link rel="apple-touch-icon" sizes="any" href="https://evil.example/x.png"> --><script>var s = \'<link rel="apple-touch-icon" sizes="any" href="https://evil.example/y.png">\';</script>' +
    '<link rel="apple-touch-icon" sizes="180x180" href="/real.png"></head><body><textarea><link rel="apple-touch-icon" sizes="any" href="https://evil.example/z.png"></textarea></body>', "https://www.example.org/") : { touch: [] };
  check(JSON.stringify(L3.touch) === JSON.stringify(["https://www.example.org/real.png"]), "314 S2: links inside comments, scripts or the page's body are not the page's icon (" + JSON.stringify(L3.touch) + ")");
  // the pictures' own first bytes
  const be32 = n => [(n >>> 24) & 255, (n >>> 16) & 255, (n >>> 8) & 255, n & 255], le16 = n => [n & 255, (n >>> 8) & 255], le24 = n => [n & 255, (n >>> 8) & 255, (n >>> 16) & 255];
  const pngOf = (w0, h0) => Uint8Array.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, ...be32(w0), ...be32(h0), 8, 6, 0, 0, 0, 0, 0, 0, 0]);
  const gifOf = (w0, h0) => Uint8Array.from([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, ...le16(w0), ...le16(h0), 0, 0, 0]);
  const jpgOf = (w0, h0) => Uint8Array.from([0xff, 0xd8, 0xff, 0xe0, 0, 16, 0x4a, 0x46, 0x49, 0x46, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0, 0xff, 0xc2, 0, 17, 8, (h0 >> 8) & 255, h0 & 255, (w0 >> 8) & 255, w0 & 255, 3, 1, 0x22, 0, 2, 0x11, 1, 3, 0x11, 1]);
  const riff = (fourcc, payload) => Uint8Array.from([0x52, 0x49, 0x46, 0x46, ...le16(payload.length + 12), 0, 0, 0x57, 0x45, 0x42, 0x50, ...fourcc.split("").map(c => c.charCodeAt(0)), ...le16(payload.length), 0, 0, ...payload]);
  const vp8x = (w0, h0) => riff("VP8X", [0, 0, 0, 0, ...le24(w0 - 1), ...le24(h0 - 1)]);
  const vp8l = (w0, h0) => { const v = (w0 - 1) | ((h0 - 1) << 14); return riff("VP8L", [0x2f, v & 255, (v >>> 8) & 255, (v >>> 16) & 255, (v >>> 24) & 255]); };
  const vp8 = (w0, h0) => riff("VP8 ", [0, 0, 0, 0x9d, 0x01, 0x2a, ...le16(w0), ...le16(h0)]);
  const enc = t => Uint8Array.from(Buffer.from(t));
  const PI = SI2.picInfo || (() => null);
  const pi = (b) => JSON.stringify(PI(b));
  check(pi(pngOf(180, 180)) === '{"type":"image/png","w":180,"h":180}' && pi(gifOf(192, 192)) === '{"type":"image/gif","w":192,"h":192}'
    && pi(jpgOf(512, 256)) === '{"type":"image/jpeg","w":512,"h":256}' && pi(vp8x(300, 300)) === '{"type":"image/webp","w":300,"h":300}'
    && pi(vp8l(120, 130)) === '{"type":"image/webp","w":120,"h":130}' && pi(vp8(640, 640)) === '{"type":"image/webp","w":640,"h":640}',
    "314 S2: a picture's type and size from its own first bytes (PNG, GIF, JPEG, WebP lossy / lossless / extended) (" + [pi(pngOf(180, 180)), pi(jpgOf(512, 256)), pi(vp8l(120, 130)), pi(vp8(640, 640))].join(" ") + ")");
  check(PI(enc('<svg xmlns="http://www.w3.org/2000/svg" width="180" height="180"/>')) === null && PI(enc('<?xml version="1.0"?><svg/>')) === null
    && PI(enc("BM6\x00\x00\x00")) === null && PI(Uint8Array.from([0, 0, 1, 0, 1, 0, 16, 16])) === null && PI(enc("<html>")) === null && PI(new Uint8Array(0)) === null
    && PI(pngOf(180, 180).slice(0, 20)) === null && PI(jpgOf(512, 256).slice(0, 22)) === null,
    "314 S2: SVG, BMP, ICO, HTML, empty or cut-off bytes are no picture for an icon");
  check(SI2.PIC_MAX_SIDE === 2048, "314 S2: at most 2048 px a side");
  w.opened.length = 0;
  const big = SI2.drawSizes ? await SI2.drawSizes({ bytes: pngOf(20000, 20000), type: "image/png" }) : "no drawSizes";
  const svg = SI2.drawSizes ? await SI2.drawSizes({ bytes: enc('<svg xmlns="http://www.w3.org/2000/svg" width="180" height="180"/>'), type: "image/svg+xml" }) : "no drawSizes";
  const tiny = SI2.drawSizes ? await SI2.drawSizes({ bytes: pngOf(16, 16), type: "image/png" }) : "no drawSizes";
  check(big === null && svg === null && tiny === null && w.opened.length === 0,
    "314 S2: a 20000 px PNG, an SVG (sent as image/svg+xml) or a 16 px picture: refused before any page decodes it (" + [big, svg, tiny, w.opened.length].join(" ") + ")");
  try { await (SI2.drawSizes ? SI2.drawSizes({ bytes: pngOf(180, 180), type: "text/html" }) : null); } catch (e) {}   // (this test has no drawing page: it throws there)
  check(w.opened.length === 1, "314 S2: a real 180 px PNG goes on to the drawing page (whatever type the server said)");
  // the fetch itself, against a stand-in XMLHttpRequest
  const made = [];
  let plan = () => ({ status: 200, body: new Uint8Array(10) });
  class FakeXHR {
    constructor(opts) { this.opts = opts || {}; this.aborted = false; this.readyState = 0; this.progress = 0; made.push(this); }
    open(m, u) { this.url = u; this.readyState = 1; }
    setRequestHeader() {}
    getResponseHeader(n) { const h = plan(this.url).headers || {}; return Object.prototype.hasOwnProperty.call(h, n.toLowerCase()) ? h[n.toLowerCase()] : null; }
    get channel() { const p = plan(this.url); return { QueryInterface() { return this; }, remoteAddress: p.remote || "93.184.216.34" }; }
    abort() { if (this.aborted) return; this.aborted = true; if (this.onabort) this.onabort(); }
    send() {
      setImmediate(() => {
        const p = plan(this.url);
        this.status = p.status; this.responseURL = p.final || this.url; this.readyState = 2;
        if (this.onreadystatechange) this.onreadystatechange();
        if (this.aborted) return;
        let loaded = 0;
        for (const c of p.chunks || [p.body.length]) { loaded += c; this.progress++; if (this.onprogress) this.onprogress({ loaded }); if (this.aborted) return; }
        this.readyState = 4; this.response = p.body ? p.body.buffer : new ArrayBuffer(loaded);
        if (this.onreadystatechange) this.onreadystatechange();
        if (this.onload) this.onload();
      });
    }
  }
  w.ctx.XMLHttpRequest = FakeXHR;
  const GB = SI2.getBytes || (async () => "no getBytes");
  const page = "https://www.example.org/start?code=one-time#x";
  let got = await GB("https://www.example.org/a.png", "image/*", page);
  check(got && got.bytes && got.bytes.length === 10 && made.length === 1 && !made[0].opts.mozAnon, "314 S2: an icon of the app's own site: fetched with its cookies (" + JSON.stringify(got) + ")");
  made.length = 0;
  got = await GB("https://cdn.example.net/a.png", "image/*", page);
  check(got && made.length === 1 && made[0].opts.mozAnon === true, "314 S2: another site's address: without the app's cookies (mozAnon)");
  made.length = 0;
  plan = () => ({ status: 200, headers: { "content-length": String(3 << 20) }, chunks: [1 << 20, 1 << 20, 1 << 20] });
  got = await GB("https://www.example.org/a.png", "image/*", page);
  check(got === null && made[0] && made[0].aborted && made[0].progress === 0, "314 S2: a stated length over 2 MB: stopped before the body");
  made.length = 0;
  plan = () => ({ status: 200, chunks: [1 << 20, 1 << 20, 1 << 20, 1 << 20] });
  got = await GB("https://www.example.org/a.png", "image/*", page);
  check(got === null && made[0] && made[0].aborted && made[0].progress === 3, "314 S2: no stated length, the body passes 2 MB: stopped there (" + (made[0] && made[0].progress) + " parts)");
  made.length = 0;
  plan = () => ({ status: 200, final: "http://www.example.org/a.png", body: new Uint8Array(10) });
  got = await GB("https://www.example.org/a.png", "image/*", page);
  check(got === null && made[0] && made[0].aborted, "314 S2: redirected to http: dropped before its body");
  made.length = 0;
  plan = () => ({ status: 200, final: "https://172.31.255.1/a.png", body: new Uint8Array(10) });
  got = await GB("https://www.example.org/a.png", "image/*", page);
  check(got === null && made[0] && made[0].aborted, "314 S2: redirected to a private address: dropped");
  made.length = 0;
  plan = () => ({ status: 200, remote: "10.200.0.20", body: new Uint8Array(10) });
  got = await GB("https://intranet-name.example.org/a.png", "image/*", page);
  const plan2 = plan; plan = () => ({ status: 200, remote: "::ffff:127.0.0.1", body: new Uint8Array(10) });
  const got2 = await GB("https://www.example.org/b.png", "image/*", page);
  plan = plan2;
  check(got === null && got2 === null, "314 S2: a public name that answers from a private or loopback address: dropped");
  made.length = 0;
  got = await GB("http://www.example.org/a.png", "image/*", page);
  const got3 = await GB("https://127.0.0.1/a.png", "image/*", page);
  check(got === null && got3 === null && made.length === 0, "314 S2: an http or loopback address is never asked");
  // the page asked again without its query (a one-time sign-in code is never sent twice); a try marked first, once a day
  plan = () => ({ status: 404, body: new Uint8Array(0) });
  made.length = 0;
  fs.mkdirSync(path.join(w.profDir, "Library", "Caches"), { recursive: true });
  if (SI2.fetchSiteIcon) await SI2.fetchSiteIcon(page);
  const tryMark = path.join(w.profDir, "Library", "Caches", "msbd-site-icon.try");
  check(made.length > 0 && made[0].url === "https://www.example.org/start" && fs.existsSync(tryMark),
    "314 S2: the page asked again without its query or fragment; a try marked before the first request (" + (made[0] && made[0].url) + ")");
  check(SI2.iconFresh && SI2.iconFresh() === true, "314 S2: a try in the last day: no new try at this start");
  const day2 = (Date.now() - 2 * 86400 * 1000) / 1000;
  if (fs.existsSync(tryMark)) fs.utimesSync(tryMark, day2, day2);
  check(SI2.iconFresh && SI2.iconFresh() === false, "314 S2: a try 2 days ago: tried again");
  // ---- 375 (Item 9): start-up pointer/hover capabilities from MSBD_WEBAPP_DESKTOP_INPUT
  const wDesk = world({ env: { MSBD_WEBAPP_DESKTOP_INPUT: "1" } });
  const wTouch = world({ env: { MSBD_WEBAPP_DESKTOP_INPUT: "0" } });
  check(!wDesk.threw && wDesk.defaultPrefs["ui.primaryPointerCapabilities"] === 6 && wDesk.defaultPrefs["ui.allPointerCapabilities"] === 7,
    "375: desktop input (MSBD_WEBAPP_DESKTOP_INPUT=1) seeds Fine|Hover (6) and Coarse|Fine|Hover (7) on default prefs");
  check(!wTouch.threw && wTouch.defaultPrefs["ui.primaryPointerCapabilities"] === 1 && wTouch.defaultPrefs["ui.allPointerCapabilities"] === 1,
    "375: touch-only start (MSBD_WEBAPP_DESKTOP_INPUT=0) seeds Coarse (1, 1) on default prefs");

  // ---- Phase 0 (358a): Smart Safe Browsing shared cache + start-up deferral (Safe Browsing stays on) + dynamic pacer registration
  const sbBase = fs.mkdtempSync(path.join(os.tmpdir(), "wasb-shared-"));
  const wp1 = world({
    withPrefs: true,
    manualTimers: true,
    sbBase,
    userPrefs: {
      "gfx.display.max-frame-rate": 60,
      "layout.frame_rate": 60,
      "browser.safebrowsing.provider.mozilla.lastupdatetime": "1766240000000",
      "browser.safebrowsing.provider.mozilla.nextupdatetime": "1766261600000",
    },
  });
  check(!wp1.threw && wp1.registeredActors.WebAppsPacer && wp1.registeredActors.WebAppsPacer.safeForUntrustedWebProcess === true,
    "358a: registers WebAppsPacer JSWindowActor with safeForUntrustedWebProcess");
  {
    const pages = wp1.registeredActors.WebAppsPages;
    wp1.Services.obs.notifyObservers(null, "application-background", "");
    wp1.Services.obs.notifyObservers(null, "application-foreground", "");
    check(pages && pages.allFrames === true && !pages.child.events && pages.safeForUntrustedWebProcess === true && wp1.pagesAsked.join() === "hidden,shown",
      "505: every frame can be asked, nothing listens in a page, and the web app's hiding asks (" + wp1.pagesAsked.join() + ")");
  }
  // ---- 570: Notifications and Badges: nothing in the engine without the switch
  {
    const begin = async (said, userPrefs) => { const w = world({ withPrefs: true, userPrefs, env: said === undefined ? {} : { MSBD_WEBAPP_NOTIFY: said } });
      const early = w.notifyStarts.length + (w.registeredActors.WebAppsNotify ? 1 : 0);
      w.observers["profile-after-change"].observe(null, "profile-after-change"); w.observers["profile-after-change"].observe(null, "profile-after-change");
      await new Promise(r => setTimeout(r, 20));
      return { early, starts: JSON.stringify(w.notifyStarts), actor: w.registeredActors.WebAppsNotify, refused: w.defaultPrefs["permissions.default.desktop-notification"], wrote: Object.keys(w.userPrefs).filter(k => /notif/i.test(k)).length }; };
    const none = await begin(), empty = await begin(""), on = await begin("1"), off = await begin("0");
    check([none, empty, off].every(x => !x.actor && x.refused === 2) && on.refused === undefined, "570: the switch off: every website is refused, no actor; on: the engine asks as before");
    check([none, empty, off].every(x => x.starts === "[]" && x.wrote === 0), "570: the switch off: our module's part is not started, and nothing is written into the settings");
    check(on.early === 0 && on.starts === '[[true,"line"]]' && on.actor && on.actor.allFrames === false && on.actor.safeForUntrustedWebProcess === true
      && Object.keys(on.actor.child.events).join() === "DOMWindowCreated" && !on.actor.parent.events, "570: the switch on: once, after the profile is there, for the page itself and not its frames");
    // a website that asks anyway: the engine gives every request to the app layer, whatever its default says
    const asks = async (said, userPrefs, types) => { const w = world({ withPrefs: true, userPrefs, env: said === undefined ? {} : { MSBD_WEBAPP_NOTIFY: said } });
      w.observers["profile-after-change"].observe(null, "profile-after-change"); await new Promise(r => setTimeout(r, 20));
      const list = { length: types.length, QueryInterface: () => list, queryElementAt: i => ({ type: types[i], QueryInterface() { return this; } }) };
      const prompt = new w.AskPrompt(), said1 = await prompt.promptPermission({ types: list }); return (said1.allow ? "yes" : "no") + prompt.asked; };
    const P = "desktop-notification", cleaned = { "msbd.webapps.notificationsOff": true };
    const refusedAsk = [await asks(undefined, {}, [P]), await asks("", cleaned, [P])], others = [await asks("", {}, ["geolocation"]), await asks("", {}, [P, "geolocation"]), await asks("1", {}, [P])];
    check(refusedAsk.join() === "no0,no0", "570: the switch off: a website that asks anyway gets no, and nobody is asked, at every start (" + refusedAsk.join() + ")");
    check(others.join() === "yes1,yes1,yes1", "570: every other question goes on to the app layer, and with the switch on this one too (" + others.join() + ")");
    // (570b) the engine's list lies on the disk: a yes in it is not heard of at a start, and what an earlier start wrote down says nothing about it
    // (the web app may have ended between the two, or an older version may have been in between)
    const listed = async (said, more) => { const perms = [[P, 1], [P, 2], [P, 1], ["geolocation", 1]].map(([type, capability]) => ({ type, capability }));
      const w = world(Object.assign({ withPrefs: true, perms, env: said === undefined ? {} : { MSBD_WEBAPP_NOTIFY: said } }, more)); w.observers["profile-after-change"].observe(null, "profile-after-change");
      await new Promise(r => setTimeout(r, 20)); const p = new w.AskPrompt(), l = { length: 1, QueryInterface: () => l, queryElementAt: () => ({ type: P }) }; await p.promptPermission({ types: l });
      return perms.map(x => x.type[0] + x.capability).join("") + " asked " + p.asked; };
    const lists = [await listed("0", { userPrefs: cleaned }), await listed("0", {}), await listed("0", { noActors: true })];
    check(lists.every(x => x === "d2g1 asked 0"), "570b: the switch off: a yes in the engine's list goes at every start, also when our module is not there; the rest of the list stays (" + lists.join("; ") + ")");
    check(await listed("1", {}) === "d1d2d1g1 asked 1", "570b: the switch on: the start-up script takes nothing from that list");
    const unsaid = [await listed(undefined, {}), await listed("", {}), await listed(undefined, { noActors: true })];
    check(unsaid.every(x => x === "d1d2d1g1 asked 0"), "706: our part of the app was not loaded (a full disk, the safe mode): refused for that time, but every yes is there at the next start (" + unsaid.join("; ") + ")");
    // the app layer writes a yes from its own list back at every page's start
    const gone = [], w = world({ withPrefs: true, env: { MSBD_WEBAPP_NOTIFY: "0" } }), won = world({ withPrefs: true, env: { MSBD_WEBAPP_NOTIFY: "1" } });
    check(!world({ withPrefs: true, env: {} }).observers["perm-changed"], "706: ... nor is one taken away as the app layer writes it back");
    w.Services.perms = { removePermission(p) { gone.push(p.type + p.capability); } };
    const kept = (type, capability) => { const p = { type, capability, QueryInterface: () => p }; return p; };
    const hears = w.observers["perm-changed"] || { observe() {} };
    for (const what of ["added", "changed", "deleted"]) hears.observe(kept("desktop-notification", 1), "perm-changed", what);
    for (const p of [kept("desktop-notification", 2), kept("geolocation", 1)]) hears.observe(p, "perm-changed", "added");
    hears.observe(null, "perm-changed", "cleared");
    check(gone.join() === "desktop-notification1,desktop-notification1" && !won.observers["perm-changed"], "570: the switch off: a yes from the app layer's own list goes as it comes, nothing else does (" + gone.join() + ")");
  }
  // ---- 505: our module changed under a web app that was already there (an update): Gecko's compiled copy goes, once
  {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), "wastale-")), mod = path.join(dir, "modules", "WebAppsPacer.sys.mjs");
    fs.mkdirSync(path.dirname(mod)); fs.writeFileSync(mod, "one");
    const start = prefs => { const w = world({ withPrefs: true, profDir: dir, userPrefs: prefs }); w.observers["profile-after-change"].observe(null, "profile-after-change");
      return { thrown: w.notifications.filter(n => n.topic === "startupcache-invalidate").length, prefs: Object.assign({}, w.userPrefs), saved: w.prefSaves.length }; };
    const a = start({}), b = start(a.prefs);
    check(a.thrown === 1 && a.saved === 1, "505: a web app that never said which module it has: its start-up caches go once");
    check(b.thrown === 0 && b.saved === 0, "505: the same module: the caches stay, nothing is written");
    fs.writeFileSync(mod, "one, changed");
    const c = start(b.prefs), d = start(c.prefs);
    check(c.thrown === 1 && d.thrown === 0, "505: a changed module: the caches go once, not at every start");
    fs.rmSync(mod);
    check(start(d.prefs).thrown === 0, "505: no module there: nothing is thrown away");
    fs.rmSync(dir, { recursive: true, force: true });
  }
  check(wp1.defaultPrefs["gfx.display.max-frame-rate"] === 0 && wp1.defaultPrefs["layout.frame_rate"] === -1
    && !("gfx.display.max-frame-rate" in wp1.userPrefs) && !("layout.frame_rate" in wp1.userPrefs),
    "358a: start-up restores full native display refresh rate (0 / -1) and clears any stale persisted frame-rate cap");
  check(wp1.defaultPrefs["browser.safebrowsing.malware.enabled"] === true
    && wp1.defaultPrefs["browser.safebrowsing.phishing.enabled"] === true
    && wp1.defaultPrefs["browser.safebrowsing.update.enabled"] === false,
    "358a: Safe Browsing protection stays ON at start-up while background list downloads wait past start-up");
  const rsDeferred = wp1.userPrefs["app.update.lastUpdateTime.services-settings-poll-changes"];
  const nowSec0 = Math.floor(Date.now() / 1000);
  check(Number.isFinite(rsDeferred) && rsDeferred >= nowSec0 - 86400 + 550 && rsDeferred <= nowSec0 - 86400 + 650,
    "358a: fresh profile defers initial RemoteSettings background poll by ~10 min past cold start-up (" + rsDeferred + ")");
  fs.mkdirSync(path.join(wp1.profDir, "safebrowsing"), { recursive: true });
  fs.writeFileSync(path.join(wp1.profDir, "safebrowsing", "mozstd-track-digest256.vlpset"), Buffer.from([1, 2, 3, 4, 5, 6]));
  fs.writeFileSync(path.join(wp1.profDir, "safebrowsing", "mozstd-track-digest256.sbstore"), Buffer.from([7, 8, 9, 10]));
  wp1.Services.obs.notifyObservers(null, "safebrowsing-update-finished", "success mozilla");
  for (const t of wp1.pendingTimers.splice(0)) t.run();
  const gcAfterSB = wp1.forceGCCalls();
  wp1.Services.obs.notifyObservers(null, "remote-settings:changes-poll-end", "");
  for (const t of wp1.pendingTimers.splice(0)) t.run();
  const sharedDirPath = path.join(sbBase, "com.besiktasliseba.macstatusbaranddock", "webapps-safebrowsing");
  check(fs.existsSync(path.join(sharedDirPath, "mozstd-track-digest256.vlpset"))
    && fs.existsSync(path.join(sharedDirPath, "mozstd-track-digest256.sbstore"))
    && fs.existsSync(path.join(sharedDirPath, "meta.json"))
    && gcAfterSB >= 1
    && wp1.forceGCCalls() > gcAfterSB
    && wp1.notifications.some(n => n.topic === "memory-pressure" && n.data === "heap-minimize")
    && wp1.defaultPrefs["browser.safebrowsing.update.enabled"] === true,
    "358a: post-update publishes compiled Safe Browsing lists to shared cache, runs GC + heap-minimize after Safe Browsing and RemoteSettings polls, and re-enables due updates after deferral");

  check(wp1.gaveBack.length === 2 && wp1.gaveBack[0] === 1 && wp1.gaveBack[1] === 2, "505: after each of the two list updates the freed memory goes back, after the clean-up (" + wp1.gaveBack.join() + ")");

  // A brand-new web app profile #2 seeds its Safe Browsing tables and timestamps at start-up from the shared cache
  const wp2 = world({ withPrefs: true, manualTimers: true, sbBase });
  check(fs.existsSync(path.join(wp2.profDir, "safebrowsing", "mozstd-track-digest256.vlpset"))
    && fs.readFileSync(path.join(wp2.profDir, "safebrowsing", "mozstd-track-digest256.vlpset")).equals(Buffer.from([1, 2, 3, 4, 5, 6]))
    && wp2.userPrefs["browser.safebrowsing.provider.mozilla.lastupdatetime"] === "1766240000000"
    && wp2.userPrefs["browser.safebrowsing.provider.mozilla.nextupdatetime"] === "1766261600000",
    "358a: a new web app profile seeds compiled Safe Browsing tables + timestamps from the shared cache before SafeBrowsing.init()");

  // Symlinked shared cache is refused
  const sbSymBase = fs.mkdtempSync(path.join(os.tmpdir(), "wasb-sym-"));
  fs.mkdirSync(path.join(sbSymBase, "com.besiktasliseba.macstatusbaranddock"), { recursive: true });
  fs.symlinkSync(sharedDirPath, path.join(sbSymBase, "com.besiktasliseba.macstatusbaranddock", "webapps-safebrowsing"));
  const wpSym = world({ withPrefs: true, manualTimers: true, sbBase: sbSymBase });
  check(!fs.existsSync(path.join(wpSym.profDir, "safebrowsing", "mozstd-track-digest256.vlpset")),
    "358a: a symlinked shared Safe Browsing folder is never followed");

  // Direct behavioural test of WebAppsPacer.sys.mjs (when staged alongside msbd-webapps.cfg)
  const pacerPath = path.join(path.dirname(cfgPath), "WebAppsPacer.sys.mjs");
  if (fs.existsSync(pacerPath)) {
    const { pathToFileURL } = require("url");
    const pacerMod = await import(pathToFileURL(pacerPath).href);
    const pPrefs = { "gfx.display.max-frame-rate": 0, "layout.frame_rate": -1 };
    const pUserPrefs = {};
    const pEnv = {};
    const pSvc = {
      env: { set(k, v) { pEnv[k] = String(v); } },
      prefs: {
        getDefaultBranch() { return { setIntPref(k, v) { pPrefs[k] = v; } }; },
        setIntPref(k, v) { pUserPrefs[k] = v; pPrefs[k] = v; },
        prefHasUserValue(k) { return Object.prototype.hasOwnProperty.call(pUserPrefs, k); },
        clearUserPref(k) { delete pUserPrefs[k]; },
      },
    };
    pacerMod.WebAppsPacerParent.resetAll(pSvc);
    const parentActor = new pacerMod.WebAppsPacerParent();
    const childActor = new pacerMod.WebAppsPacerChild();
    let fakeNow = 1000;
    const timersMap = new Map();
    let nextTid = 1, vids = [], anims = [];
    const docListeners = {}, winListeners = {};
    const fakeDoc = {
      hidden: false,
      documentElement: {},
      addEventListener(t, fn) { docListeners[t] = fn; },
      removeEventListener(t) { delete docListeners[t]; },
      querySelectorAll(sel) { return sel === "video" ? vids : []; },
      getAnimations() { return anims; },
    };
    const fakeWin = {
      performance: { now: () => fakeNow },
      MutationObserver: class { constructor(cb) { this.cb = cb; } observe() {} disconnect() {} },
      addEventListener(t, fn) { winListeners[t] = fn; },
      removeEventListener(t) { delete winListeners[t]; },
      setTimeout(fn, ms) { const id = nextTid++; timersMap.set(id, { fn, due: fakeNow + ms }); return id; },
      clearTimeout(id) { timersMap.delete(id); },
    };
    Object.defineProperty(childActor, "contentWindow", { get: () => fakeWin });
    Object.defineProperty(childActor, "document", { get: () => fakeDoc });
    childActor.sendAsyncMessage = (name, data) => {
      pacerMod.WebAppsPacerConstants.applyParentRate(!!(data && data.coalesce), pSvc);
      parentActor.receiveMessage({ name, data });
    };
    childActor.handleEvent({ type: "DOMContentLoaded" });
    check(timersMap.size === 0 && pPrefs["gfx.display.max-frame-rate"] === 0 && pPrefs["layout.frame_rate"] === -1
      && pEnv.MSBD_WEBAPP_PACED_HZ === "0",
      "358a pacer: zero timers at rest and full native refresh rate (0 / -1 / env=0)");
    // Low-rate event stream (~2.5 events/s, e.g. live EventStreams feed) AND thin progress strip (height 20 px)
    anims = [{ playState: "running", effect: { target: { getBoundingClientRect: () => ({ width: 420, height: 20 }) } } }];
    for (let i = 0; i < 4; i++) { fakeNow += 380; childActor.noteMutation(); }
    check(pPrefs["gfx.display.max-frame-rate"] === pacerMod.WebAppsPacerConstants.PACED_HZ
      && pUserPrefs["gfx.display.max-frame-rate"] === pacerMod.WebAppsPacerConstants.PACED_HZ
      && pEnv.MSBD_WEBAPP_PACED_HZ === String(pacerMod.WebAppsPacerConstants.PACED_HZ)
      && timersMap.size === 1,
      "358a pacer: sustained non-scrolling DOM streaming coalesces commits to " + pacerMod.WebAppsPacerConstants.PACED_HZ + " Hz");
    winListeners.touchmove();
    check(pPrefs["gfx.display.max-frame-rate"] === 0 && pPrefs["layout.frame_rate"] === -1
      && !("gfx.display.max-frame-rate" in pUserPrefs) && !("layout.frame_rate" in pUserPrefs)
      && pEnv.MSBD_WEBAPP_PACED_HZ === "0" && timersMap.size === 0,
      "358a pacer: touch/wheel/key input immediately restores full native refresh rate on frame 0 and clears user prefs & timers");
    fakeNow += 100;
    for (let i = 0; i < 10; i++) { fakeNow += 45; childActor.noteMutation(); }
    check(pPrefs["gfx.display.max-frame-rate"] === 0, "358a pacer: mutations during the post-input hold keep full native refresh rate");
    fakeNow += 800;
    // Tiny <= 64x64 blinking cursor/status dot does not block high-rate token streaming coalescing
    anims = [{ playState: "running", effect: { target: { getBoundingClientRect: () => ({ width: 12, height: 18 }) } } }];
    for (let i = 0; i < 10; i++) { fakeNow += 45; childActor.noteMutation(); }
    check(pPrefs["gfx.display.max-frame-rate"] === pacerMod.WebAppsPacerConstants.PACED_HZ,
      "358a pacer: tiny cursor/status dot blink does not defeat streaming coalescing");
    // Large visual animation immediately restores full native refresh rate
    fakeNow += 250;
    anims = [{ playState: "running", effect: { target: { getBoundingClientRect: () => ({ width: 320, height: 240 }) } } }];
    childActor.noteMutation();
    check(pPrefs["gfx.display.max-frame-rate"] === 0 && pPrefs["layout.frame_rate"] === -1,
      "358a pacer: a real page animation (> 64 px) keeps full native refresh rate");
    anims = [];
    fakeNow += 250;
    for (let i = 0; i < 10; i++) { fakeNow += 45; childActor.noteMutation(); }
    check(pPrefs["gfx.display.max-frame-rate"] === pacerMod.WebAppsPacerConstants.PACED_HZ, "358a pacer: coalescing resumes once animation ends");
    fakeNow += 1800;
    for (const [id, entry] of [...timersMap.entries()]) { timersMap.delete(id); entry.fn(); }
    check(pPrefs["gfx.display.max-frame-rate"] === 0 && pPrefs["layout.frame_rate"] === -1 && timersMap.size === 0,
      "358a pacer: when streaming stops, quiet timeout restores full native refresh rate with 0 timers left");

    // ---- 505: what the pages of a hidden web app would lose with the graphics helper
    const el = (localName, more) => Object.assign({ localName, openOrClosedShadowRoot: null, paused: true, readyState: 0, srcObject: null }, more || {});
    const tree = (...els) => ({ querySelectorAll: () => els });
    const { pageBits, askPages, pagesHidden, pagesShown } = pacerMod;
    check(pageBits(tree(el("p"), el("img"), el("video"))) === 0, "505: a page of text, pictures and an empty video player loses nothing");
    check(pageBits(tree(el("div"), el("canvas"))) === 1, "505: a canvas is said (2D and 3D alike)");
    check(pageBits(tree(el("div", { openOrClosedShadowRoot: tree(el("p", { openOrClosedShadowRoot: tree(el("canvas")) })) }))) === 1, "505: a canvas inside nested shadow trees is said");
    check(pageBits(tree(el("video", { readyState: 2 }))) === 2 && pageBits(tree(el("video", { paused: false }))) === 2 && pageBits(tree(el("video", { srcObject: {} }))) === 2,
      "505: a video that has a picture, plays or is live is said");
    const frame = (answer, more) => ({ currentWindowGlobal: Object.assign({ getActor: () => ({ sendQuery: () => typeof answer === "function" ? answer() : Promise.resolve(answer) }) }, more || {}) });
    const never = () => new Promise(() => {});
    const env5 = {};
    const svc = (...frames) => ({
      wm: { getEnumerator: () => [{ document: { querySelectorAll: () => frames.length ? [{ browsingContext: { getAllBrowsingContextsInSubtree: () => frames } }] : [] } }] },
      env: { set: (k, v) => { env5[k] = v; } },
    });
    const soon = (ms, fn) => setTimeout(fn, 5);
    const within = p => Promise.race([p, new Promise(r => setTimeout(() => r("hangs"), 400))]);
    check(await within(askPages(svc(frame(0), frame(0)), soon)) === 0, "505: every frame answers nothing: nothing to lose");
    check(await within(askPages(svc(frame(0), frame(1), frame(2)), soon)) === 3, "505: the frames' answers add up");
    check(await within(askPages(svc(frame(0), frame(() => Promise.reject(new Error("gone")))), soon)) === 8, "505: a frame that fails: not sure");
    check(await within(askPages(svc(frame(0), frame(never)), soon)) === 8, "505: a frame that never answers: not sure, and not waited for");
    check(await within(askPages(svc(), soon)) === 8, "505: no page found: not sure");
    check(await within(askPages(svc(frame(0, { getActor: () => { throw new Error("no actor"); } })), soon)) === 8, "505: a frame that can't be asked: not sure");
    check(await within(askPages(svc(frame(0, { hasActivePeerConnections: () => true })), soon)) === 4, "505: a call is said");
    const h5 = Date.now();
    await within(pagesHidden(svc(frame(1)), soon));
    const m5 = /^(\d+):1$/.exec(env5.MSBD_WEBAPP_PAGES || "");
    check(m5 && Number(m5[1]) >= h5, "505: the answer stands in the environment with its time");
    const lateAnswer = pagesHidden(svc(frame(0)), soon);
    pagesShown(svc());
    await within(lateAnswer);
    check(env5.MSBD_WEBAPP_PAGES === "", "505: shown again before the answer: none is left standing");
    // ---- 505: on the way back the page says when a paint of it reached the screen
    {
      const { WebAppsPagesParent, WebAppsPagesChild } = pacerMod;
      const told = [], sent = [], heard = {};
      const page = { currentWindowGlobal: { getActor: () => ({ sendAsyncMessage: n => told.push(n) }) }, getAllBrowsingContextsInSubtree: () => [] };
      const sv = { wm: { getEnumerator: () => [{ document: { querySelectorAll: () => [{ browsingContext: page }] } }] }, env: { set: (k, v) => { env5[k] = v; } } };
      const child = new WebAppsPagesChild(), parent = new WebAppsPagesParent();
      Object.defineProperty(child, "docShell", { value: { chromeEventHandler: { addEventListener: (n, f) => { heard[n] = f; }, removeEventListener: n => { delete heard[n]; } } } });
      child.sendAsyncMessage = n => sent.push(n);
      await within(pagesHidden(sv, soon));
      told.length = 0;
      env5.MSBD_WEBAPP_PAINTED = "";
      parent.receiveMessage({ name: "WebAppsPages:Painted" });
      check(!env5.MSBD_WEBAPP_PAINTED, "505: a paint while hidden says nothing");
      env5.MSBD_WEBAPP_PAINTED = "1798014663297";
      pagesShown(sv);
      check(env5.MSBD_WEBAPP_PAINTED === "" && told.join() === "WebAppsPages:Watch", "505: the way back: the last way back's paint is gone, the page is told to watch");
      child.receiveMessage({ name: "WebAppsPages:Watch" });
      const at = Date.now();
      heard.MozAfterPaint(); heard.MozAfterPaint();
      check(sent.length === 1 && sent[0] === "WebAppsPages:Painted", "505: a paint is said, two in a row once");
      parent.receiveMessage({ name: sent[0] });
      check(Number(env5.MSBD_WEBAPP_PAINTED) >= at, "505: the paint stands in the environment with its time");
      told.length = 0;
      let reads = 0;
      globalThis.Ci = { nsIMemoryReporterManager: {} };
      globalThis.Cc = { "@mozilla.org/memory-reporter-manager;1": { getService: () => ({ get resident() { reads++; return 1; } }) } };
      const hides = pagesHidden(sv, soon);
      check(reads === 0, "505: nothing is given back before the pages have answered");
      await within(hides);
      check(reads === 1 && told[1] === "WebAppsPages:GiveBack", "505: hidden: the web app gives its freed memory back and tells the page to do the same");
      child.receiveMessage({ name: told[1] });
      check(reads === 2, "505: the page's process gives its freed memory back");
      const again = pagesHidden(sv, soon);
      pagesShown(sv);
      await within(again);
      check(reads === 2, "505: shown again before the answer: nothing is given back while it is in use");
      delete globalThis.Cc;
      check(pacerMod.giveBackFreed() === -1, "505: an engine without its memory reporter: nothing happens");
      child.receiveMessage({ name: told[0] });
      check(told[0] === "WebAppsPages:Rest" && !heard.MozAfterPaint, "505: hidden again: nothing listens in the page any more");
    }
    // ---- 570: the badge calls in the page
    {
      const { badgeCount, WebAppsNotifyChild, WebAppsNotifyParent, notifyStart, notifyCheck, notifyListener } = pacerMod;
      const reads = [[undefined, -1], [0, 0], [-0, 0], [3, 3], ["12", 12], [2.9, 2], [-0.4, 0], [null, 0], [true, 1], [-1, null], [NaN, null], ["x", null], [Infinity, null], [2 ** 53, null], [2 ** 53 - 1, 2 ** 53 - 1], [{}, null],
        [Symbol("a"), null], [5n, null], [{ valueOf() { throw new Error("no"); } }, null]];
      const bad = reads.filter(([v, want]) => !Object.is(badgeCount(v), want)).map(([v]) => String(v));
      check(!bad.length, "570: setAppBadge's number is read as the standard says" + (bad.length ? ": " + bad.join() : ""));
      const said = [], made = {};
      class Navigator {}
      const win = { isSecureContext: true, Navigator, Promise, TypeError };
      globalThis.Cu = { exportFunction(f, to, o) { made[o.defineAs] = f; to[o.defineAs] = f; } };
      const child = new WebAppsNotifyChild();
      child.sendAsyncMessage = (n, d) => said.push(n + " " + d.count);
      Object.defineProperty(child, "contentWindow", { value: win, configurable: true });
      child.handleEvent({ type: "pageshow" });
      check(!made.setAppBadge, "570: only a new page gets the calls");
      child.handleEvent({ type: "DOMWindowCreated" });
      const nav = new Navigator();
      const r1 = await nav.setAppBadge(4), r2 = await nav.setAppBadge(), r3 = await nav.clearAppBadge();
      let refused = null; try { await nav.setAppBadge(-3); } catch (e) { refused = e; }
      check(r1 === undefined && r2 === undefined && r3 === undefined && said.join("; ") === "WebAppsNotify:Badge 4; WebAppsNotify:Badge -1; WebAppsNotify:Badge 0" && refused instanceof TypeError,
        "570: setAppBadge(4), setAppBadge(), clearAppBadge() are said; a number that is none is refused (" + said.join("; ") + ")");
      child.sendAsyncMessage = () => { throw new Error("gone"); };
      check(await nav.setAppBadge(1) === undefined, "570: a page that is going away: the call still ends");
      const own = { isSecureContext: true, Navigator: class { setAppBadge() {} }, Promise, TypeError }, plain = { isSecureContext: false, Navigator: class {}, Promise, TypeError };
      for (const w of [own, plain]) { Object.defineProperty(child, "contentWindow", { value: w, configurable: true }); delete made.setAppBadge; child.handleEvent({ type: "DOMWindowCreated" }); check(!made.setAppBadge, w === own ? "570: an engine with calls of its own keeps them" : "570: a page that is not secure gets none"); }
      // the parent's side: what the web app's process is told, and what it answers
      const sent = [], ears = {}, opened = [];
      const perm = (origin, capability) => { const p = { type: "desktop-notification", capability, principal: { origin, URI: { spec: origin + "/", host: new URL(origin).hostname, hostPort: new URL(origin).host } }, QueryInterface: () => p }; return p; };
      const changed = (p, what) => { if (ears["perm-changed"]) ears["perm-changed"].observe(p, "perm-changed", what); };
      let perms = [], answers = {};
      const Sv = { perms: { EXPIRE_NEVER: 0, getAllByTypes: t => (t.join() === "desktop-notification" ? perms.slice() : []), removePermission(p) { perms = perms.filter(x => x.principal.origin !== p.principal.origin); changed(p, "deleted"); },
          addFromPrincipal(principal, type, capability, expire) { if (expire !== 0) throw new Error("expires"); const p = { type, capability, principal, QueryInterface: () => p }; perms = perms.filter(x => x.principal.origin !== principal.origin).concat([p]); changed(p, "changed"); } },
        obs: { addObserver(o, t) { ears[t] = o; } }, wm: { getEnumerator: () => [{ name: "" }, { name: "7", browser: { browsingContext: {} } }] } };
      const bus = { registerListener(l, names) { ears.names = names; ears.l = l; }, sendRequest(t, d) { sent.push(t + " " + JSON.stringify(d)); },
        async sendRequestForResult(t, d) { sent.push(t); const a = answers[t]; if (a === undefined) throw new Error("no answer"); return typeof a === "function" ? a(d) : a; } };
      const state = () => perms.map(p => p.principal.URI.host + ":" + p.capability).sort().join();
      const settle = () => new Promise(r => setTimeout(r, 10));
      perms = [perm("https://a.test", 1), perm("https://b.test", 2), perm("https://out.test", 1), perm("https://c.test", 1)];
      answers = { "MSBDWebApp:Site": d => (d.url.includes("out") ? 2 : d.url.includes("c.test") ? 0 : 1) };
      const parentEarly = new WebAppsNotifyParent();
      parentEarly.receiveMessage({ name: "WebAppsNotify:Badge", data: { count: 1 } });
      check(sent.length === 0, "570: nothing is said before the switch's part has started");
      notifyStart(Sv, bus);
      await settle();
      check(state() === "a.test:1,b.test:1,out.test:2", "570: each website's kept answer follows the web app's one answer (" + state() + ")");
      check(ears.names.join() === "MSBDWebApp:Tap,GeckoView:ServiceWorkerOpenWindow,GeckoView:ClearData,GeckoView:ClearBaseDomainData" && sent.includes("MSBDWebApp:Ready {}"), "570: it listens, and says so");
      // the app layer writes an old answer back at a page's start: the web app's one answer stands, and is not asked for without end
      const back = async (p, what) => { perms = perms.filter(x => x.principal.origin !== p.principal.origin).concat([p]); sent.length = 0; ears["perm-changed"].observe(p, "perm-changed", what); await settle(); return sent.filter(x => x === "MSBDWebApp:Site").length; };
      globalThis.Ci = { nsIPermission: "p" };
      const told = [await back(perm("https://out.test", 1), "added"), await back(perm("https://c.test", 1), "added"), await back(perm("https://a.test", 1), "changed")];
      check(state() === "a.test:1,b.test:1,out.test:2" && told.join() === "2,1,1", "570: an old answer written back is put right, once (" + state() + " " + told.join() + ")");
      sent.length = 0;
      const place = { type: "geolocation", capability: 1, QueryInterface: () => place };
      ears["perm-changed"].observe(place, "perm-changed", "added");
      ears["perm-changed"].observe(null, "perm-changed", "cleared");
      await settle();
      check(!sent.length, "570: another permission is not its matter");
      answers = {};
      const before = state();
      ears["application-foreground"].observe();
      await settle();
      check(state() === before, "570: no answer from the web app's process changes nothing");
      answers = { "MSBDWebApp:Site": 2 };
      ears["application-foreground"].observe();
      await settle();
      check(state() === "a.test:2,b.test:2,out.test:2", "570: in front again: switched off in Settings meanwhile, the pages read it");
      sent.length = 0;
      const parent = new WebAppsNotifyParent();
      Object.defineProperty(parent, "manager", { value: { documentPrincipal: { URI: { spec: "https://a.test/chat" } } }, configurable: true });
      for (const c of [5, -1, 0, -2, 1.5, "4", null]) parent.receiveMessage({ name: "WebAppsNotify:Badge", data: { count: c, url: "https://bank.test/" } });
      check(sent.join("; ") === [5, -1, 0].map(c => `MSBDWebApp:Badge {"count":${c},"url":"https://a.test/chat"}`).join("; "), "570: the number with the page's real address; anything else is dropped");
      Object.defineProperty(parent, "manager", { value: null, configurable: true });
      parent.receiveMessage({ name: "WebAppsNotify:Badge", data: { count: 5 } });
      check(sent.length === 3, "570: a page without an address says nothing");
      // a tap on a notification from an earlier start
      const clicks = [];
      let kept = {};
      globalThis.Ci = { nsINotificationStorage: "s", nsINotificationHandler: "h" };
      globalThis.Cc = { "@mozilla.org/notificationStorage;1": { getService: () => ({ async getById(o, id) { return kept[o + " " + id]; } }) },
        "@mozilla.org/notification-handler;1": { getService: () => ({ async respondOnClick(p, id, action, closed) { clicks.push([p.origin, id, action, closed].join("|")); } }) } };
      perms = [perm("https://a.test:8443", 1), perm("https://b.test", 2)];
      kept = { "https://a.test:8443 77": {}, "https://b.test 78": {} };
      for (const [id, site] of [["77", "a.test:8443"], ["77", "a.test"], ["79", "a.test"], ["78", "b.test"], ["77", "x.test"]]) ears.l.onEvent("MSBDWebApp:Tap", { id, site });
      await settle();
      check(clicks.join("; ") === "https://a.test:8443|77||true; https://a.test:8443|77||true", "570: a tap goes to the website's service worker, only for a notification it still has and a website that may notify (" + clicks.join("; ") + ")");
      // clients.openWindow
      const open = async (inside, url) => { answers = { "MSBDWebApp:Inside": inside }; let got = "none"; ears.l.onEvent("GeckoView:ServiceWorkerOpenWindow", { url }, { onSuccess: v => { got = v; } }); await settle(); return JSON.stringify(got); };
      check(await open(true, "https://a.test/chat/4") === '{"isOpen":true,"sessionId":"7"}' && await open(false, "https://x.test/") === "null", "570: a service worker's window is the web app's own, and only for its own addresses");
      answers = {};
      check(await open(undefined, "https://a.test/") === "null", "570: no answer: no window, and the call ends");
      // Clear Website Data
      sent.length = 0;
      ears.l.onEvent("GeckoView:ClearData", { flags: 2 | 4 });
      check(perms.length === 2 && !sent.length, "570: only the cache cleared: the answer stays");
      const both = perms.slice(); ears.l.onEvent("GeckoView:ClearData", { flags: 64 });
      check(perms.length === 0 && sent.join() === "MSBDWebApp:Cleared {}", "570b: the websites' permissions cleared alone: the same as website data cleared"); perms = both; sent.length = 0;
      ears.l.onEvent("GeckoView:ClearBaseDomainData", { baseDomain: "a.test", flags: 1 | 16 });
      check(perms.length === 0 && sent.join() === "MSBDWebApp:Cleared {}", "570: website data cleared: the kept answers go, the web app's process is told");
      delete globalThis.Cc; delete globalThis.Cu;
      void notifyCheck; void notifyListener;
    }
  }

  if (!quiet) console.log(fails ? "FAIL  " + fails + " check(s)" : "PASS  all");
  process.exit(fails ? 1 : 0);
})();
