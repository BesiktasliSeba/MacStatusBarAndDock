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
  const added = [], removed = [], observers = {}, files = {}, opened = [];
  const jar = opts.jar || [];   // existing cookies: {host, path, name, value, oa}
  const profDir = fs.mkdtempSync(path.join(os.tmpdir(), "wacookies-"));
  const Ci = {
    nsIHttpChannel: "nsIHttpChannel", nsIFile: "nsIFile", nsIFileOutputStream: "nsIFileOutputStream", nsISafeOutputStream: "nsISafeOutputStream",
    nsITimer: { TYPE_ONE_SHOT: 0 }, nsIContentPolicy: { TYPE_DOCUMENT, TYPE_IMAGE },
    nsICookie: { SAMESITE_NONE: 0, SAMESITE_LAX: 1, SAMESITE_STRICT: 2, SCHEME_HTTPS: 2 }, nsICookieValidation: { eOK: 0 },
  };
  const Services = {
    obs: { addObserver(o, topic) { observers[topic] = o; } },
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
    dirsvc: { get() { let p = profDir; return { append(n) { p = path.join(p, n); }, get path() { return p; }, exists() { return fs.existsSync(p); },
      get lastModifiedTime() { return fs.statSync(p).mtimeMs; } }; } },
    appShell: { createWindowlessBrowser() { opened.push("windowless"); throw new Error("no windowless browser in this test"); } },
  };
  const classes = {
    "@mozilla.org/network/safe-file-output-stream;1": { createInstance() { let f, buf = ""; return {
      init(file) { f = file; }, write(t) { buf += t; }, QueryInterface() { return this; }, finish() { fs.writeFileSync(f.path, buf); files[f.path] = buf; } }; } },
    "@mozilla.org/timer;1": { createInstance() { return { initWithCallback(cb) { setImmediate(() => cb.notify()); } }; } },
    "@mozilla.org/binaryoutputstream;1": { createInstance() { let o; return { setOutputStream(x) { o = x; }, writeByteArray(a) { o.write(Buffer.from(a).toString("latin1")); } }; } },
  };
  const ctx = opts.sandboxed ? { ChromeUtils: {} } : { Services, Components: { interfaces: Ci, classes, utils: { importGlobalProperties() {} } }, URL, TextDecoder };
  ctx.globalThis = ctx;
  vm.createContext(ctx);
  let threw = null;
  try { vm.runInContext(src.split("\n").slice(1).join("\n"), ctx, { filename: "msbd-webapps.cfg" }); } catch (e) { threw = e; }
  return { added, removed, jar, observers, profDir, threw, Ci, Services, siteIcon: ctx.__msbdSiteIcon, ctx, opened,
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
  if (!quiet) console.log(fails ? "FAIL  " + fails + " check(s)" : "PASS  all");
  process.exit(fails ? 1 : 0);
})();
