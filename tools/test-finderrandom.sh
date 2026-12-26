#!/bin/bash
# FEATURE: finder-native
# test-finderrandom.sh: Finder loses nothing. Made-up trees go through Finder's real jobs (copy, paste, move, duplicate, over others, the Trash, Undo, Redo)
# between this Mac's disk and small ones of the test's own (HFS+, exFAT, FAT32, an APFS that tells Note from note), with a stop, a file that grows or
# comes, or a disk that fills up in the middle; after every step every file is looked for by its words and tags. Then copies of the module with one fault
# each: every one must be caught. COUNT=500: how many trees (120), START: the first one's number (1), SEED=n: that one alone, with all it does.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); H=$(mktemp -d /tmp/msbdfrn.XXXXXX); LIVE="$H/Library/LiveFiles/disks"; ON=()
end() {
  local v; for v in "${ON[@]}"; do hdiutil detach "$v" -force >/dev/null 2>&1; done
  if mount | grep -q " on /private${H:?}/"; then echo "      a disk of the test is still there, its folder stays: $H"; return; fi
  rm -rf "${W:?}" "${H:?}"
}
trap end EXIT
MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -O0 -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-const-variable
  -Werror=implicit-function-declaration -Werror=objc-method-access -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1 "-DMSBD_FINDER_OTHER_DISK(a,b)=KOtherDisk(a,b)")
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO
  -framework AudioToolbox -framework CoreText -framework IOKit)
cat > "$W/pch.h" <<'PCH'
#import <UIKit/UIKit.h>
#import <QuickLook/QuickLook.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreText/CoreText.h>
#import <IOKit/IOKitLib.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <sys/stat.h>
int KOtherDisk(dev_t a, dev_t b);
PCH
xcrun clang "${MFLAGS[@]}" -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch" || { echo "FAIL  the headers did not build"; exit 1; }
xcrun clang "${MFLAGS[@]}" -c MSBDNativeTestStubs.m -o "$W/stubs.o" || { echo "FAIL  the stand-ins did not build"; exit 1; }
xcrun clang "${MFLAGS[@]}" -DKHOME="\"$H\"" -c test-finderrandom.m -o "$W/t.o" 2> "$W/t.cc" || { head -12 "$W/t.cc"; echo "FAIL  the test did not build"; exit 1; }
[ -s "$W/t.cc" ] && head -8 "$W/t.cc"

mkdir -p "$LIVE" "$H/home"; ROOTS=("own=$H/home")
disk() {   # KIND SIZE FORMAT: a sparse picture of a disk, mounted where the iPad has its drives
  mkdir "$LIVE/$1"
  if hdiutil create -quiet -type SPARSE -size "$2" -fs "$3" -volname "R$1" "$W/$1.sparseimage" && hdiutil attach -quiet -nobrowse -mountpoint "$LIVE/$1" "$W/$1.sparseimage"; then ON+=("$LIVE/$1"); ROOTS+=("$1=$LIVE/$1"); return; fi
  echo "FAIL  no $3 disk can be made here"; exit 1
}
disk hfs 32m HFS+; disk exfat 32m ExFAT; disk fat 48m "MS-DOS FAT32"; disk apfs 48m "Case-sensitive APFS"

