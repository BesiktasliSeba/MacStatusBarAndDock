#!/bin/bash
# test-forcequitalone.sh -- Force Quit from an icon's menu while the status bar part does not run (679). TREE=<dir>: another tree, e.g. the code before the
# fix: it must fail.
cd "$(dirname "$0")" || exit 1
T=${TREE:-..}; S=$T/forcequitmenu/ForceQuitMenu.x; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
build() { mkdir -p "$2"; for f in 'static BOOL FQMethodHasBareTypes(' 'static int FQPid(NSString *bundleID) {' 'static void removeFromAppSwitcher(' 'static void FQForceQuit('; do awk -v h="$f" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; done | sed 's/%c(\([A-Za-z]*\))/objc_getClass("\1")/' > "$2/fq-real.inc"
  grep -q FQForceQuit "$2/fq-real.inc" || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -I"$2" -o "$2/t" test-forcequitalone.m; }
build "$S" "$W/real" && "$W/real/t" || fails=1
C=$T/statusbar/MSBDWindowCore.x
if grep -qF 'BOOL MSBDForceQuitReady(void) { return gQuitHooksIn; }' "$C" && awk '/^static void DMHookQuitTapHold\(void\) \{/{f=1} f{print} f && /^}/{exit}' "$C" | grep -qF 'gQuitHooksIn = YES;'; then echo "PASS  the status bar part says it is ready once its quit hooks are in"; else echo "FAIL  the status bar part does not say whether it runs"; fails=1; fi
if [ -z "${TREE:-}" ]; then
  mtf() { k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; perl -0pe "$2" "$S" > "$d/c.x"; cmp -s "$d/c.x" "$S" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.x" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    ( "$d/t" > "$d/o.txt" 2>&1; echo $? > "$d/rc"; echo "$1" > "$d/name" ) & }
  mtf "the shared card goes, as up to 1.9.5.2" 's/if \(MSBDQuitTakesFromCard\(others\)\) \[itemsToDelete/[itemsToDelete/'
  mtf "the second look does not see that it was opened again" 's/if \(now > 0 && now != was\) return;/if (0 \&\& now != was) return;/'
  mtf "a part that is switched off is used, as up to 1.9.5.2" 's/if \(forceQuit && ready && ready\(\)\)/if (forceQuit)/'
  wait; for d in "$W"/m*; do [ -f "$d/rc" ] || continue; if [ "$(cat "$d/rc")" != 0 ] && grep -q '^test-forcequitalone: ' "$d/o.txt"; then echo "PASS  mtf $(cat "$d/name"): caught"; else echo "FAIL  mtf $(cat "$d/name"): not caught"; fails=1; fi; done
fi
[ $fails = 0 ] && echo "test-forcequitalone: all pass" || { echo "test-forcequitalone: FAILED"; exit 1; }
