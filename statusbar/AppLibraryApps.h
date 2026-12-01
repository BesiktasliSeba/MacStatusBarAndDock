// AppLibraryApps.h -- Activity Monitor in the App Library (1.7.2 item 1, KT 30 Oct: "an actual app, like Finder, inside the App Library": an icon in
// its Utilities category and in its search; a tap opens our Activity Monitor window). Included into StatusBar.x after ActivityMonitor.h.
// Finder is an app in the Dock only by our own drawing (dock/FinderIcon.m: a view of ours in the Dock's platter, not one of SpringBoard's icons). The
// App Library has no room for a view of ours: it shows SpringBoard's own icons (SBIcon). So Activity Monitor is one of those -- a leaf icon of a class
// made here at run time from SpringBoard's SBLeafIcon (DMALIconClass): its name, a picture drawn here as Finder's face is, and a launch that opens the
// window. It is never put in the icon model, so nothing of it is saved with the Home Screen's layout, and with the tweak off it is simply not there.
// How the App Library takes it (read on iPadOS 16.7.7 and 17.5.1, the same classes on 15.7.2 from its headers; 18 to check):
//  - categories: the App Library turns its category map (SBHLibraryCategoryMap: category -> app identifiers, iPadOS's own app categories) into its
//    category folders in -[SBHLibraryCategoriesFolderDataSource reloadDataSourceUsingIcons:categoryMap:], with the icon model's leaf icons. Our icon
//    joins that set and its identifier the Utilities category (prediction category 1010 or 6002, below) right after the three apps the category
//    shows large, so its tile shows it too (DMALReload);
//  - search: the search list (SBHIconLibraryTableViewController -iconLibrary:hasUpdatedQueryResult:, main thread) takes every result of iPadOS's
//    query engine (Spotlight). Ours is added to a result whose search text matches its name -- the query's own predicate decides, as for Apple's
//    apps --: in the A-Z list of the empty search under its letter (the result's own collation: main thread only, it asserts the main queue; never a
//    result made anew for the empty search: 18.5 hydrates that one off the main queue and asserts it), in a
//    search's list sorted by the query's own comparator, and to the "No Results" one (which comes without its query: the list's own current one)
//    (DMALResults); whether ours is there follows the search field's text, also when the engine's answer for a new text is unchanged and so never
//    reaches the list (DMALEngineAnswered, 1.7.3 item 13);
//  - its icon view: its own Haptic Touch menu (Open, Add to Dock / Keep in Dock / Remove from Dock) and a drag into the Dock only (1.7.3:
//    ActMonDock.h -- nothing to delete or share, and no place on the Home Screen's pages or in a folder: it lives in the App Library, and the Dock
//    if added, or while its window is open: 1.7.7).
// Settings > Status Bar > Activity Monitor > Show in App Library (activityMonitorInLibrary, on unless switched off): DMALApplyPref.
#include "../common/ActMonDock.h"   // (the rules shared with the Mac test: the search's (1.7.3 item 13) and the Dock's (item 5))
// 1.7.5 item 7: Activity Monitor is an app icon an icon theme can change, like any app's (common/IconTheme.h): its class comes from SpringBoard's
// SBApplicationIcon -- the class a theme engine themes (SnowBoard: by -applicationBundleID, com.besiktasliseba.macstatusbar.activitymonitor) --
// and overrides no image method; its picture is our drawing, given by a data source as an app's own icon. Where that chain is not as read
// (iPadOS 18, ...) it stays the SBLeafIcon of before with its own picture methods.
#include "../common/IconTheme.h"
#include "../common/StandardRenderer.h"
#include "../common/MemoryPressure.h"
#define kDMALActMonIdentifier @"com.besiktasliseba.macstatusbar.activitymonitor"
#define kDMALActMonName @"Activity Monitor"
// iPadOS's prediction category of "Utilities": the App Library's own group 1010 (16.7.7 and 17.5.1), or the App Store's genre 6002 where a
// category is the genre itself (17.5.1 lists Social as the genre 6005, 16.7.7 as the group 1001). Neither there: the category Clock is in.
static const unsigned long long kDMALUtilitiesGroup = 1010, kDMALUtilitiesGenre = 6002;
typedef struct { CGSize size; double scale; double continuousCornerRadius; } DMALIconImageInfo;   // (SpringBoard's SBIconImageInfo, by its encoding)
static BOOL gDMALOn = NO;
static BOOL gDMALThemable = NO;   // (1.7.5: the icon is an SBApplicationIcon with our data source -- see IconTheme.h)
static Class gDMALIconClass;
static id gDMALIcon;
static __weak id gDMALDataSource;   // (the App Library's categories, last seen: reloaded when the switch changes)

// ---- the picture: an activity graph -- a dark tile, a faint grid, a green line with a soft glow over a light fill (drawn here, no image file) ----
static UIImage *DMALActMonImage(CGSize size, double scale, double radius) {
    if (!(size.width >= 4.0) || !(size.height >= 4.0) || !isfinite(size.width) || !isfinite(size.height)) return nil;
    static NSCache *cache; static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = MSBDMakeBoundedCache(16, 1024 * 1024); });
    NSString *key = [NSString stringWithFormat:@"%.1f %.1f %.1f %.2f", size.width, size.height, scale, radius];
    UIImage *hit = [cache objectForKey:key];
    if (hit) return hit;
    CGFloat sc = scale > 0.5 && scale < 5.0 ? (CGFloat)scale : [UIScreen mainScreen].scale;
    UIGraphicsImageRendererFormat *fmt = MSBDStandardRendererFormat(sc, NO);
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGFloat w = size.width, h = size.height, s = MIN(w, h);
        CGRect tile = CGRectMake((w - s) / 2.0, (h - s) / 2.0, s, s);
        CGPoint (^P)(CGFloat, CGFloat) = ^CGPoint(CGFloat x, CGFloat y) { return CGPointMake(CGRectGetMinX(tile) + s * x, CGRectGetMinY(tile) + s * y); };
        CGContextSaveGState(c);
        if (radius > 0.0) [[UIBezierPath bezierPathWithRoundedRect:tile cornerRadius:MIN(radius, s / 2.0)] addClip];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat back[] = { 0.20, 0.21, 0.23, 1,   0.04, 0.04, 0.05, 1 };
        CGGradientRef g = CGGradientCreateWithColorComponents(cs, back, NULL, 2);
        CGContextDrawLinearGradient(c, g, P(0, 0), P(0, 1), 0);
        CGGradientRelease(g);
        // the grid: three rows and five columns of hairlines
        CGContextSetLineWidth(c, MAX(0.5, s * 0.008));
        [[UIColor colorWithWhite:1.0 alpha:0.10] setStroke];
        for (int i = 1; i <= 3; i++) { CGContextMoveToPoint(c, P(0.08, 0).x, P(0, 0.2 + 0.2 * i).y); CGContextAddLineToPoint(c, P(0.92, 0).x, P(0, 0.2 + 0.2 * i).y); }
        for (int i = 1; i <= 4; i++) { CGContextMoveToPoint(c, P(0.08 + 0.168 * i, 0).x, P(0, 0.22).y); CGContextAddLineToPoint(c, P(0.08 + 0.168 * i, 0).x, P(0, 0.82).y); }
        CGContextStrokePath(c);
        // the line: a CPU graph, left to right
        static const CGFloat pts[][2] = { {0.08, 0.64}, {0.19, 0.64}, {0.26, 0.44}, {0.32, 0.70}, {0.40, 0.30}, {0.48, 0.60}, {0.55, 0.52}, {0.62, 0.67},
                                          {0.70, 0.38}, {0.78, 0.57}, {0.92, 0.57} };
        UIBezierPath *line = [UIBezierPath bezierPath];
        for (size_t i = 0; i < sizeof(pts) / sizeof(pts[0]); i++) { if (i == 0) [line moveToPoint:P(pts[i][0], pts[i][1])]; else [line addLineToPoint:P(pts[i][0], pts[i][1])]; }
        UIBezierPath *fill = [line copy];
        [fill addLineToPoint:P(0.92, 0.82)]; [fill addLineToPoint:P(0.08, 0.82)]; [fill closePath];
        CGContextSaveGState(c);
        [fill addClip];
        CGFloat green[] = { 0.20, 0.84, 0.36, 0.34,   0.20, 0.84, 0.36, 0.0 };
        g = CGGradientCreateWithColorComponents(cs, green, NULL, 2);
        CGContextDrawLinearGradient(c, g, P(0, 0.30), P(0, 0.82), 0);
        CGGradientRelease(g);
        CGContextRestoreGState(c);
        UIColor *lineColor = [UIColor colorWithRed:0.25 green:0.90 blue:0.40 alpha:1];
        line.lineWidth = MAX(1.0, s * 0.045); line.lineJoinStyle = kCGLineJoinRound; line.lineCapStyle = kCGLineCapRound;
        CGContextSetShadowWithColor(c, CGSizeZero, s * 0.05, [lineColor colorWithAlphaComponent:0.8].CGColor);
        [lineColor setStroke];
        [line stroke];
        CGColorSpaceRelease(cs);
        CGContextRestoreGState(c);
    }];
    if (img) [cache setObject:img forKey:key cost:MSBDImageByteCost(img)];
    return img;
}

