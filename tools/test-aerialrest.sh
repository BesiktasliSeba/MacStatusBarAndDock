#!/bin/bash
# test-aerialrest.sh: Settings says when our part of Aerial 5 is left out for one run after a crash at its start (common/AerialRest.h, after 1.9.5): the
# state of a SpringBoard of the test's own (test-aerialrest.m), the sites in SpringBoard and Settings, then made-to-fail copies: each must fail.
# ART_ROOT=<file> ART_ENG=<file>: another MSBRootListController.m or MSBDLegacyEngines.x, e.g. those of 1.9.5 (they say nothing: the sites must fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
HDR=../common/AerialRest.h; ENG=${ART_ENG:-../statusbar/MSBDLegacyEngines.x}; ROOT=${ART_ROOT:-../statusbar/macstatusbarprefs/MSBRootListController.m}
rc=0; n=0
run() {   # $1 AerialRest.h, $2 dir: 0 all pass, 1 a check fails, 2 it does not build (a notify name of its own each time)
  n=$((n + 1)); rm -rf "${2:?}"; mkdir -p "$2"; cp test-aerialrest.m ../common/VersionGate.h "$2/" && cp "$1" "$2/AerialRest.h" || return 2
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Werror -DMSBD_AERIAL_REST_STATE="\"com.besiktasliseba.test-aerialrest.$$.$n\"" -framework Foundation -o "$2/run" "$2/test-aerialrest.m" 2> "$2/cc.txt" || { head -8 "$2/cc.txt"; return 2; }
  "$2/run"
}
echo "== the state and the words"
run "$HDR" "$W/real" || rc=1
echo "== the sites"
sites() {   # $1 MSBDLegacyEngines.x, $2 MSBRootListController.m, $3 quiet: the number of site checks that fail
  local E=$1 P=$2 q=$3 k=0
  site() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; k=$((k + 1)); fi; }
  site "SpringBoard says it where it leaves our part out after a crash, and only there" \
    "[ \$(grep -c 'MSBDAerialRestSay();' $E) = 1 ] && awk '/^        if \(crashed\) \{/{a=NR} /^            gAerialFlavor = 0;/{if (a && NR == a + 1) b=NR} /^            MSBDAerialRestSay\(\);/{c=NR} END{exit !(a && b && c == b + 1)}' $E"
  site "the page asks with the engine it shows as picked, after its footers are put together" \
    "awk '/_specifiers = MSBComposeGroupFooters\(_specifiers\);/{a=NR} /isEqual:@\"windowEngine\"\] && MSBDAerialRests\(\[self readPreferenceValue:spec\]\)\) \{/{b=NR} /isEqualToString:@\"ENGINE_GROUP\"\]\) \[g setProperty:MSBDAerialRestFooter\(\[g propertyForKey:@\"footerText\"\]\) forKey:@\"footerText\"\];/{c=NR} END{exit !(a && a < b && c == b + 1)}' $P"
  [ -z "$q" ] || echo $k; [ $k = 0 ]
}
sites "$ENG" "$ROOT" "" || rc=1
[ -z "${ART_ROOT:-}${ART_ENG:-}" ] || exit $rc
echo "== made-to-fail copies"
bad() {   # $1 what, $2 sed on AerialRest.h
  sed "$2" "$HDR" > "$W/bad.h"; if cmp -s "$W/bad.h" "$HDR"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  run "$W/bad.h" "$W/mtf" > "$W/out.txt"; case $? in 1) echo "PASS  caught: $1";; 0) echo "FAIL  made-to-fail: not caught: $1"; rc=1;; *) cat "$W/out.txt"; echo "FAIL  made-to-fail: does not build: $1"; rc=1;; esac
}
bad "said for every engine" 's/ && \[engine isEqualToString:@"aerial"\]//'
bad "never said" 's/ == 1;/ == 2;/'
bad "the group's own sentences are lost" 's/return \[footer isKindOfClass.*/return @MSBD_AERIAL_REST_TEXT;/'
badsite() {   # $1 what, $2 eng|root, $3 sed
  local E=$ENG P=$ROOT; case $2 in eng) sed "$3" "$ENG" > "$W/bad.f"; cmp -s "$W/bad.f" "$ENG" && { echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; }; E=$W/bad.f;;
    root) sed "$3" "$ROOT" > "$W/bad.f"; cmp -s "$W/bad.f" "$ROOT" && { echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; }; P=$W/bad.f;; esac
  [ "$(sites "$E" "$P" q)" != 0 ] && echo "PASS  caught: $1" || { echo "FAIL  made-to-fail: not caught: $1"; rc=1; }
}
badsite "said after an ordinary respring too" eng 's/^            MSBDAerialRestSay();/        } MSBDAerialRestSay(); {/'
badsite "the page asks with the stored engine's key only" root 's/MSBDAerialRests(\[self readPreferenceValue:spec\])/MSBDAerialRests(@"aerial")/'
[ $rc = 0 ] && echo "test-aerialrest: all pass" || echo "test-aerialrest: FAILED"
exit $rc
