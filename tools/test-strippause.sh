#!/bin/bash
# test-strippause.sh: Settings says when Recent Apps with Left-Edge Swipe is paused by SpringBoard's guard (common/StripPause.h, after 1.9.5): the rule on
# stored settings (test-strippause.m), the sites in SpringBoard and Settings, then made-to-fail copies: each must fail.
# STP_ROOT=<file>: another MSBRootListController.m, e.g. the one of 1.9.5 (it says nothing: the sites must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
HDR=../common/StripPause.h; SM=../statusbar/MSBDStageManager.x; CORE=../statusbar/MSBDCoreInit.x; ROOT=${STP_ROOT:-../statusbar/macstatusbarprefs/MSBRootListController.m}
rc=0
run() {   # $1 StripPause.h, $2 dir: 0 all pass, 1 a check fails, 2 it does not build
  rm -rf "${2:?}"; mkdir -p "$2"; cp test-strippause.m "$2/" && cp "$1" "$2/StripPause.h" || return 2
  clang -fobjc-arc -O1 -Wall -Werror -framework Foundation -o "$2/run" "$2/test-strippause.m" 2> "$2/cc.txt" || { head -8 "$2/cc.txt"; return 2; }
  "$2/run"
}
echo "== the rule"
run "$HDR" "$W/real" || rc=1
echo "== the sites"
sites() {   # $1 MSBRootListController.m, $2 quiet: the number of site checks that fail
  local P=$1 q=$2 n=0
  site() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  site "SpringBoard keeps, reads and clears it under the key Settings reads" "[ \$(grep -c 'MSBD_STRIP_SLOW_KEY, ' $SM) = 3 ] && grep -q '^#import \"../common/StripPause.h\"' $SM && ! grep -q 'define MSBD_STRIP_SLOW_KEY' $SM"
  site "the switch turned on again clears it" "grep -qF 'if (stripLoaded && stripSwipe && !gSMStripSwipe) DMSMStripClearSlowEnd();' $CORE && grep -qF 'CFPreferencesCopyValue(CFSTR(\"smStripSwipe\"), MSB_DOMAIN' $CORE"
  site "the page says it after its footers are put together, only where the row is shown" \
    "awk '/_specifiers = MSBComposeGroupFooters\(_specifiers\);/{a=NR} /isEqualToString:kMSBDStripSwipeRowID\]; \}\] != NSNotFound && MSBDStripPaused\(kMSBBarDomain, MSBDOSBuild\(\)\)\)/{b=NR} /setProperty:MSBDStripPauseFooter\(/{c=NR} END{exit !(a && a < b && c == b + 1)}' $P"
  site "turned off there: the page is built again, so the line goes" \
    "awk '/BOOL stripSaid = \[key isEqual:\(__bridge NSString \*\)MSBD_STRIP_SWITCH_KEY\] && MSBDStripPaused/{a=NR} /\[super setPreferenceValue:value specifier:specifier\];/{if (a && !b) b=NR} /if \(stripSaid\) \{/{c=NR} END{exit !(a && b == a + 1 && c == b + 1)}' $P"
  [ -z "$q" ] || echo $n; [ $n = 0 ]
}
sites "$ROOT" "" || rc=1
[ -z "${STP_ROOT:-}" ] || exit $rc
echo "== made-to-fail copies"
bad() {   # $1 what, $2 sed on StripPause.h
  sed "$2" "$HDR" > "$W/bad.h"; if cmp -s "$W/bad.h" "$HDR"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  run "$W/bad.h" "$W/mtf" > "$W/out.txt"; case $? in 1) echo "PASS  caught: $1";; 0) echo "FAIL  made-to-fail: not caught: $1"; rc=1;; *) cat "$W/out.txt"; echo "FAIL  made-to-fail: does not build: $1"; rc=1;; esac
}
bad "said for any build of iPadOS" 's/ || !\[slowBuild isEqualToString:build\]//'
bad "said with the switch off" 's/ && CFBooleanGetValue((__bridge CFBooleanRef)swipe)//'
bad "a number counts as on" 's/swipe && CFGetTypeID((__bridge CFTypeRef)swipe) == CFBooleanGetTypeID() && CFBooleanGetValue((__bridge CFBooleanRef)swipe)/[swipe boolValue]/'
bad "the group's own sentences are lost" 's/return \[footer isKindOfClass.*/return @MSBD_STRIP_PAUSE_TEXT;/'
badsite() {   # $1 what, $2 sed on MSBRootListController.m
  sed "$2" "$ROOT" > "$W/bad.m"; if cmp -s "$W/bad.m" "$ROOT"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  [ "$(sites "$W/bad.m" q)" != 0 ] && echo "PASS  caught: $1" || { echo "FAIL  made-to-fail: not caught: $1"; rc=1; }
}
badsite "said also where the row is left out" 's/ != NSNotFound && MSBDStripPaused(/ >= 0 \&\& MSBDStripPaused(/'
badsite "the line stays after the switch" 's/^	if (stripSaid) {/	if (0) {/'
[ $rc = 0 ] && echo "test-strippause: all pass" || echo "test-strippause: FAILED"
exit $rc
