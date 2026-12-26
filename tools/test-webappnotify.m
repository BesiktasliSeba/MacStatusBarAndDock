// test-webappnotify.m -- (570) appbridge/WebAppNotify.m itself with stand-ins for iPadOS's notification classes and the web engine's side: the
// one question and who gets its answer, a page's notification and its tap, the number on the icon from the badge calls or the page's title,
// Clear Website Data, the switch off again. Everything runs on the main thread and answers at once, so the order is the same every time.
#import <Foundation/Foundation.h>
#include <stdio.h>
#define MSBD_WA_NOTIFY_MACTEST 1
#ifndef WN_SOURCE
#define WN_SOURCE "../appbridge/WebAppNotify.m"
#endif
// UIKit's part in our own question, as UIKit does it: a controller that has something up, also something that is still going away, drops the next
// one without a word, and nobody holds what was dropped or taken down
@class UIWindow, UIViewController;
typedef NS_ENUM(NSInteger, UISceneActivationState) { UISceneActivationStateForegroundActive = 0, UISceneActivationStateBackground = 2 };
enum { UIAlertControllerStyleAlert = 1, UIAlertActionStyleDefault = 0, UIWindowLevelNormal = 0 };
static int gAskedHere = 0;
@interface UIView : NSObject
@property (weak) UIWindow *window;
@end
@implementation UIView
@end
@interface UIViewController : NSObject
@property (strong) UIViewController *presentedViewController; @property (weak) UIViewController *presentingViewController;
@property (getter=isBeingDismissed) BOOL beingDismissed; @property (getter=isBeingPresented) BOOL beingPresented;
@property (strong) UIView *view;
- (UIView *)viewIfLoaded;
- (void)presentViewController:(UIViewController *)c animated:(BOOL)a completion:(void (^)(void))done;
@end
@interface UIAlertAction : NSObject
@property (copy) void (^press)(UIAlertAction *);
+ (instancetype)actionWithTitle:(NSString *)t style:(NSInteger)s handler:(void (^)(UIAlertAction *))h;
@end
@implementation UIAlertAction
+ (instancetype)actionWithTitle:(NSString *)t style:(NSInteger)s handler:(void (^)(UIAlertAction *))h { (void)t; (void)s; UIAlertAction *a = [self new]; a.press = h; return a; }
@end
@interface UIAlertController : UIViewController
@property (strong) NSMutableArray<UIAlertAction *> *actions;
+ (instancetype)alertControllerWithTitle:(NSString *)t message:(NSString *)m preferredStyle:(NSInteger)s;
- (void)addAction:(UIAlertAction *)a;
@end
@implementation UIViewController
- (UIView *)viewIfLoaded { return self.view; }
- (void)presentViewController:(UIViewController *)c animated:(BOOL)a completion:(void (^)(void))done {
    (void)a; (void)done;
    if (self.presentedViewController || !self.view.window) return;
    self.presentedViewController = c; c.presentingViewController = self; c.view = [UIView new]; c.view.window = self.view.window;
    if ([c isKindOfClass:[UIAlertController class]]) gAskedHere++;
}
@end
@implementation UIAlertController
+ (instancetype)alertControllerWithTitle:(NSString *)t message:(NSString *)m preferredStyle:(NSInteger)s { (void)t; (void)m; (void)s; UIAlertController *a = [self new]; a.actions = [NSMutableArray array]; return a; }
- (void)addAction:(UIAlertAction *)a { [self.actions addObject:a]; }
@end
@interface UIWindow : UIView
@property (getter=isHidden) BOOL hidden; @property (getter=isKeyWindow) BOOL keyWindow; @property double windowLevel; @property (strong) UIViewController *rootViewController;
@end
@implementation UIWindow
@end
@interface UIScene : NSObject
@property UISceneActivationState activationState;
@end
@implementation UIScene
@end
@interface UIWindowScene : UIScene
@property (copy) NSArray<UIWindow *> *windows;
@end
@implementation UIWindowScene
@end
@interface UIApplication : NSObject
@property (copy) NSSet<UIScene *> *connectedScenes;
+ (UIApplication *)sharedApplication;
@end
@implementation UIApplication
+ (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [self new]; return a; }
@end
#include WN_SOURCE

static int gFails = 0;
static void Check(BOOL ok, NSString *what) { if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }

// ---- the stand-ins -------------------------------------------------------------------------------------------------------------------------
static NSMutableArray<NSString *> *gDid;       // what iPadOS and the engine were told, in order
static NSString *Did(void) { NSString *s = [gDid componentsJoinedByString:@"; "]; [gDid removeAllObjects]; return s; }
static int gAuth = 0; static NSInteger gBadgeSetting = 0;
static int gAsked = 0;
static BOOL gHold = NO, gAddFails = NO, gHoldAdd = NO, gFront = YES, gKeepsNone = NO;
static void (^gQuestion)(BOOL, NSError *) = nil; static void (^gAdded)(NSError *) = nil;
static NSMutableArray<dispatch_block_t> *gLater;
static dispatch_queue_t gOwnThread = nil;      // set: iPadOS answers on a thread of its own and lets go of the block there, last of all
static dispatch_semaphore_t gLetGo = nil;
static int gAnswers = 0, gGivenUp = 0, gGivenUpElsewhere = 0;   // the engine's answer lines: used, let go of, let go of off the main thread
static double gLaterAfter = 0;

