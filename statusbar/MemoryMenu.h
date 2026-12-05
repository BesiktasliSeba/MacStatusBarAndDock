// MemoryMenu.h -- Memory Monitor engine, optional Menu Bar item, Low-Memory Banner, Auto-Quit, and Jetsam History writer (1.8.9.2).
// Included into StatusBar.x after ActivityMonitor.h.
// Zero cost at rest:
//  - Menu Bar item, Low-Memory Banner, and Auto-Quit all default OFF.
//  - With all three OFF and Settings > Optimize Performance closed: 0 timers, 0 kernel pressure sources, 0 background polls.
//  - Opening Settings > Optimize Performance posts a 2 s lease on MSBD_MEM_REQ_NOTE; sampling stops automatically within 5 s of closing the page.

#import <UIKit/UIKit.h>
#include <notify.h>
#include "../common/MemoryMonitorModel.h"
#include "../common/AlertQueue.h"
#include "../common/SettingsRoot.h"

static const void *kMemMenuIconKey = &kMemMenuIconKey, *kMemMenuButtonKey = &kMemMenuButtonKey, *kMemMenuTextKey = &kMemMenuTextKey;
static const void *kMemMenuLabelKey = &kMemMenuLabelKey, *kMemMenuPillKey = &kMemMenuPillKey;

static BOOL gMemMenuBarOn = NO;
static NSString *gMemMenuBarStyle = @"dot_avail";
static BOOL gMemWarnOn = NO;
static BOOL gMemAutoQuitOn = NO;
static NSSet<NSString *> *gMemAllowlist = nil;

static dispatch_queue_t gMemSampleQueue = nil;
static dispatch_source_t gMemPressureSource = nil;
static NSTimer *gMemSampleTimer = nil;
static NSTimeInterval gMemSampleInterval = 0.0;
static BOOL gMemSampling = NO;
static BOOL gMemIPCReady = NO;

static MSBDMemDetailed gMemLastDetailed;
static BOOL gMemHaveDetailed = NO;
static NSArray<MSBDMemAppGroup *> *gMemTopGroups = nil;
static NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *gMemHistorySamples = nil;
static NSMutableDictionary<NSString *, NSNumber *> *gMemPeakByBundle = nil;
static NSMutableDictionary<NSString *, NSNumber *> *gMemPendingRelaunch = nil;
static NSArray<NSDictionary *> *gMemJetsamHistory = nil;

static __weak UIView *gMemPanel = nil;
static CFTimeInterval gMemLastWarnAt = -1e9;
static CFTimeInterval gMemLastAutoQuitAt = -1e9;
static UIWindow *gMemWarnWindow = nil;

static void (*gMemCrashUserQuitHook)(NSString *bundleID, int pid) = NULL;
static inline void DMCrashNoteUserQuit(NSString *bundleID, int pid) { if (gMemCrashUserQuitHook) gMemCrashUserQuitHook(bundleID, pid); }
static void DMOpenStatusBarSettings(uint32_t target);   // defined in StatusBar.x
static void DMMemMonScheduleFollow(void);
static void DMMemMonTriggerSample(BOOL writeSnapshot);
static void DMMemRelaunchBegin(NSString *bid, int pid);   // (Relaunch: a whole quit, then an open -- below, with DMMemMonNoteAppExit)
static void DMOpenMemMenu(UIButton *btn);

static BOOL DMMemMonSkipped(void) { return DMCtorSkip("memoryMenu"); }

static BOOL DMMemMonLeaseActive(void) {
    static int tok = NOTIFY_TOKEN_INVALID;
    if (tok == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_MEM_REQ_NOTE, &tok) != NOTIFY_STATUS_OK) tok = NOTIFY_TOKEN_INVALID;
    uint64_t ts = 0;
    if (tok != NOTIFY_TOKEN_INVALID) notify_get_state(tok, &ts);
    if (!ts) return NO;
    uint64_t now = (uint64_t)time(NULL);
    return (now >= ts && (now - ts) <= 5ULL) || (ts > now && (ts - now) <= 2ULL);
}

static NSString *DMMemFmtBytes(uint64_t bytes) {
    char buf[48];
    MSBDFormatBytes(bytes, buf, sizeof(buf));
    return [NSString stringWithUTF8String:buf];
}

static void DMOpenOptimizePerformanceSettings(void) {
    DMOpenStatusBarSettings(4);
}

// Resolves host app PID for WebKit / App Extension XPC helpers on gMemSampleQueue (cached per PID).
static int DMMemHostPidForHelper(int pid) {
    static NSMutableDictionary<NSNumber *, NSNumber *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSNumber *cached = cache[@(pid)];
    if (cached) return cached.intValue;
    int hostPid = 0;
    Class idClass = objc_getClass("RBSProcessIdentifier"), handleClass = objc_getClass("RBSProcessHandle");
    SEL withPid = NSSelectorFromString(@"identifierWithPid:"), forId = NSSelectorFromString(@"handleForIdentifier:error:"), pidSel = @selector(pid);
    if ([idClass respondsToSelector:withPid] && [handleClass respondsToSelector:forId]) {
        id ident = ((id (*)(id, SEL, int))objc_msgSend)(idClass, withPid, pid);
        id handle = ident ? ((id (*)(id, SEL, id, NSError **))objc_msgSend)(handleClass, forId, ident, NULL) : nil;
        id host = DMCall(handle, @"hostProcess");
        if (host && [host respondsToSelector:pidSel]) {
            int h = ((int (*)(id, SEL))objc_msgSend)(host, pidSel);
            if (h > 0 && h != pid) hostPid = h;
        }
    }
    if (cache.count >= 128) [cache removeAllObjects];
    cache[@(pid)] = @(hostPid);
    return hostPid;
}

