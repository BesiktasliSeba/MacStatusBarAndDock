// Ext15Desktop.m -- the Mac desktop on an external display for iPadOS 15 (Settings > Displays > Use As > Extended Display, pref
// extendDisplay15: experimental, OFF by default; iPadOS 15 with the Aerial or Zetsu window engine only; common/ext15.mk is its build switch).
// Test triggers (ext15_<cmd>, MSBExt15Command): debug builds only.
// Inert until the switch is on: MSBExt15Init only registers for the switch's change note and a display's arrival; the SpringBoard hooks of this
// file go in the first time the switch is found on (XExt15Arm), and the call sites in the other units ask gMSBExt15Armed (DM_EXT15, Ext15Desktop.h)
// before calling anything here.
#include "Ext15Desktop.h"
#if MSBD_EXT15
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <mach/mach.h>
#import <mach/mach_time.h>
#import <IOSurface/IOSurfaceRef.h>
#import <notify.h>
#import <unistd.h>
#include <sys/clonefile.h>
#import <ImageIO/ImageIO.h>
#include "../common/ShownWords.h"   // (our names as shown, apart from the keys)
#include "../common/HiddenApps.h"   // (D54: the hidden apps, one rule)
#include "../common/Ext15Engine.h"   // (the window engine word Settings reads: this desktop runs only with Aerial or Zetsu)
#include "../common/DesktopWallpaper.h"   // (Settings > Desktop > Desktop Picture: its preference keys, allowed places and Fill Screen rule)
#include "../common/FocusLock.h"   // (SpringBoard takes the hardware keys while the overview or a panel of ours is open on the display)
#include "../common/HandInto.h"   // (the copy an app gets: into its own folder, never through a link)
#include "../common/AppBridgeRoute.h"   // (a file dropped on an app's window here: the same scene action as a drop from Finder)
#include "../common/AlertQueue.h"   // (the question after a resolution change: one alert of ours at a time, never over the Lock Screen)
#include "TitleBarRule.h"   // (Double-Tap a Title Bar to: the iPad's setting, read for the TV windows' title strips -- 58n)
#include "../common/DockWave.h"     // (the TV Dock's magnification: the iPad Dock's own wave)
#include "../common/MotionFeel.h"   // (... and its link's step)
#include "../common/ReduceMotion.h"   // (the shared springs, MotionSprings.h, and what they are with Reduce Motion on)
#include "Ext15Motion.h"   // (... and the movements this desktop makes of them)
#include "../common/DockBounce.h"   // (an app's icon bounces while it opens: when that ends)
#include "../common/TVRotation.h"
#include "../common/TVDesktopScale.h"   // (Larger Text ... More Space: the desktop's width in points)
#include "../common/BarStatusIcon.h"   // (which views in the bar are status icons)
#include "../common/WindowSize.h"   // (a window that opens moves on off the others: the engines' one rule)
#import "../common/TVDesks.h"          // (the display's own desktops: Ext15Desks.h)
#import "../common/TVWindowRecords.h"   // (how the windows stand: one list for a rebuild, the display connected again and a respring)
#include "../common/MacPointerShape.h"    // (the Mac arrow, as MacPointer draws it on the iPad)
#include "../common/MacPointerActive.h"   // (Pointer Style: the Mac arrow or iPadOS's round pointer)
#include "../common/PointerFade.h"        // (iPadOS hid its pointer: it rested, or the user types)
#include "../common/PointerShake.h"       // (Shake Pointer to Locate)
#include "../common/MacResizeCursor.h"    // (macOS's resize pointers: the glyphs the iPad's Mac pointer has)
#include "../common/TVWindowEdges.h"      // (a window dragged by its edges and corners)
#include "WindowMinSize.h"                // (the smallest a window may be, as on the iPad)
#include "WindowKeysRule.h"               // (what a tile is: MSBDWinIsTileName)
#import "MSBDGenie.h"                     // (Minimize All Windows: the Scale Effect, as on the iPad)
#import "MSBDTilePlace.h"                 // (Drag Windows to Screen Edges to Tile: the place of a window let go at an edge)

#if !DEBUG
// (release builds have no test triggers -- MSBExt15Command is not compiled -- and no log, so the helpers only they use are left out by the compiler)
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-but-set-variable"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#endif

// The log: debug builds only (the tweak's debug log, handed in by MSBExt15Init). A release build writes nothing: the lines are type-checked and left out.
typedef void (^MSBExtLog)(NSString *);
#if DEBUG
static MSBExtLog gLog;
#define XLINE(...) gLog(__VA_ARGS__)
#else
#define XLINE(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
#endif
#define XL(...) XLINE(([NSString stringWithFormat:__VA_ARGS__]))
#define XP(x) (x)   // (a value that names something of the user's, a file's name or a search word: in the debug log only)

static id XCall(id o, NSString *s) {
    SEL sel = NSSelectorFromString(s);
    if (!o || ![o respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(o, sel);
}
static BOOL XBool(id o, NSString *s) {
    SEL sel = NSSelectorFromString(s);
    if (!o || ![o respondsToSelector:sel]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(o, sel);
}
static id XIvar(id o, const char *name) {
    if (!o) return nil;
    Ivar iv = class_getInstanceVariable(object_getClass(o), name);
    if (!iv) return nil;
    const char *t = ivar_getTypeEncoding(iv);
    return (t && t[0] == '@') ? object_getIvar(o, iv) : nil;
}
static NSString *XShort(id o, NSUInteger max) {
    NSString *d = o ? [o description] : @"nil";
    d = [d stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    return d.length > max ? [[d substringToIndex:max] stringByAppendingString:@"..."] : d;
}
static void XDumpIvars(NSString *label, id o) {
    if (!o) { XL(@"[ext15] %@: nil", label); return; }
    NSMutableString *m = [NSMutableString stringWithFormat:@"[ext15] %@ <%@ %p>", label, NSStringFromClass([o class]), o];
    for (Class k = object_getClass(o); k && k != [NSObject class]; k = class_getSuperclass(k)) {
        unsigned n = 0; Ivar *iv = class_copyIvarList(k, &n);
        for (unsigned i = 0; i < n; i++) {
            const char *t = ivar_getTypeEncoding(iv[i]);
            if (t && t[0] == '@') [m appendFormat:@"\n    %s = %@", ivar_getName(iv[i]), XShort(object_getIvar(o, iv[i]), 300)];
            else if (t && (t[0] == 'B' || t[0] == 'c')) [m appendFormat:@"\n    %s = %d", ivar_getName(iv[i]), *(BOOL *)((uint8_t *)(__bridge void *)o + ivar_getOffset(iv[i]))];
            else if (t && (t[0] == 'q' || t[0] == 'Q')) [m appendFormat:@"\n    %s = %lld", ivar_getName(iv[i]), *(long long *)((uint8_t *)(__bridge void *)o + ivar_getOffset(iv[i]))];
        }
        free(iv);
    }
    XLINE(m);
}

// Read-only method dump of one class (both instance and class methods), for writing later calls against real signatures.
static void XDumpMethods(Class c) {
    if (!c) return;
    NSMutableString *m = [NSMutableString stringWithFormat:@"class %s : %s", class_getName(c), class_getSuperclass(c) ? class_getName(class_getSuperclass(c)) : "-"];
    for (int meta = 0; meta < 2; meta++) {
        Class k = meta ? object_getClass((id)c) : c;
        unsigned n = 0; Method *ms = class_copyMethodList(k, &n);
        for (unsigned i = 0; i < n; i++) [m appendFormat:@"\n  %c%s %s", meta ? '+' : '-', sel_getName(method_getName(ms[i])), method_getTypeEncoding(ms[i])];
        free(ms);
    }
    XLINE(m);
}
// svcprobe: the client-side classes for the pointer fallback (hide the iPad pointer = "cursor shadow" fix) and any display-arrangement client API.
static void XSvcProbe(void) {
    for (NSString *nm in @[@"BKSMousePointerService", @"BKSMousePointerSuppressionAssertionDescriptor", @"BKSDisplayServices",
                           @"BKSDisplayArrangementItem", @"BKSHIDEventDisplay", @"BKSHIDEventSenderDescriptor"]) {
        Class c = objc_getClass([nm UTF8String]);
        if (c) XDumpMethods(c); else XL(@"[ext15] %@ not found", nm);
    }
    // free C functions that would set an arrangement or clone-mirroring from the client side (16-only? confirm on 15):
    for (NSString *fn in @[@"BKSDisplayServicesSetArrangement", @"BKSDisplayServicesSetMainDisplayCloneMirroringModeForDestinationDisplay",
                           @"BKSMousePointerServicePersistentlyHidePointer"]) {
        void *bbs = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
        XL(@"[ext15] %@ = %p", fn, bbs ? dlsym(bbs, [fn UTF8String]) : NULL);
    }
}

static UIScreen *XExternalScreen(void) {
    for (UIScreen *s in [UIScreen screens]) if (s != [UIScreen mainScreen]) return s;
    return nil;
}
static NSArray *XCADisplays(void) {
    Class c = objc_getClass("CADisplay");
    return c ? XCall(c, @"displays") : nil;
}

// ---------- state ----------
static void XState(void) {
    for (id d in XCADisplays()) {
        id mode = XCall(d, @"currentMode");
        NSArray *modes = XCall(d, @"availableModes");
        CGRect fr = [d respondsToSelector:@selector(frame)] ? ((CGRect (*)(id, SEL))objc_msgSend)(d, @selector(frame)) : CGRectZero;
        XL(@"[ext15] CADisplay name %@ device %@ product %@ external %d cloning %d cloned %d cloneSupported %d frame %@ mode %@ (%lu modes) displayId %u",
           XCall(d, @"name"), XCall(d, @"deviceName"), XCall(d, @"productName"), XBool(d, @"isExternal"), XBool(d, @"isCloning"), XBool(d, @"isCloned"),
           XBool(d, @"isCloningSupported"), NSStringFromCGRect(fr), XShort(mode, 200), (unsigned long)modes.count,
           [d respondsToSelector:NSSelectorFromString(@"displayId")] ? ((unsigned (*)(id, SEL))objc_msgSend)(d, NSSelectorFromString(@"displayId")) : 0);
        if (XBool(d, @"isExternal")) for (id m in modes) XL(@"[ext15]    mode %@", XShort(m, 160));
    }
    for (UIScreen *s in [UIScreen screens]) {
        XL(@"[ext15] UIScreen %p bounds %@ scale %.1f mirrored %p displayConfiguration %@ | _displayID? %@",
           s, NSStringFromCGRect(s.bounds), s.scale, s.mirroredScreen, XShort(XCall(s, @"displayConfiguration"), 500), XShort(XCall(s, @"displayIdentity"), 120));
    }
    id app = [UIApplication sharedApplication];
    id mgr = XIvar(app, "_externalDisplayManager");
    XDumpIvars(@"SBExternalDisplayManager", mgr);
    id ctl = XIvar(mgr, "_externalDisplayController");
    XDumpIvars(@"SBExternalDisplayController", ctl);
    XDumpIvars(@"SBExternalDisplayPresenter", XIvar(ctl, "_presenter"));
}

// ---------- capture any display (render server) ----------
static void XCapture(NSString *which, int shrink) {
    id disp = nil;
    for (id d in XCADisplays()) if ([which isEqualToString:@"ext"] ? XBool(d, @"isExternal") : [XCall(d, @"name") isEqualToString:which]) { disp = d; break; }
    if (!disp) { XL(@"[ext15] capture: no display %@", which); return; }
    NSString *name = XCall(disp, @"name");
    CGRect fr = ((CGRect (*)(id, SEL))objc_msgSend)(disp, @selector(frame));
    id mode = XCall(disp, @"currentMode");
    long w = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"width")) : (long)fr.size.width;
    long h = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"height")) : (long)fr.size.height;
    if (w <= 0 || h <= 0 || w > 8000 || h > 8000) { XL(@"[ext15] capture: odd size %ld x %ld", w, h); return; }
    void (*render)(mach_port_t, CFStringRef, IOSurfaceRef, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
    IOSurfaceRef (*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
    if (!render || !create) { XL(@"[ext15] capture: render %p create %p", render, create); return; }
    int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
    NSDictionary *props = @{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr),
                             @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA'), @"IOSurfaceIsGlobal": @YES };
    IOSurfaceRef surf = create((__bridge CFDictionaryRef)props);
    if (!surf) { XL(@"[ext15] capture: no surface"); return; }
    render(0, (__bridge CFStringRef)name, surf, 0, 0);
    IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL);
    void *base = IOSurfaceGetBaseAddress(surf);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef src = CGBitmapContextCreate(base, (size_t)w, (size_t)h, 8, (size_t)IOSurfaceGetBytesPerRow(surf), cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGImageRef full = src ? CGBitmapContextCreateImage(src) : NULL;
    // non-black pixel count on a coarse grid: tells "something is drawn" without looking at the picture
    long lit = 0, samples = 0; const uint8_t *px = base; size_t row = IOSurfaceGetBytesPerRow(surf);
    for (long y = 0; y < h; y += 16) for (long x = 0; x < w; x += 16) { const uint8_t *p = px + y * row + x * 4; samples++; if (p[0] > 16 || p[1] > 16 || p[2] > 16) lit++; }
    IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
    BOOL ok = NO;
    if (full) {
        size_t ow = (size_t)(w / MAX(shrink, 1)), oh = (size_t)(h / MAX(shrink, 1));
        CGContextRef dst = CGBitmapContextCreate(NULL, ow, oh, 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
        CGContextSetInterpolationQuality(dst, kCGInterpolationMedium);
        CGContextDrawImage(dst, CGRectMake(0, 0, ow, oh), full);
        CGImageRef small = CGBitmapContextCreateImage(dst);
        ok = [UIImagePNGRepresentation([UIImage imageWithCGImage:small]) writeToFile:@"/tmp/ext15-cap.png" atomically:NO];
        CGImageRelease(small); CGContextRelease(dst); CGImageRelease(full);
    }
    if (src) CGContextRelease(src);
    CGColorSpaceRelease(cs); CFRelease(surf);
    XL(@"[ext15] capture of %@ (%ld x %ld) %@, lit %ld of %ld samples", name, w, h, ok ? @"written /tmp/ext15-cap.png" : @"FAILED", lit, samples);
}

// burst_<frames>_<ms>: the TV's framebuffer rendered <frames> times, <ms> apart, OFF the main thread (the white-flash hunt, 29 Sep): per frame the
// mean brightness and the share of near-white pixels on a coarse grid, with timestamps; the frame with the most white is saved as
// /tmp/ext15-burst-max.png. A flash shows up as a jump in white share between neighbouring frames.
// burstr_<n>_<ms>_<x>_<y>_<w>_<h> (TV pixels): flash hunt in one region (a TV window). Per frame the region's mean brightness; a FLASH = a frame
// that jumps away from BOTH neighbours in the same direction (> 6 levels) -- a transient picture, not a content change that stays. The most
// transient frame and the frame before it are saved (/tmp/ext15-flash-a.png, -b.png, region only, half size).
static void XBurstRegion(int frames, int ms, CGRect r) {
    id disp = nil;
    for (id d in XCADisplays()) if (XBool(d, @"isExternal")) { disp = d; break; }
    if (!disp) { XL(@"[ext15] burstr: no TV"); return; }
    NSString *name = XCall(disp, @"name");
    id mode = XCall(disp, @"currentMode");
    long w = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"width")) : 0, h = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"height")) : 0;
    void (*render)(mach_port_t, CFStringRef, IOSurfaceRef, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
    IOSurfaceRef (*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
    if (!render || !create || w <= 0 || h <= 0) return;
    r = CGRectIntersection(r, CGRectMake(0, 0, w, h)); if (CGRectIsEmpty(r)) return;
    frames = MAX(3, MIN(900, frames)); ms = MAX(8, ms);
    XL(@"[ext15] burstr: %d frames, %d ms apart, region %@", frames, ms, NSStringFromCGRect(r));
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
        NSDictionary *props = @{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr), @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA') };
        IOSurfaceRef surf = create((__bridge CFDictionaryRef)props); if (!surf) return;
        size_t rw = (size_t)r.size.width / 2, rh = (size_t)r.size.height / 2;   // (half-size copies of the region: the previous and this frame)
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGContextRef ring[3]; for (int k = 0; k < 3; k++) ring[k] = CGBitmapContextCreate(NULL, rw, rh, 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
        double *mean = calloc(frames, sizeof(double)), *at = calloc(frames, sizeof(double)); double t0 = CACurrentMediaTime(), best = 0; int bestI = -1;
        for (int i = 0; i < frames; i++) {
            double ts = CACurrentMediaTime(); at[i] = (ts - t0) * 1000;
            render(0, (__bridge CFStringRef)name, surf, 0, 0);
            IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL);
            const uint8_t *px = IOSurfaceGetBaseAddress(surf); size_t row = IOSurfaceGetBytesPerRow(surf);
            long n = 0; double sum = 0;
            for (long y = (long)r.origin.y + 2; y < CGRectGetMaxY(r); y += 8) for (long x = (long)r.origin.x + 2; x < CGRectGetMaxX(r); x += 8) { const uint8_t *p = px + y * row + x * 4; n++; sum += (p[0] + p[1] + p[2]) / 3.0; }
            mean[i] = sum / MAX(1, n);
            CGContextRef src = CGBitmapContextCreate((void *)(px + (size_t)r.origin.y * row + (size_t)r.origin.x * 4), (size_t)r.size.width, (size_t)r.size.height, 8, row, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
            CGImageRef img = src ? CGBitmapContextCreateImage(src) : NULL;
            if (img) { CGContextDrawImage(ring[i % 3], CGRectMake(0, 0, rw, rh), img); CGImageRelease(img); }
            if (src) CGContextRelease(src);
            IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
            if (i >= 2) {   // frame i-1 against both neighbours
                double a = mean[i - 1] - mean[i - 2], b = mean[i - 1] - mean[i], t = (a > 0) == (b > 0) ? MIN(fabs(a), fabs(b)) : 0;
                if (t > 6 && t > best) { best = t; bestI = i - 1;
                    CGImageRef fa = CGBitmapContextCreateImage(ring[(i - 1) % 3]), fb = CGBitmapContextCreateImage(ring[(i - 2) % 3]);
                    [UIImagePNGRepresentation([UIImage imageWithCGImage:fa]) writeToFile:@"/tmp/ext15-flash-a.png" atomically:NO];
                    [UIImagePNGRepresentation([UIImage imageWithCGImage:fb]) writeToFile:@"/tmp/ext15-flash-b.png" atomically:NO];
                    CGImageRelease(fa); CGImageRelease(fb); }
            }
            double left = ms / 1000.0 - (CACurrentMediaTime() - ts); if (left > 0) usleep((useconds_t)(left * 1e6));
        }
        NSMutableString *out = [NSMutableString stringWithFormat:@"[ext15] burstr done: %d frames in %.1f s; flashes (> 6 levels away from both neighbours):", frames, (CACurrentMediaTime() - t0)];
        int nf = 0;
        for (int i = 1; i + 1 < frames; i++) { double a = mean[i] - mean[i - 1], b = mean[i] - mean[i + 1];
            if ((a > 0) == (b > 0) && MIN(fabs(a), fabs(b)) > 6) { nf++; if (nf <= 30) [out appendFormat:@" %.0fms:%.0f(%.0f/%.0f)", at[i], mean[i], mean[i - 1], mean[i + 1]]; } }
        [out appendFormat:@" -- %d in all; biggest %.1f at frame %d. Means:", nf, best, bestI];
        for (int i = 0; i < frames && i < 400; i++) [out appendFormat:@" %.0f", mean[i]];
        free(mean); free(at); for (int k = 0; k < 3; k++) CGContextRelease(ring[k]); CGColorSpaceRelease(cs); CFRelease(surf);
        NSString *line = out; dispatch_async(dispatch_get_main_queue(), ^{ XLINE(line); });
    });
}
static void XBurst(int frames, int ms) {
    id disp = nil;
    for (id d in XCADisplays()) if (XBool(d, @"isExternal")) { disp = d; break; }
    if (!disp) { XL(@"[ext15] burst: no TV"); return; }
    NSString *name = XCall(disp, @"name");
    id mode = XCall(disp, @"currentMode");
    long w = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"width")) : 0, h = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"height")) : 0;
    void (*render)(mach_port_t, CFStringRef, IOSurfaceRef, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
    IOSurfaceRef (*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
    if (!render || !create || w <= 0 || h <= 0) { XL(@"[ext15] burst: cannot render"); return; }
    frames = MAX(1, MIN(600, frames)); ms = MAX(10, ms);
    XL(@"[ext15] burst: %d frames of %@ (%ld x %ld), %d ms apart", frames, name, w, h, ms);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
        NSDictionary *props = @{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr),
                                 @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA') };
        IOSurfaceRef surf = create((__bridge CFDictionaryRef)props);
        if (!surf) return;
        NSMutableString *out = [NSMutableString stringWithString:@"[ext15] burst t(ms) mean white%:"];
        double t0 = CACurrentMediaTime(), maxWhite = -1, prevWhite = -1; int spikes = 0; NSMutableArray *spikeAt = [NSMutableArray array];
        for (int i = 0; i < frames; i++) {
            double ts = CACurrentMediaTime();
            render(0, (__bridge CFStringRef)name, surf, 0, 0);
            IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL);
            const uint8_t *px = IOSurfaceGetBaseAddress(surf); size_t row = IOSurfaceGetBytesPerRow(surf);
            long n = 0, white = 0; double sum = 0;
            for (long y = 8; y < h; y += 24) for (long x = 8; x < w; x += 24) { const uint8_t *p = px + y * row + x * 4; n++; sum += (p[0] + p[1] + p[2]) / 3.0; if (p[0] > 225 && p[1] > 225 && p[2] > 225) white++; }
            double wp = 100.0 * white / MAX(1, n);
            if (wp > maxWhite) {   // (keep the whitest frame as a picture)
                maxWhite = wp;
                CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
                CGContextRef src = CGBitmapContextCreate((void *)px, (size_t)w, (size_t)h, 8, row, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
                CGImageRef full = src ? CGBitmapContextCreateImage(src) : NULL;
                if (full) { CGContextRef dst = CGBitmapContextCreate(NULL, w / 4, h / 4, 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
                    CGContextDrawImage(dst, CGRectMake(0, 0, w / 4, h / 4), full); CGImageRef sm = CGBitmapContextCreateImage(dst);
                    [UIImagePNGRepresentation([UIImage imageWithCGImage:sm]) writeToFile:@"/tmp/ext15-burst-max.png" atomically:NO];
                    CGImageRelease(sm); CGContextRelease(dst); CGImageRelease(full); }
                if (src) CGContextRelease(src); CGColorSpaceRelease(cs);
            }
            IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
            if (prevWhite >= 0 && wp - prevWhite > 5) { spikes++; [spikeAt addObject:@((int)((ts - t0) * 1000))]; }
            prevWhite = wp;
            [out appendFormat:@" %d:%.0f/%.1f", (int)((ts - t0) * 1000), sum / MAX(1, n), wp];
            double left = ms / 1000.0 - (CACurrentMediaTime() - ts);
            if (left > 0) usleep((useconds_t)(left * 1e6));
        }
        CFRelease(surf);
        [out appendFormat:@"\n[ext15] burst done: %d frames in %.1f s, max white %.1f%%, jumps > 5 points: %d at %@", frames, CACurrentMediaTime() - t0, maxWhite, spikes, [spikeAt componentsJoinedByString:@","]];
        NSString *line = out;
        dispatch_async(dispatch_get_main_queue(), ^{ XLINE(line); });
    });
}

// ---------- a window of ours on the external screen ----------
static UIWindow *gTVWindow;
static UIView *gTVRoot;
static CGSize gTVBuiltSize;   // the TV screen size this desktop was built for (XWindowOn); XTVFollowMode compares it with the screen's size now
static int gTVTurn;          // the quarter turns it was built with (Rotation, common/TVRotation.h); 0 in every release build
static CGFloat gTVPoints;     // the width in points that desktop was built for (Larger Text ... More Space); 0: none is up. MSBExt15ScaleForWidth
static void XTVPointsTake(void);
static void XModeSay(void);
// At rest: the iPad is locked (the TV desktop's window is hidden, the TV mirrors the Lock Screen) or its screen is off. Read when the lock
// watch starts (XWatchLock) and looked at again at each of its two notices (locked: XTVLockedNow, SpringBoard's own answer first); the
// desktop's watches (edge watch, external-scene watch) do not run then (XTVRestApply).
static BOOL gTVLocked, gTVBlanked;
static BOOL gFollowingMode;   // XTVFollowMode's rebuild is running: the desktop is built for the TV's mode as it is now, no mode is asked for
// The TV's windows as they stood (common/TVWindowRecords.h, back to front) while they are not there: taken down by a rebuild or with the display, and
// put back after it, at the unlock, or when that display is connected again. Ext15Records.h does it, for the first desktop after a respring too.
static NSArray<NSDictionary *> *gTVPendingBack;
static NSArray<NSDictionary *> *gTVReopen;                       // the stored list of before a respring, while it waits (the iPad's own windows, the unlock)
static NSMutableDictionary<NSString *, NSDictionary *> *gTVComing;   // app -> its entry: being put back now (its window takes no keyboard, its icon does not bounce)
static NSMutableDictionary<NSString *, NSNumber *> *gTVBetween;  // taken off by a rebuild, shown by nothing until they are back (XTVBetweenHome) -> their oldForeground
static NSMutableSet<NSString *> *gTVGoneQuiet;                   // went to the background with the display (a launcher under its game)
static NSString *gTVBuiltKey, *gTVGoneKey; static CFTimeInterval gTVGoneAt, gTVInitAt;   // (which display: the desktop's, the one that went; when)
static void XTVBetweenHome(NSString *why); static void XTVRecordsWrite(NSArray<NSDictionary *> *list); static void XTVRecordsNote(void); static NSArray<NSDictionary *> *XTVRecords(void);
static void XTVArrived(NSString *bundle); static void XTVReopenGo(void); static void XTVDesktopIsUp(void); static void XTVComing(NSArray<NSDictionary *> *list); static void XTVSettled(NSArray<NSDictionary *> *list);
static NSString *gTVOrigDesc;   // this TV's own full-resolution mode as first seen (XApplyResolution); forgotten when the TV is unplugged
static NSString *gTVFirstDesc;   // the mode this TV had when the desktop first looked: iPadOS's own pick; forgotten with the TV too (XResForget)
static CFTimeInterval gTVLastModeAsk;   // when a mode was last asked for (XApplyResolution's 5 s guard); forgotten with the TV too
static BOOL gTVSetOverrideTraits;   // XPublishDesktop gave the TV screen an override trait collection (taken back when the desktop goes)
static UIImageView *gTVWallView;   // the picture view behind the TV desktop (the lowest view of gTVRoot); let go with the desktop (XWindowOff)
static NSString *gTVWallKey;       // what it shows or is being given: a picture's path, or "home"
static UIView *gTVBarBox;
static UIView *gTVDock;
static UILabel *gTVLabel;
static NSTimer *gTVTimer;
static UIImageView *gTVCursor;   // SpringBoard-drawn TV cursor (defined/used below); cleared in XWindowOff
static id gSuppressAssertion, gGlobalMouseAssertion;   // pointer suppression / raw-mouse assertions; cleared in XWindowOff
static CFTimeInterval gTVMenuClickAt;   // the last click on a row of our menus on the TV (MSBExt15AfterTVMenuOpen)
static void XChromeFollowCursor(CGPoint p); static void XRelayoutTVBar(void); static CGFloat XTVScale(void);
static UIView *gTVPanel; static UIScrollView *gTVPanelScroll;   // the TV App Library / Downloads panel (one at a time)
static void XTVClose(NSString *bundle); static void XTVWatchStale(void); static void XEdgeSensor(BOOL on); static void XEdgeSensorRefresh(void);
static void XMoveToTVWhenUp(NSString *bundle, int tries); static void XAnimateIn(UIView *box); static void XAnimateOut(UIView *box, void (^done)(void));
static void XAnimateMinimize(UIView *box, NSString *bundle, BOOL restore);
static void XToggleAppLibrary(void); static void XToggleDownloads(void); static void XShowDownloadSources(CGPoint keepOffset); static void XToggleDownloadSource(UIView *row, NSString *b); static void XClosePanel(NSString *why); static void XOpenDownload(UIView *row);
@class MSBExt15TVApp; static MSBExt15TVApp *XFrontTVApp(void); static BOOL gDockRevealed;
static BOOL gTVClickRunning;   // a click on one of our controls on the TV is running (Spotlight opens on the TV then)
static UIView *gBannerHolder; static void XBannerHover(CGPoint tvPoint); static __weak id gBannerDestination; static BOOL gBannerHoverPaused; static void XBannerLeft(NSString *why);
static id gMenuAppOverride;   // set only while a click on our TV controls runs: DMActiveApp answers with the TV's active app (MSBExt15MenuApp)
id MSBExt15TVActiveApp(void);
static UIWindow *gCursorWindow;   // the TV cursor's own window (above our TV menus); cleared in XWindowOff
static void XChromePointerGone(void);   // (with the menu bar's and the Dock's hiding below)
static BOOL gOnTV;   // the pointer is on the TV (input shield up on the iPad); left in XWindowOff
static BOOL gLeaveUnderBar;   // the desktop goes: the pointer is put under the iPad's menu bar, not on it (XWindowOff)
static BOOL gStayCarried;   // ... and pointeruid carries it there (Ext15Carry.h): this stay's motion and its end are pointeruid's
static UIImageView *gArrowKept; static BOOL XCarryTick(CADisplayLink *l); static void XCarryAsk(int on, double x, double y); static void XArrowRest(void); static void XCarryShow(void); static void XCarrySay(void);
static void XLeaveTV(double xFraction); static void XPanelKeys(void);
static void XWindowInfo(void) {
    UIWindow *w = gTVWindow;
    if (!w) { XL(@"[ext15] no TV window"); return; }
    id ctx = XCall(w, @"_context");
    XL(@"[ext15] TV window %@ %p screen %p (ext %p) hidden %d level %.0f frame %@ bounds %@ scene %@ context %@ contextId %u",
       NSStringFromClass([w class]), w, w.screen, XExternalScreen(), w.hidden, w.windowLevel, NSStringFromCGRect(w.frame), NSStringFromCGRect(w.bounds),
       XShort(w.windowScene, 160), XShort(ctx, 120), ctx && [ctx respondsToSelector:NSSelectorFromString(@"contextId")] ? ((unsigned (*)(id, SEL))objc_msgSend)(ctx, NSSelectorFromString(@"contextId")) : 0);
}
static void XAllOff(void); static void XResForget(NSString *why);
// Safe unplugging: when the TV disconnects, move every app back to the iPad and tear the desktop down, so no app scene is stranded on a display
// that no longer exists. UIScreenDidDisconnectNotification is the SpringBoard-side signal; XAllOff restores each scene's display configuration first.
static id gDisconnectObserver;
BOOL MSBExt15IsTVView(UIView *v);
BOOL MSBExt15IsTVView(UIView *v) {
    if (!gTVWindow || !v) return NO;
    UIWindow *w = [v isKindOfClass:[UIWindow class]] ? (UIWindow *)v : v.window;
    return w && w.screen && w.screen == gTVWindow.screen;
}
// ROOT CAUSE of "unplugged with a window on the TV: the app stays there, its Dock icon has a dot and does nothing, and it is on the TV at
// once when the TV is plugged in again" (KT's look, 3 Dec 19:33; 58k). The desktop learned of an unplug from
// UIScreenDidDisconnectNotification ALONE, and that notice did not come: the log of that unplug has no "TV disconnected" line (the
// handler's first statement, and no line was dropped in that second), while the one unplug of that evening that did bring the notice
// (19:36:29) was the one with the desktop's window hidden behind the Lock Screen. A real unplug with the desktop up had never been run
// before. Why UIKit keeps the screen is read from the log, not from its code (UIKitCore has +[UIScreen
// _FBSDisplayDidPossiblyDisconnect:forSceneDestruction:] and -[UIScreen _hasWindows]: a screen that still has windows is not let go at
// once; medium confidence) -- so the fix does not rest on it: the unplug is taken from where iPadOS itself takes it, the display
// monitor that SpringBoard's own external-display manager observes (FBSDisplayMonitor, displayMonitor:willDisconnectIdentity:), which
// knows nothing of windows. And the rule is the display itself, not one notice (as with the TV's size, XTVSizeStale): "is the display
// this desktop was built on still connected" is asked on the monitor's notice, on UIScreen's notice, by the 1 s watch that runs while a
// desktop is up, before the iPad's Dock is told an app is on the TV, and before a desktop is built at all. The log line names who saw it.
static NSMutableDictionary *gTVApps;
static void XAutoDesktop(NSString *why);
static id gTVIdentity;       // (the FBSDisplayIdentity of the display this desktop was built on)
static id gDisplayMonitor;   // (SpringBoard's own FBSDisplayMonitor: none is made here)
static id gDisplayWatcher;   // (our observer on it; stays for the life of this SpringBoard once the switch was on -- it costs nothing at rest)
// Pure (tools/test-ext15r5.sh): is a display that leaves ours to act on -- something of ours is on a TV, and it is the display the desktop
// was built on (that not known: any display that is not the iPad's own).
static BOOL XTVDisconnectIsOurs(BOOL haveDesktop, BOOL identityKnown, BOOL sameIdentity, BOOL externalDisplay) {
    return haveDesktop && (identityKnown ? sameIdentity : externalDisplay);
}
// Pure (tools/test-ext15r5.sh): has the display this desktop was built on gone -- said only with the monitor's list in hand and an
// identity to look for in it (no monitor, no identity: not known, and nothing is taken down on a guess).
static BOOL XTVDisplayGone(BOOL haveDesktop, BOOL identityKnown, BOOL listKnown, BOOL inList) {
    return haveDesktop && identityKnown && listKnown && !inList;
}
static BOOL XDisplayConnected(id identity, BOOL *known) {
    *known = NO;
    if (!gDisplayMonitor || !identity) return NO;
    @try {
        id list = XCall(gDisplayMonitor, @"connectedIdentities");
        if (![list respondsToSelector:@selector(containsObject:)]) return NO;
        *known = YES;
        return [list containsObject:identity];
    } @catch (NSException *e) { *known = NO; return NO; }
}
static void XTVUnplugged(NSString *source) {   // (main thread; every source of the same unplug ends here, the first one acts)
    if (!gTVWindow && !gTVApps.count) return;
    XLINE([NSString stringWithFormat:@"[ext15] TV disconnected (%@): moving apps back to the iPad and removing the desktop", source]);
    gTVOrigDesc = nil; gTVLastModeAsk = 0;   // (the next TV is another TV: its own first mode, its own first ask)
    gTVIdentity = nil;
    XResForget(@"the display was unplugged");
    // (as on a Mac: the display's windows go to the iPad now and back to the display when it is connected again, XTVDesktopIsUp)
    NSArray<NSDictionary *> *back = MSBDTVRecordsMerge(gTVComing.count ? gTVComing.allValues : gTVPendingBack, XTVRecords()), *reopen = gTVReopen;
    NSString *key = gTVBuiltKey;
    gTVGoneQuiet = nil;
    XAllOff();
    gTVPendingBack = back.count ? back : nil; gTVReopen = reopen; gTVGoneKey = key; gTVGoneAt = CACurrentMediaTime();
}
static BOOL XTVGoneNow(NSString *source) {   // (main thread) YES: the desktop's display has gone, and the desktop with it just now
    BOOL known = NO, inList = XDisplayConnected(gTVIdentity, &known);
    if (!XTVDisplayGone(gTVWindow != nil || gTVApps.count > 0, gTVIdentity != nil, known, inList)) return NO;
    XTVUnplugged(source);
    return YES;
}
// A TV to build a desktop on: UIKit's screen object alone is not enough -- after an unplug it can still be listed (above).
static BOOL XScreenDisplayGone(UIScreen *screen) {
    BOOL known = NO; id identity = XCall(screen, @"displayIdentity");
    BOOL inList = XDisplayConnected(identity, &known);
    return XTVDisplayGone(screen != nil, identity != nil, known, inList);
}
@interface MSBExt15DisplayWatcher : NSObject
@end
@implementation MSBExt15DisplayWatcher
// (the monitor's notices; whichever thread they come on, the work is done on the main queue's next turn: nothing of the desktop is taken
// down inside FrontBoard's own call)
- (void)displayMonitor:(id)monitor didConnectIdentity:(id)identity withConfiguration:(id)configuration {
    if (XBool(identity, @"isMainDisplay")) return;
    dispatch_async(dispatch_get_main_queue(), ^{ XAutoDesktop(@"TV plugged in (the display monitor)"); });   // (it builds nothing twice: no desktop while one is up)
}
- (void)displayMonitor:(id)monitor didUpdateIdentity:(id)identity withConfiguration:(id)configuration {
}
- (void)displayMonitor:(id)monitor willDisconnectIdentity:(id)identity {
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL same = gTVIdentity && identity && [identity isEqual:gTVIdentity];
        if (!XTVDisconnectIsOurs(gTVWindow != nil || gTVApps.count > 0, gTVIdentity != nil, same, identity && !XBool(identity, @"isMainDisplay"))) return;
        XTVUnplugged(@"the display monitor");
    });
}
@end
static void XWatchDisplayMonitor(void) {   // (main thread; asked again at every desktop build until the monitor is found)
    if (gDisplayWatcher) return;
    @try {
        id mgr = XIvar([UIApplication sharedApplication], "_externalDisplayManager");
        id mon = XIvar(mgr, "_displayMonitor");
        if (![mon respondsToSelector:NSSelectorFromString(@"addObserver:")] || ![mon respondsToSelector:NSSelectorFromString(@"connectedIdentities")]) {
            static BOOL said;
            if (!said) { said = YES; XL(@"[ext15] no display monitor to observe (manager %@, monitor %@): an unplug is learned from UIScreen's notice only", NSStringFromClass([mgr class]), NSStringFromClass([mon class])); }
            return;
        }
        gDisplayWatcher = [MSBExt15DisplayWatcher new];
        ((void (*)(id, SEL, id))objc_msgSend)(mon, NSSelectorFromString(@"addObserver:"), gDisplayWatcher);
        gDisplayMonitor = mon;
        XL(@"[ext15] watching SpringBoard's display monitor (%@) for the TV's unplug", NSStringFromClass([mon class]));
    } @catch (NSException *e) { gDisplayWatcher = nil; gDisplayMonitor = nil; XL(@"[ext15] observing the display monitor threw %@", e); }
}
static void XWatchDisconnect(BOOL on) {
    if (on && !gDisconnectObserver) {
        gDisconnectObserver = [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenDidDisconnectNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            XTVUnplugged(@"UIScreen's notice");
        }];
    } else if (!on && gDisconnectObserver) {
        [[NSNotificationCenter defaultCenter] removeObserver:gDisconnectObserver]; gDisconnectObserver = nil;
    }
}
static void XPublishDesktop(BOOL on); static void XWatchReports(void);
void MSBExt15CloseMenus(void);   // (StatusBar.x)
static void XBannerToScene(BOOL toTV, NSString *why); static void XBannerPortalRemove(NSString *why); static void XCCBack(NSString *why); static void XCmdTabHome(NSString *why);
static void XDesktopStateOff(void);
static void XDesktopParts(BOOL up, NSString *why);   // the desktop is in sight (built, or the iPad unlocked) or is not (taken down, locked): its parts are told
static void XWindowOff(void) {
    XEdgeSensor(NO);
    XBannerToScene(NO, @"TV desktop off"); XBannerPortalRemove(@"TV desktop off"); XCCBack(@"TV desktop off"); XCmdTabHome(@"TV desktop off");
    XDesktopStateOff();   // (the keyboard focus lock of the TV's Spotlight, the display links, timers, holders and drags: nothing outlives the desktop)
    XPublishDesktop(NO);
    MSBExt15CloseMenus();   // (09:16: removing the menu's views directly left the menu code thinking a menu was open -- the next iPad title tap only closed it)
    {   // our menus' window on the TV (MSBExtMenuRootWindow) must not stay visible there: a visible window keeps the TV from mirroring again
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows)
#pragma clang diagnostic pop
            if (gTVWindow && w != gTVWindow && w.screen == gTVWindow.screen && [NSStringFromClass([w class]) hasPrefix:@"MSBExtMenu"] && !w.hidden) {
                w.hidden = YES; XL(@"[ext15] our menu window on the TV hidden");
            }
    }
    XWatchDisconnect(NO);
    if (gOnTV) { gLeaveUnderBar = YES; XLeaveTV(0.5); gLeaveUnderBar = NO; }   // (shield down, MacPointer shows the iPad pointer again; not on the menu bar: the
                                                                             //  next click would land on its empty middle, and a tweak that hides the bar at a tap there took it)
    [gTVTimer invalidate]; gTVTimer = nil;
    [gTVBarBox removeFromSuperview]; gTVBarBox = nil;
    [gTVDock removeFromSuperview]; gTVDock = nil;
    [gTVPanel removeFromSuperview]; gTVPanel = nil; gTVPanelScroll = nil;
    if (gTVCursor != gArrowKept) [gTVCursor removeFromSuperview];
    gTVCursor = nil; gCursorWindow.hidden = YES; gCursorWindow = nil;
    gSuppressAssertion = nil; gGlobalMouseAssertion = nil;
    gTVWallView.image = nil; gTVWallView = nil; gTVWallKey = nil;   // (the decoded Desktop Picture goes with the desktop: nothing of it kept at rest)
    gTVWindow.hidden = YES; gTVWindow = nil; gTVLabel = nil; gTVRoot = nil; gTVBuiltSize = CGSizeZero; gTVTurn = 0; gTVPoints = 0;
    XCarryShow(); XCarrySay();   // (no desktop: pointeruid's layer goes, and it hears that the iPad's display is alone again)
    if (!gFollowingMode) gTVIdentity = nil;   // (a rebuild for a new size stands on the same display; XWindowOn notes it again either way)
    XL(@"[ext15] TV window removed");
}
// "the TV is our desktop" for the apps (MacAppBridge: their TV UIScreen then follows the iPad's dark/light appearance) and for SpringBoard's
// own TV screen (the same fix here).
// The TV screen's override traits, pure (tools/test-ext15r3.sh): the override it has (or, with none, the screen's own traits) with the iPad's
// style on top; nil when the result would have no display scale (nothing is overridden then).
static UITraitCollection *XTVOverrideTraits(UITraitCollection *existing, UITraitCollection *own, long style) {
    UITraitCollection *base = existing ?: own;
    if (!base || base.displayScale <= 0) base = (own && own.displayScale > 0) ? own : nil;
    if (!base) return nil;
    UITraitCollection *out = [UITraitCollection traitCollectionWithTraitsFromCollections:@[base, [UITraitCollection traitCollectionWithUserInterfaceStyle:(UIUserInterfaceStyle)style]]];
    return out.displayScale > 0 ? out : nil;
}
static void XPublishDesktop(BOOL on) {
    static int tok = 0; if (!tok) notify_register_check("com.besiktasliseba.ext15.desktop", &tok);
    static int look = 0; if (!look) notify_register_check("com.besiktasliseba.ext15.style", &look);   // (first: the note below makes the apps read it, MABTVStyle)
    notify_set_state(look, on ? (uint64_t)[UIScreen mainScreen].traitCollection.userInterfaceStyle : 0);
    notify_set_state(tok, on ? 1 : 0);
    notify_post("com.besiktasliseba.ext15.desktop");
    UIScreen *ext = XExternalScreen(), *main = [UIScreen mainScreen];
    SEL set = NSSelectorFromString(@"_setUserInterfaceStyleIfNecessary:firstTimeOnly:"), ov = NSSelectorFromString(@"_setOverrideTraitCollection:");
    @try {   // (private UIScreen calls and a KVC read: one that is not there, or throws, must not take SpringBoard down)
        if (on && ext && [ext respondsToSelector:set]) {
            long before = ext.traitCollection.userInterfaceStyle;
            ((void (*)(id, SEL, long, BOOL))objc_msgSend)(ext, set, main.traitCollection.userInterfaceStyle, NO);
            CGFloat draw = MSBDTVDrawScale(XTVScale()); BOOL finer = draw > ext.traitCollection.displayScale + 0.01;   // (symbols: MSBExt15Sharpen)
            if ((finer || ext.traitCollection.userInterfaceStyle != main.traitCollection.userInterfaceStyle) && [ext respondsToSelector:ov]) {   // (the setter alone did not change it, 08:09)
                // The override is the TV screen's OWN traits with the iPad's style, never the style alone: an override of only the style left
                // every other trait unspecified for whatever reads the override by itself (displayScale 0 = a division by zero or a zero-sized
                // bitmap in drawing code). Built by XTVOverrideTraits; a screen whose displayScale reads 0 gets no override at all.
                UITraitCollection *o = [ext valueForKey:@"_overrideTraitCollection"];
                UITraitCollection *t = XTVOverrideTraits([o isKindOfClass:[UITraitCollection class]] ? o : nil, ext.traitCollection, main.traitCollection.userInterfaceStyle);
                if (t && finer) t = [UITraitCollection traitCollectionWithTraitsFromCollections:@[t, [UITraitCollection traitCollectionWithDisplayScale:draw]]];
                if (t) { ((void (*)(id, SEL, id))objc_msgSend)(ext, ov, t); if (!o) gTVSetOverrideTraits = YES; }
                else XL(@"[ext15] TV screen: its display scale reads %.1f, no override trait collection set", (double)ext.traitCollection.displayScale);
            }
            XL(@"[ext15] TV screen appearance %ld -> %ld (the iPad's %ld), its symbols drawn at %.0fx", before, (long)ext.traitCollection.userInterfaceStyle, (long)main.traitCollection.userInterfaceStyle, (double)ext.traitCollection.displayScale);
        } else if (!on && gTVSetOverrideTraits) {   // (ours, and there was none before: taken back with the desktop)
            gTVSetOverrideTraits = NO;
            if (ext && [ext respondsToSelector:ov]) ((void (*)(id, SEL, id))objc_msgSend)(ext, ov, nil);
        }
    } @catch (NSException *e) { XL(@"[ext15] TV screen appearance threw %@", e); }
}
static int XTurnWanted(void); static void XTVFit(UIWindow *w, CGFloat k);
static void XWindowOn(NSString *variant) {
    UIScreen *ext = XExternalScreen();
    if (!ext) { XL(@"[ext15] no external screen"); return; }
    if (gTVWindow) XWindowOff();
    UIWindow *w = nil;
    @try {
        if ([variant isEqualToString:@"r"]) {   // SpringBoard's own way (SBExternalDisplayPresenter._rootWindow): a root window for the screen
            Class c = objc_getClass("_UIRootWindow");
            w = ((id (*)(id, SEL, id))objc_msgSend)([c alloc], NSSelectorFromString(@"initWithScreen:"), ext);
        } else if ([variant isEqualToString:@"d"]) {   // a plain UIWindow tied to the display configuration
            id cfg = XCall(ext, @"displayConfiguration");
            w = ((id (*)(id, SEL, CGRect, id, id))objc_msgSend)([UIWindow alloc], NSSelectorFromString(@"_initWithFrame:debugName:displayConfiguration:"), ext.bounds, @"MSBExt15", cfg);
        } else {   // "s": the old public way, a window moved to the screen
            w = [[UIWindow alloc] initWithFrame:ext.bounds];
            ((void (*)(id, SEL, id))objc_msgSend)(w, @selector(setScreen:), ext);
        }
    } @catch (NSException *e) { XL(@"[ext15] window %@ threw %@", variant, e); return; }
    if (!w) { XL(@"[ext15] window %@: nil", variant); return; }
    gTVWindow = w;
    gTVBuiltSize = ext.bounds.size; gTVTurn = XTurnWanted();
    XTVFit(w, 1);
    w.windowLevel = 1;
    w.backgroundColor = [UIColor colorWithRed:0.10 green:0.22 blue:0.45 alpha:1];
    // no root view controller: a view controller asks the iPad's interface orientation and turned the whole TV picture a quarter
    // turn (first test, 29 Sep 00:55: window frame {2160, 3840}). A plain container view keeps the TV upright.
    UIView *root = [[UIView alloc] initWithFrame:w.bounds];
    root.backgroundColor = UIColor.clearColor;
    [w addSubview:root];
    gTVRoot = root; XTVPointsTake(); XModeSay();
#if DEBUG   // (the test label, its touch band and its 1 Hz clock: the test mode's, never in a release build)
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 40, w.bounds.size.width, 160)];
    l.textAlignment = NSTextAlignmentCenter; l.textColor = UIColor.whiteColor;
    l.font = [UIFont boldSystemFontOfSize:w.bounds.size.width / 40];
    l.text = @"Second desktop test";
    [root addSubview:l];
    gTVLabel = l;
    UIControl *tapZone = [[UIControl alloc] initWithFrame:CGRectMake(0, 0, w.bounds.size.width, 240)];
    tapZone.backgroundColor = [UIColor colorWithWhite:1 alpha:0.02];
    [tapZone addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { XL(@"[ext15] TOUCH RECEIVED by our TV window (top band)"); gTVWindow.backgroundColor = [UIColor colorWithRed:0.1 green:0.45 blue:0.2 alpha:1]; }] forControlEvents:UIControlEventTouchDown];
    [root addSubview:tapZone];
#endif
    w.hidden = gTVLocked;   // (built while the iPad is locked -- plugged in or resprung at the Lock Screen, or a mode change then: hidden until the unlock)
    XWatchDisconnect(YES);
    XWatchDisplayMonitor();
    gTVIdentity = XCall(ext, @"displayIdentity");   // (the display this desktop stands on: XTVGoneNow asks the monitor for exactly this one)
    { BOOL known = NO, inList = XDisplayConnected(gTVIdentity, &known);
      XL(@"[ext15] the desktop's display: screen %p, identity %@ (%@)", ext, XShort(gTVIdentity, 80), !known ? @"the monitor's list is not known" : inList ? @"in the monitor's list" : @"NOT in the monitor's list"); }
    XPublishDesktop(YES);
#if DEBUG
    gTVTimer = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *t) {
        NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"HH:mm:ss";
        gTVLabel.text = [NSString stringWithFormat:@"Second desktop test  %@", [f stringFromDate:[NSDate date]]];
        XEdgeSensorRefresh();
        XTVWatchStale();   // (a crashed app's window leaves the TV, like on a Mac)
    }];
#endif
    XWindowInfo();
}

// ---------- one app's live picture on the TV ----------
static double gHostScale = 1;
static id gHostPresenter;   // a second _UIScenePresenter of the app's scene
static UIView *gHostView;
// A bundle id may hold a "-" itself: "com.example.shelf" is also in "sceneID:com.example.shelf-beta-default". What follows the id there is more
// than a scene's own ending ("-default", "-<UUID>", " - AirPlay"): the name goes on, it is another app's. Pure (tools/test-ext15r8.sh).
static BOOL XSceneNameGoesOn(NSString *rest) {
    if (![rest hasPrefix:@"-"]) return NO;
    NSUInteger n = rest.length, at = [rest rangeOfString:@" - AirPlay"].location;
    if (at != NSNotFound) return at > 0;
    if ([rest hasSuffix:@"-default"]) return n > 8;
    return n > 37 && [rest characterAtIndex:n - 37] == '-' && [[NSUUID alloc] initWithUUIDString:[rest substringFromIndex:n - 36]] != nil;
}
// Is a scene (its identifier: "sceneID:<bundle>-default", "<bundle> - AirPlay[2-3]") one of this app? The bundle id as a whole name, not as the
// beginning of a longer one: "com.example.shelf" is also in "com.example.shelf.player", so with the one on the TV the other's scenes were taken
// for its own (kept in the foreground after they were left, or hosted in its place). Pure (tools/test-ext15r8.sh).
static BOOL XSceneIsOf(NSString *sid, NSString *bundle) {
    if (!sid.length || !bundle.length) return NO;
    static NSCharacterSet *name; if (!name) name = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789."];
    NSRange in = NSMakeRange(0, sid.length), r;
    while ((r = [sid rangeOfString:bundle options:0 range:in]).location != NSNotFound) {
        NSUInteger end = NSMaxRange(r);
        if ((r.location == 0 || ![name characterIsMember:[sid characterAtIndex:r.location - 1]]) && (end == sid.length || ![name characterIsMember:[sid characterAtIndex:end]]) && !XSceneNameGoesOn([sid substringFromIndex:end])) return YES;
        in = NSMakeRange(r.location + 1, sid.length - r.location - 1);
    }
    return NO;
}
// An app can have two scenes: its main one, and one of its own for the TV ("<bundle> - AirPlay[..]", on a cable or through AirPlay). XSceneFor and
// XSceneQuiet mean the main one: the list's order says nothing.
static BOOL XSceneIsOwnTV(NSString *sid) { return [sid containsString:@" - AirPlay"]; }
static id XMainSceneIn(NSArray *list) { for (id sc in list) if (!XSceneIsOwnTV(XCall(sc, @"identifier"))) return sc; return nil; }
static id XSceneFor(NSString *bundle) {
    id mgr = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
    SEL q = NSSelectorFromString(@"scenesPassingTest:");
    if (![mgr respondsToSelector:q]) return nil;
    NSArray *list = ((id (*)(id, SEL, id))objc_msgSend)(mgr, q, ^BOOL(id sc) { return XSceneIsOf(XCall(sc, @"identifier"), bundle); });
    for (id sc in list) { XL(@"[ext15] scene %@ settings %@", XCall(sc, @"identifier"), XShort(XCall(sc, @"settings"), 400)); }
    return XMainSceneIn(list);
}
static void XHostOff(void) {
    if (gHostPresenter) { @try { ((void (*)(id, SEL))objc_msgSend)(gHostPresenter, NSSelectorFromString(@"invalidate")); } @catch (id e) {} }
    [gHostView removeFromSuperview];
    gHostPresenter = nil; gHostView = nil;
    XL(@"[ext15] host removed");
}
static void XHostLayers(id scene) {
    id lm = XCall(scene, @"layerManager");
    id layers = XCall(lm, @"layers");
    XL(@"[ext15] layerManager %@ layers %@", XShort(lm, 100), XShort(layers, 500));
}
static void XHostOn(NSString *bundle, NSString *mode, long prio) {
    if (!gTVWindow) { XL(@"[ext15] make the TV window first"); return; }
    id scene = XSceneFor(bundle);
    if (!scene) { XL(@"[ext15] no scene for %@", bundle); return; }
    XHostOff();
    XHostLayers(scene);
    UIView *root = gTVRoot;
    CGRect area = CGRectInset(root.bounds, root.bounds.size.width * 0.08, root.bounds.size.height * 0.12);
    area.origin.y += root.bounds.size.height * 0.04;
    if ([mode isEqualToString:@"l"]) {   // a CALayerHost of the app's first scene layer context (no presenter)
        id layers = XCall(XCall(scene, @"layerManager"), @"layers");
        id first = [layers respondsToSelector:@selector(firstObject)] ? [layers firstObject] : nil;
        unsigned cid = first && [first respondsToSelector:NSSelectorFromString(@"contextID")] ? ((unsigned (*)(id, SEL))objc_msgSend)(first, NSSelectorFromString(@"contextID")) : 0;
        if (!cid) { XL(@"[ext15] no context id"); return; }
        UIView *v = [[UIView alloc] initWithFrame:area];
        v.clipsToBounds = YES; v.backgroundColor = UIColor.blackColor;
        CALayer *h = [objc_getClass("CALayerHost") layer];
        [h setValue:@(cid) forKey:@"contextId"];
        h.anchorPoint = CGPointZero; h.frame = v.bounds;
        [v.layer addSublayer:h];
        [root addSubview:v];
        gHostView = v;
        XL(@"[ext15] CALayerHost of context %u in %@", cid, NSStringFromCGRect(area));
        return;
    }
    id pm = XCall(scene, @"uiPresentationManager");
    if (!pm) { XL(@"[ext15] no uiPresentationManager"); return; }
    id p = nil;
    @try { p = ((id (*)(id, SEL, id, long))objc_msgSend)(pm, NSSelectorFromString(@"createPresenterWithIdentifier:priority:"), @"MSBExt15TV", prio); }
    @catch (NSException *e) { XL(@"[ext15] createPresenter threw %@", e); return; }
    gHostPresenter = p;
    @try { ((void (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"activate")); } @catch (NSException *e) { XL(@"[ext15] activate threw %@", e); }
    UIView *pv = XCall(p, @"presentationView");
    if (gHostScale > 1) {   // the scene is laid out in the iPad's points (2x pixels): show it 1:1 in pixels on the 1x TV
        pv.bounds = CGRectMake(0, 0, area.size.width / gHostScale, area.size.height / gHostScale);
        pv.center = CGPointMake(CGRectGetMidX(area), CGRectGetMidY(area));
        pv.transform = CGAffineTransformMakeScale(gHostScale, gHostScale);
    } else pv.frame = area;
    [root addSubview:pv];
    gHostView = pv;
    XL(@"[ext15] presenter %@ (priority %ld) hosting %d active %d view %@ in %@; manager %@", XShort(p, 200), prio, XBool(p, @"isHosting"), XBool(p, @"isActive"),
       NSStringFromClass([pv class]), NSStringFromCGRect(area), XShort(pm, 800));
}
static void XViewTree(UIView *v, int depth, NSMutableString *out) {
    if (depth > 12 || out.length > 12000) return;
    [out appendFormat:@"\n%*s%@ %p f %@ hidden %d alpha %.2f layer %@", depth * 2, "", NSStringFromClass([v class]), v, NSStringFromCGRect(v.frame), v.hidden, v.alpha, NSStringFromClass([v.layer class])];
    for (CALayer *l in v.layer.sublayers) if (![l.delegate isKindOfClass:[UIView class]]) [out appendFormat:@"\n%*s  (layer %@ f %@)", depth * 2, "", NSStringFromClass([l class]), NSStringFromCGRect(l.frame)];
    for (UIView *s in v.subviews) XViewTree(s, depth + 1, out);
}

// frame_<bundle>_<w>_<h>_<orientation>_<m|t>: give the app's scene a new frame (origin 0,0) and interface orientation, on the main display's
// configuration (m) or the TV's (t); logs the settings right after and 0.5 / 2 s later (does the engine put it back?)
static void XSceneFrame(NSArray *q) {
    if (q.count < 6) { XL(@"[ext15] frame_<bundle>_<w>_<h>_<orient>_<m|t>"); return; }
    id scene = XSceneFor(q[1]);
    if (!scene) { XL(@"[ext15] no scene"); return; }
    id settings = XCall(scene, @"settings");
    id m = [settings mutableCopy];
    CGRect f = CGRectMake(0, 0, [q[2] doubleValue], [q[3] doubleValue]);
    ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), f);
    ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), [q[4] integerValue]);
    if ([q[5] isEqualToString:@"t"]) {
        id cfg = XCall(XExternalScreen(), @"displayConfiguration");
        if (cfg) ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"setDisplayConfiguration:"), cfg);
    }
    Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
    @try { ((void (*)(id, SEL, id, id))objc_msgSend)(scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), m, ctxClass ? [ctxClass new] : nil); }
    @catch (NSException *e) { XL(@"[ext15] updateSettings threw %@", e); return; }
    __weak id ws = scene;
    for (NSNumber *t in @[@0.0, @0.5, @2.0]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id st = XCall(ws, @"settings");
        CGRect fr = st ? ((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"frame")) : CGRectZero;
        long o = st ? ((long (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"interfaceOrientation")) : -1;
        XL(@"[ext15] +%.1f s: scene frame %@ orientation %ld display %@", t.doubleValue, NSStringFromCGRect(fr), o, XShort(XCall(st, @"displayConfiguration"), 90));
    });
}

// ptr_<x>_<y>_<m|t>: put the system pointer at a point of the main display (m) or the TV (t) through backboardd's per-display pointer
// service; ptr_q: where it is now. Tells whether backboardd lets the pointer live on the external display at all.
static id XHIDDisplay(NSString *which) {
    Class c = objc_getClass("BKSHIDEventDisplay");
    if ([which isEqualToString:@"m"]) return XCall(c, @"builtinDisplay");
    id cfg = XCall(XExternalScreen(), @"displayConfiguration");
    id hw = XCall(cfg, @"hardwareIdentifier");
    if (!hw) hw = XCall(XCall(cfg, @"identity"), @"hardwareIdentifier");
    XL(@"[ext15] TV hardware identifier %@", hw);
    return hw ? ((id (*)(id, SEL, id))objc_msgSend)(c, NSSelectorFromString(@"displayWithHardwareIdentifier:"), hw) : nil;
}
// ---------- the "cursor shadow" fix: hide the iPad's own pointer ----------
// suppress_<0|1>[_mask]: take/release a pointer-suppression assertion on the BUILTIN (iPad) display through the confirmed client API
// -[BKSMousePointerService pointerSuppressionAssertionOnDisplay:forReason:withOptionsMask:] (probe 04:19: @40@0:8@16@24Q32 -> returns an assertion
// object; hold to keep the pointer hidden, drop to restore). This is what removes the pointer left stuck at the clamp edge while a TV cursor is used.
// The pointer-service display arguments are display-UUID STRINGS (the probe method calls -length on it, and backboardd's matching method is
// ...displayUUID:). Main = the main UIScreen's display configuration hardware identifier; TV = the external screen's.
static NSString *XDisplayUUID(NSString *which) {
    if ([which isEqualToString:@"m"]) {
        // The pointer system keys the main display by its CADisplay uniqueId, which is empty on the built-in panel, so it falls back to the literal
        // "<main>" (confirmed by the backboardd probe: _mainDisplayUUID = "<main>", _displayUUIDToPointerRegion has key "<main>").
        id md = XCall(objc_getClass("CADisplay"), @"mainDisplay");
        NSString *uid = XCall(md, @"uniqueId");
        return uid.length ? uid : @"<main>";
    }
    id cfg = XCall(XExternalScreen(), @"displayConfiguration");
    NSString *u = XCall(cfg, @"hardwareIdentifier");
    if (!u) u = XCall(XCall(cfg, @"identity"), @"hardwareIdentifier");
    return u;
}
static void XSuppress(BOOL on, unsigned long long mask) {
    id svc = XCall(objc_getClass("BKSMousePointerService"), @"sharedInstance");
    if (!svc) { XL(@"[ext15] no pointer service"); return; }
    if (!on) { gSuppressAssertion = nil; XL(@"[ext15] pointer suppression released"); return; }
    NSString *uuid = XDisplayUUID(@"m");
    if (!uuid) { XL(@"[ext15] no builtin display uuid"); return; }
    @try {
        gSuppressAssertion = ((id (*)(id, SEL, id, id, unsigned long long))objc_msgSend)(svc, NSSelectorFromString(@"pointerSuppressionAssertionOnDisplay:forReason:withOptionsMask:"), uuid, @"MSBExt15TVCursor", mask);
    } @catch (NSException *e) { XL(@"[ext15] suppression threw %@", e); return; }
    XL(@"[ext15] pointer suppression on builtin uuid %@ (mask %llu): %@", uuid, mask, XShort(gSuppressAssertion, 200));
}

// ---------- a SpringBoard-drawn cursor on the TV (the no-backboardd fallback) ----------
// The real pointer is clamped to the iPad by backboardd (the TV is not in its region arrangement). Without the backboardd add-on the only way to
// have a cursor ON the TV is to draw our own and feed it the trackpad's raw motion. Raw deltas come from the confirmed client API
// -[BKSMousePointerService requestGlobalMouseEventsForDisplay:targetContextID:] (probe 04:19: @28@0:8@16I24) routed to our TV window's CA context.
// cursor_<0|1>: show/hide the arrow. cmove_<dx>_<dy>: move it by a delta (test path, no trackpad needed). cclick: act on what is under it.
static int gCSEventsSinceFrame; static NSMutableArray<NSArray<NSNumber *> *> *gCSDrawn; static CGPoint gTestDragFrom; static CGPoint gTVCursorPos; static NSMutableArray<NSArray<NSNumber *> *> *gCSEvents;   // (cstat: per hover event arrival time, dx, dy)
// The pointer of the iPad's Settings > Pointer: the Mac arrow MacPointer draws there (common/MacPointerShape.h: black, a white edge, a soft shadow), or
// iPadOS's round one with Pointer Style iPadOS, at Apple's own Pointer Size -- read each time the cursor comes onto the TV (XPointerRead).
static BOOL gPtrMac = YES, gPtrShakeOn = YES, gPtrResizeOn = YES; static double gPtrSize = 1;
static CGPoint gArrowTip;   // where in its picture the arrow points (the layer's anchor), set with the picture
static void XPointerRead(void) {
    gPtrMac = !MSBDIPadPointerEffects();
    CFPreferencesAppSynchronize(CFSTR("com.apple.Accessibility"));
    double m = 1; CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("PointerSizeMultiplier"), CFSTR("com.apple.Accessibility"));   // (as MacPointer.x MPSize)
    if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &m); CFRelease(v); }
    gPtrSize = m >= 1 && m <= 5 ? m : 1;
    v = CFPreferencesCopyValue(CFSTR(MSBD_SHAKE_PREF_KEY), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gPtrShakeOn = MSBDPtrShakeOn(MSBDPtrShakeStored(v)) != 0;
    if (v) CFRelease(v);
    v = CFPreferencesCopyValue(CFSTR(MSBD_RZ_PREF_KEY), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gPtrResizeOn = MSBDResizePointersStored(v) != 0;   // (Mac Resize Pointers never set: on here -- the windows there have no grips, the pointer is what tells)
    if (v) CFRelease(v);
}
static UIImage *XCursorImage(CGFloat s, BOOL big) {   // (big: as fine as it is shown while it is shaken; at rest that picture, shrunk four times, would be soft)
    CGFloat z = s * gPtrSize, pad = gPtrMac ? 5 * z : 2 * z;   // (room for the edge and the shadow)
    CGSize sz = gPtrMac ? CGSizeMake(ceil(MSBD_PTR_WIDTH * z + 2 * pad), ceil(MSBD_PTR_HEIGHT * z + 2 * pad)) : CGSizeMake(19 * z + 2 * pad, 19 * z + 2 * pad);
    gArrowTip = gPtrMac ? CGPointMake(pad / sz.width, pad / sz.height) : CGPointMake(0.5, 0.5);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat]; fmt.opaque = NO;
    fmt.scale = big ? 4 : 2;   // (2: each pixel of the display is the mean of four)
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:sz format:fmt];
    BOOL mac = gPtrMac;
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGContextTranslateCTM(c, pad, pad); CGContextScaleCTM(c, z, z);
        if (!mac) {   // (iPadOS's own pointer)
            UIBezierPath *o = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 19, 19)];
            [[UIColor colorWithWhite:0.35 alpha:0.55] setFill]; [o fill];
            [[UIColor colorWithWhite:1 alpha:0.3] setStroke]; o.lineWidth = 0.75; [o stroke];
            return;
        }
        CGMutablePathRef p = MSBDMacPointerPathCreate();
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeZero, 2 * MSBD_PTR_SHADOW_RADIUS * z, [UIColor colorWithWhite:0 alpha:MSBD_PTR_SHADOW_ALPHA].CGColor);
        CGContextAddPath(c, p); CGContextSetFillColorWithColor(c, UIColor.blackColor.CGColor); CGContextFillPath(c);
        CGContextRestoreGState(c);
        CGContextAddPath(c, p); CGContextSetStrokeColorWithColor(c, UIColor.whiteColor.CGColor); CGContextSetLineWidth(c, MSBD_PTR_EDGE); CGContextSetLineJoin(c, kCGLineJoinRound);
        CGContextStrokePath(c);
        CGPathRelease(p);
    }];
}
// The text I-beam on the TV (owner, 29 Sep): the same shape the iPad's pointer takes over text -- the system's beam (PSPointerShape type 3,
// which MacPointer leaves to the system): a thin rounded bar as long as the text line, dark with a light edge so it reads on any background.
static UIImage *XBeamImage(CGFloat length, CGFloat s) {
    CGFloat w = 3 * s, h = MAX(12 * s, length), pad = 1.5 * s;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat]; fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(w + 2 * pad, h + 2 * pad) format:fmt];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *c) {
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad, pad, w, h) cornerRadius:w / 2];
        [[UIColor colorWithWhite:1 alpha:0.9] setStroke]; p.lineWidth = 1.2 * s; [p stroke];
        [[UIColor colorWithWhite:0.18 alpha:0.95] setFill]; [p fill];
    }];
}
static int gCursorShape;   // 0 arrow, 1 I-beam, 2 a resize pointer (gCursorGlyph: which)
static unsigned gCursorGlyph;
static NSString *gHoverBundle;
static CGFloat gCursorBeamLen;
static UIImage *XCursorArrow(BOOL big) {   // (kept until the desktop's scale, Pointer Size or Pointer Style changes)
    static UIImage *kept[2]; static CGFloat of; static CGPoint tip;
    CGFloat s = XTVScale(), want = (s * 10 + gPtrSize) * (gPtrMac ? 1 : -1);   // (the scale, the size and the style in one number)
    if (of != want) { kept[0] = kept[1] = nil; of = want; }
    if (!kept[big]) { kept[big] = XCursorImage(s, big); tip = gArrowTip; }
    gArrowTip = tip;
    return kept[big];
}
static BOOL gCursorFaded, gCursorBig; static MSBDPtrShake gCursorShake;
static void XCursorSetShape(int shape, CGFloat beamLen) {
    if (!gTVCursor) return;
    if (shape == gCursorShape && (shape == 0 || fabs(beamLen - gCursorBeamLen) < 0.5)) return;
    gCursorShape = shape; gCursorBeamLen = beamLen;
    XL(@"[ext15] TV cursor: %@", shape ? [NSString stringWithFormat:@"I-beam %.0f pt (%@)", beamLen, gHoverBundle] : @"arrow");
    CGFloat s = XTVScale();
    UIImage *img = shape ? XBeamImage(beamLen, s) : XCursorArrow(gCursorBig);
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    gTVCursor.image = img;
    gTVCursor.bounds = (CGRect){CGPointZero, img.size};
    gTVCursor.layer.anchorPoint = shape ? CGPointMake(0.5, 0.5) : gArrowTip;   // (the beam is centred on the point, the arrow's tip is the point)
    [CATransaction commit];
}
// macOS's resize pointers over a window's edges and corners and while one is dragged: the glyphs, the edge, the shadow and the size the iPad's Mac pointer
// has there (common/MacResizeCursor.h). sides: common/TVWindowEdges.h; dirs: the ways that side can still go.
static void XCursorSetResize(unsigned sides, unsigned dirs) {
    if (!gTVCursor) return;
    MSBDResizeFact f = { MSBD_RZ_FRAME, (sides & 4 ? MSBD_RZ_TOP : 0) | (sides & 1 ? MSBD_RZ_LEFT : 0) | (sides & 8 ? MSBD_RZ_BOTTOM : 0) | (sides & 2 ? MSBD_RZ_RIGHT : 0), dirs, 1, MSBD_RZ_SRC_BAND, 0 };
    unsigned key = MSBDResizeGlyphKey(f);
    if (!key || (gCursorShape == 2 && gCursorGlyph == key)) return;
    CGPathRef path = MSBDResizeGlyphCreate(f);
    if (!path) return;
    CGFloat z = XTVScale() * gPtrSize; CGSize sz = CGSizeMake(ceil(16 * z) * 2, ceil(16 * z) * 2);   // (a diagonal arrow reaches 8.5 to each side, its edge and shadow the rest)
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat]; fmt.opaque = NO; fmt.scale = 2;   // (as the arrow: XCursorImage)
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:sz format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGContextTranslateCTM(c, sz.width / 2, sz.height / 2); CGContextScaleCTM(c, z, z);
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeZero, 2 * MSBD_PTR_SHADOW_RADIUS * z, [UIColor colorWithWhite:0 alpha:MSBD_PTR_SHADOW_ALPHA].CGColor);
        CGContextAddPath(c, path); CGContextSetFillColorWithColor(c, UIColor.blackColor.CGColor); CGContextFillPath(c);
        CGContextRestoreGState(c);
        CGContextAddPath(c, path); CGContextSetStrokeColorWithColor(c, UIColor.whiteColor.CGColor); CGContextSetLineWidth(c, MSBD_PTR_EDGE); CGContextSetLineJoin(c, kCGLineJoinRound);
        CGContextStrokePath(c);
    }];
    CGPathRelease(path);
    gCursorShape = 2; gCursorGlyph = key;
    XL(@"[ext15] TV cursor: resize (sides %u, directions %u)", sides, dirs);
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    gTVCursor.image = img; gTVCursor.bounds = (CGRect){CGPointZero, img.size}; gTVCursor.layer.anchorPoint = CGPointMake(0.5, 0.5);
    [CATransaction commit];
}
// The TV's cursor goes and comes as the iPad's pointer does: MacPointer says when iPadOS hides its pointer -- it rested (Pointer Control's
// Automatically Hide Pointer), or the user types -- also while that pointer is the hidden one under the shield (common/PointerFade.h). An arrow
// that stayed on the picture of a film for its whole length was the TV's own. The next move brings it back at once.
static void XCursorFade(BOOL away) {
    if (!gTVCursor || gCursorFaded == away) return;
    gCursorFaded = away;
    if (away) [UIView animateWithDuration:0.35 delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction animations:^{ gTVCursor.alpha = 0; } completion:nil];
    else { [gTVCursor.layer removeAnimationForKey:@"opacity"]; gTVCursor.alpha = 1; }
}
static void XCursorWatchFade(void) {   // (once, with the first cursor)
    static int tok = 0; if (tok) return;
    notify_register_dispatch(kMSBDPointerFadeNote, &tok, dispatch_get_main_queue(), ^(int t) {
        uint64_t v = MSBDPointerFadeUnsaid; notify_get_state(t, &v);
        if (v == MSBDPointerFadeHidden) XCursorFade(YES); else if (v == MSBDPointerFadeShown) XCursorFade(NO);
    });
}
// Shake Pointer to Locate on the TV: the same detector as the iPad's (common/PointerShake.h), the same four times the size and the same timings.
static void XCursorBig(BOOL big) {
    if (gCursorBig == big) return;
    gCursorBig = big;
    if (big && !gCursorShape) gTVCursor.image = XCursorArrow(YES);
    [UIView animateWithDuration:big ? 0.10 : 0.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ gTVCursor.transform = big ? CGAffineTransformMakeScale(4, 4) : CGAffineTransformIdentity; }
                     completion:^(BOOL done) { if (!gCursorBig && !gCursorShape && gTVCursor) gTVCursor.image = XCursorArrow(NO); }];
}
static void XCursorShakeLook(void) {
    if (MSBDPtrShakePoll(&gCursorShake, CACurrentMediaTime()) == MSBD_SHAKE_STOP || !gCursorShake.shaking || !gTVCursor) { XCursorBig(NO); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XCursorShakeLook(); });
}
static CGFloat XPointerGain(void);
static void XCursorShaken(CGPoint p) {   // (moves only, never a drag)
    if (!gPtrShakeOn) return;
    CGFloat k = XPointerGain();   // (the hand's own motion, as the iPad's detector gets it)
    MSBDPtrShakeAction a = MSBDPtrShakeStep(&gCursorShake, p.x / k, p.y / k, CACurrentMediaTime());
    if (a == MSBD_SHAKE_START) { XCursorBig(YES); XCursorShakeLook(); }
    else if (a == MSBD_SHAKE_STOP) XCursorBig(NO);
}
// Reception of real trackpad motion on the TV: when global mouse events are routed to our TV window's context (gmouse), the trackpad should drive
// UIKit pointer/hover events on that window. A hover recognizer on the TV root moves the cursor to the hover location -- this is the piece the
// owner's trackpad confirms (I cannot generate real trackpad motion here). It is harmless when nothing is routed (it simply never fires).
static void XCursorMoveTo(CGPoint p);
static UIHoverGestureRecognizer *gTVHover;
@interface MSBExt15Hover : NSObject
+ (instancetype)shared;
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation MSBExt15Hover
+ (instancetype)shared { static MSBExt15Hover *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [MSBExt15Hover new]; }); return s; }
- (void)hover:(UIHoverGestureRecognizer *)g {
    CGPoint p = [g locationInView:gTVRoot];
    static int n = 0; if (n++ < 8) XLINE([NSString stringWithFormat:@"[ext15] TV hover %ld at %@", (long)g.state, NSStringFromCGPoint(p)]);
    XCursorMoveTo(p);
}
@end
// The cursor lives in its own window above everything of ours on the TV (our menus open in a menu window at level 1040 there)
static UIView *XCursorLayer(void) {
    if (!gCursorWindow && gTVWindow) {
        @try { gCursorWindow = ((id (*)(id, SEL, id))objc_msgSend)([objc_getClass("_UIRootWindow") alloc], NSSelectorFromString(@"initWithScreen:"), gTVWindow.screen); } @catch (id e) {}
        XTVFit(gCursorWindow, 1); gCursorWindow.windowLevel = 5000; gCursorWindow.userInteractionEnabled = NO;
        gCursorWindow.backgroundColor = UIColor.clearColor; gCursorWindow.hidden = NO;
    }
    return gCursorWindow ?: gTVRoot;
}
// The traffic lights under the TV's cursor (58k): the iPad's own lights and rules (StatusBar.x, "the TV desktop's traffic lights are the iPad's").
UIView *MSBExt15MakeWindowLights(CGFloat k, CGFloat height, BOOL greenOff); void MSBExt15LightsCursor(UIView *front, UIView *space, CGPoint p);
NSInteger MSBExt15LightAt(UIView *lights, UIView *space, CGPoint p); BOOL MSBExt15LightsPress(UIView *front, UIView *space, CGPoint p, BOOL down);
static void XLightsFollowCursor(CGPoint p);
static void XLightsPress(BOOL down);
static void XBoxAddLights(UIView *box, CGFloat k, CGFloat title, BOOL greenOff);
static void XLightsCursorGone(void) { if (gTVRoot) { MSBExt15LightsPress(nil, gTVRoot, CGPointZero, NO); MSBExt15LightsCursor(nil, gTVRoot, CGPointZero); } }   // (no cursor on the TV: no light is lit, grown or pressed by it)
static void XCursor(BOOL on) {
    if (!on) { XLightsCursorGone();
        if (gTVCursor && gTVCursor == gArrowKept) { gTVCursor = nil; gCursorShape = 0; gCursorFaded = gCursorBig = NO; XArrowRest(); return; }   // (carried: it is out of sight already, and ready for the next time)
        [gTVCursor removeFromSuperview]; gTVCursor = nil; gCursorWindow.hidden = YES; gCursorWindow = nil;
        if (gTVHover) { [gTVRoot removeGestureRecognizer:gTVHover]; gTVHover = nil; }
        XL(@"[ext15] TV cursor hidden"); return; }
    if (!gTVRoot) { XL(@"[ext15] no TV desktop; run tvbar/tvadd first"); return; }
    if (!gTVHover) {
        gTVHover = [[UIHoverGestureRecognizer alloc] initWithTarget:[MSBExt15Hover shared] action:@selector(hover:)];
        [gTVRoot addGestureRecognizer:gTVHover];
    }
    double s = XTVScale();
    XPointerRead(); XCursorWatchFade();
    gCursorFaded = gCursorBig = NO; MSBDPtrShakeReset(&gCursorShake);
    if (gStayCarried) { gTVCursor = gArrowKept; gCursorShape = 0; if (gArrowKept.image != XCursorArrow(NO)) XArrowRest(); return; }   // (Ext15Carry.h: it rides on pointeruid's layer, in this same window)
    if (!gTVCursor) {
        gTVCursor = [[UIImageView alloc] initWithImage:XCursorArrow(NO)];
        gCursorShape = 0;
        gTVCursorPos = CGPointMake(gTVRoot.bounds.size.width / 2, gTVRoot.bounds.size.height / 2);
    }
    gTVCursor.alpha = 1; gTVCursor.transform = CGAffineTransformIdentity;
    if (!gCursorShape) gTVCursor.layer.anchorPoint = gArrowTip;
    gTVCursor.center = gTVCursorPos;
    [XCursorLayer() addSubview:gTVCursor];   // always on top (its own window above our TV menus)
    XL(@"[ext15] TV cursor shown at %@ (%.0fx)", NSStringFromCGPoint(gTVCursorPos), s);
}
// Menu rows under the TV cursor light up like under the real pointer (DMRow's own hovering + refresh; SpringBoard's TV menu windows only)
static __weak UIControl *gHoverRow;
BOOL MSBExt15MenuOpen(void);
// What lies over the desktop's windows, or beside them, and takes the pointer and the keys itself: the overview of all windows (Ext15Overview.h) and our own
// windows on the display (Ext15OwnWindows.h). Asked first at every way in, before the windows and the Dock; an open menu of ours comes before both.
// p: the cursor, in the TV root's points (its pixels). YES: taken, nobody else gets it.
enum { XLayerMove = 1, XLayerClick, XLayerRightClick, XLayerPress, XLayerDrag, XLayerRelease, XLayerScroll, XLayerKey };
static BOOL XLayerTakes(int kind, CGPoint p, id event);
static BOOL gOverviewUp;   // (the overview of all windows is open: Ext15Overview.h)
static MSBDTVDesks gTVDesks = { 1, 0 };   // (the display's desktops and the one that is shown: Ext15Desks.h)
static void XOverviewEnd(NSString *why, BOOL animated);   // (it closes before a window comes, goes or moves)
static void XOverviewSecond(void);
static void XOwnWindowsPointerGone(void);   // (our own windows here step back when the pointer leaves: Ext15OwnWindows.h)
static BOOL gLayerDrag;   // (the press that is down was taken by one of them: its moves and its release are too)
static void XCursorHover(CGPoint p) {
    if (XLayerTakes(XLayerMove, p, nil)) return;
    if (!gHoverRow && !MSBExt15MenuOpen()) return;   // (no menu: nothing to light up -- no window scan per pointer event)
    UIControl *row = nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
#pragma clang diagnostic pop
        if (w == gTVWindow || w == gCursorWindow || w.hidden || w.screen != gTVWindow.screen || w.windowLevel <= gTVWindow.windowLevel) continue;
        UIView *h = [w hitTest:[w convertPoint:p fromWindow:gTVWindow] withEvent:nil];
        for (UIView *v = h; v; v = v.superview) if ([NSStringFromClass([v class]) isEqualToString:@"DMRow"]) { row = (UIControl *)v; break; }
        if (h) break;
    }
    if (!row && gTVBarBox && gTVBarBox.alpha > 0.5 && CGRectContainsPoint(gTVBarBox.frame, p) && MSBExt15MenuOpen()) {   // (over another title of the bar: its menu, as on a Mac)
        gMenuAppOverride = MSBExt15TVActiveApp();
        @try { MSBExt15MenuHover(gTVWindow, p); } @finally { gMenuAppOverride = nil; }
    }
    if (row == gHoverRow) return;
    SEL setH = NSSelectorFromString(@"setHovering:"), refresh = NSSelectorFromString(@"refresh");
    UIControl *old = gHoverRow;
    if (old && [old respondsToSelector:setH]) { ((void (*)(id, SEL, BOOL))objc_msgSend)(old, setH, NO); if ([old respondsToSelector:refresh]) ((void (*)(id, SEL))objc_msgSend)(old, refresh); }
    if (row && [row respondsToSelector:setH] && row.enabled) { ((void (*)(id, SEL, BOOL))objc_msgSend)(row, setH, YES); if ([row respondsToSelector:refresh]) ((void (*)(id, SEL))objc_msgSend)(row, refresh); }
    gHoverRow = row;
}
// The TV Dock under the TV's cursor: the iPad Dock's own magnification. ROOT CAUSE of "the dock animation seems to be the older one" (KT's look,
// 21 Dec): this Dock had a magnification of its own from September. Each icon grew by a cosine of its centre's distance (2.5 icons to each side)
// and nothing else moved, so neighbours overlapped and the bar, the dots and the dividers stayed put under them; and it was set straight from the
// cursor's place, with no way in, so the icons were at full size in the one frame the cursor came in -- every crossing from the iPad lands on this
// Dock (XEnterTV). The iPad's Dock has had the wave since 1.8.9.7 and a row that holds still since 1.9.1.1. Now it is the same code:
// common/DockWave.h eases the cursor (MSBDDockWaveHoverStep) and solves the row (MSBDDockWaveSolve), with the iPad's own switch and amount
// (MSBDMagnification), once per frame of the TV. Here is only what this Dock is made of: its icons, their dots, the dividers and the bar.
#define XDOCK_ICON 54.0   // (an icon of the TV Dock and the bar's margin around the row, in desktop points: XTVDock)
#define XDOCK_PAD  10.0
#define XDOCK_GAP  10.0   // (between two icons)
static MSBDDockWaveHover gDockWave;   // (one cursor, one TV Dock: kept over a rebuild of the Dock, let go with the desktop)
static MSBDDockWaveEnds gDockWaveEnds;   // (1.9.5.2: how far this Dock's bar can go out on each side)
static CADisplayLink *gDockLink; static double gDockLinkLast;
static const void *kXDockDotKey = &kXDockDotKey;     // (on an icon: its running dot)
static const void *kXDockLineKey = &kXDockLineKey;   // (on a view of the icons' layer: it is a divider)
static UIView *XDockIconsOf(UIView *dock) { return dock ? objc_getAssociatedObject(dock, @selector(subviews)) : nil; }   // (the icons' layer, above the bar: XTVDock)
static CGFloat XDockMagnification(void) {   // (MacDock's: Settings > Dock > Magnify Icons and its amount; 1 = off)
    static CGFloat (*magFn)(void); static BOOL looked;
    if (!looked) { looked = YES; magFn = dlsym(RTLD_DEFAULT, "MSBDMagnification"); }
    return magFn ? magFn() : 1.0;
}
static void XDockWaveApply(UIView *dock) {   // the wave as it is now on that Dock's views (influence 0: everything where it rests)
    UIView *icons = XDockIconsOf(dock), *bar = dock.subviews.firstObject;
    if (!icons || !bar || bar == icons || !gTVRoot) return;
    NSArray<UIView *> *views = icons.subviews;   // (holds them while the plain array below points at them)
    __unsafe_unretained UIView *item[MSBD_DOCK_WAVE_MAX];
    double restX[MSBD_DOCK_WAVE_MAX], w[MSBD_DOCK_WAVE_MAX], h[MSBD_DOCK_WAVE_MAX];
    int n = 0;
    for (UIView *v in views) {   // (left to right, as XTVDock puts them in; a view's centre and bounds do not change with its transform)
        if (n >= MSBD_DOCK_WAVE_MAX) break;
        if (!objc_getAssociatedObject(v, @selector(applicationBundleID))) continue;
        item[n] = v; restX[n] = v.center.x; w[n] = v.bounds.size.width; h[n] = v.bounds.size.height; n++;
    }
    CGRect tv = [icons convertRect:gTVRoot.bounds fromView:gTVRoot];   // (the TV in this Dock's points: the room on each side, less 2 pt as on the iPad)
    double restW = icons.bounds.size.width;
    double roomL = MAX(0.0, -CGRectGetMinX(tv) - 2.0), roomR = MAX(0.0, CGRectGetMaxX(tv) - restW - 2.0);
    MSBDDockWave wv;
    MSBDDockWaveSolve(n, restX, w, h, gDockWave.smooth, XDockMagnification(), gDockWave.influence, MSBD_DOCK_WAVE_RANGE, roomL, roomR, &gDockWaveEnds, &wv);
    BOOL on = gDockWave.influence > 0.0 && wv.n > 0;
    BOOL animWas = [UIView areAnimationsEnabled];   // (as performWithoutAnimation: does; a block cannot take the arrays above -- Dock.x -dm_apply)
    [UIView setAnimationsEnabled:NO];
    for (int i = 0; i < n; i++) {
        item[i].transform = on ? CGAffineTransformMake(wv.scale[i], 0, 0, wv.scale[i], wv.tx[i], wv.ty[i]) : CGAffineTransformIdentity;
        UIView *dot = objc_getAssociatedObject(item[i], kXDockDotKey);   // (goes along with its icon, on its own row)
        dot.transform = on ? CGAffineTransformMakeTranslation(wv.tx[i], 0) : CGAffineTransformIdentity;
    }
    for (UIView *v in views) {
        if (!objc_getAssociatedObject(v, kXDockLineKey)) continue;
        v.transform = on ? CGAffineTransformMakeTranslation(MSBDDockWaveDividerTx(&wv, restX, w, v.center.x), 0) : CGAffineTransformIdentity;
    }
    double x = 0, width = restW;
    MSBDDockWaveWiden(0, restW, on ? wv.left : 0, on ? wv.right : 0, &x, &width);   // (the bar grows as the icons part; never the Dock's own frame: the desktop's room is read from it)
    CGRect f = CGRectMake(x, 0, width, icons.bounds.size.height);
    if (!CGRectEqualToRect(bar.frame, f)) bar.frame = f;
    [UIView setAnimationsEnabled:animWas];
}
static void XDockLinkStop(void) { [gDockLink invalidate]; gDockLink = nil; }
@interface MSBExt15DockLink : NSObject
+ (instancetype)shared; - (void)tick:(CADisplayLink *)l;
@end
@implementation MSBExt15DockLink
+ (instancetype)shared { static MSBExt15DockLink *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [MSBExt15DockLink new]; }); return s; }
- (void)tick:(CADisplayLink *)l {
    if (!gTVDock) { XDockLinkStop(); gDockWave = (MSBDDockWaveHover){0}; return; }
    double dt = MSBDLinkStep(l.timestamp, l.targetTimestamp, &gDockLinkLast);   // (to the frame it is shown on: MotionFeel.h)
    int goesOn = MSBDDockWaveHoverStep(&gDockWave, XDockMagnification() > 1.0001, dt);
    XDockWaveApply(gTVDock);
    if (!goesOn) XDockLinkStop();   // (settled under a resting cursor, or gone: nothing runs)
}
@end
static void XDockLinkStart(void) {
    if (gDockLink || !gTVWindow.screen) return;
    gDockLinkLast = 0;
    gDockLink = [gTVWindow.screen displayLinkWithTarget:[MSBExt15DockLink shared] selector:@selector(tick:)];   // (the TV's own rate)
    [gDockLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
static void XDockPointerGone(void) {   // (off the Dock, or off the TV: the wave eases out)
    if (!gDockWave.over) return;
    gDockWave.over = 0;
    XDockLinkStart();
}
static void XDockMagnify(CGPoint p) {   // (the cursor's frame work: once per TV frame while it moves)
    UIView *icons = XDockIconsOf(gTVDock);
    if (!icons) return;
    CGFloat mag = XDockMagnification();
    CGPoint l = [gTVRoot convertPoint:p toView:icons];
    // Over the Dock: its bar, as on the iPad; the strip under it down to the TV's edge too (a Mac's Dock has no dead strip there), and, while the wave
    // shows, as far up as a grown icon reaches.
    double rise = gDockWave.influence > 0.0 ? MAX(0.0, (mag - 1.0) * XDOCK_ICON - XDOCK_PAD) : 0.0;
    BOOL over = mag > 1.0001 && gTVDock.alpha >= 0.5 && l.x >= 0.0 && l.x <= icons.bounds.size.width && l.y >= -rise;
    if (!over) { XDockPointerGone(); return; }
    MSBDDockWaveHoverAt(&gDockWave, l.x);
    XDockLinkStart();
}
static CGPoint XCursorShownPos(void) { return gStayCarried ? gTVCursorPos : gTVCursor ? gTVCursor.layer.position : CGPointZero; }
// Cursor smoothness (owner, 29 Sep 18:3x). Measured on the real path (125 Hz trackpad events -> backboardd -> 120 hover events/s; TV 60 Hz):
// the cursor was drawn wherever the last event put it, so each TV frame showed 1, 2 or 3 events' worth of motion depending on where the
// events fell against the TV's frames -- step per frame sd 21 %, min 6 max 24 px at a steady 12.4 px (aliasing), and every event made its own
// Core Animation commit. Now motion is RESAMPLED at the TV's frames: the hover handler only records (time, position); a display link of the
// TV screen draws, once per TV frame, the position interpolated at (frame time - ~1.2 input intervals), so every frame advances by the motion
// of exactly one frame period. One commit per TV frame; the hover-driven UI (menu rows, full-screen chrome reveal, Dock magnification, banner
// pause) runs once per frame too. The link pauses itself when the cursor is still (no wakeups while idle). Acceleration: the motion is the
// hidden system pointer's own (backboardd's curve), so it already feels exactly like the iPad's pointer.
// Teleports (entering the TV, triggers) are drawn immediately (XCursorMoveTo); pointer motion goes through XCursorMotion.
#define XCUR_RING 16
static double gCurT[XCUR_RING]; static CGPoint gCurP[XCUR_RING]; static int gCurHead, gCurCount;
static double gCurInterval = 1.0 / 120, gCurLastEvent, gCurWindow = 0.028; static CGPoint gCurShown; static BOOL gCurDirty;
static CADisplayLink *gCurLink;
static void XTextHoverQuery(CGPoint p, BOOL trailing); static void XHoverOver(NSString *bundle);
static void XCursorSetShape(int shape, CGFloat beamLen);
static BOOL XCursorOverEdge(CGPoint p);   // (with the drags below: a window's edge is under it, its resize pointer is up)
static void XCursorFrameWork(CGPoint p) {
    if (!XCursorOverEdge(p)) { if (gCursorShape == 2) XCursorSetShape(0, 0); XTextHoverQuery(p, NO); }
    XCursorHover(p);
    XChromeFollowCursor(p);
    XDockMagnify(p);
    XLightsFollowCursor(p);
    if (gBannerHolder) XBannerHover(p);
}
static void XCursorDraw(CGPoint p) {
    if (CGPointEqualToPoint(p, gCurShown) && CGPointEqualToPoint(gTVCursor.layer.position, p)) return;
    gCurShown = p;
    gTVCursor.layer.position = p;   // (a UIView's own layer: no implicit animation; the commit rides the display link's run loop pass)
}
@interface MSBExt15CursorLink : NSObject
+ (instancetype)shared; - (void)tick:(CADisplayLink *)l;
@end
@implementation MSBExt15CursorLink
+ (instancetype)shared { static MSBExt15CursorLink *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [MSBExt15CursorLink new]; }); return s; }
- (void)tick:(CADisplayLink *)l {
    if ((gStayCarried || !gOnTV) && XCarryTick(l)) return;
    if (!gTVCursor) { [gCurLink invalidate]; gCurLink = nil; gCurCount = 0; return; }
    if (gCurCount == 0) { l.paused = YES; return; }
    double D = MIN(0.02, MAX(0.004, gCurInterval * 1.2));
    double r = l.timestamp - D;
    int newest = (gCurHead + XCUR_RING - 1) % XCUR_RING;
    CGPoint p = gCurP[newest];
    if (r < gCurT[newest]) {
        // Least-squares line through the samples of the last ~28 ms (and any after r), evaluated at r: arrival-time noise (sd ~1 ms on
        // 8.3 ms) and a coalesced double report (two trackpad reports in one iPad frame) are spread instead of shown as a jolt; on a
        // steady motion it is exact, and at a stop r passes the newest sample, which is then drawn exactly (no overshoot).
        double st = 0, sx = 0, sy = 0, stt = 0, stx = 0, sty = 0; int n = 0; double t0 = gCurT[newest];
        for (int k = 0; k < gCurCount; k++) {
            int i = (gCurHead + XCUR_RING - 1 - k) % XCUR_RING;
            if (gCurT[i] < r - gCurWindow && n >= 2) break;
            double t = gCurT[i] - t0; st += t; sx += gCurP[i].x; sy += gCurP[i].y; stt += t * t; stx += t * gCurP[i].x; sty += t * gCurP[i].y; n++;
        }
        double den = n * stt - st * st, tr = r - t0;
        if (n >= 2 && den > 1e-12) {
            double bx = (n * stx - st * sx) / den, ax = (sx - bx * st) / n, by = (n * sty - st * sy) / den, ay = (sy - by * st) / n;
            p = CGPointMake(ax + bx * tr, ay + by * tr);
        }
    }
    XCursorDraw(p);
    if (gCSDrawn) { [gCSDrawn addObject:@[@(l.timestamp), @(p.x), @(p.y), @(gCSEventsSinceFrame), @(l.targetTimestamp - l.timestamp)]]; gCSEventsSinceFrame = 0; }
    if (gCurDirty) { gCurDirty = NO; XCursorFrameWork(gTVCursorPos); }
    if (CGPointEqualToPoint(p, gCurP[newest]) && CACurrentMediaTime() - gCurLastEvent > 0.25) { l.paused = YES; gCurCount = 0; }
}
@end
static void XCursorLinkWake(void) {
    if (!gCurLink && gTVWindow.screen) {
        gCurLink = [gTVWindow.screen displayLinkWithTarget:[MSBExt15CursorLink shared] selector:@selector(tick:)];
        gCurLink.preferredFramesPerSecond = 0;   // (the TV's own rate)
        [gCurLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    gCurLink.paused = NO;
}
static CGPoint XCursorClamp(CGPoint p) { CGRect b = gTVRoot.bounds; return CGPointMake(MAX(0, MIN(b.size.width, p.x)), MAX(0, MIN(b.size.height, p.y))); }
static void XCursorMotion(CGPoint p) {   // pointer motion: recorded now, drawn at the TV's next frame (resampled)
    if (!gTVCursor || !gTVRoot) return;
    p = XCursorClamp(p);
    double now = CACurrentMediaTime();
    if (gCurCount == 0) {   // (starting from rest: the resting position is the first sample, so the first frame does not jump)
        gCurT[gCurHead] = now - gCurInterval; gCurP[gCurHead] = gTVCursorPos; gCurHead = (gCurHead + 1) % XCUR_RING; gCurCount = 1;
    } else { double dt = now - gCurLastEvent; if (dt > 0.002 && dt < 0.05) gCurInterval = gCurInterval * 0.9 + dt * 0.1; }
    gCurT[gCurHead] = now; gCurP[gCurHead] = p; gCurHead = (gCurHead + 1) % XCUR_RING; if (gCurCount < XCUR_RING) gCurCount++;
    gCurLastEvent = now; gTVCursorPos = p; gCurDirty = YES;
    if (gCurLink && !gCurLink.paused) return;
    XCursorLinkWake();
}
static void XCursorMoveTo(CGPoint p) {   // teleport: drawn now
    if (!gTVCursor || !gTVRoot) return;
    p = XCursorClamp(p);
    gTVCursorPos = p; gCurCount = 0; gCurDirty = NO;
    if (gStayCarried) { CGFloat k = XPointerGain(); XCarryAsk(1, p.x / k, p.y / k); } else XCursorDraw(p);
    XCursorFrameWork(p);
}
static BOOL gCursorResample = YES;   // (ext15_resample_0: the old immediate drawing, for before/after measurements)
static void XCursorPointerMoved(CGPoint p) { if (gCSEvents) [gCSEvents addObject:@[@(CACurrentMediaTime()), @(p.x - gTVCursorPos.x), @(p.y - gTVCursorPos.y)]]; if (gCursorFaded) XCursorFade(NO); if (gCursorResample) XCursorMotion(p); else XCursorMoveTo(p); }
// cclick: hit-test what our cursor is over. Our OWN chrome (Dock icons, window title bars / traffic lights) is hit-tested by us and acted on here.
// Clicking INTO a hosted third-party app's content is NOT solved without backboardd's per-display hit-testing (synthetic touches are routed by the
// sender's display on 15; see notes 01:17-01:37) -- documented, not faked.
// A click of the TV cursor on SpringBoard UI of ours that has no control to press (a notification row in the Today View, a banner -- gesture
// recognizers) becomes a real touch in that window: a UITouch with a digitizer IOHIDEvent through -[UIApplication sendEvent:], the same
// technique as the in-app clicks (AppBridge.x MABSendTVTouch), here for SpringBoard's own windows.
typedef struct __IOHIDEvent *XSBHIDEv;
static UITouch *gSBTouch;
static BOOL XPointerTouchInProgress(void);
// The event our own touches travel in. It is never SpringBoard's shared touches event (-[UIApplication _touchesEvent]) while a real press is in
// that one: _clearTouches there took the REAL pointer press out while the button was still down (a drag on a banner or in Control Center on the
// TV begins under a held button, XDragBegin), so its release found no touch, the press never ended for UIKit, and UIKit gives SpringBoard no
// hover while a pointer press is down -- the TV's cursor stood still, clicks and scrolls did nothing, until a lock ended every touch (the same
// dead state as 29 Sep 07:17: a press without a release). MacAppBridge makes such an event for apps that have none (MABSendTVTouchRaw).
static UIEvent *XSBTouchEvent(void) {
    static UIEvent *own;
    Class c = NSClassFromString(@"UITouchesEvent"); SEL mk = NSSelectorFromString(@"_init");
    if (!own && [c instancesRespondToSelector:mk]) own = ((id (*)(id, SEL))objc_msgSend)([c alloc], mk);
    if (own) return own;
    if (XPointerTouchInProgress()) return nil;   // (no event of our own to be had: rather no touch than a real press lost)
    return ((id (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"_touchesEvent"));
}
static void XSBTouch(UIWindow *w, CGPoint wp, UITouchPhase phase) {
    static XSBHIDEv (*createHand)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, Boolean, Boolean, uint32_t);
    static XSBHIDEv (*createFinger)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, Boolean, Boolean, uint32_t);
    static void (*append)(XSBHIDEv, XSBHIDEv, uint32_t); static void (*setInt)(XSBHIDEv, uint32_t, long);
    static dispatch_once_t once;
    dispatch_once(&once, ^{ void *io = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        createHand = dlsym(io, "IOHIDEventCreateDigitizerEvent"); createFinger = dlsym(io, "IOHIDEventCreateDigitizerFingerEvent"); append = dlsym(io, "IOHIDEventAppendEvent"); setInt = dlsym(io, "IOHIDEventSetIntegerValue"); });
    UIApplication *app = [UIApplication sharedApplication];
    UITouch *t = gSBTouch;
    if (phase != UITouchPhaseBegan && !t) return;   // (its press found no view: a move or a release without a press is no touch)
    XSBHIDEv hid = NULL;
    @try {
    if (phase == UITouchPhaseBegan) {
        UIView *hit = [w hitTest:wp withEvent:nil];
        if (!hit) return;
        t = [[UITouch alloc] init]; gSBTouch = t;
        ((void (*)(id, SEL, NSUInteger))objc_msgSend)(t, NSSelectorFromString(@"setTapCount:"), 1);
        ((void (*)(id, SEL, id))objc_msgSend)(t, NSSelectorFromString(@"setWindow:"), w);
        ((void (*)(id, SEL, id))objc_msgSend)(t, NSSelectorFromString(@"setView:"), hit);
        if ([t respondsToSelector:NSSelectorFromString(@"setGestureView:")]) ((void (*)(id, SEL, id))objc_msgSend)(t, NSSelectorFromString(@"setGestureView:"), hit);
        if ([t respondsToSelector:NSSelectorFromString(@"_setIsFirstTouchForView:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(t, NSSelectorFromString(@"_setIsFirstTouchForView:"), YES);
        if ([t respondsToSelector:NSSelectorFromString(@"setIsTap:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(t, NSSelectorFromString(@"setIsTap:"), YES);
    }
    ((void (*)(id, SEL, CGPoint, BOOL))objc_msgSend)(t, NSSelectorFromString(@"_setLocationInWindow:resetPrevious:"), wp, phase == UITouchPhaseBegan);
    ((void (*)(id, SEL, NSTimeInterval))objc_msgSend)(t, NSSelectorFromString(@"setTimestamp:"), [NSProcessInfo processInfo].systemUptime);
    ((void (*)(id, SEL, long))objc_msgSend)(t, NSSelectorFromString(@"setPhase:"), (long)phase);
    if (createHand && createFinger && append) {
        BOOL touching = phase != UITouchPhaseEnded && phase != UITouchPhaseCancelled;
        hid = createHand(kCFAllocatorDefault, mach_absolute_time(), 3, 0, 0, 0x2, 0, 0, 0, 0, 0, 0, 0, 1, 0);
        if (hid) { if (setInt) setInt(hid, 0xb0019, 1);
            XSBHIDEv f = createFinger(kCFAllocatorDefault, mach_absolute_time(), 1, 2, phase == UITouchPhaseMoved ? 0x4 : 0x3, wp.x, wp.y, 0, touching ? 0.5 : 0, 0, touching, touching, 0);
            if (f) { if (setInt) setInt(f, 0xb0019, 1); append(hid, f, 0); CFRelease(f); } }
    }
    if (hid && [t respondsToSelector:NSSelectorFromString(@"_setHidEvent:")]) ((void (*)(id, SEL, void *))objc_msgSend)(t, NSSelectorFromString(@"_setHidEvent:"), hid);
    UIEvent *ev = XSBTouchEvent();
    if (ev) {
        ((void (*)(id, SEL))objc_msgSend)(ev, NSSelectorFromString(@"_clearTouches"));
        if ([ev respondsToSelector:NSSelectorFromString(@"_setTimestamp:")]) ((void (*)(id, SEL, NSTimeInterval))objc_msgSend)(ev, NSSelectorFromString(@"_setTimestamp:"), t.timestamp);   // (the event's time = its touch's, as UIKit's own)
        if (hid && [ev respondsToSelector:NSSelectorFromString(@"_setHIDEvent:")]) ((void (*)(id, SEL, void *))objc_msgSend)(ev, NSSelectorFromString(@"_setHIDEvent:"), hid);
        ((void (*)(id, SEL, id, BOOL))objc_msgSend)(ev, NSSelectorFromString(@"_addTouch:forDelayedDelivery:"), t, NO);
        [app sendEvent:ev];
        if ((phase == UITouchPhaseEnded || phase == UITouchPhaseCancelled) && [ev respondsToSelector:NSSelectorFromString(@"_removeTouch:")]) {   // (an ended touch leaves its event, as UIKit's own do: MABSendTVTouchRaw)
            @try { ((void (*)(id, SEL, id))objc_msgSend)(ev, NSSelectorFromString(@"_removeTouch:"), t); } @catch (id e) {}
        }
    }
    } @catch (NSException *e) { XL(@"[ext15] SpringBoard touch threw %@", e); }
    if (hid) CFRelease(hid);
    if (phase == UITouchPhaseEnded || phase == UITouchPhaseCancelled) gSBTouch = nil;
}
static void XSBTap(UIWindow *w, CGPoint wp) {
    XSBTouch(w, wp, UITouchPhaseBegan);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(70 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ XSBTouch(w, wp, UITouchPhaseEnded); });
}
static void XTVAddFwd(NSString *bundle);
static BOOL XCursorClickApp(CGPoint tvPoint, int kind);   // (defined with the TV apps below: a click on a hosted app's content goes into the app)
static void XDragBegin(BOOL scroll); static void XDragMove(CGPoint translation, BOOL end);   // (with the TV apps below)
static UIView *gCCHolder; static __weak UIView *gCCHome, *gCCView; static NSTimer *gCCTimer;   // (Control Center on the TV)

static void XShowControlCenterOnTV(void); static BOOL XInSystemHolder(CGPoint tvPoint);
static void XBoxToFront(UIView *box);
static BOOL XBannerPortalClick(CGPoint tvPoint);
static NSString *gTVActiveBundle;   // (the TV's active app: with XFocusScene below)
// The TV Dock's Finder icon (owner, 2 Oct). Finder's windows are native windows of ours. One asked for here is shown here, in a holder of this
// desktop (statusbar/MSBDNativeWindowDisplay.h, Ext15OwnWindows.h): the icon's click is the iPad Dock icon's own path -- Finder's windows HERE come
// forward, one put away here comes back, none -> a new window here. The click's time is what says "asked on the TV" (MSBExt15AskedOnTV).
static void XHintOnTV(NSString *text);
static void XFinderFromTV(void) {
    XClosePanel(@"Finder");
    gTVMenuClickAt = CACurrentMediaTime();
    XL(@"[ext15] TV Dock: Finder, on the TV");
    notify_post("com.besiktasliseba.macstatusbar.finder.dock");
}
// A window of our own that already is on the iPad and is asked for from the TV -- Activity Monitor open there, say -- comes forward on the iPad, and the TV
// says so. Called by -[DMNativeWindow show] for a window it shows on the iPad; only within a second and a half of a click on the TV (a menu's row runs after the menu's close).
void MSBExt15OwnWindowShown(NSString *appName) {
    if (!gOnTV || CACurrentMediaTime() - gTVMenuClickAt > 1.5) return;
    gTVMenuClickAt = 0;
    XHintOnTV([NSString stringWithFormat:@"%@ opens on the iPad", MSBDShownOwnApp(appName.length ? appName : @"Finder")]);
}
static void XHintOnTV(NSString *text) {   // (a line above the TV's Dock, 1.6 s: never a silent click)
    if (!gTVRoot) return;
    CGFloat k = XTVScale();
    UILabel *hud = [UILabel new];
    hud.text = text; hud.font = [UIFont systemFontOfSize:15 * k weight:UIFontWeightMedium]; hud.textColor = UIColor.whiteColor;
    hud.textAlignment = NSTextAlignmentCenter; hud.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.85];
    hud.layer.cornerRadius = 10 * k; hud.clipsToBounds = YES;
    CGSize sz = [hud sizeThatFits:CGSizeMake(1000 * k, 100 * k)]; sz = CGSizeMake(sz.width + 28 * k, sz.height + 14 * k);
    CGFloat y = gTVDock ? CGRectGetMinY(gTVDock.frame) - sz.height - 12 * k : gTVRoot.bounds.size.height - 140 * k;
    hud.frame = CGRectMake(MAX(8 * k, MIN(gTVRoot.bounds.size.width - sz.width - 8 * k, gTVCursorPos.x - sz.width / 2)), y, sz.width, sz.height);
    [gTVRoot addSubview:hud]; if (gTVCursor.superview == gTVRoot) [gTVRoot bringSubviewToFront:gTVCursor];
    hud.alpha = 0;   // (text: it fades in and out, and does not move)
    MSBAnimate(kMSBDFadeTime, 0, 0, 0, ^{ hud.alpha = 1; }, nil);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBAnimate(0.25, 0, 0, 0, ^{ hud.alpha = 0; }, ^(BOOL f) { [hud removeFromSuperview]; }); });
}
// What a click of the TV's cursor in one of our own windows (a menu, a panel, a dialog) has to be: the control's actions, or a real tap.
// The catch-all under every menu is a DMOverlayControl since 1.8.9.8 (a plain UIControl before; MSBDMenuWindow.x DMMakeOverlayFor): no control to
// press -- its real tap closes the menu, or goes to the title under the cursor (DMTitleTapSwitch). Its actions sent instead closed the menu for a
// click on another title and for a click on a widget or a notification in the clock's panel. UIKit's own switches, tabs and sliders act on
// touches, not on their touch-up action: a real tap too. Everything else of ours is a button or a row: its actions.
static BOOL XClickIsRealTap(UIView *control) {
    NSString *c = NSStringFromClass([control class]);
    if ([c isEqualToString:@"DMOverlayControl"] || [c isEqualToString:@"UIControl"]) return YES;
    return [control isKindOfClass:[UISwitch class]] || [control isKindOfClass:[UISegmentedControl class]] || [control isKindOfClass:[UISlider class]]
        || [control isKindOfClass:[UITextField class]];
}
static BOOL XEdgeClick(CGPoint p);   // (with XEdgeAt)
static void XCursorClick(void) {
    if (!gTVCursor || !gTVRoot) { XL(@"[ext15] no TV cursor"); return; }
    if (XBannerPortalClick(gTVCursorPos)) return;
    if (XLayerTakes(XLayerClick, gTVCursorPos, nil)) return;
    {   // SpringBoard's other windows on the TV above our desktop (our menus' window, level 1040): top-most first
        NSMutableArray<UIWindow *> *ws = [NSMutableArray array];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows)
#pragma clang diagnostic pop
            if (w != gTVWindow && w != gCursorWindow && !w.hidden && w.screen == gTVWindow.screen && w.windowLevel > gTVWindow.windowLevel) [ws addObject:w];
        [ws sortUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel > b.windowLevel ? NSOrderedAscending : NSOrderedDescending; }];
        for (UIWindow *w in ws) {
            CGPoint wp = [w convertPoint:gTVCursorPos fromWindow:gTVWindow];
            UIView *h = [w hitTest:wp withEvent:nil];
            if (!h) continue;
            XL(@"[ext15] cursor click at %@ in %@ (level %.0f) -> %@", NSStringFromCGPoint(gTVCursorPos), NSStringFromClass([w class]), w.windowLevel, NSStringFromClass([h class]));
            BOOL hasControl = NO; for (UIView *v = h; v; v = v.superview) if ([v isKindOfClass:[UIControl class]]) { hasControl = !XClickIsRealTap(v); break; }
            if (!hasControl) {   // (gesture-driven UI of ours -- a notification row, a banner: a real tap; an app it opens comes to the TV)
                gTVMenuClickAt = CACurrentMediaTime();
                XL(@"[ext15] ... no control there: a real tap into %@ at %@", NSStringFromClass([w class]), NSStringFromCGPoint(wp));
                XSBTap(w, wp);
                return;
            }
            for (UIView *v = h; v; v = v.superview) if ([v isKindOfClass:[UIControl class]]) {
                if (!((UIControl *)v).enabled) { XL(@"[ext15] ... a disabled %@: nothing happens (the menu stays open)", NSStringFromClass([v class])); break; }   // (macOS)
                gMenuAppOverride = MSBExt15TVActiveApp();   // (a menu row's action about "the app" = the TV's active app)
                gTVMenuClickAt = CACurrentMediaTime();
                SEL fire = NSSelectorFromString(@"fire:forEvent:");
                UIEvent *click = [v isKindOfClass:NSClassFromString(@"DMRow")] && [v respondsToSelector:fire]
                    ? ((id (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"_touchesEvent")) : nil;
                @try {
                    if (click) ((void (*)(id, SEL, id, id))objc_msgSend)(v, fire, v, click);   // (a menu's row, with an event: a picked row blinks before its menu closes, as on the iPad)
                    else {
                        [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchDown];
                        [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchUpInside];
                    }
                } @finally { gMenuAppOverride = nil; }
                XL(@"[ext15] ... its control %@ ran its actions", NSStringFromClass([v class]));
                break;
            }
            return;
        }
    }
    UIView *hit = [gTVRoot hitTest:gTVCursorPos withEvent:nil];
    XL(@"[ext15] cursor click at %@ -> %@ (%p)", NSStringFromCGPoint(gTVCursorPos), hit ? NSStringFromClass([hit class]) : @"nothing", hit);
    if (gTVPanel && ![hit isDescendantOfView:gTVPanel] && ![hit isDescendantOfView:gTVDock]) { XClosePanel(@"click outside"); return; }
    if (gTVPanel && [hit isDescendantOfView:gTVPanel] && !objc_getAssociatedObject(hit, @selector(applicationBundleID)) && !objc_getAssociatedObject(hit, @selector(path))) {   // (panel background)
        if ([objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"applibrary"]) XClosePanel(@"click on Launchpad's background");   // (macOS Launchpad)
        return; }
    if (XEdgeClick(gTVCursorPos) || XCursorClickApp(gTVCursorPos, 1)) return;
    // our Dock: an icon image view carries its bundle id (set in XTVDock); launch/activate it like a Dock tap
    NSString *bundle = objc_getAssociatedObject(hit, @selector(applicationBundleID));
    if (bundle.length && gTVPanel && [objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"spotlight"] && [hit isDescendantOfView:gTVPanel]) { void XSpotOpenFwd(NSString *); XSpotOpenFwd(bundle); return; }
    if ([bundle isEqualToString:@"@applibrary"]) { XToggleAppLibrary(); return; }
    if ([bundle isEqualToString:@"@finder"]) { XFinderFromTV(); return; }
    if ([bundle hasPrefix:@"@lppage:"]) { void XLaunchpadGoToFwd(NSUInteger); XLaunchpadGoToFwd((NSUInteger)[[bundle substringFromIndex:8] integerValue]); return; }
    if ([bundle isEqualToString:@"@downloads"]) { XToggleDownloads(); return; }
    if ([bundle isEqualToString:@"@downloadsfrom"]) { XShowDownloadSources(CGPointZero); return; }
    if ([bundle isEqualToString:@"@downloadsback"]) { XClosePanel(@"back to Downloads"); XToggleDownloads(); return; }
    if ([bundle hasPrefix:@"@src:"]) { XToggleDownloadSource(hit, [bundle substringFromIndex:5]); return; }
    NSString *pathItem = objc_getAssociatedObject(hit, @selector(path));
    if (pathItem.length) { XOpenDownload(hit); return; }
    if (bundle.length && gTVPanel) { XClosePanel(@"an app was chosen"); }
    if (bundle.length) {
        XL(@"[ext15] Dock icon clicked: %@", bundle);
        @try {
            id app = ((id (*)(id, SEL, id))objc_msgSend)(XCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bundle);
            if (app) XTVAddFwd(bundle);   // put it on the TV desktop (forward-declared; opens it first when it is not running)
        } @catch (NSException *e) { XL(@"[ext15] dock launch threw %@", e); }
        return;
    }
    // our own controls on the TV (the Mac menu bar's buttons, our menus once open): the click is their tap -- the control's actions run, the way
    // a finger on the iPad's copy runs them (29 Sep: first try at menus on the TV; the menu opens next to the bar that was clicked)
    for (UIView *v = hit; v && v != gTVRoot; v = v.superview) {
        if ([v isKindOfClass:[UIControl class]] && ((UIControl *)v).enabled) {
            XL(@"[ext15] cursor click on our control %@ (%p): its actions run", NSStringFromClass([v class]), v);
            gMenuAppOverride = MSBExt15TVActiveApp();   // (a menu built now is about the TV's active app)
            gTVClickRunning = YES; gTVMenuClickAt = CACurrentMediaTime();   // (anything it launches comes to the TV)
            @try {
                [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchDown];
                [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchUpInside];
            } @finally { gMenuAppOverride = nil; gTVClickRunning = NO; }
            XLightsFollowCursor(gTVCursorPos);   // (a light of the menu bar: its own touch-up put the symbols off, and the cursor is still on it -- 58k)
            return;
        }
    }
    // the TV menu bar's status area without a control (Wi-Fi / battery -> Control Center, like a tap on the iPad's bar): a real tap on it
    if (hit && gTVBarBox && [hit isDescendantOfView:gTVBarBox]) {   // (the TV bar's status icons: Control Center, on the TV -- the factory-made bar has no action of its own)
        gTVMenuClickAt = CACurrentMediaTime();
        XL(@"[ext15] ... TV menu bar status area: Control Center on the TV");
        XShowControlCenterOnTV();
        return;
    }
    // The empty desktop (the picture view takes no touches, so the root itself is hit): it is Finder's, as on a Mac and on the iPad with no app in front.
    // The TV's menu bar says Finder, and its Window menu no longer acts on the window clicked before. The windows stay where they are.
    if (hit == gTVRoot) {
        if (gTVActiveBundle) { XL(@"[ext15] click on the TV's empty desktop: Finder in its menu bar (was %@)", gTVActiveBundle); gTVActiveBundle = nil; XRelayoutTVBar(); }
        return;
    }
#if DEBUG
    // (tests only: a click that did nothing is shown on the view it hit. It ran in every build: a click between two icons of the TV Dock lit up the
    //  whole Dock as a white rectangle for a moment)
    if (hit && hit != gTVRoot) { UIColor *was = hit.backgroundColor; hit.backgroundColor = [UIColor colorWithWhite:1 alpha:0.4];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ hit.backgroundColor = was; }); }
#endif
}
// A right click at the cursor. A menu of ours is open there or elsewhere: it is a click (a row runs, anywhere else the menu closes, as on a Mac). One of the
// parts over the desktop takes it, or an icon of the Dock, or the app under the cursor does, whose own menu opens; the rest of the desktop has no menu yet.
static NSString *XAppAt(CGPoint tvPoint, CGPoint *scenePoint);
static BOOL XDockRightClick(CGPoint tvPoint);   // (with XTVDock)
static void XCursorRightClick(void) {
    if (!gTVCursor || !gTVRoot) return;
    if (MSBExt15MenuOpen()) { XCursorClick(); return; }
    if (XLayerTakes(XLayerRightClick, gTVCursorPos, nil)) return;
    if (XDockRightClick(gTVCursorPos)) return;
    if (gTVPanel || XInSystemHolder(gTVCursorPos)) return;
    CGPoint sp = CGPointZero;
    if (XAppAt(gTVCursorPos, &sp)) XCursorClickApp(gTVCursorPos, MSBDABTVRightClick);
}
// gmouse_<0|1>: request/stop raw global mouse events routed to our TV window's CA context, so the cursor can be driven by the real trackpad. The
// events are delivered by backboardd to that context; whether SpringBoard receives them as raw deltas here is what the owner's trackpad test confirms.
static void XGlobalMouse(BOOL on) {
    id svc = XCall(objc_getClass("BKSMousePointerService"), @"sharedInstance");
    if (!svc) { XL(@"[ext15] no pointer service"); return; }
    if (!on) { gGlobalMouseAssertion = nil; XL(@"[ext15] global mouse events released"); return; }
    if (!gTVWindow) { XL(@"[ext15] no TV window"); return; }
    id ctx = XCall(gTVWindow, @"_context");
    unsigned cid = ctx && [ctx respondsToSelector:NSSelectorFromString(@"contextId")] ? ((unsigned (*)(id, SEL))objc_msgSend)(ctx, NSSelectorFromString(@"contextId")) : 0;
    NSString *uuid = XDisplayUUID(@"m");   // physical trackpad lives on the builtin display (display arg is a UUID string, like suppression)
    if (!cid || !uuid) { XL(@"[ext15] gmouse: context %u uuid %@", cid, uuid); return; }
    @try {
        gGlobalMouseAssertion = ((id (*)(id, SEL, id, unsigned))objc_msgSend)(svc, NSSelectorFromString(@"requestGlobalMouseEventsForDisplay:targetContextID:"), uuid, cid);
    } @catch (NSException *e) { XL(@"[ext15] gmouse threw %@", e); return; }
    XL(@"[ext15] global mouse events for ctx %u: %@", cid, XShort(gGlobalMouseAssertion, 200));
}

static void XTVAdd(NSString *bundle, double scale);   // (defined later)
static void XFocusScene(id scene, NSString *why);
void MSBExt15OpenWindowed(NSString *bundle);   // (StatusBar.x: opens the app in a window on the iPad, the opennorm_ path)
static id XSceneQuiet(NSString *bundle) {
    id mgr = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
    SEL q = NSSelectorFromString(@"scenesPassingTest:");
    if (![mgr respondsToSelector:q]) return nil;
    NSArray *list = ((id (*)(id, SEL, id))objc_msgSend)(mgr, q, ^BOOL(id sc) { return XSceneIsOf(XCall(sc, @"identifier"), bundle); });
    return XMainSceneIn(list);
}
static BOOL XTVBringBack(NSString *bundle);   // (with the TV apps below)
static BOOL XTVTookItsWindow(NSString *bundle);
static void XTVDropStale(NSString *bundle, NSString *why);
// An app opened from one of our menus ON THE TV (Go menu, a Settings page) belongs on the TV: once it is up, it moves there. Only within a second of
// a click on a TV menu row (the row's action runs after the menu's close animation, 0.15 s).
static void XMoveToTVWhenUp(NSString *bundle, int tries);
BOOL MSBExt15DesktopUp(void);
BOOL MSBExt15DesktopUp(void) { return gTVWindow != nil && gTVDock != nil; }
void MSBExt15AfterTVMenuOpen(NSString *bundle);
BOOL MSBExt15TVMenuChosen(void) { return gTVWindow && CACurrentMediaTime() - gTVMenuClickAt <= 1.5; }
void MSBExt15TVMenuChoose(void) { gTVMenuClickAt = CACurrentMediaTime(); }   // (an open kept since that click runs now: MSBDOpenLater)
void MSBExt15AfterTVMenuOpen(NSString *bundle) {
    if (!bundle.length || !MSBExt15TVMenuChosen()) return;
    gTVMenuClickAt = 0;
    XL(@"[ext15] %@ opened from a menu on the TV: it goes to the TV once it is up", bundle);
    XMoveToTVWhenUp(bundle, 0);
}
// An app that came up on the iPad first and goes to the display from there. One that cannot be a window came up full screen: with its scene gone
// the iPad would stay black in its place until the app ends, so the iPad goes Home.
static void XTVAddUp(NSString *bundle, double sc) {
    BOOL window = MSBExt15HasIPadWindow(bundle);
    XTVAdd(bundle, sc);
    if (!window && XTVTookItsWindow(bundle)) MSBExt15IPadHome(bundle);
}
static void XMoveToTVWhenUp(NSString *bundle, int tries) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id scn = XSceneQuiet(bundle);
        if (scn && XBool(XCall(scn, @"settings"), @"isForeground") && tries >= 2) { XTVAddUp(bundle, XTVScale()); return; }
        if (tries < 16) XMoveToTVWhenUp(bundle, tries + 1); else XL(@"[ext15] %@ did not come up in 8 s", bundle);
    });
}
static void XDockBounceStart(NSString *bundle);   // (with the TV Dock below)
MSBD_INTERNAL void MSBDWin_DMQuitOpenedAgain(NSString *bundleID);                // MSBDForceQuit.x
MSBD_INTERNAL BOOL MSBDMemoryHoldLaunch(NSString *bid, dispatch_block_t open);   // MSBDSystemUtilities.m
MSBD_INTERNAL BOOL MSBDMemoryLaunchWaits(NSString *bid);
static void XTVAddFwd(NSString *bundle) {
    double sc = XTVScale();
    // (clicked in the Dock here while the app's quit still ends: kept until that is over, as an icon's tap on the iPad. And the suspended launch below
    //  is no transition that names the app, so its quit is said to be over here: DMQuitOpenedAgain)
    if (MSBDMemoryHoldLaunch(bundle, ^{ XTVAddFwd(bundle); })) return;
    MSBDWin_DMQuitOpenedAgain(bundle);
    if (XTVBringBack(bundle)) return;
    if (XSceneQuiet(bundle)) { XTVAdd(bundle, sc); if (XTVTookItsWindow(bundle)) MSBExt15IPadHome(bundle); return; }
    BOOL coming = gTVComing[bundle] != nil;
    if (!coming) XDockBounceStart(bundle);   // (not running: its icon in the TV Dock bounces until its window is there)
    // Dock click on an app that is not running: open it in a window on the iPad (our normal windowed launch), wait for its scene to be
    // foreground, then move it to the TV desktop.
    // Straight onto the TV (owner 29 Sep: "the app first appears on the iPad, then moves"): the process is launched SUSPENDED -- FrontBoard
    // creates its scene in the background, nothing is shown on the iPad -- and that scene is brought to the foreground directly on the TV
    // display by our hosting (XTVAdd). Only if no scene comes within 1.5 s: the old route (a window on the iPad, then moved).
    {
        SEL ls = NSSelectorFromString(@"launchApplicationWithIdentifier:suspended:");
        UIApplication *sb = [UIApplication sharedApplication];
        if ([sb respondsToSelector:ls]) {
            CFTimeInterval t0 = CACurrentMediaTime();
            ((BOOL (*)(id, SEL, id, BOOL))objc_msgSend)(sb, ls, bundle, YES);
            XL(@"[ext15] %@ is not running: launched suspended, to be shown straight on the TV", bundle);
            __block void (^wait)(void);
            void (^w)(void) = ^{
                if (XSceneQuiet(bundle)) { XL(@"[ext15] %@: its scene exists after %.2f s: shown on the TV", bundle, CACurrentMediaTime() - t0); XTVAdd(bundle, sc); wait = nil; return; }
                if (CACurrentMediaTime() - t0 > (coming ? 6 : 1.5)) {   // (after a respring everything starts at once: more time, no window flashes up on the iPad)
                    XL(@"[ext15] %@: no scene %.1f s after the suspended launch: the window route instead", bundle, CACurrentMediaTime() - t0); wait = nil;
                    MSBExt15OpenWindowed(bundle); XMoveToTVWhenUp(bundle, 0); return; }
                void (^again)(void) = wait;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), again);
            };
            wait = w; w();
            return;
        }
    }
    XL(@"[ext15] %@ is not running: opening it, then moving it to the TV", bundle);
    MSBExt15OpenWindowed(bundle);
    // Launch smoothness (29 Sep 19:50, launchm): the app was foreground at +0.37 s but this poll (every 0.5 s, "at least 2 polls") moved it
    // at +1.0 s, and the TV showed it at +1.59 s -- while the iPad showed the window. Now: every 0.1 s, moved once its scene has been
    // foreground on two polls in a row.
    __block int tries = 0, fgPolls = 0; CFTimeInterval t0 = CACurrentMediaTime();
    __block void (^poll)(void);
    void (^p)(void) = ^{
        id scn = XSceneQuiet(bundle);
        BOOL fg = scn && XBool(XCall(scn, @"settings"), @"isForeground");
        fgPolls = fg ? fgPolls + 1 : 0;
        if (fgPolls >= 2) { XL(@"[ext15] %@ is up after %.2f s: to the TV", bundle, CACurrentMediaTime() - t0); XTVAddUp(bundle, sc); poll = nil; return; }
        if (++tries > 80) { XL(@"[ext15] %@ did not come up in 8 s", bundle); poll = nil; return; }
        void (^again)(void) = poll;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), again);
    };
    poll = p;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), p);
}

// ---------- route 1 (04:50): hide the iPad pointer from OUR side ----------
// Owner test 04:46: the suppression assertion did not hide the pointer -- SpringBoard lacks com.apple.backboardd.pointerSuppressionAssertions
// (ldid -e: pointeruid has it, SpringBoard not). Our MacPointer part runs INSIDE pointeruid and hides the pointer's root view while the Darwin
// notify state com.besiktasliseba.macpointer.tv is 1 (MacPointer.x MPApplyVisibility, reasserted on every pointer state update).
#include "../common/PointerHost.h"   // (and taken back there when this SpringBoard ends)
static void XSetPointerOnTV(BOOL on) {
    if (on) MSBDPointerHostSay();
    static int t; if (!t) notify_register_check("com.besiktasliseba.macpointer.tv", &t);
    notify_set_state(t, on ? 1 : 0);
    notify_post("com.besiktasliseba.macpointer.changed");
    XL(@"[ext15] MacPointer told: pointer on the TV = %d", on);
}

// ---------- route 2 research: can SpringBoard monitor HID events? (read-only) ----------
// hidmon_<type>_<secs>: an IOHIDEventSystemClient of <type> (0 admin, 1 monitor, 2 passive, 3 rate-controlled, 4 simple) with an event callback,
// counting events by IOHIDEvent type for <secs> s, then released. SpringBoard's entitlements (ldid -e, 04:52): hid.client.event-dispatch,
// hid.client.service-protected, hid.manager.client -- NO hid.client.event-monitor / admin, so monitor/admin are expected to get nothing.
typedef struct __IOHIDEvent *XHIDEv;
static int gHidCounts[40]; static double gHidDX, gHidDY; static int gHidTotal;
static void XHidCallback(void *target, void *refcon, void *service, XHIDEv event) {
    static uint32_t (*getType)(XHIDEv); static double (*getFloat)(XHIDEv, uint32_t);
    if (!getType) { void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY); getType = dlsym(iokit, "IOHIDEventGetType"); getFloat = dlsym(iokit, "IOHIDEventGetFloatValue"); }
    if (!getType || !event) return;
    uint32_t ty = getType(event);
    gHidTotal++;
    if (ty < 40) gHidCounts[ty]++;
    if (ty == 17 && getFloat) { gHidDX += getFloat(event, 17 << 16); gHidDY += getFloat(event, (17 << 16) | 1); }   // (pointer: X, Y fields)
}
static void XHidMon(int type, double secs) {
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    void *(*createT)(CFAllocatorRef, int, CFDictionaryRef) = dlsym(iokit, "IOHIDEventSystemClientCreateWithType");
    void (*reg)(void *, void *, void *, void *) = dlsym(iokit, "IOHIDEventSystemClientRegisterEventCallback");
    void (*sched)(void *, CFRunLoopRef, CFStringRef) = dlsym(iokit, "IOHIDEventSystemClientScheduleWithRunLoop");
    void (*unsched)(void *, CFRunLoopRef, CFStringRef) = dlsym(iokit, "IOHIDEventSystemClientUnscheduleWithRunLoop");
    if (!createT || !reg || !sched || !unsched) { XL(@"[ext15] hidmon: IOKit functions missing"); return; }
    void *client = createT(kCFAllocatorDefault, type, NULL);
    XL(@"[ext15] hidmon type %d: client %p", type, client);
    if (!client) return;
    memset(gHidCounts, 0, sizeof gHidCounts); gHidDX = gHidDY = 0; gHidTotal = 0;
    reg(client, (void *)XHidCallback, NULL, NULL);
    sched(client, CFRunLoopGetMain(), kCFRunLoopDefaultMode);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(secs * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        unsched(client, CFRunLoopGetMain(), kCFRunLoopDefaultMode);
        CFRelease(client);
        NSMutableString *m = [NSMutableString stringWithFormat:@"[ext15] hidmon type %d after %.0f s: %d events", type, secs, gHidTotal];
        for (int i = 0; i < 40; i++) if (gHidCounts[i]) [m appendFormat:@", type %d x%d", i, gHidCounts[i]];
        [m appendFormat:@"; pointer sum dx %.1f dy %.1f", gHidDX, gHidDY];
        XLINE(m);
    });
}

// ---------- routes 2+3 (no HID monitor needed): the pointer "on the TV" through an input shield on the iPad ----------
// While the pointer is on the TV: an invisible full-screen SpringBoard window on the iPad, above everything, takes the (hidden) pointer's hover,
// clicks and scrolls, so nothing on the iPad reacts. Hover location changes = the trackpad's motion in iPad points; the TV cursor moves by them
// (1 iPad pt = 1 TV desktop pt = 2 px of the 1x 4K window). Near the shield's edges the real pointer is warped back to the iPad's centre
// (-[BKSMousePointerService setGlobalPointerPosition:], SpringBoard has com.apple.backboardd.pointerRepositioning), so motion is unbounded.
// Layout (owner, 04:5x): the TV is ABOVE the iPad. In: push past the iPad's top edge (the Cover Sheet's pointer pull gesture, which is exactly
// "pushed past the top edge in the current interface orientation", is taken for that and blocked: MSBExt15PointerPushedTop). The cursor enters
// at the TV's bottom edge at the same relative x. Out: push the TV cursor past the TV's bottom edge -> back at the iPad's top edge, same x.
static UIWindow *gShield;
static CGPoint gShieldLast, gShieldStep; static BOOL gShieldHaveLast; static CFTimeInterval gWarpAt;
static double gEdgePush = 40, gEdgeWindow = 0.3;
static double gEdgeDwell;   // (the way up's hold, defined with it below: the way down asks for the same)
// ROOT CAUSE of "the pointer on the desktop drifts away" (KT's look, 3 Dec; 58k): the way down to the iPad asked only for 40 pt pushed past
// the TV's bottom edge, counted over pushes up to 0.3 s apart -- and that edge is where the TV Dock is. One aiming stroke at the Dock
// overshoots by that much in a few events (the log: 19:30:59 "overshoot 40.7 > 40", 19:31:01 41.4, 19:31:37 141.2, each followed by a new
// crossing back within about a second), and small downward parts of a move ALONG the Dock added up to it too. The way up asks for a
// hold of 0.3 s at the iPad's top edge; the way down now asks for the same thing in its own terms: a HARD push HELD for that long.
//  - the push's level is the points pushed past the edge lately: each push event adds its points, and the level fades in between with
//    the time constant gEdgeWindow (0.3 s), so a steady push settles at speed x 0.3 s and a slow slide along the Dock never gets high;
//  - a push is one run of push events at most gEdgeGap (0.1 s) apart: a stroke that stopped is over, the next one starts from nothing;
//  - the push is hard while its level is over gEdgePush (40 pt at 1x: about 133 pt/s kept up), and the pointer leaves when it has been
//    hard without a break for gEdgeDwell (0.3 s). Moving up, off the edge, an open menu or the entry's grace ends it.
// Pure (tools/test-ext15r5.sh). kind: 1 = a push event (moving down, past the edge by `past`), 2 = ends the push, 0 = neither.
// 58o (the device check's drop back to the iPad 0.7 s after crossing up, push level 112 at the exit): an event that is neither (kind 0: on
// the bottom row, not moving down past it -- sideways, or no motion) returned the state as it was, so ONE hard event (a single jump past the
// edge) stayed "hard" with no push after it and the exit came at the next such event 0.3 s later, or seconds later. A push is only held
// while its push events keep coming: an event that is neither ends a push that has stopped (none for more than `gap`), as a push event would.
typedef struct { double level, last, hardSince; } XEdgePush;
static XEdgePush XEdgePushStep(XEdgePush s, int kind, double past, double now, double fade, double gap, double mark) {
    if (kind == 2) { XEdgePush none = {0, 0, 0}; return none; }
    if (kind != 1) { if (s.last > 0 && (now - s.last > gap || now < s.last)) { XEdgePush none = {0, 0, 0}; return none; } return s; }
    double dt = now - s.last;
    if (s.last <= 0 || dt > gap || dt < 0) { s.level = 0; s.hardSince = 0; }   // (a new push: the one before had stopped)
    else s.level *= exp(-dt / MAX(0.001, fade));
    s.level += past; s.last = now;
    if (s.level > mark) { if (s.hardSince <= 0) s.hardSince = now; } else s.hardSince = 0;
    return s;
}
static BOOL XEdgePushExits(XEdgePush s, double now, double hold) { return s.hardSince > 0 && now - s.hardSince >= hold; }
static XEdgePush gTVPush; static double gEdgeGap = 0.1;
// ROOT CAUSE of "the pointer feels weird" as far as the code shows it (58k; the speed-dependent gain 58d measured is iPadOS's own pointer
// acceleration, the same on the iPad): the real pointer is put back to the iPad's centre when it nears an edge, and that warp was sent
// again for EVERY event still on its way from before the first one landed -- each of them still reads "near the edge". A second warp
// lands after the pointer has already moved on from the centre: it throws that motion away, and the next event is measured from a place
// the pointer no longer is (a step back, or a stall). One warp per recentre: none is sent while one is on its way (until its landing was
// seen, the bridged event, or `pendingFor` passed without one). Pure (tools/test-ext15r5.sh); warpAt 0 = none on its way, a time still
// ahead = the entry's own warp is scheduled.
static BOOL XRecentreWarps(BOOL nearEdge, double now, double warpAt, double pendingFor) {
    return nearEdge && !(warpAt > 0 && now - warpAt < pendingFor);
}
// A drag's motion across a recentre (58n, KT 4 Dec: "the pointer does not follow drags", a real trackpad at ~63 events/s). The drag had its own
// rule: every event within 40 pt of the centre for 0.12 s after a warp was "our warp" and thrown away whole -- not only the landing but the
// ~7 events after it at 63/s (the hover has bridged since 29 Sep: the landing event's motion counts FROM the centre, the events after it as
// usual). So the TV cursor fell behind the finger at every recentre during a drag. Now the drag takes the hover's rule: while a warp is on its
// way, its landing counts from the centre and the warp is done; any other event is motion from the last one, a single jump over `jump` excepted.
// ROOT CAUSE of "the pointer ends up a little away after a fast move" (known since 58d; the hover's half was left open in 58n). Two things, both
// only at speed (the swing in tools/test-ext15r6.m: a trackpad at 63 events/s, a warp landing 1 to 4 events after it is sent):
//  - the landing was known by "within 80 pt of the centre". Over about 5,000 pt/s one event is more than 80 pt: the landing went unseen, the
//    next event was measured from the place before the warp -- a jump of hundreds of points -- and a later event near the centre counted as the
//    landing once more (58n-check: "1 recentres sent, 2 seen landing", the bounce). Now an event is the landing when it is nearer to where the
//    pointer would be from the centre than to where it would be from its last place, its last step going on: no distance to guess;
//  - the warp was sent 150 pt before the iPad's edge whatever the speed. At 3,000 pt/s and more the hidden pointer reached the edge before the
//    warp landed and stopped there: that motion was lost. Now the warp is sent as many steps ahead as it may take (XRecentreNear).
// Pure (tools/test-ext15r6.sh). step: the last motion, kept by the caller; jump: a single jump over this is no motion.
static CGPoint XDragStep(CGPoint L, CGPoint c, CGPoint *last, CGPoint *step, double *warpAt, double now, double pendingFor, double jump, BOOL *bridged) {
    BOOL pending = *warpAt > 0 && now - *warpAt < pendingFor;
    CGPoint fromC = CGPointMake(L.x - c.x, L.y - c.y), fromLast = CGPointMake(L.x - last->x, L.y - last->y);
    BOOL landed = pending && hypot(fromC.x - step->x, fromC.y - step->y) <= hypot(fromLast.x - step->x, fromLast.y - step->y);
    CGPoint d = landed ? fromC : fromLast;
    if (landed) *warpAt = 0;
    if (hypot(d.x, d.y) >= jump) d = CGPointZero;
    if (bridged) *bridged = landed;
    *last = L; *step = d;
    return d;
}
// Is it time to put the hidden pointer back to the iPad's centre? Within 150 pt of an edge (as before), or, at speed, five steps before it on the
// way there (never nearer than 120 pt to the centre: a landing must differ from where the pointer was). Pure (tools/test-ext15r6.sh).
static BOOL XRecentreNearOn(double at, double length, double step) {
    double m = MIN(length / 2 - 120, MAX(150, 5 * fabs(step)));
    return at < 150 || at > length - 150 || (step < 0 && at < m) || (step > 0 && at > length - m);
}
static BOOL XRecentreNear(CGPoint L, CGSize s, CGPoint step) { return XRecentreNearOn(L.x, s.width, step.x) || XRecentreNearOn(L.y, s.height, step.y); }
static int gVisitEvents, gVisitWarps, gVisitBridged, gVisitNotSent, gVisitHard; static CFTimeInterval gVisitT0;   // (one line per stay on the TV, XLeaveTV)
// Menus per display for the crossing gates: an open menu blocks crossing only when it is on the display the pointer is leaving (29 Sep 22:43:
// an iPad menu left open blocked leaving the TV). Our menus are SpringBoard windows above the desktop levels (menu window level 1040 on the TV).
static BOOL XMenuOpenOn(UIScreen *scr) {
    if (!MSBExt15MenuOpen()) return NO;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
#pragma clang diagnostic pop
        if (w.hidden || w.alpha < 0.01 || w == gTVWindow || w == gCursorWindow || w == gShield) continue;
        if ((w.windowScene.screen ?: w.screen) != scr) continue;
        if (w.windowLevel >= 1000 && w.windowLevel < 2000 && [NSStringFromClass([w class]) rangeOfString:@"Menu"].location != NSNotFound) return YES;
        if (w.windowLevel >= 1030 && w.windowLevel <= 1050) return YES;
    }
    return NO;
}
   // (edge resistance: pt of sustained push; the way down: s allowed between pushes -- ext15_edge_<pt>_<ms>)
static CFTimeInterval gEnteredAt, gLeftAt; static int gHoverTrace;   // entry time (exit grace), exit time (re-entry grace), log the next N hovers in full
static id XPointerService(void) { return XCall(objc_getClass("BKSMousePointerService"), @"sharedInstance"); }
static void XWarpGlobal(CGPoint g) {   // (asked first, and caught: a service without the call, or one that throws, costs the warp, not SpringBoard)
    id svc = XPointerService(); SEL sel = NSSelectorFromString(@"setGlobalPointerPosition:");
    if (!svc || ![svc respondsToSelector:sel] || isnan(g.x) || isnan(g.y)) return;
    @try { ((void (*)(id, SEL, CGPoint))objc_msgSend)(svc, sel, g); } @catch (NSException *e) { XL(@"[ext15] pointer warp threw %@", e); }
}
static CGPoint XGlobalPointer(void) {
    id svc = XPointerService(); SEL sel = NSSelectorFromString(@"globalPointerPosition");
    if (!svc || ![svc respondsToSelector:sel]) return CGPointZero;
    @try { return ((CGPoint (*)(id, SEL))objc_msgSend)(svc, sel); } @catch (NSException *e) { XL(@"[ext15] pointer position threw %@", e); }
    return CGPointZero;
}
static CGPoint XInterfaceToGlobal(CGPoint p) {   // (global pointer space = the main display's fixed, portrait-native space, in its points)
    UIScreen *s = [UIScreen mainScreen];
    return [s.coordinateSpace convertPoint:p toCoordinateSpace:s.fixedCoordinateSpace];
}
// The TV desktop's scale for a TV that many pixels wide: the TV's pixels for one point of the desktop, whose width in points is the one chosen for
// that display (common/TVDesktopScale.h: 2560 on a 4K TV, 1920 on a 1080p one without a choice). One rule for the bar, the Dock, the windows, the
// pointer's picture and the menus' own window (StatusBar.x DMExt15MenuWindowFor): 2 Dec 19:15, the menus' window had a scale of its own, and the menus
// were twice the size of everything else. The choice is read when a desktop is built and stays that desktop's until it is built again
// (XTVFollowMode), so nothing is laid out for two sizes at once. tools/test-ext15r2.sh, test-ext15scale.sh.
CGFloat MSBExt15ScaleForWidth(CGFloat tvWidth);
CGFloat MSBExt15ScaleForWidth(CGFloat tvWidth) { return MSBDTVScale(tvWidth, MSBDTVPoints(tvWidth, (int)gTVPoints)); }
static NSString *XDisplayUUID(NSString *which);
static NSString *XTVDisplayKey(void) { NSString *u = XDisplayUUID(@"t"); return [u isKindOfClass:[NSString class]] && u.length ? u : @"display"; }
static NSDictionary *XTVPrefDict(CFStringRef key) {
    id v = CFBridgingRelease(CFPreferencesCopyValue(key, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return [v isKindOfClass:[NSDictionary class]] ? v : nil;
}
static int XTVPointsChosen(void) { id n = XTVPrefDict(CFSTR(MSBD_TV_SIZES_KEY))[XTVDisplayKey()]; return [n isKindOfClass:[NSNumber class]] ? [n intValue] : 0; }
// ---- a display that stands upright (common/TVRotation.h) ----
// The windows we have on the display are turned, each as a whole: inside them everything is laid out in the desktop as one sees it, and a point of one
// is a point of the next. No view controller: one takes the iPad's orientation.
#if MSBD_TV_ROTATION
static int gTurnTry = -1;   // a rotation being tried (see "a rotation is tried first" below), -1 = none
static int XTurnKept(void) { id n = XTVPrefDict(CFSTR(MSBD_TV_TURNS_KEY))[XTVDisplayKey()]; return [n isKindOfClass:[NSNumber class]] ? MSBDTVTurnOf([n longValue]) : 0; }
static int XTurnWanted(void) { return gTurnTry >= 0 ? gTurnTry : XTurnKept(); }
#else
static int XTurnWanted(void) { return 0; }
#endif
static CGSize XTVDesk(void) { double w, h; MSBDTVTurned(gTVTurn, gTVBuiltSize.width, gTVBuiltSize.height, &w, &h); return CGSizeMake(w, h); }   // (the display's pixels as the desktop lies on it)
static CGFloat XTVLong(void) { return MSBDTVLong(gTVRoot.bounds.size.width, gTVRoot.bounds.size.height); }   // (the sizes, the scale and the pointer's speed go by the long side)
CGAffineTransform MSBExt15Turned(CGFloat k);
CGAffineTransform MSBExt15Turned(CGFloat k) { MSBDTVMatrix m = MSBDTVTurnMatrix(gTVTurn, k); return CGAffineTransformMake(m.a, m.b, m.c, m.d, m.tx, m.ty); }
static void XTVFit(UIWindow *w, CGFloat k) {   // a window over the whole display, k of its pixels for one point
    CGSize tv = gTVBuiltSize, desk = XTVDesk();
    w.transform = CGAffineTransformIdentity; w.bounds = CGRectMake(0, 0, desk.width / k, desk.height / k);
    w.transform = MSBExt15Turned(k); w.center = CGPointMake(tv.width / 2, tv.height / 2);
}
// Is another size chosen for this display than the desktop has? (asked when a setting changed, never at rest)
static BOOL XTVPointsStale(void) {
    CGFloat px = MSBDTVLong(gTVBuiltSize.width, gTVBuiltSize.height);
    return gTVWindow && px >= 1 && fabs(MSBDTVPoints(px, XTVPointsChosen()) - MSBDTVPoints(px, (int)gTVPoints)) >= 1;
}
// A desktop is being built: its size is the display's choice, or the rule's; and what it is, for Settings' choice there (written when it changed only).
static void XTVPointsTake(void) {
    CGSize px = XTVDesk(); NSString *key = XTVDisplayKey(); gTVBuiltKey = key;
    CGFloat side = MSBDTVLong(px.width, px.height);
    gTVPoints = MSBDTVPoints(side, XTVPointsChosen());
    NSMutableDictionary *now = [NSMutableDictionary dictionaryWithDictionary:@{ @"id": key, @"w": @((int)px.width), @"h": @((int)px.height), @"points": @((int)gTVPoints) }];
    if (gTVTurn) now[@"turn"] = @(gTVTurn);
    XL(@"[ext15] the desktop is %.0f points wide on a display of %.0f x %.0f pixels (%.2f pixels a point)", gTVPoints, px.width, px.height, MSBDTVScale(side, gTVPoints));
    if ([now isEqualToDictionary:XTVPrefDict(CFSTR(MSBD_TV_DISPLAY_KEY)) ?: @{}]) return;
    CFPreferencesSetValue(CFSTR(MSBD_TV_DISPLAY_KEY), (__bridge CFDictionaryRef)now, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// The Display menu's rows (MSBDDisplayRegistry.m): the display's size in pixels, the desktop's width in points now; a choice for this display.
int MSBExt15DesktopPoints(CGSize *px) { if (px) *px = XTVDesk(); return (int)gTVPoints; }
void MSBExt15SetDesktopPoints(int points) {
    if (!gTVWindow) return;
    NSMutableDictionary *all = [NSMutableDictionary dictionaryWithDictionary:XTVPrefDict(CFSTR(MSBD_TV_SIZES_KEY)) ?: @{}];
    all[XTVDisplayKey()] = @(points);
    CFPreferencesSetValue(CFSTR(MSBD_TV_SIZES_KEY), (__bridge CFDictionaryRef)all, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    XL(@"[ext15] Display menu: a desktop %d points wide", points);
    notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
}
static CGFloat XPointerGain(void) { return MSBDTVPointerGain(XTVLong()); }   // (the TV's pixels for one point of the pointer's motion)
// The menus' window on a TV of that size (the TV screen's own points = its pixels): its bounds in the desktop's points, and its scale.
CGRect MSBExt15MenuWindowBounds(CGSize tv, CGFloat *scale);
CGRect MSBExt15MenuWindowBounds(CGSize tv, CGFloat *scale) {
    CGFloat s = MSBExt15ScaleForWidth(MSBDTVLong(tv.width, tv.height)); double w, h;
    if (scale) *scale = s;
    MSBDTVTurned(gTVTurn, tv.width / s, tv.height / s, &w, &h);
    return CGRectMake(0, 0, w, h);
}
static CGFloat XTVScale(void) { return MSBExt15ScaleForWidth(XTVLong()); }
// The menu bar and the menus are laid out in the desktop's points and shown at its scale, while the display's screen itself has one pixel a point: UIKit
// draws their text and symbols for one, and a display with 1.5 or 2 pixels a point showed them enlarged, soft next to the apps' own windows.
// Text: each label is drawn at the desktop's own scale, no finer either (here; it keeps it when its words change). Symbols: UIKit draws them at the display scale of the
// screen's traits, which is the next whole one while the desktop is up (XPublishDesktop). Places: on the display's whole pixels (MSBExt15GridScale, the
// bar's DMBarSnapRect). Nothing to do at one pixel a point.
CGFloat MSBExt15GridScale(void) { return XTVScale(); }
// iPadOS sets its own status icons (Airplane Mode, Screen Mirroring, Focus, the battery) half as far apart as ours stand beside them; on a TV, seen from
// across a room, they ran together. Each is moved away from the clock by what its gap to the next one is short of `gap`; the percentage stays with its
// battery. How far icon i moves, the icons given from the clock outward by their near and far edges (the distance from the clock's side): pure
// (tools/test-ext15r9.sh). An icon that lies over the one before it is part of it and moves with it.
static void XIconSpread(int n, const double *nearEdge, const double *farEdge, const BOOL *withNext, double gap, double *move) {
    double sum = 0, edge = 0;
    for (int i = 0; i < n; i++) {
        double g = nearEdge[i] - edge;
        if (i && !withNext[i] && g > -1 && g < gap) sum += gap - g;
        move[i] = sum;
        edge = i ? MAX(edge, farEdge[i]) : farEdge[i];
    }
}
static void XBarMove(UIView *v, CGFloat by);
void MSBExt15SpreadIcons(UIView *icons, CGFloat gap, BOOL rtl) {
    NSMutableArray<UIView *> *vs = [NSMutableArray array];
    Protocol *item = MSBDBarItemProtocolIn(icons);   // (icons only, not the pointer's light and its helpers: BarStatusIcon.h)
    for (UIView *v in icons.subviews) if (MSBDBarIconShown(v, item) && vs.count < 24) [vs addObject:v];
    [vs sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { double d = rtl ? a.center.x - b.center.x : b.center.x - a.center.x; return d < 0 ? NSOrderedAscending : d > 0 ? NSOrderedDescending : NSOrderedSame; }];
    double nearEdge[24], farEdge[24], move[24]; BOOL with[24];
    for (NSUInteger i = 0; i < vs.count; i++) {   // (from the centre and the size: a move of ours from the last layout does not count)
        UIView *v = vs[i]; double c = rtl ? v.center.x : -v.center.x, half = v.bounds.size.width / 2;
        nearEdge[i] = c - half; farEdge[i] = c + half;
        with[i] = i == 1 && [v isKindOfClass:[UILabel class]] && [((UILabel *)v).text containsString:@"%"];
    }
    XIconSpread((int)vs.count, nearEdge, farEdge, with, gap, move);
    for (NSUInteger i = 0; i < vs.count; i++) {
        XBarMove(vs[i], rtl ? move[i] : -move[i]);
    }
}
// A place on the display's whole pixels: the nearest, a half goes up (as the iPad's bar shows the same line), so that the time, the date and the
// percentage, whose places all end in the same half, stand on one line. In pixels; pure (tools/test-ext15r9.sh).
static double XWholePixel(double v) { return ceil(v - 0.5 - 1e-6); }
CGFloat MSBExt15BarTop(CGFloat top) { CGFloat k = XTVScale(); return XWholePixel(top * k) / k; }
// A view iPadOS placed, moved `by` points along the bar, and from there onto whole pixels (its own place, from the centre and the size, stays iPadOS's)
static void XBarMove(UIView *v, CGFloat by) {
    if (!v.superview || !gTVRoot) return;
    CGFloat k = XTVScale(); CGSize s = v.bounds.size;
    CGPoint p = [v.superview convertPoint:CGPointMake(v.center.x - s.width / 2 + by, v.center.y - s.height / 2) toView:gTVRoot];
    CGAffineTransform t = CGAffineTransformMakeTranslation(by + (XWholePixel(p.x) - p.x) / k, (XWholePixel(p.y) - p.y) / k);
    if (fabs(v.transform.tx - t.tx) > 0.001 || fabs(v.transform.ty - t.ty) > 0.001) v.transform = t;
}
void MSBExt15TimeOnPixels(UIView *time) { XBarMove(time, time.transform.tx); }   // (after its own move along the bar, which is put on pixels too)
void MSBExt15Sharpen(UIView *top) {
    CGFloat k = XTVScale();
    if (!top || k < 1.01) return;
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:top];
    while (todo.count) {
        UIView *v = todo.lastObject; [todo removeLastObject];
        if ([v isKindOfClass:[UILabel class]] && fabs(v.contentScaleFactor - k) > 0.01) { v.contentScaleFactor = k; [v setNeedsDisplay]; }
        [todo addObjectsFromArray:v.subviews];
    }
}
// The TV's menu bar is as tall as the iPad's at its Menu Bar Size (24 / 30 / 37 desktop points). It was 24 whatever the size, with the items laid out
// at the size: at Medium the titles and the clock sat 4 pt low, their highlight above them.
static CGFloat XTVBarHeight(void) { return MSBExt15BarHeight(); }
static void XTVBarTint(void) { gTVBarBox.backgroundColor = MSBExt15BarHasBackground() ? UIColor.clearColor : [UIColor colorWithWhite:0 alpha:0.25]; }   // (Settings > Status Bar > Background on: that alone, as on the iPad)
// Pointer smoothness measurement (ptrstat_<0|1>, on by default while on the TV in debug): hover event intervals, gaps, warps, and main-thread frame
// drops (a display link) -- summarised every 2 s of motion in the log.
static BOOL gPtrStat = NO;   // (opt-in: ptrstat_1 -- its 120 Hz display link alone added 120 wakeups/s while the pointer was on the TV: wakeups_resource 11:32)
static double gPSLast, gPSSumDt, gPSMaxDt, gPSWindowStart, gPSWork, gPSWorkMax; static int gPSEvents, gPSGaps, gPSWarps, gPSWarpDrops, gPSEndBegin, gPSFrames, gPSDrops; static double gPSMaxFrame, gPSLastFrame;
static CADisplayLink *gPSLink;
@interface MSBExt15PtrStat : NSObject
+ (instancetype)shared; - (void)tick:(CADisplayLink *)l;
@end
@implementation MSBExt15PtrStat
+ (instancetype)shared { static MSBExt15PtrStat *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [MSBExt15PtrStat new]; }); return s; }
- (void)tick:(CADisplayLink *)l {
    double now = l.timestamp;
    if (gPSLastFrame > 0) { double d = now - gPSLastFrame; gPSFrames++; if (d > 0.025) gPSDrops++; if (d > gPSMaxFrame) gPSMaxFrame = d; }
    gPSLastFrame = now;
}
@end
static void XPtrStatFlush(BOOL force) {
    double now = CACurrentMediaTime();
    if (!gPSEvents || (!force && now - gPSWindowStart < 2.0)) return;
    XLINE([NSString stringWithFormat:@"[ext15] ptrstat %.1f s: %d hover events (%.0f/s, mean %.1f ms, max gap %.0f ms, gaps > 25 ms: %d), %d warps (%d bridged, %d end/begin pairs), main-thread frames %d, drops > 25 ms %d, worst %.0f ms; handler avg %.0f us max %.0f us",
        now - gPSWindowStart, gPSEvents, gPSEvents / MAX(0.001, now - gPSWindowStart), 1000 * gPSSumDt / MAX(1, gPSEvents - 1), 1000 * gPSMaxDt, gPSGaps, gPSWarps, gPSWarpDrops, gPSEndBegin, gPSFrames, gPSDrops, 1000 * gPSMaxFrame, 1e6 * gPSWork / MAX(1, gPSEvents), 1e6 * gPSWorkMax]);
    gPSEvents = gPSGaps = gPSWarps = gPSWarpDrops = gPSEndBegin = gPSFrames = gPSDrops = 0; gPSSumDt = gPSMaxDt = gPSMaxFrame = gPSWork = gPSWorkMax = 0; gPSWindowStart = now;
}
static void XPtrStatEvent(long state) {
    if (!gPtrStat) return;
    double now = CACurrentMediaTime();
    if (!gPSLink) { gPSLink = [CADisplayLink displayLinkWithTarget:[MSBExt15PtrStat shared] selector:@selector(tick:)]; [gPSLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes]; gPSLastFrame = 0; }
    if (!gPSEvents || now - gPSLast > 1.0) { if (gPSEvents) XPtrStatFlush(YES); gPSWindowStart = now; }
    if (gPSLast > 0 && now - gPSLast < 0.5) { double dt = now - gPSLast; gPSSumDt += dt; if (dt > gPSMaxDt) gPSMaxDt = dt; if (dt > 0.025) gPSGaps++; }
    if (state == UIGestureRecognizerStateEnded || state == UIGestureRecognizerStateCancelled) gPSEndBegin++;
    gPSLast = now; gPSEvents++;
    XPtrStatFlush(NO);
}
static void XPtrStatStop(void) { XPtrStatFlush(YES); [gPSLink invalidate]; gPSLink = nil; gPSLast = 0; }
// Launch smoothness (owner, 29 Sep): ext15_launchm_<bundle> -- a baseline picture of the TV, then the Dock-click launch, then the TV rendered
// every ~30 ms for 4 s: per frame the rectangle that differs from the baseline (24 px grid, cursor area ignored) and its mean brightness,
// logged when it changes, with the time since the click. Shows click -> first picture, any wrong size/position on the way, and when it settles.
static void XTVAddFwd(NSString *bundle);
static void XLaunchMeasure(NSString *bundle) {
    id disp = nil;
    for (id d in XCADisplays()) if (XBool(d, @"isExternal")) { disp = d; break; }
    NSString *name = XCall(disp, @"name"); id mode = XCall(disp, @"currentMode");
    long w = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"width")) : 0, h = mode ? ((long (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"height")) : 0;
    void (*render)(mach_port_t, CFStringRef, IOSurfaceRef, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
    IOSurfaceRef (*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
    if (!disp || !render || !create || w <= 0) { XL(@"[ext15] launchm: cannot render the TV"); return; }
    int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
    NSDictionary *props = @{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr), @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA') };
    IOSurfaceRef surf = create((__bridge CFDictionaryRef)props);
    if (!surf) return;
    long gw = w / 24, gh = h / 24;
    uint8_t *base = calloc(gw * gh, 1);
    render(0, (__bridge CFStringRef)name, surf, 0, 0);
    IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL);
    { const uint8_t *px = IOSurfaceGetBaseAddress(surf); size_t row = IOSurfaceGetBytesPerRow(surf);
      for (long gy = 0; gy < gh; gy++) for (long gx = 0; gx < gw; gx++) { const uint8_t *q = px + (gy * 24 + 12) * row + (gx * 24 + 12) * 4; base[gy * gw + gx] = (q[0] + q[1] + q[2]) / 3; } }
    IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
    CGPoint cur = gTVCursorPos; CGFloat sx = (CGFloat)w / MAX(1, gTVRoot.bounds.size.width);
    double t0 = CACurrentMediaTime();
    XL(@"[ext15] launchm: click on %@ (t=0)", bundle);
    XTVAddFwd(bundle);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableString *out = [NSMutableString string]; NSString *last = nil; double firstAt = -1, settledAt = -1; int changes = 0;
        while (CACurrentMediaTime() - t0 < 4.0) {
            double ts = CACurrentMediaTime();
            render(0, (__bridge CFStringRef)name, surf, 0, 0);
            IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL);
            const uint8_t *px = IOSurfaceGetBaseAddress(surf); size_t row = IOSurfaceGetBytesPerRow(surf);
            long x0 = gw, y0 = gh, x1 = -1, y1 = -1; double sum = 0; long n = 0;
            for (long gy = 0; gy < gh; gy++) for (long gx = 0; gx < gw; gx++) {
                double cx = gx * 24 + 12, cy = gy * 24 + 12;
                if (fabs(cx - cur.x * sx) < 120 && fabs(cy - cur.y * sx) < 120) continue;   // (the cursor)
                if (cy < 64 || cy > h - 260) continue;   // (the menu bar (app name) and the Dock (running dot) are not the window)
                const uint8_t *q = px + (gy * 24 + 12) * row + (gx * 24 + 12) * 4; int v = (q[0] + q[1] + q[2]) / 3;
                if (abs(v - base[gy * gw + gx]) > 18) { x0 = MIN(x0, gx); y0 = MIN(y0, gy); x1 = MAX(x1, gx); y1 = MAX(y1, gy); sum += v; n++; }
            }
            IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
            NSString *now = x1 < 0 ? @"nothing" : [NSString stringWithFormat:@"{%ld,%ld %ldx%ld} mean %.0f", x0 * 24, y0 * 24, (x1 - x0 + 1) * 24, (y1 - y0 + 1) * 24, sum / MAX(1, n)];
            NSString *shape = x1 < 0 ? @"nothing" : [NSString stringWithFormat:@"%ld,%ld,%ld,%ld,%ld", x0 / 2, y0 / 2, x1 / 2, y1 / 2, (long)(sum / MAX(1, n) / 16)];   // (coarse: ignore 1-cell jitter)
            if (![shape isEqualToString:last]) { [out appendFormat:@"\n  %4.0f ms: %@", 1000 * (ts - t0), now]; last = shape; changes++; settledAt = ts - t0; if (firstAt < 0 && x1 >= 0) firstAt = ts - t0; }
            double spent = CACurrentMediaTime() - ts; if (spent < 0.03) usleep((useconds_t)((0.03 - spent) * 1e6));
        }
        free(base); CFRelease(surf);
        dispatch_async(dispatch_get_main_queue(), ^{ XL(@"[ext15] launchm %@: first change %.0f ms, last change %.0f ms, %d distinct states:%@", bundle, 1000 * firstAt, 1000 * settledAt, changes, out); });
    });
}
// Cursor smoothness measurement on the real path (debug): ext15_pmotion_<dx>_<dy>_<count>_<ms>_<senderhex> injects relative trackpad events
// from a background timer (the injector must not add main-thread jitter of its own) -> backboardd (acceleration) -> the shield's hover ->
// the TV cursor. ext15_cstat_<seconds> samples the cursor at every TV frame (a display link of the TV screen): per-frame step, stalls,
// events per frame, and the display link's own frame gaps; summarised in the log.
static NSMutableArray<NSArray<NSNumber *> *> *gCSSamples;
static CADisplayLink *gCSLink;
static CGPoint XCursorShownPos(void);
@interface MSBExt15CStat : NSObject
+ (instancetype)shared; - (void)tick:(CADisplayLink *)l;
@end
@implementation MSBExt15CStat
+ (instancetype)shared { static MSBExt15CStat *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [MSBExt15CStat new]; }); return s; }
- (void)tick:(CADisplayLink *)l {
    if (gCSDrawn) return;   // (resampling: the cursor's own frame tick records what it draws)
    CGPoint c = XCursorShownPos();
    [gCSSamples addObject:@[@(l.timestamp), @(c.x), @(c.y), @(gCSEventsSinceFrame), @(l.targetTimestamp - l.timestamp)]];
    gCSEventsSinceFrame = 0;
}
@end
static void XCStatEventsReport(NSArray *e) {
    double s1 = 0, s2 = 0, d1 = 0, d2 = 0; int n = 0; double dmin = 1e9, dmax = 0, tmin = 1e9, tmax = 0;
    for (NSUInteger i = 1; i < e.count; i++) {
        double dt = [e[i][0] doubleValue] - [e[i-1][0] doubleValue], d = hypot([e[i][1] doubleValue], [e[i][2] doubleValue]);
        if (d < 0.01 || dt > 0.1) continue;
        s1 += dt; s2 += dt * dt; d1 += d; d2 += d * d; n++; dmin = MIN(dmin, d); dmax = MAX(dmax, d); tmin = MIN(tmin, dt); tmax = MAX(tmax, dt);
    }
    if (n < 5) return;
    double mt = s1 / n, md = d1 / n;
    XL(@"[ext15] cstat input: %d hover events, interval mean %.2f ms sd %.2f (min %.2f max %.2f); motion per event mean %.2f px sd %.2f (%.0f%%) min %.2f max %.2f",
        n, 1000 * mt, 1000 * sqrt(MAX(0, s2 / n - mt * mt)), 1000 * tmin, 1000 * tmax, md, sqrt(MAX(0, d2 / n - md * md)), 100 * sqrt(MAX(0, d2 / n - md * md)) / md, dmin, dmax);
}
static void XCStatReport(void) {
    XCStatEventsReport(gCSEvents); gCSEvents = nil;
    NSArray *a = gCursorResample ? gCSDrawn : gCSSamples; gCSDrawn = nil; [gCSLink invalidate]; gCSLink = nil; gCSSamples = nil;
    // moving frames only (between the first and last frame the cursor moved)
    NSInteger first = -1, last = -1;
    for (NSInteger i = 1; i < (NSInteger)a.count; i++) { double d = hypot([a[i][1] doubleValue] - [a[i-1][1] doubleValue], [a[i][2] doubleValue] - [a[i-1][2] doubleValue]); if (d > 0.01) { if (first < 0) first = i; last = i; } }
    if (first < 0 || last - first < 10) { XL(@"[ext15] cstat: %lu frames, too little motion", (unsigned long)a.count); return; }
    double sum = 0, sum2 = 0, mn = 1e9, mx = 0, gapMax = 0, ev = 0; int n = 0, stalls = 0, gaps = 0, ev0 = 0, ev2 = 0;
    double period = [a[first][4] doubleValue]; if (period <= 0) period = 1.0 / 60;
    for (NSInteger i = first; i <= last; i++) {
        double d = hypot([a[i][1] doubleValue] - [a[i-1][1] doubleValue], [a[i][2] doubleValue] - [a[i-1][2] doubleValue]);
        double dt = [a[i][0] doubleValue] - [a[i-1][0] doubleValue];
        if (dt > period * 1.5) { gaps++; } if (dt > gapMax) gapMax = dt;
        int e = [a[i][3] intValue]; ev += e; if (e == 0) ev0++; if (e >= 2) ev2++;
        double v = d / MAX(dt, 0.001) * period;   // (step normalised to one frame period)
        sum += v; sum2 += v * v; n++; if (v < mn) mn = v; if (v > mx) mx = v; if (d < 0.01) stalls++;
    }
    double mean = sum / n, sd = sqrt(MAX(0, sum2 / n - mean * mean));
    XL(@"[ext15] cstat: TV %.0f Hz, %d moving frames; step per frame mean %.1f px, sd %.1f (%.0f%%), min %.1f max %.1f; stalled frames %d; frame gaps > 1.5 periods %d (worst %.1f ms); events per frame %.2f (0: %d, >=2: %d)",
        1.0 / period, n, mean, sd, 100 * sd / MAX(mean, 0.001), mn, mx, stalls, gaps, 1000 * gapMax, ev / n, ev0, ev2);
}
static void XCStatStart(double seconds) {
    if (!gTVWindow.screen) { XL(@"[ext15] cstat: no TV"); return; }
    [gCSLink invalidate]; gCSSamples = [NSMutableArray array]; gCSEvents = [NSMutableArray array]; gCSDrawn = gCursorResample ? [NSMutableArray array] : nil; gCSEventsSinceFrame = 0;
    gCSLink = [gTVWindow.screen displayLinkWithTarget:[MSBExt15CStat shared] selector:@selector(tick:)];
    [gCSLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XCStatReport(); });
    XL(@"[ext15] cstat: sampling %.1f s at the TV's frames (max %ld fps)", seconds, (long)gTVWindow.screen.maximumFramesPerSecond);
}
static void XPScroll(double dx, double dy, int count, double ms, uint64_t sender, BOOL phases) {   // pscroll_: injected HID scroll events (a real scroll's path through backboardd)
    static dispatch_queue_t q; static void *client; static void *(*mk)(CFAllocatorRef, uint64_t, double, double, double, uint32_t); static void (*setSender)(void *, uint64_t); static void (*disp)(void *, void *); static void (*setPhase)(void *, uint16_t);
    static dispatch_once_t once;
    dispatch_once(&once, ^{ void *io = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        void *(*create)(CFAllocatorRef) = dlsym(io, "IOHIDEventSystemClientCreate"); client = create ? create(kCFAllocatorDefault) : NULL;
        mk = dlsym(io, "IOHIDEventCreateScrollEvent"); setSender = dlsym(io, "IOHIDEventSetSenderID"); disp = dlsym(io, "IOHIDEventSystemClientDispatchEvent"); setPhase = dlsym(io, "IOHIDEventSetPhase");
        q = dispatch_queue_create("msb.pscroll", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0)); });
    if (!client || !mk || !disp) { XL(@"[ext15] pscroll: no HID client"); return; }
    __block int i = 0;
    dispatch_source_t t = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, DISPATCH_TIMER_STRICT, q);
    dispatch_source_set_timer(t, dispatch_time(DISPATCH_TIME_NOW, 0), (uint64_t)(ms * NSEC_PER_MSEC), 0);
    dispatch_source_set_event_handler(t, ^{
        BOOL last = i == count - 1;
        void *ev = mk(kCFAllocatorDefault, mach_absolute_time(), last && phases ? 0 : dx, last && phases ? 0 : dy, 0, 0);
        if (ev) { if (setSender && sender) setSender(ev, sender); if (phases && setPhase) setPhase(ev, i == 0 ? 1 : last ? 4 : 2); disp(client, ev); CFRelease(ev); }
        if (++i >= count) dispatch_source_cancel(t);
    });
    dispatch_resume(t);
    XL(@"[ext15] pscroll: %d events of (%g, %g) every %g ms, sender 0x%llx, phases %d", count, dx, dy, ms, sender, phases);
}
static void XPMotion(double dx, double dy, int count, double ms, uint64_t sender) {
    static dispatch_queue_t q; static void *client; static void *(*mk)(CFAllocatorRef, uint64_t, double, double, double, uint32_t, uint32_t); static void (*setSender)(void *, uint64_t); static void (*disp)(void *, void *);
    static dispatch_once_t once;
    dispatch_once(&once, ^{ void *io = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        void *(*create)(CFAllocatorRef) = dlsym(io, "IOHIDEventSystemClientCreate"); client = create ? create(kCFAllocatorDefault) : NULL;
        mk = dlsym(io, "IOHIDEventCreateRelativePointerEvent"); setSender = dlsym(io, "IOHIDEventSetSenderID"); disp = dlsym(io, "IOHIDEventSystemClientDispatchEvent");
        q = dispatch_queue_create("msb.pmotion", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0)); });
    if (!client || !mk || !disp) { XL(@"[ext15] pmotion: no HID client"); return; }
    __block int left = count;
    dispatch_source_t t = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, DISPATCH_TIMER_STRICT, q);
    dispatch_source_set_timer(t, dispatch_time(DISPATCH_TIME_NOW, 0), (uint64_t)(ms * NSEC_PER_MSEC), 0);
    dispatch_source_set_event_handler(t, ^{
        void *ev = mk(kCFAllocatorDefault, mach_absolute_time(), dx, dy, 0, 0, 0);
        if (ev) { if (setSender && sender) setSender(ev, sender); disp(client, ev); CFRelease(ev); }
        if (--left <= 0) dispatch_source_cancel(t);
    });
    dispatch_resume(t);
    XL(@"[ext15] pmotion: %d events of (%g, %g) every %g ms", count, dx, dy, ms);
}
static CFTimeInterval gShieldHeardAt;   // when the shield last got anything of the pointer's: a move, a press, a scroll (XShieldCheck)
// Pure (tools/test-ext15r7.sh): is a press with these buttons (UIEventButtonMask; 0 = the event does not say) a right click?
static BOOL XIsRightClick(long buttons, BOOL control) { return (buttons & 2) != 0 || ((buttons & 1) != 0 && control); }
// What a press of the pointer's button does as it goes on. Over an app it reaches the app at once, as from a Mac's trackpad: a control shows it, a hold is a
// hold, text is selected from where the button went down. Everything of ours acts when the button comes up. 3 points of motion make a drag of either; less
// is the hand's own tremble. Pure (tools/test-ext15r7.sh). phase: 0 down, 1 moved, 2 up, 3 cancelled; far: from where it went down, in points.
enum { XPressNone = 0, XPressBegin = 1, XPressMove = 2, XPressEnd = 4, XPressClick = 8 };
typedef struct { BOOL down, begun, drags; } XPress;
static int XPressStep(XPress *s, int phase, BOOL atOnce, double far) {
    if (phase == 0) { *s = (XPress){YES, atOnce, NO}; return atOnce ? XPressBegin : XPressNone; }
    if (!s->down) return XPressNone;
    if (phase == 1) {
        if (!s->drags && far < 3) return XPressNone;
        int what = s->begun ? XPressMove : XPressBegin | XPressMove;
        s->begun = s->drags = YES;
        return what;
    }
    XPress was = *s; *s = (XPress){NO, NO, NO};
    if (was.begun) return was.drags ? XPressEnd | XPressMove : XPressEnd;
    return phase == 2 ? XPressClick : XPressNone;
}
static XPress gPress; static CGPoint gPressCursor, gPressLast, gPressStep, gPressMoved;   // (the cursor as it went down; the touch's last place and step; its way since, in points)
static CGPoint gPressDown, gPressUp; static BOOL gPressWasUp;   // (where the unseen pointer was as the button went down and came up; no hover has started since)
// Where the hover that starts at L counts from. After a drag it may start at the place it had before the drag, although the pointer has gone on: its next
// event was the whole drag's motion once more. Such a start counts from where the button came up. Pure (tools/test-tvdragjump.sh).
static CGPoint XHoverStart(CGPoint L, CGPoint down, CGPoint up, BOOL afterPress) { return afterPress && hypot(L.x - down.x, L.y - down.y) < 2 ? up : L; }
static BOOL gPressCancelled;   // (the end now sent is no lift of the button: XDragMove)
static BOOL XPressAtOnce(void);
static BOOL XTouchIsPointer(UITouch *t) {
    if (t.type == UITouchTypeIndirectPointer) return YES;
    SEL s = NSSelectorFromString(@"_isPointerTouch");
    return [t respondsToSelector:s] && ((BOOL (*)(id, SEL))objc_msgSend)(t, s);
}
// The press that is down ends without a click: the pointer leaves the display, or the shield is made anew.
// One of the two has the drag under the cursor: the button that is held, or two fingers scrolling. They share what is dragged: a scroll that began while a file
// was carried dropped the file, or left a window or a menu's slider held for good, and a finger on the iPad in the middle of a scroll left the app there with a
// touch that never ended (693).
static BOOL gShieldScroll; static CGPoint gShieldScrollAt;   // (the scroll has it; how far it is)
static void XScrollDrop(void) {   // (cut short: nothing was let go)
    if (!gShieldScroll) return;
    gShieldScroll = NO;
    gPressCancelled = YES; XDragMove(gShieldScrollAt, YES); gPressCancelled = NO;
}
static UITouch *XPointerTouch(NSSet<UITouch *> *touches) { for (UITouch *t in touches) if (XTouchIsPointer(t)) return t; return nil; }   // (a finger and the button may come in one event)
static void XPressDrop(void) {
    XScrollDrop();
    BOOL begun = gPress.begun; gPress = (XPress){NO, NO, NO};
    if (!begun) return;   // (a file carried out of the Downloads stack too: left as it was, it stayed on the cursor, the desktops and the Mac Switcher there did nothing, and the next drag gave it to an app; 660)
    CGFloat toDesktop = XPointerGain() / XTVScale();
    gPressCancelled = YES; XDragMove(CGPointMake(gPressMoved.x * toDesktop, gPressMoved.y * toDesktop), YES); gPressCancelled = NO;
}
@interface MSBExt15ShieldView : UIView <UIGestureRecognizerDelegate>
- (void)press:(UITouch *)t phase:(int)phase;
@end
static NSString *XWindowHeldApp(void);
#include "Ext15Carry.h"
@implementation MSBExt15ShieldView
- (void)hover:(UIHoverGestureRecognizer *)g {
    CFTimeInterval w0 = CACurrentMediaTime();
    gShieldHeardAt = w0;
    [self hoverWork:g];
    double w = CACurrentMediaTime() - w0; gPSWork += w; if (w > gPSWorkMax) gPSWorkMax = w;
    XPtrStatEvent(g.state);
    gCSEventsSinceFrame++;
}
- (void)hoverWork:(UIHoverGestureRecognizer *)g {
    // (the shield's own space is SpringBoard's portrait scene space: everything here is converted to the screen's INTERFACE space, 05:02)
    UIScreen *scr = [UIScreen mainScreen];
    CGPoint L = [self convertPoint:[g locationInView:self] toCoordinateSpace:scr.coordinateSpace];
    CGRect b = scr.bounds;
    CGPoint c = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b));
    if (gStayCarried) {   // (the motion is pointeruid's; the unseen pointer only has to stay off the iPad's edges, should iPadOS not hold it still)
        XCarryRead(); if (!gOnTV || gCarryAway) return;   // (it may be back on the iPad already, at its edge, and we have not heard of it yet)
        if (XRecentreWarps(XRecentreNear(L, b.size, CGPointZero), CACurrentMediaTime(), gWarpAt, 0.25)) { gWarpAt = CACurrentMediaTime(); gVisitWarps++; XWarpGlobal(XInterfaceToGlobal(c)); }
        return;
    }
    // ROOT CAUSE of the 05:06 "exit right after entry" bug (trace 29 Sep 07:10): when the hover ends (the pointer is warped, or leaves and comes
    // back) UIKit sends an Ended/Cancelled hover whose location is meaningless ({0, 834} = the view's origin in interface space); it was taken as
    // motion d(-400, +833), which threw the TV cursor to the bottom-left corner = "pushed past the TV's bottom" and x 0. Only Changed is motion.
    // Smoothness (29 Sep 11:0x, owner): the recentre warp used to cost motion -- UIKit ends and restarts the hover around a warp and the events near
    // the centre were dropped as "our warp", so the cursor stalled for one or more events at every recentre. Now the warp is bridged: after
    // a warp the next event near the centre measures its motion FROM the centre (where we put the pointer), and the Ended/Began pair the warp
    // causes does not reset anything. Stale events still on their way from before the warp are measured from the last position as before.
    BOOL warpPending = gWarpAt > 0 && CACurrentMediaTime() - gWarpAt < 0.25;
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled || g.state == UIGestureRecognizerStateFailed) {
        if (warpPending) return;   // (the warp's own end/begin: nothing to reset)
        gShieldHaveLast = NO;
        if (gHoverTrace > 0) XLINE([NSString stringWithFormat:@"[ext15] shield hover state %ld (location %@ ignored)", (long)g.state, NSStringFromCGPoint(L)]);
        return; }
    if (!gShieldHaveLast || (g.state == UIGestureRecognizerStateBegan && !warpPending)) {   // (a hover that starts: nothing to measure from -- but the centre, when it is our warp's landing)
        gShieldStep = CGPointZero; gShieldHaveLast = YES;
        BOOL afterPress = gPressWasUp; gPressWasUp = NO;
        if (warpPending && hypot(L.x - c.x, L.y - c.y) < 80) gShieldLast = c;
        else {
            gShieldLast = XHoverStart(L, gPressDown, gPressUp, afterPress);
            if (gHoverTrace > 0) XLINE([NSString stringWithFormat:@"[ext15] shield hover state %ld at %@ (baseline)", (long)g.state, NSStringFromCGPoint(L)]); return; }
    }
    double wa = gWarpAt; BOOL landed = NO;
    CGPoint d = XDragStep(L, c, &gShieldLast, &gShieldStep, &wa, CACurrentMediaTime(), 0.25, 400, &landed);   // (one rule for the hover and the drag)
    if (landed) { gWarpAt = 0; gPSWarpDrops++; gVisitBridged++; }   // (counted as "bridged")
    double dx = d.x, dy = d.y;
    if (!gOnTV || !gTVCursor) return;
    CGFloat k = XPointerGain();   // (motion and the push at the edge: the same on every desktop size)
    CGPoint before = gTVCursorPos;
    CGPoint p = CGPointMake(gTVCursorPos.x + dx * k, gTVCursorPos.y + dy * k);
    CGFloat H = gTVRoot.bounds.size.height;
    // Exit = pushed DOWN past the TV's bottom edge: only downward motion (dy > 0) while the cursor already sits on the last row adds to the
    // overshoot; anything else resets it. (UX debounce, not the bug fix: no exit during the first 0.35 s after entering, like macOS's edge
    // resistance, so the tail of the entry push can never bounce straight back.)
    BOOL grace = CACurrentMediaTime() - gEnteredAt < 0.35;
    // Edge resistance (owner 29 Sep 20:1x: the pointer switched displays while aiming at a menu item): the push past the bottom edge
    // counts only while it is sustained -- pushes at most gEdgeWindow apart, reset when the cursor moves up off the edge -- and never while
    // one of our menus/dialogs is open (the TV Dock sits on that edge: aiming at it must not throw the pointer to the iPad).
    CFTimeInterval nowT = CACurrentMediaTime();
    BOOL held = XMenuOpenOn(gTVWindow.screen);
    BOOL pushing = dy > 0 && p.y > H - 1;
    BOOL wasHard = gTVPush.hardSince > 0;
    gTVPush = XEdgePushStep(gTVPush, (grace || held) ? 2 : pushing ? 1 : (dy < 0 || p.y < H - 1 - 2 * k) ? 2 : 0, p.y - (H - 1), nowT, gEdgeWindow, gEdgeGap, gEdgePush * k);
    if (!wasHard && gTVPush.hardSince > 0) gVisitHard++;
    if (pushing) p.y = H - 1;
    gVisitEvents++;
    XCursorPointerMoved(p);
    XCursorShaken(p);
    if (gHoverTrace > 0) { gHoverTrace--;   // (only the first events after entering are logged: a log line per 40 events cost a file write on the main thread)
        XLINE([NSString stringWithFormat:@"[ext15] shield hover %@ d(%.1f, %.1f) TV cursor %@ -> %@ H %.0f over %.1f%@", NSStringFromCGPoint(L), dx, dy, NSStringFromCGPoint(before), NSStringFromCGPoint(gTVCursorPos), H, gTVPush.level, grace ? @" (grace)" : @""]); }
    if (XEdgePushExits(gTVPush, nowT, gEdgeDwell)) {   // a hard push past the TV's bottom edge, held
        XLINE([NSString stringWithFormat:@"[ext15] exit: pushed past the TV's bottom (push level %.1f > %.0f, held hard for %.0f ms) at %@", gTVPush.level, gEdgePush * k, 1000 * (nowT - gTVPush.hardSince), NSStringFromCGPoint(gTVCursorPos)]);
        XLeaveTV(gTVCursorPos.x / gTVRoot.bounds.size.width); return; }
    BOOL nearEdge = XRecentreNear(L, b.size, gShieldStep);
    if (XRecentreWarps(nearEdge, CACurrentMediaTime(), gWarpAt, 0.25)) {
        gWarpAt = CACurrentMediaTime(); gPSWarps++; gVisitWarps++;
        XWarpGlobal(XInterfaceToGlobal(c));
    } else if (nearEdge) gVisitNotSent++;
}
// The tap is a finger's on the iPad ("bring the pointer back"): a pointer's touches are handled as they come (press:phase:). SpringBoard does not opt into
// indirect input, so a POINTER click reaches it as a type 0 (Direct) touch from backboardd's pointer sender (29 Sep 07:17, touchwatch), and UIKit marks it
// itself: -[UITouch _isPointerTouch].
// The right button (a mouse's right button, a trackpad's click with two fingers, its two-finger tap) or Control and a click: SpringBoard gets either as the
// same touch, and only its event tells the button. It is neither a click nor a drag here: touchesBegan sends it on.
static BOOL XEventIsRightClick(UIEvent *e) {
    if (@available(iOS 13.4, *)) return XIsRightClick((long)e.buttonMask, (e.modifierFlags & UIKeyModifierControl) != 0);
    return NO;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    BOOL ptr = XTouchIsPointer(t);
    gShieldHeardAt = CACurrentMediaTime();
    unsigned long long sender = [t respondsToSelector:NSSelectorFromString(@"_senderID")] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(t, NSSelectorFromString(@"_senderID")) : 0;
    XLINE([NSString stringWithFormat:@"[ext15] shield touch: type %ld pointer %d sender 0x%llx at %@", (long)t.type, ptr, sender, NSStringFromCGPoint([t locationInView:nil])]);
    return !ptr;
}
// A press of the pointer's button, from the touch itself (touchesBegan and on). The pointer's motion goes on under it as the hover's does, the real
// pointer brought back to the iPad's middle near an edge, so a drag is not limited by the iPad's size (a window goes across the whole display).
- (void)press:(UITouch *)t phase:(int)phase {   // 0 down, 1 moved, 2 up, 3 cancelled
    gShieldHeardAt = CACurrentMediaTime();
    if (!gOnTV || (phase && !gPress.down)) return;
    UIScreen *scr = [UIScreen mainScreen];
    CGPoint L = [self convertPoint:[t locationInView:self] toCoordinateSpace:scr.coordinateSpace];
    CGRect b = scr.bounds; CGPoint c = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b));
    CGFloat k = XPointerGain(), toDesktop = k / XTVScale();   // (what is dragged moves in the desktop's points, exactly as far as the cursor)
    if (gStayCarried && phase >= 2) XCarryRead();
    NSString *over = gCarryAway && phase == 2 ? XWindowHeldApp() : nil;   // (let go on the iPad: the window comes too)
    if (phase == 0) { gPressCursor = gTVCursorPos; gPressLast = gPressDown = L; gPressStep = gPressMoved = CGPointZero; gPressWasUp = NO; }
    else if (gStayCarried) gPressMoved = CGPointMake((gTVCursorPos.x - gPressCursor.x) / k, (gTVCursorPos.y - gPressCursor.y) / k);
    else {
        double wa = gWarpAt; BOOL landed = NO; CGPoint d = XDragStep(L, c, &gPressLast, &gPressStep, &wa, CACurrentMediaTime(), 0.25, 400, &landed);
        if (landed) { gWarpAt = 0; gVisitBridged++; }
        if (phase == 1) {
            gPressMoved = CGPointMake(gPressMoved.x + d.x, gPressMoved.y + d.y);
            XCursorPointerMoved(CGPointMake(gPressCursor.x + gPressMoved.x * k, gPressCursor.y + gPressMoved.y * k));
        }
    }
    // "After a window is dragged on the display the pointer jumps by the length of the drag once more" (tools/test-tvdragjump.sh shows it): the press moves the arrow, and the hover kept
    // its own last place, from before the press. One hover event told before the lift was then measured from there. Now both have one last place.
    if (!gStayCarried) { gShieldLast = gPressUp = L; gShieldStep = gPressStep; }
    int what = XPressStep(&gPress, phase, phase == 0 && XPressAtOnce(), hypot(gPressMoved.x, gPressMoved.y));
    CGPoint moved = (what & XPressMove) ? CGPointMake(gPressMoved.x * toDesktop, gPressMoved.y * toDesktop) : CGPointZero;
    if (what & XPressBegin) {   // (where the button went down, also when the drag is only known 3 points later)
        XScrollDrop();
        CGPoint at = gTVCursorPos; gTVCursorPos = gPressCursor; XDragBegin(NO); gTVCursorPos = at;
        XLINE([NSString stringWithFormat:@"[ext15] shield: press %@", phase ? @"became a drag" : @"into the app under the cursor"]);
    }
    if (what & XPressEnd) { gPressCancelled = phase == 3; XDragMove(over ? CGPointZero : moved, YES); gPressCancelled = NO; }   // (over: its place here stays the one it was taken from, not the edge it left by)
    else if (what & XPressMove) XDragMove(moved, NO);
    if (what & XPressClick) XCursorClick();
    if (phase >= 2) { gShieldHaveLast = NO; gPressWasUp = !gStayCarried; XLINE([NSString stringWithFormat:@"[ext15] shield: press %@, moved %@", phase == 2 ? @"up" : @"cancelled", NSStringFromCGPoint(gPressMoved)]);
        if (gCarryAway) { XLeaveTV(-1); if (over) MSBExt15MoveToIPad(over); }
        return; }   // (the hover after it starts from where it is then)
    if (gStayCarried) return;
    BOOL nearEdge = XRecentreNear(L, b.size, gPressStep);
    if (XRecentreWarps(nearEdge, CACurrentMediaTime(), gWarpAt, 0.25)) { gWarpAt = CACurrentMediaTime(); gVisitWarps++; XWarpGlobal(XInterfaceToGlobal(c)); }
    else if (nearEdge) gVisitNotSent++;
}
- (void)scroll:(UIPanGestureRecognizer *)g {   // two-finger trackpad scroll: a finger drag at the cursor in the app under it
    if (!gOnTV) return;
    CGPoint tr = [g translationInView:self];
    UIScreen *scr = [UIScreen mainScreen];
    CGPoint o = [self convertPoint:CGPointZero toCoordinateSpace:scr.coordinateSpace], t2 = [self convertPoint:tr toCoordinateSpace:scr.coordinateSpace];
    tr = CGPointMake(t2.x - o.x, t2.y - o.y);
    if (g.state == UIGestureRecognizerStateBegan && !gPress.down && !gPress.begun) { XDragBegin(YES); gShieldScroll = YES; XLINE(@"[ext15] shield: scroll began"); }
    if (!gShieldScroll) return;   // (the button has the drag, or had it since)
    gShieldScrollAt = tr;
    BOOL end = g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled;
    if (end) gShieldScroll = NO;
    if (g.state != UIGestureRecognizerStateBegan) XDragMove(tr, end);
    if (end) XLINE([NSString stringWithFormat:@"[ext15] shield: scroll ended, %@", NSStringFromCGPoint(tr)]);
}
- (void)tap:(UITapGestureRecognizer *)g {
    if (!gOnTV) return;
    XLINE(@"[ext15] finger on the iPad: pointer back to the iPad"); XLeaveTV(0.5);
}
// The button goes down, moves, comes up. The traffic light under the cursor is pressed for as long, as on the iPad (58k, XLightsPress).
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesBegan:touches withEvent:event];
    UITouch *t = XPointerTouch(touches);
    if (!gOnTV || !t) return;
    if (gStayCarried) XCarryRead();
    if (XEventIsRightClick(event)) { gShieldHeardAt = CACurrentMediaTime(); if (!gPress.down) XCursorRightClick(); return; }
    XLightsPress(YES);
    [self press:t phase:0];
}
// (a move while pointeruid carries the pointer: at each picture of the display, XCarryTick)
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [super touchesMoved:touches withEvent:event]; UITouch *t = XPointerTouch(touches); if (!gStayCarried && t) [self press:t phase:1]; }
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [super touchesEnded:touches withEvent:event]; UITouch *t = XPointerTouch(touches); if (t) { XLightsPress(NO); [self press:t phase:2]; } }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [super touchesCancelled:touches withEvent:event]; UITouch *t = XPointerTouch(touches); if (t) { XLightsPress(NO); [self press:t phase:3]; } }
@end
static UIWindowScene *XMainWindowScene(void) {
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes)
        if ([sc isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)sc).screen == [UIScreen mainScreen]) return (UIWindowScene *)sc;
    return nil;
}
static void XShieldUp(void) {   // the shield's window, with its recognizers, anew (entering the TV; XShieldCheck)
    UIWindowScene *sc = XMainWindowScene();
    UIWindow *w = sc ? [[UIWindow alloc] initWithWindowScene:sc] : [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    w.windowLevel = UIWindowLevelAlert + 100;   // above everything the iPad can put in the middle of its screen, where the hidden pointer is kept: a notice of ours (Alert + 8 to 10) over
                                                // it took every click meant for the display, unseen, until it was closed or the iPad was locked (a finger's first tap still brings the pointer back)
    w.backgroundColor = [UIColor clearColor];
    MSBExt15ShieldView *v = [[MSBExt15ShieldView alloc] initWithFrame:w.bounds];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.backgroundColor = [UIColor colorWithWhite:0 alpha:0.011];   // (almost clear, but hit-testable)
    [v addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:v action:@selector(hover:)]];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:v action:@selector(tap:)];
    tap.delegate = v;   // (a finger's only)
    [v addGestureRecognizer:tap];
    UIPanGestureRecognizer *scroll = [[UIPanGestureRecognizer alloc] initWithTarget:v action:@selector(scroll:)];
    scroll.allowedScrollTypesMask = UIScrollTypeMaskAll; scroll.allowedTouchTypes = @[];   // (trackpad scrolls only, no touches)
    [v addGestureRecognizer:scroll];
    [w addSubview:v];
    w.hidden = NO;
    gShield = w; gShieldHaveLast = gPressWasUp = NO; gShieldHeardAt = CACurrentMediaTime(); gPress = (XPress){NO, NO, NO};
}
static void XStayOver(void) {   // (the pointer is on the display from here on)
    gTVPush = (XEdgePush){0, 0, 0}; gOnTV = YES; gEnteredAt = CACurrentMediaTime(); gHoverTrace = 12;
    XPanelKeys();
    gVisitEvents = gVisitWarps = gVisitBridged = gVisitNotSent = gVisitHard = 0; gVisitT0 = gEnteredAt;
}
static void XEnterTV(double xFraction) {
    if (gOnTV) return;
    if (!gTVRoot || !XExternalScreen()) { XL(@"[ext15] enter TV: no TV desktop"); return; }
    if (XCarried()) {   // (asked for by us, not crossed by the hand)
        CGSize s = gTVRoot.bounds.size; CGPoint p = CGPointMake(MAX(0, MIN(1, xFraction)) * s.width, s.height - 30 * XTVScale()); CGFloat g = XPointerGain();
        XCarryAsk(1, p.x / g, p.y / g); XCarryOver(p); XCursorLinkWake();
        return;
    }
    gStayCarried = NO;
    XCursor(YES);
    CGFloat k = XTVScale();
    XCursorMoveTo(CGPointMake(MAX(0, MIN(1, xFraction)) * gTVRoot.bounds.size.width, gTVRoot.bounds.size.height - 30 * k));
    XShieldUp(); XStayOver();
    XSetPointerOnTV(YES);
    // (smooth crossing: the iPad pointer is hidden first -- pointeruid applies it on its next update -- and only then recentred, 2 frames
    //  later, so it is never seen jumping to the iPad's centre; the TV arrow is already drawn at the matching x in this same pass)
    gWarpAt = CACurrentMediaTime() + 0.034;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(34 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        if (!gOnTV) return;
        gWarpAt = CACurrentMediaTime();
        CGRect ib = [UIScreen mainScreen].bounds;   // (interface space; the shield window's own bounds are portrait)
        XWarpGlobal(XInterfaceToGlobal(CGPointMake(CGRectGetMidX(ib), CGRectGetMidY(ib))));
    });
    XL(@"[ext15] pointer ON THE TV (entered at x %.2f); shield %@ level %.0f", xFraction, NSStringFromCGRect(gShield.bounds), gShield.windowLevel);
}
static void XLeaveTV(double xFraction) {   // (-1: pointeruid has it on the iPad already)
    if (!gOnTV) return;
    gCarryAway = NO;
    XPtrStatStop();
    XL(@"[ext15] pointer stay on the TV: %.1f s, %d move events, %d recentres sent (%d seen landing, %d more not sent while one was on its way), %d hard pushes at the bottom edge",
       CACurrentMediaTime() - gVisitT0, gVisitEvents, gVisitWarps, gVisitBridged, gVisitNotSent, gVisitHard);
    XPressDrop();
    // (its Spotlight goes with the pointer, as at a lock: it holds SpringBoard's keyboard focus, and what was typed on the iPad afterwards went into its
    //  field, Return opening an app on the display, until Esc; 660)
    if ([objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"spotlight"]) XClosePanel(@"the pointer leaves the display");
    gOnTV = NO; gLeftAt = CACurrentMediaTime();
    XHoverOver(nil);
    XBannerLeft(@"the pointer leaves the display");
    gShield.hidden = YES; gShield = nil;
    XLightsCursorGone();
    XOverviewEnd(@"the pointer leaves the display", YES);
    XOwnWindowsPointerGone();
    XPanelKeys();
    XChromePointerGone();
    XDockPointerGone();   // (a finger on the iPad takes the pointer back from anywhere, also from over the Dock)
    CGFloat under = gLeaveUnderBar ? 48 : 12;   // (the largest menu bar is 37 points high)
    if (gStayCarried) {
        gStayCarried = NO;
        if (xFraction >= 0) { CGSize s = [UIScreen mainScreen].bounds.size; XCarryAsk(0, MIN(1, xFraction) * s.width, under); }
        XCursor(NO);
        XL(@"[ext15] pointer back ON THE IPAD (carried%@)", xFraction < 0 ? @", by the hand" : @"");
        return;
    }
    // (smooth crossing: the still-hidden iPad pointer is put under the iPad's top edge FIRST; 2 frames later it is shown there and the TV
    //  arrow removed in the same pass -- no frame with the arrow on neither screen, none with it at the iPad's centre)
    CGRect b = [UIScreen mainScreen].bounds;
    XWarpGlobal(XInterfaceToGlobal(CGPointMake(MAX(0, MIN(1, xFraction)) * b.size.width, under)));   // just under the iPad's top edge
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(34 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        if (gOnTV) return;
        XCursor(NO);
        XSetPointerOnTV(NO);
    });
    XL(@"[ext15] pointer back ON THE IPAD (x %.2f)", xFraction);
}
// Called from our Cover Sheet pull-down hook (StatusBar.x, SBCoverSheetSystemGesturesDelegate) for the POINTER present gesture: while the TV desktop
// is up, a push past the iPad's top edge means "go to the TV" -- the crossing starts and the Cover Sheet is not pulled down (returns YES = block).
// ROOT CAUSE of "the pointer goes to the TV while I click a menu item on the iPad" (owner, 29 Sep): the crossing was decided by the Cover
// Sheet's pointer-pull recognizer (SBIndirectPanGestureRecognizer) alone: it begins as soon as the pointer reaches the top edge, and its one
// shouldBegin crossed at once -- no resistance, no check for an open menu or a click in progress. The iPad's menu bar sits on that edge, so
// aiming at a menu title crossed.
// Measured 22:09-22:21: it asks ONCE per push; its translation is 0 then; the pointer model is clamped at the edge (0.5) -- nothing past the
// edge can be observed from SpringBoard, and raising its activation distance / hysteresis only made crossing unreachable (not kept: the
// system gesture keeps its own settings). So the resistance is the one thing observable: DWELL. The system's edge signal only ARMS the
// crossing; it happens when the pointer stays pinned at the very top for gEdgeDwell (0.3 s). Leaving the edge, one of our menus/dialogs
// opening or a pointer click/drag starting in SpringBoard cancels it. (The way down keeps its push measure: the TV side tracks raw motion.)
static double gEdgeDwell = 0.3;
static CFTimeInterval gArmT0; static CADisplayLink *gArmLink; static double gArmX;
static BOOL XPointerTouchInProgress(void) {   // a click or drag of the pointer in progress in SpringBoard (menus, Dock, bars)
    UIEvent *ev = nil; @try { ev = ((id (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"_touchesEvent")); } @catch (id e) {}
    for (UITouch *t in ev.allTouches) if (t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled) return YES;
    return NO;
}
static CGPoint XPointerInterface(void) {
    UIScreen *s0 = [UIScreen mainScreen];
    return [s0.fixedCoordinateSpace convertPoint:XGlobalPointer() toCoordinateSpace:s0.coordinateSpace];
}
static void XArmCancel(NSString *why) {
    if (gArmLink && why) XLINE([NSString stringWithFormat:@"[ext15] edge crossing cancelled after %.0f ms (%@)", 1000 * (CACurrentMediaTime() - gArmT0), why]);
    [gArmLink invalidate]; gArmLink = nil; gArmT0 = 0;
}
@interface MSBExt15EdgeArm : NSObject
+ (instancetype)shared; - (void)tick:(CADisplayLink *)l;
@end
@implementation MSBExt15EdgeArm
+ (instancetype)shared { static MSBExt15EdgeArm *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [MSBExt15EdgeArm new]; }); return s; }
- (void)tick:(CADisplayLink *)l {
    if (gOnTV || !gTVRoot) { XArmCancel(nil); return; }
    if (MSBExt15MenuOpen() || XPointerTouchInProgress()) { XArmCancel(@"a menu opened or a click began"); return; }
    CGPoint ip = XPointerInterface();
    if (ip.y > 2) { XArmCancel(@"left the edge"); return; }
    UIScreen *s0 = [UIScreen mainScreen]; if (s0.bounds.size.width > 0) gArmX = MAX(0, MIN(1, ip.x / s0.bounds.size.width));
    if (CACurrentMediaTime() - gArmT0 >= gEdgeDwell) {
        XLINE([NSString stringWithFormat:@"[ext15] pointer held at the iPad's top edge for %.0f ms, x %.2f: crossing to the TV", 1000 * (CACurrentMediaTime() - gArmT0), gArmX]);
        double fx = gArmX; XArmCancel(nil); XEnterTV(fx);
    }
}
@end
static void XArm(NSString *how) {
    if (gOnTV || !gTVRoot || gArmLink) return;
    if (CACurrentMediaTime() - gLeftAt < 0.4) return;   // (re-entry grace)
    BOOL menu = MSBExt15MenuOpen(), touch = XPointerTouchInProgress();
    if (menu || touch) {
        static CFTimeInterval last; if (CACurrentMediaTime() - last > 1) { last = CACurrentMediaTime();
            UIEvent *ev = nil; @try { ev = ((id (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"_touchesEvent")); } @catch (id e) {}
            XLINE([NSString stringWithFormat:@"[ext15] top edge (%@): not armed -- menu open %d, touch in progress %d (%lu touches: %@)", how, menu, touch, (unsigned long)ev.allTouches.count, [[ev.allTouches valueForKey:@"phase"] allObjects]]); }
        return; }
    gArmT0 = CACurrentMediaTime(); gArmX = 0.5;
    gArmLink = [CADisplayLink displayLinkWithTarget:[MSBExt15EdgeArm shared] selector:@selector(tick:)];
    [gArmLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    XLINE([NSString stringWithFormat:@"[ext15] pointer at the iPad's top edge (%@): crossing armed (held %.0f ms crosses)", how, 1000 * gEdgeDwell]);
}
// Edge watch (22:4x): the pointer's own position, read 10 times a second while the TV desktop is up and the pointer is on the iPad -- the
// Cover Sheet's pull recognizer is not a dependable signal (it treats trackpad and mouse input differently, and with injected input it
// fired only once per session; a 2 pt hover strip on the edge did not get hover and seemed to take the edge from the system). Pinned at the
// very top (not in the rounded corners) arms the crossing; the dwell and the gates above decide.
static NSTimer *gEdgeWatch;
// The shield gone deaf: the pointer moves (backboardd's own position says so), and nothing of it has reached the shield -- no move, no press, no
// scroll -- for more than 0.3 s, at three looks in a row (10 a second, the edge watch's timer). One state does that to SpringBoard: a pointer
// press UIKit still holds for down (docs/ios15-second-desktop.md, 29 Sep 07:17; found on 4 Dec as "clicks and scrolling stop until a lock and
// unlock"). Its touches are cancelled, as a lock does, and the shield is made anew; deaf twice more within 10 s, the pointer goes back to the
// iPad, where it is iPadOS's own again. The log says which touch was held and how old it was, so the press that began it can be found.
// Pure (tools/test-ext15r7.sh): deaf?
static BOOL XShieldDeaf(int movedLooks, double quietFor) { return movedLooks >= 3 && quietFor > 0.3; }
static CGPoint gShieldPtrAt; static int gShieldMovedLooks, gShieldHeals; static CFTimeInterval gShieldHealedAt;
static void XShieldCheck(void) {
    CFTimeInterval now = CACurrentMediaTime(); double quiet = now - gShieldHeardAt;
    CGPoint g = XGlobalPointer();
    BOOL moved = hypot(g.x - gShieldPtrAt.x, g.y - gShieldPtrAt.y) > 2;
    gShieldPtrAt = g;
    gShieldMovedLooks = moved && quiet > 0.3 ? gShieldMovedLooks + 1 : 0;
    if (!XShieldDeaf(gShieldMovedLooks, quiet)) return;
    gShieldMovedLooks = 0;
    UIApplication *app = [UIApplication sharedApplication];
    UIEvent *ev = nil; @try { ev = ((id (*)(id, SEL))objc_msgSend)(app, NSSelectorFromString(@"_touchesEvent")); } @catch (id e) {}
    NSMutableString *held = [NSMutableString string];
    for (UITouch *t in ev.allTouches) [held appendFormat:@" [phase %ld, %.1f s old, in %@]", (long)t.phase, [NSProcessInfo processInfo].systemUptime - t.timestamp, NSStringFromClass([t.window class])];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    XL(@"[ext15] the shield went deaf: the pointer moves, nothing reached it for %.1f s; SpringBoard's touches:%@; interaction ignored %d", quiet, held.length ? held : @" none", app.isIgnoringInteractionEvents);
#pragma clang diagnostic pop
    XPressDrop();   // (a press that is still down in an app, or a window being moved: let go)
    SEL cancel = NSSelectorFromString(@"_cancelAllTouches");
    if ([app respondsToSelector:cancel]) { @try { ((void (*)(id, SEL))objc_msgSend)(app, cancel); } @catch (NSException *e) { XL(@"[ext15] cancelling SpringBoard's touches threw %@", e); } }
    if (now - gShieldHealedAt > 10) gShieldHeals = 0;
    gShieldHealedAt = now;
    if (++gShieldHeals > 2) { gShieldHeals = 0; XL(@"[ext15] still deaf: the pointer goes back to the iPad"); XLeaveTV(0.5); return; }
    gShield.hidden = YES; gShield = nil;
    XShieldUp();
    CGRect ib = [UIScreen mainScreen].bounds;
    gWarpAt = CACurrentMediaTime();
    XWarpGlobal(XInterfaceToGlobal(CGPointMake(CGRectGetMidX(ib), CGRectGetMidY(ib))));
}
// The desktop's watches (the 10 Hz edge watch, the 1 s external-scene watch) run only while a desktop is up and the iPad is neither locked nor
// its screen off. Pure (tools/test-ext15r3.sh).
static BOOL XTVWatchesRun(BOOL desktopUp, BOOL locked, BOOL blanked) { return desktopUp && !locked && !blanked; }
// No trackpad or mouse any more (switched off, asleep, unplugged) while the pointer is on the display: nobody could move the arrow away, or the shield on
// the iPad with it. The pointer is the iPad's again, where iPadOS hides it. SpringBoard's own answer, the one that decides whether iPadOS shows a pointer
// (DMPointerDeviceCheck asks it too, but every 2 s); no answer: as if one was there.
static BOOL XPointerDeviceThere(void) {
    id m = XCall([UIApplication sharedApplication], @"mousePointerManager"); SEL s = NSSelectorFromString(@"isHardwarePointingDeviceAttached");
    return ![m respondsToSelector:s] || ((BOOL (*)(id, SEL))objc_msgSend)(m, s);
}
static void XEdgeSensor(BOOL on) {
    [gEdgeWatch invalidate]; gEdgeWatch = nil;
    if (!on || !XTVWatchesRun(gTVWindow != nil, gTVLocked, gTVBlanked)) { XCarrySay(); return; }   // (nothing runs at rest: XTVRestApply starts it again)
    XCarryOpen(); XCarryShow(); XCarrySay();
    gEdgeWatch = [NSTimer scheduledTimerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *t) {
        // (a TV window whose app died leaves the TV within a second -- 30 Sep 01:19: the old 1 s watch lived in a timer that only exists in the
        //  early test mode, so a force-quit app's presenter kept its dead scene; relaunched meanwhile, the app got NO scene (black window))
        static int tick = 0; if (++tick % 10 == 0) XTVWatchStale();
        BOOL carried = XCarryWatch();   // (Ext15Carry.h: the crossings are pointeruid's then)
        if (gOnTV && !XPointerDeviceThere()) { XL(@"[ext15] no trackpad or mouse any more: the pointer goes back to the iPad"); XLeaveTV(0.5); return; }
        if (gOnTV) { XShieldCheck(); return; }
        if (!gTVRoot || gArmLink || carried) return;
        CGPoint ip = XPointerInterface(); CGFloat W = [UIScreen mainScreen].bounds.size.width;
        if (ip.y <= 1 && ip.x > 40 && ip.x < W - 40) XArm(@"pointer at the top");
    }];
    gEdgeWatch.tolerance = 0.02;
}
static void XEdgeSensorRefresh(void) {}
BOOL MSBExt15PointerOnTV(void) { return gOnTV && gTVWindow && !gTVWindow.hidden; }
BOOL MSBExt15PointerPushedTop(UIGestureRecognizer *gr);
BOOL MSBExt15PointerPushedTop(UIGestureRecognizer *gr) {
    if (!gTVRoot || !XExternalScreen()) return NO;
    if (gOnTV) return YES;
    CFTimeInterval now = CACurrentMediaTime();
    // (re-entry grace: right after coming back from the TV the pointer sits just under the top edge; a push still in progress must not bounce
    // it straight back up. The Cover Sheet stays blocked meanwhile.)
    if (now - gLeftAt < 0.4) return YES;
    (void)now;
    return YES;
}

static void XPointer(NSArray *q) {
    id svc = XCall(objc_getClass("BKSMousePointerService"), @"sharedInstance");
    if (!svc) { XL(@"[ext15] no pointer service"); return; }
    if (q.count >= 4) {
        id disp = XHIDDisplay(q[3]);
        CGPoint pt = CGPointMake([q[1] doubleValue], [q[2] doubleValue]);
        // (setPointerPosition:onDisplay:withAnimationParameters: with nil parameters crashed SpringBoard: SIGTRAP in BSXPCServiceConnectionProxy,
        // 29 Sep 01:06 -- nil is not allowed over that XPC interface. The global position takes a plain point.)
        (void)disp;
        ((void (*)(id, SEL, CGPoint))objc_msgSend)(svc, NSSelectorFromString(@"setGlobalPointerPosition:"), pt);
        XL(@"[ext15] pointer asked to %@ on %@", NSStringFromCGPoint(pt), disp);
    }
    CGPoint g = ((CGPoint (*)(id, SEL))objc_msgSend)(svc, NSSelectorFromString(@"globalPointerPosition"));
    XL(@"[ext15] global pointer position %@", NSStringFromCGPoint(g));
}

// ---------- input: touches for the TV ----------
// tvtouch_<x>_<y>_<senderhex>[_<ms>]: a finger down/up at a TV point (TV pixels = TV points at 1x), normalised to the TV and stamped with the TV's
// display UUID through BKSHIDEventSetDigitizerInfo, dispatched system-wide: does backboardd hit-test it on the TV (our window, the hosted app)?
// apptouch_<bundle>_<nx>_<ny>_<senderhex>: the same finger sent straight to the app's process (BKSHIDEventSendToProcess) with its scene context,
// at a point of the MAIN display (native portrait points): the fallback route that does not need backboardd to know the TV.
typedef struct __IOHIDEvent *XHIDEvent;
static void XTouch(CGPoint norm, NSString *displayUUID, uint32_t contextID, int pid, uint64_t sender, BOOL down) {
    static XHIDEvent (*createHand)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t);
    static XHIDEvent (*createFinger)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, BOOL, BOOL, uint32_t);
    static void (*append)(XHIDEvent, XHIDEvent, uint32_t);
    static void (*setInt)(XHIDEvent, uint32_t, int);
    static void (*setFloat)(XHIDEvent, uint32_t, double);
    static void (*setSender)(XHIDEvent, uint64_t);
    static void (*dispatchEv)(void *, XHIDEvent);
    static void (*digInfo)(XHIDEvent, uint32_t, uint8_t, uint8_t, CFStringRef, CFTimeInterval, float);
    static void (*sendToProcess)(XHIDEvent, int);
    static void *client;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
        createHand = dlsym(iokit, "IOHIDEventCreateDigitizerEvent"); createFinger = dlsym(iokit, "IOHIDEventCreateDigitizerFingerEvent");
        append = dlsym(iokit, "IOHIDEventAppendEvent"); setInt = dlsym(iokit, "IOHIDEventSetIntegerValue"); setFloat = dlsym(iokit, "IOHIDEventSetFloatValue");
        setSender = dlsym(iokit, "IOHIDEventSetSenderID"); dispatchEv = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
        void *(*create)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate"); client = create ? create(kCFAllocatorDefault) : NULL;
        void *bbs = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
        digInfo = dlsym(bbs, "BKSHIDEventSetDigitizerInfo"); sendToProcess = dlsym(bbs, "BKSHIDEventSendToProcess");
    });
    if (!createHand || !createFinger || !append || !client || !dispatchEv) { XL(@"[ext15] IOKit functions missing"); return; }
    uint32_t mask = 0x2 | 0x20;
    uint64_t now = mach_absolute_time();
    XHIDEvent hand = createHand(kCFAllocatorDefault, now, 3, 0, 0, mask, 0, norm.x, norm.y, 0, 0, 0, NO, down, 0);
    if (!hand) return;
    if (setInt) setInt(hand, 0xb0019, 1);
    XHIDEvent finger = createFinger(kCFAllocatorDefault, now, 2, 2, mask, norm.x, norm.y, 0, down ? 0.5 : 0, 0, down, down, 0);
    if (finger) { if (setFloat) { setFloat(finger, 0xb0014, 0.04); setFloat(finger, 0xb0015, 0.04); } append(hand, finger, 0); CFRelease(finger); }
    if (setSender) setSender(hand, sender);
    if (digInfo && (displayUUID || contextID)) digInfo(hand, contextID, 0, 0, (__bridge CFStringRef)displayUUID, 0, 0);
    if (pid > 0 && sendToProcess) sendToProcess(hand, pid);
    else dispatchEv(client, hand);
    CFRelease(hand);
}
static void XTap(CGPoint norm, NSString *uuid, uint32_t ctx, int pid, uint64_t sender, double ms) {
    XTouch(norm, uuid, ctx, pid, sender, YES);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ XTouch(norm, uuid, ctx, pid, sender, NO); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((ms + 120) * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ XTouch(norm, uuid, ctx, pid, sender, NO); });
}
static NSString *XTVUUID(void) {
    id cfg = XCall(XExternalScreen(), @"displayConfiguration");
    return XCall(cfg, @"hardwareIdentifier") ?: XCall(XCall(cfg, @"identity"), @"hardwareIdentifier");
}
static void XTVTouch(NSArray *q) {
    if (q.count < 4) return;
    UIScreen *ext = XExternalScreen();
    if (!ext) return;
    CGPoint pt = CGPointMake([q[1] doubleValue], [q[2] doubleValue]);
    CGPoint norm = CGPointMake(pt.x / ext.bounds.size.width, pt.y / ext.bounds.size.height);
    NSString *uuid = (q.count > 5 && [q[5] isEqualToString:@"n"]) ? nil : XTVUUID();   // (_n: no display stamp -- checks the plain path)
    XL(@"[ext15] tv touch at %@ (normalised %@) display %@", NSStringFromCGPoint(pt), NSStringFromCGPoint(norm), uuid);
    XTap(norm, uuid, 0, 0, strtoull([q[3] UTF8String], NULL, 16), q.count > 4 ? [q[4] doubleValue] : 80);
}
static void XAppTouch(NSArray *q) {
    if (q.count < 5) return;
    id scene = XSceneFor(q[1]);
    id first = [XCall(XCall(scene, @"layerManager"), @"layers") firstObject];
    uint32_t cid = first ? ((unsigned (*)(id, SEL))objc_msgSend)(first, NSSelectorFromString(@"contextID")) : 0;
    // (pid is an int: never through XCall, which treats the result as an object -- that crashed SpringBoard at 01:17)
    int pid = 0;
    for (NSString *k in @[@"clientProcess", @"clientHandle"]) {
        id o = XCall(scene, k);
        if (o && [o respondsToSelector:NSSelectorFromString(@"pid")]) pid = ((int (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(@"pid"));
        if (pid > 0) break;
    }
    CGPoint norm = CGPointMake([q[2] doubleValue], [q[3] doubleValue]);
    XL(@"[ext15] app touch %@ context %u pid %d at normalised %@", q[1], cid, pid, NSStringFromCGPoint(norm));
    if (!pid || !cid) return;
    XTap(norm, nil, cid, pid, strtoull([q[4] UTF8String], NULL, 16), 80);
}

// ---------- demo: one app window on the TV desktop, laid out at a TV size, upright, 1:1 in pixels ----------
// demo_<bundle>: TV window (if needed) + the app's scene resized to 84% x 76% of the TV (in 2x points) + hosted in a clipped frame.
// Learned 01:36: a _UIScenePresentationView draws a landscape scene with ITS OWN rotation when its bounds are the scene's portrait-space size,
// anchored at its top-left -> bounds = portrait size, scale 2, centre = frame origin + (portrait w, portrait h).
// off: host and window removed, the scene gets its old frame back (the TV mirrors again).
static id gDemoScene; static CGRect gDemoOldFrame; static long gDemoOldOrientation; static id gDemoOldDisplay;
static void XSetSceneFrame(id scene, CGRect f, long orientation) {
    id m = [XCall(scene, @"settings") mutableCopy];
    ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), f);
    ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), orientation);
    Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
    ((void (*)(id, SEL, id, id))objc_msgSend)(scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), m, ctxClass ? [ctxClass new] : nil);
}
// demotv_<bundle>: the app really moved to the TV: its scene gets the TV's FBSDisplayConfiguration, orientation 1 (the TV's own upright),
// a frame in TV points; shown 1:1 (scale 1) in the TV window. Best with the TV in a 1920x1080 mode (mode_1920_1080), else the UI is tiny at 4K.
static void XDemoTV(NSString *bundle) {
    if (!gTVWindow) XWindowOn(@"r");
    if (!gTVWindow) return;
    id scene = XSceneFor(bundle);
    if (!scene) { XL(@"[ext15] demotv: no scene for %@", bundle); return; }
    XHostOff();
    id st = XCall(scene, @"settings");
    if (!gDemoScene) {
        gDemoScene = scene;
        gDemoOldFrame = ((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"frame"));
        gDemoOldOrientation = ((long (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"interfaceOrientation"));
        gDemoOldDisplay = XCall(st, @"displayConfiguration");
    }
    gTVBuiltSize = XExternalScreen().bounds.size; XTVFit(gTVWindow, 1); gTVRoot.frame = gTVWindow.bounds;
    CGRect b = gTVRoot.bounds;
    CGRect area = CGRectIntegral(CGRectMake(b.size.width * 0.08, b.size.height * 0.16, b.size.width * 0.84, b.size.height * 0.76));
    id m = [st mutableCopy];
    ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), CGRectMake(0, 0, area.size.width, area.size.height));
    ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), 1L);
    ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"setDisplayConfiguration:"), XCall(XExternalScreen(), @"displayConfiguration"));
    Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
    ((void (*)(id, SEL, id, id))objc_msgSend)(scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), m, ctxClass ? [ctxClass new] : nil);
    UIView *box = [[UIView alloc] initWithFrame:area];
    box.clipsToBounds = YES; box.backgroundColor = UIColor.blackColor; box.layer.cornerRadius = 12;
    [gTVRoot addSubview:box];
    id p = ((id (*)(id, SEL, id, long))objc_msgSend)(XCall(scene, @"uiPresentationManager"), NSSelectorFromString(@"createPresenterWithIdentifier:priority:"), @"MSBExt15TV", 0L);
    ((void (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"activate"));
    UIView *pv = XCall(p, @"presentationView");
    pv.frame = box.bounds;
    [box addSubview:pv];
    gHostPresenter = p; gHostView = box;
    id now = XCall(scene, @"settings");
    XL(@"[ext15] demotv: %@ on the TV's display, frame %@ orientation %ld, display %@", bundle, NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(now, NSSelectorFromString(@"frame"))),
       ((long (*)(id, SEL))objc_msgSend)(now, NSSelectorFromString(@"interfaceOrientation")), XShort(XCall(now, @"displayConfiguration"), 80));
}
static void XDemo(NSString *bundle) {
    if (!gTVWindow) XWindowOn(@"r");
    if (!gTVWindow) return;
    id scene = XSceneFor(bundle);
    if (!scene) { XL(@"[ext15] demo: no scene for %@ (open it first)", bundle); return; }
    XHostOff();
    id st = XCall(scene, @"settings");
    if (!gDemoScene) {
        gDemoScene = scene;
        gDemoOldFrame = ((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"frame"));
        gDemoOldOrientation = ((long (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"interfaceOrientation"));
        gDemoOldDisplay = XCall(st, @"displayConfiguration");
    }
    CGRect b = gTVRoot.bounds;
    CGRect area = CGRectIntegral(CGRectMake(b.size.width * 0.08, b.size.height * 0.16, b.size.width * 0.84, b.size.height * 0.76));
    double s = 2;
    double lw = floor(area.size.width / s), lh = floor(area.size.height / s);   // landscape size in points
    XSetSceneFrame(scene, CGRectMake(0, 0, lh, lw), 3);   // (frames are kept in the display's portrait space)
    UIView *box = [[UIView alloc] initWithFrame:area];
    box.clipsToBounds = YES; box.backgroundColor = UIColor.blackColor; box.layer.cornerRadius = 24;
    [gTVRoot addSubview:box];
    id pm = XCall(scene, @"uiPresentationManager");
    id p = ((id (*)(id, SEL, id, long))objc_msgSend)(pm, NSSelectorFromString(@"createPresenterWithIdentifier:priority:"), @"MSBExt15TV", 0L);
    ((void (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"activate"));
    UIView *pv = XCall(p, @"presentationView");
    pv.bounds = CGRectMake(0, 0, lh, lw);
    pv.transform = CGAffineTransformMakeScale(s, s);
    pv.center = CGPointMake(lh * s / 2, lw * s / 2);
    [box addSubview:pv];
    gHostPresenter = p; gHostView = box;
    XL(@"[ext15] demo: %@ laid out at %.0f x %.0f pt (2x) in %@ on the TV", bundle, lw, lh, NSStringFromCGRect(area));
}
static void XTVBack(NSString *bundle);
static void XTVBackShown(NSString *bundle);   // (Move to iPad from the TV's own menu: the picture first -- defined with XTVBack)
static NSMutableDictionary *gTVApps;
static void XWatchExternalScenes(BOOL on);
static BOOL gTVBackQuiet;   // (XTVBack: into the background, nothing is opened on the iPad)
static NSArray<NSString *> *XTVKeysBackToFront(void);   // (with the TV apps below: the front window's app last)
static BOOL XTVCoveredByFullScreen(NSString *bundle, NSArray<NSString *> *order);
static void XAllOff(void) {
    // Every step on its own: one app's scene that throws on its way back (an app that died with the TV, a scene already invalid) must not keep
    // the other apps on a display that is gone, and XWindowOff -- the focus lock, the pointer's shield, the links and timers -- always runs.
    XWatchExternalScenes(NO);   // (first: its 1 s timer must never meet a half-removed desktop)
    if (!gFollowingMode) {   // (a real end -- unplugged, switched off --: nothing is put back later but what XTVUnplugged notes, and nothing by a respring)
        XTVRecordsWrite(nil);
        gTVPendingBack = nil; gTVReopen = nil; gTVComing = nil;
        XTVBetweenHome(@"the TV desktop ended while its windows were on their way back");
    }
    // (back to front: the app that was in front on the TV is the last one opened on the iPad, so it is in front there too; an app that fills the
    //  screen under another one -- a launcher under its game -- goes to the background, as the iPad would have it)
    NSArray<NSString *> *order = XTVKeysBackToFront();
    for (NSString *b in order) {
        gTVBackQuiet = !gFollowingMode && XTVCoveredByFullScreen(b, order);
        if (gTVBackQuiet) { if (!gTVGoneQuiet) gTVGoneQuiet = [NSMutableSet set]; [gTVGoneQuiet addObject:b]; }
        @try { XTVBack(b); } @catch (NSException *e) { XL(@"[ext15] all off: %@ back to the iPad threw %@", b, e); [gTVApps removeObjectForKey:b]; }
        @finally { gTVBackQuiet = NO; }
    }
    @try {
        XHostOff();
        if (gDemoScene && gDemoOldDisplay) {   // (back to the iPad's display first)
            id m = [XCall(gDemoScene, @"settings") mutableCopy];
            ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"setDisplayConfiguration:"), gDemoOldDisplay);
            Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
            ((void (*)(id, SEL, id, id))objc_msgSend)(gDemoScene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), m, ctxClass ? [ctxClass new] : nil);
        }
        gDemoOldDisplay = nil;
        if (gDemoScene) { XSetSceneFrame(gDemoScene, gDemoOldFrame, gDemoOldOrientation); XL(@"[ext15] scene frame back to %@", NSStringFromCGRect(gDemoOldFrame)); }
    } @catch (NSException *e) { XL(@"[ext15] all off: the test scene threw %@", e); }
    gDemoOldDisplay = nil; gDemoScene = nil;
    @try { XWindowOff(); } @catch (NSException *e) { XL(@"[ext15] all off: removing the desktop threw %@", e); }
}

// mode_<w>_<h> | mode_back: switch the TV's CADisplay mode (prefers an RGB 8-bit full-range mode of that size); mode_back restores the first one.
// Why: a 1920x1080 TV mode = a 1x "1080p" desktop, and a mode change makes backboardd re-evaluate its displays (pointer arrangement?).
static id gOldMode;
static void XMode(NSArray *q) {
    id tv = nil; for (id d in XCADisplays()) if ([XCall(d, @"name") isEqualToString:@"TVOut"]) tv = d;
    if (!tv) { XL(@"[ext15] no TVOut"); return; }
    id want = nil;
    if (q.count > 1 && [q[1] isEqualToString:@"back"]) want = gOldMode;
    else if (q.count > 2) {
        long w = [q[1] integerValue], h = [q[2] integerValue];
        for (id m in XCall(tv, @"availableModes")) {
            long mw = ((long (*)(id, SEL))objc_msgSend)(m, NSSelectorFromString(@"width")), mh = ((long (*)(id, SEL))objc_msgSend)(m, NSSelectorFromString(@"height"));
            if (mw != w || mh != h) continue;
            if (!want) want = m;
            if ([[m description] containsString:@"RGB_8bit range:full"]) { want = m; break; }
        }
    }
    if (!want) { XL(@"[ext15] mode: nothing to set"); return; }
    if (!gOldMode) gOldMode = XCall(tv, @"currentMode");
    @try { ((void (*)(id, SEL, id))objc_msgSend)(tv, NSSelectorFromString(@"setCurrentMode:"), want); } @catch (NSException *e) { XL(@"[ext15] setCurrentMode threw %@", e); return; }
    XL(@"[ext15] TV mode asked %@ (was %@)", want, gOldMode);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        XL(@"[ext15] +2 s TV mode now %@, screen %@", XCall(tv, @"currentMode"), NSStringFromCGRect(XExternalScreen().bounds));
    });
}

// Resolution of the TV desktop (Display menu, pref ext15Resolution = "1080" / "4k", none = the mode iPadOS took; "4k" = full: the TV's own full resolution, see
// XResPick). Background (29 Sep 16:4x): video edges fight on a
// 4K TV because the TV is a 1x screen and every app is hosted with a 2x scale; a HiDPI (1920x1080 @2x) TV mode is not reachable from SpringBoard
// on iOS 15 (display modes belong to backboardd; _setPreferredUIScale: had no effect). At 1920 x 1080 the TV is natively 1x and apps are hosted
// with NO scaling (softer text, smoother video).
static int XResKept(void) {   // the choice that was kept: 1 = 1080p, 0 = full, -1 = none was ever made
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("ext15Resolution"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int kept = v && CFGetTypeID(v) == CFStringGetTypeID() ? [(__bridge NSString *)v isEqualToString:@"1080"] : -1;
    if (v) CFRelease(v);
    return kept;
}
static int gResTry = -1;   // a choice being tried (see "a resolution is tried first" below): 1 = 1080p, 0 = full, -1 = none
static BOOL XWants1080(void) { return (gResTry >= 0 ? gResTry : XResKept()) == 1; }
static BOOL XResChosen(void) { return gResTry >= 0 || XResKept() >= 0; }
// The mode from before a try is written down until the try ends: a SpringBoard that starts again in the middle finds the display in the mode being
// tried, which nobody kept (XApplyResolution then goes back to this one).
static NSString *XResBefore(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("ext15ResolutionBefore"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id s = CFBridgingRelease(v);
    return [s isKindOfClass:[NSString class]] ? s : nil;
}
static void XResSetBefore(NSString *mode) {   // (nil: the try is over)
    if (!mode && !XResBefore()) return;
    CFPreferencesSetValue(CFSTR("ext15ResolutionBefore"), (__bridge CFStringRef)mode, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// The mode the TV desktop asks for, or nil for no switch (*why: the reason, for the log). Pure: the TV's modes, its current and preferred mode
// in, so tools/test-ext15res.sh runs this very function on the Mac. "Full" is the TV's OWN full resolution, its preferred mode, never more:
// iPadOS also lists 3840 x 2160 modes for a 1080p TV (2 Dec 18:47: a 1080p TV, preferredMode 1920 x 1080, behind Apple's USB-C AV adapter
// showed "Unsupported video format" once the desktop asked for the listed 4K mode). No preferred mode (or 0 wide): no switch, the TV keeps
// iPadOS's own pick. "1080": 1920 x 1080, never wider than the preferred mode (without one: never wider than now).
// Is a mode an HDR one, by its description's picture format (fmt:YCbCr422_PQ_12bit, ..._HLG_..., Dolby Vision)? Pure.
static BOOL XModeDescIsHDR(NSString *desc) {
    for (NSString *k in @[@"PQ", @"HLG", @"HDR", @"Dolby", @"DoVi"]) if ([desc rangeOfString:k].location != NSNotFound) return YES;
    return NO;
}
// A mode's refresh rate in Hz (-[CADisplayMode refreshRate], in iPadOS 15.6.1's QuartzCore), 0 when it cannot be read.
static double XModeHz(id mode) {
    SEL sr = NSSelectorFromString(@"refreshRate");
    return [mode respondsToSelector:sr] ? ((double (*)(id, SEL))objc_msgSend)(mode, sr) : 0;
}
// The rule for a TV nobody tested (60b S8): the mode asked for is an SDR one at the TV's own refresh rate whenever the TV lists one of that
// size -- never an HDR / PQ mode (washed-out or dim picture with our SDR desktop) and never a 24 / 30 Hz one (a slow pointer). The TV's own rate:
// its preferred mode's, else the current mode's, else 60. `picked` is what the size rules above chose; it stays when it is already such a
// mode, or when the TV lists no such mode of that size. Among several: the preferred mode's format, else the current one, else the first
// listed; at 4K a 4:2:0 one first (it fits every HDMI 2.0 link), below 4K a 4:2:0 one last. Pure (tools/test-ext15r3.sh, test-ext15res.sh).
static id XResPreferSDR(NSArray *modes, id picked, id cur, id pref, long w, long h, NSString *fmt, NSString *prefFmt) {
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    double own = XModeHz(pref) > 0 ? XModeHz(pref) : (XModeHz(cur) > 0 ? XModeHz(cur) : 60);
    BOOL (^good)(id) = ^BOOL(id m) { double hz = XModeHz(m); return !XModeDescIsHDR([m description]) && (hz <= 0 || fabs(hz - own) < 0.6); };
    if (!picked || good(picked)) return picked;
    id best = nil; int bestScore = -1;
    for (id m in modes) {
        if (len(m, sw) != w || len(m, sh) != h || !good(m)) continue;
        NSString *d = [m description]; int score = 0;
        if (prefFmt && !XModeDescIsHDR(prefFmt) && [d containsString:prefFmt]) score += 4;
        else if (fmt && !XModeDescIsHDR(fmt) && [d containsString:fmt]) score += 2;
        if ([d containsString:@"YCbCr420"]) score += w >= 3840 ? 8 : -16;   // (4:2:0 only at 4K, where it is the mode every link carries; below 4K it only blurs text)
        if (score > bestScore) { best = m; bestScore = score; }
    }
    return best ?: picked;
}
// The bits a mode sends for one point of the picture, by its description (fmt:YCbCr422_PQ_12bit: 2 x 12 = 24), 0 when it cannot be read. Pure.
static double XModeBits(NSString *desc) {
    NSRange r = [desc rangeOfString:@"fmt:"];
    NSString *f = r.location == NSNotFound ? nil : [[desc substringFromIndex:NSMaxRange(r)] componentsSeparatedByString:@" "].firstObject; int depth = 0;
    for (NSString *part in [f componentsSeparatedByString:@"_"]) if ([part hasSuffix:@"bit"]) depth = part.intValue;
    return depth * ([f hasPrefix:@"YCbCr420"] ? 1.5 : [f hasPrefix:@"YCbCr422"] ? 2 : [f hasPrefix:@"YCbCr444"] || [f hasPrefix:@"RGB"] ? 3 : 0);
}
// iPadOS takes an HDR mode by itself on a display that has one, and our SDR desktop then looks washed out there. Its SDR twin: the same size and rate,
// and no more bits for a point than the HDR mode sends, which came up on this very cable and adapter. Colour for every point (4:4:4, RGB) before
// 4:2:2 before 4:2:0, the HDR mode's own range first. nil: not an HDR mode, or no such twin (it stays then). Pure (tools/test-ext15res.sh).
static id XResSDRTwin(NSArray *modes, id hdr) {
    NSString *name = [hdr description];
    if (!hdr || !XModeDescIsHDR(name)) return nil;
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    id best = nil; double bestScore = -1;
    for (id m in modes) {
        NSString *d = [m description]; double bits = XModeBits(d);
        if (len(m, sw) != len(hdr, sw) || len(m, sh) != len(hdr, sh) || fabs(XModeHz(m) - XModeHz(hdr)) > 0.6 || XModeDescIsHDR(d) || bits <= 0 || bits > XModeBits(name)) continue;
        double score = ([d containsString:@"YCbCr420"] ? 0 : [d containsString:@"YCbCr422"] ? 100 : 200) + bits + ([d containsString:@"range:full"] == [name containsString:@"range:full"] ? 0.5 : 0);
        if (score > bestScore) { best = m; bestScore = score; }
    }
    return best;
}
static id XResPick(NSArray *modes, id cur, id pref, BOOL want1080, NSString *origDesc, NSString **why) {
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    long cw = [cur respondsToSelector:sw] ? len(cur, sw) : 0, ch = [cur respondsToSelector:sh] ? len(cur, sh) : 0;
    long pw = [pref respondsToSelector:sw] ? len(pref, sw) : 0, ph = [pref respondsToSelector:sh] ? len(pref, sh) : 0;
    long w = 1920, h = 1080;
    id twin = (want1080 ? cw == 1920 : pw > 0 && ph > 0 && cw == pw && ch == ph) ? XResSDRTwin(modes, cur) : nil;
    if (twin) { *why = @"the size is right, the mode is HDR: its SDR twin"; return twin; }
    if (want1080) {
        if (cw == 1920) { *why = @"already 1920 wide"; return nil; }
        if (w > (pw > 0 ? pw : cw)) { *why = pw > 0 ? @"1080p is wider than the TV's preferred mode" : @"no preferred mode, and 1080p is wider than now"; return nil; }
    } else {
        if (pw <= 0 || ph <= 0) { *why = @"no preferred mode: the TV keeps iPadOS's own pick"; return nil; }
        w = pw; h = ph;
        if (cw == pw && ch == ph) { *why = @"already the TV's preferred size"; return nil; }
    }
    NSString *(^fmtOf)(id) = ^NSString *(id m) { NSString *d = [m description]; NSRange r = [d rangeOfString:@"fmt:"]; return r.location == NSNotFound ? nil : [[d substringFromIndex:r.location] componentsSeparatedByString:@" "].firstObject; };
    NSString *fmt = fmtOf(cur), *prefFmt = fmtOf(pref);
    id want = nil, own = nil; BOOL exact = NO, listed = NO;
    if (pw == w && ph == h) for (id m in modes) {   // (the preferred mode itself as listed, else that size in the preferred mode's format)
        if (len(m, sw) != w || len(m, sh) != h) continue;
        if ([[m description] isEqualToString:[pref description]]) { own = m; listed = YES; break; }
        if (!own && prefFmt && [[m description] containsString:prefFmt]) own = m;
    }
    for (id m in modes) {   // that size; prefer the same picture format (HDR stays HDR), else any
        if (len(m, sw) != w || len(m, sh) != h) continue;
        if (!want) want = m;
        if (!want1080) { if (origDesc && [[m description] isEqualToString:origDesc]) { want = m; exact = YES; break; }
                         if (w >= 3840 && [[m description] containsString:@"YCbCr420"]) want = m; continue; }   // (4K60: 4:2:0 fits every HDMI 2.0 link)
        if (fmt && [[m description] containsString:fmt]) { want = m; break; }
    }
    if (own && !exact && w < 3840) want = own;   // (below 4K the TV's own preferred mode or its format, not the first or the current format: 2 Dec,
                                                 //  the first 1920 x 1080 mode listed for the 1080p TV was YCbCr422_PQ_12bit, an HDR format)
    // (a 4K TV: iPadOS's own mode, or its SDR twin. It came up at the plug-in on this very cable and adapter; another 4K mode can need nearly
    //  all the link carries, and which one it was depended on whether SpringBoard had started again since)
    if (!want1080 && !exact && listed && w >= 3840) { want = own; exact = YES; }
    if (want && !exact) {   // (not the TV's own first-seen mode, which is a way back, not a pick)
        id sdr = XResPreferSDR(modes, want, cur, pref, w, h, fmt, prefFmt);
        if (sdr != want) { want = sdr; *why = [NSString stringWithFormat:@"%ld x %ld, the SDR mode at the TV's own rate", w, h]; return want; }
    }
    twin = exact ? XResSDRTwin(modes, want) : nil;
    if (twin) { *why = [NSString stringWithFormat:@"%ld x %ld, the SDR twin of the TV's own mode", w, h]; return twin; }
    *why = want ? [NSString stringWithFormat:@"%ld x %ld", w, h] : [NSString stringWithFormat:@"no %ld x %ld mode", w, h];
    return want;
}
// Nothing chosen in the Display menu yet: the desktop keeps the mode iPadOS took, which came up; another can be more than the adapter or the cable
// carries. Two switches only: from an HDR mode to its SDR twin (XResHome), and back from a choice that was tried and not kept. Pure (tools/test-ext15res.sh).
static id XResFirst(NSArray *modes, id cur, NSString *first) {
    if (!first.length || [[cur description] isEqualToString:first]) return nil;
    id any = nil; double hz = XModeHz(cur);   // (a mode's description has no rate: the one at the present rate, else the first listed)
    for (id m in modes) if ([[m description] isEqualToString:first]) { if (hz <= 0 || fabs(XModeHz(m) - hz) < 0.6) return m; if (!any) any = m; }
    return any;
}
// The mode a display has while nothing is chosen, by its description: the one it came with, or that one's SDR twin. Pure.
static NSString *XResHome(NSArray *modes, id cur, NSString *first) {
    id m = [[cur description] isEqualToString:first] ? cur : XResFirst(modes, cur, first);
    return [XResSDRTwin(modes, m) description] ?: first;
}
// The one mode iPadOS picks badly: it passes over 1920 x 1080 whenever the display lists 3840 x 2160 at any rate, and never takes one under 49 Hz by
// itself. A 4K TV that gets 30 Hz at most (its input's setting, an adapter for 30 Hz) and has no 2560 x 1440 then gets 1680 x 1050 or 1280 x 720. For
// such a TV 1920 x 1080 at 60 Hz counts as the preferred mode: every HDMI link carries it. A real 4K TV is told by 3840 x 2160 at 24 to 30 Hz (the
// 4K modes that iPadOS makes up for others are all 60 Hz). Everything else: the preferred mode as it is. Pure (tools/test-ext15res.sh).
static id XResPreferred(NSArray *modes, id pref) {
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    if (![pref respondsToSelector:sw] || len(pref, sw) <= 0 || len(pref, sw) >= 1920) return pref;
    BOOL slow4K = NO; id hd = nil;
    for (id m in modes) {
        long w = len(m, sw), h = len(m, sh); double hz = XModeHz(m);
        if (w == 3840 && h == 2160 && hz > 20 && hz < 49) slow4K = YES;
        if (!hd && w == 1920 && h == 1080 && hz > 59 && hz < 60.5 && !XModeDescIsHDR([m description])) hd = m;
    }
    return slow4K && hd ? hd : pref;
}
// The desktop asks for an SDR twin by itself, without the question and the way back of a choice made in the menu. A display that does not take it has no
// modes left until it is plugged in again, so the ask is written down first and forgotten once the display is seen with its modes 5 s later. "2 <display>
// <mode>": refused, or asked twice and never seen; that display keeps iPadOS's own mode until a resolution is kept in the menu. "1 ...": asked once.
static NSString *XResSDRNote(void) {
    id s = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("ext15ResolutionSDR"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return [s isKindOfClass:[NSString class]] ? s : nil;
}
static void XResSetSDRNote(NSString *note) {
    if (!note && !XResSDRNote()) return;
    CFPreferencesSetValue(CFSTR("ext15ResolutionSDR"), (__bridge CFStringRef)note, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static NSString *XResSDRAsk(NSString *note, NSString *key) {   // the note to write before the ask, nil: do not ask. Pure (tools/test-ext15resask.sh)
    if ([note isEqualToString:[@"2 " stringByAppendingString:key]]) return nil;
    return [([note isEqualToString:[@"1 " stringByAppendingString:key]] ? @"2 " : @"1 ") stringByAppendingString:key];
}
static BOOL XResNoModes(void); static void XResSayReplug(void);
static unsigned gResPlug;   // (each connection's number: a look that comes after an unplug says nothing about the next display)
static void XResSDRLook(NSString *key, unsigned plug) {   // 5 s after the ask: a mode change that works has landed by then
    if (plug != gResPlug) return;
    if (!XResNoModes()) { XResSetSDRNote(nil); return; }
    XResSetSDRNote([@"2 " stringByAppendingString:key]);
    XResSayReplug();
}
static id XModeDisplay(void) {   // (the external display WITH modes: there are empty wireless ones too -- picking the last external one took an empty one)
    for (id d in XCADisplays()) if ((XBool(d, @"isExternal") || [XCall(d, @"name") isEqualToString:@"TVOut"]) && [XCall(d, @"availableModes") count]) return d;
    return nil;
}
// ---------- Refresh Rate and High Dynamic Range (Settings > Displays; debug builds only: TVDesktopScale.h MSBD_TV_MODES) ----------
static NSDictionary *gModeTry;          // a rate or HDR being tried ({ hz, hdr }), as gResTry for the resolution; never set in a release build
#if MSBD_TV_MODES
// Kept per display (pref ext15ModeChoice, { display: { hz, hdr } }), nothing kept: as the rules above leave it, an SDR mode at the display's own rate.
// They come last: the size is chosen above, and among that size's modes the one with the rate and the range asked for.
static double XModeSends(id m) {   // what a mode sends in a second, 0 when it cannot be read. Pure (tools/test-ext15mode.sh)
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    return [m respondsToSelector:sw] ? XModeBits([m description]) * XModeHz(m) * len(m, sw) * len(m, sh) : 0;
}
// `base`: the mode the rules above end at; hz 0 / hdr -1: not asked for, as the base has it; `most`: what the mode the display came with sends in a
// second (0: not known, the base's). A mode that sends no more comes first: that much came up on this cable and adapter, whatever mode stands now.
// Then colour for every point, and PQ before Dolby Vision, which needs more than a picture. The rate counts more than the range. No such mode: the
// base. Pure (tools/test-ext15res.sh).
static id XModeFor(NSArray *modes, id base, double hz, int hdr, double most) {
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    if (![base respondsToSelector:sw] || (hz <= 0 && hdr < 0)) return base;
    NSString *is = [base description];
    double rate = hz > 0 ? hz : XModeHz(base); BOOL range = hdr < 0 ? XModeDescIsHDR(is) : hdr > 0;
    if (most <= 0) most = XModeSends(base);
    if (fabs(XModeHz(base) - rate) < 0.6 && XModeDescIsHDR(is) == range) return base;
    id best = nil; double bestScore = 0;
    for (id m in modes) {
        if (len(m, sw) != len(base, sw) || len(m, sh) != len(base, sh) || fabs(XModeHz(m) - rate) > 0.6) continue;
        NSString *d = [m description]; double bits = XModeBits(d);
        double score = 1 + (XModeDescIsHDR(d) == range ? 10000 : 0) - fabs(XModeHz(m) - rate);   // (59.94 beside 60: the nearer one)
        if (most <= 0 || XModeSends(m) <= most * 1.002) score += 1000 + ([d containsString:@"YCbCr420"] ? 0 : [d containsString:@"YCbCr422"] ? 100 : 200) + bits + ([d isEqualToString:is] ? 0.7 : 0);
        else score += 500 - bits;   // (more than came up: the least of them)
        if ([d containsString:@"Dolby"] || [d containsString:@"DoVi"]) score -= 400;
        if (!best || score > bestScore) { best = m; bestScore = score; }
    }
    return best ?: base;
}
// The rates a display offers at the size it has, whole numbers, the highest first; and whether it has an HDR mode of that size. Pure.
static NSArray<NSNumber *> *XModeRates(NSArray *modes, long w, long h, BOOL *hdr) {
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    NSMutableSet *all = [NSMutableSet set]; BOOL any = NO;
    for (id m in modes) {
        if (len(m, sw) != w || len(m, sh) != h) continue;
        int hz = (int)round(XModeHz(m));
        if (MSBDExt15RateOK(hz)) [all addObject:@(hz)];
        if (XModeDescIsHDR([m description])) any = YES;
    }
    if (hdr) *hdr = any;
    return [[all allObjects] sortedArrayUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) { return [b compare:a]; }];
}
// iPadOS lists PQ modes for a display without HDR too. What it says of the display itself (15.6.1: "HDR10, SDR" for an HDR TV): NO only when that is SDR
// alone; no answer = the modes decide.
static BOOL XModeSaysHDR(id tv) {
    id all = XCall(tv, @"supportedHDRModes");
    if (![all respondsToSelector:@selector(count)] || ![all conformsToProtocol:@protocol(NSFastEnumeration)] || ![all count]) return YES;
    for (id m in all) if (![[m description] isEqualToString:@"SDR"]) return YES;
    return NO;
}
static double gModeWasHz; static int gModeWasHDR = -1; static NSString *gModeWas;   // what the display had before a try that nobody kept (its rate, its range, that very mode): asked for until it is unplugged
static NSDictionary *XModeKept(void) { NSDictionary *d = XTVPrefDict(CFSTR(MSBD_TV_MODE_KEY))[XTVDisplayKey()]; return [d isKindOfClass:[NSDictionary class]] ? d : nil; }
static void XModeWant(double *hz, int *hdr) {   // what is asked for now: the try, else what was kept, else what was there before a try
    NSDictionary *d = gModeTry ?: XModeKept(); id r = d[@"hz"], h = d[@"hdr"];
    *hz = [r isKindOfClass:[NSNumber class]] ? [r doubleValue] : gModeWasHz;
    *hdr = [h isKindOfClass:[NSNumber class]] ? [h boolValue] : gModeWasHDR;
}
static void XModeKeep(NSDictionary *choice) {
    NSMutableDictionary *all = [NSMutableDictionary dictionaryWithDictionary:XTVPrefDict(CFSTR(MSBD_TV_MODE_KEY)) ?: @{}];
    all[XTVDisplayKey()] = choice;
    CFPreferencesSetValue(CFSTR(MSBD_TV_MODE_KEY), (__bridge CFDictionaryRef)all, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// The mode the display came with (gTVFirstDesc) and its rate, which a description does not have. While a rate or HDR is tried or kept both are written
// down ("<display>\t<mode>\t<Hz>"), so a SpringBoard that starts again does not take the chosen mode for it; gone with the cable.
static double gTVFirstHz;
static NSString *XModeFirstRecord(void) {
    id s = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("ext15FirstMode"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return [s isKindOfClass:[NSString class]] ? s : nil;
}
static void XModeFirstWrite(NSString *note) {   // (nil: gone)
    NSString *was = XModeFirstRecord();
    if (note == was || [note isEqualToString:was]) return;
    CFPreferencesSetValue(CFSTR("ext15FirstMode"), (__bridge CFStringRef)note, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static void XModeFirstNote(void) { if (gTVFirstDesc && gTVFirstHz > 0) XModeFirstWrite([NSString stringWithFormat:@"%@\t%@\t%.3f", XTVDisplayKey(), gTVFirstDesc, gTVFirstHz]); }
static void XModeFirst(id cur) {   // the first look at a display, before XApplyResolution takes the mode it has now for the one it came with
    if (gTVFirstDesc) return;
    NSArray<NSString *> *note = [XModeFirstRecord() componentsSeparatedByString:@"\t"];
    if (note.count != 3 || ![note[0] isEqualToString:XTVDisplayKey()] || [note[2] doubleValue] <= 0) {
        gTVFirstHz = XModeHz(cur);
        if (!XResBefore() && XModeKept()) { gTVFirstDesc = [cur description]; XModeFirstNote(); }   // (what was kept is asked for next)
        return;
    }
    gTVFirstDesc = note[1]; gTVFirstHz = [note[2] doubleValue];
    if (XResBefore()) { gModeWasHz = gTVFirstHz; XResSetBefore(nil); }   // (SpringBoard ended in the middle of a try: that rate again)
}
static void XModeForget(void) { gModeWas = nil; gModeWasHz = 0; gModeWasHDR = -1; gTVFirstHz = 0; XModeFirstWrite(nil); }
// The mode asked for in the end: `base` (the resolution rules' mode, else the one now) while no rate and no range is chosen or tried. The one now when it
// is what is asked for already: a kept choice asks once. For the way back exactly the mode from before the try. Else the rule's.
static id XModeTuned(NSArray *modes, id base, id cur, double hz, int hdr) {
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    if (![base respondsToSelector:sw] || (hz <= 0 && hdr < 0)) return base;
    double rate = hz > 0 ? hz : XModeHz(base); BOOL range = hdr < 0 ? XModeDescIsHDR([base description]) : hdr > 0;
    if (len(cur, sw) == len(base, sw) && len(cur, sh) == len(base, sh) && fabs(XModeHz(cur) - rate) < 0.6 && XModeDescIsHDR([cur description]) == range) return cur;
    double most = 0;
    for (id m in modes) {
        NSString *d = [m description];
        if (gModeWas && hdr == gModeWasHDR && fabs(rate - gModeWasHz) < 0.6 && [d isEqualToString:gModeWas] && fabs(XModeHz(m) - gModeWasHz) < 0.01 && len(m, sw) == len(base, sw) && len(m, sh) == len(base, sh)) return m;
        if (most <= 0 && [d isEqualToString:gTVFirstDesc] && fabs(XModeHz(m) - gTVFirstHz) < 0.6) most = XModeSends(m);
    }
    return XModeFor(modes, base, hz, hdr, most);
}
// What the display offers and has, for Settings' two rows (written when it changed only, then said).
static void XModeSay(void) {
    id tv = XModeDisplay(), cur = XCall(tv, @"currentMode");
    if (!cur) return;
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend; BOOL hdr = NO, is = XModeDescIsHDR([cur description]);
    NSArray *rates = XModeRates(XCall(tv, @"availableModes"), len(cur, NSSelectorFromString(@"width")), len(cur, NSSelectorFromString(@"height")), &hdr);
    NSDictionary *now = @{ @"id": XTVDisplayKey(), @"rates": rates, @"hz": @((int)round(XModeHz(cur))), @"canHDR": @(hdr && (is || XModeSaysHDR(tv))), @"hdr": @(is) };
    if ([now isEqualToDictionary:XTVPrefDict(CFSTR(MSBD_TV_MODES_KEY)) ?: @{}]) return;
    CFPreferencesSetValue(CFSTR(MSBD_TV_MODES_KEY), (__bridge CFDictionaryRef)now, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    notify_post(MSBD_EXT15_RES_CHANGED);
}
#else
static void XModeKeep(NSDictionary *choice) {}
static void XModeFirst(id cur) {}
static void XModeForget(void) {}
static void XModeSay(void) {}
#endif
static BOOL gResSameSize;   // the mode asked for last has the size of the one before: the desktop does not wait for it
static BOOL XApplyResolution(void) {   // YES when a mode change was asked (the desktop rebuilds itself when it lands)
    id tv = XModeDisplay();
    if (!tv) { XL(@"[ext15] resolution: no TV display"); return NO; }
    id cur = XCall(tv, @"currentMode");
    long cw = cur ? ((long (*)(id, SEL))objc_msgSend)(cur, NSSelectorFromString(@"width")) : 0;
    NSUInteger nModes = [XCall(tv, @"availableModes") count];
    if (cw <= 0 || !nModes) { XL(@"[ext15] resolution: TV mode not readable yet (%@, %ld wide, %lu modes)", cur, cw, (unsigned long)nModes); return NO; }   // (right after SpringBoard starts the mode can read as nothing yet)
    BOOL want1080 = XWants1080();
    id pref = XCall(tv, @"preferredMode");   // (-[CADisplay preferredMode] is in iPadOS 15.6.1's QuartzCore; XCall asks respondsToSelector: first)
    id own = pref; pref = XResPreferred(XCall(tv, @"availableModes"), pref);
    XModeFirst(cur);
    if (!gTVFirstDesc) { gTVFirstDesc = XResBefore() ?: [cur description]; XResSetBefore(nil); }
    XL(@"[ext15] resolution check: current %ld wide, preferred %@, want %@", cw, pref ?: @"none", want1080 ? @"1080p" : @"full");
    SEL sw = NSSelectorFromString(@"width"), sh = NSSelectorFromString(@"height");
    long (*len)(id, SEL) = (long (*)(id, SEL))objc_msgSend;
    BOOL atPref = [pref respondsToSelector:sw] && [pref respondsToSelector:sh] && len(pref, sw) == cw && len(pref, sh) == len(cur, sh);
    // (gTVOrigDesc: this TV's own full-resolution mode as first seen, i.e. at its preferred size: the way back is exactly that mode -- 17:08 the
    //  way back picked the 1080p mode's RGB format at 4K, which may exceed the HDMI link's bandwidth. Per TV: forgotten at the unplug, so a second
    //  TV is never asked for the first TV's mode.)
    if (!gTVOrigDesc && atPref) gTVOrigDesc = [cur description];
    NSString *why = nil;
    id want = XResPick(XCall(tv, @"availableModes"), cur, pref, want1080, gTVOrigDesc, &why);
    NSString *home = XResHome(XCall(tv, @"availableModes"), cur, gTVFirstDesc), *key = [NSString stringWithFormat:@"%@ %@", XTVDisplayKey(), gTVFirstDesc];
    BOOL twin = gResTry < 0 && !gModeTry && ![home isEqualToString:gTVFirstDesc];   // (an SDR twin that nobody is asked about; a choice being tried has its question)
    NSString *note = twin ? XResSDRAsk(XResSDRNote(), key) : nil, *base = twin && !note ? gTVFirstDesc : home;
    if (!XResChosen() && pref == own) { want = XResFirst(XCall(tv, @"availableModes"), cur, base); why = want ? @"nothing chosen: the mode it came with, or its SDR twin" : @"nothing chosen: the mode stays"; }
    else if (base != home && [[want description] isEqualToString:home]) { want = XResFirst(XCall(tv, @"availableModes"), cur, base); why = @"this display did not take its SDR twin: the mode it came with"; }
#if MSBD_TV_MODES
    double hz = 0; int hdr = -1; XModeWant(&hz, &hdr);
    id tuned = XModeTuned(XCall(tv, @"availableModes"), want ?: cur, cur, hz, hdr);
    if (tuned != (want ?: cur)) { want = [[tuned description] isEqualToString:[cur description]] && fabs(XModeHz(tuned) - XModeHz(cur)) < 0.01 ? nil : tuned; why = [NSString stringWithFormat:@"%.0f Hz, HDR %d chosen", hz, hdr]; }
#endif
    if (!want) { XL(@"[ext15] resolution: no switch (%@)", why); return NO; }
    if (gTVLastModeAsk > 0 && CACurrentMediaTime() - gTVLastModeAsk < 5) return NO;   // (a switch that does not land never holds the desktop back)
    gTVLastModeAsk = CACurrentMediaTime();
    gResSameSize = len(want, sw) == cw && len(want, sh) == len(cur, sh);
    XL(@"[ext15] resolution: TV mode %@ -> %@ (%@)", cur, want, why);
    if (note && [[want description] isEqualToString:home]) {
        XResSetSDRNote(note); unsigned plug = gResPlug;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XResSDRLook(key, plug); });
    }
    @try { ((void (*)(id, SEL, id))objc_msgSend)(tv, @selector(setCurrentMode:), want); } @catch (NSException *e) { XL(@"[ext15] setCurrentMode threw %@", e); return NO; }
    return YES;
}
BOOL MSBExt15Res1080(void);
BOOL MSBExt15Res1080(void) {   // (the Display menu's tick: the choice; none made: 1080p when that is what the display has now)
    if (XResChosen()) return XWants1080();
    UIScreen *ext = XExternalScreen();
    return ext && ext.bounds.size.width == 1920;
}

// ---------- a resolution is tried first ----------
// A display can take a mode and still show nothing (its own limits, a converter, a cable), and nothing on the iPad can see that. So a resolution
// chosen in the Display menu is tried first: the iPad asks whether to keep it, the display says so too, and with no answer in kResSeconds the one
// before comes back. Only a kept choice is stored, so a pulled cable in the middle also ends with the one before. Nothing is asked when
// the display's mode does not change, or for the way back to the choice that was kept. The clock (one look a second) runs only while a choice is
// tried. The rules: tools/test-ext15resask.sh runs these very functions.
#define kResSeconds 20
static BOOL XResTrying(void) { return gResTry >= 0 || gModeTry; }
static CFTimeInterval gResUntil;   // when the choice being tried goes back by itself
static unsigned gResRound;         // (each try's own clock: an older one ends at its next look)
static UIWindow *gResAlert; static UILabel *gResNote;   // the iPad's question, the display's line
static void XResKeep(BOOL on) {
    XResSetSDRNote(nil);
    CFPreferencesSetValue(CFSTR("ext15Resolution"), (__bridge CFStringRef)(on ? @"1080" : @"4k"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static void XResHide(void) {
    UIWindow *w = gResAlert; gResAlert = nil;
    if (w) { if (w.rootViewController.presentedViewController) [w.rootViewController dismissViewControllerAnimated:NO completion:nil]; w.hidden = YES; }
    [gResNote removeFromSuperview]; gResNote = nil;
}
// The link did not come up in the mode that was tried: iPadOS then has no modes left for the display and reads them again only at the next plug-in.
// Nothing in SpringBoard can ask for another one, so the iPad says what to do.
static BOOL XResNoModes(void) {
    if (!XExternalScreen()) return NO;
    for (id d in XCADisplays()) if ((XBool(d, @"isExternal") || [XCall(d, @"name") isEqualToString:@"TVOut"]) && [XCall(d, @"availableModes") count]) return NO;
    return YES;
}
static void XResSayReplug(void) {
    XL(@"[ext15] the display has no modes left: it must be plugged in again");
    if (MSBDAlertBusy(nil) || MSBDAlertLockedOrCovered()) return;
    UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0);
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"The External Display Did Not Take This Resolution"
                                                               message:@"Unplug its cable from the iPad and plug it in again. The resolution before comes back." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { w.hidden = YES; }]];
    [w.rootViewController presentViewController:a animated:YES completion:nil];
    MSBDAlertCloseOnLock(w, nil);
}
static void XResForget(NSString *why) {   // (the display is gone: the choice kept before stands, and no mode is asked for)
    gTVFirstDesc = nil; XResSetBefore(nil); gResPlug++; XModeForget();   // (the next one has its own)
#if MSBD_TV_ROTATION
    if (gTurnTry >= 0) { gTurnTry = -1; XResHide(); }
#endif
    if (!XResTrying()) return;
    gResTry = -1; gModeTry = nil; XResHide();
    XL(@"[ext15] the resolution being tried is forgotten (%@)", why);
}
#if MSBD_TV_ROTATION
static BOOL XTurnEnd(BOOL keep, NSString *why);
#endif
static void XResEnd(BOOL keep, NSString *why) {
#if MSBD_TV_ROTATION
    if (XTurnEnd(keep, why)) return;
#endif
    if (!XResTrying()) return;
    BOOL on = gResTry == 1; NSDictionary *mode = gModeTry;
    gResTry = -1; gModeTry = nil; XResHide(); XResSetBefore(nil);
    XL(@"[ext15] resolution %@ %@ (%@)", mode ?: on ? @"1920 x 1080" : @"full", keep ? @"kept" : @"not kept: the one before comes back", why);
    if (keep) { if (mode) XModeKeep(mode); else XResKeep(on); notify_post(MSBD_EXT15_RES_CHANGED); return; }
    notify_post(MSBD_EXT15_RES_CHANGED);
    gTVLastModeAsk = 0;   // (the way back never waits)
    if (!XApplyResolution() && XResNoModes()) XResSayReplug();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XModeSay(); });   // (Settings shows what came back)
}
static void XResShow(int left) {   // the question on the iPad, the line on the display; asked again every second for the seconds left
    NSString *text = [NSString stringWithFormat:@"If the external display shows no picture, wait: the %@ before comes back in %d second%@.", gModeTry ? @"setting" : @"resolution", left, left == 1 ? @"" : @"s"];
    NSString *what = gModeTry ? @"setting" : @"resolution", *title = gModeTry ? @"Keep This Setting?" : @"Keep This Resolution?";
#if MSBD_TV_ROTATION
    if (gTurnTry >= 0) {
        int kept = XTurnKept(); what = @"rotation"; title = @"Keep This Rotation?";
        text = [NSString stringWithFormat:@"If you do not answer, the display goes back to %@ in %d second%@.", kept ? [NSString stringWithFormat:@"%d\u00b0", kept * 90] : @"Standard", left, left == 1 ? @"" : @"s"];
    }
#endif
    if (!gResAlert && !gOnTV && !MSBDAlertBusy(nil) && !MSBDAlertLockedOrCovered()) {   // (with the pointer on the display the iPad's alert would take it away: once it is back)
        UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 10.0);
        UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:text preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Go Back" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) { if (gResAlert == w) XResEnd(NO, @"Go Back"); }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Keep" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) { if (gResAlert == w) XResEnd(YES, @"Keep"); }]];
        gResAlert = w;
        [w.rootViewController presentViewController:a animated:YES completion:nil];
        MSBDAlertCloseOnLock(w, ^{ if (gResAlert == w) gResAlert = nil; });   // (the clock goes on: no answer)
    } else if ([gResAlert.rootViewController.presentedViewController isKindOfClass:[UIAlertController class]]) {
        ((UIAlertController *)gResAlert.rootViewController.presentedViewController).message = text;
    }
    if (!gTVRoot) return;
    CGFloat k = XTVScale();
    if (gResNote.superview != gTVRoot) {   // (a desktop built again for the new size: a new line)
        [gResNote removeFromSuperview];
        UILabel *l = gResNote = [UILabel new];
        l.font = [UIFont systemFontOfSize:15 * k weight:UIFontWeightMedium]; l.textColor = UIColor.whiteColor; l.textAlignment = NSTextAlignmentCenter;
        l.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.85]; l.layer.cornerRadius = 10 * k; l.clipsToBounds = YES;
        [gTVRoot addSubview:l];
    }
    gResNote.text = [NSString stringWithFormat:@"Keep this %@? Answer on the iPad (%d)", what, left];
    CGSize sz = [gResNote sizeThatFits:CGSizeMake(1000 * k, 100 * k)], tv = gTVRoot.bounds.size;
    gResNote.frame = CGRectMake((tv.width - sz.width) / 2 - 14 * k, tv.height * 0.2, sz.width + 28 * k, sz.height + 14 * k);
    [gTVRoot bringSubviewToFront:gResNote];
}
static void XResLook(unsigned round) {
    if (!XResTrying() || round != gResRound) return;
    double left = gResUntil - CACurrentMediaTime();
    if (left <= 0) { XResEnd(NO, @"no answer"); return; }
    if (left < kResSeconds - 4 && XResNoModes()) { XResEnd(NO, @"the display did not take it"); return; }   // (4 s: a mode change that works has landed by then)
    XModeSay();
    XResShow((int)ceil(left));
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XResLook(round); });
}
void MSBExt15SetRes1080(BOOL on);
void MSBExt15SetRes1080(BOOL on) {
#if MSBD_TV_ROTATION
    XTurnEnd(NO, @"a resolution was chosen");
#endif
    XResHide(); XResSetBefore(nil); gModeTry = nil;
    gResTry = on != XResKept() ? on : -1; gResRound++;
    XL(@"[ext15] Display menu: resolution %@%@", on ? @"1920 x 1080" : @"full (the TV's preferred mode)", gResTry < 0 ? @" (the one kept)" : @"");
    gTVLastModeAsk = 0;   // (asked for by hand)
    BOOL changes = XApplyResolution();
    if (gResTry < 0) return;
    if (!changes) { gResTry = -1; XResKeep(on); return; }   // (the display's mode stays as it is: nothing to confirm)
    XResSetBefore(gTVFirstDesc);
    gResUntil = CACurrentMediaTime() + kResSeconds;
    XResLook(gResRound);
}
#if MSBD_TV_MODES
// Settings' Refresh Rate and High Dynamic Range (hz 0 / hdr -1: that one as it is), tried and kept the same way.
static void XModeTake(double hz, int hdr) {
    id cur = XCall(XModeDisplay(), @"currentMode");
    if (!cur) return;
#if MSBD_TV_ROTATION
    XTurnEnd(NO, @"another setting was chosen");
#endif
    XResHide(); XResSetBefore(nil); gResTry = -1; gResRound++;
    if (!gModeTry) { gModeWas = [cur description]; gModeWasHz = XModeHz(cur); gModeWasHDR = XModeDescIsHDR([cur description]); }   // (one chosen while another is tried: back to before both)
    NSMutableDictionary *want = [NSMutableDictionary dictionaryWithDictionary:gModeTry ?: XModeKept() ?: @{}];
    if (hz > 0) want[@"hz"] = @((int)round(hz));
    if (hdr >= 0) want[@"hdr"] = @(hdr > 0);
    gModeTry = want; gTVLastModeAsk = 0;   // (asked for by hand)
    XModeFirstNote();
    XL(@"[ext15] Settings: %@", want);
    if (!XApplyResolution()) {   // (the display's mode stays as it is: nothing to confirm; kept when that is what was asked for)
        gModeTry = nil;
        if ((hz <= 0 || fabs(XModeHz(cur) - hz) < 0.6) && (hdr < 0 || XModeDescIsHDR([cur description]) == (hdr > 0))) XModeKeep(want);
        return;
    }
    XResSetBefore(gTVFirstDesc);
    gResUntil = CACurrentMediaTime() + kResSeconds;
    XResLook(gResRound);
}
#endif

#if MSBD_TV_ROTATION
// ---------- a rotation is tried first ----------
// Settings > Displays > Rotation: the desktop is built again standing, the same question is asked with the same clock and window as above, and without
// an answer it goes back to the rotation that was kept. The display's own mode does not change.
static BOOL XTVFollowMode(NSString *how);
static CFTimeInterval gTurnAt;
static BOOL XTurnEnd(BOOL keep, NSString *why) {   // NO: none was being tried
    if (gTurnTry < 0) return NO;
    int turn = gTurnTry; gTurnTry = -1; XResHide();
    XL(@"[ext15] rotation %d: %@ (%@)", turn * 90, keep ? @"kept" : @"not kept: the one before comes back", why);
    if (keep) {
        NSMutableDictionary *all = [NSMutableDictionary dictionaryWithDictionary:XTVPrefDict(CFSTR(MSBD_TV_TURNS_KEY)) ?: @{}];
        all[XTVDisplayKey()] = @(turn);
        CFPreferencesSetValue(CFSTR(MSBD_TV_TURNS_KEY), (__bridge CFDictionaryRef)all, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    } else XTVFollowMode(@"a rotation that was not kept");
    notify_post(MSBD_EXT15_RES_CHANGED);
    return YES;
}
static void XTurnLook(unsigned round) {
    if (gTurnTry < 0 || round != gResRound) return;
    double secs = CACurrentMediaTime() - gTurnAt;
    if (MSBDTVTurnNow(XTurnKept(), gTurnTry, 0, secs, XExternalScreen() != nil) != gTurnTry) { XTurnEnd(NO, @"no answer"); return; }
    XResShow((int)ceil(MSBD_TV_TURN_SECONDS - secs));
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XTurnLook(round); });
}
static void XTurnTake(int turn) {
    if (XResTrying()) XResEnd(NO, @"a rotation was chosen");
    XResHide(); gResRound++;
    gTurnTry = turn != XTurnKept() ? turn : -1;   // (back to the one that was kept: nothing to ask)
    XL(@"[ext15] Settings: rotation %d%@", turn * 90, gTurnTry < 0 ? @" (the one kept)" : @"");
    XTVFollowMode(@"a rotation");
    notify_post(MSBD_EXT15_RES_CHANGED);
    if (gTurnTry < 0) return;
    gTurnAt = CACurrentMediaTime();
    XTurnLook(gResRound);
}
#endif

// ---------- several apps on the TV desktop, and moving them between the screens ----------
// tvadd_<bundle>: the app's scene moves to the TV (TV display configuration, orientation 1, a window-sized frame in TV points), its iPad window
// is hidden (our minimize), and it is hosted in its own box with a title strip on the TV desktop, cascaded. tvback_<bundle>: back to the iPad
// (display, frame and orientation as before; its iPad window comes back). tvlist: what is on the TV.
void MSBExt15StageMinimize(NSString *bundle, BOOL minimize);
BOOL MSBExt15HasIPadWindow(NSString *bundle);   // (StatusBar.x: the app has a window of the window engine on the iPad, shown or hidden)
@interface MSBExt15TVApp : NSObject
@property (nonatomic, strong) id scene, presenter, oldDisplay, tvDisplay;
@property (nonatomic, strong) UIView *box;
@property (nonatomic) CGRect oldFrame, tvFrame;
@property (nonatomic) double k;             // (the TV's pixels for one point of the app's scene: the desktop's scale; an app that can only be full screen keeps its own -- XAppScale)
@property (nonatomic) long oldOrientation, oldIPadOrientation;   // (the scene's orientation when it left the iPad, and the iPad's own then: XTVBackOrientation)
@property (nonatomic) BOOL oldForeground;   // (was the scene in the foreground when it went to the TV: NO for an app first opened ON the TV -- XTVBackOpens)
@property (nonatomic) BOOL leaving;         // (red or Move to iPad was asked for: the window's picture is on its way out, the rest follows it -- XTVPictureFirst)
@property (nonatomic, strong) NSNumber *quits;   // (its window closes and the app is quit after it: the process that is meant, 0: none runs, XTVClose)
@property (nonatomic) BOOL external;
@property (nonatomic) BOOL minimized;       // (in the Dock, or on its way there: XAnimateMinimize)
@property (nonatomic) int desk;             // the display's desktop it is on, 0 the first one (Ext15Desks.h); on one that is not shown its box is hidden
@property (nonatomic, strong) UIView *picture;   // its content as it was put away with its desktop: over the app until the app has drawn itself again
@property (nonatomic) CFTimeInterval shownAt;    // (since when it is asked for again)
@property (nonatomic) int awayTries;        // its window is put away and its scene was sent to the background this many times without staying there (XTVAwayAgain)
@property (nonatomic) int emptyTicks;       // an app's own TV scene: how many 1 s readings in a row found nothing in it (XOwnTVSceneEmptyTicks)
@property (nonatomic) CGRect unzoomedBox;   // green light: the frame to go back to (CGRectZero = not zoomed)
@property (nonatomic) CGRect tiledBox, untiledBox;   // a half, a quarter or Fill (the Window menu, a drag to an edge, the window keys) put the window at tiledBox from untiledBox: dragged away, or with Return to Previous Size, it gets that back (CGRectZero: nothing kept)
@property (nonatomic) CGRect filledBox, backBox;   // Fill or Zoom put the window at filledBox from backBox: a second double-click goes back there (CGRectZero: nothing kept)
@property (nonatomic) BOOL fullScreen;      // a full-screen-only app (UIRequiresFullScreen, games) filling the whole TV (no title strip / lights)   // the app's OWN external-display scene shown in a box (tvext_): never re-configured by us
@end
@implementation MSBExt15TVApp
@end
static void XDeskBring(MSBExt15TVApp *a);   // (Ext15Desks.h)
static NSMutableDictionary<NSString *, MSBExt15TVApp *> *gTVApps;   // (declared above for XAllOff)
static BOOL XTVTookItsWindow(NSString *bundle) { MSBExt15TVApp *a = gTVApps[bundle]; return a && !a.external; }   // (the very scene the iPad showed is on the TV now)
static CGFloat XAppScale(MSBExt15TVApp *a) { return a.k > 0 ? a.k : XTVScale(); }
static NSMutableDictionary<NSString *, NSValue *> *gTVRememberedFrames;   // each app's last TV window frame (until the next respring)
static NSMutableDictionary<NSString *, NSNumber *> *gTVRememberedPoints;   // ... and the desktop's width in points then (MSBDTVFrameConvert)
static NSMutableDictionary<NSString *, NSDictionary *> *gTVPlaces;   // ... and its places at the desktop's other sizes (MSBDTVPlaces; until the next respring)
// A TV window's scene view sits UNDER its title strip: the strip's 24 pt (x the TV scale) are ours always (none in full screen). 58n (KT,
// 4 Dec 14:54): Notes reopened from the TV Dock sent its own full-iPad-size update ({{0, 0}, {834, 1194}}, orientation 3) right after its
// launch on the TV; the guard below put the TV geometry back into the settings, but the scene's view was then found at the top of its box,
// over the strip -- no lights, and clicks on them went into Notes. Whatever moves it there (the update's own layout pass after the guard has
// run), the view is put back by the same rule every placement of ours uses (XTVAdd, XTVSetBoxFrame, the live resize): right after such an
// update, and at the desktop's 1 s look. Pure (tools/test-ext15r6.sh).
static CGPoint XSceneViewCenter(CGSize scene, double k, double title) { return CGPointMake(scene.width * k / 2, title + scene.height * k / 2); }
static BOOL XSceneViewMisplaced(CGPoint center, CGSize bounds, CGPoint wantCenter, CGSize wantSize) {
    return fabs(center.x - wantCenter.x) > 0.5 || fabs(center.y - wantCenter.y) > 0.5 || fabs(bounds.width - wantSize.width) > 0.5 || fabs(bounds.height - wantSize.height) > 0.5;
}
#define kXTVTitle 24.0   // a TV window's title strip, points: the iPad's title bar (kStageBarHeight)
static MSBExt15TVApp *gResizeApp;   // (a TV window being resized by its corner: its scene view follows at the drag's end)
static void XTVKeepSceneUnderStrip(NSString *bundle, NSString *why) {
    MSBExt15TVApp *a = bundle ? gTVApps[bundle] : nil;
    if (!a || a.external || a.leaving || !a.box || a == gResizeApp) return;
    UIView *pv = XCall(a.presenter, @"presentationView");
    if (![pv isKindOfClass:[UIView class]] || pv.superview != a.box) return;
    CGFloat k = XAppScale(a), title = a.fullScreen ? 0 : kXTVTitle * k;
    CGSize s = a.tvFrame.size; CGPoint want = XSceneViewCenter(s, k, title);
    if (s.width < 1 || s.height < 1) return;
    if (!XSceneViewMisplaced(pv.center, pv.bounds.size, want, s) && CGAffineTransformEqualToTransform(pv.transform, CGAffineTransformMakeScale(k, k))) return;
    static int n = 0; if (n++ < 40) XL(@"[ext15] %@'s scene view was at %@ (size %@) after %@: put back under its title strip at %@", bundle, NSStringFromCGPoint(pv.center), NSStringFromCGSize(pv.bounds.size), why, NSStringFromCGPoint(want));
    pv.transform = CGAffineTransformIdentity; pv.bounds = CGRectMake(0, 0, s.width, s.height);
    pv.transform = CGAffineTransformMakeScale(k, k); pv.center = want;
}
// A TV window looks like the iPad's (Aerial's, MSBDLegacyEngines.x DMStyleStage / DMAerial5Theme): our plain 24 pt title bar, light or dark with the
// iPad, 12 pt continuous corners and a hairline (a whole pixel) over the app, no shadow, everything at the TV's scale. Full screen: black, square, no hairline.
static BOOL XIPadDark(void) { return [UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark; }
static void XBoxLook(UIView *box, BOOL fs) {
    CGFloat k = XTVScale(); BOOL dark = XIPadDark();
    box.backgroundColor = fs ? UIColor.blackColor : [UIColor colorWithWhite:dark ? 0.19 : 0.91 alpha:1];
    box.layer.cornerRadius = fs ? 0 : 12 * k; box.layer.cornerCurve = kCACornerCurveContinuous;
    box.layer.borderWidth = fs ? 0 : MAX(1, round(0.5 * k)); box.layer.borderColor = (dark ? [UIColor colorWithWhite:1 alpha:0.16] : [UIColor colorWithWhite:0 alpha:0.14]).CGColor;
}
static void XBoxLooksFollow(void) {   // (from the 1 s watch: Light / Dark switched on the iPad; one comparison, nothing else)
    static int was = -1; int now = XIPadDark();
    if (was == now) return;
    was = now;
    for (NSString *b in gTVApps) XBoxLook(gTVApps[b].box, gTVApps[b].fullScreen);
}
static BOOL gExt15Updating;   // our own scene updates pass the TV-geometry guard below
BOOL MSBExt15Updating(void) { return gExt15Updating; }   // (and Zetsu's frame rule, DMZetsuFlexSettings)
static CFTimeInterval gCycleUntil;   // XCycleApp: the guard stands aside (the app must really go to the background once)
// One scene's settings changed. A scene that is gone or no longer valid is left alone, and an exception from FrontBoard (a scene that died
// between the check and the call, a settings object without one of the setters) ends here: every caller is in the middle of moving a window
// (to the TV, back to the iPad, at the unplug), and the rest of that move must still run. NO = nothing was changed.
static BOOL XUpdateScene(id scene, void (^edit)(id m)) {
    SEL upd = NSSelectorFromString(@"updateSettings:withTransitionContext:");
    if (!scene || ![scene respondsToSelector:upd]) return NO;
    if ([scene respondsToSelector:NSSelectorFromString(@"isValid")] && !XBool(scene, @"isValid")) { XL(@"[ext15] scene %@ is no longer valid: not updated", XCall(scene, @"identifier")); return NO; }
    BOOL ok = NO;
    gExt15Updating = YES;
    @try {
        id m = [XCall(scene, @"settings") mutableCopy];
        if (m) {
            edit(m);
            Class ctxClass = objc_getClass("UIApplicationSceneTransitionContext");
            ((void (*)(id, SEL, id, id))objc_msgSend)(scene, upd, m, ctxClass ? [ctxClass new] : nil);
            ok = YES;
        }
    } @catch (NSException *e) { XL(@"[ext15] scene %@ update threw %@", XCall(scene, @"identifier"), e); }
    @finally { gExt15Updating = NO; }
    return ok;
}
// A scene on the TV desktop takes its geometry (display, frame, orientation) only from the TV desktop. ROOT CAUSE seen 29 Sep 07:35 (scenestack):
// Aerial.dylib's layout pass writes every stage's scene frame -- including the minimized stage of an app whose scene now lives on the TV -- when
// another app opens on the iPad, and SpringBoard follows with the same frame: the TV window shrank to the iPad window's 931x651. Aerial is closed
// source, so the rule sits where every write enters (FBScene updateSettings hooks in StatusBar.x): other writers keep everything else
// (foreground, etc.), the TV geometry is put back in the same update. Called for every scene update: returns at once when nothing is on the TV.
BOOL MSBExt15BundleOnTV(NSString *bundle);   // (StatusBar.x: the iPad engines leave a scene that lives on the TV alone)
BOOL MSBExt15BundleOnTV(NSString *bundle) { return bundle.length && gTVApps[bundle] != nil; }
id MSBExt15TVSceneSettings(id scene, id settings);
// The scene shown on the TV is in the foreground exactly while its window is: put away (in the Dock) it goes to the background, as the app of a window
// minimized on the iPad does (DMSyncMinimizedScenes) -- it went on running and drawing there. For an app's own TV scene (Move to iPad, the yellow
// button) that is as when the display is gone, and the app draws on the iPad again; without that the TV showed the desktop and the iPad the app's
// "the picture is on the TV" page, black. The app's other scenes are iPadOS's business then. 1 / 0: this foreground state; -1: not our business.
// Pure (tools/test-ext15r8.sh).
static int XTVSceneForeground(BOOL thisIsIt, BOOL putAway, BOOL locked) {
    if (locked) return -1;
    if (putAway) return thisIsIt ? 0 : -1;
    return 1;
}
// Apps a person sent to the iPad (Move to iPad). iPadOS gives the app in front on the iPad a TV scene of its own, so a launcher or a game that uses
// one was back on the TV half a second later. That scene stays in the background until the app is asked for on the TV again (the TV's Dock, Move
// to <display>) or has ended.
static NSMutableSet<NSString *> *gTVSentToIPad;
static void XTVSentToIPad(NSString *bundle, BOOL sent) {
    if (!bundle.length) return;
    if (!gTVSentToIPad) gTVSentToIPad = [NSMutableSet set];
    if (sent) [gTVSentToIPad addObject:bundle]; else [gTVSentToIPad removeObject:bundle];
}
static id XTVSentSettings(NSString *sid, id settings) {   // the settings of an own TV scene that stays away; nil: not one
    if (!gTVWindow || !gTVSentToIPad.count || !XSceneIsOwnTV(sid) || !XBool(settings, @"isForeground")) return nil;
    for (NSString *b in gTVSentToIPad) {
        if (gTVApps[b] || !XSceneIsOf(sid, b)) continue;
        id m = [settings mutableCopy]; SEL fg = NSSelectorFromString(@"setForeground:");
        if (![m respondsToSelector:fg]) return nil;
        ((void (*)(id, SEL, BOOL))objc_msgSend)(m, fg, NO);
        static int n = 0; if (n++ < 30) XL(@"[ext15] %@ was moved to the iPad: its own TV scene stays in the background", b);
        return m;
    }
    return nil;
}
id MSBExt15TVSceneSettings(id scene, id settings) {
    if (gTVSentToIPad.count && settings) { NSString *i = nil; @try { i = XCall(scene, @"identifier"); } @catch (id e) {} id s = XTVSentSettings(i, settings); if (s) return s; }
    if (!gTVApps.count || gExt15Updating || !settings || CACurrentMediaTime() < gCycleUntil) return settings;
    NSString *sid = nil; @try { sid = XCall(scene, @"identifier"); } @catch (id e) {}
    for (NSString *bundle in gTVApps) {
        MSBExt15TVApp *a = gTVApps[bundle];
        if (a.scene != scene && !XSceneIsOf(sid, bundle)) continue;
        // An app shown on the TV desktop stays in the foreground while the iPad is unlocked (29 Sep 07:58: Home on the iPad sent PPSSPP to the
        // background and its TV window went empty). Every scene of the app (PPSSPP's TV scene and its iPad scene: UIKit makes an app active only
        // while a scene of it is).
        SEL fgSel = NSSelectorFromString(@"isForeground");
        BOOL locked = XBool(XCall(objc_getClass("SBLockScreenManager"), @"sharedInstance"), @"isUILocked");
        int want = XTVSceneForeground(a.scene == scene, a.box.hidden, locked);
        if (want >= 0 && [settings respondsToSelector:fgSel] && ((BOOL (*)(id, SEL))objc_msgSend)(settings, fgSel) != (want == 1)) {
            id m = [settings mutableCopy];
            if ([m respondsToSelector:NSSelectorFromString(@"setForeground:")]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setForeground:"), want == 1);
                settings = m;
                static int nf = 0; if (nf++ < 30) XL(@"[ext15] %@ is on the TV: kept in the %@ (scene %@)", bundle, want ? @"foreground" : @"background, its window is put away", sid);
            }
        }
        if (a.scene != scene || a.external || !a.tvDisplay) return settings;
        if (![settings respondsToSelector:NSSelectorFromString(@"frame")]) return settings;
        CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"frame"));
        long o = [settings respondsToSelector:NSSelectorFromString(@"interfaceOrientation")] ? ((long (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"interfaceOrientation")) : 1;
        id d = XCall(settings, @"displayConfiguration");
        BOOL sameDisplay = d == a.tvDisplay || [d isEqual:a.tvDisplay];
        if (CGRectEqualToRect(f, a.tvFrame) && o == 1 && sameDisplay) return settings;
        id m = [settings mutableCopy];
        if (![m respondsToSelector:NSSelectorFromString(@"setFrame:")]) return settings;
        ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"setDisplayConfiguration:"), a.tvDisplay);
        ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), a.tvFrame);
        ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), 1L);
        static int n = 0; if (n++ < 30) XL(@"[ext15] %@ is on the TV: an update from elsewhere (frame %@, orientation %ld, display %@) keeps the TV geometry %@", bundle, NSStringFromCGRect(f), o, sameDisplay ? @"TV" : @"OTHER", NSStringFromCGRect(a.tvFrame));
        NSString *kb = [bundle copy]; dispatch_async(dispatch_get_main_queue(), ^{ XTVKeepSceneUnderStrip(kb, @"an update from elsewhere"); });   // (58n: its view under the strip)
        return m;
    }
    return settings;
}
// tvadd_<bundle>_2: the scene gets a 2x copy of the TV's configuration (copyWithOverrideMode: + FBSDisplayMode _copyWithOverrideSize:scale:),
// i.e. a 4K TV becomes 1920x1080 pt @2x for the app (crisp), shown with a 2x transform in our 1x window. A scale between two whole ones (1.33, 1.5): the app
// draws at the next whole one and is shown a little smaller, sharp as well.
static id XTVConfigAtScale(double scale) {
    id cfg = XCall(XExternalScreen(), @"displayConfiguration");
    if (scale <= 1 || !cfg) return cfg;
    id mode = XCall(cfg, @"currentMode");
    CGSize px = mode ? ((CGSize (*)(id, SEL))objc_msgSend)(mode, NSSelectorFromString(@"pixelSize")) : CGSizeZero;
    id m2 = nil;   // (size in points: at 02:05, given pixels, it said 3840x2160@2x (7680x4320/2))
    @try { m2 = ((id (*)(id, SEL, CGSize, double))objc_msgSend)(mode, NSSelectorFromString(@"_copyWithOverrideSize:scale:"), CGSizeMake(round(px.width / scale), round(px.height / scale)), MSBDTVDrawScale(scale)); } @catch (NSException *e) { XL(@"[ext15] override mode threw %@", e); }
    id c2 = nil;
    @try { c2 = m2 ? ((id (*)(id, SEL, id))objc_msgSend)(cfg, NSSelectorFromString(@"copyWithOverrideMode:"), m2) : nil; } @catch (NSException *e) { XL(@"[ext15] override config threw %@", e); }
    XL(@"[ext15] TV configuration at %.2fx: mode %@ -> %@", scale, XShort(m2, 120), XShort(c2, 160));
    return c2 ?: cfg;
}
static NSString *XAppName(NSString *bundle) {   // the app's name for its TV window's title strip (bundle id if unknown)
    id app = nil;
    @try { app = ((id (*)(id, SEL, id))objc_msgSend)(XCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bundle); } @catch (id e) {}
    NSString *n = [app respondsToSelector:NSSelectorFromString(@"displayName")] ? XCall(app, @"displayName") : nil;
    return n.length ? n : bundle;
}
static void XTVDock(void); static BOOL XTVBringBack(NSString *bundle);
// The corner a TV Dock item's picture is cut with (58k). Pure (tools/test-ext15r5.sh). An app's icon comes shaped from the system: none. One
// of the Dock's own items (Launchpad, Downloads) is a square picture: the app icon corner. Finder was left out of that rule and shown as
// the bare square (KT's look, 3 Dec: "very square"); it is cut as MacDock says its picture needs (MSBDFinderDockPicture: a share of the
// side, or 0 for a picture that comes shaped), the same pick the iPad's Dock shows.
static double XDockIconCorner(BOOL special, BOOL finder, double finderRatio, double icon) {
    if (!special) return 0;
    if (finder) return finderRatio > 0 ? finderRatio * icon : 0;
    return icon * 0.2237;
}
static void XRefreshDock(void) {   // (only a Dock that exists is rebuilt: never brings a desktop back by itself)
    if (!gTVDock || !gTVWindow) return;
    dispatch_async(dispatch_get_main_queue(), ^{ if (gTVDock && gTVWindow) XTVDock(); });
}
BOOL MSBExt15NeedsFullScreen(NSString *bundle);   // (StatusBar.x: our engines' "can be a window" test, [fullscreenonly])
// Scene sizes for TV windows keep common video frames on whole pixels (owner 29 Sep 16:1x: black flickers at the BOTTOM and RIGHT edges of a
// playing video on the TV, invisible in render captures). A playing video can be scanned out as its own hardware plane, placed and scaled apart
// from the GPU-composited picture; with our 2x hosting on the 1x 4K screen a fractional video frame (883 pt wide -> a 16:9 player 496.69 pt
// tall) leaves a rounding gap at its bottom/right that flickers with every video frame. Width: a multiple of 16 pt (16:9 heights are then
// whole), height: a multiple of 4 pt. (The rounding itself happens in the render server -- Apple's, out of reach; this removes our fractions.)
static CGSize XSnapSceneSize(CGSize s) { CGFloat k = XTVScale(); return CGSizeMake(MSBDTVSnap(MAX(320, s.width), 16, k), MSBDTVSnap(MAX(240, s.height), 4, k)); }
static BOOL XPrefBool(CFStringRef key, BOOL fallback) {
    CFPropertyListRef v = CFPreferencesCopyValue(key, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : fallback;
    if (v) CFRelease(v);
    return on;
}
// Settings > External Display > "Full-Screen Apps Fill the Display" (pref extendFullScreen15, default ON): an app that cannot be a window opens
// full screen on the TV; off: it opens as a window like every other app.
static BOOL XWantsFullScreen(NSString *bundle) { return XPrefBool(CFSTR("extendFullScreen15"), YES) && MSBExt15NeedsFullScreen(bundle); }
static void XUpdateChrome(void);   // (the menu bar and Dock over a full-screen TV app, below)
static void XBoxLightsFollow(UIView *box, NSString *bundle);   // (with the lights, below)
// A remembered window frame (fractions of the desktop) that is the whole TV: not a window's frame. Pure (tools/test-ext15r2.sh).
static BOOL XTVFrameIsWholeTV(CGRect fractions) { return fractions.size.width >= 0.999 && fractions.size.height >= 0.999; }
static BOOL XTVFrameFractions(CGRect frame, CGSize desktop, CGRect *out); static BOOL XTVSizeStale(CGSize built, CGSize now); static BOOL XTVFollowMode(NSString *how);
static long XIPadOrientation(void);
#define XTV_NEW_W 0.46   // (a new window with no place of its own: this much of the desktop)
#define XTV_NEW_H 0.50
static CGRect XTVDesktopArea(void);
static CGRect XRectTimes(CGRect r, CGFloat s) { return CGRectMake(r.origin.x * s, r.origin.y * s, r.size.width * s, r.size.height * s); }
static void XTVLoadFrames(void) {   // (after a respring: from our preferences)
    if (gTVRememberedFrames) return;
    gTVRememberedFrames = [NSMutableDictionary dictionary];
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("ext15Frames"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v && CFGetTypeID(v) == CFDictionaryGetTypeID())
        [(__bridge NSDictionary *)v enumerateKeysAndObjectsUsingBlock:^(id k, id r, BOOL *stop) { if ([k isKindOfClass:[NSString class]] && [r isKindOfClass:[NSString class]]) gTVRememberedFrames[k] = [NSValue valueWithCGRect:CGRectFromString(r)]; }];
    if (v) CFRelease(v);
    gTVRememberedPoints = [NSMutableDictionary dictionary];
    [XTVPrefDict(CFSTR(MSBD_TV_FRAMES_POINTS_KEY)) enumerateKeysAndObjectsUsingBlock:^(id k, id n, BOOL *stop) { if ([k isKindOfClass:[NSString class]] && [n isKindOfClass:[NSNumber class]]) gTVRememberedPoints[k] = n; }];
}
// ROOT CAUSE of "Tips comes up black on the TV" (the owner, 22 Dec): the move gave the app its new display, scale, size and orientation in ONE scene
// update. From a narrow iPad window (half the screen) to a wide one on the TV its layout goes from compact to regular in the same step as its
// screen changes, and Tips' list never came back: only its title bar was drawn, and no scroll, click or new size healed it (22 Dec, 10 of 10).
// Each change alone was right: narrow to wide on the iPad, and a wide window to the TV. So the size goes first, on the display the app is still
// on, then the rest; the same on the way back. Pure (tools/test-ext15move.sh): the frame of that first step -- the wanted size as the person sees
// it, turned into the portrait coordinates a scene's frame has while the iPad is on its side. CGRectNull: the size stays, no step of its own.
static CGRect XSizeStepFrame(CGRect from, long orientation, CGSize want) {
    if (CGRectIsNull(from) || CGRectIsEmpty(from) || want.width < 1 || want.height < 1) return CGRectNull;
    if (orientation == 3 || orientation == 4) want = CGSizeMake(want.height, want.width);
    return CGSizeEqualToSize(from.size, want) ? CGRectNull : (CGRect){ from.origin, want };
}
static void XSizeStep(id scene, CGRect from, long orientation, CGSize want) {
    CGRect f = XSizeStepFrame(from, orientation, want);
    if (!CGRectIsNull(f)) XUpdateScene(scene, ^(id m) { ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), f); });
}
static void XTVAdd(NSString *bundle, double scale) {
    if (!gTVWindow) return;   // (an app that came up after the display was unplugged: never a bare window here, the desktop is built by XAutoDesktop alone)
    if (!gTVApps) gTVApps = [NSMutableDictionary dictionary];
    if (gTVApps[bundle]) { XTVBringBack(bundle); return; }   // (already on the TV, maybe minimized: back to the front)
    if (gTVLocked) {   // (locked while the app was starting: its window opens at the unlock, XTVPutBack)
        XL(@"[ext15] %@: waits for the unlock", bundle);
        gTVPendingBack = MSBDTVRecordsMerge(gTVPendingBack, @[gTVComing[bundle] ?: MSBDTVRecord(bundle, CGRectNull, 0, NO, NO, YES)]); return;
    }
    XOverviewEnd(@"a window opens", NO);
    XTVSentToIPad(bundle, NO);
    id scene = XSceneFor(bundle);
    if (!scene) { XL(@"[ext15] tvadd: %@ has no scene (open it on the iPad first)", bundle); return; }
    // (the TV's size is no longer the one the desktop was built for: the desktop is rebuilt first, never just its window stretched -- the bar,
    //  the Dock and the remembered frames belong to the built size. The rebuild puts this app on its list, so it arrives after it.)
    if (XTVSizeStale(gTVBuiltSize, XExternalScreen().bounds.size) && !gFollowingMode) {
        NSDictionary *mine = gTVComing[bundle] ?: MSBDTVRecord(bundle, CGRectNull, 0, NO, NO, YES);
        if (XTVFollowMode(@"a window opens")) { gTVPendingBack = MSBDTVRecordsMerge(gTVPendingBack, @[mine]); return; }   // (in front, it is the one that opens)
    }
    MSBExt15TVApp *a = [MSBExt15TVApp new];
    id st = XCall(scene, @"settings");
    a.scene = scene; a.oldDisplay = XCall(st, @"displayConfiguration");
    a.oldFrame = ((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"frame"));
    a.oldOrientation = ((long (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"interfaceOrientation"));
    a.oldIPadOrientation = XIPadOrientation();
    a.oldForeground = gTVBetween[bundle] ? gTVBetween[bundle].boolValue : XBool(st, @"isForeground");   // (put back by a rebuild: as it came the first time)
    CGRect b = gTVRoot.bounds;
    NSUInteger n = gTVApps.count;
    BOOL fs = XWantsFullScreen(bundle);
    double sc = fs ? MSBDTVFullAppScale(XTVLong()) : MAX(1, scale);   // (a game keeps its size on a TV whatever the desktop's; never below one pixel a point)
    CGSize size = CGSizeMake(round(b.size.width * XTV_NEW_W / sc), round(b.size.height * XTV_NEW_H / sc));   // (scene points)
    CGFloat title = fs ? 0 : kXTVTitle * sc;
    // (cascade: each new window a step right and down, wrapping so it always stays whole on the TV -- the 5th window used to land at x 4032
    //  on a 3840 desktop, 2 Oct)
    CGFloat bw = size.width * sc, bh = size.height * sc + title, x0 = round(b.size.width * 0.05), y0 = round(b.size.height * 0.10);
    CGFloat spanX = MAX(1, b.size.width - bw - x0 - x0), spanY = MAX(1, b.size.height * 0.88 - bh - y0), stepX = round(b.size.width * 0.06), stepY = round(b.size.height * 0.07);
    CGRect boxFrame = CGRectMake(round(x0 + fmod(n * stepX, spanX)), round(y0 + fmod(n * stepY, spanY)), bw, bh);
    if (fs) { boxFrame = b; size = CGSizeMake(round(b.size.width / sc), round(b.size.height / sc)); }
    XTVLoadFrames();
    NSValue *remembered = fs ? nil : gTVRememberedFrames[bundle];   // (the app's TV window comes back where it was, same size -- stored as fractions)
    CGRect rem = remembered.CGRectValue;
    if (remembered && rem.size.width > 1.5) rem = CGRectMake(rem.origin.x / 3840, rem.origin.y / 2160, rem.size.width / 3840, rem.size.height / 2160);   // (older entries: 4K pixels)
    if (remembered && XTVFrameIsWholeTV(rem)) remembered = nil;   // (an entry an earlier build stored while the app filled the TV: the default place instead)
    if (remembered && !XTVFrameFractions(rem, CGSizeMake(1, 1), NULL)) remembered = nil;   // (a stored entry that is no window frame: the default place)
    int points = (int)round(b.size.width / sc); NSMutableDictionary *places = nil;
    if (remembered && gTVRememberedPoints[bundle].intValue != points) places = MSBDTVPlaces(gTVPlaces[bundle], bundle, rem, gTVRememberedPoints[bundle].intValue);
    CGRect old = MSBDTVRecordFrame(places[@(points)]);
    if (!CGRectIsNull(old)) { rem = old; XL(@"[ext15] %@ stood still since the desktop was %d points wide: its place of then", bundle, points); }
    else if (remembered) {   // (kept on a desktop of another size: Larger Text ... More Space -- the place is converted, as a Mac does)
        double x = rem.origin.x, y = rem.origin.y, w = rem.size.width, h = rem.size.height, was = gTVRememberedPoints[bundle].doubleValue;
        BOOL turned = NO;
#if MSBD_TV_ROTATION
        turned = XTVPrefDict(CFSTR(MSBD_TV_TURNS_KEY))[XTVDisplayKey()] && MSBDTVFrameTurned(&x, &y, &w, &h, was, b.size.width / sc, b.size.height / sc);
#endif
        if (turned || MSBDTVFrameConvert(&x, &y, &w, &h, was, b.size.width / sc, b.size.width, XTV_NEW_W, XTV_NEW_H)) {
            MSBDTVFrameAboveDock(&y, &h, CGRectGetMinY(XTVDesktopArea()) / b.size.height, CGRectGetMaxY(XTVDesktopArea()) / b.size.height);   // (fewer points: a tall window's end came to lie under the Dock)
            XL(@"[ext15] %@'s place from a desktop %.0f points wide, now %.0f: %@ -> {{%.3f, %.3f}, {%.3f, %.3f}}", bundle, was, b.size.width / sc, NSStringFromCGRect(rem), x, y, w, h);
            rem = CGRectMake(x, y, w, h);
        }
    }
    if (remembered) rem = CGRectMake(rem.origin.x * b.size.width, rem.origin.y * b.size.height, rem.size.width * b.size.width, rem.size.height * b.size.height);
    if (!fs && !(remembered && CGRectIntersectsRect(rem, b))) {   // (no place of its own: App Window Sizes, New Windows Open at Fill, Window Size, as on the iPad; none chosen: the cascade above)
        CGRect others[16], open = CGRectNull; int on = 0;
        for (NSString *o in gTVApps) if (on < 16 && !gTVApps[o].box.hidden && !gTVApps[o].fullScreen) others[on++] = XRectTimes(gTVApps[o].box.frame, 1 / sc);
        CGRect area = XRectTimes(XTVDesktopArea(), 1 / sc);
        open = MSBExt15OpeningFrame(bundle, area, CGSizeMake(b.size.width / sc, b.size.height / sc));
        if (!CGRectIsNull(open) && !CGRectEqualToRect(open, area)) open = MSBDWindowCascadeIn(open, others, on, area, 0, NULL);   // (off the other windows by the engines' one rule; Fill stays where it is)
        if (!CGRectIsNull(open) && !CGRectIsEmpty(open)) { boxFrame = XRectTimes(open, sc); size = CGSizeMake(round(open.size.width), round(open.size.height - title / sc)); }
    }
    if (remembered && CGRectIntersectsRect(rem, b)) {
        boxFrame = rem;
        if (CGRectGetMaxX(boxFrame) > b.size.width) boxFrame.origin.x = MAX(0, b.size.width - boxFrame.size.width);   // (a remembered frame from a bigger cascade: back on the TV)
        if (CGRectGetMaxY(boxFrame) > b.size.height) boxFrame.origin.y = MAX(0, b.size.height - boxFrame.size.height);
        size = CGSizeMake(round(boxFrame.size.width / sc), round((boxFrame.size.height - title) / sc));
    }
    if (!fs) { size = XSnapSceneSize(size); boxFrame.size = CGSizeMake(size.width * sc, size.height * sc + title); }   // (whole-pixel video frames)
    if (!fs) boxFrame.origin = CGPointMake(round(boxFrame.origin.x), round(boxFrame.origin.y));   // (on whole pixels: a place kept as fractions came back between two, and the text in it a little soft)
    if (!fs) boxFrame.origin.y = MAX(XTVBarHeight() * sc, MIN(b.size.height - 40 * sc, boxFrame.origin.y));   // (its title strip in reach, below the menu bar, as in a drag: a place from a bigger desktop can end above it)
    if (places) {
        places[@(points)] = MSBDTVRecord(bundle, CGRectMake(boxFrame.origin.x / b.size.width, boxFrame.origin.y / b.size.height, boxFrame.size.width / b.size.width, boxFrame.size.height / b.size.height), points, NO, NO, NO);
        if (!gTVPlaces) gTVPlaces = [NSMutableDictionary dictionary];
        gTVPlaces[bundle] = places;
    }
    id tvCfg = XTVConfigAtScale(sc);
    if (a.oldForeground) XSizeStep(scene, a.oldFrame, a.oldOrientation, size);   // (one started in the background for the TV has drawn nothing yet)
    BOOL moved = XUpdateScene(scene, ^(id m) {
        if ([m respondsToSelector:NSSelectorFromString(@"setForeground:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setForeground:"), YES);   // (a suspended launch: straight to the foreground, on the TV)
        ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"setDisplayConfiguration:"), tvCfg);
        ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), CGRectMake(0, 0, size.width, size.height));
        ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), 1L);
    });
    if (!moved) { XL(@"[ext15] tvadd: %@'s scene could not be moved to the TV: it stays on the iPad", bundle); return; }
    a.tvDisplay = tvCfg; a.tvFrame = CGRectMake(0, 0, size.width, size.height);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XWatchReports(); notify_post("com.besiktasliseba.ext15.desktop"); });   // (the app re-checks its TV screen's appearance)
    MSBExt15StageMinimize(bundle, YES);
    UIView *box = [[UIView alloc] initWithFrame:boxFrame];
    box.clipsToBounds = YES; XBoxLook(box, fs);   // (the iPad's title bar: no name on it, the menu bar has the app's)
    a.fullScreen = fs; a.k = sc;
    if (!fs) XBoxAddLights(box, sc, title, NO);   // traffic lights: the iPad's own (58k)
    // The scene's host on the TV. Without one there is no window to show: the move is undone (the scene back on the iPad's display, its iPad
    // window back), so an app whose presenter cannot be made is never left on the TV's display with nothing showing it.
    id p = nil; UIView *pv = nil;
    @try {
        id pm = XCall(scene, @"uiPresentationManager"); SEL mk = NSSelectorFromString(@"createPresenterWithIdentifier:priority:");
        if (pm && [pm respondsToSelector:mk]) p = ((id (*)(id, SEL, id, long))objc_msgSend)(pm, mk, @"MSBExt15TV", 0L);
        if (p && [p respondsToSelector:NSSelectorFromString(@"activate")]) ((void (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"activate"));
        pv = XCall(p, @"presentationView");
    } @catch (NSException *e) { XL(@"[ext15] tvadd: %@'s presenter threw %@", bundle, e); pv = nil; }
    if (![pv isKindOfClass:[UIView class]]) {
        XL(@"[ext15] tvadd: %@ cannot be shown on the TV (no presenter for its scene): back on the iPad", bundle);
        @try { if (p) ((void (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"invalidate")); } @catch (id e) {}
        XUpdateScene(scene, ^(id m) {
            ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"setDisplayConfiguration:"), a.oldDisplay);
            ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), a.oldFrame);
            ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), a.oldOrientation);
        });
        MSBExt15StageMinimize(bundle, NO);
        return;
    }
    pv.bounds = CGRectMake(0, 0, size.width, size.height);
    pv.transform = CGAffineTransformMakeScale(sc, sc);
    pv.center = CGPointMake(size.width * sc / 2, title + size.height * sc / 2);
    [box addSubview:pv];
    [gTVRoot addSubview:box]; XBoxToFront(box);
    XAnimateIn(box);
    a.presenter = p; a.box = box;
    gTVApps[bundle] = a;
    XBoxLightsFollow(box, bundle);
    [gTVBetween removeObjectForKey:bundle]; XTVArrived(bundle);
    XL(@"[ext15] tvadd: %@ on the TV at %@ (scene %@ on %@)%@", bundle, NSStringFromCGRect(boxFrame), NSStringFromCGSize(size), XShort(tvCfg, 60), fs ? @" FULL SCREEN" : @"");
    if (!gTVComing[bundle]) XFocusScene(scene, fs ? @"MSBExt15TVFullScreen" : @"MSBExt15TVOpened");   // (macOS: the window that just opened is the active one and gets the keyboard)
    XRefreshDock();
    XUpdateChrome();
}
// ---------- clicks INTO a hosted app's content (goal of 29 Sep night) ----------
// backboardd on 15 never hit-tests the TV (no region for it; digitizer events route by their sender's display), so a click on a TV app box cannot
// reach the app through the HID system. Route chosen: SpringBoard knows the cursor's point in the app's scene (the presentation view's own
// coordinate space = scene points), hands it to our MacAppBridge part in the app (a scene action, MSBDABChanTVTouch), and the
// app builds the touch itself (AppBridge.x MABSendTVTouch). Plus macOS behaviour: the clicked window comes to the front and gets keyboard focus.
// WORKAROUND, named: the root cause (the TV missing from backboardd's pointer arrangement / hit test) is inside backboardd.
static uint32_t XBundleHash(NSString *bundle) {
    uint32_t hash = 2166136261u;
    for (const char *c = bundle.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    return hash;
}
static NSString *gTVActiveBundle;   // the TV's active app: the last TV window clicked / focused (the TV menu bar shows it)
id MSBExt15TVActiveApp(void) {
    if (!gTVActiveBundle.length || !gTVApps[gTVActiveBundle] || gTVApps[gTVActiveBundle].box.hidden) return [NSNull null];
    id app = nil;
    @try { app = ((id (*)(id, SEL, id))objc_msgSend)(XCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), gTVActiveBundle); } @catch (id e) {}
    return app ?: [NSNull null];
}
id MSBExt15MenuApp(void);
id MSBExt15MenuApp(void) { return gMenuAppOverride; }
static void XRelayoutTVBar(void) {   // the TV bar's titles follow the TV's active app: lay it out again now (not only on its next change)
    MSBExt15LightsRefresh();   // (and the windows' lights: grey on the ones that are not active)
    NSMutableArray *stack = gTVBarBox ? [NSMutableArray arrayWithObject:gTVBarBox] : [NSMutableArray array];
    while (stack.count) { UIView *v = stack.lastObject; [stack removeLastObject];
        if ([NSStringFromClass([v class]) isEqualToString:@"_UIStatusBarForegroundView"]) { [v setNeedsLayout]; [v layoutIfNeeded]; }
        [stack addObjectsFromArray:v.subviews]; }
}
// (the iPad's own windows -- Finder, TextEdit -- and its desktop hold SpringBoard's keyboard focus from the click that made them active until a click
//  elsewhere. A click on the TV is no such click for them: the input shield over the iPad takes the touch, and a touch on a window of ours changes nothing
//  there (MSBDNativeWindowFinder.m DMNativeWindowTaking). Their lock then outranked every focus request below: after Finder, opened from the TV's Dock say,
//  the typing stayed with Finder whichever TV window was clicked. They step back here, as for a click on an app's window on the iPad.)
MSBD_INTERNAL void MSBDNativeStepBack(NSString *why);        // MSBDNativeWindowFinder.m
MSBD_INTERNAL BOOL MSBDCoreDesktopHasKeysNow(void); MSBD_INTERNAL void MSBDCoreDesktopYieldKeys(void);   // StatusBar.x
static void XFocusScene(id scene, NSString *why) {
    if (scene) { MSBDNativeStepBack(@"a window on the TV desktop is the active one"); if (MSBDCoreDesktopHasKeysNow()) MSBDCoreDesktopYieldKeys(); }
    // ROOT CAUSE of keys that stayed with a note or a name on the TV desktop after an app's window there became the active one without a click on it
    // (opened from the Dock, the overview, the next window in line): that typing has a focus lock of its own, and only a click ended it.
    if (scene) MSBDDisplayDesktopClick(CGPointZero, 0, NO);
    NSString *before = gTVActiveBundle;
    [gTVApps enumerateKeysAndObjectsUsingBlock:^(NSString *k, MSBExt15TVApp *a, BOOL *stop) { if (a.scene == scene) { gTVActiveBundle = k; *stop = YES; } }];
    if (![before isEqualToString:gTVActiveBundle]) dispatch_async(dispatch_get_main_queue(), ^{ XRelayoutTVBar(); });
    id ws = XCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    id kfc = [ws respondsToSelector:NSSelectorFromString(@"keyboardFocusController")] ? XCall(ws, @"keyboardFocusController") : nil;
    SEL sel = NSSelectorFromString(@"userFocusRequestForScene:reason:");
    if (!scene || ![kfc respondsToSelector:sel]) { XL(@"[ext15] focus: no controller/scene"); return; }
    @try { ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, sel, scene, why); } @catch (NSException *e) { XL(@"[ext15] focus threw %@", e); return; }
    id ext = [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? XCall(kfc, @"externalSceneWithFocus") : nil;
    XL(@"[ext15] keyboard focus asked for %@ (%@): now %@", XCall(scene, @"identifier"), why, XCall(ext, @"identifier"));
    // ROOT CAUSE of "focus stays on the iPad app after a TV Dock launch" (29 Sep 22:08): the request came when our hosting brought the freshly
    // launched (suspended) scene to the foreground, before its app was active -- the keyboard focus controller ignores a request for a scene
    // whose client is not ready, and nothing asked again. Now a request that did not take is asked again (every 0.25 s, up to 2 s), as long
    // as that scene is still the TV's active window.
    if (ext != scene) {
        __weak id weakScene = scene; NSString *w = why;
        __block int tries = 0; __block void (^again)(void);
        void (^a)(void) = ^{
            id sc = weakScene; if (!sc) { again = nil; return; }
            MSBExt15TVApp *app = gTVActiveBundle ? gTVApps[gTVActiveBundle] : nil;
            if (!app || app.scene != sc) { again = nil; return; }   // (another window was chosen meanwhile)
            id now = [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? XCall(kfc, @"externalSceneWithFocus") : nil;
            if (now == sc) { XL(@"[ext15] keyboard focus on %@ after %d retries", XCall(sc, @"identifier"), tries); again = nil; return; }
            @try { ((void (*)(id, SEL, id, id))objc_msgSend)(kfc, sel, sc, w); } @catch (id e) {}
            if (++tries >= 8) { XL(@"[ext15] keyboard focus for %@ did not take after 2 s (now %@)", XCall(sc, @"identifier"), XCall(now, @"identifier")); again = nil; return; }
            void (^n)(void) = again;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), n);
        };
        again = a;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), a);
    }
}
// the apps' reports (AppBridge.x MABReport): logged with the bundle when it is one of ours on the TV
static void XTextHoverAnswer(uint32_t hash, uint32_t value); static void XFileDragAnswer(uint32_t hash, uint32_t kind, uint32_t value);
static void XWatchReports(void) {
    static int tok = 0; if (tok) return;
    notify_register_dispatch("com.besiktasliseba.appbridge.report", &tok, dispatch_get_main_queue(), ^(int t) {
        uint64_t st = 0; notify_get_state(t, &st);
        uint32_t hash = (uint32_t)(st >> 32), kind = (uint32_t)((st >> 24) & 0xFF), value = (uint32_t)(st & 0xFFFFFF);
        __block NSString *who = [NSString stringWithFormat:@"app %08x", hash];
        [gTVApps enumerateKeysAndObjectsUsingBlock:^(NSString *k, id a, BOOL *stop) { if (XBundleHash(k) == hash) { who = [k stringByAppendingString:@" (on the TV)"]; *stop = YES; } }];
        NSArray *names = @[@"?", @"TV touch down", @"TV touch up", @"key down", @"key up", @"TV screen appearance (old<<4|new)", @"controller button pressed", @"controller button released", @"render restart after its window moved to the TV"];
#if DEBUG
        if (!gLog) return;
#endif
        XLINE([NSString stringWithFormat:@"[ext15] report from %@: %@ %u", who, kind < names.count ? names[kind] : @"?", value]);
    });
}
// A message to the app of a TV window: a scene action on that very scene (common/AppBridgeRoute.h, the route the menus and the file drops use). Only the
// scene's host, SpringBoard, can send one; each arrives, in order (AppBridge.x MABTVRouted).
static BOOL XSendToApp(NSString *bundle, unsigned long channel, uint64_t word, void (^answer)(NSArray<NSNumber *> *reports)) {
    id scene = bundle.length ? gTVApps[bundle].scene : nil;
    return scene && MSBDABSendEx(scene, channel, word, nil, nil, nil, answer != nil, 2.0, dispatch_get_main_queue(),
                                 answer ? ^(BOOL ours, NSArray<NSNumber *> *r, NSData *d) { (void)ours; (void)d; answer(r); } : nil);
}
static void XAppTap(NSString *bundle, CGPoint scenePoint, int kind) {
    XWatchReports();
    BOOL sent = XSendToApp(bundle, MSBDABChanTVTouch, MSBDABDropWord(scenePoint.x, scenePoint.y, kind), nil);
    XL(@"[ext15] click into %@ at scene point %@ (kind %d)%@", bundle, NSStringFromCGPoint(scenePoint), kind, sent ? @"" : @": NOT SENT (its scene is not valid and active)");
}
// Text under the TV cursor -> I-beam: the app under the cursor is asked (MSBDABTVTextAsk at the scene point; AppBridge.x MABTextUnder answers
// in the action's reply). One question is out at a time: an app that is busy gets the next one when it has answered (or not, within 2 s). At most every 50 ms while moving, plus one query when the cursor comes to rest. Our own UI (menus, Dock, bar, title
// strips) and the desktop are arrow-only and need no question.
static CFTimeInterval gHoverQueryAt; static CGPoint gHoverQueryPos; static BOOL gHoverTrailing;
static CGFloat gHoverScale = 1;   // (scene points -> TV root points for the app asked last: the beam's length)
// Our own chrome in front at a TV point: a pass-through holder (banners, Control Center) only where it shows something, anything else by frame.
static BOOL XChromeCovers(UIView *box, CGPoint tvPoint) {
    if (box && box == gTVDock) return [box hitTest:[gTVRoot convertPoint:tvPoint toView:box] withEvent:nil] != nil;   // (the Dock says itself what is of it: a grown icon reaches above its bar)
    if (box == gTVCursor || box.hidden || box.alpha <= 0.01 || !CGRectContainsPoint(box.frame, tvPoint)) return NO;
    if ([box isKindOfClass:NSClassFromString(@"MSBExt15PassThroughView")]) return [box hitTest:[gTVRoot convertPoint:tvPoint toView:box] withEvent:nil] != nil;
    return YES;
}
// The traffic lights on the TV (58k). (No section header here: the crash map reads those, and this is the TV desktop's code like the rest of the file.)
// A window's lights are one view at the left of its title strip (kXLightsTag), made by the iPad's light code; the menu bar's are the iPad's
// own. What the cursor may light is what is in FRONT at its place, as a hover on the iPad only reaches the view in front: a window's box,
// or the menu bar; with a menu open, the Dock, a panel or the desktop there, none. Pure (tools/test-ext15r5.sh): kind of the front-most
// thing at the cursor -> may its lights follow the cursor (1 a window's box, 2 the menu bar, 0 other chrome of ours, -1 nothing).
enum { kXLightsTag = 7000 };
static BOOL XLightsMayFollow(int frontKind, BOOL cursorShown, BOOL menuOpen, BOOL boxLeaving) {
    return cursorShown && !menuOpen && (frontKind == 2 || (frontKind == 1 && !boxLeaving));
}
static UIView *XBoxLights(UIView *box) { for (UIView *v in box.subviews) if (v.tag == kXLightsTag) return v; return nil; }
static void XBoxAddLights(UIView *box, CGFloat k, CGFloat title, BOOL greenOff) {
    UIView *lights = MSBExt15MakeWindowLights(k, title, greenOff);
    if (!lights) return;
    lights.frame = CGRectMake(4 * k, 0, lights.bounds.size.width, title);   // (where the iPad's windows have them: 4 pt in, 20 pt apart)
    lights.tag = kXLightsTag;
    [box addSubview:lights];
}
static void XBoxLightsFollow(UIView *box, NSString *bundle) {   // (coloured on the TV's active window, grey on the others: as on the iPad)
    UIView *lights = XBoxLights(box); NSString *b = [bundle copy];
    if (lights) MSBExt15LightsFollow(lights, ^BOOL{ return [gTVActiveBundle isEqualToString:b]; });
}
static UIView *XLightsFrontAt(CGPoint p) {   // the view in front at p whose lights may follow the cursor (nil: none)
    if (!gTVRoot || gOverviewUp) return nil;   // (in the overview a click picks the window: its lights do nothing there)
    BOOL menu = MSBExt15MenuOpen();
    for (UIView *v in [gTVRoot.subviews reverseObjectEnumerator]) {
        if (v == gTVCursor) continue;
        __block MSBExt15TVApp *app = nil;
        [gTVApps enumerateKeysAndObjectsUsingBlock:^(NSString *k, MSBExt15TVApp *a, BOOL *stop) { if (a.box == v) { app = a; *stop = YES; } }];
        if (app) {
            if (v.hidden || !CGRectContainsPoint(v.frame, p)) continue;   // (a minimized window is not there)
            return XLightsMayFollow(1, gTVCursor != nil, menu, app.leaving) ? v : nil;
        }
        if (XChromeCovers(v, p)) return XLightsMayFollow(v == gTVBarBox ? 2 : 0, gTVCursor != nil, menu, NO) ? v : nil;
    }
    return nil;
}
static void XLightsFollowCursor(CGPoint p) { if (gTVRoot) MSBExt15LightsCursor(XLightsFrontAt(p), gTVRoot, p); }
static void XLightsPress(BOOL down) {
    if (!gTVRoot) return;
    if (MSBExt15LightsPress(down ? XLightsFrontAt(gTVCursorPos) : nil, gTVRoot, gTVCursorPos, down) && !down)
        XLightsFollowCursor(gTVCursorPos);   // (the light's own touch-up put the symbols off: the cursor is still there)
}
static NSString *XAppUnderCursor(CGPoint tvPoint, CGPoint *scenePoint, CGFloat *scale) {
    if (MSBExt15MenuOpen()) return nil;
    for (UIView *box in [gTVRoot.subviews reverseObjectEnumerator]) {
        __block NSString *bundle = nil; __block MSBExt15TVApp *app = nil;
        [gTVApps enumerateKeysAndObjectsUsingBlock:^(NSString *k, MSBExt15TVApp *a, BOOL *stop) { if (a.box == box) { bundle = k; app = a; *stop = YES; } }];
        if (!app) { if (XChromeCovers(box, tvPoint)) return nil; continue; }
        if (box.hidden || !CGRectContainsPoint(box.frame, tvPoint)) continue;
        UIView *pv = XCall(app.presenter, @"presentationView");
        CGPoint sp = [gTVRoot convertPoint:tvPoint toView:pv];
        if (!pv || !CGRectContainsPoint(pv.bounds, sp)) return nil;   // (title strip / lights)
        if (scenePoint) *scenePoint = sp;
        if (scale) *scale = [pv convertRect:CGRectMake(0, 0, 100, 100) toView:gTVRoot].size.height / 100;
        return bundle;
    }
    return nil;
}
static BOOL XFileDragActiveFwd(void);
#define gFileDragActive XFileDragActiveFwd
static BOOL gIBeamOn = YES;   // (ext15_ibeam_0: no questions to the apps, the arrow everywhere)
static double gHoverAskedAt;   // (a question is out since then; 0: none)
static void XTextHoverLater(void) {
    if (gHoverTrailing) return;
    gHoverTrailing = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(60 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ gHoverTrailing = NO; XTextHoverQuery(gTVCursorPos, YES); });
}
// The app that has the cursor is told when it goes: a web page there would keep lit what lies under it, and once back on the iPad would not take the real pointer.
static void XHoverOver(NSString *bundle) {
    NSString *was = gHoverBundle; gHoverBundle = bundle;
    if (was && ![was isEqualToString:bundle]) XSendToApp(was, MSBDABChanTVTouch, MSBDABDropWord(0, 0, MSBDABTVLeft), nil);
}
static void XTextHoverQuery(CGPoint p, BOOL trailing) {
    if (!gTVCursor || !gIBeamOn || gCursorShape == 2 || gFileDragActive()) return;   // (over a window's edge nobody is asked)
    CFTimeInterval now = CACurrentMediaTime();
    if (!trailing && now - gHoverQueryAt < 0.05) { XTextHoverLater(); return; }   // (rate limit; make sure the resting point is asked once)
    if (trailing && CGPointEqualToPoint(p, gHoverQueryPos)) return;
    CGPoint sp = CGPointZero; CGFloat k = 1;
    NSString *bundle = XAppUnderCursor(p, &sp, &k);
    if (bundle && [bundle isEqualToString:gHoverBundle] && gHoverAskedAt > 0 && now - gHoverAskedAt < 2.5) { XTextHoverLater(); return; }   // (it has not answered the last one)
    gHoverQueryAt = now; gHoverQueryPos = p;
    if (!bundle) { XHoverOver(nil); XCursorSetShape(0, 0); return; }
    if (![bundle isEqualToString:gHoverBundle]) XCursorSetShape(0, 0);   // (another app: arrow until it answers)
    XHoverOver(bundle); gHoverScale = k;
    uint32_t hash = XBundleHash(bundle);
    double asked = now;
    BOOL sent = XSendToApp(bundle, MSBDABChanTVTouch, MSBDABDropWord(sp.x, sp.y, MSBDABTVTextAsk), ^(NSArray<NSNumber *> *reports) {
        if (gHoverAskedAt == asked) gHoverAskedAt = 0;
        for (NSNumber *r in reports) if (MSBDABReportKind(r.unsignedLongLongValue) == MSBDABRepText) XTextHoverAnswer(hash, MSBDABReportValue(r.unsignedLongLongValue));
    });
    gHoverAskedAt = sent ? asked : 0;
}
static void XTextHoverAnswer(uint32_t hash, uint32_t value) {
    static uint32_t lastV = 0xFFFFFFFF; static int n = 0; if (value != lastV || n < 2) { if (value != lastV) n = 0; n++; lastV = value; XL(@"[ext15] text-under-cursor answer %u from %08x (asked %@)", value, hash, gHoverBundle); }
    if (!gHoverBundle || XBundleHash(gHoverBundle) != hash) return;   // (a late answer from an app the cursor has left)
    if (!XAppUnderCursor(gTVCursorPos, NULL, NULL)) return;
    XCursorSetShape(value & 1, (CGFloat)(value >> 1) / 4.0 * gHoverScale);
}
// Over a full-screen TV app the menu bar and Dock hide (like the iPad's Dock over a full-screen app, and macOS full screen); the TV cursor at the
// very top edge reveals the menu bar, at the very bottom the Dock; they hide again when the cursor leaves them (not while a menu is open).
static BOOL gBarRevealed;
BOOL MSBExt15MenuOpen(void);   // (StatusBar.x: one of our menus/dialogs is showing)
static MSBExt15TVApp *XFrontTVApp(void) {
    for (UIView *v in [gTVRoot.subviews reverseObjectEnumerator]) {
        if (v.hidden || v == gTVBarBox || v == gTVDock || v == gTVCursor) continue;
        for (NSString *k in gTVApps) if (gTVApps[k].box == v && !gTVApps[k].minimized && !gTVApps[k].leaving && gTVApps[k].desk == gTVDesks.now) return gTVApps[k];   // (one on its way into the Dock or off the TV is not in front any more)
    }
    return nil;
}
static CGFloat XBarTop(UIView *bar) {   // (the Dock's icons stand out over it while the wave is on them)
    CGFloat top = CGRectGetMinY(bar.frame);
    for (UIView *v in XDockIconsOf(bar).subviews) top = MIN(top, CGRectGetMinY([v.superview convertRect:v.frame toView:gTVRoot]));
    return top;
}
static void XSetChromeVisible(UIView *v, BOOL show) {
    if (!v || (v.alpha > 0.5) == show) return;
    if (MSBReduceMotion()) MSBAnimate(kMSBDFadeTime, 0, 0, kXTurns, ^{ v.alpha = show ? 1 : 0; }, nil);
    else XSlideEdge(v, gTVRoot.bounds.size.height - XBarTop(v), show);   // (over the display's edge, as a Mac's Dock; it faded where it stood)
}
// The menu bar slides out over the display's top edge and back, as a Mac's and as the iPad's own when it hides itself (MSBDMenuBarSize.x
// DMStatusBarApplyOffset: the same 0.25 s); it faded.
static void XSetBarShown(BOOL show) {
    if (!gTVBarBox) return;
    CGFloat sc = XTVScale();
    CGAffineTransform want = CGAffineTransformMakeScale(sc, sc);
    if (!show) want = CGAffineTransformConcat(want, CGAffineTransformMakeTranslation(0, -gTVBarBox.bounds.size.height * sc));
    if (CGAffineTransformEqualToTransform(gTVBarBox.transform, want)) return;
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut animations:^{ gTVBarBox.transform = want; } completion:nil];
}
// The iPad's two settings hold here too: Automatically Hide and Show the Menu Bar (read at the desktop's start and at each settings change) and
// Automatically Hide and Show the Dock, as MacDock answers it for this display. Each then stays away over windows and the desktop as well, and comes at
// its own edge as over a full-screen app.
static BOOL gTVBarAutoHide;
static BOOL gDockMenuUp;   // the open menu is one of the Dock's (XDockRightClick): the Dock stays while it is there, and the menu bar is not held by it
static BOOL XDockAutoHides(void) {
    static BOOL (*fn)(UIScreen *); if (!fn) fn = dlsym(RTLD_DEFAULT, "MSBDDockAutoHidesOn");
    UIScreen *tv = XExternalScreen();
    return fn && tv && fn(tv);
}
// Shown or not after the cursor moved: away: it hides now (a full-screen app in front, or its setting); now: it was brought out; fromEdge: the cursor from
// its edge, keeps: how far from there it stays (points); held: a menu of it is open. Pure (tools/test-ext15r9.sh).
static BOOL XEdgeBrings(BOOL away, BOOL now, CGFloat fromEdge, CGFloat keeps, BOOL held) {
    if (!away) return NO;
    if (fromEdge <= 3) return YES;
    return now && (held || fromEdge <= keeps);
}
static void XUpdateChrome(void) {
    if (!gTVRoot) return;
    BOOL fsFront = !gOverviewUp && XFrontTVApp().fullScreen, barAway = fsFront || gTVBarAutoHide, dockAway = fsFront || XDockAutoHides();   // (over the overview both are there)
    if (!barAway) gBarRevealed = NO;
    if (!dockAway) gDockRevealed = NO;
    XSetBarShown(!barAway || gBarRevealed);
    XSetChromeVisible(gTVDock, !dockAway || gDockRevealed);
}
// ROOT CAUSE of a Dock that stays over a full-screen app on the TV once the pointer is back on the iPad: the way back is the TV's bottom edge, which is also
// what brings the Dock out, and nothing put it away again until the pointer came back to the TV (the edges are only asked while the cursor moves there).
static void XChromePointerGone(void) { gBarRevealed = gDockRevealed = NO; XUpdateChrome(); }
static void XTVBarReadAutoHide(void) { gTVBarAutoHide = XPrefBool(CFSTR("autoHideStatusBar"), NO); XUpdateChrome(); }
static void XChromeFollowCursor(CGPoint p) {   // (from every TV cursor move: cheap, no layout)
    if (!gTVRoot) return;
    BOOL fsFront = !gOverviewUp && XFrontTVApp().fullScreen, barAway = fsFront || gTVBarAutoHide, dockAway = fsFront || XDockAutoHides();
    if (!barAway && !dockAway) return;
    CGFloat k = XTVScale(), H = gTVRoot.bounds.size.height;
    BOOL menu = MSBExt15MenuOpen();
    if (!menu) gDockMenuUp = NO;
    BOOL bar = XEdgeBrings(barAway, gBarRevealed, p.y / k, XTVBarHeight() + 10, menu && !gDockMenuUp);
    BOOL dock = XEdgeBrings(dockAway, gDockRevealed, (H - p.y) / k, gTVDock ? (H - CGRectGetMinY(gTVDock.frame)) / k + 24 : 1e6, gDockMenuUp);
    if (bar != gBarRevealed || dock != gDockRevealed) { gBarRevealed = bar; gDockRevealed = dock; XUpdateChrome(); }
}
// A window that opens grows out of its own middle and swings once a little past its size; its picture is there at once, only the shape swings. One that
// closes shrinks a little and is gone, with no bounce. Both are turned round from where they are seen. (How far it grows is our choice: no Mac value.)
static void XAnimateIn(UIView *box) {
    CGFloat from = MSBReduceMotion() ? kMSBRMScale : 0.80;
    [UIView performWithoutAnimation:^{ box.alpha = 0; box.transform = CGAffineTransformMakeScale(from, from); }];
    MSBAnimate(kMSBDFadeTime, 0, 0, kXMoves | UIViewAnimationOptionCurveEaseOut, ^{ box.alpha = 1; }, nil);
    MSBAnimateSpring(kMSBDSpringArrive, 0, kXMoves, ^{ box.transform = CGAffineTransformIdentity; }, nil);
}
static void XAnimateOut(UIView *box, void (^done)(void)) {
    CGFloat to = MSBReduceMotion() ? kMSBRMScale : 0.90;
    MSBAnimate(kMSBDLeaveTime, 0, 0, kXTurns | UIViewAnimationOptionCurveEaseIn, ^{ box.alpha = 0; box.transform = CGAffineTransformMakeScale(to, to); },
               ^(BOOL f) { box.transform = CGAffineTransformIdentity; if (done) done(); });
}
static CGPoint XDockIconCentre(NSString *bundle) {   // where an app's icon sits in the TV Dock (the Dock's centre when it has none)
    NSMutableArray *st = gTVDock ? [NSMutableArray arrayWithObject:gTVDock] : [NSMutableArray array];
    while (st.count) { UIView *v = st.lastObject; [st removeLastObject];
        if ([objc_getAssociatedObject(v, @selector(applicationBundleID)) isEqual:bundle]) return [v convertPoint:CGPointMake(CGRectGetMidX(v.bounds), CGRectGetMidY(v.bounds)) toView:gTVRoot];
        [st addObjectsFromArray:v.subviews]; }
    return gTVDock ? gTVDock.center : CGPointMake(CGRectGetMidX(gTVRoot.bounds), gTVRoot.bounds.size.height);
}
// Into its Dock icon with the iPad's own flight (MSBDLegacyEngines.x DMMinimizeAnimate: 0.36 s, the picture fading over the last 40 %), back out of it on a
// spring that lands a little past its size (MSBExt15RestoreAnimate; Reduce Motion: a fade where it is). A window counts as minimized from the click on: the
// one behind it is the active one at once, and a Dock click while it still flies brings it back (its flight's end then leaves it alone).
static void XTVFocusNext(NSString *gone, NSString *why) {   // the window in front now is the active one, as on a Mac (none: Finder, and no TV window is the active one)
    if (gone && [gTVActiveBundle isEqualToString:gone]) gTVActiveBundle = nil;
    MSBExt15TVApp *next = XFrontTVApp();
    if (next && gOnTV) XFocusScene(next.scene, why);
    else if (next) for (NSString *b in gTVApps) if (gTVApps[b] == next) gTVActiveBundle = b;   // (the person is at the iPad: the keyboard stays there)
    XUpdateChrome(); XRelayoutTVBar();
}
static CGRect XDockIconRect(NSString *bundle) {   // (its Dock place, in the desktop's space; null: no Dock)
    if (!gTVDock) return CGRectNull;
    CGFloat side = gTVDock.bounds.size.height * 0.7; CGPoint c = XDockIconCentre(bundle);
    return CGRectMake(c.x - side / 2, c.y - side / 2, side, side);
}
// (the scene follows its window: told at once where the window goes away or comes, and looked at every second for the other ways)
// Aerial keeps the app of each of its windows in the foreground, a minimized one too, and takes it back at once (DMSetAppForeground): an app that has a window on
// the iPad as well -- every one that was on the TV while the cable was out -- cannot rest while its TV window is in the Dock, as on the iPad itself. It
// was sent away again every second for ever. Three times now, then one look in thirty (the iPad window may be gone). Pure (tools/test-ext15r8.sh).
static BOOL XTVAwayAgain(int tries) { return tries < 3 || tries % 30 == 0; }
static void XTVSceneFollows(MSBExt15TVApp *a, NSString *bundle, BOOL away) {
    int want = a.box && !a.leaving && CACurrentMediaTime() >= gCycleUntil ? XTVSceneForeground(YES, away, gTVLocked) : -1;
    if (want < 0 || !XBool(a.scene, @"isValid")) return;
    BOOL stays = XBool(XCall(a.scene, @"settings"), @"isForeground") == (want == 1);
    if (stays || want == 1) a.awayTries = 0;
    if (stays || (want == 0 && !XTVAwayAgain(a.awayTries++))) return;
    XL(@"[ext15] %@ goes to the %@", bundle, want ? @"foreground: its window is on the TV" : @"background: its window is put away");
    XUpdateScene(a.scene, ^(id m) { ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setForeground:"), want == 1); });
}
static void XAnimateMinimize(UIView *box, NSString *bundle, BOOL restore) {
    MSBExt15TVApp *app = gTVApps[bundle]; CGRect icon = XDockIconRect(bundle);
    app.minimized = !restore;
    if (restore) { MSBExt15RestoreAnimate(box, icon); XUpdateChrome(); return; }
    MSBExt15MinimizeAnimate(box, icon, ^(BOOL f) {
        if (app && !app.minimized) return;   // (brought back while it was on its way)
        box.hidden = YES; box.transform = CGAffineTransformIdentity; box.alpha = 1; XUpdateChrome();
        if (app && gTVApps[bundle] == app) XTVSceneFollows(app, bundle, YES);
    });
    XTVFocusNext(bundle, @"MSBExt15TVNextWindow");
}
static void XBoxToFront(UIView *box) {
    UIView *chrome = nil;   // the lowest of our always-on-top views
    for (UIView *v in gTVRoot.subviews) if (v == gTVBarBox || v == gTVDock || v == gTVCursor) { chrome = v; break; }
    if (chrome && chrome != box) [gTVRoot insertSubview:box belowSubview:chrome]; else [gTVRoot bringSubviewToFront:box];
    XUpdateChrome();
}
// the app content under a TV point: bundle + scene point (nil when our chrome or the desktop is there)
static NSString *XAppAt(CGPoint tvPoint, CGPoint *scenePoint) {
    for (UIView *box in [gTVRoot.subviews reverseObjectEnumerator]) {
        __block NSString *bundle = nil; __block MSBExt15TVApp *app = nil;
        [gTVApps enumerateKeysAndObjectsUsingBlock:^(NSString *k, MSBExt15TVApp *a, BOOL *stop) { if (a.box == box) { bundle = k; app = a; *stop = YES; } }];
        if (!app) { if (XChromeCovers(box, tvPoint)) return nil; continue; }
        if (box.hidden || !CGRectContainsPoint(box.frame, tvPoint)) continue;   // (a minimized window is not there)
        UIView *pv = XCall(app.presenter, @"presentationView");
        CGPoint sp = [gTVRoot convertPoint:tvPoint toView:pv];
        if (!pv || !CGRectContainsPoint(pv.bounds, sp)) return nil;
        if (scenePoint) *scenePoint = sp;
        return bundle;
    }
    return nil;
}
// Drags and scrolls into a TV app (29 Sep): a pointer drag (button held) = finger down at the cursor, moves, up -- the cursor follows; a
// two-finger trackpad scroll = a finger drag at the cursor (content follows the fingers, like a finger on the glass). Same in-app route as clicks.
static NSString *gDragBundle; static CGPoint gDragStart; static BOOL gDragIsScroll; static CGFloat gDragPer = 1;   // (gDragPer: the app's points for one of the desktop's)
static UIView *gMoveBox; static CGPoint gMoveOrigin;   // a TV window being moved by its title strip
static BOOL XWindowHeld(void) { return gMoveBox != nil; }
static NSString *XWindowHeldApp(void) { for (NSString *b in gTVApps) if (gMoveBox && ((MSBExt15TVApp *)gTVApps[b]).box == gMoveBox) return b; return nil; }
static MSBDHand gMoveHand;   // (where the last drag's moves were, for its speed as it lets go)
static CGRect gResizeFrom; static unsigned gResizeSides;   // a TV window dragged by an edge or a corner: its frame at the press and the sides that follow the pointer (gResizeApp: declared with XTVKeepSceneUnderStrip)
static CGPoint gPanelScrollStart; static BOOL gPanelScrolling; static __weak UIScrollView *gOurScroll;
static UIScrollView *XOurScrollViewAt(CGPoint tvPoint) {   // the innermost scrollable view of ours under a TV point (our TV windows, top-most first)
    NSMutableArray<UIWindow *> *ws = [NSMutableArray array];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows)
#pragma clang diagnostic pop
        if (w != gCursorWindow && !w.hidden && w.screen == gTVWindow.screen) [ws addObject:w];
    // ROOT CAUSE of "Launchpad doesn't scroll" (29 Sep 22:58, traced: "0 TV windows"): our TV desktop window (a _UIRootWindow made with
    // initWithScreen:, in no window scene) is not in -[UIApplication windows], so the App Library's scroll view was never found.
    if (gTVWindow && !gTVWindow.hidden && ![ws containsObject:gTVWindow]) [ws addObject:gTVWindow];
    [ws sortUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel > b.windowLevel ? NSOrderedAscending : NSOrderedDescending; }];
    NSMutableString *trace = [NSMutableString string];
    for (UIWindow *w in ws) {
        UIView *h = [w hitTest:[w convertPoint:tvPoint fromWindow:gTVWindow] withEvent:nil];
        [trace appendFormat:@" | %@ L%.0f -> %@", NSStringFromClass([w class]), w.windowLevel, h ? NSStringFromClass([h class]) : @"nil"];
        if (!h) continue;
        for (UIView *v = h; v; v = v.superview)
            if ([v isKindOfClass:[UIScrollView class]] && ((UIScrollView *)v).scrollEnabled && (((UIScrollView *)v).contentSize.height > v.bounds.size.height + 1 || ((UIScrollView *)v).contentSize.width > v.bounds.size.width + 1)) return (UIScrollView *)v;
        XL(@"[ext15] scroll: no scroll view -- the top-most window with a hit is %@ (level %.0f), hit %@ in %@", NSStringFromClass([w class]), w.windowLevel, NSStringFromClass([h class]), NSStringFromClass([h.superview class]));
        return nil;   // (the top-most window under the cursor decides)
    }
    XL(@"[ext15] scroll: no window took the point %@ (%lu TV windows)%@", NSStringFromCGPoint(tvPoint), (unsigned long)ws.count, trace);
    return nil;
}
// ---- Scrolling on the TV (owner, 2 Oct: "apps can't be scrolled on the TV") ----
// ROOT CAUSE: a trackpad two-finger scroll / mouse wheel is a SCROLL EVENT (UIEventTypeScroll, 10), not a touch and not a pan: backboardd
// sends it to the process under the REAL pointer, which sits parked on the iPad under our input shield while the cursor is on the TV, and
// SpringBoard's UIKit hands it to the window the window server names there (traced: see the [tvscroll] log) -- never to an app on the TV,
// and not reliably to the shield's own scroll recognizer either. Here SpringBoard's -sendEvent: gives every scroll event to the TV while the
// pointer is there: the delta (the user's direction and acceleration applied, -_adjustedAcceleratedDeltaInView:, turned from the screen's
// fixed space into its interface space like the hover) goes to what is under the TV cursor -- an app (MacAppBridge moves its scroll view:
// tvscroll channel, AppBridge.x MABTVScroll) or a scroll view of ours (App Library pages, Downloads, menus). A gesture ends 0.15 s after its
// last event (trackpad momentum events keep it going). Kill switch: ext15_tvscroll_0 (the old path: the shield's scroll recognizer).
static BOOL gTVScrollOn = YES;
static int gScGesture; static CGPoint gScAccum; static CFTimeInterval gScLast; static BOOL gScActive; static NSString *gScBundle; static CGPoint gScScenePoint;
// ROOT CAUSE of "scroll doesn't work inside Settings, it works in Spotify" (KT's look, 3 Dec 19:31:06-19:31:20; 58k). What a scroll goes to
// was decided when a "gesture" began, and a gesture ended only 0.15 s after its last event -- while our own glide fed an event at every
// frame, also for a gesture with nothing to scroll, and a new stroke during a glide only stopped the glide. KT's first stroke began over
// the Downloads stack's panel (nothing scrollable there); each later stroke landed inside the glide of the one before, so 14 s and 1,917
// events stayed that one gesture, "-> nothing", through the panel's close and a click into Settings. In Spotify the first stroke began
// over the app. The rule now follows the fingers, with the glide's own measure of a lift (no event for 30 ms): a stroke with nothing to
// scroll ends when the fingers lift and never glides, and fingers that come down again begin a new gesture -- its target asked under the
// cursor then -- whenever the stroke before was gliding, had nothing to scroll, or began at another place. (Fingers that only rest for a
// moment over what they scroll go on with the same gesture, as before.) Pure (tools/test-ext15r5.sh):
static BOOL XScrollNewStroke(BOOL active, BOOL lifted, BOOL gliding, BOOL hasTarget, BOOL cursorMoved) {
    return active && lifted && (gliding || !hasTarget || cursorMoved);
}
static BOOL XScrollGlides(BOOL momentumOn, double speed, BOOL active, BOOL hasTarget) {   // (may a lifted stroke glide on: only with something to scroll)
    return momentumOn && speed > 80 && active && hasTarget;
}
static BOOL gScLifted; static CGPoint gScStartCursor;   // (the fingers left the trackpad since the last real event; where the TV cursor was when this gesture began)
static CGFloat gScPageAt;   // (where the fingers have the pages now, also past their ends)
static __weak UIScrollView *gScOurs; static int gScEvents; static NSTimer *gScEndTimer;
static void XScrollSendApp(int phase) {
    uint64_t x = (uint64_t)MAX(0, MIN(0x1FFF, llround(gScScenePoint.x))), y = (uint64_t)MAX(0, MIN(0x1FFF, llround(gScScenePoint.y)));
    uint64_t ax = (uint64_t)(llround(gScAccum.x * 4) & 0x3FFF), ay = (uint64_t)(llround(gScAccum.y * 4) & 0x3FFF);
    XSendToApp(gScBundle, MSBDABChanTVScroll, x | (y << 13) | (ax << 26) | (ay << 40) | ((uint64_t)(phase & 3) << 54) | ((uint64_t)(gScGesture & 0xFF) << 56), nil);
}
static double gPageSpeed;   // (the pages' speed as the fingers let go of them, in their own points per second; XScrollOursSnap takes it)
static void XScrollOursSnap(UIScrollView *sv) {   // (our paging scroll views -- the TV App Library -- settle on a page, on a spring that goes on at the hand's speed)
    double speed = gPageSpeed; gPageSpeed = 0;
    if (!sv.pagingEnabled || sv.bounds.size.width <= 0) return;
    CGFloat x = sv.contentOffset.x, target = MSBDPageLands(gPanelScrollStart.x, x, speed, sv.bounds.size.width, sv.contentSize.width - sv.bounds.size.width);
    MSBAnimateSpring(kMSBDSpringLand, MSBDSpringVelocity(speed, target - x), kXMoves, ^{ sv.contentOffset = CGPointMake(target, sv.contentOffset.y); }, nil);
}
static void XPagesCaught(UIScrollView *sv) {   // (a hand on pages that are still on their way holds them where they are seen)
    if (!sv.pagingEnabled) return;
    CGPoint at = sv.layer.presentationLayer ? sv.layer.presentationLayer.bounds.origin : sv.contentOffset; BOOL going = NO;
    for (NSString *k in [[sv.layer animationKeys] copy]) if ([k hasPrefix:@"bounds"]) { [sv.layer removeAnimationForKey:k]; going = YES; }
    if (going) sv.contentOffset = at;
}
static void XScrollEnd(NSString *why) {
    [gScEndTimer invalidate]; gScEndTimer = nil;
    if (!gScActive) return;
    gScActive = NO;
    if (gScBundle) XScrollSendApp(2);
    if (gScOurs) XScrollOursSnap(gScOurs);
    XL(@"[tvscroll] gesture %d ended (%@): %d events, total %@ -> %@", gScGesture, why, gScEvents, NSStringFromCGPoint(gScAccum), gScBundle ?: (gScOurs ? NSStringFromClass([gScOurs class]) : @"nothing"));
    gScBundle = nil; gScOurs = nil;
}
@interface MSBExt15ScrollEnd : NSObject
@end
@implementation MSBExt15ScrollEnd
+ (void)fire:(NSTimer *)t { if (CACurrentMediaTime() - gScLast >= 0.14) XScrollEnd(@"no more events"); }
@end
static void XScrollFeed(CGPoint d) {   // d: one scroll event's delta, iPad interface points (content moves WITH it, like UIKit's trackpad scrolling)
    CFTimeInterval now = CACurrentMediaTime();
    if (gScActive && now - gScLast > 0.15) XScrollEnd(@"pause");
    if (!gScActive) {
        gScActive = YES; gScGesture++; gScAccum = CGPointZero; gScEvents = 0; gScBundle = nil; gScOurs = nil;
        gScStartCursor = gTVCursorPos;
        CGPoint sp; NSString *b = MSBExt15MenuOpen() ? nil : XAppAt(gTVCursorPos, &sp);   // (a menu or panel open: it scrolls, not the window under it)
        if (b) { gScBundle = b; gScScenePoint = sp; XScrollSendApp(1); }
        else { UIScrollView *sv = XOurScrollViewAt(gTVCursorPos); gScOurs = sv; XPagesCaught(sv); gPanelScrollStart = sv.contentOffset; gScPageAt = sv.contentOffset.x; }
        XL(@"[tvscroll] gesture %d at TV %@ -> %@", gScGesture, NSStringFromCGPoint(gTVCursorPos), b ? [NSString stringWithFormat:@"%@ at scene %@", b, NSStringFromCGPoint(sp)] : (gScOurs ? NSStringFromClass([gScOurs class]) : @"nothing scrollable"));
    }
    gScLast = now; gScEvents++;
    gScAccum = CGPointMake(gScAccum.x + d.x, gScAccum.y + d.y);
    if (gScBundle) XScrollSendApp(0);
    else if (gScOurs) {
        UIScrollView *sv = gScOurs;
        CGFloat k = XTVScale(), sc = k / MAX(0.01, [sv convertRect:CGRectMake(0, 0, 1, 1) toView:gTVRoot].size.width);
        CGFloat maxY = MAX(-sv.adjustedContentInset.top, sv.contentSize.height + sv.adjustedContentInset.bottom - sv.bounds.size.height), minY = -sv.adjustedContentInset.top;
        CGFloat maxX = MAX(0, sv.contentSize.width - sv.bounds.size.width);
        CGPoint o = sv.contentOffset;
        // (a paging view of ours pages sideways: a vertical two-finger swipe or a mouse wheel turns its pages too, as in Launchpad)
        CGFloat ddx = d.x, ddy = d.y;
        if (sv.pagingEnabled && maxX > 0 && sv.contentSize.height <= sv.bounds.size.height + 1) { ddx = fabs(d.x) >= fabs(d.y) ? d.x : d.y; ddy = 0; }
        if (maxY > minY) o.y = MAX(minY, MIN(maxY, o.y - ddy * k * sc));
        if (maxX > 0 && sv.pagingEnabled) { gScPageAt -= ddx * k * sc; o.x = MSBDPagePulled(gScPageAt, sv.bounds.size.width, maxX); }   // (past the first or last page it follows less and less)
        else if (maxX > 0) o.x = MAX(0, MIN(maxX, o.x - ddx * k * sc));
        if (isfinite(o.x) && isfinite(o.y)) sv.contentOffset = o;
    }
    if (!gScEndTimer) { gScEndTimer = [NSTimer scheduledTimerWithTimeInterval:0.05 target:[MSBExt15ScrollEnd class] selector:@selector(fire:) userInfo:nil repeats:YES]; [[NSRunLoop mainRunLoop] addTimer:gScEndTimer forMode:NSRunLoopCommonModes]; }
}
// Momentum (owner test 01:15: every flick stopped dead when the fingers left the trackpad). On iPadOS the trackpad sends NO momentum events --
// UIKit's scroll view decelerates by itself after a scroll gesture ends with speed. Our route moves content by deltas, so the glide is made
// here: the fingers are taken as lifted when no event came for 30 ms; the speed of the last 80 ms then glides on with UIScrollView's normal
// deceleration (0.998 per ms), fed through the same path at every frame; a new scroll event stops the glide (as a touch does). Kill switch:
// ext15_tvmomentum_0.
static BOOL gTVMomentumOn = YES;
static double gMoT[32]; static CGPoint gMoD[32]; static int gMoN; static CFTimeInterval gMoLastReal, gMoLastStep; static CGPoint gMoV; static BOOL gMomentum;
static CADisplayLink *gMoLink;
@interface MSBExt15Momentum : NSObject
@end
@implementation MSBExt15Momentum
+ (void)tick:(CADisplayLink *)l {
    CFTimeInterval now = CACurrentMediaTime();
    if (!gMomentum) {
        if (gMoN > 0 && now - gMoLastReal > 0.03) {
            CGPoint sum = CGPointZero; double first = gMoLastReal;
            for (int i = 0; i < gMoN; i++) if (gMoT[i] >= gMoLastReal - 0.08) { sum.x += gMoD[i].x; sum.y += gMoD[i].y; first = MIN(first, gMoT[i]); }
            double span = MAX(0.03, gMoLastReal - first + 0.008);
            CGPoint v = CGPointMake(sum.x / span, sum.y / span);
            double sp = hypot(v.x, v.y); if (sp > 6000) { v.x *= 6000 / sp; v.y *= 6000 / sp; sp = 6000; }
            gMoN = 0;
            gScLifted = YES;
            BOOL hasTarget = gScBundle != nil || gScOurs != nil;
            UIScrollView *pages = gScActive && gScOurs.pagingEnabled ? gScOurs : nil;
            if (pages) {   // (pages land from the lift itself, at the fingers' speed: they glided on, waited for the glide's end and only then went to a page)
                CGFloat k = XTVScale(), sc = k / MAX(0.01, [pages convertRect:CGRectMake(0, 0, 1, 1) toView:gTVRoot].size.width);
                gPageSpeed = -(fabs(v.x) >= fabs(v.y) ? v.x : v.y) * k * sc;
                XScrollEnd(@"the fingers let go of the pages");
            }
            else if (XScrollGlides(gTVMomentumOn, sp, gScActive, hasTarget)) { gMomentum = YES; gMoV = v; gMoLastStep = now; }
            else if (gScActive && !hasTarget) XScrollEnd(@"the fingers lifted over nothing scrollable");
        }
        if (!gMomentum && gMoN == 0) l.paused = YES;
        return;
    }
    double dt = MIN(0.05, now - gMoLastStep); gMoLastStep = now;
    CGPoint d = CGPointMake(gMoV.x * dt, gMoV.y * dt);
    double decay = pow(0.998, dt * 1000); gMoV = CGPointMake(gMoV.x * decay, gMoV.y * decay);
    if (hypot(gMoV.x, gMoV.y) < 25 || !gOnTV) { gMomentum = NO; l.paused = YES; return; }
    XScrollFeed(d);
}
@end
static void XScrollReal(CGPoint d) {   // one real scroll event (not the glide)
    CFTimeInterval now = CACurrentMediaTime();
    if (XScrollNewStroke(gScActive, gScLifted, gMomentum, gScBundle != nil || gScOurs != nil, hypot(gTVCursorPos.x - gScStartCursor.x, gTVCursorPos.y - gScStartCursor.y) > 1))
        XScrollEnd(@"the fingers came down again: a new stroke");   // (XScrollFeed below begins the next gesture and asks what is under the cursor now)
    gScLifted = NO;
    if (gMomentum) gMomentum = NO;   // (a new scroll stops the glide)
    if (gMoN == 32) { memmove(gMoT, gMoT + 1, sizeof(double) * 31); memmove(gMoD, gMoD + 1, sizeof(CGPoint) * 31); gMoN = 31; }
    gMoT[gMoN] = now; gMoD[gMoN] = d; gMoN++; gMoLastReal = now;
    XScrollFeed(d);
    if (!gMoLink) { gMoLink = [CADisplayLink displayLinkWithTarget:[MSBExt15Momentum class] selector:@selector(tick:)]; [gMoLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes]; }
    gMoLink.paused = NO;
}
BOOL MSBExt15ScrollEvent(UIEvent *event);   // (Ext15Desktop.m hSendEvent: SpringBoard -sendEvent:, scroll events only)
__attribute__((noinline)) BOOL MSBExt15ScrollEvent(UIEvent *event) {
    if (!gOnTV || !gTVRoot || !gTVScrollOn) return NO;
    gShieldHeardAt = CACurrentMediaTime();
    if (XLayerTakes(XLayerScroll, gTVCursorPos, event)) return YES;
    SEL adjSel = NSSelectorFromString(@"_adjustedAcceleratedDeltaInView:");
    UIView *ref = gShield ?: (UIView *)gTVWindow;
    static BOOL probed;
    if (!probed) { probed = YES;   // (once: what this event is and which window UIKit would have given it to -- the root-cause trace)
        SEL wsSel = NSSelectorFromString(@"_windowServerHitTestWindow");
        id named = [event respondsToSelector:wsSel] ? ((id (*)(id, SEL))objc_msgSend)(event, wsSel) : nil;
        XL(@"[tvscroll] first scroll event while on the TV: %@, window server named %@ (shield %@), adjusted delta %d", NSStringFromClass([event class]), named ? NSStringFromClass([named class]) : @"nil", gShield ? NSStringFromClass([gShield class]) : @"none", [event respondsToSelector:adjSel]);
    }
    if (![event respondsToSelector:adjSel] || !ref) return YES;   // (on the TV: never scrolls the iPad's UI under the parked pointer)
    CGVector dl = ((CGVector (*)(id, SEL, id))objc_msgSend)(event, adjSel, ref);
    UIScreen *scr = [UIScreen mainScreen];
    CGPoint a = [scr.coordinateSpace convertPoint:CGPointZero fromCoordinateSpace:scr.fixedCoordinateSpace], b = [scr.coordinateSpace convertPoint:CGPointMake(dl.dx, dl.dy) fromCoordinateSpace:scr.fixedCoordinateSpace];
    CGPoint d = CGPointMake(b.x - a.x, b.y - a.y);
    if (!isfinite(d.x) || !isfinite(d.y) || (d.x == 0 && d.y == 0)) return YES;
    XScrollReal(d);
    return YES;
}
// ---- Drag a file from the TV Dock's Downloads stack into an app's window on the TV (owner, 29 Sep) ----
// The system's drag and drop cannot carry it: a system drag session is driven by a real touch that backboardd routes, and backboardd has no
// hit test for the TV (the same wall as clicks, see "clicks INTO a hosted app's content"); our TV cursor's presses are synthesized. Route,
// the same "in-app part" as clicks: SpringBoard stages the file inside the target app's own container (a clone, or a copy across
// volumes: the app's sandbox can read its own container, and what the app does to its file never reaches the one in Downloads) with a small descriptor next to it, and MacAppBridge in the app builds a real
// UIDragItem / NSItemProvider for it and drives the app's own UIDropInteraction at the cursor (canHandle -> sessionDidUpdate -> performDrop).
// SpringBoard: the scene action MSBDABChanFinderDrop to the window's own scene (common/AppBridgeRoute.h, as a drop from Finder), kind 6 = over (the
// app's answer carries report kind 10, its proposal), 7 = drop (kind 11, taken or not), 8 = left / cancelled.
// On the cursor: the file's tile, plus a green "+" where the app takes it or a "no" sign where it does not.
static NSString *gFDPath, *gFDName, *gFDBundle, *gFDStagedFor; static UIView *gFDTile; static UIImageView *gFDBadge;
static CGPoint gFDFrom;   // (where the file was picked up)
static int gFDProposal = -1; static CFTimeInterval gFDQueryAt; static BOOL gFileDrag; static NSData *gFDDesc;   // (gFDDesc: the staged file's descriptor)
static NSURL *XAppContainer(NSString *bundle) {
    id proxy = nil; @try { proxy = ((id (*)(id, SEL, id))objc_msgSend)(objc_getClass("LSApplicationProxy"), NSSelectorFromString(@"applicationProxyForIdentifier:"), bundle); } @catch (id e) {}
    id url = [proxy respondsToSelector:NSSelectorFromString(@"dataContainerURL")] ? [proxy valueForKey:@"dataContainerURL"] : nil;
    return [url isKindOfClass:[NSURL class]] ? url : nil;
}
static BOOL XFDStage(NSString *bundle) {
    if (!gFDPath) return NO;   // (a folder still being zipped)
    if ([gFDStagedFor isEqualToString:bundle]) return YES;
    NSURL *c = XAppContainer(bundle);
    if (!c) { XL(@"[ext15] file drag: no data container for %@", bundle); return NO; }
    NSString *dir = [c.path stringByAppendingPathComponent:@"tmp/msb-drop/tv"];   // (beside Finder's own drags, a folder per drag there; its sweep at the next start clears this one too)
    const char *top = c.path.fileSystemRepresentation; int all = MSBDWayInto(top, "tmp/msb-drop", 1); if (all >= 0) { MSBDHandClear(all, "tv", 0); close(all); }
    NSString *dst = [dir stringByAppendingPathComponent:gFDName];
    int way = MSBDWayInto(top, "tmp/msb-drop/tv", 1), file = way >= 0 ? MSBDHandOpen(gFDPath.fileSystemRepresentation) : -1, e = file < 0 ? errno : MSBDHandPut(file, way, gFDName.fileSystemRepresentation, 1); BOOL cloned = e == 0;   // (as Finder does; never a hard link: the app would write into the original)
    if (e && file >= 0) e = MSBDHandPut(file, way, gFDName.fileSystemRepresentation, 0);
    if (way >= 0) close(way);
    if (file >= 0) close(file);
    if (e) { XL(@"[ext15] file drag: could not stage %@ for %@: %d", XP(gFDName), bundle, e); return NO; }
    gFDDesc = [NSPropertyListSerialization dataWithPropertyList:@{@"path": dst, @"name": gFDName} format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    if (!gFDDesc.length || gFDDesc.length > MSBD_AB_MAX_DATA) { gFDDesc = nil; return NO; }
    gFDStagedFor = bundle;
    XL(@"[ext15] file drag: %@ staged in %@'s container (%@)", XP(gFDName), bundle, cloned ? @"clone" : @"copy");
    return YES;
}
MSBD_INTERNAL BOOL MSBDCoreBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData));   // (MSBDAppMenusHost.x)
static void XFDSend(NSString *bundle, CGPoint sp, int kind) {
    MSBExt15TVApp *app = bundle.length ? gTVApps[bundle] : nil;
    if (!app.scene) return;
    uint32_t hash = XBundleHash(bundle);
    MSBDCoreBridgeSendTo(app.scene, bundle, MSBDABChanFinderDrop, MSBDABDropWord(sp.x, sp.y, kind), kind == MSBDABDropLeft ? nil : gFDDesc, nil, ^(NSArray<NSNumber *> *reports, NSData *x) {
        (void)x;
        for (NSNumber *r in reports) XFileDragAnswer(hash, MSBDABReportKind(r.unsignedLongLongValue), MSBDABReportValue(r.unsignedLongLongValue));
    });
}
static void XFDSetBadge(int proposal) {   // proposal: -1 none, 0/1 cannot, 2 copy, 3 move
    if (!gFDBadge) return;
    NSString *sym = proposal >= 2 ? @"plus.circle.fill" : proposal >= 0 ? @"nosign" : nil;
    gFDBadge.hidden = !sym;
    if (sym) { gFDBadge.image = [UIImage systemImageNamed:sym]; gFDBadge.tintColor = proposal >= 2 ? [UIColor systemGreenColor] : [UIColor colorWithWhite:0.92 alpha:1]; }
}
static BOOL XFileDragBegin(CGPoint p) {
    if (!gTVPanel || ![objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"downloads"]) return NO;
    UIView *hit = [gTVRoot hitTest:p withEvent:nil];
    NSString *path = objc_getAssociatedObject(hit, @selector(path));
    if (!path.length) return NO;
    char real[PATH_MAX]; NSString *(^plain)(NSString *) = ^NSString *(NSString *p) { return [p hasPrefix:@"/private/var/"] ? [p substringFromIndex:8] : p; }, *own = path;
    if (!realpath(path.fileSystemRepresentation, real) || [plain(@(real)) compare:plain(path) options:NSCaseInsensitiveSearch] != NSOrderedSame) { XL(@"[ext15] file drag: an alias on its way, or gone: not offered"); return NO; }   // (an app would get its original, and nobody would have said so)
    gFDFrom = p;
    gFileDrag = YES; gFDPath = own; gFDName = path.lastPathComponent; gFDBundle = nil; gFDStagedFor = nil; gFDProposal = -1; gFDQueryAt = 0;
    // A FOLDER is handed over the way the system shares one: as a zip made by a coordinated read "for uploading" (29 Sep 20:38: a raw
    // folder dropped into Notes was accepted, then Notes crashed laying out its list -- an attachment with no valid size). Zipped in the
    // background; until it is ready no app is asked (no badge).
    BOOL isDir = NO; [[NSFileManager defaultManager] fileExistsAtPath:path isDirectory:&isDir];
    if (isDir) {
        gFDPath = nil; gFDName = [path.lastPathComponent stringByAppendingPathExtension:@"zip"];
        NSString *want = own; NSString *zipName = gFDName;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:@"msb-drop-zip"];
            [[NSFileManager defaultManager] removeItemAtPath:dir error:nil];
            [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
            NSString *dst = [dir stringByAppendingPathComponent:zipName];
            __block BOOL ok = NO; NSError *err = nil; NSString *inner = [dir stringByAppendingPathComponent:@"in"], *from = want; mkdir(inner.fileSystemRepresentation, 0700);
            int in = open(inner.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC), k = in < 0 ? errno : MSBDHandFolder(want.fileSystemRepresentation, in);   // (an instant copy of our own is zipped, as Finder does)
            if (in >= 0) close(in);
            if (!k) from = [inner stringByAppendingPathComponent:want.lastPathComponent];
            if (!k || k == EXDEV || k == ENOTSUP) [[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateReadingItemAtURL:[NSURL fileURLWithPath:from] options:NSFileCoordinatorReadingForUploading error:&err byAccessor:^(NSURL *zipURL) {
                ok = [[NSFileManager defaultManager] copyItemAtURL:zipURL toURL:[NSURL fileURLWithPath:dst] error:nil]; }];
            [[NSFileManager defaultManager] removeItemAtPath:inner error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!gFileDrag || ![gFDName isEqualToString:zipName]) return;
                if (ok) { gFDPath = dst; gFDQueryAt = 0; XL(@"[ext15] file drag: folder zipped for the hand-off (%@)", XP(zipName)); }
                else XL(@"[ext15] file drag: could not zip the folder (%@): not offered", XP(err.localizedDescription));
            });
        });
    }
    XCursorSetShape(0, 0);
    CGFloat k = XTVScale();
    UIView *tile = [[UIView alloc] initWithFrame:CGRectMake(14 * k, 18 * k, 200 * k, 40 * k)];
    tile.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.78]; tile.layer.cornerRadius = 9 * k; tile.userInteractionEnabled = NO;
    UIImageView *doc = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"doc.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 * k]]];
    doc.tintColor = UIColor.whiteColor; doc.contentMode = UIViewContentModeCenter; doc.frame = CGRectMake(4 * k, 0, 32 * k, 40 * k); [tile addSubview:doc];
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(38 * k, 0, 156 * k, 40 * k)];
    l.text = gFDName; l.textColor = UIColor.whiteColor; l.font = [UIFont systemFontOfSize:13 * k]; l.lineBreakMode = NSLineBreakByTruncatingMiddle; [tile addSubview:l];
    gFDBadge = [[UIImageView alloc] initWithFrame:CGRectMake(-10 * k, -10 * k, 22 * k, 22 * k)]; gFDBadge.hidden = YES; [tile addSubview:gFDBadge];
    gFDTile = tile; [gTVCursor addSubview:tile];   // (rides on the cursor: moves with it at the TV's frame rate)
    gTVPanel.alpha = 0.35;   // (out of the way, like the macOS stack while dragging from it)
    XL(@"[ext15] file drag began: %@", XP(gFDName));
    return YES;
}
static void XFileDragMove(BOOL end) {
    CGPoint sp = CGPointZero; CGFloat k = 1;
    NSString *bundle = XAppUnderCursor(gTVCursorPos, &sp, &k);
    if (!end && CACurrentMediaTime() - gFDQueryAt < 0.07 && [bundle ?: @"" isEqualToString:gFDBundle ?: @""]) return;
    gFDQueryAt = CACurrentMediaTime();
    if (gFDBundle && ![bundle isEqualToString:gFDBundle]) { XFDSend(gFDBundle, CGPointZero, 8); gFDProposal = -1; }
    gFDBundle = bundle;
    if (!end) { if (bundle && XFDStage(bundle)) XFDSend(bundle, sp, 6); else { gFDProposal = -1; } XFDSetBadge(bundle ? gFDProposal : -1); return; }
    // released
    NSString *path = gFDName; UIView *tile = gFDTile; gFDTile = nil; gFDBadge = nil; gFileDrag = NO;
    if (bundle && gFDProposal >= 2 && !gPressCancelled) {   // (cut short -- the pointer taken back, a lock --: nothing was let go)
        MSBExt15TVApp *app = gTVApps[bundle];
        if (app) { XBoxToFront(app.box); XFocusScene(app.scene, @"MSBExt15TVDrop"); }
        XFDSend(bundle, sp, 7);
        XClosePanel(@"a file was dropped");
        [tile removeFromSuperview];
        XL(@"[ext15] file drag: %@ dropped on %@ at scene point %@", XP(path), bundle, NSStringFromCGPoint(sp));
    } else {
        if (bundle) XFDSend(bundle, CGPointZero, 8);
        gTVPanel.alpha = 1;
        // (not taken: its tile goes back to where it was picked up, as on a Mac; it faded where it was let go)
        CGPoint from = [tile.superview convertPoint:tile.center toView:gTVRoot], home = gFDFrom;
        [gTVRoot addSubview:tile]; tile.center = from;
        if (!MSBReduceMotion()) MSBAnimateSpring(kMSBDSpringCalm, 0, 0, ^{ tile.center = home; }, nil);
        [UIView animateWithDuration:kMSBDFadeTime delay:MSBReduceMotion() ? 0 : 0.22 options:0 animations:^{ tile.alpha = 0; } completion:^(BOOL f) { [tile removeFromSuperview]; }];
        XL(@"[ext15] file drag: %@ not dropped (%@)", XP(path), bundle ? [NSString stringWithFormat:@"%@ does not take it", bundle] : @"no app under the cursor");
    }
    gFDBundle = nil; gFDProposal = -1;
}
static BOOL XFileDragActiveFwd(void) { return gFileDrag; }
static void XFileDragAnswer(uint32_t hash, uint32_t kind, uint32_t value) {
    if (kind == 11) { XL(@"[ext15] file drop result from %08x: %@ (%u)", hash, (value & 1) ? @"performed" : @"not performed", value); return; }
    if (!gFileDrag || !gFDBundle || XBundleHash(gFDBundle) != hash) return;
    int prop = (int)(value & 0xFF);
    if (prop != gFDProposal) XL(@"[ext15] file drag over %@: %@%@", gFDBundle, prop >= 2 ? @"accepts (copy)" : @"does not accept", (value & 0x100) ? @" (no drop target there)" : @"");
    gFDProposal = prop; XFDSetBadge(prop);
}
static BOOL gSysDrag; static CGPoint gSysDragStart;
static __weak UIWindow *gSysDragMenu;   // (the drag is in the window of an open menu or panel of ours, in its own points; nil: in the TV's window)
// The window of ours above the TV desktop that takes the cursor's point (an open menu, panel or dialog), and the point in it. nil: none is open there.
static UIWindow *XMenuWindowAt(CGPoint tvPoint, CGPoint *inWindow) {
    if (!MSBExt15MenuOpen()) return nil;
    UIWindow *best = nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
#pragma clang diagnostic pop
        if (w == gTVWindow || w == gCursorWindow || w.hidden || w.screen != gTVWindow.screen || w.windowLevel <= gTVWindow.windowLevel || (best && w.windowLevel <= best.windowLevel)) continue;
        CGPoint q = [w convertPoint:tvPoint fromWindow:gTVWindow];
        if (![w hitTest:q withEvent:nil]) continue;
        best = w; if (inWindow) *inWindow = q;
    }
    return best;
}
// ROOT CAUSE of fault B (58n-check on the device, 4 Dec 18:52 on: every title-strip drag logged only "pointer drag began / ended", the window
// stayed; corner drags went into the app as touches; clicks and double-clicks on the strips still worked; a lock / unlock did not clear it).
// The two loops below look at the TV root's views front to back and stopped at the first view that is not a window's box and holds the
// point ("our chrome in front"). The banner holder (MSBExt15PassThroughView, the whole TV) stays on the TV root after the first banner shown
// there and is brought to the very front with every banner (XBannerViewTo / MSBExt15BannerWillPresent); it is only taken away when a
// banner comes while the user is on the iPad or when the desktop goes. From the first banner on the TV, both loops stopped at it for every
// point: no move, no resize, and the press fell through to the app under the cursor (XCursorClickApp kind 2). Clicks were not hit because
// XCursorClickApp / XAppAt / the hover ask XChromeCovers, which looks through a pass-through holder where it shows nothing (the 29 Sep
// "Launchpad doesn't scroll" fix); the drag loops were the two places left with the older frame-only rule. (The wheel gesture before it
// was the timing only: the scroll path never touches the drag state or the TV root's views.) Now a press looks at the views the way a click
// does. Pure (tools/test-ext15r7.sh): YES = look through this view to the next one behind it.
static BOOL XPressSeesThrough(BOOL isWindowBox, BOOL chromeCovers) {
    return !isWindowBox && !chromeCovers;
}
// The window whose edge or corner a press at p drags, front to back as every press looks; sides: which (common/TVWindowEdges.h). nil: none there. A
// full-screen window, an app's own TV scene (its size is the app's) and a window on its way out have no edges to drag.
static MSBExt15TVApp *XEdgeAt(CGPoint p, unsigned *sides) {
    for (UIView *box in [gTVRoot.subviews reverseObjectEnumerator]) {
        if (box == gTVCursor || box.hidden) continue;
        MSBExt15TVApp *app = nil;
        for (NSString *b in gTVApps) if (gTVApps[b].box == box) app = gTVApps[b];
        if (XPressSeesThrough(app != nil, app ? NO : XChromeCovers(box, p))) continue;   // (58o)
        if (!app) return nil;   // (our chrome in front, where it shows something)
        unsigned s = app.external || app.fullScreen || app.leaving || app.minimized ? 0 : MSBDTVEdgeSides(box.frame, p, XTVScale());
        if (s) { *sides = s; return app; }
        if (CGRectContainsPoint(box.frame, p)) return nil;
    }
    return nil;
}
// A click just beside a window, where a drag resizes it: that window's, as on a Mac (it comes forward), not that of a window or the desktop behind it.
static BOOL XEdgeClick(CGPoint p) {
    unsigned sides = 0; MSBExt15TVApp *app = XEdgeAt(p, &sides);
    if (!app || CGRectContainsPoint(app.box.frame, p)) return NO;
    XBoxToFront(app.box); XFocusScene(app.scene, @"MSBExt15TVEdge");
    return YES;
}
static CGSize XBoxMinSize(void) { CGFloat k = XTVScale(); CGSize m = MSBDWindowMinSize(); return CGSizeMake(m.width * k, m.height * k); }
static CGFloat XBoxTop(void) { return round(XTVBarHeight() * XTVScale()); }   // (no window's title strip above it: the menu bar's line)
// YES: a press at p would drag a window's edge, or one is being dragged: its resize pointer is up. (No press, no menu, nothing else that has the pointer.)
static BOOL XCursorOverEdge(CGPoint p) {
    if (!gPtrResizeOn || !gTVApps.count) return NO;
    unsigned sides = gResizeSides; MSBExt15TVApp *app = gResizeApp;
    if (!app) {
        if (gMoveBox || gDragBundle || gFileDrag || gSysDrag || gPanelScrolling || gLayerDrag || gOverviewUp || MSBExt15MenuOpen()) return NO;
        app = XEdgeAt(p, &sides);
    }
    if (!app) return NO;
    CGRect r = gTVRoot.bounds; CGFloat top = XBoxTop();
    unsigned pos = (sides & 4 ? MSBD_RZ_TOP : 0) | (sides & 1 ? MSBD_RZ_LEFT : 0) | (sides & 8 ? MSBD_RZ_BOTTOM : 0) | (sides & 2 ? MSBD_RZ_RIGHT : 0);
    XHoverOver(nil);   // (an app's late answer about the text there changes nothing)
    XCursorSetResize(sides, MSBDResizeDirectionsFor(pos, app.box.frame, XBoxMinSize(), CGRectMake(0, top, r.size.width, r.size.height - top), XTVScale()));
    return YES;
}
// The app's picture as the drag left it, over the app until it has drawn itself at its new size, as on the iPad (MSBDLegacyEngines.x
// DMA5PictureEnd): without it the old picture stands in a corner of the new window for some frames.
static void XBoxHoldPicture(MSBExt15TVApp *app) {
    UIView *pv = XCall(app.presenter, @"presentationView"), *held = pv.superview == app.box ? [pv snapshotViewAfterScreenUpdates:NO] : nil;
    if (!held) return;
    held.frame = pv.frame; held.userInteractionEnabled = NO; held.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [app.box insertSubview:held aboveSubview:pv];
    [UIView animateWithDuration:0.15 delay:0.2 options:UIViewAnimationOptionCurveEaseOut animations:^{ held.alpha = 0; } completion:^(BOOL done) { [held removeFromSuperview]; }];
}
// A press on a window's own frame: an edge or a corner resizes it, its title strip moves it. YES: taken; XBoxDragMove gets the rest of the press.
static BOOL XBoxDragBegin(void) {
    unsigned sides = 0; MSBExt15TVApp *edge = XEdgeAt(gTVCursorPos, &sides);
    if (edge) {
        gResizeApp = edge; gResizeSides = sides; gResizeFrom = edge.box.frame; XBoxToFront(edge.box); XFocusScene(edge.scene, @"MSBExt15TVResize");
        XL(@"[ext15] resizing a TV window from %@ (sides %u)", NSStringFromCGRect(gResizeFrom), sides);
        return YES;
    }
    for (UIView *box in [gTVRoot.subviews reverseObjectEnumerator]) {   // pressed on a window's title strip: move the window (macOS)
        if (box == gTVCursor || box.hidden || !CGRectContainsPoint(box.frame, gTVCursorPos)) continue;
        __block MSBExt15TVApp *app = nil;
        [gTVApps enumerateKeysAndObjectsUsingBlock:^(NSString *k, MSBExt15TVApp *a, BOOL *stop) { if (a.box == box) { app = a; *stop = YES; } }];
        if (XPressSeesThrough(app != nil, app ? NO : XChromeCovers(box, gTVCursorPos))) continue;   // (58o)
        if (!app) break;   // (our chrome in front, where it shows something)
        UIView *pv = XCall(app.presenter, @"presentationView");
        if (pv && CGRectContainsPoint(pv.bounds, [gTVRoot convertPoint:gTVCursorPos toView:pv])) break;   // (content: the app gets the drag)
        gMoveBox = box; gMoveOrigin = box.frame.origin; XBoxToFront(box); XFocusScene(app.scene, @"MSBExt15TVMove");
        gResizeApp = nil;
        XL(@"[ext15] moving a TV window by its title strip from %@", NSStringFromCGPoint(gMoveOrigin));
        return YES;
    }
    return NO;
}
static void XDragBegin(BOOL scroll) {
    gMoveBox = nil; gResizeApp = nil; gPanelScrolling = NO; gSysDrag = NO;
    gSysDragMenu = nil;
    gLayerDrag = !scroll && XLayerTakes(XLayerPress, gTVCursorPos, nil);
    if (gLayerDrag) return;
    {   // (a menu, a panel or a dialog of ours is open under the cursor: the press is its -- a volume slider, a click that moved a little -- and never
        //  reaches the windows below it, which moved or took the drag)
        CGPoint q = CGPointZero;
        UIWindow *menu = scroll ? nil : XMenuWindowAt(gTVCursorPos, &q);
        if (menu) { gSysDrag = YES; gSysDragMenu = menu; gSysDragStart = q; gTVMenuClickAt = CACurrentMediaTime(); XSBTouch(menu, q, UITouchPhaseBegan); return; }
    }
    if (!scroll && XFileDragBegin(gTVCursorPos)) return;
    if (!scroll && XInSystemHolder(gTVCursorPos)) {   // (a slider / swipe in Control Center or a banner: a real touch drag)
        gSysDrag = YES; gSysDragStart = [gTVRoot convertPoint:gTVCursorPos toView:gTVWindow];
        XSBTouch(gTVWindow, gSysDragStart, UITouchPhaseBegan); return; }
    if (MSBExt15MenuOpen() || !XAppAt(gTVCursorPos, NULL)) {   // (our own UI under the cursor: its scroll view scrolls -- App Library grid, the Today View panel, long menus)
        UIScrollView *sv = XOurScrollViewAt(gTVCursorPos);
        if (sv) { gOurScroll = sv; gPanelScrolling = YES; XPagesCaught(sv); gPanelScrollStart = sv.contentOffset;
            XL(@"[ext15] %@ on our %@ (content %@)", scroll ? @"scroll" : @"drag", NSStringFromClass([sv class]), NSStringFromCGSize(sv.contentSize)); return; }
    }
    if (!scroll && XBoxDragBegin()) { XCarrySay(); return; }   // (a held window may go over the border: pointeruid is told before it gets there)
    CGPoint sp; NSString *b = XAppAt(gTVCursorPos, &sp);
    gDragBundle = b; gDragStart = sp; gDragIsScroll = scroll;
    if (!b) return;
    UIView *pv = XCall(gTVApps[b].presenter, @"presentationView");   // (an app that is full screen only, or one with a TV scene of its own, has another scale than the desktop)
    gDragPer = pv ? MAX(0.01, [gTVRoot convertRect:CGRectMake(0, 0, 1, 1) toView:pv].size.width) * XTVScale() : 1;
    if (!scroll) XCursorClickApp(gTVCursorPos, 2); else XAppTap(b, sp, 2);   // (a press also brings the window forward and focuses it)
}
static void XTVForgetBack(UIView *box); static void XTVSetBoxFrame(MSBExt15TVApp *app, CGRect target);   // (below)
// Settings > Windows & Multitasking > Snap Windows to Edges, for a TV window let go: its side goes to the desktop's edge or to another window's side
// when it is near (the iPad's rule, WindowSnap.h, through MSBExt15SnapFrame; the switch off: where it was let go).
static CGRect XTVSnapped(UIView *moved, CGRect f, unsigned how) {   // (how: the sides that moved, WindowSnap.h -- 1 left, 2 right, 4 top, 8 bottom, 15 a move)
    CGFloat k = XTVScale(); CGRect others[16]; int n = 0; NSString *who = nil;
    for (NSString *b in gTVApps) {
        MSBExt15TVApp *o = gTVApps[b];
        if (o.box == moved) { who = b; continue; }
        if (n < 16 && !o.box.hidden && !o.fullScreen && !o.leaving) others[n++] = XRectTimes(o.box.frame, 1 / k);
    }
    CGRect to = XRectTimes(MSBExt15SnapFrame(who, XRectTimes(f, 1 / k), how, others, n, XRectTimes(XTVDesktopArea(), 1 / k)), k);
    return CGRectMake(round(to.origin.x), round(to.origin.y), to.size.width, to.size.height);   // (whole pixels, as every place of a window there)
}
// Settings > Windows & Multitasking > Drag Windows to Screen Edges to Tile, on this desktop (FB05 part B, 572): the iPad's rule
// (MSBDTilePlace.h) in the display's points, for the cursor, asked where a window is let go. YES: the window has gone into its place, or got its size from
// before a tile back.
static CGRect XTVSlot(NSString *name); static void XTVMoveBox(MSBExt15TVApp *app, CGRect target);
static void XTVTileNote(MSBExt15TVApp *app, NSString *name, CGRect from, CGRect to); static BOOL XTVNear(CGRect a, CGRect b, CGFloat d);
__attribute__((noinline)) static BOOL XTVTileLetGo(void) {
    UIView *box = gMoveBox;
    MSBExt15TVApp *app = nil; for (NSString *b in gTVApps) if (gTVApps[b].box == box) app = gTVApps[b];
    if (!app || !gTVRoot.window || app.fullScreen || !MSBDTileOn()) return NO;
    CGFloat k = XTVScale(); CGRect a = XTVDesktopArea(); CGSize r = gTVRoot.bounds.size;
    CGRect from = (CGRect){gMoveOrigin, box.frame.size};
    NSString *name = MSBDTileNameAt(CGPointMake(gTVCursorPos.x / k, gTVCursorPos.y / k), (MSBDTileDesk){ .width = r.width / k, .height = r.height / k, .top = CGRectGetMinY(a) / k, .bottom = CGRectGetMaxY(a) / k, .bar = CGRectGetMinY(a) / k,
        .noLeft = gCarrySide == MSBDCrossRight, .noRight = gCarrySide == MSBDCrossLeft });   // (the side that leads to the iPad: the window goes over there)
    CGRect to = name ? XTVSlot(name) : CGRectNull;
    if (!CGRectIsNull(to)) {
        XTVTileNote(app, name, from, to);
        app.unzoomedBox = CGRectZero; app.backBox = app.filledBox = CGRectZero;
        BOOL fills = [name isEqualToString:@"fill"];
        XTVMoveBox(app, to);
        if (fills) { app.backBox = app.untiledBox; app.filledBox = box.frame; }   // (a double-click on its title strip goes back, as out of the Window menu's Fill)
        XL(@"[ext15] a TV window let go at the edge: %@, box %@", name, NSStringFromCGRect(box.frame));
        return YES;
    }
    CGRect was = app.untiledBox;
    BOOL tiled = !CGRectIsEmpty(was) && XTVNear(from, app.tiledBox, 2 * k);
    if (!tiled || hypot(box.frame.origin.x - from.origin.x, box.frame.origin.y - from.origin.y) <= kMSBDTileAwayBy * k) return NO;
    double x = box.frame.origin.x;
    MSBDTileAway(box.frame.origin.x, box.frame.size.width, gTVCursorPos.x, was.size.width, &x);
    XTVForgetBack(box); app.untiledBox = app.tiledBox = CGRectZero;
    XTVMoveBox(app, XTVSnapped(box, CGRectMake(x, box.frame.origin.y, was.size.width, was.size.height), 15));
    XL(@"[ext15] a TV window dragged out of its tile: its size from before, box %@", NSStringFromCGRect(box.frame));
    return YES;
}
static BOOL XBoxDragMove(CGPoint translation, BOOL end) {   // (translation: since the press, in the desktop's points)
    if (gResizeApp) {   // the box follows live, the app's picture filling it, as on the iPad; the app gets its new size when the drag ends (it lays itself out once)
        CGFloat k = XTVScale(), title = kXTVTitle * k;
        MSBExt15TVApp *app = gResizeApp; UIView *box = app.box, *pv = XCall(app.presenter, @"presentationView"); unsigned sides = gResizeSides;
        CGRect f = MSBDTVEdgeDragged(gResizeFrom, sides, CGPointMake(translation.x * k, translation.y * k), XBoxMinSize(), XBoxTop());
        CGSize s = app.tvFrame.size;
        box.frame = f;
        if (s.width >= 1 && s.height >= 1) { pv.transform = CGAffineTransformMakeScale(f.size.width / s.width, (f.size.height - title) / s.height); pv.center = CGPointMake(f.size.width / 2, title + (f.size.height - title) / 2); }
        if (!end) return YES;
        gResizeApp = nil;
        if (translation.x != 0 || translation.y != 0) {   // (a drag that was cut short, by a lock say, ends where it began)
            XBoxHoldPicture(app);
            f = XTVSnapped(box, f, sides);   // (Snap Windows to Edges: the dragged sides)
        }
        XTVSetBoxFrame(app, f);
        CGPoint at = MSBDTVEdgeLands(f, box.frame.size, sides, XTVDesktopArea(), k);
        box.frame = (CGRect){CGPointMake(round(at.x), round(at.y)), box.frame.size};
        XTVForgetBack(box);
        XL(@"[ext15] TV window resized: box %@, scene %@", NSStringFromCGRect(box.frame), NSStringFromCGSize(app.tvFrame.size));
        if (gCursorShape == 2 && !XCursorOverEdge(gTVCursorPos)) XCursorSetShape(0, 0);
        return YES;
    }
    if (gMoveBox) {
        CGFloat k = XTVScale(); CGRect r = gTVRoot.bounds, f = gMoveBox.frame;
        f.origin = CGPointMake(gMoveOrigin.x + translation.x * k, gMoveOrigin.y + translation.y * k);
        f.origin.y = MAX(XTVBarHeight() * k, MIN(r.size.height - 40 * k, f.origin.y));   // (title strip stays reachable: below the menu bar, above the bottom)
        f.origin.x = MAX(-f.size.width + 80 * k, MIN(r.size.width - 80 * k, f.origin.x));
        gMoveBox.frame = f;
        if (end && !gPressCancelled && !gCarryAway && hypot(translation.x, translation.y) > kMSBDTileAwayBy && XTVTileLetGo()) { gMoveBox = nil; return YES; }   // (572: let go at an edge, or out of a tile; not one that goes over to the iPad)
        double now = CACurrentMediaTime(), vx = 0, vy = 0;   // (the hand's speed as it lets go goes on in what follows)
        if (!end) MSBDHandAt(&gMoveHand, now, f.origin.x, f.origin.y); else MSBDHandSpeed(&gMoveHand, now, &vx, &vy);
        CGRect snapped = end ? XTVSnapped(gMoveBox, f, 15) : f;
        if (end && !CGPointEqualToPoint(snapped.origin, f.origin)) {
            UIView *moved = gMoveBox; CGFloat dx = snapped.origin.x - f.origin.x, dy = snapped.origin.y - f.origin.y; f.origin = snapped.origin; CGRect to = f;
            MSBAnimateSpring(kMSBDSpringLetGo, MSBDSpringVelocityAlong(vx, vy, dx, dy), kXMoves, ^{ moved.frame = to; }, nil);
        }
        if (end) {   // (what the hand had left: a window stays where it is let go, and a short snap takes hardly any of it, MotionFeel.h kMSBDSpringVelocityMax)
            double speed = hypot(vx, vy), far = MSBDDropSwing(speed / k, 14) * k;
            if (far > 0) XSwingOn(gMoveBox, vx / speed * far, vy / speed * far);
        }
        if (end) { XL(@"[ext15] TV window moved to %@", NSStringFromCGRect(f)); XTVForgetBack(gMoveBox); gMoveBox = nil; }
        return YES;
    }
    return NO;
}
// Does the press at the cursor go into an app the moment the button goes down? Only when the app's content is in front there and nothing of ours is open
// that a click anywhere closes, or that lies over the windows. A window's edges and corners are the window's (XEdgeAt): there it is known
// after 3 points whether it is resized.
static BOOL XPressAtOnce(void) {
    if (gTVPanel || MSBExt15MenuOpen() || (gCCHolder.superview && gCCHolder.subviews.count) || XInSystemHolder(gTVCursorPos) || XLayerTakes(XLayerMove, gTVCursorPos, nil)) return NO;
    unsigned sides = 0; if (XEdgeAt(gTVCursorPos, &sides)) return NO;
    CGPoint sp = CGPointZero; NSString *b = XAppAt(gTVCursorPos, &sp); MSBExt15TVApp *a = b ? gTVApps[b] : nil;
    return a && XCall(a.presenter, @"presentationView");
}
static void XDragMove(CGPoint translation, BOOL end) {
    if (gLayerDrag) { XLayerTakes(end ? XLayerRelease : XLayerDrag, gTVCursorPos, nil); if (end) gLayerDrag = NO; return; }
    if (gFileDrag) { XFileDragMove(end); return; }
    if (gSysDrag) {
        CGFloat k = gSysDragMenu ? 1 : XTVScale();   // (the menus' window has the desktop's own points, the TV's window its pixels)
        CGPoint p = CGPointMake(gSysDragStart.x + translation.x * k, gSysDragStart.y + translation.y * k);
        XSBTouch(gSysDragMenu ?: gTVWindow, p, !end ? UITouchPhaseMoved : gPressCancelled ? UITouchPhaseCancelled : UITouchPhaseEnded);   // (cut short, by a lock say: nothing was let go)
        if (end) { gSysDrag = NO; gSysDragMenu = nil; gTVMenuClickAt = CACurrentMediaTime(); }
        return;
    }
    if (gPanelScrolling && gOurScroll) {
        UIScrollView *sv = gOurScroll;
        CGFloat k = XTVScale(), sc = k / MAX(0.01, [sv convertRect:CGRectMake(0, 0, 1, 1) toView:gTVRoot].size.width);   // (TV points -> the scroll view's own points: menus sit in a 2x window)
        CGFloat maxY = MAX(0, sv.contentSize.height + sv.adjustedContentInset.bottom - sv.bounds.size.height), minY = -sv.adjustedContentInset.top;
        CGFloat maxX = MAX(0, sv.contentSize.width - sv.bounds.size.width);
        CGFloat y = MAX(minY, MIN(maxY, gPanelScrollStart.y - translation.y * k * sc)), x = maxX > 0 ? gPanelScrollStart.x - translation.x * k * sc : sv.contentOffset.x;
        if (maxX > 0) x = sv.pagingEnabled ? MSBDPagePulled(x, sv.bounds.size.width, maxX) : MAX(0, MIN(maxX, x));
        sv.contentOffset = CGPointMake(x, y);
        double now = CACurrentMediaTime(), vx = 0, vy = 0;
        if (!end) MSBDHandAt(&gMoveHand, now, x, y); else MSBDHandSpeed(&gMoveHand, now, &vx, &vy);
        if (end) { gPageSpeed = vx; if (sv.pagingEnabled) XScrollOursSnap(sv); gPanelScrolling = NO; gOurScroll = nil; }
        return;
    }
    if (XBoxDragMove(translation, end)) return;
    if (!gDragBundle) return;
    CGPoint sp = CGPointMake(gDragStart.x + translation.x * gDragPer, gDragStart.y + translation.y * gDragPer);
    XAppTap(gDragBundle, sp, !end ? MSBDABTVMoved : gPressCancelled ? MSBDABTVCancel : MSBDABTVUp);
    if (end) gDragBundle = nil;
}
// A TV window's frame (box, title strip, and -- for an app scene of ours -- the scene's size and its presentation); an app's OWN TV scene keeps
// its size and is scaled into the box instead.
static CGRect XTVDesktopArea(void) {   // (cut as the iPad's, MSBDWindowCore.x DMUsableArea: side to side, right under the menu bar, down to 2 pt above the Dock)
    CGFloat k = XTVScale(); CGRect r = gTVRoot.bounds;
    CGFloat top = round(XTVBarHeight() * k), bottom = gTVDock && !XDockAutoHides() ? round(CGRectGetMinY(gTVDock.frame) - 2 * k) : r.size.height;   // (a Dock that hides by itself takes no room, as on the iPad)
    return CGRectMake(0, top, r.size.width, bottom - top);
}
// A window layout on the TV: the iPad's own rule (MSBDWindowCore.x DMWindowSlotInArea: Fill, Center, the halves and quarters with their gap, Small, Large)
// for the TV's desktop, worked out in the desktop's points. CGRectNull: no such layout.
static CGRect XTVSlot(NSString *name) {
    CGFloat k = XTVScale(); CGRect f = MSBDWin_DMWindowSlotInArea(name, XRectTimes(XTVDesktopArea(), 1 / k), CGSizeMake(gTVRoot.bounds.size.width / k, gTVRoot.bounds.size.height / k));
    return CGRectIsNull(f) ? f : XRectTimes(f, k);
}
// Its size went to whole video pixels (XSnapSceneSize): a window asked to the desktop's right or bottom edge still ends there -- the two halves used to
// lie over each other. Pure (tools/test-ext15r9.sh); near: how close counts as at the edge.
static CGPoint XEdgeKept(CGRect asked, CGSize size, CGRect area, CGFloat near) {
    CGPoint at = asked.origin;
    if (asked.origin.x > area.origin.x + near && fabs(CGRectGetMaxX(asked) - CGRectGetMaxX(area)) <= near) at.x = CGRectGetMaxX(asked) - size.width;
    if (asked.origin.y > area.origin.y + near && fabs(CGRectGetMaxY(asked) - CGRectGetMaxY(area)) <= near) at.y = CGRectGetMaxY(asked) - size.height;
    return at;
}
// The box a window gets for a frame asked for: its app's size goes in whole video pixels, one with a display scene of its own keeps its shape. (scene: the
// app's size in points then.) What is shown at the screen's edge while a window is dragged there is this, so the window lands on it to the pixel.
static CGRect XTVBoxFor(MSBExt15TVApp *app, CGRect target, CGSize *scene) {
    CGFloat k = XAppScale(app), title = app.fullScreen ? 0 : kXTVTitle * k;
    if (app.external) {
        CGSize sf = [XCall(app.presenter, @"presentationView") bounds].size;
        target.size.height = round(sf.height * (target.size.width / MAX(1, sf.width))) + title;
        return target;
    }
    CGSize s = CGSizeMake(round(target.size.width / k), round((target.size.height - title) / k));
    if (!app.fullScreen) s = XSnapSceneSize(s);   // (whole-pixel video frames)
    CGSize size = CGSizeMake(s.width * k, s.height * k + title);
    if (!app.fullScreen) target.origin = XEdgeKept(target, size, XTVDesktopArea(), k);
    if (scene) *scene = s;
    return CGRectMake(round(target.origin.x), round(target.origin.y), size.width, size.height);   // (whole pixels: text and hairlines stay sharp)
}
static void XTVSetBoxFrame(MSBExt15TVApp *app, CGRect target) {
    CGFloat k = XAppScale(app), title = app.fullScreen ? 0 : kXTVTitle * k;
    UIView *box = app.box, *pv = XCall(app.presenter, @"presentationView");
    UIView *t = box.subviews.firstObject;
    if (app.external) {   // (keep the scene's aspect: the box follows the scene's shape)
        CGSize sf = pv.bounds.size; CGFloat sc = target.size.width / MAX(1, sf.width);
        target = XTVBoxFor(app, target, NULL);
        box.frame = target; if ([t isKindOfClass:[UILabel class]]) t.frame = CGRectMake(0, 0, target.size.width, title);
        pv.transform = CGAffineTransformMakeScale(sc, sc); pv.center = CGPointMake(target.size.width / 2, title + sf.height * sc / 2);
        return;
    }
    CGSize scene = CGSizeZero;
    target = XTVBoxFor(app, target, &scene);
    box.frame = target;
    if ([t isKindOfClass:[UILabel class]]) t.frame = CGRectMake(0, 0, target.size.width, title);
    app.tvFrame = CGRectMake(0, 0, scene.width, scene.height);
    XUpdateScene(app.scene, ^(id m) { ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), CGRectMake(0, 0, scene.width, scene.height)); });
    // (the scale is only written when it is another one: through the identity and back inside an animation, a 4K window's picture can swell on its way)
    CGAffineTransform scaled = CGAffineTransformMakeScale(k, k);
    if (!CGAffineTransformEqualToTransform(pv.transform, scaled)) pv.transform = scaled;
    pv.bounds = CGRectMake(0, 0, scene.width, scene.height); pv.center = CGPointMake(scene.width * k / 2, title + scene.height * k / 2);
}
// A placement of ours (Fill, a half, a layout, full screen and back) moves the window there on one spring; asked again on its way it goes on from there.
static void XTVMoveBox(MSBExt15TVApp *app, CGRect target) {
    if (app.box.hidden) { XTVSetBoxFrame(app, target); return; }
    MSBAnimateSpring(kMSBDSpringPlace, 0, kXMoves, ^{ XTVSetBoxFrame(app, target); }, nil);
}
static BOOL XTVNear(CGRect a, CGRect b, CGFloat d) {
    return fabs(a.origin.x - b.origin.x) <= d && fabs(a.origin.y - b.origin.y) <= d && fabs(a.size.width - b.size.width) <= d && fabs(a.size.height - b.size.height) <= d;
}
// The frame from before Fill or Zoom, by the iPad's own rule (TitleBarRule.h): kept while the window is still at the frame it was put at.
static BOOL XTVBackHolds(MSBExt15TVApp *app) { return MSBDTitleRecordHolds(!CGRectIsEmpty(app.backBox), XTVNear(app.box.frame, app.filledBox, 2 * XTVScale())); }
static void XTVForgetBack(UIView *box) {   // (moved or resized by hand: the frame from before is older than that)
    for (NSString *b in gTVApps) if (gTVApps[b].box == box) { gTVApps[b].backBox = CGRectZero; gTVApps[b].filledBox = CGRectZero; }
}
// A half, a quarter or Fill takes the window (from: where it stood before): kept, so that it can get that size back when it is dragged away. Out of one
// tile into another keeps the first; any other place forgets it.
static void XTVTileNote(MSBExt15TVApp *app, NSString *name, CGRect from, CGRect to) {
    BOOL in = !CGRectIsEmpty(app.untiledBox) && XTVNear(from, app.tiledBox, 2 * XTVScale());
    if (!MSBDWinIsTileName(name.UTF8String)) { app.untiledBox = app.tiledBox = CGRectZero; return; }
    if (!in) app.untiledBox = from;
    app.tiledBox = XTVBoxFor(app, to, NULL);
}
// Green = NATIVE full screen on the TV (owner 29 Sep, our standard on every engine): the app fills the whole TV (its title strip and lights go,
// the menu bar and Dock hide and come back at the edges, the bar's lights act on it); green again -- in the bar -- puts it back at its old size
// and place. One full-screen app per display: another one taking the full screen sends the first back to its window.
static void XTVFullScreenChrome(MSBExt15TVApp *app, BOOL fs) {   // the window's own title strip and lights, and its window look
    UIView *box = app.box;
    for (UIView *v in box.subviews) if ([v isKindOfClass:[UILabel class]] || v.tag == kXLightsTag) v.hidden = fs;
    XBoxLook(box, fs);
}
static void XTVZoomToggle(MSBExt15TVApp *app, NSString *bundle) {
    if (app.external || MSBExt15NeedsFullScreen(bundle)) { XL(@"[ext15] %@ can only run full screen", bundle); return; }
    if (!app.fullScreen) {
        for (NSString *b in [gTVApps.allKeys copy]) { MSBExt15TVApp *o = gTVApps[b];   // (one full-screen app per display)
            if (o != app && o.desk == app.desk && o.fullScreen && !o.external && !MSBExt15NeedsFullScreen(b)) XTVZoomToggle(o, b); }
        app.unzoomedBox = app.box.frame;
        app.fullScreen = YES; XTVFullScreenChrome(app, YES);
        XTVMoveBox(app, gTVRoot.bounds);
        XBoxToFront(app.box); XFocusScene(app.scene, @"MSBExt15TVFullScreen");
    } else {
        CGRect back = CGRectIsEmpty(app.unzoomedBox) ? XTVDesktopArea() : app.unzoomedBox;
        app.fullScreen = NO; app.unzoomedBox = CGRectZero; XTVFullScreenChrome(app, NO);
        XTVMoveBox(app, back);
    }
    XUpdateChrome(); XRelayoutTVBar();
    XL(@"[ext15] %@ %@ -> box %@, scene %@", bundle, app.fullScreen ? @"FULL SCREEN" : @"back to its window", NSStringFromCGRect(app.box.frame), NSStringFromCGRect(app.tvFrame));
}
NSString *MSBExt15TVActiveBundle(void); void MSBExt15TVWindowAction(NSString *what);
static void XTVMoveToIPad(NSString *bundle) {   // Move to iPad, of the Window menu and of the Dock's menus
    MSBExt15TVApp *app = gTVApps[bundle];
    if (!app) return;
    XTVSentToIPad(bundle, YES);
    if (!app.external) { XL(@"[ext15] %@ moves to the iPad", bundle); XTVBackShown(bundle); return; }
    // (its picture is on its own TV scene, the app itself is in front on the iPad: that scene goes to the background, the app draws on the iPad)
    id sc = app.scene; XTVBack(bundle);
    XUpdateScene(sc, ^(id m) { ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setForeground:"), NO); });
    XL(@"[ext15] %@ draws on its own TV scene: that goes to the background, the picture to the iPad", bundle);
}
// the TV bar's traffic lights (shown while a full-screen TV app is active): red = back to the iPad, yellow = minimize, green = leave full screen
BOOL MSBExt15LightAction(NSInteger which);
BOOL MSBExt15LightAction(NSInteger which) {
    if (!gTVClickRunning) return NO;
    NSString *b = MSBExt15TVActiveBundle(); MSBExt15TVApp *app = b ? gTVApps[b] : nil;
    if (!app) return YES;
    XL(@"[ext15] TV bar light %ld on %@", (long)which, b);
    if (which == 0) XTVClose(b);
    else if (which == 1) MSBExt15TVWindowAction(@"min");
    else XTVZoomToggle(app, b);
    return YES;
}
BOOL MSBExt15TVActiveIsFullScreen(void);
BOOL MSBExt15TVActiveIsFullScreen(void) { NSString *b = MSBExt15TVActiveBundle(); return b && gTVApps[b].fullScreen; }
void MSBExt15TVWindowAction(NSString *what);
void MSBExt15TVWindowAction(NSString *what) {   // the TV bar's Window menu (StatusBar.x DMOpenWindowMenu)
    XOverviewEnd(@"a window action", NO);
    if ([what isEqualToString:@"minall"]) {   // (Minimize All Windows: every window of the TV's, whichever is active)
        NSMutableArray<NSString *> *all = [NSMutableArray array];
        for (NSString *b in XTVKeysBackToFront()) if (!gTVApps[b].box.hidden && !gTVApps[b].minimized && !gTVApps[b].leaving) [all addObject:b];
        if (all.count > 1) MSBDGenieRest(YES);   // (several at once go with the Scale Effect, as on the iPad)
        for (NSString *b in all) XAnimateMinimize(gTVApps[b].box, b, NO);
        if (all.count > 1) MSBDGenieRest(NO);
        XL(@"[ext15] Window menu (TV): all windows minimized"); return; }
    MSBExt15TVApp *app = gTVActiveBundle ? gTVApps[gTVActiveBundle] : nil;
    NSString *bundle = gTVActiveBundle;
    if (!app) { XL(@"[ext15] Window menu (TV) %@: no active TV window", what); return; }
    CGRect a = XTVDesktopArea(), f = app.box.frame;
    if ([what isEqualToString:@"min"]) { XAnimateMinimize(app.box, bundle, NO); XL(@"[ext15] Window menu (TV): %@ minimized", bundle); return; }
    if ([what isEqualToString:@"allfront"] || [what isEqualToString:@"allback"]) {   // layering around a full-screen TV app (our engines' rule)
        MSBExt15TVApp *fsApp = nil; for (NSString *b in gTVApps) if (gTVApps[b].fullScreen && !gTVApps[b].box.hidden) fsApp = gTVApps[b];
        if ([what isEqualToString:@"allfront"]) { for (NSString *b in gTVApps) if (gTVApps[b] != fsApp && !gTVApps[b].box.hidden) XBoxToFront(gTVApps[b].box); }
        else if (fsApp) XBoxToFront(fsApp.box);
        XUpdateChrome(); XL(@"[ext15] Window menu (TV): %@", [what isEqualToString:@"allfront"] ? @"all windows in front of the full-screen app" : @"all windows behind it"); return; }
    if (app.fullScreen && ![what isEqualToString:@"ipad"] && ![what isEqualToString:@"min"] && ![what isEqualToString:@"zoom"]) { XL(@"[ext15] Window menu (TV) %@: %@ is full screen", what, bundle); return; }
    if ([what isEqualToString:@"zoom"]) { XTVZoomToggle(app, bundle); return; }
    if ([what isEqualToString:@"ipad"]) { XTVMoveToIPad(bundle); return; }
    CGRect target = f;
    BOOL zooms = [what isEqualToString:@"titlezoom"], fills = zooms || [what isEqualToString:@"fill"];
    if (zooms) { CGFloat zk = XTVScale(); CGRect z = MSBDTitleZoomFrame(f, a, CGSizeMake(320 * zk, 324 * zk)); if (!CGRectIsNull(z)) target = z; }   // (Zoom: the window's own shape, as large as the desktop allows)
    else if ([what isEqualToString:@"fill"]) target = a;
    else { target = XTVSlot(what); if (CGRectIsNull(target)) { XL(@"[ext15] Window menu (TV) %@: no such layout", what); return; } }   // (every other layout: the iPad's own frames)
    app.unzoomedBox = CGRectZero;
    XTVTileNote(app, fills && !zooms ? @"fill" : what, f, target);   // (572: dragged away, a tiled window gets its size from before back)
    BOOL atIt = XTVNear(f, target, 9 * XTVScale());   // (there already -- its size may be up to 8 pt off, XSnapSceneSize --: the frame from before, if any, stays)
    int record = MSBDTitleRecordOnPlace(true, fills, atIt);
    if (record == kMSBDTitleRecordTake) app.backBox = f; else if (record == kMSBDTitleRecordDrop) app.backBox = CGRectZero;
    app.box.hidden = NO; app.minimized = NO; XBoxToFront(app.box); XTVMoveBox(app, target);
    app.filledBox = CGRectIsEmpty(app.backBox) ? CGRectZero : app.box.frame;
    XL(@"[ext15] Window menu (TV) %@: %@ -> box %@, scene %@", what, bundle, NSStringFromCGRect(app.box.frame), NSStringFromCGRect(app.tvFrame));
}
// The layout the TV's active window is in now (its row is ticked, as on the iPad); nil: none. (A window's size goes in steps of 16 and 4 points: XSnapSceneSize.)
NSString *MSBExt15TVLayoutNow(void) {
    MSBExt15TVApp *app = gTVActiveBundle ? gTVApps[gTVActiveBundle] : nil;
    if (!app || app.fullScreen || app.external || app.box.hidden) return nil;
    for (NSString *n in @[@"fill", @"center", @"left", @"right", @"top", @"bottom", @"topleft", @"topright", @"bottomleft", @"bottomright", @"small", @"large"]) {
        CGRect r = XTVSlot(n);
        if (!CGRectIsNull(r) && XTVNear(r, app.box.frame, 18 * XTVScale())) return n;
    }
    return nil;
}
NSUInteger MSBExt15TVShownWindows(BOOL *overFullScreen) {   // (the TV's windows that show; *overFullScreen: one of them fills the TV and others are there too)
    NSUInteger n = 0; BOOL full = NO;
    for (NSString *b in gTVApps) if (!gTVApps[b].box.hidden) { n++; if (gTVApps[b].fullScreen) full = YES; }
    if (overFullScreen) *overFullScreen = full && n > 1;
    return n;
}
// The window keys (Window Tiling Shortcuts), a custom shortcut's layout and the window API, while a window on the TV has the keyboard: they are about that
// window and the TV's desktop, as on a Mac -- they arranged the front window of the iPad, which the user was not working in. "center" is the window at its
// size in the middle, as Globe-Control-C on the iPad. slots: this window's, then the windows' behind it. back: Return to Previous Size. NO: no TV window
// has the keyboard, the iPad's own way goes on.
static CGRect XTVKeySlot(NSString *slot, CGRect now) {
    if (![slot isEqualToString:@"center"]) return XTVSlot(slot);
    CGRect a = XTVDesktopArea();
    return CGRectMake(CGRectGetMidX(a) - now.size.width / 2, MAX(a.origin.y, CGRectGetMidY(a) - now.size.height / 2), now.size.width, now.size.height);
}
BOOL MSBExt15KeyPlace(NSArray<NSString *> *slots, BOOL back, NSString *why) {
    NSString *b = MSBExt15KeyApp();
    MSBExt15TVApp *key = b ? gTVApps[b] : nil;
    if (!key) return NO;
    XOverviewEnd(@"a window key", NO);
    if (key.external || key.fullScreen || key.leaving || key.box.hidden) { XL(@"[ext15] %@: %@ fills the TV or is away: nothing to place", why, b); return YES; }
    CGFloat near = 2 * XTVScale();
    if (back) {
        CGRect from = key.untiledBox; BOOL tiled = !CGRectIsEmpty(from) && XTVNear(key.box.frame, key.tiledBox, near);   // (moved by hand since: no way back, as on the iPad)
        key.untiledBox = key.tiledBox = CGRectZero;
        if (tiled) XTVMoveBox(key, from);
        XL(@"[ext15] %@: %@ %@", why, b, tiled ? @"back to its size before the tile" : @"has no size from before a tile"); return YES;
    }
    NSMutableArray<MSBExt15TVApp *> *wins = [NSMutableArray arrayWithObject:key];
    if (slots.count > 1) for (NSString *n in [XTVKeysBackToFront() reverseObjectEnumerator]) {   // (the windows behind it, front first)
        MSBExt15TVApp *a = gTVApps[n];
        if (a != key && !a.box.hidden && !a.minimized && !a.external && !a.fullScreen && !a.leaving) [wins addObject:a];
    }
    for (NSUInteger i = 0; i < MIN(slots.count, wins.count); i++) {
        MSBExt15TVApp *a = wins[i]; CGRect now = a.box.frame, f = XTVKeySlot(slots[i], now);
        if (CGRectIsNull(f)) continue;
        if ([slots[i] isEqualToString:@"center"]) a.untiledBox = CGRectZero;
        else if (CGRectIsEmpty(a.untiledBox) || !XTVNear(now, a.tiledBox, near)) a.untiledBox = now;
        a.unzoomedBox = CGRectZero; XTVForgetBack(a.box);
        XTVMoveBox(a, f);
        a.tiledBox = CGRectIsEmpty(a.untiledBox) ? CGRectZero : a.box.frame;
    }
    XBoxToFront(key.box);
    XL(@"[ext15] %@: %@ placed on the TV (%@)", why, b, [slots componentsJoinedByString:@", "]);
    return YES;
}
BOOL MSBExt15KeyHide(void) {   // (Command-H in a window on the TV: that window goes into its Dock icon, as a Mac hides the app; the iPad does not go Home)
    NSString *b = MSBExt15KeyApp();
    MSBExt15TVApp *a = b ? gTVApps[b] : nil;
    if (!a) return NO;
    XOverviewEnd(@"Command-H", NO);
    if (!a.box.hidden && !a.minimized && !a.leaving) XAnimateMinimize(a.box, b, NO);
    return YES;
}
// Display menu backend (StatusBar.x DMOpenDisplayMenu)
BOOL MSBExt15DisplayExtended(void);
BOOL MSBExt15DisplayExtended(void) { return gTVWindow != nil && XExternalScreen() != nil; }
BOOL MSBExt15FullScreenPref(void);
BOOL MSBExt15FullScreenPref(void) { return XPrefBool(CFSTR("extendFullScreen15"), YES); }
void MSBExt15SetPref(NSString *key, BOOL on);
void MSBExt15SetPref(NSString *key, BOOL on) {   // written the way the Settings switch does, then the same change notification
    CFPreferencesSetValue((__bridge CFStringRef)key, on ? kCFBooleanTrue : kCFBooleanFalse, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    XL(@"[ext15] Display menu: %@ = %d", key, on);
    notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
}
NSString *MSBExt15TVActiveBundle(void);
NSString *MSBExt15TVActiveBundle(void) { return (gTVActiveBundle && gTVApps[gTVActiveBundle] && !gTVApps[gTVActiveBundle].box.hidden) ? gTVActiveBundle : nil; }
void MSBExt15MoveToIPad(NSString *bundle);
void MSBExt15MoveToIPad(NSString *bundle) { if (!bundle.length) return; gTVActiveBundle = bundle; MSBExt15TVWindowAction(@"ipad"); }
void MSBExt15MoveToTV(NSString *bundle);
void MSBExt15MoveToTV(NSString *bundle) {   // the iPad Window menu's "Move to TV": the app's window goes to the TV desktop and gets focus there
    if (!bundle.length || !gTVWindow) return;
    XL(@"[ext15] Window menu (iPad): %@ moves to the TV", bundle);
    XTVAdd(bundle, XTVScale());
    MSBExt15TVApp *a = gTVApps[bundle];
    if (a) XFocusScene(a.scene, @"MSBExt15MoveToTV");
    if (a && !a.external) MSBExt15IPadHome(bundle);   // (it was the full-screen app of the iPad: its scene is on the TV now, and the iPad stayed black)
}
// Banners on the display the user is working on (owner 29 Sep): the system banner (our Mac-style one) lives in SBBannerWindow in the iPad's scene;
// when a banner is about to show while the user works on the TV (the pointer is on the TV, or a TV window has the keyboard), that window moves
// into the TV's scene at 2x (like our TV menus) and our Mac-banner frame code places the banner top right of the TV; otherwise it is (back) in
// the iPad's scene. Its content is SpringBoard's own views (not a remote view like Spotlight's), so it draws there. Clicks: XSBTap.
static __weak UIWindow *gBannerWindow; static __weak UIWindowScene *gBannerHomeScene;
// The app whose window on the TV has the hardware keyboard now (SpringBoard's own answer, its keyboard focus controller), nil when an app on the iPad, a
// window of ours or SpringBoard has it. What a key of ours is about -- Command-Q, the window keys, Command-H -- follows the keyboard, as on a Mac: the iPad
// asked only its own front app (DMActiveApp), so Command-Q typed in an app on the TV quit the app in front on the iPad.
NSString *MSBExt15KeyApp(void) {
    if (!gTVWindow || gTVWindow.hidden || !gTVApps.count) return nil;
    id ws = XCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    id kfc = [ws respondsToSelector:NSSelectorFromString(@"keyboardFocusController")] ? XCall(ws, @"keyboardFocusController") : nil;
    NSString *focus = [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? XCall(XCall(kfc, @"externalSceneWithFocus"), @"identifier") : nil;
    if (![focus isKindOfClass:[NSString class]] || !focus.length) return nil;
    for (NSString *b in gTVApps) if ([focus isEqualToString:XCall(gTVApps[b].scene, @"identifier")]) return b;
    return nil;
}
static BOOL XUserOnTV(void) {
    if (!gTVWindow || gTVWindow.hidden) return NO;
    if (gOnTV) return YES;
    id ws = XCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    id kfc = [ws respondsToSelector:NSSelectorFromString(@"keyboardFocusController")] ? XCall(ws, @"keyboardFocusController") : nil;
    NSString *focus = [kfc respondsToSelector:NSSelectorFromString(@"externalSceneWithFocus")] ? XCall(XCall(kfc, @"externalSceneWithFocus"), @"identifier") : nil;
    for (NSString *b in gTVApps) if (focus && [focus isEqualToString:XCall(gTVApps[b].scene, @"identifier")]) return YES;
    return NO;
}
static void XBannerToScene(BOOL toTV, NSString *why) {
    UIWindow *bw = gBannerWindow;
    if (!bw) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows) if ([NSStringFromClass([w class]) isEqualToString:@"SBBannerWindow"]) { bw = w; break; }
#pragma clang diagnostic pop
        gBannerWindow = bw;
    }
    if (!bw) return;
    UIWindowScene *tvScene = gTVWindow.windowScene;
    BOOL onTV = tvScene && bw.windowScene == tvScene;
    if (toTV == onTV) return;
    @try {
        if (toTV) {
            if (!gBannerHomeScene) gBannerHomeScene = bw.windowScene;
            bw.windowScene = tvScene;
            XTVFit(bw, XTVScale());
        } else {
            UIWindowScene *home = gBannerHomeScene;
            if (!home) return;
            bw.transform = CGAffineTransformIdentity;
            bw.windowScene = home;
            bw.frame = home.coordinateSpace.bounds;
        }
    } @catch (NSException *e) { XL(@"[ext15] banner window move threw %@", e); return; }
    XL(@"[ext15] banners now on the %@ (%@): SBBannerWindow bounds %@ frame %@", toTV ? @"TV" : @"iPad", why, NSStringFromCGRect(bw.bounds), NSStringFromCGRect(bw.frame));
}
// Banners on the TV (29 Sep 17:2x-17:3x). Tried and FAILED: moving SBBannerWindow into the TV's scene (drawn nowhere), a _UIPortalView of the
// banner on the TV desktop (nothing): content of a view tree that renders on the iPad's display cannot be drawn on the TV. What works: the
// banner system's own view (BNContentViewController's view) is REPARENTED into a holder in our TV desktop window (TV points, 2x) while the user
// works on the TV -- the system then presents, animates and dismisses its banners in there (our Mac-banner frames get the holder's bounds as
// the container) -- and put back into SBBannerWindow when the user works on the iPad again. TV clicks are real taps in our TV window.
static __weak UIView *gBannerHomeParent;
static UIView *XBannerContentView(void) {   // BNContentViewController's view, wherever it is now
    if (gBannerHolder.subviews.count) return gBannerHolder.subviews.firstObject;
    UIWindow *bw = nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) if ([NSStringFromClass([w class]) isEqualToString:@"SBBannerWindow"]) { bw = w; break; }
#pragma clang diagnostic pop
    NSMutableArray *st = bw ? [NSMutableArray arrayWithObject:bw] : [NSMutableArray array];
    while (st.count) { UIView *v = st.lastObject; [st removeLastObject]; if ([NSStringFromClass([v class]) isEqualToString:@"BNContentViewControllerView"]) return v; [st addObjectsFromArray:v.subviews]; }
    return nil;
}
// The holders that carry SpringBoard UI onto the TV (banners, Control Center) pass touches through where they show nothing, like
// SpringBoard's own parent of the banner view (SBFTouchPassThroughView). ROOT CAUSE of "Launchpad doesn't scroll any more" (owner, 29 Sep):
// the banner holder was a plain full-TV view with interaction on; it stays on the TV root after a banner and comes to the front with
// every banner, so every hit test on the TV desktop returned it -- the App Library found no scroll view under the cursor, and our Dock /
// panels below it could miss clicks. Now only real content (a banner, a Control Center module) takes a hit.
@interface MSBExt15PassThroughView : UIView
@end
@implementation MSBExt15PassThroughView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *h = [super hitTest:point withEvent:event];
    if (h == self || (h && h == self.subviews.firstObject && [NSStringFromClass([h class]) isEqualToString:@"BNContentViewControllerView"])) return nil;
    return h;
}
@end
static void XBannerViewTo(BOOL tv, NSString *why) {
    UIView *bn = XBannerContentView();
    if (!bn) return;
    BOOL onTV = gBannerHolder && bn.superview == gBannerHolder;
    if (tv == onTV) return;
    if (tv) {
        if (!gTVRoot) return;
        if (!gBannerHolder) {
            CGFloat k = XTVScale(); CGSize R = gTVRoot.bounds.size;
            gBannerHolder = [[MSBExt15PassThroughView alloc] initWithFrame:CGRectMake(0, 0, R.width / k, R.height / k)];
            gBannerHolder.transform = CGAffineTransformMakeScale(k, k); gBannerHolder.center = CGPointMake(R.width / 2, R.height / 2);
            gBannerHolder.userInteractionEnabled = YES; gBannerHolder.backgroundColor = UIColor.clearColor;
        }
        gBannerHomeParent = bn.superview;
        [gTVRoot addSubview:gBannerHolder];
        [gBannerHolder addSubview:bn]; bn.frame = gBannerHolder.bounds;
    } else {
        UIView *home = gBannerHomeParent;
        if (!home) return;
        XBannerLeft(why);
        [home addSubview:bn]; bn.frame = home.bounds;
        [gBannerHolder removeFromSuperview];
    }
    XL(@"[ext15] banners now on the %@ (%@): %@ in %@", tv ? @"TV" : @"iPad", why, NSStringFromClass([bn class]), NSStringFromClass([bn.superview class]));
}
// A notification shows on the display the person works on. Any other banner (a call, AirPods, Siri) is the iPad's: it answers to a finger, and some are
// drawn by another process for the iPad's display. The banner view stays on the TV after a notification there, so such a banner came up on the TV,
// also with the person at the iPad. (notification: and no other banner is up; the answer is the same for every banner that is up, so the view never
// goes to and fro between the two.)
void MSBExt15BannerWillPresent(BOOL notification);
void MSBExt15BannerWillPresent(BOOL notification) {
    XBannerViewTo(notification && XUserOnTV(), notification ? @"a banner comes" : @"a banner that is no notification");
    if (gBannerHolder.superview) [gTVRoot bringSubviewToFront:gBannerHolder];
}
static BOOL XBannerPortalClick(CGPoint tvPoint) {   // a click on SpringBoard UI shown on the TV (a banner, Control Center): a real tap in our TV window
    BOOL banner = NO;
    if (gBannerHolder.superview && gBannerHolder.subviews.count) {
        UIView *h = [gBannerHolder hitTest:[gTVRoot convertPoint:tvPoint toView:gBannerHolder] withEvent:nil];
        banner = h && h != gBannerHolder && h != gBannerHolder.subviews.firstObject;   // (empty area of the banner layer: not a banner)
    }
    BOOL cc = gCCHolder.superview && gCCHolder.subviews.count;   // (Control Center takes the whole desktop: a click outside its modules closes it)
    if (!banner && !cc) return NO;
    gTVMenuClickAt = CACurrentMediaTime();
    XL(@"[ext15] click on %@ on the TV: a real tap", banner ? @"a banner" : @"Control Center");
    XSBTap(gTVWindow, [gTVRoot convertPoint:tvPoint toView:gTVWindow]);
    return YES;
}
static void XBannerPortalRemove(NSString *why) { XBannerViewTo(NO, why); }
static BOOL XBannerOnTV(void) { return gBannerHolder.superview && gBannerHolder.subviews.count; }
static BOOL gBannerDismissHeld;   // (the dismiss timer fired while the cursor was on the banner: held back until the cursor leaves)
// The cursor is off the banner, or the banner or the TV itself goes: its time runs again, and nothing of the pause is left for the next one.
static void XBannerPauseEnds(NSString *why) {
    if (!gBannerHoverPaused) { gBannerDismissHeld = NO; return; }
    gBannerHoverPaused = NO;
    id dest = gBannerDestination;
    BOOL held = gBannerDismissHeld; gBannerDismissHeld = NO;
    if (!held || !dest || ![dest respondsToSelector:NSSelectorFromString(@"_startDismissTimer")]) { XL(@"[ext15] banner on the TV: %@ (its timer kept running)", why); return; }
    // (the fired timer is still set, and _startDismissTimer does nothing while one is -- seen 18:30: no new timer, banner stayed)
    id t = [dest respondsToSelector:NSSelectorFromString(@"dismissTimer")] ? XCall(dest, @"dismissTimer") : nil;
    if ([t respondsToSelector:NSSelectorFromString(@"invalidate")]) ((void (*)(id, SEL))objc_msgSend)(t, NSSelectorFromString(@"invalidate"));
    if ([dest respondsToSelector:NSSelectorFromString(@"setDismissTimer:")]) ((void (*)(id, SEL, id))objc_msgSend)(dest, NSSelectorFromString(@"setDismissTimer:"), nil);
    ((void (*)(id, SEL))objc_msgSend)(dest, NSSelectorFromString(@"_startDismissTimer"));
    XL(@"[ext15] banner on the TV: timer restarted (%@)", why);
}
static void XBannerLeft(NSString *why) { if (gBannerHoverPaused) MSBExt15BannerHover(nil); XBannerPauseEnds(why); }   // (the TV unplugged, a lock, the pointer away: no move of the cursor says so, 691)
static void XBannerHover(CGPoint tvPoint) {   // (from every TV cursor move while a banner is on the TV: hold its dismissal while the cursor is on it)
    if (!XBannerOnTV()) { XBannerLeft(@"it is not there any more"); return; }
    UIView *h = [gBannerHolder hitTest:[gTVRoot convertPoint:tvPoint toView:gBannerHolder] withEvent:nil];
    BOOL over = h && h != gBannerHolder && h != gBannerHolder.subviews.firstObject;
    MSBExt15BannerHover(over ? h : nil);   // (its Close button, as under the iPad's pointer: this cursor is drawn by us, UIKit reports no hover)
    if (over && !gBannerHoverPaused) { gBannerHoverPaused = YES; XL(@"[ext15] banner on the TV: paused under the cursor"); }
    else if (!over) XBannerPauseEnds(@"the cursor left it");
}
// Control Center on the TV (a click on the TV bar's Wi-Fi / battery area): presented as usual, then its view (SBControlCenterWindow's root view)
// is reparented into a TV holder (2x) like the banners -- verified 17:54 that it draws there -- and put back when it is dismissed.
// iPadOS's Command-Tab strip comes up where the person looks: while the pointer is on the TV its window goes into the TV's scene, laid out for the
// desktop's points, as the banners' window does (XBannerToScene). Only a window that is the strip's own is moved. SpringBoard keeps the strip while
// Command is down and drops it after; a window it keeps goes home at the next Command-Tab with the pointer on the iPad, and with the desktop.
static __weak UIWindow *gCmdTabWindow; static UIWindowScene *gCmdTabHome;
static void XCmdTabHome(NSString *why) {
    UIWindow *w = gCmdTabWindow; UIWindowScene *home = gCmdTabHome;
    gCmdTabWindow = nil; gCmdTabHome = nil;
    if (!w || !home || w.windowScene == home) return;
    @try { w.transform = CGAffineTransformIdentity; w.windowScene = home; w.frame = home.coordinateSpace.bounds; } @catch (NSException *e) { XL(@"[ext15] Command-Tab's window home threw %@", e); return; }
    XL(@"[ext15] Command-Tab's window back on the iPad (%@)", why);
}
static BOOL XCmdTabOwnWindow(UIWindow *w, UIViewController *strip) {   // the window shows the strip and nothing else
    if (!w || !strip) return NO;
    for (UIViewController *c = strip; c; c = c.parentViewController) if (c == w.rootViewController) return YES;
    return w.rootViewController == nil && w.subviews.count == 1 && [strip.view isDescendantOfView:w];
}
void MSBExt15CmdTabShown(UIViewController *strip) {
    UIWindow *w = strip.viewIfLoaded.window;
    XL(@"[ext15] Command-Tab: the strip %@ in %@ (level %.0f, %@, root %@)", NSStringFromCGRect(strip.viewIfLoaded.frame), NSStringFromClass([w class]), w.windowLevel, NSStringFromCGRect(w.frame), NSStringFromClass([w.rootViewController class]));
    if (!MSBExt15PointerOnTV() || gTVLocked) { XCmdTabHome(@"the pointer is on the iPad"); return; }
    if (!XCmdTabOwnWindow(w, strip) || w.windowScene == gTVWindow.windowScene) return;
    UIWindowScene *home = w.windowScene;
    @try {
        w.windowScene = gTVWindow.windowScene;
        XTVFit(w, XTVScale());
        [w layoutIfNeeded];
    } @catch (NSException *e) { XL(@"[ext15] Command-Tab's window to the TV threw %@", e); }
    gCmdTabWindow = w; gCmdTabHome = home;
    XL(@"[ext15] Command-Tab on the TV: the strip %@ in %@", NSStringFromCGRect(strip.view.frame), NSStringFromCGRect(w.bounds));
}
static void XCCBack(NSString *why) {
    [gCCTimer invalidate]; gCCTimer = nil;
    UIView *v = gCCView, *home = gCCHome;
    if (v && home && v.superview == gCCHolder) { [home addSubview:v]; v.frame = home.bounds; }
    [gCCHolder removeFromSuperview];
    if (why) XL(@"[ext15] Control Center back on the iPad side (%@)", why);
}
static void XShowControlCenterOnTV(void) {
    id cc = XCall(objc_getClass("SBControlCenterController"), @"sharedInstance");
    if (XBool(cc, @"isPresented") && gCCHolder.superview) { if ([cc respondsToSelector:NSSelectorFromString(@"dismissAnimated:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, NSSelectorFromString(@"dismissAnimated:"), YES); return; }
    if ([cc respondsToSelector:NSSelectorFromString(@"presentAnimated:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, NSSelectorFromString(@"presentAnimated:"), YES);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow *w = XCall(cc, @"window"); UIView *v = w.rootViewController.view;
        if (!v || !gTVRoot) return;
        CGFloat k = XTVScale(); CGSize R = gTVRoot.bounds.size;
        if (!gCCHolder) { gCCHolder = [[MSBExt15PassThroughView alloc] initWithFrame:CGRectMake(0, 0, R.width / k, R.height / k)]; gCCHolder.transform = CGAffineTransformMakeScale(k, k); gCCHolder.center = CGPointMake(R.width / 2, R.height / 2); }
        if (v.superview != gCCHolder) gCCHome = v.superview;   // (opened again before the 0.3 s look put it back: its home stays the iPad's, else it could never go back)
        gCCView = v;
        [gTVRoot addSubview:gCCHolder]; [gCCHolder addSubview:v]; v.frame = gCCHolder.bounds;
        XL(@"[ext15] Control Center shown on the TV");
        [gCCTimer invalidate];
        gCCTimer = [NSTimer scheduledTimerWithTimeInterval:0.3 repeats:YES block:^(NSTimer *t) { if (!XBool(cc, @"isPresented")) XCCBack(@"dismissed"); }];
    });
}
void MSBExt15ShowControlCenter(void) { gTVMenuClickAt = CACurrentMediaTime(); XShowControlCenterOnTV(); }   // (MSBDSystemMenus.m: the TV bar's Control Center icon; open there already, it puts it away)
// SpringBoard UI shown on the TV through a holder (banners, Control Center): the view of ours under a TV point that takes real touches
static BOOL XInSystemHolder(CGPoint tvPoint) {
    for (UIView *h in @[gCCHolder ?: [NSNull null], gBannerHolder ?: [NSNull null]]) {
        if (![h isKindOfClass:[UIView class]] || !h.superview || !h.subviews.count) continue;
        UIView *hit = [h hitTest:[gTVRoot convertPoint:tvPoint toView:h] withEvent:nil];
        if (hit && hit != h) return YES;
    }
    return NO;
}
CGRect MSBExt15BannerContainer(CGRect cb);
CGRect MSBExt15BannerContainer(CGRect cb) {   // (where the banner view is NOW: the bounds iPadOS asks with are those of the display it was on before MSBExt15BannerWillPresent)
    if (gBannerHolder.superview && gBannerHolder.subviews.count) return gBannerHolder.bounds;
    CGRect home = gBannerHomeParent ? gBannerHomeParent.bounds : CGRectZero;
    return CGRectIsEmpty(home) ? cb : home;
}
// A TV window whose app died (crashed / was killed) holds a dead scene: its box stayed grey on the TV and the Dock only brought that box
// forward instead of hosting the relaunched app (29 Sep 20:57, Notes). Stale = its scene is no longer one of FBSceneManager's scenes.
static BOOL XTVAppStale(MSBExt15TVApp *a) {
    if (!a.scene) return YES;
    id mgr = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
    SEL q = NSSelectorFromString(@"scenesPassingTest:");
    if (![mgr respondsToSelector:q]) return NO;
    id target = a.scene;
    NSArray *list = ((id (*)(id, SEL, id))objc_msgSend)(mgr, q, ^BOOL(id sc) { return sc == target; });
    return list.count == 0;
}
static void XTVDropStale(NSString *bundle, NSString *why) {
    MSBExt15TVApp *a = gTVApps[bundle];
    if (!a || !XTVAppStale(a)) return;
    @try { ((void (*)(id, SEL))objc_msgSend)(a.presenter, NSSelectorFromString(@"invalidate")); } @catch (id e) {}
    [a.box removeFromSuperview];
    [gTVApps removeObjectForKey:bundle];
    BOOL wasActive = [gTVActiveBundle isEqualToString:bundle];
    if (wasActive) gTVActiveBundle = nil;
    XRefreshDock(); XUpdateChrome();
    if (wasActive) XTVFocusNext(nil, @"MSBExt15TVNextWindow");
    XL(@"[ext15] %@'s TV window closed: its app is gone (%@)", bundle, why);
}
static void XTVWatchStale(void) {
    for (NSString *b in gTVApps.allKeys) XTVDropStale(b, @"watch");
    for (NSString *b in gTVSentToIPad.allObjects) if (!XSceneQuiet(b)) XTVSentToIPad(b, NO);   // (it has ended: opened again it goes where it always goes)
}
static BOOL XTVBringBack(NSString *bundle) {   // already on the TV (maybe minimized): its window comes back and to the front (macOS Dock click)
    XTVSentToIPad(bundle, NO);
    XTVDropStale(bundle, @"Dock click");
    MSBExt15TVApp *on = gTVApps[bundle];
    if (!on) return NO;
    XOverviewEnd(@"a window comes forward", YES);
    XDeskBring(on);   // (from another desktop of the display)
    BOOL wasHidden = on.box.hidden || on.minimized;
    XTVSceneFollows(on, bundle, NO);   // (first: the keyboard is not given to an app in the background)
    XBoxToFront(on.box); XFocusScene(on.scene, @"MSBExt15TVDock");
    if (wasHidden) XAnimateMinimize(on.box, bundle, YES); else on.box.hidden = NO;
    XL(@"[ext15] Dock: %@'s TV window to the front", bundle);
    return YES;
}
BOOL MSBExt15HasTVWindow(NSString *bundle) { return bundle.length && gTVApps[bundle] && !gTVApps[bundle].external; }
BOOL MSBExt15SurfaceOnTV(NSString *bundle);
BOOL MSBExt15SurfaceOnTV(NSString *bundle) {
    if (bundle.length && gTVApps[bundle] && XTVGoneNow(@"the iPad's Dock asked for an app on it")) return NO;   // (the TV has gone: the app is back on the iPad now, and the Dock goes on as for any app)
    return bundle.length && gTVApps[bundle] && !gTVApps[bundle].external && XTVBringBack(bundle);
}
// ---------- opens between the TV and the iPad ----------
// SpringBoard carries out an app's open request (a link, a game its launcher starts) only while the app is in sight on the iPad, is a view service
// or holds the entitlement com.apple.springboard.openurlinbackground (-[SBMainWorkspace _handleUserActionRequest:options:...], iPadOS 15.6.1).
// An app on the TV desktop is in no layout state of the iPad, so every link in it was refused: "neither visible nor entitled, so may not perform
// un-trusted user actions" (21 Dec 2026). Its window IS in sight, on the TV: for that one entitlement the answer is then yes. A minimized TV
// window, a locked iPad and an app that is not on the TV keep the system's own answer. Pure (tools/test-ext15r8.sh).
static BOOL XTVMayOpen(BOOL has, BOOL asksOpen, BOOL onTV, BOOL minimized, BOOL locked) { return has || (asksOpen && onTV && !minimized && !locked); }
static BOOL (*oHasEntitlement)(id, SEL, NSString *);
static BOOL hHasEntitlement(id self, SEL _cmd, NSString *name) {
    BOOL has = oHasEntitlement(self, _cmd, name);
    if (has || !gTVWindow || ![name isKindOfClass:[NSString class]] || ![name isEqualToString:@"com.apple.springboard.openurlinbackground"] || ![NSThread isMainThread]) return has;
    SEL bs = NSSelectorFromString(@"bundleIdentifier");
    NSString *b = [self respondsToSelector:bs] ? ((id (*)(id, SEL))objc_msgSend)(self, bs) : nil;
    MSBExt15TVApp *a = [b isKindOfClass:[NSString class]] && b.length ? gTVApps[b] : nil;
    if (!a || !XTVMayOpen(NO, YES, YES, a.box.hidden, gTVLocked)) return NO;
    XL(@"[ext15] %@ asks to open something from its TV window: allowed, it is in sight there", b);
    return YES;
}
BOOL MSBExt15InSightOnTV(NSString *bundle);
BOOL MSBExt15InSightOnTV(NSString *bundle) { MSBExt15TVApp *a = bundle.length ? gTVApps[bundle] : nil; return a && !a.box.hidden && !gTVLocked; }
// (an app's own request with a link: carried out on the TV when it belongs there, else SpringBoard's own way with its own checks)
static void (*oUserAction)(id, SEL, id, id, id, id, id);
static void hUserAction(id self, SEL _cmd, id request, id options, id settings, id origin, id result) {
    BOOL done = NO;
    if (gMSBExt15Armed && MSBExt15DesktopUp() && [NSThread isMainThread]) {
        @try { done = MSBExt15UserAction(request, options, origin, result); } @catch (NSException *e) { XL(@"[ext15] an app's open request threw %@", e); }
    }
    if (!done) oUserAction(self, _cmd, request, options, settings, origin, result);
}
// Where an open request goes while the desktop is up. 0: the iPad, as without a TV. 1: the app lives on the TV: its TV window comes forward there
// with the link (on the iPad its scene would have been brought to the front in the TV's geometry: nothing to see). 2: an app on the TV opens one
// that has no window on the iPad: it opens on the TV too, as on a Mac -- a window next to it, or over the whole TV when it has to fill the screen
// (a game its launcher starts). An app that only draws on the TV in its own TV scene is itself on the iPad: the windows it opens open there.
// Pure (tools/test-ext15r8.sh).
static int XTVOpenRoute(BOOL desktop, BOOL targetOnTV, BOOL openerOnTV, BOOL openerOwnTVScene, BOOL targetHasIPadWindow, BOOL windowable) {
    if (!desktop) return 0;
    if (targetOnTV) return 1;
    if (!openerOnTV || targetHasIPadWindow) return 0;
    return openerOwnTVScene && windowable ? 0 : 2;
}
// Does the app that asked leave the TV? One that goes back to the app it was opened from (a game back to its launcher): on an iPad the opened app
// takes its place and it goes to the background. Left where it was it stayed in the foreground behind the launcher, running and with its sound
// on. The same for a full-screen app of the iPad with its own TV scene when an app on the TV takes over. Pure.
static BOOL XTVOpenerLeaves(BOOL openerOnTV, BOOL backToItsOpener, BOOL openerOwnTVScene, int route, BOOL same) {
    return openerOnTV && !same && (backToItsOpener || (route == 1 && openerOwnTVScene));
}
// An app with its own TV scene that has just left (its game went back to its launcher): that scene goes on for the half second the iPad takes to go
// Home, and the 1 s watch put it back, black, over the launcher until the game's process ended (5 s). Not picked up again for 3 s. Pure.
static BOOL XTVJustLeft(double leftAt, double now) { return leftAt > 0 && now >= leftAt && now - leftAt < 3.0; }
static NSMutableDictionary<NSString *, NSNumber *> *gTVLeftAt;
static NSMutableDictionary<NSString *, NSString *> *gTVOpenedBy;   // (an app opened on the TV by another app there -> that app)
int MSBExt15OpenRoute(NSString *bundle, NSString *origin, BOOL hasWindow, BOOL windowable);
int MSBExt15OpenRoute(NSString *bundle, NSString *origin, BOOL hasWindow, BOOL windowable) {
    if (!MSBExt15DesktopUp() || !bundle.length || gTVLocked) return 0;
    if (gTVApps[bundle] && XTVGoneNow(@"an open request for an app on it")) return 0;
    XTVDropStale(bundle, @"open request");   // (its process has ended: a new start, not a window to bring forward)
    MSBExt15TVApp *t = MSBDMemoryLaunchWaits(bundle) ? nil : gTVApps[bundle], *o = origin.length ? gTVApps[origin] : nil;   // (nor one whose quit still ends)
    return XTVOpenRoute(YES, t && !t.external, o && !o.box.hidden, o.external, hasWindow, windowable);
}
// The open itself (route 1 and 2; route 0: SpringBoard's own open goes on after this), and the opener's leave.
void MSBExt15OpenOnTV(NSString *bundle, NSString *origin, int route);
void MSBExt15OpenOnTV(NSString *bundle, NSString *origin, int route) {
    MSBExt15TVApp *o = origin.length ? gTVApps[origin] : nil;
    BOOL same = [origin isEqualToString:bundle], back = o && [gTVOpenedBy[origin] isEqualToString:bundle];
    if (route) XL(@"[ext15] open request for %@ from %@: %@", bundle, origin, route == 1 ? @"it lives on the TV, its window comes forward there" : @"from the TV, it opens on the TV");
    if (route == 1) XTVBringBack(bundle);
    if (route == 2) {
        if (!gTVOpenedBy) gTVOpenedBy = [NSMutableDictionary dictionary];
        if (!same) gTVOpenedBy[bundle] = origin;
        gTVMenuClickAt = 0; XTVAddFwd(bundle);
    }
    if (!XTVOpenerLeaves(o != nil, back, o.external, route, same)) return;
    BOOL ownScene = o.external;
    if (ownScene) { if (!gTVLeftAt) gTVLeftAt = [NSMutableDictionary dictionary]; gTVLeftAt[origin] = @(CACurrentMediaTime()); }
    XL(@"[ext15] %@ went %@: it leaves the TV", origin, back ? @"back to the app that opened it" : @"to an app on the TV");
    [gTVOpenedBy removeObjectForKey:origin];
    gTVBackQuiet = YES; XTVBack(origin); gTVBackQuiet = NO;
    if (ownScene && route) MSBExt15IPadHome(origin);
}
// The scene a link for an app on the TV is handed to: the one shown there (nil: the app is not on the TV, or only with its own TV scene).
id MSBExt15TVSceneOf(NSString *bundle);
id MSBExt15TVSceneOf(NSString *bundle) { MSBExt15TVApp *a = bundle.length ? gTVApps[bundle] : nil; return a && !a.external ? a.scene : nil; }
// The apps on the TV by their windows, back to front (a dictionary has no order).
static NSArray<NSString *> *XTVKeysBackToFront(void) {
    NSArray<UIView *> *views = gTVRoot.subviews;
    return [[gTVApps.allKeys copy] sortedArrayUsingComparator:^NSComparisonResult(NSString *x, NSString *y) {
        MSBExt15TVApp *a = gTVApps[x], *b = gTVApps[y];
        NSInteger i = a.box && [views containsObject:a.box] ? (NSInteger)[views indexOfObject:a.box] : -1, j = b.box && [views containsObject:b.box] ? (NSInteger)[views indexOfObject:b.box] : -1;
        return i < j ? NSOrderedAscending : i > j ? NSOrderedDescending : [x compare:y];
    }];
}
// Is this app, one that has to fill the screen, under another such app that is shown? On the iPad only the one in front has the screen. Pure
// (tools/test-ext15r8.sh): the two lists run back to front.
static BOOL XTVCovered(NSUInteger index, NSArray<NSNumber *> *fillsScreen, NSArray<NSNumber *> *shown) {
    if (index >= fillsScreen.count || !fillsScreen[index].boolValue) return NO;
    for (NSUInteger i = index + 1; i < fillsScreen.count; i++) if (fillsScreen[i].boolValue && shown[i].boolValue) return YES;
    return NO;
}
static BOOL XTVCoveredByFullScreen(NSString *bundle, NSArray<NSString *> *order) {
    NSMutableArray<NSNumber *> *fills = [NSMutableArray array], *shown = [NSMutableArray array];
    for (NSString *b in order) { MSBExt15TVApp *a = gTVApps[b]; [fills addObject:@(MSBExt15NeedsFullScreen(b))]; [shown addObject:@(a && a.box && !a.box.hidden)]; }
    // (an app already taken off the TV, earlier in the same walk, no longer covers anything: it stands before this one in the order anyway)
    return XTVCovered([order indexOfObject:bundle], fills, shown);
}
// A double-click on a TV window's title strip (58n: it did nothing; KT 4 Dec): the iPad's own setting, Settings > Windows & Multitasking >
// Double-Tap a Title Bar to (titleBarDoubleTap, TitleBarRule.h, read as the iPad reads it, for an app window), done by the TV Window menu's own
// code: Fill = its Fill Screen; Minimize = its Minimize; Zoom = as large as the desktop allows in the window's own shape; Do Nothing / never set =
// nothing. At Fill or at its zoomed frame a second double-click gives back the frame from before (XTVTitleBack, TitleBarRule.h). Two clicks on the same window's strip within 0.5 s and 6 pt (x the TV scale) of each other; a third starts again. Pure parts:
// XStripDoubleClick, XStripDoubleClickVerb (tools/test-ext15r6.sh).
static BOOL XStripDoubleClick(BOOL sameBox, double prevAt, CGPoint prevPt, double now, CGPoint pt, double interval, double slop) {
    return sameBox && prevAt > 0 && now >= prevAt && now - prevAt <= interval && fabs(pt.x - prevPt.x) <= slop && fabs(pt.y - prevPt.y) <= slop;
}
static NSString *XStripDoubleClickVerb(int action) {
    if (action == kMSBDTitleFill) return @"fill";
    if (action == kMSBDTitleZoom) return @"titlezoom";
    if (action == kMSBDTitleMinimize) return @"min";
    return nil;
}
static int XTitleDoubleTapSetting(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDTitleDoubleTapKey), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int r = MSBDTitleActionFromStored(v && CFGetTypeID(v) == CFStringGetTypeID() ? [(__bridge NSString *)v UTF8String] : NULL);
    if (v) CFRelease(v);
    return MSBDTitleActionFor(r, false);
}
// The way back of a double-click on a window that is still where Fill or Zoom put it. NO: there is none, the double-click does what it does.
static BOOL XTVTitleBack(NSString *bundle, int action) {
    MSBExt15TVApp *app = gTVApps[bundle];
    if (!app || app.fullScreen) return NO;
    BOOL holds = XTVBackHolds(app);
    if (MSBDTitleStep(action, holds, holds) != kMSBDTitleBack) return NO;
    CGRect back = app.backBox; app.backBox = CGRectZero; app.filledBox = CGRectZero;
    XTVMoveBox(app, back);
    XL(@"[ext15] double-click on %@'s title strip: back to %@", bundle, NSStringFromCGRect(back));
    return YES;
}
static void XStripClicked(UIView *box, NSString *bundle, CGPoint tvPoint) {
    static __weak UIView *prevBox; static double prevAt; static CGPoint prevPt;
    double now = CACurrentMediaTime(), k = XTVScale();
    BOOL dbl = XStripDoubleClick(prevBox == box, prevAt, prevPt, now, tvPoint, 0.5, 6 * k);
    prevBox = dbl ? nil : box; prevAt = dbl ? 0 : now; prevPt = tvPoint;
    if (!dbl) return;
    int action = XTitleDoubleTapSetting(); NSString *verb = XStripDoubleClickVerb(action);
    XL(@"[ext15] double-click on %@'s title strip: Double-Tap a Title Bar to: %s%@", bundle, MSBDTitleActionName(action), verb ? [@" -> Window menu (TV) " stringByAppendingString:verb] : @" (nothing)");
    if (!verb) return;
    gTVActiveBundle = bundle;   // (the menu acts on the TV's active window: this one, the click has just focused it)
    if (XTVTitleBack(bundle, action)) return;
    MSBExt15TVWindowAction(verb);
}
// Pure (tools/test-ext15r7.sh): is a window's app asleep that must not be? An app shown on the display is in the foreground while the iPad is unlocked
// (MSBExt15TVSceneSettings holds that for every update that passes it); put in the background by another way, its picture stays and no click or scroll
// reaches it, until a lock and an unlock.
static BOOL XWindowAsleep(BOOL saysForeground, BOOL foreground, BOOL locked) { return saysForeground && !foreground && !locked; }
static void XTVWakeWindow(MSBExt15TVApp *a, NSString *bundle) {   // (asked when a window is pressed, never at rest)
    id st = XCall(a.scene, @"settings"); SEL fg = NSSelectorFromString(@"isForeground");
    if (!XWindowAsleep([st respondsToSelector:fg], XBool(st, @"isForeground"), gTVLocked) || !XBool(a.scene, @"isValid")) return;
    XL(@"[ext15] %@ was in the background with its window on the display: woken by the press", bundle);
    XUpdateScene(a.scene, ^(id m) { if ([m respondsToSelector:NSSelectorFromString(@"setForeground:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setForeground:"), YES); });
}
static BOOL XCursorClickApp(CGPoint tvPoint, int kind) {
    // top-most box first (the last subview of the TV root is in front)
    for (UIView *box in [gTVRoot.subviews reverseObjectEnumerator]) {
        __block NSString *bundle = nil; __block MSBExt15TVApp *app = nil;
        [gTVApps enumerateKeysAndObjectsUsingBlock:^(NSString *k, MSBExt15TVApp *a, BOOL *stop) { if (a.box == box) { bundle = k; app = a; *stop = YES; } }];
        if (!app) { if (XChromeCovers(box, tvPoint)) return NO; continue; }   // (our own chrome in front: ours)
        if (box.hidden || !CGRectContainsPoint(box.frame, tvPoint)) continue;   // (a minimized window is not there)
        XBoxToFront(box);   // macOS: the clicked window comes to the front (below our menu bar, Dock and cursor)
        XTVWakeWindow(app, bundle);
        if (kind == 1 || kind == 2 || kind == MSBDABTVRightClick) XFocusScene(app.scene, @"MSBExt15TVClick");
        UIView *pv = XCall(app.presenter, @"presentationView");
        CGPoint sp = [gTVRoot convertPoint:tvPoint toView:pv];
        if (!pv || !CGRectContainsPoint(pv.bounds, sp)) {
            UIView *lights = XBoxLights(box);
            NSInteger light = kind == 1 && lights && !lights.hidden ? MSBExt15LightAt(lights, gTVRoot, tvPoint) : -1;   // (the light whose cell the cursor is in, as a click on the iPad's: 58k)
            if (light == 0) {
                NSString *b = bundle; dispatch_async(dispatch_get_main_queue(), ^{ XTVClose(b); });   // (close = quit, like the iPad's red; also for apps with their own TV scene)
                return YES;
            }
            if (light == 1) {
                XAnimateMinimize(box, bundle, NO);   // minimized: the app stays on the TV, in the background; its Dock icon brings it back
                XL(@"[ext15] yellow light of %@: minimized (Dock icon brings it back)", bundle);
                return YES;
            }
            if (light == 2 && !app.external) {
                XL(@"[ext15] green light of %@", bundle); XTVZoomToggle(app, bundle);
                return YES;
            }
            XL(@"[ext15] click on %@'s title strip", bundle);
            if (kind == 1) XStripClicked(box, bundle, tvPoint);
            return YES; }
        XAppTap(bundle, sp, kind);
        return YES;
    }
    return NO;
}
// tvext_<bundle>: an app that made its OWN external-display scene (UIScreen API apps: games, video, PPSSPP -- it moves its window to any connected
// screen by itself, no setting) is shown as a window box on our TV desktop: its external scene (display = the TV, full TV size) hosted by a
// presenter of ours, scaled into the box. Nothing about the scene is changed (SpringBoard's SBExternalDisplayPresenter still owns it).
static void XTVAddExternal(NSString *bundle) {
    if (!gTVWindow) return;
    if (!gTVApps) gTVApps = [NSMutableDictionary dictionary];
    if (gTVApps[bundle]) { XL(@"[ext15] %@ is already on the TV", bundle); return; }
    id mgr = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
    if (![mgr respondsToSelector:NSSelectorFromString(@"scenesPassingTest:")]) return;
    NSArray *list = ((id (*)(id, SEL, id))objc_msgSend)(mgr, NSSelectorFromString(@"scenesPassingTest:"), ^BOOL(id sc) {
        NSString *i = XCall(sc, @"identifier"); if (!XSceneIsOf(i, bundle)) return NO;
        return [XCall(XCall(sc, @"settings"), @"displayConfiguration") isEqual:XCall(XExternalScreen(), @"displayConfiguration")] || [i containsString:@"AirPlay"]; });
    id scene = list.firstObject;
    if (!scene) { XL(@"[ext15] tvext: %@ has no external-display scene of its own", bundle); return; }
    id sst = XCall(scene, @"settings");
    if (!sst || ![sst respondsToSelector:NSSelectorFromString(@"frame")]) { XL(@"[ext15] tvext: %@'s own TV scene has no settings to read", bundle); return; }
    CGRect sf = ((CGRect (*)(id, SEL))objc_msgSend)(sst, NSSelectorFromString(@"frame"));
    CGRect b = gTVRoot.bounds;
    BOOL fs = XWantsFullScreen(bundle);   // (PPSSPP: UIRequiresFullScreen -> the whole TV, like the iPad)
    double k = XTVScale(), title = fs ? 0 : kXTVTitle * k;
    double w = fs ? b.size.width : round(b.size.width * 0.46), h = round(w * sf.size.height / MAX(1, sf.size.width));
    double scale = w / MAX(1, sf.size.width);
    NSUInteger n = gTVApps.count;
    CGRect boxFrame = fs ? CGRectMake(0, round((b.size.height - h) / 2), w, h)
                         : CGRectMake(round(b.size.width * 0.05) + n * 0.25 * b.size.width, round(b.size.height * 0.14) + n * 0.12 * b.size.height, w, h + title);
    MSBExt15TVApp *a = [MSBExt15TVApp new];
    a.scene = scene; a.external = YES; a.fullScreen = fs; a.desk = gTVDesks.now;
    UIView *box = [[UIView alloc] initWithFrame:boxFrame];
    box.clipsToBounds = YES; XBoxLook(box, fs);
    if (!fs) XBoxAddLights(box, k, title, YES);   // traffic lights: the iPad's own (58k); green is off -- a window of the app's own TV scene has no full screen here
    id p = nil; UIView *pv = nil;   // (as XTVAdd: no presenter, no box)
    @try {
        id pm = XCall(scene, @"uiPresentationManager"); SEL mk = NSSelectorFromString(@"createPresenterWithIdentifier:priority:");
        if (pm && [pm respondsToSelector:mk]) p = ((id (*)(id, SEL, id, long))objc_msgSend)(pm, mk, @"MSBExt15TVExt", 10L);
        if (p && [p respondsToSelector:NSSelectorFromString(@"activate")]) ((void (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"activate"));
        pv = XCall(p, @"presentationView");
    } @catch (NSException *e) { XL(@"[ext15] tvext: %@'s presenter threw %@", bundle, e); pv = nil; }
    if (![pv isKindOfClass:[UIView class]]) {
        XL(@"[ext15] tvext: %@'s own TV scene cannot be shown in a box (no presenter)", bundle);
        @try { if (p) ((void (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"invalidate")); } @catch (id e) {}
        return;
    }
    pv.bounds = CGRectMake(0, 0, sf.size.width, sf.size.height);
    pv.transform = CGAffineTransformMakeScale(scale, scale);
    pv.center = CGPointMake(w / 2, title + h / 2);
    [box addSubview:pv];
    [gTVRoot addSubview:box]; XBoxToFront(box);
    XAnimateIn(box);
    a.presenter = p; a.box = box;
    gTVApps[bundle] = a;
    XBoxLightsFollow(box, bundle);
    XL(@"[ext15] tvext: %@'s own TV scene %@ (%@) in a box at %@, scale %.3f%@", bundle, XCall(scene, @"identifier"), NSStringFromCGRect(sf), NSStringFromCGRect(boxFrame), scale, fs ? @" FULL SCREEN" : @"");
    if (fs) XFocusScene(scene, @"MSBExt15TVFullScreen");
    XRefreshDock();
    XUpdateChrome();
}
// style_<bundle>[_<n>]: the scene's userInterfaceStyle (0 unspecified, 1 light, 2 dark) and the TV/iPad screens' styles; with <n>: set it
static void XStyle(NSArray *q) {
    MSBExt15TVApp *a = gTVApps[q[1]];
    id scene = a ? a.scene : XSceneFor(q[1]);
    id st = XCall(scene, @"settings");
    SEL sel = NSSelectorFromString(@"userInterfaceStyle");
    long cur = [st respondsToSelector:sel] ? ((long (*)(id, SEL))objc_msgSend)(st, sel) : -1;
    XL(@"[ext15] style of %@: scene %ld; iPad screen trait %ld, TV screen trait %ld", q[1], cur, (long)[UIScreen mainScreen].traitCollection.userInterfaceStyle, (long)XExternalScreen().traitCollection.userInterfaceStyle);
    if (q.count > 2 && scene) {
        long want = [q[2] integerValue];
        XUpdateScene(scene, ^(id m) { ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setUserInterfaceStyle:"), want); });
        XL(@"[ext15] style of %@ set to %ld", q[1], want);
    }
}
// Red on a TV window = close, like red on the iPad in our engines (DMLightAction: force quit, which also closes its iPad window).
// ROOT CAUSE of "red brings the app back to the iPad" (owner, 29 Sep): red was mapped on purpose to XTVBack (the scene handed back to
// the iPad's display + its iPad window restored). Now: the frame is remembered, the window zooms out and leaves the TV, the app is
// taken off our TV list FIRST (so the TV foreground guard and the TV watchers let it go), then quit through the iPad's own force-quit
// path -- its scene is never given back to the iPad. The TV Dock opens it again on the TV.
void MSBExt15ForceQuitBundle(NSString *bundle);   // (StatusBar.x: DMForceQuitBundle)
static void XTVRememberFrame(NSString *bundle);
// ROOT CAUSE of "closing an app on the TV desktop, it initially goes sideways" (KT's look, 3 Dec; 58k): red (and Move to iPad) started the
// window's 0.16 s way out and, in the same turn, gave the scene the iPad's display, frame and orientation back -- while the window on the
// TV was still showing that scene live. The app laid itself out for the iPad (a portrait-shaped frame, turned a quarter) inside a
// window still on the TV: sideways for the length of the animation. The order is now the one a person sees: the window's picture leaves
// the TV, THEN the scene is handed back (the animation's own end runs the rest; nothing is timed). Pure (tools/test-ext15r5.sh): does the
// way off the TV wait for the window's picture -- only a window that is really being shown, and only once.
static BOOL XTVPictureFirst(BOOL boxInWindow, BOOL boxHidden, BOOL desktopShown, BOOL alreadyLeaving) {
    return boxInWindow && !boxHidden && desktopShown && !alreadyLeaving;
}
static void XTVQuitNext(NSString *bundle, NSNumber *asked) {   // (its scene is back with the iPad: given a moment to settle there)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBExt15QuitGoesOn(bundle, asked.intValue); });
}
static void XTVClose(NSString *bundle) {
    MSBExt15TVApp *a = gTVApps[bundle];
    if (!a || a.leaving) return;   // (leaving: red was pressed already, its picture is on the way out)
    // (the quit is under way from here on, 679: nothing said so until it ran 0.4 s later, so the app opened again meanwhile came up and was ended by it.
    //  Such an open waits for the quit's end now, as on the iPad, and the quit is for the process of now)
    if (!a.quits) a.quits = @(MSBExt15QuitLeaving(bundle));
    NSNumber *asked = a.quits;
    XOverviewEnd(@"a window closes", NO);
    UIView *goingBox = a.box; id goingPresenter = a.presenter;
    if (XTVPictureFirst(goingBox.superview != nil, goingBox.hidden, gTVWindow && !gTVWindow.hidden, a.leaving)) {
        a.leaving = YES;
        XAnimateOut(goingBox, ^{ goingBox.hidden = YES; a.leaving = NO; if (gTVApps[bundle] == a) XTVClose(bundle); else XTVQuitNext(bundle, asked); });   // (taken back by another way meanwhile -- the TV unplugged --: that way did the rest, but for the quit)
        return;
    }
    XTVRememberFrame(bundle);
    [gTVApps removeObjectForKey:bundle];
    if ([gTVActiveBundle isEqualToString:bundle]) gTVActiveBundle = nil;
    @try { ((void (*)(id, SEL))objc_msgSend)(goingPresenter, NSSelectorFromString(@"invalidate")); } @catch (id e) {}
    [goingBox removeFromSuperview];
    // ROOT CAUSE of "closed on the TV, then it opens grey until a respring" (owner 2 Oct; reproduced 00:33 with Settings): the app was killed
    // while its scene was configured for the TV display, and the scene then died there -- afterwards FrontBoard had no scene of the app at all
    // (ext15_scenes: none) while SpringBoard kept updating its dead "sceneID:<bundle>-default" every 0.3 s, so every later launch (TV Dock or
    // iPad) got a window with nothing in it. The scene goes back to the iPad's display first (as Move to iPad does, its iPad window stays
    // hidden), and the app is quit from there, the way red on the iPad quits it.
    if (!a.external && a.scene && a.oldDisplay) {
        @try {
            XUpdateScene(a.scene, ^(id m) {
                ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"setDisplayConfiguration:"), a.oldDisplay);
                ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), a.oldFrame);
                ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), a.oldOrientation);
            });
        } @catch (NSException *e) { XL(@"[ext15] close: giving %@'s scene back to the iPad threw %@", bundle, e); }
    }
    XRefreshDock(); XTVFocusNext(nil, @"MSBExt15TVNextWindow");   // (the window behind it is the active one now, as on a Mac)
    XL(@"[ext15] red on %@'s TV window: closed (scene back on the iPad's display, then quit like red on the iPad); not shown on the iPad", bundle);
    XTVQuitNext(bundle, asked);
}
void MSBExt15CloseOnTV(NSString *bundle);   // (StatusBar.x DMForceQuitBundle: Force Quit of an app whose window is on the TV = its red light)
void MSBExt15CloseOnTV(NSString *bundle) { XTVClose(bundle); }
// A TV window's frame as fractions of the desktop it was laid out in, pure (tools/test-ext15r3.sh). NO (nothing is stored) for a desktop without
// a size, a frame that is not finite, an empty one, or one wholly outside the desktop: one such value in ext15Frames used to come back as a
// window nobody could reach.
static BOOL XTVFrameFractions(CGRect frame, CGSize desktop, CGRect *out) {
    if (!(desktop.width >= 1) || !(desktop.height >= 1)) return NO;
    CGFloat v[4] = { frame.origin.x / desktop.width, frame.origin.y / desktop.height, frame.size.width / desktop.width, frame.size.height / desktop.height };
    for (int i = 0; i < 4; i++) if (!isfinite(v[i])) return NO;
    if (v[2] < 0.02 || v[3] < 0.02 || v[2] > 1.0 || v[3] > 1.0) return NO;
    if (v[0] >= 1.0 || v[1] >= 1.0 || v[0] + v[2] <= 0 || v[1] + v[3] <= 0) return NO;
    if (out) *out = CGRectMake(v[0], v[1], v[2], v[3]);
    return YES;
}
static void XTVRememberFrame(NSString *bundle) {
    MSBExt15TVApp *a = gTVApps[bundle];
    if (a.fullScreen && CGRectIsEmpty(a.unzoomedBox)) return;   // (it filled the TV from its start: no window frame of its own to remember -- 2 Dec, with
                                                               //  the full-screen option off it then opened as a window of the whole TV, its title strip under the menu bar)
    if (!a.external && a.box) { XTVLoadFrames();
        CGRect keep = CGRectIsEmpty(a.unzoomedBox) ? a.box.frame : a.unzoomedBox;
        // (stored as fractions of the desktop: the same place and size at 4K and at 1080p. Of the size the desktop was BUILT for, which is the
        //  size its windows were laid out in -- not of the root view's size at this moment; and only a frame that is one: XTVFrameFractions)
        CGRect frac = CGRectZero;
        if (!XTVFrameFractions(keep, gTVBuiltSize.width >= 1 ? XTVDesk() : gTVRoot.bounds.size, &frac)) {
            XL(@"[ext15] %@'s TV window frame %@ is not remembered (desktop %@)", bundle, NSStringFromCGRect(keep), NSStringFromCGSize(XTVDesk())); return; }
        keep = frac;
        gTVRememberedFrames[bundle] = [NSValue valueWithCGRect:keep];
        if (!gTVRememberedPoints) gTVRememberedPoints = [NSMutableDictionary dictionary];
        gTVRememberedPoints[bundle] = @(round(gTVRoot.bounds.size.width / XTVScale()));
        CFPreferencesSetValue(CFSTR(MSBD_TV_FRAMES_POINTS_KEY), (__bridge CFDictionaryRef)[gTVRememberedPoints copy], CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        // (kept across resprings: our preferences, key ext15Frames = { bundle: "{{x, y}, {w, h}}" })
        NSMutableDictionary *store = [NSMutableDictionary dictionary];
        [gTVRememberedFrames enumerateKeysAndObjectsUsingBlock:^(NSString *k, NSValue *v, BOOL *stop) { store[k] = NSStringFromCGRect(v.CGRectValue); }];
        CFPreferencesSetValue(CFSTR("ext15Frames"), (__bridge CFDictionaryRef)store, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost); }
}
// The orientation an app's scene gets back on the iPad: the one it had when it left -- unless the iPad was turned meanwhile and the scene had
// been following the iPad's orientation then: it follows it now too (it came back with the old one, sideways). An app that kept an
// orientation of its own (a landscape-only game on an upright iPad) keeps it, and so does every app while the iPad's orientation is not known.
// The frame is as it was: the window engine lays its stage out. Pure (tools/test-ext15r3.sh).
static long XTVBackOrientation(long oldScene, long oldIPad, long nowIPad) {
    BOOL known = oldIPad >= 1 && oldIPad <= 4 && nowIPad >= 1 && nowIPad <= 4;
    return (known && nowIPad != oldIPad && oldScene == oldIPad) ? nowIPad : oldScene;
}
static long XIPadOrientation(void) {   // (SpringBoard's own interface orientation, 1 to 4; 0 = not known)
    @try {
        SEL s = NSSelectorFromString(@"activeInterfaceOrientation"); id app = [UIApplication sharedApplication];
        if ([app respondsToSelector:s]) return ((long (*)(id, SEL))objc_msgSend)(app, s);
    } @catch (NSException *e) {}
    return 0;
}
// ROOT CAUSE of "Move to iPad: the window disappeared" (KT, 3 Dec ~19:45; the log: 19:17:17 and 19:20:53; 58b finding 4) and of the second
// half of the unplug's stuck state (58k): an app FIRST OPENED ON THE TV has no window on the iPad. The TV Dock starts it in the background
// and shows its scene on the TV only (XTVAddFwd), so the way back -- display, frame and orientation handed back, then "bring its iPad
// window back" -- ended at "no iPad window": the app ran in the foreground of a display with nothing showing it. Such an app goes back
// as it came (in the background, where the launch had put it), and is then opened on the iPad the way any app is opened there, as a
// window. An app that came from the iPad gets its own window back as before. Pure (tools/test-ext15r5.sh): after the hand-back, is the app
// opened on the iPad -- 0 no (it has its window there; or it was in the foreground when it left, shown by iPadOS itself; or it comes
// straight back to the TV: a rebuild, a new place), 1 now, 2 at the unlock (nothing is opened under the Lock Screen).
static int XTVBackOpens(BOOL wasForeground, BOOL hasIPadWindow, BOOL comesBackToTV, BOOL locked) {
    if (hasIPadWindow || wasForeground || comesBackToTV) return 0;
    return locked ? 2 : 1;
}
static BOOL gTVPlacingAgain;   // (XAutoDesktop: an app is taken off the TV to be put straight back in another shape)
static NSMutableArray<NSString *> *gTVOpenAtUnlock;   // (apps first opened on the TV that came back while the iPad was locked)
static void XTVOpenOnIPad(NSString *bundle, NSString *why) {   // (after the turn that handed the scene back: the desktop may be half way down in it)
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gTVApps[bundle]) return;   // (on the TV again meanwhile)
        if (gTVLocked) { if (!gTVOpenAtUnlock) gTVOpenAtUnlock = [NSMutableArray array]; if (![gTVOpenAtUnlock containsObject:bundle]) [gTVOpenAtUnlock addObject:bundle]; return; }
        gTVMenuClickAt = 0;   // (Move to iPad is itself a click on a TV menu row: the app must not be taken for one opened FROM a TV menu and sent back, MSBExt15AfterTVMenuOpen)
        XL(@"[ext15] %@ has no window on the iPad (it was first opened on the TV): opened there as a window (%@)", bundle, why);
        MSBExt15OpenWindowed(bundle);
    });
}
static void XTVBack(NSString *bundle);
static void XTVBackShown(NSString *bundle) {   // (Move to iPad as a person sees it: the window's picture leaves the TV first -- XTVPictureFirst)
    MSBExt15TVApp *a = gTVApps[bundle];
    if (!a || a.leaving) return;
    UIView *goingBox = a.box;
    if (!XTVPictureFirst(goingBox.superview != nil, goingBox.hidden, gTVWindow && !gTVWindow.hidden, a.leaving)) { XTVBack(bundle); return; }
    a.leaving = YES;
    XAnimateOut(goingBox, ^{ goingBox.hidden = YES; a.leaving = NO; if (gTVApps[bundle] == a) XTVBack(bundle); });
    if ([gTVActiveBundle isEqualToString:bundle]) XTVFocusNext(bundle, @"MSBExt15TVNextWindow");   // (the TV's next window; the one that went is active on the iPad)
}
static void XTVBack(NSString *bundle) {
    MSBExt15TVApp *a = gTVApps[bundle];
    if (!a) { XL(@"[ext15] tvback: %@ is not on the TV", bundle); return; }
    XOverviewEnd(@"a window goes to the iPad", NO);
    if ([gHoverBundle isEqualToString:bundle]) XHoverOver(nil);   // (while its scene is still ours to talk to)
    XTVRememberFrame(bundle);
    UIView *goingBox = a.box; id goingPresenter = a.presenter;
    BOOL comesBack = gFollowingMode || gTVPlacingAgain;   // (a rebuild, a new place: on the TV again in a moment -- its iPad window does not come out for that)
    if (!comesBack && goingBox.superview && !goingBox.hidden && gTVWindow && !gTVWindow.hidden)   // (the window zooms out; its host goes after the animation)
        XAnimateOut(goingBox, ^{ @try { ((void (*)(id, SEL))objc_msgSend)(goingPresenter, NSSelectorFromString(@"invalidate")); } @catch (id e) {} [goingBox removeFromSuperview]; });
    else { @try { ((void (*)(id, SEL))objc_msgSend)(goingPresenter, NSSelectorFromString(@"invalidate")); } @catch (id e) {} [goingBox removeFromSuperview]; }
    if (a.external) { [gTVApps removeObjectForKey:bundle]; XRefreshDock(); XUpdateChrome(); XL(@"[ext15] tvback: %@'s own TV scene no longer shown in a box", bundle); return; }
    long orient = XTVBackOrientation(a.oldOrientation, a.oldIPadOrientation, XIPadOrientation());
    BOOL hasWindow = MSBExt15HasIPadWindow(bundle);
    int opens = gTVBackQuiet || a.quits ? 3 : XTVBackOpens(a.oldForeground, hasWindow, comesBack, gTVLocked);   // (3: into the background, MSBExt15OpenOnTV; also an app that red is quitting, its display pulled meanwhile: it was opened on the iPad again after its end, 698)
    if (opens == 0) XSizeStep(a.scene, a.tvFrame, 1, orient == 3 || orient == 4 ? CGSizeMake(a.oldFrame.size.height, a.oldFrame.size.width) : a.oldFrame.size);
    XUpdateScene(a.scene, ^(id m) {
        ((void (*)(id, SEL, id))objc_msgSend)(m, NSSelectorFromString(@"setDisplayConfiguration:"), a.oldDisplay);
        ((void (*)(id, SEL, CGRect))objc_msgSend)(m, NSSelectorFromString(@"setFrame:"), a.oldFrame);
        ((void (*)(id, SEL, long))objc_msgSend)(m, NSSelectorFromString(@"setInterfaceOrientation:"), orient);
        if ((opens != 0 || !gTVLocked) && [m respondsToSelector:NSSelectorFromString(@"setForeground:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setForeground:"), opens == 0);   // (back as it came: one started in the background, XTVAddFwd, goes there; one from the iPad is in the foreground, also when its window was in the TV's Dock)
    });
    if (comesBack) { if (!gTVBetween) gTVBetween = [NSMutableDictionary dictionary]; gTVBetween[bundle] = @(a.oldForeground); }
    else if (hasWindow && opens != 3) MSBExt15StageMinimize(bundle, NO);
    [gTVApps removeObjectForKey:bundle];
    XRefreshDock(); XUpdateChrome();
    XL(@"[ext15] tvback: %@ back on the iPad (frame %@, orientation %ld; it left with %ld, the iPad was at %ld then; %@)", bundle, NSStringFromCGRect(a.oldFrame), orient, a.oldOrientation, a.oldIPadOrientation,
       hasWindow ? @"its iPad window is brought back" : opens == 1 ? @"no iPad window: it is opened there" : opens == 2 ? @"no iPad window: it is opened there at the unlock" : opens == 3 ? @"in the background" : @"no iPad window, none opened");
    if (opens == 2) { if (!gTVOpenAtUnlock) gTVOpenAtUnlock = [NSMutableArray array]; if (![gTVOpenAtUnlock containsObject:bundle]) [gTVOpenAtUnlock addObject:bundle]; }
    else if (opens == 1) XTVOpenOnIPad(bundle, @"the way back from the TV");
}

// tvbar: a status bar for the TV desktop, made by SpringBoard's own factory (+[SBStatusBarManager sharedInstance]
// -createStatusBarWithReason:withFrame:), in a 2x container at the top of the TV window: does our Mac menu bar dress it like the iPad's?
static void XTVBar(void) {
    if (!gTVWindow) return;
    [gTVBarBox removeFromSuperview]; gTVBarBox = nil;
    id mgr = XCall(objc_getClass("SBStatusBarManager"), @"sharedInstance");
    double sc = XTVScale();
    CGRect f = CGRectMake(0, 0, gTVRoot.bounds.size.width / sc, XTVBarHeight());
    UIView *bar = nil;
    @try { bar = ((id (*)(id, SEL, id, CGRect))objc_msgSend)(mgr, NSSelectorFromString(@"createStatusBarWithReason:withFrame:"), @"MSBExt15TV", f); }
    @catch (NSException *e) { XL(@"[ext15] tvbar threw %@", e); return; }
    if (![bar isKindOfClass:[UIView class]]) { XL(@"[ext15] tvbar: got %@", bar); return; }
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, f.size.width, f.size.height)];
    box.layer.anchorPoint = CGPointZero; box.layer.position = CGPointZero;
    box.transform = CGAffineTransformMakeScale(sc, sc);
    bar.frame = box.bounds;
    [box addSubview:bar];
    [gTVRoot addSubview:box];
    gTVBarBox = box;
    XTVBarTint();
    XTVBarReadAutoHide();
    gTVLabel.frame = CGRectOffset(gTVLabel.frame, 0, 40);
#if DEBUG
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSMutableString *m = [NSMutableString stringWithFormat:@"[ext15] tvbar: %@ frame %@ in a %.0fx box; tree:", NSStringFromClass([bar class]), NSStringFromCGRect(bar.frame), sc];
        XViewTree(bar, 0, m);
        XLINE(m.length > 3000 ? [m substringToIndex:3000] : m);
    });
#endif
}

// tvdock: our own Dock on the TV desktop (not a second SBFloatingDockViewController: that would share the iPad Dock's icon views): the iPad Dock's
// apps (SBIconController > iconManager > rootFolder > dock > icons) as icon images in a translucent rounded bar, bottom centre, 2x on a 4K TV.
// ---- the TV App Library and Downloads (from the TV Dock) ----
// SpringBoard has the hardware keys while Launchpad or the Downloads panel is open on the TV and the pointer is there, so Esc closes it and the arrows
// turn Launchpad's pages (hHandleKey); the app with the keyboard gets it back as the panel goes or the pointer leaves for the iPad (a person may
// type there with the panel still open). The TV's Spotlight takes its own lock (gSpotFocusLock).
static id gPanelFocusLock;
static BOOL XPanelTakesKeys(BOOL panel, BOOL spotlight, BOOL pointerThere, BOOL locked) { return panel && !spotlight && pointerThere && !locked; }
static void XPanelKeys(void) {
    BOOL want = XPanelTakesKeys(gTVPanel != nil, [objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"spotlight"], gOnTV, gTVLocked);
    if (want == (gPanelFocusLock != nil)) return;
    if (want) { gPanelFocusLock = MSBDFocusLock(gTVWindow.windowScene, @"MacStatusBar TV panel", NULL); return; }
    id l = gPanelFocusLock; gPanelFocusLock = nil; MSBDFocusUnlock(l);
}
// What a panel is as it comes and as it goes (between the two it is at rest). Launchpad: its background only fades, its icons land on the display, and fly
// on towards the person as it closes. The Downloads stack unfolds out of its Dock icon and folds back into it. Spotlight and the rest: hardly any
// movement. (No Mac values for the sizes: our choice.)
// A panel's parts fade, not the panel: a blur inside a view that is itself half faded is not drawn as one, so what lies behind stayed sharp and the blur
// jumped in with the last frame. The finished blur fades by itself, over the sharp picture. (One that grows from none looks the same and costs frames:
// each of its steps is a new blur of the whole display, 25 to 50 ms at 4K.)
static void XPanelSeen(UIView *panel, BOOL seen) {
    for (UIView *v in panel.subviews) {
        if ([v isKindOfClass:[UIVisualEffectView class]]) v.layer.allowsGroupOpacity = NO;
        v.alpha = seen ? 1 : 0;
    }
}
static void XPanelPose(UIView *panel, BOOL comes) {
    id kind = objc_getAssociatedObject(panel, @selector(description));
    if (!MSBReduceMotion() && [kind isEqual:@"applibrary"]) {
        CGPoint mid = CGPointMake(CGRectGetMidX(panel.bounds), CGRectGetMidY(panel.bounds));
        for (UIView *v in panel.subviews) if (![v isKindOfClass:[UIVisualEffectView class]]) v.transform = XScaledAbout(v.center, mid, comes ? 0.86 : 1.06);
        return;
    }
    if (!MSBReduceMotion() && [kind isEqual:@"downloads"] && gTVDock) { panel.transform = XScaledAbout(panel.center, XDockIconCentre(@"@downloads"), 0.40); return; }
    CGFloat s = MSBReduceMotion() ? kMSBRMScale : 0.96;
    panel.transform = CGAffineTransformMakeScale(s, s);
}
static void XClosePanel(NSString *why) {
    if (!gTVPanel) return;
    if ([objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"spotlight"]) { void XSpotEnd(void); XSpotEnd(); }
    UIView *p = gTVPanel; gTVPanel = nil; gTVPanelScroll = nil;
    p.userInteractionEnabled = NO;   // (a click while it goes is for what lies behind)
    XPanelKeys();
    MSBAnimate(kMSBDLeaveTime, 0, 0, kXTurns | UIViewAnimationOptionCurveEaseIn, ^{ XPanelSeen(p, NO); XPanelPose(p, NO); }, ^(BOOL f) { [p removeFromSuperview]; });
    XL(@"[ext15] TV panel closed (%@)", why);
}
static void XShowPanel(UIView *panel, NSString *what) {
    XClosePanel(@"another opened");
    [gTVRoot addSubview:panel]; XBoxToFront(panel);
    gTVPanel = panel;
    XPanelKeys();
    id kind = objc_getAssociatedObject(panel, @selector(description)); BOOL launchpad = [kind isEqual:@"applibrary"], stack = [kind isEqual:@"downloads"];
    [UIView performWithoutAnimation:^{ XPanelSeen(panel, NO); XPanelPose(panel, YES); }];
    MSBAnimate(launchpad ? 0.22 : kMSBDFadeTime, 0, 0, kXMoves | UIViewAnimationOptionCurveEaseOut, ^{ XPanelSeen(panel, YES); }, nil);
    MSBAnimateSpring(launchpad ? kMSBDSpringLand : stack ? kMSBDSpringArrive : kMSBDSpringCalm, 0, kXMoves, ^{
        panel.transform = CGAffineTransformIdentity;
        if (launchpad) for (UIView *v in panel.subviews) v.transform = CGAffineTransformIdentity;
    }, nil);
    XL(@"[ext15] TV %@ opened", what);
}
static NSSet *XHiddenApps(void) { return MSBDHiddenApps(); }   // (common/HiddenApps.h: the one rule)
static void XLaunchpadDots(UIScrollView *sv) {   // the TV App Library's page dots follow its page
    UIView *dots = objc_getAssociatedObject(sv, @selector(subviews));
    if (!dots || sv.bounds.size.width <= 0) return;
    NSInteger cur = (NSInteger)round(sv.contentOffset.x / sv.bounds.size.width);
    for (NSUInteger i = 0; i < dots.subviews.count; i++) [dots.subviews[i] viewWithTag:7].backgroundColor = [UIColor colorWithWhite:1 alpha:(NSInteger)i == cur ? 0.9 : 0.3];
}
@interface MSBExt15LPWatch : NSObject <UIScrollViewDelegate>
@end
@implementation MSBExt15LPWatch
- (void)scrollViewDidScroll:(UIScrollView *)sv { XLaunchpadDots(sv); }
@end
void XLaunchpadGoToFwd(NSUInteger page);
static void XLaunchpadGoTo(NSUInteger page) {
    UIScrollView *sv = gTVPanelScroll; if (!sv) return;
    CGFloat x = MIN(MAX(0, sv.contentSize.width - sv.bounds.size.width), page * sv.bounds.size.width);
    MSBAnimateSpring(kMSBDSpringLand, 0, kXMoves, ^{ sv.contentOffset = CGPointMake(x, 0); }, nil);
    XL(@"[ext15] App Library: page %lu", (unsigned long)page + 1);
}
void XLaunchpadGoToFwd(NSUInteger page) { XLaunchpadGoTo(page); }
static UIImage *XDockPicture(NSString *bundle, CGFloat side, double scale);   // (with the Dock below)
static void XToggleAppLibrary(void) {
    if (gTVPanel && [objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"applibrary"]) { XClosePanel(@"its icon again"); return; }
    NSMutableArray *list = [NSMutableArray array];   // every app with a Home Screen icon, by name
    NSSet *hidden = XHiddenApps();
    @try {
        id model = XCall(XCall(XCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
        for (id icon in XCall(model, @"leafIcons")) {
            NSString *b = [icon respondsToSelector:NSSelectorFromString(@"applicationBundleID")] ? XCall(icon, @"applicationBundleID") : nil;
            if (!b.length || [hidden containsObject:b] || [list containsObject:b]) continue;
            [list addObject:b];
        }
    } @catch (NSException *e) { XL(@"[ext15] App Library: %@", e); }
    NSMutableDictionary *names = [NSMutableDictionary dictionary];
    for (NSString *b in list) names[b] = XAppName(b);
    [list sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) { return [names[a] localizedCaseInsensitiveCompare:names[b]]; }];
    CGFloat k = XTVScale();
    CGRect area = XTVDesktopArea();
    UIView *panel = [[UIView alloc] initWithFrame:area];
    objc_setAssociatedObject(panel, @selector(description), @"applibrary", OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    blur.frame = panel.bounds; blur.layer.cornerRadius = 24 * k; blur.clipsToBounds = YES; [panel addSubview:blur];
    // Pages of icons side by side, like macOS Launchpad (owner, 2 Oct): 7 x 5 per page, a swipe / two-finger scroll / click-drag turns the
    // page (it settles on a page: XScrollOursSnap), dots under the grid show the page and a click on one goes there.
    CGFloat dotsH = 40 * k;
    UIScrollView *sv = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 30 * k, panel.bounds.size.width, panel.bounds.size.height - 30 * k - dotsH)];
    sv.showsVerticalScrollIndicator = NO; sv.showsHorizontalScrollIndicator = NO; sv.pagingEnabled = YES; sv.alwaysBounceVertical = NO;
    [panel addSubview:sv];
    CGFloat pageW = sv.bounds.size.width, pageH = sv.bounds.size.height;
    int cols = 7, rows = MAX(1, MIN(5, (int)floor(pageH / (150 * k))));
    CGFloat cellW = (pageW - 120 * k) / cols, cellH = pageH / rows, iconSide = MIN(96 * k, MIN(cellW, cellH) * 0.62);
    NSUInteger perPage = (NSUInteger)(cols * rows), pages = MAX(1, (list.count + perPage - 1) / perPage);
    SEL imgSel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    for (NSUInteger i = 0; i < list.count; i++) {
        NSUInteger pg = i / perPage, j = i % perPage; int r = (int)(j / cols), c = (int)(j % cols);
        CGFloat cx = pg * pageW + 60 * k + c * cellW + cellW / 2, top = r * cellH + (cellH - iconSide - 30 * k) / 2;
        UIImage *img = ((UIImage *(*)(id, SEL, NSString *, int, CGFloat))objc_msgSend)([UIImage class], imgSel, list[i], 2, MIN(4.0, ceil(iconSide / 60)));
        if ([list[i] isEqualToString:@"com.apple.mobilecal"]) img = XDockPicture(list[i], iconSide, 1) ?: img;   // (its day is drawn by SpringBoard: the system's picture is an empty page)
        UIImageView *iv = [[UIImageView alloc] initWithImage:img];
        iv.frame = CGRectMake(cx - iconSide / 2, top, iconSide, iconSide);
        iv.userInteractionEnabled = YES;
        objc_setAssociatedObject(iv, @selector(applicationBundleID), list[i], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [sv addSubview:iv];
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(cx - cellW / 2 + 4 * k, CGRectGetMaxY(iv.frame) + 8 * k, cellW - 8 * k, 20 * k)];
        l.text = names[list[i]]; l.textColor = UIColor.whiteColor; l.font = [UIFont systemFontOfSize:14 * k]; l.textAlignment = NSTextAlignmentCenter;
        [sv addSubview:l];
    }
    sv.contentSize = CGSizeMake(pages * pageW, pageH);
    if (pages > 1) {   // the page dots (a click on one turns to that page)
        CGFloat d = 8 * k, step = 20 * k;
        UIView *dots = [[UIView alloc] initWithFrame:CGRectMake((panel.bounds.size.width - pages * step) / 2, CGRectGetMaxY(sv.frame) + (dotsH - step) / 2, pages * step, step)];
        for (NSUInteger pg = 0; pg < pages; pg++) {
            UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(pg * step, 0, step, step)];   // (the click target: the whole step)
            UIView *disc = [[UIView alloc] initWithFrame:CGRectMake((step - d) / 2, (step - d) / 2, d, d)];
            disc.layer.cornerRadius = d / 2; disc.backgroundColor = [UIColor colorWithWhite:1 alpha:pg == 0 ? 0.9 : 0.3]; disc.userInteractionEnabled = NO; disc.tag = 7;
            [dot addSubview:disc];
            objc_setAssociatedObject(dot, @selector(applicationBundleID), [NSString stringWithFormat:@"@lppage:%lu", (unsigned long)pg], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [dots addSubview:dot];
        }
        [panel addSubview:dots];
        objc_setAssociatedObject(sv, @selector(subviews), dots, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (XLaunchpadDots finds them here)
        static id watcher; watcher = [MSBExt15LPWatch new]; sv.delegate = watcher;
    }
    gTVPanelScroll = sv;
    XShowPanel(panel, [NSString stringWithFormat:@"App Library (%lu apps)", (unsigned long)list.count]);
}
// The rows the TV's Downloads panel shows: up to 12, fewer when the room between the menu bar and the Dock is less (44 pt a row, 96 pt for the
// title and "Downloads From..."; 1280 x 720 has room for 11), never fewer than 1. Pure (tools/test-ext15r3.sh).
static NSInteger XTVDownloadsRows(NSInteger count, CGFloat k, CGFloat room) {
    NSInteger rows = MIN(12, MAX(1, count));
    while (rows > 1 && rows * 44 * k + 96 * k > room) rows--;
    return rows;
}
static void XToggleDownloads(void) {
    if (gTVPanel && [objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"downloads"]) { XClosePanel(@"its icon again"); return; }
    NSArray *(*recent)(NSUInteger) = dlsym(RTLD_DEFAULT, "MSBDDownloadsRecent");
    if (!recent) { XL(@"[ext15] Downloads: the Dock part is not loaded"); return; }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{   // (reads folders: off the main thread, like the iPad Dock's)
        NSArray *items = recent(12);
#if DEBUG
        if ([[NSFileManager defaultManager] fileExistsAtPath:@"/tmp/msb-dl-test"]) {   // (debug: files of a local test folder listed first -- tests never touch the owner's Downloads)
            NSMutableArray *m = [NSMutableArray array];
            for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:@"/var/mobile/Media/MSBDropTest" error:nil])
                [m addObject:@{@"path": [@"/var/mobile/Media/MSBDropTest" stringByAppendingPathComponent:n], @"name": n, @"viaFiles": @YES, @"symbol": @"doc", @"tint": UIColor.whiteColor, @"source": @"Test", @"size": @"", @"age": @""}];
            [m addObjectsFromArray:items]; items = m;
        }
#endif
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!gTVRoot || !gTVDock) return;
            CGFloat k = XTVScale(), rowH = 44 * k, W = 420 * k;
            UIView *dockIcon = nil;   // (the panel sits above the Downloads icon, like the iPad's stack)
            NSMutableArray *st = [NSMutableArray arrayWithObject:gTVDock];
            while (st.count && !dockIcon) { UIView *v = st.lastObject; [st removeLastObject]; if ([objc_getAssociatedObject(v, @selector(applicationBundleID)) isEqual:@"@downloads"]) dockIcon = v; [st addObjectsFromArray:v.subviews]; }
            CGRect ic = dockIcon ? [dockIcon convertRect:dockIcon.bounds toView:gTVRoot] : CGRectMake(gTVRoot.bounds.size.width - W, gTVRoot.bounds.size.height - 120 * k, 0, 0);
            NSInteger rows = XTVDownloadsRows((NSInteger)items.count, k, CGRectGetMinY(ic) - 16 * k - XTVDesktopArea().origin.y);   // (the panel never reaches under the menu bar)
            CGFloat H = rows * rowH + 56 * k + 40 * k;   // (+ "Downloads From...")
            CGRect f = CGRectMake(MIN(gTVRoot.bounds.size.width - W - 8 * k, MAX(8 * k, CGRectGetMidX(ic) - W / 2)), CGRectGetMinY(ic) - H - 16 * k, W, H);
            UIView *panel = [[UIView alloc] initWithFrame:f];
            objc_setAssociatedObject(panel, @selector(description), @"downloads", OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
            blur.frame = panel.bounds; blur.layer.cornerRadius = 14 * k; blur.clipsToBounds = YES; [panel addSubview:blur];
            UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16 * k, 10 * k, W - 32 * k, 30 * k)];
            title.text = items.count ? @"Downloads" : @"Downloads: nothing yet"; title.font = [UIFont boldSystemFontOfSize:17 * k]; title.textColor = UIColor.whiteColor;
            [panel addSubview:title];
            for (NSUInteger i = 0; i < items.count && i < (NSUInteger)rows; i++) {
                NSDictionary *d = items[i];
                UIView *row = [[UIView alloc] initWithFrame:CGRectMake(8 * k, 48 * k + i * rowH, W - 16 * k, rowH)];
                objc_setAssociatedObject(row, @selector(path), d[@"path"], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(row, @selector(boolValue), d[@"viaFiles"], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                UIImageView *sym = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:d[@"symbol"] withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20 * k]]];
                sym.tintColor = d[@"tint"]; sym.contentMode = UIViewContentModeCenter; sym.frame = CGRectMake(4 * k, 0, 32 * k, rowH);
                UILabel *n = [[UILabel alloc] initWithFrame:CGRectMake(44 * k, 4 * k, W - 150 * k, 20 * k)];
                n.text = d[@"name"]; n.textColor = UIColor.whiteColor; n.font = [UIFont systemFontOfSize:14 * k]; n.lineBreakMode = NSLineBreakByTruncatingMiddle;
                UILabel *a = [[UILabel alloc] initWithFrame:CGRectMake(44 * k, 23 * k, W - 150 * k, 16 * k)];
                a.text = [NSString stringWithFormat:@"%@ · %@", d[@"source"], d[@"size"]]; a.textColor = [UIColor colorWithWhite:1 alpha:0.55]; a.font = [UIFont systemFontOfSize:11 * k];
                UILabel *age = [[UILabel alloc] initWithFrame:CGRectMake(W - 110 * k, 0, 90 * k, rowH)];
                age.text = d[@"age"]; age.textColor = [UIColor colorWithWhite:1 alpha:0.55]; age.font = [UIFont systemFontOfSize:12 * k]; age.textAlignment = NSTextAlignmentRight;
                for (UIView *v in @[sym, n, a, age]) { v.userInteractionEnabled = NO; [row addSubview:v]; }
                [panel addSubview:row];
            }
            {   // "Downloads From..." -- the sources, the same list Settings > Dock > Downloads From edits (Mac: a stack's options at its end)
                UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(16 * k, H - 44 * k, W - 32 * k, 1)]; sep.backgroundColor = [UIColor colorWithWhite:1 alpha:0.15]; [panel addSubview:sep];
                UIView *row = [[UIView alloc] initWithFrame:CGRectMake(8 * k, H - 42 * k, W - 16 * k, 36 * k)];
                objc_setAssociatedObject(row, @selector(applicationBundleID), @"@downloadsfrom", OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(12 * k, 0, W - 40 * k, 36 * k)];
                l.text = @"Downloads From\u2026"; l.textColor = [UIColor colorWithWhite:1 alpha:0.85]; l.font = [UIFont systemFontOfSize:14 * k]; l.userInteractionEnabled = NO;
                [row addSubview:l]; [panel addSubview:row];
            }
            XShowPanel(panel, [NSString stringWithFormat:@"Downloads (%lu items)", (unsigned long)items.count]);
        });
    });
}
// "Downloads From" on the TV (owner 29 Sep): the Downloads stack's sources, edited right from the TV -- the SAME preference Settings >
// Dock > Downloads From edits (MacDock's Downloads.m: downloadsSafari + downloadApps, written there). Safari first, then the apps: the
// ones already chosen and the known browsers, then the rest by name; AppHider-hidden apps are never listed. A click toggles and saves at
// once; "< Downloads" goes back to the stack, which then shows the new sources.
static void XShowDownloadSources(CGPoint keepOffset) {
    NSArray *(*chosenFn)(void) = dlsym(RTLD_DEFAULT, "MSBDDownloadsChosenApps"); NSArray *(*browsersFn)(void) = dlsym(RTLD_DEFAULT, "MSBDDownloadsKnownBrowsers");
    BOOL (*safariFn)(void) = dlsym(RTLD_DEFAULT, "MSBDDownloadsSafariOn");
    if (!chosenFn || !safariFn) { XL(@"[ext15] Downloads From: the Dock part is not loaded"); return; }
    NSArray *chosen = chosenFn(); NSArray *browsers = browsersFn ? browsersFn() : @[]; NSSet *hidden = XHiddenApps();
    NSMutableArray *all = [NSMutableArray array];
    @try {
        id model = XCall(XCall(XCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
        for (id icon in XCall(model, @"leafIcons")) {
            NSString *b = [icon respondsToSelector:NSSelectorFromString(@"applicationBundleID")] ? XCall(icon, @"applicationBundleID") : nil;
            if (!b.length || [hidden containsObject:b] || [all containsObject:b] || [b isEqualToString:@"com.apple.mobilesafari"]) continue;
            [all addObject:b];
        }
    } @catch (NSException *e) {}
    NSMutableDictionary *names = [NSMutableDictionary dictionary]; for (NSString *b in all) names[b] = XAppName(b);
    [all sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        BOOL pa = [chosen containsObject:a] || [browsers containsObject:a], pb = [chosen containsObject:b] || [browsers containsObject:b];
        if (pa != pb) return pa ? NSOrderedAscending : NSOrderedDescending;
        return [names[a] localizedCaseInsensitiveCompare:names[b]]; }];
    CGFloat k = XTVScale(), rowH = 40 * k, W = 440 * k;
    CGRect area = XTVDesktopArea(); CGFloat H = MIN(area.size.height - 40 * k, 620 * k);
    UIView *dockIcon = nil; NSMutableArray *st = gTVDock ? [NSMutableArray arrayWithObject:gTVDock] : [NSMutableArray array];
    while (st.count && !dockIcon) { UIView *v = st.lastObject; [st removeLastObject]; if ([objc_getAssociatedObject(v, @selector(applicationBundleID)) isEqual:@"@downloads"]) dockIcon = v; [st addObjectsFromArray:v.subviews]; }
    CGRect ic = dockIcon ? [dockIcon convertRect:dockIcon.bounds toView:gTVRoot] : CGRectMake(gTVRoot.bounds.size.width - W, gTVRoot.bounds.size.height - 120 * k, 0, 0);
    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(MIN(gTVRoot.bounds.size.width - W - 8 * k, MAX(8 * k, CGRectGetMidX(ic) - W / 2)), CGRectGetMinY(ic) - H - 16 * k, W, H)];
    objc_setAssociatedObject(panel, @selector(description), @"downloadsfrom", OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    blur.frame = panel.bounds; blur.layer.cornerRadius = 14 * k; blur.clipsToBounds = YES; [panel addSubview:blur];
    UIView *back = [[UIView alloc] initWithFrame:CGRectMake(8 * k, 8 * k, 140 * k, 32 * k)];
    objc_setAssociatedObject(back, @selector(applicationBundleID), @"@downloadsback", OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UILabel *bl = [[UILabel alloc] initWithFrame:back.bounds]; bl.text = @"‹ Downloads"; bl.textColor = [UIColor systemBlueColor]; bl.font = [UIFont systemFontOfSize:15 * k]; bl.userInteractionEnabled = NO; [back addSubview:bl]; [panel addSubview:back];
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16 * k, 40 * k, W - 32 * k, 28 * k)];
    title.text = @"Downloads From"; title.font = [UIFont boldSystemFontOfSize:17 * k]; title.textColor = UIColor.whiteColor; [panel addSubview:title];
    UIScrollView *sv = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 74 * k, W, H - 80 * k)];
    sv.indicatorStyle = UIScrollViewIndicatorStyleWhite; [panel addSubview:sv];
    NSMutableArray *rows = [NSMutableArray arrayWithObject:@"safari"]; [rows addObjectsFromArray:all];
    SEL imgSel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    for (NSUInteger i = 0; i < rows.count; i++) {
        NSString *b = rows[i]; BOOL isSafari = [b isEqualToString:@"safari"];
        BOOL on = isSafari ? safariFn() : [chosen containsObject:b];
        UIView *row = [[UIView alloc] initWithFrame:CGRectMake(8 * k, i * rowH + (i > 0 ? 8 * k : 0), W - 16 * k, rowH)];
        objc_setAssociatedObject(row, @selector(applicationBundleID), [@"@src:" stringByAppendingString:b], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UIImageView *check = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:14 * k weight:UIImageSymbolWeightSemibold]]];
        check.tintColor = [UIColor systemBlueColor]; check.contentMode = UIViewContentModeCenter; check.frame = CGRectMake(4 * k, 0, 24 * k, rowH); check.hidden = !on; check.tag = 77;
        UIImage *img = isSafari ? [UIImage systemImageNamed:@"icloud" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 * k]] : ((UIImage *(*)(id, SEL, NSString *, int, CGFloat))objc_msgSend)([UIImage class], imgSel, b, 0, 2.0 * k);
        UIImageView *iv = [[UIImageView alloc] initWithImage:img]; iv.tintColor = UIColor.whiteColor; iv.contentMode = UIViewContentModeScaleAspectFit; iv.frame = CGRectMake(32 * k, 6 * k, rowH - 12 * k, rowH - 12 * k);
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(32 * k + rowH, 0, W - 100 * k, rowH)];
        l.text = isSafari ? @"Safari (iCloud Drive › Downloads)" : names[b]; l.textColor = UIColor.whiteColor; l.font = [UIFont systemFontOfSize:14 * k];
        for (UIView *v in @[check, iv, l]) { v.userInteractionEnabled = NO; [row addSubview:v]; }
        [sv addSubview:row];
        if (isSafari) { UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(16 * k, rowH + 3 * k, W - 32 * k, 1)]; sep.backgroundColor = [UIColor colorWithWhite:1 alpha:0.15]; [sv addSubview:sep]; }
    }
    sv.contentSize = CGSizeMake(W, rows.count * rowH + 16 * k);
    sv.contentOffset = CGPointMake(0, MIN(keepOffset.y, MAX(0, sv.contentSize.height - sv.bounds.size.height)));
    gTVPanelScroll = sv;
    XShowPanel(panel, [NSString stringWithFormat:@"Downloads From (%lu apps, %lu chosen, Safari %d)", (unsigned long)all.count, (unsigned long)chosen.count, safariFn()]);
}
static void XToggleDownloadSource(UIView *row, NSString *b) {
    void (*setFn)(NSString *, BOOL) = dlsym(RTLD_DEFAULT, "MSBDDownloadsSetSource");
    UIImageView *check = (UIImageView *)[row viewWithTag:77];
    if (!setFn || !check) return;
    BOOL on = check.hidden;   // (hidden checkmark = off -> turning it on)
    setFn(b, on); check.hidden = !on;
    XL(@"[ext15] Downloads From: %@ %@", b, on ? @"on" : @"off");
}
static void XOpenDownload(UIView *row) {   // opens it the way the iPad Dock's stack does (Files / Filza); that app then comes to the TV
    NSString *path = objc_getAssociatedObject(row, @selector(path)); BOOL viaFiles = [objc_getAssociatedObject(row, @selector(boolValue)) boolValue];
    void (*open)(NSString *, BOOL) = dlsym(RTLD_DEFAULT, "MSBDDownloadsOpen");
    if (!open || !path.length) return;
    XClosePanel(@"an item was opened");
    open(path, viaFiles);
    NSString *app = viaFiles ? @"com.apple.DocumentsApp" : @"com.tigisoftware.Filza";
    XL(@"[ext15] Downloads: an item opens in %@, which then comes to the TV", app);
    XMoveToTVWhenUp(app, 0);
}
// ---- Spotlight on the TV (owner 29 Sep 16:00: Spotlight opened from the TV opened on the iPad, where it could not be seen from the TV) ----
// The system Spotlight cannot be shown on the TV: its UI is a remote view whose rendering context belongs to the iPad's display (moving its
// window into the TV's scene left it blank: 16:17 experiment, spottv_). So the TV gets its own Spotlight panel: a search field (SpringBoard
// takes the keyboard focus while it is open: lockFocusToSpringBoardForReason:), the matching apps (AppHider-hidden ones never), and "Search the
// web"; arrows + Return or a click open the result ON the TV; Esc or a click outside closes it.
@interface MSBExt15SpotField : UITextField
@end
static void XSpotMove(int d); static void XSpotOpenSelected(void); static void XClosePanel(NSString *why);
@implementation MSBExt15SpotField
- (NSArray *)keyCommands {
    return @[[UIKeyCommand keyCommandWithInput:UIKeyInputUpArrow modifierFlags:0 action:@selector(spotUp)], [UIKeyCommand keyCommandWithInput:UIKeyInputDownArrow modifierFlags:0 action:@selector(spotDown)],
             [UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(spotEsc)]];
}
- (void)spotUp { XSpotMove(-1); } - (void)spotDown { XSpotMove(1); } - (void)spotEsc { XClosePanel(@"Esc"); }
@end
@interface MSBExt15SpotDelegate : NSObject <UITextFieldDelegate>
+ (instancetype)shared; - (void)changed:(UITextField *)f;
@end
static id gSpotFocusLock; static MSBExt15SpotField *gSpotField; static UIView *gSpotResults; static NSArray *gSpotItems; static NSInteger gSpotSel;
static NSArray *gSpotAllApps; static NSDictionary *gSpotNames;
static void XSpotRender(void) {
    for (UIView *v in [gSpotResults.subviews copy]) [v removeFromSuperview];
    CGFloat k = XTVScale(), rowH = 40 * k, W = gSpotResults.bounds.size.width;
    SEL imgSel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    for (NSUInteger i = 0; i < gSpotItems.count; i++) {
        NSDictionary *it = gSpotItems[i];
        UIView *row = [[UIView alloc] initWithFrame:CGRectMake(0, i * rowH, W, rowH)];
        row.layer.cornerRadius = 8 * k;
        row.backgroundColor = (NSInteger)i == gSpotSel ? [UIColor colorWithRed:0.04 green:0.52 blue:1 alpha:0.9] : UIColor.clearColor;
        objc_setAssociatedObject(row, @selector(applicationBundleID), it[@"bundle"], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UIImage *img = [it[@"bundle"] hasPrefix:@"@"] ? [UIImage systemImageNamed:@"magnifyingglass.circle.fill"] : ((UIImage *(*)(id, SEL, NSString *, int, CGFloat))objc_msgSend)([UIImage class], imgSel, it[@"bundle"], 2, 2.0 * k);
        UIImageView *iv = [[UIImageView alloc] initWithImage:img]; iv.frame = CGRectMake(10 * k, 5 * k, 30 * k, 30 * k); iv.tintColor = UIColor.whiteColor; iv.userInteractionEnabled = NO;
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(52 * k, 0, W - 200 * k, rowH)]; l.text = it[@"title"]; l.textColor = UIColor.whiteColor; l.font = [UIFont systemFontOfSize:17 * k]; l.userInteractionEnabled = NO;
        UILabel *kd = [[UILabel alloc] initWithFrame:CGRectMake(W - 150 * k, 0, 140 * k, rowH)]; kd.text = it[@"kind"]; kd.textAlignment = NSTextAlignmentRight; kd.font = [UIFont systemFontOfSize:13 * k];
        kd.textColor = (NSInteger)i == gSpotSel ? UIColor.whiteColor : [UIColor colorWithWhite:1 alpha:0.5]; kd.userInteractionEnabled = NO;
        [row addSubview:iv]; [row addSubview:l]; [row addSubview:kd];
        [gSpotResults addSubview:row];
    }
    CGRect f = gTVPanel.frame; CGFloat want = 64 * k + (gSpotItems.count ? gSpotItems.count * rowH + 14 * k : 0);
    if (fabs(f.size.height - want) > 0.5) { f.size.height = want; gTVPanel.frame = f; for (UIView *v in gTVPanel.subviews) if ([v isKindOfClass:[UIVisualEffectView class]]) v.frame = gTVPanel.bounds; }
}
static void XSpotSearch(NSString *q) {
    q = [q stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSMutableArray *items = [NSMutableArray array];
    if (q.length) {
        NSMutableArray *pre = [NSMutableArray array], *mid = [NSMutableArray array];
        for (NSString *b in gSpotAllApps) {
            NSString *n = gSpotNames[b];
            NSRange r = [n rangeOfString:q options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch];
            if (r.location == NSNotFound) continue;
            [(r.location == 0 ? pre : mid) addObject:@{ @"bundle": b, @"title": n, @"kind": @"Application" }];
        }
        [items addObjectsFromArray:pre]; [items addObjectsFromArray:mid];
        if (items.count > 7) [items removeObjectsInRange:NSMakeRange(7, items.count - 7)];
        [items addObject:@{ @"bundle": [@"@web:" stringByAppendingString:q], @"title": [NSString stringWithFormat:@"Search the web for “%@”", q], @"kind": @"Safari" }];
    }
    gSpotItems = items; gSpotSel = items.count ? 0 : -1;
    XSpotRender();
}
@implementation MSBExt15SpotDelegate
+ (instancetype)shared { static MSBExt15SpotDelegate *d; static dispatch_once_t o; dispatch_once(&o, ^{ d = [MSBExt15SpotDelegate new]; }); return d; }
- (void)changed:(UITextField *)f { XSpotSearch(f.text); }
- (BOOL)textFieldShouldReturn:(UITextField *)f { XSpotOpenSelected(); return NO; }
@end
static void XSpotMove(int d) { if (!gSpotItems.count) return; gSpotSel = MAX(0, MIN((NSInteger)gSpotItems.count - 1, gSpotSel + d)); XSpotRender(); }
static void XSpotOpen(NSString *item) {
    XClosePanel(@"a result was opened");
    if ([item hasPrefix:@"@web:"]) {
        NSString *q = [[item substringFromIndex:5] stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:[@"x-web-search://?" stringByAppendingString:q]] options:@{} completionHandler:nil];
        XL(@"[ext15] Spotlight (TV): web search -> Safari, which comes to the TV");
        XMoveToTVWhenUp(@"com.apple.mobilesafari", 0);
        return;
    }
    XL(@"[ext15] Spotlight (TV): %@ opens on the TV", XP(item));
    XTVAddFwd(item);
}
void XSpotOpenFwd(NSString *item); void XSpotOpenFwd(NSString *item) { XSpotOpen(item); }
static void XSpotOpenSelected(void) { if (gSpotSel >= 0 && gSpotSel < (NSInteger)gSpotItems.count) XSpotOpen(gSpotItems[gSpotSel][@"bundle"]); }
void XSpotEnd(void);
void XSpotEnd(void) {   // (from XClosePanel)
    [gSpotField resignFirstResponder];
    if ([gSpotFocusLock respondsToSelector:NSSelectorFromString(@"invalidate")]) ((void (*)(id, SEL))objc_msgSend)(gSpotFocusLock, NSSelectorFromString(@"invalidate"));
    gSpotFocusLock = nil; gSpotField = nil; gSpotResults = nil; gSpotItems = nil;
}
static void XToggleSpotlightTV(NSString *why) {
    if (gTVPanel && [objc_getAssociatedObject(gTVPanel, @selector(description)) isEqual:@"spotlight"]) { XClosePanel(@"toggled again"); return; }
    NSMutableArray *list = [NSMutableArray array]; NSMutableDictionary *names = [NSMutableDictionary dictionary]; NSSet *hidden = XHiddenApps();
    @try {
        id model = XCall(XCall(XCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
        for (id icon in XCall(model, @"leafIcons")) {
            NSString *b = [icon respondsToSelector:NSSelectorFromString(@"applicationBundleID")] ? XCall(icon, @"applicationBundleID") : nil;
            if (!b.length || [hidden containsObject:b] || names[b]) continue;
            [list addObject:b]; names[b] = XAppName(b);
        }
    } @catch (NSException *e) {}
    gSpotAllApps = list; gSpotNames = names;
    CGFloat k = XTVScale(), W = 680 * k;
    CGRect area = XTVDesktopArea();
    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(round(CGRectGetMidX(area) - W / 2), round(area.origin.y + area.size.height * 0.2), W, 64 * k)];
    objc_setAssociatedObject(panel, @selector(description), @"spotlight", OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    blur.frame = panel.bounds; blur.layer.cornerRadius = 14 * k; blur.clipsToBounds = YES; [panel addSubview:blur];
    UIImageView *mg = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"magnifyingglass" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:24 * k]]];
    mg.tintColor = [UIColor colorWithWhite:1 alpha:0.7]; mg.frame = CGRectMake(18 * k, 16 * k, 32 * k, 32 * k); mg.contentMode = UIViewContentModeCenter; [panel addSubview:mg];
    MSBExt15SpotField *f = [[MSBExt15SpotField alloc] initWithFrame:CGRectMake(60 * k, 10 * k, W - 80 * k, 44 * k)];
    f.font = [UIFont systemFontOfSize:26 * k]; f.textColor = UIColor.whiteColor; f.tintColor = UIColor.whiteColor;
    f.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"Spotlight Search" attributes:@{ NSForegroundColorAttributeName: [UIColor colorWithWhite:1 alpha:0.4] }];
    f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.returnKeyType = UIReturnKeyGo;
    f.delegate = [MSBExt15SpotDelegate shared];
    [f addTarget:[MSBExt15SpotDelegate shared] action:@selector(changed:) forControlEvents:UIControlEventEditingChanged];
    [panel addSubview:f];
    UIView *res = [[UIView alloc] initWithFrame:CGRectMake(10 * k, 64 * k, W - 20 * k, 0)]; res.clipsToBounds = NO; [panel addSubview:res];
    gSpotField = f; gSpotResults = res; gSpotItems = @[]; gSpotSel = -1;
    XShowPanel(panel, [NSString stringWithFormat:@"Spotlight (%@, %lu apps)", why, (unsigned long)list.count]);
    @try {   // SpringBoard takes the keyboard while it is open (the app with the focus gets it back on close)
        id ws = XCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
        id kfc = [ws respondsToSelector:NSSelectorFromString(@"keyboardFocusController")] ? XCall(ws, @"keyboardFocusController") : nil;
        if ([kfc respondsToSelector:NSSelectorFromString(@"lockFocusToSpringBoardForReason:")]) gSpotFocusLock = ((id (*)(id, SEL, id))objc_msgSend)(kfc, NSSelectorFromString(@"lockFocusToSpringBoardForReason:"), @"MSBExt15TVSpotlight");
    } @catch (NSException *e) { XL(@"[ext15] Spotlight focus lock threw %@", e); }
    [gTVWindow makeKeyWindow];
    BOOL ok = [f becomeFirstResponder];
    XL(@"[ext15] Spotlight (TV): focus lock %@, field first responder %d", XShort(gSpotFocusLock, 80), ok);
}
// The factor the whole TV Dock is drawn at so that it fits the TV's width with 12 desktop points free on each side: 1 when it fits as it is
// (the usual case), smaller for many icons on a small TV (1280 x 720), never below 0.4. Pure (tools/test-ext15r3.sh).
static CGFloat XTVDockFit(CGFloat dockWidth, CGFloat scale, CGFloat tvWidth) {
    CGFloat room = tvWidth - 24 * scale, need = dockWidth * scale;
    if (!(need > 0) || !(room > 0) || need <= room) return 1;
    return MAX(0.4, room / need);
}
// The TV Dock's outer view: every point of an icon's slot is that icon's -- half the gap on each side, the bar's margin above it, all below it, and the
// grown picture where the wave carries it out of the bar --, as an icon view on the iPad's Dock is larger than its picture. Before, only the picture
// itself took the click: one that landed in a gap or just under an icon did nothing.
@interface MSBExt15DockBox : UIView
@end
@implementation MSBExt15DockBox
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha <= 0.01 || !self.userInteractionEnabled) return nil;
    UIView *icons = XDockIconsOf(self);
    CGPoint l = [self convertPoint:p toView:icons];
    for (UIView *v in icons.subviews) {
        CGRect slot = CGRectInset(v.frame, -XDOCK_GAP / 2.0, -XDOCK_PAD);   // (its frame: scaled and moved with the wave)
        slot.size.height += 200;   // (down to the display's edge, as on a Mac: a pointer pushed against it is still on the icon)
        if (objc_getAssociatedObject(v, @selector(applicationBundleID)) && CGRectContainsPoint(slot, l)) return v;
    }
    return [super hitTest:p withEvent:event];
}
@end
// An app's icon bounces in the TV Dock while the app opens, as in the iPad's (Settings > Dock > Animate Opening Applications): the bounce is that
// Dock's own (dock/Bounce.m MSBDDockBounceAnimation: drawn by the render server), when it ends common/DockBounce.h's. Its end is the app's window on
// the TV (gTVApps). The Dock is built again when that window comes, so an icon's bounce is kept by app -- its start, and its end once known -- and put
// on the icon the new Dock has for it, at the same moment of the same bounce.
static NSMutableDictionary<NSString *, NSNumber *> *gDockBounceStart, *gDockBounceEnd; static NSTimer *gDockBounceTimer;   // (CACurrentMediaTime)
static void XDockBounceDraw(NSString *bundle) {
    static id (*anim)(CGFloat, double, float); if (!anim) anim = dlsym(RTLD_DEFAULT, "MSBDDockBounceAnimation");
    double start = gDockBounceStart[bundle].doubleValue, end = gDockBounceEnd[bundle].doubleValue;
    if (!anim || start <= 0) return;
    for (UIView *v in XDockIconsOf(gTVDock).subviews) {
        if (![objc_getAssociatedObject(v, @selector(applicationBundleID)) isEqual:bundle]) continue;
        CAAnimation *a = anim(v.bounds.size.height, [v.layer convertTime:start fromLayer:nil], end > 0 ? (float)llround((end - start) / MSBD_BOUNCE_PERIOD) : HUGE_VALF);
        if (a) [v.layer addAnimation:a forKey:@"msbd.bounce"];
        return;
    }
}
static void XDockBounceLook(void) {   // (every 0.2 s while an icon bounces, and with each new Dock)
    double now = CACurrentMediaTime();
    for (NSString *b in gDockBounceStart.allKeys) {
        double start = gDockBounceStart[b].doubleValue, end = gDockBounceEnd[b].doubleValue;
        if (end > 0) { if (now >= end) { [gDockBounceStart removeObjectForKey:b]; [gDockBounceEnd removeObjectForKey:b]; } continue; }
        end = MSBDBounceEndsAt(start, now, gTVApps[b] != nil, 1, 0, MSBD_BOUNCE_PERIOD, MSBD_BOUNCE_CAP, MSBD_BOUNCE_NO_LAUNCH);
        if (end > 0) { gDockBounceEnd[b] = @(end); XDockBounceDraw(b); }   // (it finishes the bounce it is in)
    }
    if (!gDockBounceStart.count) { [gDockBounceTimer invalidate]; gDockBounceTimer = nil; }
}
static void XDockBounceStart(NSString *bundle) {
    static BOOL (*wanted)(void); if (!wanted) wanted = dlsym(RTLD_DEFAULT, "MSBDDockBouncesOn");
    if (!bundle.length || !gTVDock || !wanted || !wanted() || gDockBounceStart[bundle]) return;
    if (!gDockBounceStart) { gDockBounceStart = [NSMutableDictionary dictionary]; gDockBounceEnd = [NSMutableDictionary dictionary]; }
    gDockBounceStart[bundle] = @(CACurrentMediaTime());
    XDockBounceDraw(bundle);
    if (!gDockBounceTimer) gDockBounceTimer = [NSTimer scheduledTimerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *t) { XDockBounceLook(); }];
}
static void XDockBounceKeep(void) {   // (a new Dock: the icons that bounce go on in it)
    if (!gDockBounceStart.count) return;
    XDockBounceLook();
    for (NSString *b in gDockBounceStart.allKeys) XDockBounceDraw(b);
}
static void XDockBounceOff(void) { [gDockBounceTimer invalidate]; gDockBounceTimer = nil; [gDockBounceStart removeAllObjects]; [gDockBounceEnd removeAllObjects]; }
// What this Dock shows is what the iPad's shows: its apps, its recent apps, a dot under every app that runs (not only the ones with a window on the
// TV), light or dark. Before, it had no recent apps, was always dark, and was built again only when a window came to the TV or left it, so an app put
// in the Dock, moved, taken out or quit on the iPad, or a Dock setting, did not reach it. Now the desktop's 1 s watch compares one line of all of it
// (XDockSignature) and builds the Dock again when it differs.
static NSMutableArray<NSString *> *XDockApps(NSUInteger *pinned) {   // left to right: the iPad Dock's own; its recent apps; then the apps with a window on the TV that are in neither
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    @try {
        id ic = XCall(objc_getClass("SBIconController"), @"sharedInstance");
        id dock = XCall(XCall(XCall(ic, @"iconManager"), @"rootFolder"), @"dock");
        for (id icon in XCall(dock, @"icons")) { NSString *b = XCall(icon, @"applicationBundleID"); if (b.length) [out addObject:b]; }
    } @catch (NSException *e) { XL(@"[ext15] tvdock: %@", e); }
    if (pinned) *pinned = out.count;
    static NSArray *(*recents)(void); if (!recents) recents = dlsym(RTLD_DEFAULT, "MSBDDockRecentApps");
    NSArray *recent = recents ? recents() : nil;
    for (NSString *b in recent) if (![b isEqualToString:@"?"] && ![out containsObject:b]) [out addObject:b];
    for (NSString *b in [gTVApps.allKeys sortedArrayUsingSelector:@selector(compare:)]) if (![out containsObject:b]) [out addObject:b];
    return out;
}
static NSSet<NSString *> *XDockRunning(void) {   // the apps with a running dot in the iPad's Dock (nil: the dots are switched off)
    static NSSet *(*running)(void); if (!running) running = dlsym(RTLD_DEFAULT, "MSBDDockRunningApps");
    return running ? running() : [NSSet set];
}
static BOOL XDockHasDot(NSString *bundle, NSSet<NSString *> *running) { return running && ([running containsObject:bundle] || gTVApps[bundle] != nil); }
static NSDictionary<NSString *, NSString *> *XDockBadges(void) {   // the badges the iPad's Dock shows now: app -> text
    static NSDictionary *(*fn)(void); if (!fn) fn = dlsym(RTLD_DEFAULT, "MSBDDockBadges");
    return fn ? fn() : nil;
}
static UIView *XDockBadgeView(NSString *text, CGFloat icon) {   // the red badge at the icon's top right corner, in the shares of the icon SpringBoard's has (26 pt on a 76 pt icon)
    CGFloat h = round(icon * 0.34), out = round(icon * 0.12);
    UILabel *l = [UILabel new];
    l.text = text; l.font = [UIFont systemFontOfSize:h * 0.66]; l.textColor = [UIColor whiteColor]; l.textAlignment = NSTextAlignmentCenter;
    l.backgroundColor = [UIColor systemRedColor]; l.layer.cornerRadius = h / 2; l.clipsToBounds = YES;
    CGFloat w = MIN(icon, MAX(h, ceil([l sizeThatFits:CGSizeMake(icon, h)].width) + round(h * 0.56)));
    l.frame = CGRectMake(icon + out - w, -out, w, h);
    return l;
}
static NSString *XDockSignature(void) {
    static BOOL (*lpClassic)(void), (*dlShown)(void), (*fiShown)(void);
    if (!lpClassic) { lpClassic = dlsym(RTLD_DEFAULT, "MSBDLaunchpadClassic"); dlShown = dlsym(RTLD_DEFAULT, "MSBDDownloadsShown"); fiShown = dlsym(RTLD_DEFAULT, "MSBDFinderShown"); }
    NSMutableString *line = [NSMutableString stringWithFormat:@"%d%d%d%d%ld %ld", lpClassic ? lpClassic() : 1, dlShown ? dlShown() : 1, fiShown ? fiShown() : 0, XDockAutoHides(),
                             (long)[UIScreen mainScreen].traitCollection.userInterfaceStyle, (long)[[NSCalendar currentCalendar] component:NSCalendarUnitDay fromDate:[NSDate date]]];   // (the day: Calendar's picture)
    NSSet *running = XDockRunning();
    NSDictionary *badges = XDockBadges();
    NSUInteger pinned = 0;
    NSArray<NSString *> *all = XDockApps(&pinned);
    [line appendFormat:@" %lu", (unsigned long)pinned];
    for (NSString *b in all) [line appendFormat:@"|%@%@%@", b, XDockHasDot(b, running) ? @"*" : @"", badges[b] ?: @""];
    return line;
}
static NSString *gTVDockShown;   // (XDockSignature when the Dock was built last)
static void XTVDockFollow(void) {   // (from the 1 s watch while the desktop is up)
    if (gTVDock && ![XDockSignature() isEqualToString:gTVDockShown]) XRefreshDock();
}
// An app's picture as the iPad's Dock has it: SpringBoard's own icon, drawn for this Dock (-[SBIcon iconImageWithInfo:], as the desktop asks it in
// MSBDDesktopNotes.m): Calendar's day, a web app's own picture, an icon theme's. Twice the size it rests at, for the wave. nil: not to be had in that
// shape (the caller then takes the app's picture from the system, as before).
static UIImage *XDockPicture(NSString *bundle, CGFloat side, double scale) {
    typedef struct { CGSize size; double scale, radius; } XIconInfo;   // (SpringBoard's SBIconImageInfo)
    id model = XCall(XCall(XCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
    SEL find = NSSelectorFromString(@"applicationIconForBundleIdentifier:"), draw = NSSelectorFromString(@"iconImageWithInfo:");
    id icon = [model respondsToSelector:find] ? ((id (*)(id, SEL, id))objc_msgSend)(model, find, bundle) : nil;
    Method m = icon ? class_getInstanceMethod(object_getClass(icon), draw) : NULL;
    const char *types = m ? method_getTypeEncoding(m) : NULL;
    if (!types || types[0] != '@' || !strstr(types, "{SBIconImageInfo={CGSize=dd}dd}")) return nil;
    XIconInfo info = { CGSizeMake(side, side), 2.0 * scale, XDockIconCorner(YES, NO, 0, side) };
    id img = nil;
    @try { img = ((id (*)(id, SEL, XIconInfo))objc_msgSend)(icon, draw, info); } @catch (NSException *e) { XL(@"[ext15] tvdock: %@'s picture threw %@", bundle, e); }
    return [img isKindOfClass:[UIImage class]] && ((UIImage *)img).size.width >= 8.0 ? img : nil;
}
// The Dock was built again in sight. An app that joined it grows in its place and one that left shrinks away, while the others slide to where they stand
// now and the bar with them, as in a Mac's Dock; the whole Dock faded into the next one. Another look (light or dark) or Reduce Motion: that fade.
static void XDockFollows(UIView *was, UIView *now) {
    if (MSBReduceMotion() || was.overrideUserInterfaceStyle != now.overrideUserInterfaceStyle) {
        now.alpha = 0;
        MSBAnimate(0.18, 0, 0, 0, ^{ now.alpha = 1; was.alpha = 0; }, ^(BOOL f) { [was removeFromSuperview]; });
        return;
    }
    UIView *iconsWas = XDockIconsOf(was), *icons = XDockIconsOf(now), *barWas = was.subviews.firstObject, *bar = now.subviews.firstObject;
    NSMutableDictionary<NSString *, UIView *> *old = [NSMutableDictionary dictionary]; NSMutableArray<UIView *> *oldLines = [NSMutableArray array];
    for (UIView *v in iconsWas.subviews) {
        NSString *b = objc_getAssociatedObject(v, @selector(applicationBundleID));
        if (b) old[b] = v; else if (objc_getAssociatedObject(v, kXDockLineKey)) [oldLines addObject:v];
    }
    CGPoint (^seen)(UIView *) = ^CGPoint(UIView *v) { CALayer *l = v.layer.presentationLayer ?: v.layer; return [iconsWas convertPoint:CGPointMake(l.position.x + l.transform.m41, l.position.y + l.transform.m42) toView:icons]; };
    void (^slide)(UIView *, UIView *) = ^(UIView *v, UIView *from) {
        double dx = seen(from).x - (v.center.x + v.transform.tx);
        if (fabs(dx) > 0.25) [v.layer addAnimation:XAway(@"position.x", dx, 0, kMSBDSpringPlace) forKey:@"msbd.slide"];
    };
    NSUInteger line = 0;
    for (UIView *v in icons.subviews) {
        NSString *b = objc_getAssociatedObject(v, @selector(applicationBundleID)); UIView *dot = objc_getAssociatedObject(v, kXDockDotKey), *from = b ? old[b] : nil;
        if (from) { slide(v, from); UIView *dotWas = objc_getAssociatedObject(from, kXDockDotKey); if (dot && dotWas) slide(dot, dotWas); [old removeObjectForKey:b]; continue; }
        if (objc_getAssociatedObject(v, kXDockLineKey)) { if (line < oldLines.count) slide(v, oldLines[line]); line++; continue; }
        if (!b) continue;
        CASpringAnimation *grows = XAway(@"transform", 0, 0, kMSBDSpringArrive);   // (on top of what the wave gives it)
        grows.fromValue = [NSValue valueWithCATransform3D:CATransform3DMakeScale(0.3, 0.3, 1)]; grows.toValue = [NSValue valueWithCATransform3D:CATransform3DIdentity];
        CABasicAnimation *shows = [CABasicAnimation animationWithKeyPath:@"opacity"]; shows.fromValue = @0; shows.toValue = @1; shows.duration = kMSBDFadeTime;
        [v.layer addAnimation:grows forKey:@"msbd.grow"]; [v.layer addAnimation:shows forKey:@"msbd.show"]; [dot.layer addAnimation:shows forKey:@"msbd.show"];
    }
    for (UIView *v in old.allValues) {   // (it is no icon of this Dock any more: nothing finds it, no click and no wave)
        CGPoint at = seen(v);
        objc_setAssociatedObject(v, @selector(applicationBundleID), nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.userInteractionEnabled = NO; [v.layer removeAllAnimations]; v.transform = CGAffineTransformIdentity; v.center = at;
        [icons insertSubview:v atIndex:0];
        MSBAnimate(kMSBDLeaveTime, 0, 0, UIViewAnimationOptionCurveEaseIn, ^{ v.alpha = 0; v.transform = CGAffineTransformMakeScale(0.3, 0.3); }, ^(BOOL f) { [v removeFromSuperview]; });
    }
    CALayer *barSeen = barWas.layer.presentationLayer ?: barWas.layer;
    CGRect to = bar.frame, from = [was convertRect:barSeen.frame toView:now];
    if (fabs(from.size.width - to.size.width) > 0.25 || fabs(from.origin.x - to.origin.x) > 0.25) {
        [UIView performWithoutAnimation:^{ bar.frame = from; }];
        MSBAnimateSpring(kMSBDSpringPlace, 0, kXMoves, ^{ bar.frame = to; }, nil);
    }
    CAAnimation *edge = [was.layer animationForKey:@"msbd.edge"];   // (it was just coming in over the display's edge: it goes on doing so)
    if (edge) [now.layer addAnimation:edge forKey:@"msbd.edge"];
    [was removeFromSuperview];
}
static void XTVDock(void) {
    if (!gTVWindow) return;
    XEdgeSensor(YES);
    { static int tok = 0; if (!tok) notify_register_dispatch("com.besiktasliseba.macstatusbar.finder.windows", &tok, dispatch_get_main_queue(), ^(int t) { XRefreshDock(); }); }   // (Finder's dot)
    if (gTVDock) objc_setAssociatedObject(gTVRoot, @selector(dockLeaving), gTVDock, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (faded out by the new one)
    gTVDock = nil;
    // macOS: after a divider the recent apps and the apps with a window on the TV that are not in the Dock (a minimized window comes back from there)
    NSUInteger pinned = 0;
    NSMutableArray *bundles = XDockApps(&pinned);
    NSSet *open = XDockRunning(); NSDictionary *badges = XDockBadges();
    NSUInteger apps = bundles.count;
    // macOS order (owner, 2 Oct): Finder first (leftmost, when the iPad Dock shows it), Launchpad (our App Library, drawn like the iPad Dock's)
    // next to it, then the apps; after the apps a divider and the Downloads stack (MacDock's, when it is switched on there). Found in MacDock
    // with dlsym.
    static UIImage *(*lpImage)(CGFloat, BOOL); static BOOL (*lpClassic)(void); static UIImage *(*dlImage)(CGFloat); static BOOL (*dlShown)(void);
    static UIImage *(*fiPicture)(CGFloat, CGFloat *, BOOL *); static BOOL (*fiShown)(void);
    if (!lpImage) { lpImage = dlsym(RTLD_DEFAULT, "MSBDLaunchpadImage"); lpClassic = dlsym(RTLD_DEFAULT, "MSBDLaunchpadClassic"); dlImage = dlsym(RTLD_DEFAULT, "MSBDDownloadsFolderImage"); dlShown = dlsym(RTLD_DEFAULT, "MSBDDownloadsShown");
        fiPicture = dlsym(RTLD_DEFAULT, "MSBDFinderDockPicture"); fiShown = dlsym(RTLD_DEFAULT, "MSBDFinderShown"); }
    { static id themeWatch; if (!themeWatch) themeWatch = [[NSNotificationCenter defaultCenter] addObserverForName:@"MSBDIconThemeChanged" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { XRefreshDock(); }]; }   // (an icon theme switched on or off: Finder's picture follows here as on the iPad's Dock -- common/IconTheme.h kMSBDIconThemeChanged; only a Dock that is up is rebuilt)
    NSMutableArray *lead = [NSMutableArray array];
    if (fiPicture && fiShown && fiShown()) [lead addObject:@"@finder"];
    [lead addObject:@"@applibrary"];
    [bundles insertObjects:lead atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0, lead.count)]];
    pinned += lead.count; apps += lead.count;
    BOOL downloads = dlImage && (!dlShown || dlShown());
    if (downloads) [bundles addObject:@"@downloads"];
    SEL imgSel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    double sc = XTVScale();
    CGFloat icon = XDOCK_ICON, gap = XDOCK_GAP, pad = XDOCK_PAD, divider = apps > pinned ? 16 : 0, divider2 = downloads ? 16 : 0;
    CGFloat w = pad * 2 + bundles.count * icon + (bundles.count ? bundles.count - 1 : 0) * gap + divider + divider2, h = icon + pad * 2;
    UIVisualEffectView *bar = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];   // (light or dark as the iPad: box, below)
    bar.frame = CGRectMake(0, 0, w, h);
    UIView *box0 = [[UIView alloc] initWithFrame:bar.frame];   // (icons layer, above the bar)
    bar.layer.cornerRadius = 18; bar.clipsToBounds = YES;
    uint64_t finderWindows = 0;
    { static int tok = 0; if (!tok) notify_register_check("com.besiktasliseba.macstatusbar.finder.windows", &tok); if (tok) notify_get_state(tok, &finderWindows); }
    for (NSUInteger i = 0; i < bundles.count; i++) {
        BOOL special = [bundles[i] hasPrefix:@"@"], finder = [bundles[i] isEqualToString:@"@finder"], finderFill = NO;
        CGFloat finderRatio = 0;
        UIImage *img = nil;
        if ([bundles[i] isEqualToString:@"@applibrary"]) img = lpImage ? lpImage(icon * sc, lpClassic ? lpClassic() : YES) : [UIImage systemImageNamed:@"square.grid.3x3.fill"];
        else if ([bundles[i] isEqualToString:@"@downloads"]) img = dlImage(icon * sc);
        else if (finder) img = fiPicture(icon * sc, &finderRatio, &finderFill);
        else img = XDockPicture(bundles[i], icon, sc) ?: ([UIImage respondsToSelector:imgSel] ? ((UIImage *(*)(id, SEL, NSString *, int, CGFloat))objc_msgSend)([UIImage class], imgSel, bundles[i], 2, 2.0 * sc) : nil);
        UIImageView *iv = [[UIImageView alloc] initWithImage:img];
        iv.frame = CGRectMake(pad + i * (icon + gap) + (i >= pinned ? divider : 0) + (i >= apps ? divider2 : 0), pad, icon, icon);
        double corner = XDockIconCorner(special, finder, finderRatio, icon);
        if (corner > 0) { iv.layer.cornerRadius = corner; iv.layer.cornerCurve = kCACornerCurveContinuous; iv.clipsToBounds = YES; }
        if (finder && finderFill) { iv.contentMode = UIViewContentModeScaleAspectFill; iv.clipsToBounds = YES; }
        iv.userInteractionEnabled = YES;
        objc_setAssociatedObject(iv, @selector(applicationBundleID), bundles[i], OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // our cursor click reads this
        if (!special && badges[bundles[i]]) [iv addSubview:XDockBadgeView(badges[bundles[i]], icon)];   // (on the picture: it grows with it)
        [box0 addSubview:iv];   // (above the blurred bar, unclipped: the icons can grow out of it under the cursor)
        BOOL running = special ? ([bundles[i] isEqualToString:@"@finder"] && finderWindows > 0) : XDockHasDot(bundles[i], open);
        if (running) {   // running, on the iPad or on the TV (Finder: has a window open): a dot under the icon
            UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(CGRectGetMidX(iv.frame) - 2, h - 6, 4, 4)];
            dot.backgroundColor = [UIColor labelColor]; dot.layer.cornerRadius = 2; dot.userInteractionEnabled = NO;
            objc_setAssociatedObject(iv, kXDockDotKey, dot, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (XDockWaveApply moves it with its icon)
            [box0 addSubview:dot];
        }
    }
    void (^addLine)(UIView *) = ^(UIView *line) {   // (a divider: with the icons, whose wave moves it, not in the bar, which grows under them)
        line.backgroundColor = [[UIColor labelColor] colorWithAlphaComponent:0.3]; line.userInteractionEnabled = NO;
        objc_setAssociatedObject(line, kXDockLineKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [box0 addSubview:line];
    };
    if (divider) addLine([[UIView alloc] initWithFrame:CGRectMake(pad + pinned * (icon + gap) - gap / 2 + divider / 2 - 0.5, pad + 4, 1, icon - 8)]);
    if (divider2) addLine([[UIView alloc] initWithFrame:CGRectMake(pad + apps * (icon + gap) + divider - gap / 2 + divider2 / 2 - 0.5, pad + 4, 1, icon - 8)]);
    UIView *box = [[MSBExt15DockBox alloc] initWithFrame:bar.bounds];
    box.overrideUserInterfaceStyle = [UIScreen mainScreen].traitCollection.userInterfaceStyle;   // (the iPad's Light or Dark; XDockSignature has it, so a change builds the Dock again)
    [box addSubview:bar]; [box addSubview:box0];
    objc_setAssociatedObject(box, @selector(subviews), box0, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (XDockIconsOf finds the icons here)
    CGFloat fit = XTVDockFit(w, sc, gTVRoot.bounds.size.width);
    box.transform = CGAffineTransformMakeScale(sc * fit, sc * fit);
    box.center = CGPointMake(CGRectGetMidX(gTVRoot.bounds), gTVRoot.bounds.size.height - (h * fit / 2 + 8) * sc);
    CGFloat targetAlpha = ((XFrontTVApp().fullScreen || XDockAutoHides()) && !gDockRevealed) ? 0 : 1;   // (a rebuilt Dock keeps the full-screen hide state)
    UIView *oldDock = objc_getAssociatedObject(gTVRoot, @selector(dockLeaving));
    objc_setAssociatedObject(gTVRoot, @selector(dockLeaving), nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    box.alpha = targetAlpha;
    [gTVRoot addSubview:box];
    if (gTVCursor.superview == gTVRoot) [gTVRoot bringSubviewToFront:gTVCursor];
    gTVDock = box; gTVDockShown = XDockSignature();
    if (gDockWave.influence > 0.0) { if (gDockWave.over) XDockMagnify(gTVCursorPos); XDockWaveApply(box); }   // (built again under the cursor -- an app opened or closed --: the wave stays on, as after a layout of the iPad's Dock)
    BOOL inSight = oldDock.superview && oldDock.alpha > 0.5, stays = targetAlpha > 0;
    if (inSight && stays) XDockFollows(oldDock, box);
    else {   // (a window took the full screen or gave it back in this moment: the new Dock is the one that goes or comes over the edge)
        if (oldDock.superview && inSight != stays) { box.alpha = inSight ? 1 : 0; XSetChromeVisible(box, stays); }
        [oldDock removeFromSuperview];
    }
    XDockBounceKeep();   // (... and an icon that bounces goes on bouncing)
    XL(@"[ext15] tvdock: %lu apps, %.0f x %.0f pt at %.0fx%@", (unsigned long)bundles.count, w, h, sc, fit < 1 ? [NSString stringWithFormat:@", drawn at %.2f to fit the TV's width", fit] : @"");
}
// A right click on an icon of the Dock: its menu above the icon, as on a Mac. An app with a window here: the window by name (ticked while it is the active
// one), Minimize, Move to iPad, Quit. Any other app: Open, and Quit while it runs. Finder, Launchpad and Downloads: Open. "Open" is a click on the icon.
static BOOL XDockRightClick(CGPoint p) {
    UIView *icon = gTVDock.alpha > 0.5 && XChromeCovers(gTVDock, p) ? [gTVRoot hitTest:p withEvent:nil] : nil;
    if (![icon isDescendantOfView:gTVDock]) return NO;
    NSString *b = objc_getAssociatedObject(icon, @selector(applicationBundleID));
    if (!b.length) return YES;   // (between the icons)
    if (gTVPanel) XClosePanel(@"a menu of the Dock");
    NSMutableArray *rows = [NSMutableArray array];
    void (^add)(NSString *, BOOL, BOOL, dispatch_block_t) = ^(NSString *title, BOOL on, BOOL tick, dispatch_block_t act) {
        [rows addObject:@{ @"title": title, @"on": @(on), @"tick": @(tick), @"act": [act copy] }]; };
    MSBExt15TVApp *a = gTVApps[b];
    BOOL seen = a && !a.minimized && !a.box.hidden && !a.leaving;
    dispatch_block_t open = ^{ gTVMenuClickAt = CACurrentMediaTime(); XTVAddFwd(b); };
    if ([b isEqualToString:@"@finder"]) add(@"Open", YES, NO, ^{ XFinderFromTV(); });
    else if ([b isEqualToString:@"@applibrary"]) add(@"Open", YES, NO, ^{ XToggleAppLibrary(); });
    else if ([b isEqualToString:@"@downloads"]) add(@"Open", YES, NO, ^{ XToggleDownloads(); });
    else if ([b hasPrefix:@"@"]) return YES;
    else if (a) {
        add(XAppName(b), YES, seen && [gTVActiveBundle isEqualToString:b], open);
        [rows addObject:[NSNull null]];
        add(@"Minimize", seen, NO, ^{
            XOverviewEnd(@"a row of the Dock's menu", NO);
            MSBExt15TVApp *n = gTVApps[b];
            if (n && !n.minimized && !n.box.hidden && !n.leaving) XAnimateMinimize(n.box, b, NO);
        });
        add(@"Move to iPad", YES, NO, ^{ XOverviewEnd(@"a row of the Dock's menu", NO); XTVMoveToIPad(b); });
        [rows addObject:[NSNull null]];
        add(@"Quit", YES, NO, ^{ XTVClose(b); });
    } else {
        add(@"Open", YES, NO, open);
        if ([XDockRunning() containsObject:b]) { [rows addObject:[NSNull null]]; add(@"Quit", YES, NO, ^{ MSBExt15ForceQuitBundle(b); }); }
    }
    gDockMenuUp = MSBExt15MenuAbove(icon, rows);
    XL(@"[ext15] the Dock's menu of %@: %lu rows%@", b, (unsigned long)rows.count, gDockMenuUp ? @"" : @", not opened");
    return YES;
}

// ---------- the switch: Settings > Extend to External Display (iOS 15), pref extendDisplay15 (off by default) ----------
// On: a TV that is plugged in becomes our second desktop (TV window at 2x, Mac menu bar, our Dock; apps come over with tvadd / the Dock), at
// once when switched on with the TV already there, on every plug-in, and after a respring. Off: every app back to the iPad, desktop gone,
// mirroring back. Unplugging tears it down (XWatchDisconnect). iOS 15 only (iPadOS 16 has its own extended display).
static BOOL XExtendPref(void) {
    CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("extendDisplay15"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : NO;   // (OFF by default: a new feature is on only when switched on)
    if (v) CFRelease(v);
    return on;
}
// While the desktop is on: an app that opens its OWN external-display scene (games, video, PPSSPP) gets a window box on the desktop by itself
// (XTVAddExternal), and the box goes when that scene ends. Checked once a second (a scene list query; nothing while no desktop).
static NSTimer *gExtWatch;
static void XTVAddExternal(NSString *bundle);
// Has an app's own TV scene anything in it? iPadOS gives the app in front on the iPad a TV scene of its own whether the app draws on a TV or not
// (2 Dec 19:05: Clock, opened on the iPad as a full-screen-only app, had "com.apple.mobiletimer - AirPlay" with nothing in it; shown full screen
// in its black box it made the whole TV black until Clock was quit). A scene the app has put no layer into is not shown; the watch asks again
// every second, so a game or a video's TV picture appears when the app starts drawing it. Pure (tools/test-ext15r2.sh): known = the layer count
// could be read (-[FBScene layerManager] and -[FBSceneLayerManager layers], both in iPadOS 15.6.1's FrontBoard); not known: shown, as before.
static BOOL XOwnTVSceneShown(BOOL known, NSUInteger layers) { return !known || layers > 0; }
// A shown scene of an app's own that then has nothing in it (the app stopped drawing on the TV, its TV scene stays): its box goes after two 1 s
// readings in a row with 0 layers (one reading alone can fall between two layers of a scene that is changing its content), and comes back by
// the same watch when the app draws again. Pure (tools/test-ext15r3.sh).
static int XOwnTVSceneEmptyTicks(int ticks, BOOL shown) { return shown ? 0 : ticks + 1; }
static BOOL XOwnTVSceneGoes(int ticks) { return ticks >= 2; }
static BOOL XSceneHasContent(id scene, NSUInteger *count) {
    BOOL known = NO; NSUInteger n = 0;
    @try {   // (FrontBoard's private objects, read every second: a reading that throws counts as "not known", which shows the scene as before)
        SEL lm = NSSelectorFromString(@"layerManager"), ly = NSSelectorFromString(@"layers");
        id m = [scene respondsToSelector:lm] ? ((id (*)(id, SEL))objc_msgSend)(scene, lm) : nil;
        id layers = [m respondsToSelector:ly] ? ((id (*)(id, SEL))objc_msgSend)(m, ly) : nil;
        known = m != nil && [layers respondsToSelector:@selector(count)];
        n = known ? [layers count] : 0;
    } @catch (NSException *e) { known = NO; n = 0; }
    if (count) *count = n;
    return XOwnTVSceneShown(known, n);
}
static BOOL XTVSizeStale(CGSize built, CGSize now); static BOOL XTVFollowMode(NSString *how); static void XTVWallpaperAppearance(void);
// Light / Dark: the system's setting reaches the iPad's screen only. The TV screen's style was set once, at the desktop's start (XPublishDesktop), so after
// a change on the iPad -- by hand or at sunset -- the menu bar, Dock, menus, banners and the sheets of the apps on the TV kept the old look until the
// TV was plugged in again. Asked by the 1 s watch: one comparison; the note XPublishDesktop posts makes the apps look too (AppBridge.x).
static void XTVStyleFollow(void) {
    static long askedFor; static CFTimeInterval askedAt;
    long now = [UIScreen mainScreen].traitCollection.userInterfaceStyle, tv = XExternalScreen().traitCollection.userInterfaceStyle;
    if (!now || !tv || now == tv) return;
    if (askedFor == now && CACurrentMediaTime() - askedAt < 10) return;   // (a TV screen that does not take it is not asked every second)
    askedFor = now; askedAt = CACurrentMediaTime();
    XPublishDesktop(YES);
    // (iPadOS tells the scenes on the iPad's display only. An app that is on the TV kept the old look, and brought it back to the iPad)
    SEL set = NSSelectorFromString(@"setUserInterfaceStyle:");
    for (MSBExt15TVApp *a in [gTVApps allValues]) XUpdateScene(a.scene, ^(id m) { if ([m respondsToSelector:set]) ((void (*)(id, SEL, long))objc_msgSend)(m, set, now); });
    XRefreshDock(); XRelayoutTVBar();
}
// Once a second while a desktop is up and in sight (XTVWatchesRun): what follows the iPad and has no notice of its own. One line each, and each no more
// than a comparison when nothing changed.
static void XTVSecond(void) {
    XTVWallpaperAppearance();   // (the Desktop Picture's dark / light version follows the iPad's appearance: one comparison, nothing else)
    XTVStyleFollow();
    XBoxLooksFollow();   // (the windows' title bars and hairlines too)
    XTVDockFollow();   // (the Dock follows the iPad's: one comparison, nothing else)
    XOverviewSecond();
    XTVRecordsNote();   // (what a respring finds: written when a window came, went or moved)
}
static void XWatchExternalScenes(BOOL on) {
    [gExtWatch invalidate]; gExtWatch = nil;
    if (!on || !XTVWatchesRun(gTVWindow != nil, gTVLocked, gTVBlanked)) return;   // (nothing runs at rest: XTVRestApply starts it again)
    gExtWatch = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *t) {
        if (!gTVWindow) { [t invalidate]; if (gExtWatch == t) gExtWatch = nil; return; }   // (no desktop: this watch ends itself)
        @try {
        { BOOL known = NO, inList = XDisplayConnected(gTVIdentity, &known);   // (the desktop's display has gone and no notice said so: taken down outside
          if (XTVDisplayGone(YES, gTVIdentity != nil, known, inList)) { dispatch_async(dispatch_get_main_queue(), ^{ XTVGoneNow(@"the 1 s watch"); }); return; } }   //  this timer's own call, like the rebuild below)
        if (XTVSizeStale(gTVBuiltSize, XExternalScreen().bounds.size)) {   // (the TV's size changed under the desktop: rebuilt, outside this timer's
            dispatch_async(dispatch_get_main_queue(), ^{ XTVFollowMode(@"the 1 s watch"); }); return; }   //  own call -- the rebuild replaces the timer)
        XTVSecond();
        id mgr = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
        SEL q = NSSelectorFromString(@"scenesPassingTest:");
        if (![mgr respondsToSelector:q]) return;
        NSArray *ext = ((id (*)(id, SEL, id))objc_msgSend)(mgr, q, ^BOOL(id sc) { NSString *i = XCall(sc, @"identifier"); return [i containsString:@" - AirPlay"] && XBool(sc, @"isValid"); });
        for (id sc in ext) {
            NSString *i = XCall(sc, @"identifier");
            NSString *bundle = [i componentsSeparatedByString:@" - "].firstObject;
            if (!bundle.length || gTVApps[bundle] || XTVJustLeft(gTVLeftAt[bundle].doubleValue, CACurrentMediaTime())) continue;
            id sst = XCall(sc, @"settings");   // (an app that was left keeps its TV scene and its last picture for a while: not put back on the desktop)
            if ([sst respondsToSelector:NSSelectorFromString(@"isForeground")] && !XBool(sst, @"isForeground")) continue;
            NSUInteger layers = 0;
            if (!XSceneHasContent(sc, &layers)) {   // (said once per scene, not every second -- also with two such scenes at a time)
                static NSMutableSet *said; if (!said) said = [NSMutableSet set];
                if (i && ![said containsObject:i]) { if (said.count >= 32) [said removeAllObjects]; [said addObject:i]; XL(@"[ext15] %@ has a TV scene of its own with nothing in it (0 layers): not shown, the desktop stays", bundle); }
                continue;
            }
            XL(@"[ext15] %@ opened its own TV scene (%lu layers): shown as a window on the desktop", bundle, (unsigned long)layers); XTVAddExternal(bundle);
        }
        for (NSString *bundle in [gTVApps.allKeys copy]) {
            MSBExt15TVApp *a = gTVApps[bundle];
            if (!a.external) { XTVSceneFollows(a, bundle, a.box.hidden); XTVKeepSceneUnderStrip(bundle, @"the 1 s look"); continue; }   // (58n: a window's scene view stays under its title strip)
            if (!XBool(a.scene, @"isValid")) { XL(@"[ext15] %@'s own TV scene ended: its window goes", bundle); XTVBack(bundle); continue; }
            XTVSceneFollows(a, bundle, a.box.hidden);
            NSUInteger layers = 0; BOOL shown = a.box.hidden || XSceneHasContent(a.scene, &layers);   // (put away: empty as it should be, and still in the Dock)
            a.emptyTicks = XOwnTVSceneEmptyTicks(a.emptyTicks, shown);
            if (XOwnTVSceneGoes(a.emptyTicks)) { XL(@"[ext15] %@'s own TV scene has nothing in it any more: its window goes (back when the app draws on the TV again)", bundle); XTVBack(bundle); }
        }
        } @catch (NSException *e) { XL(@"[ext15] the external-scene watch threw %@", e); }
    }];
}
// cycle_<bundle>: every scene of the app to the background and, 0.6 s later, back to the foreground -- what Home + reopening it does (PPSSPP draws
// nothing on the TV after a fresh launch until it has been through that once, 29 Sep 08:24)
static void XCycleApp(NSString *bundle, NSString *why) {
    id mgr = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
    NSArray *list = ((id (*)(id, SEL, id))objc_msgSend)(mgr, NSSelectorFromString(@"scenesPassingTest:"), ^BOOL(id sc) { return XSceneIsOf(XCall(sc, @"identifier"), bundle); });
    gCycleUntil = CACurrentMediaTime() + 1.2;
    for (id sc in list) XUpdateScene(sc, ^(id m) { ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setForeground:"), NO); });
    XL(@"[ext15] %@: %lu scenes to the background and back (%@)", bundle, (unsigned long)list.count, why);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        for (id sc in list) if (XBool(sc, @"isValid")) XUpdateScene(sc, ^(id m) { ((void (*)(id, SEL, BOOL))objc_msgSend)(m, NSSelectorFromString(@"setForeground:"), YES); });
    });
}
// Privacy: while the iPad is locked the TV must not keep showing app windows. Our TV window is hidden (the TV then mirrors the iPad's Lock
// Screen, like a normal mirror) and comes back after unlocking. lock_<0|1> = test.
// Locked, pure (tools/test-ext15r3.sh): SpringBoard's own answer (-[SBLockScreenManager isUILocked]) decides whenever SpringBoard gives one;
// the Darwin state word com.apple.springboard.lockstate (1 = locked) counts only when it gives none -- the rule of common/AlertQueue.h
// (MSBDAlertLockedOrCovered). The word is not the truth: iPadOS 15.6.1 writes it only as the Lock Screen comes or goes, so after a respring
// with Skip Lock Screen After Respring (no Lock Screen came) it can still read 1 with the Home Screen up, and no notice follows. Taken as
// "locked" (the word OR SpringBoard's answer, in an earlier build), the desktop started hidden and the TV stayed black until a lock and
// unlock (4 Dec). A desktop that starts at the Lock Screen (plugged in or resprung while locked) still starts hidden: SpringBoard says so.
static BOOL XTVLockedFrom(BOOL uiKnown, BOOL uiLocked, BOOL stateKnown, uint64_t state) { return uiKnown ? uiLocked : (stateKnown && state != 0); }
static void XTVPutBack(NSString *why);
static void XLockRelook(void);
// The desktop's watches follow rest (XTVWatchesRun): stopped while the iPad is locked or its screen is off, started again afterwards.
static void XTVRestApply(NSString *why) {
    BOOL run = XTVWatchesRun(gTVWindow != nil, gTVLocked, gTVBlanked);
    if (run) { if (!gEdgeWatch) XEdgeSensor(YES); if (!gExtWatch) XWatchExternalScenes(YES); }
    else { XEdgeSensor(NO); XWatchExternalScenes(NO); XArmCancel(nil); }
    if (gTVWindow) XL(@"[ext15] %@: the desktop's watches %@", why, run ? @"run" : @"are stopped");
}
// The desktop comes into sight (a display plugged in, the iPad unlocked): its picture comes up out of the dark, and the menu bar and the Dock slide in over
// their edges, calm. They are in their places from the start: only what is seen moves.
static void XDesktopArrives(void) {
    if (!gTVRoot || gTVWindow.hidden || gTVLocked) return;
    CABasicAnimation *up = [CABasicAnimation animationWithKeyPath:@"opacity"];
    up.fromValue = @0; up.toValue = @1; up.duration = 0.35; up.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [gTVWallView.layer addAnimation:up forKey:@"msbd.arrive"];
    if (MSBReduceMotion()) return;
    if (gTVDock.alpha > 0.5) XSlideEdge(gTVDock, gTVRoot.bounds.size.height - CGRectGetMinY(gTVDock.frame), YES);
    if (gTVBarBox) [gTVBarBox.layer addAnimation:XAway(@"position.y", -gTVBarBox.frame.size.height, 0, kMSBDSpringCalm) forKey:@"msbd.arrive"];
}
static void XLockChanged(BOOL locked, NSString *why) {
    gTVLocked = locked;
    if (locked && gTVWindow) XDesktopParts(NO, @"the iPad locked");
    if (locked && gOnTV) XLeaveTV(0.5);   // (the pointer's input shield must never stay over the Lock Screen)
    if (locked) XBannerViewTo(NO, @"the iPad locked");   // (the TV's window is hidden now: a banner over the Lock Screen, a call say, has to be on the iPad)
    if (locked && gTVPanel) XClosePanel(@"the iPad locked");   // (the TV's Spotlight takes the hardware keys while it is open: never at the Lock Screen)
    if (gTVWindow) {
        gTVWindow.hidden = locked;
        XL(@"[ext15] iPad %@ (%@): TV desktop %@", locked ? @"locked" : @"unlocked", why, locked ? @"hidden, the TV mirrors the Lock Screen" : @"shown again");
    }
    XTVRestApply(locked ? @"locked" : @"unlocked");
    XLockRelook();
    if (!locked && gTVWindow) { XDesktopParts(YES, @"the iPad unlocked"); XDesktopArrives(); }
    // (unlocked: a TV mode that changed meanwhile is followed now -- the 1 s watch did not run --, and the windows a rebuild took down while
    //  locked come back; a rebuild puts them back itself)
    if (!locked && gTVWindow && !XTVFollowMode(@"the unlock")) XTVPutBack(@"the unlock");
    if (!locked && gTVOpenAtUnlock.count) {   // (apps first opened on the TV that came back while the iPad was locked: their iPad window now)
        NSArray *list = [gTVOpenAtUnlock copy]; gTVOpenAtUnlock = nil;
        for (NSString *b in list) XTVOpenOnIPad(b, @"the unlock");
    }
    if (!locked) XTVReopenGo();
}
// SpringBoard's own answer: is its UI locked (the Lock Screen up)? *known = NO when it gives none (no lock screen manager, no such method,
// a throw): only then does the state word count (XTVLockedFrom).
static BOOL XTVUILocked(BOOL *known) {
    BOOL ui = NO; *known = NO;
    @try {
        id m = XCall(objc_getClass("SBLockScreenManager"), @"sharedInstance");
        if ([m respondsToSelector:NSSelectorFromString(@"isUILocked")]) { ui = XBool(m, @"isUILocked"); *known = YES; }
    } @catch (NSException *e) { ui = NO; *known = NO; }
    return ui;
}
static int gLockTok;   // (the lock state word's token; 0 until XWatchLock has registered for it)
// An iPad without a passcode is never "locked" for SpringBoard, also behind its Lock Screen (measured on 15.6.1): the TV went on showing the desktop and its
// windows there, 677. The word at 1 and the Cover Sheet down together are that Lock Screen; Notification Center, pulled down in use, has the word at 0.
static BOOL gLockByCover;
MSBD_INTERNAL BOOL MSBDCoreCoverSheetShown(void);
MSBD_INTERNAL void MSBDCoreGateTimer(NSTimer *t);
// What is locked NOW: SpringBoard is asked afresh every time, the state word is read beside it and counts only by XTVLockedFrom's rule.
static BOOL XTVLockedNow(NSString **how) {
    BOOL uiKnown = NO, ui = XTVUILocked(&uiKnown);
    uint64_t st = 0; BOOL known = gLockTok && notify_get_state(gLockTok, &st) == NOTIFY_STATUS_OK;
    gLockByCover = uiKnown && !ui && known && st != 0 && MSBDCoreCoverSheetShown();
    if (gLockByCover) ui = YES;
    if (how) *how = [NSString stringWithFormat:@"SpringBoard says %@, the lock state word %@", !uiKnown ? @"nothing" : ui ? @"locked" : @"unlocked", known ? [NSString stringWithFormat:@"reads %llu", (unsigned long long)st] : @"cannot be read"];
    return XTVLockedFrom(uiKnown, ui, known, st);
}
// A lockstate notice is a moment to look, not the truth (what it carries is the word): SpringBoard is asked again, and the desktop acts on
// a change only.
static void XLockLook(NSString *why) { BOOL locked = XTVLockedNow(NULL); if (locked != gTVLocked) XLockChanged(locked, why); }
// (locked by its Lock Screen alone: that it went is looked for twice a second while the screen is on, should no notice tell of it)
static void XLockRelook(void) {
    static NSTimer *look; [look invalidate]; look = nil;
    if (!gTVLocked || !gLockByCover) return;
    look = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) { if (!gTVLocked || !gLockByCover) [t invalidate]; else XLockLook(@"the Lock Screen"); }];
    MSBDCoreGateTimer(look);
}
static void XWatchLock(void) {
    static int tokBlank = 0; if (gLockTok) return;
    notify_register_dispatch("com.apple.springboard.lockstate", &gLockTok, dispatch_get_main_queue(), ^(int t) { XLockLook(@"lockstate"); });
    notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &tokBlank, dispatch_get_main_queue(), ^(int t) {
        uint64_t st = 0; notify_get_state(t, &st);
        if (gTVBlanked == (st != 0)) return;
        gTVBlanked = st != 0; XLockLook(@"the screen");   // (the Lock Screen is down by now, 677)
        XTVRestApply(gTVBlanked ? @"the iPad's screen went off" : @"the iPad's screen is on again");
    });
    // (the state as it is NOW: the notices only tell of changes)
    NSString *how = nil;
    gTVLocked = XTVLockedNow(&how);
    XLockRelook();   // (started over a Lock Screen without a passcode: no notice tells of its end here either, and the desktop stayed hidden after the swipe up, 681)
    uint64_t bl = 0; if (tokBlank && notify_get_state(tokBlank, &bl) == NOTIFY_STATUS_OK) gTVBlanked = bl != 0;
    XL(@"[ext15] the lock watch starts: locked %d (%@)", gTVLocked, how);
    if (gTVLocked || gTVBlanked) XL(@"[ext15] the desktop starts at rest (locked %d, screen off %d): hidden, no watches", gTVLocked, gTVBlanked);
}
// The TV desktop's background. Settings > Desktop > Desktop Picture when one is set (2 Dec, KT: the TV showed "the regular wallpaper instead of
// the desktop wallpaper"): the same two preference values SpringBoard's Desktop Picture reads (statusbar/DesktopWallpaper.h DMWPReadPath:
// desktopWallpaperPath, and desktopWallpaperDarkPath in the iPad's Dark appearance), only from the same allowed places (common/DesktopWallpaper.h:
// never the Photos library; the "photo" choice is a copy in our preferences folder), the same Fill Screen part. "None": the iPad's Home Screen
// wallpaper, as before. It follows a new choice (the Desktop Picture's change note) and Light / Dark (the 1 s watch) in place: the picture view
// stays, the desktop is not rebuilt.
// The choice, pure (tools/test-ext15r2.sh): the picture to show, or nil for None. A dark picture alone is never shown (as SpringBoard: the dark
// one is read only with a light one), and a path outside the allowed places counts as not set.
static NSString *XTVPickDesktopPicture(NSString *light, NSString *dark, BOOL darkNow, BOOL (^allowed)(NSString *)) {
    if (![light isKindOfClass:[NSString class]] || !light.length || !allowed(light)) return nil;
    if (darkNow && [dark isKindOfClass:[NSString class]] && dark.length && allowed(dark)) return dark;
    return light;
}
static NSString *XTVReadPicturePath(const char *key) {
    CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)@(key), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSString *p = v && CFGetTypeID(v) == CFStringGetTypeID() ? [(__bridge NSString *)v copy] : nil;
    if (v) CFRelease(v);
    return p;
}
// The picture file, decoded no larger than the TV needs (never a whole large file at full size inside SpringBoard): *part = the part of it the TV
// shows, as fractions of the picture (Fill Screen, or iPadOS's own turnable stills' inner rectangle: MSBDWallpaperPart).
// The bitmap kept for the TV's picture, pure (tools/test-ext15r3.sh): the size of the part the TV shows, never larger than the TV's own pixels
// and never more than kXTVWallMaxPixels in all (2560 x 1440 = 14.7 MB at 4 bytes a pixel; a 4K TV's 3840 x 2160 would be 33 MB, and the whole
// uncropped picture at twice the TV's pixels -- what was kept before -- up to 66 MB, held in SpringBoard for as long as the desktop is up).
static const double kXTVWallMaxPixels = 2560.0 * 1440.0;
static CGSize XTVWallOutSize(CGSize shown, CGSize tv) {
    if (!(shown.width >= 1) || !(shown.height >= 1) || !(tv.width >= 1) || !(tv.height >= 1)) return CGSizeZero;
    double k = MIN(1.0, MAX(tv.width / shown.width, tv.height / shown.height));
    double w = shown.width * k, h = shown.height * k;
    if (w * h > kXTVWallMaxPixels) { double d = sqrt(kXTVWallMaxPixels / (w * h)); w *= d; h *= d; }
    return CGSizeMake(MAX(1, floor(w)), MAX(1, floor(h)));
}
static UIImage *XTVDecodePicture(NSString *path, CGSize tvPixels, CGRect *part) {
    if (!(tvPixels.width >= 1) || !(tvPixels.height >= 1)) return nil;   // (no TV size: nothing to decode for)
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
    if (!src) return nil;
    size_t at = CGImageSourceGetPrimaryImageIndex(src);
    NSDictionary *props = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, at, NULL));
    double iw = [props[(id)kCGImagePropertyPixelWidth] doubleValue], ih = [props[(id)kCGImagePropertyPixelHeight] doubleValue];
    int orient = [props[(id)kCGImagePropertyOrientation] intValue];
    if (orient >= 5 && orient <= 8) { double t = iw; iw = ih; ih = t; }
    CGRect shown = MSBDWallpaperPart(path, iw, ih, tvPixels.width, tvPixels.height);
    if (iw <= 0 || ih <= 0 || shown.size.width < 1 || shown.size.height < 1) { CFRelease(src); return nil; }
    CGSize keep = XTVWallOutSize(shown.size, tvPixels);
    if (keep.width < 1 || keep.height < 1) { CFRelease(src); return nil; }
    double k = MIN(1.0, MAX(keep.width / shown.size.width, keep.height / shown.size.height));   // (the file decoded so that the shown part has the kept size)
    double budget = 2.0 * keep.width * keep.height;   // (at most twice the kept pixels decoded, and only until the shown part is cut out below)
    if (iw * k * ih * k > budget) k = sqrt(budget / (iw * ih));
    NSDictionary *opt = @{(id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
                          (id)kCGImageSourceThumbnailMaxPixelSize: @(ceil(MAX(iw, ih) * k)), (id)kCGImageSourceShouldCacheImmediately: @YES};
    CGImageRef img = CGImageSourceCreateThumbnailAtIndex(src, at, (__bridge CFDictionaryRef)opt);
    CFRelease(src);
    if (!img) return nil;
    // Only the part the TV shows is kept, in a bitmap of its own; the decoded whole picture is let go here.
    size_t tw = CGImageGetWidth(img), th = CGImageGetHeight(img);
    CGRect crop = CGRectIntersection(CGRectIntegral(CGRectMake(shown.origin.x / iw * tw, shown.origin.y / ih * th, shown.size.width / iw * tw, shown.size.height / ih * th)), CGRectMake(0, 0, tw, th));
    CGImageRef cut = (!CGRectIsNull(crop) && crop.size.width >= 1 && crop.size.height >= 1) ? CGImageCreateWithImageInRect(img, crop) : NULL, kept = NULL;
    if (cut) {
        size_t ow = (size_t)MAX(1, MIN(keep.width, crop.size.width)), oh = (size_t)MAX(1, MIN(keep.height, crop.size.height));
        CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        CGContextRef ctx = cs ? CGBitmapContextCreate(NULL, ow, oh, 8, 0, cs, (CGBitmapInfo)kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little) : NULL;
        if (ctx) {
            CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
            CGContextDrawImage(ctx, CGRectMake(0, 0, ow, oh), cut);
            kept = CGBitmapContextCreateImage(ctx);
            CGContextRelease(ctx);
        }
        if (cs) CGColorSpaceRelease(cs);
        CGImageRelease(cut);
    }
    UIImage *out = [UIImage imageWithCGImage:kept ?: img];
    if (part) *part = kept ? CGRectMake(0, 0, 1, 1) : CGRectMake(shown.origin.x / iw, shown.origin.y / ih, shown.size.width / iw, shown.size.height / ih);   // (no bitmap of its own: the whole picture, its part shown, as before)
    if (kept) CGImageRelease(kept);
    CGImageRelease(img);
    return out;
}
static UIImage *XTVHomeWallpaper(NSString **from) {   // (the iPad's Home Screen wallpaper: SBFWallpaperView -wallpaperImage, variant 1)
    UIImage *img = nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
#pragma clang diagnostic pop
        if (![NSStringFromClass([w class]) containsString:@"Wallpaper"] || w.screen != [UIScreen mainScreen]) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {   // (the Home Screen's wallpaper: variant 1; 09:29 the first one found was sometimes the Lock Screen's)
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([v isKindOfClass:objc_getClass("SBFWallpaperView")]) {
                long variant = [v respondsToSelector:NSSelectorFromString(@"variant")] ? ((long (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"variant")) : -1;
                UIImage *i = nil; @try { i = XCall(v, @"wallpaperImage"); } @catch (id e) {}
                if ([i isKindOfClass:[UIImage class]] && (!img || variant == 1)) { img = i; *from = [NSString stringWithFormat:@"%@ variant %ld", NSStringFromClass([v class]), variant]; if (variant == 1) break; }
            }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    return [img isKindOfClass:[UIImage class]] ? img : nil;
}
static NSString *gTVWallLight, *gTVWallDark;   // the Desktop Picture's two paths as last read (read at the desktop's start and on the change note)
static BOOL gTVWallDarkNow;
static void XTVWallpaperShowHome(NSString *why) {
    NSString *from = nil; UIImage *img = XTVHomeWallpaper(&from);
    gTVWallKey = @"home";
    gTVWallView.layer.contentsRect = CGRectMake(0, 0, 1, 1);
    gTVWallView.contentMode = UIViewContentModeScaleAspectFill;
    gTVWallView.image = img;
    if (img) XL(@"[ext15] wallpaper: the iPad's (%@, %@) behind the TV desktop (%@)", from, NSStringFromCGSize(img.size), why);
    else XL(@"[ext15] wallpaper: none found, plain background (%@)", why);
}
static void XTVWallpaperApply(NSString *why) {
    if (!gTVRoot) return;
    if (gTVWallView.superview != gTVRoot) {   // (a new desktop: its own picture view, under everything)
        UIImageView *iv = [[UIImageView alloc] initWithFrame:gTVRoot.bounds];
        iv.clipsToBounds = YES; iv.userInteractionEnabled = NO;
        iv.accessibilityIgnoresInvertColors = YES;   // (a picture: not inverted by Smart Invert, as the iPad's own wallpaper)
        [gTVRoot insertSubview:iv atIndex:0];
        gTVWallView = iv; gTVWallKey = nil;
    }
    gTVWallDarkNow = [UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    NSString *want = XTVPickDesktopPicture(gTVWallLight, gTVWallDark, gTVWallDarkNow, ^BOOL(NSString *p) { return MSBDWallpaperPathAllowed(p); });
    NSString *key = want ?: @"home";
    if ([gTVWallKey isEqualToString:key]) return;   // (already shown, or on its way)
    if (!want) { XTVWallpaperShowHome([NSString stringWithFormat:@"Desktop Picture: None; %@", why]); return; }
    gTVWallKey = key;
    UIImageView *iv = gTVWallView; CGSize px = gTVRoot.bounds.size; BOOL isDark = gTVWallDark && [want isEqualToString:gTVWallDark];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CGRect part = CGRectMake(0, 0, 1, 1);
        UIImage *img = XTVDecodePicture(want, px, &part);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (iv != gTVWallView || ![gTVWallKey isEqualToString:key]) return;   // (the desktop or the choice changed meanwhile)
            if (!img) {   // (the file is gone or unreadable: the light one for a dark one, else the Home Screen wallpaper -- never an empty desktop)
                XL(@"[ext15] wallpaper: the Desktop Picture %@ could not be read", XP(want.lastPathComponent));
                if (isDark) { gTVWallDark = nil; gTVWallKey = nil; XTVWallpaperApply(@"its dark version could not be read"); }
                else XTVWallpaperShowHome(@"the Desktop Picture could not be read");
                return;
            }
            iv.contentMode = UIViewContentModeScaleToFill;
            iv.layer.contentsRect = part;
            iv.image = img;
            XL(@"[ext15] wallpaper: the Desktop Picture %@ (%@, %.0f x %.0f px decoded) behind the TV desktop (%@)", XP(want.lastPathComponent), isDark ? @"dark" : @"light", img.size.width * img.scale, img.size.height * img.scale, why);
        });
    });
}
static void XTVWallpaperAppearance(void) {   // (from the 1 s watch while the desktop is up)
    if (!gTVWallView) return;
    BOOL dark = [UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    if (gTVWallDark && dark != gTVWallDarkNow) { XTVWallpaperApply(@"the iPad's appearance changed"); return; }   // (a Desktop Picture with a dark version)
    if (![gTVWallKey isEqualToString:@"home"]) return;   // (one without: nothing follows the appearance)
    // (Desktop Picture None: iPadOS's own wallpaper, which changes with Light / Dark on the iPad -- the TV kept the one it started with. Looked at once
    //  more a second later: iPadOS can put the other picture in after the switch)
    static BOOL again;
    if (dark == gTVWallDarkNow && !again) return;
    again = dark != gTVWallDarkNow; gTVWallDarkNow = dark;
    NSString *from = nil;
    if (XTVHomeWallpaper(&from)) XTVWallpaperShowHome(@"the iPad's appearance changed");   // (none to be found just now: the one shown stays)
}
static void XTVWallpaperRead(void) {
    CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
    gTVWallLight = XTVReadPicturePath(kMSBDWallpaperPathKey);
    gTVWallDark = gTVWallLight ? XTVReadPicturePath(kMSBDWallpaperDarkKey) : nil;
}
static void XTVWallpaper(void) {
    if (!gTVRoot) return;
    static int tok = 0;   // (the Desktop Picture's change note: the TV's picture follows while a desktop is up; registered with the first desktop)
    if (!tok) notify_register_dispatch(kMSBDWallpaperNotify, &tok, dispatch_get_main_queue(), ^(int t) { if (gTVRoot) { XTVWallpaperRead(); gTVWallKey = nil; XTVWallpaperApply(@"Desktop Picture changed"); } });   // (the key forgotten: a new picture saved under the same file name is read again)
    XTVWallpaperRead();
    XTVWallpaperApply(@"desktop start");
}
// Armed: the switch is on (or a test trigger ran), or the desktop / an app of it still exists. StatusBar.x's call sites into this file ask it
// first, so with the switch off since SpringBoard started none of this file's code runs from them, and no hook of this file is installed.
BOOL gMSBExt15Armed = NO;
const MSBDDeskDisplay *gMSBDDeskOn = NULL;       // (DisplayDesk.h: this display, or SceneDesktop.h's on iPadOS 16 to 18)
static const MSBDDeskDisplay kExt15Desk;         // (Ext15OwnWindows.h)
static BOOL XDeskSkipped(void) { static int s = -1; if (s < 0) s = MSBDCoreDeskCrashSkipped(MSBD_DISPDESK_PIECE); return s != 0; }
static void XInstallHooks(void);
static void XExt15Arm(BOOL on) {
    if (on) { static dispatch_once_t once; dispatch_once(&once, ^{ XInstallHooks(); }); }
    gMSBExt15Armed = on || gTVWindow != nil || gTVApps.count > 0;
    gMSBDDeskOn = gMSBExt15Armed && !XDeskSkipped() ? &kExt15Desk : NULL;
}
// The TV desktop needs the Aerial or the Zetsu window engine (Zetsu since 1.9.5.2): an app's iPad window is hidden and brought back as our own minimize
// does it (StatusBar.x MSBExt15StageMinimize, DMStageForBundle), one code for both; nothing of it was ever run with MilkyWay4 or with windowing off.
// With any of those the switch counts as off: nothing of this file is armed, hooked or shown (Settings shows the switch disabled, with a line
// saying so: the engine word below, read by MSBDisplaysController.m). Pure (tools/test-ext15r3.sh).
int MSBExt15EngineState(void);   // (StatusBar.x) 1 = Aerial or Zetsu is the active engine, 0 = another engine or windowing off, 2 = not decided yet
static BOOL XExt15Allowed(BOOL switchOn, int engineState) { return switchOn && engineState == 1; }
static void XPublishEngine(int engineState) {   // (the word Settings reads: 1 = Aerial or Zetsu, 2 = neither, 0 = not known)
    static int tok = 0; if (!tok) notify_register_check(MSBD_EXT15_ENGINE_WORD, &tok);
    uint64_t want = MSBDExt15EngineWord(engineState), cur = 0;
    if (!tok || (notify_get_state(tok, &cur) == NOTIFY_STATUS_OK && cur == want)) return;
    notify_set_state(tok, want); notify_post(MSBD_EXT15_ENGINE_WORD);
}
static void XAutoDesktop(NSString *why) {
    if (!XExternalScreen()) { gTVOrigDesc = nil; gTVLastModeAsk = 0; }
    if (!XExternalScreen()) XResForget(@"no display");
    BOOL switchOn = XExtendPref();
    int engine = MSBExt15EngineState();
    XPublishEngine(engine);
    BOOL pref = XExt15Allowed(switchOn, engine);
    if (engine == 2) {   // (Aerial's crash-loop guard is still deciding -- StatusBar.x gAerialGuardWaiting, at most the first 6 s of a SpringBoard: asked again when it has, also with the switch off so Settings gets the decided word)
        static BOOL waiting; if (!waiting) { waiting = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ waiting = NO; XAutoDesktop(@"the window engine is decided"); }); }
    } else if (switchOn && !pref) {
        static BOOL said; if (!said) { said = YES; XL(@"[ext15] the switch is on, but neither Aerial nor Zetsu is the active window engine: the TV desktop stays off (%@)", why); }
    }
    XExt15Arm(pref);
    if (pref) XWatchDisplayMonitor();   // (before the first desktop: a TV plugged in later is heard from the monitor too)
    BOOL want = pref && XExternalScreen() != nil;
    if (want && !gTVWindow && XScreenDisplayGone(XExternalScreen())) {   // (UIKit still lists the screen of a display that has gone: nothing is built on it)
        XL(@"[ext15] no desktop (%@): UIKit lists a TV screen, but its display is not connected", why);
        return;
    }
    if (want && !gTVWindow) {
        XL(@"[ext15] extended desktop ON (%@)", why);
        if (!gFollowingMode && XApplyResolution() && !gResSameSize) {   // (the same size: the desktop is built at once, the display's picture comes back with it)
            XL(@"[ext15] (the desktop comes up when the chosen resolution has landed)");
            // (a landing that is never announced must not leave the TV without a desktop: asked again once; inside XApplyResolution's 5 s guard
            //  no second mode is asked for, so the desktop then comes up at the TV's mode as it is)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (!gTVWindow) XAutoDesktop(@"no word of the mode landing after 3 s"); });
            return;
        }
        CFTimeInterval t0 = CACurrentMediaTime();
        XWatchLock();   // (before the window exists: a desktop that starts at the Lock Screen is built hidden and with no watches)
        XWindowOn(@"r");
        if (!gTVWindow) return;
        [gTVLabel removeFromSuperview]; gTVLabel = nil; [gTVTimer invalidate]; gTVTimer = nil;   // (the test label/clock and the touch band are for tests only)
        for (UIView *v in [gTVRoot.subviews copy]) if ([v isKindOfClass:[UIControl class]]) [v removeFromSuperview];
        gTVWindow.backgroundColor = [UIColor colorWithRed:0.07 green:0.10 blue:0.18 alpha:1];
        CFTimeInterval tWin = CACurrentMediaTime();
        XTVWallpaper();
        CFTimeInterval tWall = CACurrentMediaTime();
        XTVBar(); XTVDock();
        XRelayoutTVBar();   // (our status bar code dresses the TV bar in its layout pass: now, not ~0.4 s later)
        CFTimeInterval tChrome = CACurrentMediaTime();
        XWatchExternalScenes(YES);
        if (!gTVLocked) XDesktopParts(YES, @"the desktop is up");
        if (!gFollowingMode) XDesktopArrives();
        if (!gFollowingMode) XTVDesktopIsUp();
        // setup timing (owner: "opens immediately"): our part on the main thread, then when the render server has shown our first frame and when
        // our menu bar copy is dressed (the Apple logo label present) -- polled per frame for up to 3 s
        __block int polls = 0; __block BOOL shown = NO; __block void (^poll)(void);
        void (^p)(void) = ^{
            polls++;
            if (!shown && gTVWindow.layer.presentationLayer) shown = YES;
            BOOL dressed = NO;
            NSMutableArray *st = gTVBarBox ? [NSMutableArray arrayWithObject:gTVBarBox] : [NSMutableArray array];
            while (st.count && !dressed) { UIView *v = st.lastObject; [st removeLastObject]; if ([v isKindOfClass:[UILabel class]] && [((UILabel *)v).text isEqualToString:@"\uF8FF"]) dressed = YES; [st addObjectsFromArray:v.subviews]; }
            if (dressed || polls > 180) {
                XL(@"[ext15] setup timing (%@): window %.0f ms, wallpaper %.0f ms, bar+Dock %.0f ms, menu bar dressed at %.0f ms%@", why, 1000 * (tWin - t0), 1000 * (tWall - tWin), 1000 * (tChrome - tWall), 1000 * (CACurrentMediaTime() - t0), dressed ? @"" : @" (NOT dressed after 3 s)");
                poll = nil; return;
            }
            void (^again)(void) = poll;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(16 * NSEC_PER_MSEC)), dispatch_get_main_queue(), again);
        };
        poll = p; dispatch_async(dispatch_get_main_queue(), p);
    } else if (want && gTVWindow) {   // (a settings change while up: apps whose full-screen state no longer matches the option are placed again)
        if (!gFollowingMode && XTVPointsStale()) { dispatch_async(dispatch_get_main_queue(), ^{ XTVFollowMode(@"the desktop size chosen in Settings or the Display menu"); }); return; }
        XTVBarTint(); XTVBarReadAutoHide();
        for (NSString *b in [gTVApps.allKeys copy]) {
            MSBExt15TVApp *a = gTVApps[b];
            // (an app that can be in a window has nothing to do with the option: full screen by its green light it stays so. Every change of any setting comes
            //  here, and it went back into a window, 650)
            if (!MSBExt15NeedsFullScreen(b) || a.fullScreen == XWantsFullScreen(b)) continue;
            XL(@"[ext15] %@: full-screen option changed -> placed again", b);
            if (a.external) {
                @try { ((void (*)(id, SEL))objc_msgSend)(a.presenter, NSSelectorFromString(@"invalidate")); } @catch (id e) {}
                [a.box removeFromSuperview]; [gTVApps removeObjectForKey:b]; XTVAddExternal(b);
            } else { gTVPlacingAgain = YES; @try { XTVBack(b); } @finally { gTVPlacingAgain = NO; } XTVAdd(b, XTVScale()); }
        }
        XTVBetweenHome(@"it could not be placed again on the TV");
    } else if (!want && gTVWindow && !pref) {
        XL(@"[ext15] extended desktop OFF (%@)", why);
        XWatchExternalScenes(NO);
        XAllOff();
        XExt15Arm(NO);
    }
}
// The desktop follows ANY change of the TV's size, ours (the Display menu) or iPadOS's (2 Dec 19:05: an app got its own TV scene, SpringBoard's
// presenter switched the TV from 3840 x 2160 to 1920 x 1080, and the desktop stayed laid out for 3840: its top-left quarter on the TV, no Dock,
// until it was rebuilt by hand). The rule is the sizes themselves, not one notice: the size the desktop was built for against the TV screen's size
// now, asked from the mode-change notice AND from the 1 s watch that runs while a desktop is up (that day the notice did not rebuild it; the log
// line names which of the two saw the change). The rebuild is the one the Display menu's own change always used (everything off, the desktop
// built again, its windows put back); it follows the TV and asks for no mode itself, so it can never fight iPadOS over the mode.
// Pure (tools/test-ext15r2.sh): must a desktop built for `built` be rebuilt for a TV screen of `now`?
static BOOL XTVSizeStale(CGSize built, CGSize now) {
    if (built.width < 1 || built.height < 1 || now.width < 1 || now.height < 1) return NO;   // (no desktop, or no screen size to follow)
    return fabs(built.width - now.width) >= 1 || fabs(built.height - now.height) >= 1;
}
static BOOL XTVFollowMode(NSString *how) {
    UIScreen *ext = XExternalScreen();
    if (!gTVWindow || !gTVRoot || !ext || gFollowingMode) return NO;
    CGSize built = gTVBuiltSize, now = ext.bounds.size;   // (not gTVRoot's bounds: XTVAdd fits the root to the screen without building the bar and Dock again)
    if (!XTVSizeStale(built, now) && !XTVPointsStale() && gTVTurn == XTurnWanted()) return NO;
    XOverviewEnd(@"the desktop is built again", NO);   // (the windows' places are read here)
    // (they come back after the rebuild -- also those an earlier rebuild has not put back yet; an app's own TV scene is found again by the watch)
    NSArray<NSDictionary *> *back = MSBDTVRecordsMerge(gTVComing.count ? gTVComing.allValues : gTVPendingBack, XTVRecords());
    XL(@"[ext15] TV mode changed (seen by %@): the desktop was built for %.0f x %.0f, the TV is %.0f x %.0f now, %.0f points chosen -> rebuilt (windows to put back: %@)", how, built.width, built.height, now.width, now.height, MSBDTVPoints(now.width, XTVPointsChosen()), [[back valueForKey:@"bundle"] componentsJoinedByString:@", "]);
    BOOL hidden = gTVWindow.hidden;   // (hidden while the iPad is locked, XLockChanged: the rebuilt desktop stays hidden until the unlock shows it)
    BOOL there = gOnTV; CGPoint at = CGPointMake(gTVCursorPos.x / MAX(1, gTVRoot.bounds.size.width), gTVCursorPos.y / MAX(1, gTVRoot.bounds.size.height));
    gFollowingMode = YES;
    @try { XAllOff(); XAutoDesktop(@"TV mode changed"); }
    @catch (NSException *e) {   // (a rebuild that throws must leave neither a half-built desktop nor gFollowingMode set: everything off, built once more)
        XL(@"[ext15] the rebuild for the TV's new size threw %@: the desktop is taken down and built once more", e);
        @try { XWindowOff(); XAutoDesktop(@"TV mode changed, second try"); } @catch (NSException *e2) { XL(@"[ext15] the second rebuild threw %@: no TV desktop until the TV is plugged in again", e2); }
    }
    @finally { gFollowingMode = NO; }
    if (hidden && gTVWindow) gTVWindow.hidden = YES;
#if MSBD_TV_ROTATION
    there = there && gTurnTry < 0;   // (answered on the iPad as well)
#endif
    if (there && gResTry < 0 && gTVWindow && !gTVWindow.hidden) {   // (the pointer stays where the person works: a size chosen in the menu there put it on the iPad; a resolution being tried is answered on the iPad)
        XEnterTV(at.x); XCursorMoveTo(CGPointMake(at.x * gTVRoot.bounds.size.width, at.y * gTVRoot.bounds.size.height));
    }
    if (!gTVWindow) { gTVPendingBack = nil; XTVBetweenHome(@"no desktop was built"); return YES; }
    gTVPendingBack = back.count ? back : nil;
    // (0.8 s, as since 58e: the apps' scenes went back to the iPad's display in XAllOff just now, and each must have taken that change before it
    //  is moved to the TV again)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XTVPutBack(@"after the rebuild"); });
    return YES;
}
// The windows a rebuild took down go back on the TV: not while the iPad is locked (their apps stay on the iPad's display behind the Lock
// Screen; XLockChanged calls this at the unlock), not while a rebuild runs, and each only once.
static void XTVPutBack(NSString *why) {
    if (!gTVPendingBack.count || gFollowingMode || !gTVWindow) return;   // (no desktop: they wait for the display)
    if (gTVLocked) { XL(@"[ext15] %lu TV windows wait for the unlock (%@)", (unsigned long)gTVPendingBack.count, why); return; }
    NSArray<NSDictionary *> *list = gTVPendingBack; gTVPendingBack = nil;
    XTVComing(list);
    for (NSDictionary *r in list) {
        NSString *b = r[@"bundle"]; BOOL rebuilt = gTVBetween[b] != nil;
        if (gTVWindow) XTVAdd(b, XTVScale());
        if (!rebuilt && XTVTookItsWindow(b)) MSBExt15IPadHome(b);   // (it was the full-screen app of the iPad)
    }
    XTVSettled(list);
}
// White-flash hunt (29 Sep 16:0x): does SpringBoard's own external-display presenter touch the TV's mode / overscan when the iPad's foreground app
// changes? (A re-applied mode re-syncs the TV = a flash on the TV itself, invisible to a render capture.) Pass-through logging hooks, debug only.
static void (*oEnsureMode)(id, SEL, id, long); static id (*oUpdateTo)(id, SEL, id, id); static void (*oSetCurrentMode)(id, SEL, id); static void (*oUpdHosting)(id, SEL);
static void hEnsureMode(id self, SEL _cmd, id mode, long overscan) {
    XL(@"[flash] presenter _ensureMode:%@ overscanCompensation:%ld (TV mode now %@)", mode, overscan, XCall(XIvar(self, "_caDisplay"), @"currentMode"));
    oEnsureMode(self, _cmd, mode, overscan);
}
static id hUpdateTo(id self, SEL _cmd, id cfg, id app) {
    XL(@"[flash] presenter updateToConfiguration:(%@) withForegroundApp:%@", XShort(cfg, 60), XCall(app, @"bundleIdentifier"));
    return oUpdateTo(self, _cmd, cfg, app);
}
static void hUpdHosting(id self, SEL _cmd) { XL(@"[flash] presenter _updateHostingIfNecessary (presentation scene %@)", XCall(XIvar(self, "_presentationScene"), @"identifier")); oUpdHosting(self, _cmd); }
static void hSetCurrentMode(id self, SEL _cmd, id mode) {
    XL(@"[flash] CADisplay %@ setCurrentMode:%@ (was %@)", XCall(self, @"name"), mode, XCall(self, @"currentMode"));
    oSetCurrentMode(self, _cmd, mode);
}
// Keys for the TV Spotlight: with the focus locked to SpringBoard, hardware keys reach SpringBoard's MAIN scene's key window, never a window in
// the TV's scene (16:22: the field took first responder but typed letters did not arrive). While the panel is open they are taken here, at the
// application level, and applied to its field.
static void XSpotOpenSelected(void); static void XSpotSearch(NSString *q); static void XSpotMove(int d);
static void (*oHandleKey)(id, SEL, id);
static BOOL XPanelKey(id ev) {   // a key while Launchpad or the Downloads panel is open on the TV: Esc closes it, Left / Right turn Launchpad's pages; the rest does nothing (YES: taken)
    SEL kc = NSSelectorFromString(@"_keyCode"), dn = NSSelectorFromString(@"_isKeyDown"), mf = NSSelectorFromString(@"_modifierFlags");
    if (![ev respondsToSelector:kc] || ![ev respondsToSelector:dn]) return NO;
    if ([ev respondsToSelector:mf] && (((long (*)(id, SEL))objc_msgSend)(ev, mf) & (UIKeyModifierCommand | UIKeyModifierControl))) return NO;   // (system shortcuts and the Mac Switcher's keys go on)
    if (!((BOOL (*)(id, SEL))objc_msgSend)(ev, dn)) return YES;
    long code = ((long (*)(id, SEL))objc_msgSend)(ev, kc);
    if (code == 41) { XClosePanel(@"Esc"); return YES; }
    UIScrollView *sv = gTVPanelScroll;
    if ((code == 79 || code == 80) && sv.pagingEnabled && sv.bounds.size.width > 0) {
        NSInteger page = (NSInteger)round(sv.contentOffset.x / sv.bounds.size.width) + (code == 79 ? 1 : -1);
        XLaunchpadGoTo((NSUInteger)MAX(0, page));
    }
    return YES;
}
static void hHandleKey(id self, SEL _cmd, id ev) {
    if (gPanelFocusLock && gTVPanel && !gSpotField && !gTVLocked && XPanelKey(ev)) return;
    if (gTVWindow && !gSpotField && XLayerTakes(XLayerKey, gTVCursorPos, ev)) return;
    if (!gSpotField || !gTVPanel) { oHandleKey(self, _cmd, ev); return; }
    SEL kc = NSSelectorFromString(@"_keyCode"), dn = NSSelectorFromString(@"_isKeyDown"), mi = NSSelectorFromString(@"_modifiedInput"), mf = NSSelectorFromString(@"_modifierFlags");
    if (![ev respondsToSelector:kc] || ![ev respondsToSelector:dn]) { oHandleKey(self, _cmd, ev); return; }
    long code = ((long (*)(id, SEL))objc_msgSend)(ev, kc); BOOL down = ((BOOL (*)(id, SEL))objc_msgSend)(ev, dn);
    long mods = [ev respondsToSelector:mf] ? ((long (*)(id, SEL))objc_msgSend)(ev, mf) : 0;
    if (mods & UIKeyModifierCommand) { oHandleKey(self, _cmd, ev); return; }   // (system shortcuts, e.g. Cmd+Space closes via _toggleSearch)
    if (!down) return;
    NSString *text = gSpotField.text ?: @"";
    if (code == 40 || code == 88) { XSpotOpenSelected(); return; }          // Return / Enter
    if (code == 41) { XClosePanel(@"Esc"); return; }                          // Esc
    if (code == 42) { if (text.length) gSpotField.text = [text substringToIndex:[text rangeOfComposedCharacterSequenceAtIndex:text.length - 1].location]; XSpotSearch(gSpotField.text); return; }   // Delete (a whole character: half an emoji stayed)
    if (code == 81) { XSpotMove(1); return; } if (code == 82) { XSpotMove(-1); return; }   // Down / Up
    if (code == 79 || code == 80) return;
    NSString *in = [ev respondsToSelector:mi] ? ((id (*)(id, SEL))objc_msgSend)(ev, mi) : nil;
    if (in.length && [in characterAtIndex:0] >= 32) { gSpotField.text = [text stringByAppendingString:in]; XSpotSearch(gSpotField.text); }
}
// Banner time on the TV (owner 29 Sep): a TV is watched from further away -- a banner shown on the TV stays 1.5x as long as the iPad's (the system
// schedules it in -[SBNotificationBannerDestination _startDismissTimer] -> _startTimerWithDelay:eventHandler:), and its timer is paused while
// the TV cursor rests on it (restarted when the cursor leaves). The iPad's timing is untouched.
static BOOL gInDismissTimer;
static void (*oStartDismissTimer)(id, SEL); static id (*oStartTimerDelay)(id, SEL, unsigned long long, id);
static BOOL XBannerOnTV(void);
static void hStartDismissTimer(id self, SEL _cmd) { gBannerDestination = self; gInDismissTimer = YES; oStartDismissTimer(self, _cmd); gInDismissTimer = NO; }
static id hStartTimerDelay(id self, SEL _cmd, unsigned long long delay, id handler) {
    if (gInDismissTimer && XBannerOnTV()) {
        unsigned long long longer = delay + delay / 2;   // (1.5x: the iPad's 6 s -> 9 s)
        XL(@"[ext15] banner on the TV: dismiss timer %llu -> %llu", delay, longer);
        delay = longer;
        // Hover pause at the source: invalidating the destination's dismissTimer did not stop it (fired on time, 18:24:44), so the
        // timer's own event handler is wrapped -- if it fires while the TV cursor is on the banner, the dismissal is held back.
        // (SpringBoard crash 29 Sep 22:47:53, objc_storeStrong in this block: the handler's argument is not an object (or absent), and a
        //  wrapper taking an `id` retained whatever was in the register. It is taken and passed on as a raw pointer, never retained.)
        if (handler) {
            void (^orig)(void *) = [handler copy];
            handler = [^(void *arg) {
                if (gBannerHoverPaused && XBannerOnTV()) { gBannerDismissHeld = YES; XL(@"[ext15] banner on the TV: dismissal held (cursor on it)"); return; }
                orig(arg);
            } copy];
        }
    }
    return oStartTimerDelay(self, _cmd, delay, handler);
}
static void (*oToggleSearch)(id, SEL);
static void XToggleSpotlightTV(NSString *why);
static void hToggleSearch(id self, SEL _cmd) {   // Spotlight asked for from the TV (a click on our TV controls, or the pointer is on the TV): the TV's own Spotlight
    if (gTVWindow && !gTVWindow.hidden && (gTVClickRunning || gOnTV)) { XToggleSpotlightTV(gTVClickRunning ? @"TV menu bar" : @"pointer on the TV"); return; }
    oToggleSearch(self, _cmd);
}
static void (*oSendEvent)(id, SEL, UIEvent *);
static void hSendEvent(id self, SEL _cmd, UIEvent *event) {   // scroll events (UIEventTypeScroll = 10) while the TV desktop is armed and the pointer is on the TV
    if (gMSBExt15Armed && event && (long)event.type == 10 && MSBExt15ScrollEvent(event)) return;
    oSendEvent(self, _cmd, event);
}
// ROOT CAUSE of "an app that ended on the TV opens grey until a respring" (item 3, 2 Oct, traced with ext15_schandle_): SpringBoard keeps one
// scene handle per app in the scene manager of the display the handle was made for (the iPad's, "Main"). When the app's scene dies while its
// settings name the TV's display, SpringBoard's coordinator tells the TV display's scene manager -- which has no handle for it -- and the
// iPad's handle keeps the dead scene as if it still existed (schandle: "scene 0x283211a40, FrontBoard's live scene 0x0, valid 0"). Every later
// launch then went to that dead scene (an empty window, its settings re-sent every 0.3 s). Here, after SpringBoard's own handling, any
// display's manager whose handle still holds the destroyed scene is told too (verified by hand first: screpair_<bundle>_1 -> the next
// launch made a new live scene on Main). Red on a TV window also hands the scene back to the iPad before quitting (XTVClose).
static void (*oCoordDidDestroy)(id, SEL, id, id);
static void hCoordDidDestroy(id self, SEL _cmd, id fbManager, id scene) {
    oCoordDidDestroy(self, _cmd, fbManager, scene);
    @try {
        NSDictionary *refs = XIvar(self, "_displayIdentityToReferenceMap");
        if (![refs isKindOfClass:[NSDictionary class]]) return;
        for (id ident in refs.allKeys) {
            id mgr = ((id (*)(id, SEL, id))objc_msgSend)(self, NSSelectorFromString(@"sceneManagerForDisplayIdentity:"), ident);
            BOOL holds = NO;
            static const char *maps[2] = { "_persistentMapSceneIdentityToSceneHandle", "_transientMapSceneIdentityToSceneHandle" };
            for (int mi = 0; mi < 2; mi++) {
                NSMapTable *map = XIvar(mgr, maps[mi]);
                if (![map isKindOfClass:[NSMapTable class]]) continue;
                for (id h in map.objectEnumerator.allObjects) if ([h respondsToSelector:NSSelectorFromString(@"sceneIfExists")] && XCall(h, @"sceneIfExists") == scene) holds = YES;
            }
            if (!holds || ![mgr respondsToSelector:_cmd]) continue;
            ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, _cmd, fbManager, scene);
            XL(@"[ext15] scene %@ died away from its handle's display: %@'s scene manager told as well", XCall(scene, @"identifier"), XShort(ident, 40));
        }
    } @catch (NSException *e) { XL(@"[ext15] dead-scene forward threw %@", e); }
}
static void XInstallHooks(void) {   // (once, the first time the switch is found on -- XExt15Arm; iPadOS 15 only: MSBExt15Init returns first on 16+)
    void (*hook)(Class, SEL, IMP, IMP *) = dlsym(RTLD_DEFAULT, "MSHookMessageEx");
    if (!hook) return;
    Class sb = objc_getClass("SpringBoard");
    if (sb && class_getInstanceMethod(sb, NSSelectorFromString(@"_toggleSearch"))) hook(sb, NSSelectorFromString(@"_toggleSearch"), (IMP)hToggleSearch, (IMP *)&oToggleSearch);
    if (sb && class_getInstanceMethod(sb, NSSelectorFromString(@"handleKeyUIEvent:"))) hook(sb, NSSelectorFromString(@"handleKeyUIEvent:"), (IMP)hHandleKey, (IMP *)&oHandleKey);
    if (sb && class_getInstanceMethod(sb, @selector(sendEvent:))) hook(sb, @selector(sendEvent:), (IMP)hSendEvent, (IMP *)&oSendEvent);
    Class bd = objc_getClass("SBNotificationBannerDestination");
    if (bd && class_getInstanceMethod(bd, NSSelectorFromString(@"_startDismissTimer")) && class_getInstanceMethod(bd, NSSelectorFromString(@"_startTimerWithDelay:eventHandler:"))) {
        hook(bd, NSSelectorFromString(@"_startDismissTimer"), (IMP)hStartDismissTimer, (IMP *)&oStartDismissTimer);
        hook(bd, NSSelectorFromString(@"_startTimerWithDelay:eventHandler:"), (IMP)hStartTimerDelay, (IMP *)&oStartTimerDelay); }
    Class cc = objc_getClass("SBSceneManagerCoordinator"); SEL ds = NSSelectorFromString(@"sceneManager:didDestroyScene:");
    if (cc && class_getInstanceMethod(cc, ds) && !XPrefBool(CFSTR("ext15NoSceneForward"), NO)) hook(cc, ds, (IMP)hCoordDidDestroy, (IMP *)&oCoordDidDestroy);
    Class fp = objc_getClass("FBProcess"); SEL he = NSSelectorFromString(@"hasEntitlement:");
    if (fp && class_getInstanceMethod(fp, he)) hook(fp, he, (IMP)hHasEntitlement, (IMP *)&oHasEntitlement);
    Class mw = objc_getClass("SBMainWorkspace"); SEL ua = NSSelectorFromString(@"_handleUserActionRequest:options:activationSettings:origin:withResult:");
    if (mw && class_getInstanceMethod(mw, ua)) hook(mw, ua, (IMP)hUserAction, (IMP *)&oUserAction);
    // (the white-flash hunt's logging hooks on SBExternalDisplayPresenter / CADisplay -- hEnsureMode, hUpdateTo, hUpdHosting, hSetCurrentMode -- are
    //  probes: only with /tmp/msb-ext15-flashprobes there at that moment)
#if DEBUG
    Class pc = objc_getClass("SBExternalDisplayPresenter"), dc = objc_getClass("CADisplay");
    if (pc && dc && access("/tmp/msb-ext15-flashprobes", F_OK) == 0) {
        hook(pc, NSSelectorFromString(@"_ensureMode:overscanCompensation:"), (IMP)hEnsureMode, (IMP *)&oEnsureMode);
        hook(pc, NSSelectorFromString(@"updateToConfiguration:withForegroundApp:"), (IMP)hUpdateTo, (IMP *)&oUpdateTo);
        hook(pc, NSSelectorFromString(@"_updateHostingIfNecessary"), (IMP)hUpdHosting, (IMP *)&oUpdHosting);
        hook(dc, @selector(setCurrentMode:), (IMP)hSetCurrentMode, (IMP *)&oSetCurrentMode);
    }
#endif
}
// A SpringBoard that ended while the TV desktop was up (a respring, an update, a crash) leaves its words set in notifyd: "the pointer is on
// the TV" would keep the iPad's pointer hidden (MacPointer.x) and "the TV is our desktop" would keep the apps' TV parts on (AppBridge.x).
// Nothing is on the TV when SpringBoard starts, so they go back to 0 there -- only a word that is not 0 is written and announced.
static void XClearStaleWords(void) {
    const char *words[3] = { "com.besiktasliseba.macpointer.tv", "com.besiktasliseba.ext15.desktop", MSBD_CARRY_PLAN };
    const char *notes[3] = { "com.besiktasliseba.macpointer.changed", "com.besiktasliseba.ext15.desktop", MSBD_CARRY_PLAN };
    for (int i = 0; i < 3; i++) {
        int t = 0; uint64_t st = 0;
        if (notify_register_check(words[i], &t) != NOTIFY_STATUS_OK) continue;
        if (notify_get_state(t, &st) == NOTIFY_STATUS_OK && st != 0) { notify_set_state(t, 0); notify_post(notes[i]); XL(@"[ext15] start: %s was still %llu from the SpringBoard before -> 0", words[i], st); }
        notify_cancel(t);
    }
}
// What the desktop holds besides its views, let go with it (XWindowOff: the unplug, the switch off, a rebuild for a new TV mode). Each of these
// used to outlive the desktop: the TV Spotlight's keyboard focus lock (60b B2: unplugged with it open, the keyboard stayed locked to SpringBoard
// until a respring), the cursor's display link (60b B3: made for the old TV screen and only paused, so the next TV's cursor never moved), the
// scroll momentum link, the edge-crossing link, the scroll-end timer, the banner / Control Center holders (sized for the old TV), and a drag or
// an active window that no longer exists.
static void XDesktopStateOff(void) {
    XBannerLeft(@"the desktop goes");
    @try { XDesktopParts(NO, @"the desktop goes"); } @catch (NSException *e) { XL(@"[ext15] a part of the desktop threw %@ on its way out", e); }
    gLayerDrag = NO;
    if (gPanelFocusLock) { id l = gPanelFocusLock; gPanelFocusLock = nil; MSBDFocusUnlock(l); }   // (the desktop goes, and a panel with it)
    @try { XSpotEnd(); } @catch (NSException *e) { gSpotFocusLock = nil; gSpotField = nil; gSpotResults = nil; gSpotItems = nil; XL(@"[ext15] ending the TV Spotlight threw %@", e); }
    [gCurLink invalidate]; gCurLink = nil; gCurCount = 0;
    XDockLinkStop(); gDockWave = (MSBDDockWaveHover){0}; XDockBounceOff();
    [gMoLink invalidate]; gMoLink = nil;
    XArmCancel(nil);
    [gScEndTimer invalidate]; gScEndTimer = nil;
    if (gPSLink) XPtrStatStop();
    [gCSLink invalidate]; gCSLink = nil;
    gBannerHolder = nil; gCCHolder = nil;
    gDragBundle = nil; gMoveBox = nil; gResizeApp = nil; gFileDrag = NO; gSysDrag = NO; gTVActiveBundle = nil; gHoverBundle = nil;
}
// The parts of the desktop with files of their own, written into this unit (they use its state): each takes the pointer and the keys while it has something
// on the display, and lets go of everything when the desktop is no longer in sight.
#include "Ext15Desks.h"
#include "Ext15Overview.h"
#include "Ext15OwnWindows.h"
#include "Ext15Records.h"
static BOOL XLayerTakes(int kind, CGPoint p, id event) {
    if (!gTVRoot || gTVLocked) return NO;
    if (kind != XLayerKey && kind != XLayerDrag && kind != XLayerRelease && MSBExt15MenuOpen()) return NO;   // (an open menu, panel or dialog of ours comes first)
    return XOverviewTakes(kind, p, event) || XOwnWindowsTake(kind, p, event);
}
static void XDesktopParts(BOOL up, NSString *why) {
    XOverviewParts(up, why);
    XDesksParts(up, why);
    XOwnWindowsParts(up, why);
}
void MSBExt15Init(void (^log)(NSString *));
void MSBExt15Init(void (^log)(NSString *)) {
#if DEBUG
    if (!gLog) gLog = log ?: ^(NSString *line) {};   // (first: nothing of this file may run without a log)
#endif
    if (@available(iOS 16.0, *)) return;   // (iPadOS 15 only: on 16-18 nothing of this file is registered, hooked or armed)
    gTVInitAt = CACurrentMediaTime();
    XClearStaleWords();
    [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenDidConnectNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        XAutoDesktop(@"TV plugged in");   // (at once: 29 Sep, owner -- no 1.5 s wait; a mode change later just resizes our window, see XScreenModeChanged)
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenDidDisconnectNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        gTVOrigDesc = nil; gTVLastModeAsk = 0;   // (also when the switch was turned off before unplugging: the next TV has its own first mode and ask)
        if (!XExternalScreen()) XResForget(@"the screen is gone");
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenModeDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        UIScreen *ext = XExternalScreen();
        if (!gTVWindow && n.object == ext) { XAutoDesktop(@"TV mode landed"); return; }
        if (gTVWindow) XModeSay();   // (another rate or range of the same size builds nothing)
        XTVFollowMode(@"the mode-change notice");   // (whichever screen object the notice names: the sizes decide, see XTVFollowMode)
    }];
    int ask = 0;   // (Settings > Displays > Advanced: the same choice as the Display menu's; the display then stands as the extended desktop)
    notify_register_dispatch(MSBD_EXT15_RES_ASK, &ask, dispatch_get_main_queue(), ^(int t) {
        uint64_t w = 0;
        if (notify_get_state(t, &w) != NOTIFY_STATUS_OK) return;
        int what = MSBDExt15AskRead(w, (unsigned long long)time(NULL));
        if (what && MSBExt15DisplayExtended()) {
            if (what == kMSBDExt15ResFull || what == kMSBDExt15Res1080) MSBExt15SetRes1080(what == kMSBDExt15Res1080);
#if MSBD_TV_MODES
            else if (MSBDExt15RateOK(what)) XModeTake(what, -1);
            else if (what == kMSBDExt15HDROff || what == kMSBDExt15HDROn) XModeTake(0, what == kMSBDExt15HDROn);
#endif
#if MSBD_TV_ROTATION
            else if (what >= kMSBDExt15Turn0 && what <= kMSBDExt15Turn270) XTurnTake(MSBDTVTurnOf(what - kMSBDExt15Turn0));
#endif
        }
        if (!XResTrying()) notify_post(MSBD_EXT15_RES_CHANGED);   // (nothing is being tried: the page shows what is)
    });
    int tok = 0;
    notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &tok, dispatch_get_main_queue(), ^(int t) { XAutoDesktop(@"switch changed"); if (gCarryPlanTok) { XCarrySideRead(); XCarrySay(); } });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XAutoDesktop(@"SpringBoard start"); });
}
#if DEBUG   // (the test triggers, ext15_<cmd>: debug builds only -- a release build has no way in from outside SpringBoard)
void MSBExt15Command(NSString *cmd, void (^log)(NSString *));
void MSBExt15Command(NSString *cmd, void (^log)(NSString *)) {
    gLog = log;
    if (@available(iOS 16.0, *)) { XL(@"[ext15] iPadOS 15 only"); return; }
    XExt15Arm(YES);   // (a test trigger: the hooks and the call sites as with the switch on)
    NSArray *q = [cmd componentsSeparatedByString:@"_"];
    NSString *verb = q.firstObject;
    if ([verb isEqualToString:@"state"]) XState();
    else if ([verb isEqualToString:@"svcprobe"]) XSvcProbe();
    else if ([verb isEqualToString:@"cap"]) XCapture(q.count > 1 ? q[1] : @"ext", q.count > 2 ? [q[2] intValue] : 4);
    else if ([verb isEqualToString:@"win"]) { if (q.count > 1 && [q[1] isEqualToString:@"0"]) XWindowOff(); else XWindowOn(q.count > 1 ? q[1] : @"r"); }
    else if ([verb isEqualToString:@"wininfo"]) XWindowInfo();
    else if ([verb isEqualToString:@"frame"]) XSceneFrame(q);
    else if ([verb isEqualToString:@"mode"]) XMode(q);
    else if ([verb isEqualToString:@"demo"] && q.count > 1) XDemo(q[1]);
    else if ([verb isEqualToString:@"tvbar"]) XTVBar();
    else if ([verb isEqualToString:@"tvdock"]) XTVDock();
    else if ([verb isEqualToString:@"tvadd"] && q.count > 1) XTVAddUp(q[1], q.count > 2 ? [q[2] doubleValue] : XTVScale());
    else if ([verb isEqualToString:@"tvback"] && q.count > 1) XTVBack(q[1]);
    else if ([verb isEqualToString:@"scenes"]) {   // scenes[_<text>]: FBSceneManager's scenes (identifier, class, display, foreground) -- read-only
        NSString *want = q.count > 1 ? [[q subarrayWithRange:NSMakeRange(1, q.count - 1)] componentsJoinedByString:@"_"] : @"";
        id mgr = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
        NSArray *all = ((id (*)(id, SEL, id))objc_msgSend)(mgr, NSSelectorFromString(@"scenesPassingTest:"), ^BOOL(id sc) { return YES; });
        NSMutableString *o = [NSMutableString stringWithFormat:@"[ext15] %lu scenes", (unsigned long)all.count];
        for (id sc in all) { NSString *i = [NSString stringWithFormat:@"%@", XCall(sc, @"identifier")];
            if (want.length && ![i.lowercaseString containsString:want.lowercaseString]) continue;
            id st = XCall(sc, @"settings");
            [o appendFormat:@"\n  %@ (%@) fg %d display %@", i, NSStringFromClass([sc class]), XBool(st, @"isForeground"), XShort(XCall(st, @"displayConfiguration"), 60)]; }
        XL(@"%@", o); }
    else if ([verb hasPrefix:@"desk"]) XDesksCommand(q);
    else if ([verb isEqualToString:@"tvlist"]) XL(@"[ext15] on the TV: %@", [gTVApps.allKeys componentsJoinedByString:@", "] ?: @"nothing");
    else if ([verb isEqualToString:@"demotv"] && q.count > 1) XDemoTV(q[1]);
    else if ([verb isEqualToString:@"off"]) XAllOff();
    else if ([verb isEqualToString:@"tvtouch"]) XTVTouch(q);
    else if ([verb isEqualToString:@"apptouch"]) XAppTouch(q);
    else if ([verb isEqualToString:@"hostrot"]) { if (q.count > 2 && [q[1] isEqualToString:@"swap"]) { CGRect b = gHostView.bounds; gHostView.bounds = CGRectMake(0, 0, b.size.height, b.size.width); } gHostView.transform = CGAffineTransformRotate(CGAffineTransformMakeScale(gHostScale, gHostScale), [q.lastObject doubleValue] * M_PI / 180.0); XL(@"[ext15] host view turned %@ deg, frame %@", q.lastObject, NSStringFromCGRect(gHostView.frame)); }
    else if ([verb isEqualToString:@"ptr"]) XPointer(q);
    else if ([verb isEqualToString:@"suppress"]) XSuppress(q.count > 1 ? [q[1] boolValue] : YES, q.count > 2 ? strtoull([q[2] UTF8String], NULL, 10) : 1);
    else if ([verb isEqualToString:@"cursor"]) XCursor(!(q.count > 1 && [q[1] isEqualToString:@"0"]));
    else if ([verb isEqualToString:@"cmove"] && q.count > 2) { XCursorMoveTo(CGPointMake(gTVCursorPos.x + [q[1] doubleValue], gTVCursorPos.y + [q[2] doubleValue])); XL(@"[ext15] cursor at %@", NSStringFromCGPoint(gTVCursorPos)); }
    else if ([verb isEqualToString:@"cto"] && q.count > 2) { XCursorMoveTo(CGPointMake([q[1] doubleValue], [q[2] doubleValue])); XL(@"[ext15] cursor at %@", NSStringFromCGPoint(gTVCursorPos)); }
    else if ([verb isEqualToString:@"cclick"]) XCursorClick();
    else if ([verb isEqualToString:@"apptap"] && q.count > 3) XAppTap(q[1], CGPointMake([q[2] doubleValue], [q[3] doubleValue]), q.count > 4 ? [q[4] intValue] : 1);   // apptap_<bundle>_<x>_<y>[_kind]: scene points
    else if ([verb isEqualToString:@"tvext"] && q.count > 1) XTVAddExternal(q[1]);
    else if ([verb isEqualToString:@"style"] && q.count > 1) XStyle(q);
    else if ([verb isEqualToString:@"auto"]) XAutoDesktop(@"trigger");
    else if ([verb isEqualToString:@"scenedesc"] && q.count > 1) {   // scenedesc_<bundle>: every scene of the app: foreground, deactivation reasons, display, frame (read-only)
        id mgr = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
        NSArray *list = ((id (*)(id, SEL, id))objc_msgSend)(mgr, NSSelectorFromString(@"scenesPassingTest:"), ^BOOL(id sc) { return [XCall(sc, @"identifier") containsString:q[1]]; });
        for (id sc in list) { id st = XCall(sc, @"settings");
            id dr = [st respondsToSelector:NSSelectorFromString(@"deactivationReasons")] ? @(((unsigned long long (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"deactivationReasons"))) : @"-";
            XL(@"[ext15] scenedesc %@: foreground %d deactivationReasons %@ occluded %d display %@ frame %@", XCall(sc, @"identifier"), XBool(st, @"isForeground"), dr, XBool(st, @"isOccluded"), XShort(XCall(st, @"displayConfiguration"), 40), NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(st, NSSelectorFromString(@"frame")))); } }
    else if ([verb isEqualToString:@"winlist"]) {   // winlist: every visible SpringBoard window (class, level, scene iPad/TV, root VC) -- read-only
        NSMutableString *m = [NSMutableString stringWithString:@"[ext15] winlist:"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows) if (!w.hidden && w.alpha > 0.01)
#pragma clang diagnostic pop
            [m appendFormat:@"\n  %@ level %.0f %@ root %@ frame %@", NSStringFromClass([w class]), w.windowLevel, w.screen == [UIScreen mainScreen] ? @"iPad" : @"TV", NSStringFromClass([w.rootViewController class]), NSStringFromCGRect(w.frame)];
        XLINE(m); }
    else if ([verb isEqualToString:@"spottv"]) {   // spottv: EXPERIMENT -- Spotlight's window (SBTransientOverlayWindow) moved into the TV's window scene at 2x
        UIWindow *sw = nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows)
#pragma clang diagnostic pop
            if ([NSStringFromClass([w.rootViewController class]) containsString:@"Spotlight"] && !w.hidden) sw = w;
        if (!sw || !gTVWindow) { XL(@"[ext15] spottv: no Spotlight window (%p) or no TV desktop", sw); return; }
        UIWindowScene *tvScene = gTVWindow.windowScene;
        XL(@"[ext15] spottv: before scene %@ screen %p frame %@", NSStringFromClass([sw.windowScene class]), sw.screen, NSStringFromCGRect(sw.frame));
        @try {
            sw.windowScene = tvScene;
            CGSize tv = gTVWindow.bounds.size;
            sw.bounds = CGRectMake(0, 0, tv.width / 2, tv.height / 2);
            sw.transform = CGAffineTransformMakeScale(2, 2);
            sw.center = CGPointMake(tv.width / 2, tv.height / 2);
        } @catch (NSException *e) { XL(@"[ext15] spottv threw %@", e); return; }
        XL(@"[ext15] spottv: after scene %@ (TV %d) screen %p bounds %@ frame %@ level %.0f", NSStringFromClass([sw.windowScene class]), sw.windowScene == tvScene, sw.screen, NSStringFromCGRect(sw.bounds), NSStringFromCGRect(sw.frame), sw.windowLevel);
    }
    else if ([verb isEqualToString:@"spotprobe"]) {   // spotprobe: every SBTransientOverlayWindow (Spotlight's) -- scene, screen, root, frame (read-only)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *w in [UIApplication sharedApplication].windows)
#pragma clang diagnostic pop
            if ([NSStringFromClass([w class]) containsString:@"TransientOverlay"] || [NSStringFromClass([w.rootViewController class]) containsString:@"Spotlight"])
                XL(@"[ext15] spotprobe %@ %p hidden %d alpha %.2f level %.0f root %@ scene %@ (%@) screen %p frame %@", NSStringFromClass([w class]), w, w.hidden, w.alpha, w.windowLevel, NSStringFromClass([w.rootViewController class]), NSStringFromClass([w.windowScene class]), w.windowScene == gTVWindow.windowScene ? @"TV" : @"iPad", w.screen, NSStringFromCGRect(w.frame));
    }
    else if ([verb isEqualToString:@"cctv"]) {   // cctv_<1|0>: EXPERIMENT -- Control Center presented and its view reparented into a TV holder (2x); 0 = back + dismiss
        static UIView *ccHolder; static __weak UIView *ccHome; static __weak UIView *ccView;
        id cc = XCall(objc_getClass("SBControlCenterController"), @"sharedInstance");
        if (q.count > 1 && [q[1] isEqualToString:@"0"]) {
            UIView *v = ccView, *home = ccHome;
            if (v && home) { [home addSubview:v]; v.frame = home.bounds; }
            [ccHolder removeFromSuperview];
            if ([cc respondsToSelector:NSSelectorFromString(@"dismissAnimated:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, NSSelectorFromString(@"dismissAnimated:"), NO);
            XL(@"[ext15] cctv: back and dismissed"); return;
        }
        if ([cc respondsToSelector:NSSelectorFromString(@"presentAnimated:")]) ((void (*)(id, SEL, BOOL))objc_msgSend)(cc, NSSelectorFromString(@"presentAnimated:"), NO);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIWindow *w = XCall(cc, @"window"); UIView *v = w.rootViewController.view ?: w.subviews.firstObject;
            XL(@"[ext15] cctv: window %@ root %@ view %@ %@", NSStringFromClass([w class]), NSStringFromClass([w.rootViewController class]), NSStringFromClass([v class]), NSStringFromCGRect(v.frame));
            if (!v || !gTVRoot) return;
            CGFloat k = XTVScale(); CGSize R = gTVRoot.bounds.size;
            if (!ccHolder) { ccHolder = [[UIView alloc] initWithFrame:CGRectMake(0, 0, R.width / k, R.height / k)]; ccHolder.transform = CGAffineTransformMakeScale(k, k); ccHolder.center = CGPointMake(R.width / 2, R.height / 2); }
            ccHome = v.superview; ccView = v;
            [gTVRoot addSubview:ccHolder]; [ccHolder addSubview:v]; v.frame = ccHolder.bounds;
            XL(@"[ext15] cctv: Control Center's view in the TV holder %@", NSStringFromCGRect(v.frame));
        });
    }
    else if ([verb isEqualToString:@"applib"]) XToggleAppLibrary();
    else if ([verb isEqualToString:@"bannerprobe"]) {   // bannerprobe: the banner window's view tree (class, frame in the window, transform, hidden/alpha) -- read-only
        UIWindow *bw = gBannerWindow; NSMutableString *m = [NSMutableString stringWithFormat:@"[ext15] bannerprobe %@ scene %@ screen %p bounds %@ transform %@ layer %@:", bw, NSStringFromClass([bw.windowScene class]), bw.screen, NSStringFromCGRect(bw.bounds), NSStringFromCGAffineTransform(bw.transform), NSStringFromCGRect(bw.layer.frame)];
        NSMutableArray *st = bw ? [NSMutableArray arrayWithObject:@[bw, @0]] : [NSMutableArray array];
        while (st.count) { NSArray *e = st.lastObject; [st removeLastObject]; UIView *v = e[0]; int d = [e[1] intValue];
            if (d <= 5) [m appendFormat:@"\n%*s%@ %@ t %@ h%d a%.2f", d * 2, "", NSStringFromClass([v class]), NSStringFromCGRect([v convertRect:v.bounds toView:bw]), NSStringFromCGAffineTransform(v.transform), v.hidden, v.alpha];
            if (d < 5) for (UIView *c in v.subviews.reverseObjectEnumerator) [st addObject:@[c, @(d + 1)]]; }
        XLINE(m); }
    else if ([verb isEqualToString:@"bannertv"] && q.count > 1) XBannerToScene([q[1] boolValue], @"trigger");
    else if ([verb isEqualToString:@"spot"]) XToggleSpotlightTV(@"trigger");
    else if ([verb isEqualToString:@"downloads"]) XToggleDownloads();
    else if ([verb isEqualToString:@"url"] && q.count > 1) { NSString *u = [[q subarrayWithRange:NSMakeRange(1, q.count - 1)] componentsJoinedByString:@"_"];   // url_<url>: open a URL (tests)
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:u] options:@{} completionHandler:^(BOOL ok) { XL(@"[ext15] url %@ opened %d", u, ok); }]; }
    else if ([verb isEqualToString:@"dispwatch"]) {   // dispwatch_<secs>: the TV's CADisplay state polled every 50 ms, every change logged (white-flash hunt, display pipeline)
        id disp = nil; for (id d in XCADisplays()) if (XBool(d, @"isExternal")) { disp = d; break; }
        double secs = q.count > 1 ? [q[1] doubleValue] : 20; __block NSString *last = nil; __block int changes = 0; CFTimeInterval t0 = CACurrentMediaTime();
        XL(@"[ext15] dispwatch %.0f s on %@", secs, XCall(disp, @"name"));
        NSTimer *tm = [NSTimer scheduledTimerWithTimeInterval:0.05 repeats:YES block:^(NSTimer *t) {
            if (CACurrentMediaTime() - t0 > secs) { [t invalidate]; XL(@"[ext15] dispwatch done: %d changes", changes); return; }
            NSMutableString *st = [NSMutableString string];
            for (NSString *k in @[@"currentMode", @"colorMode", @"isCloned", @"highestLocalPreferredFrameRateRequest"]) {
                id v = nil; @try { v = [disp valueForKey:k]; } @catch (id e) {}
                [st appendFormat:@"%@=%@ ", k, v];
            }
            id pres = XIvar(XIvar(XIvar([UIApplication sharedApplication], "_externalDisplayManager"), "_externalDisplayController"), "_presenter");
            [st appendFormat:@"requestedMode=%@", XIvar(pres, "_requestedMode")];
            if (![st isEqualToString:last]) { if (last) changes++; XL(@"[ext15] dispwatch +%.0f ms: %@", 1000 * (CACurrentMediaTime() - t0), st); last = st; }
        }];
        (void)tm; }
    else if ([verb isEqualToString:@"edgeburst"] && q.count > 1) {   // edgeburst_<bundle>_<n>_<ms>: brightness of thin strips inside each edge of that app's TV window + its centre, per frame
        MSBExt15TVApp *a = gTVApps[q[1]]; UIView *pv = XCall(a.presenter, @"presentationView");
        if (!a || !pv) { XL(@"[ext15] edgeburst: %@ is not on the TV", q[1]); return; }
        CGRect c = [pv convertRect:pv.bounds toView:gTVRoot];   // (TV pixels: the root is the 1x 3840x2160 window)
        int n = q.count > 2 ? [q[2] intValue] : 150, ms = q.count > 3 ? [q[3] intValue] : 25;
        id disp = nil; for (id d in XCADisplays()) if (XBool(d, @"isExternal")) { disp = d; break; }
        NSString *name = XCall(disp, @"name");
        void (*render)(mach_port_t, CFStringRef, IOSurfaceRef, int, int) = dlsym(RTLD_DEFAULT, "CARenderServerRenderDisplay");
        IOSurfaceRef (*create)(CFDictionaryRef) = dlsym(RTLD_DEFAULT, "IOSurfaceCreate");
        long w = 3840, h = 2160;
        XL(@"[ext15] edgeburst %@: content %@, %d frames %d ms apart", q[1], NSStringFromCGRect(c), n, ms);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            int bpr = (int)(w * 4); bpr = (bpr + 63) & ~63;
            IOSurfaceRef surf = create((__bridge CFDictionaryRef)@{ @"IOSurfaceWidth": @(w), @"IOSurfaceHeight": @(h), @"IOSurfaceBytesPerElement": @4, @"IOSurfaceBytesPerRow": @(bpr), @"IOSurfaceAllocSize": @(bpr * h), @"IOSurfacePixelFormat": @((unsigned)'BGRA') });
            if (!surf) return;
            NSMutableString *out = [NSMutableString stringWithString:@"[ext15] edgeburst t(ms) top/bottom/left/right/centre:"];
            double t0 = CACurrentMediaTime(); double prev[5] = {-1,-1,-1,-1,-1}; int dips = 0; NSMutableString *dipAt = [NSMutableString string];
            for (int i = 0; i < n; i++) {
                double ts = CACurrentMediaTime();
                render(0, (__bridge CFStringRef)name, surf, 0, 0);
                IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL);
                const uint8_t *px = IOSurfaceGetBaseAddress(surf); size_t row = IOSurfaceGetBytesPerRow(surf);
                double v[5] = {0}; int cnt[5] = {0};
                long x0 = (long)c.origin.x, y0 = (long)c.origin.y, x1 = (long)CGRectGetMaxX(c) - 1, y1 = (long)CGRectGetMaxY(c) - 1;
                for (long x = x0 + 8; x < x1 - 8; x += 12) { for (int dy = 1; dy <= 6; dy += 2) { const uint8_t *p = px + (y0 + dy) * row + x * 4; v[0] += (p[0]+p[1]+p[2]) / 3.0; cnt[0]++;
                    p = px + (y1 - dy) * row + x * 4; v[1] += (p[0]+p[1]+p[2]) / 3.0; cnt[1]++; } }
                for (long y = y0 + 8; y < y1 - 8; y += 12) { for (int dx = 1; dx <= 6; dx += 2) { const uint8_t *p = px + y * row + (x0 + dx) * 4; v[2] += (p[0]+p[1]+p[2]) / 3.0; cnt[2]++;
                    p = px + y * row + (x1 - dx) * 4; v[3] += (p[0]+p[1]+p[2]) / 3.0; cnt[3]++; } }
                for (long y = (y0 + y1) / 2 - 60; y < (y0 + y1) / 2 + 60; y += 12) for (long x = (x0 + x1) / 2 - 60; x < (x0 + x1) / 2 + 60; x += 12) { const uint8_t *p = px + y * row + x * 4; v[4] += (p[0]+p[1]+p[2]) / 3.0; cnt[4]++; }
                IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);
                for (int k = 0; k < 5; k++) v[k] /= MAX(1, cnt[k]);
                BOOL dip = NO; for (int k = 0; k < 4; k++) if (prev[k] >= 0 && prev[k] - v[k] > 20) dip = YES;
                if (dip) { dips++; [dipAt appendFormat:@"%d,", (int)((ts - t0) * 1000)]; }
                for (int k = 0; k < 5; k++) prev[k] = v[k];
                [out appendFormat:@" %d:%.0f/%.0f/%.0f/%.0f/%.0f%@", (int)((ts - t0) * 1000), v[0], v[1], v[2], v[3], v[4], dip ? @"!" : @""];
                double left = ms / 1000.0 - (CACurrentMediaTime() - ts); if (left > 0) usleep((useconds_t)(left * 1e6));
            }
            CFRelease(surf);
            [out appendFormat:@"\n[ext15] edgeburst done: %d frames in %.1f s, edge dips (> 20 darker than the frame before): %d at %@", n, CACurrentMediaTime() - t0, dips, dipAt];
            NSString *line = out; dispatch_async(dispatch_get_main_queue(), ^{ XLINE(line); });
        });
    }
    else if ([verb isEqualToString:@"uiscale"] && q.count > 1) {   // uiscale_<n>: EXPERIMENT -- the TV's current mode re-applied with preferred UI scale n (0 = unset); UIScreen reported after 2 s
        id disp = nil; for (id d in XCADisplays()) if (XBool(d, @"isExternal")) { disp = d; break; }
        id cur = XCall(disp, @"currentMode"); double want = [q[1] doubleValue];
        @try {
            ((void (*)(id, SEL, double))objc_msgSend)(cur, NSSelectorFromString(@"_setPreferredUIScale:"), want);
            ((void (*)(id, SEL, id))objc_msgSend)(disp, @selector(setCurrentMode:), cur);
        } @catch (NSException *e) { XL(@"[ext15] uiscale threw %@", e); return; }
        XL(@"[ext15] uiscale %.1f asked on %@", want, cur);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIScreen *ext = XExternalScreen();
            XL(@"[ext15] uiscale +2 s: TV UIScreen bounds %@ scale %.1f nativeScale %.1f, mode %@ preferredScale %.1f, config %@", NSStringFromCGRect(ext.bounds), ext.scale, ext.nativeScale, XCall(disp, @"currentMode"), ((double (*)(id, SEL))objc_msgSend)(XCall(disp, @"currentMode"), NSSelectorFromString(@"preferredScale")), XShort(XCall(ext, @"displayConfiguration"), 140));
        });
    }
#if MSBD_TV_ROTATION
    else if ([verb isEqualToString:@"turn"] && q.count > 1) { if ([q[1] isEqualToString:@"keep"]) XTurnEnd(YES, @"trigger"); else XTurnTake(MSBDTVTurnOf([q[1] intValue])); }   // (turn_<0-3>, turn_keep)
#endif
    else if ([verb isEqualToString:@"res"] && q.count > 1) MSBExt15SetRes1080([q[1] isEqualToString:@"1080"]);   // res_<1080|4k>
    else if ([verb isEqualToString:@"points"] && q.count > 1) MSBExt15SetDesktopPoints([q[1] intValue]);   // points_<1280|1920|2560>: the Display menu's size rows
    else if ([verb isEqualToString:@"modes2"]) {   // modes2: the TV's modes with preferredScale / isVirtual, with and without virtual modes (read-only; the flag is restored)
        id disp = nil; for (id d in XCADisplays()) if (XBool(d, @"isExternal")) { disp = d; break; }
        BOOL was = XBool(disp, @"allowsVirtualModes");
        for (int pass = 0; pass < 2; pass++) {
            @try { ((void (*)(id, SEL, BOOL))objc_msgSend)(disp, NSSelectorFromString(@"setAllowsVirtualModes:"), pass == 1); } @catch (id e) {}
            NSMutableDictionary *seen = [NSMutableDictionary dictionary];
            for (id m in XCall(disp, @"availableModes")) {
                long w = ((long (*)(id, SEL))objc_msgSend)(m, NSSelectorFromString(@"width")), h = ((long (*)(id, SEL))objc_msgSend)(m, NSSelectorFromString(@"height"));
                double ps = [m respondsToSelector:NSSelectorFromString(@"preferredScale")] ? ((double (*)(id, SEL))objc_msgSend)(m, NSSelectorFromString(@"preferredScale")) : -1;
                BOOL v = XBool(m, @"isVirtual");
                NSString *k = [NSString stringWithFormat:@"%ldx%ld scale %.1f%@", w, h, ps, v ? @" VIRTUAL" : @""];
                seen[k] = @([seen[k] intValue] + 1);
            }
            XL(@"[ext15] modes2 (virtual %d): %lu kinds: %@", pass, (unsigned long)seen.count, [[seen.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" | "]);
        }
        @try { ((void (*)(id, SEL, BOOL))objc_msgSend)(disp, NSSelectorFromString(@"setAllowsVirtualModes:"), was); } @catch (id e) {}
        XL(@"[ext15] modes2: current %@ preferredScale %.1f; allowsVirtualModes restored to %d", XCall(disp, @"currentMode"), ((double (*)(id, SEL))objc_msgSend)(XCall(disp, @"currentMode"), NSSelectorFromString(@"preferredScale")), was);
    }
    else if ([verb isEqualToString:@"launchm"] && q.count > 1) XLaunchMeasure([[q subarrayWithRange:NSMakeRange(1, q.count - 1)] componentsJoinedByString:@"_"]);
    else if ([verb isEqualToString:@"burst"]) XBurst(q.count > 1 ? [q[1] intValue] : 60, q.count > 2 ? [q[2] intValue] : 33);
    else if ([verb isEqualToString:@"curwin"] && q.count > 1) { gCurWindow = [q[1] doubleValue] / 1000; XL(@"[ext15] cursor fit window %.0f ms", 1000 * gCurWindow); }
    else if ([verb isEqualToString:@"resample"]) { gCursorResample = q.count > 1 ? [q[1] boolValue] : YES; XL(@"[ext15] cursor resampling %d", gCursorResample); }
    else if ([verb isEqualToString:@"ibeam"]) { gIBeamOn = q.count > 1 ? [q[1] boolValue] : YES; if (!gIBeamOn) XCursorSetShape(0, 0); XL(@"[ext15] I-beam %d", gIBeamOn); }
    else if ([verb isEqualToString:@"cdbl"]) { int n = q.count > 1 ? MAX(2, MIN(3, [q[1] intValue])) : 2; XCursorClick(); for (int i = 1; i < n; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XCursorClick(); }); }   // cdbl[_3]: a double (triple) click at the TV cursor
    else if ([verb isEqualToString:@"dbegin"]) { gTestDragFrom = gTVCursorPos; XDragBegin(NO); XL(@"[ext15] drag begun at %@ (file drag %d)", NSStringFromCGPoint(gTVCursorPos), gFileDrag); }   // (stepwise drag for tests: dbegin, dmove_<x>_<y>, dend)
    else if ([verb isEqualToString:@"dmove"] && q.count > 2) { XCursorMoveTo(CGPointMake([q[1] doubleValue], [q[2] doubleValue])); CGFloat k = XTVScale(); XDragMove(CGPointMake((gTVCursorPos.x - gTestDragFrom.x) / k, (gTVCursorPos.y - gTestDragFrom.y) / k), NO); }
    else if ([verb isEqualToString:@"dend"] || [verb isEqualToString:@"dcut"]) {   // dcut: the press is cut off (a touch on the iPad, the cable), not let go
        CGFloat k = XTVScale(); gPressCancelled = [verb isEqualToString:@"dcut"];
        XDragMove(CGPointMake((gTVCursorPos.x - gTestDragFrom.x) / k, (gTVCursorPos.y - gTestDragFrom.y) / k), YES); gPressCancelled = NO; }
    else if ([verb isEqualToString:@"carry"]) {   // carry_<0|1>: pointeruid carries the pointer on the display, or the way it went before 1.9.4 (for measuring)
        if (gOnTV) XLeaveTV(0.5);
        gCarryWanted = !(q.count > 1 && [q[1] isEqualToString:@"0"]); gCarryFalls = 0; XCarryShow(); XCarrySay(); XL(@"[ext15] carry wanted %d, carried %d", gCarryWanted, XCarried()); }
    else if ([verb isEqualToString:@"slack"]) { gCarrySlack = q.count > 1 ? [q[1] doubleValue] : 0; XCarrySay(); XL(@"[ext15] the border takes up %.0f points of push", gCarrySlack); }
    else if ([verb isEqualToString:@"dwell"] && q.count > 1) { gEdgeDwell = [q[1] doubleValue] / 1000; XL(@"[ext15] edge dwell %.0f ms", 1000 * gEdgeDwell); }
    else if ([verb isEqualToString:@"edge"] && q.count > 2) { gEdgePush = [q[1] doubleValue]; gEdgeWindow = [q[2] doubleValue] / 1000; XL(@"[ext15] edge resistance: %.0f pt, window %.0f ms", gEdgePush, 1000 * gEdgeWindow); }
    else if ([verb isEqualToString:@"cstat"]) XCStatStart(q.count > 1 ? [q[1] doubleValue] : 3);
    else if ([verb isEqualToString:@"pmseq"] && q.count > 8) {   // pmseq_<dx1>_<dy1>_<n1>_<dx2>_<dy2>_<n2>_<ms>_<sender>: two motions back to back
        double ms = [q[7] doubleValue]; uint64_t snd = strtoull([q[8] UTF8String], NULL, 16); int n1 = [q[3] intValue];
        XPMotion([q[1] doubleValue], [q[2] doubleValue], n1, ms, snd);
        double dx2 = [q[4] doubleValue], dy2 = [q[5] doubleValue]; int n2 = [q[6] intValue];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(n1 * ms * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ XPMotion(dx2, dy2, n2, ms, snd); }); }
    else if ([verb isEqualToString:@"pmotion"] && q.count > 5) XPMotion([q[1] doubleValue], [q[2] doubleValue], [q[3] intValue], [q[4] doubleValue], strtoull([q[5] UTF8String], NULL, 16));
    else if ([verb isEqualToString:@"ptrstat"]) { gPtrStat = q.count > 1 ? [q[1] boolValue] : YES; if (!gPtrStat) XPtrStatStop(); XL(@"[ext15] ptrstat %d", gPtrStat); }
    else if ([verb isEqualToString:@"wallpaper"]) XTVWallpaper();
    else if ([verb isEqualToString:@"cycle"] && q.count > 1) XCycleApp(q[1], @"trigger");
    else if ([verb isEqualToString:@"lock"] && q.count > 1) XLockChanged([q[1] boolValue], @"test trigger");
    else if ([verb isEqualToString:@"replug"]) {   // replug_<seconds>: what an unplug does, and the desktop again after that long (the display itself stays connected)
        double after = q.count > 1 ? [q[1] doubleValue] : 3;
        XTVUnplugged(@"test trigger");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XAutoDesktop(@"test trigger: plugged in again"); }); }
    else if ([verb isEqualToString:@"cscroll"] && q.count > 2) {   // cscroll_<dx>_<dy>: a two-finger trackpad scroll of (dx, dy) iPad points at the TV cursor (the shield's scroll path, for tests)
        CGPoint tr = CGPointMake([q[1] doubleValue], [q[2] doubleValue]);
        if (!gTVScrollOn) { XDragBegin(YES); for (int i = 1; i <= 5; i++) XDragMove(CGPointMake(tr.x * i / 5, tr.y * i / 5), i == 5); }
        else for (int i = 0; i < 10; i++)   // (the scroll-event path: 10 events 16 ms apart, then the gesture ends by itself)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 16 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ XScrollReal(CGPointMake(tr.x / 10, tr.y / 10)); });
        XL(@"[ext15] cscroll %@ sent", NSStringFromCGPoint(tr)); }
    else if ([verb isEqualToString:@"pscroll"] && q.count > 5) XPScroll([q[1] doubleValue], [q[2] doubleValue], [q[3] intValue], [q[4] doubleValue], strtoull([q[5] UTF8String], NULL, 16), q.count > 6 && [q[6] isEqualToString:@"p"]);   // pscroll_<dx>_<dy>_<n>_<ms>_<sender>[_p]
    else if (([verb isEqualToString:@"schandle"] || [verb isEqualToString:@"screpair"]) && q.count > 1) {   // schandle_<bundle>: SpringBoard's scene handles of the app on every display (read-only); screpair_<bundle>_<1|2|3>: tell a handle whose scene is dead that it is gone
        id coord = XCall(objc_getClass("SBSceneManagerCoordinator"), @"sharedInstance"), fb = XCall(objc_getClass("FBSceneManager"), @"sharedInstance");
        NSDictionary *refs = XIvar(coord, "_displayIdentityToReferenceMap");
        int how = q.count > 2 ? [q[2] intValue] : 0; BOOL repair = [verb isEqualToString:@"screpair"];
        for (id ident in refs.allKeys) {
            id mgr = ((id (*)(id, SEL, id))objc_msgSend)(coord, NSSelectorFromString(@"sceneManagerForDisplayIdentity:"), ident);
            for (NSString *mapName in @[@"_persistentMapSceneIdentityToSceneHandle", @"_transientMapSceneIdentityToSceneHandle"]) {
                NSMapTable *map = XIvar(mgr, mapName.UTF8String);
                for (id h in map.objectEnumerator.allObjects) {
                    NSString *sid = XCall(h, @"sceneIdentifier");
                    if (![sid containsString:q[1]]) continue;
                    id sc = XCall(h, @"sceneIfExists");
                    id live = sid ? ((id (*)(id, SEL, id))objc_msgSend)(fb, NSSelectorFromString(@"sceneWithIdentifier:"), sid) : nil;
                    XL(@"[ext15] schandle %@ on %@ (%@): %@ %p, scene %p (FrontBoard's live scene %p, valid %d, display %@)", sid, XShort(ident, 60), [mapName substringFromIndex:1], NSStringFromClass([h class]), h, sc, live, sc ? XBool(sc, @"isValid") : -1, sc ? XShort(XCall(XCall(sc, @"settings"), @"displayConfiguration"), 50) : @"-");
                    if (repair && sc && sc != live) {
                        @try {
                            if (how == 1) ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, NSSelectorFromString(@"sceneManager:didDestroyScene:"), fb, sc);
                            else if (how == 2) ((void (*)(id, SEL, id))objc_msgSend)(h, NSSelectorFromString(@"_didDestroyScene:"), sc);
                            else if (how == 3) ((void (*)(id, SEL, id))objc_msgSend)(h, NSSelectorFromString(@"_noteSceneDestroyed:"), sc);
                            XL(@"[ext15] screpair %d done: scene now %p", how, XCall(h, @"sceneIfExists"));
                        } @catch (NSException *e) { XL(@"[ext15] screpair %d threw %@", how, e); }
                    }
                }
            }
        }
    }
    else if ([verb isEqualToString:@"tvwin"] && q.count > 2) { gTVActiveBundle = q[1]; MSBExt15TVWindowAction(q[2]); }   // tvwin_<bundle>_<fill|center|left|right|top|bottom|zoom|min|ipad>: the TV Window menu on that app
    else if ([verb isEqualToString:@"burstr"] && q.count > 6) XBurstRegion([q[1] intValue], [q[2] intValue], CGRectMake([q[3] doubleValue], [q[4] doubleValue], [q[5] doubleValue], [q[6] doubleValue]));
    else if ([verb isEqualToString:@"tvmomentum"] && q.count > 1) { gTVMomentumOn = ![q[1] isEqualToString:@"0"]; XL(@"[ext15] TV scroll glide %d", gTVMomentumOn); }
    else if ([verb isEqualToString:@"presw"] && q.count > 1) {   // presw_<bundle>[_<secs>]: watch who presents (hosts) the app's scene, every 50 ms; each change logged (read-only)
        NSString *b = q[1]; double secs = q.count > 2 ? [q[2] doubleValue] : 10; __block NSString *last = nil; CFTimeInterval t0 = CACurrentMediaTime();
        NSString *(^sig)(void) = ^NSString *{
            id scene = XSceneQuiet(b); if (!scene) return @"no scene";
            id owner = XIvar(XCall(scene, @"uiPresentationManager"), "_scenePresenterOwner");
            NSMutableString *m = [NSMutableString string];
            id pri = XIvar(owner, "_prioritizedPresenter");
            for (id pr in [(NSOrderedSet *)XIvar(owner, "_activePresentersByPriority") array]) {
                BOOL hosting = [owner respondsToSelector:NSSelectorFromString(@"_isPresenterHosting:")] && ((BOOL (*)(id, SEL, id))objc_msgSend)(owner, NSSelectorFromString(@"_isPresenterHosting:"), pr);
                UIView *pv = XCall(pr, @"presentationView");
                [m appendFormat:@"[%@ prio %@%@%@ view in %@ on %@] ", XCall(pr, @"identifier"), [pr respondsToSelector:NSSelectorFromString(@"priority")] ? XCall(pr, @"priority") : @"?", pr == pri ? @" PRIORITIZED" : @"", hosting ? @" HOSTING" : @"", NSStringFromClass([pv.window class]), pv.window.screen == [UIScreen mainScreen] ? @"iPad" : (pv.window ? @"TV" : @"-")];
            }
            [m appendFormat:@"inactive %lu", (unsigned long)[(NSSet *)XIvar(owner, "_inactivePresentersByPriority") count]];
            return m;
        };
        __block void (^tick)(void);
        void (^tk)(void) = ^{
            NSString *now = sig();
            if (![now isEqualToString:last]) { XL(@"[presw] %@ +%.0f ms: %@", b, (CACurrentMediaTime() - t0) * 1000, now); last = now; }
            if (CACurrentMediaTime() - t0 < secs) { void (^again)(void) = tick; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), again); } else tick = nil;
        };
        tick = tk; tk();
    }
    else if ([verb isEqualToString:@"tvclose"] && q.count > 1) XTVClose(q[1]);   // tvclose_<bundle>: red on its TV window
    else if ([verb isEqualToString:@"tvscroll"] && q.count > 1) { gTVScrollOn = ![q[1] isEqualToString:@"0"]; XL(@"[ext15] TV scroll events -> apps %d", gTVScrollOn); }
    else if ([verb isEqualToString:@"cdrag"] && q.count > 2) {   // cdrag_<dx>_<dy>: a pointer drag of (dx, dy) iPad points from the TV cursor (the shield's drag path, for tests)
        CGPoint tr = CGPointMake([q[1] doubleValue], [q[2] doubleValue]); CGPoint c0 = gTVCursorPos; CGFloat k = XTVScale();
        XDragBegin(NO);
        for (int i = 1; i <= 5; i++) { CGPoint t = CGPointMake(tr.x * i / 5, tr.y * i / 5); XCursorMoveTo(CGPointMake(c0.x + t.x * k, c0.y + t.y * k)); XDragMove(t, i == 5); }
        XL(@"[ext15] cdrag %@ done, cursor %@", NSStringFromCGPoint(tr), NSStringFromCGPoint(gTVCursorPos)); }
    else if ([verb isEqualToString:@"cthrow"] && q.count > 3) {   // cthrow_<dx>_<dy>_<ms>[_<rest ms>]: the same at a hand's speed, let go in mid-move (or after a rest)
        CGPoint tr = CGPointMake([q[1] doubleValue], [q[2] doubleValue]), c0 = gTVCursorPos; CGFloat k = XTVScale(); double t0 = CACurrentMediaTime(), secs = MAX(0.02, [q[3] doubleValue] / 1000), rest = q.count > 4 ? [q[4] doubleValue] / 1000 : 0;
        XDragBegin(NO);
        [NSTimer scheduledTimerWithTimeInterval:0.008 repeats:YES block:^(NSTimer *tm) {
            double f = MIN(1, (CACurrentMediaTime() - t0) / secs); BOOL end = CACurrentMediaTime() - t0 >= secs + rest; CGPoint t = CGPointMake(tr.x * f, tr.y * f);
            if (f < 1 || end) { XCursorMoveTo(CGPointMake(c0.x + t.x * k, c0.y + t.y * k)); if (end) XDragMove(t, YES); else XDragMove(t, NO); }
            if (end) { [tm invalidate]; XL(@"[ext15] cthrow %@ in %.0f ms done", NSStringFromCGPoint(tr), secs * 1000); }
        }]; }
    else if ([verb isEqualToString:@"tvhide"]) { gTVWindow.hidden = !(q.count > 1 && [q[1] isEqualToString:@"0"]); XL(@"[ext15] TV window hidden %d", gTVWindow.hidden); }
    else if ([verb isEqualToString:@"reports"]) { XWatchReports(); XL(@"[ext15] watching app reports"); }
    else if ([verb isEqualToString:@"tvfocus"] && q.count > 1) { XWatchReports(); MSBExt15TVApp *a = gTVApps[q[1]]; XFocusScene(a ? a.scene : XSceneFor(q[1]), @"MSBExt15TVFocus"); }
    else if ([verb isEqualToString:@"boxes"]) { NSMutableString *m = [NSMutableString stringWithString:@"[ext15] TV boxes:"];
        [gTVApps enumerateKeysAndObjectsUsingBlock:^(NSString *k, MSBExt15TVApp *a, BOOL *stop) { UIView *pv = XCall(a.presenter, @"presentationView"); [m appendFormat:@"\n  %@ box %@ content %@ (scene pts %@) presenter hosting %d active %d; presenters %@", k, NSStringFromCGRect(a.box.frame), NSStringFromCGRect([pv convertRect:pv.bounds toView:gTVRoot]), NSStringFromCGRect(pv.bounds), XBool(a.presenter, @"isHosting"), XBool(a.presenter, @"isActive"), XShort(XCall(XCall(a.scene, @"uiPresentationManager"), @"presenters"), 400)]; }];
        [m appendFormat:@"\n  cursor %@ onTV %d", NSStringFromCGPoint(gTVCursorPos), gOnTV]; XLINE(m); }
    else if ([verb isEqualToString:@"gmouse"]) XGlobalMouse(!(q.count > 1 && [q[1] isEqualToString:@"0"]));
    else if ([verb isEqualToString:@"cross"] || [verb isEqualToString:@"ontv"]) {   // manual in/out of the TV (the real way in is the top-edge push)
        if (q.count > 1 && [q[1] isEqualToString:@"0"]) XLeaveTV(q.count > 2 ? [q[2] doubleValue] : 0.5); else XEnterTV(q.count > 2 ? [q[2] doubleValue] : 0.5);
    }
    else if ([verb isEqualToString:@"tvptr"]) XSetPointerOnTV(!(q.count > 1 && [q[1] isEqualToString:@"0"]));   // route 1 alone: MacPointer hide
    else if ([verb isEqualToString:@"hidmon"]) XHidMon(q.count > 1 ? [q[1] intValue] : 1, q.count > 2 ? [q[2] doubleValue] : 8);
    else if ([verb isEqualToString:@"gpos"]) { CGPoint g = XGlobalPointer(); UIScreen *s0 = [UIScreen mainScreen]; XL(@"[ext15] global pointer %@ = interface %@ (onTV %d)", NSStringFromCGPoint(g), NSStringFromCGPoint([s0.fixedCoordinateSpace convertPoint:g toCoordinateSpace:s0.coordinateSpace]), gOnTV); }
    else if ([verb isEqualToString:@"warp"] && q.count > 2) { XWarpGlobal(XInterfaceToGlobal(CGPointMake([q[1] doubleValue], [q[2] doubleValue]))); XL(@"[ext15] warped to interface (%@, %@); now global %@", q[1], q[2], NSStringFromCGPoint(XGlobalPointer())); }
    else if ([verb isEqualToString:@"hostscale"]) { gHostScale = q.count > 1 ? [q[1] doubleValue] : 1; XL(@"[ext15] host scale %.1f", gHostScale); }
    else if ([verb isEqualToString:@"host"]) { if (q.count > 1 && [q[1] isEqualToString:@"0"]) XHostOff(); else if (q.count > 1) XHostOn(q[1], q.count > 2 ? q[2] : @"p", q.count > 3 ? [q[3] integerValue] : 0); }
    else if ([verb isEqualToString:@"tree"]) { NSMutableString *m = [NSMutableString stringWithString:@"[ext15] TV window tree:"]; if (gTVWindow) XViewTree(gTVWindow, 0, m); XLINE(m); }
    else XL(@"[ext15] unknown command %@", cmd);
}
#endif   // DEBUG: the test triggers
#endif
