// SceneFollow.h -- an app opened on another display takes its scene along (iPadOS 16; MSBDWindowCore.x's SceneFollow group). The Mac test
// (tools/test-scenefollow.sh) runs this very code.
// SpringBoard 16 keeps one scene manager for each display. When an app's window goes to another display, the transition
// (-[SBToAppsWorkspaceTransaction transaction:performTransitionWithCompletion:]) asks the handles of the apps it opens for their scenes, looks for the
// manager that holds these scenes and has it move them (-[SBSceneManager moveScene:toSceneManager:]). The handle comes from the display the app goes to.
// One that display never had is made new and finds the running scene; one it has from an earlier visit was emptied when that visit's scene ended, and is
// given out as it is as long as anything still holds it. An empty handle names no scene, so nothing is moved: the scene stays with the old display's
// manager while its settings name the new one. At the scene's end the new display's manager is asked for it, its handle is not that scene's, and
// "Scene destroyed did not match the scene being tracked" (SBSceneHandle) ends SpringBoard: an app moved to a TV and quit, for the second time (593).
// So, before SpringBoard's own step: when a handle of this transition is empty while another display's manager holds a running scene with the handle's
// own identifier, that scene is moved by SpringBoard's own call, which fills the handle too. The other apps of the same transition go along then, by the
// same call: SpringBoard has EVERY scene of the transition moved by the first other manager that holds one of them, the ones already moved as well
// (two apps at once, one of them there for the first time). With all of them there it finds none and moves nothing. No empty handle: all is
// SpringBoard's, and so is an app that does not run, and everything with one display. A manager that is no longer valid (its display was unplugged and
// nothing held it) takes no scene: -[SBSceneManager _addScene:] ends SpringBoard there. iPadOS 17 and 18 move by the scene's identity, 15 has no
// such call: the group stays out there.
#ifndef MSBD_SCENE_FOLLOW_H
#define MSBD_SCENE_FOLLOW_H
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "../common/HookTypes.h"

