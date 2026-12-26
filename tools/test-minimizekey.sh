#!/bin/bash
# test-minimizekey.sh: Command-M with our Stage Manager is our Minimize (664 on the M2 and the 17.5: iPadOS's own took the window out by itself, it faded where it
# stood, no Genie or Scale Effect, and was not marked as minimized). The real DMMinimizeKey and its installer (statusbar/MSBDInputRouter.x) on stand-ins, then
# made-to-fail copies. The handler's name and form were read in SpringBoard of iPadOS 16.7.7, 17.5.1 and 18.5. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
F=${TREE:-..}/statusbar/MSBDInputRouter.x; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#define MSBD_INTERNAL static
#define DM_FEATURE_MARK(s) (void)0
static void DMLog(NSString *s) {} static void MSBDIdleWakeAll(void) {}
static id gOverlay; static BOOL gMSWOpen, gMSWSwitching, gCC, gGA, gLock; static BOOL DMControlCenterActive(void) { return gCC; } static BOOL MSBDGuidedAccessActive(void) { return gGA; } static BOOL MSBDKeysLocked(void) { return gLock; }
static BOOL gEngine, gOwn, gTakes; static NSString *gBusy, *gFront, *gAsked;
static BOOL DMSMEngine(void) { return gEngine; } static id DMOurWindowInUse(void) { return gOwn ? @"Finder" : nil; } static NSString *DMWindowAPIBusyWhy(void) { return gBusy; }
static NSString *DMSMFrontWindowKey(void) { return gFront; } static NSString *DMSMKeyText(NSString *k) { return k; }
static BOOL MSBDStage_DMSMWindowAction(NSString *k, NSString *n) { gAsked = [NSString stringWithFormat:@"%@ %@", n, k]; return gTakes; }
static BOOL DMMSWHasMethod(Class c, NSString *s, NSString *t) { Method m = class_getInstanceMethod(c, NSSelectorFromString(s)); return m && strcmp(method_getTypeEncoding(m), "v24@0:8@16") == 0; }
static int gHooks; static void MSHookMessageEx(Class c, SEL s, IMP n, IMP *o) { gHooks++; *o = method_setImplementation(class_getInstanceMethod(c, s), n); }
static int gApples; @interface SpringBoard : NSObject @end @implementation SpringBoard
#ifndef GONE
- (void)_handleRemoveWindowFromSetShortcut:(id)c { gApples++; }
#endif
@end
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static NSString *press(void) { gApples = 0; gAsked = nil; ((void (*)(id, SEL, id))[SpringBoard instanceMethodForSelector:@selector(_handleRemoveWindowFromSetShortcut:)])([SpringBoard new], @selector(_handleRemoveWindowFromSetShortcut:), nil);
    return [NSString stringWithFormat:@"%@|%d", gAsked ?: @"-", gApples]; }
int main(void) { @autoreleasepool {
    DMMinimizeKeyInstall(); DMMinimizeKeyInstall();
#ifdef GONE
    ok("a system without that handler: nothing is hooked", gHooks == 0); return bad;
#endif
    ok("hooked once, however often the settings are read", gHooks == 1); if (gHooks != 1) return 1;
    gEngine = gTakes = YES; gFront = @"w1"; ok("our Stage Manager, a window in front: our Minimize, iPadOS's stands back", [press() isEqual:@"removeFromSet w1|0"]);
    gTakes = NO; ok("... it could not be minimized by us: iPadOS's own", [press() isEqual:@"removeFromSet w1|1"]); gTakes = YES;
    gEngine = NO; ok("another engine or none: iPadOS's own, as before", [press() isEqual:@"-|1"]); gEngine = YES;
    gBusy = @"the App Switcher"; ok("the App Switcher, a stage on its way: iPadOS's own", [press() isEqual:@"-|1"]); gBusy = nil;
    gOwn = YES; ok("a window of our own in use: the app behind it stays, by us and by iPadOS (683)", [press() isEqual:@"-|0"]); gOwn = NO;
    BOOL *all[] = { &gMSWOpen, &gMSWSwitching, &gCC, &gGA, &gLock }; BOOL still = YES; for (int i = 0; i < 5; i++) { *all[i] = YES; still &= [press() isEqual:@"-|0"]; *all[i] = NO; }
    gOverlay = @"menu"; still &= [press() isEqual:@"-|0"]; gOverlay = nil; ok("... under a menu, the Mac Switcher, our Control Center, in Guided Access, behind the Lock Screen: the same", still);
    gEngine = NO; gOwn = YES; gOverlay = @"menu"; ok("... with another engine or none iPadOS's key is left alone", [press() isEqual:@"-|1"]); gEngine = YES; gOwn = NO; gOverlay = nil;
    gFront = nil; ok("no window in front: iPadOS's own", [press() isEqual:@"-|1"]);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() { { echo 'static void (*o_MinimizeKey)(id, SEL, id);'; fn "$2" 'static void DMMinimizeKey(id self, SEL _cmd, id command) {'; fn "$2" 'static void DMMinimizeKeyInstall(void) {'; } > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-objc-method-access -framework Foundation -I"$1" $3 -o "$1/t$3" "$W/t.m" || return 9; "$1/t$3"; }
site() { if fn "$1" 'static void DMWindowKeysApply(void) {' | sed -n 2p | grep -qF 'DMMinimizeKeyInstall();'; then echo "PASS  put in when the settings are read, with Window Tiling Keys off too"; else echo "FAIL  not put in with Window Tiling Keys off"; return 1; fi; }
mkdir "$W/real"; go "$W/real" "$F" || bad=1; go "$W/real" "$F" -DGONE || bad=1; site "$F" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$F" > "$d/F"; cmp -s "$F" "$d/F" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/F" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-100))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "iPadOS's own as well as ours" 's/(\[winkeys\] Command-M: [^\n]*\n)        return;\n/$1/'
mtf "with any engine" 's/DMSMEngine\(\) && !DMWindowAPIBusyWhy\(\) \?/!DMWindowAPIBusyWhy() ?/'
mtf "the key is taken from iPadOS with any engine" 's/if \(DMSMEngine\(\) && \(DMOurWindowInUse\(\)/if ((DMOurWindowInUse()/'
mtf "the app behind our own window (683)" 's/\(DMOurWindowInUse\(\) \|\| gOverlay/(gOverlay/'
mtf "the app behind a menu (683)" 's/ \|\| gOverlay \|\|/ ||/'
mtf "over the App Switcher" 's/ && !DMWindowAPIBusyWhy\(\) \? DMSMFrontWindowKey/ ? DMSMFrontWindowKey/'
mtf "a refusal swallows the key" 's/if \(front\.length && MSBDStage_DMSMWindowAction\(front, @"removeFromSet"\)\) \{/if (front.length) { (void)MSBDStage_DMSMWindowAction(front, @"removeFromSet");/'
mtf "hooked with each reading of the settings" 's/(static void DMMinimizeKeyInstall\(void\) \{\n    static BOOL done = NO;\n)    if \(done\) return;\n/$1/'
fi
[ $bad = 0 ] && echo "PASS  test-minimizekey" || echo "FAIL  test-minimizekey"; exit $bad
