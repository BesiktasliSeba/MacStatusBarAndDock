#!/bin/bash
# test-sidedockfill.sh -- Mac test suite for Side Dock full height & packing (1.8.9.4):
# 1. Strict C11 (-Wall -Wextra -Werror -Wpedantic) + ASan/UBSan run of test-sidedockfill.c
# 2. Objective-C simulation run of test-sidedockfill-sim.m
# 3. Source wiring & invariant checks on common/DockSide.h, dock/Dock.x, statusbar/StatusBar.x
# 4. Six made-to-fail mutants (each must fail)
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }

clang -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -fsanitize=address,undefined \
      -framework CoreGraphics -o "$W/tsdf" test-sidedockfill.c
"$W/tsdf"

clang -fobjc-arc -O2 -Wall -Wextra -Werror \
      -framework Foundation -framework CoreGraphics -o "$W/tsdf-sim" test-sidedockfill-sim.m
"$W/tsdf-sim"

fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }

H=../common/DockSide.h
D=../dock/Dock.x
mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' ../statusbar/StatusBar.x; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' ../statusbar/StatusBar.x; } > "$W/sb0/StatusBar.x"; S="$W/sb0/StatusBar.x"

check "DockSide.h defines 4.0 pt balanced end margin, 2.0 pt magnification clearance, 0.45 spacing share, and 1.06/1.20 max-size rule" \
  "grep -q '^#define kMSBDDockSideEndMargin 4.0' $H && grep -q '^#define kMSBDDockSideMagClear 2.0' $H \
   && grep -q '^#define kMSBDDockSideSpacingShare 0.45' $H && grep -q '^#define kMSBDDockSideScaleBoost 1.06' $H \
   && grep -q '^#define kMSBDDockSideMaxIconSize 1.20' $H"

check "StatusBar.x exports MSBDMenuBarStateForDock (0 in stock mode) and syncs Dock on bar measurement, auto-hide, and full-screen bar changes" \
  "fn $S '__attribute__((visibility(\"default\"))) int MSBDMenuBarStateForDock(' | grep -q 'if (gStockBar) return 0;' \
   && fn $S 'static void DMSyncDockMenuBarState(void) {' | head -2 | tail -1 | grep -q 'if (gDMInCtor) return;' \
   && fn $S 'static void DMSyncDockMenuBarState(void) {' | grep -q 'if (gDMDockPosition == MSBDDockBottom) return;' \
   && fn $S 'static void DMSyncDockMenuBarState(void) {' | awk '/dlsym\(RTLD_DEFAULT, \"MSBDDockMenuBarChanged\"\)/{a=NR} /lastLB = lb; lastRB = rb;/{b=NR} END{exit !(a && b && a < b)}' \
   && fn $D '- (void)getMetrics:(DMDockMetrics \*)m forBounds:(CGRect)bounds {' | grep -q 'if (!gTweakOn || !(sideRefH >= 8.0 && stockIconW >= 8.0))' \
   && fn $S 'static CGFloat DMMenuBarHeight(void) {' | grep -q 'DMSyncDockMenuBarState();' \
   && fn $S 'static void DMStatusBarSetHidden(BOOL hide, NSString \*why) {' | grep -q 'DMSyncDockMenuBarState();' \
   && fn $S 'static void DMWatchBarOverHidingApp(void) {' | grep -q 'DMSyncDockMenuBarState();'"

check "Dock.x reads MSBDMenuBarStateForDock with UIStatusBarManager fallback (preserving 0.0), records laid-out bar in layoutSubviews only, and defers while popovers are open" \
  "fn $D 'static void DMDockSideBars(' | grep -q 'MSBDMenuBarStateForDock' \
   && fn $D 'static void DMDockSideBars(' | grep -q 'MSBDDockSideEffectiveBar(h, hidden)' \
   && fn $D 'static void DMDockSideSyncBarIfNeeded(void) {' | head -2 | tail -1 | grep -q 'if (gDMInCtor) return;' \
   && fn $D 'static void DMDockSideSyncBarIfNeeded(void) {' | grep -q 'if (DMDockSideHoldOpenNow())' \
   && grep -q 'DMDockSideBars((UIView \*)self, &gDockSideLaidLayoutBar, &gDockSideLaidRevealBar);' $D \
   && ! fn $D '- (void)getMetrics:(DMDockMetrics \*)m forBounds:(CGRect)bounds {' | grep -q 'gDockSideLaidLayoutBar'"

