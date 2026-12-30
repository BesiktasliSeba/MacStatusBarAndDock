// MSBDStageModel.x -- the Stage Manager module (M08), one of its unit files: the Stage Manager model: SpringBoard's Stage Manager objects read and
// written per iPadOS, the start-up self-check, the engine's own window state and requests, displays and window keys. Moved out of MSBDStageManager.x
// unchanged after 1.8.9.9 (behaviour as in 1.8.9.9); what the module's files share is in MSBDStageManagerInternal.h.
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#define MSBD_STAGE_MODULE_TU 1
#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdio.h>
#import <stdarg.h>
#import <unistd.h>
#import <dlfcn.h>
#include <ptrauth.h>
#import <mach/mach.h>
#include <mach/mach_time.h>
#import <pthread.h>
#import <sys/stat.h>
#import <sys/sysctl.h>
#import <sys/time.h>
#import <notify.h>
#include <os/lock.h>
#import <CoreText/CoreText.h>
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "../common/StateWriter.h"
#import "../common/VersionGate.h"
#include "../common/HiddenApps.h"   // (MSBDAppPictureAllowed: no kept picture of a locked or hidden app's window)
#import "../common/WelcomeRule.h"
#import "../common/CrashGuard.h"
#import "../common/EngineBuilds.h"
#import "../common/MacPointerActive.h"
#include "../common/MacResizeCursor.h"
#import "../common/StageManagerAvailable.h"
#import "../common/SettingsRoot.h"
#import "../common/AlertQueue.h"
#import "../common/CCController.h"
#import "../common/ReduceMotion.h"
#import "../common/ShotMode.h"
#import "../common/OtherTweaks.h"
#import "../common/GuidedAccess.h"
#import "../common/AXText.h"
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#import "../common/FocusLock.h"
#import "../common/MenuKeys.h"
#import "../common/FinderFolders.h"
#import "../common/HomeFolderRule.h"
#import "../common/SmoothDrag.h"
#include "../common/DisplayPrefs.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/PixelGrid.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/WindowSize.h"
#include "../common/AppWindowSize.h"
#include "../common/WindowOrder.h"
#include "../common/DockSide.h"
#include "../common/DockAutoHide.h"
#include "../common/BarAutoHide.h"
#include "../common/HookList.h"
#include "../common/Diag.h"
#include "../common/TapRule.h"
#include "SMWindowKey.h"
#include "SMOneFullScreen.h"   // (1.8.9.6: one full-screen window per stage, and which is the stage's -- Mac test tools/test-smonefull.sh)
#include "WindowMinSize.h"
#include "TitleBarRule.h"
#include "WindowSnap.h"
#include "FitPlan.h"
#include "SBLaunchRule.h"
#include "KeyboardDock.h"
#include "TurnPlace.h"
#import "MSBDCoreInternal.h"
#import "MSBDSystemMenus.h"
#define MSBD_DMWIFIHEADERROW_DECLARED 1
#import "MSBDCrashReporter.h"
#import "MSBDNativeWindowFinder.h"
#import "MSBDGenie.h"
#import "../common/DockPicture.h"   // (a window goes into the picture of its Dock icon, not into its touch area)
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDSystemUtilities.h"
#import "MSBDMacSwitcher.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDDebugTriggers.h"
#import "MSBDInputRouter.h"
#pragma clang diagnostic pop
#import "MSBDStageManager.h"

#ifndef MSBD_WELCOME_PENDING
#define MSBD_WELCOME_PENDING "/var/jb/var/lib/macstatusbaranddock/welcome-pending"
#endif
#ifndef kMSBDKeyboardSMDockLevel
#define kMSBDKeyboardSMDockLevel 5.5
#endif

@interface SpringBoard : UIApplication
- (SBApplication *)_accessibilityFrontMostApplication;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end
@interface SBIconView : UIView
@end
@interface SBWorkspaceApplicationSceneTransitionContext : NSObject
- (long long)interfaceOrientation;
@end
@interface _UIStatusBarForegroundView : UIView
- (void)dm_layoutLogo;
@end
#if DEBUG
@interface DMBlockLink : NSObject
@property (nonatomic, copy) BOOL (^block)(void);
@property (nonatomic, strong) CADisplayLink *link;
- (void)start;
@end
#endif
#define DMSM_GH_OWNER 1   // (this file owns SMGestureHold.h: its functions and state are defined here, once for the module's files)
#import "MSBDStageManagerInternal.h"
// (forward declarations StatusBar.x had for the code below)
MSBD_STAGE_MODULE_SHARED id DMSMIdentityOfScreen(UIScreen *sc);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWindowAction(NSString *key, NSString *name);
static int DMSMTakeOutOfHiddenStages(NSString *bundle);   // (Stage Manager engine: a force-quit app's item out of the stages not on screen, below)
static double DMSMForceQuitWindows(NSString *bundleID, BOOL *windowed);   // (Stage Manager engine: force quit closes every window of the app, below)
MSBD_STAGE_MODULE_SHARED void DMSMSetMinimized(NSString *key, BOOL on);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsMinimized(NSString *key);
MSBD_STAGE_MODULE_SHARED void DMSMMarkLeftOut(NSArray<NSString *> *keys, NSString *how);   // (windows a full desktop gave up: minimized, with the Mac Switcher or not)
static void DMSMGrowFromDock(NSString *key, int tries);
MSBD_STAGE_MODULE_SHARED void DMSMShownByGesture(NSSet<NSString *> *keys);   // (a switcher gesture's own switch shows them: no longer minimized, no grow)
MSBD_STAGE_MODULE_SHARED id DMSMStageOf(NSString *key);
MSBD_STAGE_MODULE_SHARED id DMSMItemFor(id stage, NSString *key, id *attrsOut);
MSBD_STAGE_MODULE_SHARED NSString *DMSMCardKey(UIView *card);
MSBD_STAGE_MODULE_SHARED NSString *DMSMItemKey(id item);
MSBD_STAGE_MODULE_SHARED NSString *DMSMEntityKey(id entity);
MSBD_STAGE_MODULE_SHARED id DMSMEntityForStageItem(id stage, id item);
MSBD_STAGE_MODULE_SHARED NSMutableSet<NSString *> *DMSMMinimizedSet(void);
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsMainIdentity(id identity);
static UIView *DMSMDockIconViewFor(NSString *bundle);   // (with the Stage Manager engine's minimize, DMSMFlyToDock)
static UIView *DMSMDockViewForTarget(void);
MSBD_STAGE_MODULE_SHARED id DMSMShownMainStage(void);       // (below: the stage the iPad shows, nil at its Home Screen)
static NSString *DMSMStatePath(void);
MSBD_STAGE_MODULE_SHARED void DMSMStateWrite(void);
MSBD_STAGE_MODULE_SHARED void DMSMMinimizedLook(void);   // (below, with the minimized marks: a gone window's mark and picture go -- the App Switcher up or not)
MSBD_STAGE_MODULE_SHARED id DMSMIPadStageShown(void);   // (below: the same, read the old way only where the iPad's layout state is not readable)
MSBD_STAGE_MODULE_SHARED BOOL DMSMRedLight(NSString *key);   // (Stage Manager engine: the red light, below -- the app quits with its last window on screen)
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED void DMAppSizeWriteSMPreZoom(void);   // (with Stage Manager's state file)
// (moved here from MSBDStageManager.x's SECTION: SMAfterHome.h)
MSBD_STAGE_MODULE_SHARED id DMSMShownMainStage(void);         // (StatusBar.x: the stage the iPad shows)

// ==== SECTION: SMEngineAPI.h ====
// SMEngineAPI.h -- the Stage Manager engine's private SpringBoard API in ONE place: typed, checked wrappers + the start-up self-check (2026-09-29).
// Why: a user on an M2 iPad Pro with iPadOS 16.1-16.6 (never tested by us; everything was learned on 16.7.7) crashed SpringBoard on every tap with
// the Stage Manager engine (review plans/review-ipados16.0-crash-2026-09-29.md, S1-S7). Every private call the engine made was a raw objc_msgSend
// cast to the 16.7.7 types: a missing selector aborted SpringBoard, a changed struct or scalar was read as garbage. Now:
//  - every private call goes through a wrapper below: the receiver's class/selector is checked, and for a struct or scalar result or argument the
//    method's type encoding is compared with the C types we call it with (DMSMExpect: built from @encode of those same types), so a changed layout
//    on another iPadOS is refused instead of read; sizes, centers and times are checked for sense (finite, in range) both ways;
//  - a refusal goes through DMSMAPIFail (one log line per kind, a short record in the verdict);
//  - DMSMSelfCheck runs once at start (DMSMEngineInit, before anything of the engine runs): every class, selector and signature the engine and its
//    hooks need, then the hooks' installation. Anything missing or different: the SMEngine hooks are NOT installed, DMSMEngine() is NO (the default
//    engine runs), Stage Manager is not switched on, and the verdict is published in the preferences (common/StageManagerAvailable.h:
//    MSBDStageManagerVerdict) for the root helper (which engine loads) and Settings (the greyed row).
// Included once by StatusBar.x (after DMLog / DMCall / MSB_DOMAIN / DMTestFlag and the DMSMAttributedSize typedef).
#include <dlfcn.h>   // (dlsym: SpringBoard's exported layout-role functions and constants, iPadOS 17 check)
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <ptrauth.h>
// A symbol SpringBoard exports, read as DATA only where it lies in a data section of its image: on iPadOS 18.5 SBLayoutRoleAdditionalSideRangeMax is
// a function (__TEXT,__text), and read as a constant it crashed SpringBoard at every start (plans/ipados18-compat.md item 1: DMSMCheckRoles17, then
// SMLimit.h's DMSMSBConstant). Code, a signed pointer or an unknown place: NULL, and the callers treat the value as unknown (as for a symbol that is
// not exported). The 17.x builds keep it a constant (17.5.1: 25), so nothing changes there.
// Where an address lies in the image it belongs to: 1 a section of data, 2 a section of instructions, 0 not found (no image, no section).
static int DMSMSymbolSectionKind(const void *q) {
    Dl_info di; memset(&di, 0, sizeof di);
    if (!q || !dladdr(q, &di) || !di.dli_fbase) return 0;
    const struct mach_header_64 *mh = (const struct mach_header_64 *)di.dli_fbase;
    if (mh->magic != MH_MAGIC_64) return 0;
    intptr_t slide = 0; BOOL found = NO;
    for (uint32_t i = 0; i < _dyld_image_count(); i++) if ((const void *)_dyld_get_image_header(i) == (const void *)mh) { slide = _dyld_get_image_vmaddr_slide(i); found = YES; break; }
    if (!found) return 0;
    const struct load_command *lc = (const struct load_command *)(mh + 1);
    for (uint32_t i = 0; i < mh->ncmds; i++, lc = (const struct load_command *)((const char *)lc + lc->cmdsize)) {
        if (lc->cmd != LC_SEGMENT_64) continue;
        const struct segment_command_64 *sg = (const struct segment_command_64 *)lc;
        const struct section_64 *sc = (const struct section_64 *)(sg + 1);
        for (uint32_t j = 0; j < sg->nsects; j++) {
            uintptr_t a = (uintptr_t)sc[j].addr + (uintptr_t)slide;
            if ((uintptr_t)q < a || (uintptr_t)q + sizeof(long long) > a + sc[j].size) continue;
            return (sc[j].flags & (S_ATTR_PURE_INSTRUCTIONS | S_ATTR_SOME_INSTRUCTIONS)) ? 2 : 1;
        }
    }
    return 0;
}
MSBD_STAGE_MODULE_SHARED const long long *DMSMDataSymbolIn(void *p) {
    if (!p) return NULL;
    void *q = ptrauth_strip(p, ptrauth_key_asia);
    if (q != p) return NULL;   // (signed: a function pointer)
    return DMSMSymbolSectionKind(q) == 1 ? (const long long *)q : NULL;
}
// The same for CODE: a function SpringBoard exports, lying in a section of instructions of its image; the pointer dlsym gave (on arm64e signed as
// a C function pointer, as a call needs it), else NULL. iPadOS 18.5's SBLayoutRoleAdditionalSideRangeMax and SBLayoutRoleMax are such functions
// (disassembled on the A12Z: each answers a value it computes once, dispatch_once, and takes nothing). SMLimit.h calls them, once SpringBoard is up.
MSBD_STAGE_MODULE_SHARED void *DMSMCodeSymbolIn(void *p) {
    if (!p) return NULL;
    return DMSMSymbolSectionKind(ptrauth_strip(p, ptrauth_key_asia)) == 2 ? p : NULL;
}
#include "WindowMinSize.h"   // (every engine's smallest window: DMSMFineGrid's first sizes, 1.7.0)
#include "SMWindowKey.h"   // (one window, one key: its own scene -- M-2, sm-multiwin)
#include "SMDisplayMove.h"   // (a window that moves between two displays: which windows a plan may name, 1.9.5.2)

// ---- one place for refusals -------------------------------------------------------------------------------------------------------------------
MSBD_STAGE_MODULE_SHARED NSMutableOrderedSet<NSString *> *gSMAPIFailures;   // (each kind once: "<what>: <why>")
MSBD_STAGE_MODULE_SHARED BOOL gSMCheckOK = NO;          // (DMSelfCheck passed: the engine may run)
MSBD_STAGE_MODULE_SHARED BOOL gSMCheckDone = NO;
MSBD_STAGE_MODULE_SHARED NSString *gSMCheckReason;      // (why not, for the log and Settings)
MSBD_STAGE_MODULE_SHARED void DMSMRecordRuntimeFailure(NSString *line);
MSBD_STAGE_MODULE_SHARED int DMSMLayoutGen(void);
MSBD_STAGE_MODULE_SHARED void DMSMAPIFail(NSString *what, NSString *why) {
    NSString *line = [NSString stringWithFormat:@"%@: %@", what, why];
    if (!gSMAPIFailures) gSMAPIFailures = [NSMutableOrderedSet orderedSet];
    if ([gSMAPIFailures containsObject:line]) return;
    [gSMAPIFailures addObject:line];
    DMLog([NSString stringWithFormat:@"[smapi] REFUSED %@", line]);
    DMSMRecordRuntimeFailure(line);
    if (DMSMLayoutGen() == 17) DMSM17DiagSoon();
}

// ---- method signatures -------------------------------------------------------------------------------------------------------------------------
// A type encoding reduced to its shape: no frame offsets, struct names, quoted class names or qualifiers, a block ("@?") as an object. Apple's
// "{CGRect={CGPoint=dd}{CGSize=dd}}40@0:8d16" and ours built from @encode(CGRect), @encode(id), ... both become "{{dd}{dd}}@:d".
MSBD_STAGE_MODULE_SHARED NSString *DMSMNormEncoding(const char *e) {
    if (!e) return nil;
    char stack[256];
    size_t n = 0;
    for (const char *p = e; *p; p++) {
        char ch = *p;
        if (ch >= '0' && ch <= '9') continue;
        if (ch == 'r' || ch == 'n' || ch == 'N' || ch == 'o' || ch == 'O' || ch == 'R' || ch == 'V') continue;
        if (ch == '"') { p++; while (*p && *p != '"') p++; if (!*p) break; continue; }
        if (ch == '{' || ch == '(') {
            if (n + 1 >= sizeof(stack)) goto slow;
            stack[n++] = ch;
            const char *q = p + 1;
            while (*q && *q != '=' && *q != '}' && *q != ')' && *q != '{') q++;
            if (*q == '=') p = q;
            continue;
        }
        if (ch == '?' && n > 0 && stack[n - 1] == '@') continue;
        if (n + 1 >= sizeof(stack)) goto slow;
        stack[n++] = ch;
    }
    return (__bridge_transfer NSString *)CFStringCreateWithBytes(kCFAllocatorDefault, (const UInt8 *)stack, (CFIndex)n, kCFStringEncodingASCII, false);
slow:;
    NSMutableString *o = [NSMutableString string];
    for (const char *p = e; *p; p++) {
        char ch = *p;
        if (ch >= '0' && ch <= '9') continue;
        if (ch == 'r' || ch == 'n' || ch == 'N' || ch == 'o' || ch == 'O' || ch == 'R' || ch == 'V') continue;
        if (ch == '"') { p++; while (*p && *p != '"') p++; if (!*p) break; continue; }
        if (ch == '{' || ch == '(') {
            [o appendFormat:@"%c", ch];
            const char *q = p + 1;
            while (*q && *q != '=' && *q != '}' && *q != ')' && *q != '{') q++;
            if (*q == '=') p = q;
            continue;
        }
        if (ch == '?' && o.length && [o characterAtIndex:o.length - 1] == '@') continue;
        [o appendFormat:@"%c", ch];
    }
    return o;
}
// The signature we call a method with: return type, then the arguments after self and _cmd (NULL-terminated @encode strings).
MSBD_STAGE_MODULE_SHARED NSString *DMSMExpect(const char *ret, ...) {
    char stack[256];
    size_t n = 0;
    va_list ap;
    va_start(ap, ret);
    const char *part = ret;
    for (int step = 0; ; step++) {
        if (part) {
            for (const char *p = part; *p; p++) {
                char ch = *p;
                if (ch >= '0' && ch <= '9') continue;
                if (ch == 'r' || ch == 'n' || ch == 'N' || ch == 'o' || ch == 'O' || ch == 'R' || ch == 'V') continue;
                if (ch == '"') { p++; while (*p && *p != '"') p++; if (!*p) break; continue; }
                if (ch == '{' || ch == '(') {
                    if (n + 1 >= sizeof(stack)) { va_end(ap); goto slow; }
                    stack[n++] = ch;
                    const char *q = p + 1;
                    while (*q && *q != '=' && *q != '}' && *q != ')' && *q != '{') q++;
                    if (*q == '=') p = q;
                    continue;
                }
                if (ch == '?' && n > 0 && stack[n - 1] == '@') continue;
                if (n + 1 >= sizeof(stack)) { va_end(ap); goto slow; }
                stack[n++] = ch;
            }
        }
        if (step == 0) {
            if (n + 2 >= sizeof(stack)) { va_end(ap); goto slow; }
            stack[n++] = '@'; stack[n++] = ':';
        }
        part = va_arg(ap, const char *);
        if (!part) break;
    }
    va_end(ap);
    return (__bridge_transfer NSString *)CFStringCreateWithBytes(kCFAllocatorDefault, (const UInt8 *)stack, (CFIndex)n, kCFStringEncodingASCII, false);
slow:;
    NSMutableString *s = [NSMutableString stringWithString:DMSMNormEncoding(ret) ?: @""];
    [s appendString:@"@:"];
    va_start(ap, ret);
    for (const char *a = va_arg(ap, const char *); a; a = va_arg(ap, const char *)) [s appendString:DMSMNormEncoding(a) ?: @""];
    va_end(ap);
    return s;
}
MSBD_STAGE_MODULE_SHARED NSString *DMSMSigOfMethod(Method m) { return m ? DMSMNormEncoding(method_getTypeEncoding(m)) : nil; }
// Does obj answer sel with exactly this signature? Value-keyed O(1) open-addressed table on the main thread (512 slots, inline ASCII signature copy
// so inline DMSMExpect(...) callers hit at 100 % without retaining or dangling pointers); elsewhere uncached.
#include <pthread.h>
typedef struct {
    Class cls;
    SEL sel;
    uint16_t wantLen;   // 0xFFFF when want == nil
    uint8_t used;
    uint8_t ok;
    char wantBuf[84];
} DMSMSigCacheEntry;
enum { kSMSigCacheMask = 511, kSMSigCacheMaxFill = 384 };
static DMSMSigCacheEntry gSMSigCache[kSMSigCacheMask + 1];
static int gSMSigCacheN = 0;
MSBD_STAGE_MODULE_SHARED BOOL DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) {
    if (!obj) return NO;
    Class c = object_getClass(obj);
    BOOL main = pthread_main_np() != 0;
    const char *wptr = NULL;
    char wtmp[84];
    uint16_t wlen = 0xFFFFu;
    uint32_t h = 2166136261u;
    BOOL cacheable = main;
    if (cacheable && want) {
        CFIndex cflen = CFStringGetLength((__bridge CFStringRef)want);
        if (cflen >= 0 && (size_t)cflen < sizeof(wtmp)) {
            wptr = CFStringGetCStringPtr((__bridge CFStringRef)want, kCFStringEncodingASCII);
            if (!wptr) {
                if (CFStringGetCString((__bridge CFStringRef)want, wtmp, (CFIndex)sizeof(wtmp), kCFStringEncodingASCII)) wptr = wtmp;
                else cacheable = NO;
            }
            wlen = (uint16_t)cflen;
        } else cacheable = NO;
    }
    if (cacheable) {
        uintptr_t kc = (uintptr_t)(__bridge const void *)c, ks = (uintptr_t)sel_getName(sel);
        h ^= (uint32_t)(kc ^ (kc >> 32)); h *= 16777619u;
        h ^= (uint32_t)(ks ^ (ks >> 32)); h *= 16777619u;
        if (wlen == 0xFFFFu) { h ^= 0xA5A5A5A5u; h *= 16777619u; }
        else for (uint16_t i = 0; i < wlen; i++) { h ^= (uint8_t)wptr[i]; h *= 16777619u; }
        uint32_t idx = h & kSMSigCacheMask;
        for (int probe = 0; probe <= kSMSigCacheMask; probe++) {
            const DMSMSigCacheEntry *e = &gSMSigCache[idx];
            if (!e->used) break;
            if (e->cls == c && e->sel == sel && e->wantLen == wlen && (wlen == 0xFFFFu || memcmp(e->wantBuf, wptr, wlen) == 0)) return (BOOL)e->ok;
            idx = (idx + 1u) & kSMSigCacheMask;
        }
    }
    BOOL ok = NO; NSString *why = nil;
    Method m = class_getInstanceMethod(c, sel);
    if (!m || ![obj respondsToSelector:sel]) why = [NSString stringWithFormat:@"-[%@ %@] missing", NSStringFromClass(c), NSStringFromSelector(sel)];
    else if (want) {
        NSString *have = DMSMSigOfMethod(m);
        ok = [have isEqualToString:want];
        if (!ok) why = [NSString stringWithFormat:@"-[%@ %@] is %@, we call it as %@", NSStringFromClass(c), NSStringFromSelector(sel), have, want];
    } else ok = YES;
    if (cacheable && gSMSigCacheN < kSMSigCacheMaxFill) {
        uint32_t idx = h & kSMSigCacheMask;
        for (int probe = 0; probe <= kSMSigCacheMask; probe++) {
            DMSMSigCacheEntry *e = &gSMSigCache[idx];
            if (!e->used) {
                e->cls = c; e->sel = sel; e->wantLen = wlen; e->ok = (uint8_t)(ok ? 1 : 0);
                if (wlen != 0xFFFFu && wlen > 0) memcpy(e->wantBuf, wptr, wlen);
                if (wlen != 0xFFFFu) e->wantBuf[wlen] = '\0';
                e->used = 1;
                gSMSigCacheN++;
                break;
            }
            idx = (idx + 1u) & kSMSigCacheMask;
        }
    }
    if (!ok) DMSMAPIFail(@(what), why);
    return ok;
}
// The signatures, made once (and inline DMSMExpect callers hit the value-keyed table above as well).
#ifndef DMSM_SIG_LINK
#define DMSM_SIG_LINK static   // (1.9.0.0 M08 split: the module's unit that holds the getters below defines them once for all its files)
#endif
#define DMSM_SIG(name, ...) DMSM_SIG_LINK NSString *name(void) { static NSString *s; if (!s) s = DMSMExpect(__VA_ARGS__, NULL); return s; }
DMSM_SIG(DMSMSigTime, @encode(long long))                                              // -lastInteractionTime, -sizingPolicy, -layoutRoleForItem: (+arg)
DMSM_SIG(DMSMSigRole, @encode(long long), @encode(id))                                 // -[SBAppLayout layoutRoleForItem:]
DMSM_SIG(DMSMSigSize, @encode(DMSMAttributedSize))                                     // -attributedSize
DMSM_SIG(DMSMSigCenter, @encode(CGPoint))                                              // -normalizedCenter
DMSM_SIG(DMSMSigWithSize, @encode(id), @encode(DMSMAttributedSize))                    // -attributesByModifyingAttributedSize:
DMSM_SIG(DMSMSigWithCenter, @encode(id), @encode(CGPoint))                             // -attributesByModifyingNormalizedCenter:
DMSM_SIG(DMSMSigWithLong, @encode(id), @encode(long long))                             // -attributesByModifyingSizingPolicy: / LastInteractionTime: / -appLayoutByRemovingItemInLayoutRole:
DMSM_SIG(DMSMSigObj, @encode(id))                                                      // an object getter
DMSM_SIG(DMSMSigObjObj, @encode(id), @encode(id))                                      // an object from an object
DMSM_SIG(DMSMSigObjObjObj, @encode(id), @encode(id), @encode(id))                      // an object from two objects
DMSM_SIG(DMSMSigVoidObj, @encode(void), @encode(id))                                   // -requestTransitionWithBuilder:, -modifyApplicationContext:, ...
DMSM_SIG(DMSMSigVoidObjObj, @encode(void), @encode(id), @encode(id))                   // -setRequestedLayoutAttributes:forEntity:, -replaceAppLayout:withAppLayout:
DMSM_SIG(DMSMSigSetRole, @encode(void), @encode(id), @encode(long long))               // -setEntity:forLayoutRole:
DMSM_SIG(DMSMSigObjLong, @encode(id), @encode(long long))                              // -entityForLayoutRole:
DMSM_SIG(DMSMSigBool, @encode(BOOL))
DMSM_SIG(DMSMSigRect, @encode(CGRect))                                                 // -[SBSwitcherChamoisLayoutAttributes containerBounds]
DMSM_SIG(DMSMSigInBounds, @encode(CGSize), @encode(CGRect))                            // -sizeInBounds:, -centerInBounds: (16.0 / 16.1; {dd} either way)
DMSM_SIG(DMSMSigRequestOnDisplay, @encode(BOOL), @encode(unsigned long long), @encode(id), @encode(id))   // -requestTransitionWithOptions:displayConfiguration:builder: (YES = taken)
DMSM_SIG(DMSMSigRequest, @encode(BOOL), @encode(id))                                  // -requestTransitionWithBuilder: (YES = taken; B@:@? on 16.7.7)
DMSM_SIG(DMSMSigWithBool, @encode(id), @encode(BOOL))                                  // -attributesByModifyingPositionIsSystemManaged: (iPadOS 17+)
DMSM_SIG(DMSMSigULongLong, @encode(unsigned long long))                                 // -_selectedAppLayoutIndex
DMSM_SIG(DMSMSigSizeForAttr, @encode(CGSize), @encode(DMSMAttributedSize), @encode(CGRect), @encode(CGSize), @encode(double))   // -_sizeForAttributedSize:inBounds:defaultSize:screenEdgePadding: (iPadOS 17+)

// ---- sense checks ------------------------------------------------------------------------------------------------------------------------------
static BOOL DMSMFinite(double v) { return isfinite(v); }
// A size read from Stage Manager: finite, not negative, a fraction of its reference rectangle (0 = "not set": DefaultHeight etc.).
static BOOL DMSMSizeReadSane(DMSMAttributedSize s) {
    return DMSMFinite(s.normalizedSize.width) && DMSMFinite(s.normalizedSize.height) && s.normalizedSize.width >= 0 && s.normalizedSize.height >= 0
        && s.normalizedSize.width <= 4.0 && s.normalizedSize.height <= 4.0
        && DMSMFinite(s.referenceBounds.origin.x) && DMSMFinite(s.referenceBounds.origin.y) && DMSMFinite(s.referenceBounds.size.width) && DMSMFinite(s.referenceBounds.size.height)
        && s.referenceBounds.size.width >= 0 && s.referenceBounds.size.height >= 0 && s.referenceBounds.size.width < 100000 && s.referenceBounds.size.height < 100000
        && s.type >= 0 && s.type <= 64;
}
// A size we hand to Stage Manager: all of the above, and a real window size (more than nothing, at most 1.5 of the screen) unless it is full width
// and height (type 3).
static BOOL DMSMSizeWriteSane(DMSMAttributedSize s) {
    if (!DMSMSizeReadSane(s)) return NO;
    if (s.type == 3) return YES;
    return s.normalizedSize.width > 0.001 && s.normalizedSize.height > 0.001 && s.normalizedSize.width <= 1.5 && s.normalizedSize.height <= 1.5;
}
static BOOL DMSMCenterSane(CGPoint c, BOOL write) {
    double lo = write ? -0.5 : -2.0, hi = write ? 1.5 : 3.0;
    return DMSMFinite(c.x) && DMSMFinite(c.y) && c.x >= lo && c.x <= hi && c.y >= lo && c.y <= hi;
}
static NSString *DMSMSizeText(DMSMAttributedSize s) {
    return [NSString stringWithFormat:@"%@ type %lld of %@", NSStringFromCGSize(s.normalizedSize), s.type, NSStringFromCGRect(s.referenceBounds)];
}

