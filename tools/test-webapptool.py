#!/usr/bin/env python3
# test-webapptool.py -- the flows of tools/test-webapptool.sh against the Mac test build of msbdwebapp (webapps/helper/main.m, MSBDWA_MACTEST):
# every path under a scratch root, the package's real web app share (tools/stage-webapps.py from webapps/applayer), stand-in ldid and uicache
# that log what they are asked, a stand-in engine (made by the .sh: 2 Mach-O, a seal, a pref file, a 3 MB file) served by
# test-webapptool-http.py with Range. Review 270 R1 (engine delivery) and R10 (delete), WA3's tool.
#   test-webapptool.py <msbdwebapp> <test-webengine> <work dir> <webapps/applayer> <stage-webapps.py>
import json, hashlib, os, plistlib, shutil, signal, struct, subprocess, sys, time, uuid, zipfile, zlib

BIN, TWENG, W, APPLAYER, STAGE = sys.argv[1:6]
# the pinned Reynard tag, as the root tool has it (common/WebEngine.h); PREV: the tag 1.9.0.1 to 1.9.4 pinned (an iPad updated from them has that engine)
import re
TAG = re.search(r'#define kMSBDWebEngineTag\s+"([^"]+)"', open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(APPLAYER))), "common", "WebEngine.h")).read()).group(1)
PREV = "0.25.1"
HELD = sys.argv[6] if len(sys.argv) > 6 else None   # (a build with MSBD_WEBAPPS_SHIPPED 0: section 10)
T = os.path.join(W, "root")
def r(p): return T + p
LIB = r("/var/jb/var/lib/macstatusbaranddock")
SHARE = r("/var/jb/usr/lib/MacStatusBarAndDock/WebApps")
APPS = r("/var/jb/Applications")
ENG = LIB + "/engine"
OWN, OVL = ENG + "/" + TAG, ENG + "/" + TAG + "-reynard"
REC = LIB + "/webapps.plist"
TESTF = LIB + "/engine-test.plist"
ANSWER = r("/var/jb/var/lib/sshtoggled-engines/webapp-answer-0123456789abcdef0123456789abcdef")   # (314 S5: one answer file per request)
PART = ENG + "/.partial/" + TAG + ".tipa"
STATE = ENG + "/state.plist"
ICONCACHE = r("/var/mobile/Library/Caches/com.besiktasliseba.macsettings.landscapeicons.plist")
fails = 0
passes = 0

# (a made-to-fail copy is caught at the first check that fails, so its run ends there: MSBDWA_FIRST_FAIL=1; what the flows started ends with them)
FIRST_FAIL = os.environ.get("MSBDWA_FIRST_FAIL") == "1"
if FIRST_FAIL:
    import atexit
    started = []
    class CountedPopen(subprocess.Popen):
        def __init__(self, *a, **k):
            super().__init__(*a, **k)
            started.append(self)
    subprocess.Popen = CountedPopen
    atexit.register(lambda: [p.kill() for p in started if p.poll() is None])

def check(cond, what):
    global fails, passes
    if cond:
        passes += 1
    else:
        fails += 1
        print("FAIL  " + what)
        if FIRST_FAIL:
            sys.exit(1)

EXTRA = {}   # (more of the tool's environment, for the runs that log its flushes)
def run(*args):
    env = dict(os.environ, MSBDWA_TEST_ROOT=T, **EXTRA)
    p = subprocess.run([BIN] + list(args), env=env, capture_output=True, text=True, timeout=300)
    return p.returncode, (p.stdout or "").strip().splitlines()[-1] if (p.stdout or "").strip() else ""

def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()

def plist(path):
    with open(path, "rb") as f:
        return plistlib.load(f)

def http_lines():
    try:
        return open(os.path.join(W, "http.log")).read().splitlines()
    except FileNotFoundError:
        return []

def log_of(name):
    try:
        return open(os.path.join(W, name)).read().splitlines()
    except FileNotFoundError:
        return []

# 563: the files the tool flushed (test-webapptool-fsync.c), each as (path, file number, change time, size); `fail`: the flush of a path with this
# end fails. `kept`: these files are on the disk as they are now: flushed after their last change.
FSYNC = os.path.join(W, "fsync.log")
def run_flushes(*args, fail=""):
    open(FSYNC, "w").close()
    EXTRA.update(DYLD_INSERT_LIBRARIES=os.environ["MSBDWA_FSYNC_LIB"], MSBDWA_FSYNC_LOG=FSYNC, MSBDWA_FSYNC_FAIL=fail)
    try:
        return run(*args)
    finally:
        EXTRA.clear()
def flushes():
    return [tuple([p] + [int(x) for x in rest]) for p, *rest in (l.split("\t") for l in log_of("fsync.log"))]
def not_kept(paths):
    done = {f[1:] for f in flushes()}
    out = []
    for p in paths:
        st = os.stat(p) if os.path.exists(p) else None
        if not st or (st.st_ino, st.st_mtime_ns, st.st_size) not in done:
            out.append(os.path.basename(p))
    return out
def programs(a):
    exe = "WebApp-" + a[len("local.webapp."):]
    b = os.path.join(APPS, a + ".app")
    return [os.path.join(b, exe), os.path.join(b, "PlugIns", "Reynard Helper.appex", exe + " Helper"), os.path.join(b, "ts_ptrace_jit")]

def record():
    return plist(REC) if os.path.exists(REC) else None

def ids():
    rec = record()
    return [e["id"] for e in rec["apps"]] if rec else []

def write_test(**kw):
    os.makedirs(LIB, exist_ok=True)
    d = dict(PIN)
    d.update(kw)
    d = {k: v for k, v in d.items() if v is not None}
    with open(TESTF, "wb") as f:
        plistlib.dump(d, f)

def tree_state(root):
    out = {}
    for d, dirs, files in os.walk(root):
        for n in sorted(dirs + files):
            p = os.path.join(d, n)
            st = os.lstat(p)
            h = sha(p) if os.path.isfile(p) and not os.path.islink(p) else os.readlink(p) if os.path.islink(p) else "dir"
            out[os.path.relpath(p, root)] = (h, st.st_mtime_ns, st.st_ino, st.st_mode)
    return out

def png_size(path):
    b = open(path, "rb").read(32)
    return struct.unpack(">II", b[16:24]) if b[:8] == b"\x89PNG\r\n\x1a\n" else None

# ---- set up: the share, stand-in tools, the stand-in engine, its pins ---------------------------------------------------------------------
subprocess.run(["python3", "-I", STAGE, APPLAYER, SHARE], check=True, capture_output=True)
STAMP = open(SHARE + "/Template.stamp").read().strip()
os.makedirs(r("/var/jb/usr/bin"))
with open(r("/var/jb/usr/bin/uicache"), "w") as f:
    f.write("""#!/bin/bash
echo "$*" >> '%(W)s/uicache.log'
sleep "$(cat '%(W)s/uicache.sleep' 2>/dev/null || echo 0)"
rc=$(cat '%(W)s/uicache.rc' 2>/dev/null || echo 0)
[ "$rc" = 0 ] || exit "$rc"
id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$2/Info.plist" 2>/dev/null)
touch '%(T)s/.lsregistered'
case "$1" in
  -p) echo "$id" >> '%(T)s/.lsregistered' ;;
  -u) grep -v -x -F "$id" '%(T)s/.lsregistered' > '%(T)s/.lsr.tmp' || true; mv '%(T)s/.lsr.tmp' '%(T)s/.lsregistered' ;;
  *) exit 64 ;;
esac
""" % {"W": W, "T": T})
with open(r("/var/jb/usr/bin/ldid"), "w") as f:
    f.write("""#!/bin/bash
echo "$*" >> '%(W)s/ldid.log'
rc=$(cat '%(W)s/ldid.rc' 2>/dev/null || echo 0)
[ "$rc" = 0 ] || exit "$rc"
no=$(cat '%(W)s/ldid.not' 2>/dev/null); case "$*" in *"${no:-nothing-refused}"*) exit 7 ;; esac   # (one app that can't be signed)
if [ "$1" = -S ] && [ $# = 2 ]; then codesign -f -s - "$2" 2>/dev/null; exit $?; fi   # (ad hoc, no entitlements: the reuse copy's code)
mkdir -p '%(W)s/ents'
cp "${1#-S}" "%(W)s/ents/$(basename "$3").plist"
touch "$3"   # (signed: the file has changed)
""" % {"W": W})
os.chmod(r("/var/jb/usr/bin/uicache"), 0o755)
os.chmod(r("/var/jb/usr/bin/ldid"), 0o755)

SRC = os.path.join(W, "src")   # the stand-in engine's files (made by the .sh)
files = []
for d, _, fs in os.walk(SRC):
    for n in fs:
        p = os.path.join(d, n)
        files.append((os.path.relpath(p, SRC), p))
files.sort()
os.makedirs(os.path.join(W, "srv"), exist_ok=True)   # (the .sh links it to the server's folder)
TIPA = os.path.join(W, "srv", "e.tipa")
with zipfile.ZipFile(TIPA, "w") as z:
    for rel, p in [("Payload/Reynard.app/Info.plist", None)] + [("Payload/Reynard.app/Frameworks/" + rel, p) for rel, p in files]:
        zi = zipfile.ZipInfo(rel, (2026, 12, 15, 0, 0, 0))
        zi.create_system = 3
        zi.compress_type = zipfile.ZIP_DEFLATED
        zi.external_attr = (0o100755 if p and os.access(p, os.X_OK) else 0o100644) << 16
        z.writestr(zi, open(p, "rb").read() if p else b"<plist/>")
TESTSHARE = r("/var/jb/usr/lib/MacStatusBarAndDock/WebApps-test")
os.makedirs(TESTSHARE)
with open(TESTSHARE + "/engine.sha256", "w") as f:
    for rel, p in files:
        f.write("%s  ./%s\n" % (sha(p), rel))
with open(TESTSHARE + "/engine.codeid", "w") as f:
    for rel in ("XUL", "GeckoView.framework/GeckoView"):
        cid = subprocess.run([TWENG, "codeid", os.path.join(SRC, rel)], capture_output=True, text=True, check=True).stdout.strip()
        f.write("%s  ./%s\n" % (cid, rel))
PORT = open(os.path.join(W, "port")).read().strip()
URL = "http://127.0.0.1:%s/e.tipa" % PORT
SIZE = os.path.getsize(TIPA)
UNPACKED = sum(os.path.getsize(p) for _, p in files)
PIN = {"url": URL, "size": SIZE, "sha256": sha(TIPA), "unpacked": UNPACKED, "files": len(files),
       "manifest": "/var/jb/usr/lib/MacStatusBarAndDock/WebApps-test/engine.sha256", "codeid": "/var/jb/usr/lib/MacStatusBarAndDock/WebApps-test/engine.codeid"}
MANIFEST = {l[68:]: l[:64] for l in open(TESTSHARE + "/engine.sha256").read().splitlines()}   # ("<sha256>  ./<path>")

# (our files in an engine copy, msbdwebapp PutOurFiles / WebEngine.h MSBDWebEngineOurFiles; 291b adds the start-up script + its pref file)
OURS = (("0-webapps.js", "GeckoView.framework/Frameworks/defaults/pref/0-webapps.js"),
        ("1-webapps-autoconfig.js", "GeckoView.framework/Frameworks/defaults/pref/1-webapps-autoconfig.js"),
        ("msbd-webapps.cfg", "GeckoView.framework/Frameworks/msbd-webapps.cfg"),
        ("WebAppsPacer.sys.mjs", "GeckoView.framework/Frameworks/modules/WebAppsPacer.sys.mjs"))
def ours_in(engine):
    return all(os.path.isfile(os.path.join(engine, rel)) and sha(os.path.join(engine, rel)) == sha(os.path.join(SHARE, name)) for name, rel in OURS)
MARKER = "GeckoView.framework/Frameworks/.purgecaches"   # (the official engine's developer-build marker: our copy leaves it out, 260h)

def check_own_engine(what):
    ok = os.path.isfile(OWN + "/.complete")
    check(MARKER in MANIFEST and not os.path.lexists(os.path.join(OWN, MARKER)), what + ": the engine's .purgecaches is left out of our copy")
    for rel, h in MANIFEST.items():
        if rel == MARKER:
            continue
        p = os.path.join(OWN, rel)
        if rel in ("GeckoView.framework/GeckoView", "GeckoView.framework/Info.plist"):
            want = sha(SHARE + ("/GeckoView" if rel.endswith("GeckoView") else "/GeckoView-Info.plist"))
        else:
            want = h
        if not (os.path.isfile(p) and not os.path.islink(p) and sha(p) == want):
            ok = False
    ok = ok and ours_in(OWN)
    check(ok, what + ": our own engine copy is the manifest's files + our GeckoView + 0-webapps.js + the start-up script and its pref file")

def check_app(appid, name, start, link, what):
    hexid = appid[len("local.webapp."):]
    b = os.path.join(APPS, appid + ".app")
    exe, hexe = "WebApp-" + hexid, "WebApp-" + hexid + " Helper"
    ok = os.path.isdir(b) and not os.path.islink(b)
    info = plist(b + "/Info.plist") if ok else {}
    hx = b + "/PlugIns/Reynard Helper.appex"
    hinfo = plist(hx + "/Info.plist") if ok else {}
    checks = [
        (info.get("CFBundleIdentifier") == appid, "bundle id"),
        (info.get("CFBundleExecutable") == exe and os.path.isfile(b + "/" + exe) and not os.path.exists(b + "/Reynard"), "executable renamed"),
        (info.get("CFBundleDisplayName") == name and info.get("CFBundleName") == name, "name"),
        (info.get("SiteMode", {}).get("StartURL") == start and isinstance(info.get("SiteMode", {}).get("Scope"), list), "SiteMode"),
        (info.get("MSBDWebApp", {}).get("template") == STAMP, "template stamp"),
        ("CFBundleURLTypes" not in info and "CFBundleIconName" not in info and "UTImportedTypeDeclarations" not in info, "no URL types / icon name"),
        (hinfo.get("CFBundleIdentifier") == appid + ".Helper" and hinfo.get("CFBundleExecutable") == hexe and os.path.isfile(hx + "/" + hexe), "helper"),
        (os.path.islink(b + "/Frameworks") and os.readlink(b + "/Frameworks") == link, "Frameworks -> " + link),
        (png_size(b + "/WebAppIcon60x60@2x.png") == (120, 120) and png_size(b + "/WebAppIcon76x76@2x~ipad.png") == (152, 152)
         and png_size(b + "/WebAppIcon83.5x83.5@2x~ipad.png") == (167, 167), "icons"),
        (not any(n.startswith("AppIcon") for n in os.listdir(b)) if ok else False, "Reynard's own icons not there"),
    ]
    ea = os.path.join(W, "ents", exe + ".plist")
    eh = os.path.join(W, "ents", hexe + ".plist")
    if os.path.exists(ea) and os.path.exists(eh):
        a, h = plist(ea), plist(eh)
        checks.append((a.get("application-identifier") == appid and a.get("jb.pmap_cs.custom_trust") == "PMAP_CS_APP_STORE"
                       and a.get("com.apple.private.security.no-sandbox") is True, "app entitlements"))
        checks.append((h.get("application-identifier") == appid + ".Helper" and h.get("jb.pmap_cs.custom_trust") == "PMAP_CS_APP_STORE", "helper entitlements"))
    else:
        checks.append((False, "entitlements given to ldid"))
    for c, n in checks:
        check(ok and c, "%s: %s" % (what, n))

def plant_leftovers(appid):
    hexid = appid[len("local.webapp."):]
    out = []
    def container(kind, ident):
        d = r("/var/mobile/Containers/Data/%s/%s" % (kind, str(uuid.uuid4()).upper()))
        os.makedirs(d + "/Documents")
        with open(d + "/.com.apple.mobile_container_manager.metadata.plist", "wb") as f:
            plistlib.dump({"MCMMetadataIdentifier": ident}, f)
        open(d + "/Documents/x", "w").write("x")
        return d
    out.append(container("Application", appid))
    out.append(container("PluginKitPlugin", appid + ".Helper"))
    for p in (r("/var/jb/var/mobile/Library/Preferences/%s.plist" % appid), r("/var/mobile/Library/Preferences/%s.Helper.plist" % appid),
              r("/var/mobile/Library/Logs/CrashReporter/WebApp-%s-2026-12-15-040000.ips" % hexid),
              r("/var/mobile/Library/Logs/CrashReporter/Retired/WebApp-%s Helper-2026-12-15-040001.ips" % hexid),
              r("/var/mobile/Library/SplashBoard/Snapshots/%s/a.ktx" % appid), r("/var/mobile/Library/Caches/Snapshots/%s/b.png" % appid)):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "w").write("x")
        out.append(os.path.dirname(p) if "Snapshots" in p else p)
    return out

