#!/bin/bash
# FEATURE: finder-native
# test-finderedit.sh: a Mac Finder's everyday file work in a real Finder window (Mac Catalyst): the question when a name is taken, Redo, Move Item Here,
# New Folder with Selection, Rename N Items, a new extension, aliases, the keys, the progress window; and archives opened, made and looked into through
# the real msbdarchive. Finder's own module, built with the iPad's user folder replaced by a folder of this test. Then copies of the module's files with
# one fault each: every one must build and be caught. QUICK=1: without the copies.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); H=$(mktemp -d /tmp/msbdfed.XXXXXX); trap 'rm -rf "${W:?}" "${H:?}" "${H:?}".*' EXIT
MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -O0 -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-const-variable
  -Werror=implicit-function-declaration -Werror=objc-method-access -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1 -DMSBD_ARCH_TEST=1 "-DMSBD_FINDER_OTHER_DISK(a,b)=KOtherDisk(a,b)")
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
xcrun clang "${MFLAGS[@]}" -c MSBDNativeTestStubs.m -o "$W/stubs.o" & s=$!
helper() {   # the real msbdarchive, for this Mac
  . ./archive-lib.sh
  archive_lib "$W/lib" -O1 && xcrun clang -O1 -c -DMSBD_ARCH_TEST "${ARCH_INC[@]}" -o "$W/e.o" ../archivehelper/Engine.c && xcrun clang -O1 -c -o "$W/n.o" ../archivehelper/Names.c \
  && xcrun clang -O1 -fobjc-arc -DMSBD_ARCH_TEST "${ARCH_INC[@]}" -o "$W/msbdarchive" ../archivehelper/main.m "$W/e.o" "$W/n.o" "$W/lib/libla.a" "${ARCH_LIBS[@]}" -framework Foundation
}
helper > "$W/helper.txt" 2>&1 & h=$!
printf secret > "$W/secret.txt"; (cd "$W" && zip -q -P "Secret 1" locked.zip secret.txt; mkdir -p l/Project && echo in > l/Project/in.txt && ln -s .. l/Project/up && cd l && zip -q -r -y ../links.zip Project)
python3 -I -c 'import sys, zipfile
z = zipfile.ZipFile(sys.argv[1], "w")
for i in range(610): z.writestr("/".join(["a%d" % i] + ["b"] * 198 + ["f"]), "")   # (200 parts: a name with more is left out, MSBD_ARCH_DEPTH)
z.close()' "$W/deep.zip"
python3 -I -c 'import os, sys, zipfile
z = zipfile.ZipFile(sys.argv[1], "w")
for i in range(20000): z.writestr("f%d.bin" % i, os.urandom(1024))
z.close()' "$W/many.zip"   # (large enough that a respring comes in the middle of it, 706)

