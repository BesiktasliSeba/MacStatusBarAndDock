#!/bin/bash
# FEATURE: desktop-notes
# test-lockfirstpage.sh -- Mac test suite for "Fix View to First Page" and the Desktop View menu (1.8.9.4).
# 1. Pure C11 rules (common/LockFirstPageRule.h) compiled with -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic
# 2. Pure C11 rules under AddressSanitizer + UndefinedBehaviorSanitizer
# 3. Mac Catalyst UIKit simulation running real statusbar/LockFirstPage.h, DMLayoutTitle, DMOpenFinderViewMenu & Desktop.plist
# 4. 31 made-to-fail (mtf) mutants across LockFirstPageRule.h, LockFirstPage.h, StatusBar.x and Desktop.plist (each must fail)
set -u
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }

R0=../common/LockFirstPageRule.h
H0=../statusbar/MSBDDesktopNotes.m
mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' ../statusbar/StatusBar.x; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' ../statusbar/StatusBar.x; } > "$W/sb0/StatusBar.x"; X0="$W/sb0/StatusBar.x"
P0=../statusbar/macstatusbarprefs/Resources/Desktop.plist

fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }

run_suite() {   # $1 Rule.h, $2 LockFirstPage.h, $3 StatusBar.x, $4 Desktop.plist, $5 workdir, $6 mode (full|mtf)
  local R=$1 H=$2 X=$3 P=$4 d=$5 mode=$6 out rc
  mkdir -p "$d/common" "$d/statusbar"
  cp ../common/*.h "$d/common/"
  cp "$R" "$d/common/LockFirstPageRule.h"
  if grep -q '^// ==== LockFirstPage (' "$H"; then
    awk '/^\/\/ ==== LockFirstPage \(/,/^\/\/ ==== end LockFirstPage ====/' "$H" > "$d/statusbar/LockFirstPage.h"
  else
    cp "$H" "$d/statusbar/LockFirstPage.h"
  fi
  grep '^__attribute__((visibility("default"))) BOOL MSBDLockFirstPageHoldsHome(UIView \*v) {' "$H" > "$d/statusbar/lfp-export.inc"
  [ -s "$d/statusbar/lfp-export.inc" ] || { [ "$mode" = full ] && echo "FAIL  could not find MSBDLockFirstPageHoldsHome"; return 98; }
  fn "$X" 'static void DMOpenFinderViewMenu(UIButton *btn) {' > "$d/statusbar/lfp-finderview.inc"
  [ -s "$d/statusbar/lfp-finderview.inc" ] || { echo "FAIL  could not extract DMOpenFinderViewMenu"; return 99; }
  {
    echo '#define kTitleMinShown 30.0'
    # (the dots' zones, common/DotsNotch.h: none in this harness, gDMNotchNow stays empty, so the title is laid out as without them)
    if fn "$X" 'static CGFloat DMLayoutTitle(UIView *fg,' | grep -q 'gDMNotchNow'; then
      echo '#include "../common/DotsNotch.h"'
      echo 'static MSBDNotch gDMNotchNow;'
    fi
    fn "$X" 'static CGFloat DMLayoutTitle(UIView *fg,'
    echo 'static BOOL TLayOutRealViewTitle(UIView *fg, BOOL finderTitles, BOOL desktopView) {'
    echo '    BOOL rtl = NO, viewShown = NO;'
    echo '    CGFloat editRight = 100.0, k = 1.0, titleMaxRight = 800.0;'
    echo '    CGPoint timeCentre = CGPointMake(0.0, 12.0);'
    echo '    UIFont *timeFont = [UIFont systemFontOfSize:13.0 weight:UIFontWeightRegular];'
    awk '/if \(editRight > 0 && \(finderTitles \|\| desktopView\)\) \{/{f=1} f{print; if ($0 ~ /^        \}$/) exit}' "$X"
    echo '    (void)editRight;'
    echo '    return viewShown;'
    echo '}'
  } > "$d/statusbar/lfp-viewlayout.inc"
  grep -q 'kViewButtonKey' "$d/statusbar/lfp-viewlayout.inc" || { echo "FAIL  could not extract View title layout"; return 99; }

  # 1. Strict C11
  xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -I"$d/common" -o "$d/tc11" test-lockfirstpage.c 2>"$d/cc1.txt" || {
    [ "$mode" = full ] && cat "$d/cc1.txt"; return 99;
  }
  out=$("$d/tc11" 2>&1); rc=$?
  [ "$mode" = full ] && echo "$out"
  [ $rc -eq 0 ] || return $rc

  # 2. ASan + UBSan (full pass)
  if [ "$mode" = full ]; then
    xcrun clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -I"$d/common" -o "$d/tasan" test-lockfirstpage.c 2>"$d/cc2.txt" || {
      cat "$d/cc2.txt"; echo "FAIL  ASan+UBSan build failed"; return 99;
    }
    out=$("$d/tasan" 2>&1); rc=$?
    echo "PASS  ASan+UBSan ($out)"
    [ $rc -eq 0 ] || return $rc
  fi

  # 3. Default Crash Guard RecentlyOn path check (unoverridden MSBD_RECENT_SWITCH_PATH == MSBD_GUARD_RECENT)
  local rc_path rc_sim
  xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -DMSBD_CHECK_DEFAULT_RECENT_PATH=1 -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror -I"$d/statusbar" -I"$d/common" \
        -framework UIKit -framework CoreGraphics -o "$d/tpath" test-lockfirstpage-sim.m 2>"$d/cc_path.txt" || {
    [ "$mode" = full ] && cat "$d/cc_path.txt"; return 99;
  }
  out=$("$d/tpath" 2>&1); rc_path=$?
  [ "$mode" = full ] && echo "$out"
  [ "$mode" != full ] && [ $rc_path -ne 0 ] && return $rc_path

  # 4. Mac Catalyst UIKit simulation
  xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror -I"$d/statusbar" -I"$d/common" \
        -framework UIKit -framework CoreGraphics -o "$d/tsim" test-lockfirstpage-sim.m 2>"$d/cc3.txt" || {
    [ "$mode" = full ] && cat "$d/cc3.txt"; return 99;
  }
  out=$("$d/tsim" "$P" 2>&1); rc_sim=$?
  [ "$mode" = full ] && echo "$out"
  [ $rc_path -ne 0 ] && return $rc_path
  return $rc_sim
}

run_suite "$R0" "$H0" "$X0" "$P0" "$W/real" full; rc=$?
if [ $rc -ne 0 ]; then
  echo "FAIL  real code failed ($rc)"
  exit 1
fi

echo "-- made-to-fail mutants (each must fail)"
k=0
mtf() {   # $1 label, $2 target (rule|hdr|sbx|plist), $3 perl expr
  local label=$1 kind=$2 expr=$3 d="$W/m$((++k))" R=$R0 H=$H0 X=$X0 P=$P0 src dst mrc
  mkdir -p "$d"
  case $kind in
    rule)  src=$R0; dst="$d/LockFirstPageRule.h"; R=$dst;;
    hdr)   src=$H0; dst="$d/LockFirstPage.h";     H=$dst;;
    sbx)   src=$X0; dst="$d/StatusBar.x";         X=$dst;;
    plist) src=$P0; dst="$d/Desktop.plist";       P=$dst;;
  esac
  perl -pe "$expr" "$src" > "$dst"
  if cmp -s "$src" "$dst"; then
    echo "FAIL  mutant did not modify $kind: $label"
    rc=1
    return
  fi
  run_suite "$R" "$H" "$X" "$P" "$d/w" mtf; mrc=$?
  if [ $mrc -gt 0 ] && [ $mrc -lt 99 ]; then
    echo "PASS  caught: $label"
  else
    echo "FAIL  escaped ($mrc): $label"
    rc=1
  fi
}

mtf "1. default ON instead of OFF"                       hdr   's/BOOL on = NO;/BOOL on = YES;/'
mtf "2. hooks installed unconditionally while OFF"       hdr   's/if \(on\) DMLockFirstPageInstallHooks\(\);/DMLockFirstPageInstallHooks();/'
mtf "3. Today View swipe blocked with page 2+"           rule  's/return todayOnHome \? 0 : 1;/return todayOnHome ? 1 : 1;/'   # (keeps the parameter used, as 15)
mtf "4. jiggle mode still locked to page 1"              rule  's/!isEditing && /(isEditing >= -1) && /'
mtf "5. iPadOS 18 Control Center folder view caught"     rule  's/strcmp\(base, "SpringBoard"\) == 0/1/'
mtf "6. open Home Screen folder (SBFloatyFolderView) caught" hdr 's/isKindOfClass:gLFPRootFolderViewClass/isKindOfClass:[UIView class]/g; s/return fv == mainRFV;/return YES;/'
mtf "7. RTL swipe direction inverted"                    rule  's/int towardPage2 = rtl \? \(mx > 0\.0\) : \(mx < 0\.0\);/int towardPage2 = mx < 0.0;/'
mtf "8. Today View return fling overshoots into page 2"  hdr   's/target->x = MSBDLockFirstPageClampOffsetX\(target->x, page1X, rtl\);/(void)page1X; (void)rtl;/'
mtf "9. exiting jiggle mode stays on page 3"             hdr   's/DMLockFirstPageSnapIfNeeded\(YES\);/(void)0;/'
mtf "10. page dots tap escapes page 1"                   hdr   's/if \(DMLockFirstPageShouldBlockPageControlGesture\(self, gr\)\) return NO;/(void)0;/'
mtf "11. Finder window View menu omits Fix View to First Page" sbx 's/MSBD_LOCK_FIRST_PAGE_MENU_ROW\(items, btn\);/(void)0;/'
mtf "12. Desktop.plist default true instead of false"    plist 's/<false\/>/<true\/>/'
mtf "13. View button tap handler frozen at creation time" sbx  's/\^\(UIButton \*b\) \{ if \(DMFinderNamedInBar\(\)\) DMOpenFinderViewMenu\(b\); else DMFinderDesktopViewMenuOpen\(b\); \}/finderTitles ? ^(UIButton *b) { DMOpenFinderViewMenu(b); } : ^(UIButton *b) { DMFinderDesktopViewMenuOpen(b); }/'
mtf "14. LockFirstPage Recent path diverges from MSBD_GUARD_RECENT" hdr 's/#define MSBD_RECENT_SWITCH_PATH MSBD_GUARD_RECENT/#define MSBD_RECENT_SWITCH_PATH "\/var\/jb\/var\/mobile\/Library\/Preferences\/com.besiktasliseba.macstatusbar.recent"/'
mtf "15. Today-side swipe moves while Today View is in the menu bar" rule 's/return todayOnHome \? 0 : 1;/return todayOnHome ? 0 : 0;/'   # (keeps the parameter used: -Wextra -Werror refused a plain return 0)
mtf "16. Today View state not asked at gesture begin"    hdr   's/DMLockFirstPageTodayOnHomeScreen\(fv\) \? 1 : 0/1/'
mtf "17. iPadOS 15 Today View page on the Home Screen ignored" hdr 's/if \(page && !DMLockFirstPageAskBool/if (0 && page && !DMLockFirstPageAskBool/'
mtf "18. unknown iPadOS (no allowsHomeScreenOverlay) fails closed" hdr 's/isEqualToString:DMSMExpect\(\@encode\(BOOL\), NULL\)\]\) return YES;/isEqualToString:DMSMExpect(\@encode(BOOL), NULL)]) return NO;/'
mtf "19. the clamp only while a finger moves (the 1.8.9.5 gate)" hdr 's/if \(!sv \|\| !DMLockFirstPageActiveForRootView\(fv\) \|\| !DMLockFirstPageIsPagingScrollView\(fv, sv\)\) return;/if (!sv || !(sv.isTracking || sv.isDragging || sv.isDecelerating) || !DMLockFirstPageActiveForRootView(fv) || !DMLockFirstPageIsPagingScrollView(fv, sv)) return;/'
mtf "20. the clamp moves any scroll view of the root folder view's" hdr 's/if \(own\) return own == sv;/if (own) return YES;/'
mtf "21. a pointer's vertical scroll taken as a finger's pull" rule 's/if \(fabs\(mx\) <= fabs\(my\)\) return 1;/if (fabs(mx) <= fabs(my)) return 0;/'
mtf "22. the pan never asked for UIKit's scroll event" hdr 's/int askable = m && /int askable = 0 && m && /'
mtf "23. a pointer's scroll toward the menu bar's Today View begins" rule 's/    if \(!todayOnHome\) return 1;/    (void)todayOnHome;/'
mtf "24. the pointer rule's RTL inverted" rule 's/return rtl \? \(mx > 0\.0\) : \(mx < 0\.0\);/return mx < 0.0;/'
mtf "25. any view above the search view taken for its root folder view" hdr 's/if \(gLFPRootFolderViewClass && \[p isKindOfClass:gLFPRootFolderViewClass\]\) fv = p;/fv = p;/'
mtf "26. held in jiggle mode / page management / on an external screen" hdr 'if (/static BOOL DMLockFirstPageHoldsHomeOf\(UIView \*v\) \{/ .. /^\}/) { s/return DMLockFirstPageActiveForRootView\(fv\);/return fv != nil;/ }'
mtf "27. a search view in another window taken for the Home Screen's" hdr 's/if \(home && v.window && home.window == v.window\) fv = home;/if (home) fv = home;/'
mtf "28. the search view's own root folder view never looked for" hdr 's/for \(UIView \*p = v.superview; p && !fv; p = p.superview\)/for (UIView *p = nil; p \&\& !fv; p = p.superview)/'
mtf "29. the export answers something else" hdr 's/BOOL MSBDLockFirstPageHoldsHome\(UIView \*v\) \{ return DMLockFirstPageHoldsHomeOf\(v\); \}/BOOL MSBDLockFirstPageHoldsHome(UIView *v) { return v != nil; }/'
mtf "30. programmatic page clamp leaves page dots on dot 2+" hdr 's/\(\(UIPageControl \*\)pc\)\.currentPage = 0;/(void)pc;/'
mtf "31. Desktop.plist footer omits App Library Dock icon wording" plist 's/the App Library icon in the Dock stay available/App Library stay available/'

exit $rc
