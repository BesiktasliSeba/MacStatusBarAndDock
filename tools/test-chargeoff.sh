#!/bin/bash
# Mac test: "limit off => never inhibited" (tools/test-chargeoff.m on chargejob-sim.h, plus ASan/UBSan and made-to-fail mutants).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SCENARIOS="pmu-mah-17 off-leftover-hold off-leftover-cut off-leftover-screenon off-leftover-liveawake off-start-leftover off-start-cut-and-95 off-powerd-crash-hold off-powerd-crash-cut off-cut-repulse-window off-pmu-pci-stuck safemode-and-offmarker"

CFLAGS=(-fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -Wno-unused-variable -Wno-unused-parameter -Wno-deprecated-declarations -DDEBUG=0
  -DkStateDir="\"$W/state\"" -DkLogFile="\"$W/msbdcharge.log\"" -DkSafeModeFile="\"$W/eksafemode\"" -DkOffMarkerFile="\"$W/msb-off-restored\""
  -framework Foundation)

clang "${CFLAGS[@]}" -o "$W/t" test-chargeoff.m
clang "${CFLAGS[@]}" -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -o "$W/t-san" test-chargeoff.m

fails=0
for s in $SCENARIOS; do
  echo "-- $s"
  rm -rf "$W/state" "$W/msbdcharge.log" "$W/eksafemode" "$W/msb-off-restored"
  "$W/t" "$s" || fails=1
  rm -rf "$W/state" "$W/msbdcharge.log" "$W/eksafemode" "$W/msb-off-restored"
  "$W/t-san" "$s" >/dev/null || { echo "FAIL  ASAN/UBSAN $s"; fails=1; }
done

# Made-to-fail mutants: each reverted fix must fail its scenario.
mkdir -p "$W/mut/common" "$W/mut/chargehelper" "$W/mut/tools"
cp ../common/*.h "$W/mut/common/"
cp ../chargehelper/main.m "$W/mut/chargehelper/main.m"
cp chargejob-sim.h test-chargeoff.m "$W/mut/tools/"

run_mutant() {
  local name="$1" file="$2" py="$3" scen="$4"
  cp "../$file" "$W/mut/$file"
  python3 -I - "$W/mut/$file" "$py" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
src = p.read_text()
old, new = sys.argv[2].split(" ===> ")
assert old in src, f"mutant anchor missing in {p}: {old}"
p.write_text(src.replace(old, new, 1))
PY
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 \
    -DkStateDir="\"$W/mstate\"" -DkLogFile="\"$W/mlog\"" -DkSafeModeFile="\"$W/meks\"" -DkOffMarkerFile="\"$W/moff\"" \
    -framework Foundation -o "$W/mt" "$W/mut/tools/test-chargeoff.m"
  rm -rf "$W/mstate" "$W/mlog" "$W/meks" "$W/moff"
  if "$W/mt" "$scen" >/dev/null 2>&1; then
    echo "FAIL  mutant survived: $name"
    fails=1
  else
    echo "PASS  mutant caught: $name"
  fi
  cp "../$file" "$W/mut/$file"
}

run_mutant "unscaled raw mAh CurrentCapacity" "common/ChargeLimit.h" \
  "if (max > 0 && max != 100) { ===> if (0 && max > 0 && max != 100) {" "pmu-mah-17"
run_mutant "limit-off ignores screen-off urgent leftover hold" "chargehelper/main.m" \
  "BOOL urgentOff = inWay && (!wantCharge || !in.running); ===> BOOL urgentOff = NO;" "off-leftover-hold"
run_mutant "EndIdle exits while live download delays leftover clear" "chargehelper/main.m" \
  "if (idleLo.hold || idleLo.cut || gLeftoverInWaySince > 0 || (gCutSeenSince > 0 && !gCutPulsed)) return; ===> if (0) return;" "off-leftover-liveawake"
run_mutant "limit-off misses driver hold after powerd crash" "chargehelper/main.m" \
  "if (explicitHoldOff || MSBDChargeNeedsPulse( ===> if (0 || MSBDChargeNeedsPulse(" "off-powerd-crash-hold"
run_mutant "TweakMeantToRun trusts stale gate over safe mode" "chargehelper/main.m" \
  "if (access(kSafeModeFile, F_OK) == 0 || OffMarkerPresent()) return NO; ===> if (0) return NO;" "safemode-and-offmarker"
run_mutant "cut-off re-pulses DisableInflow on every callback at 30..59 s" "chargehelper/main.m" \
  "if (gDown || !CutShown(b)) gCutPulsed = NO; ===> gCutPulsed = NO;" "off-cut-repulse-window"
run_mutant "single-shot Pulse misses slow powerd after leftover restart" "chargehelper/main.m" \
  "if (lo.hold && !gHold && PulseOncePowerdAnswers(@\"ChargeInhibit\")) gHoldPulsed = YES; ===> if (lo.hold && !gHold) Pulse(@\"ChargeInhibit\");" "off-leftover-hold"
run_mutant "urgentOff restarts powerd with screen on" "chargehelper/main.m" \
  "MSBDSGDecide(since, now, ScreenOff(), ===> MSBDSGDecide(since, now, urgentOff ? 1 : ScreenOff()," "off-leftover-screenon"

[ "$fails" = 0 ] && echo "test-chargeoff: all scenarios and mutants pass" || { echo "test-chargeoff: FAILED"; exit 1; }
