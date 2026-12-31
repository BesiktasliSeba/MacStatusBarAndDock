// StorageDrives.m -- Connected external drives in Settings > General > iPad Storage (1.9.1, brief 350).
// While an external drive is mounted under LiveFiles, adds a second capacity-bar row under the iPad row showing the drive's volume
// name (MSBDDriveName), instant used / free bytes from statfs, and its own 6-kind colour bar (Videos, Photos, Music, Documents,
// Archives, Other). Scanning runs in the background in sshtoggled only when the Storage page is opened ("Calculating..." while in
// progress), cached per volume UUID and cancelled on unplug. Tapping the drive row opens its detail page with the 6-kind breakdown,
// a largest-first By Top Folder list (names and byte sizes only, never contents, non-drillable), and an Eject button on iPadOS 16+
// where StorageKit is available (omitted on iPadOS 15). Internal iPad Storage figures remain untouched.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dispatch/dispatch.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <notify.h>
#if __has_include(<substrate.h>)
#import <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#import <fcntl.h>
#import <sys/event.h>
#import <sys/mount.h>
#import <sys/stat.h>
#import <unistd.h>
#import "../common/DriveStorage.h"
#import "../common/DriveStorageState.h"
#import "../common/DriveEject.h"
#import "../common/HookTypes.h"
#import "../statusbar/macstatusbarprefs/MSBSettingsStack.h"   // (the drive page's entry in Settings' stack: itself on 15-17, its hosting controller on 18)

#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)

@interface PSSpecifier : NSObject
+ (instancetype)preferenceSpecifierNamed:(NSString *)name target:(id)target set:(SEL)set get:(SEL)get detail:(Class)detail cell:(long long)cell edit:(Class)edit;
+ (instancetype)groupSpecifierWithName:(NSString *)name;
- (id)propertyForKey:(NSString *)key;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (void)setIdentifier:(NSString *)identifier;
- (NSString *)identifier;
- (void)setButtonAction:(SEL)action;
@end

@interface PSListController : UIViewController {
@public
    NSMutableArray *_specifiers;
}
- (NSMutableArray *)specifiers;
- (void)reloadSpecifiers;
- (PSSpecifier *)specifier;
- (void)setSpecifier:(PSSpecifier *)specifier;
- (void)setParentController:(id)parent;
- (id)parentController;
- (void)setRootController:(id)root;
- (id)rootController;
- (void)showController:(UIViewController *)controller animate:(BOOL)animate;
- (PSSpecifier *)specifierAtIndexPath:(NSIndexPath *)indexPath;
- (UITableView *)table;
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath;
@end

@interface PSTableCell : UITableViewCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier;
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier;
- (PSSpecifier *)specifier;
@end

enum {
    kSDCellGroup = 0,
    kSDCellLink = 1,
    kSDCellTitleValue = 4,
    kSDCellButton = 13,
    kSDCellStatic = 15,
};

static NSString *const kSDDriveSpecMarkKey = @"msbdDriveRow";
static NSString *const kSDDriveInfoKey     = @"msbdDriveInfo";
static NSString *const kSDDetailRowValKey  = @"msbdRowVal";
static NSString *const kSDDetailIsEjectKey = @"msbdIsEject";
static NSString *const kSDDetailIsBarKey   = @"msbdIsBar";

static void SDLog(NSString *line) {   // (debug builds only, with /tmp/macsettings-debug, as BatteryHealthLink.x; never a drive's name or path)
#if DEBUG
    if (access("/tmp/macsettings-debug", F_OK) != 0) return;
    FILE *f = fopen("/tmp/macsettings.log", "a");
    if (!f) return;
    fprintf(f, "storagedrives: %s\n", line.UTF8String);
    fclose(f);
#else
    (void)line;
#endif
}

static BOOL SDEnabled(void) {
#if !MSBD_SI_DRIVES
    return NO;
#else
#if DEBUG
    struct stat st;
    if (lstat(MSBD_SI_STATEDIR "/drive-hold-off", &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == 0 && !(st.st_mode & (S_IWGRP | S_IWOTH))) return NO;
#endif
    return YES;
#endif
}

static BOOL SDCanEjectNow(void) {
    static int cached = -1;
    if (cached < 0) {
        int major = (int)NSProcessInfo.processInfo.operatingSystemVersion.majorVersion;
        int hasSK = (_dyld_shared_cache_contains_path("/System/Library/PrivateFrameworks/StorageKit.framework/StorageKit")
                     || access("/System/Library/PrivateFrameworks/StorageKit.framework/StorageKit", F_OK) == 0) ? 1 : 0;
        cached = MSBDDSCanEjectForMajor(major, hasSK);
    }
    return cached != 0;
}

static NSString *SDFormatBytes(uint64_t bytes) {
    if (bytes == 0) return TX(@"0 KB");
    NSString *s = [NSByteCountFormatter stringFromByteCount:(long long)(bytes > (uint64_t)LLONG_MAX ? (uint64_t)LLONG_MAX : bytes)
                                                 countStyle:NSByteCountFormatterCountStyleFile];
    if ([s isEqualToString:@"Zero KB"]) return TX(@"0 KB");
    return s ?: TX(@"0 KB");
}

static UIColor *SDColorForKind(int kind) {
    switch (kind) {
        case kMSBDDSKindVideos:    return UIColor.systemRedColor;
        case kMSBDDSKindPhotos:    return UIColor.systemOrangeColor;
        case kMSBDDSKindMusic:     return UIColor.systemPurpleColor;
        case kMSBDDSKindDocuments: return UIColor.systemBlueColor;
        case kMSBDDSKindArchives:  return UIColor.systemGreenColor;
        default:                   return UIColor.systemGrayColor;
    }
}

static NSString *SDSymbolForKind(int kind) {
    switch (kind) {
        case kMSBDDSKindVideos:    return @"film";
        case kMSBDDSKindPhotos:    return @"photo";
        case kMSBDDSKindMusic:     return @"music.note";
        case kMSBDDSKindDocuments: return @"doc.text.fill";
        case kMSBDDSKindArchives:  return @"archivebox.fill";
        default:                   return @"square.grid.2x2.fill";
    }
}

static UIImage *SDDotImage(UIColor *color, UITraitCollection *traits) {
    const CGFloat d = 8.0;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(d, d) format:fmt];
    UIColor *resolved = traits ? [color resolvedColorWithTraitCollection:traits] : color;
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        (void)ctx;
        [resolved setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, d, d)] fill];
    }];
}

static UIImage *SDTileIcon(NSString *symbol, UIColor *bgColor) {
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    NSString *key = [NSString stringWithFormat:@"%@|%@", symbol ?: @"?", bgColor.description ?: @"?"];
    @synchronized ([NSValue class]) {
        if (!cache) cache = [NSMutableDictionary dictionary];
        if (cache[key]) return cache[key];
    }
    const CGFloat side = 29.0;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:fmt];
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14.5 weight:UIImageSymbolWeightSemibold];
    UIImage *glyph = [[UIImage systemImageNamed:symbol withConfiguration:cfg] imageWithTintColor:UIColor.whiteColor
                                                                                   renderingMode:UIImageRenderingModeAlwaysOriginal];
    UIColor *fill = [bgColor resolvedColorWithTraitCollection:[UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleLight]];
    UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        (void)ctx;
        [fill setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:6.5] fill];
        if (glyph) {
            CGSize gs = glyph.size;
            [glyph drawInRect:CGRectMake((side - gs.width) * 0.5, (side - gs.height) * 0.5, gs.width, gs.height)];
        }
    }];
    if (img) @synchronized ([NSValue class]) { cache[key] = img; }
    return img;
}

// ---- live mount table + validated helper state ----------------------------------------------------------------------------------
static NSObject *gSDStateLock;
static NSDictionary *gSDParsedState;
static ino_t gSDStateIno;
static struct timespec gSDStateMtime;
static NSMutableDictionary<NSString *, NSString *> *gSDLabelCache;
static dispatch_queue_t gSDLabelQueue;

static void SDRefreshAllPages(void);

static void SDInvalidateStateCache(void) {
    @synchronized (gSDStateLock) {
        gSDStateMtime.tv_sec = 0;
        gSDStateIno = 0;
    }
}

