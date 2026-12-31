// MSBOptimizePerformanceController.m -- Settings > Optimize Performance (1.8.9.2).
// Hosts the live Memory Monitor dashboard, grouped per-app memory with Quit & Relaunch, "Why Did an App Reload?" Jetsam history,
// Menu Bar & Alerts switches (default OFF), and reversible Performance & Memory Savings switches (OptPerfGuard.h).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <notify.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>
#import "MSBOptimizePerformanceController.h"
#import "../../common/MemoryMonitorModel.h"
#import "../../common/OptPerfGuard.h"
#import "../../common/PrewarmArmed.h"
#import "../../common/PrewarmDefault.h"
#import "../../common/TailspinGuard.h"
#include "../../common/HiddenApps.h"   // (D54: apps hidden with Face ID)
#include "../../common/AdvDiag.h"   // (1.8.9.7: MSBD_ADVDIAG_SHIPPED -- the Advanced Diagnostics row, MSBAdvancedDiagnosticsController.m)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#import "../../common/LineSwitch.h"
#import "../../common/OwnPageState.h"   // (305: the stock status bar, MacStatusBar's switch and the engine Report a Problem names, as the other pages read them)
#pragma clang diagnostic pop

@interface PSTableCell (MSBRefresh)
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier;
@end

static NSString *MSBFmtBytesObj(uint64_t bytes) {
	char buf[48];
	MSBDFormatBytes(bytes, buf, sizeof(buf));
	return [NSString stringWithUTF8String:buf];
}

static NSString *MSBRelativeAgo(double epoch) {
	double diff = [[NSDate date] timeIntervalSince1970] - epoch;
	if (diff < 60.0) return TX(@"Just now");
	if (diff < 3600.0) return [NSString stringWithFormat:TX(@"%dm ago"), (int)(diff / 60.0)];
	return [NSString stringWithFormat:TX(@"%dh ago"), (int)(diff / 3600.0)];
}

static void MSBSetMemLease(BOOL active, BOOL postNow) {
	static int tok = NOTIFY_TOKEN_INVALID;
	if (tok == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_MEM_REQ_NOTE, &tok) != NOTIFY_STATUS_OK) tok = NOTIFY_TOKEN_INVALID;
	if (tok != NOTIFY_TOKEN_INVALID) notify_set_state(tok, active ? (uint64_t)time(NULL) : 0ULL);
	if (postNow) notify_post(MSBD_MEM_REQ_NOTE);
}

static void MSBPostMemAction(NSDictionary *actionDict) {
	if (!actionDict.count) return;
	[[NSFileManager defaultManager] createDirectoryAtPath:@MSBD_MEM_CACHE_DIR withIntermediateDirectories:YES attributes:nil error:nil];
	[actionDict writeToFile:@MSBD_MEM_ACTION_PATH atomically:YES];
	notify_post(MSBD_MEM_ACTION_NOTE);
}

// ---- libAccessibility dynamic bindings for Reduce Transparency & Reduce Motion ----
static void *MSBAXHandle(void) {
	static void *axHandle = NULL;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		axHandle = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY);
	});
	return axHandle;
}

static BOOL MSBAXReadBool(const char *fnName) {
	void *axHandle = MSBAXHandle();
	if (!axHandle) return NO;
	unsigned char (*fn)(void) = (unsigned char (*)(void))dlsym(axHandle, fnName);
	return fn ? (fn() != 0) : NO;
}

static void MSBAXWriteBool(const char *fnName, BOOL on) {
	void *axHandle = MSBAXHandle();
	if (!axHandle) return;
	void (*fn)(unsigned char) = (void (*)(unsigned char))dlsym(axHandle, fnName);
	if (fn) fn(on ? 1 : 0);
}

// libAccessibility exports Reduce Transparency as _AXSEnhanceBackgroundContrastEnabled / _AXSSetEnhanceBackgroundContrastEnabled.
static BOOL MSBAXReadReduceTransparency(void) {
	void *ax = MSBAXHandle();
	if (!ax) return NO;
	unsigned char (*fn)(void) = (unsigned char (*)(void))dlsym(ax, "_AXSEnhanceBackgroundContrastEnabled");
	if (!fn) fn = (unsigned char (*)(void))dlsym(ax, "_AXSReduceTransparencyEnabled");
	return fn ? (fn() != 0) : NO;
}

static void MSBAXWriteReduceTransparency(BOOL on) {
	void *ax = MSBAXHandle();
	if (!ax) return;
	void (*fn)(unsigned char) = (void (*)(unsigned char))dlsym(ax, "_AXSSetEnhanceBackgroundContrastEnabled");
	if (!fn) fn = (void (*)(unsigned char))dlsym(ax, "_AXSSetReduceTransparencyEnabled");
	if (fn) fn(on ? 1 : 0);
}

