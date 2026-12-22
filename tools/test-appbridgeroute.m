// test-appbridgeroute.m -- see test-appbridgeroute.sh. Verifies protocol words, pure transport rules and pre-update process gating
// (common/AppBridgeRoute.h), plus live BSAction / BSActionResponse / XPC roundtrips and annulment detection through macOS BaseBoard.
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <xpc/xpc.h>
#include <math.h>
#include <string.h>
#include "AppBridgeRoute.h"
@interface NSObject (TPriv) - (id)initWithXPCDictionary:(xpc_object_t)d; - (void)encodeWithXPCDictionary:(xpc_object_t)d; @end

static int gFails, gPass;
static void ok(BOOL c, NSString *what) { if (c) { gPass++; printf("PASS  %s\n", what.UTF8String); } else { gFails++; printf("FAIL  %s\n", what.UTF8String); } }

@interface TScene : NSObject
@property (nonatomic) BOOL valid, active;
@property (nonatomic, strong) NSMutableArray *sent;
@end
@implementation TScene
- (BOOL)isValid { return self.valid; }
- (BOOL)isActive { return self.active; }
- (void)sendActions:(NSSet *)actions { if (!self.sent) self.sent = [NSMutableArray array]; [self.sent addObjectsFromArray:actions.allObjects]; }
@end