// ---- the icon: SpringBoard's SBLeafIcon with our name, picture and launch (a class made at run time, each method only where SBLeafIcon has it in
// the shape it is written for) ----
static void DMALOpen(id location);
static id DMALName(id self, SEL _cmd, id location) { return kDMALActMonName; }
static id DMALName0(id self, SEL _cmd) { return kDMALActMonName; }
static id DMALImage(id self, SEL _cmd, DMALIconImageInfo info) { return DMALActMonImage(info.size, info.scale, info.continuousCornerRadius); }
static id DMALUnmasked(id self, SEL _cmd, DMALIconImageInfo info) { return DMALActMonImage(info.size, info.scale, 0.0); }
static BOOL DMALYes(id self, SEL _cmd) { return YES; }
static BOOL DMALNo(id self, SEL _cmd) { return NO; }
static id DMALNil(id self, SEL _cmd) { return nil; }
static long long DMALZero(id self, SEL _cmd) { return 0; }
static id DMALEmpty(id self, SEL _cmd) { return @[]; }
static id DMALIdent(id self, SEL _cmd) { return kDMALActMonIdentifier; }
static id DMALFilterStrings(id self, SEL _cmd) { return @[kDMALActMonName]; }
static void DMALLaunch(id self, SEL _cmd, id location, id context) { DMALOpen(location); }
static BOOL DMALPerformLaunch(id self, SEL _cmd, id location, id context) { DMALOpen(location); return YES; }
static BOOL DMALAddMethod(Class c, Class from, NSString *sel, NSString *types, IMP imp) {
    Method m = class_getInstanceMethod(from, NSSelectorFromString(sel));
    if (!m || ![DMMSWBareTypes(method_getTypeEncoding(m)) isEqualToString:types]) return NO;
    return class_addMethod(c, NSSelectorFromString(sel), imp, method_getTypeEncoding(m));
}
static Class DMALIconClass(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class leaf = objc_getClass("SBLeafIcon");
        if (!DMMSWHasMethod(leaf, @"initWithLeafIdentifier:applicationBundleID:", @"@@:@@") || !DMMSWHasMethod(leaf, @"displayNameForLocation:", @"@@:@")) {
            DMLog(@"[applib] SBLeafIcon is not as read here: Activity Monitor stays out of the App Library"); return;
        }
        BOOL themable = MSBDIconThemeShapeOK();   // (1.7.5: the app icon class a theme engine sees, its picture from our data source -- shapes only
                                                  //  here, in the constructor; the probe runs before the first icon is made, DMALIcon)
        Class base = themable ? objc_getClass("SBApplicationIcon") : leaf;
        Class c = objc_allocateClassPair(base, "DMALActivityMonitorIcon", 0);
        if (!c) return;
        leaf = base;   // (the methods below are read and replaced on the class it comes from: the leaf icon's, inherited)
        NSString *img = @"@@:{SBIconImageInfo={CGSize=dd}dd}";
        int launches = 0, images = 0;
        DMALAddMethod(c, leaf, @"displayNameForLocation:", @"@@:@", (IMP)DMALName);
        DMALAddMethod(c, leaf, @"displayName", @"@@:", (IMP)DMALName0);
        DMALAddMethod(c, leaf, @"iconLibraryQueryingAlphaSortString", @"@@:", (IMP)DMALName0);
        DMALAddMethod(c, leaf, @"iconLibraryQueryingFilterStrings", @"@@:", (IMP)DMALFilterStrings);
        DMALAddMethod(c, leaf, @"_sbhIconLibraryCollationString", @"@@:", (IMP)DMALName0);
        if (!themable) {   // (its own picture methods: SpringBoard's chain is not as read here)
            images += DMALAddMethod(c, leaf, @"iconImageWithInfo:", img, (IMP)DMALImage);
            images += DMALAddMethod(c, leaf, @"generateIconImageWithInfo:", img, (IMP)DMALImage);
            DMALAddMethod(c, leaf, @"genericIconImageWithInfo:", img, (IMP)DMALImage);
            DMALAddMethod(c, leaf, @"unmaskedIconImageWithInfo:", img, (IMP)DMALUnmasked);
        } else images = 1;   // (the picture: our data source, DMALIcon)
        DMALAddMethod(c, leaf, @"iconImageCacheIdentifier", @"@@:", (IMP)DMALIdent);
        launches += DMALAddMethod(c, leaf, @"launchFromLocation:context:", @"v@:@@", (IMP)DMALLaunch);   // (16; 17 still has it, 18: to check)
        launches += DMALAddMethod(c, leaf, @"performLaunchFromLocation:context:", @"B@:@@", (IMP)DMALPerformLaunch);   // (17)
        DMALAddMethod(c, leaf, @"isLaunchEnabled", @"B@:", (IMP)DMALYes);
        for (NSString *n in @[@"isUninstallSupported", @"canBeAddedToMultiItemDrag", @"canBeAddedToSubfolder", @"canReceiveGrabbedIcon", @"canBeReceivedByIcon", @"isTimedOut", @"isProgressPaused"])
            DMALAddMethod(c, leaf, n, @"B@:", (IMP)DMALNo);
        DMALAddMethod(c, leaf, @"badgeNumberOrString", @"@@:", (IMP)DMALNil);
        DMALAddMethod(c, leaf, @"labelAccessoryType", @"q@:", (IMP)DMALZero);
        DMALAddMethod(c, leaf, @"progressState", @"q@:", (IMP)DMALZero);
        DMALAddMethod(c, leaf, @"iTunesCategoriesOrderedByRelevancy", @"@@:", (IMP)DMALEmpty);
        if (!images || !launches) { DMLog([NSString stringWithFormat:@"[applib] SBLeafIcon has no picture (%d) or launch (%d) method as read here: Activity Monitor stays out of the App Library", images, launches]); return; }
        if (themable) MSBDIconThemeAppOverrides(c, base);   // (an app icon without an app: -application nil, not "an application icon" for SpringBoard)
        objc_registerClassPair(c);
        gDMALIconClass = c;
        gDMALThemable = themable;
        DMLog([NSString stringWithFormat:@"[applib] Activity Monitor's icon: %@ (%@)", NSStringFromClass(base), themable ? @"an app icon an icon theme can change" : @"its own picture methods"]);
    });
    return gDMALIconClass;
}
// SpringBoard's icon chain did not pass the probe after all (IconTheme.h MSBDIconThemeReady): the class gets its own picture methods, as before 1.7.5.
static void DMALThemeOff(void) {
    Class c = gDMALIconClass, from = class_getSuperclass(c);
    NSString *img = @"@@:{SBIconImageInfo={CGSize=dd}dd}";
    DMALAddMethod(c, from, @"iconImageWithInfo:", img, (IMP)DMALImage);
    DMALAddMethod(c, from, @"generateIconImageWithInfo:", img, (IMP)DMALImage);
    DMALAddMethod(c, from, @"genericIconImageWithInfo:", img, (IMP)DMALImage);
    DMALAddMethod(c, from, @"unmaskedIconImageWithInfo:", img, (IMP)DMALUnmasked);
    gDMALThemable = NO;
    DMLog(@"[applib] Activity Monitor's icon draws its own picture (SpringBoard's icon chain is not as read)");
}
static id DMALIcon(void) {
    if (gDMALIcon || !DMALIconClass()) return gDMALIcon;
    if (gDMALThemable && !MSBDIconThemeReady()) DMALThemeOff();
    // (1.7.5: its bundle identifier is its own identifier -- what a theme names its picture by, and what SpringBoard caches its picture by)
    id icon = ((id (*)(id, SEL, id, id))objc_msgSend)([gDMALIconClass alloc], NSSelectorFromString(@"initWithLeafIdentifier:applicationBundleID:"), kDMALActMonIdentifier, gDMALThemable ? kDMALActMonIdentifier : nil);
    if (icon && gDMALThemable && !MSBDIconAttachSource(icon, MSBDIconActivityMonitor, ^UIImage *(CGSize size, CGFloat scale, CGFloat radius, BOOL masked) { return DMALActMonImage(size, scale, masked ? radius : 0.0); })) {
        DMLog(@"[applib] Activity Monitor's picture source could not be added: it stays out of the App Library"); return nil;
    }
    gDMALIcon = icon;
    if (gDMALIcon) DM_FEATURE_MARK("actmon-app-library");
    return gDMALIcon;
}
static BOOL DMALIsOurs(id icon) { return gDMALIconClass && icon && [icon isKindOfClass:gDMALIconClass]; }

