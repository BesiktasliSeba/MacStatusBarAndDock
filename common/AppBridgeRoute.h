// AppBridgeRoute.h -- scene-action transport between SpringBoard and client app scenes, and response encoding.
//
// Requests (Edit commands, picked menu rows, Share, Print, resign keyboard, Finder drops, Edit state queries, menu snapshots) travel as a plain
// BSAction sent to an active FBScene of the target client process (-[FBScene sendActions:]). In the client app the action arrives on the main
// thread at -[UIScene scene:didReceiveActions:fromTransitionContext:].
//
// Answers (Edit menu state, app menu snapshot plist bytes, Finder drop proposal and completion) travel back as that BSAction's BSActionResponse.
// Payloads (drop descriptors, staged paste UTF-8 bytes, menu snapshots) ride inside the action or response settings rather than temporary files.
//
// -[FBScene sendActions:] requires a valid, active scene on the main thread, so MSBDABSendEx checks -isValid and -isActive on every send
// (MSBDABMaySend). BaseBoard classes are looked up at runtime by name so callers do not link BaseBoard directly.
#ifndef MSBD_APPBRIDGE_ROUTE_H
#define MSBD_APPBRIDGE_ROUTE_H
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

// Action BSSettings keys: magic marker, channel, 64-bit word, optional TV path/name, and optional payload bytes.
#define MSBD_AB_KEY_MAGIC   1UL
#define MSBD_AB_KEY_CHANNEL 2UL
#define MSBD_AB_KEY_WORD    3UL
#define MSBD_AB_KEY_PATH    4UL
#define MSBD_AB_KEY_NAME    5UL
#define MSBD_AB_KEY_DATA    6UL
#define MSBD_AB_MAGIC 0x4D53424441420001ULL   // "MSBDAB" + format version 1
// Response BSSettings keys: magic marker, up to MSBD_AB_MAX_REPORTS report words from MSBD_AB_KEY_REPORT0, and optional payload bytes.
#define MSBD_AB_KEY_REPORT0 3UL
#define MSBD_AB_MAX_REPORTS 6
#define MSBD_AB_KEY_ANSWER_DATA 16UL
#define MSBD_AB_MAX_DATA (256 * 1024)

enum {
    // the iPadOS 15 desktop on an external display (statusbar/Ext15Desktop.m -> AppBridge.x MABTVRouted): touch = MSBDABDropWord with a kind below; scroll =
    // the word of Ext15Desktop.m XScrollSendApp. Look is not used.
    MSBDABChanTVTouch = 1, MSBDABChanTVScroll = 2, MSBDABChanTVLook = 3,
    // iPad channels (iPadOS 15-18)
    MSBDABChanResign = 16,     // resign first responder on outside tap or desktop Esc
    MSBDABChanShare = 17,      // app menu Share...
    MSBDABChanPrint = 18,      // app menu Print...
    MSBDABChanUpdates = 19,    // Apple menu App Store... / Check for Updates...
    MSBDABChanUndo = 20, MSBDABChanRedo = 21, MSBDABChanCut = 22, MSBDABChanCopy = 23,
    MSBDABChanPaste = 24,      // data: staged UTF-8 text, or nil for standard paste:
    MSBDABChanSelectAll = 25, MSBDABChanFind = 26,
    MSBDABChanEditAsk = 27,    // word: MSBDEditAskWord(seq); response report 0: MSBDEditStateWord(seq, pid, mask)
    MSBDABChanMenusAsk = 28,   // response data: binary plist snapshot of the app's menus
    MSBDABChanMenuAct = 29,    // word: MSBDAppMenuActState(key, nonce)
    MSBDABChanFinderDrop = 30, // word: MSBDABDropWord(x, y, kind); data: binary plist drop descriptor
    MSBDABChanKeyboardPill = 31, // word: MSBDKeyboardPillActWord(kind, arg); AskMenu response data: binary plist menu snapshot
};
enum { MSBDABRepProposal = 10, MSBDABRepDropped = 11 };
enum { MSBDABDropOver = 6, MSBDABDrop = 7, MSBDABDropLeft = 8 };
enum { MSBDABTVClick = 1, MSBDABTVDown = 2, MSBDABTVUp = 3, MSBDABTVMoved = 4, MSBDABTVTextAsk = 5, MSBDABTVRightClick = 6, MSBDABTVCancel = 7, MSBDABTVLeft = 8 };   // (the TV touch channel's kinds; Left: the pointer is over the app no more)
enum { MSBDABRepText = 9 };   // (the answer to TextAsk: 1 | the beam's length * 4 << 1, 0 = no text there)

