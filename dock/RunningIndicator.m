// RunningIndicator.m -- a small dot under a Dock icon whose app is currently running, like macOS's own Dock. Replicates Lynx's
// "showDockIndicators" (currently on, never changed).
//
// Reuses the exact mechanism MacStatusBar's own Force Quit panel already uses in production (DMUserRunningApps, in Tweak.x there):
// SBApplicationController.sharedInstance's -runningApplications, a real array of SBApplication objects each with -bundleIdentifier.
// Nothing here is alloc/init'd -- sharedInstance is a singleton accessor, and every object touched (the running SBApplications, this
// icon's own -icon) was already created by the OS.
// 1.7.8.1: of the running apps, only those the user has open -- a process iPadOS started in the background (prewarm, a background launch) has
// no dot until it has been on screen (RunningDotRule.h).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <notify.h>
#import <dlfcn.h>
#import "../common/OtherTweaks.h"   // (Lynx 2 drawing its own Dock indicators: ours steps aside)
#import "DMLog.h"
#include "../common/DockSide.h"   // (Settings > Dock > Position: the dot at the screen's edge side of the picture)
#include "../common/PixelGrid.h"  // (1.8.9.4: resting dot frame snapped to 1/scale on the icon's screen)
#include "../common/DockWave.h"   // (1.8.9.7: MSBD_DOCKWAVE_SHIPPED -- a dot keeps its resting place while its icon is magnified)
#include "RunningDotRule.h"   // (which running app has the dot: its process seen on screen, or a window of it away -- Mac test tools/test-runningdot.sh)

@interface UIWindow (DMPrivate)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end

#define RI_DOMAIN CFSTR("com.besiktasliseba.dockrunningindicator")
static BOOL RIEnabled(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("enabled"), RI_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!v) return YES;   // default on, matching Lynx's current setting
    BOOL on = CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : YES;
    CFRelease(v);
    return on;
}
// The switch, kept (no preferences read per icon layout or per poll): re-read when Settings posts its change. Off as well while Lynx 2's own
// "showDockIndicators" is on (two dots otherwise; OtherTweaks.h).
#define RI_NOTIFY "com.besiktasliseba.dockrunningindicator/prefsChanged"
static int gRIWanted = -1;
static BOOL RIWanted(void) {
    if (gRIWanted < 0) {
        CFPreferencesAppSynchronize(RI_DOMAIN);
        gRIWanted = RIEnabled() && !MSBDOtherTweakDoing(kMSBDDupDockIndicators, YES);
    }
    return gRIWanted == 1;
}

// Same "is this icon inside the Dock's platter" check DockMagnification's own Tweak.x already uses (DMIsDockIcon) -- reimplemented
// locally rather than exported/shared across files, to keep this feature self-contained.
static BOOL RIIsDockIcon(UIView *icon) {
    Class platter = objc_getClass("SBFloatingDockPlatterView");
    if (!platter) return NO;
    for (UIView *v = icon.superview; v; v = v.superview) if ([v isKindOfClass:platter]) return YES;
    return NO;
}

// SpringBoard's process state of a running app (-[SBApplication processState], an SBApplicationProcessState: "pid: 80747; taskState: Running;
// visibility: Background" in SpringBoard's own log, 18.5), read only in the shape it has: -processState "@16@0:8", -pid "i16@0:8", -isForeground
// "B16@0:8". *foreground: a scene of the app is on screen now. NO when it is not there in that shape (then every running app has its dot, as before).
static BOOL RIShape(Class c, SEL s, const char *enc) {
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    return e && !strcmp(e, enc);
}
static BOOL RIProcessState(id app, int *pid, int *foreground) {
    static Class appClass = Nil, stateClass = Nil;
    static BOOL appOK = NO, stateOK = NO;   // (checked once per class)
    SEL stateSel = NSSelectorFromString(@"processState"), pidSel = NSSelectorFromString(@"pid"), fgSel = NSSelectorFromString(@"isForeground");
    Class ac = object_getClass(app);
    if (ac != appClass) { appClass = ac; appOK = RIShape(ac, stateSel, "@16@0:8"); }
    if (!appOK) return NO;
    id st = ((id (*)(id, SEL))objc_msgSend)(app, stateSel);
    if (!st) return NO;
    Class sc = object_getClass(st);
    if (sc != stateClass) { stateClass = sc; stateOK = RIShape(sc, pidSel, "i16@0:8") && RIShape(sc, fgSel, "B16@0:8"); }
    if (!stateOK) return NO;
    *pid = ((int (*)(id, SEL))objc_msgSend)(st, pidSel);
    *foreground = ((BOOL (*)(id, SEL))objc_msgSend)(st, fgSel) ? 1 : 0;
    return YES;
}
// Each running app's process that has been on screen: app -> its pid (RunningDotRule.h MSBDDotSeenPid). Looked at with every read of the running
// apps (the 0.75 s poll while the screen is on, and the Dock's icon layouts: RIRunningForStep); an app that is no longer running is forgotten. Main
// thread only.
static NSMutableDictionary<NSString *, NSNumber *> *gRISeenPid;

