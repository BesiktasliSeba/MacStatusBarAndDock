#!/bin/bash
# Mac Catalyst test of BatteryMenu.h compare-before-set + cached 32-bit hold cutout
# and LiveActivities.h / DisplaySettings.h explicit layer.shadowPath (1.8.9.3).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
awk '/^\/\/ ==== SECTION: DisplaySettings\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: DisplaySettings\.h ====$/{exit} f{print}' ../statusbar/MSBDDisplayRegistry.m > "$W/DisplaySettings.sec"
DS="$W/DisplaySettings.sec"
awk '/^\/\/ ==== SECTION: BatteryMenu ====$/{f=1;next} /^\/\/ ==== END SECTION: BatteryMenu ====$/{exit} f{print}' ../statusbar/MSBDSystemMenus.m > "$W/BatteryMenu.sec"
awk '/^\/\/ ==== SECTION: LiveActivities ====$/{f=1;next} /^\/\/ ==== END SECTION: LiveActivities ====$/{exit} f{print}' ../statusbar/MSBDSystemMenus.m > "$W/LiveActivities.sec"
B="$W/BatteryMenu.sec"
LA="$W/LiveActivities.sec"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fnst() { awk -v n="$2(" 'index($0, "static ") == 1 && index($0, n) {f=1} f {print} f && /^[}]/ {exit}' "$1"; }

prep() {
  local bm="$1" dir="$2"
  mkdir -p "$dir"
  { fnst "$bm" DMBattTypes; fnst "$bm" DMBattTypesOf; } > "$dir/bi-types.inc"
  grep -E '^typedef struct \{ int percent; BOOL onAC, charging, known; \} DMBattInfo;' "$bm" > "$dir/bi-info.inc"
  awk '/^static BOOL gBattInsideOn = NO;/ {f=1} f {print} f && /^static void DMBattInsideApplyPref\(BOOL on\) \{/ {g=1} g && /^[}]/ {exit}' "$bm" > "$dir/bi-block.inc"
  awk '/^static BOOL gBattHoldPlug = NO;/ {f=1} f && /^#endif/ {exit} f {print}' "$bm" > "$dir/bi-hold.inc"
  { grep -E '^#define MSBD_BATT_PLUG_(BODY|HEIGHT|HALO)_SHARE ' ../common/BatteryMenu.h
    grep -E '^typedef struct \{ double x, y, w, h, halo; \} MSBDBattPlugBox;' ../common/BatteryMenu.h
    fnst ../common/BatteryMenu.h MSBDBattPlugPlace
    grep -E '^#define MSBD_BATT_(FLAP|FLAP_HOLD|AC_SHOW|AC_DROP|POWER_DEB_INIT) ' ../common/BatteryMenu.h   # (1.8.9.8 F5: the steady battery's rule)
    grep -E '^typedef struct \{ int shown; double changedAt, flapUntil; int want; double wantSince; \} MSBDBattPowerDeb;' ../common/BatteryMenu.h
    fnst ../common/BatteryMenu.h MSBDBattPowerTake; } > "$dir/bi-plug.inc"
}

ARCH=$(uname -m)
SDK=$(xcrun --sdk macosx --show-sdk-path)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
CC="xcrun clang -target ${ARCH}-apple-ios14.0-macabi -isysroot $SDK -iframework $FW -F $FW -L$SDK/System/iOSSupport/usr/lib -fobjc-arc -Wall -Wno-unused-function -framework UIKit -framework QuartzCore -framework CoreGraphics"

prep "$B" "$W/real"

echo "== site checks (shadowPath)"
check "LiveActivities.h DMLAMakeCard sets explicit host.layer.shadowPath with 14.0 cornerRadius" \
  "awk '/^static UIView \*DMLAMakeCard\(/,/^}/' '$LA' | grep -qF 'host.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:host.bounds cornerRadius:14.0].CGPath;'"
check "DisplaySettings.h DMDispSettingsOpenTV sets explicit panel.layer.shadowPath with kNWCorner" \
  "awk '/^static void DMDispSettingsOpenTV\(/,/^}/' '$DS' | grep -qF 'panel.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:panel.bounds cornerRadius:kNWCorner].CGPath;'"

echo "== behaviour (-O2)"
$CC -O2 -I"$W/real" -o "$W/t" test-shadowpath.m
"$W/t" || fails=1

echo "== behaviour (ASan + UBSan)"
$CC -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -I"$W/real" -o "$W/t-asan" test-shadowpath.m
ASAN_OPTIONS=detect_leaks=0 "$W/t-asan" >/dev/null || { echo "FAIL  ASan/UBSan run failed"; fails=1; }
echo "PASS  ASan + UBSan clean"

echo "== made-to-fail copies"
mtf() {
  local d="$W/mtf-$1"; mkdir -p "$d"
  perl -0pe "$2" "$B" > "$d/BatteryMenu.h"
  if cmp -s "$B" "$d/BatteryMenu.h"; then echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; fi
  prep "$d/BatteryMenu.h" "$d/inc"
  if $CC -O2 -I"$d/inc" -o "$d/t" test-shadowpath.m 2>/dev/null && "$d/t" >/dev/null 2>&1; then
    echo "FAIL  mtf $1: not caught"; fails=1
  else
    echo "PASS  mtf $1: caught"
  fi
}
mtf "hold-cache-disabled" 's/if \(holdCache\[i\]\.img/if (0 && holdCache[i].img/'
mtf "hold-wide-gamut" 's/fmt\.preferredRange = UIGraphicsImageRendererFormatRangeStandard;/fmt.preferredRange = UIGraphicsImageRendererFormatRangeExtended;/'
mtf "unsplit-mask-kept" 's/CGMutablePathRef rest = split \? CGPathCreateMutable\(\) : NULL;/CGMutablePathRef rest = CGPathCreateMutable(); CGPathAddRect(rest, NULL, CGRectMake(0, 0, 10, 10));/'
mtf "inside-compare-disabled" 's/if \(!same\) \{/if (1 || !same) {/'

[ $fails = 0 ] && echo "test-shadowpath: all checks pass" || { echo "test-shadowpath: FAILED"; exit 1; }
