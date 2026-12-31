#!/bin/bash
# test-lightlatch.sh: the traffic lights stay big after a hold (348, KT 17 Dec: "if held and left, it stays big and zoomed like on current ipados").
# The rule and its state (common/LightLatch.h) by test-lightlatch.c: the transitions T1-T23 (Magnify on and off, finger and pointer, the latched
# pill's tap, a touch elsewhere, the idle time, a move / rotation / close / app switch / lock / Guided Access while latched, a respring = rest) and the
# hit areas H1-H6 (no dead spot, the old places on the pill, 30 presses aimed at each light, no target smaller than before). The same test built
# with the hold switch at 0 (MSBD_LIGHT_LATCH_SHIPPED=0: as 1.9.0). Made-to-fail copies of the rule F1-F14, each of which must fail. Then the sites
# (F15-F20, T24-T28: Tap to Enlarge, 453) L1-L22 in statusbar/MSBDWindowChrome.x (the section "LightLatch.h" and its hooks in "LightMagnify.h") and tools/crashmap-rules.txt.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
rc=0
build() {   # build <out> <include dir first> [flags]: the C test against that copy of common/LightLatch.h
  local out="$1" inc="$2"; shift 2
  clang -std=c11 -O1 -Wall -Werror -I "$inc" -I ../common "$@" -o "$out" test-lightlatch.c 2> "$W/cc.txt"
}
echo "== the rule (common/LightLatch.h)"
if build "$W/t" ../common; then "$W/t" || rc=1
else head -20 "$W/cc.txt"; echo "FAIL  test-lightlatch.c does not build against common/LightLatch.h"; rc=1; fi
echo "== the hold switch at 0 (MSBD_LIGHT_LATCH_SHIPPED=0: every set of lights as 1.9.0)"
if build "$W/t0" ../common -DMSBD_LIGHT_LATCH_SHIPPED=0; then "$W/t0" > "$W/t0.txt" || { rc=1; cat "$W/t0.txt"; }; grep -q "T23\|^PASS" "$W/t0.txt" && echo "PASS  built and passed with the hold switch at 0"
else head -20 "$W/cc.txt"; echo "FAIL  the hold switch at 0 does not build"; rc=1; fi

echo "== made-to-fail copies of the rule (each must fail)"
mtf() {   # mtf <name> <python old> <python new>: a copy of the header with one change; the test must fail on it
  local name="$1"
  mkdir -p "$W/m"; rm -f "$W/m/LightLatch.h"
  if ! python3 -I - ../common/LightLatch.h "$W/m/LightLatch.h" "$2" "$3" <<'PY'
import sys
src, dst, old, new = sys.argv[1:5]
t = open(src).read()
if t.count(old) != 1: sys.exit(3)
open(dst, 'w').write(t.replace(old, new))
PY
  then echo "FAIL  made-to-fail '$name': its text is not in common/LightLatch.h once (the rule changed: update the copy)"; rc=1; return; fi
  if build "$W/tm" "$W/m" && "$W/tm" > /dev/null; then echo "FAIL  made-to-fail '$name' passed: the test does not catch it"; rc=1
  else echo "PASS  made-to-fail '$name' caught"; fi
}
mtf "F1 no hold time (a tap latches)" '#define kMSBDLightLatchHold    0.5' '#define kMSBDLightLatchHold    0.0'
mtf "F2 a slide away and back still latches" 'if (!s->strayed && pick == s->first &&' 'if (pick == s->first &&'
mtf "F3 a hold lifted on another light latches" 'if (!s->strayed && pick == s->first &&' 'if (!s->strayed &&'
mtf "F4 a touch elsewhere leaves it latched" $'    if (onPill) { s->lastAt = now; return MSBDLatchNothing; }\n    s->phase = MSBDLatchIdle;\n    return MSBDLatchEnd;' $'    if (onPill) { s->lastAt = now; return MSBDLatchNothing; }\n    return MSBDLatchNothing;'
mtf "F5 never back by itself" '#define kMSBDLightLatchIdle    5.0' '#define kMSBDLightLatchIdle    500.0'
mtf "F6 UIKit's cancel under a resting pointer ends it" $'    if (state == 4) return MSBDLatchNothing;\n' ''
mtf "F7 a move or rotation animates from a stale place" 'if (!visible || !samePlace) { s->phase = MSBDLatchIdle; return MSBDLatchEndNow; }' 'if (!visible || !samePlace) { s->phase = MSBDLatchIdle; return MSBDLatchEnd; }'
mtf "F8 a pointer's click goes to the magnifier's pill" 'if (!pointer && magnify) return 1;' 'if (magnify) return 1;'
mtf "F9 the latched pill's hit area half its width" 'px <= L->pillX + L->pillW + kMSBDLightLatchHitPad' 'px <= L->pillX + L->pillW / 2'
mtf "F10 a lift away from the latched pill acts" 'return pick >= 0 ? MSBDLatchAct : MSBDLatchEnd;' 'return MSBDLatchAct;'
mtf "F11 the hold switch ignored at the lift" 'if (!enabled || was != MSBDLatchPress) return MSBDLatchAct;' 'if (was != MSBDLatchPress) return MSBDLatchAct;'
mtf "F12 the pointer's fade ends a finger's latch" 'if (s->phase != MSBDLatchLatched || s->by != MSBDLatchByPointer || fade != MSBDPointerFadeHidden)' 'if (s->phase != MSBDLatchLatched || fade != MSBDPointerFadeHidden)'
mtf "F13 two sets latched at once" $'    if (!MSBDLightLatchIsOut(s) && s->phase != MSBDLatchPress) return MSBDLatchNothing;\n    s->phase = MSBDLatchIdle;' $'    return MSBDLatchNothing;\n    s->phase = MSBDLatchIdle;'
mtf "F14 an app switch leaves it latched" 'if (!enabled || !awake || !sameFront)' 'if (!enabled || !awake)'

