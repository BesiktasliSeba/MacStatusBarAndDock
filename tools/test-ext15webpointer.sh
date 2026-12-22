#!/bin/bash
# test-ext15webpointer.sh: the pointer over a web page on an external display (iPadOS 15, appbridge/AppBridge.x), and the scale of that display's traits.
#   A web page takes a press for the pointer's only in the touch that hovered over it before. Without that the page knows no pointer: no hover, no mouse.
# The code between its two headings is cut out of AppBridge.x (E15WP_A: another copy) and run on the Mac against stand-ins (test-ext15webpointer.m);
# then the site checks; then made-to-fail copies, each must fail (E15WP_NO_MTF=1: none).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
A0=${E15WP_A:-../appbridge/AppBridge.x}; E0=${E15WP_E:-../statusbar/Ext15Desktop.m}
fn() { awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"; }
run() {   # $1 AppBridge.x, $2 dir: builds and runs the cut-out code
  mkdir -p "$2"
  awk '/^\/\/ ---- The pointer over a web page ----/ { f = 1 } /^\/\/ ---- Scrolling on the TV/ { f = 0 } f { print }' "$1" > "$2/one-wp.inc"
  fn "$1" 'static BOOL MABTVTraitsStale(' >> "$2/one-wp.inc"
  [ "$(wc -l < "$2/one-wp.inc")" -gt 40 ] || { echo "FAIL  the code was not found"; return 99; }
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror=implicit-function-declaration -I"$2" -framework Foundation -framework CoreGraphics -o "$2/t" test-ext15webpointer.m 2> "$2/cc.txt" \
    || { cat "$2/cc.txt"; echo "FAIL  the code did not build"; return 99; }
  "$2/t"
}
sites() {   # $1 AppBridge.x, $2 Ext15Desktop.m, $3 quiet: the number of site checks that fail
  local A=$1 E=$2 q=$3 n=0 B
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  has() { grep -qF -- "$1" <<< "$B"; }
  B=$(fn "$A" 'static void MABSendTVTouchRaw(CGPoint p, UITouchPhase phase) {')
  has 't = gMABHoverTouch ?: [[UITouch alloc] init];' && has 'MABHoverAt(w, hit, [w convertPoint:p fromCoordinateSpace:w.windowScene.coordinateSpace]);' && has '_clearGestureRecognizers' \
    && has '{ gMABTVTouch = nil; if (gMABHoverGone) MABHoverLeave(); }' && ok "a press takes the touch that hovers, without the last press's recognizers, and its end tells a page it was left" || no "a press does not come in the touch that hovers"
  B=$(fn "$A" 'static uint32_t MABTextUnder(CGPoint scenePoint, void (^later)(uint32_t value), BOOL *isLater) {')
  has '    MABHoverAt(w, hit, wp);' && has 'if (!w || !hit) { MABHoverLeave(); return 0; }' && ok "every question about text moves the pointer on the page too" || no "a page does not hear where the pointer is"
  has '_pointerInteraction:regionForRequest:defaultRegion:completion:' && has 'if (req && [d respondsToSelector:ask]) {' && has 'if (!said) { said = YES; later(v); }' && has '^{ once(0); }' && ok "a web page is asked the way that answers later, and one answer comes in any case" || no "a web page's text gives no beam, or an answer is lost"
  B=$(fn "$A" 'static NSArray<NSNumber *> *MABTVRouted(')
  has 'case MSBDABTVLeft: MABHoverLeave(); break;' && has 'return isLater ? nil : ' && ok "the app hears that the pointer left; a late answer is not answered twice" || no "the app does not hear that the pointer left"
  B=$(fn "$A" 'static void MABExt15Start(void) {'); has 'if (!gMABTVDesktop) { MABHoverLeave(); return; }' && ok "the display goes: the page's recognizer is free for the iPad's own pointer" || no "a page keeps our touch when the display goes"
  B=$(fn "$E" 'static void XHoverOver(NSString *bundle) {')
  has 'if (was && ![was isEqualToString:bundle]) XSendToApp(was, MSBDABChanTVTouch, MSBDABDropWord(0, 0, MSBDABTVLeft), nil);' && ok "SpringBoard tells the app the cursor was over that it is gone" || no "SpringBoard does not say that the cursor left"
  B=$(fn "$E" 'static void XTextHoverQuery(CGPoint p, BOOL trailing) {'); has 'XHoverOver(nil);' && has 'XHoverOver(bundle);' && ok "also from one app to the next" || no "from one app to the next nothing is said"
  B=$(fn "$E" 'static void XLeaveTV(double xFraction) {'); has 'XHoverOver(nil);' && ok "and when the pointer goes back to the iPad" || no "not when the pointer goes back to the iPad"
  B=$(fn "$E" 'static void XTVBack(NSString *bundle) {')
  [ -n "$(awk '/XHoverOver\(nil\);/ { a = NR } /XUpdateScene\(a\.scene/ && a { print "y"; exit }' <<< "$B")" ] && ok "a window that goes to the iPad hears it before its scene goes" || no "a window goes to the iPad with the page still hovered"
  B=$(fn "$A" 'static void MABTVScreensFollowStyle(void) {'); has 'MABTVTraitsStale(o != nil, o.displayScale, s.scale)' && grep -qF '@[UIScreenDidConnectNotification, UIScreenModeDidChangeNotification,' "$A" \
    && ok "the traits are looked at again when the display's resolution changes, the scale with them" || no "an app keeps the old scale after a change of resolution"
  return $n
}
r=0
run "$A0" "$W/real" || r=1
sites "$A0" "$E0" "" || r=1
if [ -z "$E15WP_NO_MTF" ]; then
  i=0
  mtf() {   # (three copies at a time; each says its line into a file of its own)
    i=$((i + 1)); one "$i" "$@" > "$W/say$i" & [ $((i % 3)) = 0 ] && wait
  }
  one() {   # $1 number, $2 what, $3 A|E, $4 perl edit: the copy must differ, build, and fail
    local i=$1 r=0; shift; local a="$W/A$i.x" e="$W/E$i.m" src; cp "$A0" "$a"; cp "$E0" "$e"; [ "$2" = A ] && src=$a || src=$e
    perl -0pi -e "$3" "$src"
    if cmp -s "$src" "$([ "$2" = A ] && echo "$A0" || echo "$E0")"; then echo "FAIL  made to fail: the change did not apply: $1"; r=1; return; fi
    local out; out=$(run "$a" "$W/m$i" 2>&1); local c=$?
    [ $c = 99 ] && { echo "FAIL  made to fail: the copy does not build: $1"; r=1; return; }
    if [ $c = 0 ] && sites "$a" "$e" q; then echo "FAIL  made to fail, not caught: $1"; r=1; else echo "PASS  caught: $1"; fi
  }
  mtf "a press is always a new touch" A 's/t = gMABHoverTouch \?: \[\[UITouch alloc\] init\];/t = [[UITouch alloc] init];/'
  mtf "the hover's event is a plain one" A 's/NSClassFromString\(@"UIHoverEvent"\) alloc\]/NSClassFromString(@"UIEvent") alloc]/; s/(\@"_init"\)\);\n    gMABHoverTouch)/$1/; s/NSSelectorFromString\(@"_init"\)/NSSelectorFromString(@"init")/'
  mtf "the touch is not looked at again" A 's/ && \(\(id \(\*\)\(id, SEL\)\)objc_msgSend\)\(g, NSSelectorFromString\(@"mouseTouch"\)\) == gMABHoverTouch;/;/'
  mtf "the page hears a hover while the button is down" A 's/if \(gMABTVTouch\) return;   \/\/ \(the button is down/if (0) return;   \/\/ (the button is down/'
  mtf "leaving with the button down takes the press away" A 's/if \(gMABHoverTouch && gMABHoverTouch == gMABTVTouch\) \{ gMABHoverGone = YES; return; \}//'
  mtf "the page is not told that the pointer is gone" A 's/if \(MABHoverHolds\(gMABHoverIn\)\) MABHoverSay\(@"_hoverExited/if (0) MABHoverSay(@"_hoverExited/'
  mtf "a page that wants touches gets the pointer" A 's/return g\.enabled \? g : nil;/return g;/'
  mtf "a touch of another window is kept" A 's/ \|\| gMABHoverTouch\.window != w\)/)/'
  mtf "a web page is asked like any view" A 's/if \(req && \[d respondsToSelector:ask\]\)/if (0)/'
  mtf "the wrong scale stays" A 's/ && scale != screenScale\)\)/ && 0))/'
  mtf "SpringBoard says nothing" E 's/    if \(was && !\[was isEqualToString:bundle\]\) XSendToApp\(was, MSBDABChanTVTouch, MSBDABDropWord\(0, 0, MSBDABTVLeft\), nil\);\n//'
  mtf "a window goes to the iPad hovered" E 's/    if \(\[gHoverBundle isEqualToString:bundle\]\) XHoverOver\(nil\);[^\n]*\n//'
  wait; for k in $(seq 1 $i); do cat "$W/say$k"; [ "$(grep -c '^PASS' "$W/say$k")" = 1 ] || r=1; done
fi
[ $r = 0 ] && echo "ALL PASS" || echo "FAILED"
exit $r