static NSDictionary *SDValidatedStateNow(void) {
    @synchronized (gSDStateLock) {
        struct stat st;
        if (lstat(MSBD_SI_DRIVE_STATE, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 || st.st_size > 512 * 1024) {
            gSDParsedState = nil;
            gSDStateMtime.tv_sec = 0;
            gSDStateIno = 0;
            return nil;
        }
        if (st.st_ino != gSDStateIno || st.st_mtimespec.tv_sec != gSDStateMtime.tv_sec || st.st_mtimespec.tv_nsec != gSDStateMtime.tv_nsec) {
            gSDStateIno = st.st_ino;
            gSDStateMtime = st.st_mtimespec;
            NSDictionary *raw = [NSDictionary dictionaryWithContentsOfFile:@MSBD_SI_DRIVE_STATE];
            gSDParsedState = MSBDDSStateFrom(raw);
        }
        return gSDParsedState;
    }
}

static void SDResolveVolumeLabelAsync(NSString *mountPath) {
    if (!mountPath.length) return;
    @synchronized (gSDStateLock) {
        if (!gSDLabelCache) gSDLabelCache = [NSMutableDictionary dictionary];
        if (gSDLabelCache[mountPath]) return;
        gSDLabelCache[mountPath] = @"";   // (in-flight sentinel)
    }
    if (!gSDLabelQueue) {
        gSDLabelQueue = dispatch_queue_create("msbd.storagedrives.label", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    }
    NSString *mp = [mountPath copy];
    dispatch_async(gSDLabelQueue, ^{
        NSString *lbl = MSBDDriveVolumeLabel(mp.UTF8String);
        if (!lbl.length) return;
        BOOL changed = NO;
        @synchronized (gSDStateLock) {
            if (![gSDLabelCache[mp] isEqualToString:lbl]) {
                gSDLabelCache[mp] = lbl;
                changed = YES;
            }
        }
        if (changed) dispatch_async(dispatch_get_main_queue(), ^{ SDRefreshAllPages(); });
    });
}

// Returns array of drive model dicts currently connected; sets *needsScanOut = YES when at least one drive lacks a fresh breakdown.
static NSArray<NSDictionary *> *SDCurrentDrives(BOOL *needsScanOut) {
    if (needsScanOut) *needsScanOut = NO;
    if (!SDEnabled()) return @[];

    MSBDDSDrive raw[MSBD_DS_MAX_DRIVES];
    int nd = 0;
    int n = getfsstat(NULL, 0, MNT_NOWAIT);
    if (n > 0) {
        int cap = n + 8;
        if (cap > 512) cap = 512;
        struct statfs *list = (struct statfs *)calloc((size_t)cap, sizeof *list);
        if (list) {
            int got = getfsstat(list, (int)((size_t)cap * sizeof *list), MNT_NOWAIT);
            if (got > 0) nd = MSBDDSDrivesFromMounts(list, got, raw, MSBD_DS_MAX_DRIVES);
            free(list);
        }
    }
#if DEBUG
    BOOL usingDebugFixture = NO;
    MSBDDSDebugFixture fx;
    if (nd == 0 && MSBDDSDebugFixtureRead(&fx)) {
        raw[0] = fx.drive;
        nd = 1;
        usingDebugFixture = YES;
    }
#endif
    if (nd <= 0) {
        @synchronized (gSDStateLock) { [gSDLabelCache removeAllObjects]; }
        return @[];
    }

    NSDictionary *state = SDValidatedStateNow();
    NSArray<NSDictionary *> *results = [state[@"results"] isKindOfClass:NSArray.class] ? state[@"results"] : @[];
    NSMutableSet<NSString *> *liveMounts = [NSMutableSet setWithCapacity:(NSUInteger)nd];
    NSMutableArray<NSDictionary *> *models = [NSMutableArray arrayWithCapacity:(NSUInteger)nd];
    BOOL anyUnscanned = NO;

    for (int i = 0; i < nd; i++) {
        NSString *mount = [NSString stringWithUTF8String:raw[i].mount] ?: @"";
        NSString *source = [NSString stringWithUTF8String:raw[i].source] ?: @"";
        if (!mount.length || !source.length) continue;
        [liveMounts addObject:mount];

        NSDictionary *matched = nil;
        for (NSDictionary *e in results) {
            if (![e[@"mount"] isEqualToString:mount] || ![e[@"source"] isEqualToString:source]) continue;
            uint64_t et = [e[@"total"] unsignedLongLongValue], eu = [e[@"used"] unsignedLongLongValue];
            if (et == raw[i].totalBytes && eu == raw[i].usedBytes) { matched = e; break; }
        }

        NSString *cachedLbl = nil;
        @synchronized (gSDStateLock) { cachedLbl = gSDLabelCache[mount]; }
        if ([matched[@"name"] isKindOfClass:NSString.class] && [matched[@"name"] length]) {
            cachedLbl = matched[@"name"];
            @synchronized (gSDStateLock) {
                if (!gSDLabelCache) gSDLabelCache = [NSMutableDictionary dictionary];
                gSDLabelCache[mount] = cachedLbl;
            }
        } else {
#if DEBUG
            if (usingDebugFixture) cachedLbl = [NSString stringWithUTF8String:fx.label];
            else
#endif
            if (!cachedLbl) SDResolveVolumeLabelAsync(mount);
        }
        NSString *volLbl = cachedLbl.length ? cachedLbl : nil;
        NSString *name = MSBDDriveName(mount, source, volLbl);
        if (!name.length) name = mount.lastPathComponent ?: TX(@"Drive");

        if (!matched) anyUnscanned = YES;
        [models addObject:@{
            @"mount": mount,
            @"source": source,
            @"name": name,
            @"total": @(raw[i].totalBytes),
            @"free": @(raw[i].freeBytes),
            @"used": @(raw[i].usedBytes),
            @"ready": @(matched != nil),
            @"key": matched[@"key"] ?: @"",
            @"bytes": matched[@"bytes"] ?: @0,
            @"unreadable": matched[@"unreadable"] ?: @0,
            @"kinds": matched[@"kinds"] ?: @[],
            @"top": matched[@"top"] ?: @[],
        }];
    }

    @synchronized (gSDStateLock) {
        for (NSString *k in [gSDLabelCache.allKeys copy]) {
            if (![liveMounts containsObject:k]) [gSDLabelCache removeObjectForKey:k];
        }
    }
    if (needsScanOut) *needsScanOut = anyUnscanned;
    return models;
}

static void SDRequestScanNow(void) {
    if (!SDEnabled()) return;
    notify_post(MSBD_SI_DRIVE_SCAN);
}

// ---- segmented colour bar & bar card view ---------------------------------------------------------------------------------------
@interface MSBDStorageDriveSegmentsView : UIView
- (void)configureWithTotal:(uint64_t)total used:(uint64_t)used kinds:(NSArray<NSNumber *> *)kinds ready:(BOOL)ready;
@end

@implementation MSBDStorageDriveSegmentsView {
    uint64_t _total, _used;
    uint64_t _kinds[kMSBDDSKindCount];
    BOOL _ready;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.opaque = NO;
        self.clipsToBounds = YES;
        self.layer.cornerRadius = 4.5;
        if (@available(iOS 13.0, *)) self.layer.cornerCurve = kCACornerCurveContinuous;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}
- (void)configureWithTotal:(uint64_t)total used:(uint64_t)used kinds:(NSArray<NSNumber *> *)kinds ready:(BOOL)ready {
    _total = total;
    _used = used;
    _ready = ready && kinds.count == kMSBDDSKindCount;
    memset(_kinds, 0, sizeof _kinds);
    if (_ready) {
        for (int i = 0; i < kMSBDDSKindCount; i++) _kinds[i] = [kinds[(NSUInteger)i] unsignedLongLongValue];
    }
    [self setNeedsDisplay];
}
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    if (rect.size.width <= 1.0 || rect.size.height <= 1.0) return;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    [UIColor.tertiarySystemFillColor setFill];
    CGContextFillRect(ctx, rect);

    const double barW = (double)rect.size.width;
    if (!_ready) {
        if (_used > 0 && _total > 0) {
            double ratio = (double)_used / (double)_total;
            if (ratio > 1.0) ratio = 1.0;
            double w = barW * ratio;
            if (w < 6.0) w = MIN(6.0, barW);
            [[UIColor.systemGray3Color colorWithAlphaComponent:0.65] setFill];
            CGContextFillRect(ctx, CGRectMake(0, 0, (CGFloat)w, rect.size.height));
        }
        return;
    }

    double widths[kMSBDDSKindCount];
    double filled = MSBDDSBarSegments(_total, _used, _kinds, barW, 5.5, widths);
    if (!(filled > 0.0)) return;

    CGFloat x = 0.0;
    int drawn = 0;
    for (int i = 0; i < kMSBDDSKindCount; i++) {
        if (!(widths[i] > 0.0)) continue;
        if (drawn > 0 && x + 1.0 < rect.size.width) {
            [UIColor.secondarySystemGroupedBackgroundColor setFill];
            CGContextFillRect(ctx, CGRectMake(x, 0, 1.0, rect.size.height));
            x += 1.0;
        }
        CGFloat segW = (CGFloat)widths[i] - (drawn > 0 ? 1.0f : 0.0f);
        if (segW < 2.0f) segW = 2.0f;
        if (x + segW > rect.size.width) segW = MAX(0.0f, rect.size.width - x);
        if (segW <= 0.0f) break;
        [SDColorForKind(i) setFill];
        CGContextFillRect(ctx, CGRectMake(x, 0, segW, rect.size.height));
        x += segW;
        drawn++;
    }
}
@end

@interface MSBDStorageDriveBarView : UIView
- (void)applyDriveModel:(NSDictionary *)info showChevron:(BOOL)showChevron;
@end

@implementation MSBDStorageDriveBarView {
    UIImageView *_iconView;
    UILabel *_nameLabel;
    UILabel *_sizeLabel;
    UIImageView *_chevronView;
    MSBDStorageDriveSegmentsView *_barView;
    UIActivityIndicatorView *_spinner;
    UILabel *_legendLabel;
    NSDictionary *_lastModel;
    NSLayoutConstraint *_legendLeadToSpinner;
    NSLayoutConstraint *_legendLeadToEdge;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        UIImageSymbolConfiguration *icfg = [UIImageSymbolConfiguration configurationWithPointSize:15.0 weight:UIImageSymbolWeightSemibold];
        _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"externaldrive.fill" withConfiguration:icfg]];
        _iconView.tintColor = UIColor.systemBlueColor;
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconView setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_iconView setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        _nameLabel = [[UILabel alloc] init];
        _nameLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
        _nameLabel.textColor = UIColor.labelColor;
        _nameLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
        _nameLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [_nameLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        _sizeLabel = [[UILabel alloc] init];
        _sizeLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
        _sizeLabel.textColor = UIColor.secondaryLabelColor;
        _sizeLabel.textAlignment = NSTextAlignmentRight;
        _sizeLabel.adjustsFontSizeToFitWidth = YES;
        _sizeLabel.minimumScaleFactor = 0.80;
        _sizeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [_sizeLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_sizeLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        UIImageSymbolConfiguration *ccfg = [UIImageSymbolConfiguration configurationWithPointSize:13.0 weight:UIImageSymbolWeightSemibold];
        _chevronView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.forward" withConfiguration:ccfg]];
        _chevronView.tintColor = UIColor.tertiaryLabelColor;
        _chevronView.translatesAutoresizingMaskIntoConstraints = NO;
        [_chevronView setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_chevronView setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        _barView = [[MSBDStorageDriveSegmentsView alloc] initWithFrame:CGRectZero];
        _barView.translatesAutoresizingMaskIntoConstraints = NO;

        _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        _spinner.transform = CGAffineTransformMakeScale(0.76, 0.76);
        _spinner.hidesWhenStopped = YES;
        _spinner.translatesAutoresizingMaskIntoConstraints = NO;

        _legendLabel = [[UILabel alloc] init];
        _legendLabel.numberOfLines = 0;
        _legendLabel.lineBreakMode = NSLineBreakByWordWrapping;
        _legendLabel.translatesAutoresizingMaskIntoConstraints = NO;

        UIStackView *topRow = [[UIStackView alloc] initWithArrangedSubviews:@[ _iconView, _nameLabel, _sizeLabel, _chevronView ]];
        topRow.axis = UILayoutConstraintAxisHorizontal;
        topRow.alignment = UIStackViewAlignmentCenter;
        topRow.spacing = 7.0;
        topRow.translatesAutoresizingMaskIntoConstraints = NO;

        [self addSubview:topRow];
        [self addSubview:_barView];
        [self addSubview:_spinner];
        [self addSubview:_legendLabel];

        _legendLeadToSpinner = [_legendLabel.leadingAnchor constraintEqualToAnchor:_spinner.trailingAnchor constant:4.0];
        _legendLeadToEdge = [_legendLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16.0];
        NSLayoutConstraint *bot = [_legendLabel.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-12.0];
        bot.priority = 999.0f;

        [NSLayoutConstraint activateConstraints:@[
            [topRow.topAnchor constraintEqualToAnchor:self.topAnchor constant:12.0],
            [topRow.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16.0],
            [topRow.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16.0],

            [_barView.topAnchor constraintEqualToAnchor:topRow.bottomAnchor constant:10.0],
            [_barView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16.0],
            [_barView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16.0],
            [_barView.heightAnchor constraintEqualToConstant:16.0],

            [_spinner.centerYAnchor constraintEqualToAnchor:_legendLabel.firstBaselineAnchor constant:-3.0],
            [_spinner.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14.0],

            [_legendLabel.topAnchor constraintEqualToAnchor:_barView.bottomAnchor constant:9.0],
            _legendLeadToEdge,
            [_legendLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16.0],
            bot,
        ]];
    }
    return self;
}

- (NSAttributedString *)sdLegendAttributedForModel:(NSDictionary *)info {
    UIFont *font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    UIColor *fg = UIColor.secondaryLabelColor;
    NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
    ps.lineSpacing = 4.0;
    NSDictionary *attrs = @{ NSFontAttributeName: font, NSForegroundColorAttributeName: fg, NSParagraphStyleAttributeName: ps };

    BOOL ready = [info[@"ready"] boolValue];
    if (!ready) {
        return [[NSAttributedString alloc] initWithString:TX(@"Calculating…") attributes:attrs];
    }

    NSArray<NSNumber *> *kinds = [info[@"kinds"] isKindOfClass:NSArray.class] ? info[@"kinds"] : @[];
    uint64_t scanned = [info[@"bytes"] unsignedLongLongValue];
    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];
    int shown = 0;

    if (kinds.count == kMSBDDSKindCount && scanned > 0) {
        for (int i = 0; i < kMSBDDSKindCount; i++) {
            uint64_t b = [kinds[(NSUInteger)i] unsignedLongLongValue];
            if (b == 0) continue;
            if (shown > 0) [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"   " attributes:attrs]];
            NSTextAttachment *att = [[NSTextAttachment alloc] init];
            att.image = SDDotImage(SDColorForKind(i), self.traitCollection);
            att.bounds = CGRectMake(0, -0.5, 8.0, 8.0);
            [out appendAttributedString:[NSAttributedString attributedStringWithAttachment:att]];
            NSString *label = [NSString stringWithFormat:@"\u00A0%@", TX(@(MSBDDSKindName(i)))];
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:label attributes:attrs]];
            shown++;
        }
    }
    if (shown == 0) {
        uint64_t total = [info[@"total"] unsignedLongLongValue];
        NSString *emptyStr = total > 0 ? [NSString stringWithFormat:TX(@"Empty · %@ Capacity"), SDFormatBytes(total)] : TXC(@"Empty", @"nothing");
        return [[NSAttributedString alloc] initWithString:emptyStr attributes:attrs];
    }
    return out;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (_lastModel) _legendLabel.attributedText = [self sdLegendAttributedForModel:_lastModel];
}

