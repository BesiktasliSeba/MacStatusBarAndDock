#!/bin/bash
# test-tvdragjump.sh: after a drag on an external display (iPadOS 15) the pointer stays where the hand took it; it went on by the whole length of the drag once more.
# The shield's real hoverWork: and press:phase: get the events of a drag, in each order iPadOS may tell them (test-tvdragjump.m). DJ_E: another Ext15Desktop.m.
# Then copies with one part taken out: each must fail.
cd "$(dirname "$0")" || exit 1
E=${DJ_E:-../statusbar/Ext15Desktop.m}; W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
fn() { awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"; }
build() {   # $1 Ext15Desktop.m, $2 dir
  mkdir -p "$2"; : > "$2/pure.inc"; : > "$2/methods.inc"; local f
  for f in 'static CGPoint gShieldLast, gShieldStep;' 'static double gEdgePush = 40, gEdgeWindow = 0.3;' 'typedef struct { double level, last, hardSince; } XEdgePush;' 'static XEdgePush XEdgePushStep(' \
           'static BOOL XEdgePushExits(' 'static XEdgePush gTVPush; static double gEdgeGap = 0.1;' 'static double gEdgeDwell = 0.3;' 'static BOOL XRecentreWarps(' 'static CGPoint XDragStep(' \
           'static BOOL XRecentreNearOn(' 'static BOOL XRecentreNear(' 'enum { XPressNone = 0' 'typedef struct { BOOL down, begun, drags; } XPress;' 'static int XPressStep(' 'static XPress gPress;'; do
    fn "$1" "$f" > "$2/one"; [ -s "$2/one" ] || { echo "FAIL  not found in $1: $f"; return 1; }; cat "$2/one" >> "$2/pure.inc"
  done
  fn "$1" 'static CGPoint gPressDown, gPressUp;' >> "$2/pure.inc"; fn "$1" 'static CGPoint XHoverStart(' >> "$2/pure.inc"   # (not there before the repair)
  for f in '- (void)hoverWork:' '- (void)press:(UITouch *)t phase:(int)phase {'; do
    fn "$1" "$f" > "$2/one"; [ -s "$2/one" ] || { echo "FAIL  not found in $1: $f"; return 1; }; cat "$2/one" >> "$2/methods.inc"
  done
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -I"$2" -framework Foundation -framework QuartzCore -framework CoreGraphics -o "$2/t" test-tvdragjump.m 2> "$2/cc" || { grep -A2 "error\|Undefined" "$2/cc" | head; return 1; }
}
bad=0
build "$E" "$W/new" || { echo "FAIL  the shield's code did not build"; exit 1; }
"$W/new/t" || bad=1
if [ -z "${DJ_NO_MTF:-}" ]; then
  mtf() {   # name, sed expression
    sed -E "$2" "$E" > "$W/m.m"; cmp -s "$E" "$W/m.m" && { echo "FAIL  copy '$1' changed nothing"; bad=1; return; }
    build "$W/m.m" "$W/m" > /dev/null || { echo "FAIL  copy '$1' did not build"; bad=1; return; }
    "$W/m/t" > "$W/out"; local n=$?; if [ "$n" -gt 0 ]; then echo "ok    $1: $n row(s) fail"; else echo "FAIL  copy '$1' passes"; bad=1; fi
  }
  mtf "the press does not tell the hover its place" 's/gShieldLast = gPressUp = L;/gPressUp = L;/'
  mtf "a hover's old place is believed"             's/gShieldLast = XHoverStart\(.*\);$/gShieldLast = L;/'
fi
[ $bad = 0 ] && echo "PASS  test-tvdragjump" || echo "FAIL  test-tvdragjump"
exit $bad
