#!/bin/bash
# test-chargesmchold.sh: 275 (1.9.0) -- the Charge Limit's hold moves to the SMC's own charge inhibit (CHTE) where powerd's ChargeInhibit does
# not reach the charger (the M2 on 16.6), is remembered for the iPadOS build so that a restarted job (a package upgrade, a respring, a crash)
# comes down and holds at once, and CHTE is never left at 1 -- see test-chargesmchold.m. The job (chargehelper/main.m with common/ChargeLimit.h;
# CL_MAIN / CL_H: other copies, e.g. the code before the fix) runs on a simulated iPad (chargejob-sim.h), one scenario per process; then
# made-to-fail copies: each breaks one part of the fix and must fail a scenario.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M0=${CL_MAIN:-../chargehelper/main.m}; H0=${CL_H:-../common/ChargeLimit.h}
COMMON=$(cd ../common && pwd)
SCEN="m2-holds m2-timeline m2-upgrade m2-crash chte-ignored chte-absent m1-untouched killed-then-reset unplug-lets-go limit-off-ends unknown-not-moved took-then-lapses sigterm limit-off-write-fails start-off-write-fails start-on-write-fails start-off-clean status"
TWO=" m2-timeline m2-upgrade m2-crash start-off-write-fails start-on-write-fails "   # (two processes each, as a job started again is: the state file kept between them)