- (void)applyDriveModel:(NSDictionary *)info showChevron:(BOOL)showChevron {
    if (![info isKindOfClass:NSDictionary.class]) return;
    _lastModel = info;
    _chevronView.hidden = !showChevron;
    _nameLabel.text = [info[@"name"] isKindOfClass:NSString.class] ? info[@"name"] : TX(@"Drive");

    uint64_t used = [info[@"used"] unsignedLongLongValue];
    uint64_t freeB = [info[@"free"] unsignedLongLongValue];
    _sizeLabel.text = [NSString stringWithFormat:TX(@"%@ Used · %@ Free"), SDFormatBytes(used), SDFormatBytes(freeB)];

    BOOL ready = [info[@"ready"] boolValue];
    NSArray<NSNumber *> *kinds = [info[@"kinds"] isKindOfClass:NSArray.class] ? info[@"kinds"] : @[];
    [_barView configureWithTotal:[info[@"total"] unsignedLongLongValue] used:used kinds:kinds ready:ready];

    if (!ready) {
        _legendLeadToEdge.active = NO;
        _legendLeadToSpinner.active = YES;
        [_spinner startAnimating];
    } else {
        [_spinner stopAnimating];
        _legendLeadToSpinner.active = NO;
        _legendLeadToEdge.active = YES;
    }
    _legendLabel.attributedText = [self sdLegendAttributedForModel:info];
}
@end

