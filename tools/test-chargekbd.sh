#!/bin/bash
# Mac test (400, 20 Dec): a steady charger through the Magic Keyboard Smart Connector pass-through (0 s and ~1 s cable-bit dips at 13 W / 23 W)
# keeps the 80 % hold without counting blips or running the battery down to 60 %, while real 2-8 s collapsing-hub drops (both 3 W, kind 0 and
# 12-13 Dec's stale 10 W, kind e000400a away readings) still mark unstable and cut to the floor, never drop the 80 % limit for the rest of a
# plug-in, and clear the unstable mark after 30 steady blip-free minutes on the adapter (never mid-cut). Plus made-to-fail copies.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M0=${CL_MAIN:-../chargehelper/main.m}; H0=${CL_H:-../common/ChargeLimit.h}
COMMON=$(cd ../common && pwd)
SCEN="kbd-hold hub-stale-away hub-drops transient-under-limit"

build() {   # $1 main.m, $2 ChargeLimit.h, $3 dir
  local d=$3 f
  mkdir -p "$d/tools" "$d/chargehelper" "$d/common"
  cp chargejob-sim.h test-chargekbd.m "$d/tools/"
  cp "$1" "$d/chargehelper/main.m"
  for f in "$COMMON"/*; do ln -s "$f" "$d/common/"; done
  rm "$d/common/ChargeLimit.h"
  cp "$2" "$d/common/ChargeLimit.h"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 \
    -DkStateDir="\"$d/state\"" -DkLogFile="\"$d/msbdcharge.log\"" \
    -framework Foundation -o "$d/t" "$d/tools/test-chargekbd.m" 2>"$d/cc.txt" || { cat "$d/cc.txt"; return 1; }
}

FAILED=""
run() {   # $1 dir, $2 quiet
  local d=$1 q=${2:-} s
  FAILED=""
  for s in $SCEN; do
    rm -rf "$d/state" "$d/msbdcharge.log"
    if [ -n "$q" ]; then "$d/t" "$s" >/dev/null 2>&1 || FAILED="$FAILED $s"
    else echo "-- $s"; "$d/t" "$s" || FAILED="$FAILED $s"; fi
  done
}

fails=0
build "$M0" "$H0" "$W/real" || { echo "FAIL  the job did not build"; echo "test-chargekbd: FAILED"; exit 1; }
run "$W/real"
n=$(echo $SCEN | wc -w | tr -d ' '); f=$(echo $FAILED | wc -w | tr -d ' ')
if [ -n "$FAILED" ]; then
  echo "FAIL  $f of $n scenarios fail:$FAILED"
  [ -n "${CL_MAIN:-}${CL_H:-}" ] && echo "test-chargekbd: FAILED ($M0, $H0)" || echo "test-chargekbd: FAILED"
  exit 1
fi
echo "PASS  all $n scenarios"
if [ -n "${CL_MAIN:-}${CL_H:-}" ]; then
  echo "test-chargekbd: all pass ($M0, $H0)"
  exit 0
fi

mutate() {   # $1 name, $2 file (ChargeLimit.h | main.m), $3 old, $4 new
  local name=$1 which=$2 old=$3 new=$4 d="$W/m-$1" src dst
  mkdir -p "$d"
  if [ "$which" = "ChargeLimit.h" ]; then src="$H0"; dst="$d/ChargeLimit.h"; cp "$M0" "$d/main.m"
  else src="$M0"; dst="$d/main.m"; cp "$H0" "$d/ChargeLimit.h"; fi
  python3 -I - "$src" "$dst" "$old" "$new" <<'PY' || { echo "FAIL  made-to-fail copy $name: target not unique in $which"; fails=1; return; }
import sys
s = open(sys.argv[1]).read()
if s.count(sys.argv[3]) != 1:
    sys.exit(3)
open(sys.argv[2], "w").write(s.replace(sys.argv[3], sys.argv[4]))
PY
  build "$d/main.m" "$d/ChargeLimit.h" "$d/b" || { echo "FAIL  made-to-fail copy $name did not build"; fails=1; return; }
  run "$d/b" quiet
  if [ -n "$FAILED" ]; then echo "PASS  made-to-fail copy caught: $name (fails:$FAILED)"
  else echo "FAIL  made-to-fail copy not caught: $name"; fails=1; fi
}

mutate count-zero-sec-dips ChargeLimit.h 'if (same && away >= MSBD_CHARGE_BLIP_MIN' 'if (same && away >= 0'
mutate min-too-high-breaks-hub ChargeLimit.h '#define MSBD_CHARGE_BLIP_MIN 2.0' '#define MSBD_CHARGE_BLIP_MIN 6.0'
mutate stale-away-ignored-400d ChargeLimit.h 'away >= MSBD_CHARGE_BLIP_MIN && away <= MSBD_CHARGE_BLIP_GRACE' 'away >= MSBD_CHARGE_BLIP_MIN && away <= MSBD_CHARGE_BLIP_GRACE && now.watts <= 3'
mutate never-clear-steady main.m 'MSBDChargeUnstableSteadyStep(&gUnstableSteadySince, plugged, ourCut, blip == kMSBDBlipNone, now)' '0'
mutate clear-during-cut main.m 'MSBDChargeUnstableSteadyStep(&gUnstableSteadySince, plugged, ourCut,' 'MSBDChargeUnstableSteadyStep(&gUnstableSteadySince, plugged, 0,'

[ $fails = 0 ] && echo "test-chargekbd: all pass" || { echo "test-chargekbd: FAILED"; exit 1; }
