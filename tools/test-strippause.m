// test-strippause.m: when Settings says that Recent Apps with Left-Edge Swipe is paused (common/StripPause.h), on made-up stored settings.
// Built and run by test-strippause.sh. The preferences are a dictionary of this program: nothing of the machine is read or written.
#import <Foundation/Foundation.h>
static NSMutableDictionary *gStored;
static CFPropertyListRef TCopyValue(CFStringRef key, CFStringRef domain, CFStringRef user, CFStringRef host) {
    (void)user; (void)host;
    return [(__bridge NSString *)domain isEqualToString:@"bar"] ? CFBridgingRetain(gStored[(__bridge NSString *)key]) : NULL;
}
static Boolean TSynchronize(CFStringRef domain, CFStringRef user, CFStringRef host) { (void)domain; (void)user; (void)host; return true; }
#define CFPreferencesCopyValue TCopyValue
#define CFPreferencesSynchronize TSynchronize
#include "StripPause.h"
static int gFail;
#define CHECK(c, t) do { BOOL ok_ = (c); printf("%s  %s\n", ok_ ? "PASS" : "FAIL", t); if (!ok_) gFail++; } while (0)
static BOOL Paused(id slow, id on, NSString *build) {
    gStored = [NSMutableDictionary dictionary];
    if (slow) gStored[@"smStripEndSlowBuild"] = slow;
    if (on) gStored[@"smStripSwipe"] = on;
    return MSBDStripPaused(CFSTR("bar"), build);
}
int main(void) {
    @autoreleasepool {
        CHECK(Paused(@"20G75", @YES, @"20G75"), "stopped on this build, the switch on: Settings says it is paused");
        CHECK(!Paused(nil, @YES, @"20G75"), "nothing kept: nothing said");
        CHECK(!Paused(@"20G75", @NO, @"20G75"), "the switch off: nothing said");
        CHECK(!Paused(@"20G75", nil, @"20G75"), "never switched on: nothing said");
        CHECK(!Paused(@"20G75", @YES, @"21F90"), "kept on another build of iPadOS: it works again, nothing said");
        CHECK(!Paused(@"20G75", @1, @"20G75"), "a number is no switch, as SpringBoard reads it");
        CHECK(!Paused(@20, @YES, @"20G75") && !Paused(@"", @YES, @""), "nonsense kept, or no build known: nothing said");
        NSString *f = MSBDStripPauseFooter(@"One.\n\nTwo.");
        CHECK([f isEqualToString:@MSBD_STRIP_PAUSE_TEXT "\n\nOne.\n\nTwo."], "said first, the group's own sentences after it");
        CHECK([MSBDStripPauseFooter(nil) isEqualToString:@MSBD_STRIP_PAUSE_TEXT], "a group without a footer: the line alone");
    }
    return gFail ? 1 : 0;
}
