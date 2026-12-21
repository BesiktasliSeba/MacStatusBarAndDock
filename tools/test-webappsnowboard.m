// test-webappsnowboard.m -- 331 (NF-1 on iPads that run SnowBoard): before each reload pass SpringBoard drops SnowBoard's kept (masked) pictures
// of exactly the web app whose icon changed (statusbar/MSBDWebAppDock.m WDSnowBoardForget, WDSBSizes, WDSBTake, called by WDShowNewIcon), through
// SnowBoard's own key maker, for every size SpringBoard asks it for: each image cache's and each shown view's -iconImageInfo (a zero scale is
// the screen's, as SnowBoard reads it) and the default icon size in pixels. Another app's entries, SnowBoard's other entries and a size nobody
// asks stay; without SnowBoard, or with another shape of it, nothing is done. The real functions are cut out of MSBDWebAppDock.m by
// tools/test-webappsnowboard.sh (one-sb.inc; in the test's copy only, SnowBoard's class name is the test's gLoaderName) and run here on the Mac
// (Mac Catalyst UIKit) with stand-ins of SnowBoard's loader (its key maker in SnowBoard's own format, read from SnowBoardBase.dylib 1.5.37:
// "%@-%@-%f" of the id, NSStringFromCGSize and the scale) and of SpringBoard's icon controller, icon manager, image caches and icon views.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <string.h>

static int fails = 0, checks = 0;
static void check(BOOL ok, NSString *what) { checks++; if (!ok) { fails++; printf("FAIL  %s\n", what.UTF8String); } }
static NSMutableArray<NSString *> *gOrder;
static void Note(NSString *what) { [gOrder addObject:what]; }

struct SBIconImageInfo { CGSize size; CGFloat scale; CGFloat continuousCornerRadius; };   // (its type string: {SBIconImageInfo={CGSize=dd}dd})
static struct SBIconImageInfo Info(CGFloat w, CGFloat h, CGFloat s) { struct SBIconImageInfo i = { { w, h }, s, 12 }; return i; }

// ---- SnowBoard's loader (stand-ins) ----
static NSCache *gMasked;
static BOOL gForeignKeys;   // (a key maker that hands out keys of another id: never removed)
static NSString *SBKey(NSString *ident, CGSize size, double scale) { return [NSString stringWithFormat:@"%@-%@-%f", ident, NSStringFromCGSize(size), scale]; }
@interface SnowBoardThemeLoader : NSObject
@end
@implementation SnowBoardThemeLoader
+ (instancetype)sharedInstance { static SnowBoardThemeLoader *s; if (!s) s = [self new]; return s; }
- (NSCache *)maskedCachedIcons { return gMasked; }
+ (NSString *)cachedMaskImageKeyWithIdentifier:(NSString *)ident andSize:(CGSize)size andScale:(double)scale {
    return SBKey(gForeignKeys ? @"com.apple.tips" : ident, size, scale);   // (Tips has entries in the cache: they must stay)
}
@end
@interface TLoaderOtherShape : NSObject   // (its key maker takes a float scale: another SnowBoard)
@end
@implementation TLoaderOtherShape
+ (instancetype)sharedInstance { static TLoaderOtherShape *s; if (!s) s = [self new]; return s; }
- (NSCache *)maskedCachedIcons { return gMasked; }
+ (NSString *)cachedMaskImageKeyWithIdentifier:(NSString *)ident andSize:(CGSize)size andScale:(float)scale { Note(@"other shape asked"); return SBKey(ident, size, scale); }
@end
@interface TLoaderNoCache : NSObject   // (its cache is not an NSCache)
@end
@implementation TLoaderNoCache
+ (instancetype)sharedInstance { static TLoaderNoCache *s; if (!s) s = [self new]; return s; }
- (NSDictionary *)maskedCachedIcons { return @{}; }
+ (NSString *)cachedMaskImageKeyWithIdentifier:(NSString *)ident andSize:(CGSize)size andScale:(double)scale { Note(@"no-cache asked"); return SBKey(ident, size, scale); }
@end
// SnowBoard 2.0's shape: the same loader with its icon snapshot and that snapshot's own per-app drop
@interface TSnapshot : NSObject
@property (nonatomic, strong) NSMutableArray<NSString *> *dropped;
@end
@implementation TSnapshot
- (void)invalidateStockIconForIdentifier:(NSString *)ident { [self.dropped addObject:ident]; Note([NSString stringWithFormat:@"stock %@", ident]); }
@end
static TSnapshot *gSnapshot;
@interface TLoader20 : NSObject
@end
@implementation TLoader20
+ (instancetype)sharedInstance { static TLoader20 *s; if (!s) s = [self new]; return s; }
- (NSCache *)maskedCachedIcons { return gMasked; }
- (TSnapshot *)iconSnapshot { return gSnapshot; }
+ (NSString *)cachedMaskImageKeyWithIdentifier:(NSString *)ident andSize:(CGSize)size andScale:(double)scale { return SBKey(ident, size, scale); }
@end
@interface TLoaderSnapshotOnly : NSObject   // (a SnowBoard with only the snapshot's drop)
@end
@implementation TLoaderSnapshotOnly
+ (instancetype)sharedInstance { static TLoaderSnapshotOnly *s; if (!s) s = [self new]; return s; }
- (TSnapshot *)iconSnapshot { return gSnapshot; }
@end
@interface TSnapshotOtherShape : NSObject
@end
@implementation TSnapshotOtherShape
- (BOOL)invalidateStockIconForIdentifier:(NSString *)ident { Note(@"stock other shape"); return YES; }
@end
@interface TLoaderSnapshotOtherShape : NSObject
@end
@implementation TLoaderSnapshotOtherShape
+ (instancetype)sharedInstance { static TLoaderSnapshotOtherShape *s; if (!s) s = [self new]; return s; }
- (id)iconSnapshot { return [TSnapshotOtherShape new]; }
@end
static const char *gLoaderName = "SnowBoardThemeLoader";

