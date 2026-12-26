#!/bin/bash
# test-ext15r5.sh: The iPadOS 15 desktop on an external display (statusbar/Ext15Desktop.m), the fifth round (58k, 4 Dec): what KT saw on the TV on 3 Dec with beta1-2.
#   1 unplugged with a window on the TV: the app stayed there     5 the traffic lights on the TV did not behave like the iPad's
#   2 two-finger scroll did nothing in Settings                   6 the Finder icon was a bare square on the TV's Dock
#   3 the pointer drifted to the iPad at the Dock, felt uneven    7 Move Window to the iPad: the window disappeared
#   4 a closing window went sideways first                        (8, the package swap: tools/test-ext15swap.sh)
# The rules are cut out of statusbar/Ext15Desktop.m (E15R5_E: another copy) and run on the Mac (test-ext15r5.m) against those cases. Then
# the site checks: each rule is used where it must be, and every piece of this round is inside the build switch (the other units
# E15R5_X, statusbar/MSBDWindowChrome.x E15R5_L, dock/FinderIcon.m E15R5_F), and the crash map gives it to Extend to External Display
# (tools/crashmap-rules.txt E15R5_R, asked through make-crashmap.py's own code). Then made-to-fail copies, each must fail (E15R5_NO_MTF=1: none).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
E0=${E15R5_E:-../statusbar/Ext15Desktop.m}
. ./ext15units.sh; X0=${E15R5_X:-$W/units.x}; [ -n "${E15R5_X:-}" ] || ext15_units "$X0"
L0=${E15R5_L:-../statusbar/MSBDWindowChrome.x}
F0=${E15R5_F:-../dock/FinderIcon.m}
R0=${E15R5_R:-crashmap-rules.txt}
fn() {   # $1 file, $2 first line: one function (or one line), by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
cfn() {   # fn, kept per file and first line
  local k; k="$W/c$(printf '%s|%s' "$1" "$2" | cksum | cut -d' ' -f1)"
  [ -f "$k" ] || fn "$1" "$2" > "$k"
  cat "$k"
}
PURE=(
  'static BOOL XTVDisconnectIsOurs(BOOL haveDesktop, BOOL identityKnown, BOOL sameIdentity, BOOL externalDisplay) {'
  'static BOOL XTVDisplayGone(BOOL haveDesktop, BOOL identityKnown, BOOL listKnown, BOOL inList) {'
  'static double gEdgePush = 40, gEdgeWindow = 0.3;'
  'typedef struct { double level, last, hardSince; } XEdgePush;'
  'static XEdgePush XEdgePushStep(XEdgePush s, int kind, double past, double now, double fade, double gap, double mark) {'
  'static BOOL XEdgePushExits(XEdgePush s, double now, double hold) {'
  'static XEdgePush gTVPush; static double gEdgeGap = 0.1;'
  'static BOOL XRecentreWarps(BOOL nearEdge, double now, double warpAt, double pendingFor) {'
  'static double gEdgeDwell = 0.3;'
  'static BOOL XLightsMayFollow(int frontKind, BOOL cursorShown, BOOL menuOpen, BOOL boxLeaving) {'
  'static BOOL XScrollNewStroke(BOOL active, BOOL lifted, BOOL gliding, BOOL hasTarget, BOOL cursorMoved) {'
  'static BOOL XScrollGlides(BOOL momentumOn, double speed, BOOL active, BOOL hasTarget) {'
  'static BOOL XTVPictureFirst(BOOL boxInWindow, BOOL boxHidden, BOOL desktopShown, BOOL alreadyLeaving) {'
  'static int XTVBackOpens(BOOL wasForeground, BOOL hasIPadWindow, BOOL comesBackToTV, BOOL locked) {'
  'static double XDockIconCorner(BOOL special, BOOL finder, double finderRatio, double icon) {'
)
build() {   # $1 Ext15Desktop.m, $2 dir, $3 quiet
  local f
  mkdir -p "$2"; : > "$2/one-r5.inc"
  for f in "${PURE[@]}"; do
    fn "$1" "$f" > "$2/one.tmp"
    [ -s "$2/one.tmp" ] || { echo "FAIL  not found in $1: $f"; return 99; }
    cat "$2/one.tmp" >> "$2/one-r5.inc"
  done
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$2" \
    -framework Foundation -framework CoreGraphics -o "$2/t" test-ext15r5.m 2> "$2/cc.txt" \
    || { [ -n "$3" ] || cat "$2/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$2/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$2/cc.txt"; return 1; }
  return 0
}
betaonly() {   # $1 file, $2 text: is the first line holding it inside "#if MSBD_EXT15" (not its #else)?
  awk -v s="$2" '
    /^#if MSBD_EXT15/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#(else|elif)/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
    index($0, s) { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; print ok ? "yes" : "no"; found = 1; exit }
    END { if (!found) print "missing" }
  ' "$1"
}
mapcheck() {   # $1 Ext15Desktop.m, $2 the units, $3 MSBDWindowChrome.x, $4 the rules, $5 a scratch folder: whose is a crash in this round's code?
  mkdir -p "$5/src" && cp "$1" "$5/src/Ext15Desktop.m" && awk -v d="$5/src" '/^\/\/@unit / { if (o) close(o); o = d "/" $2; next } o { print > o }' "$2" && cp "$3" "$5/src/L.x" || return 1
  python3 -I - "$4" make-crashmap.py "$5/src" <<'PY'
import os, sys
rules_p, mk_p, srcroot = sys.argv[1:4]
src = open(mk_p).read().rstrip()
assert src.endswith('main()'); g = {'__name__': 'e15r5'}; exec(compile(src[:-len('main()')], mk_p, 'exec'), g)
TV = [   # (symbol, file, the function's first line): this round's code that only the TV desktop runs
    ('_MSBExt15MakeWindowLights', 'MSBDWindowChrome.x', 'UIView *MSBExt15MakeWindowLights(CGFloat k, CGFloat height, BOOL greenOff) {'),
    ('_MSBExt15LightsCursor', 'MSBDWindowChrome.x', 'void MSBExt15LightsCursor(UIView *front, UIView *space, CGPoint p) {'),
    ('_MSBExt15LightAt', 'MSBDWindowChrome.x', 'NSInteger MSBExt15LightAt(UIView *lights, UIView *space, CGPoint p) {'),
    ('_MSBExt15LightsPress', 'MSBDWindowChrome.x', 'BOOL MSBExt15LightsPress(UIView *front, UIView *space, CGPoint p, BOOL down) {'),
    ('_MSBExt15LightsShownIn', 'MSBDWindowChrome.x', 'static BOOL MSBExt15LightsShownIn(UIView *c, UIView *front) {'),
    ('-[DMLightGroup(MSBExt15TV) tvCursor:at:]', 'MSBDWindowChrome.x', '- (void)tvCursor:(BOOL)present at:(CGPoint)p {'),
    ('_MSBExt15HasIPadWindow', 'MSBDLegacyEngines.x', 'BOOL MSBExt15HasIPadWindow(NSString *bundle) {'),
    ('_XLightsFrontAt', 'Ext15Desktop.m', 'static UIView *XLightsFrontAt(CGPoint p) {'),
    ('_XLightsFollowCursor', 'Ext15Desktop.m', 'static void XLightsFollowCursor(CGPoint p) {'),
    ('_XBoxAddLights', 'Ext15Desktop.m', 'static void XBoxAddLights(UIView *box, CGFloat k, CGFloat title, BOOL greenOff) {'),
    ('_XAppUnderCursor', 'Ext15Desktop.m', 'static NSString *XAppUnderCursor(CGPoint tvPoint, CGPoint *scenePoint, CGFloat *scale) {'),
    ('_XTVUnplugged', 'Ext15Desktop.m', 'static void XTVUnplugged(NSString *source) {'),
    ('-[MSBExt15DisplayWatcher displayMonitor:willDisconnectIdentity:]', 'Ext15Desktop.m', '- (void)displayMonitor:(id)monitor willDisconnectIdentity:(id)identity {'),
]
OWN = [   # the iPad's own light code keeps its rules; the magnifier's entry for the TV's cursor is the magnifier's, by its file (as its entry for the hover)
    ('-[DMLightGroup hover:]', 'MSBDWindowChrome.x', '- (void)hover:(UIHoverGestureRecognizer *)g {', 'hideTrafficLights'),
    ('-[DMLightMagnifier pointerAt:]', 'L.x', '- (void)pointerAt:(CGPoint)p {', 'magnifyTrafficLights'),
    ('-[DMLightMagnifier pointerHover:over:at:]', 'L.x', '- (BOOL)pointerHover:(UIHoverGestureRecognizer *)g over:(BOOL)over at:(CGPoint)p {', 'magnifyTrafficLights'),
    ('-[DMLightMagnifier tvCursorOver:at:]', 'L.x', '- (BOOL)tvCursorOver:(BOOL)over at:(CGPoint)p {', 'magnifyTrafficLights'),
    ('_DMLightMagnifyTVCursor', 'L.x', '__attribute__((noinline)) static BOOL DMLightMagnifyTVCursor(', 'magnifyTrafficLights'),
]
def line_of(fname, first):
    for i, t in enumerate(open(os.path.join(srcroot, fname), errors='replace'), 1):
        if t.startswith(first): return i
    return 0
bad = []
for flag in (None, '1', '0'):
    if flag is None: os.environ.pop('MSBD_CRASHMAP_EXT15', None)
    else: os.environ['MSBD_CRASHMAP_EXT15'] = flag
    targets, images, rules, titles = g['load_rules'](rules_p)
    g['_paths'] = None; g['_headers'] = {}; g['_blocks'] = {}
    fb = object()
    def of(name, fname, first):
        n = line_of(fname, first)
        if not n: return 'no such function'
        t = g['classify']('MacStatusBarCore', name, g['origin_of'](srcroot, fname, n), g['section_of'](srcroot, fname, n), rules, fb, [0] * len(rules))
        return 'the image\'s own' if t is fb else t
    if flag == '0':
        named = [x[0] for x in TV if x[1] != 'Ext15Desktop.m' and any(r[0] == 'sym' and r[2].search(x[0]) for r in rules)]
        if 'extendDisplay15' in targets or named: bad.append('MSBD_CRASHMAP_EXT15=0 keeps a rule for %s' % (named or 'extendDisplay15'))
        continue
    for x in TV:
        t = of(*x)
        if t != 'extendDisplay15': bad.append('%s (%s, MSBD_CRASHMAP_EXT15 %s) is %s' % (x[0], x[1], flag or 'unset', t))
    for x in OWN:
        t = of(*x[:3])
        if t != x[3]: bad.append('%s is %s, not %s' % (x[0], t, x[3]))
        if any(r[0] == 'sym' and r[2].search(x[0]) for r in rules): bad.append('%s is taken by name' % x[0])
print('; '.join(bad))
sys.exit(1 if bad else 0)
PY
}
before() {   # $1 text, $2 first, $3 second: both there, the first on an earlier line
  local a b
  a=$(grep -nF -m1 -- "$2" <<< "$1" | cut -d: -f1); b=$(grep -nF -m1 -- "$3" <<< "$1" | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}
sites() {   # $1 Ext15Desktop.m, $2 the units, $3 MSBDWindowChrome.x, $4 FinderIcon.m, $5 the crash map's rules, $6 quiet: the number of site checks that fail
  local E=$1 X=$2 L=$3 F=$4 R=$5 q=$6 n=0 B t
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  has() { grep -qF -- "$1" <<< "$B"; }
  # -- 1: the unplug
  B=$(cfn "$E" 'static void XWatchDisconnect(BOOL on) {')
  has "XTVUnplugged(@\"UIScreen's notice\");" && ok "UIScreen's disconnect notice ends in the one unplug path (XTVUnplugged)" || no "UIScreen's notice has its own unplug path"
  B=$(cfn "$E" '- (void)displayMonitor:(id)monitor willDisconnectIdentity:(id)identity {')
  has 'XTVDisconnectIsOurs(gTVWindow != nil || gTVApps.count > 0, gTVIdentity != nil, same, identity && !XBool(identity, @"isMainDisplay"))' && has 'XTVUnplugged(@"the display monitor");' \
    && has 'dispatch_async(dispatch_get_main_queue(), ^{' && ok "the display monitor's disconnect takes the desktop down (by XTVDisconnectIsOurs, on the main queue's next turn)" || no "the display monitor's disconnect does not take the desktop down"
  B=$(cfn "$E" 'static void XTVUnplugged(NSString *source) {')
  has 'if (!gTVWindow && !gTVApps.count) return;' && has 'gTVIdentity = nil;' && has 'XAllOff();' && has 'gTVOrigDesc = nil; gTVLastModeAsk = 0;' \
    && ok "an unplug moves every app back and removes the desktop once, whoever saw it first (XAllOff; the next TV is another TV)" || no "XTVUnplugged does not take everything down once"
  B=$(cfn "$E" 'static void XWatchDisplayMonitor(void) {')
  has 'XIvar([UIApplication sharedApplication], "_externalDisplayManager")' && has 'XIvar(mgr, "_displayMonitor")' && has 'NSSelectorFromString(@"addObserver:"), gDisplayWatcher);' && has '@catch (NSException *e)' \
    && has 'respondsToSelector:NSSelectorFromString(@"connectedIdentities")' && ok "the monitor observed is SpringBoard's own (none is made), asked before it is used, and caught" || no "the display monitor is not SpringBoard's own, or is used unasked"
  B=$(cfn "$E" 'static void XWindowOn(NSString *variant) {')
  has 'XWatchDisplayMonitor();' && has 'gTVIdentity = XCall(ext, @"displayIdentity");' && ok "a desktop notes the display it is built on and watches the monitor" || no "a desktop does not note its display"
  cfn "$E" 'static void XWindowOff(void) {' | grep -qF 'if (!gFollowingMode) gTVIdentity = nil;' && ok "the noted display goes with the desktop (kept across a rebuild for a new size)" || no "the noted display outlives its desktop"
  B=$(cfn "$E" 'static BOOL XTVGoneNow(NSString *source) {')
  has 'XTVDisplayGone(gTVWindow != nil || gTVApps.count > 0, gTVIdentity != nil, known, inList)' && has 'XTVUnplugged(source);' && ok "XTVGoneNow: the display rule, then the one unplug path" || no "XTVGoneNow does not ask the display rule"
  B=$(cfn "$E" 'BOOL MSBExt15SurfaceOnTV(NSString *bundle) {')
  before "$B" "XTVGoneNow(@\"the iPad's Dock asked for an app on it\")) return NO;" 'XTVBringBack(bundle)' \
    && ok "the iPad's Dock is told an app is on the TV only after the display rule was asked (the dead Dock icon)" || no "the iPad's Dock can be told an app is on a TV that has gone"
  B=$(cfn "$E" 'static void XWatchExternalScenes(BOOL on) {')
  has 'if (XTVDisplayGone(YES, gTVIdentity != nil, known, inList)) { dispatch_async(dispatch_get_main_queue(), ^{ XTVGoneNow(@"the 1 s watch"); }); return; }' \
    && ok "the 1 s watch asks the display rule while a desktop is up" || no "the 1 s watch does not ask the display rule"
  B=$(cfn "$E" 'static void XAutoDesktop(NSString *why) {')
  has 'if (pref) XWatchDisplayMonitor();' && has 'if (want && !gTVWindow && XScreenDisplayGone(XExternalScreen())) {' \
    && ok "no desktop is built on a screen whose display has gone (replugged: the monitor's connect builds it)" || no "a desktop can be built on a screen whose display has gone"
  # -- 4, 7: the close's order, Move to iPad
  B=$(cfn "$E" 'static void XTVClose(NSString *bundle) {')
  has 'if (!a || a.leaving) return;' && has 'if (XTVPictureFirst(goingBox.superview != nil, goingBox.hidden, gTVWindow && !gTVWindow.hidden, a.leaving)) {' \
    && before "$B" 'XAnimateOut(goingBox, ^{ goingBox.hidden = YES; a.leaving = NO; if (gTVApps[bundle] == a) XTVClose(bundle); else XTVQuitNext(bundle, asked); });' 'NSSelectorFromString(@"setDisplayConfiguration:"), a.oldDisplay' \
    && grep -A1 -F 'XAnimateOut(goingBox, ^{ goingBox.hidden = YES; a.leaving = NO; if (gTVApps[bundle] == a) XTVClose(bundle); else XTVQuitNext(bundle, asked); });' <<< "$B" | tail -1 | grep -q '^        return;$' \
    && ok "red: the window's picture leaves the TV first; the scene is handed back from the animation's own end" || no "red hands the scene back while its window still shows on the TV"
  B=$(cfn "$E" 'static void XTVBackShown(NSString *bundle) {')
  has 'if (!XTVPictureFirst(goingBox.superview != nil, goingBox.hidden, gTVWindow && !gTVWindow.hidden, a.leaving)) { XTVBack(bundle); return; }' \
    && has 'XAnimateOut(goingBox, ^{ goingBox.hidden = YES; a.leaving = NO; if (gTVApps[bundle] == a) XTVBack(bundle); });' \
    && grep -qF 'XTVBackShown(' <<< "$(grep -F 'moves to the iPad' "$E")" && ok "Move to iPad from the TV's Window menu: the picture first, then the way back" || no "Move to iPad hands the scene back while its window still shows"
  B=$(cfn "$E" 'static void XTVBack(NSString *bundle) {')
  has 'BOOL hasWindow = MSBExt15HasIPadWindow(bundle);' && has 'int opens = gTVBackQuiet || a.quits ? 3 : XTVBackOpens(a.oldForeground, hasWindow, comesBack, gTVLocked);' \
    && has 'if (hasWindow && opens != 3) MSBExt15StageMinimize(bundle, NO);' && has 'else if (opens == 1) XTVOpenOnIPad(bundle, @"the way back from the TV");' \
    && has 'BOOL comesBack = gFollowingMode || gTVPlacingAgain;' && has 'NSSelectorFromString(@"setForeground:"), opens == 0);' \
    && ok "the way back: an app with an iPad window gets it back, one without is opened there (XTVBackOpens), back in the background as it came" || no "the way back leaves an app without an iPad window with nothing showing it"
  cfn "$E" 'static void XTVAdd(NSString *bundle, double scale) {' | grep -qF ': XBool(st, @"isForeground");' && ok "how the app left (foreground or not) is noted when it goes to the TV" || no "XTVAdd does not note the foreground state"
  cfn "$E" 'static void XTVOpenOnIPad(NSString *bundle, NSString *why) {' | grep -qF 'MSBExt15OpenWindowed(bundle);' && ok "it is opened the way any app is opened on the iPad, as a window" || no "XTVOpenOnIPad does not open the app"
  cfn "$E" 'static void XLockChanged(BOOL locked, NSString *why) {' | grep -qF 'for (NSString *b in list) XTVOpenOnIPad(b, @"the unlock");' && ok "an app that came back under the Lock Screen is opened at the unlock" || no "nothing opens the queued apps at the unlock"
  grep -qF 'BOOL MSBExt15HasIPadWindow(NSString *bundle) { return bundle.length && DMStageForBundle(bundle) != nil; }' "$X" && ok "\"has an iPad window\" is the iPad's own answer (DMStageForBundle)" || no "MSBExt15HasIPadWindow is not the stage lookup"
  # -- 2: scroll strokes
  B=$(cfn "$E" 'static void XScrollReal(CGPoint d) {')
  before "$B" 'if (XScrollNewStroke(gScActive, gScLifted, gMomentum, gScBundle != nil || gScOurs != nil, hypot(gTVCursorPos.x - gScStartCursor.x, gTVCursorPos.y - gScStartCursor.y) > 1))' 'gScLifted = NO;' \
    && has 'XScrollEnd(@"the fingers came down again: a new stroke");' && before "$B" 'gScLifted = NO;' 'if (gMomentum) gMomentum = NO;' && before "$B" 'gScLifted = NO;' 'XScrollFeed(d);' \
    && ok "a real scroll event asks the stroke rule first, with the state the lift left" || no "XScrollReal does not ask XScrollNewStroke before it feeds the event"
  B=$(cfn "$E" '+ (void)tick:(CADisplayLink *)l {')
  has 'gScLifted = YES;' && has 'BOOL hasTarget = gScBundle != nil || gScOurs != nil;' && has 'if (XScrollGlides(gTVMomentumOn, sp, gScActive, hasTarget)) { gMomentum = YES; gMoV = v; gMoLastStep = now; }' \
    && has 'else if (gScActive && !hasTarget) XScrollEnd(@"the fingers lifted over nothing scrollable");' \
    && ok "the lift is noted where the glide measures it; a stroke with nothing to scroll ends there and never glides" || no "the lift does not end a stroke with nothing to scroll"
  cfn "$E" 'static void XScrollFeed(CGPoint d) {' | grep -qF 'gScStartCursor = gTVCursorPos;' && ok "a gesture notes where the cursor was when it began" || no "the gesture's start place is not noted"
  # -- 3: the bottom edge, the recentre
  B=$(cfn "$E" '- (void)hoverWork:(UIHoverGestureRecognizer *)g {')
  has 'gTVPush = XEdgePushStep(gTVPush, (grace || held) ? 2 : pushing ? 1 : (dy < 0 || p.y < H - 1 - 2 * k) ? 2 : 0, p.y - (H - 1), nowT, gEdgeWindow, gEdgeGap, gEdgePush * k);' \
    && has 'if (XEdgePushExits(gTVPush, nowT, gEdgeDwell)) {' && ok "the way down to the iPad is a hard push held (XEdgePushStep / XEdgePushExits; the entry's grace and an open menu end a push)" || no "the hover does not use the push rule"
  has 'if (XRecentreWarps(nearEdge, CACurrentMediaTime(), gWarpAt, 0.25)) {' && cfn "$E" '- (void)press:(UITouch *)t phase:(int)phase {' | grep -qF 'if (XRecentreWarps(nearEdge, CACurrentMediaTime(), gWarpAt, 0.25)) { gWarpAt = CACurrentMediaTime(); gVisitWarps++;' \
    && ok "one recentre at a time, in the hover and in a drag (XRecentreWarps)" || no "a recentre is sent without asking XRecentreWarps"
  grep -qF 'gTVOvershoot' "$E" && no "the summed overshoot (beta1-3's exit rule) is still in the file" || ok "beta1-3's summed overshoot is gone"
  cfn "$E" 'static void XLeaveTV(double xFraction) {' | grep -qF 'pointer stay on the TV: %.1f s, %d move events, %d recentres sent' && ok "each stay of the pointer on the TV leaves one line of numbers in the debug log" || no "no line per stay"
  # -- 5: the traffic lights
  cfn "$E" 'static void XCursorFrameWork(CGPoint p) {' | grep -qF 'XLightsFollowCursor(p);' && ok "the cursor's frame work tells the lights where it is" || no "the lights are not told where the cursor is"
  [ "$(grep -cF 'XBoxAddLights(box, ' "$E")" = 2 ] && ! grep -qF 'dot.tag = 7001 + i;' "$E" && ! grep -qF 'systemRedColor], [UIColor systemYellowColor]' "$E" \
    && ok "both kinds of TV window get the iPad's lights; the beta's own plain dots are gone" || no "a TV window still gets plain dots"
  cfn "$E" 'static void XLeaveTV(double xFraction) {' | grep -qF 'XLightsCursorGone();' && cfn "$E" 'static void XCursor(BOOL on) {' | grep -qF 'if (!on) { XLightsCursorGone();' \
    && ok "no light stays lit, grown or pressed when the cursor leaves the TV or is removed" || no "the lights can stay lit without a cursor"
  cfn "$E" '- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {' | grep -qF '    XLightsPress(YES);' && grep -F -- '- (void)touchesEnded:' "$E" | grep -qF 'XLightsPress(NO);' \
    && grep -F -- '- (void)touchesCancelled:' "$E" | grep -qF 'XLightsPress(NO);' && ok "the cursor's button down and up press and let go the light under it" || no "the button's down and up do not reach the lights"
  cfn "$E" 'static BOOL XCursorClickApp(CGPoint tvPoint, int kind) {' | grep -qF 'MSBExt15LightAt(lights, gTVRoot, tvPoint)' && ok "a click on a window's light goes by the light's own cell" || no "a click on a light goes by the beta's own rectangles"
  B=$(cfn "$E" 'static UIView *XLightsFrontAt(CGPoint p) {')
  has 'XLightsMayFollow(1, gTVCursor != nil, menu, app.leaving)' && has 'XLightsMayFollow(v == gTVBarBox ? 2 : 0, gTVCursor != nil, menu, NO)' && has 'if (v.hidden || !CGRectContainsPoint(v.frame, p)) continue;' \
    && ok "only what is in front at the cursor can light (XLightsMayFollow), top-most first" || no "XLightsFrontAt does not ask XLightsMayFollow"
  B=$(cfn "$X" 'UIView *MSBExt15MakeWindowLights(CGFloat k, CGFloat height, BOOL greenOff) {')
  has 'UIView *dot = DMMakeLightDot(i, NO, &glyph);' && has 'DMLightGroupAttach(v, cells, dots, nil);' && has 'CGFloat cell = kLightCell * k, d = kLightDot * k;' && has 'DMLightSymbolName(i, NO)' \
    && ok "a TV window's lights are the iPad's own pieces on the iPad's light group, at the TV's scale" || no "a TV window's lights are not built from the iPad's light code"
  t=$(cfn "$X" '- (void)hover:(UIHoverGestureRecognizer *)g {' | grep -F 'CGRectInset(r, ' | sed 's/^ *//')
  [ -n "$t" ] && [ "$(cfn "$X" '- (void)tvCursor:(BOOL)present at:(CGPoint)p {' | grep -F 'CGRectInset(r, ' | sed 's/^ *//')" = "$t" ] \
    && ok "the TV cursor is over the lights by the hover's own band (the same line)" || no "the TV cursor's band is not the hover's"
  B=$(cfn "$X" '- (void)tvCursor:(BOOL)present at:(CGPoint)p {')
  has 'BOOL held = DMLightMagnifyTVCursor(self.container, over, p);' && has 'self.lit = over || held;' \
    && cfn "$X" '- (void)hover:(UIHoverGestureRecognizer *)g {' | grep -qF 'BOOL held = DMLightMagnifyHover(self.container, g, over, p);' \
    && ok "the symbols and the grow follow the TV cursor as they follow the hover (the hover's own lines are as published)" || no "the TV cursor does not light the group as the hover does"
  cfn "$X" 'void MSBExt15LightsCursor(UIView *front, UIView *space, CGPoint p) {' | grep -qF 'if (!screen || screen == [UIScreen mainScreen]) return;' && ok "the TV cursor never drives a set of lights on the iPad's own screen" || no "the TV cursor can drive the iPad's lights"
  B=$(cfn "$L" '- (BOOL)tvCursorOver:(BOOL)over at:(CGPoint)p {')
  has 'if (over) { [self pointerAt:p]; return NO; }' && has '[self pointerRest:YES why:' && ! has 'animateWithDuration' \
    && [ "$(grep -cF 'over:first ? 0.0 : 0.12' "$L")" = 1 ] \
    && ok "the grow under the TV cursor and the way back are the pointer's own (-pointerAt:, -pointerRest:why:): one set of sizes and timings" || no "the TV cursor has a grow of its own"
  # -- 6: Finder on the TV's Dock
  B=$(cfn "$E" 'static void XTVDock(void) {')
  has 'fiPicture = dlsym(RTLD_DEFAULT, "MSBDFinderDockPicture");' && has 'else if (finder) img = fiPicture(icon * sc, &finderRatio, &finderFill);' && has 'double corner = XDockIconCorner(special, finder, finderRatio, icon);' \
    && has 'if (corner > 0) { iv.layer.cornerRadius = corner; iv.layer.cornerCurve = kCACornerCurveContinuous; iv.clipsToBounds = YES; }' && ! has '![bundles[i] isEqualToString:@"@finder"]) { iv.layer.cornerRadius' \
    && ok "the TV Dock shows MacDock's own pick of Finder's picture, cut as it says (XDockIconCorner)" || no "the TV Dock shows the bare Finder face"
  has 'addObserverForName:@"MSBDIconThemeChanged"' && grep -qF '#define kMSBDIconThemeChanged @"MSBDIconThemeChanged"' ../common/IconTheme.h \
    && ok "an icon theme's change rebuilds a TV Dock that is up (the notice's real name)" || no "the TV Dock does not follow an icon theme's change"
  B=$(cfn "$F" 'UIImage *MSBDFinderDockPicture(CGFloat side, CGFloat *cornerRatio, BOOL *fill) {')
  before "$B" 'UIImage *pic = DMIconThemePicture(MSBDIconFinder, size, NULL);' 'if (cornerRatio) *cornerRatio = gDMIconCornerRatio;' && has 'if (pic) return pic;' \
    && before "$B" 'if (cornerRatio) *cornerRatio = gDMIconCornerRatio;' 'UIImage *themed = DMFinderThemedImage();' && before "$B" 'UIImage *themed = DMFinderThemedImage();' 'return DMFinderFaceImage(size);' \
    && ok "MacDock's pick for another Dock: the icon chain's picture as it is, else a theme's or the face with SpringBoard's corner" || no "MSBDFinderDockPicture is not the Dock's own pick"
  B=$(cfn "$F" '- (void)dm_layoutPicture {')
  before "$B" 'DMIconThemePicture(MSBDIconFinder, self.bounds.size, NULL)' 'l.cornerRadius = gDMIconCornerRatio * MIN(self.bounds.size.width, self.bounds.size.height);' \
    && before "$B" 'l.cornerRadius = gDMIconCornerRatio * MIN(' 'UIImage *themed = DMFinderThemedImage();' && before "$B" 'UIImage *themed = DMFinderThemedImage();' 'DMFinderFaceImage(self.bounds.size)' \
    && ok "... the same sources in the same order as the iPad Dock's own Finder icon" || no "the iPad Dock's Finder icon picks its picture another way"
  # -- every piece of this round is in the beta build only (the public build of this tree has none of it)
  local miss=
  for t in "$L|@property (nonatomic) BOOL tvOver;" "$L|if (self.tvOver) return YES;" "$L|- (BOOL)tvCursorOver:(BOOL)over at:(CGPoint)p {" "$L|static BOOL DMLightMagnifyTVCursor(" \
           "$X|@implementation DMLightGroup (MSBExt15TV)" "$X|UIView *MSBExt15MakeWindowLights(CGFloat k, CGFloat height, BOOL greenOff) {" "$X|void MSBExt15LightsCursor(UIView *front, UIView *space, CGPoint p) {" \
           "$X|BOOL MSBExt15LightsPress(UIView *front, UIView *space, CGPoint p, BOOL down) {" "$X|NSInteger MSBExt15LightAt(UIView *lights, UIView *space, CGPoint p) {" \
           "$X|BOOL MSBExt15HasIPadWindow(NSString *bundle) {" "$F|UIImage *MSBDFinderDockPicture(CGFloat side, CGFloat *cornerRatio, BOOL *fill) {"; do
    [ "$(betaonly "${t%%|*}" "${t#*|}")" = yes ] || miss="$miss [${t#*|}]"
  done
  [ -z "$miss" ] && ok "this round's pieces outside Ext15Desktop.m are all inside #if MSBD_EXT15" || no "outside the build switch:$miss"
  # -- a crash in this round's code turns off Extend to External Display, nothing else (the crash map: section headers, the rules)
  t=$(mapcheck "$E" "$X" "$L" "$R" "$W/map") && ok "the crash map gives this round's TV-only code to Extend to External Display (with the TV desktop), names none of it without, and the iPad's own light code keeps its rules (the magnifier's entry for the TV's cursor is Magnify Traffic Lights' by its file, no name of it taken)" \
    || no "the crash map: $t"
  return $n
}

rc=0
build "$E0" "$W/real" "" || rc=1
if [ $rc = 0 ]; then "$W/real/t" || rc=1; fi
sites "$E0" "$X0" "$L0" "$F0" "$R0" "" || rc=1

if [ -z "${E15R5_NO_MTF:-}" ] && [ -z "${E15R5_E:-}${E15R5_X:-}${E15R5_L:-}${E15R5_F:-}${E15R5_R:-}" ]; then
  mtf() {   # $1 what, $2 E|X|L|F|R, $3 perl substitution: the changed copy must fail a pure check or a site check
    k=$((k + 1)); local d="$W/m$k" b=0 E="$E0" X="$X0" L="$L0" F="$F0" R="$R0" src br W0
    mkdir -p "$d"
    case "$2" in E) src="$E0"; E="$d/f";; X) src="$X0"; X="$d/f";; L) src="$L0"; L="$d/f";; F) src="$F0"; F="$d/f";; R) src="$R0"; R="$d/f";; esac
    perl -0pe "$3" "$src" > "$d/f"
    cmp -s "$src" "$d/f" && { echo "FAIL  made-to-fail copy \"$1\": the change did not apply"; rc=1; return; }
    if [ "$2" = E ]; then build "$d/f" "$d" q > /dev/null 2>&1; br=$?; if [ $br = 99 ]; then b=1; else "$d/t" > /dev/null 2>&1 || b=1; fi; fi
    W0=$W; W="$d"; sites "$E" "$X" "$L" "$F" "$R" q; b=$((b + $?)); W=$W0
    if [ $b -gt 0 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  k=0
  mtf "1: the display monitor's unplug does nothing" E 's/        XTVUnplugged\(\@"the display monitor"\);\n//'
  mtf "1: the display rule never says gone" E 's/    return haveDesktop && identityKnown && listKnown && !inList;/    return NO;/'
  mtf "1: the display rule takes a desktop down on a guess (no list in hand)" E 's/return haveDesktop && identityKnown && listKnown && !inList;/return haveDesktop \&\& !inList;/'
  mtf "1: another display's unplug takes the desktop down" E 's/return haveDesktop && \(identityKnown \? sameIdentity : externalDisplay\);/return haveDesktop;/'
  mtf "1: the desktop does not note its display" E 's/    gTVIdentity = XCall\(ext, \@"displayIdentity"\);[^\n]*\n//'
  mtf "1: the iPad's Dock is told an app is on a TV that has gone" E 's/    if \(bundle\.length && gTVApps\[bundle\] && XTVGoneNow\([^\n]*\n//'
  mtf "1: the 1 s watch does not ask the display rule" E 's/          if \(XTVDisplayGone\(YES, gTVIdentity != nil, known, inList\)\) \{[^\n]*\n/          }\n/'
  mtf "1: a desktop is built on a screen whose display has gone" E 's/    if \(want && !gTVWindow && XScreenDisplayGone\(XExternalScreen\(\)\)\) \{[^\n]*\n[^\n]*\n        return;\n    \}\n//'
  mtf "1: UIScreen's notice keeps a path of its own" E 's/            XTVUnplugged\(\@"UIScreen\x27s notice"\);/            XAllOff();/'
  mtf "4: red hands the scene back while the window still shows" E 's/(        XAnimateOut\(goingBox, \^\{ goingBox\.hidden = YES; a\.leaving = NO; if \(gTVApps\[bundle\] == a\) XTVClose\(bundle\); else XTVQuitNext\(bundle, asked\); \}\);[^\n]*\n)        return;\n/$1/'
  mtf "4: the picture is waited for again and again" E 's/return boxInWindow && !boxHidden && desktopShown && !alreadyLeaving;/return boxInWindow \&\& !boxHidden \&\& desktopShown;/'
  mtf "7: an app first opened on the TV is not opened on the iPad" E 's/    return locked \? 2 : 1;/    return 0;/'
  mtf "7: an app is opened under the Lock Screen" E 's/    return locked \? 2 : 1;/    return 1;/'
  mtf "7: an app that has its iPad window is opened a second time" E 's/    if \(hasIPadWindow \|\| wasForeground \|\| comesBackToTV\) return 0;/    if (wasForeground || comesBackToTV) return 0;/'
  mtf "7: how the app left is not noted" E 's/    a\.oldForeground = gTVBetween[^\n]*\n//'
  mtf "7: Move to iPad skips the picture" E 's/XTVBackShown\(([a-zA-Z]+)\);/XTVBack($1);/'
  mtf "2: a stroke during a glide stays the old gesture" E 's/return active && lifted && \(gliding \|\| !hasTarget \|\| cursorMoved\);/return active \&\& lifted \&\& cursorMoved;/'
  mtf "2: a stroke after one with nothing to scroll keeps \"nothing\"" E 's/return active && lifted && \(gliding \|\| !hasTarget \|\| cursorMoved\);/return active \&\& lifted \&\& (gliding || cursorMoved);/; s/            else if \(gScActive && !hasTarget\) XScrollEnd\([^\n]*\n//'
  mtf "2: a stroke with nothing to scroll glides on" E 's/return momentumOn && speed > 80 && active && hasTarget;/return momentumOn \&\& speed > 80 \&\& active;/'
  mtf "2: the lift is not noted" E 's/            gScLifted = YES;\n//'
  mtf "2: the stroke rule is asked after the event was fed" E 's/(    if \(XScrollNewStroke\(gScActive, gScLifted[^\n]*\n[^\n]*\n)(    gScLifted = NO;\n)/$2$1/'
  mtf "3: the way down needs no hold (beta1-3: a flick leaves)" E 's/return s\.hardSince > 0 && now - s\.hardSince >= hold;/return s.hardSince > 0;/'
  mtf "3: the push never fades (a slide along the Dock leaves)" E 's/else s\.level \*= exp\(-dt \/ MAX\(0\.001, fade\)\);/else s.level *= 1;/'
  mtf "3: a push that stopped goes on" E 's/if \(s\.last <= 0 \|\| dt > gap \|\| dt < 0\) \{ s\.level = 0; s\.hardSince = 0; \}/if (s.last <= 0) { s.level = 0; s.hardSince = 0; }/'
  mtf "3: a move up does not end the push" E 's/    if \(kind == 2\) \{ XEdgePush none = \{0, 0, 0\}; return none; \}\n/    if (kind == 2) return s;\n/'
  mtf "3: a recentre for every event still on its way" E 's/return nearEdge && !\(warpAt > 0 && now - warpAt < pendingFor\);/return nearEdge \&\& now >= warpAt;/'
  mtf "3: the hover recentres without asking" E 's/    if \(XRecentreWarps\(nearEdge, CACurrentMediaTime\(\), gWarpAt, 0\.25\)\) \{/    if (nearEdge) {/'
  mtf "3: the entry's grace or an open menu does not end a push" E 's/\(grace \|\| held\) \? 2 : pushing \? 1/pushing ? 1/'
  mtf "5: the lights are not told where the cursor is" E 's/    XDockMagnify\(p\);\n    XLightsFollowCursor\(p\);\n/    XDockMagnify(p);\n/'
  mtf "5: a covered window's lights follow the cursor" E 's/return cursorShown && !menuOpen && \(frontKind == 2 \|\| \(frontKind == 1 && !boxLeaving\)\);/return cursorShown;/'
  mtf "5: the lights stay lit when the pointer leaves the TV" E 's/(    gShield\.hidden = YES; gShield = nil;\n)    XLightsCursorGone\(\);\n/$1/'
  mtf "5: a TV window gets no lights of the iPad's" E 's/    if \(!fs\) XBoxAddLights\(box, sc, title, NO\);[^\n]*\n//'
  mtf "5: the button's press does not reach the lights" E 's/\n    XLightsPress\(YES\);//'
  mtf "5: the TV's lights are not on the iPad's light group" X 's/    DMLightGroupAttach\(v, cells, dots, nil\);[^\n]*\n//'
  mtf "5: the TV cursor has a band of its own" X 's/(- \(void\)tvCursor:\(BOOL\)present at:\(CGPoint\)p \{.*?CGRectInset\(r, )-2\.0, -4\.0\)/$1-6.0, -6.0)/s'
  mtf "5: the TV cursor drives the iPad's own lights too" X 's/    if \(!screen \|\| screen == \[UIScreen mainScreen\]\) return;   \/\/ \(never the iPad[^\n]*\n//'
  mtf "5: the TV cursor's lights are outside the build switch" X 's/(BOOL MSBExt15HasIPadWindow\(NSString \*bundle\) \{[^\n]*\n)/#endif\n#if 1\n$1/'
  mtf "5: the TV cursor does not grow the lights by the pointer's rule" L 's/    if \(over\) \{ \[self pointerAt:p\]; return NO; \}/    if (over) { return NO; }/'
  mtf "5: the TV cursor's hover is outside the build switch" L 's/#if MSBD_EXT15\n(    if \(self\.tvOver\) return YES;[^\n]*\n)#endif\n/$1/'
  mtf "5: a section header gives the TV desktop's code to the traffic lights' own switch" E 's/\/\/ The traffic lights on the TV \(58k\)\. /\/\/ ---- the traffic lights on the TV (58k) ---- /'
  mtf "5: the TV's light entry points are not named in the crash map (the status bar's)" R 's/^sym MacStatusBarCore \^\(_\*MSBExt15\(MakeWindowLights[^\n]*\n//m'
  mtf "5: the crash map takes a name of the magnifier's from Magnify Traffic Lights" R 's/(-\\\[MSBExt15CursorHover\\s)\) extendDisplay15/$1|-\\[DMLightMagnifier\\stvCursorOver:at:\\]\$) extendDisplay15/'
  mtf "6: Finder is shown as the bare square" E 's/    if \(finder\) return finderRatio > 0 \? finderRatio \* icon : 0;/    if (finder) return 0;/'
  mtf "6: a Finder picture that comes shaped is cut again" E 's/return finderRatio > 0 \? finderRatio \* icon : 0;/return icon * 0.2237;/'
  mtf "6: the TV Dock asks for the bare face" E 's/fiPicture = dlsym\(RTLD_DEFAULT, "MSBDFinderDockPicture"\);/fiPicture = dlsym(RTLD_DEFAULT, "MSBDFinderImage");/'
  mtf "6: MacDock's pick skips the icon chain" F 's/    UIImage \*pic = DMIconThemePicture\(MSBDIconFinder, size, NULL\);\n    if \(pic\) return pic;\n//'
  mtf "6: the face goes out with no corner to cut it with" F 's/    if \(cornerRatio\) \*cornerRatio = gDMIconCornerRatio;\n//'
fi
exit $rc
