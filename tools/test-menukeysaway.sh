#!/bin/bash
# FEATURE: menu-keys-in-app
# Esc after Minimize All Windows (18.5): the menus of the bar leave the keyboard with the app in front (test-menukeys); SpringBoard's focus still named the
# app whose window had just gone, so the menu's keys went to an app that gets none and Esc closed nothing. The functions are cut out of
# statusbar/MSBDMenuWindow.x (MKA_X: another copy, e.g. the code before the repair) and run with stand-ins (test-menukeysaway.m); then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-menukeysaway.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
X=${MKA_X:-../statusbar/MSBDMenuWindow.x}
fails=0
FN='/^static BOOL gMenuKeysInApp = NO;/ || /^static void DMMenuKeysPublish\(/ {f=1} /^static void \(\*o_OverlayPressesBegan\)/ {exit} f {print}'
build() {   # $1 the .x file, $2 its folder
  mkdir -p "$2"
  awk "$FN" "$1" > "$2/real.inc"
  grep -q '^static BOOL DMMenuKeysBegin(void) {' "$2/real.inc" || { echo "FAIL  $1: the menu's keys could not be cut out"; return 99; }
  local look=; grep -q '^static void DMMenuKeysLook(void) {' "$2/real.inc" && look=-DHAS_LOOK
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration $look -I"$2" -I. -framework Foundation -o "$2/t" test-menukeysaway.m 2> "$2/cc.txt" || { cat "$2/cc.txt"; echo "FAIL  the cut code did not build"; return 99; }
  "$2/t"
}
build "$X" "$W/real" || fails=1
if [ -z "${MKA_X:-}" ] && [ $fails = 0 ]; then
  mtf() {   # $1 number, $2 name, $3 exact old text, $4 new text; its result line in $W/m<n>.txt (all at once: they do not touch each other)
    local d="$W/m$1" out rc
    mkdir -p "$d"
    python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[3])==1; open(sys.argv[2],"w").write(s.replace(sys.argv[3],sys.argv[4]))' "$X" "$d/x.x" "$3" "$4" 2>/dev/null || { echo "FAIL  made-to-fail ($2): its line is not there once" > "$W/m$1.txt"; return; }
    out=$(build "$d/x.x" "$d"); rc=$?
    if [ $rc = 1 ] && printf '%s\n' "$out" | grep -q '^FAIL'; then echo "PASS  made-to-fail ($2): caught"; else echo "FAIL  made-to-fail ($2): not caught (exit $rc)"; fi > "$W/m$1.txt"
  }
  mtf 1 "an app in the background still gets the keys" 'if (!bundle.length || DMMenuKeysSceneAway(scene)) return nil;' 'if (!bundle.length) return nil;' &
  mtf 2 "settings without the question count as away" 'return MSBDFocusHas(settings, fg, @"B@:") && !' 'return !MSBDFocusHas(settings, fg, @"B@:") || !' &
  wait
  mtf 3 "no look again while the menu is open" '    if (app) { gMenuKeysApp = app; DMMenuKeysPublish(' '    if (1) { DMMenuKeysPublish(' &
  mtf 4 "the lease ends and nobody takes the keys" '    DMOverlayFocus(YES, DMOverlayKeysWindow());
}
// A menu of the bar opens' '}
// A menu of the bar opens' &
  wait
  cat "$W"/m[0-9].txt; grep -q '^FAIL' "$W"/m[0-9].txt && fails=1
fi
[ $fails = 0 ] && echo "test-menukeysaway: all checks pass" || { echo "test-menukeysaway: checks FAILED"; exit 1; }
