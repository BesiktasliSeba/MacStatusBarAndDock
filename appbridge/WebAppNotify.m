// WebAppNotify.m -- (570) a web app's notifications and the number on its icon, in the web app's own process (local.webapp.<hex>), with its
// Notifications and Badges switch on (Settings > Web Apps > the web app; off by default, kept in its Info.plist: MSBDWebAppInfoNotifies). With
// the switch off nothing here hooks, asks or shows anything (the engine tells every website no, msbd-webapps.cfg.js), and every other app
// returns at once in the constructor.
//
//  - A page asks (Notification.requestPermission): iPadOS's own question for this web app, once. The answer is the web app's (its defaults), and
//    every website inside its scope gets it; a website outside the scope is refused without a question.
//  - A page's notification is a real one of this web app: its texts cleaned and cut (common/WebAppBadgeRule.h), nothing of the page's but the two
//    texts in it. A tap opens the web app (iPadOS does that) and tells the page; a notification from before the web app's last start goes to the
//    website's service worker (webapps/cookies/WebAppsPacer.sys.mjs, WebAppsNotify).
//  - The number: navigator.setAppBadge / clearAppBadge (WebAppsNotify again), else the count a website writes in front of its title ("(3) Inbox").
//    A title that loses its count clears the number only after some seconds: some websites blink their title. Shown only while iPadOS allows it.
//  - All of it only while the web app runs. No server, no push service: a web app iPadOS has put to sleep or ended says nothing until it is
//    opened again.
//  - Clear Website Data forgets the answer, the number and the notifications that are still in Notification Center.
//  - Main thread only; no timer at rest; no text of a page is ever logged.
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <stdlib.h>
#if !defined(MSBD_WA_NOTIFY_MACTEST)
#import <UIKit/UIKit.h>
#import <substrate.h>
#endif
#include "../common/WebAppHostFixes.h"
#include "../common/WebAppBadgeRule.h"
#include "../common/WebAppRecord.h"

#define kWNEnv       "MSBD_WEBAPP_NOTIFY"          // ("1": the engine's start-up script starts its part; "0": the switch is off, every website is refused and an old yes goes; not there: refused, nothing goes)
#define kWNStoreKey  @"MSBDWebAppNotify"           // (in the web app's own defaults: { state, system, badge, used, shown })
#define kWNPermType  @"desktop-notification"
static const double kWNTitleRest = 5.0;            // (s without a count in the title before the number goes)
static const double kWNAskAgain = 0.3;             // (s until our own question looks for a place again, kWNAskLooks times at most)
static const int kWNAskLooks = 12;

// iPadOS's notification classes are reached by name: MacAppBridge is in every app and must not make each of them load the framework.
@protocol MSBDWNCenter <NSObject>
- (void)setDelegate:(id)delegate;
- (void)requestAuthorizationWithOptions:(NSUInteger)options completionHandler:(void (^)(BOOL granted, NSError *error))handler;
- (void)getNotificationSettingsWithCompletionHandler:(void (^)(id settings))handler;
- (void)addNotificationRequest:(id)request withCompletionHandler:(void (^)(NSError *error))handler;
- (void)removeDeliveredNotificationsWithIdentifiers:(NSArray<NSString *> *)identifiers;
- (void)removeAllDeliveredNotifications;
- (void)setBadgeCount:(NSInteger)count withCompletionHandler:(void (^)(NSError *error))handler;   // (iPadOS 16)
@end
@protocol MSBDWNParts <NSObject>
+ (id)currentNotificationCenter;
+ (id)defaultSound;
+ (id)requestWithIdentifier:(NSString *)identifier content:(id)content trigger:(id)trigger;
- (NSInteger)authorizationStatus;
- (NSInteger)badgeSetting;
- (void)setTitle:(NSString *)title;
- (void)setBody:(NSString *)body;
- (void)setSound:(id)sound;
- (void)setUserInfo:(NSDictionary *)info;
- (id)notification;
- (id)request;
- (id)content;
- (NSString *)identifier;
- (NSDictionary *)userInfo;
- (void)sendSuccess:(id)value;
- (void)dispatchToGecko:(NSString *)type message:(id)message callback:(id)callback;
@end

typedef void (^WNAnswer)(NSInteger value);   // (what the engine keeps for the website: 0 nothing, 1 allowed, 2 refused)