// A tap on it (the category's tile, its expanded list, a search result): the App Library goes, as when an app opens from it, then the window comes.
static BOOL DMAMLocationInDock(id loc);
static void DMALOpen(id location) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMALOpen(location); }); return; }
    if (DMAMLocationInDock(location)) {   // (its icon in the Dock -- kept (1.7.3), or its running entry after the Dock's apps or in its recents (1.7.7): the
                                          //  window comes, or comes forward -- back from the Dock when minimized)
        DM_FEATURE_MARK("actmon-dock-open");
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor opened from the Dock (%@)", location]);
        DMActivityMonitorOpen();
        return;
    }
    DM_FEATURE_MARK("actmon-app-library-open");
    NSString *how = DMLibraryShowCall(NO);
    DMLog([NSString stringWithFormat:@"[applib] Activity Monitor opened from the App Library (%@): the App Library goes (%@), the window comes", location, how ?: @"no call"]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMActivityMonitorOpen(); });
}

// ---- the categories (DMALReload): our identifier in Utilities, our icon among the icons the folders are made from ----
static NSArray *DMALItems(id o) {
    if ([o isKindOfClass:[NSArray class]]) return o;
    if ([o isKindOfClass:[NSOrderedSet class]]) return [o array];
    if ([o respondsToSelector:@selector(allObjects)]) return [o allObjects];
    return @[];
}
static id DMALMapWithOurs(id map) {
    SEL sorted = NSSelectorFromString(@"sortedApplicationIdentifiersForCategoryIdentifier:"), set = NSSelectorFromString(@"setSortedApplicationIdentifiers:forCategoryIdentifier:");
    SEL pidSel = NSSelectorFromString(@"predictionCategoryID");
    if (![map respondsToSelector:sorted]) return nil;
    id utilities = nil, withClock = nil;
    for (id ci in DMALItems(DMCall(map, @"categoryIdentifiers"))) {
        unsigned long long pid = [ci respondsToSelector:pidSel] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(ci, pidSel) : 0;
        if (pid == kDMALUtilitiesGroup || pid == kDMALUtilitiesGenre) { utilities = ci; break; }
        if (withClock || pid < 1000) continue;   // (an app category: not Suggestions (3), Recently Added (4) or the like)
        NSArray *its = ((id (*)(id, SEL, id))objc_msgSend)(map, sorted, ci);
        if ([its isKindOfClass:[NSArray class]] && [its containsObject:@"com.apple.mobiletimer"]) withClock = ci;
    }
    if (!utilities) utilities = withClock;
    if (!utilities) { static BOOL told; if (!told) { told = YES; DMLog(@"[applib] the App Library has no Utilities category in its map: Activity Monitor stays out of the categories"); } return nil; }
    NSArray *apps = ((id (*)(id, SEL, id))objc_msgSend)(map, sorted, utilities);
    if ([apps isKindOfClass:[NSArray class]] && [apps containsObject:kDMALActMonIdentifier]) return map;
    id m = [map respondsToSelector:@selector(mutableCopyWithZone:)] ? [map mutableCopy] : nil;
    if (![m respondsToSelector:set]) return nil;
    NSMutableArray *list = [apps isKindOfClass:[NSArray class]] ? [apps mutableCopy] : [NSMutableArray array];
    [list insertObject:kDMALActMonIdentifier atIndex:MIN((NSUInteger)3, list.count)];   // (after the three the category's tile shows large)
    ((void (*)(id, SEL, id, id))objc_msgSend)(m, set, [list copy], utilities);
    return m;
}
static id (*o_DMALReload)(id, SEL, id, id);
static id DMALReload(id self, SEL _cmd, id icons, id map) {
    gDMALDataSource = self;
    id icon = gDMALOn ? DMALIcon() : nil;
    id withOurs = icon ? DMALMapWithOurs(map) : nil;
    if (withOurs && ([icons isKindOfClass:[NSSet class]] || [icons isKindOfClass:[NSArray class]])) {
        id more = [icons isKindOfClass:[NSSet class]] ? (id)[(NSSet *)icons setByAddingObject:icon] : (id)([(NSArray *)icons containsObject:icon] ? icons : [(NSArray *)icons arrayByAddingObject:icon]);
        if ([icons isKindOfClass:[NSMutableSet class]] || [icons isKindOfClass:[NSMutableArray class]]) more = [more mutableCopy];   // (the same kind it came as)
        static BOOL told; if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[applib] Activity Monitor joins the App Library's Utilities (%lu icons, a %@)", (unsigned long)[icons count], NSStringFromClass([icons class])]); }
        return o_DMALReload(self, _cmd, more, withOurs);
    }
    return o_DMALReload(self, _cmd, icons, map);
}