// ---- SpringBoard (stand-ins) ----
@interface SBHIconImageCache : NSObject
@property (nonatomic) struct SBIconImageInfo iconImageInfo;
@end
@implementation SBHIconImageCache
@end
static SBHIconImageCache *Cache(CGFloat w, CGFloat h, CGFloat s) { SBHIconImageCache *c = [SBHIconImageCache new]; c.iconImageInfo = Info(w, h, s); return c; }
@interface SBIconView : UIView
@property (nonatomic, strong) id icon;
@property (nonatomic) struct SBIconImageInfo iconImageInfo;
@property (nonatomic, strong) SBHIconImageCache *iconImageCache;
@end
static CGSize gDefault = { 68, 68 };
@implementation SBIconView
+ (CGSize)defaultIconImageSize { return gDefault; }
@end
@interface TViewOtherShape : UIView   // (an -iconImageInfo of another shape: never read)
@property (nonatomic, strong) id icon;
@property (nonatomic) CGSize iconImageInfo;
@end
@implementation TViewOtherShape
@end
@interface TIcon : NSObject
@property (nonatomic, copy) NSString *applicationBundleID;
@property (nonatomic, copy) NSString *watch;   // (at its reload: are the app's SnowBoard entries already gone?)
@end
@implementation TIcon
- (void)reloadIconImage {
    NSUInteger left = 0;
    for (NSString *k in @[ SBKey(self.watch ?: @"", CGSizeMake(68, 68), 2), SBKey(self.watch ?: @"", CGSizeMake(80, 80), 2) ]) if ([gMasked objectForKey:k]) left++;
    Note([NSString stringWithFormat:@"reload %@ left %lu", self.applicationBundleID, (unsigned long)left]);
}
@end
@interface SBHIconManager : NSObject
@property (nonatomic, strong) SBHIconImageCache *iconImageCache, *addWidgetSheetIconImageCache;
@property (nonatomic, strong) NSArray<UIView *> *shown;   // (the views SpringBoard's own lookup names for the icon)
@property (nonatomic, strong) id shownFor;
@property (nonatomic, strong) id iconModel;
@end
@implementation SBHIconManager
- (void)enumerateDisplayedIconViewsForIcon:(id)icon usingBlock:(void (^)(id))block { if (icon == self.shownFor) for (UIView *v in self.shown) block(v); }
@end
@interface SBIconController : NSObject
@property (nonatomic, strong) SBHIconManager *iconManager;
@property (nonatomic, strong) SBHIconImageCache *appSwitcherHeaderIconImageCache, *notificationIconImageCache, *tableUIIconImageCache;
@end
static SBIconController *gCtl;
@implementation SBIconController
+ (instancetype)sharedInstance { return gCtl; }
@end
@interface TModel : NSObject
@property (nonatomic, strong) NSDictionary<NSString *, id> *icons;
@end
@implementation TModel
- (id)applicationIconForBundleIdentifier:(NSString *)b { return self.icons[b]; }
@end

