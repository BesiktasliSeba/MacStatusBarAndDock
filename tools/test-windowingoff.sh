#!/bin/bash
# test-windowingoff.sh -- an app icon's tap goes by the Enable Windowing switch, not by the old picker's "Off" alone (652). TREE=<dir>: another tree, e.g.
# the code before the fix with OLD=1: it must fail.
cd "$(dirname "$0")" || exit 1
D=${TREE:-..}/statusbar; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
build() { mkdir -p "$2"; { echo 'static BOOL gWindowingRan; static int gDMWindowingCache = -1; static CFTimeInterval gDMWindowingCacheAt = 0;'; for f in 'static BOOL DMWindowingEnabled(void) {' 'static BOOL DMWindowingIsOff(void) {'; do awk -v h="$f" 'index($0, h) == 1 {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}$/) {exit}' "$1"; done; grep '^MSBD_INTERNAL void MSBDWin_DMWindowingNoteStart(void) {' "$1"; } > "$2/wo-real.inc"
  clang -fobjc-arc -Wall -Werror -Wno-unused-function ${OLD:+-DOLD} -framework Foundation -framework QuartzCore -I"$2" -o "$2/t" test-windowingoff.m; }
C=$D/MSBDWindowCore.x
build "$C" "$W/real" && "$W/real/t" || fails=1
if grep -qF 'if (DMWindowingIsOff() && DMAerialInstalled() && DMAerialToggleOn()) {' "$C" && grep -qF 'if ((MSBDWin_DMWindowingIsOff() && DMAerialInstalled() && DMAerialToggleOn())' "$D/MSBDInputRouter.x"; then echo "PASS  both taps (15 and 16, 17 and later) ask it"; else echo "FAIL  a tap asks the old picker"; fails=1; fi
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" "$C" > "$d/c.x"; cmp -s "$d/c.x" "$C" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.x" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught"; fi; }
  mtf "a loaded engine is taken as gone at once, as up to 1.9.5.2 (694)" 's/    if \(!on && gWindowingRan && MSBDStage_DMSMThirdPartyLoaded\(\)\) on = YES;\n//'
  mtf "turned off for good only with nothing loaded" 's/if \(!on && gWindowingRan && /if (!on \&\& /'
  mtf "the old picker alone" 's/return !gStockBar && !DMWindowingEnabled\(\); \}/return [gEnginePref isEqualToString:@"off"]; }/'
  mtf "the stock status bar counts as off" 's/return !gStockBar && !DMWindowingEnabled\(\); \}/return !DMWindowingEnabled(); }/'
fi
[ $fails = 0 ] && echo "test-windowingoff: all pass" || { echo "test-windowingoff: FAILED"; exit 1; }
