#!/bin/bash
# Mac test: the Charge Limit on an under-powered USB-C hub or dock (1.8.9.8, 179: the 18.5 iPad on 9 Dec, iPadOS's chime and the battery's bolt again
# and again). The job runs on a simulated iPad behind a hub that collapses whenever iPad draws from it (chargejob-sim.h SimHubStep); SpringBoard's
# chime and our bar's battery are played with ChargeQuiet's and the bar's rules from common/ (test-chargehub.m). Plus the wiring: the job's blip
# grace, the unstable source's cut, the self-check's skip, SpringBoard's quiet returns, the bar's steady battery.
# 218b: with the notes as the iPads give them (iPadOS's power note says nothing of an unplug during the job's cut), the cable pulled during the cut
# on each iPad and at several points of the job's minute (the bar's plug gone 20-22 s after the pull), a hub's drops during the cut (blips, the plug
# kept), the 9 Dec P4 hour, the cable pulled on hold, and the job without the battery service's note (as before 218b).
# 304: the M2 on 16.6, whose battery service keeps the plug-in's adapter under the cut: the cable pulled during the cut at 3 points of the job's minute
# (out by the SMC's AC-W, no stay-awake on the battery), plugged in again (the normal logic) and pulled during the next cut, pulled on hold (CHTE),
# and an AC-W that does not follow the cable (never used).
# 315 (310's review of 304): the stay-awake kept as long as the cut (never the cut alone); no "under our cut" line on a hold unplug; the SMC's word
# learnt at a look with the cable in whatever cut shows (a reinstall during the cut: m2restart) and kept through a plug-in's settling looks
# (m2replug lag); used under the cut only where AC-W read an adapter under one (acwcuthides: an AC-W that reads none under the cut).
# 18 Dec (365 F1): a cut raised in the plug-in's first second, before the charger's ID is read (m2firstsecond).
#   --baseline <dir>: the same scenarios against an earlier release's job and headers (<dir>/chargehelper, <dir>/common: e.g. git archive of
#                     the 1.8.9.7 tag): their counts printed, nothing checked.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SCEN="replay storm charging unplug other stable fiddle cutunplug:15.6.1:kbd:2 cutunplug:15.6.1:kbd:30 cutunplug:15.6.1:kbd:58 cutunplug:15.6.1:bare:30
      cutunplug:18.5:bare:2 cutunplug:18.5:kbd:45 cutunplug:16.7.7:bare:30 cutunplug:17.5.1:bare:30 cutblip:15.6.1 cutblip:18.5 cutblip:16.7.7 cutblip:17.5.1
      p4 holdunplug:15.6.1 holdunplug:18.5 holdunplug:16.7.7 holdunplug:17.5.1 nowatch:15.6.1:kbd:30
      m2cut:2 m2cut:30 m2cut:58 m2replug:30 m2replug:30:lag m2firstsecond m2hold m2keylies m2restart acwcuthides"   # (scenario:arguments)
build() {   # <tools dir> <out>
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 -DkStateDir="\"$W/state\"" -DkLogFile="\"$W/msbdcharge.log\"" \
    -framework Foundation -o "$2" "$1/test-chargehub.m"
}
if [ "$1" = "--baseline" ]; then
  [ -d "$2/chargehelper" ] && [ -d "$2/common" ] || { echo "usage: $0 --baseline <dir with chargehelper/ and common/>"; exit 2; }
  mkdir -p "$W/base/tools"; cp -R "$2/chargehelper" "$2/common" "$W/base/"; cp test-chargehub.m chargejob-sim.h "$W/base/tools/"
  build "$W/base/tools" "$W/t"
  for s in $SCEN; do echo "-- $s (baseline)"; rm -rf "$W/state" "$W/msbdcharge.log"; "$W/t" ${s//:/ } | grep -v '^0 checks' || true; done
  exit 0
fi
build . "$W/t"
fails=0
for s in $SCEN; do
  echo "-- $s"
  rm -rf "$W/state" "$W/msbdcharge.log"
  "$W/t" ${s//:/ } || fails=1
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
check "218b: the job takes the battery service's own notes while its cut is up, in the 30 s after it and through the grace (each look's end), three properties read" \
  bash -c "grep -q 'BattServiceWatch(MSBDChargeServiceWatchOn(gDown && o.action == kMSBDChargeDown, gOwnCutEnded > 0 ? now - gOwnCutEnded : -1, gBlips.graced));' $M && grep -q 'IOServiceAddInterestNotification(gBattNotePort, gBattery, kIOGeneralInterest, BatteryServiceNote, NULL, &n)' $M && grep -q 'if (!MSBDChargeServiceNoteLooks(&gLastPowerSnap,' $M && grep -q 'PowerLook(@\"the battery service\");' $M"
check "  ... the watch ends at a note once it is no longer wanted, and with the job's stop and a battery service that cannot be read" \
  bash -c "grep -q 'gBlips.graced)) { BattServiceWatch(NO); return; }' $M && grep -q 'StayAwakeOff(); BattServiceWatch(NO);' $M && [ \$(grep -c 'BattServiceWatch(NO)' $M) -ge 3 ]"
check "  ... the log says what first saw an unplug or a blip away, and from when the grace ran" \
  bash -c "grep -q 'gBlipAwayBy = why ?: @\"check\";' $M && grep -q 'seen away by: %@' $M && grep -q 'no adapter for %.0f s from %s' $M"
check "304: under the job's cut the SMC's AC-W (where it followed the cable in this run) takes the cable out, whatever the battery service reads" \
  bash -c "grep -q 'MSBDChargeSmcTrustStep(&gSmcTrust, raw, ourCut, CutShown(b), gDown != 0, smcPort, now);' $M && grep -q 'int smcSays = MSBDChargeSmcSays(&gSmcTrust, smcPort);' $M && grep -q 'if (plugged && !MSBDChargePluggedUnderCut(plugged, raw, ourCut, smcSays)) {' $M"
check "  ... no stay-awake on the battery: the guard right before the stay-awake is raised, whatever the decision says" \
  bash -c "grep -B1 '^    if (o.keepAwake) StayAwake(held, now); else StayAwakeOff();' $M | grep -q '} else gAwakeRefusedSaid = NO;' && grep -q 'if (o.keepAwake && MSBDChargeAwakeOnBattery(smcSays, raw, Int(b, @\"ExternalConnected\") == 1, ourCut, CutShown(b) != 0, gBlips.graced)) {' $M && [ \$(grep -c 'StayAwake(held, now)' $M) = 1 ]"
check "  ... the SMC looked at every 10 s while the cut is up (each look's end; the tick ends it after the cut, notes the adapter under the cut and keeps its own reading), AC-W only read, never written" \
  bash -c "grep -q 'SmcWatch(MSBDChargeSmcWatchOn(gSmcTrust.trust, gDown && o.action == kMSBDChargeDown));' $M && grep -q 'if (!MSBDChargeSmcWatchOn(gSmcTrust.trust, gDown && gPrev == kMSBDChargeDown)) return;' $M && grep -q 'MSBDChargeSmcCutLook(&gSmcTrust, gDown != 0, port);' $M && grep -q 'if (port >= -1) gSmcPort = port;' $M && ! grep -q 'SmcCall(\"AC-W\", 6' $M"
[ $fails = 0 ] && echo "test-chargehub: all scenarios pass" || { echo "test-chargehub: FAILED"; exit 1; }
