// test-menuroom.m -- the room a menu, a card or About has after the iPad was turned (649), for test-menuroom.sh: the real measures (statusbar/MSBDMenuWindow.x).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
@interface UIScreen : NSObject @property (nonatomic) CGRect bounds; + (UIScreen *)mainScreen; @end @implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *s; if (!s) s = [UIScreen new]; return s; } @end
@interface UIView : NSObject @property (nonatomic) CGRect bounds; @end @implementation UIView @end
static UIView *gMenuWindow, *gMenuRotator, *gTV; static BOOL DMIsExtMenuHost(UIView *h) { return h && h == gTV; }
static long gOS; @interface Info : NSObject @end @implementation Info + (Info *)processInfo { static Info *i; if (!i) i = [Info new]; return i; } - (NSOperatingSystemVersion)operatingSystemVersion { return (NSOperatingSystemVersion){ gOS, 0, 0 }; } @end
#define NSProcessInfo Info
static const CGFloat kPanelPad = 6; static CGFloat gRoom; static UIView *DMMakeFitPanel(NSArray *i, CGFloat room) { gRoom = room; return nil; }
#define MSBD_MENU_BAR_SHARED static
#include "mr-real.inc"
static UIView *V(CGFloat w, CGFloat h) { UIView *v = [UIView new]; v.bounds = CGRectMake(0, 0, w, h); return v; }
int main(void) { @autoreleasepool {
    CGRect title = CGRectMake(20, 0, 60, 24);
    gOS = 15; gMenuWindow = V(834, 1194); [UIScreen mainScreen].bounds = CGRectMake(0, 0, 1194, 834); DMMakeBarMenuPanel(@[], gMenuWindow, title);
    Check(gRoom == 834 - 26 - 6, [NSString stringWithFormat:@"iPadOS 15, turned to landscape with no menu open: the next menu ends above the screen's edge (room %.0f of 834)", gRoom]);
    gMenuWindow = V(1194, 834); [UIScreen mainScreen].bounds = CGRectMake(0, 0, 834, 1194); DMMakeBarMenuPanel(@[], gMenuWindow, title);
    Check(gRoom == 1194 - 26 - 6, [NSString stringWithFormat:@"  ... turned back to portrait: the whole height is there for it (%.0f of 1194)", gRoom]);
    gTV = V(1920, 1080); DMMakeBarMenuPanel(@[], gTV, title); Check(gRoom == 1080 - 26 - 6, @"a menu on another display: that display's height, as before");
    gOS = 16; gMenuWindow = V(834, 1194); gMenuRotator = V(1194, 834); [UIScreen mainScreen].bounds = CGRectMake(0, 0, 1194, 834); DMMakeBarMenuPanel(@[], gMenuRotator, title); Check(gRoom == 834 - 26 - 6, @"iPadOS 16 and later: the turned container's height, as before");
    printf(fails ? "test-menuroom: %d FAILED\n" : "test-menuroom: all rows pass\n", fails); return fails ? 1 : 0;
} }