// ---- Links to iPadOS's own Settings pages (Background App Refresh, Siri) ----
// Through Settings' own URL handler, the way its search results open a page (PreferencesAppController -processURL:animated:fromSearch:
// withCompletion:, as common/AppleMultitasking.h MSAMOpenLink): a prefs: link sent out with -[UIApplication openURL:] from inside Settings
// itself is not opened (29 Nov 22:10: both links did nothing). Where that handler is not there as written, the links are left off
// the page (MSBSettingsURLHandlerOK), never a row that does nothing.
#define MSBD_OP_BG_REFRESH_URL "prefs:root=General&path=AUTO_CONTENT_DOWNLOAD"
#define MSBD_OP_SIRI_URL       "prefs:root=SIRI"
static BOOL MSBSettingsURLHandlerOK(void) {
	Class app = objc_getClass("PreferencesAppController");
	SEL sel = NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:");
	if (!app || ![[UIApplication sharedApplication] isKindOfClass:app]) return NO;
	Method m = class_getInstanceMethod(app, sel);
	if (!m || method_getNumberOfArguments(m) != 6) return NO;
	char t[5][16];
	method_getReturnType(m, t[0], sizeof(t[0]));
	for (unsigned i = 2; i < 6; i++) method_getArgumentType(m, i, t[i - 1], sizeof(t[0]));
	// (v, then @ B B and a block or object: 16.7.7 v40@0:8@16B24B28@?32)
	return t[0][0] == 'v' && t[1][0] == '@' && t[2][0] == 'B' && t[3][0] == 'B' && t[4][0] == '@';
}
static void MSBOpenSettingsPage(NSString *link) {
	NSURL *url = link.length ? [NSURL URLWithString:link] : nil;
	if (!url || !MSBSettingsURLHandlerOK()) return;
	((void (*)(id, SEL, id, BOOL, BOOL, id))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:"), url, YES, NO, nil);
}

static NSMutableDictionary *MSBLoadOptPerfState(void) {
	NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@MSBD_OPTPERF_STATE_PATH];
	return [d isKindOfClass:[NSDictionary class]] ? [d mutableCopy] : [NSMutableDictionary dictionary];
}

static void MSBSaveOptPerfState(NSDictionary *state) {
	if (MSBDOptPerfHasOwnedChanges(state)) {
		[state writeToFile:@MSBD_OPTPERF_STATE_PATH atomically:YES];
	} else {
		unlink(MSBD_OPTPERF_STATE_PATH);
	}
}

