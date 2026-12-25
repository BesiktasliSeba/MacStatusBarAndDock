#!/bin/bash
# FEATURE: finder-native
# test-findercancel.sh -- Direct-linked Mac Catalyst test of Finder's tracked copy cancellation (statusbar/MSBDNativeWindowFinder.m).
cd "$(dirname "$0")" || exit 1
F0=${FC_FINDER_H:-../statusbar/MSBDNativeWindowFinder.m}
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v h="$2" '!f && index($0, h) == 1 { f = 1 } f { print } f && /^[}]/ { exit }' "$1"; }
MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror -Wno-unused-function -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
cat > "$W/pch.h" <<'PCHEOF'
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuickLook/QuickLook.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreText/CoreText.h>
#import <IOKit/IOKitLib.h>
#import <objc/runtime.h>
#import <objc/message.h>
PCHEOF
xcrun clang "${MFLAGS[@]}" -O0 -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch"

xcrun clang "${MFLAGS[@]}" -O2 -c MSBDNativeTestStubs.m -o "$W/stubs.o"
xcrun clang "${MFLAGS[@]}" -O2 -c test-findercancel.m -o "$W/test.o"

build() {   # $1 MSBDNativeWindowFinder.m, $2 dir, $3 extra flags...
  local F=$1 d=$2; shift 2
  mkdir -p "$d/statusbar"
  ln -s "$(cd ../common && pwd)" "$d/common"
  cp ../statusbar/MSBDNativeWindowFinder.h ../statusbar/MacFolder.h ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h ../statusbar/TitleBarRule.h ../statusbar/WindowSnap.h ../statusbar/MSBDGenie.h ../statusbar/MSBDTilePlace.h "$d/statusbar/"
  cp "$F" "$d/statusbar/MSBDNativeWindowFinder.m"
  if [[ " $* " == *" -fsanitize="* ]]; then
    PCH_ARG=(); [ "$*" = "-O0" ] && PCH_ARG=(-include-pch "$W/pch.h.pch"); xcrun clang "${MFLAGS[@]}" "$@" "${PCH_ARG[@]}" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m11.o" 2> "$d/build.err" || { cat "$d/build.err"; return 1; }
    xcrun clang "${MFLAGS[@]}" "$@" -c MSBDNativeTestStubs.m -o "$d/stubs.o" 2>> "$d/build.err" || { cat "$d/build.err"; return 1; }
    xcrun clang "${MFLAGS[@]}" "$@" -c test-findercancel.m -o "$d/test.o" 2>> "$d/build.err" || { cat "$d/build.err"; return 1; }
    xcrun clang "${MFLAGS[@]}" "$@" "${LFLAGS[@]}" "$d/m11.o" "$d/stubs.o" "$d/test.o" -o "$d/t" 2>> "$d/build.err" || { cat "$d/build.err"; return 1; }
  else
    PCH_ARG=(); [ "$*" = "-O0" ] && PCH_ARG=(-include-pch "$W/pch.h.pch"); xcrun clang "${MFLAGS[@]}" "$@" "${PCH_ARG[@]}" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m11.o" 2> "$d/build.err" || { cat "$d/build.err"; return 1; }
    xcrun clang "${MFLAGS[@]}" "$@" "${LFLAGS[@]}" "$d/m11.o" "$W/stubs.o" "$W/test.o" -o "$d/t" 2>> "$d/build.err" || { cat "$d/build.err"; return 1; }
  fi
}

echo "== the real tracked copy (-O2, direct-linked MSBDNativeWindowFinder.o)"
if build "$F0" "$W/o2" -O2; then "$W/o2/t" "$W/run-o2" || fails=1; else echo "FAIL  build"; fails=1; fi
echo "== the same under ASan + UBSan"
if build "$F0" "$W/asan" -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer; then
  ASAN_OPTIONS=detect_leaks=0:detect_stack_use_after_return=1 "$W/asan/t" "$W/run-asan" > "$W/asan.out" 2>&1 && echo "PASS  ASan + UBSan: $(tail -1 "$W/asan.out")" || { tail -20 "$W/asan.out"; echo "FAIL  ASan + UBSan"; fails=1; }
else echo "FAIL  ASan build"; fails=1; fi

echo "== the source"
T=$(fn "$F0" 'static NSError *DMFinderTransferTracked(')
check "the cancel flag is a plain _Atomic int (never __block: its address is handed out before any block exists)" \
  "printf '%s\n' \"\$T\" | grep -q '^    _Atomic int cancelFlag = 0;' && ! printf '%s\n' \"\$T\" | grep -q '__block _Atomic'"
check "the Dock gets the pointer, and both accessor blocks capture that pointer by value (no &cancelFlag inside a block)" \
  "printf '%s\n' \"\$T\" | grep -q '_Atomic int \*cancelPtr = &cancelFlag;' && [ \"\$(printf '%s\n' \"\$T\" | grep -c '&cancelFlag')\" = 1 ] && [ \"\$(printf '%s\n' \"\$T\" | grep -c 'total, cancelPtr[,)]')\" = 4 ]"

echo "== made-to-fail copies"
mtf() {
  local d="$W/mtf-$1"; mkdir -p "$d"
  perl -0pe "$2" "$F0" > "$d/MSBDNativeWindowFinder.m"
  if cmp -s "$F0" "$d/MSBDNativeWindowFinder.m"; then echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; fi
  build "$d/MSBDNativeWindowFinder.m" "$d/b" -O0 > "$d/build.txt" 2>&1 || { head -5 "$d/build.txt"; echo "FAIL  mtf $1: the copy does not build"; fails=1; return; }
  if "$d/b/t" "$d/run" >/dev/null 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught"; fi
}
mtf "flag-back-to-__block" 's/    _Atomic int cancelFlag = 0;\n    _Atomic int \*cancelPtr = &cancelFlag;\n/    __block _Atomic int cancelFlag = 0;\n/; s/(DMFinderCopyTreeTracked\([a-z.]+, [a-z.]+, dlTok, &doneBytes, total, )cancelPtr, &made\);/$1&cancelFlag, &made);/g; s/(dst\.UTF8String, total, )cancelPtr\);/$1&cancelFlag);/; s/\|\| atomic_load\(cancelPtr\);/|| atomic_load(&cancelFlag);/'
mtf "stream-never-looks" 's/if \(cancelPtr && atomic_load\(cancelPtr\)\) \{ cancelled = YES; break; \}//g'
mtf "row-ends-as-done" 's/gFinderDLEnd\(dlTok, \(e \|\| cancelled\) \? 1 : 0, dst\.UTF8String\);/gFinderDLEnd(dlTok, 0, dst.UTF8String);/'
mtf "partial-copy-kept" 's/                if \(e && made\) \[fm removeItemAtURL:w error:nil\];\n//'
# (660: somebody else's item of that name, and a named pipe)
mtf "whatever-stands-there-is-deleted" 's/if \(e && made\) \[fm/if (e) [fm/g; s/if \(made\) \[fm removeItem/[fm removeItem/g'
mtf "copied-into-their-folder" 's/(if \(mkdir\(dst\.fileSystemRepresentation, st\.st_mode & 07777\) != 0)\) \{/$1 && errno != EEXIST) {/'
mtf "a-pipe-is-opened" 's/    if \(!S_ISREG\(st\.st_mode\)\) return \[NSError errorWithDomain:NSPOSIXErrorDomain code:ENOTSUP userInfo:nil\];\n//'

[ $fails = 0 ] && echo "test-findercancel: all checks pass" || { echo "test-findercancel: FAILED"; exit 1; }
