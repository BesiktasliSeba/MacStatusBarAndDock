// test-scenedeskkeys.m -- which way up of a key is our desktop's on an external display (statusbar/SceneDesktop.h, SDKeys and SDKeyEvent as shipped;
// tools/test-scenedesktop.sh cuts them out into scenedeskkeys.inc). Everything they ask is a stand-in here.
#import <Foundation/Foundation.h>
#include "../common/SceneDesktopRule.h"
static int gRun, gBad;
#define CHECK(ok, what) do { gRun++; if (!(ok)) { gBad++; printf("FAIL  keys: %s\n", what); } } while (0)
#define DMLog(...) ((void)(__VA_ARGS__))
static id gSDLock; static BOOL gSDLockByDisplay; static MSBDSceneDeskKeysGiven gSDKeysOurs;
static id gSDScreen = @"display"; static const int kSceneDesk = 1; static const int *gMSBDDeskOn = &kSceneDesk;
static id gOverlay; static BOOL gSDCovered; static CFTimeInterval gSDAskedAt;
static int gAsked; static BOOL gTakes = YES;
static BOOL SDLocked(void) { return NO; }
static BOOL MSBDCoreDesktopHasKeysNow(void) { return NO; }
static void MSBDCoreDesktopYieldKeys(void) {}
static id SDKeyLock(NSString *why, NSString **how) { (void)how; return why; }
static BOOL MSBDFocusLocksByDisplay(void) { return YES; }
static void MSBDFocusUnlock(id l) { (void)l; }
static BOOL SDAppListUp(void) { return NO; }
static BOOL SDOthersTyping(void) { return NO; }
static long SDEventLong(id e, NSString *n) { (void)n; return labs([e longValue]); }
static BOOL SDEventUp(id e) { return [e longValue] < 0; }
static BOOL MSBDDisplayKeyEvent(id e, BOOL windows, CFTimeInterval *at) { (void)e; (void)windows; (void)at; gAsked++; return gTakes; }
#include "scenedeskkeys.inc"
static BOOL Key(long code) { gAsked = 0; return SDKeyEvent(@(code)); }   // (below 0: its way up)
int main(void) { @autoreleasepool {
    enum { RETURN = 40, COMMAND = 227 };
    SDKeys(YES);
    CHECK(Key(RETURN) && Key(-RETURN), "a key taken on its way down has its way up here too");
    CHECK(!Key(-RETURN) && !gAsked, "a way up alone is not ours");
    gTakes = NO; CHECK(!Key(COMMAND), "a key our desktop does not take goes on"); gTakes = YES;
    CHECK(!Key(-COMMAND) && !gAsked, "... and so does its way up");
    // held while the keyboard goes back to the app, let go there; the app has the next one, and lets it go when the keyboard is ours again
    CHECK(Key(COMMAND), "a key is held on our desktop");
    SDKeys(NO); SDKeys(YES);
    CHECK(!Key(-COMMAND) && !gAsked, "the keyboard went away and came back: a way up from then on is not ours");
    CHECK(Key(COMMAND) && Key(-COMMAND), "the next press of that key is ours as ever");
    CHECK(Key(RETURN), "another key is held"); SDKeys(YES);
    CHECK(Key(-RETURN), "the keyboard asked for once more, never given back: the held key keeps its way up");
    printf("test-scenedeskkeys: %d checks, %d failed\n", gRun, gBad);
    return gBad ? 1 : 0;
} }