static void pure(void) {
    uint64_t w = MSBDABDropWord(100.25, 50.5, MSBDABDrop);
    ok(MSBDABDropKind(w) == MSBDABDrop && fabs(MSBDABDropX(w) - 100.25) < 0.001 && fabs(MSBDABDropY(w) - 50.5) < 0.001, @"pure: a drop's point and kind roundtrip");
    uint64_t wild = MSBDABDropWord(-5, 1e12, MSBDABDropOver);
    ok(MSBDABDropKind(wild) == MSBDABDropOver && MSBDABDropX(wild) == 0 && MSBDABDropY(wild) == (double)0xFFFFFF / 4.0, @"pure: out-of-range coordinates clamp without overwriting kind");
    ok(MSBDABDropKind(MSBDABDropWord(NAN, NAN, MSBDABDropLeft)) == MSBDABDropLeft, @"pure: NaN coordinates clamp to 0, kind preserved");
    uint32_t r = MSBDABReportWord(MSBDABRepDropped, (1 | (77 << 12)));
    ok(MSBDABReportKind(r) == MSBDABRepDropped && MSBDABReportValue(r) == (1 | (77 << 12)), @"pure: report word kind and value roundtrip");

    BOOL answers = MSBDABWantsAnswer(MSBDABChanEditAsk, 0) && MSBDABWantsAnswer(MSBDABChanMenusAsk, 0)
                && MSBDABWantsAnswer(MSBDABChanFinderDrop, MSBDABDropWord(1, 1, MSBDABDropOver)) && MSBDABWantsAnswer(MSBDABChanFinderDrop, MSBDABDropWord(1, 1, MSBDABDrop))
                && MSBDABWantsAnswer(MSBDABChanKeyboardPill, (1ULL << 32));
    ok(answers, @"pure: queries, drop hover, drop perform and keyboard-pill menu ask expect a response");
    BOOL none = YES;
    for (unsigned long ch = MSBDABChanResign; ch <= MSBDABChanMenuAct; ch++) if (ch != MSBDABChanEditAsk && ch != MSBDABChanMenusAsk && MSBDABWantsAnswer(ch, 0)) none = NO;
    ok(none && !MSBDABWantsAnswer(MSBDABChanFinderDrop, MSBDABDropWord(1, 1, MSBDABDropLeft))
       && !MSBDABWantsAnswer(MSBDABChanKeyboardPill, (2ULL << 32)) && !MSBDABWantsAnswer(MSBDABChanKeyboardPill, (3ULL << 32)),
       @"pure: commands, drop left and keyboard-pill leaf/mic actions expect no response by default");
    ok(MSBDABAnswerWait(MSBDABChanFinderDrop, MSBDABDropWord(1, 1, MSBDABDrop)) == 6.0 && MSBDABAnswerWait(MSBDABChanMenusAsk, 0) == 3.0 && MSBDABAnswerWait(MSBDABChanEditAsk, 0) == 2.0,
       @"pure: response timeouts (drop 6 s, menus 3 s, others 2 s)");
    ok(MSBDABClosingReport(MSBDABChanFinderDrop, MSBDABDropWord(0, 0, MSBDABDropOver)) == MSBDABRepProposal && MSBDABClosingReport(MSBDABChanFinderDrop, MSBDABDropWord(0, 0, MSBDABDrop)) == MSBDABRepDropped
       && MSBDABClosingReport(MSBDABChanEditAsk, 0) == 0 && MSBDABClosingReport(MSBDABChanFinderDrop, MSBDABDropWord(0, 0, MSBDABDropLeft)) == 0, @"pure: closing report kind for drop responses");

    int sendable = 0; for (int m = 0; m < 8; m++) sendable += MSBDABMaySend(m & 1, m & 2, m & 4);
    ok(sendable == 1 && MSBDABMaySend(true, true, true), @"pure: MSBDABMaySend requires valid AND active AND sendActions: (1 of 8)");

    BOOL acc = YES;
    for (unsigned long ch = MSBDABChanResign; ch <= MSBDABChanKeyboardPill; ch++) acc = acc && MSBDABAccept(ch, true, true, 0) && MSBDABAccept(ch, true, true, MSBD_AB_MAX_DATA);
    ok(acc, @"pure: every iPad channel accepted in an app process on an app scene within cap");
    BOOL refused = !MSBDABAccept(MSBDABChanPaste, false, true, 10) && !MSBDABAccept(MSBDABChanPaste, true, false, 10) && !MSBDABAccept(MSBDABChanPaste, true, true, MSBD_AB_MAX_DATA + 1)
                && !MSBDABAccept(MSBDABChanTVTouch, true, true, 0) && !MSBDABAccept(MSBDABChanTVScroll, true, true, 0) && !MSBDABAccept(0, true, true, 0) && !MSBDABAccept(15, true, true, 0) && !MSBDABAccept(32, true, true, 0);
    ok(refused, @"pure: rejected in extensions, non-app scene roles, over cap, TV channels and unknown channels");
    ok(MSBDABChannelKnown(MSBDABChanTVTouch) && MSBDABChannelKnown(MSBDABChanTVLook) && MSBDABChannelKnown(MSBDABChanKeyboardPill) && !MSBDABChannelKnown(4) && !MSBDABChannelKnown(32), @"pure: known channels include reserved TV 1-3 and keyboard pill 31");

    // The external display's channels (iPadOS 15): a rule of their own
    BOOL tv = MSBDABAcceptTV(MSBDABChanTVScroll, ~0ULL, true, true, true);
    for (int k = MSBDABTVClick; k <= MSBDABTVLeft; k++) tv = tv && MSBDABAcceptTV(MSBDABChanTVTouch, MSBDABDropWord(12.25, 900.5, k), true, true, true);
    ok(tv, @"pure: the display's touch kinds and its scroll accepted in an app process on an app scene on iPadOS 15");
    BOOL tvno = !MSBDABAcceptTV(MSBDABChanTVTouch, MSBDABDropWord(1, 1, 0), true, true, true) && !MSBDABAcceptTV(MSBDABChanTVTouch, MSBDABDropWord(1, 1, 9), true, true, true) && !MSBDABAcceptTV(MSBDABChanTVTouch, MSBDABDropWord(1, 1, 255), true, true, true)
             && !MSBDABAcceptTV(MSBDABChanTVLook, MSBDABDropWord(1, 1, 1), true, true, true) && !MSBDABAcceptTV(0, MSBDABDropWord(1, 1, 1), true, true, true);
    for (unsigned long ch = MSBDABChanResign; ch <= MSBDABChanFinderDrop; ch++) tvno = tvno && !MSBDABAcceptTV(ch, MSBDABDropWord(1, 1, 1), true, true, true);
    for (int m = 0; m < 7; m++) tvno = tvno && !MSBDABAcceptTV(MSBDABChanTVTouch, MSBDABDropWord(1, 1, 1), m & 1, m & 2, m & 4) && !MSBDABAcceptTV(MSBDABChanTVScroll, 0, m & 1, m & 2, m & 4);
    ok(tvno, @"pure: the display's messages refused for other kinds and channels, in extensions, on other scene roles and off iPadOS 15");
    uint64_t rw = MSBDABReportWord(MSBDABRepText, 1u | (82u << 1));
    ok(MSBDABReportKind(rw) == MSBDABRepText && MSBDABReportValue(rw) == (1u | (82u << 1)) && MSBDABRepText != MSBDABRepProposal && MSBDABRepText != MSBDABRepDropped, @"pure: the text answer's word carries the beam and its length, apart from the drop's answers");

    // Pre-update process compatibility rule
    BOOL preOK = MSBDABProcPredatesInstall(412, 1000, 2000, false) && MSBDABProcPredatesInstall(412, 2000, 2000, false) && MSBDABProcPredatesInstall(412, 2001, 2000, false);
    BOOL postNo = !MSBDABProcPredatesInstall(412, 2002, 2000, false) && !MSBDABProcPredatesInstall(412, 5000, 2000, false);
    BOOL modernNo = !MSBDABProcPredatesInstall(412, 1000, 2000, true);
    BOOL invalidNo = !MSBDABProcPredatesInstall(0, 1000, 2000, false) && !MSBDABProcPredatesInstall(-1, 1000, 2000, false)
                  && !MSBDABProcPredatesInstall(412, 0, 2000, false) && !MSBDABProcPredatesInstall(412, 1000, 0, false);
    ok(preOK && postNo && modernNo && invalidNo, @"pure: MSBDABProcPredatesInstall admits only unanswered pre-install PIDs, never post-install or modern PIDs");

    BOOL verbsOK = strcmp(MSBDABPreUpdateVerb(MSBDABChanResign), "resign") == 0 && strcmp(MSBDABPreUpdateVerb(MSBDABChanShare), "share") == 0
                && strcmp(MSBDABPreUpdateVerb(MSBDABChanPrint), "print") == 0 && strcmp(MSBDABPreUpdateVerb(MSBDABChanUpdates), "updates") == 0
                && strcmp(MSBDABPreUpdateVerb(MSBDABChanUndo), "undo") == 0 && strcmp(MSBDABPreUpdateVerb(MSBDABChanRedo), "redo") == 0
                && strcmp(MSBDABPreUpdateVerb(MSBDABChanCut), "cut") == 0 && strcmp(MSBDABPreUpdateVerb(MSBDABChanCopy), "copy") == 0
                && strcmp(MSBDABPreUpdateVerb(MSBDABChanPaste), "paste") == 0 && strcmp(MSBDABPreUpdateVerb(MSBDABChanSelectAll), "selectall") == 0
                && strcmp(MSBDABPreUpdateVerb(MSBDABChanFind), "find") == 0
                && MSBDABPreUpdateVerb(MSBDABChanEditAsk) == NULL && MSBDABPreUpdateVerb(MSBDABChanMenusAsk) == NULL
                && MSBDABPreUpdateVerb(MSBDABChanMenuAct) == NULL && MSBDABPreUpdateVerb(MSBDABChanFinderDrop) == NULL
                && MSBDABPreUpdateVerb(0) == NULL && MSBDABPreUpdateVerb(MSBDABChanTVTouch) == NULL;
    ok(verbsOK, @"pure: MSBDABPreUpdateVerb maps simple verb channels 16-26 only");
}

