#!/bin/bash
# FEATURE: tv-desktop-sm-windows
# The wheel over a Finder, TextEdit or Activity Monitor window of ours on an external display, behind the active app there (iPadOS 16 to 18): nothing scrolled.
# The code is cut out of statusbar/SceneDesktop.h and statusbar/MSBDInputRouter.x (SDS_DIR: another statusbar folder, e.g. the code before the repair) and run
# with stand-ins (test-scenedeskscroll.m); then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-scenedeskscroll.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
D=${SDS_DIR:-../statusbar}
fails=0
build() {   # $1 the folder of the two files, $2 its own folder
  mkdir -p "$2"
  { grep '^MSBD_INTERNAL UIWindow \*MSBDSceneDeskScrollLayer(' "$1/SceneDesktop.h"
    awk '/^static BOOL DMSceneDeskScrollIsOurs\(/ {f=1} /^static id \(\*o_DMScrollWS\)/ {f=1} /^static void DMScrollRoutingInit/ {exit} f {print} f && /^}/ {f=0}
         /^static os_unfair_lock gDMScrollWSLock|^static void \*gDMScrollWSHID|^static BOOL gDMScrollRouted/ {if (!f) print} /^static id DMScrollWSWindow\(/ && !f {f=1; print}' "$1/MSBDInputRouter.x"; } > "$2/real.inc"
  grep -q '^static id DMScrollWSWindow(' "$2/real.inc" && grep -q 'MSBDSceneDeskScrollLayer(UIWindow' "$2/real.inc" || { echo "FAIL  $1: the scroll's code could not be cut out"; return 99; }
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$2" -I. -framework Foundation -o "$2/t" test-scenedeskscroll.m 2> "$2/cc.txt" || { cat "$2/cc.txt"; echo "FAIL  the cut code did not build"; return 99; }
  "$2/t"
}
build "$D" "$W/real" || fails=1
if [ -z "${SDS_DIR:-}" ] && [ $fails = 0 ]; then
  mtf() {   # $1 number, $2 name, $3 file, $4 exact old text, $5 new text; its result line in $W/m<n>.txt (two at a time)
    local d="$W/m$1" out rc
    mkdir -p "$d"; cp "$D/SceneDesktop.h" "$D/MSBDInputRouter.x" "$d/"
    python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); assert s.count(sys.argv[2])==1; open(p,"w").write(s.replace(sys.argv[2],sys.argv[3]))' "$d/$3" "$4" "$5" 2>/dev/null || { echo "FAIL  made-to-fail ($2): its line is not there once" > "$W/m$1.txt"; return; }
    out=$(build "$d" "$d"); rc=$?
    if [ $rc = 1 ] && printf '%s\n' "$out" | grep -q '^FAIL'; then echo "PASS  made-to-fail ($2): caught"; else echo "FAIL  made-to-fail ($2): not caught (exit $rc)"; fi > "$W/m$1.txt"
  }
  mtf 1 "the window's scene is asked for its screen (before the repair)" SceneDesktop.h '!gSDWinsWin.hidden && SDOn(named) ? gSDWinsWin : nil; }' '!gSDWinsWin.hidden && named.windowScene.screen == gSDScreen ? gSDWinsWin : nil; }' &
  mtf 2 "one movement scrolls twice" MSBDInputRouter.x 'return MSBDSceneDeskScrollOnce(&last, event.timestamp, (__bridge const void *)named);' '(void)last; return YES;' &
  wait
  mtf 3 "any display's scroll" SceneDesktop.h '!gSDWinsWin.hidden && SDOn(named) ? gSDWinsWin : nil; }' '!gSDWinsWin.hidden && gSDScreen ? gSDWinsWin : nil; }' &
  mtf 4 "the Dock's scroll too" MSBDInputRouter.x '![to isEqualToString:@"_UISystemGestureWindow"] && ![to containsString:@"SwitcherWindow"]' 'to == nil' &
  wait
  cat "$W"/m[0-9].txt; grep -q '^FAIL' "$W"/m[0-9].txt && fails=1
fi
[ $fails = 0 ] && echo "test-scenedeskscroll: all checks pass" || { echo "test-scenedeskscroll: checks FAILED"; exit 1; }