id MABWAHostRuntimeGecko(void);              // (WebAppHostFixes.m: the running engine's side of the message line, nil before it runs)

static BOOL gWNOn = NO;
static NSString *gWNStart = nil, *gWNName = nil;
static NSArray *gWNScope = nil;
static NSUserDefaults *gWNDefaults = nil;
static int gWNState = MSBDWebAppNotifyNotAsked;                 // (Asking only here, never stored: a web app ended while it asks asks again)
static int gWNSystem = MSBDWebAppSystemAuthNotDetermined;       // (iPadOS's answer when last read)
static BOOL gWNFirst = NO;                                      // (nothing was stored when this start began, and iPadOS not read yet)
static NSInteger gWNSystemBadge = 2;                            // (iPadOS's badge setting: 0 never asked for, 1 off, 2 on)
static NSMutableArray<WNAnswer> *gWNWaiting = nil;              // (the pages waiting for the one question)
static MSBDWebAppBadge gWNApi, gWNTitle;
static BOOL gWNApiUsed = NO, gWNTitleFound = NO;
static BOOL gWNHeard = NO;                                      // (this start's pages said something about a number: until then the icon keeps its own)
static BOOL gWNAskedForNumber = NO;
static BOOL gWNUnkept = NO;                                     // (iPadOS asked and kept nothing: not asked again until the next start)
static NSInteger gWNWant = -1, gWNShown = -1;
static unsigned gWNTitleTurn = 0;
static BOOL gWNTitleGoing = NO;                                 // (the title lost its count: the number goes when kWNTitleRest is over)
static __weak id gWNTitleFrom = nil;                            // (the page line whose title gave the count)
static NSMapTable<id, NSString *> *gWNAt = nil;                 // (each page line's address: another website's title, a sign-in's, says nothing)
static NSMutableSet<NSString *> *gWNMine = nil, *gWNPosting = nil, *gWNGone = nil;
static NSMutableArray<NSDictionary *> *gWNTaps = nil;           // (taps on notifications of an earlier start, until the engine listens)
static BOOL gWNReady = NO;
static id gWNDelegate = nil;

static void WNLog(NSString *line) {   // (debug builds only; never a page's text or address)
#if DEBUG && !defined(MSBD_WA_NOTIFY_MACTEST)
    FILE *f = fopen("/tmp/msb-webnotify.log", "a");
    if (f) { fprintf(f, "%.3f %s\n", CFAbsoluteTimeGetCurrent(), line.UTF8String); fclose(f); }
#else
    (void)line;
#endif
}
static void WNMain(dispatch_block_t work) {
    if ([NSThread isMainThread]) work(); else dispatch_async(dispatch_get_main_queue(), work);
}
// iPadOS calls back on a thread of its own and lets go of our block there. Work that waits for it can hold the engine's own answer line, and the
// engine ends the app when that is let go of anywhere but on the main thread. So iPadOS's block holds a number only; the work waits here, for the
// main thread alone.
static NSMutableDictionary<NSNumber *, dispatch_block_t> *gWNWork = nil;
static NSNumber *WNKeep(dispatch_block_t work) {
    static unsigned long last = 0;
    if (!gWNWork) gWNWork = [NSMutableDictionary dictionary];
    NSNumber *n = @(++last);
    gWNWork[n] = [work copy];
    return n;
}
static dispatch_block_t WNTake(NSNumber *n) {
    dispatch_block_t work = gWNWork[n];
    [gWNWork removeObjectForKey:n];
    return work;
}