// ---- PSTableCell wrapper used on iPad Storage (15-16) and on the Drive Detail page (15-18) --------------------------------------
@interface MSBDStorageDriveBarCell : PSTableCell
@end

@implementation MSBDStorageDriveBarCell {
    MSBDStorageDriveBarView *_driveBar;
}
- (void)sdEnsureBarView {
    if (_driveBar) return;
    _driveBar = [[MSBDStorageDriveBarView alloc] initWithFrame:CGRectZero];
    _driveBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentView addSubview:_driveBar];
    [NSLayoutConstraint activateConstraints:@[
        [_driveBar.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
        [_driveBar.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
        [_driveBar.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],
        [_driveBar.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor],
    ]];
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier {
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier])) {
        [self sdEnsureBarView];
        [self refreshCellContentsWithSpecifier:specifier];
    }
    return self;
}
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    [super refreshCellContentsWithSpecifier:specifier];
    [self sdEnsureBarView];
    NSDictionary *info = [specifier propertyForKey:kSDDriveInfoKey];
    BOOL isDetailHeader = [[specifier propertyForKey:kSDDetailIsBarKey] boolValue];
    self.accessoryType = UITableViewCellAccessoryNone;
    self.selectionStyle = isDetailHeader ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
    self.textLabel.text = nil;
    self.detailTextLabel.text = nil;
    [_driveBar applyDriveModel:info showChevron:!isDetailHeader];
}
@end

// ---- live mount/unmount watcher (active ONLY while Storage or Drive Detail is on screen; 0 watchers/fds at rest) ----------------
static int gSDVisiblePages;
static dispatch_source_t gSDMountSource;
#if DEBUG
static dispatch_source_t gSDDebugDirSource;
static int gSDDebugDirFd = -1;
#endif
static NSHashTable<UIViewController *> *gSDActiveControllers;

static void SDNotePageAppeared(UIViewController *vc, BOOL requestScan) {
    if (!vc || !SDEnabled()) return;
    if (!gSDActiveControllers) gSDActiveControllers = [NSHashTable weakObjectsHashTable];
    BOOL wasTracked = [gSDActiveControllers containsObject:vc];
    if (!wasTracked) {
        [gSDActiveControllers addObject:vc];
        gSDVisiblePages++;
    }
    if (gSDVisiblePages == 1 && !gSDMountSource) {
        int kq = kqueue();
        if (kq >= 0) {
            fcntl(kq, F_SETFD, FD_CLOEXEC);
            struct kevent kev;
            EV_SET(&kev, 0, EVFILT_FS, EV_ADD | EV_CLEAR, VQ_MOUNT | VQ_UNMOUNT, 0, NULL);
            if (kevent(kq, &kev, 1, NULL, 0, NULL) == 0) {
                gSDMountSource = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)kq, 0, dispatch_get_main_queue());
                if (gSDMountSource) {
                    dispatch_source_set_event_handler(gSDMountSource, ^{
                        struct kevent evs[8];
                        struct timespec ts = { 0, 0 };
                        while (kevent(kq, NULL, 0, evs, 8, &ts) > 0) {}
                        SDRequestScanNow();
                        SDRefreshAllPages();
                    });
                    dispatch_source_set_cancel_handler(gSDMountSource, ^{ close(kq); });
                    dispatch_resume(gSDMountSource);
                } else {
                    close(kq);
                }
            } else {
                close(kq);
            }
        }
#if DEBUG
        if (!gSDDebugDirSource) {
            gSDDebugDirFd = open(MSBD_SI_STATEDIR, O_EVTONLY | O_CLOEXEC);
            if (gSDDebugDirFd >= 0) {
                gSDDebugDirSource = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)gSDDebugDirFd,
                                                           DISPATCH_VNODE_WRITE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_DELETE,
                                                           dispatch_get_main_queue());
                if (gSDDebugDirSource) {
                    int fdToClose = gSDDebugDirFd;
                    dispatch_source_set_event_handler(gSDDebugDirSource, ^{ SDRefreshAllPages(); });
                    dispatch_source_set_cancel_handler(gSDDebugDirSource, ^{ close(fdToClose); });
                    dispatch_resume(gSDDebugDirSource);
                } else {
                    close(gSDDebugDirFd);
                    gSDDebugDirFd = -1;
                }
            }
        }
#endif
    }
    if (requestScan) {
        BOOL needsScan = NO;
        NSArray *drives = SDCurrentDrives(&needsScan);
        if (drives.count > 0) SDRequestScanNow();
    }
}

static void SDNotePageDisappeared(UIViewController *vc) {
    if (!vc || !gSDActiveControllers) return;
    if ([gSDActiveControllers containsObject:vc]) {
        [gSDActiveControllers removeObject:vc];
        if (gSDVisiblePages > 0) gSDVisiblePages--;
    }
    if (gSDVisiblePages <= 0) {
        gSDVisiblePages = 0;
        if (gSDMountSource) {
            dispatch_source_cancel(gSDMountSource);
            gSDMountSource = nil;
        }
#if DEBUG
        if (gSDDebugDirSource) {
            dispatch_source_cancel(gSDDebugDirSource);
            gSDDebugDirSource = nil;
            gSDDebugDirFd = -1;
        }
#endif
    }
}

// ---- Drive Detail Page (MSBDStorageDriveDetailController : PSListController) ----------------------------------------------------
@interface MSBDStorageDriveDetailController : PSListController
- (void)sdRefreshFromState;
@end

static dispatch_queue_t gSDEjectQueue;

@implementation MSBDStorageDriveDetailController {
    NSString *_mountPath;
    NSString *_source;
    NSDictionary *_lastShownModel;
    BOOL _ejecting;
    BOOL _ejected;   // (the helper ejected this page's drive: the page closes, whatever the mount table still lists)
}

- (NSDictionary *)sdCurrentModel {
    NSDictionary *initial = [[self specifier] propertyForKey:kSDDriveInfoKey];
    if (!_mountPath.length && [initial[@"mount"] isKindOfClass:NSString.class]) _mountPath = initial[@"mount"];
    if (!_source.length && [initial[@"source"] isKindOfClass:NSString.class]) _source = initial[@"source"];
    if (!_mountPath.length) return nil;
    BOOL needsScan = NO;
    NSArray<NSDictionary *> *drives = SDCurrentDrives(&needsScan);
    for (NSDictionary *d in drives) {
        if ([d[@"mount"] isEqualToString:_mountPath] && (!_source.length || [d[@"source"] isEqualToString:_source])) {
            if (needsScan && ![d[@"ready"] boolValue]) SDRequestScanNow();
            return d;
        }
    }
    return nil;
}

- (id)sdRowValue:(PSSpecifier *)specifier {
    return [specifier propertyForKey:kSDDetailRowValKey] ?: @"";
}

