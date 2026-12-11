#!/bin/bash
# FEATURE: finder-native
# Mac test of our own windows' traffic lights (Finder, TextEdit: statusbar/NativeWindow.h), 1.8.3.1, GitHub #11: in Finder's Trash on an iPad
# with 16.3.1 the red and yellow lights sat 4 pt left of and 20 pt above their places, green where it belongs. The window's layout found each
# light's dot as its button's first subview; with an assistive feature running, UIKit puts a view of its own first in the red and yellow buttons
# when the light group reads their labels (green's label is set before), so those two dots were never centred and stayed where they were made,
# at the top left of their 20 x 52 cells. Seen on the M1 (15.6.1) with Full Keyboard Access on: red and yellow at (-4, -20), green right.
set -e
cd "$(dirname "$0")"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
W=$(mktemp -d); L="$W/L"; trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' ../statusbar/StatusBar.x; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' ../statusbar/StatusBar.x; } > "$W/StatusBar-m09.x"
N=../statusbar/MSBDNativeWindowFinder.m; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/StatusBar-m09.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/StatusBar-m09.x"; } > "$W/sb0/StatusBar.x"; S="$W/sb0/StatusBar.x"; SM="$W/m08view.x"
awk '/_lights.frame = CGRectMake\(8.0, 0, kLightCell \* 3.0, th\);/{f=1} f{print} f&&/^}/{exit}' $N > "$L"

check "the window's layout centres each light's own dot (kept from -init in _dots) in its button's cell" \
  "grep -q 'for (UIView \\*dot in _dots) {' \"$L\" && grep -q 'UIView \\*btn = dot.superview;' \"$L\" \
   && grep -q 'btn.frame = CGRectMake(btn.tag \\* kLightCell, 0, kLightCell, th);' \"$L\" && grep -q 'dot.center = CGPointMake(kLightCell / 2.0, th / 2.0);' \"$L\" \
   && grep -q '_dots = dots;' $N && grep -q '\\[buttons addObject:b\\]; \\[dots addObject:dot\\];' $N"
check "  ... and never finds a dot by its place among a button's subviews (UIKit may put its own view there first)" \
  "! (awk '/^\\/\\/ ---- NativeWindow ----/{f=1} /^\\/\\/ ---- Finder & ICleanerPanel ----/{exit} f' $N | grep -n 'subviews.firstObject' | grep -v -E 'UIView \\*grip = g.subviews.firstObject;' | grep -q .)"
check "  ... the dots as made (12 pt at the top left of a 20 x 52 cell) are where the report saw red and yellow: 4 pt left, 20 pt up" \
  "python3 -I -c 'cell, th, dot = 20.0, 52.0, 12.0; made = (dot / 2, dot / 2); centred = (cell / 2, th / 2); import sys; sys.exit(0 if (made[0] - centred[0], made[1] - centred[1]) == (-4.0, -20.0) else 1)' \
   && grep -q 'static const CGFloat kLightCell = 20.0;' $S && grep -q 'static const CGFloat kLightDot = 12.0;' $S && grep -q 'self.titleBarHeight = 52.0;' $N"
# The other sets of lights keep each dot as they make it (review 1.8.3.1 L4): Aerial's stage lights and our Stage Manager title bar found it
# again as its button's first subview, before the light group read any label -- safe then, but one look later in a layout would bring #11 back.
check "the other lights keep each dot as made, in the loop that makes it, and never look it up among a button's subviews (Aerial's stage lights, our Stage Manager title bar)" \
  "awk '/^- \\(instancetype\\)initWithStage:\\(UIView \\*\\)stage \\{/{f=1} f{print} f&&/^}/{exit}' $S | grep -q '\\[buttons addObject:b\\]; \\[dots addObject:dot\\];' \
   && awk '/^- \\(instancetype\\)initWithStage:\\(UIView \\*\\)stage \\{/{f=1} f{print} f&&/^}/{exit}' $S | grep -q 'DMLightGroupAttach(self, buttons, dots,' \
   && grep -q '\\[self addSubview:b\\]; \\[ls addObject:b\\]; \\[dots addObject:dot\\];' $SM && grep -q 'DMLightGroupAttach(self, ls, dots,' $SM \
   && ! grep -q 'addObject:b.subviews.firstObject' $S $SM"

[ $fails = 0 ] && echo "test-nwlights: all checks pass" || { echo "test-nwlights: FAILED"; exit 1; }