def plant_decoys():
    out = []
    d = r("/var/mobile/Containers/Data/Application/%s" % str(uuid.uuid4()).upper())
    os.makedirs(d)
    with open(d + "/.com.apple.mobile_container_manager.metadata.plist", "wb") as f:
        plistlib.dump({"MCMMetadataIdentifier": "com.minh-ton.Reynard"}, f)
    out.append(d)
    for p in (r("/var/mobile/Library/Preferences/com.minh-ton.Reynard.plist"), r("/var/mobile/Library/Logs/CrashReporter/Reynard-2026-12-15-040000.ips"),
              r("/var/mobile/Library/Logs/CrashReporter/WebApp-0000000000000000-2026-12-15-040000.ips")):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "w").write("decoy")
        out.append(p)
    return out

# ---- 0. review 282 W1: the pinned app layer is the one with P10 following RunningBoard and no add-on update traffic; the Helper (every web
# app's engine child processes) is signed without increased-memory-limit, so RunningBoard's own limit for it falls back low, never to ~75 % of RAM
prefs = open(SHARE + "/0-webapps.js").read()
check(all('pref("%s", false);' % k in prefs for k in ("extensions.update.enabled", "extensions.systemAddon.update.enabled", "extensions.getAddons.cache.enabled")),
      "W1: the shipped 0-webapps.js turns the engine's add-on update traffic off")
check("com.apple.developer.kernel.increased-memory-limit" not in plist(SHARE + "/ents-helper.plist")
      and "com.apple.developer.kernel.increased-memory-limit" in plist(SHARE + "/ents-app.plist"), "W1: the Helper is signed without increased-memory-limit (the app keeps it)")
# ---- 0b. 291b (ADD 3): cookie banners -- the engine's start-up file with the bundled REJECT-only rules (Gecko's own Cookie Banner Handling is
# not built into the pinned engine); the pref file names it and lets it run unsandboxed; Mozilla's opt-out cookies for YouTube / Google
ac = open(SHARE + "/1-webapps-autoconfig.js").read()
check('pref("general.config.filename", "msbd-webapps.cfg");' in ac and 'pref("general.config.obscure_value", 0);' in ac
      and 'pref("general.config.sandbox_enabled", false);' in ac, "291b: the pref file names the start-up script (plain, unsandboxed)")
cfg = open(SHARE + "/msbd-webapps.cfg").read()
cfg_rules = json.loads(cfg.split("const RULES = ", 1)[1].split(";\n", 1)[0])
yt = [r for r in cfg_rules if "youtube.com" in r["domains"]]
gg = [r for r in cfg_rules if "google.com" in r["domains"]]
check(cfg.startswith("//") and "/*MSBD_RULES*/" not in cfg and len(cfg_rules) == 150 and yt and gg
      and {c["name"] for c in yt[0]["optOut"]} == {"CONSENT", "SOCS"} and {c["name"] for c in gg[0]["optOut"]} == {"SOCS"},
      "291b: the start-up script holds the 150 opt-out rules (YouTube CONSENT + SOCS, Google SOCS); first line a comment")
check(all(set(r) == {"id", "domains", "optOut"} for r in cfg_rules) and "optIn" not in cfg and "click" not in json.dumps(cfg_rules),
      "291b: reject only -- no opt-in cookie and no click rule in the shipped script")
lockf = {l.split("=", 1)[0]: l.split("=", 1)[1].strip() for l in open(os.path.join(APPLAYER, "applayer.lock")) if "=" in l and not l.startswith("#")}
check(lockf.get("APPLAYER_COMMIT") == zipfile.ZipFile(os.path.join(APPLAYER, lockf["APPLAYER_ZIP"])).read("BUILT_COMMIT").decode().strip() == "57b8e9b8fb7d7b45678fb5893bba0904d0fcc04d",
      "W1: the app layer is the wa6-reynard-0260 build (57b8e9b: the site mode of wa5-reynard-0251 on Reynard 0.26.0, a page keeps at least 768 MB, CI 51357851971, 514)")
check(lockf.get("ENGINE_TAG") == TAG and ('ENGINE_TAG=%s' % TAG) in zipfile.ZipFile(os.path.join(APPLAYER, lockf["APPLAYER_ZIP"])).read("engine.lock").decode()
      and 'pref("network.process.enabled"' not in prefs,
      "323: the app layer is built against the pinned engine %s, and its 0-webapps.js has no socket-process pref (Gecko 162 has no socket process)" % TAG)
# WA1c (260h / 260hp): the shipped 0-webapps.js carries the four memory arms the device rows measured (sha256 958ac121)
check(all(l in prefs for l in ('pref("media.rdd-process.enabled", false);', 'pref("media.utility-process.enabled", false);',
                               'pref("image.mem.surfacecache.max_size_kb", 65536);', 'pref("gfx.webrender.compositor.surface-pool-size", 4);',
                               'pref("javascript.options.mem.gc_balanced_heap_limits", true);', 'pref("gfx.font_rendering.wordcache.maxentries", 2000);',
                               'pref("gfx.webrender.picture-tile-width", 512);', 'pref("gfx.webrender.max-shared-surface-size", 1024);')),
      "WA1c: the shipped 0-webapps.js has the memory arms (media in the content process, 64 MB images, slower JS heap growth, smaller word cache and tiles)")
# Phase 0 (358a): in-parent extension runtime, compact Safe Browsing prefix sets (Safe Browsing stays on), shorter idle ServiceWorker keep-alive, no fixed frame-rate cap
check(all(l in prefs for l in ('pref("extensions.webextensions.remote", false);',
                               'pref("extensions.webextensions.early_background_wakeup_on_request", false);',
                               'pref("browser.safebrowsing.prefixset_max_array_size", 65536);',
                               'pref("app.update.timerFirstInterval", 120000);',
                               'pref("app.update.timerMinimumDelay", 300);',
                               'pref("security.remote_settings.intermediates.downloads_per_poll", 500);',
                               'pref("security.remote_settings.intermediates.parallel_downloads", 2);',
                               'pref("dom.serviceWorkers.idle_timeout", 10000);',
                               'pref("dom.serviceWorkers.idle_extended_timeout", 10000);',
                               'pref("apz.x_stationary_size_multiplier", "1.0");',
                               'pref("apz.x_skate_size_multiplier", "1.0");',
                               'pref("apz.displayport_expiry_ms", 3000);',
                               'pref("apz.enlarge_displayport_when_clipped", false);',
                               'pref("apz.wr.activate_all_scroll_frames", false);',
                               'pref("apz.wr.activate_all_scroll_frames_when_fission", false);'))
      and 'browser.safebrowsing.malware.enabled' not in prefs
      and 'browser.safebrowsing.phishing.enabled' not in prefs
      and 'layout.frame_rate' not in prefs
      and 'gfx.display.max-frame-rate' not in prefs
      and os.path.isfile(SHARE + "/WebAppsPacer.sys.mjs"),
      "358a: Phase 0 lean defaults staged (no extension child process, Safe Browsing kept on with 64K delta prefix sets, no fixed frame cap, WebAppsPacer staged)")

# ---- 1. probe, refusals ---------------------------------------------------------------------------------------------------------------------
rc, out = run("probe")
check(rc == 0 and "shipped=1" in out and "ldid=1" in out and "uicache=1" in out and "share=1" in out and "reynard=none" in out, "probe: " + out)
write_test()
check(run("add", "javascript:alert(1)", "X")[0] == 1 and not os.path.exists(ENG + "/.partial"), "a javascript: address is refused before any download")
check(run("add", "https://en.wikipedia.org", "")[0] == 1, "an empty name is refused")
rc, out = run("remove", "../../etc")
check(rc == 1 and "isn't a web app" in out, "remove of a non-id is refused")
check(not http_lines(), "nothing was downloaded for refused requests")

# ---- 2. R1: an interrupted download, kept, then resumed (through a redirect, as GitHub's) -------------------------------------------------
write_test(stopAfterBytes=1500000)
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
part = os.path.getsize(PART) if os.path.exists(PART) else -1
st = plist(STATE) if os.path.exists(STATE) else {}
check(rc == 1 and "stopped" in out, "interrupted download: refused with its reason (%s)" % out)
check(1500000 <= part < SIZE, "interrupted download: the part is kept (%d of %d)" % (part, SIZE))
check(st.get("phase") == "failed" and st.get("bytes") == part and st.get("total") == SIZE, "interrupted download: the state says failed at %d bytes" % part)
check(ids() == [] and not (os.path.isdir(APPS) and os.listdir(APPS)), "interrupted download: no web app, nothing in Applications")
n0 = len(http_lines())
write_test(url=URL.replace("/e.tipa", "/redirect/e.tipa"))
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
h = http_lines()[n0:]
check(rc == 0 and out.startswith("ok local.webapp."), "resumed: the web app is made (%s)" % out)
check(any(l.startswith("/redirect/e.tipa range=bytes=%d- status=302" % part) for l in h) and any(l.startswith("/e.tipa range=bytes=%d- status=206" % part) for l in h),
      "resumed: Range sent from the part's end, kept across the redirect (%s)" % h)
check(not os.path.exists(PART) and not os.path.exists(ENG + "/.partial"), "resumed: the part is deleted once unpacked")
A1 = out.split()[1] if rc == 0 else "local.webapp.ffffffffffffffff"
check_own_engine("resumed")
check_app(A1, "Wikipedia", "https://en.wikipedia.org/", "/var/jb/var/lib/macstatusbaranddock/engine/" + TAG, "first app")
st = plist(STATE)
check(st.get("phase") == "ready" and st.get("source") == "own", "state: ready, own")
rec = record()
check(len(rec["apps"]) == 1 and rec["apps"][0]["engineSource"] == "own" and rec["apps"][0]["path"] == "/var/jb/Applications/%s.app" % A1, "record: one app, engine own, its exact path")
check(("-p " + os.path.join(APPS, A1 + ".app")) in log_of("uicache.log"), "uicache -p on its one path")
check(len([l for l in log_of("ldid.log") if A1[len("local.webapp."):] in l or "ts_ptrace_jit" in l]) == 3, "ldid signed its three executables")
check(not [n for n in os.listdir(APPS) if n.startswith(".")], "no half-made bundle left")

# ---- 3. a second app: no second download; the answer file for a request ---------------------------------------------------------------------
n0 = len(http_lines())
rid = "0123456789abcdef0123456789abcdef"
rc, out = run("--rid", rid, "add", "bbc.co.uk/news", "BBC News")
A2 = out.split()[1] if rc == 0 else "local.webapp.eeeeeeeeeeeeeeee"
check(rc == 0 and A2 != A1, "second app made (%s)" % out)
check(len(http_lines()) == n0, "second app: nothing downloaded")
check_app(A2, "BBC News", "https://bbc.co.uk/news", "/var/jb/var/lib/macstatusbaranddock/engine/" + TAG, "second app")
ans = open(ANSWER).read().splitlines() if os.path.exists(ANSWER) else []
check(ans[:1] == [rid] and ans[1:2] == [out], "the answer file names the request and the line")

# WA5: the desktop's folder of our Finder (On My iPad's "Desktop": the LocalStorage AppGroup), and another group's Desktop folder (a decoy)
def desktop_dir(ident="group.com.apple.FileProvider.LocalStorage"):
    root = r("/var/mobile/Containers/Shared/AppGroup")
    if os.path.isdir(root):
        for u in os.listdir(root):
            mp = os.path.join(root, u, ".com.apple.mobile_container_manager.metadata.plist")
            if os.path.isfile(mp) and plist(mp).get("MCMMetadataIdentifier") == ident:
                return os.path.join(root, u, "File Provider Storage", "Desktop")
    d = os.path.join(root, str(uuid.uuid4()).upper())
    os.makedirs(os.path.join(d, "File Provider Storage", "Desktop"))
    with open(d + "/.com.apple.mobile_container_manager.metadata.plist", "wb") as f:
        plistlib.dump({"MCMMetadataIdentifier": ident}, f)
    return os.path.join(d, "File Provider Storage", "Desktop")
def plant_alias(appid, name, where=None, target=None):   # the alias Finder makes: "<name>.app" -> the app's one place, exactly
    p = os.path.join(where or desktop_dir(), name + ".app")
    os.symlink(target or "/var/jb/Applications/%s.app" % appid, p)
    return p

# ---- 4. R10: delete one app: everything of it goes, nothing of others -----------------------------------------------------------------------
left1, left2, decoys = plant_leftovers(A1), plant_leftovers(A2), plant_decoys()
al1, al1b, al2 = plant_alias(A1, "Wikipedia"), plant_alias(A1, "Wikipedia 2"), plant_alias(A2, "Second")
al_decoys = [plant_alias(A1, "Other spelling", target="/private/var/jb/Applications/%s.app" % A1),   # (not the exact place: kept)
             plant_alias(A1, "Elsewhere", where=desktop_dir("group.com.example.other")),             # (another group's folder: never looked in)
             plant_alias(A1, "Safari", target="/Applications/MobileSafari.app")]
copy_app = os.path.join(desktop_dir(), "Copied.app")   # (a real folder named .app on the desktop: never ours to delete)
os.makedirs(copy_app)
al_decoys.append(copy_app)
SBCACHE = r("/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock/webapps-safebrowsing")
os.makedirs(SBCACHE, exist_ok=True)
open(SBCACHE + "/moztest-track-digest256.vlpset", "wb").write(b"vlpset")
os.makedirs(os.path.dirname(ICONCACHE), exist_ok=True)
with open(ICONCACHE, "wb") as f:
    plistlib.dump({A1: {"page": 0, "x": 1}, A2: {"page": 0, "x": 2}, "com.apple.mobilesafari": {"page": 0}}, f)
rc, out = run("remove", A1)
check(rc == 0 and out == "ok", "remove first app: " + out)
check(not os.path.exists(os.path.join(APPS, A1 + ".app")), "remove: the bundle is gone")
check(not [p for p in left1 if os.path.exists(p)], "remove: data + plugin containers, both preferences, crash reports, snapshots gone (%s)" % [p for p in left1 if os.path.exists(p)])
check(all(os.path.exists(p) for p in left2 + decoys), "remove: the other app's and other apps' files untouched")
check(not os.path.lexists(al1) and not os.path.lexists(al1b), "WA5 remove: its desktop icons (aliases to its place) gone")
check(os.path.lexists(al2) and all(os.path.lexists(p) for p in al_decoys), "WA5 remove: the other app's alias, other links and a real folder kept")
check("desktop icon" in open(r("/var/jb/var/log/msbdwebapp.log")).read(), "WA5 remove: the log says the desktop icon went")
ic = plist(ICONCACHE)
check(A1 not in ic and A2 in ic and "com.apple.mobilesafari" in ic, "remove: its landscape icon cache key forgotten, others kept")
rec = record()
check([e["id"] for e in rec["apps"]] == [A2] and A1 in rec["retired"], "remove: record entry retired")
check(("-u " + os.path.join(APPS, A1 + ".app")) in log_of("uicache.log"), "remove: uicache -u on its path")
check(os.path.isfile(OWN + "/.complete") and os.path.isfile(SBCACHE + "/moztest-track-digest256.vlpset"), "remove: the engine and shared Safe Browsing cache stay while a web app uses them")
check(run("remove", A1)[0] == 1, "remove again: refused (no such app)")
rc, out = run("remove", A2)
check(rc == 0 and not os.path.exists(ENG) and not os.path.exists(SBCACHE) and not [p for p in left2 if os.path.exists(p)], "last app removed: the engine, its state and shared Safe Browsing cache are gone too")
check(not os.path.lexists(al2) and all(os.path.lexists(p) for p in al_decoys), "WA5: the last app's alias gone too, the decoys kept")
check(all(os.path.exists(p) for p in decoys), "decoys still there")

