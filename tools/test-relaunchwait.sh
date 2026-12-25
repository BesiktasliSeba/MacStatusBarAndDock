#!/bin/bash
# test-relaunchwait.sh: Relaunch opens an app again once it has ended, also one that takes its time (statusbar/MSBDSystemUtilities.m DMMemRelaunchBegin, its
# look, its step and the exit that ends the wait: the real code on a clock of the test's own, test-relaunchwait.m), and made-to-fail copies.
# RLW_M=<file>: another MSBDSystemUtilities.m, e.g. that of 1.9.5 (the test must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
M=${RLW_M:-../statusbar/MSBDSystemUtilities.m}; rc=0
build() {   # $1 MSBDSystemUtilities.m: from the relaunch's own words to its exit note (the part of it that is the relaunch's)
  awk '/^static NSMutableDictionary<NSString \*, NSNumber \*> \*gMemRelaunchWaiting = nil;/ {f=1} f && /^    BOOL wasUserOpened = / {print "}"; exit} f {print}' "$1" > "$W/relaunch.inc"
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-value -I"$W" -framework Foundation -o "$W/t" test-relaunchwait.m 2> "$W/cc.txt"
}
build "$M" || { head -20 "$W/cc.txt"; echo "FAIL  test-relaunchwait.m does not build"; exit 1; }
"$W/t" || rc=1
[ -z "${RLW_M:-}" ] || exit $rc
echo "== made-to-fail copies"
n=0
bad() {   # $1 what, $2 sed
  n=$((n + 1)); sed -E "$2" "$M" > "$W/bad.m"
  if cmp -s "$M" "$W/bad.m"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/bad.m"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if "$W/t" > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "given up after 2.2 s (1.9.5)" 's/asked\.doubleValue < 10\.0\) \{ DMMemRelaunchLook/asked.doubleValue < 0.0) { DMMemRelaunchLook/'
bad "waited for without an end" 's/asked\.doubleValue < 10\.0\) \{ DMMemRelaunchLook/asked.doubleValue < 1e9) { DMMemRelaunchLook/'
bad "a first ask gives up a second one" 's/if \(!\[gMemPendingRelaunch\[bid\] isEqual:asked\]\) return;/if (!gMemPendingRelaunch[bid]) return;/; s/asked\.doubleValue < 10\.0\) \{ DMMemRelaunchLook/asked.doubleValue < 2.0) { DMMemRelaunchLook/'
bad "the user's own open does not end the wait" 's/^        if \(pid && pid != was\) .*$//'
bad "opened over an app that still runs" 's/if \(step == MSBDRelaunchWaitsForExit\) \{/if (0) {/'
bad "a later quit by the user counts for nothing" 's/^        else if \(CACurrentMediaTime\(\) - began\.doubleValue > 0\.1\) \{/        else if (0) {/'
bad "Relaunch's own quit, noted in two steps, is taken for the user's" 's/began\.doubleValue > 0\.1\) \{/began.doubleValue >= 0) {/'
bad "a refused quit is waited for too" 's/if \(pid && gMemPendingRelaunch\[own\] && /if (pid \&\& /'
bad "a second Relaunch takes the first one's quit for its own" 's/^    \[gMemPendingRelaunch removeObjectForKey:\[@"quit\|" stringByAppendingString:bid\]\];   \/\/ \(its own quit is still to come\)$//'
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-relaunchwait: PASS" || echo "test-relaunchwait: FAIL"
exit $rc
