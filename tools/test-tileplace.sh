#!/bin/bash
# FEATURE: windows
# test-tileplace.sh -- Drag Windows to Screen Edges to Tile (FB05 part B): the place of a window let go there (statusbar/MSBDTilePlace.m) on the Mac (Mac
# Catalyst), see test-tileplace.m; then where it is asked for: every engine's drag, our own windows, Stage Manager, the external display, each after the
# Recent Windows Strip and only at the let go; that nothing is shown before; the Settings rows and the crash guard. Then broken copies, each of which must FAIL.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-tileplace.XXXXXX")
DOM="com.besiktasliseba.test-tileplace-$$"
trap 'for x in 0 b1 b2 b3; do defaults delete "$DOM-$x" >/dev/null 2>&1; rm -f "$HOME/Library/Preferences/${DOM:?}-$x.plist"; done; rm -rf "$W"' EXIT
fails=0
build() {   # tree, out, the name of its settings
    xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" "-DMSBD_TILE_DOMAIN=\"$DOM-$3\"" -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration \
        -framework UIKit -framework CoreGraphics -framework QuartzCore -o "$2" "$1/tools/test-tileplace.m"
}
if ! build .. "$W/t" 0 2>"$W/cc"; then cat "$W/cc"; echo "FAIL  it does not build"; exit 1; fi
"$W/t" 2>/dev/null || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
L=../statusbar/MSBDLegacyEngines.x; S=../statusbar/MSBDWindowState.x; C=../statusbar/MSBDWindowChrome.x; N=../statusbar/MSBDNativeWindowFinder.m; D=../statusbar/MSBDNativeWindowDisplay.h
G=../statusbar/MSBDStageDragResize.x; T=../statusbar/Ext15Desktop.m; I=../statusbar/MSBDInputRouter.x; P=../statusbar/macstatusbarprefs/Resources/Windows.plist
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
check "Zetsu, Aerial 5 (both of its drags), Aerial 3.0, MilkyWay4, our own windows: asked after the Recent Windows Strip, whose drop comes first" \
  "[ \$(grep -c 'DMRStripWindowDrag([a-z]*, g, [a-z.]*) || MSBDTileDrag(' $L) = 3 ] && grep -qF 'DMRStripWindowDrag(stage, g, s) || MSBDTileDrag(stage, g, s,' $S && grep -qF 'DMRStripWindowDrag(win, g, g.state) || MSBDTileDrag(win, g, g.state,' $C && grep -qF 'DMRStripWindowDrag(self, g, g.state) || MSBDTileDrag(self, g, g.state,' $N"
check "Zetsu's drag tells the finger's own point (its window has just moved) and the frame from before" "grep -qF 'MSBDTileDrag(w, g, g.state, p, cur);' $L && grep -qF 'MSBDTileDrag(w, g, g.state, p, f0);' $L"
check "off: one test per move; on its way a drag does nothing, and a nudge beside an edge is none" \
  "fn $S 'BOOL MSBDTileDrag(' > $W/drag && grep -qF 'if (!began && !MSBDTileOn()) return NO;' $W/drag && grep -qF 'if (!starts && !end) return NO;' $W/drag && awk '/<= kMSBDTileAwayBy\\) return NO;/{a=NR} /MSBDTileNameAt\\(/{b=NR} END{exit !(a && b > a)}' $W/drag && ! grep -q 'StateChanged) DMSMTile' $G && grep -qF 'if (end && !gPressCancelled && !gCarryAway && hypot(translation.x, translation.y) > kMSBDTileAwayBy && XTVTileLetGo())' $T \
   && fn $D '__attribute__((noinline)) static BOOL MSBDDisplayWinTileDrag(' | awk '/hypot\\(way.x, way.y\\) <= kMSBDTileAwayBy\\) return NO;/{a=NR} /MSBDTileNameAt\\(/{b=NR} END{exit !(a && b > a)}'"
check "Stage Manager: the same nudge, by the hand's own way from where the drag was first seen (not the window's, which the menu bar may push down)" \
  "fn $G '__attribute__((noinline)) static BOOL DMSMTileLetGo(' | awk '/first = \\[began\\[2\\] CGPointValue\\];/{f=NR} /hypot\\(point.x - first.x, point.y - first.y\\) <= kMSBDTileAwayBy\\) return NO;/{a=NR} /DMSMTileNameAt\\(/{b=NR} END{exit !(f && a > f && b > a)}' && ! grep -q 'DMSMTileLetGo(.*CGPoint way' $G"
check "the same drop told twice: the second end leaves the tile alone; a press cut short on the iPadOS 15 display lets nothing go" \
  "grep -qF 'if (starts && end) return state == UIGestureRecognizerStateEnded && win == gTileDoneWin && CACurrentMediaTime() - gTileDoneAt < 0.5;' $W/drag && awk '/DMTileGivesBack\\(win, from, p\\)\\)\\) return NO;/{a=NR} /gTileDoneWin = win; gTileDoneAt = CACurrentMediaTime\\(\\);/{b=NR} END{exit !(a && b == a + 1)}' $W/drag \
   && fn $T 'static void XDragMove(' | grep -qF '!end ? UITouchPhaseMoved : gPressCancelled ? UITouchPhaseCancelled : UITouchPhaseEnded)'"
