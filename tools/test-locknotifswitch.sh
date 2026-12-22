#!/bin/bash
# test-locknotifswitch.sh: Group Notifications by App: with one app's cards open, a tap on another app's icon shows that app's cards at the
# first tap, and so does an app opened after another one was closed (iPadOS 18: the cards stayed below the screen, and the icon had to be tapped again). The real MLNotifSyncSLVC and its list
# calls are taken out of macsettings/MacLockScreen.x and run on the Mac against a stand-in list (test-locknotifswitch.m has its rules). Then
# made-to-fail copies: each must fail.
#   MLSW_X: another copy of MacLockScreen.x (the tests then run on it alone).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-locknotifswitch.XXXXXX"); trap 'rm -rf "$W"' EXIT
X0=${MLSW_X:-../macsettings/MacLockScreen.x}

run() {   # $1 source, $2 work dir, $3 quiet: the number of failed checks (99: a function is missing, or it did not build)
  local X=$1 d=$2 q=$3 h n
  mkdir -p "$d"; : > "$d/sync.inc"
  for h in 'static void MLNotifCallSLVCRequest(UIViewController *vc, SEL sel, id req) {' 'static BOOL MLNotifListBoolCall(id o, SEL sel, id req) {' \
           'static void MLNotifSectionRemove(id section, id req) {' 'static void MLNotifListRemove(UIViewController *vc, id req) {' \
           'static void MLNotifCallSLVCReveal(UIViewController *vc, BOOL reveal, BOOL animated) {' 'static NSArray *MLNotifSortedRequests(NSArray *reqs) {' \
           'static BOOL MLNotifFirstOlder(UIViewController *vc, NSArray *toInsert) {' 'static void MLNotifTakeOut(UIViewController *slvc, NSArray<NSString *> *ids) {' \
           'static void MLNotifLayOut(UIViewController *vc) {' 'static void MLNotifSyncSLVC(const char *why) {'; do
    n=$(grep -cF "$h" "$X")
    [ "$n" = 0 ] && [ -n "$MLSW_X" ] && case $h in *FirstOlder*|*TakeOut*|*LayOut*) continue ;; esac   # (an older copy does without them)
    [ "$n" = 1 ] || { echo "FAIL  not in the source once: $h"; return 99; }
    awk -v h="$h" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$X" >> "$d/sync.inc"
  done
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-undeclared-selector -I"$d" -framework Foundation -o "$d/t" test-locknotifswitch.m || { echo "FAIL  the real code did not build"; return 99; }
  perl -e 'alarm 60; exec @ARGV' "$d/t" > "$d/out.txt"; n=$?
  [ -n "$q" ] || cat "$d/out.txt"
  grep -q '^test-locknotifswitch: ' "$d/out.txt" || return 99
  return $n
}

run "$X0" "$W/real"; rc=$?
if [ -z "$MLSW_X" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {   # $1 what, $2 perl expression (whole file)
    local d="$W/m$((++k))" n; mkdir -p "$d"
    perl -0pe "$2" "$X0" > "$d/S.x"
    cmp -s "$d/S.x" "$X0" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$d/S.x" "$d/w" q; n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught ($n): $1"; rc=1; fi
  }
  FIRST='        if \(lays && removeIDs\.count && MLNotifFirstOlder\(slvc, toInsert\)\) \{\n.*?\n        \}\n'
  mtf "the other app's cards taken out first, without a layout (1.9.1.1)" 's/'"$FIRST"'/        MLNotifTakeOut(slvc, removeIDs);\n/s; s/(\n        \}\n    \}\n)    MLNotifTakeOut\(slvc, removeIDs\);\n/$1/s'
  mtf "only new cards shown: an older one put in beside them" 's/'"$FIRST"'//s'
  mtf "only new cards shown: taken out, not laid out" 's/(\n            \[removeIDs removeAllObjects\];)\n            MLNotifLayOut\(slvc\);/$1/'
  mtf "taken out first whatever is shown" 's/lays && removeIDs\.count && MLNotifFirstOlder\(slvc, toInsert\)/lays \&\& removeIDs.count/'
  mtf "taken out first for new cards too" 's/(static BOOL MLNotifFirstOlder.*?)    for \(id req in toInsert\)[^\n]*\n    return NO;/$1    return YES;/s'
  mtf "an app's older cards not seen as such" 's/(static BOOL MLNotifFirstOlder.*?)    for \(id req in toInsert\)[^\n]*\n/$1/s'
  mtf "the older cards looked for in the wrong section" 's/(static BOOL MLNotifFirstOlder.*?)historySectionList/$1incomingSectionList/s'
  mtf "the choice that cannot be asked taken as a no" 's/(method_getNumberOfArguments\(m\) != 3\)) return YES;/$1 return NO;/'
  mtf "the other app's cards left in" 's/\n    MLNotifTakeOut\(slvc, removeIDs\);//'
  mtf "no reveal after a switch" 's/(static void MLNotifSyncSLVC.*?)\n        MLNotifCallSLVCReveal\(slvc, YES, NO\);/$1/s'
  mtf "a close leaves the history revealed" 's/(static void MLNotifSyncSLVC.*?)    \} else \{\n        MLNotifCallSLVCReveal\(slvc, NO, NO\);\n    \}/$1    }/s'
  mtf "the reveal asked before the layout" 's/\n    if \(lays\) MLNotifLayOut\(slvc\);//'
  mtf "a layout in every sync" 's/gOS >= 18 && why && strcmp\(why, "tap"\) == 0 && slvc/gOS >= 18 && slvc/'
  mtf "a layout on every iPadOS" 's/gOS >= 18 && why && strcmp/why && strcmp/'
  mtf "below iPadOS 18 the other app's cards out last (the cards stay a stack)" 's/(static void MLNotifSyncSLVC.*?)\n    if \(gOS < 18\) \{[^\n]*\n.*?\n    \}\n/$1\n/s'
  mtf "out first on iPadOS 18 too" 's/\n    if \(gOS < 18\) \{/\n    if (1) {/'
  mtf "a shown card put in again" 's/\n            if \(\[gNotifShownInSLVC containsObject:rid\]\) continue;//'
fi
[ $rc = 0 ] && echo "test-locknotifswitch: PASS" || echo "test-locknotifswitch: FAILED ($rc)"
exit $rc
