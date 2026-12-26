#!/bin/bash
# test-menuroom.sh -- on iPadOS 15 the first menu, card or About after a turn fits the screen (649). TREE=<dir>: another tree, e.g. the code before the fix:
# it must fail.
cd "$(dirname "$0")" || exit 1
D=${TREE:-..}/statusbar; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() { mkdir -p "$2"; { fn "$1" 'static CGFloat DMMenuHostHeight(UIView *host) {'; fn "$1" 'MSBD_MENU_BAR_SHARED UIView *DMMakeBarMenuPanel('; } > "$2/mr-real.inc"; grep -q MakeBarMenuPanel "$2/mr-real.inc" || { echo "FAIL  the function was not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -framework CoreGraphics -I"$2" -o "$2/t" test-menuroom.m; }
build "$D/MSBDMenuWindow.x" "$W/real" && "$W/real/t" || fails=1
M=$D/MSBDSystemMenus.m
if [ "$(grep -c 'DMMenuHostHeight(host) - ' "$M")" = 3 ] && ! grep -qE 'DMLAMakeCard\(uids, host\.bounds|MAX\(200\.0, host\.bounds' "$M"; then echo "PASS  the Live Activity card and About ask the same"; else echo "FAIL  the Live Activity card and About measure the window of before the turn"; fails=1; fi
B=$(fn "$D/MSBDControlCenterToday.x" 'static BOOL DMOpenTodayPanel(UIButton *clockBtn) {')
if grep -qF 'hostH = MSBDCoreMenuHostHeight(host);' <<< "$B" && ! grep -qE 'host\.bounds\.size\.(width|height)' <<< "$B"; then echo "PASS  the clock's panel too (681)"; else echo "FAIL  the clock's panel measures the window of before the turn"; fails=1; fi
if [ -z "${TREE:-}" ]; then
  sed 's/if (host == gMenuWindow && \(\[NSProcessInfo.*\) < 16)/if (0 \&\& \1 < 16)/' "$D/MSBDMenuWindow.x" > "$W/c.x"
  if cmp -s "$W/c.x" "$D/MSBDMenuWindow.x"; then echo "FAIL  mtf: the copy did not change"; fails=1; elif ! build "$W/c.x" "$W/m" > "$W/b.txt" 2>&1; then echo "FAIL  mtf: did not build"; head -3 "$W/b.txt"; fails=1
  elif "$W/m/t" > "$W/o.txt"; then echo "FAIL  mtf the hidden window's own height, as up to 1.9.5.2: not caught"; fails=1; else echo "PASS  mtf the hidden window's own height, as up to 1.9.5.2: caught"; fi
fi
[ $fails = 0 ] && echo "test-menuroom: all pass" || { echo "test-menuroom: FAILED"; exit 1; }
