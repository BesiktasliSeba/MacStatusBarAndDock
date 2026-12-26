// test-nativenext.m -- which window of ours becomes the active one when the active one goes (646), for test-nativenext.sh (statusbar/MSBDNativeWindowFinder.m,
// direct-linked, Mac Catalyst): the front one that is on the screen; none in the Dock, none on its way there.
#import "MSBDNativeTestStubs.h"
#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gNativeActive (*MSBDNativeActivePtr())
static int fails; static void Check(NSString *want, NSString *what) { NSString *got = gNativeActive.title ?: @"none"; BOOL ok = [got isEqual:want]; printf("%s  %s%s\n", ok ? "PASS" : "FAIL", what.UTF8String, ok ? "" : [NSString stringWithFormat:@" (got %@, wanted %@)", got, want].UTF8String); if (!ok) fails++; }
static DMNativeWindow *a, *b, *c;
static void Three(void) {   // (A and B open, C in front of them and active)
    for (DMNativeWindow *w in [gNativeWindows copy]) { w.onClose = nil; [w removeFromSuperview]; } [gNativeWindows removeAllObjects]; gNativeActive = nil;
    a = [[DMNativeWindow alloc] initWithTitle:@"A" frame:CGRectMake(20, 40, 300, 200)]; b = [[DMNativeWindow alloc] initWithTitle:@"B" frame:CGRectMake(120, 80, 300, 200)]; c = [[DMNativeWindow alloc] initWithTitle:@"C" frame:CGRectMake(220, 120, 300, 200)];
    [a show]; [b show]; [c show];
}
int main(void) {
    @autoreleasepool {
        gNativeWindows = [NSMutableArray array]; gNativeLayer = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds]; gNativeRotator = [[UIView alloc] initWithFrame:gNativeLayer.bounds]; [gNativeLayer addSubview:gNativeRotator];
        Three(); Check(@"C", @"three windows, the last one is active"); [c close]; Check(@"B", @"it is closed: the one below it is active, as before");
        Three(); b.dm_wasMinimized = YES; b.hidden = YES; [c close]; Check(@"A", @"closed with the one below it in the Dock: the next one that is open is active, it does not go behind the apps");
        Three(); b.dm_wasMinimized = YES; [c close]; Check(@"A", @"closed while the one below it is on its way into the Dock: never that one");
        Three(); b.dm_wasMinimized = YES; [c dm_minimizeNow]; Check(@"A", @"minimized at once while the one below it is on its way there: never that one");
        Three(); a.dm_wasMinimized = b.dm_wasMinimized = YES; a.hidden = b.hidden = YES; [c close]; Check(@"none", @"closed with all the others in the Dock: none, the apps have the keys, as before");
        printf(fails ? "test-nativenext: %d FAILED\n" : "test-nativenext: all rows pass\n", fails); return fails ? 1 : 0;
    }
}
