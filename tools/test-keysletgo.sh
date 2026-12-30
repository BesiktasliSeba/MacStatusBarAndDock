#!/bin/bash
# test-keysletgo.sh: with the stock status bar, or switched off, no app keeps a key for us any more (694). The real DMKeysLetGo and DMQuitPublishCmdQYours
# (statusbar/MSBDInputRouter.x) on this Mac's own notifyd, under names of the test's own that another program holds, as an app does over a respring.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; X=$R/statusbar/MSBDInputRouter.x; C=$R/statusbar/MSBDCoreInit.x; W=$(mktemp -d) || exit 1; N=com.besiktasliseba.test.keysletgo.$$; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <notify.h>
#define kMSBDQuitYoursState NAME ".quit"
#define kMSBDCSWantedState NAME ".wanted"
#define kMSBDKCYoursState NAME ".yours"
static BOOL gGA; static BOOL MSBDGuidedAccessActive(void) { return gGA; } static BOOL gStockBar, gOff, gCustom, gQuitListens = YES; static BOOL DMStockBarPending(void) { return NO; } static BOOL DMBeingSwitchedOff(void) { return gOff; } static int gKCYours; enum { kMSBDQuitHIDQ = 20, kMSBDModCommand = 1 };
static BOOL MSBDKCYoursTakes(int *y, int k, int m) { return gCustom; } static uint64_t MSBDQuitStateWord(BOOL l, BOOL c) { return l ? 2 | (c ? 1 : 0) : 0; }
#define MSBD_KEYS_WORDS { kMSBDQuitYoursState, kMSBDCSWantedState, kMSBDKCYoursState }
#include "KeysLetGo.h"
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static uint64_t app(const char *n, int *posts) { static int tok[3]; const char *all[] = { kMSBDQuitYoursState, kMSBDCSWantedState, kMSBDKCYoursState }; uint64_t s = 0;   // (an app that ran on: it looked before and holds the name)
    for (int i = 0; i < 3; i++) { if (!tok[i]) notify_register_check(all[i], &tok[i]); if (!strcmp(all[i], n)) { notify_get_state(tok[i], &s); int c = 0; if (posts) { notify_check(tok[i], &c); *posts = c; } } } return s; }
