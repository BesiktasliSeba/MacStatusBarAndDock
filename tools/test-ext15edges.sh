#!/bin/bash
# test-ext15edges.sh: a window of the iPadOS 15 desktop on an external display is resized by every edge and corner, as a Mac's window
# (common/TVWindowEdges.h: which sides a press takes, the frame a drag gives, where the window ends). The header's own functions run on the Mac
# (test-ext15edges.c), then the places in statusbar/Ext15Desktop.m that must use them are looked at, then made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
H=../common/TVWindowEdges.h; E=../statusbar/Ext15Desktop.m
one() { clang -Wall -Wextra -Wno-unused-function -Wno-unused-parameter -Werror -I"$1" -framework CoreGraphics -o "$1/t" test-ext15edges.c 2> "$1/cc.txt" || { cat "$1/cc.txt"; return 99; }; "$1/t"; }
mkdir "$W/real"; cp "$H" "$W/real/"; one "$W/real"; rc=$?
fn() { awk -v h="$2" '!on && index($0, h) == 1 { on = 1 } on { print; if ($0 == "}") exit }' "$1"; }
before() { [ "$(printf '%s\n' "$1" | grep -nF -- "$2" | head -1 | cut -d: -f1)" -lt "$(printf '%s\n' "$1" | grep -nF -- "$3" | head -1 | cut -d: -f1)" ] 2>/dev/null; }
sites() {   # $1 = Ext15Desktop.m
  local E=$1 B bad=0
  site() { if [ "$2" = 0 ]; then [ -n "$LOUD" ] && echo "PASS  $1"; else [ -n "$LOUD" ] && echo "FAIL  $1"; bad=1; fi; }
  has() { grep -qF -- "$1" <<< "$B"; }
  B=$(fn "$E" 'static MSBExt15TVApp *XEdgeAt(CGPoint p, unsigned *sides) {')
  has 'app.external || app.fullScreen || app.leaving || app.minimized ? 0 : MSBDTVEdgeSides(box.frame, p, XTVScale());'; site "no edge of a full-screen window, of an app's own scene, of a window that goes" $?
  B=$(fn "$E" 'static BOOL XBoxDragBegin(void) {')
  has 'gResizeApp = edge; gResizeSides = sides; gResizeFrom = edge.box.frame; XBoxToFront(edge.box); XFocusScene('; site "a press on an edge brings the window to the front and makes it the active one" $?
  B=$(fn "$E" 'static BOOL XEdgeClick(CGPoint p) {')
  has 'if (!app || CGRectContainsPoint(app.box.frame, p)) return NO;' && has 'XBoxToFront(app.box); XFocusScene(' && B=$(fn "$E" 'static void XCursorClick(void) {') && has 'if (XEdgeClick(gTVCursorPos) || XCursorClickApp(gTVCursorPos, 1)) return;'; site "a click on an edge without a drag is that window's, not of what lies behind it" $?
  B=$(fn "$E" 'static BOOL XBoxDragMove(CGPoint translation, BOOL end) {')
  before "$B" 'CGRect f = MSBDTVEdgeDragged(gResizeFrom, sides,' 'if (!end) return YES;' && before "$B" 'if (!end) return YES;' 'XTVSetBoxFrame(app, f);' && before "$B" 'gResizeApp = nil;' 'XTVSetBoxFrame(app, f);'; site "the picture follows while it is dragged; the app gets one new size, at the end" $?
  before "$B" 'f = XTVSnapped(box, f, sides);' 'XTVSetBoxFrame(app, f);' && before "$B" 'XTVSetBoxFrame(app, f);' 'CGPoint at = MSBDTVEdgeLands(f, box.frame.size, sides, XTVDesktopArea(), k);' && before "$B" 'if (translation.x != 0 || translation.y != 0)' 'f = XTVSnapped(box, f, sides);'; site "the dragged sides snap, the others stand still, a drag cut short changes nothing" $?
  before "$B" 'XBoxHoldPicture(app);' 'XTVSetBoxFrame(app, f);'; site "the picture is held until the app has drawn its new size" $?
  B=$(fn "$E" 'static BOOL XCursorOverEdge(CGPoint p) {')
  before "$B" 'if (gMoveBox || gDragBundle || gFileDrag || gSysDrag || gPanelScrolling || gLayerDrag || gOverviewUp || MSBExt15MenuOpen()) return NO;' 'app = XEdgeAt(p, &sides);'; site "the resize pointer: not under a menu, in the overview or in another drag" $?
  B=$(fn "$E" 'static void XCursorFrameWork(CGPoint p) {'); has 'if (!XCursorOverEdge(p)) { if (gCursorShape == 2) XCursorSetShape(0, 0); XTextHoverQuery(p, NO); }'; site "the resize pointer goes when the edge does" $?
  B=$(fn "$E" 'static void XTextHoverQuery(CGPoint p, BOOL trailing) {'); has 'gCursorShape == 2 ||'; site "the text's pointer does not replace it" $?
  return $bad
}
LOUD=1 sites "$E" || rc=1
echo "-- made-to-fail copies (each must fail)"
k=0
mtf() {
  local d="$W/m$((++k))"; mkdir -p "$d"; perl -0777 -pe "$2" "$H" > "$d/TVWindowEdges.h"
  cmp -s "$d/TVWindowEdges.h" "$H" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  one "$d" > "$d/out" 2>&1; local r=$?
  if [ $r = 99 ]; then echo "FAIL  made-to-fail copy \"$1\": did not build"; cat "$d/out"; rc=1; elif [ $r = 0 ]; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
mts() {
  local d="$W/m$((++k))"; mkdir -p "$d"; perl -0777 -pe "$2" "$E" > "$d/f"
  cmp -s "$d/f" "$E" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  LOUD= sites "$d/f" && { echo "FAIL  not caught: $1"; rc=1; } || echo "PASS  caught: $1"
}
mtf "the bands do not grow with the scale" 's/out = -kMSBDTVEdgeOut \* k, in = kMSBDTVEdgeIn \* k/out = -kMSBDTVEdgeOut, in = kMSBDTVEdgeIn/'
mtf "the round corner takes no press" 's/if \(dh <= into && dv <= into\)/if (dh <= into && dv <= into && 0)/'
mtf "an edge near its end is only the edge" 's/\(dv <= corner \? v : 0\)/0/'
mtf "the far side is taken" 's/unsigned h = l <= r \? 1 : 2/unsigned h = l <= r ? 2 : 1/'
mtf "the smallest window pushes the other corner" 's/l = fmin\(l \+ d\.x, r - min\.width\)/l = l + d.x/'
mtf "the title strip goes under the menu bar" 's/fmax\(top, t \+ d\.y\)/(t + d.y)/'
mtf "the right edge jumps when the left one is let go" 's/at\.x = CGRectGetMaxX\(f\) - size\.width;/(void)size;/'
mtf "a gap at the desktop's left edge" 's/sides & 1 \? CGRectGetMinX\(f\) > CGRectGetMinX\(area\) \+ near/sides & 1 ? 1/'
mts "a full-screen window has edges" 's/app\.external \|\| app\.fullScreen \|\| app\.leaving \|\| app\.minimized \? 0/app.external ? 0/'
mts "a click on an edge goes to what lies behind" 's/XEdgeClick\(gTVCursorPos\) \|\| //'
mts "the app is laid out at every step" 's/        if \(!end\) return YES;\n        gResizeApp = nil;/        gResizeApp = nil;/'
mts "a drag that was cut short snaps" 's/if \(translation\.x != 0 \|\| translation\.y != 0\) \{   \/\/ \(a drag/if (1) {   \/\/ (a drag/'
mts "the arrow does not come back" 's/if \(gCursorShape == 2\) XCursorSetShape\(0, 0\); XTextHoverQuery\(p, NO\);/XTextHoverQuery(p, NO);/'
mts "a resize pointer under an open menu" 's/ \|\| gOverviewUp \|\| MSBExt15MenuOpen\(\)\) return NO;\n        app = XEdgeAt/) return NO;\n        app = XEdgeAt/'
[ $rc = 0 ] && echo "test-ext15edges.sh: all pass" || echo "test-ext15edges.sh: FAILED"
exit $rc
