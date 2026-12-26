// test-menucmdq.m -- Command-Q in an app while a menu of the bar is open (649), for test-menucmdq.sh: the app's real key hook (appbridge/AppBridge.x)
// with the real menu keys (common/MenuKeys.h) and the real rule for Command-Q (common/QuitPurge.h).
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#include "../common/MenuKeys.h"
#include "../common/QuitPurge.h"
#define kMSBDCSRecordingNote "recording"   // (CustomShortcuts.h: a shortcut being typed in Settings; never here)
static int fails;
static void Check(NSString *got, NSString *want, NSString *what) { BOOL ok = [got isEqual:want]; printf("%s  %s%s\n", ok ? "PASS" : "FAIL", what.UTF8String, ok ? "" : [NSString stringWithFormat:@" (got %@, wanted %@)", got, want].UTF8String); if (!ok) fails++; }
enum { UIKeyModifierCommand = 1 << 20, UIKeyModifierControl = 1 << 18, UIKeyModifierAlternate = 1 << 19 };
@interface Key : NSObject @property (nonatomic) long long _keyCode, _modifierFlags; @property (nonatomic) BOOL _isKeyDown, _isARepeat; @property (nonatomic, copy) NSString *_unmodifiedInput; @end @implementation Key @end
static NSMutableArray<NSString *> *gSaid; static BOOL gMenu, gKeeps, gShortcut;
static int Post(const char *n) { [gSaid addObject:!strcmp(n, MSBD_MENU_ESC) ? @"menu closes" : !strcmp(n, kMSBDQuitFromAppNote) ? @"app quits" : @(n)]; if (!strcmp(n, MSBD_MENU_ESC)) gMenu = NO; return 0; }
#define notify_post Post
static BOOL MABInSpringBoard(void) { return NO; }
static BOOL MABCSTakesKey(int c, BOOL d, long long m) { return gShortcut && c == 0x14; }
static int MABMenuHasKeys(void) { return gMenu; }
static BOOL MABAppKeepsCmdQ(void) { return gKeeps; }
static int gMABCSRecToken, gMABCmdQYoursToken; static CFTimeInterval gMABCmdQDownAt = -100.0; static int gMABCmdQDownCode = -1;
static uint64_t MABCSState(int *t, const char *n) { return 0; }
static uint64_t gYours = kMSBDQuitStateListening;   // (SpringBoard's part is there, and nothing of the person's own is on Command-Q)
static uint64_t MABQuitReadState(int *t, const char *n) { return gYours; }
static void MABMenusChanged(void) {}
static void MABSpotlightEsc(void) {}
static BOOL MABEscEndsTypingNow(void) { return NO; }
static BOOL gMABEscSwallowRelease;
static MSBDMenuKeyHeld gMABMenuHeld;
static void Orig(id s, SEL c, id e) { [gSaid addObject:[NSString stringWithFormat:@"app gets %llx %@", [e _keyCode], [e _isKeyDown] ? @"down" : @"up"]]; }
static void (*oMABHandleKeyUIEvent)(id, SEL, id) = Orig;
#include "mq-real.inc"
static void Send(int code, long long m, BOOL down) { Key *k = [Key new]; k._keyCode = code; k._modifierFlags = m; k._isKeyDown = down; hMABHandleKeyUIEvent(nil, NULL, k); }
static NSString *Press(int code, long long m) { gSaid = [NSMutableArray array]; Send(code, m, YES); Send(code, m, NO); return gSaid.count ? [gSaid componentsJoinedByString:@", "] : @"nothing"; }
// the same with what the key types in the layout in use (770); again: the repeats of a key that is held
static void Types(int code, NSString *plain, BOOL down, BOOL again) { Key *k = [Key new]; k._keyCode = code; k._modifierFlags = UIKeyModifierCommand; k._isKeyDown = down; k._isARepeat = again; k._unmodifiedInput = plain; hMABHandleKeyUIEvent(nil, NULL, k); }
static NSString *Said(void) { return gSaid.count ? [gSaid componentsJoinedByString:@", "] : @"nothing"; }
static NSString *Layout(int code, NSString *plain) { gSaid = [NSMutableArray array]; Types(code, plain, YES, NO); Types(code, plain, NO, NO); return Said(); }
int main(void) {
    @autoreleasepool {
        Check(Layout(0x14, @"a"), @"app gets 14 down, app gets 14 up", @"French keyboard, Command-A (on the place of a US Q): Select All, the app's; nothing quits (770)");
        Check(Layout(0x04, @"q"), @"app quits", @"  ... Command-Q there (on the place of a US A): it quits, and its way up is not the app's");
        Check(Layout(0x14, @"f"), @"app gets 14 down, app gets 14 up", @"Turkish F keyboard, Command-F: Find, the app's");
        Check(Layout(0x14, @"Q"), @"app quits", @"US keyboard with Caps Lock: Command-Q quits");
        Check(Layout(0x14, @"й"), @"app quits", @"Russian keyboard: Command and the key on Q's place quits, as before");
        Check(Layout(0x14, @"/"), @"app quits", @"Hebrew keyboard, whose sign / stands there: the same");
        Check(Layout(0x14, nil), @"app quits", @"what the key types not read: its place counts, as before");
        Check(Layout(0x14, @"'"), @"app gets 14 down, app gets 14 up", @"Dvorak, Command-apostrophe: the app's");
        Check(Layout(0x2F, @"^"), @"app gets 2f down, app gets 2f up", @"a dead key: the app's");
        gSaid = [NSMutableArray array]; Types(0x14, @"q", NO, NO); Check(Said(), @"app gets 14 up", @"a way up without a press of ours: the app's");
        gSaid = [NSMutableArray array]; Types(0x14, @"q", YES, NO); for (int i = 0; i < 4; i++) Types(0x14, @"q", YES, YES); Types(0x14, @"q", NO, NO); Check(Said(), @"app quits", @"Command-Q held: one quit, its repeats and its way up go nowhere");
        gSaid = [NSMutableArray array]; for (int i = 0; i < 3; i++) Types(0x14, @"q", YES, YES); Types(0x14, @"q", NO, NO); Check(Said(), @"nothing", @"held on into the next app: that one stays, and gets none of it");
        Check(Press(0x14, UIKeyModifierCommand), @"app quits", @"Command-Q in an app: it quits, as before");
        gMenu = YES; Check(Press(0x14, UIKeyModifierCommand), @"menu closes, app quits", @"with a menu of the bar open: the menu closes and the app quits, as on a Mac");
        Check(Press(0x04, 0), @"app gets 4 down, app gets 4 up", @"  ... the next key is the app's again");
        gMenu = YES; Check(Press(0x14, 0), @"nothing", @"a plain q with a menu open: nothing, the app does not get it, as before");
        Check(Press(0x29, 0), @"menu closes", @"Esc closes the menu, as before");
        gMenu = YES; Check(Press(0x1A, UIKeyModifierCommand), @"nothing", @"another Command key with a menu open: nothing, as before");
        gKeeps = YES; Check(Press(0x14, UIKeyModifierCommand), @"nothing", @"an app that keeps Command-Q for itself: the menu takes it, as before"); gMenu = NO;
        Check(Press(0x14, UIKeyModifierCommand), @"app gets 14 down, app gets 14 up", @"  ... without a menu the app gets it, as before"); gKeeps = NO;
        gYours = 0; gMenu = YES; Check(Press(0x14, UIKeyModifierCommand), @"nothing", @"with the status bar part switched off: the menu takes it, as before"); gYours = kMSBDQuitStateListening;
        gShortcut = gMenu = YES; Check(Press(0x14, UIKeyModifierCommand), @"nothing", @"a shortcut of the person's own on that key goes first, as before");
        printf(fails ? "test-menucmdq: %d FAILED\n" : "test-menucmdq: all rows pass\n", fails);
        return fails ? 1 : 0;
    }
}
