#!/bin/bash
# test-chargefresh.sh: the Charge Limit's job starts over as a fresh process after cfprefsd started over, once that changes nothing (1.8.9.3;
# tools/test-chargefresh.m says what). The job (chargehelper/main.m; CF_MAIN: another copy, e.g. the code before: its checks must fail) runs on a
# simulated iPad (chargejob-sim.h), one scenario per process; then site checks; then made-to-fail copies (each must fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M0=${CF_MAIN:-../chargehelper/main.m}
COMMON=$(cd ../common && pwd)
SCEN="unplugged holding cut plugged unchanged startloop looprest installs crashloop freshstart freshstart-soc"
build() {   # $1 main.m, $2 dir
  local d=$2
  mkdir -p "$d/tools" "$d/chargehelper" && cp chargejob-sim.h test-chargefresh.m "$d/tools/" && cp "$1" "$d/chargehelper/main.m" && ln -s "$COMMON" "$d/common" || return 1
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations -DDEBUG=0 -DkStateDir="\"$d/state\"" -DkLogFile="\"$d/msbdcharge.log\"" \
        -framework Foundation -o "$d/t" "$d/tools/test-chargefresh.m" 2>"$d/cc.txt" || { cat "$d/cc.txt" | grep error | head -3; return 1; }
}
FAILED=""
run() {   # $1 dir, $2 quiet
  local d=$1 q=$2 s
  FAILED=""
  for s in $SCEN; do
    rm -rf "$d/state" "$d/msbdcharge.log"
    if [ -n "$q" ]; then "$d/t" $s >/dev/null 2>&1 || FAILED="$FAILED $s"
    else echo "-- $s"; "$d/t" $s || FAILED="$FAILED $s"; fi
  done
}
fails=0
build "$M0" "$W/real" || { echo "FAIL  the job did not build against $M0"; echo "test-chargefresh: FAILED"; exit 1; }
run "$W/real"
if [ -n "$FAILED" ]; then echo "FAIL  scenarios fail:$FAILED"; fails=1; else echo "PASS  all $(echo $SCEN | wc -w | tr -d ' ') scenarios"; fi
[ -n "$CF_MAIN" ] && exit $fails
M=../chargehelper/main.m
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
check() { if (eval "$2"); then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the job's minute asks for it (after its look and its idle end), as the simulator's minute does" \
  "grep -qF 'dispatch_source_set_event_handler(gTimer, ^{ Evaluate(nil); if (!ChargeWanted()) EndIdle(@\"tick\"); FreshCopyIfIdle(@\"tick\"); });' $M && grep -qF 'FreshCopyIfIdle(@\"tick\");' chargejob-sim.h"
check "the start over is an exec of the job's own path with --fresh-copy (launchd keeps the pid), the lock file closed on exec" \
  "fn $M 'static void FreshCopyIfIdle(NSString *why) {' | grep -qF 'char *argv[] = { (char *)\"msbdcharge\", (char *)\"--fresh-copy\", NULL };' && grep -qF '#define MSBD_CHARGE_FRESH_START(path, argv) execv(path, argv)' $M \
   && grep -qF 'open(kStateDir \"/chargelimit.lock\", O_RDWR | O_CREAT | O_CLOEXEC, 0600)' $M"
check "the fresh job: no reset of an earlier run (it held nothing), no start counted" \
  "grep -qF 'else ResetCharging(nil, NO, NO);' $M && grep -qF 'if (!fresh) [starts addObject:@(now)];' $M"
check "the log's time: strftime, no NSDateFormatter made per line" "! grep -q 'NSDateFormatter' $M && fn $M 'static void Log(NSString *fmt, ...) {' | grep -qF 'strftime(when, sizeof when, \"%Y-%m-%d %H:%M:%S\", &tm);'"
mutant() {   # $1 name, $2 site, $3 replacement: main.m with one part broken; the scenarios must fail
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[3])==1, "mutant site not found"; open(sys.argv[2],"w").write(s.replace(sys.argv[3], sys.argv[4]))' $M "$W/m-$1.m" "$2" "$3" || return 1
  build "$W/m-$1.m" "$W/m-$1" 2>/dev/null || return 1
  run "$W/m-$1" quiet; [ -n "$FAILED" ]
}
check "made to fail: never asked (the code before: the copy old for good)" "mutant never '    if (!gPrefsCopyOld || !gIsJob || !gRunning) return;' '    return;'"
check "made to fail: asked while ours is held" "mutant held '    if (gHold || gDown || gAwake || gAwakeNext || gPCIOn || gSocToken || gSocLeft || gChteOn || (gOwnCutEnded > 0 && now - gOwnCutEnded < 30)) return;   // (as EndIdle)' ''"
check "made to fail: asked with the cable in" "mutant cable '    if (!b || Int(b, @\"AppleRawExternalConnected\") != 0) return;' ''"
check "made to fail: asked at every look (no 10 minutes)" "mutant often '    if (gFreshStartAt > 0 && now - gFreshStartAt < 600) return;' ''"
check "made to fail: asked during a start loop's idle run" "mutant loop '    if (!gPrefsCopyOld || !gIsJob || !gRunning) return;' '    if (!gPrefsCopyOld || !gIsJob) return;'"
check "made to fail: idle for the rest of the run (up to 1.9.4)" "mutant rest '    if (!gRunning && MSBDChargeLoopOver(gIdleSince, now)) { gRunning = 1; gIdleSince = 0; Log(@\"an hour without another start: back at work\"); }' ''"
check "made to fail: an install's restarts counted" "mutant installs '                if (st[@\"starts\"]) { [st removeObjectForKey:@\"starts\"]; [st writeToFile:@kStateFile atomically:YES]; }' ''"
check "made to fail: no start loop at all" "mutant noloop '        if (MSBDChargeStartLoop(times, n, now)) {' '        if (0) {'"
check "made to fail: the fresh job counted as a start" "mutant count '        if (!fresh) [starts addObject:@(now)];' '        [starts addObject:@(now)];'"
check "made to fail: the hold chosen before the battery is found (up to 1.9.5.3)" "mutant nobattery '        FindBattery();
        gSoc = 0; gSocWant = -1;' '        gSoc = 0; gSocWant = -1;'"
[ $fails = 0 ] && echo "test-chargefresh: all checks pass" || { echo "test-chargefresh: FAILED"; exit 1; }