@interface FakeSettings : NSObject
@property NSInteger authorizationStatus, badgeSetting;
@end
@implementation FakeSettings
@end
@interface UNMutableNotificationContent : NSObject
@property (copy) NSString *title, *body; @property id sound; @property (copy) NSDictionary *userInfo;
@end
@implementation UNMutableNotificationContent
@end
@interface UNNotificationSound : NSObject
+ (id)defaultSound;
@end
@implementation UNNotificationSound
+ (id)defaultSound { return @"ding"; }
@end
@interface UNNotificationRequest : NSObject
@property (copy) NSString *identifier; @property id content;
+ (id)requestWithIdentifier:(NSString *)i content:(id)c trigger:(id)t;
@end
@implementation UNNotificationRequest
+ (id)requestWithIdentifier:(NSString *)i content:(id)c trigger:(id)t { (void)t; UNNotificationRequest *r = [self new]; r.identifier = i; r.content = c; return r; }
@end
@interface FakeNotification : NSObject
@property id request;
@end
@implementation FakeNotification
@end
@interface FakeResponse : NSObject
@property id notification;
@end
@implementation FakeResponse
@end
@interface UNUserNotificationCenter : NSObject
@property (weak) id delegate;
+ (id)currentNotificationCenter;
@end
@implementation UNUserNotificationCenter
+ (id)currentNotificationCenter { static id c; if (!c) c = [self new]; return c; }
- (void)getNotificationSettingsWithCompletionHandler:(void (^)(id))h { FakeSettings *s = [FakeSettings new]; s.authorizationStatus = gAuth; s.badgeSetting = gBadgeSetting;
    if (gOwnThread) { dispatch_async(gOwnThread, ^{ h(s); dispatch_semaphore_wait(gLetGo, DISPATCH_TIME_FOREVER); }); return; }
    h(s);
}
- (void)requestAuthorizationWithOptions:(NSUInteger)o completionHandler:(void (^)(BOOL, NSError *))h {
    gAsked++; [gDid addObject:[NSString stringWithFormat:@"ask %lu", (unsigned long)o]];
    if (gAuth == 2) { gBadgeSetting = 2; h(YES, nil); return; }
    if (gHold) { gQuestion = h; return; }
    if (gKeepsNone) { h(NO, nil); return; }   // (the user's Allow is kept nowhere: 16.7.7, a web app without its key)
    gAuth = 2; gBadgeSetting = 2; h(YES, nil);
}
- (void)addNotificationRequest:(UNNotificationRequest *)r withCompletionHandler:(void (^)(NSError *))h {
    UNMutableNotificationContent *c = r.content;
    [gDid addObject:[NSString stringWithFormat:@"post %@ [%@|%@|%@|%@]", r.identifier, c.title, c.body, c.sound ?: @"-", c.userInfo[@"site"]]];
    if (gHoldAdd) { gAdded = h; return; }
    h(gAddFails ? [NSError errorWithDomain:@"x" code:4 userInfo:nil] : nil);
}
- (void)removeDeliveredNotificationsWithIdentifiers:(NSArray *)i { [gDid addObject:[@"take " stringByAppendingString:[i componentsJoinedByString:@","]]]; }
- (void)removeAllDeliveredNotifications { [gDid addObject:@"take all"]; }
- (void)setBadgeCount:(NSInteger)n withCompletionHandler:(void (^)(NSError *))h { [gDid addObject:[NSString stringWithFormat:@"number %ld", (long)n]]; if (h) h(nil); }
@end