# ---- 5. R1: a damaged download is deleted, never resumed; no room; no network ------------------------------------------------------------
write_test(flipByteAt=1000)
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "damaged" in out and not os.path.exists(PART) and ids() == [], "damaged download: refused, the download deleted (%s)" % out)
st = plist(STATE)
check(st.get("phase") == "failed" and "damaged" in st.get("error", ""), "damaged download: the state says why")
check(not os.path.exists(OWN), "damaged download: nothing unpacked")
write_test(freeBytes=UNPACKED)
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "free storage" in out and len(http_lines()) == n0, "no room: refused before any download (%s)" % out)
write_test(url="http://127.0.0.1:9/e.tipa")
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "isn't connected to the internet" in out and ids() == [], "no network: refused with its reason (%s)" % out)
write_test(url=URL.replace("/e.tipa", "/missing.tipa"))
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "answered 404" in out, "a missing file on the server: its status (%s)" % out)
# a part longer than the file (a server that changed it): started over; a server that ignores Range: started over, still right
os.makedirs(os.path.dirname(PART), exist_ok=True)
open(PART, "wb").write(b"x" * (SIZE + 10))
write_test(url=URL.replace("/e.tipa", "/whole/e.tipa"), stopAfterBytes=None)
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
A3 = out.split()[1] if rc == 0 else "local.webapp.dddddddddddddddd"
check(rc == 0, "a too long part: started over, app made (%s)" % out)
rc, out = run("uninstall-all")
check(rc == 0 and not os.path.exists(ENG) and ids() == [] and not os.path.exists(REC) and not os.path.exists(TESTF), "uninstall-all after the restart case (%s)" % out)
write_test()
os.makedirs(os.path.dirname(PART), exist_ok=True)
open(PART, "wb").write(open(TIPA, "rb").read()[:200000])
write_test(url=URL.replace("/e.tipa", "/whole/e.tipa"))
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
h = http_lines()[n0:]
check(rc == 0 and any("status=200" in l and "range=bytes=200000-" in l for l in h), "a server that ignores Range: the part started over, app made (%s %s)" % (out, h))
run("uninstall-all"); write_test()

# ---- 6. R1: an identical Reynard: our own copy made from its files (nothing downloaded, Reynard only read), on its own afterwards -----------
# (not links into Reynard: a web app is a platform binary and dyld refuses TrollStore's signature in it -- device row 273, iPadOS 15.6.1)
CODE = {l[68:]: l[:64] for l in open(TESTSHARE + "/engine.codeid").read().splitlines()}
def codeid(p):
    r_ = subprocess.run([TWENG, "codeid", p], capture_output=True, text=True)
    return r_.stdout.strip() if r_.returncode == 0 else None
def check_copied_engine(what):
    ok = os.path.isfile(OWN + "/.complete") and open(OWN + "/.complete").read() == "reynard"
    bad = []
    for rel, h in MANIFEST.items():
        p = os.path.join(OWN, rel)
        if rel == MARKER:
            if os.path.lexists(p):
                bad.append("kept " + rel)
            continue
        if not os.path.isfile(p) or os.path.islink(p):
            bad.append("missing " + rel); continue
        if rel in ("GeckoView.framework/GeckoView", "GeckoView.framework/Info.plist"):
            good = sha(p) == sha(SHARE + ("/GeckoView" if rel.endswith("GeckoView") else "/GeckoView-Info.plist"))
        elif rel.endswith("_CodeSignature/CodeResources"):
            good = True   # (TrollStore's re-made seal, copied; never used)
        elif rel in CODE:
            good = codeid(p) == CODE[rel] and sha(p) != sha(os.path.join(RB, "Frameworks", rel)) if os.path.exists(RB) else codeid(p) == CODE[rel]
        else:
            good = sha(p) == h
        if not good:
            bad.append("different " + rel)
    links = [os.path.join(dp, n) for dp, dn, fn in os.walk(OWN) for n in dn + fn if os.path.islink(os.path.join(dp, n))]
    ok = ok and not bad and not links and ours_in(OWN)
    check(ok, what + ": our own copy from Reynard's files (code re-signed, same code identity; no link; ours in) %s %s" % (bad[:3], links[:3]))
RB = r("/var/containers/Bundle/Application/%s/Reynard.app" % str(uuid.uuid4()).upper())
os.makedirs(RB)
shutil.copytree(os.path.join(W, "reynard-src"), RB + "/Frameworks", symlinks=True, copy_function=shutil.copy2)
def reynard_info(version):
    with open(RB + "/Info.plist", "wb") as f:
        plistlib.dump({"CFBundleIdentifier": "com.minh-ton.Reynard", "CFBundleShortVersionString": version, "CFBundleExecutable": "Reynard"}, f)
reynard_info(TAG)
before = tree_state(os.path.dirname(RB))
write_test()
# (563: a file of the copy that can't be flushed: the copy is given up, the download runs instead)
n0 = len(http_lines())
rc, out = run_flushes("add", "https://en.wikipedia.org", "Wikipedia", fail="/omni.ja")
check(rc == 1 or (len(http_lines()) > n0 and plist(STATE).get("source") != "reynard"), "563: reuse: a file that can't be flushed: no copy made from Reynard (%s, %s)" % (out, plist(STATE).get("source")))
check(tree_state(os.path.dirname(RB)) == before, "563: reuse: Reynard's bundle unchanged after a copy given up")
run("uninstall-all"); write_test()
os.makedirs(OVL + "/GeckoView.framework")   # (the links-only overlay an earlier test build made: removed)
os.symlink(RB + "/Frameworks/XUL", OVL + "/XUL")
n0 = len(http_lines())
nl = len(log_of("ldid.log"))
rc, out = run("probe")
check(("reynard=" + RB) in out and ("(%s)" % TAG) in out, "probe finds Reynard %s (%s)" % (TAG, out))
rc, out = run_flushes("add", "https://en.wikipedia.org", "Wikipedia")
R1 = out.split()[1] if rc == 0 else "local.webapp.cccccccccccccccc"
# (not the package's own files among them: those are compared byte for byte at every start and put back, OurFilesCurrent)
left = not_kept([os.path.join(OWN, rel) for rel, _ in files if not rel.endswith(("CodeResources", MARKER, "GeckoView.framework/GeckoView", "GeckoView.framework/Info.plist"))])
check(left == [], "563: reuse: every engine file of the copy is flushed to the disk after its last change, before the engine counts as complete (not: %s)" % left)
check(rc == 0 and len(http_lines()) == n0, "reuse: app made with nothing downloaded (%s)" % out)
check_app(R1, "Wikipedia", "https://en.wikipedia.org/", "/var/jb/var/lib/macstatusbaranddock/engine/" + TAG, "reuse app")
check(record()["apps"][0]["engineSource"] == "reynard" and plist(STATE).get("source") == "reynard", "reuse: record and state say reynard")
signed = sorted(l.split("/")[-1] for l in log_of("ldid.log")[nl:] if l.startswith("-S ") and len(l.split()) == 2)
check(signed == sorted(rel.split("/")[-1] for rel in CODE), "reuse: each of the engine's Mach-O files signed again ad hoc (%s)" % signed)
check_copied_engine("reuse")
check(not os.path.exists(OVL), "reuse: an earlier links-only overlay removed")
check(tree_state(os.path.dirname(RB)) == before, "Reynard's bundle unchanged (every file, time, inode) after the copy")
rc, out = run("reconcile")
check(rc == 0 and "engine reynard" in out, "reconcile: the copy is used, its source kept (%s)" % out)
with open(os.path.join(OWN, MARKER), "w") as f:   # (an engine copy an earlier build made still holds the marker)
    f.write("\n")
rc, out = run("reconcile")
check(rc == 0 and not os.path.lexists(os.path.join(OWN, MARKER)),
      "an engine an earlier build made: its .purgecaches taken out at the next use (%s)" % out)
# Reynard updated to a build whose XUL is not the pinned one, then deleted: the web apps keep their copy, nothing asked of the user
x = RB + "/Frameworks/XUL"
shutil.copy2(os.path.join(W, "xul-codebyte"), x + ".new")
os.replace(x + ".new", x)
rc, out = run("reconcile")
check(rc == 0 and "engine reynard" in out and os.readlink(os.path.join(APPS, R1 + ".app", "Frameworks")) == "/var/jb/var/lib/macstatusbaranddock/engine/" + TAG,
      "Reynard changed afterwards: the web apps keep their copy (%s)" % out)
shutil.rmtree(os.path.dirname(RB))
rc, out = run("reconcile")
check(rc == 0 and plist(STATE).get("phase") == "ready", "Reynard deleted afterwards: the web apps keep their copy (%s)" % out)
check_copied_engine("after Reynard deleted")
# the engine itself gone with a web app left: reconcile says so, Download Again downloads (no Reynard now)
shutil.rmtree(OWN)
rc, out = run("reconcile")
st = plist(STATE)
check(rc == 1 and "missing" in out and st.get("phase") == "failed" and "Download Again" in st.get("error", ""), "engine gone: reconcile asks for Download Again (%s)" % out)
n0 = len(http_lines())
rc, out = run("engine", "get")
check(rc == 0 and out == "ok own" and len(http_lines()) > n0 and record()["apps"][0]["engineSource"] == "own", "Download Again: our own copy downloaded (%s)" % out)
check_own_engine("Download Again")
run("uninstall-all"); write_test()
check(not os.path.exists(ENG), "uninstall-all: no engine")
# a Reynard of another version: never used
os.makedirs(RB)
shutil.copytree(os.path.join(W, "reynard-src"), RB + "/Frameworks", symlinks=True, copy_function=shutil.copy2)
reynard_info("0.21.0")
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 0 and len(http_lines()) > n0 and record()["apps"][0]["engineSource"] == "own", "Reynard 0.21.0: not used, our own copy downloaded (%s)" % out)
run("uninstall-all"); write_test()
# the previous pin's Reynard (0.25.1, still on iPads updated from 1.9.0.1 to 1.9.4): not used either once the pin moved
if PREV != TAG:
    reynard_info(PREV)
    n0 = len(http_lines())
    rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
    check(rc == 0 and len(http_lines()) > n0 and record()["apps"][0]["engineSource"] == "own",
          "Reynard %s (the previous pin): not used, our own copy of %s downloaded (%s)" % (PREV, TAG, out))
    run("uninstall-all"); write_test()
# a Reynard of the pinned version with a .js changed: not used
reynard_info(TAG)
with open(RB + "/Frameworks/GeckoView.framework/Frameworks/defaults/pref/mobile.js", "a") as f:
    f.write("// changed\n")
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 0 and len(http_lines()) > n0 and record()["apps"][0]["engineSource"] == "own", "Reynard %s with a file changed: not used (%s)" % (TAG, out))
run("uninstall-all"); write_test()
# a Reynard of the pinned version but too little room for the copy: refused before anything is written
shutil.rmtree(os.path.dirname(RB))
os.makedirs(RB)
shutil.copytree(os.path.join(W, "reynard-src"), RB + "/Frameworks", symlinks=True, copy_function=shutil.copy2)
reynard_info(TAG)
write_test(freeBytes=UNPACKED)   # (less than the copy + 10 %)
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "free storage" in out and len(http_lines()) == n0 and not os.path.exists(OWN) and ids() == [], "no room for the copy: refused, nothing made (%s)" % out)
run("uninstall-all"); write_test()
shutil.rmtree(os.path.dirname(RB))

# ---- 7. refresh (package upgrade), reconcile, signing and registering failures ------------------------------------------------------------
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
if rc != 0 or not out.startswith("ok "):
    print("FAIL  the add that starts section 7 failed: rc %d (%s)" % (rc, out))
    sys.exit(1)
F1 = out.split()[1]
icon0 = sha(os.path.join(APPS, F1 + ".app", "WebAppIcon60x60@2x.png"))
data = plant_leftovers(F1)
rc, out = run("refresh")
check(rc == 0 and out == "ok 0 rebuilt, 0 failed", "refresh with the same template: nothing rebuilt (%s)" % out)
open(SHARE + "/Template.stamp", "w").write("feedfacecafebeef\n")
rc, out = run("refresh")
info = plist(os.path.join(APPS, F1 + ".app", "Info.plist"))
check(rc == 0 and out == "ok 1 rebuilt, 0 failed" and info["MSBDWebApp"]["template"] == "feedfacecafebeef", "refresh with a new template: rebuilt (%s)" % out)
check(sha(os.path.join(APPS, F1 + ".app", "WebAppIcon60x60@2x.png")) == icon0 and all(os.path.exists(p) for p in data), "refresh: icon and data kept")
check(ids() == [F1] and not [n for n in os.listdir(APPS) if n.startswith(".")], "refresh: same id, no .new/.old left")
open(SHARE + "/Template.stamp", "w").write(STAMP + "\n")
# (291b: our files in a ready engine follow the package -- an engine made by an older build gets the new start-up script / pref files)
cfg0 = open(SHARE + "/msbd-webapps.cfg").read()
open(SHARE + "/msbd-webapps.cfg", "w").write(cfg0 + "// a newer package\n")
os.remove(OWN + "/GeckoView.framework/Frameworks/defaults/pref/1-webapps-autoconfig.js")
rc, out = run("refresh")
check(rc == 0 and ours_in(OWN), "291b: a later start of the tool brings the engine's own files up to the package's (%s)" % out)
open(SHARE + "/msbd-webapps.cfg", "w").write(cfg0)
run("refresh")
check(ours_in(OWN), "291b: ... and back again")
os.makedirs(os.path.join(APPS, "." + F1 + ".app.new", "x"))
rc, out = run("reconcile")
check(rc == 0 and not os.path.exists(os.path.join(APPS, "." + F1 + ".app.new")), "reconcile removes a half-made bundle (%s)" % out)
lsr = open(T + "/.lsregistered").read().split()
open(T + "/.lsregistered", "w").write("\n".join(i for i in lsr if i != F1) + "\n")
n0 = len(log_of("uicache.log"))
rc, out = run("reconcile")
check(("-p " + os.path.join(APPS, F1 + ".app")) in log_of("uicache.log")[n0:], "reconcile registers an app LaunchServices lost")
n0 = len(log_of("uicache.log"))
run("reconcile")
check(len(log_of("uicache.log")) == n0, "reconcile leaves registered apps alone")
shutil.rmtree(os.path.join(APPS, F1 + ".app"))
rc, out = run("reconcile")
check(rc == 0 and ids() == [] and F1 in record()["retired"] and not [p for p in data if os.path.exists(p)] and not os.path.exists(ENG),
      "reconcile: an app deleted by hand is retired, its leftovers and the engine go (%s)" % out)
open(os.path.join(W, "ldid.rc"), "w").write("1")
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "signed" in out and ids() == [] and not [n for n in os.listdir(APPS) if "local.webapp" in n], "ldid fails: refused, nothing left (%s)" % out)
check(not os.path.exists(ENG), "  ... nor the engine that came for it: 294 MB without a web app whose removal takes it along (708)")
os.remove(os.path.join(W, "ldid.rc"))
os.rename(r("/var/jb/usr/bin/ldid"), r("/var/jb/usr/bin/ldid.away"))
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "package ldid" in out and ids() == [] and len(http_lines()) == n0 and not os.path.exists(ENG), "ldid is not installed: said before anything is fetched (%s)" % out)
os.rename(r("/var/jb/usr/bin/ldid.away"), r("/var/jb/usr/bin/ldid"))
open(os.path.join(W, "uicache.rc"), "w").write("3")
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
U1 = ids()[0] if ids() else "local.webapp.bbbbbbbbbbbbbbbb"
check(rc == 1 and "Home Screen" in out and os.path.isdir(os.path.join(APPS, U1 + ".app")), "uicache fails: said so, the app kept for a retry (%s)" % out)
os.remove(os.path.join(W, "uicache.rc"))
n0 = len(log_of("uicache.log"))
run("reconcile")
check(("-p " + os.path.join(APPS, U1 + ".app")) in log_of("uicache.log")[n0:], "the retry: reconcile registers it")

