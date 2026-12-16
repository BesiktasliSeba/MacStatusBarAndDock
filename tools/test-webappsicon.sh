#!/bin/bash
# test-webappsicon.sh -- the Web Apps row's icon (common/WebAppsIcon.h, 1.9.0 291e ADD 1): drawn on the Mac by the same code as the Settings row,
# checked for Apple's tile style (rounded indigo-blue tile, white globe line work, the Dock bar, the same in light and dark); made to fail with a
# white disc for the globe and with no Dock bar. Optional: $1 = where to write the preview PNG.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-webappsicon.XXXXXX")
trap 'rm -rf "$W"' EXIT
rc=0
build() { xcrun clang -fobjc-arc -Wall -Werror -Wno-deprecated-declarations -framework Foundation -framework CoreGraphics -framework ImageIO -framework CoreServices -o "$1" "$2"; }
build "$W/t" test-webappsicon.m || exit 1
"$W/t" ${1:+"$1"} || rc=1
mtf() {   # $1 name, $2 perl substitution on WebAppsIcon.h
  rm -rf "$W/m"; mkdir -p "$W/m/common" "$W/m/tools"
  perl -0777 -pe "$2" ../common/WebAppsIcon.h > "$W/m/common/WebAppsIcon.h"
  cp test-webappsicon.m "$W/m/tools/"
  if cmp -s "$W/m/common/WebAppsIcon.h" ../common/WebAppsIcon.h; then echo "FAIL  made-to-fail ($1): the copy did not change"; rc=1
  elif build "$W/m/t" "$W/m/tools/test-webappsicon.m" && ! "$W/m/t" > /dev/null; then echo "PASS  made-to-fail ($1): caught"
  else echo "FAIL  made-to-fail ($1): not caught"; rc=1; fi
}
mtf "a white disc for the globe" 's/CGContextStrokeEllipseInRect\(ctx, CGRectMake\(cx - r, cy - r, 2 \* r, 2 \* r\)\);   \/\/ the outline/CGContextSetRGBFillColor(ctx, 1, 1, 1, 1); CGContextFillEllipseInRect(ctx, CGRectMake(cx - r, cy - r, 2 * r, 2 * r));/'
mtf "no Dock bar" 's/    CGContextFillPath\(ctx\);\n    CGPathRelease\(dock\);/    CGContextBeginPath(ctx);\n    CGPathRelease(dock);/'
mtf "a square tile" 's/6\.5 \* k, 6\.5 \* k, NULL\)/0, 0, NULL)/'
[ "$rc" -eq 0 ] && echo "ALL PASS: test-webappsicon" || echo "FAILED: test-webappsicon"
exit "$rc"