// ---- the search (DMALResults): ours in a result whose search text matches its name, in its place among the rest ----
static BOOL DMALQueryMatches(id query, id icon) {
    NSString *s = DMCall(query, @"searchString");
    if (![s isKindOfClass:[NSString class]]) s = @"";
    s = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!s.length) return YES;   // (the empty search: the list of every app, A to Z)
    NSPredicate *p = DMCall(query, @"predicate");
    if ([p isKindOfClass:[NSPredicate class]]) {   // (the query's own test, as iPadOS applies it to its icons)
        @try { return [p evaluateWithObject:icon]; } @catch (id e) {}
    }
    // (no predicate to ask: each typed word starts a word of the name, any case and accents)
    NSArray *words = [kDMALActMonName componentsSeparatedByString:@" "];
    for (NSString *t in [s componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]) {
        if (!t.length) continue;
        BOOL hit = NO;
        for (NSString *w in words) if ([w rangeOfString:t options:NSAnchoredSearch | NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location == 0) { hit = YES; break; }
        if (!hit) return NO;
    }
    return YES;
}
// The A-Z list (a result with a collation, the empty search): the result's own snapshot with our item in its letter's section, in alphabetical
// place there, rebuilt with the same collation and sort -- as iPadOS lists its apps. nil when any part is not as read here.
static id DMALResultCollated(id result, id query, id icon) {
    Class rc = object_getClass(result);
    NSString *full = @"initWithQuery:icons:snapshot:collationStrategy:iconForitemIdentifier:sortMethodology:";
    id collation = DMCall(result, @"collationStrategy");
    NSDiffableDataSourceSnapshot *snap = DMCall(result, @"snapshot");
    Ivar mi = class_getInstanceVariable(rc, "_iconForItemIdentifier");   // (no getter: the result's own map, item -> icon)
    const char *mt = mi ? ivar_getTypeEncoding(mi) : NULL;
    NSDictionary *map = (mt && mt[0] == '@') ? object_getIvar(result, mi) : nil;
    SEL secSel = NSSelectorFromString(@"sectionForObject:collationStringSelector:"), titleSel = NSSelectorFromString(@"titleForSectionIdentifier:");
    if (!collation || ![snap isKindOfClass:[NSDiffableDataSourceSnapshot class]] || ![map isKindOfClass:[NSDictionary class]] || !DMMSWHasMethod(rc, full, @"@@:@@@@@Q")
        || ![collation respondsToSelector:secSel] || ![result respondsToSelector:titleSel]) return nil;
    SEL key = NSSelectorFromString(@"_sbhIconLibraryCollationString");
    if (![icon respondsToSelector:key] || ![NSThread isMainThread]) return nil;   // (the collation asserts the main queue: 16.7.7 crashed when asked on the engine's)
    NSInteger sec = ((NSInteger (*)(id, SEL, id, SEL))objc_msgSend)(collation, secSel, icon, key);
    NSArray *titles = DMCall(collation, @"sectionTitles");
    if (sec < 0 || ![titles isKindOfClass:[NSArray class]] || sec >= (NSInteger)titles.count) return nil;
    id section = nil;
    for (id sid in snap.sectionIdentifiers) if ([((id (*)(id, SEL, id))objc_msgSend)(result, titleSel, sid) isEqual:titles[sec]]) { section = sid; break; }
    if (!section) return nil;   // (no app under that letter yet: the plain way below)
    NSDiffableDataSourceSnapshot *s2 = [snap copy];
    id before = nil;
    for (id item in [s2 itemIdentifiersInSectionWithIdentifier:section]) {
        id other = map[item];
        NSString *name = [other respondsToSelector:key] ? ((id (*)(id, SEL))objc_msgSend)(other, key) : DMCall(other, @"displayName");
        if ([name isKindOfClass:[NSString class]] && [kDMALActMonName localizedStandardCompare:name] == NSOrderedAscending) { before = item; break; }
    }
    if (before) [s2 insertItemsWithIdentifiers:@[kDMALActMonIdentifier] beforeItemWithIdentifier:before];
    else [s2 appendItemsWithIdentifiers:@[kDMALActMonIdentifier] intoSectionWithIdentifier:section];
    NSMutableDictionary *m2 = [map mutableCopy]; m2[kDMALActMonIdentifier] = icon;
    unsigned long long how = [result respondsToSelector:NSSelectorFromString(@"sortMethodology")] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(result, NSSelectorFromString(@"sortMethodology")) : 0;
    NSSet *icons = DMCall(result, @"icons") ?: [NSSet set];
    return ((id (*)(id, SEL, id, id, id, id, id, unsigned long long))objc_msgSend)([rc alloc], NSSelectorFromString(full), query, [icons setByAddingObject:icon], s2, collation, [m2 copy], how);
}
// Ours is in the list exactly when the search field's text matches its name (1.7.3 item 13) -- `current`, the list's query for its field
// (DMALFieldQuery) --, not the text a result was found for: with keys ~25 ms apart the engine's answer comes back for a text already typed over
// ("a" while the field says "actx", 18.5), or inside the list's own call for a new text. The result keeps its own query (the list's own rule for
// which text it shows a result for).
static id DMALResultWithOurs(id result, id current) {
    id icon = DMALIcon(), query = DMCall(result, @"query");
    SEL nq = NSSelectorFromString(@"isNullQueryResult");
    BOOL empty = [result respondsToSelector:nq] && ((BOOL (*)(id, SEL))objc_msgSend)(result, nq);
    if (!query || empty) query = current;   // (nothing found: no query with it -- the list's own current one)
    id decide = current ?: query;
    NSSet *icons = DMCall(result, @"icons");
    if (![icons isKindOfClass:[NSSet class]]) icons = [NSSet set];
    if (!icon || !query || !decide || [icons containsObject:icon] || !DMALQueryMatches(decide, icon)) return nil;
    id r = empty ? nil : DMALResultCollated(result, query, icon);
    // The empty search (the A-Z list) only ever gets ours in the engine's own result, in its letter's section (above): a result made anew for it
    // hydrates the A-Z collation, which 18.5 runs off the main queue and asserts so (+[SBHIconLibraryQueryResult _hydrateSnapshot:...]:
    // BSDispatchQueueAssertNotMain) -- SpringBoard crashed when the search field was cleared after a text that found nothing (A12Z, 31 Oct),
    // as the list's "nothing found" result then came back for the empty text. The engine's own A-Z result follows the clearing anyway. (Neither the
    // result's text nor the list's may be empty for a result made anew.)
    if (!r && !MSBDALMayMakeAnew(DMCall(query, @"searchString"), DMCall(decide, @"searchString"))) return nil;
    if (!r) {   // (a search's own list: every icon sorted by the query's own comparator, ours among them)
        Class rc = objc_getClass("SBHIconLibraryQueryResult");
        if (!DMMSWHasMethod(rc, @"initWithQuery:icons:sortComparator:", @"@@:@@@?")) return nil;
        r = ((id (*)(id, SEL, id, id, id))objc_msgSend)([rc alloc], NSSelectorFromString(@"initWithQuery:icons:sortComparator:"), query, [icons setByAddingObject:icon], DMCall(query, @"comparator"));
    }
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        NSDiffableDataSourceSnapshot *sn = DMCall(r, @"snapshot");
        DMLog([NSString stringWithFormat:@"[applib] search '%@': Activity Monitor added (%@): %lu sections, %lu items, collation %@", DMCall(query, @"searchString"),
            empty ? @"to a result with nothing found" : (DMCall(result, @"collationStrategy") ? @"in its letter's section" : @"sorted by the query"),
            (unsigned long)sn.numberOfSections, (unsigned long)sn.numberOfItems, DMCall(r, @"collationStrategy") ? @"yes" : @"no"]);
    }
