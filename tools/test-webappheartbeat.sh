#!/bin/bash
# FEATURE: webapps
# test-webappheartbeat.sh -- (375 item 3) the web app tool's heartbeat (webapps/helper/main.m, BeatStart/Alive): the engine state's `at` is
# written at the run's start (not three seconds later; with no state file yet, ready when our own engine copy is complete, else absent when
# the engine's folder is there), so the readers of `at` (common/WebEngine.h's working rule for SpringBoard's engine alert, Settings' waits)
# see a run from its first moment; read-only, invalid and engine-remove verbs write no state. Mac build (MSBDWA_MACTEST), scratch root, no network.
set -u
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-parameter -Wno-unused-function -DMSBDWA_MACTEST=1 -framework Foundation -framework CoreGraphics -framework CoreText -framework ImageIO -lz"
if ! $CC -DMSBD_WEBAPPS_SHIPPED=1 -o "$W/msbdwebapp" ../webapps/helper/main.m; then echo "FAIL  the tool does not build"; exit 1; fi
python3 -I - "$W/msbdwebapp" "$W/run" <<'PY'
import os, plistlib, re, subprocess, sys, time
BIN, W = sys.argv[1], sys.argv[2]
TAG = re.search(r'#define kMSBDWebEngineTag\s+"([^"]+)"', open("../common/WebEngine.h").read()).group(1)
fails = 0
def check(cond, what):
    global fails
    print(("PASS  " if cond else "FAIL  ") + what)
    if not cond: fails += 1
def setup(name, with_state=True, napps=2, own_ready=False):
    T = os.path.join(W, name); LIB = T + "/var/jb/var/lib/macstatusbaranddock"; ENG = LIB + "/engine"; APPS = T + "/var/jb/Applications"
    os.makedirs(APPS); os.makedirs(ENG); os.makedirs(LIB, exist_ok=True)
    if own_ready:
        own = os.path.join(ENG, TAG)
        os.makedirs(own, exist_ok=True)
        open(os.path.join(own, ".complete"), "w").write("")
    ids = ["local.webapp." + ("%016x" % (i + 1)) for i in range(napps)]
    apps = []
    for a in ids:
        os.makedirs(os.path.join(APPS, a + ".app"))
        apps.append({"id": a, "path": "/var/jb/Applications/" + a + ".app", "name": "Test", "engine": "gecko", "engineSource": "own",
                     "startURL": "https://example.com/", "scope": ["https://example.com/"], "created": 1700000000})
    with open(LIB + "/webapps.plist", "wb") as f: plistlib.dump({"version": 1, "apps": apps, "retired": []}, f)
    os.chmod(LIB + "/webapps.plist", 0o644)
    with open(LIB + "/engine-test.plist", "wb") as f: plistlib.dump({"slowLeftovers": 1.5, "noReynard": True}, f)
    if with_state:
        with open(ENG + "/state.plist", "wb") as f:
            plistlib.dump({"phase": "ready", "tag": TAG, "source": "own", "bytes": 0, "total": 0, "error": "", "at": time.time() - 1000, "pid": 1}, f)
    return T, LIB, ENG, ids
def state(ENG):
    p = ENG + "/state.plist"
    if not os.path.exists(p): return None
    try:
        with open(p, "rb") as f: return plistlib.load(f)
    except Exception: return None
def wait_fresh(ENG, t0, limit=1.4):
    end = t0 + limit
    while time.time() < end:
        st = state(ENG)
        if st is not None and st.get("at", 0) >= t0 - 0.05:
            return st
        time.sleep(0.05)
    return state(ENG)
def start(T, args):
    return subprocess.Popen([BIN] + args, env=dict(os.environ, MSBDWA_TEST_ROOT=T), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)

# 1. an old state: the slow remove (1.5 s) writes at = now at the run's start, before the 3 s beat
T, LIB, ENG, ids = setup("a", True, 2)
t0 = time.time(); p = start(T, ["remove", ids[0]]); st = wait_fresh(ENG, t0)
p.wait(timeout=30)
check(st is not None and st.get("at", 0) >= t0 - 0.05 and st.get("at", 0) < t0 + 1.5,
      "375: the heartbeat writes the old state's at at the run's start (%.2f s after start, before the 3 s beat)" % ((st or {}).get("at", 0) - t0))
check(p.returncode == 0 and ids[0] not in [e["id"] for e in plistlib.load(open(LIB + "/webapps.plist", "rb"))["apps"]], "375: the remove still answers ok and retires the app")

# 2. no state file yet, engine folder there without a complete engine: absent with at is written at start
T, LIB, ENG, ids = setup("b", False, 2, own_ready=False)
t0 = time.time(); p = start(T, ["remove", ids[0]]); st = wait_fresh(ENG, t0)
p.wait(timeout=30)
check(st is not None and st.get("phase") == "absent" and st.get("tag") == TAG and st.get("at", 0) >= t0 - 0.05 and st.get("at", 0) < t0 + 1.5,
      "375: no state file yet (engine folder without complete engine): written absent with at (%s)"
      % (None if st is None else (st.get("phase"), round(st.get("at", 0) - t0, 2)),))

# 3. no state file yet, complete engine on disk: written as ready (not absent!) with at
T, LIB, ENG, ids = setup("c", False, 2, own_ready=True)
t0 = time.time(); p = start(T, ["remove", ids[0]]); st = wait_fresh(ENG, t0)
p.wait(timeout=30)
check(st is not None and st.get("phase") == "ready" and st.get("source") == "own" and st.get("tag") == TAG and st.get("at", 0) >= t0 - 0.05 and st.get("at", 0) < t0 + 1.5,
      "375: no state file yet (complete engine on disk): written ready/own with at, never clobbered to absent (%s)"
      % (None if st is None else (st.get("phase"), st.get("source"), round(st.get("at", 0) - t0, 2)),))

# 4. removing the last web app: writes at at start, and still deletes engine + state at completion
T, LIB, ENG, ids = setup("d", False, 1, own_ready=True)
t0 = time.time(); p = start(T, ["remove", ids[0]]); st = wait_fresh(ENG, t0)
p.wait(timeout=30)
check(st is not None and st.get("at", 0) >= t0 - 0.05 and p.returncode == 0 and not os.path.exists(ENG),
      "375: removing the last web app writes at at start and still removes the engine folder and state at completion")

# 5. read-only, invalid and engine-remove verbs write no state file
T, LIB, ENG, ids = setup("e", False, 1, own_ready=True)
for v in (["list"], ["probe"], ["engine", "status"], ["engine", "remove"], ["bogus"], ["remove", "notanid"]):
    subprocess.run([BIN] + v, env=dict(os.environ, MSBDWA_TEST_ROOT=T), capture_output=True, text=True, timeout=30)
    check(not os.path.exists(ENG + "/state.plist"), "375: %s writes no state file" % " ".join(v))
sys.exit(1 if fails else 0)
PY
fails=$?
[ $fails = 0 ] && echo "test-webappheartbeat: all checks pass" || echo "test-webappheartbeat: checks FAILED"
exit $fails