static NSSet<NSString *> *RIRunningBundleIDs(void) {
    Class controllerClass = objc_getClass("SBApplicationController");
    if (!controllerClass) return nil;
    SEL sharedSel = NSSelectorFromString(@"sharedInstance");
    if (![(id)controllerClass respondsToSelector:sharedSel]) return nil;
    id controller = ((id (*)(id, SEL))objc_msgSend)((id)controllerClass, sharedSel);
    SEL runningSel = NSSelectorFromString(@"runningApplications");
    if (!controller || ![controller respondsToSelector:runningSel]) return nil;
    id running = ((id (*)(id, SEL))objc_msgSend)(controller, runningSel);
    if (![running respondsToSelector:@selector(countByEnumeratingWithState:objects:count:)]) return nil;
    NSMutableSet<NSString *> *ids = [NSMutableSet set];
    // (the apps with a window that is not on screen -- another Mac Switcher desktop, minimized: MacStatusBar's StatusBar.x; nil without it)
    static NSSet *(*withWindowsAway)(void) = NULL; static int awayTries = 0;
    if (!withWindowsAway && awayTries < 40) { awayTries++; withWindowsAway = (NSSet *(*)(void))dlsym(RTLD_DEFAULT, "MSBDAppsWithWindowsAway"); }
    NSSet *away = withWindowsAway ? withWindowsAway() : nil;
    if (!gRISeenPid) gRISeenPid = [NSMutableDictionary dictionary];
    NSMutableSet<NSString *> *live = [NSMutableSet set];
    for (id app in (id<NSFastEnumeration>)running) {
        if ([app respondsToSelector:@selector(bundleIdentifier)]) {
            NSString *bid = [app valueForKey:@"bundleIdentifier"];
            if (!bid.length) continue;
            int pid = 0, foreground = 0;
            BOOL known = RIProcessState(app, &pid, &foreground);
            int seen = known ? MSBDDotSeenPid(1, pid, foreground, [gRISeenPid[bid] intValue]) : 0;
            if (seen) gRISeenPid[bid] = @(seen); else [gRISeenPid removeObjectForKey:bid];
            [live addObject:bid];
            if (MSBDDotShown(1, known, pid, seen, [away containsObject:bid])) [ids addObject:bid];
        }
    }
    for (NSString *b in gRISeenPid.allKeys) if (![live containsObject:b]) [gRISeenPid removeObjectForKey:b];
    // Stage Manager engine: an app whose window is back on screen after a respring counts as running before iPadOS has restarted it (MacStatusBar's
    // StatusBar.x; nil when that engine is not in use or MacStatusBar is not loaded).
    static NSSet *(*withWindows)(void) = NULL; static int tries = 0;
    if (!withWindows && tries < 40) { tries++; withWindows = (NSSet *(*)(void))dlsym(RTLD_DEFAULT, "MSBDAppsWithWindows"); }   // (MacStatusBar may load after the Dock)
    NSSet *shown = withWindows ? withWindows() : nil;
    if (shown.count) [ids unionSet:shown];
    // Our own apps kept in the Dock (1.7.3: Activity Monitor, MacStatusBar's ActMonDock.h): running while their window is there, by their icon's
    // identifier (nil without MacStatusBar or with none open).
    static NSSet *(*ownApps)(void) = NULL; static int ownTries = 0;
    if (!ownApps && ownTries < 40) { ownTries++; ownApps = (NSSet *(*)(void))dlsym(RTLD_DEFAULT, "MSBDOwnAppsRunning"); }
    NSSet *own = ownApps ? ownApps() : nil;
    if (own.count) [ids unionSet:own];
    // The apps a quit by us is ending (264, KT 14 Dec: "dots don't disappear fast and properly when i closed the app from the red button"): no dot
    // from the click on, as on a Mac, not 0.6-1.7 s later (its kill comes 0.45 s after the window's close, then this 0.75 s poll). The same instance
    // only and for 3 s at most (RunningDotRule.h MSBDQuitHidesDot): an app opened again has its dot at once. nil without MacStatusBar.
    static NSSet *(*beingQuit)(void) = NULL; static int quitTries = 0;
    if (!beingQuit && quitTries < 40) { quitTries++; beingQuit = (NSSet *(*)(void))dlsym(RTLD_DEFAULT, "MSBDAppsBeingQuit"); }
    NSSet *quitting = beingQuit ? beingQuit() : nil;
    if (quitting.count) [ids minusSet:quitting];
    return ids;
}
// The running set the Dock's icons are laid out with: read once per step of the main run loop (1.8.7.4, audit O5 of 1.8.7.2). Each Dock icon's
// layout read it for itself (the running apps and their process states, and the windows of every engine), 12-15 times for the same answer when the
// Dock laid out its icons together (an app switch, a recents change, edit mode), twice per icon with a side Dock (the turn's dot, then the layout's).
// The first layout of a step reads it and the others use that read. It is forgotten at the run loop's next activity, first among its observers:
// before the commit lays out (what an event changed is read again there), after a sleep, before the next pass over timers and sources. Within one
// step (two blocks of one main-queue drain) a later layout of an icon uses the step's read; the commit or the next poll shows a change made between.
// fresh (the 0.75 s poll, a Dock Style change): always read anew, and what is laid out after it in the step uses this read.
static NSSet<NSString *> *gRIStepRunning;   // (nil: not read in this step)
static NSSet<NSString *> *RIRunningForStep(BOOL fresh) {
    if (gRIStepRunning && !fresh) return gRIStepRunning;
    NSSet<NSString *> *running = RIRunningBundleIDs() ?: [NSSet set];
    if (!gRIStepRunning) {
        CFRunLoopRef main = CFRunLoopGetMain();
        CFRunLoopObserverRef next = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopAllActivities, false, 0,
                                                                       ^(CFRunLoopObserverRef o, CFRunLoopActivity a) { gRIStepRunning = nil; });
        if (!next) return running;   // (not kept: each layout reads, as before)
        CFRunLoopAddObserver(main, next, kCFRunLoopCommonModes);
        CFStringRef mode = CFRunLoopCopyCurrentMode(main);   // (the run loop in a mode of its own, not a common one: forgotten there too)
        if (mode) { CFRunLoopAddObserver(main, next, mode); CFRelease(mode); }
        CFRelease(next);   // (one activity, then it is gone)
    }
    gRIStepRunning = running;
    return running;
}

