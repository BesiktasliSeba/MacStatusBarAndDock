#!/bin/bash
# Mac Catalyst test of MSBGoAppsController's cached LSApplicationWorkspace query and 32-bit placeholder icon (1.8.9.3).
set -e
cd "$(dirname "$0")"
T=$(cd "${TREE:-..}" && pwd)
M="$T/statusbar/macstatusbarprefs/MSBGoAppsController.m"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0

ARCH=$(uname -m)
SDK=$(xcrun --sdk macosx --show-sdk-path)
CAT_F="$SDK/System/iOSSupport/System/Library/Frameworks"
CC="xcrun clang -target ${ARCH}-apple-ios15.0-macabi -isysroot $SDK -iframework $CAT_F -fobjc-arc -Wall -Wno-unused-function -Wno-deprecated-declarations -framework Foundation -framework UIKit -framework CoreGraphics"

prep_inc() {
  grep -v '#import <Preferences/' "$1" \
    | sed -e 's/#define kGADomain CFSTR("com.besiktasliseba.macstatusbar")/#define kGADomain kGADomainOverride/' -e "s|#include \"../../common/|#include \"$T/common/|" > "$2"
}

prep_inc "$M" "$W/goapps.inc"

echo "== behaviour (-O2)"
$CC -O2 -DGOAPPS_INC="\"$W/goapps.inc\"" -o "$W/t" test-goappscache.m
"$W/t" || fails=1

echo "== behaviour (ASan + UBSan)"
$CC -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -DGOAPPS_INC="\"$W/goapps.inc\"" -o "$W/t-asan" test-goappscache.m
ASAN_OPTIONS=detect_leaks=0 "$W/t-asan" >/dev/null || { echo "FAIL  ASan/UBSan run failed"; fails=1; }
echo "PASS  ASan + UBSan clean"

if [ -z "$TREE" ]; then
  echo "== made-to-fail copies"
  mtf() {
    local d="$W/mtf-$1"; mkdir -p "$d"
    perl -0pe "$2" "$M" > "$d/MSBGoAppsController.m"
    if cmp -s "$M" "$d/MSBGoAppsController.m"; then echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; fi
    prep_inc "$d/MSBGoAppsController.m" "$d/goapps.inc"
    if $CC -O2 -DGOAPPS_INC="\"$d/goapps.inc\"" -o "$d/t" test-goappscache.m 2>/dev/null && "$d/t" >/dev/null 2>&1; then
      echo "FAIL  mtf $1: not caught"; fails=1
    else
      echo "PASS  mtf $1: caught"
    fi
  }
  mtf "query-every-reload" 's/NSDictionary \*visible = _visibleApps;/NSDictionary *visible = nil;/'
  mtf "wide-gamut-placeholder" 's/fmt\.preferredRange = UIGraphicsImageRendererFormatRangeStandard;/fmt.preferredRange = UIGraphicsImageRendererFormatRangeExtended;/'
  mtf "no-foreground-refresh" 's/s->_visibleApps = nil;/(void)s;/'
fi

[ $fails = 0 ] && echo "test-goappscache: all checks pass" || { echo "test-goappscache: FAILED"; exit 1; }
