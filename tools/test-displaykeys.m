// test-displaykeys.m -- the keyboard while a window of ours is in use on another display (653), for test-displaykeys.sh: the window keys, the window API and
// Command-Q (statusbar/MSBDInputRouter.x, the real functions; the rules are the shared ones).
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#include "../common/QuitPurge.h"
#include "../statusbar/WindowAPIRule.h"
#include "../statusbar/WindowKeysRule.h"
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
@interface DMNativeWindow : NSObject @property (nonatomic, copy) NSString *title; - (void)close; @end
@interface DMFinderWindow : DMNativeWindow @end
@interface SBApplication : NSObject @property (nonatomic, copy) NSString *bundleIdentifier; @end @implementation SBApplication @end
static NSString *gDid;
@implementation DMNativeWindow - (void)close { gDid = [@"closed " stringByAppendingString:self.title]; } @end @implementation DMFinderWindow @end
enum { DMEngineNone = 0, DMEngineAerial };
static int gEngine; static int DMActiveEngine(void) { return gEngine; } static BOOL DMSMEngine(void) { return NO; }
static BOOL gWindowKeysOn = YES; static DMNativeWindow *gIPad, *gThere; static BOOL gDeskThere; static NSString *gTVApp;
static BOOL gDispDesk = YES, gExt15;
#define DM_DISPDESK gDispDesk
#define DM_EXT15 gExt15
static DMNativeWindow *DMNativeActiveApp(void) { return gIPad; }
static DMNativeWindow *MSBDDisplayWinActiveNow(void) { return gThere; }
static BOOL MSBDSceneDeskBarOurs(id v) { return gDeskThere; }
static NSString *MSBExt15KeyApp(void) { return gTVApp; }
static void MSBExt15CloseOnTV(NSString *b) { gDid = [@"closed on the TV " stringByAppendingString:b]; }
static BOOL MSBExt15KeyPlace(NSArray *s, BOOL prev, NSString *t) { return NO; }
static SBApplication *gFront; static SBApplication *DMActiveApp(void) { return gFront; } static SBApplication *MSBDQuitAppInUse(SBApplication *a) { return a; }
static void DMForceQuit(SBApplication *a) { gDid = [@"quit " stringByAppendingString:a.bundleIdentifier]; }
static NSString *DMWindowAPIBusyWhy(void) { return nil; } static BOOL DMAppNeedsFullScreen(NSString *b) { return NO; }
static void DMLog(NSString *s) {} static int gPosted; static int Post(const char *n) { gPosted++; return 0; }
#define notify_post Post
#define kMSBDModTapUsedNote "x"
#define DM_FEATURE_MARK(x) ((void)0)
static void DMNativeLayout(DMNativeWindow *w, NSString *n) { gDid = [NSString stringWithFormat:@"%@ at %@", w.title, n]; }
static void DMLayoutFrontWindow(NSString *n, NSString *why) { DMNativeWindow *w = gThere ?: gIPad; gDid = w ? [NSString stringWithFormat:@"%@ at %@", w.title, n] : [@"the app at " stringByAppendingString:n]; }
static void DMCenterFrontWindow(NSString *t) { gDid = @"the app at center"; } static void DMArrangeWindows(const char *const *s, int n, NSString *t) { gDid = @"apps arranged"; } static void DMWindowBackFromTile(NSString *t) { gDid = @"the app back"; }
static BOOL gStockBar; static BOOL DMStockBarPending(void) { return NO; } static BOOL DMBeingSwitchedOff(void) { return NO; } static BOOL DMCSRecording(void) { return NO; }
static int gKCYours; static BOOL MSBDKCYoursTakes(int *k, int c, unsigned long long m) { return NO; }
static BOOL DMQuitCommandTabVisible(void) { return NO; } static id DMSBManager(const char *c) { return nil; } static BOOL DMLockUp(id m) { return NO; } static BOOL DMCoverSheetShown(void) { return NO; } static BOOL DMSwitcherVisible(void) { return NO; } static BOOL DMGARefuses(NSString *w) { return NO; }
static id gOverlay; static void DMOverlayEscape(id x) {}
@interface UIKey : NSObject @property (nonatomic) long keyCode; @property (nonatomic, copy) NSString *charactersIgnoringModifiers; @property (nonatomic) unsigned long long modifierFlags; @end @implementation UIKey @end
@interface UIPress : NSObject @property (nonatomic, strong) UIKey *key; @end @implementation UIPress @end
#include "dk-real.inc"
static BOOL Quit(void) { UIPress *p = [UIPress new]; p.key = [UIKey new]; p.key.keyCode = 0x14; p.key.charactersIgnoringModifiers = @"q"; p.key.modifierFlags = 1 << 20; gDid = @"nothing"; usleep(260000); return DMSpringBoardTakesCmdQPresses([NSSet setWithObject:p]); }
static BOOL Tile(const char *slot) { gDid = @"nothing"; usleep(160000); for (size_t i = 0; i < kMSBDWinKeyRowCount; i++) if (kMSBDWinKeyRows[i].act.kind == kMSBDWinKeyActLayout && !strcmp(kMSBDWinKeyRows[i].act.slots[0], slot)) return DMWinKeysWanted() && DMWinKeyRun(i); return NO; }
int main(void) { @autoreleasepool {
    DMFinderWindow *f = [DMFinderWindow new], *pad = [DMFinderWindow new]; f.title = @"the display's Finder"; pad.title = @"the iPad's Finder"; DMNativeWindow *t = [DMNativeWindow new]; t.title = @"the display's TextEdit";
    SBApplication *vm = [SBApplication new], *mail = [SBApplication new]; vm.bundleIdentifier = @"com.utmapp.UTM"; mail.bundleIdentifier = @"com.example.mail";
    // the window keys
    gThere = f; Check(Tile("left") && [gDid isEqual:@"the display's Finder at left"], [NSString stringWithFormat:@"no engine, nothing of ours in use on the iPad: Left Half for the Finder window on the display (%@)", gDid]);
    gDid = @"nothing"; int st = MSBDKeyPilotLayoutV1("left"); Check(st == kMSBDWinAPIDispatched && [gDid isEqual:@"the display's Finder at left"], [NSString stringWithFormat:@"  ... the same by a custom shortcut (%d, %@)", st, gDid]);
    gThere = nil; gIPad = pad; Check(Tile("left") && [gDid isEqual:@"the iPad's Finder at left"], @"the iPad's Finder window in use: it goes left, as before");
    gIPad = nil; Check(!Tile("left") && [gDid isEqual:@"nothing"], @"no window of ours, no engine: the key goes on to the app, as before");
    gDispDesk = NO; gThere = f; Check(!Tile("left"), @"  ... also with no desktop of ours on the display"); gDispDesk = YES;
    // Command-Q
    gFront = vm; gThere = t; Check(Quit() && [gDid isEqual:@"closed the display's TextEdit"], [NSString stringWithFormat:@"a virtual machine in front on the iPad, TextEdit in use on the display: Command-Q closes TextEdit (%@)", gDid]);
    gThere = nil; Check(!Quit() && [gDid isEqual:@"nothing"], @"  ... the machine itself in use: the key is the machine's, as before");
    gDeskThere = YES; Check(Quit() && [gDid isEqual:@"nothing"], @"  ... the display's desktop in use: Finder does not quit, and the machine does not get the key"); gDeskThere = NO;
    gDispDesk = NO; gExt15 = YES; gTVApp = @"com.example.notes"; Check(Quit() && [gDid isEqual:@"closed on the TV com.example.notes"], [NSString stringWithFormat:@"  ... iPadOS 15, an app in use on the TV: that one closes (%@)", gDid]); gExt15 = NO; gDispDesk = YES;
    gFront = mail; Check(Quit() && [gDid isEqual:@"quit com.example.mail"], @"an app on the iPad: it quits, as before");
    printf(fails ? "test-displaykeys: %d FAILED\n" : "test-displaykeys: all rows pass\n", fails); return fails ? 1 : 0;
} }
