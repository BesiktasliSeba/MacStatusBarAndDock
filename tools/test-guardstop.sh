#!/bin/bash
# test-guardstop.sh: SpringBoard comes up without MacStatusBar&Dock, the crash guard's stop or an untested iPadOS (692): the helpers that wait for its word hear it,
# once per change and not from the second loader again (the real MSBDVersionAllowed, common/VersionGate.h, with this Mac's notifyd), and the root helper lets the
# other engines, BigSurCenter and Destra load again at its look after the start (the real lines of SpringBoardLook, macsettings/sshtoggled/main.m).
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0; N="com.besiktasliseba.test.guardstop.$$"
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <notify.h>
static int gWant = 1;
#include "gate.h"
static NSMutableArray *gDid; static BOOL gBusy; static int checkedPid, pid = 500; static long age = 30;
static BOOL DpkgBusy(void) { return gBusy; } static BOOL TweakMeantToRun(void) { return gWant; } static void CheckMacStatusBarOff(NSString *r) { [gDid addObject:@"switched off?"]; }
static void ApplyEngines(NSString *r) { [gDid addObject:@"engines let go"]; } static void SpringBoardLookIn(double s) { [gDid addObject:@"later"]; }
static NSString *look(void) { [gDid removeAllObjects]; checkedPid = 0;
#include "look.inc"
    return [gDid componentsJoinedByString:@", "]; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    __block int notes = 0; int t; gDid = [NSMutableArray array]; notify_register_dispatch(MSBD_GATE_STATE, &t, dispatch_get_main_queue(), ^(int x) { notes++; });
    void (^pump)(void) = ^{ [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]]; };
    MSBDVersionAllowed(1); pump(); ok("SpringBoard says that it runs with us: heard", notes == 1 && MSBDGateReadState(MSBD_GATE_STATE) == 2);
    MSBDVersionAllowed(1); pump(); ok("the second loader says the same: no second note", notes == 1); ok("... the look after the start: nothing to let go", [look() isEqual:@"switched off?"]);
    gWant = 1; int runs = MSBDGateSay(0); pump(); ok("a full disk: SpringBoard loads nothing and says so, though the tweak is on (681)", !runs && notes == 2 && MSBDGateReadState(MSBD_GATE_STATE) == 1 && !MSBDVersionAllowed(0)); MSBDVersionAllowed(1); pump(); notes = 1;
    gWant = 0; MSBDVersionAllowed(1); pump(); ok("the next one runs without us: heard at once", notes == 2 && MSBDGateReadState(MSBD_GATE_STATE) == 1);
    ok("... and the other engines may load again", [look() isEqual:@"switched off?, engines let go"]);
    gWant = 1; ok("turned on again in Settings, SpringBoard not restarted yet: left as it is", [look() isEqual:@"switched off?"]);
    gWant = 0; age = 5; ok("too young: later, as before", [look() isEqual:@"later"]); age = 30; gBusy = YES; ok("a package transaction: later, as before", [look() isEqual:@"later"]);
    return bad; } }
EOM
go() {   # $1: folder, $2 the gate, $3 the helper
  sed "s|^#define MSBD_GATE_STATE .*|#define MSBD_GATE_STATE \"$N.$4\"|; s|^static inline int MSBDGateWanted(void) .*|static inline int MSBDGateWanted(void) { return gWant; }|" "$2" > "$1/gate.h"
  awk '/^    if \(pid != checkedPid\) \{/ {p=1; next} p && /^    \} else if/ {exit} p {print}' "$3" > "$1/look.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -framework Foundation -I"$1" -I"$R/common" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
G="$R/common/VersionGate.h"; S="$R/macsettings/sshtoggled/main.m"; mkdir "$W/real" "$W/m1" "$W/m2"; go "$W/real" "$G" "$S" r || bad=1
if [ -z "$TREE" ]; then
  sed 's/^    if (was != .*notify_post(MSBD_GATE_STATE);.*$/    (void)was;/' "$G" > "$W/m1/G"; cmp -s "$G" "$W/m1/G" && { echo "FAIL  copy 1 did not change"; bad=1; }
  go "$W/m1" "$W/m1/G" "$S" m1 2>&1 | grep -q '^FAIL  the next one' && echo "PASS  made to fail: said to nobody (up to 1.9.5.2)" || { echo "FAIL  not noticed: said to nobody"; bad=1; }
  sed '/MSBDGateReadState(MSBD_GATE_STATE) == 1 && !TweakMeantToRun()) ApplyEngines/d' "$S" > "$W/m2/S"; cmp -s "$S" "$W/m2/S" && { echo "FAIL  copy 2 did not change"; bad=1; }
  go "$W/m2" "$G" "$W/m2/S" m2 2>&1 | grep -q '^FAIL  \.\.\. and the other' && echo "PASS  made to fail: kept from loading until a restart (up to 1.9.5.2)" || { echo "FAIL  not noticed: kept until a restart"; bad=1; }
fi
[ $bad = 0 ] && echo "PASS  test-guardstop" || echo "FAIL  test-guardstop"; exit $bad
