// test-scenedeskkeys.m -- which way up of a key is our desktop's on an external display (statusbar/SceneDesktop.h, SDKeys and SDKeyEvent as shipped;
// tools/test-scenedesktop.sh cuts them out into scenedeskkeys.inc). Everything they ask is a stand-in here.
#import <Foundation/Foundation.h>
#include "../common/SceneDesktopRule.h"
static int gRun, gBad;
#define CHECK(ok, what) do { gRun++; if (!(ok)) { gBad++; printf("FAIL  keys: %s\n", what); } } while (0)
#define DMLog(...) ((void)(__VA_ARGS__))
static id gSDLock; static BOOL gSDLockByDisplay; static MSBDSceneDeskKeysGiven gSDKeysOurs;
static id gSDScreen = @"display"; static const int kSceneDesk = 1; static const int *gMSBDDeskOn = &kSceneDesk;
static id gOverlay; static BOOL gSDCovered; static CFTimeInterval gSDAskedAt;
static int gAsked; static BOOL gTakes = YES;
static BOOL SDLocked(void) { return NO; }
static BOOL MSBDCoreDesktopHasKeysNow(void) { return NO; }
static void MSBDCoreDesktopYieldKeys(void) {}
static id SDKeyLock(NSString *why, NSString **how) { (void)how; return why; }
static BOOL MSBDFocusLocksByDisplay(void) { return YES; }
static void MSBDFocusUnlock(id l) { (void)l; }
static BOOL gList; static BOOL SDAppListUp(void) { return gList; }
static BOOL SDOthersTyping(void) { return NO; }
static id gDMDispPanel; static BOOL gDMDispPanelKeys, gStack; static BOOL Stack(void) { return gStack; } static BOOL StackEsc(void) { BOOL was = gStack; gStack = NO; return was; }
#define dlsym(where, name) (!strcmp(name, "MSBDDownloadsPanelShown") ? (void *)Stack : !strcmp(name, "MSBDDownloadsPanelEscape") ? (void *)StackEsc : NULL)
#undef RTLD_DEFAULT
#define RTLD_DEFAULT NULL
static long SDEventLong(id e, NSString *n) { (void)n; return labs([e longValue]); }
static BOOL SDEventUp(id e) { return [e longValue] < 0; }
static BOOL MSBDDisplayKeyEvent(id e, BOOL windows, CFTimeInterval *at) { (void)e; (void)windows; (void)at; gAsked++; return gTakes; }
// the whole way of a key (h_SDHandleKey): what is not ours goes on to iPadOS, which makes a press of it for the display's key window. None there: nobody gets it
typedef NSObject UIWindow; enum { UIKeyModifierShift = 1 << 17, UIKeyModifierControl = 1 << 18, UIKeyModifierAlternate = 1 << 19, UIKeyModifierCommand = 1 << 20 };
#define SD_KEY_SAY(how, ours) do {} while (0)
static void SDSay(id e, NSString *who) { (void)e; (void)who; }
static void SDStepBack(NSString *why) { (void)why; }
static BOOL gSDKeyEvents, gTyped, gAgain, gComposing, gOnIPad; static UIWindow *gField;
static BOOL SDTypes(id e, BOOL *nowhere) { (void)e; (void)nowhere; return gTyped; }
static __attribute__((unused)) BOOL SDEventAgain(id e) { (void)e; return gAgain; }
static __attribute__((unused)) BOOL MSBDComposingNow(void) { return gComposing; }
static __attribute__((unused)) BOOL SDMenuOpen(void) { return gOverlay && !gOnIPad; }
static __attribute__((unused)) id SDOthersField(UIWindow *__autoreleasing *in) { if (gField && in) *in = gField; return gField; }
static __attribute__((unused)) BOOL SDKeyWindowIs(UIWindow *w) { return w == gField; }
static __attribute__((unused)) BOOL MSBDMenu_DMOverlayEscape(UIWindow *w) { (void)w; BOOL was = gOverlay != nil; gOverlay = nil; return was; }
static __attribute__((unused)) void DMDispPanelClose(NSString *why) { (void)why; gDMDispPanel = nil; gDMDispPanelKeys = NO; }
static int gOn; static void Apple(id s, SEL c, id e) { (void)s; (void)c; (void)e; gOn++; } static void (*o_SDHandleKey)(id, SEL, id) = Apple;
#include "scenedeskkeys.inc"
static BOOL Goes(long code) { gOn = gAsked = 0; h_SDHandleKey(nil, NULL, @(code)); return gOn > 0; }
static BOOL Key(long code) { gAsked = 0; return SDKeyEvent(@(code)); }   // (below 0: its way up)
int main(void) { @autoreleasepool {
    enum { RETURN = 40, COMMAND = 227 };
    SDKeys(YES);
    CHECK(Key(RETURN) && Key(-RETURN), "a key taken on its way down has its way up here too");
    CHECK(!Key(-RETURN) && !gAsked, "a way up alone is not ours");
    gTakes = NO; CHECK(!Key(COMMAND), "a key our desktop does not take goes on"); gTakes = YES;
    CHECK(!Key(-COMMAND) && !gAsked, "... and so does its way up");
    // held while the keyboard goes back to the app, let go there; the app has the next one, and lets it go when the keyboard is ours again
    CHECK(Key(COMMAND), "a key is held on our desktop");
    SDKeys(NO); SDKeys(YES);
    CHECK(!Key(-COMMAND) && !gAsked, "the keyboard went away and came back: a way up from then on is not ours");
    CHECK(Key(COMMAND) && Key(-COMMAND), "the next press of that key is ours as ever");
    CHECK(Key(RETURN), "another key is held"); SDKeys(YES);
    CHECK(Key(-RETURN), "the keyboard asked for once more, never given back: the held key keeps its way up");
    // what lies in front of the window (752): the settings panel while it has the keys, the Dock's Downloads stack
    enum { ESC = 41 };
    gDMDispPanel = @"panel"; gDMDispPanelKeys = YES; CHECK(!Key(ESC) && !gAsked, "the settings panel has the keys: Esc is not the window's behind it");
    CHECK(!Key(-ESC) && !gAsked, "... nor its way up"); gDMDispPanelKeys = NO; CHECK(Key(ESC) && Key(-ESC), "... the window was clicked since: Esc is the window's");
    gDMDispPanel = nil; gStack = YES; CHECK(!Key(ESC) && !gAsked, "the Downloads stack is open: Esc is the stack's"); gStack = NO; CHECK(Key(ESC) && Key(-ESC), "nothing in front: the window's again");
    // Esc on the display: nobody there has a key window, so what goes on to iPadOS closes nothing (752)
    for (int lock = 1; lock >= 0; lock--) {
        SDKeys(lock);
        gOverlay = @"menu"; CHECK(!Goes(ESC) && !gOverlay, "Esc closes a menu open there");
        CHECK(!Goes(-ESC) && !gAsked, "... its way up is nobody's: not the window's behind the menu, nor an app's");
        gStack = YES; CHECK(!Goes(ESC) && !gStack, "Esc closes the Downloads stack"); Goes(-ESC);
        gDMDispPanel = @"panel"; gDMDispPanelKeys = YES; CHECK(!Goes(ESC) && !gDMDispPanel, "Esc closes the settings panel"); Goes(-ESC);
        gStack = YES; gOverlay = @"menu"; CHECK(!Goes(ESC) && !gStack && gOverlay, "the stack goes first, one at a time"); gAgain = YES; CHECK(!Goes(ESC) && gOverlay, "... held down it closes no second one"); gAgain = NO; Goes(-ESC);
        CHECK(Goes(COMMAND) && gOverlay && Goes(-COMMAND), "another key goes on to iPadOS, the menu stays");
        gComposing = YES; CHECK(Goes(ESC) && gOverlay, "a word is put together by an input method: Esc is that one's"); gComposing = NO; Goes(-ESC);
        gField = [NSObject new]; CHECK(Goes(ESC) && gOverlay, "a text field in front has the typing: its own Esc"); gField = nil; Goes(-ESC);
        gList = YES; CHECK(Goes(ESC) && gOverlay, "Command-Tab's list is up: its key"); gList = NO; Goes(-ESC);
        if (lock) { gTyped = YES; CHECK(Goes(ESC) && gOverlay, "what iPadOS types goes to iPadOS"); gTyped = NO; Goes(-ESC); }
        gOverlay = nil;
    }
    gOverlay = @"the iPad's menu"; gOnIPad = YES; CHECK(Goes(ESC) && gOverlay, "a menu on the iPad, the keys not for that display: as before"); gOnIPad = NO; gOverlay = nil; Goes(-ESC);
    gTakes = NO; for (int lock = 0; lock < 2; lock++) { SDKeys(lock); CHECK(Goes(ESC) && Goes(-ESC), "nothing open: Esc goes on, down and up"); } gTakes = YES;
    CHECK(!Goes(ESC) && gAsked && !Goes(-ESC), "nothing in front of a window of ours: Esc is the window's, as before");
    // the other way round: an app in use there and nothing of ours open. Esc in its full-screen page, its rename or its dialog is the app's
    SDKeys(NO);
    CHECK(Goes(ESC) && !gAsked && Goes(-ESC), "an app in use there: Esc reaches it, down and up"); gAgain = YES; CHECK(Goes(ESC), "... held down too"); gAgain = NO; Goes(-ESC);
    gDMDispPanel = @"panel"; CHECK(Goes(ESC) && Goes(-ESC) && gDMDispPanel, "the settings panel is open, the app was clicked since: Esc is the app's, the panel stays"); gDMDispPanel = nil;
    gOverlay = @"menu"; CHECK(!Goes(ESC) && !Goes(-ESC) && Goes(ESC) && Goes(-ESC), "a menu closed by Esc: the next Esc is the app's again");
    gOverlay = @"menu"; CHECK(!Goes(ESC) && Goes(ESC) && Goes(-ESC), "... also when the first one's way up never came here");
    printf("test-scenedeskkeys: %d checks, %d failed\n", gRun, gBad);
    return gBad ? 1 : 0;
} }
