// Ext15Records.h -- the display's windows come back as they stood (part of statusbar/Ext15Desktop.m: included by that file only, after everything it
// uses): after a new resolution or desktop size, when the display is connected again, and after a respring. common/TVWindowRecords.h has the list.
BOOL gRestoringWindowsFlag(void), gWindowSaveOnFlag(void);   // (MSBDWindowState.x: the iPad's own windows are coming back / that is over)
static NSArray<NSDictionary *> *XTVRecords(void) {   // (an app's own TV scene is not in it: the 1 s watch finds that one again)
    NSMutableArray<NSDictionary *> *list = [NSMutableArray array];
    for (NSString *b in XTVKeysBackToFront()) {
        MSBExt15TVApp *a = gTVApps[b];
        if (a.external || a.leaving || !a.box) continue;
        BOOL green = a.fullScreen && !CGRectIsEmpty(a.unzoomedBox);
        CGSize s = a.box.bounds.size; CGPoint c = a.box.center;   // (not its frame: a window on its way into the Dock, or in the Mac Switcher, is scaled)
        CGRect at = green ? a.unzoomedBox : CGRectMake(c.x - s.width / 2, c.y - s.height / 2, s.width, s.height), f = CGRectNull;
        if ((a.fullScreen && !green) || !XTVFrameFractions(at, XTVDesk(), &f)) f = CGRectNull;
        [list addObject:MSBDTVRecordOnDesk(MSBDTVRecord(b, f, (int)round(gTVRoot.bounds.size.width / XTVScale()), a.minimized || (a.box.hidden && a.desk == gTVDesks.now), green, [b isEqualToString:gTVActiveBundle]), a.desk)];
    }
    return list;
}
// ---- the stored list: what a respring finds ----
static void XTVRecordsWrite(NSArray<NSDictionary *> *list) {
    static NSArray *last; static BOOL known;
    if (known && (list.count ? [list isEqualToArray:last] : !last.count)) return;
    known = YES; last = [list copy];
    CFPreferencesSetValue(CFSTR(MSBD_TV_OPEN_KEY), list.count ? (__bridge CFArrayRef)last : NULL, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static void XTVRecordsNote(void) {   // (once a second while the desktop is in sight, written when it changed; not while windows are on their way)
    if (gTVComing.count || gTVReopen || gFollowingMode || gTVPendingBack.count) return;
    XTVRecordsWrite(XTVRecords());
}
// ---- putting back ----
// Apps a rebuild took off the display and has not put back yet: nothing shows them in between, their iPad windows stay hidden (they came out of the
// iPad's Dock and went back in 0.8 s later at every change of the resolution). One that does not get back after all -- the display unplugged in that
// moment, no desktop built -- goes to the iPad here, so no window is lost.
static void XTVBetweenHome(NSString *why) {
    NSDictionary<NSString *, NSNumber *> *list = gTVBetween; gTVBetween = nil;
    for (NSString *b in list) {
        if (gTVApps[b]) continue;
        XL(@"[ext15] %@ is not back on the TV: to the iPad (%@)", b, why);
        if (MSBExt15HasIPadWindow(b)) MSBExt15StageMinimize(b, NO); else XTVOpenOnIPad(b, why);
    }
}
static void XTVRecordPlace(NSDictionary *r) {   // (its place is the app's remembered one: XTVAdd reads it, and converts it for a desktop of another size)
    CGRect f = MSBDTVRecordFrame(r);
    if (CGRectIsNull(f) || !XTVFrameFractions(f, CGSizeMake(1, 1), NULL)) return;
    XTVLoadFrames();
    gTVRememberedFrames[r[@"bundle"]] = [NSValue valueWithCGRect:f];
    if ([r[@"points"] intValue] > 0) gTVRememberedPoints[r[@"bundle"]] = r[@"points"];
}
static void XTVArrived(NSString *bundle) {   // (from XTVAdd: a window that was on its way back is there; as it stood, before it is seen)
    MSBExt15TVApp *a = gTVApps[bundle]; NSDictionary *r = gTVComing[bundle];
    a.desk = r ? MSBDTVDeskIn(MSBDTVRecordDesk(r), gTVDesks.count) : gTVDesks.now;
    if (!a || !r) return;
    if ([r[@"full"] boolValue] && !a.fullScreen && !a.external) {
        a.unzoomedBox = CGRectMake(a.box.center.x - a.box.bounds.size.width / 2, a.box.center.y - a.box.bounds.size.height / 2, a.box.bounds.size.width, a.box.bounds.size.height);
        a.fullScreen = YES; XTVFullScreenChrome(a, YES); XTVSetBoxFrame(a, gTVRoot.bounds);
    }
    if ([r[@"dock"] boolValue]) { a.minimized = YES; a.box.hidden = YES; }   // (in the Dock again, with no flight)
    if (a.desk != gTVDesks.now) a.box.hidden = YES;   // (on a desktop that is not shown: the 1 s look puts its app to rest)
}
static void XTVSettled(NSArray<NSDictionary *> *list) {   // (all are there, or the time is up: their order, and the active one)
    gTVComing = nil;
    if (!gTVWindow) return;
    BOOL chosen = gTVActiveBundle && gTVApps[gTVActiveBundle];   // (a window clicked meanwhile stays in front)
    NSString *front = nil;
    for (NSDictionary *r in list) {
        MSBExt15TVApp *a = gTVApps[r[@"bundle"]];
        if (!a || a.box.hidden) continue;
        if (!chosen) XBoxToFront(a.box);
        if (r[@"active"]) front = r[@"bundle"];
    }
    if (!chosen && front) {   // (the keyboard goes with it when the person is at the display)
        gTVActiveBundle = front;
        if (gOnTV) XFocusScene(gTVApps[front].scene, @"MSBExt15TVBack");
    }
    XUpdateChrome(); XRefreshDock(); XRelayoutTVBar();
    XTVBetweenHome(@"it could not be put back on the TV");
}
static void XTVComing(NSArray<NSDictionary *> *list) {
    if (gTVActiveBundle && !gTVApps[gTVActiveBundle]) gTVActiveBundle = nil;
    gTVComing = [NSMutableDictionary dictionary];
    for (NSDictionary *r in list) if (!gTVApps[r[@"bundle"]]) { gTVComing[r[@"bundle"]] = r; XTVRecordPlace(r); }
}
// ---- the display connected again, and the first desktop after a respring ----
static void XTVReopenGo(void) {   // (asked again at the unlock, XLockChanged)
    static int looks;
    NSArray<NSDictionary *> *list = gTVReopen;
    if (!list || gTVLocked || !gTVWindow) return;   // (no desktop just now: the next one asks again, XTVDesktopIsUp)
    if (gRestoringWindowsFlag() || !gWindowSaveOnFlag()) {   // (after the iPad's own windows: an app with a window there too is brought back once)
        if (looks++ < 120) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XTVReopenGo(); }); return; }
        XL(@"[ext15] the iPad's windows did not come back in this start: the TV's %lu do not either", (unsigned long)list.count);
        gTVReopen = nil; return;
    }
    gTVReopen = nil;
    XTVRecordsWrite(nil);   // (before the first app is asked for: a SpringBoard that ends while they come back does not try again)
    XL(@"[ext15] %lu TV windows of before the respring come back", (unsigned long)list.count);
    XTVComing(list);
    double at = 0;
    for (NSDictionary *r in list) {
        NSString *b = r[@"bundle"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(at * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gTVWindow && gTVComing[b] && !gTVApps[b]) XTVAddFwd(b); });
        at += 0.4;
    }
    __block int tries = 0; __block void (^look)(void);
    void (^l)(void) = ^{   // (each when its app has started: settled when the last one is there, at the latest 8 s after it was asked for)
        BOOL all = YES;
        for (NSDictionary *r in list) if (!gTVApps[r[@"bundle"]]) all = NO;
        if (all || !gTVWindow || tries++ > (int)((at + 8) / 0.2)) { look = nil; XTVSettled(list); return; }
        void (^again)(void) = look;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), again);
    };
    look = l; l();
}
static BOOL XTVFrontOnIPad(NSString *bundle) { return XBool(XCall(XSceneQuiet(bundle), @"settings"), @"isForeground"); }
static void XTVDesktopIsUp(void) {   // (a desktop that is no rebuild)
    static BOOL first = YES; BOOL start = first; first = NO;
    if (start && CACurrentMediaTime() - gTVInitAt < 60) {   // (once in the life of a SpringBoard, right after its start)
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_TV_OPEN_KEY), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        NSArray<NSDictionary *> *list = MSBDTVRecordsRead((__bridge id)v);
        if (v) CFRelease(v);
        if (list.count) gTVReopen = list;
    }
    if (gTVReopen && CACurrentMediaTime() - gTVInitAt < 180) { XTVReopenGo(); return; }
    gTVReopen = nil;
    if (!gTVPendingBack.count) return;
    double gone = CACurrentMediaTime() - gTVGoneAt;
    if (![gTVBuiltKey isEqualToString:gTVGoneKey]) { XL(@"[ext15] another display: the windows stay on the iPad"); gTVPendingBack = nil; return; }
    NSMutableArray<NSDictionary *> *back = [NSMutableArray array];
    for (NSDictionary *r in gTVPendingBack) {
        NSString *b = r[@"bundle"];
        if (MSBDTVRecordReturns(XSceneQuiet(b) != nil, MSBExt15HasIPadWindow(b), XTVFrontOnIPad(b), [gTVOpenAtUnlock containsObject:b], [gTVGoneQuiet containsObject:b], gone)) [back addObject:r];
    }
    XL(@"[ext15] the display is connected again after %.0f s: %lu of %lu windows go back to it", gone, (unsigned long)back.count, (unsigned long)gTVPendingBack.count);
    gTVPendingBack = back.count ? back : nil;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XTVPutBack(@"the display is connected again"); });
}
