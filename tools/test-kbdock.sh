#!/bin/bash
# FEATURE: desktop-notes
# Mac test of when the Dock goes under our own on-screen keyboard (statusbar/KeyboardDock.h, test-kbdock.m): the frames iPadOS announced on the
# A12Z (18.5) and the iPad 2 (16), and the decision with the keyboard drawn in SpringBoard's keyboard windows.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
{ cat ../statusbar/StatusBar.x; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; } > "$W/StatusBar-m09.x"
mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"
clang -O2 -Wall -Wno-unused-function -framework CoreGraphics -o "$W/tkd" test-kbdock.m
"$W/tkd"
clang -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wno-unused-function -framework CoreGraphics -o "$W/tkd-san" test-kbdock.m
"$W/tkd-san" >/dev/null
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "1.8.2.2 A12Z F9 / code review 4: the Downloads panel reads a keyboard frame in the space that shows a keyboard -- across the bottom (only its part on the screen), else a floating one wider than tall -- (18.5's hardware keyboard bar comes in the interface's: read as the fixed space it was 342 pt above the screen; a floating keyboard sent in the fixed space must not be turned a quarter)" \
  "grep -qF 'CGRect k = MSBDKeyboardPanelFrame([window convertRect:end fromCoordinateSpace:scr.coordinateSpace], [window convertRect:end fromCoordinateSpace:scr.fixedCoordinateSpace], window.bounds.size);' ../dock/Downloads.m \
   && ! grep -qF 'CGRect k = [window convertRect:end fromCoordinateSpace:window.screen.fixedCoordinateSpace];' ../dock/Downloads.m && ! grep -q 'MSBDKeyboardNoteOnScreen' ../dock/Downloads.m \
   && grep -qF 'MSBDKeyboardNoteOnScreen(f, g, scr);' ../statusbar/MSBDDesktopNotes.m && grep -qF 'return MSBDKeyboardNoteOnScreen(f, g, screen.bounds.size).size.height;' $W/m07/StatusBar.x"
check "1.8.9.1: a Left or Right Dock stays on screen while typing in apps (Stage Manager converts fixed-space keyboard frames and requires dockSide == bottom) and in our own fields (never lowered to -3 under the Home Screen)" \
  "grep -qF 'BOOL keyboard = MSBDKeyboardSMHidesDock(appleKeyboard, gSMKeyboardShown, DMSMDockOwnsKeyboard(), dockSide, otherDisplay);' $W/m08view.x \
   && grep -qF 'BOOL docked = MSBDKeyboardNoteDocked(f, g, scr);' $W/m08view.x \
   && grep -qF 'MSBDKeyboardNoteForeignScene(f, g, scr)' $W/m08view.x \
   && grep -qF 'MSBDKeyboardSMDockUnder(DMSMFree(), gSMKeyboardShown, DMSMDockOwnsKeyboard(), dockSide);' $W/m08view.x \
   && grep -qF 'MSBDKeyboardOwnDockLevel(dockSide, nativeFocus,' ../statusbar/MSBDDesktopNotes.m \
   && grep -qF 'MSBDDockUnderLowest(' ../statusbar/MSBDDesktopNotes.m \
   && awk '/^static BOOL DMSMDockOwnsKeyboard\(void\) \{/,/^}/' $W/m08view.x | grep -qF 'if (!gSMKeyboardShown) return NO;'"
check "225c-F7: DMPlaceKeyboardPill rejects zero-width/zero-height edge intersections via MSBDKeyboardHostShownHeight (CGRectIsEmpty, never CGRectIsNull alone)" \
  "grep -qF 'CGFloat shown = MSBDKeyboardHostShownHeight(onScreen, v.frame.size.height, wholeHost, v.hidden, v.alpha, w.hidden);' $W/m07/StatusBar.x \
   && ! grep -qF 'CGRectIsNull(onScreen)) ? 0.0 : MIN(' $W/m07/StatusBar.x"
[ $fails = 0 ] && echo "test-kbdock: site checks pass" || { echo "test-kbdock: site checks FAILED"; exit 1; }