// ---- Section 1: Live Memory Monitor Dashboard Cell ----
@implementation MSBMemoryDashboardCell {
	UIView *_pillView;
	UILabel *_pillLabel;
	UILabel *_headlineLabel;
	UIView *_barTrack;
	UIView *_barWired;
	UIView *_barApp;
	UIView *_barCompressed;
	UILabel *_colLabels[4];
	MSBDMemDetailed _cachedDet;
	BOOL _hasDet;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier])) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		UIView *cv = self.contentView;

		_pillView = [UIView new];
		_pillView.layer.cornerRadius = 10.0;
		_pillView.layer.masksToBounds = YES;
		[cv addSubview:_pillView];

		_pillLabel = [UILabel new];
		_pillLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
		_pillLabel.textAlignment = NSTextAlignmentCenter;
		[_pillView addSubview:_pillLabel];

		_headlineLabel = [UILabel new];
		_headlineLabel.font = [UIFont monospacedDigitSystemFontOfSize:19.0 weight:UIFontWeightSemibold];
		_headlineLabel.textColor = [UIColor labelColor];
		[cv addSubview:_headlineLabel];

		_barTrack = [UIView new];
		_barTrack.backgroundColor = [UIColor tertiarySystemFillColor];
		_barTrack.layer.cornerRadius = 5.0;
		_barTrack.clipsToBounds = YES;
		[cv addSubview:_barTrack];

		_barWired = [UIView new];
		_barWired.backgroundColor = [UIColor systemOrangeColor];
		[_barTrack addSubview:_barWired];

		_barApp = [UIView new];
		_barApp.backgroundColor = [UIColor systemBlueColor];
		[_barTrack addSubview:_barApp];

		_barCompressed = [UIView new];
		_barCompressed.backgroundColor = [UIColor systemPurpleColor];
		[_barTrack addSubview:_barCompressed];

		for (int i = 0; i < 4; i++) {
			UILabel *l = [UILabel new];
			l.numberOfLines = 2;
			l.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightRegular];
			l.textColor = [UIColor secondaryLabelColor];
			[cv addSubview:l];
			_colLabels[i] = l;
		}
		[self refreshCellContentsWithSpecifier:specifier];
	}
	return self;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
	[super refreshCellContentsWithSpecifier:specifier];
	MSBDMemDetailed d;
	memset(&d, 0, sizeof(d));
	if (!MSBDMemDetailedNow(&d)) return;
	_cachedDet = d;
	_hasDet = YES;

	UIColor *accent = [UIColor systemGreenColor];
	if (d.pressure == kMSBDMemPressureWarn) accent = [UIColor systemYellowColor];
	else if (d.pressure == kMSBDMemPressureCritical) accent = [UIColor systemRedColor];

	_pillView.backgroundColor = [accent colorWithAlphaComponent:0.18];
	_pillLabel.textColor = d.pressure == kMSBDMemPressureWarn ? [UIColor systemOrangeColor] : accent;
	_pillLabel.text = TX(@(MSBDMemPressureLabel(d.pressure)));
	_headlineLabel.text = [NSString stringWithFormat:TX(@"%@ Available of %@"), MSBFmtBytesObj(d.available), MSBFmtBytesObj(d.total)];

	_colLabels[0].text = [NSString stringWithFormat:TX(@"App\n%@"), MSBFmtBytesObj(d.appBytes)];
	_colLabels[1].text = [NSString stringWithFormat:TX(@"Wired\n%@"), MSBFmtBytesObj(d.wired)];
	_colLabels[2].text = [NSString stringWithFormat:TX(@"Compressed\n%@"), MSBFmtBytesObj(d.compressed)];
	_colLabels[3].text = [NSString stringWithFormat:TX(@"Used\n%@"), MSBFmtBytesObj(d.used)];
	[self setNeedsLayout];
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGRect b = self.contentView.bounds;
	CGFloat pad = 16.0, w = MAX(0.0, b.size.width - pad * 2.0);
	[_pillLabel sizeToFit];
	CGFloat pw = _pillLabel.bounds.size.width + 18.0;
	_pillView.frame = CGRectMake(b.size.width - pad - pw, 14.0, pw, 22.0);
	_pillLabel.frame = _pillView.bounds;
	_headlineLabel.frame = CGRectMake(pad, 12.0, MAX(0.0, w - pw - 8.0), 26.0);

	_barTrack.frame = CGRectMake(pad, 48.0, w, 10.0);
	if (_hasDet && _cachedDet.total > 0) {
		CGFloat tot = (CGFloat)_cachedDet.total;
		CGFloat wWired = MIN(w, w * ((CGFloat)_cachedDet.wired / tot));
		CGFloat wApp = MIN(w - wWired, w * ((CGFloat)_cachedDet.appBytes / tot));
		CGFloat wComp = MIN(w - wWired - wApp, w * ((CGFloat)_cachedDet.compressed / tot));
		_barWired.frame = CGRectMake(0, 0, wWired, 10.0);
		_barApp.frame = CGRectMake(wWired, 0, wApp, 10.0);
		_barCompressed.frame = CGRectMake(wWired + wApp, 0, wComp, 10.0);
	}

	CGFloat colW = w / 4.0;
	for (int i = 0; i < 4; i++) {
		_colLabels[i].frame = CGRectMake(pad + colW * i, 70.0, colW - 4.0, 64.0);
	}
}
@end

