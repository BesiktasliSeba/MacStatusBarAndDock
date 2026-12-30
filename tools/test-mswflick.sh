#!/bin/bash
# test-mswflick.sh: Swipe Up to Quit's rule (statusbar/MSWFlick.h) -- see test-mswflick.c.
cd "$(dirname "$0")" || exit 1
OUT="${TMPDIR:-/tmp}/test-mswflick.$$"
clang -std=c11 -O1 -Wall -Werror -o "$OUT" test-mswflick.c || exit 1
"$OUT"; rc=$?
rm -f "$OUT"
# The trackpad's quit takes continuous scrolls only (review 1.8.6, gestures: with every scroll type a mouse wheel's notches down over a thumbnail quit
# its app).
m=$(grep -c 'scroll.allowedScrollTypesMask = ' ../statusbar/MSBDMacSwitcher.m)
if [ "$m" = 1 ] && grep -q 'scroll.allowedScrollTypesMask = UIScrollTypeMaskContinuous;' ../statusbar/MSBDMacSwitcher.m; then
  echo "PASS  the two-finger swipe's pan takes continuous scrolls only (a trackpad or Magic Mouse swipe, never a mouse wheel's notches)"
else echo "FAIL  statusbar/MacSwitcher.h: the two-finger swipe's pan is not continuous-only"; rc=1; fi
# ... and the rule is given the thumbnail's highest place, kept from the swipe's beginning on.
body=$(awk '/^__attribute__\(\(noinline\)\) static void DMMSWScrollPan\(/,/^\}/' ../statusbar/MSBDMacSwitcher.m)
if echo "$body" | grep -qF 'gMSWScrollTile = t; gMSWScrollTop = 0.0;' && echo "$body" | grep -qF 'gMSWScrollTop = MIN(gMSWScrollTop, dy);' && echo "$body" | grep -qF 'MSBDMSWScrollQuits(tr.x, tr.y, MIN(gMSWScrollTop, tr.y), v.y,'; then
  echo "PASS  the two-finger swipe's rule knows the thumbnail's highest place"
else echo "FAIL  the two-finger swipe's rule is not given the thumbnail's highest place"; rc=1; fi
# The drop target is MSWFlick.h's rule, on the strip's shared layout (1.8.6 row 4c: a window let go on a desktop's name goes to that desktop).
f=../statusbar/MSBDMacSwitcher.m
body=$(awk '/^static NSInteger DMMSWDropTargetAt\(CGPoint p\) \{/,/^\}/' "$f")
if echo "$body" | grep -q 'MSBDMSWDropOnDesk(p.x, p.y, CGRectGetMinX(r), CGRectGetMinY(r), CGRectGetMaxX(r), CGRectGetMaxY(r))' && ! echo "$body" | grep -q 'DMMSWDeskAt('; then
  echo "PASS  DMMSWDropTargetAt takes a desktop by MSBDMSWDropOnDesk (its tile and its name), not the tile alone"
else echo "FAIL  $f: DMMSWDropTargetAt does not use MSBDMSWDropOnDesk for every desktop"; rc=1; fi
if echo "$body" | grep -qF 'return p.x > CGRectGetMaxX([gMSWDeskRects.lastObject CGRectValue]) + 6.0 ? kMSWDropNew : kMSWDropNone;'; then
  echo "PASS  \"+\" unchanged: the strip's end right of the last desktop's 6 pt reach"
else echo "FAIL  $f: the \"+\" target changed"; rc=1; fi
if grep -qF 'static const CGFloat kMSWStripGap = kMSBDMSWStripGap, kMSWStripLabelH = kMSBDMSWStripLabelH;' "$f" \
   && grep -qF 'dl.frame = CGRectMake(CGRectGetMinX(r) - 20, CGRectGetMaxY(r) + kMSBDMSWStripLabelTop, r.size.width + 40, labelH);' "$f" \
   && grep -qF 'return !CGRectIsNull(plus) && MSBDMSWDropOnDesk(p.x, p.y, CGRectGetMinX(plus), CGRectGetMinY(plus), CGRectGetMaxX(plus), CGRectGetMaxY(plus));' "$f" \
   && ! grep -q 'MSBDMSWFlickOverStrip' "$f" ../statusbar/MSWFlick.h; then
  echo "PASS  the strip's names, the flick's strip and the drop share MSWFlick.h's layout (gap, name height, name offset)"
else echo "FAIL  $f: the strip's layout is not MSWFlick.h's in one of the names, the flick or the drop"; rc=1; fi
grep -q 'kMSBDMSWDropReach      6.0' ../statusbar/MSWFlick.h && echo "PASS  a desktop's reach is 6 pt, as its tile's (DMMSWDeskAt)" || { echo "FAIL  MSWFlick.h: the drop reach is not 6 pt"; rc=1; }
grep -qF 'CGRectInset([gMSWDeskRects[i] CGRectValue], -6, -6)' "$f" && echo "PASS  DMMSWDeskAt (taps, hover, hold) unchanged: the tile and 6 pt" || { echo "FAIL  $f: DMMSWDeskAt changed"; rc=1; }
exit $rc
