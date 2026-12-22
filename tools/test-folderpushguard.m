// test-folderpushguard.m -- Mac test of common/FolderPushGuard.h (1.9.2): a WORKAROUND for another tweak's replacement of
// -[SBFolderController pushFolderIcon:location:animated:completion:] that keeps the caller's completion block without copying it. Three images, as
// in SpringBoard: iPadOS (APPLE: SBFolderController and the two callers), the other tweak (TWEAK: its constructor replaces the method and runs the
// completion 0.1 s later), and this program with the real header. One process per scenario, argv[1]; a crash ends it with status 99 (a
// read through an empty class pointer, as in the crash report) or 98 (any other).
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <string.h>

typedef void (*PushIMP)(id, SEL, id, id, BOOL, id);

#if defined(APPLE)
// ---- iPadOS, stood in: the method (its BOOL is the iPad's, "B", on an Intel Mac too), and its callers (NOCLASS: an iPadOS without the class; OTHERTYPES: one whose method takes something else)
#ifdef NOCLASS
#define SBFolderController SBNewFolderController
#endif
#ifdef OTHERTYPES
#define LOCATION long long
#define POD 1
#else
#define LOCATION id
#define POD @"SBIconLocationAppLibraryCategoryPod"
#endif
@interface SBFolderController : NSObject
@property (nonatomic) int applePushes;
- (void)pushFolderIcon:(id)icon location:(LOCATION)location animated:(bool)animated completion:(void (^)(void))completion;
@end
@implementation SBFolderController
- (void)pushFolderIcon:(id)icon location:(LOCATION)location animated:(bool)animated completion:(void (^)(void))completion {
    (void)icon; (void)location; (void)animated;
    self.applePushes++;
    void (^c)(void) = [completion copy];   // (Apple's own copies it, as it must)
    if (c) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), c);
}
@end
// (the controller's HOME: -presentPodWithCategory:animated:completion:'s block hands over a block on its own stack)
__attribute__((noinline)) void TAppleOpensPod(id folders, NSMutableArray *ran) {
    SBFolderController *fc = folders;
    NSString *what = @"pod";
    [fc pushFolderIcon:@"games" location:POD animated:YES completion:^{ [ran addObject:what]; }];
}
// (a finger's tap: a block copied before)
__attribute__((noinline)) void TAppleOpensTap(id folders, NSMutableArray *ran) {
    SBFolderController *fc = folders;
    NSString *what = @"tap";
    void (^c)(void) = [^{ [ran addObject:what]; } copy];
    [fc pushFolderIcon:@"games" location:POD animated:NO completion:c];
}

#elif defined(TWEAK)
// ---- the other tweak, stood in: its replacement never calls the original, and holds the completion as a plain object
extern void MSHookMessageEx(Class c, SEL s, IMP repl, IMP *orig);
int gTheirPushes, gTheirNil, gTheirOnStack;
BOOL gTheirAnimated;
static IMP gTheirNext;
static void TheirPush(id self, SEL _cmd, id icon, id location, BOOL animated, id completion) {
    (void)self; (void)_cmd; (void)icon; (void)location;
    gTheirPushes++; gTheirAnimated = animated; gTheirNil += completion == nil;
    gTheirOnStack += completion && strstr(object_getClassName(completion), "Stack") != NULL;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ id c = completion; if (c) ((void (^)(void))c)(); });
}
__attribute__((constructor)) static void TheirStart(void) {
    if (getenv("NOTWEAK")) return;
    MSHookMessageEx(objc_getClass("SBFolderController"), sel_registerName("pushFolderIcon:location:animated:completion:"), (IMP)TheirPush, &gTheirNext);
}

#else
// ---- the test itself
#include <signal.h>
#include <unistd.h>
extern void TAppleOpensPod(id, NSMutableArray *);
extern void TAppleOpensTap(id, NSMutableArray *);
extern int gTheirPushes, gTheirNil, gTheirOnStack;
extern BOOL gTheirAnimated;
static int gHooks;
__attribute__((visibility("default"))) void MSHookMessageEx(Class c, SEL s, IMP repl, IMP *orig) {
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    gHooks++;
    if (m) { IMP old = method_setImplementation(m, repl); if (orig) *orig = old; }
}
static int gNotes, gGivenOnStack, gKeptOnStack;
#define MSBD_FOLDER_PUSH_NOTE(location, given, kept) do { gNotes++; gGivenOnStack += (given) && strstr(object_getClassName(given), "Stack"); \
    gKeptOnStack += (kept) && strstr(object_getClassName(kept), "Stack"); } while (0)
#include "FolderPushGuard.h"