// ---- Running SBApplication lookup (main thread) ----
static NSDictionary<NSNumber *, NSDictionary *> *DMMemRunningAppsByPid(NSSet<NSString *> **outVisible, NSSet<NSString *> **outAudioBids, NSSet<NSString *> **outDebugBids, BOOL *outInCall) {
    NSMutableDictionary<NSNumber *, NSDictionary *> *byPid = [NSMutableDictionary dictionary];
    NSMutableSet<NSString *> *vis = [NSMutableSet set];
    NSMutableSet<NSString *> *audio = [NSMutableSet set];
    NSMutableSet<NSString *> *dbg = [NSMutableSet set];
    NSString *frontBid = [DMFrontApp() bundleIdentifier];
    if (frontBid.length) [vis addObject:frontBid];
    for (NSString *wBid in DMLiveRunningBundleIDs()) {
        if (DMStageForBundle(wBid) != nil) [vis addObject:wBid];
    }
    for (UIWindow *zw in DMZetsuAllWindows()) {
        NSString *zb = DMZetsuWindowBundle(zw);
        if (zb.length && !zw.hidden) [vis addObject:zb];
    }

    SEL fgSel = NSSelectorFromString(@"isForeground");
    SEL recSel = NSSelectorFromString(@"isRecordingAudio");
    SEL dbgSel = NSSelectorFromString(@"isDebugging");
    id appCtrl = DMSBManager("SBApplicationController");
    NSArray *apps = [DMCall(appCtrl, @"runningApplications") isKindOfClass:[NSArray class]]
                  ? DMCall(appCtrl, @"runningApplications")
                  : ([DMCall(appCtrl, @"allApplications") isKindOfClass:[NSArray class]] ? DMCall(appCtrl, @"allApplications") : @[]);
    for (id app in apps) {
        NSString *bid = [DMCall(app, @"bundleIdentifier") isKindOfClass:[NSString class]] ? DMCall(app, @"bundleIdentifier") : nil;
        if (!bid.length) continue;
        id ps = DMCall(app, @"processState");
        int pid = [ps respondsToSelector:@selector(pid)] ? ((int (*)(id, SEL))objc_msgSend)(ps, @selector(pid)) : 0;
        if (pid <= 0) continue;
        NSString *disp = [DMCall(app, @"displayName") isKindOfClass:[NSString class]] ? DMCall(app, @"displayName") : bid;
        if ([ps respondsToSelector:fgSel] && ((BOOL (*)(id, SEL))objc_msgSend)(ps, fgSel)) [vis addObject:bid];
        if ([app respondsToSelector:recSel] && ((BOOL (*)(id, SEL))objc_msgSend)(app, recSel)) [audio addObject:bid];
        if ([ps respondsToSelector:dbgSel] && ((BOOL (*)(id, SEL))objc_msgSend)(ps, dbgSel)) [dbg addObject:bid];
        byPid[@(pid)] = @{ @"bundleID": bid, @"displayName": disp };
    }

    if (outVisible) *outVisible = vis;
    if (outAudioBids) {
        id media = DMSBManager("SBMediaController");
        id npApp = DMCall(media, @"nowPlayingApplication");
        NSString *ab = [DMCall(npApp, @"bundleIdentifier") isKindOfClass:[NSString class]] ? DMCall(npApp, @"bundleIdentifier") : nil;
        if (ab.length) [audio addObject:ab];
        *outAudioBids = audio;
    }
    if (outDebugBids) *outDebugBids = dbg;
    if (outInCall) {
        BOOL call = NO;
        Class tu = objc_getClass("TUCallCenter");
        id cc = [tu respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)(tu, @selector(sharedInstance)) : nil;
        if ([cc respondsToSelector:NSSelectorFromString(@"currentCallCount")]) {
            call = ((NSUInteger (*)(id, SEL))objc_msgSend)(cc, NSSelectorFromString(@"currentCallCount")) > 0;
        }
        *outInCall = call;
    }
    return byPid;
}

