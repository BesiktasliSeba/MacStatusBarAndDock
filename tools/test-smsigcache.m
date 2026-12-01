// test-smsigcache.m -- Mac test of SMEngineAPI.h's value-keyed O(1) signature cache and stack DMSMNormEncoding/DMSMExpect (1.8.9.3).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#include <pthread.h>
#include <stdio.h>

typedef struct { CGSize normalizedSize; CGRect referenceBounds; long long type; } DMSMAttributedSize;

static int gAPIFailCount = 0;
static void DMSMAPIFail(NSString *what, NSString *why) { (void)what; (void)why; gAPIFailCount++; }

static int gUncachedLookups = 0;
static const char *CountedGetTypeEncoding(Method m) {
    gUncachedLookups++;
    return method_getTypeEncoding(m);
}
#define method_getTypeEncoding CountedGetTypeEncoding
#include SMSIG_INC
#undef method_getTypeEncoding

@interface SigTestTarget : NSObject
- (unsigned long long)u64Val;
- (CGRect)boxForPoint:(CGPoint)pt flag:(BOOL)f block:(void (^)(void))blk;
@end
@implementation SigTestTarget
- (unsigned long long)u64Val { return 7; }
- (CGRect)boxForPoint:(CGPoint)pt flag:(BOOL)f block:(void (^)(void))blk { (void)pt; (void)f; (void)blk; return CGRectZero; }
@end

static int fails = 0;
static void Check(int ok, const char *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
    if (!ok) fails = 1;
}

typedef struct { SigTestTarget *target; int ok; } BgArg;
static void *BgRunner(void *p) {
    BgArg *a = (BgArg *)p;
    @autoreleasepool {
        a->ok = DMSMSigOK(a->target, @selector(u64Val), DMSMExpect(@encode(unsigned long long), NULL), "bg") ? 1 : 0;
    }
    return NULL;
}

int main(void) {
    @autoreleasepool {
        SigTestTarget *t = [SigTestTarget new];

        // 1. Normalization parity (struct names, offsets, qualifiers, blocks "@?" -> "@")
        Method boxM = class_getInstanceMethod([SigTestTarget class], @selector(boxForPoint:flag:block:));
        Check([DMSMNormEncoding(method_getTypeEncoding(boxM))
               isEqualToString:DMSMExpect(@encode(CGRect), @encode(CGPoint), @encode(BOOL), @encode(void (^)(void)), NULL)],
              "DMSMNormEncoding and DMSMExpect match complex struct + BOOL + block encoding");

        // 2. Heap-allocated distinct NSString instances across autoreleasepool drains hit the value-keyed cache
        gUncachedLookups = 0;
        for (int i = 0; i < 50; i++) {
            @autoreleasepool {
                // Force distinct heap NSString pointers (> tagged pointer length) on every iteration
                NSString *want = [NSMutableString stringWithString:DMSMExpect(@encode(CGRect), @encode(CGPoint), @encode(BOOL), @encode(id), NULL)];
                if (!DMSMSigOK(t, @selector(boxForPoint:flag:block:), want, "box")) fails = 1;
            }
        }
        Check(gUncachedLookups == 1, "50 calls with fresh heap NSString want pointers across autoreleasepool drains miss only once (100% hit rate after first)");

        // 3. Wrong signature (both different-length and same-length 'q@:' vs 'Q@:') on cached (Class, SEL) MUST NOT false-hit!
        Check(DMSMSigOK(t, @selector(u64Val), DMSMExpect(@encode(unsigned long long), NULL), "u64OK") == YES, "u64Val matches unsigned long long");
        gAPIFailCount = 0;
        @autoreleasepool {
            NSString *wrongWant = [NSMutableString stringWithString:DMSMExpect(@encode(CGPoint), @encode(CGPoint), @encode(BOOL), @encode(id), NULL)];
            BOOL bad1 = DMSMSigOK(t, @selector(boxForPoint:flag:block:), wrongWant, "boxWrong");
            BOOL bad2 = DMSMSigOK(t, @selector(u64Val), DMSMExpect(@encode(long long), NULL), "u64SignedWrong");
            Check(!bad1 && !bad2 && gAPIFailCount == 2, "mismatched want signatures (including same-length q@: vs Q@:) return NO and record DMSMAPIFail");
        }

        // 4. Nil want ("any signature as long as selector responds") cached distinctly from non-nil want
        Check(DMSMSigOK(t, @selector(u64Val), nil, "nilWant") == YES, "want == nil succeeds when selector responds");
        Check(DMSMSigOK(t, NSSelectorFromString(@"doesNotExistAtAll"), nil, "missing") == NO, "missing selector returns NO");

        // 5. > 128 distinct selectors (160 selectors) all fit in 512-slot table with 0 misses on second pass
        SEL sels[160];
        for (int i = 0; i < 160; i++) {
            char nm[32];
            snprintf(nm, sizeof nm, "dynMethod_%d", i);
            sels[i] = sel_registerName(nm);
            class_addMethod([SigTestTarget class], sels[i], imp_implementationWithBlock(^unsigned long long(id self){ (void)self; return 1ULL; }), "Q16@0:8");
        }
        for (int i = 0; i < 160; i++) {
            @autoreleasepool {
                (void)DMSMSigOK(t, sels[i], DMSMExpect(@encode(unsigned long long), NULL), "warm160");
            }
        }
        gUncachedLookups = 0;
        int ok160 = 0;
        for (int i = 0; i < 160; i++) {
            @autoreleasepool {
                if (DMSMSigOK(t, sels[i], DMSMExpect(@encode(unsigned long long), NULL), "hit160")) ok160++;
            }
        }
        Check(ok160 == 160 && gUncachedLookups == 0, "160 distinct selectors (> old 128 cap) achieve 160/160 hits and 0 uncached lookups");

        // 6. Background thread stays uncached (no data race with main-thread table)
        BgArg bg = { t, 0 };
        pthread_t th;
        pthread_create(&th, NULL, BgRunner, &bg);
        pthread_join(th, NULL);
        Check(bg.ok == 1, "off-main-thread DMSMSigOK runs uncached and returns accurate result");
    }
    return fails ? 1 : 0;
}
