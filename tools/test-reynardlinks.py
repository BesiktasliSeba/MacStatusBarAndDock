#!/usr/bin/env python3
# test-reynardlinks.py -- the flows of tools/test-reynardlinks.sh: `msbdwebapp links on|off|look|uninstall` (webapps/helper, built with
# MSBDWA_MACTEST) on a scratch root with a made-up Reynard as TrollStore leaves one and a stand-in uicache that writes down which addresses
# Reynard's Info.plist claims at the moment it is registered. 1.9.3, brief 452.
#   test-reynardlinks.py <msbdwebapp> <work dir> [<a held build>]
import os, plistlib, shutil, signal, subprocess, sys, time

BIN, W = sys.argv[1:3]
HELD = sys.argv[3] if len(sys.argv) > 3 else None
T = os.path.join(W, "root")
def r(p): return T + p
LIB = r("/var/jb/var/lib/macstatusbaranddock")
REC = LIB + "/reynard-links.plist"
BOX = r("/var/containers/Bundle/Application/11111111-2222-3333-4444-555555555555")
APP = BOX + "/Reynard.app"
INFO = APP + "/Info.plist"
DATA = r("/var/mobile/Containers/Data/Application/AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")
PROFILE = DATA + "/Library/Application Support/.mozilla/firefox/x1.default"
ULOG = W + "/uicache.log"
RID = "0123456789abcdef0123456789abcdef"
ANSWER = r("/var/jb/var/lib/sshtoggled-engines/webapp-answer-" + RID)
fails = passes = 0

def check(cond, what):
    global fails, passes
    if cond: passes += 1
    else:
        fails += 1
        print("FAIL  " + what)
        if os.environ.get("MSBD_FIRST_FAIL"): sys.exit(1)   # (a made-to-fail copy: one is enough)
def run(*a, tool=None):
    p = subprocess.run([tool or BIN] + list(a), env=dict(os.environ, MSBDWA_TEST_ROOT=T), capture_output=True, text=True, timeout=60)
    return ((p.stdout or "").strip().splitlines() or [""])[-1]
def rd(p):
    with open(p, "rb") as f: return f.read()
def put(p, b):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "wb") as f: f.write(b)
def rec(): return plistlib.loads(rd(REC)) if os.path.exists(REC) else None
def log():
    return rd(ULOG).decode().splitlines() if os.path.exists(ULOG) else []
def clearlog():
    if os.path.exists(ULOG): os.unlink(ULOG)
def rc(n): put(W + "/uicache.rc", str(n).encode())
def info(version="0.25.1", schemes=("reynard",), binary=False):
    return plistlib.dumps({"CFBundleIdentifier": "com.minh-ton.Reynard", "CFBundleShortVersionString": version, "CFBundleExecutable": "Reynard",
        "CFBundleURLTypes": [{"CFBundleURLName": "com.minh-ton.Reynard", "CFBundleURLSchemes": list(schemes)}], "MinimumOSVersion": "13.0"},
        fmt=plistlib.FMT_BINARY if binary else plistlib.FMT_XML)
def schemes(): return plistlib.loads(rd(INFO))["CFBundleURLTypes"][0]["CFBundleURLSchemes"]
WEB = ["reynard", "http", "https"]
def install(plist, marker="_TrollStoreLite"):
    """as TrollStore does it: the old bundle gone, a new one in the same container"""
    shutil.rmtree(BOX, ignore_errors=True)
    put(APP + "/Reynard", b"binary"); put(INFO, plist); os.chmod(INFO, 0o644)
    if marker: put(BOX + "/" + marker, b"")
def start():
    """Reynard started: Gecko writes in its profile"""
    time.sleep(0.02)
    put(PROFILE + "/prefs.js", b"x")