// ---- Low-Memory Banner & 5-Guard Auto-Quit ----
static void DMMemMonEvaluateAlertsOnMain(MSBDMemDetailed det, NSArray<MSBDMemAppGroup *> *groups,
                                         NSSet<NSString *> *visibleBids, NSSet<NSString *> *audioBids,
                                         NSSet<NSString *> *debugBids, BOOL inCall) {
    CFTimeInterval now = CACurrentMediaTime();

    // 1. 5-Guard Auto-Quit on Critical pressure (strictly opt-in allowlist, largest eligible app first).
    if (gMemAutoQuitOn && det.pressure == kMSBDMemPressureCritical && gMemAllowlist.count > 0) {
        MSBDMemAppGroup *picked = MSBDMemPickAutoQuitCandidate(groups, ^BOOL(MSBDMemAppGroup *g, MSBDAutoQuitContext *outCtx) {
            *outCtx = (MSBDAutoQuitContext){
                .autoQuitEnabled = true,
                .pressure = det.pressure,
                .inAllowlist = [gMemAllowlist containsObject:g.bundleID],
                .isForegroundOrVisible = [visibleBids containsObject:g.bundleID],
                .isPlayingAudio = [audioBids containsObject:g.bundleID],
                .isInCallOrVoIP = inCall,
                .isNavigating = false,
                .isDebugging = [debugBids containsObject:g.bundleID],
                .secondsSinceLastAutoQuit = now - gMemLastAutoQuitAt
            };
            return YES;
        });
        if (picked) {
            gMemLastAutoQuitAt = now;
            DMLog([NSString stringWithFormat:@"[memmon] auto-quit background allowed app %@ (%@) on Critical pressure", picked.bundleID, DMMemFmtBytes(picked.totalBytes)]);
            DMCrashNoteUserQuit(picked.bundleID, picked.rootPid);
            DMForceQuitBundle(picked.bundleID);
        }
    }

    // 2. Low-Memory Warning Banner (off by default, 60 s cooldown, respects AlertQueue).
    if (gMemWarnOn && det.pressure == kMSBDMemPressureCritical && (now - gMemLastWarnAt) >= 60.0) {
        if (!MSBDAlertLockedOrCovered() && !MSBDAlertBusy(gMemWarnWindow)) {
            gMemLastWarnAt = now;
            MSBDMemAppGroup *top = nil;
            for (MSBDMemAppGroup *g in groups) { if (g.canQuit) { top = g; break; } }
            NSString *msg = top
                ? [NSString stringWithFormat:@"Only %@ of %@ RAM is available. %@ is using %@.",
                   DMMemFmtBytes(det.available), DMMemFmtBytes(det.total), top.displayName, DMMemFmtBytes(top.totalBytes)]
                : [NSString stringWithFormat:@"Only %@ of %@ RAM is available.", DMMemFmtBytes(det.available), DMMemFmtBytes(det.total)];
            UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 8.0);
            gMemWarnWindow = w;
            UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Low Memory" message:msg preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"Dismiss" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) {
                w.hidden = YES; if (gMemWarnWindow == w) gMemWarnWindow = nil;
            }]];
            if (top.bundleID.length) {
                NSString *qBid = top.bundleID;
                int qPid = top.rootPid;
                [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Quit %@", top.displayName] style:UIAlertActionStyleDestructive handler:^(UIAlertAction *act) {
                    w.hidden = YES; if (gMemWarnWindow == w) gMemWarnWindow = nil;
                    DMCrashNoteUserQuit(qBid, qPid);
                    DMForceQuitBundle(qBid);
                }]];
            }
            [a addAction:[UIAlertAction actionWithTitle:@"Optimize Performance…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
                w.hidden = YES; if (gMemWarnWindow == w) gMemWarnWindow = nil;
                DMOpenOptimizePerformanceSettings();
            }]];
            [w.rootViewController presentViewController:a animated:YES completion:nil];
            MSBDAlertCloseOnLock(w, ^{ if (gMemWarnWindow == w) gMemWarnWindow = nil; });
        }
    }
}

// ---- Menu Bar Pill & Popover ----
@interface DMMemMenuPillView : UIView
@property (nonatomic, strong) UIView *dotView;
@property (nonatomic, strong) UILabel *textLabel;
@end
@implementation DMMemMenuPillView
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        _dotView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 7.0, 7.0)];
        _dotView.layer.cornerRadius = 3.5;
        [self addSubview:_dotView];
        _textLabel = [UILabel new];
        [self addSubview:_textLabel];
    }
    return self;
}
@end

// Custom popover row showing App Name, Memory, and inline Quit / Relaunch buttons.
@interface DMMemAppMenuRow : UIView
@property (nonatomic, strong) UILabel *nameLabel, *memLabel;
@property (nonatomic, strong) UIButton *quitButton, *relaunchButton;
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic) int rootPid;
@end
@implementation DMMemAppMenuRow
- (instancetype)initWithGroup:(MSBDMemAppGroup *)g {
    if ((self = [super initWithFrame:CGRectZero])) {
        _bundleID = [g.bundleID copy];
        _rootPid = g.rootPid;
        _nameLabel = [UILabel new];
        _nameLabel.font = [UIFont systemFontOfSize:DMMenuTextPt() weight:UIFontWeightRegular];
        _nameLabel.textColor = [UIColor labelColor];
        _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _nameLabel.text = g.isClimbing
            ? [NSString stringWithFormat:@"%@ (+%@)", g.displayName, DMMemFmtBytes(g.climbBytes)]
            : g.displayName;
        [self addSubview:_nameLabel];

        _memLabel = [UILabel new];
        _memLabel.font = [UIFont monospacedDigitSystemFontOfSize:MAX(11.0, DMMenuTextPt() - 1.0) weight:UIFontWeightMedium];
        _memLabel.textColor = g.isClimbing ? [UIColor systemOrangeColor] : [UIColor secondaryLabelColor];
        _memLabel.textAlignment = NSTextAlignmentRight;
        _memLabel.text = DMMemFmtBytes(g.totalBytes);
        [self addSubview:_memLabel];

        if (g.canQuit && g.bundleID.length) {
            _quitButton = [UIButton buttonWithType:UIButtonTypeSystem];
            [_quitButton setTitle:@"Quit" forState:UIControlStateNormal];
            _quitButton.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
            _quitButton.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.18];
            _quitButton.layer.cornerRadius = 9.0;
            [_quitButton addTarget:self action:@selector(dm_quit) forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:_quitButton];

            _relaunchButton = [UIButton buttonWithType:UIButtonTypeSystem];
            [_relaunchButton setTitle:@"Relaunch" forState:UIControlStateNormal];
            _relaunchButton.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
            _relaunchButton.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.18];
            _relaunchButton.layer.cornerRadius = 9.0;
            [_relaunchButton addTarget:self action:@selector(dm_relaunch) forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:_relaunchButton];
        }
    }
    return self;
}
- (CGFloat)dmRowHeight { return MSBDMenuRowScaled(DMMenuSize(), 30.0); }
- (void)dm_quit {
    NSString *bid = _bundleID; int pid = _rootPid;
    DMCloseOverlay();
    if (bid.length) {
        DMCrashNoteUserQuit(bid, pid);
        DMForceQuitBundle(bid);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(YES); });
    }
}
- (void)dm_relaunch {
    NSString *bid = _bundleID; int pid = _rootPid;
    DMCloseOverlay();
    DMMemRelaunchBegin(bid, pid);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat h = self.bounds.size.height, right = self.bounds.size.width - 12.0;
    if (_relaunchButton) {
        _relaunchButton.frame = CGRectMake(right - 62.0, (h - 20.0) / 2.0, 62.0, 20.0);
        right -= 66.0;
    }
    if (_quitButton) {
        _quitButton.frame = CGRectMake(right - 40.0, (h - 20.0) / 2.0, 40.0, 20.0);
        right -= 44.0;
    }
    _memLabel.frame = CGRectMake(right - 68.0, 0, 68.0, h);
    _nameLabel.frame = CGRectMake(14.0, 0, MAX(40.0, right - 74.0 - 14.0), h);
}
@end