// ---- iPadOS's side -------------------------------------------------------------------------------------------------------------------------
#if defined(MSBD_WA_NOTIFY_MACTEST)
static BOOL WNInFront(void);
static void WNSetIconNumber(NSInteger n);
static void WNEngineEvent(NSString *tag, unsigned event);
static void WNLater(double seconds, dispatch_block_t work);
#else
static BOOL WNInFront(void) { return [UIApplication sharedApplication].applicationState == UIApplicationStateActive; }
static void WNSetIconNumber(NSInteger n) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [UIApplication sharedApplication].applicationIconBadgeNumber = n;   // (iPadOS 15)
#pragma clang diagnostic pop
}
// The engine's own word for what became of a notification it asked for: 0 shown, 1 tapped, 2 gone (never shown).
static void WNEngineEvent(NSString *tag, unsigned event) {
    static void (*say)(NSString *, NSUInteger) = NULL;
    if (!say) say = (void (*)(NSString *, NSUInteger))dlsym(RTLD_DEFAULT, "GeckoViewNotifyAlertListener");
    if (say) say(tag, event); else WNLog(@"the engine's notification call is missing");
}
static void WNLater(double seconds, dispatch_block_t work) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), work);
}
#endif
// Our own question, once, after Clear Website Data: iPadOS keeps its answer for the web app and never asks a second time.
// Every page that asks waits for its answer, so it always gets one. A sheet that is still going away (Clear Website Data's own) leaves no place for
// another: iPadOS drops what is put up then, without a word. So it waits for a place, some seconds at most; and a question that goes without a
// button, whoever takes it down, is "not decided": the page may ask again.
@interface MABWebAppNotifyEnd : NSObject   // (lives and ends with the question on the screen)
@property (nonatomic, copy) dispatch_block_t gone;
@end
@implementation MABWebAppNotifyEnd
- (void)dealloc { if (_gone) WNLater(0, _gone); }
@end
static UIViewController *WNAskPlace(void) {
    UIViewController *top = nil;
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if (![s isKindOfClass:[UIWindowScene class]] || s.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) {
            if (w.isHidden || w.windowLevel != UIWindowLevelNormal || !w.rootViewController) continue;
            if (w.isKeyWindow || !top) top = w.rootViewController;
        }
    }
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    return top.presentedViewController || top.isBeingPresented || !top.viewIfLoaded.window ? nil : top;
}
static void WNAskHere(int looks, void (^answered)(BOOL decided, BOOL allow)) {
    UIViewController *top = WNAskPlace();
    if (!top && looks > 1) { WNLater(kWNAskAgain, ^{ WNAskHere(looks - 1, answered); }); return; }
    if (!top) { answered(NO, NO); return; }
    __block BOOL said = NO;
    void (^once)(BOOL, BOOL) = ^(BOOL decided, BOOL allow) { if (said) return; said = YES; answered(decided, allow); };
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"“%@” Would Like to Send You Notifications", gWNName]
                                                               message:@"Notifications may include alerts, sounds, and icon badges." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Don’t Allow" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x) { once(YES, NO); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Allow" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x) { once(YES, YES); }]];
    static char kEnd;
    MABWebAppNotifyEnd *end = [MABWebAppNotifyEnd new];
    end.gone = ^{ once(NO, NO); };
    objc_setAssociatedObject(a, &kEnd, end, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [top presentViewController:a animated:YES completion:nil];
}

// The address of a page is one of the web app's. The engine writes some of them for people ("https://bücher.example/café"), and iPadOS 15 and 16
// read no address with such letters: then its plain form counts (never one the rule had to turn into https first).
static BOOL WNInScope(NSString *url) {
    if (MSBDWebAppScopeContains(gWNScope, url)) return YES;
    if (![url isKindOfClass:[NSString class]] || ![url hasPrefix:@"https://"] || [url canBeConvertedToEncoding:NSASCIIStringEncoding]) return NO;
    return MSBDWebAppScopeContains(gWNScope, MSBDWebAppStartURL(url, NULL, NULL));
}

static id<MSBDWNCenter> WNCenter(void) {
    Class c = objc_getClass("UNUserNotificationCenter");
    return [c respondsToSelector:@selector(currentNotificationCenter)] ? [(id)c currentNotificationCenter] : nil;
}

