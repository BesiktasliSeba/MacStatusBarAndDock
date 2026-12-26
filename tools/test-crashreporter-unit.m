// test-crashreporter-unit.m -- Direct-linked Mac Catalyst test harness for statusbar/MSBDCrashReporter.m (Wave 0 Pilot).
// Compiles as a separate translation unit and links directly against MSBDCrashReporter.o (no file slicing, no #include of .m).
// Verifies:
//  1. MSBDCrashReporterLoadPrefs() wires MSBDCrashReporterRecordUserQuit via MSBDMemorySetUserQuitCallback and defers SB/IPC work while MSBDIsInCtor() is YES;
//  2. MSBDCrashReporterOpen() respects MSBDNativeMayOpen(@"Crash Reporter") == NO (does not open DMCrashReportWindow);
//  3. MSBDCrashReporterOpen() with MSBDNativeMayOpen == YES allocates and shows 620x520 DMCrashReportWindow : DMNativeWindow, lays out Summary / Backtrace / Raw .ips tabs, runs background 3-tier symbolication, and routes Reopen to MSBDOpenApp();
//  4. Exported MSBDOpenLatestSpringBoardCrashReport() discovers the newest SpringBoard-*.ips in MSBD_CRASH_LOGS_PATH and opens DMCrashReportWindow.
//  5. An unread report older than three minutes gets no card, a new one does; both count as read.
//  7. What the reporter knows of an app that was opened later (653): in view in a window, since when it ran; a report still being written; crashes behind the Lock Screen.

#import "../statusbar/MSBDCrashReporter.h"
#define MSBD_CRASH_RULE_NO_IMPL 1
#include "../common/CrashReporterRule.h"
#import <objc/message.h>
#import <objc/runtime.h>

static int gFails = 0;
static void Check(BOOL cond, NSString *label) {
    if (cond) {
        printf("  PASS  %s\n", label.UTF8String);
    } else {
        printf("  FAIL  %s\n", label.UTF8String);
        gFails++;
    }
}

static void SpinMainRunLoop(double seconds) {
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while ([until timeIntervalSinceNow] > 0.0) {
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, false);
    }
}

// ---- Stand-in SBLockScreenManager so AlertQueue's MSBDAlertLockedOrCovered() stays headless (never opens a Mac desktop UIWindow) ----
static BOOL gTestUILocked = YES;
static int gLockAsked = 0;   // (asked once for each card that is about to come up)
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
+ (instancetype)sharedInstanceIfExists;
- (BOOL)isUILocked;
@end
@implementation SBLockScreenManager
+ (instancetype)sharedInstance {
    static SBLockScreenManager *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [SBLockScreenManager new]; });
    return s;
}
+ (instancetype)sharedInstanceIfExists { return [self sharedInstance]; }
- (BOOL)isUILocked { gLockAsked++; return gTestUILocked; }
@end

// ---- Stand-in SBApplication & SBApplicationController ----
@interface SBApplication ()
@property (nonatomic, copy) NSString *testBundleID;
@property (nonatomic, copy) NSString *testDisplayName;
@property (nonatomic, strong) id testState, testInfo;
@end
@interface TestState : NSObject   // (SBApplication's processState)
@property (nonatomic) int pid;
@property (nonatomic) BOOL isForeground;
@end
@implementation TestState
@end
@interface TestInfo : NSObject
@property (nonatomic, strong) NSURL *executableURL, *bundleURL;
@end
@implementation TestInfo
@end
@interface TestExit : NSObject   // (the exit's context: -underlyingContext -> -process -> -pid)
@property (nonatomic) int pid;
@end
@implementation TestExit
- (id)underlyingContext { return self; }
- (id)process { return self; }
@end
@implementation SBApplication
- (NSString *)bundleIdentifier { return _testBundleID; }
- (NSString *)displayName { return _testDisplayName; }
- (id)processState { return _testState; }
- (id)info { return _testInfo; }
@end

@interface TestSBAppController : NSObject
@property (nonatomic, strong) NSArray<SBApplication *> *apps, *running;
- (NSArray *)allApplications;
@end
@implementation TestSBAppController
- (NSArray *)allApplications { return _apps ?: @[]; }
- (NSArray *)runningApplications { return _running ?: @[]; }
@end