static NSMutableArray<NSString *> *gLog;
#define WDLog(...) [gLog addObject:[NSString stringWithFormat:__VA_ARGS__]]
static TModel *gModel;
static id WDIconModel(void) { return gModel; }
static BOOL MSBDWebAppIDIsOurs(NSString *b) { return [b hasPrefix:@"local.webapp."]; }
static NSArray<UIView *> *gWindows;
static NSArray<UIView *> *WDDockWindows(void) { return gWindows; }
static NSString *WDNameState(NSString *b) { (void)b; return @"name state"; }   // (307's name check: test-webappiconshown)

#include "one-sb.inc"

static TIcon *Icon(NSString *b) { TIcon *i = [TIcon new]; i.applicationBundleID = b; i.watch = b; return i; }
static SBIconView *View(id icon, struct SBIconImageInfo info, SBHIconImageCache *cache) {
    SBIconView *v = [[SBIconView alloc] initWithFrame:CGRectMake(0, 0, info.size.width, info.size.height)];
    v.icon = icon; v.iconImageInfo = info; v.iconImageCache = cache;
    return v;
}
static void Fill(NSArray<NSString *> *keys) { [gMasked removeAllObjects]; for (NSString *k in keys) [gMasked setObject:[UIImage new] forKey:k]; }
static NSArray<NSString *> *Present(NSArray<NSString *> *keys) { NSMutableArray *o = [NSMutableArray array]; for (NSString *k in keys) if ([gMasked objectForKey:k]) [o addObject:k]; return o; }

