// test-hiddenpill.m -- what an app hidden with Face ID (iPadOS 18) plays or shows, and the bar's Live Activities (649, D54), for test-hiddenpill.sh: the real
// steps from MediaRemote's answer and from SpringBoard's activities to the list the pills are drawn from (statusbar/MSBDSystemMenus.m).
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#include "../common/LiveActivities.h"
static int fails;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static NSSet<NSString *> *gHidden; static int gAskedOnMain, gAskedOff;
static NSSet<NSString *> *MSBDSystemHiddenApps(void) { if ([NSThread isMainThread]) gAskedOnMain++; else gAskedOff++; return gHidden; }
@interface UIImage : NSObject + (UIImage *)imageWithData:(NSData *)d; - (UIImage *)imageByPreparingThumbnailOfSize:(CGSize)s; @end
@implementation UIImage + (UIImage *)imageWithData:(NSData *)d { return [self new]; } - (UIImage *)imageByPreparingThumbnailOfSize:(CGSize)s { return self; } @end
@interface DMLAItem : NSObject
@property (nonatomic) int kind;
@property (nonatomic, copy) NSString *uid, *bundleID, *title, *subtitle, *artKey;
@property (nonatomic) double endedAt, rank, pausedAt, elapsed, elapsedStamp, rate, duration;
@property (nonatomic) BOOL playing;
@property (nonatomic, strong) UIImage *art;
@end
@implementation DMLAItem @end
static BOOL gLAOn = YES, gLAKindOn[kMSBDLAKinds]; static double gLAKeep = MSBD_LA_ENDED_KEEP; static unsigned gLANPGen;
static NSMutableDictionary<NSString *, DMLAItem *> *gLAItems; static int gChanged, gTornDown;
static void DMLog(NSString *s) {}
static void DMLAChanged(NSString *why);
static void DMLAUpsert(DMLAItem *it, NSString *why) { gLAItems[it.uid] = it; DMLAChanged(nil); }
static void DMLAEnd(DMLAItem *it, NSString *why) { it.endedAt = CACurrentMediaTime(); }
static void DMLAPrune(void) {}
static void DMLARefreshPillsOf(NSString *u) {}
static void DMLARebuildOpenCard(void) {}
static NSString *DMLAAppName(NSString *b) { return [@"Name of " stringByAppendingString:b ?: @"?"]; }
static dispatch_queue_t DMLAQueue(void) { static dispatch_queue_t q; if (!q) q = dispatch_queue_create("la", DISPATCH_QUEUE_SERIAL); return q; }
static BOOL DMLAAppsLive(void) { return YES; }
static BOOL DMLAAppsSkipped(NSString *b) { return !b.length; }
static void DMLAAppsHostTearDown(NSString *u) { gTornDown++; }
// MediaRemote's answers
static NSString *gApp; static BOOL gPlaying = YES;
static void Playing(dispatch_queue_t q, void (^b)(Boolean)) { dispatch_async(q, ^{ b(gPlaying); }); }
static void Info(dispatch_queue_t q, void (^b)(CFDictionaryRef)) { dispatch_async(q, ^{ b((__bridge CFDictionaryRef)@{ @"kMRMediaRemoteNowPlayingInfoTitle": @"A song", @"kMRMediaRemoteNowPlayingInfoArtist": @"Someone", @"kMRMediaRemoteNowPlayingInfoArtworkData": [@"x" dataUsingEncoding:4] }); }); }
static void App(dispatch_queue_t q, void (^b)(CFStringRef)) { dispatch_async(q, ^{ b((__bridge CFStringRef)gApp); }); }
static struct { void (*info)(dispatch_queue_t, void (^)(CFDictionaryRef)); void (*playing)(dispatch_queue_t, void (^)(Boolean)); void (*app)(dispatch_queue_t, void (^)(CFStringRef)); BOOL ok; } gLAMR = { Info, Playing, App, YES };
static NSArray<DMLAItem *> *gLAShownCache;
#include "hp-real.inc"
static void DMLAChanged(NSString *why) { gChanged++; gLAShownCache = nil; }
static NSString *Pills(void) { NSMutableArray *a = [NSMutableArray array]; for (DMLAItem *i in DMLAShownItems()) [a addObject:i.title ?: i.bundleID]; return [a componentsJoinedByString:@", "]; }
// Mac Control Center's media tile
#include "../common/CCTileLogic.h"
static struct { void (*info)(dispatch_queue_t, void (^)(CFDictionaryRef)); void (*playing)(dispatch_queue_t, void (^)(Boolean)); void (*app)(dispatch_queue_t, void (^)(CFStringRef)); BOOL ok; } gCCTMR = { Info, Playing, App, YES };
static dispatch_queue_t DMCCTQueue(void) { static dispatch_queue_t q; if (!q) q = dispatch_queue_create("cct", DISPATCH_QUEUE_SERIAL); return q; }
@interface Proxy : NSObject @property (nonatomic, copy) NSString *localizedName; @end
@implementation Proxy @end
static id DMProxyForBundle(NSString *b) { Proxy *p = [Proxy new]; p.localizedName = [@"Name of " stringByAppendingString:b]; return p; }
static id DMCall(id o, NSString *s) { return [o valueForKey:s]; }
@interface Art : NSObject @property (nonatomic, strong) UIImage *image; @end
@implementation Art @end
@interface DMCCTNowPlayingTile : NSObject
@property (nonatomic) BOOL fetched, hasApp, plays; @property (nonatomic) unsigned gen; @property (nonatomic, copy) NSString *artKey, *shows; @property (nonatomic, strong) Art *art;
@end
@implementation DMCCTNowPlayingTile
- (void)dm_show:(NSString *)a line:(NSString *)b art:(UIImage *)i artKey:(NSString *)k app:(BOOL)app playing:(BOOL)p { self.hasApp = app; self.plays = p; self.artKey = k; self.shows = app ? [NSString stringWithFormat:@"%@ / %@", a, b] : @"Not Playing"; }
#include "tile.inc"
@end
static void Pump(void) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:0.15]; while (end.timeIntervalSinceNow > 0) [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }
static NSString *Says(void) { DMLAItem *i = gLAItems[@"np"]; return i ? [NSString stringWithFormat:@"%@ of %@%@", i.title, i.bundleID, i.endedAt > 0 ? @", greyed" : @""] : @"no pill"; }
int main(void) {
    @autoreleasepool {
        gLAItems = [NSMutableDictionary dictionary]; gHidden = [NSSet setWithObject:@"t.secret"]; for (int k = 0; k < kMSBDLAKinds; k++) gLAKindOn[k] = YES;
        gApp = @"t.music"; DMLANowPlayingRead(); Pump();
        Check([Says() isEqual:@"A song of t.music"], [NSString stringWithFormat:@"an app plays: its pill, as before (%@)", Says()]);
        gApp = @"t.secret"; DMLANowPlayingRead(); Pump();
        Check([Says() isEqual:@"no pill"], [NSString stringWithFormat:@"then an app hidden with Face ID plays: no pill, no title, no picture (%@)", Says()]);
        DMLANowPlayingRead(); Pump(); Check([Says() isEqual:@"no pill"], [NSString stringWithFormat:@"  ... and none at its next song (%@)", Says()]);
        gApp = @"t.music"; DMLANowPlayingRead(); Pump(); Check([Says() isEqual:@"A song of t.music"], [NSString stringWithFormat:@"the other app plays again: its pill is back (%@)", Says()]);
        int was = gChanged; gHidden = [NSSet setWithObject:@"t.music"]; DMLANowPlayingRead(); Pump();
        Check([Says() isEqual:@"no pill"] && gChanged > was, [NSString stringWithFormat:@"the app that plays is hidden now: its pill goes at once, not greyed for a minute (%@)", Says()]);
        Check(gAskedOff > 0, @"iPadOS is asked off the main thread first");
        gApp = nil; DMLANowPlayingRead(); Pump(); Check([Says() hasPrefix:@"A song"], [NSString stringWithFormat:@"no app is named: its pill, as before (%@)", Says()]);
        // an app's own Live Activity
        gHidden = [NSSet setWithObject:@"t.secret"]; [gLAItems removeAllObjects];
        DMLAAppsUse(@"1", @"t.taxi", 0, 0); DMLAAppsUse(@"2", @"t.secret", 0, 0);
        Check(gLAItems[@"app:1"] && !gLAItems[@"app:2"], @"an app's Live Activity is shown, a hidden app's is not");
        gHidden = [NSSet setWithObject:@"t.taxi"]; was = gTornDown; DMLAAppsUse(@"1", @"t.taxi", 0, 0);
        Check(!gLAItems[@"app:1"] && gTornDown == was + 1, @"  ... its app hidden since: it goes, its live view too");
        // 680: a call of a hidden app, and an app hidden while its pill stands there and nothing else happens
        [gLAItems removeAllObjects]; gLAShownCache = nil; gHidden = [NSSet setWithObject:@"t.secret"];
        DMLAItem *(^put)(NSString *, int, NSString *, NSString *) = ^(NSString *u, int kind, NSString *b, NSString *title) { DMLAItem *i = [DMLAItem new]; i.uid = u; i.kind = kind; i.bundleID = b; i.title = title; i.rank = 1; DMLAUpsert(i, nil); return i; };
        put(@"call:1", kMSBDLACall, @"t.secret", @"A friend"); put(@"call:2", kMSBDLACall, @"com.apple.facetime", @"Another"); put(@"timer:1", kMSBDLATimer, nil, @"Tea");
        Check([Pills() isEqual:@"Another, Tea"] || [Pills() isEqual:@"Tea, Another"], [NSString stringWithFormat:@"a call of a hidden app has no pill, another one and a timer do (%@)", Pills()]);
        put(@"np", kMSBDLANowPlaying, @"t.music", @"A song"); Check([Pills() containsString:@"A song"], @"an app has paused its music: its pill"); was = gChanged;
        gHidden = [NSSet setWithObject:@"t.music"]; Check(![Pills() containsString:@"A song"] && gChanged == was, [NSString stringWithFormat:@"  ... it is hidden, nothing else happens: its pill is gone at the next look (%@)", Pills()]);
        gHidden = [NSSet set]; Check([Pills() containsString:@"A song"], @"  ... shown again: it is back");
        // 680: the media tile of Mac Control Center
        DMCCTNowPlayingTile *t = [DMCCTNowPlayingTile new]; gApp = @"t.music"; [t dm_refresh]; Pump(); Check([t.shows hasPrefix:@"A song"] && t.hasApp && t.plays, [NSString stringWithFormat:@"Mac Control Center's media tile, an app plays (%@)", t.shows]);
        gHidden = [NSSet setWithObject:@"t.secret"]; [t dm_refresh]; Pump(); Check([t.shows hasPrefix:@"A song"], @"  ... with another app hidden: the same");
        gApp = @"t.secret"; [t dm_refresh]; Pump(); Check([t.shows isEqual:@"Not Playing"] && !t.hasApp && !t.plays && !t.artKey, [NSString stringWithFormat:@"  ... an app hidden with Face ID plays: nothing of it (%@)", t.shows]);
        printf(fails ? "test-hiddenpill: %d FAILED\n" : "test-hiddenpill: all rows pass\n", fails);
        return fails ? 1 : 0;
    }
}
