// test-displayrelink.m -- see test-displayrelink.sh. The cable TV relink (fixes after 1.8.7.9, B4): the real per-display layer of SpringBoard's status
// bar part (statusbar/DisplayPrefs.h, with common/DisplayPrefs.h and common/DisplayIdentity.h) or of its Dock part (dock/DisplayPrefs.h, built with
// -DRELINK_DOCK), run on stand-ins -- UIScreen (the iPad's and a TV's three screens: AirPlay[2-n], its noninteractive one, its shell UI one with
// SpringBoard's window scene), its display configuration (hardwareIdentifier, deviceName, name, isExternal) and CADisplay (uniqueId, deviceName,
// name, productName, the preferred mode, the modes, isOverscanned) as read on iPadOS 16 and 18 (release-1.8.7.md, the 1.8.4 regression notes)
// -- against a scratch displays domain in the Mac's own cfprefsd. A cable replug is a new id with the same reads (iPadOS 16, 12 Nov: 7 ids in one night).
// -DRELINK_BEFORE: the code before the fix (no relink functions; Apple's ids map to themselves): its replug checks fail.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <notify.h>
#include <stdio.h>
#include <string.h>

// ---- UIKit stand-ins (no UIKit here): only what the layer uses -------------------------------------------------------------------------------------
@class UIWindowScene;
@interface UIScreen : NSObject
@property (nonatomic) CGRect bounds;
@property (nonatomic) CGFloat scale;
@property (nonatomic, strong) id displayConfiguration;
+ (NSArray<UIScreen *> *)screens;
+ (UIScreen *)mainScreen;
@end
@interface UIScene : NSObject
@end
@interface UIWindowScene : UIScene
@property (nonatomic, strong) UIScreen *screen;
@end
@interface UIView : NSObject
@property (nonatomic, strong) id window;
@end
@interface UIWindow : UIView
@property (nonatomic, strong) UIWindowScene *windowScene;
@property (nonatomic, strong) UIScreen *screen;
@end
@interface UIApplication : NSObject
+ (UIApplication *)sharedApplication;
@property (nonatomic, strong) NSSet<UIScene *> *connectedScenes;
@end
static NSString *const UIScreenDidConnectNotification = @"UIScreenDidConnectNotification";
static NSString *const UIScreenDidDisconnectNotification = @"UIScreenDidDisconnectNotification";
static NSString *const UIScreenModeDidChangeNotification = @"UIScreenModeDidChangeNotification";
static NSString *const UISceneWillConnectNotification = @"UISceneWillConnectNotification";
static NSString *const UISceneDidDisconnectNotification = @"UISceneDidDisconnectNotification";

static NSMutableArray<UIScreen *> *gScreens;
static UIScreen *gMainScreen;
static NSMutableArray *gCADs;
static NSMutableSet<UIScene *> *gScenes;
static int gScreensAsked;
@implementation UIScreen
+ (NSArray<UIScreen *> *)screens { gScreensAsked++; return [gScreens copy]; }
+ (UIScreen *)mainScreen { return gMainScreen; }
@end
@implementation UIScene
@end
@implementation UIWindowScene
@end
@implementation UIView
@end
@implementation UIWindow
@end
@implementation UIApplication
+ (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [UIApplication new]; a.connectedScenes = [gScenes copy]; return a; }
@end

// ---- FrontBoard's display configuration and CoreAnimation's CADisplay, as read ------------------------------------------------------------------
@interface TConfig : NSObject
@property (nonatomic, copy) NSString *hardwareIdentifier, *deviceName, *name;
@property (nonatomic, getter=isExternal) BOOL external;
@property (nonatomic, strong) id identity;
@end
@implementation TConfig
@end
@interface TMode : NSObject
@property (nonatomic) unsigned long width, height;
@end
@implementation TMode
@end
// (a display as CoreAnimation lists it; CADisplay's own +displays answers these: QuartzCore is loaded on the Mac too, TInstallDisplays)
@interface TCADisplay : NSObject
@property (nonatomic, copy) NSString *uniqueId, *deviceName, *name, *productName;
@property (nonatomic, strong) TMode *currentMode, *preferredMode;
@property (nonatomic, strong) NSArray *availableModes;
@property (nonatomic, getter=isOverscanned) BOOL overscanned;
@end
@implementation TCADisplay
@end
static void TInstallDisplays(void) {
    IMP imp = imp_implementationWithBlock(^NSArray *(id me) { return [gCADs copy]; });
    Class c = objc_getClass("CADisplay");
    if (!c) { c = objc_allocateClassPair([NSObject class], "CADisplay", 0); objc_registerClassPair(c); }
    Method m = class_getClassMethod(c, @selector(displays));
    if (m) method_setImplementation(m, imp); else class_addMethod(object_getClass(c), @selector(displays), imp, "@16@0:8");
}
// (a CADisplay that does not answer isOverscanned: its fingerprint is not read)
@interface TCADisplayNoOverscan : NSObject
@property (nonatomic, copy) NSString *uniqueId, *deviceName, *name, *productName;
@property (nonatomic, strong) TMode *currentMode, *preferredMode;
@property (nonatomic, strong) NSArray *availableModes;
@end
@implementation TCADisplayNoOverscan
@end

