#!/bin/bash
# FEATURE: tv-desktop
# test-tveditmenu.sh -- the Edit menu of a display's own bar is about what is in use on that display: our window there, or nobody, never the app in front on
# the iPad (660). The real function, cut out of statusbar/MSBDAppMenusHost.x. TEM_X=<file>: another copy, e.g. 1.9.5's: it must fail there.
cd "$(dirname "$0")" || exit 1
X=${TEM_X:-../statusbar/MSBDAppMenusHost.x}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
run() {   # $1 a copy of the file, $2 dir: 0 all pass, 1 a row fails, 2 no build
  mkdir -p "$2"; fn "$1" 'MSBD_MENU_BAR_SHARED void DMOpenEditMenu(UIButton *btn) {' > "$2/editmenu-real.inc"
  [ -s "$2/editmenu-real.inc" ] || { echo "the function is not found"; return 2; }
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-undef -I ../common -I "$2" -framework Foundation -o "$2/t" test-tveditmenu.m 2> "$2/cc.txt" || { head -12 "$2/cc.txt"; return 2; }
  "$2/t"
}
run "$X" "$W/real"; case $? in 0) ;; 1) fails=1;; *) echo "FAIL  the test does not build"; exit 1;; esac
[ -z "${TEM_X:-}" ] || exit $fails
mtf() {   # $1 name, $2 a perl substitution
  local d="$W/m$((++k))"; mkdir -p "$d"; perl -0pe "$2" "$X" > "$d/copy.x"
  cmp -s "$X" "$d/copy.x" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
  run "$d/copy.x" "$d/b" > "$d/out.txt"; case $? in 1) echo "PASS  mtf $1: caught ($(grep -c '^FAIL' "$d/out.txt") rows)";; 0) echo "FAIL  mtf $1: not caught"; fails=1;; *) cat "$d/out.txt"; echo "FAIL  mtf $1: no build"; fails=1;; esac
}
k=0
mtf "our window on the display is not asked (up to 1.9.5.1)" 's/        if \(DM_DISPDESK && MSBDDeskIsView\(btn\)\) nw = MSBDDisplayWinActiveNow\(\);[^\n]*\n//'
mtf "no app on the display: the one in front on the iPad (up to 1.9.5.1)" 's/    if \(onTV && !barApp\) \{ targetApp = nil; activeBundle = nil; \}\n//'
mtf "the iPad's bar asks the display's window too" 's/if \(DM_DISPDESK && MSBDDeskIsView\(btn\)\) nw = /if (DM_DISPDESK) nw = /'
[ $fails = 0 ] && echo "test-tveditmenu.sh: all checks pass" || { echo "test-tveditmenu.sh: FAILED"; exit 1; }