// ---- the web app's answer ------------------------------------------------------------------------------------------------------------------
static void WNSave(void) {
    int state = gWNState == MSBDWebAppNotifyAsking ? MSBDWebAppNotifyNotAsked : gWNState;
    [gWNDefaults setObject:@{ @"state": @(state), @"system": @(gWNSystem), @"used": @(gWNApiUsed), @"badge": @(gWNApi.count), @"over": @(gWNApi.overflow), @"shown": @(gWNShown) }
                    forKey:kWNStoreKey];
}
static void WNLoad(void) {
    NSDictionary *d = [gWNDefaults dictionaryForKey:kWNStoreKey];
    gWNFirst = d == nil;
    int (^num)(NSString *, int) = ^int(NSString *k, int none) { id v = d[k]; return [v isKindOfClass:[NSNumber class]] ? [v intValue] : none; };
    gWNState = num(@"state", MSBDWebAppNotifyNotAsked);
    if (!MSBDWebAppNotifyStateValid(gWNState) || gWNState == MSBDWebAppNotifyAsking) gWNState = MSBDWebAppNotifyNotAsked;
    gWNSystem = num(@"system", MSBDWebAppSystemAuthNotDetermined);
    gWNApiUsed = num(@"used", 0) != 0;
    gWNApi = MSBDWebAppBadgeMake(num(@"badge", 0), num(@"over", 0) != 0);
    gWNShown = num(@"shown", -1);
}
// iPadOS's settings for this web app, read again; then `then`, on the main thread. A web app iPadOS already allows from before this switch
// (nothing stored yet) starts as allowed.
static void WNWithSystem(dispatch_block_t then) {
    id<MSBDWNCenter> c = WNCenter();
    if (!c) { then(); return; }
    NSNumber *n = WNKeep(then);
    [c getNotificationSettingsWithCompletionHandler:^(id settings) {
        int sys = (int)[(id<MSBDWNParts>)settings authorizationStatus];
        NSInteger badge = [(id<MSBDWNParts>)settings badgeSetting];
        WNMain(^{
            dispatch_block_t work = WNTake(n);
            if (!work) return;
            BOOL first = gWNFirst;
            gWNFirst = NO;
            int next = first && gWNState == MSBDWebAppNotifyNotAsked ? MSBDWebAppNotifyFromSystem(sys) : MSBDWebAppNotifySynced(gWNState, gWNSystem, sys);
            gWNSystemBadge = badge;
            if (first || next != gWNState || sys != gWNSystem) { gWNState = next; gWNSystem = sys; WNSave(); }
            work();
        });
    }];
}
static NSInteger WNValue(void) { return MSBDWebAppNotifySiteValue(gWNState, YES); }
static void WNBadgeShow(void);

// The one question. Everyone who needs the answer while it is up waits for the same one.
static void WNAsk(WNAnswer answer) {
    WNWithSystem(^{
        if (gWNState == MSBDWebAppNotifyAsking) { [gWNWaiting addObject:[answer copy]]; return; }
        int kind = MSBDWebAppNotifyPromptKindFor(gWNState, gWNSystem);
        if (kind == MSBDWebAppNotifyPromptNone || (kind == MSBDWebAppNotifyPromptSystem && gWNUnkept)) { answer(WNValue()); return; }
        gWNState = MSBDWebAppNotifyRequested(gWNState);
        [gWNWaiting addObject:[answer copy]];
        void (^done)(BOOL, BOOL) = ^(BOOL decided, BOOL allow) {
            WNMain(^{
                gWNState = decided ? MSBDWebAppNotifyAnswered(gWNState, allow) : MSBDWebAppNotifyAborted(gWNState);
                WNSave();
                WNLog([NSString stringWithFormat:@"question %d answered: decided %d allow %d, state %d", kind, decided, allow, gWNState]);
                WNWithSystem(^{
                    // (it keeps none for a web app it does not know as one that may notify; without this it would ask at every message)
                    // (a question that could not even be asked says nothing about that)
                    if (decided && kind == MSBDWebAppNotifyPromptSystem && gWNSystem == MSBDWebAppSystemAuthNotDetermined) gWNUnkept = YES;
                    NSArray<WNAnswer> *all = [gWNWaiting copy];
                    [gWNWaiting removeAllObjects];
                    for (WNAnswer a in all) a(WNValue());
                    gWNWant = -1;
                    WNBadgeShow();
                });
            });
        };
        WNLog([NSString stringWithFormat:@"question %d", kind]);
        if (kind == MSBDWebAppNotifyPromptSystem) [WNCenter() requestAuthorizationWithOptions:1 | 2 | 4 completionHandler:^(BOOL granted, NSError *error) { done(error == nil, granted); }];   // (badge, sound, alert)
        else WNAskHere(kWNAskLooks, done);
    });
}

