// Mac test of the guard of our additions to Apple's Spotlight (test-spotguard.sh): common/SpotlightGuard.h's rule, then the real code of
// statusbar/MSBDSystemUtilities.m (spg-real.inc, cut out by the script: DMSpotPublishState, DMSpotGuardSetNote, DMSpotReadPrefs, DMSpotEnded) on real
// stored settings in a domain of this run's own. SPG_OLD: the code up to 1.9.4 (DMSpotSceneDied, which hears of an end without its reason).
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include <dlfcn.h>
#include <notify.h>
#include <objc/message.h>
#include <unistd.h>
#ifndef SPG_OLD
#include "../common/SpotlightGuard.h"
#endif
static int fails = 0, checks = 0;
#define CHECK(cond, what) do { checks++; if (cond) { if (!getenv("SPG_QUIET")) printf("PASS  %s\n", what); } else { fails++; printf("FAIL  %s\n", what); } } while (0)

// ---- SpringBoard's side around the real code
static CFStringRef gDomain;
#undef MSB_DOMAIN
#define MSB_DOMAIN gDomain
static double gNow = 1000.0;
#define CACurrentMediaTime() gNow
static NSMutableArray<NSString *> *gLog, *gPosted;
#define DMLog(...) [gLog addObject:(__VA_ARGS__)]
static uint64_t gState = 99;   // (what the Spotlight app reads: 1 Actions, 2 Windows, 4 Tweak Settings)
static void SPGPost(const char *name) { [gPosted addObject:@(name)]; }
#define notify_post(n) SPGPost(n)
#define notify_register_check(n, t) (*(t) = 1, NOTIFY_STATUS_OK)
#define notify_set_state(t, s) (gState = (s))
#define DM_SPOT_STATE "state"
static BOOL gUp = YES;
static BOOL DMSpotlightShown(void) { return gUp; }
static BOOL DMStockBarSwitch(void) { return NO; }
static NSString *DMSpotDir(void) { return [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"spotguard-%d", getpid()]]; }
static NSString *DMSpotPath(void) { return [DMSpotDir() stringByAppendingPathComponent:@"Spotlight.plist"]; }
#include "spg-real.inc"

static NSArray<NSString *> *Three(void) { return @[@"spotlightActions", @"spotlightWindows", @"spotlightTweakSettings"]; }
static void Store(NSString *key, id value) {
    CFPreferencesSetValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, gDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(gDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static id Stored(NSString *key) { return CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)key, gDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)); }
static NSString *Now3(void) {   // the three as stored, e.g. "111"
    NSMutableString *s = [NSMutableString string];
    for (NSString *k in Three()) [s appendString:[Stored(k) boolValue] ? @"1" : @"0"];
    return s;
}
static void Settings(NSString *key, BOOL on) { Store(key, @(on)); DMSpotReadPrefs(); }   // (a switch in Settings: stored, SpringBoard told)
static void Drain(void) {   // (SpringBoard hears its own settings note after the guard's turn)
    BOOL again = [gPosted containsObject:@"com.besiktasliseba.macstatusbar/prefsChanged"];
    if (again) DMSpotReadPrefs();
}
#ifdef SPG_OLD
static void Nothing(id self, SEL _cmd) {}
static void End(unsigned domain, unsigned long long code) { [gPosted removeAllObjects]; if (gUp) DMSpotSceneDied(nil, NULL); Drain(); }   // (the call comes for any end on the screen)
static BOOL Says(void) { return NO; }
#else
// (an exit shaped as FrontBoard's: stateBeforeExiting -> isForeground; gSays NO: an exit that does not say it, then Spotlight's own window decides)
@interface SPGState : NSObject
@property (nonatomic) BOOL isForeground;
@end
@implementation SPGState
@end
@interface SPGExit : NSObject
@property (nonatomic, strong) id stateBeforeExiting;
@end
@implementation SPGExit
@end
static BOOL gFront = YES, gSays = YES;
static void End(unsigned domain, unsigned long long code) {
    SPGExit *x = [SPGExit new];
    if (gSays) { SPGState *s = [SPGState new]; s.isForeground = gFront; x.stateBeforeExiting = s; }
    [gPosted removeAllObjects]; DMSpotEnded(x, domain, code); Drain();
}
static BOOL Says(void) { return MSBDSpotGuardSays(gDomain); }
static unsigned long long gPassed = 0;   // (what SpotlightUI's own method got)
static void Intent0(id self, SEL _cmd, unsigned long long i) { gPassed = i; }
static void Word(unsigned long long intent) { DMSpotIntent(nil, NULL, intent); }   // (SpringBoard's word to the Spotlight app)
static void Open(void) { Word(1); gNow += 0.1; gSpotAskedAt = gNow; gNow += 0.4; Word(2); gNow += 3; }   // (the app asks for the list as it comes up)
#endif
static void Start(BOOL a, BOOL w, BOOL t) {   // (ten quiet minutes, the switches set in Settings)
    gNow += 5000.0; gUp = YES;
    Settings(Three()[0], a); Settings(Three()[1], w); Settings(Three()[2], t);
}
enum { MEM = 1, SIG = 2, FB = 10, RB = 15 };

