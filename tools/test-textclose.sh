#!/bin/bash
# FEATURE: finder-native
# test-textclose.sh -- TextEdit's window closed right after the last key: the text is in the file before it goes, or it stays and asks; a link stays a
# link (660). Direct-linked Mac Catalyst test (statusbar/MSBDNativeWindowFinder.m). TC_FINDER_M=<file>: another copy, e.g. 1.9.5's: it must fail there.
cd "$(dirname "$0")" || exit 1
F0=${TC_FINDER_M:-../statusbar/MSBDNativeWindowFinder.m}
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
xcrun clang "${MFLAGS[@]}" -O0 -c MSBDNativeTestStubs.m -o "$W/stubs.o" || exit 1
xcrun clang "${MFLAGS[@]}" -O0 -c test-textclose.m -o "$W/test.o" || { echo "FAIL  the test does not build"; exit 1; }
build() {   # $1 MSBDNativeWindowFinder.m, $2 dir
  mkdir -p "$2/statusbar"; ln -s "$(cd ../common && pwd)" "$2/common"
  cp ../statusbar/*.h "$2/statusbar/"; cp "$1" "$2/statusbar/MSBDNativeWindowFinder.m"
  xcrun clang "${MFLAGS[@]}" -O0 -include-pch "$W/pch.h.pch" -c "$2/statusbar/MSBDNativeWindowFinder.m" -o "$2/m11.o" 2> "$2/build.err" && xcrun clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$2/m11.o" "$W/stubs.o" "$W/test.o" -o "$2/t" 2>> "$2/build.err" || { head -20 "$2/build.err"; return 1; }
}
if build "$F0" "$W/real"; then "$W/real/t" "$W/run"; r=$?; [ $r = 0 ] || { [ $r -ge 128 ] && echo "FAIL  ended by signal $((r - 128))"; fails=1; }; else echo "FAIL  build"; fails=1; fi
[ -z "${TC_FINDER_M:-}" ] || exit $fails
echo "== made-to-fail copies"
mtf() {   # $1 name, $2 a perl substitution
  local d="$W/mtf$((++k))"; mkdir -p "$d"
  perl -0pe "$2" "$F0" > "$d/copy.m"
  if cmp -s "$F0" "$d/copy.m"; then echo "FAIL  mtf $1: the copy did not change"; fails=1; return; fi
  build "$d/copy.m" "$d/b" > "$d/build.txt" 2>&1 || { head -5 "$d/build.txt"; echo "FAIL  mtf $1: the copy does not build"; fails=1; return; }
  if perl -e 'alarm 60; exec @ARGV' "$d/b/t" "$d/run" > "$d/out.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1
  elif ! grep -q '^test-textclose: ' "$d/out.txt"; then echo "FAIL  mtf $1: the copy did not run to its end"; tail -5 "$d/out.txt"; fails=1   # (a crash catches nothing)
  else echo "PASS  mtf $1: caught ($(grep -c '^FAIL' "$d/out.txt") rows)"; fi
}
k=0
mtf "the window goes at once, as up to 1.9.5.1" 's/(- \(void\)close \{\n    \[self dm_save\];\n)    CFTimeInterval now = CACurrentMediaTime\(\);/$1    [self dm_closeNow]; return;\n    CFTimeInterval now = CACurrentMediaTime();/'
mtf "a file that is gone is not asked about" 's/if \(_edited && !_saving\) \{/if (0) {/'
mtf "a save that hangs holds the window for good" 's/if \(_saving > 0 && !\(_closeAt > 0 && now - _closeAt > 3\.0\)\)/if (_saving > 0)/'
mtf "a window that asks is taken off the list as Finder goes off, as the first repair left it" 's/if \(DMNativeIsFinders\(w\)\) \[w close\];/if (DMNativeIsFinders(w)) { [w close]; [gNativeWindows removeObjectIdenticalTo:w]; }/'
mtf "a window that asks goes behind the apps as Finder goes off" 's/ && !asks\) DMNativeSetActive\(keep\);/) DMNativeSetActive(asks ? nil : keep);/'
mtf "saved by the name" 's/if \(!err && renameat\(s->up, part, s->up, n\) != 0\) err = errno;/if (!err \&\& ![data writeToFile:s.path atomically:YES]) err = EIO;/'
mtf "whatever has the name is written over" 's/    if \(!err && \(fstatat\(s->up, n, &my[^\n]*\n//'
mtf "the file is not looked at when its turn comes" 's/    if \(fstat\(old, &st\) == 0 && was >= 0[^\n]*\n//'
mtf "a window goes by the path alone" 's/ \|\| \(stat\(norm\.fileSystemRepresentation, &now\) == 0/ || (0 \&\& stat(norm.fileSystemRepresentation, \&now) == 0/'
mtf "another folder of that name taken for its own" 's/ && \[\[self dm_homeNow\] isEqualToString:_home\] && lstat/ \&\& lstat/; s/_home \? \@\{[^\n]*: nil;\n/nil;\n/; s/if \(!\[now isEqualToString:_home \?: \@""\]\) return;//'
mtf "what belongs to the file is lost" 's/    fcopyfile\(old, fd, NULL, COPYFILE_METADATA\);[^\n]*\n//'
mtf "a link is saved as a file of its own" 's/ && S_ISLNK\(ls\.st_mode\)\) path = DMFinderReal\(path\);/ \&\& 0) path = DMFinderReal(path);/'
[ $fails = 0 ] && echo "test-textclose.sh: all checks pass" || { echo "test-textclose.sh: FAILED"; exit 1; }
