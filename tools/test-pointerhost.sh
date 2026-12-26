#!/bin/bash
# test-pointerhost.sh: SpringBoard ends while the pointer is hidden by its word (Hide in Virtual Mac; iPadOS 15: the pointer on the TV desktop) and nobody of ours
# starts again (Safe Mode, the crash guard): the pointer comes back (692). The real MPHostWatch and MPHostGone (statusbar/macpointer/MacPointer.x) and
# common/PointerHost.h with this Mac's notifyd and real processes as SpringBoard. Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
M=../statusbar/macpointer/MacPointer.x; W=$(mktemp -d) || exit 1; trap 'pkill -KILL -f "^$W/"; rm -rf "${W:?}"' EXIT; bad=0; N="com.besiktasliseba.test.pointerhost.$$"
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <signal.h>
#include <errno.h>
#include <sys/wait.h>
#define MSBD_MP_HOST NAME ".host"
#include "NotifyCache.h"
#include "PointerHost.h"
static MSBDNotifyWord gMPWords[3], gMPTVWord; static int gMPHideToken; static BOOL gHidden; static int gUpdates;
static uint64_t MPState(int t) { return gMPWords[2].value; }
static void MPReadWords(void) { MSBDNotifyWordRead(&gMPWords[2]); MSBDNotifyWordRead(&gMPTVWord); }
static void MPUpdateAll(void) { gUpdates++; } static void MPApplyVisibility(void) { gHidden = MPState(0) == 1 || gMPTVWord.value == 1; }
#include "cut.inc"
static void set(const char *n, uint64_t v) { int t; notify_register_check(n, &t); notify_set_state(t, v); }
static void note(void) { MPReadWords(); MPUpdateAll(); MPApplyVisibility(); MPHostWatch(); }   // (the "changed" note's handler)
static void pump(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static pid_t springboard(char **v, const char *word) { pid_t p = fork(); if (!p) { execl(v[0], v[0], "sb", word, NULL); _exit(1); } usleep(300000); return p; }
static void end_(pid_t p) { kill(p, SIGKILL); waitpid(p, NULL, 0); }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(int c, char **v) { @autoreleasepool {
    if (c > 2) { MSBDPointerHostSay(); int t; notify_register_check(v[2], &t); notify_set_state(t, 1); pause(); return 0; }   // (a SpringBoard: hides the pointer and lives)
    const char *hide = NAME ".hide", *tv = NAME ".tv";
    MSBDNotifyWordOpen(&gMPWords[2], hide); gMPHideToken = gMPWords[2].token; MSBDNotifyWordOpen(&gMPTVWord, tv); gMPTVWord.watched = 1; set(NAME ".host", 0);
    pid_t p = springboard(v, hide); note(); pump(0.2); ok("a Virtual Mac in front: hidden, and it stays so while SpringBoard lives", gHidden);
    end_(p); pump(0.3); ok("SpringBoard ends, nobody starts again: the pointer is back", !gHidden && gMPWords[2].value == 0); int n = gUpdates; pump(0.3); ok("... once, and nothing runs after it", gUpdates == n);
    p = springboard(v, tv); note(); BOOL was = gHidden; end_(p); pump(0.3); ok("iPadOS 15, the pointer on the TV desktop: the same", was && !gHidden);
    p = springboard(v, hide); end_(p); note(); pump(0.2); ok("SpringBoard ended before the word was read (this program starts late): back at once", !gHidden);
    p = springboard(v, hide); note(); set(hide, 0); note(); pid_t q = springboard(v, hide); note(); end_(p); pump(0.3); ok("an older SpringBoard's end changes nothing for the one that hides it now", gHidden); end_(q); pump(0.3); ok("... its own end does", !gHidden);
    set(NAME ".host", 0); set(hide, 1); note(); pump(0.2); ok("a SpringBoard that does not say its pid (before 1.9.5.3): as before", gHidden && !gMPHostPid); set(hide, 0); note();
    ok("nothing hidden: nothing watched", (note(), gMPHostPid == 0));
    return bad; } }
EOM
go() { { grep -E '^static (pid_t gMPHostPid|dispatch_source_t gMPHostExit);' "$2"; for f in 'static void MPHostGone(void) {' 'static void MPHostWatch(void) {'; do awk -v s="$f" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; done; } > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -DMSBD_EXT15=1 -DNAME="\"$N.$3\"" -framework Foundation -I"$1" -I../common -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real"; go "$W/real" "$M" r || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$M" > "$d/M"; cmp -s "$M" "$d/M" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/M" m$n > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
mtf "the word outlives its SpringBoard (up to 1.9.5.2)" 's/if \(gMPHostPid == pid\) MPHostGone\(\);/(void)pid;/'
mtf "its end is watched once only, for the first SpringBoard" 's/ \|\| \(pid_t\)said == gMPHostPid\) return;/ || gMPHostPid) return;/'
mtf "the iPadOS 15 word is left" 's/    if \(gMPTVWord\.token\) notify_set_state\(gMPTVWord\.token, 0\);\n//'
grep -q '{ MSBDPointerHostSay(); notify_register_check("com.besiktasliseba.macpointer.config"' ../statusbar/MSBDInputRouter.x && grep -A3 '^static void XSetPointerOnTV(BOOL on) {' ../statusbar/Ext15Desktop.m | grep -q 'if (on) MSBDPointerHostSay();' \
  && echo "PASS  SpringBoard says its pid before either word" || { echo "FAIL  SpringBoard does not say its pid"; bad=1; }
[ $bad = 0 ] && echo "PASS  test-pointerhost" || echo "FAIL  test-pointerhost"; exit $bad