static void DMMemMonRefreshAllBars(void) {
    for (UIView *fg in gCopies.allObjects) {
        if (objc_getAssociatedObject(fg, kMemMenuIconKey) || gMemMenuBarOn) [fg setNeedsLayout];
    }
}

static CGSize DMMemApplyPillState(DMMemMenuPillView *pill, UIFont *timeFont, CGFloat k) {
    MSBDMemDetailed d = gMemLastDetailed;
    if (!gMemHaveDetailed) MSBDMemDetailedNow(&d);
    UIColor *dotColor = [UIColor systemGreenColor];
    if (d.pressure == kMSBDMemPressureWarn) dotColor = [UIColor systemYellowColor];
    else if (d.pressure == kMSBDMemPressureCritical) dotColor = [UIColor systemRedColor];
    pill.dotView.backgroundColor = dotColor;

    CGFloat dotD = round(7.0 * k);
    pill.dotView.layer.cornerRadius = dotD / 2.0;

    BOOL dotOnly = [gMemMenuBarStyle isEqualToString:@"dot"];
    if (dotOnly || d.total == 0) {
        pill.textLabel.hidden = YES;
        pill.dotView.frame = CGRectMake(0, 0, dotD, dotD);
        return CGSizeMake(dotD, dotD);
    }

    uint64_t val = [gMemMenuBarStyle isEqualToString:@"dot_used"] ? d.used : d.available;
    pill.textLabel.hidden = NO;
    pill.textLabel.font = [UIFont monospacedDigitSystemFontOfSize:MAX(10.5, timeFont.pointSize - 0.5) weight:UIFontWeightMedium];
    if (!pill.textLabel.textColor) pill.textLabel.textColor = gStatusTextColor ?: [UIColor whiteColor];
    pill.textLabel.text = DMMemFmtBytes(val);
    [pill.textLabel sizeToFit];
    CGSize ts = pill.textLabel.bounds.size;
    CGFloat gap = round(4.0 * k);
    CGFloat h = MAX(dotD, ceil(ts.height));
    pill.dotView.frame = CGRectMake(0, round((h - dotD) / 2.0), dotD, dotD);
    pill.textLabel.frame = CGRectMake(dotD + gap, round((h - ts.height) / 2.0), ceil(ts.width), ceil(ts.height));
    return CGSizeMake(dotD + gap + ceil(ts.width), h);
}

