// test-menukeysaway.m: who has the hardware keyboard while a menu of the bar is open, when the app whose window was in front has just gone (Minimize
// All) or goes under the open menu. DMMenuKeysReader, DMMenuKeysBegin, DMMenuKeysEnd and DMMenuKeysLook are cut out of statusbar/MSBDMenuWindow.x
// (test-menukeysaway.sh) and run with stand-ins for SpringBoard's focus controller, its scenes and the apps' bridges.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "../common/MenuKeys.h"
#define MSBD_WINDOW_CORE_SHARED
#define DM_FEATURE_MARK(name) do { } while (0)
#define NOTIFY_STATUS_OK 0
typedef NSObject UIWindow;

@interface Settings : NSObject
@property BOOL isForeground;
@end
@implementation Settings
@end
@interface NoSettings : NSObject   // (scene settings without that question)
@end
@implementation NoSettings
@end
@interface Scene : NSObject
@property NSString *bundle; @property id settings;
@end
@implementation Scene
@end
@interface Proc : NSObject
@property int pid;
@end
@implementation Proc
@end
@interface App : NSObject
@property Proc *processState;
@end
@implementation App
@end
@interface Focus : NSObject
@property id externalSceneWithFocus;
@end
@implementation Focus
@end
static Focus *gFocus;
static NSMutableDictionary<NSString *, App *> *gApps;
static NSMutableDictionary<NSNumber *, NSNumber *> *gBridge;   // the bundle's hash -> the pid its bridge published
static BOOL gKeyboard = YES, gAX = NO, gLocked = NO;
static id gOverlay, gMenuWindow;
static uint64_t gLease = 0;
static id DMKeyboardFocusController(void) { return gFocus; }
static BOOL MSBDFocusHas(id obj, SEL sel, NSString *types) {
    if (!obj || ![obj respondsToSelector:sel]) return NO;
    char *r = method_copyReturnType(class_getInstanceMethod(object_getClass(obj), sel));
    unichar w = [types characterAtIndex:0];
    BOOL ok = w == '@' ? r[0] == '@' : w == 'i' ? r[0] == 'i' : r[0] == @encode(BOOL)[0];
    free(r);
    return ok;
}
static id DMCall(id o, NSString *sel) { SEL s = NSSelectorFromString(sel); return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil; }
static NSString *DMBundleOfSceneID(id scene) { return ((Scene *)scene).bundle; }
static id DMAppForBundle(NSString *b) { return gApps[b]; }
static BOOL DMHardwareKeyboardAttached(void) { return gKeyboard; }
static BOOL DMAXRunning(void) { return gAX; }
static BOOL DMTestFlag(const char *p) { return NO; }
static void DMLog(NSString *s) { }
static UIWindow *DMOverlayKeysWindow(void) { return gMenuWindow; }
static void DMOverlayFocus(BOOL take, UIWindow *w) { gLocked = take && gKeyboard; }
static uint32_t Hash(const char *c) { uint32_t h = 2166136261u; for (; *c; c++) { h ^= (uint8_t)*c; h *= 16777619u; } return h; }
static uint32_t gAsked = 0;
static uint32_t notify_register_check(const char *name, int *token) {
    if (!strcmp(name, MSBD_MENU_KEYS_STATE)) { *token = 1; return 0; }
    unsigned h = 0; if (sscanf(name, "com.besiktasliseba.appbridge.keys.%8x", &h) != 1) return 1;
    gAsked = h; *token = 2; return 0;
}
static uint32_t notify_get_state(int token, uint64_t *v) { *v = token == 1 ? gLease : gBridge[@(gAsked)].unsignedLongLongValue; return 0; }
static uint32_t notify_set_state(int token, uint64_t v) { if (token == 1) gLease = v; return 0; }
static uint32_t notify_cancel(int token) { return 0; }

#ifndef MSBD_EXPORT
#define MSBD_EXPORT __attribute__((unused)) static   // (MSBDMenuIsOpen, among the lines that are cut out)
#endif
#include "real.inc"

