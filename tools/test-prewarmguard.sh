#!/bin/bash
# test-prewarmguard.sh: the prewarm block's own crash guard in dasd (prewarmblock/PrewarmBlock.x): off after three starts that die young, one more try a day
# later, then off until the next install. Its real code on a clock of the test's own (test-prewarmguard.m), the installer's part of it, made-to-fail copies.
# PWG_X=<file>: another PrewarmBlock.x, e.g. that of 1.9.5 (the test must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
X=${PWG_X:-../prewarmblock/PrewarmBlock.x}; rc=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
build() {   # $1 PrewarmBlock.x
  { echo 'static time_t gThisStart = 0;'; for f in 'static void ForgetThisStart(void) {' 'static BOOL StaysOff(time_t now) {' 'static BOOL SelfDisabledByCrashLoop(void) {'; do fn "$1" "$f"; done; } > "$W/guard.inc"
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -I"$W" -framework Foundation -o "$W/t" test-prewarmguard.m 2> "$W/cc.txt"
}
export PWG_DIR=$W
echo "== the real code"
build "$X" || { head -20 "$W/cc.txt"; echo "FAIL  test-prewarmguard.m does not build"; exit 1; }
"$W/t" || rc=1
[ -z "${PWG_X:-}" ] || exit $rc
echo "== the sites"
site() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
site "the guard is asked before anything is hooked, and a start that lived 30 s is taken off the count" \
  "fn $X '%ctor {' | awk '/if \\(SelfDisabledByCrashLoop\\(\\)\\)/{a=NR} /30 \\* NSEC_PER_SEC.*ForgetThisStart\\(\\);/{b=NR} /MSHookMessageEx/{if (!h) h=NR} END{exit !(a && a < b && b < h)}'"
for k in Off Starts Again; do
  site "an install and a removal clear ...PrewarmBlock$k.txt" "grep -q 'PrewarmBlock$k.txt\"' $X && [ \$(grep -c 'rm -f .*PrewarmBlock$k.txt' ../layout/DEBIAN/postinst) = 1 ] && [ \$(grep -c 'rm -f .*PrewarmBlock$k.txt' ../layout/DEBIAN/postrm) = 1 ]"
done
echo "== made-to-fail copies"
n=0
bad() {   # $1 what, $2 sed
  n=$((n + 1)); sed -E "$2" "$X" > "$W/bad.x"
  if cmp -s "$X" "$W/bad.x"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/bad.x"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if "$W/t" > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "off for good at once (1.9.5)" 's/^    if \(!known \|\| now/    if (1 || !known || now/'
bad "tried again at every start" 's/now - \(time_t\)at < 86400/now < (time_t)at/'
bad "tried again every day" 's/ \|\| access\(kAgainFile, F_OK\) == 0\) return YES;/) return YES;/'
bad "the try is not over when a start lives" 's/^    unlink\(kAgainFile\);$//'
bad "a switch-off without a time is tried again" 's/^    if \(!known \|\| now/    if ((0 \&\& !known) || now/'
bad "three young starts do not switch it off" 's/if \(n >= 3\) \{/if (n >= 9) {/'
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-prewarmguard: PASS" || echo "test-prewarmguard: FAIL"
exit $rc
