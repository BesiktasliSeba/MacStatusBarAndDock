#!/bin/bash
# FEATURE: webapps
# test-webenginepin.sh -- Web Apps: the pinned Reynard release is the same everywhere the package names it, and the download stays https and
# hash-checked (314). Reynard ships security fixes with its releases, so the pin moves (0.22.1 -> 0.25.1, 323; -> 0.26.0, 514); a move that missed one place
# would make the root tool refuse every engine (or, worse, accept another tag's lists). Mac only, a few seconds, no network:
#   - common/WebEngine.h (the root tool's pin) = webapps/applayer/applayer.lock (ENGINE_*) = the app layer zip's own engine.lock;
#   - the address: https://github.com/minh-ton/reynard-browser/releases/download/<tag>/<asset>, nothing else (no http, no other host);
#   - the lists of exactly this tag are in webapps/applayer (no other tag's): the file count and the Mach-O list;
#   - the zip: named for the tag, built from APPLAYER_COMMIT, its sha256 the lock's;
#   - the expected tag: PIN_TAG below (a release decision, written here on purpose).
# Then made-to-fail copies of the pin (another tag, an http address, another host, a list one file short, a stale zip lock), each of which
# the checks must catch.
set -u
cd "$(dirname "$0")" || exit 1
PIN_TAG=0.26.0
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-wepin.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; fails=1; }

# checks <WebEngine.h> <applayer dir>: prints one line per problem, nothing when the pin agrees everywhere
cat > "$W/pin.py" <<'PY'
import hashlib, io, os, re, sys, zipfile
hdr, app, want = sys.argv[1], sys.argv[2], sys.argv[3]
h = open(hdr).read()
def hd(name, kind):
    m = re.search(r'#define\s+%s\s+"([^"]*)"' % name, h) if kind == "s" else re.search(r'%s\s*=\s*(\d+)(?:LL)?\s*;' % name, h)
    return m.group(1) if m else None
lock = {}
for line in open(os.path.join(app, "applayer.lock")):
    if "=" in line and not line.startswith("#"):
        k, v = line.rstrip("\n").split("=", 1); lock[k] = v
p = []
tag = hd("kMSBDWebEngineTag", "s")
if tag != want: p.append("WebEngine.h pins %s, expected %s" % (tag, want))
pairs = [("ENGINE_TAG", tag), ("ENGINE_ASSET", hd("kMSBDWebEngineAsset", "s")), ("ENGINE_SHA256", hd("kMSBDWebEngineSHA256", "s")),
         ("ENGINE_SIZE", hd("kMSBDWebEngineSize", "n")), ("ENGINE_UNPACKED", hd("kMSBDWebEngineUnpackedBytes", "n")),
         ("ENGINE_FILES", hd("kMSBDWebEngineFileCount", "n"))]
for k, v in pairs:
    if v is None or lock.get(k) != v: p.append("applayer.lock %s=%s, WebEngine.h %s" % (k, lock.get(k), v))
url = "https://github.com/minh-ton/reynard-browser/releases/download/%s/%s" % (tag, lock.get("ENGINE_ASSET"))
if lock.get("ENGINE_URL") != url: p.append("ENGINE_URL %s is not %s" % (lock.get("ENGINE_URL"), url))
if not re.search(r'#define\s+kMSBDWebEngineURL\s+"https://github\.com/minh-ton/reynard-browser/releases/download/" kMSBDWebEngineTag "/" kMSBDWebEngineAsset', h):
    p.append("WebEngine.h's address is not https://github.com/minh-ton/reynard-browser/releases/download/<tag>/<asset>")
if not re.fullmatch(r"[0-9a-f]{64}", lock.get("ENGINE_SHA256", "")): p.append("ENGINE_SHA256 is not a sha256")
lists = sorted(f for f in os.listdir(app) if re.fullmatch(r"engine-.+\.(sha256|codeid)", f))
if lists != ["engine-%s.codeid" % tag, "engine-%s.sha256" % tag]: p.append("engine lists in webapps/applayer: %s" % lists)
try:
    man = [l for l in open(os.path.join(app, "engine-%s.sha256" % tag)).read().splitlines() if l.strip()]
    if str(len(man)) != lock.get("ENGINE_FILES"): p.append("engine-%s.sha256 has %d files, ENGINE_FILES %s" % (tag, len(man), lock.get("ENGINE_FILES")))
    cid = [l for l in open(os.path.join(app, "engine-%s.codeid" % tag)).read().splitlines() if l.strip()]
    names = {l[66:] for l in man}
    if not cid or any(l[66:] not in names for l in cid): p.append("engine-%s.codeid names a file the manifest lacks" % tag)
except OSError as e:
    p.append("lists: %s" % e)
z = lock.get("APPLAYER_ZIP", "")
if z != "site-mode-app-layer-%s.zip" % tag: p.append("APPLAYER_ZIP %s is not named for %s" % (z, tag))
try:
    data = open(os.path.join(app, z), "rb").read()
    if hashlib.sha256(data).hexdigest() != lock.get("APPLAYER_SHA256"): p.append("the zip's sha256 is not APPLAYER_SHA256")
    zf = zipfile.ZipFile(io.BytesIO(data))
    if zf.read("BUILT_COMMIT").decode().strip() != lock.get("APPLAYER_COMMIT"): p.append("the zip was built from another commit")
    el = dict(l.split("=", 1) for l in zf.read("engine.lock").decode().splitlines() if "=" in l and not l.startswith("#"))
    for k in ("ENGINE_TAG", "ENGINE_ASSET", "ENGINE_SIZE", "ENGINE_SHA256"):
        if el.get(k) != lock.get(k): p.append("the zip's engine.lock %s=%s, applayer.lock %s" % (k, el.get(k), lock.get(k)))