# ---- 8. uninstall-all (package removal) -----------------------------------------------------------------------------------------------------
rc, out = run("add", "https://example.com", "Example")
E1 = out.split()[1]
lo = plant_leftovers(U1) + plant_leftovers(E1)
alu = [plant_alias(U1, "U one"), plant_alias(E1, "Example")]
write_test()
os.makedirs(r("/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock/webapp-icons"), exist_ok=True)
os.makedirs(SBCACHE, exist_ok=True)
open(SBCACHE + "/meta.json", "w").write("{}")
rc, out = run("--rid", rid, "list")
rc, out = run("uninstall-all")
check(rc == 0 and out == "ok 2 web apps deleted", "uninstall-all: " + out)
check(not [p for p in alu if os.path.lexists(p)] and all(os.path.lexists(p) for p in al_decoys), "WA5 uninstall-all: the web apps' desktop icons gone, the decoys kept")
check(not [n for n in os.listdir(APPS) if "local.webapp" in n] and not [p for p in lo if os.path.exists(p)], "uninstall-all: bundles and leftovers gone")
check(not os.path.exists(ENG) and not os.path.exists(REC) and not os.path.exists(ANSWER) and not os.path.exists(TESTF)
      and not os.path.exists(r("/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock/webapp-icons"))
      and not os.path.exists(SBCACHE), "uninstall-all: engine, record, answer, test file, icon inbox and Safe Browsing cache gone")
check(all(os.path.exists(p) for p in decoys), "uninstall-all: decoys untouched")
# an unreadable record: every bundle of our exact id form still goes, nothing else
write_test()
rc, out = run("add", "https://example.com", "Example")
X1 = out.split()[1]
open(REC, "w").write("not a plist")
os.makedirs(os.path.join(APPS, "local.webapp.notanid.app"))
os.makedirs(os.path.join(APPS, "Other.app"))
rc, out = run("uninstall-all")
check(rc == 0 and not os.path.exists(os.path.join(APPS, X1 + ".app")) and os.path.isdir(os.path.join(APPS, "local.webapp.notanid.app"))
      and os.path.isdir(os.path.join(APPS, "Other.app")) and not os.path.exists(ENG), "uninstall-all with an unreadable record: only exact web app ids go (%s)" % out)
rc, out = run("uninstall-all")
check(rc == 0 and out == "ok 0 web apps deleted", "uninstall-all with nothing there: ok")

# ---- 9. review 282 (W4, W6, W7, W10, W11, W12, W14) ---------------------------------------------------------------------------------------
import re, time
def webapp_bundles():   # (real web app ids only: section 8 leaves its decoy local.webapp.notanid.app on purpose)
    return [n for n in os.listdir(APPS) if re.fullmatch(r"\.?local\.webapp\.[0-9a-f]{16}\.app(\.new|\.old)?", n)]
LOGF = r("/var/jb/var/log/msbdwebapp.log")
write_test()
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
G1 = out.split()[1] if rc == 0 else None
check(rc == 0, "section 9 starts with an app (%s)" % out)
# W14: the log is root's only (it names every web app's site); one an earlier build left 0644 is narrowed
check(os.path.isfile(LOGF) and (os.stat(LOGF).st_mode & 0o777) == 0o600, "W14: the tool's log is 0600 (%o)" % (os.stat(LOGF).st_mode & 0o777 if os.path.exists(LOGF) else 0))
os.chmod(LOGF, 0o644)
run("list")
check((os.stat(LOGF).st_mode & 0o777) == 0o600, "W14: a 0644 log of an earlier build is narrowed to 0600 at the next run")
# W4: an earlier pin's engine folders and part go once this tag's engine is ready; the whole engine folder goes with the last app
def plant_old_tag():
    out = []
    for d in (ENG + "/0.21.0", ENG + "/0.21.0.staging", ENG + "/0.21.0-reynard", ENG + "/0.22.1") + ((ENG + "/" + PREV, ENG + "/" + PREV + ".staging") if PREV != TAG else ()):
        os.makedirs(d + "/sub", exist_ok=True)
        open(d + "/sub/XUL", "w").write("old engine")
        out.append(d)
    os.makedirs(ENG + "/.partial", exist_ok=True)
    open(ENG + "/.partial/0.21.0.tipa", "w").write("old part")
    out.append(ENG + "/.partial/0.21.0.tipa")
    return out
old = plant_old_tag()
rc, out = run("reconcile")
check(rc == 0 and not [p for p in old if os.path.exists(p)] and os.path.isfile(OWN + "/.complete") and os.path.isfile(STATE),
      "W4: reconcile with this tag's engine ready removes an earlier pin's folders and part, keeps ours + the state (%s; left %s)" % (out, [p for p in old if os.path.exists(p)]))
old = plant_old_tag()
rc, out = run("remove", G1)
check(rc == 0 and not os.path.exists(ENG), "W4: the last app removed: the whole engine folder is gone, an earlier pin's folder too (%s)" % out)
write_test()
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
G1 = out.split()[1] if rc == 0 else None
old = plant_old_tag()
os.remove(OWN + "/.complete")   # (this tag's engine not ready: nothing of the earlier pin may go yet -- it is all the apps have)
run("reconcile")
check(all(os.path.exists(p) for p in old), "W4: while this tag's engine is not ready, an earlier pin's engine stays")
rc, out = run("uninstall-all")
check(rc == 0 and not os.path.exists(ENG), "W4: uninstall-all removes the engine folder with an earlier pin's folder in it (%s)" % out)
# W7: a refresh of an older build stopped between its two renames (the app's place empty, its .app.old there): reconcile puts it back
write_test()
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
G2 = out.split()[1] if rc == 0 else None
data = plant_leftovers(G2)
os.rename(os.path.join(APPS, G2 + ".app"), os.path.join(APPS, "." + G2 + ".app.old"))
rc, out = run("reconcile-start")
check(os.path.isdir(os.path.join(APPS, G2 + ".app")) and ids() == [G2] and G2 not in record()["retired"] and all(os.path.exists(p) for p in data)
      and not os.path.exists(os.path.join(APPS, "." + G2 + ".app.old")), "W7: an app left in its .app.old is put back, not retired with its data (%s)" % out)
if os.path.isdir(os.path.join(APPS, G2 + ".app")):
    open(SHARE + "/Template.stamp", "w").write("0123456789abcdef\n")
    ino0 = os.stat(os.path.join(APPS, G2 + ".app")).st_ino
    rc, out = run("refresh")
    check(rc == 0 and out == "ok 1 rebuilt, 0 failed" and os.stat(os.path.join(APPS, G2 + ".app")).st_ino != ino0 and all(os.path.exists(p) for p in data)
          and not [n for n in os.listdir(APPS) if n.startswith(".")], "W7: refresh swaps the new bundle in, data kept, nothing left beside it (%s)" % out)
    open(SHARE + "/Template.stamp", "w").write(STAMP + "\n")
run("uninstall-all")
# W10: the copy from Reynard is a copy of the data only (no extended attribute, owner or mode of Reynard's)
write_test()
os.makedirs(RB)
shutil.copytree(os.path.join(W, "reynard-src"), RB + "/Frameworks", symlinks=True, copy_function=shutil.copy2)
reynard_info(TAG)
subprocess.run(["xattr", "-w", "com.msbd.test282", "reynard", RB + "/Frameworks/omni.ja"], check=True)
os.chmod(RB + "/Frameworks/omni.ja", 0o600)
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
xa = subprocess.run(["xattr", OWN + "/omni.ja"], capture_output=True, text=True).stdout if os.path.exists(OWN + "/omni.ja") else "missing"
check(rc == 0 and record()["apps"][0]["engineSource"] == "reynard" and "com.msbd.test282" not in xa and (os.stat(OWN + "/omni.ja").st_mode & 0o777) == 0o644,
      "W10: the copy from Reynard carries no extended attribute of Reynard's file, its own mode (%s; %r)" % (out, xa))
run("uninstall-all")
shutil.rmtree(os.path.dirname(RB))
# W11: a resumed download whose 206 answer is not the range asked for is not appended: started over in the same run
write_test(stopAfterBytes=500000)
run("add", "https://en.wikipedia.org", "Wikipedia")
part = os.path.getsize(PART) if os.path.exists(PART) else 0
write_test(url=URL.replace("/e.tipa", "/badrange/e.tipa"))
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
h = http_lines()[n0:]
check(part == 500000 and rc == 0 and out.startswith("ok ") and any("range=bytes=500000- status=206" in l for l in h) and any("range=- status=200" in l for l in h),
      "W11: a 206 from byte 0 for a part of %d bytes: started over, app made (%s %s)" % (part, out, h))
