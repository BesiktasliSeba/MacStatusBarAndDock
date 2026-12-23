// TVDesks.h -- the desktops of an external display on iPadOS 15 (statusbar/Ext15Desks.h): how many it has, which one it shows, where a window's desktop
// is after one was removed, where a sideways swipe ends, and what is stored for each display. A display has desktops of its own, as on a Mac whose
// displays have separate Spaces: the iPad's are never touched. A desktop is its place from the left, 0 first; Desktop 1 always stays.
// Foundation only, so the Mac test (tools/test-ext15desks.sh) runs this very code.
#ifndef MSBD_TV_DESKS_H
#define MSBD_TV_DESKS_H
#import <Foundation/Foundation.h>
#include <math.h>

#define MSBD_TV_DESKS_KEY "ext15Desks"   // (com.besiktasliseba.macstatusbar: { display: { count, now } }; a display with one desktop is not in it)
#define kMSBDTVDesksMax 8                // (as many as the iPad's Mac Switcher has)
#define kMSBDTVDesksDisplays 16          // (that many displays are remembered)

typedef struct { int count, now; } MSBDTVDesks;

static inline int MSBDTVDeskIn(int desk, int count) { return desk < 0 ? 0 : desk >= count ? (count > 0 ? count - 1 : 0) : desk; }
static inline MSBDTVDesks MSBDTVDesksMake(int count, int now) {
    MSBDTVDesks d; d.count = count < 1 ? 1 : count > kMSBDTVDesksMax ? kMSBDTVDesksMax : count; d.now = MSBDTVDeskIn(now, d.count);
    return d;
}
// The desktop beside the one shown (side -1 left, 1 right); -1: none there.
static inline int MSBDTVDeskBeside(MSBDTVDesks d, int side) { int to = d.now + (side < 0 ? -1 : 1); return side && to >= 0 && to < d.count ? to : -1; }
static inline BOOL MSBDTVDeskCanGo(MSBDTVDesks d, int desk) { return desk > 0 && desk < d.count; }   // (it can be removed)
// Where what was on `desk` is once `removed` has gone: its own windows are on the desktop to the left, the ones after it moved up.
static inline int MSBDTVDeskAfter(int desk, int removed) { return desk >= removed && desk > 0 ? desk - 1 : desk; }
static inline MSBDTVDesks MSBDTVDesksWithout(MSBDTVDesks d, int removed) {
    return MSBDTVDeskCanGo(d, removed) ? MSBDTVDesksMake(d.count - 1, MSBDTVDeskAfter(d.now, removed)) : d;
}
// How far the desktops follow the fingers, in widths of a desktop to the right (what is on the right comes when it is above 0). There one to one, up to
// the next desktop; where there is none, and past that one, less and less (UIKit's rubber band), never a quarter of a desktop.
static inline double MSBDTVDeskPull(double way, BOOL left, BOOL right) {
    double a = fabs(way), most = way == 0 || (way < 0 ? left : right) ? 1.0 : 0.0;
    if (!isfinite(way)) return 0.0;
    if (a > most) { double over = a - most; a = most + (1.0 - 1.0 / (over * 0.55 / 0.25 + 1.0)) * 0.25; }
    return way < 0 ? -a : a;
}
// A window moved by its box's transform (the overview, a slide). The box turns about its own middle, which stands at `at`; the window is the part `in` of
// it: all of an app's box, but only a part of the holder of a window of ours, which is as large as the display.
typedef struct { double s, tx, ty; } MSBDTVOnto;
static inline MSBDTVOnto MSBDTVBoxOnto(CGRect in, CGSize box, CGPoint at, CGRect to) {   // (the scale and then the move that put the window on `to`)
    MSBDTVOnto o; o.s = to.size.width / (in.size.width > 1 ? in.size.width : 1);
    o.tx = to.origin.x + to.size.width / 2 - at.x - o.s * (in.origin.x + in.size.width / 2 - box.width / 2);
    o.ty = to.origin.y + to.size.height / 2 - at.y - o.s * (in.origin.y + in.size.height / 2 - box.height / 2);
    return o;
}
static inline CGRect MSBDTVBoxHome(CGRect in, CGSize box, CGPoint at, double k) {   // (where it stands at rest, its box k times its own size)
    return CGRectMake(at.x + k * (in.origin.x - box.width / 2), at.y + k * (in.origin.y - box.height / 2), k * in.size.width, k * in.size.height);
}
// What is stored. Anything that is no entry counts as one desktop.
static inline MSBDTVDesks MSBDTVDesksRead(id stored, NSString *display) {
    id e = [stored isKindOfClass:[NSDictionary class]] && display.length ? stored[display] : nil;
    if (![e isKindOfClass:[NSDictionary class]]) return MSBDTVDesksMake(1, 0);
    id c = e[@"count"], n = e[@"now"];
    return MSBDTVDesksMake([c isKindOfClass:[NSNumber class]] ? [c intValue] : 1, [n isKindOfClass:[NSNumber class]] ? [n intValue] : 0);
}
static inline NSDictionary *MSBDTVDesksStored(id stored, NSString *display, MSBDTVDesks d) {   // (nil: nothing to store for any display)
    NSMutableDictionary *all = [NSMutableDictionary dictionary];
    if ([stored isKindOfClass:[NSDictionary class]]) for (id k in stored) if ([k isKindOfClass:[NSString class]] && [stored[k] isKindOfClass:[NSDictionary class]]) all[k] = stored[k];
    if (display.length) {
        [all removeObjectForKey:display];
        while (d.count > 1 && all.count >= kMSBDTVDesksDisplays) [all removeObjectForKey:[all.allKeys sortedArrayUsingSelector:@selector(compare:)].firstObject];
        if (d.count > 1) all[display] = @{ @"count": @(d.count), @"now": @(d.now) };
    }
    return all.count ? all : nil;
}
#endif
