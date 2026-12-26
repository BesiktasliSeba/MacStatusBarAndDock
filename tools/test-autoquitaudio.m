// test-autoquitaudio.m -- which apps Auto-Quit takes for playing or recording (653), for test-autoquitaudio.sh: the real DMMemRunningAppsByPid
// (statusbar/MSBDSystemUtilities.m) and the real choice (common/MemoryMonitorModel.h) with stand-ins for SpringBoard's apps.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "../common/MemoryMonitorModel.h"
static int fails;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
@interface UIWindow : NSObject @property (nonatomic) BOOL hidden; @end @implementation UIWindow @end
@interface UIScreen : NSObject + (NSArray *)screens; @end static NSUInteger gScreens = 1; @implementation UIScreen + (NSArray *)screens { NSMutableArray *a = [NSMutableArray array]; for (NSUInteger i = 0; i < gScreens; i++) [a addObject:@(i)]; return a; } @end
@interface State : NSObject @property (nonatomic) int pid; @property (nonatomic) BOOL isForeground; @end @implementation State @end
@interface App : NSObject @property (nonatomic, copy) NSString *bundleIdentifier, *displayName; @property (nonatomic, strong) State *processState; @property (nonatomic) BOOL isRecordingAudio; @end @implementation App @end
@interface Manager : NSObject @property (nonatomic, strong) NSArray *runningApplications; @property (nonatomic, strong) id nowPlayingApplication; @end @implementation Manager @end
static Manager *gM;
static id DMCall(id o, NSString *s) { SEL x = NSSelectorFromString(s); return [o respondsToSelector:x] ? ((id (*)(id, SEL))objc_msgSend)(o, x) : nil; }
static id DMSBManager(const char *c) { return gM; }
static id DMFrontApp(void) { return nil; }
static NSDictionary<NSString *, NSNumber *> *gPlace;   // (an app's windows: 1 on screen, 2 minimized or on another desktop, 0 none)
static NSArray *DMLiveRunningBundleIDs(void) { return gPlace.allKeys ?: @[]; }
static id DMStageForBundle(NSString *b) { return [gPlace[b] intValue] ? b : nil; } static int MSBDWindowAppPlacement(NSString *b) { return [gPlace[b] intValue]; }
static NSArray *DMZetsuAllWindows(void) { return @[]; }
static NSString *DMZetsuWindowBundle(id w) { return nil; }
static NSArray<NSString *> *gPlaying;
static NSArray<NSString *> *MSBDAudioPlayingBundleIDsGet(void) { return gPlaying; }
#include "aq-real.inc"
static App *Mk(NSString *b, int pid) { App *a = [App new]; a.bundleIdentifier = b; a.displayName = b; a.processState = [State new]; a.processState.pid = pid; return a; }
static NSString *Quits(NSArray<NSString *> *order) {   // (the allowed app Auto-Quit would close now, the largest first)
    NSSet *vis = nil, *audio = nil, *dbg = nil; BOOL call = NO;
    DMMemRunningAppsByPid(&vis, &audio, &dbg, &call);
    for (NSString *b in order) {
        MSBDAutoQuitContext c = { .autoQuitEnabled = true, .pressure = kMSBDMemPressureCritical, .inAllowlist = true, .isForegroundOrVisible = [vis containsObject:b], .isPlayingAudio = [audio containsObject:b], .isInCallOrVoIP = call, .secondsSinceLastAutoQuit = 1000 };
        if (MSBDMemCanAutoQuitApp(c)) return b;
    }
    return @"none";
}
int main(void) {
    @autoreleasepool {
        gM = [Manager new]; App *a = Mk(@"radio", 11), *b = Mk(@"music", 12), *c = Mk(@"game", 13); gM.runningApplications = @[a, b, c];
        NSArray *all = @[@"radio", @"music", @"game"];
        gM.nowPlayingApplication = b; gPlaying = @[@"music", @"radio"];
        Check([Quits(all) isEqual:@"game"], [NSString stringWithFormat:@"two apps play together: neither is closed, the one that is silent is (%@)", Quits(all)]);
        Check([Quits(@[@"radio", @"music"]) isEqual:@"none"], [NSString stringWithFormat:@"  ... and with only those two allowed, none (%@)", Quits(@[@"radio", @"music"])]);
        gPlaying = @[]; Check([Quits(all) isEqual:@"radio"], [NSString stringWithFormat:@"the other one has stopped: it can be closed again; the one that is paused as Now Playing stays, as before (%@)", Quits(all)]);
        gPlaying = nil; Check([Quits(all) isEqual:@"radio"], @"no answer from the system: as before");
        a.isRecordingAudio = YES; Check([Quits(all) isEqual:@"game"], @"an app that records is not closed, as before");
        // Aerial keeps the app of a minimized window in the foreground
        a.isRecordingAudio = NO; gM.nowPlayingApplication = nil; gPlaying = @[]; a.processState.isForeground = b.processState.isForeground = YES;
        gPlace = @{@"radio": @2, @"music": @1}; Check([Quits(all) isEqual:@"radio"], [NSString stringWithFormat:@"every window of it minimized or on another desktop: it can be closed (695) (%@)", Quits(all)]);
        gPlace = @{@"radio": @1, @"music": @1}; Check([Quits(all) isEqual:@"game"], @"  ... one on the screen is not, as before");
        gPlace = @{@"radio": @2, @"music": @1}; gScreens = 2; Check([Quits(all) isEqual:@"game"], @"  ... with another display connected neither: the app may be shown there");
        gPlace = @{}; gScreens = 1; Check([Quits(all) isEqual:@"game"], @"  ... in front without a window: neither, as before");
        printf(fails ? "test-autoquitaudio: %d FAILED\n" : "test-autoquitaudio: all rows pass\n", fails);
        return fails ? 1 : 0;
    }
}
