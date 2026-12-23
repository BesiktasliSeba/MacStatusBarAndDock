// test-displaypagegone.m: Settings > Desktop > Displays > a display's page closes when its display is unplugged, on the navigation stack Settings
// builds on iPadOS 15 to 17 (the page is the stack's entry) and on 18 (a hosting controller around the page is the entry). MSBDisplayListController's
// msb_follow is pasted from MSBRootListController.m as written (displaypagegone.inc) beside MSBSettingsStack.h, on stand-ins for UIKit's controllers.
// Built and run by tools/test-displaypagegone.sh. Exit 0 when every check passes.
#import <Foundation/Foundation.h>
static int fails = 0, checks = 0;
static void ok(BOOL c, NSString *what) { checks++; if (!c) fails++; printf("%s  %s\n", c ? "PASS" : "FAIL", what.UTF8String); }

@class UINavigationController;
@interface UIViewController : NSObject
@property (nonatomic, weak) UIViewController *parentViewController;
@property (nonatomic, strong) NSArray<UIViewController *> *childViewControllers;
- (UINavigationController *)navigationController;
@end
@interface UINavigationController : UIViewController
@property (nonatomic, strong) NSMutableArray<UIViewController *> *viewControllers;
@property (nonatomic, assign) int pops;
- (UIViewController *)topViewController;
- (UIViewController *)popViewControllerAnimated:(BOOL)animated;
@end
@implementation UIViewController
- (UINavigationController *)navigationController {   // (as UIKit's: the nearest one up the parents)
	for (UIViewController *p = self.parentViewController; p; p = p.parentViewController) if ([p isKindOfClass:[UINavigationController class]]) return (UINavigationController *)p;
	return nil;
}
@end
@implementation UINavigationController
- (instancetype)init { if ((self = [super init])) _viewControllers = [NSMutableArray array]; return self; }
- (UIViewController *)topViewController { return _viewControllers.lastObject; }
- (UIViewController *)popViewControllerAnimated:(BOOL)animated {
	if (_viewControllers.count < 2) return nil;
	UIViewController *top = _viewControllers.lastObject; [_viewControllers removeLastObject]; _pops++;   // (off the stack at once; still its child while it slides)
	return top;
}
@end
#include "MSBSettingsStack.h"

// ---- the display store and the page's rows ----
static NSSet *gConnected;
static NSDictionary *MSBDDispStoreAll(void) { return @{}; }
static NSArray *MSBDDispStoreConnected(NSDictionary *all) { return gConnected.allObjects; }
@interface MSBDisplayListController : UIViewController { @public id _specifiers; NSString *_display; int reloads; }
@end
@implementation MSBDisplayListController
- (void)reloadSpecifiers { reloads++; }
#include "displaypagegone.inc"
@end

// A stack with a page under it, the display's page (depth: how many controllers hold it) and, when asked, a page over it
static UINavigationController *Stack(MSBDisplayListController *page, int depth, BOOL covered) {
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
			MSBDisplayListController *p = [MSBDisplayListController new]; p->_display = @"TV";
			UINavigationController *nav = Stack(p, depth, NO);
			gConnected = [NSSet setWithObjects:@"TV", @"iPad", nil];
			[p msb_follow];
			ok(nav.pops == 0 && p->reloads == 1, [s stringByAppendingString:@": the display is there: the page stays and shows the change"]);
			gConnected = [NSSet setWithObject:@"iPad"];
			[p msb_follow];
			ok(nav.pops == 1 && nav.viewControllers.count == 1 && p->reloads == 1, [s stringByAppendingString:@": unplugged: the page closes, once"]);
			[p msb_follow]; [p msb_follow];   // (the other two notifications, while the page slides away)
			ok(nav.pops == 1 && nav.viewControllers.count == 1, [s stringByAppendingString:@": more notices while it closes take no other page off"]);
			p = [MSBDisplayListController new]; p->_display = @"TV";
			nav = Stack(p, depth, YES);
			[p msb_follow];
			ok(nav.pops == 0 && nav.viewControllers.count == 3, [s stringByAppendingString:@": unplugged with another page over it: that page stays"]);
		}
		MSBDisplayListController *p = [MSBDisplayListController new]; p->_display = @"TV";
		[p msb_follow];
		ok(p->reloads == 1, @"in no stack: nothing to close, the rows are read again");
	}
	printf("test-displaypagegone: %d checks, %d failed\n", checks, fails);
	return fails ? 1 : 0;
}