except (OSError, KeyError, zipfile.BadZipFile) as e:
    p.append("the zip: %s" % e)
print("\n".join(p))
PY

H=../common/WebEngine.h; A=../webapps/applayer
out=$(python3 -I "$W/pin.py" "$H" "$A" "$PIN_TAG" 2>&1)
if [ -z "$out" ]; then pass "the Reynard $PIN_TAG pin agrees: WebEngine.h, applayer.lock, the lists, the zip and its engine.lock; https from Reynard's releases"
else fail "the pin does not agree:"; echo "$out" | sed 's/^/      /'; fi

# ---- the sizes people read follow the pin (323: 0.22.1's "about 114 MB" / "about 305 MB" stayed hard-coded in Settings)
SET=../statusbar/macstatusbarprefs/MSBWebAppsController.m
sizes=$(python3 -I - "$H" "$SET" <<'PY'
import re, sys
h, st = open(sys.argv[1]).read(), open(sys.argv[2]).read()
p = []
line = h[h.index("static inline NSString *MSBDWebEngineStateLine"):]
line = line[:line.index("\n}\n")]
if re.search(r'about \d+ MB', line): p.append("WebEngine.h's state sentence names a fixed size")
if "kMSBDWebEngineSize" not in line: p.append("WebEngine.h's state sentence does not take the size from kMSBDWebEngineSize")
i = st.find('"WA_ENGINE_GROUP"'); grp = st[i:st.find("]]];", i)] if i >= 0 else ""
if not grp: p.append("the Settings footer (WA_ENGINE_GROUP) is not found")
if "MSBDWebEngineFooter(" not in grp: p.append("the Settings footer (WA_ENGINE_GROUP) is not WebEngine.h's MSBDWebEngineFooter (370)")
if re.search(r'about \d+ MB', grp): p.append("the Settings footer names a fixed size")
foot = h[h.index("static inline NSString *MSBDWebEngineFooter"):] if "static inline NSString *MSBDWebEngineFooter" in h else ""
foot = foot[:foot.index("\n}\n")] if foot else ""
if not foot: p.append("WebEngine.h has no MSBDWebEngineFooter")
if re.search(r'about \d+ MB', foot): p.append("WebEngine.h's footer names a fixed size")
if "kMSBDWebEngineSize" not in foot or "kMSBDWebEngineUnpackedBytes" not in foot: p.append("WebEngine.h's footer does not take both sizes (one per state) from the pin")
print("\n".join(p))
PY
)
if [ -z "$sizes" ]; then pass "the sizes Settings names (download, on the iPad) come from the pin"; else fail "sizes:"; echo "$sizes" | sed 's/^/      /'; fi

# ---- made-to-fail copies: each must be caught
mtf() {   # $1 name; $2 shell that changes the copy in $W/c (header $W/c/WebEngine.h, lists in $W/c/app)
    rm -rf "${W:?}/c"; mkdir -p "$W/c/app"; cp "$H" "$W/c/WebEngine.h"; cp -p "$A"/* "$W/c/app/"
    ( cd "$W/c" && eval "$2" ) >/dev/null 2>&1
    if [ -n "$(python3 -I "$W/pin.py" "$W/c/WebEngine.h" "$W/c/app" "$PIN_TAG" 2>&1)" ]; then pass "mtf $1: caught"; else fail "mtf $1: NOT caught"; fi
}
mtf "the header at another tag" "sed -i '' 's/#define kMSBDWebEngineTag           \"$PIN_TAG\"/#define kMSBDWebEngineTag           \"0.22.1\"/' WebEngine.h"
mtf "an http address" "sed -i '' 's#^ENGINE_URL=https://#ENGINE_URL=http://#' app/applayer.lock"
mtf "another host" "sed -i '' 's#^ENGINE_URL=https://github.com/#ENGINE_URL=https://example.com/#' app/applayer.lock"
mtf "the header's address over http" "sed -i '' 's#\"https://github.com/minh-ton/reynard-browser/releases/download/\"#\"http://github.com/minh-ton/reynard-browser/releases/download/\"#' WebEngine.h"
mtf "another sha256 in the header" "sed -i '' 's/^\(#define kMSBDWebEngineSHA256        \"\)./\10/' WebEngine.h; grep -q '\"0' WebEngine.h || sed -i '' 's/^\(#define kMSBDWebEngineSHA256        \"\)./\11/' WebEngine.h"
mtf "the manifest one file short" "f=\$(ls app/engine-*.sha256); sed -i '' '\$d' \"\$f\""
mtf "an earlier tag's lists left beside" "cp app/engine-$PIN_TAG.sha256 app/engine-0.22.1.sha256"
mtf "the file count" "sed -i '' 's/^ENGINE_FILES=.*/ENGINE_FILES=1/' app/applayer.lock"
mtf "a zip from another commit" "sed -i '' 's/^APPLAYER_COMMIT=./APPLAYER_COMMIT=0/' app/applayer.lock"

[ $fails = 0 ] && echo "test-webenginepin: all checks pass" || echo "test-webenginepin: FAILED"
exit $fails
