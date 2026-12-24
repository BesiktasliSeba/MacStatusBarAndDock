// test-ext15mode.m: which mode an external display ends in on iPadOS 15 (statusbar/Ext15Desktop.m, the real functions, cut out by test-ext15mode.sh) on a
// made-up display: a mode change lands at once, the description has no rate, as iPadOS 15.6.1's. What is stored outlives a new start of SpringBoard.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#include <math.h>
#include "Ext15Engine.h"
#include "TVDesktopScale.h"
#define XL(...) do { if (getenv("MODE_LOG")) printf("      log: %s\n", [NSString stringWithFormat:__VA_ARGS__].UTF8String); } while (0)
static double gNow = 1000;
#define CACurrentMediaTime() gNow
typedef double CFTimeInterval;
static NSMutableArray *gQueue;
static void Later(double s, void (^b)(void)) { [gQueue addObject:@[[b copy], @(gNow + s)]]; }
#define dispatch_after(when, queue, ...) Later(1, __VA_ARGS__)
@interface TMode : NSObject
@property (nonatomic) long width, height; @property (nonatomic, copy) NSString *fmt; @property (nonatomic) double refreshRate;
@end
@implementation TMode
- (NSString *)description { return [NSString stringWithFormat:@"<CADisplayMode %ld x %ld fmt:%@>", self.width, self.height, self.fmt]; }
@end
static TMode *R(long w, long h, double hz, NSString *f) { TMode *m = [TMode new]; m.width = w; m.height = h; m.refreshRate = hz; m.fmt = [f hasPrefix:@"RGB"] ? [f stringByAppendingString:@" range:full"] : [f stringByAppendingString:@" range:limited"]; return m; }
@interface TDisp : NSObject
@property (nonatomic, strong) TMode *currentMode, *preferredMode; @property (nonatomic, copy) NSArray *availableModes, *supportedHDRModes; @property (nonatomic) BOOL isExternal;
@end
@implementation TDisp { TMode *_now; }
- (TMode *)currentMode { return _now; }
- (void)setCurrentMode:(TMode *)m { extern int gAsked; _now = m; gAsked++; }
@end
int gAsked;   // (how often a mode was asked for)
static TDisp *gTV; static NSString *gKey;
static id XCall(id o, NSString *s) { SEL q = NSSelectorFromString(s); return [o respondsToSelector:q] ? ((id (*)(id, SEL))objc_msgSend)(o, q) : nil; }
static BOOL XBool(id o, NSString *s) { return [o isKindOfClass:[TDisp class]]; }
static NSArray *XCADisplays(void) { return gTV ? @[gTV] : @[]; }
static BOOL XResNoModes(void) { return NO; }
static void XResSayReplug(void) {}
static void XResHide(void) {}
static void XResShow(int left) {}
static int gSaid;
#define notify_post(n) (gSaid++)
static NSMutableDictionary *gPrefs;   // the tweak's domain
#define CFPreferencesSetValue(k, v, ...) ({ id v_ = (__bridge id)(v); if (v_) gPrefs[(__bridge NSString *)(k)] = v_; else [gPrefs removeObjectForKey:(__bridge NSString *)(k)]; })
#define CFPreferencesCopyValue(k, ...) ((__bridge_retained CFPropertyListRef)gPrefs[(__bridge NSString *)(k)])
#define CFPreferencesSynchronize(...) ((void)0)
static NSDictionary *XTVPrefDict(CFStringRef k) { id v = gPrefs[(__bridge NSString *)k]; return [v isKindOfClass:[NSDictionary class]] ? v : nil; }
static NSString *XTVDisplayKey(void) { return gKey; }
static int XResKept(void) { return gPrefs[@"ext15Resolution"] ? [gPrefs[@"ext15Resolution"] isEqual:@"1080"] : -1; }
static void XResKeep(BOOL on) { gPrefs[@"ext15Resolution"] = on ? @"1080" : @"4k"; }
static NSString *XResBefore(void) { return gPrefs[@"ext15ResolutionBefore"]; }
static void XResSetBefore(NSString *m) { gPrefs[@"ext15ResolutionBefore"] = m; }
static NSString *XResSDRNote(void) { return gPrefs[@"ext15ResolutionSDR"]; }
static void XResSetSDRNote(NSString *n) { gPrefs[@"ext15ResolutionSDR"] = n; }
static NSString *gTVOrigDesc, *gTVFirstDesc; static CFTimeInterval gTVLastModeAsk;
#include "cut.inc"

