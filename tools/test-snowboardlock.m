// test-snowboardlock.m -- Mac test (Mac Catalyst) of the Lock Screen notification strip's theme refresh: the real
// common/MacLockNotifView.h run as it is -- MLNotifThemeRefreshed empties the icon and pill-colour caches on SnowBoard's
// refreshComplete, so the strip asks each app's icon and colour again (macsettings/MacLockScreen.x calls it on that notification).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <notify.h>
#include <math.h>
static inline void MLTagOurs(CALayer *l) { (void)l; }   // (MacLockCoexist.h's tag: nothing to coexist with here)
#include "common/MacLockNotifView.h"

static int gGen, gAsked, fails;
static void ok(const char *what, BOOL yes) { printf("%s  %s\n", yes ? "PASS" : "FAIL", what); if (!yes) fails++; }
static id TestAppIcon(id self, SEL _cmd, NSString *bid, int format, CGFloat scale) {
    (void)self; (void)_cmd; (void)bid; (void)format; gAsked++;
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat];
    f.scale = scale > 0.5 ? scale : 1.0; f.opaque = YES;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(60, 60) format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [gGen ? [UIColor colorWithRed:0.1 green:0.8 blue:0.2 alpha:1] : [UIColor colorWithRed:0.9 green:0.1 blue:0.1 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, 60, 60));
    }];
}
static BOOL Green(UIImage *img) {
    CGImageRef cg = img.CGImage; if (!cg) return NO;
    unsigned char px[4] = { 0, 0, 0, 0 };
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = cs ? CGBitmapContextCreate(px, 1, 1, 8, 4, cs, kCGImageAlphaPremultipliedLast) : NULL;
    if (cs) CGColorSpaceRelease(cs);
    if (!c) return NO;
    CGContextDrawImage(c, CGRectMake(0, 0, 1, 1), cg);
    CGContextRelease(c);
    return px[3] > 128 && px[1] > px[0];
}

int main(void) {
    @autoreleasepool {
        SEL sel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
        if (!class_getClassMethod([UIImage class], sel))
            class_addMethod(object_getClass([UIImage class]), sel, (IMP)TestAppIcon, "@@:@id");
        NSString *sec = @"com.example.one";
        gAsked = 0;
        UIImage *a = MLNotifResolveIcon(sec, nil);
        ok("first look: the app's icon resolved and cached (asked once)", a != nil && !Green(a) && gAsked >= 1 && [MLNotifIconCache() objectForKey:sec] == a);
        BOOL darkA = NO;
        UIColor *colA = MLNotifBadgeColorForIcon(a, sec, &darkA);
        ok("  ... and its pill colour cached", colA != nil && [MLNotifColorCache() objectForKey:sec] != nil);
        gGen = 1;
        MLNotifThemeRefreshed();
        ok("SnowBoard's refreshComplete: both notification caches are emptied",
           [MLNotifIconCache() objectForKey:sec] == nil && [MLNotifColorCache() objectForKey:sec] == nil);
        gAsked = 0;
        UIImage *b = MLNotifResolveIcon(sec, nil);
        ok("  ... the icon is asked again (the theme's new one)", gAsked >= 1 && b != nil && b != a && Green(b));
        BOOL darkB = NO;
        UIColor *colB = MLNotifBadgeColorForIcon(b, sec, &darkB);
        ok("  ... and the pill colour is made from it again", colB != nil && ![colB isEqual:colA]);
    }
    printf("test-snowboardlock: %d failure(s)\n", fails);
    return fails ? 1 : 0;
}
