#!/usr/bin/env python3
# stage-webapps.py -- Web Apps WA3: the package's web app share (/var/jb/usr/lib/MacStatusBarAndDock/WebApps), made from webapps/applayer/ at
# package time (Makefile internal-stage when MSBD_WEBAPPS_SHIPPED is 1; tools/test-webapptool.sh into a scratch root). Python 3 standard library
# only (every build slot has it). Refuses an app layer zip that is not the one applayer.lock pins, one built against another engine or from
# another commit, and a zip whose own MANIFEST.sha256 does not match its files.
#   stage-webapps.py <webapps/applayer> <out folder>   writes <out>/Template.app (Reynard.app of the zip without Frameworks and its own icons,
#       its Assets.car without the pictures a web app never shows: webapps/applayer/slim-assets.py + unused-assets.txt, 429),
#       GeckoView + GeckoView-Info.plist (the app layer's, put into each engine copy), 0-webapps.js (the engine defaults), engine-<tag>.sha256 /
#       .codeid, ents-app / ents-helper / ents-tsjit.plist, Template.stamp (what makes a web app's bundle: a new stamp = rebuilt on upgrade),
#       and from webapps/cookies (291b, ADD 3): 1-webapps-autoconfig.js (engine defaults naming the start-up file) + msbd-webapps.cfg (the
#       start-up script with the bundled reject-only cookie rules put in), both put into each engine copy by msbdwebapp.
#   stage-webapps.py --filter-cookie-rules <cookie-banner-rules-list.json> <out.json>   the opt-out cookie rules of Mozilla's list, as
#       webapps/cookies/optout-rules.json keeps them (id, domains, cookies.optOut; no opt-in cookies, no click rules)
import hashlib, importlib.util, io, json, os, stat, struct, sys, zipfile

def die(msg):
    sys.stderr.write("stage-webapps: %s\n" % msg)
    sys.exit(1)

def lock_of(path):
    d = {}
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            k, v = line.split("=", 1)
            d[k.strip()] = v.strip()
    return d

COOKIE_KEYS = ("host", "name", "path", "sameSite", "unsetValue", "value")

def filter_cookie_rules(list_path, out_path):
    d = json.load(open(list_path, encoding="utf-8"))
    out = []
    for r in (d["data"] if isinstance(d, dict) else d):
        oo = (r.get("cookies") or {}).get("optOut")
        if not oo or not r.get("domains"):
            continue
        out.append({"id": r["id"], "domains": sorted(r["domains"]), "optOut": [{k: c[k] for k in COOKIE_KEYS if k in c} for c in oo]})
    out.sort(key=lambda r: r["id"])
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(json.dumps(out, indent=0, separators=(",", ":"), ensure_ascii=True, sort_keys=True) + "\n")
    print("stage-webapps: %d opt-out cookie rules" % len(out))

def host_in(host, domains):
    h = host.lower().lstrip(".")
    return bool(h) and any(h == d.lower() or h.endswith("." + d.lower()) for d in domains)

def cookie_rules(path):
    # The bundled rules, checked: each an id, its domains (plain host names) and opt-out cookies (name and value strings; path / host /
    # sameSite / unsetValue as Gecko's rule file has them). Nothing else gets into the engine's start-up script.
    rules = json.load(open(path, encoding="utf-8"))
    if not isinstance(rules, list) or not rules:
        die("%s holds no rules" % path)
    for r in rules:
        if not isinstance(r, dict) or set(r) != {"id", "domains", "optOut"}:
            die("%s: a rule that is not id / domains / optOut" % path)
        if not r["domains"] or not all(isinstance(x, str) and x and all(ch.isalnum() or ch in ".-" for ch in x) for x in r["domains"]):
            die("%s: rule %s has a domain that is not a host name" % (path, r["id"]))
        for c in r["optOut"]:
            if not isinstance(c, dict) or not set(c) <= set(COOKIE_KEYS) or not isinstance(c.get("name"), str) or not isinstance(c.get("value"), str):
                die("%s: rule %s has a cookie that is not name / value" % (path, r["id"]))
            # (314, review 311 S7a: what Gecko's injector would act on -- a cookie's host is its rule's domain or below it, never another site's;
            # path / host / unsetValue are strings: a rules update can't set a cookie on another site)
            for k in ("host", "path", "unsetValue"):
                if k in c and not isinstance(c[k], str):
                    die("%s: rule %s has a cookie %s that is not a string" % (path, r["id"], k))
            if "host" in c and not host_in(c["host"], r["domains"]):
                die("%s: rule %s sets a cookie on %s, not one of its domains" % (path, r["id"], c["host"]))
            if "sameSite" in c and c["sameSite"] not in (0, 1, 2):
                die("%s: rule %s has a sameSite that is not 0 / 1 / 2" % (path, r["id"]))
    return rules