def fresh(plist=None, started=True, marker="_TrollStoreLite"):
    shutil.rmtree(T, ignore_errors=True); clearlog(); rc(0)
    os.makedirs(r("/var/jb/usr/bin")); os.makedirs(LIB)
    with open(r("/var/jb/usr/bin/uicache"), "w") as f:
        f.write('#!/bin/bash\np="${@: -1}"\nsleep "$(cat "%s/uicache.sleep" 2>/dev/null || echo 0)"\necho "$* | $(/usr/libexec/PlistBuddy -c "Print :CFBundleURLTypes:0:CFBundleURLSchemes" "$p/Info.plist" | sed -n "s/^ *\\([a-z]*\\)$/\\1/p" | tr "\\n" " " | sed "s/ $//")" >> "%s"\nexit "$(cat "%s/uicache.rc")"\n' % (W, ULOG, W))
    os.chmod(r("/var/jb/usr/bin/uicache"), 0o755)
    put(DATA + "/.com.apple.mobile_container_manager.metadata.plist", plistlib.dumps({"MCMMetadataIdentifier": "com.minh-ton.Reynard"}))
    if started == "before":
        put(PROFILE + "/prefs.js", b"x"); time.sleep(0.02)
    if plist is not None: install(plist, marker)
    if started is True: start()
def tree():
    out = {}
    for d, _, fs in os.walk(BOX):
        for n in fs: out[os.path.relpath(os.path.join(d, n), BOX)] = rd(os.path.join(d, n))
    return out

for binary in (False, True):
    n = "binary: " if binary else "XML: "
    TS = info(binary=binary)
    fresh(TS); os.chmod(INFO, 0o640); before = tree()
    check(run("--rid", RID, "links", "on") == "ok", n + "on: ok")
    check(rd(ANSWER).decode().splitlines() == [RID, "ok"], n + "on: answered to its request")
    check(schemes() == WEB, n + "on: the installed Reynard claims reynard, http, https")
    check(rd(INFO).startswith(b"bplist00") == binary, n + "on: the file's format kept")
    check(os.stat(INFO).st_mode & 0o7777 == 0o640, n + "on: the file's mode kept")
    now = tree(); check({k: v for k, v in now.items() if k != "Reynard.app/Info.plist"} == {k: v for k, v in before.items() if k != "Reynard.app/Info.plist"}, n + "on: nothing else of Reynard's touched, no file left behind")
    check(len(log()) == 1 and "-p" in log()[0] and log()[0].endswith("Reynard.app | reynard http https"), n + "on: registered once, only Reynard, with the claims in place")
    q = rec(); check(q and q["on"] is True and q["registered"] is True and q["original"] == TS and q["claims"] == rd(INFO), n + "on: the record holds TrollStore's copy")
    check(os.stat(REC).st_mode & 0o777 == 0o644, n + "the record: root writes, Settings reads")
    ino = os.stat(INFO).st_ino; clearlog()
    check(run("links", "on") == "ok" and os.stat(INFO).st_ino == ino and log() == [], n + "on twice: nothing done again")
    check(run("links", "look").startswith("ok") and os.stat(INFO).st_ino == ino and log() == [], n + "a look with nothing changed does nothing")
    check(run("links", "off") == "ok" and rd(INFO) == TS and tree() == before, n + "off: TrollStore's file back byte for byte")
    check(os.stat(INFO).st_mode & 0o7777 == 0o640 and len(log()) == 1 and log()[0].endswith("| reynard"), n + "off: mode kept, registered without the claims")
    check(rec() is None, n + "off: no record left"); clearlog()
    check(run("links", "off") == "ok" and rd(INFO) == TS and log() == [], n + "off twice: nothing done again")

# ---- refused before ON, nothing touched
def refused(what, word):
    b = tree(); a = run("links", "on")
    check(a.startswith("error: ") and word in a and tree() == b and rec() is None and log() == [], "refused, nothing touched: " + what + " (" + a + ")")
fresh(None, started=False); refused("Reynard missing", "isn't installed")
fresh(info("0.22.0")); refused("0.22.0", "0.22.1")
fresh(info("0.17.1")); refused("0.17.1", "0.22.1")
fresh(info("0.22.1")); check(run("links", "on") == "ok", "0.22.1 itself is taken")
fresh(info(), started=False); refused("never started here", "Open Reynard once")
fresh(info(), started="before"); refused("not started since it was installed (its data is older)", "Open Reynard once")
fresh(info(), marker=None); refused("not TrollStore's", "TrollStore")
fresh(info(schemes=["other"])); refused("no reynard address type", "Reynard")
fresh(info(), marker="_TrollStore"); check(run("links", "on") == "ok", "full TrollStore's Reynard is taken as well")
fresh(info()); rc(1); b = tree(); a = run("links", "on")
check(a.startswith("error: ") and tree() == b and rec() is None, "on, uicache fails: TrollStore's file back, still off")
if HELD:
    fresh(info()); b = tree(); a = run("links", "on", tool=HELD)
    check(a.startswith("error: ") and tree() == b and rec() is None, "a held build turns nothing on")
    run("links", "on"); check(run("links", "uninstall", tool=HELD) == "ok" and tree() == b, "a held build still puts everything back")

