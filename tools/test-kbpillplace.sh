#!/bin/bash
# FEATURE: keyboard-pill
# test-kbpillplace.sh: the Keyboard Button on iPadOS 15 leaves the menu bar for a bar or a keyboard at once and comes back after a while without one, so
# a short change of heights or titles no longer sends the whole keyboard window down and up again: a bar flashing above the Dock (1089). The rule
# (common/KeyboardPillRule.h) with made-up heights and rhythms (test-kbpillplace.c), the decision of before on the same rows (it must fail), site checks
# on who asks the rule, made-to-fail copies. KPP_TREE: another tree, e.g. 1.9.5.3's (it must fail there).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/kbpillplace.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
T=${KPP_TREE:-..}
H=$T/common/KeyboardPillRule.h X=$T/statusbar/MSBDWindowCore.x L=$T/statusbar/MSBDBarLayout.x B=$T/appbridge/AppBridge.x
rc=0
build() {   # $1 folder with the header, $2 program, $3 more flags
  clang -O1 -std=c11 -Wall -Wextra -Werror -Wno-unused-function $3 -I"$1" -o "$2" test-kbpillplace.c 2> "$2.cc" || { cat "$2.cc"; return 1; }
}
mkdir -p "$W/real"; cp "$H" "$W/real/KeyboardPillRule.h" || { echo "FAIL  no $H"; exit 1; }
build "$W/real" "$W/t" "" || { echo "FAIL  the rule did not build"; exit 1; }
"$W/t" || rc=1
build "$W/real" "$W/ts" "-g -fsanitize=address,undefined -fno-sanitize-recover=undefined" && "$W/ts" > "$W/ts.out" 2>&1 && echo "PASS  the same rows with ASan and UBSan" || { [ $rc = 0 ] && { tail -5 "$W/ts.out"; echo "FAIL  the same rows with ASan and UBSan"; rc=1; }; }
build "$W/real" "$W/one" "-DONE_LOOK" || { echo "FAIL  the decision of before did not build"; exit 1; }
"$W/one" > "$W/one.out" 2>&1; n=$(grep -c '^FAIL' "$W/one.out")
if [ "$n" -ge 10 ]; then echo "PASS  the decision of before (one look) fails $n rows"; else echo "FAIL  the decision of before fails only $n rows"; rc=1; fi

echo "-- site checks"
fn() { awk -v h="$2" 'index($0, h) == 1 { f = 1; print; next } f { print } f && /^[}]/ { exit }' "$1"; }
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
PL=$(fn "$X" 'static void DMPlaceKeyboardPill(void) {'); IN=$(fn "$X" 'static void DMPlaceKeyboardPillIn(UIView *pillWindow, BOOL screenSpace, BOOL hardwareKeyboard, CGFloat keyboardH) {')
AD=$(fn "$B" 'static BOOL MABPillAdjustMenu(UIView *container, id input, CGRect *ioMenuFrame, CGPoint *outMenuAnchor) {')
check "the look asks the rule on iPadOS 15 with the switch on and a hardware keyboard only (16 to 18 and the switch off: the height as it was)" \
  "printf '%s\n' \"\$PL\" | grep -qF 'if (!pill15 || !hardwareKeyboard || DMTestFlag(\"/tmp/msb-pillplace-old\")) gPillPlace.out = 0;' \
   && printf '%s\n' \"\$PL\" | grep -qF 'if (!MSBDKeyboardPillInBar(&gPillPlace, pillH, gPillMenuOpen, front, CACurrentMediaTime())) pillH = MAX(pillH, 1.0);'"
check "SpringBoard's own fields and Spotlight are no bar of the app in front" \
  "printf '%s\n' \"\$PL\" | grep -qF 'uint32_t front = gPillTransientFloor > 0.0 ? 1u : keyboardH >= 1.0 ? 2u : MSBDKeyboardPill16SceneHash('"