// ---- Section 2: Top Memory App Row Cell with Quit & Relaunch ----
@implementation MSBMemoryAppRowCell {
	UILabel *_titleLbl;
	UILabel *_subLbl;
	UILabel *_memLbl;
	UIButton *_quitBtn;
	UIButton *_relaunchBtn;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier])) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		UIView *cv = self.contentView;

		_titleLbl = [UILabel new];
		_titleLbl.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
		_titleLbl.textColor = [UIColor labelColor];
		[cv addSubview:_titleLbl];

		_subLbl = [UILabel new];
		_subLbl.font = [UIFont systemFontOfSize:12.0];
		_subLbl.textColor = [UIColor secondaryLabelColor];
		[cv addSubview:_subLbl];

		_memLbl = [UILabel new];
		_memLbl.font = [UIFont monospacedDigitSystemFontOfSize:13.5 weight:UIFontWeightSemibold];
		_memLbl.textAlignment = NSTextAlignmentRight;
		_memLbl.textColor = [UIColor labelColor];
		[cv addSubview:_memLbl];

		_quitBtn = [UIButton buttonWithType:UIButtonTypeSystem];
		[_quitBtn setTitle:TX(@"Quit") forState:UIControlStateNormal];
		_quitBtn.titleLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
		_quitBtn.backgroundColor = [UIColor tertiarySystemFillColor];
		_quitBtn.layer.cornerRadius = 11.0;
		[_quitBtn addTarget:self action:@selector(msb_quitTapped) forControlEvents:UIControlEventTouchUpInside];
		[cv addSubview:_quitBtn];

		_relaunchBtn = [UIButton buttonWithType:UIButtonTypeSystem];
		[_relaunchBtn setTitle:TX(@"Relaunch") forState:UIControlStateNormal];
		_relaunchBtn.titleLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
		_relaunchBtn.backgroundColor = [UIColor tertiarySystemFillColor];
		_relaunchBtn.layer.cornerRadius = 11.0;
		[_relaunchBtn addTarget:self action:@selector(msb_relaunchTapped) forControlEvents:UIControlEventTouchUpInside];
		[cv addSubview:_relaunchBtn];

		[self refreshCellContentsWithSpecifier:specifier];
	}
	return self;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
	[super refreshCellContentsWithSpecifier:specifier];
	self.userInteractionEnabled = YES;   // (Quit / Relaunch did nothing, 3 Dec: the refresh above leaves a PSStaticTextCell row switched off, cellEnabled NO
	                                     // and userInteractionEnabled NO, measured on 18.5, so no touch reached the row's buttons. Turned back on here, after
	                                     // super, as the root list does for its GET buttons; the row itself still cannot be picked, cellEnabled stays NO.)
	// One set of labels per row, all ours (29 Nov 22:10: every row's name drawn twice): the row's specifier carries no name, so
	// Settings' own title label stays empty; the name, process count and size live in msbdMemApp and only this cell draws them. A cell given a
	// row without that data (reused or reloaded) shows nothing rather than an earlier row's words.
	NSDictionary *info = [specifier propertyForKey:@"msbdMemApp"];
	if (![info isKindOfClass:[NSDictionary class]]) {
		_titleLbl.text = nil; _subLbl.text = nil; _memLbl.text = nil;
		_quitBtn.hidden = YES; _relaunchBtn.hidden = YES;
		self.accessibilityLabel = nil;
		return;
	}
	_titleLbl.text = info[@"displayName"] ?: info[@"bundleID"] ?: TX(@"App");
	NSUInteger procs = [info[@"procCount"] unsignedIntegerValue];
	BOOL climbing = [info[@"isClimbing"] boolValue];
	uint64_t climbBytes = [info[@"climbBytes"] unsignedLongLongValue];
	NSString *procPart = procs > 1 ? [NSString stringWithFormat:TX(@"%lu processes"), (unsigned long)procs] : TX(@"1 process");
	if (climbing && climbBytes > 0) {
		_subLbl.text = [NSString stringWithFormat:@"%@  +%@", procPart, MSBFmtBytesObj(climbBytes)];
		_subLbl.textColor = [UIColor systemOrangeColor];
	} else {
		_subLbl.text = procPart;
		_subLbl.textColor = [UIColor secondaryLabelColor];
	}
	_memLbl.text = MSBFmtBytesObj([info[@"totalBytes"] unsignedLongLongValue]);
	BOOL canQuit = [info[@"canQuit"] boolValue];
	_quitBtn.hidden = !canQuit;
	_relaunchBtn.hidden = !canQuit;
	self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@, %@", _titleLbl.text, procPart, _memLbl.text];   // (the row's name for VoiceOver)
	[self setNeedsLayout];
}

- (void)msb_quitTapped {
	NSDictionary *info = [self.specifier propertyForKey:@"msbdMemApp"];
	NSString *bid = info[@"bundleID"];
	if (bid.length) MSBPostMemAction(@{ @"cmd": @"quit", @"bundleID": bid });
}

- (void)msb_relaunchTapped {
	NSDictionary *info = [self.specifier propertyForKey:@"msbdMemApp"];
	NSString *bid = info[@"bundleID"];
	if (bid.length) MSBPostMemAction(@{ @"cmd": @"relaunch", @"bundleID": bid });
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGRect b = self.contentView.bounds;
	CGFloat pad = 16.0, right = b.size.width - pad;
	if (!_relaunchBtn.hidden) {
		_relaunchBtn.frame = CGRectMake(right - 72.0, (b.size.height - 24.0) / 2.0, 72.0, 24.0);
		right -= 78.0;
	}
	if (!_quitBtn.hidden) {
		_quitBtn.frame = CGRectMake(right - 48.0, (b.size.height - 24.0) / 2.0, 48.0, 24.0);
		right -= 54.0;
	}
	_memLbl.frame = CGRectMake(right - 78.0, 0, 78.0, b.size.height);
	CGFloat textW = MAX(40.0, right - 84.0 - pad);
	_titleLbl.frame = CGRectMake(pad, 8.0, textW, 20.0);
	_subLbl.frame = CGRectMake(pad, 29.0, textW, 16.0);
}
@end

// ---- Main Optimize Performance Controller ----
@implementation MSBOptimizePerformanceController {
	NSTimer *_leaseTimer;
	double _askedAt, _snapAt;   // (when the page last asked by a post, and when a measurement last came: MSBDMemPageMustAsk)
	id _frontObs;
	int _snapToken;
	NSArray<NSString *> *_shownAppRowIDs;
	NSUInteger _shownJetsamCount;
}