int main(void) {
    @autoreleasepool {
        CGFloat screen = [UIScreen mainScreen].scale;
        NSString *A = @"local.webapp.00000000000000a1", *B = @"local.webapp.00000000000000b2", *T = @"com.apple.tips";
        gMasked = [NSCache new];
        gLog = [NSMutableArray array];
        gOrder = [NSMutableArray array];
        TIcon *iconA = Icon(A), *iconB = Icon(B);
        gModel = [TModel new];
        gModel.icons = @{ A: iconA, B: iconB };
        // SpringBoard: the icon manager's cache (the Home Screen, 68 pt @2x), the add-widget sheet's (none), the switcher's (80 @2x), the
        // notifications' (40 with a zero scale: the screen's), the tables' (29 @2x); the Home Screen view of A (68 @2x, the manager's cache), a
        // folder view of A (17 @2x) with a cache of its own at another size (20 @2x); the Dock's view of A (72 @2x, no cache) and of B (72 @2x).
        SBHIconManager *mgr = [SBHIconManager new];
        mgr.iconImageCache = Cache(68, 68, 2);
        mgr.iconModel = gModel;
        gCtl = [SBIconController new];
        gCtl.iconManager = mgr;
        gCtl.appSwitcherHeaderIconImageCache = Cache(80, 80, 2);
        gCtl.notificationIconImageCache = Cache(40, 40, 0);
        gCtl.tableUIIconImageCache = Cache(29, 29, 2);
        SBIconView *homeA = View(iconA, Info(68, 68, 2), mgr.iconImageCache), *folderA = View(iconA, Info(17, 17, 2), Cache(20, 20, 2));
        mgr.shown = @[ homeA, folderA ];
        mgr.shownFor = iconA;
        UIView *win = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1000, 100)], *list = [[UIView alloc] initWithFrame:win.bounds];
        [win addSubview:list];
        [list addSubview:View(iconA, Info(72, 72, 2), nil)];
        [list addSubview:View(iconB, Info(72, 72, 2), nil)];
        TViewOtherShape *odd = [[TViewOtherShape alloc] initWithFrame:CGRectMake(0, 0, 90, 90)];
        odd.icon = iconA; odd.iconImageInfo = CGSizeMake(90, 90);
        [list addSubview:odd];
        gWindows = @[ win ];

        NSArray<NSString *> *aKeys = @[ SBKey(A, CGSizeMake(68, 68), 2), SBKey(A, CGSizeMake(80, 80), 2), SBKey(A, CGSizeMake(40, 40), screen),
                                        SBKey(A, CGSizeMake(29, 29), 2), SBKey(A, CGSizeMake(17, 17), 2), SBKey(A, CGSizeMake(20, 20), 2), SBKey(A, CGSizeMake(72, 72), 2),
                                        SBKey(A, CGSizeMake(68 * screen, 68 * screen), screen) ];
        NSArray<NSString *> *keep = @[ SBKey(B, CGSizeMake(68, 68), 2), SBKey(B, CGSizeMake(72, 72), 2), SBKey(T, CGSizeMake(68, 68), 2),
                                       SBKey(A, CGSizeMake(55, 55), 2),   // (a size nobody asks: stays, harmless)
                                       SBKey(A, CGSizeMake(90, 90), 2),   // (only a view of another shape has it: never read)
                                       @"SnowBoardFolderBackground-2.000000", SBKey(A, CGSizeMake(40, 40), 0) ];
        NSMutableArray<NSString *> *all = [aKeys mutableCopy];
        [all addObjectsFromArray:keep];

        // 1. the app's entries at every size SpringBoard asks: dropped; all others stay
        Fill(all);
        NSUInteger asked = 0;
        BOOL stock = YES;
        NSInteger held = WDSnowBoardForget(iconA, A, &asked, &stock);
        check(!stock, @"SnowBoard 1.5 (no icon snapshot): no stock drop claimed");
        check(Present(aKeys).count == 0, [NSString stringWithFormat:@"every size SpringBoard asks dropped (left: %@)", [Present(aKeys) componentsJoinedByString:@", "]]);
        check(Present(keep).count == keep.count, [NSString stringWithFormat:@"another app's, SnowBoard's other and unasked entries stay (gone: %lu)", (unsigned long)(keep.count - Present(keep).count)]);
        check(held == (NSInteger)aKeys.count, [NSString stringWithFormat:@"the number held (%ld of %lu)", (long)held, (unsigned long)aKeys.count]);
        check(asked == aKeys.count, [NSString stringWithFormat:@"each size asked once (%lu, want %lu)", (unsigned long)asked, (unsigned long)aKeys.count]);
        // the same again: nothing held, nothing else gone
        held = WDSnowBoardForget(iconA, A, &asked, &stock);
        check(held == 0 && Present(keep).count == keep.count, [NSString stringWithFormat:@"again: nothing held (%ld), the others stay", (long)held]);

        // 2. the app not in SpringBoard's lookup (no icon): the caches', the Dock's and the default size still dropped
        Fill(all);
        held = WDSnowBoardForget(nil, A, &asked, &stock);
        NSArray<NSString *> *noLookup = @[ SBKey(A, CGSizeMake(68, 68), 2), SBKey(A, CGSizeMake(80, 80), 2), SBKey(A, CGSizeMake(72, 72), 2),
                                           SBKey(A, CGSizeMake(68 * screen, 68 * screen), screen) ];
        check(Present(noLookup).count == 0 && [gMasked objectForKey:SBKey(A, CGSizeMake(17, 17), 2)] != nil,
              @"no icon: the caches', the Dock's and the default size dropped; the folder view (only in the lookup) not asked");

        // 3. B: only B's entries
        Fill(all);
        held = WDSnowBoardForget(iconB, B, &asked, &stock);
        check(![gMasked objectForKey:SBKey(B, CGSizeMake(68, 68), 2)] && ![gMasked objectForKey:SBKey(B, CGSizeMake(72, 72), 2)] && Present(aKeys).count == aKeys.count,
              @"B: B's entries dropped, A's all stay");

        // 4. a key maker that hands out another id's keys: nothing removed
        Fill(all);
        gForeignKeys = YES;
        held = WDSnowBoardForget(iconA, A, &asked, &stock);
        gForeignKeys = NO;
        check(Present(all).count == all.count && held == 0, @"keys not of the app: never removed");

        // 5. no SnowBoard, another shape of it, a cache that is not an NSCache: -1 and nothing touched
        Fill(all);
        gLoaderName = "TNoSuchLoader";
        held = WDSnowBoardForget(iconA, A, &asked, &stock);
        check(held == -1 && asked == 0 && !stock && Present(all).count == all.count, @"no SnowBoard: -1, nothing touched");
        gLoaderName = "TLoaderOtherShape";
        [gOrder removeAllObjects];
        held = WDSnowBoardForget(iconA, A, &asked, &stock);
        check(held == -1 && Present(all).count == all.count && ![gOrder containsObject:@"other shape asked"], @"another shape of SnowBoard's key maker: never called, nothing touched");
        gLoaderName = "TLoaderNoCache";
        [gOrder removeAllObjects];
        held = WDSnowBoardForget(iconA, A, &asked, &stock);
        check(held == -1 && ![gOrder containsObject:@"no-cache asked"], @"its cache not an NSCache: -1, nothing asked");

        // 5b. SnowBoard 2.0: its own per-app drop of its stock pictures for exactly the app, plus the masked entries as in 1.5
        gSnapshot = [TSnapshot new]; gSnapshot.dropped = [NSMutableArray array];
        gLoaderName = "TLoader20";
        Fill(all);
        held = WDSnowBoardForget(iconA, A, &asked, &stock);
        check(stock && [gSnapshot.dropped isEqualToArray:@[ A ]], [NSString stringWithFormat:@"SnowBoard 2.0: its stock pictures of the app dropped, once, for the app only (%@)", gSnapshot.dropped]);
        check(held == (NSInteger)aKeys.count && Present(aKeys).count == 0 && Present(keep).count == keep.count, @"SnowBoard 2.0: the masked entries of the app dropped as in 1.5, the others stay");
        gLoaderName = "TLoaderSnapshotOnly";
        [gSnapshot.dropped removeAllObjects];
        held = WDSnowBoardForget(iconB, B, &asked, &stock);
        check(held == 0 && stock && asked == 0 && [gSnapshot.dropped isEqualToArray:@[ B ]], @"only the snapshot's drop there: called, 0 masked, not -1");
        gLoaderName = "TLoaderSnapshotOtherShape";
        [gOrder removeAllObjects];
        held = WDSnowBoardForget(iconA, A, &asked, &stock);
        check(held == -1 && !stock && ![gOrder containsObject:@"stock other shape"], @"a snapshot drop of another shape: never called");
        gLoaderName = "SnowBoardThemeLoader";

        // 6. WDShowNewIcon: SnowBoard's entries dropped BEFORE the reload, the log names the count; not one of the record's apps: nothing
        Fill(all);
        [gOrder removeAllObjects]; [gLog removeAllObjects];
        WDShowNewIcon(A, 0);
        check([gOrder containsObject:[NSString stringWithFormat:@"reload %@ left 0", A]] && ![gOrder containsObject:[NSString stringWithFormat:@"reload %@ left 2", A]],
              [NSString stringWithFormat:@"the reload found SnowBoard's entries already gone (%@)", [gOrder componentsJoinedByString:@" | "]]);
        NSString *want = [NSString stringWithFormat:@"%@: SnowBoard's kept pictures of it dropped (pass 0): %lu held of %lu sizes asked", A, (unsigned long)aKeys.count, (unsigned long)aKeys.count];
        check([gLog containsObject:want], [NSString stringWithFormat:@"the log line (%@)", [gLog componentsJoinedByString:@" | "]]);
        Fill(all);
        [gLog removeAllObjects];
        WDShowNewIcon(T, 0);
        check(Present(all).count == all.count && gLog.count == 0, @"not one of the record's apps: SnowBoard's entries untouched, nothing logged");
        gLoaderName = "TNoSuchLoader";
        [gLog removeAllObjects]; [gOrder removeAllObjects];
        WDShowNewIcon(A, 2);
        check([gLog containsObject:[NSString stringWithFormat:@"%@: no SnowBoard (pass 2)", A]], [NSString stringWithFormat:@"no SnowBoard: said so, the reload as before (%@)", [gLog componentsJoinedByString:@" | "]]);
        check([gOrder containsObject:[NSString stringWithFormat:@"reload %@ left 0", A]] || [gOrder containsObject:[NSString stringWithFormat:@"reload %@ left 2", A]], @"no SnowBoard: the app's icon still reloaded");
        gLoaderName = "TLoader20";
        Fill(all);
        [gOrder removeAllObjects]; [gLog removeAllObjects]; [gSnapshot.dropped removeAllObjects];
        WDShowNewIcon(A, 1);
        NSUInteger st = [gOrder indexOfObject:[NSString stringWithFormat:@"stock %@", A]], rl = [gOrder indexOfObject:[NSString stringWithFormat:@"reload %@ left 0", A]];
        check(st != NSNotFound && rl != NSNotFound && st < rl, [NSString stringWithFormat:@"SnowBoard 2.0: its stock drop and the masked drop before the reload (%@)", [gOrder componentsJoinedByString:@" | "]]);
        check([gLog containsObject:[NSString stringWithFormat:@"%@: SnowBoard's kept pictures of it dropped (pass 1): %lu held of %lu sizes asked, its stock pictures dropped", A, (unsigned long)aKeys.count, (unsigned long)aKeys.count]],
              [NSString stringWithFormat:@"SnowBoard 2.0: the log line (%@)", [gLog componentsJoinedByString:@" | "]]);
        gLoaderName = "SnowBoardThemeLoader";
    }
    printf("test-webappsnowboard (run): %d checks, %d fail\n", checks, fails);
    return fails ? 1 : 0;
}
