#!/bin/bash
# FEATURE: finder-native
# test-dragscreen.sh -- a file dragged in Finder with a display connected reaches the Trash, the Downloads stack and the apps of its own screen only (660),
# and one out of a display's Downloads stack never the iPad's Finder windows and desktop (672).
# Direct-linked Mac Catalyst test (statusbar/MSBDNativeWindowFinder.m), and dock/Downloads.m hands its stack's screen over.
cd "$(dirname "$0")" || exit 1
F0=../statusbar/MSBDNativeWindowFinder.m
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'chmod -R u+w "$W" 2>/dev/null; rm -rf "$W"' EXIT
fails=0
MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror -Wno-unused-function -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
# (the frameworks once for every copy: a copy builds in half the time)
printf '#import <%s>\n' UIKit/UIKit.h Foundation/Foundation.h QuartzCore/QuartzCore.h CoreGraphics/CoreGraphics.h QuickLook/QuickLook.h UniformTypeIdentifiers/UniformTypeIdentifiers.h ImageIO/ImageIO.h AudioToolbox/AudioToolbox.h CoreText/CoreText.h IOKit/IOKitLib.h objc/runtime.h objc/message.h > "$W/pch.h"
xcrun clang "${MFLAGS[@]}" -O0 -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch" || exit 1
xcrun clang "${MFLAGS[@]}" -O0 -DMSBDCoreBundleOfSceneID=MSBDStubBundleOfSceneID -DMSBDCoreDesktopFolderAt=MSBDStubDesktopFolderAt -DMSBDCoreDesktopTakeDrop=MSBDStubDesktopTakeDrop -c MSBDNativeTestStubs.m -o "$W/stubs.o" || exit 1
xcrun clang "${MFLAGS[@]}" -O0 -c test-dragscreen.m -o "$W/test.o" || { echo "FAIL  the test does not build"; exit 1; }
build() {   # $1 MSBDNativeWindowFinder.m, $2 dir
  mkdir -p "$2/statusbar"; ln -s "$(cd ../common && pwd)" "$2/common"
  cp ../statusbar/*.h "$2/statusbar/"; cp "$1" "$2/statusbar/MSBDNativeWindowFinder.m"
  xcrun clang "${MFLAGS[@]}" -O0 -include-pch "$W/pch.h.pch" -c "$2/statusbar/MSBDNativeWindowFinder.m" -o "$2/m11.o" 2> "$2/build.err" && xcrun clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$2/m11.o" "$W/stubs.o" "$W/test.o" -o "$2/t" 2>> "$2/build.err" || { head -20 "$2/build.err"; return 1; }
}
if build "$F0" "$W/real"; then "$W/real/t" "$W/run"; r=$?; [ $r = 0 ] || { [ $r -ge 128 ] && echo "FAIL  ended by signal $((r - 128))"; fails=1; }; else echo "FAIL  build"; fails=1; fi
if grep -q 'begin(@\[row\.download\.url\.path\], sp, from, w\.screen)' ../dock/Downloads.m; then echo "PASS  the Downloads stack hands over the screen it is on"; else echo "FAIL  the Downloads stack does not say which screen it is on"; fails=1; fi
echo "== made-to-fail copies"
mtf() {   # $1 name, $2 a perl substitution
  local d="$W/mtf$((++k))"; mkdir -p "$d"
  perl -0pe "$2" "$F0" > "$d/copy.m"
  if cmp -s "$F0" "$d/copy.m"; then echo "FAIL  mtf $1: the copy did not change"; fails=1; return; fi
  build "$d/copy.m" "$d/b" > "$d/build.txt" 2>&1 || { head -5 "$d/build.txt"; echo "FAIL  mtf $1: the copy does not build"; fails=1; return; }
  if perl -e 'alarm 60; exec @ARGV' "$d/b/t" "$d/run" > "$d/out.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught ($(grep -c '^FAIL' "$d/out.txt") rows)"; fi
}
k=0
mtf "every screen's windows are asked, as up to 1.9.5.1" 's/return \(w\.screen \?: ipad\) == \(gFDScreen \?: ipad\);/return ipad != nil;/'
mtf "only the iPad's windows, whatever screen the drag is on" 's/return \(w\.screen \?: ipad\) == \(gFDScreen \?: ipad\);/return (w.screen ?: ipad) == ipad;/'
mtf "a drag on the display reaches the iPad's Finder windows, as up to 1.9.5.1" 's/    if \(!DMFDOnIPad\(\)\) return nil;\n//'
mtf "a drag on the display reaches the iPad's desktop, as up to 1.9.5.1" 's/return DMFDOnIPad\(\) \? DMDesktopFolderAt\(sp, icon\) : nil;/return DMDesktopFolderAt(sp, icon);/'
mtf "the folder menu of the display's stack opens on the iPad, as up to 1.9.5.1" 's/ \|\| !DMFDOnIPad\(\) \|\| !DMNCSwitchOn\(\)/ || !DMNCSwitchOn()/'
mtf "the display's drag leaves its screen to the next one" 's/gFD = d; gFDScreen = nil;/gFD = d;/; s/    gFDScreen = screen; gFDStack = gFD;\n/    if (screen) gFDScreen = screen; gFDStack = gFD;\n/'
[ $fails = 0 ] && echo "test-dragscreen.sh: all checks pass" || { echo "test-dragscreen.sh: FAILED"; exit 1; }
