// test-nativehooks.m -- Direct-linked Mac Catalyst test of native windows' hooks without Finder (Wave 1 M11 MSBDNativeWindowFinder.o).
#import "MSBDNativeTestStubs.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include "../common/PixelGrid.h"
#include "../common/CrashGuard.h"

static NSMutableArray<NSString *> *gKLog;
static void KLog(NSString *s) { [gKLog addObject:s ?: @""]; }
#undef DMLog
#define DMLog(...) KLog(__VA_ARGS__)
#undef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name)
#define DMCtorSkip(step) 0

static NSCountedSet<NSString *> *gKInits;
static int gKScrollRouting;
static void KInit(NSString *group) { [gKInits addObject:group]; KLog([@"init " stringByAppendingString:group]); }
static void DMScrollRoutingInit(void) { gKScrollRouting++; }
extern int gMSBDTestFinderDockInits;   // (DMFinderDockInit's runs, MSBDNativeWindowFinder.m)
#define gKFinderDock gMSBDTestFinderDockInits
static void KSwizFinderDockInit(void) { gKFinderDock++; }   // (a made-to-fail copy of StatusBar.x's DMNativeHooksInit calling DMFinderDockInit)

@interface SBFluidSwitcherGestureManager : NSObject @end
@implementation SBFluidSwitcherGestureManager
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t { (void)g; (void)t; return YES; }
@end

static int gKAction;
static int KGuardAction(void) { return gKAction; }
static const char *gKRecord = "/nonexistent/nh-record";
static NSMutableArray<NSString *> *gKRecords;
static void KRecord(NSString *text) {
    NSString *p = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"nh-record-%d-%lu.txt", getpid(), (unsigned long)gKRecords.count]];
    [text writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [gKRecords addObject:p];
    gKRecord = strdup(p.fileSystemRepresentation);
    gMSBDTestGuardRecordPath = gKRecord;
}

#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeActive (*MSBDNativeActivePtr())
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gFinderOn (*MSBDFinderOnPtr())

static BOOL gKLock;
static int gKLockWithoutHooks;
static void KNativeFocus(BOOL take) {
    if (take && !gKLock && ![gKInits countForObject:@"DMNativeHooks"]) { gKLockWithoutHooks++; KLog(@"keyboard lock WITHOUT the native windows' hooks"); }
    if (take != gKLock) KLog(take ? @"keyboard lock" : @"keyboard given back");
    gKLock = take;
}

static inline void DMNativeSetActive(DMNativeWindow *w) { MSBDNativeSetActive(w); }
static inline BOOL DMNativeMayOpen(NSString *what) { return MSBDNativeMayOpen(what); }
static inline CGRect DMNativeDesktop(void) { return MSBDNativeDesktop(); }
static void DMNativeHooksInit(void);
static void DMNativeSysGesturesInit(void);

@interface DMActivityMonitorWindow : DMNativeWindow
- (instancetype)initWithFrame:(CGRect)f;
@end
@implementation DMActivityMonitorWindow
- (instancetype)initWithFrame:(CGRect)f { return [super initWithTitle:@"Activity Monitor" frame:f]; }
@end

@interface DMDispSettingsView : UIView
@property (nonatomic, copy) NSString *display;
- (instancetype)initWithDisplay:(NSString *)display;
- (CGFloat)dm_contentHeightForWidth:(CGFloat)width;
@end
@implementation DMDispSettingsView
- (instancetype)initWithDisplay:(NSString *)display { if ((self = [super initWithFrame:CGRectZero])) _display = [display copy]; return self; }
- (CGFloat)dm_contentHeightForWidth:(CGFloat)width { (void)width; return 420.0; }
@end
@interface DMDispSettingsWindow : DMNativeWindow
@property (nonatomic, strong) DMDispSettingsView *settings;
@end
@implementation DMDispSettingsWindow @end
static DMDispSettingsWindow *gDMDispSettingsWindow;

#include "nh-real.inc"