static void baseboard(void) {
    void *h = dlopen("/System/Library/PrivateFrameworks/BaseBoard.framework/BaseBoard", RTLD_NOW);
    Class A = objc_getClass("BSAction");
    if (!h || !A || !objc_getClass("BSMutableSettings") || !objc_getClass("BSActionResponse")) { printf("SKIP  this macOS has no BaseBoard with BSAction\n"); return; }
    NSMutableData *big = [NSMutableData dataWithLength:200 * 1024]; ((uint8_t *)big.mutableBytes)[12345] = 0x5A;
    id info = MSBDABInfo(MSBDABChanPaste, 42, big, nil, nil);
    id act = ((id (*)(id, SEL, id, id))objc_msgSend)([A alloc], NSSelectorFromString(@"initWithInfo:responder:"), info, nil);
    unsigned long ch = 0; uint64_t word = 0; NSData *d = nil; NSString *p = nil, *n = nil;
    BOOL read = MSBDABRead(act, &ch, &word, &d, &p, &n);
    ok(read && ch == MSBDABChanPaste && word == 42 && [d isEqualToData:big] && !p && !n, @"baseboard (Mac): message and 200 KB payload roundtrip through BSAction");
    ok(MSBDABInfo(MSBDABChanPaste, 0, [NSMutableData dataWithLength:MSBD_AB_MAX_DATA + 1], nil, nil) == nil, @"baseboard (Mac): payload over 256 KB rejected");
    if ([A instancesRespondToSelector:NSSelectorFromString(@"encodeWithXPCDictionary:")]) {
        xpc_object_t x = xpc_dictionary_create(NULL, NULL, 0);
        [act encodeWithXPCDictionary:x];
        id back = [[A alloc] initWithXPCDictionary:x];
        ch = 0; word = 0; d = nil;
        ok(MSBDABRead(back, &ch, &word, &d, NULL, NULL) && ch == MSBDABChanPaste && word == 42 && [d isEqualToData:big], @"baseboard (Mac): roundtrip survives XPC dictionary coding");
        id desc = MSBDABInfo(MSBDABChanFinderDrop, MSBDABDropWord(10, 20, MSBDABDrop), [NSPropertyListSerialization dataWithPropertyList:@{@"token": @7, @"items": @[@{@"name": @"a.txt"}]} format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil], nil, nil);
        id a2 = ((id (*)(id, SEL, id, id))objc_msgSend)([A alloc], NSSelectorFromString(@"initWithInfo:responder:"), desc, nil);
        xpc_object_t x2 = xpc_dictionary_create(NULL, NULL, 0); [a2 encodeWithXPCDictionary:x2]; id b2 = [[A alloc] initWithXPCDictionary:x2];
        d = nil; MSBDABRead(b2, &ch, &word, &d, NULL, NULL);
        NSDictionary *got = d ? [NSPropertyListSerialization propertyListWithData:d options:0 format:NULL error:nil] : nil;
        ok([got[@"token"] isEqual:@7] && [got[@"items"][0][@"name"] isEqual:@"a.txt"] && MSBDABDropKind(word) == MSBDABDrop, @"baseboard (Mac): drop descriptor travels inside BSAction over XPC");
    } else printf("SKIP  this BaseBoard has no XPC coding of BSAction\n");

    Class Sub = objc_allocateClassPair(A, "TSubAction", 0); objc_registerClassPair(Sub);
    id sub = ((id (*)(id, SEL, id, id))objc_msgSend)([Sub alloc], NSSelectorFromString(@"initWithInfo:responder:"), info, nil);
    id plainInfo = MSBDABSettings(); MSBDABPut(plainInfo, @(MSBDABChanPaste), MSBD_AB_KEY_CHANNEL); MSBDABPut(plainInfo, @1, MSBD_AB_KEY_WORD);
    id nomagic = ((id (*)(id, SEL, id, id))objc_msgSend)([A alloc], NSSelectorFromString(@"initWithInfo:responder:"), plainInfo, nil);
    id x15Info = MSBDABSettings(); MSBDABPut(x15Info, @(0x4D53424458313501ULL), MSBD_AB_KEY_MAGIC); MSBDABPut(x15Info, @(1UL), MSBD_AB_KEY_CHANNEL); MSBDABPut(x15Info, @1, MSBD_AB_KEY_WORD);
    id x15 = ((id (*)(id, SEL, id, id))objc_msgSend)([A alloc], NSSelectorFromString(@"initWithInfo:responder:"), x15Info, nil);
    ok(!MSBDABRead(sub, NULL, NULL, NULL, NULL, NULL) && !MSBDABRead(nomagic, NULL, NULL, NULL, NULL, NULL) && !MSBDABRead(x15, NULL, NULL, NULL, NULL, NULL) && !MSBDABRead(@"x", NULL, NULL, NULL, NULL, NULL),
       @"baseboard (Mac): BSAction subclasses, missing/wrong magic and non-actions are ignored");

    __block int called = 0; __block NSArray *reports = nil; __block NSData *answerData = nil; __block BOOL gotOurs = NO;
    void (^handler)(id) = ^(id resp) { called++; NSData *ad = nil; BOOL o = NO; reports = MSBDABAnswerReportsOut(resp, &ad, &o); answerData = ad; gotOurs = o; };
    id asking = ((id (*)(id, SEL, id, double, id, id))objc_msgSend)([A alloc], NSSelectorFromString(@"initWithInfo:timeout:forResponseOnQueue:withHandler:"), MSBDABInfo(MSBDABChanMenusAsk, 0, nil, nil, nil), 2.0, dispatch_get_main_queue(), handler);
    NSData *snap = [NSPropertyListSerialization dataWithPropertyList:@{@"m": @[@{@"t": @"File"}]} format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    BOOL first = MSBDABRespond(asking, @[@(MSBDABReportWord(10, 2)), @(UINT64_C(0x123456789ABCDEF))], snap);
    BOOL second = MSBDABRespond(asking, @[@1], nil);
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.35]];
    ok(first && !second && called == 1 && gotOurs && reports.count == 2 && [reports[1] unsignedLongLongValue] == UINT64_C(0x123456789ABCDEF) && [answerData isEqualToData:snap],
       @"baseboard (Mac): response arrives once with magic, 64-bit reports and payload; second reply rejected");

    id plainAct = ((id (*)(id, SEL, id, id))objc_msgSend)([A alloc], NSSelectorFromString(@"initWithInfo:responder:"), MSBDABInfo(MSBDABChanCut, 0, nil, nil, nil), nil);
    ok(!MSBDABRespond(plainAct, @[@1], nil), @"baseboard (Mac): fire-and-forget command action without responder cannot reply");
    NSArray *seven = @[@1, @2, @3, @4, @5, @6, @7];
    NSData *dd = nil; NSArray *capped = MSBDABAnswerReports(((id (*)(id, SEL, id))objc_msgSend)(objc_getClass("BSActionResponse"), NSSelectorFromString(@"responseWithInfo:"), MSBDABAnswerInfo(seven, nil)), &dd);
    ok(capped.count == MSBD_AB_MAX_REPORTS && !dd, @"baseboard (Mac): at most six report words in a response");

    TScene *sc = [TScene new];
    int sentWhen = 0;
    for (int m = 0; m < 4; m++) { sc.valid = m & 1; sc.active = (m & 2) != 0; sc.sent = nil; if (MSBDABSend(sc, MSBDABChanCut, 0, nil, nil, nil, nil, nil) && sc.sent.count == 1) sentWhen |= 1 << m; }
    ok(sentWhen == 8, @"baseboard (Mac): MSBDABSend sends only when scene is valid and active");
    sc.valid = sc.active = YES; sc.sent = nil;
    __block BOOL off = YES;
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(0, 0), ^{ off = MSBDABSend(sc, MSBDABChanCut, 0, nil, nil, nil, nil, nil); dispatch_semaphore_signal(done); });
    dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
    ok(!off && !sc.sent.count && !MSBDABSend(sc, 99, 0, nil, nil, nil, nil, nil) && !MSBDABSend(nil, MSBDABChanCut, 0, nil, nil, nil, nil, nil), @"baseboard (Mac): rejected off main thread, unknown channel, or nil scene");

    __block int answered = 0;
    MSBDABSend(sc, MSBDABChanEditAsk, 5, nil, nil, nil, nil, ^(NSArray<NSNumber *> *r, NSData *x) { (void)r; (void)x; answered++; });
    MSBDABSend(sc, MSBDABChanUndo, 0, nil, nil, nil, nil, ^(NSArray<NSNumber *> *r, NSData *x) { (void)r; (void)x; answered++; });
    SEL can = NSSelectorFromString(@"canSendResponse");
    BOOL askCan = sc.sent.count == 2 && ((BOOL (*)(id, SEL))objc_msgSend)(sc.sent[0], can), cmdCan = sc.sent.count == 2 && ((BOOL (*)(id, SEL))objc_msgSend)(sc.sent[1], can);
    ok(askCan && !cmdCan, @"baseboard (Mac): query attaches responder while normal command does not");
    MSBDABRespond(sc.sent[0], @[@9], nil);
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
    ok(answered == 1, @"baseboard (Mac): query response reaches sender callback");

    // Probe acknowledgement vs unhooked pre-update process annulment
    sc.sent = nil;
    __block int probeAcks = 0; __block BOOL probeOurs = NO;
    MSBDABSendEx(sc, MSBDABChanShare, 0, nil, nil, nil, YES, 0.25, nil, ^(BOOL ours, NSArray<NSNumber *> *r, NSData *ad) {
        (void)r; (void)ad; probeAcks++; probeOurs = ours;
    });
    ok(sc.sent.count == 1 && ((BOOL (*)(id, SEL))objc_msgSend)(sc.sent[0], can), @"baseboard (Mac): MSBDABSendEx forceReply attaches responder on a command probe");
    MSBDABRespond(sc.sent[0], @[], nil);   // (empty acknowledgement, e.g. command or switch off)
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
    ok(probeAcks == 1 && probeOurs, @"baseboard (Mac): empty MSBDABRespond still proves modern scene hook (ours == YES)");

    sc.sent = nil;
    __block int annulCalls = 0; __block BOOL annulOurs = YES;
    @autoreleasepool {
        MSBDABSendEx(sc, MSBDABChanMenusAsk, 0, nil, nil, nil, YES, 0.15, nil, ^(BOOL ours, NSArray<NSNumber *> *r, NSData *ad) {
            (void)r; (void)ad; annulCalls++; annulOurs = ours;
        });
        [sc.sent removeAllObjects];   // simulate pre-update process dropping unhandled BSAction
    }
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
    ok(annulCalls == 1 && !annulOurs, @"baseboard (Mac): dropped/timed-out BSAction reports ours == NO so pre-install PID can fall back");
}

int main(int argc, char **argv) { @autoreleasepool {
    pure();
    if (!(argc > 1 && !strcmp(argv[1], "pure"))) baseboard();
    printf("%d passed, %d failed\n", gPass, gFails);
    return gFails ? 1 : 0;
} }
