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
  cp ../statusbar/MSBDNativeWindowFinder.h ../statusbar/MacFolder.h ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h ../statusbar/TitleBarRule.h ../statusbar/WindowSnap.h ../statusbar/Finder*.h ../statusbar/ArchiveChannel.h ../statusbar/MSBDGenie.h ../statusbar/MSBDTilePlace.h "$d/statusbar/"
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

VOL=""; trap '[ -n "$VOL" ] && hdiutil detach "$VOL" -force >/dev/null 2>&1; rm -rf "$W"' EXIT
drive() {   # a small exFAT drive of our own, new for every run: it keeps a file's tags in a file beside it, "._name"
  [ -z "$VOL" ] || { hdiutil detach "$VOL" -force >/dev/null 2>&1; VOL=""; }
  rm -rf "$W/x.dmg" "$W/vol"; mkdir "$W/vol"; hdiutil create -quiet -size 24m -fs ExFAT -volname FCTEST "$W/x.dmg" && hdiutil attach -quiet -nobrowse -mountpoint "$W/vol" "$W/x.dmg" && VOL="$W/vol"
}
echo "== the real tracked copy (-O2, direct-linked MSBDNativeWindowFinder.o)"
drive || { echo "FAIL  no exFAT drive can be made here"; fails=1; }
if build "$F0" "$W/o2" -O2; then FC_DRIVE="$VOL" "$W/o2/t" "$W/run-o2" || fails=1; else echo "FAIL  build"; fails=1; fi
echo "== the same under ASan + UBSan"
if build "$F0" "$W/asan" -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer; then
  ASAN_OPTIONS=detect_leaks=0:detect_stack_use_after_return=1 "$W/asan/t" "$W/run-asan" > "$W/asan.out" 2>&1 && echo "PASS  ASan + UBSan: $(tail -1 "$W/asan.out")" || { tail -20 "$W/asan.out"; echo "FAIL  ASan + UBSan"; fails=1; }
else echo "FAIL  ASan build"; fails=1; fi