static int gKFails;
static void check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gKFails++; }
static NSUInteger KHooks(void) { return [gKInits countForObject:@"DMNativeHooks"]; }
static BOOL KAllHooksOnce(void) { return KHooks() == 1 && gKScrollRouting == 1 && [gKInits countForObject:@"DMNativeSysGestures"] == 1; }
static BOOL KNoHooks(void) { return KHooks() == 0 && gKScrollRouting == 0 && [gKInits countForObject:@"DMNativeSysGestures"] == 0; }
static DMNativeWindow *KFind(Class c) { for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:c]) return w; return nil; }
static BOOL KLogged(NSString *part) { for (NSString *l in gKLog) if ([l containsString:part]) return YES; return NO; }
static void KFinder(BOOL on) {
    gMSBDTestFinderPrefOverride = on ? 1 : 0;
    MSBDFinderApplyPref();
}
static DMNativeWindow *KOpen(Class c, NSString *title) { DMNativeWindow *w = [[c alloc] initWithTitle:title frame:CGRectMake(100, 100, 700, 450)]; [w show]; return w; }
#define AM [DMActivityMonitorWindow class]
#define DS [DMDispSettingsWindow class]
static NSString *const kFinderStep1b = @"time 1800000000\naction 4\ntested 1\nios 16.7.7\nbuild 1.8.7.3\nverdict 1\nblamed MacStatusBarCore\n"
    "feature com.besiktasliseba.macstatusbar finderEnabled 0 Finder|Finder\nframe MacStatusBarCore DMNativeTouchBegan + 120\n";

