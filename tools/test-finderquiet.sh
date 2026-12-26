#!/bin/bash
# FEATURE: finder-native
# test-finderquiet.sh -- a job of Finder's never takes the keys: its progress window, its questions and its messages leave the active window, the typing and
# the app in front alone (1.9.5.3). Direct-linked Mac Catalyst test, Finder's real windows. FQ_TREE=<tree>: that tree's statusbar/ and common/ (an older one must fail).
cd "$(dirname "$0")" || exit 1
R=${FQ_TREE:-..}; N=MSBDNativeWindowFinder.m
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
fails=0; k=0
MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror -Wno-unused-function -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
printf '#import <%s>\n' UIKit/UIKit.h Foundation/Foundation.h QuartzCore/QuartzCore.h CoreGraphics/CoreGraphics.h QuickLook/QuickLook.h UniformTypeIdentifiers/UniformTypeIdentifiers.h ImageIO/ImageIO.h AudioToolbox/AudioToolbox.h CoreText/CoreText.h IOKit/IOKitLib.h objc/runtime.h objc/message.h > "$W/pch.h"
xcrun clang "${MFLAGS[@]}" -O0 -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch" || exit 1
xcrun clang "${MFLAGS[@]}" -O0 -c MSBDNativeTestStubs.m -o "$W/stubs.o" || exit 1
xcrun clang "${MFLAGS[@]}" -Wno-undeclared-selector -O0 -c test-finderquiet.m -o "$W/test.o" || { echo "FAIL  the test does not build"; exit 1; }
cat > "$W/door.m" <<'EOM'