build() {   # $1 main.m, $2 ChargeLimit.h, $3 dir: the test built on those copies of the job (the other common headers as they are)
  local d=$3 f
  mkdir -p "$d/tools" "$d/chargehelper" "$d/common" && cp chargejob-sim.h test-chargesmchold.m "$d/tools/" && cp "$1" "$d/chargehelper/main.m" || return 1
  for f in "$COMMON"/*; do ln -s "$f" "$d/common/"; done
  rm "$d/common/ChargeLimit.h" && cp "$2" "$d/common/ChargeLimit.h" || return 1
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 -DkStateDir="\"$d/state\"" -DkLogFile="\"$d/msbdcharge.log\"" \
        -framework Foundation -o "$d/t" "$d/tools/test-chargesmchold.m" 2>"$d/cc.txt" || { cat "$d/cc.txt"; return 1; }
}
FAILED=""
run() {   # $1 dir, $2 quiet: the scenarios that fail, in FAILED
  local d=$1 q=$2 s
  FAILED=""
  for s in $SCEN; do
    rm -rf "$d/state" "$d/msbdcharge.log" "$d/msbdcharge.log.status"
    if [ "${TWO/ $s /}" != "$TWO" ]; then
      if [ -n "$q" ]; then { "$d/t" $s-first && "$d/t" $s-next; } >/dev/null 2>&1 || FAILED="$FAILED $s"
      else echo "-- $s"; { "$d/t" $s-first && "$d/t" $s-next; } || FAILED="$FAILED $s"; fi
    elif [ -n "$q" ]; then "$d/t" $s >/dev/null 2>&1 || FAILED="$FAILED $s"
    else echo "-- $s"; "$d/t" $s || FAILED="$FAILED $s"; fi
  done
}

fails=0
build "$M0" "$H0" "$W/real" || { echo "FAIL  the job did not build"; echo "test-chargesmchold: FAILED"; exit 1; }
run "$W/real"
n=$(echo $SCEN | wc -w | tr -d ' '); f=$(echo $FAILED | wc -w | tr -d ' ')
if [ -n "$FAILED" ]; then echo "FAIL  $f of $n scenarios fail:$FAILED"; fails=1; else echo "PASS  all $n scenarios"; fi
[ -n "$CL_MAIN$CL_H" ] && { [ $fails = 0 ] && echo "test-chargesmchold: all pass ($M0, $H0)" || echo "test-chargesmchold: FAILED ($M0, $H0)"; exit $fails; }

# ---- made-to-fail copies: each must fail at least one scenario
mutate() {   # $1 name, $2 main.m or ChargeLimit.h, then (old, new) pairs: each old text once in the file; the copy built and run: it must fail
  local name=$1 which=$2 d="$W/m-$1"; shift 2
  mkdir -p "$d"
  local src=../chargehelper/main.m; [ "$which" = ChargeLimit.h ] && src=../common/ChargeLimit.h
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); a=sys.argv[3:]
for i in range(0, len(a), 2):
    o=a[i].encode().decode("unicode_escape"); n=a[i+1].encode().decode("unicode_escape")
    if s.count(o) != 1: sys.exit(3)
    s=s.replace(o, n)
open(sys.argv[2], "w").write(s)' "$src" "$d/$which" "$@" || { echo "FAIL  made-to-fail copy $name: its text is not in $which once"; fails=1; return; }
  local m=../chargehelper/main.m h=../common/ChargeLimit.h
  if [ "$which" = ChargeLimit.h ]; then h="$d/$which"; else m="$d/$which"; fi
  build "$m" "$h" "$d/b" >/dev/null || { echo "FAIL  made-to-fail copy $name did not build"; fails=1; return; }
  run "$d/b" quiet
  if [ -n "$FAILED" ]; then echo "PASS  made-to-fail copy caught: $name (fails:$FAILED)"; else echo "FAIL  made-to-fail copy not caught: $name"; fails=1; fi
}
mutate no-move ChargeLimit.h 'return chargingIn > 0 && !pmu && !soc && !onSmc && !tookInPlugIn && smcHere;' 'return 0;'
mutate move-on-unknown ChargeLimit.h 'return chargingIn > 0 && !pmu' 'return chargingIn != 0 && !pmu'
mutate move-on-the-m1 ChargeLimit.h '!tookInPlugIn && smcHere;' 'smcHere;'
mutate not-remembered main.m 'gState[@"smcHold"] = @{ @"key": SmcHoldKey(), @"at": @(now) }; SaveState();' ';'
mutate memory-not-used main.m 'MSBDChargeHoldKnownIgnored([smcKnown[@"key"] UTF8String], smcAt, SmcHoldKey().UTF8String, now) && SmcChteHere()) gSmcHold = 1;' 'MSBDChargeHoldKnownIgnored([smcKnown[@"key"] UTF8String], smcAt, SmcHoldKey().UTF8String, now) && SmcChteHere()) gSmcHold = 0;'
mutate key-shared main.m 'gSoc ? @"|soc" : gSmcHold ? @"|chte" : @""' 'gSoc ? @"|soc" : @""'
mutate stop-keeps-chte main.m '    SocHoldOff();\n    if (gChteOn) SmcHoldSet(NO);\n    gPCIOn = NO;' '    SocHoldOff();\n    gPCIOn = NO;'
mutate term-keeps-chte main.m '    SocHoldOff();\n    if (gChteOn) SmcHoldSet(NO);\n    if (gDown) notify_post' '    SocHoldOff();\n    if (gDown) notify_post'
mutate holdoff-keeps-chte main.m '    if (gChteOn) SmcHoldSet(NO);\n    if (gPMU) { gLastHoldOffReleased' '    if (gPMU) { gLastHoldOffReleased'
mutate reset-keeps-chte main.m 'if (chte > 0 && (marked || !SocQueryOurs(NULL))) {' 'if (0) {'
mutate no-reread main.m 'if (!gChteOn || held == nil || v != 1) {' 'if (!gChteOn) {'
mutate idle-keeps-chte main.m '    if (gChteOn) SmcHoldSet(NO);\n    if (gHold || gDown || gAwake || gAwakeNext || gPCIOn || gSocToken || gSocLeft || gChteOn' '    if (gHold || gDown || gAwake || gAwakeNext || gPCIOn || gSocToken || gSocLeft'

mutate start-forgets-chte main.m 'gChteOn = !gPMU && [[NSDictionary dictionaryWithContentsOfFile:@kStateFile][@"chteSet"] boolValue];' ';'
mutate start-ends-with-chte main.m 'dictionaryWithContentsOfFile:@kStateFile]) && !gChteOn) {' 'dictionaryWithContentsOfFile:@kStateFile])) {'

[ $fails = 0 ] && echo "test-chargesmchold: all pass" || { echo "test-chargesmchold: FAILED"; exit 1; }