run("uninstall-all")
# W12: removal of the package during a first add's download: the download is ended after ~10 s, not waited out
write_test(url=URL.replace("/e.tipa", "/slow/e.tipa"))
env = dict(os.environ, MSBDWA_TEST_ROOT=T)
pa = subprocess.Popen([BIN, "add", "https://en.wikipedia.org", "Wikipedia"], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
for _ in range(100):
    if os.path.exists(STATE) and plist(STATE).get("phase") == "downloading":
        break
    time.sleep(0.1)
t0 = time.time()
rc, out = run("uninstall-all")
t1 = time.time()
try:
    arc = pa.wait(timeout=30)
except subprocess.TimeoutExpired:
    pa.kill(); arc = "still running"
check(rc == 0 and t1 - t0 < 18 and arc != 0 and not os.path.exists(ENG) and ids() == [] and not webapp_bundles(),
      "W12: uninstall-all during a slow download ends it and finishes in %.1f s (add rc %s; %s; engine %s, apps %s)" % (t1 - t0, arc, out,
      sorted(os.listdir(ENG)) if os.path.isdir(ENG) else "gone", webapp_bundles()))
# 692: an update's refresh during a download the same: ended after ~10 s, not waited out (Sileo stood at "Configuring")
write_test(url=URL.replace("/e.tipa", "/slow/e.tipa"))
pa = subprocess.Popen([BIN, "add", "https://en.wikipedia.org", "Wikipedia"], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
for _ in range(100):
    if os.path.exists(STATE) and plist(STATE).get("phase") == "downloading":
        break
    time.sleep(0.1)
t0 = time.time()
rc, out = run("refresh")
t1 = time.time()
try:
    arc = pa.wait(timeout=30)
except subprocess.TimeoutExpired:
    pa.kill(); arc = "still running"
check(rc == 0 and t1 - t0 < 18 and arc not in (0, "still running"), "692: an update's refresh during a slow download ends it and finishes in %.1f s (add rc %s; %s)" % (t1 - t0, arc, out))
run("uninstall-all")
# W6: an add whose last steps take long (a slow uicache) gives Settings a sign of life at least every 20 s (its rule while not downloading)
write_test()
open(os.path.join(W, "uicache.sleep"), "w").write("24")
t0 = time.time()
pa = subprocess.Popen([BIN, "add", "https://en.wikipedia.org", "Wikipedia"], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
silent = 0.0
while pa.poll() is None:
    try:
        at = plist(STATE).get("at", 0)
    except Exception:
        at = 0
    silent = max(silent, time.time() - max(t0, at))
    time.sleep(0.5)
os.remove(os.path.join(W, "uicache.sleep"))
outw = (pa.stdout.read() or "").strip()
check(pa.returncode == 0 and outw.startswith("ok ") and silent < 20, "W6: a 24 s uicache: the longest silence Settings sees is %.1f s (< 20), the add answers ok (%s)" % (silent, outw))
run("uninstall-all")

# ---- 316 (314d W6-F1): a delete gives Settings a sign of life for as long as it works, also outside uicache / ldid (16.7.7 took
# 25 s for a running YouTube app that had played video, ~17 s of it deleting its files with no sign: Settings said "did not answer" although
# the delete completed), and a running web app is ended promptly: SIGTERM, a short grace, then SIGKILL, never a fixed 3 s wait.
def silence_of(args, slow=None):   # (the longest time Settings' rule sees no sign while the tool runs; the tool's last line)
    write_test(slowLeftovers=slow)
    t0 = time.time()
    p = subprocess.Popen([BIN] + list(args), env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    s = 0.0
    while p.poll() is None:
        try:
            at = plist(STATE).get("at", 0)
        except Exception:
            at = 0
        s = max(s, time.time() - max(t0, at))
        time.sleep(0.25)
    return s, p.returncode, (p.stdout.read() or "").strip(), time.time() - t0
write_test()
d1 = run("add", "https://en.wikipedia.org", "Wikipedia")[1].split()[-1]
d2 = run("add", "https://example.com", "Example")[1].split()[-1]
plant_leftovers(d1)
s, rc, out, took = silence_of(["remove", d1], 24)
check(rc == 0 and out == "ok" and d1 not in ids() and took >= 24 and s < 8,
      "316: a delete whose files take 24 s: the longest silence Settings sees is %.1f s (< 8; its rule 20 s), answered ok in %.1f s (%s)" % (s, took, out))
write_test()
def start_in(appid, src, name):   # (a stand-in process of the app, started from inside its bundle; the stubborn one says when it ignores SIGTERM)
    exe = os.path.join(APPS, appid + ".app", name)
    shutil.copy(os.path.join(W, src), exe)
    ready = os.path.join(W, name + ".ready")
    if os.path.exists(ready):
        os.remove(ready)
    p = subprocess.Popen([exe, ready])
    for _ in range(200):
        if src != "stubborn" or os.path.exists(ready):
            break
        time.sleep(0.05)
    time.sleep(0.3)
    return p
pt = start_in(d2, "running", "msbd-test-running")
ps = start_in(d2, "stubborn", "msbd-test-stubborn")
check(pt.poll() is None and ps.poll() is None, "316: two stand-in processes run from inside the bundle (one ignores SIGTERM)")
nlog = len(open(LOGF).read().splitlines())
t0 = time.time()
rc, out = run("remove", d2)
took = time.time() - t0
try:
    rt, rs = pt.wait(timeout=5), ps.wait(timeout=5)
except subprocess.TimeoutExpired:
    pt.kill(); ps.kill(); rt, rs = pt.wait(), ps.wait()
    rt = rs = "still running"
lg = open(LOGF).read().splitlines()[nlog:]
check(rc == 0 and out == "ok" and rt == -signal.SIGTERM and rs == -signal.SIGKILL and took < 2.5 and d2 not in ids()
      and not os.path.exists(os.path.join(APPS, d2 + ".app")),
      "316: a running app deleted: the one that ends on SIGTERM ended by it (%s), the one that ignores it SIGKILLed after the grace (%s), in %.1f s (< 2.5) (%s)" % (rt, rs, took, out))
check(any("SIGKILL" in l for l in lg) and any(": deleted (" in l and "ended in" in l and "leftovers" in l for l in lg),
      "316: the log names the SIGKILL and each step's time of the delete (%s)" % [l for l in lg if "deleted" in l or "SIGKILL" in l])
d3 = run("add", "https://example.org", "Example Org")[1].split()[-1]
pt = start_in(d3, "running", "msbd-test-running")
t0 = time.time()
rc, out = run("remove", d3)
took = time.time() - t0
try:
    rt = pt.wait(timeout=5)
except subprocess.TimeoutExpired:
    pt.kill(); pt.wait(); rt = "still running"
check(rc == 0 and out == "ok" and rt == -signal.SIGTERM and took < 1.5,
      "316: an app that ends at once on SIGTERM: the delete goes on at once, no fixed wait (%.1f s, < 1.5; %s, %s)" % (took, rt, out))
run("uninstall-all")

# 273-F5: a run that deleted web apps asks FrontBoard's own store to drop their values (the Mac build logs the ids); not at boot
FBLOG = T + "/.frontboard.log"
def fb_lines():
    try:
        return open(FBLOG).read().splitlines()
    except FileNotFoundError:
        return []
write_test()
f1 = run("add", "https://en.wikipedia.org", "Wikipedia")[1].split()[-1]
f2 = run("add", "https://example.com", "Example")[1].split()[-1]
f3 = run("add", "https://example.org", "Example Org")[1].split()[-1]
n0 = len(fb_lines())
rc, out = run("remove", f1)
check(rc == 0 and fb_lines()[n0:] == ["forget " + f1], "F5: remove asks FrontBoard to forget the deleted id (%s)" % fb_lines()[n0:])
n0 = len(fb_lines())
shutil.rmtree(os.path.join(APPS, f2 + ".app"))
rc, out = run("reconcile-start")
check(rc == 0 and f2 not in ids() and fb_lines()[n0:] == [], "F5: reconcile-start (boot: SpringBoard may not be up) retires without asking FrontBoard (%s)" % fb_lines()[n0:])
n0 = len(fb_lines())
f4 = run("add", "https://en.wikipedia.org", "Wikipedia 2")[1].split()[-1]
rc, out = run("uninstall-all")
check(rc == 0 and fb_lines()[n0:] == ["forget %s %s" % (f3, f4)], "F5: uninstall-all asks FrontBoard to forget every deleted id at once (%s)" % fb_lines()[n0:])
n0 = len(fb_lines())
run("list")
check(fb_lines()[n0:] == [], "F5: a run that deletes nothing asks FrontBoard nothing")

# ---- 11. WA4: Keep Running / Block Trackers (set): the record, the app's Info.plist SiteMode, the executable signed again on a copy put in place
# by a rename (never overwritten: a running app keeps its file); a failure puts both back; refresh keeps the settings ---------------------------
write_test()
s1 = run("add", "https://en.wikipedia.org", "Wikipedia")[1].split()[-1]
b1 = os.path.join(APPS, s1 + ".app")
def site_mode():
    return plist(b1 + "/Info.plist").get("SiteMode", {})
def entry_of(appid):
    return [x for x in record()["apps"] if x["id"] == appid][0]
check(site_mode().get("BlockTrackers") == "standard" and "KeepRunning" not in site_mode(), "WA4: a new app: Block Trackers standard, no Keep Running (%s)" % site_mode())
exe1 = os.path.join(b1, "WebApp-" + s1[len("local.webapp."):])
ino0 = os.stat(exe1).st_ino
n0 = len(log_of("ldid.log"))
rc, out = run("set", s1, "keepRunning", "on")
check(rc == 0 and out == "ok" and site_mode().get("KeepRunning") is True and entry_of(s1).get("keepRunning") is True, "WA4: keep running on: record + Info.plist (%s, %s)" % (out, site_mode()))
check(os.stat(exe1).st_ino != ino0 and any(l.endswith(exe1 + ".new") and ("-I" + s1) in l for l in log_of("ldid.log")[n0:]) and not os.path.exists(exe1 + ".new"),
      "WA4: the executable signed again on a copy, put in place by a rename (%s)" % log_of("ldid.log")[n0:])
check(site_mode().get("StartURL") == entry_of(s1)["startURL"] and site_mode().get("Scope") == entry_of(s1)["scope"], "WA4: the start address and scope kept")
rc, out = run("set", s1, "blockTrackers", "strict")
check(rc == 0 and site_mode().get("BlockTrackers") == "strict" and entry_of(s1).get("blockTrackers") == "strict" and site_mode().get("KeepRunning") is True,
      "WA4: block trackers strict (%s)" % site_mode())
rc, out = run("set", s1, "blockTrackers", "standard")
check(rc == 0 and site_mode().get("BlockTrackers") == "standard" and "blockTrackers" not in entry_of(s1), "WA4: back to standard: no record key, Info.plist says standard")
rc, out = run("set", s1, "keepRunning", "off")
check(rc == 0 and "KeepRunning" not in site_mode() and "keepRunning" not in entry_of(s1), "WA4: keep running off: no key in either")
n0 = len(log_of("ldid.log"))
rc, out = run("set", s1, "keepRunning", "off")
check(rc == 0 and out == "ok" and len(log_of("ldid.log")) == n0, "WA4: the same value again: ok, nothing signed")
for args, what in [((s1, "keepRunning", "yes"), "a value that isn't on/off"), ((s1, "colour", "on"), "a key that isn't a setting"),
                   ((s1, "blockTrackers", "custom"), "a tracker level the page never offers")]:
    rc, out = run("set", *args)
    check(rc == 1 and "isn't a web app setting" in out, "WA4: refused: %s (%s)" % (what, out))
rc, out = run("set", "local.webapp.ffffffffffffffff", "keepRunning", "on")
check(rc == 1 and "isn't on this iPad" in out, "WA4: refused: an id that isn't in the record (%s)" % out)
rc, out = run("set", s1, "blockTrackers", "off")
check(rc == 0 and site_mode().get("BlockTrackers") == "off" and entry_of(s1).get("blockTrackers") == "off", "WA4: block trackers off")
# 570: Notifications and Badges is in the bundle's own dictionary (our MSBDWebApp beside the template's stamp), never in the record: the versions before
# it refuse a record with a key they do not know, and every web app with it
def ours():
    return plist(b1 + "/Info.plist").get("MSBDWebApp")
rec0 = open(RECORD, "rb").read() if "RECORD" in globals() else json.dumps(record(), sort_keys=True, default=str)
def rec_now():
    return open(RECORD, "rb").read() if "RECORD" in globals() else json.dumps(record(), sort_keys=True, default=str)
check(ours() == {"template": STAMP}, "570: a new app: the switch is off, no key (%s)" % ours())
check(plist(b1 + "/Info.plist").get("SBAppUsesLocalNotifications") is True, "570: every web app tells iPadOS that it may notify (without it iPadOS keeps no answer)")
ino0, n0 = os.stat(exe1).st_ino, len(log_of("ldid.log"))
rc, out = run("set", s1, "notifications", "on")
check(rc == 0 and out == "ok" and ours() == {"template": STAMP, "notifications": True} and rec_now() == rec0, "570: on: in the web app's bundle, the record is as it was (%s, %s)" % (out, ours()))
check(os.stat(exe1).st_ino != ino0 and len(log_of("ldid.log")) == n0 + 1 and site_mode().get("BlockTrackers") == "off", "570: the executable signed again on a copy; the other settings stay")
rc, out = run("set", s1, "notifications", "on")
check(rc == 0 and out == "ok" and len(log_of("ldid.log")) == n0 + 1, "570: on again: ok, nothing signed")
run("set", s1, "keepRunning", "on")
check(ours().get("notifications") is True and site_mode().get("KeepRunning") is True, "570: another setting keeps the switch")
rc, out = run("rename", s1, "Wiki")
check(rc == 0 and ours().get("notifications") is True, "570: a new name keeps the switch (%s)" % out)
run("rename", s1, "Wikipedia"); run("set", s1, "keepRunning", "off")
open(os.path.join(W, "ldid.rc"), "w").write("1")
rc, out = run("set", s1, "notifications", "off")
os.remove(os.path.join(W, "ldid.rc"))
check(rc == 1 and "can't be changed" in out and ours().get("notifications") is True and rec_now() == rec0 and not os.path.exists(exe1 + ".new"), "570: a signing failure: still on, nothing half changed (%s)" % out)
open(SHARE + "/Template.stamp", "w").write("0badc0de0badc0de\n")
rc, out = run("refresh")
check(rc == 0 and out == "ok 1 rebuilt, 0 failed" and ours() == {"template": "0badc0de0badc0de", "notifications": True}, "570: refresh (package upgrade) keeps the switch (%s, %s)" % (out, ours()))
open(SHARE + "/Template.stamp", "w").write(STAMP + "\n")
run("refresh")
rc, out = run("set", s1, "notifications", "off")
check(rc == 0 and ours() == {"template": STAMP} and rec_now() == rec0, "570: off: no key again (%s)" % ours())
rc, out = run("set", s1, "notifications", "yes")
check(rc == 1 and "isn't a web app setting" in out, "570: refused: a value that isn't on/off (%s)" % out)
open(os.path.join(W, "ldid.rc"), "w").write("1")
rc, out = run("set", s1, "blockTrackers", "strict")
os.remove(os.path.join(W, "ldid.rc"))
check(rc == 1 and "can't be changed" in out and site_mode().get("BlockTrackers") == "off" and entry_of(s1).get("blockTrackers") == "off" and not os.path.exists(exe1 + ".new"),
      "WA4: a signing failure puts the record and the Info.plist back (%s, %s)" % (out, site_mode()))
run("set", s1, "keepRunning", "on")
open(SHARE + "/Template.stamp", "w").write("0badc0de0badc0de\n")
rc, out = run("refresh")
check(rc == 0 and out == "ok 1 rebuilt, 0 failed" and site_mode().get("KeepRunning") is True and site_mode().get("BlockTrackers") == "off",
      "WA4: refresh (package upgrade) keeps Keep Running and Block Trackers (%s, %s)" % (out, site_mode()))
open(SHARE + "/Template.stamp", "w").write(STAMP + "\n")
run("refresh")
rc, out = run("remove", s1)
check(rc == 0 and ids() == [], "WA4: section 11 cleaned up (%s)" % out)

# ---- 12. WA6 (291b): icons -- a chosen picture from the icon inbox, or the site's own icon from the app's data container (drawn by the app's
# own engine); root only checks each PNG header and copies the bytes (it never decodes a picture), registers the app again; "site-auto"
# (SpringBoard's own ask) never replaces a chosen picture; a refresh keeps the icon and where it came from -------------------------------------
def png(side, colour=b"\x10\x20\x30"):
    raw = b"".join(b"\x00" + colour * side for _ in range(side))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", side, side, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")
write_test()
i1 = run("add", "https://en.wikipedia.org", "Wikipedia")[1].split()[-1]
bi = os.path.join(APPS, i1 + ".app")
ICONS = {167: "WebAppIcon83.5x83.5@2x~ipad.png", 152: "WebAppIcon76x76@2x~ipad.png", 120: "WebAppIcon60x60@2x.png"}
INBOXD = "/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock/webapp-icons"
def inbox(hexid, colour=b"\x10\x20\x30", sizes=None, skip=(), raw=None):
    os.makedirs(r(INBOXD), exist_ok=True)
    for s_ in (167, 152, 120):
        if s_ in skip:
            continue
        n = r(INBOXD) + "/" + hexid + (".png" if s_ == 167 else "-%d.png" % s_)
        open(n, "wb").write((raw or {}).get(s_) or png((sizes or {}).get(s_, s_), colour))
    return INBOXD + "/" + hexid + ".png"
def bundle_icons():
    return {s_: open(os.path.join(bi, f), "rb").read() for s_, f in ICONS.items()}
def origin():
    try:
        return open(os.path.join(bi, "WebAppIcon.from")).read().strip()
    except FileNotFoundError:
        return None
letter = bundle_icons()
check(origin() is None, "WA6: a new app has the letter icon (no origin file)")
n0 = len(log_of("uicache.log"))
rc, out = run("icon", i1, inbox("a" * 32))
check(rc == 0 and out == "ok" and bundle_icons() == {s_: png(s_) for s_ in ICONS} and origin() == "picture" and not os.listdir(r(INBOXD))
      and ("-p " + bi) in log_of("uicache.log")[n0:], "WA6: a chosen picture: its three sizes' bytes in the bundle, origin 'picture', inbox emptied, registered again (%s)" % out)
chosen = bundle_icons()
for p_, what, want in [(inbox("b" * 32, sizes={152: 150}), "a picture of the wrong size", "can't be used as an icon"),
                       (inbox("c" * 32, raw={167: b"GIF89a" + b"\x00" * 200}), "not a PNG", "can't be used as an icon"),
                       (inbox("d" * 32, skip=(120,)), "a size missing", "missing"),
                       ("/var/mobile/Library/Caches/x/" + "e" * 32 + ".png", "a picture outside the icon inbox", "isn't a picture for a web app")]:
    rc, out = run("icon", i1, p_)
    check(rc == 1 and want in out and bundle_icons() == chosen and origin() == "picture", "WA6: refused, icon unchanged: %s (%s)" % (what, out))
lnk = inbox("f" * 32)
os.remove(r(lnk)); os.symlink(os.path.join(bi, ICONS[167]), r(lnk))
rc, out = run("icon", i1, lnk)
check(rc == 1 and bundle_icons() == chosen, "WA6: refused: a link in the inbox (%s)" % out)
shutil.rmtree(r(INBOXD))
rc, out = run("icon", i1, "site")
check(rc == 1 and "hasn't fetched" in out and bundle_icons() == chosen, "WA6: the site's icon before the app fetched it: said so (%s)" % out)
box = plant_leftovers(i1)[0]
os.makedirs(box + "/Library/Caches")
TRY = box + "/Library/Caches/msbd-site-icon.try"   # (the app looked for its icon and found none: it looks again after a day)
open(TRY, "w").close()
rc, out = run("icon", i1, "site")
check(rc == 1 and "Open it once" in out and not os.path.exists(TRY) and bundle_icons() == chosen, "the app found no icon today, the user asks for it: opened once, it looks again (%s)" % out)
check('"msbd-site-icon.try"' in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../webapps/cookies/msbd-webapps.cfg.js")).read(), "  ... (that mark is the one the app's start-up script writes)")
for s_ in ICONS:
    open(box + "/Library/Caches/msbd-site-icon-%d.png" % s_, "wb").write(png(s_, b"\x90\x80\x70"))
n0 = len(log_of("uicache.log"))
rc, out = run("icon", i1, "site-auto")
check(rc == 0 and out == "ok kept (a picture you chose)" and bundle_icons() == chosen and len(log_of("uicache.log")) == n0,
      "WA6: SpringBoard's own ask never replaces a chosen picture (%s)" % out)
rc, out = run("icon", i1, "site")
check(rc == 0 and out == "ok" and bundle_icons() == {s_: png(s_, b"\x90\x80\x70") for s_ in ICONS} and origin() == "site",
      "WA6: Use the Website's Icon: the site's three pictures in, origin 'site' (%s)" % out)
n0 = len(log_of("uicache.log"))
rc, out = run("icon", i1, "site-auto")
check(rc == 0 and out == "ok unchanged" and len(log_of("uicache.log")) == n0, "WA6: the same site icon again: nothing written, not registered again (%s)" % out)
open(box + "/Library/Caches/msbd-site-icon-120.png", "wb").write(png(121))
for s_ in ICONS:
    if s_ != 120:
        open(box + "/Library/Caches/msbd-site-icon-%d.png" % s_, "wb").write(png(s_, b"\x01\x02\x03"))
rc, out = run("icon", i1, "site-auto")
check(rc == 1 and bundle_icons() == {s_: png(s_, b"\x90\x80\x70") for s_ in ICONS}, "WA6: a site picture of a wrong size: nothing of it put in (%s)" % out)
for s_ in ICONS:
    os.remove(box + "/Library/Caches/msbd-site-icon-%d.png" % s_)
open(TRY, "w").close()
rc, out = run("icon", i1, "site-auto")
check(rc == 1 and os.path.exists(TRY), "the app found no icon today, SpringBoard asks by itself: the app goes on looking once a day (%s)" % out)
os.remove(TRY)
open(SHARE + "/Template.stamp", "w").write("feedfacecafe0291\n")
rc, out = run("refresh")
check(rc == 0 and out == "ok 1 rebuilt, 0 failed" and bundle_icons() == {s_: png(s_, b"\x90\x80\x70") for s_ in ICONS} and origin() == "site",
      "WA6: a package upgrade (refresh) keeps the icon and where it came from (%s)" % out)
open(SHARE + "/Template.stamp", "w").write(STAMP + "\n")
# 291d (F-A): a RUNNING app is never registered again (on iPadOS 15 and 16 FrontBoard force-quits it): the pictures go in with the pending
# mark, the answer is "ok later", and "pending" (SpringBoard's ask once the app has ended) registers it, never while a process of the app runs.
# The running app is a real process whose executable is inside the bundle (the .sh's stand-in program), found as on the iPad (realpath +
# proc_pidpath).
# 291e (NF-1): after each registration with a new icon the tool tells SpringBoard (kMSBDWebAppIconShownName, its state the app's id), never while
# the app runs. Read here through this test's own registration (libnotify by ctypes: a name's state lives while someone holds it, as SpringBoard
# does); a host whose notifyd does not answer (a runner's macOS userland) skips these checks, said so.
import ctypes
SHOWN = os.environb.get(b"MSBDWA_SHOWN", b"com.besiktasliseba.msbd.webapp.iconshown")   # (test-webapptool.sh: a name of the run's own)
try:
    _ny = ctypes.CDLL("/usr/lib/system/libsystem_notify.dylib")
except OSError:
    _ny = None
def nreg(name):
    t = ctypes.c_int(0)
    if not _ny or _ny.notify_register_check(name, ctypes.byref(t)) != 0:
        return None
    c = ctypes.c_int(0)
    _ny.notify_check(t, ctypes.byref(c))   # (the first check after a registration is always "posted")
    return t.value
def nread(t):   # (posted since the last read, the name's state)
    c, v = ctypes.c_int(0), ctypes.c_uint64(0)
    _ny.notify_check(t, ctypes.byref(c))
    _ny.notify_get_state(t, ctypes.byref(v))
    return c.value, v.value
_probe = b"com.besiktasliseba.msbd.test.%d" % os.getpid()
_pt, _ps = nreg(_probe), nreg(_probe)
NOTE = None
if _pt is not None and _ps is not None:
    _ny.notify_set_state(_ps, ctypes.c_uint64(7))
    _ny.notify_post(_probe)
    time.sleep(0.2)
    if nread(_pt) == (1, 7):
        NOTE = nreg(SHOWN)
    _ny.notify_cancel(_pt); _ny.notify_cancel(_ps)
if NOTE is None:
    print("SKIP  291e: this host's notifyd does not answer: the tool's note to SpringBoard not read here")
ID1 = int(i1[-16:], 16)
def shown(expect, what):   # expect: the id the note must name now, or None: no note since the last read
    if NOTE is None:
        return
    time.sleep(0.2)
    posted, v = nread(NOTE)
    check((posted == 1 and v == expect) if expect is not None else posted == 0, "291e: %s (posted %d, state %x)" % (what, posted, v))
PENDING = os.path.join(bi, "WebAppIcon.pending")
stand = os.path.join(bi, "msbd-test-running")
shutil.copy(os.path.join(W, "running"), stand)
proc = subprocess.Popen([stand])
time.sleep(0.3)
check(proc.poll() is None, "291d: the stand-in process runs from inside the bundle")
try:
    for s_ in ICONS:
        open(box + "/Library/Caches/msbd-site-icon-%d.png" % s_, "wb").write(png(s_, b"\x44\x55\x66"))
    n0 = len(log_of("uicache.log"))
    rc, out = run("icon", i1, "site-auto")
    check(rc == 0 and out == "ok later (the web app is running)" and bundle_icons() == {s_: png(s_, b"\x44\x55\x66") for s_ in ICONS} and origin() == "site"
          and os.path.exists(PENDING) and len(log_of("uicache.log")) == n0,
          "291d: the app running: the site's pictures in, the pending mark, NOT registered (%s)" % out)
    rc, out = run("icon", i1, inbox("9" * 32))
    check(rc == 0 and out == "ok later (the web app is running)" and bundle_icons() == {s_: png(s_) for s_ in ICONS} and origin() == "picture"
          and not os.listdir(r(INBOXD)) and os.path.exists(PENDING) and len(log_of("uicache.log")) == n0,
          "291d: a chosen picture while the app runs: in, inbox emptied, NOT registered (%s)" % out)
    t0 = time.time()
    rc, out = run("icon", i1, "pending")
    check(rc == 0 and out == "ok later (the web app is running)" and time.time() - t0 >= 2.5 and os.path.exists(PENDING) and len(log_of("uicache.log")) == n0,
          "291d: 'pending' while the app still runs (3 s given to end): NOT registered, the mark kept (%s)" % out)
finally:
    proc.kill()
    proc.wait()
shown(None, "the app running (ok later, three times): SpringBoard not told")
os.remove(stand)
rc, out = run("icon", i1, "pending")
check(rc == 0 and out == "ok" and ("-p " + bi) in log_of("uicache.log")[n0:] and not os.path.exists(PENDING) and bundle_icons() == {s_: png(s_) for s_ in ICONS},
      "291d: 'pending' once the app has ended: registered, the mark gone (%s)" % out)
shown(ID1, "'pending' registered after the app's end: SpringBoard told with the app's id")
n0 = len(log_of("uicache.log"))
rc, out = run("icon", i1, "pending")
check(rc == 0 and out == "ok unchanged" and len(log_of("uicache.log")) == n0, "291d: 'pending' with nothing pending: nothing done (%s)" % out)
shown(None, "'pending' with nothing pending: SpringBoard not told")
rc, out = run("icon", i1, "site")
check(rc == 0 and out == "ok" and ("-p " + bi) in log_of("uicache.log")[n0:] and not os.path.exists(PENDING) and origin() == "site",
      "291d: the app not running: put in and registered at once, as before (%s)" % out)
shown(ID1, "registered at once (not running): SpringBoard told with the app's id")
rc, out = run("icon", "local.webapp.0123456789abcdef", "site")
check(rc == 1 and "isn't on this iPad" in out, "WA6: an id that isn't one of the record's: refused (%s)" % out)
run("uninstall-all")

# ---- 13. 314 (review 311 S3): the download takes the pinned file's bytes only. A 200 that says another length is refused before a byte is
# kept; a stream without a length that goes past the pin is cut there and its part deleted; a 206 must name the pinned size ("/*" starts over);
# at most 5 redirects; a part longer than the pin is deleted before the room check (it could hold the very room the check asks for) ------------
run("uninstall-all"); write_test()
write_test(url=URL.replace("/e.tipa", "/big/e.tipa"))
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "isn't the expected file" in out and not os.path.exists(PART) and ids() == [], "314 S3: a 200 that says a longer file: refused, nothing kept (%s)" % out)
write_test(url=URL.replace("/e.tipa", "/nolen/e.tipa"))
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "larger than" in out and not os.path.exists(PART) and ids() == [], "314 S3: a stream without a length past the pin: cut, its part deleted (%s)" % out)
os.makedirs(os.path.dirname(PART), exist_ok=True)
open(PART, "wb").write(b"x" * (SIZE + 10))
write_test(freeBytes=UNPACKED)
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "free storage" in out and not os.path.exists(PART) and len(http_lines()) == n0,
      "314 S3: a part longer than the pin is deleted even when the room is short (it never stays for good) (%s)" % out)
os.makedirs(os.path.dirname(PART), exist_ok=True)
open(PART, "wb").write(open(TIPA, "rb").read()[:200000])
write_test(url=URL.replace("/e.tipa", "/star/e.tipa"))
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
h = http_lines()[n0:]
check(rc == 0 and any(l.startswith("/star/e.tipa range=bytes=200000- status=206") for l in h) and any(l.startswith("/star/e.tipa range=- status=200") for l in h),
      "314 S3: a 206 that does not name the pinned size: not appended, started over (%s %s)" % (out, h))
run("uninstall-all"); write_test()
write_test(url=URL.replace("/e.tipa", "/gz/e.tipa"))
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
# (CFNetwork already reports no length for a compressed answer -- measured on the Mac: a copy without main.m's own Content-Encoding rule
# passes this too -- so this guards the outcome, not that rule; the rule stays for a CFNetwork that reports the encoded length)
check(rc == 0 and out.startswith("ok local.webapp."), "314 S3: a gzip-encoded answer (its stated length the encoded size): taken by its decoded bytes (%s)" % out)
run("uninstall-all"); write_test()
write_test(url=URL.replace("/e.tipa", "/loop/8/e.tipa"))
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 1 and "too many" in out and ids() == [], "314 S3: 8 redirects: refused (%s)" % out)
write_test(url=URL.replace("/e.tipa", "/loop/3/e.tipa"))
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 0 and out.startswith("ok local.webapp."), "314 S3: 3 redirects (GitHub's release link uses 1): the app is made (%s)" % out)
I13 = out.split()[1] if rc == 0 else "local.webapp.cccccccccccccccc"