#endif
    return r;
}
// The search list (SBHIconLibraryTableViewController) takes each result on the main thread; it keeps the query it asked for (_currentQuery).
static id DMALIvarObj(id o, const char *name) {
    Ivar iv = o ? class_getInstanceVariable(object_getClass(o), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    return (t && t[0] == '@') ? object_getIvar(o, iv) : nil;
}
static BOOL gDMALShown = NO;   // (the list's last result had ours: DMALEngineAnswered)
static __weak id gDMALAsked;   // (the query the list is asking for right now: its result can come back inside that call, before the list keeps it)
static __weak id gDMALList;    // (the App Library's search list: the engine's answers are checked against its field, DMALEngineAnswered)
static void (*o_DMALResults)(id, SEL, id, id);
#if DEBUG
static NSString *DMALText(id query) { id t = DMCall(query, @"searchString"); return [t isKindOfClass:[NSString class]] ? t : @""; }
#endif
// The text the list stands for: its search field's, as the list makes its query from it (-_queryForCurrentSearchTextField) -- not the query the list
// keeps (_currentQuery: it takes each result's own query, a late one's too, so it can lag behind the field); else the one it is asking for right
// now, else the one it keeps.
static id DMALFieldQuery(id list) {
    static int has = -1;
    if (has < 0 && list) has = DMMSWHasMethod(object_getClass(list), @"_queryForCurrentSearchTextField", @"@@:");
    id q = nil;
    if (has == 1) @try { q = ((id (*)(id, SEL))objc_msgSend)(list, NSSelectorFromString(@"_queryForCurrentSearchTextField")); } @catch (id e) { q = nil; }
    return q ?: (gDMALAsked ?: DMALIvarObj(list, "_currentQuery"));
}
static void DMALResults(id self, SEL _cmd, id library, id result) {
    id withOurs = nil;
    if ([NSThread isMainThread]) gDMALList = self;
    if (gDMALOn && [NSThread isMainThread]) @try { withOurs = DMALResultWithOurs(result, DMALFieldQuery(self)); } @catch (id e) { withOurs = nil; }
    if ([NSThread isMainThread]) { id shownIcons = DMCall(withOurs ?: result, @"icons"); gDMALShown = gDMALIcon && [shownIcons isKindOfClass:[NSSet class]] && [shownIcons containsObject:gDMALIcon]; }
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        SEL nq = NSSelectorFromString(@"isNullQueryResult");
        BOOL null = [result respondsToSelector:nq] && ((BOOL (*)(id, SEL))objc_msgSend)(result, nq);
        DMLog([NSString stringWithFormat:@"[alsearch] result for \"%@\" (list's text \"%@\"): %@%lu icons, main %d -> shown with Activity Monitor %d",
               DMALText(DMCall(result, @"query")), DMALText(DMALIvarObj(self, "_currentQuery")), null ? @"nothing found, " : @"", (unsigned long)[DMCall(result, @"icons") count], [NSThread isMainThread], gDMALShown]);
    }
#endif
    o_DMALResults(self, _cmd, library, withOurs ?: result);
}
// The list asks for a new text: kept as the one being asked for while the list's call runs (a result can come back inside it).
static BOOL (*o_DMALExecute)(id, SEL, id);
static BOOL DMALExecute(id self, SEL _cmd, id query) {
    id was = gDMALAsked; gDMALAsked = query;
    BOOL r = o_DMALExecute(self, _cmd, query);
    gDMALAsked = was;
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[alsearch] query \"%@\" asked (%d)", DMALText(query), r]);
#endif
    if ([NSThread isMainThread]) gDMALList = self;
    return r;
}

