// test-textsnotes.m -- Mac test of what Settings shares with the crash guard and the web app tool, while Settings speaks another language: run by
// tools/test-texts.sh, once in English and once in Chinese. The guard's note and Report a Problem stay English word for word, with two names in the
// record as well (1158); a name of a switch or a button in the note is the one the page shows. The real headers; LineSwitch.h's lines are cut out by
// crashstep-pagescut.py. No preference is written.
#import <Foundation/Foundation.h>
#include "../common/Texts.h"
#import "../common/VersionGate.h"
#import "../common/CrashExplain.h"
#import "../common/WebAppRecord.h"
#define MSBD_DOMAIN CFSTR("com.besiktasliseba.macstatusbaranddock")   // (LineSwitch.h's; not used here)
static int gAction; static BOOL gSafe;
#define MSBDExplainAction() gAction
#define MSBDSafeMode() gSafe
#include MSBD_TEST_LINESWITCH_CUT
static int fails = 0, passes = 0;
static void eq(id got, id want, NSString *what) {
    BOOL ok = got == want || [got isEqual:want]; ok ? passes++ : fails++;
    if (!ok) printf("FAIL  %s\n      got:  %s\n      want: %s\n", what.UTF8String, [got description].UTF8String, [want description].UTF8String);
}
static NSDictionary *Record(int action, NSString *lines) {
    [[NSString stringWithFormat:@"time %ld\naction %d\ntested 1\nios 16.5\nbuild 1.9.4\nverdict 1\nblamed MacStatusBarCore.dylib_(faulting_thread)\n%@", (long)time(NULL), action, lines]
        writeToFile:@MSBD_GUARD_RECORD atomically:YES encoding:NSUTF8StringEncoding error:nil];
    gAction = action;
    return MSBDCrashRecord();
}
static NSString *Report(void) { return [MSBDReportProblemURL(@"aerial").absoluteString stringByRemovingPercentEncoding]; }
static BOOL Han(NSString *s) { return [s rangeOfString:@"[\u3000-\u303F\u3400-\u9FFF\uFF00-\uFFEF]" options:NSRegularExpressionSearch].location != NSNotFound; }

