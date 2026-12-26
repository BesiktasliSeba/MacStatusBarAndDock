// MacLockNotifModel.h -- Grouped Lock Screen Notifications pure model, layout metrics & fail-open predicates (1.8.9.5).
// Foundation-only header shared by MacLockScreen.x, MSBMacLockScreenController.m, and tools/test-locknotif.m.
#pragma once
#import <Foundation/Foundation.h>
#include <math.h>
#include <stdint.h>

#define MLS_KEY_GROUP_NOTIFS @"groupNotifications"
#define MLS_NOTIF_CLEAR_TOMBSTONE_S 4.0

// Measured Axon-parity geometry constants (pt)
#define MLS_NOTIF_STRIP_H 90.0
#define MLS_NOTIF_CELL_W 64.0
#define MLS_NOTIF_CELL_H 90.0
#define MLS_NOTIF_ICON_SIZE 44.0
#define MLS_NOTIF_ICON_X 10.0
#define MLS_NOTIF_ICON_Y 10.5
#define MLS_NOTIF_BADGE_MIN_W 30.0
#define MLS_NOTIF_BADGE_MAX_W 56.0
#define MLS_NOTIF_BADGE_H 20.0
#define MLS_NOTIF_BADGE_Y 60.0
#define MLS_NOTIF_BADGE_RADIUS 10.0
#define MLS_NOTIF_CELL_SPACING 10.0
#define MLS_NOTIF_CELL_RADIUS 13.0

@interface MLNotifGroupEntry : NSObject
@property (nonatomic, copy) NSString *sectionID;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic) NSUInteger count;
@property (nonatomic) double latestTimestamp;
@end

@implementation MLNotifGroupEntry
@end

@interface MLNotifModel : NSObject
@property (nonatomic, copy, readonly) NSString *selectedSection;
- (void)upsertRequestID:(NSString *)reqID sectionID:(NSString *)sectionID appName:(NSString *)appName timestamp:(double)ts;
- (void)upsertRequestID:(NSString *)reqID sectionID:(NSString *)sectionID appName:(NSString *)appName timestamp:(double)ts now:(double)now;
- (void)removeRequestID:(NSString *)reqID;
- (void)reconcileWithLiveRequestIDs:(NSSet<NSString *> *)liveIDs;
- (void)markSectionCleared:(NSString *)sectionID requestIDs:(NSArray<NSString *> *)reqIDs now:(double)now;
- (BOOL)isRequestSuppressed:(NSString *)reqID sectionID:(NSString *)sectionID requestTimestamp:(double)reqTS now:(double)now;
- (void)removeAllInSection:(NSString *)sectionID;
- (void)removeAllInSection:(NSString *)sectionID now:(double)now;
- (void)clearAllWithTombstonesAt:(double)now;
- (void)clearAll;
- (void)toggleSectionSelection:(NSString *)sectionID;
- (void)collapseSelection;
- (void)onCoverSheetSleep;
- (NSUInteger)countForSection:(NSString *)sec;
- (NSArray<MLNotifGroupEntry *> *)orderedGroups;
- (NSUInteger)totalNotificationCount;
- (NSString *)renderSignature;
@end

@implementation MLNotifModel {
    NSMutableDictionary<NSString *, NSMutableDictionary *> *_requests; // reqID -> { sectionID, appName, ts }
    NSMutableDictionary<NSString *, NSNumber *> *_clearedReqUntil;     // reqID -> @(now + 4.0)
    NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *_clearedSecWindow; // secID -> @[ @(clearedAt), @(until) ]
    NSString *_selectedSection;
}

- (instancetype)init {
    if ((self = [super init])) {
        _requests = [NSMutableDictionary dictionary];
        _clearedReqUntil = [NSMutableDictionary dictionary];
        _clearedSecWindow = [NSMutableDictionary dictionary];
    }
    return self;
}

