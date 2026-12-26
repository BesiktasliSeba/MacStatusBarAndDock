#!/bin/bash
# test-tvturn.sh: Rotation of an extended display on iPadOS 16 to 18, what it does over time (test-tvturn.m: the real statusbar/TVTurn.h on stand-ins of
# SpringBoard): nothing at all before a display is turned; through black; the question, 15 s, Keep and Revert; a pulled cable; the first size after a
# reconnect and after a respring. Then made-to-fail copies: each must fail. The runs wait for real, so they go side by side.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); P=com.besiktasliseba.msbdtest.tvturn.$$; bad=0
trap 'for f in "$HOME/Library/Preferences/$P".*.plist; do [ -f "$f" ] && { defaults delete "$(basename "$f" .plist)" >/dev/null 2>&1; rm -f "$f"; }; done; rm -rf "${W:?}"' EXIT
mkdir -p "$W/inc/UIKit"; echo '#import <Foundation/Foundation.h>' > "$W/inc/UIKit/UIKit.h"
stage() { mkdir -p "$W/$1/common" "$W/$1/statusbar" "$W/$1/tools"; cp ../common/*.h "$W/$1/common/"; cp ../statusbar/DisplayPrefs.h ../statusbar/MirrorTurn.h ../statusbar/TVTurn.h "$W/$1/statusbar/"; cp test-tvturn.m "$W/$1/tools/"; }
build() { clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -framework Foundation -framework CoreGraphics -I"$W/inc" -DDEBUG=0 -DMSBD_TV_ROTATION=0 -DMSBD_TV_TURN=1 -DMSBD_DISP_DOMAIN="\"$P.$1\"" \
  -DMSBD_DISP_MSB_DOMAIN="\"$P.$1.msb\"" -DMSBD_DISP_DOCK_DOMAIN="\"$P.$1.dock\"" -DMSBD_GUARD_RECENT="\"$W/recent-$1\"" $(words $1) -o "$W/$1/t" "$W/$1/tools/test-tvturn.m" > "$W/$1/cc" 2>&1; }
words() { local n; for n in PLAN PAD HAND HOST HERE RUN LIVE; do printf ' -DMSBD_TURN_%s="%s.%s.%s"' $n "$P" $1 $n; done; }   # (a note's name is one for the whole Mac)
run() { "$W/$1/t" > "$W/$1/out" 2>&1; local a=$?; "$W/$1/t" respring >> "$W/$1/out" 2>&1; local b=$?; "$W/$1/t" refused >> "$W/$1/out" 2>&1; local c=$?; echo $((a + b + c)) > "$W/$1/rc"; }
N=(); T=()
mtf() { local d=m${#N[@]}; N+=("$1"); stage $d; python3 -I -c 'import sys; p,a,b=sys.argv[1:4]; s=open(p).read(); assert s.count(a)>=1, "place not found"; open(p,"w").write(s.replace(a,b))' "$W/$d/statusbar/TVTurn.h" "$2" "$3" || { echo "FAIL  '$1' changed nothing"; bad=1; }; }
stage real
mtf "the turn kept when it is chosen, not when it is answered" 'gDMTurnTry = display; gDMTurnTryWas = kept;' 'MSBDDispStoreWrite(display, "disp", MSBD_TV_TURN_KEY, @(want), NO, nil); gDMTurnTry = display; gDMTurnTryWas = kept;'
mtf "no answer keeps the new turn" 'DMTVTurnEnd(NO, why);' 'DMTVTurnEnd(YES, why);'
mtf "the cable's new id not known again before there is a screen" 'return n == 1 ? one : k;' 'return n == 99 ? one : k;'
mtf "nothing hooked at the start (the first size after a respring lies)" 'if (gDMTurnTable) DMTVTurnHooks();' ''
mtf "a trial and a request from before SpringBoard's start taken up again" 'if (drop || ![v isKindOfClass' 'if (![v isKindOfClass'
mtf "not through black" 'if (!black) { turn(); return; }' '{ turn(); return; }'
mtf "the root windows not turned" 'if (!CGAffineTransformEqualToTransform(have, want))' 'if (0)'
mtf "iPadOS's own arrangement left in reach" 'offset += 10000;' ''
mtf "the shift worked out for the size iPadOS asked for last" '*native = ((CGRect (*)(id, SEL))[cfg methodForSelector:n])(cfg, n);' '*native = MSBDTVUpright(gDMTurnTook) ? CGRectMake(0, 0, 1080, 1920) : CGRectMake(0, 0, 1920, 1080);'
mtf "the window for the edge gestures left as it was made" 'w.frame = s.bounds;' '(void)0;'
mtf "the way over closed without the pointer's part" 'if (t && gDMTurnHere) offset' 'if (t) offset'
mtf "the pointer's end not noticed" 'if (gDMTurnHere == (pid_t)pid) {' 'if (0) {'
mtf "the program wanted while the iPad is locked" 'gDMTurnWay && !DMTVTurnLocked()' 'gDMTurnWay'
mtf "a TV of the same make not asked about" 'if (like && c &&' 'if (0 && like && c &&'
mtf "no answer forgets what was kept" 'gDMTurnNot = gDMTurnAsked; gDMTurnAsked = nil;' 'gDMTurnNot = nil;'
mtf "asked again and again while nobody answers" 'int k = [d isEqualToString:gDMTurnNot] ? 0 : DMTVTurnKept(d);' 'int k = DMTVTurnKept(d);'
mtf "a display nobody answered for is never asked again" '![DMTVTurnDisplay() isEqualToString:gDMTurnNot]) gDMTurnNot = nil;' '0) gDMTurnNot = nil;'
mtf "its rotation cannot be chosen by hand" 'asked = not || (trying' 'asked = (trying'
mtf "Standard chosen for it forgotten" 'if (not && !trying) {' 'if (0) {'
mtf "black again at every later note" 'if (!c || DMTVTurnOfConfig(cfg) == took) again = 0;' 'if (!c || DMTVTurnOfConfig(cfg) == took || again == 3) again = 0;'
mtf "the 15 s go on while the iPad is locked" 'if (gDMTurnAsked && DMTVTurnLocked())' 'if (0)'
mtf "a choice in the middle of a change lost" 'if (gDMTurnGoing) { dispatch_after' 'if (gDMTurnGoing) return; if (0) { dispatch_after'
mtf "a choice while the display is dark taken at once (its change's end finds another turn and drops it)" 'if (gDMTurnGoing) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1' 'if (0) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1'
mtf "of two choices in the dark the first counts" 'if (n != gDMTurnChoice) return;' 'static unsigned first; if (gDMTurnGoing) { if (first && first != n) return; first = n; } else if (first == n) first = 0; else if (first) return;'
mtf "a window that missed the change left so" 'if (c && took) DMTVTurnRootWindows();' ''
mtf "the words of a SpringBoard that crashed left standing" 'for (int i = 0; i < 2; i++) { int t = 0;' 'for (int i = 2; i < 2; i++) { int t = 0;'
mtf "hooks from the start on for everybody" 'if (gDMTurnTable) DMTVTurnHooks();' 'DMTVTurnHooks();'
mtf "only the sizes worked out again, the desktop left as it lay" '#define MSBD_TV_TURN_UPDATE 2 ' '#define MSBD_TV_TURN_UPDATE 1 '
mtf "the picture back before the desktop is laid out" 'if (left > 0 && !DMTVTurnLaid())' 'if (0)'
mtf "windows only as large as on a lying display" 'pad ? room : DMTVTurnRoom(room), native, o, dock, bar, full, noStrip, noDock, pad);' 'room, native, o, dock, bar, full, noStrip, noDock, pad);'
mtf "the same on iPadOS 18" 'pad ? room : DMTVTurnRoom(room), native, o, dock, bar, full, noStrip, noDock, pad, lays' 'room, native, o, dock, bar, full, noStrip, noDock, pad, lays'
mtf "a window's frame worked out for a lying display" 'role, layout, DMTVTurnRoom(room)' 'role, layout, room'
mtf "the same on iPadOS 17 and 18" 'return DMTVTurnRoom(o_DMTurnBounds(self, _cmd, scene, o));' 'return o_DMTurnBounds(self, _cmd, scene, o);'
mtf "any lying room exchanged, the iPad's own too" '&& MSBDTVRoomLies(t, s.bounds.size.width, s.bounds.size.height, r.size.width, r.size.height)) return' ') return'
mtf "Display Settings off, the turn stays" 'return gDMDispLayerOn ? MSBDTVTurnOf(' 'return YES ? MSBDTVTurnOf('
mtf "only the first of iPadOS's two controllers asked (the one for an app's own picture)" 'for (id c in DMTVTurnControllers()) ((void' 'id c = DMTVTurnController(NULL); ((void'
mtf "the question asked about a picture that did not turn" 'if (then && gDMTurnTry && (!DMTVTurnController(NULL) || !DMTVTurnTaken()))' 'if (0)'
mtf "the question asked about a display that was unplugged in the dark (691)" '(!DMTVTurnController(NULL) || !DMTVTurnTaken())' '(DMTVTurnController(NULL) && !DMTVTurnTaken())'
mtf "black once more for a display that stands right" 'if (!then && DMTVTurnTaken()) return;' ''
mtf "a turn that was not taken deletes the kept one" 'DMTVTurnUnsaid(@"the display did not take it")' '({ gDMTurnAsked = gDMTurnTry; MSBDDispStoreWrite(gDMTurnTry, "disp", MSBD_TV_TURN_KEY, nil, NO, nil); DMTVTurnUnsaid(@"x"); })'
mtf "a scene made anew shows the desktop half laid out" 'w.alpha = 1; w.hidden = NO; dispatch_after(' 'dispatch_after('
mtf "laid out while the screen still lies" '(b.width == b.height || (b.height > b.width) == MSBDTVUpright(took)) && ' ''
mtf "an iPad as large as the TV gets the TV's room" ' || CGSizeEqualToSize(r.size, [UIScreen mainScreen].bounds.size)) return r;' ') return r;'
mtf "the black window back without its scene" 'black.windowScene ? black : nil' 'black'
mtf "the question comes over the Lock Screen, at first (681) and again" 'DMKeepCardMayShow()' 'YES'
mtf "a question that waits for the unlock looks on in the dark" 'if (gDMTurnAsked) MSBDCoreGateTimer(gDMTurnTimer);' ''
all="real"; for i in "${!N[@]}"; do all="$all m$i"; done
k=0; for d in $all; do build $d & k=$((k + 1)); [ $((k % 4)) = 0 ] && wait; done; wait   # (four at a time: a compiler takes 60 MB)
for d in $all; do [ -x "$W/$d/t" ] && run $d & done; wait
[ -x "$W/real/t" ] || { cat "$W/real/cc"; echo "FAIL  the test did not build"; exit 1; }
cat "$W/real/out"; [ "$(cat "$W/real/rc")" = 0 ] && [ "$(grep -c '^PASS' "$W/real/out")" = 46 ] || { echo "FAIL  the real code"; bad=1; }
for i in "${!N[@]}"; do
  [ -x "$W/m$i/t" ] || { head -5 "$W/m$i/cc"; echo "FAIL  '${N[$i]}' did not build"; bad=1; continue; }
  if grep -q '^FAIL' "$W/m$i/out"; then echo "PASS  made to fail: ${N[$i]} ($(grep -m1 '^FAIL' "$W/m$i/out" | cut -c7-90))"; else echo "FAIL  not noticed: ${N[$i]}"; bad=1; fi
done
[ $bad = 0 ] && echo "PASS  test-tvturn" || echo "FAIL  test-tvturn"; exit $bad
