// test-reopenending-net.m -- Mac Catalyst: UIKit's own view for an app's picture, freed without being invalidated, without and with the shipped hook's
// body (net-body.h, cut out of statusbar/MSBDLegacyEngines.x %group AerialSceneHostNet). Argument: class, plain, hooked, valid, off.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
static void (*o_dealloc)(__unsafe_unretained id, SEL);
static int marks;
static BOOL gOff;
static BOOL DMTestFlag(const char *f) { return gOff && !strcmp(f, "/tmp/msb-nohostnet"); }
static void DMLog(NSString *s) {}
#define DM_FEATURE_MARK(s) (marks++)
static void NetDealloc(__unsafe_unretained id self, SEL _cmd) {   // (the shipped lines)
#include "net-body.h"
}
static void Ended(NSException *e) { printf("ended: %s\n", e.reason.UTF8String); _exit(9); }   // (iPadOS: SpringBoard aborts here; no crash report of ours)
int main(int argc, char **argv) {
    setvbuf(stdout, NULL, _IONBF, 0);
    NSSetUncaughtExceptionHandler(&Ended);
    NSString *how = @(argc > 1 ? argv[1] : "class");
    Class c = objc_getClass("_UISceneLayerHostContainerView");
    Ivar iv = c ? class_getInstanceVariable(c, "_invalidated") : NULL;
    if (!c || ![c instancesRespondToSelector:@selector(invalidate)] || !iv) { printf("not this view here\n"); return 3; }
    const char *te = ivar_getTypeEncoding(iv);
    printf("%s, _invalidated %s\n", class_getName(c), te);
    if ([how isEqualToString:@"class"]) return te && (te[0] == 'B' || te[0] == 'c') ? 0 : 1;
    gOff = [how isEqualToString:@"off"];
    if (![how isEqualToString:@"plain"]) {
        Method m = class_getInstanceMethod(c, sel_registerName("dealloc"));
        o_dealloc = (void (*)(__unsafe_unretained id, SEL))method_getImplementation(m);
        class_replaceMethod(c, sel_registerName("dealloc"), (IMP)NetDealloc, "v16@0:8");
    }
    @autoreleasepool {
        void *raw = ((void *(*)(id, SEL))objc_msgSend)((id)c, sel_registerName("alloc"));
        struct objc_super su = { (__bridge id)raw, [UIView class] };   // (made as a plain view: its own init wants a scene of SpringBoard's)
        raw = ((void *(*)(struct objc_super *, SEL, CGRect))objc_msgSendSuper)(&su, @selector(initWithFrame:), CGRectMake(0, 0, 943, 668));
        su.receiver = nil;
        UIView *host = (__bridge_transfer UIView *)raw, *window = [[UIView alloc] initWithFrame:CGRectMake(42, 60, 943, 668)];
        [window addSubview:host];
        if ([how isEqualToString:@"valid"]) [(id)host performSelector:@selector(invalidate)];
        host = nil; window = nil;   // (the engine's window goes, and the picture in it)
    }
    printf("freed, invalidated first: %d\n", marks);
    return 0;
}
