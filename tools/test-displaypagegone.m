// test-displaypagegone.m: Settings > Displays > the page closes when the last display is unplugged, on the navigation stack Settings
// builds on iPadOS 15 to 17 (the page is the stack's entry) and on 18 (a hosting controller around the page is the entry). MSBDisplaysController's
// msb_follow is pasted from MSBDisplaysController.m as written (displaypagegone.inc) beside MSBSettingsStack.h, on stand-ins for UIKit's controllers.
// Built and run by tools/test-displaypagegone.sh. Exit 0 when every check passes.
#import <Foundation/Foundation.h>
static int fails = 0, checks = 0;
static void ok(BOOL c, NSString *what) { checks++; if (!c) fails++; printf("%s  %s\n", c ? "PASS" : "FAIL", what.UTF8String); }

@class UINavigationController;
@interface UIViewController : NSObject
@property (nonatomic, weak) UIViewController *parentViewController;
@property (nonatomic, strong) NSArray<UIViewController *> *childViewControllers;
@property (nonatomic, strong) UIViewController *presentedViewController;
- (void)dismissViewControllerAnimated:(BOOL)a completion:(id)c;
- (UINavigationController *)navigationController;
@end
@interface UINavigationController : UIViewController
@property (nonatomic, strong) NSMutableArray<UIViewController *> *viewControllers;
@property (nonatomic, assign) int pops;
- (UIViewController *)topViewController;
- (NSArray *)popToViewController:(UIViewController *)to animated:(BOOL)animated;
@end
@implementation UIViewController
- (void)dismissViewControllerAnimated:(BOOL)a completion:(id)c { self.presentedViewController = nil; }
- (UINavigationController *)navigationController {   // (as UIKit's: the nearest one up the parents)
	for (UIViewController *p = self.parentViewController; p; p = p.parentViewController) if ([p isKindOfClass:[UINavigationController class]]) return (UINavigationController *)p;
	return nil;
}
@end
@implementation UINavigationController
- (instancetype)init { if ((self = [super init])) _viewControllers = [NSMutableArray array]; return self; }
- (UIViewController *)topViewController { return _viewControllers.lastObject; }
- (NSArray *)popToViewController:(UIViewController *)to animated:(BOOL)animated {
	NSUInteger at = [_viewControllers indexOfObjectIdenticalTo:to];
	NSRange above = NSMakeRange(at + 1, _viewControllers.count - at - 1);
	NSArray *gone = [_viewControllers subarrayWithRange:above]; [_viewControllers removeObjectsInRange:above]; _pops++;   // (off the stack at once; still its children while they slide)
	return gone;
}
@end
#include "MSBSettingsStack.h"

@interface UIAlertController : UIViewController
@end
@implementation UIAlertController
@end
@interface UITableViewCell : NSObject
@end
@implementation UITableViewCell
@end
@interface MSBDisplaysPictureCell : UITableViewCell
@property (nonatomic) BOOL msb_dragging;
@end
@implementation MSBDisplaysPictureCell
@end
@interface MSBDisplaysSliderCell : MSBDisplaysPictureCell
@end
@implementation MSBDisplaysSliderCell
@end
@interface UITableView : NSObject
@property (nonatomic, strong) NSArray *visibleCells;
@end
@implementation UITableView
@end
enum { PSGroupCell = 0, PSButtonCell = 13 };
@interface PSSpecifier : NSObject
@property (nonatomic) int cellType;
@end
@implementation PSSpecifier
@end