// ---- a page's notification -----------------------------------------------------------------------------------------------------------------
static void WNShow(NSString *tag, id title, id text, NSString *source, BOOL silent) {
    if (![tag isKindOfClass:[NSString class]] || !tag.length) return;
    [gWNGone removeObject:tag];
    [gWNPosting addObject:tag];
    void (^not)(void) = ^{ [gWNPosting removeObject:tag]; [gWNGone removeObject:tag]; WNEngineEvent(tag, 2); };
    // (between a page's start and our answer for it the engine can still have an old yes for a website that is not the web app's)
    if (!MSBDWebAppNotifySourceInScope(gWNScope, source)) { WNLater(0, not); return; }
    WNAsk(^(__unused NSInteger v) {
        NSString *t = nil, *b = nil;
        if ([gWNGone containsObject:tag] || !MSBDWebAppNotifyEffectiveDelivers(gWNState, gWNSystem)
            || !MSBDWebAppNotifySanitize(title, text, nil, nil, gWNStart, gWNScope, gWNName, &t, &b, NULL, NULL)) { not(); return; }
        id<MSBDWNParts> content = [objc_getClass("UNMutableNotificationContent") new];
        [content setTitle:t];
        [content setBody:b];
        if (!silent) [content setSound:[(id)objc_getClass("UNNotificationSound") defaultSound]];
        [content setUserInfo:@{ @"site": source }];
        id request = content ? [(id)objc_getClass("UNNotificationRequest") requestWithIdentifier:tag content:content trigger:nil] : nil;
        if (!request) { not(); return; }
        [WNCenter() addNotificationRequest:request withCompletionHandler:^(NSError *error) {
            WNMain(^{
                WNLog([NSString stringWithFormat:@"notification: title %lu, text %lu, error %ld", (unsigned long)t.length, (unsigned long)b.length, (long)error.code]);
                if (error) { not(); return; }
                [gWNPosting removeObject:tag];
                if ([gWNGone containsObject:tag]) {   // (the page took it back while iPadOS was putting it up)
                    [gWNGone removeObject:tag];
                    [WNCenter() removeDeliveredNotificationsWithIdentifiers:@[tag]];
                    return;
                }
                [gWNMine addObject:tag];
                WNEngineEvent(tag, 0);
            });
        }];
    });
}
static void WNClose(NSString *tag) {
    if (![tag isKindOfClass:[NSString class]] || !tag.length) return;
    if ([gWNPosting containsObject:tag]) [gWNGone addObject:tag];
    [gWNMine removeObject:tag];
    [WNCenter() removeDeliveredNotificationsWithIdentifiers:@[tag]];
}
// The taps on notifications of an earlier start: the engine's side finds the website's service worker (nothing else is left of such a page).
static void WNTapsOut(void) {
    id<MSBDWNParts> gecko = gWNReady ? MABWAHostRuntimeGecko() : nil;
    if (![gecko respondsToSelector:@selector(dispatchToGecko:message:callback:)]) return;
    for (NSDictionary *tap in gWNTaps) [gecko dispatchToGecko:@"MSBDWebApp:Tap" message:tap callback:nil];
    [gWNTaps removeAllObjects];
}
static void WNTapped(NSString *tag, NSDictionary *info) {
    if (![tag isKindOfClass:[NSString class]] || !tag.length) return;
    BOOL mine = [gWNMine containsObject:tag];
    WNLog([NSString stringWithFormat:@"tap: %@", mine ? @"of this start" : @"of an earlier start"]);
    if (mine) { [gWNMine removeObject:tag]; WNEngineEvent(tag, 1); return; }
    id site = [info isKindOfClass:[NSDictionary class]] ? info[@"site"] : nil;
    if (![site isKindOfClass:[NSString class]] || ![site length]) return;
    [gWNTaps addObject:@{ @"id": tag, @"site": site }];
    WNTapsOut();
}

@interface MABWebAppNotifyDelegate : NSObject
@end
@implementation MABWebAppNotifyDelegate
- (void)userNotificationCenter:(__unused id)center willPresentNotification:(__unused id)notification withCompletionHandler:(void (^)(NSUInteger options))handler {
    handler(1 << 1 | 1 << 3 | 1 << 4);   // (sound, list, banner: a web app in front shows it too)
}
- (void)userNotificationCenter:(__unused id)center didReceiveNotificationResponse:(id)response withCompletionHandler:(void (^)(void))handler {
    id<MSBDWNParts> request = [[(id<MSBDWNParts>)response notification] request];
    NSString *tag = [request identifier];
    NSDictionary *info = [(id<MSBDWNParts>)[request content] userInfo];
    WNMain(^{ WNTapped(tag, info); handler(); });
}
@end

