// test-ext15r9.m -- see test-ext15r9.sh. The iPadOS 15 desktop on an external display: its Dock, its menu bar and its overview. The rules are cut out
// of statusbar/Ext15Desktop.m and statusbar/MSBDMacSwitcher.m (one-r9.inc) and run on the Mac.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
@interface DMMSWTile : NSObject
@property (nonatomic) CGRect sourceRect, layoutRect;
@end
@implementation DMMSWTile
@end
#include "one-r9.inc"

static int fails;
#define CHECK(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails++; } } while (0)

static BOOL Near(double a, double b) { return fabs(a - b) < 0.001; }
// n windows of these sizes at these places: no two overlap (their titles included), all inside the area, each with its own shape, none bigger than it was
static BOOL Arranged(NSArray<NSValue *> *from, CGRect area, double titleH) {
    NSMutableArray<DMMSWTile *> *ts = [NSMutableArray array];
    for (NSValue *v in from) { DMMSWTile *t = [DMMSWTile new]; t.sourceRect = NSRectToCGRect(v.rectValue); [ts addObject:t]; }
    DMMSWArrange(ts, area, titleH);
    for (NSUInteger i = 0; i < ts.count; i++) {
        CGRect a = ts[i].layoutRect, s = ts[i].sourceRect; a.size.height += titleH;
        if (!CGRectContainsRect(CGRectInset(area, -1.5, -1.5), a)) return NO;
        if (ts[i].layoutRect.size.width > s.size.width || fabs(ts[i].layoutRect.size.width / ts[i].layoutRect.size.height - s.size.width / s.size.height) > 0.05) return NO;
        for (NSUInteger j = 0; j < i; j++) { CGRect b = ts[j].layoutRect; b.size.height += titleH; if (CGRectIntersectsRect(CGRectInset(a, 0.5, 0.5), CGRectInset(b, 0.5, 0.5))) return NO; }
    }
    return YES;
}
static NSValue *R(double x, double y, double w, double h) { return [NSValue valueWithRect:NSMakeRect(x, y, w, h)]; }