__attribute__((objc_runtime_name("_TtC9GeckoView16GeckoRuntimeImpl"))) @interface FakeEngine : NSObject
- (void)showNotificationWithTag:(NSString *)g title:(NSString *)t text:(NSString *)x source:(NSString *)s silent:(BOOL)q;
- (void)closeNotificationWithTag:(NSString *)g;
@end
@implementation FakeEngine
- (void)showNotificationWithTag:(NSString *)g title:(NSString *)t text:(NSString *)x source:(NSString *)s silent:(BOOL)q { (void)g; (void)t; (void)x; (void)s; (void)q; [gDid addObject:@"the app layer's own"]; }
- (void)closeNotificationWithTag:(NSString *)g { (void)g; [gDid addObject:@"the app layer's own"]; }
@end
__attribute__((objc_runtime_name("_TtC9GeckoView27GeckoEventDispatcherWrapper"))) @interface FakeLine : NSObject
- (void)dispatchToSwift:(NSString *)t message:(id)m callback:(id)c;
@end
@implementation FakeLine
- (void)dispatchToSwift:(NSString *)t message:(id)m callback:(id)c { (void)m; (void)c; [gDid addObject:[@"on: " stringByAppendingString:t]]; }
@end
@interface FakeCallback : NSObject
@property id got; @property int calls;
@end
@implementation FakeCallback
- (void)sendSuccess:(id)v { self.got = v; self.calls++; gAnswers++; }
- (void)dealloc { gGivenUp++; if (![NSThread isMainThread]) gGivenUpElsewhere++; }
@end
@interface FakeGecko : NSObject
@end
@implementation FakeGecko
- (void)dispatchToGecko:(NSString *)t message:(NSDictionary *)m callback:(id)c { (void)c; [gDid addObject:[NSString stringWithFormat:@"%@ %@ %@", t, m[@"id"], m[@"site"]]]; }
@end
static FakeGecko *gGecko = nil;
id MABWAHostRuntimeGecko(void) { return gGecko; }
static BOOL WNInFront(void) { return gFront; }
static void WNSetIconNumber(NSInteger n) { [gDid addObject:[NSString stringWithFormat:@"old number %ld", (long)n]]; }
static void WNEngineEvent(NSString *tag, unsigned e) { [gDid addObject:[NSString stringWithFormat:@"%s %@", e == 0 ? "shown" : e == 1 ? "tapped" : "gone", tag]]; }
static void WNLater(double s, dispatch_block_t w) { gLaterAfter = s; [gLater addObject:[w copy]]; }
static void Answer(BOOL yes, NSError *e) { if (gQuestion) gQuestion(yes, e); else Check(NO, @"iPadOS's question is up"); }
// the web app's one window; our own question in it is answered by a button, or goes without one (somebody else took it down)
static UIWindow *Window(double level, BOOL hidden, BOOL key) {
    UIWindow *w = [UIWindow new]; w.windowLevel = level; w.hidden = hidden; w.keyWindow = key; w.rootViewController = [UIViewController new]; w.rootViewController.view = [UIView new]; w.rootViewController.view.window = w; return w;
}
static void Scene(NSArray<UIWindow *> *windows) { UIWindowScene *s = [UIWindowScene new]; s.windows = windows; [UIApplication sharedApplication].connectedScenes = [NSSet setWithObject:s]; }
static UIWindow *gWindow;
static void Here(BOOL decided, BOOL yes) {
    UIViewController *on = gWindow.rootViewController;
    @autoreleasepool {
        while (on.presentedViewController.presentedViewController) on = on.presentedViewController;
        UIAlertController *a = (UIAlertController *)on.presentedViewController;
        if (![a isKindOfClass:[UIAlertController class]]) { Check(NO, @"our own question is up"); return; }
        UIAlertAction *b = decided ? a.actions[yes ? 1 : 0] : nil;
        on.presentedViewController = nil;
        if (b) b.press(b);
    }
}
static BOOL gPlainOnly = NO; static id (*gReader)(id, SEL, NSString *);   // (iPadOS 15 and 16: no address with a letter outside ASCII is read)
static id PlainReader(id c, SEL s, NSString *a) { return gPlainOnly && ![a canBeConvertedToEncoding:NSASCIIStringEncoding] ? nil : gReader(c, s, a); }
static void Added(NSError *e) { if (gAdded) gAdded(e); else Check(NO, @"iPadOS has the notification"); }
static void RunLater(void) { NSArray *all = [gLater copy]; [gLater removeAllObjects]; for (dispatch_block_t b in all) b(); }

