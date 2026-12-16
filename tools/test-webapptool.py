#!/usr/bin/env python3
# test-webapptool.py -- the flows of tools/test-webapptool.sh against the Mac test build of msbdwebapp (webapps/helper/main.m, MSBDWA_MACTEST):
# every path under a scratch root, the package's real web app share (tools/stage-webapps.py from webapps/applayer), stand-in ldid and uicache
# that log what they are asked, a stand-in engine (made by the .sh: 2 Mach-O, a seal, a pref file, a 3 MB file) served by
# test-webapptool-http.py with Range. Review 270 R1 (engine delivery) and R10 (delete), WA3's tool.
#   test-webapptool.py <msbdwebapp> <test-webengine> <work dir> <webapps/applayer> <stage-webapps.py>
import json, hashlib, os, plistlib, shutil, struct, subprocess, sys, time, uuid, zipfile, zlib

BIN, TWENG, W, APPLAYER, STAGE = sys.argv[1:6]
HELD = sys.argv[6] if len(sys.argv) > 6 else None   # (a build with MSBD_WEBAPPS_SHIPPED 0: section 10)
T = os.path.join(W, "root")
def r(p): return T + p
LIB = r("/var/jb/var/lib/macstatusbaranddock")
SHARE = r("/var/jb/usr/lib/MacStatusBarAndDock/WebApps")
APPS = r("/var/jb/Applications")
ENG = LIB + "/engine"
OWN, OVL = ENG + "/0.22.1", ENG + "/0.22.1-reynard"
REC = LIB + "/webapps.plist"
TESTF = LIB + "/engine-test.plist"
ANSWER = r("/var/jb/var/lib/sshtoggled-engines/webapp-answer")
PART = ENG + "/.partial/0.22.1.tipa"
STATE = ENG + "/state.plist"
ICONCACHE = r("/var/mobile/Library/Caches/com.besiktasliseba.macsettings.landscapeicons.plist")
fails = 0
passes = 0

def check(cond, what):
    global fails, passes
    if cond:
        passes += 1
    else:
        fails += 1
        print("FAIL  " + what)

def run(*args):
    env = dict(os.environ, MSBDWA_TEST_ROOT=T)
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
if [ "$1" = -S ] && [ $# = 2 ]; then codesign -f -s - "$2" 2>/dev/null; exit $?; fi   # (ad hoc, no entitlements: the reuse copy's code)
mkdir -p '%(W)s/ents'
cp "${1#-S}" "%(W)s/ents/$(basename "$3").plist"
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
        ("msbd-webapps.cfg", "GeckoView.framework/Frameworks/msbd-webapps.cfg"))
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
check(lockf.get("APPLAYER_COMMIT") == zipfile.ZipFile(os.path.join(APPLAYER, lockf["APPLAYER_ZIP"])).read("BUILT_COMMIT").decode().strip() == "629af24d3efafa0b1621cf434542584cbd5a6eaa",
      "W1: the app layer is the wa1c-arms build (629af24: wa1c review fixes + wa1d + WA4 + links to the system + the WA1c memory arms, 260hp)")