int main(void) {
    @autoreleasepool {
        // the menu bar and the Dock at their edges: away, brought out now, the cursor from the edge, how far it stays, a menu of it open
        CHECK(!XEdgeBrings(NO, YES, 0, 40, YES), "edge: a bar that is always there is never `brought out'");
        CHECK(XEdgeBrings(YES, NO, 0, 40, NO) && XEdgeBrings(YES, NO, 3, 40, NO), "edge: the cursor at the edge brings it");
        CHECK(!XEdgeBrings(YES, NO, 4, 40, NO), "edge: near the edge is not at it");
        CHECK(XEdgeBrings(YES, YES, 39, 40, NO) && !XEdgeBrings(YES, YES, 41, 40, NO), "edge: it stays while the cursor is on it, and goes after");
        CHECK(XEdgeBrings(YES, YES, 600, 40, YES), "edge: an open menu holds the menu bar");
        CHECK(!XEdgeBrings(YES, NO, 600, 40, YES), "edge: an open menu does not bring one that is away");
        // the status icons, from the clock outward: battery, its percentage, bell, display, airplane
        double n1[5] = { 0, 27, 57, 74, 92 }, f1[5] = { 25, 52, 69, 87, 106 }, m[5]; BOOL w1[5] = { NO, YES, NO, NO, NO };
        XIconSpread(5, n1, f1, w1, 8, m);
        CHECK(Near(m[0], 0) && Near(m[1], 0), "icons: the battery stays, its percentage with it");
        CHECK(Near(m[2], 3) && Near(m[3], 6) && Near(m[4], 9), "icons: each of the others gets the gap ours have");
        CHECK(Near((n1[4] + m[4]) - (f1[3] + m[3]), 8), "icons: the last gap is the same");
        double n2[3] = { 0, 40, 41 }, f2[3] = { 25, 60, 58 }; BOOL w2[3] = { NO, NO, NO };
        XIconSpread(3, n2, f2, w2, 8, m);
        CHECK(Near(m[1], 0) && Near(m[2], 0), "icons: a gap that is wide enough stays, an icon drawn over another moves with it");
        XIconSpread(0, n2, f2, w2, 8, m);
        // whole pixels: a half goes up, so that the time, the date and the percentage end on one line whatever the bar's own place
        CHECK(Near(XWholePixel(16.5), 16) && Near(XWholePixel(16.4999999), 16) && Near(XWholePixel(16.5000001), 16), "pixels: a half goes up, also one a rounding away");
        CHECK(Near(XWholePixel(16.6), 17) && Near(XWholePixel(16.4), 16) && Near(XWholePixel(-0.5), -1) && Near(XWholePixel(7), 7), "pixels: anything else to the nearest");
        // a window that goes to an edge of the desktop, its size gone to whole video pixels
        CGRect desk = CGRectMake(0, 36, 3840, 1980);
        CGPoint e = XEdgeKept(CGRectMake(1924, 36, 1916, 1980), CGSizeMake(1920, 1974), desk, 1.5);
        CHECK(Near(e.x, 1920) && Near(e.y, 36), "edges: the right half ends at the right edge, its top stays");
        e = XEdgeKept(CGRectMake(0, 36, 1914, 1980), CGSizeMake(1920, 1974), desk, 1.5);
        CHECK(Near(e.x, 0) && Near(e.y, 36), "edges: the left half starts at the left edge; the two do not lie over each other");
        e = XEdgeKept(CGRectMake(1924, 1030, 1916, 986), CGSizeMake(1920, 984), desk, 1.5);
        CHECK(Near(e.x, 1920) && Near(e.y, 1032), "edges: the bottom right quarter ends in the corner");
        e = XEdgeKept(CGRectMake(600, 400, 1000, 800), CGSizeMake(1008, 798), desk, 1.5);
        CHECK(Near(e.x, 600) && Near(e.y, 400), "edges: a window anywhere else stays where it was asked to");
        e = XEdgeKept(desk, CGSizeMake(3840, 1974), desk, 1.5);
        CHECK(Near(e.x, 0) && Near(e.y, 36), "edges: Fill starts under the menu bar");
        // Launchpad's and Downloads' keys
        CHECK(XPanelTakesKeys(YES, NO, YES, NO), "panel: open, the pointer on the display: Esc and the arrows are its");
        CHECK(!XPanelTakesKeys(YES, NO, NO, NO) && !XPanelTakesKeys(YES, NO, YES, YES), "panel: not with the pointer on the iPad, not at the Lock Screen");
        CHECK(!XPanelTakesKeys(YES, YES, YES, NO) && !XPanelTakesKeys(NO, NO, YES, NO), "panel: Spotlight has its own way, and nothing open takes nothing");
        // the overview's places on a 2560 x 1440 desktop, in points
        CGRect area = CGRectMake(48, 58, 2464, 1240);
        CHECK(Arranged(@[R(300, 200, 1180, 720)], area, 30), "overview: one window");
        CHECK(Arranged(@[R(300, 200, 1180, 720), R(340, 240, 1180, 720), R(380, 280, 1180, 720)], area, 30), "overview: three windows on one another");
        CHECK(Arranged(@[R(0, 0, 2560, 1440), R(300, 200, 600, 400), R(1500, 700, 400, 700), R(40, 900, 900, 500), R(900, 100, 1180, 720), R(1200, 300, 1000, 600), R(100, 90, 320, 240)], area, 30),
              "overview: a full-screen app and six windows of every shape");
        CHECK(Arranged(@[R(0, 30, 640, 690), R(640, 30, 640, 690)], CGRectMake(48, 58, 1184, 560), 30), "overview: two halves on a 1280 x 720 desktop");
        NSMutableArray *many = [NSMutableArray array]; for (int i = 0; i < 14; i++) [many addObject:R(40 * i, 30 * i, 1180, 720)];
        CHECK(Arranged(many, area, 30), "overview: fourteen windows");
    }
    return fails;
}