// ---- Stand-in DMNativeWindow matching MSBDCoreInternal.h ----
static NSMutableArray<DMNativeWindow *> *gShownWindows = nil;
@implementation DMNativeWindow {
    UIView *_titleBar;
    UIView *_contentView;
}
@synthesize title = _title;
@synthesize appName = _appName;
@synthesize titleBar = _titleBar;
@synthesize contentView = _contentView;
@synthesize minSize = _minSize;
@synthesize titleBarHeight = _titleBarHeight;
@synthesize fullSizeContent = _fullSizeContent;
@synthesize showsTitle = _showsTitle;
@synthesize restoreFrame = _restoreFrame;
@synthesize onClose = _onClose;
@synthesize dm_wasMinimized = _dm_wasMinimized;
@synthesize onActiveChanged = _onActiveChanged;
@synthesize layoutName = _layoutName;

- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _title = [title copy];
    _titleBarHeight = 38.0;
    _titleBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, frame.size.width, _titleBarHeight)];
    _contentView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, frame.size.width, frame.size.height)];
    [self addSubview:_contentView];
    [self addSubview:_titleBar];
    return self;
}
- (BOOL)dm_takesPoint:(CGPoint)q { return CGRectContainsPoint(self.frame, q); }
- (void)show {
    if (!gShownWindows) gShownWindows = [NSMutableArray array];
    if (![gShownWindows containsObject:self]) [gShownWindows addObject:self];
}
- (void)activate {}
- (void)close {
    [gShownWindows removeObjectIdenticalTo:self];
    [self removeFromSuperview];
    if (_onClose) _onClose(self);
}
- (void)minimize { _dm_wasMinimized = YES; }
- (void)dm_minimizeNow { _dm_wasMinimized = YES; }
- (void)zoom {}
- (UIView *)dm_titleArea { return nil; }   // (174: the base's, a window that draws its own frame names its own)
- (BOOL)dm_isChrome:(UIView *)v { return v == _titleBar; }
- (BOOL)dm_comesLast { return NO; }
@end

@implementation DMNativeWindow (Sheet)
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then {}
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))cancel {}
- (BOOL)hasSheet { return NO; }
@end

// ---- MSBDCoreInternal.h bridge stand-ins ----
static BOOL gTestInCtor = NO;
static BOOL gTestSkipCrashRep = NO;
static BOOL gTestNativeMayOpen = YES;
static CGRect gTestDesktop = { {0.0, 28.0}, {1194.0, 730.0} };
static int gSBManagerCallsWhileInCtor = 0;
static int gSBManagerCallsAfterCtor = 0;
static NSMutableArray<NSString *> *gOpenedBundles = nil;
static NSMutableArray<NSString *> *gNativeMayOpenArgs = nil;
static MSBDUserQuitCallbackFn gRegisteredQuitFn = NULL;
static TestSBAppController *gAppCtrl = nil;
static SBApplication *gFrontApp = nil;

