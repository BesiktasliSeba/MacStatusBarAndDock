// test-webapplinkstack.m: a Web Apps link's place (Add to Dock's sheet WEB_APPS/DOCK-, Add Web App's WEB_APPS/ADD-, a web app's page
// WEB_APPS/APP-<id>) on the navigation stack Settings builds on iPadOS 15 to 17 and on 18 (291h, 1.9.0 RC 4's release pass on 18.5, row W4:
// Safari's File > Add to Dock... brought Settings forward on Settings > Web Apps and the sheet never showed, 4 of 4, and a direct link did the same).
// Built and run by tools/test-webapplinkstack.sh with stand-ins for UIKit's and Preferences' controllers. The page's link code is pasted from
// MSBWebAppsController.m as written: its place section (webapplinkstack-link.inc: the place kept, MSBWebAppsTakeLinkPath, MSBWALinkEnd) and its
// -viewDidAppear:, -msb_takePending and -msb_takeLinkPlace: (webapplinkstack-page.inc), beside MSBSettingsStack.h and the rules of
// common/WebAppLinkPlace.h. The page's sheet and its table are stand-ins: the sheet is "up" once presented, a row's tap is recorded.
// Stack shapes (as tools/test-appsizestack.m models them):
//  - 15-17 (plain): each page is an entry of UINavigationController's stack;
//  - 18 (hosted): each page is the child of a hosting controller, the stack's entry (18.5, the Settings probe's vctree, 12 Nov:
//    SwiftUI.UIKitNavigationController > NavigationStackHostingController<AnyView> > PSGGeneralController, then one each around our pages;
//    Preferences 18.5's own -[PSListControllerDefaultNavigationCoordinator listControllerIsOnTopOfNavigationStack:searchTopMostViewControllerChildren:]
//    counts a page as on top when it is the top entry's child);
//  - 18 (hosted, two deep): one more controller between the entry and the page, should SwiftUI put one there.
// Settings' 18 route for a link: General > our Status Bar page (MSBD_PL_MacStatusBarPrefs, its handleURL hands the place to the Web Apps page:
// MSBWebAppsTakeLinkPath) > the Web Apps page pushed from it. Each copy of the link (SpringBoard sends one again once Settings is in front) comes to
// a Settings that first takes down what is presented (-[PSURLManager processURL:...], 18.5) and puts its pages back, so the next Web Apps page is a
// new one. ADD 1 (a warm Settings, 15.6.1's S6b and W4 rows): where the link's first parts name pages Settings shows already, Settings takes down
// what is presented and hands the Web Apps page only the rest of the link (DOCK- / ADD- / APP-): cases 9-16 (the rest is the page's place; the
// sheet Settings took down for the link's next copy comes back once; never a second sheet or app page; Back still ends the place).
// The page's retries (dispatch_after) are turns of the test: run one at a time, in order. Exit 0 when every check passes.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>

static int fails = 0, checks = 0;
static void ok(BOOL c, NSString *what) { checks++; if (!c) { fails++; printf("FAIL: %s\n", what.UTF8String); } }

// ---- the turns: the page's dispatch_after blocks, run one at a time by the test ----
static NSMutableArray<dispatch_block_t> *gLater;
static void MSBTLater(dispatch_block_t b) { [gLater addObject:[b copy]]; }
static int MSBTRun(int most) {   // runs up to `most` turns (each may add the next); returns how many ran
	int n = 0;
	while (gLater.count && n < most) { dispatch_block_t b = gLater.firstObject; [gLater removeObjectAtIndex:0]; b(); n++; }
	return n;
}
#define dispatch_after(when, queue, block) MSBTLater(block)