#if DEBUG
// (debug, item 13: what the library passes on to the list)
static void (*o_DMALDbgDispatch)(id, SEL, id);
static void DMALDbgDispatch(id self, SEL _cmd, id result) {
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[alsearch] library dispatches \"%@\" (%lu icons)", DMALText(DMCall(result, @"query")), (unsigned long)[DMCall(result, @"icons") count]]);
    o_DMALDbgDispatch(self, _cmd, result);
}
#endif
// The engine's answer to the library: the list hears only of a changed one, so an unchanged answer for a new text -- nothing found after nothing found
// ("act" -> "actx", 16.7.7 and 18.5), the same apps for "Ac" and "Act" (15.6.1 lost ours with keys ~25 ms apart) -- left the list showing ours for a
// text that no longer matches it, or without ours for one that does. The shared rule (common/ActMonDock.h MSBDALGiveAnswer) decides when the list
// is given the answer anyway, through DMALResults (ours by the field's text) -- at the moment the engine answers that text, never on a guess.
static void DMALEngineAnswered(id library, id result) {
    id list = gDMALList, icon = gDMALIcon;
    if (!gDMALOn || !list || !icon || !result || DMALIvarObj(list, "_library") != library) return;
    id field = DMALFieldQuery(list);
    SEL nq = NSSelectorFromString(@"isNullQueryResult");
    BOOL nothing = [result respondsToSelector:nq] && ((BOOL (*)(id, SEL))objc_msgSend)(result, nq);
    if (!field || !MSBDALGiveAnswer(nothing, DMCall(DMCall(result, @"query"), @"searchString"), DMCall(field, @"searchString"), DMALQueryMatches(field, icon), gDMALShown)) return;
    DM_FEATURE_MARK("actmon-search-answer");
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[alsearch] the engine's unchanged answer for \"%@\" given to the list (Activity Monitor %@)", DMALText(field), gDMALShown ? @"no longer matches" : @"matches now"]);
#endif
    DMALResults(list, NSSelectorFromString(@"iconLibrary:hasUpdatedQueryResult:"), library, result);
}
static void (*o_DMALEngine)(id, SEL, id, id);
static void DMALEngine(id self, SEL _cmd, id engine, id result) {
    o_DMALEngine(self, _cmd, engine, result);
    __weak id wl = self; id r = result;
    if ([NSThread isMainThread]) DMALEngineAnswered(self, result);   // (after the library's own dispatch: a changed answer has reached the list through DMALResults)
    else dispatch_async(dispatch_get_main_queue(), ^{ id l = wl; if (l) DMALEngineAnswered(l, r); });
}
static BOOL DMALHook(NSString *cls, NSString *sel, NSString *types, IMP repl, IMP *orig) {
    Class c = objc_getClass(cls.UTF8String);
    if (!DMMSWHasMethod(c, sel, types)) { DMLog([NSString stringWithFormat:@"[applib] -[%@ %@] is not as read here: not hooked", cls, sel]); return NO; }
    MSHookMessageEx(c, NSSelectorFromString(sel), repl, orig);
    return YES;
}
#include "ActMonDock.h"   // (Activity Monitor in the Dock, 1.7.3 item 5)

// ---- its icon view: its own menu, and a drag only into the Dock (ActMonDock.h) ----
// Its Haptic Touch menu (1.7.3 item 5, KT: Open, Add to Dock / Remove from Dock): SpringBoard's own menu for the icon -- its preview and look --
// with our rows in place of SpringBoard's (an app's would be its shortcuts, Share and Remove App: none of them is Activity Monitor's).
static id (*o_DMALMenuConfig)(id, SEL, id, CGPoint);
static id DMALMenuConfig(id self, SEL _cmd, id interaction, CGPoint p) {
    if (!DMALIsOurs(DMCall(self, @"icon"))) return o_DMALMenuConfig(self, _cmd, interaction, p);
    id cfg = o_DMALMenuConfig(self, _cmd, interaction, p);
    UIContextMenuActionProvider provider = nil; @try { provider = [cfg valueForKey:@"actionProvider"]; } @catch (id e) {}
    if (!cfg || !provider) { static BOOL told; if (!told) { told = YES; DMLog(@"[applib] SpringBoard gives Activity Monitor's icon no menu here: none"); } return nil; }
    id location = DMCall(self, @"location");
    UIContextMenuActionProvider ours = ^UIMenu *(NSArray<UIMenuElement *> *suggested) { return DMAMMenu(location); };
    @try { [cfg setValue:ours forKey:@"actionProvider"]; } @catch (id e) { return nil; }
    DM_FEATURE_MARK("actmon-menu");
    return cfg;
}
static BOOL (*o_DMALCanDrag)(id, SEL);
static BOOL DMALCanDrag(id self, SEL _cmd) {
    if (DMALIsOurs(DMCall(self, @"icon"))) return gDMAMReady && gDMALOn && o_DMALCanDrag(self, _cmd);   // (into the Dock only: the root folder refuses it in any other list)
    return o_DMALCanDrag(self, _cmd);
}

// Settings > Status Bar > Activity Monitor > Show in App Library (DMLoadPrefs). The hooks go in the first time it is on; a change reloads the App
// Library's categories (its search list asks again by itself).
static void DMALApplyPref(BOOL want) {
    static BOOL hooked = NO;
    if (want && !hooked && DMALIconClass()) {
        hooked = YES;
        BOOL a = DMALHook(@"SBHLibraryCategoriesFolderDataSource", @"reloadDataSourceUsingIcons:categoryMap:", @"@@:@@", (IMP)DMALReload, (IMP *)&o_DMALReload);
        BOOL b = DMALHook(@"SBHIconLibraryTableViewController", @"iconLibrary:hasUpdatedQueryResult:", @"v@:@@", (IMP)DMALResults, (IMP *)&o_DMALResults)
              && DMALHook(@"SBHIconLibraryTableViewController", @"_executeQuery:", @"B@:@", (IMP)DMALExecute, (IMP *)&o_DMALExecute);
        DMALHook(@"SBIconView", @"contextMenuInteraction:configurationForMenuAtLocation:", @"@@:@{CGPoint=dd}", (IMP)DMALMenuConfig, (IMP *)&o_DMALMenuConfig);
        DMALHook(@"SBIconView", @"canBeginDrags", @"B@:", (IMP)DMALCanDrag, (IMP *)&o_DMALCanDrag);
        BOOL c = DMALHook(@"SBHTableViewIconLibrary", @"engine:queryResultsWereUpdated:", @"v@:@@", (IMP)DMALEngine, (IMP *)&o_DMALEngine);   // (1.7.3 item 13)
#if DEBUG
        DMALHook(@"SBHTableViewIconLibrary", @"_dispatchQueryResult:", @"v@:@", (IMP)DMALDbgDispatch, (IMP *)&o_DMALDbgDispatch);
#endif
        DMLog([NSString stringWithFormat:@"[applib] Activity Monitor in the App Library: categories %@, search %@, the engine's unchanged answers %@", a ? @"hooked" : @"NOT hooked", b ? @"hooked" : @"NOT hooked", c ? @"hooked" : @"NOT hooked"]);
    }
    BOOL on = want && hooked;
    if (on == gDMALOn) return;
    gDMALOn = on;
    id ds = gDMALDataSource;
    if (ds && [ds respondsToSelector:NSSelectorFromString(@"reloadData")]) dispatch_async(dispatch_get_main_queue(), ^{ ((id (*)(id, SEL))objc_msgSend)(ds, NSSelectorFromString(@"reloadData")); });
    DMLog([NSString stringWithFormat:@"[applib] Activity Monitor in the App Library %@", on ? @"on" : @"off"]);
    DMAMApply(on);   // (the Dock follows: its hooks the first time, out of the Dock when off -- the record kept --, back when on; ActMonDock.h)
}

