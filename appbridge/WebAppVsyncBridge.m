// WebAppVsyncBridge.m -- Web Apps Phase 0 (358a): steps down the Gecko parent process's CADisplayLink
// (UIKitVsyncTarget -displayLinkFired:) while WebAppsPacer coalesces non-scrolling streaming DOM commits,
// and immediately restores the display's full native refresh rate (60..120 Hz) whenever coalescing ends.
// Constructor uses CoreFoundation only (< 0.2 us) and returns immediately outside local.webapp.<16hex> parent apps.
#import <Foundation/Foundation.h>
#import <QuartzCore/CADisplayLink.h>
#import <QuartzCore/CAFrameRateRange.h>
#import <objc/runtime.h>
#include <os/lock.h>
#include <stdlib.h>
#include <string.h>
#include "../common/WebAppsRule.h"
#include "../common/WebAppVsyncRule.h"

#if MSBD_WEBAPPS_SHIPPED

static void (*gOrigWAVsyncDisplayLinkFired)(id, SEL, CADisplayLink *) = NULL;
static os_unfair_lock gWAVsyncLock = OS_UNFAIR_LOCK_INIT;
static uintptr_t gWAVsyncLastDL = 0;
static int gWAVsyncLastHz = -1;
static int gWAVsyncNativeMaxFPS = 120;
static BOOL gWAVsyncHooked = NO;

static void MABWAVsyncDisplayLinkFired(id self, SEL _cmd, CADisplayLink *dl) {
    if (dl) {
        int wantHz = MSBDWAVsyncParsePacedHz(getenv(kMSBDWAVsyncEnvName));
        BOOL apply = NO;
        int nativeMax = 120;
        os_unfair_lock_lock(&gWAVsyncLock);
        if ((uintptr_t)dl != gWAVsyncLastDL) {
            gWAVsyncLastDL = (uintptr_t)dl;
            gWAVsyncLastHz = -1;
            if (@available(iOS 15.0, *)) {
                int curMax = (int)(dl.preferredFrameRateRange.maximum + 0.5f);
                if (curMax >= kMSBDWAVsyncFloorMaxFPS) gWAVsyncNativeMaxFPS = MSBDWAVsyncClampNativeMaxFPS(curMax);
            }
        }
        if (wantHz != gWAVsyncLastHz) {
            gWAVsyncLastHz = wantHz;
            nativeMax = gWAVsyncNativeMaxFPS;
            apply = YES;
        }
        os_unfair_lock_unlock(&gWAVsyncLock);
        if (apply) {
            float minHz = 60.0f, maxHz = 120.0f, prefHz = 120.0f;
            MSBDWAVsyncFrameRateRange(wantHz, nativeMax, &minHz, &maxHz, &prefHz);
            if (@available(iOS 15.0, *)) {
                dl.preferredFrameRateRange = CAFrameRateRangeMake(minHz, maxHz, prefHz);
            } else {
                dl.preferredFramesPerSecond = (NSInteger)(prefHz + 0.5f);
            }
        }
    }
    if (gOrigWAVsyncDisplayLinkFired) {
        gOrigWAVsyncDisplayLinkFired(self, _cmd, dl);
    }
}

static BOOL MABWAVsyncTryInstallHook(void) {
    if (gWAVsyncHooked) return YES;
    Class cls = objc_getClass("UIKitVsyncTarget");
    if (!cls) return NO;
    Method m = class_getInstanceMethod(cls, sel_registerName("displayLinkFired:"));
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (!enc || strcmp(enc, "v24@0:8@16") != 0) return NO;
    gWAVsyncHooked = YES;
    gOrigWAVsyncDisplayLinkFired = (void (*)(id, SEL, CADisplayLink *))method_setImplementation(m, (IMP)MABWAVsyncDisplayLinkFired);
    return YES;
}

static void MABWAVsyncStartOnMain(void) {
    if (MABWAVsyncTryInstallHook()) return;
    __block id token = [[NSNotificationCenter defaultCenter] addObserverForName:NSBundleDidLoadNotification
                                                                         object:nil
                                                                          queue:[NSOperationQueue mainQueue]
                                                                     usingBlock:^(NSNotification *note) {
        if (MABWAVsyncTryInstallHook() && token) {
            [[NSNotificationCenter defaultCenter] removeObserver:token];
            token = nil;
        }
    }];
}

__attribute__((constructor)) static void MABWAVsyncInit(void) {
    CFBundleRef mainBundle = CFBundleGetMainBundle();
    if (!mainBundle) return;
    CFStringRef bidRef = CFBundleGetIdentifier(mainBundle);
    if (!bidRef) return;
    char bid[64] = "";
    if (!CFStringGetCString(bidRef, bid, sizeof(bid), kCFStringEncodingUTF8)) return;
    if (!MSBDWAVsyncIsWebAppBundleID(bid)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        MABWAVsyncStartOnMain();
    });
}

#endif
