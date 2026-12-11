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
static BOOL gSIComplete;
static struct timespec gSIMtime;
static ino_t gSIIno;
static uint64_t SIUsedNow(void) {
    struct statfs fs;
    return statfs("/private/var", &fs) == 0 ? MSBDSIUsed(fs.f_blocks, fs.f_bavail, fs.f_bsize) : 0;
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
            BOOL bad = ![rows isKindOfClass:NSArray.class] || [d[@"v"] intValue] != 2;   // (2: each row says how many of its bytes are on the Preboot volume)
            for (NSDictionary *r in (bad ? @[] : rows)) {
                if (![r isKindOfClass:NSDictionary.class]) { bad = YES; break; }
                NSString *rid = r[@"id"], *name = r[@"name"], *info = r[@"info"], *app = r[@"app"]; NSNumber *bytes = r[@"bytes"], *kind = r[@"kind"], *pre = r[@"preboot"];
                if (![rid isKindOfClass:NSString.class] || !MSBDSIIsOurs(rid.UTF8String) || ![name isKindOfClass:NSString.class] || !name.length
                    || ![bytes isKindOfClass:NSNumber.class] || !bytes.unsignedLongLongValue || ![kind isKindOfClass:NSNumber.class] || ![pre isKindOfClass:NSNumber.class]) { bad = YES; break; }
                [ok addObject:@{ @"id": rid, @"name": name, @"bytes": bytes, @"kind": kind, @"preboot": @(MIN(pre.unsignedLongLongValue, bytes.unsignedLongLongValue)),
                                 @"info": [info isKindOfClass:NSString.class] ? info : @"", @"app": [app isKindOfClass:NSString.class] ? app : @"" }];
                sum += bytes.unsignedLongLongValue;
            }
            if (!bad && ok.count) { gSIRows = ok; gSIRowsTotal = sum; }
            SISLog(@"result read: %lu rows, %.2f GB, complete %d, bad %d", (unsigned long)ok.count, sum / 1e9, gSIComplete, bad);
        }
        if (!gSIRows || !MSBDSIFresh(SIUsedNow(), gSIUsedThen, gSIComplete)) return nil;
        if (total) *total = gSIRowsTotal;
        return gSIRows;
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
// A page starts sizing: the first call after a minute without any asks the helper for a new measurement (it answers with MSBD_SI_UPDATED).
static void SITouch(void) {
    static double last = 0;
    double now = CFAbsoluteTimeGetCurrent();
    BOOL fresh = now - last > 60 || now < last;
    last = now;
    if (fresh && gSIOn) { notify_post(MSBD_SI_MEASURE); SISLog(@"measure asked"); }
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
static UIImage *SIIcon(NSDictionary *row) {
    NSString *app = row[@"app"];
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
    id sizer = gSIV2Sizer, h = nil, r = nil;
    @synchronized (gSILock) { h = gSIV2Handler; r = gSIV2Results; }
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
static id SIVector(long long fixed, long long data) {
    Class sv = objc_getClass("STSizeVector");
    SEL s = sel_registerName("fixed:docsAndData:purgeable:");
    return sv && [sv respondsToSelector:s] ? ((id (*)(id, SEL, long long, long long, long long))objc_msgSend)(sv, s, fixed, data, 0) : nil;
}
static NSDictionary *SIRowOf(id self) { NSDictionary *r = objc_getAssociatedObject(self, &kSIRowKey); return [r isKindOfClass:NSDictionary.class] ? r : @{}; }
static long long SIRowBytes(id self) { return [SIRowOf(self)[@"bytes"] longLongValue]; }
static id pa_appSize(id self, SEL _cmd) { return SIVector(0, SIRowBytes(self)); }
static long long pa_size(id self, SEL _cmd) { return SIRowBytes(self); }
static long long pa_zero(id self, SEL _cmd) { return 0; }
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
    SIOverAll(c, base, (const char *const[]){ "totalSize", "dynamicSize", "docAndDataSize", "docsAndDataSize", "dataContainerSize", NULL }, (IMP)pa_size);
    SIOverAll(c, base, (const char *const[]){ "staticSize", "appContainerSize", "externalSize", "sharedContainerSize", "sharedDataSize", "dataPurgeableSize",
                                           "assetPurgeableSize", "externalPurgeableSize", "sharedPurgeableSize", "coreMLDataSize", "sizeOfMLData", NULL }, (IMP)pa_zero);
    SIOverAll(c, base, (const char *const[]){ "isDeletable", "isDemotable", "isDemoted", "isDeleted", "isAppClip", "isUserApp", "isApple", "isSystemApp",
                                           "isDocumentApp", "isUsageApp", "forceHidden", NULL }, (IMP)pa_no);
    SIOverAll(c, base, (const char *const[]){ "isPseudoApp", "isInstalled", "userVisible", "forceVisible", NULL }, (IMP)pa_yes);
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
    for (id a in apps) if (!SIIsPseudo(a)) [m addObject:a];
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
        id sv = nil, sysv = nil;
        if (rows) {   // (each part must fit in its figure: iPadOS's = its category (and its list row), System Data's = the page's own, MSBDSIFitsSplit)
            long long cats = 0; SEL ut = sel_registerName("userTotal");
            for (id k in d) { id v = d[k]; if ([v respondsToSelector:ut]) cats += ((long long (*)(id, SEL))objc_msgSend)(v, ut); }
            long long sys = SIS64(sysKey ? d[sysKey] : nil, "userTotal"), list = oSISysVol ? oSISysVol() : -1;
            if (osPart && gSIV1OSShown && list > 0 && sys == list - (long long)gSIV1OSShown) sys = list;   // (a category read through our hook already: Apple's own)
            uint64_t other = 0, osFig = 0;
            BOOL page = SIV1PageSystemData(cats, &other);
            if (osPart) osFig = sys > 0 && list > 0 ? (uint64_t)MIN(sys, list) : 0;   // (16: the bar's iPadOS and the list's iPadOS row both lose it)
            fits = page && MSBDSIFitsSplit(osFig, osPart, other, total - osPart);
            if (fits) { sv = SIVector(0, (long long)total); if (osPart) sysv = SIVector(0, sys - (long long)osPart); }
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
        n[kSICategory] = sv;
        if (sysv) n[sysKey] = sysv;
        return n;
    } @catch (NSException *e) { return d; }
}
%end
%end

%group SIV1Cells
// The icon of a row of ours: every image the page gives the cell (its own lookup finds no app for our ids: a blank) becomes the row's.
static UIImage *SICellIcon(id cell, UIImage *icon) {
    if (!gSIOn) return icon;
    @try {
        id spec = [cell respondsToSelector:@selector(specifier)] ? [cell specifier] : nil;
        id app = [spec respondsToSelector:@selector(propertyForKey:)] ? [spec propertyForKey:@"stStorageApp"] : nil;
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
- (void)setIcon:(UIImage *)icon {
    UIImage *i = SICellIcon(self, icon);
    %orig(i);
}
%end
%end

static NSString *(*oSIName)(NSString *);
static NSString *h_SIName(NSString *k) {
    if (gSIOn && [k isKindOfClass:NSString.class] && [k isEqualToString:kSICategory]) return @"Jailbreak";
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
// adjustment: a new result, or the switch turned off, starts again from Apple's own).
static void SIV2Adjust(id r) {
    SEL getAD = sel_registerName("appData");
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
        uint64_t osPart = rows ? SIOSPart(rows) : 0, sdPart = total - osPart;   // (17-18: the rows on the Preboot volume out of iPadOS's entry)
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
        if (!rows || !sdv || !SAS || ![SAS respondsToSelector:mk] || ![sdv respondsToSelector:setData] || !sysOK || !MSBDSIFitsSplit(sysData, osPart, sdData, sdPart)) {
            if (rows && sdv) SISLog(@"rows %.2f GB (%.2f GB on Preboot) do not fit in iPadOS %.2f GB / System Data %.2f GB: stock page", total / 1e9, osPart / 1e9, sysData / 1e9, sdData / 1e9);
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
        SISLog(@"rows %.2f GB: %.2f GB out of iPadOS (%.2f GB), %.2f GB out of System Data (%.2f GB)", total / 1e9, osPart / 1e9, sysData / 1e9, sdPart / 1e9, sdData / 1e9);
        SEL vn = sel_registerName("setVendorName:"), appSet = sel_registerName("setAppSet:vendorName:");
        for (NSDictionary *row in rows) {
            id v = ((id (*)(id, SEL, unsigned long long, unsigned long long))objc_msgSend)(SAS, mk, 0, [row[@"bytes"] unsignedLongLongValue]);
            if (!v) continue;
            if ([v respondsToSelector:vn]) ((void (*)(id, SEL, id))objc_msgSend)(v, vn, row[@"info"]);
            nad[[NSSet setWithObject:row[@"id"]]] = v;
        }
        [r setValue:nad forKey:@"appData"];
        if ([r respondsToSelector:appSet])   // (18: the detail page's line under the name)
            for (NSDictionary *row in rows) ((void (*)(id, SEL, id, id))objc_msgSend)(r, appSet, [NSSet setWithObject:row[@"id"]], row[@"info"]);
    }
}
static id SIWrap(id sizer, id handler) {
    if (!handler) return handler;
    BOOL (^orig)(id, id) = [handler copy];
    __weak id weakSizer = sizer;   // (the sizer keeps this handler: a strong sizer here would keep both for ever)
    return [^BOOL(id results, id err) {
        @try {
            if (results && gSIOn) {
                SITouch();
                SIV2Adjust(results);
                @synchronized (gSILock) { gSIV2Handler = orig; gSIV2Results = results; }
                gSIV2Sizer = weakSizer;
            }
        } @catch (NSException *e) { SISLog(@"adjust: %@", e.reason); }
        return orig(results, err);
    } copy];
}
// The row names: LSApplicationRecord for our ids (the page looks each id up) -- a stand-in: the owning app's record, else Settings' own, as a
// subclass that answers with the row's name and id. Every other id goes to Apple's code unchanged.
static const char kSIRecRowKey = 0;
static id rec_name(id self, SEL _cmd) { NSDictionary *r = objc_getAssociatedObject(self, &kSIRecRowKey); return r[@"name"] ?: @""; }
static id rec_id(id self, SEL _cmd) { NSDictionary *r = objc_getAssociatedObject(self, &kSIRecRowKey); return r[@"id"] ?: @MSBD_SI_ID_PREFIX "row"; }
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

// ---- installing: when the page's code is loaded and the switch is on (with it off nothing of this file is hooked) ---------------------------------
static BOOL gSIV1Done, gSIV2Done;
static void SITryInstall(void) {
    if (!gSIOn) return;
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
            if (class_getInstanceMethod(objc_getClass("STStorageTableCell"), @selector(setIcon:)) && class_getInstanceMethod(objc_getClass("STStorageAppHeaderCell"), @selector(setIcon:))) %init(SIV1Cells);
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
    if (!gSIOn || (gSIV1Done && gSIV2Done)) return;
    static BOOL queued;
    if (queued || !(objc_getClass("STStorageAppsMonitor") || objc_getClass("SAAppSizer"))) return;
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
