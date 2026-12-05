#!/bin/bash
# test-lockfloatorder.sh -- C11, ASan/UBSan, mutation, and wiring tests for common/MacLockFloatOrder.h (1.8.9.5).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-lockfloat.XXXXXX")
trap 'rm -rf "$W"' EXIT
H0=../common/MacLockFloatOrder.h
X=../macsettings/MacLockScreen.x
rc=0

build_and_run() {
    local H=$1 out=$2 flags=$3 q=$4
    mkdir -p "$(dirname "$out")"
    xcrun clang -std=c11 -Wall -Werror -Wpedantic $flags -DLOCKFLOAT_HEADER="\"$H\"" test-lockfloatorder.c -o "$out" 2>"$out.cc" || {
        [ -n "$q" ] || cat "$out.cc"
        return 99
    }
    local txt
    txt=$("$out")
    local st=$?
    [ -n "$q" ] || echo "$txt"
    return "$st"
}

echo "-- 1. Full suite (-O2)"
build_and_run "$H0" "$W/o2/t" "-O2" "" || rc=1

echo "-- 2. Full suite (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$H0" "$W/san/t" "-O1 -g -fsanitize=address,undefined" "" || rc=1

echo "-- 3. Made-to-fail mutation copies (each must fail)"
mtf() {
    local name=$1 expr=$2
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$expr" "$H0" > "$d/MacLockFloatOrder.h"
    if cmp -s "$d/MacLockFloatOrder.h" "$H0"; then
        echo "FAIL  mutation unchanged: $name"; rc=1; return
    fi
    ASAN_OPTIONS=detect_leaks=0 build_and_run "$d/MacLockFloatOrder.h" "$d/t" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then
        echo "PASS  caught: $name"
    else
        echo "FAIL  not caught ($st): $name"; rc=1
    fi
}
k=0
mtf "passing CoverSheet's unhide through instead of holding true on warm wake" \
    's/\*outPassHidden = true;/\*outPassHidden = requestedHidden;/'
mtf "forgetting to update sbHidden when CoverSheet unhides under our hold" \
    's/st->sbHidden = requestedHidden;/(void)requestedHidden;/'
mtf "skipping re-hide when pm became false under an existing hold" \
    's/if \(!pmCurrentlyHidden\) \{/if (false && !pmCurrentlyHidden) {/'
mtf "missing inOurSet re-entrancy bypass" \
    's/if \(!st \|\| dismissing \|\| st->inOurSet \|\| !st->oursHidden\)/if (!st || dismissing || !st->oursHidden)/'
mtf "claiming hold during CoverSheet dismissal" \
    's/if \(!st \|\| dismissing\) return false;/if (!st) return false; (void)dismissing;/'
mtf "overwriting SpringBoard's false with true at give-back" \
    's/pmCurrentlyHidden && !was/pmCurrentlyHidden || was/'

echo "-- 4. Source wiring checks"
if grep -q 'MLFloatWantHide' "$X" && \
   grep -q 'MLFloatOnSBSet' "$X" && \
   grep -q 'MLFloatGiveBack' "$X" && \
   grep -q 'ML_TYPES_OK(MLFloatWatch)) %init(MLFloatWatch);' "$X" && \
   [ "$(grep -c 'setWallpaperFloatingLayerHidden:' hooktypes-ipados.txt)" -eq 3 ]; then
    echo "PASS  MacLockFloatOrder wired across MacLockScreen.x and hooktypes-ipados.txt"
else
    echo "FAIL  missing MacLockFloatOrder wiring"; rc=1
fi

[ "$rc" -eq 0 ] && echo "ALL PASS: test-lockfloatorder" || echo "FAILED: test-lockfloatorder"
exit "$rc"