static BOOL MSBDSceneFollowHas(id o, const char *sel, const char *types) {   // (o has that method with these types; types bare, see HookTypes.h)
    Method m = o ? class_getInstanceMethod(object_getClass(o), sel_registerName(sel)) : NULL;
    char bare[96];
    return m && MSBDHookBareTypes(method_getTypeEncoding(m), bare, sizeof bare) && !strcmp(bare, types);
}
static id MSBDSceneFollowGet(id o, const char *sel) {   // (an object's object getter, nil when it has none)
    return MSBDSceneFollowHas(o, sel, "@@:") ? ((id (*)(id, SEL))objc_msgSend)(o, sel_registerName(sel)) : nil;
}
static BOOL MSBDSceneFollowEnded(id o) {   // (a scene or a display's manager that says it is no longer valid; one that can't say it is not)
    return MSBDSceneFollowHas(o, "isValid", "B@:") && !((BOOL (*)(id, SEL))objc_msgSend)(o, sel_registerName("isValid"));
}
// The scene with this identifier in one display's manager; *readable NO: its list is not of the type this is written for.
static id MSBDSceneFollowIn(id manager, NSString *identifier, BOOL *readable) {
    id scenes = MSBDSceneFollowGet(manager, "allScenes");
    *readable = [scenes isKindOfClass:[NSSet class]] || [scenes isKindOfClass:[NSArray class]];
    if (*readable) for (id scene in scenes) if ([MSBDSceneFollowGet(scene, "identifier") isEqual:identifier]) return scene;
    return nil;
}
// The scene with this identifier moved from the display's manager that holds it to the target; NO: no other one holds it, or the target has it.
static BOOL MSBDSceneFollowMove(NSArray *managers, id target, NSString *identifier, BOOL running) {
    BOOL readable;
    if (MSBDSceneFollowIn(target, identifier, &readable) || !readable) return NO;
    for (id manager in managers) {
        if ([manager isEqual:target]) continue;
        id scene = MSBDSceneFollowIn(manager, identifier, &readable);
        if (!scene || (running && MSBDSceneFollowEnded(scene)) || !MSBDSceneFollowHas(manager, "moveScene:toSceneManager:", "v@:@@")) continue;
        ((void (*)(id, SEL, id, id))objc_msgSend)(manager, sel_registerName("moveScene:toSceneManager:"), scene, target);
        return YES;
    }
    return NO;
}
// Before a transaction's step: the identifiers of the scenes moved to the transition's own display (nil: none, the usual case).
// Out of line: a crash in here is this code's, one in SpringBoard's step under our hook is not (tools/crashmap-rules.txt).
__attribute__((noinline)) static NSArray<NSString *> *MSBDSceneFollowBefore(id transaction, id layoutTransaction) {
    static BOOL moving = NO;   // (a move tells its observers first: a step that begins in there is SpringBoard's own)
    // (the transaction runs this step for the display the app leaves as well, as a transition of its own: its apps stay where they are)
    if (moving || !layoutTransaction || layoutTransaction != MSBDSceneFollowGet(transaction, "layoutTransaction")) return nil;
    id entities = MSBDSceneFollowGet(transaction, "toApplicationSceneEntities");
    if (![entities isKindOfClass:[NSSet class]] && ![entities isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray<NSString *> *empty = nil, *others = [NSMutableArray array];
    id target = nil, display = nil;
    for (id entity in entities) {
        id handle = MSBDSceneFollowGet(entity, "sceneHandle");
        NSString *identifier = MSBDSceneFollowGet(handle, "sceneIdentifier");
        if (!MSBDSceneFollowHas(handle, "sceneIfExists", "@@:") || ![identifier isKindOfClass:[NSString class]] || !identifier.length) continue;
        if (MSBDSceneFollowGet(handle, "sceneIfExists")) { [others addObject:identifier]; continue; }
        if (!target) {
            target = MSBDSceneFollowGet(MSBDSceneFollowGet(transaction, "windowScene"), "sceneManager");
            if (!target || MSBDSceneFollowEnded(target)) return nil;
            display = MSBDSceneFollowGet(target, "displayIdentity");
        }
        id its = MSBDSceneFollowGet(handle, "displayIdentity");   // (another display's handle would not be filled by the move)
        if (!its || !display || [its isEqual:display]) [(empty = empty ?: [NSMutableArray array]) addObject:identifier];
    }
    if (!empty) return nil;
    id coordinator = MSBDSceneFollowGet((id)objc_getClass("SBSceneManagerCoordinator"), "sharedInstance");
    if (!MSBDSceneFollowHas(coordinator, "enumerateSceneManagersWithBlock:", "v@:@")) return nil;
    NSMutableArray *managers = [NSMutableArray array];
    void (^each)(id) = ^(id manager) { if (manager) [managers addObject:manager]; };
    ((void (*)(id, SEL, id))objc_msgSend)(coordinator, sel_registerName("enumerateSceneManagersWithBlock:"), each);
    if (managers.count < 2) return nil;
    NSMutableArray<NSString *> *moved = nil;
    moving = YES;
    for (NSString *identifier in empty) if (MSBDSceneFollowMove(managers, target, identifier, YES)) [(moved = moved ?: [NSMutableArray array]) addObject:identifier];
    if (moved) for (NSString *identifier in others) if (MSBDSceneFollowMove(managers, target, identifier, NO)) [moved addObject:identifier];
    moving = NO;
    return moved;
}
// SpringBoard as this is written for: the step it hooks, and the managers' own call that moves a scene (16.x only).
static BOOL MSBDSceneFollowFits(void) {
    Class t = objc_getClass("SBToAppsWorkspaceTransaction"), m = objc_getClass("SBSceneManager");
    Method step = t ? class_getInstanceMethod(t, sel_registerName("transaction:performTransitionWithCompletion:")) : NULL;
    Method move = m ? class_getInstanceMethod(m, sel_registerName("moveScene:toSceneManager:")) : NULL;
    char a[96], b[96];
    return step && move && MSBDHookBareTypes(method_getTypeEncoding(step), a, sizeof a) && MSBDHookBareTypes(method_getTypeEncoding(move), b, sizeof b)
        && !strcmp(a, "v@:@@") && !strcmp(b, "v@:@@");
}
#endif