# WA1c (260h / 260hp): the shipped 0-webapps.js carries the four memory arms the device rows measured (sha256 958ac121)
check(all(l in prefs for l in ('pref("media.rdd-process.enabled", false);', 'pref("media.utility-process.enabled", false);',
                               'pref("image.mem.surfacecache.max_size_kb", 65536);', 'pref("gfx.webrender.compositor.surface-pool-size", 4);',
                               'pref("javascript.options.mem.gc_balanced_heap_limits", true);', 'pref("gfx.font_rendering.wordcache.maxentries", 2000);',
                               'pref("gfx.webrender.picture-tile-width", 512);', 'pref("gfx.webrender.max-shared-surface-size", 1024);')),
      "WA1c: the shipped 0-webapps.js has the memory arms (media in the content process, 64 MB images, slower JS heap growth, smaller word cache and tiles)")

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
check_app(A1, "Wikipedia", "https://en.wikipedia.org/", "/var/jb/var/lib/macstatusbaranddock/engine/0.22.1", "first app")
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
check_app(A2, "BBC News", "https://bbc.co.uk/news", "/var/jb/var/lib/macstatusbaranddock/engine/0.22.1", "second app")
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
check(os.path.isfile(OWN + "/.complete"), "remove: the engine stays while a web app uses it")
check(run("remove", A1)[0] == 1, "remove again: refused (no such app)")
rc, out = run("remove", A2)
check(rc == 0 and not os.path.exists(ENG) and not [p for p in left2 if os.path.exists(p)], "last app removed: the engine and its state are gone too")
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
reynard_info("0.22.1")
before = tree_state(os.path.dirname(RB))
write_test()
os.makedirs(OVL + "/GeckoView.framework")   # (the links-only overlay an earlier test build made: removed)
os.symlink(RB + "/Frameworks/XUL", OVL + "/XUL")
n0 = len(http_lines())
nl = len(log_of("ldid.log"))
rc, out = run("probe")
check(("reynard=" + RB) in out and "(0.22.1)" in out, "probe finds Reynard 0.22.1 (%s)" % out)
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
R1 = out.split()[1] if rc == 0 else "local.webapp.cccccccccccccccc"
check(rc == 0 and len(http_lines()) == n0, "reuse: app made with nothing downloaded (%s)" % out)
check_app(R1, "Wikipedia", "https://en.wikipedia.org/", "/var/jb/var/lib/macstatusbaranddock/engine/0.22.1", "reuse app")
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
check(rc == 0 and "engine reynard" in out and os.readlink(os.path.join(APPS, R1 + ".app", "Frameworks")) == "/var/jb/var/lib/macstatusbaranddock/engine/0.22.1",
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
# a Reynard of the pinned version with a .js changed: not used
reynard_info("0.22.1")
with open(RB + "/Frameworks/GeckoView.framework/Frameworks/defaults/pref/mobile.js", "a") as f:
    f.write("// changed\n")
n0 = len(http_lines())
rc, out = run("add", "https://en.wikipedia.org", "Wikipedia")
check(rc == 0 and len(http_lines()) > n0 and record()["apps"][0]["engineSource"] == "own", "Reynard 0.22.1 with a file changed: not used (%s)" % out)
run("uninstall-all"); write_test()
# a Reynard of the pinned version but too little room for the copy: refused before anything is written
shutil.rmtree(os.path.dirname(RB))
os.makedirs(RB)
shutil.copytree(os.path.join(W, "reynard-src"), RB + "/Frameworks", symlinks=True, copy_function=shutil.copy2)
reynard_info("0.22.1")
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
os.remove(os.path.join(W, "ldid.rc"))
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
rc, out = run("--rid", rid, "list")
rc, out = run("uninstall-all")
check(rc == 0 and out == "ok 2 web apps deleted", "uninstall-all: " + out)
check(not [p for p in alu if os.path.lexists(p)] and all(os.path.lexists(p) for p in al_decoys), "WA5 uninstall-all: the web apps' desktop icons gone, the decoys kept")
check(not [n for n in os.listdir(APPS) if "local.webapp" in n] and not [p for p in lo if os.path.exists(p)], "uninstall-all: bundles and leftovers gone")
check(not os.path.exists(ENG) and not os.path.exists(REC) and not os.path.exists(ANSWER) and not os.path.exists(TESTF)
      and not os.path.exists(r("/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock/webapp-icons")), "uninstall-all: engine, record, answer, test file, icon inbox gone")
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
    for d in (ENG + "/0.21.0", ENG + "/0.21.0.staging", ENG + "/0.21.0-reynard"):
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
reynard_info("0.22.1")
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
SHOWN = b"com.besiktasliseba.msbd.webapp.iconshown"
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
    rc, out = runh("remove", a1)
    check(rc == 0 and out == "ok" and ids() == [a2] and not os.path.exists(os.path.join(APPS, a1 + ".app")), "W3 held: remove works (%s)" % out)
    rc, out = runh("uninstall-all")
    check(rc == 0 and out == "ok 1 web apps deleted" and not webapp_bundles() and not os.path.exists(ENG)
          and not os.path.exists(REC) and not [p for p in lo if os.path.exists(p)], "W3 held: uninstall-all deletes every web app, engine, record, leftovers (%s; engine %s; rec %s; left %s)"
          % (out, sorted(os.listdir(ENG)) if os.path.isdir(ENG) else "gone", os.path.exists(REC), [p for p in lo if os.path.exists(p)][:3]))

print("test-webapptool: %d checks pass, %d fail" % (passes, fails))
sys.exit(1 if fails else 0)
