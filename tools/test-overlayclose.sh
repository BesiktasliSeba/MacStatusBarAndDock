#!/bin/bash
# Mac test of when Spotlight closes an open menu, dialog or question of ours (statusbar/OverlayClose.h, test-overlayclose.c), and, as built
# (StatusBar.x), that Fit's side question notes the Spotlight it opened over, no other overlay does, and the tick asks the rule: 1.8.1 item 11.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
clang -Wall -Wextra -Wno-unused-function -o "$W/toc" test-overlayclose.c
"$W/toc"
mkdir -p "$W/m07"; { cat $W/m02/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; X="$W/sb0/StatusBar.x"; fails=0   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$X"; }
check "the side question notes whether Spotlight was showing when it opened; every other overlay notes nothing (a menu opened over Spotlight goes, as before)" \
  "fn 'static UIControl *DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) {' | awk '/gOverlay = o;/ {a=NR} /^    MSBDIdleWakeAll\\(\\);/ {w=NR} /gOverlayOpenedOverSpotlight = NO;/ {b=NR} END {exit !(a && b && (b == a + 1 || (w == a + 1 && b == a + 2)))}' && fn 'static void DMShowSidePrompt(NSMutableDictionary *ctx, BOOL rebuilt) {' | awk '/UIControl \\*o = DMMakeOverlay\\(host, 0.32\\);/ {a=NR} /gOverlayOpenedOverSpotlight = DMSpotlightShown\\(\\);/ {b=NR} END {exit !(a && b && b == a + 1)}'"
check "the tick closes it for Spotlight only by the rule (a Spotlight that came up over it), keeping the note only while that Spotlight stays" \
  "grep -q 'gOverlayOpenedOverSpotlight = MSBDSpotlightStillFromOpen(spotNow, gOverlayOpenedOverSpotlight);' $X && grep -q 'else if (MSBDSpotlightCameUp(spotNow, gOverlayOpenedOverSpotlight)) systemUI = @\"Spotlight\";' $X && ! grep -q 'else if (DMSpotlightShown()) systemUI = @\"Spotlight\";' $X"
check "the same for Notification Center (review 1.8.1, 1): the side question notes the Cover Sheet it opened over, no other overlay does, the tick asks the rule, the note lasts only while that Cover Sheet stays" \
  "fn 'static UIControl *DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) {' | grep -q 'gOverlayOpenedOverCover = NO;' && fn 'static void DMShowSidePrompt(NSMutableDictionary *ctx, BOOL rebuilt) {' | grep -q 'gOverlayOpenedOverCover = DMCoverSheetShown();' \
   && grep -q 'gOverlayOpenedOverCover = MSBDCoverSheetStillFromOpen(coverNow, gOverlayOpenedOverCover);' $X && grep -q 'else if (MSBDCoverSheetCameUp(coverNow, gOverlayOpenedOverCover)) systemUI = @\"Notification Center\";' $X && ! grep -q 'else if (DMCoverSheetShown()) systemUI = @\"Notification Center\";' $X"
# 1.8.9.9 (190-F6 fault 3): the tick asks the rule on a front change, for a bar menu only (the overlay its title opened with), on the iPad's screen
I=../statusbar/MSBDCoreInit.x; MW=../statusbar/MSBDMenuWindow.x; IC=../statusbar/MSBDCoreInitCore.h
check "front change: the tick closes a bar menu left open (after the bar's own layout and its [front] line), with the normal close, by the rule" \
  "awk '/if \\(frontChanged\\) DMLog\\(\\[NSString stringWithFormat:@\"\\[front\\] now/{a=NR} /^    if \\(frontChanged\\) \\{   \\/\\/ \\(1\\.8\\.9\\.9, 190-F6/{b=NR} /int barMenu = DMBarMenuOpen\\(\\);/{c=NR} /if \\(MSBDMenuClosesOnFront\\(barMenu != 0, barMenu == 1, frontChanged\\)/{d=NR} END{exit !(a && b==a+2 && c==b+1 && d==c+1)}' \$I \
   && awk '/int barMenu = DMBarMenuOpen\\(\\);/{f=1} f&&/DMCloseOverlay\\(\\);/{print \"ok\"; exit}' \$I | grep -q ok"
check "bar menu: only the overlay a title's or status item's menu opened with counts (a dialog opened after a menu keeps the old title set)" \
  "grep -q '^    gOverlayTitleMenu = overlay;\$' \$MW && grep -q 'if (!o || !gOverlayTitle || gOverlayTitleMenu != o) return 0;' \$MW \
   && grep -q 'return (!s || s == \\[UIScreen mainScreen\\]) ? 1 : 2;' \$MW && grep -q '^#define DMBarMenuOpen MSBDMenu_DMBarMenuOpen\$' \$IC && grep -q '^MSBD_INTERNAL int MSBDMenu_DMBarMenuOpen(void);\$' \$IC"
exit $fails
