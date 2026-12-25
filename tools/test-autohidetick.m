// test-autohidetick.m -- Automatically Hide and Show the Dock and Stage Manager's own Dock tick, with TrollPad put on or taken off in between: the real
// sync step (statusbar/MSBDWindowCore.x DMDockAutoHideSyncSM, cut out by test-autohidetick.sh as code.inc) against stand-ins for the settings, for
// SpringBoard's getter and setter of the tick and for TrollPad, which answers "shown" from a copy of its own and takes no write.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#include "common/DockAutoHide.h"
#define MSBD_INTERNAL static
static NSMutableDictionary *gStore;   // (the Dock's settings, as stored)
static BOOL gApple, gTrollPad;        // (Apple's own stored tick; TrollPad there)
static int gTickWrites, gPosts;
static CFPropertyListRef simCopy(CFStringRef k) { id v = gStore[(__bridge NSString *)k]; return v ? CFBridgingRetain(v) : NULL; }
static void simSet(CFStringRef k, CFTypeRef v) { gStore[(__bridge NSString *)k] = (__bridge id)v; }
#define CFPreferencesCopyValue(k, d, u, h) simCopy(k)
#define CFPreferencesSetValue(k, v, d, u, h) simSet(k, v)
#define CFPreferencesSynchronize(d, u, h) ((void)(d))
#define CFPreferencesAppSynchronize(d) ((void)(d))
#define notify_post(n) ((void)gPosts++)
#define DMLog(...) ((void)(__VA_ARGS__))
#define DM_FEATURE_MARK(n) ((void)0)
@interface SimDefaults : NSObject
@end
@implementation SimDefaults
- (BOOL)chamoisHideDock { return gTrollPad ? NO : gApple; }
- (void)setChamoisHideDock:(BOOL)on { gTickWrites++; if (!gTrollPad) gApple = on; }
@end
static id DMSwitcherDefaults(void) { static SimDefaults *d; if (!d) d = [SimDefaults new]; return d; }
static BOOL DMSMEngine(void) { return YES; }
static int DMDockAutoHideHooks(void) { return 1; }
static BOOL MSBDStageManagerTrollPad(void) { return gTrollPad; }
#include "code.inc"

static int fails;
static void check(const char *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static void start(void) { gDMAutoHideAppleRefused = -1; gDMAutoHideSyncing = NO; NEW_START; DMDockAutoHideSyncSM(@"a start"); }   // (a new SpringBoard)
static void ours(BOOL on) { gStore[@kMSBDAutoHideKey] = @(on); DMDockAutoHideSyncSM(@"the switch"); }
static void tick(BOOL on) { gApple = on; DMDockAutoHideSyncSM(@"the tick"); }   // (Control Center's Stage Manager module; the observer tells)
static BOOL isOn(void) { return [gStore[@kMSBDAutoHideKey] boolValue]; }
static void fresh(BOOL apple, BOOL tp) { gStore = [NSMutableDictionary dictionary]; gApple = apple; gTrollPad = tp; gTickWrites = gPosts = 0; }

int main(void) {
    @autoreleasepool {
        fresh(NO, NO); start(); ours(YES);
        check("without TrollPad: the switch on, Stage Manager's tick follows", isOn() && gApple);
        start(); start();
        check("  ... two more starts: nothing moves, nothing written again", isOn() && gApple && gTickWrites == 1);
        gTrollPad = YES; start();
        check("TrollPad put on later (it answers \"shown\"): the switch stays on", isOn() && gPosts == 0);
        gTickWrites = 0; for (int i = 0; i < 5; i++) DMDockAutoHideSyncSM(@"asked again"); BOOL quiet = gTickWrites == 0; for (int i = 0; i < 3; i++) start();
        check("  ... asked again five times: the tick not written once more; three more starts: still on, one try each", isOn() && quiet && gTickWrites == 3);
        gTrollPad = NO; start();
        check("TrollPad taken off again, the switch untouched: both on", isOn() && gApple);

        fresh(NO, NO); start(); ours(YES); gTrollPad = YES; start(); ours(NO); start();
        check("switched off while TrollPad is there: off", !isOn());
        gTrollPad = NO; start();
        check("  ... then TrollPad taken off: Apple's older \"hide\" does not switch it on again, the tick follows", !isOn() && !gApple);

        fresh(NO, YES); start(); ours(YES); start(); start();
        check("TrollPad there from the beginning: the switch turned on stays on", isOn());
        gTrollPad = NO; start();
        check("  ... TrollPad taken off: on still, the tick follows", isOn() && gApple);

        // what the sync is for, as before
        fresh(NO, NO); start(); ours(YES); tick(NO);
        check("the tick taken away in Control Center: our switch follows", !isOn() && gPosts == 1);
        tick(YES);
        check("  ... set there: our switch follows", isOn() && gPosts == 2);
        gApple = NO; start();   // (moved while another engine ran)
        check("  ... taken away while another engine ran: followed at the next start with Stage Manager", !isOn());
        fresh(YES, NO); start();
        check("our switch never set, Apple's tick hides: shown once, our switch still never set", !gStore[@kMSBDAutoHideKey] && !gApple && gTickWrites == 1);
        gTrollPad = YES; start(); gTrollPad = NO; start();
        check("  ... TrollPad put on and taken off: still never set", !gStore[@kMSBDAutoHideKey] && !gApple);
        fresh(NO, YES); gStore[@kMSBDAutoHideKey] = @YES; gStore[@kMSBDAutoHideSyncedKey] = @YES; start();
        check("an update that finds TrollPad put on just before: the switch stays on", isOn());
    }
    printf("RESULT: %s\n", fails ? "FAIL" : "PASS");
    return fails != 0;
}
