#!/bin/bash
# FEATURE: windows
# test-dockpicture.sh -- a window is minimized into the picture of its Dock icon one sees, and comes back out of it, on every iPadOS and every engine
# (GitHub #32, found by HYWmdev; before: into the icon's touch area, 76 pt for a picture of 41.65 pt). See test-dockpicture.m. First the places in the source,
# which need no compiler (DP_SOURCE_ONLY=1: only those), then the real functions run on built icons, then broken copies that must fail. DP_TREE: another tree.
cd "$(dirname "$0")" || exit 1
T0=${DP_TREE:-..}; fails=0
cutfn() { awk -v s="$2" '!f && index($0, s) == 1 {f=1} f {print; n += gsub(/\{/, "{"); n -= gsub(/\}/, "}"); if (n <= 0) exit}' "$1"; }   # one function, by its braces
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
TARGET='static CGRect DMDockTargetFor(NSString *bundle, NSString **what) {'
PLACE='static CGRect DMSMDockPlaceOn(NSString *bundle, UIScreen *on) {'
FLY='static void DMSMFlyToDock(NSString *key) {'
L=$T0/statusbar/MSBDLegacyEngines.x; M=$T0/statusbar/MSBDStageModel.x
check "the way back, the last window and every engine's flight aim at the picture" "cutfn $L '$TARGET' | grep -qF '[icon convertRect:MSBDDockPictureRect(icon) toCoordinateSpace:space]'"
check "another display's Dock: the picture" "cutfn $M '$PLACE' | grep -qF '[icon convertRect:MSBDDockPictureRect(icon) toCoordinateSpace:on.coordinateSpace]'"
check "Stage Manager's minimize: the picture" "cutfn $M '$FLY' | grep -qF '[icon convertRect:MSBDDockPictureRect(icon) toView:nil]'"
check "no flight is left that aims at the whole icon view" "! grep -qF 'icon convertRect:icon.bounds' $L $M"
check "the last window and the way back ask those functions" "cutfn $M '__attribute__((noinline)) static BOOL DMSMFlyHomeAsGenie(NSString *key) {' | grep -qF 'DMDockTargetFor(DMSMKeyBundle(key), &what)' && cutfn $M 'static void DMSMGrowFromDockSince(NSString *key, int tries, CFTimeInterval askedAt) {' | grep -qF 'elsewhere ? DMSMDockPlaceOn(DMSMKeyBundle(key), on) : DMDockTargetFor(DMSMKeyBundle(key), &what)'"
check "a crash in the reading is the Genie's piece" "grep -q '^file MacStatusBarCore .*DockPicture.* genieMinimize' $T0/tools/crashmap-rules.txt"
if [ -n "$DP_SOURCE_ONLY" ]; then [ $fails = 0 ] && echo "test-dockpicture: SOURCE PASS" || echo "test-dockpicture: SOME FAILED"; exit $fails; fi

SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-dockpicture.XXXXXX"); trap 'rm -rf "$W"' EXIT
build() {   # tree, out folder
    local h=(); mkdir -p "$2"; [ -f "$1/common/DockPicture.h" ] && { cp "$1/common/DockPicture.h" "$2/"; h=(-DDP_HEADER); }
    { cutfn "$1/statusbar/MSBDLegacyEngines.x" "$TARGET"; cutfn "$1/statusbar/MSBDStageModel.x" "$PLACE"; cutfn "$1/statusbar/MSBDStageModel.x" "$FLY"; } > "$2/dp-real.inc"
    clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable \
        -Werror=implicit-function-declaration "${h[@]}" -I"$2" -framework UIKit -framework CoreGraphics -framework QuartzCore -o "$2/t" test-dockpicture.m 2>"$2/cc" || { cat "$2/cc"; return 1; }
}
if build "$T0" "$W/real"; then "$W/real/t" 2>/dev/null || fails=1; else echo "FAIL  the real code does not build"; exit 1; fi
broken() {   # what, file, perl expression, the row that must fail
    local d="$W/b$((++k))"; mkdir -p "$d/common" "$d/statusbar"; cp ../common/DockPicture.h "$d/common/"; cp ../statusbar/MSBDLegacyEngines.x ../statusbar/MSBDStageModel.x "$d/statusbar/"
    perl -0pi -e "$3" "$d/$2"
    if cmp -s "../$2" "$d/$2"; then echo "FAIL  made-to-fail: $1: the line it changes is gone"; fails=1; return; fi
    if ! build "$d" "$d/w" > "$d/log"; then tail -3 "$d/log"; echo "FAIL  made-to-fail: $1: does not build"; fails=1; return; fi
    if "$d/w/t" > "$d/out" 2>/dev/null; then echo "FAIL  made-to-fail: $1: NOT caught"; fails=1; return; fi
    if grep -q "^FAIL  .*$4" "$d/out"; then echo "PASS  made-to-fail: $1"; else echo "FAIL  made-to-fail: $1: caught, but not by \"$4\""; grep '^FAIL' "$d/out" | head -3; fails=1; fi
}
if [ -z "$DP_TREE" ]; then
    k=0
    broken "the whole view again, on the way back" statusbar/MSBDLegacyEngines.x 's/icon convertRect:MSBDDockPictureRect\(icon\)/icon convertRect:icon.bounds/' "the way back"
    broken "the whole view again, on another display" statusbar/MSBDStageModel.x 's/(icon convertRect:)MSBDDockPictureRect\(icon\)( toCoordinateSpace)/$1icon.bounds$2/' "another display"
    broken "the whole view again, in Stage Manager's minimize" statusbar/MSBDStageModel.x 's/(icon convertRect:)MSBDDockPictureRect\(icon\)( toView:nil)/$1icon.bounds$2/' "Stage Manager.s minimize"
    broken "the Dock's scale left out" common/DockPicture.h 's/\{ k = s; break; \}/break;/' "a smaller Icon Size"
    broken "the container's picture not found" common/DockPicture.h 's/"\@16\@0:8"/"v16\@0:8"/' "in a container with the scale"
    broken "a getter called whatever its shape" common/DockPicture.h 's/return m && !strcmp\([^;]*;/return m != NULL;/' "it is not called"
    broken "the crash guard not asked" common/DockPicture.h 's/ \|\| MSBDCoreDeskCrashSkipped\("genieMinimize"\)//' "after a crash"
fi
[ $fails = 0 ] && echo "test-dockpicture: ALL PASS" || echo "test-dockpicture: SOME FAILED"
exit $fails
