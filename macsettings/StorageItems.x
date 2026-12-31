// StorageItems.x -- "Show What's in System Data" (MacStatusBar&Dock 1.8.9.8; common/StorageItems.h says what a row is): Settings > General >
// iPad Storage lists the jailbreak, its tweaks, package downloads and other large items (an app's data kept outside the app, macOS for Mac
// apps) on their own rows, and takes exactly their bytes out of System Data, so the page still adds up to the same total.
// The bytes come from the root helper (sshtoggled, macsettings/sshtoggled/StorageMeasure.h): this file asks it to measure when a Storage page
// starts sizing (MSBD_SI_MEASURE, once per visit) and reads its last result (MSBD_SI_STATE); a result is shown while the disk's used bytes have
// moved by less than 1 % since it was made (MSBDSIFresh), and the page is refreshed when a new one arrives (MSBD_SI_UPDATED).
// Each row's bytes come out of the figure that holds them (1.8.9.9): a row on the Preboot volume (the jailbreak's folder, Dopamine's /var/jb) out of
// iPadOS's on 16-18 (Apple's iPadOS figure is the system and Preboot volumes there), every other row, and all of them on 15, out of System Data
// (common/StorageItems.h MSBDSIPrebootInOS / MSBDSIFitsSplit, each part checked against the page's own figure).
// Two pages (the live probe of 8 Dec, brief 144):
//  - iPadOS 15-16, the classic page (StorageSettings, Objective-C): our rows are pseudo apps (Apple's own pattern for its iPadOS and System Data
//    rows) added to -[STStorageAppsMonitor apps]; their total is one more category in -categorySizes, so the page's System Data (used minus the
//    categories) drops by exactly that, and the bar shows it as its own segment ("Jailbreak", named and coloured through STNameForCategoryKey /
//    STColorForCategoryKey).
//  - iPadOS 17-18, the SwiftUI page fed by SpaceAttribution: each SAAppSizer update's appData gets our rows, System Data's entry loses their
//    total; the row names come from an LSApplicationRecord stand-in for our ids only, the icons from ISBundleIdentifierIcon (our ids only).
// (1.9.0.1, brief 306) Web apps: each one a row as an app is (App Size: its bundle, Documents & Data: its data), the Web Engine one row; on 15-16
// their bytes join Apple's Apps category (the bar's Apps), on 17-18 Apple's own hidden entry for a web app gives its Documents & Data (hold
// MSBD_SI_WEBAPPS, common/StorageItems.h MSBDSIWebAppParts). A web app deleted since the last measurement loses its row at once.
// Always on since 1.8.9.9 (no Settings switch; hold MSBD_SI_ON). Fail-open everywhere: the hold off, no fresh result, rows that do not fit in System Data (something counted twice), a class or selector
// that is not there, an exception: the page stays exactly as Apple builds it. Nothing is written anywhere; no row can be deleted or offloaded.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <notify.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <sys/mount.h>
#import <sys/stat.h>
#import <substrate.h>
#import "../common/StorageItems.h"
#include "../common/ShownWords.h"   // (MSBDShownHelperText)

#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)   // (release-build feature marker, see statusbar/StatusBar.x)

@interface UIImage (MSBDSI)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bid format:(int)format scale:(CGFloat)scale;
@end
@interface UIViewController (MSBDSI)
- (void)reloadSpecifiers;
@end
@interface NSObject (MSBDSIPrivate)   // (Apple's private selectors this file sends: every send is behind a respondsToSelector: check)
- (id)propertyForKey:(NSString *)key;
- (void)setIcon:(UIImage *)icon;
- (id)specifier;
// (two init methods, declared so that ARC knows their rules: an init that gives nil has already released the object it was sent to)
- (instancetype)initWithBundleIdentifier:(NSString *)bid allowPlaceholder:(BOOL)placeholder error:(NSError **)error;
- (instancetype)initWithBundleIdentifier:(NSString *)bid name:(NSString *)name vendorName:(NSString *)vendor;
@end

static void SISLog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void SISLog(NSString *fmt, ...) {   // (debug builds only, and only with /tmp/macsettings-debug: release builds write no log)
#if DEBUG
    if (access("/tmp/macsettings-debug", F_OK) != 0) return;
    va_list ap; va_start(ap, fmt); NSString *line = [[NSString alloc] initWithFormat:fmt arguments:ap]; va_end(ap);
    FILE *f = fopen("/tmp/macsettings.log", "a"); if (!f) return;
    fprintf(f, "[storage] %s\n", line.UTF8String); fclose(f);
#endif
}