static CGFloat DMMemMonLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, UIFont *timeFont, CGFloat k) {
    DMMemMenuPillView *pill = objc_getAssociatedObject(fg, kMemMenuIconKey);
    UIButton *btn = objc_getAssociatedObject(fg, kMemMenuButtonKey);
    BOOL show = gMemMenuBarOn && !DMMemMonSkipped() && left < CGFLOAT_MAX;
    if (!show) {
        if (pill) pill.hidden = YES;
        if (btn) btn.hidden = YES;
        return left;
    }
    if (!pill) {
        pill = [[DMMemMenuPillView alloc] initWithFrame:CGRectZero];
        [fg addSubview:pill];
        objc_setAssociatedObject(fg, kMemMenuIconKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(fg, kMemMenuTextKey, pill.textLabel, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMAXButton *mb = [DMAXButton buttonWithType:UIButtonTypeCustom];
        mb.pointerInteractionEnabled = DMButtonPointerEffects();
        mb.accessibilityLabel = @"Memory Monitor";
        mb.axValue = ^NSString *{
            MSBDMemDetailed d = gMemLastDetailed;
            if (!gMemHaveDetailed) MSBDMemDetailedNow(&d);
            return [NSString stringWithFormat:@"%s, %@ available", MSBDMemPressureLabel(d.pressure), DMMemFmtBytes(d.available)];
        };
        mb.accessibilityHint = @"Opens the Memory Monitor menu.";
        __weak UIButton *weakBtn = mb;
        [mb addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakBtn) DMOpenMemMenu(weakBtn); }] forControlEvents:UIControlEventTouchUpInside];
        btn = mb;
        [fg addSubview:btn];
        objc_setAssociatedObject(fg, kMemMenuButtonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGSize sz = DMMemApplyPillState(pill, timeFont ?: [UIFont systemFontOfSize:12.0], k);
    CGFloat w = ceil(sz.width), h = ceil(sz.height);
    left -= 8.0 * k + w;
    BOOL rtl = DMBarRTL(fg);
    pill.frame = DMBarRect(fg, rtl, CGRectMake(left, round(midY - h / 2.0), w, h));
    btn.frame = DMBarRect(fg, rtl, CGRectMake(left - 5.0 * k, 0, w + 10.0 * k, DMBarCopyHeight(fg)));
    pill.hidden = btn.hidden = NO;
    [fg bringSubviewToFront:pill];
    [fg bringSubviewToFront:btn];
    return left;
}

static NSArray *DMMemMenuItems(void) {
    MSBDMemDetailed d = gMemLastDetailed;
    if (!gMemHaveDetailed) MSBDMemDetailedNow(&d);
    NSMutableArray *items = [NSMutableArray array];
    NSString *head = [NSString stringWithFormat:@"Memory Pressure: %s (%@ available)",
                      MSBDMemPressureLabel(d.pressure), DMMemFmtBytes(d.available)];
    [items addObject:[[DMRow alloc] initWithTitle:head enabled:NO handler:nil]];
    NSString *sub = [NSString stringWithFormat:@"App %@ · Wired %@ · Compressed %@",
                     DMMemFmtBytes(d.appBytes), DMMemFmtBytes(d.wired), DMMemFmtBytes(d.compressed)];
    DMRow *subRow = [[DMRow alloc] initWithTitle:sub enabled:NO handler:nil];
    subRow.label.font = [UIFont monospacedDigitSystemFontOfSize:MAX(11.0, DMMenuTextPt() - 1.5) weight:UIFontWeightRegular];
    [items addObject:subRow];

    [items addObject:[NSNull null]];
    [items addObject:[[DMWiFiHeaderRow alloc] initWithTitle:@"Using Significant Memory"]];
    NSUInteger count = MIN((NSUInteger)6, gMemTopGroups.count);
    if (count == 0) {
        [items addObject:[[DMRow alloc] initWithTitle:@"Sampling running apps…" enabled:NO handler:nil]];
    } else {
        for (NSUInteger i = 0; i < count; i++) {
            [items addObject:[[DMMemAppMenuRow alloc] initWithGroup:gMemTopGroups[i]]];
        }
    }

    [items addObject:[NSNull null]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Open Activity Monitor…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMActivityMonitorOpen(); })]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Optimize Performance…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMOpenOptimizePerformanceSettings(); })]];
    return items;
}

static void DMOpenMemMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DM_FEATURE_MARK("memory-menu");
    DMMemMonTriggerSample(NO);
    NSArray *items = DMMemMenuItems();
    DMPresentMenu(btn, kMemMenuLabelKey, kMemMenuPillKey, items);
    UIView *panel = gOverlay.subviews.lastObject;
    if (gOverlay && panel) {
        gMemPanel = panel;
        DMMemMonScheduleFollow();
    }
}

