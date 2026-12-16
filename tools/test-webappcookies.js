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
  const added = [], removed = [], observers = {}, files = {};
  const jar = opts.jar || [];   // existing cookies: {host, path, name, value, oa}
  const profDir = fs.mkdtempSync(path.join(os.tmpdir(), "wacookies-"));
  const Ci = {
    nsIHttpChannel: "nsIHttpChannel", nsIFile: "nsIFile", nsIFileOutputStream: "nsIFileOutputStream", nsISafeOutputStream: "nsISafeOutputStream",
    nsITimer: { TYPE_ONE_SHOT: 0 }, nsIContentPolicy: { TYPE_DOCUMENT, TYPE_IMAGE },
    nsICookie: { SAMESITE_NONE: 0, SAMESITE_LAX: 1, SAMESITE_STRICT: 2, SCHEME_HTTPS: 2 }, nsICookieValidation: { eOK: 0 },
  };
  const Services = {
    obs: { addObserver(o, topic) { observers[topic] = o; } },
    eTLD: { getBaseDomain(uri) { const h = uri.host.split("."); if (h.length < 2) throw new Error("no base"); const two = h.slice(-2).join("."); return ["co.uk", "com.au"].includes(two) ? h.slice(-3).join(".") : two; } },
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
    dirsvc: { get() { let p = profDir; return { append(n) { p = path.join(p, n); }, get path() { return p; } }; } },
  };
  const classes = {
    "@mozilla.org/network/safe-file-output-stream;1": { createInstance() { let f, buf = ""; return {
      init(file) { f = file; }, write(t) { buf += t; }, QueryInterface() { return this; }, finish() { fs.writeFileSync(f.path, buf); files[f.path] = buf; } }; } },
    "@mozilla.org/timer;1": { createInstance() { return { initWithCallback(cb) { setImmediate(() => cb.notify()); } }; } },
  };
  const ctx = opts.sandboxed ? { ChromeUtils: {} } : { Services, Components: { interfaces: Ci, classes, utils: { importGlobalProperties() {} } }, URL, TextDecoder };
  ctx.globalThis = ctx;
  vm.createContext(ctx);
  let threw = null;
  try { vm.runInContext(src.split("\n").slice(1).join("\n"), ctx, { filename: "msbd-webapps.cfg" }); } catch (e) { threw = e; }
  return { added, removed, jar, observers, profDir, threw, Ci, Services, siteIcon: ctx.__msbdSiteIcon,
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
  if (!quiet) console.log(fails ? "FAIL  " + fails + " check(s)" : "PASS  all");
  process.exit(fails ? 1 : 0);
})();