# Phase 0 engine defaults added on top of the app layer's 0-webapps.js (no quality or feature loss):
#   - extensions.webextensions.remote = false + early_background_wakeup_on_request = false: keeps AddonManager in the
#     parent process so an empty add-on helper process (~27 MB) is never spawned;
#   - browser.safebrowsing.prefixset_max_array_size = 65536: Safe Browsing stays ON and uses 16-bit delta prefix compression
#     for large lookup tables instead of 512K-entry 32-bit arrays;
#   - app.update.timerFirstInterval = 120000 + timerMinimumDelay = 300 + paced intermediate-cert preload batches (500 / 2):
#     keeps all RemoteSettings, CRLite, intermediate TLS certs and ETP protections active while avoiding a 30 s cold-start storm;
#   - dom.serviceWorkers.idle_timeout / idle_extended_timeout = 10000: winds down idle ServiceWorker threads after 10 s;
#   - apz.x_stationary/skate_size_multiplier = "1.0", apz.displayport_expiry_ms = 3000, apz.enlarge_displayport_when_clipped = false,
#     apz.wr.activate_all_scroll_frames* = false: trims unseen horizontal and un-scrolled overflow sub-frame IOSurface margins while
#     keeping full Retina @2x resolution and native 120 Hz scrolling;
#   - layers.gpu-process.stable.frame-threshold = 1 (Gecko: 10): a hidden web app's graphics helper is ended on purpose (505). Gecko counts an
#     end against it unless the helper is 30 s old AND has drawn that many pictures; a short look at a still page draws fewer, and after seven
#     such ends in a row Gecko draws the web app without the graphics chip for the rest of its run. The 30 s stay (ours: 60 s);
#   - (516, a long AI chat) javascript.options.mem.nursery.max_kb = 16384: the script engine's area for new objects grew to its 64 MB while an
#     answer streams on slower chips (on fast ones it stays under 10 MB); 16 MB is as quick there and leaves 50 MB more;
#   - (516) javascript.options.compact_on_user_inactive_delay = 8000 (Gecko: 300000): the engine's own thorough clean-up of script memory
#     once nobody touches the web app. It works in small pieces between pictures and stops at the first touch.
PHASE0_PREFS = """
// Phase 0 lean runtime defaults (Safe Browsing kept on; full native refresh rate kept)
pref("extensions.webextensions.remote", false);
pref("extensions.webextensions.early_background_wakeup_on_request", false);
pref("browser.safebrowsing.prefixset_max_array_size", 65536);
pref("app.update.timerFirstInterval", 120000);
pref("app.update.timerMinimumDelay", 300);
pref("security.remote_settings.intermediates.downloads_per_poll", 500);
pref("security.remote_settings.intermediates.parallel_downloads", 2);
pref("dom.serviceWorkers.idle_timeout", 10000);
pref("dom.serviceWorkers.idle_extended_timeout", 10000);
pref("apz.x_stationary_size_multiplier", "1.0");
pref("apz.x_skate_size_multiplier", "1.0");
pref("apz.displayport_expiry_ms", 3000);
pref("apz.enlarge_displayport_when_clipped", false);
pref("apz.wr.activate_all_scroll_frames", false);
pref("apz.wr.activate_all_scroll_frames_when_fission", false);
pref("layers.gpu-process.stable.frame-threshold", 1);
pref("javascript.options.mem.nursery.max_kb", 16384);
pref("javascript.options.compact_on_user_inactive_delay", 8000);
""".lstrip("\n")

def slim_catalog(src, commit, data):
    """The template's Assets.car without what a web app never shows (429). The list holds for the fork commit it was checked at, only."""
    sys.dont_write_bytecode = True   # (nothing new in the tree: the build slots compare it file by file)
    spec = importlib.util.spec_from_file_location("slim_assets", os.path.join(src, "slim-assets.py"))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    try:
        checked, names = m.list_of(os.path.join(src, "unused-assets.txt"))
        if checked != commit:
            die("unused-assets.txt was checked at %s, the app layer is %s: check it again (its first lines say how)" % (checked[:12], commit[:12]))
        return m.slim(data, names)
    except (m.Bad, m.struct.error, IndexError, KeyError) as e:
        die("Assets.car: %s" % (e or type(e).__name__))

