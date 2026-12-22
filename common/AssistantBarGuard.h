// AssistantBarGuard.h -- the keyboard's shortcut bar has its two button bars before UIKit pins the floating pill to them.
// The crash (Settings in a half-width window, iPadOS 17.5.1, 21 Dec: floating keyboard up in the Search field, then a hardware keyboard attached;
// 3 of 3), read in Apple's code of 17.5.1 (21F90); 15.6.1, 16.7.7 and 18.5 have the same steps:
//  - TUISystemInputAssistantView makes its left and right button bars only the first time -setShowsButtonBarItemsInline: gets YES.
//  - UISystemInputAssistantViewController -_updateCenterViewWidthForInterfaceOrientation: gives NO while the placement of the window controller that
//    holds the bar is the floating keyboard or a step to or from it (also in emoji mode): the bars can be missing until another placement.
//  - A hardware keyboard turns the floating keyboard into the floating shortcut pill: -[UIInputViewSetPlacement_FloatingAssistantApplicator prepare]
//    gives the bar to TUIInputAssistantHostView with -setSystemInputAssistantView:, whose -updateInputAssistantBackdrop asks
//    constraintEqualToAnchor:[[bar leftButtonBar] leftAnchor]: nil anchor, NSInvalidArgumentException, the app is gone.
// Which window controller is asked depends on where the keyboard lives. Seen on 17.5.1 with a fresh Settings each time: gone in a half-width window
// beside another app; full screen and in an ordinary window it stayed. With this guard it stays there too, and is gone again with the guard off.
// The guard sits on that very call, -[TUIInputAssistantHostView setSystemInputAssistantView:]: if the bar given has no button bars (the state that
// throws), the bar's own setter builds them (YES) and is put back to the value it had (NO: bars there, hidden), what a docked keyboard earlier in
// the process leaves behind. UIKit shows them itself with its next update. A workaround for a defect in Apple's code, not a catch of the exception.
// Not on -[UIInputWindowControllerHostingItem inputAssistantHostView]: UIKit 17 asks for the pill host there also from -setInputAssistantView:, with
// the hardware keyboard on first, BEFORE the bar appears and gets its bars; building them there would touch a bar on the way that always works.
// That method only tells when TextInputUI's host class is there (UIKit loads it on demand): the hook on the host goes in with the first host.
// No timer, no layout forced, nothing at rest. Objective-C runtime only (no UIKit import).
#pragma once
#include <stdbool.h>
#include "InputFlowGuard.h"   // (MSBDInputFlowTypesMatch: a method's runtime type string against the expected one)

static inline bool MSBDAssistantBarsNeedBuild(bool hasLeft, bool hasRight) {
    return !hasLeft || !hasRight;
}

#ifdef __OBJC__
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

static id (*oMSBDAssistantHostView)(id, SEL);
static void (*oMSBDAssistantSetBar)(id, SEL, id);
static BOOL (*gMSBDAssistantBarsEnabledFn)(void);
static void (*gMSBDAssistantBarsNoteFn)(BOOL shownBefore);   // (debug builds: one line each time the bars were built)

static BOOL MSBDAssistantBarsHas(Class c, const char *sel, const char *ret, const char *args) {
    Method m = c ? class_getInstanceMethod(c, sel_registerName(sel)) : NULL;
    return m && MSBDInputFlowTypesMatch(method_getTypeEncoding(m), ret, args);
}
static void MSBDAssistantBarsEnsure(id bar) {   // (main thread; called once per pill host and bar, so the types are simply asked each time)
    Class c = object_getClass(bar);
    if (!MSBDAssistantBarsHas(c, "leftButtonBar", "@", "@:") || !MSBDAssistantBarsHas(c, "rightButtonBar", "@", "@:")
        || !MSBDAssistantBarsHas(c, "showsButtonBarItemsInline", "B", "@:") || !MSBDAssistantBarsHas(c, "setShowsButtonBarItemsInline:", "v", "@:B")) return;
    id left = ((id (*)(id, SEL))objc_msgSend)(bar, sel_registerName("leftButtonBar"));
    id right = ((id (*)(id, SEL))objc_msgSend)(bar, sel_registerName("rightButtonBar"));
    if (!MSBDAssistantBarsNeedBuild(left != nil, right != nil)) return;
    SEL sSet = sel_registerName("setShowsButtonBarItemsInline:");
    BOOL shown = ((BOOL (*)(id, SEL))objc_msgSend)(bar, sel_registerName("showsButtonBarItemsInline"));
    void (*set)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))objc_msgSend;
    if (shown) set(bar, sSet, NO);    // (the setter does nothing for the value it already has)
    set(bar, sSet, YES);
    if (!shown) set(bar, sSet, NO);
    if (gMSBDAssistantBarsNoteFn) gMSBDAssistantBarsNoteFn(shown);
}
static void hMSBDAssistantSetBar(id self, SEL _cmd, id bar) {
    if (bar && [NSThread isMainThread] && (!gMSBDAssistantBarsEnabledFn || gMSBDAssistantBarsEnabledFn())) MSBDAssistantBarsEnsure(bar);
    oMSBDAssistantSetBar(self, _cmd, bar);
}
static id hMSBDAssistantHostView(id self, SEL _cmd) {
    id host = oMSBDAssistantHostView(self, _cmd);
    static BOOL tried = NO;
    if (!tried && host && [NSThread isMainThread]) {   // the first pill host of this process: its class is there now, before UIKit gives it the bar
        tried = YES;
        Class c = object_getClass(host);
        if (MSBDAssistantBarsHas(c, "setSystemInputAssistantView:", "v", "@:@"))
            MSHookMessageEx(c, sel_registerName("setSystemInputAssistantView:"), (IMP)hMSBDAssistantSetBar, (IMP *)&oMSBDAssistantSetBar);
    }
    return host;
}
static inline BOOL MSBDAssistantBarGuardInstall(Class hostingItemClass, BOOL (*enabledFn)(void), void (*noteFn)(BOOL)) {
    if (oMSBDAssistantHostView) return YES;
    if (!MSBDAssistantBarsHas(hostingItemClass, "inputAssistantHostView", "@", "@:")) return NO;
    gMSBDAssistantBarsEnabledFn = enabledFn;
    gMSBDAssistantBarsNoteFn = noteFn;
    MSHookMessageEx(hostingItemClass, sel_registerName("inputAssistantHostView"), (IMP)hMSBDAssistantHostView, (IMP *)&oMSBDAssistantHostView);
    return oMSBDAssistantHostView != NULL;
}
#endif