static int gBad;
static NSString *Now(void) { TMode *m = gTV.currentMode; return [NSString stringWithFormat:@"%ld %@ %g", m.height, [m.fmt componentsSeparatedByString:@" "].firstObject, m.refreshRate]; }
static void Is(const char *what, NSString *want) { BOOL ok = [Now() isEqualToString:want]; if (!ok) gBad++; printf("%s  %s%s%s\n", ok ? "PASS" : "FAIL", what, ok ? "" : ": ", ok ? "" : Now().UTF8String); }
static void Check(const char *what, BOOL ok) { if (!ok) gBad++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static void Run(double s) { for (double end = gNow + s; gNow < end;) { gNow += 0.5; for (NSArray *e in [gQueue copy]) if ([e[1] doubleValue] <= gNow) { [gQueue removeObject:e]; ((void (^)(void))e[0])(); } } }
static void Start(void) {   // SpringBoard starts (again): its own state is gone, the display keeps its mode; the desktop is built and asks
    gQueue = [NSMutableArray array]; gResTry = -1; gModeTry = nil; gTVFirstDesc = gTVOrigDesc = nil; gTVLastModeAsk = 0; gNow += 30;
#if MSBD_TV_MODES
    gModeWas = nil; gModeWasHz = 0; gModeWasHDR = -1; gTVFirstHz = 0;
#endif
    XApplyResolution(); XModeSay(); Run(10); }
static void Again(void) { gTVLastModeAsk = 0; gNow += 30; XApplyResolution(); Run(6); }   // (a desktop built again)
static void In(TMode *own) { [gTV setCurrentMode:own]; gTV.preferredMode = own; gAsked = 0; Start(); }
static void Plug(NSArray *modes, TMode *own) { gPrefs = [NSMutableDictionary dictionary]; gKey = @"tv"; gTV = [TDisp new]; gTV.availableModes = modes; gTV.supportedHDRModes = @[@"HDR10", @"SDR"]; In(own); }
static void Out(void) { XResForget(@"unplugged"); gTVOrigDesc = nil; }
static NSDictionary *Says(void) { return gPrefs[@MSBD_TV_MODES_KEY]; }

int main(void) { @autoreleasepool {
    // A 4K TV at 60 Hz as the lab's reads (434): iPadOS takes its HDR mode, the desktop that one's SDR twin. The lower rates list deeper formats too (450).
    NSArray *tv = @[ R(3840,2160,60,@"YCbCr422_PQ_12bit"), R(3840,2160,60,@"YCbCr444_8bit"), R(3840,2160,60,@"RGB_8bit"), R(3840,2160,60,@"YCbCr420_8bit"), R(3840,2160,60,@"YCbCr422_8bit"),
        R(3840,2160,50,@"YCbCr422_PQ_12bit"), R(3840,2160,50,@"YCbCr444_8bit"), R(3840,2160,50,@"RGB_8bit"), R(3840,2160,50,@"YCbCr420_8bit"),
        R(3840,2160,30,@"YCbCr422_PQ_12bit"), R(3840,2160,30,@"YCbCr444_8bit"), R(3840,2160,30,@"RGB_8bit"), R(3840,2160,30,@"RGB_12bit"), R(3840,2160,30,@"YCbCr420_8bit"),
        R(3840,2160,24,@"YCbCr422_PQ_12bit"), R(3840,2160,24,@"YCbCr444_8bit"), R(3840,2160,24,@"RGB_12bit"),
        R(1920,1080,60,@"YCbCr444_8bit"), R(1920,1080,60,@"YCbCr420_8bit"), R(1920,1080,60,@"RGB_12bit"), R(1920,1080,50,@"YCbCr444_8bit"), R(1920,1080,50,@"YCbCr420_8bit"), R(1920,1080,24,@"YCbCr444_8bit") ];
    // A 1440p monitor without HDR; and one more 4K TV that gets 30 Hz at most, with 1080p at 60.
    NSArray *mon = @[ R(2560,1440,59.95,@"RGB_8bit"), R(2560,1440,59.95,@"RGB_10bit"), R(2560,1440,59.95,@"YCbCr422_8bit"), R(2560,1440,143.9,@"RGB_8bit"), R(2560,1440,30,@"RGB_8bit"), R(1920,1080,60,@"RGB_8bit") ];
    NSArray *slow = @[ R(3840,2160,30,@"YCbCr422_PQ_12bit"), R(3840,2160,30,@"YCbCr444_8bit"), R(3840,2160,24,@"YCbCr444_8bit"), R(1920,1080,60,@"YCbCr444_8bit"), R(1920,1080,60,@"YCbCr420_8bit"), R(1920,1080,50,@"YCbCr444_8bit"), R(1920,1080,50,@"YCbCr420_8bit") ];
    NSArray *plain = @[ R(1920,1080,60,@"YCbCr422_PQ_12bit"), R(1920,1080,60,@"RGB_8bit"), R(1920,1080,50,@"RGB_8bit"), R(3840,2160,60,@"YCbCr420_8bit"), R(1920,1080,24,@"RGB_8bit") ];
    // ---- nothing chosen: the display's own mode, in every build ----
    Plug(mon, mon[0]); Again(); Again(); Check("nothing chosen, a monitor: no mode is ever asked for", !gAsked); Is("  ... it stays as it came", @"1440 RGB_8bit 59.95");
    Plug(mon, mon[4]); Again(); Check("  ... one that came at 30 Hertz: none either", !gAsked); Is("  ... it stays", @"1440 RGB_8bit 30");
    Plug(plain, plain[2]); Again(); Check("  ... a plain TV at 50 Hertz: none", !gAsked); Is("  ... it stays", @"1080 RGB_8bit 50");
    Plug(tv, tv[0]); Again(); Again(); Check("  ... an HDR TV: one mode asked for, its ordinary twin (the same size and rate), as in 1.9.4", gAsked == 1); Is("  ... that one", @"2160 YCbCr444_8bit 60");
    Plug(tv, tv[5]); Again(); Is("  ... an HDR TV at 50 Hertz: its twin at 50", @"2160 YCbCr444_8bit 50");
    int asked = gAsked; Start(); Start(); Check("  ... SpringBoard started again: nothing asked for", gAsked == asked);
    Plug(mon, mon[0]); MSBExt15SetRes1080(YES); Is("a resolution chosen", @"1080 RGB_8bit 60"); Run(40); Is("  ... nobody keeps it: the mode from before", @"1440 RGB_8bit 59.95");
#if !MSBD_TV_MODES
    Plug(tv, tv[0]); gPrefs[@MSBD_TV_MODE_KEY] = @{ @"tv": @{ @"hz": @24, @"hdr": @YES } }; gPrefs[@"ext15FirstMode"] = @"tv\tx\t24.000"; gSaid = 0; In(tv[0]); Again();
    Is("what a debug build kept is not read", @"2160 YCbCr444_8bit 60"); Check("  ... nothing said for Settings' two rows, nothing written", !gSaid && !Says() && [gPrefs[@"ext15FirstMode"] isEqual:@"tv\tx\t24.000"]);
    Plug(mon, mon[0]); gPrefs[@MSBD_TV_MODE_KEY] = @{ @"tv": @{ @"hz": @144 } }; In(mon[0]); Check("  ... on a monitor: no mode is asked for", !gAsked);
#else
    Check("nothing is written down while nothing is chosen or tried", !gPrefs[@"ext15FirstMode"] && !gPrefs[@MSBD_TV_MODE_KEY]);
    // ---- a rate nobody kept ----
    for (NSNumber *hz in @[@50, @30, @24]) { Plug(tv, tv[0]); XModeTake(hz.doubleValue, -1); BOOL tried = gTV.currentMode.refreshRate == hz.doubleValue; Run(40); Check("a 4K TV: another rate is tried", tried); Is("  ... no answer: exactly the mode from before", @"2160 YCbCr444_8bit 60"); }
    Plug(tv, tv[0]); XResKeep(NO); XModeTake(30, -1); Run(3); XResEnd(NO, @"Go Back"); Is("with Sharpest kept, Go Back: the same", @"2160 YCbCr444_8bit 60"); asked = gAsked; Again(); Check("  ... and nothing more is asked for", gAsked == asked);
    Plug(mon, mon[0]); XModeTake(30, -1); Run(40); Is("a monitor, 30 tried: 8 bit again, not 4:2:2", @"1440 RGB_8bit 59.95");
    Plug(mon, mon[0]); XModeTake(144, -1); BOOL up = gTV.currentMode == mon[3]; Run(40); Check("  ... 144 tried", up); Is("  ... 8 bit again, not 10", @"1440 RGB_8bit 59.95");
    Plug(tv, tv[0]); XResKeep(YES); Again(); Is("at 1080p", @"1080 YCbCr444_8bit 60"); XModeTake(24, -1); Run(40); Is("  ... 24 tried, no answer: that size's mode again", @"1080 YCbCr444_8bit 60");
    Plug(tv, tv[0]); XModeTake(50, -1); Run(2); XModeTake(24, -1); Run(40); Is("one rate and then another tried: back to before both", @"2160 YCbCr444_8bit 60");
    // ---- kept, then another ----
    Plug(tv, tv[0]); XModeTake(30, -1); Run(3); XResEnd(YES, @"Keep"); Is("30 kept", @"2160 RGB_12bit 30"); asked = gAsked; Again(); Again(); Check("  ... a desktop built again asks for no other format", gAsked == asked);
    XModeTake(60, -1); Run(3); XResEnd(YES, @"Keep"); Is("  ... later 60: colour for every point again", @"2160 YCbCr444_8bit 60");
    XModeTake(24, -1); Run(40); Is("  ... 24 tried, no answer: the kept rate", @"2160 YCbCr444_8bit 60");
    Plug(tv, tv[0]); XModeTake(30, -1); Run(3); XResEnd(YES, @"Keep"); asked = gAsked; Start(); Check("30 kept, SpringBoard started again: nothing asked for", gAsked == asked);
    XModeTake(60, -1); Run(3); XResEnd(YES, @"Keep"); Is("  ... then 60: colour for every point, though it started at 30", @"2160 YCbCr444_8bit 60");
    Plug(tv, tv[0]); XModeTake(30, -1); Run(3); XResEnd(YES, @"Keep"); Out(); Check("the cable pulled: the note of the mode it came with goes", !gPrefs[@"ext15FirstMode"]); In(tv[0]); Is("  ... plugged in again: the kept rate", @"2160 RGB_12bit 30");
    XModeTake(60, -1); Run(3); XResEnd(YES, @"Keep"); Is("  ... then 60", @"2160 YCbCr444_8bit 60");
    Out(); gKey = @"other"; gTV.availableModes = mon; In(mon[4]); Check("another display after it: its own mode, nothing asked for", !gAsked); XModeTake(60, -1); Run(40); Is("  ... and its own way back", @"1440 RGB_8bit 30");
    Plug(tv, tv[0]); XModeTake(30, -1); Run(3); XResEnd(YES, @"Keep"); gKey = @"other"; gTV.availableModes = slow; In(slow[0]); Is("changed for another display while SpringBoard was away: that note is not its own", @"2160 YCbCr444_8bit 30");
    Plug(slow, slow[0]); XResKeep(YES); Again(); XModeTake(50, -1); Is("4K at 30 Hertz at most, now at 1080p: 50 in full colour (what the link carries counts the points)", @"1080 YCbCr444_8bit 50");
    // ---- SpringBoard ends in the middle of a try ----
    Plug(mon, mon[0]); XModeTake(144, -1); Run(4); Start(); Is("SpringBoard ends while 144 is tried: 60 again", @"1440 RGB_8bit 59.95"); Check("  ... nothing kept, the try's note gone", !gPrefs[@MSBD_TV_MODE_KEY] && !gPrefs[@"ext15ResolutionBefore"]);
    Plug(tv, tv[0]); XModeTake(24, -1); Run(4); Start(); Is("  ... a 4K TV, 24 tried: the mode from before", @"2160 YCbCr444_8bit 60");
    Plug(tv, tv[0]); XModeTake(0, 1); Is("HDR tried", @"2160 YCbCr422_PQ_12bit 60"); Run(4); Start(); Is("  ... SpringBoard ends: the ordinary mode", @"2160 YCbCr444_8bit 60");
    Plug(tv, tv[0]); XModeTake(50, -1); Run(3); XResEnd(YES, @"Keep"); XModeTake(24, -1); Run(4); Start(); Is("  ... 50 kept, 24 tried: the kept one", @"2160 YCbCr444_8bit 50");
    // ---- HDR ----
    Plug(tv, tv[0]); XModeTake(0, 1); Run(40); Is("HDR tried, no answer: exactly the mode from before", @"2160 YCbCr444_8bit 60");
    XModeTake(0, 1); Run(3); XResEnd(YES, @"Keep"); asked = gAsked; Again(); Check("HDR kept: a desktop built again asks for nothing", gAsked == asked); XModeTake(24, -1); Is("  ... with 24 Hertz", @"2160 YCbCr422_PQ_12bit 24"); Run(40); Is("  ... no answer: HDR at 60", @"2160 YCbCr422_PQ_12bit 60");
    Plug(tv, tv[0]); Check("Settings: an HDR TV has the switch, and its rates at this size", [Says()[@"canHDR"] boolValue] && [Says()[@"rates"] isEqual:(@[@60, @50, @30, @24])]);
    Plug(plain, plain[1]); gTV.supportedHDRModes = @[@"SDR"]; XModeSay(); Check("  ... a TV that says SDR has none, though iPadOS lists a PQ mode for it", ![Says()[@"canHDR"] boolValue] && [Says()[@"rates"] count] == 3);
    gTV.supportedHDRModes = @[]; XModeSay(); BOOL empty = [Says()[@"canHDR"] boolValue]; gTV.supportedHDRModes = nil; XModeSay(); Check("  ... no answer: the modes decide", empty && [Says()[@"canHDR"] boolValue]);
    gTV.supportedHDRModes = @[@"SDR"]; [gTV setCurrentMode:plain[0]]; XModeSay(); Check("  ... while HDR is on the switch is there, to switch it off", [Says()[@"canHDR"] boolValue] && [Says()[@"hdr"] boolValue]);
#endif
    printf("%d row(s) failed\n", gBad);
} return gBad != 0; }