// ---- stand-ins: UIKit ----
@interface MSBTView : NSObject
@property (nonatomic, strong) id window;
@end
@implementation MSBTView
@end
@interface UITableView : NSObject
@end
@implementation UITableView
@end
@class UINavigationController;
@interface UIViewController : NSObject
@property (nonatomic, weak) UIViewController *parentViewController;
@property (nonatomic, strong, readonly) NSMutableArray<UIViewController *> *kids;
@property (nonatomic, strong, readonly) MSBTView *view;
@property (nonatomic, strong) id presentedViewController;
@property (nonatomic, copy) NSString *title;
- (NSArray<UIViewController *> *)childViewControllers;
- (UINavigationController *)navigationController;
- (id)transitionCoordinator;
- (void)viewDidAppear:(BOOL)animated;
- (void)msbtAdopt:(UIViewController *)child;
@end
@interface UINavigationController : UIViewController
@property (nonatomic, strong) NSMutableArray<UIViewController *> *viewControllers;
@property (nonatomic, strong) id moving;   // a transition running (a push's slide, Settings putting its pages back)
- (UIViewController *)topViewController;
@end
@implementation UIViewController
- (instancetype)init { if ((self = [super init])) { _kids = [NSMutableArray array]; _view = [MSBTView new]; } return self; }
- (NSArray<UIViewController *> *)childViewControllers { return [_kids copy]; }
- (UINavigationController *)navigationController {
	for (UIViewController *p = self.parentViewController; p; p = p.parentViewController) if ([p isKindOfClass:[UINavigationController class]]) return (UINavigationController *)p;
	return nil;
}
- (id)transitionCoordinator { return self.parentViewController.transitionCoordinator; }
- (void)viewDidAppear:(BOOL)animated {}
- (void)msbtAdopt:(UIViewController *)child { [_kids addObject:child]; child.parentViewController = self; }
@end
@implementation UINavigationController
- (instancetype)init { if ((self = [super init])) { _viewControllers = [NSMutableArray array]; self.view.window = @1; } return self; }
- (UIViewController *)topViewController { return _viewControllers.lastObject; }
- (id)transitionCoordinator { return _moving; }
@end
// 18's hosting controller (NavigationStackHostingController), the stack's entry; and the controller a deeper shape puts between it and the page
@interface MSBTHost : UIViewController
@end
@implementation MSBTHost
@end
@interface MSBTBetween : UIViewController
@end
@implementation MSBTBetween
@end

// ---- stand-ins: Preferences ----
@interface PSSpecifier : NSObject
@property (nonatomic, copy) NSString *identifier;
@end
@implementation PSSpecifier
@end
@interface PSListController : UIViewController {
	NSArray *_specifiers;
}
@property (nonatomic, strong) NSMutableArray<NSString *> *msbtTapped;   // the rows "tapped" (a web app's page pushed, in Settings)
@property (nonatomic, strong) NSMutableArray<NSString *> *msbtSettingsURLs;   // the paths Preferences' own -handleURL:withCompletion: got
- (PSSpecifier *)specifierForID:(NSString *)ident;
- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion;
- (NSIndexPath *)indexPathForSpecifier:(PSSpecifier *)s;
- (UITableView *)table;
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip;
@end
@implementation PSListController {
	UITableView *_table;
}
- (instancetype)init { if ((self = [super init])) { _table = [UITableView new]; _msbtTapped = [NSMutableArray array]; _msbtSettingsURLs = [NSMutableArray array]; } return self; }
// (Preferences' own: a path naming no row of the page does nothing -- what Settings' reuse of a page met before 291h's ADD 1)
- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion { [_msbtSettingsURLs addObject:url[@"path"] ?: @""]; if (completion) ((void (^)(void))completion)(); }
- (PSSpecifier *)specifierForID:(NSString *)ident { for (PSSpecifier *s in _specifiers) if ([s.identifier isEqualToString:ident]) return s; return nil; }
- (NSIndexPath *)indexPathForSpecifier:(PSSpecifier *)s { NSUInteger i = [_specifiers indexOfObjectIdenticalTo:s]; return i == NSNotFound ? nil : [NSIndexPath indexPathWithIndex:i]; }
- (UITableView *)table { return _table; }
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip { [_msbtTapped addObject:((PSSpecifier *)_specifiers[[ip indexAtPosition:0]]).identifier]; }
@end

// ---- the page's own code, as written ----
#include "WebAppRecord.h"
#include "WebAppLinkPlace.h"
#include "MSBSettingsStack.h"
static NSDictionary *gRecord;
static NSDictionary *MSBWARecord(void) { return gRecord; }   // (the page's reads root's file)
#include "webapplinkstack-link.inc"

@interface MSBWebAppsController : PSListController
@property (nonatomic, assign) int msbtSheets;   // sheets presented by this page
@property (nonatomic, copy) NSString *msbtSheetName, *msbtSheetAddress;
@property (nonatomic, assign) BOOL msbtSheetDock;
- (void)msb_takePending;
- (void)msb_takeAgain;
+ (BOOL)msb_linkStillUp:(NSString *)url;
@end
@implementation MSBWebAppsController {
	NSString *_adding;
	unsigned _msbLinkShown;
}
- (void)msbtSetApps:(NSArray<NSString *> *)ids {
	NSMutableArray *s = [NSMutableArray array];
	for (NSString *i in ids) { PSSpecifier *p = [PSSpecifier new]; p.identifier = i; [s addObject:p]; }
	PSSpecifier *add = [PSSpecifier new]; add.identifier = @"WA_ADD"; [s addObject:add];
	_specifiers = s;
}
// (the page's sheet: up once presented, as UIKit's presentation makes it the page's presentedViewController)
- (void)msb_showAddSheetName:(NSString *)name address:(NSString *)address dock:(BOOL)dock {
	if (_adding) return;
	self.msbtSheets++; self.msbtSheetName = name; self.msbtSheetAddress = address; self.msbtSheetDock = dock;
	self.presentedViewController = @"sheet";
}
#include "webapplinkstack-page.inc"
@end

