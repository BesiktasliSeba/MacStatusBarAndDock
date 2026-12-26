#!/bin/bash
# test-lockedagain.sh -- the iPad locked again right after an unlock: no app is woken and no window opened in the dark (677). TREE=<dir>: another tree, e.g.
# the code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
D=${TREE:-..}/statusbar; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}$/) {exit}' "$1"; }
build() { mkdir -p "$3"; { fn "$1" 'static BOOL DMAwayAgain(void) {'; fn "$1" 'static void DMBackAfterScreenOff('; fn "$2" 'static void DMAerial5RestoreAfterLock('; } > "$3/la-real.inc"; grep -q RestoreAfterLock "$3/la-real.inc" || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -framework Foundation -framework QuartzCore -I"$3" -o "$3/t" test-lockedagain.m; }
C=$D/MSBDCoreInit.x; L=$D/MSBDLegacyEngines.x
build "$C" "$L" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k" c=$C l=$L; mkdir -p "$d"; if [ "$2" = C ]; then perl -0pe "$3" "$C" > "$d/c"; c=$d/c; cmp -s "$d/c" "$C" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }; else perl -0pe "$3" "$L" > "$d/c"; l=$d/c; cmp -s "$d/c" "$L" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }; fi
    build "$c" "$l" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }; ( "$d/t" > "$d/o.txt" 2>&1; echo $? > "$d/rc"; echo "$1" > "$d/name" ) & }
  mtf "the apps are woken in the dark, as up to 1.9.5.2" C 's/static BOOL DMAwayAgain\(void\) \{ return [^}]*\}/static BOOL DMAwayAgain(void) { return NO; }/'
  mtf "Aerial's window loses the lock's mark" L 's/            if \(MSBDCoreIsScreenOff\(\) \|\| DMLockUp\(DMSBManager\("SBLockScreenManager"\)\)\) \{ lastAt = -10; return; \}[^\n]*\n//'
  mtf "the next unlock within a second is not heard" L 's/\{ lastAt = -10; return; \}   \/\/ \(locked again/{ return; }   \/\/ (locked again/'
  wait; for d in "$W"/m*; do [ -f "$d/rc" ] || continue; if [ "$(cat "$d/rc")" != 0 ] && grep -q '^test-lockedagain: ' "$d/o.txt"; then echo "PASS  mtf $(cat "$d/name"): caught"; else echo "FAIL  mtf $(cat "$d/name"): not caught"; fails=1; fi; done
fi
[ $fails = 0 ] && echo "test-lockedagain: all pass" || { echo "test-lockedagain: FAILED"; exit 1; }