int main(void) {
    @autoreleasepool {
        gLog = [NSMutableArray array]; gPosted = [NSMutableArray array];
        gDomain = CFBridgingRetain([NSString stringWithFormat:@"com.besiktasliseba.test.spotguard.%d", getpid()]);
#ifdef SPG_OLD
        o_SpotSceneDied = Nothing;
#else
        o_SpotIntent = Intent0;
        printf("-- A: which ends count (MSBDSpotEndIsFault)\n");
        int sig[] = { SIGILL, SIGTRAP, SIGABRT, SIGFPE, SIGBUS, SIGSEGV, SIGSYS };
        BOOL ok = YES;
        for (unsigned i = 0; i < sizeof sig / sizeof sig[0]; i++) ok = ok && MSBDSpotEndIsFault(SIG, sig[i]);
        CHECK(ok, "a fault signal counts (SIGILL, SIGTRAP, SIGABRT, SIGFPE, SIGBUS, SIGSEGV, SIGSYS)");
        CHECK(MSBDSpotEndIsFault(FB, 0x8badf00d) && MSBDSpotEndIsFault(FB, 0xffffffff8badf00dULL), "the watchdog's end of an app that no longer answers counts, however its code is widened");
        ok = YES; unsigned own[] = { 3, 6, 8, 18, 23, 28 };
        for (unsigned i = 0; i < 6; i++) ok = ok && MSBDSpotEndIsFault(own[i], 0) && MSBDSpotEndIsFault(own[i], 2);
        CHECK(ok, "a fault the system reports under its own name counts (code signing, dyld, the Objective-C runtime, libSystem, a guarded resource, a failed pointer check)");
        ok = YES;
        for (unsigned long long c = 0; c <= 64; c++) ok = ok && !MSBDSpotEndIsFault(MEM, c) && !MSBDSpotEndIsFault(FB, c) && !MSBDSpotEndIsFault(RB, c) && !MSBDSpotEndIsFault(0, c);
        ok = ok && !MSBDSpotEndIsFault(MEM, 0x8badf00d) && !MSBDSpotEndIsFault(FB, 0xdeadfa11) && !MSBDSpotEndIsFault(RB, 0xdead10cc) && !MSBDSpotEndIsFault(RB, 0x8badf00d);
        CHECK(ok, "memory (every code), a quit, a time-out in the background, the app's own exit and a status that could not be read (0, 0) do not");
        CHECK(!MSBDSpotEndIsFault(SIG, SIGKILL) && !MSBDSpotEndIsFault(SIG, SIGTERM) && !MSBDSpotEndIsFault(SIG, SIGHUP) && !MSBDSpotEndIsFault(SIG, SIGQUIT), "a kill or another signal does not");
        // (this Mac's RunningBoard names the namespaces: the numbers above are the ones meant)
        dlopen("/System/Library/PrivateFrameworks/RunningBoardServices.framework/RunningBoardServices", RTLD_NOW);
        Class st = objc_getClass("RBSProcessExitStatus"); SEL mk = sel_registerName("statusWithDomain:code:");
        if ([st respondsToSelector:mk]) {
            unsigned ds[] = { 1, 2, 3, 6, 8, 10, 15, 18, 23, 28 };
            printf("   (RunningBoard's names:");
            for (unsigned i = 0; i < 10; i++) printf(" %s", [[((id (*)(id, SEL, unsigned, unsigned long long))objc_msgSend)(st, mk, ds[i], 2) description] UTF8String]);
            printf(")\n");
        }
        // (whether it was in front: this Mac's own FrontBoard classes, where it has them)
        dlopen("/System/Library/PrivateFrameworks/FrontBoard.framework/FrontBoard", RTLD_NOW);
        Class fx = objc_getClass("FBProcessExitContext"), fs = objc_getClass("FBProcessState"); SEL set = sel_registerName("setStateBeforeExiting:"), vis = sel_registerName("setVisibility:");
        CHECK(MSBDSpotEndWasInFront(nil) == -1 && MSBDSpotEndWasInFront([NSObject new]) == -1, "an exit that does not say whether the app was in front: not known");
        if ([objc_getClass("RBSProcessExitContext") respondsToSelector:sel_registerName("exitContextForNamespace:code:wait4Status:")] && [fx instancesRespondToSelector:set] && [fs instancesRespondToSelector:vis] && [fs instancesRespondToSelector:sel_registerName("initWithPid:")]) {
            int got[4];
            for (int v = 0; v < 4; v++) {
                id s = ((id (*)(id, SEL, int))objc_msgSend)([fs alloc], sel_registerName("initWithPid:"), 4242);
                ((void (*)(id, SEL, long long))objc_msgSend)(s, vis, v);
                id under = ((id (*)(id, SEL, unsigned, unsigned long long, int))objc_msgSend)(objc_getClass("RBSProcessExitContext"), sel_registerName("exitContextForNamespace:code:wait4Status:"), SIG, SIGSEGV, SIGSEGV);
                id x = ((id (*)(id, SEL, id))objc_msgSend)([fx alloc], sel_registerName("initWithUnderlyingContext:"), under);
                ((void (*)(id, SEL, id))objc_msgSend)(x, set, s);
                got[v] = MSBDSpotEndWasInFront(x);
            }
            printf("   (FrontBoard's exit on this Mac, visibility 0 to 3: %d %d %d %d)\n", got[0], got[1], got[2], got[3]);
            CHECK(got[0] == 0 && got[1] == 0 && got[2] == 1, "FrontBoard's own exit: in front only with the visibility of an app in front");
        } else printf("   SKIP  FrontBoard's exit classes are not on this Mac\n");
        printf("-- B: when the guard acts (MSBDSpotGuardFault)\n");
        double f = 0;
        CHECK(!MSBDSpotGuardFault(&f, 50) && f == 50 && MSBDSpotGuardFault(&f, 650) && f == 0, "the second failure ten minutes after the first, to the second: it acts, and counts anew");
        CHECK(!MSBDSpotGuardFault(&f, 50) && !MSBDSpotGuardFault(&f, 651) && f == 651 && MSBDSpotGuardFault(&f, 700), "a second later it is a first one again, and the next one after that acts");
#endif
#ifndef SPG_OLD
        printf("-- B2: while Spotlight is closing (MSBDSpotClosing)\n");
        CHECK(MSBDSpotClosing(3, 20, 10, 20, 30) && MSBDSpotClosing(4, 20, 10, 20, 30) && MSBDSpotClosing(3, 10, 10, 10, 30) && MSBDSpotClosing(4, 20, 0, 20, 30), "about to close and closed, told since the app came up: closing");
        CHECK(!MSBDSpotClosing(1, 20, 10, 0, 30) && !MSBDSpotClosing(2, 20, 10, 0, 30) && !MSBDSpotClosing(0, 20, 10, 0, 30) && !MSBDSpotClosing(5, 20, 10, 0, 30), "about to open, open, and a word not known: not closing");
        CHECK(!MSBDSpotClosing(3, 9, 10, 9, 30) && !MSBDSpotClosing(4, 9, 10, 9, 30) && !MSBDSpotClosing(4, 0, 0, 0, 30) && !MSBDSpotClosing(3, 0, 0, 0, 30) && !MSBDSpotClosing(0, 0, 0, 0, 1), "told before the app came up, or never: not closing");
        CHECK(MSBDSpotClosing(2, 20.01, 10, 20, 20.02) && MSBDSpotClosing(1, 20, 20.5, 20, 21.9) && !MSBDSpotClosing(2, 20.01, 10, 20, 22), "open again right after about to close: still closing, for two seconds");
#endif
        printf("-- C: the real code on stored settings\n");
        Store(@"spotlightFiles", @YES);
        Start(YES, YES, YES);
        CHECK(gState == 7 && [Now3() isEqualToString:@"111"], "the three on: the Spotlight app is told so (7)");
        for (int i = 0; i < 6; i++) { gNow += 60; End(MEM, 7); }
        CHECK([Now3() isEqualToString:@"111"] && gState == 7, "six ends for memory in six minutes, Spotlight on the screen: the switches stay on (GitHub #30)");
        for (int i = 0; i < 4; i++) { gNow += 5; End(SIG, SIGKILL); gNow += 5; End(FB, 0xdeadfa11); gNow += 5; End(0, 0); }
        CHECK([Now3() isEqualToString:@"111"] && gState == 7, "killed, quit or ended for a reason nobody told, again and again: they stay on");
        Start(YES, YES, YES);
#ifdef SPG_OLD
        gUp = NO;
#else
        gFront = NO;
#endif
        for (int i = 0; i < 4; i++) { gNow += 60; End(SIG, SIGSEGV); }
        CHECK([Now3() isEqualToString:@"111"], "crashes of the Spotlight app while it is not on the screen: they stay on");
#ifndef SPG_OLD
        gFront = YES; gUp = NO; Start(YES, YES, YES); gUp = NO;
        End(SIG, SIGSEGV); gNow += 5; End(SIG, SIGSEGV);
        CHECK([Now3() isEqualToString:@"000"], "crashes on the Home Screen's or the Today View's search (no window of Spotlight's own): they count too");
        gSays = NO; Start(YES, YES, YES); gUp = NO;
        End(SIG, SIGSEGV); gNow += 5; End(SIG, SIGSEGV);
        CHECK([Now3() isEqualToString:@"111"], "an exit that does not say whether it was in front, Spotlight's window not up: they stay on");
        gUp = YES; End(SIG, SIGSEGV); gNow += 5; End(SIG, SIGSEGV);
        CHECK([Now3() isEqualToString:@"000"], "... its window up: they count");
        gSays = YES;
#endif
        gUp = YES;
        Start(YES, YES, YES);
        End(SIG, SIGABRT); gNow += 601; End(SIG, SIGABRT);
        CHECK([Now3() isEqualToString:@"111"] && !Says(), "two crashes more than ten minutes apart: they stay on, Settings says nothing");
        Start(YES, YES, YES);
        End(SIG, SIGABRT); gNow += 100; End(MEM, 7); gNow += 100;
        CHECK([Now3() isEqualToString:@"111"], "a crash, then an end for memory: they stay on");
        End(FB, 0x8badf00d);
        CHECK([Now3() isEqualToString:@"000"] && gState == 0, "... then Spotlight no longer answers, within ten minutes of the crash: the three are off, and the Spotlight app is told so (0)");
        CHECK([Stored(@"spotlightFiles") isEqual:@YES], "... Desktop and Downloads stays as it was");
        CHECK([gPosted containsObject:@"com.besiktasliseba.macstatusbar/prefsChanged"], "... Settings and the files part hear of it");
#ifndef SPG_OLD
        CHECK([gPosted containsObject:@MSBD_SPOT_GUARD_NOTIFY], "... and an open Status Bar page is told");
#endif
        CHECK(Says(), "... Settings says why they are off");
        DMSpotReadPrefs();
        CHECK(Says() && gState == 0, "... still so after the next settings change");
        Settings(@"spotlightActions", YES);
        CHECK(gState == 1 && gSpotActions, "Actions switched on again: the Spotlight app is told at once, without a respring");
#ifndef SPG_OLD
        CHECK(!Says() && !Stored(@MSBD_SPOT_GUARD_KEY), "... the line in Settings is gone, and so is its record");
#endif
        gNow += 5; End(SIG, SIGSEGV);
        CHECK([Now3() isEqualToString:@"100"], "... one more crash: still on, the guard counts anew");
        gNow += 5; End(SIG, SIGSEGV);
        CHECK([Now3() isEqualToString:@"000"] && gState == 0 && Says(), "... the second one: off again, Settings says why");
        Store(@"spotlightActions", @YES);
        CHECK(!Says(), "... one stored on, SpringBoard not told yet: Settings no longer says it");
        Store(@"spotlightActions", @NO);
        Settings(@"spotlightWindows", YES); Settings(@"spotlightWindows", NO);
        CHECK(!Says(), "one switched on again and then off by the user: Settings says nothing any more");
#ifndef SPG_OLD
        Start(YES, YES, YES);
        for (int i = 0; i < 11; i++) { Open(); Word(3); gNow += 0.1; End(SIG, SIGABRT); gNow += 0.3; Word(4); gNow += 20; }
        CHECK([Now3() isEqualToString:@"111"] && gState == 7 && !Says(), "eleven crashes in a few minutes, each as Spotlight closes (GitHub #30): the switches stay on");
        Open(); Word(3); gNow += 0.4; Word(4); gNow += 0.5; End(SIG, SIGSEGV); gNow += 1; End(SIG, SIGSEGV);
        CHECK([Now3() isEqualToString:@"111"], "... nor when the crash comes just after it closed");
        CHECK(gPassed == 4, "... and SpotlightUI's own method gets every word");
        for (int i = 0; i < 3; i++) { Open(); Word(3); gNow += 5; End(SIG, SIGABRT); gNow += 20; }
        CHECK([Now3() isEqualToString:@"111"], "... nor when closing takes five seconds");
        for (int i = 0; i < 4; i++) { Open(); Word(3); gNow += 0.01; Word(1); Word(2); gSpotAskedAt = gNow; gNow += 0.01; End(SIG, SIGABRT); gNow += 1; Word(4); gNow += 20; }
        CHECK([Now3() isEqualToString:@"111"], "... nor when the new app is told open before the old one's end is heard");
        Open(); End(SIG, SIGABRT); gNow += 20; Open(); End(SIG, SIGABRT);
        CHECK([Now3() isEqualToString:@"000"] && Says(), "two crashes with Spotlight open: they count as before");
        Start(YES, YES, YES); Word(4); gNow += 60; gSpotAskedAt = gNow; gNow += 5; End(SIG, SIGABRT); gNow += 20; gSpotAskedAt = gNow; gNow += 5; End(SIG, SIGABRT);
        CHECK([Now3() isEqualToString:@"000"], "come up again without a word from SpringBoard (an old closed stands): they count");
        gSpotIntent = 0; gSpotIntentAt = 0; Start(YES, YES, YES); End(SIG, SIGABRT); gNow += 20; End(SIG, SIGABRT);
        CHECK([Now3() isEqualToString:@"000"], "an iPadOS whose word is not heard: they count, closing or not");
#endif
        Start(YES, YES, YES); Start(NO, NO, NO);   // (switched off in Settings, not by the guard)
        for (int i = 0; i < 4; i++) { gNow += 5; End(SIG, SIGSEGV); }
        CHECK(!Says() && !Stored(@"spotlightGuardOff"), "none of the three on: Spotlight's own crashes are not ours to act on");
        Start(NO, NO, YES);
        gNow += 5; End(SIG, SIGSEGV); gNow += 5; End(6, 1);
        CHECK([Now3() isEqualToString:@"000"] && Says(), "only Tweak Settings Pages on (our code is in every search then): two failures switch it off");
        for (NSString *k in [Three() arrayByAddingObjectsFromArray:@[@"spotlightFiles", @"spotlightGuardOff"]]) Store(k, nil);
        NSString *file = [NSHomeDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"Library/Preferences/%@.plist", (__bridge NSString *)gDomain]];
        [[NSFileManager defaultManager] removeItemAtPath:file error:nil];
        printf("%s: %d of %d checks failed\n", fails ? "FAIL" : "PASS", fails, checks);
        return fails ? 1 : 0;
    }
}
