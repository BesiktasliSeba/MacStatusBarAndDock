#!/bin/bash
# FEATURE: finder-native
# test-nativeturn.sh -- Mac logic, ASan/UBSan, made-to-fail copies and wiring checks for common/NativeTurn.h (1.8.9.5, GitHub #22: Pin Window
# turned Finder's and the Trash's windows sideways on iPadOS 16). Each native windows' layer's container must undo THAT layer's own lie.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-nativeturn.XXXXXX")
trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
awk '/^\/\/ ==== SECTION: WindowPin\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: WindowPin\.h ====$/{exit} f{print}' "$W/m07view.x" > "$W/WindowPin.h"   # (Wave 2 M07: WindowPin.h is folded into MSBDWindowCore.x)
R0=../common/NativeTurn.h
rc=0

build_and_run() {
    local R=$1 d=$2 flags=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/NativeTurn.h" || return 99
    cp test-nativeturn.c "$d/tools/test-nativeturn.c" || return 99
    cc -std=c11 -Wall -Wextra -Werror $flags -o "$d/t" "$d/tools/test-nativeturn.c" -lm 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out st
    out=$("$d/t"); st=$?
    if [ -n "$q" ]; then :; else echo "$out"; fi
    return "$st"
}

echo "-- 1. Full suite (-O2)"
build_and_run "$R0" "$W/o2" "-O2" "" || rc=1

echo "-- 2. Full suite (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$R0" "$W/san" "-O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all" "" || rc=1

echo "-- 3. Made-to-fail copies of NativeTurn.h (each must fail)"
k=0
mtf() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$R0" > "$d/NativeTurn.h"
    if cmp -s "$d/NativeTurn.h" "$R0"; then echo "FAIL  mutation unchanged: $1"; rc=1; return; fi
    build_and_run "$d/NativeTurn.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
mtf "the turn's sign flipped (the container turned the same way as the window instead of back)" 's/r\.angle = -q \* M_PI_2;/r.angle = q * M_PI_2;/'
mtf "a turned container kept the window's own shape (portrait content in landscape)" 's/r\.bw = scrW; r\.bh = scrH;/r.bw = winW; r.bh = winH;/'
mtf "pivot at the screen's centre, not the window's own (DMMenuHost's 128 pt offset of 2026-09-23)" 's/\{ 0\.0, winW, winH, winW \/ 2\.0, winH \/ 2\.0 \}/{ 0.0, winW, winH, scrW \/ 2.0, scrH \/ 2.0 }/'
mtf "a half turn read as no turn (upside down after 3 <-> 4)" 's/if \(fabs\(q\) < 0\.5\) return r;/if (fabs(fabs(q) - 1.0) > 0.5) return r;/'
mtf "a window not on the screen read as turned (no 50 pt guard)" 's/hypot\(dx, dy\) <= 50\.0/hypot(dx, dy) < 0.0/'

echo "-- 4. Wiring checks (each pinned/native layer's container from ITS OWN layer; the 3 <-> 4 flip re-measured)"
NW=../statusbar/MSBDNativeWindowFinder.m WP="$W/WindowPin.h" SB=../statusbar/StatusBar.x IR=../statusbar/MSBDInputRouter.x
wire_native_own() {   # NativeWindow.h: both containers turned by DMNativeTurnRotator from their own layer, through NativeTurn.h
    grep -qF 'DMNativeTurnRotator(gNativePinnedLayer, gNativePinnedRotator, &gDMNativePinnedScrollTurn,' "$1" &&
    grep -qF 'DMNativeTurnRotator(gNativeLayer, gNativeRotator, &gDMNativeScrollTurn,' "$1" &&
    grep -qF 'MSBDNativeRotator g = MSBDNativeRotatorFor(win.width, win.height, screen.width, screen.height, o.x, o.y, x.x, x.y);' "$1" &&
    [ "$(grep -c 'DMNativeTurnRotator(gNativeLayer, gNativePinnedRotator\|gNativePinnedRotator.transform = t\b' "$1")" = 0 ]
}
wire_pin_no_copy() {   # WindowPin.h: the pinned container is never given the native container's turn or size; it is measured after showing
    ! grep -q 'gNativePinnedRotator\.\(transform\|bounds\) = gNativeRotator\.' "$1" &&
    awk 'index($0, "static void DMWindowPinSyncNative(") {f=1} f && /pl\.hidden = NO/ {s=1} f && s && /DMNativeUpdateRotation\(\);/ {ok=1} END {exit ok ? 0 : 1}' "$1"
}
wire_scroll_own() {   # MSBDInputRouter.x: a trackpad scroll sent to the pinned layer is turned by the pinned layer's own turn
    grep -qF 'else if (w && w == gNativePinnedLayer) to = atomic_load(&gDMNativePinnedScrollTurn);' "$1" &&
    grep -qE '#import "(../common/NativeTurn|MSBDNativeWindowFinder)\.h"' "$1"
}
wire_flip() {   # StatusBar.x DMNativeTick: the layers are laid out again when the orientation changes at the same screen size
    grep -qF 'if (!CGSizeEqualToSize(now, last) || orientationNow != lastOrientation) {' "$1" &&
    grep -qF 'long orientationNow = DMRealInterfaceOrientation();' "$1"
}
site() { if "$2" "$3"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
site "NativeWindow.h: each layer's container turned from that layer itself (DMNativeTurnRotator + NativeTurn.h)" wire_native_own "$NW"
site "WindowPin.h: no copy of the native container's turn/size; pinned layer measured once shown" wire_pin_no_copy "$WP"
site "MSBDInputRouter.x: the pinned layer's trackpad scroll uses its own turn" wire_scroll_own "$IR"
site "StatusBar.x: DMNativeTick re-lays the layers out on a 3 <-> 4 / upside-down flip" wire_flip "$SB"

echo "-- 5. Made-to-fail copies of the wiring (each wiring check must fail on its copy)"
wmtf() {   # wmtf <what> <check> <file> <perl>
    local d="$W/w$((++k))"; mkdir -p "$d"
    perl -0777 -pe "$4" "$3" > "$d/f"
    if cmp -s "$d/f" "$3"; then echo "FAIL  wiring mutation unchanged: $1"; rc=1; return; fi
    if "$2" "$d/f"; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
wmtf "1.8.9.4's copy of the native container's turn and size into the pinned container" wire_pin_no_copy "$WP" \
    's/            DMNativeUpdateRotation\(\);/            if (gNativeLayer && gNativeRotator) { gNativePinnedRotator.transform = CGAffineTransformIdentity; gNativePinnedRotator.bounds = gNativeRotator.bounds; gNativePinnedRotator.transform = gNativeRotator.transform; }/'
wmtf "the pinned container measured from the native layer" wire_native_own "$NW" \
    's/DMNativeTurnRotator\(gNativePinnedLayer, gNativePinnedRotator,/DMNativeTurnRotator(gNativeLayer, gNativePinnedRotator,/'
wmtf "the pinned layer's scroll turned by the native layer's turn" wire_scroll_own "$IR" \
    's/w == gNativePinnedLayer\) to = atomic_load\(&gDMNativePinnedScrollTurn\)/w == gNativePinnedLayer) to = atomic_load(\&gDMNativeScrollTurn)/'
wmtf "the flip ignored (screen size only)" wire_flip "$SB" \
    's/if \(!CGSizeEqualToSize\(now, last\) \|\| orientationNow != lastOrientation\) \{/if (!CGSizeEqualToSize(now, last)) {/'

[ "$rc" = 0 ] && echo "RESULT: PASS" || echo "RESULT: FAIL"
exit "$rc"
