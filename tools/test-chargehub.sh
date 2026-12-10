#!/bin/bash
# Mac test: the Charge Limit on an under-powered USB-C hub or dock (1.8.9.8, 179: the 18.5 iPad on 9 Dec, iPadOS's chime and the battery's bolt again
# and again). The job runs on a simulated iPad behind a hub that collapses whenever iPad draws from it (chargejob-sim.h SimHubStep); SpringBoard's
# chime and our bar's battery are played with ChargeQuiet's and the bar's rules from common/ (test-chargehub.m). Plus the wiring: the job's blip
# grace, the unstable source's cut, the self-check's skip, SpringBoard's quiet returns, the bar's steady battery.
#   --baseline <dir>: the same scenarios against an earlier release's job and headers (<dir>/chargehelper, <dir>/common: e.g. git archive of
#                     the 1.8.9.7 tag): their counts printed, nothing checked.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SCEN="replay storm charging unplug other stable fiddle"
build() {   # <tools dir> <out>
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 -DkStateDir="\"$W/state\"" -DkLogFile="\"$W/msbdcharge.log\"" \
    -framework Foundation -o "$2" "$1/test-chargehub.m"
}
if [ "$1" = "--baseline" ]; then
  [ -d "$2/chargehelper" ] && [ -d "$2/common" ] || { echo "usage: $0 --baseline <dir with chargehelper/ and common/>"; exit 2; }
  mkdir -p "$W/base/tools"; cp -R "$2/chargehelper" "$2/common" "$W/base/"; cp test-chargehub.m chargejob-sim.h "$W/base/tools/"
  build "$W/base/tools" "$W/t"
  for s in $SCEN; do echo "-- $s (baseline)"; rm -rf "$W/state" "$W/msbdcharge.log"; "$W/t" $s | grep -v '^0 checks' || true; done
  exit 0
fi
build . "$W/t"
fails=0
for s in $SCEN; do
  echo "-- $s"
  rm -rf "$W/state" "$W/msbdcharge.log"
  "$W/t" $s || fails=1
done
M=../chargehelper/main.m Q=../statusbar/ChargeQuiet.x S=../statusbar/MSBDSystemMenus.m
check() { if "${@:2}"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the job: a drop within the grace counts as in while its cut or hold is up (MSBDChargeBlipStep), looked at again when the grace ends" \
  bash -c "grep -q 'int blip = MSBDChargeBlipStep(&gBlips, plugged, oursUp, adapter, now);' $M && grep -q 'gBlips.graced && MSBDChargeThresholdCrossed(gBlips.awaySince, MSBD_CHARGE_BLIP_GRACE' $M"
check "  ... the unstable source's mark goes into the decision (MSBDChargeIn unstable, unstableLetGo)" grep -q '0, gUnstable, gUnstableLetGo };' "$M"
check "  ... the self-check skipped when the power is short, after a blip, on an unstable source" bash -c "grep -q 'int pulsePlugged = plugged && !MSBDChargePulseSkipped(evalNcr, MSBDChargeSinceLastBlip(&gBlips, now), gUnstable);' $M && grep -q 'if (explicitHoldOff || MSBDChargeNeedsPulse(o.action, pulsePlugged,' $M"
check "  ... a pulse of the cut tells SpringBoard first, as the cut's end does (Pulse, PulseOncePowerdAnswers)" \
  bash -c "grep -q 'static BOOL Pulse(NSString \*type) { CutPulseNote(type);' $M && grep -A1 '^static BOOL PulseOncePowerdAnswers' $M | grep -q 'CutPulseNote(type);'"
check "SpringBoard: outside the cut-end window the same adapter's return goes to MSBDChargeReplugQuiet; the power notes kept while the limit is on" \
  bash -c "grep -q 'if (gCQCutEndAt <= 0) return CQQuietReplug(what);' $Q && grep -q 'MSBDChargeReplugSeen(&gCQReplug, c, CQAdapterNow(), CFAbsoluteTimeGetCurrent());' $Q && grep -q '\"com.apple.system.powersources\"' $Q"
check "the bar: a battery not under the hold's plug takes power changes through MSBDBattPowerTake while the limit is on" \
  bash -c "grep -q 'return DMBattSteadyTakes(battery, state);' $S && grep -q 'MSBDBattPowerTake(&gBattPowerDeb' $S && grep -q 'MSBDBattPowerSteadyOn(word)' $S"
[ $fails = 0 ] && echo "test-chargehub: all scenarios pass" || { echo "test-chargehub: FAILED"; exit 1; }
