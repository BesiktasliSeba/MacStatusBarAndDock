#!/bin/bash
# test-optperficon.sh -- the Optimize Performance icon (common/OptPerfIcon.h, 1.8.9.2): drawn on the Mac by the same code as the Settings row,
# checked for a graphite tile with a red accent and no blue; made to fail with a blue tile. Optional: $1 = where to write the preview PNG.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-optperficon.XXXXXX")
trap 'rm -rf "$W"' EXIT
rc=0
build() { xcrun clang -fobjc-arc -Wall -Werror -Wno-deprecated-declarations -framework Foundation -framework CoreGraphics -framework ImageIO -framework CoreServices -o "$1" "$2"; }
build "$W/t" test-optperficon.m || exit 1
"$W/t" ${1:+"$1"} || rc=1
# made to fail: the old teal-blue tile must be caught
mkdir -p "$W/m/common" "$W/m/tools"
perl -0777 -pe 's/0\.596, 0\.604, 0\.639, 1\.0,/0.188, 0.690, 0.780, 1.0,/; s/0\.369, 0\.376, 0\.408, 1\.0 \}/0.188, 0.690, 0.780, 1.0 }/' ../common/OptPerfIcon.h > "$W/m/common/OptPerfIcon.h"
cp test-optperficon.m "$W/m/tools/"
if cmp -s "$W/m/common/OptPerfIcon.h" ../common/OptPerfIcon.h; then echo "FAIL  mutation unchanged"; rc=1
elif build "$W/m/t" "$W/m/tools/test-optperficon.m" && ! "$W/m/t" >/dev/null; then echo "PASS  caught: a teal-blue tile (made to fail)"
else echo "FAIL  not caught: a teal-blue tile"; rc=1; fi
[ "$rc" -eq 0 ] && echo "ALL PASS: test-optperficon" || echo "FAILED: test-optperficon"
exit "$rc"