// ---- the switch, the helper's result -----------------------------------------------------------------------------------------------------------
static const BOOL gSIOn = MSBD_SI_ON;   // (always on since 1.8.9.9: no switch, nothing read from the preferences)
static NSObject *gSILock;
static NSArray<NSDictionary *> *gSIRows;   // (the last result's rows, checked; nil: none or not usable)
static uint64_t gSIRowsTotal, gSIUsedThen;
static BOOL gSIComplete, gSIStateRecOK;
static MSBDSIRecordStamp gSIStateRec;
static struct timespec gSIMtime;
static ino_t gSIIno;
static uint64_t SIUsedNow(void) {
    struct statfs fs;
    return statfs("/private/var", &fs) == 0 ? MSBDSIUsed(fs.f_blocks, fs.f_bavail, fs.f_bsize) : 0;
}
// (1.9.0.1) A web app deleted since the result was made (its bundle gone), or the engine removed: its row goes at once, the rest stays (their bytes
// are free now: nothing to take them out of). Only a folder that is not there (ENOENT) counts as gone.
static NSArray<NSDictionary *> *SIRowsPresent(NSArray<NSDictionary *> *rows, uint64_t all, uint64_t *total) {
    NSMutableArray *kept = nil; uint64_t sum = all;
    for (NSUInteger i = 0; i < rows.count; i++) {
        NSDictionary *r = rows[i]; int k = [r[@"kind"] intValue];
        BOOL gone = NO;
        if (k == kMSBDSIWebApp || k == kMSBDSIWebEngine) {
            char p[PATH_MAX]; struct stat st;
            if (k == kMSBDSIWebApp) snprintf(p, sizeof p, "/var/jb/Applications/%s.app", [r[@"app"] UTF8String]);
            else strlcpy(p, MSBD_SI_WEBENGINE_DIR, sizeof p);
            gone = lstat(p, &st) != 0 && errno == ENOENT;
        }
        if (gone && !kept) kept = [[rows subarrayWithRange:NSMakeRange(0, i)] mutableCopy];
        if (gone) sum -= [r[@"bytes"] unsignedLongLongValue];
        else [kept addObject:r];
    }
    if (kept && !kept.count) return nil;
    if (total) *total = sum;
    return kept ?: rows;
}
// A row's line as shown: the helper's English one, with the name in it as it is.
static NSString *SIShownInfo(NSString *info) {
    for (NSString *f in @[@MSBD_SI_JAILBREAK_INFO, @MSBD_SI_APPDATA_INFO, @MSBD_SI_MACOS_INFO]) if (MSBDMadeValue(f, info).length) return MSBDShownMade(f, info);
    return MSBDShownHelperText(info);
}
// The rows to show now and their total, or nil (switch off, no result, an incomplete or old one, anything not as the helper writes it).
static NSArray<NSDictionary *> *SIRowsNow(uint64_t *total) {
    if (!gSIOn) return nil;
    @synchronized (gSILock) {
        struct stat st;
        if (lstat(MSBD_SI_STATE, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 || st.st_size > 256 * 1024) { gSIRows = nil; gSIMtime.tv_sec = 0; return nil; }
        if (st.st_ino != gSIIno || st.st_mtimespec.tv_sec != gSIMtime.tv_sec || st.st_mtimespec.tv_nsec != gSIMtime.tv_nsec) {
            gSIIno = st.st_ino; gSIMtime = st.st_mtimespec; gSIRows = nil; gSIRowsTotal = 0;
            NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_STATE];
            NSArray *rows = [d isKindOfClass:NSDictionary.class] ? d[@"rows"] : nil;
            gSIComplete = [d[@"complete"] isKindOfClass:NSNumber.class] && [d[@"complete"] boolValue];
            gSIUsedThen = [d[@"used"] isKindOfClass:NSNumber.class] ? [d[@"used"] unsignedLongLongValue] : 0;
            NSMutableArray *ok = [NSMutableArray array]; uint64_t sum = 0;
            int v = [d[@"v"] isKindOfClass:NSNumber.class] ? [d[@"v"] intValue] : 0;
            BOOL bad = ![rows isKindOfClass:NSArray.class] || (v != 2 && v != 3);   // (2: each row says how many of its bytes are on the Preboot volume; 3, 1.9.0.1: web app rows)
            for (NSDictionary *r in (bad ? @[] : rows)) {
                if (![r isKindOfClass:NSDictionary.class]) { bad = YES; break; }
                NSString *rid = r[@"id"], *name = r[@"name"], *info = r[@"info"], *app = r[@"app"]; NSNumber *bytes = r[@"bytes"], *kind = r[@"kind"], *pre = r[@"preboot"];
                if (![rid isKindOfClass:NSString.class] || !MSBDSIIsOurs(rid.UTF8String) || ![name isKindOfClass:NSString.class] || !name.length
                    || ![bytes isKindOfClass:NSNumber.class] || !bytes.unsignedLongLongValue || ![kind isKindOfClass:NSNumber.class] || ![pre isKindOfClass:NSNumber.class]) { bad = YES; break; }
                NSNumber *fixed = @0;
                if (kind.intValue == kMSBDSIWebApp || kind.intValue == kMSBDSIWebEngine) {   // (1.9.0.1: App Size + Documents & Data = the row; a web app's id is its own)
                    NSNumber *fx = r[@"fixed"], *dt = r[@"data"]; char wid[64];
                    if (!MSBD_SI_WEBAPPS || v != 3 || ![fx isKindOfClass:NSNumber.class] || ![dt isKindOfClass:NSNumber.class]
                        || fx.unsignedLongLongValue + dt.unsignedLongLongValue != bytes.unsignedLongLongValue
                        || (kind.intValue == kMSBDSIWebApp && (!MSBDSIWebAppRowID(rid.UTF8String, wid, sizeof wid) || ![app isKindOfClass:NSString.class] || strcmp(wid, app.UTF8String) != 0))
                        || (kind.intValue == kMSBDSIWebEngine && ![rid isEqualToString:@MSBD_SI_ID_PREFIX MSBD_SI_WEBENGINE_ID_PART])) { bad = YES; break; }
                    fixed = fx;
                }
                [ok addObject:@{ @"id": rid, @"name": MSBDSIOwnName(kind.intValue) ? MSBDShownHelperText(name) : name, @"bytes": bytes, @"kind": kind, @"preboot": @(MIN(pre.unsignedLongLongValue, bytes.unsignedLongLongValue)),
                                 @"info": [info isKindOfClass:NSString.class] ? SIShownInfo(info) : @"", @"app": [app isKindOfClass:NSString.class] ? app : @"", @"fixed": fixed }];
                sum += bytes.unsignedLongLongValue;
            }
            MSBDSIRecordStamp rws, cur = MSBDSIRecordStampOfPath(MSBD_SI_WEBAPPS_RECORD);   // (375: another record now: the result is stale)
            BOOL recOK = MSBDSIRecordStampFromArray(d[@"webapps"], &rws) && MSBDSIRecordStampEqual(rws, cur);
            gSIStateRecOK = recOK; gSIStateRec = rws;
            if (!bad && ok.count && recOK) { gSIRows = ok; gSIRowsTotal = sum; }
            SISLog(@"result read: %lu rows, %.2f GB, complete %d, bad %d, rec %d", (unsigned long)ok.count, sum / 1e9, gSIComplete, bad, recOK);
        }
        // (375) the record can change while the state file stays the same (a web app just made or deleted): the cached rows are stale then
        if (!gSIStateRecOK || !MSBDSIRecordStampEqual(gSIStateRec, MSBDSIRecordStampOfPath(MSBD_SI_WEBAPPS_RECORD))) { gSIRows = nil; }
        if (!gSIRows || !MSBDSIFresh(SIUsedNow(), gSIUsedThen, gSIComplete)) return nil;
        return SIRowsPresent(gSIRows, gSIRowsTotal, total);
    }
}
// The part of the rows that comes out of iPadOS's figure on this iPadOS (their bytes on the Preboot volume, on 16 and later), the rest out of System Data.
static uint64_t SIOSPart(NSArray<NSDictionary *> *rows) {
    static int major = -1;
    if (major < 0) major = (int)NSProcessInfo.processInfo.operatingSystemVersion.majorVersion;
    if (!MSBDSIPrebootInOS(major)) return 0;
    uint64_t n = 0;
    for (NSDictionary *r in rows) n += [r[@"preboot"] unsignedLongLongValue];
    return n;
}
static NSDictionary *SIRowWithID(NSString *rid) {
    uint64_t t = 0;
    for (NSDictionary *r in SIRowsNow(&t)) if ([r[@"id"] isEqualToString:rid]) return r;
    return nil;
}
// A page starts sizing: the first call after a minute without any asks the helper for a new measurement (it answers with MSBD_SI_UPDATED);
// and at once after a web app was added or removed (the record changed: the cached result names another one).
static void SITouch(void) {
    static double last = 0;
    static MSBDSIRecordStamp lastRec;
    double now = CFAbsoluteTimeGetCurrent();
    MSBDSIRecordStamp rec = MSBDSIRecordStampOfPath(MSBD_SI_WEBAPPS_RECORD);
    BOOL ask = NO;
    @synchronized (gSILock) {
        BOOL fresh = now - last > 60 || now < last || !MSBDSIRecordStampEqual(lastRec, rec);
        if (fresh && gSIOn) { last = now; lastRec = rec; ask = YES; }
    }
    if (ask) { notify_post(MSBD_SI_MEASURE); SISLog(@"measure asked"); }
}

