#!/bin/bash
# test-spotfolders.sh: Spotlight's "Desktop and Downloads" (statusbar/MSBDSystemUtilities.m) also watches a Desktop or Downloads folder that is made after the
# respring, or made again: the real code on real folders (test-spotfolders.m, about 14 s), and made-to-fail copies, run side by side.
# SPF_M=<file>: another MSBDSystemUtilities.m, e.g. that of 1.9.5 (the test must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
M=${SPF_M:-../statusbar/MSBDSystemUtilities.m}; rc=0
build() {   # $1 MSBDSystemUtilities.m, $2 a folder: its iCloud Drive is there too
  mkdir -p "$2/base"
  { grep '^static BOOL SFIsDir(' "$1"; for f in 'static NSArray<NSString *> *SFFolders(' 'static NSArray<NSString *> *SFRoots('; do awk -v h="$f" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; done
    grep '^static NSMutableDictionary<NSString \*, dispatch_source_t> \*gSFWatches;' "$1"
    awk '/^static BOOL SFWatch\(/ {f=1} f {print} f && /^}/ {exit}' "$1"; awk '/^static .*SFWatchFolders\(BOOL on\) \{/ {f=1} f {print} f && /^}/ {exit}' "$1"; } | sed "s|/var/mobile/Library/Mobile Documents/com~apple~CloudDocs|$2/base/cloud|" > "$2/spotfolders.inc"
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -I"$2" -framework Foundation -o "$2/t" test-spotfolders.m 2> "$2/cc.txt"
}
run() { SPF_DIR="$1/base" SPF_CLOUD="$1/base/cloud" "$1/t"; }
mkdir "$W/new"; build "$M" "$W/new" || { head -20 "$W/new/cc.txt"; echo "FAIL  test-spotfolders.m does not build"; exit 1; }
run "$W/new" || rc=1
[ -z "${SPF_M:-}" ] || exit $rc
echo "== made-to-fail copies"
export SPF_QUIET=1
n=0; names=()
bad() {   # $1 what, $2 sed: built here, run below together
  n=$((n + 1)); mkdir "$W/$n"; sed -E "$2" "$M" > "$W/$n/bad.m"; names[$n]=$1
  if cmp -s "$M" "$W/$n/bad.m"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/$n/bad.m" "$W/$n"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/$n/cc.txt"; rc=1; return; fi
  { run "$W/$n" > "$W/$n/out" 2>&1; echo $? > "$W/$n/rc"; } &
}
bad "where they stand is not watched (1.9.5)" 's/if \(!gSFWatches\[root\]\) SFWatch\(root, /if (0) SFWatch(root, /'
bad "a folder that went away keeps its watch (1.9.5)" 's/if \(s \&\& \(dispatch_source_get_data\(s\) .*$/if (0) {/'
bad "a folder made later is not looked at" 's/SFScanFolder\(folder, @"made"\);/(void)folder;/'
bad "a folder is watched once more at each change" 's/if \(!gSFWatches\[folder\] \&\& SFWatch/if (SFWatch/'
bad "watches stay when the switch goes off" 's/dispatch_source_cancel\(s\); \[gSFWatches removeAllObjects\]/(void)s; [gSFWatches removeAllObjects]/'
wait
for i in $(seq 1 $n); do
  [ -f "$W/$i/rc" ] || continue
  if [ "$(cat "$W/$i/rc")" = 0 ]; then echo "FAIL  made-to-fail: not caught: ${names[$i]}"; rc=1; else echo "PASS  caught: ${names[$i]} ($(grep -c '^FAIL' "$W/$i/out"))"; fi
done
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-spotfolders: PASS" || echo "test-spotfolders: FAIL"
exit $rc
