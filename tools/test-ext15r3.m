// test-ext15r3.m -- see test-ext15r3.sh. The iPadOS 15 desktop on an external display: the rules cut out of statusbar/Ext15Desktop.m,
// run on the Mac. UIKit's UITraitCollection has a stand-in here with UIKit's own merge rule (a later collection's SPECIFIED traits win; an
// unspecified display scale is 0), and CADisplayMode one that answers width, height, refreshRate and description as the real one does.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <math.h>
#include <notify.h>
#include "Ext15Engine.h"

typedef NS_ENUM(NSInteger, UIUserInterfaceStyle) { UIUserInterfaceStyleUnspecified = 0, UIUserInterfaceStyleLight = 1, UIUserInterfaceStyleDark = 2 };
@interface UITraitCollection : NSObject
@property (nonatomic) CGFloat displayScale;
@property (nonatomic) UIUserInterfaceStyle userInterfaceStyle;
+ (instancetype)traitCollectionWithTraitsFromCollections:(NSArray<UITraitCollection *> *)list;
+ (instancetype)traitCollectionWithUserInterfaceStyle:(UIUserInterfaceStyle)style;
@end
@implementation UITraitCollection
+ (instancetype)traitCollectionWithTraitsFromCollections:(NSArray<UITraitCollection *> *)list {
    UITraitCollection *t = [UITraitCollection new];
    for (UITraitCollection *c in list) { if (c.displayScale > 0) t.displayScale = c.displayScale; if (c.userInterfaceStyle != UIUserInterfaceStyleUnspecified) t.userInterfaceStyle = c.userInterfaceStyle; }
    return t;
}
+ (instancetype)traitCollectionWithUserInterfaceStyle:(UIUserInterfaceStyle)style { UITraitCollection *t = [UITraitCollection new]; t.userInterfaceStyle = style; return t; }
@end
static UITraitCollection *T(CGFloat scale, UIUserInterfaceStyle style) { UITraitCollection *t = [UITraitCollection new]; t.displayScale = scale; t.userInterfaceStyle = style; return t; }

@interface TMode : NSObject
@property (nonatomic) long width, height;
@property (nonatomic) double refreshRate;
@property (nonatomic, copy) NSString *fmt;
@end
@implementation TMode
- (NSString *)description { return [NSString stringWithFormat:@"<CADisplayMode %ld x %ld fmt:%@>", self.width, self.height, self.fmt]; }
@end
static TMode *M(long w, long h, double hz, NSString *fmt) { TMode *m = [TMode new]; m.width = w; m.height = h; m.refreshRate = hz; m.fmt = fmt; return m; }

// The lock reader's surroundings (58m): SpringBoard's lock screen manager as the real code asks for it (by name, +sharedInstance,
// -isUILocked), which can also be missing, be an object without that method, or throw; the lock state word (notify_get_state, stood in);
// and what the desktop does at a change (XLockChanged, stood in after the cut-out code: it sets gTVLocked first, as the real one does).
static BOOL tNoManager, tOtherManager, tManagerThrows, tUILocked; static int tUIAsked;
@interface TOtherManager : NSObject
@end
@implementation TOtherManager
@end
@interface SBLockScreenManager : NSObject
+ (id)sharedInstance;
- (BOOL)isUILocked;
@end
@implementation SBLockScreenManager
+ (id)sharedInstance {
    static SBLockScreenManager *one; static TOtherManager *other;
    if (tManagerThrows) @throw [NSException exceptionWithName:@"TLockManager" reason:@"asked too early" userInfo:nil];
    if (tNoManager) return nil;
    if (tOtherManager) { if (!other) other = [TOtherManager new]; return other; }
    if (!one) one = [SBLockScreenManager new];
    return one;
}
- (BOOL)isUILocked { tUIAsked++; return tUILocked; }
@end
static BOOL tWordKnown; static uint64_t tWord; static int tWordRead;
static uint32_t TNotifyGetState(int tok, uint64_t *st) { tWordRead++; if (!tWordKnown) return NOTIFY_STATUS_FAILED; *st = tWord; return NOTIFY_STATUS_OK; }
#define notify_get_state TNotifyGetState
static void XLockChanged(BOOL locked, NSString *why);
#ifndef TEST_OLD_LOCK
static BOOL gLockByCover;
#endif
static BOOL tCover; static BOOL MSBDCoreCoverSheetShown(void) { return tCover; }

