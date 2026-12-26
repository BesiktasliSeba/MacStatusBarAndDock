#!/bin/bash
# test-launchended.sh: an app that ends by itself within the 4 s after it was opened in a window (a crash at its start, memory): the next open is a window
# again, not taken for the same launch asked for twice (the real DMWindowLaunchEnded, statusbar/MSBDForceQuit.x, and the real last lines of
# DMWindowedLaunchEligible, statusbar/MSBDAppMenusHost.x). Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
static double gNow = 100; static int gPid;
#define CACurrentMediaTime() gNow
static NSMutableDictionary<NSString *, NSNumber *> *gWindowLaunchUntil;
static int DMAppPid(NSString *b) { return gPid; }
#include "cut.inc"
static NSString *const B = @"com.example.app";
static void opened(double s) { gNow += 60; gWindowLaunchUntil = [NSMutableDictionary dictionary]; gWindowLaunchUntil[B] = @(gNow + s); }
static void ended(void) {
#ifdef HOOKED
    DMWindowLaunchEnded(B);
#endif
}
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    opened(4); gNow += 0.1; ok("just opened: the same launch, it is not caught a second time", !again(B));
    opened(4); gNow += 1; gPid = 0; ended(); ok("it crashed one second after it was opened: opened again, it is a window again", again(B));
    opened(4); gNow += 3; gPid = 0; ended(); ok("the same after three seconds", again(B));
    opened(4); gNow += 0.1; gPid = 0; ended(); ok("the process before this launch ends as it begins: still the same launch", !again(B));
    opened(4); gNow += 1; gPid = 700; ended(); ok("a new process runs already: still the same launch", !again(B));
    opened(8); gNow += 2; gPid = 0; ended(); ok("a cold start behind the cover keeps its own 8 s", !again(B));
    opened(4); gNow += 5; ok("4 s later, without an end: a new launch", again(B));
    return bad; } }
EOM
go() {   # $1: folder, $2: the quit file
  { awk '/^static void DMWindowLaunchEnded\(/ { on = 1 } on { print } on && /^}/ { exit }' "$2"
    echo 'static BOOL again(NSString *bundleID) {'
    awk '/^static BOOL DMWindowedLaunchEligible\(/ { on = 1 } on && /NSNumber \*until = gWindowLaunchUntil/ { p = 1 } p { print } p && /^}/ { exit }' "$R/statusbar/MSBDAppMenusHost.x"; } > "$1/cut.inc"
  local h=""; grep -qF 'dispatch_async(dispatch_get_main_queue(), ^{ DMWindowLaunchEnded(ended); });' "$2" && h=-DHOOKED
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation $h -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
Q="$R/statusbar/MSBDForceQuit.x"; mkdir "$W/real"; go "$W/real" "$Q" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$Q" > "$d/Q"; cmp -s "$Q" "$d/Q" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/Q" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "an app's end does not ask" 's/\^\{ DMWindowLaunchEnded\(ended\); \}\);/^{ });/'
mtf "any end ends the mark" 's/ \|\| until\.doubleValue - CACurrentMediaTime\(\) > 3\.7\) return;/) return;/'
mtf "a new process is not looked at" 's/if \(!until \|\| DMAppPid\(bundleID\) != 0/if (!until || 0/'
fi
[ $bad = 0 ] && echo "PASS  test-launchended" || echo "FAIL  test-launchended"; exit $bad
