#!/bin/bash
# Test of the battery menu's time until full (common/ChargeEstimate.h, Jikan's estimator): the plain C, and its wiring in statusbar/BatteryMenu.h.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
"${CC:-clang}" -O2 -Wall -o "$W/tce" test-chargeestimate.c -lm && "$W/tce" || fails=1
B=../statusbar/BatteryMenu.h
grep -q 'common/ChargeEstimate.h' "$B" && grep -q 'DMBattEstLine(b, est' "$B" && grep -q 'DMBattEstNote(DMBattNow())' "$B" \
  && echo "PASS  wired into the battery menu (its rows and the power sources note)" || { echo "FAIL  wiring in $B"; fails=1; }
grep -q '<string>batteryTimeToFull</string>' ../statusbar/macstatusbarprefs/Resources/Root.plist && grep -q 'CFSTR(MSBD_EST_KEY)' ../statusbar/StatusBar.x \
  && grep -q 'if (!gBattEstOn || !b.known) return;' "$B" && echo "PASS  Show Time Until Full: a switch in Settings, off unless switched on" || { echo "FAIL  the switch"; fails=1; }
exit $fails
