#!/bin/bash
# test-ext15r7.sh: The iPadOS 15 desktop on an external display (statusbar/Ext15Desktop.m): drags after a banner, the way down.
#   B  from 18:52 every title-strip drag and corner drag did nothing (only "pointer drag began / ended"): XDragBegin's two loops stopped at
#      the banner holder, which stays in front of every window after the first banner on the TV; clicks look through it (XChromeCovers)
#   bounce  one hard event past the TV's bottom edge was still "hard" 0.3 s later without any push after it, and the pointer left
#   deaf    clicks and scrolling that stop until a lock and unlock: the shield sees it itself and is made anew
#   press   the button goes down in the app at once, and 3 points of motion make a drag
#   right   a right click opens the menu of the app under the cursor; a menu's catch-all is known by its class
# The pure rules are cut out of statusbar/Ext15Desktop.m (E15R7_E: another copy) and run on the Mac (test-ext15r7.m); then the site checks;
# then made-to-fail copies, each must fail (E15R7_NO_MTF=1: none).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
E0=${E15R7_E:-../statusbar/Ext15Desktop.m}
fn() {   # $1 file, $2 first line: one function (or one line), by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
PURE=(
  'static BOOL XPressSeesThrough(BOOL isWindowBox, BOOL chromeCovers) {'
  'static double gEdgePush = 40, gEdgeWindow = 0.3;'
  'typedef struct { double level, last, hardSince; } XEdgePush;'
  'static XEdgePush XEdgePushStep(XEdgePush s, int kind, double past, double now, double fade, double gap, double mark) {'
  'static BOOL XEdgePushExits(XEdgePush s, double now, double hold) {'
  'static XEdgePush gTVPush; static double gEdgeGap = 0.1;'
  'static double gEdgeDwell = 0.3;'
  'static BOOL XShieldDeaf(int movedLooks, double quietFor) {'
  'static BOOL XIsRightClick(long buttons, BOOL control) {'
  'enum { XPressNone = 0, XPressBegin = 1, XPressMove = 2, XPressEnd = 4, XPressClick = 8 };'
  'typedef struct { BOOL down, begun, drags; } XPress;'
  'static int XPressStep(XPress *s, int phase, BOOL atOnce, double far) {'
  'static BOOL XWindowAsleep(BOOL saysForeground, BOOL foreground, BOOL locked) {'
)
build() {   # $1 Ext15Desktop.m, $2 dir, $3 quiet
  local f
  mkdir -p "$2"; : > "$2/one-r7.inc"
  for f in "${PURE[@]}"; do
    fn "$1" "$f" > "$2/one.tmp"
    [ -s "$2/one.tmp" ] || { echo "FAIL  not found in $1: $f"; return 99; }
    cat "$2/one.tmp" >> "$2/one-r7.inc"
  done
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$2" -I../statusbar \
    -framework Foundation -framework CoreGraphics -o "$2/t" test-ext15r7.m 2> "$2/cc.txt" \
    || { [ -n "$3" ] || cat "$2/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$2/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$2/cc.txt"; return 1; }
  return 0
}
betaonly() {   # $1 file, $2 text: is the first line holding it inside "#if MSBD_EXT15" (not its #else)?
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
sites() {   # $1 Ext15Desktop.m, $2 not used here, $3 quiet: the number of site checks that fail
  local E=$1 X=$2 q=$3 n=0 B f
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  has() { grep -qF -- "$1" <<< "$B"; }
  local SEE='if (XPressSeesThrough(app != nil, app ? NO : XChromeCovers(box, gTVCursorPos))) continue;' SEEP='if (XPressSeesThrough(app != nil, app ? NO : XChromeCovers(box, p))) continue;'
  # -- B: the press looks at the views as a click does
  B=$(fn "$E" 'static BOOL XBoxDragBegin(void) {')
  local A; A=$(fn "$E" 'static MSBExt15TVApp *XEdgeAt(CGPoint p, unsigned *sides) {')
  grep -qF -- "$SEE" <<< "$B" && grep -qF -- "$SEEP" <<< "$A" && before "$B" 'XEdgeAt(gTVCursorPos, &sides);' "pressed on a window's title strip" \
    && ok "B: both looks of a press (the edges, then the strip) ask XPressSeesThrough with XChromeCovers" || no "B: a look of the press keeps the frame-only rule"
  before "$A" "$SEEP" 'if (!app) return nil;' && before "$A" 'if (!app) return nil;' 'MSBDTVEdgeSides(box.frame, p, XTVScale());' && before "$A" 'if (s) { *sides = s; return app; }' 'if (CGRectContainsPoint(box.frame, p)) return nil;' \
    && ok "B: the look for an edge passes an empty holder before it can stop at it" || no "B: the look for an edge stops at any view of ours"
  local l1 l2 l3
  l1=$(grep -nF -m1 -- "pressed on a window's title strip" <<< "$B" | cut -d: -f1); l2=$(grep -nF -- "$SEE" <<< "$B" | tail -1 | cut -d: -f1)
  l3=$(grep -nF -m1 -- 'if (!app) break;   // (our chrome in front, where it shows something)' <<< "$B" | cut -d: -f1)
  [ -n "$l1" ] && [ -n "$l2" ] && [ -n "$l3" ] && [ "$l1" -lt "$l2" ] && [ "$l2" -lt "$l3" ] \
    && ok "B: the strip loop looks through an empty holder before it can stop at it" || no "B: the strip loop stops at any view of ours"
  B=$(fn "$E" 'static void XDragBegin(BOOL scroll) {')
  has 'gMoveBox = nil; gResizeApp = nil; gPanelScrolling = NO; gSysDrag = NO;' && ok "B: every press starts from no move, no resize, no panel scroll, no system drag" || no "B: a press keeps an older drag's state"
  B=$(fn "$E" 'static BOOL XChromeCovers(UIView *box, CGPoint tvPoint) {')
  has 'if ([box isKindOfClass:NSClassFromString(@"MSBExt15PassThroughView")]) return [box hitTest:[gTVRoot convertPoint:tvPoint toView:box] withEvent:nil] != nil;' \
    && ok "B: XChromeCovers looks through a pass-through holder (banners, Control Center) where it shows nothing" || no "B: XChromeCovers takes the holder by its frame"
  B=$(fn "$E" 'static BOOL XCursorClickApp(CGPoint tvPoint, int kind) {')
  has 'if (!app) { if (XChromeCovers(box, tvPoint)) return NO; continue; }' && ok "B: a click uses the same rule (it kept working on the device)" || no "B: the click's rule changed"
  B=""; for f in 'static void XScrollEnd(NSString *why) {' 'static void XScrollFeed(CGPoint d) {' 'static void XScrollReal(CGPoint d) {' '+ (void)fire:(NSTimer *)t {' '+ (void)tick:(CADisplayLink *)l {'; do B="$B$(fn "$E" "$f")"$'\n'; done
  [ "$(grep -c . <<< "$B")" -gt 40 ] && ! grep -qE 'gMoveBox|gResizeApp|gDragBundle|gSysDrag|gFileDrag|gPanelScrolling|addSubview|bringSubviewToFront|insertSubview' <<< "$B" \
    && ok "B: the wheel gesture's path (feed, end by 'no more events', a new stroke, the glide) sets no drag state and adds no view to the TV" || no "B: the wheel gesture's path touches the drag state"
  [ "$(betaonly "$E" 'static BOOL XPressSeesThrough(BOOL isWindowBox, BOOL chromeCovers) {')" = yes ] && ok "B: inside the build switch" || no "B: not inside the build switch"
  # -- the bounce
  B=$(fn "$E" 'static XEdgePush XEdgePushStep(XEdgePush s, int kind, double past, double now, double fade, double gap, double mark) {')
  has 'if (kind != 1) { if (s.last > 0 && (now - s.last > gap || now < s.last)) { XEdgePush none = {0, 0, 0}; return none; } return s; }' \
    && ok "bounce: an event that is neither ends a push that has stopped" || no "bounce: an event that is neither keeps a stopped push hard"
  B=$(fn "$E" '- (void)hoverWork:(UIHoverGestureRecognizer *)g {')
  has 'gTVPush = XEdgePushStep(gTVPush, (grace || held) ? 2 : pushing ? 1 : (dy < 0 || p.y < H - 1 - 2 * k) ? 2 : 0, p.y - (H - 1), nowT, gEdgeWindow, gEdgeGap, gEdgePush * k);' \
    && has 'if (XEdgePushExits(gTVPush, nowT, gEdgeDwell)) {' && ok "bounce: the hover runs every event through the rule (0 = neither) before it asks for the exit" || no "bounce: the hover does not use the rule"
  [ "$(betaonly "$E" 'static XEdgePush XEdgePushStep(')" = yes ] && ok "bounce: inside the build switch" || no "bounce: not inside the build switch"
  # -- the shield gone deaf
  B=$(fn "$E" 'static void XShieldCheck(void) {')
  has 'gShieldMovedLooks = moved && quiet > 0.3 ? gShieldMovedLooks + 1 : 0;' && has 'if (!XShieldDeaf(gShieldMovedLooks, quiet)) return;' && ok "deaf: only looks in a row with the pointer moving and nothing heard count" || no "deaf: the looks are not counted as the rule says"
  before "$B" '    XPressDrop();' '((void (*)(id, SEL))objc_msgSend)(app, cancel);' && before "$B" 'gShield.hidden = YES; gShield = nil;' '    XShieldUp();' && before "$B" 'if (++gShieldHeals > 2)' 'gShield.hidden = YES; gShield = nil;' \
    && ok "deaf: what was dragged is let go, SpringBoard's touches end, the shield is made anew; the third time the pointer goes to the iPad" || no "deaf: the way back is not whole"
  grep -qF 'if (gOnTV) { XShieldCheck(); return; }' "$E" && ok "deaf: the 10 Hz edge watch looks" || no "deaf: nobody looks"
  B=$(fn "$E" 'static BOOL XCursorClickApp(CGPoint tvPoint, int kind) {')
  before "$B" 'XTVWakeWindow(app, bundle);' 'XAppTap(bundle, sp, kind);' && ok "deaf: a pressed window whose app was put in the background is woken before the press is sent" || no "deaf: a press goes to an app that sleeps"
  # -- the shield lies over every notice of ours (their levels are read from the sources)
  local top lvl
  top=$(grep -ho 'UIWindowLevelAlert + [0-9]*' ../statusbar/*.m ../statusbar/*.x | grep -v '+ 100$' | sed 's/.*+ //' | sort -n | tail -1)
  lvl=$(fn "$E" 'static void XShieldUp(void) {' | sed -n 's/.*w\.windowLevel = UIWindowLevelAlert + \([0-9]*\);.*/\1/p')
  [ -n "$top" ] && [ "$top" -ge 9 ] && [ -n "$lvl" ] && [ "$lvl" -gt "$top" ] && ok "over: the shield (Alert + $lvl) lies over the highest notice of ours (Alert + $top)" || no "over: a notice of ours (Alert + ${top:-none found}) can lie over the shield (Alert + ${lvl:-lower}) and take the clicks"
  # -- the right click
  B=$(fn "$E" '- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {')
  before "$B" 'if (XEventIsRightClick(event)) { gShieldHeardAt = CACurrentMediaTime(); if (!gPress.down) XCursorRightClick(); return; }' '[self press:t phase:0];' \
    && ok "right: the press with the right button is sent on, and is no click and no drag" || no "right: the right button is not told apart"
  # -- the press
  has 'if (!gOnTV || !t) return;' && has 'UITouch *t = XPointerTouch(touches);' && fn "$E" '- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {' | grep -qF 'return !ptr;' && [ "$(grep -cE 'phase:[123]\]; }( })?$' "$E")" = 3 ] \
    && ok "press: a pointer's touch is a press from its first moment to its last, the tap is a finger's only" || no "press: the pointer's touches do not all reach the press"
  B=$(fn "$E" '- (void)press:(UITouch *)t phase:(int)phase {')
  has 'gTVCursorPos = gPressCursor; XDragBegin(NO); gTVCursorPos = at;' && ok "press: a drag begins where the button went down" || no "press: a drag begins where it was noticed"
  has 'if (what & XPressEnd) { gPressCancelled = phase == 3; XDragMove(over ? CGPointZero : moved, YES); gPressCancelled = NO; }' && fn "$E" 'static void XDragMove(CGPoint translation, BOOL end) {' | grep -qF 'gPressCancelled ? MSBDABTVCancel : MSBDABTVUp' \
    && ok "press: a press that is cancelled is no click in the app" || no "press: a cancelled press clicks"
  B=$(fn "$E" 'static BOOL XPressAtOnce(void) {')
  has 'if (gTVPanel || MSBExt15MenuOpen() || (gCCHolder.superview && gCCHolder.subviews.count) || XInSystemHolder(gTVCursorPos) || XLayerTakes(XLayerMove, gTVCursorPos, nil)) return NO;' \
    && ok "press: with something of ours open the app gets nothing before the click is known" || no "press: the app gets a press meant for something of ours"
  before "$B" 'if (XEdgeAt(gTVCursorPos, &sides)) return NO;' 'XAppAt(gTVCursorPos, &sp);' && ok "press: on a window's edge the app gets nothing before it is known whether the window is resized" || no "press: a window's edge is the app's at once"
  B=$(fn "$E" 'static void XLeaveTV(double xFraction) {')
  before "$B" '    XPressDrop();' 'gShield.hidden = YES; gShield = nil;' && fn "$E" 'static void XShieldUp(void) {' | grep -qF 'gPress = (XPress){NO, NO, NO};' && ok "press: none stays down when the pointer leaves the display or the shield is made anew" || no "press: a press can stay down in the app"
  B=$(fn "$E" 'static void XCursorRightClick(void) {')
  before "$B" 'if (MSBExt15MenuOpen()) { XCursorClick(); return; }' 'if (XLayerTakes(XLayerRightClick, gTVCursorPos, nil)) return;' && before "$B" 'XLayerTakes(XLayerRightClick' 'XCursorClickApp(gTVCursorPos, MSBDABTVRightClick);' \
    && has 'if (gTVPanel || XInSystemHolder(gTVCursorPos)) return;' && ok "right: an open menu first, then the parts over the desktop, then the app" || no "right: the order is another one"
  # -- a menu's catch-all: its class, by name (its actions sent instead of a tap closed the menu for a click on another title)
  B=$(fn "$E" 'static BOOL XClickIsRealTap(UIView *control) {')
  local MW=${E15R7_MW:-../statusbar/MSBDMenuWindow.x} cls
  cls=$(fn "$MW" 'MSBD_MENU_BAR_SHARED UIControl *DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) {' | sed -n 's/.*UIControl \*o = \[\[\([A-Za-z]*\) alloc\] initWithFrame:host\.bounds\];.*/\1/p')
  [ -n "$cls" ] && has "[c isEqualToString:@\"$cls\"]" && ok "catch-all: the class DMMakeOverlayFor makes ($cls) gets a real tap" || no "catch-all: XClickIsRealTap does not know the class DMMakeOverlayFor makes (${cls:-not found})"
  return $n
}
run() {   # $1 Ext15Desktop.m, $2 not used here, $3 quiet: failures
  local d="$W/r$RANDOM" f=0 out
  build "$1" "$d" "$3"; local b=$?
  if [ $b -ne 0 ]; then f=$((f + 1)); else
    out=$("$d/t"); [ -n "$3" ] || printf '%s\n' "$out"
    f=$((f + $(grep -c '^FAIL' <<< "$out")))
  fi
  sites "$1" "$2" "$3"; f=$((f + $?))
  return $f
}
echo "== test-ext15r7: the real code"
run "$E0" ""; F=$?
[ "${E15R7_NO_MTF:-}" = 1 ] && { echo "RESULT: $F failed (no made-to-fail copies)"; exit $((F > 0)); }
echo "== made-to-fail copies (each must fail)"
M=0
mtf() {   # $1 name, $2 file kind (E), $3 perl substitution
  local e="$W/E.m" x=""; cp "$E0" "$e"
  perl -0pi -e "$3" "$e"
  if cmp -s "$e" "$E0"; then echo "FAIL  made-to-fail $1: the copy is unchanged"; M=$((M + 1)); return; fi
  run "$e" "$x" quiet; local r=$?
  if [ $r -gt 0 ]; then echo "PASS  made-to-fail $1: caught ($r)"; else echo "FAIL  made-to-fail $1: not caught"; M=$((M + 1)); fi
}
mtf "1 the strip loop stops at the empty banner holder again (beta1-6)" E 's/\n\s*if \(XPressSeesThrough\(app != nil, app \? NO : XChromeCovers\(box, gTVCursorPos\)\)\) continue;   \/\/ \(58o\)(\n\s*if \(!app\) break;)/$1/'
mtf "2 the look for an edge stops at the empty banner holder again (beta1-6)" E 's/\n\s*if \(XPressSeesThrough\(app != nil, app \? NO : XChromeCovers\(box, p\)\)\) continue;   \/\/ \(58o\)//'
mtf "3 nothing of ours is looked through (the old rule)" E 's/(static BOOL XPressSeesThrough\([^\n]*\n)\s*return [^\n]*/$1    return NO;/'
mtf "4 all of ours is looked through (a drag through the Dock)" E 's/(static BOOL XPressSeesThrough\([^\n]*\n)\s*return [^\n]*/$1    return !isWindowBox;/'
mtf "5 the wheel gesture's end leaves a drag state" E 's/(static void XScrollEnd\(NSString \*why\) \{\n)/$1    gMoveBox = nil;\n/'
mtf "6 an event that is neither keeps a stopped push hard (beta1-6)" E 's/if \(kind != 1\) \{ if \(s\.last > 0 && \(now - s\.last > gap \|\| now < s\.last\)\) \{ XEdgePush none = \{0, 0, 0\}; return none; \} return s; \}/if (kind != 1) return s;/'
mtf "7 any event that is neither ends a push (sideways inside a push)" E 's/if \(kind != 1\) \{ if \(s\.last > 0 && \(now - s\.last > gap \|\| now < s\.last\)\) \{ XEdgePush none = \{0, 0, 0\}; return none; \} return s; \}/if (kind != 1) { XEdgePush none = {0, 0, 0}; return none; }/'
mtf "8 deaf after one look (a pause in the motion would remake the shield)" E 's/return movedLooks >= 3 && quietFor > 0\.3;/return movedLooks >= 1;/'
mtf "9 never deaf (4 Dec: clicks and scrolling gone until a lock and unlock)" E 's/return movedLooks >= 3 && quietFor > 0\.3;/return NO;/'
mtf "10 a deaf shield keeps SpringBoard's held touches" E 's/\n[^\n]*\(app, cancel\);[^\n]*//'
mtf "11 nobody looks whether the shield is deaf" E 's/if \(gOnTV\) \{ XShieldCheck\(\); return; \}/if (gOnTV) return;/'
mtf "12 the right button is a click like the left" E 's/return \(buttons & 2\) != 0 \|\| \(\(buttons & 1\) != 0 && control\);/return NO;/'
mtf "13 Control and a click is a plain click" E 's/return \(buttons & 2\) != 0 \|\| \(\(buttons & 1\) != 0 && control\);/return (buttons & 2) != 0;/'
mtf "14 a right click goes to the app under an open menu" E 's/    if \(MSBExt15MenuOpen\(\)\) \{ XCursorClick\(\); return; \}\n//'
mtf "15 the menus' catch-all is not known by its class (its actions run)" E 's/\[c isEqualToString:@"DMOverlayControl"\] \|\| //'
mtf "16 a press waits for the lift over an app too (a hold is no hold)" E 's/\*s = \(XPress\)\{YES, atOnce, NO\}; return atOnce \? XPressBegin : XPressNone;/*s = (XPress){YES, NO, NO}; return XPressNone;/'
mtf "17 any tremble of the hand is a drag" E 's/if \(!s->drags && far < 3\) return XPressNone;//'
mtf "18 the press that did not begin a drag is no click" E 's/return phase == 2 \? XPressClick : XPressNone;/return XPressNone;/'
mtf "19 a cancelled press clicks" E 's/gPressCancelled = phase == 3; //'
mtf "20 a window's edges are the app's at once (it could not be resized)" E 's/    unsigned sides = 0; if \(XEdgeAt\(gTVCursorPos, &sides\)\) return NO;\n//'
mtf "21 the press stays down when the pointer leaves the display" E 's/(static void XLeaveTV\(double xFraction\) \{(?:(?!\n\}).)*?)    XPressDrop\(\);\n/$1/s'
mtf "22 the app gets a press under an open menu" E 's/if \(gTVPanel \|\| MSBExt15MenuOpen\(\) \|\| /if (gTVPanel || /'
mtf "23 a pressed window's app stays asleep" E 's/        XTVWakeWindow\(app, bundle\);\n//'
mtf "24 an app is woken under the Lock Screen" E 's/return saysForeground && !foreground && !locked;/return saysForeground \&\& !foreground;/'
mtf "25 a notice on the iPad lies over the shield (every click went into it)" E 's/w\.windowLevel = UIWindowLevelAlert \+ 100;/w.windowLevel = UIWindowLevelStatusBar + 1000;/'
echo "RESULT: $F failed in the real code, $M made-to-fail copies not caught"
[ $F -eq 0 ] && [ $M -eq 0 ]