# ---- updates, reinstalls
fresh(info("0.25.1")); run("links", "on"); clearlog(); NEW = info("0.26.0", binary=True); install(NEW)
check(run("links", "look").startswith("ok") and schemes() == WEB and plistlib.loads(rd(INFO))["CFBundleShortVersionString"] == "0.26.0", "Reynard updated: the claims in the NEW file")
check(rec()["original"] == NEW and rec()["on"] is True and len(log()) == 1, "... and the undo is the new version's own file")
check(run("links", "off") == "ok" and rd(INFO) == NEW, "... off after an update: the new version's own file back")
fresh(info("0.25.1")); run("links", "on"); install(NEW)
check(run("links", "off") == "ok" and rd(INFO) == NEW and rec() is None, "off after an update nobody looked at: never the older file on the newer app")
fresh(info("0.25.1")); run("links", "on"); install(NEW)
check(run("links", "uninstall") == "ok" and rd(INFO) == NEW and rec() is None, "removal of the tweak after such an update: the new file left as it is")
fresh(info("0.25.1")); run("links", "on"); install(info("0.25.1"))
check(run("links", "look").startswith("ok") and schemes() == WEB, "the same version reinstalled: the claims back")
fresh(info("0.25.1")); run("links", "on"); OLD = info("0.20.0"); install(OLD); clearlog()
check(run("links", "look").startswith("ok") and rd(INFO) == OLD and rec()["on"] is False and rec()["note"] == "old" and "original" not in rec() and log() == [], "an older Reynard put on: off by itself, its file left alone, the reason kept")
install(info("0.25.1")); start()
check(run("links", "look").startswith("ok") and schemes() == ["reynard"], "... and it does not come back on by itself")
check(run("links", "on") == "ok" and rec()["on"] is True and "note" not in rec(), "... turned on again: the reason gone")
fresh(info("0.25.1")); run("links", "on"); install(info("0.26.0"), marker=None)
check(run("links", "look").startswith("ok") and rec()["note"] == "other" and schemes() == ["reynard"], "Reynard no longer TrollStore's: off by itself, its file left alone")
fresh(info("0.25.1")); run("links", "on"); install(info("0.26.0")); rc(1)
for i in range(3): run("links", "look")
check(rec()["on"] is False and rec()["note"] == "failed" and rd(INFO) == info("0.26.0"), "after an update iPadOS refuses three times: off, the new file as TrollStore left it, the reason kept")
fresh(info("0.25.1")); run("links", "on"); install(info("0.26.0")); rc(1); run("links", "look"); rc(0)
check(rec()["on"] is True and run("links", "look").startswith("ok") and rec()["registered"] is True and schemes() == WEB and log()[-1].endswith("http https"), "refused once, then taken: on again")

# ---- the kind of app TrollStore registers Reynard as (System; TrollStore Lite on 16.7.7: User), with a stand-in for iPadOS's list and for SpringBoard as
# measured on 16.7.7: it refuses a User app over the System app it holds and drops it; registered again it stays refused while folder and file have the
# same dates; taken out of the list it is forgotten.
KIND, SB, MODEL, FAILW = (W + "/" + n for n in ("kind", "sb.plist", "model.py", "fail"))
put(MODEL, ("""import os, plistlib, sys
W = %r; sb = plistlib.load(open(W + "/sb.plist", "rb")); a = sys.argv[1:]; p = a[-1]
if os.path.exists(W + "/fail") and a[0] in open(W + "/fail").read().split(): sys.exit(1)
if a[0] == "-u": sb = {"kind": "", "held": "", "refused": ""}
else:
    k = "0" if a[0] == "-s" else "1"; d = " ".join(str(os.stat(x).st_mtime_ns) for x in (p, p + "/Info.plist")); sb["kind"] = k
    if sb["held"] == "0" and k == "1" and not sb["refused"]: sb["refused"] = d
    elif sb["refused"] and (k == "1" or d == sb["refused"]): pass
    elif sb["refused"] or not sb["held"]: sb["refused"] = ""; sb["held"] = k
plistlib.dump(sb, open(W + "/sb.plist", "wb")); open(W + "/kind", "w").write(sb["kind"])
""" % W).encode())
def sb(**k):
    q = plistlib.loads(rd(SB)) if os.path.exists(SB) else {"kind": "", "held": "", "refused": ""}
    if k: q.update(k); put(SB, plistlib.dumps(q)); put(KIND, q["kind"].encode())
    return q
