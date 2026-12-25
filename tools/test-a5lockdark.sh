#!/bin/bash
# FEATURE: aerial
# test-a5lockdark.sh: Aerial 5's windows come back after the screen was off on an iPad that reports no lock (no passcode), also when the screen was
# dark for less than a second: at rest no look of ours runs in the dark then (1.9.5.2, reader 587). DMAerial5WatchLock is cut out of
# statusbar/MSBDLegacyEngines.x and played with a clock of its own; made-to-fail copies must fail.
cd "$(dirname "$0")" || exit 1
S=../statusbar/MSBDLegacyEngines.x
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-a5lockdark.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
play() {   # $1 the source, $2 the program
  awk '/^static void DMAerial5WatchLock\(void\) \{/{on=1} on{print} on&&/^}/{exit}' "$1" > "$2.inc"
  clang -fobjc-arc -framework Foundation -DWATCH_INC="\"$2.inc\"" -o "$2" test-a5lockdark.m 2> "$2.txt" || { head -5 "$2.txt"; return 3; }
  "$2"
}
play "$S" "$W/new" || fails=1
caught() {
  sed "$2" "$S" > "$W/m.src"; cmp -s "$S" "$W/m.src" && { echo "FAIL  the made-to-fail copy is unchanged: $1"; fails=1; return; }
  local rc=0; play "$W/m.src" "$W/m" > "$W/m.log" || rc=$?
  if [ $rc = 1 ]; then echo "PASS  caught: $1 ($(grep '^FAIL' "$W/m.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught (rc $rc): $1"; fails=1; fi
}
caught "the dark seen only by a look that runs in it" 's/^    if (gDMScreenOff || (ranAt > 0 \&\& gDMScreenOffAt > ranAt)) offSeen = YES;/    if (gDMScreenOff) offSeen = YES;/'
caught "an old dark counted at the very first look" 's/(ranAt > 0 \&\& gDMScreenOffAt > ranAt)/(gDMScreenOffAt > ranAt)/'
caught "every look counts the same dark again" 's/^    ranAt = now;$/    if (!ranAt) ranAt = now;/'
[ $fails = 0 ] && echo "test-a5lockdark: all pass" || echo "test-a5lockdark: FAILED"
exit $fails