def one_code_directory(raw):
    """A program signed with SHA-1 and SHA-256: its SHA-256 directory alone (1.9.5.3; 39 KB of the package that nothing packs smaller). iPadOS 15 and later
    go by that one, which stays as it is, byte for byte; the room of the other is left empty. The iPad's ldid signs each web app's own copy again anyway.
    Any other form: as it was."""
    if raw[:4] != b"\xcf\xfa\xed\xfe":
        return raw
    q, at, size = 32, 0, 0
    for _ in range(struct.unpack_from("<I", raw, 16)[0]):
        cmd, n = struct.unpack_from("<II", raw, q)
        if cmd == 0x1D:
            at, size = struct.unpack_from("<II", raw, q + 8)
        q += n
    sig = raw[at:at + size]
    if len(sig) < 12 or struct.unpack_from(">I", sig)[0] != 0xFADE0CC0:
        return raw
    blobs = []
    for i in range(struct.unpack_from(">I", sig, 8)[0]):
        slot, o = struct.unpack_from(">II", sig, 12 + 8 * i)
        blobs.append((slot, sig[o:o + struct.unpack_from(">I", sig, o + 4)[0]]))
    kinds = {slot: b[37] for slot, b in blobs if struct.unpack_from(">I", b)[0] == 0xFADE0C02}   # (the directory's hash kind: 1 SHA-1, 2 SHA-256)
    if kinds != {0: 1, 0x1000: 2}:
        return raw
    keep = sorted((0 if slot == 0x1000 else slot, b) for slot, b in blobs if slot != 0)
    head, body, o = b"", b"", 12 + 8 * len(keep)
    for slot, b in keep:
        head += struct.pack(">II", slot, o + len(body))
        body += b
    new = struct.pack(">III", 0xFADE0CC0, o + len(body), len(keep)) + head + body
    return raw[:at] + new + b"\0" * (size - len(new)) + raw[at + size:]

def stage_cookies(cookies_dir, out):
    tpl = open(os.path.join(cookies_dir, "msbd-webapps.cfg.js"), encoding="utf-8").read()
    if tpl.count("/*MSBD_RULES*/[]") != 1:
        die("msbd-webapps.cfg.js must hold /*MSBD_RULES*/[] once")
    rules = cookie_rules(os.path.join(cookies_dir, "optout-rules.json"))
    cfg = tpl.replace("/*MSBD_RULES*/[]", json.dumps(rules, separators=(",", ":"), ensure_ascii=True, sort_keys=True))
    with open(os.path.join(out, "msbd-webapps.cfg"), "w", encoding="utf-8") as f:
        f.write(cfg)
    for b in ("1-webapps-autoconfig.js", "WebAppsPacer.sys.mjs"):
        with open(os.path.join(out, b), "wb") as f:
            f.write(open(os.path.join(cookies_dir, b), "rb").read())
    for b in ("msbd-webapps.cfg", "1-webapps-autoconfig.js", "WebAppsPacer.sys.mjs"):
        os.chmod(os.path.join(out, b), 0o644)
    return len(rules)

