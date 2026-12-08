// Mac test of common/ZetsuGuard.h (1.8.9.6 rebuild): Zetsu 1.6.6's "CloseSwitcherRemoveAlert" observer, as read from its binary, keeps the
// App Switcher card container (SBReusableSnapshotItemContainer) it was registered for as its ONE captured word, unretained, and sends it
// -alertController at every layout transition. Here: a stand-in card class of that name; blocks of exactly that shape (one __unsafe_unretained
// capture: no copy / dispose helpers); a real NSNotificationCenter. The would-be use-after-free is caught without making it: the stand-in block
// first asks whether its card still lives (a list of live card addresses kept by the stand-in class) and counts a "UAF" when it does not
// (with -DZG_REAL_UAF it then messages the freed card too, for an AddressSanitizer run).
// Checks: wrapped while the card lives (Zetsu's block runs, the card messaged); after the card is freed the block never runs (also with a new card at
// the same address); the observer is removed from the center once the card went (the wrapper and its box are released); several observers per card;
// a card freed before the token came; a subclass and a KVO-made class of the card class; and every block left exactly as it is: code not in the
// named image, a second capture, a retained capture (copy / dispose helpers), no capture, and captured words that are no live card (another class,
// malloc'd C buffers, a tagged pointer, a stack address, a number, static data, NULL, a too-small heap block, a freed block).
#import "../common/ZetsuGuard.h"
#include <stdio.h>
#include <stdlib.h>
static int gFail = 0, gPass = 0;
#define CHECK(cond, what) do { if (cond) gPass++; else { gFail++; printf("FAIL: %s\n", what); } } while (0)

// ---- stand-ins ----
static const void *gLive[256];
static int gLiveN = 0;
static void LiveAdd(const void *p) { if (gLiveN < 256) gLive[gLiveN++] = p; }
static void LiveDel(const void *p) { for (int i = 0; i < gLiveN; i++) if (gLive[i] == p) { gLive[i] = gLive[--gLiveN]; return; } }
static BOOL LiveCard(const void *p) { for (int i = 0; i < gLiveN; i++) if (gLive[i] == p) return YES; return NO; }

@interface SBReusableSnapshotItemContainer : NSObject
@property (nonatomic) int calls;
@property (nonatomic) id alertThing;
- (id)alertController;
@end
@implementation SBReusableSnapshotItemContainer
- (instancetype)init { if ((self = [super init])) LiveAdd((__bridge const void *)self); return self; }
- (void)dealloc { LiveDel((__bridge const void *)self); }
- (id)alertController { self.calls++; return nil; }
@end
@interface SubCard : SBReusableSnapshotItemContainer @end   // (a subclass of the card class)
@implementation SubCard @end
@interface OtherThing : NSObject @property (nonatomic) int calls; @end
@implementation OtherThing @end

static int gRan = 0, gUAF = 0;
// Zetsu's block, as in its binary: one captured word (the card, unretained); sends it -alertController.
static void (^ZetsuBlock(SBReusableSnapshotItemContainer *card))(NSNotification *) {
    __unsafe_unretained SBReusableSnapshotItemContainer *raw = card;
    return ^(NSNotification *n) {
        gRan++;
        if (!LiveCard((__bridge const void *)raw)) {
            gUAF++;   // (Zetsu would message freed memory here)
#ifdef ZG_REAL_UAF
            [raw alertController];
#endif
            return;
        }
        [raw alertController];
    };
}
static const char *SelfImage(void) {
    Dl_info di;
    if (!dladdr((const void *)&SelfImage, &di) || !di.dli_fname) return "?";
    const char *s = strrchr(di.dli_fname, '/');
    return s ? s + 1 : di.dli_fname;
}
static void Drain(void) { for (int i = 0; i < 5; i++) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, false); }
// Registers block on nc the way MSBDLegacyEngines.x does; returns the result.
static MSBDZetsuGuardResult Register(NSNotificationCenter *nc, id block, const char *image, MSBDZetsuGuardBox *__strong *outBox, id *outToken) {
    id wrapped = nil; MSBDZetsuGuardBox *box = nil;
    MSBDZetsuGuardResult r = MSBDZetsuGuardBlock(block, [SBReusableSnapshotItemContainer class], image, &wrapped, &box);
    id token = [nc addObserverForName:kMSBDZetsuRemoveAlertNote object:nil queue:nil usingBlock:(r == kMSBDZGWrapped ? wrapped : block)];
    if (r == kMSBDZGWrapped) MSBDZetsuGuardRegistered(box, nc, token);
    if (outBox) *outBox = box;
    if (outToken) *outToken = token;
    return r;
}
static MSBDZetsuGuardResult Classify(id block, const char *image) {
    id wrapped = nil; MSBDZetsuGuardBox *box = nil;
    return MSBDZetsuGuardBlock(block, [SBReusableSnapshotItemContainer class], image, &wrapped, &box);
}