// ---- iPadOS 18's controls gallery: the sections of our controls (1.7.6 items 1, 3) ----
// "Add a Control" lists every control that is not in one of Apple's own sections under its app: RAM & CPU's app is Activity Monitor, SSH's is Settings
// (their module settings, common/CCModuleRegister.h -- made as Apple's DefaultModuleSettings.plist makes theirs). Each app's section is an
// SBHApplicationWidgetCollection (SpringBoardHome) made by the gallery manager in ControlCenterUIServices with a bare leaf icon of its own
// (-initWithIcon:galleryItems:vendorName:uniqueIdentifier:; for a module's section without even the app's identifier), and the section's header
// (-[SBHAddWidgetSheetViewController collectionView:cellForItemAtIndexPath:itemIdentifier:], 18.5) shows: the section's own image when it has one
// (Apple's named sections, -initWithCustomImage:...), else the image of its type, else the INSTALLED app's icon for the icon's applicationBundleID
// (SBHGetApplicationIconImageWithTraitCollection) -- and as its title the icon's name, else the first control's app name. The section holds its
// icon and its image only weakly. Ours came as a blank icon titled "RAM & CPU" and one titled "Settings" (third-party modules: a blank one titled
// "SpringBoard"; A12Z, 1 Nov). So:
//  - Activity Monitor (RAM & CPU): no app is installed under its identifier, so the section is made as Apple makes its own named sections, with its
//    own image -- our Activity Monitor icon (the App Library's picture) -- and its name (nothing installed, nothing in LaunchServices).
//    Independent of Show in App Library: the control belongs to Activity Monitor either way -- its module settings ask this part
//    (MSBDCCActivityMonitorSectionReady: this hook is in), not the App Library's icon class, which exists only while that setting is on (with it
//    off RAM & CPU stayed with SpringBoard, and SpringBoard's whole section, other tweaks' controls too, was named Activity Monitor: 1.7.6 review).
//    Only the section made for Activity Monitor (common/CCModuleList.h, MSBDCCGallerySectionIsActivityMonitor): never SpringBoard's.
//  - Settings (SSH): the Settings app's icon from SpringBoard's own icon model (its name; the installed Settings app's picture). Settings' icon on one section only: the
//    sheet takes a section's app for its identity, and two sections of one app made it throw (A12Z 18.5, 4 Nov).
//  - Our Mac tiles (1.8.1, offered only with the Mac layout in force: common/CCModuleRegister.h): the gallery makes a section per module; they are shown as one, with a
//    picture and a name of their own (DMALGalleryMerged, DMALMacTilesImage).
// Every other section is made as the gallery makes it.
static NSArray *DMALGalleryModules(id items) {   // (the module identifiers of a gallery section's controls; [NSNull null] for one without)
    if (![items isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray *out = [NSMutableArray array];
    for (id i in (NSArray *)items) {
        id m = [i respondsToSelector:NSSelectorFromString(@"moduleIdentifier")] ? DMCall(i, @"moduleIdentifier") : nil;
        [out addObject:[m isKindOfClass:[NSString class]] ? m : [NSNull null]];
    }
    return out;
}
static NSString *DMALGalleryOurs(NSArray *modules) {   // (the control of ours a gallery section holds; nil for every other section)
    for (id m in modules) if ([m isEqual:kMSBDCCModuleID] || [m isEqual:kMSBDCCSSHModuleID]) return m;
    return nil;
}
#define kDMALMacTilesName @"Mac Control Center"
#define kDMALMacTilesSectionID @"3F0C8A5E-71B2-4C6D-9A1E-5D2E8B7F4C10"   // (its identity in the sheet: ours, the same each time)
static UIImage *DMALMacTilesImage(void) {   // (kept here: a section holds its image only weakly, as RAM & CPU's)
    static UIImage *picture;
    if (picture) return picture;
    CGSize size = CGSizeMake(40.0, 40.0);
    UIGraphicsImageRendererFormat *fmt = MSBDStandardRendererFormat([UIScreen mainScreen].scale, NO);
    UIImage *symbol = [[UIImage systemImageNamed:@"switch.2" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightSemibold]] imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
    picture = [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height) cornerRadius:9.0] addClip];
        [[UIColor colorWithWhite:0.30 alpha:1.0] setFill];
        UIRectFill(CGRectMake(0, 0, size.width, size.height));
        CGSize n = symbol.size;
        [symbol drawInRect:CGRectMake((size.width - n.width) / 2.0, (size.height - n.height) / 2.0, n.width, n.height)];
    }];
    return picture;
}
static __thread BOOL tDMALMakingOurs;   // (our own -initWithCustomImage:... comes back through here: made as asked then)
// (noinline: its own range in the release crash map, test-crashstep -- Control Center Style's, while DMALCollIcon that may call it is Show in App Library's)
__attribute__((noinline)) static id DMALMacTilesSection(id section, NSArray *items, id vendor) {   // (`section`: allocated; nil when it cannot be made so)
    SEL custom = NSSelectorFromString(@"initWithCustomImage:iconBackgroundColor:displayName:galleryItems:vendorName:uniqueIdentifier:");
    UIImage *picture = DMALMacTilesImage();
    if (!picture || ![section respondsToSelector:custom]) return nil;
    tDMALMakingOurs = YES;
    id made = ((id (*)(id, SEL, id, id, id, id, id, id))objc_msgSend)(section, custom, picture, nil, kDMALMacTilesName, items, vendor, kDMALMacTilesSectionID);
    tDMALMakingOurs = NO;
    return made;
}
// The sections Control Center adds to the gallery (-[CCUIPagingViewController customApplicationWidgetCollectionsForControlsGalleryViewController:], 18.5): our Mac tiles' as one, in the panel's order.
// Only with the Mac layout in force (they are offered only then, CCModuleRegister.h): iPadOS's style has nothing of this, so the crash guard's Control Center Style really removes it (tools/crashmap-rules.txt).
__attribute__((visibility("default"))) BOOL MSBDCCMacLayoutInForce(void);   // (CC18Shape.h)
static id (*o_DMALGalleryMerged)(id, SEL, id);
static id DMALGalleryMerged(id self, SEL _cmd, id gallery) {
    id all = o_DMALGalleryMerged(self, _cmd, gallery);
    if (!MSBDCCMacLayoutInForce() || ![all isKindOfClass:[NSArray class]]) return all;
    NSMutableArray *rest = [NSMutableArray array], *items = [NSMutableArray array];
    id vendor = nil;
    for (id c in (NSArray *)all) {
        NSArray *its = DMCall(c, @"widgetDescriptors");
        if (MSBDCCGallerySectionIsMacTiles(DMALGalleryModules(its))) { [items addObjectsFromArray:its]; if (!vendor) vendor = DMCall(c, @"vendorName"); }
        else [rest addObject:c];
    }
    if (!items.count) return all;
    [items sortUsingComparator:^NSComparisonResult(id a, id b) { NSInteger x = MSBDCCMacTileOrder(DMCall(a, @"moduleIdentifier")), y = MSBDCCMacTileOrder(DMCall(b, @"moduleIdentifier")); return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame; }];
    id section = DMALMacTilesSection([NSClassFromString(@"SBHApplicationWidgetCollection") alloc], items, vendor);
    if (!section) return all;
    [rest addObject:section];
    DM_FEATURE_MARK("cc-mac-tiles-gallery");
    DMLog([NSString stringWithFormat:@"[applib] Control Center's gallery: our %lu Mac tiles in one section", (unsigned long)items.count]);
    return rest;
}
static BOOL gDMALGalleryReady;   // (DMALGalleryIconInit's hook is in: RAM & CPU's module settings give it Activity Monitor as its app)
__attribute__((visibility("default"))) BOOL MSBDCCActivityMonitorSectionReady(void) { return gDMALGalleryReady; }   // (kMSBDCCActivityMonitorSectionFn)
static id (*o_DMALCollIcon)(id, SEL, id, id, id, id);
static id DMALCollIcon(id self, SEL _cmd, id icon, id items, id vendor, id uid) {
    static Class leaf; if (!leaf) leaf = objc_getClass("SBLeafIcon");
    // (a section is made again from the one shown -- with its icon, nil for a named one, and its name set afterwards: ours is made with its own
    //  image each time, A12Z)
    BOOL bare = !tDMALMakingOurs && (!icon || (object_getClass(icon) == leaf && !DMCall(icon, @"activeDataSource")));
    NSArray *modules = bare ? DMALGalleryModules(items) : nil;
    NSString *ours = DMALGalleryOurs(modules);
    if (!icon && MSBDCCGallerySectionIsMacTiles(modules)) {   // (the section of DMALGalleryMerged made again from the one shown)
        id made = DMALMacTilesSection(self, items, vendor);
        if (made) return made;
    }
#if DEBUG
    if (ours) DMLog([NSString stringWithFormat:@"[ccgallery] made: %@ icon %@ leaf %@ app %@ vendor %@ uid %@ controls %@", ours, icon ? NSStringFromClass([icon class]) : @"none", DMCall(icon, @"leafIdentifier"), DMCall(icon, @"applicationBundleID"), vendor, uid, [modules componentsJoinedByString:@" "]]);
#endif
    SEL custom = NSSelectorFromString(@"initWithCustomImage:iconBackgroundColor:displayName:galleryItems:vendorName:uniqueIdentifier:");
    if ([ours isEqualToString:kMSBDCCModuleID] && [self respondsToSelector:custom]
        && MSBDCCGallerySectionIsActivityMonitor(icon ? DMCall(icon, @"applicationBundleID") : nil, modules)) {
        // (kept here: a section holds its image only weakly, as its icon -- Apple's are UIKit's own symbol images, kept by UIKit; one made only for it
        //  was gone before its header was drawn: a blank icon, A12Z)
        static UIImage *picture;
        if (!picture) picture = DMALActMonImage(CGSizeMake(40.0, 40.0), [UIScreen mainScreen].scale, 9.0);   // (an app icon's size in the header, its corners)
        if (picture) {
            DM_FEATURE_MARK("actmon-cc-gallery");
            DMLog(@"[applib] Control Center's gallery: RAM & CPU's section made as Activity Monitor, with its picture");
            tDMALMakingOurs = YES;
            id made = ((id (*)(id, SEL, id, id, id, id, id, id))objc_msgSend)(self, custom, picture, nil, kDMALActMonName, items, vendor, uid);   // (it comes back here with no icon)
            tDMALMakingOurs = NO;
            return made;
        }
    } else if ([ours isEqualToString:kMSBDCCSSHModuleID]) {
        id model = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"model");
        SEL byID = NSSelectorFromString(@"applicationIconForBundleIdentifier:");
        id settings = [model respondsToSelector:byID] ? ((id (*)(id, SEL, id))objc_msgSend)(model, byID, kMSBDCCSettingsAppID) : nil;
        if (settings) {
            DM_FEATURE_MARK("ssh-cc-gallery");
            DMLog([NSString stringWithFormat:@"[applib] Control Center's gallery: SSH's section made with Settings' own icon (%@)", NSStringFromClass([settings class])]);
            icon = settings;
        }
    }
    return o_DMALCollIcon(self, _cmd, icon, items, vendor, uid);
}
#if DEBUG
// ccgallery (debug trigger): every app section of an open "Add a Control" sheet, as the sheet holds them -- read-only
static NSMutableSet *gDMALGallerySeen;   // (one dump: each sheet once)
static void DMALGalleryDumpView(UIView *v, int depth) {
    if (depth > 40) return;
    for (UIResponder *r = v.nextResponder; r; r = r.nextResponder) {
        if (![NSStringFromClass([r class]) containsString:@"AddSheetViewController"] && ![NSStringFromClass([r class]) containsString:@"AddWidgetSheetViewController"]) continue;
        NSMutableSet *seen = gDMALGallerySeen;
        NSValue *key = [NSValue valueWithNonretainedObject:r];
        if ([seen containsObject:key]) break;
        [seen addObject:key];
        for (NSString *ivar in @[@"_applicationWidgetCollections", @"_customApplicationWidgetCollections", @"_favoredApplicationWidgetCollections"]) {
            Ivar iv = class_getInstanceVariable([r class], ivar.UTF8String);
            id list = iv ? object_getIvar(r, iv) : nil;
            if (![list respondsToSelector:@selector(count)]) continue;
            DMLog([NSString stringWithFormat:@"[ccgallery] %@ %@: %lu", NSStringFromClass([r class]), ivar, (unsigned long)[list count]]);
            for (id c in list) {
                id icon = DMCall(c, @"icon");
                DMLog([NSString stringWithFormat:@"[ccgallery]   %p \"%@\" icon %@ leaf %@ app %@ type %@ own image %d uid %@ coll %@ container %@ iconapp %@ vendor %@ controls %@", c, DMCall(c, @"displayName"), icon ? NSStringFromClass([icon class]) : @"none", icon ? DMCall(icon, @"leafIdentifier") : nil, icon ? DMCall(icon, @"applicationBundleID") : nil, DMCall(c, @"typeIdentifier"), DMCall(c, @"customImage") != nil, DMCall(c, @"uniqueIdentifier"), DMCall(c, @"collectionIdentifier"), DMCall(c, @"containerName"), DMCall(c, @"iconImageApplicationBundleIdentifier"), DMCall(c, @"vendorName"), [DMALGalleryModules(DMCall(c, @"widgetDescriptors")) componentsJoinedByString:@" "]]);
            }
        }
        break;
    }
    for (UIView *s in v.subviews) DMALGalleryDumpView(s, depth + 1);
}
static void DMALGalleryDump(void) {
    gDMALGallerySeen = [NSMutableSet set];
    for (UIWindow *w in DMAllWindows()) DMALGalleryDumpView(w, 0);
    DMLog(@"[ccgallery] done");
}
#endif
static void DMALGalleryIconInit(void) {   // (SpringBoard's start, iPadOS 18 and later: the gallery is 18's)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 18) return;
    gDMALGalleryReady = DMALHook(@"SBHApplicationWidgetCollection", @"initWithIcon:galleryItems:vendorName:uniqueIdentifier:", @"@@:@@@@", (IMP)DMALCollIcon, (IMP *)&o_DMALCollIcon);
    DMALHook(@"CCUIPagingViewController", @"customApplicationWidgetCollectionsForControlsGalleryViewController:", @"@@:@", (IMP)DMALGalleryMerged, (IMP *)&o_DMALGalleryMerged);
}
