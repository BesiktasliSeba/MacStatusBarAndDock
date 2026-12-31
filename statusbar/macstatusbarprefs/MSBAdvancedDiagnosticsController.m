// MSBAdvancedDiagnosticsController.m -- Settings > Optimize Performance > Advanced Diagnostics (1.8.9.7).
// Three groups, each with a one-line footer:
//  1. Tweak Resource Breakdown: SpringBoard's total memory, our parts' own code and data in SpringBoard (the biggest by name, the rest as
//     "N other parts"), our parts in Settings, SpringBoard's CPU and wakeups. SpringBoard measures itself while this page holds its lease
//     (MSBD_DIAG_REQ_NOTE, renewed every 2 s; M14 writes MSBD_DIAG_COST_PATH); Settings' own parts are walked here (common/TweakCostWalk.h).
//  2. System Address-Space Health: one reading of the root helper per open and per Refresh (MSBD_ASID_REQ_NOTE -> MSBD_ASID_PATH), shown as
//     Good / Restart Soon / Restart Now (common/AsidHealthRule.h); hidden when the kernel refuses the zone report (iPadOS 15).
//  3. Performance Check: only when Run Performance Check is tapped (common/PerfCheck.h, at most 3.5 s, Cancel), the result beside this iPad's
//     last one; the last 5 results kept (numbers only) in MSBD_DIAG_DOMAIN.
// Nothing runs while the page is not on screen: the lease is let go and the check cancelled when it goes away or Settings goes to the
// background. Shown only while MSBD_ADVDIAG_SHIPPED (common/AdvDiag.h) is 1 (MSBOptimizePerformanceController leaves its row out otherwise).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>
#include <mach/mach_time.h>
#include "../../common/AdvDiag.h"
#include "../../common/TweakCostWalk.h"
#include "../../common/AsidHealthRule.h"
#include "../../common/PerfCheck.h"

@interface PSTableCell (MSBDiagRefresh)
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier;
@end

@interface MSBAdvancedDiagnosticsController : PSListController
@end

// The Address Spaces row (mock-up): the title, the count in small grey text under it, the state on the right in system green / orange / red.
@interface MSBAsidStateCell : PSTableCell
@end
@implementation MSBAsidStateCell {
	UILabel *_title, *_sub, *_state;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier])) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		_title = [UILabel new]; _title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody]; _title.textColor = [UIColor labelColor];
		_sub = [UILabel new]; _sub.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]; _sub.textColor = [UIColor secondaryLabelColor];
		_state = [UILabel new]; _state.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold]; _state.textAlignment = NSTextAlignmentRight;
		for (UILabel *l in @[_title, _sub, _state]) [self.contentView addSubview:l];
		[self refreshCellContentsWithSpecifier:specifier];
	}
	return self;
}
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
	[super refreshCellContentsWithSpecifier:specifier];
	self.textLabel.text = nil; self.detailTextLabel.text = nil;   // (this cell draws the whole row)
	_title.text = TX(@"Address Spaces");
	_sub.text = [specifier propertyForKey:@"msbdAsidSub"];
	int level = [[specifier propertyForKey:@"msbdAsidLevel"] intValue];
	_state.text = [specifier propertyForKey:@"msbdAsidState"];
	_state.textColor = level == kMSBDAsidGood ? [UIColor systemGreenColor] : level == kMSBDAsidRestartSoon ? [UIColor systemOrangeColor]
	                 : level == kMSBDAsidRestartNow ? [UIColor systemRedColor] : [UIColor secondaryLabelColor];
	[self setNeedsLayout];
}
- (void)layoutSubviews {
	[super layoutSubviews];
	CGRect b = self.contentView.bounds;
	CGFloat pad = self.separatorInset.left > 0 ? self.separatorInset.left : 16.0;
	[_state sizeToFit];
	CGFloat sw = _state.bounds.size.width;
	_state.frame = CGRectMake(b.size.width - 16.0 - sw, 0, sw, b.size.height);
	CGFloat tw = MAX(0.0, b.size.width - pad - sw - 32.0);
	BOOL two = _sub.text.length > 0;
	_title.frame = CGRectMake(pad, two ? 8.0 : 0, tw, two ? 24.0 : b.size.height);
	_sub.frame = CGRectMake(pad, 32.0, tw, 20.0);
	_sub.hidden = !two;
}
@end

