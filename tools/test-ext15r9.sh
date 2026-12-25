#!/bin/bash
# test-ext15r9.sh: The iPadOS 15 desktop on an external display: its Dock, its menu bar and its overview (22 Dec 2026).
#   edges     Automatically Hide and Show: when the pointer at an edge brings the menu bar or the Dock, and when it goes
#   icons     iPadOS's own status icons as far apart as ours
#   panel     Launchpad and Downloads take the keys only while the pointer is there and the iPad is unlocked
#   dock      a right click on one of the Dock's icons: its menu, which keeps a hidden Dock there and not the menu bar
#   strip     Command-Tab comes up where the pointer is, and is given back
#   layouts   the Window menu's and the window keys' places are the iPad's own, and two halves do not lie over each other
#   overview  the Mac Switcher there: its places (the iPad's own rule), its ways in, and that it closes before a window comes, goes or moves
# The pure rules are cut out of statusbar/Ext15Desktop.m (E15R9_E: another copy) and statusbar/MSBDMacSwitcher.m (E15R9_S) and run on the Mac
# (test-ext15r9.m); then the site checks, also in Ext15Overview.h (E15R9_O); then made-to-fail copies, each must fail (E15R9_NO_MTF=1: none).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
E0=${E15R9_E:-../statusbar/Ext15Desktop.m}; S0=${E15R9_S:-../statusbar/MSBDMacSwitcher.m}; O0=${E15R9_O:-../statusbar/Ext15Overview.h}
fn() {   # $1 file, $2 first line: one function (or one line), by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
insideswitch() {   # $1 file, $2 text: is the first line holding it inside "#if MSBD_EXT15" (not its #else)?
  awk -v s="$2" '
    /^#if MSBD_EXT15/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#(else|elif)/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
    index($0, s) { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; print ok ? "yes" : "no"; found = 1; exit }
    END { if (!found) print "missing" }' "$1"
}
before() {   # $1 text, $2 first, $3 second: both there, the first on an earlier line
  local a b
  a=$(grep -nF -m1 -- "$2" <<< "$1" | cut -d: -f1); b=$(grep -nF -m1 -- "$3" <<< "$1" | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}
build() {   # $1 Ext15Desktop.m, $2 MSBDMacSwitcher.m, $3 dir, $4 quiet
  local f
  mkdir -p "$3"; : > "$3/one-r9.inc"
  for f in 'static BOOL XEdgeBrings(BOOL away, BOOL now, CGFloat fromEdge, CGFloat keeps, BOOL held) {' \
           'static BOOL XPanelTakesKeys(BOOL panel, BOOL spotlight, BOOL pointerThere, BOOL locked) {' \
           'static double XWholePixel(double v) {' \
           'static CGPoint XEdgeKept(CGRect asked, CGSize size, CGRect area, CGFloat near) {' \
           'static void XIconSpread(int n, const double *nearEdge, const double *farEdge, const BOOL *withNext, double gap, double *move) {'; do
    fn "$1" "$f" > "$3/one.tmp"; [ -s "$3/one.tmp" ] || { echo "FAIL  not found in $1: $f"; return 99; }; cat "$3/one.tmp" >> "$3/one-r9.inc"
  done
  grep -m1 '^static const CGFloat kMSWMaxScale' "$2" >> "$3/one-r9.inc"
  fn "$2" 'static void DMMSWArrange(NSArray<DMMSWTile *> *tiles, CGRect area, CGFloat titleH) {' > "$3/one.tmp"
  [ -s "$3/one.tmp" ] || { echo "FAIL  not found in $2: DMMSWArrange"; return 99; }
  cat "$3/one.tmp" >> "$3/one-r9.inc"
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror=implicit-function-declaration -I"$3" \
    -framework Foundation -framework CoreGraphics -o "$3/t" test-ext15r9.m 2> "$3/cc.txt" \
    || { [ -n "$4" ] || cat "$3/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  return 0
}
sites() {   # $1 Ext15Desktop.m, $2 MSBDMacSwitcher.m, $3 Ext15Overview.h, $4 quiet: the number of site checks that fail
  local E=$1 S=$2 O=$3 q=$4 n=0 B f
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  has() { grep -qF -- "$1" <<< "$B"; }
  # -- edges
  B=$(fn "$E" 'static void XLeaveTV(double xFraction) {'); has 'XChromePointerGone();' && ok "edges: the pointer back on the iPad puts both away" || no "edges: the Dock stays out over a full-screen app"
  B=$(fn "$E" 'static void XTVSecond(void) {')
  has 'XTVDockFollow();' && has 'XOverviewSecond();' && ok "dock: it follows the iPad's in the desktop's one watch" || no "dock: it does not follow the iPad's"
  # -- a size chosen
  B=$(fn "$E" 'static BOOL XTVFollowMode(NSString *how) {'); before "$B" 'BOOL there = gOnTV;' 'XAllOff(); XAutoDesktop(' && before "$B" 'XAllOff(); XAutoDesktop(' 'XEnterTV(at.x);' && has 'if (there && gResTry < 0 && gTVWindow && !gTVWindow.hidden) {' \
    && ok "size: the pointer stays on the display it was on" || no "size: the pointer goes to the iPad"
  B=$(fn "$E" 'static void XTVAdd(NSString *bundle, double scale) {'); before "$B" 'size = XSnapSceneSize(size); boxFrame.size' 'if (!fs) boxFrame.origin.y = MAX(XTVBarHeight() * sc,' \
    && ok "size: a window's title strip stays below the menu bar" || no "size: a window comes back under the menu bar"
  # -- a window's look
  [ "$(grep -cF 'XBoxLook(box, fs);' "$E")" = 3 ] && ! grep -qF 'box.layer.cornerRadius = 10' "$E" && ok "look: every window, with or without a scene of its own, and full screen, by one rule" || no "look: a window is drawn its own way"
  has2() { grep -qF -- "$2" <<< "$1"; }
  has2 "$(fn "$E" 'static void XTVSecond(void) {')" 'XBoxLooksFollow();' && ok "look: Light and Dark follow the iPad" || no "look: an open window keeps Light or Dark"
  B=$(fn "$E" 'static void XBoxLook(UIView *box, BOOL fs) {'); has 'MAX(1, round(0.5 * k))' && ok "look: the hairline is a whole pixel" || no "look: the hairline falls between two pixels"
  B=$(fn "$E" 'static void XBoxLightsFollow(UIView *box, NSString *bundle) {   //')
  [ "$(grep -cF 'XBoxLightsFollow(box, bundle);' "$E")" = 2 ] && has 'return [gTVActiveBundle isEqualToString:b];' && has2 "$(fn "$E" 'static void XRelayoutTVBar(void) {   //')" 'MSBExt15LightsRefresh();' && ok "lights: grey on every window that is not the active one" || no "lights: the active window does not stand out"
  # -- the window behind it
  B=$(fn "$E" 'static void XTVFocusNext(NSString *gone, NSString *why) {   //'); has 'if (next && gOnTV) XFocusScene(next.scene, why);' && ok "next: the window behind is the active one; the keyboard goes there with the pointer on the display only" || no "next: a window closed there takes the keyboard from the iPad"
  for f in 'static void XTVClose(NSString *bundle) {' 'static void XAnimateMinimize(UIView *box, NSString *bundle, BOOL restore) {' 'static void XTVBackShown(NSString *bundle) {'; do
    B=$(fn "$E" "$f"); has 'XTVFocusNext(' && ok "next: after ${f%%(*}" || no "next: none after ${f%%(*}"
  done
  B=$(fn "$E" 'static MSBExt15TVApp *XFrontTVApp(void) {'); has '!gTVApps[k].minimized && !gTVApps[k].leaving' && ok "next: never the one on its way into the Dock" || no "next: the window that goes is still the front one"
  # -- where a window opens, and where it is let go
  B=$(fn "$E" 'static void XTVAdd(NSString *bundle, double scale) {'); before "$B" 'if (!fs && !(remembered && CGRectIntersectsRect(rem, b))) {' 'open = MSBExt15OpeningFrame(bundle,' && before "$B" 'open = MSBExt15OpeningFrame(bundle,' 'size = XSnapSceneSize(size); boxFrame.size' \
    && ok "open: the iPad's sizes for new windows, its own place first" || no "open: a new window does not ask for the size chosen in Settings"
  B=$(fn "$E" 'static BOOL XBoxDragMove(CGPoint translation, BOOL end) {'); has 'CGRect snapped = end ? XTVSnapped(gMoveBox, f, 15) : f;' && ok "snap: a window let go asks the iPad's rule, never while it moves" || no "snap: a window let go stays a few points beside the edge"
  # -- a click in the Dock
  B=$(sed -n '/^@implementation MSBExt15DockBox/,/^@end/p' "$E"); has 'CGRectInset(v.frame, -XDOCK_GAP / 2.0, -XDOCK_PAD);' && before "$B" 'slot.size.height += 200;' 'CGRectContainsPoint(slot, l)) return v;' && ok "Dock: an icon takes the click beside it and down to the display's edge" || no "Dock: a click at the display's edge under an icon goes to the desktop"
  # -- layouts
  B=$(fn "$E" 'static CGRect XTVSlot(NSString *name) {'); has 'MSBDWin_DMWindowSlotInArea(name, XRectTimes(XTVDesktopArea(), 1 / k)' && has2 "$(fn "$E" 'void MSBExt15TVWindowAction(NSString *what) {   //')" 'target = XTVSlot(what);' \
    && has2 "$(fn "$E" 'static CGRect XTVKeySlot(NSString *slot, CGRect now) {')" 'return XTVSlot(slot);' && ok "layouts: one rule, the iPad's, for the menu and the keys" || no "layouts: the display cuts its own"
  B=$(fn "$E" 'static CGRect XTVDesktopArea(void) {   //'); has 'CGRectMake(0, top, r.size.width, bottom - top)' && ok "layouts: they reach the display's edges" || no "layouts: a gap at the display's edges"
  has2 "$(fn "$E" 'static CGRect XTVBoxFor(MSBExt15TVApp *app, CGRect target, CGSize *scene) {')" 'if (!app.fullScreen) target.origin = XEdgeKept(' && has2 "$(fn "$E" 'static void XTVSetBoxFrame(MSBExt15TVApp *app, CGRect target) {')" 'target = XTVBoxFor(app, target, &scene);' && ok "layouts: a window asked to an edge ends there" || no "layouts: the right half lies over the left one"
  B=$(fn "$E" 'BOOL MSBExt15KeyPlace(NSArray<NSString *> *slots, BOOL back, NSString *why) {'); before "$B" 'if (!key) return NO;' 'XTVMoveBox(' && ok "keys: only for a window with the keyboard there" || no "keys: the iPad's windows lose theirs"
  B=$(fn "$(dirname "$E0")/MSBDWindowMinimize.x" 'static void DMHomeAwayKeysHome(id self, SEL _cmd, id sender) {'); before "$B" 'if (DM_EXT15 && MSBExt15KeyHide()) return;' 'o_HomeAwayKeysHome(' && ok "keys: Command-H hides the window there" || no "keys: Command-H sends the iPad Home"
  # -- one line in the bar
  grep -qF 'if (DM_EXT15 && MSBExt15IsTVView(fg) && tw > 0) MSBExt15TimeOnPixels(timeLabel);' "$(dirname "$E0")/MSBDBarLayout.x" && ok "bar: the time stands on whole pixels" || no "bar: the time is drawn between pixels"
  # -- the panels' keys
  B=$(fn "$E" 'static void XClosePanel(NSString *why) {'); before "$B" 'gTVPanel = nil;' 'XPanelKeys();' && ok "panel: closed, the app has the keys again" || no "panel: the keys stay with SpringBoard"
  has2 "$(fn "$E" 'static void XLeaveTV(double xFraction) {')" 'XPanelKeys();' && has2 "$(fn "$E" 'static void XStayOver(void) {')" 'XPanelKeys();' \
    && has2 "$(fn "$E" 'static void XEnterTV(double xFraction) {')" 'XStayOver();' && has2 "$(fn "$(dirname "$E0")/Ext15Carry.h" 'static void XCarryOver(CGPoint px) {')" 'XStayOver();' \
    && ok "panel: the pointer on the iPad again, the keys are the iPad's" || no "panel: it takes what is typed on the iPad"
  has2 "$(fn "$E" 'static void XDesktopStateOff(void) {')" 'gPanelFocusLock = nil; MSBDFocusUnlock(l);' && ok "panel: the keys come back with the desktop's end" || no "panel: the keys outlive the desktop"
  has2 "$(fn "$E" 'static void hHandleKey(id self, SEL _cmd, id ev) {')" '!gTVLocked && XPanelKey(ev)' && ok "panel: never a key of the Lock Screen's" || no "panel: a passcode typed goes to the panel"
  # -- Command-Tab
  B=$(fn "$E" 'void MSBExt15CmdTabShown(UIViewController *strip) {')
  before "$B" 'if (!MSBExt15PointerOnTV() || gTVLocked) { XCmdTabHome(' 'w.windowScene = gTVWindow.windowScene;' && before "$B" 'if (!XCmdTabOwnWindow(w, strip)' 'w.windowScene = gTVWindow.windowScene;' \
    && ok "strip: only with the pointer on the display, and only a window of its own" || no "strip: it goes to the display for a person at the iPad"
  has2 "$(fn "$E" 'static void XWindowOff(void) {')" 'XCmdTabHome(' && ok "strip: back on the iPad with the desktop's end" || no "strip: lost with the display"
  # -- a right click on an icon of the Dock
  B=$(fn "$E" 'static void XCursorRightClick(void) {')
  before "$B" 'if (MSBExt15MenuOpen()) { XCursorClick(); return; }' 'if (XDockRightClick(gTVCursorPos)) return;' && before "$B" 'XLayerTakes(XLayerRightClick' 'if (XDockRightClick(gTVCursorPos)) return;' \
    && before "$B" 'if (XDockRightClick(gTVCursorPos)) return;' 'XCursorClickApp(' && ok "dock: a right click on an icon is the Dock's, not the window's under it" || no "dock: a right click on an icon goes elsewhere"
  B=$(fn "$E" 'static void XChromeFollowCursor(CGPoint p) {   //')
  before "$B" 'if (!menu) gDockMenuUp = NO;' 'BOOL bar = XEdgeBrings(' && has 'XTVBarHeight() + 10, menu && !gDockMenuUp);' && has '/ k + 24 : 1e6, gDockMenuUp);' && ok "dock: a hidden Dock stays while its menu is open, the menu bar does not" || no "dock: the Dock goes away under its menu"
  B=$(fn "$E" 'static BOOL XDockRightClick(CGPoint p) {')
  has 'if (n && !n.minimized && !n.box.hidden && !n.leaving) XAnimateMinimize(n.box, b, NO);' && has 'add(@"Minimize", seen, NO, ^{' && ok "dock: a window that is not to be seen is not minimized" || no "dock: a window that is away is minimized again"
  # -- the overview's ways in
  B=$(fn "$S" 'static void DMMSWOpenOn(UIScreen *s, NSString *why) {')
  before "$B" 'if (DM_EXT15 && !DMMSWIsOpen() && MSBExt15MacSwitcherAsked(why)) return;' 'DMMSWM();' && ok "overview: asked before the iPad's view, at its one door" || no "overview: the iPad's view opens where the pointer cannot reach"
  [ "$(insideswitch "$S" 'MSBExt15MacSwitcherAsked(why)')" = yes ] && [ "$(insideswitch "$S" 'void MSBExt15Arrange(')" = yes ] && [ "$(insideswitch "$S" 'MSBExt15PointerOnTV()')" = yes ] \
    && ok "overview: its lines in the Mac Switcher are inside the build switch" || no "overview: a line in the Mac Switcher is outside the build switch"
  B=$(fn "$S" 'static id DMMSWActivateWith(id self, SEL _cmd, long long dest, id (*orig)(id, SEL, long long)) {')
  before "$B" 'id r = orig(self, _cmd, 0);' 'if (up) DMMSWAsync(' && has 'BOOL up = gMSWExt15Gesture == 1 && eff >= 3;' && ok "overview: the trackpad's swipe up opens it, the iPad stays as it is" || no "overview: the trackpad's swipe goes to the iPad"
  B=$(fn "$O" 'BOOL MSBExt15MacSwitcherAsked(NSString *why) {')
  has 'if (!gOnTV || !gTVWindow || gTVWindow.hidden) return NO;' && ok "overview: only with the pointer on the display" || no "overview: it takes the iPad's gestures too"
  # -- it closes first
  for f in 'static void XTVAdd(NSString *bundle, double scale) {' 'static void XTVClose(NSString *bundle) {' 'static void XTVBack(NSString *bundle) {' 'static BOOL XTVBringBack(NSString *bundle) {   //' \
           'void MSBExt15TVWindowAction(NSString *what) {   //' 'static BOOL XTVFollowMode(NSString *how) {' 'static void XLeaveTV(double xFraction) {'; do
    B=$(fn "$E" "$f"); has 'XOverviewEnd(' && ok "overview: closes first in ${f%%(*}" || no "overview: still open in ${f%%(*}"
  done
  B=$(fn "$E" 'static BOOL XTVFollowMode(NSString *how) {'); before "$B" 'XOverviewEnd(' 'gFollowingMode = YES;' && ok "overview: closed before the desktop is built again" || no "overview: small windows are kept as their places"
  B=$(fn "$O" 'static void XOverviewParts(BOOL up, NSString *why) {'); has 'if (!up) XOvClose(nil, NO, why);' && ok "overview: a lock, an unplug and the switch close it at once" || no "overview: it outlives the desktop"
  B=$(fn "$O" 'static void XOvClose(MSBExt15Tile *pick, BOOL animated, NSString *why) {')
  has 'MSBDFocusUnlock(lock);' && has 't.box.transform = CGAffineTransformIdentity' && ok "overview: the keyboard and every window's own size are given back" || no "overview: something is not given back"
  return $n
}
run() {   # $1 E, $2 S, $3 O, $4 quiet: the number of failures
  local d="$W/r$RANDOM" f=0 r
  build "$1" "$2" "$d" "$4" || return 99
  if [ -n "$4" ]; then "$d/t" > /dev/null; r=$?; else "$d/t"; r=$?; fi
  f=$((f + r)); sites "$1" "$2" "$3" "$4"; f=$((f + $?))
  return $f
}
echo "== test-ext15r9: the real code"
run "$E0" "$S0" "$O0" ""; F=$?
[ "${E15R9_NO_MTF:-}" = 1 ] && { echo "RESULT: $F failed (no made-to-fail copies)"; exit $((F > 0)); }
echo "== made-to-fail copies (each must fail)"
M=0
mtf() {   # $1 name, $2 file (E, S, O), $3 perl substitution
  local e="$W/E.m" s="$W/S.m" o="$W/O.h" t f r; cp "$E0" "$e"; cp "$S0" "$s"; cp "$O0" "$o"
  case $2 in E) t=$e; f=$E0;; S) t=$s; f=$S0;; O) t=$o; f=$O0;; esac
  perl -0pi -e "$3" "$t"
  if cmp -s "$t" "$f"; then echo "FAIL  made-to-fail $1: the copy is unchanged"; M=$((M + 1)); return; fi
  run "$e" "$s" "$o" quiet; r=$?
  if [ $r -gt 0 ]; then echo "PASS  made-to-fail $1: caught ($r)"; else echo "FAIL  made-to-fail $1: not caught"; M=$((M + 1)); fi
}
mtf "1 a bar that is always there counts as brought out" E 's/    if \(!away\) return NO;\n//'
mtf "2 the bar goes while its menu is open" E 's/return now && \(held \|\| fromEdge <= keeps\);/return now && fromEdge <= keeps;/'
mtf "3 the percentage leaves its battery" E 's/if \(i && !withNext\[i\] && g > -1/if (i \&\& g > -1/'
mtf "4 an icon over another is pushed away" E 's/ && g > -1 && g < gap\)/ \&\& g < gap)/'
mtf "5 titles are not counted in the rows" S 's/total \+= tallest \* s \+ titleH;/total += tallest * s;/; s/y \+= tallest \+ titleH \+ gap;/y += tallest + 0;/'
mtf "6 the Dock stays out when the pointer leaves" E 's/    XChromePointerGone\(\);\n//'
mtf "7 the iPad's view opens with the pointer on the display" S 's/    if \(DM_EXT15 && !DMMSWIsOpen\(\) && MSBExt15MacSwitcherAsked\(why\)\) return;[^\n]*\n//'
mtf "8 a window opens into the overview" E 's/    XOverviewEnd\(@"a window opens", NO\);\n//'
mtf "9 the desktop is built again with small windows" E 's/    XOverviewEnd\(@"the desktop is built again", NO\);[^\n]*\n//'
mtf "10 the keyboard stays with SpringBoard" O 's/MSBDFocusUnlock\(lock\);//'
mtf "11 the panel takes the keys typed on the iPad" E 's/return panel && !spotlight && pointerThere && !locked;/return panel \&\& !spotlight \&\& !locked;/'
mtf "12 the panel keeps the keys when it closes" E 's/(gTVPanel = nil; gTVPanelScroll = nil;\n(?:    p\.userInteractionEnabled[^\n]*\n)?)    XPanelKeys\(\);\n/$1/'
mtf "13 the Lock Screen's keys go to the panel" E 's/ && !gTVLocked && XPanelKey\(ev\)/ \&\& XPanelKey(ev)/'
mtf "14 the strip goes to the display for a person at the iPad" E 's/    if \(!MSBExt15PointerOnTV\(\) \|\| gTVLocked\) \{ XCmdTabHome\([^\n]*\n//'
mtf "15 the strip stays on a display that is gone" E 's/ XCmdTabHome\(@"TV desktop off"\);//'
mtf "16 a half goes down" E 's/return ceil\(v - 0\.5 - 1e-6\);/return round(v);/'
mtf "17 the pointer goes to the iPad with a new size" E 's/        XEnterTV\(at\.x\); XCursorMoveTo\([^\n]*\n//'
mtf "18 a window comes back under the menu bar" E 's/    if \(!fs\) boxFrame\.origin\.y = MAX\(XTVBarHeight\(\) \* sc,[^\n]*\n//'
mtf "19 a window of its own scene keeps the old look" E 's/(MSBExt15TVApp \*a = \[MSBExt15TVApp new\];\n    a\.scene = scene; a\.external = YES;.{0,200}?)XBoxLook\(box, fs\);/$1box.layer.cornerRadius = 10;/s'
mtf "20 the lights stay as they were" E 's/    MSBExt15LightsRefresh\(\);[^\n]*\n//'
mtf "21 a new window opens at one size whatever is chosen" E 's/        open = MSBExt15OpeningFrame\([^\n]*\n//'
mtf "22 a window snaps while it is moved" E 's/CGRect snapped = end \? XTVSnapped\(gMoveBox, f, 15\) : f;/CGRect snapped = XTVSnapped(gMoveBox, f, 15);/'
mtf "23 the keyboard leaves the iPad for the next window" E 's/if \(next && gOnTV\) XFocusScene/if (next) XFocusScene/'
mtf "24 the window that goes stays the front one" E 's/(\.box == v) && !gTVApps\[k\]\.minimized && !gTVApps\[k\]\.leaving /$1 /'
mtf "25 the pointer keeps the question about a resolution away" E 's/if \(there && gResTry < 0 && gTVWindow/if (there \&\& gTVWindow/'
mtf "26 the display cuts its own halves" E 's/target = XTVSlot\(what\);/target = CGRectMake(a.origin.x, a.origin.y, a.size.width \/ 2, a.size.height);/'
mtf "27 the right half lies over the left one" E 's/    if \(asked\.origin\.x > area\.origin\.x \+ near[^\n]*\n//'
mtf "28 a window in the middle jumps to the edge" E 's/ && fabs\(CGRectGetMaxX\(asked\) - CGRectGetMaxX\(area\)\) <= near//'
mtf "29 a window key takes the iPad's windows over" E 's/(BOOL MSBExt15KeyPlace\(.{0,160}?)    if \(!key\) return NO;\n/$1/s'
mtf "30 the window under the Dock takes its right click" E 's/    if \(XDockRightClick\(gTVCursorPos\)\) return;\n//'
mtf "31 the Dock goes away under its menu" E 's/(\/ k \+ 24 : 1e6, )gDockMenuUp\);/$1NO);/'
mtf "32 a click at the display's edge under an icon misses it" E 's/        slot\.size\.height \+= 200;[^\n]*\n//'
echo "RESULT: $F failed in the real code, $M made-to-fail copies not caught"
[ $F -eq 0 ] && [ $M -eq 0 ]