// ---- icons: the owning app's icon, else an SF Symbol on a coloured tile in iPadOS's icon shape ----------------------------------------------------
static UIImage *SITile(int kind) {
    static NSMutableDictionary<NSNumber *, UIImage *> *cache;
    @synchronized (gSILock) {
        if (!cache) cache = [NSMutableDictionary dictionary];
        if (cache[@(kind)]) return cache[@(kind)];
    }
    NSArray<NSString *> *syms; UIColor *col;
    switch (kind) {
        case kMSBDSIJailbreak: syms = @[ @"lock.open.fill", @"lock.open" ]; col = UIColor.systemIndigoColor; break;
        case kMSBDSITweaks: syms = @[ @"puzzlepiece.extension.fill", @"puzzlepiece.fill" ]; col = UIColor.systemPurpleColor; break;
        case kMSBDSIPackages: syms = @[ @"shippingbox.fill", @"archivebox.fill" ]; col = UIColor.systemBrownColor; break;
        case kMSBDSIMacOS: syms = @[ @"desktopcomputer", @"display" ]; col = UIColor.systemGrayColor; break;
        case kMSBDSIWebEngine: syms = @[ @"globe", @"network" ]; col = UIColor.systemBlueColor; break;
        default: syms = @[ @"folder.fill" ]; col = UIColor.systemTealColor; break;
    }
    const CGFloat s = 60;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:s * 0.46 weight:UIImageSymbolWeightMedium];
    UIImage *glyph = nil;
    for (NSString *n in syms) if ((glyph = [UIImage systemImageNamed:n withConfiguration:cfg])) break;
    glyph = [glyph imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(s, s)];
    UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *c) {
        [[col resolvedColorWithTraitCollection:[UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleLight]] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, s, s) cornerRadius:s * 0.225] fill];
        if (glyph) { CGSize g = glyph.size; [glyph drawInRect:CGRectMake((s - g.width) / 2, (s - g.height) / 2, g.width, g.height)]; }
    }];
    if (img) @synchronized (gSILock) { cache[@(kind)] = img; }
    return img;
}
static NSString *SIInstalled(NSArray<NSString *> *ids);
static UIImage *SIIcon(NSDictionary *row) {
    NSString *app = row[@"app"];
    if ([row[@"kind"] intValue] == kMSBDSIWebEngine) {   // (1.9.0.1: Reynard's icon when it is installed: the engine is its Gecko; else a globe)
        NSString *rey = SIInstalled(@[ @MSBD_SI_WEBENGINE_ICON_APP ]);
        app = [rey isEqualToString:@MSBD_SI_WEBENGINE_ICON_APP] ? rey : nil;
    }
    if (app.length && [UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
        UIImage *i = [UIImage _applicationIconImageForBundleIdentifier:app format:2 scale:UIScreen.mainScreen.scale];
        if (i) return i;
    }
    return SITile([row[@"kind"] intValue]);
}

// ---- refresh of a page that shows while a new result arrives ------------------------------------------------------------------------------------
static UIViewController *SIFindVC(UIViewController *vc, Class cls, int depth) {
    if (!vc || depth > 10) return nil;
    if ([vc isKindOfClass:cls] && vc.isViewLoaded && vc.view.window) return vc;
    for (UIViewController *c in vc.childViewControllers) { UIViewController *f = SIFindVC(c, cls, depth + 1); if (f) return f; }
    return SIFindVC(vc.presentedViewController, cls, depth + 1);
}
static __weak id gSIV2Sizer;
static id gSIV2Handler, gSIV2Results;
static void SIV2Adjust(id r);
static void SIV1SetOSRow(UIViewController *vc);
static void SIRefreshPages(void) {
    Class v1 = objc_getClass("STStorageController");
    if (v1 && [v1 instancesRespondToSelector:@selector(reloadSpecifiers)]) {
        UIViewController *vc = nil;
        for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
            if (![sc isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow *w in ((UIWindowScene *)sc).windows) if ((vc = SIFindVC(w.rootViewController, v1, 0))) break;
            if (vc) break;
        }
        if (vc) { SISLog(@"classic page reloaded"); [vc reloadSpecifiers]; SIV1SetOSRow(vc); }
    }
    id sizer = nil, h = nil, r = nil;
    @synchronized (gSILock) { sizer = gSIV2Sizer; h = gSIV2Handler; r = gSIV2Results; }
    if (sizer && h && r) {   // (the page's sizer still there: its handler gets the same results again, with the new rows; on the main queue, as UI)
        @try { SIV2Adjust(r); ((BOOL (^)(id, id))h)(r, nil); SISLog(@"SwiftUI page handed the results again"); }
        @catch (NSException *e) { SISLog(@"refresh: %@", e.reason); }
    }
}

// ---- iPadOS 15-16: the classic page ------------------------------------------------------------------------------------------------------------
static NSString *const kSICategory = @MSBD_SI_ID_PREFIX "category";
static const char kSIRowKey = 0, kSICatsMark = 0;
static int gSIV1Fits = -1;   // (the last check of the rows against the page's iPadOS and System Data: -1 not made yet, 0 no, 1 yes)
static uint64_t gSIV1OSShown;   // (1.8.9.9: what the shown rows take out of iPadOS's figure: its category and its list row, STSizeOfSystemVolume)
static long long (*oSISysVol)(void);   // (16: the list's iPadOS row asks STSizeOfSystemVolume; hooked there only)
static long long h_SISysVol(void) {
    long long v0 = oSISysVol ? oSISysVol() : 0, v = v0;
    uint64_t os = gSIV1OSShown;
    if (gSIOn && gSIV1Fits == 1 && os && v > (long long)os) v -= (long long)os;
    SISLog(@"iPadOS row asked: %.2f GB -> %.2f GB (fits %d)", v0 / 1e9, v / 1e9, gSIV1Fits);
    return v;
}
// 16: the list's iPadOS row is a specifier the page makes once, its value Apple's STSizeOfSystemVolume at that moment (before the rows were
// checked), and keeps. After each refresh its value is set again from the figure now -- Apple's own way for its System Data row
// (-updateOtherDataSize sets that row's PSValueKey) -- and that one row reloaded: less the Preboot part while rows are shown, Apple's otherwise.
static void SIV1SetOSRow(UIViewController *vc) {
    NSString *const *vk = (NSString *const *)dlsym(RTLD_DEFAULT, "PSValueKey"), *const *tk = (NSString *const *)dlsym(RTLD_DEFAULT, "PSTitleKey");
    NSString *(*nameFor)(NSString *) = (NSString *(*)(NSString *))dlsym(RTLD_DEFAULT, "STNameForCategoryKey");
    NSString *const *sk = (NSString *const *)dlsym(RTLD_DEFAULT, "STCategorySystemKey");
    SEL specs = sel_registerName("specifiers"), one = sel_registerName("reloadSpecifier:"), nm = sel_registerName("name");
    if (!oSISysVol || !vk || !*vk || !tk || !*tk || !nameFor || !sk || !*sk || ![vc respondsToSelector:specs] || ![vc respondsToSelector:one]) return;
    NSString *osName = nameFor(*sk);
    long long stock = oSISysVol(), want = stock;
    uint64_t os = gSIV1OSShown;
    if (gSIOn && gSIV1Fits == 1 && os && stock > (long long)os) want = stock - (long long)os;
    int seen = 0;
    for (id sp in ((NSArray *(*)(id, SEL))objc_msgSend)(vc, specs)) {   // (the row's title is iPadOS's name; its own name is an internal one)
        if (![sp respondsToSelector:nm] || ![sp respondsToSelector:@selector(propertyForKey:)]) continue;
        if (![osName isEqual:[sp propertyForKey:*tk]] && ![osName isEqual:((id (*)(id, SEL))objc_msgSend)(sp, nm)]) continue;
        seen++;
        id v = [sp propertyForKey:*vk];
        if (![v isKindOfClass:NSNumber.class] || [v longLongValue] == want) continue;
        ((void (*)(id, SEL, id, id))objc_msgSend)(sp, sel_registerName("setProperty:forKey:"), @(want), *vk);
        ((void (*)(id, SEL, id))objc_msgSend)(vc, one, sp);
        SISLog(@"iPadOS row set: %.2f GB -> %.2f GB", [v longLongValue] / 1e9, want / 1e9);
    }
    if (!seen) SISLog(@"iPadOS row not found among the page's rows");
}
static NSString *SISystemCategoryKey(void) {   // (StorageSettings' STCategorySystemKey: iPadOS's category on the page)
    NSString *const *k = (NSString *const *)dlsym(RTLD_DEFAULT, "STCategorySystemKey");
    return k && [*k isKindOfClass:NSString.class] ? *k : nil;
}
static long long SIS64(id o, const char *sel) {
    SEL s = sel_registerName(sel);
    return o && [o respondsToSelector:s] ? ((long long (*)(id, SEL))objc_msgSend)(o, s) : -1;
}
// The page's own System Data before our rows: its capacity less what is available less its categories (as -[... updateOtherDataSize] works it
// out on 16.7.7; before 1.8.9.9 the statfs figure used before counted purgeable space as used, so rows passed that did not fit the page's figure).
static BOOL SIV1PageSystemData(long long cats, uint64_t *out) {
    Class mc = objc_getClass("STStorageDiskMonitor");
    SEL sm = sel_registerName("sharedMonitor"), ss = sel_registerName("storageSpace");
    id mon = mc && [mc respondsToSelector:sm] ? ((id (*)(id, SEL))objc_msgSend)(mc, sm) : nil;
    id sp = mon && [mon respondsToSelector:ss] ? ((id (*)(id, SEL))objc_msgSend)(mon, ss) : nil;
    long long t = SIS64(sp, "totalBytes"), a = SIS64(sp, "availableBytes");
    if (t <= 0 || a < 0 || cats < 0) return NO;
    long long o = t - a - cats;
    *out = o > 0 ? (uint64_t)o : 0;
    return YES;
}
static NSMutableDictionary<NSString *, id> *gSIPseudo;   // (row id -> its pseudo app, made once)
static Class gSIPseudoClass;
static id SIVector3(long long fixed, long long data, long long purgeable) {
    Class sv = objc_getClass("STSizeVector");
    SEL s = sel_registerName("fixed:docsAndData:purgeable:");
    return sv && [sv respondsToSelector:s] ? ((id (*)(id, SEL, long long, long long, long long))objc_msgSend)(sv, s, fixed, data, purgeable) : nil;
}
static id SIVector(long long fixed, long long data) { return SIVector3(fixed, data, 0); }
// (1.9.0.1) The web app rows' share of the rows (kinds 7 and 8): their total and their App Size part.
static uint64_t SIWebShare(NSArray<NSDictionary *> *rows, uint64_t *fixed) {
    uint64_t t = 0, f = 0;
    for (NSDictionary *r in rows) {
        int k = [r[@"kind"] intValue];
        if (k != kMSBDSIWebApp && k != kMSBDSIWebEngine) continue;
        t += [r[@"bytes"] unsignedLongLongValue]; f += [r[@"fixed"] unsignedLongLongValue];
    }
    if (fixed) *fixed = f;
    return t;
}
// (1.9.0.1) Apple's Apps category with the web app rows added (App Size to its fixed part, the rest to its Documents & Data), or nil: no Apps
// category, or Apple's own sum (userTotal) does not grow by exactly their bytes -- then they go to our category with the others, as before.
static id SIAppsPlus(id apps, uint64_t web, uint64_t webFixed) {
    long long f = SIS64(apps, "fixed"), dd = SIS64(apps, "docsAndData"), pg = SIS64(apps, "purgeable"), t = SIS64(apps, "userTotal");
    if (!web || f < 0 || dd < 0 || pg < 0 || t < 0) return nil;
    id v = SIVector3(f + (long long)webFixed, dd + (long long)(web - webFixed), pg);
    return v && SIS64(v, "userTotal") == t + (long long)web ? v : nil;
}
static NSString *SIAppsCategoryKey(void) {   // (StorageSettings' STCategoryAppsKey: the Apps category, the bar's Apps)
    NSString *const *k = (NSString *const *)dlsym(RTLD_DEFAULT, "STCategoryAppsKey");
    return k && [*k isKindOfClass:NSString.class] ? *k : nil;
}
static NSDictionary *SIRowOf(id self) { NSDictionary *r = objc_getAssociatedObject(self, &kSIRowKey); return [r isKindOfClass:NSDictionary.class] ? r : @{}; }
static long long SIRowBytes(id self) { return [SIRowOf(self)[@"bytes"] longLongValue]; }
static long long SIRowFixed(id self) { return [SIRowOf(self)[@"fixed"] longLongValue]; }   // (1.9.0.1: a web app's bundle, the engine's bytes; else 0)
static id pa_appSize(id self, SEL _cmd) { long long f = SIRowFixed(self); return SIVector(f, SIRowBytes(self) - f); }
static long long pa_size(id self, SEL _cmd) { return SIRowBytes(self); }
static long long pa_fixed(id self, SEL _cmd) { return SIRowFixed(self); }
static long long pa_data(id self, SEL _cmd) { return SIRowBytes(self) - SIRowFixed(self); }
static long long pa_zero(id self, SEL _cmd) { return 0; }
static int pa_appKind(id self, SEL _cmd) {   // (356: the list's choice of the row's page, common/StorageItems.h MSBDSIAppleKindFor; else STStorageApp's own answer)
    Class base = objc_getClass("STStorageApp");
    IMP own = base ? class_getMethodImplementation(base, _cmd) : NULL;
    return MSBDSIAppleKindFor([SIRowOf(self)[@"kind"] intValue], own ? ((int (*)(id, SEL))own)(self, _cmd) : 0);
}
static BOOL pa_yes(id self, SEL _cmd) { return YES; }
static BOOL pa_no(id self, SEL _cmd) { return NO; }
static id pa_name(id self, SEL _cmd) { return SIRowOf(self)[@"name"] ?: @""; }
static id pa_vendor(id self, SEL _cmd) { return SIRowOf(self)[@"info"] ?: @""; }
static id pa_empty_string(id self, SEL _cmd) { return @""; }
static id pa_id(id self, SEL _cmd) { return SIRowOf(self)[@"id"] ?: @MSBD_SI_ID_PREFIX "row"; }
static id pa_nil(id self, SEL _cmd) { return nil; }
static id pa_empty(id self, SEL _cmd) { return @[]; }
static void pa_void(id self, SEL _cmd) { }
static void SIOver(Class c, Class base, const char *sel, IMP imp) {
    SEL s = sel_registerName(sel);
    Method m = class_getInstanceMethod(base, s);
    if (m) class_addMethod(c, s, imp, method_getTypeEncoding(m));   // (only what Apple's class has: a selector it does not have is never added)
}
static void SIOverAll(Class c, Class base, const char *const *sels, IMP imp) { for (; *sels; sels++) SIOver(c, base, *sels, imp); }
static Class SIPseudoClass(void) {   // (a subclass of STStorageApp as Apple's STStorageSystemFakeApp: sizes and names of its own, never deletable)
    if (gSIPseudoClass) return gSIPseudoClass;
    Class base = objc_getClass("STStorageApp");
    if (!base) return nil;
    Class c = objc_getClass("MSBDStorageItemApp");
    if (c) return gSIPseudoClass = c;
    c = objc_allocateClassPair(base, "MSBDStorageItemApp", 0);
    if (!c) return nil;
    SIOverAll(c, base, (const char *const[]){ "appSize", "appSizeIfComputed", "updateAppSizes", NULL }, (IMP)pa_appSize);
    SIOverAll(c, base, (const char *const[]){ "totalSize", NULL }, (IMP)pa_size);
    SIOverAll(c, base, (const char *const[]){ "dynamicSize", "docAndDataSize", "docsAndDataSize", "dataContainerSize", NULL }, (IMP)pa_data);
    SIOverAll(c, base, (const char *const[]){ "staticSize", "appContainerSize", NULL }, (IMP)pa_fixed);
    SIOverAll(c, base, (const char *const[]){ "externalSize", "sharedContainerSize", "sharedDataSize", "dataPurgeableSize",
                                           "assetPurgeableSize", "externalPurgeableSize", "sharedPurgeableSize", "coreMLDataSize", "sizeOfMLData", NULL }, (IMP)pa_zero);
    SIOverAll(c, base, (const char *const[]){ "isDeletable", "isDemotable", "isDemoted", "isDeleted", "isAppClip", "isUserApp", "isApple", "isSystemApp",
                                           "isDocumentApp", "isUsageApp", "forceHidden", NULL }, (IMP)pa_no);
    SIOverAll(c, base, (const char *const[]){ "isPseudoApp", "isInstalled", "userVisible", "forceVisible", NULL }, (IMP)pa_yes);
    SIOver(c, base, "appKind", (IMP)pa_appKind);   // (356: a web app's and the engine's row get the app page, App Size + Documents & Data)
    SIOver(c, base, "name", (IMP)pa_name);
    SIOver(c, base, "vendorName", (IMP)pa_vendor);
    SIOver(c, base, "versionString", (IMP)pa_empty_string);
    SIOver(c, base, "bundleIdentifier", (IMP)pa_id);
    SIOver(c, base, "appIdentifier", (IMP)pa_id);
    SIOverAll(c, base, (const char *const[]){ "appRecord", "appProxy", "appPath", "dataPath", "lastUsedDate", "usageBundle", "fpDomain", "appContainer",
                                           "parentAppIdentifier", NULL }, (IMP)pa_nil);
    SIOverAll(c, base, (const char *const[]){ "childApps", "dataContainers", "sharedContainers", "mediaTypes", "documents", NULL }, (IMP)pa_empty);
    SIOverAll(c, base, (const char *const[]){ "refreshAppSizes", "refreshAppState", "notifyAppSizeChanged", NULL }, (IMP)pa_void);
    objc_registerClassPair(c);
    return gSIPseudoClass = c;
}
static id SIPseudoFor(NSDictionary *row) {
  @synchronized (gSILock) {   // (the monitor may ask from more than one queue)
    if (!gSIPseudo) gSIPseudo = [NSMutableDictionary dictionary];
    id p = gSIPseudo[row[@"id"]];
    if (!p) {
        Class c = SIPseudoClass();
        SEL i3 = sel_registerName("initWithBundleIdentifier:name:vendorName:");
        if (!c || ![c instancesRespondToSelector:i3]) return nil;
        p = [[c alloc] initWithBundleIdentifier:row[@"id"] name:row[@"name"] vendorName:row[@"info"]];
        if (!p) return nil;
        gSIPseudo[row[@"id"]] = p;
    }
    objc_setAssociatedObject(p, &kSIRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (the latest result's figures)
    return p;
  }
}
static BOOL SIIsPseudo(id app) { return gSIPseudoClass && [app isKindOfClass:gSIPseudoClass]; }
// The rows' pseudo apps, when they are to be shown (the result fresh, and it fits in the page's System Data: gSIV1Fits).
static NSArray *SIV1Pseudos(id monitor) {
    if (!gSIOn) return nil;
    SITouch();
    uint64_t total = 0;
    NSArray<NSDictionary *> *rows = SIRowsNow(&total);
    if (!rows) return nil;
    if (gSIV1Fits < 0 && [monitor respondsToSelector:@selector(categorySizes)]) {   // (the check is made where the categories are read)
        id cs = ((id (*)(id, SEL))objc_msgSend)(monitor, @selector(categorySizes));
        if ([cs respondsToSelector:@selector(dictionary)]) (void)((id (*)(id, SEL))objc_msgSend)(cs, @selector(dictionary));
    }
    if (gSIV1Fits != 1) return nil;
    NSMutableArray *ps = [NSMutableArray array];
    for (NSDictionary *r in rows) { id p = SIPseudoFor(r); if (p) [ps addObject:p]; }
    return ps;
}
static NSArray *SIPlus(NSArray *apps, NSArray *ps, BOOL bySize) {
    if (!ps.count || ![apps isKindOfClass:NSArray.class]) return apps;
    NSMutableArray *m = [NSMutableArray arrayWithCapacity:apps.count + ps.count];
    NSMutableSet *mine = [NSMutableSet set];   // (1.9.0.1: a web app of ours: Apple's own entry for it, if the list has one, gives way to our row)
    for (id p in ps) if ([SIRowOf(p)[@"kind"] intValue] == kMSBDSIWebApp) [mine addObject:SIRowOf(p)[@"app"]];
    for (id a in apps) {
        if (SIIsPseudo(a)) continue;
        id bid = mine.count && [a respondsToSelector:@selector(bundleIdentifier)] ? ((id (*)(id, SEL))objc_msgSend)(a, @selector(bundleIdentifier)) : nil;
        if (bid && [mine containsObject:bid]) continue;
        [m addObject:a];
    }
    for (id p in ps) {
        NSUInteger at = m.count;
        if (bySize) {   // (the list sorted by size: each row where its size puts it)
            long long mine = SIRowBytes(p);
            for (NSUInteger i = 0; i < m.count; i++) {
                id v = [m[i] respondsToSelector:@selector(appSize)] ? ((id (*)(id, SEL))objc_msgSend)(m[i], @selector(appSize)) : nil;
                long long t = [v respondsToSelector:sel_registerName("userTotal")] ? ((long long (*)(id, SEL))objc_msgSend)(v, sel_registerName("userTotal")) : 0;
                if (t < mine) { at = i; break; }
            }
        }
        [m insertObject:p atIndex:at];
    }
    return m;
}

%group SIV1
%hook STStorageAppsMonitor
- (id)apps {
    id r = %orig;
    @try { return SIPlus(r, SIV1Pseudos(self), NO); } @catch (NSException *e) { return r; }
}
- (id)allApps {
    id r = %orig;
    @try { return SIPlus(r, SIV1Pseudos(self), NO); } @catch (NSException *e) { return r; }
}
- (id)appsSortedBySize {
    id r = %orig;
    @try { return SIPlus(r, SIV1Pseudos(self), YES); } @catch (NSException *e) { return r; }
}
- (id)appWithIdentifier:(id)ident {
    if (gSIOn && [ident isKindOfClass:NSString.class] && MSBDSIIsOurs([ident UTF8String])) {
        NSDictionary *row = SIRowWithID(ident);
        id p = row ? SIPseudoFor(row) : nil;
        if (p) return p;
    }
    return %orig;
}
- (id)categorySizes {
    id d = %orig;
    if (d && gSIOn) objc_setAssociatedObject(d, &kSICatsMark, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (only this dictionary gets our category)
    return d;
}
%end
%hook STSizeDict
- (id)dictionary {
    id d = %orig;
    if (!gSIOn || ![d isKindOfClass:NSDictionary.class] || !objc_getAssociatedObject(self, &kSICatsMark) || d[kSICategory]) return d;
    @try {
        uint64_t total = 0;
        NSArray *rows = SIRowsNow(&total);
        uint64_t osPart = rows ? SIOSPart(rows) : 0;
        NSString *sysKey = SISystemCategoryKey();
        int fits = 0;
        id sv = nil, sysv = nil, appsv = nil;
        NSString *appsKey = SIAppsCategoryKey();
        if (rows) {   // (each part must fit in its figure: iPadOS's = its category (and its list row), System Data's = the page's own, MSBDSIFitsSplit)
            long long cats = 0; SEL ut = sel_registerName("userTotal");
            for (id k in d) { id v = d[k]; if ([v respondsToSelector:ut]) cats += ((long long (*)(id, SEL))objc_msgSend)(v, ut); }
            long long sys = SIS64(sysKey ? d[sysKey] : nil, "userTotal"), list = oSISysVol ? oSISysVol() : -1;
            if (osPart && gSIV1OSShown && list > 0 && sys == list - (long long)gSIV1OSShown) sys = list;   // (a category read through our hook already: Apple's own)
            uint64_t other = 0, osFig = 0;
            BOOL page = SIV1PageSystemData(cats, &other);
            if (osPart) osFig = sys > 0 && list > 0 ? (uint64_t)MIN(sys, list) : 0;   // (16: the bar's iPadOS and the list's iPadOS row both lose it)
            fits = page && MSBDSIFitsSplit(osFig, osPart, other, total - osPart);
            uint64_t webFixed = 0, web = rows ? SIWebShare(rows, &webFixed) : 0;
            if (fits && web && appsKey) appsv = SIAppsPlus(d[appsKey], web, webFixed);   // (1.9.0.1: the web apps and the engine in Apple's Apps)
            if (fits) { sv = SIVector(0, (long long)(appsv ? total - web : total)); if (osPart) sysv = SIVector(0, sys - (long long)osPart); }
            if (fits && (!sv || (osPart && !sysv))) fits = 0;
            SISLog(@"rows %.2f GB (%.2f GB of it on Preboot, out of iPadOS) vs iPadOS %.2f GB (list %.2f GB), System Data %.2f GB (page %d): %@", total / 1e9, osPart / 1e9,
                   sys / 1e9, list / 1e9, other / 1e9, page, fits ? @"shown" : @"stock page");
        }
        uint64_t shownBefore = gSIV1OSShown;
        gSIV1OSShown = fits ? osPart : 0;
        BOOL had = gSIV1Fits >= 0, changed = fits != gSIV1Fits || gSIV1OSShown != shownBefore;
        gSIV1Fits = fits;
        // (the rows come or go: the list follows the bar; and whenever the Preboot part out of iPadOS changes, the first time too: the list's iPadOS
        //  row was made before this check, from STSizeOfSystemVolume's stock figure)
        if (changed && (had || gSIV1OSShown)) dispatch_async(dispatch_get_main_queue(), ^{ SIRefreshPages(); });
        if (!fits) return d;
        NSMutableDictionary *n = [d mutableCopy];
        if (SIS64(sv, "userTotal") > 0) n[kSICategory] = sv;   // (1.9.0.1: web app rows alone: no Jailbreak segment of 0)
        if (appsv) n[appsKey] = appsv;
        if (sysv) n[sysKey] = sysv;
        return n;
    } @catch (NSException *e) { return d; }
}
%end
%end

%group SIV1Cells
// The icon of a row of ours: every image the page gives the cell (its own lookup finds no app for our ids: a blank) becomes the row's.
// (362) The app page's header cell sets its icon from -refreshCellContentsWithSpecifier: while it is being made (inside
// -initWithStyle:reuseIdentifier:specifier:, before the cell holds its specifier; measured on 16.7.7, Settings' own log: "specifier 0"), so
// the app comes from the last specifier that method was given when the cell has none (kSICellAppKey; our pseudo apps only, else cleared).
static const char kSICellAppKey = 0;
static UIImage *SICellIcon(id cell, UIImage *icon) {
    if (!gSIOn) return icon;
    @try {
        id spec = [cell respondsToSelector:@selector(specifier)] ? [cell specifier] : nil;
        id app = spec ? ([spec respondsToSelector:@selector(propertyForKey:)] ? [spec propertyForKey:@"stStorageApp"] : nil) : objc_getAssociatedObject(cell, &kSICellAppKey);
        SISLog(@"setIcon: on %s: specifier %d, app %s, ours %d", class_getName(object_getClass(cell)), spec != nil, app ? class_getName(object_getClass(app)) : "none", SIIsPseudo(app));
        if (!SIIsPseudo(app)) return icon;
        UIImage *mine = SIIcon(SIRowOf(app));
        SISLog(@"cell icon for a row of kind %d: %d", [SIRowOf(app)[@"kind"] intValue], mine != nil);
        return mine ?: icon;
    } @catch (NSException *e) { return icon; }
}
%hook STStorageTableCell
- (void)setIcon:(UIImage *)icon {
    UIImage *i = SICellIcon(self, icon);
    %orig(i);
}
%end
%hook STStorageAppHeaderCell
- (void)refreshCellContentsWithSpecifier:(id)spec {   // (362: the app this cell is being made for, for SICellIcon while it has no specifier yet)
    if (gSIOn) {
        id app = nil;
        @try { app = [spec respondsToSelector:@selector(propertyForKey:)] ? [spec propertyForKey:@"stStorageApp"] : nil; } @catch (NSException *e) { app = nil; }
        objc_setAssociatedObject(self, &kSICellAppKey, SIIsPseudo(app) ? app : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    %orig;
}
- (void)setIcon:(UIImage *)icon {
    UIImage *i = SICellIcon(self, icon);
    %orig(i);
}
%end
%end

static NSString *(*oSIName)(NSString *);
static NSString *h_SIName(NSString *k) {
    if (gSIOn && [k isKindOfClass:NSString.class] && [k isEqualToString:kSICategory]) return TX(@"Jailbreak");
    return oSIName ? oSIName(k) : k;
}
static id (*oSIColor)(id);
static id h_SIColor(id k) {
    if (gSIOn && [k isKindOfClass:NSString.class] && [k isEqualToString:kSICategory]) return UIColor.systemIndigoColor;
    return oSIColor ? oSIColor(k) : nil;
}
static void (*oSILoadIcon)(id, id);
static void h_SILoadIcon(id appID, id block) {
    if (gSIOn && block && [appID isKindOfClass:NSString.class] && MSBDSIIsOurs([appID UTF8String])) {
        NSDictionary *row = SIRowWithID(appID);
        SISLog(@"table icon asked for one of our ids: row %d", row != nil);
        if (row) {
            void (^b)(id) = block; UIImage *img = SIIcon(row);
            dispatch_async(dispatch_get_main_queue(), ^{ b(img); });
            return;
        }
    }
    if (oSILoadIcon) oSILoadIcon(appID, block);
}

// ---- iPadOS 17-18: the SwiftUI page (SpaceAttribution) -----------------------------------------------------------------------------------------
static const char kSIStockKey = 0;
static unsigned long long SIU64(id o, const char *sel) {
    SEL s = sel_registerName(sel);
    return o && [o respondsToSelector:s] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(o, s) : 0;
}
// One update's results: appData given our rows and System Data's entry their total less (on a copy of Apple's dictionary, kept for the next
// adjustment: a new result, or the switch turned off, starts again from Apple's own). (1.9.0.1) A web app's row shows its bundle as App Size and,
// as Documents & Data, Apple's own measure of its containers when Apple has one (its hidden entry), else the helper's; an entry of Apple's that
// lists the web app itself gives way to our row (MSBDSIWebAppParts says which figure each part comes out of).
static void SIV2Adjust(id r) {
    SEL getAD = sel_registerName("appData"), getHidden = sel_registerName("hiddenAppsData");
    if (!r || ![r respondsToSelector:getAD]) return;
    @synchronized (r) {
        NSDictionary *stock = objc_getAssociatedObject(r, &kSIStockKey);
        if (!stock) {
            stock = ((id (*)(id, SEL))objc_msgSend)(r, getAD);
            if (![stock isKindOfClass:NSDictionary.class]) return;
            objc_setAssociatedObject(r, &kSIStockKey, stock, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        uint64_t total = 0;
        NSArray<NSDictionary *> *rows = SIRowsNow(&total);
        static int major = -1;
        if (major < 0) major = (int)NSProcessInfo.processInfo.operatingSystemVersion.majorVersion;
        BOOL inOS = MSBDSIPrebootInOS(major);
        NSDictionary *hidden = [r respondsToSelector:getHidden] ? ((id (*)(id, SEL))objc_msgSend)(r, getHidden) : nil;
        if (![hidden isKindOfClass:NSDictionary.class]) hidden = nil;
        uint64_t osPart = 0, sdPart = 0;   // (17-18: the rows on the Preboot volume out of iPadOS's entry, the rest out of System Data's)
        NSMutableArray<NSArray *> *shown = [NSMutableArray array];   // ([row, App Size, Documents & Data, Apple's key to drop or NSNull])
        for (NSDictionary *row in rows) {
            uint64_t b = [row[@"bytes"] unsignedLongLongValue], pre = [row[@"preboot"] unsignedLongLongValue], f = [row[@"fixed"] unsignedLongLongValue];
            uint64_t dd = b - f, fos = inOS ? pre : 0, fsd = b - fos;
            id drop = NSNull.null;
            if ([row[@"kind"] intValue] == kMSBDSIWebApp) {
                NSString *app = row[@"app"]; int where = kMSBDSIAppleNone; id e = nil;
                for (id k in stock) if ([k isKindOfClass:NSSet.class] && [k containsObject:app]) { e = stock[k]; where = kMSBDSIAppleListed; drop = k; break; }
                if (where == kMSBDSIAppleListed && [drop count] != 1) continue;   // (listed together with other ids: Apple's row stays, ours is not added)
                if (!e) for (id k in hidden) if ([k isKindOfClass:NSSet.class] && [k containsObject:app]) { e = hidden[k]; where = kMSBDSIAppleHidden; break; }
                MSBDSIWebAppParts(where, SIU64(e, "fixedSize"), SIU64(e, "dataSize"), f, b - f, inOS && pre > 0, &f, &dd, &fsd, &fos);
            }
            osPart += fos; sdPart += fsd;
            [shown addObject:@[ row, @(f), @(dd), drop ]];
        }
        id sdKey = nil, sysKey = nil;
        for (id k in stock) if ([k isKindOfClass:NSSet.class]) {
            if ([k containsObject:@"com.apple.fakeapp.SystemData"]) sdKey = k;
            else if ([k containsObject:@"com.apple.fakeapp.System"]) sysKey = k;
        }
        Class SAS = objc_getClass("SAAppSize");
        SEL mk = sel_registerName("newWithFixedSize:andDataSize:"), setData = sel_registerName("setDataSize:");
        id sdv = sdKey ? stock[sdKey] : nil, sysv = sysKey ? stock[sysKey] : nil;
        unsigned long long sdData = SIU64(sdv, "dataSize"), sysData = SIU64(sysv, "dataSize");
        BOOL sysOK = !osPart || (sysv && [sysv respondsToSelector:setData]);
        if (!rows || !shown.count || !sdv || !SAS || ![SAS respondsToSelector:mk] || ![sdv respondsToSelector:setData] || !sysOK || !MSBDSIFitsSplit(sysData, osPart, sdData, sdPart)) {
            if (rows && sdv) SISLog(@"rows %.2f GB (%.2f GB on Preboot) do not fit in iPadOS %.2f GB / System Data %.2f GB: stock page", (osPart + sdPart) / 1e9, osPart / 1e9, sysData / 1e9, sdData / 1e9);
            [r setValue:stock forKey:@"appData"];
            return;
        }
        id sdv2 = [sdv copy];
        ((void (*)(id, SEL, unsigned long long))objc_msgSend)(sdv2, setData, sdData - sdPart);
        NSMutableDictionary *nad = [stock mutableCopy];
        nad[sdKey] = sdv2;
        if (osPart) {
            id sysv2 = [sysv copy];
            ((void (*)(id, SEL, unsigned long long))objc_msgSend)(sysv2, setData, sysData - osPart);
            nad[sysKey] = sysv2;
        }
        SISLog(@"rows %.2f GB: %.2f GB out of iPadOS (%.2f GB), %.2f GB out of System Data (%.2f GB)", (osPart + sdPart) / 1e9, osPart / 1e9, sysData / 1e9, sdPart / 1e9, sdData / 1e9);
        SEL vn = sel_registerName("setVendorName:"), appSet = sel_registerName("setAppSet:vendorName:");
        for (NSArray *s in shown) {
            NSDictionary *row = s[0];
            id v = ((id (*)(id, SEL, unsigned long long, unsigned long long))objc_msgSend)(SAS, mk, [s[1] unsignedLongLongValue], [s[2] unsignedLongLongValue]);
            if (!v) continue;
            if ([v respondsToSelector:vn]) ((void (*)(id, SEL, id))objc_msgSend)(v, vn, row[@"info"]);
            if (s[3] != NSNull.null) [nad removeObjectForKey:s[3]];
            nad[[NSSet setWithObject:row[@"id"]]] = v;
        }
        [r setValue:nad forKey:@"appData"];
        if ([r respondsToSelector:appSet])   // (18: the detail page's line under the name)
            for (NSArray *s in shown) ((void (*)(id, SEL, id, id))objc_msgSend)(r, appSet, [NSSet setWithObject:s[0][@"id"]], s[0][@"info"]);
    }
}
static const char kSIWrappedKey = 0;
static id SIWrap(id sizer, id handler) {
    if (!handler || objc_getAssociatedObject(handler, &kSIWrappedKey)) return handler;
    BOOL (^orig)(id, id) = [handler copy];
    __weak id weakSizer = sizer;   // (the sizer keeps this handler: a strong sizer here would keep both for ever)
    id wrapped = [^BOOL(id results, id err) {
        @try {
            if (results && gSIOn) {
                SITouch();
                SIV2Adjust(results);
                @synchronized (gSILock) { gSIV2Sizer = weakSizer; gSIV2Handler = orig; gSIV2Results = results; }
            }
        } @catch (NSException *e) { SISLog(@"adjust: %@", e.reason); }
        return orig(results, err);
    } copy];
    objc_setAssociatedObject(wrapped, &kSIWrappedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return wrapped;
}
// The row names: LSApplicationRecord for our ids (the page looks each id up) -- a stand-in: the owning app's record, else Settings' own, as a
// subclass that answers with the row's name and id. Every other id goes to Apple's code unchanged.
static const char kSIRecRowKey = 0;
static id rec_name(id self, SEL _cmd) { NSDictionary *r = objc_getAssociatedObject(self, &kSIRecRowKey); return r[@"name"] ?: @""; }
static id rec_id(id self, SEL _cmd) { NSDictionary *r = objc_getAssociatedObject(self, &kSIRecRowKey); return r[@"id"] ?: @MSBD_SI_ID_PREFIX "row"; }
// (362) The header's lines on 17-18 (common/StorageItems.h MSBDSIStandInGivesVersion): no version and no persistent identifier (the page looks
// the version up again by it), and the owning app's iTunesMetadata as a subclass that answers artistName with the row's text (the vendor line).
static id rec_nil(id self, SEL _cmd) { return nil; }
static const char kSIMetaRowKey = 0;
static id meta_artist(id self, SEL _cmd) { NSDictionary *r = objc_getAssociatedObject(self, &kSIMetaRowKey); return r[@"info"] ?: @""; }
static Class SIMetaClass(Class base) {
    static NSMutableDictionary<NSString *, Class> *made;
    if (!made) made = [NSMutableDictionary dictionary];
    if ([made.allValues containsObject:base]) return base;   // (already ours)
    NSString *key = NSStringFromClass(base);
    if (made[key]) return made[key];
    Method ma = class_getInstanceMethod(base, sel_registerName("artistName"));
    if (!ma) return nil;   // (no vendor line to give)
    NSString *name = [@"MSBDStorageItemMetadata_" stringByAppendingString:key];
    Class c = objc_getClass(name.UTF8String);
    if (!c) {
        c = objc_allocateClassPair(base, name.UTF8String, 0);
        if (!c) return nil;
        class_addMethod(c, sel_registerName("artistName"), (IMP)meta_artist, method_getTypeEncoding(ma));
        objc_registerClassPair(c);
    }
    made[key] = c;
    return c;
}
static id rec_meta(id self, SEL _cmd) {
    struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
    id m = ((id (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    if (!m) return nil;
    @synchronized (gSILock) {
        Class sub = SIMetaClass(object_getClass(m));
        if (!sub) return m;
        objc_setAssociatedObject(m, &kSIMetaRowKey, objc_getAssociatedObject(self, &kSIRecRowKey), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (object_getClass(m) != sub) object_setClass(m, sub);
    }
    return m;
}
static Class SIRecordClass(Class base) {
    static NSMutableDictionary<NSString *, Class> *made;
    if (!made) made = [NSMutableDictionary dictionary];
    NSString *key = NSStringFromClass(base);
    if (made[key]) return made[key];
    NSString *name = [@"MSBDStorageItemRecord_" stringByAppendingString:key];
    Class c = objc_getClass(name.UTF8String);
    if (!c) {
        c = objc_allocateClassPair(base, name.UTF8String, 0);
        if (!c) return nil;
        Method mn = class_getInstanceMethod(base, @selector(localizedName)), mb = class_getInstanceMethod(base, @selector(bundleIdentifier));
        if (mn) class_addMethod(c, @selector(localizedName), (IMP)rec_name, method_getTypeEncoding(mn));
        Method ms = class_getInstanceMethod(base, sel_registerName("localizedShortName"));
        if (ms) class_addMethod(c, sel_registerName("localizedShortName"), (IMP)rec_name, method_getTypeEncoding(ms));
        if (mb) class_addMethod(c, @selector(bundleIdentifier), (IMP)rec_id, method_getTypeEncoding(mb));
        for (const char *const *s = (const char *const[]){ "shortVersionString", "persistentIdentifier", NULL }; *s; s++) {   // (362)
            Method m = class_getInstanceMethod(base, sel_registerName(*s));
            if (m) class_addMethod(c, sel_registerName(*s), (IMP)rec_nil, method_getTypeEncoding(m));
        }
        Method mm = class_getInstanceMethod(base, sel_registerName("iTunesMetadata"));
        if (mm) class_addMethod(c, sel_registerName("iTunesMetadata"), (IMP)rec_meta, method_getTypeEncoding(mm));
        objc_registerClassPair(c);
    }
    made[key] = c;
    return c;
}
// The icon an id of ours gets on the SwiftUI page: the owning app's; the jailbreak's app for Jailbreak, the package manager for Package
// Downloads, Settings for Tweaks, Files for macOS and named folders (each only when installed: else Settings').
static NSString *SIInstalled(NSArray<NSString *> *ids) {
    Class LS = objc_getClass("LSApplicationRecord");
    for (NSString *b in ids) {
        id rec = LS ? [[LS alloc] initWithBundleIdentifier:b allowPlaceholder:NO error:NULL] : nil;
        if (rec) return b;
    }
    return @"com.apple.Preferences";
}
static NSString *SIIconBundleNow(NSDictionary *row) {
    if ([row[@"app"] length]) return row[@"app"];
    switch ([row[@"kind"] intValue]) {
        case kMSBDSIJailbreak: return SIInstalled(@[ @"com.opa334.Dopamine", @"com.opa334.Dopamine.roothide", @"in.palera.loader", @"com.samiiau.loader" ]);
        case kMSBDSIPackages: return SIInstalled(@[ @"org.coolstar.SileoStore", @"xyz.willy.Zebra", @"com.saurik.Cydia" ]);
        case kMSBDSITweaks: return @"com.apple.Preferences";
        case kMSBDSIWebEngine: return SIInstalled(@[ @MSBD_SI_WEBENGINE_ICON_APP ]);   // (1.9.0.1: Reynard, whose Gecko it is; else Settings')
        default: return SIInstalled(@[ @"com.apple.DocumentsApp" ]);
    }
}
static NSString *SIIconBundle(NSDictionary *row) {   // (looked up once per row id and kind: the page makes an icon each time a row shows)
    static NSMutableDictionary<NSString *, NSString *> *made;
    NSString *key = [NSString stringWithFormat:@"%@|%@", row[@"id"], row[@"kind"]], *b = nil;
    @synchronized (gSILock) { if (!made) made = [NSMutableDictionary dictionary]; b = made[key]; }
    if (b) return b;
    b = SIIconBundleNow(row);
    if (b) @synchronized (gSILock) { made[key] = b; }
    return b;
}

%group SIV2
%hook SAAppSizer
- (void)startObservingWithUpdateHandler:(id)handler {
    id wrapped = SIWrap(self, handler);
    %orig(wrapped);
}
- (void)startObservingWithScanOptions:(unsigned long long)options updateHandler:(id)handler {
    id wrapped = SIWrap(self, handler);
    %orig(options, wrapped);
}
%end
%hook LSApplicationRecord
- (id)initWithBundleIdentifier:(NSString *)bid allowPlaceholder:(BOOL)placeholder error:(NSError **)error {
    if (!gSIOn || ![bid isKindOfClass:NSString.class] || !MSBDSIIsOurs(bid.UTF8String)) return %orig;
    NSDictionary *row = SIRowWithID(bid);
    if (!row) return %orig;
    NSString *appID = row[@"app"];
    id r = nil;
    if (appID.length) r = %orig(appID, placeholder, error);
    if (!r) r = [[objc_getClass("LSApplicationRecord") alloc] initWithBundleIdentifier:@"com.apple.Preferences" allowPlaceholder:placeholder error:error];
    Class sub = r ? SIRecordClass(object_getClass(r)) : nil;
    if (!sub) return r;
    objc_setAssociatedObject(r, &kSIRecRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    object_setClass(r, sub);
    return r;
}
%end
%end
%group SIV2Icons
%hook ISBundleIdentifierIcon
- (id)initWithBundleIdentifier:(NSString *)bid {
    if (gSIOn && [bid isKindOfClass:NSString.class] && MSBDSIIsOurs(bid.UTF8String)) {
        NSDictionary *row = SIRowWithID(bid);
        NSString *icon = row ? SIIconBundle(row) : nil;
        if (icon) return %orig(icon);
    }
    return %orig;
}
%end
%end

// (362) The app page a row of ours opens (STStorageAppDetailController; 15-16 its app is our pseudo app, 17-18 an STStorageApp made from our
// record stand-in with our row id): rows the row has nothing for are left out (common/StorageItems.h MSBDSIPageShowsDataRow: the Web Engine's
// "Documents & Data", found by its getter, -dataSizeString:). The page's own list (_specifiers) holds what it returns.
static SEL SISpecGetter(id spec) {
    Ivar iv = spec ? class_getInstanceVariable(object_getClass(spec), "getter") : NULL;
    return iv ? *(SEL *)((char *)(__bridge void *)spec + ivar_getOffset(iv)) : NULL;
}
static NSArray *SIPageRows(id page, NSArray *specs) {
    if (!gSIOn || ![specs isKindOfClass:NSArray.class] || !specs.count) return specs;
    SEL sa = sel_registerName("storageApp");
    id app = [page respondsToSelector:sa] ? ((id (*)(id, SEL))objc_msgSend)(page, sa) : nil;
    if (!app && [page respondsToSelector:@selector(specifier)]) { id sp = [page specifier]; app = [sp respondsToSelector:@selector(propertyForKey:)] ? [sp propertyForKey:@"stStorageApp"] : nil; }
    NSDictionary *row = nil;
    if (SIIsPseudo(app)) row = SIRowOf(app);
    else if ([app respondsToSelector:@selector(bundleIdentifier)]) {
        NSString *bid = ((id (*)(id, SEL))objc_msgSend)(app, @selector(bundleIdentifier));
        if ([bid isKindOfClass:NSString.class] && MSBDSIIsOurs(bid.UTF8String)) row = SIRowWithID(bid);
    }
    if (!row.count || MSBDSIPageShowsDataRow([row[@"kind"] intValue])) return specs;
    SEL dss = sel_registerName("dataSizeString:");
    NSMutableArray *m = nil;
    for (id s in specs) if (SISpecGetter(s) == dss) { if (!m) m = [specs mutableCopy]; [m removeObjectIdenticalTo:s]; }
    if (!m) return specs;
    Ivar iv = class_getInstanceVariable(object_getClass(page), "_specifiers");
    if (!iv) return specs;
    object_setIvarWithStrongDefault(page, iv, m);
    SISLog(@"page of a row of kind %d: %lu rows (Documents & Data left out)", [row[@"kind"] intValue], (unsigned long)m.count);
    return m;
}
%group SIPage
%hook STStorageAppDetailController
- (id)specifiers {
    id r = %orig;
    @try { return SIPageRows(self, r); } @catch (NSException *e) { return r; }
}
%end
%end

// ---- installing: when the page's code is loaded and the switch is on (with it off nothing of this file is hooked) ---------------------------------
static BOOL gSIV1Done, gSIV2Done, gSIPageDone;
static void SITryInstall(void) {
    if (!gSIOn) return;
    Class page = objc_getClass("STStorageAppDetailController");   // (362: StorageSettings.bundle on 15-16, StorageSettingsUI.bundle on 17-18)
    if (!gSIPageDone && page) {
        gSIPageDone = YES;
        if (class_getInstanceMethod(page, @selector(specifiers)) && class_getInstanceVariable(page, "_specifiers")) { %init(SIPage); SISLog(@"app page hook in"); }
        else SISLog(@"app page not as known: not hooked");
    }
    if (!gSIV1Done && objc_getClass("STStorageAppsMonitor") && objc_getClass("STStorageApp") && objc_getClass("STSizeDict") && objc_getClass("STSizeVector")) {
        gSIV1Done = YES;
        Class mon = objc_getClass("STStorageAppsMonitor"), sd = objc_getClass("STSizeDict");
        BOOL known = YES;
        for (const char *const *s = (const char *const[]){ "apps", "allApps", "appsSortedBySize", "appWithIdentifier:", "categorySizes", NULL }; *s; s++)
            if (!class_getInstanceMethod(mon, sel_registerName(*s))) known = NO;
        if (!class_getInstanceMethod(sd, sel_registerName("dictionary")) || ![objc_getClass("STStorageApp") instancesRespondToSelector:sel_registerName("initWithBundleIdentifier:name:vendorName:")]) known = NO;
        if (known) {   // (a page we do not know -- a selector missing: nothing is hooked)
            DM_FEATURE_MARK("storage-items");
            %init(SIV1);
            BOOL cells = class_getInstanceMethod(objc_getClass("STStorageTableCell"), @selector(setIcon:)) && class_getInstanceMethod(objc_getClass("STStorageAppHeaderCell"), @selector(setIcon:))
                         && class_getInstanceMethod(objc_getClass("STStorageAppHeaderCell"), @selector(refreshCellContentsWithSpecifier:));
            if (cells) %init(SIV1Cells);
            SISLog(@"classic page cells hooked %d (table cell %d, header cell %d)", cells, objc_getClass("STStorageTableCell") != Nil, objc_getClass("STStorageAppHeaderCell") != Nil);
            void *fn = dlsym(RTLD_DEFAULT, "STNameForCategoryKey"), *fc = dlsym(RTLD_DEFAULT, "STColorForCategoryKey"), *fi = dlsym(RTLD_DEFAULT, "STLoadTableIconForAppID");
            if (fn) MSHookFunction(fn, (void *)h_SIName, (void **)&oSIName);
            if (fc) MSHookFunction(fc, (void *)h_SIColor, (void **)&oSIColor);
            if (fi) MSHookFunction(fi, (void *)h_SILoadIcon, (void **)&oSILoadIcon);
            void *fs = MSBDSIPrebootInOS((int)NSProcessInfo.processInfo.operatingSystemVersion.majorVersion) ? dlsym(RTLD_DEFAULT, "STSizeOfSystemVolume") : NULL;
            if (fs) MSHookFunction(fs, (void *)h_SISysVol, (void **)&oSISysVol);   // (16: the list's iPadOS row; no hook, no Preboot rows out of iPadOS)
            SISLog(@"classic page hooks in (name %d colour %d icon %d iPadOS row %d)", oSIName != NULL, oSIColor != NULL, oSILoadIcon != NULL, oSISysVol != NULL);
        } else SISLog(@"classic page not as known: not hooked");
    }
    if (!gSIV2Done && objc_getClass("SAAppSizer") && objc_getClass("SAAppSize")) {
        gSIV2Done = YES;
        Class sz = objc_getClass("SAAppSizer"), ls = objc_getClass("LSApplicationRecord");
        BOOL known = ls && class_getInstanceMethod(sz, sel_registerName("startObservingWithUpdateHandler:")) && class_getInstanceMethod(sz, sel_registerName("startObservingWithScanOptions:updateHandler:"))
                     && class_getInstanceMethod(ls, sel_registerName("initWithBundleIdentifier:allowPlaceholder:error:"))
                     && [objc_getClass("SAAppSize") respondsToSelector:sel_registerName("newWithFixedSize:andDataSize:")];
        if (known) {
            DM_FEATURE_MARK("storage-items");
            %init(SIV2);
            dlopen("/System/Library/PrivateFrameworks/IconServices.framework/IconServices", RTLD_NOW);   // (ISIcon: loaded by the page itself, maybe later)
            Class is = objc_getClass("ISBundleIdentifierIcon");
            BOOL icons = is && class_getInstanceMethod(is, sel_registerName("initWithBundleIdentifier:"));
            if (icons) %init(SIV2Icons);
            SISLog(@"SwiftUI page hooks in (icons %d)", icons);
        } else SISLog(@"SwiftUI page not as known: not hooked");
    }
}
static void SIBundleLoaded(CFNotificationCenterRef center, void *observer, CFNotificationName name, const void *object, CFDictionaryRef info) { SITryInstall(); }
static void SIImageAdded(const struct mach_header *mh, intptr_t slide) {
    if (!gSIOn || (gSIV1Done && gSIV2Done && gSIPageDone)) return;
    static BOOL queued;
    if (queued || !(objc_getClass("STStorageAppsMonitor") || objc_getClass("SAAppSizer") || (!gSIPageDone && objc_getClass("STStorageAppDetailController")))) return;
    queued = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ queued = NO; SITryInstall(); });
}
%ctor {
    gSILock = [NSObject new];
    if (!gSIOn) return;   // (hold MSBD_SI_ON 0: Apple's stock page, nothing hooked)
    int t2 = 0;
    notify_register_dispatch(MSBD_SI_UPDATED, &t2, dispatch_get_main_queue(), ^(int t) {
        if (!gSIOn) return;
        @synchronized (gSILock) { gSIMtime.tv_sec = 0; }   // (read again)
        gSIV1Fits = -1;
        SIRefreshPages();
    });
    SITryInstall();
    CFNotificationCenterAddObserver(CFNotificationCenterGetLocalCenter(), NULL, SIBundleLoaded, (__bridge CFStringRef)NSBundleDidLoadNotification, NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
    _dyld_register_func_for_add_image(SIImageAdded);
}