check "the rule is asked before the first of the three windows is placed" \
  "printf '%s\n' \"\$PL\" | awk '/MSBDKeyboardPillInBar/ && !a { a = NR } /if \\(medusa\\) DMPlaceKeyboardPillIn/ { b = NR } END { exit !(a && b && a < b) }'"
check "a bar or keyboard that comes stands in its place at once (no flight down from the menu bar)" \
  "printf '%s\n' \"\$IN\" | grep -qF 'BOOL snapMenu = (menuOpen != wasMenuOpen) || (!move && keyboardH >= 1.0'"
check "no room for a moment keeps the last place, and a turned screen forgets it" \
  "printf '%s\n' \"\$IN\" | grep -qF 'targetX = MSBDKeyboardPillHeldX(&gPillPlace, targetX, CACurrentMediaTime());' && printf '%s\n' \"\$IN\" | grep -qF 'if (gPillPlaceWidth != screen.width) { gPillPlaceWidth = screen.width; gPillPlace.x = 0.0;'"
check "only a bar on the iPad's own screen says where the icons start" \
  "grep -F 'gStatusIconsLeft = rtl ? 0.0 : left;' \"\$L\" | grep -qF '(!fg.window.screen || fg.window.screen == [UIScreen mainScreen]'"
check "the app tells of its button's menu at the bottom too" \
  "printf '%s\n' \"\$AD\" | awk '/if \\(!MSBDKeyboardPillPosUnpack/ { f = 1 } f && /MABPillMenuSetOpen\\(YES\\);/ { ok = 1 } f && /return NO;/ { exit } END { exit !ok }'"

echo "-- made-to-fail copies of the rule"
k=0
plant() {   # $1 what, $2 sed expression on the header
  k=$((k + 1)); mkdir -p "$W/p$k"
  sed -E "$2" "$H" > "$W/p$k/KeyboardPillRule.h"
  if cmp -s "$W/p$k/KeyboardPillRule.h" "$H"; then echo "FAIL  copy \"$1\": nothing changed"; rc=1; return; fi
  build "$W/p$k" "$W/p$k/t" "" || { echo "FAIL  copy \"$1\": did not build"; rc=1; return; }
  if "$W/p$k/t" > "$W/p$k/out" 2>&1; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/p$k/out") rows)"; fi
}
plant "back at once" 's/^(#define kMSBDKeyboardPillBackWait +)0\.5/\10.0/'
plant "no longer wait for the app whose bar it was" 's/^(#define kMSBDKeyboardPillBackWaitSame +)5\.0/\10.5/'
plant "never back in the app whose bar it was" 's/^(#define kMSBDKeyboardPillBackWaitSame +)5\.0/\1500.0/'
plant "the long wait for every app" 's/\(p->wideApp && p->wideApp == app\) \?/(p->wideApp) ?/'
plant "a full keyboard counts as the app's wide bar" 's/^(#define kMSBDKeyboardPillBarMax +)150\.0/\15000.0/'
plant "a bar with the app's own keys above it counts as a keyboard" 's/^(#define kMSBDKeyboardPillBarMax +)150\.0/\1100.0/'
plant "the last look says whose bar it was" 's/^(#define kMSBDKeyboardPillOwnerWait +)1\.5/\10.0/'
plant "the first app keeps the bar for ever" 's/^(#define kMSBDKeyboardPillOwnerWait +)1\.5/\1500.0/'
plant "the wait is not started again by a new bar" 's/^        p->smallSince = 0\.0;$/        ;/'
plant "the open menu is not waited for" 's/^    if \(menuOpen\) \{$/    if (0 \&\& menuOpen) {/'
plant "no room for one look sends it down" 's/^(#define kMSBDKeyboardPillRoomWait +)0\.5/\10.0/'
plant "it stays for ever where there is no room" 's/^(#define kMSBDKeyboardPillRoomWait +)0\.5/\1500.0/'
[ $rc = 0 ] && echo "test-kbpillplace: all pass" || echo "test-kbpillplace: FAILED"
exit $rc
