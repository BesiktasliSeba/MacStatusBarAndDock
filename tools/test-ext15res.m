// test-ext15res.m -- see test-ext15res.sh. The iPadOS 15 external desktop's resolution choice (XResPick, cut out of statusbar/Ext15Desktop.m): "full" is
// the TV's own preferred mode, never more; no preferred mode, no switch; "1080" never wider than the preferred mode. Stand-in modes answer
// width, height and description as CADisplayMode does ("<CADisplayMode 1920 x 1080 fmt:YCbCr444_8bit range:limited>").
// Fixtures:
//  - TV1080: the 1080p TV of 2 Dec 18:47 (iPadOS 15.6.1, Apple's USB-C AV adapter): the modes from 1920 x 1080 down as ext15_state logged
//    them, and the 4K mode the old rule asked for (from the same log; the head of the list was not logged); preferred 1920 x 1080 (FrontBoard's
//    display configuration said preferredMode 1920x1080); its format here is iPadOS's own pick at connection.
//  - TV4K: made up after the 29 Sep notes (the TV's own mode was 3840 x 2160 YCbCr 4:2:0 PQ; 1080p modes in other formats), RGB listed first.
//  - TV720: a 1280 x 720 TV that also lists 1920 x 1080 modes. MON1440: a 2560 x 1440 monitor (the old rule had no way back from 1080p there).
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

#include "Ext15Engine.h"
#include "one-res.inc"

@interface TMode : NSObject
@property (nonatomic) long width, height;
@property (nonatomic, copy) NSString *fmt;
@property (nonatomic) double refreshRate;   // (0: not told, as in the cases from before it was read)
@end
@implementation TMode
- (NSString *)description { return [NSString stringWithFormat:@"<CADisplayMode %ld x %ld fmt:%@>", self.width, self.height, self.fmt]; }
@end
static TMode *M(long w, long h, NSString *fmt) { TMode *m = [TMode new]; m.width = w; m.height = h; m.fmt = fmt; return m; }
static TMode *R(long w, long h, double hz, NSString *fmt) { TMode *m = M(w, h, fmt); m.refreshRate = hz; return m; }
@interface TNoSize : NSObject   // (an object without width / height: what a missing selector leaves)
@end
@implementation TNoSize
@end