static void S_finderOffActivityMonitor(void) {
    KFinder(NO);
    check(KNoHooks() && gKFinderDock == 0, @"Finder off at the start: no native-window hooks and no Finder Dock icon yet");
    DMActivityMonitorOpen();
    DMNativeWindow *am = KFind(AM);
    check(am && gNativeActive == am && gKLock, @"Activity Monitor opens with Finder off, active, with the keyboard");
    check(KAllHooksOnce(), @"as it opens, the native windows' touch, key and scroll hooks and Stage Manager's gesture filter go in");
    check(gKLockWithoutHooks == 0, @"the keyboard lock is never taken without the hooks that give it back");
    check(gKFinderDock == 0 && !gFinderOn, @"Finder stays off: its Dock icon is not set up");
    DMActivityMonitorOpen();
    check(KAllHooksOnce() && gNativeWindows.count == 1, @"opened again: the one window comes forward, nothing installed twice");
}
static void S_finderOffDisplaySettings(void) {
    KFinder(NO);
    DMDispSettingsOpenIPad(@"tv-1");
    DMNativeWindow *ds = KFind(DS);
    check(ds && gNativeActive == ds && gKLock, @"Display Settings opens on the iPad with Finder off, active, with the keyboard");
    check(KAllHooksOnce() && gKLockWithoutHooks == 0, @"with the native windows' hooks: Esc and Command-W reach it, a tap in an app gives the keyboard back");
}
static void S_finderOnAtStart(void) {
    KFinder(YES);
    check(KAllHooksOnce() && gNativeWindows.count == 0, @"Finder on at the start: the hooks at once, before any window");
    check(gKFinderDock == 1 && gFinderOn, @"and Finder's Dock icon, as before");
    KOpen([DMFinderWindow class], @"Documents"); DMActivityMonitorOpen(); DMDispSettingsOpenIPad(@"tv-1");
    check(KAllHooksOnce() && gKFinderDock == 1 && gNativeWindows.count == 3, @"Finder, Activity Monitor and Display Settings opened after: nothing installed twice");
    check(gKLockWithoutHooks == 0, @"no keyboard lock without the hooks");
}
static void S_activityMonitorThenFinderOn(void) {
    KFinder(NO); DMActivityMonitorOpen();
    KFinder(YES);
    check(KAllHooksOnce() && gKFinderDock == 1 && gFinderOn, @"Finder switched on after Activity Monitor put the hooks in: Finder's Dock icon set up, the hooks not again");
    check(KFind(AM) != nil, @"Activity Monitor stays open");
}
static void S_finderOnOffOn(void) {
    KFinder(YES); KFinder(NO); KFinder(YES);
    check(KAllHooksOnce() && gKFinderDock == 1 && gFinderOn, @"Finder on, off, on: the hooks and its Dock icon once");
}
static void S_guardTookFinder(void) {
    gKAction = 4; KRecord(kFinderStep1b);
    KFinder(NO);
    DMActivityMonitorOpen(); DMDispSettingsOpenIPad(@"tv-1");
    check(gNativeWindows.count == 0 && !gNativeActive && !gKLock, @"the crash guard turned Finder off: Activity Monitor and Display Settings do not open");
    check(KNoHooks(), @"and the code it took off stays off");
    check(KLogged(@"Activity Monitor not opened") && KLogged(@"Display Settings not opened"), @"the log says why");
    KFinder(YES);
    DMActivityMonitorOpen();
    check(KFind(AM) && KAllHooksOnce() && gKLockWithoutHooks == 0, @"Finder switched back on: Activity Monitor opens again, with the hooks");
}
static void S_guardStep1(void) {
    gKAction = 1; KRecord(@"time 1800000000\naction 1\ntested 1\nios 15.6.1\nbuild 1.8.7.3\nverdict 1\nblamed MacStatusBarCore\nswitch com.besiktasliseba.macstatusbar finderEnabled Finder\n");
    KFinder(NO);
    DMActivityMonitorOpen();
    check(!KFind(AM) && KNoHooks() && !gKLock, @"the guard's step 1 turned Finder off: Activity Monitor does not open either");
}
static void S_guardNoteCleared(void) {
    gKAction = 0; KRecord(kFinderStep1b);
    KFinder(NO);
    DMActivityMonitorOpen();
    check(KFind(AM) && KAllHooksOnce() && gKLockWithoutHooks == 0, @"the guard's note cleared: Activity Monitor opens, with the hooks");
}
static void S_guardOtherSwitch(void) {
    gKAction = 4; KRecord(@"time 1800000000\naction 4\ntested 1\nios 18.5\nbuild 1.8.7.3\nverdict 1\nblamed MacStatusBarCore\n"
                          "feature com.besiktasliseba.macstatusbar batteryMenu 0 Battery Menu|the battery menu\npart DockMagnification the Dock|the Dock\n");
    KFinder(NO);
    DMActivityMonitorOpen();
    check(KFind(AM) && KAllHooksOnce(), @"the guard turned something else off: Activity Monitor opens, with the hooks");
}
static void S_guardNoteLive(void) {
    gKAction = 4; KRecord(kFinderStep1b);
    KFinder(NO);
    DMDispSettingsOpenIPad(@"tv-1");
    BOOL refused = !KFind(DS);
    gKAction = 0;
    DMDispSettingsOpenIPad(@"tv-1");
    check(refused && KFind(DS) && KAllHooksOnce(), @"the note is read at each open: refused while it is up, opens once it is cleared");
}
static void S_finderOffAtRunTime(void) {
    KFinder(YES);
    KOpen([DMFinderWindow class], @"Documents"); KOpen([DMQuickLookWindow class], @"photo.jpg"); KOpen([DMTextWindow class], @"notes.txt");
    DMActivityMonitorOpen(); DMDispSettingsOpenIPad(@"tv-1");
    DMNativeSetActive(nil);
    BOOL pre = gNativeWindows.count == 5 && !gNativeActive && !gKLock;
    KFinder(NO);
    check(pre && !KFind([DMFinderWindow class]) && !KFind([DMQuickLookWindow class]) && !KFind([DMTextWindow class]), @"Finder switched off: its windows close");
    check(KFind(AM) && KFind(DS) && gDMDispSettingsWindow == (id)KFind(DS), @"Activity Monitor and Display Settings stay open");
    check(!gNativeActive && !gKLock, @"and none comes forward: no native window active, the keyboard stays with the app");
}
static void S_finderOffActivityMonitorActive(void) {
    KFinder(YES);
    KOpen([DMFinderWindow class], @"Documents"); DMActivityMonitorOpen();
    KFinder(NO);
    check(!KFind([DMFinderWindow class]) && KFind(AM) && gNativeActive == KFind(AM) && gKLock, @"Finder switched off with Activity Monitor active: Finder's window closes, Activity Monitor stays active");
    check(gKLockWithoutHooks == 0, @"its hooks still in");
}
static void S_finderOffFinderActive(void) {
    KFinder(YES);
    DMActivityMonitorOpen(); KOpen([DMFinderWindow class], @"Documents");
    KFinder(NO);
    check(!KFind([DMFinderWindow class]) && KFind(AM) && !gNativeActive && !gKLock, @"Finder switched off while its window was active: it closes, Activity Monitor stays behind");
}
static void S_finderOffOnlyFinder(void) {
    KFinder(YES);
    KOpen([DMFinderWindow class], @"Documents"); KOpen([DMFinderWindow class], @"Downloads");
    DMNativeSetActive(nil);
    KFinder(NO);
    check(gNativeWindows.count == 0 && !gNativeActive && !gKLock, @"Finder switched off with only Finder's windows: all close");
}
static void S_reader(void) {
#ifdef NH_NO_READER
    check(NO, @"the guard's record reader is not there");
#else
    const char *d = "com.besiktasliseba.macstatusbar", *k = "finderEnabled";
    KRecord(kFinderStep1b); check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 1, @"reader: a step 1b feature line names Finder's switch");
    KRecord(@"time 1\naction 1\nswitch com.besiktasliseba.macstatusbar finderEnabled Finder\n"); check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 1, @"reader: a step 1 switch line does too");
    KRecord(@"time 1\naction 1\nswitch com.besiktasliseba.macstatusbar finderEnabled Finder\r\n"); check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 1, @"reader: also with a Windows line end");
    KRecord(@"time 1\naction 4\nfeature com.besiktasliseba.macstatusbar finderEnabled 0 Finder|Finder"); check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 1, @"reader: also as the last line with no line end");
    KRecord(@"time 1\naction 4\nfeature com.besiktasliseba.dockmagnification finderEnabled 0 x|y\n"); check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 0, @"reader: the same key of another domain is not Finder's switch");
    KRecord(@"time 1\naction 4\nfeature com.besiktasliseba.macstatusbar finderEnabledOnTV 0 x|y\nfeature com.besiktasliseba.macstatusbar finder 0 x|y\n"); check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 0, @"reader: a longer or shorter key is not it");
    KRecord(@"time 1\naction 4\nframe feature com.besiktasliseba.macstatusbar finderEnabled 0\npart MacStatusBarCore the status bar|the Mac status bar\n"); check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 0, @"reader: only switch and feature lines count");
    NSString *longFrame = [@"frame " stringByAppendingString:[@"" stringByPaddingToLength:505 withString:@"x" startingAtIndex:0]];
    KRecord([NSString stringWithFormat:@"time 1\naction 4\n%@ feature com.besiktasliseba.macstatusbar finderEnabled 0 Finder|Finder\n", longFrame]);
    check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 0, @"reader: the rest of a line longer than its buffer is not read as a line of its own");
    KRecord([NSString stringWithFormat:@"time 1\naction 4\n%@\nfeature com.besiktasliseba.macstatusbar finderEnabled 0 Finder|Finder\n", longFrame]);
    check(MSBDGuardRecordNames_Test(gKRecord, d, k) == 1, @"reader: a line after a long one is read");
    check(MSBDGuardRecordNames_Test("/nonexistent/nh-record", d, k) == 0 && MSBDGuardRecordNames_Test(NULL, d, k) == 0, @"reader: no record, no");