check "Dock.x compacts horizontal spacing on side Docks only, keeps cross-axis thickness steady on transient bar hover, and observes statusbar prefsChanged" \
  "fn $D '- (void)getMetrics:(DMDockMetrics \*)m forBounds:(CGRect)bounds {' | grep -q 'MSBDDockSideCompactRaw(&raw, stockIconW, kMSBDDockSideSpacingShare,' \
   && fn $D '- (void)getMetrics:(DMDockMetrics \*)m forBounds:(CGRect)bounds {' | grep -q 'MSBDDockSideTargetScale(iconSize, gTweakOn, share, sideRefH, stockIconW)' \
   && fn $D '- (void)getMetrics:(DMDockMetrics \*)m forBounds:(CGRect)bounds {' | grep -q 'MSBDDockSidePlacement(bounds.size.width, sideLayoutBar, sideRevealBar,' \
   && grep -q 'DMDockStatusBarPrefsNote, CFSTR(\"com.besiktasliseba.macstatusbar/prefsChanged\")' $D"

check "no non-ASCII em-dashes in modified files or tests" \
  "! grep -q \$'\\xe2\\x80\\x94' $H test-sidedockfill.c test-sidedockfill-sim.m"

echo "-- made-to-fail mutants (each must fail)"
mkdir -p "$W/mtf/common" "$W/mtf/tools"
cp ../common/*.h "$W/mtf/common/"
cp test-sidedockfill.c "$W/mtf/tools/"

mut() {
  local name=$1 expr=$2
  cp "$H" "$W/mtf/common/DockSide.h"
  perl -0pe "$expr" "$W/mtf/common/DockSide.h" > "$W/mtf/common/DockSide.h.tmp"
  mv "$W/mtf/common/DockSide.h.tmp" "$W/mtf/common/DockSide.h"
  if cmp -s "$H" "$W/mtf/common/DockSide.h"; then
    echo "FAIL  mutant '$name': expression did not modify DockSide.h"; fails=1; return
  fi
  clang -std=c11 -O1 -framework CoreGraphics -o "$W/mtf/t" "$W/mtf/tools/test-sidedockfill.c" 2>/dev/null || {
    echo "FAIL  mutant '$name': did not compile"; fails=1; return
  }
  if "$W/mtf/t" >/dev/null 2>&1; then
    echo "FAIL  mutant '$name' PASSED (must fail)"; fails=1
  else
    echo "PASS  caught mutant: $name"
  fi
}

mut "old 6.0 pt end margin" 's/#define kMSBDDockSideEndMargin 4\.0/#define kMSBDDockSideEndMargin 6.0/'
mut "double-counted headroom shrinking resting platter at mag 1.22" 's/double magExtra = fmax\(0\.0, hr - 2\.0 \* ei\);/double magExtra = hr;/'
mut "hidden menu bar clamped back to 24.0 pt" 's/if \(barHidden \|\| !isfinite\(barHeight\) \|\| !\(barHeight > 0\.0\)\) return 0\.0;/if (barHidden || !isfinite(barHeight) || !(barHeight > 0.0)) return 24.0;/'
mut "side spacing compaction disabled" 's/#define kMSBDDockSideSpacingShare 0\.45/#define kMSBDDockSideSpacingShare 0.99/'
mut "refShare cliff at 2.5 reintroduced" 's/double r = fmin\(refIconH \/ baseIconW, 4\.5\);/double r = (refIconH \/ baseIconW < 2.5) ? (refIconH \/ baseIconW) : 1.0;/'
mut "transient auto-hide hover shrinks platter cross-axis thickness" 's/return \(MSBDDockSidePlace\)\{ fR, f0, xR, true \};/return (MSBDDockSidePlace){ fR, fR, xR, true };/'

[ $fails = 0 ] && echo "test-sidedockfill: ALL CHECKS PASS" || { echo "test-sidedockfill: FAILED"; exit 1; }