def main():
    if len(sys.argv) == 4 and sys.argv[1] == "--filter-cookie-rules":
        filter_cookie_rules(sys.argv[2], sys.argv[3])
        return
    if len(sys.argv) != 3:
        die("usage: stage-webapps.py <webapps/applayer> <out folder>")
    src, out = sys.argv[1], sys.argv[2]
    lock = lock_of(os.path.join(src, "applayer.lock"))
    for k in ("APPLAYER_ZIP", "APPLAYER_SHA256", "APPLAYER_COMMIT", "ENGINE_TAG", "ENGINE_SHA256", "BUNDLE_FORMAT"):
        if not lock.get(k):
            die("applayer.lock lacks %s" % k)
    zpath = os.path.join(src, lock["APPLAYER_ZIP"])
    data = open(zpath, "rb").read()
    if hashlib.sha256(data).hexdigest() != lock["APPLAYER_SHA256"]:
        die("%s is not the app layer applayer.lock pins" % lock["APPLAYER_ZIP"])
    z = zipfile.ZipFile(io.BytesIO(data))
    built = z.read("BUILT_COMMIT").decode().strip()
    if built != lock["APPLAYER_COMMIT"]:
        die("the app layer was built from %s, applayer.lock says %s" % (built, lock["APPLAYER_COMMIT"]))
    elock = lock_of_text(z.read("engine.lock").decode())
    if elock.get("ENGINE_TAG") != lock["ENGINE_TAG"] or elock.get("ENGINE_SHA256") != lock["ENGINE_SHA256"]:
        die("the app layer was built against another engine (%s)" % elock.get("ENGINE_TAG"))
    # the zip's own manifest: every file it names is there with that sha256
    names = set(z.namelist())
    for line in z.read("MANIFEST.sha256").decode().splitlines():
        if not line.strip():
            continue
        h, p = line[:64], line[64:].strip().lstrip("*")
        p = p[2:] if p.startswith("./") else p
        if p not in names or hashlib.sha256(z.read(p)).hexdigest() != h:
            die("the app layer's %s is not its manifest's" % p)
    tag = lock["ENGINE_TAG"]
    for f in ("engine-%s.sha256" % tag, "engine-%s.codeid" % tag, "ents-app.plist", "ents-helper.plist", "ents-tsjit.plist"):
        if not os.path.isfile(os.path.join(src, f)):
            die("webapps/applayer/%s is missing" % f)
    if os.path.exists(out):
        die("%s is already there" % out)
    os.makedirs(out)
    tpl = os.path.join(out, "Template.app")
    pre = "Reynard.app/"
    n = 0
    slimmed = None
    for zi in z.infolist():
        name = zi.filename
        if not name.startswith(pre):
            continue
        rel = name[len(pre):]
        if not rel or rel.startswith("Frameworks/") or rel == "Frameworks/" or (("/" not in rel) and rel.startswith("AppIcon")):
            continue
        parts = rel.rstrip("/").split("/")
        if any(p in ("", ".", "..") for p in parts) or rel.startswith("/"):
            die("the app layer names %s" % name)
        mode = (zi.external_attr >> 16) & 0o177777
        if stat.S_ISLNK(mode):
            die("the app layer has a link (%s)" % name)
        dest = os.path.join(tpl, *parts)
        if name.endswith("/"):
            os.makedirs(dest, exist_ok=True)
            continue
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        raw = z.read(zi)
        if rel == "Assets.car":
            slimmed = slim_catalog(src, lock["APPLAYER_COMMIT"], raw)
            raw = slimmed[0]
        elif mode & 0o111:
            raw = one_code_directory(raw)
        with open(dest, "wb") as f:
            f.write(raw)
        os.chmod(dest, 0o755 if mode & 0o111 else 0o644)
        n += 1
    for exe in ("Reynard", "PlugIns/Reynard Helper.appex/Reynard Helper", "ts_ptrace_jit", "Info.plist", "PlugIns/Reynard Helper.appex/Info.plist"):
        if not os.path.isfile(os.path.join(tpl, exe)):
            die("the app layer lacks Reynard.app/%s" % exe)
    if not slimmed:
        die("the app layer lacks Reynard.app/Assets.car")
    if os.path.exists(os.path.join(tpl, "PlugIns", "OpenIn.appex")):
        die("the app layer has OpenIn.appex (a web app has no share extension)")
    for a, b in (("Reynard.app/Frameworks/GeckoView.framework/GeckoView", "GeckoView"),
                 ("Reynard.app/Frameworks/GeckoView.framework/Info.plist", "GeckoView-Info.plist"),
                 ("engine-defaults/0-webapps.js", "0-webapps.js")):
        raw = z.read(a)
        if b == "0-webapps.js":
            txt = raw.decode("utf-8")
            if not txt.endswith("\n"):
                txt += "\n"
            raw = (txt + PHASE0_PREFS).encode("utf-8")
        with open(os.path.join(out, b), "wb") as f:
            f.write(raw)
        os.chmod(os.path.join(out, b), 0o755 if b == "GeckoView" else 0o644)
    # (the stamp does not count the slimming: a web app made before it keeps its larger catalog, which shows the same, until the next app layer)
    stamp = hashlib.sha256()
    stamp.update(("format %s\napplayer %s\n" % (lock["BUNDLE_FORMAT"], lock["APPLAYER_SHA256"])).encode())
    for f in ("engine-%s.sha256" % tag, "engine-%s.codeid" % tag, "ents-app.plist", "ents-helper.plist", "ents-tsjit.plist"):
        b = open(os.path.join(src, f), "rb").read()
        stamp.update(b)
        with open(os.path.join(out, f), "wb") as g:
            g.write(b)
        os.chmod(os.path.join(out, f), 0o644)
    with open(os.path.join(out, "Template.stamp"), "w") as f:
        f.write(stamp.hexdigest()[:16] + "\n")
    nrules = stage_cookies(os.path.join(os.path.dirname(os.path.abspath(src)), "cookies"), out)
    print("stage-webapps: Assets.car %d bytes, %d names left out, %d symbols stored plain, %d pictures and sheets at 3x left out" % (len(slimmed[0]), slimmed[1], slimmed[3], slimmed[4]))
    print("stage-webapps: Template.app (%d files), engine %s lists, stamp %s, %d cookie rules" % (n, tag, stamp.hexdigest()[:16], nrules))

def lock_of_text(text):
    d = {}
    for line in text.splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            k, v = line.split("=", 1)
            d[k.strip()] = v.strip()
    return d

main()
