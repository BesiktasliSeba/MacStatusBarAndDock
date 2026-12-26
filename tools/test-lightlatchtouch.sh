#!/bin/bash
# test-lightlatchtouch.sh: a touch on the big traffic lights played the way SpringBoard gets it (453): first in the system gestures' window over
# everything, then in the window it is for. The methods as built, cut out of statusbar/MSBDWindowChrome.x, run with stand-ins for UIKit
# (test-lightlatchtouch.m: P1-P16), then copies with one piece taken back, each of which must fail.
# MSBD_TEST_WINDOWCHROME: another copy of statusbar/MSBDWindowChrome.x, run alone (the code before the fix: the failure reproduced here).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-latchtouch.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
rc=0
run() {   # run <copy of MSBDWindowChrome.x> <new folder>: cut, build, run (99: it does not build)
  mkdir -p "$2"
  python3 -I - "$1" "$2" <<'PY' || return 98
import sys
t = open(sys.argv[1], encoding='utf-8').read(); out = sys.argv[2]
def cut(head, need=True):
    i = t.find('\n' + head)
    if i < 0:
        if need: sys.exit('not found: ' + head)
        return ''
    line = t[i + 1:t.find('\n', i + 1)]
    return line + '\n' if line.count('{') == line.count('}') else t[i + 1:t.find('\n}', i) + 2] + '\n'   # (a one-line one, or to its closing brace)
m = ['- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {', '- (BOOL)latchShouldReceive:(UIGestureRecognizer *)g touch:(UITouch *)touch {', '- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {',
     '- (BOOL)latchOnPill:(UITouch *)touch {', '- (void)latchHighlight:(CGPoint)p {', '- (void)latchTapped:(UILongPressGestureRecognizer *)g {', '- (void)latchTouch:(UITouch *)t {']
g = ''.join(cut(h) for h in m)
g += cut('- (void)latchTakeDown {') + (cut('- (void)dealloc {', False) if '\n- (void)dealloc {' in t else '')   # (dealloc: not there before the fix, then P11 and P12 fail)
g += cut('- (BOOL)latchSeesOnPill:(UITouch *)touch {', False) or '- (BOOL)latchSeesOnPill:(UITouch *)touch { return [self latchOnPill:touch]; }\n'
tv = cut('static BOOL DMLightsOnTV(UIView *c) {', False)
open(out + '/lightlatchtouch-tv.h', 'w', encoding='utf-8').write(tv)
open(out + '/lightlatchtouch-gen.h', 'w', encoding='utf-8').write(g)
f = 'static void DMLightLatchTouchNote(UIEvent *event);\n' + cut('static void (*o_DMLightMagnifySendEvent)(id, SEL, UIEvent *);')
f += cut('__attribute__((noinline)) static void DMLightLatchTouchNote(UIEvent *event) {') + cut('__attribute__((noinline)) static void DMLightMagnifySendEvent(id self, SEL _cmd, UIEvent *event) {')
open(out + '/lightlatchtouch-fn.h', 'w', encoding='utf-8').write(f)
PY
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-objc-method-access -Wno-deprecated-declarations -I "$2" -I . -framework Foundation -framework CoreGraphics -framework QuartzCore \
    -o "$2/t" test-lightlatchtouch.m 2> "$2/cc.txt" || return 99
  "$2/t" > "$2/out.txt" 2>&1
}
C=${MSBD_TEST_WINDOWCHROME:-../statusbar/MSBDWindowChrome.x}
echo "== the methods as built ($C)"
run "$C" "$W/a"; s=$?
[ "$s" -lt 90 ] || head -30 "$W/a/cc.txt"
cat "$W/a/out.txt" 2>/dev/null
[ "$s" -eq 0 ] || { echo "FAIL  the touch run ($s)"; rc=1; }
if [ "$(grep -cE '^ +(press|hold|tap)\.allowedTouchTypes = @\[@\(UITouchTypeDirect\), @\(UITouchTypePencil\)' "$C")" = 3 ]; then echo "PASS  P20 the lights' three presses take the Pencil (693)"; else echo "FAIL  P20 a press of the lights does not take the Pencil: on the big ones it does nothing at all"; rc=1; fi
[ -n "${MSBD_TEST_WINDOWCHROME:-}" ] && exit "$rc"
echo "== made to fail: one piece taken back, each must fail"
k=0
mtf() {   # mtf <name> <old> <new>
  k=$((k + 1)); mkdir -p "$W/m$k"
  python3 -I - "$C" "$W/m$k/c.x" "$2" "$3" <<'PY' || { echo "FAIL  made-to-fail '$1': its text is not there once"; rc=1; return; }
import sys
t = open(sys.argv[1], encoding='utf-8').read()
if t.count(sys.argv[3]) != 1: sys.exit(3)
open(sys.argv[2], 'w', encoding='utf-8').write(t.replace(sys.argv[3], sys.argv[4]))
PY
  run "$W/m$k/c.x" "$W/m$k/r"; local s=$?
  if [ "$s" -eq 1 ]; then echo "PASS  made-to-fail '$1' caught: $(grep -m1 '^FAIL' "$W/m$k/r/out.txt" | cut -c7-90)"; else echo "FAIL  made-to-fail '$1' not caught ($s)"; head -5 "$W/m$k/r/cc.txt"; rc=1; fi
}
mtf "Mut1 the first copy counts as a touch elsewhere" 'MSBDLightLatchTouch(&_ll, [self latchSeesOnPill:t],' 'MSBDLightLatchTouch(&_ll, [self latchOnPill:t],'
mtf "Mut2 only the first touch of an event looked at" 't.type != UITouchTypeIndirect) [m latchTouch:t];' 't.type != UITouchTypeIndirect) { [m latchTouch:t]; break; }'
mtf "Mut3 a copy in any window counts by its place" '|| ![NSStringFromClass([w class]) isEqualToString:@"_UISystemGestureWindow"]) return [self latchOnPill:touch];' ') return [self latchOnPill:touch];'
mtf "Mut4 another display's touches too" 'if (!scr || scr != space.window.screen) return NO;' 'if (!scr) return NO;'
mtf "Mut5 the touch's place read in its own window's coordinates" '[space convertPoint:[w convertPoint:[touch locationInView:nil] toCoordinateSpace:scr.coordinateSpace] fromCoordinateSpace:scr.coordinateSpace]' '[touch locationInView:nil]'
mtf "Mut6 the small lights under the big ones take the tap" 'else if ([self latchOnPill:touch]) why = @"the big lights take it";' 'else if (0) why = @"";'
mtf "Mut7 the pill's own press refuses" 'if (g != self.latchPress) return [self latchOnPill:touch];' 'if (g != self.latchPress) return NO;'
mtf "Mut8 the big lights' press stays on the window when they go" '    [self latchTakeDown];   // (dealloc: ' '    //'
mtf "Mut9 the big lights stay drawn when their view goes" '    [_outer removeFromSuperview]; [_space removeFromSuperview];' '    '
mtf "Mut10 a click of the display's cursor makes the lights big first" 'why = @"the display'"'"'s cursor: the light'"'"'s own click";' '{}'
mtf "Mut11 ... and holds them with Magnify off" 'if (DMLightsOnTV(self.container)) return NO;' ''
mtf "Mut12 a finger opens a second pill beside the pointer's (up to 1.9.5.2)" 'else if (self.outer && !MSBDLightLatchIsOut(&_ll)) why = @"a pill is out";' ''
mtf "Mut13 the pointer's hold opens a second pill beside a finger's (up to 1.9.5.2)" 'if (g == self.latchPress && self.outer) return NO;' ''
mtf "Mut14 the Pencil gets no big lights" 'touch.type != UITouchTypeDirect && touch.type != UITouchTypePencil' 'touch.type != UITouchTypeDirect'
[ "$rc" -eq 0 ] && echo "PASS: test-lightlatchtouch" || echo "FAILED: test-lightlatchtouch"
exit "$rc"
