#!/bin/bash
# FEATURE: desktop-notes
# test-emptylist.sh: a list that is empty for now, or could not be read once, is not taken for a choice (1.9.5, two of the guards and defaults that acted
# on a harmless moment): the Dock's Downloads stored its app list empty when no browser had a Downloads folder yet, and the desktop forgot every icon's
# place after one listing of its folder that failed. The real functions, cut out (test-emptylist.m), then made-to-fail copies.
# EML_DL=<dock/Downloads.m> EML_DN=<statusbar/MSBDDesktopNotes.m>: other copies, e.g. those of 1.9.4: the test must fail on them.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
DL=${EML_DL:-../dock/Downloads.m}; DN=${EML_DN:-../statusbar/MSBDDesktopNotes.m}
rc=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
run() {   # $1 Downloads.m, $2 MSBDDesktopNotes.m, $3 dir: 0 all pass, 1 a check fails, 2 it does not build
  rm -rf "${3:?}"; mkdir -p "$3/apps"
  cp test-emptylist.m "$3/" && fn "$1" 'static NSArray<NSString *> *DMChosenApps(void) {' > "$3/chosen-real.inc" && fn "$2" '- (void)dm_savePlaces {' > "$3/places-real.inc"
  [ -s "$3/chosen-real.inc" ] && [ -s "$3/places-real.inc" ] || { echo "a function is not found"; return 2; }
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-undef -Werror -I ../common -framework Foundation -o "$3/run" "$3/test-emptylist.m" 2> "$3/cc.txt" || { head -8 "$3/cc.txt"; return 2; }
  "$3/run" "$3/apps"
}
run "$DL" "$DN" "$W/real" || rc=1
[ -z "${EML_DL:-}${EML_DN:-}" ] || exit $rc
mtf() {   # $1 name, $2 dl or dn, $3 a sed command: the test must fail on the copy
  local a=$DL b=$DN f; [ "$2" = dl ] && f=$DL || f=$DN
  sed "$3" "$f" > "$W/copy.m"; if cmp -s "$W/copy.m" "$f"; then echo "FAIL  made-to-fail ($1): the copy did not change"; rc=1; return; fi
  [ "$2" = dl ] && a=$W/copy.m || b=$W/copy.m
  run "$a" "$b" "$W/mtf" > "$W/out.txt"; case $? in 1) echo "PASS  made-to-fail ($1): caught";; 0) echo "FAIL  made-to-fail ($1): the checks still pass"; rc=1;; *) cat "$W/out.txt"; echo "FAIL  made-to-fail ($1): did not build"; rc=1;; esac
}
mtf "the empty list stored (up to 1.9.4)" dl '/^    if (!seed.count) return seed;/d'
mtf "the empty list of 1.9.4 taken for a choice (1.9.5)" dl 's/^        if (\[stored isKindOfClass:\[NSArray class\]\] \&\& !\[stored count\]) {/        if (0) {/'
mtf "the empty list passed over, not taken away" dl '/^            CFPreferencesSetValue(CFSTR("downloadApps"), NULL, /d'
mtf "every empty list counts as not chosen, for good" dl '/^        CFPreferencesSetValue(CFSTR("downloadAppsLooked"), /d'
mtf "the list never stored" dl 's/^    if (!seed.count) return seed;/    return seed;/'
mtf "a failed listing forgets the places (up to 1.9.4)" dn 's/^    if (!_folderMissing \&\& !_listFailed) {/    if (!_folderMissing) {/'
mtf "a missing folder forgets them" dn 's/^    if (!_folderMissing \&\& !_listFailed) {/    if (!_listFailed) {/'
mtf "nothing is ever forgotten" dn 's/^    if (!_folderMissing \&\& !_listFailed) {/    if (0) {/'
grep -q '^    if (!_folderMissing && !_listFailed && _items' ../statusbar/MSBDDesktopDisplay.h && echo "PASS  a display's desktop goes by the same rule" || { echo "FAIL  a display's desktop goes by another rule"; rc=1; }
[ $rc = 0 ] && echo "test-emptylist: all pass" || echo "test-emptylist: FAILED"
exit $rc