def cache(*a): return subprocess.run([sys.executable, "-I", MODEL] + list(a) + [APP]).returncode
def restart(): sb(held=sb()["kind"], refused="")
def fail(*w): put(FAILW, " ".join(w).encode())
def lite(plist): time.sleep(0.01); install(plist); cache("-p")   # TrollStore Lite on 16.7.7
def full(plist): time.sleep(0.01); install(plist); cache("-s", "-p")
def opens(): return sb()["kind"] != "" and sb()["refused"] == ""
def words(): return [l.split(" /")[0] for l in log()]
def begin(how, version="0.25.1", on=True):
    fail(); fresh(info(version)); sb(kind="", held="", refused=""); cache("-u")
    u = r("/var/jb/usr/bin/uicache"); t = rd(u).decode(); assert t.count('\nexit "$(cat') == 1
    put(u, t.replace('\nexit "$(cat', '\n"%s" -I "%s" "$@" || exit 1\nexit "$(cat' % (sys.executable, MODEL)).encode())
    how(info(version)); start(); restart()
    if on: run("links", "on"); restart()
    clearlog()
def older():   # a record as 1.9.3 to 1.9.5 wrote it
    q = rec(); q.pop("user", None); put(REC, plistlib.dumps(q)); os.chmod(REC, 0o644)
def unlisted():
    q = rec(); q.pop("registered", None); put(REC, plistlib.dumps(q)); os.chmod(REC, 0o644)
os.environ["MSBDWA_TEST_KIND"] = KIND
N26 = info("0.26.0")