mtf "F15 Tap to Enlarge ignored (a tap acts at once)" 'if (!s->strayed && pick == s->first && (s->tapStays || now - s->downAt' 'if (!s->strayed && pick == s->first && (now - s->downAt'
mtf "F16 the pointer's click only makes them big" 's->tapStays = wanted && s->phase == MSBDLatchPress && s->by == MSBDLatchByFinger;' 's->tapStays = wanted && s->phase == MSBDLatchPress;'
mtf "F17 the switch ignored" 's->tapStays = wanted && s->phase' 's->tapStays = s->phase'
mtf "F18 a double tap on green means yellow" 'if (s->again && s->first < L->n && MSBDLightLatchNearFirst(s, px, py)) return s->first;' ''
mtf "F19 every later tap at the first place means the first light" 'now - s->latchedAt <= kMSBDLightLatchTwice && ' ''
mtf "F20 the last press's switch kept" '    s->tapStays = 0; s->again = 0;' '    s->again = 0;'

mtf "F21 the big lights between pixels" 'double size = 2.0 * round(L.size[0] * s / 2.0) / s' 'double size = L.size[0]'
mtf "F22 the set's own place on the screen forgotten" 'double first = round((ax + L.pillX) * s) / s - ax' 'double first = round(L.pillX * s) / s'

echo "== the sites (statusbar/MSBDWindowChrome.x, tools/crashmap-rules.txt)"
python3 -I - .. <<'PY' || rc=1
import os, re, sys
root = sys.argv[1]
def rd(rel):
    return open(os.path.join(root, rel), encoding='utf-8').read()
def section(name):   # a "// ==== SECTION: name ====" block of the window core module, wherever its unit file is
    for f in sorted(os.listdir(os.path.join(root, 'statusbar'))):
        if not re.match(r'MSBDWindow\w*\.x$', f): continue
        t = rd('statusbar/' + f)
        m = re.search(r'^// ==== SECTION: ' + re.escape(name) + r' ====$(.*?)^// ==== END SECTION: ' + re.escape(name) + r' ====$', t, re.M | re.S)
        if m: return m.group(1)
    return ''
def method(t, head):   # a method's or function's text from its head line to its closing brace at column 0
    i = t.find(head)
    if i < 0: return ''
    j = t.find('\n}', i)
    return t[i:j + 2] if j > 0 else ''
def before(t, a, b):
    i, j = t.find(a), t.find(b)
    return i >= 0 and j >= 0 and i < j
