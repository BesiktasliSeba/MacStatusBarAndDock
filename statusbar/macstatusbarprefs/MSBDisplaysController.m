// MSBDisplaysController.m -- Settings > Displays (1.9.5): the iPad and its displays as a picture, the settings of the one tapped there, the displays
// remembered. Its row is in Settings' list while a display is connected (common/DisplayPresent.h); an old link opens it any time.
// What it shows of a display is what SpringBoard wrote (Settings has no screens): the displays domain (common/DisplayRowStore.h), and on iPadOS 15 the
// extended desktop's own keys (statusbar/Ext15Desktop.m). The per-display rows are the Display Settings window's (common/DisplayRows.h, one table, one
// writer); which group they are in here, the picture's places and the words are common/DisplaysPage.h's (tools/test-displayspage.sh).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <notify.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>
#import "MSBDisplaysCells.h"
#import "MSBSettingsStack.h"
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#import "../../common/LineSwitch.h"
#pragma clang diagnostic pop
#import "../../common/OwnPageState.h"
#import "../../common/DisplayRowStore.h"
#import "../../common/DisplayPresent.h"
#include "../../common/DisplaysPage.h"
#include "../../common/Ext15Engine.h"
#include "../../common/TVRotation.h"
#if MSBD_EXT15
#include "../../common/TVDesktopScale.h"
#endif
#define kMSBDispMSB @"com.besiktasliseba.macstatusbar"
#if MSBD_TV_TURN || (MSBD_EXT15 && MSBD_TV_ROTATION)
static NSArray *MSBDispTurns(void) { return @[@{ @"value": @0, @"title": TX(@"Standard") }, @{ @"value": @1, @"title": @"90\u00b0" }, @{ @"value": @2, @"title": @"180\u00b0" }, @{ @"value": @3, @"title": @"270\u00b0" }]; }
#endif
// An extended display that stands turned, iPadOS 16 to 18 (statusbar/TVTurn.h): while SpringBoard's question stands the turn on trial, then the kept one.
static int MSBDispExtTurn(NSDictionary *all, NSString *display) {
#if MSBD_TV_TURN
	id kept = all[[NSString stringWithFormat:@"%@/disp/%s", display, MSBD_TV_TURN_KEY]], try = all[[NSString stringWithFormat:@"%@/disp/%s", display, MSBD_TV_TURN_TRY_KEY]];
	BOOL trying = [try isKindOfClass:[NSDictionary class]] && [try[@"turn"] isKindOfClass:[NSNumber class]] && [try[@"at"] isKindOfClass:[NSNumber class]];
	return MSBDTVTurnShown([kept isKindOfClass:[NSNumber class]] ? MSBDTVTurnOf([kept longValue]) : 0, trying, trying ? MSBDTVTurnOf([try[@"turn"] longValue]) : 0, trying ? (double)time(NULL) - [try[@"at"] doubleValue] : 0);
#else
	return 0;
#endif
}
static NSString *const kMSBDispIPad = @"ipad";       // (the picture's own keys; a display's key is never one of them, DisplayPrefs.h MSBDDispKeyValid)
static NSString *const kMSBDispPlain = @"display";   // (a display is there and nothing is written of it: Display Settings off)

static int MSBDispOS(void) { return (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion; }
static id MSBDispValue(NSString *key) {
	CFPreferencesAppSynchronize((__bridge CFStringRef)kMSBDispMSB);
	return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)kMSBDispMSB));
}
static void MSBDispSetValue(NSString *key, id v) {
	CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)v, (__bridge CFStringRef)kMSBDispMSB);
	CFPreferencesAppSynchronize((__bridge CFStringRef)kMSBDispMSB);
	notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
}
// The per-display rows' conditions, as SpringBoard reads them for its window (statusbar/DisplaySettings.h DMDispCtxFor).
static MSBDDispCtx MSBDispCtxFor(NSDictionary *all, NSDictionary *info) {
	MSBDOwnPages own = MSBDOwnPagesNow();
	MSBDDispCtx c;
	c.osMajor = MSBDispOS();
	c.extended = c.osMajor >= 16 && [info[@"desktop"] isKindOfClass:[NSNumber class]] && [info[@"desktop"] boolValue];
	c.ourBar = own.barLine && !own.stockBar;
	c.ourDock = MSBDDispStoreOurDock(own.dockLine);   // (its line on and its own switch on: as SpringBoard's window reads it, DisplayRowStore.h)
	c.smEngine = own.stageManagerEngine;
	c.deskEngine = MSBDDispDeskEngine(c.osMajor, c.smEngine, own.engineWorks && own.zetsuEngine);
	c.finder = own.finder;
	c.scales = (int)MSBDDispStoreScaleChoices(all, info, NULL).count;   // (Resolution: a choice only where iPadOS lists 2+)
	c.release = MSBD_DISP_RELEASE;
	return c;
}
// ---- iPadOS 15: the extended desktop ----
static BOOL MSBDispExtendOn(void) { id v = MSBDispValue(@"extendDisplay15"); return [v respondsToSelector:@selector(boolValue)] && [v boolValue]; }
// It needs the Aerial or Zetsu window engine. SpringBoard says which engine is active (common/Ext15Engine.h); with another one the rows are greyed and the
// footer says why. SpringBoard itself never runs the desktop then, whatever the stored value is.
static BOOL MSBDispNeedsEngine(void) {
	int tok = 0; uint64_t st = 0; BOOL needs = NO;
	if (notify_register_check(MSBD_EXT15_ENGINE_WORD, &tok) != NOTIFY_STATUS_OK) return NO;
	if (notify_get_state(tok, &st) == NOTIFY_STATUS_OK) needs = MSBDExt15SwitchDisabled(st);
	notify_cancel(tok);
	return needs;
}
#if MSBD_EXT15
static NSDictionary *MSBDispDict(NSString *key) { id v = MSBDispValue(key); return [v isKindOfClass:[NSDictionary class]] ? v : nil; }
static double MSBDispNum(NSDictionary *d, NSString *k) { id v = d[k]; return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : 0; }
#if MSBD_TV_MODES
// What the display offers at its size and has now (Ext15Desktop.m XModeSay), of the display the desktop is on.
static NSDictionary *MSBDispModes(void) {
	NSDictionary *m = MSBDispDict(@MSBD_TV_MODES_KEY), *d = MSBDispDict(@MSBD_TV_DISPLAY_KEY);
	return m[@"id"] && [m[@"id"] isEqual:d[@"id"]] ? m : nil;
}
#endif
static void MSBDispAsk(int what) {   // (common/Ext15Engine.h: SpringBoard does it, and asks on the iPad whether to keep it)
	int tok = 0;
	if (notify_register_check(MSBD_EXT15_RES_ASK, &tok) != NOTIFY_STATUS_OK) return;
	notify_set_state(tok, MSBDExt15AskWord(what, (unsigned long long)time(NULL)));
	notify_post(MSBD_EXT15_RES_ASK);
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ notify_cancel(tok); });
}
// Sharpest or 1080p: the choice that was kept, else the size the desktop has now.
static BOOL MSBDispIs1080(void) {
	id v = MSBDispValue(@"ext15Resolution");
	if ([v isKindOfClass:[NSString class]]) return [v isEqualToString:@"1080"];
	NSDictionary *d = MSBDispDict(@MSBD_TV_DISPLAY_KEY);
	double w = MSBDTVLong(MSBDispNum(d, @"w"), MSBDispNum(d, @"h"));
	return w > 0 && w <= 1920;
}
#endif

