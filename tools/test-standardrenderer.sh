#!/bin/bash
# Mac Catalyst test of StandardRenderer.h (32-bit sRGB UI icons), MemoryPressure.h (unified pressure purge + heap relief),
# and DMThumbCache byte-cost cap (1.8.9.3).
set -e
cd "$(dirname "$0")"
T=$(cd "${TREE:-..}" && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fnst() { awk -v n="$2(" 'index($0, "static ") == 1 && index($0, n) {f=1} f {print} f && /^[}]/ {exit}' "$1"; }

prep() {
  local root="$1" dir="$2"
  mkdir -p "$dir"
  cp "$root/common/StandardRenderer.h" "$root/common/MemoryPressure.h" "$dir/"
  { awk '/^static UIColor \*DMRGB\(/{f=1} /^static UIImage \*DMLaunchpadRocketImage\(/{exit} f{print}' "$root/dock/Launchpad.m"
    fnst "$root/dock/Launchpad.m" DMLaunchpadRocketImage; } > "$dir/lp.inc"
  { fnst "$root/dock/Downloads.m" DMFolderDraw
    fnst "$root/dock/Downloads.m" DMThumbCache; } > "$dir/dl.inc"
  fnst "$root/dock/FinderIcon.m" DMFinderFaceImage > "$dir/fi.inc"
  fnst "$root/statusbar/MSBDSystemMenus.m" DMWiFiFanImage > "$dir/wf.inc"
  fnst "$root/statusbar/MSBDControlCenterToday.x" DMCCTBluetoothGlyph > "$dir/cc.inc"
}

ARCH=$(uname -m)
SDK=$(xcrun --sdk macosx --show-sdk-path)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
CC="xcrun clang -target ${ARCH}-apple-ios14.0-macabi -isysroot $SDK -iframework $FW -F $FW -L$SDK/System/iOSSupport/usr/lib -fobjc-arc -Wall -Wno-unused-function -framework UIKit -framework CoreGraphics"

prep "$T" "$W/real"

echo "== wiring checks"
AL_SRC="$T/statusbar/MSBDSystemUtilities.m"; [ -f "$AL_SRC" ] || AL_SRC="$T/statusbar/AppLibraryApps.h"
BM_SRC="$T/statusbar/MSBDSystemMenus.m"; [ -f "$BM_SRC" ] || BM_SRC="$T/statusbar/BatteryMenu.h"
check "TrashIcon.m, DockStyle.m, MSBDSystemUtilities.m, and BatteryMenu use 32-bit standard range" \
  "grep -q 'MSBDStandard' '$T/dock/TrashIcon.m' && grep -q 'MSBDStandard' '$T/dock/DockStyle.m' && grep -q 'MSBDStandard' '$AL_SRC' && grep -q 'UIGraphicsImageRendererFormatRangeStandard' '$BM_SRC'"
check "Downloads.m and CCTiles.h schedule MSBDReclaimHeapSoon() on close" \
  "grep -q 'MSBDReclaimHeapSoon()' '$T/dock/Downloads.m' && grep -q 'MSBDReclaimHeapSoon()' '$T/statusbar/MSBDControlCenterToday.x'"

echo "== behaviour (-O2)"
$CC -O2 -I"$W/real" -o "$W/t" test-standardrenderer.m
"$W/t" || fails=1

echo "== behaviour (ASan + UBSan)"
$CC -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -I"$W/real" -o "$W/t-asan" test-standardrenderer.m
ASAN_OPTIONS=detect_leaks=0 "$W/t-asan" >/dev/null || { echo "FAIL  ASan/UBSan run failed"; fails=1; }
echo "PASS  ASan + UBSan clean"

echo "== made-to-fail copies"
mtf() {
  local name="$1" rel="$2" expr="$3"
  local d="$W/mtf-$name"; mkdir -p "$d/common" "$d/dock" "$d/statusbar"
  cp "$T/common/StandardRenderer.h" "$T/common/MemoryPressure.h" "$d/common/"
  cp "$T/dock/Launchpad.m" "$T/dock/Downloads.m" "$T/dock/FinderIcon.m" "$d/dock/"
  cp "$T/statusbar/MSBDSystemMenus.m" "$T/statusbar/MSBDControlCenterToday.x" "$d/statusbar/"
  perl -0777 -pi -e "$expr" "$d/$rel"
  if cmp -s "$T/$rel" "$d/$rel"; then echo "FAIL  mtf $name: substitution did not apply"; fails=1; return; fi
  prep "$d" "$d/inc"
  if $CC -O2 -I"$d/inc" -o "$d/t" test-standardrenderer.m 2>/dev/null && "$d/t" >/dev/null 2>&1; then
    echo "FAIL  mtf $name: not caught"; fails=1
  else
    echo "PASS  mtf $name: caught"
  fi
}
mtf "extended-range-renderer" "common/StandardRenderer.h" 's/UIGraphicsImageRendererFormatRangeStandard/UIGraphicsImageRendererFormatRangeExtended/g'
mtf "no-thumb-cost-limit" "dock/Downloads.m" 's/2 \* 1024 \* 1024/0/g'
mtf "no-pressure-purge" "common/MemoryPressure.h" 's/for \(MSBDMemoryPressureBlock b in copy\) b\(\);/(void)copy;/'
mtf "no-launchpad-purge" "dock/Launchpad.m" 's/\[cache removeAllObjects\];//'

[ $fails = 0 ] && echo "test-standardrenderer: all checks pass" || { echo "test-standardrenderer: FAILED"; exit 1; }
