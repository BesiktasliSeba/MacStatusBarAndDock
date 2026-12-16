#!/bin/bash
# FEATURE: windows
# Mac test of the bar's name for an app opened as a new window (291c, KT's 1.9.0 blocker ADD 1: "Settings" in the bar for 1.6 s while a web app
# opened from Settings' Open row came up, Zetsu, iPadOS 18.5): common/LaunchName.h's rule, then made-to-fail copies of the header, each of which the
# compiled checks must catch, then the wiring (the launch notes it, the bar asks it).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation"
$CC -o "$W/tln" test-launchname.m
"$W/tln"
fails=0
H=../common/LaunchName.h
mtf() {   # $1 name, $2 a filter on LaunchName.h (stdin to stdout) that takes one part out
  "$2" < $H > "$W/ln.h"
  if cmp -s "$W/ln.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if $CC -DLN_HEADER="\"$W/ln.h\"" -o "$W/tlnm" test-launchname.m > /dev/null 2>&1 && ! "$W/tlnm" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
noother() { sed 's/else if (!MSBDLaunchNameSame(barWithout, barAtLaunch)) w = "another app came forward";/else if (0) w = "";/'; }
nohold() { sed 's/else if (now >= until) w = "its window did not come in time";/else if (0) w = "";/'; }
nowindow() { sed 's/else if (windowSince > 0 \&\& now - windowSince >= kMSBDLaunchNameWindowGrace) w = "its window is up, not in front";/else if (0) w = "";/'; }
nograce() { sed 's/else if (windowSince > 0 \&\& now - windowSince >= kMSBDLaunchNameWindowGrace)/else if (windowSince > 0)/'; }
restores() { sed 's/if (!launched.length || restoring) return NO;/if (!launched.length) return NO;/'; }
named() { sed 's/return !MSBDLaunchNameSame(launched, barNow);/return YES;/'; }
longhold() { sed 's/kMSBDLaunchNameHold = 5.0;/kMSBDLaunchNameHold = 30.0;/'; }
mtf "another app forward kept the launch's name" noother
mtf "no end to the hold" nohold
mtf "its window behind another still named" nowindow
mtf "dropped the moment its window appears (the flick back to Settings)" nograce
mtf "the respring's restore noted" restores
mtf "the app already named noted again" named
mtf "a hold past Zetsu's rescue" longhold
# wiring: the launch notes it (every new window's launch path), the bar asks it (DMActiveApp), the note never on Stage Manager
grep -q 'MSBDLaunchNameNoteWindowLaunch(bundleID);   // (291c' ../statusbar/MSBDAppMenusHost.x || { echo "FAIL  wiring: DMWindowedLaunch does not note the launch"; fails=1; }
[ "$(grep -c 'MSBDLaunchNameNoteWindowLaunch(b' ../statusbar/MSBDAppMenusHost.x)" -ge 4 ] || { echo "FAIL  wiring: not every new-window path notes the launch"; fails=1; }
grep -q 'MSBDLaunchNameStep(gLaunchNameBundle' ../statusbar/MSBDLegacyEngines.x || { echo "FAIL  wiring: DMActiveAppForParts does not ask the note"; fails=1; }
grep -qF 'MSBD_INTERNAL SBApplication *MSBDLeg_DMActiveApp(void) { return DMActiveAppForParts(); }' ../statusbar/MSBDLegacyEngines.x || { echo "FAIL  wiring: the other parts do not read DMActiveAppForParts"; fails=1; }
grep -q 'if (gLaunchNameWindowSince <= 0 && DMHasWindowFor(gLaunchNameBundle)) gLaunchNameWindowSince = now;' ../statusbar/MSBDLegacyEngines.x || { echo "FAIL  wiring: the window's first sight is not kept"; fails=1; }
grep -q "if (!MSBDLaunchNameShouldNote(bundleID, bar, gRestoringWindowsFlag()) || DMSMEngine()) return;" ../statusbar/MSBDLegacyEngines.x || { echo "FAIL  wiring: the note is not refused on the restore / Stage Manager"; fails=1; }
[ $fails = 0 ] && echo "test-launchname: all checks pass" || { echo "test-launchname: checks FAILED"; exit 1; }