- (void)sdEjectTapped:(PSSpecifier *)specifier {
    (void)specifier;
    if (_ejecting || !SDCanEjectNow()) return;
    NSDictionary *m = [self sdCurrentModel];
    NSString *mount = m[@"mount"] ?: _mountPath;
    NSString *driveName = m[@"name"] ?: self.title ?: TX(@"Drive");
    if (!mount.length) return;

    _ejecting = YES;
    [self reloadSpecifiers];

    if (!gSDEjectQueue) {
        gSDEjectQueue = dispatch_queue_create("msbd.storagedrives.eject", DISPATCH_QUEUE_SERIAL);
    }
    __weak MSBDStorageDriveDetailController *weakSelf = self;
    dispatch_async(gSDEjectQueue, ^{
        NSString *line = MSBDEjectAskHelper(mount);
        dispatch_async(dispatch_get_main_queue(), ^{
            MSBDStorageDriveDetailController *strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf->_ejecting = NO;
            if ([line hasPrefix:@"ok"]) {
                strongSelf->_ejected = YES;
                SDRefreshAllPages();
                [strongSelf sdRefreshFromState];   // (closes the page if the line above did not; a page already closing is left alone)
                return;
            }
            [strongSelf reloadSpecifiers];
            NSString *alertTitle = nil, *alertMsg = nil;
            // (DriveEject.h is Finder's and the helper's too, so its sentences come in English and are looked up here, with the drive's name in them)
            if (MSBDEjectMessage(line, driveName.length ? driveName : TX(@"Untitled"), &alertTitle, &alertMsg) && strongSelf.view.window) {
                alertTitle = TXFILLED(alertTitle); if (alertMsg) alertMsg = TXFILLED(alertMsg);
                UIAlertController *ac = [UIAlertController alertControllerWithTitle:alertTitle
                                                                            message:alertMsg
                                                                     preferredStyle:UIAlertControllerStyleAlert];
                [ac addAction:[UIAlertAction actionWithTitle:TX(@"OK") style:UIAlertActionStyleDefault handler:nil]];
                [strongSelf presentViewController:ac animated:YES completion:nil];
            }
        });
    });
}

- (NSMutableArray *)specifiers {
    if (_specifiers) return _specifiers;

    NSDictionary *m = [self sdCurrentModel];
    if (!m) {
        _specifiers = [NSMutableArray array];
        return _specifiers;
    }
    _lastShownModel = m;
    NSString *driveName = [m[@"name"] isKindOfClass:NSString.class] ? m[@"name"] : TX(@"Drive");
    self.title = driveName;

    NSMutableArray *s = [NSMutableArray array];

    // 1. Summary bar card
    PSSpecifier *topGroup = [PSSpecifier groupSpecifierWithName:nil];
    uint64_t totalB = [m[@"total"] unsignedLongLongValue];
    uint64_t usedB = [m[@"used"] unsignedLongLongValue];
    uint64_t freeB = [m[@"free"] unsignedLongLongValue];
    uint64_t unread = [m[@"unreadable"] unsignedLongLongValue];
    NSMutableString *topFooter = [NSMutableString stringWithFormat:TX(@"%@ Capacity · %@ Used · %@ Available"),
                                  SDFormatBytes(totalB), SDFormatBytes(usedB), SDFormatBytes(freeB)];
    if ([m[@"ready"] boolValue] && unread > 0) {
        [topFooter appendFormat:TX(@" (%llu unreadable %@ skipped)"), (unsigned long long)unread, unread == 1 ? TX(@"item") : TX(@"items")];
    }
    [topGroup setProperty:topFooter forKey:@"footerText"];
    [s addObject:topGroup];

    PSSpecifier *barRow = [PSSpecifier preferenceSpecifierNamed:driveName target:self set:NULL get:NULL detail:Nil cell:kSDCellStatic edit:Nil];
    [barRow setProperty:[MSBDStorageDriveBarCell class] forKey:@"cellClass"];
    [barRow setProperty:m forKey:kSDDriveInfoKey];
    [barRow setProperty:@YES forKey:kSDDetailIsBarKey];
    [s addObject:barRow];

    // 2. Safe Eject button (iPadOS 16+ where StorageKit exists; omitted cleanly on iPadOS 15)
    if (SDCanEjectNow()) {
        PSSpecifier *ejectGroup = [PSSpecifier groupSpecifierWithName:nil];
        [s addObject:ejectGroup];

        NSString *btnTitle = _ejecting ? TX(@"Ejecting…") : [NSString stringWithFormat:TX(@"Eject “%@”"), driveName];
        PSSpecifier *ejectBtn = [PSSpecifier preferenceSpecifierNamed:btnTitle target:self set:NULL get:NULL detail:Nil cell:kSDCellButton edit:Nil];
        [ejectBtn setButtonAction:@selector(sdEjectTapped:)];
        [ejectBtn setProperty:@(!_ejecting) forKey:@"enabled"];
        [ejectBtn setProperty:@YES forKey:kSDDetailIsEjectKey];
        [s addObject:ejectBtn];
    }

    BOOL ready = [m[@"ready"] boolValue];

    // 3. By Kind breakdown (6 kinds matching the segmented bar)
    PSSpecifier *kindGroup = [PSSpecifier groupSpecifierWithName:TX(@"By Kind")]; TXKEEPID(kindGroup, @"By Kind");
    [s addObject:kindGroup];
    if (!ready) {
        PSSpecifier *calc = [PSSpecifier preferenceSpecifierNamed:TX(@"Calculating…") target:self set:NULL get:@selector(sdRowValue:) detail:Nil cell:kSDCellTitleValue edit:Nil]; TXKEEPID(calc, @"Calculating…");
        [calc setProperty:@"" forKey:kSDDetailRowValKey];
        [s addObject:calc];
    } else {
        NSArray<NSNumber *> *kinds = [m[@"kinds"] isKindOfClass:NSArray.class] ? m[@"kinds"] : @[];
        for (int i = 0; i < kMSBDDSKindCount; i++) {
            uint64_t kb = i < (int)kinds.count ? [kinds[(NSUInteger)i] unsignedLongLongValue] : 0;
            NSString *kName = TX(@(MSBDDSKindName(i)));
            PSSpecifier *kr = [PSSpecifier preferenceSpecifierNamed:kName target:self set:NULL get:@selector(sdRowValue:) detail:Nil cell:kSDCellTitleValue edit:Nil];
            TXKEEPID(kr, @(MSBDDSKindName(i)));
            [kr setProperty:SDFormatBytes(kb) forKey:kSDDetailRowValKey];
            UIImage *tile = SDTileIcon(SDSymbolForKind(i), SDColorForKind(i));
            if (tile) [kr setProperty:tile forKey:@"iconImage"];
            [s addObject:kr];
        }
    }

    // 4. By Top Folder (largest first, names and byte totals only, never drillable, zero contents)
    PSSpecifier *topFolderGroup = [PSSpecifier groupSpecifierWithName:TX(@"By Top Folder")]; TXKEEPID(topFolderGroup, @"By Top Folder");
    if (ready) {
        NSArray<NSDictionary *> *tops = [m[@"top"] isKindOfClass:NSArray.class] ? m[@"top"] : @[];
        uint64_t topSum = 0;
        for (NSDictionary *t in tops) topSum += [t[@"bytes"] unsignedLongLongValue];
        uint64_t scanned = [m[@"bytes"] unsignedLongLongValue];
        NSString *folderFoot = TX(@"Top-level folders on this drive, sorted largest first.");
        if (scanned > topSum) {
            folderFoot = [NSString stringWithFormat:TX(@"Top-level folders on this drive, sorted largest first. Files at the drive's top level: %@."),
                          SDFormatBytes(scanned - topSum)];
        }
        [topFolderGroup setProperty:folderFoot forKey:@"footerText"];
        [s addObject:topFolderGroup];

        if (tops.count == 0) {
            PSSpecifier *none = [PSSpecifier preferenceSpecifierNamed:TX(@"No Folders") target:self set:NULL get:@selector(sdRowValue:) detail:Nil cell:kSDCellTitleValue edit:Nil]; TXKEEPID(none, @"No Folders");
            [none setProperty:@"" forKey:kSDDetailRowValKey];
            [s addObject:none];
        } else {
            UIImage *folderTile = SDTileIcon(@"folder.fill", UIColor.systemTealColor);
            for (NSDictionary *t in tops) {
                NSString *fn = [t[@"name"] isKindOfClass:NSString.class] ? t[@"name"] : @"?";
                uint64_t fb = [t[@"bytes"] unsignedLongLongValue];
                PSSpecifier *fr = [PSSpecifier preferenceSpecifierNamed:fn target:self set:NULL get:@selector(sdRowValue:) detail:Nil cell:kSDCellTitleValue edit:Nil];
                [fr setProperty:SDFormatBytes(fb) forKey:kSDDetailRowValKey];
                if (folderTile) [fr setProperty:folderTile forKey:@"iconImage"];
                [s addObject:fr];
            }
        }
    } else {
        [s addObject:topFolderGroup];
        PSSpecifier *calc2 = [PSSpecifier preferenceSpecifierNamed:TX(@"Calculating…") target:self set:NULL get:@selector(sdRowValue:) detail:Nil cell:kSDCellTitleValue edit:Nil]; TXKEEPID(calc2, @"Calculating…");
        [calc2 setProperty:@"" forKey:kSDDetailRowValKey];
        [s addObject:calc2];
    }

    _specifiers = s;
    return _specifiers;
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    PSSpecifier *sp = [self respondsToSelector:@selector(specifierAtIndexPath:)] ? [self specifierAtIndexPath:indexPath] : nil;
    if (sp && [[sp propertyForKey:kSDDetailIsEjectKey] boolValue] && !_ejecting) return indexPath;
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [super tableView:tableView cellForRowAtIndexPath:indexPath];
    PSSpecifier *sp = [self respondsToSelector:@selector(specifierAtIndexPath:)] ? [self specifierAtIndexPath:indexPath] : nil;
    if ([[sp propertyForKey:kSDDetailIsEjectKey] boolValue]) {
        cell.textLabel.textColor = _ejecting ? UIColor.secondaryLabelColor : UIColor.systemRedColor;
        cell.selectionStyle = _ejecting ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
    } else {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    return cell;
}

// The drive is gone (unplugged or ejected): this page closes, back to the page under it (iPad Storage). The stack is read through this page's entry
// in it (MSBSettingsStack.h): the page itself on 15 to 17; on 18 Settings' navigation is SwiftUI's and the entry is the hosting controller around
// the page. Until 1.9.1.1 the page looked for itself in the stack, where it never is on 18, so there it stayed open with its drive gone.
// One change to the stack at a time: with a slide or a rotation running, looked at again one turn after it ends (on 18 SwiftUI takes a change into
// its own record of the stack only as UIKit shows it, MSBAppSizesController.m). A pop, never setViewControllers, which that record is not told of.
- (void)sdClosePage {
    UINavigationController *nav = self.navigationController;
    if (!nav || !self.view.window) return;   // (closed already, or not up yet: viewDidAppear looks again)
    id<UIViewControllerTransitionCoordinator> moving = nav.transitionCoordinator;
    if (moving) {
        SDLog(@"drive page: its drive is gone, a transition is running, looked at again after it");
        __weak MSBDStorageDriveDetailController *weakSelf = self;
        [moving animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> ctx) {
            (void)ctx;
            dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf sdRefreshFromState]; });
        }];
        return;
    }
    UIViewController *entry = MSBSSEntryOf(self, nav);
    NSArray<UIViewController *> *stack = nav.viewControllers;
    NSUInteger at = [stack indexOfObjectIdenticalTo:entry];
    SDLog([NSString stringWithFormat:@"drive page: its drive is gone, entry %@ at %ld of %lu", NSStringFromClass([entry class]),
           at == NSNotFound ? -1L : (long)at, (unsigned long)stack.count]);
    if (at == NSNotFound || at == 0) return;
    if (self.presentedViewController) [self dismissViewControllerAnimated:NO completion:nil];
    [nav popToViewController:stack[at - 1] animated:YES];
}

