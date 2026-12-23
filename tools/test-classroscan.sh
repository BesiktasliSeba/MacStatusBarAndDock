#!/bin/bash
# test-classroscan.sh -- 1.9.3 (451): the release's scan for signed class_ro pointers (tools/classro-scan.py) and the two steps of the release gate
# (tools/verify-release.sh) that scan the package's binaries: that one and the byte scan of tools/test-appbridgeroute.sh. dyld_info is a stand-in
# here (it reads the answer from the file itself), so the test runs on any Mac; the last check asks the real one when this Mac has it.
# Usage: test-classroscan.sh [verify-release.sh]   (default: the tree's own; an older one has neither step and fails)
set -u
G=${1:-verify-release.sh}; case "$G" in verify-release.sh) ;; /*) ;; *) G="$PWD/$G";; esac
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-classro.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
printf '#!/bin/bash\n[ "$1 $2 $3" = "-arch arm64e -fixups" ] || exit 64\ngrep -q UNREADABLE "$4" && { echo "bad file" >&2; exit 1; }\necho "$4 [arm64e]:"; echo "    -fixups:"; grep -a "^FIX" "$4"; exit 0\n' > "$W/dyld_info"; chmod 755 "$W/dyld_info"
export CLASSRO_DYLD_INFO="$W/dyld_info"
make() {   # <file> <thin|fat|arm64> <text>
  mkdir -p "$(dirname "$W/$1")"
  python3 -I - "$W/$1" "$2" "$3" <<'PY'
import struct, sys
p, kind, text = sys.argv[1:]
thin = lambda sub: struct.pack("<IIIIIIII", 0xFEEDFACF, 0x0100000C, sub, 6, 0, 0, 0, 0)
head = {"thin": thin(0x80000002), "arm64": thin(0), "fat": struct.pack(">II", 0xCAFEBABE, 2) + struct.pack(">IIIII", 0x0100000C, 0, 4096, 64, 12) + struct.pack(">IIIII", 0x0100000C, 0x80000002, 8192, 64, 12)}[kind]
open(p, "wb").write(head + b"\n" + text.encode() + b"\n")
PY
}
S='FIX __DATA __objc_data 0x8000 auth-rebase 0x9000 (div=0x61F8 ad=1 key=DA)'; P='FIX __DATA __objc_data 0x8000 rebase 0x9000'; O='FIX __DATA_CONST __got 0x4000 auth-bind (div=0x0000 ad=1 key=IA) div=0x61F80'
printf 'Package: x\nDepends: firmware (>= 15.0), y\n' > "$W/c15"; printf 'Package: x\nDepends: firmware (>= 16.0), y\n' > "$W/c16"; printf 'Package: x\n' > "$W/c0"
scan() { python3 -I classro-scan.py "$@" > "$W/out" 2>&1; rc=$?; }
make good/a.dylib fat "$P"; make good/b.dylib thin "$O"; make good/c.dylib arm64 "$S"; echo "div=0x61F8" > "$W/good/readme.txt"; ln -s /etc/hosts "$W/good/link"
scan "$W/good" "$W/c15"; check "plain pointers, other signatures, an arm64 file, a text and a link: GO, 2 files asked" "[ $rc = 0 ] && tail -1 '$W/out' | grep -qx 'CLASSRO: GO' && grep -q '^0 signed class_ro pointer(s) in 2 arm64e files' '$W/out'"
make bad/a.dylib fat "$P"; make bad/x/b.dylib fat "$S"$'\n'"$S"
scan "$W/bad" "$W/c15"; check "one file with two signed pointers: NO-GO, the file is named" "[ $rc = 1 ] && tail -1 '$W/out' | grep -qx 'CLASSRO: NO-GO' && grep -q '^SIGNED    2  x/b.dylib\$' '$W/out'"
scan "$W/bad" "$W/c0"; check "a control that names no lowest iPadOS: still NO-GO" "[ $rc = 1 ]"
scan "$W/bad" "$W/c16"; check "a package for iPadOS 16 and later: only said, GO" "[ $rc = 0 ] && grep -q '^2 signed' '$W/out'"
make unread/a.dylib fat "$P"; make unread/b.dylib fat UNREADABLE
scan "$W/unread" "$W/c15"; check "a file dyld_info cannot read: NO-GO, not a silent 0" "[ $rc = 2 ] && grep -q '^NOT READ  b.dylib' '$W/out' && tail -1 '$W/out' | grep -qx 'CLASSRO: NO-GO'"
mkdir "$W/empty"; scan "$W/empty" "$W/c15"; check "no arm64e file at all: NO-GO" "[ $rc = 2 ] && tail -1 '$W/out' | grep -qx 'CLASSRO: NO-GO'"
CLASSRO_DYLD_INFO=/nowhere/dyld_info scan "$W/good" "$W/c15"; check "a Mac without dyld_info: NO-GO" "[ $rc = 2 ] && grep -q 'could not be checked' '$W/out'"
mkdir -p "$W/p/data" "$W/p/ctl"; cp -R "$W/bad" "$W/p/data/var"; cp "$W/c15" "$W/p/ctl/control"; echo 2.0 > "$W/p/debian-binary"
(cd "$W/p/data" && tar -czf ../data.tar.gz .) && (cd "$W/p/ctl" && tar -czf ../control.tar.gz .) && (cd "$W/p" && ar rc "$W/x.deb" debian-binary control.tar.gz data.tar.gz)
scan "$W/x.deb"; check "a .deb as it is: unpacked and judged by its own control: NO-GO" "[ $rc = 1 ] && grep -q '^SIGNED    2  var/x/b.dylib\$' '$W/out'"
# the gate: its two sections run on their own, with the checks answering as told
awk '/^echo "== iPadOS 15 can load every class/{f=1} /^echo "== the Web Apps share/{f=0} f{print}' "$G" > "$W/sec.sh"
gate() {   # <the scan's last line> <its exit code> <the byte scan's PASS lines> <its exit code>
  mkdir -p "$W/tree/tools"; printf 'import sys\nprint("asked about " + " ".join(sys.argv[1:])); print("%s"); sys.exit(%s)\n' "$1" "$2" > "$W/tree/tools/classro-scan.py"
  printf 'echo "PASS  site check"; for i in $(seq 1 %s); do echo "PASS  deb: $i $AB_DEB logic=$AB_SKIP_LOGIC mtf=$AB_NO_MTF"; done; [ %s = 0 ] || echo "FAIL  deb: names tvtap"; exit %s\n' "$3" "$4" "$4" > "$W/tree/tools/test-appbridgeroute.sh"
  (TREE="$W/tree"; DEB=/given/package.deb; bad() { echo "  NO-GO: $*"; }; ok() { echo "  ok: $*"; }; . "$W/sec.sh")
}
check "the gate has both steps" "[ -s '$W/sec.sh' ] && grep -q 'app messages: only the kept names' '$W/sec.sh'"
gate "CLASSRO: GO" 0 4 0 > "$W/g"; check "the gate: both pass: ok, each asked about the package it was given" "[ \"\$(grep -c '^  ok: ' '$W/g')\" = 2 ] && ! grep -q NO-GO '$W/g' && grep -q 'asked about d c/control' '$W/g' && [ \"\$(grep -c '/given/package.deb logic=1 mtf=1' '$W/g')\" = 4 ]"
gate "CLASSRO: NO-GO" 1 4 0 > "$W/g"; check "the gate: signed pointers: NO-GO" "[ \"\$(grep -c 'NO-GO: signed class_ro' '$W/g')\" = 1 ] && [ \"\$(grep -c 'NO-GO:' '$W/g')\" = 1 ]"
gate "Traceback" 0 4 0 > "$W/g"; check "the gate: a scan that broke off: NO-GO" "grep -q 'NO-GO: signed class_ro' '$W/g'"
gate "CLASSRO: GO" 0 3 1 > "$W/g"; check "the gate: a debug name in the binaries: NO-GO, the line shown" "grep -q 'NO-GO: the byte scan' '$W/g' && grep -q 'FAIL  deb: names tvtap' '$W/g'"
gate "CLASSRO: GO" 0 0 0 > "$W/g"; check "the gate: a byte scan that did not look at the package: NO-GO" "grep -q 'NO-GO: the byte scan' '$W/g'"
check "test-appbridgeroute.sh still has four checks of a package" "[ \"\$(grep -o 'PASS  deb: ' test-appbridgeroute.sh | grep -c .)\" = 4 ]"
if [ -x /usr/bin/dyld_info ] && [ -n "${CR_DEB:-}" ]; then
  unset CLASSRO_DYLD_INFO; scan "$CR_DEB"; check "the real dyld_info on $(basename "$CR_DEB"): $(tail -2 "$W/out" | head -1)" "[ $rc = 0 ]"
else echo "SKIP  no package given (CR_DEB=<deb>), or no dyld_info on this Mac: the real scan is not run here"; fi
[ $fails = 0 ] && echo "test-classroscan: all checks pass" || { echo "test-classroscan: FAILED"; exit 1; }
