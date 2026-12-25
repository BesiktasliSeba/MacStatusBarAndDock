// test-scenefollow.m -- statusbar/SceneFollow.h against stand-ins that do what SpringBoard 16.6's scene managers, handles and app transition do (read from
// its code: the strong and the weak handle table, the handle emptied when its scene ends and given out again as it is, the scenes moved by the
// handles' own scenes, the scene that ends asked for at the manager its settings name). See test-scenefollow.sh.
#include FOLLOW_H
static int fails;
static void row(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }

@class SBSceneManager, TabHandle;
@interface Scene : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, weak) SBSceneManager *display;   // (its settings' display configuration)
@property (nonatomic) BOOL ended;
- (BOOL)isValid;
@end
@implementation Scene
- (BOOL)isValid { return !self.ended; }
@end
@interface TabHandle : NSObject
@property (nonatomic, copy) NSString *sceneIdentifier;
@property (nonatomic, strong) Scene *scene;
@property (nonatomic, weak) SBSceneManager *manager;
- (id)sceneIfExists;
- (id)displayIdentity;
@end
static NSMutableDictionary<NSString *, Scene *> *gRunning;   // (the scene monitor: a new handle finds the running scene there)
static NSMutableArray<SBSceneManager *> *gManagers;
static int gAsked, gOther, gMoves, gTwice;   // (lists read, those of another type, moves, moves of a scene the manager does not hold)
static void (^gWillMove)(void);   // (an observer: a manager tells of a move before it does it)
static NSString *gAssert;   // ("Scene destroyed did not match the scene being tracked": SpringBoard ends)

@interface SBSceneManager : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) NSMutableDictionary<NSString *, TabHandle *> *persistent;
@property (nonatomic, strong) NSMapTable<NSString *, TabHandle *> *transient;   // (weak: a handle lives here only while something else holds it)
@property (nonatomic, strong) NSMutableSet<Scene *> *scenes;
@property (nonatomic) BOOL gone;   // (its display was unplugged and nothing held it any more)
- (BOOL)isValid;
- (id)displayIdentity;
@end
@implementation TabHandle
- (id)sceneIfExists { return self.scene; }
- (id)displayIdentity { return self.manager.name; }
@end
@implementation SBSceneManager
- (instancetype)init { self = [super init]; _persistent = [NSMutableDictionary dictionary]; _transient = [NSMapTable strongToWeakObjectsMapTable]; _scenes = [NSMutableSet set]; return self; }
- (NSSet *)allScenes { gAsked++; return [self.scenes copy]; }
- (BOOL)isValid { return !self.gone; }
- (id)displayIdentity { return self.name; }
- (TabHandle *)handleFor:(NSString *)identifier {   // fetchOrCreateApplicationSceneHandleForRequest:
    TabHandle *h = self.persistent[identifier] ?: [self.transient objectForKey:identifier];
    if (h) return h;
    h = [TabHandle new]; h.sceneIdentifier = identifier; h.manager = self;
    Scene *s = gRunning[identifier];
    if (s.isValid) h.scene = s;
    [self.transient setObject:h forKey:identifier];
    return h;
}
- (void)add:(Scene *)s {
    if (self.gone) { gAssert = @"cannot respond to non-destruction scene events after invalidation"; return; }
    TabHandle *h = [self handleFor:s.identifier];
    self.persistent[s.identifier] = h; [self.transient removeObjectForKey:s.identifier];
    [self.scenes addObject:s]; h.scene = s;   // _noteSceneCreated:
}
- (void)drop:(Scene *)s {
    TabHandle *h = self.persistent[s.identifier];
    if (h) { [self.persistent removeObjectForKey:s.identifier]; [self.transient setObject:h forKey:s.identifier]; }
    [self.scenes removeObject:s];
}
- (void)moveScene:(Scene *)s toSceneManager:(SBSceneManager *)to { gMoves++; if (![self.scenes containsObject:s]) gTwice++; if (gWillMove) gWillMove(); [self drop:s]; s.display = to; [to add:s]; }
- (void)ended:(Scene *)s {   // sceneManager:didDestroyScene: at the manager the scene's settings name
    TabHandle *h = self.persistent[s.identifier] ?: [self.transient objectForKey:s.identifier];
    if (h && h.scene != s) { gAssert = @"Scene destroyed did not match the scene being tracked"; return; }
    [self drop:s]; h.scene = nil;
}
@end
@interface OtherManager : NSObject   // (a manager another iPadOS might have: its move takes an identity, its list is a number)
@end
@implementation OtherManager
- (long long)allScenes { gOther++; return 7; }
@end

