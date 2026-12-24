#!/bin/bash
# test-pixelgrid.sh -- Mac test of common/PixelGrid.h and its layout-time 1/scale wiring (1.8.9.4):
#  1. Unit checks across @1x, @2x, @3x, 5/3x and 7/3x (-O2).
#  2. AddressSanitizer + UndefinedBehaviorSanitizer (-O1 -fsanitize=address,undefined) and -O0.
#  3. Made-to-fail mutation copies of PixelGrid.h (each must fail).
#  4. Source wiring & animation-safety checks across Dock, StatusBar, NativeWindow, Desktop and DisplaySettings.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-pixelgrid.XXXXXX")
trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
H=../common/PixelGrid.h
A=../common/MenuArrow.h
rc=0

build_and_run() {   # $1 PixelGrid.h copy, $2 MenuArrow.h copy, $3 dir, $4 flags, $5 quiet
    mkdir -p "$3/common" "$3/tools"
    cp "$1" "$3/common/PixelGrid.h"
    cp "$2" "$3/common/MenuArrow.h"
    cp test-pixelgrid.c "$3/tools/test-pixelgrid.c"
    clang -std=c11 -Wall -Wextra -Werror $4 -framework CoreGraphics -o "$3/t" "$3/tools/test-pixelgrid.c" 2>"$3/cc.txt" \
        || { [ -n "$5" ] || cat "$3/cc.txt"; return 99; }
    local out st
    out=$(ASAN_OPTIONS=detect_leaks=0 "$3/t" 2>&1); st=$?
    [ -n "$5" ] || echo "$out"
    return "$st"
}

echo "-- 1. PixelGrid.h unit checks (-O2)"
build_and_run "$H" "$A" "$W/o2" "-O2" "" || rc=1

echo "-- 2. AddressSanitizer + UndefinedBehaviorSanitizer and -O0"
build_and_run "$H" "$A" "$W/san" "-O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined" "q" \
    && echo "PASS  sanitizer run" || { echo "FAIL  sanitizer run"; rc=1; }
build_and_run "$H" "$A" "$W/o0" "-O0" "q" \
    && echo "PASS  -O0 run" || { echo "FAIL  -O0 run"; rc=1; }

echo "-- 3. Made-to-fail mutations"
k=0
mtf() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$H" > "$d/PixelGrid.h"
    if cmp -s "$d/PixelGrid.h" "$H"; then echo "FAIL  mutation unchanged: $1"; rc=1; return; fi
    build_and_run "$d/PixelGrid.h" "$A" "$d/w" "-O2 -Wno-unused-variable -Wno-unused-parameter" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
mtf "MSBDPixelRound hardcoded to @2x instead of 1/scale" 's/return round\(v \* s\) \/ s;/return round(v * 2.0) \/ 2.0;/'
mtf "MSBDPixelRound becomes no-op (unsnapped)" 's/return round\(v \* s\) \/ s;/return v;/'
mtf "MSBDPixelRound uses floor (exceeds 0.5/scale shift)" 's/return round\(v \* s\) \/ s;/return floor(v * s) \/ s;/'
mtf "MSBDPixelHairline hardcoded to 0.5 pt (vanishes/smears on @1x TV)" 's/return 1\.0 \/ \(s >= 1\.0 \? s : 1\.0\);/return 0.5;/'
mtf "MSBDPixelSnapRect uses CGRectIntegral (inflates widths to @1x)" 's/return CGRectMake\(MSBDPixelRound\(r\.origin\.x, scale\),\s*MSBDPixelRound\(r\.origin\.y, scale\),\s*MSBDPixelRound\(r\.size\.width, scale\),\s*MSBDPixelRound\(r\.size\.height, scale\)\);/return CGRectMake(floor(r.origin.x), floor(r.origin.y), ceil(r.origin.x + r.size.width) - floor(r.origin.x), ceil(r.origin.y + r.size.height) - floor(r.origin.y));/'
mtf "MSBDPixelSnapCenterForSize snaps center instead of origin (off by 0.5 px for odd width on @1x)" 's/CGFloat ox = MSBDPixelRound\(c\.x - sz\.width \* 0\.5, scale\);[\s\S]*?return CGPointMake\(ox \+ sz\.width \* 0\.5, oy \+ sz\.height \* 0\.5\);/return MSBDPixelSnapPoint(c, scale);/'
mtf "an upright display's desktop against the width of its lying mode" 's/fmax\(outputPixels\.width, outputPixels\.height\) \/ fmax\(pointBounds\.width, pointBounds\.height\)/outputPixels.width \/ pointBounds.width/'
mtf "MSBDEffectiveScaleFromOutput ignores 2:1 downsampled 1080p TV mode" 's/if \(isfinite\(rx\) && rx >= 1\.0 - 0\.05 && rx < s - 0\.05\) return MSBDPixelValidScale\(rx\);//'
mtf "MSBDTransformIsResting allows magnified Dock icons (1.05x snapped mid-animation)" 's/if \(fabs\(sx - 1\.0\) > 0\.002 \|\| fabs\(sy - 1\.0\) > 0\.002\) return false;//'
mtf "MSBDTransformIsResting allows 45-deg rotated resize grips" 's/return axis0 \|\| axis90;/return true;/'
mtf "MSBDPixelValidScale accepts 0.0 (division by zero)" 's/scale >= 0\.5/scale >= 0.0/'

