#!/bin/bash
# FEATURE: finder-native
# Mac test of a trackpad's scroll in our turned containers (1.7.9; KT on the A12Z: the Today panel scrolled sideways with the Magic Keyboard's
# trackpad): the rule (common/ScrollTurn.h, test-scrollturn.c, with UIKit's two turns modelled on its own code) and its wiring in SpringBoard --
# both containers note their turn where they are turned, UIKit's turn of the delta is told that orientation for our two windows only, and only
# while it runs.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
fails=0
clang -O0 -Wall -Werror -o "$W/tst" test-scrollturn.c && "$W/tst" || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v h="$2" '!p && index($0, h) == 1 && /\{ *(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }   # one function of a file, from its first line
mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' $W/m02/StatusBar.x; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' $W/m02/StatusBar.x; } > "$W/sb0/StatusBar.x"; X="$W/sb0/StatusBar.x"; IR=../statusbar/MSBDInputRouter.x; N=../statusbar/MSBDNativeWindowFinder.m; H=../common/ScrollTurn.h
check "the menus' container: its turn noted where it is turned, 0 when the window is used unturned" \
  "fn $X 'static UIView *DMMenuHost(' | grep -q 'gMenuRotator.transform = CGAffineTransformMakeRotation(angle);' \
   && fn $X 'static UIView *DMMenuHost(' | grep -q 'atomic_store(&gDMMenuScrollTurn, MSBDScrollTurnOrientation(angle));' \
   && fn $X 'static UIView *DMMenuHost(' | grep -q 'atomic_store(&gDMMenuScrollTurn, 0);'"
check "the native windows' containers: each one's turn noted on every measure, before the unchanged-turn return (1.8.9.5: per layer, GitHub #22)" \
  "fn $N 'static BOOL DMNativeTurnRotator(' | awk '/if \(scrollTurn\) atomic_store\(scrollTurn, MSBDScrollTurnOrientation\(g\.angle\)\);/ {a=NR} /CGAffineTransformEqualToTransform/ {b=NR} END {exit !(a && b && a < b)}' \
   && fn $N 'static void DMNativeUpdateRotation(' | grep -qF 'DMNativeTurnRotator(gNativeLayer, gNativeRotator, &gDMNativeScrollTurn,' \
   && fn $N 'static void DMNativeUpdateRotation(' | grep -qF 'DMNativeTurnRotator(gNativePinnedLayer, gNativePinnedRotator, &gDMNativePinnedScrollTurn,'"
check "both window classes answer the turn (MSBMenuWindow, MSBNativeLayer), added before the class is registered" \
  "fn $X 'static void DMCreateMenuWindow(' | awk '/DMScrollTurnWindowClass\(sub\);/ {a=NR} /objc_registerClassPair\(sub\);/ {b=NR} END {exit !(a && b && a < b)}' \
   && grep -A2 'class_addMethod(sub, NSSelectorFromString(@\"_canBecomeKeyWindow\"), (IMP)DMNativeYes, \"B@:\");' $N | grep -q 'DMScrollTurnWindowClass(sub);'"
check "  ... only with getters of the expected shape (q@:), from one base class, the base's own answer otherwise" \
  "fn $IR 'static void DMScrollTurnWindowClass(' | grep -q 'isEqualToString:@\"q@:\"\]' && fn $IR 'static void DMScrollTurnWindowClass(' | grep -q 'gDMScrollTurnOwnOverridden != io' \
   && fn $IR 'static long DMScrollTurnOverridden(' | grep -q 'if (gDMScrollTurnTo && self == gDMScrollTurnFor) return gDMScrollTurnTo;' \
   && fn $IR 'static long DMScrollTurnOverridden(' | grep -q 'return ((long (\*)(id, SEL))gDMScrollTurnOwnOverridden)(self, _cmd);'"
check "UIKit's turn of the delta: told the orientation for our two windows only, only during the call, put back after" \
  "fn $IR 'static CGVector DMScrollDeltaToFixed(' | grep -q 'if (w && w == gMenuWindow) to = atomic_load(&gDMMenuScrollTurn);' \
   && fn $IR 'static CGVector DMScrollDeltaToFixed(' | grep -q 'else if (w && w == gNativeLayer) to = atomic_load(&gDMNativeScrollTurn);' \
   && fn $IR 'static CGVector DMScrollDeltaToFixed(' | grep -q 'else if (w && w == gNativePinnedLayer) to = atomic_load(&gDMNativePinnedScrollTurn);' \
   && fn $IR 'static CGVector DMScrollDeltaToFixed(' | grep -q 'if (!to || !gDMScrollTurnOwnOverridden) return o_DMScrollDeltaToFixed(self, _cmd, d);' \
   && fn $IR 'static CGVector DMScrollDeltaToFixed(' | grep -q 'gDMScrollTurnFor = wasFor; gDMScrollTurnTo = wasTo;'"
check "the hook: shape-checked ({CGVector=dd}@:{CGVector=dd}, the window getter @@:), from 17 (15 turns its windows, 16 asks the window scene), installed at start" \
  "fn $IR 'static void DMScrollTurnInit(' | grep -q 'isEqualToString:@\"{CGVector=dd}@:{CGVector=dd}\"\]' && fn $IR 'static void DMScrollTurnInit(' | grep -q 'majorVersion < 17) return;' \
   && grep -q 'if (!DMCtorSkip(\"scrollturn\")) DMScrollTurnInit();' $X"
check "the thread's state is thread-local and never retains a window" \
  "grep -q '^static __thread __unsafe_unretained id gDMScrollTurnFor = nil;' $IR && grep -q '^static __thread int gDMScrollTurnTo = 0;' $IR"
check "the rule header is plain C (the Mac test runs this very code)" "! grep -q -E '#import|@interface|NSString' $H"
check "no em dash in the change's files" "! grep -q \$'\\xe2\\x80\\x94' $H test-scrollturn.c test-scrollturn.sh"
[ $fails = 0 ] && echo "test-scrollturn: all checks pass" || { echo "test-scrollturn: checks FAILED"; exit 1; }