- (instancetype)init {
	if ((self = [super init])) {
		_snapToken = NOTIFY_TOKEN_INVALID;
	}
	return self;
}

- (NSBundle *)bundle {
	return [NSBundle bundleForClass:[MSBOptimizePerformanceController class]];
}

- (NSArray *)specifiers {
	if (_specifiers) return _specifiers;
	NSMutableArray *specs = [TXPAGE(self, [self loadSpecifiersFromPlistName:@"OptimizePerformance" target:self]) mutableCopy];

	// Read SpringBoard's latest snapshot & Jetsam history from cache.
	NSDictionary *snap = [NSDictionary dictionaryWithContentsOfFile:@MSBD_MEM_SNAP_PATH];
	NSArray *apps = MSBDRowsLessHidden([snap[@"apps"] isKindOfClass:[NSArray class]] ? snap[@"apps"] : @[]);
	NSArray *jetsam = [NSArray arrayWithContentsOfFile:@MSBD_JETSAM_HISTORY_PATH];
	jetsam = MSBDRowsLessHidden([jetsam isKindOfClass:[NSArray class]] ? jetsam : @[]);

	// Filter Prewarm Apps & Keep Tailspin Off visibility identically to Windows & Multitasking.
	BOOL showPrewarm = MSBDPrewarmAppsShown() != 0;
	BOOL showTailspin = MSBDTailspinRowShown() != 0;
	BOOL menuBarOn = [[CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR(MSBD_MEM_MENU_PREF_KEY), CFSTR("com.besiktasliseba.macstatusbar"))) ?: @NO copy] boolValue];
	BOOL autoQuitOn = [[CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR(MSBD_MEM_AUTOQUIT_PREF_KEY), CFSTR("com.besiktasliseba.macstatusbar"))) ?: @NO copy] boolValue];
	BOOL hasOwned = MSBDOptPerfHasOwnedChanges(MSBLoadOptPerfState());
	BOOL linksOK = MSBSettingsURLHandlerOK();
	BOOL siri18 = [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){18, 0, 0}];

	NSMutableArray<NSString *> *appRowIDs = [NSMutableArray array];
	NSUInteger jetRowCount = 0;

	// 305 (KT 17 Dec): Diagnostics (the crash reporter) and Activity Monitor's Show in App Library came here from the Status Bar page. They are
	// MacStatusBar's (its SpringBoard part runs them): left out while MacStatusBar is off and with the stock status bar, as that page left them
	// out (common/OwnPageRows.h MSBDOptPerfBarRowsShown; the Settings search the same). Report a Problem stays always.
	BOOL barRows = MSBDOptPerfBarRowsShown(MSBDLineEnabled(@"MacStatusBar"), MSBDStockBarStored());
	BOOL skippingGroup = NO;

	NSMutableArray *out = [NSMutableArray arrayWithCapacity:specs.count + 14];
	for (PSSpecifier *sp in specs) {
		NSString *ident = sp.identifier;
		if (sp.cellType == PSGroupCell) skippingGroup = !barRows && MSBDOptPerfBarGroup(ident);
		if (skippingGroup) continue;
		if ([ident isEqualToString:@"OP_AUTO_QUIT_APPS"]) [sp setProperty:MSBDPickerSections([sp propertyForKey:@"sections"]) forKey:@"sections"];
		if ([ident isEqualToString:@"OP_PREWARM_APPS"] && !showPrewarm) continue;
		if ([ident isEqualToString:@"OP_KEEP_TAILSPIN_OFF"] && !showTailspin) continue;
		if (([ident isEqualToString:@"OP_ADVDIAG_GROUP"] || [ident isEqualToString:@"OP_ADVANCED_DIAGNOSTICS"]) && !MSBD_ADVDIAG_SHIPPED) continue;   // (held: no row)
		if (([ident isEqualToString:@"OP_BG_REFRESH_LINK"] || [ident isEqualToString:@"OP_SIRI_LINK"]) && !linksOK) continue;
		if ([ident isEqualToString:@"OP_SIRI_LINK"]) sp.name = siri18 ? TX(@"Siri…") : TX(@"Siri & Search…");   // (Apple's page, by its name on this iPadOS)
		if ([ident isEqualToString:@"OP_MENUBAR_STYLE"] && !menuBarOn) [sp setProperty:@NO forKey:@"enabled"];
		if ([ident isEqualToString:@"OP_AUTO_QUIT_APPS"] && !autoQuitOn) [sp setProperty:@NO forKey:@"enabled"];
		if ([ident isEqualToString:@"OP_CLEAR_JETSAM"] && jetsam.count == 0) [sp setProperty:@NO forKey:@"enabled"];
		if ([ident isEqualToString:@"OP_RESTORE_SYSTEM"] && !hasOwned) [sp setProperty:@NO forKey:@"enabled"];

		[out addObject:sp];

		if ([ident isEqualToString:@"OP_APPS_GROUP"]) {
			NSUInteger limit = MIN((NSUInteger)6, apps.count);
			if (limit == 0) {
				PSSpecifier *empty = [PSSpecifier preferenceSpecifierNamed:TX(@"Waiting for SpringBoard memory snapshot...") target:self set:NULL get:NULL detail:Nil cell:PSTitleValueCell edit:Nil]; TXKEEPID(empty, @"Waiting for SpringBoard memory snapshot...");
				[empty setProperty:@NO forKey:@"enabled"];
				[out addObject:empty];
			} else {
				for (NSUInteger i = 0; i < limit; i++) {
					NSDictionary *a = apps[i];
					if (![a isKindOfClass:[NSDictionary class]]) continue;
					// (no name: Settings would draw it in its own title label under ours -- MSBMemoryAppRowCell draws the whole row)
					PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:@"" target:self set:NULL get:NULL detail:Nil cell:PSStaticTextCell edit:Nil];
					[row setProperty:[NSString stringWithFormat:@"OP_APP_ROW_%lu", (unsigned long)appRowIDs.count] forKey:@"id"];
					[row setProperty:[MSBMemoryAppRowCell class] forKey:@"cellClass"];
					[row setProperty:@54 forKey:@"height"];
					[row setProperty:a forKey:@"msbdMemApp"];
					[out addObject:row];
					[appRowIDs addObject:(a[@"bundleID"] ?: @"")];
				}
			}
		} else if ([ident isEqualToString:@"OP_JETSAM_GROUP"]) {
			NSUInteger limit = MIN((NSUInteger)5, jetsam.count);
			if (limit == 0) {
				PSSpecifier *none = [PSSpecifier preferenceSpecifierNamed:TX(@"No apps closed for low memory in the last 24 hours") target:self set:NULL get:NULL detail:Nil cell:PSTitleValueCell edit:Nil]; TXKEEPID(none, @"No apps closed for low memory in the last 24 hours");
				[none setProperty:@NO forKey:@"enabled"];
				[out addObject:none];
			} else {
				for (NSUInteger i = 0; i < limit; i++) {
					NSDictionary *j = jetsam[i];
					if (![j isKindOfClass:[NSDictionary class]]) continue;
					NSString *app = j[@"appName"] ?: j[@"bundleID"] ?: TX(@"App");
					NSString *ago = MSBRelativeAgo([j[@"timestamp"] doubleValue]);
					NSString *label = [NSString stringWithFormat:@"%@ (%@)", app, ago];
					PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:label target:self set:NULL get:@selector(msb_jetsamRowReason:) detail:Nil cell:PSTitleValueCell edit:Nil];
					[row setProperty:[NSString stringWithFormat:@"OP_JETSAM_ROW_%lu", (unsigned long)jetRowCount] forKey:@"id"];
					[row setProperty:MSBDJetsamShownReason(j) forKey:@"msbdJetsamReason"];
					[out addObject:row];
					jetRowCount++;
				}
			}
		}
	}

	_shownAppRowIDs = [appRowIDs copy];
	_shownJetsamCount = jetRowCount;
	_specifiers = out;
	return _specifiers;
}