#endif
}

int main(int argc, char **argv) {
    @autoreleasepool {
        gKLog = [NSMutableArray array]; gKInits = [NSCountedSet set]; gNativeWindows = [NSMutableArray array]; gKRecords = [NSMutableArray array];
        gMSBDStubLogHook = KLog;
        gMSBDStubNativeHooksInitHook = DMNativeHooksInit;
        gMSBDTestNativeFocusFn = KNativeFocus;
        gMSBDTestGuardActionFn = KGuardAction;
        gMSBDTestGuardRecordPath = gKRecord;
        gNativeLayer = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        gNativeLayer.hidden = YES;
        gNativeRotator = [[UIView alloc] initWithFrame:gNativeLayer.bounds];
        [gNativeLayer addSubview:gNativeRotator];
        (void)KSwizFinderDockInit;

        NSDictionary<NSString *, void (^)(void)> *all = @{
            @"finder-off-activity-monitor": ^{ S_finderOffActivityMonitor(); }, @"finder-off-display-settings": ^{ S_finderOffDisplaySettings(); },
            @"finder-on-at-start": ^{ S_finderOnAtStart(); }, @"activity-monitor-then-finder-on": ^{ S_activityMonitorThenFinderOn(); },
            @"finder-on-off-on": ^{ S_finderOnOffOn(); }, @"guard-took-finder": ^{ S_guardTookFinder(); }, @"guard-step1": ^{ S_guardStep1(); },
            @"guard-note-cleared": ^{ S_guardNoteCleared(); }, @"guard-other-switch": ^{ S_guardOtherSwitch(); }, @"guard-note-live": ^{ S_guardNoteLive(); },
            @"finder-off-at-run-time": ^{ S_finderOffAtRunTime(); }, @"finder-off-activity-monitor-active": ^{ S_finderOffActivityMonitorActive(); },
            @"finder-off-finder-active": ^{ S_finderOffFinderActive(); }, @"finder-off-only-finder": ^{ S_finderOffOnlyFinder(); }, @"reader": ^{ S_reader(); },
        };
        NSString *s = argc > 1 ? @(argv[1]) : @"";
        if ([s isEqualToString:@"list"]) { for (NSString *k in [all.allKeys sortedArrayUsingSelector:@selector(compare:)]) printf("%s\n", k.UTF8String); return 0; }
        void (^run)(void) = all[s];
        if (!run) { printf("FAIL  no scenario \"%s\"\n", s.UTF8String); return 1; }
        run();
        for (NSString *p in gKRecords) unlink(p.fileSystemRepresentation);
        return gKFails;
    }
}
