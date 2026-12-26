#!/bin/bash
# test-ext15quit.sh: the iPadOS 15 TV desktop's red light (test-ext15quit.m: the real XTVClose and the real halves of a quit): an app opened again while its
# window goes waits for the quit's end instead of being ended by it, and a TV unplugged meanwhile does not lose the quit. Then made-to-fail copies.
# TREE=<another tree> runs the rows on that one (older code: no XTVQuitNext there, its stand-ins fill in).
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
fn() { awk -v s="$2" 'index($0, s) == 1 { on = 1 } on { print } on && (/^}/ || (index($0, s) == 1 && /}[ \t]*(\/\/.*)?$/)) { exit }' "$1"; }
cut_() {   # $1: folder, $2: the TV file, $3: the quit file
  { grep -E '^static (NSMutableDictionary<NSString \*, NSArray<NSNumber \*> \*> \*gAppEnding|NSString \*gQuitGoesOn);' "$3"
    fn "$3" 'static int DMAppEndingPid(NSString *bundleID) {'; fn "$3" 'static void DMNoteAppEnding(NSString *bundleID, int pid) {'; fn "$3" 'static BOOL DMAppIsEnding(NSString *bundleID) {'
    fn "$3" 'static void DMAppEndOver(NSString *bundleID, int pid) {'; fn "$3" 'static void DMQuitNoteLeaving(NSString *bundleID) {'; fn "$3" 'static void DMQuitGoesOn(NSString *bundleID, int asked) {'
    fn "$3" 'void MSBExt15ForceQuitBundle(NSString *bundle) {'; fn "$3" 'MSBD_INTERNAL int MSBExt15QuitLeaving('; fn "$3" 'MSBD_INTERNAL void MSBExt15QuitGoesOn('
    fn "$2" 'static void XTVQuitNext('; fn "$2" 'static void XTVClose(NSString *bundle) {'; } > "$1/ext15quit.inc"; }
go() { clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-objc-method-access -framework Foundation -framework CoreGraphics -I"$1" -I"$R/common" -iquote "$PWD" -o "$1/t" test-ext15quit.m > "$1/cc" 2>&1 || { head -20 "$1/cc"; return 9; }; "$1/t"; }
E="$R/statusbar/Ext15Desktop.m"; Q="$R/statusbar/MSBDForceQuit.x"
mkdir "$W/real"; cut_ "$W/real" "$E" "$Q"; go "$W/real" || bad=1
n=0
mtf() {   # $1: what, $2: E or Q, $3: perl on that file
  n=$((n + 1)); local d="$W/m$n" e="$E" q="$Q"; mkdir "$d"; [ "$2" = E ] && { perl -0pe "$3" "$E" > "$d/E"; e="$d/E"; cmp -s "$E" "$d/E" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }; }
  [ "$2" = Q ] && { perl -0pe "$3" "$Q" > "$d/Q"; q="$d/Q"; cmp -s "$Q" "$d/Q" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }; }
  cut_ "$d" "$e" "$q"; go "$d" > "$d/out" 2>&1; local r=$?
  [ $r = 1 ] && grep -q '^FAIL' "$d/out" && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-100))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "not under way before it runs" Q 's/MSBExt15QuitLeaving\(NSString \*bundle\) \{ DMQuitNoteLeaving\(bundle\);/MSBExt15QuitLeaving(NSString *bundle) {/'
mtf "it ends whatever runs then" Q 's/MSBExt15QuitGoesOn\(NSString \*bundle, int asked\) \{ DMQuitGoesOn\(bundle, asked\); \}/MSBExt15QuitGoesOn(NSString *bundle, int asked) { gQuitGoesOn = bundle; DMForceQuitBundle(bundle); gQuitGoesOn = nil; }/'
mtf "the quit lost with the cable" E 's/ else XTVQuitNext\(bundle, asked\); \}\);/ });/'
mtf "the open asked for meanwhile dropped" Q 's/MSBExt15QuitGoesOn\(NSString \*bundle, int asked\) \{ DMQuitGoesOn\(bundle, asked\); \}/MSBExt15QuitGoesOn(NSString *bundle, int asked) { DMForceQuitBundle(bundle); }/'
fi
[ $bad = 0 ] && echo "PASS  test-ext15quit" || echo "FAIL  test-ext15quit"; exit $bad
