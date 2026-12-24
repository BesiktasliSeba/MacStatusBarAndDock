#!/bin/bash
# test-ext15scale.sh: the size of the iPadOS 15 desktop on an external display (common/TVDesktopScale.h: Larger Text ... More Space). The header's own
# functions run on the Mac (test-ext15scale.c), then the places that must use them are looked at, then made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
H=../common/TVDesktopScale.h; E=../statusbar/Ext15Desktop.m; M=../statusbar/MSBDDisplayRegistry.m; P=../statusbar/macstatusbarprefs/MSBDisplaysController.m
one() { clang -Wall -Wextra -Wno-unused-function -Wno-unused-parameter -Werror -I"$1" -o "$1/t" test-ext15scale.c -lm 2> "$1/cc.txt" || { cat "$1/cc.txt"; return 99; }; "$1/t"; }
mkdir "$W/real"; cp "$H" "$W/real/"; one "$W/real"; rc=$?
site() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
site "a desktop takes its size when it is built, and loses it with it" "grep -qF 'gTVBuiltSize = ext.bounds.size; gTVTurn = XTurnWanted();' $E && grep -qF 'gTVRoot = root; XTVPointsTake();' $E && grep -qF 'gTVBuiltSize = CGSizeZero; gTVTurn = 0; gTVPoints = 0;' $E"
site "a size chosen while it is up builds it again" "grep -qF 'if (!gFollowingMode && XTVPointsStale())' $E && grep -qF '&& !XTVPointsStale() && gTVTurn == XTurnWanted()) return NO;' $E"
site "a full-screen-only app has a scale of its own" "grep -qF 'double sc = fs ? MSBDTVFullAppScale(XTVLong()) : MAX(1, scale);' $E && grep -qF 'a.k = sc;' $E"
site "a kept place says for which size, and is converted" "grep -qF 'gTVRememberedPoints[bundle] = @(round(gTVRoot.bounds.size.width / XTVScale()));' $E && grep -qF 'if (turned || MSBDTVFrameConvert(' $E"
site "... and ends above the Dock" "grep -A3 -F 'if (turned || MSBDTVFrameConvert(' $E | grep -qF 'MSBDTVFrameAboveDock(&y, &h, CGRectGetMinY(XTVDesktopArea()) / b.size.height, CGRectGetMaxY(XTVDesktopArea()) / b.size.height);'"
site "the pointer's motion does not depend on the size" "[ \$(grep -c 'CGFloat k = XPointerGain()' $E) -ge 2 ] && grep -qE 'CGPointMake\((accum|gPressMoved)\.x \* toDesktop, (accum|gPressMoved)\.y \* toDesktop\)' $E"
site "the Display menu and Settings use one set of sizes and words" "grep -q 'MSBDTVTurnedTitle(' $M && grep -q 'MSBDTVSizeOffered(' $P && grep -qF 'Larger Text' $P && grep -qF 'More Space' $P && grep -qF 'Larger Text (' $H && grep -qF 'More Space (' $H"
arrow() {   # the display's arrow is the iPad's: the same seven corners
  python3 -I - "$1" ../statusbar/macpointer/MacPointer.x <<'PY'
import re, sys
num = lambda t: [float(v) for v in re.findall(r'-?\d+(?:\.\d+)?', t)]
s = open(sys.argv[1]).read(); m = re.search(r'x\[7\] = \{([^}]*)\}, y\[7\] = \{([^}]*)\};', s)
p = open(sys.argv[2]).read(); q = re.search(r'CGPoint pts\[\] = \{(.*?)\};', p)
ok = bool(m and q) and [v for xy in zip(num(m.group(1)), num(m.group(2))) for v in xy] == num(q.group(1)) and len(num(q.group(1))) == 14
sys.exit(0 if ok else 1)
PY
}
site "the display's arrow has the corners of the iPad's" "arrow ../common/MacPointerShape.h"
perl -pe 's/13\.3, 19\.6/13.3, 18.6/' ../common/MacPointerShape.h > "$W/arrow.h"
site "caught: an arrow with one corner off" "! cmp -s ../common/MacPointerShape.h '$W/arrow.h' && ! arrow '$W/arrow.h'"
echo "-- made-to-fail copies (each must fail)"
mtf() {
  local d="$W/m$((++k))"; mkdir -p "$d"; perl -0777 -pe "$2" "$H" > "$d/TVDesktopScale.h"
  cmp -s "$d/TVDesktopScale.h" "$H" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  one "$d" > "$d/out" 2>&1; local r=$?
  if [ $r = 99 ]; then echo "FAIL  made-to-fail copy \"$1\": did not build"; rc=1; elif [ $r = 0 ]; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
k=0
mtf "the old rule: twice the size on every big display" 's/return px >= 2560 \? 2560 : px >= 1 \? px : 0;/return px > 2000 ? px \/ 2 : px;/'
mtf "more points than pixels" 's/return px >= points - 0\.5;/return px > 0;/'
mtf "1.5 drawn at 1" 's/double d = ceil\(scale - 0\.01\);/double d = floor(scale);/'
mtf "the pointer slower with more space" 's/(MSBDTVPointerGain\(double px\) \{ return )px > 2000 \? 2 : 1;/${1}1;/'
mtf "fractions of a pixel at 1.33" 's/ step \*= 3;/ step *= 1;/'
mtf "windows shrink to their old points" 's/fmax\(\*w \* r, fmin\(\*w, newW\)\)/*w * r/'
mtf "a converted window hangs over the edge" 's/fmin\(1 - nw, cx - nw \/ 2\)/cx - nw \/ 2/'
mtf "an old place counts as the size now" 's/    if \(from < 1\) from = px \/ MSBDTVFullAppScale\(px\);\n//'
mtf "a tall window's end lies under the Dock" 's/    \*h = fmin\(\*h, end - top\); \*y = fmax\(top, end - \*h\);\n//'
mtf "a window as tall as it was goes under the menu bar" 's/\*h = fmin\(\*h, end - top\); \*y = fmax\(top, end - \*h\);/*y = end - *h;/'
[ $rc = 0 ] && echo "test-ext15scale.sh: all pass" || echo "test-ext15scale.sh: FAILED"
exit $rc