@interface SBSceneManagerCoordinator : NSObject
+ (instancetype)sharedInstance;
- (void)enumerateSceneManagersWithBlock:(void (^)(id manager))block;
@end
static NSArray *gList;   // (nil: gManagers)
@implementation SBSceneManagerCoordinator
+ (instancetype)sharedInstance { static id c; return c = c ?: [self new]; }
- (void)enumerateSceneManagersWithBlock:(void (^)(id))block { for (id m in gList ?: gManagers) block(m); }
@end
@interface WindowScene : NSObject
@property (nonatomic, strong) id sceneManager;
@end
@implementation WindowScene
@end
@interface Entity : NSObject
@property (nonatomic, strong) id sceneHandle;
@end
@implementation Entity
@end
static BOOL gFollow;   // (our call before SpringBoard's step)
@interface SBToAppsWorkspaceTransaction : NSObject
@property (nonatomic, strong) id layoutTransaction;
@property (nonatomic, strong) NSSet *toApplicationSceneEntities;
@property (nonatomic, strong) WindowScene *windowScene;
@end
@implementation SBToAppsWorkspaceTransaction
- (void)transaction:(id)t performTransitionWithCompletion:(void (^)(void))done {
    if (gFollow) (void)MSBDSceneFollowBefore(self, t);
    if (t == self.layoutTransaction) {
        NSMutableSet *mine = [NSMutableSet set];
        for (Entity *e in self.toApplicationSceneEntities) { Scene *s = ((TabHandle *)e.sceneHandle).sceneIfExists; if (s) [mine addObject:s]; }
        SBSceneManager *to = self.windowScene.sceneManager, *from = nil;
        for (SBSceneManager *m in gManagers) if (!from && ![m isEqual:to] && [m.scenes intersectsSet:mine]) from = m;
        for (Scene *s in mine) [from moveScene:s toSceneManager:to];   // (every one of them, by the first manager that holds one)
        for (Entity *e in self.toApplicationSceneEntities) {   // (the transition writes the display into the scene's settings by its identifier)
            Scene *s = gRunning[((TabHandle *)e.sceneHandle).sceneIdentifier];
            if (s) s.display = to; else { s = [Scene new]; s.identifier = ((TabHandle *)e.sceneHandle).sceneIdentifier; s.display = to; gRunning[s.identifier] = s; [to add:s]; }
        }
    }
    if (done) done();
}
@end

static SBSceneManager *gPad, *gTV;
static NSMutableArray *gHeld;   // (what still holds the handles of a stage that is gone: the layout before, a recents list)
static void start(void) {
    gRunning = [NSMutableDictionary dictionary]; gPad = [SBSceneManager new]; gTV = [SBSceneManager new]; gPad.name = @"iPad"; gTV.name = @"TV";
    gManagers = [@[gPad, gTV] mutableCopy]; gList = nil; gAssert = nil; gAsked = gOther = gMoves = gTwice = 0; gWillMove = nil; gHeld = [NSMutableArray array];
}
static SBToAppsWorkspaceTransaction *transition(NSArray<NSString *> *ids, SBSceneManager *to) {
    SBToAppsWorkspaceTransaction *t = [SBToAppsWorkspaceTransaction new];
    NSMutableSet *es = [NSMutableSet set];
    for (NSString *i in ids) { Entity *e = [Entity new]; e.sceneHandle = [to handleFor:i]; [gHeld addObject:e.sceneHandle]; [es addObject:e]; }
    t.toApplicationSceneEntities = es; t.windowScene = [WindowScene new]; t.windowScene.sceneManager = to; t.layoutTransaction = [NSObject new];
    return t;
}
static void openOn(NSArray<NSString *> *ids, SBSceneManager *to) { SBToAppsWorkspaceTransaction *t = transition(ids, to); [t transaction:t.layoutTransaction performTransitionWithCompletion:nil]; }
static void quit(NSString *i) {   // (the process ends: the coordinator asks the manager the scene's settings name)
    Scene *s = gRunning[i]; [gRunning removeObjectForKey:i];
    s.ended = YES; [s.display ended:s];
}
static int rounds(int n, SBSceneManager *a, SBSceneManager *b) {   // open on a, move to b, quit: the rounds without SpringBoard's end
    for (int k = 0; k < n; k++) { openOn(@[@"app"], a); openOn(@[@"app"], b); quit(@"app"); if (gAssert) return k; }
    return n;
}

