// test-frontwindowkeys.m -- Mac test of when the window in front asks for SpringBoard's keyboard focus (statusbar/FrontWindowKeys.h, used by
// MSBDWindowState.x DMFrontWindowTakesKeys: the gate's pass when an app comes to the front, the front-window follow, the desktop giving its keys
// back). 385: Notes typing, a click in the Calculator's window (no text field) -- the keys went to SpringBoard and on to the Home Screen behind.
// FWK_HEADER: another copy of the header (the made-to-fail copies of test-frontwindowkeys.sh).
#import <Foundation/Foundation.h>
#ifdef FWK_HEADER
#include FWK_HEADER
#else
#include "../statusbar/FrontWindowKeys.h"
#endif
static int fails = 0, checks = 0;
static void Expect(const char *what, BOOL got, BOOL want) {
    checks++;
    if (got != want) { fails++; printf("FAIL  %s (got %s, want %s)\n", what, got ? "ask" : "leave", want ? "ask" : "leave"); }
    else printf("PASS  %s\n", what);
}
int main(void) {
    @autoreleasepool {
        NSString *calc = @"com.besiktasliseba.calculator", *notes = @"com.apple.mobilenotes", *tr = @"com.apple.Translate", *safari = @"com.apple.mobilesafari";
        NSSet *notesBehind = [NSSet setWithObject:notes], *both = [NSSet setWithObjects:notes, tr, nil];
        // (the leak, as pinned on the iPad: the keys with SpringBoard after the gate kept Notes behind, or still with Notes when the pass looks)
        Expect("385: the Calculator clicked to the front, the keys with SpringBoard (nothing of its own wants them): asked for the Calculator", MSBDFrontWindowAsksKeys(calc, YES, nil, notesBehind, YES, NO), YES);
        Expect("385: the same, the holder read as an empty name", MSBDFrontWindowAsksKeys(calc, YES, @"", notesBehind, YES, NO), YES);
        Expect("385: the keys still with Notes, now kept behind: asked", MSBDFrontWindowAsksKeys(calc, YES, notes, notesBehind, YES, NO), YES);
        Expect("three windows, the keys with Translate (behind): asked", MSBDFrontWindowAsksKeys(calc, YES, tr, both, YES, NO), YES);
        // (where the keys are right, or not ours to move)
        Expect("the keys with the Calculator already: nothing asked", MSBDFrontWindowAsksKeys(calc, YES, calc, notesBehind, YES, NO), NO);
        Expect("the keys with a full-screen app not on the gate's list: left to the front-window follow (as before)", MSBDFrontWindowAsksKeys(calc, YES, safari, notesBehind, YES, NO), NO);
        Expect("SpringBoard keeps them (Spotlight, a menu, the desktop's selection, Cover Sheet...): left alone", MSBDFrontWindowAsksKeys(calc, YES, nil, notesBehind, YES, YES), NO);
        Expect("the keys with an app behind while SpringBoard has a menu open: asked (the app behind must not type; the menu's keys are SpringBoard's own)", MSBDFrontWindowAsksKeys(calc, YES, notes, notesBehind, YES, YES), YES);
        Expect("no hardware keyboard: nothing asked (the on-screen keyboard as iPadOS has it)", MSBDFrontWindowAsksKeys(calc, YES, nil, notesBehind, NO, NO), NO);
        Expect("no hardware keyboard, the keys with an app behind: nothing asked either", MSBDFrontWindowAsksKeys(calc, YES, notes, notesBehind, NO, NO), NO);
        Expect("no active app (the Home Screen, Finder's window in front): nothing asked", MSBDFrontWindowAsksKeys(nil, YES, nil, notesBehind, YES, NO), NO);
        Expect("an empty active name: nothing asked", MSBDFrontWindowAsksKeys(@"", YES, nil, notesBehind, YES, NO), NO);
        Expect("SpringBoard's focus not readable (no such call): nothing asked", MSBDFrontWindowAsksKeys(calc, NO, nil, notesBehind, YES, NO), NO);
        Expect("no gate list (the desktop's give-back, the follow): the keys with SpringBoard: asked", MSBDFrontWindowAsksKeys(calc, YES, nil, nil, YES, NO), YES);
        Expect("no gate list, the keys with another app: left to the follow", MSBDFrontWindowAsksKeys(calc, YES, notes, nil, YES, NO), NO);
    }
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