one() {   # one NAME: the module of $W/NAME/ built with its own folder and run; its words in $W/NAME.txt
  local n=$1 h="$H.$1" d="$W/$1"; mkdir -p "$h"   # (as deep as the iPad's /var/mobile, two folders: the module counts a path's parts)
  cp "$W/locked.zip" "$W/links.zip" "$W/deep.zip" "$W/many.zip" "$h/"
  for f in "$d"/statusbar/MSBDNativeWindowFinder.m "$d"/statusbar/MSBDNativeWindowFinder.h "$d"/statusbar/Finder*.h "$d"/statusbar/ArchiveChannel.h; do sed -i '' -e "s|@\"/private/var\"|@\"/private/tmp\"|; s|@\"/private/var/\"|@\"/private/tmp/\"|; s|/var/mobile|$h|g" "$f"; done
  if xcrun clang "${MFLAGS[@]}" -include-pch "$W/pch.h.pch" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m.o" 2> "$W/$n.cc" \
     && xcrun clang "${MFLAGS[@]}" -DKHOME="\"$h\"" -c test-finderedit.m -o "$d/t.o" 2>> "$W/$n.cc" \
     && xcrun clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$d/m.o" "$d/t.o" "$W/stubs.o" -o "$d/bin" 2>> "$W/$n.cc"; then
    T=170; [ "${2:-}" = many ] && T=400   # (thousands of files)
    perl -e 'alarm shift; exec @ARGV' $T "$d/bin" $2 > "$W/$n.txt" 2>&1; echo $? > "$W/$n.rc"
  else echo build > "$W/$n.rc"; fi
  rm -rf "${h:?}"
}
copy() { mkdir -p "$W/$1/statusbar"; cp ../statusbar/*.h ../statusbar/MSBDNativeWindowFinder.m "$W/$1/statusbar/"; cp -R ../common "$W/$1/common"; }
wait $s || { echo "FAIL  the stand-ins did not build"; exit 1; }
wait $h || { echo "FAIL  msbdarchive did not build"; tail -5 "$W/helper.txt"; exit 1; }
fails=0
copy real; copy arch; copy many; one real & one arch "$W/msbdarchive" & one many many & wait
for n in real arch many; do
  [ "$(cat "$W/$n.rc")" = build ] && { echo "FAIL  Finder did not build for the Mac"; head -12 "$W/$n.cc"; exit 1; }
  [ -s "$W/$n.cc" ] && { echo "FAIL  warnings:"; head -6 "$W/$n.cc"; fails=1; }
  cat "$W/$n.txt"; [ "$(cat "$W/$n.rc")" = 0 ] || { echo "FAIL  $n (rc $(cat "$W/$n.rc"))"; fails=1; }
done
[ $fails = 0 ] || { echo "the altered copies are not tried; test-finderedit: FAILED"; exit 1; }
[ -n "$QUICK" ] && { echo "ALL PASS (without the altered copies)"; exit 0; }

names=(); k=0
broken() {   # NAME FILE FROM TO [arch|many]: the line that stands there, and what the copy has in its place
  copy "$1"; local F="$W/$1/statusbar/$2"
  FROM="$3" TO="$4" perl -0777 -i -pe 'BEGIN { $f = $ENV{FROM}; $t = $ENV{TO} } s/\Q$f\E/$t/' "$F"
  names+=("$1")
  if cmp -s "../statusbar/$2" "$F"; then echo gone > "$W/$1.rc"; return; fi
  local a=; case "${5:-}" in many) a=many;; ?*) a=$W/msbdarchive;; esac   # (which run must catch it)
  FIRST_ONLY=1 one "$1" $a & k=$((k + 1)); [ $((k % ${TEST_JOBS:-3})) -eq 0 ] && wait
}
N=MSBDNativeWindowFinder.m
broken livesel     $N 'for (NSString *x in [[_sel array] copy])' 'for (NSString *x in [_sel array])' many
broken poolrun    $N 'for (NSString *src in paths) @autoreleasepool {' 'for (NSString *src in paths) {' many
broken poolundo   $N 'for (NSArray *pr in [pairs reverseObjectEnumerator]) @autoreleasepool {' 'for (NSArray *pr in [pairs reverseObjectEnumerator]) {' many
broken pooldelete $N 'for (NSString *p in paths) @autoreleasepool { if (atomic_load' 'for (NSString *p in paths) { if (atomic_load' many
broken poolempty  $N 'for (NSString *x in all) @autoreleasepool {' 'for (NSString *x in all) {' many
broken pooltree   $N 'for (NSString *k in kids) @autoreleasepool {   // (a folder in it' 'for (NSString *k in kids) {   // (a folder in it' many
broken poolredo   FinderEdit.h 'for (NSArray *r in list) @autoreleasepool {' 'for (NSArray *r in list) {' many
broken poolrename FinderEdit.h 'for (NSArray<NSNumber *> *st in MSBDRenameSteps(was, now)) @autoreleasepool {' 'for (NSArray<NSNumber *> *st in MSBDRenameSteps(was, now)) {' many
broken poolalias  FinderEdit.h 'for (DMFinderItem *it in items) @autoreleasepool {' 'for (DMFinderItem *it in items) {' many
broken poolgroup  FinderEdit.h 'for (NSString *p in paths) @autoreleasepool {
                    NSString *to' 'for (NSString *p in paths) {
                    NSString *to' many
broken ownpick    MSBDNativeWindowFinder.m '    _selectWhenListed = nil;   // (selected by hand' '    // (selected by hand'
broken noquestion FinderEdit.h '[left addObject:@{ @"path": p, @"title": [title copy], @"may": @(DMFinderMayReplace(there, p)) }];' ''
broken lostold    $N 'NSError *stays = e && old ? DMFinderReplacedBack(old, which, place, touched) : nil;' 'NSError *stays = nil;'
broken undoold    $N 'NSError *stays = pr.count > 2 ? DMFinderReplacedBack(pr[2], which, dst, touched) : nil;' 'NSError *stays = nil;'
broken ownnew     $N 'if (place && [ours containsObject:DMFinderFileKey(place) ?: @""]) place = nil;' ''
broken lateredo   $N 'if (redo.count && epoch == gFinderUndoEpoch) {' 'if (redo.count) {'
broken forall     FinderEdit.h 'all ? [left copy] : @[left[0]]' '@[left[0]]'
broken holds      FinderEdit.h '|| DMFinderInside(DMFinderRealItem(p), DMFinderRealItem(there))) return NO;' ') return NO;'
broken redonew    $N 'if (!gFinderRedoKeep) [gFinderRedo removeAllObjects];' ''
broken redoway    FinderEdit.h 'DMFinderSetOrigin(to, trash ? DMFinderNorm(from) : nil);' 'DMFinderSetOrigin(to, nil);'
broken clip       $N 'if ([kind isEqualToString:@"move"]) DMFinderClipboardFollow(pairs);' ''
broken groupback  FinderEdit.h '|| ([kind isEqualToString:@"group"] && src.length)' ''
broken casetaken  FinderEdit.h 'if (DMFinderTaken(to) && !DMFinderSameItem(a, to)) e =' 'if (DMFinderTaken(to)) e ='
broken problem    FinderEdit.h 'if (why) [DMFinderOr(ws) dm_askRename' 'if (0) [DMFinderOr(ws) dm_askRename'
broken keepext    FinderEdit.h 'then:^(NSString *t) { name_(kept); }' 'then:^(NSString *t) { name_(name); }'
broken goneorig   FinderEdit.h '|| S_ISLNK(st.st_mode)) {' ') { to = nil; } if (0) {'
broken lead       FinderEdit.h '        _lead = p;
' ''
broken anew       FinderEdit.h 'if (now - _typedAt > 1.0) _typed = nil;' ''
broken otherclick FinderEdit.h '|| [s dm_selectedItems].count != 1 || ![it.path isEqualToString:path]' ''
broken meter      $N 'gFinderMeter = (DMFinderMeter){ &task->stop, &task->done, 0 };' ''
broken oldmac     FinderProgress.h '%@ of %@ – %@", DMBytes(d), DMBytes(t), @(left)]' '%@ of %@ – %s", DMBytes(d), DMBytes(t), left]'
broken halfleft   $N '    if (cancelled || ioErr) unlinkat(d->up, DMFinderLeaf(d), 0);
    return cancelled ? DMFinderCancelled() : ' '    return '
broken asks       FinderEdit.h 'if (m == (C | S)) { [self emptyTrash]; return YES; }' 'if (m == (C | S)) { [self dm_emptyTrashNow]; return YES; }'
broken aliasicon  $N 'own.pathExtension.lowercaseString, side];' 'it.path.pathExtension.lowercaseString, side];'
broken goneold    $N 'if (![DMFinderFileKey(old) isEqualToString:which ?: @""]) return DMFinderError(' 'if (!DMFinderTaken(old)) return nil; if (0) return DMFinderError('
broken ownnamed   $N 'if (![DMFinderFileKey(old) isEqualToString:which ?: @""]) return DMFinderError(' 'if (!DMFinderTaken(old)) return DMFinderError('
broken onlyfirst  $N 'if (stays) [left addObject:stays.localizedDescription];   // (what' 'if (stays && !first) first = stays;   // (what'
broken caseback   $N 'to = DMFinderTaken(src) && !DMFinderSameItem(dst, src) ?' 'to = DMFinderTaken(src) ?'
broken caseagain  FinderEdit.h 'DMFinderTaken(dst) && !DMFinderSameItem(from, dst) ?' 'DMFinderTaken(dst) ?'
broken oneturn    $N 'if (!gFinderUndoBusy) return gFinderUndoBusy = YES;' 'return YES;'
broken counted    $N '{ gFinderCounted = YES; DMFinderPushUndo(' '{ DMFinderPushUndo('
broken closed     FinderEdit.h '^{ [DMFinderOr(ws) dm_askTakenOf:left into:dir replace:[NSMutableSet set] then:^' '^{ [ws dm_askTakenOf:left into:dir replace:[NSMutableSet set] then:^'
broken whichone   FinderEdit.h 'words(DMFinderShows(self, dir) ? nil : DMFinderFolderTitle(dir))' 'words(nil)'
broken readonly   $N 'DMFinderRemoveAt(d->up, DMFinderLeaf(d), YES)' 'DMFinderRemoveAt(d->up, DMFinderLeaf(d), NO)'
broken anyway     $N 'BOOL same = !was || [was isEqualToString:real],' 'BOOL same = YES,'
broken unjudged   $N 'DMFinderCanWriteInto(real) || DMFinderCanChange(at));' 'YES);'
broken taken      $N '(what == DM_TAKE ? DMFinderCanChange(at) : ' '(what == DM_TAKE ? YES : '
broken intotrash  $N 'DMFinderInTrash(real) ? DMFinderTrashNamed(f) : ' ''
broken atthejob   FinderEdit.h 'then:^(NSSet *r) { DMFinderClicked(click, ^{ go(r); }); }]; });' 'then:go]; });'
broken renamedjob FinderEdit.h 'DMFinderClicked(click, ^{
                    if (why)' 'DMFinderClicked(nil, ^{
                    if (why)'
broken onegone    FinderEdit.h 'if (!e && !as) e = less;' 'if (!e) e = less;'
broken offstays   $N ' || [w isKindOfClass:[DMProgressWindow class]]' ''
broken offcomes   FinderProgress.h 'if (!gFinderOn) return;' ''
broken resprung   $N 'for (DMTask *t in [gTasks copy]) [t dm_stop];' ''
broken lockedbar  FinderProgress.h '!MSBDKeysLocked() && ' ''
broken offasks    $N '|| ([w isMemberOfClass:[DMNativeWindow class]] && [w.appName isEqualToString:@"Finder"])' ''
broken archstays  $N ' DMArchBeforeRestart(archives);' '' arch
broken archruns   FinderArchive.h '[(MSBDArchJob *)w[0] stopWithin:0.7]; ' '' arch
broken linkarch   FinderArchive.h '!= MSBD_AK_NONE && lstat(path' '!= MSBD_AK_NONE && stat(path' arch
broken dots       FinderArchive.h 'f.secureTextEntry = YES;' '' arch
broken aliasgoes  $N 'if (DMFinderIsLink(it.path)) {' 'if (0) {'
broken aliasway   $N '|| [DMFinderReal(p) compare:DMFinderNorm(p) options:NSCaseInsensitiveSearch] != NSOrderedSame; }' '; }'
broken intrash    FinderArchive.h '|| !DMFinderCanWriteInto(real)' '' arch
broken swapped    FinderArchive.h 'if (![pl dm_still]) return no;' '' arch
broken byname     FinderArchive.h 'renameatx_np(pl->base, from, pl->dir, n, RENAME_EXCL)' 'renameatx_np(pl->base, from, AT_FDCWD, to.fileSystemRepresentation, RENAME_EXCL)' arch
broken deepnames  FinderArchive.h 'dirs.count >= DMARCH_FOLDERS || ' '' arch
broken onething   FinderArchive.h 'if (n == 1 && !keep) {' 'if (0) {' arch
broken linkout    FinderArchive.h 'if (n == 1 && !keep) {' 'if (n == 1) {' arch
broken followed   FinderArchive.h 'O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC' 'O_DIRECTORY | O_CLOEXEC' arch
broken asksalone  FinderArchive.h 'DMTaskAsks(task, on);' '' arch
wait
for n in "${names[@]}"; do
  case $(cat "$W/$n.rc") in
    gone) echo "FAIL  broken copy $n: its line is not there any more"; fails=1;;
    build) echo "FAIL  broken copy $n did not build"; head -4 "$W/$n.cc"; fails=1;;
    0) echo "FAIL  broken copy $n is not caught"; fails=1;;
    *) if grep -q '^FAIL' "$W/$n.txt"; then echo "PASS  broken copy $n is caught: $(grep -m1 '^FAIL' "$W/$n.txt" | cut -c7-110)"; else echo "FAIL  broken copy $n ended without a word (rc $(cat "$W/$n.rc"))"; tail -3 "$W/$n.txt"; fails=1; fi;;
  esac
done > "$W/end.txt"
cat "$W/end.txt"
[ $fails = 0 ] && echo "ALL PASS" || { echo "the failed rows once more:"; grep '^FAIL' "$W/end.txt" | head -6 | cut -c1-230; echo "test-finderedit: FAILED"; }
exit $fails
