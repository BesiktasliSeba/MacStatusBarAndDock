#!/bin/bash
# Mac test of where a held-back first touch is sent again from (statusbar/TouchReplay.h, test-touchreplay.c; 1.7.4 item 8).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
clang -O2 -Wall -o "$W/ttr" test-touchreplay.c
"$W/ttr"
# 1.8.0 (release-1.8.0.md item 5): a still tap held back whose lift is on one of our menu bar's items is sent again there, at the screen's top edge
# too (the 20 pt edges stay the edges' own gestures elsewhere); never on the Lock Screen or the Cover Sheet, never for a swipe.
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; S="$W/sb0/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the menu bar's items count as a tap's place at the top edge: the item under the lift in a copy of the bar that shows" \
  "grep -q '            UIView \*barItem = !away && !path && !locked ? DMBarControlAtScreenPoint(lift) : nil;' $S && grep -q '            BOOL again = !path && (away || barItem) && !locked && held < 0.6 && moved < 30.0 && CACurrentMediaTime() > gDMTFReinjectUntil;' $S"
check "  ... the items: the logo, the menu titles, the lights, the icons and the clock, in a bar on the main screen that is up and not faded" \
  "awk '/^static UIView \*DMBarControlAtScreenPoint\(CGPoint p\) \{/{f=1} f&&/w.screen != main/{a=1} f&&/DMEffectiveAlpha\(fg\) < 0.5/{b=1} f&&/kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey,/{c=1} f&&/kVPNButtonKey, kWiFiButtonKey, kSpotButtonKey, kClockButtonKey, kBattButtonKey, kCCButtonKey, kPill16KBButtonKey, kPill16MicButtonKey, DM_AM_BUTTONS \};/{d=1} f&&/^}/{exit} END{exit !(a && b && c && d)}' $S"
[ $fails = 0 ] && echo "test-touchreplay: wiring checks pass" || { echo "test-touchreplay: wiring checks FAILED"; exit 1; }
