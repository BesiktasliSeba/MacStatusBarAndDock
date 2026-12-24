#!/bin/bash
# test-tvrotation.sh: an external display that stands upright (common/TVRotation.h). The rule must pass every row; today's code, handed an upright display,
# must fail every row it is asked; and copies of the rule with one thing broken must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT; bad=0; H=../common/TVRotation.h
build() { clang -O1 -Wall -Wextra -Werror -Wno-gnu-statement-expression $2 -I"$1" -I../common -o "$1/t" test-tvrotation.c; }
mkdir "$W/new"; cp "$H" "$W/new/"; build "$W/new" || exit 1
"$W/new/t" new || bad=1
echo "-- today's code, upright (each must fail)"; "$W/new/t" today > "$W/today"; cat "$W/today"; grep -q '^PASS' "$W/today" && bad=1
echo "-- made-to-fail copies"
mtf() { mkdir -p "$W/m"; sed -E "$2" "$H" > "$W/m/TVRotation.h"; cmp -s "$H" "$W/m/TVRotation.h" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  build "$W/m" -Wno-unused-parameter 2> "$W/cc" || { echo "FAIL  '$1' did not build"; bad=1; return; }
  "$W/m/t" new > "$W/m/o"; n=$?; [ $n -gt 0 ] && echo "ok    $1: $n row(s) fail" || { echo "FAIL  '$1' passes"; bad=1; }; }
mtf "90 and 270 the other way round"  's/turn == 1\) \{ m\.a = 0; m\.b = s; m\.c = -s/turn == 1) { m.a = 0; m.b = -s; m.c = s/'
mtf "upside down not turned"          's/else if \(turn == 2\) \{ q\.x = w - x; q\.y = h - y; \}//'
mtf "size counted along the short side" 's/w > h \? w : h; \}/w > h ? h : w; }/'
mtf "the way back not turned"         's/if \(turn == 1\) \{ p\.x = q\.y; p\.y = w - q\.x; \}/if (turn == 1) { p.x = q.y; p.y = q.x; }/'
mtf "the pointer's speed by the width" 's/MSBDTVPointerGain\(MSBDTVLong\(w, h\)\)/MSBDTVPointerGain(MSBDTVUpright(turn) ? h : w)/'
mtf "a turned window keeps its share, not its size" 's/nw = fmin\(\*w \* dh \/ dw, 0\.98\), nh = fmin\(\*h \* dw \/ dh, 0\.92\)/nw = *w, nh = *h/'
mtf "never goes back by itself"       's/ \|\| !\(secs < MSBD_TV_TURN_SECONDS\)//'
mtf "a pulled display keeps the try"  's/ \|\| !connected//'
mtf "the size not exchanged"          's/if \(!MSBDTVUpright\(turn\)\) return;/return;/'
mtf "the picture's middle not moved"  's/m\.tx = px \+ pw \/ 2 - mx; m\.ty = py \+ ph \/ 2 - my;/m.tx = 0 * (px + pw + mx); m.ty = 0 * (py + ph + my);/'
mtf "the motion turned the other way" 's/if \(turn == 1\) \{ q\.x = -d\.y; q\.y = d\.x; \}/if (turn == 1) { q.x = d.y; q.y = -d.x; }/'
mtf "the page shows a trial for ever" 's/ \&\& age < MSBD_TV_TURN_SECONDS \+ 3//'
mtf "any lying room taken for the display's" 's/&& a > -1 && a < 1 && b > -1 && b < 1;/\&\& a > -9999 \&\& b > -9999;/'
mtf "a damaged turn is used"          's/stored >= 1 && stored <= 3 \? \(int\)stored : 0/(int)stored/'
[ $bad = 0 ] && echo "PASS  test-tvrotation" || echo "FAIL  test-tvrotation"; exit $bad
