#!/bin/bash
# test-tvpointermotion.sh: what the program for the pointer of an upright display sends beside the motion of a mouse or trackpad (test-tvpointermotion.c: the real
# tvpointerhelper/main.c on the Mac's own IOKit events; nothing is sent anywhere). Then made-to-fail copies: each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT; bad=0; N=()
stage() { mkdir -p "$W/$1/common" "$W/$1/tvpointerhelper" "$W/$1/tools"; cp ../common/*.h "$W/$1/common/"; cp ../tvpointerhelper/main.c "$W/$1/tvpointerhelper/"; cp test-tvpointermotion.c "$W/$1/tools/"; }
run() { clang -Wall -Wno-unused-function -DDEBUG=0 -framework CoreFoundation -framework IOKit -o "$W/$1/t" "$W/$1/tools/test-tvpointermotion.c" > "$W/$1/cc" 2>&1 && "$W/$1/t" > "$W/$1/out" 2>&1; echo $? > "$W/$1/rc"; }
mtf() { local d=m${#N[@]}; N+=("$1"); stage $d; python3 -I -c 'import sys; p,a,b=sys.argv[1:4]; s=open(p).read(); assert s.count(a)>=1, "place not found"; open(p,"w").write(s.replace(a,b))' "$W/$d/tvpointerhelper/main.c" "$2" "$3" || { echo "FAIL  '$1' changed nothing"; bad=1; }; }
stage real
mtf "the mouse's own event held back" 'atomic_store(&gSince, 0); return false;' 'atomic_store(&gSince, 0); return true;'
mtf "the whole turned motion sent beside the mouse's own" 'MSBDTVMotionBeside(turn, d)' 'MSBDTVMotionToPanel(turn, d)'
mtf "the value with the pointer's speed forgotten" 'if (c) { IOHIDEventAppendEvent(b, c, 0); CFRelease(c); }' 'if (c) CFRelease(c);'
mtf "sent in nobody's name" 'IOHIDEventSetSenderID(b, IOHIDEventGetSenderID(e));' ''
mtf "clicks and the wheel sent a second time" 'IOHIDEventGetType(k) == POINTER ? Beside(k, t, at) : NULL' 'IOHIDEventGetType(k) == POINTER ? Beside(k, t, at) : (IOHIDEventRef)CFRetain(k)'
mtf "its own event taken for the mouse's" 'if (MSBDTurnOwnIs(&gOwn, at)) return 0;' ''
mtf "an event given back twice turned twice" 'if (MSBDTurnOwnIs(&gOwn, at)) return 0;' 'if (MSBDTurnOwnIs(&gOwn, at)) { for (int i = 0; i < 16; i++) if (gOwn.own[i] == at) gOwn.own[i] = 0; return 0; }'
mtf "its own events turned again when they come back as new ones" 'if (MSBDTurnOwnRound(&gOwn, hand)) End("its own events come back as new ones");' '(void)hand;'
mtf "a keyboard with a mouse in it not noticed" 'CFSTR("DeviceUsage"))))) return 1;' 'CFSTR("DeviceUsage"))))) return 0;'
mtf "every mouse with keys ends it" 'if (MSBDTurnUseIsMouse(Of(page), Of(use)) || !pairs' 'if (!pairs'
mtf "a place taken for a motion" ' || (IOHIDEventGetEventFlags(e) & 1)' ''
mtf "turned on the iPad too" 'if (!gTurn) {' 'if (!gTurn) gTurn = 1; if (0) {'
mtf "nothing waits for a picture" 'if (wait) {' 'if (0) {'
run real & for i in "${!N[@]}"; do run m$i & done; wait
[ -x "$W/real/t" ] || { cat "$W/real/cc"; echo "FAIL  the test did not build"; exit 1; }
cat "$W/real/out"; [ "$(cat "$W/real/rc")" = 0 ] && [ "$(grep -c '^PASS' "$W/real/out")" = 12 ] || { echo "FAIL  the real code"; bad=1; }
for i in "${!N[@]}"; do
  [ -x "$W/m$i/t" ] || { head -5 "$W/m$i/cc"; echo "FAIL  '${N[$i]}' did not build"; bad=1; continue; }
  [ "$(grep -c '^PASS\|^FAIL' "$W/m$i/out")" = 12 ] || echo "FAIL  the program ended in the middle of the rows" >> "$W/m$i/out"   # (it ends by itself with 0)
  if grep -q '^FAIL' "$W/m$i/out"; then echo "PASS  made to fail: ${N[$i]} ($(grep -m1 '^FAIL' "$W/m$i/out" | cut -c7-90))"; else echo "FAIL  not noticed: ${N[$i]}"; bad=1; fi
done
[ $bad = 0 ] && echo "PASS  test-tvpointermotion" || echo "FAIL  test-tvpointermotion"; exit $bad
