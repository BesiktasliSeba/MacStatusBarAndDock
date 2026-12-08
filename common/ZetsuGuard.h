// ZetsuGuard.h -- MacStatusBar&Dock: a narrow WORKAROUND for a use-after-free inside Zetsu (jp.dcsyhi.zetsu 1.6.6), not a fix of ours (by
// design: guarded on our side, narrow, named as a workaround). 1.8.9.6 rebuild; the 1.5.0 guard watched the wrong object and never wrapped.
//
// What Zetsu does (read from its binary, 1.6.6, both slices: arm64 UUID 6B98C0C5 = the iPadOS 17.5 crash of 5 Dec, arm64e BFAC898D = the
// iPadOS 15 crashes of 13 Oct):
//  - it hooks -[SBReusableSnapshotItemContainer setContentView:] (the App Switcher's card container, a UIView) and, every time that runs, registers
//    an observer of its own "CloseSwitcherRemoveAlert" notification on the default center (queue: the main queue) and drops the token, so the
//    observer is never removed;
//  - the observer's block captures that container as its ONE captured word, NOT retained (no copy / dispose helpers: descriptor size 0x28), and
//    sends it -alertController (a property Zetsu adds to the class), then -dismissViewControllerAnimated:completion: and -setAlertController:;
//  - Zetsu posts the notification from its hooks at the start of every layout transition (rotation, app launch, Home).
// So once SpringBoard frees a card container (a card swiped away, the switcher or the multitasking shelf rebuilt, a quit's card purge), the next
// layout transition messages freed memory: SIGSEGV in objc_msgSend at Zetsu+0xbc80 (arm64) / +0xc328 (arm64e) -> Safe Mode.
//
// The guard (Zetsu as the engine only; installed by MSBDLegacyEngines.x on NSNotificationCenter's -addObserverForName:object:queue:usingBlock:):
// a block registered for that name is wrapped only when ALL of these hold, else it is left exactly as it is --
//  1. its code (invoke) lies in an image named Zetsu.dylib (dladdr, PAC bits stripped);
//  2. its shape is Zetsu's: one captured word, no copy / dispose helpers (an unretained capture: nothing else can dangle like this);
//  3. that word is the start of a live heap block as big as an instance of the card class and is an instance of that class or a subclass
//     (malloc_size first: nothing that is not a live allocation is ever read; the class is compared by pointer).
// The wrapper does not change what Zetsu's block does while the card lives. A small sentinel object is attached to the card (an associated object);
// the runtime releases it while the card is destroyed, before its memory is freed, so its -dealloc marks the wrapper dead at that moment: from then
// on the wrapper never calls Zetsu's block (the use-after-free), and on the main queue it removes the observer from the center (Zetsu's leak of one
// observer per -setContentView: goes with the card). No SpringBoard method is hooked or replaced; no weak reference is formed to the card.
// Plain Foundation and the Objective-C runtime: the Mac test tools/test-zetsuguard.m runs it with stand-in classes (ASan + UBSan, made-to-fail copies).
// Included by ONE file of the tweak (MSBDLegacyEngines.x): it defines two small classes.
#pragma once
#if !__has_feature(objc_arc)
#error "ZetsuGuard.h needs ARC (-fobjc-arc)"
#endif
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <malloc/malloc.h>
#include <stdatomic.h>
#include <string.h>
#if __has_feature(ptrauth_calls)
#include <ptrauth.h>
#endif

// Rule B hold switch (1.8.9.6): 0 = held, nothing is hooked or wrapped (MSBDLegacyEngines.x installs nothing; 1.8.9.5 behaviour, whose guard never
// wrapped this observer).
#ifndef MSBD_ZETSU_GUARD_SHIPPED
#define MSBD_ZETSU_GUARD_SHIPPED 1
#endif
// Debug log hook: the including file maps it to its log (MSBDLegacyEngines.x: DMLog, compiled out of release builds); silent otherwise.
#ifndef MSBD_ZG_LOG
#define MSBD_ZG_LOG(...) do { } while (0)
#endif

static NSString *const kMSBDZetsuRemoveAlertNote = @"CloseSwitcherRemoveAlert";
static const char *const kMSBDZetsuImageName = "Zetsu.dylib";
static const char *const kMSBDZetsuCardClassName = "SBReusableSnapshotItemContainer";

// ---- block literal reading (only the block's own memory; its words are compared, never dereferenced here) ----
// struct Block_layout { void *isa; int32_t flags; int32_t reserved; void *invoke; struct Block_descriptor *descriptor; ...captured variables }
typedef struct { void *isa; int32_t flags; int32_t reserved; const void *invoke; const void *descriptor; } MSBDBlockHead;
enum { kMSBDBlockHasCopyDispose = 1 << 25 };
static const size_t kMSBDBlockFirstCapture = sizeof(MSBDBlockHead);

