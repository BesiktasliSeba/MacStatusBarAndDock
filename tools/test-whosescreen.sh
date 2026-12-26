#!/bin/bash
# FEATURE: external-display
# test-whosescreen.sh -- with another display connected, a question about the iPad is answered by the iPad's own windows (1.9.5.3): the Dock's middle and
# whether it is out, the status bar's window, the on-screen keyboard's height, the three dots in the bar, where the Wi-Fi password is asked for. The real
# functions with stand-ins (test-whosescreen.m), then made-to-fail copies. WS_TREE: another tree, e.g. 1.9.5.2's (it must fail there).
cd "$(dirname "$0")" || exit 1
T0=${WS_TREE:-..}; W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-whose.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
fn() { awk -v h="$2" '!p && index($0, h) == 1 && $0 !~ /;[ \t]*(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }
run() {   # $1 the tree's statusbar folder, $2 dir: 0 good, 1 rows fail, 99 not built
  mkdir -p "$2"; grep '^static BOOL DMOnIPadScreen(UIWindow \*w) {' "$1/MSBDNativeWindowFinder.m" > "$2/whose-real.inc"
  while IFS='|' read -r f h; do
    fn "$1/$f" "$h" > "$2/one"; [ -s "$2/one" ] || { echo "FAIL  not found: $h"; return 99; }
    cat "$2/one" >> "$2/whose-real.inc"
  done <<'L'
MSBDWindowCore.x|static CGFloat DMDockCenterX(void) {
MSBDWindowCore.x|static BOOL DMDockOnScreen(void) {
StatusBar.x|static UIWindow *DMStatusBarWindow(void) {
MSBDWindowCore.x|static CGFloat DMMeasureKeyboardHosts(
MSBDBarLayout.x|static NSString *DMPointOnOneDots(UIView *aff, CGPoint p) {
MSBDBarLayout.x|static BOOL DMPointOnMultitaskingDots(UIView *fromView, CGPoint point) {
MSBDSystemMenus.m|static UIView *DMWiFiSheetHost(void) {
MSBDNativeWindowFinder.m|static UIWindow *DMNativeWindowTaking(CGPoint p, CGFloat aboveLevel) {
MSBDNativeWindowFinder.m|static BOOL DMPointOnKeyboardOf(CGPoint p, UIScreen *screen) {
MSBDNativeWindowFinder.m|static BOOL DMPointOnOwnKeyboard(CGPoint p) {
MSBDNativeWindowFinder.m|static id DMFFFloatingDockController(void) {
MSBDLegacyEngines.x|static id DMFloatingDockController(void) {
MSBDLegacyEngines.x|static CGFloat DMSpringBoardDockHeight(void) {
MSBDSystemUtilities.m|static UIView *DMAMDockPlatter(void) {
MSBDDesktopNotes.m|static CGRect DMDockedKeyboardShown(BOOL *sawHost) {
MSBDDesktopNotes.m|static void DMDesktopDockUnder(NSString *reason, BOOL on, CGFloat low) {
MSBDDesktopNotes.m|static BOOL DMKeyboardForTheDock(void) {
L
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -DMSBD_EXT15=0 -I"$2" -framework Foundation -framework CoreGraphics -o "$2/t" test-whosescreen.m 2> "$2/cc.txt" || { head -20 "$2/cc.txt"; echo "FAIL  not built"; return 99; }
  "$2/t"
}
run "$T0/statusbar" "$W/real" || fails=1
site() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
site "the free desktop is measured against the iPad's Dock only" "fn '$T0/statusbar/MSBDWindowCore.x' 'MSBD_WINDOW_CORE_SHARED CGRect DMUsableArea(void) {' | grep -qF 'isEqualToString:@\"SBFloatingDockWindow\"] || DMExternalScreenOf(w)) continue;'"
site "the thickness of a Dock at the side is the iPad's Dock's" "fn '$T0/statusbar/MSBDWindowCore.x' 'static double DMDockSideStripNow(CGSize screen, int side) {' | awk '/for \(UIWindow \*w in DMAllWindows\(\)\) \{/{a=NR} /^        if \(DMExternalScreenOf\(w\)\) continue;/{b=NR} END{exit !(a && b == a + 1)}'"
site "the strip above a Dock asks a Finder window of the iPad only for the iPad's Dock" "awk '/^%hook SBFloatingDockWindow/ {f=1} f {print} f && /^%end/ {exit}' '$T0/statusbar/MSBDInputRouter.x' | grep -qF 'if (!gNativeActive || (me.screen ?: [UIScreen mainScreen]) != gNativeLayer.screen) return h;'"
site "a click beside an active Finder window: only the iPad's Dock and menus keep it active" "fn '$T0/statusbar/MSBDNativeWindowFinder.m' '__attribute__((noinline)) static void DMNativeTouchBegan(UITouch *t) {' | grep -qF 'w == gNativePinnedLayer || w.alpha < 0.01 || !DMOnIPadScreen(w)) continue;'"
site "Stage Manager's tap that brings a window forward, on the display: our keyboard is never under it" "fn '$T0/statusbar/MSBDInputRouter.x' 'static BOOL DMSMTapToFrontOnOwnKeyboard(' | grep -qF 'if (screen != [UIScreen mainScreen]) return NO;'"
if [ -z "${WS_TREE:-}" ]; then
  echo "== made-to-fail copies"
  mtf() {   # $1 name, $2 file, $3 perl substitution
    k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d/s"
    for f in MSBDWindowCore.x StatusBar.x MSBDBarLayout.x MSBDSystemMenus.m MSBDNativeWindowFinder.m MSBDDesktopNotes.m MSBDLegacyEngines.x MSBDSystemUtilities.m; do ln -s "$(cd ../statusbar && pwd)/$f" "$d/s/$f"; done
    rm "$d/s/$2"; perl -0pe "$3" "../statusbar/$2" > "$d/s/$2"
    cmp -s "../statusbar/$2" "$d/s/$2" && { echo "FAIL  mtf $1: nothing changed"; fails=1; return; }
    run "$d/s" "$d/w" > "$d/out.txt" 2>&1; local r=$?
    if [ $r = 1 ]; then echo "PASS  mtf $1: caught ($(grep -c '^FAIL' "$d/out.txt") rows)"; else echo "FAIL  mtf $1: not caught ($r)"; tail -3 "$d/out.txt"; fails=1; fi
  }
  k=0
  mtf "the last Dock in the list gives the middle" MSBDWindowCore.x 's/ \|\| DMExternalScreenOf\(w\)\) continue;   \/\/ \(another display has a Dock/) continue;   \/\/ (another display has a Dock/'
  mtf "any display's Dock counts as out" MSBDWindowCore.x 's/ \|\| DMExternalScreenOf\(w\)\) continue;   \/\/ \(the iPad.s\)/) continue;/'
  mtf "the first status bar window in the list" StatusBar.x 's/ && !DMExternalScreenOf\(w\)\) return w;/) return w;/'
  mtf "another display's keyboard counts" MSBDWindowCore.x 's/if \(w\.hidden \|\| !onMain\) continue;/if (w.hidden) continue;/'
  mtf "the dots of the other display hold the bar" MSBDBarLayout.x 's/        if \(DMExternalScreenOf\(aff\) != here\) continue;[^\n]*\n//'
  mtf "a display's dots are measured on the iPad (680)" MSBDBarLayout.x 's/toCoordinateSpace:\(w\.screen \?: \[UIScreen mainScreen\]\)\.coordinateSpace\];   \/\/ \(that display/toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];   \/\/ (that display/'
  mtf "a touch in a display's bar is measured on the iPad (680)" MSBDBarLayout.x 's/toCoordinateSpace:\(here \?: \[UIScreen mainScreen\]\)\.coordinateSpace\]/toCoordinateSpace:[UIScreen mainScreen].coordinateSpace]/'
  mtf "Slide Over's dots left to the bar" MSBDBarLayout.x 's/CGRectGetMidY\(f\) - 17\.0\), bar/CGRectGetMidY(f) - 5.0), bar/'
  mtf "the lower half of the bar is theirs (698)" MSBDBarLayout.x 's/    if \(CGRectGetMinY\(f\) >= bar\) top = MAX\(top, bar\);[^\n]*\n//'
  mtf "the title above lower dots is theirs (680)" MSBDBarLayout.x 's/CGFloat top = MAX\(0\.0, CGRectGetMidY\(f\) - 17\.0\), bar/CGFloat top = 0.0, bar/'
  mtf "the password asked for in the first bar that has the icon" MSBDSystemMenus.m 's/        if \(DMExternalScreenOf\(fg\)\) continue;[^\n]*\n//'
  mtf "a window of the display covers the iPad's Finder window" MSBDNativeWindowFinder.m 's/w\.windowLevel <= aboveLevel \|\| w\.alpha < 0\.01 \|\| !DMOnIPadScreen\(w\)/w.windowLevel <= aboveLevel || w.alpha < 0.01/'
  mtf "a keyboard of the display takes the iPad's touch" MSBDNativeWindowFinder.m 's/if \(w\.hidden \|\| w\.alpha < 0\.01 \|\| \(w\.screen \?: \[UIScreen mainScreen\]\) != screen\) continue;/if (w.hidden || w.alpha < 0.01) continue;/'
  mtf "the display's keyboard is only found while the iPad has one (706)" MSBDNativeWindowFinder.m 's/if \(pad && !keyboardUp\) continue;/if (!keyboardUp) continue;/'
  mtf "a hardware keyboard's bar on the display counts as keys (706)" MSBDNativeWindowFinder.m 's/height > \(pad \? 1\.0 : 150\.0\)/height > 1.0/'
  mtf "a Dock folder opens on whichever display comes first" MSBDNativeWindowFinder.m 's/ \|\| \(\(UIWindowScene \*\)sc\)\.screen != \[UIScreen mainScreen\]\) continue;/) continue;/'
  mtf "the height of the first Dock in the list, kept for good (680)" MSBDLegacyEngines.x 's/ \|\| DMExternalScreenOf\(w\)\) continue;   \/\/ \(the iPad.s: a display.s, found first/) continue;   \/\/ (/'
  mtf "Activity Monitor's drag is measured against any Dock (680)" MSBDSystemUtilities.m 's/ \|\| DMExternalScreenOf\(w\)\) continue;   \/\/ \(measured against a display/) continue;   \/\/ (/'
  mtf "the first Dock in the list goes under the keyboard" MSBDDesktopNotes.m 's/ && w\.windowLevel > want && \(w\.screen \?: \[UIScreen mainScreen\]\) == \[UIScreen mainScreen\]\)/ \&\& w.windowLevel > want)/'
  mtf "a search in the display's Dock counts as one in the iPad's (681)" MSBDDesktopNotes.m 's/if \(w\.isKeyWindow && !w\.hidden && \(w\.screen \?: \[UIScreen mainScreen\]\) == \[UIScreen mainScreen\] && /if (w.isKeyWindow \&\& !w.hidden \&\& /'
  mtf "the display's docked keyboard counts" MSBDDesktopNotes.m 's/if \(w\.hidden \|\| w\.alpha < 0\.01 \|\| \(w\.screen \?: screen\) != screen\) continue;/if (w.hidden || w.alpha < 0.01) continue;/'
  mtf "  ... in the first bar at all" MSBDSystemMenus.m 's/if \(!DMExternalScreenOf\(fg\) && fg\.window/if (fg.window/'
fi
[ $fails = 0 ] && echo "test-whosescreen: all pass" || { echo "test-whosescreen: FAILED"; exit 1; }
