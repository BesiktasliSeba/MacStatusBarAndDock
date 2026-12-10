#!/bin/bash
# FEATURE: finder-native
# Mac test of where a touch goes around our native windows (statusbar/NativeWindow.h, statusbar/StatusBar.x), as built. 1.7.7 fix round:
# - the layer's hit test gives no touch to a native window while the windows are faded out of the way (App Library, an icon menu, the App
#   Switcher, Guided Access): the layer sits over the Home Screen's window, and every App Library tap over a native window went nowhere (iPad 2
#   16.7.7, M1 15.6.1);
# - the Dock's window lets the band above its platter go to an active native window, but never a touch while a Dock icon's menu is open: its
#   rows over Activity Monitor's own window, and a tap beside the menu, went to that window and the menu stayed open (iPad 2 16.7.7);
# - while a Dock icon's menu is open, an active native window stands just under the Dock's window that holds it, on every engine: on Aerial it
#   stood at 1034, over the Dock's window (25), and Activity Monitor's own Dock menu opened behind its window, its rows and a tap beside it going
#   to the window (M1 15.6.1, 1.7.7 RC); the native windows are placed after the engine's windows, so the menu's close puts them back over them.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' $W/m02/StatusBar.x; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' $W/m02/StatusBar.x; } > "$W/StatusBar-m09.x"
N=../statusbar/MSBDNativeWindowFinder.m; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/StatusBar-m09.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/StatusBar-m09.x"; } > "$W/sb0/StatusBar.x"; S="$W/sb0/StatusBar.x"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fnn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$N"; }
fns() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$S"; }
check "the layer's hit test: faded out of the way, no window takes a touch -- before any window is asked" \
  "fnn 'static id DMNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {' | awk '/if \\(gNativeAway\\) return nil;/&&!a{a=NR} /for \\(DMNativeWindow \\*w in \\[gNativeWindows reverseObjectEnumerator\\]\\)/{b=NR} END{exit !(a && b > a)}'"
check "  ... a Finder item menu or a sheet presented over the windows keeps its touches (asked first, as before)" \
  "fnn 'static id DMNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {' | awk '/if \\(gOverlay && gOverlay.superview/{a=NR} /if \\(self.rootViewController.presentedViewController\\)/{b=NR} /if \\(gNativeAway\\) return nil;/&&!c{c=NR} END{exit !(a && b > a && c > b)}'"
check "  ... the away state is the one the fade sets with the windows' own touches off (DMNativeTick)" \
  "grep -q '^static BOOL gNativeAway = NO;' $N && grep -q 'gNativeAway = away;' $S && grep -q 'gNativeRotator.userInteractionEnabled = !away;' $S && grep -qF '#define gNativeAway (*MSBDNativeAwayPtr())' ../statusbar/MSBDNativeWindowFinder.h"
check "the Dock's window keeps every touch while a Dock icon's menu is open (its rows, UIKit's fallback view that closes it), before it lets the band above its platter go" \
  "awk '/^%hook SBFloatingDockWindow/{f=1} f&&/if \\(gDockMenuOpen\\) return h;/{a=NR} f&&/return DMNativeWindowAtScreenPoint\\(sp\\) \\? nil : h;/{c=NR} f&&/^%end/{exit} END{exit !(a && c > a)}' ../statusbar/MSBDInputRouter.x && grep -q '^static BOOL gDockMenuOpen = NO;' $S && grep -q 'if (!gDockMenuOpen) { gDockMenuOpen = YES; DMLog(@\"\\[lights\\] dock menu opened' $S"
check "a Dock icon's menu, open: the native windows' level is capped just under the Dock's window that holds it (DMNativeFrontLevel)" \
  "fnn 'static CGFloat DMNativeFrontLevel(void) {' | awk '/UIWindow \\*dockMenuHost = gDockMenuOpen \\? gDockMenuWindow : nil;/{a=NR} /if \\(dockMenuHost && dockMenuHost != gNativeLayer\\) want = MIN\\(want, dockMenuHost.windowLevel - 0.5\\);/{b=NR} /return want;/{c=NR} END{exit !(a && b > a && c > b)}'"
check "  ... the menu's window is recorded before the levels are applied when it opens, and forgotten when it closes (and by the safety reset)" \
  "awk '/^%hook _UIContextMenuContainerView/{f=1} f&&/gDockMenuWindow = w;/{a=NR} f&&/DMApplyWindowLevel\\(\\);/&&!b{b=NR} f&&/gDockMenuOpen = NO; gDockMenuWindow = nil;/{c=NR} f&&/^%end/{exit} END{exit !(a && b > a && c > b)}' $S && grep -q 'if (!present) { gDockMenuOpen = NO; gDockMenuWindow = nil;' $S && grep -qF 'return gDockMenuWindow;' $S && grep -qF '#define gDockMenuWindow' $N"
check "  ... the native windows are placed after the engine's windows (Zetsu's, Aerial's or MilkyWay's layer), once" \
  "fns 'static void DMApplyWindowLevel(void) {' | awk '/DMZetsuApplyLevels\\(\\);/{a=NR} /layer.windowLevel = want;/{b=NR} /DMNativeApplyLevel\\(\\);/{c=NR; n++} END{exit !(a && b && c > a && c > b && n == 1)}'"
[ $fails = 0 ] && echo "test-nativetouch: all checks pass" || { echo "test-nativetouch: checks FAILED"; exit 1; }
