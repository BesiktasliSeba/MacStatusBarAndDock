#!/bin/bash
# FEATURE: desktop-notes
# test-viewmenuall.sh: 309 (KT 17 Dec: "Settings app has no view menu for example and fix view to first page cannot be currently enabled when
# inside it, it should be possible"). Fix View to First Page on the View menu with anything in front, the macOS way: an app's own View menu takes
# it at its end under a divider; where the iPad's bar has no View for what is in front (Settings, every app with Show Apps' Own Menus off, our own
# windows but Finder's, the Home Screen with Finder off) a View menu of ours with it, where a Mac's View goes; never on another display's bar.
# The real code on the Mac (test-viewmenuall.m, Mac Catalyst UIKit): the bar layout's lines from the app's titles to the titles it lays out
# (statusbar/MSBDBarLayout.x), the opener of the app's menus with its rows (statusbar/MSBDAppMenusHost.x), Fix View to First Page's rows for a
# View menu (statusbar/MSBDDesktopNotes.m) and common/AppMenuRules.h; then site checks and made-to-fail copies, each must fail.
# (Finder's and the desktop's own View menus: test-lockfirstpage.sh; the bar's room for the titles: test-barends.sh)
set -u
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
M0="$W/m04view.x"; D0=../statusbar/MSBDDesktopNotes.m; R0=../common/AppMenuRules.h; H0=../statusbar/MSBDDesktopNotes.h

fnx() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # a function by its first line

