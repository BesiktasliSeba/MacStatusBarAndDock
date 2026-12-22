// FolderPushGuard.h -- MacStatusBar&Dock 1.9.2: a narrow WORKAROUND for another tweak's defect, not a fix of ours.
// ClassicFolders 3 (3.6) replaces -[SBFolderController pushFolderIcon:location:animated:completion:]. For a category of the App Library it keeps
// the caller's completion block with a plain retain and runs it 0.1 s later. A retain does not move a block off its caller's stack, only a copy
// does. A finger's tap on a category hands over a block that was copied before, so nothing shows; a game controller's HOME button (iPadOS opens
// the App Library's games category for it, -[SBHLibraryViewController presentPodWithCategory:animated:completion:]) hands over a block that is
// still on the stack, as it may: 0.1 s later that memory is something else, and SpringBoard crashes in objc_retain, into Safe Mode.
// The guard: the completion is copied before the call goes on to whoever replaced the method. For a block that was copied already, or none, that
// changes nothing. Installed only where the method is not Apple's own any more, and only with the types it is known by; from the main queue's
// first turn (MSBDCoreInit.x), when every tweak's constructor has run, so that it is the outermost. Plain Objective-C runtime: the Mac test
// tools/test-folderpushguard.sh runs it with stand-ins of iPadOS and of the other tweak.
#pragma once
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <ptrauth.h>
#include <string.h>
#include "HookTypes.h"

#ifndef MSBD_FOLDER_PUSH_NOTE
#define MSBD_FOLDER_PUSH_NOTE(location, given, kept) do { } while (0)   // (a debug build's log line)
#endif
#ifndef MSBD_FOLDER_PUSH_APPLE
#define MSBD_FOLDER_PUSH_APPLE "/System/"   // (where Apple's own code is loaded from)
#endif

typedef NS_ENUM(int, MSBDFolderPushResult) {
    MSBDFolderPushNoMethod = 0,   // (no such class or method: nothing to do)
    MSBDFolderPushOtherTypes,     // (the method takes something else on this iPadOS: left alone)
    MSBDFolderPushApples,         // (nobody replaced it: left alone)
    MSBDFolderPushOn,             // (another tweak's: guarded)
};

static void (*gMSBDFolderPushNext)(id, SEL, id, id, BOOL, id);
static void MSBDFolderPushGuarded(id self, SEL _cmd, id icon, id location, BOOL animated, id completion) {
    id kept = [completion copy];   // (a block on the stack: its copy on the heap; one on the heap: itself, retained; nil: nil)
    MSBD_FOLDER_PUSH_NOTE(location, completion, kept);
    gMSBDFolderPushNext(self, _cmd, icon, location, animated, kept);
}
// Once per SpringBoard, on the main queue.
static __attribute__((noinline)) MSBDFolderPushResult MSBDFolderPushGuardInstall(void) {
    Class c = objc_getClass("SBFolderController");
    SEL sel = sel_registerName("pushFolderIcon:location:animated:completion:");
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m) return MSBDFolderPushNoMethod;
    char bare[32];
    if (!MSBDHookBareTypes(method_getTypeEncoding(m), bare, sizeof bare) || strcmp(bare, "v@:@@B@") != 0) return MSBDFolderPushOtherTypes;
    Dl_info at;
    const void *imp = ptrauth_strip((const void *)method_getImplementation(m), ptrauth_key_function_pointer);
    if (dladdr(imp, &at) && at.dli_fname && strncmp(at.dli_fname, MSBD_FOLDER_PUSH_APPLE, strlen(MSBD_FOLDER_PUSH_APPLE)) == 0) return MSBDFolderPushApples;
    MSHookMessageEx(c, sel, (IMP)MSBDFolderPushGuarded, (IMP *)&gMSBDFolderPushNext);
    return MSBDFolderPushOn;
}
static inline const char *MSBDFolderPushText(MSBDFolderPushResult r) {
    switch (r) {
        case MSBDFolderPushNoMethod: return "SpringBoard's folder push is not here: no guard";
        case MSBDFolderPushOtherTypes: return "SpringBoard's folder push takes other types here: no guard";
        case MSBDFolderPushApples: return "SpringBoard's folder push is Apple's own: no guard needed";
        case MSBDFolderPushOn: return "another tweak replaced SpringBoard's folder push: guarded (its completion is copied first)";
    }
    return "?";
}