check "Stage Manager: where the window stood is read from its own card, so also on the display that is not in use (1.9.5.2: nothing happened there at the first drag)" \
  "fn $G 'static void DMSMTileBegan(' > $W/began && grep -qF 'CGRect c = on ? [card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : CGRectNull;' $W/began && grep -qF 'c.origin.y - kSMBarH, c.size.width, c.size.height + kSMBarH' $W/began && ! grep -q 'DMSMOpenWindowFrames()\[' $W/began"
check "a finger or a pointer: asked when the drag begins, at its end no button is down" "grep -qF '[NSValue valueWithCGPoint:p], @(g.buttonMask == 0)];' $S && grep -qF '.finger = [began[2] boolValue]' $S && grep -qF 'from ? @[from, @(g.buttonMask == 0), [NSValue valueWithCGPoint:DMSMTilePoint(card, g)]] : nil' $G && grep -qF 'DMSMTileNameAt(card, point, [began[1] boolValue]);' $G"
check "nothing is shown before the let go: no view, no window, no timer, no clock" "! grep -q 'UIView alloc\|UIWindow\|addSubview\|insertSubview\|dispatch_after\|CACurrentMediaTime\|NSTimer' ../statusbar/MSBDTilePlace.m && ! cat ../statusbar/*.[hmx] | grep -q 'MSBDTilePlaceView\|MSBDTileDragged\|MSBDTileShownFor'"
check "the places are the Window menu's (engines, our windows, Stage Manager, the display); a window that cannot take one gets an ordinary drop" \
  "fn $S 'static BOOL DMTileTake(' > $W/take && grep -qF 'DMLayoutFrame(name)' $W/take && grep -qF 'DMAppNeedsFullScreen(DMStageBundle(win))' $W/take && [ \$(grep -c 'return NO;' $W/take) = 2 ] && grep -qF 'if (!((name && DMTileTake(win, name, from)) || DMTileGivesBack(win, from, p))) return NO;' $S \
   && grep -qF 'CGRect DMLayoutFrameWindow(NSString *name) { return DMWindowSlotInArea(name, DMUsableArea(), [UIScreen mainScreen].bounds.size); }' ../statusbar/MSBDWindowCore.x \
   && grep -qF 'to = MSBDStage_DMSMLayoutFrameIn(name, u, scr);' $G && grep -qF 'CGRect to = name ? XTVSlot(name) : CGRectNull;' $T && grep -qF 'to = DWClamp(DMLayoutFrameInArea(name, a, desk), w.minSize);' $D"
check "... in Stage Manager too: an app it shows at one size only, by SpringBoard's own answer, asked before anything is noted" \
  "fn $G '__attribute__((noinline)) static BOOL DMSMTileLetGo(' | awk '/if \\(name && DMSMAppHasOneSize\\(DMSMKeyBundle\\(key\\)\\)\\) name = nil;/{a=NR} /DMTileNoteSM\\(/{b=NR} END{exit !(a && b > a)}' && fn ../statusbar/MSBDStageModel.x 'MSBD_STAGE_MODULE_SHARED BOOL DMSMAppHasOneSize(' | grep -q 'isMedusaCapable.* && !((BOOL'"
check "Stage Manager: before its snap, and the place is asked for as the Window menu's layouts ask" \
  "awk '/if \\(DMSMTileLetGo\\(card, w, g, droppedOnScreen, c\\)\\) return;/{a=NR} /BOOL snapped = DMSMSnapMoveTarget\\(w, card, t, &at\\);/{b=NR} END{exit !(a && b && a < b)}' $G && fn $G '__attribute__((noinline)) static BOOL DMSMTileLetGo(' | grep -qF 'DMSMSetWindowGeometry(key, CGPointMake(CGRectGetMidX(c) / scr.width'"
check "the records are from before the drag: Return to Previous Size, the title bar's Back" "fn $I 'static void DMTileNote(' | grep -qF 'DMWinPrevNoteView(v, ours ? DMWinTiledNative(before) : DMWinTiledEngine(before), before);' && fn $I 'static void DMTileNoteSM(' | grep -qF 'gSMWinPrev[key] = [NSValue valueWithCGRect:before];'"
check "out of a tile: our own window stays within reach, as one moved by hand; behind the Dock by the Dock of the display it stands on" \
  "fn $S 'static BOOL DMTileGivesBack(' | grep -qF 'MSBDNativeClamp(CGRectMake(round(x), round(now.origin.y), was.size.width, was.size.height), w.minSize), kept = DMDockSideKept(f, MSBDSnapMove);' && fn $G '__attribute__((noinline)) static BOOL DMSMTileLetGo(' | grep -qF 'behind = DMSMPastEdgeAllowedOn(scr) && ' && fn $G 'static BOOL DMSMPastEdgeAllowedOn(' | grep -qF 'return !ipad || DMDockSideNow(scr) == MSBDDockBottom;'"
