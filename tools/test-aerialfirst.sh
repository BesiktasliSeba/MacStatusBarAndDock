#!/bin/bash
# test-aerialfirst.sh: the user's own Aerial settings and app lists survive a SpringBoard that ends in the middle of the first start with Aerial 5 as the
# engine: the real code of that pass and of the give-back (statusbar/MSBDLegacyEngines.x, test-aerialfirst.m), ended at each of its writes; broken copies.
# AFT_X=<file>: another MSBDLegacyEngines.x, e.g. that of 1.9.5 (the test must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
X=${AFT_X:-../statusbar/MSBDLegacyEngines.x}; rc=0
awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: AerialHeld\.h ====$/{exit} f{print}' "$X" > "$W/AerialHeld.h"
build() {   # $1 MSBDLegacyEngines.x
  { grep '^static NSString \*const kA5DataDir = \|^static NSString \*const kA5BackupDir = ' "$1" | sed "s|/var/jb|$W|"
    grep '^static NSArray<NSString \*> \*DMA5ListFiles(void) {' "$1"
    for f in 'static void DMAerial5SwallowPrefs(NSString *why) {' 'static void DMAerial5GiveBackPrefs(NSString *why) {'; do awk -v h="$f" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; done | sed 's/writeToFile:/simWriteToFile:/g'; } > "$W/aerialfirst.inc"
  clang -fobjc-arc -fobjc-arc-exceptions -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -I"$W" -framework Foundation -o "$W/t" test-aerialfirst.m 2> "$W/cc.txt"
}
export AFT_DIR=$W
build "$X" || { head -20 "$W/cc.txt"; echo "FAIL  test-aerialfirst.m does not build"; exit 1; }
"$W/t" || rc=1
[ -z "${AFT_X:-}" ] || exit $rc
echo "== made-to-fail copies"
export AFT_QUIET=1
n=0
bad() {   # $1 what, $2 sed
  n=$((n + 1)); sed -E "$2" "$X" > "$W/bad.x"
  if cmp -s "$X" "$W/bad.x"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/bad.x"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if "$W/t" > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "the lists are emptied before the copy of the settings is written, and taken as they are (1.9.5)" 's/&& now\.count\) toEmpty\[name\] = now;/\&\& now.count) { [@[] writeToFile:[kA5DataDir stringByAppendingPathComponent:name] atomically:YES]; }/; s/^        NSMutableArray \*merged = \[\[NSArray arrayWithContentsOfFile:saved\] \?: @\[\] mutableCopy\];$/        NSMutableArray *merged = [NSMutableArray array];/'
bad "the kept list is written over, not added to" 's/^        NSMutableArray \*merged = \[\[NSArray arrayWithContentsOfFile:saved\] \?: @\[\] mutableCopy\];$/        NSMutableArray *merged = [NSMutableArray array];/'
bad "the lists are never emptied" 's/^    for \(NSString \*name in toEmpty\) .*$//'
bad "the lists are not given back" 's/else if \(!\[saved writeToFile:path atomically:YES\]\) written = NO;/else if (0) {}/'
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-aerialfirst: PASS" || echo "test-aerialfirst: FAIL"
exit $rc