build() {   # DIR: the module in it, with this test's folder in place of the iPad's
  local d="$1" f
  for f in "$d"/statusbar/MSBDNativeWindowFinder.m "$d"/statusbar/MSBDNativeWindowFinder.h "$d"/statusbar/Finder*.h "$d"/statusbar/ArchiveChannel.h; do
    sed -i '' -e "s|@\"/private/var\"|@\"/private/tmp\"|; s|@\"/private/var/\"|@\"/private/tmp/\"|; s|/var/mobile|$H|g" "$f"
  done
  xcrun clang "${MFLAGS[@]}" -include-pch "$W/pch.h.pch" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m.o" 2> "$d/cc" && xcrun clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$d/m.o" "$W/t.o" "$W/stubs.o" -o "$d/bin" 2>> "$d/cc"
}
copy() { mkdir -p "$W/$1/statusbar"; cp ../statusbar/*.h ../statusbar/MSBDNativeWindowFinder.m "$W/$1/statusbar/"; cp -R ../common "$W/$1/common"; }
run() { perl -e 'alarm shift; exec @ARGV' "$1" "$W/$2/bin" "$3" "$4" "${ROOTS[@]}"; }
fails=0; copy real; build "$W/real" || { head -12 "$W/real/cc"; echo "FAIL  Finder did not build for the Mac"; exit 1; }
if [ -n "$SEED" ]; then run 120 real "$SEED" 1; exit $?; fi
run 1500 real "${START:-1}" "${COUNT:-120}" > "$W/real.txt" 2>&1; rc=$?; tail -60 "$W/real.txt"
[ $rc = 0 ] || { echo "the altered copies are not tried; test-finderrandom: FAILED (rc $rc)"; exit 1; }
[ -n "$QUICK" ] && { echo "ALL PASS (without the altered copies)"; exit 0; }
broken() {   # NAME FROM TO [ROW]: the line that stands there, and what the copy has in its place (ROW: the named tree that has to go red; else any of them, or a seed that is green without the fault)
  copy "$1"; FROM="$2" TO="$3" perl -0777 -i -pe 'BEGIN { $f = $ENV{FROM}; $t = $ENV{TO} } s/\Q$f\E/$t/' "$W/$1/statusbar/MSBDNativeWindowFinder.m"
  cmp -s "$W/$1/statusbar/MSBDNativeWindowFinder.m" ../statusbar/MSBDNativeWindowFinder.m && { echo "FAIL  altered copy $1: the line is not there"; fails=1; return; }
  build "$W/$1" || { head -5 "$W/$1/cc"; echo "FAIL  altered copy $1: does not build"; fails=1; return; }
  FIRST_ONLY=1 run 600 "$1" 1 600 > "$W/$1.txt" 2>&1
  local s; s=$(sed -n 's/^FAIL  seed \([0-9]*\),.*/\1/p' "$W/$1.txt" | head -1)
  if [ -n "$4" ]; then
    if grep -q "^FAIL  named: $4" "$W/$1.txt"; then echo "PASS  altered copy $1: caught (the named tree)"; else echo "FAIL  altered copy $1: not caught by its named tree"; grep "named\|^FAIL" "$W/$1.txt" | head -6; fails=1; fi
  elif grep -q "^FAIL  named: " "$W/$1.txt"; then echo "PASS  altered copy $1: caught ($(grep -m1 "^FAIL  named: " "$W/$1.txt" | cut -c7-130))"   # (they were all green without it, above)
  elif [ -n "$s" ] && ! run 120 real "$s" 1 > "$W/$1.real" 2>&1; then echo "FAIL  altered copy $1: seed $s is red without the fault too"; grep -m3 "^FAIL\|Terminating" "$W/$1.real" | cut -c1-240; fails=1
  elif [ -n "$s" ]; then echo "PASS  altered copy $1: caught ($(grep -m1 "^FAIL  seed" "$W/$1.txt" | cut -c7-130))"; else echo "FAIL  altered copy $1: not caught"; tail -2 "$W/$1.txt"; fails=1; fi
  rm -rf "${W:?}/$1"
}
broken the-folder-goes-with-what-stayed 'if (err || *left != before) return err;' 'if (err) return err;'
broken what-changed-goes-too '{ ++*left; return 0; }' '{ }'
broken half-a-copy-stays 'if (e && made) DMFinderRemoveAt' 'if (0) DMFinderRemoveAt' 'a stopped copy'
broken left-out-and-not-told 'else if (!e && !tFinderSeen && tFinderBare[0])' 'else if (0)' 'a copy says'
broken tags-dropped-without-a-word 'if (bare < 0) DMFinderNotWhole(s, &st);' ''
broken words-taken-for-tags 'if (!own && !tags && tFinderSeen)' 'if (0)' 'words put'
broken tags-go-though-the-file-stays 'if (!own && [k hasPrefix:@"._"] && fstatat' 'if (0 && fstatat' 'a file that grew'
broken the-file-beside-goes-too '&& there.st_size > 0 && !DMFinderIsTags(beside))' '&& 0)'
broken the-original-goes-without-its-tags 'if (tFinderSeen) CFSetRemoveValue(tFinderSeen, DMFinderMark(s.path, st));' ''
[ $fails = 0 ] && echo "ALL PASS" || echo "test-finderrandom: FAILED"
exit $fails
