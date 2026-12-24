#!/bin/bash
# Mac test of "one window, one role" (statusbar/SMRoleRepair.h): the transition contexts Stage Manager's own Minimize builds on desktops of four to
# seven windows (its role shift as disassembled on 16.7.7), our desktop join's, and the cases that must be left alone. test-smrolerepair.m.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -fobjc-arc -Wall -Wno-unused-function -framework Foundation -o "$W/trr" test-smrolerepair.m
"$W/trr"
# The rule is asked (511): last of all changes before SpringBoard reads the transition, and the engine watches for removed apps. SRC=: an older copy.
S="${SRC:-..}/statusbar"
python3 -I - "$S" <<'PY'
import re, sys
s = sys.argv[1]
m = open(s + '/MSBDStageManager.x', encoding='utf-8').read()
f = m[m.index('%hook SBWorkspaceApplicationSceneTransitionContext'):]; f = f[:f.index('%orig;')]
calls = re.findall(r'(DMSM(?:HomeKeepsDesktop|JoinDesktop|PlacesInClose|RepairRoles|PlacesInMinimize|DropGoneWindows))\(me', f)
bad = []
if not calls or calls[-1] != 'DMSMDropGoneWindows': bad.append('the finalize hook does not end with DMSMDropGoneWindows (%s)' % ', '.join(calls))
if 'DMSMWatchRemovedApps();' not in m[m.index('static void DMSMEngineInit(void) {'):][:200]: bad.append('the engine does not watch for removed apps')
d = open(s + '/MSBDStageDesktops.x', encoding='utf-8').read()
g = d[d.index('void DMSMDropGoneWindows(id ctx) {'):]; g = g[:g.index('\n}\n')]
if 'DMSMGoneWindowsPlan(slots, gSMGoneApps, opening)' not in g: bad.append('the rule is not told which app is being opened')
if '&& !opening' not in g[g.index('BOOL home = '):][:120]: bad.append('an app being opened can be sent to the Home Screen')
if 'SBInstalledApplicationsDidChangeNotification' not in d: bad.append("SpringBoard's notification is not observed")
print('test-smrolerepair wiring: ' + ('FAIL: ' + '; '.join(bad) if bad else 'ok')); sys.exit(1 if bad else 0)
PY
