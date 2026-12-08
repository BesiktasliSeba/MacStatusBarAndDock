// test-locknotifhost-substrate.h -- the <substrate.h> of tools/test-locknotifhost.m (copied in as substrate.h): MSHookMessageEx as the
// hooking library of iPadOS 18's jailbreaks does it: the class's own method replaced, or one added to that class when it only inherits the
// method (its superclass untouched); the implementation it had (or inherited) handed back. gKHooks counts the hooks made.
#pragma once
#import <objc/runtime.h>

static int gKHooks;
static inline void MSHookMessageEx(Class c, SEL s, IMP imp, IMP *old) {
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m) {
        if (old) *old = NULL;
        return;
    }
    gKHooks++;
    IMP had = method_getImplementation(m);
    IMP prev = class_replaceMethod(c, s, imp, method_getTypeEncoding(m));
    if (old) *old = prev ? prev : had;
}