H, L, M, R = rd('common/LightLatch.h'), section('LightLatch.h'), section('LightMagnify.h'), rd('tools/crashmap-rules.txt')
res = []
def check(ok, what): res.append((bool(ok), what))
check('#ifndef MSBD_LIGHT_LATCH_SHIPPED\n#define MSBD_LIGHT_LATCH_SHIPPED 1' in H, "L1 the hold switch (Rule B) is in the build: MSBD_LIGHT_LATCH_SHIPPED 1")
att = method(M, 'static void DMLightMagnifyAttach(')
hold = att[att.find('#if MSBD_LIGHT_LATCH_SHIPPED'):att.find('#endif', att.find('#if MSBD_LIGHT_LATCH_SHIPPED'))] if '#if MSBD_LIGHT_LATCH_SHIPPED' in att else ''
check(all(x in hold for x in ('hold.minimumPressDuration = kMSBDLightLatchHold;', 'hold.allowableMovement = kMSBDLightLatchSlop;', 'hold.cancelsTouchesInView = YES;',
      'hold.allowedTouchTypes = @[@(UITouchTypeDirect), @(UITouchTypePencil), @(UITouchTypeIndirectPointer)];', 'm.latchPress = hold;', '[container addGestureRecognizer:hold];'))
      and 'press.minimumPressDuration = 0.0;' in att,
      "L2 every set of lights gets the hold's press (UIKit's long press time and slop, the light's touch cancelled at its time, finger and pointer) beside the magnifier's (as before)")
prs = method(M, '- (void)pressed:(UILongPressGestureRecognizer *)g {')
lat = 'if (self.outer && MSBDLightLatchLift(&_ll, [self latchEnabled], (int)pick, CACurrentMediaTime()) == MSBDLatchLatch) {'
check(lat in prs and before(prs, 'pick = MSBDLightMagPick(self.drawn, p.x + self.offset, p.y);', lat) and before(prs, lat, '[self closeRunning:pick];')
      and 'MSBDLightLatchBegin(&_ll, MSBDLatchByFinger, (int)self.pressFirst, CACurrentMediaTime(), 0);' in prs and 'MSBDLightLatchMove(&_ll, (int)self.pick);' in prs
      and 'MSBDLightLatchCancelled(&_ll);' in prs,
      "L3 Magnify on: the finger's pill as before; its lift asks the rule first (latch: nothing acts), else the pick acts as before")
shd = method(M, '- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {')
check(before(shd, 'if (g != self.press) return [self latchShouldReceive:g touch:touch];', "if (!gLightMagnify) why = @\"switched off\";")
      and 'else if (DMDesktopPointerTouch(touch, nil)) why = @"not a finger (pointer)";' in shd,
      "L4 the magnifier's press refuses as before (off, a pointer's click); the hold's and the pill's presses are asked their own question first")
lsr = method(L, '- (BOOL)latchShouldReceive:(UIGestureRecognizer *)g touch:(UITouch *)touch {')
check('if (MSBDLightLatchPressFor([self latchEnabled], gLightMagnify, pointer) != 2) return NO;' in lsr and 'if (touch.type == UITouchTypeIndirect) return NO;' in lsr
      and 'if (g != self.latchPress) return [self latchOnPill:touch];' in lsr and '- (BOOL)latchEnabled { return MSBDLightLatchEnabled(DMLightLatchSkipped()) && !gGALightsInert; }' in L,
      "L5 the hold's press takes a pointer's click or a finger with Magnify off only (the rule's PressFor), never in Guided Access or skipped; the pill's press only while latched")
pin = method(L, '- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {')
check('UIView *space = [[DMLightPillSpace alloc] initWithFrame:CGRectZero];' in M and 'if (!m || !self.userInteractionEnabled) return NO;' in pin
      and 'return MSBDLightLatchOnPill(&L, point.x, point.y) != 0;' in pin and '? self : nil; }' in L
      and 'space.userInteractionEnabled = NO;' in M,
      "L6 the pill's space takes nothing until latched, then only the pill's hit area (MSBDLightLatchOnPill)")