// ---- SpringBoard's word and the page's rows ----
static uint64_t gWord;
#define MSBDDisplayWord() gWord
#define MSBDDisplayThere() (gWord == 1)
static BOOL MSBDispTyping(id page) { return NO; }   // (nobody types a name here: test-displaynames.sh)
static bool MSBDDisplayPageCloses(bool seenThere, uint64_t word) { return seenThere && word != 1; }   // (common/DisplayPresent.h, tested by test-displaypresent.sh)
@interface MSBDisplaysController : UIViewController { @public id _specifiers; BOOL _seenThere, _closing; NSString *_drawn; int rows, reloads; }
@property (nonatomic, strong) UITableView *table;
@end
@implementation MSBDisplaysController
- (NSArray *)msb_rows { _drawn = [NSString stringWithFormat:@"%d", rows]; return @[]; }
- (void)msb_refresh:(PSSpecifier *)s {}
- (void)msb_show { reloads++; }
#include "displaypagegone.inc"
@end

// A stack with a page under it, the display's page (depth: how many controllers hold it) and, when asked, a page over it
static UINavigationController *Stack(MSBDisplaysController *page, int depth, BOOL covered) {
	UINavigationController *nav = [UINavigationController new];
	UIViewController *under = [UIViewController new]; under.parentViewController = nav; [nav.viewControllers addObject:under];
	UIViewController *entry = page;
	for (int i = 0; i < depth; i++) { UIViewController *h = [UIViewController new]; h.childViewControllers = @[entry]; entry.parentViewController = h; entry = h; }
	entry.parentViewController = nav; [nav.viewControllers addObject:entry];
	if (covered) { UIViewController *over = [UIViewController new]; over.parentViewController = nav; [nav.viewControllers addObject:over]; }
	return nav;
}
int main(void) {
	@autoreleasepool {
		NSArray *shapes = @[@"15-17 (the page is the entry)", @"18 (inside its hosting controller)", @"18 (hosted, two deep)"];
		for (int depth = 0; depth < 3; depth++) {
			NSString *s = shapes[depth];
			MSBDisplaysController *p = [MSBDisplaysController new]; p->_specifiers = @[];
			UINavigationController *nav = Stack(p, depth, NO);
			gWord = 1; p->rows = 1;
			[p msb_follow]; [p msb_follow];
			ok(nav.pops == 0 && p->reloads == 1, [s stringByAppendingString:@": the display is there: the page stays and shows the change, once"]);
			gWord = 0;
			[p msb_follow];
			ok(nav.pops == 1 && nav.viewControllers.count == 1 && p->reloads == 1, [s stringByAppendingString:@": unplugged: the page closes, once"]);
			p->rows = 2;
			[p msb_follow]; [p msb_follow];   // (the other notifications, while the page slides away)
			ok(nav.pops == 1 && nav.viewControllers.count == 1 && p->reloads == 1, [s stringByAppendingString:@": more notices while it closes take no other page off and draw nothing new"]);
			gWord = 1;
			p = [MSBDisplaysController new];
			nav = Stack(p, depth, YES);
			[p msb_follow];
			nav.presentedViewController = [UIAlertController new];
			gWord = 0;
			[p msb_follow];
			ok(nav.pops == 1 && nav.viewControllers.count == 1 && !nav.presentedViewController, [s stringByAppendingString:@": unplugged with one of its own pages and a question over it: all of it closes"]);
			p = [MSBDisplaysController new];
			nav = Stack(p, depth, NO);
			[p msb_follow];
			ok(nav.pops == 0 && nav.viewControllers.count == 2, [s stringByAppendingString:@": opened by an old link with no display there: the page stays"]);
		}
		MSBDisplaysController *p = [MSBDisplaysController new]; p->_specifiers = @[];
		gWord = 1; [p msb_follow]; gWord = 0; p->rows = 3; [p msb_follow];
		ok(p->reloads == 2, @"in no stack: nothing to close, the rows are read again");
		MSBDisplaysPictureCell *c = [MSBDisplaysPictureCell new]; c.msb_dragging = YES;
		p.table = [UITableView new]; p.table.visibleCells = @[c]; p->rows = 4;
		[p msb_follow];
		ok(p->reloads == 2, @"a finger drags the display: the rows wait");
	}
	printf("test-displaypagegone: %d checks, %d failed\n", checks, fails);
	return fails ? 1 : 0;
}
