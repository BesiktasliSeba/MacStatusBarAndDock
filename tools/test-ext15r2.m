// test-ext15r2.m -- see test-ext15r2.sh. The iPadOS 15 desktop on an external display: rules cut out of
// statusbar/Ext15Desktop.m and run here:
//  - one scale for the bar, Dock, windows, pointer and the menus' own window (MSBExt15ScaleForWidth, MSBExt15MenuWindowBounds);
//  - a desktop built for one TV size is rebuilt when the TV's size is another (XTVSizeStale);
//  - the picture behind the desktop: Settings > Desktop > Desktop Picture when set, its dark version in Dark appearance, else None = the Home
//    Screen wallpaper (XTVPickDesktopPicture, with the shared allowed-places rule of common/DesktopWallpaper.h);
//  - an app's own TV scene with nothing in it is not shown (XOwnTVSceneShown);
//  - a remembered window frame that is the whole TV is not a window's frame (XTVFrameIsWholeTV).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include "DesktopWallpaper.h"
#include "TVRotation.h"
static int gTVTurn;   // (a display that stands upright: common/TVRotation.h)
static CGFloat gTVPoints;   // (the width in points the desktop was built for; 0: without a choice)

#include "one-r2.inc"

static int gFails, gChecks;
static void Check(BOOL ok, NSString *what) { gChecks++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static NSString *P(NSString *p) { return p ?: @"None"; }

int main(void) {
    @autoreleasepool {
        // ---- one scale ----
        struct { double w, want; } sc[] = { {3840, 1.5}, {1920, 1}, {2560, 1}, {1280, 1}, {2000, 1}, {5120, 2}, {0, 1} };   // (no choice: 2560 points where there are the pixels)
        for (unsigned i = 0; i < sizeof(sc) / sizeof(sc[0]); i++)
            Check(MSBExt15ScaleForWidth(sc[i].w) == sc[i].want, [NSString stringWithFormat:@"S%u a TV %.0f px wide: the desktop's scale is %.2fx (got %.2fx)", i + 1, sc[i].w, sc[i].want, MSBExt15ScaleForWidth(sc[i].w)]);
        // ---- the menus' window: the desktop's own scale, covering the TV exactly ----
        struct { CGSize tv; CGSize pts; double s; } mw[] = { {{3840, 2160}, {2560, 1440}, 1.5}, {{1920, 1080}, {1920, 1080}, 1}, {{1280, 720}, {1280, 720}, 1}, {{2560, 1440}, {2560, 1440}, 1} };
        for (unsigned i = 0; i < sizeof(mw) / sizeof(mw[0]); i++) {
            CGFloat s = 0; CGRect b = MSBExt15MenuWindowBounds(mw[i].tv, &s);
            BOOL ok = s == mw[i].s && CGSizeEqualToSize(b.size, mw[i].pts) && b.origin.x == 0 && b.origin.y == 0;
            BOOL covers = b.size.width * s == mw[i].tv.width && b.size.height * s == mw[i].tv.height;
            BOOL sameAsBar = s == MSBExt15ScaleForWidth(mw[i].tv.width);
            Check(ok && covers && sameAsBar, [NSString stringWithFormat:@"M%u menus on a %.0f x %.0f TV: window %.0f x %.0f pt at %.0fx, covering the TV, the bar's own scale", i + 1, mw[i].tv.width, mw[i].tv.height, b.size.width, b.size.height, s]);
        }
        {   // (2 Dec 19:15, the photo: a 246.5 pt wide menu on the 1920-wide desktop was 493 px, next to a 24 px bar)
            CGFloat s = 0; MSBExt15MenuWindowBounds(CGSizeMake(1920, 1080), &s);
            Check(246.5 * s == 246.5 && 24 * MSBExt15ScaleForWidth(1920) == 24, @"M5 on a 1920-wide desktop a 246.5 pt menu is 246.5 px beside the 24 px menu bar (in proportion)");
            CGFloat s4 = 0; MSBExt15MenuWindowBounds(CGSizeMake(3840, 2160), &s4);
            Check(246.5 * s4 == 369.75 && 24 * MSBExt15ScaleForWidth(3840) == 36, @"M6 on a 3840-wide desktop the same menu is 370 px beside the 36 px menu bar (in proportion)");
            gTVPoints = 1920; MSBExt15MenuWindowBounds(CGSizeMake(3840, 2160), &s4);
            Check(s4 == 2 && MSBExt15ScaleForWidth(3840) == 2, @"M8 a size chosen when the desktop was built: the menus and the bar follow it together");
            gTVPoints = 2560; MSBExt15MenuWindowBounds(CGSizeMake(1920, 1080), &s4);
            Check(s4 == 1 && MSBExt15ScaleForWidth(1920) == 1, @"M9 ... and a size that display has no pixels for is none");
            gTVPoints = 0;
            gTVPoints = 0; gTVTurn = 1; CGRect up = MSBExt15MenuWindowBounds(CGSizeMake(3840, 2160), &s4);
            Check(s4 == 1.5 && up.size.width == 1440 && up.size.height == 2560, @"M10 the display upright: the menus' window stands with the desktop, at the same scale"); gTVTurn = 0;
            Check(MSBExt15MenuWindowBounds(CGSizeMake(1920, 1080), NULL).size.width == 1920, @"M7 the scale is optional (no crash without it)");
        }
        // ---- the desktop follows the TV's size ----
        Check(XTVSizeStale(CGSizeMake(3840, 2160), CGSizeMake(1920, 1080)), @"F1 built for 3840 x 2160, the TV is 1920 x 1080 now (2 Dec 19:05): rebuilt");
        Check(XTVSizeStale(CGSizeMake(1920, 1080), CGSizeMake(3840, 2160)), @"F2 built for 1920 x 1080, the TV is 3840 x 2160 now: rebuilt");
        Check(!XTVSizeStale(CGSizeMake(1920, 1080), CGSizeMake(1920, 1080)), @"F3 same size: nothing");
        Check(XTVSizeStale(CGSizeMake(1920, 1080), CGSizeMake(1920, 1200)), @"F4 only the height changed: rebuilt");
        Check(!XTVSizeStale(CGSizeZero, CGSizeMake(1920, 1080)), @"F5 no desktop built: nothing");
        Check(!XTVSizeStale(CGSizeMake(1920, 1080), CGSizeZero), @"F6 the screen has no size (going away): nothing, the disconnect path handles it");
        Check(!XTVSizeStale(CGSizeMake(1920, 1080), CGSizeMake(1920.4, 1080)), @"F7 less than a pixel apart: nothing");
        // ---- the picture behind the desktop ----
        NSString *macDir = @"/var/mobile/Containers/Shared/AppGroup/0000/File Provider Storage/MacStatusBar&Dock/Wallpapers";
        BOOL (^allowed)(NSString *) = ^BOOL(NSString *p) { return MSBDWallpaperPathAllowedIn(p, macDir); };
        NSString *light = @"/Library/Wallpaper/Stills/iPad/7411.WWDC_2022_Light-768w-1024h@2x~ipad.wallpaper/7411.WWDC_2022_Light-768w-1024h@2x~ipad.heic";
        NSString *dark = @"/Library/Wallpaper/Stills/iPad/7411.WWDC_2022_Light-768w-1024h@2x~ipad.wallpaper/7411.WWDC_2022_Dark-768w-1024h@2x~ipad.heic";
        NSString *mac = [macDir stringByAppendingPathComponent:@"Monterey.heic"];
        NSString *photo = @"/var/jb/var/mobile/Library/Preferences/MacStatusBarAndDock-DesktopPicture-1764700000.jpg";
        NSString *library = @"/var/mobile/Media/DCIM/100APPLE/IMG_0001.HEIC";
        NSString *r;
#define PICK(n, l, d, dk, want, what) r = XTVPickDesktopPicture(l, d, dk, allowed); \
        Check((want) ? [r isEqualToString:(want)] : r == nil, [NSString stringWithFormat:@"%s %s: %@", n, what, P(r.lastPathComponent)])
        PICK("W1", light, nil, NO, light, "a picture set, Light appearance");
        PICK("W2", light, nil, YES, light, "a picture with no dark version, Dark appearance: the same picture");
        PICK("W3", light, dark, YES, dark, "a picture with a dark version, Dark appearance: the dark one");
        PICK("W4", light, dark, NO, light, "a picture with a dark version, Light appearance: the light one");
        PICK("W5", nil, nil, NO, nil, "Desktop Picture None, Light: the Home Screen wallpaper as before");
        PICK("W6", nil, nil, YES, nil, "Desktop Picture None, Dark: the Home Screen wallpaper as before");
        PICK("W7", @"", dark, YES, nil, "an empty light value: None");
        PICK("W8", nil, dark, YES, nil, "a dark picture alone is never shown (as SpringBoard reads it): None");
        PICK("W9", mac, nil, NO, mac, "a Mac Wallpapers picture (On My iPad)");
        PICK("W10", photo, nil, YES, photo, "the copy of a picture from Photos, in our preferences folder");
        PICK("W11", library, nil, NO, nil, "a path into the Photos library is not an allowed place: None, never read");
        PICK("W12", light, library, YES, light, "a dark value outside the allowed places: the light picture");
        PICK("W13", @"/Library/Wallpaper/../../var/mobile/x.jpg", nil, NO, nil, "a path with .. in it: None");
        PICK("W14", (NSString *)@42, nil, NO, nil, "a value that is not text: None");
        PICK("W15", @"none", nil, NO, nil, "the crash guard's \"none\": None");
        // ---- an app's own TV scene ----
        Check(!XOwnTVSceneShown(YES, 0), @"X1 an own TV scene with no layer in it (2 Dec 19:05, Clock): not shown, the desktop stays");
        Check(XOwnTVSceneShown(YES, 1), @"X2 an own TV scene the app draws into: shown");
        Check(XOwnTVSceneShown(NO, 0), @"X3 the layer count cannot be read: shown, as before");
        // ---- a remembered window frame ----
        Check(XTVFrameIsWholeTV(CGRectMake(0, 0, 1, 1)), @"R1 a remembered frame that is the whole TV: not a window's frame");
        Check(XTVFrameIsWholeTV(CGRectMake(0, 0, 3840.0 / 3840, 2160.0 / 2160)), @"R2 an old entry in 4K pixels of the whole TV: not a window's frame");
        Check(!XTVFrameIsWholeTV(CGRectMake(0.05, 0.10, 0.46, 0.50)), @"R3 a window's own frame: kept");
        Check(!XTVFrameIsWholeTV(CGRectMake(0, 0.03, 1, 0.90)), @"R4 a window zoomed to the area between bar and Dock: kept");
        printf("%d checks, %d failed\n", gChecks, gFails);
    }
    return gFails ? 1 : 0;
}
