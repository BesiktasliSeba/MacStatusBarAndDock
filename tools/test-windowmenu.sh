#!/bin/bash
# test-windowmenu.sh -- Mac test suite (1.8.9.3): the Window menu shows only the rows that act when its bar has no app or window in front.
# 1. Pure C11 rule (common/WindowMenuRule.h, tools/test-windowmenu.c) under -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic
# 2. The same under AddressSanitizer + UndefinedBehaviorSanitizer
# 3. Mac Catalyst UIKit run of the REAL statusbar/StatusBar.x DMOpenWindowMenu + DMWindowMenuOnlyActing (tools/test-windowmenu-sim.m):
#    4 engines, every state, each built as before 1.8.9.3 and as now
# 4. Wiring: our own windows' Window menu is untouched; the rule sits between the last row and DMPresentMenu
# 5. Made-to-fail mutants across WindowMenuRule.h and StatusBar.x (each must fail)
set -u
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }

R0=../common/WindowMenuRule.h
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; X0="$W/sb0/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)

fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }

run_suite() {   # $1 WindowMenuRule.h, $2 StatusBar.x, $3 workdir, $4 mode (full|mtf)
  local R=$1 X=$2 d=$3 mode=$4 out rc
  mkdir -p "$d/common"
  cp "$R" "$d/common/WindowMenuRule.h"
  { fn "$X" 'static void DMWindowMenuOnlyActing(NSMutableArray *items, BOOL onlyActing) {'; fn "$X" 'static void DMOpenWindowMenu(UIButton *btn) {'; } > "$d/wm-menu.inc"
  grep -q '^static void DMWindowMenuOnlyActing' "$d/wm-menu.inc" && grep -q '^static void DMOpenWindowMenu' "$d/wm-menu.inc" || {
    [ "$mode" = full ] && echo "FAIL  could not extract DMWindowMenuOnlyActing / DMOpenWindowMenu"; return 98;
  }

  # 1. Strict C11
  xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -I"$d/common" -o "$d/tc11" test-windowmenu.c 2>"$d/cc1.txt" || {
    [ "$mode" = full ] && cat "$d/cc1.txt"; return 97;
  }
  out=$("$d/tc11" 2>&1); rc=$?
  [ "$mode" = full ] && echo "$out"
  [ $rc -eq 0 ] || return 1

  # 2. ASan + UBSan (full pass)
  if [ "$mode" = full ]; then
    xcrun clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -I"$d/common" -o "$d/tasan" test-windowmenu.c 2>"$d/cc2.txt" || {
      cat "$d/cc2.txt"; echo "FAIL  ASan+UBSan build failed"; return 97;
    }
    out=$("$d/tasan" 2>&1); rc=$?
    echo "PASS  ASan+UBSan ($out)"
    [ $rc -eq 0 ] || return 1
  fi

  # 3. Mac Catalyst UIKit run of the real menu builder
  xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror -I"$d" -I"$d/common" \
        -framework UIKit -framework CoreGraphics -o "$d/tsim" test-windowmenu-sim.m 2>"$d/cc3.txt" || {
    [ "$mode" = full ] && cat "$d/cc3.txt"; return 96;
  }
  out=$("$d/tsim" 2>&1); rc=$?
  [ "$mode" = full ] && echo "$out"
  [ $rc -eq 0 ] || return 1
  return 0
}

run_suite "$R0" "$X0" "$W/real" full; rc=$?
if [ $rc -ne 0 ]; then
  echo "FAIL  real code failed ($rc)"
  exit 1
fi

# 4. Wiring
fails=0
ck() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=$((fails+1)); fi; }
ck "the rule runs on the finished menu, right before it is shown (after the window list), and nowhere else (the menu of the display's own bar on iPadOS 15: the same, on its own rows)" \
  "fn $X0 'static void DMOpenWindowMenu(UIButton *btn) {' > $W/wm && awk '/NSArray \\*listed = DMWindowListRows\\(\\);/{a=NR} /DMWindowMenuOnlyActing\\(items, MSBDWinMenuOnlyActing\\(namesApp, !onTV && DMNativeActiveApp\\(\\) != nil\\)\\);/{b=NR} /DMPresentMenu\\(btn, kWinLabelKey, kWinPillKey, items\\);/{c=NR} END{exit !(a && b && c && a < b && b + 1 == c)}' $W/wm \
   && [ \$(grep -c 'DMWindowMenuOnlyActing(' $X0) = 3 ] && grep -A1 -F 'DMWindowMenuOnlyActing(tvItems, !has);' $X0 | grep -qF 'DMPresentMenu(btn, kWinLabelKey, kWinPillKey, tvItems);'"
