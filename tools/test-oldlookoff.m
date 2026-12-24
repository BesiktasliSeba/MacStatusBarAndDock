// test-oldlookoff.m -- a switch-off the crash guard of 1.9.4 stored at its 8 s look, while SpringBoard went on, does not turn the next version off: the
// root helper's real step (macsettings/sshtoggled/main.m ClearOldLooksSwitchOff, cut out by test-oldlookoff.sh as code.inc) on stand-ins for mobile's
// settings and SpringBoard's word.
#import <Foundation/Foundation.h>
#include "common/VersionGate.h"
#define ELog(...) ((void)[NSString stringWithFormat:__VA_ARGS__])
static NSMutableDictionary *gStore;
static int gWrites, gTested; static uint64_t gWord;
static CFPropertyListRef simCopy(CFStringRef k) { id v = gStore[(__bridge NSString *)k]; return v ? CFBridgingRetain(v) : NULL; }
static void simSet(CFStringRef k, CFTypeRef v) { gWrites++; if (v) gStore[(__bridge NSString *)k] = (__bridge id)v; else [gStore removeObjectForKey:(__bridge NSString *)k]; }
#define CFPreferencesCopyValue(k, d, u, h) simCopy(k)
#define CFPreferencesSetValue(k, v, d, u, h) simSet(k, v)
#define CFPreferencesSynchronize(d, u, h) ((void)(d))
#define MSBDVersionTested() gTested
#define MSBDGateReadState(n) gWord
#include "code.inc"
static int fails;
static void check(const char *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static void install(int tested, uint64_t word, id safe, id action) {
    gStore = [NSMutableDictionary dictionaryWithObject:@"kept" forKey:@"dockColor"]; gStore[@MSBD_SAFE_KEY] = safe; gStore[@"crashGuardAction"] = action;
    gTested = tested; gWord = word; gWrites = 0;
    AFTER_INSTALL;
}
#define OFF(safe) (gStore[@MSBD_SAFE_KEY] != nil)
int main(void) { @autoreleasepool {
    install(1, 2, @YES, @2);
    check("SpringBoard runs the tweak, a switch-off is stored for its next start: gone at the install", !gStore[@MSBD_SAFE_KEY]);
    check("  ... its note too (else a part stays off and nothing says so)", !gStore[@"crashGuardAction"]);
    check("  ... nothing else is touched", [gStore[@"dockColor"] isEqual:@"kept"] && gStore.count == 1);
    install(1, 1, @YES, @2);
    check("the guard switched the tweak off at a start (its word: off): it stays off, with its note", gStore[@MSBD_SAFE_KEY] && gStore[@"crashGuardAction"] && !gWrites);
    install(1, 0, @YES, @3);
    check("no word (Safe Mode, or SpringBoard not up): the same", gStore[@MSBD_SAFE_KEY] && gStore[@"crashGuardAction"] && !gWrites);
    install(0, 2, @YES, @2);
    check("an untested iPadOS: its own switch decides there, nothing is changed", gStore[@MSBD_SAFE_KEY] && !gWrites);
    install(1, 2, nil, @4);
    check("a part switched off, the tweak on: the part's note stays", [gStore[@"crashGuardAction"] isEqual:@4] && !gWrites);
    install(1, 2, @"yes", @2);
    check("a stored value that is no switch: left alone", !gWrites);
    printf("RESULT: %s\n", fails ? "FAIL" : "PASS");
    return fails != 0;
} }
