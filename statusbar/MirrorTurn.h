// MirrorTurn.h (included by DisplayPrefs.h): Rotation for a display that mirrors the iPad, iPadOS 16 and later (Settings > Displays, common/TVRotation.h; debug
// builds only until an iPad has shown it right). iPadOS turns a mirrored copy itself, so that the iPad's picture stands upright on a lying TV: SpringBoard
// tells backboardd the way the iPad's interface stands, and the window server turns and fits the copy by it (nothing else reads the value). A TV that hangs
// turned gets the same picture a few quarters further: only SpringBoard's own call is passed on with another value. One value serves every copy, so
// the first connected display with a turn of its own decides.
#pragma once
#include "../common/TVRotation.h"
#if MSBD_TV_ROTATION
#include <dlfcn.h>
extern long DMRealInterfaceOrientation(void);
static void (*o_DMMirrorTell)(long);
static long gDMMirrorStands; static int gDMMirrorTurn;   // (what SpringBoard said last; the quarters on top)
static int DMMirrorTurnKept(void) {
    if (!gDMDispLayerOn) return 0;
    NSDictionary *all = MSBDDispStoreAll();
    for (NSString *d in gDMDispConnected) {
        char k[MSBD_DISP_FLAT_MAX + 1];
        id v = MSBDDispFlatKey(k, sizeof k, d.UTF8String, "disp", MSBD_TV_MIRROR_TURN_KEY) ? all[@(k)] : nil;
        int t = [v isKindOfClass:[NSNumber class]] ? MSBDTVTurnOf([v longValue]) : 0;
        if (t) return t;
    }
    return 0;
}
static void h_DMMirrorTell(long stands) {
    if (stands >= 1 && stands <= 4) gDMMirrorStands = stands;
    o_DMMirrorTell(MSBDTVMirrorStands(stands, gDMMirrorTurn));
}
static void DMMirrorTurnFollow(NSString *why) {   // (main queue: a setting changed, a display came or went)
    int t = o_DMMirrorTell ? DMMirrorTurnKept() : 0;
    if (t == gDMMirrorTurn) return;
    gDMMirrorTurn = t;
    long stands = gDMMirrorStands ?: (long)DMRealInterfaceOrientation();
    DMLog([NSString stringWithFormat:@"[mirrorturn] %@: %d quarters, the iPad stands %ld -> %ld", why, t, stands, MSBDTVMirrorStands(stands, t)]);
    o_DMMirrorTell(MSBDTVMirrorStands(stands, t));
}
static void DMMirrorTurnInit(void) {
    if (@available(iOS 16.0, *)) {} else return;   // (iPadOS 15 has its own Rotation, for the extended desktop)
    void *f = dlsym(RTLD_DEFAULT, "BKSDisplayServicesUpdateMirroredDisplayOrientationWithInterfaceOrientation");
    if (f) MSHookFunction(f, (void *)h_DMMirrorTell, (void **)&o_DMMirrorTell);
    if (!o_DMMirrorTell) DMLog(@"[mirrorturn] iPadOS's call is not there: a mirrored display is never turned");
}
#else
#define DMMirrorTurnFollow(why) ((void)0)
#define DMMirrorTurnInit() ((void)0)
#endif
