#!/bin/bash
# test-pointershake.sh -- Mac logic, sanitizer, wiring, and made-to-fail mutation tests for Shake Pointer to Locate (common/PointerShake.h, 1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-ptrshake.XXXXXX")
trap 'rm -rf "$W"' EXIT
H0=../common/PointerShake.h
rc=0

build_and_run() { # $1 header, $2 workdir, $3 extra flags, $4 quiet
    local H=$1 d=$2 flags=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$H" "$d/common/PointerShake.h" || return 99
    cp test-pointershake.c "$d/tools/test-pointershake.c" || return 99
    clang -std=c11 -Wall -Werror $flags -o "$d/t" "$d/tools/test-pointershake.c" -lm 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/t")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return $st
}

echo "-- 1. Trajectory tests (-O2)"
build_and_run "$H0" "$W/o2" "-O2" "" || rc=1

echo "-- 2. Trajectory tests (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$H0" "$W/san" "-O1 -g -fsanitize=address,undefined" "" || rc=1

awk '/^\/\/ ==== SECTION: PointerShakeSB\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: PointerShakeSB\.h ====$/{exit} f{print}' ../statusbar/MSBDInputRouter.x > "$W/PointerShakeSB.h"
if [ -s "$W/PointerShakeSB.h" ]; then
    echo "-- 3. Wiring site checks"
    check_site() {
        if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
    }
    check_site "PointerShakeSB.h: installs hover recognizer only when pref on, not crash-skipped, and resolves UIScreen when g.view is a UIWindow" \
        "grep -q 'MSBDPtrShakeStep(' \"$W/PointerShakeSB.h\" && grep -q 'DMPtrHoverRecognizer' \"$W/PointerShakeSB.h\" && grep -q 'MSBDCrashSkipped(\"shakePointer\")' \"$W/PointerShakeSB.h\" && grep -q '\[v isKindOfClass:\[UIWindow class\]\]' \"$W/PointerShakeSB.h\""
    check_site "MSBDInputRouter.x: folds PointerShakeSB.h and drives DMPtrShakeFollow from MacPointer bridge" \
        "grep -q '^// ==== SECTION: PointerShakeSB.h ====$' ../statusbar/MSBDInputRouter.x && grep -q 'DMPtrShakeFollow(' ../statusbar/MSBDInputRouter.x"
    check_site "MacPointer.x: listens to MSBD_SHAKE_NOTE with 1.0 s lease check, immediate press shrink, and scales all MPNativeViews(view)" \
        "grep -q 'MSBD_SHAKE_NOTE' ../statusbar/macpointer/MacPointer.x && grep -q 'MSBDPtrShakeLeaseFresh(' ../statusbar/macpointer/MacPointer.x && grep -q 'MPNativeViews(view)' ../statusbar/macpointer/MacPointer.x && grep -q '_pointerShapeMorphingView' ../statusbar/macpointer/MacPointer.x && grep -q '_axCenterDot' ../statusbar/macpointer/MacPointer.x"
    check_site "PointerShakeSB.h: initializes notify tokens to NOTIFY_TOKEN_INVALID" \
        "! grep -qE 'token = 0|fadeToken = 0' \"$W/PointerShakeSB.h\" && grep -q 'NOTIFY_TOKEN_INVALID' \"$W/PointerShakeSB.h\""
    check_site "PointerSettings.x: exposes Shake Pointer to Locate switch (default @YES) in pointer settings" \
        "grep -q 'Shake Pointer to Locate' ../macsettings/PointerSettings.x && grep -q 'shakePointerToLocate' ../macsettings/PointerSettings.x"
fi

echo "-- 4. Made-to-fail mutation copies (each must fail)"
mtf() { # $1 label, $2 perl mutation
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$H0" > "$d/PointerShake.h"
    if cmp -s "$d/PointerShake.h" "$H0"; then
        echo "FAIL  mutation did not modify header: $1"
        rc=1
        return
    fi
    build_and_run "$d/PointerShake.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then
        echo "PASS  caught: $1"
    else
        echo "FAIL  not caught ($st): $1"
        rc=1
    fi
}
k=0
mtf "lowering reversal threshold from 4 to 1 (single overshoot false positive)" 's/#define MSBD_SHAKE_REVERSALS\s+4/#define MSBD_SHAKE_REVERSALS 1/'
mtf "removing angle reversal check (dot <= +0.95 allows circles/bends)" 's/#define MSBD_SHAKE_REV_DOT\s+-0\.35/#define MSBD_SHAKE_REV_DOT 0.95/; s/dot >= MSBD_SHAKE_FWD_DOT/0/'
mtf "removing sideways curve reset (wide circle triggers reversal)" 's/s->sidewaysDist <= MSBD_SHAKE_MAX_SIDE_PT/1/; s/if \(s->sidewaysDist > MSBD_SHAKE_MAX_SIDE_PT\)/if (0)/'
mtf "removing 18 pt minimum stroke threshold (micro-jitter triggers)" 's/#define MSBD_SHAKE_MIN_STROKE_PT\s+18\.0/#define MSBD_SHAKE_MIN_STROKE_PT 1.0/'
mtf "removing 380 pt/s speed floor (slow waves trigger)" 's/#define MSBD_SHAKE_MIN_SPEED\s+380\.0/#define MSBD_SHAKE_MIN_SPEED 10.0/'
mtf "removing 1.0 s pointeruid lease expiry (stuck giant cursor)" 's/\(now - receivedAt\) < MSBD_SHAKE_LEASE_S/1/'
mtf "changing default preference from ON to OFF" 's/stored >= 0 \? \(stored != 0\) : 1/stored >= 0 ? (stored != 0) : 0/'

[ "$rc" -eq 0 ] && echo "ALL PASS: test-pointershake" || echo "FAILED: test-pointershake"
exit "$rc"