check "the strip's side stays the strip's" "fn $S 'BOOL MSBDTileDrag(' | grep -qF '.noLeft = strip == 1, .noRight = strip == 2'"
check "the display on iPadOS 15: the side that leads to the iPad is none, a window that goes over there takes no place, and one record of the size from before serves the drag, the Window menu and the window keys" \
  "fn $T '__attribute__((noinline)) static BOOL XTVTileLetGo(' > $W/td && grep -qF '.noLeft = gCarrySide == MSBDCrossRight, .noRight = gCarrySide == MSBDCrossLeft' $W/td && grep -qF '!MSBDTileOn()) return NO;' $W/td \
   && ! grep -q 'tileFrom\|tileAt' $T && [ \$(fn $T 'BOOL MSBExt15KeyPlace(' | grep -c 'untiledBox') = 5 ]"
check "Settings > Windows & Multitasking > Window Behavior: both rows right after Snap Windows to Edges, off and on when never set, their sentences in the footer, gone without an engine" \
  "python3 -I -c \"
import plistlib, sys
it = plistlib.load(open('$P', 'rb'))['items']; i = [n for n, x in enumerate(it) if x.get('key') == 'tileByEdgeDrag'][0]; a, b = it[i], it[i + 1]
g = [x for x in it[:i] if x.get('cell') == 'PSGroupCell'][-1]['footerText']
sys.exit(0 if it[i - 1].get('key') == 'snapWindowsToEdges' and a['id'] == 'TILE_EDGES' and a['default'] is False and a['label'] == 'Drag Windows to Screen Edges to Tile' and b['key'] == 'tileByMenuBarDrag' and b['id'] == 'TILE_MENU_BAR'
  and b['default'] is True and b['label'] == 'Drag Windows to Menu Bar to Fill Screen' and all(x['PostNotification'] == 'com.besiktasliseba.macstatusbar/prefsChanged' and (x['label'] + ': ') in g for x in (a, b)) else 1)\" \
   && grep -qF '[ident isEqualToString:kMSBDTileMenuBarRowID]) && !s.engineWorks) return YES;' ../common/OwnPageRows.h && ! grep -q 'place it will take' $P ../statusbar/macstatusbarprefs/MSBRootListController.m"
check "the crash guard: a crash in it switches it off" "grep -q '^target tileByEdgeDrag pref com.besiktasliseba.macstatusbar tileByEdgeDrag 0 0 Drag Windows to Screen Edges to Tile|' crashmap-rules.txt && grep -q '^file MacStatusBarCore .*MSBDTilePlace.*TileZoneRule.*tileByEdgeDrag' crashmap-rules.txt"
broken() {   # number, what, perl expression on MSBDTilePlace.m, the check that must fail
    local d="$W/b$1"; mkdir -p "$d/common" "$d/tools" "$d/statusbar"; cp ../common/*.h "$d/common/"; cp ../statusbar/MSBDTilePlace.h "$d/statusbar/"; cp test-tileplace.m "$d/tools/"
    perl -0pe "$3" ../statusbar/MSBDTilePlace.m > "$d/statusbar/MSBDTilePlace.m"
    if cmp -s ../statusbar/MSBDTilePlace.m "$d/statusbar/MSBDTilePlace.m"; then echo "FAIL  made-to-fail: $2: the line it changes is gone"; return 1; fi
    if ! build "$d" "$d/t" "b$1" 2>"$d/cc"; then tail -3 "$d/cc"; echo "FAIL  made-to-fail: $2: does not build"; return 1; fi
    if "$d/t" > "$d/out" 2>/dev/null; then echo "FAIL  made-to-fail: $2: NOT caught"; return 1; fi
    if grep -q "^FAIL  .*$4" "$d/out"; then echo "PASS  made-to-fail: $2"; else echo "FAIL  made-to-fail: $2: caught, but not by \"$4\""; grep '^FAIL' "$d/out" | head -3; return 1; fi
}
broken 1 "on without being switched on" 's/TBool\(CFSTR\(kMSBDTileEdgeKey\), NO\)/TBool(CFSTR(kMSBDTileEdgeKey), YES)/' "never switched on" & j1=$!
broken 2 "the menu bar fills with its switch off" 's/desk\.menuBar = gBar == 1;/desk.menuBar = YES;/' "own switch off" & j2=$!
broken 3 "a place although it is off" 's/if \(!MSBDTileOn\(\)\) return nil;/TRead();/' "never switched on" & j3=$!
for j in $j1 $j2 $j3; do wait $j || fails=1; done
[ $fails = 0 ] && echo "test-tileplace: ALL PASS" || echo "test-tileplace: SOME FAILED"
exit $fails