// ---- Background Sampler ----
static void DMMemMonTriggerSample(BOOL forceWriteSnapshot) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(forceWriteSnapshot); });
        return;
    }
    if (gDMInCtor || gMemSampling) return;
    gMemSampling = YES;
    if (!gMemSampleQueue) {
        gMemSampleQueue = dispatch_queue_create("com.besiktasliseba.msbd.memmon", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    }

    NSSet<NSString *> *vis = nil;
    NSSet<NSString *> *audioBids = nil;
    NSSet<NSString *> *debugBids = nil;
    BOOL inCall = NO;
    NSDictionary<NSNumber *, NSDictionary *> *appMap = DMMemRunningAppsByPid(&vis, &audioBids, &debugBids, &inCall);
    BOOL wantFile = forceWriteSnapshot || DMMemMonLeaseActive();

    dispatch_async(gMemSampleQueue, ^{
        @autoreleasepool {
            MSBDMemDetailed det;
            memset(&det, 0, sizeof(det));
            BOOL ok = MSBDMemDetailedNow(&det);
            NSArray<DMProcInfo *> *rawProcs = DMProcListSnapshot();
            NSMutableArray<MSBDMemProcEntry *> *entries = [NSMutableArray arrayWithCapacity:rawProcs.count];
            NSMutableSet<NSString *> *tracedBids = [NSMutableSet set];
            for (DMProcInfo *p in rawProcs) {
                MSBDMemProcEntry *e = [MSBDMemProcEntry new];
                e.pid = p.pid;
                e.ppid = p.ppid;
                e.footprintBytes = p.footprint > 0 ? p.footprint : p.resident;
                e.name = p.name;
                NSDictionary *appInfo = appMap[@(p.pid)];
                if (appInfo) {
                    e.bundleID = appInfo[@"bundleID"];
                    e.displayName = appInfo[@"displayName"];
                    if (p.isTraced && e.bundleID.length) [tracedBids addObject:e.bundleID];
                }
                e.isSystemCore = [p.name isEqualToString:@"SpringBoard"] || [p.name isEqualToString:@"backboardd"] || [p.name isEqualToString:@"launchd"];
                e.jetsamCoalitionID = MSBDMemReadJetsamCoalitionID(p.pid);
                if (!e.bundleID.length && !e.isSystemCore && p.uid >= 500) {
                    e.hostPid = DMMemHostPidForHelper(p.pid);
                }
                [entries addObject:e];
            }
            NSArray<MSBDMemAppGroup *> *groups = MSBDMemBuildGroups(entries);
            NSSet<NSString *> *tracedSnap = [tracedBids copy];

            dispatch_async(dispatch_get_main_queue(), ^{
                gMemSampling = NO;
                if (!gMemHistorySamples) gMemHistorySamples = [NSMutableDictionary dictionary];
                if (!gMemPeakByBundle) gMemPeakByBundle = [NSMutableDictionary dictionary];

                NSMutableSet<NSString *> *seenBids = [NSMutableSet set];
                for (MSBDMemAppGroup *g in groups) {
                    if (!g.bundleID.length) continue;
                    [seenBids addObject:g.bundleID];
                    uint64_t prevPeak = [gMemPeakByBundle[g.bundleID] unsignedLongLongValue];
                    if (g.totalBytes > prevPeak) gMemPeakByBundle[g.bundleID] = @(g.totalBytes);

                    NSMutableArray<NSNumber *> *ring = gMemHistorySamples[g.bundleID];
                    if (!ring) { ring = [NSMutableArray arrayWithCapacity:6]; gMemHistorySamples[g.bundleID] = ring; }
                    [ring addObject:@(g.totalBytes)];
                    if (ring.count > 6) [ring removeObjectAtIndex:0];
                    if (ring.count >= 4) {
                        uint64_t cbuf[6] = {0};
                        NSUInteger rc = MIN((NSUInteger)6, ring.count);
                        for (NSUInteger k = 0; k < rc; k++) cbuf[k] = [ring[k] unsignedLongLongValue];
                        uint64_t delta = 0;
                        g.isClimbing = MSBDMemCheckClimb(cbuf, rc, &delta);
                        g.climbBytes = delta;
                    }
                }
                for (NSString *oldBid in [gMemHistorySamples.allKeys copy]) {
                    if (![seenBids containsObject:oldBid]) [gMemHistorySamples removeObjectForKey:oldBid];
                }

                if (ok) { gMemLastDetailed = det; gMemHaveDetailed = YES; }
                gMemTopGroups = groups;
                DMMemMonRefreshAllBars();

                if (wantFile) {
                    NSMutableArray *appDicts = [NSMutableArray arrayWithCapacity:MIN((NSUInteger)10, groups.count)];
                    for (NSUInteger i = 0; i < MIN((NSUInteger)10, groups.count); i++) {
                        MSBDMemAppGroup *g = groups[i];
                        [appDicts addObject:@{
                            @"bundleID": g.bundleID ?: @"",
                            @"displayName": g.displayName ?: @"App",
                            @"rootPid": @(g.rootPid),
                            @"procCount": @(g.procCount),
                            @"totalBytes": @(g.totalBytes),
                            @"canQuit": @(g.canQuit),
                            @"isClimbing": @(g.isClimbing),
                            @"climbBytes": @(g.climbBytes)
                        }];
                    }
                    NSDictionary *snap = @{
                        @"timestamp": @([[NSDate date] timeIntervalSince1970]),
                        @"total": @(det.total),
                        @"used": @(det.used),
                        @"available": @(det.available),
                        @"appBytes": @(det.appBytes),
                        @"wired": @(det.wired),
                        @"compressed": @(det.compressed),
                        @"pressure": @((int)det.pressure),
                        @"apps": appDicts
                    };
                    dispatch_async(gMemSampleQueue, ^{
                        [[NSFileManager defaultManager] createDirectoryAtPath:@MSBD_MEM_CACHE_DIR withIntermediateDirectories:YES attributes:nil error:nil];
                        [snap writeToFile:@MSBD_MEM_SNAP_PATH atomically:YES];
                        notify_post(MSBD_MEM_SNAP_NOTE);
                    });
                }

                NSSet<NSString *> *mergedDebug = tracedSnap.count ? [(debugBids ?: [NSSet set]) setByAddingObjectsFromSet:tracedSnap] : debugBids;
                if (ok) DMMemMonEvaluateAlertsOnMain(det, groups, vis, audioBids, mergedDebug, inCall);
                DMMemMonScheduleFollow();
            });
        }
    });
}

// ---- Timer & Kernel Pressure Lifecycle (Zero at Rest) ----
static void DMMemMonScheduleFollow(void) {
    if (gDMInCtor) return;
    BOOL skipped = DMMemMonSkipped();
    BOOL lease = !skipped && DMMemMonLeaseActive();
    BOOL panelOpen = !skipped && (gMemPanel != nil && gMemPanel.window != nil);
    BOOL wantPressure = !skipped && (gMemMenuBarOn || gMemWarnOn || gMemAutoQuitOn);

    if (wantPressure && !gMemPressureSource) {
        dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
                                                       DISPATCH_MEMORYPRESSURE_NORMAL | DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL,
                                                       dispatch_get_main_queue());
        if (src) {
            dispatch_source_set_event_handler(src, ^{ DMMemMonTriggerSample(NO); });
            dispatch_resume(src);
            gMemPressureSource = src;
        }
    } else if (!wantPressure && gMemPressureSource) {
        dispatch_source_cancel(gMemPressureSource);
        gMemPressureSource = nil;
    }

    NSTimeInterval wantInterval = 0.0;
    if (lease || panelOpen) wantInterval = 2.0;
    else if (!skipped && gMemMenuBarOn) wantInterval = 5.0;

    if (wantInterval <= 0.0) {
        if (gMemSampleTimer) { [gMemSampleTimer invalidate]; gMemSampleTimer = nil; }
        gMemSampleInterval = 0.0;
        return;
    }
    if (!gMemSampleTimer || fabs(gMemSampleInterval - wantInterval) > 0.1) {
        [gMemSampleTimer invalidate];
        gMemSampleInterval = wantInterval;
        gMemSampleTimer = [NSTimer timerWithTimeInterval:wantInterval repeats:YES block:^(NSTimer *t) {
            if (!DMMemMonLeaseActive() && !(gMemPanel && gMemPanel.window) && !gMemMenuBarOn) {
                DMMemMonScheduleFollow();
                return;
            }
            DMMemMonTriggerSample(NO);
        }];
        gMemSampleTimer.tolerance = wantInterval * 0.2;
        [[NSRunLoop mainRunLoop] addTimer:gMemSampleTimer forMode:NSRunLoopCommonModes];
        DMGateTimer(gMemSampleTimer);
    }
}