@implementation MSBAdvancedDiagnosticsController {
	NSTimer *_tick, *_progressTick;
	int _leaseTok;
	double _openedAt, _asidAskedAt;
	MSBDPerfRun *_run;            // (the running check's flags; owned here, freed when it ends)
	BOOL _running;
	NSString *_shape;             // (the rows shown: a change rebuilds the page, otherwise values are updated in place)
	NSMutableDictionary<NSString *, NSString *> *_values;
	id _bgObs, _fgObs;
}

- (instancetype)init {
	if ((self = [super init])) { _leaseTok = NOTIFY_TOKEN_INVALID; _values = [NSMutableDictionary dictionary]; }
	return self;
}
- (NSBundle *)bundle { return [NSBundle bundleForClass:[MSBAdvancedDiagnosticsController class]]; }

#pragma mark - the lease (SpringBoard measures only while it is held)
- (void)msb_lease:(BOOL)on post:(BOOL)post {
	if (_leaseTok == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_DIAG_REQ_NOTE, &_leaseTok) != NOTIFY_STATUS_OK) _leaseTok = NOTIFY_TOKEN_INVALID;
	if (_leaseTok != NOTIFY_TOKEN_INVALID) notify_set_state(_leaseTok, on ? (uint64_t)time(NULL) : 0ULL);
	if (post) notify_post(MSBD_DIAG_REQ_NOTE);
}
- (void)msb_start {
	if (_tick) return;
	_openedAt = (double)time(NULL);
	[self msb_lease:YES post:YES];
	[self msb_askAsid];
	__weak MSBAdvancedDiagnosticsController *ws = self;
	_tick = [NSTimer timerWithTimeInterval:2.0 repeats:YES block:^(NSTimer *t) {
		MSBAdvancedDiagnosticsController *s = ws;
		if (!s) { [t invalidate]; return; }
		[s msb_lease:YES post:NO];
		[s msb_refresh];
	}];
	_tick.tolerance = 0.3;
	[[NSRunLoop mainRunLoop] addTimer:_tick forMode:NSRunLoopCommonModes];   // (also under a resting finger: SpringBoard stops 5 s after the last renewal, and only a post starts it)
	[self msb_refresh];
}
- (void)msb_stop {
	[_tick invalidate]; _tick = nil;
	[_progressTick invalidate]; _progressTick = nil;
	if (_run) _run->cancel = 1;   // (the check stops within a few ms; nothing is saved)
	[self msb_lease:NO post:YES];
}
- (void)msb_askAsid { _asidAskedAt = (double)time(NULL); notify_post(MSBD_ASID_REQ_NOTE); }

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	__weak MSBAdvancedDiagnosticsController *ws = self;
	if (!_bgObs) _bgObs = [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { [ws msb_stop]; }];
	if (!_fgObs) _fgObs = [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
		MSBAdvancedDiagnosticsController *s = ws;
		if (s && s.isViewLoaded && s.view.window) [s msb_start];
	}];
	[self msb_start];
}
- (void)viewWillDisappear:(BOOL)animated {
	[super viewWillDisappear:animated];
	[self msb_stop];
}
- (void)dealloc {
	[_tick invalidate]; [_progressTick invalidate];
	if (_run) _run->cancel = 1;
	if (_bgObs) [[NSNotificationCenter defaultCenter] removeObserver:_bgObs];
	if (_fgObs) [[NSNotificationCenter defaultCenter] removeObserver:_fgObs];
	if (_leaseTok != NOTIFY_TOKEN_INVALID) { notify_set_state(_leaseTok, 0); notify_post(MSBD_DIAG_REQ_NOTE); notify_cancel(_leaseTok); }
}

