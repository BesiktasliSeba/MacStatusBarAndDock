#!/bin/bash
# test-windowpin.sh -- Headless Mac logic, ASan/UBSan, and made-to-fail mutation tests for WindowPin.h (1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-windowpin.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/WindowPin.h
rc=0

build_and_run() {
    local R=$1 d=$2 flags=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/WindowPin.h" || return 99
    cp test-windowpin.c "$d/tools/test-windowpin.c" || return 99
    cc -std=c11 -Wall -Wextra -Werror $flags -o "$d/t" "$d/tools/test-windowpin.c" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/t")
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
    perl -0777 -pe "$2" "$R0" > "$d/WindowPin.h"
    if cmp -s "$d/WindowPin.h" "$R0"; then
        echo "FAIL  mutation unchanged: $1"; rc=1; return
    fi
    build_and_run "$d/WindowPin.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
k=0
mtf "allowing full-screen apps to be pinned" 's/!isFullScreen/(isFullScreen >= 0)/'
mtf "tying keyboard focus to top visual window instead of last-clicked window" 's/\*outFocusedKey = inKeys\[n - 1\];/*outFocusedKey = outVisual[n - 1];/'
mtf "forgetting to reset pin rank in App Switcher (switcherEnv != 3)" 's/if \(switcherEnv != 3\) return 0;/(void)switcherEnv;/'
mtf "setting behind-camera zPosition = 5000+ in Stage Manager" 's/return 0\.0;/return 5010.0;/'
mtf "clearing pin on minimize instead of keeping pin for Dock restore" 's/if \(didCloseOrQuit \|\| didEnterFullScreen\)/if (didCloseOrQuit || didEnterFullScreen || didMinimize)/'
mtf "prefix collision unpinning com.foo.app.pro when com.foo.app closes" 's/return \(next == \x27\\0\x27 \|\| next == \x27\|\x27 \|\| next == \x27:\x27\) \? 1 : 0;/return (next != 127) ? 1 : 0;/'
mtf "stealing keyWindow/firstResponder from typing field in pinned native window (NEW-SHOULD-FIX-1)" 's/r\.hostLayerTakesKey = 1;\n        r\.keyCatcherTakesFirstResponder = 0;/r.hostLayerTakesKey = 0;\n        r.keyCatcherTakesFirstResponder = 1;/'
mtf "stealing firstResponder while modal presentedViewController is up" 's/hasPresentedModal \? 0 : 1/1; (void)hasPresentedModal/'
mtf "two pinned stages' order ignored at the parent's end (the higher rank left under the lower)" 's/if \(idx\[i\] != count - n \+ i\) return 0;/if (idx[i] < count - n) return 0;/'
mtf "only the top pinned stage looked at (the lower one left under unpinned windows)" 's/for \(int i = 0; i < n; i\+\+\) \{\n        if \(idx\[i\] != count - n \+ i\) return 0;/for (int i = n - 1; i < n; i++) {\n        if (idx[i] != count - 1) return 0;/'

echo "-- 4. Wiring & BLOCKER-2 / SHOULD-FIX-7 / NEW-SHOULD-FIX-1 / Cross-Branch Invariants site checks"
check_site() {
    if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
}
check_site "NativeWindow.h: DMNativeLayerHitTest filters to windows owned by self (![w isDescendantOfView:self])" \
    "grep -qF 'if (w.hidden || ![w isDescendantOfView:self]) continue;' ../statusbar/NativeWindow.h"
check_hit_order() {
    awk 'index($0, "static id DMNativeLayerHitTest(") == 1 {f=1} f {print} f && index($0, "}") == 1 {exit}' ../statusbar/NativeWindow.h \
        | awk '/DMWindowPinBlocksUnpinnedNativePoint\(self, p\)/ {a=NR} /DMNativeOverlayHitInLayer\(self, p, e\)/ {b=NR} END {exit !(a && b && a < b)}'
}
check_site "Cross-branch invariant 2: DMWindowPinBlocksUnpinnedNativePoint runs before DMNativeOverlayHitInLayer" \
    "check_hit_order"
check_level_order() {
    awk 'index($0, "static void DMNativeApplyLevel(void) {") == 1 {f=1} f {print} f && index($0, "}") == 1 {exit}' ../statusbar/NativeWindow.h \
        | awk '/DMWindowPinSyncNative\(\);/ {a=NR} /DMNativeSyncTextEffectsLevel\(\);/ {b=NR} END {exit !(a && b && a < b)}'
}
check_site "Cross-branch invariant 1: DMWindowPinSyncNative runs before DMNativeSyncTextEffectsLevel in DMNativeApplyLevel" \
    "check_level_order"
check_site "NEW-SHOULD-FIX-1: NativeWindow.h, TextWindow.h, Finder.h, ActivityMonitor.h, and WindowPin.h preserve pinned host keyWindow & endEditing" \
    "grep -qF 'MSBDPinDecideNativeKeyFocus(' ../statusbar/NativeWindow.h \
     && grep -qF '[gNativePinnedLayer endEditing:YES]' ../statusbar/NativeWindow.h \
     && grep -qF 'textViewDidBeginEditing:' ../statusbar/TextWindow.h \
     && grep -qF 'UIWindow *host = self.window ?: gNativeLayer;' ../statusbar/Finder.h \
     && grep -qF 'UIWindow *host = self.window ?: gNativeLayer;' ../statusbar/ActivityMonitor.h \
     && grep -qF 'DMPinReparentNativeWindow(' ../statusbar/WindowPin.h"
check_site "Cross-branch invariant 4: DMForceQuitBundle & DMPrewarmQuitAddFromKill coordinate the Pin Window unpin with the quit purge" \
    "awk 'index(\$0, \"static void DMForceQuitBundle(\") == 1 {f=1} f {print} f && index(\$0, \"}\") == 1 {exit}' ../statusbar/StatusBar.x | grep -qF 'DMWindowPinOnBundleClosed(bundleID);' \
     && awk 'index(\$0, \"static void DMForceQuitBundle(\") == 1 {f=1} f {print} f && index(\$0, \"}\") == 1 {exit}' ../statusbar/StatusBar.x | grep -qF 'DMQuitPurgePrepare(bundleID,' \
     && awk 'index(\$0, \"static void DMPrewarmQuitAddFromKill(\") == 1 {f=1} f {print} f && index(\$0, \"}\") == 1 {exit}' ../statusbar/StatusBar.x | grep -qF 'DMWindowPinOnBundleClosed(bid);'"
check_rotation_site() {   # (1.8.9.5, GitHub #22: from the pinned layer's OWN lie -- tools/test-nativeturn.sh has the geometry and its made-to-fail copies)
    awk 'index($0, "static void DMNativeUpdateRotation(void) {") == 1 {f=1} f {print} f && index($0, "}") == 1 {exit}' ../statusbar/NativeWindow.h | grep -qF 'DMNativeTurnRotator(gNativePinnedLayer, gNativePinnedRotator,'
}
check_site "NativeWindow.h: DMNativeUpdateRotation turns gNativePinnedRotator alongside gNativeRotator, each from its own layer" \
    "check_rotation_site"
check_site "WindowPin.h & StatusBar.x: gNativePinnedLayer respects gNativeAway and saves asynchronously on gWindowPinSaveQueue" \
    "grep -qF 'if (pinnedNative.count > 0 && !gNativeAway)' ../statusbar/WindowPin.h \
     && grep -qF 'dispatch_async(gWindowPinSaveQueue,' ../statusbar/WindowPin.h \
     && grep -qF 'seenSuperviews' ../statusbar/WindowPin.h \
     && grep -qF 'MSBDPinRemoveForBundle(&gWindowPinState,' ../statusbar/WindowPin.h"
check_site "WindowPin wired across StatusBar.x, NativeWindow.h, postrm, and crashmap-rules.txt" \
    "grep -q 'DMWindowPinMenuRow' ../statusbar/StatusBar.x \
     && grep -q '#include \"WindowPin.h\"' ../statusbar/StatusBar.x \
     && grep -q 'DMWindowPinSyncNative' ../statusbar/NativeWindow.h \
     && grep -q 'com.besiktasliseba.macstatusbar.windowpin.plist' ../layout/DEBIAN/postrm \
     && grep -q 'target pinWindow piece' crashmap-rules.txt"
check_site "Stage Manager bringSubviewToFront + finite rect guards + Aerial single-frame placement" \
    "grep -qF 'MSBDPinStageManagerPinRank(' ../statusbar/WindowPin.h \
     && grep -qF 'DMPinRectIsFinite(' ../statusbar/WindowPin.h \
     && grep -qF 'DMMSWRectFinite(' ../statusbar/MacSwitcher.h \
     && grep -qF 'DMPinSyncBarButtonFrame(stage, pk, f,' ../statusbar/WindowPin.h"

# 1.8.9.4: Pin Window shipped (MSBD_PIN_WINDOW_SHIPPED 1), while keeping the single-constant gate at the first line of all 20 entry points,
# the live Stage Manager transparent crash-map rule, and agreement with held-features.txt.
check_pin_shipped() {
    local wp=${1:-../statusbar/WindowPin.h} cm=${2:-crashmap-rules.txt} hf=${3:-held-features.txt}
    grep -qx '#define MSBD_PIN_WINDOW_SHIPPED 1' "$wp" || return 1
    local f
    for f in DMWindowPinSkipped DMWindowPinEnsureLoaded DMPinSyncBarButtonFrame DMPinSyncBarButton DMPinSyncAerial5Stage DMPinSyncStockSMBadge \
             DMPinApplySMContentLayout DMPinEnsureSMHooks DMWindowPinHasVisibleStageOnEngine DMWindowPinKeepStagesOnTop DMWindowPinNoteStageRaised \
             DMWindowPinActiveStage DMWindowPinBlocksUnpinnedNativePoint DMWindowPinSyncNative DMWindowPinOnBundleClosed DMWindowPinOnKeyLifecycle \
             DMWindowPinRefreshAll DMWindowPinMenuTarget DMWindowPinMenuRow DMWindowPinTick; do
        awk -v fn="$f" 'index($0, "static") && $0 ~ ("[ *]" fn "[(]") && /\{$/ {getline; print; exit}' "$wp" | grep -q 'MSBD_PIN_WINDOW_SHIPPED' \
            || { echo "      (not gated at its first line: $f)"; return 1; }
    done
    grep -qF 'BOOL pinsOn = MSBD_PIN_WINDOW_SHIPPED &&' "$wp" || return 1
    grep -qxF 'sym MacStatusBarCore ^_*DMPinSM(ContentLayout|TapForward|ClickForward)$ transparent' "$cm" || return 1
    ! grep -q '^pin-window' "$hf"
}
check_site "1.8.9.4: MSBD_PIN_WINDOW_SHIPPED 1 enabled, 20 entry-point gates preserved, DMPinSM* crashmap rule active, held-features cleared" "check_pin_shipped"
pin_shipped_mtf() {
    local d="$W/pinship" real=../statusbar/WindowPin.h
    mkdir -p "$d/statusbar" "$d/tools"
    perl -0777 -pe 's/(static DMRow \*DMWindowPinMenuRow\(NSString \*barKey, BOOL otherBar\) \{\n    if \()!MSBD_PIN_WINDOW_SHIPPED \|\| /$1/' "$real" > "$d/statusbar/WindowPin.h"
    cmp -s "$d/statusbar/WindowPin.h" "$real" && { echo "FAIL  pin gate mutation unchanged"; rc=1; return; }
    if check_pin_shipped "$d/statusbar/WindowPin.h" crashmap-rules.txt held-features.txt >/dev/null 2>&1; then echo "FAIL  not caught: Pin Window menu row ungated"; rc=1; else echo "PASS  caught: Pin Window menu row ungated (made to fail)"; fi
    sed 's/^#define MSBD_PIN_WINDOW_SHIPPED 1$/#define MSBD_PIN_WINDOW_SHIPPED 0/' "$real" > "$d/statusbar/WindowPin0.h"
    if check_pin_shipped "$d/statusbar/WindowPin0.h" crashmap-rules.txt held-features.txt >/dev/null 2>&1; then echo "FAIL  not caught: MSBD_PIN_WINDOW_SHIPPED 0 without held-features entry"; rc=1; else echo "PASS  caught: MSBD_PIN_WINDOW_SHIPPED 0 disagrees with held-features.txt (made to fail)"; fi
}
pin_shipped_mtf

[ "$rc" -eq 0 ] && echo "ALL PASS: test-windowpin" || echo "FAILED: test-windowpin"
exit "$rc"
