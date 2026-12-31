#!/bin/bash
# test-enginewait.sh: Window Engine with iCleaner Pro: Respring Now waits until the root helper has renamed the engines' files, at most 3 s (up to 1.9.5.2 it
# did not wait: tapped quickly, the old engine loaded once more). The real button and MSBChoiceFilesStand (MSBRootListController.m) with the real table
# (common/ExclusiveChoice.h) on a folder of this test's own. Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include "ExclusiveChoice.h"
#define MSBD_ENGINES_APPLY NAME ".apply"
#define MSBD_ENGINES_DONE NAME ".done"
#include "EnginesApply.h"
#define UIApplicationWillResignActiveNotification @"resign"
#define UIApplicationWillTerminateNotification @"terminate"
static NSString *kMSBTweakDir; static double gAt;
static void MSBRespring(void) { gAt = CFAbsoluteTimeGetCurrent(); }
#include "cut.inc"
static void files(NSArray *names) { [[NSFileManager defaultManager] removeItemAtPath:kMSBTweakDir error:nil]; mkdir(kMSBTweakDir.fileSystemRepresentation, 0755); for (NSString *n in names) [@"x" writeToFile:[kMSBTweakDir stringByAppendingPathComponent:n] atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
static void ren(NSString *a, NSString *b) { rename([kMSBTweakDir stringByAppendingPathComponent:a].fileSystemRepresentation, [kMSBTweakDir stringByAppendingPathComponent:b].fileSystemRepresentation); }
static double pressed(BOOL via, NSString *engine, double limit) { gAt = 0; double t = CFAbsoluteTimeGetCurrent(); press(via, engine); while (!gAt && CFAbsoluteTimeGetCurrent() - t < limit) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.02, false); return gAt ? gAt - t : 99; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(int c, char **v) { @autoreleasepool {
    kMSBTweakDir = @(v[1]);
    files(@[@"Aerial.dylib", @"Zetsu.disabled"]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ ren(@"Aerial.dylib", @"Aerial.disabled"); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 600 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ ren(@"Zetsu.disabled", @"Zetsu.dylib"); });
    double s = pressed(YES, @"zetsu", 5); ok("Aerial to Zetsu, pressed at once: the respring comes after both files are renamed, and soon", s >= 0.55 && s < 1.2);
    files(@[@"Aerial.disabled", @"Zetsu.dylib"]); ok("everything stands already: at once", pressed(YES, @"zetsu", 5) < 0.3);
    files(@[@"Aerial.dylib"]); s = pressed(NO, @"zetsu", 5); ok("Choicy: no files to wait for, at once", s < 0.3);
    files(@[@"MilkyWay4.disabled", @"MilkyWay3SubModule.dylib"]); s = pressed(YES, @"stagemanager", 5); ok("a helper that does nothing: 3 s, then the respring all the same", s > 2.5 && s < 4.5);
    // Enable Windowing's and Status Bar Style's button: the helper says when it is done (694), and with iCleaner Pro the files stand (698)
    __block int asks = 0; int tk; notify_register_dispatch(MSBD_ENGINES_APPLY, &tk, dispatch_get_main_queue(), ^(int t) { asks++; }); __block uint64_t old = 0;
    #define PRESS(least, engine, limit) ({ gAt = 0; double t = CFAbsoluteTimeGetCurrent(); MSBRespringAfterEngines(least, engine); while (!gAt && CFAbsoluteTimeGetCurrent() - t < limit) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.02, false); gAt ? gAt - t : 99; })
    #define RUN(after, takes) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((after) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ uint64_t began = MSBDEnginesNow(); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((takes) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBDEnginesSayDone(began); }); })
    s = PRESS(0.2, nil, 5); ok("nothing asked of the helper: at once", s < 0.5);
    MSBAskEngines(); RUN(0.1, 0.2); s = PRESS(0.2, nil, 6); ok("pressed right after the switch: it is asked at that moment, and waited for", asks == 1 && s >= 0.25 && s < 0.8);
    MSBAskEngines(); old = MSBDEnginesNow(); RUN(1.5, 0.2); MSBDEnginesSayDone(old - 1000); s = PRESS(0.2, nil, 6); ok("a second switch within the helper's 2 s: the word of the first run does not count, the second's does (694)", s >= 1.6 && s < 2.4);
    MSBAskEngines(); s = PRESS(0.2, nil, 8); ok("a helper that never answers: 4 s, then the respring all the same", s > 3.8 && s < 5.5);
    files(@[@"Aerial.dylib", @"Zetsu.disabled"]); MSBAskEngines(); RUN(0.05, 0.05); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ ren(@"Aerial.dylib", @"Aerial.disabled"); });
    s = PRESS(0.2, @"", 6); ok("Enable Windowing off with iCleaner Pro: after the engine's file is off (698)", s >= 1.15 && s < 1.8);
    asks = 0; MSBAskEngines(); [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillResignActiveNotification object:nil]; CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.1, false); ok("Settings left right after the switch: asked at once (694)", asks == 1);
    CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.6, false); ok("... and not a second time", asks == 1); asks = 0; MSBAskEngines(); MSBAskEngines(); CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.7, false); ok("two quick picks: one question", asks == 1);
    return bad; } }