check(L.count('latchLookLater:') == 3 and 'if (gen != self.latchGen || !MSBDLightLatchIsOut(&_ll)) return;' in L and 'case MSBDLatchKeep: [self latchLookLater:gen]; break;' in L,
      "L7 the looks run only while latched (from the latch, then after each Keep): nothing at rest")
end = method(L, '- (void)latchEnd:(NSString *)why now:(BOOL)now pick:(NSInteger)pick {')
check(before(end, 'space.userInteractionEnabled = NO; space.owner = nil;', '[self closeRunning:pick]') and 'self.latchGen++;' in end and 'gLightLatchLive = NO;' in end
      and before(end, 'self.outer = nil;', '[outer removeFromSuperview];'),
      "L8 a latch's end stops its looks and the touch gate, and its pill takes no touch while it closes (animated, or at once)")
snd = method(M, '__attribute__((noinline)) static void DMLightMagnifySendEvent(id self, SEL _cmd, UIEvent *event) {')
note = method(L, '__attribute__((noinline)) static void DMLightLatchTouchNote(UIEvent *event) {')
check('if (gLightLatchLive && event.type == UIEventTypeTouches) DMLightLatchTouchNote(event);' in snd and 't.phase == UITouchPhaseBegan && t.type != UITouchTypeIndirect' in note
      and 'if (!m) { gLightLatchLive = NO; return; }' in note and 'DMLightMagnifyWatchTouches();' in method(L, '- (void)latchStart:(NSString *)how {'),
      "L9 a touch elsewhere is seen by SpringBoard's pass-through after one plain load, only while a set is latched (its hook made at the latch too)")
check('target lightsHoldLatch piece ' in R and '\nfile MacStatusBarCore ^LightLatch\\.h$ lightsHoldLatch' in R
      and 'static int DMLightLatchSkipped(void) { static int s = -1; if (s < 0) s = MSBDCrashSkipped("lightsHoldLatch"); return s; }' in L,
      "L10 the crash map: the hold's section is the piece lightsHoldLatch, which its code reads (the guard turns the hold off alone)")
stores = re.findall(r'CFPreferencesSet|NSUserDefaults|writeToFile|fopen\(|notify_post|setObject:forKey:', H + L)
check(not stores, "L11 nothing of the hold is stored: a respring starts every set at rest" + (' -- found ' + ', '.join(stores) if stores else ''))
tap, hov, hil = method(L, '- (void)latchTapped:(UILongPressGestureRecognizer *)g {'), method(L, '- (void)latchHovered:(UIHoverGestureRecognizer *)g {'), method(L, '- (void)latchHighlight:(CGPoint)p {')
check('NSInteger pick = MSBDLightLatchTapPick(&_ll, &L, p.x, p.y);' in tap and 'NSInteger pick = MSBDLightLatchTapPick(&_ll, &L, p.x, p.y);' in hil
      and 'MSBDLightMag L = self.drawn;' in tap and 'MSBDLightMag L = self.drawn;' in hil
      and 'layoutAt:' not in tap + hov + hil and 'moveTo:' not in tap + hov + hil,
      "L12 a latched pill picks on what is drawn: nothing moves under the finger or the pointer between its touch and its lift")
check('#if MSBD_LIGHT_LATCH_SHIPPED\n    DM_FEATURE_MARK("lights-hold-latch");\n#endif' in L, "L13 the release feature marker, under the hold switch")
opn = method(M, '- (void)openAt:(CGPoint)p {')
check(before(opn, '[self pointerRest:NO why:@"a finger"]; }', '[self latchDropFor:@"a new press on the lights"];') and 'self.pressFirst = touched;' in opn
      and 'CGPoint fp = p;' in opn,
      "L14 a new pill on a set drops its latched one at once; the light first under the press noted; the pill opens where its press is")
sta = method(L, '- (void)latchStart:(NSString *)how {')
check('[self layoutAt:0 finger:NO]' in sta and before(sta, 'space.owner = self;', 'space.userInteractionEnabled = YES;')
      and 'if (other && other != self) [other latchEnd:' in sta,
      "L15 the latch: every light the same size (the magnifier's look, no finger), one set at a time, its space owned before it takes touches")