int main(int argc, char **argv) {
    @autoreleasepool {
        [NSUserDefaults standardUserDefaults];   // (reads -AppleLanguages, as an app's start does)
        BOOL zh = argc > 1 && strcmp(argv[1], "zh") == 0;
        eq(@(MSBDTextsOn()), @(zh), @"the language of this run");
        // ---- the guard's own sentences and the report: English in every language, two names as well ----
        eq(MSBDAndList(@[@"a", @"b"]), @"a and b", @"two names"); eq(MSBDAndList(@[@"a", @"b", @"c"]), @"a, b and c", @"three names");
        NSString *two = @"switch com.besiktasliseba.macstatusbar secondsClock Show Seconds\nswitch com.besiktasliseba.macstatusbar hideBar Automatically Hide and Show the Status Bar\n";
        NSDictionary *r = Record(1, two);
        eq(MSBDGuardExplanation(1, NO, NO), @"SpringBoard crashed twice after “Show Seconds” and “Automatically Hide and Show the Status Bar” were turned on, so they were turned off. If this keeps happening, tap Report a Problem.", @"the guard's sentence, two switches");
        eq(MSBDGuardActionWords(r), @"turned off “Show Seconds” and “Automatically Hide and Show the Status Bar”", @"the report's words, two switches");
        NSString *report = Report();
        eq(@([report containsString:@"“Show Seconds” and “Automatically Hide and Show the Status Bar”"] && !Han(report)), @YES, @"Report a Problem's text, two switches");
        r = Record(4, @"feature com.besiktasliseba.macstatusbar macBanners 0 Banner Style|the Mac-style banners\npart DockMagnification the Dock|the Dock\n");
        eq(MSBDGuardExplanation(4, NO, NO), @"SpringBoard crashed twice in the Mac-style banners and the Dock, so “Banner Style” was turned off and the Dock was turned off for now. Tap Turn Back On to try again, or Report a Problem.", @"a switch and a part");
        eq(@(Han(Report())), @NO, @"... its report");
        // ---- the pages' notes: English sentences, with the names the page shows (find 2) ----
        NSString *a = TX(@"Show Seconds"), *b = TX(@"Automatically Hide and Show the Status Bar"), *back = TX(@"Turn Back On"), *any = TX(@"Enable Anyway"), *problem = [TX(@"Report a Problem…") stringByReplacingOccurrencesOfString:@"…" withString:@""];
        eq(@(Han(a) && Han(b) && Han(back) && Han(any) && Han(problem)), @(zh), @"the names on the page");
        NSString *(^q)(NSString *) = ^(NSString *name) { return zh ? [NSString stringWithFormat:@"“%@”", name] : name; };   // (a button's name: marked, once it is Chinese among English words)
        Record(1, two);
        eq(MSBDSafeModeFooter(), ([NSString stringWithFormat:@"SpringBoard crashed twice after “%@” and “%@” were turned on, so they were turned off. If this keeps happening, tap %@.", a, b, q(problem)]), @"step 1's note: two switches and the button");
        Record(4, @"feature com.besiktasliseba.macstatusbar secondsClock 0 Show Seconds|the clock\npart DockMagnification the Dock|the Dock\n");
        eq(MSBDSafeModeFooter(), ([NSString stringWithFormat:@"SpringBoard crashed twice in the clock and the Dock, so “%@” was turned off and the Dock was turned off for now. Tap %@ to try again, or %@.", a, q(back), q(problem)]), @"step 1b's note: the switch and both buttons");
        eq(MSBDUntestedFooter(), ([NSString stringWithFormat:@"SpringBoard crashed twice in the clock and the Dock, so “%@” was turned off and the Dock was turned off for now. Turn %@ off and on to try again, or tap %@.", a, q(any), q(problem)]), @"... on an iPadOS that is not tested");
        Record(1, @"switch com.besiktasliseba.macstatusbar menuBarSize Menu Bar Size\nswitch com.example.other thing A Name Nobody Knows\n");
        eq(MSBDSafeModeFooter(), ([NSString stringWithFormat:@"SpringBoard crashed twice after “A Name Nobody Knows” was turned on and a larger %@ was picked, so “A Name Nobody Knows” was turned off and %@ was set back to %@. If this keeps happening, tap %@.", q(TX(@"Menu Bar Size")), q(TX(@"Menu Bar Size")), q(TX(@"Small")), q(problem)]), @"a size, and a switch without a translation");
        Record(4, @"feature com.besiktasliseba.macstatusbar stockStatusBar 1 Status Bar Style|the status bar\n");
        eq(MSBDSafeModeFooter(), ([NSString stringWithFormat:@"SpringBoard crashed twice in the status bar, so the stock status bar is used for now. Set %@ back to Mac to try again, or tap %@.", q(TX(@"Status Bar Style")), q(problem)]), @"the stock status bar: its row");
        // ---- a switch of a page of its own: the record says "page: switch", and each half has its line (1163, find 5) ----
        NSString *perf = TX(@"Optimize Performance"), *memory = TX(@"Show Memory Monitor in Menu Bar"), *lock = TX(@"Mac Lock Screen"), *skip = TX(@"Skip Lock Screen After Respring");
        eq(@(Han(perf) && Han(memory) && Han(lock) && Han(skip)), @(zh), @"the names of the two pages and their switches");
        Record(1, @"switch com.besiktasliseba.macstatusbar memMonitor Optimize Performance: Show Memory Monitor in Menu Bar\nswitch com.besiktasliseba.macstatusbar macLockSkip Mac Lock Screen: Skip Lock Screen After Respring\n");
        eq(MSBDGuardExplanation(1, NO, NO), @"SpringBoard crashed twice after “Optimize Performance: Show Memory Monitor in Menu Bar” and “Mac Lock Screen: Skip Lock Screen After Respring” were turned on, so they were turned off. If this keeps happening, tap Report a Problem.", @"two pages' switches: the guard's sentence");
        eq(@(Han(Report())), @NO, @"... their report");
        eq(MSBDSafeModeFooter(), ([NSString stringWithFormat:@"SpringBoard crashed twice after “%@: %@” and “%@: %@” were turned on, so they were turned off. If this keeps happening, tap %@.", perf, memory, lock, skip, q(problem)]), @"... and the page's note: page and switch as shown");
        Record(1, @"switch com.example.other thing Mac Lock Screen: A Name Nobody Knows\nswitch com.example.other thing2 Somebody: Show Seconds\n");
        eq(MSBDSafeModeFooter(), ([NSString stringWithFormat:@"SpringBoard crashed twice after “%@: A Name Nobody Knows” and “Somebody: %@” were turned on, so they were turned off. If this keeps happening, tap %@.", lock, a, q(problem)]), @"... the half without a line stays");
        Record(2, @""); gSafe = YES;
        eq(MSBDSafeModeFooter(), ([NSString stringWithFormat:@"MacStatusBar&Dock was turned off after SpringBoard crashed twice. Tap %@ to try again, or %@.", q(back), q(problem)]), @"safe mode");
        gSafe = NO; [[NSFileManager defaultManager] removeItemAtPath:@MSBD_GUARD_RECORD error:nil]; gAction = 0;
        eq(MSBDUntestedFooter(), TX(@"Not tested on this iPadOS version. Enable at your own risk."), @"nothing happened: the page's own text"); eq(MSBDSafeModeFooter(), nil, @"... and none on a tested one");
        eq(MSBDNoteAsShown(MSBDGuardBackMessage(YES, nil, 0)), TX(@"MacStatusBar&Dock turns on after a respring."), @"Turn Back On: the whole sentence has its line");
        r = Record(1, @"switch com.besiktasliseba.test-textsnotes nothing Show Seconds\n");
        eq(MSBDNoteAsShown(MSBDGuardBackMessage(YES, r, 1)), ([NSString stringWithFormat:@"MacStatusBar&Dock turns on after a respring. “%@” stays off until you turn it on again.", a]), @"... a switch that stays off, by the name on the page");
        eq(@(Han(Report())), @NO, @"Report a Problem after all of them: English");
        // ---- the sheet a link opens for a new web app (find 9) ----
        NSString *note = nil; MSBDWebAppLinkSheetAddress(@"https://example.com/x", &note);
        eq(note, [TX(@"Website: ") stringByAppendingString:@"example.com"], @"the website a link names"); eq(@([note hasPrefix:@"Website"]), @(!zh), @"... in the language of the sheet");
        MSBDWebAppLinkSheetAddress(@"https://\u0430pple.com/login", &note);
        eq(note, ([NSString stringWithFormat:TX(@"Website: %@ (an address with international letters)"), @"xn--pple-43d.com"]), @"one with international letters: the warning too"); eq(@([note containsString:@"international"]), @(!zh), @"... in the language of the sheet");
    }
    printf("%d passed, %d failed\n", passes, fails);
    return fails != 0;
}
