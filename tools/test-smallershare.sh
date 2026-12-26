#!/bin/bash
# FEATURE: webapps
# test-smallershare.sh -- 1.9.5.3: the web app template's programs without the SHA-1 half of their signature (tools/stage-webapps.py): the code and the
# SHA-256 directory, which iPadOS 15 and later go by, stay byte for byte, and every other file is the app layer's own. Then altered copies. (The template's
# words as text: tools/pack-tighter.py, test-packtighter.sh)
set -u
cd "$(dirname "$0")" || exit 1
grep -q '^#define MSBD_WEBAPPS_SHIPPED 1' ../common/WebAppsRule.h || { echo "SKIP  Web Apps is held in this tree (no share in the package)"; exit 0; }
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-share.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
export PYTHONDONTWRITEBYTECODE=1; fails=0; A=../webapps/applayer
cat > "$W/look.py" <<'PY'
# look.py <stage-webapps.py> <applayer folder> <staged share> <work folder>
import hashlib, os, struct, sys, types, zipfile
tool, src, out, work = sys.argv[1:]; bad = 0
def row(ok, what):
    global bad; print(("PASS  " if ok else "FAIL  ") + what); bad += not ok
lock = dict(l.split("=", 1) for l in open(src + "/applayer.lock").read().splitlines() if "=" in l and not l.startswith("#"))
z = zipfile.ZipFile(src + "/" + lock["APPLAYER_ZIP"]); pre = "Reynard.app/"; tpl = out + "/Template.app/"
progs, other = [], []
for r, _, fs in os.walk(tpl):
    for f in fs:
        rel = os.path.relpath(os.path.join(r, f), tpl); new, old = open(os.path.join(r, f), "rb").read(), z.read(pre + rel)
        if rel == "Assets.car": continue   # (test-slimassets)
        if new != old: (progs if old[:4] == b"\xcf\xfa\xed\xfe" else other).append((rel, old, new))
row(not other, "every other file is the app layer's own" + (": not " + other[0][0] if other else ""))
def sig(b):
    q = 32
    for _ in range(struct.unpack_from("<I", b, 16)[0]):
        c, n = struct.unpack_from("<II", b, q)
        if c == 0x1D: at, size = struct.unpack_from("<II", b, q + 8)
        q += n
    s = b[at:at + size]; magic, length, count = struct.unpack_from(">III", s); r = []
    for i in range(count): slot, o = struct.unpack_from(">II", s, 12 + 8 * i); r.append((slot, s[o:o + struct.unpack_from(">I", s, o + 4)[0]]))
    return at, size, length, r, s
ok = len(progs) == 3
for rel, old, new in progs:
    a, b = sig(old), sig(new); had, has = dict(a[3]), dict(b[3])
    ok &= len(old) == len(new) and old[:a[0]] == new[:a[0]] and old[a[0] + a[1]:] == new[a[0] + a[1]:]                    # (code and loads, and what follows)
    ok &= has[0] == had[0x1000] and has[0][37] == 2 and 0x1000 not in has and {k: v for k, v in has.items() if k} == {k: v for k, v in had.items() if k and k != 0x1000}
    ok &= [k for k, _ in b[3]] == sorted(has) and not any(b[4][b[2]:]) and b[2] < a[2]                                      # (in order, nothing behind it)
    cd, at, size = has[0], *struct.unpack_from(">I", has[0], 16), 1 << has[0][39]; n = struct.unpack_from(">I", cd, 28)[0]; end = struct.unpack_from(">I", cd, 32)[0]
    ok &= all(cd[at + 32 * i:at + 32 * i + 32] == hashlib.sha256(new[size * i:min(size * (i + 1), end)]).digest() for i in range(n))   # (and it is true of the code)
row(ok, "the three programs: the same code, the same SHA-256 directory, right for every page, no SHA-1 one")
text = open(tool, encoding="utf-8").read(); assert text.rstrip().endswith("main()"); m = types.SimpleNamespace(); space = {"__name__": "stage"}
exec(compile(text.rstrip()[:-len("main()")] + "pass", tool, "exec"), space); m.one_code_directory = space["one_code_directory"]   # (it runs itself when it is loaded)
once = progs[0][2] if progs else b""; row(m.one_code_directory(once) == once and m.one_code_directory(b"\xca\xfe\xba\xbe rest") == b"\xca\xfe\xba\xbe rest", "a program with one directory, and a file of another kind: as they were")
sys.exit(1 if bad else 0)
PY
look() { python3 -I "$1" "$A" "$2/out" > "$2/stage.log" 2>&1 && python3 -I "$W/look.py" "$1" "$A" "$2/out" "$2"; }   # $1 the staging script, $2 a folder
mkdir -p "$W/real"; look ./stage-webapps.py "$W/real" || { cat "$W/real/stage.log" | tail -2; fails=1; }
echo "== altered copies"; k=0
mtf() { k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" stage-webapps.py > "$d/stage-webapps.py"
  cmp -s "$d/stage-webapps.py" stage-webapps.py && { echo "FAIL  altered copy ($1): nothing changed"; fails=1; return; }
  if look "$d/stage-webapps.py" "$d" > "$d/out.txt" 2>&1; then echo "FAIL  altered copy ($1): not caught"; fails=1; elif grep -q '^FAIL' "$d/out.txt"; then echo "PASS  altered copy: $1"; else echo "FAIL  altered copy ($1): did not run"; tail -2 "$d/out.txt" "$d/stage.log"; fails=1; fi; rm -rf "${d:?}/out"; }
mtf "the wrong directory kept" 's/0 if slot == 0x1000 else slot, b\) for slot, b in blobs if slot != 0\)/slot, b) for slot, b in blobs if slot != 0x1000)/'
mtf "the other half stays behind it" 's/\+ b"\\0" \* \(size - len\(new\)\)/+ sig[len(new):]/'
mtf "the programs as they were" 's/raw = one_code_directory\(raw\)/pass/'
[ $fails = 0 ] && echo "test-smallershare: all pass" || { echo "test-smallershare: FAILED"; exit 1; }