#pragma mark - rows
static NSString *MSBDiagBytes(uint64_t b) { char s[32]; MSBDTCFormatBytes(b, s, sizeof s); return [NSString stringWithUTF8String:s]; }
static NSString *MSBDiagNum(double v, int decimals) {
	NSNumberFormatter *f = [NSNumberFormatter new];
	f.numberStyle = NSNumberFormatterDecimalStyle; f.minimumFractionDigits = decimals; f.maximumFractionDigits = decimals;
	return [f stringFromNumber:@(v)] ?: @"";
}
- (PSSpecifier *)msb_row:(NSString *)ident name:(NSString *)name value:(NSString *)value {
	PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:name target:self set:NULL get:@selector(msb_value:) detail:Nil cell:PSTitleValueCell edit:Nil];
	[s setProperty:ident forKey:@"id"];
	_values[ident] = value ?: @"";
	return s;
}
- (id)msb_value:(PSSpecifier *)spec { return _values[spec.identifier] ?: @""; }
- (PSSpecifier *)msb_group:(NSString *)ident label:(NSString *)label footer:(NSString *)footer {
	PSSpecifier *g = [PSSpecifier groupSpecifierWithName:label];
	[g setProperty:ident forKey:@"id"];
	if (footer) [g setProperty:footer forKey:@"footerText"];
	return g;
}
- (PSSpecifier *)msb_button:(NSString *)ident name:(NSString *)name action:(SEL)action {
	PSSpecifier *b = [PSSpecifier preferenceSpecifierNamed:name target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
	[b setProperty:ident forKey:@"id"];
	b.buttonAction = action;
	return b;
}

// Everything the page shows, from the two files and Settings' own walk; *shape names the rows (not their values).
- (NSArray *)msb_buildShape:(NSString **)shape {
	NSMutableArray *out = [NSMutableArray array];
	NSMutableString *sh = [NSMutableString string];
	double now = (double)time(NULL);
	// 1. Tweak Resource Breakdown
	[out addObject:[self msb_group:@"ADV_COST_GROUP" label:TX(@"Tweak Resource Breakdown")
	                        footer:TX(@"Measured while this page is open. Each part row is that part's own code and data; memory it uses while running counts in SpringBoard's total. CPU and wakeups are for all of SpringBoard.")]];
	NSDictionary *cost = [NSDictionary dictionaryWithContentsOfFile:@MSBD_DIAG_COST_PATH];
	double t = [cost[@"time"] isKindOfClass:[NSNumber class]] ? [cost[@"time"] doubleValue] : 0;
	BOOL fresh = cost && t >= _openedAt - 1.0 && now - t <= 7.0;   // (this open's numbers, at most 7 s old: SpringBoard writes every 2-5 s)
	if (!fresh) {
		[out addObject:[self msb_row:@"ADV_COST_WAIT" name:TX(@"Waiting for SpringBoard") value:@""]];
		[sh appendString:@"wait;"];
	} else {
		[out addObject:[self msb_row:@"ADV_SB_MEM" name:TX(@"SpringBoard Memory (all of it)") value:MSBDiagBytes([cost[@"footprint"] unsignedLongLongValue])]];
		NSArray *parts = [cost[@"parts"] isKindOfClass:[NSArray class]] ? cost[@"parts"] : @[];
		int n = 0; uint64_t bytes[64]; char names[64][64];
		for (NSDictionary *p in parts) {
			if (n >= 64 || ![p isKindOfClass:[NSDictionary class]] || ![p[@"name"] isKindOfClass:[NSString class]]) continue;
			bytes[n] = [p[@"resident"] unsignedLongLongValue];
			strlcpy(names[n], [p[@"name"] UTF8String] ?: "?", sizeof names[n]); n++;
		}
		uint64_t other = 0;
		int rows = MSBDTCRows(bytes, names, n, 3, &other);
		for (int i = 0; i < rows; i++) {
			NSString *nm = [NSString stringWithUTF8String:names[i]] ?: @"?";
			[out addObject:[self msb_row:[@"ADV_PART_" stringByAppendingString:nm] name:nm value:MSBDiagBytes(bytes[i])]];
			[sh appendFormat:@"p:%@;", nm];
		}
		if (rows < n) { [out addObject:[self msb_row:@"ADV_PART_OTHER" name:[NSString stringWithFormat:TX(@"%d other parts"), n - rows] value:MSBDiagBytes(other)]]; [sh appendFormat:@"o:%d;", n - rows]; }
		MSBDTCPart mine[32]; int m = MSBDTCWalkSelf(mine, 32); uint64_t inSettings = 0;
		for (int i = 0; i < m; i++) inSettings += mine[i].resident;
		[out addObject:[self msb_row:@"ADV_SETTINGS_PARTS" name:TX(@"In Settings (this page's parts)") value:MSBDiagBytes(inSettings)]];
		double cpu = [cost[@"cpu"] doubleValue], wk = [cost[@"wakeups"] doubleValue];
		[out addObject:[self msb_row:@"ADV_SB_CPU" name:TX(@"SpringBoard CPU") value:cpu >= 0 ? [NSString stringWithFormat:@"%@ %%", MSBDiagNum(cpu, cpu < 10 ? 1 : 0)] : TX(@"Measuring…")]];
		[out addObject:[self msb_row:@"ADV_SB_WAKE" name:TX(@"SpringBoard Wakeups") value:wk >= 0 ? [NSString stringWithFormat:TX(@"%@ per second"), MSBDiagNum(wk, 0)] : TX(@"Measuring…")]];
		[sh appendString:@"cost;"];
	}
	// 2. System Address-Space Health (shown by its answer)
	NSDictionary *as = [NSDictionary dictionaryWithContentsOfFile:@MSBD_ASID_PATH];
	double at = [as[@"time"] isKindOfClass:[NSNumber class]] ? [as[@"time"] doubleValue] : 0;
	BOOL answered = as && at >= _asidAskedAt - 2.0;
	int show = MSBDAsidShow(answered, [as[@"status"] intValue], [as[@"leaked"] longValue]);
	BOOL waiting = !answered && now - _asidAskedAt < 5.0;
	if (show != kMSBDAsidShowHidden) {
		[out addObject:[self msb_group:@"ADV_ASID_GROUP" label:TX(@"System Address-Space Health") footer:TX(@"Some jailbreaks slowly use up the system's address spaces until apps stop opening. A restart resets it.")]];
		PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Address Spaces") target:self set:NULL get:NULL detail:Nil cell:PSStaticTextCell edit:Nil];
		[row setProperty:@"ADV_ASID_STATE" forKey:@"id"];
		[row setProperty:[MSBAsidStateCell class] forKey:@"cellClass"];
		[row setProperty:@60 forKey:@"height"];
		long leaked = [as[@"leaked"] longValue];
		int level = show == kMSBDAsidShowState ? MSBDAsidLevel(leaked) : kMSBDAsidUnknown;
		[row setProperty:@(level) forKey:@"msbdAsidLevel"];
		[row setProperty:waiting ? TX(@"Reading…") : TX(@(MSBDAsidLevelName(level))) forKey:@"msbdAsidState"];
		if (level != kMSBDAsidUnknown) [row setProperty:[NSString stringWithFormat:TX(@"%@ leaked since the last restart"), MSBDiagNum((double)leaked, 0)] forKey:@"msbdAsidSub"];
		[out addObject:row];
		[out addObject:[self msb_button:@"ADV_ASID_REFRESH" name:TX(@"Refresh") action:@selector(msb_refreshAsid:)]];
		[sh appendFormat:@"asid:%d:%d:%ld:%d;", show, level, leaked, waiting];
	} else [sh appendString:@"asid:hidden;"];
	// 3. Performance Check
	[out addObject:[self msb_group:@"ADV_PERF_GROUP" label:TX(@"Performance Check") footer:TX(@"Runs only when you tap it.")]];
	NSString *btn = _running ? [NSString stringWithFormat:TX(@"Cancel (%d %%)"), (int)((_run ? _run->progress : 0) * 100)] : TX(@"Run Performance Check");
	[out addObject:[self msb_button:@"ADV_PERF_RUN" name:btn action:@selector(msb_runCheck:)]];
	NSArray *results = [self msb_results];
	NSDictionary *last = results.count ? results[0] : nil, *prev = results.count > 1 ? results[1] : nil;
	if (!last) { [out addObject:[self msb_row:@"ADV_PERF_NONE" name:TX(@"Not run yet") value:@""]]; [sh appendString:@"perf:none;"]; }
	else {
		NSString *(^val)(NSString *, int, NSString *) = ^NSString *(NSString *k, int dec, NSString *unit) {
			double v = [last[k] doubleValue];
			NSString *s = [NSString stringWithFormat:@"%@%@", MSBDiagNum(v, dec), unit];
			return prev[k] ? [NSString stringWithFormat:TX(@"%@  (last %@)"), s, MSBDiagNum([prev[k] doubleValue], dec)] : s;
		};
		[out addObject:[self msb_row:@"ADV_PERF_SINGLE" name:TX(@"Single-Core") value:val(@"single", 0, @"")]];
		[out addObject:[self msb_row:@"ADV_PERF_MULTI" name:TX(@"Multi-Core") value:val(@"multi", 0, @"")]];
		[out addObject:[self msb_row:@"ADV_PERF_COPY" name:TX(@"Memory Copy") value:val(@"copyGBs", 1, TX(@" GB/s"))]];
		[out addObject:[self msb_row:@"ADV_PERF_TIMER" name:TX(@"Timer Accuracy") value:[last[@"lateMedMs"] doubleValue] >= 0 ? val(@"lateMedMs", 2, TX(@" ms late")) : TX(@"Not measured")]];
		[sh appendString:@"perf:rows;"];
	}
	[sh appendFormat:@"run:%d;", _running];
	*shape = sh;
	return out;
}
- (NSArray *)specifiers {
	if (!_specifiers) { NSString *sh = nil; _specifiers = [[self msb_buildShape:&sh] mutableCopy]; _shape = sh; }
	return _specifiers;
}
// The 2 s tick (and after a change): rebuilt when the rows changed, otherwise only the values of the rows on screen.
- (void)msb_refresh {
	NSString *sh = nil;
	NSArray *fresh = [self msb_buildShape:&sh];
	if (![sh isEqualToString:_shape] || !_specifiers) { _specifiers = [fresh mutableCopy]; _shape = sh; [self reloadSpecifiers]; return; }
	for (PSSpecifier *f in fresh) {   // (the button's title: Cancel with the progress while the check runs)
		if (![f.identifier isEqualToString:@"ADV_PERF_RUN"]) continue;
		PSSpecifier *b = [self specifierForID:@"ADV_PERF_RUN"];
		if (b && ![b.name isEqualToString:f.name]) { b.name = f.name; [self reloadSpecifier:b animated:NO]; }
	}
	UITableView *tv = [self respondsToSelector:@selector(table)] ? [self table] : nil;
	for (UITableViewCell *c in tv.visibleCells)
		if ([c isKindOfClass:[PSTableCell class]] && [[(PSTableCell *)c specifier] cellType] == PSTitleValueCell)
			[(PSTableCell *)c refreshCellContentsWithSpecifier:[(PSTableCell *)c specifier]];
}
- (void)msb_refreshAsid:(PSSpecifier *)spec { [self msb_askAsid]; [self msb_refresh]; }

#pragma mark - Performance Check
- (NSArray *)msb_results {
	CFPreferencesAppSynchronize(CFSTR(MSBD_DIAG_DOMAIN));
	id v = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR(MSBD_DIAG_RESULTS_KEY), CFSTR(MSBD_DIAG_DOMAIN)));
	NSMutableArray *out = [NSMutableArray array];
	if ([v isKindOfClass:[NSArray class]]) for (id r in v) if ([r isKindOfClass:[NSDictionary class]]) [out addObject:r];
	return out;
}
- (void)msb_save:(const MSBDPerfResult *)r {
	NSMutableArray *list = [[self msb_results] mutableCopy];
	[list insertObject:@{ @"time": @((double)time(NULL)), @"single": @(r->single), @"multi": @(r->multi), @"cores": @(r->cores), @"copyGBs": @(r->copyGBs),
	                      @"lateMedMs": @(r->lateMedMs), @"lateSpreadMs": @(r->lateSpreadMs), @"tookS": @(r->tookS), @"cut": @(r->cut) } atIndex:0];
	while (list.count > MSBD_DIAG_RESULTS_MAX) [list removeLastObject];
	CFPreferencesSetAppValue(CFSTR(MSBD_DIAG_RESULTS_KEY), (__bridge CFArrayRef)list, CFSTR(MSBD_DIAG_DOMAIN));
	CFPreferencesAppSynchronize(CFSTR(MSBD_DIAG_DOMAIN));
}
- (void)msb_runCheck:(PSSpecifier *)spec {
	if (_running) { if (_run) _run->cancel = 1; return; }   // (Cancel)
	MSBDPerfRun *run = calloc(1, sizeof *run);
	if (!run) return;
	_run = run; _running = YES;
	__weak MSBAdvancedDiagnosticsController *ws = self;
	_progressTick = [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *t) { [ws msb_refresh]; }];
	[self msb_refresh];
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		MSBDPerfResult r;
		int ok = MSBDPerfCheck(run, &r);
		dispatch_async(dispatch_get_main_queue(), ^{
			MSBAdvancedDiagnosticsController *s = ws;
			if (s && s->_run == run) {
				[s->_progressTick invalidate]; s->_progressTick = nil;
				s->_run = NULL; s->_running = NO;
				if (ok) [s msb_save:&r];   // (cancelled: nothing saved)
				[s msb_refresh];
			}
			free(run);
		});
	});
}
@end
