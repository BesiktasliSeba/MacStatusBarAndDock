#!/bin/bash
# Mac test of the Home Screen's swipe down and a pointer's scroll (KT, 1.8.2: "if i slide two fingers down on trackpad on the homescreen behind the
# window app library should not launch"): a trackpad's two-finger scroll moves the Home Screen search view's pan as a finger does, so Swipe Down
# Opens App Library opened the App Library for it beside a window too. With a window of ours on screen a pointer's scroll down is nothing now; a
# finger, and a scroll with no window shown, as before (dock/SwipeDownRule.h, test-swipescroll.c). Then the wiring as built (dock/Dock.x, the
# window check in statusbar/StatusBar.x), and Settings > Dock's Magnification footer (1.8.2 item 1).
# 1.8.9.6: with Fix View to First Page holding the Home Screen, a pointer's scroll down opens nothing
# either (MacStatusBar's answer, statusbar/MSBDDesktopNotes.m MSBDLockFirstPageHoldsHome, asked by the Dock with dlsym); then made-to-fail copies.
set -e
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")"
N=${TSS_N:-../statusbar/MSBDDesktopNotes.m}; A=${TSS_A:-../common/CrossPartAPI.h}
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb ../statusbar "$W/sb-m08/StatusBar.x"
K=${TSS_K:-../dock/Dock.x}; L=${TSS_L:-../dock/SwipeDownRule.h}; mkdir -p "$W/m07"; { cat "$W/sb-m08/StatusBar.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; S="$W/m07/StatusBar.x"; P=../dock/dockmagnificationprefs/Resources/Root.plist
fails=0
mkdir -p "$W/dock" "$W/tools"; cp "$L" "$W/dock/SwipeDownRule.h"; cp test-swipescroll.c "$W/tools/"
clang -O2 -Wall -Wno-unused-function -o "$W/tss" "$W/tools/test-swipescroll.c" && "$W/tss" || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
# the search view's hook (the file's default one, not SwipeUpFix's): from its first line to its %end
hook() { awk '/^%hook SBSearchScrollView/{n++} n==2{print} n==2&&/^%end/{exit}' "$K"; }
fns() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$S"; }
check "the rule is the header's (the Mac test runs the same code): a pan with no touch is a pointer's scroll; beside a window of ours it is not the swipe down" \
  "grep -q '^#import \"SwipeDownRule.h\"' $K \
   && grep -q '^static inline int DMPanIsPointerScroll(unsigned long touches, int scrollAskable, int scrollEvent) { return scrollAskable ? scrollEvent != 0 : touches == 0; }' $L \
   && grep -q '^static inline int DMSwipeDownTakesPan(unsigned long touches, int scrollAskable, int scrollEvent, int windowOnScreen, int pageFixed) { return !(DMPanIsPointerScroll(touches, scrollAskable, scrollEvent) \&\& (windowOnScreen || pageFixed)); }' $L"
check "  ... what drives the pan asked of it in release builds too: UIKit's scroll event, shape-checked (code review 1.8.2, 13: a finger's deferred pan holds no touch once it has lifted)" \
  "hook | grep -q 'BOOL askable = aem && !strcmp(method_getTypeEncoding(aem) ?: \"\", \"@24@0:8q16\");' && hook | grep -q 'id scroll = askable ? ((id (\\*)(id, SEL, long long))objc_msgSend)(gesture, ae, 10) : nil;' \
   && hook | awk '/^#if DEBUG/{d=1} /^#endif/{d=0} /BOOL askable = aem/{if (d) bad=1; n++} END{exit !(n == 1 && !bad)}'"
check "the swipe down's own hook asks it, for a downward pan it would take (switch on, Spotlight button shown), after the top edge's pull and before the App Library is presented" \
  "hook | grep -q 'if (gSwipeDownOpensLibrary && DMSpotlightButtonShown() && \\[gesture isKindOfClass:\\[UIPanGestureRecognizer class\\]\\] &&' \
   && hook | awk '/if \\(CACurrentMediaTime\\(\\) - gTopPullAt < 0.5\\)/{a=NR} /if \\(!DMSwipeDownTakesPan\\(gesture.numberOfTouches, askable, scroll != nil, window, fixed\\) && !DMSwipeScrollOld\\(\\)\\)/{b=NR} /if \\(DMPresentAppLibrary\\(\\)\\)/{c=NR} END{exit !(a && b > a && c > b)}' \
   && hook | grep -q '^        BOOL pointer = DMPanIsPointerScroll(gesture.numberOfTouches, askable, scroll != nil) != 0;$' \
   && hook | grep -q '^        BOOL window = DMOurWindowOnScreen();$' \
   && hook | awk '/^        BOOL window = DMOurWindowOnScreen\\(\\);/{w=NR} /^        BOOL fixed = pointer && !window && DMFixViewHoldsHome\\(\\(UIView \\*\\)self\\);/{f=NR} /if \\(!DMSwipeDownTakesPan\\(/{b=NR} END{exit !(w && f > w && b > f)}'"
check "  ... and then does nothing: NO, so neither the App Library nor Spotlight's pull begins; its feature markers in release builds too (beside a window; on Fix View's page 1)" \
  "hook | awk '/if \\(!DMSwipeDownTakesPan\\(gesture.numberOfTouches, askable, scroll != nil, window, fixed\\) && !DMSwipeScrollOld\\(\\)\\)/{f=1} f&&/if \\(window\\) \\{/{w=1} f&&w&&/DM_FEATURE_MARK\\(\"swipe-down-scroll-beside-window\"\\);/{m=1} f&&m&&/\\} else \\{/{e=1} f&&e&&/DM_FEATURE_MARK\\(\"swipe-down-scroll-fixed-view\"\\);/{x=1} f&&/^            return NO;/{r=1} f&&/^        \\}/{exit} END{exit !(m && x && r)}' \
   && hook | awk '/^#if DEBUG/{d=1} /^#endif/{d=0} /DM_FEATURE_MARK\\(\"swipe-down-scroll-(beside-window|fixed-view)\"\\)/{if (d) bad=1; n++} END{exit !(n == 2 && !bad)}'"
check "  ... only there: paging left and right (the icon scroll view's own pan), the swipe up, the last page and the finger's paths do not ask it" \
  "[ \$(grep -c 'DMSwipeDownTakesPan(' $K) = 1 ] && [ \$(grep -c 'DMOurWindowOnScreen()' $K | tr -d ' ') -ge 1 ] && [ \$(grep -c 'DMFixViewHoldsHome(' $K | tr -d ' ') = 2 ] \
   && ! awk '/^%group SwipeUpFix/{f=1} f&&/DMSwipeDownTakesPan|DMOurWindowOnScreen|DMFixViewHoldsHome/{bad=1} f&&/^%end/&&++e==2{exit} END{exit !bad}' $K \
   && ! grep -n 'DMSwipeDownTakesPan\\|DMOurWindowOnScreen\\|DMFixViewHoldsHome' $K | grep -q -i 'IconScrollView\\|FolderScrollView\\|Overscroll\\|TrailingPage'"
check "  ... the debug builds' comparison switch (/tmp/msb-swipescroll-old: as before 1.8.2) is not in release builds: there it always answers NO" \
  "awk '/^#if DEBUG/{d=1; next} /^#else/{if (d) e=1; next} /^#endif/{d=0; e=0; next} d&&!e&&/^static BOOL DMSwipeScrollOld\\(void\\) \\{ return access\\(\"\\/tmp\\/msb-swipescroll-old\", F_OK\\) == 0; \\}/{a=1} e&&/^static BOOL DMSwipeScrollOld\\(void\\) \\{ return NO; \\}/{b=1} END{exit !(a && b)}' $K"
check "Fix View's page 1 is MacStatusBar's answer for this search view, found with dlsym (without MacStatusBar: not held), declared in the cross-part contract" \
  "awk '/^static BOOL DMFixViewHoldsHome\\(UIView \\*searchView\\) \\{/{f=1} f&&/dlsym\\(RTLD_DEFAULT, \"MSBDLockFirstPageHoldsHome\"\\)/{a=1} f&&/return holds && holds\\(searchView\\);/{b=1} f&&/^}/{exit} END{exit !(a && b)}' $K \
   && grep -A1 '^// EXPORT: MacStatusBarCore MSBDLockFirstPageHoldsHome main\$' $A | grep -q '^MSBD_EXPORT BOOL MSBDLockFirstPageHoldsHome(UIView \\*v);\$'"
check "  ... MacStatusBar's export asks Fix View's own rule: switched on, the root folder view the search view sits in (else the Home Screen's, in the same window), held only where every other Fix View rule holds (DMLockFirstPageActiveForRootView)" \
  "grep -q '^__attribute__((visibility(\"default\"))) BOOL MSBDLockFirstPageHoldsHome(UIView \\*v) { return DMLockFirstPageHoldsHomeOf(v); }\$' $N \
   && awk '/^__attribute__\\(\\(noinline\\)\\) static BOOL DMLockFirstPageHoldsHomeOf\\(UIView \\*v\\) \\{/{f=1} f&&/if \\(!gLockFirstPage \\|\\| !v\\) return NO;/{a=1} f&&/for \\(UIView \\*p = v.superview; p && !fv; p = p.superview\\) if \\(gLFPRootFolderViewClass && \\[p isKindOfClass:gLFPRootFolderViewClass\\]\\) fv = p;/{b=1} f&&/if \\(home && v.window && home.window == v.window\\) fv = home;/{c=1} f&&/return DMLockFirstPageActiveForRootView\\(fv\\);/{d=1} f&&/^}/{exit} END{exit !(a && b && c && d)}' $N"
check "a window of ours is MacStatusBar's answer, found with dlsym (it may load after the Dock; without it, no window of ours)" \
  "awk '/^static BOOL DMOurWindowOnScreen\\(void\\) \\{/{f=1} f&&/dlsym\\(RTLD_DEFAULT, \"MSBDWindowOnScreen\"\\)/{a=1} f&&/return shown && shown\\(\\);/{b=1} f&&/^}/{exit} END{exit !(a && b)}' $K"
check "MacStatusBar's answer: the engine's windows on the desktop shown (Stage Manager's window keys, else the top shown stage of Aerial, Zetsu, MilkyWay4), or a native window while their layer is shown; on the iPad's own screen only (code review 1.8.2, 13)" \
  "grep -q '^__attribute__((visibility(\"default\"))) BOOL MSBDWindowOnScreen(void) {' $S \
   && fns '__attribute__((visibility(\"default\"))) BOOL MSBDWindowOnScreen(void) {' | grep -q 'if (DMSMEngine() ? DMSMWindowKeysOn(main).count > 0 : DMTopStageOn(main) != nil) return YES;' \
   && fns '__attribute__((visibility(\"default\"))) BOOL MSBDWindowOnScreen(void) {' | grep -q 'if (!gNativeLayer || gNativeLayer.hidden || gNativeAway || DMSnapScreenOf(gNativeLayer) != main) return NO;' \
   && fns '__attribute__((visibility(\"default\"))) BOOL MSBDWindowOnScreen(void) {' | grep -q 'for (DMNativeWindow \\*w in gNativeWindows) if (!w.hidden) return YES;'"
check "  ... minimized, hidden and closing stages and full-screen Stage Manager windows are not windows on screen (the helpers it asks leave them out), nor those on another screen" \
  "fns 'static UIView *DMTopStageOn(UIScreen *screen) {' | grep -q 'if (!s.hidden && s.alpha > 0.05 && !DMStageMinimized(s) && DMStageBundle(s).length && !\\[objc_getAssociatedObject(s, kStageClosingKey) boolValue\\] && (!screen || DMSnapScreenOf(s) == screen)) top = s;' \
   && fns 'static NSArray<NSString *> *DMSMWindowKeysOn(UIScreen *screen) {' | grep -q 'if (k && card.window && !card.window.hidden && card.alpha > 0.01 && !DMSMCardIsFullSize(card) && (!screen || DMSnapScreenOf(card) == screen)) \\[out addObject:k\\];' \
   && grep -q '^static UIView \\*DMTopStage(void) { return DMTopStageOn(nil); }' $S && grep -q '^static NSArray<NSString \\*> \\*DMSMWindowKeys(void) { return DMSMWindowKeysOn(nil); }' $S"
check "Settings > Dock: the Magnification group's footer says it needs a trackpad or mouse (no em dash, never MacDock)" \
  "plutil -convert json -o - $P | python3 -I -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; g=[n for n,x in enumerate(it) if x.get(\"cell\")==\"PSGroupCell\" and x.get(\"label\")==\"Magnification\"]; f=it[g[0]].get(\"footerText\",\"\") if len(g)==1 else \"\"; sys.exit(0 if f==\"Magnification shows with a trackpad or mouse.\" and it[g[0]+1].get(\"key\")==\"enabled\" and it[g[0]+2].get(\"key\")==\"magnification\" and \"\\u2014\" not in f and \"MacDock\" not in f else 1)'"
if [ -z "${TSS_MTF:-}" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {   # $1 label, $2 file (K|L|N|A), $3 perl expression
    local d="$W/m$((++k))" src out rc
    mkdir -p "$d"
    case $2 in K) src=$K;; L) src=$L;; N) src=$N;; A) src=$A;; esac
    out="$d/$(basename "$src")"
    perl -pe "$3" "$src" > "$out"
    if cmp -s "$src" "$out"; then echo "FAIL  made-to-fail copy did not change $2: $1"; fails=1; return; fi
    rc=0; env TSS_MTF=1 "TSS_$2=$out" bash "$SELF" >/dev/null 2>&1 || rc=$?
    if [ $rc -ne 0 ]; then echo "PASS  caught: $1"; else echo "FAIL  escaped: $1"; fails=1; fi
  }
  mtf "the rule ignores Fix View's page 1 (the wheel opens the App Library again)" L 's/&& \(windowOnScreen \|\| pageFixed\)\); \}/\&\& (windowOnScreen || (pageFixed \&\& 0))); }/'
  mtf "a finger's swipe down refused on Fix View's page 1 too"                      L 's/return !\(DMPanIsPointerScroll\(touches, scrollAskable, scrollEvent\) && \(windowOnScreen \|\| pageFixed\)\);/return !((DMPanIsPointerScroll(touches, scrollAskable, scrollEvent) \&\& windowOnScreen) || pageFixed);/'
  mtf "the Dock never asks Fix View (fixed always NO)"                               K 's/BOOL fixed = pointer && !window && DMFixViewHoldsHome\(\(UIView \*\)self\);/BOOL fixed = NO;/'
  mtf "Fix View asked for a finger's swipe too"                                      K 's/BOOL fixed = pointer && !window && /BOOL fixed = !window \&\& /'
  mtf "the Dock looks for the wrong symbol"                                          K 's/dlsym\(RTLD_DEFAULT, "MSBDLockFirstPageHoldsHome"\)/dlsym(RTLD_DEFAULT, "MSBDLockFirstPageHolds")/'
  mtf "the fixed-view feature marker dropped"                                        K 's/DM_FEATURE_MARK\("swipe-down-scroll-fixed-view"\);//'
  mtf "MacStatusBar takes any view above the search view for its root folder view"  N 's/if \(gLFPRootFolderViewClass && \[p isKindOfClass:gLFPRootFolderViewClass\]\) fv = p;/fv = p;/'
  mtf "MacStatusBar skips Fix View's own rule (jiggle mode, an external screen ...)" N 'if (/static BOOL DMLockFirstPageHoldsHomeOf\(UIView \*v\) \{/ .. /^\}/) { s/return DMLockFirstPageActiveForRootView\(fv\);/return fv != nil;/ }'
  mtf "MacStatusBar takes any window's search view for the Home Screen's"           N 's/if \(home && v.window && home.window == v.window\) fv = home;/if (home) fv = home;/'
  mtf "the export left out of the cross-part contract"                               A 's/^\/\/ EXPORT: MacStatusBarCore MSBDLockFirstPageHoldsHome main$/\/\/ (removed)/'
  mtf "1.8.2: a pointer's scroll beside a window opens the App Library again"            L 's/&& \(windowOnScreen \|\| pageFixed\)\); \}/\&\& (pageFixed || (windowOnScreen \&\& 0))); }/'
fi
[ $fails = 0 ] && echo "test-swipescroll: all checks pass" || { echo "test-swipescroll: checks FAILED"; exit 1; }
