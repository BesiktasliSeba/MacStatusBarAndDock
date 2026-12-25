#!/bin/bash
# FEATURE: windows
# test-genie.sh -- the Genie's rule (common/GenieRule.h, FB06 part B) built and run (test-genie.c): the funnel for windows of many sizes over a Dock at the
# bottom, the left and the right, the springs, a flight turned round on its way, how long it takes, when the Scale Effect goes instead. Broken copies
# of the rule must FAIL, each at the check meant for it.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-genie.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
if ! xcrun clang -std=c11 -Wall -Wextra -Werror -framework CoreGraphics -o "$W/t" test-genie.c 2>"$W/cc"; then cat "$W/cc"; echo "FAIL  test-genie.c does not build"; exit 1; fi
"$W/t" > "$W/out" || fails=1
cat "$W/out"
n=0
broken() {   # what, sed expression, the check that must fail
    n=$((n + 1)); local d="$W/b$n"; mkdir -p "$d/common" "$d/tools"
    cp ../common/MotionSprings.h "$d/common/"; cp test-genie.c "$d/tools/"; sed "$2" ../common/GenieRule.h > "$d/common/GenieRule.h"
    if cmp -s ../common/GenieRule.h "$d/common/GenieRule.h"; then echo "FAIL  made-to-fail: $1: the line it changes is gone"; fails=1; return; fi
    if ! xcrun clang -std=c11 -w -framework CoreGraphics -o "$d/t" "$d/tools/test-genie.c" 2>"$d/cc"; then cat "$d/cc"; echo "FAIL  made-to-fail: $1: does not build"; fails=1; return; fi
    if "$d/t" > "$d/out"; then echo "FAIL  made-to-fail: $1: NOT caught"; fails=1
    elif grep -q "^FAIL  .*$3" "$d/out"; then echo "PASS  made-to-fail: $1"
    else echo "FAIL  made-to-fail: $1: caught, but not by \"$3\""; head -3 "$d/out"; fails=1; fi
}
broken "no funnel, the window only slides and shrinks" 's/double in = b->pinch \* MSBDGenieSmooth(a \/ g->near0)/double in = b->pinch/' "a funnel after"
broken "the rows may fold over each other" 's/if (a < before) a = before;/if (0 \&\& a < before) a = before;/' "a row folds over"
broken "the far edge leaves first" 's/kMSBDGenieSpreadIn \* (1.0 - u)/kMSBDGenieSpreadIn * u/' "leaves first"
broken "the way back without a bounce" 's/kMSBDSpringGenieIn : kMSBDSpringLand/kMSBDSpringGenieIn : kMSBDSpringCalm/' "one small bounce"
broken "a flight turned round starts at rest" 's/n.from = MSBDGenieBeadsAt(f, t);/n.from = MSBDGenieBeadsAt(f, t); for (int r = 0; r <= kMSBDGenieRows; r++) n.from.v[r] = 0;/' "no kick"
broken "a flight turned round starts from the end" 's/n.from = MSBDGenieBeadsAt(f, t);/n.from = MSBDGenieFly(!f->in).from;/' "no jump"
broken "the picture squeezed into the icon" 's/pw = w \* s, ph = h \* s;/pw = iw, ph = ih;/' "at one scale"
broken "the shadow left behind" 's/^#define kMSBDGeniePast 40.0/#define kMSBDGeniePast 1.0e-3 +0*40.0/' "ends in its icon\|shadow\|moved"
broken "a place beside the window taken for a funnel" 's/return g->near0 >= 0.35 \* g->length \&\& g->near0 >= 60.0;/return true;/' "no funnel"
broken "an iPad that draws 45 a second taken for one that keeps up" 's/^#define kMSBDGenieFewest 54.0/#define kMSBDGenieFewest 45.0/' "50 is not"
broken "one late flight is enough" 's/^#define kMSBDGenieLateMost 2/#define kMSBDGenieLateMost 1/' "the Genie stays"
broken "off until the next start" 's/p->until = now + p->rest;/p->until = INFINITY;/' "tried again"
broken "the same busy moment counted twice" 's/if (now < p->until) return;/;/' "changes nothing"
broken "a slow iPad asked every ten minutes" 's/p->rest > 0.0 ? fmin(2.0 \* p->rest, kMSBDGenieRestsMost) : kMSBDGenieRests/kMSBDGenieRests/' "twice as long"
broken "a rest without an end" 's/fmin(2.0 \* p->rest, kMSBDGenieRestsMost)/2.0 * p->rest/' "never more than an hour"
broken "an old rest never forgotten" 's/p->late = 0; p->rest = 0.0; return;/p->late = 0; return;/' "all forgotten"
broken "the picture stays solid to the end" 's/(far - 0.93) \/ 0.07/(far - 0.93) \/ 1.2/' "gone at the end\|how long\|it ends where"
broken "the picture fades far above the Dock" 's/(far - 0.93) \/ 0.07/(far - 0.80) \/ 0.12/' "solid until it is nearly in"
broken "it creeps into the icon" 's/^#define kMSBDGenieInto 1.06/#define kMSBDGenieInto 1.0/' "the Dock swallows it"
broken "a window that clips itself drawn with what lies past its edges" 's/g->clips = true;/g->clips = false;/' "its own outline"
broken "its corners square on the way" 's/g->round = radius > 0.0 ?/g->round = radius < 0.0 ?/' "corners 12: "
broken "a short flight called late for its first and last picture" 's/pictures + kMSBDGenieEnds </pictures </' "played twice as fast"
[ $fails = 0 ] && echo "test-genie: ALL PASS" || echo "test-genie: SOME FAILED"
exit $fails