MSBD_INTERNAL BOOL MSBDIsInCtor(void) { return gTestInCtor; }
MSBD_INTERNAL BOOL MSBDCtorSkip(const char *step) {
    return step && strcmp(step, "crashReporter") == 0 ? gTestSkipCrashRep : NO;
}
MSBD_INTERNAL id MSBDCall(id obj, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
}
MSBD_INTERNAL id MSBDSBManager(const char *cls) {
    if (gTestInCtor) gSBManagerCallsWhileInCtor++;
    else gSBManagerCallsAfterCtor++;
    if (cls && strcmp(cls, "SBApplicationController") == 0) return gAppCtrl;
    return nil;
}
MSBD_INTERNAL SBApplication *MSBDFrontApp(void) { return gFrontApp; }
MSBD_INTERNAL UIView *MSBDStageForBundle(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL void MSBDOpenApp(NSString *bundleID) {
    if (!gOpenedBundles) gOpenedBundles = [NSMutableArray array];
    if (bundleID) [gOpenedBundles addObject:bundleID];
}
MSBD_INTERNAL void MSBDOpenStatusBarSettings(uint32_t target) { (void)target; }
MSBD_INTERNAL UIImage *MSBDCoreAppIcon(NSString *bundleID) { (void)bundleID; return nil; }   // (1.8.9.9, 182: the notice card's icon)
MSBD_INTERNAL BOOL MSBDNativeMayOpen(NSString *what) {
    if (!gNativeMayOpenArgs) gNativeMayOpenArgs = [NSMutableArray array];
    [gNativeMayOpenArgs addObject:(what ?: @"")];
    return gTestNativeMayOpen;
}
MSBD_INTERNAL CGRect MSBDNativeDesktop(void) { return gTestDesktop; }
static BOOL gTestWaits = NO;   // (514b: MSBDWebAppDock.m's answer: this web app's engine is not there)
__attribute__((visibility("hidden"))) BOOL MSBDWebAppWaitsForEngine(NSString *bundleID);
__attribute__((visibility("hidden"))) BOOL MSBDWebAppWaitsForEngine(NSString *bundleID) { return gTestWaits && [bundleID hasPrefix:@"local.webapp."]; }
MSBD_INTERNAL UIWindow *MSBDNativeLayerWindow(void) { return nil; }
MSBD_INTERNAL void MSBDMemorySetUserQuitCallback(MSBDUserQuitCallbackFn fn) { gRegisteredQuitFn = fn; }

static int gCounted = 0;   // (how often the limits counted a crash)
@implementation MSBDCrashRateLimiter (Test)
- (MSBDRateDecision)t_evaluateBundle:(NSString *)b at:(double)now outCount:(int *)c outDefaultIgnore:(BOOL *)d { gCounted++; return [self t_evaluateBundle:b at:now outCount:c outDefaultIgnore:d]; }
@end
#ifdef MSBD_TEST_OLD_FRONT   // (the code up to 1.9.5.2 has none)
static void NoteFront(void) {}
static void LookAgain(void) {}
#else
static void NoteFront(void) { MSBDCrashReporterNoteFront(); }
static void LookAgain(void) { MSBDCrashReporterLookAgain(); }
#endif

static UITextView *FindTextView(UIView *root) {
    if ([root isKindOfClass:[UITextView class]]) return (UITextView *)root;
    for (UIView *sub in root.subviews) {
        UITextView *hit = FindTextView(sub);
        if (hit) return hit;
    }
    return nil;
}

static UISegmentedControl *FindSegmented(UIView *root) {
    if ([root isKindOfClass:[UISegmentedControl class]]) return (UISegmentedControl *)root;
    for (UIView *sub in root.subviews) {
        UISegmentedControl *hit = FindSegmented(sub);
        if (hit) return hit;
    }
    return nil;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 3) {
            fprintf(stderr, "usage: test-crashreporter-unit <fixtures-dir> <work-dir>\n");
            return 2;
        }
        NSString *fixturesDir = [NSString stringWithUTF8String:argv[1]];
        NSString *workDir = [NSString stringWithUTF8String:argv[2]];
        NSString *logsDir = [workDir stringByAppendingPathComponent:@"logs"];
        [[NSFileManager defaultManager] createDirectoryAtPath:logsDir withIntermediateDirectories:YES attributes:nil error:nil];

        SBApplication *sampleApp = [SBApplication new];
        sampleApp.testBundleID = @"com.example.App";
        sampleApp.testDisplayName = @"App";
        gAppCtrl = [TestSBAppController new];
        gAppCtrl.apps = @[sampleApp];
        gFrontApp = sampleApp;

        if (argc > 3 && !strcmp(argv[3], "front")) {
            NSData *ipsData = [NSData dataWithContentsOfFile:[fixturesDir stringByAppendingPathComponent:@"real-156-app-own-code.ips"]], *report = [NSData dataWithContentsOfFile:[fixturesDir stringByAppendingPathComponent:@"real-156-exception-ours.ips"]];
            MSBDCrashReporterLoadPrefs();
            SpinMainRunLoop(0.1);
            // 7. an app that was opened after the start (653)
            SBApplication *late = [SBApplication new]; late.testBundleID = @"com.example.App"; late.testDisplayName = @"App";
            TestState *st = [TestState new]; st.pid = 90001; st.isForeground = YES; late.testState = st;
            TestInfo *info = [TestInfo new]; info.bundleURL = [NSURL fileURLWithPath:[workDir stringByAppendingPathComponent:@"App.app"]]; info.executableURL = [info.bundleURL URLByAppendingPathComponent:@"App"]; late.testInfo = info;
            TestExit *ctx = [TestExit new]; ctx.pid = st.pid;
            void (^next)(NSString *) = ^(NSString *bid) { late.testBundleID = bid; st.pid = ++ctx.pid; };   // (a process of its own each time)
            gAppCtrl.apps = @[ late, sampleApp ]; gFrontApp = nil;   // (in a window: iPadOS names no app in front)
            int (^ended)(NSString *, unsigned, unsigned long long) = ^int(NSString *bid, unsigned domain, unsigned long long code) {
                int before = gLockAsked;
                late.testBundleID = bid; gAppCtrl.running = @[];
                MSBDCrashReporterNoteAppExit(late, bid, ctx, domain, code, NO);
                SpinMainRunLoop(1.3);
                return gLockAsked - before;
            };
            gAppCtrl.running = @[ late ]; next(@"com.example.one");
            Check(ended(@"com.example.one", 1, 1) > 0, @"an app in a window ended for memory: it was in view, there is a card");
            gAppCtrl.running = @[ late ]; next(@"com.example.two"); NoteFront(); st.isForeground = NO; gAppCtrl.running = @[];
            Check(ended(@"com.example.two", 1, 1) > 0, @"  ... also when iPadOS has taken its state away before it tells of the end: the last look knew it");
            gAppCtrl.running = @[ late ]; next(@"com.example.three"); st.isForeground = YES; NoteFront(); st.isForeground = NO;
            SpinMainRunLoop(1.7);
            Check(ended(@"com.example.three", 1, 1) == 0, @"  ... one that went to the background since (the second look): no card");
            gAppCtrl.running = @[]; st.isForeground = YES; NoteFront(); gAppCtrl.running = @[ late ]; next(@"com.example.four"); SpinMainRunLoop(1.7); st.isForeground = NO;
            Check(ended(@"com.example.four", 1, 1) > 0, @"  ... one whose process came a moment after it went to the front: the second look finds it");
            [[NSFileManager defaultManager] createDirectoryAtURL:info.bundleURL withIntermediateDirectories:YES attributes:nil error:nil];
            [[NSPropertyListSerialization dataWithPropertyList:@{ @"ExpirationDate": [NSDate dateWithTimeIntervalSinceNow:-86400.0] } format:NSPropertyListXMLFormat_v1_0 options:0 error:nil]
                writeToURL:[info.bundleURL URLByAppendingPathComponent:@"embedded.mobileprovision"] atomically:NO];
            gAppCtrl.running = @[ late ]; next(@"com.example.five"); st.isForeground = YES; gFrontApp = late; NoteFront();
            SpinMainRunLoop(1.2);
            Check(ended(@"com.example.five", kMSBDRBSDomainSignal, SIGKILL) == 0, @"an app that ran for a while is killed, its profile has expired meanwhile: no \"could not be opened\"");
            gFrontApp = nil;
            // two in view, one is put away while the other stays in front (Split View's line, a window): nobody tells of it (SG-3)
            SBApplication *other = [SBApplication new]; other.testBundleID = @"com.example.beside"; other.testDisplayName = @"App"; TestState *os = [TestState new]; os.pid = 90999; os.isForeground = YES; other.testState = os;
            gAppCtrl.running = @[ late, other ]; next(@"com.example.put"); st.isForeground = YES; gFrontApp = other; NoteFront(); SpinMainRunLoop(1.7);
            st.isForeground = NO; for (int i = 0; i < 26; i++) { SpinMainRunLoop(0.2); LookAgain(); }
            Check(ended(@"com.example.put", 1, 1) == 0, @"two apps in view, one was put away, iPadOS ends it later in the background: no card");
            gAppCtrl.running = @[ late, other ]; next(@"com.example.stays"); st.isForeground = YES; NoteFront(); SpinMainRunLoop(1.7); for (int i = 0; i < 26; i++) { SpinMainRunLoop(0.2); LookAgain(); } st.isForeground = NO;
            Check(ended(@"com.example.stays", 1, 1) > 0, @"  ... one that is still in view then: its card comes");
            gFrontApp = nil; st.isForeground = YES;
            // its own report for memory (kind 298) comes when it runs no more
            NSString *text = [[NSString alloc] initWithData:ipsData encoding:NSUTF8StringEncoding];
            NSString *rest = [text substringFromIndex:[text rangeOfString:@"\n"].location];
            NSData *mem = [[@"{\"bug_type\": \"298\", \"name\": \"App\"}" stringByAppendingString:rest] dataUsingEncoding:NSUTF8StringEncoding];
            gAppCtrl.running = @[ late ]; next(@"com.example.App"); NoteFront(); gAppCtrl.running = @[]; st.pid = 0;
            MSBDCrashReporterNoteAppExit(late, @"com.example.App", ctx, 1, 9, NO);   // (this end alone brings no card)
            gLockAsked = 0;
            [mem writeToFile:[logsDir stringByAppendingPathComponent:@"App-memory.ips"] atomically:NO];
            for (int i = 0; i < 50 && !gLockAsked; i++) SpinMainRunLoop(0.1);
            Check(gLockAsked == 1, @"an app's own report for memory a moment after its end in view: its card comes");
            // a report that is still being written when the folder changes
            NSString *half = [logsDir stringByAppendingPathComponent:@"SpringBoard-half.ips"], *cut = [logsDir stringByAppendingPathComponent:@"SpringBoard-cut.ips"];
            gLockAsked = 0;
            [[report subdataWithRange:NSMakeRange(0, 60)] writeToFile:cut atomically:NO];
            [[report subdataWithRange:NSMakeRange(0, report.length / 2)] writeToFile:half atomically:NO];
            SpinMainRunLoop(0.6);
            Check(gLockAsked == 0, @"half a report, and one whose first line is not whole: no card yet");
            for (NSString *f in @[ half, cut ]) { NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:f]; unsigned long long at = [h seekToEndOfFile]; [h writeData:[report subdataWithRange:NSMakeRange(at, report.length - at)]]; [h closeFile]; }
            for (int i = 0; i < 40 && gLockAsked < 2; i++) SpinMainRunLoop(0.1);
            Check(gLockAsked == 2, @"  ... whole a moment later: their cards come (they counted as read and were never looked at again)");
            [[NSData dataWithBytes:"{" length:1] writeToFile:[logsDir stringByAppendingPathComponent:@"SpringBoard-junk.ips"] atomically:NO];
            SpinMainRunLoop(6.6);
            Check([[NSDictionary dictionaryWithContentsOfFile:[workDir stringByAppendingPathComponent:@"state.plist"]][@"seenFiles"] containsObject:@"SpringBoard-junk.ips"] && gLockAsked == 2, @"  ... one that never gets whole is left after five looks");
            // behind the Lock Screen no card comes: none is counted
            method_exchangeImplementations(class_getInstanceMethod([MSBDCrashRateLimiter class], @selector(evaluateBundle:at:outCount:outDefaultIgnore:)), class_getInstanceMethod([MSBDCrashRateLimiter class], @selector(t_evaluateBundle:at:outCount:outDefaultIgnore:)));
            next(@"com.example.six"); st.isForeground = YES; gAppCtrl.running = @[ late ];
            Check(ended(@"com.example.six", 1, 1) > 0 && gCounted == 0, @"a crash behind the Lock Screen counts for no limit (four of them kept the next cards away for two minutes)");
            return gFails == 0 ? 0 : 1;
        }
        if (argc > 3) {   // ("ahead": the date was a year ahead once, a report raised the mark; the date is right again, 6c after 1.9.5)
            NSString *stateFile = [workDir stringByAppendingPathComponent:@"state.plist"], *fixture = [fixturesDir stringByAppendingPathComponent:@"real-156-exception-ours.ips"];
            double (^mark)(void) = ^{ return [[NSDictionary dictionaryWithContentsOfFile:stateFile][@"watermark"] doubleValue]; };
            NSArray *(^seen)(void) = ^{ return [NSDictionary dictionaryWithContentsOfFile:stateFile][@"seenFiles"]; };
            NSData *report = [NSData dataWithContentsOfFile:fixture];
            [@{ @"seenFiles": @[], @"watermark": @([[NSDate date] timeIntervalSince1970] + 31536000.0) } writeToFile:stateFile atomically:YES];
            MSBDCrashReporterLoadPrefs();
            SpinMainRunLoop(0.6);
            gLockAsked = 0;
            [report writeToFile:[logsDir stringByAppendingPathComponent:@"SpringBoard-first.ips"] atomically:NO];
            for (int i = 0; i < 50 && !gLockAsked; i++) SpinMainRunLoop(0.1);   // (a busy Mac)
            Check(report.length > 0 && gLockAsked == 1, @"the mark is a year ahead: a new report gets its card all the same");
            Check([seen() containsObject:@"SpringBoard-first.ips"] && mark() <= [[NSDate date] timeIntervalSince1970] + 1.0, @"  ... and the mark kept is right again");
            NSString *late = [logsDir stringByAppendingPathComponent:@"SpringBoard-ahead.ips"], *aside = [workDir stringByAppendingPathComponent:@"a"];
            [report writeToFile:aside atomically:NO];   // (a report of the day still to come: the date is ahead again for a moment)
            [[NSFileManager defaultManager] setAttributes:@{ NSFileModificationDate: [NSDate dateWithTimeIntervalSinceNow:86400.0] } ofItemAtPath:aside error:nil];
            [[NSFileManager defaultManager] moveItemAtPath:aside toPath:late error:nil];
            SpinMainRunLoop(1.0);
            Check([seen() containsObject:@"SpringBoard-ahead.ips"] && mark() <= [[NSDate date] timeIntervalSince1970] + 1.0, @"a report dated tomorrow is read, and does not raise the mark");
            [report writeToFile:[logsDir stringByAppendingPathComponent:@"SpringBoard-next.ips"] atomically:NO];
            SpinMainRunLoop(1.0);
            Check([seen() containsObject:@"SpringBoard-next.ips"], @"  ... so the next report is seen");
            for (NSString *n in @[ @"SpringBoard-first.ips", @"SpringBoard-ahead.ips", @"SpringBoard-next.ips" ]) [[NSFileManager defaultManager] removeItemAtPath:[logsDir stringByAppendingPathComponent:n] error:nil];
            return gFails == 0 ? 0 : 1;
        }
        // (the state a run before left: everything written in the last two hours is unread)
        [@{ @"seenFiles": @[], @"watermark": @([[NSDate date] timeIntervalSince1970] - 7200.0) } writeToFile:[workDir stringByAppendingPathComponent:@"state.plist"] atomically:YES];

        // 1. Constructor deferral + MemoryMenu quit callback registration
        gTestInCtor = YES;
        MSBDCrashReporterLoadPrefs();
        Check(gRegisteredQuitFn == MSBDCrashReporterRecordUserQuit,
              @"MSBDCrashReporterLoadPrefs registers MSBDCrashReporterRecordUserQuit via MSBDMemorySetUserQuitCallback");
        Check(gSBManagerCallsWhileInCtor == 0,
              @"MSBDCrashReporterLoadPrefs defers SpringBoard/UIKit queries while MSBDIsInCtor() is YES");

        gTestInCtor = NO;
        SpinMainRunLoop(0.06);
        Check(gSBManagerCallsAfterCtor >= 1,
              @"deferred main-queue block runs DMCrashRefreshAppSnapshotOnMain after %ctor exits");

        // Invoke the wired callback directly to verify cross-TU linkage
        if (gRegisteredQuitFn) gRegisteredQuitFn(@"com.example.App", 777);

        // 2. Native-window crash guard refusal (!MSBDNativeMayOpen)
        NSString *ipsFixture = [fixturesDir stringByAppendingPathComponent:@"real-156-app-own-code.ips"];
        NSData *ipsData = [NSData dataWithContentsOfFile:ipsFixture];
        Check(ipsData.length > 0, @"loaded real-156-app-own-code.ips fixture");
        MSBDCrashSummary *sum = MSBDCrashReporterSummarizeData(ipsData, @"", nil);
        Check(sum != nil, @"summarized fixture for MSBDCrashReporterOpen");
        sum.canReopen = YES;
        if (!sum.bundleID.length) sum.bundleID = @"com.example.App";

        gShownWindows = [NSMutableArray array];
        gNativeMayOpenArgs = [NSMutableArray array];
        gTestNativeMayOpen = NO;
        MSBDCrashReporterOpen(sum, ipsFixture, ipsData);
        Check(gShownWindows.count == 0 && [gNativeMayOpenArgs containsObject:@"Crash Reporter"],
              @"MSBDCrashReporterOpen honors MSBDNativeMayOpen(@\"Crash Reporter\") == NO");

        // 3. Direct DMCrashReportWindow creation, layout, tabs, symbolication, and Reopen
        gTestNativeMayOpen = YES;
        MSBDCrashReporterOpen(sum, ipsFixture, ipsData);
        Check(gShownWindows.count == 1, @"MSBDCrashReporterOpen allocates and shows DMCrashReportWindow when allowed");
        DMNativeWindow *win = gShownWindows.firstObject;
        Check(win && [NSStringFromClass([win class]) isEqualToString:@"DMCrashReportWindow"],
              @"window class is DMCrashReportWindow : DMNativeWindow");
        Check(win && CGRectEqualToRect(win.frame, CGRectMake(287.0, 133.0, 620.0, 520.0)),
              @"DMCrashReportWindow centers 620x520 inside MSBDNativeDesktop()");
        Check(win && [win.appName isEqualToString:@"Crash Reporter"] && [win.title hasPrefix:@"Problem Report"],
              @"DMCrashReportWindow sets appName and Problem Report title");

        [win layoutSubviews];
        UITextView *tv = FindTextView(win);
        UISegmentedControl *tabs = FindSegmented(win);
        Check(tv != nil && tabs != nil && tabs.numberOfSegments == 3,
              @"DMCrashReportWindow builds 3-tab UISegmentedControl and UITextView");
        Check([tv.text containsString:sum.bundleID],
              @"Summary tab displays bundle ID and crash details");

        // Switch to Raw .ips tab (index 2)
        tabs.selectedSegmentIndex = 2;
        SEL tabSel = NSSelectorFromString(@"dm_tabChanged");
        if ([win respondsToSelector:tabSel]) ((void (*)(id, SEL))objc_msgSend)(win, tabSel);
        Check([tv.text containsString:@"usedImages"],
              @"Raw .ips tab populates sanitized raw .ips JSON");

        // Switch to Backtrace tab (index 1) and let async symbolication complete
        tabs.selectedSegmentIndex = 1;
        if ([win respondsToSelector:tabSel]) ((void (*)(id, SEL))objc_msgSend)(win, tabSel);
        SpinMainRunLoop(0.18);
        Check([tv.text containsString:@"Crashed Thread"] || [tv.text containsString:@"Last Exception Backtrace"],
              @"Backtrace tab finishes off-main-thread 3-tier symbolication");

        // Trigger Reopen action -> closes window and calls MSBDOpenApp
        gOpenedBundles = [NSMutableArray array];
        SEL reopenSel = NSSelectorFromString(@"dm_reopenApp");
        if ([win respondsToSelector:reopenSel]) ((void (*)(id, SEL))objc_msgSend)(win, reopenSel);
        Check(gShownWindows.count == 0 && [gOpenedBundles containsObject:sum.bundleID],
              @"Reopen button closes DMCrashReportWindow and calls MSBDOpenApp(bundleID)");

        // 4. Exported MSBDOpenLatestSpringBoardCrashReport()
        NSString *sbFixture = [fixturesDir stringByAppendingPathComponent:@"real-156-sb-unrec-selector.ips"];
        if (![[NSFileManager defaultManager] fileExistsAtPath:sbFixture]) sbFixture = ipsFixture;
        NSString *sbDest = [logsDir stringByAppendingPathComponent:@"SpringBoard-2026-12-05-120000.ips"];
        NSString *aside = [workDir stringByAppendingPathComponent:@"aside"];   // (three hours old: before the state's mark, so part 5 starts from that mark)
        [[NSFileManager defaultManager] copyItemAtPath:sbFixture toPath:aside error:nil];
        [[NSFileManager defaultManager] setAttributes:@{ NSFileModificationDate: [NSDate dateWithTimeIntervalSinceNow:-10800.0] } ofItemAtPath:aside error:nil];
        [[NSFileManager defaultManager] moveItemAtPath:aside toPath:sbDest error:nil];
        MSBDOpenLatestSpringBoardCrashReport();
        SpinMainRunLoop(0.08);
        Check(gShownWindows.count == 1 && [gShownWindows.firstObject.title hasPrefix:@"Problem Report"],
              @"exported MSBDOpenLatestSpringBoardCrashReport opens newest SpringBoard-*.ips");
        [gShownWindows.firstObject close];

        // 5. An old report is no news (1.9.4, 469): one written while nobody looked (Safe Mode, the tweak off) got its card hours later, with the next
        //     report of any app. A card comes only for a report of the last three minutes.
        NSString *sbReport = [fixturesDir stringByAppendingPathComponent:@"real-156-exception-ours.ips"];
        NSString *oldOne = [logsDir stringByAppendingPathComponent:@"SpringBoard-old.ips"], *newOne = [logsDir stringByAppendingPathComponent:@"SpringBoard-new.ips"];
        NSData *report = [NSData dataWithContentsOfFile:sbReport];
        SpinMainRunLoop(0.6);   // (part 4's file is through)
        gLockAsked = 0;
        [report writeToFile:[workDir stringByAppendingPathComponent:@"o"] atomically:NO];
        [[NSFileManager defaultManager] setAttributes:@{ NSFileModificationDate: [NSDate dateWithTimeIntervalSinceNow:-3600.0] } ofItemAtPath:[workDir stringByAppendingPathComponent:@"o"] error:nil];
        [[NSFileManager defaultManager] moveItemAtPath:[workDir stringByAppendingPathComponent:@"o"] toPath:oldOne error:nil];
        SpinMainRunLoop(1.0);
        Check(report.length > 0 && gLockAsked == 0, @"a report an hour old gets no card when the next look finds it unread");
        [report writeToFile:newOne atomically:NO];
        for (int i = 0; i < 50 && !gLockAsked; i++) SpinMainRunLoop(0.1);
        SpinMainRunLoop(0.3);
        Check(gLockAsked == 1, @"  ... a new one gets its card");
        NSArray *seen = [NSDictionary dictionaryWithContentsOfFile:[workDir stringByAppendingPathComponent:@"state.plist"]][@"seenFiles"];
        Check([seen containsObject:@"SpringBoard-old.ips"] && [seen containsObject:@"SpringBoard-new.ips"], @"  ... and both count as read");
        [[NSFileManager defaultManager] removeItemAtPath:oldOne error:nil];
        [[NSFileManager defaultManager] removeItemAtPath:newOne error:nil];

        // 6. 514b: no notice for a web app that dyld ended while its engine was still coming; every other end keeps its notice
        int (^asked)(NSString *, BOOL, unsigned) = ^int(NSString *bid, BOOL waits, unsigned domain) {   // (how often a notice was about to open)
            SBApplication *w = [SBApplication new]; w.testBundleID = bid; w.testDisplayName = @"Web App";
            gFrontApp = w; gTestWaits = waits;
            int before = gLockAsked;
            MSBDCrashReporterNoteAppExit(w, bid, nil, domain, 1, NO);
            SpinMainRunLoop(1.3);
            gTestWaits = NO; gFrontApp = sampleApp;
            return gLockAsked - before;
        };
        Check(asked(@"local.webapp.00000000000000a1", YES, kMSBDRBSDomainDyld) == 0, @"a web app ended by dyld while its engine is not there: no notice");
        Check(asked(@"local.webapp.00000000000000a1", NO, kMSBDRBSDomainDyld) > 0, @"the same web app right after it with its engine there: the notice as before (the first end was not counted)");
        Check(asked(@"local.webapp.00000000000000a3", YES, kMSBDRBSDomainCodesigning) > 0, @"another end while the engine is not there: the notice as before");
        Check(asked(@"com.example.other", YES, kMSBDRBSDomainDyld) > 0, @"another app ended by dyld: the notice as before");

        return gFails == 0 ? 0 : 1;
    }
}