echo "-- 4. Wiring and animation-safety checks"
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
check "Dock.x snaps resting metrics to dockScale (dockScreen's own layout scale), never mid-magnification" \
    "grep -qF 'CGFloat dockScale = MSBDLayoutScaleForScreen(dockScreen);' ../dock/Dock.x \
     && grep -qF 'm->platter = MSBDPixelSnapRect(m->platter, dockScale);' ../dock/Dock.x \
     && grep -qF 'gDownloadsSlot = MSBDPixelSnapRect(gDownloadsSlot, dockScale);' ../dock/Dock.x"
check "DockStyle.m and RunningIndicator.m guard snapping with MSBDViewIsResting" \
    "grep -qF 'if (MSBDViewIsResting(icon)) f = MSBDPixelSnapRect(f, MSBDScreenScaleForView(sv));' ../dock/DockStyle.m \
     && grep -qF 'if (MSBDViewIsResting(iconView))' ../dock/RunningIndicator.m"
check "StatusBar.x, WiFiMenu.h, BatteryMenu.h and MenuStrip.h snap visible bar items via DMBarSnapRect (leaving hit-target buttons untouched)" \
    "grep -qF 'label.frame = DMBarSnapRect(fg, rtl,' $W/m04view.x \
     && grep -qF 'logo.frame = DMBarSnapRect(fg, rtl, lf);' $W/m04view.x \
     && [ "$(grep -cF 'icon.frame = DMBarSnapRect(fg, rtl,' ../statusbar/MSBDSystemMenus.m)" -ge 2 ] \
     && (awk '/^\/\/ ==== SECTION: MenuStrip\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: MenuStrip\.h ====$/{exit} f{print}' $W/m04view.x | grep -qF 'icon.frame = DMBarSnapRect(fg, rtl,')"
check "NativeWindow.h snaps initial frames and gesture-end settle only (if (end)), never live SmoothDrag" \
    "grep -qF 'if (end) clamped = MSBDPixelSnapRect(clamped, MSBDScreenScaleForView(self));' ../statusbar/MSBDNativeWindowFinder.m \
     && grep -qF 'if (end) rf = MSBDPixelSnapRect(rf, MSBDScreenScaleForView(self));' ../statusbar/MSBDNativeWindowFinder.m"
check "Desktop.h snaps resting and settled icon centers via MSBDPixelSnapCenterForSize while skipping _dragViews" \
    "grep -qF 'MSBDPixelSnapCenterForSize(c, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self))' ../statusbar/MSBDDesktopNotes.m"
awk '/^\/\/ ==== SECTION: DisplaySettings\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: DisplaySettings\.h ====$/{exit} f{print}' ../statusbar/MSBDDisplayRegistry.m > "$W/DisplaySettings.h"
check "DisplaySettings.h uses MSBDPixelHairline + MSBDEffectiveScaleFromOutput for TV card border and row separators" \
    "grep -qF 'card.layer.borderWidth = MSBDPixelHairline(sc);' \"$W/DisplaySettings.h\" \
     && grep -qF 'constraintEqualToConstant:MSBDPixelHairline(MSBDScreenScaleForView(self))' \"$W/DisplaySettings.h\""
check "MacPointer.x reads contentsScale from the pointer view's own window screen instead of mainScreen" \
    "grep -qF 'CGFloat sc = MSBDScreenScale(MSBDScreenOfWindow(view.window));' ../statusbar/macpointer/MacPointer.x \
     && ! grep -qF '[UIScreen mainScreen].scale' ../statusbar/macpointer/MacPointer.x"
check "no em or en dash in PixelGrid.h or test-pixelgrid" \
    "! grep -q \$'\\xe2\\x80\\x94\\|\\xe2\\x80\\x93' $H test-pixelgrid.c test-pixelgrid.sh"

[ "$rc" -eq 0 ] && echo "ALL PASS: test-pixelgrid" || echo "FAILED: test-pixelgrid"
exit "$rc"