check(before(prs, 'MSBDLightLatchBegin(&_ll, MSBDLatchByFinger,', 'MSBDLightLatchTapStays(&_ll, gLightTapStays && !UIAccessibilityIsVoiceOverRunning() && !UIAccessibilityIsSwitchControlRunning());')
      and 'MSBDLightLatchTapStays' not in L and before(prs, 'MSBDLightLatchLiftedAt(&_ll, at.x, at.y);', '[self latchStart:') and 'MSBDLightLatchTapAt(&_ll, p.x, p.y, CACurrentMediaTime());' in tap,
      "L16 Tap to Enlarge: the finger's press alone asks the switch (never the pointer's, not with VoiceOver or Switch Control); the lift's place is kept for a quick second tap")
clo = method(M, '- (void)closeRunning:(NSInteger)pick {')
drw, rst = method(M, '- (void)pointerDraw:'), method(M, '- (void)pointerRest:(BOOL)animated why:(NSString *)why {')
check('MSBAnimateSpring(kMSBDSpringArrive,' in opn and 'MSBAnimateSpring(kMSBDSpringLetGo,' in clo and 'MSBAnimateSpring(kMSBDSpringPlace,' in L and 'MSBAnimateSpring(kMSBDSpringArrive,' in drw
      and 'MSBAnimateSpring(kMSBDSpringLetGo,' in rst and 'usingSpringWithDamping' not in M + L,
      "L17 the lights grow and go back with the shared springs (common/MotionSprings.h), under a finger, a pointer and the external display's cursor")
W, P, I = rd('statusbar/macstatusbarprefs/Resources/Windows.plist'), rd('statusbar/macstatusbarprefs/MSBRootListController.m'), rd('statusbar/MSBDCoreInit.x')
m = re.search(r'@"tapEnlargesTrafficLights": TX\(@"(Tap to Enlarge: [^"]+)"\),', P)
row = re.search(r'<dict>(?:(?!<dict>).)*<string>tapEnlargesTrafficLights</string>.*?</dict>', W, re.S)
check(m and m.group(1) + '</string>' in W and row and '<string>Tap to Enlarge</string>' in row.group(0) and '<true/>' in row.group(0) and W.find('<string>magnifyTrafficLights</string>') < row.start()
      and 'BOOL stays = YES;' in I and 'gLightTapStays = stays;' in I and 'static BOOL gLightTapStays = YES;' in M
      and '[self msb_updateTapEnlargeRow:NO];' in P and 'isEqual:@"magnifyTrafficLights"]) { [self msb_updateTapEnlargeRow:YES]; return; }' in P,
      "L18 Settings: Tap to Enlarge under Magnify Traffic Lights, on unless switched off, its sentence the same in the footer and in the code, greyed while Magnify is off")
onp, tdn = method(L, '- (BOOL)latchOnPill:(UITouch *)touch {'), method(L, '- (void)latchTakeDown {')
check('[space.window addGestureRecognizer:tap];' in sta and '[space.window addGestureRecognizer:hover];' in sta and '[space addGestureRecognizer:' not in L
      and 'touch.window != space.window' in onp and '!MSBDLightLatchIsOut(&_ll)' in onp and 'return MSBDLightLatchOnPill(&L, p.x, p.y) != 0;' in onp
      and 'MSBDLightLatchTouch(&_ll, [self latchSeesOnPill:t],' in method(L, '- (void)latchTouch:(UITouch *)t {') and 't.view' not in L
      and 'else if ([self latchOnPill:touch]) why = @"the big lights take it";' in shd,
      "L19 a tap on the big lights is taken by its place on the lights' window, never by the view UIKit finds there (Stage Manager's window finds only its own), and the small lights under them leave it")
check('[tap.view removeGestureRecognizer:tap];' in tdn and '[hover.view removeGestureRecognizer:hover];' in tdn and before(end, '[self latchTakeDown];', 'if (!self.outer) return;')
      and before(sta, '[self latchTakeDown];', '[space.window addGestureRecognizer:tap];'),
      "L20 the big lights' press and hover come off the window with every end of the latch")
