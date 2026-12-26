#!/bin/bash
# FEATURE: system-utils
# test-autoquitaudio.sh -- Auto-Quit under critical memory never closes an app that plays beside another one (653). TREE=<dir>: another tree, e.g. the
# code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDSystemUtilities.m; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
build() { mkdir -p "$2"; awk 'index($0, "static NSDictionary<NSNumber *, NSDictionary *> *DMMemRunningAppsByPid(") == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1" > "$2/aq-real.inc"; [ -s "$2/aq-real.inc" ] || { echo "FAIL  the function was not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-undeclared-selector -framework Foundation -I"$2" -o "$2/t" test-autoquitaudio.m; }
build "$S" "$W/real" && "$W/real/t" || fails=1
if [ -z "${TREE:-}" ]; then
  mkdir -p "$W/m"; sed 's/^ *\[audio addObjectsFromArray:MSBDAudioPlayingBundleIDsGet() ?: @\[\]\];$//' "$S" > "$W/m/c.m"
  if cmp -s "$W/m/c.m" "$S"; then echo "FAIL  mtf: the copy did not change"; fails=1; elif ! build "$W/m/c.m" "$W/m" > /dev/null 2>&1; then echo "FAIL  mtf: did not build"; fails=1
  elif "$W/m/t" > "$W/m/o.txt"; then echo "FAIL  mtf only the one app of Now Playing is asked, as up to 1.9.5.2: not caught"; fails=1; else echo "PASS  mtf only the one app of Now Playing is asked, as up to 1.9.5.2: caught"; fi
fi
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
c "memory gets critical while a look is under way: one more look right after it (695)" "grep -qF 'dispatch_source_set_event_handler(src, ^{ if (gMemSampling) gMemSampleAgain = YES; else DMMemMonTriggerSample(NO); });' $S && grep -A1 -F '                gMemSampling = NO;' $S | grep -qF 'if (gMemSampleAgain) { gMemSampleAgain = NO; dispatch_async(dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(NO); }); }'"
c "the banner's Quit is never for the app in use, and it does not come beside an Auto-Quit (695)" "fn $S 'static void DMMemMonEvaluateAlertsOnMain(' | awk '/DMForceQuitBundle\(picked\.bundleID\);/ {a=NR} a && NR == a + 1 && /^            return;/ {b=1} /if \(g\.canQuit && !\[visibleBids containsObject:g\.bundleID\]\) \{ top = g; break; \}/ {c=1} END {exit !(b && c)}'"
c "a window dropped on another desktop while the pictures are let go: that desktop is drawn from its parts (695)" "fn $(dirname "$S")/MSBDMacSwitcher.m 'static void DMMSWDeskTakesWindow(' | grep -A1 -F '    if (!gMSWShots[key]) info.shotOK = NO;' | grep -qF 'UIView *base = info.shotOK ? gMSWShots[key] : DMMSWComposedDesktop(toId, bounds);'"
c "web apps that ran on over SpringBoard's end are watched again (695)" "fn $(dirname "$S")/MSBDWebAppUnload.m 'void MSBDWebAppUnloadNoteStart(void) {' | grep -qF 'if (running.count) WUStart();' && grep -qF 'MSBDWebAppHomeInit(); MSBDWebAppUnloadNoteStart(); }' $(dirname "$S")/MSBDCoreInit.x"
[ $fails = 0 ] && echo "test-autoquitaudio: all pass" || { echo "test-autoquitaudio: FAILED"; exit 1; }