// ---- the number on the icon ----------------------------------------------------------------------------------------------------------------
static void WNBadgeShow(void) {
    if (!gWNHeard) return;
    NSInteger want = MSBDWebAppBadgeIconNumber(MSBDWebAppBadgeEffective(gWNApi, gWNApiUsed, gWNTitle, gWNTitleFound));
    if (want == gWNWant) return;
    gWNWant = want;
    if (want == 0 && gWNShown <= 0) return;   // (there is none)
    WNWithSystem(^{
        if (gWNWant != want) return;          // (a newer one is on its way)
        if (want > 0 && !gWNAskedForNumber && WNInFront()) {
            // Never asked, and here is something to count: the same one question. Allowed before this switch, without the icon's number: iPadOS
            // adds it without a question.
            if (MSBDWebAppNotifyPromptKindFor(gWNState, gWNSystem) != MSBDWebAppNotifyPromptNone) { gWNAskedForNumber = YES; WNAsk(^(__unused NSInteger v) {}); return; }
            if (gWNState == MSBDWebAppNotifyGranted && gWNSystemBadge == 0) {
                gWNAskedForNumber = YES;
                [WNCenter() requestAuthorizationWithOptions:1 | 2 | 4 completionHandler:^(__unused BOOL granted, __unused NSError *error) { WNMain(^{ gWNWant = -1; WNBadgeShow(); }); }];
                return;
            }
        }
        if (!MSBDWebAppNotifyEffectiveDelivers(gWNState, gWNSystem)) { gWNWant = -1; return; }   // (looked at again in front: iPadOS's settings may allow it by then)
        id<MSBDWNCenter> c = WNCenter();
        if ([c respondsToSelector:@selector(setBadgeCount:withCompletionHandler:)]) [c setBadgeCount:want withCompletionHandler:nil];
        else WNSetIconNumber(want);
        gWNShown = want;
        WNSave();
        WNLog([NSString stringWithFormat:@"number %ld", (long)want]);
    });
}
// navigator.setAppBadge / clearAppBadge: count -1 is the call without a number (a mark: 1 on iPadOS), 0 clears.
static void WNBadgeCalled(id count, NSString *url) {
    if (![count isKindOfClass:[NSNumber class]] || !WNInScope(url)) return;
    double n = [count doubleValue];
    if (!isfinite(n)) return;
    gWNApi = n < 0 ? MSBDWebAppBadgeFlag() : n > kMSBDWebAppBadgeMax ? MSBDWebAppBadgeMake(kMSBDWebAppBadgeMax, YES) : MSBDWebAppBadgeFromNumber((long long)n);
    gWNApiUsed = YES;
    gWNHeard = YES;
    WNSave();
    WNBadgeShow();
}
static void WNLocated(id line, NSDictionary *m) {
    NSString *url = m[@"uri"];
    if ([m[@"isTopLevel"] isEqual:@NO] || ![url isKindOfClass:[NSString class]]) return;   // (a frame inside the page)
    if (!gWNAt) gWNAt = [NSMapTable weakToStrongObjectsMapTable];
    [gWNAt setObject:url forKey:line];
}
static void WNTitled(id from, id title) {
    MSBDWebAppBadge b;
    if (!WNInScope([gWNAt objectForKey:from])) return;
    BOOL found = MSBDWebAppTitleBadge(title, &b);
    if (found) {
        gWNTitleTurn++;
        gWNTitleGoing = NO;
        gWNTitle = b; gWNTitleFound = YES; gWNTitleFrom = from; gWNHeard = YES;
        WNBadgeShow();
        return;
    }
    if (gWNTitleFound && gWNTitleFrom && gWNTitleFrom != from) return;   // (another page of the web app: it says nothing about the count)
    if (gWNApiUsed) { gWNTitleFound = NO; return; }                      // (the website sets the number itself)
    if (gWNTitleGoing || (!gWNTitleFound && gWNShown <= 0)) return;      // (going already; or no count and none shown)
    gWNTitleGoing = YES;
    unsigned turn = ++gWNTitleTurn;
    WNLater(kWNTitleRest, ^{
        if (turn != gWNTitleTurn) return;
        gWNTitleGoing = NO;
        gWNTitleFound = NO; gWNTitle = MSBDWebAppBadgeClear(); gWNHeard = YES;
        WNBadgeShow();
    });
}