begin(lite); lite(N26); check(not opens(), "(the stand-in shows the fault: updated as a User app Reynard does not open)")
cache("-s", "-p"); check(not opens(), "(... nor registered as System again with the same dates)")
begin(lite, on=False); run("links", "on")
check(words() == ["-s -p"] and rec()["user"] is True and sb()["kind"] == "0" and opens(), "a User app, on: registered as System (as User iPadOS 16 keeps Safari), and what it was is kept")
clearlog(); check(run("links", "look").startswith("ok") and log() == [], "... a look with nothing changed does nothing")
begin(lite); lite(N26); check(run("links", "look").startswith("ok") and words() == ["-s -p"] and schemes() == WEB and opens() and rec()["user"] is True, "updated as a User app: opens again with our claims, never out of iPadOS's list (its permissions stay)")
restart(); lite(info("0.27.0")); run("links", "look"); check(schemes() == WEB and opens(), "... and at the update after that")
begin(lite); lite(N26); put(INFO, rec()["claims"]); unlisted(); sb(kind="0", held="0", refused=" ".join(str(os.stat(x).st_mtime_ns) for x in (APP, INFO))); clearlog()
check(not opens() and run("links", "look").startswith("ok") and words() == ["-s -p"] and opens() and rec()["registered"] is True, "our file there, listed as System already, still refused: new dates, it opens")
check(run("links", "off") == "ok" and rec() is None and schemes() == ["reynard"] and sb()["kind"] == "1" and opens(), "... off: a User app again, and it opens")
restart(); lite(N26); check(opens(), "... and its next update goes well without us")
begin(lite); clearlog(); check(run("links", "off") == "ok" and words() == ["-u", "-p"], "off: back to a User app only from outside the list")
begin(lite); lite(N26); check(run("links", "off") == "ok" and rd(INFO) == N26 and rec() is None and opens(), "off after an update nobody looked at: the new file as it is, and it opens")
begin(lite); lite(N26); check(run("links", "uninstall") == "ok" and rd(INFO) == N26 and rec() is None and opens() and sb()["kind"] == "1", "the tweak removed after such an update: it opens")
begin(lite); check(run("links", "uninstall") == "ok" and sb()["kind"] == "1" and opens(), "the tweak removed: a User app again")
begin(lite); sb(kind=""); put(KIND, b""); check(run("links", "off") == "ok" and words() == ["-u", "-p"] and opens(), "off, the kind not known: from outside the list all the same")
begin(lite); fail("-u"); a = run("links", "off")
check(a.startswith("error: ") and words() == ["-u", "-s -p"] and rec()["on"] is True and rec()["registered"] is True and schemes() == WEB and opens(), "off, not taken out of the list: not registered over the System app, on as it was")
begin(lite); fail("-p"); a = run("links", "off")
check(a.startswith("error: ") and rec()["on"] is True and rec()["registered"] is True and schemes() == WEB and sb()["kind"] == "0" and opens(), "off, out of the list but not back as User: System again, on as it was")
begin(lite); fail("-p", "-s"); a = run("links", "off")
check(a.startswith("error: ") and rec()["on"] is True and "registered" not in rec(), "off, iPadOS takes nothing: still on, and written down as not done")
fail(); check(run("links", "look").startswith("ok") and opens() and rec()["registered"] is True, "... the next look puts it back in the list")
begin(lite); run("links", "off"); lite(N26); check(opens(), "off, then an update: nothing of ours in the way")
begin(lite, on=False); fail("-s"); b = tree(); a = run("links", "on")
check(a.startswith("error: ") and tree() == b and rec() is None and words() == ["-s -p", "-p"] and opens(), "a User app, on, iPadOS refuses: as it was, never out of the list")
begin(lite); lite(N26); fail("-s"); clearlog(); run("links", "look")
check(rec()["on"] is True and words() == ["-s -p", "-u", "-p"] and schemes() == ["reynard"] and opens(), "updated as a User app, not taken as System: from outside the list, it opens until the next try")
for i in range(2): run("links", "look")
check(rec()["on"] is False and rec()["note"] == "failed" and rd(INFO) == N26 and opens(), "... three times: off, and it opens")
begin(lite); unlisted(); fail("-s")
for i in range(3): run("links", "look")
check(rec()["note"] == "failed" and schemes() == ["reynard"] and sb()["kind"] == "1" and opens(), "our own file not taken three times: TrollStore's file back, iPadOS told, it opens")
begin(lite); lite(info("0.20.0")); check(run("links", "look") == "ok off old" and rd(INFO) == info("0.20.0") and opens(), "an older Reynard put on as a User app: off by itself, and it opens")
begin(lite); cache("-p"); older(); restart(); clearlog()
check(run("links", "look").startswith("ok") and words() == ["-s -p"] and rec()["user"] is True and sb()["kind"] == "0", "on since an older version, listed as User (Safari kept the links): System now")
clearlog(); check(run("links", "look").startswith("ok") and log() == [], "... once")
begin(full); older(); check(run("links", "look").startswith("ok") and log() == [] and rec()["user"] is False and rec()["registered"] is True, "on since an older version, listed as System: only the word added")
begin(full); check(rec()["user"] is False and run("links", "off") == "ok" and words() == ["-s -p"] and sb()["kind"] == "0" and opens(), "a System app: stays one, on and off")
begin(full); full(N26); check(run("links", "look").startswith("ok") and words() == ["-s -p"] and opens(), "... updated as a System app: told once")
begin(lambda p: lite(info(schemes=["reynard", "http", "https"]))); check(rec()["found"] is True and run("links", "uninstall") == "ok" and schemes() == WEB and sb()["kind"] == "1" and opens(), "the claims were there before us, the tweak removed: the file as found, a User app again")
begin(lite); lite(N26); put(INFO, info("0.26.0", schemes=WEB)); check(run("links", "off") == "ok" and schemes() == ["reynard"] and opens(), "off with somebody else's claims in a newer file: out, and it opens")
fail(); os.environ.pop("MSBDWA_TEST_KIND")

# ---- removed
fresh(info()); run("links", "on"); shutil.rmtree(BOX); clearlog()
check(run("links", "look").startswith("ok") and rec()["on"] is True and rec()["missingSince"] > 0, "Reynard gone: waited for first (an update takes the old one away before the new one is there)")
install(info("0.26.0")); check(run("links", "look").startswith("ok") and schemes() == WEB and "missingSince" not in rec(), "... it was an update: the claims in the new file")
shutil.rmtree(BOX); run("links", "look"); q = rec(); q["missingSince"] -= 60; put(REC, plistlib.dumps(q)); os.chmod(REC, 0o644)
check(run("links", "look").startswith("ok") and rec()["on"] is False and rec()["note"] == "removed" and "original" not in rec(), "Reynard deleted: off by itself, the reason kept")
fresh(info()); run("links", "on"); shutil.rmtree(BOX)
check(run("links", "off") == "ok" and rec() is None, "off with Reynard gone: just off")

