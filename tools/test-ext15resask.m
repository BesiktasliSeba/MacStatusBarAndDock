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
static BOOL XWants1080(void);
static BOOL XApplyResolution(void) {   // (as the real one: no display, or already so, or a second ask within 5 s: NO)
    if (gNoModes) return NO;
    if (!gDisplay || !gCanChange || gShown1080 == XWants1080()) return NO;
    if (gTVLastModeAsk > 0 && gNow - gTVLastModeAsk < 5) return NO;
    gTVLastModeAsk = gNow; gShown1080 = XWants1080(); gAsks++;
    return YES;
}
#include "one-ask.inc"
static void Run(double seconds) {
    for (double end = gNow + seconds; gNow < end;) {
        gNow += 0.5;
        for (NSArray *e in [gQueue copy]) if ([e[1] doubleValue] <= gNow) { [gQueue removeObject:e]; ((void (^)(void))e[0])(); }
    }
}
static int fails;
static void Check(BOOL ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static void Fresh(void) { gQueue = [NSMutableArray array]; gKept = gShown1080 = gQuestion = NO; gDisplay = gCanChange = YES; gNoModes = gNever = NO; gReplug = gKeeps = gAsks = 0; gTVLastModeAsk = 0; XResForget(@"new case"); gNow += 100; }
int main(void) { @autoreleasepool {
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