// ---- one web app, started ------------------------------------------------------------------------------------------------------------------
static NSUserDefaults *gUD;
static FakeLine *gLine, *gLine2; static FakeEngine *gEngine;
static NSDictionary *Info(BOOL on) {
    return @{ @"CFBundleDisplayName": @"Chat", @"SiteMode": @{ @"StartURL": @"https://chat.example.com/", @"Scope": @[@"https://*.example.com/"] },
              @"MSBDWebApp": on ? @{ @"template": @"t", @"notifications": @YES } : @{ @"template": @"t" } };
}
static void Start(void) {   // (a new start of the web app: everything in memory gone, the defaults kept)
    gWNState = 0; gWNSystem = 0; gWNSystemBadge = 2; gWNApi = gWNTitle = MSBDWebAppBadgeClear(); gWNApiUsed = gWNTitleFound = gWNTitleGoing = gWNHeard = gWNAskedForNumber = gWNReady = gWNUnkept = NO;
    gWNWant = gWNShown = -1; gWNTitleFrom = nil; gFront = YES; gHold = gHoldAdd = gAddFails = NO; [gLater removeAllObjects]; [gDid removeAllObjects];
    gGecko = nil; gQuestion = nil; gAdded = nil; gWindow = Window(0, NO, YES); Scene(@[gWindow]);
    WNPrepare(Info(YES), gUD);
    gWNAt = nil; for (FakeLine *l in @[gLine, gLine2]) [l dispatchToSwift:@"GeckoView:LocationChange" message:@{ @"uri": @"https://chat.example.com/", @"isTopLevel": @YES } callback:nil];
    [gDid removeAllObjects];
}
static void Fresh(int auth, NSInteger badge) { [gUD removeObjectForKey:kWNStoreKey]; gAuth = auth; gBadgeSetting = badge; gAsked = gAskedHere = 0; Start(); }
static id Tell(NSString *type, NSDictionary *m) { FakeCallback *c = [FakeCallback new]; [gLine dispatchToSwift:type message:m callback:c]; return c.calls == 1 ? c.got : c.calls ? @"twice" : nil; }
static id Ask(NSString *uri) { return Tell(@"GeckoView:ContentPermission", @{ @"perm": @"desktop-notification", @"uri": uri }); }
static void Title(NSString *t) { [gLine dispatchToSwift:@"GeckoView:PageTitleChanged" message:@{ @"title": t } callback:nil]; NSUInteger i = [gDid indexOfObject:@"on: GeckoView:PageTitleChanged"]; if (i != NSNotFound) [gDid removeObjectAtIndex:i]; }
static void At(FakeLine *line, NSString *url, BOOL top) { [line dispatchToSwift:@"GeckoView:LocationChange" message:@{ @"uri": url, @"isTopLevel": @(top) } callback:nil]; [gDid removeObject:@"on: GeckoView:LocationChange"]; }
static void Badge(NSNumber *n) { Tell(@"MSBDWebApp:Badge", @{ @"count": n, @"url": @"https://chat.example.com/x" }); }
static void Show(NSString *tag, NSString *t, NSString *b) { [gEngine showNotificationWithTag:tag title:t text:b source:@"chat.example.com" silent:NO]; }
static void Tap(NSString *tag, NSString *site) {
    UNMutableNotificationContent *c = [UNMutableNotificationContent new]; c.userInfo = site ? @{ @"site": site } : @{};
    FakeNotification *n = [FakeNotification new]; n.request = [UNNotificationRequest requestWithIdentifier:tag content:c trigger:nil];
    FakeResponse *r = [FakeResponse new]; r.notification = n;
    __block BOOL ended = NO;
    [gWNDelegate userNotificationCenter:nil didReceiveNotificationResponse:r withCompletionHandler:^{ ended = YES; }];
    if (!ended) [gDid addObject:@"iPadOS waits"];
}