static int gFails;
static void Check(BOOL ok, NSString *what) { if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); fflush(stdout); }
static SEL Sel(void) { return sel_registerName("pushFolderIcon:location:animated:completion:"); }
static IMP Now(void) { Method m = class_getInstanceMethod(objc_getClass("SBFolderController"), Sel()); return m ? method_getImplementation(m) : NULL; }
static void Crashed(int sig) { (void)sig; _exit(98); }   // (and no crash report of this Mac's)
static void CrashedAt(int sig, siginfo_t *si, void *ctx) { (void)sig; (void)ctx; _exit((uintptr_t)si->si_addr < 0x1000 ? 99 : 98); }   // (99: read through nothing)
// The controller's HOME from far down the stack, and that stack used again afterwards, as a running SpringBoard does in the 0.1 s: where the block
// was there are zeros, so a retain of it reads the class of nothing (address 0x20), as the crash report says.
__attribute__((noinline)) static void PodFarDown(id fc, NSMutableArray *ran) {
    char deep[128 * 1024]; __asm__ volatile("" : : "r"(deep) : "memory");   // (kept whole by the compiler)
    TAppleOpensPod(fc, ran);
    __asm__ volatile("" : : "r"(deep) : "memory");
}
__attribute__((noinline)) static void Scribble(void) { char used[256 * 1024]; memset(used, 0, sizeof used); __asm__ volatile("" : : "r"(used) : "memory"); }
static void Wait(void) { Scribble(); CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.3, false); }

int main(int argc, char **argv) {
    struct sigaction sa = { .sa_sigaction = CrashedAt, .sa_flags = SA_SIGINFO }; sigaction(SIGSEGV, &sa, NULL); sigaction(SIGBUS, &sa, NULL); signal(SIGILL, Crashed); signal(SIGTRAP, Crashed); signal(SIGABRT, Crashed);
    @autoreleasepool {
        NSString *sc = argc > 1 ? @(argv[1]) : @"";
        NSMutableArray *ran = [NSMutableArray array];
        id fc = [objc_getClass("SBFolderController") new];
        IMP was = Now();
        if ([sc isEqualToString:@"before"]) {   // (the defect as it is, no guard: ends in the crash)
            TAppleOpensTap(fc, ran); Wait();
            Check([ran isEqual:@[@"tap"]] && gTheirOnStack == 0, @"before: a finger's tap hands over a copied block: its completion runs, no crash");
            PodFarDown(fc, ran);
            Check(gTheirPushes == 2 && gTheirOnStack == 1, @"before: the controller's HOME hands over a block on the stack");
            Wait();
            Check(NO, [NSString stringWithFormat:@"before: no crash, the stand-in does not show the defect (%@)", ran]);
        } else if ([sc isEqualToString:@"after"]) {
            MSBDFolderPushResult r = MSBDFolderPushGuardInstall();
            Check(r == MSBDFolderPushOn && Now() != was, [NSString stringWithFormat:@"after: installed (%s)", MSBDFolderPushText(r)]);
            PodFarDown(fc, ran);
            Check(gTheirPushes == 1 && gTheirAnimated, @"after: the controller's HOME reaches the other tweak, animated as asked");
            Check(ran.count == 0, @"after: the completion is not run early");
            Wait();
            Check([ran isEqual:@[@"pod"]], [NSString stringWithFormat:@"after: its completion runs once, 0.1 s later, no crash (%@)", [ran componentsJoinedByString:@" "]]);
            Check(gGivenOnStack == 1 && gKeptOnStack == 0 && gTheirOnStack == 0, @"after: a block on the stack came in, a copy went on");
            TAppleOpensTap(fc, ran); Wait();
            Check([ran isEqual:(@[@"pod", @"tap"])] && gTheirPushes == 2 && !gTheirAnimated, @"after: a finger's tap as before, not animated as asked");
            ((PushIMP)objc_msgSend)(fc, Sel(), @"games", @"SBIconLocationRoot", YES, nil); Wait();
            Check(gTheirPushes == 3 && gTheirNil == 1 && ran.count == 2, @"after: no completion stays none");
            __weak id gone = nil;
            @autoreleasepool { NSObject *held = [NSObject new]; gone = held; ((PushIMP)objc_msgSend)(fc, Sel(), @"games", @"SBIconLocationRoot", YES, ^{ (void)held.hash; }); }
            Wait();
            Check(gone == nil, @"after: what the completion holds is let go afterwards (no leak)");
        } else if ([sc isEqualToString:@"apples"]) {   // (NOTWEAK=1: nobody replaced the method)
            MSBDFolderPushResult r = MSBDFolderPushGuardInstall();
            Check(r == MSBDFolderPushApples && Now() == was && gHooks == 0, [NSString stringWithFormat:@"apples: nothing hooked (%s)", MSBDFolderPushText(r)]);
            PodFarDown(fc, ran); Wait();
            Check([ran isEqual:@[@"pod"]] && gNotes == 0, @"apples: iPadOS's own push runs, not through the guard");
        } else if ([sc isEqualToString:@"types"]) {
            int hooks = gHooks;
            MSBDFolderPushResult r = MSBDFolderPushGuardInstall();
            Check(was && r == MSBDFolderPushOtherTypes && Now() == was && gHooks == hooks, [NSString stringWithFormat:@"types: nothing hooked (%s)", MSBDFolderPushText(r)]);
        } else if ([sc isEqualToString:@"noclass"]) {
            int hooks = gHooks;
            MSBDFolderPushResult r = MSBDFolderPushGuardInstall();
            Check(!fc && r == MSBDFolderPushNoMethod && gHooks == hooks, [NSString stringWithFormat:@"no class: nothing hooked (%s)", MSBDFolderPushText(r)]);
        } else Check(NO, @"no such scenario");
    }
    return gFails;
}
#endif
