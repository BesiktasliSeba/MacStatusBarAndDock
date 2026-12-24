// MacInstallAnyway (installd) -- Finder's Install Anyway (1.9.4): an app made for a newer iPadOS, or for other iPad models, installed because the
// user asked for it and was told it may not open.
//
// installd asks each app two questions this part stands behind: -[MIBundle isApplicableToCurrentOSVersionWithError:] (the lowest iPadOS) and
// -[MIBundle thinningMatchesCurrentDeviceWithError:] (the models a copy was made for). Apple's method answers first, always. Only when it says no
// is the permit looked at (common/InstallAnywayMark.h): one app, one version, ten minutes. No permit: Apple's answer stands, untouched. Nothing
// else is hooked: the signature, the encryption, the Apple ID and the licence are checked by iPadOS as ever, and no file of an app is changed.
//
// Not in installd by itself. The package carries this part outside the tweak folder; the root helper puts it there at the first confirmed Install
// Anyway and takes it out again with its switch in Settings. It writes a start mark before its first step: a start that did not get through leaves
// it behind, and the next one does nothing at all.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <notify.h>
#include <os/lock.h>
#include "../common/InstallAnywayMark.h"

#ifdef MSBD_IA_TEST   // (the Mac test: its own folders, and a step in the middle of the start it can make fail)
extern const char *gIADirs[2]; extern const char *gIAPermit; extern const char *gIAState; extern uid_t gIAOwner; extern void MSBDIATestStep(const char *where);
#define IA_CLASS "MSBDTestMIBundle"   // (a Mac can have an MIBundle of its own)
#else
static const char *const gIADirs[2] = { MSBD_IA_MARK_DIR, MSBD_IA_MARK_DIR2 };
static const char *const gIAPermit = MSBD_IA_PERMIT, *const gIAState = MSBD_IA_STATE;
static const uid_t gIAOwner = 0;
#define MSBDIATestStep(where) ((void)0)
#define IA_CLASS "MIBundle"
#endif

@interface NSObject (MSBDInstallAnyway)
- (NSString *)identifier;
- (NSString *)bundleVersion;
@end

typedef BOOL (*IACheck)(id, SEL, NSError *__autoreleasing *);
static IACheck o_osVersion, o_models;

static void IAReport(int what) {
    static int token = NOTIFY_TOKEN_INVALID;   // (kept: the state lives as long as somebody holds the name)
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check(gIAState, &token) != NOTIFY_STATUS_OK) return;
    notify_set_state(token, ((uint64_t)(uint32_t)getpid() << 8) | (uint64_t)what);
    notify_post(gIAState);
}
static BOOL IAPermitted(id bundle) {
    static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
    BOOL yes = NO; char mark[PATH_MAX];
    os_unfair_lock_lock(&lock);
    if (MSBDIAMarkBegin(gIADirs, 2, mark) == MSBD_IA_UP) {
        MSBDIATestStep("permit");
        @autoreleasepool {
            if ([bundle respondsToSelector:@selector(identifier)] && [bundle respondsToSelector:@selector(bundleVersion)]) {
                id app = [bundle identifier], version = [bundle bundleVersion];
                if ([app isKindOfClass:[NSString class]] && [version isKindOfClass:[NSString class]]) yes = MSBDIAPermitAllows(gIAPermit, gIAOwner, [app UTF8String], [version UTF8String], time(NULL)) != 0;
            }
        }
        MSBDIAMarkEnd(mark);
    }
    os_unfair_lock_unlock(&lock);
    return yes;
}
static BOOL IAOSVersion(id self, SEL _cmd, NSError *__autoreleasing *error) {
    if (o_osVersion(self, _cmd, error)) return YES;
    if (!IAPermitted(self)) return NO;
    if (error) *error = nil;
    return YES;
}
static BOOL IAModels(id self, SEL _cmd, NSError *__autoreleasing *error) {
    if (o_models(self, _cmd, error)) return YES;
    if (!IAPermitted(self)) return NO;
    if (error) *error = nil;
    return YES;
}
// The class's own method, taking one error and answering yes or no; NULL when it has another shape.
static Method IAMethod(Class c, NSString *name) {
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(name)) : NULL;
    if (!m || method_getNumberOfArguments(m) != 3) return NULL;
    char answer[8] = "", argument[8] = "";
    method_getReturnType(m, answer, sizeof answer); method_getArgumentType(m, 2, argument, sizeof argument);
    return (!strcmp(answer, "B") || !strcmp(answer, "c")) && !strcmp(argument, "^@") ? m : NULL;
}
__attribute__((constructor)) static void IAStart(void) {
    char mark[PATH_MAX];
    int begun = MSBDIAMarkBegin(gIADirs, 2, mark);
    if (begun != MSBD_IA_UP) { IAReport(begun); return; }   // (a start that failed, or no place for a mark: nothing at all)
    MSBDIATestStep("start");
    int up = MSBD_IA_NOMETHOD;
    @autoreleasepool {
        Class c = objc_getClass(IA_CLASS);
        Method version = IAMethod(c, @"isApplicableToCurrentOSVersionWithError:"), models = IAMethod(c, @"thinningMatchesCurrentDeviceWithError:");
        if (version && models) {   // (each original kept before its method changes: installd may ask at once)
            o_osVersion = (IACheck)method_getImplementation(version); o_models = (IACheck)method_getImplementation(models);
            method_setImplementation(version, (IMP)IAOSVersion); method_setImplementation(models, (IMP)IAModels);
            up = MSBD_IA_UP;
        }
    }
    MSBDIAMarkEnd(mark);
    IAReport(up);
}
