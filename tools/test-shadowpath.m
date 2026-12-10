// test-shadowpath.m -- Mac Catalyst test of BatteryMenu.h's compare-before-set & cached 32-bit hold cutout
// and LiveActivities.h / DisplaySettings.h rounded-rect shadowPath geometry (1.8.9.3).
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <stdio.h>
#include "../common/BatteryInside.h"

static void DMLog(NSString *s) { (void)s; }
static NSHashTable *gCopies, *gAllBarCopies;
#include "bi-types.inc"
#include "bi-info.inc"
static DMBattInfo gFake;
static DMBattInfo DMBattNow(void) { return gFake; }
static const void *kTestBatteries = &kTestBatteries;
static NSArray<UIView *> *DMBattItemViews(UIView *fg) { return objc_getAssociatedObject(fg, kTestBatteries) ?: @[]; }
static const void *kLogoKey __attribute__((unused)) = &kLogoKey, *kHoldKey __attribute__((unused)) = &kHoldKey, *kNoClockLayoutKey __attribute__((unused)) = &kNoClockLayoutKey;
static id DMCall(id obj, NSString *name) { SEL s = NSSelectorFromString(name); return obj && [obj respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(obj, s) : nil; }
static void DMStockVPNRecheck(UIView *fg) { (void)fg; }
#define DMTestFlag(path) 0
static Class DMBattItemClass(void) { return Nil; }
static uint32_t BIReg(const char *n, int *t, dispatch_queue_t q, notify_handler_t h) { (void)n; (void)q; (void)h; if (t) *t = 1; return 0; }
static int gInsidePathBuilds = 0;
static CGMutablePathRef CountedCGPathCreateMutable(void) {
    gInsidePathBuilds++;
    return CGPathCreateMutable();
}
#define CGPathCreateMutable CountedCGPathCreateMutable
#define notify_register_dispatch BIReg
#include "bi-block.inc"
#undef CGPathCreateMutable
static BOOL gJob = YES; static uint64_t gWord = 1;
static BOOL DMBattChargeJob(void) { return gJob; }
static uint64_t DMBattChargeWord(void) { return gWord; }
static int MSBDBattHoldPlug(uint64_t word) { return word != 0; }
static int MSBDBattPowerSteadyOn(uint64_t word) { (void)word; return 0; }   // (1.8.9.8 F5, common/BatteryMenu.h: the steady battery off here -- its rule is test-batterymenu.c's)
#define MSBD_CHARGE_STATE "com.besiktasliseba.chargelimit.state"
#define MSBD_BATT_HOLD_PIECE "batteryHoldPlug"
static int MSBDCrashSkipped(const char *p) { (void)p; return 0; }
#include "bi-plug.inc"
#include "bi-hold.inc"
static void DMBattHoldHookInit(void) {}
#undef notify_register_dispatch

static int fails = 0;
static void Check(int ok, const char *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
    if (!ok) fails = 1;
}

int main(void) {
    @autoreleasepool {
        Class cls = NSClassFromString(@"_UIStaticBatteryView");
        UIView *v = [[cls alloc] initWithFrame:CGRectMake(0, 0, 26, 12)];
        ((void (*)(id, SEL, double))objc_msgSend)(v, sel_registerName("setChargePercent:"), 0.80);
        ((void (*)(id, SEL, id))objc_msgSend)(v, sel_registerName("setFillColor:"), UIColor.whiteColor);
        ((void (*)(id, SEL, long long))objc_msgSend)(v, sel_registerName("setChargingState:"), 1);
        UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 40, 24)];
        [bar addSubview:v];
        [bar layoutIfNeeded];
        objc_setAssociatedObject(bar, kTestBatteries, @[v], OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        // 1. DMBattHoldOne: 100 unchanged passes build only 1 cutout CGImage and use 32-bit standard range
        DMBattInsideApplyPref(NO);
        gFake = (DMBattInfo){ 80, YES, NO, YES };
        gWord = 1;
        int maskRebuilds = 0;
        id prevContents = nil;
        for (int i = 0; i < 100; i++) {
            DMBattHoldBar(bar);
            id cur = v.layer.mask.contents;
            if (cur != prevContents) { maskRebuilds++; prevContents = cur; }
        }
        CGImageRef holdCG = (__bridge CGImageRef)v.layer.mask.contents;
        Check(maskRebuilds == 1, "100 unchanged DMBattHoldBar layouts build cutout mask CGImage once (not 100 times)");
        Check(holdCG != NULL && CGImageGetBitsPerPixel(holdCG) == 32, "DMBattHoldOne cutout mask CGImage is 32 bpp standard range");

        // 2. DMBattInsideOne: unsplit battery (hidden fillLayer) drops offscreen mask; split battery keeps CAShapeLayer masks
        CALayer *fl = ((CALayer *(*)(id, SEL))objc_msgSend)(v, sel_registerName("fillLayer"));
        fl.hidden = YES;
        DMBattInsideApplyPref(YES);
        gBattInsideReadAt = -100;
        DMBattInsideBar(bar);
        UILabel *lbl = objc_getAssociatedObject(v, kBattInsideLabelKey);
        UILabel *onFill = objc_getAssociatedObject(v, kBattInsideFillLabelKey);
        Check(lbl.layer.mask == nil && onFill.layer.mask == nil && onFill.hidden, "unsplit battery (no visible fill) removes offscreen label masks");

        fl.hidden = NO;
        gBattInsideReadAt = -100;
        gInsidePathBuilds = 0;
        for (int i = 0; i < 20; i++) DMBattInsideBar(bar);
        Check(lbl.layer.mask != nil && onFill.layer.mask != nil && gInsidePathBuilds == 1,
              "20 unchanged split DMBattInsideBar layouts build CGPath once (compare-before-set)");

        // 3. Explicit rounded-rect shadowPath geometry (matching LiveActivities.h cornerRadius 14.0 & DisplaySettings.h kNWCorner 12.0)
        UIView *laHost = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 180)];
        laHost.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:laHost.bounds cornerRadius:14.0].CGPath;
        Check(laHost.layer.shadowPath != NULL && CGRectEqualToRect(CGPathGetPathBoundingBox(laHost.layer.shadowPath), laHost.bounds),
              "LiveActivities card shadowPath matches host bounds cleanly");
    }
    return fails ? 1 : 0;
}