int main(void) {
    const char *me = SelfImage();
    long w0, s0, d0, w1, s1, d1;
    @autoreleasepool {
        NSNotificationCenter *nc = [NSNotificationCenter new];
        CHECK(sizeof(MSBDBlockHead) == 32, "block head is 32 bytes (isa, flags, reserved, invoke, descriptor)");
        // 1. The crash case: Zetsu's block for a card, the card freed, then a layout transition posts.
        __weak MSBDZetsuGuardBox *weakBox = nil;
        MSBDZetsuGuardCounts(&w0, &s0, &d0);
        @autoreleasepool {
            SBReusableSnapshotItemContainer *card = [SBReusableSnapshotItemContainer new];
            void (^zb)(NSNotification *) = ZetsuBlock(card);
            const MSBDBlockHead *h = (const MSBDBlockHead *)(__bridge const void *)zb;
            CHECK(!(h->flags & kMSBDBlockHasCopyDispose) && MSBDBlockSize(zb) == 40, "the stand-in block has Zetsu's shape (one word, no copy / dispose)");
            MSBDZetsuGuardBox *box = nil; id token = nil;
            CHECK(Register(nc, zb, me, &box, &token) == kMSBDZGWrapped, "Zetsu's card observer is wrapped");
            weakBox = box;
            CHECK(gMSBDZetsuHosts.allObjects.count == 1, "the box is listed (zhosts)");
            box = nil; token = nil; zb = nil;
            [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];
            CHECK(gRan == 1 && card.calls == 1 && gUAF == 0, "while the card lives Zetsu's block runs and messages it");
            [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];
            CHECK(gRan == 2 && card.calls == 2, "and again at the next transition");
            card = nil;   // (freed here: the sentinel marks the box dead)
        }
        CHECK(!LiveCard(NULL) && gLiveN == 0, "the card was freed");
        [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];   // (before the main queue ran: the observer is still registered)
        CHECK(gRan == 2 && gUAF == 0, "after the card was freed Zetsu's block does not run (no use-after-free)");
        MSBDZetsuGuardCounts(&w1, &s1, &d1);
        CHECK(w1 - w0 == 1 && s1 - s0 == 1, "counted: 1 wrapped, 1 skipped");
        SBReusableSnapshotItemContainer *again = [SBReusableSnapshotItemContainer new];   // (likely at the freed card's address)
        [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];
        CHECK(gRan == 2 && again.calls == 0, "a new card (even at the same address) is not messaged by the old observer");
        Drain();
        MSBDZetsuGuardCounts(&w1, &s1, &d1);
        CHECK(d1 - d0 == 1, "the observer was removed from the center on the main queue");
        CHECK(weakBox == nil, "the wrapper and its box were released (the center let go of the observer)");
        CHECK(gMSBDZetsuHosts.allObjects.count == 0, "nothing left in the box list");
        [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];
        CHECK(gRan == 2 && gUAF == 0, "later posts reach nothing of it");
        again = nil;

        // 2. Several observers for one card (each -setContentView: registers one): all wrapped, all removed when the card goes.
        MSBDZetsuGuardCounts(&w0, &s0, &d0);
        int ran0 = gRan;
        @autoreleasepool {
            SBReusableSnapshotItemContainer *card = [SBReusableSnapshotItemContainer new];
            for (int i = 0; i < 3; i++) CHECK(Register(nc, ZetsuBlock(card), me, NULL, NULL) == kMSBDZGWrapped, "each observer of one card is wrapped");
            [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];
            CHECK(gRan - ran0 == 3 && card.calls == 3, "all three run while the card lives");
            card = nil;
        }
        [nc postNotificationName:kMSBDZetsuRemoveAlertNote object:nil];
        Drain();
        MSBDZetsuGuardCounts(&w1, &s1, &d1);
        CHECK(gRan - ran0 == 3 && gUAF == 0 && w1 - w0 == 3 && s1 - s0 == 3 && d1 - d0 == 3, "the card went: none runs, all three observers removed");

        // 3. The card freed before the center returned the token: removed as soon as the token is there.
        MSBDZetsuGuardCounts(&w0, &s0, &d0);
        @autoreleasepool {
            id wrapped = nil; MSBDZetsuGuardBox *box = nil;
            @autoreleasepool {
                SBReusableSnapshotItemContainer *card = [SBReusableSnapshotItemContainer new];
                CHECK(MSBDZetsuGuardBlock(ZetsuBlock(card), [SBReusableSnapshotItemContainer class], me, &wrapped, &box) == kMSBDZGWrapped, "wrapped (token not yet there)");
                card = nil;
            }
            Drain();   // (the card-gone turn ran with no token: nothing to remove yet)
            id token = [nc addObserverForName:kMSBDZetsuRemoveAlertNote object:nil queue:nil usingBlock:wrapped];
            MSBDZetsuGuardRegistered(box, nc, token);
        }
        Drain();
        MSBDZetsuGuardCounts(&w1, &s1, &d1);
        CHECK(d1 - d0 == 1, "a card gone before its token came: the observer is removed once registered");

        // 4. A subclass of the card class, and a KVO-made subclass (a class made at run time, on the heap).
        @autoreleasepool {
            SubCard *sub = [SubCard new];
            CHECK(Classify(ZetsuBlock(sub), me) == kMSBDZGWrapped, "a subclass instance of the card class is recognised");
            SBReusableSnapshotItemContainer *kvo = [SBReusableSnapshotItemContainer new];
            NSObject *watcher = [NSObject new];
            [kvo addObserver:watcher forKeyPath:@"calls" options:0 context:NULL];
            CHECK(object_getClass(kvo) != [SBReusableSnapshotItemContainer class], "(KVO gave the card a run-time subclass)");
            CHECK(Classify(ZetsuBlock(kvo), me) == kMSBDZGWrapped, "a card observed with KVO (run-time subclass) is recognised");
            [kvo removeObserver:watcher forKeyPath:@"calls"];
            Drain();
        }
        Drain();

        // 5. Left exactly as they are.
        @autoreleasepool {
            SBReusableSnapshotItemContainer *card = [SBReusableSnapshotItemContainer new];
            CHECK(Classify(ZetsuBlock(card), "Zetsu.dylib") == kMSBDZGNotZetsu, "a block whose code is not in the named image (here: not Zetsu.dylib) is left alone");
            CHECK(Classify(ZetsuBlock(card), NULL) == kMSBDZGNotZetsu, "no image name: left alone");
            __unsafe_unretained SBReusableSnapshotItemContainer *raw = card; long number = 7;
            void (^two)(NSNotification *) = ^(NSNotification *n) { (void)raw; (void)number; };
            CHECK(Classify(two, me) == kMSBDZGShape, "two captured words: left alone");
            void (^strong)(NSNotification *) = ^(NSNotification *n) { [card alertController]; };
            CHECK(Classify(strong, me) == kMSBDZGShape, "a retained capture (copy / dispose helpers): left alone");
            void (^none)(NSNotification *) = ^(NSNotification *n) { gRan += 100; };
            CHECK(Classify(none, me) == kMSBDZGShape, "no capture: left alone");
            CHECK(Classify(nil, me) == kMSBDZGNone, "no block: nothing");
            id w = nil; MSBDZetsuGuardBox *b = nil;
            CHECK(MSBDZetsuGuardBlock(ZetsuBlock(card), Nil, me, &w, &b) == kMSBDZGNone && !w && !b, "no card class: nothing");
            const void *w0p[4];
            CHECK(MSBDBlockCaptureWords(none, w0p, 4) == 0, "no capture: no word read");
            card = nil;
        }
        // captured words that are no live card
        OtherThing *other = [OtherThing new];
        uint8_t *bufEven = calloc(1, 512), *bufOdd = calloc(1, 512), *small = calloc(1, 8), *freed = malloc(512);
        bufOdd[0] = 1; bufEven[0] = 2; small[0] = 3;
        free(freed);
        static uintptr_t staticWords[64] = { 1, 2, 3 };
        uintptr_t stackWords[64] = { 0 };
        const void *notCards[] = { (__bridge const void *)other, bufEven, bufOdd, (__bridge const void *)@42, stackWords, (const void *)(uintptr_t)42,
                                   staticWords, NULL, small, freed, (const void *)((uintptr_t)bufEven + 8), (const void *)(uintptr_t)0x10 };
        const char *what[] = { "another class's object", "a malloc'd C buffer (even first byte)", "a malloc'd C buffer (odd first byte)",
                               "a tagged pointer (NSNumber)", "a stack address", "a number", "static data", "NULL", "a too-small heap block",
                               "a freed heap block", "the middle of a heap block", "a low address" };
        for (size_t i = 0; i < sizeof notCards / sizeof *notCards; i++) {
            CHECK(!MSBDWordIsInstanceOf(notCards[i], [SBReusableSnapshotItemContainer class]), what[i]);
            const void *word = notCards[i];
            void (^blk)(NSNotification *) = ^(NSNotification *n) { (void)word; };
            char line[160]; snprintf(line, sizeof line, "a block capturing %s: left alone", what[i]);
            CHECK(Classify(blk, me) == kMSBDZGNotCard, line);
        }
        CHECK(other.calls == 0 && bufEven[0] == 2 && bufOdd[0] == 1 && small[0] == 3, "none of them was written to");
        free(bufEven); free(bufOdd); free(small);
        CHECK(strcmp(MSBDZetsuGuardResultText(kMSBDZGWrapped), "wrapped (runs only while its card lives)") == 0, "log text");
        CHECK(gUAF == 0, "no would-be use-after-free in the whole run");
    }
    printf("test-zetsuguard: %d passed, %d failed\n", gPass, gFail);
    return gFail ? 1 : 0;
}