int main(void) { @autoreleasepool {
    int p = 0; app(kMSBDQuitYoursState, &p); DMQuitPublishCmdQYours(); ok("running: the apps hand Command-Q over", app(kMSBDQuitYoursState, NULL) == 2);
    gGA = YES; DMQuitPublishCmdQYours(); ok("a Guided Access session: Command-Q is its app's (701)", app(kMSBDQuitYoursState, NULL) == 0); gGA = NO; DMQuitPublishCmdQYours(); ok("... after it ours again", app(kMSBDQuitYoursState, NULL) == 2);
    gQuitListens = NO; DMQuitPublishCmdQYours(); ok("nobody quits on it (that piece left out after a crash): Command-Q is the apps' own", app(kMSBDQuitYoursState, NULL) == 0); gQuitListens = YES; DMQuitPublishCmdQYours(); ok("... somebody does: ours again", app(kMSBDQuitYoursState, NULL) == 2);
    int t; notify_register_check(kMSBDCSWantedState, &t); notify_set_state(t, 1); notify_cancel(t); notify_register_check(kMSBDKCYoursState, &t); notify_set_state(t, 1ULL << 32); notify_cancel(t);
    app(kMSBDCSWantedState, &p); app(kMSBDKCYoursState, &p); ok("a respring: an app that ran on still sees the words of before", app(kMSBDCSWantedState, NULL) == 1 && app(kMSBDKCYoursState, NULL) == 1ULL << 32);
    DMKeysLetGo(); ok("started with the stock status bar: Command-Q, the shortcuts and the key tweaks' keys are the apps' own", !app(kMSBDQuitYoursState, NULL) && !app(kMSBDCSWantedState, NULL) && !app(kMSBDKCYoursState, NULL));
    app(kMSBDCSWantedState, &p); ok("... and they are told", p == 1); DMKeysLetGo(); app(kMSBDCSWantedState, &p); ok("... once", p == 0);
    DMQuitPublishCmdQYours(); gOff = YES; DMQuitPublishCmdQYours(); ok("switched off, \"Later\": Command-Q is the apps' own at once", !app(kMSBDQuitYoursState, NULL)); gOff = NO; DMQuitPublishCmdQYours(); ok("... on again: ours", app(kMSBDQuitYoursState, NULL) == 2);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
{ fn "$X" 'static void DMQuitPublishCmdQYours(void) {'; grep -m1 '^static void DMKeysLetGo(void) {' "$X"; } > "$W/cut.inc"
clang -fobjc-arc -Wall -Wno-unused-function -DNAME="\"$N\"" -framework Foundation -I"$W" -I"$R/common" -o "$W/t" "$W/t.m" && "$W/t" || bad=1
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
c "asked as SpringBoard starts, with the stock status bar and switched off" "grep -qF '    if (gStockBar) { MSBDSpotlightPublishOff(); DMKeysLetGo();' $C && awk '/^        if \\(!enabled\\) \\{/ {f=1} f && /^            DMKeysLetGo\\(\\);/ {a=1} f && /^            return;/ {exit !a}' $C"
c "the root helper's word that it is off is heard" "fn $X 'static void DMQuitInstallCmdQShortcut(void) {' | grep -qF 'notify_register_dispatch(MSBD_GATE_STATE, &offTok, dispatch_get_main_queue(), ^(int t) { DMQuitPublishCmdQYours(); if (gCSStarted) { DMCSPublishStates(); DMKCYoursPublish(); } });' && awk '/^static void RestoreForOff\\(/ {f=1} f && /fopen\\(OFFMARKER/ {m=NR} f && /notify_post\\(MSBD_GATE_STATE\\)/ {p=NR} f && /^}/ {exit !(m && p > m)}' $R/macsettings/sshtoggled/main.m"
c "switched off, \"Later\": the shortcuts' keys and the key tweaks' are the apps' own too (682)" "fn $X 'static void DMCSPublishStates(void) {' | grep -qF 'uint64_t wanted = DMCSAppsTaken() && !DMBeingSwitchedOff() ? 1 : 0;' && fn $X 'static void DMKCYoursPublish(void) {' | grep -qF 'uint64_t want = DMBeingSwitchedOff() ? 0 : MSBDKCYoursState(&gKCYours);'"
c "SpringBoard starts without MacStatusBarCore (the crash guard's stop, an untested iPadOS): its loader lets the keys go" "grep -qF 'if ((kind & kSpringBoard) && !coreLoaded) { quitSetGone = unlink(kMSBDPrewarmQuitSetFile) == 0; MSBDKeysLetGo(); }' $R/loader/Loader.c"
c "SpringBoard starts without us at all (switched off in Choicy or iCleaner Pro): the root helper does" "fn $R/macsettings/sshtoggled/main.m 'static void CheckMacStatusBarOff(NSString *reason) {' | awk '/if \\(alive == \\(uint64_t\\)sbpid \\|\\| !off\\) return;/ {a=NR} /^    MSBDKeysLetGo\\(\\);/ {b=NR} /if \\(Exists\\(@OFFMARKER\\)\\)/ {c=NR} END {exit !(a && b > a && c > b)}'"
c "the three words are the ones the apps look at" "( for n in kMSBDQuitYoursState:QuitPurge.h kMSBDCSWantedState:CustomShortcutsRule.h kMSBDKCYoursState:KeyboardChords.h; do w=\$(sed -n \"s/^#define \${n%%:*} *\\(\\\"[^\\\"]*\\\"\\).*/\\1/p\" $R/common/\${n##*:}); [ -n \"\$w\" ] && grep -qF \"\$w\" $R/common/KeysLetGo.h || exit 1; done )"
[ $bad = 0 ] && echo "PASS  test-keysletgo" || echo "FAIL  test-keysletgo"; exit $bad