// (one that lies further ahead than any is ever made: the wall clock was set back since. It would have kept every new notification of that app off the Lock
//  Screen until the clock had caught up, 699)
- (void)pruneExpiredTombstonesAt:(double)now {
    double furthest = now + MLS_NOTIF_CLEAR_TOMBSTONE_S + 1.0;
    if (_clearedReqUntil.count) {
        NSMutableArray<NSString *> *exp = [NSMutableArray array];
        for (NSString *k in _clearedReqUntil) {
            double u = [_clearedReqUntil[k] doubleValue];
            if (u <= now || u > furthest) [exp addObject:k];
        }
        if (exp.count) [_clearedReqUntil removeObjectsForKeys:exp];
    }
    if (_clearedSecWindow.count) {
        NSMutableArray<NSString *> *expS = [NSMutableArray array];
        for (NSString *s in _clearedSecWindow) {
            NSArray<NSNumber *> *w = _clearedSecWindow[s];
            if (w.count < 2 || [w[1] doubleValue] <= now || [w[1] doubleValue] > furthest) [expS addObject:s];
        }
        if (expS.count) [_clearedSecWindow removeObjectsForKeys:expS];
    }
}

- (BOOL)isRequestSuppressed:(NSString *)reqID sectionID:(NSString *)sectionID requestTimestamp:(double)reqTS now:(double)now {
    [self pruneExpiredTombstonesAt:now];
    if (reqID.length) {
        NSNumber *u = _clearedReqUntil[reqID];
        if (u && u.doubleValue > now) return YES;
    }
    if (sectionID.length) {
        NSArray<NSNumber *> *w = _clearedSecWindow[sectionID];
        if (w.count >= 2 && [w[1] doubleValue] > now) {
            double clearedAt = [w[0] doubleValue];
            // Suppress in-flight pre-clear requests of that section while allowing genuinely newer arrivals (reqTS > clearedAt + 0.05)
            if (reqTS <= 0.0 || reqTS <= clearedAt + 0.05) return YES;
        }
    }
    return NO;
}

- (void)markSectionCleared:(NSString *)sectionID requestIDs:(NSArray<NSString *> *)reqIDs now:(double)now {
    [self pruneExpiredTombstonesAt:now];
    double until = now + MLS_NOTIF_CLEAR_TOMBSTONE_S;
    for (NSString *rid in reqIDs) {
        if ([rid isKindOfClass:[NSString class]] && rid.length) _clearedReqUntil[rid] = @(until);
    }
    if (sectionID.length) {
        for (NSString *k in _requests) {
            if ([_requests[k][@"sectionID"] isEqualToString:sectionID]) _clearedReqUntil[k] = @(until);
        }
        _clearedSecWindow[sectionID] = @[ @(now), @(until) ];
    }
}

- (NSString *)selectedSection {
    return _selectedSection;
}

- (NSUInteger)countForSection:(NSString *)sec {
    if (!sec.length) return 0;
    NSUInteger n = 0;
    for (NSDictionary *r in _requests.allValues) {
        if ([r[@"sectionID"] isEqualToString:sec]) n++;
    }
    return n;
}

- (void)autoCollapseIfEmpty {
    if (_selectedSection.length && [self countForSection:_selectedSection] == 0) {
        _selectedSection = nil;
    }
}

- (void)upsertRequestID:(NSString *)reqID sectionID:(NSString *)sectionID appName:(NSString *)appName timestamp:(double)ts {
    [self upsertRequestID:reqID sectionID:sectionID appName:appName timestamp:ts now:[[NSDate date] timeIntervalSince1970]];
}

- (void)upsertRequestID:(NSString *)reqID sectionID:(NSString *)sectionID appName:(NSString *)appName timestamp:(double)ts now:(double)now {
    if (!reqID.length || !sectionID.length) return;
    if ([self isRequestSuppressed:reqID sectionID:sectionID requestTimestamp:ts now:now]) return;
    NSMutableDictionary *entry = _requests[reqID];
    if (!entry) {
        entry = [NSMutableDictionary dictionary];
        _requests[reqID] = entry;
    }
    entry[@"sectionID"] = [sectionID copy];
    if (appName.length) entry[@"appName"] = [appName copy];
    else if (!entry[@"appName"]) entry[@"appName"] = [sectionID copy];
    entry[@"ts"] = @(ts);
}