static inline const void *MSBDBlockDescriptor(id block) {
    if (!block) return NULL;
    const void *d = ((const MSBDBlockHead *)(__bridge const void *)block)->descriptor;
#if __has_feature(ptrauth_calls)
    d = ptrauth_strip(d, ptrauth_key_asda);   // (descriptor pointers may be signed on arm64e)
#endif
    return d;
}
// The block's size from its descriptor (struct Block_descriptor { uintptr_t reserved; uintptr_t size; ... }); 0 when it has none.
static inline uintptr_t MSBDBlockSize(id block) {
    const void *d = MSBDBlockDescriptor(block);
    return d ? ((const uintptr_t *)d)[1] : 0;
}
// The pointer-sized words a block keeps in its captured variables (everything after its descriptor), at most max of them; 0 when it has none.
static inline NSUInteger MSBDBlockCaptureWords(id block, const void **out, NSUInteger max) {
    if (!block || !out || !max) return 0;
    uintptr_t size = MSBDBlockSize(block);
    if (size < kMSBDBlockFirstCapture + sizeof(void *) || size > 1024) return 0;   // (no capture; or not a size a block literal has: nothing read)
    const uint8_t *b = (const uint8_t *)(__bridge const void *)block;
    NSUInteger n = 0;
    for (size_t o = kMSBDBlockFirstCapture; o + sizeof(void *) <= size && n < max; o += sizeof(void *)) out[n++] = *(const void *const *)(b + o);
    return n;
}
// Where the block's code lies: the file name (last path component) of its image, compared with imageName. NO when unknown.
static inline BOOL MSBDBlockCodeInImage(id block, const char *imageName) {
    if (!block || !imageName) return NO;
    const void *invoke = ((const MSBDBlockHead *)(__bridge const void *)block)->invoke;
#if __has_feature(ptrauth_calls)
    invoke = ptrauth_strip(invoke, ptrauth_key_function_pointer);
#endif
    Dl_info di;
    if (!invoke || !dladdr(invoke, &di) || !di.dli_fname) return NO;
    const char *slash = strrchr(di.dli_fname, '/');
    return strcmp(slash ? slash + 1 : di.dli_fname, imageName) == 0;
}

// Is word a live instance of cls (or of a subclass)? Never reads anything that is not the start of a live heap allocation at least as big as an
// instance of cls; the object's class is compared by pointer; a superclass is only looked up from a class that is readable memory (a class of a
// loaded image, or a heap-made one such as KVO's).
static inline BOOL MSBDWordIsInstanceOf(const void *word, Class cls) {
    uintptr_t p = (uintptr_t)word;
    if (!p || !cls || (p & (sizeof(void *) - 1))) return NO;
#if __LP64__
    if (p >> 63) return NO;   // (a tagged pointer: no heap object)
#endif
    size_t have = malloc_size(word), need = class_getInstanceSize(cls);
    if (have < sizeof(void *) || have < need) return NO;   // (not the start of a live allocation, or too small for such an object)
    if (*(const uintptr_t *)word == 0) return NO;   // (no isa)
    Class c = object_getClass((__bridge id)word);   // (decodes the isa word; nothing behind it is read)
    for (int depth = 0; c && depth < 64; depth++) {
        if (c == cls) return YES;
        Dl_info di;
        const void *cp = (__bridge const void *)c;
        if (!(dladdr(cp, &di) && di.dli_fbase) && malloc_size(cp) == 0) return NO;
        c = class_getSuperclass(c);
    }
    return NO;
}

// ---- the wrapper ----
typedef NS_ENUM(int, MSBDZetsuGuardResult) {
    kMSBDZGWrapped = 0,     // wrapped (runs only while its card lives)
    kMSBDZGNotZetsu,        // its code is not in Zetsu.dylib
    kMSBDZGShape,           // not Zetsu's shape (capture count, copy / dispose helpers)
    kMSBDZGNotCard,         // its captured word is not a live card container
    kMSBDZGNone,            // no block / no card class
};
static atomic_long gMSBDZetsuWrappedCount, gMSBDZetsuSkippedCount, gMSBDZetsuDetachedCount;
@class MSBDZetsuGuardBox;
static NSHashTable *gMSBDZetsuHosts;   // (the live guard boxes, weakly: one per wrapped observer; debug trigger zhosts)

@interface MSBDZetsuGuardBox : NSObject {
@public
    _Atomic(int) _dead;                      // (set when the card is destroyed, before its memory is freed)
    _Atomic(int) _detached;
    const void *_card;                       // (the card's address, for logs only: never dereferenced)
    Class _cardClass;                        // (its class when wrapped, for logs only)
    void (^_original)(NSNotification *);     // (Zetsu's block, copied)
    NSNotificationCenter *_center;           // (set once registered. The center keeps the token until it is removed, the token keeps the wrapper,
    id _token;                               //  the wrapper keeps this box: msbd_detach removes the token and lets go of both, which ends that loop)
}
@end
@implementation MSBDZetsuGuardBox
// The observer out of the center (main queue only; never from inside dealloc or a notification callout).
- (void)msbd_detach {
    if (!_token || atomic_exchange(&_detached, 1)) return;
    NSNotificationCenter *center = _center; id token = _token;
    _center = nil; _token = nil; _original = nil;
    [center removeObserver:token];
    atomic_fetch_add(&gMSBDZetsuDetachedCount, 1);
    MSBD_ZG_LOG([NSString stringWithFormat:@"[zetsu] its observer for card %p (%s) removed: the card is gone", _card, _cardClass ? class_getName(_cardClass) : "?"]);
}
- (void)msbd_cardGone {
    atomic_store(&_dead, 1);
    MSBDZetsuGuardBox *box = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [box msbd_detach]; });   // (not registered yet: MSBDZetsuGuardRegistered removes it then)
}
#if DEBUG
- (NSString *)description {
    return [NSString stringWithFormat:@"card %p (%s) %s%s", _card, _cardClass ? class_getName(_cardClass) : "?", atomic_load(&_dead) ? "gone" : "live",
        atomic_load(&_detached) ? ", observer removed" : ""];
}
#endif
@end
// Attached to the card (associated, retained by it): released while the card is destroyed (objc_destructInstance), before its memory is freed.
@interface MSBDZetsuGuardSentinel : NSObject {
@public
    MSBDZetsuGuardBox *_box;
}
@end
@implementation MSBDZetsuGuardSentinel
- (void)dealloc { [_box msbd_cardGone]; }
@end