#if MSBD_EXT15   // (for the iPadOS 15 desktop on an external display, statusbar/Ext15Desktop.m)
// The apps that have a running dot now, for the Dock on the external display: this Dock's own answer. nil: the dots are switched off.
NSSet<NSString *> *MSBDDockRunningApps(void);
NSSet<NSString *> *MSBDDockRunningApps(void) { return RIWanted() ? RIRunningForStep(NO) : nil; }
#endif

static const void *kDotKey = &kDotKey;
UIView *DMRunningDotOf(UIView *iconView) { return iconView ? objc_getAssociatedObject(iconView, kDotKey) : nil; }   // (Bounce.m: the dot holds still while its icon bounces)
// Where a running dot sits below a Dock app's picture (its top, from the picture's bottom edge), as last measured on a real Dock icon: our own
// Dock icons (Finder) are only as tall as their picture, so they put their dot at this distance below themselves, where the apps' dots are.
CGFloat gDMDotGapBelowImage = 3.0;

// Called from Tweak.x's EXISTING `%hook SBIconView -layoutSubviews` (which already exists there for the Launchpad icon overlay) —
// deliberately NOT a second %hook of the same method in this file: Logos generates its hook scaffolding per class+selector, and two
// separate %hook blocks for the SAME method within the SAME dylib (unlike across separate dylibs, which chain fine at runtime) would
// very likely collide at link time. One shared call site in Tweak.x avoids that entirely.
static void RIUpdate(UIView *iconView, NSSet<NSString *> *running);
void DMUpdateRunningIndicator(UIView *iconView) { RIUpdate(iconView, nil); }
// How far down a dot may go under its picture (bottom: the picture's bottom), in the icon view's space: the bottom of the Dock's platter -- its
// background -- or of the first ancestor that clips, whichever comes first; the icon view's own bottom when that is not below the picture. (17+: nothing
// above the icon view clips -- 17.5.1's SBDockSuggestionsIconListView, SBFloatingDockPlatterView and SBFloatingDockView all have clipsToBounds NO --
// and the 68 pt icon view left 0.6 pt under its 57.8 pt picture in landscape (round 2 of the port); 16.6 on the M2 (264): the 60 pt icon view, the
// platter's bottom 65.2 pt (portrait) / 70 pt (landscape) down in it.)
extern int MSBDDockSideIconTurnSide(UIView *icon);   // (Dock.x: a side Dock turns its icons; the dot goes beside the picture there)
static CGFloat RIDotRoomBottom(UIView *iconView, CGFloat bottom) {
    CGFloat limit = iconView.bounds.size.height;
    for (UIView *v = iconView.superview; v; v = v.superview) {
        if (!v.clipsToBounds && [NSStringFromClass([v class]) rangeOfString:@"Platter"].location == NSNotFound) continue;
        CGRect b = [v convertRect:v.bounds toView:iconView];
        if (isfinite(b.origin.y) && isfinite(b.size.height) && CGRectGetMaxY(b) > bottom) limit = CGRectGetMaxY(b);
        break;
    }
    return limit;
}
static void RIUpdate(UIView *iconView, NSSet<NSString *> *running) {   // (running: the set read once for the whole Dock, or nil = this step's)
    if (!RIWanted() || !RIIsDockIcon(iconView)) {
        UIView *dot = objc_getAssociatedObject(iconView, kDotKey);
        dot.hidden = YES;
        return;
    }
    id icon = nil;
    SEL iconSel = NSSelectorFromString(@"icon");
    id me = iconView;
    if ([me respondsToSelector:iconSel]) icon = ((id (*)(id, SEL))objc_msgSend)(me, iconSel);
    NSString *bundleID = nil;
    for (NSString *key in @[@"bundleIdentifier", @"applicationBundleID", @"leafIdentifier"]) {
        if ([icon respondsToSelector:NSSelectorFromString(key)]) { bundleID = [icon valueForKey:key]; if (bundleID.length) break; }
    }
    if (!running) running = RIRunningForStep(NO);
    BOOL isRunning = bundleID.length && [running containsObject:bundleID];

    UIView *dot = objc_getAssociatedObject(iconView, kDotKey);
    if (!isRunning) { dot.hidden = YES; return; }
#if MSBD_DOCKWAVE_SHIPPED
    // (1.8.9.7: while the magnification's wave moves and scales the icon, a placed dot stays where it was placed -- it rides with the icon; measured now,
    //  the platter's edge read through the icon's transform would put a magnified place into its frame and into the gap Finder's dot copies)
    if (dot && !dot.hidden && !CGRectIsEmpty(dot.frame) && !CGAffineTransformIsIdentity(iconView.transform)) return;
#endif
    if (!dot) {
        dot = [[UIView alloc] init];
        dot.backgroundColor = [UIColor labelColor];
        dot.userInteractionEnabled = NO;
        objc_setAssociatedObject(iconView, kDotKey, dot, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [iconView addSubview:dot];
    }
    CGFloat d = MAX(4.0, iconView.bounds.size.width * 0.045);
    CGFloat y = iconView.bounds.size.height - d - 1.0;
    // The dot goes a fixed share of the picture below the picture itself, like macOS, not at the bottom of the icon view. The picture is
    // -[SBIconView iconImageFrame] (iOS 13-18) shrunk about its centre by the Dock's icon content scale: the Dock draws a smaller picture in the
    // same view, and iconImageFrame does not show that (iPad 2, 2 Oct: view and iconImageFrame 76 pt, picture 41.65 pt at scale 0.548 -- the
    // view's bottom put the dots 12 pt under the picture, under the Dock's background). On 17+ the view can be as tall as the picture (a tester
    // on 18.7.2: the dot sat on the icon). Without iconImageFrame: the view's bottom, as before.
    SEL imgSel = NSSelectorFromString(@"iconImageFrame");
    // iPadOS 17+: the picture as it is drawn -- the icon's image view (SBIconImageView) in the icon view's space, its transforms included -- not
    // iconImageFrame times the Dock's content scale, which is not what 17 draws everywhere (KT, 17.5.1: dots on the icons). 15/16: as before.
    CGRect drawn = CGRectNull;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17) {
        for (UIView *sub in iconView.subviews) {
            if ([NSStringFromClass([sub class]) rangeOfString:@"IconImageView"].location == NSNotFound || sub.hidden) continue;
            CGRect r = [sub convertRect:sub.bounds toView:iconView];
            if (r.size.height > 8.0 && r.size.width > 8.0 && isfinite(r.origin.y) && isfinite(r.size.height)) { drawn = r; break; }
        }
    }
    if (!CGRectIsNull(drawn)) {
        CGFloat h = drawn.size.height, bottom = CGRectGetMaxY(drawn);
        CGFloat g = round(MAX(3.0, h * 0.09));
        y = bottom + g;
        // (17+: the room below the picture is not the icon view's alone -- nothing above it clips: 17.5.1's SBDockSuggestionsIconListView,
        //  SBFloatingDockPlatterView and SBFloatingDockView all have clipsToBounds NO, and the 68 pt icon view left 0.6 pt under its 57.8 pt picture
        //  in landscape, so a dot kept inside the view touched the icon (round 2 of the port). The dot stays inside the Dock's platter -- its
        //  background -- or the first ancestor that clips, whichever comes first.)
        CGFloat limit = RIDotRoomBottom(iconView, bottom);
        CGFloat lowest = limit - d - 0.5;
        if (y > lowest && lowest >= bottom + 1.0) y = lowest;   // (inside the platter while there is room below the picture; never on it)
        gDMDotGapBelowImage = y - bottom;
    } else if ([iconView respondsToSelector:imgSel]) {
        CGRect img = ((CGRect (*)(id, SEL))objc_msgSend)(iconView, imgSel);
        CGFloat scale = 1.0;
        SEL scaleSel = NSSelectorFromString(@"iconContentScale");
        for (UIView *v = iconView; v; v = v.superview) {   // (the icon view's own, else the Dock view's that sets it)
            if (![v respondsToSelector:scaleSel]) continue;
            CGFloat sc = ((CGFloat (*)(id, SEL))objc_msgSend)(v, scaleSel);
            if (isfinite(sc) && sc > 0.1 && sc <= 1.5) { scale = sc; break; }
        }
        if (img.size.height > 1.0 && isfinite(img.origin.y)) {
            CGFloat h = img.size.height * scale;
            CGFloat bottom = CGRectGetMidY(img) + h / 2.0;
            // The dot stays where the Dock shows it (iPadOS 16.7, 2 Oct: a dot 7 pt under the view was gone): above the Dock's platter's bottom or the first
            // view that clips (264: not the icon view's own bottom -- in landscape on the M2, 16.6, that put the dot on the picture's edge with 10.5 pt of the
            // platter empty below; RunningDotRule.h MSBDDotTop1516). A side Dock, or an icon view that clips: its own bottom, as before. With a large Icon
            // Size the picture nearly fills the room, so the gap shrinks, down to the limit (where 1.2.4 always put it).
            CGFloat limit = iconView.bounds.size.height;
            if (!MSBDDockSideIconTurnSide(iconView) && !iconView.clipsToBounds) limit = RIDotRoomBottom(iconView, bottom);
            // (17+, a view as tall as its picture (the 18.7.2 tester): no room inside, the dot stays under the picture as in 1.2.4)
            BOOL before17 = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 17;
            y = MSBDDotTop1516(bottom, h, d, limit, before17);
            gDMDotGapBelowImage = y - bottom;   // (our own Dock icons, Finder, are only their picture: the same gap, so their dot lines up)
        }
    }
    extern int MSBDDockSideIconTurnSide(UIView *icon);
    int dockSide = MSBDDockSideIconTurnSide(iconView);   // (Settings > Dock > Position: beside the picture where its content is turned upright -- by that turn itself, Dock.x: 1.8.2.2 M1 F5)
    CGRect df = dockSide ? MSBDDockSideDotFrame(dockSide, iconView.bounds.size.width, iconView.bounds.size.height, y, d) : CGRectMake((iconView.bounds.size.width - d) / 2.0, y, d, d);
    if (MSBDViewIsResting(iconView)) { df = MSBDPixelSnapRect(df, MSBDScreenScaleForView(iconView)); d = df.size.width; }
    dot.frame = df;
    dot.layer.cornerRadius = d / 2.0;
    extern void DMDockStyleDot(UIView *dot, UIView *iconView, CGFloat d);
    DMDockStyleDot(dot, iconView, d);   // (Dock Style, 1.8.4: Glass Shelf's lights; Default and Frosted keep this dot)
    dot.hidden = NO;
    [iconView bringSubviewToFront:dot];
}