- (void)removeRequestID:(NSString *)reqID {
    if (!reqID.length) return;
    [_requests removeObjectForKey:reqID];
    [self autoCollapseIfEmpty];
}

- (void)reconcileWithLiveRequestIDs:(NSSet<NSString *> *)liveIDs {
    if (!liveIDs) {
        [_requests removeAllObjects];
        _selectedSection = nil;
        return;
    }
    NSMutableArray<NSString *> *stale = [NSMutableArray array];
    for (NSString *k in _requests) {
        if (![liveIDs containsObject:k]) [stale addObject:k];
    }
    if (stale.count) [_requests removeObjectsForKeys:stale];
    [self autoCollapseIfEmpty];
}

- (void)removeAllInSection:(NSString *)sectionID {
    [self removeAllInSection:sectionID now:[[NSDate date] timeIntervalSince1970]];
}

- (void)removeAllInSection:(NSString *)sectionID now:(double)now {
    if (!sectionID.length) return;
    NSMutableArray<NSString *> *drop = [NSMutableArray array];
    for (NSString *k in _requests) {
        if ([_requests[k][@"sectionID"] isEqualToString:sectionID]) [drop addObject:k];
    }
    [self markSectionCleared:sectionID requestIDs:drop now:now];
    if (drop.count) [_requests removeObjectsForKeys:drop];
    [self autoCollapseIfEmpty];
}

- (void)clearAllWithTombstonesAt:(double)now {
    NSMutableSet<NSString *> *secs = [NSMutableSet set];
    for (NSDictionary *r in _requests.allValues) {
        NSString *s = r[@"sectionID"];
        if (s.length) [secs addObject:s];
    }
    for (NSString *s in secs) {
        [self markSectionCleared:s requestIDs:nil now:now];
    }
    [_requests removeAllObjects];
    _selectedSection = nil;
}

- (void)clearAll {
    [_requests removeAllObjects];
    [_clearedReqUntil removeAllObjects];
    [_clearedSecWindow removeAllObjects];
    _selectedSection = nil;
}

- (void)toggleSectionSelection:(NSString *)sectionID {
    if (!sectionID.length) {
        _selectedSection = nil;
        return;
    }
    if ([_selectedSection isEqualToString:sectionID]) {
        _selectedSection = nil;
    } else if ([self countForSection:sectionID] > 0) {
        _selectedSection = [sectionID copy];
    }
}

- (void)collapseSelection {
    _selectedSection = nil;
}

- (void)onCoverSheetSleep {
    // Collapse open group on display sleep while preserving unread counts.
    _selectedSection = nil;
}

- (NSArray<MLNotifGroupEntry *> *)orderedGroups {
    NSMutableDictionary<NSString *, MLNotifGroupEntry *> *bySec = [NSMutableDictionary dictionary];
    for (NSDictionary *r in _requests.allValues) {
        NSString *sec = r[@"sectionID"];
        if (!sec.length) continue;
        MLNotifGroupEntry *g = bySec[sec];
        double ts = [r[@"ts"] doubleValue];
        if (!g) {
            g = [MLNotifGroupEntry new];
            g.sectionID = sec;
            g.appName = r[@"appName"] ?: sec;
            g.count = 0;
            g.latestTimestamp = ts;
            bySec[sec] = g;
        }
        g.count += 1;
        if (ts >= g.latestTimestamp) {
            g.latestTimestamp = ts;
            if ([r[@"appName"] length]) g.appName = r[@"appName"];
        }
    }
    return [bySec.allValues sortedArrayUsingComparator:^NSComparisonResult(MLNotifGroupEntry *a, MLNotifGroupEntry *b) {
        if (a.latestTimestamp != b.latestTimestamp) {
            return a.latestTimestamp > b.latestTimestamp ? NSOrderedAscending : NSOrderedDescending;
        }
        return [a.sectionID compare:b.sectionID];
    }];
}

