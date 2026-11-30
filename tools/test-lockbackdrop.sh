#!/bin/bash
# test-lockbackdrop.sh -- Headless Mac CoreGraphics/ImageIO, ASan/UBSan, and mutation tests for MacLockBackdrop.h (1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-lockbackdrop.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/MacLockBackdrop.h
rc=0

build_and_run() {
    local R=$1 d=$2 flags=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/MacLockBackdrop.h" || return 99
    cp test-lockbackdrop.m "$d/tools/test-lockbackdrop.m" || return 99
    clang -fobjc-arc -Wall -Werror $flags -framework Foundation -framework CoreGraphics -framework ImageIO -o "$d/t" "$d/tools/test-lockbackdrop.m" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/t" "$d")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return "$st"
}

echo "-- 1. Full suite (-O2)"
build_and_run "$R0" "$W/o2" "-O2" "" || rc=1

echo "-- 2. Full suite (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$R0" "$W/san" "-O1 -g -fsanitize=address,undefined" "" || rc=1

echo "-- 3. Made-to-fail mutation copies (each must fail)"
mtf() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$R0" > "$d/MacLockBackdrop.h"
    if cmp -s "$d/MacLockBackdrop.h" "$R0"; then
        echo "FAIL  mutation unchanged: $1"; rc=1; return
    fi
    ASAN_OPTIONS=detect_leaks=0 build_and_run "$d/MacLockBackdrop.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
k=0
mtf "raising MLStillImageEmpty threshold to >= 80 (falsely rejects dark Mercury/Astronomy)" 's/if \(sum >= 12 && p\[3\] > 16\) return NO;/if (sum >= 80 && p[3] > 16) return NO;/'
mtf "omitting 8x8 luminance hash in MLBackdropKeyV3 (misses same-provider photo change)" 's/\(unsigned long long\)imgHash/(imgHash ? 0ULL : 0ULL)/'
mtf "allowing Tier 4 snapshot while screenIsOn == NO" 's/screenIsOn \? tier4 : nil/(screenIsOn ? tier4 : tier4)/'

echo "-- 4. Wiring check in MacLockScreen.x, MSBMacLockScreenController.m, and postrm"
if grep -q 'MLFetchLockStill17' ../macsettings/MacLockScreen.x && \
   grep -q 'MLProbePosterCap17IfNeeded' ../macsettings/MacLockScreen.x && \
   grep -q 'MLS_POSTER_CAP_FILE' ../statusbar/macstatusbarprefs/MSBMacLockScreenController.m && \
   grep -q 'MacStatusBarAndDock-LockPosterCap.plist' ../layout/DEBIAN/postrm; then
    echo "PASS  MacLockBackdrop wired across SpringBoard, Preferences, and postrm"
else
    echo "FAIL  missing MacLockBackdrop wiring"; rc=1
fi

[ "$rc" -eq 0 ] && echo "ALL PASS: test-lockbackdrop" || echo "FAILED: test-lockbackdrop"
exit "$rc"