// ---- pure word encoding ----
static inline uint64_t MSBDABQuarter(double v) { if (!(v > 0)) return 0; double q = v * 4.0 + 0.5; return q >= 16777215.0 ? 0xFFFFFFULL : (uint64_t)q; }
static inline uint64_t MSBDABDropWord(double x, double y, int kind) { return MSBDABQuarter(x) | (MSBDABQuarter(y) << 24) | ((uint64_t)(kind & 0xFF) << 48); }
static inline int MSBDABDropKind(uint64_t w) { return (int)((w >> 48) & 0xFF); }
static inline double MSBDABDropX(uint64_t w) { return (double)(w & 0xFFFFFF) / 4.0; }
static inline double MSBDABDropY(uint64_t w) { return (double)((w >> 24) & 0xFFFFFF) / 4.0; }
static inline uint32_t MSBDABReportWord(uint32_t kind, uint32_t value) { return ((kind & 0xFF) << 24) | (value & 0xFFFFFF); }
static inline uint32_t MSBDABReportKind(uint64_t w) { return (uint32_t)((w >> 24) & 0xFF); }
static inline uint32_t MSBDABReportValue(uint64_t w) { return (uint32_t)(w & 0xFFFFFF); }

// ---- pure transport rules ----
static inline bool MSBDABIPadChannel(unsigned long ch) { return ch >= MSBDABChanResign && ch <= MSBDABChanKeyboardPill; }
static inline bool MSBDABChannelKnown(unsigned long ch) { return MSBDABIPadChannel(ch) || (ch >= MSBDABChanTVTouch && ch <= MSBDABChanTVLook); }
static inline bool MSBDABMaySend(bool sceneValid, bool sceneActive, bool sceneTakesActions) { return sceneValid && sceneActive && sceneTakesActions; }
static inline bool MSBDABWantsAnswer(unsigned long ch, uint64_t word) {
    if (ch == MSBDABChanEditAsk || ch == MSBDABChanMenusAsk) return true;
    if (ch == MSBDABChanKeyboardPill) return ((word >> 32) & 0xFF) == 1;
    if (ch == MSBDABChanFinderDrop) { int k = MSBDABDropKind(word); return k == MSBDABDropOver || k == MSBDABDrop; }
    return false;
}
static inline double MSBDABAnswerWait(unsigned long ch, uint64_t word) {
    if (ch == MSBDABChanFinderDrop && MSBDABDropKind(word) == MSBDABDrop) return 6.0;
    if (ch == MSBDABChanMenusAsk) return 3.0;
    return 2.0;
}
static inline int MSBDABClosingReport(unsigned long ch, uint64_t word) {
    if (ch != MSBDABChanFinderDrop) return 0;
    int k = MSBDABDropKind(word);
    return k == MSBDABDropOver ? MSBDABRepProposal : k == MSBDABDrop ? MSBDABRepDropped : 0;
}
static inline bool MSBDABAccept(unsigned long ch, bool appProcess, bool appSceneRole, unsigned long dataLength) {
    return MSBDABIPadChannel(ch) && appProcess && appSceneRole && dataLength <= MSBD_AB_MAX_DATA;
}
// The TV channels, apart from the iPad's: only SpringBoard, the scene's host, can send them, and it sends them only to the scene that is on its display.
static inline bool MSBDABAcceptTV(unsigned long ch, uint64_t word, bool appProcess, bool appSceneRole, bool iPadOS15) {
    if (!appProcess || !appSceneRole || !iPadOS15) return false;
    if (ch == MSBDABChanTVScroll) return true;
    int k = MSBDABDropKind(word);
    return ch == MSBDABChanTVTouch && k >= MSBDABTVClick && k <= MSBDABTVLeft;
}
// Upgrade compatibility rule: a client process started before the dylib on disk was installed (and that has never answered a scene action with
// MSBD_AB_MAGIC) may still have the pre-update library mapped in memory until that process exits. Post-install processes and any process that
// answers MSBD_AB_MAGIC never use legacy channels.
static inline bool MSBDABProcPredatesInstall(int pid, long procSec, long installSec, bool routeAnswered) {
    return pid > 0 && !routeAnswered && procSec > 0 && installSec > 0 && procSec <= installSec + 1;
}
static inline const char *MSBDABPreUpdateVerb(unsigned long ch) {
    switch (ch) {
        case MSBDABChanResign: return "resign";
        case MSBDABChanShare: return "share";
        case MSBDABChanPrint: return "print";
        case MSBDABChanUpdates: return "updates";
        case MSBDABChanUndo: return "undo";
        case MSBDABChanRedo: return "redo";
        case MSBDABChanCut: return "cut";
        case MSBDABChanCopy: return "copy";
        case MSBDABChanPaste: return "paste";
        case MSBDABChanSelectAll: return "selectall";
        case MSBDABChanFind: return "find";
        default: return NULL;
    }
}