EOM
go() {   # $1: folder, $2: the page's source
  { for f in 'static BOOL MSBLibraryPresent(' 'static NSArray<NSString *> *MSBOtherChoiceLibraries(' 'static BOOL MSBChoiceFilesStand(' 'static BOOL gMSBEnginesToAsk;' 'static void MSBEnginesPost(' 'static void MSBAskEngines(' 'static void MSBRespringAfterEngines('; do awk -v s="$f" 'index($0, s) == 1 { on = 1 } on { print } on && (/^}/ || /^static BOOL gMSBEnginesToAsk;/) { exit }' "$2"; done
    echo 'static void press(BOOL viaHelper, NSString *engine) {'
    # (the last Respring Now before "Turn On Stage Manager" is the engine pick's; its block, on one line or several)
    awk '/^\/\/ Turn On Stage Manager/ { exit } { print }' "$2" | awk '/Respring Now/ { n = 0; b = ""; on = 1 } on { b = b $0 "\n"; if (/\}\]\];/) { on = 0; last = b } } END { printf "%s", last }' \
      | perl -0pe 's/^.*?handler:\^\(UIAlertAction \*a\) \{//s; s/\}\]\];\s*$//s'
    echo '}'; } > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -DNAME="\"com.besiktasliseba.test.enginewait.$$\"" -framework Foundation -I"$1" -I"$R/common" -o "$1/t" "$W/t.m" || return 9; "$1/t" "$1/libs"; }
P="$R/statusbar/macstatusbarprefs/MSBRootListController.m"; mkdir "$W/real"; go "$W/real" "$P" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$P" > "$d/P"; cmp -s "$P" "$d/P" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/P" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "Enable Windowing's button does not look at the files (up to 1.9.5.2)" 's/\(!engine \|\| MSBChoiceFilesStand\(\@"windowEngine", engine\)\)/1/'
mtf "any earlier end of the helper counts" 's/uint64_t asked = gMSBEnginesAsked;/uint64_t asked = gMSBEnginesAsked ? 1 : 0;/'
mtf "Settings left: the question goes unasked for 0.4 s (up to 1.9.5.2)" 's/usingBlock:\^\(NSNotification \*x\) \{ MSBEnginesPost\(\); \}\]/usingBlock:^(NSNotification *x) { }]/'
mtf "no wait" 's/i = 0; i < 30 && !MSBChoiceFilesStand\(\@"windowEngine", engine\)/i = 0; i < 0/'
mtf "only the other engines are looked at" 's/if \(!MSBLibraryPresent\(l, \@"dylib"\) && MSBLibraryPresent\(l, \@"disabled"\)\) return NO;/(void)l;/'
mtf "only the chosen one is looked at" 's/(MSBOtherChoiceLibraries\(choice, value\)\) if \()MSBLibraryPresent\(l, \@"dylib"\)\) return NO;/${1}0) return NO;/'
mtf "it waits with Choicy too" 's/if \(!viaHelper\) \{ MSBRespring\(\); return; \}\n(\t\tMSBEnginesPost\(\);\n\t\t\/\/ \(iCleaner Pro: as the Control)/$1/'
grep -q 'offerRespring = viaHelper = YES;' <(awk '/title = TX\(@"Respring to Switch Engines"\);/ { on = 1 } on { print } /Switch engines in iCleaner Pro/ { exit }' "$P") && echo "PASS  the pick through the helper says so" || { echo "FAIL  the pick through the helper does not say so"; bad=1; }
fi
M="$R/macsettings/sshtoggled/main.m"   # (a package transaction runs: the helper puts the engines off for 2 s, and "done" was said all the same: Respring Now went at once, into the engine of before, 682)
if grep -qF 'uint64_t began = MSBDEnginesNow(); ApplyEngines(@"request"); if (!(gPendingWork & kWorkEngines)) MSBDEnginesSayDone(began); } });' "$M"; then echo "PASS  put off for a package transaction: not said to be done"; else echo "FAIL  put off for a package transaction, and said to be done"; bad=1; fi
if awk '/^static void ApplyEngines\(NSString \*reason\) \{/ {f=1} f && /if \(asked\) gPendingWork \|= kWorkEngines;/ {a=NR} f && /retryPending = NO; uint64_t began = MSBDEnginesNow\(\); ApplyEngines\(reason\); if \(asked && !\(gPendingWork & kWorkEngines\)\) MSBDEnginesSayDone\(began\); \}\);/ {b=NR} f && /^    if \(asked\) gPendingWork &= ~kWorkEngines;/ {c=NR} f && /^}/ {exit !(a && b > a && c > b)}' "$M"; then echo "PASS  ... it is said once the later run has done it"; else echo "FAIL  ... nor once the later run has done it"; bad=1; fi
[ $bad = 0 ] && echo "PASS  test-enginewait" || echo "FAIL  test-enginewait"; exit $bad