- (NSUInteger)totalNotificationCount {
    return _requests.count;
}

- (NSString *)renderSignature {
    NSArray<MLNotifGroupEntry *> *groups = [self orderedGroups];
    NSMutableString *sig = [NSMutableString stringWithFormat:@"sel=%@|", _selectedSection ?: @""];
    for (MLNotifGroupEntry *g in groups) {
        [sig appendFormat:@"%@:%@:%lu;", g.sectionID ?: @"", g.appName ?: @"", (unsigned long)g.count];
    }
    return sig;
}
@end

// Formats badge count: 0 -> nil, 1..99 -> "N", >=100 -> "99+"
static inline NSString *MLNotifBadgeText(NSUInteger count) {
    if (count == 0) return nil;
    if (count > 99) return @"99+";
    return [NSString stringWithFormat:@"%lu", (unsigned long)count];
}

// Horizontal section inset to center items in the strip when they fit, or 0 when scrolling horizontally.
static inline double MLNotifCenteredHorizontalInset(double stripWidth, NSUInteger itemCount, double cellW, double spacing) {
    if (stripWidth <= 0.0 || itemCount == 0 || cellW <= 0.0) return 0.0;
    double contentW = (double)itemCount * cellW + (double)(itemCount > 1 ? itemCount - 1 : 0) * spacing;
    if (contentW >= stripWidth) return 0.0;
    return floor((stripWidth - contentW) * 0.5);
}

// Badge pill width: minimum 30 pt (matches Axon), grows smoothly for 2-3 char badges ("99+"), capped at 56 pt inside a 64 pt cell.
static inline double MLNotifBadgePillWidth(double textWidth) {
    double w = ceil(textWidth > 0.0 ? textWidth : 0.0) + 10.0;
    if (w < MLS_NOTIF_BADGE_MIN_W) w = MLS_NOTIF_BADGE_MIN_W;
    if (w > MLS_NOTIF_BADGE_MAX_W) w = MLS_NOTIF_BADGE_MAX_W;
    return w;
}

// The pill as Axon draws it (its iOS 13+ path, iPadOS 15.6.1): the icon drawn into a 1x1 premultiplied context, and that pixel's RGB is the pill
// colour as it is. An icon's transparent corners darken it: Tips (244, 190, 55) unpremultiplied, (211, 164, 48) with Axon.
static inline void MLNotifBadgePillRGB(const uint8_t px[4], uint8_t rgb[3]) {
    rgb[0] = px[0];
    rgb[1] = px[1];
    rgb[2] = px[2];
}

// The pill's text is white on every pill, as Axon's (its contrast test compares 0..1 values with 255 and never picks black).
static inline BOOL MLNotifBadgeNeedsDarkText(uint8_t r, uint8_t g, uint8_t b) {
    (void)r; (void)g; (void)b;
    return NO;
}

// Determines whether a CoverSheet list subview or section is Now Playing / Live Activity (which must NEVER be hidden by grouping).
static inline BOOL MLNotifIsExemptAdjunctOrActivity(NSString *className, NSString *sectionID) {
    if ([className hasPrefix:@"CSAdjunct"] || [className containsString:@"MediaControls"] ||
        [className containsString:@"MRUPlatter"] || [className containsString:@"ActivityHost"] ||
        [className hasPrefix:@"ACUIS"] || [className containsString:@"LiveActivity"]) {
        return YES;
    }
    if ([sectionID containsString:@"LiveActivity"] || [sectionID isEqualToString:@"com.apple.MediaRemoteUI"]) {
        return YES;
    }
    return NO;
}

// Returns YES only for requests eligible for grouping (never exempt adjuncts, Live Activities, or full-screen alarms).
static inline BOOL MLNotifCanGroupRequest(BOOL hasReqID, BOOL hasSecID, NSString *sectionID, BOOL requestsFullScreen) {
    if (!hasReqID || !hasSecID || requestsFullScreen) return NO;
    return !MLNotifIsExemptAdjunctOrActivity(@"", sectionID ?: @"");
}

