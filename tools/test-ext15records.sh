#!/bin/bash
# test-ext15records.sh: the windows of the iPadOS 15 desktop on an external display come back as they stood (common/TVWindowRecords.h: one list for a
# rebuild, the display connected again and a respring). The header's own functions run on the Mac (test-ext15records.m), then the places that must use
# them are looked at, then made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
H=../common/TVWindowRecords.h
one() { clang -fobjc-arc -Wall -Wextra -Wno-unused-function -Wno-unused-parameter -Werror -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" test-ext15records.m 2> "$1/cc.txt" || { cat "$1/cc.txt"; return 99; }; "$1/t"; }
mkdir "$W/real"; cp "$H" "$W/real/"; one "$W/real"; rc=$?
fn() { awk -v h="$2" '!on && index($0, h) == 1 { on = 1 } on { print; if ($0 == "}") exit }' "$1"; }
before() { [ "$(printf '%s\n' "$1" | grep -nF -- "$2" | head -1 | cut -d: -f1)" -lt "$(printf '%s\n' "$1" | grep -nF -- "$3" | head -1 | cut -d: -f1)" ] 2>/dev/null; }
sites() {   # E = Ext15Desktop.m, R = Ext15Records.h
  local E=$1 R=$2 B bad=0
  site() { if [ "$2" = 0 ]; then [ -n "$LOUD" ] && echo "PASS  $1"; else [ -n "$LOUD" ] && echo "FAIL  $1"; bad=1; fi; }
  B=$(fn "$E" 'static void XTVUnplugged(NSString *source) {'); before "$B" 'XTVRecords())' 'XAllOff();' && before "$B" 'XAllOff();' 'gTVPendingBack = back.count ? back : nil;'; site "unplugged: noted before the windows go, kept after" $?
  B=$(fn "$E" 'static BOOL XTVFollowMode(NSString *how) {'); before "$B" 'XOverviewEnd(' 'XTVRecords())' && before "$B" 'XTVRecords())' 'XAllOff(); XAutoDesktop(' && grep -qF 'if (!gTVWindow) { gTVPendingBack = nil; XTVBetweenHome(' <<< "$B"; site "a rebuild: noted before, and home to the iPad when no desktop came" $?
  B=$(fn "$E" 'static void XAllOff(void) {'); before "$B" 'if (!gFollowingMode) {' 'XTVRecordsWrite(nil);' && grep -qF 'XTVBetweenHome(' <<< "$B"; site "a real end empties the stored list and loses no window" $?
  B=$(fn "$E" 'static void XTVPutBack(NSString *why) {'); grep -qF '|| !gTVWindow) return;' <<< "$B" && grep -qF 'if (gTVLocked) {' <<< "$B" && before "$B" 'XTVComing(list);' 'XTVAdd(b, XTVScale());' && before "$B" 'XTVAdd(b, XTVScale());' 'XTVSettled(list);'; site "put back: with a desktop, unlocked, in their order, then settled" $?
  B=$(fn "$E" 'static void XTVBack(NSString *bundle) {'); grep -qF 'if (comesBack) { if (!gTVBetween)' <<< "$B" && grep -qF 'else if (hasWindow && opens != 3) MSBExt15StageMinimize(bundle, NO);' <<< "$B"; site "a rebuild does not bring the iPad windows out in between" $?
  B=$(fn "$E" 'static void XTVAdd(NSString *bundle, double scale) {'); before "$B" 'gTVApps[bundle] = a;' 'XTVArrived(bundle);' && grep -qF 'if (!gTVComing[bundle]) XFocusScene(' <<< "$B"; site "a window that comes back takes no keyboard" $?
  before "$B" 'places = MSBDTVPlaces(gTVPlaces[bundle], bundle, rem, ' 'if (!CGRectIsNull(old)) { rem = old;' && before "$B" 'if (!CGRectIsNull(old)) { rem = old;' 'else if (remembered) {' && before "$B" 'boxFrame.origin.y = MAX(XTVBarHeight() * sc,' 'places[@(points)] = MSBDTVRecord(bundle, CGRectMake(boxFrame.origin.x / b.size.width,'; site "a size chosen and taken back: the old place, and the one it really got is noted" $?
  grep -qF 'a.oldForeground = gTVBetween[bundle] ? gTVBetween[bundle].boolValue : ' <<< "$B" && fn "$E" 'static void XTVBack(NSString *bundle) {' | grep -qF 'gTVBetween[bundle] = @(a.oldForeground);'; site "an app first opened on the display is still one after a new size (sent to the iPad, it is opened there)" $?
  B=$(fn "$R" 'static void XTVReopenGo(void) {'); before "$B" 'gWindowSaveOnFlag()' 'XTVRecordsWrite(nil);' && before "$B" 'XTVRecordsWrite(nil);' 'XTVAddFwd(b)' && grep -qF '|| gTVLocked || !gTVWindow) return;' <<< "$B"; site "a respring: after the iPad's own, and the list is emptied before the first app is asked for" $?
  B=$(fn "$R" 'static void XTVRecordsNote(void) {'); grep -qF 'if (gTVComing.count || gTVReopen || gFollowingMode || gTVPendingBack.count) return;' <<< "$B"; site "nothing is noted while windows are on their way" $?
  B=$(fn "$R" 'static void XTVDesktopIsUp(void) {'); grep -qF 'MSBDTVRecordReturns(' <<< "$B" && grep -qF '![gTVBuiltKey isEqualToString:gTVGoneKey]' <<< "$B"; site "connected again: the same display, and only what is still about" $?
  B=$(fn "$R" 'static void XTVSettled(NSArray<NSDictionary *> *list) {'); grep -qF 'if (gOnTV) XFocusScene(' <<< "$B" && grep -qF 'XTVBetweenHome(' <<< "$B"; site "settled: the keyboard only when the person is there, and no window lost" $?
  grep -qF 'if (!gFollowingMode) XTVDesktopIsUp();' "$E" && grep -qF 'if (!locked) XTVReopenGo();' "$E" && fn "$E" 'static void XTVSecond(void) {' | grep -qF 'XTVRecordsNote();'; site "asked at a desktop's start, at the unlock and by the 1 s look" $?
  return $bad
}
E=../statusbar/Ext15Desktop.m; R=../statusbar/Ext15Records.h
LOUD=1 sites "$E" "$R" || rc=1
echo "-- made-to-fail copies (each must fail)"
k=0
mtf() {
  local d="$W/m$((++k))"; mkdir -p "$d"; perl -0777 -pe "$2" "$H" > "$d/TVWindowRecords.h"
  cmp -s "$d/TVWindowRecords.h" "$H" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  one "$d" > "$d/out" 2>&1; local r=$?
  if [ $r = 99 ]; then echo "FAIL  made-to-fail copy \"$1\": did not build"; cat "$d/out"; rc=1; elif [ $r = 0 ]; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
mts() {   # $2: E or R
  local d="$W/m$((++k))" f=$E; [ "$2" = R ] && f=$R; mkdir -p "$d"; perl -0777 -pe "$3" "$f" > "$d/f"
  cmp -s "$d/f" "$f" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  if [ "$2" = R ]; then LOUD= sites "$E" "$d/f"; else LOUD= sites "$d/f" "$R"; fi && { echo "FAIL  not caught: $1"; rc=1; } || echo "PASS  caught: $1"
}
mtf "windows on their way come twice" 's/if \(MSBDTVRecordOf\(now, r\[\@"bundle"\]\) \|\| /if (/'
mtf "two active windows" 's/if \(active\) \[m removeObjectForKey:\@"active"\];/(void)active;/'
mtf "the windows at the back win" 's/\[\(NSArray \*\)stored reverseObjectEnumerator\]/(NSArray *)stored/; s/ atIndex:0\];/ atIndex:list.count];/'
mtf "every app of a long list is opened" 's/list\.count >= kMSBDTVRecordsMax \|\| //'
mtf "a frame that is none is used" 's/if \(!isfinite\(v\[i\]\)\) return CGRectNull;//; s/\|\| f\.count != 4//'
mtf "a closed window comes back" 's/return runs && \([^;]*;/return runs;/'
mtf "a quit app is started again" 's/return runs && \(/return (/'
mtf "written every second" 's/round\(v\[i\] \* 1e5\) \/ 1e5/v[i]/'
mtf "a window is where it was before it was moved" 's/    return stood \? \[known mutableCopy\] : /    return known ? [known mutableCopy] : /; s/    BOOL stood = [^\n]*\n//; s/    CGRect k = [^\n]*\n//'
mtf "a place is never known again" 's/return stood \? \[known mutableCopy\] : /(void)stood; return /'
mts "a window does not go back to its old place" E 's/    if \(!CGRectIsNull\(old\)\) \{ rem = old; [^\n]*\n    else if/    if/'
mts "the stored list is emptied after the apps are asked for" R 's/(    XTVRecordsWrite\(nil\);[^\n]*\n)(.*?at \+= 0\.4;\n    \}\n)/$2$1/s'
mts "a respring does not wait for the iPad windows" R 's/gRestoringWindowsFlag\(\) \|\| !gWindowSaveOnFlag\(\)/0/'
mts "the list is written while they come back" R 's/if \(gTVComing\.count \|\| gTVReopen \|\| gFollowingMode \|\| gTVPendingBack\.count\) return;//'
mts "another display takes the windows" R 's/    if \(!\[gTVBuiltKey isEqualToString:gTVGoneKey\]\)[^\n]*\n//'
mts "unplugged: noted when they are gone" E 's/(    NSArray<NSDictionary \*> \*back = MSBDTVRecordsMerge\(gTVComing\.count \? gTVComing\.allValues : gTVPendingBack, XTVRecords\(\)\), \*reopen = gTVReopen;\n)(.*?    XAllOff\(\);\n)/$2$1/s'
mts "the iPad windows come out at every new size" E 's/    if \(comesBack\) \{ if \(!gTVBetween\)[^\n]*\n    else if/    if/'
mts "a new size forgets how an app came" E 's/gTVBetween\[bundle\] \? gTVBetween\[bundle\]\.boolValue : //'
mts "each window takes the keyboard" E 's/if \(!gTVComing\[bundle\]\) XFocusScene\(/XFocusScene(/'
mts "put back at the Lock Screen" E 's/    if \(gTVLocked\) \{ XL\(\@"\[ext15\] %lu TV windows wait[^\n]*\n//'
[ $rc = 0 ] && echo "test-ext15records.sh: all pass" || echo "test-ext15records.sh: FAILED"
exit $rc
