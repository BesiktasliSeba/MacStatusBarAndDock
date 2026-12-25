#!/bin/bash
# test-sshwatch.sh: the root helper watches SpringBoard and cfprefsd (their end, from the kernel) instead of a process list every 10 s (1.8.9.3;
# tools/test-sshwatch.m says what is checked). 1. test-sshwatch.m on the real code cut out of main.m; SSHW_M: another copy, e.g. the code
# before (its 10 s check: the idle checks must fail there); 2. site checks; 3. made-to-fail copies (each must fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M0=${SSHW_M:-../macsettings/sshtoggled/main.m}
fails=0
check() { if (eval "$2"); then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
between() { awk -v a="$2" -v b="$3" 'index($0, a) == 1 {f=1} f && index($0, b) == 1 {exit} f {print}' "$1"; }   # from a line up to (not with) a line
code() {   # $1 main.m: the cfprefsd watch, SpringBoard's look and its watch (the code before: its 10 s check)
  if grep -q '^static void WatchPrefsDaemons(NSString \*signature) {' "$1"; then
    between "$1" 'static void PrefsDaemonsLook(NSString *why);' 'static void PrefsDaemonsLook(NSString *why) { @autoreleasepool {'
    fn "$1" 'static void PrefsDaemonsLook(NSString *why) { @autoreleasepool {'
    grep '^static BOOL gChecksResting, gSpringBoardLookDue;' "$1"
    between "$1" 'static void SpringBoardLookIn(double seconds);' 'static void WatchForMacStatusBarOff(void) {'
    grep '^static void WatchForMacStatusBarOff(void) {' "$1"
  else
    echo 'static dispatch_source_t gConfigTimer, gSpringBoardTimer;'
    fn "$1" 'static void WatchForMacStatusBarOff(void) {'
  fi
}
run() {   # $1 main.m, $2 extra flags, $3 quiet, $4 the one phase to run (none: all)
  local d=$W/r$RANDOM; mkdir -p "$d"
  code "$1" > "$d/sshwatch.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable $2 -I"$d" -framework Foundation -o "$d/t" test-sshwatch.m > "$d/build.txt" 2>&1 \
    || { [ -n "$3" ] || { echo "(test-sshwatch.m does not build against $1:)"; grep -m 3 'error:' "$d/build.txt"; }; return 3; }
  if [ -n "$3" ]; then "$d/t" $4 > "$d/out.txt" 2>&1; else "$d/t" $4; fi
}
if [ -n "$SSHW_M" ]; then run "$M0" "-DSSHW_OLD"; exit $?; fi
run "$M0" "" || fails=1
M=../macsettings/sshtoggled/main.m
check "no repeating timer looks for SpringBoard or cfprefsd any more (the 10 s check is gone)" \
  "! grep -q 'gSpringBoardTimer' $M && fn $M 'static void WatchForMacStatusBarOff(void) {' | grep -q 'SpringBoardLookIn(5);'"
check "SpringBoard's end watched by the kernel (a process source on its pid), the look 5 s after it ends" \
  "fn $M 'static void SpringBoardLook(void) { @autoreleasepool {' | grep -q 'dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid, DISPATCH_PROC_EXIT, dispatch_get_main_queue());' \
   && fn $M 'static void SpringBoardLook(void) { @autoreleasepool {' | grep -q 'dispatch_source_set_event_handler(exitWatch, ^{ SpringBoardLookIn(5); });'"
check "cfprefsd's end watched from the start, and the start-over check 5 s after it ends" \
  "fn $M 'int main(int argc, char **argv) {' | grep -q 'WatchPrefsDaemons(gPrefsDaemons);' && fn $M 'static void WatchPrefsDaemons(NSString *signature) {' | grep -q 'DISPATCH_PROC_EXIT' \
   && fn $M 'static void WatchPrefsDaemons(NSString *signature) {' | grep -q 'dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 \* NSEC_PER_SEC)'"
check "screen off: the look waits; screen on: it is made (or cfprefsd looked at once)" \
  "fn $M 'static void WatchScreen(void) {' | grep -q 'gChecksResting = YES;' && fn $M 'static void WatchScreen(void) {' | grep -q 'if (gSpringBoardLookDue) SpringBoardLook(); else PrefsDaemonsLook(@\"the screen came on\");'"
check "the log's time: strftime, no NSDateFormatter made per line" "! grep -q 'NSDateFormatter' $M && fn $M 'static void ELog(NSString *fmt, ...) {' | grep -q 'strftime(when, sizeof when, \"%Y-%m-%d %H:%M:%S\", &tm);'"
mutant() {   # $1 name, $2 site, $3 replacement, $4 the phase that must fail: main.m with one part broken
  local m=$W/m-$1.m
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[3])==1, "mutant site not found"; open(sys.argv[2],"w").write(s.replace(sys.argv[3], sys.argv[4]))' $M "$m" "$2" "$3" || return 1
  run "$m" "" quiet "$4"; [ $? = 1 ]   # (a copy that does not build proves nothing: 3)
}
check "made to fail: SpringBoard's end not watched (a new SpringBoard never checked)" "mutant noexit '        if (exitWatch) { dispatch_source_set_event_handler(exitWatch, ^{ SpringBoardLookIn(5); }); dispatch_resume(exitWatch); }' '        if (exitWatch) { dispatch_source_set_event_handler(exitWatch, ^{ }); dispatch_resume(exitWatch); }' sbexit"
check "made to fail: cfprefsd's end not followed by the start-over check" "mutant noprefsd '            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ PrefsDaemonsLook([NSString stringWithFormat:@\"cfprefsd %d ended\", (int)pid]); });' '' prefsd"
check "made to fail: the look keeps polling every 10 s" "mutant poll '        if (age >= 25 && !DpkgBusy()) { checkedPid = pid; CheckMacStatusBarOff(@\"SpringBoard started\"); }' '        if (age >= 25 && !DpkgBusy()) { checkedPid = pid; CheckMacStatusBarOff(@\"SpringBoard started\"); SpringBoardLookIn(10); }' idle"
check "made to fail: the new SpringBoard's look decides no configuration (Safe Mode ended unseen for a minute)" "mutant noconfig '    EvaluateMacStatusBarConfig(@\"SpringBoard'\\''s look\");   // (the end of Safe Mode comes with a new SpringBoard: what changed meanwhile is decided now)' '' sbexit"
check "made to fail: the screen-off rest ignored" "mutant rest '    if (gChecksResting) { gSpringBoardLookDue = YES; return; }   // (screen off: when it comes on)' '' screen"
[ $fails = 0 ] && echo "test-sshwatch: all checks pass" || { echo "test-sshwatch: FAILED"; exit 1; }