// Fail-open invariant ("no notification may ever be lost: if our strip cannot draw, the regular list shows").
// Every condition must hold before a request may be withheld from NCNotificationStructuredListViewController.
typedef struct {
    BOOL featureActive;     // master ON, groupNotifications ON, hooks installed, not standing down
    BOOL stripMounted;      // strip is in this iPadOS's host (15-17: an arranged subview of the adjunct _stackView; 18: the list's own view)
    BOOL hostAlive;         // the host holds the strip in a live window on the main screen, laid out and usable (MacLockNotifHost.h alive())
    BOOL stripVisible;      // !strip.hidden && strip.alpha > 0.5
    BOOL stripInLiveWindow; // strip.window != nil && !strip.window.hidden
    double stripWidth;      // strip.bounds.size.width (>= 64 pt)
    double stripHeight;     // strip.bounds.size.height (>= 40 pt)
    BOOL modalSuppressed;   // passcode / today / posterSwitcher / modal / mainPageHidden
    BOOL faultInjected;     // DEBUG test fault (/tmp/msb-notif-strip-fail)
    BOOL sectionInModel;    // model holds the target section (or >= 1 group for general list ownership)
} MLNotifFailOpenFacts;

static inline const char *MLNotifFailOpenReason(MLNotifFailOpenFacts f) {
    if (!f.featureActive) return "inactive";
    if (f.faultInjected) return "fault";
    if (f.modalSuppressed) return "modal";
    if (!f.stripMounted) return "unmounted";
    if (!f.hostAlive) return "host";
    if (!f.stripVisible) return "hidden";
    if (!f.stripInLiveWindow) return "no-window";
    if (f.stripWidth < MLS_NOTIF_CELL_W) return "narrow";
    if (f.stripHeight < 40.0) return "short";
    if (!f.sectionInModel) return "missing-section";
    return "ok";
}

// Which input opens a group's options sheet (1.8.9.5: a trackpad's hold already opened the options to clear and more; its double tap should
// open them too): a finger's or a primary click's hold, as before (the cell's own long press), and now a pointer's
// secondary click -- a mouse's right button, a trackpad's two-finger click or its two-finger tap with Tap to Click. UIKit asks the strip's context
// menu interaction about every press as it goes down (common/MacLockNotifView.h); the press's buttons are noted as -[UIApplication sendEvent:]
// gets it (MacLockScreen.x). Plain C, run by tools/test-locknotif.sh.
#define MLS_NOTIF_BUTTON_SECONDARY 2L   // (UIEventButtonMaskSecondary)
// UIKit's ask for the press now down: YES once, for a press that began with the secondary button, is still down and began on that group.
// A finger (no button) or a primary click: NO -- their sheet comes from the hold.
static inline int MLNotifPressTakesSheet(long buttons, int *taken, int down, int onGroup) {
    if (!taken || *taken || !(buttons & MLS_NOTIF_BUTTON_SECONDARY) || !down || !onGroup) return 0;
    *taken = 1;
    return 1;
}
// A group let go: a tap or a primary click opens or closes it, as before; a secondary click's release is its sheet's, never an open or a close.
// (No press noted, as with VoiceOver's activate: buttons 0, it selects.)
static inline int MLNotifReleaseSelects(long buttons) { return !(buttons & MLS_NOTIF_BUTTON_SECONDARY); }

static inline BOOL MLNotifCanWithholdFromList(MLNotifFailOpenFacts f) {
    return f.featureActive
        && !f.faultInjected
        && !f.modalSuppressed
        && f.stripMounted
        && f.hostAlive
        && f.stripVisible
        && f.stripInLiveWindow
        && f.stripWidth >= MLS_NOTIF_CELL_W
        && f.stripHeight >= 40.0
        && f.sectionInModel;
}

// The strip's host per iPadOS and the host-dead rule (F50R, 1.8.9.6): pure, in their own header (the hosts' own files include it too).
#include "MacLockNotifHostKind.h"