static PSSpecifier *MSBDispGroup(NSString *ident, NSString *name, NSString *footer) {
	PSSpecifier *g = [PSSpecifier groupSpecifierWithID:ident];
	if (name) g.name = name;
	if (footer.length) [g setProperty:footer forKey:@"footerText"];
	return g;
}
static PSSpecifier *MSBDispRow(id target, NSString *ident, NSString *title, PSCellType cell, SEL set, SEL get) {
	PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:title target:target set:set get:get detail:Nil cell:cell edit:Nil];
	[s setProperty:ident forKey:@"id"];
	return s;
}
static PSSpecifier *MSBDispCustom(PSSpecifier *s, Class cell, CGFloat height) {
	[s setProperty:cell forKey:@"cellClass"];
	if (height > 0) [s setProperty:@(height) forKey:@"height"];
	return s;
}
static NSString *MSBDispDay(NSDictionary *info) { return MSBDDispStoreDay(info[@"lastSeen"], [NSDate date], [NSLocale currentLocale]); }   // (when a display was last connected, "12 December"; nil: not known)
// The iPad's shape as it stands, by what SpringBoard says (the Mac pointer's word: 1 and 2 upright, 3 and 4 on its side): the screen as Settings sees
// it can be turned the other way in a Stage Manager window (iPadOS 16.6).
static double MSBDispPadAspect(void) {
	static int token = 0;
	if (!token && notify_register_check("com.besiktasliseba.macpointer.orient", &token) != NOTIFY_STATUS_OK) token = 0;
	uint64_t o = 0;
	if (token) notify_get_state(token, &o);
	CGSize s = [UIScreen mainScreen].bounds.size;
	double l = MAX(s.width, s.height), k = MIN(s.width, s.height);
	if (!(k > 0)) return 4.0 / 3;
	return (o >= 1 && o <= 4 ? o <= 2 : s.height >= s.width) ? k / l : l / k;
}
// Apple's own page, Settings > Display & Brightness.
static Class MSBDispApplePage(void) {
	Class c = NSClassFromString(@"DBSSettingsController");
	if (!c && [[NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/Settings/DisplayAndBrightnessSettings.framework"] load]) c = NSClassFromString(@"DBSSettingsController");
	return [c isSubclassOfClass:[PSViewController class]] ? c : Nil;
}
static NSString *MSBDispTimes(NSString *mode) { return [mode stringByReplacingOccurrencesOfString:@" x " withString:@" \u00d7 "]; }
static NSString *MSBDispWhich(NSDictionary *all, NSString *display) { return MSBDispTimes(MSBDDispStoreWhich(all, display)); }   // (its name in a question or on a button)
// The row to give a display a name of the user's own, typed in place (the cell writes it through msb_setName:specifier:).
static PSSpecifier *MSBDispNameRow(id target, NSDictionary *all, NSString *display) {
	PSSpecifier *s = MSBDispCustom(MSBDispRow(target, @"DISPLAY_NAME", TX(@"Name"), PSTitleValueCell, @selector(msb_setName:specifier:), @selector(msb_name:)), [MSBDisplaysNameCell class], 0);
	[s setProperty:display forKey:@"msbdDisplay"];
	[s setProperty:MSBDDispStoreOwnName(MSBDDispStoreInfo(all, display)) forKey:kMSBDispOwnName];
	return s;
}
static NSString *MSBDispNameOf(NSString *display) { NSDictionary *all = MSBDDispStoreAll(); return MSBDDispStoreGivenName(all, display) ?: MSBDDispStoreOwnName(MSBDDispStoreInfo(all, display)); }
// (a name being typed: the list is not built again under the keyboard; the cell says when it is done)
static BOOL MSBDispTyping(PSListController *c) {
	for (UITableViewCell *x in [c respondsToSelector:@selector(table)] ? [c table].visibleCells : @[]) if ([x isKindOfClass:[MSBDisplaysNameCell class]] && ((MSBDisplaysNameCell *)x).msb_typing) return YES;
	return NO;
}

#if MSBD_EXT15
// ---- Advanced: the display's own resolution (the Display menu's two rows) ----
// SpringBoard sets it and asks on the iPad whether to keep it (statusbar/Ext15Desktop.m): this page only says what was asked for, and follows.
@interface MSBDisplaysAdvancedController : PSListController
@end
@implementation MSBDisplaysAdvancedController { int _token; }
- (void)viewDidLoad {
	[super viewDidLoad];
	__weak MSBDisplaysAdvancedController *weakSelf = self;
	notify_register_dispatch(MSBD_EXT15_RES_CHANGED, &_token, dispatch_get_main_queue(), ^(int t) { MSBDisplaysAdvancedController *me = weakSelf; if (me) { me->_specifiers = nil; [me reloadSpecifiers]; } });
}
- (void)dealloc { if (_token) notify_cancel(_token); }
- (NSArray *)specifiers {
	if (_specifiers) return _specifiers;
	self.title = TX(@"Advanced");
	PSSpecifier *g = MSBDispGroup(@"RESOLUTION_15_GROUP", TX(@"Resolution of the Display"), TX(@MSBD_PAGE_TEXT_ADVANCED));
	PSSpecifier *full = MSBDispRow(self, @"RESOLUTION_15_FULL", TX(@"Sharpest (Full Resolution)"), PSListItemCell, NULL, NULL);
	PSSpecifier *hd = MSBDispRow(self, @"RESOLUTION_15_1080", TX(@"1080p (Smoother Video)"), PSListItemCell, NULL, NULL);
	[g setProperty:@YES forKey:@"isRadioGroup"];
	[g setProperty:MSBDispIs1080() ? hd : full forKey:@"radioGroupCheckedSpecifier"];
	NSMutableArray *specs = [NSMutableArray arrayWithObjects:g, full, hd, nil];
	_specifiers = specs;
	return _specifiers;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
	PSSpecifier *s = [self specifierAtIndexPath:ip];
	[super tableView:t didSelectRowAtIndexPath:ip];
	[t deselectRowAtIndexPath:ip animated:YES];
	int want = [s.identifier isEqualToString:@"RESOLUTION_15_1080"] ? kMSBDExt15Res1080 : [s.identifier isEqualToString:@"RESOLUTION_15_FULL"] ? kMSBDExt15ResFull : 0;
	if (want) MSBDispAsk(want);
}
@end
#endif

// ---- a remembered display that is not connected ----
@interface MSBDisplayRememberedController : PSListController
- (void)msb_follow;
@end
@implementation MSBDisplayRememberedController {
	NSString *_display;
	int _token;
}
- (void)viewDidLoad {
	[super viewDidLoad];
	__weak MSBDisplayRememberedController *weakSelf = self;
	notify_register_dispatch(MSBD_DISP_NOTIFY, &_token, dispatch_get_main_queue(), ^(int t) { [weakSelf msb_follow]; });
}
- (void)dealloc { if (_token) notify_cancel(_token); }
- (void)viewWillDisappear:(BOOL)animated { [self.view endEditing:YES]; [super viewWillDisappear:animated]; }   // (leaving saves a name being typed)
- (void)msb_follow { if (!MSBDispTyping(self)) { _specifiers = nil; [self reloadSpecifiers]; } }
- (id)msb_name:(PSSpecifier *)s { return MSBDispNameOf([s propertyForKey:@"msbdDisplay"]); }
- (void)msb_setName:(id)value specifier:(PSSpecifier *)s { MSBDDispStoreRename([s propertyForKey:@"msbdDisplay"], value); dispatch_async(dispatch_get_main_queue(), ^{ [self msb_follow]; }); }   // (later: the list can be what ends the typing)
- (NSArray *)specifiers {
	if (_specifiers) return _specifiers;
	_display = [[self.specifier propertyForKey:@"msbdDisplay"] copy];
	NSDictionary *all = MSBDDispStoreAll(), *info = MSBDDispStoreInfo(all, _display);
	BOOL connected = [MSBDDispStoreConnected(all) containsObject:_display ?: @""];
	self.title = MSBDDispStoreName(all, _display);
	NSMutableArray *specs = [NSMutableArray array];
	[specs addObject:MSBDispGroup(@"ABOUT_DISPLAY", nil, nil)];
	if (info) [specs addObject:MSBDispNameRow(self, all, _display)];
	void (^line)(NSString *, NSString *, NSString *) = ^(NSString *ident, NSString *title, NSString *value) {
		if (!value.length) return;
		PSSpecifier *s = MSBDispRow(self, ident, title, PSTitleValueCell, NULL, @selector(msb_line:));
		[s setProperty:value forKey:@"msbLine"];
		[specs addObject:s];
	};
	line(@"DISPLAY_SIZE", TX(@"Size"), MSBDDispStoreSize(_display));
	line(@"DISPLAY_MODE", TX(@"Resolution"), MSBDispTimes(MSBDDispStoreMode(info)));
	NSString *day = MSBDispDay(info);
	if (connected) line(@"DISPLAY_SEEN", TX(@"Status"), TX(@MSBD_DISP_TEXT_CONNECTED));
	else if (day) line(@"DISPLAY_SEEN", TX(@"Last Connected"), day);
	NSArray<NSString *> *twins = connected ? @[] : MSBDDispStoreTwins(all, _display);   // (one TV that answers in two ways: only the user knows)
	if (twins.count) [specs addObject:MSBDispGroup(@"SAME_DISPLAY_GROUP", nil, nil)];
	for (NSString *t in twins) {
		PSSpecifier *s = MSBDispRow(self, [@"SAME_DISPLAY_" stringByAppendingString:t], [NSString stringWithFormat:TX(@"Same Display as %@\u2026"), MSBDispWhich(all, t)], PSButtonCell, NULL, NULL);
		s.buttonAction = @selector(msb_same:);
		[s setProperty:t forKey:@"msbdDisplay"];
		[specs addObject:s];
	}
	[specs addObject:MSBDispGroup(@"FORGET_GROUP", nil, connected ? nil : TX(@MSBD_DISP_TEXT_FORGET_ASK))];
	PSSpecifier *forget = MSBDispRow(self, @"FORGET", TX(@MSBD_DISP_TEXT_FORGET), PSButtonCell, NULL, NULL);
	forget.buttonAction = @selector(msb_forget:);
	[forget setProperty:@(!connected) forKey:@"enabled"];
	[forget setProperty:@YES forKey:@"isDestructive"];
	[specs addObject:forget];
	_specifiers = specs;
	return _specifiers;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
	UITableViewCell *c = [super tableView:t cellForRowAtIndexPath:ip];
	if ([[self specifierAtIndexPath:ip].identifier isEqualToString:@"FORGET"]) c.textLabel.textColor = [[[self specifierAtIndexPath:ip] propertyForKey:@"enabled"] boolValue] ? [UIColor systemRedColor] : [UIColor tertiaryLabelColor];
	return c;
}
- (id)msb_line:(PSSpecifier *)s { return [s propertyForKey:@"msbLine"]; }
- (void)msb_leave {
	UINavigationController *nav = self.navigationController;
	if (nav && nav.topViewController == MSBSSEntryOf(self, nav)) [nav popViewControllerAnimated:YES];
}
- (void)msb_same:(PSSpecifier *)spec {   // (asked first: where both have a setting, one of the two goes)
	NSString *d = _display, *t = [spec propertyForKey:@"msbdDisplay"];
	UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:TX(@"Same Display as %@?"), MSBDispWhich(MSBDDispStoreAll(), t)] message:TX(@MSBD_DISP_TEXT_SAME_ASK) preferredStyle:UIAlertControllerStyleAlert];
	[a addAction:[UIAlertAction actionWithTitle:TX(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[a addAction:[UIAlertAction actionWithTitle:TX(@"Same Display") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { if (![MSBDDispStoreJoin(d, t) ?: d isEqualToString:d]) [self msb_leave]; }]];
	[self presentViewController:a animated:YES completion:nil];
}
- (void)msb_forget:(PSSpecifier *)spec {   // (asked first; its settings go with it)
	NSString *d = _display;
	UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:TX(@"Forget %@?"), MSBDispWhich(MSBDDispStoreAll(), d)] message:TX(@MSBD_DISP_TEXT_FORGET_ASK) preferredStyle:UIAlertControllerStyleAlert];
	[a addAction:[UIAlertAction actionWithTitle:TX(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[a addAction:[UIAlertAction actionWithTitle:TX(@MSBD_DISP_TEXT_FORGET) style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
		MSBDDispStoreForget(d);
		[self msb_leave];
	}]];
	[self presentViewController:a animated:YES completion:nil];
}
@end

// ---- the page ----
@interface MSBDisplaysController : PSListController <MSBDisplaysPictureTarget>
@end
@implementation MSBDisplaysController {
	int _tokens[7];
	NSString *_chosen;       // the display tapped in the picture (kMSBDispIPad: the iPad)
	NSArray<NSString *> *_last;   // the displays shown while one was connected (kept over a short break: an input or mode change)
	BOOL _seenThere;         // a display was connected while the page was open: with the last one gone it closes
	BOOL _closing;           // (on its way off the stack)
	NSString *_drawn;        // what the list shows, as text: built again only when that changes
}
- (void)viewDidLoad {
	[super viewDidLoad];
	const char *names[7] = { MSBD_DISP_NOTIFY, "com.besiktasliseba.macstatusbar/prefsChanged", "com.besiktasliseba.dockmagnification/prefsChanged", MSBD_DISPLAY_CHANGED, MSBD_EXT15_ENGINE_WORD, MSBD_EXT15_RES_CHANGED, "com.besiktasliseba.macpointer.changed" };
	__weak MSBDisplaysController *weakSelf = self;
	for (int i = 0; i < 7; i++) notify_register_dispatch(names[i], &_tokens[i], dispatch_get_main_queue(), ^(int t) { [weakSelf msb_follow]; });
}
- (void)dealloc { for (int i = 0; i < 7; i++) if (_tokens[i]) notify_cancel(_tokens[i]); }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; _closing = NO; [self msb_follow]; }
- (void)viewWillDisappear:(BOOL)animated { [self.view endEditing:YES]; [super viewWillDisappear:animated]; }   // (leaving saves a name being typed)
- (id)msb_name:(PSSpecifier *)s { return MSBDispNameOf([s propertyForKey:@"msbdDisplay"]); }
- (void)msb_setName:(id)value specifier:(PSSpecifier *)s { MSBDDispStoreRename([s propertyForKey:@"msbdDisplay"], value); dispatch_async(dispatch_get_main_queue(), ^{ [self msb_follow]; }); }   // (later: the list can be what ends the typing)
- (BOOL)msb_seenThere { return _seenThere; }   // (asked by Settings' list, StatusBarSettingsRow.x DisplaysPageBack: the page alone in its column on 15 to 17)
// Live: a display that came or went, a change from the display's own window, the Display menu or the iPad's settings. The last display gone closes the
// page, with whatever is open above it.
- (void)msb_follow {
	if (MSBDDisplayThere()) _seenThere = YES;
	if (_closing) return;   // (it slides away as it was)
	if (MSBDDisplayPageCloses(_seenThere, MSBDDisplayWord())) {
		UINavigationController *nav = self.navigationController;
		UIViewController *entry = nav ? MSBSSEntryOf(self, nav) : nil;
		NSUInteger at = entry ? [nav.viewControllers indexOfObjectIdenticalTo:entry] : NSNotFound;
		if (at != NSNotFound && at > 0) {
			if ([nav.presentedViewController isKindOfClass:[UIAlertController class]]) [nav dismissViewControllerAnimated:NO completion:nil];   // (a question of this page's)
			_closing = YES;
			[nav popToViewController:nav.viewControllers[at - 1] animated:YES];
			return;
		}
	}
	for (UITableViewCell *c in [self respondsToSelector:@selector(table)] ? [self table].visibleCells : @[])   // (a finger on the picture or on a slider: that change's own note comes)
		if (([c isKindOfClass:[MSBDisplaysPictureCell class]] && ((MSBDisplaysPictureCell *)c).msb_dragging) || ([c isKindOfClass:[MSBDisplaysSliderCell class]] && ((MSBDisplaysSliderCell *)c).msb_dragging)) return;
	if (MSBDispTyping(self)) return;
	NSString *was = _drawn;
	[self msb_rows];   // (says anew what is to be drawn)
	if (_specifiers && [was isEqualToString:_drawn]) { for (PSSpecifier *s in _specifiers) if (s.cellType != PSGroupCell && s.cellType != PSButtonCell) [self msb_refresh:s]; return; }
	[self msb_show];
}
// The same rows with other values: each cell takes its own, nothing moves.
- (void)msb_refresh:(PSSpecifier *)s {
	PSTableCell *c = (PSTableCell *)[s propertyForKey:@"cellObject"];
	if ([c isKindOfClass:[PSTableCell class]] && c.window && c.specifier == s) [c refreshCellContentsWithSpecifier:s];
}
// The rows built again: the page stays where it is.
- (void)msb_show {
	UITableView *t = [self respondsToSelector:@selector(table)] ? [self table] : nil;
	CGPoint at = t.contentOffset;
	_specifiers = nil;
	[self reloadSpecifiers];
	if (!t.window) return;
	[t layoutIfNeeded];
	CGFloat top = -t.adjustedContentInset.top, end = MAX(top, t.contentSize.height + t.adjustedContentInset.bottom - t.bounds.size.height);
	t.contentOffset = CGPointMake(at.x, MIN(MAX(at.y, top), end));
}
- (NSArray *)specifiers {
	if (!_specifiers) { self.title = TX(@"Displays"); _specifiers = [[self msb_rows] mutableCopy]; }
	return _specifiers;
}
// The displays connected now. A display that is there and of which nothing is written: one plain display.
- (NSArray<NSString *> *)msb_connected:(NSDictionary *)all {
	if (!MSBDDisplayThere()) { _last = nil; return @[]; }
	_seenThere = YES;
	NSArray *now = MSBDDispStoreConnected(all);
	if (now.count) _last = now;
	return now.count ? now : _last.count ? _last : @[kMSBDispPlain];
}
- (NSDictionary *)msb_iPadPicture:(BOOL)bar {
	return @{ @"key": kMSBDispIPad, @"name": @"iPad", @"sub": TX(@"Built-in Display"), @"aspect": @(MSBDispPadAspect()), @"extended": @(bar), @"picture": @YES };
}
- (BOOL)msb_extended:(NSDictionary *)info { return MSBDispOS() < 16 ? MSBDispExtendOn() && !MSBDispNeedsEngine() : [info[@"desktop"] isKindOfClass:[NSNumber class]] && [info[@"desktop"] boolValue]; }
- (double)msb_aspect:(NSDictionary *)info {
	NSArray *wh = [info[@"px"] isKindOfClass:[NSString class]] ? [info[@"px"] componentsSeparatedByString:@"x"] : nil;
	double w = wh.count == 2 ? [wh[0] doubleValue] : 0, h = wh.count == 2 ? [wh[1] doubleValue] : 0;
#if MSBD_EXT15
	if (MSBDispOS() < 16 && !(w > 0 && h > 0)) { NSDictionary *d = MSBDispDict(@MSBD_TV_DISPLAY_KEY); w = MSBDispNum(d, @"w"); h = MSBDispNum(d, @"h"); }
#endif
	return w > 0 && h > 0 ? MIN(MAX(w / h, 0.4), 4) : 16.0 / 9;
}

// ---- its rows ----
- (NSArray *)msb_rows {
	NSDictionary *all = MSBDDispStoreAll();
	NSArray<NSString *> *connected = [self msb_connected:all], *remembered = MSBDDispStoreRemembered(all);
	BOOL layerOn = MSBDDispStoreLayerOn(all), os15 = MSBDispOS() < 16;
	if (![_chosen isEqualToString:kMSBDispIPad] && ![connected containsObject:_chosen ?: @""]) _chosen = connected.firstObject;
	NSString *shown = connected.count ? _chosen : kMSBDispIPad;
	BOOL onDisplay = ![shown isEqualToString:kMSBDispIPad];
	NSDictionary *info = onDisplay ? MSBDDispStoreInfo(all, shown) : nil;
	NSMutableArray *specs = [NSMutableArray array];

	// the picture
	MSBDOwnPages own = MSBDOwnPagesNow();
	NSMutableArray *pics = [NSMutableArray arrayWithObject:[self msb_iPadPicture:own.barLine && !own.stockBar]];
	for (NSString *d in connected) {
		NSDictionary *i = MSBDDispStoreInfo(all, d);
		BOOL ext = [self msb_extended:i];
		double aspect = [self msb_aspect:i];
		if (ext && !os15 && layerOn && MSBDTVUpright(MSBDispExtTurn(all, d))) aspect = 1 / aspect;   // (it stands upright)
		NSString *inches = MSBDDispStoreSize(d), *does = ext ? TX(@"Extended Display") : !os15 && !i ? TX(@MSBD_DISP_TEXT_CONNECTED) : TX(@"Mirroring the iPad");
		[pics addObject:@{ @"key": d, @"name": MSBDDispStoreName(all, d), @"sub": inches ? [NSString stringWithFormat:@"%@, %@", inches, does] : does, @"aspect": @(aspect), @"extended": @(ext), @"picture": @(os15 || !ext) }];
	}
	BOOL extended15 = os15 && MSBDispExtendOn() && !MSBDispNeedsEngine();
	id side = os15 ? MSBDispValue(@MSBD_TV_SIDE_KEY) : nil;
	int sideNow = os15 && extended15 ? ([side isKindOfClass:[NSNumber class]] ? [side intValue] & 3 : MSBDCrossAbove) : MSBDCrossRight;   // (never set on 15: above, as SpringBoard reads it)
	BOOL drag = extended15 && connected.count == 1;
	[specs addObject:MSBDispGroup(@"DISPLAYS_PICTURE_GROUP", nil, !onDisplay ? TX(@MSBD_PAGE_TEXT_IPAD) : drag ? TX(@MSBD_PAGE_TEXT_DRAG) : os15 ? nil : TX(@MSBD_PAGE_TEXT_TAP))];
	PSSpecifier *pic = MSBDispCustom(MSBDispRow(self, os15 ? @"EXTEND_ARRANGEMENT_15" : @"DISPLAYS_PICTURE", nil, PSTitleValueCell, NULL, NULL), [MSBDisplaysPictureCell class], 276);
	[pic setProperty:pics forKey:kMSBDispDisplays];
	[pic setProperty:shown forKey:kMSBDispChosen];
	[pic setProperty:@(sideNow) forKey:kMSBDispSide];
	[pic setProperty:@(drag) forKey:kMSBDispDrag];
	[specs addObject:pic];
	if ((!onDisplay || !os15) && MSBDispApplePage()) {   // (iPadOS's own page: the iPad's brightness; from 16 the arrangement and mirroring of a display)
		PSSpecifier *s = MSBDispRow(self, @"DISPLAY_AND_BRIGHTNESS", onDisplay ? TX(@"Arrangement and Mirroring") : TX(@"Display & Brightness"), PSLinkCell, NULL, NULL);
		s.detailControllerClass = MSBDispApplePage();   // (without one Settings draws the row grey; it opens below, didSelectRow)
		[specs addObject:s];
	}

	// the display's settings
	if (!connected.count) {
		[specs addObject:MSBDispGroup(@"EXTERNAL_DISPLAY_GROUP", TX(@"External Display"), nil)];
		[specs addObject:MSBDispRow(self, @"DISPLAY_CONNECT", TX(@MSBD_PAGE_TEXT_CONNECT), PSTitleValueCell, NULL, NULL)];
#if MSBD_EXT15
		if (os15) [specs addObject:[self msb_useAs:TX(@"When a Display Is Connected") extend:TX(@"Extend") mirror:TX(@"Mirror the iPad")]];
#endif
	} else if (onDisplay && os15) {
#if MSBD_EXT15
		[specs addObjectsFromArray:[self msb_rows15:shown all:all]];
#endif
	} else if (onDisplay && layerOn) [specs addObjectsFromArray:[self msb_rows16:shown all:all info:info]];

	// the displays remembered
	if (remembered.count) {
		[specs addObject:MSBDispGroup(@"REMEMBERED_GROUP", TX(@"Remembered Displays"), TX(@MSBD_PAGE_TEXT_KEPT))];
		for (NSString *d in remembered) {
			BOOL there = [connected containsObject:d];
			NSString *told = nil, *name = MSBDDispStoreTold(all, d, &told), *day = there ? nil : MSBDispDay(MSBDDispStoreInfo(all, d));
			NSString *when = there ? TX(@MSBD_DISP_TEXT_CONNECTED) : day ? [TX(@"Last connected ") stringByAppendingString:day] : TX(@MSBD_DISP_TEXT_NOT_CONNECTED);
			PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:name target:self set:NULL get:@selector(msb_line:) detail:there ? Nil : [MSBDisplayRememberedController class] cell:there ? PSTitleValueCell : PSLinkListCell edit:Nil];
			[s setProperty:[@"DISPLAY_" stringByAppendingString:d] forKey:@"id"];
			[s setProperty:d forKey:@"msbdDisplay"];
			[s setProperty:told ? [NSString stringWithFormat:@"%@\n%@", MSBDispTimes(told), when] : when forKey:@"msbLine"];   // (under its name: which one it is, and when it was here)
			MSBDispCustom(s, [MSBDisplaysListedCell class], [MSBDisplaysListedCell msb_heightForLines:told ? 2 : 1]);
			[specs addObject:s];
		}
	}
	// the two switches of the displays domain (the crash guard's targets: a step that set one off is switched back on here). iPadOS 15 has no per-display
	// rows, so there they show only while Display Settings is off
	if (!os15 || !layerOn) {
		[specs addObject:MSBDispGroup(@"DISPLAY_SETTINGS_GROUP", nil, layerOn ? nil : TX(@MSBD_PAGE_TEXT_SWITCH))];
		PSSpecifier *master = MSBDispRow(self, @"DISPLAY_SETTINGS", TX(@MSBD_DISP_TEXT_SWITCH), PSSwitchCell, @selector(msb_setDisplaySwitch:specifier:), @selector(msb_displaySwitch:));
		[master setProperty:@MSBD_DISP_MASTER_KEY forKey:@"msbdSwitch"];
		[specs addObject:master];
		if (MSBDDispStoreScaleSwitchShown(all)) {
			PSSpecifier *scale = MSBDispRow(self, @"DISPLAY_MORE_SPACE", TX(@MSBD_DISP_TEXT_SCALE_SWITCH), PSSwitchCell, @selector(msb_setDisplaySwitch:specifier:), @selector(msb_displaySwitch:));
			[scale setProperty:@MSBD_DISP_SCALE_SWITCH_KEY forKey:@"msbdSwitch"];
			[scale setProperty:@(layerOn) forKey:@"enabled"];
			[specs addObject:scale];
		}
	}
	// what is drawn, as text (values too: a row whose value alone changed is refreshed in place by msb_follow, so only the shape counts here)
	NSMutableString *sig = [NSMutableString string];
	for (PSSpecifier *s in specs) [sig appendFormat:@"%@|%@|%@|%@|%@|%lu\n", s.identifier, s.name, [s propertyForKey:@"enabled"], [s propertyForKey:@"footerText"], [s propertyForKey:@"msbLine"], (unsigned long)[[s propertyForKey:kMSBDispOptions] hash]];
	for (NSDictionary *p in pics) [sig appendFormat:@"%@ %@ %@ %@\n", p[@"key"], p[@"name"], p[@"sub"], p[@"aspect"]];
	[sig appendFormat:@"%@ %d %d", shown, sideNow, drag];
	_drawn = sig;
	return specs;
}
- (PSSpecifier *)msb_switchIn:(NSString *)ident title:(NSString *)title key:(NSString *)key on:(BOOL)def {
	PSSpecifier *s = MSBDispRow(self, ident, title, PSSwitchCell, @selector(msb_setSwitch:specifier:), @selector(msb_switch:));
	[s setProperty:key forKey:@"key"]; [s setProperty:@(def) forKey:@"default"];
	return s;
}
- (id)msb_switch:(PSSpecifier *)s { id v = MSBDispValue([s propertyForKey:@"key"]); return [v respondsToSelector:@selector(boolValue)] ? @([v boolValue]) : [s propertyForKey:@"default"]; }
- (void)msb_setSwitch:(id)value specifier:(PSSpecifier *)s {
	NSString *key = [s propertyForKey:@"key"];
	BOOL was = [[self msb_switch:s] boolValue], on = [value boolValue];
	MSBDNoteSwitch(kMSBDispMSB, key, [s propertyForKey:@"msbNote"] ?: TXENGLISH(s, s.name), was, on);
	MSBDispSetValue(key, on ? @YES : @NO);
}
#if MSBD_EXT15
// iPadOS 15: a display mirrors the iPad, or it is the extended desktop.
- (PSSpecifier *)msb_useAs:(NSString *)title extend:(NSString *)extend mirror:(NSString *)mirror {
	PSSpecifier *s = MSBDispCustom(MSBDispRow(self, @"EXTEND_DISPLAY_15", title, PSTitleValueCell, @selector(msb_setSwitch:specifier:), @selector(msb_switch:)), [MSBDisplaysMenuCell class], 0);
	[s setProperty:@"extendDisplay15" forKey:@"key"]; [s setProperty:@"Extended Display" forKey:@"msbNote"]; [s setProperty:@NO forKey:@"default"];
	[s setProperty:@[@{ @"value": @YES, @"title": extend }, @{ @"value": @NO, @"title": mirror }] forKey:kMSBDispOptions];
	if (MSBDispNeedsEngine()) [s setProperty:@NO forKey:@"enabled"];
	return s;
}
- (NSArray *)msb_rows15:(NSString *)display all:(NSDictionary *)all {
	BOOL engine = MSBDispNeedsEngine(), extended = MSBDispExtendOn() && !engine;
	NSMutableArray *out = [NSMutableArray array];
	[out addObject:MSBDispGroup(@"USE_AS_GROUP", MSBDDispStoreName(all, display), engine ? TX(@MSBD_PAGE_TEXT_ENGINE) : TX(@MSBD_PAGE_TEXT_EXTENDED))];
	if (MSBDDispStoreInfo(all, display)) [out addObject:MSBDispNameRow(self, all, display)];
	[out addObject:[self msb_useAs:TX(@"Use As") extend:TX(@"Extended Display") mirror:TX(@"Mirror the iPad")]];
	if (!extended) return out;
	NSDictionary *d = MSBDispDict(@MSBD_TV_DISPLAY_KEY);
	double w = MSBDispNum(d, @"w"), h = MSBDispNum(d, @"h");
	double side = MSBDTVLong(w, h);   // (the sizes go by the long side: a display that stands has the same ones)
	int most = 0;
	for (int i = 0; i < MSBD_TV_SIZE_COUNT; i++) if (h >= 1 && MSBDTVSizeOffered(side, MSBDTVSizeAt(i))) most = MSBDTVSizeAt(i);
	NSMutableArray *sizes = [NSMutableArray array];
	for (int i = 0; i < MSBD_TV_SIZE_COUNT; i++) {
		int p = MSBDTVSizeAt(i);
		if (h < 1 || !MSBDTVSizeOffered(side, p)) continue;
		NSString *points = [NSString stringWithFormat:@"%.0f \u00d7 %.0f", round(p * w / side), round(p * h / side)];
		NSString *words = !sizes.count ? TX(@"Larger Text") : p == most ? TX(@"More Space") : nil;
		NSMutableDictionary *o = [NSMutableDictionary dictionaryWithDictionary:@{ @"value": @(p), @"title": words ?: points, @"font": @(MSBDPageTileFont(p, most)) }];
		if (words) o[@"sub"] = points;
		[sizes addObject:o];
	}
	if (sizes.count > 1 && [d[@"id"] isKindOfClass:[NSString class]]) {
		PSSpecifier *s = MSBDispCustom(MSBDispRow(self, @"EXTEND_SIZE_15", TX(@"Resolution"), PSTitleValueCell, @selector(msb_setTVSize:specifier:), @selector(msb_tvSize:)), [MSBDisplaysTilesCell class], 184);
		[s setProperty:sizes forKey:kMSBDispOptions];
		[out addObject:s];
	}
	PSSpecifier *adv = [PSSpecifier preferenceSpecifierNamed:TX(@"Advanced\u2026") target:self set:NULL get:NULL detail:[MSBDisplaysAdvancedController class] cell:PSLinkCell edit:Nil];
	[adv setProperty:@"EXTEND_RESOLUTION_15" forKey:@"id"];
	[out addObject:adv];
#if MSBD_TV_MODES
	NSDictionary *modes = MSBDispModes();
	NSMutableArray *rates = [NSMutableArray array];
	for (id r in [modes[@"rates"] isKindOfClass:[NSArray class]] ? modes[@"rates"] : @[]) if ([r isKindOfClass:[NSNumber class]]) [rates addObject:@{ @"value": r, @"title": [NSString stringWithFormat:@"%d Hertz", [r intValue]] }];
	if (rates.count > 1) {
		PSSpecifier *s = MSBDispCustom(MSBDispRow(self, @"EXTEND_RATE_15", @"Refresh Rate", PSTitleValueCell, @selector(msb_setRate:specifier:), @selector(msb_rate:)), [MSBDisplaysMenuCell class], 0);
		[s setProperty:rates forKey:kMSBDispOptions];
		[out addObject:s];
	}
#endif
#if MSBD_TV_ROTATION
	if (h >= 1 && [d[@"id"] isKindOfClass:[NSString class]]) {
		PSSpecifier *s = MSBDispCustom(MSBDispRow(self, @"EXTEND_ROTATION_15", TX(@"Rotation"), PSTitleValueCell, @selector(msb_setTurn:specifier:), @selector(msb_turn:)), [MSBDisplaysMenuCell class], 0);
		[s setProperty:MSBDispTurns() forKey:kMSBDispOptions];
		[out addObject:s];
	}
#endif
#if MSBD_TV_MODES
	if (MSBDispNum(modes, @"canHDR") > 0) {
		[out addObject:MSBDispRow(self, @"EXTEND_HDR_15", @"High Dynamic Range", PSSwitchCell, @selector(msb_setHDR:specifier:), @selector(msb_hdr:))];
		[(PSSpecifier *)out.firstObject setProperty:[TX(@MSBD_PAGE_TEXT_EXTENDED) stringByAppendingFormat:@"%@%@", TX(@" "), TX(@MSBD_PAGE_TEXT_HDR)] forKey:@"footerText"];
	}
#endif
	[out addObject:MSBDispGroup(@"EXTEND_WINDOWS_GROUP", TX(@"Windows"), nil)];
	[out addObject:[self msb_switchIn:@"EXTEND_FULLSCREEN_15" title:TX(@"Full-Screen Apps Fill the Display") key:@"extendFullScreen15" on:YES]];
	return out;
}
#if MSBD_TV_MODES
// (what the display has now: while a choice is tried, that; when nobody keeps it, the one before again)
- (id)msb_rate:(PSSpecifier *)s { return @((int)MSBDispNum(MSBDispModes(), @"hz")); }
- (void)msb_setRate:(id)value specifier:(PSSpecifier *)s { MSBDispAsk([value intValue]); }
- (id)msb_hdr:(PSSpecifier *)s { return @(MSBDispNum(MSBDispModes(), @"hdr") > 0); }
- (void)msb_setHDR:(id)value specifier:(PSSpecifier *)s { MSBDispAsk([value boolValue] ? kMSBDExt15HDROn : kMSBDExt15HDROff); }
#endif
#if MSBD_TV_ROTATION
- (id)msb_turn:(PSSpecifier *)s { return @((int)MSBDispNum(MSBDispDict(@MSBD_TV_DISPLAY_KEY), @"turn")); }
- (void)msb_setTurn:(id)value specifier:(PSSpecifier *)s { MSBDispAsk(kMSBDExt15Turn0 + MSBDTVTurnOf([value intValue])); }
#endif
// (kept for the display it was chosen for: common/TVDesktopScale.h)
- (id)msb_tvSize:(PSSpecifier *)spec {
	NSDictionary *d = MSBDispDict(@MSBD_TV_DISPLAY_KEY);
	id chosen = d[@"id"] ? MSBDispDict(@MSBD_TV_SIZES_KEY)[d[@"id"]] : nil;
	return @((int)MSBDTVPoints(MSBDTVLong(MSBDispNum(d, @"w"), MSBDispNum(d, @"h")), [chosen isKindOfClass:[NSNumber class]] ? [chosen intValue] : 0));
}
- (void)msb_setTVSize:(id)value specifier:(PSSpecifier *)spec {
	NSDictionary *d = MSBDispDict(@MSBD_TV_DISPLAY_KEY);
	if (!d[@"id"] || ![value isKindOfClass:[NSNumber class]]) return;
	NSMutableDictionary *sizes = [NSMutableDictionary dictionaryWithDictionary:MSBDispDict(@MSBD_TV_SIZES_KEY) ?: @{}];
	sizes[d[@"id"]] = value;
	MSBDispSetValue(@MSBD_TV_SIZES_KEY, sizes);
}
#endif
// iPadOS 16 to 18: the rows of common/DisplayRows.h, a change for this display only.
#if MSBD_EXT15 && MSBD_TV_ROTATION
- (id)msb_mirrorTurn:(PSSpecifier *)s {
	NSString *k = [NSString stringWithFormat:@"%@/disp/%s", [s propertyForKey:@"msbdDisplay"], MSBD_TV_MIRROR_TURN_KEY];
	id v = MSBDDispStoreAll()[k];
	return @([v isKindOfClass:[NSNumber class]] ? MSBDTVTurnOf([v longValue]) : 0);
}
- (void)msb_setMirrorTurn:(id)value specifier:(PSSpecifier *)s {
	int t = MSBDTVTurnOf([value intValue]);
	MSBDDispStoreWrite([s propertyForKey:@"msbdDisplay"], "disp", MSBD_TV_MIRROR_TURN_KEY, t ? @(t) : nil, NO, TXENGLISH(s, s.name));
}
#endif
#if MSBD_TV_TURN
- (id)msb_extTurn:(PSSpecifier *)s { return @(MSBDispExtTurn(MSBDDispStoreAll(), [s propertyForKey:@"msbdDisplay"])); }
- (void)msb_setExtTurn:(id)value specifier:(PSSpecifier *)s { MSBDDispStoreWrite([s propertyForKey:@"msbdDisplay"], "disp", MSBD_TV_TURN_ASK_KEY, @(MSBDTVTurnOf([value intValue])), NO, nil); }
#endif
- (NSArray *)msb_rows16:(NSString *)display all:(NSDictionary *)all info:(NSDictionary *)info {
	NSMutableArray *out = [NSMutableArray array];
	BOOL connected = [MSBDDispStoreConnected(all) containsObject:display];
	MSBDDispCtx ctx = MSBDispCtxFor(all, info);
	NSString *note = ctx.extended ? (MSBDDispStoreOverscanTip(info) ? TX(@MSBD_DISP_TEXT_OVERSCAN) : nil) : TX(@MSBD_DISP_TEXT_MIRROR);
	NSArray<NSArray *> *scales = MSBDDispStoreScaleChoices(all, info, NULL);
	const MSBDDispRow *res = MSBDDispRowById("RESOLUTION");
	BOOL tiles = res && MSBDDispRowShown(res, &ctx) && scales.count > 1;
	BOOL turns = MSBD_TV_TURN && ctx.extended && connected;
	if (info || tiles || turns || note) [out addObject:MSBDispGroup(@"RESOLUTION_GROUP", MSBDDispStoreName(all, display), note)];
	if (info) [out addObject:MSBDispNameRow(self, all, display)];
	if (tiles) {
		NSMutableArray *os = [NSMutableArray array];
		for (NSUInteger i = 0; i < scales.count; i++) [os addObject:@{ @"value": scales[i][0], @"title": scales[i][1], @"font": @(17 - 7.5 * i / (scales.count - 1)) }];
		PSSpecifier *s = MSBDispCustom(MSBDispRow(self, @"RESOLUTION", TX(@"Resolution"), PSTitleValueCell, @selector(msb_setScale:specifier:), @selector(msb_scale:)), [MSBDisplaysTilesCell class], 168);
		[s setProperty:os forKey:kMSBDispOptions];
		[s setProperty:@(MSBDDispRowEnabled(res, &ctx, connected, YES)) forKey:@"enabled"];
		[out addObject:s];
	}
#if MSBD_TV_TURN
	if (turns) {
		PSSpecifier *s = MSBDispCustom(MSBDispRow(self, @"ROTATION", TX(@"Rotation"), PSTitleValueCell, @selector(msb_setExtTurn:specifier:), @selector(msb_extTurn:)), [MSBDisplaysMenuCell class], 0);
		[s setProperty:@YES forKey:kMSBDispAgain];
		[s setProperty:@([info[@"rotates"] isKindOfClass:[NSNumber class]] && [info[@"rotates"] boolValue]) forKey:@"enabled"];   // (greyed out on an iPadOS SpringBoard's part does not fit)
		[s setProperty:MSBDispTurns() forKey:kMSBDispOptions];
		[s setProperty:display forKey:@"msbdDisplay"];
		[out addObject:s];
	}
#endif
#if MSBD_EXT15 && MSBD_TV_ROTATION
	if (!ctx.extended && connected) {   // (a mirrored copy, turned by iPadOS itself: statusbar/MirrorTurn.h)
		PSSpecifier *s = MSBDispCustom(MSBDispRow(self, @"MIRROR_ROTATION", TX(@"Rotation"), PSTitleValueCell, @selector(msb_setMirrorTurn:specifier:), @selector(msb_mirrorTurn:)), [MSBDisplaysMenuCell class], 0);
		[s setProperty:MSBDispTurns() forKey:kMSBDispOptions];
		[s setProperty:display forKey:@"msbdDisplay"];
		[out addObject:s];
	}
#endif
	for (int g = 0; g < MSBD_PAGE_GROUP_COUNT; g++) {
		NSMutableArray *rows = [NSMutableArray array];
		BOOL words = NO, icons = NO;
		for (int pass = 0; pass < 2; pass++) for (int i = 0; i < (pass ? MSBD_DISP_ROW_COUNT : MSBD_PAGE_ROW_COUNT); i++) {   // (this page's order; then, in the last group, a row this page has no place for)
			const MSBDPageRow *p = pass ? NULL : &kMSBDPageRows[i];
			const MSBDDispRow *r = pass ? MSBDDispRowAt(i) : MSBDDispRowById(p->rowId);
			if (!r || r->kind == kMSBDRowScale || !MSBDDispRowShown(r, &ctx) || (pass ? g != MSBD_PAGE_GROUP_COUNT - 1 || MSBDPageRowFor(r->rowId) : p->group != g)) continue;
			[rows addObject:[self msb_row:r title:p ? p->title : r->title display:display all:all ctx:&ctx connected:connected]];
			if (strcmp(r->rowId, MSBDPageGroupFooterRow(g)) == 0) words = YES;
			if (strcmp(r->rowId, "DESKTOP_ICONS") == 0) icons = YES;
		}
		if (!rows.count) continue;
		const char *footer = MSBDPageGroupFooterWith(g, words, icons);
		[out addObject:MSBDispGroup([NSString stringWithFormat:@"%s_GROUP", MSBDPageGroupFooterRow(g)], TX(@(MSBDPageGroupTitle(g))), footer ? TX(@(footer)) : nil)];
		[out addObjectsFromArray:rows];
	}
	BOOL own = MSBDDispStoreHasOwn(all, display);
	[out addObject:MSBDispGroup(@"USE_IPAD_GROUP", nil, own ? TX(@MSBD_PAGE_TEXT_FOLLOWS) : nil)];
	PSSpecifier *use = MSBDispRow(self, @"USE_IPAD", TX(@MSBD_DISP_TEXT_USE_IPAD), PSButtonCell, NULL, NULL);
	use.buttonAction = @selector(msb_useIPad:);
	[use setProperty:@(own) forKey:@"enabled"];
	[out addObject:use];
	return out;
}
- (PSSpecifier *)msb_row:(const MSBDDispRow *)r title:(const char *)title display:(NSString *)display all:(NSDictionary *)all ctx:(const MSBDDispCtx *)ctx connected:(BOOL)connected {
	BOOL enabled = MSBDDispRowEnabled(r, ctx, connected, YES);
	if (enabled && r->dependsOn) { const MSBDDispRow *dep = MSBDDispRowFor(r->part, r->dependsOn); if (dep && ![MSBDDispRowShownValue(all, display, dep, NULL) boolValue]) enabled = NO; }
	PSSpecifier *s = MSBDispRow(self, @(r->rowId), TX(@(title)), r->kind == kMSBDRowSwitch ? PSSwitchCell : PSTitleValueCell, @selector(msb_set:specifier:), @selector(msb_get:));
	[s setProperty:@(enabled) forKey:@"enabled"];
	if (r->kind == kMSBDRowSwitch) return s;
	MSBDispCustom(s, [MSBDisplaysSliderCell class], 0);
	if (r->kind == kMSBDRowSlider) { [s setProperty:@(r->lo) forKey:@"min"]; [s setProperty:@(r->hi) forKey:@"max"]; return s; }
	NSMutableArray *names = [NSMutableArray array];
	for (int k = 0; k < r->choices; k++) [names addObject:TX(@(r->choiceTitles[k]))];
	[s setProperty:names forKey:kMSBDispChoices];
	return s;
}
- (id)msb_get:(PSSpecifier *)spec {
	const MSBDDispRow *r = MSBDDispRowById(spec.identifier.UTF8String);
	id v = r ? MSBDDispRowShownValue(MSBDDispStoreAll(), _chosen, r, NULL) : nil;
	if (r && r->kind == kMSBDRowChoice && r->choiceValues[0]) return @(MSBDDispChoiceIndexText(r, [v isKindOfClass:[NSString class]] ? [v UTF8String] : ""));   // (a choice's slider counts its steps)
	return v;
}
// A change for this display: the override through the one writer (common/DisplayRowStore.h), the switch's old state for the crash guard.
- (void)msb_set:(id)value specifier:(PSSpecifier *)spec {
	const MSBDDispRow *r = MSBDDispRowById(spec.identifier.UTF8String);
	if (!r || !_chosen) return;
	id stored = nil;
	if (r->kind == kMSBDRowSwitch) stored = [value boolValue] ? (__bridge id)kCFBooleanTrue : (__bridge id)kCFBooleanFalse;
	else if (r->kind == kMSBDRowSlider) stored = @(MSBDDispSliderValue(r, [value doubleValue]));
	else if (r->kind == kMSBDRowChoice) { int k = MSBDPageStep([value doubleValue], r->choices); stored = MSBDDispRowForm(r, r->choiceValues[0] ? (id)@(r->choiceValues[k]) : (id)@(k)); }
	if (!stored) return;
	BOOL was = r->kind == kMSBDRowSwitch && [MSBDDispRowShownValue(MSBDDispStoreAll(), _chosen, r, NULL) boolValue];
	MSBDDispStoreWrite(_chosen, r->part, r->key, stored, was, @(r->title));
}
- (id)msb_scale:(PSSpecifier *)spec { int now = 0; NSDictionary *all = MSBDDispStoreAll(); MSBDDispStoreScaleChoices(all, MSBDDispStoreInfo(all, _chosen), &now); return @(now); }
- (void)msb_setScale:(id)value specifier:(PSSpecifier *)spec {   // (Settings has no display service: SpringBoard sets it, then asks keep or revert on the iPad's screen)
	if (_chosen && [value isKindOfClass:[NSNumber class]]) MSBDDispStoreWrite(_chosen, "disp", MSBD_DISP_SCALE_REQUEST_KEY, value, NO, nil);
}
// One row back to the iPad's setting: swiped to the left, offered where the display has a setting of its own.
- (UISwipeActionsConfiguration *)tableView:(UITableView *)t trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)ip {
	PSSpecifier *s = [self specifierAtIndexPath:ip];
	const MSBDDispRow *r = MSBDDispRowById(s.identifier.UTF8String);
	int from = 0;
	NSDictionary *all = MSBDDispStoreAll();
	if (!r || r->kind == kMSBDRowScale || !MSBDDispRowShownValue(all, _chosen, r, &from) || from != kMSBDDispFromOverride) return [UISwipeActionsConfiguration configurationWithActions:@[]];
	NSString *display = _chosen;
	UIContextualAction *a = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:TX(@MSBD_DISP_TEXT_RESET) handler:^(UIContextualAction *x, UIView *v, void (^done)(BOOL)) {
		BOOL was = r->kind == kMSBDRowSwitch && [MSBDDispRowShownValue(MSBDDispStoreAll(), display, r, NULL) boolValue];
		MSBDDispStoreWrite(display, r->part, r->key, nil, was, @(r->title));
		done(YES);
	}];
	a.backgroundColor = [UIColor systemBlueColor];
	return [UISwipeActionsConfiguration configurationWithActions:@[a]];
}
- (void)msb_useIPad:(PSSpecifier *)spec {
	NSString *display = _chosen;
	UIAlertController *a = [UIAlertController alertControllerWithTitle:TX(@MSBD_DISP_TEXT_USE_IPAD) message:TX(@MSBD_DISP_TEXT_USE_IPAD_ASK) preferredStyle:UIAlertControllerStyleAlert];
	[a addAction:[UIAlertAction actionWithTitle:TX(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[a addAction:[UIAlertAction actionWithTitle:TX(@MSBD_DISP_TEXT_USE_IPAD) style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { MSBDDispStoreUseIPad(display); }]];
	[self presentViewController:a animated:YES completion:nil];
}

// ---- the picture's answers ----
- (void)msb_pictureChose:(NSString *)display {
	if ([display isEqualToString:_chosen] || !MSBDDisplayThere()) return;
	_chosen = [display copy];
	PSSpecifier *pic = [self specifierForID:MSBDispOS() < 16 ? @"EXTEND_ARRANGEMENT_15" : @"DISPLAYS_PICTURE"];
	[pic setProperty:display forKey:kMSBDispChosen];
	[self msb_refresh:pic];   // (the ring goes over at once, with its spring; the rows below follow)
	PSTableCell *cell = (PSTableCell *)[pic propertyForKey:@"cellObject"];
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((cell.window && !UIAccessibilityIsReduceMotionEnabled() ? 0.3 : 0) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if ([self->_chosen isEqualToString:display]) [self msb_show]; });
}
- (void)msb_pictureSide:(int)side { MSBDispSetValue(@MSBD_TV_SIDE_KEY, @(side)); }
- (id)msb_line:(PSSpecifier *)s { return [s propertyForKey:@"msbLine"]; }
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
	if (![[self specifierAtIndexPath:ip].identifier isEqualToString:@"DISPLAY_AND_BRIGHTNESS"]) { [super tableView:t didSelectRowAtIndexPath:ip]; return; }
	[t deselectRowAtIndexPath:ip animated:YES];
	// (Apple's own page, pushed like any other: a link to it does nothing while Settings is in front)
	Class c = MSBDispApplePage();
	UINavigationController *nav = self.navigationController;
	if (!c || !nav) return;
	PSViewController *page = [c new];
	PSSpecifier *spec = [PSSpecifier preferenceSpecifierNamed:TX(@"Display & Brightness") target:nil set:NULL get:NULL detail:c cell:PSLinkListCell edit:Nil];
	[spec setProperty:@"DISPLAY" forKey:@"id"];
	page.specifier = spec;
	[page setRootController:self.rootController];
	[page setParentController:self];
	[nav pushViewController:page animated:YES];
}
// ---- the displays domain's switches (Display Settings, More Space), written through the store; the crash guard's line for one turned on ----
- (id)msb_displaySwitch:(PSSpecifier *)spec { return @(MSBDDispStoreSwitchOn(MSBDDispStoreAll(), [[spec propertyForKey:@"msbdSwitch"] UTF8String])); }
- (void)msb_setDisplaySwitch:(id)value specifier:(PSSpecifier *)spec {
	NSString *key = [spec propertyForKey:@"msbdSwitch"];
	BOOL was = MSBDDispStoreSwitchOn(MSBDDispStoreAll(), key.UTF8String), on = [value boolValue];
	if (!MSBDDispStoreSetSwitch(key.UTF8String, on)) return;
	MSBDNoteSwitch(@MSBD_DISP_DOMAIN, key, TXENGLISH(spec, spec.name), was, on);
}
@end