ck "our own windows' Window menu (Finder, TextEdit: always about a window) is left as it was" \
  "! fn $X0 'static void DMOpenNativeWindowMenu(UIButton *btn) {' | grep -q 'MSBDWinMenu\\|DMWindowMenuOnlyActing'"
ck "the bar's own front: another display's bar decides by the app it names, the iPad alone by the active app" \
  "grep -qF 'BOOL perBar = (onTV || DMBarFrontTV()) && !gDMWinMenuAfterActive;' $W/wm && grep -qF 'SBApplication *barApp = perBar ? DMBarFrontOfTitle(btn, &barKey, &otherBar) : nil;' $W/wm \
   && grep -qF 'BOOL namesApp = perBar ? barApp != nil : DMActiveApp() != nil;' $W/wm"
[ $fails -eq 0 ] || { echo "FAIL  wiring ($fails)"; exit 1; }

echo "-- made-to-fail mutants (each must fail)"
k=0
mtf() {   # $1 label, $2 target (rule|sbx), $3 perl expr
  local label=$1 kind=$2 expr=$3 d="$W/m$((++k))" R=$R0 X=$X0 src dst mrc
  mkdir -p "$d"
  case $kind in
    rule) src=$R0; dst="$d/WindowMenuRule.h"; R=$dst;;
    sbx)  src=$X0; dst="$d/StatusBar.x";      X=$dst;;
  esac
  perl -pe "$expr" "$src" > "$dst"
  if cmp -s "$src" "$dst"; then
    echo "FAIL  mutant did not modify $kind: $label"
    rc=1
    return
  fi
  run_suite "$R" "$X" "$d/w" mtf; mrc=$?
  if [ $mrc -eq 1 ]; then
    echo "PASS  caught: $label"
  else
    echo "FAIL  escaped ($mrc): $label"
    rc=1
  fi
}

mtf "1. a separator kept above the first row shown"            rule 's/if \(shown\) pending = i;/pending = i;/'
mtf "2. no row that acts: an empty menu instead of the old one" rule 's/if \(!onlyActing \|\| acts == 0\) \{/if (!onlyActing || acts < 0) {/'
mtf "3. greyed rows kept"                                        rule 's/if \(kinds\[i\] != kMSBDWinMenuRowActs\) continue;/(void)0;/'
mtf "4. our own window active ignored"                           rule 's/return \(!barNamesApp && !ownWindowActive\) \? 1 : 0;/return (!barNamesApp && (ownWindowActive || 1)) ? 1 : 0;/'
mtf "5. separators kept after the first row shown (last, doubled)" rule 's/if \(shown\) pending = i;/if (shown) { pending = i; keep[i] = 1; }/'
mtf "6. the menu shown without the rule"                         sbx  's/^    DMWindowMenuOnlyActing\(items, MSBDWinMenuOnlyActing\(namesApp, !onTV && DMNativeActiveApp\(\) != nil\)\);.*$/    (void)namesApp;/'
mtf "7. another display's bar decided by the active app"         sbx  's/BOOL namesApp = perBar \? barApp != nil : DMActiveApp\(\) != nil;/BOOL namesApp = (perBar && barApp != nil) || DMActiveApp() != nil;/'
mtf "8. the bar always taken as naming an app"                   sbx  's/BOOL namesApp = perBar \? barApp != nil : DMActiveApp\(\) != nil;/BOOL namesApp = perBar ? (barApp != nil || 1) : (DMActiveApp() != nil || 1);/'
mtf "9. our iPad window counted on the TV's bar"                 sbx  's/MSBDWinMenuOnlyActing\(namesApp, !onTV && DMNativeActiveApp\(\) != nil\)/MSBDWinMenuOnlyActing(namesApp, DMNativeActiveApp() != nil)/'
mtf "10. a greyed row taken as one that acts"                    sbx  's/&& \(\(DMRow \*\)it\)\.enabled \? kMSBDWinMenuRowActs/? kMSBDWinMenuRowActs/'
mtf "11. only the rows that act with a window in front too"      sbx  's/MSBDWinMenuOnlyActing\(namesApp, !onTV/MSBDWinMenuOnlyActing(namesApp && 0, !onTV/'
mtf "12. the rows chosen but the menu shown whole"               sbx  's/\[items removeObjectsAtIndexes:out\];/(void)out;/'
mtf "14. the rows of the iPad's windows on such a display (680)"  sbx  's/BOOL aboutActive = !otherBar && [^;]*;/BOOL aboutActive = !otherBar;/'
mtf "13. layouts offered over an app that fills the TV"          sbx  's/if \(enabled && DMBarFrontTVForeign\(DMExternalScreenOf\(btn\)\)\) enabled = NO;/(void)0;/'

exit $rc