run_suite() {   # $1 the menu bar module (m04view), $2 MSBDDesktopNotes.m, $3 AppMenuRules.h, $4 dir, $5 mode (full|mtf): 0 pass, 1-90 failed checks, 99 no build
  local M=$1 D=$2 R=$3 d=$4 mode=$5 out rc
  mkdir -p "$d"
  cp ../common/*.h "$d/"
  cp "$R" "$d/AppMenuRules.h"
  awk 'index($0, "    NSArray<NSString *> *amWant = DMAMTitlesToLay(fg, amBundle);") == 1 {f=1} f && index($0, "    NSMutableArray<NSString *> *amShown = ") == 1 {exit} f {print}' "$M" > "$d/layout.inc"
  { fnx "$M" 'static NSArray *DMAMRows(NSString *bundle, NSString *menu) {'
    fnx "$M" 'static NSInteger DMAMSlotOf(UIButton *b) {'
    fnx "$M" 'static void DMOpenAppOwnMenu(UIButton *btn) {'; } > "$d/opener.inc"
  { fnx "$D" '__attribute__((noinline)) static NSArray *DMLockFirstPageViewMenuRows(NSArray *appRows, UIButton *btn) {'
    grep -F 'MSBD_INTERNAL NSArray *MSBDLockFirstPageViewMenuRows(NSArray *appRows, UIButton *btn) {' "$D" | sed 's/^MSBD_INTERNAL /static /'; } > "$d/viewrows.inc"
  grep -q 'amWant' "$d/layout.inc" && [ "$(grep -c '^static ' "$d/opener.inc")" = 3 ] \
    || { echo "FAIL  the code was not found (layout $(wc -l < "$d/layout.inc" | tr -d ' ') lines, opener $(grep -c '^static ' "$d/opener.inc"))"; return 99; }
  xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$d" \
        -framework UIKit -o "$d/t" test-viewmenuall.m 2> "$d/cc.txt" || { [ "$mode" = full ] && cat "$d/cc.txt"; return 99; }
  out=$("$d/t" 2>&1); rc=$?
  [ "$mode" = full ] && echo "$out"
  return $rc
}

fails=0
run_suite "$M0" "$D0" "$R0" "$W/real" full || { echo "FAIL  the real code"; fails=1; }

# site checks: where the pieces sit
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
L=../statusbar/MSBDBarLayout.x; A=../statusbar/MSBDAppMenusHost.x
check "the layout adds View of ours right after the app's titles are known, before they are laid out (and the desktop's / Finder's View known)" \
  "awk '/BOOL desktopView = /{a=NR} /NSArray<NSString \\*> \\*amWant = DMAMTitlesToLay\\(fg, amBundle\\);/{b=NR} /if \\(MSBDAppMenuOursView\\(barTV != nil, finderTitles, desktopView, appRight > 0\\)\\) amWant = MSBDAppMenuTitlesWithView\\(amWant\\);/{c=NR} /NSMutableArray<NSString \\*> \\*amShown = /{e=NR} END{exit !(a && a < b && b < c && c < e)}' $L"
check "the opener gives every View menu Fix View to First Page's rows (the app's, or ours alone), on the iPad's bar" \
  "fnx $M0 'static void DMOpenAppOwnMenu(UIButton *btn) {' | grep -qF 'if ([menu isEqualToString:kMSBDAppMenuView]) items = MSBDLockFirstPageViewMenuRows(items, b);'"
check "the rows' function is declared for the menu bar's files (no implicit declaration: -Werror)" \
  "grep -qF 'MSBD_INTERNAL NSArray *MSBDLockFirstPageViewMenuRows(NSArray *appRows, UIButton *btn);' $H0 && grep -qF '#import \"MSBDDesktopNotes.h\"' $A"
check "Fix View to First Page's row in a View menu is the switch's own setter and title (the same as the desktop's and Finder's)" \
  "fnx $D0 '__attribute__((noinline)) static NSArray *DMLockFirstPageViewMenuRows(NSArray *appRows, UIButton *btn) {' | grep -qF 'DMLockFirstPageSetFromMenu(!gLockFirstPage);' \
   && fnx $D0 '__attribute__((noinline)) static NSArray *DMLockFirstPageViewMenuRows(NSArray *appRows, UIButton *btn) {' | grep -qF '@MSBD_LOCK_FIRST_PAGE_TITLE'"
check "no em dash in the changed files" "! grep -q \$'\\xe2\\x80\\x94' $R0 test-viewmenuall.m test-viewmenuall.sh"

echo "-- made-to-fail copies (each must fail)"
k=0
mtf() {   # $1 label, $2 which (m04|notes|rules), $3 perl expression
  local label=$1 kind=$2 expr=$3 d="$W/m$((++k))" M=$M0 D=$D0 R=$R0 src dst mrc
  mkdir -p "$d"
  case $kind in
    m04)   src=$M0; dst="$d/m04view.x"; M=$dst;;
    notes) src=$D0; dst="$d/MSBDDesktopNotes.m"; D=$dst;;
    rules) src=$R0; dst="$d/AppMenuRules.h"; R=$dst;;
  esac
  perl -pe "$expr" "$src" > "$dst"
  if cmp -s "$src" "$dst"; then echo "FAIL  the copy did not change ($kind): $label"; fails=1; return; fi
  run_suite "$M" "$D" "$R" "$d/w" mtf; mrc=$?
  if [ $mrc -gt 0 ] && [ $mrc -lt 99 ]; then echo "PASS  caught: $label"; else echo "FAIL  escaped ($mrc): $label"; fails=1; fi
}
mtf "1. no View of ours in the layout (1.9.0)"                     m04   's/^    if \(MSBDAppMenuOursView\(barTV != nil, finderTitles, desktopView, appRight > 0\)\) amWant = MSBDAppMenuTitlesWithView\(amWant\);.*$//'
mtf "2. View of ours put last, not where a Mac's goes"             rules 's/if \(o != NSNotFound && o > viewAt\) \{ at = i; break; \}/(void)o;/'
mtf "3. View of ours on another display's bar too"                 rules 's/return !tvBar && !finderView/return (tvBar || !tvBar) \&\& !finderView/'
mtf "4. View of ours over Finder's or the desktop's"               rules 's/ && !desktopView && titlesShown;/ \&\& titlesShown \&\& (desktopView || !desktopView);/'
mtf "5. a second View when the app has its own"                    rules 's/if \(\[titles containsObject:kMSBDAppMenuView\] \|\| /if (/'
mtf "6. no View menu gets Fix View to First Page (the opener as before)" m04 's/^        if \(\[menu isEqualToString:kMSBDAppMenuView\]\) items = MSBDLockFirstPageViewMenuRows\(items, b\);.*$//'
mtf "7. Fix View to First Page first, not at the app's View's end" notes 's/\[items addObject:r\];/[items insertObject:r atIndex:0];/'
mtf "8. no divider between the app's rows and Fix View to First Page" notes 's/if \(items.count\) \[items addObject:\[NSNull null\]\];/(void)0;/'
mtf "9. Fix View to First Page on another display's bar"           notes 's/if \(DMExternalScreenOf\(btn\) != nil\) return appRows \?: \@\[\];/(void)0;/'
mtf "10. its tick not shown"                                       notes 's/r.checked = gLockFirstPage;/r.checked = NO;/'
mtf "11. View of ours waits on an app that is not there (switch off, our window)" m04 's/BOOL ours = !DMExternalScreenOf\(btn\) && \[menu isEqualToString:kMSBDAppMenuView\] && \(!gAMOn \|\| !bundle.length \|\| \(!otherBar && DMNativeActiveApp\(\) != nil\)\);/BOOL ours = NO;/'
mtf "13. our own window's View asks the app behind it (its rows under TextEdit)" m04 's/ \|\| \(!otherBar && DMNativeActiveApp\(\) != nil\)\);/);/'
mtf "14. View of ours on another display's bar in use (309 as committed: its app's View lost)" m04 's/BOOL ours = !DMExternalScreenOf\(btn\) \&\& /BOOL ours = /'
mtf "12. the row's pick does nothing"                              notes 's/DMLockFirstPageSetFromMenu\(!gLockFirstPage\);/(void)0;/'

[ "$fails" = 0 ] && echo "test-viewmenuall: all pass" || { echo "test-viewmenuall: FAILED"; exit 1; }