// ---- what the part has from StatusBar.x / Dock.x -----------------------------------------------------------------------------------------------
__attribute__((unused)) static BOOL gDMInCtor = NO;
static NSMutableArray<NSString *> *gLog;
static void TLog(NSString *s) { if (!gLog) gLog = [NSMutableArray array]; [gLog addObject:s]; if (getenv("RELINK_LOG")) printf("   log: %s\n", s.UTF8String); }
#if DEBUG
#define DMLog(...) TLog(__VA_ARGS__)
#else
#define DMLog(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)   // (as the parts' release DMLog)
#endif
#define DM_FEATURE_MARK(x) do {} while (0)

#ifdef RELINK_DOCK
#include "../dock/DisplayPrefs.h"
#else
#include "../statusbar/DisplayPrefs.h"
#endif
#ifdef RELINK_BEFORE
static NSString *DMDispRelinkedTo(NSString *read) { return read; }   // (before the fix: Apple's id is the display's key)
#endif

// ---- the test --------------------------------------------------------------------------------------------------------------------------------------
static int gPass, gFail;
static void Check(BOOL ok, NSString *what) { if (ok) gPass++; else gFail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static CFStringRef Dom(void) { return CFSTR(MSBD_DISP_DOMAIN); }
static NSDictionary *All(void) {
    CFPreferencesSynchronize(Dom(), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSDictionary *a = CFBridgingRelease(CFPreferencesCopyMultiple(NULL, Dom(), kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return [a isKindOfClass:[NSDictionary class]] ? a : @{};
}
static void Set(NSString *k, id v) {
    CFPreferencesSetValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, Dom(), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(Dom(), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static void Wipe(void) {
    NSArray *keys = CFBridgingRelease(CFPreferencesCopyKeyList(Dom(), kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    if ([keys isKindOfClass:[NSArray class]] && keys.count) CFPreferencesSetMultiple(NULL, (__bridge CFArrayRef)keys, Dom(), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(Dom(), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static NSDictionary *Info(NSString *d) { id i = All()[[d stringByAppendingString:@"/info"]]; return [i isKindOfClass:[NSDictionary class]] ? i : nil; }
static int Remembered(void) { int n = 0; for (NSString *k in All()) if ([k hasSuffix:@"/info"]) n++; return n; }
static int LogCount(NSString *part) { int n = 0; for (NSString *l in gLog) if ([l rangeOfString:part].location != NSNotFound) n++; return n; }

// The iPad alone: its own screen (no hardwareIdentifier, isExternal NO), its LCD, an idle "Wireless" CADisplay with no id (every iPad lists some).
static UIScreen *gTVShell;   // (the TV's shell UI screen, where SpringBoard's window scene is)
static NSArray<UIScreen *> *gTVScreens;
static void IPadAlone(void) {
    if (!gMainScreen) {
        gMainScreen = [UIScreen new]; gMainScreen.bounds = CGRectMake(0, 0, 1024, 768); gMainScreen.scale = 2;
        TConfig *c = [TConfig new]; c.deviceName = @"primary"; c.name = @"LCD"; c.external = NO; gMainScreen.displayConfiguration = c;
    }
    TCADisplay *lcd = [TCADisplay new]; lcd.deviceName = @"primary"; lcd.name = @"LCD";
    TCADisplay *idle = [TCADisplay new]; idle.deviceName = @"wireless1"; idle.name = @"Wireless-1";
    gScreens = [NSMutableArray arrayWithObject:gMainScreen];
    gCADs = [NSMutableArray arrayWithObjects:lcd, idle, nil];
    UIWindowScene *ms = [UIWindowScene new]; ms.screen = gMainScreen;
    gScenes = [NSMutableSet setWithObject:ms];
    gTVShell = nil; gTVScreens = nil;
}
static NSArray *Modes(int n) { NSMutableArray *a = [NSMutableArray array]; for (int i = 0; i < n; i++) [a addObject:[TMode new]]; return a; }
static TMode *Mode(unsigned long w, unsigned long h) { TMode *m = [TMode new]; m.width = w; m.height = h; return m; }
enum { kCable = 0, kCable720, kAirPlay, kUSBC, kCableNoModes, kCableNoPref, kCableNoOverscan, kCableOneMore };
// A TV connected with the id `uid` (the iPad's own screen stays): CADisplay and configuration as read for that route, its three UIScreens.
static void TV(NSString *uid, int kind) {
    IPadAlone();
    BOOL usbc = kind == kUSBC;
    id cad = kind == kCableNoOverscan ? [TCADisplayNoOverscan new] : [TCADisplay new];
    [cad setUniqueId:uid]; [cad setDeviceName:usbc ? @"external-0" : @"wireless0"]; [cad setName:usbc ? @"TVOut" : @"Wireless"];
    [cad setProductName:usbc ? @"SAMSUNG" : nil];
    unsigned long w = usbc ? 3840 : kind == kCable720 ? 1280 : 1920, h = usbc ? 2160 : kind == kCable720 ? 720 : 1080;
    [cad setCurrentMode:Mode(w, h)];
    [cad setPreferredMode:kind == kCableNoPref ? Mode(0, 0) : Mode(w, h)];
    [cad setAvailableModes:Modes(usbc ? 199 : kind == kAirPlay ? 1 : kind == kCableNoModes ? 0 : kind == kCableOneMore ? 7 : 6)];
    if ([cad isKindOfClass:[TCADisplay class]]) [(TCADisplay *)cad setOverscanned:kind != kAirPlay && !usbc];
    [gCADs insertObject:cad atIndex:1];
    TConfig *c = [TConfig new]; c.hardwareIdentifier = uid; c.deviceName = [cad deviceName]; c.name = [cad name]; c.external = YES;
    UIScreen *a = [UIScreen new], *n = [UIScreen new], *shell = [UIScreen new];
    a.bounds = n.bounds = CGRectMake(0, 0, w, h); a.scale = n.scale = 1;
    shell.bounds = CGRectMake(0, 0, w / 2, h / 2); shell.scale = 2;
    a.displayConfiguration = n.displayConfiguration = shell.displayConfiguration = c;
    [gScreens addObjectsFromArray:@[a, n, shell]];
    UIWindowScene *sc = [UIWindowScene new]; sc.screen = shell; [gScenes addObject:sc];
    gTVShell = shell; gTVScreens = @[a, n, shell];
}
static NSString *KeyNow(void) { return gTVShell ? DMDispKeyOfScreen(gTVShell) : nil; }
static BOOL AllScreensKey(NSString *k) { for (UIScreen *s in gTVScreens) if (![DMDispKeyOfScreen(s) isEqualToString:k]) return NO; return gTVScreens.count == 3; }

#ifndef RELINK_DOCK
static void Update(void) { DMDispRegistryUpdate(@"test"); }
// A respring: every in-memory state of the part gone, the domain as it is (the TV still connected, the same id).
static void Respring(void) {
    gDMDispScreenKeys = nil; gDMDispCache = nil; gDMDispConnected = nil;
#ifndef RELINK_BEFORE
    gDMDispInfos = nil; gDMDispRelinked = nil;
#endif
    DMDispReload();
}
static void Replug(NSString *uid, int kind) { IPadAlone(); Update(); TV(uid, kind); }
static NSArray *Connected(void) { id c = All()[@"connected"]; return [c isKindOfClass:[NSArray class]] ? c : @[]; }
static NSString *FPOf(NSString *d) { id f = Info(d)[@"fp"]; return [f isKindOfClass:[NSString class]] ? f : nil; }
static NSArray *IdsOf(NSString *d) { id i = Info(d)[@"ids"]; return [i isKindOfClass:[NSArray class]] ? i : nil; }
#define CABLE_FP @"encoded|Wireless|1920x1080|6|1"

static void RunStatusBar(void) {
    Wipe(); IPadAlone(); DMDispReload();
#ifndef RELINK_BEFORE
    // ---- the rule, plain C (common/DisplayPrefs.h) -----------------------------------------------------------------------------------------------
    char fp[128];
    Check(MSBDDispFingerprint(fp, sizeof fp, "encoded", "Wireless", 1920, 1080, 6, 1) && !strcmp(fp, "encoded|Wireless|1920x1080|6|1"),
          @"fingerprint: the cable TV as read on iPadOS 16 (route|name|preferred mode|modes|overscanned)");
    Check(MSBDDispFingerprint(fp, sizeof fp, "direct", "SAMSUNG", 3840, 2160, 199, 0) && !strcmp(fp, "direct|SAMSUNG|3840x2160|199|0"), @"  ... a 4K TV on iPadOS 18 over USB-C");
    Check(MSBDDispFingerprint(fp, sizeof fp, "encoded", "Wireless", 1920, 1080, 1, 0) == 0 && !fp[0], @"  ... none for a display that lists one mode (an AirPlay stream: two receivers would read the same)");
    Check(!MSBDDispFingerprint(fp, sizeof fp, "encoded", "Wireless", 0, 1080, 6, 1) && !MSBDDispFingerprint(fp, sizeof fp, "encoded", "Wireless", 1920, 1080, 0, 1)
          && !MSBDDispFingerprint(fp, sizeof fp, "encoded", "Wireless", 1920, 1080, 6, -1) && !MSBDDispFingerprint(fp, sizeof fp, "encoded", "Wireless", 1920, 1080, 6, 2),
          @"  ... none when a part was not read (no preferred mode, no modes, overscan unknown or not 0 / 1)");
    Check(MSBDDispFingerprint(fp, sizeof fp, NULL, "A|B\tC", 640, 480, 2, 0) && !strcmp(fp, "-|A/B C|640x480|2|0"), @"  ... no route reads \"-\"; a '|' in the name '/', a control character a space");
    Check(MSBDDispFingerprint(fp, 20, "encoded", "Wireless", 1920, 1080, 6, 1) == 0 && !fp[0], @"  ... none when it does not fit");
    MSBDDispKnown k3[3] = { { "u-A", "x", 0 }, { "u-B", "y", 0 }, { "u-C", NULL, 0 } };
    Check(MSBDDispRelinkPick(k3, 3, "y") == 1, @"relink: the one remembered display not connected with that fingerprint");
    Check(MSBDDispRelinkPick(k3, 3, "z") == -1 && MSBDDispRelinkPick(k3, 3, "") == -1 && MSBDDispRelinkPick(k3, 3, NULL) == -1, @"  ... none: a new display (no fingerprint read: none either)");
    MSBDDispKnown k2[2] = { { "u-A", "x", 0 }, { "u-B", "x", 0 } };
    Check(MSBDDispRelinkPick(k2, 2, "x") == -1, @"  ... two read the same: a new display, never a guess");
    k2[0].connected = 1;
    Check(MSBDDispRelinkPick(k2, 2, "x") == 1, @"  ... one of them connected now: the other");
    k2[1].connected = 1;
    Check(MSBDDispRelinkPick(k2, 2, "x") == -1, @"  ... both connected: none (a display on screen is never taken)");
    NSDictionary *mapIn = @{ @"u-P/info": @{ @"ids": @[@"u-Q", @"u-S", @"u-P", @"any", @7] }, @"u-R/info": @{ @"ids": @[@"u-Q", @"u-T"] }, @"u-S/info": @{}, @"u-T": @{} };
    NSDictionary *map = MSBDDispRelinkMap(mapIn);
    Check(map.count == 1 && [map[@"u-T"] isEqualToString:@"u-R"], [NSString stringWithFormat:@"the registry's relink map: an id two displays name goes to neither, one with a record of its own stays its own, no self, no \"any\" or non-string (got %@)", map]);
#endif

    // ---- the bug: the cable TV, set up, unplugged and plugged in again (a new id) ----------------------------------------------------------------
    TV(@"678B93CE-0001", kCable);
    Check([KeyNow() isEqualToString:@"u-678B93CE-0001"], @"the cable TV's first connect: a new display by its id");
    Update();
#ifndef RELINK_BEFORE
    Check([FPOf(@"u-678B93CE-0001") isEqualToString:CABLE_FP] && !IdsOf(@"u-678B93CE-0001"), @"  ... remembered with its fingerprint as read, no ids taken for it");
#endif
    Check(MSBDDispStoreRename(@"u-678B93CE-0001", @"Living Room"), @"the user names it (Settings > Displays)");
    Set(@"u-678B93CE-0001/msb/menuBarSize", @2); Set(@"u-678B93CE-0001/dock/dockIconSize", @0.7); DMDispReload();
    NSNumber *first = Info(@"u-678B93CE-0001")[@"firstSeen"]; (void)first;
    Replug(@"8F660BBC-0002", kCable);
    Check([Connected() count] == 0, @"  ... a replug (unplugged: the registry's connected list empty; plugged in: a new id from iPadOS)");
    NSString *k = KeyNow();
    Check([k isEqualToString:@"u-678B93CE-0001"] && AllScreensKey(@"u-678B93CE-0001"), [NSString stringWithFormat:@"the new id is the remembered TV again at its first key, on all three of its screens (got %@)", k]);
    Check(DMDispNumForKey(k, "msb", "menuBarSize", -1.0, 0.0, 2.0) == 2.0, @"  ... its own Menu Bar Size at the first ask after the connect (the TV's bar is made then and holds it)");
    Update();
    Check([Connected() isEqualToArray:@[@"u-678B93CE-0001"]] && !Info(@"u-8F660BBC-0002") && Remembered() == 1, @"  ... the registry: that display connected, no new display remembered for the new id");
#ifndef RELINK_BEFORE
    Check([IdsOf(@"u-678B93CE-0001") isEqualToArray:@[@"u-8F660BBC-0002"]] && [FPOf(@"u-678B93CE-0001") isEqualToString:CABLE_FP] && [Info(@"u-678B93CE-0001")[@"firstSeen"] isEqual:first],
          @"  ... the new id kept in its info (ids), its fingerprint and first time seen unchanged");
#endif
#if DEBUG
    Check(LogCount(@"u-8F660BBC-0002 is u-678B93CE-0001 again: relinked") == 1, @"  ... logged once");
#endif
    Check(All()[@"u-678B93CE-0001/msb/menuBarSize"] && [All()[@"u-678B93CE-0001/dock/dockIconSize"] doubleValue] == 0.7 && [DMDispRelinkedTo(@"u-8F660BBC-0002") isEqualToString:@"u-678B93CE-0001"],
          @"  ... its own settings kept; Apple's list of displays (SpringBoard's names, More Space) maps the new id to it");
    // a respring with the TV connected: no memory left, the id as it is, and its fingerprint not readable now: the kept id decides
    [(TCADisplay *)gCADs[1] setAvailableModes:@[]];
    Respring();
    Check([KeyNow() isEqualToString:@"u-678B93CE-0001"], @"after a respring the same id is still that display (the registry's ids, not a new reading)");
    [(TCADisplay *)gCADs[1] setAvailableModes:Modes(6)];
    // ten more replugs
    NSMutableArray *last = [NSMutableArray array];
    for (int i = 3; i <= 12; i++) {
        NSString *uid = [NSString stringWithFormat:@"19F08B5F-%04d", i];
        Replug(uid, kCable);
        BOOL ok = [KeyNow() isEqualToString:@"u-678B93CE-0001"];
        Update();
        if (!ok || ![Connected() isEqualToArray:@[@"u-678B93CE-0001"]]) { Check(NO, [NSString stringWithFormat:@"replug %d: the same display again", i]); break; }
        [last addObject:[@"u-" stringByAppendingString:uid]];
    }
    Check([MSBDDispStoreName(All(), @"u-678B93CE-0001") isEqualToString:@"Living Room"] && [Info(@"u-678B93CE-0001")[@"name"] isEqualToString:@"Wireless"], @"the user's name is still there after a respring and ten more replugs, iPadOS's own beside it");
    Check(DMDispHasOwn(All(), @"u-678B93CE-0001", nil), @"  ... and it is something of the user's own (the 9th display pushes out a plain one first)");
    Check(last.count == 10 && Remembered() == 1 && DMDispNumForKey(KeyNow(), "msb", "menuBarSize", -1.0, 0.0, 2.0) == 2.0, @"ten more replugs: still one display remembered, its own settings at each");
#ifndef RELINK_BEFORE
    Check(last.count == 10 && [IdsOf(@"u-678B93CE-0001") isEqualToArray:[last subarrayWithRange:NSMakeRange(2, 8)]], @"  ... its ids: the 8 newest, the newest last (the registry stays bounded)");
    // ---- two TVs of one series: the same name and modes, another size in the id (587, 1.9.5.2) --------------------------------------------------------
#define TV55 @"4C2D0F11-0000-0000-011E-010380794478"
#define TV65 @"4C2DFF71-0000-0000-0120-0103808E5078"
#define TV65B @"4C2D0372-0000-0000-0120-0103808E5078"
    Wipe(); IPadAlone(); DMDispReload(); TV(TV55, kUSBC); Update();
    Check(MSBDDispStoreRename(@"u-" TV55, @"Bedroom"), @"a 55-inch TV over USB-C, named Bedroom");
    Replug(TV65, kUSBC); Update();
    Check([KeyNow() isEqualToString:@"u-" TV65] && Remembered() == 2 && !IdsOf(@"u-" TV55), @"  ... then a 65-inch one of the same series: a new display, not that one again");
    Check([MSBDDispStoreName(All(), @"u-" TV65) isEqualToString:@"SAMSUNG"] && [MSBDDispStoreSize(@"u-" TV65) isEqualToString:@"65-inch"] && [MSBDDispStoreName(All(), @"u-" TV55) isEqualToString:@"Bedroom"], @"  ... with its own name and size; Bedroom stays the first one's");
    Replug(TV55, kUSBC); Update(); Replug(TV65, kUSBC); Update();
    Check([KeyNow() isEqualToString:@"u-" TV65] && Remembered() == 2, @"  ... each itself again when they are connected in turn");
    Replug(TV65B, kUSBC);
    Check([KeyNow() isEqualToString:@"u-" TV65], @"the 65-inch one with another model number (its other input), size and year the same: still that TV");
    // an earlier version took the 65-inch one for the 55-inch one and kept its id there
    IPadAlone(); Update(); Wipe();
    Set(@"u-" TV55 @"/info", @{ @"name": @"SAMSUNG", @"px": @"3840x2160", @"route": @"direct", @"fp": @"direct|SAMSUNG|3840x2160|199|0", @"ids": @[@"u-" TV65, @"u-678B93CE-0001"], @"firstSeen": @1, @"lastSeen": @2 });
    DMDispReload(); TV(TV65, kUSBC); Update();
    Check([KeyNow() isEqualToString:@"u-" TV65] && Info(@"u-" TV65) && [Connected() isEqualToArray:@[@"u-" TV65]], @"two TVs an earlier version made one display: two again at the next connect");
    Check([MSBDDispRelinkMap(All()) isEqualToDictionary:@{ @"u-678B93CE-0001": @"u-" TV55 }], @"  ... an id that says nothing of its display stays where it was");
    Wipe(); IPadAlone(); DMDispReload(); TV(@"678B93CE-0001", kCable); Update();
    // ---- never a guess ---------------------------------------------------------------------------------------------------------------------------
    // two remembered displays that read the same (720p over the cable), neither connected: a third with that reading is a new display
    IPadAlone(); Update();
    Set(@"u-AAAA0720-0001/info", @{ @"fp": @"encoded|Wireless|1280x720|6|1", @"lastSeen": @1 }); Set(@"u-BBBB0720-0002/info", @{ @"fp": @"encoded|Wireless|1280x720|6|1", @"lastSeen": @2 });
    DMDispReload(); TV(@"CCCC0720-0003", kCable720);
    Check([KeyNow() isEqualToString:@"u-CCCC0720-0003"], @"two remembered displays read the same: a new display (never a guess)");
    Update();
    Check(Info(@"u-CCCC0720-0003") && !IdsOf(@"u-AAAA0720-0001") && !IdsOf(@"u-BBBB0720-0002"), @"  ... remembered as one of its own; neither of the two takes its id");
    // the match connected now: a second display with that reading (two external displays at once) is not it
    IPadAlone(); Update(); TV(@"678B93CE-0001", kCable);
    NSArray *tv1 = gTVScreens; UIScreen *shell1 = gTVShell;
    TV(@"FFFF0001-0099", kCable); [gScreens addObjectsFromArray:tv1];
    { UIWindowScene *sc = [UIWindowScene new]; sc.screen = shell1; [gScenes addObject:sc]; }
    Check([KeyNow() isEqualToString:@"u-FFFF0001-0099"] && [DMDispKeyOfScreen(shell1) isEqualToString:@"u-678B93CE-0001"], @"the matching display connected now: a second one that reads the same is a new display");
    Update();
    Check([Info(@"u-678B93CE-0001")[@MSBD_DISP_WITH_KEY] isEqual:@[@"u-FFFF0001-0099"]] && [Info(@"u-FFFF0001-0099")[@MSBD_DISP_WITH_KEY] isEqual:@[@"u-678B93CE-0001"]], @"  ... two at once: each keeps that they are two");
    MSBDDispStoreForget(@"u-FFFF0001-0099"); IPadAlone(); Update();
    Check([Info(@"u-678B93CE-0001")[@MSBD_DISP_WITH_KEY] count] == 1, @"  ... and keeps it after that");
    MSBDDispStoreForget(@"u-FFFF0001-0099");
    // not read: no relink
    int kinds[3] = { kCableNoModes, kCableNoPref, kCableNoOverscan }; NSString *what[3] = { @"no modes", @"no preferred mode", @"no isOverscanned" };
    for (int i = 0; i < 3; i++) {
        IPadAlone(); Update(); TV([NSString stringWithFormat:@"EEEE0000-000%d", i], kinds[i]);
        Check([KeyNow() isEqualToString:[NSString stringWithFormat:@"u-EEEE0000-000%d", i]], [NSString stringWithFormat:@"its fingerprint not read (%@): its own id, no relink", what[i]]);
    }
    // a known id is its own display, even when another remembered one reads the same
    IPadAlone(); Update();
    Set(@"u-4C2DFF71-0000-0000-0120-0103808E5078/info", @{ @"fp": @"direct|SAMSUNG|3840x2160|199|0", @"lastSeen": @3 });
    Set(@"u-4C2D0372-0000-0000-0120-0103808E5078/info", @{ @"fp": @"direct|SAMSUNG|3840x2160|200|0", @"lastSeen": @3 }); DMDispReload();
    TV(@"4C2D0372-0000-0000-0120-0103808E5078", kUSBC);
    Check([KeyNow() isEqualToString:@"u-4C2D0372-0000-0000-0120-0103808E5078"], @"USB-C: a display known by its id stays itself, also when it reads now as another remembered one does");
    Update(); IPadAlone(); Update();
    Check([MSBDDispStoreJoin(@"u-4C2DFF71-0000-0000-0120-0103808E5078", @"u-4C2D0372-0000-0000-0120-0103808E5078") isEqualToString:@"u-4C2D0372-0000-0000-0120-0103808E5078"], @"  ... the user says both are one TV: the one connected last stays");
    TV(@"4C2DFF71-0000-0000-0120-0103808E5078", kUSBC);
    Update();
    Check([KeyNow() isEqualToString:@"u-4C2D0372-0000-0000-0120-0103808E5078"] && !Info(@"u-4C2DFF71-0000-0000-0120-0103808E5078"), @"  ... connected with its other id: that display, no new one");
    // AirPlay: one mode, no fingerprint: a second receiver is its own display, the first keeps its id
    IPadAlone(); Update(); TV(@"10B7520E-11AD-4AEA-9D27-9E853690788F", kAirPlay); Update();
    Check(Info(@"u-10B7520E-11AD-4AEA-9D27-9E853690788F") && !FPOf(@"u-10B7520E-11AD-4AEA-9D27-9E853690788F"), @"AirPlay (one mode): remembered with no fingerprint");
    IPadAlone(); Update(); TV(@"A0A0A0A0-0000-0000-0000-00000000AA02", kAirPlay);
    Check([KeyNow() isEqualToString:@"u-A0A0A0A0-0000-0000-0000-00000000AA02"], @"  ... another AirPlay receiver that reads the same is its own display, never relinked");
    Update(); IPadAlone(); Update(); TV(@"10B7520E-11AD-4AEA-9D27-9E853690788F", kAirPlay);
    Check([KeyNow() isEqualToString:@"u-10B7520E-11AD-4AEA-9D27-9E853690788F"], @"  ... the first one again: its own id, its own display");
    Update();
    // a display remembered by 1.8.7.9 (no fingerprint): written at its next connect, then kept as first read
    IPadAlone(); Update(); Set(@"u-0DD0001-OLD/info", @{ @"name": @"Wireless", @"lastSeen": @4 }); DMDispReload();
    TV(@"0DD0001-OLD", kCable720); Update();
    Check([FPOf(@"u-0DD0001-OLD") isEqualToString:@"encoded|Wireless|1280x720|6|1"], @"a display remembered before (no fingerprint) gets one at its next connect");
    IPadAlone(); Update(); TV(@"0DD0001-OLD", kCable);
    Check([KeyNow() isEqualToString:@"u-0DD0001-OLD"], @"  ... its id read again as the cable TV reads: still itself, not the cable TV");
    Update();
    Check([FPOf(@"u-0DD0001-OLD") isEqualToString:@"encoded|Wireless|1280x720|6|1"], @"  ... and keeps its fingerprint as first read");
    // the master switch off: no relink, the registry not written; on again: relinked
    IPadAlone(); Update(); Set(@"displaySettings", @NO); DMDispReload();
    TV(@"0FF00000-0001", kCable);
    Check([KeyNow() isEqualToString:@"u-0FF00000-0001"], @"Display Settings off: a new id is its own display (as 1.8.7.9), no relink");
    Update();
    Check(!Info(@"u-0FF00000-0001") && ![IdsOf(@"u-678B93CE-0001") containsObject:@"u-0FF00000-0001"], @"  ... and the registry is not written");
    Set(@"displaySettings", nil); DMDispReload(); Update();
    Check([KeyNow() isEqualToString:@"u-678B93CE-0001"] && [IdsOf(@"u-678B93CE-0001").lastObject isEqualToString:@"u-0FF00000-0001"], @"  ... on again: that id is the remembered TV, kept");
    // Forget This Display (Settings): its ids go with it; the next replug is a new display (the cache as Settings' post left it: the update reads again)
    IPadAlone(); Update();
    Check(MSBDDispStoreForget(@"u-678B93CE-0001") > 0, @"Forget This Display: the cable TV forgotten (not connected)");
    TV(@"D0D00000-0013", kCable); Update();
    Check([KeyNow() isEqualToString:@"u-D0D00000-0013"] && !Info(@"u-678B93CE-0001") && Info(@"u-D0D00000-0013"), @"  ... the next replug is a new display: its ids went with it (the registry update reads the registry as it is)");
#endif
}
#else
// ---- the Dock part: it reads the relink, the status bar part writes it --------------------------------------------------------------------------
static void RunDock(void) {
    Wipe(); IPadAlone();
    Set(@"u-678B93CE-0001/info", @{ @"fp": @"encoded|Wireless|1920x1080|6|1", @"ids": @[@"u-8F660BBC-0002"], @"lastSeen": @1 });
    Set(@"u-678B93CE-0001/dock/dockIconSize", @0.7);
    DMDispReload();
    TV(@"8F660BBC-0002", kCable);
    Check(DMDispNum(gTVShell, "dock", "dockIconSize", 1.0, 0.4, 1.5) == 0.7, @"the Dock part: a TV read with an id taken for a remembered display has that display's own Dock (its ids)");
    // a new id: the Dock does not decide; it takes the iPad's until the registry keeps the id, then that display's own (the note: keys read again)
    IPadAlone(); TV(@"19F08B5F-0003", kCable);
    Check(DMDispNum(gTVShell, "dock", "dockIconSize", 1.0, 0.4, 1.5) == 1.0, @"  ... a new id not yet kept: the iPad's (the status bar part decides and writes)");
    Set(@"u-678B93CE-0001/info", @{ @"fp": @"encoded|Wireless|1920x1080|6|1", @"ids": @[@"u-8F660BBC-0002", @"u-19F08B5F-0003"], @"lastSeen": @2 });
    Check(DMDispReloadChanged(), @"  ... the registry's note with the id kept: a change for the Dock (laid out again)");
    Check(DMDispNum(gTVShell, "dock", "dockIconSize", 1.0, 0.4, 1.5) == 0.7, @"  ... and each screen's key read again: that display's own Dock");
    Set(@"u-678B93CE-0001/info", @{ @"fp": @"encoded|Wireless|1920x1080|6|1", @"ids": @[@"u-8F660BBC-0002", @"u-19F08B5F-0003"], @"lastSeen": @3 });
    Check(!DMDispReloadChanged(), @"  ... the registry's note with nothing of the Dock's changed (only lastSeen): no change, as 1.8.7");
    Set(@"u-678B93CE-0001/info", @{ @"fp": @"encoded|Wireless|1920x1080|6|1", @"ids": @[@"u-8F660BBC-0002", @"u-19F08B5F-0003", @"u-2259E386-0004"], @"lastSeen": @4 });
    Check(!DMDispReloadChanged() && DMDispNum(gTVShell, "dock", "dockIconSize", 1.0, 0.4, 1.5) == 0.7, @"  ... an id kept for a display, no screen another display for it: no change (no relayout for nothing)");
    Set(@"displaySettings", @NO);
    Check(DMDispReloadChanged() && [DMDispKeyOfScreen(gTVShell) isEqualToString:@"u-19F08B5F-0003"], @"  ... Display Settings off: a change, and the TV is its own id again (no relink)");
    Set(@"displaySettings", nil);
    Check(DMDispReloadChanged() && [DMDispKeyOfScreen(gTVShell) isEqualToString:@"u-678B93CE-0001"], @"  ... on again: the remembered display");
}
#endif

int main(int argc, char **argv) {
    @autoreleasepool {
        TInstallDisplays();
#ifdef RELINK_DOCK
        RunDock();
#else
        RunStatusBar();
#endif
        Wipe();
    }
    printf("test-displayrelink%s%s: %d passed, %d failed\n", getenv("RELINK_PART") ? " " : "", getenv("RELINK_PART") ?: "", gPass, gFail);
    return gFail ? 1 : 0;
}