static void DMMemMonHandleActionFile(void) {
    NSDictionary *act = [NSDictionary dictionaryWithContentsOfFile:@MSBD_MEM_ACTION_PATH];
    unlink(MSBD_MEM_ACTION_PATH);
    if (![act isKindOfClass:[NSDictionary class]]) return;
    NSString *cmd = act[@"cmd"];
    NSString *bid = act[@"bundleID"];
    if ([cmd isEqualToString:@"quit"] && bid.length) {
        DMCrashNoteUserQuit(bid, 0);
        DMForceQuitBundle(bid);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(YES); });
    } else if ([cmd isEqualToString:@"relaunch"] && bid.length) {
        DMMemRelaunchBegin(bid, 0);
    } else if ([cmd isEqualToString:@"openActivityMonitor"]) {
        DMActivityMonitorOpen();
    } else if ([cmd isEqualToString:@"clearJetsamHistory"]) {
        gMemJetsamHistory = @[];
        unlink(MSBD_JETSAM_HISTORY_PATH);
        notify_post(MSBD_MEM_SNAP_NOTE);
    }
}

static void DMMemMonEnsureIPC(void) {
    if (gMemIPCReady || gDMInCtor) return;
    gMemIPCReady = YES;
    static int reqTok = NOTIFY_TOKEN_INVALID, actTok = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(MSBD_MEM_REQ_NOTE, &reqTok, dispatch_get_main_queue(), ^(int t) {
        DMMemMonScheduleFollow();
        if (DMMemMonLeaseActive()) DMMemMonTriggerSample(YES);
    });
    notify_register_dispatch(MSBD_MEM_ACTION_NOTE, &actTok, dispatch_get_main_queue(), ^(int t) {
        DMMemMonHandleActionFile();
    });
}

static void DMMemMonLoadPrefs(void) {
    BOOL menuOn = NO, warnOn = NO, autoQuitOn = NO;
    NSString *style = @"dot_avail";
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_MENU_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) menuOn = CFBooleanGetValue(v); CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_STYLE_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFStringGetTypeID()) style = [(__bridge NSString *)v copy]; CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_WARN_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) warnOn = CFBooleanGetValue(v); CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_AUTOQUIT_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) autoQuitOn = CFBooleanGetValue(v); CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_ALLOW_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSMutableSet<NSString *> *allow = [NSMutableSet set];
    if (v && CFGetTypeID(v) == CFArrayGetTypeID()) {
        for (id item in (__bridge NSArray *)v) if ([item isKindOfClass:[NSString class]]) [allow addObject:item];
    }
    if (v) CFRelease(v);

    BOOL changed = (menuOn != gMemMenuBarOn) || ![style isEqualToString:gMemMenuBarStyle] || (warnOn != gMemWarnOn) || (autoQuitOn != gMemAutoQuitOn);
    gMemMenuBarOn = menuOn;
    gMemMenuBarStyle = style ?: @"dot_avail";
    gMemWarnOn = warnOn;
    gMemAutoQuitOn = autoQuitOn;
    gMemAllowlist = allow;

    if (gDMInCtor) {
        dispatch_async(dispatch_get_main_queue(), ^{
            DMMemMonEnsureIPC();
            DMMemMonScheduleFollow();
            if (gMemMenuBarOn) DMMemMonTriggerSample(NO);
        });
        return;
    }
    DMMemMonEnsureIPC();
    DMMemMonScheduleFollow();
    if (changed) {
        DMMemMonRefreshAllBars();
        if (gMemMenuBarOn) DMMemMonTriggerSample(NO);
    }
}