#include "one-r3.inc"

static int tChanges; static NSString *tLastWhy;
static void XLockChanged(BOOL locked, NSString *why) { gTVLocked = locked; tChanges++; tLastWhy = why; }

static int gFails, gChecks;
static void Check(BOOL ok, NSString *what) { gChecks++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }

int main(int argc, char **argv) {
    @autoreleasepool {
        (void)argc; (void)argv;
        printf("-- the TV screen's override traits (60b B4: never the style alone)\n");
        {
            UITraitCollection *r = XTVOverrideTraits(nil, T(1, UIUserInterfaceStyleLight), UIUserInterfaceStyleDark);
            Check(r && r.displayScale == 1 && r.userInterfaceStyle == UIUserInterfaceStyleDark, @"no override yet: the screen's own traits with the iPad's style (display scale kept)");
            r = XTVOverrideTraits(T(0, UIUserInterfaceStyleLight), T(2, UIUserInterfaceStyleLight), UIUserInterfaceStyleDark);
            Check(r && r.displayScale == 2 && r.userInterfaceStyle == UIUserInterfaceStyleDark, @"a style-only override left by an older build: replaced by the screen's own traits + style");
            r = XTVOverrideTraits(T(2, UIUserInterfaceStyleLight), T(1, UIUserInterfaceStyleLight), UIUserInterfaceStyleDark);
            Check(r && r.displayScale == 2 && r.userInterfaceStyle == UIUserInterfaceStyleDark, @"a complete override that is there: kept, with the style");
            Check(XTVOverrideTraits(nil, T(0, UIUserInterfaceStyleLight), UIUserInterfaceStyleDark) == nil, @"a screen whose display scale reads 0: no override at all");
            Check(XTVOverrideTraits(nil, nil, UIUserInterfaceStyleDark) == nil, @"no traits to start from: no override");
        }
        printf("-- rest: locked or screen off (60b S2 / S7, 60c B1)\n");
        {
            // (the rule: uiKnown, uiLocked, stateKnown, state)
            Check(!XTVLockedFrom(YES, NO, YES, 1), @"the word reads 1, SpringBoard answers \"unlocked\" (a respring that skipped the Lock Screen, 4 Dec): NOT locked");
            Check(XTVLockedFrom(NO, NO, YES, 1), @"the word reads 1, SpringBoard gives no answer: locked");
            Check(XTVLockedFrom(YES, YES, YES, 0) && XTVLockedFrom(YES, YES, NO, 0), @"the word reads 0 or cannot be read, SpringBoard answers \"locked\": locked");
            Check(XTVLockedFrom(YES, YES, YES, 1) && !XTVLockedFrom(YES, NO, YES, 0) && !XTVLockedFrom(YES, NO, NO, 0), @"the word and SpringBoard agree: as they say");
            Check(!XTVLockedFrom(NO, NO, YES, 0) && !XTVLockedFrom(NO, NO, NO, 0) && !XTVLockedFrom(NO, NO, NO, 1), @"no answer from SpringBoard: the word decides, and a word that could not be read does not count");
            Check(XTVWatchesRun(YES, NO, NO), @"a desktop up, unlocked, screen on: the watches run");
            Check(!XTVWatchesRun(YES, YES, NO) && !XTVWatchesRun(YES, NO, YES) && !XTVWatchesRun(YES, YES, YES), @"locked or screen off: no watch runs");
            Check(!XTVWatchesRun(NO, NO, NO), @"no desktop (unplugged, switched off): no watch runs");
            (void)gTVBlanked;
        }
        printf("-- locked: SpringBoard's own answer first, the lock state word only without one (58m: the TV stayed black after a respring that skipped the Lock Screen)\n");
        {
            NSString *how = nil; BOOL known = NO, ui;
            // (the reader, through the real asker of SpringBoard: its manager answers)
            gLockTok = 7; tNoManager = tOtherManager = tManagerThrows = NO; tWordKnown = YES;
            tUILocked = NO; tWord = 1; ui = XTVUILocked(&known);
            Check(known && !ui, @"SpringBoard's lock screen manager answers \"unlocked\": known, not locked");
            Check(!XTVLockedNow(&how) && [how isEqualToString:@"SpringBoard says unlocked, the lock state word reads 1"], [NSString stringWithFormat:@"the start after a respring that skipped the Lock Screen: not locked, the desktop is shown (%@)", how]);
            tUILocked = YES; tWord = 0; ui = XTVUILocked(&known);
            Check(known && ui && XTVLockedNow(&how) && [how isEqualToString:@"SpringBoard says locked, the lock state word reads 0"], [NSString stringWithFormat:@"the Lock Screen up while the word reads 0: locked (%@)", how]);
            // (no answer from SpringBoard: no manager, an object without -isUILocked, a throw)
            tUILocked = NO; tNoManager = YES; tWord = 1; ui = XTVUILocked(&known);
            Check(!known && !ui && XTVLockedNow(&how) && [how isEqualToString:@"SpringBoard says nothing, the lock state word reads 1"], [NSString stringWithFormat:@"no lock screen manager, the word reads 1: locked (%@)", how]);
            tWord = 0; Check(!XTVLockedNow(NULL), @"no lock screen manager, the word reads 0: not locked");
            tNoManager = NO; tOtherManager = YES; tUILocked = YES; tWord = 1; ui = XTVUILocked(&known);
            Check(!known && !ui && XTVLockedNow(NULL), @"a manager that has no -isUILocked gives no answer: the word (1) decides, locked");
            tWord = 0; Check(!XTVLockedNow(NULL), @"... and with the word at 0: not locked");
            tOtherManager = NO; tManagerThrows = YES; tWord = 1; ui = XTVUILocked(&known);
            Check(!known && !ui && XTVLockedNow(NULL), @"a manager that throws gives no answer: the word (1) decides, locked");
            tManagerThrows = NO; tUILocked = NO;
            // (a word that cannot be read never counts; without a token it is not even read)
            tNoManager = YES; tWordKnown = NO; tWord = 1;
            Check(!XTVLockedNow(&how) && [how isEqualToString:@"SpringBoard says nothing, the lock state word cannot be read"], @"no answer and a word that cannot be read: not locked");
            tWordKnown = YES; gLockTok = 0; int read = tWordRead;
            Check(!XTVLockedNow(NULL) && tWordRead == read, @"no token yet (the watch has not registered): the word is not read and does not count");
            gLockTok = 7; tNoManager = NO;

            // (the notices, in the order of 4 Dec and after it: a look each time, SpringBoard asked each time, the desktop told of changes only)
            tUILocked = NO; tWord = 1; gTVLocked = XTVLockedNow(NULL); tChanges = 0; tLastWhy = nil;
            Check(!gTVLocked, @"the start after the respring: SpringBoard says unlocked, the word still reads 1 -> the desktop is shown at once");
            int asked = tUIAsked; XLockLook(@"lockstate");
            Check(tChanges == 0 && !gTVLocked && tUIAsked == asked + 1, @"a notice while nothing changed: SpringBoard is asked, the desktop is told nothing");
            tUILocked = YES; asked = tUIAsked; XLockLook(@"lockstate");   // (a real lock: the word read 1 before it and reads 1 after it)
            Check(tChanges == 1 && gTVLocked && tUIAsked == asked + 1 && [tLastWhy isEqualToString:@"lockstate"], @"the first real lock after that respring (the word was 1 already): SpringBoard is asked again at the notice -> hidden");
            XLockLook(@"lockstate");
            Check(tChanges == 1 && gTVLocked, @"a second notice of the same lock: nothing more");
            tUILocked = NO; tWord = 0; XLockLook(@"lockstate");
            Check(tChanges == 2 && !gTVLocked, @"the unlock: shown again");
            tWord = 1; XLockLook(@"lockstate");
            Check(tChanges == 2 && !gTVLocked, @"a notice whose word says 1 while SpringBoard says unlocked (a stale word, or one posted by another process): stays shown");
            tUILocked = YES; XLockLook(@"lockstate"); tWord = 0; XLockLook(@"lockstate");
            Check(tChanges == 3 && gTVLocked, @"locked, then a notice whose word says 0 while the Lock Screen is up: stays hidden (privacy)");
            tNoManager = YES; XLockLook(@"lockstate");
            Check(tChanges == 4 && !gTVLocked, @"SpringBoard gives no answer at a notice: the word (0) decides");
            tWord = 1; XLockLook(@"lockstate");
            Check(tChanges == 5 && gTVLocked, @"... and the word at 1: locked");
            tNoManager = NO; tUILocked = NO; tWord = 0; gTVLocked = NO; tChanges = 0;
            // (677: an iPad without a passcode, 15.6.1: SpringBoard says "unlocked" also behind its Lock Screen)
            tCover = YES; XLockLook(@"the screen"); Check(tChanges == 0 && !gTVLocked, @"no passcode, Notification Center pulled down in use (the word reads 0): the desktop stays");
            tWord = 1; XLockLook(@"lockstate"); Check(tChanges == 1 && gTVLocked && gLockByCover, @"  ... the Lock Screen comes (the word reads 1): the TV's desktop and its windows are hidden");
            tCover = NO; XLockLook(@"the Lock Screen"); Check(tChanges == 2 && !gTVLocked, @"  ... it goes: shown again, also with no notice and the word still at 1");
            tWord = 0; gTVLocked = NO;
        }
        printf("-- unknown TVs: SDR at the TV's own refresh rate (60b S8)\n");
        {
            Check(XModeDescIsHDR(@"<CADisplayMode 1920 x 1080 fmt:YCbCr422_PQ_12bit range:limited>") && XModeDescIsHDR(@"fmt:YCbCr420_HLG_10bit") && XModeDescIsHDR(@"fmt:DolbyVision"), @"PQ, HLG and Dolby Vision formats are HDR");
            Check(!XModeDescIsHDR(@"<CADisplayMode 1920 x 1080 fmt:YCbCr444_8bit range:limited>") && !XModeDescIsHDR(@"fmt:RGB_8bit range:full") && !XModeDescIsHDR(@"fmt:YCbCr420_8bit range:limited"), @"8-bit RGB / YCbCr formats are not");
            TMode *pq60 = M(1920, 1080, 60, @"YCbCr422_PQ_12bit range:limited"), *sdr24 = M(1920, 1080, 24, @"YCbCr444_8bit range:limited"), *sdr30 = M(1920, 1080, 30, @"YCbCr444_8bit range:limited"),
                  *sdr60 = M(1920, 1080, 60, @"YCbCr444_8bit range:limited"), *rgb60 = M(1920, 1080, 60, @"RGB_8bit range:full"), *sdr50 = M(1920, 1080, 50, @"YCbCr444_8bit range:limited");
            NSArray *all = @[pq60, sdr24, sdr30, sdr60, rgb60, sdr50];
            TMode *pref60 = M(1920, 1080, 60, @"RGB_8bit range:full"), *cur = M(1280, 720, 60, @"RGB_8bit range:full");
            Check(XResPreferSDR(all, pq60, cur, pref60, 1920, 1080, @"fmt:RGB_8bit", @"fmt:RGB_8bit") == rgb60, @"an HDR (PQ) pick with an SDR 60 Hz mode listed: the SDR one, in the preferred mode's format");
            Check(XResPreferSDR(all, sdr24, cur, pref60, 1920, 1080, nil, nil) == sdr60, @"a 24 Hz pick with a 60 Hz mode of the same description listed: the 60 Hz one");
            Check(XResPreferSDR(all, sdr30, cur, pref60, 1920, 1080, nil, nil) == sdr60, @"a 30 Hz pick: the 60 Hz one");
            Check(XResPreferSDR(all, sdr60, cur, M(1920, 1080, 50, @"YCbCr444_8bit range:limited"), 1920, 1080, nil, nil) == sdr50, @"the TV's own rate is 50 Hz (its preferred mode's): the 50 Hz mode, not the 60 Hz one");
            Check(XResPreferSDR(all, rgb60, cur, pref60, 1920, 1080, nil, nil) == rgb60, @"a pick that is already SDR at the TV's rate stays");
            Check(XResPreferSDR(@[pq60], pq60, cur, pref60, 1920, 1080, nil, nil) == pq60, @"a TV that lists only HDR at that size: the pick stays (nothing better to ask for)");
            Check(XResPreferSDR(all, nil, cur, pref60, 1920, 1080, nil, nil) == nil, @"no pick: none made up");
            TMode *noRate = (TMode *)[NSObject new];   // (a mode object without refreshRate: read as "not known", never as 0 Hz = wrong)
            Check(XModeHz(noRate) == 0 && XModeHz(sdr50) == 50, @"a refresh rate that cannot be read is 'not known'");
            TMode *k420 = M(3840, 2160, 60, @"YCbCr420_8bit range:limited"), *krgb = M(3840, 2160, 60, @"RGB_8bit range:full"), *kpq = M(3840, 2160, 60, @"YCbCr420_PQ_10bit range:limited"), *k30 = M(3840, 2160, 30, @"RGB_8bit range:full");
            NSArray *tv4k = @[krgb, kpq, k420, k30, sdr60];
            Check(XResPreferSDR(tv4k, kpq, sdr60, kpq, 3840, 2160, @"fmt:YCbCr444_8bit", @"fmt:YCbCr420_PQ_10bit") == k420, @"at 4K: the SDR 4:2:0 60 Hz mode (never PQ, never the 30 Hz one)");
            NSArray *low420 = @[pq60, M(1920, 1080, 60, @"YCbCr420_8bit range:limited"), sdr60];
            Check(XResPreferSDR(low420, pq60, cur, pref60, 1920, 1080, @"fmt:YCbCr420_8bit", nil) == sdr60, @"below 4K a 4:2:0 mode is the last choice, also when it is the current format");
            NSString *why = nil;
            id got = XResPick(tv4k, sdr60, kpq, NO, nil, &why);
            Check(got == k420, [NSString stringWithFormat:@"XResPick, full on a 4K TV whose preferred mode is PQ: its SDR twin, which needs no more of the link: %@ (%@)", [got description], why]);
            got = XResPick(tv4k, sdr60, kpq, NO, [kpq description], &why);
            Check(got == k420, @"XResPick: the TV's own first-seen mode is the way back, its SDR twin when it is HDR");
            NSArray *tv1080 = @[pq60, sdr24, sdr60, rgb60];
            got = XResPick(tv1080, k420, M(1920, 1080, 60, @"YCbCr422_PQ_12bit range:limited"), NO, nil, &why);
            Check(got == sdr60 || got == rgb60, [NSString stringWithFormat:@"XResPick, full on a 1080p TV whose preferred mode is listed as PQ: an SDR 60 Hz mode (%@)", [got description]]);
        }
        printf("-- remembered window frames (60c B1: ext15Frames)\n");
        {
            CGRect f = CGRectZero;
            Check(XTVFrameFractions(CGRectMake(192, 108, 960, 540), CGSizeMake(1920, 1080), &f) && fabs(f.origin.x - 0.1) < 1e-9 && fabs(f.size.width - 0.5) < 1e-9, @"a window on a 1920 x 1080 desktop: its fractions");
            Check(!XTVFrameFractions(CGRectMake(192, 108, 960, 540), CGSizeZero, &f), @"a desktop without a size (taken down): nothing stored");
            Check(!XTVFrameFractions(CGRectMake(NAN, 0, 960, 540), CGSizeMake(1920, 1080), &f) && !XTVFrameFractions(CGRectMake(0, 0, INFINITY, 540), CGSizeMake(1920, 1080), &f), @"a frame that is not finite: nothing stored");
            Check(!XTVFrameFractions(CGRectMake(192, 108, 3840, 540), CGSizeMake(1920, 1080), &f), @"a frame of another, larger desktop (laid out at 3840, the TV now 1920): nothing stored");
            Check(!XTVFrameFractions(CGRectMake(2500, 108, 960, 540), CGSizeMake(1920, 1080), &f) && !XTVFrameFractions(CGRectMake(-2000, 108, 960, 540), CGSizeMake(1920, 1080), &f), @"a frame wholly outside the desktop: nothing stored");
            Check(!XTVFrameFractions(CGRectMake(10, 10, 4, 4), CGSizeMake(1920, 1080), &f), @"a frame too small to be a window: nothing stored");
            Check(XTVFrameFractions(CGRectMake(-100, 108, 960, 540), CGSizeMake(1920, 1080), &f), @"a window partly past an edge is still a window");
            Check(!XTVFrameFractions(CGRectMake(5, 5, 5, 5), CGSizeMake(1, 1), NULL) && XTVFrameFractions(CGRectMake(0.1, 0.1, 0.5, 0.5), CGSizeMake(1, 1), NULL), @"a stored entry is read back through the same rule");
        }
        printf("-- back on the iPad after the iPad was turned (60b S9)\n");
        {
            Check(XTVBackOrientation(1, 1, 1) == 1 && XTVBackOrientation(4, 4, 4) == 4, @"the iPad was not turned: the orientation the window left with");
            Check(XTVBackOrientation(1, 1, 4) == 4 && XTVBackOrientation(3, 3, 2) == 2, @"the iPad was turned and the window had followed it: the iPad's orientation now");
            Check(XTVBackOrientation(4, 1, 3) == 4 && XTVBackOrientation(3, 1, 2) == 3, @"an app with an orientation of its own (landscape-only on an upright iPad) keeps it");
            Check(XTVBackOrientation(1, 0, 4) == 1 && XTVBackOrientation(1, 1, 0) == 1 && XTVBackOrientation(2, 2, 9) == 2, @"the iPad's orientation not known, then or now: as the window left");
        }
        printf("-- an app's own TV scene that empties (60c S3)\n");
        {
            int t = 0; t = XOwnTVSceneEmptyTicks(t, NO);
            Check(t == 1 && !XOwnTVSceneGoes(t), @"one reading with nothing in it: the box stays");
            t = XOwnTVSceneEmptyTicks(t, NO);
            Check(t == 2 && XOwnTVSceneGoes(t), @"two readings in a row: the box goes");
            Check(XOwnTVSceneEmptyTicks(1, YES) == 0, @"content again: counted from the start");
        }
        printf("-- the Desktop Picture's bitmap (60c S2)\n");
        {
            CGSize s = XTVWallOutSize(CGSizeMake(6000, 3375), CGSizeMake(3840, 2160));
            Check(s.width * s.height <= kXTVWallMaxPixels && s.width >= 2550 && fabs(s.width / s.height - 16.0 / 9.0) < 0.01, [NSString stringWithFormat:@"a large picture on a 4K TV: %.0f x %.0f kept (%.1f MB at 4 bytes a pixel, not 33)", s.width, s.height, s.width * s.height * 4 / 1048576.0]);
            s = XTVWallOutSize(CGSizeMake(6000, 3375), CGSizeMake(1920, 1080));
            Check(s.width == 1920 && s.height == 1080, @"on a 1080p TV: the TV's own 1920 x 1080");
            s = XTVWallOutSize(CGSizeMake(800, 450), CGSizeMake(1920, 1080));
            Check(s.width == 800 && s.height == 450, @"a small picture is never decoded larger than it is");
            Check(XTVWallOutSize(CGSizeMake(800, 450), CGSizeZero).width == 0 && XTVWallOutSize(CGSizeZero, CGSizeMake(1920, 1080)).width == 0, @"no TV size, or no picture part: nothing decoded");
            s = XTVWallOutSize(CGSizeMake(6000, 3375), CGSizeMake(1280, 720));
            Check(s.width == 1280 && s.height == 720, @"on a 1280 x 720 TV: 1280 x 720");
        }
        printf("-- the TV Dock and Downloads at 1280 x 720 (60b S8)\n");
        {
            CGFloat w = 20 + 24 * 54 + 23 * 10 + 32;   // (24 icons, both dividers: 1578 pt)
            CGFloat fit = XTVDockFit(w, 1, 1280);
            Check(fit < 1 && w * fit <= 1280 - 24 + 0.01, [NSString stringWithFormat:@"24 icons at 1280 x 720: drawn at %.2f, %.0f px wide (12 px free each side)", fit, w * fit]);
            Check(XTVDockFit(20 + 10 * 54 + 9 * 10, 1, 1280) == 1, @"10 icons at 1280 x 720: as it is");
            Check(XTVDockFit(w, 2, 3840) == 1, @"24 icons on a 4K TV (2x): as it is");
            Check(XTVDockFit(w, 1, 1920) == 1, @"24 icons at 1920 x 1080: as it is");
            Check(XTVDockFit(20000, 1, 1280) == (CGFloat)0.4, @"never smaller than 0.4");
            Check(XTVDockFit(0, 1, 1280) == 1 && XTVDockFit(500, 1, 0) == 1, @"no Dock width or no TV width: 1");
            CGFloat room720 = (720 - (74 + 8)) - 16 - 26;   // (the Dock's top edge at 720p, the gap above it, the menu bar)
            NSInteger rows = XTVDownloadsRows(12, 1, room720);
            Check(rows == 11 && rows * 44 + 96 <= room720, [NSString stringWithFormat:@"12 downloads at 1280 x 720: %ld rows fit between the menu bar and the Dock", (long)rows]);
            Check(XTVDownloadsRows(12, 1, (1080 - 82) - 16 - 26) == 12 && XTVDownloadsRows(12, 2, (2160 - 164) - 32 - 52) == 12, @"at 1920 x 1080 and on a 4K TV: all 12");
            Check(XTVDownloadsRows(3, 1, room720) == 3 && XTVDownloadsRows(0, 1, room720) == 1 && XTVDownloadsRows(12, 1, 50) == 1, @"fewer downloads: as many; none, or no room: one row");
        }
        printf("-- the switch needs the Aerial or Zetsu engine\n");
        {
            Check(XExt15Allowed(YES, 1) && !XExt15Allowed(YES, 0) && !XExt15Allowed(YES, 2) && !XExt15Allowed(NO, 1), @"the desktop runs only with the switch on AND Aerial or Zetsu the active engine (not while undecided)");
            Check(MSBDExt15EngineWord(1) == 1 && MSBDExt15EngineWord(0) == 2 && MSBDExt15EngineWord(2) == 0, @"the word for Settings: Aerial or Zetsu 1, another engine or windowing off 2, undecided 0");
            Check(MSBDExt15SwitchDisabled(2) && !MSBDExt15SwitchDisabled(1) && !MSBDExt15SwitchDisabled(0), @"Settings greys the switch only when SpringBoard said 'neither'");
        }
        Check(DMDispExt15OfferState(15, 1) == 1 && DMDispExt15OfferState(15, 0) == 2 && DMDispExt15OfferState(15, 2) == 3 && DMDispExt15OfferState(16, 1) == 0 && DMDispExt15OfferState(18, 0) == 0,
              @"the Display menu's row: there on iPadOS 15 only; a click turns the switch on with Aerial or Zetsu, greyed with its reason with another engine, greyed while undecided");
        printf("test-ext15r3: %d checks, %d failed\n", gChecks, gFails);
    }
    return gFails ? 1 : 0;
}
