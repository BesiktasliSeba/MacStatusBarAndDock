// test-tileplace.m -- Mac test (Mac Catalyst: UIKit on the Mac) of a window let go at the screen's edge, statusbar/MSBDTilePlace.m itself (included below):
// its two switches, read again when they change, and the place a point means. Run by test-tileplace.sh.
#import <UIKit/UIKit.h>
#ifndef MSBD_TILE_DOMAIN
#define MSBD_TILE_DOMAIN "com.besiktasliseba.test-tileplace"
#endif
#include "../statusbar/MSBDTilePlace.m"

static int gFails, gChecks;
static void Check(BOOL ok, NSString *what) { gChecks++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static void Spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static void Switch(NSString *key, id value) {
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, CFSTR(MSBD_TILE_DOMAIN)); CFPreferencesAppSynchronize(CFSTR(MSBD_TILE_DOMAIN));
    notify_post(MSBD_TILE_DOMAIN "/prefsChanged"); for (int i = 0; i < 40 && gEdges >= 0; i++) Spin(0.05);   // (a busy Mac brings the word later)
}
static NSString *At(CGFloat x, CGFloat y, BOOL finger) {
    return MSBDTileNameAt(CGPointMake(x, y), (MSBDTileDesk){ .width = 1194, .height = 834, .top = 24, .bottom = 762, .bar = 24, .finger = finger }) ?: @"none";
}
int main(int argc, char **argv) { @autoreleasepool {
    Switch(@kMSBDTileEdgeKey, nil); Switch(@kMSBDTileMenuBarKey, nil);
    Check(!MSBDTileOn() && [At(0, 400, YES) isEqual:@"none"] && [At(600, 5, YES) isEqual:@"none"], @"never switched on: off, an ordinary drop everywhere");
    Switch(@kMSBDTileEdgeKey, @YES); Check(MSBDTileOn(), @"switched on while it runs: read again");
    Check([At(0, 400, YES) isEqual:@"left"] && [At(1193, 400, YES) isEqual:@"right"] && [At(0, 60, YES) isEqual:@"topleft"] && [At(1193, 750, YES) isEqual:@"bottomright"] && [At(600, 400, YES) isEqual:@"none"], @"the Window menu's names: halves, quarters, none in the open");
    Check([At(600, 5, YES) isEqual:@"fill"], @"the menu bar fills, with it, when never set");
    Check([At(8, 400, YES) isEqual:@"left"] && [At(8, 400, NO) isEqual:@"none"] && [At(1, 400, NO) isEqual:@"left"], @"a finger reaches the edge a little earlier than a pointer");
    Switch(@kMSBDTileMenuBarKey, @NO); Check([At(600, 5, YES) isEqual:@"none"] && [At(0, 400, YES) isEqual:@"left"], @"the menu bar's own switch off: the edges stay"); Switch(@kMSBDTileMenuBarKey, nil);
    Switch(@kMSBDTileEdgeKey, @NO); Check(!MSBDTileOn() && [At(600, 5, YES) isEqual:@"none"] && [At(0, 400, YES) isEqual:@"none"], @"switched off again: the menu bar does nothing either");
    printf("%d checks, %d failed\n", gChecks, gFails);
    CFPreferencesSetAppValue(CFSTR(kMSBDTileEdgeKey), NULL, CFSTR(MSBD_TILE_DOMAIN)); CFPreferencesAppSynchronize(CFSTR(MSBD_TILE_DOMAIN));
    return gFails ? 1 : 0;
} }