# ---- cut short: a kill while iPadOS is being told, a half-written file, leftovers
def cut(*a):
    put(W + "/uicache.sleep", b"5")
    p = subprocess.Popen([BIN] + list(a), env=dict(os.environ, MSBDWA_TEST_ROOT=T), stdout=subprocess.DEVNULL, start_new_session=True)
    time.sleep(1.0); os.killpg(p.pid, signal.SIGKILL); p.wait(); put(W + "/uicache.sleep", b"0")
TS = info()
fresh(TS); cut("links", "on")
check(rec() and rec()["original"] == TS and not rec().get("registered"), "on, cut short before iPadOS knew: the record has TrollStore's copy and says so")
check(run("links", "look").startswith("ok") and rec()["registered"] is True and schemes() == WEB, "... the next look finishes it")
fresh(info(binary=True)); cut("links", "on"); check(run("links", "on") == "ok" and rec()["original"] == info(binary=True) and "found" not in rec(), "on, cut short, then the switch again: our own file is not taken for somebody else's")
check(run("links", "uninstall") == "ok" and rd(INFO) == info(binary=True), "... and the removal still puts TrollStore's copy back")
fresh(info(binary=True)); cut("links", "on"); rc(1); check(run("links", "on").startswith("error: ") and rd(INFO) == info(binary=True) and rec() is None, "... or iPadOS refuses then: TrollStore's copy back, off")
fresh(TS); run("links", "on")
cut("links", "off"); check(rec() and rec()["on"] is False, "off, cut short: the record says off")
check(run("links", "look").startswith("ok") and rec() is None and rd(INFO) == TS, "... the next look finishes it")
fresh(TS); run("links", "on"); put(INFO, info("0.26.0")[:200]); b = rd(INFO); clearlog()
run("links", "look"); check(rd(INFO) == b and rec()["on"] is True and log() == [], "a half-written Info.plist (an install under way): left alone, still on")
put(INFO, info("0.26.0")); check(run("links", "look").startswith("ok") and schemes() == WEB, "... whole: the claims go in")
put(APP + "/.msbdwebapp.77.0badcafe.tmp", b"half"); run("links", "off")
check(not os.path.exists(APP + "/.msbdwebapp.77.0badcafe.tmp"), "a temporary file of ours left by a power cut goes with the next change")
fresh(TS); put(W + "/elsewhere", TS); os.unlink(INFO); os.symlink(W + "/elsewhere", INFO)
check(run("links", "on").startswith("error: ") and rd(W + "/elsewhere") == TS, "Info.plist a link: nothing written through it")
fresh(TS); run("links", "on"); os.chmod(REC, 0o666); clearlog()
check(run("links", "look").startswith("ok") and log() == [], "a record others can write is not believed")

# ---- claims put back by other means before us (a hand edit): taken over; off means off; a removal leaves what was found
HAND = info(schemes=WEB)
fresh(HAND); check(run("links", "on") == "ok" and rd(INFO) == HAND and rec()["found"] is True, "claims already there: taken over, the file as it was")
check(run("links", "off") == "ok" and schemes() == ["reynard"] and rec() is None, "... off: links go back to Safari")
fresh(HAND); run("links", "on"); check(run("links", "uninstall") == "ok" and rd(INFO) == HAND and rec() is None, "... removal of the tweak: the file as it was found")

# ---- removal
fresh(TS); b = tree(); run("links", "on"); clearlog()
check(run("links", "uninstall") == "ok" and tree() == b and rec() is None and len(log()) == 1, "removal of the tweak: TrollStore's copy back byte for byte, registered")
check(run("links", "uninstall") == "ok" and len(log()) == 1, "removal with the option off: nothing done")
check(run("links").startswith("error") and run("links", "x").startswith("error") and run("links", "on", "x").startswith("error"), "other words refused")
print("test-reynardlinks flows: %d passed, %d failed" % (passes, fails))
sys.exit(1 if fails else 0)
