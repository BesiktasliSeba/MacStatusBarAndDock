#!/bin/bash
# Mac test of MacAppBridge's title-bar tint refresh (appbridge/AppBridge.x MABStartTintReports, battery drain F4): the 4 s timer runs only while
# the app is active (MABPublishTint does nothing otherwise) -- started on becoming active (or at once if active already), stopped on resigning
# active and on entering the background; it never ran for ever in apps kept running in the background or behind a locked screen again.
set -e
cd "$(dirname "$0")"
B=../appbridge/AppBridge.x
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
F="awk '/^static void MABStartTintReports\\(void\\) \\{/,/^}/' $B"
check "the 4 s timer is made only inside start(), once (no timer made outside it)" \
  "$F | awk '/void \\(\\^start\\)\\(void\\) = \\^\\{/{s=NR} /if \\(t\\) return;/{g=NR} /timerWithTimeInterval:4.0/{t=NR; n++} /^        \\};/&&s&&!e{e=NR} END{exit !(s && g > s && t > g && e > t && n == 1)}'"
check "started on becoming active" "$F | grep -q 'addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:mq usingBlock:^(NSNotification \\*n) { start(); }'"
check "  ... or at once when the app is active already" "$F | grep -q 'if (\\[UIApplication sharedApplication\\].applicationState == UIApplicationStateActive) start();'"
check "stopped on resigning active (a locked screen, another window in front)" "$F | grep -q 'addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:mq usingBlock:^(NSNotification \\*n) { stop(); }'"
check "  ... and on entering the background" "$F | grep -q 'addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:mq usingBlock:^(NSNotification \\*n) { stop(); }'"
check "stop() invalidates and forgets the timer" "$F | grep -q 'void (^stop)(void) = ^{ \\[t invalidate\\]; t = nil; };'"
check "the publish still asks for the active state itself" "awk '/^static void MABPublishTint\\(void\\) \\{/,/^}/' $B | grep -q 'app.applicationState != UIApplicationStateActive) return;'"
# Tint Resize Handles off (1.9.5.2): nothing repeats in the app in front. SpringBoard posts the switch after it has changed the state.
check "SpringBoard posts Tint Resize Handles after it has changed the state, and only a change" \
  "awk '/static int tintToken = NOTIFY_TOKEN_INVALID; static uint64_t tintPublished = 0;/{a=NR} a&&/notify_set_state\\(tintToken, want\\)/{s=NR} a&&/if \\(was != want\\) notify_post\\(\"com.besiktasliseba.appbridge.tintgrips\"\\);/{p=NR} END{exit !(a && s > a && p > s && p - a < 9)}' ../statusbar/MSBDCoreInit.x"
check "  ... and says it is off with Mac Status Bar off and with the stock status bar, where no window has handles of ours" \
  "awk '/^        if \\(!enabled\\) \\{/{e=NR} e&&/^            DMTintSwitchSay\\(NO\\);/{o=NR} e&&!r&&/^            return;/{r=NR} /^    if \\(gStockBar\\) \\{ .*DMTintSwitchSay\\(NO\\);/{s=NR} /^        DMTintSwitchSay\\(tint\\);/{t=NR} END{exit !(e && o && r && s && t && e < o && o < r)}' ../statusbar/MSBDCoreInit.x"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-tint.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
# That function played: iPadOS may give it the token 0, which is one like any other; no token (-1): tried again at the next change
say() {   # $1 the source file, $2 the program
  { cat <<'C'
#include <stdio.h>
#include <stdint.h>
#include <objc/objc.h>
#define NOTIFY_TOKEN_INVALID -1
#define NOTIFY_STATUS_OK 0
static int gives, taken, posts; static uint64_t state[4];
static uint32_t notify_register_check(const char *n, int *t) { if (gives < 0) return 1; taken++; *t = gives; return 0; }
static uint32_t notify_get_state(int t, uint64_t *s) { *s = state[t]; return 0; }
static uint32_t notify_set_state(int t, uint64_t s) { state[t] = s; return 0; }
static uint32_t notify_post(const char *n) { posts++; return 0; }
C
    awk '/static void DMTintSwitchSay\(BOOL tint\) \{$/,/^}/' "$1"
    cat <<'C'
int main(int argc, char **argv) {
    int bad = 0;
#define ROW(c, what) do { if (!(c)) { bad++; printf("FAIL  %s: taken %d, state %d, posts %d\n", what, taken, (int)state[0], posts); } } while (0)
    gives = -1; DMTintSwitchSay(YES); ROW(!taken && !posts, "no token yet");
    gives = 0; DMTintSwitchSay(NO); ROW(taken == 1 && state[0] == 2 && posts == 1, "the token 0, switched off");
    DMTintSwitchSay(NO); ROW(taken == 1 && posts == 1, "the same again");
    DMTintSwitchSay(YES); ROW(taken == 1 && state[0] == 1 && posts == 2, "switched on");
    return bad != 0;
}
C
  } > "$2.m"
  clang -framework Foundation -o "$2" "$2.m" 2> "$2.txt" || { head -5 "$2.txt"; return 3; }
  "$2"
}
if say ../statusbar/MSBDCoreInit.x "$W/say"; then echo "PASS  SpringBoard says it with any token iPadOS gives, 0 too, and once"; else echo "FAIL  what SpringBoard says"; fails=1; fi
sed 's/tintToken == NOTIFY_TOKEN_INVALID/!tintToken/; s/tintToken = NOTIFY_TOKEN_INVALID/tintToken = 0/g' ../statusbar/MSBDCoreInit.x > "$W/zero.x"
if say "$W/zero.x" "$W/zero" > "$W/zero.log"; then echo "FAIL  not caught: the token 0 taken for none"; fails=1; elif grep -q '^FAIL' "$W/zero.log"; then echo "PASS  caught: the token 0 taken for none"; else echo "FAIL  the copy does not build: $(head -1 "$W/zero.log")"; fails=1; fi
# The function itself, compiled with stand-ins (tools/test-tinttimer.m) and played: a virtual clock counts what wakes an app in front that nobody
# touches. The same rows play the timer as it was, with the switch off: they must fail there.
play() {   # $1 the source file, $2 the program
  awk '/^#define kMABTintSwitch/,/^}/' "$1" > "$2.inc"
  awk '/^static void MABStartTintReports\(void\) \{/,/^}/' "$1" >> "$2.inc"
  clang -fobjc-arc -framework Foundation -Wno-deprecated-declarations -DTINT_INC="\"$2.inc\"" -o "$2" test-tinttimer.m 2> "$2.txt" || { head -5 "$2.txt"; return 3; }
  "$2"
}
play "$B" "$W/new" || { echo "FAIL  the played rows"; fails=1; }
grep -v '^            if (MABTintSwitchOff()) return;$' "$B" > "$W/old.x"
rc=0; play "$W/old.x" "$W/bad" > "$W/bad.log" || rc=$?
if [ $rc = 1 ]; then echo "PASS  caught: the timer with the switch off ($(grep '^FAIL' "$W/bad.log" | head -1 | cut -c7-))"; else echo "FAIL  not caught (rc $rc): the timer with the switch off"; fails=1; fi
[ $fails = 0 ] && echo "test-tinttimer: all checks pass" || { echo "test-tinttimer: checks FAILED"; exit 1; }