// SYNC FIX (2026-09-23): the dot only updated from SBIconView's existing -layoutSubviews hook, which the OS calls when a view's
// OWN layout is invalidated -- not automatically just because some OTHER app's running state changed elsewhere in the system. That made
// it correct on first paint but stale afterward: force-quitting an app (from our own Force Quit panel, a 3D-Touch/Haptic-Touch menu, or
// the App Switcher) never touches the Dock icon's layout, so its dot could keep showing long after the app was actually gone. Catching
// every individual quit PATH with its own hook would be fragile (there are several, and some are Apple's own private code we can't see
// into) -- a periodic poll sidesteps that entirely: recheck the real running-app set on a short interval and re-apply directly, so the
// dots are eventually correct regardless of what caused the change, matching how Lynx's own version apparently worked.
static void DMCollectDockIconViews(UIView *root, NSMutableArray *out) {
    for (UIView *v in root.subviews) {
        if ([v isKindOfClass:objc_getClass("SBIconView")]) [out addObject:v];
        else DMCollectDockIconViews(v, out);
    }
}
#if MSBD_EXT15   // (for the iPadOS 15 desktop on an external display, statusbar/Ext15Desktop.m)
// The badges this Dock shows now: app -> its text. An icon view's own badge view is asked whether one shows (Settings > Notifications' Badges, the
// apps whose badge we hide -- macsettings/Badge.x -- and Focus are all in that), the icon for what it says.
NSDictionary<NSString *, NSString *> *MSBDDockBadges(void);
NSDictionary<NSString *, NSString *> *MSBDDockBadges(void) {
    NSMutableDictionary<NSString *, NSString *> *out = [NSMutableDictionary dictionary];
    NSMutableArray<UIView *> *icons = [NSMutableArray array];
    for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO])
        if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) DMCollectDockIconViews(w, icons);
    Class badgeClass = objc_getClass("SBIconBadgeView");
    SEL iconSel = NSSelectorFromString(@"icon"), bidSel = NSSelectorFromString(@"applicationBundleID"), valueSel = NSSelectorFromString(@"badgeNumberOrString");
    for (UIView *iconView in icons) {
        BOOL shows = NO;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithArray:iconView.subviews];   // (the badge view, shown, with nothing hidden above it)
        while (badgeClass && todo.count && !shows) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            if (v.hidden || v.alpha <= 0.01) continue;
            if ([v isKindOfClass:badgeClass]) shows = YES; else [todo addObjectsFromArray:v.subviews];
        }
        id icon = shows && [iconView respondsToSelector:iconSel] ? ((id (*)(id, SEL))objc_msgSend)(iconView, iconSel) : nil;
        if (![icon respondsToSelector:bidSel] || ![icon respondsToSelector:valueSel]) continue;
        NSString *bid = ((id (*)(id, SEL))objc_msgSend)(icon, bidSel);
        id value = ((id (*)(id, SEL))objc_msgSend)(icon, valueSel);
        NSString *text = [value isKindOfClass:[NSNumber class]] ? ([value integerValue] > 0 ? [NSNumberFormatter localizedStringFromNumber:value numberStyle:NSNumberFormatterDecimalStyle] : nil)
                       : [value isKindOfClass:[NSString class]] ? value : nil;
        if (bid.length && text.length) out[bid] = text;
    }
    return out;
}
#endif
// The poll's pace runs full (0.75 s) for MSBD_IDLE_SETTLE after a change or event, then backs off to 2 s at rest; the dots are also drawn at once
// when MacStatusBar's events ask for it (MSBDDockDotsRefresh) and when the screen or the switch changes.
static dispatch_source_t gRITimer;
static BOOL gRIMayRest = NO;   // (MacStatusBar tells touches and events, MSBDDockDotsPace: without it nobody would wake a poll at rest)
static BOOL gRIRunningPoll = NO;
static CFTimeInterval gRIChangedAt = 0.0;
static double gRILastDelay = 0.0;   // (the interval last given to the source: a change only)
static uint64_t gRISig = 0;
static int gRISigHave = 0;
static uint64_t RIMixString(uint64_t h, NSString *s) {
    const char *p = s.UTF8String ?: "";
    h = MSBDIdleMix(h, (uint64_t)strlen(p));
    for (; *p; p++) h = MSBDIdleMix(h, (unsigned char)*p);
    return h;
}
static void RIPlanNext(void) {
    if (!gRITimer || !gRIRunningPoll) return;   // (suspended or not started: nothing to re-arm)
    CFTimeInterval now = CACurrentMediaTime();
    double delay = !gRIMayRest ? 0.75 : MSBDIdleInterval(now - gRIChangedAt, 0.75, kMSBDRunningDotIdleInterval, MSBD_IDLE_SETTLE);
    if (fabs(delay - gRILastDelay) < 0.01) return;   // (same pace: no timer churn)
    gRILastDelay = delay;
    uint64_t leeway = delay > 1.0 ? 200 : 100;   // (ms: 200 at idle, 100 at the full rate)
    dispatch_source_set_timer(gRITimer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                              (uint64_t)(delay * NSEC_PER_SEC), leeway * NSEC_PER_MSEC);
}
static void RIObserveAndPlan(NSSet<NSString *> *running, NSArray<UIView *> *icons) {
    CFTimeInterval now = CACurrentMediaTime();
    uint64_t sig = MSBD_IDLE_SEED, ids = 0, n = 0;
    for (NSString *b in running) { ids ^= RIMixString(MSBD_IDLE_SEED, b); n++; }
    sig = MSBDIdleMix(sig, n);
    sig = MSBDIdleMix(sig, ids);
    sig = MSBDIdleMix(sig, (uint64_t)RIWanted());
    sig = MSBDIdleMix(sig, (uint64_t)icons.count);
    for (UIView *iv in icons) {
        UIView *dot = objc_getAssociatedObject(iv, kDotKey);
        sig = MSBDIdleMix(sig, (uint64_t)(uintptr_t)(__bridge void *)iv);
        sig = MSBDIdleMix(sig, (uint64_t)(dot != nil));
        sig = MSBDIdleMix(sig, (uint64_t)(dot ? dot.hidden : 1));
        if (dot) {
            CGRect f = dot.frame;
            sig = MSBDIdleMixDouble(sig, f.origin.x);
            sig = MSBDIdleMixDouble(sig, f.origin.y);
            sig = MSBDIdleMixDouble(sig, f.size.width);
            sig = MSBDIdleMixDouble(sig, f.size.height);
        }
    }
    MSBDIdleObserve(&gRISig, &gRISigHave, sig, &gRIChangedAt, now);
    RIPlanNext();
}
static NSSet *gRIDrawnFor = nil;      // (the running apps the dots were last placed for; nil with the switch off)
static CFTimeInterval gRIPlacedAt = 0.0;
static void RIResyncDock(void) {
    Class platterClass = objc_getClass("SBFloatingDockPlatterView");
    if (!platterClass) return;
    NSMutableArray *icons = [NSMutableArray array];
    for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        DMCollectDockIconViews(w, icons);
    }
    NSSet *running = RIWanted() ? RIRunningForStep(YES) : nil;   // (read anew, once per pass, not once per icon)
    for (UIView *iconView in icons) RIUpdate(iconView, running);
    gRIDrawnFor = [running copy]; gRIPlacedAt = CACurrentMediaTime();
    RIObserveAndPlan(running, icons);
}
// The timer's look (1.9.5.2). Within the settle after a change it places the dots each time, as it always did. At rest it reads the running apps, which
// also keeps in mind who has been on screen, and goes through the Dock's windows and icons only when they changed, or 6 s after the last time.
static void RILook(void) {
    CFTimeInterval now = CACurrentMediaTime();
    if (MSBDIdleAtRest(now - gRIChangedAt, MSBD_IDLE_SETTLE) && now - gRIPlacedAt < 5.5) {
        NSSet *running = RIWanted() ? RIRunningForStep(YES) : nil;
        if (running == gRIDrawnFor || [running isEqualToSet:gRIDrawnFor]) { RIPlanNext(); return; }
    }
    RIResyncDock();
}
void DMRunningIndicatorResyncAll(void) { RIResyncDock(); }   // (DockStyle.m: a Dock Style change draws every dot again at once)
// MacStatusBar asks for the dots now (264): at a quit's click and at an app's exit, instead of the next 0.75 s poll.
__attribute__((visibility("default"))) void MSBDDockDotsRefresh(void) {   // (common/CrossPartAPI.h)
    dispatch_async(dispatch_get_main_queue(), ^{
        gRIChangedAt = CACurrentMediaTime(); gRILastDelay = 0;
        if (RIWanted()) RIResyncDock();
    });
}
// MacStatusBar: somebody is at the iPad (a touch, an event; at most twice a second for touches): the poll keeps its 0.75 s for the settle. No pass
// of its own -- an app that opens beside another gets its dot as soon as before 1.9.5.2.
__attribute__((visibility("default"))) void MSBDDockDotsPace(void) {   // (common/CrossPartAPI.h; main thread)
    gRIMayRest = YES;
    gRIChangedAt = CACurrentMediaTime();
    RIPlanNext();   // (the timer is touched only when the pace changes)
}
#if DEBUG
// debug ("dots" in /tmp/dockmag-escape, Dock.x's debug poll; 1.7.8.1): every running app as the dot rule reads it -- pid, on screen now, the pid
// remembered as seen, a window away -- and whether it has the dot (after one read of the running apps, which also updates what is remembered).
void DMRunningDotsDebug(void) {
    NSSet *dotted = RIRunningBundleIDs();
    id controller = ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("SBApplicationController"), NSSelectorFromString(@"sharedInstance"));
    NSArray *running = ((id (*)(id, SEL))objc_msgSend)(controller, NSSelectorFromString(@"runningApplications"));
    NSSet *(*away)(void) = (NSSet *(*)(void))dlsym(RTLD_DEFAULT, "MSBDAppsWithWindowsAway");
    NSSet *awaySet = away ? away() : nil;
    for (id app in running) {
        NSString *bid = [app valueForKey:@"bundleIdentifier"];
        int pid = 0, fg = 0;
        BOOL known = RIProcessState(app, &pid, &fg);
        id st = [app respondsToSelector:NSSelectorFromString(@"processState")] ? ((id (*)(id, SEL))objc_msgSend)(app, NSSelectorFromString(@"processState")) : nil;
        DMLog([NSString stringWithFormat:@"[dots] %@ state %@ pid %d on screen %d seen %@ away %d -> %@ | %@", bid, known ? @"read" : @"NOT READ", pid, fg,
               gRISeenPid[bid] ?: @"-", [awaySet containsObject:bid] ? 1 : 0, [dotted containsObject:bid] ? @"DOT" : @"no dot", [st description] ?: @"(no state)"]);
    }
    DMLog([NSString stringWithFormat:@"[dots] %lu running, %lu with the dot (windows away: %@)", (unsigned long)running.count, (unsigned long)dotted.count,
           awaySet ? [[awaySet allObjects] componentsJoinedByString:@", "] : @"(no MacStatusBar)"]);
    // (264: where each shown dot sits against its picture, in its icon view's space (pt): the 15/16 model -- iconImageFrame shrunk by the Dock's
    //  content scale --, the picture as drawn -- the icon's image view, its transforms included --, the platter's bottom and the dot itself)
    NSMutableArray *icons = [NSMutableArray array];
    for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO])
        if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) DMCollectDockIconViews(w, icons);
    SEL imgSel = NSSelectorFromString(@"iconImageFrame"), scaleSel = NSSelectorFromString(@"iconContentScale");
    int n = 0;
    for (UIView *iv in icons) {
        UIView *dot = objc_getAssociatedObject(iv, kDotKey);
        if (!dot || dot.hidden) continue;
        CGRect img = [iv respondsToSelector:imgSel] ? ((CGRect (*)(id, SEL))objc_msgSend)(iv, imgSel) : CGRectNull;
        CGFloat sc = 1.0;
        for (UIView *v = iv; v; v = v.superview) {
            if (![v respondsToSelector:scaleSel]) continue;
            CGFloat s = ((CGFloat (*)(id, SEL))objc_msgSend)(v, scaleSel);
            if (isfinite(s) && s > 0.1 && s <= 1.5) { sc = s; break; }
        }
        CGFloat modelBottom = CGRectIsNull(img) ? NAN : CGRectGetMidY(img) + img.size.height * sc / 2.0;
        CGRect drawn = CGRectNull;
        for (UIView *sub in iv.subviews)
            if ([NSStringFromClass([sub class]) rangeOfString:@"IconImageView"].location != NSNotFound && !sub.hidden) { drawn = [sub convertRect:sub.bounds toView:iv]; break; }
        CGFloat platterBottom = NAN;
        for (UIView *v = iv.superview; v; v = v.superview)
            if ([NSStringFromClass([v class]) rangeOfString:@"Platter"].location != NSNotFound) { platterBottom = CGRectGetMaxY([v convertRect:v.bounds toView:iv]); break; }
        DMLog([NSString stringWithFormat:@"[dotgeo] #%d view %.1fx%.1f model img %@ x%.3f bottom %.2f | drawn %@ bottom %.2f | platter bottom %.2f | dot %@ (%.2f below drawn, %.2f above platter)",
               n++, iv.bounds.size.width, iv.bounds.size.height, NSStringFromCGRect(img), sc, modelBottom, NSStringFromCGRect(drawn), CGRectGetMaxY(drawn), platterBottom,
               NSStringFromCGRect(dot.frame), CGRectGetMinY(dot.frame) - CGRectGetMaxY(drawn), platterBottom - CGRectGetMaxY(dot.frame)]);
        // (264c, review 268 F2: every view above the dot up to its window that clips -- clipsToBounds / masksToBounds -- or has a layer mask, with the
        //  room it leaves below the dot (its bottom, or its mask's, minus the dot's bottom, in the icon view's space): the dot is cut where that is < 0)
        NSMutableString *chain = [NSMutableString string];
        BOOL cut = NO;
        for (UIView *v = iv; v; v = v.superview) {
            CALayer *mask = v.layer.mask;
            BOOL clips = v.clipsToBounds || v.layer.masksToBounds;
            if (!clips && !mask) { if ([v isKindOfClass:[UIWindow class]]) break; continue; }
            CGFloat dotBottom = CGRectGetMaxY([iv convertRect:dot.frame toView:v]);
            CGFloat room = clips ? CGRectGetMaxY(v.bounds) - dotBottom : NAN;
            CGFloat maskRoom = mask ? CGRectGetMaxY(mask.frame) - dotBottom : NAN;
            if ((clips && room < -0.01) || (mask && maskRoom < -0.01)) cut = YES;
            [chain appendFormat:@" %@%@%@ room %.2f%@;", NSStringFromClass([v class]), clips ? @" clips" : @"", mask ? [NSString stringWithFormat:@" mask %@ %@", NSStringFromClass([mask class]), NSStringFromCGRect(mask.frame)] : @"",
                                 clips ? room : maskRoom, clips && mask ? [NSString stringWithFormat:@" (mask room %.2f)", maskRoom] : @""];
            if ([v isKindOfClass:[UIWindow class]]) break;
        }
        DMLog([NSString stringWithFormat:@"[dotgeo] #%d clipped by:%@ -> dot %@", n - 1, chain.length ? chain : @" nothing", cut ? @"CUT" : @"fully inside every clip and mask"]);
    }
}
#endif
// The poll runs only while it has something to do: the switch on (and Lynx not drawing its own) and the screen on. It is suspended otherwise, and
// resumed (with one pass at once) when the screen comes back or the switch changes.
void DMStartRunningIndicatorPoll(void) {
    static int blankToken = 0;
    if (gRITimer) return;   // only ever started once
    gRITimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(gRITimer, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), (uint64_t)(0.75 * NSEC_PER_SEC), 100 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(gRITimer, ^{ RILook(); });
    void (^apply)(BOOL) = ^(BOOL passNow) {
        uint64_t blank = 0;
        if (blankToken) notify_get_state(blankToken, &blank);
        BOOL want = RIWanted() && !blank;
        if (want && !gRIRunningPoll) { dispatch_resume(gRITimer); gRIRunningPoll = YES; }
        else if (!want && gRIRunningPoll) { dispatch_suspend(gRITimer); gRIRunningPoll = NO; }
        if (passNow && !blank) { gRIChangedAt = CACurrentMediaTime(); gRILastDelay = 0; }
        if (passNow && !blank) RIResyncDock();   // (after a change: the dots follow at once, hidden too when switched off)
    };
    notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &blankToken, dispatch_get_main_queue(), ^(int t) { apply(YES); });
    int prefsToken = 0;
    notify_register_dispatch(RI_NOTIFY, &prefsToken, dispatch_get_main_queue(), ^(int t) { gRIWanted = -1; apply(YES); });
    apply(NO);
}