# ---- 14. 314 (review 311 S4): root reads and writes in mobile's folders without following a link and without waiting on a FIFO. A container's
# metadata file that is a FIFO (any mobile process can make one) never hangs the tool (it holds the one lock: Settings and the package's removal
# would wait for good); a site icon read through a linked Library folder, a chosen picture through a linked inbox, and the landscape icon
# cache through a linked Caches folder are refused, the files behind the links untouched -------------------------------------------------------
def run_t(secs, *args):
    env = dict(os.environ, MSBDWA_TEST_ROOT=T)
    try:
        p = subprocess.run([BIN] + list(args), env=env, capture_output=True, text=True, timeout=secs)
    except subprocess.TimeoutExpired:
        return None, "timeout (%d s)" % secs
    return p.returncode, (p.stdout or "").strip().splitlines()[-1] if (p.stdout or "").strip() else ""
box13 = plant_leftovers(I13)[0]
fifo_c = r("/var/mobile/Containers/Data/Application/%s" % str(uuid.uuid4()).upper())
os.makedirs(fifo_c)
os.mkfifo(fifo_c + "/.com.apple.mobile_container_manager.metadata.plist")
rc, out = run_t(20, "icon", I13, "site")
check(rc == 1 and "hasn't fetched" in out, "314 S4: a FIFO as another container's metadata: no hang, the answer comes (%s)" % out)
other = os.path.join(W, "elsewhere-lib")
os.makedirs(other + "/Caches")
for s_ in (167, 152, 120):
    open(other + "/Caches/msbd-site-icon-%d.png" % s_, "wb").write(png(s_, b"\x0a\x0b\x0c"))
shutil.rmtree(box13 + "/Library", ignore_errors=True)
os.symlink(other, box13 + "/Library")
before13 = {s_: open(os.path.join(APPS, I13 + ".app", f), "rb").read() for s_, f in ICONS.items()}
rc, out = run_t(20, "icon", I13, "site")
after13 = {s_: open(os.path.join(APPS, I13 + ".app", f), "rb").read() for s_, f in ICONS.items()}
check(rc == 1 and after13 == before13, "314 S4: the site's icon through a linked Library folder: refused, icon unchanged (%s)" % out)
os.remove(box13 + "/Library")
inbox_other = os.path.join(W, "elsewhere-inbox")
os.makedirs(inbox_other)
for s_ in (167, 152, 120):
    open(inbox_other + "/" + "7" * 32 + (".png" if s_ == 167 else "-%d.png" % s_), "wb").write(png(s_, b"\x0d\x0e\x0f"))
shutil.rmtree(r(INBOXD), ignore_errors=True)
os.makedirs(os.path.dirname(r(INBOXD)), exist_ok=True)
os.symlink(inbox_other, r(INBOXD))
rc, out = run_t(20, "icon", I13, INBOXD + "/" + "7" * 32 + ".png")
after13b = {s_: open(os.path.join(APPS, I13 + ".app", f), "rb").read() for s_, f in ICONS.items()}
check(rc == 1 and after13b == before13 and len(os.listdir(inbox_other)) == 3, "314 S4: a chosen picture through a linked inbox: refused, nothing read or deleted there (%s)" % out)
os.remove(r(INBOXD))
caches = r("/var/mobile/Library/Caches")
caches_other = os.path.join(W, "elsewhere-caches")
shutil.copytree(caches, caches_other, symlinks=True)
with open(caches_other + "/com.besiktasliseba.macsettings.landscapeicons.plist", "wb") as f:
    plistlib.dump({I13: {"x": 1}, "com.apple.Maps": {"x": 2}}, f)
shutil.rmtree(caches)
os.symlink(caches_other, caches)
rc, out = run_t(60, "remove", I13)
kept = plist(caches_other + "/com.besiktasliseba.macsettings.landscapeicons.plist")
check(rc == 0 and I13 in kept and os.path.isdir(caches_other + "/Snapshots/" + I13),
      "314 S4: a linked Caches folder: the icon cache and snapshots behind it untouched (%s, keys %s)" % (out, sorted(kept)))
os.remove(caches)
shutil.copytree(caches_other, caches, symlinks=True)
shutil.rmtree(fifo_c)

# ---- 15. 314 (review 311 S5): each request's answer in a file of its own (a second request's answer never replaces the first one's before
# Settings read it: an add then said "the helper did not answer" and a second tap made a second app) ---------------------------------------
ridA, ridB = "a" * 32, "b" * 32
rc, outA = run("--rid", ridA, "list")
rc2, outB = run("--rid", ridB, "probe")
def answer_of(rid):
    p = r("/var/jb/var/lib/sshtoggled-engines/webapp-answer-" + rid)
    return open(p).read().splitlines() if os.path.exists(p) else []
check(answer_of(ridA)[:1] == [ridA] and answer_of(ridA)[1:2] == [outA] and answer_of(ridB)[:1] == [ridB] and answer_of(ridB)[1:2] == [outB],
      "314 S5: two requests' answers side by side, each in its own file (%s / %s)" % (answer_of(ridA), answer_of(ridB)))
old = r("/var/jb/var/lib/sshtoggled-engines/webapp-answer-" + "c" * 32)
open(old, "w").write("c" * 32 + "\nok\n")
os.utime(old, (time.time() - 3600, time.time() - 3600))
run("--rid", "d" * 32, "list")
check(not os.path.exists(old) and answer_of(ridA) != [], "314 S5: an answer older than 10 minutes is cleared by the next one, newer ones stay")
run("uninstall-all")
left = [n for n in os.listdir(r("/var/jb/var/lib/sshtoggled-engines")) if n.startswith("webapp-answer")] if os.path.isdir(r("/var/jb/var/lib/sshtoggled-engines")) else []
check(left == [], "314 S5: uninstall-all leaves no answer file (%s)" % left)
write_test()
# ---- 16. 307: Rename -- the record's name, the app's and its helper's Info.plist names, both executables signed again on copies put in place by
# swaps (a running app keeps its files), registered again at once; while the app runs (291d) the pending mark and "ok later" instead, registered
# by SpringBoard's "pending" once it has ended; its id, place, address, settings, icon and data kept; refusals; any failure puts everything back;
# a refresh keeps the new name ------------------------------------------------------------------------------------------------------------------
write_test()
n1 = run("add", "https://en.wikipedia.org", "Wikipedia")[1].split()[-1]
n2 = run("add", "https://www.bbc.co.uk/news", "BBC News")[1].split()[-1]
bn = os.path.join(APPS, n1 + ".app")
HXN = bn + "/PlugIns/Reynard Helper.appex"
exen, hexen = os.path.join(bn, "WebApp-" + n1[len("local.webapp."):]), os.path.join(HXN, "WebApp-" + n1[len("local.webapp."):] + " Helper")
def names(appid=None):
    b = os.path.join(APPS, (appid or n1) + ".app")
    i, h = plist(b + "/Info.plist"), plist(b + "/PlugIns/Reynard Helper.appex/Info.plist")
    return (entry_of(appid or n1)["name"], i.get("CFBundleName"), i.get("CFBundleDisplayName"), h.get("CFBundleName"), h.get("CFBundleDisplayName"))
def named(n):
    return (n, n, n, n + " Helper", n + " Helper")
def kept_of(appid):   # (everything of the app but its name: the record entry's other keys, the Info.plists' other keys, the icon files, the link)
    b = os.path.join(APPS, appid + ".app")
    e = {k: v for k, v in entry_of(appid).items() if k != "name"}
    i = {k: v for k, v in plist(b + "/Info.plist").items() if k not in ("CFBundleName", "CFBundleDisplayName")}
    h = {k: v for k, v in plist(b + "/PlugIns/Reynard Helper.appex/Info.plist").items() if k not in ("CFBundleName", "CFBundleDisplayName")}
    return e, i, h, {f: sha(os.path.join(b, f)) for f in ICONS.values()}, os.readlink(b + "/Frameworks")
check(names() == named("Wikipedia"), "307: a new app's names (%s)" % (names(),))
run("set", n1, "keepRunning", "on")
data = plant_leftovers(n1)
kept0, other0 = kept_of(n1), (names(n2), kept_of(n2))
ino_a, ino_h = os.stat(exen).st_ino, os.stat(hexen).st_ino
n0, u0 = len(log_of("ldid.log")), len(log_of("uicache.log"))
if NOTE is not None:
    nread(NOTE)
ID_N1 = int(n1[-16:], 16)
rc, out = run("rename", n1, "Wiki \U0001F600")
check(rc == 0 and out == "ok" and names() == named("Wiki \U0001F600"), "307: renamed: the record, the app's and the helper's Info.plist names (%s, %s)" % (out, names()))
check(kept_of(n1) == kept0 and os.path.isdir(bn) and all(os.path.exists(p) for p in data) and ids() == [n1, n2],
      "307: renamed: its id, place, address, settings, icons, engine link, data and place in the list kept")
check((names(n2), kept_of(n2)) == other0, "307: renamed: the other web app untouched")
lg = log_of("ldid.log")[n0:]
check(os.stat(exen).st_ino != ino_a and os.stat(hexen).st_ino != ino_h and any(l.endswith(exen + ".new") and ("-I" + n1) in l for l in lg)
      and any(l.endswith(hexen + ".new") and ("-I" + n1 + ".Helper") in l for l in lg) and not os.path.exists(exen + ".new") and not os.path.exists(hexen + ".new"),
      "307: both executables signed again on copies, put in place by swaps, nothing left over (%s)" % lg)
check(plist(os.path.join(W, "ents", os.path.basename(exen) + ".new.plist")).get("application-identifier") == n1
      and plist(os.path.join(W, "ents", os.path.basename(hexen) + ".new.plist")).get("application-identifier") == n1 + ".Helper",
      "307: each signed with its own entitlements")