// Settings' URL handler for a link reaching a Settings that shows the Web Apps page already (15.6.1 / 18.5 -[PSURLManager processURL:...] with
// StatusBarSettingsRow.x's WebAppsRepeat in front of it): a repeat of a place still up is left to the page; anything else takes down what is
// presented and hands the page the rest of the link (the reuse of its pages)
static int gSettingsTookDown;
static void MSBTProcessURL(NSString *url, MSBWebAppsController *page, NSString *rest) {
	if ([MSBWebAppsController msb_linkStillUp:url]) return;
	if (page.presentedViewController) gSettingsTookDown++;
	page.presentedViewController = nil;
	[page handleURL:@{ @"path": rest } withCompletion:nil];
}
static BOOL MSBTShownBy(MSBWebAppsController *p) { return [[p valueForKey:@"_msbLinkShown"] unsignedIntValue] == gMSBWALinkSerial; }   // (the place shown by this page)

// ---- the stacks ----
static int gShape;   // 0 = 15-17 (plain), 1 = 18 (hosted), 2 = 18 (hosted, two deep)
static NSString *MSBTShape(void) { return gShape == 0 ? @"15-17 (plain)" : gShape == 1 ? @"18 (hosted)" : @"18 (hosted, two deep)"; }
static void MSBTShown(UIViewController *vc, BOOL on) { vc.view.window = on ? @1 : nil; for (UIViewController *c in vc.childViewControllers) MSBTShown(c, on); }
// A page pushed as Settings pushes it in this shape: itself (15-17), or inside its hosting controller (18); on screen as the top, the one below not
static void MSBTPush(UINavigationController *nav, UIViewController *page) {
	UIViewController *entry = page;
	if (gShape) {
		UIViewController *holder = entry = [MSBTHost new];
		if (gShape == 2) { holder = [MSBTBetween new]; [entry msbtAdopt:holder]; }
		[holder msbtAdopt:page];
	}
	entry.parentViewController = nav;
	for (UIViewController *e in nav.viewControllers) MSBTShown(e, NO);
	[nav.viewControllers addObject:entry];
	MSBTShown(entry, YES);
}
// Settings' route for a link on 18 (and the Status Bar page's own Web Apps row on 15-17): General, our Status Bar page, the Web Apps page
static MSBWebAppsController *MSBTRoute(UINavigationController *nav, NSArray<NSString *> *apps) {
	MSBTPush(nav, [PSListController new]); MSBTPush(nav, [PSListController new]);
	MSBWebAppsController *p = [MSBWebAppsController new]; p.title = @"Web Apps";
	[p msbtSetApps:apps];
	MSBTPush(nav, p);
	return p;
}
static void MSBTDismissAll(UIViewController *vc) { vc.presentedViewController = nil; for (UIViewController *c in vc.childViewControllers) MSBTDismissAll(c); }
// Settings takes a link: what is presented goes down and its pages are put back (18.5), the old ones out of the stack and off screen
static void MSBTPutBack(UINavigationController *nav) {
	for (UIViewController *e in nav.viewControllers) { MSBTShown(e, NO); MSBTDismissAll(e); e.parentViewController = nil; }
	[nav.viewControllers removeAllObjects];
}
static void MSBTReset(void) {
	[gLater removeAllObjects];
	gMSBWAPendingAddress = nil; gMSBWAPendingName = nil; gMSBWAPendingApp = nil; gMSBWAPendingDock = NO;
	gMSBWALastLink = nil; gMSBWALastLinkAt = 0; gMSBWALinkShown = NO; gMSBWALinkShownAt = 0; gMSBWALinkAgainAt = 0;
}
static NSString *MSBTLinkPath(NSString *prefix, NSString *name, NSString *address) {   // the path as the Status Bar page's handleURL gets it
	NSString *b = [[[name stringByAppendingFormat:@"\n%@", address] dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0];
	b = [[[b stringByReplacingOccurrencesOfString:@"+" withString:@"-"] stringByReplacingOccurrencesOfString:@"/" withString:@"_"] stringByReplacingOccurrencesOfString:@"=" withString:@""];
	return [prefix stringByAppendingString:b];
}

int main(void) {
	@autoreleasepool {
		gLater = [NSMutableArray array];
		NSString *app = @"local.webapp.0123456789abcdef", *cat = @"https://en.wikipedia.org/wiki/Cat", *title = @"Cat - Wikipedia";
		gRecord = @{ @"version": @1, @"apps": @[ @{ @"id": app, @"name": @"Wikipedia", @"path": @"/var/jb/Applications/x.app" } ], @"retired": @[] };
		NSString *dock = MSBTLinkPath(@"WEB_APPS/DOCK-", title, cat), *add = MSBTLinkPath(@"WEB_APPS/ADD-", title, cat), *page = [@"WEB_APPS/APP-" stringByAppendingString:app];
		ok(MSBDWebAppDockFromPath(dock, NULL, NULL) && MSBDWebAppAddFromPath(add, NULL, NULL) && [MSBDWebAppPageFromPath(page) isEqualToString:app], @"the test's links are the tweak's own shape");
		for (gShape = 0; gShape <= 2; gShape++) {
			NSString *sh = MSBTShape();
			// 1. Add to Dock... (Safari's File menu, W4): the sheet, titled Add to Dock, with the page's name and address
			MSBTReset();
			UINavigationController *nav = [UINavigationController new];
			MSBWebAppsTakeLinkPath(dock);
			MSBWebAppsController *p1 = MSBTRoute(nav, @[ app ]);
			[p1 viewDidAppear:YES]; MSBTRun(40);
			ok(p1.msbtSheets == 1 && p1.msbtSheetDock && [p1.msbtSheetName isEqualToString:title] && [p1.msbtSheetAddress isEqualToString:cat],
			   [NSString stringWithFormat:@"%@: Add to Dock's link shows its sheet with the page's name and address (sheets %d)", sh, p1.msbtSheets]);
			ok(gMSBWALinkShown && MSBTShownBy(p1), [NSString stringWithFormat:@"%@: Add to Dock's place counted as shown by the page", sh]);
			// 2. the same link again (SpringBoard's second copy once Settings is in front): Settings takes the sheet down and puts its pages back;
			//    the new Web Apps page shows the sheet again, the old page (out of the stack) never does
			MSBTPutBack(nav);
			MSBWebAppsTakeLinkPath(dock);
			MSBWebAppsController *p2 = MSBTRoute(nav, @[ app ]);
			[p2 viewDidAppear:YES]; MSBTRun(40);
			ok(p2.msbtSheets == 1 && p2.msbtSheetDock, [NSString stringWithFormat:@"%@: the link's second copy: the new Web Apps page shows Add to Dock's sheet again (sheets %d)", sh, p2.msbtSheets]);
			ok(p1.msbtSheets == 1, [NSString stringWithFormat:@"%@: the link's second copy: the old page shows nothing more", sh]);
			// 3. Add Web App's prefilled link (WEB_APPS/ADD-): the sheet, titled Add Web App
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsTakeLinkPath(add);
			MSBWebAppsController *p3 = MSBTRoute(nav, @[]);
			[p3 viewDidAppear:YES]; MSBTRun(40);
			ok(p3.msbtSheets == 1 && !p3.msbtSheetDock && [p3.msbtSheetName isEqualToString:title], [NSString stringWithFormat:@"%@: Add Web App's link shows its sheet filled in (sheets %d)", sh, p3.msbtSheets]);
			// 4. a web app's page (the app menu's Settings... while a web app is in front): its row, as a tap
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsTakeLinkPath(page);
			MSBWebAppsController *p4 = MSBTRoute(nav, @[ app ]);
			[p4 viewDidAppear:YES]; MSBTRun(40);
			ok(p4.msbtTapped.count == 1 && [p4.msbtTapped.firstObject isEqualToString:app], [NSString stringWithFormat:@"%@: a web app's link opens its page (rows tapped %lu)", sh, (unsigned long)p4.msbtTapped.count]);
			// 5. while Settings' navigation still moves, nothing is shown; once it has settled (within the page's 16 tries), the sheet is
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsTakeLinkPath(dock);
			MSBWebAppsController *p5 = MSBTRoute(nav, @[ app ]);
			nav.moving = @"push";
			[p5 viewDidAppear:YES]; MSBTRun(3);
			ok(p5.msbtSheets == 0, [NSString stringWithFormat:@"%@: no sheet while Settings' navigation moves", sh]);
			nav.moving = nil; MSBTRun(40);
			ok(p5.msbtSheets == 1, [NSString stringWithFormat:@"%@: the sheet once the navigation has settled (sheets %d)", sh, p5.msbtSheets]);
			// 6. the page on the stack but not on screen (Settings in the background): it waits, and shows the sheet once on screen again
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsTakeLinkPath(dock);
			MSBWebAppsController *p6 = MSBTRoute(nav, @[ app ]);
			MSBTShown(nav.viewControllers.lastObject, NO);
			[p6 viewDidAppear:YES]; MSBTRun(3);
			ok(p6.msbtSheets == 0, [NSString stringWithFormat:@"%@: no sheet while the page is not on screen", sh]);
			MSBTShown(nav.viewControllers.lastObject, YES); MSBTRun(40);
			ok(p6.msbtSheets == 1, [NSString stringWithFormat:@"%@: the sheet once the page is on screen (sheets %d)", sh, p6.msbtSheets]);
			// 7. a page under another (a web app's page pushed on it), its view still in the window (only the top-entry rule tells): nothing
			//    shown on it
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsController *p7 = MSBTRoute(nav, @[ app ]);
			MSBTPush(nav, [PSListController new]);
			MSBTShown(nav.viewControllers[2], YES);
			MSBWebAppsTakeLinkPath(dock);
			[p7 msb_takePending]; MSBTRun(40);
			ok(p7.msbtSheets == 0, [NSString stringWithFormat:@"%@: no sheet on a page that is not on top", sh]);
			// 8. the person's Back to the list from the link's app page ends the place (291f): the page shows the list, not the app's page again
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsTakeLinkPath(page);
			MSBWebAppsController *p8 = MSBTRoute(nav, @[ app ]);
			[p8 viewDidAppear:YES]; MSBTRun(40);
			MSBTDismissAll(p8);
			[p8 viewDidAppear:YES]; MSBTRun(40);
			ok(p8.msbtTapped.count == 1 && !MSBWALinkPlace(), [NSString stringWithFormat:@"%@: Back to the list ends the link's place (rows tapped %lu)", sh, (unsigned long)p8.msbtTapped.count]);
			// ---- 291h ADD 1: a warm Settings. Settings reuses the pages it shows (the link's first parts name them): it takes down what is
			//      presented and hands the Web Apps page only the rest of the link (15.6.1 / 18.5 -[PSURLManager processURL:...], the S6b row on 15.6.1) ----
			NSString *rest = [dock substringFromIndex:9];   // (DOCK-<b64>: the path after WEB_APPS/)
			// 9. Add to Dock's link handed to a Web Apps page shown already (no place before): its sheet
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsController *p9 = MSBTRoute(nav, @[ app ]);
			[p9 viewDidAppear:YES]; MSBTRun(40);
			[p9 handleURL:@{ @"root": @"MAC_STATUS_BAR", @"path": rest } withCompletion:nil]; MSBTRun(40);
			ok(p9.msbtSheets == 1 && p9.msbtSheetDock && [p9.msbtSheetName isEqualToString:title] && [p9.msbtSheetAddress isEqualToString:cat],
			   [NSString stringWithFormat:@"%@: warm Settings: the rest of Add to Dock's link handed to the page shows its sheet (sheets %d)", sh, p9.msbtSheets]);
			ok(p9.msbtSettingsURLs.count == 0, [NSString stringWithFormat:@"%@: warm Settings: the rest of the link is the page's, not Settings' own", sh]);
			// 10. its second copy: Settings takes the sheet down, goes back to the same page and hands it the rest again: the sheet again, once
			p9.presentedViewController = nil;
			[p9 handleURL:@{ @"root": @"MAC_STATUS_BAR", @"path": rest } withCompletion:nil]; MSBTRun(40);
			ok(p9.msbtSheets == 2, [NSString stringWithFormat:@"%@: warm Settings: the link's second copy shows the sheet Settings took down again (sheets %d)", sh, p9.msbtSheets]);
			// 11. the rest of the link again while the sheet is still up: no second sheet
			[p9 handleURL:@{ @"root": @"MAC_STATUS_BAR", @"path": rest } withCompletion:nil]; MSBTRun(40);
			ok(p9.msbtSheets == 2, [NSString stringWithFormat:@"%@: the same link while the sheet is up: no second sheet (sheets %d)", sh, p9.msbtSheets]);
			// 12. the person's Cancel ends the place: the link's copy coming after that shows nothing (a new link is a new place)
			MSBWALinkEnd(@"the sheet's Cancel"); p9.presentedViewController = nil;
			[p9 msb_takeAgain]; MSBTRun(40);
			ok(p9.msbtSheets == 2, [NSString stringWithFormat:@"%@: after Cancel nothing comes back (sheets %d)", sh, p9.msbtSheets]);
			// 13. Add Web App's rest and a web app's page's rest, handed to a page shown already
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsController *p13 = MSBTRoute(nav, @[ app ]);
			[p13 viewDidAppear:YES]; MSBTRun(40);
			[p13 handleURL:@{ @"path": [add substringFromIndex:9] } withCompletion:nil]; MSBTRun(40);
			ok(p13.msbtSheets == 1 && !p13.msbtSheetDock, [NSString stringWithFormat:@"%@: warm Settings: Add Web App's rest shows its sheet (sheets %d)", sh, p13.msbtSheets]);
			MSBWALinkEnd(@"the sheet's Cancel"); p13.presentedViewController = nil;
			[p13 handleURL:@{ @"path": [page substringFromIndex:9] } withCompletion:nil]; MSBTRun(40);
			ok(p13.msbtTapped.count == 1 && [p13.msbtTapped.firstObject isEqualToString:app], [NSString stringWithFormat:@"%@: warm Settings: a web app's rest opens its page (rows tapped %lu)", sh, (unsigned long)p13.msbtTapped.count]);
			// 14. Settings' own paths stay Settings' (a row of the page, nothing of ours)
			[p13 handleURL:@{ @"path": @"WA_ADD" } withCompletion:nil];
			ok(p13.msbtSettingsURLs.count == 1 && [p13.msbtSettingsURLs.firstObject isEqualToString:@"WA_ADD"], [NSString stringWithFormat:@"%@: a path that is no place goes on to Settings", sh]);
			// 15. the main list's row request finding the page that showed the sheet (kept, 291f) after Settings took the sheet down: shown again
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsTakeLinkPath(dock);
			MSBWebAppsController *p15 = MSBTRoute(nav, @[ app ]);
			[p15 viewDidAppear:YES]; MSBTRun(40);
			p15.presentedViewController = nil;   // (the link's next copy: Settings takes it down)
			[p15 msb_takeAgain]; MSBTRun(40);
			ok(p15.msbtSheets == 2, [NSString stringWithFormat:@"%@: the row request's keep: the sheet Settings took down shown again (sheets %d)", sh, p15.msbtSheets]);
			[p15 msb_takeAgain]; MSBTRun(40);
			ok(p15.msbtSheets == 2, [NSString stringWithFormat:@"%@: the row request's keep with the sheet up: nothing more (sheets %d)", sh, p15.msbtSheets]);
			// 16. a web app's page shown by the link and still over the list: the row request's keep changes nothing
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsTakeLinkPath(page);
			MSBWebAppsController *p16 = MSBTRoute(nav, @[ app ]);
			[p16 viewDidAppear:YES]; MSBTRun(40);
			MSBTPush(nav, [PSListController new]);   // (the app's page the tap pushed)
			[p16 msb_takeAgain]; MSBTRun(40);
			ok(p16.msbtTapped.count == 1, [NSString stringWithFormat:@"%@: the app's page still over the list: not pushed again (rows tapped %lu)", sh, (unsigned long)p16.msbtTapped.count]);
			//     and the person's Back from it then ends the place (291f: Back stays back)
			[nav.viewControllers removeLastObject]; MSBTShown(nav.viewControllers.lastObject, YES);
			[p16 viewDidAppear:YES]; MSBTRun(40);
			ok(p16.msbtTapped.count == 1 && !MSBWALinkPlace(), [NSString stringWithFormat:@"%@: Back after the row request's keep: the list stays (rows tapped %lu)", sh, (unsigned long)p16.msbtTapped.count]);
			// ---- 291h ADD 3 (18.5, RC 5: a Settings already on the Web Apps page did nothing; SpringBoard's second send took the sheet down at
			//      +4-5 s): the same link twice to an open page ----
			NSString *url15 = [@"prefs:root=MAC_STATUS_BAR&path=" stringByAppendingString:dock];
			NSString *url18 = [@"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs/" stringByAppendingString:dock];
			NSString *url = gShape ? url18 : url15;
			// 17. the page open on the list (a warm Settings): the link's first copy shows the sheet, the second leaves it up
			MSBTReset(); gSettingsTookDown = 0;
			nav = [UINavigationController new];
			MSBWebAppsController *p17 = MSBTRoute(nav, @[ app ]);
			[p17 viewDidAppear:YES]; MSBTRun(40);
			MSBTProcessURL(url, p17, rest); MSBTRun(40);
			ok(p17.msbtSheets == 1 && p17.presentedViewController, [NSString stringWithFormat:@"%@: the link to an open page: its sheet (sheets %d)", sh, p17.msbtSheets]);
			MSBTProcessURL(url, p17, rest); MSBTRun(40);
			ok(p17.msbtSheets == 1 && p17.presentedViewController && gSettingsTookDown == 0,
			   [NSString stringWithFormat:@"%@: the same link again (SpringBoard's second send): the sheet stays up, not taken down (sheets %d, taken down %d)", sh, p17.msbtSheets, gSettingsTookDown]);
			ok([MSBWebAppsController msb_linkStillUp:url15] && [MSBWebAppsController msb_linkStillUp:url18] && [MSBWebAppsController msb_linkStillUp:[url15 stringByReplacingOccurrencesOfString:@"DOCK-" withString:@"DOCK%2D"]],
			   [NSString stringWithFormat:@"%@: the place up: the link in either form (15-17, 18; escaped) is the repeat", sh]);
			ok(![MSBWebAppsController msb_linkStillUp:[@"prefs:root=MAC_STATUS_BAR&path=" stringByAppendingString:add]] && ![MSBWebAppsController msb_linkStillUp:@"prefs:root=MAC_STATUS_BAR&path=WEB_APPS"]
			   && ![MSBWebAppsController msb_linkStillUp:@"prefs:root=General"] && ![MSBWebAppsController msb_linkStillUp:[@"prefs:root=Safari&path=" stringByAppendingString:dock]],
			   [NSString stringWithFormat:@"%@: another link (another place, the list, another root) is not the repeat", sh]);
			// 18. the sheet taken down some other way (no Add / Cancel): not up, so a repeat goes on to Settings and the page shows it again
			p17.presentedViewController = nil;
			ok(![MSBWebAppsController msb_linkStillUp:url], [NSString stringWithFormat:@"%@: the sheet gone: no longer the repeat", sh]);
			MSBTProcessURL(url, p17, rest); MSBTRun(40);
			ok(p17.msbtSheets == 2 && p17.presentedViewController, [NSString stringWithFormat:@"%@: the sheet gone, the link again: shown again (sheets %d)", sh, p17.msbtSheets]);
			// 19. after Cancel, or the page out of Settings' stack: not the repeat (a new pick goes on to Settings)
			MSBWALinkEnd(@"the sheet's Cancel"); p17.presentedViewController = nil;
			ok(![MSBWebAppsController msb_linkStillUp:url], [NSString stringWithFormat:@"%@: after Cancel: not the repeat", sh]);
			MSBTReset();
			MSBWebAppsTakeLinkPath(dock); p17 = nil;
			nav = [UINavigationController new];
			MSBWebAppsController *p19 = MSBTRoute(nav, @[ app ]);
			[p19 viewDidAppear:YES]; MSBTRun(40);
			MSBTPutBack(nav);
			ok(p19.msbtSheets == 1 && ![MSBWebAppsController msb_linkStillUp:url], [NSString stringWithFormat:@"%@: the page put out of Settings' stack: not the repeat", sh]);
			// 20. a web app's page shown by the link (the app menu's Settings...): its second send leaves the app's page
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsController *p20 = MSBTRoute(nav, @[ app ]);
			[p20 viewDidAppear:YES]; MSBTRun(40);
			NSString *pageURL = [@"prefs:root=MAC_STATUS_BAR&path=" stringByAppendingString:page];
			MSBTProcessURL(pageURL, p20, [page substringFromIndex:9]); MSBTRun(40);
			MSBTPush(nav, [PSListController new]);   // (the app's page the tap pushed)
			ok([MSBWebAppsController msb_linkStillUp:pageURL], [NSString stringWithFormat:@"%@: the app's page up: its link again is the repeat", sh]);
			ok(p20.msbtTapped.count == 1, [NSString stringWithFormat:@"%@: the app's page opened once (rows tapped %lu)", sh, (unsigned long)p20.msbtTapped.count]);
			// ---- 315 (310 F1.1.3): the same item picked again after the person's Cancel / Back, within 10 s of the first pick (it was dropped as
			//      "the same link again": Settings showed the list only) -- while SpringBoard's own second copy of the first pick still shows nothing ----
			// 21. Add to Dock's sheet, Cancel; the pick's second copy 3 s after the first: nothing back; picked again 7 s after the first: its sheet
			MSBTReset(); gSettingsTookDown = 0;
			nav = [UINavigationController new];
			MSBWebAppsController *p21 = MSBTRoute(nav, @[ app ]);
			[p21 viewDidAppear:YES]; MSBTRun(40);
			MSBTProcessURL(url, p21, rest); MSBTRun(40);
			MSBWALinkEnd(@"the sheet's Cancel"); p21.presentedViewController = nil;
			gMSBWALastLinkAt -= 3.0; MSBTProcessURL(url, p21, rest); MSBTRun(40);
			ok(p21.msbtSheets == 1 && !p21.presentedViewController, [NSString stringWithFormat:@"%@: after Cancel, the pick's second copy (3 s): nothing comes back (sheets %d)", sh, p21.msbtSheets]);
			gMSBWALastLinkAt -= 4.0; MSBTProcessURL(url, p21, rest); MSBTRun(40);
			ok(p21.msbtSheets == 2 && p21.presentedViewController, [NSString stringWithFormat:@"%@: picked again 7 s after the first pick: its sheet (sheets %d)", sh, p21.msbtSheets]);
			// 22. one copy only (Settings in front at the pick): Cancel, picked again 7 s after: its sheet
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsController *p22 = MSBTRoute(nav, @[ app ]);
			[p22 viewDidAppear:YES]; MSBTRun(40);
			MSBTProcessURL(url, p22, rest); MSBTRun(40);
			MSBWALinkEnd(@"the sheet's Cancel"); p22.presentedViewController = nil;
			gMSBWALastLinkAt -= 7.0; MSBTProcessURL(url, p22, rest); MSBTRun(40);
			ok(p22.msbtSheets == 2 && p22.presentedViewController, [NSString stringWithFormat:@"%@: one copy, Cancel, picked again 7 s later: its sheet (sheets %d)", sh, p22.msbtSheets]);
			// 23. a web app's page, Back to the list, its Settings... picked again 7 s after: its page again
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsController *p23 = MSBTRoute(nav, @[ app ]);
			[p23 viewDidAppear:YES]; MSBTRun(40);
			MSBTProcessURL(pageURL, p23, [page substringFromIndex:9]); MSBTRun(40);
			MSBTPush(nav, [PSListController new]);   // (the app's page the tap pushed)
			[nav.viewControllers removeLastObject]; MSBTShown(nav.viewControllers.lastObject, YES);
			[p23 viewDidAppear:YES]; MSBTRun(40);
			gMSBWALastLinkAt -= 7.0; MSBTProcessURL(pageURL, p23, [page substringFromIndex:9]); MSBTRun(40);
			ok(p23.msbtTapped.count == 2, [NSString stringWithFormat:@"%@: Back from the app's page, its Settings... again 7 s after: its page again (rows tapped %lu)", sh, (unsigned long)p23.msbtTapped.count]);
			// ---- 315 (310 F1.1.2): the Web Apps list's own link (path WEB_APPS) within 10 s of a sheet: Settings takes the sheet down (no repeat),
			//      the Status Bar page keeps the list's path and hands over to the page on top: the list, the old sheet not shown again, the place over ----
			// 24.
			MSBTReset();
			nav = [UINavigationController new];
			MSBWebAppsController *p24 = MSBTRoute(nav, @[ app ]);
			[p24 viewDidAppear:YES]; MSBTRun(40);
			MSBTProcessURL(url, p24, rest); MSBTRun(40);
			NSString *listURL = gShape ? @"prefs:root=General&path=MSBD_PL_MacStatusBarPrefs/WEB_APPS" : @"prefs:root=MAC_STATUS_BAR&path=WEB_APPS";
			ok(![MSBWebAppsController msb_linkStillUp:listURL], [NSString stringWithFormat:@"%@: the list's own link is no repeat of the sheet's", sh]);
			p24.presentedViewController = nil;
			MSBWebAppsTakeLinkPath(@"WEB_APPS"); [p24 msb_takeAgain]; MSBTRun(40);
			ok(p24.msbtSheets == 1 && !p24.presentedViewController && !MSBWALinkPlace(),
			   [NSString stringWithFormat:@"%@: the list's own link after the sheet: the list (sheets %d, place %d)", sh, p24.msbtSheets, MSBWALinkPlace()]);
		}
	}
	printf("test-webapplinkstack: %d checks, %d failed\n", checks, fails);
	return fails ? 1 : 0;
}