// (the test's door to what is static in this file)
id FQBegin(NSString *title); void FQEnd(id task); void FQNobody(void); void FQAsk(id task, DMFinderWindow *w, NSString *title, void (^answer)(NSString *)); void FQBig(id task, DMFinderWindow *w, void (^answer)(BOOL)); void FQDock(void);
id FQBegin(NSString *title) { return DMTaskBegin(@"Copy", title, nil); }
void FQEnd(id task) { DMTaskEnd(task); }
void FQNobody(void) { DMNativeSetActive(nil); }
void FQAsk(id task, DMFinderWindow *w, NSString *title, void (^answer)(NSString *)) { DMArchAskPassword(task, w, title, nil, @"Expand", answer); }
void FQBig(id task, DMFinderWindow *w, void (^answer)(BOOL)) { MSBDArchJob *j = [[MSBDArchJob alloc] initWithJob:@{ @"op": @"list" }]; DMArchWire(j, task, w, @"x.zip"); j.big(1ULL << 40, 1000, 3, answer); }
void FQDock(void) { DMFinderDockTapped(); }
void FQSays(dispatch_block_t say) { DMTaskSays(nil, say); } DMFinderWindow *FQOps(void) { return DMFinderOps(); }
EOM
build() {   # $1 a folder with its own statusbar/
  ln -s "$(cd "$R/common" && pwd)" "$1/common"; cat "$W/door.m" >> "$1/statusbar/$N"
  xcrun clang "${MFLAGS[@]}" -O0 -include-pch "$W/pch.h.pch" -c "$1/statusbar/$N" -o "$1/m11.o" 2> "$1/build.err" && xcrun clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$1/m11.o" "$W/stubs.o" "$W/test.o" -o "$1/t" 2>> "$1/build.err" || { head -20 "$1/build.err"; return 1; }
}
copy() { mkdir -p "$1/statusbar"; cp "$R"/statusbar/*.h "$R/statusbar/$N" "$1/statusbar/"; }
copy "$W/real"
if build "$W/real"; then perl -e 'alarm 120; exec @ARGV' "$W/real/t"; r=$?; [ $r = 0 ] || { [ $r -ge 128 ] && echo "FAIL  ended by signal $((r - 128))"; fails=1; }; else echo "FAIL  build"; fails=1; fi
[ -z "${FQ_TREE:-}" ] || exit $fails
[ $fails = 0 ] || { echo "test-finderquiet.sh: FAILED (no altered copies)"; exit 1; }
echo "== made-to-fail copies"
broken() {   # NAME FILE FROM TO, a word of the row that must see it
  k=$((k + 1)); local d="$W/b$k"; copy "$d"
  FROM="$3" TO="$4" perl -0777 -pi -e 'BEGIN { $f = $ENV{FROM}; $t = $ENV{TO} } s/\Q$f\E/$t/' "$d/statusbar/$2"
  if cmp -s "$R/statusbar/$2" "$d/statusbar/$2"; then echo "FAIL  $1: the copy did not change"; fails=1; return; fi
  build "$d" > "$d/build.txt" 2>&1 || { head -5 "$d/build.txt"; echo "FAIL  $1: the copy does not build"; fails=1; return; }
  perl -e 'alarm 120; exec @ARGV' "$d/t" > "$d/out.txt" 2>&1
  if ! grep -q '^test-finderquiet: ' "$d/out.txt"; then echo "FAIL  $1: the copy did not run to its end"; tail -5 "$d/out.txt"; fails=1
  elif grep "^FAIL" "$d/out.txt" | grep -q "$5"; then echo "PASS  $1: caught ($(grep -c '^FAIL' "$d/out.txt") rows)"
  else echo "FAIL  $1: not caught by its row"; grep '^FAIL' "$d/out.txt"; fails=1; fi
  rm -rf "${d:?}"
}
P=FinderProgress.h; A=FinderArchive.h
broken "it comes with the keys" $P 'DMNativeQuietly(YES, ^{ [gProgressWindow show]; })' '[gProgressWindow show]' 'goes on being typed'
broken "it goes as any window does" $P 'DMNativeQuietly(!DMNativeInUse(self), ^{ [super close]; });' '[super close];' 'comes before it'
broken "it does not wait for a question" $P ' || DMProgressWaits())))' ')))' 'the progress window waits'
broken "it is next in line" $P '- (BOOL)dm_comesLast { return YES; }' '- (BOOL)dm_comesLast { return NO; }' 'not the progress window'
broken "it never hands on" $P 'DMNativeQuietly(!DMNativeInUse(self), ^{ [super close]; });' 'DMNativeQuietly(YES, ^{ [super close]; });' 'the window behind it is'
broken "what went wrong is said aloud" $P 'DMNativeQuietly(!DMProgressMayShow() || (gNativeActive != w && DMNativeTypedIn(gNativeActive)), say);' 'say();' 'the app keeps the keys'
broken "... and over the typing next door" $P ' || (gNativeActive != w && DMNativeTypedIn(gNativeActive))' '' 'the typing goes on'
broken "a password is asked for aloud" $A 'if (here) DMNativeQuietly(YES, ^{' 'if (here) DMNativeQuietly(NO, ^{' 'the question is there'
broken "a password is asked for over a name" $A 'if (DMNativeTypedIn(w) &&' 'if (0 && DMNativeTypedIn(w) &&' 'the question waits'
broken "a job without a window speaks over the app (up to 1.9.5.3)" $N 'if (gNativeQuiet || MSBDKeysLocked()) DMFinderSayQuietly' 'if (0) DMFinderSayQuietly' 'nothing comes over that'
broken "its small window takes the keys" FinderEdit.h '    DMNativeQuietly(YES, ^{
        [a show];' '    DMNativeQuietly(NO, ^{
        [a show];' 'the keys stay'
broken "a question behind another window stays there (up to 1.9.5.3)" $P ' || (now && !DMNativeInUse(gProgressWindow)))' ')' 'its question brings it on top'
broken "a stopped job asks after all (up to 1.9.5.3)" $A '    if (atomic_load(&task->stop)) { task.asks = NO; task.drop = nil; answer(nil); return; }' '' 'a job is stopped while its question waits'
broken "a sheet that is answered already counts" $A ' && (((DMNativeSheet *)v).then || ((DMNativeSheet *)v).cancelled)) free = NO;' ') free = NO;' 'in the same window'
broken "a sheet takes the keys, quiet or not" $N 'if (sh.field && !quiet)' 'if (sh.field)' 'the question is there'
broken "a question from the Dock stays behind" $A ' : DMTaskFresh(task);   //' ' : NO;   //' 'comes in front, with the keys'
broken "a large archive's question stays behind" $A 'DMFinderSeen(ws) || !DMTaskFresh(t)' 'YES' 'its question comes in front too'
broken "a large archive's question takes the keys" $A 'DMFinderSeen(ws) || !DMTaskFresh(t)' '!DMTaskFresh(t)' 'the active window stays that'
broken "a question much later comes in front" $P 'CACurrentMediaTime() - t.began < 5.0 && ' '' 'much later'
broken "a question comes in front of another app" $P ' && t->app == (__bridge const void *)DMActiveApp()' '' 'another app by now'
broken "a question comes in front of a name" $P 'if (MSBDKeysLocked() || DMNativeTypedIn(gNativeActive)) return NO;' '' 'while a name is typed'
broken "nothing leads to a question" $N 'if (asks && [gNativeWindows containsObject:asks]) DMProgressToFront();' 'if (asks) {}' 'leads to it'
broken "a mouse is a finger" $N ' && !DMNativePointerPress(t); _pressSerial' '; _pressSerial' "a mouse's or trackpad's"
[ $fails = 0 ] && echo "test-finderquiet.sh: all checks pass" || { echo "test-finderquiet.sh: FAILED"; exit 1; }