check(log_of("uicache.log")[u0:] == ["-p " + bn], "307: registered again at once, on its one path (%s)" % log_of("uicache.log")[u0:])
shown(ID_N1, "a rename registered: SpringBoard told with the app's id (its labels follow)")
n0, u0 = len(log_of("ldid.log")), len(log_of("uicache.log"))
rc, out = run("rename", n1, "Wiki \U0001F600")
check(rc == 0 and out == "ok unchanged" and len(log_of("ldid.log")) == n0 and len(log_of("uicache.log")) == u0, "307: the same name again: nothing signed or registered (%s)" % out)
shown(None, "the same name again: SpringBoard not told")
n65 = "n" * 65
for args, what, want in [((n1, ""), "an empty name", "Type a name"), ((n1, "   "), "only spaces", "Type a name"), ((n1, n65), "65 characters", "64 characters"),
                         ((n1, "a\nb"), "two lines", "one line"), ((n1, "a\tb"), "a tab", "one line")]:
    rc, out = run("rename", *args)
    check(rc == 1 and want in out and names() == named("Wiki \U0001F600") and len(log_of("ldid.log")) == n0, "307: refused, nothing changed: %s (%s)" % (what, out))
rc, out = run("rename", n1, "n" * 64)
check(rc == 0 and out == "ok" and names() == named("n" * 64), "307: 64 characters taken (%s)" % out)
rc, out = run("rename", "local.webapp.ffffffffffffffff", "X")
check(rc == 1 and "isn't on this iPad" in out, "307: an id that isn't in the record: refused (%s)" % out)
rc, out = run("rename", "com.apple.mobilesafari", "X")
check(rc == 1 and "isn't a web app" in out, "307: another app's id: refused (%s)" % out)
rc, out = run("rename", n1)
check(rc == 1 and names() == named("n" * 64), "307: no name given: refused (%s)" % out)
# (failures: signing refused; the second swap failing after the first was done -- each puts the record, both Info.plists and both executables back)
before = (names(), os.stat(exen).st_ino, os.stat(hexen).st_ino, sha(bn + "/Info.plist"), sha(HXN + "/Info.plist"))
open(os.path.join(W, "ldid.rc"), "w").write("1")
rc, out = run("rename", n1, "Signing Fails")
os.remove(os.path.join(W, "ldid.rc"))
check(rc == 1 and "can't be changed" in out and (names(), os.stat(exen).st_ino, os.stat(hexen).st_ino, sha(bn + "/Info.plist"), sha(HXN + "/Info.plist")) == before
      and not os.path.exists(exen + ".new") and not os.path.exists(hexen + ".new"), "307: a signing failure puts everything back (%s, %s)" % (out, names()))
# (the executables told apart by their inodes: a swap moves the files, so the app's old one is back in its place only if it was swapped back)
write_test(renameHelperSwapFails=True)
rc, out = run("rename", n1, "Swap Fails")
write_test()
check(rc == 1 and "can't be changed" in out and (names(), os.stat(exen).st_ino, os.stat(hexen).st_ino, sha(bn + "/Info.plist"), sha(HXN + "/Info.plist")) == before
      and not os.path.exists(exen + ".new") and not os.path.exists(hexen + ".new"),
      "307: the helper's swap failing after the app's: the app's old executable swapped back, everything as it was (%s, %s)" % (out, names()))
# (291d, F-A: the app running -- never registered again while it runs: the names in, the pending mark, "ok later"; "pending" after its end)
PENDN = os.path.join(bn, "WebAppIcon.pending")
standn = os.path.join(bn, "msbd-test-running")
shutil.copy(os.path.join(W, "running"), standn)
procn = subprocess.Popen([standn])
time.sleep(0.3)
try:
    n0, u0 = len(log_of("ldid.log")), len(log_of("uicache.log"))
    if NOTE is not None:
        nread(NOTE)
    rc, out = run("rename", n1, "Wikipedia (EN)")
    check(rc == 0 and out == "ok later (the web app is running)" and names() == named("Wikipedia (EN)") and os.path.exists(PENDN)
          and len(log_of("uicache.log")) == u0 and len(log_of("ldid.log")) == n0 + 2,
          "307: the app running: renamed and signed, the pending mark, NOT registered (%s)" % out)
    rc, out = run("icon", n1, "pending")
    check(rc == 0 and out == "ok later (the web app is running)" and os.path.exists(PENDN) and len(log_of("uicache.log")) == u0,
          "307: SpringBoard's 'pending' while it still runs: NOT registered (%s)" % out)
finally:
    procn.kill()
    procn.wait()
shown(None, "a rename of a running app: SpringBoard not told")
os.remove(standn)
rc, out = run("icon", n1, "pending")
check(rc == 0 and out == "ok" and log_of("uicache.log")[u0:] == ["-p " + bn] and not os.path.exists(PENDN) and names() == named("Wikipedia (EN)"),
      "307: 'pending' once the app has ended: registered with its new name, the mark gone (%s)" % out)
shown(ID_N1, "the renamed app registered after its end: SpringBoard told")
# (the running processes ARE the app's own executable and its helper's -- the files a rename swaps out. A process whose executable file was
#  deleted has no path any more (proc_pidpath ENOENT, a Mac check on 17 Dec), so the tool would no longer see it: the old executables stay in
#  the bundle (<exe>.old-N) until the app has ended, and go when it is registered)
def kept_old():
    return (sorted(f for f in os.listdir(bn) if f.startswith(os.path.basename(exen) + ".old")),
            sorted(f for f in os.listdir(HXN) if f.startswith(os.path.basename(hexen) + ".old")))
for f in (exen, hexen):
    os.remove(f)
    shutil.copy(os.path.join(W, "running"), f)
    os.chmod(f, 0o755)
pexe, phx = subprocess.Popen([exen]), subprocess.Popen([hexen])
time.sleep(0.3)
try:
    u0 = len(log_of("uicache.log"))
    rc, out = run("rename", n1, "Cat Pages")
    check(rc == 0 and out == "ok later (the web app is running)" and os.path.exists(PENDN) and len(log_of("uicache.log")) == u0
          and kept_old() == ([os.path.basename(exen) + ".old-1"], [os.path.basename(hexen) + ".old-1"]),
          "307: its own executables running: seen across the swap, NOT registered, the old executables kept (%s, %s)" % (out, kept_old()))
    rc, out = run("rename", n1, "Cat Facts")
    check(rc == 0 and out == "ok later (the web app is running)" and len(log_of("uicache.log")) == u0 and names() == named("Cat Facts")
          and [len(k) for k in kept_old()] == [2, 2], "307: renamed again while it still runs: still seen, each old executable kept (%s, %s)" % (out, kept_old()))
    rc, out = run("icon", n1, "pending")
    check(rc == 0 and out == "ok later (the web app is running)" and len(log_of("uicache.log")) == u0,
          "307: SpringBoard's 'pending' while its own executables run: still seen after the swaps, NOT registered (%s)" % out)
finally:
    for p in (pexe, phx):
        p.kill()
        p.wait()
rc, out = run("icon", n1, "pending")
check(rc == 0 and out == "ok" and log_of("uicache.log")[u0:] == ["-p " + bn] and not os.path.exists(PENDN) and kept_old() == ([], []),
      "307: 'pending' once it has ended: registered, the kept old executables gone (%s, %s)" % (out, kept_old()))
open(exen + ".old-7", "w").write("left\n")
rc, out = run("rename", n1, "Wikipedia (EN)")
check(rc == 0 and out == "ok" and kept_old() == ([], []) and names() == named("Wikipedia (EN)"),
      "307: a rename of an app that does not run: a kept old executable left behind goes too (%s, %s)" % (out, kept_old()))
open(SHARE + "/Template.stamp", "w").write("feedfacecafe0307\n")
rc, out = run("refresh")
check(rc == 0 and out == "ok 2 rebuilt, 0 failed" and names() == named("Wikipedia (EN)") and names(n2) == named("BBC News"),
      "307: a package upgrade (refresh) keeps the new name (%s, %s)" % (out, names()))
open(SHARE + "/Template.stamp", "w").write(STAMP + "\n")
run("uninstall-all")

# ---- 17. 334 (323-F3): an update that moves the pin (1.9.0 -> 1.9.0.1: Reynard 0.22.1 -> 0.25.1). The postinst's refresh rebuilds every web app
# for the new engine at once; the root helper's start, which the postinst runs right after it (reconcile-start), then gets that engine by itself
# -- a Reynard of exactly the pinned version copied first, else the download checked against the pin --, so no web app needs Download Again.
# The earlier pin's engine stays until the new one is ready; the apps' data stays; Settings' own look (reconcile) never downloads.
OLDTAG = PREV if PREV != TAG else "0.21.0"
OLDENG = ENG + "/" + OLDTAG
def before_update(apps, stamp, refresh=run):
    # (an iPad still on the earlier pin: its engine in engine/<OLDTAG>, every app linked to it, that pin's state; then the update's new template)
    if os.path.isdir(OWN):
        os.rename(OWN, OLDENG)
    for a in apps:
        fw = os.path.join(APPS, a + ".app", "Frameworks")
        os.remove(fw)
        os.symlink("/var/jb/var/lib/macstatusbaranddock/engine/" + OLDTAG, fw)
    with open(STATE, "wb") as f:
        plistlib.dump({"phase": "ready", "tag": OLDTAG, "source": "own", "bytes": 0, "total": 0, "error": "", "at": time.time(), "pid": 1}, f)
    open(SHARE + "/Template.stamp", "w").write(stamp + "\n")
    return refresh("refresh")
def links_of(apps):
    return [os.readlink(os.path.join(APPS, a + ".app", "Frameworks")) for a in apps]
write_test()
P1 = run("add", "https://en.wikipedia.org", "Wikipedia")[1].split()[-1]
P2 = run("--rid", "e" * 32, "add", "https://example.com", "Example")[1].split()[-1]
PA = [P1, P2]
pdata = plant_leftovers(P1) + plant_leftovers(P2)
rc, out = before_update(PA, "0334000000000001")
check(rc == 0 and out == "ok 2 rebuilt, 0 failed" and not os.path.exists(OWN) and os.path.isdir(OLDENG) and links_of(PA) == ["/var/jb/var/lib/macstatusbaranddock/engine/" + TAG] * 2,
      "334: the update's refresh rebuilds both apps for the new pin, the earlier pin's engine still there (%s)" % out)
n0 = len(http_lines())
rc, out = run("reconcile")
check(len(http_lines()) == n0 and not os.path.exists(OWN), "334: Settings' own look (reconcile) never downloads (%s)" % out)
n0 = len(http_lines())
rc, out = run("reconcile-start")
st = plist(STATE) if os.path.exists(STATE) else {}
check(rc == 0 and out.startswith("ok 2 apps, engine own") and len(http_lines()) > n0, "334: the root helper's start right after the update downloads the new engine by itself (%s)" % out)
check_own_engine("334 after the update")
check(not os.path.exists(OLDENG) and links_of(PA) == ["/var/jb/var/lib/macstatusbaranddock/engine/" + TAG] * 2 and st.get("phase") == "ready" and st.get("source") == "own",
      "334: once the new engine is ready the earlier pin's goes, both apps on the new one, the state ready (%s)" % sorted(os.listdir(ENG)))
check(all(os.path.exists(p) for p in pdata) and ids() == PA, "334: the apps' data (containers, preferences) and ids kept across the update")
check(not [n for n in os.listdir(APPS) if n.startswith(".")] and not os.path.exists(PART), "334: nothing half made left, no download part")
n0 = len(http_lines())
rc, out = run("reconcile-start")
check(rc == 0 and len(http_lines()) == n0, "334: the next start with the engine ready downloads nothing (%s)" % out)
# no network at that start: the earlier pin's engine stays, Settings says Download Again; that (or a later start) gets it
rc, out = before_update(PA, "0334000000000002")
write_test(url="http://127.0.0.1:9/e.tipa")
rc, out = run("reconcile-start")
st = plist(STATE) if os.path.exists(STATE) else {}
check(rc == 1 and "missing" in out and os.path.isdir(OLDENG) and not os.path.exists(OWN) and st.get("phase") == "failed" and "connected to the internet" in st.get("error", "")
      and ids() == PA and all(os.path.exists(p) for p in pdata), "334: no network at the start: the earlier pin's engine and the apps kept, the state says why (%s; %s)" % (out, st.get("error")))
rc, out = run("reconcile")
st = plist(STATE) if os.path.exists(STATE) else {}
check(rc == 1 and "Download Again" in st.get("error", ""), "334: Settings' own look then: Download Again (%s)" % st.get("error"))
# a damaged download at the start: deleted, never unpacked, the earlier pin's engine kept
write_test(flipByteAt=1000)
rc, out = run("reconcile-start")
check(rc == 1 and not os.path.exists(PART) and not os.path.exists(OWN) and os.path.isdir(OLDENG), "334: a damaged download at the start: deleted, nothing unpacked, the earlier pin's engine kept (%s)" % out)
write_test()
rc, out = run("engine", "get")
check(rc == 0 and out == "ok own" and os.path.isfile(OWN + "/.complete") and not os.path.exists(OLDENG), "334: Download Again afterwards gets it, the earlier pin's engine then goes (%s)" % out)
# a Reynard of exactly the new pin on the iPad: the start copies it (nothing downloaded)
rc, out = before_update(PA, "0334000000000003")
os.makedirs(RB)
shutil.copytree(os.path.join(W, "reynard-src"), RB + "/Frameworks", symlinks=True, copy_function=shutil.copy2)
reynard_info(TAG)
before = tree_state(os.path.dirname(RB))
n0 = len(http_lines())
rc, out = run("reconcile-start")
check(rc == 0 and out.startswith("ok 2 apps, engine reynard") and len(http_lines()) == n0, "334: Reynard %s on the iPad: the start copies its engine, nothing downloaded (%s)" % (TAG, out))
check_copied_engine("334 at the start")
check(not os.path.exists(OLDENG) and tree_state(os.path.dirname(RB)) == before, "334: the earlier pin's engine gone, Reynard's bundle unchanged")
shutil.rmtree(os.path.dirname(RB))

# ---- 17b. 514b (544 E1): the update on a nearly full iPad. The earlier pin's engine, which no web app can use any more, is often all the room the
# new one lacks: it goes first when the room is short, and only then. `freeMore`: the room the test's iPad has more once no other pin's folder is
# left, from the `freeMoreLate`-th look on (the system may give deleted files' room back late).
NEED = (SIZE + UNPACKED) * 11 // 10
write_test(url="http://127.0.0.1:9/e.tipa")
rc, out = before_update(PA, "0544000000000001")
write_test(freeBytes=NEED - 5000, freeMore=6000)
rc, out = run("reconcile-start")
check(rc == 0 and out.startswith("ok 2 apps, engine own") and not os.path.exists(OLDENG) and all(os.path.exists(p) for p in pdata) and ids() == PA,
      "544 E1: too little room only because of the earlier pin's engine: it goes first, the new one is set up, the apps' data kept (%s)" % out)
check_own_engine("544 E1")
rc, out = before_update(PA, "0544000000000002")
write_test(freeBytes=NEED - 5000, freeMore=6000, freeMoreLate=3)
rc, out = run("reconcile-start")
check(rc == 0 and out.startswith("ok 2 apps, engine own"), "544 E1: the room given back a moment late: waited for (%s)" % out)
rc, out = before_update(PA, "0544000000000003")
write_test(freeBytes=1000000, freeMore=6000)
n0 = len(http_lines())
rc, out = run("reconcile-start")
st = plist(STATE) if os.path.exists(STATE) else {}
check(rc == 1 and not os.path.exists(OLDENG) and len(http_lines()) == n0 and st.get("phase") == "failed" and "free storage" in st.get("error", "") and "has 1 MB" in st.get("error", "")
      and ids() == PA and all(os.path.exists(p) for p in pdata), "544 E1: still too little: nothing downloaded, the state says how much is missing, not that the engine is missing (%s)" % st.get("error"))
