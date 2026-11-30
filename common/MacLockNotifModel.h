// MacLockNotifModel.h -- Grouped Lock Screen Notifications pure model & view-filter predicates (1.8.9.2).
// Foundation-only header shared by MacLockScreen.x, MSBMacLockScreenController.m, and tools/test-locknotif.m.
#pragma once
#import <Foundation/Foundation.h>

#define MLS_KEY_GROUP_NOTIFS @"groupNotifications"
#define MLS_NOTIF_CLEAR_TOMBSTONE_S 4.0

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
- (void)clearAll;
- (void)toggleSectionSelection:(NSString *)sectionID;
- (void)collapseSelection;
- (void)onCoverSheetSleep;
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

- (void)pruneExpiredTombstonesAt:(double)now {
    if (_clearedReqUntil.count) {
        NSMutableArray<NSString *> *exp = [NSMutableArray array];
        for (NSString *k in _clearedReqUntil) {
            if ([_clearedReqUntil[k] doubleValue] <= now) [exp addObject:k];
        }
        if (exp.count) [_clearedReqUntil removeObjectsForKeys:exp];
    }
    if (_clearedSecWindow.count) {
        NSMutableArray<NSString *> *expS = [NSMutableArray array];
        for (NSString *s in _clearedSecWindow) {
            NSArray<NSNumber *> *w = _clearedSecWindow[s];
            if (w.count < 2 || [w[1] doubleValue] <= now) [expS addObject:s];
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

// Packs visible matching notification cells vertically starting cleanly below the grouping strip + group bar (minTopInCV),
// eliminating hidden-cell vertical gaps while preserving smooth UIScrollView contentOffset scrolling.
static inline void MLNotifPackCellTranslations(const double *cellOriginY, const double *cellHeight, size_t count,
                                               double firstAnyCellMinY, double unscrolledFirstInCV,
                                               double minTopInCV, double gap, double *outDY) {
    if (!cellOriginY || !cellHeight || !outDY || count == 0) return;
    double headroom = (minTopInCV > unscrolledFirstInCV) ? (minTopInCV - unscrolledFirstInCV) : 0.0;
    double yCursor = firstAnyCellMinY + headroom;
    for (size_t i = 0; i < count; i++) {
        outDY[i] = round(yCursor - cellOriginY[i]);
        yCursor += cellHeight[i] + gap;
    }
}

// Formats badge count: 0 -> nil, 1..99 -> "N", >=100 -> "99+"
static inline NSString *MLNotifBadgeText(NSUInteger count) {
    if (count == 0) return nil;
    if (count > 99) return @"99+";
    return [NSString stringWithFormat:@"%lu", (unsigned long)count];
}

// Determines whether a CoverSheet list subview is Now Playing / Live Activity (which must NEVER be hidden by grouping).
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

// Returns YES if a notification cell/indicator should be hidden given current grouping state.
static inline BOOL MLNotifShouldHideCell(BOOL groupFeatureOn,
                                         NSString *className,
                                         BOOL hasNotificationRequest,
                                         NSString *cellSectionID,
                                         NSString *selectedSection) {
    if (!groupFeatureOn) return NO;
    if (MLNotifIsExemptAdjunctOrActivity(className ?: @"", cellSectionID ?: @"")) return NO;
    // Hide stock iPadOS 16-18 bottom "N Notifications" count pill while our strip owns grouping.
    if ([className hasPrefix:@"NCNotificationListCountIndicator"]) return YES;
    if (!hasNotificationRequest) return NO;
    if (!selectedSection.length) return YES; // Collapsed: hide all regular notification cells
    return ![cellSectionID isEqualToString:selectedSection];
}
