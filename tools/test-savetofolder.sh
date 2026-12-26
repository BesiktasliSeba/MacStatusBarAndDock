#!/bin/bash
# FEATURE: finder-native
# test-savetofolder.sh -- Save Downloads To keeps to the folder that was chosen, and does nothing while the row says Downloads: SpringBoard's side and Finder's
# move run together (test-savetofolder.m), under ASan + UBSan, also onto a second small disk; then faults that must be caught.
# F6_ROOT: another tree's statusbar/ and common/ to run the same rows on (then without the faults).
cd "$(dirname "$0")" || exit 1
ROOT=$(cd "${F6_ROOT:-..}" && pwd) || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-savetofolder.XXXXXX") || exit 1
VOL=""
finish() { [ -n "$VOL" ] && hdiutil detach "$VOL" -force >/dev/null 2>&1; chmod -R u+rwx "${W:?}" 2>/dev/null; rm -rf "${W:?}"; }
trap finish EXIT
fails=0
MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror -Wno-unused-function -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
ASAN=(-O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer)
export ASAN_OPTIONS=detect_leaks=0

tree() {   # $1: a folder with its own copy of what is built (the faults are put in there)
  mkdir -p "$1/statusbar" "$1/common" && cp "$ROOT"/statusbar/*.h "$ROOT/statusbar/MSBDDownloadPlace.m" "$1/statusbar/" && cp "$ROOT"/common/*.h "$1/common/" &&
    sed '/^#undef DMFinderCoordinated$/d' "$ROOT/statusbar/MSBDNativeWindowFinder.m" >"$1/statusbar/MSBDNativeWindowFinder.m"   # (the coordinator's turn is the moment before the move: asked of the test there too)
}
finder() { xcrun clang "${MFLAGS[@]}" "${@:3}" -c "$1/statusbar/MSBDNativeWindowFinder.m" -o "$2"; }
run() {   # $1: the tree, $2: Finder's object file, the rest: flags. Builds the rows with that tree's SpringBoard side and runs them
  local d=$1 o=$2; shift 2
  xcrun clang "${MFLAGS[@]}" "$@" -DF6_PLACE="\"$d/statusbar/MSBDDownloadPlace.m\"" -DF6_RULES="\"$d/common/DownloadPlace.h\"" -c test-savetofolder.m -o "$d/test.o" && xcrun clang "${MFLAGS[@]}" "$@" "${LFLAGS[@]}" "$o" "$STUBS" "$d/test.o" -o "$d/t" || return 99
  "$d/t" "$d/run" ${VOL:+"$VOL/$(basename "$d")"}
}
if command -v hdiutil >/dev/null 2>&1 && hdiutil create -size 230m -type SPARSE -fs HFS+ -volname "savetofolder$$" -quiet "$W/v" 2>/dev/null; then
  mkdir "$W/vol" && hdiutil attach "$W/v.sparseimage" -mountpoint "$W/vol" -nobrowse -quiet && VOL="$W/vol"
fi

echo "== the rows (ASan + UBSan)"
STUBS="$W/stubs-asan.o"; tree "$W/real"
xcrun clang "${MFLAGS[@]}" "${ASAN[@]}" -c MSBDNativeTestStubs.m -o "$STUBS" && finder "$W/real" "$W/finder-asan.o" "${ASAN[@]}" && { [ -z "$VOL" ] || mkdir "$VOL/real"; } || { echo "FAIL  build"; exit 1; }
run "$W/real" "$W/finder-asan.o" "${ASAN[@]}" >"$W/out" 2>&1; rc=$?
grep -E '^(PASS|FAIL|SKIP|--|[0-9]+ passed)|error:|runtime error|ERROR: Addr' "$W/out"
[ $rc = 0 ] && ! grep -q 'runtime error' "$W/out" || { fails=1; [ $rc = 1 ] || tail -15 "$W/out"; }
[ -n "$F6_ROOT" ] && exit $fails

echo "== faults that must be caught"
# One build with every fault in it, each asleep until F6_FAULT names it (building Finder's part once for each took minutes). With none awake every row passes.
tree "$W/faults"; cat >"$W/faults.pl" <<'EOF'
my ($dir, %text) = @ARGV; my %in = (F => "$dir/statusbar/MSBDNativeWindowFinder.m", P => "$dir/statusbar/MSBDDownloadPlace.m");
for my $k (keys %in) { local $/; open my $f, '<:utf8', $in{$k} or die; $text{$k} = <$f>; }
sub put { my ($k, $from, $to) = @_; my $n = () = $text{$k} =~ /\Q$from\E/g; $n == 1 or die "$n times instead of once: $from\n"; $text{$k} =~ s/\Q$from\E/$to/; }
my $asked = "static int F6Fault(int k) { static int m = -1; if (m < 0) { const char *e = getenv(\"F6_FAULT\"); m = e ? atoi(e) : 0; } return m == k; }\n";
put('F', 'static int DMFinderClone(', $asked . 'static int DMFinderClone(');
put('F', 's->up = box ? MSBDWayInto(', 's->up = F6Fault(1) ? DMFinderHold(src.stringByDeletingLastPathComponent, &from) : box ? MSBDWayInto(');
put('F', '(r = DMFinderPlaceName(s->up, a, d->up, b))', '(r = F6Fault(2) ? DMFinderPlaceName(AT_FDCWD, s.path.fileSystemRepresentation, AT_FDCWD, d.path.fileSystemRepresentation) : DMFinderPlaceName(s->up, a, d->up, b))');
put('F', 'if (renameatx_np(from, a, into, b, RENAME_EXCL) == 0)', 'if ((F6Fault(3) ? renameat(from, a, into, b) : renameatx_np(from, a, into, b, RENAME_EXCL)) == 0)');
put('F', 'if (!file || (fstatat(', 'if (F6Fault(4) || !file || (fstatat(');
put('F', 'openat(h->up, half, O_RDONLY | O_NOFOLLOW |', 'openat(h->up, half, O_RDONLY | (F6Fault(5) ? 0 : O_NOFOLLOW) |');
put('F', 'if (r) DMFinderRemoveAt(h->up, half, YES); else', 'if (r) { if (!F6Fault(6)) DMFinderRemoveAt(h->up, half, YES); } else');
put('F', 'd->up, DMFinderLeaf(d), CLONE_NOFOLLOW)', 'd->up, DMFinderLeaf(d), F6Fault(7) ? 0 : CLONE_NOFOLLOW)');
put('F', 'BOOL may = item && ', 'BOOL may = (item || F6Fault(8)) && ');
put('F', 'if (!r) r = DMFinderWrittenOut(h);', 'if (!r && !F6Fault(9)) r = DMFinderWrittenOut(h);');
put('F', ' && S_ISLNK(st.st_mode)) unlinkat(d->up, b, 0);', ' && S_ISLNK(st.st_mode) && !F6Fault(10)) unlinkat(d->up, b, 0);');
put('F', '(same || DMFinderCanWriteInto(into))', '((same && !F6Fault(12)) || F6Fault(11) || DMFinderCanWriteInto(into))');
put('P', 'static NSString *DPGrant(NSString *dir) {', $asked . 'static NSString *DPGrant(NSString *dir) {');
put('P', 'BOOL stays = atomic_load(&gDPMode) == MSBDSaveToDownloads && !r[@"done"];', 'static NSMutableSet *look; static int then; if (look != touched) { look = touched; then = atomic_load(&gDPMode); }
    BOOL stays = !F6Fault(21) && (F6Fault(22) ? then : atomic_load(&gDPMode)) == MSBDSaveToDownloads && !r[@"done"];');
put('P', '    } else if (stays) {', '    } else if (stays) { if (F6Fault(23)) return;');
put('P', '!(stays && r[@"file"])) return;', '!(stays && (r[@"file"] || F6Fault(24)))) return;');
put('P', 'if (check == MSBDSaveToMove || check == MSBDSaveToNoAccess) DPSay(file, @"Save', 'if (!F6Fault(31) && (check == MSBDSaveToMove || check == MSBDSaveToNoAccess)) DPSay(file, @"Save');
put('P', 'if (stays && (r[@"mark"] || r[@"why"])) {', 'if (stays && ((r[@"mark"] && !F6Fault(32)) || (r[@"why"] && !F6Fault(33)))) {');
put('P', 'return box ? MSBDWayInto(', 'return F6Fault(25) && box ? open([box stringByAppendingPathComponent:kMSBDSaveToRecordFolder].fileSystemRepresentation, O_RDONLY) : box ? MSBDWayInto(');
put('P', 'openat(notes, name.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW |', 'openat(notes, name.fileSystemRepresentation, O_RDONLY | (F6Fault(26) ? 0 : O_NOFOLLOW) |');
put('P', "    unlinkat(notes, note.fileSystemRepresentation, 0);   //", "    if (F6Fault(27)) unlink(MSBDSaveToRecordPath(container, r[\@\"id\"]).fileSystemRepresentation); else unlinkat(notes, note.fileSystemRepresentation, 0);   //");
put('P', 'DPGrant(real)', 'DPGrant(F6Fault(28) ? dir : real)');
put('P', 'return at.isAbsolutePath && ', 'return !F6Fault(29) && at.isAbsolutePath && ');
put('P', 'if ([e.domain isEqualToString:NSCocoaErrorDomain] ', 'if (!F6Fault(30) && [e.domain isEqualToString:NSCocoaErrorDomain] ');
for my $k (keys %in) { open my $f, '>:utf8', $in{$k} or die; print $f $text{$k}; }
EOF
STUBS="$W/stubs.o"; D="$W/faults"
/usr/bin/perl "$W/faults.pl" "$D" && xcrun clang "${MFLAGS[@]}" -O0 -c MSBDNativeTestStubs.m -o "$STUBS" && finder "$D" "$D/finder.o" -O0 && { [ -z "$VOL" ] || mkdir "$VOL/faults"; } || { echo "FAIL  build"; exit 1; }
run "$D" "$D/finder.o" -O0 >"$D/out" 2>&1 && echo "PASS  every fault asleep: $(tail -1 "$D/out")" || { echo "FAIL  every fault asleep"; grep '^FAIL' "$D/out"; fails=1; }
fault() {   # its number, what. On the second disk too, each in a folder of its own
  [ -z "$VOL" ] || mkdir "$VOL/$1"; mkdir "$W/f$1"
  F6_FAULT=$1 "$D/t" "$W/f$1/run" ${VOL:+"$VOL/$1"} >"$W/f$1/out" 2>&1; local rc=$?
  if [ $rc = 0 ]; then case "$2" in *"(another disk)"*) [ -n "$VOL" ] || { echo "SKIP  no second disk: $2"; return; };; esac; echo "FAIL  not caught: $2"
  elif [ $rc = 1 ]; then echo "PASS  caught ($(grep -c '^FAIL' "$W/f$1/out") rows): $2"; else echo "FAIL  ended with $rc: $2"; fi
}
n=0
while IFS='|' read -r k what; do fault "$k" "$what" >"$W/fault-$k.txt" 2>&1 </dev/null & n=$((n + 1)); [ $((n % 2)) = 1 ] || wait; done <<'EOF'
1|the app's Downloads opened by its name
2|moved by the two names
3|over a file that took the name
4|an alias put into the chosen folder
5|an alias copied into the chosen folder
6|a half that is left
7|a copy made where an alias leads
8|a folder on the way taken for an item (another disk)
9|a disk that could not write is not heard (another disk)
10|an alias stays when its old name is taken
11|any folder at all
12|a new name in place asks another rule
21|the row in Settings is not asked
22|the row is asked at the start of the look only
23|what ended meanwhile is caught up later
24|a note of a running download thrown away
25|the notes' folder opened by its name
26|a note that is an alias is read
27|a note deleted by its name
28|the right goes by the name in the note
29|where the right leads is not looked at
30|a respring drops the note
31|the file stays in Downloads without a word
32|one with a folder from Other... stays without a word
33|an app's own words in our dialog while the row says Downloads
EOF
wait; for k in 1 2 3 4 5 6 7 8 9 10 11 12 21 22 23 24 25 26 27 28 29 30 31 32 33; do cat "$W/fault-$k.txt"; done >"$W/faults.out"
cat "$W/faults.out"; [ "$(grep -c '^PASS\|^SKIP' "$W/faults.out")" = 25 ] || fails=1

echo "== the source"
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "SpringBoard's side has no step by a path: no unlink, rename, open or write of the file manager" "! grep -nE '[^a-z_](unlink|rename|open|fopen|lstat)\(|removeItem|moveItem|copyItem|writeToFile|contentsOfDirectory|MSBDSaveToRecord(Read|Paths|Add|Write|Drop)\(' $ROOT/statusbar/MSBDDownloadPlace.m | grep -v 'lstat(d.fileSystemRepresentation'"
check "Finder's side has none either" "sed -n '/^static int DMFinderPlaceName/,/^static void (\*gFinderDesktopFoldersChanged/p' $ROOT/statusbar/MSBDNativeWindowFinder.m >$W/fn && [ \$(wc -l <$W/fn) -gt 40 ] && ! grep -nE '[^a-z_](unlink|rename|open|lstat|stat)\(|removeItem|moveItem|copyItem|MSBDSaveToMoveFile' $W/fn"
check "the app moves its own file only while the row says so" "grep -q 'static void MABDPTell(NSDictionary \*r) { if (MABDPOn() && r\[@\"mark\"\]' ../appbridge/DownloadPlaceBridge.m && [ \$(grep -c 'if (MABDPOn()) MABDPMoveOwn(' ../appbridge/DownloadPlaceBridge.m) = 1 ] && [ \$(grep -c 'MABDPMoveOwn(r' ../appbridge/DownloadPlaceBridge.m) = 2 ]"
[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