echo "== the source"
T=$(fn "$F0" 'static NSError *DMFinderTransferTracked(')
check "a drive's answer is what fsync_volume_np returns (it leaves errno alone)" "grep -q '(e = fsync_volume_np(d->up, SYNC_VOLUME_FULLSYNC | SYNC_VOLUME_WAIT)) < 0) e = errno;' \"\$F0\""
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
  if FC_NO_RESTART=1 "$d/b/t" "$d/run" >/dev/null 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught"; fi
}
mtf "flag-back-to-__block" 's/    _Atomic int cancelFlag = 0;\n    _Atomic int \*cancelPtr = &cancelFlag;\n/    __block _Atomic int cancelFlag = 0;\n/; s/((?:DMFinderCopyTreeTracked|DMFinderCarry)\([a-z.]+, [a-z.]+, dlTok, &doneBytes, total, )cancelPtr(, &\w+)?\)/$1&cancelFlag$2)/g; s/(dst\.UTF8String, total, )cancelPtr\);/$1&cancelFlag);/; s/\|\| atomic_load\(cancelPtr\);/|| atomic_load(&cancelFlag);/'
mtf "stream-never-looks" 's/if \(DMFinderStopAsked\(cancelPtr\)\) \{ cancelled = YES; break; \}//g'
mtfr() {   # (692: the rows of a respring in the middle of a copy)
  local d="$W/mtf-$1"; mkdir -p "$d"; perl -0pe "$2" "$F0" > "$d/MSBDNativeWindowFinder.m"
  cmp -s "$F0" "$d/MSBDNativeWindowFinder.m" && { echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; }
  build "$d/MSBDNativeWindowFinder.m" "$d/b" -O0 > "$d/build.txt" 2>&1 || { head -5 "$d/build.txt"; echo "FAIL  mtf $1: the copy does not build"; fails=1; return; }
  if "$d/b/t" "$d/run" > "$d/out" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; else echo "PASS  mtf $1: caught ($(grep -c '^FAIL' "$d/out") rows)"; fi
}
mtfr "restart-our-copier-goes-on" 's/ \|\| atomic_load\(&gFinderStop\); \}/; }/'
mtfd() {   # (the rows on the drive alone)
  local d="$W/mtf-$1"; mkdir -p "$d"; perl -0pe "$2" "$F0" > "$d/MSBDNativeWindowFinder.m"
  cmp -s "$F0" "$d/MSBDNativeWindowFinder.m" && { echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; }
  build "$d/MSBDNativeWindowFinder.m" "$d/b" -O0 > "$d/build.txt" 2>&1 || { head -5 "$d/build.txt"; echo "FAIL  mtf $1: the copy does not build"; fails=1; return; }
  drive || { echo "FAIL  mtf $1: no drive"; fails=1; return; }
  FC_DRIVE_ONLY=1 FC_DRIVE="$VOL" "$d/b/t" "$d/run" > "$d/out" 2>&1; if grep -q "^FAIL.*$3" "$d/out"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: not caught"; tail -4 "$d/out"; fails=1; fi
}
mtfd "a-tag-file-stops-the-copy" 's/if \(\[k hasPrefix:@"\._"\] && fstatat/if (0 \&\& fstatat/' "copied on the drive"
mtfd "a-tag-file-that-went-stops-the-removal" 's/\)\) == ENOENT\) err = 0; if \(err\) break;/))) break;/' "nothing half is left"
mtfd "a-file-taken-for-a-tag-file" 's/if \(!own\) DMFinderSaw/DMFinderSaw/' "none lost"
mtfd "the-folder-goes-with-what-stayed" 's/if \(err \|\| \*left != before\) return err;/if (err) return err;/' "none lost"
mtfd "tag-files-as-the-disk-tells-them" 's/        kids = DMFinderTagsLast\(kids\);\n//' "none lost"
mtf "row-ends-as-done" 's/gFinderDLEnd\(dlTok, e && !whole \? 1 : 0, dst\.UTF8String\);/gFinderDLEnd(dlTok, 0, dst.UTF8String);/'
mtf "partial-copy-kept" 's/    if \(e && made\) DMFinderRemoveAt\([^\n]*\n//'
mtf "somebody-elses-taken-away" 's/if \(e && made\) DMFinderRemoveAt/if (e) DMFinderRemoveAt/'
mtf "copied-into-somebody-elses-folder" 's/(mkdirat\(d->up, DMFinderLeaf\(d\), \(st\.st_mode & 07777\) \| 0700\) != 0)\) return/$1 && errno != EEXIST) return/'
mtf "a-pipe-is-opened" 's/    if \(!S_ISREG\(st\.st_mode\)\) return DMFinderStepError\(ENOTSUP, s\.path\);[^\n]*\n//; s/(int inFd = openat\(s->up, DMFinderLeaf\(s\), O_RDONLY \| O_NOFOLLOW) \| O_NONBLOCK/$1/'
mtf "written-by-the-name" 's/openat\(d->up, DMFinderLeaf\(d\), O_WRONLY/open(d.path.fileSystemRepresentation, O_WRONLY/'
mtf "half-removed-by-the-name" 's/(if \(e && made\)) DMFinderRemoveAt\([^;]*;/$1 [NSFileManager.defaultManager removeItemAtPath:d.path error:nil];/'
mtf "source-removed-by-the-name" 's/int r = out \? 0 : DMFinderTakeSeen\([^;]*;/int r = [NSFileManager.defaultManager removeItemAtPath:s.path error:nil] ? 0 : EIO;/'
mtf "the-drives-word-not-heard" 's/int out = DMFinderWrittenOut\(d\);/int out = 0;/'
mtf "a-copy-that-is-gone-counts" 's/if \(!out && fstatat\(d->up, DMFinderLeaf\(d\), &there/if (0 \&\& fstatat(d->up, DMFinderLeaf(d), \&there/'
mtf "what-came-meanwhile-goes-too" 's/ \{ \+\+\*left; return 0; \}/ { }/'
mtf "a-change-not-seen" 's/if \(!S_ISDIR\(st->st_mode\)\) \{ more\[1\]/if (0) { more[1]/'
mtf "a-late-x-is-a-stop" 's/(    if \(watched\) gFinderDLEnd\(dlTok, e && !whole)/    if (!e \&\& atomic_load(cancelPtr)) e = DMFinderCancelled();\n$1/'
mtf "moved-by-the-name" 's/renameatx_np\(s->up, a, d->up, b, RENAME_EXCL\)/renameatx_np(AT_FDCWD, s.path.fileSystemRepresentation, AT_FDCWD, d.path.fileSystemRepresentation, RENAME_EXCL)/'
mtf "folder-bare" 's/int bare = DMFinderTagsTo\(from->up, to->up\);/int bare = 0;/'

[ $fails = 0 ] && echo "test-findercancel: all checks pass" || { echo "test-findercancel: FAILED"; exit 1; }