- (void)msb_applyLiveSnapshotInPlace {
	if (!_specifiers || !_shownAppRowIDs) {
		_specifiers = nil;
		[self reloadSpecifiers];
		return;
	}
	NSDictionary *snap = [NSDictionary dictionaryWithContentsOfFile:@MSBD_MEM_SNAP_PATH];
	NSArray *apps = MSBDRowsLessHidden([snap[@"apps"] isKindOfClass:[NSArray class]] ? snap[@"apps"] : @[]);
	NSArray *jetsam = [NSArray arrayWithContentsOfFile:@MSBD_JETSAM_HISTORY_PATH];
	jetsam = MSBDRowsLessHidden([jetsam isKindOfClass:[NSArray class]] ? jetsam : @[]);

	NSMutableArray<NSString *> *newAppIDs = [NSMutableArray array];
	NSMutableArray<NSDictionary *> *validApps = [NSMutableArray array];
	for (NSUInteger i = 0; i < MIN((NSUInteger)6, apps.count); i++) {
		NSDictionary *a = apps[i];
		if (![a isKindOfClass:[NSDictionary class]]) continue;
		[newAppIDs addObject:(a[@"bundleID"] ?: @"")];
		[validApps addObject:a];
	}
	NSMutableArray<NSDictionary *> *validJetsam = [NSMutableArray array];
	for (NSUInteger i = 0; i < MIN((NSUInteger)5, jetsam.count); i++) {
		NSDictionary *j = jetsam[i];
		if ([j isKindOfClass:[NSDictionary class]]) [validJetsam addObject:j];
	}

	if (![newAppIDs isEqualToArray:_shownAppRowIDs] || validJetsam.count != _shownJetsamCount) {
		_specifiers = nil;
		[self reloadSpecifiers];
		return;
	}

	for (NSUInteger i = 0; i < validApps.count; i++) {
		PSSpecifier *sp = [self specifierForID:[NSString stringWithFormat:@"OP_APP_ROW_%lu", (unsigned long)i]];
		if (sp) [sp setProperty:validApps[i] forKey:@"msbdMemApp"];
	}
	for (NSUInteger i = 0; i < validJetsam.count; i++) {
		PSSpecifier *sp = [self specifierForID:[NSString stringWithFormat:@"OP_JETSAM_ROW_%lu", (unsigned long)i]];
		if (sp) {
			NSDictionary *j = validJetsam[i];
			NSString *app = j[@"appName"] ?: j[@"bundleID"] ?: TX(@"App");
			NSString *ago = MSBRelativeAgo([j[@"timestamp"] doubleValue]);
			sp.name = [NSString stringWithFormat:@"%@ (%@)", app, ago];
			[sp setProperty:MSBDJetsamShownReason(j) forKey:@"msbdJetsamReason"];
		}
	}

	UITableView *tv = [self respondsToSelector:@selector(table)] ? [self table] : nil;
	for (UITableViewCell *c in tv.visibleCells) {
		if ([c isKindOfClass:[MSBMemoryDashboardCell class]] || [c isKindOfClass:[MSBMemoryAppRowCell class]]) {
			[(PSTableCell *)c refreshCellContentsWithSpecifier:[(PSTableCell *)c specifier]];
		} else if ([c isKindOfClass:[PSTableCell class]]) {
			NSString *cid = [[(PSTableCell *)c specifier] identifier];
			if ([cid hasPrefix:@"OP_JETSAM_ROW_"]) {
				[(PSTableCell *)c refreshCellContentsWithSpecifier:[(PSTableCell *)c specifier]];
			}
		}
	}
}