// Relaunch (the Memory menu's row, Optimize Performance's page) is a whole quit, then an open, in that order (QuitPurge.h MSBDRelaunchNextStep):
// the app is opened again only when its process has ended AND its window engine has no window of it any more. It was opened 0.18 s after the
// process ended, whatever was left of the quit: the force quit's second switcher removal (0.6 s after the kill) then took the new instance's scene
// away -- the relaunched app quit again with the other window of its stage (Stage Manager, iPadOS 18.5), and with Aerial 5 SpringBoard aborted
// when Aerial let go of the new window's scene host (iPadOS 15.6.1). The removal is now the quit instance's own (StatusBar.x
// DMQuitActsOn; DMOpenApp ends the quit, DMQuitOpenedAgain), and the open waits for the old window: seen gone by the window watcher's
// tick (DMMemRelaunchTick, nothing to do unless a relaunch waits), not after a time.
static NSMutableDictionary<NSString *, NSNumber *> *gMemRelaunchWaiting = nil;   // app -> since when its relaunch waits for its old window to go
static BOOL DMMemEngineWindowLeft(NSString *bid) {   // a window of the app still in its engine's list: closing or not, on any desktop
    for (UIView *st in DMAerialStagesAll()) if ([DMStageBundle(st) isEqualToString:bid]) return YES;
    return NO;
}
// exitSeen: SpringBoard's exit callback for the app came (the process has ended, whatever its record still says); NO: asked now.
static void DMMemRelaunchStep(NSString *bid, BOOL exitSeen) {
    if (!bid.length) return;
    NSNumber *since = gMemRelaunchWaiting[bid];
    if (since && CACurrentMediaTime() - since.doubleValue > 10.0) {   // (a window that never went, or a watcher that slept: given up, the app stays quit)
        [gMemRelaunchWaiting removeObjectForKey:bid];
        DMLog([NSString stringWithFormat:@"[memory] relaunch of %@: its old window had not gone after 10 s: not opened again", bid]);
        return;
    }
    MSBDRelaunchStep step = MSBDRelaunchNextStep(exitSeen || DMAppPid(bid) == 0, DMMemEngineWindowLeft(bid));
    if (step == MSBDRelaunchWaitsForExit) {   // (no exit seen and still running -- its quit was refused or put off: nothing is opened over it)
        [gMemRelaunchWaiting removeObjectForKey:bid];
        DMLog([NSString stringWithFormat:@"[memory] relaunch of %@: the app has not ended: left as it is", bid]);
        return;
    }
    if (step == MSBDRelaunchWaitsForWindow) {
        if (!gMemRelaunchWaiting) gMemRelaunchWaiting = [NSMutableDictionary dictionary];
        if (!since) {
            gMemRelaunchWaiting[bid] = @(CACurrentMediaTime());
            DMLog([NSString stringWithFormat:@"[memory] relaunch of %@: its process has ended, its old window is still closing: opened once that has gone", bid]);
        }
        return;
    }
    [gMemRelaunchWaiting removeObjectForKey:bid];
    DMLog([NSString stringWithFormat:@"[memory] relaunch of %@: its quit is over (process ended, no window of it left): opened again", bid]);
    DMOpenApp(bid);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(YES); });
}
static void DMMemRelaunchTick(void) {   // (the window watcher's tick, StatusBar.x DMSyncWindowsForLibraryBody)
    if (!gMemRelaunchWaiting.count) return;
    for (NSString *b in gMemRelaunchWaiting.allKeys) DMMemRelaunchStep(b, YES);   // (they wait here only after their process ended)
}
static void DMMemRelaunchBegin(NSString *bid, int pid) {
    if (!bid.length) return;
    if (!gMemPendingRelaunch) gMemPendingRelaunch = [NSMutableDictionary dictionary];
    gMemPendingRelaunch[bid] = @(CACurrentMediaTime());
    DMCrashNoteUserQuit(bid, pid);
    DMForceQuitBundle(bid);
    // (no exit was seen -- the app was not running, or its quit was refused or put off: the same ordered step decides)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gMemPendingRelaunch[bid]) {
            [gMemPendingRelaunch removeObjectForKey:bid];
            DMMemRelaunchStep(bid, NO);
        }
    });
}

// Called from DMSharedAppDidExit in SwitcherExitKind.
static void DMMemMonNoteAppExit(SBApplication *app, NSString *bid, unsigned domain, unsigned long long code, BOOL wasVoluntaryQuit) {
    if (!bid.length) return;
    // Complete pending Relaunch once the old process has exited cleanly!
    if (gMemPendingRelaunch[bid]) {
        [gMemPendingRelaunch removeObjectForKey:bid];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMemRelaunchStep(bid, YES); });
        return;
    }
    BOOL wasUserOpened = [gAppsInFrontSinceStart containsObject:bid];
    NSString *reason = MSBDJetsamReasonString(domain, code, wasVoluntaryQuit, wasUserOpened);
    if (!reason) return;
    NSString *appName = [DMCall(app, @"displayName") isKindOfClass:[NSString class]] ? DMCall(app, @"displayName") : bid;
    uint64_t peak = [gMemPeakByBundle[bid] unsignedLongLongValue];
    [gMemPeakByBundle removeObjectForKey:bid];

    if (!gMemJetsamHistory) {
        NSArray *disk = [NSArray arrayWithContentsOfFile:@MSBD_JETSAM_HISTORY_PATH];
        gMemJetsamHistory = [disk isKindOfClass:[NSArray class]] ? disk : @[];
    }
    gMemJetsamHistory = MSBDJetsamAppendHistory(gMemJetsamHistory, bid, appName, domain, code, wasVoluntaryQuit, wasUserOpened, peak, [[NSDate date] timeIntervalSince1970]);
    NSArray *toSave = [gMemJetsamHistory copy];
    if (!gMemSampleQueue) {
        gMemSampleQueue = dispatch_queue_create("com.besiktasliseba.msbd.memmon", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    }
    dispatch_async(gMemSampleQueue, ^{
        [[NSFileManager defaultManager] createDirectoryAtPath:@MSBD_MEM_CACHE_DIR withIntermediateDirectories:YES attributes:nil error:nil];
        [toSave writeToFile:@MSBD_JETSAM_HISTORY_PATH atomically:YES];
        if (DMMemMonLeaseActive()) notify_post(MSBD_MEM_SNAP_NOTE);
    });
}