#ifdef __OBJC__
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

static inline id MSBDABSettings(void) {
    Class c = objc_getClass("BSMutableSettings");
    return (c && [c instancesRespondToSelector:sel_registerName("setObject:forSetting:")]) ? [c new] : nil;
}
static inline void MSBDABPut(id settings, id object, unsigned long key) {
    if (settings && object) ((void (*)(id, SEL, id, unsigned long))objc_msgSend)(settings, sel_registerName("setObject:forSetting:"), object, key);
}
static inline id MSBDABGet(id settings, unsigned long key) {
    SEL get = sel_registerName("objectForSetting:");
    return [settings respondsToSelector:get] ? ((id (*)(id, SEL, unsigned long))objc_msgSend)(settings, get, key) : nil;
}
static inline id MSBDABInfo(unsigned long channel, uint64_t word, NSData *data, NSString *path, NSString *name) {
    id s = MSBDABSettings();
    if (!s || data.length > MSBD_AB_MAX_DATA) return nil;
    MSBDABPut(s, @(MSBD_AB_MAGIC), MSBD_AB_KEY_MAGIC); MSBDABPut(s, @(channel), MSBD_AB_KEY_CHANNEL); MSBDABPut(s, @(word), MSBD_AB_KEY_WORD);
    if (data.length) MSBDABPut(s, [data copy], MSBD_AB_KEY_DATA);
    if (path.length) MSBDABPut(s, path, MSBD_AB_KEY_PATH);
    if (name.length) MSBDABPut(s, name, MSBD_AB_KEY_NAME);
    return s;
}
static inline BOOL MSBDABIsMagic(id n) { return [n isKindOfClass:[NSNumber class]] && [(NSNumber *)n unsignedLongLongValue] == MSBD_AB_MAGIC; }
// Exact BSAction check (never UIKit's BSAction subclasses) with MSBD_AB_MAGIC and typed fields. NO leaves the action untouched for UIKit.
static inline BOOL MSBDABRead(id action, unsigned long *channel, uint64_t *word, NSData **data, NSString **path, NSString **name) {
    Class c = objc_getClass("BSAction");
    if (!c || !action || ![action isMemberOfClass:c] || ![action respondsToSelector:sel_registerName("info")]) return NO;
    id info = ((id (*)(id, SEL))objc_msgSend)(action, sel_registerName("info"));
    if (!MSBDABIsMagic(MSBDABGet(info, MSBD_AB_KEY_MAGIC))) return NO;
    id ch = MSBDABGet(info, MSBD_AB_KEY_CHANNEL), w = MSBDABGet(info, MSBD_AB_KEY_WORD);
    if (![ch isKindOfClass:[NSNumber class]] || ![w isKindOfClass:[NSNumber class]]) return NO;
    id d = MSBDABGet(info, MSBD_AB_KEY_DATA), p = MSBDABGet(info, MSBD_AB_KEY_PATH), n = MSBDABGet(info, MSBD_AB_KEY_NAME);
    if (channel) *channel = [(NSNumber *)ch unsignedLongValue];
    if (word) *word = [(NSNumber *)w unsignedLongLongValue];
    if (data) *data = [d isKindOfClass:[NSData class]] ? d : nil;
    if (path) *path = [p isKindOfClass:[NSString class]] ? p : nil;
    if (name) *name = [n isKindOfClass:[NSString class]] ? n : nil;
    return YES;
}
static inline BOOL MSBDABResponseIsOurs(id response) {
    if (![response respondsToSelector:sel_registerName("info")]) return NO;
    id info = ((id (*)(id, SEL))objc_msgSend)(response, sel_registerName("info"));
    return MSBDABIsMagic(MSBDABGet(info, MSBD_AB_KEY_MAGIC));
}
static inline id MSBDABAnswerInfo(NSArray<NSNumber *> *reports, NSData *data) {
    id s = MSBDABSettings();
    MSBDABPut(s, @(MSBD_AB_MAGIC), MSBD_AB_KEY_MAGIC);
    NSUInteger n = MIN(reports.count, (NSUInteger)MSBD_AB_MAX_REPORTS);
    for (NSUInteger i = 0; i < n; i++) MSBDABPut(s, reports[i], MSBD_AB_KEY_REPORT0 + i);
    if (data.length && data.length <= MSBD_AB_MAX_DATA) MSBDABPut(s, [data copy], MSBD_AB_KEY_ANSWER_DATA);
    return s;
}
static inline NSArray<NSNumber *> *MSBDABAnswerReportsOut(id response, NSData **data, BOOL *oursOut) {
    if (data) *data = nil;
    if (oursOut) *oursOut = NO;
    if (![response respondsToSelector:sel_registerName("info")]) return @[];
    id info = ((id (*)(id, SEL))objc_msgSend)(response, sel_registerName("info"));
    if (!MSBDABIsMagic(MSBDABGet(info, MSBD_AB_KEY_MAGIC))) return @[];
    if (oursOut) *oursOut = YES;
    NSMutableArray *out = [NSMutableArray array];
    for (unsigned long i = 0; i < MSBD_AB_MAX_REPORTS; i++) {
        id r = MSBDABGet(info, MSBD_AB_KEY_REPORT0 + i);
        if (![r isKindOfClass:[NSNumber class]]) break;
        [out addObject:r];
    }
    id d = MSBDABGet(info, MSBD_AB_KEY_ANSWER_DATA);
    if (data && [d isKindOfClass:[NSData class]] && [(NSData *)d length] <= MSBD_AB_MAX_DATA) *data = d;
    return out;
}
static inline NSArray<NSNumber *> *MSBDABAnswerReports(id response, NSData **data) {
    return MSBDABAnswerReportsOut(response, data, NULL);
}
static inline BOOL MSBDABRespond(id action, NSArray<NSNumber *> *reports, NSData *data) {
    @try {
        Class rc = objc_getClass("BSActionResponse"); SEL make = sel_registerName("responseWithInfo:"), send = sel_registerName("sendResponse:"), can = sel_registerName("canSendResponse");
        if (!rc || ![rc respondsToSelector:make] || ![action respondsToSelector:send] || ![action respondsToSelector:can] || !((BOOL (*)(id, SEL))objc_msgSend)(action, can)) return NO;
        id resp = ((id (*)(id, SEL, id))objc_msgSend)(rc, make, MSBDABAnswerInfo(reports ?: @[], data));
        if (!resp) return NO;
        ((void (*)(id, SEL, id))objc_msgSend)(action, send, resp);
        return YES;
    } @catch (NSException *e) { return NO; }
}
static inline BOOL MSBDABSendEx(id scene, unsigned long channel, uint64_t word, NSData *data, NSString *path, NSString *name,
                                BOOL forceReply, double waitOverride, dispatch_queue_t queue,
                                void (^answer)(BOOL ours, NSArray<NSNumber *> *reports, NSData *answerData)) {
    if (![NSThread isMainThread] || !scene || !MSBDABChannelKnown(channel)) return NO;
    SEL send = sel_registerName("sendActions:"), valid = sel_registerName("isValid"), active = sel_registerName("isActive");
    BOOL isValid = NO, isActive = NO;
    @try {
        isValid = [scene respondsToSelector:valid] && ((BOOL (*)(id, SEL))objc_msgSend)(scene, valid);
        isActive = [scene respondsToSelector:active] && ((BOOL (*)(id, SEL))objc_msgSend)(scene, active);
    } @catch (NSException *e) { return NO; }
    if (!MSBDABMaySend(isValid, isActive, [scene respondsToSelector:send])) return NO;
    Class actionClass = objc_getClass("BSAction");
    SEL plain = sel_registerName("initWithInfo:responder:"), asking = sel_registerName("initWithInfo:timeout:forResponseOnQueue:withHandler:");
    id info = MSBDABInfo(channel, word, data, path, name);
    if (!info || !actionClass || ![actionClass instancesRespondToSelector:plain]) return NO;
    @try {
        id action = nil;
        if (answer && (forceReply || MSBDABWantsAnswer(channel, word)) && [actionClass instancesRespondToSelector:asking]) {
            double waitSec = waitOverride > 0 ? waitOverride : MSBDABAnswerWait(channel, word);
            void (^handler)(id) = ^(id response) {
                BOOL ours = NO; NSData *d = nil;
                NSArray<NSNumber *> *r = MSBDABAnswerReportsOut(response, &d, &ours);
                answer(ours, r, d);
            };
            action = ((id (*)(id, SEL, id, double, id, id))objc_msgSend)([actionClass alloc], asking, info, waitSec, queue ?: dispatch_get_main_queue(), handler);
        } else action = ((id (*)(id, SEL, id, id))objc_msgSend)([actionClass alloc], plain, info, nil);
        if (!action) return NO;
        ((void (*)(id, SEL, id))objc_msgSend)(scene, send, [NSSet setWithObject:action]);
    } @catch (NSException *e) { return NO; }
    return YES;
}
static inline BOOL MSBDABSend(id scene, unsigned long channel, uint64_t word, NSData *data, NSString *path, NSString *name, dispatch_queue_t queue,
                              void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    return MSBDABSendEx(scene, channel, word, data, path, name, NO, 0, queue,
                        answer ? ^(BOOL ours, NSArray<NSNumber *> *r, NSData *d) { (void)ours; answer(r, d); } : nil);
}
#endif
#endif
