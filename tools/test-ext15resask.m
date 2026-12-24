// test-ext15resask.m -- a resolution chosen in the Display menu is tried first (statusbar/Ext15Desktop.m). The real functions (one-ask.inc, cut out by
// test-ext15resask.sh) run with a made-up display, clock and preference: what is stored, what the display shows, and when it goes back.
#import <Foundation/Foundation.h>
#define XL(...) do { } while (0)
static double gNow = 1000;
#define CACurrentMediaTime() gNow
typedef double CFTimeInterval;
static NSMutableArray *gQueue;   // (block, when)
static void Later(double s, void (^b)(void)) { [gQueue addObject:@[[b copy], @(gNow + s)]]; }
#define dispatch_after(when, queue, ...) Later(1, __VA_ARGS__)
static BOOL gKept, gDisplay, gShown1080, gCanChange, gQuestion; static int gKeeps, gAsks, gLastLeft;
static double gTVLastModeAsk;
static NSString *gTVFirstDesc;
static BOOL gNever;   // (nothing was ever chosen)
static int XResKept(void) { return gNever ? -1 : gKept; }
static void XResKeep(BOOL on) { gKept = on; gNever = NO; gKeeps++; }
static void XResHide(void) { gQuestion = NO; }
static NSString *gBefore;   // (the mode from before a try, written down)
static void XResSetBefore(NSString *mode) { gBefore = mode; }
static void XResShow(int left) { gQuestion = YES; gLastLeft = left; }
static BOOL gNoModes; static int gReplug;   // (the link refused the mode: no modes left; the iPad says so)
static BOOL XResNoModes(void) { return gNoModes; }
static void XResSayReplug(void) { gReplug++; }
static NSString *gNote;   // (the SDR twin nobody was asked about, written down)
static void XResSetSDRNote(NSString *note) { gNote = note; }
static BOOL XWants1080(void); static void XModeForget(void);
#if MSBD_TV_MODES
static void XModeWant(double *hz, int *hdr); static void XModeFirstNote(void) {}
#endif
static NSDictionary *gModeKept; static double gShownHz; static int gShownHDR, gModeKeeps;   // (Refresh Rate and High Dynamic Range)
static NSDictionary *XModeKept(void) { return gModeKept; }
static void XModeKeep(NSDictionary *d) { gModeKept = d; gModeKeeps++; }
static void XModeSay(void) {}
static id XModeDisplay(void) { return @"tv"; }
static id XCall(id o, NSString *s) { return @"mode"; }
static double XModeHz(id mode) { return gShownHz; }
static BOOL XModeDescIsHDR(NSString *d) { return gShownHDR; }
static BOOL XApplyResolution(void) {   // (as the real one: no display, or already so, or a second ask within 5 s: NO)
    if (gNoModes) return NO;
    double hz = 0; int hdr = -1;
#if MSBD_TV_MODES
    XModeWant(&hz, &hdr);
#endif
    if (hz <= 0) hz = gShownHz;
    if (hdr < 0) hdr = gShownHDR;
    if (!gDisplay || !gCanChange || (gShown1080 == XWants1080() && hz == gShownHz && hdr == gShownHDR)) return NO;
    if (gTVLastModeAsk > 0 && gNow - gTVLastModeAsk < 5) return NO;
    gTVLastModeAsk = gNow; gShown1080 = XWants1080(); gShownHz = hz; gShownHDR = hdr; gAsks++;
    return YES;
}
#define MSBD_EXT15_RES_CHANGED "x"
static int gSaid;   // (Settings is told that a try ended)
#define notify_post(n) (gSaid++)
#if MSBD_TV_ROTATION   // (Rotation, in a debug build: the desktop is built with the turns wanted; common/TVRotation.h has the clock's rule)
#include "../common/TVRotation.h"
static int gTurnKept, gTurnKeeps, gTVTurn, gBuilt; static int gTurnTry;
static int XTurnKept(void) { return gTurnKept; }
static id XExternalScreen(void) { return gDisplay ? @"screen" : nil; }
static NSDictionary *XTVPrefDict(CFStringRef key) { return nil; }
static NSString *XTVDisplayKey(void) { return @"u-1"; }
static BOOL XTVFollowMode(NSString *how) { int want = gTurnTry >= 0 ? gTurnTry : gTurnKept; if (want == gTVTurn) return NO; gTVTurn = want; gBuilt++; return YES; }
static void TurnStored(NSDictionary *all) { gTurnKept = [all[@"u-1"] intValue]; gTurnKeeps++; }
static BOOL XTurnEnd(BOOL keep, NSString *why);
#define CFPreferencesSetValue(k, v, ...) TurnStored((__bridge NSDictionary *)(v))
#define CFPreferencesSynchronize(...) ((void)0)
#endif
#include "one-ask.inc"
#if MSBD_TV_MODES
static void XModeForget(void) { gModeWas = nil; gModeWasHz = 0; gModeWasHDR = -1; }   // (the real one, with its note: test-ext15mode.sh)
#else
static void XModeForget(void) {}
#endif
static void Run(double seconds) {
    for (double end = gNow + seconds; gNow < end;) {
        gNow += 0.5;
        for (NSArray *e in [gQueue copy]) if ([e[1] doubleValue] <= gNow) { [gQueue removeObject:e]; ((void (^)(void))e[0])(); }
    }
}
static int fails;
static void Check(BOOL ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static void Fresh(void) { gModeKept = nil; gShownHz = 60; gShownHDR = gModeKeeps = 0; gQueue = [NSMutableArray array]; gKept = gShown1080 = gQuestion = NO; gDisplay = gCanChange = YES; gNoModes = gNever = NO; gReplug = gKeeps = gAsks = 0; gTVLastModeAsk = 0; XResForget(@"new case"); gNow += 100; }
int main(void) { @autoreleasepool {
#if MSBD_TV_MODES   // Refresh Rate and High Dynamic Range (debug builds): tried and kept the same way, for this display
    Fresh(); XModeTake(50, -1);
    Check(gShownHz == 50 && gQuestion && !gModeKept && !gShownHDR, "50 Hertz chosen: the display changes at once, the question is up, nothing is stored yet");
    Run(60); Check(gShownHz == 60 && !gModeKept && !gKeeps && !gQuestion, "... no answer: 60 Hertz comes back, nothing stored");
    Fresh(); XModeTake(50, -1); Run(2); XResEnd(YES, @"Keep"); Run(60);
    Check(gShownHz == 50 && [gModeKept isEqual:@{ @"hz": @50 }] && !gKeeps, "... Keep: stored for the display, and no resolution with it");
    XModeTake(0, 1); Check(gShownHDR == 1 && gShownHz == 50, "High Dynamic Range on: the kept rate stays"); Run(2); XResEnd(NO, @"Go Back");
    Check(!gShownHDR && gShownHz == 50 && [gModeKept isEqual:@{ @"hz": @50 }], "... Go Back: off again at once");
    XModeTake(0, 1); Run(2); XResEnd(YES, @"Keep"); Check(gShownHDR == 1 && [gModeKept isEqual:(@{ @"hz": @50, @"hdr": @YES })], "... Keep: both stored");
    Fresh(); XModeTake(50, -1); Run(2); XModeTake(0, 1); Check(gShownHz == 50 && gShownHDR, "HDR chosen while a rate is tried: both are tried"); Run(60);
    Check(gShownHz == 60 && !gShownHDR && !gModeKept, "... no answer: back to before both");
    Fresh(); XModeTake(50, -1); Run(2); MSBExt15SetRes1080(YES); Run(2); XResEnd(YES, @"Keep"); Check(gShown1080 && !gModeKept, "a resolution chosen while a rate is tried: the rate is not kept with it");
    Fresh(); XModeTake(60, -1); Check(!gQuestion && gAsks == 0 && [gModeKept isEqual:@{ @"hz": @60 }], "the rate it has already: kept, no question");
    Fresh(); gCanChange = NO; XModeTake(0, 1); Check(!gQuestion && !gModeKept, "HDR the display cannot do at this size: nothing is kept");
    Fresh(); XModeTake(50, -1); Run(4); gDisplay = NO; XResForget(@"unplugged"); Check(!gModeKept && !gQuestion && !gModeTry && gModeWasHz == 0, "the cable pulled during the try: forgotten"); XResForget(@"");
#endif
#if MSBD_TV_ROTATION
#define FreshTurn() do { Fresh(); gTurnTry = -1; gTurnKept = gTurnKeeps = gTVTurn = gBuilt = 0; } while (0)
    FreshTurn(); XTurnTake(1); Check(gTVTurn == 1 && gQuestion && !gTurnKeeps, "90 degrees chosen: the desktop stands, the question is up, nothing is stored yet");
    Run(12); Check(gTVTurn == 1 && gQuestion && gLastLeft >= 1 && gLastLeft <= 4, "... the seconds count down from 15");
    Run(10); Check(gTVTurn == 0 && !gQuestion && !gTurnKeeps && gBuilt == 2 && gQueue.count == 0, "... no answer: it lies again by itself, nothing stored, no clock left running");
    FreshTurn(); XTurnTake(3); Run(2); XResEnd(YES, @"Keep"); Run(60); Check(gTVTurn == 3 && gTurnKept == 3 && gTurnKeeps == 1 && !gKeeps && !gModeKept, "... Keep: stored for the display, and nothing else with it");
    XTurnTake(0); Run(1); XResEnd(NO, @"Go Back"); Check(gTVTurn == 3 && gTurnKept == 3 && !gQuestion, "... Go Back: the one that was kept, at once");
    XTurnTake(0); Run(1); XTurnTake(3); Check(gTVTurn == 3 && !gQuestion, "the one that was kept chosen while another is tried: back, no question"); Run(30); Check(gTVTurn == 3 && gQueue.count == 0, "... and the old clock does nothing later");
    FreshTurn(); XTurnTake(1); Run(2); XTurnTake(2); Run(10); Check(gTVTurn == 2 && gQuestion, "another one while the question is up: its own 15 seconds"); Run(10); Check(gTVTurn == 0 && !gQuestion, "... and back to the one from before both");
    FreshTurn(); XTurnTake(1); Run(2); XModeTake(50, -1); Check(gTVTurn == 0 && gShownHz == 50 && gQuestion, "a rate chosen while a rotation is tried: the rotation is not kept"); Run(2); XResEnd(YES, @"Keep"); Check(!gTurnKeeps && [gModeKept isEqual:@{ @"hz": @50 }], "... and Keep keeps the rate only");
    FreshTurn(); MSBExt15SetRes1080(YES); Run(6); XTurnTake(1); Check(!gShown1080 && gTVTurn == 1 && gQuestion && !gKeeps, "a rotation chosen while a resolution is tried: the resolution goes back"); XResEnd(NO, @"Go Back");
    FreshTurn(); XTurnTake(1); Run(3); gDisplay = NO; XResForget(@"unplugged"); Check(gTurnTry < 0 && !gQuestion && !gTurnKeeps, "the cable pulled while the question stood: forgotten"); Run(30); Check(gQueue.count == 0 && !gTurnKeeps, "... nothing of it later");
#endif
    Fresh(); MSBExt15SetRes1080(YES);
    Check(gShown1080 && gQuestion && !gKept && XWants1080(), "1080p chosen: the display changes at once, the question is up, nothing is stored yet");
    Run(3); Check(gQuestion && gLastLeft <= kResSeconds - 2 && gLastLeft >= kResSeconds - 4, "the seconds count down");
    Run(kResSeconds); Check(!gShown1080 && !gQuestion && !gKept && !gKeeps && gQueue.count == 0, "no answer: the one before comes back by itself, nothing stored, no clock left running");
    Fresh(); gTVFirstDesc = @"first"; MSBExt15SetRes1080(YES); Run(3); Check([gBefore isEqualToString:@"first"], "while it is tried the mode from before is written down (SpringBoard can start again)");
    Run(60); Check(!gBefore, "... until the try is over");
    Fresh(); gTVFirstDesc = @"first"; MSBExt15SetRes1080(YES); XResEnd(YES, @"Keep"); Check(!gBefore, "... also when it is kept");
    Fresh(); gTVFirstDesc = @"first"; MSBExt15SetRes1080(YES); XResForget(@"unplugged"); Check(!gBefore && !gTVFirstDesc, "... and when the display is unplugged");
    Fresh(); MSBExt15SetRes1080(YES); Run(2); XResEnd(YES, @"Keep");
    Check(gShown1080 && gKept && gKeeps == 1, "Keep: stored"); Run(60); Check(gShown1080 && gKept && gAsks == 1 && gQueue.count == 0, "... and it stays");
    Fresh(); MSBExt15SetRes1080(YES); Run(2); XResEnd(NO, @"Go Back");
    Check(!gShown1080 && !gKept && !gKeeps, "Go Back after 2 s: back at once (inside the 5 s in which nothing is asked twice)");
    Fresh(); MSBExt15SetRes1080(YES); Run(2); MSBExt15SetRes1080(NO);
    Check(!gShown1080 && !gQuestion && !gKept, "the menu's other row while the question is up: that is the one kept, back at once, no question"); Run(60);
    Check(!gShown1080 && gAsks == 2 && gQueue.count == 0, "... and the old clock does nothing later");
    Fresh(); MSBExt15SetRes1080(YES); Run(15); MSBExt15SetRes1080(NO); MSBExt15SetRes1080(YES); Run(15);
    Check(gShown1080 && gQuestion && gQueue.count == 1, "chosen again: the seconds start again, with one clock"); Run(10); Check(!gShown1080, "... and end");
    Fresh(); MSBExt15SetRes1080(YES); Run(4); gDisplay = NO; XResForget(@"unplugged");
    Check(!gQuestion && !gKept && !XWants1080() && gAsks == 1, "the cable pulled while the display is black: the choice is forgotten, not stored"); gDisplay = YES; gShown1080 = NO; Run(60);
    Check(!gShown1080 && gAsks == 1, "... plugged in again: nothing of it comes back");
    Fresh(); gKept = gShown1080 = YES; MSBExt15SetRes1080(NO); Run(30);
    Check(gShown1080 && gKept, "the other way: full chosen over a kept 1080p, no answer: 1080p again");
    Fresh(); MSBExt15SetRes1080(YES); gNoModes = YES; Run(3); Check(gReplug == 0, "a change that takes 3 s is waited for"); Run(4);
    Check(gReplug == 1, "the display refused the mode: said after a few seconds, not at the end"); Run(60);
    Check(gReplug == 1 && !gKept && !gQuestion, "the display refused the mode and has none left: the iPad says to plug it in again, once, and nothing is stored");
    Fresh(); MSBExt15SetRes1080(YES); Run(60); Check(gReplug == 0, "... never said when the way back works");
    Fresh(); gNever = YES; Check(!XResChosen() && !XWants1080(), "nothing ever chosen: no choice, and not 1080p");
    gShown1080 = YES; MSBExt15SetRes1080(NO); Check(XResChosen() && gQuestion && !gShown1080, "... Sharpest chosen for the first time is tried like any other"); Run(60);
    Check(gNever && !XResChosen(), "... no answer: still nothing chosen");
    Fresh(); gDisplay = NO; MSBExt15SetRes1080(YES); Check(gKept && !gQuestion, "no display: stored, nothing to ask");
    Fresh(); gCanChange = NO; MSBExt15SetRes1080(YES); Run(30); Check(gKept && gKeeps == 1 && !gQuestion, "a display whose mode does not change by it: stored, nothing to ask");
    Fresh(); NSString *one = XResSDRAsk(nil, @"TV mode"), *two = XResSDRAsk(one, @"TV mode");
    Check([one isEqualToString:@"1 TV mode"] && [two isEqualToString:@"2 TV mode"] && !XResSDRAsk(two, @"TV mode"), "an SDR twin is asked for, once more when nobody saw it land, then no more");
    Check([XResSDRAsk(two, @"other") isEqualToString:@"1 other"] && [XResSDRAsk(@"rubbish", @"TV mode") isEqualToString:one], "... another display or mode has its own count");
    gNote = one; XResSDRLook(@"TV mode", gResPlug); Check(!gNote && gReplug == 0, "it landed: forgotten, nothing said");
    gNote = one; gNoModes = YES; XResSDRLook(@"TV mode", gResPlug); Check([gNote isEqualToString:two] && gReplug == 1, "the display did not take it: written down, and the iPad says to plug it in again");
    gNote = one; gReplug = 0; unsigned plug = gResPlug; XResForget(@"unplugged"); XResSDRLook(@"TV mode", plug); Check([gNote isEqualToString:one] && gReplug == 0, "unplugged before the look: the note stays as it is, nothing said");
    printf("%d failed\n", fails); return fails ? 1 : 0;
} }