int main(void) { @autoreleasepool {
    start(); gFollow = NO;
    int without = rounds(20, gPad, gTV);
    row(without == 1, [NSString stringWithFormat:@"without our step the stand-in does what the iPad did: the second round ends SpringBoard (rounds held: %d)", without]);
    gFollow = YES;
    start(); row(rounds(20, gPad, gTV) == 20 && gTV.scenes.count == 0 && gPad.scenes.count == 0, @"an app moved to the TV and quit, 20 rounds: SpringBoard goes on, no scene left behind");
    start(); row(rounds(20, gTV, gPad) == 20, @"the other way, from the TV to the iPad, 20 rounds");
    start(); BOOL ok = YES;
    for (int k = 0; k < 20 && ok; k++) { openOn(@[@"app"], gPad); openOn(@[@"app"], gTV); openOn(@[@"app"], gPad); openOn(@[@"app"], gTV); openOn(@[@"app"], gPad); quit(@"app"); ok = !gAssert; }
    row(ok, @"to and fro and back before the quit, 20 rounds");

    start(); rounds(1, gPad, gTV); openOn(@[@"app"], gPad); gMoves = 0; openOn(@[@"app"], gTV);
    Scene *s = gRunning[@"app"];
    row(gMoves == 1 && [gTV.scenes containsObject:s] && gPad.scenes.count == 0 && s.display == gTV && [gTV handleFor:@"app"].scene == s, @"the second visit: one move, the scene, its settings and the TV's handle agree");
    start(); openOn(@[@"app"], gPad); gMoves = 0; openOn(@[@"app"], gTV);
    row(gMoves == 1, @"the first visit (a new handle has the scene): SpringBoard's own move only");
    start(); rounds(1, gPad, gTV); gMoves = gAsked = 0; openOn(@[@"app"], gTV);
    row(gMoves == 0 && gTV.scenes.count == 1 && !gAssert, @"an app that does not run is opened on the TV: nothing is moved");
    start(); rounds(1, gPad, gTV); openOn(@[@"app", @"next"], gPad); gMoves = 0; openOn(@[@"app"], gTV);
    row(gMoves == 1 && [gPad.scenes containsObject:gRunning[@"next"]] && gRunning[@"next"].display == gPad && ![gPad.scenes containsObject:gRunning[@"app"]], @"the app beside it stays on the iPad");
    start(); rounds(1, gPad, gTV); openOn(@[@"app"], gPad); ((Scene *)gRunning[@"app"]).ended = YES; gMoves = 0;
    { SBToAppsWorkspaceTransaction *t = transition(@[@"app"], gTV); row(!MSBDSceneFollowBefore(t, t.layoutTransaction) && gMoves == 0, @"a scene that is ending is not moved"); }
    start(); rounds(1, gPad, gTV); openOn(@[@"app"], gPad); gMoves = 0;
    { SBToAppsWorkspaceTransaction *t = transition(@[@"app"], gTV); row(!MSBDSceneFollowBefore(t, [NSObject new]) && !MSBDSceneFollowBefore(t, nil) && gMoves == 0, @"the step for the display the app leaves moves nothing");
      row([MSBDSceneFollowBefore(t, t.layoutTransaction) isEqual:@[@"app"]] && gMoves == 1 && !MSBDSceneFollowBefore(t, t.layoutTransaction) && gMoves == 1, @"... the transition's own step moves it, once"); }
    // two apps in one transition, one of them known there: SpringBoard would have both moved once more
    start(); rounds(1, gPad, gTV); openOn(@[@"app", @"next"], gPad); gMoves = 0; openOn(@[@"app", @"next"], gTV);
    BOOL each = gMoves == 2 && !gTwice && gTV.scenes.count == 2 && gPad.scenes.count == 0;
    quit(@"next"); quit(@"app");
    row(each && !gAssert, [NSString stringWithFormat:@"two apps go to the TV at once, one of them for the first time: each is moved once (moves %d, of a scene that had gone %d)", gMoves, gTwice]);
    start(); rounds(1, gPad, gTV); openOn(@[@"next"], gPad); gMoves = 0; openOn(@[@"app"], gTV);
    row(gMoves == 0 && [gPad.scenes containsObject:gRunning[@"next"]] && gRunning[@"next"].display == gPad, @"an app that does not run is opened there, another one runs on the iPad: that one stays");
    start(); rounds(1, gPad, gTV); openOn(@[@"app"], gPad); gMoves = 0;
    { SBToAppsWorkspaceTransaction *t = transition(@[@"app"], gTV); gTV.gone = YES;
      row(!MSBDSceneFollowBefore(t, t.layoutTransaction) && gMoves == 0 && !gAssert && [gPad.scenes containsObject:gRunning[@"app"]], @"the TV's manager is no longer valid (unplugged): nothing is moved to it"); }
    start(); rounds(1, gPad, gTV); openOn(@[@"app"], gPad); gMoves = 0;
    { SBToAppsWorkspaceTransaction *t = transition(@[@"app"], gTV); Scene *there = [Scene new]; there.identifier = @"app"; there.display = gTV; [gTV.scenes addObject:there];
      row(!MSBDSceneFollowBefore(t, t.layoutTransaction) && gMoves == 0, @"the TV's manager has a scene of that name already: nothing is moved"); }
    start(); rounds(1, gPad, gTV); openOn(@[@"app"], gPad); gMoves = 0;
    { SBToAppsWorkspaceTransaction *t = transition(@[@"app"], gTV); ((TabHandle *)((Entity *)t.toApplicationSceneEntities.anyObject).sceneHandle).manager = gPad;
      row(!MSBDSceneFollowBefore(t, t.layoutTransaction) && gMoves == 0, @"an empty handle of another display is not this move's"); }
    start(); rounds(1, gPad, gTV); openOn(@[@"app"], gPad); gMoves = 0;
    { SBToAppsWorkspaceTransaction *t = transition(@[@"app"], gTV); __block int deep = 0;
      gWillMove = ^{ if (deep++ < 3) (void)MSBDSceneFollowBefore(t, t.layoutTransaction); };
      row(MSBDSceneFollowBefore(t, t.layoutTransaction).count == 1 && gMoves == 1, @"a step that begins while a move is told to its observers moves nothing a second time");
      gWillMove = nil; row([gTV.scenes containsObject:gRunning[@"app"]] && !MSBDSceneFollowBefore(t, t.layoutTransaction), @"... and the next transition is looked at as ever"); }
    start(); [gManagers removeObject:gTV]; openOn(@[@"app"], gPad); quit(@"app"); openOn(@[@"app"], gPad); gAsked = 0;
    { SBToAppsWorkspaceTransaction *t = transition(@[@"app"], gPad); ((TabHandle *)[gPad handleFor:@"app"]).scene = nil; row(!MSBDSceneFollowBefore(t, t.layoutTransaction) && gAsked == 0, @"one display: no list of scenes is read"); }
    start(); rounds(1, gPad, gTV); openOn(@[@"app"], gPad); gMoves = 0;
    { SBToAppsWorkspaceTransaction *t = transition(@[@"app"], gTV); gList = @[gTV, [OtherManager new]]; row(!MSBDSceneFollowBefore(t, t.layoutTransaction) && gOther == 0 && gMoves == 0, @"a manager whose list has another type is not asked");
      Entity *e = [Entity new]; e.sceneHandle = @"no handle"; t.toApplicationSceneEntities = [NSSet setWithObject:e]; gList = nil; row(!MSBDSceneFollowBefore(t, t.layoutTransaction) && gMoves == 0, @"a handle without the two getters is left alone"); }
    row(MSBDSceneFollowFits(), @"the hook fits this SpringBoard (its step and the managers' move have the types it is written for)");
    printf(fails ? "FAIL  %d rows\n" : "PASS  all rows\n", fails);
    return fails != 0;
} }