static int gFails, gChecks;
static void Check(BOOL ok, NSString *what) { gChecks++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static NSString *D(id m) { return m ? [m description] : @"(no switch)"; }
// one case: the pick must be the mode with that description (nil: no switch)
static id Pick(NSArray *modes, id cur, id pref, BOOL want1080, NSString *origDesc, NSString **why) {
    NSString *w = nil; id r = XResPick(modes, cur, pref, want1080, origDesc, &w);
    if (why) *why = w;
    return r;
}
static void Case(NSString *name, NSArray *modes, id cur, id pref, BOOL want1080, NSString *origDesc, NSString *expect) {
    NSString *why = nil; id r = Pick(modes, cur, pref, want1080, origDesc, &why);
    BOOL ok = expect ? (r && [[r description] isEqualToString:expect]) : (r == nil);
    BOOL listed = !r || [modes indexOfObjectIdenticalTo:r] != NSNotFound;
    Check(ok && listed && why.length > 0, [NSString stringWithFormat:@"%@: %@ (%@)%@", name, D(r), why, ok ? @"" : [NSString stringWithFormat:@", want %@", expect ?: @"no switch"]]);
}

int main(void) {
    @autoreleasepool {
        {   // Refresh Rate and High Dynamic Range (1.9.5): among the modes of the size the rules end at
            NSArray *tv = @[ R(3840, 2160, 60, @"YCbCr420_8bit range:limited"), R(3840, 2160, 60, @"YCbCr422_PQ_12bit range:limited"), R(3840, 2160, 60, @"YCbCr420_PQ_10bit range:limited"), R(3840, 2160, 60, @"YCbCr422_Dolby_12bit range:limited"),
                R(3840, 2160, 59.94, @"YCbCr420_8bit range:limited"), R(3840, 2160, 50, @"YCbCr420_8bit range:limited"), R(3840, 2160, 50, @"YCbCr420_PQ_10bit range:limited"), R(3840, 2160, 24, @"RGB_8bit range:full"),
                R(1920, 1080, 60, @"RGB_8bit range:full"), R(1920, 1080, 60, @"YCbCr422_PQ_12bit range:limited"), R(1920, 1080, 120, @"RGB_8bit range:full") ];
            id base = tv[0];
            Check(XModeFor(tv, base, 0, -1, 0) == base && XModeFor(tv, base, 60, 0, 0) == base, @"rate and range: nothing chosen, or what the mode is already: that mode");
            Check(XModeFor(tv, base, 50, -1, 0) == tv[5] && XModeFor(tv, base, 24, 0, 0) == tv[7], @"... 50 and 24 Hertz: that size at that rate, the range as it was");
            Check(XModeFor(tv, base, 60, 1, 0) == tv[2] && XModeFor(tv, base, 50, 1, 0) == tv[6], @"... High Dynamic Range: the HDR mode that needs the least of the cable, not Dolby Vision, at the rate chosen");
            Check(XModeFor(tv, tv[1], 60, 0, 0) == tv[0] && XModeFor(tv, tv[2], 0, 0, 0) == tv[0], @"... High Dynamic Range off: the ordinary mode");
            Check(XModeFor(tv, tv[8], 60, 1, 0) == tv[9] && XModeFor(tv, tv[8], 120, 0, 0) == tv[10], @"... at 1920 x 1080: that size's own");
            Check(XModeFor(tv, base, 24, 1, 0) == tv[7], @"... no HDR mode at 24 Hertz: the rate counts more");
            Check(XModeFor(tv, base, 75, 0, 0) == base && XModeFor(tv, tv[8], 24, 0, 0) == tv[8] && !XModeFor(tv, nil, 60, 1, 0), @"... a rate this size does not have: no change");
            BOOL hdr = NO; NSArray *r = XModeRates(tv, 3840, 2160, &hdr);
            Check([r isEqual:(@[@60, @50, @24])] && hdr, @"the rates listed at 4K: 60, 50, 24, each once, and it can do HDR");
            r = XModeRates(tv, 1280, 720, &hdr); Check(!r.count && !hdr, @"... at a size without modes: none");
            r = XModeRates(@[ M(1920, 1080, @"RGB_8bit range:full") ], 1920, 1080, &hdr); Check(!r.count && !hdr, @"... rates that cannot be read are not listed");
        }
        NSArray *tv1080 = @[ M(3840, 2160, @"YCbCr420_8bit range:limited"),
            M(1920, 1080, @"YCbCr422_PQ_12bit range:limited"), M(1920, 1080, @"YCbCr444_8bit range:limited"), M(1920, 1080, @"RGB_8bit range:limited"), M(1920, 1080, @"RGB_8bit range:full"),
            M(1280, 720, @"YCbCr422_PQ_12bit range:limited"), M(1280, 720, @"YCbCr444_8bit range:limited"), M(1280, 720, @"RGB_8bit range:limited"), M(1280, 720, @"RGB_8bit range:full"),
            M(720, 576, @"RGB_8bit range:full"), M(720, 480, @"RGB_8bit range:full"), M(640, 480, @"RGB_8bit range:full") ];
        id p1080 = M(1920, 1080, @"YCbCr444_8bit range:limited"), at1080 = tv1080[2], at4kBug = tv1080[0], at720 = tv1080[6];
        NSString *own1080 = [p1080 description];

        NSArray *tv4k = @[ M(3840, 2160, @"RGB_8bit range:full"), M(3840, 2160, @"YCbCr420_PQ_10bit range:limited"), M(3840, 2160, @"YCbCr420_8bit range:limited"),
            M(1920, 1080, @"YCbCr422_PQ_12bit range:limited"), M(1920, 1080, @"YCbCr444_8bit range:limited"), M(1920, 1080, @"RGB_8bit range:limited"), M(1920, 1080, @"RGB_8bit range:full"),
            M(1280, 720, @"RGB_8bit range:full") ];
        id p4k = M(3840, 2160, @"YCbCr420_PQ_10bit range:limited"), own4k = tv4k[1], rgb4k = tv4k[0], at1080on4k = tv4k[4];

        NSArray *tv720 = @[ M(1920, 1080, @"YCbCr444_8bit range:limited"), M(1920, 1080, @"RGB_8bit range:full"), M(1280, 720, @"RGB_8bit range:full"), M(640, 480, @"RGB_8bit range:full") ];
        id p720 = M(1280, 720, @"RGB_8bit range:full");

        NSArray *mon = @[ M(2560, 1440, @"RGB_8bit range:limited"), M(2560, 1440, @"RGB_8bit range:full"), M(1920, 1080, @"RGB_8bit range:full"), M(1920, 1080, @"YCbCr444_8bit range:limited"), M(1280, 720, @"RGB_8bit range:full") ];
        id pMon = M(2560, 1440, @"RGB_8bit range:full");

        printf("-- the brief's four cases\n");
        Case(@"C1 1080p TV with 4K modes listed, full", tv1080, at1080, p1080, NO, nil, nil);
        Case(@"C2 4K TV back from 1080p, full: the SDR twin of iPadOS's own HDR mode, 4:2:0 as that one", tv4k, at1080on4k, p4k, NO, nil, @"<CADisplayMode 3840 x 2160 fmt:YCbCr420_8bit range:limited>");
        Case(@"C2b the same with its own mode not listed as such: the 4K 4:2:0 mode, which every link carries", tv4k, at1080on4k, M(3840, 2160, @"YCbCr422_PQ_12bit range:limited"), NO, nil, @"<CADisplayMode 3840 x 2160 fmt:YCbCr420_8bit range:limited>");
        NSArray *no420 = @[ M(3840, 2160, @"RGB_8bit range:full"), M(3840, 2160, @"YCbCr444_8bit range:limited"), M(3840, 2160, @"YCbCr422_PQ_12bit range:limited"), M(1920, 1080, @"YCbCr444_8bit range:limited") ];
        Case(@"C2c a 4K TV that lists no 4:2:0, own mode 4:2:2 PQ 12-bit (24 bits a point): the 4:4:4 8-bit one (24 bits too), in its range", no420, no420[3], M(3840, 2160, @"YCbCr422_PQ_12bit range:limited"), NO, nil, @"<CADisplayMode 3840 x 2160 fmt:YCbCr444_8bit range:limited>");
        NSArray *only422 = @[ M(3840, 2160, @"RGB_8bit range:full"), M(3840, 2160, @"YCbCr444_8bit range:limited"), M(3840, 2160, @"YCbCr422_PQ_10bit range:limited"), M(1920, 1080, @"YCbCr444_8bit range:limited") ];
        Case(@"C2d the same with 4:2:2 PQ 10-bit (20 bits): the 4:4:4 modes need more of the link, so its own mode as it is, HDR or not", only422, only422[3], only422[2], NO, nil, [only422[2] description]);
        Case(@"C3 4K TV, 1080p chosen: 1920 x 1080", tv4k, rgb4k, p4k, YES, nil, @"<CADisplayMode 1920 x 1080 fmt:RGB_8bit range:limited>");
        Case(@"C4 1080p TV, no preferred mode, full", tv1080, at1080, nil, NO, nil, nil);

        printf("-- the 1080p TV\n");
        Case(@"T1 at 1920 x 1080, 1080p chosen", tv1080, at1080, p1080, YES, nil, nil);
        Case(@"T2 preferred mode reads 0 wide, full", tv1080, at1080, M(0, 0, @""), NO, nil, nil);
        Case(@"T3 preferred mode answers no width (missing selector), full", tv1080, at1080, [TNoSize new], NO, nil, nil);
        Case(@"T4 at 1280 x 720, no preferred mode, full: never up", tv1080, at720, nil, NO, nil, nil);
        Case(@"T5 at 1280 x 720, no preferred mode, 1080p: never wider than now", tv1080, at720, nil, YES, nil, nil);
        Case(@"T6 left at 3840 (the old rule's push), full: back to its own preferred mode", tv1080, at4kBug, p1080, NO, nil, own1080);
        Case(@"T7 left at 3840, 1080p: the preferred mode, not the first listed (HDR PQ 12-bit)", tv1080, at4kBug, p1080, YES, nil, own1080);
        Case(@"T8 at 1280 x 720, full: up to its preferred 1920 x 1080", tv1080, at720, p1080, NO, nil, own1080);
        Case(@"T9 left at 3840, full, the first-seen mode known: that one", tv1080, at4kBug, p1080, NO, @"<CADisplayMode 1920 x 1080 fmt:RGB_8bit range:full>", @"<CADisplayMode 1920 x 1080 fmt:RGB_8bit range:full>");

        printf("-- the 4K TV (as before the fix)\n");
        Case(@"K1 at its own 4K mode, HDR, full: its SDR twin", tv4k, own4k, p4k, NO, nil, [tv4k[2] description]);
        Case(@"K1b at that twin: no switch", tv4k, tv4k[2], p4k, NO, nil, nil);
        Case(@"K2 back from 1080p, full, the first-seen 4K mode known: that one's SDR twin", tv4k, at1080on4k, p4k, NO, [own4k description], [tv4k[2] description]);
        Case(@"K2b the first-seen 4K mode an SDR one: exactly that one", tv4k, at1080on4k, p4k, NO, [rgb4k description], [rgb4k description]);
        // (58f, 60b S8: the first 1920 x 1080 mode listed is an HDR one (PQ) -- never asked for while the TV lists an SDR mode of that size)
        Case(@"K3 at 4K (4:2:0 PQ), 1080p: no 1080p mode in that format, the first SDR 1920 x 1080 mode (never the PQ one listed first)", tv4k, own4k, p4k, YES, nil, @"<CADisplayMode 1920 x 1080 fmt:YCbCr444_8bit range:limited>");
        Case(@"K4 at 1920 x 1080, 1080p", tv4k, at1080on4k, p4k, YES, nil, nil);
        Case(@"K5 no preferred mode, at 1920 x 1080, full: no switch up", tv4k, at1080on4k, nil, NO, nil, nil);
        Case(@"K6 no preferred mode, at 4K, 1080p: down to 1920 x 1080 is allowed", tv4k, rgb4k, nil, YES, nil, @"<CADisplayMode 1920 x 1080 fmt:RGB_8bit range:limited>");

        printf("-- other TVs\n");
        Case(@"S1 720p TV listing 1080p modes, 1080p: never wider than its preferred mode", tv720, tv720[2], p720, YES, nil, nil);
        Case(@"S2 720p TV, full", tv720, tv720[2], p720, NO, nil, nil);
        Case(@"S3 720p TV left at 1920, full: back to 1280 x 720", tv720, tv720[0], p720, NO, nil, [p720 description]);
        Case(@"S4 1440p monitor back from 1080p, full: its preferred 2560 x 1440 (the old rule found no 3840 mode)", mon, mon[2], pMon, NO, nil, [pMon description]);
        Case(@"S5 1440p monitor, 1080p: 1920 x 1080 in the current format", mon, mon[1], pMon, YES, nil, @"<CADisplayMode 1920 x 1080 fmt:RGB_8bit range:full>");
        Case(@"S6 preferred size not listed, full: no switch", @[ M(1920, 1080, @"RGB_8bit range:full") ], M(1280, 720, @"RGB_8bit range:full"), M(2560, 1440, @"RGB_8bit range:full"), NO, nil, nil);
        NSArray *odd = @[ M(3840, 2160, @"YCbCr420_8bit range:limited"), M(1920, 1080, @"YCbCr422_PQ_12bit range:limited"), M(1920, 1080, @"RGB_8bit range:limited"), M(1920, 1080, @"YCbCr420_8bit range:limited") ];
        Case(@"S7 preferred mode not listed as such, full from 3840: a mode in its format (RGB), not the first (HDR PQ)", odd, odd[0], M(1920, 1080, @"RGB_8bit range:full"), NO, nil, @"<CADisplayMode 1920 x 1080 fmt:RGB_8bit range:limited>");
        Case(@"S8 neither the preferred mode nor its format listed, full from 3840: the first SDR 1920 x 1080 mode that is not 4:2:0 (58f: not the PQ one listed first; 4:2:0 only at 4K)", odd, odd[0], M(1920, 1080, @"YCbCr444_8bit range:limited"), NO, nil, @"<CADisplayMode 1920 x 1080 fmt:RGB_8bit range:limited>");
        NSArray *sdrFirst = @[ M(3840, 2160, @"YCbCr420_8bit range:limited"), M(1920, 1080, @"YCbCr444_8bit range:limited"), M(1920, 1080, @"RGB_8bit range:limited") ];
        Case(@"S9 preferred mode not listed as such, an SDR mode of another format listed first: still a mode in the preferred mode's format", sdrFirst, sdrFirst[0], M(1920, 1080, @"RGB_8bit range:full"), NO, nil, @"<CADisplayMode 1920 x 1080 fmt:RGB_8bit range:limited>");

        printf("-- a 4K TV that gets 30 Hz at most, and nothing chosen yet\n");
        NSArray *slow = @[ R(3840, 2160, 29.97, @"RGB_8bit range:limited"), R(3840, 2160, 60, @"YCbCr422_8bit range:limited"), R(1920, 1080, 60, @"RGB_PQ_10bit range:limited"),
            R(1920, 1080, 23.98, @"RGB_8bit range:limited"), R(1920, 1080, 59.94, @"RGB_8bit range:limited"), R(1680, 1050, 60, @"RGB_8bit range:full"), R(1280, 720, 60, @"RGB_8bit range:full") ];
        id small = slow[5], hd60 = slow[4];
        Check(XResPreferred(slow, small) == hd60, @"Q1 iPadOS took 1680 x 1050: 1920 x 1080 at 60 Hz, SDR, counts as the preferred mode");
        Case(@"Q2 ... full asks for it", slow, small, XResPreferred(slow, small), NO, nil, [hd60 description]);
        Case(@"Q3 ... 1080p too", slow, small, XResPreferred(slow, small), YES, nil, [hd60 description]);
        id big = R(2560, 1440, 60, @"RGB_PQ_10bit range:limited");
        Check(XResPreferred([slow arrayByAddingObject:big], big) == big, @"Q4 the same TV with 2560 x 1440: iPadOS's pick stays");
        NSArray *hd720 = @[ R(3840, 2160, 60, @"YCbCr422_8bit range:limited"), R(1920, 1080, 60, @"RGB_8bit range:limited"), R(1280, 720, 60, @"RGB_8bit range:full") ];
        Check(XResPreferred(hd720, hd720[2]) == hd720[2], @"Q5 a 720p TV for which iPadOS makes up 60 Hz modes: its own mode stays");
        Check(XResPreferred(slow, nil) == nil && XResPreferred(nil, small) == small, @"Q6 no preferred mode, no list: as it is");
        Check(XResFirst(slow, small, [small description]) == nil && XResFirst(slow, small, nil) == nil, @"Q7 nothing chosen, at the first mode: no switch");
        Check(XResFirst(slow, hd60, [small description]) == small, @"Q8 nothing chosen, a try not kept: back to the first mode");
        Check(XResFirst(slow, hd60, @"<CADisplayMode 5 x 5 fmt:none>") == nil, @"Q9 the first mode is no longer listed: no switch");

        printf("-- the TV of 22 Dec (iPadOS 15.6.1, 3840 x 2160 at 60 Hz, HDR): its own list at that size, a slower mode of the same name first\n");
        id slow444 = R(3840, 2160, 23.98, @"YCbCr444_8bit range:limited"), pq = R(3840, 2160, 60, @"YCbCr422_PQ_12bit range:limited"), s444 = R(3840, 2160, 60, @"YCbCr444_8bit range:limited"), s422 = R(3840, 2160, 60, @"YCbCr422_8bit range:limited");
        id pqSlow = R(3840, 2160, 23.98, @"YCbCr422_PQ_12bit range:limited"), hd = R(1920, 1080, 60, @"YCbCr444_8bit range:limited"), hdPQ = R(1920, 1080, 60, @"YCbCr422_PQ_12bit range:limited");
        NSArray *dec = @[ slow444, pqSlow, pq, s444, s422, R(3840, 2160, 60, @"RGB_8bit range:limited"), R(3840, 2160, 60, @"RGB_8bit range:full"), hdPQ, hd ];
        Check(XResSDRTwin(dec, pq) == s444, @"D1 the SDR twin: 4:4:4 at 60 Hz, as many bits a point as the HDR mode");
        Check(XResSDRTwin(@[ pq, s422 ], pq) == s422 && XResSDRTwin(@[ pq, slow444 ], pq) == nil && XResSDRTwin(@[ pq, hd ], pq) == nil, @"D2 only 4:2:2 listed: that one; only another rate or size: none");
        Check(XResSDRTwin(dec, s444) == nil && XResSDRTwin(dec, nil) == nil && XResSDRTwin(nil, pq) == nil, @"D3 an SDR mode has no twin, nor has no mode or no list");
        Check(XResSDRTwin(@[ pq, R(3840, 2160, 60, @"odd") ], pq) == nil && XResSDRTwin(dec, R(3840, 2160, 60, @"PQ")) == nil, @"D4 a name that cannot be read: none");
        Check([XResHome(dec, pq, [pq description]) isEqualToString:[s444 description]] && [XResHome(dec, hd, [pq description]) isEqualToString:[s444 description]] && [XResHome(dec, s444, [s444 description]) isEqualToString:[s444 description]], @"D5 nothing chosen: at home in the SDR twin of an HDR mode, else in the mode it came with");
        Check(XResFirst(dec, pq, XResHome(dec, pq, [pq description])) == s444 && XResFirst(dec, s444, XResHome(dec, s444, [pq description])) == nil, @"D6 ... asked for once, at the present rate; then no switch");
        Check(XResFirst(dec, hd, [pq description]) == pq, @"D7 back to the first mode: the one at the present rate, not a 24 Hz one of the same name");
        Case(@"D8 Sharpest while the HDR mode is on", dec, pq, pq, NO, [pq description], [s444 description]);
        Case(@"D9 1080p while a 1080p HDR mode is on", dec, hdPQ, pq, YES, nil, [hd description]);
        Case(@"D10 1080p while the SDR one is on: no switch", dec, hd, pq, YES, nil, nil);
        Check(XModeBits([pq description]) == 24 && XModeBits([s444 description]) == 24 && XModeBits([s422 description]) == 16 && XModeBits(@"fmt:YCbCr420_PQ_10bit range:limited") == 15 && XModeBits(@"fmt:RGB_PQ_10bit") == 30 && XModeBits(@"nothing") == 0, @"D11 bits for one point");

        printf("-- never wider than the preferred mode (every mode as the current one, both choices, every TV)\n");
        int wider = 0, tried = 0;
        for (NSArray *tv in @[ tv1080, tv4k, tv720, mon ]) {
            id pref = tv == tv1080 ? p1080 : tv == tv4k ? p4k : tv == tv720 ? p720 : pMon;
            for (id cur in tv) for (int w1080 = 0; w1080 < 2; w1080++) for (int o = 0; o < 2; o++) {
                id r = Pick(tv, cur, pref, w1080, o ? [tv.firstObject description] : nil, NULL); tried++;
                if (r && [(TMode *)r width] > [(TMode *)pref width]) { wider++; printf("  wider: %s -> %s\n", [cur description].UTF8String, [r description].UTF8String); }
            }
            for (id cur in tv) { id r = Pick(tv, cur, nil, NO, nil, NULL); tried++; if (r) { wider++; printf("  full without a preferred mode switched: %s\n", [r description].UTF8String); } }
        }
        Check(wider == 0, [NSString stringWithFormat:@"N1 %d picks, none wider than the TV's preferred mode, none for full without one", tried]);
    }
    printf("test-ext15res: %d checks, %d failed\n", gChecks, gFails);
    return gFails ? 1 : 0;
}