// The page's request to SpringBoard, renewed every 2 s; posted at opening, when Settings comes to the front, and whenever the measurements have stopped.
- (void)msb_askForMemory:(BOOL)now {
	double t = CACurrentMediaTime();
	BOOL post = now || MSBDMemPageMustAsk(t, _snapAt, _askedAt);
	if (post) _askedAt = t;
	MSBSetMemLease(YES, post);
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self msb_askForMemory:YES];
	if (_snapToken == NOTIFY_TOKEN_INVALID) {
		__weak MSBOptimizePerformanceController *weakSelf = self;
		notify_register_dispatch(MSBD_MEM_SNAP_NOTE, &_snapToken, dispatch_get_main_queue(), ^(int t) {
			MSBOptimizePerformanceController *me = weakSelf;
			if (me) me->_snapAt = CACurrentMediaTime();
			if (me && me.view.window) {
				[me msb_applyLiveSnapshotInPlace];
			}
		});
	}
	[_leaseTimer invalidate];
	__weak MSBOptimizePerformanceController *weakPage = self;
	_leaseTimer = [NSTimer timerWithTimeInterval:2.0 repeats:YES block:^(NSTimer *timer) { [weakPage msb_askForMemory:NO]; }];
	[[NSRunLoop mainRunLoop] addTimer:_leaseTimer forMode:NSRunLoopCommonModes];   // (also while the list is scrolled or held)
	if (!_frontObs) _frontObs = [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
		MSBOptimizePerformanceController *me = weakPage;
		if (me && me->_leaseTimer) [me msb_askForMemory:YES];   // (Settings was not running meanwhile: at once, not at the next look)
	}];
	_specifiers = nil;
	[self reloadSpecifiers];
}

- (void)viewWillDisappear:(BOOL)animated {
	[super viewWillDisappear:animated];
	[_leaseTimer invalidate];
	_leaseTimer = nil;
	MSBSetMemLease(NO, YES);
}

- (void)dealloc {
	[_leaseTimer invalidate];
	if (_frontObs) [[NSNotificationCenter defaultCenter] removeObserver:_frontObs];
	if (_snapToken != NOTIFY_TOKEN_INVALID) notify_cancel(_snapToken);
}

- (id)msb_jetsamRowReason:(PSSpecifier *)spec {
	return [spec propertyForKey:@"msbdJetsamReason"] ?: @"";
}

- (id)msb_readPrewarmSwitch:(PSSpecifier *)spec {
	CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
	CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("prewarmApps"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	int stored = MSBDPrewarmAppsStored(v);
	if (v) CFRelease(v);
	return @(MSBDPrewarmAppsOn(stored, MSBDPrewarmRAM()) != 0);
}

- (id)msb_readTailspinSwitch:(PSSpecifier *)spec {
	CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
	CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDTailspinKey), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	int stored = MSBDTailspinOffStored(v);
	if (v) CFRelease(v);
	return @(MSBDTailspinOffOn(stored, MSBDPrewarmRAM()) != 0);
}