rc, out = run("reconcile")
st = plist(STATE) if os.path.exists(STATE) else {}
check(rc == 1 and "free storage" in st.get("error", ""), "544 E1: Settings' own look says it too (%s)" % st.get("error"))
t0 = time.time()
rc, out = run("engine", "get")
check(rc == 1 and "free storage" in out and time.time() - t0 < 3, "544 E1: nothing left to delete: refused at once, no wait (%.1f s, %s)" % (time.time() - t0, out))
write_test(url="http://127.0.0.1:9/e.tipa")
rc, out = run("reconcile-start")
st = plist(STATE) if os.path.exists(STATE) else {}
check(rc == 1 and st.get("phase") == "failed" and "isn't connected to the internet" in st.get("error", ""), "544 E1: no network at the start: the state keeps that reason (%s)" % st.get("error"))
write_test()
rc, out = run("reconcile")
st = plist(STATE) if os.path.exists(STATE) else {}
check(rc == 1 and "Download Again" in st.get("error", ""), "544 E1: storage freed: Settings' own look offers Download Again (%s)" % st.get("error"))
rc, out = run("engine", "get")
check(rc == 0 and os.path.isfile(OWN + "/.complete"), "544 E1: and that gets it (%s)" % out)
# (a Reynard of exactly the new pin and too little room: the same before its copy)
rc, out = before_update(PA, "0544000000000004")
os.makedirs(RB)
shutil.copytree(os.path.join(W, "reynard-src"), RB + "/Frameworks", symlinks=True, copy_function=shutil.copy2)
reynard_info(TAG)
write_test(freeBytes=UNPACKED * 11 // 10 - 5000, freeMore=6000)
n0 = len(http_lines())
rc, out = run("reconcile-start")
check(rc == 0 and out.startswith("ok 2 apps, engine reynard") and len(http_lines()) == n0 and not os.path.exists(OLDENG),
      "544 E1: the same before Reynard's engine is copied (%s)" % out)
shutil.rmtree(os.path.dirname(RB))

# ---- 17c. 514b (544 E2): a web app the update could not rebuild. It is an app layer for the earlier engine: never linked to the new one (it would
# end at its first page, at every start, without a word). The update says so, and Settings' look (SpringBoard asks for the same one when the app is
# tapped) tries again and says why it does not work.
def template_of(a):
    return plist(os.path.join(APPS, a + ".app", "Info.plist"))["MSBDWebApp"]["template"]
NEWLINK, OLDLINK = "/var/jb/var/lib/macstatusbaranddock/engine/" + TAG, "/var/jb/var/lib/macstatusbaranddock/engine/" + OLDTAG
write_test()
open(os.path.join(W, "ldid.not"), "w").write(P2.split(".")[-1])
rc, out = before_update(PA, "0544000000000005")
check(rc == 1 and out.startswith("error: Not every web app could be updated") and "“Example”" in out and "Wikipedia" not in out and links_of(PA) == [NEWLINK, OLDLINK],
      "544 E2: one of two can't be rebuilt: the update says which one, the other is done (%s)" % out)
rc, out = run("reconcile-start")
check(rc == 0 and os.path.isfile(OWN + "/.complete") and not os.path.exists(OLDENG) and links_of(PA) == [NEWLINK, OLDLINK],
      "544 E2: the new engine is set up, the app that was not rebuilt is not linked to it (%s, %s)" % (out, links_of(PA)))
wiki = tree_state(os.path.join(APPS, P1 + ".app"))
rc, out = run("reconcile")
check(rc == 1 and out.startswith("error: Not every web app could be updated") and "“Example”" in out and links_of(PA) == [NEWLINK, OLDLINK] and not [n for n in os.listdir(APPS) if n.startswith(".")],
      "544 E2: Settings' look tries again and says why (%s)" % out)
rc, out = run("engine", "get")
check(rc == 1 and out.startswith("error: Not every web app could be updated"), "544 E2: Download Again too (%s)" % out)
os.remove(os.path.join(W, "ldid.not"))
n0 = len(log_of("uicache.log"))
rc, out = run("reconcile")
check(rc == 0 and links_of(PA) == [NEWLINK, NEWLINK] and template_of(P2) == template_of(P1) == "0544000000000005" and ids() == PA and all(os.path.exists(p) for p in pdata)
      and log_of("uicache.log")[n0:] == ["-p " + os.path.join(APPS, P2 + ".app")], "544 E2: the look after that rebuilds it, registers it, keeps its data (%s, %s)" % (out, log_of("uicache.log")[n0:]))
check(tree_state(os.path.join(APPS, P1 + ".app")) == wiki, "544 E2: the web app that was right all along is not touched")
n0 = len(log_of("uicache.log"))
rc, out = run("reconcile")
check(rc == 0 and log_of("uicache.log")[n0:] == [], "544 E2: nothing to do the next time (%s)" % out)

# ---- 17d. 563: a forced restart soon after the update must not leave a web app without its programs. Its stamp is right then, so nothing would
# rebuild it, and the way out would be to delete it, with its sign-ins: each program is flushed to the disk after ldid, before the old one goes.
rc, out = before_update(PA, "0563000000000001", run_flushes)
progs = [p for a in PA for p in programs(a)]
left = not_kept(progs)
check(rc == 0 and out == "ok 2 rebuilt, 0 failed" and left == [], "563: the update flushes the three programs of each web app after signing them (%s; not: %s)" % (out, left))
first = [f[0] for f in flushes() if os.path.basename(f[0]) in [os.path.basename(p) for p in progs]]
check(len(first) >= 6 and all("/." + PA[0] + ".app.new/" in p or "/." + PA[1] + ".app.new/" in p for p in first), "563: ... before the new web app takes the old one's place (%s)" % first[:1])
run("reconcile-start")
apps_before = [tree_state(os.path.join(APPS, a + ".app")) for a in PA]
rc, out = before_update(PA, "0563000000000002", lambda v: run_flushes(v, fail="/ts_ptrace_jit"))
check(rc == 1 and out.startswith("error: Not every web app could be updated") and "can't be signed. Its sign-ins are kept." in out and [t != "0563000000000001" for t in map(template_of, PA)] == [False, False],
      "563: a program that can't be flushed: the old web app stays, and the update says so (%s)" % out)
same = [k for a, b in zip(PA, apps_before) for k, v in tree_state(os.path.join(APPS, a + ".app")).items() if k != "Frameworks" and v != b.get(k)]
check(same == [] and ids() == PA and all(os.path.exists(p) for p in pdata) and not [n for n in os.listdir(APPS) if n.startswith(".")],
      "563: ... whole, with its data, nothing half made left (changed: %s)" % same[:3])
run("reconcile-start")
rc, out = run_flushes("reconcile")
check(rc == 0 and [template_of(a) for a in PA] == ["0563000000000002"] * 2 and not_kept(progs) == [], "563: the next look rebuilds it, flushed (%s)" % out)
rc, out = run_flushes("rename", P2, "Example two")
check(rc == 0 and not_kept(programs(P2)[:2]) == [], "563: a rename flushes the two programs it signs again (%s; not: %s)" % (out, not_kept(programs(P2)[:2])))
run("uninstall-all")
open(SHARE + "/Template.stamp", "w").write(STAMP + "\n")
write_test()

# ---- 18. 306 (1.9.0.1): sizes, for iPad Storage -- each web app's bundle (its own blocks only: a clone of the template counts there), its data and
# Helper containers (exactly), the engine once (the bundle's Frameworks link never followed); read-only (no record, log or answer written); busy
# (rc 75) while an add or a delete holds the tool's lock ------------------------------------------------------------------------------------------
import fcntl, stat as stat_
def sizes():
    p = subprocess.run([BIN, "sizes"], env=dict(os.environ, MSBDWA_TEST_ROOT=T), capture_output=True, timeout=300)
    try:
        return p.returncode, plistlib.loads(p.stdout)
    except Exception:
        return p.returncode, p.stdout
def du(root):   # (every entry's allocated bytes, links not followed, a hard link once: what the tool counts where nothing is a clone)
    seen = set(); n = os.lstat(root).st_blocks * 512
    for dp, dn, fn in os.walk(root):
        for x in dn + fn:
            st = os.lstat(os.path.join(dp, x))
            if st.st_nlink > 1 and not stat_.S_ISDIR(st.st_mode):
                if (st.st_dev, st.st_ino) in seen:
                    continue
                seen.add((st.st_dev, st.st_ino))
            n += st.st_blocks * 512
    return n
def own_container(kind, ident, nbytes):
    d = r("/var/mobile/Containers/Data/%s/%s" % (kind, str(uuid.uuid4()).upper()))
    os.makedirs(d + "/Library/Caches")
    with open(d + "/.com.apple.mobile_container_manager.metadata.plist", "wb") as f:
        plistlib.dump({"MCMMetadataIdentifier": ident}, f)
    with open(d + "/Library/Caches/blob.bin", "wb") as f:
        f.write(os.urandom(nbytes))
    return d
write_test()
z1 = run("add", "https://en.wikipedia.org", "Wikipedia")[1].split()[-1]
z2 = run("add", "https://example.com", "Example")[1].split()[-1]
zc = {z1: [own_container("Application", z1, 700000), own_container("PluginKitPlugin", z1 + ".Helper", 90000)],
      z2: [own_container("Application", z2, 300000), own_container("PluginKitPlugin", z2 + ".Helper", 20000)]}
os.link(zc[z1][0] + "/Library/Caches/blob.bin", zc[z1][0] + "/Library/blob-link.bin")   # (a hard link: once)
decoy = own_container("Application", "com.example.other", 500000)   # (another app's container: never counted)
rec0, log0 = sha(REC), len(open(r("/var/jb/var/log/msbdwebapp.log")).read()) if os.path.exists(r("/var/jb/var/log/msbdwebapp.log")) else 0
ans0 = os.stat(ANSWER).st_mtime if os.path.exists(ANSWER) else None
rc, out = sizes()
apps = {a["id"]: a for a in out.get("apps", [])} if isinstance(out, dict) else {}
check(rc == 0 and out.get("v") == 1 and out.get("record") is True and set(apps) == {z1, z2} and all(a["complete"] for a in apps.values()),
      "306 sizes: both web apps, complete, version 1 (%s %s)" % (rc, out if not isinstance(out, dict) else sorted(apps)))
for z in (z1, z2):
    want = du(zc[z][0]) + du(zc[z][1])
    check(apps.get(z, {}).get("data") == want and apps[z].get("containers") == 2,
          "306 sizes: %s's Documents & Data = its data container + its Helper's plugin container, exactly (%s vs %s)" % (z, apps.get(z, {}).get("data"), want))
    b = apps.get(z, {}).get("bundle", -1); naive = du(os.path.join(APPS, z + ".app"))
    check(0 < b <= naive, "306 sizes: %s's App Size is at most its bundle's allocated bytes (%s of %s: the template's clones are the template's)" % (z, b, naive))
check(out.get("engineComplete") is True and 0 < out.get("engine", 0) <= du(ENG), "306 sizes: the engine measured once (%s of %s)" % (out.get("engine"), du(ENG)))
check(sha(REC) == rec0 and (len(open(r("/var/jb/var/log/msbdwebapp.log")).read()) if os.path.exists(r("/var/jb/var/log/msbdwebapp.log")) else 0) == log0
      and (os.stat(ANSWER).st_mtime if os.path.exists(ANSWER) else None) == ans0, "306 sizes: read-only (record, log and answer unchanged)")
mine = os.path.join(APPS, z1 + ".app", "grown.bin")
with open(mine, "wb") as f:
    f.write(os.urandom(1048576))
big = os.path.join(OWN, "grown-engine.bin")
with open(big, "wb") as f:
    f.write(os.urandom(2097152))
rc, out2 = sizes()
apps2 = {a["id"]: a for a in out2.get("apps", [])} if isinstance(out2, dict) else {}
grow = apps2.get(z1, {}).get("bundle", 0) - apps[z1]["bundle"]
check(rc == 0 and 0 <= grow - os.lstat(mine).st_blocks * 512 <= 16384 and apps2.get(z2, {}).get("bundle") == apps[z2]["bundle"],
      "306 sizes: a file of the web app's own: its App Size grows by its bytes, the other app's not (%s)" % grow)
check(out2.get("engine", 0) - out["engine"] >= os.lstat(big).st_blocks * 512 and apps2.get(z1, {}).get("bundle", 0) - apps[z1]["bundle"] == grow,
      "306 sizes: the engine grows, no web app's App Size with it (the Frameworks link is never followed)")
os.remove(mine); os.remove(big)
lk = os.open(LIB + "/.webapps.lock", os.O_RDWR | os.O_CREAT, 0o600)
fcntl.flock(lk, fcntl.LOCK_EX)
p_ = subprocess.run([BIN, "sizes"], env=dict(os.environ, MSBDWA_TEST_ROOT=T), capture_output=True, timeout=60)
fcntl.flock(lk, fcntl.LOCK_UN); os.close(lk)
check(p_.returncode == 75 and p_.stdout == b"busy\n", "306 sizes: busy (rc 75) while an add or a delete holds the lock, never waits (%s %r)" % (p_.returncode, p_.stdout[:20]))
rc, out3 = run("sizes", "extra")
check(rc != 0 and not os.path.exists(os.path.join(APPS, "extra")), "306 sizes: only the bare verb measures (%s)" % out3)
run("uninstall-all")
shutil.rmtree(decoy)
rc, out4 = sizes()
check(rc == 0 and isinstance(out4, dict) and out4.get("apps") == [] and out4.get("record") is True and out4.get("engine") == 0,
      "306 sizes: no web apps left (no record): nothing listed, no engine, rc 0 (%s %s)" % (rc, out4))
os.makedirs(LIB, exist_ok=True)
open(REC, "w").write("not a plist")
rc, out5 = sizes()
check(rc == 1 and isinstance(out5, dict) and out5.get("apps") == [] and out5.get("record") is False and open(REC).read() == "not a plist",
      "306 sizes: an unreadable record: nothing listed, rc 1, the record left as it is (%s %s)" % (rc, out5))
os.remove(REC)

# ---- 10. a held build (MSBD_WEBAPPS_SHIPPED 0, review 282 W3): it makes and rebuilds nothing, but deletes what an earlier build made ----------
if HELD:
    def runh(*args):
        p = subprocess.run([HELD] + list(args), env=dict(os.environ, MSBDWA_TEST_ROOT=T), capture_output=True, text=True, timeout=300)
        return p.returncode, (p.stdout or "").strip().splitlines()[-1] if (p.stdout or "").strip() else ""
    write_test()
    a1 = run("add", "https://en.wikipedia.org", "Wikipedia")[1].split()[-1]
    a2 = run("add", "https://example.com", "Example")[1].split()[-1]
    lo = plant_leftovers(a1) + plant_leftovers(a2)
    open(SHARE + "/Template.stamp", "w").write("feedfacefeedface\n")
    rc, out = runh("refresh")
    check(rc == 1 and "isn't part of this version" in out and plist(os.path.join(APPS, a1 + ".app", "Info.plist"))["MSBDWebApp"]["template"] == STAMP,
          "W3 held: refresh refused, nothing rebuilt (%s)" % out)
    open(SHARE + "/Template.stamp", "w").write(STAMP + "\n")
    rc, out = runh("add", "https://example.org", "X")
    check(rc == 1 and "isn't part of this version" in out and ids() == [a1, a2], "W3 held: add refused (%s)" % out)
    rc, out = runh("list")
    check(rc == 0 and out == "ok 2 apps, %d retired" % len(record()["retired"]), "W3 held: list works (%s)" % out)
    rc, out = runh("set", a2, "keepRunning", "on")
    check(rc == 1 and "isn't part of this version" in out and "KeepRunning" not in plist(os.path.join(APPS, a2 + ".app", "Info.plist"))["SiteMode"],
          "WA4 held: a setting refused, nothing written (%s)" % out)
    rc, out = runh("rename", a2, "Renamed")
    check(rc == 1 and "isn't part of this version" in out and plist(os.path.join(APPS, a2 + ".app", "Info.plist"))["CFBundleDisplayName"] == "Example"
          and entry_of(a2)["name"] == "Example", "307 held: a rename refused, nothing written (%s)" % out)
    rc, out = runh("remove", a1)
    check(rc == 0 and out == "ok" and ids() == [a2] and not os.path.exists(os.path.join(APPS, a1 + ".app")), "W3 held: remove works (%s)" % out)
    rc, out = runh("uninstall-all")
    check(rc == 0 and out == "ok 1 web apps deleted" and not webapp_bundles() and not os.path.exists(ENG)
          and not os.path.exists(REC) and not [p for p in lo if os.path.exists(p)], "W3 held: uninstall-all deletes every web app, engine, record, leftovers (%s; engine %s; rec %s; left %s)"
          % (out, sorted(os.listdir(ENG)) if os.path.isdir(ENG) else "gone", os.path.exists(REC), [p for p in lo if os.path.exists(p)][:3]))

print("test-webapptool: %d checks pass, %d fail" % (passes, fails))
sys.exit(1 if fails else 0)