// ---- Clear Website Data, and the switch off again ------------------------------------------------------------------------------------------
static void WNNothingShown(void) {
    id<MSBDWNCenter> c = WNCenter();
    [c removeAllDeliveredNotifications];
    if ([c respondsToSelector:@selector(setBadgeCount:withCompletionHandler:)]) [c setBadgeCount:0 withCompletionHandler:nil];
    else WNSetIconNumber(0);
}
static void WNForget(void) {
    gWNState = MSBDWebAppNotifyCleared(gWNState);
    gWNApi = gWNTitle = MSBDWebAppBadgeClear();
    gWNApiUsed = gWNTitleFound = gWNTitleGoing = NO;
    gWNTitleTurn++;
    gWNShown = 0; gWNWant = -1;
    gWNFirst = gWNAskedForNumber = NO;   // (iPadOS's own yes from before does not count as this web app's answer any more)
    [gWNMine removeAllObjects];
    [gWNTaps removeAllObjects];
    WNSave();
    WNNothingShown();
    WNLog(@"forgotten");
}

// ---- the message line between the engine and the app ---------------------------------------------------------------------------------------
static void (*oWNToApp)(id, SEL, NSString *, id, id);
static void (*oWNShow)(id, SEL, NSString *, NSString *, NSString *, NSString *, BOOL);
static void (*oWNClose)(id, SEL, NSString *);
static void (*oWNSetDelegate)(id, SEL, id);

static void WNReply(id callback, id value) {
    if ([callback respondsToSelector:@selector(sendSuccess:)]) [(id<MSBDWNParts>)callback sendSuccess:value];
}
static void hWNToApp(id self, SEL _cmd, NSString *type, id message, id callback) {
    NSDictionary *m = [message isKindOfClass:[NSDictionary class]] ? message : nil;
    if ([type isEqualToString:@"GeckoView:PageTitleChanged"]) WNTitled(self, m[@"title"]);
    else if ([type isEqualToString:@"GeckoView:LocationChange"]) WNLocated(self, m);
    else if ([type isEqualToString:@"GeckoView:ContentPermission"] && [m[@"perm"] isEqual:kWNPermType]) {
        if (!WNInScope(m[@"uri"])) WNReply(callback, @2);
        else WNAsk(^(NSInteger v) { WNReply(callback, @(v)); });
        return;
    } else if ([type hasPrefix:@"MSBDWebApp:"]) {
        if ([type isEqualToString:@"MSBDWebApp:Badge"]) WNBadgeCalled(m[@"count"], m[@"url"]);
        else if ([type isEqualToString:@"MSBDWebApp:Site"]) {
            if (!WNInScope(m[@"url"])) WNReply(callback, @2);   // (at once: until then its old yes counts in the engine)
            else WNWithSystem(^{ WNReply(callback, @(WNValue())); });
        } else if ([type isEqualToString:@"MSBDWebApp:Inside"]) WNReply(callback, @(MSBDWebAppNotifyURLUsable(m[@"url"], gWNScope)));
        else if ([type isEqualToString:@"MSBDWebApp:Cleared"]) WNForget();
        else if ([type isEqualToString:@"MSBDWebApp:Ready"]) { gWNReady = YES; WNTapsOut(); }
        return;
    }
    if (oWNToApp) oWNToApp(self, _cmd, type, message, callback);
}
static void hWNShow(__unused id self, __unused SEL _cmd, NSString *tag, NSString *title, NSString *text, NSString *source, BOOL silent) {
    WNMain(^{ WNShow(tag, title, text, source, silent); });
}
static void hWNClose(__unused id self, __unused SEL _cmd, NSString *tag) { WNMain(^{ WNClose(tag); }); }
static void hWNSetDelegate(id self, SEL _cmd, id delegate) { if (oWNSetDelegate) oWNSetDelegate(self, _cmd, gWNDelegate ?: delegate); }