// Wraps Zetsu's observer block; *outWrapped (and *outBox) are set only for kMSBDZGWrapped. cardClass: the card container class (the test passes a
// stand-in); imageName: Zetsu's image file name (the test passes its own executable's).
static inline MSBDZetsuGuardResult MSBDZetsuGuardBlock(id block, Class cardClass, const char *imageName, id *outWrapped, MSBDZetsuGuardBox **outBox) {
    if (outWrapped) *outWrapped = nil;
    if (outBox) *outBox = nil;
    if (!block || !cardClass) return kMSBDZGNone;
    if (!MSBDBlockCodeInImage(block, imageName)) return kMSBDZGNotZetsu;
    const MSBDBlockHead *head = (const MSBDBlockHead *)(__bridge const void *)block;
    if ((head->flags & kMSBDBlockHasCopyDispose) || MSBDBlockSize(block) != kMSBDBlockFirstCapture + sizeof(void *)) return kMSBDZGShape;
    const void *word = NULL;
    if (MSBDBlockCaptureWords(block, &word, 1) != 1) return kMSBDZGShape;
    if (!MSBDWordIsInstanceOf(word, cardClass)) return kMSBDZGNotCard;
    id card = (__bridge id)word;   // (a live card: Zetsu registers from inside its -setContentView:)
    MSBDZetsuGuardBox *box = [MSBDZetsuGuardBox new];
    box->_card = word;
    box->_cardClass = object_getClass(card);
    box->_original = [block copy];
    MSBDZetsuGuardSentinel *sentinel = [MSBDZetsuGuardSentinel new];
    sentinel->_box = box;
    objc_setAssociatedObject(card, (__bridge const void *)sentinel, sentinel, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (its own key: one per observer)
    card = nil;
    void (^wrapped)(NSNotification *) = ^(NSNotification *note) {
        if (atomic_load(&box->_dead)) {   // (the card is gone: Zetsu's block would message freed memory)
            atomic_fetch_add(&gMSBDZetsuSkippedCount, 1);
            MSBD_ZG_LOG([NSString stringWithFormat:@"[zetsu] %@ for a card that is gone (%p): Zetsu's observer skipped", note.name, box->_card]);
            return;
        }
        void (^original)(NSNotification *) = box->_original;
        if (original) original(note);
    };
    if (!gMSBDZetsuHosts) gMSBDZetsuHosts = [NSHashTable weakObjectsHashTable];
    [gMSBDZetsuHosts addObject:box];
    atomic_fetch_add(&gMSBDZetsuWrappedCount, 1);
    if (outWrapped) *outWrapped = [wrapped copy];
    if (outBox) *outBox = box;
    return kMSBDZGWrapped;
}
// After the center registered the wrapper: the token to remove later (the center keeps it until then). If the card already went, removed now.
static inline void MSBDZetsuGuardRegistered(MSBDZetsuGuardBox *box, NSNotificationCenter *center, id token) {
    if (!box || !center || !token) return;
    box->_center = center;
    box->_token = token;
    if (atomic_load(&box->_dead)) dispatch_async(dispatch_get_main_queue(), ^{ [box msbd_detach]; });
}
// The counts so far (debug trigger zhosts, the Mac test).
static inline void MSBDZetsuGuardCounts(long *wrapped, long *skipped, long *detached) {
    if (wrapped) *wrapped = atomic_load(&gMSBDZetsuWrappedCount);
    if (skipped) *skipped = atomic_load(&gMSBDZetsuSkippedCount);
    if (detached) *detached = atomic_load(&gMSBDZetsuDetachedCount);
}
static inline const char *MSBDZetsuGuardResultText(MSBDZetsuGuardResult r) {
    switch (r) {
        case kMSBDZGWrapped: return "wrapped (runs only while its card lives)";
        case kMSBDZGNotZetsu: return "left as it is (its code is not Zetsu's)";
        case kMSBDZGShape: return "left as it is (not the block shape of Zetsu 1.6.6)";
        case kMSBDZGNotCard: return "left as it is (no live card container captured)";
        default: return "left as it is";
    }
}
