// MemoryPressure.h -- unified process-wide memory-pressure purge bus + debounced libmalloc heap relief (1.8.9.3).
// One lazy DISPATCH_SOURCE_TYPE_MEMORYPRESSURE (WARN | CRITICAL) + UIApplicationDidReceiveMemoryWarningNotification
// listener per dylib image, zero timers at rest, thread-safe registration, main-queue handler execution, and
// malloc_zone_pressure_relief(NULL, 0) on pressure or 2 s after bursty popovers/windows close.
#pragma once
#define MSBD_HAS_MEMORY_PRESSURE 1
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dispatch/dispatch.h>
#include <malloc/malloc.h>
#include <os/lock.h>
#include <pthread.h>

typedef void (^MSBDMemoryPressureBlock)(void);

typedef struct {
    os_unfair_lock lock;
    NSMutableArray<MSBDMemoryPressureBlock> *handlers;
    dispatch_source_t source;
    id noteObserver;
    BOOL started;
    BOOL reclaimPending;
} MSBDMemoryPressureState;

static inline MSBDMemoryPressureState *MSBDMemoryPressureShared(void) {
    static MSBDMemoryPressureState st = { OS_UNFAIR_LOCK_INIT, nil, nil, nil, NO, NO };
    return &st;
}

static inline void MSBDRunMemoryPressurePurgeNow(void) {
    MSBDMemoryPressureState *st = MSBDMemoryPressureShared();
    os_unfair_lock_lock(&st->lock);
    NSArray<MSBDMemoryPressureBlock> *copy = [st->handlers copy];
    os_unfair_lock_unlock(&st->lock);
    void (^runAll)(void) = ^{
        for (MSBDMemoryPressureBlock b in copy) b();
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            malloc_zone_pressure_relief(NULL, 0);
        });
    };
    if (pthread_main_np() != 0) runAll();
    else dispatch_async(dispatch_get_main_queue(), runAll);
}

static inline void MSBDOnMemoryPressure(MSBDMemoryPressureBlock handler) {
    if (!handler) return;
    MSBDMemoryPressureState *st = MSBDMemoryPressureShared();
    BOOL needStart = NO;
    os_unfair_lock_lock(&st->lock);
    if (!st->handlers) st->handlers = [NSMutableArray array];
    [st->handlers addObject:[handler copy]];
    if (!st->started) { st->started = YES; needStart = YES; }
    os_unfair_lock_unlock(&st->lock);
    if (!needStart) return;

    dispatch_source_t src = dispatch_source_create(
        DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
        DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL,
        dispatch_get_main_queue()
    );
    if (src) {
        dispatch_source_set_event_handler(src, ^{ MSBDRunMemoryPressurePurgeNow(); });
        dispatch_resume(src);
    }
    id obs = [[NSNotificationCenter defaultCenter] addObserverForName:@"UIApplicationDidReceiveMemoryWarningNotification"
                                                               object:nil
                                                                queue:[NSOperationQueue mainQueue]
                                                           usingBlock:^(NSNotification *note) {
        (void)note;
        MSBDRunMemoryPressurePurgeNow();
    }];
    os_unfair_lock_lock(&st->lock);
    st->source = src;
    st->noteObserver = obs;
    os_unfair_lock_unlock(&st->lock);
}

// Coalesced post-close heap relief: returns unused libmalloc magazine pages to XNU 2 s after a bursty UI closes.
static inline void MSBDReclaimHeapSoon(void) {
    MSBDMemoryPressureState *st = MSBDMemoryPressureShared();
    os_unfair_lock_lock(&st->lock);
    if (st->reclaimPending) { os_unfair_lock_unlock(&st->lock); return; }
    st->reclaimPending = YES;
    os_unfair_lock_unlock(&st->lock);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        malloc_zone_pressure_relief(NULL, 0);
        MSBDMemoryPressureState *s = MSBDMemoryPressureShared();
        os_unfair_lock_lock(&s->lock);
        s->reclaimPending = NO;
        os_unfair_lock_unlock(&s->lock);
    });
}