- (void)sdRefreshFromState {
    if (!self.isViewLoaded) return;
    NSDictionary *now = _ejected ? nil : [self sdCurrentModel];
    if (!now) {
        [self sdClosePage];
        return;
    }
    if (![_lastShownModel isEqualToDictionary:now]) {
        [self reloadSpecifiers];
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    SDNotePageAppeared(self, YES);
    [self sdRefreshFromState];
}

// (a drive gone while this page was still sliding in: closed once the page is up, a turn later, as the stack has settled by then. Watched again
//  too, should a viewDidDisappear have come in between: a page not watched never hears that its drive went)
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    SDNotePageAppeared(self, NO);
    __weak MSBDStorageDriveDetailController *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf sdRefreshFromState]; });
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    SDNotePageDisappeared(self);
}

- (void)dealloc {
    SDNotePageDisappeared(self);
}
@end

// ---- iPadOS 15-16 Classic Storage Page (STStorageController : PSListController) -------------------------------------------------
static const char kSDLastDrivesAssoc = 0;
static id (*o_SDClassicSpecifiers)(id, SEL);
static void (*o_SDClassicWillAppear)(id, SEL, BOOL);
static void (*o_SDClassicDidDisappear)(id, SEL, BOOL);

static NSArray *SDInjectClassicDriveRows(PSListController *vc, NSArray *stock) {
    if (!SDEnabled() || ![stock isKindOfClass:NSArray.class] || !stock.count) return stock;
    BOOL needsScan = NO;
    NSArray<NSDictionary *> *drives = SDCurrentDrives(&needsScan);
    objc_setAssociatedObject(vc, &kSDLastDrivesAssoc, drives, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (needsScan && vc.isViewLoaded && vc.view.window) SDRequestScanNow();

    BOOL hadOurs = NO;
    for (id sp in stock) {
        if ([sp respondsToSelector:@selector(propertyForKey:)] && [[sp propertyForKey:kSDDriveSpecMarkKey] boolValue]) {
            hadOurs = YES;
            break;
        }
    }
    if (!drives.count && !hadOurs) return stock;

    NSMutableArray *m = [NSMutableArray arrayWithCapacity:stock.count + drives.count];
    for (id sp in stock) {
        if ([sp respondsToSelector:@selector(propertyForKey:)] && [[sp propertyForKey:kSDDriveSpecMarkKey] boolValue]) continue;
        [m addObject:sp];
    }
    if (drives.count) {
        Class capCell = objc_getClass("PSCapacityBarCell");
        NSUInteger insertAt = NSNotFound;
        for (NSUInteger i = 0; i < m.count; i++) {
            id sp = m[i];
            if (![sp respondsToSelector:@selector(propertyForKey:)]) continue;
            Class cc = [sp propertyForKey:@"cellClass"];
            if (capCell && cc == capCell) { insertAt = i + 1; break; }
        }
        if (insertAt == NSNotFound) insertAt = MIN((NSUInteger)2, m.count);

        for (NSUInteger i = 0; i < drives.count; i++) {
            NSDictionary *d = drives[i];
            NSString *dName = [d[@"name"] isKindOfClass:NSString.class] ? d[@"name"] : TX(@"Drive");
            PSSpecifier *sp = [PSSpecifier preferenceSpecifierNamed:dName
                                                             target:vc
                                                                set:NULL
                                                                get:NULL
                                                             detail:[MSBDStorageDriveDetailController class]
                                                               cell:kSDCellLink
                                                               edit:Nil];
            [sp setIdentifier:[NSString stringWithFormat:@"MSBD_EXT_DRIVE_%@", d[@"mount"] ?: @(i)]];
            [sp setProperty:[MSBDStorageDriveBarCell class] forKey:@"cellClass"];
            [sp setProperty:@YES forKey:@"enabled"];
            [sp setProperty:@YES forKey:kSDDriveSpecMarkKey];
            [sp setProperty:d forKey:kSDDriveInfoKey];
            [m insertObject:sp atIndex:insertAt + i];
        }
    }

    Ivar iv = class_getInstanceVariable(object_getClass(vc), "_specifiers");
    if (iv) object_setIvar(vc, iv, m);
    return m;
}

static id h_SDClassicSpecifiers(id self, SEL _cmd) {
    id r = o_SDClassicSpecifiers ? o_SDClassicSpecifiers(self, _cmd) : nil;
    @try { return SDInjectClassicDriveRows((PSListController *)self, r); }
    @catch (NSException *e) { (void)e; return r; }
}

static void h_SDClassicWillAppear(id self, SEL _cmd, BOOL animated) {
    if (o_SDClassicWillAppear) o_SDClassicWillAppear(self, _cmd, animated);
    @try {
        SDNotePageAppeared((UIViewController *)self, YES);
        BOOL needsScan = NO;
        NSArray *now = SDCurrentDrives(&needsScan);
        NSArray *prev = objc_getAssociatedObject(self, &kSDLastDrivesAssoc) ?: @[];
        if (![now isEqualToArray:prev] && [self respondsToSelector:@selector(reloadSpecifiers)]) {
            [(PSListController *)self reloadSpecifiers];
        }
    } @catch (NSException *e) { (void)e; }
}

static void h_SDClassicDidDisappear(id self, SEL _cmd, BOOL animated) {
    if (o_SDClassicDidDisappear) o_SDClassicDidDisappear(self, _cmd, animated);
    SDNotePageDisappeared((UIViewController *)self);
}

// ---- iPadOS 17-18 SwiftUI Storage Page (StorageSettingsUIWrapper : PSViewController) --------------------------------------------
@interface MSBDStorageDriveSwiftUIDockView : UIView
@property (nonatomic, weak) UIViewController *ownerController;
- (void)updateWithDrives:(NSArray<NSDictionary *> *)drives;
@end

@implementation MSBDStorageDriveSwiftUIDockView {
    UIVisualEffectView *_blurView;
    UIView *_hairline;
    UIStackView *_cardsStack;
    NSArray<NSDictionary *> *_drives;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        _blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial]];
        _blurView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_blurView];

        _hairline = [[UIView alloc] init];
        _hairline.backgroundColor = UIColor.separatorColor;
        _hairline.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_hairline];

        _cardsStack = [[UIStackView alloc] init];
        _cardsStack.axis = UILayoutConstraintAxisVertical;
        _cardsStack.spacing = 8.0;
        _cardsStack.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_cardsStack];

        CGFloat px = 1.0 / MAX(1.0, UIScreen.mainScreen.scale);
        [NSLayoutConstraint activateConstraints:@[
            [_blurView.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_blurView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_blurView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [_blurView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

            [_hairline.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_hairline.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_hairline.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [_hairline.heightAnchor constraintEqualToConstant:px],

            [_cardsStack.topAnchor constraintEqualToAnchor:self.topAnchor constant:10.0],
            [_cardsStack.leadingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.leadingAnchor constant:20.0],
            [_cardsStack.trailingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.trailingAnchor constant:-20.0],
            [_cardsStack.bottomAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.bottomAnchor constant:-10.0],
        ]];
    }
    return self;
}

- (void)sdCardTapped:(UIControl *)sender {
    NSUInteger idx = (NSUInteger)sender.tag;
    if (idx >= _drives.count) return;
    UIViewController *owner = self.ownerController;
    if (!owner) return;
    NSDictionary *d = _drives[idx];
    NSString *dName = [d[@"name"] isKindOfClass:NSString.class] ? d[@"name"] : TX(@"Drive");
    PSSpecifier *sp = [PSSpecifier preferenceSpecifierNamed:dName
                                                     target:owner
                                                        set:NULL
                                                        get:NULL
                                                     detail:[MSBDStorageDriveDetailController class]
                                                       cell:kSDCellLink
                                                       edit:Nil];
    [sp setProperty:d forKey:kSDDriveInfoKey];

    MSBDStorageDriveDetailController *detail = [[MSBDStorageDriveDetailController alloc] init];
    [detail setSpecifier:sp];
    if ([owner respondsToSelector:@selector(rootController)] && [detail respondsToSelector:@selector(setRootController:)]) {
        [detail setRootController:[(id)owner rootController]];
    }
    if ([detail respondsToSelector:@selector(setParentController:)]) {
        [detail setParentController:owner];
    }
    if ([owner respondsToSelector:@selector(showController:animate:)]) {
        [(id)owner showController:detail animate:YES];
    } else {
        [owner.navigationController pushViewController:detail animated:YES];
    }
}

- (void)updateWithDrives:(NSArray<NSDictionary *> *)drives {
    if ([_drives isEqualToArray:drives]) return;
    _drives = [drives copy];
    for (UIView *sub in [_cardsStack.arrangedSubviews copy]) {
        [_cardsStack removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }
    for (NSUInteger i = 0; i < _drives.count; i++) {
        UIControl *card = [[UIControl alloc] init];
        card.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
        card.layer.cornerRadius = 10.0;
        if (@available(iOS 13.0, *)) card.layer.cornerCurve = kCACornerCurveContinuous;
        card.clipsToBounds = YES;
        card.tag = (NSInteger)i;
        card.translatesAutoresizingMaskIntoConstraints = NO;
        [card addTarget:self action:@selector(sdCardTapped:) forControlEvents:UIControlEventTouchUpInside];

        MSBDStorageDriveBarView *bar = [[MSBDStorageDriveBarView alloc] initWithFrame:CGRectZero];
        bar.userInteractionEnabled = NO;
        bar.translatesAutoresizingMaskIntoConstraints = NO;
        [bar applyDriveModel:_drives[i] showChevron:YES];
        [card addSubview:bar];
        [NSLayoutConstraint activateConstraints:@[
            [bar.topAnchor constraintEqualToAnchor:card.topAnchor],
            [bar.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
            [bar.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
            [bar.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        ]];
        [_cardsStack addArrangedSubview:card];
    }
}
@end

static const char kSDSwiftUIDockAssoc = 0;
static void (*o_SDSwiftDIDLoad)(id, SEL);
static void (*o_SDSwiftWillAppear)(id, SEL, BOOL);
static void (*o_SDSwiftDidDisappear)(id, SEL, BOOL);

static void SDSyncSwiftUIWrapper(UIViewController *wrapper) {
    if (!wrapper || !wrapper.isViewLoaded) return;
    BOOL needsScan = NO;
    NSArray<NSDictionary *> *drives = SDEnabled() ? SDCurrentDrives(&needsScan) : @[];
    if (needsScan && wrapper.view.window) SDRequestScanNow();

    MSBDStorageDriveSwiftUIDockView *dock = objc_getAssociatedObject(wrapper, &kSDSwiftUIDockAssoc);
    UIViewController *hc = wrapper.childViewControllers.firstObject;
    if (!drives.count) {
        if (dock) {
            dock.hidden = YES;
            [dock updateWithDrives:@[]];
        }
        if (hc && !UIEdgeInsetsEqualToEdgeInsets(hc.additionalSafeAreaInsets, UIEdgeInsetsZero)) {
            hc.additionalSafeAreaInsets = UIEdgeInsetsZero;
        }
        return;
    }
    if (!dock) {
        dock = [[MSBDStorageDriveSwiftUIDockView alloc] initWithFrame:CGRectZero];
        dock.ownerController = wrapper;
        [wrapper.view addSubview:dock];
        [NSLayoutConstraint activateConstraints:@[
            [dock.leadingAnchor constraintEqualToAnchor:wrapper.view.leadingAnchor],
            [dock.trailingAnchor constraintEqualToAnchor:wrapper.view.trailingAnchor],
            [dock.bottomAnchor constraintEqualToAnchor:wrapper.view.bottomAnchor],
        ]];
        objc_setAssociatedObject(wrapper, &kSDSwiftUIDockAssoc, dock, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    dock.hidden = NO;
    [dock updateWithDrives:drives];
    [wrapper.view layoutIfNeeded];
    CGFloat h = dock.bounds.size.height - wrapper.view.safeAreaInsets.bottom;
    if (h < 0.0) h = 0.0;
    UIEdgeInsets want = UIEdgeInsetsMake(0, 0, h, 0);
    if (hc && !UIEdgeInsetsEqualToEdgeInsets(hc.additionalSafeAreaInsets, want)) {
        hc.additionalSafeAreaInsets = want;
    }
}

static void h_SDSwiftDidLoad(id self, SEL _cmd) {
    if (o_SDSwiftDIDLoad) o_SDSwiftDIDLoad(self, _cmd);
    @try { SDSyncSwiftUIWrapper((UIViewController *)self); } @catch (NSException *e) { (void)e; }
}

static void h_SDSwiftWillAppear(id self, SEL _cmd, BOOL animated) {
    if (o_SDSwiftWillAppear) o_SDSwiftWillAppear(self, _cmd, animated);
    @try {
        SDNotePageAppeared((UIViewController *)self, YES);
        SDSyncSwiftUIWrapper((UIViewController *)self);
    } @catch (NSException *e) { (void)e; }
}

static void h_SDSwiftDidDisappear(id self, SEL _cmd, BOOL animated) {
    if (o_SDSwiftDidDisappear) o_SDSwiftDidDisappear(self, _cmd, animated);
    SDNotePageDisappeared((UIViewController *)self);
}

// ---- live refresh across all visible Storage & Drive Detail pages ---------------------------------------------------------------
static UIViewController *SDFindVisibleVC(UIViewController *vc, Class cls, int depth) {
    if (!vc || !cls || depth > 10) return nil;
    if ([vc isKindOfClass:cls] && vc.isViewLoaded && vc.view.window) return vc;
    for (UIViewController *c in vc.childViewControllers) {
        UIViewController *f = SDFindVisibleVC(c, cls, depth + 1);
        if (f) return f;
    }
    return SDFindVisibleVC(vc.presentedViewController, cls, depth + 1);
}

static void SDRefreshAllPages(void) {
    if (!SDEnabled()) return;
#if DEBUG
    SDLog([NSString stringWithFormat:@"refresh: %lu page(s) watched", (unsigned long)gSDActiveControllers.allObjects.count]);
#endif

    Class classicCls = objc_getClass("STStorageController");
    Class swiftCls = objc_getClass("StorageSettingsUIWrapper");

    for (UIViewController *vc in [gSDActiveControllers.allObjects copy]) {
        if ([vc isKindOfClass:[MSBDStorageDriveDetailController class]]) {
            [(MSBDStorageDriveDetailController *)vc sdRefreshFromState];
        } else if (classicCls && [vc isKindOfClass:classicCls]) {
            BOOL needsScan = NO;
            NSArray *now = SDCurrentDrives(&needsScan);
            NSArray *prev = objc_getAssociatedObject(vc, &kSDLastDrivesAssoc) ?: @[];
            if (![now isEqualToArray:prev] && [vc respondsToSelector:@selector(reloadSpecifiers)]) {
                [(PSListController *)vc reloadSpecifiers];
            }
        } else if (swiftCls && [vc isKindOfClass:swiftCls]) {
            SDSyncSwiftUIWrapper(vc);
        }
    }

    // Also catch a visible STStorageController or StorageSettingsUIWrapper not yet in gSDActiveControllers
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (classicCls) {
                UIViewController *cv = SDFindVisibleVC(w.rootViewController, classicCls, 0);
                if (cv && ![gSDActiveControllers containsObject:cv] && [cv respondsToSelector:@selector(reloadSpecifiers)]) {
                    [(PSListController *)cv reloadSpecifiers];
                }
            }
            if (swiftCls) {
                UIViewController *sv = SDFindVisibleVC(w.rootViewController, swiftCls, 0);
                if (sv && ![gSDActiveControllers containsObject:sv]) SDSyncSwiftUIWrapper(sv);
            }
        }
    }
}

// ---- runtime-type-checked lazy installation when StorageSettings / StorageSettingsUI loads --------------------------------------
static const MSBDHookSig kSDSigsClassic[] = {
    { "STStorageController", "specifiers", "@@:" },
    { "STStorageController", "viewWillAppear:", "v@:B" },
    { "STStorageController", "viewDidDisappear:", "v@:B" },
};
static const MSBDHookSig kSDSigsSwiftUI[] = {
    { "StorageSettingsUIWrapper", "viewDidLoad", "v@:" },
    { "StorageSettingsUIWrapper", "viewWillAppear:", "v@:B" },
    { "StorageSettingsUIWrapper", "viewDidDisappear:", "v@:B" },
};

static BOOL gSDClassicDone, gSDSwiftDone;

static BOOL SDClassHasAllMethods(Class c, const MSBDHookSig *sigs, size_t count) {
    if (!c) return NO;
    for (size_t i = 0; i < count; i++) {
        if (!class_getInstanceMethod(c, sel_registerName(sigs[i].sel))) return NO;
    }
    return MSBDHookGroupTypesOK(sigs, count, "MacSettings", "storage-drives", NULL);
}

static void SDTryInstall(void) {
    if (!SDEnabled()) return;
#if MSBD_SI_DRIVES
    DM_FEATURE_MARK("storage-drives");
#endif

    Class classic = objc_getClass("STStorageController");
    if (!gSDClassicDone && classic) {
        gSDClassicDone = YES;
        if (SDClassHasAllMethods(classic, kSDSigsClassic, sizeof(kSDSigsClassic) / sizeof(kSDSigsClassic[0]))
            && class_getInstanceVariable(classic, "_specifiers") != NULL) {
            MSHookMessageEx(classic, sel_registerName("specifiers"), (IMP)h_SDClassicSpecifiers, (IMP *)&o_SDClassicSpecifiers);
            MSHookMessageEx(classic, sel_registerName("viewWillAppear:"), (IMP)h_SDClassicWillAppear, (IMP *)&o_SDClassicWillAppear);
            MSHookMessageEx(classic, sel_registerName("viewDidDisappear:"), (IMP)h_SDClassicDidDisappear, (IMP *)&o_SDClassicDidDisappear);
        }
    }

    Class swiftWrap = objc_getClass("StorageSettingsUIWrapper");
    if (!gSDSwiftDone && swiftWrap) {
        gSDSwiftDone = YES;
        if (SDClassHasAllMethods(swiftWrap, kSDSigsSwiftUI, sizeof(kSDSigsSwiftUI) / sizeof(kSDSigsSwiftUI[0]))) {
            MSHookMessageEx(swiftWrap, sel_registerName("viewDidLoad"), (IMP)h_SDSwiftDidLoad, (IMP *)&o_SDSwiftDIDLoad);
            MSHookMessageEx(swiftWrap, sel_registerName("viewWillAppear:"), (IMP)h_SDSwiftWillAppear, (IMP *)&o_SDSwiftWillAppear);
            MSHookMessageEx(swiftWrap, sel_registerName("viewDidDisappear:"), (IMP)h_SDSwiftDidDisappear, (IMP *)&o_SDSwiftDidDisappear);
        }
    }
}

static void SDBundleLoaded(CFNotificationCenterRef center, void *observer, CFNotificationName name, const void *object, CFDictionaryRef info) {
    (void)center; (void)observer; (void)name; (void)object; (void)info;
    SDTryInstall();
}

static void SDImageAdded(const struct mach_header *mh, intptr_t slide) {
    (void)mh; (void)slide;
    if (!SDEnabled() || (gSDClassicDone && gSDSwiftDone)) return;
    static BOOL queued;
    if (queued || !((!gSDClassicDone && objc_getClass("STStorageController")) || (!gSDSwiftDone && objc_getClass("StorageSettingsUIWrapper")))) return;
    queued = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        queued = NO;
        SDTryInstall();
    });
}

__attribute__((constructor)) static void SDCtor(void) {
    gSDStateLock = [NSObject new];
    if (!SDEnabled()) return;
    int tok = 0;
    notify_register_dispatch(MSBD_SI_DRIVE_UPDATED, &tok, dispatch_get_main_queue(), ^(int t) {
        (void)t;
        if (!SDEnabled()) return;
        SDInvalidateStateCache();
        SDRefreshAllPages();
    });
    SDTryInstall();
    CFNotificationCenterAddObserver(CFNotificationCenterGetLocalCenter(), NULL, SDBundleLoaded,
                                    (__bridge CFStringRef)NSBundleDidLoadNotification, NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
    _dyld_register_func_for_add_image(SDImageAdded);
}