see = method(L, '- (BOOL)latchSeesOnPill:(UITouch *)touch {')
check('isEqualToString:@"_UISystemGestureWindow"]) return [self latchOnPill:touch];' in see and 'w == space.window' in see and 'scr != space.window.screen) return NO;' in see
      and 'fromCoordinateSpace:scr.coordinateSpace];' in see and 'return MSBDLightLatchOnPill(&L, p.x, p.y) != 0;' in see
      and 't.type != UITouchTypeIndirect) [m latchTouch:t];' in L,
      "L21 a touch's first copy, in the system gestures' window over everything, counts by its place: on the big lights it is not a touch elsewhere; every copy of a touch is looked at")
lth = method(L, '- (BOOL)latchTakesHover:(UIHoverGestureRecognizer *)g over:(BOOL)over at:(CGPoint)p {')
check('if ([m latchTakesHover:g over:over at:p]) return NO;' in M and '    if (!MSBDLightLatchIsOut(&_ll)) return NO;' in lth and 'if (!over && !self.latchHovering && g.state == UIGestureRecognizerStateEnded && !MSBDLightLatchOnPill(&L, p.x, p.y)' in lth,
      "L22 while the lights are big the pointer over the small ones under them changes nothing, but its leaving in one quick step puts a set it made back")
clo = method(M, '- (void)closeRunning:(NSInteger)pick {')
nac = clo[:clo.find('} else if (outer) {')]
check('animations:^{ pill.alpha = 0.0; }' in nac and 'outer.layer.shadowOpacity = 0;' in nac and before(nac, 'animateWithDuration:0.16 delay:0 ', 'animateWithDuration:0.02 delay:0.22 ')
      and before(nac, 'animateWithDuration:0.02 delay:0.22 ', 'animateWithDuration:kMSBDFadeTime delay:0.26 options:keep animations:^{ outer.alpha = 0.0; }') and nac.count('alpha = 0.0') == 2,
      "L23 on the way back only the glass fades at first; the big lights stay whole until the window's own are whole under them: never dim")
drw = method(M, '- (void)pointerDraw:(NSArray<NSNumber *> *)t over:(NSTimeInterval)duration curve:(UIViewAnimationOptions)curve {')
check('MSBDLightMag L = [self latchWholePixels:[self layoutAt:0 finger:NO]];' in sta and 'L = MSBDLightLatchSnap(L, sc.scale,' in L and before(drw, 'DMLightSymbolSharp(dots[i], t[i].doubleValue > 1.0);', 'void (^sizes)(void) = ^{')
      and 'configurationWithPointSize:roundf(self.base * 1.2)' not in M and 'DMLightSymbolInto(sym, CGSizeMake(most, most), most,' in M,
      "L24 every symbol is drawn for the size it is shown at (the pointer's grown light, the finger's pill, the big lights), the big lights on whole pixels")
check('dot.layer.allowsEdgeAntialiasing = YES;' in method(rd('statusbar/MSBDWindowChrome.x'), 'static UIView *DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) {') and 'd.layer.allowsEdgeAntialiasing = YES;' in M,
      "L25 a light is round at every size: its edges are smoothed where they fall between pixels (the pointer, a small card, the way there and back)")
check('glyph.alpha = self.pick < 0 ? (MSBDLightLatchIsOut(&_ll) ? 1.0 : 0.55) : ' in method(M, '- (void)applyLayout:(MSBDLightMag)L {'),
      "L26 the big lights that stay show their symbols as dark as under the pointer")
opn = method(M, '- (void)openAt:(CGPoint)p {')
check(before(opn, 'shade.fromValue = @0; ', 'shade.fillMode = kCAFillModeBackwards;') and before(opn, '[self collapse:self.outer pill:self.pill big:self.bigDots];', '[self.outer.layer addAnimation:shade forKey:@"msbdShade"];')
      and '[outer.layer addAnimation:shade forKey:@"msbdShade"];' in clo,
      "L27 the shadow fades in once the glass has nearly its size, and goes with the glass")
bad = [w for ok, w in res if not ok]
for ok, w in res: print(('PASS  ' if ok else 'FAIL  ') + w)
sys.exit(1 if bad else 0)
PY
[ $rc -eq 0 ] && echo "PASS  test-lightlatch" || echo "FAIL  test-lightlatch"
exit $rc