// Strict byte- and count-bounded NSCache: Apple's base NSCache treats totalCostLimit and countLimit as soft hints
// that can grow past their cap until kernel pressure arrives; MSBDBoundedCache enforces both limits deterministically
// on every insert (thread-safe across background thumbnail decode queues).
static inline NSCache *MSBDMakeBoundedCache(NSUInteger countCap, NSUInteger byteCap) {
    static Class cls = Nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cls = objc_lookUpClass("MSBDBoundedCache");
        if (!cls) {
            cls = objc_allocateClassPair([NSCache class], "MSBDBoundedCache", 0);
            if (cls) {
                static const void *kLockKey = &kLockKey, *kOrderKey = &kOrderKey, *kCostsKey = &kCostsKey, *kTotalKey = &kTotalKey;
                IMP setCostIMP = imp_implementationWithBlock(^(NSCache *self, id obj, id key, NSUInteger cost) {
                    if (!obj || !key) return;
                    struct objc_super sup = { self, [NSCache class] };
                    ((void (*)(struct objc_super *, SEL, id, id, NSUInteger))objc_msgSendSuper)(&sup, @selector(setObject:forKey:cost:), obj, key, cost);
                    @synchronized (self) {
                        NSMutableArray *order = objc_getAssociatedObject(self, kOrderKey);
                        NSMutableDictionary *costs = objc_getAssociatedObject(self, kCostsKey);
                        if (!order) { order = [NSMutableArray array]; objc_setAssociatedObject(self, kOrderKey, order, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
                        if (!costs) { costs = [NSMutableDictionary dictionary]; objc_setAssociatedObject(self, kCostsKey, costs, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
                        NSUInteger total = [objc_getAssociatedObject(self, kTotalKey) unsignedIntegerValue];
                        NSNumber *oldCost = costs[key];
                        if (oldCost) {
                            total = total >= oldCost.unsignedIntegerValue ? total - oldCost.unsignedIntegerValue : 0;
                            [order removeObject:key];
                        }
                        [order addObject:key];
                        costs[key] = @(cost);
                        total += cost;
                        NSUInteger cLim = self.countLimit, bLim = self.totalCostLimit;
                        while (order.count > 0 && ((cLim > 0 && order.count > cLim) || (bLim > 0 && total > bLim))) {
                            id victim = order.firstObject;
                            NSUInteger vc = [costs[victim] unsignedIntegerValue];
                            [order removeObjectAtIndex:0];
                            [costs removeObjectForKey:victim];
                            total = total >= vc ? total - vc : 0;
                            struct objc_super rsup = { self, [NSCache class] };
                            ((void (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(&rsup, @selector(removeObjectForKey:), victim);
                        }
                        objc_setAssociatedObject(self, kTotalKey, @(total), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    }
                    (void)kLockKey;
                });
                IMP remAllIMP = imp_implementationWithBlock(^(NSCache *self) {
                    @synchronized (self) {
                        NSMutableArray *order = objc_getAssociatedObject(self, kOrderKey);
                        NSMutableDictionary *costs = objc_getAssociatedObject(self, kCostsKey);
                        [order removeAllObjects];
                        [costs removeAllObjects];
                        objc_setAssociatedObject(self, kTotalKey, @0, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    }
                    struct objc_super sup = { self, [NSCache class] };
                    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, @selector(removeAllObjects));
                });
                class_addMethod(cls, @selector(setObject:forKey:cost:), setCostIMP, "v@:@@Q");
                class_addMethod(cls, @selector(removeAllObjects), remAllIMP, "v@:");
                objc_registerClassPair(cls);
            }
        }
    });
    NSCache *c = cls ? [cls new] : [NSCache new];
    c.countLimit = countCap;
    c.totalCostLimit = byteCap;
    MSBDOnMemoryPressure(^{ [c removeAllObjects]; });
    return c;
}