- (id)msb_readOptPerfSwitch:(PSSpecifier *)spec {
	NSString *key = [spec propertyForKey:@"key"];
	if ([key isEqualToString:@"reduceTransparency"]) return @(MSBAXReadReduceTransparency());
	if ([key isEqualToString:@"reduceMotion"]) return @(MSBAXReadBool("_AXSReduceMotionEnabled"));
	return @NO;
}

- (void)msb_setOptPerfSwitch:(id)value specifier:(PSSpecifier *)spec {
	NSString *key = [spec propertyForKey:@"key"];
	BOOL want = [value boolValue];
	NSMutableDictionary *state = MSBLoadOptPerfState();
	if ([key isEqualToString:@"reduceTransparency"]) {
		BOOL cur = MSBAXReadReduceTransparency();
		MSBDOptPerfNoteToggle(state, key, cur, want);
		MSBSaveOptPerfState(state);
		MSBAXWriteReduceTransparency(want);
	} else if ([key isEqualToString:@"reduceMotion"]) {
		BOOL cur = MSBAXReadBool("_AXSReduceMotionEnabled");
		MSBDOptPerfNoteToggle(state, key, cur, want);
		MSBSaveOptPerfState(state);
		MSBAXWriteBool("_AXSSetReduceMotionEnabled", want);
	}
	dispatch_async(dispatch_get_main_queue(), ^{
		self->_specifiers = nil;
		[self reloadSpecifiers];
	});
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)spec {
	if (spec.cellType == PSSwitchCell && [spec propertyForKey:@"defaults"]) {
		MSBDNoteSwitch([spec propertyForKey:@"defaults"], [spec propertyForKey:@"key"],
		               [@"Optimize Performance: " stringByAppendingString:TXENGLISH(spec, spec.name) ?: @""],
		               [[self readPreferenceValue:spec] boolValue], [value boolValue]);
	}
	[super setPreferenceValue:value specifier:spec];
	NSString *key = [spec propertyForKey:@"key"];
	if ([key isEqualToString:@MSBD_MEM_MENU_PREF_KEY] || [key isEqualToString:@MSBD_MEM_AUTOQUIT_PREF_KEY]) {
		dispatch_async(dispatch_get_main_queue(), ^{
			self->_specifiers = nil;
			[self reloadSpecifiers];
		});
	}
}

// Report a Problem (305: here since 1.9.0.1, from the Status Bar page): the GitHub issue link with the engine that really runs, as that page gave it.
- (void)msb_reportProblem:(PSSpecifier *)specifier {
	NSString *engine = MSBDEngineShownWithoutRow();
	MSBDOpenReport(MSBDReportProblemURL([engine isKindOfClass:[NSString class]] && ![engine isEqualToString:@"none"] ? engine : nil));
}

- (void)msb_openActivityMonitor:(PSSpecifier *)spec {
	MSBPostMemAction(@{ @"cmd": @"openActivityMonitor" });
}

- (void)msb_clearJetsamHistory:(PSSpecifier *)spec {
	unlink(MSBD_JETSAM_HISTORY_PATH);
	MSBPostMemAction(@{ @"cmd": @"clearJetsamHistory" });
	_specifiers = nil;
	[self reloadSpecifiers];
}

- (void)msb_openBgRefresh:(PSSpecifier *)spec {
	MSBOpenSettingsPage(@MSBD_OP_BG_REFRESH_URL);
}

- (void)msb_openSiriSettings:(PSSpecifier *)spec {
	MSBOpenSettingsPage(@MSBD_OP_SIRI_URL);
}

- (void)msb_restoreOptPerf:(PSSpecifier *)spec {
	NSMutableDictionary *state = MSBLoadOptPerfState();
	NSDictionary<NSString *, NSNumber *> *live = @{
		@"reduceTransparency": @(MSBAXReadReduceTransparency()),
		@"reduceMotion": @(MSBAXReadBool("_AXSReduceMotionEnabled"))
	};
	NSDictionary<NSString *, NSNumber *> *restores = MSBDOptPerfTakeRestores(state, live);
	MSBSaveOptPerfState(state);
	if (restores[@"reduceTransparency"] != nil) {
		MSBAXWriteReduceTransparency(restores[@"reduceTransparency"].boolValue);
	}
	if (restores[@"reduceMotion"] != nil) {
		MSBAXWriteBool("_AXSSetReduceMotionEnabled", restores[@"reduceMotion"].boolValue);
	}
	_specifiers = nil;
	[self reloadSpecifiers];
}

@end
