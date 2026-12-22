#!/bin/bash
# test-packagesize.sh -- 1.9.2 (429): the release's size limit (tools/package-size.py) and its place in the release gate (tools/verify-release.sh).
# Small packages made here with a small limit: under it, exactly at it, over it (the largest files named, the largest first), not a package. Then
# the limit itself, and the gate: it runs the check on the package it was given and counts anything but "SIZE: GO" as a problem.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-size.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
mkdir -p "$W/p/data/var/jb/big" "$W/p/ctl"
python3 -I - "$W/p" <<'PY'
import random, sys
r = random.Random(429)
w = lambda n, b: open(sys.argv[1] + "/data/var/jb/big/" + n, "wb").write(b)
w("largest", bytes(r.randrange(256) for _ in range(40000)))    # (does not compress)
w("second", bytes(r.randrange(256) for _ in range(20000)))
w("long but empty", bytes(400000))                              # (compresses to nothing: must not be named before the two)
PY
echo "Package: x" > "$W/p/ctl/control"; echo 2.0 > "$W/p/debian-binary"
deb() { (cd "$W/p/data" && tar -cf - . | eval "$2" > "../$1") && (cd "$W/p/ctl" && tar -czf ../control.tar.gz .) && rm -f "$W/x.deb" && (cd "$W/p" && ar rc "$W/x.deb" debian-binary control.tar.gz "$1"); }
size() { python3 -I package-size.py "$W/x.deb" "$@" > "$W/out" 2>&1; rc=$?; }
export PYC='import lzma,sys; sys.stdout.buffer.write(lzma.compress(sys.stdin.buffer.read(), format=getattr(lzma, sys.argv[1])))'
for kind in "data.tar.gz|gzip -9" "data.tar.lzma|python3 -I -c \"\$PYC\" FORMAT_ALONE" "data.tar.xz|python3 -I -c \"\$PYC\" FORMAT_XZ"; do
  f=${kind%%|*}
  deb "$f" "${kind#*|}" || { echo "FAIL  making a package with $f"; fails=1; continue; }
  b=$(stat -f %z "$W/x.deb")
  size --limit $((b + 10)); check "$f: under the limit: GO, the room said" "[ $rc = 0 ] && tail -1 '$W/out' | grep -q '^SIZE: GO\$' && grep -q ' 10 under the limit' '$W/out'"
  size --limit "$b"; check "$f: exactly at the limit: GO" "[ $rc = 0 ]"
  size --limit $((b - 1)); check "$f: one byte over: NO-GO, the largest files named by what they cost" \
    "[ $rc = 1 ] && tail -1 '$W/out' | grep -q '^SIZE: NO-GO\$' && [ \"\$(awk '/var\\/jb/ {print \$3}' '$W/out' | head -2 | tr '\n' ' ')\" = 'var/jb/big/largest var/jb/big/second ' ]"
done
echo "no package" > "$W/x.deb"; size; check "not a package: NO-GO" "[ $rc = 2 ] && tail -1 '$W/out' | grep -q '^SIZE: NO-GO\$'"
rm -f "$W/x.deb"; size; check "no file: NO-GO" "[ $rc = 2 ] && tail -1 '$W/out' | grep -q '^SIZE: NO-GO\$'"
check "the limit is 9,900,000 bytes: under the 10 MB an upload takes" "grep -q '^LIMIT = 9900000\$' package-size.py"
# the gate: its size section run on its own, with the check answering as told
G=${1:-verify-release.sh}
awk '/^echo "== package size/{f=1} f{print} f && /^if /{exit}' "$G" > "$W/sec.sh"
gate() {   # <what the check prints> <its exit code>: the section's lines
  mkdir -p "$W/tree/tools"; printf 'import sys\nprint(sys.argv[1]); print("%s"); sys.exit(%s)\n' "$1" "$2" > "$W/tree/tools/package-size.py"
  (TREE="$W/tree"; DEB=/given/package.deb; bad() { echo "  NO-GO: $*"; }; ok() { echo "  ok: $*"; }; . "$W/sec.sh")
}
check "the gate: within the limit: ok, asked about the package it was given" "gate 'SIZE: GO' 0 | grep -q 'ok: the package is within' && gate 'SIZE: GO' 0 | grep -q '/given/package.deb' && ! gate 'SIZE: GO' 0 | grep -q NO-GO"
check "the gate: over the limit: NO-GO" "gate 'SIZE: NO-GO' 1 | grep -q 'NO-GO: the package is over'"
check "the gate: a check that broke off: NO-GO" "gate 'Traceback' 0 | grep -q 'NO-GO: the package is over' && gate 'SIZE: GO' 1 | grep -q 'NO-GO: the package is over'"
[ $fails = 0 ] && echo "test-packagesize: all checks pass" || { echo "test-packagesize: FAILED"; exit 1; }