int main(void) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    @autoreleasepool {
        gDid = [NSMutableArray array]; gLater = [NSMutableArray array];
        NSString *suite = [NSString stringWithFormat:@"msbd-test-webappnotify-%d", getpid()];
        gUD = [[NSUserDefaults alloc] initWithSuiteName:suite];
        gLine = [FakeLine new]; gLine2 = [FakeLine new]; gEngine = [FakeEngine new];
        gReader = (id (*)(id, SEL, NSString *))method_setImplementation(class_getClassMethod([NSURLComponents class], @selector(componentsWithString:)), (IMP)PlainReader);
        // the switch
        Check(!MSBDWebAppInfoNotifies(Info(NO)) && MSBDWebAppInfoNotifies(Info(YES)) && !MSBDWebAppInfoNotifies(@{ @"MSBDWebApp": @{ @"notifications": @1 } })
              && !MSBDWebAppInfoNotifies(@{ @"MSBDWebApp": @{ @"notifications": @"on" } }) && !MSBDWebAppInfoNotifies(@{ @"MSBDWebApp": @"x" }) && !MSBDWebAppInfoNotifies(nil), @"the switch: only a true boolean in our own dictionary is on");
        Check(!WNPrepare(@{ @"CFBundleDisplayName": @"Chat" }, gUD) && !gWNOn, @"a bundle without a website: nothing starts");
        Fresh(0, 0);
        Check(gWNOn && WNInstall() && WNInstall(), @"every hook finds its method, and a second look changes nothing");
        id other = [NSObject new];
        [(UNUserNotificationCenter *)WNCenter() setDelegate:other];
        Check([(UNUserNotificationCenter *)WNCenter() delegate] == gWNDelegate && gWNDelegate, @"the app layer's own answerer never takes ours away");

        // the question
        Check([Ask(@"https://chat.example.com/a") isEqual:@1] && gAsked == 1 && [Did() isEqualToString:@"ask 7"], @"a page asks: iPadOS's question, with the number, and the page is told yes");
        Check([Ask(@"https://other.example.com/") isEqual:@1] && [Ask(@"https://chat.example.com/a") isEqual:@1] && gAsked == 1, @"asked again, from another website of the web app too: no second question");
        Check([Ask(@"https://bank.test/") isEqual:@2] && gAsked == 1, @"a website outside the web app is refused without a question");
        Fresh(0, 0); gHold = YES;
        FakeCallback *c1 = [FakeCallback new], *c2 = [FakeCallback new];
        NSDictionary *m = @{ @"perm": @"desktop-notification", @"uri": @"https://chat.example.com/" };
        [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1]; [gLine2 dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c2];
        Check(gAsked == 1 && c1.calls == 0 && c2.calls == 0, @"two pages at once: one question");
        Check([[gUD dictionaryForKey:kWNStoreKey][@"state"] intValue] == 0, @"a question that is up is not kept as an answer");
        gAuth = 1; Answer(NO, nil);
        Check([c1.got isEqual:@2] && [c2.got isEqual:@2] && c1.calls == 1 && c2.calls == 1, @"no: both pages are told so, once");
        Start(); Check([Ask(@"https://chat.example.com/") isEqual:@2] && gAsked == 1, @"after a new start: still no, not asked again");
        gAuth = 2; Check([Ask(@"https://chat.example.com/") isEqual:@1] && gAsked == 1, @"switched on in Settings > Notifications: yes, without a question");
        gAuth = 1; Check([Tell(@"MSBDWebApp:Site", @{ @"url": @"https://chat.example.com/" }) isEqual:@2], @"switched off there: what the engine keeps follows");
        Fresh(0, 0); gHold = YES; c1 = [FakeCallback new];
        [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1]; Answer(NO, [NSError errorWithDomain:@"x" code:1 userInfo:nil]);
        Check([c1.got isEqual:@0] && gWNState == 0, @"the question could not be asked: no answer is made up, the page may ask again");
        gHold = NO; Check([Ask(@"https://chat.example.com/") isEqual:@1] && gAsked == 2, @"and when it asks again, iPadOS's question comes");
        Fresh(0, 0); gHold = YES; c1 = [FakeCallback new]; [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1]; gAuth = 2;
        Answer(NO, [NSError errorWithDomain:@"x" code:1 userInfo:nil]); Check([c1.got isEqual:@0], @"it failed, and iPadOS allows the web app by now: still no made-up no");
        Fresh(0, 0); gKeepsNone = YES; id kept = Ask(@"https://chat.example.com/"); (void)Did(); Show(@"17", @"a", @"b"); Show(@"18", @"a", @"b"); Title(@"(1) Chat");
        Check([kept isEqual:@0] && gAsked == 1 && [Did() isEqualToString:@"gone 17; gone 18"], @"iPadOS keeps no answer: not asked again at every message, and no made-up no");
        Start(); Ask(@"https://chat.example.com/"); Check(gAsked == 2, @"the next start may ask once more"); gKeepsNone = NO;
        Fresh(2, 0); Check([Ask(@"https://chat.example.com/") isEqual:@1] && gAsked == 0, @"a web app iPadOS allowed before the switch: yes, without a question");
        Check([Tell(@"MSBDWebApp:Site", @{ @"url": @"https://bank.test/" }) isEqual:@2] && [Tell(@"MSBDWebApp:Site", @{ @"url": @"https://chat.example.com/" }) isEqual:@1], @"the engine's kept answers: ours for the web app's websites, no for any other");
        Fresh(0, 0); Check([Tell(@"MSBDWebApp:Site", @{ @"url": @"https://chat.example.com/" }) isEqual:@0] && gAsked == 0, @"never asked: the engine keeps nothing, and looking is not asking");
        (void)Did(); [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:@{ @"perm": @"geolocation", @"uri": @"https://chat.example.com/" } callback:nil];
        [gLine dispatchToSwift:@"GeckoView:PageStop" message:nil callback:nil];
        Check([Did() isEqualToString:@"on: GeckoView:ContentPermission; on: GeckoView:PageStop"], @"every other question and message goes on to the app layer");

        // a page's notification
        Fresh(2, 2);
        Show(@"11", @"Ann\n\n  B", @"Hi \u202Ethere");
        Check([Did() isEqualToString:@"post 11 [Ann B|Hi there|ding|chat.example.com]; shown 11"], @"a notification: its texts cleaned, then the page hears that it is shown");
        [gEngine showNotificationWithTag:@"12" title:@"" text:@"x" source:@"chat.example.com" silent:YES];
        Check([Did() isEqualToString:@"post 12 [Chat|x|-|chat.example.com]; shown 12"], @"no title: the web app's name; silent: no sound");
        Tap(@"11", @"chat.example.com"); Check([Did() isEqualToString:@"tapped 11"], @"a tap: the page is told");
        [gEngine closeNotificationWithTag:@"12"]; Check([Did() isEqualToString:@"take 12"], @"the page takes its notification back");
        gAddFails = YES; Show(@"13", @"a", @"b"); Check([Did() hasSuffix:@"; gone 13"], @"iPadOS does not take it: the page hears that"); gAddFails = NO;
        gHoldAdd = YES; Show(@"14", @"a", @"b"); [gEngine closeNotificationWithTag:@"14"]; (void)Did(); Added(nil);
        Check([Did() isEqualToString:@"take 14"], @"taken back while iPadOS was putting it up: gone, and not said to be shown"); gHoldAdd = NO;
        Show(@"14", @"a", @"b"); Check([Did() hasSuffix:@"; shown 14"], @"the same name again afterwards: shown");
        // whose it is: the engine names the website of each one; between a page's start and our answer it can still have an old yes for another
        void (^from)(NSString *, NSString *) = ^(NSString *tag, NSString *site) { [gEngine showNotificationWithTag:tag title:@"a" text:@"b" source:site silent:NO]; RunLater(); };
        from(@"141", @"login.test"); Check([Did() isEqualToString:@"gone 141"], @"another website's: not put up, and its page hears that");
        from(@"142", nil); from(@"143", @""); from(@"144", @"chat.example.com:8443"); from(@"145", @"chat.example.com.login.test"); from(@"146", @"chat.example.com/@login.test");
        Check([Did() isEqualToString:@"gone 142; gone 143; gone 144; gone 145; gone 146"], @"nor one of nobody, of another port, or with a name that only looks alike");
        from(@"147", @"team.example.com"); Check([Did() hasPrefix:@"post 147 "], @"another website of the web app: put up");
        NSArray *wide = gWNScope; NSString *was = gWNStart; gWNScope = @[@"https://example.com:8443/app/"]; gWNStart = @"https://example.com:8443/app/"; from(@"148", @"example.com:8443"); Check([Did() hasPrefix:@"post 148 "], @"a web app that is one folder of a website: its website is named without the folder"); gWNScope = wide; gWNStart = was;
        Fresh(0, 0); from(@"149", @"login.test"); Check(gAsked == 0 && [Did() isEqualToString:@"gone 149"], @"nor does another website's bring up the question"); Fresh(2, 2);
        gAuth = 1; Show(@"15", @"a", @"b"); Check([Did() isEqualToString:@"gone 15"], @"switched off in Settings meanwhile: nothing is put up");
        Fresh(0, 0); Show(@"16", @"a", @"b"); Check([Did() isEqualToString:@"ask 7; post 16 [a|b|ding|chat.example.com]; shown 16"], @"the engine still had a yes from before the switch: iPadOS is asked at the first one");
        __block NSUInteger how = 0; [gWNDelegate userNotificationCenter:nil willPresentNotification:nil withCompletionHandler:^(NSUInteger o) { how = o; }];
        Check(how == 26, @"in front too: banner, list, sound");

        // a tap on one from an earlier start
        Fresh(2, 2); Tap(@"21", @"chat.example.com"); Check([Did() isEqualToString:@""], @"a tap from an earlier start waits for the engine");
        gGecko = [FakeGecko new]; Tell(@"MSBDWebApp:Ready", @{}); Check([Did() isEqualToString:@"MSBDWebApp:Tap 21 chat.example.com"], @"the engine listens: it gets the tap");
        Tap(@"22", @"chat.example.com"); Tap(@"23", nil); Check([Did() isEqualToString:@"MSBDWebApp:Tap 22 chat.example.com"], @"later ones go at once; one that is not ours goes nowhere");

        // the number: the badge calls
        Fresh(2, 2);
        Badge(@3); Badge(@3); Badge(@120); Badge(@-1); Badge(@0); Badge(@0);
        Check([Did() isEqualToString:@"number 3; number 99; number 1; number 0"], @"setAppBadge(3), (120), (), then clearAppBadge(): each change once");
        Tell(@"MSBDWebApp:Badge", @{ @"count": @4, @"url": @"https://bank.test/" }); Tell(@"MSBDWebApp:Badge", @{ @"count": @"4", @"url": @"https://chat.example.com/" });
        Tell(@"MSBDWebApp:Badge", @{ @"count": @(NAN), @"url": @"https://chat.example.com/" }); Check([Did() isEqualToString:@""], @"another website's number, and what is none, change nothing");
        Badge(@7); (void)Did(); Start(); Title(@"Chat"); RunLater(); Check([Did() isEqualToString:@""], @"a new start: the number the website set stays, whatever the title says");
        Badge(@0); Check([Did() isEqualToString:@"number 0"], @"and the website can take it away");
        // the number: the page's title
        Fresh(2, 2); Title(@"Chat"); Check([Did() isEqualToString:@""] && !gLater.count, @"a title without a count: nothing, and nothing waits");
        Title(@"(3) Chat"); Title(@"(3) Chat"); Title(@"(4) Chat"); Check([Did() isEqualToString:@"number 3; number 4"], @"\"(3) Chat\": 3, then 4");
        Title(@"Ann writes"); Check([Did() isEqualToString:@""] && gLater.count == 1 && gLaterAfter == kWNTitleRest, @"the title blinks: the number stays for now");
        Title(@"Ann writes again"); Check(gLater.count == 1, @"a title that goes on changing does not put the end off");
        Title(@"(4) Chat"); RunLater(); Check([Did() isEqualToString:@""], @"the count is back in time: the number never went");
        Title(@"Chat"); RunLater(); Check([Did() isEqualToString:@"number 0"], @"no count for good: the number goes");
        Title(@"(2) Chat"); (void)Did(); [gLine2 dispatchToSwift:@"GeckoView:PageTitleChanged" message:@{ @"title": @"Sign in" } callback:nil]; RunLater(); [gDid removeObject:@"on: GeckoView:PageTitleChanged"];
        Check([Did() isEqualToString:@""], @"another page's title says nothing about this one's count");
        Badge(@9); Title(@"(5) Chat"); Check([Did() isEqualToString:@"number 9"], @"the badge calls win over the title");
        Fresh(2, 2); Title(@"(6) Chat"); (void)Did(); Start(); Title(@"Chat"); RunLater(); Check([Did() isEqualToString:@"number 0"], @"read elsewhere meanwhile: the next start's title takes the old number away");
        // the number needs iPadOS's yes
        Fresh(0, 0); Title(@"(1) Chat"); Check([Did() isEqualToString:@"ask 7; number 1"], @"something to count, never asked: the one question, then the number");
        Fresh(0, 0); gFront = NO; Title(@"(1) Chat"); Check([Did() isEqualToString:@""], @"hidden: no question"); gFront = YES; WNFront(); Check([Did() isEqualToString:@"ask 7; number 1"], @"in front again: now");
        Fresh(1, 0); Title(@"(1) Chat"); Title(@"(2) Chat"); WNFront(); Check([Did() isEqualToString:@""] && gAsked == 0, @"refused: no number, no question");
        gAuth = 2; gBadgeSetting = 2; WNFront(); Check([Did() isEqualToString:@"number 2"] && gAsked == 0, @"allowed in iPadOS's Settings meanwhile: the number that is due comes, without a question");
        // another website in the web app (a sign-in page): its title is not the web app's
        Fresh(2, 2); Title(@"(3) Chat"); (void)Did(); At(gLine, @"https://login.test/", YES); Title(@"(9) Sign in"); Check([Did() isEqualToString:@""], @"another website's title sets no number");
        Title(@"Sign in"); RunLater(); Check([Did() isEqualToString:@""], @"and takes none away");
        At(gLine, @"https://chat.example.com/x", YES); Title(@"(4) Chat"); Check([Did() isEqualToString:@"number 4"], @"back in the web app: its title counts again");
        At(gLine, @"https://ad.test/", NO); Title(@"(5) Chat"); Check([Did() isEqualToString:@"number 5"], @"a frame inside the page changes nothing");
        Fresh(0, 0); At(gLine2, @"https://login.test/", YES); [gLine2 dispatchToSwift:@"GeckoView:PageTitleChanged" message:@{ @"title": @"(9) Sign in" } callback:nil]; Check(gAsked == 0 && gAskedHere == 0, @"nor brings its title the question");
        gWNAt = nil; Title(@"(6) Chat"); [gDid removeAllObjects]; Check(gAsked == 0 && !gWNTitleFound, @"a page without a known address: nothing");
        Fresh(2, 0); Title(@"(1) Chat"); Check([Did() isEqualToString:@"ask 7; number 1"] && gWNState == MSBDWebAppNotifyGranted, @"allowed before, without the icon's number: iPadOS adds it (it asks nobody)");

        // an address as the engine writes it for people, on an iPadOS that reads none with such letters
        Fresh(2, 2); gPlainOnly = YES; At(gLine, @"https://chat.example.com/caf\u00e9?q=\u4e2d", YES); Title(@"(3) Chat"); Check([Did() isEqualToString:@"number 3"], @"iPadOS 15 and 16: the title counts on a page with other letters in its address too");
        At(gLine, @"https://login.test/caf\u00e9", YES); Title(@"(9) Chat"); At(gLine, @"http://chat.example.com/caf\u00e9", YES); Title(@"(8) Chat"); Check([Did() isEqualToString:@""], @"and still not another website's, nor one without https");
        Fresh(0, 0); Check([Ask(@"https://b\u00fccher.example.com/") isEqual:@1] && gAsked == 1 && [Ask(@"https://b\u00fccher.test/") isEqual:@2], @"a website with such a name may ask, one outside still not"); gPlainOnly = NO;

        // Clear Website Data
        Fresh(2, 2); Ask(@"https://chat.example.com/"); Badge(@3); Show(@"31", @"a", @"b"); (void)Did();
        [gLine dispatchToSwift:@"MSBDWebApp:Cleared" message:@{} callback:nil];
        Check([Did() isEqualToString:@"take all; number 0"] && gWNState == MSBDWebAppNotifyNotAsked, @"website data cleared: number, notifications and answer are gone");
        Check([Tell(@"MSBDWebApp:Site", @{ @"url": @"https://chat.example.com/" }) isEqual:@0], @"and iPadOS's own yes does not bring the answer back");
        Fresh(2, 2); [gLine dispatchToSwift:@"MSBDWebApp:Cleared" message:@{} callback:nil]; (void)Did();
        Check([Tell(@"MSBDWebApp:Site", @{ @"url": @"https://chat.example.com/" }) isEqual:@0], @"nor when it is the first thing that ever happens");
        Start(); c1 = [FakeCallback new]; [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1];
        Check(gAskedHere == 1 && gAsked == 0 && c1.calls == 0, @"the page asks again: our own question (iPadOS asks only once)");
        Here(YES, NO); Check([c1.got isEqual:@2] && [Ask(@"https://chat.example.com/") isEqual:@2] && gAskedHere == 1, @"no there: no, and not asked again");
        [gLine dispatchToSwift:@"MSBDWebApp:Cleared" message:@{} callback:nil]; c1 = [FakeCallback new]; [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1]; Here(YES, YES);
        Check([c1.got isEqual:@1], @"cleared once more, yes: yes");
        // our own question has no place while Clear Website Data's own sheet is still going away; and it can be taken down by somebody else
        FakeCallback *(^cleared)(void) = ^{ Fresh(2, 2); [gLine dispatchToSwift:@"MSBDWebApp:Cleared" message:@{} callback:nil]; return [FakeCallback new]; };
        UIViewController *(^going)(void) = ^{ UIViewController *v = [UIViewController new]; v.view = [UIView new]; v.view.window = gWindow; v.beingDismissed = YES; gWindow.rootViewController.presentedViewController = v; return v; };
        c1 = cleared(); going(); [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1]; BOOL early = gAskedHere != 0 || c1.calls != 0;
        gWindow.rootViewController.presentedViewController.beingDismissed = NO; gWindow.rootViewController.presentedViewController.beingPresented = YES; RunLater(); early |= gAskedHere != 0;
        gWindow.rootViewController.presentedViewController = nil; RunLater(); Check(!early && gAskedHere == 1, @"another sheet is still going away, or just coming: the question comes as soon as it is gone");
        if (gAskedHere == 1) Here(YES, YES);
        Check([c1.got isEqual:@1] && c1.calls == 1, @"and its answer reaches the page");
        c1 = cleared(); going(); [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1]; for (int i = 0; i < 40 && !c1.calls; i++) RunLater();
        Check([c1.got isEqual:@0] && gAskedHere == 0 && gWNState == MSBDWebAppNotifyNotAsked, @"no place for some seconds: no made-up answer, and the page is not left waiting");
        gWindow.rootViewController.presentedViewController = nil; c2 = [FakeCallback new];
        @autoreleasepool { [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c2]; }   // (as in an app: what was made for one message goes with it)
        Check(gAskedHere == 1, @"asked again later: the question is there");
        if (gAskedHere == 1) Here(NO, NO);
        RunLater(); Check([c2.got isEqual:@0] && c2.calls == 1 && gWNState == MSBDWebAppNotifyNotAsked, @"it goes away without an answer: no made-up one, and the page is not left waiting");
        c1 = cleared(); UIWindow *keys = Window(1, NO, NO), *shut = Window(0, YES, NO); gWindow.keyWindow = NO; Scene(@[keys, shut, gWindow]); [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1];
        Check([gWindow.rootViewController.presentedViewController isKindOfClass:[UIAlertController class]] && !keys.rootViewController.presentedViewController && !shut.rootViewController.presentedViewController, @"it comes up in the web app's own window, not in one above it or a hidden one");
        c1 = cleared(); ((UIWindowScene *)[UIApplication sharedApplication].connectedScenes.anyObject).activationState = UISceneActivationStateBackground; [gLine dispatchToSwift:@"GeckoView:ContentPermission" message:m callback:c1];
        for (int i = 0; i < 40 && !c1.calls; i++) RunLater(); Check([c1.got isEqual:@0] && gAskedHere == 0, @"the web app is not on the screen: no question behind the user's back, no made-up answer");

        // iPadOS calls back on a thread of its own: the engine's answer line is given up on the main thread all the same (else the engine ends the app)
        Fresh(2, 2); gOwnThread = dispatch_queue_create("own", DISPATCH_QUEUE_SERIAL); gLetGo = dispatch_semaphore_create(0);
        for (NSString *type in @[@"MSBDWebApp:Site", @"GeckoView:ContentPermission"]) {
            gAnswers = gGivenUp = gGivenUpElsewhere = 0;
            @autoreleasepool {
                [gLine dispatchToSwift:type message:@{ @"perm": @"desktop-notification", @"uri": @"https://chat.example.com/", @"url": @"https://chat.example.com/" } callback:[FakeCallback new]];
                for (int i = 0; i < 400 && !gAnswers; i++) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, true);
            }
            dispatch_semaphore_signal(gLetGo); dispatch_sync(gOwnThread, ^{});
            Check(gAnswers == 1 && gGivenUp == 1 && gGivenUpElsewhere == 0, [type stringByAppendingString:@": answered once, its line let go of on the main thread"]);
        }
        c1 = [FakeCallback new]; [gLine dispatchToSwift:@"MSBDWebApp:Site" message:@{ @"url": @"https://login.test/" } callback:c1]; BOOL atOnce = c1.calls == 1 && [c1.got isEqual:@2];
        for (int i = 0; i < 400 && !c1.calls; i++) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, true);
        if (!atOnce) { dispatch_semaphore_signal(gLetGo); dispatch_sync(gOwnThread, ^{}); }
        Check(atOnce, @"another website is told no at once, without waiting for iPadOS");
        Check(gWNWork.count == 0, @"and nothing goes on waiting"); gOwnThread = nil; (void)Did();

        // the switch off again
        (void)Did(); WNSwitchedOff(gUD); Check([Did() isEqualToString:@"take all; number 0"] && ![gUD objectForKey:kWNStoreKey], @"the switch off again: what it left goes");
        WNSwitchedOff(gUD); Check([Did() isEqualToString:@""], @"and only once; a web app that never had it is not touched");
        [gUD removePersistentDomainForName:suite];
    }
    printf(gFails ? "FAIL  %d check(s)\n" : "PASS  all\n", gFails);
    return gFails ? 1 : 0;
}