// ---- SBDisplayItemLayoutAttributes (a window's place, size, order) ------------------------------------------------------------------------------
static Class DMSMAttrClass(void) { static Class c; if (!c) c = objc_getClass("SBDisplayItemLayoutAttributes"); return c; }
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsAttrs(id a) { Class c = DMSMAttrClass(); return a && c && [a isKindOfClass:c]; }
static BOOL DMSMAttrLong(id attrs, NSString *name, long long *out) {
    if (!DMSMIsAttrs(attrs)) return NO;
    SEL sel = NSSelectorFromString(name);
    if (!DMSMSigOK(attrs, sel, DMSMSigTime(), name.UTF8String)) return NO;
    long long v = ((long long (*)(id, SEL))objc_msgSend)(attrs, sel);
    if (out) *out = v;
    return YES;
}
// The window's place in the stage's order (Stage Manager: newest = in front).
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrLastInteractionTime(id attrs, long long *out) { return DMSMAttrLong(attrs, @"lastInteractionTime", out); }
MSBD_STAGE_MODULE_SHARED long long DMSMAttrTimeOr(id attrs, long long dflt) { long long t = dflt; return DMSMAttrLastInteractionTime(attrs, &t) ? t : dflt; }
// 0 snap-to-grid, 1 free, 2 maximized (full screen).
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrSizingPolicy(id attrs, long long *out) { return DMSMAttrLong(attrs, @"sizingPolicy", out); }
// ---- iPadOS 16.0 / 16.1: the "sized" window model (sm-160) ----
// There a window's attributes hold a plain size and centre (no attributed size, no reference rectangle): -sizeInBounds: / -centerInBounds: hand a
// value back as a FRACTION of the bounds asked for while both parts are small enough (16.0: up to 1; 16.1: up to 10 -- DMSMProbeSizedThreshold), else
// as POINTS (decompiled from 20A371 and 20B82). The engine keeps its one model (DMSMAttributedSize, fractions of a reference rectangle) and these
// wrappers translate: a value read in a 1 x 1 rectangle comes back as stored either way and is turned into fractions of the screen as it is now (the
// bounds Apple's layout reads it in); a value handed over is the fraction itself while both parts are at most 1 -- a fraction in either reading --
// else points (one part is then longer than the screen, never taken for a fraction). Which model the iPad has is the check's finding
// (DMSMVariantIs "window model"), never the version number.
static BOOL DMSMSizedModel(void);
static double DMSMSizedReadThreshold(void);
static CGRect DMSMMainScreenBounds(void) {   // (looked up at run time: also builds where UIScreen is only a stand-in)
    Class c = objc_getClass("UIScreen");
    SEL ms = sel_registerName("mainScreen"), bs = sel_registerName("bounds");
    id scr = c && [c respondsToSelector:ms] ? ((id (*)(id, SEL))objc_msgSend)(c, ms) : nil;
    CGRect r = scr && [scr respondsToSelector:bs] ? ((CGRect (*)(id, SEL))DMSM_MSG_STRET)(scr, bs) : CGRectZero;
    return isfinite(r.size.width) && isfinite(r.size.height) && r.size.width >= 100.0 && r.size.height >= 100.0 ? r : CGRectZero;
}
static CGSize DMSMSizedFraction(CGSize raw, CGSize scr) {   // (a stored value -> a fraction of the screen)
    double t = MAX(1.0, DMSMSizedReadThreshold());
    return raw.width <= t && raw.height <= t ? raw : CGSizeMake(raw.width / scr.width, raw.height / scr.height);
}
static CGSize DMSMSizedValue(CGSize f, CGSize scr) {        // (a fraction of the screen -> the value to store)
    return f.width <= 1.0 && f.height <= 1.0 ? f : CGSizeMake(f.width * scr.width, f.height * scr.height);
}
// ---- Stage Manager switched back off after being the engine (1.3.4 logic test, the 11:58 abort) ----
// When the engine changes (or Mac Status Bar goes off) Stage Manager, on only for our engine, goes back off. SpringBoard's own reaction to that switch
// (-[SBFluidSwitcherViewController _chamoisWindowingUIEnabledDefaultChangeHandler], 16.7.7 disassembled): with an app in front it makes a transition
// that keeps the windows of roles 1-2 and empties 5-9, and its Dosido modifier looks the stage up among the switcher's app layouts (-visibleAppLayouts:
// -indexOfObject: of the from and to layouts, then -subarrayWithRange:) -- a stage of three windows is not among them, NSNotFound, NSRangeException,
// SpringBoard aborted (iPad 2, 4 Oct 11:58: engine set to Aerial, no respring, three Fit windows; our watcher switched Stage Manager off 10 s later;
// the same code since 1.1.x). With no app in front (Home Screen, App Library, App Switcher) the handler makes no transition. So the switch-off waits
// until no app is in front or the stage in front has one window, and every multi-window stage is cut back to its primary window first
// (DMSMFlattenStages), as the other switch-off already did afterwards. What DMStageManagerWatch does now, from what it sees (Mac test:
// tools/test-smcheck16.m): sinceSeen = seconds since Stage Manager was first seen not to be the engine (< 0: not yet seen), msbOff = Mac Status Bar
// switched off or removed (no 10 s start-up wait), smOn = Stage Manager is on, appInFront / frontWindows = an app in front and the windows of the
// iPad's stage in front.
MSBD_STAGE_MODULE_SHARED int DMSMEngineOffStep(double sinceSeen, BOOL msbOff, BOOL smOn, BOOL appInFront, NSUInteger frontWindows) {
    if (!msbOff && (sinceSeen < 0 || sinceSeen < 10.0)) return DMSMOffWait;   // (not during start-up, before the engine is known)
    if (!smOn) return DMSMOffForget;
    if (appInFront && frontWindows > 1) return DMSMOffWait;   // (SpringBoard's switch-off transition would have to drop windows: not now)
    return DMSMOffNow;
}
// SpringBoard's own handler of the switch (DMSMDefaultChangeHook, StatusBar.x) with our engine's ownership: 0 run Apple's handler, 1 wait (a switch-off
// that would drop windows: an app in front with more than one window), 2 nothing to switch (the setting is back as SpringBoard shows it).
// known = the switcher's state could be read; ours = Stage Manager's UI went on for our engine in this SpringBoard (DMSMOwnsStageUI).
MSBD_STAGE_MODULE_SHARED int DMSMHandlerStep(BOOL known, BOOL ours, BOOL settingOn, BOOL uiOn, BOOL appMode, NSUInteger windows) {
    if (!known || !ours) return DMSMHandlerRun;
    if (!settingOn && uiOn) return DMSMEngineOffStep(10, YES, YES, appMode, windows) == DMSMOffWait ? DMSMHandlerWait : DMSMHandlerRun;
    if (settingOn == uiOn) return DMSMHandlerSkip;
    return DMSMHandlerRun;
}
// Whose Stage Manager UI it is (1.3.4 re-check F1): SpringBoard runs its handler as a later main-queue block, after the new value is readable -- the
// watcher's 0.4 s tick can come in between and read the setting as off: then our engine counted as off (it needs the setting on) and the watcher had
// already dropped its ownership key, so the hook let Apple's handler run with three windows in front (the abort again, about 1 in 6 tries for an
// outside writer: Mac Status Bar switched off or removed, the engine changed and Stage Manager switched off). Ownership is a flag of this SpringBoard
// now: noted whenever the engine runs or the key says Stage Manager was on for it, and kept until the respring -- never hung on the watcher's latest
// reading of the setting that just changed. Keeping it longer costs nothing: it only lets a switch-off that would drop windows wait for a safe moment.
MSBD_STAGE_MODULE_SHARED BOOL gSMOwnsStageUI = NO;
MSBD_STAGE_MODULE_SHARED void DMSMNoteOwnStageUI(void) { gSMOwnsStageUI = YES; }
MSBD_STAGE_MODULE_SHARED BOOL DMSMOwnsStageUIWith(BOOL engineNow, BOOL keyPresent) {
    if (engineNow || keyPresent) gSMOwnsStageUI = YES;
    return gSMOwnsStageUI;
}
// ---- iPadOS 16.0: the group shift after the layout pass (sm-160 follow-up, 1.3.4 logic test) ----
// Right after its layout pass (-modelForPreferredModel:...), iPadOS 16.0's calculator (-[SBDisplayItemLayoutAttributesCalculator
// _appLayoutByPerformingAutoLayoutIfNeededInAppLayout:...], a block run through -modelByModifyingModelWithBlock:, decompiled from 20A371 / 20A5349b)
// moves the whole group of windows sideways: left-to-right by min(0, max(stage x, container centre - group width / 2) - group x), right-to-left by
// max(0, min(stage max x, container centre + group width / 2) - group max x), through -setBoundingBox: and every window's -setCenter:forItem:. With
// our full-width stage frame that pulls a group lying right of the centred place back to the middle (a lone window in the right half: 208 pt on an
// 11" iPad in portrait). 16.1+ has no such block. Our engine keeps windows where they are put: while that block runs (the calculator running, its
// pass over) a centre keeps its x and so does the bounding box. SMLayout160's hooks and SMLayout16's -setCenter:forItem: call these; the Mac test
// (tools/test-smcheck16.m) plays the calculator's decoded order on stand-ins.
static int gSMCalc160Depth = 0;     // (the 16.0 calculator's auto layout is running)
MSBD_STAGE_MODULE_SHARED BOOL gSMPostPass160 = NO;    // (... and its layout pass is over: what moves now is the group shift)
MSBD_STAGE_MODULE_SHARED void DMSMCalc160Enter(void) { gSMCalc160Depth++; gSMPostPass160 = NO; }
MSBD_STAGE_MODULE_SHARED void DMSMCalc160Exit(void) { if (gSMCalc160Depth > 0) gSMCalc160Depth--; gSMPostPass160 = NO; }
MSBD_STAGE_MODULE_SHARED void DMSMPass160Begin(void) { gSMPostPass160 = NO; }
MSBD_STAGE_MODULE_SHARED void DMSMPass160End(void) { gSMPostPass160 = gSMCalc160Depth > 0; }
// The x a centre or the bounding box gets: its own while the group shift runs and our engine places windows freely, else the one asked for.
MSBD_STAGE_MODULE_SHARED CGFloat DMSMShift160X(BOOL freePlacement, CGFloat asked, CGFloat own) { return gSMPostPass160 && freePlacement && isfinite(own) ? own : asked; }
// ---- window sizes kept in points (iPadOS 17) ----
// iPadOS 17 keeps a window's size in SBDisplayItemAttributedSize._private_opaqueSize as POINTS where SpringBoard writes it itself (read on 17.5.1
// 21F90: {700, 747.05} type 0 with the reference rect {1366, 1024}); 16.x keeps fractions of the reference rect there. Apple's reading,
// -[SBDisplayItemLayoutAttributes _sizeForAttributedSize:inBounds:defaultSize:screenEdgePadding:], measured on the device: while BOTH parts are at
// most 10 they are fractions of the reference rect (of the bounds when it has none), else both are points ({10, 0.5} -> 13660 x 512 in big bounds,
// {10.5, 0.5} -> 10.5 x 0.5); results are clamped to the bounds. The engine's one model stays fractions of the reference rect: our reader refused
// every size SpringBoard had written ("attributedSize: not a size: {700, 747.05}"), so every join, restore and layout plan was refused and Stage
// Manager's own choice stood -- e.g. an app opened from the Dock coming back with the stage it was last in, a second app joining it (KT, 1.4.5 on
// 17.5.1 with TrollPad). Now a size with a part over 10 is read as points and turned into fractions (Apple's own threshold); where Apple's reading is
// the points one (asked once of a fresh attributes object, no other effect: DMSMPointSizes, never the version number) sizes are handed over in points,
// as SpringBoard writes them, so no threshold can misread one.
MSBD_STAGE_MODULE_SHARED int gSMPointSizes = -1;   // (-1 not asked yet, 0 fractions, 1 points)
static CGSize DMSMRefSizeOr(CGRect ref) {   // (the reference rect's size, or the screen as it is now when the attributes keep none -- Apple's bounds)
    if (isfinite(ref.size.width) && isfinite(ref.size.height) && ref.size.width >= 1.0 && ref.size.height >= 1.0 && ref.size.width < 100000 && ref.size.height < 100000) return ref.size;
    return DMSMMainScreenBounds().size;
}
static BOOL DMSMPointSizes(void) {
    if (gSMPointSizes >= 0) return gSMPointSizes == 1;
    if (DMSMLayoutGen() != 17) return NO;   // (iPadOS 16's layout engine keeps fractions: nothing asked, nothing changed there)
    gSMPointSizes = 0;
    Class c = objc_getClass("SBDisplayItemLayoutAttributes");
    SEL s = sel_registerName("_sizeForAttributedSize:inBounds:defaultSize:screenEdgePadding:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMSigSizeForAttr()]) return NO;
    @try {
        id a = [[c alloc] init];
        if (!a) return NO;
        CGSize (*sizeFor)(id, SEL, DMSMAttributedSize, CGRect, CGSize, double) = (CGSize (*)(id, SEL, DMSMAttributedSize, CGRect, CGSize, double))objc_msgSend;
        CGRect b = CGRectMake(0, 0, 1366, 1024);
        DMSMAttributedSize pts = { CGSizeMake(700, 747), b, 0 }, frac = { CGSizeMake(0.5, 0.5), b, 0 };
        CGSize rp = sizeFor(a, s, pts, b, CGSizeMake(500, 600), 0), rf = sizeFor(a, s, frac, b, CGSizeMake(500, 600), 0);
        if (fabs(rp.width - 700) < 0.5 && fabs(rp.height - 747) < 0.5 && fabs(rf.width - 683) < 0.5 && fabs(rf.height - 512) < 0.5) gSMPointSizes = 1;
    } @catch (id e) { gSMPointSizes = 0; }
    DMLog(gSMPointSizes == 1 ? @"[smcheck] window sizes: SpringBoard keeps them in points here (iPadOS 17): read as points, handed over in points"
                             : @"[smcheck] window sizes: Apple's reading is not the points one here: fractions are handed over");   // (asked at first use, never at start)
    return gSMPointSizes == 1;
}
// Apple's size -> ours: a part over 10 means both are points (Apple's threshold); zero parts stay zero ("not set": Apple works them out).
static DMSMAttributedSize DMSMSizeFromApple(DMSMAttributedSize s) {
    if (DMSMLayoutGen() != 17) return s;   // (iPadOS 16: fractions only, a part over 4 stays refused as before)
    if (!isfinite(s.normalizedSize.width) || !isfinite(s.normalizedSize.height)) return s;   // (the sense check refuses it)
    if (!(s.normalizedSize.width > 10.0 || s.normalizedSize.height > 10.0)) return s;      // (fractions: our model already)
    CGSize ref = DMSMRefSizeOr(s.referenceBounds);
    if (!(ref.width >= 1.0) || !(ref.height >= 1.0)) return s;
    BOOL kept = isfinite(s.referenceBounds.size.width) && s.referenceBounds.size.width >= 1.0 && s.referenceBounds.size.height >= 1.0;
    s.normalizedSize = CGSizeMake(s.normalizedSize.width / ref.width, s.normalizedSize.height / ref.height);
    if (!kept) s.referenceBounds = CGRectMake(0, 0, ref.width, ref.height);
    return s;
}
// Ours -> Apple's: in points where Apple keeps points (a real window is always over 10 pt one way); full width and height (3) and unset sizes as they are.
static DMSMAttributedSize DMSMSizeForApple(DMSMAttributedSize s) {
    if (s.type == 3 || !DMSMPointSizes()) return s;
    if (!(s.normalizedSize.width > 0) || !(s.normalizedSize.height > 0)) return s;
    CGSize ref = DMSMRefSizeOr(s.referenceBounds);
    if (!(ref.width >= 1.0) || !(ref.height >= 1.0)) return s;
    CGSize pts = CGSizeMake(s.normalizedSize.width * ref.width, s.normalizedSize.height * ref.height);
    if (!(pts.width > 10.0 || pts.height > 10.0)) return s;   // (could be taken for a fraction: the fraction itself, read the same way)
    s.normalizedSize = pts;
    return s;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrAttributedSize(id attrs, DMSMAttributedSize *out) {
    if (!DMSMIsAttrs(attrs)) return NO;
    if (DMSMSizedModel()) {
        SEL get = NSSelectorFromString(@"sizeInBounds:");
        if (!DMSMSigOK(attrs, get, DMSMSigInBounds(), "sizeInBounds:")) return NO;
        CGRect scr = DMSMMainScreenBounds();
        if (CGRectIsEmpty(scr)) { DMSMAPIFail(@"sizeInBounds:", @"no screen to read it in"); return NO; }
        CGSize raw = ((CGSize (*)(id, SEL, CGRect))objc_msgSend)(attrs, get, CGRectMake(0, 0, 1, 1));
        DMSMAttributedSize s = { DMSMSizedFraction(raw, scr.size), CGRectMake(0, 0, scr.size.width, scr.size.height), 0 };
        if (!DMSMSizeReadSane(s)) { DMSMAPIFail(@"sizeInBounds:", [@"not a size: " stringByAppendingString:DMSMSizeText(s)]); return NO; }
        if (out) *out = s;
        return YES;
    }
    SEL sel = NSSelectorFromString(@"attributedSize");
    if (!DMSMSigOK(attrs, sel, DMSMSigSize(), "attributedSize")) return NO;
    DMSMAttributedSize raw = ((DMSMAttributedSize (*)(id, SEL))DMSM_MSG_STRET)(attrs, sel), s = DMSMSizeFromApple(raw);   // (points -> fractions, iPadOS 17; stret: the Mac test)
    if (!DMSMSizeReadSane(s)) { DMSMAPIFail(@"attributedSize", [@"not a size: " stringByAppendingString:DMSMSizeText(raw)]); return NO; }
    if (out) *out = s;
    return YES;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMAttrCenter(id attrs, CGPoint *out) {
    if (!DMSMIsAttrs(attrs)) return NO;
    if (DMSMSizedModel()) {
        SEL get = NSSelectorFromString(@"centerInBounds:");
        if (!DMSMSigOK(attrs, get, DMSMSigInBounds(), "centerInBounds:")) return NO;
        CGRect scr = DMSMMainScreenBounds();
        if (CGRectIsEmpty(scr)) { DMSMAPIFail(@"centerInBounds:", @"no screen to read it in"); return NO; }
        CGPoint raw = ((CGPoint (*)(id, SEL, CGRect))objc_msgSend)(attrs, get, CGRectMake(0, 0, 1, 1));
        CGSize f = DMSMSizedFraction(CGSizeMake(raw.x, raw.y), scr.size);
        CGPoint c = CGPointMake(f.width, f.height);
        if (!DMSMCenterSane(c, NO)) { DMSMAPIFail(@"centerInBounds:", [@"not a center: " stringByAppendingString:NSStringFromCGPoint(c)]); return NO; }
        if (out) *out = c;
        return YES;
    }
    SEL sel = NSSelectorFromString(@"normalizedCenter");
    if (!DMSMSigOK(attrs, sel, DMSMSigCenter(), "normalizedCenter")) return NO;
    CGPoint c = ((CGPoint (*)(id, SEL))objc_msgSend)(attrs, sel);
    if (!DMSMCenterSane(c, NO)) { DMSMAPIFail(@"normalizedCenter", [@"not a center: " stringByAppendingString:NSStringFromCGPoint(c)]); return NO; }
    if (out) *out = c;
    return YES;
}
// 1.7.5 item 8: Stage Manager (17, 18) keeps a second size for each window, the size the user had given it before it was made smaller to make room for
// others (-attributedUserSizeBeforeOverlapping), and gives it back once the window overlaps nothing -- alone in a stage of its own: a window brought
// from another desktop (Go to the App's Desktop off), a window that leaves its stage. A size we hand over (the Window menu's layouts, Fit to Window's
// tiles and its spread, a turn, Menu Bar Size's refit) set only the window's size, so such a window came back at its size from before: Clock at
// 546 x 461 brought to Desktop 2 came at 820 x 737, the size it had when it joined Settings (A12Z 18.5; size before overlapping 820 x 737 at the
// switch, "unspecified" after). The size we hand over is the user's size: it is that one too. Only where the method is there with the size's type
// (16 has no such size): anywhere else nothing changes, and nothing is refused.
static id DMSMAttrWithUserSizeToo(id attrs, DMSMAttributedSize apple) {
    SEL put = NSSelectorFromString(@"attributesByModifyingAttributedUserSizeBeforeOverlapping:");
    Method m = attrs ? class_getInstanceMethod(object_getClass(attrs), put) : NULL;
    if (!m) return attrs;
    static int sane = -1;
    if (sane < 0) {
        sane = [DMSMSigOfMethod(m) isEqualToString:DMSMSigWithSize()] ? 1 : 0;
        if (!sane) DMLog([NSString stringWithFormat:@"[smapi] the size before overlapping is %@ here, not %@: Stage Manager keeps its own", DMSMSigOfMethod(m), DMSMSigWithSize()]);
    }
    if (!sane) return attrs;
    id r = ((id (*)(id, SEL, DMSMAttributedSize))objc_msgSend)(attrs, put, apple);
    return DMSMIsAttrs(r) ? r : attrs;
}
// The attributesByModifying... family: a copy with one thing changed; nil (nothing changed anywhere) when refused.
MSBD_STAGE_MODULE_SHARED id DMSMAttrWithSize(id attrs, DMSMAttributedSize s) {
    if (!DMSMIsAttrs(attrs)) return nil;
    if (!DMSMSizeWriteSane(s)) { DMSMAPIFail(@"attributesByModifyingAttributedSize:", [@"refused to hand over " stringByAppendingString:DMSMSizeText(s)]); return nil; }
    if (DMSMSizedModel()) {   // (fractions of the screen as it is now: full width and height (type 3) = 1 x 1, a size of another reference rescaled)
        CGRect scr = DMSMMainScreenBounds();
        if (CGRectIsEmpty(scr)) { DMSMAPIFail(@"attributesByModifyingSize:", @"no screen to measure it in"); return nil; }
        CGSize f = s.normalizedSize;
        if (s.type == 3) f = CGSizeMake(1.0, 1.0);
        else if (s.referenceBounds.size.width > 0 && s.referenceBounds.size.height > 0)
            f = CGSizeMake(s.normalizedSize.width * s.referenceBounds.size.width / scr.size.width, s.normalizedSize.height * s.referenceBounds.size.height / scr.size.height);
        SEL put = NSSelectorFromString(@"attributesByModifyingSize:");
        if (!DMSMSigOK(attrs, put, DMSMSigWithCenter(), "attributesByModifyingSize:")) return nil;
        id r = ((id (*)(id, SEL, CGSize))objc_msgSend)(attrs, put, DMSMSizedValue(f, scr.size));
        return DMSMIsAttrs(r) ? r : nil;
    }
    SEL sel = NSSelectorFromString(@"attributesByModifyingAttributedSize:");
    if (!DMSMSigOK(attrs, sel, DMSMSigWithSize(), "attributesByModifyingAttributedSize:")) return nil;
    DMSMAttributedSize apple = DMSMSizeForApple(s);   // (in points where Apple keeps points, iPadOS 17)
    id r = ((id (*)(id, SEL, DMSMAttributedSize))objc_msgSend)(attrs, sel, apple);
    return DMSMIsAttrs(r) ? DMSMAttrWithUserSizeToo(r, apple) : nil;   // (the size before overlapping too: 1.7.5 item 8)
}
MSBD_STAGE_MODULE_SHARED id DMSMAttrWithCenter(id attrs, CGPoint c) {
    if (!DMSMIsAttrs(attrs)) return nil;
    if (!DMSMCenterSane(c, YES)) { DMSMAPIFail(@"attributesByModifyingNormalizedCenter:", [@"refused to hand over " stringByAppendingString:NSStringFromCGPoint(c)]); return nil; }
    if (DMSMSizedModel()) {
        CGRect scr = DMSMMainScreenBounds();
        if (CGRectIsEmpty(scr)) { DMSMAPIFail(@"attributesByModifyingCenter:", @"no screen to measure it in"); return nil; }
        CGSize v = DMSMSizedValue(CGSizeMake(c.x, c.y), scr.size);
        SEL put = NSSelectorFromString(@"attributesByModifyingCenter:");
        if (!DMSMSigOK(attrs, put, DMSMSigWithCenter(), "attributesByModifyingCenter:")) return nil;
        id r = ((id (*)(id, SEL, CGPoint))objc_msgSend)(attrs, put, CGPointMake(v.width, v.height));
        return DMSMIsAttrs(r) ? r : nil;
    }
    SEL sel = NSSelectorFromString(@"attributesByModifyingNormalizedCenter:");
    if (!DMSMSigOK(attrs, sel, DMSMSigWithCenter(), "attributesByModifyingNormalizedCenter:")) return nil;
    id r = ((id (*)(id, SEL, CGPoint))objc_msgSend)(attrs, sel, c);
    return DMSMIsAttrs(r) ? r : nil;
}
static id DMSMAttrWithLong(id attrs, NSString *name, long long v, long long lo, long long hi) {
    if (!DMSMIsAttrs(attrs)) return nil;
    if (v < lo || v > hi) { DMSMAPIFail(name, [NSString stringWithFormat:@"refused to hand over %lld", v]); return nil; }
    SEL sel = NSSelectorFromString(name);
    if (!DMSMSigOK(attrs, sel, DMSMSigWithLong(), name.UTF8String)) return nil;
    id r = ((id (*)(id, SEL, long long))objc_msgSend)(attrs, sel, v);
    return DMSMIsAttrs(r) ? r : nil;
}
MSBD_STAGE_MODULE_SHARED id DMSMAttrWithSizingPolicy(id attrs, long long p) { return DMSMAttrWithLong(attrs, @"attributesByModifyingSizingPolicy:", p, 0, 8); }
MSBD_STAGE_MODULE_SHARED id DMSMAttrWithLastInteractionTime(id attrs, long long t) { return DMSMAttrWithLong(attrs, @"attributesByModifyingLastInteractionTime:", t, 0, LLONG_MAX / 2); }
// iPadOS 17+: who decides a window's place. A window Stage Manager opened at its default place is "system managed" (SBDisplayItemLayoutAttributes
// -isPositionSystemManaged, new in 17: ivar _positionIsSystemManaged in every 17.0-18.6 SpringBoard.tbd); a window the user dragged is not
// (-[SBContinuousExposeWindowDragDestinationSwitcherModifier ...] sets NO when a lone window is put down, 17.6.1). 17's auto-layout only moves
// system-managed windows on its own: it re-centres a lone one and, with the window set unchanged, folds them back towards the middle
// (-[SBContinuousExposeAutoLayoutController _performAutoLayoutWithSpace:...] / -spaceByPerformingAutoLayoutWithSpace:..., 17.6.1). Every window our
// engine places is a window the user placed, so it is handed over as such (DMSMAttrWith, DMSMSetWindowGeometry): Stage Manager itself then leaves
// it where it is -- the cause, not the effect (the SMLayout17 hooks stay for the windows Stage Manager places itself). Only on the 17 table.
MSBD_STAGE_MODULE_SHARED unsigned gSMPlacedByUser = 0;   // (how many attributes went out marked "placed by the user": the diagnostics record)
static BOOL DMSMAttrSystemManaged(id attrs, BOOL *out) {
    SEL sel = NSSelectorFromString(@"isPositionSystemManaged");
    if (!DMSMIsAttrs(attrs) || !DMSMSigOK(attrs, sel, DMSMSigBool(), "isPositionSystemManaged")) return NO;
    BOOL v = ((BOOL (*)(id, SEL))objc_msgSend)(attrs, sel);
    if (out) *out = v;
    return YES;
}
static id DMSMAttrWithSystemManaged(id attrs, BOOL managed) {
    SEL sel = NSSelectorFromString(@"attributesByModifyingPositionIsSystemManaged:");
    if (!DMSMIsAttrs(attrs) || !DMSMSigOK(attrs, sel, DMSMSigWithBool(), "attributesByModifyingPositionIsSystemManaged:")) return nil;
    id r = ((id (*)(id, SEL, BOOL))objc_msgSend)(attrs, sel, managed);
    return DMSMIsAttrs(r) ? r : nil;
}
// The window as placed by the user (17 table only; 16 has no such flag). Never fatal: refused, the attributes go out as they were.
MSBD_STAGE_MODULE_SHARED id DMSMAttrPlacedByUser(id attrs) {
    if (!attrs || DMSMLayoutGen() != 17) return attrs;
    BOOL managed = NO;
    if (DMSMAttrSystemManaged(attrs, &managed) && !managed) return attrs;   // (already the user's)
    id a = DMSMAttrWithSystemManaged(attrs, NO);
    if (!a) return attrs;
    if (gSMPlacedByUser < 100000) gSMPlacedByUser++;
    if (gSMPlacedByUser == 1 || gSMPlacedByUser == 50) DMSM17DiagSoon();   // (the diagnostics record says it happens)
    return a;
}
// New, empty attributes (a window with no earlier place).
MSBD_STAGE_MODULE_SHARED id DMSMAttrNew(void) {
    Class c = DMSMAttrClass();
    if (!c || ![c instancesRespondToSelector:@selector(init)]) return nil;
    id a = nil;
    @try { a = [[c alloc] init]; } @catch (NSException *e) { DMSMAPIFail(@"SBDisplayItemLayoutAttributes init", e.reason ?: @"exception"); a = nil; }
    return DMSMIsAttrs(a) ? a : nil;
}
// Size + center + policy (+ interaction time when >= 0) in one go: nil if any step is refused (never a half-changed copy).
MSBD_STAGE_MODULE_SHARED id DMSMAttrWith(id attrs, DMSMAttributedSize s, CGPoint c, long long policy, long long time) {
    id a = DMSMAttrWithSize(attrs, s);
    a = a ? DMSMAttrWithCenter(a, c) : nil;
    a = a ? DMSMAttrWithSizingPolicy(a, policy) : nil;
    if (a && time >= 0) a = DMSMAttrWithLastInteractionTime(a, time);
    return DMSMAttrPlacedByUser(a);   // (iPadOS 17+: placed by the user, Stage Manager keeps it there; 16: unchanged)
}

// ---- SBAppLayout (a stage), its items (SBDisplayItem), the switcher's list of stages ---------------------------------------------------------------
MSBD_STAGE_MODULE_SHARED id DMSMCoordinator(void) {
    Class c = objc_getClass("SBMainSwitcherControllerCoordinator");
    // (iPadOS 17+: only the coordinator that already exists -- +sharedInstance makes it when it is not there yet, and our hooks that read the stages
    //  run inside SpringBoard's switcher set-up: making it from in there is the recursive-singleton crash of the 18 audit (issue #1, Lock Screen
    //  manager). +sharedInstanceIfExists is on 17.0.3 and 18.2; not there yet = no stages, every caller handles nil. 16: unchanged.)
    if (c && DMSMLayoutGen() == 17 && [(id)c respondsToSelector:NSSelectorFromString(@"sharedInstanceIfExists")]) return DMCall(c, @"sharedInstanceIfExists");
    return c ? DMCall(c, @"sharedInstance") : nil;
}
MSBD_STAGE_MODULE_SHARED NSArray *DMSMRecentStages(void) {
    id l = DMCall(DMSMCoordinator(), @"recentAppLayouts");
    return [l isKindOfClass:[NSArray class]] ? l : nil;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsStage(id s) { Class c = objc_getClass("SBAppLayout"); return s && c && [s isKindOfClass:c]; }
// The stage's windows: item -> attributes (only pairs of the expected kinds).
MSBD_STAGE_MODULE_SHARED NSDictionary *DMSMStageItemsMap(id stage) {
    if (!DMSMIsStage(stage)) return nil;
    SEL sel = NSSelectorFromString(@"itemsToLayoutAttributesMap");
    if (!DMSMSigOK(stage, sel, DMSMSigObj(), "itemsToLayoutAttributesMap")) return nil;
    id m = ((id (*)(id, SEL))objc_msgSend)(stage, sel);
    if (![m isKindOfClass:[NSDictionary class]]) return nil;
    for (id k in m) if (!DMSMIsAttrs(((NSDictionary *)m)[k])) { DMSMAPIFail(@"itemsToLayoutAttributesMap", [NSString stringWithFormat:@"a value of class %@", NSStringFromClass([((NSDictionary *)m)[k] class])]); return nil; }
    return m;
}
MSBD_STAGE_MODULE_SHARED NSString *DMSMItemBundle(id item) {
    id b = DMCall(item, @"bundleIdentifier");
    return [b isKindOfClass:[NSString class]] ? b : nil;
}
// The window's own identifier: its scene's ("sceneID:<bundle>-<suffix>"; SMWindowKey.h). nil when it can't be read as expected.
static NSString *DMSMItemUid(id item) {
    SEL u = NSSelectorFromString(@"uniqueIdentifier");
    if (!item || ![item respondsToSelector:u] || !DMSMSigOK(item, u, DMSMSigObj(), "uniqueIdentifier")) return nil;
    id s = ((id (*)(id, SEL))objc_msgSend)(item, u);
    return [s isKindOfClass:[NSString class]] && [s length] ? s : nil;
}
// The window's layout role in its stage (1 primary, 2 side, 4 centre, 5-9 additional sides 0-4 -- read on 16.7.7; SMRoles.h).
MSBD_STAGE_MODULE_SHARED BOOL DMSMStageRoleOfItem(id stage, id item, long long *out) {
    if (!DMSMIsStage(stage) || !item) return NO;
    SEL sel = NSSelectorFromString(@"layoutRoleForItem:");
    if (!DMSMSigOK(stage, sel, DMSMSigRole(), "layoutRoleForItem:")) return NO;
    long long r = ((long long (*)(id, SEL, id))objc_msgSend)(stage, sel, item);
    if (r < 0 || r > 64) { DMSMAPIFail(@"layoutRoleForItem:", [NSString stringWithFormat:@"not a role: %lld", r]); return NO; }
    if (out) *out = r;
    return YES;
}
MSBD_STAGE_MODULE_SHARED id DMSMStageDisplayIdentity(id stage) { return DMSMIsStage(stage) ? DMCall(stage, @"preferredDisplayIdentity") : nil; }
MSBD_STAGE_MODULE_SHARED id DMSMStageWithAttrs(id stage, id attrs, id item) {
    if (!DMSMIsStage(stage) || !DMSMIsAttrs(attrs) || !item) return nil;
    SEL sel = NSSelectorFromString(@"appLayoutByModifyingLayoutAttributes:forItem:");
    if (!DMSMSigOK(stage, sel, DMSMSigObjObjObj(), "appLayoutByModifyingLayoutAttributes:forItem:")) return nil;
    id r = ((id (*)(id, SEL, id, id))objc_msgSend)(stage, sel, attrs, item);
    return DMSMIsStage(r) ? r : nil;
}
static id DMSMStageWithoutRole(id stage, long long role) {
    if (!DMSMIsStage(stage)) return nil;
    SEL sel = NSSelectorFromString(@"appLayoutByRemovingItemInLayoutRole:");
    if (!DMSMSigOK(stage, sel, DMSMSigWithLong(), "appLayoutByRemovingItemInLayoutRole:")) return nil;
    id r = ((id (*)(id, SEL, long long))objc_msgSend)(stage, sel, role);
    return DMSMIsStage(r) ? r : nil;
}
// The window in that role as a stage of its own: Apple's leaf app layout (that item with its attributes, configuration full, the stage's
// environment, hidden state and display). iPadOS 16.2 and 16.3 have no -appLayoutByRemovingItemInLayoutRole: (it came in 16.4); this gives the
// same single-window stage in one step (DMSMStageCutToPrimary).
static id DMSMStageLeaf(id stage, long long role) {
    if (!DMSMIsStage(stage)) return nil;
    SEL sel = NSSelectorFromString(@"leafAppLayoutForRole:");
    if (!DMSMSigOK(stage, sel, DMSMSigWithLong(), "leafAppLayoutForRole:")) return nil;
    id r = ((id (*)(id, SEL, long long))objc_msgSend)(stage, sel, role);
    return DMSMIsStage(r) ? r : nil;
}
#include "SMGestureHold.h"   // (a switcher gesture's stage is left alone until its transition is over: 1.4.5, issue #7)
// The switcher's model of stages, and a stage replaced in it (a window's attributes changed in place).
MSBD_STAGE_MODULE_SHARED id DMSMSwitcherModel(void) {
    id m = nil; @try { m = [DMSMCoordinator() valueForKey:@"_mainSwitcherModel"]; } @catch (id e) { m = nil; }
    return m;
}
// (StatusBar.x keeps the front window for one tick: told here whenever our code changes the stage model or asks for a transition)
MSBD_STAGE_MODULE_SHARED void (*gDMSMModelChanged)(void) = NULL;
MSBD_STAGE_MODULE_SHARED BOOL DMSMReplaceStage(id stage, id newStage) {
    if (DMSMGestureHoldsStage(stage)) {   // (a stage a switcher gesture holds: replaced once its transition is over, if it is still there)
        DMSMAfterGesture(@"a window's place in its stage", ^{
            if ([DMSMRecentStages() indexOfObjectIdenticalTo:stage] == NSNotFound) { DMLog(@"[smgesture] a window's place in its stage: that stage changed meanwhile -- left"); return; }
            DMSMReplaceStage(stage, newStage);
        });
        return YES;
    }
    if (gDMSMModelChanged) gDMSMModelChanged();
    id model = DMSMSwitcherModel();
    SEL sel = NSSelectorFromString(@"replaceAppLayout:withAppLayout:");
    if (!DMSMIsStage(stage) || !DMSMIsStage(newStage) || !DMSMSigOK(model, sel, DMSMSigVoidObjObj(), "replaceAppLayout:withAppLayout:")) return NO;
    @try { ((void (*)(id, SEL, id, id))objc_msgSend)(model, sel, stage, newStage); }
    @catch (NSException *e) { DMSMAPIFail(@"replaceAppLayout:withAppLayout:", e.reason ?: @"exception"); return NO; }
    return YES;
}

// ---- entities and workspace transitions (how a window is asked for) -----------------------------------------------------------------------------
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsEntity(id e) { Class c = objc_getClass("SBDeviceApplicationSceneEntity"); return e && c && [e isKindOfClass:c]; }
static id DMSMApplication(NSString *bundle) {
    id ac = DMCall(objc_getClass("SBApplicationController"), @"sharedInstance");
    SEL sel = NSSelectorFromString(@"applicationWithBundleIdentifier:");
    if (!bundle.length || !DMSMSigOK(ac, sel, DMSMSigObjObj(), "applicationWithBundleIdentifier:")) return nil;
    return ((id (*)(id, SEL, id))objc_msgSend)(ac, sel, bundle);
}
// An app Stage Manager shows at one size only (made for the full screen: a scaled window): SpringBoard's own answer, with ours in it (MedusaRule.h).
MSBD_STAGE_MODULE_SHARED BOOL DMSMAppHasOneSize(NSString *bundle) {
    id app = DMSMApplication(bundle);
    SEL s = NSSelectorFromString(@"isMedusaCapable");
    return app && [app respondsToSelector:s] && DMSMSigOK(app, s, DMSMSigBool(), "isMedusaCapable") && !((BOOL (*)(id, SEL))objc_msgSend)(app, s);
}
// An app entity for the iPad's own display, or for another display through its scene manager.
static id DMSMEntityNew(id app, id provider, id identity) {
    Class c = objc_getClass("SBDeviceApplicationSceneEntity");
    if (!c || !app) return nil;
    id e = nil;
    // (Apple's init called through objc_msgSend, typed as an init: it takes alloc's +1 and gives back its own. Typed as a plain call, ARC released
    //  the alloc once more after the call: freed twice when the init fails and frees it itself, the Cocoa way. tools/test-smentitynew.sh)
    @try {
        if (provider && identity) {
            SEL init = NSSelectorFromString(@"initWithApplication:sceneHandleProvider:displayIdentity:");
            if ([c instancesRespondToSelector:init]) e = ((id __attribute__((ns_returns_retained)) (*)(id __attribute__((ns_consumed)), SEL, id, id, id))objc_msgSend)([c alloc], init, app, provider, identity);
        } else {
            SEL init = NSSelectorFromString(@"initWithApplicationForMainDisplay:");
            if ([c instancesRespondToSelector:init] && [DMSMSigOfMethod(class_getInstanceMethod(c, init)) isEqualToString:DMSMSigObjObj()]) e = ((id __attribute__((ns_returns_retained)) (*)(id __attribute__((ns_consumed)), SEL, id))objc_msgSend)([c alloc], init, app);
            else DMSMAPIFail(@"initWithApplicationForMainDisplay:", @"missing or another signature");
        }
    } @catch (NSException *x) { DMSMAPIFail(@"SBDeviceApplicationSceneEntity init", x.reason ?: @"exception"); e = nil; }
    return DMSMIsEntity(e) ? e : nil;
}
// A workspace entity's window: its scene's identifier (-[SBWorkspaceEntity uniqueIdentifier], the same string as its display item's). nil when none.
static NSString *DMSMEntityUid(id e) {
    SEL u = NSSelectorFromString(@"uniqueIdentifier");
    if (!e || ![e respondsToSelector:u] || !DMSMSigOK(e, u, DMSMSigObj(), "uniqueIdentifier")) return nil;
    id s = ((id (*)(id, SEL))objc_msgSend)(e, u);
    return [s isKindOfClass:[NSString class]] && [s length] ? s : nil;
}
MSBD_STAGE_MODULE_SHARED id DMSMEntityForItem(id item, id identity) {   // (Apple's own: the entity of that window on that display)
    id coord = DMSMCoordinator();
    SEL sel = NSSelectorFromString(@"_entityForDisplayItem:displayIdentity:");
    if (!item || ![coord respondsToSelector:sel] || !DMSMSigOK(coord, sel, DMSMSigObjObjObj(), "_entityForDisplayItem:displayIdentity:")) return nil;
    id e = nil;
    @try { e = ((id (*)(id, SEL, id, id))objc_msgSend)(coord, sel, item, identity); } @catch (NSException *x) { e = nil; }
    return DMSMIsEntity(e) ? e : nil;
}
// A transition context (SBWorkspaceApplicationSceneTransitionContext): what is in a role, and our writes.
MSBD_STAGE_MODULE_SHARED id DMSMCtxEntityForRole(id ctx, long long role, BOOL *ok) {
    SEL sel = NSSelectorFromString(@"entityForLayoutRole:");
    if (!DMSMSigOK(ctx, sel, DMSMSigObjLong(), "entityForLayoutRole:")) { if (ok) *ok = NO; return nil; }
    if (ok) *ok = YES;
    return ((id (*)(id, SEL, long long))objc_msgSend)(ctx, sel, role);
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMCtxCanWrite(id ctx) {
    return DMSMSigOK(ctx, NSSelectorFromString(@"setEntity:forLayoutRole:"), DMSMSigSetRole(), "setEntity:forLayoutRole:")
        && DMSMSigOK(ctx, NSSelectorFromString(@"setRequestedLayoutAttributes:forEntity:"), DMSMSigVoidObjObj(), "setRequestedLayoutAttributes:forEntity:");
}
// The window a transition brings forward is also the stage's frontmost (keyboard focus): optional, set when Apple has it.
static void DMSMCtxMarkFrontmost(id ctx, id entity) {
    SEL sel = NSSelectorFromString(@"_setRequestedFrontmostEntity:");
    if (entity && [ctx respondsToSelector:sel] && DMSMSigOK(ctx, sel, DMSMSigVoidObj(), "_setRequestedFrontmostEntity:")) ((void (*)(id, SEL, id))objc_msgSend)(ctx, sel, entity);
}
// ... and the transition's activating window, where a request brings a window of the stage forward as Stage Manager's own bring-to-front does (a tap
// on a window, a resize, a drag: -[SBMainSwitcherControllerCoordinator _configureRequest:forSwitcherTransitionRequest:withEventLabel:] names the
// whole stage, the window brought forward as the activating entity, 16.3.1 read). Optional, set when Apple has it.
MSBD_STAGE_MODULE_SHARED void DMSMCtxMarkActivating(id ctx, id entity) {
    SEL sel = NSSelectorFromString(@"setActivatingEntity:");
    if (entity && [ctx respondsToSelector:sel] && DMSMSigOK(ctx, sel, DMSMSigVoidObj(), "setActivatingEntity:")) ((void (*)(id, SEL, id))objc_msgSend)(ctx, sel, entity);
}
// A PLAN = every window a transition names: @[entity, role, attributes] each. Checked as a whole BEFORE anything is written (review S2): entities of
// the entity class, roles in range and each used once, attributes of the attributes class with a sane size and center. Then written in one go;
// if a write throws anyway, the roles already written are emptied again, so Apple's context is left as it was (the roles we write into were empty
// or are rewritten by the same plan). allowed: the roles a NEW window may take (nil = any role up to the highest window role, at least 8 as before
// sm-nolimit: 1..9 on 16.7.7 -- for windows asked for again in their own).
#if DEBUG
MSBD_STAGE_MODULE_SHARED int gSMSimulateWriteFail = -1;   // (debug /tmp/msb-sm-simulate-writefail: the Nth write throws, to test the roll-back)
#endif
// A context our plan was written into is marked (and so is a request of ours by its "MSBD..." event label): the desktop join in its -finalize
// leaves those alone and takes every other context with roles set as SpringBoard's own (SMDesktop.h DMSMJoinStageAsked).
MSBD_STAGE_MODULE_SHARED char kSMOwnCtxKey;
MSBD_STAGE_MODULE_SHARED void DMSMCtxMarkOurs(id ctx) { if (ctx) objc_setAssociatedObject(ctx, &kSMOwnCtxKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
MSBD_STAGE_MODULE_SHARED BOOL DMSMCtxIsOurs(id ctx) {
    if (!ctx) return NO;
    if (objc_getAssociatedObject(ctx, &kSMOwnCtxKey)) return YES;
    SEL rq = NSSelectorFromString(@"request"), lb = NSSelectorFromString(@"eventLabel");
    id req = [ctx respondsToSelector:rq] && DMSMSigOK(ctx, rq, DMSMSigObj(), "request") ? ((id (*)(id, SEL))objc_msgSend)(ctx, rq) : nil;
    id label = [req respondsToSelector:lb] && DMSMSigOK(req, lb, DMSMSigObj(), "eventLabel") ? ((id (*)(id, SEL))objc_msgSend)(req, lb) : nil;
    return [label isKindOfClass:[NSString class]] && [label hasPrefix:@"MSBD"];
}
// (M-2: also each WINDOW once -- two entities of one scene are one window in two roles, the layout state SpringBoard's orientation check aborts on
//  as "out of sync", 1.3.6's crash class; the engine named the app's default scene for each of an app's windows)
MSBD_STAGE_MODULE_SHARED BOOL DMSMPlanValid(NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, NSString **why) {
    NSMutableSet *roles = [NSMutableSet set], *entities = [NSMutableSet set], *windows = [NSMutableSet set];
    if (!plan.count) { if (why) *why = @"empty plan"; return NO; }
    for (NSArray *en in plan) {
        if (![en isKindOfClass:[NSArray class]] || en.count != 3) { if (why) *why = @"malformed entry"; return NO; }
        id e = en[0]; long long role = [en[1] longLongValue]; id a = en[2];
        if (!DMSMIsEntity(e)) { if (why) *why = [NSString stringWithFormat:@"not an app entity: %@", NSStringFromClass([e class])]; return NO; }
        if (role < 1 || role > MAX(8LL, DMSMRoleTop()) || (allowed && ![allowed containsObject:@(role)])) { if (why) *why = [NSString stringWithFormat:@"role %lld not allowed", role]; return NO; }
        if ([roles containsObject:@(role)]) { if (why) *why = [NSString stringWithFormat:@"role %lld twice", role]; return NO; }
        if ([entities containsObject:[NSValue valueWithNonretainedObject:e]]) { if (why) *why = @"one entity twice"; return NO; }
        [roles addObject:@(role)]; [entities addObject:[NSValue valueWithNonretainedObject:e]];
        NSString *w = DMSMEntityUid(e);
        if (w && [windows containsObject:w]) { if (why) *why = [NSString stringWithFormat:@"one window twice (%@)", w]; return NO; }
        if (w) [windows addObject:w];
        if (!DMSMIsAttrs(a)) { if (why) *why = [NSString stringWithFormat:@"not attributes: %@", NSStringFromClass([a class])]; return NO; }
        DMSMAttributedSize s; CGPoint c; long long t = 0, p = 0;
        if (!DMSMAttrAttributedSize(a, &s) || !DMSMAttrCenter(a, &c) || !DMSMAttrLastInteractionTime(a, &t) || !DMSMAttrSizingPolicy(a, &p)) { if (why) *why = @"attributes unreadable"; return NO; }
    }
    return YES;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMWritePlan(id ctx, NSArray<NSArray *> *plan, id frontEntity) {
    if (!DMSMCtxCanWrite(ctx)) return NO;
    // (1.9.5.2, SMDisplayMove.h: a request that moves a window between two displays names only windows SpringBoard can place, whoever planned it. NO: the
    //  caller puts SpringBoard's own roles back.)
    NSSet<NSString *> *may = DMSMMoveMay(ctx, nil);
    if (may) {
        NSMutableArray<NSString *> *named = [NSMutableArray array];
        for (NSArray *en in plan) [named addObject:DMSMEntityUid(en[0]) ?: @""];
        NSString *stray = DMSMMoveStray(named, may);
        if (stray) {
            DMLog([NSString stringWithFormat:@"[smmove] a plan for a window that moves between two displays names %@, which was not in sight: not written", stray.length ? stray : @"a window without an identifier"]);
            DM_FEATURE_MARK("sm-display-move-alone");
            return NO;
        }
    }
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:"), setA = NSSelectorFromString(@"setRequestedLayoutAttributes:forEntity:");
    NSMutableArray<NSNumber *> *written = [NSMutableArray array];
    @try {
        int n = 0;
        for (NSArray *en in plan) {
#if DEBUG
            if (gSMSimulateWriteFail >= 0 && n++ == gSMSimulateWriteFail) [NSException raise:@"DMSMSimulated" format:@"simulated write failure (debug)"];
#else
            (void)n;
#endif
            [written addObject:en[1]];
            ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, en[0], [en[1] longLongValue]);
            ((void (*)(id, SEL, id, id))objc_msgSend)(ctx, setA, en[2], en[0]);
        }
        DMSMCtxMarkOurs(ctx);   // (our plan: the desktop join leaves this context alone)
        if (frontEntity) DMSMCtxMarkFrontmost(ctx, frontEntity);
    } @catch (NSException *x) {
        for (NSNumber *r in written) @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, nil, r.longLongValue); } @catch (id y) {}
        DMSMAPIFail(@"transition plan", [NSString stringWithFormat:@"a write failed (%@): %lu role(s) emptied again", x.reason, (unsigned long)written.count]);
        return NO;
    }
    return YES;
}
// A workspace transition on a display (the iPad: nil identity) that names the plan's windows. YES when SpringBoard took the request. The plan is
// checked before the request is made: a refused plan asks for nothing (no half request).
// A plan that names a WHOLE stage (a Mac Switcher desktop: whole = YES). A role a transition's context leaves unset means "as it was": Stage Manager
// lays the requested windows over the stage on screen (and over the launched app's own stage) and keeps the windows in every other role -- a
// desktop asked for from a fuller one took the extra windows along (iPad 2, 3 Oct: Tips and Books went with Desktop 2, then back, each switch;
// emptying the context's roles with nil did nothing: they were already unset). SpringBoard empties a role with an SBEmptyWorkspaceEntity (+entity,
// read on 16.7.7), so every window role the plan does not name gets one (the side role 2, the centre role 4 and every additional side SpringBoard
// has -- 5 to 9 on 16.7.7 since 1.3.6's seven windows per desktop (SMRoles.h): with only 2 4 5 6 emptied, a desktop asked for from one of seven
// kept the left desktop's windows of roles 7-9; role 1 is always in a plan; role 3, the floating app, is not a window of a stage and stays). The
// engine's own requests add to the stage on screen and rely on the kept roles: whole = NO. (An emptied role whose window in the stage on screen the
// same plan names in another role takes that window out of the new stage: iPad 2, 4 Oct -- see DMMSWSMPlan.)
static id DMSMEmptyEntity(void) {
    Class c = objc_getClass("SBEmptyWorkspaceEntity");
    SEL s = NSSelectorFromString(@"entity");
    if (!c || ![c respondsToSelector:s] || !DMSMSigOK(c, s, DMSMSigObj(), "+entity")) return nil;
    id e = nil;
    @try { e = ((id (*)(id, SEL))objc_msgSend)(c, s); } @catch (NSException *x) { e = nil; }
    return [e isKindOfClass:c] ? e : nil;
}
// keep: the window roles left as they are besides the plan's own (nil: none) -- a launch's join keeps the roles of the stage on screen (their
// windows stay as they are) and empties only the rest: there SpringBoard would lay the launched app's own last stage under it, and every window
// that once shared that stage came along (KT 24 Oct, RC3: Sileo from the Dock brought Settings with it; StatusBar.x DMSMJoinDesktop).
MSBD_STAGE_MODULE_SHARED void DMSMCtxClearRolesExcept(id ctx, NSArray<NSArray *> *plan, NSSet<NSNumber *> *keep);
MSBD_STAGE_MODULE_SHARED void DMSMCtxClearOtherRoles(id ctx, NSArray<NSArray *> *plan) { DMSMCtxClearRolesExcept(ctx, plan, nil); }
MSBD_STAGE_MODULE_SHARED void DMSMCtxClearRolesExcept(id ctx, NSArray<NSArray *> *plan, NSSet<NSNumber *> *keep) {
    NSMutableSet *mine = [NSMutableSet set];
    for (NSArray *en in plan) [mine addObject:@([en[1] longLongValue])];
    if (keep) [mine unionSet:keep];
    SEL setE = NSSelectorFromString(@"setEntity:forLayoutRole:");
    if (!DMSMCtxCanWrite(ctx)) return;
    NSMutableArray *cleared = [NSMutableArray array];
    // (SpringBoard's own window roles when they were read -- also after the engine's table fell back to four, while a desktop of seven may still be
    //  on screen, as the role repair reads them -- else the engine's table; with the centre role 4)
    size_t nRoles = 0;
    const long long *list = DMSMRepairRoleList(&nRoles);
    NSMutableArray<NSNumber *> *roles = [NSMutableArray arrayWithObject:@4];
    for (size_t i = 0; i < nRoles; i++) if (list[i] != 1 && ![roles containsObject:@(list[i])]) [roles addObject:@(list[i])];
    [roles sortUsingSelector:@selector(compare:)];
    for (NSNumber *r in roles) {
        if ([mine containsObject:r]) continue;
        id empty = DMSMEmptyEntity();
        if (!empty) { DMSMAPIFail(@"SBEmptyWorkspaceEntity +entity", @"missing: the roles a whole stage does not name keep their windows"); return; }
        @try { ((void (*)(id, SEL, id, long long))objc_msgSend)(ctx, setE, empty, r.longLongValue); [cleared addObject:r]; }
        @catch (NSException *x) { DMSMAPIFail(@"setEntity:<empty> forLayoutRole:", x.reason ?: @"exception"); return; }
    }
    if (cleared.count && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smapi] %@: roles %@ set empty", keep ? @"only the plan and the stage on screen" : @"whole stage", [cleared componentsJoinedByString:@", "]]);
}
// keepRoles (not nil): besides the plan's, the window roles left as they are; every other one is emptied (DMSMCtxClearRolesExcept). nil: whole
// says (YES every role the plan does not name emptied, NO all of them left as they are).
// activates: the front window is the transition's activating window too (DMSMCtxMarkActivating) -- a window of the stage brought forward.
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestPlanAct(id identity, BOOL onMain, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity, BOOL whole, NSSet<NSNumber *> *keepRoles, BOOL activates);
// (1.8.9.8: a request without SpringBoard's animation -- the desktop brought back after a respring appears as it was, at once, without the windows'
//  zoom in from the Home Screen: 17.5.1, 9 Dec. The application context's -setAnimationDisabled:, as the Mac Switcher's quiet transitions use it on
//  15 (MSBDMacSwitcher.m DMMSWQuietTransition); not there or of another type: the animated way, as before. iPadOS 16 keeps SpringBoard's own way:
//  there the transition is over before SpringBoard's first lit frame (16.7.7, 4 of 4 resprings: the windows in it), while without the animation
//  SpringBoard waits for every app's first picture and showed the Home Screen for 7-8 s first, 4 of 6 resprings, 9 Dec)
MSBD_STAGE_MODULE_SHARED BOOL gSMRequestQuiet = NO;
static void DMSMCtxQuiet(id ctx) {
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 17) return;
    SEL s = NSSelectorFromString(@"setAnimationDisabled:");
    if (![ctx respondsToSelector:s] || !DMSMSigOK(ctx, s, DMSMSigVoidBool(), "setAnimationDisabled:")) return;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(ctx, s, YES);
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestPlanEx(id identity, BOOL onMain, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity, BOOL whole, NSSet<NSNumber *> *keepRoles) {
    return DMSMRequestPlanAct(identity, onMain, label, plan, allowed, frontEntity, whole, keepRoles, NO);
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestPlan(id identity, BOOL onMain, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity, BOOL whole) {
    return DMSMRequestPlanEx(identity, onMain, label, plan, allowed, frontEntity, whole, nil);
}
// (the last request was queued for after a switcher gesture rather than asked now: callers that change state after asking -- a minimized mark
//  dropped, a full-screen app sent away -- do so in a block queued after it, so a request left in the queue leaves their state alone too: 1.4.5
//  logic test F4. DMSMAfterRequest.)
MSBD_STAGE_MODULE_SHARED BOOL gSMRequestDeferred = NO;
MSBD_STAGE_MODULE_SHARED BOOL DMSMRequestPlanAct(id identity, BOOL onMain, NSString *label, NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, id frontEntity, BOOL whole, NSSet<NSNumber *> *keepRoles, BOOL activates) {
    gSMRequestDeferred = NO;
    if (DMSMGestureLive()) {   // (it would change a stage a switcher gesture holds -- its windows, or the stage on screen it adds to: asked for after it)
        NSMutableSet<NSString *> *ids = [NSMutableSet set];
        for (NSArray *en in plan) { NSString *u = [en isKindOfClass:[NSArray class]] && en.count ? DMSMEntityUid(en[0]) : nil; if (u) [ids addObject:u]; }
        if ((!whole && onMain && gSMGestureHeld.count) || DMSMGestureHoldsAny(ids)) {
            DMSMAfterGesture(label.length ? label : @"MSBDRequest", ^{ DMSMRequestPlanAct(identity, onMain, label, plan, allowed, frontEntity, whole, keepRoles, activates); });
            gSMRequestDeferred = YES;
            return YES;
        }
    }
    if (gDMSMModelChanged) gDMSMModelChanged();
    NSString *why = nil;
    if (!DMSMPlanValid(plan, allowed, &why)) { DMSMAPIFail(@"transition plan", [NSString stringWithFormat:@"%@ refused before asking: %@", label, why]); return NO; }
    id ws = DMCall(objc_getClass("SBMainWorkspace"), @"sharedInstance");
    __block BOOL wrote = NO, built = NO;
    void (^builder)(id) = ^(id req) {
        built = YES;
        SEL lab = NSSelectorFromString(@"setEventLabel:");
        // (always a label of ours: the desktop join recognises our own transitions by it when the context mark does not reach SpringBoard's final
        //  context -- unlabelled Fit requests showed up there as "no label", 1.3.5 logic test L3)
        NSString *ourLabel = label.length ? label : @"MSBDRequest";
        if ([req respondsToSelector:lab] && DMSMSigOK(req, lab, DMSMSigVoidObj(), "setEventLabel:")) ((void (*)(id, SEL, id))objc_msgSend)(req, lab, ourLabel);
        SEL mod = NSSelectorFromString(@"modifyApplicationContext:");
        if (!DMSMSigOK(req, mod, DMSMSigVoidObj(), "modifyApplicationContext:")) return;
        ((void (*)(id, SEL, id))objc_msgSend)(req, mod, ^(id ctx) { @try { wrote = DMSMWritePlan(ctx, plan, frontEntity); if (wrote && activates) DMSMCtxMarkActivating(ctx, frontEntity); if (wrote && keepRoles) DMSMCtxClearRolesExcept(ctx, plan, keepRoles); else if (wrote && whole) DMSMCtxClearOtherRoles(ctx, plan); if (wrote && gSMRequestQuiet) DMSMCtxQuiet(ctx); } @catch (id e) {} });
    };
    @try {
        if (!onMain) {
            id cfg = nil;
            for (UIScreen *sc in [UIScreen screens]) {
                id c = [sc respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall(sc, @"displayConfiguration") : nil;
                if (c && [DMCall(c, @"identity") isEqual:identity]) cfg = c;
            }
            SEL sel = NSSelectorFromString(@"requestTransitionWithOptions:displayConfiguration:builder:");
            if (cfg && [ws respondsToSelector:sel] && DMSMSigOK(ws, sel, DMSMSigRequestOnDisplay(), "requestTransitionWithOptions:displayConfiguration:builder:")) {
                BOOL taken = ((BOOL (*)(id, SEL, unsigned long long, id, id))objc_msgSend)(ws, sel, 0ULL, cfg, builder);
                if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smapi] %@ (display): taken %d, builder ran %d, plan written %d", label ?: @"request", taken, built, wrote]);
                return built ? wrote : YES;
            }
        }
        SEL sel = NSSelectorFromString(@"requestTransitionWithBuilder:");
        if (!DMSMSigOK(ws, sel, DMSMSigRequest(), "requestTransitionWithBuilder:")) return NO;
        BOOL taken = ((BOOL (*)(id, SEL, id))objc_msgSend)(ws, sel, builder);
        if (!taken) DMLog([NSString stringWithFormat:@"[smapi] %@: the workspace did not take the request", label ?: @"request"]);
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[smapi] %@: taken %d, builder ran %d, plan written %d", label ?: @"request", taken, built, wrote]);
        return built ? wrote : YES;   // (the answer is logged only: what NO means was not studied, and the builder normally runs inside the request; if SpringBoard runs it later, the plan was checked already)
    } @catch (NSException *e) { DMSMAPIFail(@"requestTransitionWithBuilder:", [NSString stringWithFormat:@"%@: %@", label, e.reason]); return NO; }
}

// ---- the start-up self-check ---------------------------------------------------------------------------------------------------------------------
// One row per class / method the engine needs: the signature we call it with (nil = only that it exists; hooks: the signature our hook is written
// for -- a hook of a method whose arguments changed would pass garbage on even to %orig). Keep in step with %group SMEngine and the wrappers above.
// alt: another name the same method has on some iPadOS (hooked under whichever exists); layout: 0 = both layout engines, 16 = only with iPadOS 16's
// SBChamoisOverlappingController, 17 = only with iPadOS 17's SBContinuousExposeAutoLayoutController (DMSMLayoutGen).
// need: core (every row that does not say otherwise) = missing or different keeps the engine off; optional = only `feature` depends on it, the
// engine runs without it -- rows with the same feature are alternatives (one is enough; the code asks DMSMRowPassed which one to use), and a
// missing optional row is logged once and listed in the verdict ("optional") and in Report a Problem. ivar: the row is an instance variable
// (sel = its name) whose type encoding must start with this.
// variant: "<group>/<name>" -- the same job done by another set of methods on other iPadOS versions (sm-160: iPadOS 16.0 and 16.1 keep a window's
// size and centre as plain values, and 16.0 has its own layout pass and size grid). A group is there when ALL rows of one of its variants are; the
// first variant in table order that is there is the one used (the one built and tested on 16.7.7 comes first, so 16.2+ always use it), the others
// are adapters. No variant there = the first variant's rows are the core problems. The code asks DMSMVariantIs which variant the check chose --
// never the iPadOS version; and only the chosen variant's hooks are installed and checked to have gone in.
enum { DMSMNeedCore = 0, DMSMNeedOptional = 1 };
typedef struct { const char *cls; const char *sel; BOOL classMethod; BOOL hooked; NSString *(*sig)(void); const char *alt; int layout; int need; const char *feature; const char *ivar; const char *variant; } DMSMNeed;
DMSM_SIG(DMSMSigVoid, @encode(void))
DMSM_SIG(DMSMSigDouble, @encode(double))
DMSM_SIG(DMSMSigVoidBool, @encode(void), @encode(BOOL))
DMSM_SIG(DMSMSigVoidDouble, @encode(void), @encode(double))
DMSM_SIG(DMSMSigVoidULL, @encode(void), @encode(unsigned long long))
DMSM_SIG(DMSMSigULL, @encode(unsigned long long))
DMSM_SIG(DMSMSigStageArea, @encode(CGRect), @encode(id), @encode(id), @encode(double), @encode(CGRect), @encode(BOOL), @encode(BOOL), @encode(double))
DMSM_SIG(DMSMSigAutoLayout, @encode(id), @encode(id), @encode(id), @encode(id), @encode(id), @encode(double), @encode(CGRect), @encode(double), @encode(BOOL), @encode(BOOL), @encode(UIEdgeInsets))
DMSM_SIG(DMSMSigVoid3, @encode(void), @encode(id), @encode(id), @encode(id))
DMSM_SIG(DMSMSigExpandH, @encode(void), @encode(id), @encode(id), @encode(id), @encode(id), @encode(id), @encode(CGRect))
DMSM_SIG(DMSMSigExpandV, @encode(void), @encode(id), @encode(id), @encode(id), @encode(CGRect))
DMSM_SIG(DMSMSigCenterH, @encode(void), @encode(id), @encode(CGRect))
DMSM_SIG(DMSMSigCenterV, @encode(void), @encode(id), @encode(id), @encode(CGRect))
DMSM_SIG(DMSMSigDodge, @encode(void), @encode(id), @encode(id), @encode(id), @encode(CGRect))
DMSM_SIG(DMSMSigSetCenter, @encode(void), @encode(CGPoint), @encode(id))
DMSM_SIG(DMSMSigCenterFor, @encode(CGPoint), @encode(id))
DMSM_SIG(DMSMSigSizeFor, @encode(CGSize), @encode(id))                                     // -[SBChamoisOverlappingModel sizeForItem:] (optional edge rule, DMSMHookConstrain16)
DMSM_SIG(DMSMSigPointInside, @encode(BOOL), @encode(CGPoint), @encode(id))
DMSM_SIG(DMSMSigHitTest, @encode(id), @encode(CGPoint), @encode(id))
DMSM_SIG(DMSMSigGridSize, @encode(CGSize), @encode(CGSize), @encode(id), @encode(id), @encode(CGRect))
DMSM_SIG(DMSMSigStripHidden, @encode(BOOL), @encode(id), @encode(long long))
// (iPadOS 16.0 / 16.1, from their dyld_shared_caches: 20A371 and 20A5349b for 16.0, 20B82 for 16.1 -- sm-160)
DMSM_SIG(DMSMSigInitialStageFrame, @encode(CGRect), @encode(id), @encode(long long), @encode(id), @encode(double), @encode(double), @encode(CGRect), @encode(BOOL), @encode(BOOL))
DMSM_SIG(DMSMSigPreferredModel, @encode(id), @encode(id), @encode(CGRect), @encode(id), @encode(id), @encode(id))   // -modelForPreferredModel:initialStageFrame:...
DMSM_SIG(DMSMSigVoid5, @encode(void), @encode(id), @encode(id), @encode(id), @encode(id), @encode(id))
DMSM_SIG(DMSMSigGridObject, @encode(CGSize), @encode(CGSize), @encode(CGRect), @encode(long long), @encode(id), @encode(double), @encode(id))   // -[SBDisplayItemLayoutGrid nearestGridSizeForProposedSize:...]
DMSM_SIG(DMSMSigMinGrid, @encode(CGSize), @encode(CGRect), @encode(long long), @encode(id), @encode(double), @encode(id))   // -[SBDisplayItemLayoutGrid minGridSizeForBounds:...]
DMSM_SIG(DMSMSigAutoLayoutIfNeeded, @encode(id), @encode(id), @encode(long long), @encode(id), @encode(double), @encode(double), @encode(id), @encode(id), @encode(CGRect), @encode(BOOL), @encode(BOOL))   // -[SBDisplayItemLayoutAttributesCalculator _appLayoutByPerformingAutoLayoutIfNeededInAppLayout:...]
DMSM_SIG(DMSMSigVoidRect, @encode(void), @encode(CGRect))                              // -[SBChamoisOverlappingModel setBoundingBox:]
// (iPadOS 17 layout engine, SBContinuousExposeAutoLayout*: signatures as in the 17.0.3 runtime headers, MTACS/iOS-17-Runtime-Headers)
DMSM_SIG(DMSMSigCGSize, @encode(CGSize))                                                                 // -[SBContinuousExposeAutoLayoutItem size]
DMSM_SIG(DMSMSigVoidPoint, @encode(void), @encode(CGPoint))                                              // -setPosition:
DMSM_SIG(DMSMSigStageArea17, @encode(CGRect), @encode(id), @encode(id))                                  // -stageAreaForSpace:configuration:
DMSM_SIG(DMSMSigAutoLayout17, @encode(id), @encode(id), @encode(id), @encode(id), @encode(unsigned long long))   // -spaceByPerformingAutoLayoutWithSpace:previousSpace:configuration:options:
DMSM_SIG(DMSMSigPerform17, @encode(CGRect), @encode(id), @encode(id), @encode(UIEdgeInsets))             // -_performAutoLayoutWithSpace:configuration:stageInset:
DMSM_SIG(DMSMSigSnap17, @encode(void), @encode(id), @encode(CGRect), @encode(id))                        // -snapPositionToNearestEdgesIfNecessaryForSpace:stageArea:configuration:
// (sm-free: the Home rule and the Home gesture)
DMSM_SIG(DMSMSigVoidLong, @encode(void), @encode(long long))                                             // -setRequestedUnlockedEnvironmentMode:
// (1.3.9: the windows keep still during a Home gesture with Reduce Motion off)
DMSM_SIG(DMSMSigRectIndex, @encode(CGRect), @encode(unsigned long long))                                 // -[SBHomeGestureSwitcherModifier frameForIndex:]
DMSM_SIG(DMSMSigDoubleIndex, @encode(double), @encode(unsigned long long))                               // -scaleForIndex:
DMSM_SIG(DMSMSigBoolIndex, @encode(BOOL), @encode(unsigned long long))                                   // -_isSelectedAppLayoutAtIndex:
static const DMSMNeed kSMNeeds[] = {
    // the stage model: a window's attributes, the stage, its items
    {"SBDisplayItemLayoutAttributes", "init", NO, NO, NULL},
    {"SBDisplayItemLayoutAttributes", "lastInteractionTime", NO, NO, DMSMSigTime},
    {"SBDisplayItemLayoutAttributes", "sizingPolicy", NO, NO, DMSMSigTime},
    {"SBDisplayItemLayoutAttributes", "attributedSize", NO, NO, DMSMSigSize, NULL, 0, 0, NULL, NULL, "window model/attributed"},
    {"SBDisplayItemLayoutAttributes", "normalizedCenter", NO, NO, DMSMSigCenter, NULL, 0, 0, NULL, NULL, "window model/attributed"},
    {"SBDisplayItemLayoutAttributes", "attributesByModifyingAttributedSize:", NO, NO, DMSMSigWithSize, NULL, 0, 0, NULL, NULL, "window model/attributed"},
    {"SBDisplayItemLayoutAttributes", "attributesByModifyingNormalizedCenter:", NO, NO, DMSMSigWithCenter, NULL, 0, 0, NULL, NULL, "window model/attributed"},
    // (iPadOS 16.0 / 16.1: a plain size and centre, each a fraction of the bounds it is read in when small enough, else points -- DMSMAttr*)
    {"SBDisplayItemLayoutAttributes", "sizeInBounds:", NO, NO, DMSMSigInBounds, NULL, 0, 0, NULL, NULL, "window model/sized"},
    {"SBDisplayItemLayoutAttributes", "centerInBounds:", NO, NO, DMSMSigInBounds, NULL, 0, 0, NULL, NULL, "window model/sized"},
    {"SBDisplayItemLayoutAttributes", "attributesByModifyingSize:", NO, NO, DMSMSigWithCenter, NULL, 0, 0, NULL, NULL, "window model/sized"},
    {"SBDisplayItemLayoutAttributes", "attributesByModifyingCenter:", NO, NO, DMSMSigWithCenter, NULL, 0, 0, NULL, NULL, "window model/sized"},
    {"SBDisplayItemLayoutAttributes", "attributesByModifyingSizingPolicy:", NO, NO, DMSMSigWithLong},
    {"SBDisplayItemLayoutAttributes", "attributesByModifyingLastInteractionTime:", NO, NO, DMSMSigWithLong},
    {"SBAppLayout", "itemsToLayoutAttributesMap", NO, NO, DMSMSigObj},
    {"SBAppLayout", "layoutRoleForItem:", NO, NO, DMSMSigRole},
    {"SBAppLayout", "preferredDisplayIdentity", NO, NO, DMSMSigObj},
    {"SBAppLayout", "appLayoutByModifyingLayoutAttributes:forItem:", NO, NO, DMSMSigObjObjObj},
    // (leaving Stage Manager, a stage of several windows is cut back to its primary window: 16.4+ removes the others, 16.2-16.3 take the leaf)
    {"SBAppLayout", "appLayoutByRemovingItemInLayoutRole:", NO, NO, DMSMSigWithLong, NULL, 0, DMSMNeedOptional, "multi-window stages cut back when another engine takes over"},
    {"SBAppLayout", "leafAppLayoutForRole:", NO, NO, DMSMSigWithLong, NULL, 0, DMSMNeedOptional, "multi-window stages cut back when another engine takes over"},
    {"SBDisplayItem", "bundleIdentifier", NO, NO, DMSMSigObj},
    {"SBMainSwitcherControllerCoordinator", "sharedInstance", YES, NO, NULL},
    {"SBMainSwitcherControllerCoordinator", "recentAppLayouts", NO, NO, DMSMSigObj},
    {"SBAppSwitcherModel", "replaceAppLayout:withAppLayout:", NO, NO, DMSMSigVoidObjObj},
    // asking for windows: the workspace transition every launch uses
    {"SBMainWorkspace", "sharedInstance", YES, NO, NULL},
    {"SBMainWorkspace", "requestTransitionWithBuilder:", NO, NO, DMSMSigRequest},
    {"SBMainWorkspaceTransitionRequest", "modifyApplicationContext:", NO, NO, DMSMSigVoidObj},
    {"SBWorkspaceApplicationSceneTransitionContext", "setEntity:forLayoutRole:", NO, NO, DMSMSigSetRole},
    {"SBWorkspaceApplicationSceneTransitionContext", "setRequestedLayoutAttributes:forEntity:", NO, NO, DMSMSigVoidObjObj},
    {"SBWorkspaceApplicationSceneTransitionContext", "entityForLayoutRole:", NO, NO, DMSMSigObjLong},
    {"SBWorkspaceApplicationSceneTransitionContext", "activatingEntity", NO, NO, DMSMSigObj},
    {"SBWorkspaceApplicationSceneTransitionContext", "displayIdentity", NO, NO, DMSMSigObj},
    {"SBDeviceApplicationSceneEntity", "initWithApplicationForMainDisplay:", NO, NO, DMSMSigObjObj},
    {"SBDeviceApplicationSceneEntity", "application", NO, NO, DMSMSigObj},
    {"SBApplicationController", "sharedInstance", YES, NO, NULL},
    {"SBApplicationController", "applicationWithBundleIdentifier:", NO, NO, DMSMSigObjObj},
    // (the size grid's and the caps' container: read from this ivar, never through -containerBounds, issue #2 -- without it the largest screen,
    //  DMSMContainerBoundsOf in StatusBar.x; the -containerBounds row checked a method the engine stopped calling in 1.1.6)
    {"SBSwitcherChamoisLayoutAttributes", "_containerBounds", NO, NO, NULL, NULL, 0, DMSMNeedOptional, "window size caps from the stage's own container (else the largest screen)", "{CGRect="},
    {"SBMutableChamoisOverlappingModel", "centerForItem:", NO, NO, DMSMSigCenterFor, NULL, 16},
    {"SBTopAffordanceViewController", "closeAction", NO, NO, DMSMSigObj},
    {"SBTopAffordanceViewController", "removeFromSetAction", NO, NO, DMSMSigObj},
    // (sm-free: the windows stay on screen at Home -- SMHome.h rewrites SpringBoard's Home transition into the desktop's windows. Every row is needed,
    //  so each has its own feature name: rows of one feature name are alternatives to the check. All 15 16.x builds have them, the 17.0.3 headers too.)
    {"SBWorkspaceApplicationSceneTransitionContext", "setActivatingEntity:", NO, NO, DMSMSigVoidObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (the context's front app)"},
    {"SBWorkspaceApplicationSceneTransitionContext", "requestedUnlockedEnvironmentMode", NO, NO, DMSMSigTime, NULL, 0, DMSMNeedOptional, "windows stay at Home (the mode asked for)"},
    {"SBWorkspaceApplicationSceneTransitionContext", "setRequestedUnlockedEnvironmentMode:", NO, NO, DMSMSigVoidLong, NULL, 0, DMSMNeedOptional, "windows stay at Home (asking for the windows)"},
    {"SBWorkspaceApplicationSceneTransitionContext", "previousLayoutState", NO, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (where Home starts)"},
    {"SBMainDisplayLayoutState", "unlockedEnvironmentMode", NO, NO, DMSMSigTime, NULL, 0, DMSMNeedOptional, "windows stay at Home (what is on screen)"},
    {"SBMainDisplayLayoutState", "appLayout", NO, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (the stage on screen)"},
    {"SBWorkspaceEntity", "isHomeScreenEntity", NO, NO, DMSMSigBool, NULL, 0, DMSMNeedOptional, "windows stay at Home (the Home Screen asked for)"},
    {"SBEmptyWorkspaceEntity", "entity", YES, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (an emptied role)"},
    {"SBMainSwitcherControllerCoordinator", "_entityForDisplayItem:displayIdentity:", NO, NO, DMSMSigObjObjObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (each window's own scene)"},
    {"SBDisplayItem", "uniqueIdentifier", NO, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (each window's identifier)"},
    // (1.3.8 logic test fixes: where SpringBoard went -- the App Switcher's bookkeeping; a real Home of our own; the gates the rule reads)
    {"SBWorkspaceApplicationSceneTransitionContext", "layoutState", NO, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (where SpringBoard went)"},
    {"SBHomeScreenEntity", "entity", YES, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (a real Home of our own)"},
    {"SBWorkspaceApplicationSceneTransitionContext", "request", NO, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (whose transition it is)"},
    {"SBWorkspaceTransitionRequest", "eventLabel", NO, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (our own transitions' label)"},
    {"SBWorkspaceTransitionRequest", "setEventLabel:", NO, NO, DMSMSigVoidObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (labelling our real Home)"},
    {"SBWorkspaceApplicationSceneTransitionContext", "isBackground", NO, NO, DMSMSigBool, NULL, 0, DMSMNeedOptional, "windows stay at Home (a background activation)"},
    {"SBWorkspaceApplicationSceneTransitionContext", "entitiesWithRemovalContexts", NO, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (a window being closed)"},
    {"SBWorkspaceApplicationSceneTransitionContext", "_setRequestedFrontmostEntity:", NO, NO, DMSMSigVoidObj, NULL, 0, DMSMNeedOptional, "windows stay at Home (the front window)"},
    // (... the Home Screen's own Home press for a person already on the Home Screen behind the windows: close a folder, the App Library, jiggle mode)
    {"SBIconController", "sharedInstance", YES, NO, DMSMSigObj, NULL, 0, DMSMNeedOptional, "the Home Screen's own Home press under the windows"},
    {"SBIconController", "handleHomeButtonTap", NO, NO, DMSMSigVoid, NULL, 0, DMSMNeedOptional, "the Home Screen's own Home press under the windows (its action)"},
    // (... and the Home Screen keeps its look behind the windows during a Home gesture: SpringBoard's gesture blurs it as if an app had covered it)
    {"SBHomeGestureSwitcherModifier", "homeScreenBackdropBlurType", NO, NO, DMSMSigTime, NULL, 0, DMSMNeedOptional, "the Home Screen stays sharp under a Home gesture (blur kind)"},
    {"SBHomeGestureSwitcherModifier", "homeScreenBackdropBlurProgress", NO, NO, DMSMSigDouble, NULL, 0, DMSMNeedOptional, "the Home Screen stays sharp under a Home gesture (blur amount)"},
    {"SBHomeGestureSwitcherModifier", "_startingEnvironmentMode", NO, NO, NULL, NULL, 0, DMSMNeedOptional, "the Home Screen stays sharp under a Home gesture (where it starts)", "q"},
    {"SBReduceMotionHomeGestureSwitcherModifier", "homeScreenBackdropBlurType", NO, NO, DMSMSigTime, NULL, 0, DMSMNeedOptional, "the Home Screen stays sharp under a Home gesture (Reduce Motion's blur kind)"},
    {"SBReduceMotionHomeGestureSwitcherModifier", "_startingEnvironmentMode", NO, NO, NULL, NULL, 0, DMSMNeedOptional, "the Home Screen stays sharp under a Home gesture (Reduce Motion's start)", "q"},
    // (... and, with Reduce Motion off, the windows keep still during a Home gesture until it becomes the App Switcher: 1.3.9, SMHome.h B2)
    {"SBHomeGestureSwitcherModifier", "frameForIndex:", NO, NO, DMSMSigRectIndex, NULL, 0, DMSMNeedOptional, "windows keep still in a Home gesture (frame)"},
    {"SBHomeGestureSwitcherModifier", "scaleForIndex:", NO, NO, DMSMSigDoubleIndex, NULL, 0, DMSMNeedOptional, "windows keep still in a Home gesture (scale)"},
    {"SBHomeGestureSwitcherModifier", "_isSelectedAppLayoutAtIndex:", NO, NO, DMSMSigBoolIndex, NULL, 0, DMSMNeedOptional, "windows keep still in a Home gesture (the stage it took)"},
    {"SBHomeGestureSwitcherModifier", "_selectedAppLayout", NO, NO, NULL, NULL, 0, DMSMNeedOptional, "windows keep still in a Home gesture (its stage)", "@"},
    {"SBHomeGestureSwitcherModifier", "_gestureHoldTimer", NO, NO, NULL, NULL, 0, DMSMNeedOptional, "windows keep still in a Home gesture (App Switcher asked for)", "q"},
    {"SBHomeGestureSwitcherModifier", "_translation", NO, NO, NULL, NULL, 0, DMSMNeedOptional, "windows keep still in a Home gesture (the finger's way)", "{CGPoint="},
    // what our hooks replace (%group SMEngine)
    {"SpringBoard", "sendEvent:", NO, YES, DMSMSigVoidObj},
    {"SBIconView", "_handleTap", NO, YES, DMSMSigVoid},
    {"SBFullScreenContinuousExposeSwitcherModifier", "shouldConfigureInAppDockHiddenAssertion", NO, YES, DMSMSigBool},
    {"SBFluidSwitcherViewController", "_keyboardWillShow:", NO, YES, DMSMSigVoidObj},
    {"SBFluidSwitcherViewController", "_keyboardWillHide:", NO, YES, DMSMSigVoidObj},
    {"SBFluidSwitcherViewController", "_updateSoftwareKeyboardVisibleWithKeyboardShowing:", NO, YES, DMSMSigVoidBool},
    {"SBFluidSwitcherViewController", "prefersStripHidden", NO, YES, DMSMSigBool},
    {"SBSwitcherChamoisLayoutAttributes", "gridWidths", NO, YES, DMSMSigObj, NULL, 0, 0, NULL, NULL, "size grid/lists"},
    {"SBSwitcherChamoisLayoutAttributes", "gridHeights", NO, YES, DMSMSigObj, NULL, 0, 0, NULL, NULL, "size grid/lists"},
    {"SBSwitcherChamoisLayoutAttributes", "stageOccludedAppScale", NO, YES, DMSMSigDouble},
    {"SBSwitcherChamoisLayoutAttributes", "stageOcclusionDodgingPeekScale", NO, YES, DMSMSigDouble},
    {"SBSwitcherChamoisLayoutAttributes", "stageCornerRaddii", NO, YES, DMSMSigDouble, "stageCornerRadii", 0},   // (renamed stageCornerRadii in 18.2)
    {"SBSwitcherChamoisLayoutAttributes", "maximumWindowWidthForOverlapping", NO, YES, DMSMSigDouble},
    {"SBSwitcherChamoisLayoutAttributes", "maximumWindowHeightWithDock", NO, YES, DMSMSigDouble},
    {"SBChamoisOverlappingController", "_stageAreaForModel:chamoisLayoutAttributes:floatingDockHeight:bounds:prefersStripHidden:prefersDockHidden:widthThresholdToHideContinuousExposeStrip:", NO, YES, DMSMSigStageArea, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_modelByPerformingAutoLayoutForModel:chamoisLayoutAttributes:draggingItem:modelBeforeDragging:floatingDockHeight:bounds:screenScale:prefersStripHidden:prefersDockHidden:stageInset:", NO, YES, DMSMSigAutoLayout, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_compactSpacingHorizontallyForModel:withColumns:chamoisLayoutAttributes:", NO, YES, DMSMSigVoid3, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_compactSpacingVerticallyForModel:withColumns:chamoisLayoutAttributes:", NO, YES, DMSMSigVoid3, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_expandSpacingHorizontallyForModel:withColumns:modelBeforeDragging:chamoisLayoutAttributes:draggingItem:stageArea:", NO, YES, DMSMSigExpandH, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_expandSpacingVerticallyForModel:withColumns:chamoisLayoutAttributes:stageArea:", NO, YES, DMSMSigExpandV, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_horizontallyCenterModel:stageArea:", NO, YES, DMSMSigCenterH, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_verticallyCenterModel:withColumns:stageArea:", NO, YES, DMSMSigCenterV, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_dodgeFullyOccludedWindowsToNearestVisibleEdgeInModel:chamoisLayoutAttributes:draggingItem:bounds:", NO, YES, DMSMSigDodge, NULL, 16, 0, NULL, NULL, "auto layout/16.1"},
    {"SBChamoisOverlappingController", "_snapPositionToNearestEdgesIfNecessary:draggingItem:", NO, YES, DMSMSigVoidObjObj, NULL, 16},
    {"SBMutableChamoisOverlappingModel", "setCenter:forItem:", NO, YES, DMSMSigSetCenter, NULL, 16},
    // (iPadOS 16.0's layout pass, %group SMLayout160: the same steps under other names and argument lists, the stage frame from the calculator)
    {"SBDisplayItemLayoutAttributesCalculator", "initialStageFrameForAppLayout:containerOrientation:chamoisLayoutAttributes:floatingDockHeight:screenScale:bounds:prefersStripHidden:prefersDockHidden:", NO, YES, DMSMSigInitialStageFrame, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingController", "modelForPreferredModel:initialStageFrame:layoutAttributes:draggingItem:modelBeforeDragging:", NO, YES, DMSMSigPreferredModel, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingController", "_compactSpacingHorizontallyForModel:withColumns:layoutAttributes:", NO, YES, DMSMSigVoid3, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingController", "_compactSpacingVerticallyForModel:withColumns:layoutAttributes:", NO, YES, DMSMSigVoid3, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingController", "_expandSpacingHorizontallyForModel:withColumns:previousResolvedModelIfAny:layoutAttributes:draggingItem:", NO, YES, DMSMSigVoid5, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingController", "_expandSpacingVerticallyForModel:withColumns:layoutAttributes:", NO, YES, DMSMSigVoid3, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingController", "_horizontallyCenterModel:", NO, YES, DMSMSigVoidObj, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingController", "_verticallyCenterModel:withColumns:", NO, YES, DMSMSigVoidObjObj, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingController", "_dodgeFullyOccludedWindowsToNearestVisibleEdgeInModel:layoutAttributes:draggingItem:", NO, YES, DMSMSigVoid3, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    // (... and 16.0's group shift after that pass: the calculator's run, the bounding box it moves -- DMSMShift160X)
    {"SBDisplayItemLayoutAttributesCalculator", "_appLayoutByPerformingAutoLayoutIfNeededInAppLayout:containerOrientation:chamoisLayoutAttributes:floatingDockHeight:screenScale:draggingItem:overlappingModelBeforeDragging:bounds:prefersStripHidden:prefersDockHidden:", NO, YES, DMSMSigAutoLayoutIfNeeded, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingModel", "setBoundingBox:", NO, YES, DMSMSigVoidRect, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBChamoisOverlappingModel", "boundingBox", NO, NO, DMSMSigRect, NULL, 16, 0, NULL, NULL, "auto layout/16.0"},
    {"SBWorkspaceApplicationSceneTransitionContext", "finalize", NO, YES, DMSMSigVoid},
    {"SBAppResizeGrabberView", "setAlpha:", NO, YES, DMSMSigVoidDouble},
    {"SBAppResizeGrabberView", "layoutSubviews", NO, YES, DMSMSigVoid},
    {"SBAppSwitcherPageView", "setMaskedCorners:", NO, YES, DMSMSigVoidULL},
    {"SBAppSwitcherPageView", "maskedCorners", NO, NO, DMSMSigULL},
    {"SBAppSwitcherPageView", "layoutSubviews", NO, YES, DMSMSigVoid},
    {"SBFluidSwitcherItemContainer", "layoutSubviews", NO, YES, DMSMSigVoid},
    // (both bottom corners take a touch with our resize handles: hooked in SMEngine since 1.1.7, a row since 1.3.4 -- 16.0-16.7.7 all have it, 1.3.4 re-check F3;
    //  a row of both layout tables since 1.3.6: SMEngine hooks it on iPadOS 17 too, where the 17.0.3 headers have it with the same type)
    {"SBFluidSwitcherItemContainer", "allowedTouchResizeCorners", NO, YES, DMSMSigULL},
    {"SBReusableSnapshotItemContainer", "layoutSubviews", NO, YES, DMSMSigVoid},
    {"SBReusableSnapshotItemContainer", "setAccessibilityIdentifier:", NO, YES, DMSMSigVoidObj},
    {"SBReusableSnapshotItemContainer", "didMoveToWindow", NO, YES, DMSMSigVoid},
    {"SBReusableSnapshotItemContainer", "pointInside:withEvent:", NO, YES, DMSMSigPointInside},
    {"SBReusableSnapshotItemContainer", "hitTest:withEvent:", NO, YES, DMSMSigHitTest},
    {"SBTopAffordanceDotsView", "setAlpha:", NO, YES, DMSMSigVoidDouble},
    {"SBSwitcherChamoisSettings", "_nearestGridSizeForSize:gridWidths:gridHeights:bounds:", NO, YES, DMSMSigGridSize, NULL, 0, 0, NULL, NULL, "size grid/lists"},
    // (iPadOS 16.0: the window sizes are rounded by a grid object instead -- %group SMGrid160)
    {"SBDisplayItemLayoutGrid", "nearestGridSizeForProposedSize:inBounds:contentOrientation:layoutRestrictionInfo:screenScale:chamoisLayoutAttributes:", NO, YES, DMSMSigGridObject, NULL, 0, 0, NULL, NULL, "size grid/grid object"},
    {"SBDisplayItemLayoutGrid", "minGridSizeForBounds:contentOrientation:layoutRestrictionInfo:screenScale:chamoisLayoutAttributes:", NO, NO, DMSMSigMinGrid, NULL, 0, 0, NULL, NULL, "size grid/grid object"},
    {"SBSwitcherChamoisSettings", "_statusBarHeight", NO, YES, DMSMSigDouble},
    {"SBSwitcherChamoisSettings", "_shouldPreferStripHiddenForWindowScene:interfaceOrientation:", NO, YES, DMSMSigStripHidden},
    // iPadOS 17's layout engine (%group SMLayout17): the objects our hooks read and write, then the hooks. Read from the 17.0.3 headers and the
    // 17.6.1 decompile (SuperChaoM/iPhone15-3_17.6.1_21G101_Restore); never run on a device by us.
    {"SBContinuousExposeAutoLayoutConfiguration", "containerBounds", NO, NO, DMSMSigRect, NULL, 17},
    {"SBContinuousExposeAutoLayoutConfiguration", "dockHeightWithBottomEdgePadding", NO, NO, DMSMSigDouble, NULL, 17},
    {"SBContinuousExposeAutoLayoutConfiguration", "chamoisLayoutAttributes", NO, NO, DMSMSigObj, NULL, 17},
    {"SBContinuousExposeAutoLayoutSpace", "items", NO, NO, DMSMSigObj, NULL, 17},
    {"SBContinuousExposeAutoLayoutItem", "position", NO, NO, DMSMSigCenter, NULL, 17},
    {"SBContinuousExposeAutoLayoutItem", "setPosition:", NO, NO, DMSMSigVoidPoint, NULL, 17},
    {"SBContinuousExposeAutoLayoutItem", "size", NO, NO, DMSMSigCGSize, NULL, 17},
    {"SBContinuousExposeAutoLayoutItem", "isInDefaultPosition", NO, NO, DMSMSigBool, NULL, 17},
    {"SBContinuousExposeAutoLayoutItem", "setInDefaultPosition:", NO, NO, DMSMSigVoidBool, NULL, 17},
    {"SBContinuousExposeAutoLayoutController", "stageAreaForSpace:configuration:", NO, YES, DMSMSigStageArea17, NULL, 17},
    {"SBContinuousExposeAutoLayoutController", "spaceByPerformingAutoLayoutWithSpace:previousSpace:configuration:options:", NO, YES, DMSMSigAutoLayout17, NULL, 17},
    {"SBContinuousExposeAutoLayoutController", "_performAutoLayoutWithSpace:configuration:stageInset:", NO, YES, DMSMSigPerform17, NULL, 17},
    {"SBContinuousExposeAutoLayoutController", "_compactSpacingBetweenItemsInSpace:configuration:", NO, YES, DMSMSigVoidObjObj, NULL, 17},
    {"SBContinuousExposeAutoLayoutController", "dodgeFullyOccludedWindowsToNearestVisibleEdgeForSpace:configuration:", NO, YES, DMSMSigVoidObjObj, NULL, 17},
    {"SBContinuousExposeAutoLayoutController", "snapPositionToNearestEdgesIfNecessaryForSpace:stageArea:configuration:", NO, YES, DMSMSigSnap17, NULL, 17},
    // iPadOS 17's "position is system managed" flag of a window's attributes: our windows go out as placed by the user (DMSMAttrPlacedByUser).
    // 17.0.3 headers: -(bool)isPositionSystemManaged, -(id)attributesByModifyingPositionIsSystemManaged:(bool); 17.6.1 and 18.2 decompiles too.
    {"SBDisplayItemLayoutAttributes", "isPositionSystemManaged", NO, NO, DMSMSigBool, NULL, 17},
    {"SBDisplayItemLayoutAttributes", "attributesByModifyingPositionIsSystemManaged:", NO, NO, DMSMSigWithBool, NULL, 17},
};
static const size_t kSMNeedsCount = sizeof(kSMNeeds) / sizeof(kSMNeeds[0]);
// Which layout engine this iPadOS has, so which rows count: 16 = SBChamoisOverlappingController (iPadOS 16, where the engine was built and is
// tested), 17 = SBContinuousExposeAutoLayoutController (iPadOS 17 replaced the whole layout engine; the rest of Stage Manager's API is the same).
// Chosen by the iPadOS major version, not by which classes exist (a build with both, or neither, is judged by its own version's table, and a
// missing class then fails that table's check). simulate (debug): "layout16" / "layout17" pick that table instead.
MSBD_STAGE_MODULE_SHARED int gSMLayoutGen = 0;   // (0 = not chosen yet)
MSBD_STAGE_MODULE_SHARED int DMSMLayoutGenFor(NSString *simulate) {
    if ([simulate isEqualToString:@"layout17"]) return 17;
    if ([simulate isEqualToString:@"layout16"]) return 16;
    return [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17 ? 17 : 16;
}
MSBD_STAGE_MODULE_SHARED int DMSMLayoutGen(void) { return gSMLayoutGen ?: DMSMLayoutGenFor(nil); }
MSBD_STAGE_MODULE_SHARED NSString *DMSMLayoutName(int gen) { return gen == 17 ? @"17 (SBContinuousExposeAutoLayoutController)" : @"16 (SBChamoisOverlappingController)"; }
static BOOL DMSMRowActive(const DMSMNeed *n, int gen) { return n->layout == 0 || n->layout == gen; }
// The row's method, under its own name or its other one (alt); *name: the name found (or the row's own when neither exists).
static Method DMSMRowMethod(const DMSMNeed *n, const char **name) {
    Class c = objc_getClass(n->cls);
    if (name) *name = n->sel;
    if (!c) return NULL;
    Method m = n->classMethod ? class_getClassMethod(c, sel_registerName(n->sel)) : class_getInstanceMethod(c, sel_registerName(n->sel));
    if (!m && n->alt) {
        m = n->classMethod ? class_getClassMethod(c, sel_registerName(n->alt)) : class_getInstanceMethod(c, sel_registerName(n->alt));
        if (m && name) *name = n->alt;
    }
    return m;
}
// The start-up check's answer per row, for the code that has to choose between optional alternatives (DMSMRowPassed). Filled by the live check
// only (DMSMCheckAPILive: the self-check, the read-only check); the debug trigger's re-runs with a simulated difference leave it alone.
static BOOL gSMRowPassed[sizeof(kSMNeeds) / sizeof(kSMNeeds[0])];
static BOOL gSMRowsKnown = NO;
static NSArray<NSString *> *gSMCheckOptional;   // (the live check's optional rows that are missing or different, each "<row problem> (<feature>)")
static NSArray<NSString *> *gSMFeaturesOff;     // (optional features none of whose alternatives is here)
static NSDictionary<NSString *, NSString *> *gSMVariants;   // (group -> the variant the live check chose; before it ran: each group's first variant)
static double gSMSizedThreshold = 0;   // (window model "sized": the largest value Apple reads as a fraction of its bounds -- 1 on 16.0, 10 on 16.1; probed)
// "<group>/<name>" -> its parts.
static NSString *DMSMVariantGroup(const char *v) { const char *sl = strchr(v, '/'); return sl ? [[NSString alloc] initWithBytes:v length:(NSUInteger)(sl - v) encoding:NSUTF8StringEncoding] : @(v); }
static NSString *DMSMVariantName(const char *v) { const char *sl = strchr(v, '/'); return sl ? @(sl + 1) : @""; }
// The group's first variant in table order: the one built and tested on 16.7.7.
static NSString *DMSMFirstVariant(NSString *group) {
    for (size_t i = 0; i < kSMNeedsCount; i++) if (kSMNeeds[i].variant && [DMSMVariantGroup(kSMNeeds[i].variant) isEqualToString:group]) return DMSMVariantName(kSMNeeds[i].variant);
    return nil;
}
// The variant the check chose for this group (before the live check: the group's first one).
static NSString *DMSMVariantOf(NSString *group) { return gSMVariants[group] ?: DMSMFirstVariant(group); }
MSBD_STAGE_MODULE_SHARED BOOL DMSMVariantIs(const char *group, const char *name) { return [DMSMVariantOf(@(group)) isEqualToString:@(name)]; }
static BOOL gSMSizedChosen = NO;   // (DMSMVariantIs "window model" "sized", kept by the live check: the wrappers ask on every size and centre)
static BOOL DMSMSizedModel(void) { return gSMSizedChosen; }
static double DMSMSizedReadThreshold(void) { return gSMSizedThreshold; }
// A row of this layout engine that is in use: not one of a group's variants the check did not choose.
static BOOL DMSMRowInUse(const DMSMNeed *n, int gen) {
    if (!DMSMRowActive(n, gen)) return NO;
    return !n->variant || [DMSMVariantOf(DMSMVariantGroup(n->variant)) isEqualToString:DMSMVariantName(n->variant)];
}
// Window model "sized" (iPadOS 16.0 / 16.1): what Apple's own methods make of a value, asked of a fresh attributes object (no other effect). A size
// of 0.5 x 0.25 read in 100 x 100 bounds must give 50 x 25 (a fraction), 200 x 300 must stay 200 x 300 (points), and 5 x 5 tells the edge: 500 x 500
// when 5 still counts as a fraction (16.1 reads up to 10 so), 5 x 5 when it counts as points (16.0: up to 1). The centre the same way. Anything
// else: 0, and the variant is not used.
static double DMSMProbeSizedThreshold(void) {
    Class c = objc_getClass("SBDisplayItemLayoutAttributes");
    SEL ws = sel_registerName("attributesByModifyingSize:"), wc = sel_registerName("attributesByModifyingCenter:");
    SEL gs = sel_registerName("sizeInBounds:"), gc = sel_registerName("centerInBounds:");
    if (!c || ![c instancesRespondToSelector:ws] || ![c instancesRespondToSelector:wc] || ![c instancesRespondToSelector:gs] || ![c instancesRespondToSelector:gc]) return 0;
    double t = 0;
    @try {
        id a = [[c alloc] init];
        if (!a) return 0;
        CGRect b = CGRectMake(0, 0, 100, 100);
        id (*withSize)(id, SEL, CGSize) = (id (*)(id, SEL, CGSize))objc_msgSend;
        id (*withCenter)(id, SEL, CGPoint) = (id (*)(id, SEL, CGPoint))objc_msgSend;
        CGSize (*sizeIn)(id, SEL, CGRect) = (CGSize (*)(id, SEL, CGRect))objc_msgSend;
        CGPoint (*centerIn)(id, SEL, CGRect) = (CGPoint (*)(id, SEL, CGRect))objc_msgSend;
        BOOL (^near)(double, double) = ^BOOL(double x, double want) { return isfinite(x) && fabs(x - want) < 0.001; };
        CGSize sf = sizeIn(withSize(a, ws, CGSizeMake(0.5, 0.25)), gs, b), sp = sizeIn(withSize(a, ws, CGSizeMake(200, 300)), gs, b), s5 = sizeIn(withSize(a, ws, CGSizeMake(5, 5)), gs, b);
        CGPoint cf = centerIn(withCenter(a, wc, CGPointMake(0.5, 0.25)), gc, b), cp = centerIn(withCenter(a, wc, CGPointMake(200, 300)), gc, b), c5 = centerIn(withCenter(a, wc, CGPointMake(5, 5)), gc, b);
        BOOL plain = near(sf.width, 50) && near(sf.height, 25) && near(sp.width, 200) && near(sp.height, 300) && near(cf.x, 50) && near(cf.y, 25) && near(cp.x, 200) && near(cp.y, 300);
        if (plain && near(s5.width, 500) && near(s5.height, 500) && near(c5.x, 500) && near(c5.y, 500)) t = 10;
        else if (plain && near(s5.width, 5) && near(s5.height, 5) && near(c5.x, 5) && near(c5.y, 5)) t = 1;
    } @catch (id e) { t = 0; }
    return t;
}
// One row: nil when it is there as we use it, else what is wrong ("-[cls sel] missing", "... is X, we use Y", "ivar ... missing").
// *compared: the row's method (or ivar) was found and its type looked at (what the "verified" count has always counted).
static NSString *DMSMRowProblem(const DMSMNeed *n, NSString *simulate, BOOL *compared) {
    if (compared) *compared = NO;
    Class c = objc_getClass(n->cls);
    if (!c) return [NSString stringWithFormat:@"class %s missing", n->cls];
    if (n->ivar) {
        Ivar iv = class_getInstanceVariable(c, n->sel);
        const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
        if (!t) return [NSString stringWithFormat:@"ivar %s.%s missing", n->cls, n->sel];
        if (compared) *compared = YES;
        if (strncmp(t, n->ivar, strlen(n->ivar))) return [NSString stringWithFormat:@"ivar %s.%s is %s, we read %s...", n->cls, n->sel, t, n->ivar];
        return nil;
    }
    const char *name = n->sel;
    Method m = DMSMRowMethod(n, &name);
    if (!strcmp(n->sel, "attributesByModifyingAttributedSize:") && [simulate isEqualToString:@"selector"]) { m = NULL; name = "attributesByModifyingAttributedSize_simulatedMissing:"; }
    if (!strcmp(n->sel, "appLayoutByRemovingItemInLayoutRole:") && [simulate isEqualToString:@"optional"]) m = NULL;   // (as on iPadOS 16.2-16.3)
    if (!m) return [NSString stringWithFormat:@"%c[%s %s] missing", n->classMethod ? '+' : '-', n->cls, name];
    if (compared) *compared = YES;
    if (n->sig) {
        NSString *have = DMSMSigOfMethod(m), *want = n->sig();
        if (!strcmp(n->sel, "attributedSize") && [simulate isEqualToString:@"encoding"]) have = DMSMNormEncoding("{SBDisplayItemAttributedSize={CGSize=dd}q}16@0:8");   // (a layout without referenceBounds, review S3)
        if (![have isEqualToString:want]) return [NSString stringWithFormat:@"-[%s %s] is %@, we use %@", n->cls, name, have, want];
    }
    return nil;
}
// iPadOS 17+: the layout roles the engine writes -- 1 primary, 2 side, 5 and 6 the next windows ("additional side" 0 and 1) -- asked of SpringBoard
// itself. They were read on 16.7.7, and 17.6.1's -[SBAppLayout layoutRoleForItem:] gives the same (item 0 -> SBLayoutRolePrimary, 1 ->
// SBLayoutRoleSide, item n >= 2 -> n + 3); here SpringBoard's exported SBLayoutRoleIsValid() and its role constants (in every 16.5-18.6 tbd) are
// asked on the device. A role SpringBoard does not take, or a constant with another value: the check fails (the engine stays off on that build,
// as for a missing method). A symbol that is not exported: noted only (the roles are 17.6.1's own). The values go into the diagnostics record.
MSBD_STAGE_MODULE_SHARED NSString *gSMRolesNote;   // (what the roles check saw, for the diagnostics record)
static void DMSMCheckRoles17(NSMutableArray *bad, NSString *simulate) {
    BOOL (*isValid)(long long) = (BOOL (*)(long long))dlsym(RTLD_DEFAULT, "SBLayoutRoleIsValid");
    const long long *primary = DMSMDataSymbolIn(dlsym(RTLD_DEFAULT, "SBLayoutRolePrimary"));   // (data only: 18.5 made one of these a function)
    const long long *side = DMSMDataSymbolIn(dlsym(RTLD_DEFAULT, "SBLayoutRoleSide"));
    const long long *center = DMSMDataSymbolIn(dlsym(RTLD_DEFAULT, "SBLayoutRoleCenter"));
    const long long *addMin = DMSMDataSymbolIn(dlsym(RTLD_DEFAULT, "SBLayoutRoleAdditionalSideRangeMin"));
    const long long *addMax = DMSMDataSymbolIn(dlsym(RTLD_DEFAULT, "SBLayoutRoleAdditionalSideRangeMax"));
    NSMutableArray<NSString *> *note = [NSMutableArray array];
    BOOL ok = YES;
    if (isValid) {
        NSMutableArray *refused = [NSMutableArray array];
        for (long long r = 1; r <= 6; r++) {
            if (r == 3 || r == 4) continue;   // (floating and centre: never written by us)
            BOOL valid = isValid(r);
            if ([simulate isEqualToString:@"roles"] && r == 6) valid = NO;   // (debug: a role SpringBoard would not take)
            if (!valid) [refused addObject:@(r)];
        }
        if (refused.count) { ok = NO; [bad addObject:[NSString stringWithFormat:@"layout roles %@ not valid for SpringBoard", [refused componentsJoinedByString:@","]]]; }
        [note addObject:refused.count ? @"roles refused" : @"roles 1,2,5,6 valid"];
    } else [note addObject:@"SBLayoutRoleIsValid not exported"];
    if (primary && *primary != 1) { ok = NO; [bad addObject:[NSString stringWithFormat:@"SBLayoutRolePrimary is %lld, we use 1", *primary]]; }
    if (side && *side != 2) { ok = NO; [bad addObject:[NSString stringWithFormat:@"SBLayoutRoleSide is %lld, we use 2", *side]]; }
    [note addObject:[NSString stringWithFormat:@"primary %@, side %@, centre %@, additional %@..%@", primary ? @(*primary) : @"-", side ? @(*side) : @"-",
        center ? @(*center) : @"-", addMin ? @(*addMin) : @"-", addMax ? @(*addMax) : @"-"]];
    gSMRolesNote = [NSString stringWithFormat:@"%@: %@", ok ? @"ok" : @"DIFFERENT", [note componentsJoinedByString:@"; "]];
}
// Checks every row of this iPadOS's layout engine (and the rows both share): the classes and methods are there, with the signatures we use.
// Returns the CORE rows that are missing or different (empty = the engine can run); optional rows go to *optional (with the feature they serve),
// features left with none of their alternatives to *featuresOff, each row's answer to rowPassed (NULL: not wanted). simulate (debug):
// "selector" / "encoding" pretend one core row is missing / different, "optional" that -appLayoutByRemovingItemInLayoutRole: is missing (as on
// iPadOS 16.2-16.3); "layout16" / "layout17" check that layout engine's table; "roles" pretends role 6 is refused (17 table, DMSMCheckRoles17).
static NSArray<NSString *> *DMSMCheckAPIFull(NSString *simulate, NSUInteger *checked, NSArray<NSString *> **optional, NSArray<NSString *> **featuresOff, BOOL *rowPassed,
                                             NSDictionary<NSString *, NSString *> **variants, double *sizedThreshold) {
    NSMutableArray *bad = [NSMutableArray array], *opt = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSNumber *> *feature = [NSMutableDictionary dictionary];   // (feature -> one of its alternatives passed)
    NSMutableArray<NSString *> *featureOrder = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSMutableArray<NSString *> *> *groupVariants = [NSMutableDictionary dictionary];   // (group -> its variants, table order)
    NSMutableArray<NSString *> *groupOrder = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSNumber *> *variantOK = [NSMutableDictionary dictionary];   // ("group/variant" -> all its rows there so far)
    NSMutableDictionary<NSString *, NSMutableArray<NSString *> *> *variantProblems = [NSMutableDictionary dictionary];
    if (sizedThreshold) *sizedThreshold = 0;
    int gen = [simulate hasPrefix:@"layout"] ? DMSMLayoutGenFor(simulate) : DMSMLayoutGen();
    BOOL comparedRow[sizeof(kSMNeeds) / sizeof(kSMNeeds[0])];   // (each row found and its type looked at: counted below for the ways in use only)
    for (size_t i = 0; i < kSMNeedsCount; i++) {
        DMSMNeed n = kSMNeeds[i];
        comparedRow[i] = NO;
        if (rowPassed) rowPassed[i] = NO;
        if (!DMSMRowActive(&n, gen)) continue;
        BOOL compared = NO;
        NSString *problem = DMSMRowProblem(&n, simulate, &compared);
        comparedRow[i] = compared;
        if (rowPassed) rowPassed[i] = problem == nil;
        if (n.variant) {   // (one of a group's variants: judged as a whole below)
            NSString *key = @(n.variant), *g = DMSMVariantGroup(n.variant), *vn = DMSMVariantName(n.variant);
            if (!groupVariants[g]) { groupVariants[g] = [NSMutableArray array]; [groupOrder addObject:g]; }
            if (![groupVariants[g] containsObject:vn]) [groupVariants[g] addObject:vn];
            if (!variantOK[key]) variantOK[key] = @YES;
            if (problem) {
                variantOK[key] = @NO;
                if (!variantProblems[key]) variantProblems[key] = [NSMutableArray array];
                [variantProblems[key] addObject:problem];
            }
        } else if (n.need == DMSMNeedOptional) {
            NSString *f = n.feature ? @(n.feature) : @(n.sel);
            if (!feature[f]) [featureOrder addObject:f];
            feature[f] = @(feature[f].boolValue || problem == nil);
            if (problem) [opt addObject:[NSString stringWithFormat:@"%@ (%@)", problem, f]];
        } else if (problem && ![bad containsObject:problem]) [bad addObject:problem];
    }
    NSMutableArray *off = [NSMutableArray array];
    for (NSString *f in featureOrder) if (!feature[f].boolValue) [off addObject:f];
    if (optional) *optional = opt;
    if (featuresOff) *featuresOff = off;
    // each group: the first variant (table order) whose rows are all there -- for the "sized" window model also Apple's reading of its values; none:
    // the first variant's problems are core problems
    NSMutableDictionary<NSString *, NSString *> *chosen = [NSMutableDictionary dictionary];
    for (NSString *g in groupOrder) {
        NSString *pick = nil;
        for (NSString *vn in groupVariants[g]) {
            NSString *key = [NSString stringWithFormat:@"%@/%@", g, vn];
            BOOL ok = [variantOK[key] boolValue];
            if (ok && [key isEqualToString:@"window model/sized"]) {
                double t = DMSMProbeSizedThreshold();
                if (sizedThreshold) *sizedThreshold = t;
                if (t <= 0) { ok = NO; variantProblems[key] = [NSMutableArray arrayWithObject:@"window model sized: Apple's size and centre do not read back as expected"]; }
            }
            if (ok) { pick = vn; break; }
        }
        if (pick) { chosen[g] = pick; continue; }
        NSString *first = [NSString stringWithFormat:@"%@/%@", g, groupVariants[g].firstObject];
        for (NSString *p in variantProblems[first]) if (![bad containsObject:p]) [bad addObject:p];
    }
    if (variants) *variants = chosen;
    // (the count: the rows of the ways this iPad's engine uses -- every row without variants, the chosen variant's, or the first variant's where none
    //  is complete -- found and their type looked at. Rows of the other ways are checked but not counted, so the number keeps its meaning whatever
    //  other ways the table knows: 16.7.7 counts 76 as in 1.3.3; the first 1.3.4 builds counted 78 and 81 there through 16.0's rows 16.7.7 also has)
    if (checked) {
        NSUInteger c = 0;
        for (size_t i = 0; i < kSMNeedsCount; i++) {
            if (!comparedRow[i]) continue;
            const char *v = kSMNeeds[i].variant;
            if (v) {
                NSString *g = DMSMVariantGroup(v), *use = chosen[g] ?: groupVariants[g].firstObject;
                if (![use isEqualToString:DMSMVariantName(v)]) continue;
            }
            c++;
        }
        *checked = c;
    }
    // (the struct we read and hand back by value: its size in the method signature matches ours -- the byte count, on top of the shape above)
    Class ac = objc_getClass("SBDisplayItemLayoutAttributes");
    Method sm = ac ? class_getInstanceMethod(ac, sel_registerName("attributedSize")) : NULL;
    if (sm) {
        NSUInteger size = 0, align = 0;
        char ret[256] = ""; method_getReturnType(sm, ret, sizeof(ret));
        @try { NSGetSizeAndAlignment(ret, &size, &align); } @catch (id e) { size = 0; }
        if (size != sizeof(DMSMAttributedSize)) [bad addObject:[NSString stringWithFormat:@"attributedSize is %lu bytes, ours %lu", (unsigned long)size, (unsigned long)sizeof(DMSMAttributedSize)]];
    }
    if (gen == 17) DMSMCheckRoles17(bad, simulate);   // (iPadOS 17+: the roles' meaning too, not only the methods' names)
    return bad;
}
// The core rows' problems only, nothing recorded (the debug trigger's re-runs, the Mac tests).
static __attribute__((unused)) NSArray<NSString *> *DMSMCheckAPI(NSString *simulate, NSUInteger *checked) { return DMSMCheckAPIFull(simulate, checked, NULL, NULL, NULL, NULL, NULL); }
// The groups where the check chose another variant than the first (the tested) one: "group: variant", e.g. "window model: sized" (iPadOS 16.0 /
// 16.1). Empty on 16.2 and later. None of these ways has run on a device; Report a Problem names them (sm-160).
static NSArray<NSString *> *DMSMOtherWays(NSDictionary<NSString *, NSString *> *variants) {
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *g in [variants.allKeys sortedArrayUsingSelector:@selector(compare:)]) if (![variants[g] isEqualToString:DMSMFirstVariant(g)]) [a addObject:[NSString stringWithFormat:@"%@: %@", g, variants[g]]];
    return a;
}
// The other ways Settings offers like the tested ones, without the "(Untested)" label and its note: iPadOS 16.1, whose only other way is its window
// model, is offered like 16.2 and 16.3 (the owner's decision, 4 Oct 2026). Any other way -- 16.0's layout pass and size grid -- marks Stage Manager
// untested, and so would a way added later until it is decided otherwise.
static const char *const kSMWaysOfferedNormally[] = {"window model/sized"};
// YES when the check chose a way Settings must offer as untested (iPadOS 16.0).
static BOOL DMSMWaysUntested(NSDictionary<NSString *, NSString *> *variants) {
    for (NSString *g in variants) {
        if ([variants[g] isEqualToString:DMSMFirstVariant(g)]) continue;
        NSString *way = [NSString stringWithFormat:@"%@/%@", g, variants[g]];
        BOOL normal = NO;
        for (size_t i = 0; i < sizeof(kSMWaysOfferedNormally) / sizeof(kSMWaysOfferedNormally[0]); i++) if ([way isEqualToString:@(kSMWaysOfferedNormally[i])]) normal = YES;
        if (!normal) return YES;
    }
    return NO;
}
// The chosen ways in the verdict record (common/StageManagerAvailable.h): "paths" = the jobs done another iPadOS's way (iPadOS 16.0 / 16.1; Report a
// Problem names them), "untested" = one of them is not offered normally (iPadOS 16.0: Settings' "Stage Manager (Untested)" and its note).
static void DMSMRecordWays(NSMutableDictionary *v, NSDictionary<NSString *, NSString *> *variants) {
    NSArray *paths = DMSMOtherWays(variants);
    if (paths.count) v[@"paths"] = paths;
    if (DMSMWaysUntested(variants)) v[@"untested"] = @YES;
}
// The start-up check (self-check or read-only): also records each row's answer and the optional rows' state for the code and the verdict.
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMCheckAPILive(NSString *simulate, NSUInteger *checked) {
    NSArray *opt = nil, *off = nil; NSDictionary *vars = nil; double t = 0;
    NSArray *bad = DMSMCheckAPIFull(simulate, checked, &opt, &off, gSMRowPassed, &vars, &t);
    gSMRowsKnown = YES; gSMCheckOptional = opt; gSMFeaturesOff = off; gSMVariants = vars; gSMSizedThreshold = t;
    gSMSizedChosen = DMSMVariantIs("window model", "sized");
    for (NSString *l in opt) DMLog([@"[smcheck] optional, not here: " stringByAppendingString:l]);
    for (NSString *f in off) DMLog([NSString stringWithFormat:@"[smcheck] without it: %@ is off on this iPadOS", f]);
    NSArray *paths = DMSMOtherWays(vars);
    if (paths.count) DMLog([NSString stringWithFormat:@"[smcheck] another iPadOS's way here (never run on a device): %@%@; Settings offers Stage Manager %@", [paths componentsJoinedByString:@"; "],
                            DMSMVariantIs("window model", "sized") ? [NSString stringWithFormat:@" (values up to %.0f read as fractions)", t] : @"",
                            DMSMWaysUntested(vars) ? @"as untested" : @"normally"]);
    return bad;
}
// Whether one row (by class and name) is there as we use it: the start-up check's answer; before any check ran (where none runs: no Stage Manager)
// the row is looked up now, without a log line.
MSBD_STAGE_MODULE_SHARED BOOL DMSMRowPassed(const char *cls, const char *sel) {
    for (size_t i = 0; i < kSMNeedsCount; i++) {
        if (strcmp(kSMNeeds[i].cls, cls) || strcmp(kSMNeeds[i].sel, sel)) continue;
        if (gSMRowsKnown) return gSMRowPassed[i];
        BOOL compared = NO;
        return DMSMRowProblem(&kSMNeeds[i], nil, &compared) == nil;
    }
    return NO;
}
// Windows told apart by their own scene (M-2, SMWindowKey.h): the window's identifier and Apple's entity for one window are there as we use them
// (optional rows, on every 16.x build read and the 17.0.3 headers). Else every key is an app key: the engine works by app, as before. Worked out
// once the start-up check has run (the same answer for the whole SpringBoard run: keys made earlier stay comparable). debug: /tmp/msb-sm-bybundle.
static int gSMPerWindow = -1;
MSBD_STAGE_MODULE_SHARED BOOL DMSMPerWindow(void) {
    if (gSMPerWindow >= 0) return gSMPerWindow == 1;
    BOOL on = DMSMRowPassed("SBDisplayItem", "uniqueIdentifier") && DMSMRowPassed("SBMainSwitcherControllerCoordinator", "_entityForDisplayItem:displayIdentity:");
#if DEBUG
    if (on && DMTestFlag("/tmp/msb-sm-bybundle")) on = NO;
#endif
    if (gSMRowsKnown) {
        gSMPerWindow = on ? 1 : 0;
        DMLog(on ? @"[smwin] windows are told apart by their own scene (two windows of one app are two windows)" : @"[smwin] windows are told apart by app here (as before): the window identifier rows are not as expected");
    }
    return on;
}
// The hooked methods' current implementations (to see afterwards that our hooks really went in): this layout engine's rows.
MSBD_STAGE_MODULE_SHARED NSArray<NSValue *> *DMSMHookedIMPs(void) {
    NSMutableArray *a = [NSMutableArray array];
    int gen = DMSMLayoutGen();
    for (size_t i = 0; i < kSMNeedsCount; i++) {
        if (!kSMNeeds[i].hooked || !DMSMRowInUse(&kSMNeeds[i], gen)) continue;
        Method m = DMSMRowMethod(&kSMNeeds[i], NULL);
        [a addObject:[NSValue valueWithPointer:m ? (const void *)method_getImplementation(m) : NULL]];
    }
    return a;
}
MSBD_STAGE_MODULE_SHARED NSArray<NSString *> *DMSMHooksNotInstalled(NSArray<NSValue *> *before, BOOL simulate) {
    NSArray *after = DMSMHookedIMPs();
    NSMutableArray *bad = [NSMutableArray array];
    NSUInteger k = 0;
    int gen = DMSMLayoutGen();
    for (size_t i = 0; i < kSMNeedsCount; i++) {
        if (!kSMNeeds[i].hooked || !DMSMRowInUse(&kSMNeeds[i], gen)) continue;
        const char *name = kSMNeeds[i].sel;
        DMSMRowMethod(&kSMNeeds[i], &name);
        BOOL same = k < before.count && k < after.count && [before[k] isEqual:after[k]];
        if (same || (simulate && k == 0)) [bad addObject:[NSString stringWithFormat:@"hook on -[%s %s] not installed", kSMNeeds[i].cls, name]];
        k++;
    }
    return bad;
}
// The name the windows' corner radius getter has here (stageCornerRaddii, sic, through 17; stageCornerRadii in 18.2), or NULL.
MSBD_STAGE_MODULE_SHARED const char *DMSMCornerRadiusSelector(void) {
    for (size_t i = 0; i < kSMNeedsCount; i++) if (kSMNeeds[i].alt && !strcmp(kSMNeeds[i].sel, "stageCornerRaddii")) {
        const char *name = NULL;
        return DMSMRowMethod(&kSMNeeds[i], &name) ? name : NULL;
    }
    return NULL;
}
// The verdict for the other processes (common/StageManagerAvailable.h): this iPadOS build, passed or not, a short reason, the list.
MSBD_STAGE_MODULE_SHARED void DMSMPublishVerdict(BOOL ok, NSString *reason, NSArray<NSString *> *details) {
    NSMutableDictionary *v = [NSMutableDictionary dictionary];
    v[@"build"] = MSBDOSBuild() ?: @"";
    v[@"os"] = [[NSProcessInfo processInfo] operatingSystemVersionString] ?: @"";
    v[@"ok"] = @(ok);
    v[@"layout"] = @(DMSMLayoutGen());   // (which layout engine's table was checked: 16 or 17)
    if (reason) v[@"reason"] = reason;
    if (details.count) v[@"details"] = details.count > 16 ? [details subarrayWithRange:NSMakeRange(0, 16)] : details;
    // (optional rows not here, and features left without any of their alternatives: Report a Problem shows them, nothing is greyed for them)
    if (gSMCheckOptional.count) v[@"optional"] = gSMCheckOptional.count > 8 ? [gSMCheckOptional subarrayWithRange:NSMakeRange(0, 8)] : gSMCheckOptional;
    if (gSMFeaturesOff.count) v[@"featuresOff"] = gSMFeaturesOff;
    DMSMRecordWays(v, gSMVariants);
    CFPreferencesSetValue(MSBD_SM_CHECK_KEY, (__bridge CFPropertyListRef)v, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// A call the start-up check had verified failed anyway (an object of another class than expected, a value that made no sense): kept with the verdict
// for reports (at most 8), the engine stays on (the wrappers refused the call, nothing was read or written).
MSBD_STAGE_MODULE_SHARED void DMSMRecordRuntimeFailure(NSString *line) {
    static int n = 0;
    if (!gSMCheckDone || n >= 8) return;
    n++;
    id cur = (__bridge_transfer id)CFPreferencesCopyValue(MSBD_SM_CHECK_KEY, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSMutableDictionary *v = [cur isKindOfClass:[NSDictionary class]] ? [cur mutableCopy] : nil;
    if (!v) return;
    NSMutableArray *r = [v[@"runtime"] isKindOfClass:[NSArray class]] ? [v[@"runtime"] mutableCopy] : [NSMutableArray array];
    [r addObject:line];
    v[@"runtime"] = r;
    CFPreferencesSetValue(MSBD_SM_CHECK_KEY, (__bridge CFPropertyListRef)v, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// The diagnostics' hook list (StatusBar.x DMDiagHooks, iPadOS 17+): the engine's hooks written for the OTHER layout engine (iPadOS 16's
// SBChamoisOverlappingController / SBMutableChamoisOverlappingModel on 17) and the corner radius under the name this iPadOS does not use
// (stageCornerRaddii through 17, stageCornerRadii from 18) are missing by design, not news: left out of the "missing" lists.
static BOOL DMSMHookNotForThisOS(const char *cls, const char *sel) {
    if (!cls || !sel) return NO;
    int gen = DMSMLayoutGen();
    if (gen == 17 && (!strcmp(cls, "SBChamoisOverlappingController") || !strcmp(cls, "SBMutableChamoisOverlappingModel"))) return YES;
    if (gen == 16 && !strcmp(cls, "SBContinuousExposeAutoLayoutController")) return YES;
    if (!strcmp(cls, "SBSwitcherChamoisLayoutAttributes") && (!strcmp(sel, "stageCornerRaddii") || !strcmp(sel, "stageCornerRadii"))) {
        Class c = objc_getClass(cls);
        return c && ![c instancesRespondToSelector:sel_registerName(sel)];   // (the name that is not here: the other one is hooked)
    }
    // (the side Dock's zoom into its icon, dock/Dock.x: 18 asks -shouldMatchMoveIconZoomingView:, 16 and 17 perform a match-move response; the one this iPadOS
    //  lacks is missing by design while the other is here, 1.8.2.2)
    if (!strcmp(cls, "SBFluidSwitcherViewController") && (!strcmp(sel, "shouldMatchMoveIconZoomingView:") || !strcmp(sel, "_performModifierMatchMoveToIconViewResponse:"))) {
        Class c = objc_getClass(cls);
        const char *other = !strcmp(sel, "shouldMatchMoveIconZoomingView:") ? "_performModifierMatchMoveToIconViewResponse:" : "shouldMatchMoveIconZoomingView:";
        return c && ![c instancesRespondToSelector:sel_registerName(sel)] && [c instancesRespondToSelector:sel_registerName(other)];
    }
    return NO;
}
MSBD_STAGE_MODULE_SHARED long long DMSMRoleOr(id stage, id item, long long dflt) { long long r = dflt; return DMSMStageRoleOfItem(stage, item, &r) ? r : dflt; }
MSBD_STAGE_MODULE_SHARED long long DMSMPolicyOr(id attrs, long long dflt) { long long p = dflt; return DMSMAttrSizingPolicy(attrs, &p) ? p : dflt; }
// A stage of several windows cut back to its primary window (another engine takes over: without Stage Manager a multi-window stage is a multi-app
// layout, which iPadOS shows as Split View). iPadOS 16.4 and later: the other windows taken out one by one (roles re-read after each removal:
// Stage Manager renumbers them -- reading them from the original stage left a two-app layout behind, logic test SM-6). 16.2-16.3 have no
// -appLayoutByRemovingItemInLayoutRole:, so the primary window's leaf stage, the same single-window stage in one step. nil: nothing to cut (one
// window), or neither way is here (*unsupported then YES).
MSBD_STAGE_MODULE_SHARED id DMSMStageCutToPrimary(id stage, BOOL *unsupported) {
    if (unsupported) *unsupported = NO;
    if (DMSMStageItemsMap(stage).count < 2) return nil;
    if (DMSMRowPassed("SBAppLayout", "appLayoutByRemovingItemInLayoutRole:")) {
        id single = stage;
        for (int guard = 0; guard < DMSM_ROLES_MAX + 2; guard++) {   // (one removal per window: covers a desktop as large as the role table allows, not just the old four)
            NSDictionary *left = DMSMStageItemsMap(single);
            if (left.count < 2) break;
            long drop = 0;
            for (id item in left) { long role = (long)DMSMRoleOr(single, item, 0); if (role > 1) { drop = role; break; } }
            if (!drop) break;
            id next = DMSMStageWithoutRole(single, drop);
            if (!next || next == single) break;
            single = next;
        }
        return single != stage ? single : nil;
    }
    if (DMSMRowPassed("SBAppLayout", "leafAppLayoutForRole:")) {
        id leaf = DMSMStageLeaf(stage, 1);
        return leaf && leaf != stage && DMSMStageItemsMap(leaf).count == 1 ? leaf : nil;
    }
    if (unsupported) *unsupported = YES;
    return nil;
}

// ---- iPadOS 17: the auto-layout engine's objects (SBContinuousExposeAutoLayout*, %group SMLayout17) ---------------------------------------------
// A layout pass (SBContinuousExposeAutoLayoutController) works on a SPACE (the stage's windows as ITEMS: a center "position" and a "size" in points
// of the container, and whether the item is in its default, system-managed place) with a CONFIGURATION (the container bounds, the Dock's height
// with its bottom padding, the stage's SBSwitcherChamoisLayoutAttributes). Read with the same checks as everything above: class, selector and
// signature first; values that make no sense are refused (nil / NO), and a refused read makes the hook leave Apple's result as it is.
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsKind(id o, const char *cls) { Class c = objc_getClass(cls); return o && c && [o isKindOfClass:c]; }
MSBD_STAGE_MODULE_SHARED BOOL DMSMRectSane(CGRect r) {
    return isfinite(r.origin.x) && isfinite(r.origin.y) && isfinite(r.size.width) && isfinite(r.size.height)
        && r.size.width >= 100.0 && r.size.height >= 100.0 && r.size.width < 20000.0 && r.size.height < 20000.0
        && fabs(r.origin.x) < 20000.0 && fabs(r.origin.y) < 20000.0;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMCfgBounds(id cfg, CGRect *out) {
    if (!DMSMIsKind(cfg, "SBContinuousExposeAutoLayoutConfiguration")) return NO;
    SEL sel = NSSelectorFromString(@"containerBounds");
    if (!DMSMSigOK(cfg, sel, DMSMSigRect(), "auto-layout configuration containerBounds")) return NO;
    CGRect r = ((CGRect (*)(id, SEL))objc_msgSend)(cfg, sel);
    if (!DMSMRectSane(r)) { DMSMAPIFail(@"auto-layout configuration containerBounds", [@"not a container: " stringByAppendingString:NSStringFromCGRect(r)]); return NO; }
    if (out) *out = r;
    return YES;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMCfgDock(id cfg, double *out) {
    if (!DMSMIsKind(cfg, "SBContinuousExposeAutoLayoutConfiguration")) return NO;
    SEL sel = NSSelectorFromString(@"dockHeightWithBottomEdgePadding");
    if (!DMSMSigOK(cfg, sel, DMSMSigDouble(), "dockHeightWithBottomEdgePadding")) return NO;
    double d = ((double (*)(id, SEL))objc_msgSend)(cfg, sel);
    if (!isfinite(d) || d < 0 || d > 1000.0) { DMSMAPIFail(@"dockHeightWithBottomEdgePadding", [NSString stringWithFormat:@"not a height: %g", d]); return NO; }
    if (out) *out = d;
    return YES;
}
// A BOOL of the configuration's Stage Manager attributes (prefersDockHidden / prefersStripHidden: in the 17.0.3 headers; optional, NO when not there).
MSBD_STAGE_MODULE_SHARED BOOL DMSMCfgChamoisFlag(id cfg, NSString *name) {
    if (!DMSMIsKind(cfg, "SBContinuousExposeAutoLayoutConfiguration")) return NO;
    SEL get = NSSelectorFromString(@"chamoisLayoutAttributes");
    if (!DMSMSigOK(cfg, get, DMSMSigObj(), "auto-layout configuration chamoisLayoutAttributes")) return NO;
    id a = ((id (*)(id, SEL))objc_msgSend)(cfg, get);
    SEL sel = NSSelectorFromString(name);
    if (!DMSMIsKind(a, "SBSwitcherChamoisLayoutAttributes") || ![a respondsToSelector:sel] || !DMSMSigOK(a, sel, DMSMSigBool(), name.UTF8String)) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(a, sel);
}
// The space's items (nil when anything is not what the headers say: then nothing is changed).
static NSArray *DMSMSpaceItems(id space) {
    if (!DMSMIsKind(space, "SBContinuousExposeAutoLayoutSpace")) return nil;
    SEL sel = NSSelectorFromString(@"items");
    if (!DMSMSigOK(space, sel, DMSMSigObj(), "auto-layout space items")) return nil;
    id items = ((id (*)(id, SEL))objc_msgSend)(space, sel);
    if (![items isKindOfClass:[NSArray class]]) return nil;
    for (id it in items) if (!DMSMIsKind(it, "SBContinuousExposeAutoLayoutItem")) { DMSMAPIFail(@"auto-layout space items", [NSString stringWithFormat:@"an item of class %@", NSStringFromClass([it class])]); return nil; }
    return items;
}
static BOOL DMSMItemPosition(id item, CGPoint *out) {
    SEL sel = NSSelectorFromString(@"position");
    if (!DMSMIsKind(item, "SBContinuousExposeAutoLayoutItem") || !DMSMSigOK(item, sel, DMSMSigCenter(), "auto-layout item position")) return NO;
    CGPoint p = ((CGPoint (*)(id, SEL))objc_msgSend)(item, sel);
    if (!isfinite(p.x) || !isfinite(p.y) || fabs(p.x) > 40000.0 || fabs(p.y) > 40000.0) return NO;
    if (out) *out = p;
    return YES;
}
static BOOL DMSMItemSize(id item, CGSize *out) {
    SEL sel = NSSelectorFromString(@"size");
    if (!DMSMIsKind(item, "SBContinuousExposeAutoLayoutItem") || !DMSMSigOK(item, sel, DMSMSigCGSize(), "auto-layout item size")) return NO;
    CGSize z = ((CGSize (*)(id, SEL))objc_msgSend)(item, sel);
    if (!isfinite(z.width) || !isfinite(z.height) || z.width < 1.0 || z.height < 1.0 || z.width > 20000.0 || z.height > 20000.0) return NO;
    if (out) *out = z;
    return YES;
}
static BOOL DMSMItemSetPosition(id item, CGPoint p) {
    SEL sel = NSSelectorFromString(@"setPosition:");
    if (!isfinite(p.x) || !isfinite(p.y) || fabs(p.x) > 40000.0 || fabs(p.y) > 40000.0) { DMSMAPIFail(@"auto-layout item setPosition:", [@"refused to hand over " stringByAppendingString:NSStringFromCGPoint(p)]); return NO; }
    if (!DMSMIsKind(item, "SBContinuousExposeAutoLayoutItem") || !DMSMSigOK(item, sel, DMSMSigVoidPoint(), "auto-layout item setPosition:")) return NO;
    ((void (*)(id, SEL, CGPoint))objc_msgSend)(item, sel, p);
    return YES;
}
static BOOL DMSMItemInDefaultPosition(id item, BOOL *out) {
    SEL sel = NSSelectorFromString(@"isInDefaultPosition");
    if (!DMSMIsKind(item, "SBContinuousExposeAutoLayoutItem") || !DMSMSigOK(item, sel, DMSMSigBool(), "auto-layout item isInDefaultPosition")) return NO;
    if (out) *out = ((BOOL (*)(id, SEL))objc_msgSend)(item, sel);
    return YES;
}
static BOOL DMSMItemSetInDefaultPosition(id item, BOOL on) {
    SEL sel = NSSelectorFromString(@"setInDefaultPosition:");
    if (!DMSMIsKind(item, "SBContinuousExposeAutoLayoutItem") || !DMSMSigOK(item, sel, DMSMSigVoidBool(), "auto-layout item setInDefaultPosition:")) return NO;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(item, sel, on);
    return YES;
}
// A window's center kept inside `area`: its whole frame in the area; where the window is larger than the area, its top and left edges win (the
// title bar and traffic lights stay reachable, like a Mac; Apple's own clamp lets the bottom/right win).
static CGPoint DMSMClampCenter(CGPoint c, CGSize s, CGRect area) {
    CGFloat x = c.x, y = c.y;
    x = MIN(x, CGRectGetMaxX(area) - s.width / 2.0);  x = MAX(x, CGRectGetMinX(area) + s.width / 2.0);
    y = MIN(y, CGRectGetMaxY(area) - s.height / 2.0); y = MAX(y, CGRectGetMinY(area) + s.height / 2.0);
    return CGPointMake(x, y);
}
// One iPadOS 17 layout pass, around Apple's -_performAutoLayoutWithSpace:configuration:stageInset: (%group SMLayout17, StatusBar.x). Kept here
// (checked wrappers only, no Logos) so the Mac test can run it around a stand-in of 17.6.1's own pass (tools/test-smlayout17.m).
//  begin: each window's place and size before Apple's pass -- none for a window with no place yet ((0,0): Apple centres it) -- and a LONE window's
//         "default position" flag hidden from this pass (Apple centres a lone system-managed window; our windows are not system managed anyway,
//         DMSMAttrPlacedByUser);
//  end:   the lone window's flag put back, and every remembered window at its own place again, kept inside `area` (our stage area, what Apple's
//         pass returns: -stageAreaForSpace:configuration:, hooked) instead of Apple's container inset by its screen edge padding.
// A window as big as the container (our full screen inside the stage, sizing policy 2) goes back to the container's centre: Apple's padding clamp
// pushes a window bigger than the padded container to its far edges (17.6.1: x = min(max(x, minX + w/2), maxX - w/2) of the container inset by
// the screen edge padding -- a 1194 pt window ends 48 pt left and up), and only re-centres it when it is the stage's only window. Apple's own full
// screen is a stage of its own; ours shares the stage with the windows (they can come in front of it), so with windows around it ours was moved.
// Anything unreadable is left out (Apple's result stays for that window).
// A window the user let go partly past the screen's edge (1.8.8.3, SMPastEdge.h): `kept`, when the hook hands one over, answers whether a window at
// this centre and size, in a container of this size, stands at such a place (or is such a window a resize by hand is changing), and where it keeps it
// (its last argument: that place by the rule against the desktop as it is now, StatusBar.x DMSMPastEdgeHeldAt); that window goes there, not clamped
// into the stage area (its top still under the area's top: else clamped as any other). keptPast counts them for the caller.
// 1.8.9 (B114): `dragged`, when the hook hands one over, is asked first for each window (its auto-layout item, its place before Apple's pass, its size,
// the container): YES for the window under Stage Manager's own drag held past an edge where the finger has it -- recorded there, and *p that place
// (StatusBar.x DMSMAppleDragPass17) -- so `kept` then keeps it there instead of the clamp; NO leaves the place as it was.
MSBD_STAGE_MODULE_SHARED DMSM17Pass DMSM17PassBegin(id space, BOOL haveContainer, CGRect container) {
    DMSM17Pass pass = { nil, nil, NO, haveContainer ? container.size : CGSizeZero, NULL, 0, NULL };
    NSArray *items = DMSMSpaceItems(space);
    NSMutableArray *before = [NSMutableArray array];
    for (id it in items) {
        CGPoint p; CGSize z;
        BOOL keep = haveContainer && DMSMItemPosition(it, &p) && DMSMItemSize(it, &z) && !(p.x == 0 && p.y == 0);
        BOOL full = keep && z.width >= container.size.width - 1.0 && z.height >= container.size.height - 1.0;
        if (full) p = CGPointMake(CGRectGetMidX(container), CGRectGetMidY(container));
        [before addObject:keep ? @[it, [NSValue valueWithCGPoint:p], [NSValue valueWithCGSize:z], @(full)] : [NSNull null]];
    }
    pass.before = before;
    if (items.count == 1 && before.firstObject != [NSNull null] && ![before.firstObject[3] boolValue]) {
        BOOL def = NO;
        if (DMSMItemInDefaultPosition(items.firstObject, &def) && def && DMSMItemSetInDefaultPosition(items.firstObject, NO)) { pass.lone = items.firstObject; pass.loneHidden = YES; }
    }
    return pass;
}
// Returns how many windows were put back at their place (-1: the area was not a rectangle, nothing moved).
MSBD_STAGE_MODULE_SHARED int DMSM17PassEnd(DMSM17Pass *pass, CGRect area) {
    if (pass->loneHidden) { DMSMItemSetInDefaultPosition(pass->lone, YES); pass->loneHidden = NO; }
    if (!DMSMRectSane(area)) return -1;
    int moved = 0;
    for (id e in pass->before) {
        if (e == [NSNull null]) continue;
        NSArray *en = e;
        CGPoint p = [en[1] CGPointValue], now, keep = p; CGSize z = [en[2] CGSizeValue];
        if (pass->dragged && ![en[3] boolValue] && pass->container.width > 0 && pass->container.height > 0 && pass->dragged(en[0], &p, z, pass->container)) keep = p;   // (B114, above)
        // (a window the user let go past an edge, at that place: kept where the callback keeps it, its top under the area's top -- the kept top: one
        //  recorded at the top edge while the menu bar hid itself is kept under the bar again, past its edge still, 1.8.8.4)
        BOOL past = ![en[3] boolValue] && pass->kept && pass->container.width > 0 && pass->container.height > 0 && pass->kept(p, z, pass->container, &keep) && isfinite(keep.x) && isfinite(keep.y) && keep.y - z.height / 2.0 >= CGRectGetMinY(area) - 0.5;
        if (past) pass->keptPast++;
        CGPoint want = [en[3] boolValue] ? p : past ? keep : DMSMClampCenter(p, z, area);   // (full screen: the container's centre, not clamped into the stage area)
        if (!DMSMItemPosition(en[0], &now) || (fabs(now.x - want.x) < 0.5 && fabs(now.y - want.y) < 0.5)) continue;
        if (DMSMItemSetPosition(en[0], want)) moved++;
    }
    return moved;
}

// iPadOS 17: whether a window role's frame is made the whole container (green's full screen inside a desktop, DMSMFrameForRole17 in StatusBar.x):
// Stage Manager's windowing on, our engine placing the windows, a window role (not the floating 3 or centre 4 one) of a stage of two or more windows
// whose attributes say maximized (policy 2), and Apple's frame not the container already. 17 lays such a window out as the largest window of the
// size grid, and its auto-layout then puts the policy back to snap-to-grid (17.5.1 trace); a lone maximized window already gets the container.
DMSM_SIG(DMSMSigFrameForRole17, @encode(CGRect), @encode(long long), @encode(id), @encode(CGRect), @encode(long long), @encode(id), @encode(double), @encode(double), @encode(BOOL), @encode(BOOL), @encode(BOOL), @encode(BOOL))
MSBD_STAGE_MODULE_SHARED BOOL DMSMWholeScreenFrame17(BOOL windowing, BOOL ourEngine, long long role, CGRect apple, CGRect bounds, NSUInteger windows, long long policy) {
    if (!windowing || !ourEngine || role == 3 || role == 4 || role <= 0 || !DMSMRectSane(bounds) || CGRectEqualToRect(apple, bounds)) return NO;
    return windows >= 2 && policy == 2;
}

// ---- the window sizes Stage Manager allows (-[SBSwitcherChamoisLayoutAttributes gridWidths / gridHeights], %group SMEngine) ----------------------------
// (the window sizes Stage Manager allows, a list of widths and one of heights ~10 pt apart up to 48 pt short of the edges; a size is rounded to them.
//  Our engine: every whole point up to the screen size -- one cached list per length, so exact sizes cost nothing)
// iPadOS 17+: the shortest window. 17.6.1 builds the height list from 480 pt up (-[SBSwitcherChamoisSettings layoutAttributesForContainerBounds:...]:
// _gridHeightsForSafeHeight:minimumHeight:480.0 ...; widths from 320), and its flexible grid (_SBDisplayItemFlexibleGrid) only ever picks a height
// from that list -- so a window was never shorter than 480 pt: Fit to Window's quarters and the Top/Bottom Half layouts in landscape (an 11" iPad's
// quarter is 321 pt, an iPad Air's 314) came out 480 pt tall and overlapped. On 16.7.7 the engine ran with TrollPad's list (from 150: TrollPad
// -setGridHeights:), which hid this. 17+: the height list starts at 300 pt (every iPad with Stage Manager has quarters of at least 314 pt). 16:
// Apple's minimum, as before. The diagnostics record shows Apple's first sizes.
// Every iPadOS (1.7.0): never below the smallest window of the other engines either (WindowMinSize.h: the app 320 x 300). TrollPad's lists start
// at 150 (-setGridWidths: / -setGridHeights:, 16.7.7 and 17.5.1), and a corner drag took an app down to 150 x 150 (17.5.1 and 16.7.7, 29 Oct):
// a window's live resize stops at the lists' first sizes (-[SBItemResizeGestureSwitcherModifier handleGestureEvent:] reads gridWidths /
// gridHeights' firstObject, with Apple's rubber band past it) and the size it ends at comes from the same lists (17: _SBDisplayItemFlexibleGrid
// builds its widths and heights from them, its -minSize is their first sizes). So the lists start there and the app is laid out once, at a size it
// can take. Where Apple's own list starts higher (a width of 414 on wide displays, 16's heights) it is Apple's; a screen smaller than that: as Apple's.
MSBD_STAGE_MODULE_SHARED const CGFloat kSM17MinWindowHeight = kMSBDWindowMinAppHeight;   // (300: WindowMinSize.h, the app's smallest height on every engine)
MSBD_STAGE_MODULE_SHARED double gSMAppleGridLo[2];   // (the smallest width / height in Apple's lists, as last seen: the iPadOS 17 diagnostics record)
MSBD_STAGE_MODULE_SHARED NSArray<NSNumber *> *DMSMFineGrid(NSArray *orig, CGFloat full, int axis) {   // axis: 0 widths, 1 heights
    static NSMutableDictionary<NSString *, NSArray *> *cache;
    if (![orig isKindOfClass:[NSArray class]] || orig.count == 0 || !isfinite(full) || full < 100.0 || full > 20000.0) return orig;
    // (only a list of numbers, as on 16.7.7: anything else -- boxed values, objects of another kind -- is Apple's as it is; a KVC @min over it
    //  threw inside Stage Manager's layout pass, review S6)
    CGFloat lo = CGFLOAT_MAX;
    for (id x in orig) { if (![x isKindOfClass:[NSNumber class]]) return orig; lo = MIN(lo, [x doubleValue]); }
    if (!isfinite(lo) || lo < 1.0 || lo > full) return orig;
    if (axis >= 0 && axis < 2) gSMAppleGridLo[axis] = lo;
    CGFloat least = axis == 0 ? kMSBDWindowMinWidth : kMSBDWindowMinAppHeight;   // (every engine's smallest app, see above)
    if (lo < least && least < full) lo = least;
    if (axis == 1 && DMSMLayoutGen() == 17 && lo > kSM17MinWindowHeight && kSM17MinWindowHeight < full) lo = kSM17MinWindowHeight;   // (iPadOS 17+, see above)
#if DEBUG
    // (debug, 1.8.9 GitHub #20: /tmp/msb-smgrid-h600 -- the heights start at 600, as a native iPadOS 16 iPad's own list starts at 480: the device rows of
    //  a window laid out taller than it asks -- App Window Sizes' Small in landscape on a 12.9", a 505 pt card -- on iPads whose TrollPad lists start at 150)
    if (axis == 1 && DMTestFlag("/tmp/msb-smgrid-h600") && 600.0 < full) lo = MAX(lo, 600.0);
#endif
    NSString *key = [NSString stringWithFormat:@"%.0f-%.0f", lo, full];
    NSArray *hit = cache[key];
    if (hit) return hit;
    NSMutableArray *a = [NSMutableArray arrayWithCapacity:(NSUInteger)(full - lo + 1)];
    for (CGFloat v = ceil(lo); v <= full; v += 1.0) [a addObject:@(v)];
    if (!cache) cache = [NSMutableDictionary dictionary];
    cache[key] = a;
    DMLog([NSString stringWithFormat:@"[sm] size grid %.0f..%.0f (Apple's: %lu sizes, %@ .. %@)", lo, full, (unsigned long)orig.count, orig.firstObject, orig.lastObject]);
    return a;
}
// ==== END SECTION: SMEngineAPI.h ====
// ---- Stage Manager as the engine: the parts that act (DMSMEngine) ----
// The window's own "..." menu action (SBTopAffordanceViewController: closeAction, removeFromSetAction = Minimize, maximizationAction = Enter Full
// Screen, moveToDisplayAction, ...). NO when that window or action is not there (the caller then does what it did before).
// Windows we minimized (Stage Manager keeps each in a hidden stage of its own): never "the desktop" when an app joins it -- logic test F2: a
// minimized window came back with the next app launched from the Home Screen. A window leaves the set when it is opened again or closed.
static NSMutableSet<NSString *> *gSMMinimized;
// Saved across a respring: nothing in Apple's model says a stage is a minimized window (it is a hidden stage like any other), so after a respring
// the minimized windows counted as windows again -- the next launch could join a minimized window's stage (it is the most recent one right after a
// minimize) and the Mac Switcher showed them again with their desktop. Read once, written only when the set changes.
// (M-2: one entry per WINDOW -- its key, SMWindowKey.h; an entry by app, as older versions saved them, covers the app's windows until one of
//  them is opened again)
static NSString *DMSMStatePath(void) { return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Preferences/com.besiktasliseba.macstatusbar.stagemanager.plist"]; }
MSBD_STAGE_MODULE_SHARED NSMutableSet<NSString *> *DMSMMinimizedSet(void) {
    if (!gSMMinimized) {
        gSMMinimized = [NSMutableSet set];
        NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:DMSMStatePath()];
        NSArray *m = [st isKindOfClass:[NSDictionary class]] ? st[@"minimized"] : nil;
        if ([m isKindOfClass:[NSArray class]]) for (id b in m) if ([b isKindOfClass:[NSString class]] && [(NSString *)b length]) [gSMMinimized addObject:b];
        if (gSMMinimized.count) DMLog([NSString stringWithFormat:@"[smengine] minimized windows from before the respring: %@", [[gSMMinimized allObjects] componentsJoinedByString:@", "]]);
    }
    return gSMMinimized;
}
// The place each window had before our green made it full screen (1.7.4 item 11): the whole window's frame (our title bar and the card) and the
// screen's size then, by window key -- saved with the minimized set, so the green brings it back there after a respring too. gSMPreZoom (below) keeps
// the attributes for this SpringBoard; after a respring only this is left: the window came back at the default place (Settings 0.6 x 0.72 in the
// middle, A12Z, after a Menu Bar Size respring), where the other engines' green now finds gLastWindowFrames again (DMRestoreLastFrames).
MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, NSDictionary *> *gSMPreZoomPlaces;
MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, NSDictionary *> *DMSMPreZoomPlaces(void) {
    if (!gSMPreZoomPlaces) {
        gSMPreZoomPlaces = [NSMutableDictionary dictionary];
        NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:DMSMStatePath()];
        NSDictionary *z = [st isKindOfClass:[NSDictionary class]] ? st[@"preZoom"] : nil;
        if ([z isKindOfClass:[NSDictionary class]]) for (id k in z) if ([k isKindOfClass:[NSString class]] && [z[k] isKindOfClass:[NSDictionary class]] && [z[k][@"f"] isKindOfClass:[NSString class]] && [z[k][@"s"] isKindOfClass:[NSString class]]) gSMPreZoomPlaces[k] = z[k];
    }
    return gSMPreZoomPlaces;
}
// Where each app's window closed last, while the app runs (SMClosedPlace.h; app -> its place), in the same file: kept across a respring.
static NSMutableDictionary<NSString *, NSDictionary *> *gSMClosedPlaces;
static BOOL gSMClosedOld = NO;   // (read from the file and not looked at yet: DMSMClosedPlacesFirstLook)
MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, NSDictionary *> *DMSMClosedPlaces(void) {
    if (!gSMClosedPlaces) {
        NSDictionary *st = [NSDictionary dictionaryWithContentsOfFile:DMSMStatePath()];
        gSMClosedPlaces = DMSMClosedPlacesFromFile([st isKindOfClass:[NSDictionary class]] ? st[@"closed"] : nil);
        gSMClosedOld = gSMClosedPlaces.count > 0;
        if (gSMClosedPlaces.count) DMLog([NSString stringWithFormat:@"[smclosed] where closed windows were, from before the respring: %@", [[gSMClosedPlaces.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]]);
    }
    return gSMClosedPlaces;
}
// The first look after a start: a place from the file is kept only for an app that still runs. The exit that would have forgotten it came with the
// respring or the restart, where nothing of ours saw it, so the app's next window opened where its last one closed before the start.
MSBD_STAGE_MODULE_SHARED void DMSMClosedPlacesFirstLook(void) {
    (void)DMSMClosedPlaces();
    if (!gSMClosedOld) return;
    gSMClosedOld = NO;
    NSSet<NSString *> *running = DMLiveRunningBundleIDs();
    NSMutableArray<NSString *> *gone = [NSMutableArray array];
    for (NSString *b in gSMClosedPlaces.allKeys) if (![running containsObject:b]) [gone addObject:b];
    if (!gone.count) return;
    [gSMClosedPlaces removeObjectsForKeys:gone];
    DMLog([NSString stringWithFormat:@"[smclosed] not running after the start, where their closed windows were is forgotten: %@", [[gone sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]]);
    DMSMStateWrite();
}
// (an entry goes only when its window zooms back or its app is force-quit: a window closed while full screen -- its red light, a swipe in the App
//  Switcher -- left its place in the file for good, a new key for every new window of a multi-window app. So once there are more than 64, the ones
//  of windows in no stage any more go, as DMSMTurnNote keeps gSMTurnFrames; `keep` (the window just kept) stays whatever the stages say. 1.7.4 review)
MSBD_STAGE_MODULE_SHARED void DMSMPreZoomPrune(NSString *keep) {
    if (gSMPreZoomPlaces.count <= 64) return;
    NSMutableSet<NSString *> *alive = [NSMutableSet set];
    for (id al in DMSMRecentStages()) for (id it in DMSMStageItemsMap(al)) { NSString *k = DMSMItemKey(it); if (k.length) [alive addObject:k]; }
    if (!alive.count) return;   // (the stages not read: nothing taken out)
    NSUInteger before = gSMPreZoomPlaces.count;
    for (NSString *k in [gSMPreZoomPlaces allKeys]) {
        if ([k isEqualToString:keep] || [alive containsObject:k]) continue;
        BOOL covered = NO;   // (an app's key -- windows not told apart when it was kept -- stays while a window of the app is in a stage)
        if (DMSMKeyIsApp(k)) for (NSString *a in alive) if (DMSMKeyCovers(k, a)) { covered = YES; break; }
        if (!covered) [gSMPreZoomPlaces removeObjectForKey:k];
    }
    if (gSMPreZoomPlaces.count < before) DMLog([NSString stringWithFormat:@"[smengine] places before full screen: %lu of windows that are gone dropped (%lu kept)", (unsigned long)(before - gSMPreZoomPlaces.count), (unsigned long)gSMPreZoomPlaces.count]);
}
// (1.8.2.1 review, finding 3: the file is written off the main thread, in order, as the window state and the desktops are; the minimized marks share it)
static dispatch_queue_t DMSMStateWriteQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("MacStatusBar.stagemanager.save", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0)); });
    return q;
}
MSBD_STAGE_MODULE_SHARED void DMSMStateWrite(void) {   // (the minimized set, the places before full screen and the windows' layouts, one file)
    // (made on the main thread, where all three are kept: a call from another thread is sent there -- 1.8.2.1 review, finding 4)
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMSMStateWrite(); }); return; }
    NSMutableDictionary *st = [@{@"minimized": [[DMSMMinimizedSet() allObjects] sortedArrayUsingSelector:@selector(compare:)]} mutableCopy];
    if (DMSMPreZoomPlaces().count) st[@"preZoom"] = [gSMPreZoomPlaces copy];
    { NSDictionary *closed = DMSMClosedPlacesForFile(DMSMClosedPlaces()); if (closed.count) st[@"closed"] = closed; }   // (where closed windows were, while their apps run)
    // (the layouts noted, 1.8.2.1: as they are in memory -- a window's go only where it is known to have closed, DMSMTurnForget)
    gSMTurnLayoutWritten = [DMSMTurnLayouts() copy];
    if (gSMTurnLayoutWritten.count) st[@"layouts"] = gSMTurnLayoutWritten;
    { int room = DMDockRoomSaved(); if (room >= 0) st[@"dockAutoHide"] = @(room); }   // (the Dock's room the windows are placed for: F2, DMDockRoomAfterStartSM)
    NSDictionary *out = [st copy];   // (nothing in it changes after this: written as it is now)
    NSString *path = DMSMStatePath();
    static NSUInteger writes;
    NSUInteger mine = ++writes;
    MSBDStateWrite(DMSMStateWriteQueue(), out, path, ^BOOL{ return mine == writes; });
}
// App Window Sizes (1.8.8, design 1.6, closing amendment 6): an app whose size changed loses the places before full screen of its windows kept in
// this file (preZoom), whichever engine runs, so a switch of engine keeps nothing stale. The places as they are in memory, already without the
// app's (DMSMForgetPlacesOf), put in the file's preZoom -- and where closed windows were, in its closed -- on its own writer, so the writes stay in order; the minimized set, the layouts and the
// Dock's room are left as written (DMSMStateWrite would write them from memory, which is not this start's with Aerial, Zetsu or MilkyWay4).
MSBD_STAGE_MODULE_SHARED void DMAppSizeWriteSMPreZoom(void) {
    NSDictionary *left = [DMSMPreZoomPlaces() copy];
    NSDictionary *closed = DMSMClosedPlacesForFile(DMSMClosedPlaces());
    NSString *path = DMSMStatePath();
    dispatch_async(DMSMStateWriteQueue(), ^{
        NSMutableDictionary *st = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy];
        if (!st && access(path.fileSystemRepresentation, F_OK) == 0) return;   // (there, and not to be read just now: never written over with this part alone, 651)
        if (!st) st = [NSMutableDictionary dictionary];
        if (left.count) st[@"preZoom"] = left; else [st removeObjectForKey:@"preZoom"];   // (as DMSMStateWrite writes it: no empty preZoom)
        if (closed.count) st[@"closed"] = closed; else [st removeObjectForKey:@"closed"];
        [st writeToFile:path atomically:YES];
    });
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsMinimized(NSString *key) { return DMSMKeySetHas(DMSMMinimizedSet(), key); }
// Takes exactly these entries out of the saved minimized set (no app-wide removal: an older version's entry for an app stays) and saves it. Their
// pictures for the grow back out of the Dock go with them (1.8.7.5, audit L37 of 1.8.7.2: the marks went, the pictures stayed). A picture growing
// right now is not among them: DMSMGrowFromDock takes it out of the store before it grows, and it ends with its card.
MSBD_STAGE_MODULE_SHARED void DMSMMinimizedDrop(NSSet<NSString *> *keys) {
    for (NSString *k in keys) [gSMMinPictures removeObjectForKey:k];
    NSMutableSet *s = DMSMMinimizedSet();
    NSUInteger before = s.count;
    [s minusSet:keys];
    if (s.count == before) return;
    DMSMStateWrite();
}
MSBD_STAGE_MODULE_SHARED void DMSMSetMinimized(NSString *key, BOOL on) {
    if (!key.length) return;
    NSMutableSet *s = DMSMMinimizedSet();
    BOOL changed = NO;
    if (on) { if (![s containsObject:key]) { [s addObject:key]; changed = YES; } }
    else changed = DMSMKeySetRemove(s, key);   // (the window, and an entry for its app: one of its windows is open again)
    if (!changed) return;
    DMSMStateWrite();
    if (!on && gSMMinPictures[key] && [NSThread isMainThread]) DMSMGrowFromDock(key, 0);   // (opened again: out of its Dock icon)
}
// A minimized window that is gone -- its stage removed: the app quit from the App Switcher (a window's scene ends with it), or the window closed
// some other way -- loses its mark and its picture at the next look (DMSMMinimizedLook, below: the stages changed, or once a second, and at an
// icon tap), not only at the next start (SMHome.h). The mark stayed for the rest of this SpringBoard: opened
// again, the app's new window (its default scene: the same key) was taken for that window, and its old picture grew out of the Dock over the
// fresh window for 0.4 to 1.6 s; the mark also gave the app a running dot (1.8.7.5, audit L37 of 1.8.7.2). Every recent stage counts, the hidden
// ones too (a minimized window waits in one, as one on another Mac Switcher desktop does); stages not read whole drop nothing (DMSMWindowKeysIn).
// Window keys only (SMWindowKey.h DMSMKeysGone, as at the start): an app's key -- an older version's entry, windows told apart by app -- stays.
static void DMSMMinimizedForgetClosed(void) {
    if (!gSMTurnStartSettled || !DMSMPerWindow() || (!gSMMinPictures.count && !DMSMMinimizedSet().count)) return;
    NSArray *stages = DMSMRecentStages();
    static NSArray *last = nil; static CFTimeInterval lastAt = 0;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL same = last.count == stages.count && now - lastAt < 1.0;
    for (NSUInteger i = 0; same && i < stages.count; i++) if (last[i] != stages[i]) same = NO;
    if (same) return;
    last = [stages copy]; lastAt = now;
    NSSet<NSString *> *present = DMSMWindowKeysIn(stages);
    if (!present) return;
    NSMutableSet<NSString *> *keys = [DMSMMinimizedSet() mutableCopy];
    if (gSMMinPictures.count) [keys addObjectsFromArray:gSMMinPictures.allKeys];   // (a picture whose mark went another way: of no use once its window is gone)
    NSSet<NSString *> *gone = DMSMKeysGone(keys, present);
    if (!gone.count) return;
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    NSUInteger marks = 0, pictures = 0;
    for (NSString *k in gone) { if ([DMSMMinimizedSet() containsObject:k]) marks++; if (gSMMinPictures[k]) pictures++; [names addObject:DMSMKeyText(k)]; }
    DMSMMinimizedDrop(gone);
    DM_FEATURE_MARK("sm-minimized-gone-dropped");
    DMLog([NSString stringWithFormat:@"[smengine] windows that are gone (in no stage): %lu minimized mark(s) and %lu picture(s) dropped -- %@", (unsigned long)marks, (unsigned long)pictures, [[names sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]]);
}
// When that look runs: from DMSMWatchTurn (the stages changed, or once a second) and at an icon tap, before the tap reads a mark or a picture
// (DMSMAddToStage) -- whenever no Mac Switcher slide, switcher gesture or workspace transaction is under way (inside one a window can be in no
// stage for a moment), the App Switcher up or not. It waited for the App Switcher to close, as the layout notes do (its cards are drawn small),
// but which stages hold which windows does not change with the cards' size, a card swiped away there is a window gone, and the app's Dock icon
// can be tapped while the App Switcher is still up: the stale mark and picture were read then, and the old picture grew over the fresh window
// as before (1.8.7.5, review of audit track f, finding 1).
MSBD_STAGE_MODULE_SHARED void DMSMMinimizedLook(void) {
    if (gMSWSwitching || DMSMGestureLive() || DMSMWorkspaceBusy()) return;
    DMSMMinimizedForgetClosed();
}
// A switcher gesture's own end showed these windows' stage as SpringBoard built it (SMDesktop.h: a swipe along the bottom edge to the previous
// app, Apple's way since 1.5.2): they are on screen again, so none of them is a minimized window any more -- quietly, without the grow out of the
// Dock (SpringBoard's own switch shows them; a full-screen app the desktop sent away was marked minimized by its removeFromSet).
MSBD_STAGE_MODULE_SHARED void DMSMShownByGesture(NSSet<NSString *> *keys) {
    for (NSString *k in keys) {
        if (!DMSMIsMinimized(k)) continue;
        [gSMMinPictures removeObjectForKey:k];
        DMSMSetMinimized(k, NO);
        DMLog([NSString stringWithFormat:@"[smjoin] %@: on screen again after the swipe -- no longer a minimized window", DMSMKeyText(k)]);
    }
}
// The windows a full desktop gave up for a new one (the oldest past the window limit: SMRoles.h) are minimized windows from then on, as Stage
// Manager's own strip holds them -- with the Mac Switcher on or off. Only the Mac Switcher marked them (DMMSWSMLeftOut, with its notice): with it off
// (and on iPadOS 18, where it is not offered) a left-out window stayed a plain stage of its own, the most recent one with a window not minimized,
// and the restore after a respring brought it back as "the desktop" (A12Z 18.5, 24 Oct: Settings left out by Tips came back, the four minimized
// windows did not). A Dock tap or a launch brings it back as a window, as any minimized one.
MSBD_STAGE_MODULE_SHARED void DMSMMarkLeftOut(NSArray<NSString *> *keys, NSString *how) {
    if (!keys.count) return;
    NSMutableArray *names = [NSMutableArray array];
    for (NSString *k in keys) { DMSMSetMinimized(k, YES); [names addObject:DMSMKeyText(k)]; }
    DM_FEATURE_MARK("sm-left-out-minimized");
    DMLog([NSString stringWithFormat:@"[sm] %@: %lu window(s) left out of the full desktop are minimized (%@)", how, (unsigned long)keys.count, [names componentsJoinedByString:@", "]]);
}
// The desktop: the most recent stage on the iPad that still has a window which is not minimized (logic test F2a: the most recent stage was a
// minimized window's hidden stage, and it came back with the app) -- and not an app in full screen sent to the background: a stage of full-screen
// windows only, not on screen, is passed over unless it holds what is asked for (SMHomeRule.h DMSMStageIsDesktop; 1.3.8 logic test H-3: after a
// Home from a lone full-screen Tips, the next app opened brought Tips back full screen behind it, and the respring restore brought it back by
// itself). onScreen: the stage on screen now (nil: none); asked: the windows being opened or asked for, by key (SMWindowKey.h: a window's own key,
// or an app key -- the app's windows). *windows: its windows that are not minimized (each window by its own key: one of two windows of an app
// minimized leaves the other on the desktop, M-2).
// Used by the launch join (DMSMJoinDesktop), SpringBoard's own stage requests (SMDesktop.h DMSMJoinStageAsked) and the restore (SMHome.h).
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsMainIdentity(id identity);
// A stage on another display (the TV) counts as its desktop only while one of its windows is on that display now: after a respring the TV is empty
// while its old stage is still on record, and a window joined to it never appeared (as DMSMAddToStage has it for a tap on the TV's Dock).
MSBD_STAGE_MODULE_SHARED BOOL DMSMStageShownOnDisplay(id al, id identity) {
    NSDictionary *map = DMSMStageItemsMap(al);
    for (id it in map) {
        UIView *card = DMSMCardFor(DMSMItemKey(it));
        if (card && [DMSMIdentityOfScreen(card.window.screen) isEqual:identity]) return YES;
    }
    return NO;
}
// identity: the display whose desktop it is (nil: the iPad's). 1.8.6: launches and SpringBoard's own stage requests on the TV join the TV's desktop as
// they join the iPad's (tv-parity-audit rows 24, 27); until then the TV was left out (R5) and every app opened there alone, at Stage Manager's size.
__attribute__((noinline)) MSBD_STAGE_MODULE_SHARED id DMSMDesktopFor(id onScreen, NSSet<NSString *> *asked, NSMutableDictionary **windows, id identity) {   // (noinline: test-crashstep)
    BOOL main = DMSMIsMainIdentity(identity);
    for (id al in DMSMRecentStages()) {
        id i = DMSMStageDisplayIdentity(al);
        if (main ? !DMSMIsMainIdentity(i) : ![i isEqual:identity]) continue;
        if (!main && !DMSMStageShownOnDisplay(al, identity)) continue;
        NSDictionary *all = DMSMStageItemsMap(al);
        NSMutableDictionary *shown = [NSMutableDictionary dictionary];
        BOOL window = NO, holds = NO;
        NSMutableArray<NSString *> *names = [NSMutableArray array];
        for (id it in all) {
            NSString *k = DMSMItemKey(it);
            if (DMSMIsMinimized(k)) continue;
            shown[it] = all[it];
            if (k) [names addObject:DMSMKeyText(k)];
            if (!DMSMAttrsFullScreen(all[it])) window = YES;
            if (k && DMSMKeysHold(asked, k)) holds = YES;   // (that window, or its app: SMWindowKey.h, Mac test test-smwindowkey)
        }
        if (!shown.count) continue;
        BOOL here = onScreen && (al == onScreen || [al isEqual:onScreen]);
        if (!DMSMStageIsDesktop(shown.count, window, here, holds)) {
            DMLog([NSString stringWithFormat:@"[smjoin] passed over as the desktop: an app in full screen sent to the background (%@)", [names componentsJoinedByString:@", "]]);
            continue;
        }
        if (windows) *windows = shown;
        return al;
    }
    if (windows) *windows = nil;
    return nil;
}
// The stage on screen before this transition (application mode), or nil (the Home Screen, the App Switcher, not readable).
MSBD_STAGE_MODULE_SHARED id DMSMStageShownBefore(id ctx) {
    long long env = 0; id stage = nil;
    if (!DMSMHomeStateOf(DMSMHomePrevState(ctx), &env, &stage) || env != 3) return nil;
    return stage;
}
// Minimize as on a Mac, and as on iPadOS 16 with this engine: the window shrinks into its app's Dock icon. Stage Manager's own Minimise sends the
// stage into the recent-stages strip, which the engine keeps hidden, and on iPadOS 17 the window was seen flying off the left edge into it, the
// windows left behind moving twice (frame-by-frame captures, 24 Oct). The window's picture (its title bar with it) is put where the window is, in
// the switcher window -- below the Dock -- and shrunk into the app's icon in the Dock (the Dock's middle when the app has no icon there), fading at
// the end; the window itself is kept out of sight until Stage Manager's own transition is over. Reduce Motion: a fade where it is.
// (on: that display's Dock only, each has one of its own)
static UIView *DMSMDockIconViewOn(NSString *bundle, UIScreen *on) {
    Class iv = objc_getClass("SBIconView");
    if (!iv || !bundle.length) return nil;
    for (UIWindow *w in DMAllWindows()) {
        if ((w.screen ?: [UIScreen mainScreen]) != on) continue;
        if (w.hidden || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            if ([v isKindOfClass:iv]) {
                NSString *b = nil; @try { b = [[v valueForKey:@"icon"] valueForKey:@"applicationBundleID"]; } @catch (id e) {}
                if ([b isEqual:bundle] && !v.hidden && v.alpha > 0.01) return v;
                continue;
            }
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return nil;
}
static UIView *DMSMDockIconViewFor(NSString *bundle) { return DMSMDockIconViewOn(bundle, [UIScreen mainScreen]); }   // (the iPad's own windows)
static UIView *DMSMDockViewOn(UIScreen *on) {   // (the Dock itself, when the app has no icon in it)
    for (UIWindow *w in DMAllWindows()) {
        if ((w.screen ?: [UIScreen mainScreen]) != on) continue;
        if (w.hidden || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.firstObject; [todo removeObjectAtIndex:0];
            if ([NSStringFromClass([v class]) isEqualToString:@"SBFloatingDockPlatterView"] && !v.hidden && v.bounds.size.width > 100.0) return v;
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return nil;
}
static UIView *DMSMDockViewForTarget(void) { return DMSMDockViewOn([UIScreen mainScreen]); }
// The topmost ancestor of a window card as big as the screen turned the interface's way (the Dock's own window lies that way): the space the
// minimize and restore pictures are drawn in. nil: none (another layout of the switcher).
static UIView *DMSMScreenRootOf(UIView *card) {
    if (!card.window) return nil;
    UIView *root = nil;
    CGSize sc = card.window.bounds.size;
    long o = DMRealInterfaceOrientation();
    CGSize want = (o == 3 || o == 4) ? CGSizeMake(MAX(sc.width, sc.height), MIN(sc.width, sc.height)) : CGSizeMake(MIN(sc.width, sc.height), MAX(sc.width, sc.height));
    if (card.window.screen && card.window.screen != [UIScreen mainScreen]) want = sc;   // (an external display never turns)
    for (UIView *x = card.superview; x; x = x.superview) if (fabs(x.bounds.size.width - want.width) < 1.0 && fabs(x.bounds.size.height - want.height) < 1.0) root = x;
    return root;
}
// A minimized window's picture (its card and title bar as they were), kept so the window grows back out of its Dock icon when it is opened
// again, as on a Mac and as the other engines' windows do (DMRestoreAnimate) -- Stage Manager's own restore was a cross-fade in place on 18.5,
// came from the hidden strip on 16. A few at most; dropped once used, or when the window does not show up in time. With it: the place it was
// minimized from (card and title bar, in the screen root's space), that screen root and the interface orientation then, so the grow back can
// start before Stage Manager's card is there (DMSMGrowFromDock).
// (1.8.7.5, audit L38 / O6 of 1.8.7.2: each is a window-sized picture pair held by the render server, 5-80 MB for eight. None is taken under Reduce
//  Motion, where the restore is Stage Manager's own appearance and DMSMGrowFromDock drops it unused; they are let go when the system warns of
//  memory pressure; a window's goes when its app is force quit (DMSMForgetApp) or the window is gone (DMSMMinimizedForgetClosed); a ninth window
//  pushes out the oldest picture -- it was whichever the dictionary listed first, a window minimized a moment ago as likely as any.)
// (1.9.4: none of an app locked or hidden with Face ID -- iPadOS asks before it shows the app, and the picture grew out of the Dock before that. Asked
//  here and once more before a kept one is drawn (DMSMGrowFromDockSince): the app may have been locked while its window was minimized.)
static char kSMMinPlaceKey, kSMMinCardKey, kSMMinRootKey, kSMMinOrientKey, kSMMinTakenKey, kSMMinBoxKey;
// The kept pictures let go under memory pressure (UIKit's memory warning, and the kernel's level through a dispatch memory-pressure source: warning
// or critical, as the Mac Switcher's own, MacSwitcher.h DMMSWWatchMemory): those windows come back with Stage Manager's own appearance. A picture
// growing out of the Dock right now is on screen, out of the store (DMSMGrowFromDock): it stays until its window takes over.
static void DMSMFreeMinPictures(NSString *why) {
    NSUInteger n = gSMMinPictures.count;
    if (!n) return;
    [gSMMinPictures removeAllObjects];
    DM_FEATURE_MARK("sm-min-pictures-memory-pressure");
    DMLog([NSString stringWithFormat:@"[smengine] %@: %lu minimized window picture(s) let go -- those windows come back with Stage Manager's own appearance", why, (unsigned long)n]);
}
static void DMSMWatchMemoryForPictures(void) {   // (once, with the first picture kept)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { DMSMFreeMinPictures(@"UIKit's memory warning"); }];
    static dispatch_source_t src;
    src = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0, DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL, dispatch_get_main_queue());
    if (!src) { DMLog(@"[smengine] no memory-pressure source here: minimized windows' pictures go at UIKit's memory warning only"); return; }
    dispatch_source_set_event_handler(src, ^{ unsigned long level = dispatch_source_get_data(src); DMSMFreeMinPictures((level & DISPATCH_MEMORYPRESSURE_CRITICAL) ? @"memory pressure (critical)" : @"memory pressure (warning)"); });
    dispatch_resume(src);
}
static void DMSMKeepMinPicture(NSString *key, UIView *card, UIView *bar, CGRect cardR, CGRect barR, CGRect full, UIView *root) {
    if (!key.length) return;
    if (!MSBDAppPictureAllowed(DMSMKeyBundle(key))) {
        [gSMMinPictures removeObjectForKey:key];
        DMLog(@"[smengine] minimize: no picture kept, the app is locked or hidden with Face ID or the list of those could not be read (Stage Manager's own appearance)");
        return;
    }
    if (MSBReduceMotion()) {   // (no grow under Reduce Motion: no picture taken, and an older one of this window goes -- it would be the wrong one)
        BOOL had = gSMMinPictures[key] != nil;
        [gSMMinPictures removeObjectForKey:key];
        DMLog([NSString stringWithFormat:@"[smengine] minimize %@: Reduce Motion -- no picture kept for the restore (Stage Manager's own appearance)%@", DMSMKeyText(key), had ? @", its older one dropped" : @""]);
        return;
    }
    UIView *pic = [card snapshotViewAfterScreenUpdates:NO], *barPic = bar ? [bar snapshotViewAfterScreenUpdates:NO] : nil;
    if (!pic) return;
    UIView *keep = [[UIView alloc] initWithFrame:CGRectMake(0, 0, full.size.width, full.size.height)];
    keep.userInteractionEnabled = NO;
    pic.frame = CGRectOffset(cardR, -full.origin.x, -full.origin.y);
    [keep addSubview:pic];
    if (barPic) { barPic.frame = CGRectOffset(barR, -full.origin.x, -full.origin.y); [keep addSubview:barPic]; }
    NSHashTable *rootBox = [NSHashTable weakObjectsHashTable];
    if (root) [rootBox addObject:root];
    objc_setAssociatedObject(keep, &kSMMinPlaceKey, [NSValue valueWithCGRect:full], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(keep, &kSMMinCardKey, [NSValue valueWithCGRect:cardR], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(keep, &kSMMinRootKey, rootBox, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(keep, &kSMMinOrientKey, @(DMRealInterfaceOrientation()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    static unsigned long long taken = 0;   // (the order the pictures were taken in: the oldest goes first)
    objc_setAssociatedObject(keep, &kSMMinTakenKey, @(++taken), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!gSMMinPictures) gSMMinPictures = [NSMutableDictionary dictionary];
    DMSMWatchMemoryForPictures();
    if (gSMMinPictures.count >= 8 && !gSMMinPictures[key]) {
        NSString *oldest = nil; unsigned long long oldestAt = 0;
        for (NSString *k in gSMMinPictures) {
            unsigned long long at = [objc_getAssociatedObject(gSMMinPictures[k], &kSMMinTakenKey) unsignedLongLongValue];
            if (!oldest || at < oldestAt) { oldest = k; oldestAt = at; }
        }
        if (oldest) [gSMMinPictures removeObjectForKey:oldest];
    }
    gSMMinPictures[key] = keep;
}
// The window, opened again: its kept picture grows out of its Dock icon (the Dock's middle when the app has none) from the moment the window is
// asked for, toward the place it was minimized from, while Stage Manager brings its card in; then the card takes over. It waited for the card
// before, and the grow began about 0.43 s after the tap (17.5.1, port agent, 25 Oct). Now it starts at once in the switcher's screen root the
// window was minimized in (when that is on screen, in the same orientation; else as soon as the card is there), turns toward the card's own place
// if Stage Manager puts the window elsewhere, and stays in place until the card's own appearance (its fade) is over -- the card's page and our
// title bar held out of sight meanwhile (not the card itself: Stage Manager animates the card's alpha, which showed it under the growing picture,
// two windows at once, A12Z 18.5). 0.36 s, the picture fading in over the first 40 % (DMRestoreAnimate's curve). Reduce Motion, no Dock, no
// picture, or no card within about 1.6 s: Stage Manager's own appearance.
static char kSMGrowToKey, kSMGrownKey, kSMHeldKey;
static char kSMInsideKey;
MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, UIView *> *gSMGrowing;   // (window key -> its picture while it grows and waits for the card)
// A card of a window whose picture is growing: its page and our title bar out of sight from its first layout on -- the card's own appearance
// (from the Home Screen, Stage Manager zooms it out of the icon) showed for a frame or two before the next look of DMSMGrowWatch (A12Z 18.5,
// 25 Oct). Called from the card's and its page's layout and when the card gets its name; nothing to do while no picture grows.
// (at once, whoever asks: the card is laid out inside Stage Manager's own animation, and a change made there runs with it -- the title bar, shown again
//  by the switcher's transition, faded for half a second above the picture that flew, 18.5, 25 Dec. The page's own animations are SpringBoard's: left)
static void DMSMOutOfSight(UIView *v, BOOL ours) {
    if (v.alpha > 0.0) [UIView performWithoutAnimation:^{ v.alpha = 0.0; }];
    if (ours) for (NSString *k in v.layer.animationKeys) if ([k hasPrefix:@"opacity"]) [v.layer removeAnimationForKey:k];
}
MSBD_STAGE_MODULE_SHARED void DMSMHoldGrowingCard(UIView *card) {
    if (!gSMGrowing.count || !card) return;
    NSString *key = DMSMCardKey(card);
    UIView *keep = key ? gSMGrowing[key] : nil;
    if (!keep) return;
    NSHashTable *held = objc_getAssociatedObject(keep, &kSMHeldKey);
    if (!keep.superview) { [gSMGrowing removeObjectForKey:key]; for (UIView *v in held.allObjects) v.alpha = 1.0; return; }   // (gone with its window: nothing held)
    UIView *page = (UIView *)DMSMPageViewOf(card), *bar = objc_getAssociatedObject(card, kSMBarKey);
    if (page && page.alpha > 0.0) { DMSMOutOfSight(page, NO); [held addObject:page]; }
    if (bar) { if (bar.alpha > 0.0) [held addObject:bar]; DMSMOutOfSight(bar, YES); }
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMViewShown(UIView *v) {   // (in a window, itself and every view above it neither hidden nor transparent)
    if (!v.window) return NO;
    for (UIView *x = v; x; x = x.superview) if (x.hidden || x.alpha < 0.01) return NO;
    return YES;
}
static CGRect DMSMRectInRoot(UIView *v, CGRect r, UIView *root) {   // (v's rect in root's space -- through the screen's when root is in another window)
    UIWindow *rw = [root isKindOfClass:[UIWindow class]] ? (UIWindow *)root : root.window;
    if (v.window == rw) return [v convertRect:r toView:root];
    id<UICoordinateSpace> space = (rw.screen ?: [UIScreen mainScreen]).coordinateSpace;
    return [root convertRect:[v convertRect:r toCoordinateSpace:space] fromCoordinateSpace:space];
}
static CGRect DMSMCardFullRect(UIView *card, UIView *root) {   // (the card and its title bar in root's space: where the card ends up)
    CGRect r = DMSMRectInRoot(card, card.bounds, root);
    UIView *bar = objc_getAssociatedObject(card, kSMBarKey);
    if (bar && !bar.hidden) r = CGRectUnion(r, DMSMRectInRoot(bar, bar.bounds, root));
    return r;
}
// Where the picture goes for the card shown now: the card's own place with the title bar the picture holds (as it was when minimized: above the
// card, the card's width) -- whether or not our bar is on the new card yet, so the picture does not shrink and grow again when the bar comes.
static CGRect DMSMGrowPlaceFor(UIView *keep, UIView *card, UIView *root) {
    CGRect now = DMSMRectInRoot(card, card.bounds, root);
    CGRect then = [objc_getAssociatedObject(keep, &kSMMinCardKey) CGRectValue], full = [objc_getAssociatedObject(keep, &kSMMinPlaceKey) CGRectValue];
    CGFloat above = MAX(0.0, CGRectGetMinY(then) - CGRectGetMinY(full)), below = MAX(0.0, CGRectGetMaxY(full) - CGRectGetMaxY(then));
    return CGRectMake(now.origin.x, now.origin.y - above, now.size.width, now.size.height + above + below);
}
static BOOL DMSMCardShownIn(UIView *card, UIView *root) {   // (the card Stage Manager shows for the window, on screen -- not the hidden strip's)
    if (!card || !root || !DMSMViewShown(card) || !DMSMScreenRootOf(card)) return NO;
    return CGRectIntersectsRect(DMSMCardFullRect(card, root), root.bounds);
}
static BOOL DMSMCardSettled(UIView *card) {   // (Stage Manager's own appearance of the card over: no fade toward opaque, no move left in flight)
    for (UIView *x = card; x && x != card.window; x = x.superview) {
        CALayer *p = x.layer.presentationLayer;
        if (p && p.opacity < 0.98 && x.layer.opacity >= 0.98) return NO;
    }
    CALayer *p = card.layer.presentationLayer;
    return !p || (fabs(p.position.x - card.layer.position.x) <= 1.0 && fabs(p.position.y - card.layer.position.y) <= 1.0);
}
// The kept picture in a window of another size than it was taken of (resized while it was minimized: a layout, a turn, Fit): the frame takes the new
// size, the picture fills it at ONE scale from its top left corner, where the lights are, and what is too much is cut off -- never squeezed (it was drawn
// with two scales, the last flight that did: FB06 part A).
static void DMSMPictureFills(UIView *keep, CGSize size) {
    CGSize now = keep.bounds.size, first = [objc_getAssociatedObject(keep, &kSMMinPlaceKey) CGRectValue].size;
    if (size.width < 1.0 || size.height < 1.0 || first.width < 1.0 || first.height < 1.0 || (fabs(size.width - now.width) <= 1.0 && fabs(size.height - now.height) <= 1.0)) return;
    UIView *inside = objc_getAssociatedObject(keep, &kSMInsideKey);
    if (!inside) {
        inside = [[UIView alloc] initWithFrame:CGRectMake(0, 0, first.width, first.height)];
        [UIView performWithoutAnimation:^{
            inside.layer.anchorPoint = CGPointZero; inside.layer.position = CGPointZero;
            for (UIView *v in [keep.subviews copy]) [inside addSubview:v];
            [keep addSubview:inside];
            keep.clipsToBounds = YES;
        }];
        objc_setAssociatedObject(keep, &kSMInsideKey, inside, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat s = MAX(size.width / first.width, size.height / first.height);
    keep.bounds = CGRectMake(0, 0, size.width, size.height);
    inside.transform = CGAffineTransformMakeScale(s, s);
}
static void DMSMGrowAnimate(UIView *keep, CGRect to, NSTimeInterval duration, BOOL first) {
    objc_setAssociatedObject(keep, &kSMGrowToKey, [NSValue valueWithCGRect:to], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(keep, &kSMGrownKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CGPoint c = CGPointMake(CGRectGetMidX(to), CGRectGetMidY(to));
    __weak UIView *wk = keep;
    void (^done)(BOOL) = ^(BOOL finished) { UIView *k = wk; if (finished && k) objc_setAssociatedObject(k, &kSMGrownKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); };
    if (first) {
        [UIView animateKeyframesWithDuration:duration delay:0 options:UIViewKeyframeAnimationOptionCalculationModeCubic animations:^{
            [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:1.0 animations:^{ keep.center = c; keep.transform = CGAffineTransformIdentity; }];
            [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:0.4 animations:^{ keep.alpha = 1.0; }];
        } completion:done];
    } else {   // (turned toward the card's own place, from wherever the picture is now)
        [UIView animateWithDuration:duration delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut animations:^{
            DMSMPictureFills(keep, to.size); keep.center = c; keep.transform = CGAffineTransformIdentity; keep.alpha = 1.0;
        } completion:done];
    }
}
// (every frame while the picture is up: the card's page and title bar held out of sight once the card is there, the picture turned to the card's
//  place, and the hand-over -- the picture gone, the card shown -- once both the grow and the card's own appearance are over)
static void DMSMGrowWatch(NSString *key, UIView *keep, UIView *root, CFTimeInterval started, CFTimeInterval cardSince) {
    NSHashTable *held = objc_getAssociatedObject(keep, &kSMHeldKey);
    if (!keep.superview) {   // (taken away with the view it was drawn in: the card is shown at once, never left out of sight)
        if (gSMGrowing[key] == keep) [gSMGrowing removeObjectForKey:key];
        for (UIView *v in held.allObjects) v.alpha = 1.0;
        return;
    }
    CFTimeInterval now = CACurrentMediaTime(), age = now - started;
    void (^handOver)(BOOL) = ^(BOOL fade) {
        if (gSMGrowing[key] == keep) [gSMGrowing removeObjectForKey:key];
        void (^gone)(void) = ^{ [keep removeFromSuperview]; for (UIView *v in held.allObjects) v.alpha = 1.0; };
        if (fade) [UIView animateWithDuration:0.15 animations:^{ keep.alpha = 0.0; } completion:^(BOOL f) { gone(); }];
        else gone();
    };
    UIView *card = DMSMCardFor(key);
    if (DMSMCardShownIn(card, root)) {
        UIView *page = (UIView *)DMSMPageViewOf(card) ?: card, *bar = objc_getAssociatedObject(card, kSMBarKey);
        DMSMOutOfSight(page, NO); [held addObject:page];
        if (bar) { DMSMOutOfSight(bar, YES); [held addObject:bar]; }
        if (cardSince <= 0.0) cardSince = now;
        CGRect want = DMSMGrowPlaceFor(keep, card, root), to = [objc_getAssociatedObject(keep, &kSMGrowToKey) CGRectValue];
        // (not in the middle of a Genie flight: the neck would slide off its icon; the picture turns there once it has landed, 587's reading)
        if (!MSBDGenieFlies(keep) && (fabs(want.origin.x - to.origin.x) > 2.0 || fabs(want.origin.y - to.origin.y) > 2.0 || fabs(want.size.width - to.size.width) > 2.0 || fabs(want.size.height - to.size.height) > 2.0)) {
            DMLog([NSString stringWithFormat:@"[smengine] restore %@: Stage Manager shows it at %@ (it grew toward %@): the picture turns there", DMSMKeyText(key), NSStringFromCGRect(want), NSStringFromCGRect(to)]);
            DMSMGrowAnimate(keep, want, MAX(0.14, 0.36 - age), NO);
        }
        BOOL grown = objc_getAssociatedObject(keep, &kSMGrownKey) != nil && !MSBDGenieFlies(keep);
        BOOL settled = DMSMCardSettled(card);
        if (grown && (settled || now - cardSince > 0.5)) {
            DMLog([NSString stringWithFormat:@"[smengine] restore %@: the window takes over from its picture %.2f s after the tap (card there after %.2f s%@)", DMSMKeyText(key), age, cardSince - started, settled ? @"" : @", its appearance still running"]);
            handOver(NO);
            return;
        }
    }
    if (age > 1.6) {
        DMLog([NSString stringWithFormat:@"[smengine] restore %@: no window card in time -- its picture fades, Stage Manager's own appearance", DMSMKeyText(key)]);
        handOver(YES);
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.016 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMGrowWatch(key, keep, root, started, cardSince); });
}
// The Dock's own window -- full screen the interface's way, on screen -- for a picture that has to start while the switcher window is out of sight
// (the Home Screen, no window open): at the bottom of that window, below the Dock, it is over everything a window can be under. nil: none.
static UIWindow *DMSMDockWindowForPictures(void) {
    long o = DMRealInterfaceOrientation();
    CGSize sc = [UIScreen mainScreen].bounds.size;
    CGSize want = (o == 3 || o == 4) ? CGSizeMake(MAX(sc.width, sc.height), MIN(sc.width, sc.height)) : CGSizeMake(MIN(sc.width, sc.height), MAX(sc.width, sc.height));
    for (UIWindow *w in DMAllWindows()) {
        if ((w.screen ?: [UIScreen mainScreen]) != [UIScreen mainScreen] || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        if (w.hidden || w.alpha < 0.01 || fabs(w.bounds.size.width - want.width) > 1.0 || fabs(w.bounds.size.height - want.height) > 1.0) continue;
        return w;
    }
    return nil;
}
// The window's place in the Dock of another display, in that display's points; CGRectNull: no Dock there.
static CGRect DMSMDockPlaceOn(NSString *bundle, UIScreen *on) {
    UIView *icon = DMSMDockIconViewOn(bundle, on), *dock = icon ? nil : DMSMDockViewOn(on);
    if (icon) return [icon convertRect:MSBDDockPictureRect(icon) toCoordinateSpace:on.coordinateSpace];
    if (!dock) return CGRectNull;
    CGRect d = [dock convertRect:dock.bounds toCoordinateSpace:on.coordinateSpace];
    return CGRectMake(CGRectGetMidX(d) - 34.0, CGRectGetMidY(d) - 34.0, 68.0, 68.0);
}
static int DMSMDockSideIn(UIView *root) { return root.window.screen && root.window.screen != [UIScreen mainScreen] ? MSBDDockBottom : DMDockSideNow(root.bounds.size); }
// The Genie Effect (MSBDGenie.h): the picture stands where the window goes and is bent out of its Dock place. NO: the Scale Effect.
__attribute__((noinline)) static BOOL DMSMGrowsAsGenie(UIView *keep, CGRect to, CGRect target, UIView *root) {
    CGPoint c = keep.center; CGAffineTransform t = keep.transform; __weak UIView *wk = keep;
    keep.transform = CGAffineTransformIdentity;
    keep.center = CGPointMake(CGRectGetMidX(to), CGRectGetMidY(to));
    BOOL goes = MSBDGenieOut(keep, target, DMSMDockSideIn(root), root, ^(BOOL f) { UIView *k = wk; if (k) objc_setAssociatedObject(k, &kSMGrownKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); });
    if (!goes) { keep.center = c; keep.transform = t; return NO; }
    keep.alpha = 1.0;
    objc_setAssociatedObject(keep, &kSMGrowToKey, [NSValue valueWithCGRect:to], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return YES;
}
static void DMSMGrowFromDockSince(NSString *key, int tries, CFTimeInterval askedAt) {
    UIView *keep = gSMMinPictures[key];
    if (!keep || !DMSMEngine() || MSBReduceMotion() || !MSBDAppPictureAllowed(DMSMKeyBundle(key))) { [gSMMinPictures removeObjectForKey:key]; return; }   // (locked since it was minimized: iPadOS's own question first)
    // (where to draw, at once: the screen root the window was minimized in, while it is on screen in the same orientation; the card's own screen
    //  root if Stage Manager shows it already; else -- the Home Screen with no window open, the switcher window out of sight -- the bottom of the
    //  Dock's own window. A turned iPad: only once the card is there, the place it was minimized from being the other way round.)
    NSHashTable *rootBox = objc_getAssociatedObject(keep, &kSMMinRootKey);
    NSNumber *orient = objc_getAssociatedObject(keep, &kSMMinOrientKey);
    UIView *saved = rootBox.anyObject, *card = DMSMCardFor(key), *root = nil;
    BOOL sameWay = orient && orient.longValue == DMRealInterfaceOrientation(), inDock = NO;
    if (saved && sameWay && DMSMViewShown(saved)) root = saved;
    else if (card && DMSMViewShown(card)) { root = DMSMScreenRootOf(card); if (root && !DMSMCardShownIn(card, root)) root = nil; }
    UIScreen *on = saved.window.screen ?: card.window.screen;   // (nil: the iPad's; another display's windows come out of that display's Dock)
    BOOL elsewhere = on && on != [UIScreen mainScreen];
    if (!root && sameWay && !elsewhere) { root = DMSMDockWindowForPictures(); inDock = root != nil; }
    if (!root) {
        if (tries < 75) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.016 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMGrowFromDockSince(key, tries + 1, askedAt); });
        else { [gSMMinPictures removeObjectForKey:key]; DMLog([NSString stringWithFormat:@"[smengine] restore %@: no window card in time -- Stage Manager's own appearance", DMSMKeyText(key)]); }
        return;
    }
    [gSMMinPictures removeObjectForKey:key];
    NSString *what = nil;
    CGRect target = elsewhere ? DMSMDockPlaceOn(DMSMKeyBundle(key), on) : DMDockTargetFor(DMSMKeyBundle(key), &what);   // (screen coordinates, as root's)
    if (CGRectIsNull(target)) return;
    UIView *goingIn = [objc_getAssociatedObject(keep, &kSMMinBoxKey) anyObject];
    if (goingIn.superview) { MSBDGenieCut(goingIn); [goingIn removeFromSuperview]; }   // (asked back while its picture was on its way into the Dock: one picture of it, not two that cross)
    BOOL cardThere = DMSMCardShownIn(card, root);
    CGRect to = cardThere ? DMSMGrowPlaceFor(keep, card, root) : [objc_getAssociatedObject(keep, &kSMMinPlaceKey) CGRectValue];   // (the card's place, or where it was minimized from)
    keep.transform = CGAffineTransformIdentity;
    keep.bounds = CGRectMake(0, 0, keep.bounds.size.width, keep.bounds.size.height);
    DMSMPictureFills(keep, to.size);
    CGFloat from = MIN(target.size.width / MAX(keep.bounds.size.width, 1.0), target.size.height / MAX(keep.bounds.size.height, 1.0));
    keep.center = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
    keep.transform = CGAffineTransformMakeScale(from, from);
    keep.alpha = 0.0;
    objc_setAssociatedObject(keep, &kSMHeldKey, [NSHashTable weakObjectsHashTable], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!gSMGrowing) gSMGrowing = [NSMutableDictionary dictionary];
    gSMGrowing[key] = keep;
    if (inDock) [root insertSubview:keep atIndex:0];   // (below everything of the Dock's)
    else [root addSubview:keep];   // (over the stage, below the Dock: the restored window comes in front)
    DM_FEATURE_MARK("sm-restore-from-dock");
    DMLog([NSString stringWithFormat:@"[smengine] restore %@: grows out of %@ %@ toward %@ (%@), %.2f s after it was asked for%@", DMSMKeyText(key), what ?: @"the Dock", NSStringFromCGRect(target),
                                     NSStringFromCGRect(to), cardThere ? @"its card's place" : @"where it was minimized from", CACurrentMediaTime() - askedAt, inDock ? @" (drawn under the Dock in its window: no switcher window on screen)" : @""]);
    if (!DMSMGrowsAsGenie(keep, to, target, root)) DMSMGrowAnimate(keep, to, 0.36, YES);
    DMSMGrowWatch(key, keep, root, askedAt, 0.0);
}
static void DMSMGrowFromDock(NSString *key, int tries) { DMSMGrowFromDockSince(key, tries, CACurrentMediaTime()); }
// The same at the icon tap, before Stage Manager's request for the window (DMSMAddToStage), and on screen at once: the picture added in the tap's
// own transaction showed only about 0.2 s later -- that transaction is committed with Stage Manager's transition, which waits for the app (A12Z
// 18.5, 25 Oct: added 0.16 s after the tap, first seen 0.36 s after it). Flushed right away, the picture grows on its own while Stage Manager
// works; what else the tap changed so far (the icon's highlight) only goes on screen a moment sooner.
MSBD_STAGE_MODULE_SHARED void DMSMGrowFromDockAtTap(NSString *key) {
    UIView *keep = key.length ? gSMMinPictures[key] : nil;
    if (!keep || !DMSMIsMinimized(key)) return;
    DMSMGrowFromDock(key, 0);
    if (keep.superview) [CATransaction flush];
}
// (a tap on the Home Screen, which SpringBoard's own launch then opens: the app's minimized window with a picture, when it has exactly one --
//  with two, which one comes is SpringBoard's choice, and each grows once its card is there)
MSBD_STAGE_MODULE_SHARED void DMSMGrowFromDockAtTapForApp(NSString *bundle) {
    NSString *only = nil;
    for (NSString *k in gSMMinPictures.allKeys) {
        if (![DMSMKeyBundle(k) isEqualToString:bundle] || !DMSMIsMinimized(k)) continue;
        if (only) return;
        only = k;
    }
    if (only) DMSMGrowFromDockAtTap(only);
}
// The picture of the window shrinks into its Dock icon over the whole stage, below the Dock (the switcher window's screen root), as a Mac's genie
// passes over the other windows. The window itself is not raised: a tap on our lights does not bring it forward (DMSMTapForwardBegin), and its card
// stays where it is in Stage Manager's order, out of sight until Stage Manager's own transition is over. (A window behind another first had its
// picture right above its own card, under the front window's: it slid behind the front window and was gone before it reached the Dock -- 17.5.1,
// port agent, 25 Oct.)
// A window minimized again while it still grows out of its Dock icon (the menu bar's lights, the Window menu or the shortcut: its own yellow light
// is hidden then): its page and title bar were held out of sight for the grow (DMSMGrowWatch, DMSMHoldGrowingCard), so the picture taken below --
// the one that flies into the Dock and the one kept for the next restore -- was empty, without its title bar, and the growing picture stayed over
// the stage until its watch gave up (about 0.8 s). That grow ends first, at once, as its own hand-over without the fade: its picture taken away,
// the views it held shown, its entry gone (DMSMGrowWatch finds its picture out of the view tree and stops); pushed to the screen before the
// picture is taken, which shows what is on screen (1.8.7.5, audit L39 of 1.8.7.2). The same when it is the desktop's last window, whose minimize
// is the Home Screen with no picture of ours (DMSMWindowActionAs): the grow's picture stayed over the Home Screen and the card left empty, its
// page and title bar still held out of sight (review of audit track f, finding 2).
static void DMSMEndGrowNow(NSString *key) {
    UIView *keep = key.length ? gSMGrowing[key] : nil;
    if (!keep) return;
    [gSMGrowing removeObjectForKey:key];
    NSHashTable *held = objc_getAssociatedObject(keep, &kSMHeldKey);
    MSBDGenieCut(keep);
    [keep removeFromSuperview];
    for (UIView *v in held.allObjects) v.alpha = 1.0;
    [CATransaction flush];
    DM_FEATURE_MARK("sm-minimize-during-restore");
    DMLog([NSString stringWithFormat:@"[smengine] minimize %@ during its restore: the grow ends first (its picture gone, the window shown)", DMSMKeyText(key)]);
}
static void DMSMFlyToDock(NSString *key) {
    DMSMEndGrowNow(key);
    UIView *card = DMSMCardFor(key);
    if (!card.window || card.hidden) return;
    UIView *root = DMSMScreenRootOf(card);   // (the topmost ancestor as big as the screen: interface orientation, as the Dock's own window lies)
    if (!root) { DMLog([NSString stringWithFormat:@"[smengine] minimize %@: no screen-sized view to draw in -- Stage Manager's own picture", DMSMKeyText(key)]); return; }
    UIView *bar = objc_getAssociatedObject(card, kSMBarKey);
    BOOL withBar = bar && !bar.hidden && bar.alpha > 0.01;
    CGRect cardR = [card convertRect:card.bounds toView:root], full = cardR, barR = withBar ? [bar convertRect:bar.bounds toView:root] : CGRectZero;
    if (withBar) full = CGRectUnion(full, barR);
    UIView *cardPic = [card snapshotViewAfterScreenUpdates:NO], *barPic = withBar ? [bar snapshotViewAfterScreenUpdates:NO] : nil;
    if (!cardPic) return;
    DMSMKeepMinPicture(key, card, withBar ? bar : nil, cardR, barR, full, root);   // (for the grow back, DMSMGrowFromDock)
    UIView *box = [[UIView alloc] initWithFrame:full];
    box.userInteractionEnabled = NO;
    cardPic.frame = CGRectOffset(cardR, -full.origin.x, -full.origin.y);
    [box addSubview:cardPic];
    if (barPic) { barPic.frame = CGRectOffset(barR, -full.origin.x, -full.origin.y); [box addSubview:barPic]; }
    [root addSubview:box];
    if (gSMMinPictures[key]) { NSHashTable *way = [NSHashTable weakObjectsHashTable]; [way addObject:box]; objc_setAssociatedObject(gSMMinPictures[key], &kSMMinBoxKey, way, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }   // (brought back while it still goes in: this one ends there)
    CGFloat cardAlpha = card.alpha;
    card.alpha = 0.0;   // (out of sight while Stage Manager's own transition runs; given back once it is over)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (card.alpha < 0.01) card.alpha = cardAlpha > 0.01 ? cardAlpha : 1.0; });
    NSString *bundle = DMSMKeyBundle(key);
    UIScreen *on = card.window.screen ?: [UIScreen mainScreen];   // (its own display's Dock)
    UIView *icon = DMSMDockIconViewOn(bundle, on), *dock = icon ? nil : DMSMDockViewOn(on);
    CGRect target = CGRectNull;   // (Dock window coordinates are the screen's, as root's)
    if (icon) target = [icon convertRect:MSBDDockPictureRect(icon) toView:nil];
    else if (dock) { CGRect d = [dock convertRect:dock.bounds toView:nil]; target = CGRectMake(CGRectGetMidX(d) - 34.0, CGRectGetMidY(d) - 34.0, 68.0, 68.0); }
    DM_FEATURE_MARK("sm-minimize-to-dock");
    DMLog([NSString stringWithFormat:@"[smengine] minimize %@: its picture shrinks into %@ %@, over the stage", DMSMKeyText(key), icon ? @"its Dock icon" : (dock ? @"the Dock" : @"place (no Dock found)"), CGRectIsNull(target) ? @"" : NSStringFromCGRect(target)]);
    if (MSBReduceMotion() || CGRectIsNull(target)) {
        [UIView animateWithDuration:0.25 animations:^{ box.alpha = 0.0; } completion:^(BOOL f) { [box removeFromSuperview]; }];
        return;
    }
    if (MSBDGenieIn(box, target, DMSMDockSideIn(root), root, ^(BOOL f) { [box removeFromSuperview]; })) return;   // (the Genie Effect: MSBDGenie.h)
    CGFloat scale = MIN(target.size.width / MAX(full.size.width, 1.0), target.size.height / MAX(full.size.height, 1.0));
    CGPoint to = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
    [UIView animateKeyframesWithDuration:0.36 delay:0 options:UIViewKeyframeAnimationOptionCalculationModeCubic animations:^{
        [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:1.0 animations:^{
            box.center = to;
            box.transform = CGAffineTransformMakeScale(scale, scale);
        }];
        [UIView addKeyframeWithRelativeStartTime:0.6 relativeDuration:0.4 animations:^{ box.alpha = 0.0; }];
    } completion:^(BOOL f) { [box removeFromSuperview]; }];
}
// The desktop's last window goes Home (DMSMWindowActionAs), and iPadOS shrinks it into its icon with a zoom of its own. Where the Genie goes it is drawn
// into the Dock here: its picture under the Dock in the Dock's own window (the switcher's goes out of sight with the Home Screen), the card itself out of
// sight, and the Home Screen is asked for without that zoom (YES: gSMHomeQuiet). A picture is kept for the way back as for any other window. Anything
// missing, that switch of iPadOS's too: NO, iPadOS's own zoom, nothing changed. (Debug /tmp/msb-geniehome-zoom: the zoom beside it, as before.)
__attribute__((noinline)) static BOOL DMSMFlyHomeAsGenie(NSString *key) {
    UIView *card = MSBDGenieReady() && DMSMHomeCanBeQuiet() ? DMSMCardFor(key) : nil, *root = card && !card.hidden ? DMSMScreenRootOf(card) : nil;
    UIWindow *under = root && (!card.window.screen || card.window.screen == [UIScreen mainScreen]) ? DMSMDockWindowForPictures() : nil;
    NSString *what = nil;
    CGRect target = under ? DMDockTargetFor(DMSMKeyBundle(key), &what) : CGRectNull;
    if (CGRectIsNull(target)) return NO;
    UIView *bar = objc_getAssociatedObject(card, kSMBarKey);
    BOOL withBar = bar && !bar.hidden && bar.alpha > 0.01;
    CGRect cardR = [card convertRect:card.bounds toView:root], barR = withBar ? [bar convertRect:bar.bounds toView:root] : CGRectZero, full = withBar ? CGRectUnion(cardR, barR) : cardR;
    UIView *cardPic = [card snapshotViewAfterScreenUpdates:NO], *barPic = withBar ? [bar snapshotViewAfterScreenUpdates:NO] : nil;
    if (!cardPic) return NO;
    UIView *box = [[UIView alloc] initWithFrame:full];
    box.userInteractionEnabled = NO;
    cardPic.frame = CGRectOffset(cardR, -full.origin.x, -full.origin.y);
    [box addSubview:cardPic];
    if (barPic) { barPic.frame = CGRectOffset(barR, -full.origin.x, -full.origin.y); [box addSubview:barPic]; }
    [under insertSubview:box atIndex:0];
    if (!MSBDGenieIn(box, target, DMSMDockSideIn(root), under, ^(BOOL f) { [box removeFromSuperview]; })) { [box removeFromSuperview]; return NO; }
    DMSMKeepMinPicture(key, card, withBar ? bar : nil, cardR, barR, full, root);
    if (gSMMinPictures[key]) { NSHashTable *way = [NSHashTable weakObjectsHashTable]; [way addObject:box]; objc_setAssociatedObject(gSMMinPictures[key], &kSMMinBoxKey, way, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }   // (as DMSMFlyToDock's)
    CGFloat cardAlpha = card.alpha, barAlpha = bar.alpha;
    card.alpha = 0.0; if (withBar) bar.alpha = 0.0;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (card.alpha < 0.01) card.alpha = cardAlpha > 0.01 ? cardAlpha : 1.0; if (withBar && bar.alpha < 0.01) bar.alpha = barAlpha; });
    [CATransaction flush];   // (on screen before the Home's own transition is)
    DM_FEATURE_MARK("sm-genie-home");
    DMLog([NSString stringWithFormat:@"[smengine] minimize %@: the desktop's last window, into %@ as a Genie while the Home Screen comes", DMSMKeyText(key), what ?: @"the Dock"]);
    return !DMTestFlag("/tmp/msb-geniehome-zoom");
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMWindowActionAs(NSString *key, NSString *name, BOOL users);
MSBD_STAGE_MODULE_SHARED BOOL DMSMWindowAction(NSString *key, NSString *name) { return DMSMWindowActionAs(key, name, YES); }   // (the user's: lights, menus, Force Quit)
// B86: the TV desktop's last window taken out of Stage Manager's model (below) left iPadOS's layout state for the TV naming that stage until its next
// transition: over a full-screen window the TV kept only its wallpaper, no menu bar and no Dock, until an app opened there, and over a window the TV's
// bar went on naming the quit app (iPadOS 18.5, B69). So the TV goes to its own empty desktop FIRST -- the transition the Mac Switcher asks for an
// empty desktop of the TV (DMMSWSMRequestEmpty: every window role emptied, environment 1: its wallpaper, bar and Dock), asked while the window's stage
// is still Stage Manager's and on screen there -- and the stage is taken out once that transition is over (SMAfterHome.h DMSMAfterTVEmpty), as the
// iPad's last window goes Home first. The first version took the stage out first and asked after: SpringBoard then began the TV's transition from a
// state naming a stage no longer in its switcher's model and raised inside it ("Trying to add an icon overlay but the item container for this app
// layout doesn't exist"); the transition it had begun never finished, and every app launch anywhere waited behind it until a SpringBoard restart
// (iPadOS 18.5, twice). NO: nothing was asked and nothing is pending (the request refused, or the per-display bar's piece off: its functions read the
// TV's state; a piece that is off stays off for every caller) -- the caller's 1.8.6 close.
__attribute__((noinline)) static void DMSMTVTakeOut(id identity, id item, NSString *wk, BOOL ended);
__attribute__((noinline)) static BOOL DMSMTVEmptyFirst(id identity, id item, NSString *wk) {
    if (DMBarFrontSkipped()) return NO;
    BOOL asked = DMMSWSMRequestEmpty(identity, [NSString stringWithFormat:@"%@: the TV desktop's last window closes", DMSMKeyText(wk)]);
    if (!asked && !gMSWSMEmptyTaken) return NO;
    DM_FEATURE_MARK("sm-tv-close-last-empty");
    DMLog([NSString stringWithFormat:@"[smengine] %@: the TV desktop's last window closes -- the TV's empty desktop first (%@), its stage taken out after", DMSMKeyText(wk), asked ? @"asked" : @"taken, still to come"]);
    DMSnapForgetSMFront();
    NSString *k = [wk copy];
    CFTimeInterval at = CACurrentMediaTime();
    DMSMAfterTVEmpty([NSString stringWithFormat:@"%@'s removal from the TV", DMSMKeyText(k)], identity, item, ^(BOOL ended) { if (!MSBDWin_DMQuitReopenedSince(DMSMKeyBundle(k), at)) DMSMTVTakeOut(identity, item, k, ended); });
    return YES;
}
// The TV desktop's last window, once the TV's empty desktop came (ended) or no end was seen in time: its stage taken out of the model the way the App
// Switcher closes one window (-[SBMainSwitcherControllerCoordinator deleteAppLayoutForDisplayItem:]), on a stage no longer shown there. A window the
// user opened there again meanwhile is left open; one whose stage holds another window now, or that is gone already (its app's quit took it), too;
// and a stage still on screen, the TV's or the iPad's, is never taken out (review 1.8.8.2: SMAfterHome.h DMSMTVStageStillShown).
__attribute__((noinline)) static void DMSMTVTakeOut(id identity, id item, NSString *wk, BOOL ended) {
    DMSMSetMinimized(wk, NO);
    id st = nil;
    for (id al in DMSMRecentStages()) if (DMSMStageItemsMap(al)[item]) { st = al; break; }
    BOOL shown = st && DMSMTVStageStillShown(identity, item);   // (SMAfterHome.h: on screen, the TV's or the iPad's -- never taken out then)
    if (!st || shown || [DMSMStageItemsMap(st) count] != 1) {
        DMLog([NSString stringWithFormat:@"[smengine] %@: left in the model (%@)", DMSMKeyText(wk), !st ? @"no stage holds it any more" : (shown ? (ended ? @"on screen there again: opened again" : @"still on screen") : @"its stage holds other windows now")]);
        DMSnapForgetSMFront();
        return;
    }
    id coord = DMSMCoordinator();
    SEL del = NSSelectorFromString(@"deleteAppLayoutForDisplayItem:");
    BOOL done = NO;
    if ([coord respondsToSelector:del] && DMSMSigOK(coord, del, DMSMExpect(@encode(BOOL), @encode(id), NULL), "deleteAppLayoutForDisplayItem:")) {
        @try { done = ((BOOL (*)(id, SEL, id))objc_msgSend)(coord, del, item); } @catch (NSException *x) { DMSMAPIFail(@"deleteAppLayoutForDisplayItem:", x.reason ?: @"exception"); }
    }
    if (done) DM_FEATURE_MARK("sm-tv-close-last-window");
    DMLog([NSString stringWithFormat:@"[smengine] %@: the TV desktop's last window %@%@", DMSMKeyText(wk), done ? @"taken out" : @"NOT taken out", ended ? @" (the TV at its empty desktop)" : @" (off screen, the TV's end not seen)"]);
    DMSnapForgetSMFront();
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMWindowActionAs(NSString *key, NSString *name, BOOL users) {
    // (Stage Manager's own window actions take the window out of its stage, or move it: on a stage a switcher gesture holds, once its transition
    //  is over -- SMGestureHold.h; e.g. the full-screen window a gesture's join sends away 0.35 s later, DMSMDismissOtherFullScreen. The user's own
    //  action is never dropped and is one action however often it is asked for meanwhile -- DMSMAfterGestureUsers, logic test L3 / code review
    //  CR3 --; the engine's own goes the usual way)
    NSString *what = [NSString stringWithFormat:@"%@ on %@", name, DMSMKeyText(key)];
    if (DMSMGestureHoldsStage(DMSMStageOf(key))) {
        NSString *k = [key copy], *n = [name copy];
        if (users) DMSMAfterGestureUsers(what, ^{ DMSMWindowActionAs(k, n, YES); });
        else DMSMAfterGesture(what, ^{ DMSMWindowActionAs(k, n, NO); });
        return YES;
    }
    BOOL close = [name isEqualToString:@"close"], minimize = [name isEqualToString:@"removeFromSet"];
    // (the window itself: a key that names the app -- the menu bar's lights, the Window menu, force quit -- means the app's newest window; all
    //  below acts on that one window and its own controller, never on whichever window of the app came first, M-2)
    id own = DMSMStageOf(key);
    id ownItem = DMSMItemFor(own, key, nil);
    NSString *wk = ownItem ? DMSMItemKey(ownItem) : key;
    if (!(close || minimize)) own = nil;
    BOOL last = own && ownItem && [DMSMStageItemsMap(own) count] == 1 && own == DMSMIPadStageShown();
    // (the desktop's last window goes Home (below), and a real Home waits for a running switcher gesture's end (SMHome.h DMSMGoHomeForReal): the
    //  whole action waits with it, so its close still comes after the Home Screen is up)
    if (last && DMSMGestureLive()) {
        NSString *k = [key copy], *n = [name copy];
        DMLog([NSString stringWithFormat:@"[smengine] %@: the desktop's last window -- with its Home after the switcher gesture", what]);
        if (users) DMSMAfterGestureUsers(what, ^{ DMSMWindowActionAs(k, n, YES); });   // (the same "what" as above: one action -- CR3)
        else DMSMAfterGesture(what, ^{ DMSMWindowActionAs(k, n, NO); });
        return YES;
    }
    // (a strip a swipe brought out goes first, as a touch in the app would end it: SpringBoard can't lay out a closing window under it. While Stage
    //  Manager still presents it, the action waits for it to go: DMSMStripHoldsBack. Not while a switcher gesture holds the stage: an app's touch
    //  can't come then either, and the action asked again after the gesture ends it then, review 1.8.4.4 L1)
    NSString *sk = [key copy], *sn = [name copy];
    if (DMSMStripHoldsBack(what, ^{ DMSMWindowActionAs(sk, sn, users); })) return YES;
    id vc = DMSMTopAffordanceFor(wk);
    id action = vc ? DMCall(vc, [name stringByAppendingString:@"Action"]) : nil;
    DMLog([NSString stringWithFormat:@"[smengine] %@ on %@: %@%@", name, DMSMKeyText(wk), [action isKindOfClass:[UIAction class]] ? [(UIAction *)action title] : @"not available", last ? @" (the desktop's last window)" : @""]);
    // The desktop's last window: the Home Screen FIRST, as on a Mac. Closing or minimizing it while it was shown made Stage Manager bring up an
    // older hidden stage (a minimized window, a full-screen app sent away), which we then joined and sent home 0.35 s later -- a visible flash,
    // and the closed window stayed a hidden one (logic test SM-7 / F2b). Minimizing the last window IS going Home (its stage stays, hidden); a
    // close runs once the Home Screen is up, on a stage no longer shown, so Stage Manager has nothing to bring up.
    if (last && minimize) {
        DMSMEndGrowNow(wk);   // (minimized during its restore: the grow ends first, as in DMSMFlyToDock -- the Home's own animation takes the window as it is shown)
        DMSMSetMinimized(wk, YES);
        DMLog([NSString stringWithFormat:@"[smengine] %@: the desktop's last window minimized -- the Home Screen", DMSMKeyText(wk)]);
        gSMHomeQuiet = DMSMFlyHomeAsGenie(wk);
        DMSMGoHomeForReal(@"the desktop's last window minimized");   // (a real Home: the Home rule keeps windows on screen, this one goes -- SMHome.h)
        gSMHomeQuiet = NO;
        return YES;
    }
    // The TV desktop's last window (1.8.6): closed by taking its stage out the way the App Switcher closes one window (-[SBMainSwitcherController
    // Coordinator deleteAppLayoutForDisplayItem:]), which leaves the TV's desktop empty -- its wallpaper, our bar and Dock -- as the iPad's Home
    // Screen first leaves the iPad. The window's own Close did nothing there (A12Z 18.5, 4K TV: Clock stayed), and a Close that took brought Stage
    // Manager's previous TV stage forward (an old hidden window). The TV has no Home of its own to go to first: a transition on the TV's display
    // naming the Home Screen's or the empty workspace's entity changed nothing on it (tvhome trigger, 10 Nov). Not taken: the window's Close as before.
    // (1.8.8.2, B86: the Mac Switcher's request for an empty desktop of the TV does take it there -- environment 1, its wallpaper, bar and Dock: the TV's
    //  empty desktop first, the stage taken out once it is there, DMSMTVEmptyFirst above; not asked: taken out at once, as 1.8.6)
    id ownIdentity = own ? DMSMStageDisplayIdentity(own) : nil;
    if (close && ownItem && !DMSMIsMainIdentity(ownIdentity) && [DMSMStageItemsMap(own) count] == 1 && DMSMStageShownOnDisplay(own, ownIdentity)) {
        if (DMSMTVEmptyFirst(ownIdentity, ownItem, wk)) return YES;
        id coord = DMSMCoordinator();
        SEL del = NSSelectorFromString(@"deleteAppLayoutForDisplayItem:");
        BOOL done = NO;
        if ([coord respondsToSelector:del] && DMSMSigOK(coord, del, DMSMExpect(@encode(BOOL), @encode(id), NULL), "deleteAppLayoutForDisplayItem:")) {
            @try { done = ((BOOL (*)(id, SEL, id))objc_msgSend)(coord, del, ownItem); } @catch (NSException *x) { DMSMAPIFail(@"deleteAppLayoutForDisplayItem:", x.reason ?: @"exception"); }
        }
        DMLog([NSString stringWithFormat:@"[smengine] %@: the TV desktop's last window %@", DMSMKeyText(wk), done ? @"taken out (the TV's desktop left empty)" : @"NOT taken out: its own Close"]);
        if (done) { DM_FEATURE_MARK("sm-tv-close-last-window"); DMSMSetMinimized(wk, NO); return YES; }
    }
    if (![action isKindOfClass:[UIAction class]]) return NO;
    // (one of several windows on another display: SpringBoard's own record of that display must have them all before it takes this one out, B1)
    if (ownIdentity && !DMSMIsMainIdentity(ownIdentity) && DMSMTVRecordFirst(own, ownItem, wk, name, users)) return YES;
    if (last && close) {
        // (the window being closed -- its display item, the only one in its stage: later exactly that window is taken out, never every stage of
        //  its app. -_deleteAppLayoutsMatchingBundleIdentifier: deleted each layout holding ANY window of the app and quit every app in them: an app
        //  with a second window on the desktop (Safari, a new window from App Exposé) took the whole desktop with it -- 1.3.6 logic test H-1)
        id closing = ownItem;   // (this very window: the stage's only one)
        DMLog([NSString stringWithFormat:@"[smengine] %@: the desktop's last window closes -- the Home Screen first", DMSMKeyText(wk)]);
        DMSMGoHomeForReal(@"the desktop's last window closes");   // (a real Home: the Home rule keeps windows on screen, this one goes -- SMHome.h)
        // (taken out once that Home transition is over: its end puts the stage it left back into the App Switcher -- a removal before it left a
        //  black card of the quit app there, 1.5.2; SMAfterHome.h)
        NSString *removal = [NSString stringWithFormat:@"%@'s removal", DMSMKeyText(wk)];
        CFTimeInterval at = CACurrentMediaTime();
        void (^takeOut)(BOOL) = ^(BOOL homeEnded) {   // (homeEnded: it runs because the Home transition was seen to end, DMSMAfterHomeEnded)
            if (MSBDWin_DMQuitReopenedSince(DMSMKeyBundle(wk), at)) return;
            DMSMSetMinimized(wk, NO);
            // (a window's own Close does nothing once its stage is no longer shown -- tested 07:10: the stage stayed and came back with the next
            // app. Its stage holds only this window: that stage is taken out the way the App Switcher closes one window -- SpringBoard's
            // -[SBMainSwitcherControllerCoordinator deleteAppLayoutForDisplayItem:] for this window's display item: its stage removed, its scene
            // destroyed; the app's other windows and stages stay)
            id st = nil; NSDictionary *m = nil;
            if (closing) for (id al in DMSMRecentStages()) { NSDictionary *mm = DMSMStageItemsMap(al); if (mm[closing]) { st = al; m = mm; break; } }
            // (on screen now: after the Home transition was seen to end, the user opened the app again -- left open, never closed or quit behind
            //  their back; with no end of a Home seen, the Home never came -- its own Close, which works on a window that is shown)
            BOOL shown = st && [DMSMIPadStageShown() isEqual:st];
            if (shown && homeEnded) {
                DMLog([NSString stringWithFormat:@"[smengine] %@ is on screen again (opened again after the Home Screen): left open", DMSMKeyText(wk)]);
                return;
            }
            id coord = DMSMCoordinator();
            SEL del = NSSelectorFromString(@"deleteAppLayoutForDisplayItem:");
            BOOL can = st && m.count == 1 && !shown && [coord respondsToSelector:del] && DMSMSigOK(coord, del, DMSMExpect(@encode(BOOL), @encode(id), NULL), "deleteAppLayoutForDisplayItem:");
            BOOL done = NO;
            if (can) { @try { done = ((BOOL (*)(id, SEL, id))objc_msgSend)(coord, del, closing); } @catch (NSException *x) { DMSMAPIFail(@"deleteAppLayoutForDisplayItem:", x.reason ?: @"exception"); } }
            if (done) {
                DM_FEATURE_MARK("sm-close-one-window");
                DMLog([NSString stringWithFormat:@"[smengine] %@ closed from the Home Screen (its own stage taken out, the app's other windows stay)", DMSMKeyText(wk)]);
            } else {
                DMSMRunAction(action, vc);
                DMLog([NSString stringWithFormat:@"[smengine] %@ closed from the Home Screen (its own Close%@)", DMSMKeyText(wk), can ? @"; SpringBoard took nothing out" : (shown ? @"; it is on screen again" : (st ? @"; its stage holds other windows now" : @"; its stage is not in the switcher"))]);
            }
        };
        // (a strip swiped out since the light was pressed, during the Home transition, goes before the window is taken out, and the removal waits
        //  while Stage Manager still presents it, as the action itself did: review 1.8.4.4 L2)
        DMSMAfterOurHome(removal, closing, ^{
            BOOL ended = DMSMAfterHomeEnded();
            if (!DMSMStripHoldsBack(removal, ^{ takeOut(ended); })) takeOut(ended);
        });
        return YES;
    }
    DMSMSetMinimized(wk, minimize);
    if (minimize) DMSMNoteRemoving(wk, own);   // (its role: the transition must not keep it there -- SMLimit.h DMSMRepairRoles)
    if (minimize) DMSMFlyToDock(wk);   // (into its Dock icon, not the hidden strip)
    DMSMRunAction(action, vc);
    return YES;
}
// ---- displays (the TV): every Stage Manager request goes to the display its window is on ----------------------------------------------------------
// Each stage knows its display (SBAppLayout -preferredDisplayIdentity). Every request here used to name the iPad (initWithApplicationForMainDisplay:,
// -requestTransitionWithBuilder:) and the most recent stage: a window on the TV touched, moved or laid out went back to the iPad.
MSBD_STAGE_MODULE_SHARED id DMSMIdentityOfScreen(UIScreen *sc) {
    id cfg = [sc respondsToSelector:NSSelectorFromString(@"displayConfiguration")] ? DMCall(sc, @"displayConfiguration") : nil;
    return cfg ? DMCall(cfg, @"identity") : nil;
}
MSBD_STAGE_MODULE_SHARED BOOL DMSMIsMainIdentity(id identity) {
    return !identity || [identity isEqual:DMSMIdentityOfScreen([UIScreen mainScreen])];
}
// Force quit of an app whose window is in a stage NOT on screen (another Mac Switcher desktop, the stage left for the Home Screen): its own Close
// needs the window shown (no affordance: "close ... not available"), and killing the process left its item in that stage -- Stage Manager brought
// the window back, the app started again, when the stage came (iPad 2, 4 Oct). Its item is taken out of each such stage in the switcher's model
// (Apple's -appLayoutByRemovingItemInLayoutRole:, the model's replaceAppLayout:withAppLayout:, as DMSMFlattenStages does) -- only on the iPad's own
// display, never the stage on screen, and only when Stage Manager's result is whole (one window fewer, it gone, a primary kept); a stage where it
// is alone is deleted by the force quit's own clean-up. Returns how many stages lost it.
static int DMSMTakeOutOfHiddenStages(NSString *bundle) {
    bundle = DMSMKeyBundle(bundle);   // (the app: every window of it -- a force quit ends the app)
    if (!DMSMEngine() || !bundle.length) return 0;
    // (iPadOS 16.0-16.3 have no -appLayoutByRemovingItemInLayoutRole: -- new in 16.4, an optional check row since 1.3.3: the item stays in its hidden
    //  stage there, as before; asking anyway would only record the missing method as a runtime failure in the verdict)
    if (!DMSMRowPassed("SBAppLayout", "appLayoutByRemovingItemInLayoutRole:")) {
        DMLog([NSString stringWithFormat:@"[smengine] force quit %@: stages not on screen are left as they are here (no -appLayoutByRemovingItemInLayoutRole: before iPadOS 16.4)", bundle]);
        return 0;
    }
    id shown = DMSMIPadStageShown();
    int n = 0;
    for (id al0 in [DMSMRecentStages() copy]) {
        if ((shown && [al0 isEqual:shown]) || !DMSMIsMainIdentity(DMSMStageDisplayIdentity(al0))) continue;
        // (each window of the app in that stage, one at a time -- each step a whole stage again; an app with several windows there kept them all:
        //  the check below counted "the app still in it" as a failed step, M-2)
        id al = al0; NSDictionary *m = DMSMStageItemsMap(al); int taken = 0;
        for (int step = 0; step < 16 && m.count >= 2; step++) {
            id mine = nil;
            for (id it in m) if ([DMSMItemBundle(it) isEqualToString:bundle]) { mine = it; break; }
            long long role = 0;
            if (!mine || !DMSMStageRoleOfItem(al, mine, &role) || role <= 0) break;
            id next = DMSMStageWithoutRole(al, role);
            NSDictionary *nm = next ? DMSMStageItemsMap(next) : nil;
            BOOL primary = NO, still = NO;
            for (id it in nm) { long long r = 0; if (DMSMStageRoleOfItem(next, it, &r) && r == 1) primary = YES; if ([it isEqual:mine]) still = YES; }
            if (!next || next == al || nm.count + 1 != m.count || still || !primary) {
                DMLog([NSString stringWithFormat:@"[smengine] force quit %@: left in its hidden stage (Stage Manager's stage without it was not whole: %lu of %lu windows, primary %d)", bundle, (unsigned long)nm.count, (unsigned long)m.count, primary]);
                break;
            }
            if (!DMSMReplaceStage(al, next)) break;
            taken++;
            DMLog([NSString stringWithFormat:@"[smengine] force quit %@: taken out of a stage not on screen (role %lld; %lu window(s) stay in it)", DMSMKeyText(DMSMItemKey(mine)), role, (unsigned long)nm.count]);
            al = next; m = nm;
        }
        if (taken) { n++; DM_FEATURE_MARK("sm-force-quit-hidden-stage"); }
    }
    return n;
}
// Force quit with the Stage Manager engine (DMForceQuitBundle): every window of the app (M-2: one closed and the app's other windows stayed on the
// desktop, their app gone) -- first its windows in stages not on screen are taken out of them (while the stage on screen is still the one it was:
// their own Close needs the window shown), then the ones on the stage on screen close with their own Close, newest first, a moment apart (one
// stage transition at a time, as Minimize All Windows does). An app with one window: its Close, as before. *windowed: something was closed; returns
// how much longer than one window's close the kill waits.
static double DMSMForceQuitWindows(NSString *bundleID, BOOL *windowed) {
    NSMutableArray<NSString *> *keys = [NSMutableArray array];
    id shownStage = DMSMIPadStageShown();
    NSDictionary *shownMap = DMSMStageItemsMap(shownStage);
    NSArray *byTime = [shownMap.allKeys sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
        long long ta = DMSMAttrTimeOr(shownMap[a], 0), tb = DMSMAttrTimeOr(shownMap[b], 0);
        return ta > tb ? NSOrderedAscending : (ta < tb ? NSOrderedDescending : NSOrderedSame);
    }];
    for (id it in byTime) if ([DMSMItemBundle(it) isEqualToString:bundleID]) { NSString *k = DMSMItemKey(it); if (k && ![keys containsObject:k]) [keys addObject:k]; }
    if (!keys.count) [keys addObject:bundleID];   // (none on the stage on screen: the app's own window wherever it is, as before)
    if (DMSMTakeOutOfHiddenStages(bundleID) && windowed) *windowed = YES;
    BOOL closed = DMSMWindowAction(keys[0], @"close");
    for (NSUInteger i = 1; i < keys.count; i++) {
        NSString *k = keys[i];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSMWindowAction(k, @"close"); });
    }
    if (keys.count > 1) { DM_FEATURE_MARK("sm-force-quit-every-window"); DMLog([NSString stringWithFormat:@"[action] force quit %@: its %lu windows on the desktop close one after the other", bundleID, (unsigned long)keys.count]); }
    DMSMForgetApp(bundleID);   // (its windows' sizes from before full screen: not brought back after a quit, logic test C5)
    if (!closed) return 0;
    if (windowed) *windowed = YES;
    return (double)(keys.count - 1) * 0.35;
}
// The red light with the Stage Manager engine (the window's title bar and the menu bar's): the app quits once this is its last window on screen,
// as the red light quits it on every other engine and as Force Quit does, the same way: DMForceQuitBundle (this window closes as before, the app's
// windows that are not on screen leave their stages, its minimized marks and desktop records go, it goes on the prewarm quit set, and the app is
// ended 0.45 s later as the App Switcher's swipe-up ends it). With another window of the app on screen (the iPad's desktop, or the TV's), only
// this window closes, as on a Mac (1.3.6 H-1, M-2).
// The red light only ran the window's own Close, and whether the app ended was left to SpringBoard, which ends an app only once no stage holds it:
// an app with a window minimized, on another desktop or in a stage not shown ran on, its Dock dot with it; one that ended, ended 0.8-1.25 s after
// the press, where Force Quit ends it at 0.45 s (KT 15 Nov, A12Z 18.5: "the red traffic light sometimes leaves a dot under the app"; c11: Files
// with a minimized window, alive with its dot at 1, 5 and 15 s). Windows are told apart by their items, not their keys (windows by app share one
// key). The window not found in a stage on screen (the screen's stage can't be read): its own Close, as before. NO: nothing done (DMLightAction then
// quits the app).
MSBD_STAGE_MODULE_SHARED BOOL DMSMRedLight(NSString *key) {
    NSString *bundle = DMSMKeyBundle(key);
    if (!bundle.length) return NO;
    DMWindowPinOnKeyLifecycle(key, YES, NO);
    id ipad = DMSMIPadStageShown();
    id mine = nil;
    NSMutableArray *others = [NSMutableArray array];
    for (id al in DMSMRecentStages()) {
        id identity = DMSMStageDisplayIdentity(al);
        if (DMSMIsMainIdentity(identity) ? !(ipad && [al isEqual:ipad]) : !DMSMStageShownOnDisplay(al, identity)) continue;
        id own = mine ? nil : DMSMItemFor(al, key, nil);   // (the window the key names there; an app key: the app's newest)
        for (id it in DMSMStageItemsMap(al)) {
            if (![DMSMItemBundle(it) isEqualToString:bundle]) continue;
            if (own && [it isEqual:own]) mine = it;
            else if (![others containsObject:it]) [others addObject:it];
        }
    }
    if (!mine) {
        DMLog([NSString stringWithFormat:@"[smengine] red light on %@: not in a stage on screen -- its own Close", DMSMKeyText(key)]);
        return DMSMWindowAction(key, @"close");
    }
    if (others.count) {
        DMLog([NSString stringWithFormat:@"[smengine] red light on %@: %lu other window(s) of the app on screen -- only this window closes", DMSMKeyText(key), (unsigned long)others.count]);
        return DMSMWindowAction(key, @"close");
    }
    DM_FEATURE_MARK("sm-red-quits-app");
    DMLog([NSString stringWithFormat:@"[smengine] red light on %@: the app's last window on screen -- the app quits (as Force Quit)", DMSMKeyText(key)]);
    DMForceQuitBundle(bundle);
    return YES;
}
MSBD_STAGE_MODULE_SHARED id DMSMStageOf(NSString *key) {   // (the most recent stage holding that window -- an app key: one of the app's windows -- on whichever display)
    if (key.length) for (id al in DMSMRecentStages()) if (DMSMItemFor(al, key, nil)) return al;
    return DMSMFrontStage();
}
// The stage the iPad's own screen shows now, as SpringBoard's main switcher has it (its layout state, in application mode), as the very object of
// the recent stages; nil when the screen shows no stage (Home Screen, App Switcher) or it cannot be read. Usually the most recent stage -- but a
// quick switch (a swipe along the bottom edge to the previous app that is left as SpringBoard built it) does not reorder the recent stages until
// the user touches the app, so a swipe back still returns: until then the most recent stage was the one swiped away from, and the menu bar, the
// lights and every "front window" check named the app no longer on screen (1.5.2, iPad 2: Tips shown, "Maps" in the menu bar).
// (read through SMHome.h's checked reading of the layout state -- DMSMHomeStateOf, the environment and stage signature-checked: logic test L5 --,
//  and once per tick scope like the front window (DMSMFrontWindowKey): DMSMFrontStage is asked ~25 times per 0.2 s tick and in every status bar
//  layout -- code review CR8)
MSBD_STAGE_MODULE_SHARED id DMSMShownMainStage(void) {
    if (gDMSnapDepth && gDMSnapSMShownKnown) return gDMSnapSMShown;
    long long env = 0; id shown = nil, r = nil;
    if (DMSMHomeStateOf(DMSMHomeCurrentState(), &env, &shown) && env == 3 && shown)
        for (id al in DMSMRecentStages()) if (al == shown || [al isEqual:shown]) { r = al; break; }   // (the recent stages' own object: callers compare by identity)
    if (gDMSnapDepth) { gDMSnapSMShown = r; gDMSnapSMShownKnown = YES; if (!gDMSMModelChanged) gDMSMModelChanged = DMSnapForgetSMFront; }
    return r;
}
// The stage the iPad's own screen shows, for every check that means it (1.8.7, A12Z d39 with the 4K TV): DMSMShownMainStage, nil at the iPad's
// Home Screen and in its App Switcher. Those checks read "DMFrontApp() ? DMSMFrontStage() : nil": SpringBoard's front app is any display's -- the
// TV's app while the iPad sits at its Home Screen --, and DMSMFrontStage then answers the iPad's most recent stage, which it is not showing. So the
// Mac Switcher's tick took that stage for the one on screen ("Desktop 1's stage came up by itself" about 2 s after a switch to an empty desktop,
// the current desktop changed while the screen still showed the empty one), its thumbnails and its last-window, force quit, Minimize All and the
// start's re-fit read it too. In 1.8.6 the same (the Mac Switcher's line, becbdeba MacSwitcherSM.h 366). With the iPad alone the two agree.
// Named fallback: where the iPad's layout state cannot be read (its shape, DMSMHomeStateOf), the front app's way as before.
MSBD_STAGE_MODULE_SHARED id DMSMIPadStageShown(void) {
    long long env = 0; id st = nil;
    if (DMSMHomeStateOf(DMSMHomeCurrentState(), &env, &st)) return DMSMShownMainStage();
    return DMFrontApp() ? DMSMFrontStage() : nil;
}
// The iPad's own screen at its Home Screen, as its switcher's layout state says (environment 1; NO where that state cannot be read). 291c (P24,
// iPadOS 18.5): after a respring the desktop that came back went away again and the iPad sat at its Home Screen, while SpringBoard still named the
// stage's first app (Settings) as its front app -- so "a front app" read as "a stage on screen": the menu bar named that stage's newest window (a
// web app) over the empty desktop, and a Dock tap on that app was taken for "already in the stage on screen, forward" (nothing came; a tap on
// another app of the stage brought it back). Any app the same way. At the Home Screen no stage of the iPad is on screen, whatever the front app.
MSBD_STAGE_MODULE_SHARED BOOL DMSMIPadAtHome(void) {
    long long env = 0; id st = nil;
    return DMSMHomeStateOf(DMSMHomeCurrentState(), &env, &st) && env == 1;
}
MSBD_STAGE_MODULE_SHARED id DMSMFrontStageOnDisplay(id identity) {   // (the stage the iPad shows; on another display the most recent stage there)
    if (DMSMIsMainIdentity(identity)) { id shown = DMSMShownMainStage(); if (shown) return shown; }
    for (id al in DMSMRecentStages()) {
        id i = DMSMStageDisplayIdentity(al);
        if (DMSMIsMainIdentity(identity) ? DMSMIsMainIdentity(i) : [i isEqual:identity]) return al;
    }
    return nil;
}
MSBD_STAGE_MODULE_SHARED id DMSMNewEntity(NSString *bundle, id identity) {   // (an app entity for that display)
    id app = DMSMApplication(bundle);
    if (!app) return nil;
    if (!DMSMIsMainIdentity(identity)) {
        id smc = DMCall(objc_getClass("SBSceneManagerCoordinator"), @"sharedInstance");
        SEL forDisp = NSSelectorFromString(@"sceneManagerForDisplayIdentity:");
        id provider = [smc respondsToSelector:forDisp] && DMSMSigOK(smc, forDisp, DMSMSigObjObj(), "sceneManagerForDisplayIdentity:") ? ((id (*)(id, SEL, id))objc_msgSend)(smc, forDisp, identity) : nil;
        if (provider) return DMSMEntityNew(app, provider, identity);
    }
    return DMSMEntityNew(app, nil, nil);
}
static id DMSMEntityIn(id stage, NSString *bundle) {   // (the entity of that app's window in its stage, on the stage's display -- by app: the fallback)
    id identity = DMSMStageDisplayIdentity(stage);
    if (!DMSMIsMainIdentity(identity))
        for (id it in DMSMStageItemsMap(stage))
            if ([DMSMItemBundle(it) isEqual:bundle]) { id e = DMSMEntityForItem(it, identity); if (e) return e; }
    return DMSMNewEntity(bundle, identity);
}
// ---- one window, one key (SMWindowKey.h: "<bundle>|<scene identifier>", or the bundle alone -- M-2) ------------------------------------------
MSBD_STAGE_MODULE_SHARED NSString *DMSMItemKey(id item) {
    if (!DMSMPerWindow()) return DMSMKeyMake(DMSMItemBundle(item), nil);   // (windows by app, as before)
    DM_FEATURE_MARK("sm-per-window");
    return DMSMKeyMake(DMSMItemBundle(item), DMSMItemUid(item));
}
MSBD_STAGE_MODULE_SHARED NSString *DMSMEntityKey(id entity) {
    id b = DMSMIsEntity(entity) ? DMCall(DMCall(entity, @"application"), @"bundleIdentifier") : nil;
    return DMSMKeyMake([b isKindOfClass:[NSString class]] ? b : nil, DMSMPerWindow() ? DMSMEntityUid(entity) : nil);
}
static char kSMCardKeyKey;
MSBD_STAGE_MODULE_SHARED NSString *DMSMCardKey(UIView *card) {   // (the window a card shows, from its name; worked out once per name -- this runs on every layout of a card)
    NSString *name = card.accessibilityIdentifier;
    if (![name hasPrefix:@"card:"]) return nil;
    NSArray *cached = objc_getAssociatedObject(card, &kSMCardKeyKey);
    if (cached.count == 2 && [cached[0] isEqualToString:name]) return cached[1];
    NSString *k = DMSMKeyFromCardName(name, DMSMPerWindow());
    if (k) objc_setAssociatedObject(card, &kSMCardKeyKey, @[[name copy], k], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return k;
}
// The window a key names in a stage, and its attributes: that very window; an app key -- the app's newest window there. nil when none.
MSBD_STAGE_MODULE_SHARED id DMSMItemFor(id stage, NSString *key, id *attrsOut) {
    NSDictionary *map = DMSMStageItemsMap(stage);
    if (!map.count || !key.length) return nil;
    NSMutableArray *wins = [NSMutableArray array], *items = [NSMutableArray array];
    for (id it in map) {
        NSString *k = DMSMItemKey(it);
        if (!k) continue;
        [wins addObject:@{@"k": k, @"t": @(DMSMAttrTimeOr(map[it], 0))}]; [items addObject:it];
    }
    NSUInteger i = DMSMKeyPick(wins, key);
    if (i == NSNotFound) return nil;
    if (attrsOut) *attrsOut = map[items[i]];
    return items[i];
}
// The entity of one window of a stage, on the stage's display: Apple's own for that very window (-[SBMainSwitcherControllerCoordinator
// _entityForDisplayItem:displayIdentity:] -> -initWithApplication:uniqueIdentifier:<the item's>sceneHandleProvider:displayIdentity:, 16.7.7
// disassembled). The iPad's windows used to be asked for by app (-initWithApplicationForMainDisplay: = SpringBoard's default scene of the app):
// every window of an app with several became that one scene, in two roles. Windows told apart by app (the rows missing), or Apple's answer not
// naming this very window: the entity by app, as before (for an app with one window both name its only scene).
MSBD_STAGE_MODULE_SHARED id DMSMEntityForStageItem(id stage, id item) {
    if (!item) return nil;
    NSString *b = DMSMItemBundle(item);
    if (DMSMPerWindow()) {
        id identity = DMSMStageDisplayIdentity(stage) ?: DMSMIdentityOfScreen([UIScreen mainScreen]);
        id e = identity ? DMSMEntityForItem(item, identity) : nil;
        NSString *want = DMSMItemUid(item), *got = DMSMEntityUid(e);
        if (e && want.length && [got isEqualToString:want]) { DM_FEATURE_MARK("sm-window-own-entity"); return e; }
        static int told = 0;
        if (told < 5) { told++; DMLog([NSString stringWithFormat:@"[smwin] %@: Apple's entity for the window names %@ -- the app's own entity instead", b ?: @"?", e ? (got ?: @"no window") : @"nothing"]); }
    }
    return DMSMEntityIn(stage, b);
}
// ===== end Stage Manager module body =====
MSBD_INTERNAL void MSBDStage_DMSMAPIFail(NSString *what, NSString *why) { DMSMAPIFail(what, why); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrAttributedSize(id attrs, DMSMAttributedSize *out) { return DMSMAttrAttributedSize(attrs, out); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrCenter(id attrs, CGPoint *out) { return DMSMAttrCenter(attrs, out); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMAttrSystemManaged(id attrs, BOOL *out) { return DMSMAttrSystemManaged(attrs, out); }
#endif
MSBD_INTERNAL long long MSBDStage_DMSMAttrTimeOr(id attrs, long long dflt) { return DMSMAttrTimeOr(attrs, dflt); }
MSBD_INTERNAL id MSBDStage_DMSMAttrWithLastInteractionTime(id attrs, long long t) { return DMSMAttrWithLastInteractionTime(attrs, t); }
MSBD_INTERNAL NSString * MSBDStage_DMSMCardKey(UIView *card) { return DMSMCardKey(card); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMCfgBounds(id cfg, CGRect *out) { return DMSMCfgBounds(cfg, out); }
#endif
#if DEBUG
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMCheckAPIFull(NSString *simulate, NSUInteger *checked, NSArray<NSString *> **optional, NSArray<NSString *> **featuresOff, BOOL *rowPassed, NSDictionary<NSString *, NSString *> **variants, double *sizedThreshold) { return DMSMCheckAPIFull(simulate, checked, optional, featuresOff, rowPassed, variants, sizedThreshold); }
#endif
MSBD_INTERNAL id MSBDStage_DMSMCoordinator(void) { return DMSMCoordinator(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMCtxCanWrite(id ctx) { return DMSMCtxCanWrite(ctx); }
MSBD_INTERNAL void MSBDStage_DMSMCtxClearOtherRoles(id ctx, NSArray<NSArray *> *plan) { DMSMCtxClearOtherRoles(ctx, plan); }
MSBD_INTERNAL void MSBDStage_DMSMCtxMarkOurs(id ctx) { DMSMCtxMarkOurs(ctx); }
MSBD_INTERNAL UIView * MSBDStage_DMSMDockIconViewFor(NSString *bundle) { return DMSMDockIconViewFor(bundle); }
MSBD_INTERNAL UIView * MSBDStage_DMSMDockViewForTarget(void) { return DMSMDockViewForTarget(); }
MSBD_INTERNAL id MSBDStage_DMSMEmptyEntity(void) { return DMSMEmptyEntity(); }
MSBD_INTERNAL id MSBDStage_DMSMEntityForStageItem(id stage, id item) { return DMSMEntityForStageItem(stage, item); }
MSBD_INTERNAL NSString * MSBDStage_DMSMEntityKey(id entity) { return DMSMEntityKey(entity); }
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMEntityUid(id e) { return DMSMEntityUid(e); }
#endif
MSBD_INTERNAL NSString *MSBDStage_DMSMExpect(const char *ret, ...) {
    const char *a[8] = {0};
    va_list ap;
    va_start(ap, ret);
    for (int i = 0; i < 7; i++) { a[i] = va_arg(ap, const char *); if (!a[i]) break; }
    va_end(ap);
    return DMSMExpect(ret, a[0], a[1], a[2], a[3], a[4], a[5], a[6], NULL);
}
MSBD_INTERNAL double MSBDStage_DMSMForceQuitWindows(NSString *bundleID, BOOL *windowed) { return DMSMForceQuitWindows(bundleID, windowed); }
MSBD_INTERNAL id MSBDStage_DMSMFrontStageOnDisplay(id identity) { return DMSMFrontStageOnDisplay(identity); }
MSBD_INTERNAL BOOL MSBDStage_DMSMGestureLive(void) { return DMSMGestureLive(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMHookNotForThisOS(const char *cls, const char *sel) { return DMSMHookNotForThisOS(cls, sel); }
#if DEBUG
MSBD_INTERNAL NSArray<NSValue *> * MSBDStage_DMSMHookedIMPs(void) { return DMSMHookedIMPs(); }
#endif
#if DEBUG
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMHooksNotInstalled(NSArray<NSValue *> *before, BOOL simulate) { return DMSMHooksNotInstalled(before, simulate); }
#endif
MSBD_INTERNAL id MSBDStage_DMSMIPadStageShown(void) { return DMSMIPadStageShown(); }
MSBD_INTERNAL id MSBDStage_DMSMIdentityOfScreen(UIScreen *sc) { return DMSMIdentityOfScreen(sc); }
MSBD_INTERNAL BOOL MSBDStage_DMSMIsEntity(id e) { return DMSMIsEntity(e); }
MSBD_INTERNAL BOOL MSBDStage_DMSMIsMainIdentity(id identity) { return DMSMIsMainIdentity(identity); }
MSBD_INTERNAL BOOL MSBDStage_DMSMIsMinimized(NSString *key) { return DMSMIsMinimized(key); }
MSBD_INTERNAL BOOL MSBDStage_DMSMIsStage(id s) { return DMSMIsStage(s); }
MSBD_INTERNAL NSString * MSBDStage_DMSMItemBundle(id item) { return DMSMItemBundle(item); }
MSBD_INTERNAL id MSBDStage_DMSMItemFor(id stage, NSString *key, id *attrsOut) { return DMSMItemFor(stage, key, attrsOut); }
MSBD_INTERNAL NSString * MSBDStage_DMSMItemKey(id item) { return DMSMItemKey(item); }
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMItemPosition(id item, CGPoint *out) { return DMSMItemPosition(item, out); }
#endif
#if DEBUG
MSBD_INTERNAL BOOL MSBDStage_DMSMItemSize(id item, CGSize *out) { return DMSMItemSize(item, out); }
#endif
MSBD_INTERNAL NSString * MSBDStage_DMSMItemUid(id item) { return DMSMItemUid(item); }
MSBD_INTERNAL int MSBDStage_DMSMLayoutGen(void) { return DMSMLayoutGen(); }
#if DEBUG
MSBD_INTERNAL int MSBDStage_DMSMLayoutGenFor(NSString *simulate) { return DMSMLayoutGenFor(simulate); }
#endif
#if DEBUG
MSBD_INTERNAL NSString * MSBDStage_DMSMLayoutName(int gen) { return DMSMLayoutName(gen); }
#endif
MSBD_INTERNAL void MSBDStage_DMSMMinimizedLook(void) { DMSMMinimizedLook(); }
MSBD_INTERNAL NSMutableSet<NSString *> * MSBDStage_DMSMMinimizedSet(void) { return DMSMMinimizedSet(); }
MSBD_INTERNAL id MSBDStage_DMSMNewEntity(NSString *bundle, id identity) { return DMSMNewEntity(bundle, identity); }
MSBD_INTERNAL NSString * MSBDStage_DMSMNormEncoding(const char *e) { return DMSMNormEncoding(e); }
#if DEBUG
MSBD_INTERNAL NSArray<NSString *> * MSBDStage_DMSMOtherWays(NSDictionary<NSString *, NSString *> *variants) { return DMSMOtherWays(variants); }
#endif
MSBD_INTERNAL BOOL MSBDStage_DMSMPerWindow(void) { return DMSMPerWindow(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMPlanValid(NSArray<NSArray *> *plan, NSSet<NSNumber *> *allowed, NSString **why) { return DMSMPlanValid(plan, allowed, why); }
#if DEBUG
MSBD_INTERNAL long long MSBDStage_DMSMPolicyOr(id attrs, long long dflt) { return DMSMPolicyOr(attrs, dflt); }
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary *> * MSBDStage_DMSMPreZoomPlaces(void) { return DMSMPreZoomPlaces(); }
#endif
MSBD_INTERNAL NSArray * MSBDStage_DMSMRecentStages(void) { return DMSMRecentStages(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMRedLight(NSString *key) { return DMSMRedLight(key); }
MSBD_INTERNAL long long MSBDStage_DMSMRoleOr(id stage, id item, long long dflt) { return DMSMRoleOr(stage, item, dflt); }
MSBD_INTERNAL void MSBDStage_DMSMSetMinimized(NSString *key, BOOL on) { DMSMSetMinimized(key, on); }
MSBD_INTERNAL void MSBDStage_DMSMShownByGesture(NSSet<NSString *> *keys) { DMSMShownByGesture(keys); }
MSBD_INTERNAL id MSBDStage_DMSMShownMainStage(void) { return DMSMShownMainStage(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) { return DMSMSigOK(obj, sel, want, what); }
MSBD_INTERNAL NSString * MSBDStage_DMSMSigOfMethod(Method m) { return DMSMSigOfMethod(m); }
#if DEBUG
MSBD_INTERNAL NSArray * MSBDStage_DMSMSpaceItems(id space) { return DMSMSpaceItems(space); }
#endif
MSBD_INTERNAL id MSBDStage_DMSMStageDisplayIdentity(id stage) { return DMSMStageDisplayIdentity(stage); }
MSBD_INTERNAL NSDictionary * MSBDStage_DMSMStageItemsMap(id stage) { return DMSMStageItemsMap(stage); }
MSBD_INTERNAL id MSBDStage_DMSMStageOf(NSString *key) { return DMSMStageOf(key); }
MSBD_INTERNAL BOOL MSBDStage_DMSMStageRoleOfItem(id stage, id item, long long *out) { return DMSMStageRoleOfItem(stage, item, out); }
MSBD_INTERNAL BOOL MSBDStage_DMSMStageShownOnDisplay(id al, id identity) { return DMSMStageShownOnDisplay(al, identity); }
MSBD_INTERNAL NSString * MSBDStage_DMSMStatePath(void) { return DMSMStatePath(); }
MSBD_INTERNAL void MSBDStage_DMSMStateWrite(void) { DMSMStateWrite(); }
MSBD_INTERNAL BOOL MSBDStage_DMSMWindowAction(NSString *key, NSString *name) { return DMSMWindowAction(key, name); }
MSBD_INTERNAL BOOL MSBDStage_DMSMWritePlan(id ctx, NSArray<NSArray *> *plan, id frontEntity) { return DMSMWritePlan(ctx, plan, frontEntity); }
MSBD_INTERNAL MSBDStageModelChangedFn *MSBDStage_gDMSMModelChanged_ref(void) { return &gDMSMModelChanged; }
MSBD_INTERNAL BOOL *MSBDStage_gSMCheckDone_ref(void) { return &gSMCheckDone; }
MSBD_INTERNAL BOOL *MSBDStage_gSMCheckOK_ref(void) { return &gSMCheckOK; }
MSBD_INTERNAL const CGFloat *MSBDStage_kSM17MinWindowHeight_ref(void) { return &kSM17MinWindowHeight; }
#if DEBUG
MSBD_INTERNAL NSMutableArray<NSArray *> * __strong *MSBDStage_gSMAfterGesture_ref(void) { return &gSMAfterGesture; }
#endif
#if DEBUG
MSBD_INTERNAL BOOL *MSBDStage_gSMGestureHooked_ref(void) { return &gSMGestureHooked; }
#endif
#if DEBUG
MSBD_INTERNAL NSHashTable * __strong *MSBDStage_gSMGestureTxs_ref(void) { return &gSMGestureTxs; }
#endif
#if DEBUG
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary *> * __strong *MSBDStage_gSMPreZoomPlaces_ref(void) { return &gSMPreZoomPlaces; }
#endif
