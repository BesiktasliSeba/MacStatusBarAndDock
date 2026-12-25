#!/bin/bash
# FEATURE: windows
# test-tilezone.sh -- the rule of a window dragged to the screen's edge (common/TileZoneRule.h, FB05 part B) built and run (test-tilezone.c): the edges, the
# corners and the menu bar for a finger and a pointer on five desktops, and a tiled window dragged away. Broken copies of the rule must FAIL, each at the check meant for it.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-tilezone.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
if ! xcrun clang -std=c11 -Wall -Wextra -Werror -I ../common -o "$W/t" test-tilezone.c 2>"$W/cc"; then cat "$W/cc"; echo "FAIL  test-tilezone.c does not build"; exit 1; fi
"$W/t" > "$W/out" || fails=1
cat "$W/out"
n=0
broken() {   # what, sed expression, the check that must fail
    n=$((n + 1)); local d="$W/b$n"; mkdir -p "$d"
    sed "$2" ../common/TileZoneRule.h > "$d/TileZoneRule.h"
    if cmp -s ../common/TileZoneRule.h "$d/TileZoneRule.h"; then echo "FAIL  made-to-fail: $1: the line it changes is gone"; fails=1; return; fi
    cp test-tilezone.c "$d/"
    if ! xcrun clang -std=c11 -w -I "$d" -o "$d/t" "$d/test-tilezone.c" 2>"$d/cc"; then cat "$d/cc"; echo "FAIL  made-to-fail: $1: does not build"; fails=1; return; fi
    if "$d/t" > "$d/out"; then echo "FAIL  made-to-fail: $1: NOT caught"; fails=1
    elif grep -q "^FAIL .*$3" "$d/out"; then echo "PASS  made-to-fail: $1"
    else echo "FAIL  made-to-fail: $1: caught, but not by \"$3\""; head -3 "$d/out"; fails=1; fi
}
broken "the bottom edge is a zone" 's/^    return kMSBDTileNone;$/    return y >= d->height - reach ? kMSBDTileFill : kMSBDTileNone;/' "the bottom edge is never a zone"
broken "the strip's side is taken from it" 's/bool left = !d->noLeft \&\& /bool left = /' "somebody else's left side"
broken "a corner is read as its half" 's/if (y < d->top + corner) return/if (0 \&\& y < d->top + corner) return/' "the top quarter"
broken "the menu bar fills with its switch off" 's/if (d->menuBar \&\& y/if (y/' "its switch off"
broken "a finger's edge for the pointer" 's/#define kMSBDTileReachPointer 2.0/#define kMSBDTileReachPointer 12.0/' "one point further"
broken "the grip slides off the bar" 's/\*newX = x - share \* sizeW/*newX = winX/' "the point stays on the bar"
[ $fails = 0 ] && echo "test-tilezone: ALL PASS" || echo "test-tilezone: SOME FAILED"
exit $fails