static int checks = 0, fails = 0;
static void Row(const char *what, NSString *got, NSString *want) { checks++; BOOL ok = [got isEqualToString:want]; if (!ok) fails++; printf("%s  %s: %s%s%s\n", ok ? "PASS" : "FAIL", what, got.UTF8String, ok ? "" : ", not ", ok ? "" : want.UTF8String); }
static Scene *Open(NSString *bundle, int pid, BOOL bridge) {
    Scene *s = [Scene new]; Settings *st = [Settings new]; st.isForeground = YES; s.bundle = bundle; s.settings = st;
    App *a = [App new]; a.processState = [Proc new]; a.processState.pid = pid; gApps[bundle] = a;
    if (bridge) gBridge[@(Hash(bundle.UTF8String))] = @(pid);
    return s;
}
static void Menu(void) { gOverlay = [NSObject new]; gLocked = NO; if (!DMMenuKeysBegin()) DMOverlayFocus(YES, gMenuWindow); }   // (as DMMakeOverlayFor does)
static void Close(void) { gOverlay = nil; gLocked = NO; DMMenuKeysEnd(); }
// Where an Esc goes now: SpringBoard closes the menu itself with the lock, or without any app holding the keys; an app closes it when it is running in
// the foreground, reads the keys and sees the lease; else the key is lost.
static NSString *Esc(void) {
    if (!gKeyboard) return @"no keyboard";
    Scene *s = gFocus.externalSceneWithFocus;
    if (gLocked || !s) return @"closes (SpringBoard)";
    BOOL runs = ![s.settings isKindOfClass:[Settings class]] || ((Settings *)s.settings).isForeground;
    BOOL bridge = gBridge[@(Hash(s.bundle.UTF8String))].intValue == gApps[s.bundle].processState.pid && gApps[s.bundle].processState.pid > 0;
    return runs && bridge && MSBDMenuKeysFresh(gLease, DMMenuKeysNowMs()) ? @"closes (the app)" : @"lost";
}
static void Look(void) {
#ifdef HAS_LOOK
    DMMenuKeysLook();
#else
    [gMenuKeysRenew fire];
#endif
}
int main(void) { @autoreleasepool {
    gFocus = [Focus new]; gApps = [NSMutableDictionary dictionary]; gBridge = [NSMutableDictionary dictionary]; gMenuWindow = [NSObject new];
    Scene *tips = Open(@"com.apple.tips", 101, YES), *calc = Open(@"com.apple.calculator", 102, YES), *plain = Open(@"org.example.plain", 103, NO);
    gFocus.externalSceneWithFocus = tips; Menu();
    Row("an app in front", Esc(), @"closes (the app)");
    Row("  ... and it keeps its look: no lock", gLocked ? @"locked" : @"not locked", @"not locked");
    Close();
    Row("the menu gone: no lease", gLease ? @"lease" : @"none", @"none");
    ((Settings *)tips.settings).isForeground = NO;   // Minimize All: its window went, SpringBoard's focus still names it
    Menu();
    Row("after Minimize All, the focus still at the app that went away", Esc(), @"closes (SpringBoard)");
    Close();
    ((Settings *)tips.settings).isForeground = YES; Menu(); Look();
    Row("a menu open for some seconds", Esc(), @"closes (the app)");
    Row("  ... still no lock", gLocked ? @"locked" : @"not locked", @"not locked");
    ((Settings *)tips.settings).isForeground = NO; Look();
    Row("the app goes away under the open menu", Esc(), @"closes (SpringBoard)");
    Row("  ... and the lease with it", gLease ? @"lease" : @"none", @"none");
    Close();
    ((Settings *)tips.settings).isForeground = YES; Menu(); gFocus.externalSceneWithFocus = calc; Look();
    Row("another app takes the keyboard under the open menu", Esc(), @"closes (the app)");
    Row("  ... no lock", gLocked ? @"locked" : @"not locked", @"not locked");
    gFocus.externalSceneWithFocus = plain; Look();
    Row("an app without our part takes it", Esc(), @"closes (SpringBoard)");
    Close();
    gFocus.externalSceneWithFocus = nil; Menu();
    Row("no app has the keyboard", Esc(), @"closes (SpringBoard)");
    Close();
    gFocus.externalSceneWithFocus = plain; Menu();
    Row("an app without our part in front", Esc(), @"closes (SpringBoard)");
    Close();
    gFocus.externalSceneWithFocus = tips; tips.settings = [NoSettings new]; Menu();
    Row("scene settings without that question: as before", Esc(), @"closes (the app)");
    Close();
    tips.settings = nil; Menu();
    Row("no scene settings: as before", Esc(), @"closes (the app)");
    Close();
    gKeyboard = NO; Menu();
    Row("no keyboard attached: neither lock nor lease", gLocked || gLease ? @"taken" : @"nothing", @"nothing");
    Close();
    printf("test-menukeysaway: %d rows, %d failed\n", checks, fails);
    return fails ? 1 : 0;
} }