static BOOL WNHook(const char *const *names, SEL sel, IMP rep, IMP *orig) {
    if (*orig) return YES;
    Class c = Nil;
    for (int i = 0; names[i] && !c; i++) c = objc_getClass(names[i]);
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    if (!m) return NO;
#if defined(MSBD_WA_NOTIFY_MACTEST)
    *orig = method_setImplementation(m, rep);
#else
    MSHookMessageEx(c, sel, rep, orig);
#endif
    return *orig != NULL;
}
static BOOL WNInstall(void) {
    static const char *const line[] = { "GeckoView.GeckoEventDispatcherWrapper", "_TtC9GeckoView27GeckoEventDispatcherWrapper", NULL };
    static const char *const engine[] = { "GeckoView.GeckoRuntimeImpl", "_TtC9GeckoView16GeckoRuntimeImpl", NULL };
    static const char *const center[] = { "UNUserNotificationCenter", NULL };
    BOOL a = WNHook(line, sel_registerName("dispatchToSwift:message:callback:"), (IMP)hWNToApp, (IMP *)&oWNToApp);
    BOOL b = WNHook(engine, sel_registerName("showNotificationWithTag:title:text:source:silent:"), (IMP)hWNShow, (IMP *)&oWNShow);
    BOOL c = WNHook(engine, sel_registerName("closeNotificationWithTag:"), (IMP)hWNClose, (IMP *)&oWNClose);
    BOOL d = WNHook(center, @selector(setDelegate:), (IMP)hWNSetDelegate, (IMP *)&oWNSetDelegate);
    return a && b && c && d;
}
static BOOL WNPrepare(NSDictionary *info, NSUserDefaults *defaults) {
    NSDictionary *site = [info[@kMSBDWebAppSiteModeKey] isKindOfClass:[NSDictionary class]] ? info[@kMSBDWebAppSiteModeKey] : nil;
    gWNStart = site[@"StartURL"]; gWNScope = site[@"Scope"]; gWNName = info[@"CFBundleDisplayName"];
    if (!MSBDWebAppNotifyURLUsable(gWNStart, gWNScope) || ![gWNName isKindOfClass:[NSString class]]) return NO;
    gWNDefaults = defaults;
    gWNWaiting = [NSMutableArray array]; gWNTaps = [NSMutableArray array];
    gWNMine = [NSMutableSet set]; gWNPosting = [NSMutableSet set]; gWNGone = [NSMutableSet set];
    gWNDelegate = [MABWebAppNotifyDelegate new];
    gWNOn = YES;
    WNLoad();
    return YES;
}
// The switch was on before and is off now: what it left (the number, notifications, the answer) goes, once.
static void WNSwitchedOff(NSUserDefaults *defaults) {
    if (![defaults objectForKey:kWNStoreKey]) return;
    [defaults removeObjectForKey:kWNStoreKey];
    WNNothingShown();
}
static void WNFront(void) {   // (in front again: iPadOS's settings may have changed, and a number may still wait for its question)
    WNWithSystem(^{ if (gWNWant < 0) WNBadgeShow(); });
}

#if !defined(MSBD_WA_NOTIFY_MACTEST)
__attribute__((constructor))
static void MABWNotifyInit(void) {
    CFBundleRef main = CFBundleGetMainBundle();
    CFStringRef idRef = main ? CFBundleGetIdentifier(main) : NULL;
    char bid[128];
    if (!idRef || !CFStringGetCString(idRef, bid, sizeof bid, kCFStringEncodingUTF8) || !MSBDWAHostIsWebAppBundleID(bid)) return;
    NSDictionary *info = [NSBundle mainBundle].infoDictionary;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    if (!MSBDWebAppInfoNotifies(info)) {
        setenv(kWNEnv, "0", 1);   // (said in a word: for the engine an empty value is the same as none, and none means that this part was not loaded)
        if ([defaults objectForKey:kWNStoreKey]) [nc addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(__unused NSNotification *n) { WNSwitchedOff(defaults); }];
        return;
    }
    if (!WNPrepare(info, defaults)) return;
    setenv(kWNEnv, "1", 1);
    if (!WNInstall()) {
        __block id tok = nil;
        tok = [nc addObserverForName:NSBundleDidLoadNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(__unused NSNotification *n) {
            if (WNInstall() && tok) { [[NSNotificationCenter defaultCenter] removeObserver:tok]; tok = nil; }
        }];
    }
    // (before iPadOS hands over the tap that started the web app)
    [nc addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(__unused NSNotification *n) {
        WNLog([NSString stringWithFormat:@"started, hooks %d", WNInstall()]);
        [WNCenter() setDelegate:gWNDelegate];
    }];
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(__unused NSNotification *n) { WNFront(); }];
}
#endif
