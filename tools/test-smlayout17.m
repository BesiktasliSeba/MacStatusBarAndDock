// test-smlayout17.m -- Mac test of the Stage Manager engine's version-aware self-check and its iPadOS 17 wrappers (statusbar/SMEngineAPI.h).
// There is no iPadOS 17 device: this checks, off the device,
//  1. that the signatures we check the iPadOS 17 layout engine with (DMSM_SIG ...17) equal the type encodings the 17.0.3 runtime headers describe
//     (the encodings written out here by hand from MTACS/iOS-17-Runtime-Headers, the types as the runtime prints them);
//  2. the table choice: iPadOS 16 -> only the rows of the 16 layout engine and the shared ones, 17 -> the 17 rows instead; a table whose classes
//     are missing fails (the engine stays off);
//  3. the 17 rows pass against stand-in classes with the headers' signatures, and a changed signature fails;
//  4. the checked wrappers (items, position, size, flags, configuration), including refusals of nonsense values;
//  5. the corner radius row: the 18.2 name (stageCornerRadii) is taken where the old one is missing;
//  6. DMSMClampCenter (windows kept inside the stage area, top/left winning);
//  7. (ios17-sm2) iPadOS 17's "position is system managed" flag: the rows, the wrappers, and DMSMAttrWith handing every window over as placed by
//     the user on the 17 table only (16: unchanged);
//  8. (ios17-sm2) the layout-role check against SpringBoard's exported SBLayoutRoleIsValid / role constants (stand-ins exported by this test);
//  9. (ios17-sm2) one layout pass: DMSM17PassBegin / DMSM17PassEnd around a stand-in of 17.6.1's own -_performAutoLayoutWithSpace:... (written
//     from the decompile: container clamp with the screen edge padding, (0,0) windows centred, a lone system-managed window centred, a
//     full-screen-sized one centred), checking where every window ends up; (1.8.8.3) with windows let go past the screen's edges, kept by the
//     real rule (statusbar/SMPastEdge.h) as the other engines keep theirs.
// Compiled with BOOL = bool, as on arm64 iOS. Run: tools/test-smlayout17.sh
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <unistd.h>
// ---- what StatusBar.x defines before including SMEngineAPI.h (stand-ins) ----
typedef struct UIEdgeInsets { CGFloat top, left, bottom, right; } UIEdgeInsets;
@interface UIScreen : NSObject
+ (NSArray *)screens;
@end
@implementation UIScreen
+ (NSArray *)screens { return @[]; }
@end
#define NSStringFromCGRect(r) NSStringFromRect(NSRectFromCGRect(r))
#define NSStringFromCGPoint(p) NSStringFromPoint(NSPointFromCGPoint(p))
#define NSStringFromCGSize(s) NSStringFromSize(NSSizeFromCGSize(s))
static NSMutableArray<NSString *> *gLog;
#define DMLog(...) [gLog addObject:(__VA_ARGS__)]
#define DMTestFlag(path) 0
#define MSB_DOMAIN CFSTR("com.besiktasliseba.test-smlayout17")
static id DMCall(id obj, NSString *name) { SEL s = NSSelectorFromString(name); return obj && [obj respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(obj, s) : nil; }
typedef struct { CGSize normalizedSize; CGRect referenceBounds; long long type; } DMSMAttributedSize;
// (UIKit's NSValue additions, which SMEngineAPI.h uses on the device; macOS has the NSPoint/NSSize ones)
@interface NSValue (DMTestCG)
+ (NSValue *)valueWithCGPoint:(CGPoint)p;
+ (NSValue *)valueWithCGSize:(CGSize)z;
- (CGPoint)CGPointValue;
- (CGSize)CGSizeValue;
@end
@implementation NSValue (DMTestCG)
+ (NSValue *)valueWithCGPoint:(CGPoint)p { return [NSValue valueWithPoint:NSPointFromCGPoint(p)]; }
+ (NSValue *)valueWithCGSize:(CGSize)z { return [NSValue valueWithSize:NSSizeFromCGSize(z)]; }
- (CGPoint)CGPointValue { return NSPointToCGPoint(self.pointValue); }
- (CGSize)CGSizeValue { return NSSizeToCGSize(self.sizeValue); }
@end
#include "../common/StageManagerAvailable.h"
static NSSet *DMSMCardsHeld(void) { return nil; }   // (SMCards.h's: no gesture modifier holds a stage here)
static NSString *DMSMSigVoidBool(void);   // (1.9.5.2: used before its line in the cut-out code; the module declares it in MSBDStageManagerInternal.h)
static NSSet<NSString *> *DMSMMoveMay(id ctx, NSArray<NSArray *> *asked) { (void)ctx; (void)asked; return nil; }   // (SMDisplayMove.h's: no move between displays here)
#include "SMEngineAPI.h"
#include "../statusbar/SMPastEdge.h"   // (1.8.8.3: the rule a window let go past the screen's edge is kept by, StatusBar.x's callback for the pass)
static int gDiagSoon = 0;
static void DMSM17DiagSoon(void) { gDiagSoon++; }

// ---- stand-ins with the iPadOS 17.0.3 headers' signatures ----
@interface SBSwitcherChamoisLayoutAttributes : NSObject
@property (nonatomic) BOOL prefersDockHidden, prefersStripHidden;
@end
@implementation SBSwitcherChamoisLayoutAttributes
- (double)stageCornerRadii { return 12; }   // (the 18.2 name only: the old stageCornerRaddii is missing here)
@end
@interface SBContinuousExposeAutoLayoutConfiguration : NSObject
@property (nonatomic) CGRect containerBounds;
@property (nonatomic) double dockHeightWithBottomEdgePadding;
@property (nonatomic, strong) id chamoisLayoutAttributes;
@end
@implementation SBContinuousExposeAutoLayoutConfiguration
@end
@interface SBContinuousExposeAutoLayoutItem : NSObject
@property (nonatomic) CGPoint position;
@property (nonatomic) CGSize size;
@property (getter=isInDefaultPosition, nonatomic) BOOL inDefaultPosition;
@end
@implementation SBContinuousExposeAutoLayoutItem
@end
@interface SBContinuousExposeAutoLayoutSpace : NSObject
@property (nonatomic, strong) NSArray *items;
@end
@implementation SBContinuousExposeAutoLayoutSpace
@end
@interface SBContinuousExposeAutoLayoutController : NSObject
@end
@implementation SBContinuousExposeAutoLayoutController
- (CGRect)stageAreaForSpace:(id)s configuration:(id)c { return CGRectZero; }
- (id)spaceByPerformingAutoLayoutWithSpace:(id)s previousSpace:(id)p configuration:(id)c options:(unsigned long long)o { return s; }
- (CGRect)_performAutoLayoutWithSpace:(id)s configuration:(id)c stageInset:(UIEdgeInsets)i { return CGRectZero; }
- (void)_compactSpacingBetweenItemsInSpace:(id)s configuration:(id)c {}
- (void)dodgeFullyOccludedWindowsToNearestVisibleEdgeForSpace:(id)s configuration:(id)c {}
- (void)snapPositionToNearestEdgesIfNecessaryForSpace:(id)s stageArea:(CGRect)a configuration:(id)c {}
@end
// (a controller whose snap method takes another argument type than the headers: must fail)
@interface SBChangedController : NSObject
@end
@implementation SBChangedController
- (void)snapPositionToNearestEdgesIfNecessaryForSpace:(id)s stageArea:(CGPoint)a configuration:(id)c {}
@end
// (a window's attributes with the 17.0.3 signatures: each attributesByModifying... returns a changed copy)
@interface SBDisplayItemLayoutAttributes : NSObject <NSCopying>
@property (nonatomic) DMSMAttributedSize sz, userSz;   // (userSz: -attributedUserSizeBeforeOverlapping, 17 / 18; its setter added in section 13)
@property (nonatomic) CGPoint center;
@property (nonatomic) long long policy, time;
@property (nonatomic) BOOL managed;
@end
@implementation SBDisplayItemLayoutAttributes
- (id)copyWithZone:(NSZone *)z { SBDisplayItemLayoutAttributes *a = [SBDisplayItemLayoutAttributes new]; a.sz = _sz; a.userSz = _userSz; a.center = _center; a.policy = _policy; a.time = _time; a.managed = _managed; return a; }
- (id)attributesByModifyingAttributedSize:(DMSMAttributedSize)s { SBDisplayItemLayoutAttributes *a = [self copy]; a.sz = s; return a; }
- (id)attributesByModifyingNormalizedCenter:(CGPoint)c { SBDisplayItemLayoutAttributes *a = [self copy]; a.center = c; return a; }
- (id)attributesByModifyingSizingPolicy:(long long)p { SBDisplayItemLayoutAttributes *a = [self copy]; a.policy = p; return a; }
- (id)attributesByModifyingLastInteractionTime:(long long)t { SBDisplayItemLayoutAttributes *a = [self copy]; a.time = t; return a; }
- (BOOL)isPositionSystemManaged { return _managed; }
- (DMSMAttributedSize)attributedSize { return _sz; }
- (id)attributesByModifyingPositionIsSystemManaged:(BOOL)m { SBDisplayItemLayoutAttributes *a = [self copy]; a.managed = m; return a; }
@end
// (SpringBoard's exported layout-role function and constants, as the 17.6.1 decompile uses them; the role check finds these through dlsym)
static int gTestRefuseRole = 0;
__attribute__((visibility("default"), used)) BOOL SBLayoutRoleIsValid(long long r) { return r >= 1 && r <= 12 && r != gTestRefuseRole; }
__attribute__((visibility("default"), used)) const long long SBLayoutRolePrimary = 1;
__attribute__((visibility("default"), used)) const long long SBLayoutRoleSide = 2;
__attribute__((visibility("default"), used)) const long long SBLayoutRoleCenter = 4;
__attribute__((visibility("default"), used)) const long long SBLayoutRoleAdditionalSideRangeMin = 5;
__attribute__((visibility("default"), used)) const long long SBLayoutRoleAdditionalSideRangeMax = 12;

// ---- 17.6.1's own layout pass, written from the decompile (SBContinuousExposeAutoLayoutController.m, -_performAutoLayoutWithSpace:configuration:
// stageInset:, 17.6.1 21G101): every window's centre kept inside the container inset by the screen edge padding; a window with no place yet ((0,0)
// before that) centred (container mid x, stage area mid y); ONE window: centred when "in its default position" (system managed), or when it is as big
// as the container; otherwise snapping and dodging (with our engine those two are hooked to do nothing, so they are left out here). Returns the stage
// area (the one -stageAreaForSpace: gives: with our engine, ours).
static CGRect ApplePass176(SBContinuousExposeAutoLayoutSpace *space, CGRect container, double padding, CGRect stageArea) {
    NSArray<SBContinuousExposeAutoLayoutItem *> *items = space.items;
    if (!items.count) return container;
    NSMutableArray<NSValue *> *copy = [NSMutableArray array];
    for (SBContinuousExposeAutoLayoutItem *it in items) [copy addObject:[NSValue valueWithPoint:NSPointFromCGPoint(it.position)]];
    CGRect in = CGRectInset(container, padding, padding);
    for (SBContinuousExposeAutoLayoutItem *it in items) {
        CGPoint p = it.position; CGSize z = it.size;
        if (p.x < CGRectGetMinX(in) + z.width * 0.5) p.x = CGRectGetMinX(in) + z.width * 0.5;
        if (p.x >= CGRectGetMaxX(in) - z.width * 0.5) p.x = CGRectGetMaxX(in) - z.width * 0.5;
        if (p.y < CGRectGetMinY(in) + z.height * 0.5) p.y = CGRectGetMinY(in) + z.height * 0.5;
        if (p.y >= CGRectGetMaxY(in) - z.height * 0.5) p.y = CGRectGetMaxY(in) - z.height * 0.5;
        it.position = p;
    }
    for (NSUInteger i = 0; i < items.count; i++) {
        CGPoint was = NSPointToCGPoint(copy[i].pointValue);
        if (was.x == 0 && was.y == 0) items[i].position = CGPointMake(container.origin.x + container.size.width * 0.5, CGRectGetMidY(stageArea));
    }
    if (items.count == 1) {
        SBContinuousExposeAutoLayoutItem *it = items.firstObject;
        if (it.inDefaultPosition) { it.position = CGPointMake(container.size.width * 0.5, CGRectGetMidY(stageArea)); return stageArea; }
        if (it.size.width == container.size.width && it.size.height == container.size.height) { it.position = CGPointMake(container.size.width * 0.5, container.size.height * 0.5); return stageArea; }
    }
    return stageArea;   // (snap + dodge: hooked to do nothing by our engine)
}
// (1.8.8.3) the hook's callback for a window let go past the screen's edge: these places, in a container of 1194 x 834, are recorded; it counts its asks
// and hands back the place it keeps: the recorded one moved by gKeptMove (StatusBar.x DMSMPastEdgeHeldAt: by the rule against the desktop as it is now,
// e.g. up above a Dock that grew since)
static int gKeptN = 0, gKeptAsked = 0; static CGPoint gKeptAt[4], gKeptMove; static CGSize gKeptSize[4], gKeptCont;
static BOOL TKept(CGPoint c, CGSize s, CGSize cont, CGPoint *keep) {
    gKeptAsked++; gKeptCont = cont;
    if (fabs(cont.width - 1194) > 0.5 || fabs(cont.height - 834) > 0.5) return NO;
    for (int i = 0; i < gKeptN; i++) if (fabs(c.x - gKeptAt[i].x) < 1 && fabs(c.y - gKeptAt[i].y) < 1 && fabs(s.width - gKeptSize[i].width) < 1 && fabs(s.height - gKeptSize[i].height) < 1) {
        if (keep) *keep = CGPointMake(c.x + gKeptMove.x, c.y + gKeptMove.y);
        return YES;
    }
    return NO;
}
// (1.8.8.3, the parity with Aerial, Zetsu and MilkyWay4) the callback with the real rule, as StatusBar.x's DMSMPastEdgeHeldAt answers: a recorded place
// (gKeptAt / gKeptSize on 1194 x 834), or the window a resize by hand of one is changing (its sides not dragged where they were at gRuleFrom), kept where
// SMPastEdge.h keeps it in the desktop gRuleDesk -- its top under the menu bar, nothing else
static CGRect gRuleDesk, gRuleFrom; static unsigned gRuleDragged;
static BOOL TKeptRule(CGPoint c, CGSize s, CGSize cont, CGPoint *keep) {
    gKeptAsked++;
    BOOL at = NO;
    for (int i = 0; i < gKeptN; i++) if (DMSMPastEdgeSame(c, s, cont, gKeptAt[i], gKeptSize[i], CGSizeMake(1194, 834))) at = YES;
    if (!at && !(gRuleDragged && fabs(cont.width - 1194) < 0.5 && fabs(cont.height - 834) < 0.5 && DMSMPastEdgeResized(c, s, gRuleFrom, gRuleDragged))) return NO;
    if (keep) *keep = DMSMPastEdgeCardCenter(c, s, gRuleDesk, 24.0);
    return YES;
}
// (1.8.9, B114) the hook's question for the window under Stage Manager's own drag (StatusBar.x DMSMAppleDragPass17): gDragItem is that window's item;
// past the right edge it is held where the finger has it -- recorded, so the callback then keeps it -- and its place handed back moved by gDragMove
// (the rule's top under the menu bar); it counts its asks and notes which items were asked before the callback
static id gDragItem; static int gDragAsked = 0, gDragBeforeKept = 0; static CGPoint gDragMove;
static BOOL TDragged(id item, CGPoint *p, CGSize z, CGSize cont) {
    gDragAsked++;
    if (gKeptAsked == 0) gDragBeforeKept++;
    if (item != gDragItem || p->x + z.width / 2.0 <= cont.width) return NO;
    *p = CGPointMake(p->x + gDragMove.x, p->y + gDragMove.y);
    gKeptAt[gKeptN] = *p; gKeptSize[gKeptN] = z; gKeptN++;
    return YES;
}
static SBContinuousExposeAutoLayoutItem *Item(CGFloat x, CGFloat y, CGFloat w, CGFloat h, BOOL def) {
    SBContinuousExposeAutoLayoutItem *it = [SBContinuousExposeAutoLayoutItem new]; it.position = CGPointMake(x, y); it.size = CGSizeMake(w, h); it.inDefaultPosition = def; return it;
}
// iPadOS 17.5.1's -[SBDisplayItemLayoutAttributes _sizeForAttributedSize:inBounds:defaultSize:screenEdgePadding:] as measured on the device (iPad7,1,
// 21F90, scratch probe "attrsize", 24 Oct): both parts <= 10 -> fractions of the reference rect (the bounds when it has none), else both points; the
// result clamped to the bounds; a zero part stays zero. Added to the stand-in only in section 12 (the engine asks for it once: DMSMPointSizes).
static CGSize Apple175SizeFor(id self, SEL _cmd, DMSMAttributedSize s, CGRect bounds, CGSize dflt, double pad) {
    CGSize v = s.normalizedSize;
    if (v.width <= 10.0 && v.height <= 10.0) {
        CGSize ref = s.referenceBounds.size.width > 0 && s.referenceBounds.size.height > 0 ? s.referenceBounds.size : bounds.size;
        v = CGSizeMake(v.width * ref.width, v.height * ref.height);
    }
    return CGSizeMake(fmin(v.width, bounds.size.width), fmin(v.height, bounds.size.height));
}
static NSString *P(CGPoint p) { return [NSString stringWithFormat:@"{%.1f, %.1f}", p.x, p.y]; }
static CGPoint Pos(SBContinuousExposeAutoLayoutSpace *s, NSUInteger i) { return ((SBContinuousExposeAutoLayoutItem *)s.items[i]).position; }
static BOOL Def(SBContinuousExposeAutoLayoutSpace *s, NSUInteger i) { return ((SBContinuousExposeAutoLayoutItem *)s.items[i]).inDefaultPosition; }

static int fails = 0, total = 0;
static void Check(NSString *what, BOOL ok, NSString *got) {
    total++; if (!ok) fails++;
    printf("%s  %-66s %s\n", ok ? "PASS" : "FAIL", what.UTF8String, got.UTF8String ?: "");
}
static BOOL Has(NSArray<NSString *> *bad, NSString *part) { for (NSString *l in bad) if ([l containsString:part]) return YES; return NO; }
static NSUInteger Rows(int gen, int which) { NSUInteger n = 0; for (size_t i = 0; i < kSMNeedsCount; i++) if (kSMNeeds[i].layout == which && DMSMRowActive(&kSMNeeds[i], gen)) n++; return n; }

int main(void) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IONBF, 0);
        gLog = [NSMutableArray array];
        // 1. our signatures = the 17.0.3 headers' types, as the runtime encodes them
        struct { NSString *(*ours)(void); const char *apple; const char *what; } sigs[] = {
            {DMSMSigStageArea17, "{CGRect={CGPoint=dd}{CGSize=dd}}32@0:8@16@24", "stageAreaForSpace:configuration:"},
            {DMSMSigAutoLayout17, "@48@0:8@16@24@32Q40", "spaceByPerformingAutoLayoutWithSpace:previousSpace:configuration:options:"},
            {DMSMSigPerform17, "{CGRect={CGPoint=dd}{CGSize=dd}}64@0:8@16@24{UIEdgeInsets=dddd}32", "_performAutoLayoutWithSpace:configuration:stageInset:"},
            {DMSMSigVoidObjObj, "v32@0:8@16@24", "_compactSpacing... / dodgeFullyOccluded..."},
            {DMSMSigSnap17, "v64@0:8@16{CGRect={CGPoint=dd}{CGSize=dd}}24@56", "snapPositionToNearestEdgesIfNecessaryForSpace:stageArea:configuration:"},
            {DMSMSigRect, "{CGRect={CGPoint=dd}{CGSize=dd}}16@0:8", "configuration containerBounds"},
            {DMSMSigDouble, "d16@0:8", "dockHeightWithBottomEdgePadding"},
            {DMSMSigObj, "@16@0:8", "chamoisLayoutAttributes / items"},
            {DMSMSigCenter, "{CGPoint=dd}16@0:8", "item position"},
            {DMSMSigVoidPoint, "v32@0:8{CGPoint=dd}16", "item setPosition:"},
            {DMSMSigCGSize, "{CGSize=dd}16@0:8", "item size"},
            {DMSMSigBool, "B16@0:8", "item isInDefaultPosition"},
            {DMSMSigVoidBool, "v20@0:8B16", "item setInDefaultPosition:"},
            {DMSMSigBool, "B16@0:8", "attributes isPositionSystemManaged"},
            {DMSMSigFrameForRole17, "{CGRect={CGPoint=dd}{CGSize=dd}}112@0:8q16@24{CGRect={CGPoint=dd}{CGSize=dd}}32q64@72d80d88B96B100B104B108", "_frameForLayoutRole:...skipAutoLayout: (17.5.1 runtime)"},
            {DMSMSigWithBool, "@20@0:8B16", "attributes attributesByModifyingPositionIsSystemManaged:"},
        };
        for (size_t i = 0; i < sizeof(sigs) / sizeof(sigs[0]); i++) {
            NSString *a = DMSMNormEncoding(sigs[i].apple), *o = sigs[i].ours();
            Check([NSString stringWithFormat:@"17.0.3 signature: %s", sigs[i].what], [a isEqualToString:o], [NSString stringWithFormat:@"%@ / %@", a, o]);
        }
        // 2. the table choice
        Check(@"layout16: 16 rows in (12 of 16.1+, 12 of 16.0: its pass, the calculator, the bounding box), 17 rows out", Rows(16, 16) == 24 && Rows(16, 17) == 0, [NSString stringWithFormat:@"%lu / %lu", (unsigned long)Rows(16, 16), (unsigned long)Rows(16, 17)]);
        Check(@"layout17: 17 rows in, 16 rows out", Rows(17, 17) == 17 && Rows(17, 16) == 0, [NSString stringWithFormat:@"%lu / %lu", (unsigned long)Rows(17, 17), (unsigned long)Rows(17, 16)]);
        Check(@"shared rows in both tables", Rows(16, 0) == Rows(17, 0) && Rows(16, 0) > 50, [NSString stringWithFormat:@"%lu", (unsigned long)Rows(16, 0)]);
        Check(@"this Mac (macOS major >= 17 counts as 17) picks by version", DMSMLayoutGenFor(nil) == ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17 ? 17 : 16), @"");
        Check(@"simulate layout16 / layout17", DMSMLayoutGenFor(@"layout16") == 16 && DMSMLayoutGenFor(@"layout17") == 17, @"");
        NSUInteger n16 = 0, n17 = 0;
        NSArray *bad16 = DMSMCheckAPI(@"layout16", &n16), *bad17 = DMSMCheckAPI(@"layout17", &n17);
        Check(@"16 table here: the 16 layout classes reported missing", Has(bad16, @"class SBChamoisOverlappingController missing") && Has(bad16, @"class SBMutableChamoisOverlappingModel missing"), @"");
        Check(@"16 table: no 17 class asked for", !Has(bad16, @"SBContinuousExposeAutoLayout"), @"");
        Check(@"17 table: no 16 layout class asked for", !Has(bad17, @"SBChamoisOverlapping") && !Has(bad17, @"SBMutableChamoisOverlapping"), @"");
        // 3. every 17 row passes against the stand-ins
        NSMutableArray *bad17rows = [NSMutableArray array];
        for (NSString *l in bad17) if ([l containsString:@"SBContinuousExposeAutoLayout"]) [bad17rows addObject:l];
        Check(@"17 rows: all present with the headers' signatures", bad17rows.count == 0, [bad17rows componentsJoinedByString:@"; "]);
        Check(@"corner radius row: 18.2 name accepted", !Has(bad17, @"stageCornerRad"), @"");
        Check(@"17 table: the system-managed flag rows present with the headers' signatures", !Has(bad17, @"PositionSystemManaged") && !Has(bad17, @"isPositionSystemManaged"), @"");
        Check(@"16 table: no system-managed flag row", !Has(bad16, @"PositionSystemManaged"), @"");
        Check(@"17 table: roles check ran and passed", gSMRolesNote && [gSMRolesNote hasPrefix:@"ok"] && !Has(bad17, @"layout roles") && !Has(bad17, @"SBLayoutRole"), gSMRolesNote ?: @"(none)");
        gSMLayoutGen = 17;
        const char *corner = DMSMCornerRadiusSelector();
        Check(@"corner radius selector resolved to stageCornerRadii", corner && !strcmp(corner, "stageCornerRadii"), corner ? @(corner) : @"(none)");
        // a changed signature is caught (the same check code, pointed at a class with the snap method's stageArea as CGPoint)
        Method m = class_getInstanceMethod([SBChangedController class], @selector(snapPositionToNearestEdgesIfNecessaryForSpace:stageArea:configuration:));
        Check(@"a changed snap signature does not match", ![DMSMSigOfMethod(m) isEqualToString:DMSMSigSnap17()], DMSMSigOfMethod(m));
        // hooked rows of the 17 table: the IMPs list has one per hooked row, and all found
        NSArray *imps = DMSMHookedIMPs();
        NSUInteger nulls = 0; for (NSValue *v in imps) if (!v.pointerValue) nulls++;
        Check(@"17 hooked rows: 6 layout hooks found (+ shared ones missing here)", Rows(17, 17) == 17 && imps.count > 6, [NSString stringWithFormat:@"%lu IMPs, %lu not here", (unsigned long)imps.count, (unsigned long)nulls]);
        // 4. wrappers
        SBSwitcherChamoisLayoutAttributes *ca = [SBSwitcherChamoisLayoutAttributes new]; ca.prefersDockHidden = YES;
        SBContinuousExposeAutoLayoutConfiguration *cfg = [SBContinuousExposeAutoLayoutConfiguration new];
        cfg.containerBounds = CGRectMake(0, 0, 1194, 834); cfg.dockHeightWithBottomEdgePadding = 117.4; cfg.chamoisLayoutAttributes = ca;
        CGRect b; double d;
#if !defined(__x86_64__)   // (a CGRect result needs objc_msgSend_stret on an Intel Mac; iOS arm64, where the wrapper runs, has none)
        Check(@"configuration bounds", DMSMCfgBounds(cfg, &b) && CGRectEqualToRect(b, cfg.containerBounds), NSStringFromCGRect(b));
#else
        (void)b;
        printf("SKIP  configuration bounds (CGRect result: arm64 only)\n");
#endif
        Check(@"configuration Dock height", DMSMCfgDock(cfg, &d) && d == 117.4, [NSString stringWithFormat:@"%g", d]);
        Check(@"configuration prefersDockHidden / prefersStripHidden", DMSMCfgChamoisFlag(cfg, @"prefersDockHidden") && !DMSMCfgChamoisFlag(cfg, @"prefersStripHidden"), @"");
        Check(@"a flag that is not there reads NO", !DMSMCfgChamoisFlag(cfg, @"noSuchFlag"), @"");
#if !defined(__x86_64__)
        cfg.containerBounds = CGRectMake(0, 0, NAN, 834);
        Check(@"a nonsense container is refused", !DMSMCfgBounds(cfg, &b), @"");
#endif
        cfg.dockHeightWithBottomEdgePadding = -5;
        Check(@"a negative Dock height is refused", !DMSMCfgDock(cfg, &d), @"");
        Check(@"not a configuration: refused", !DMSMCfgBounds(@"x", &b) && !DMSMCfgDock(nil, &d) && !DMSMCfgBounds([SBContinuousExposeAutoLayoutSpace new], &b), @"");
        SBContinuousExposeAutoLayoutItem *it = [SBContinuousExposeAutoLayoutItem new]; it.position = CGPointMake(300, 400); it.size = CGSizeMake(500, 400); it.inDefaultPosition = YES;
        SBContinuousExposeAutoLayoutSpace *sp = [SBContinuousExposeAutoLayoutSpace new]; sp.items = @[it];
        NSArray *items = DMSMSpaceItems(sp);
        Check(@"space items", items.count == 1 && items[0] == it, @"");
        sp.items = @[it, @"not an item"];
        Check(@"a space with a foreign object: refused", DMSMSpaceItems(sp) == nil, @"");
        CGPoint p; CGSize z; BOOL def = NO;
        Check(@"item position / size / default flag", DMSMItemPosition(it, &p) && DMSMItemSize(it, &z) && DMSMItemInDefaultPosition(it, &def) && p.x == 300 && z.height == 400 && def, @"");
        Check(@"item setPosition: / setInDefaultPosition:", DMSMItemSetPosition(it, CGPointMake(10, 20)) && it.position.y == 20 && DMSMItemSetInDefaultPosition(it, NO) && !it.inDefaultPosition, @"");
        Check(@"a position that is not a number is refused", !DMSMItemSetPosition(it, CGPointMake(INFINITY, 0)) && it.position.x == 10, @"");
        it.size = CGSizeMake(0, 0);
        Check(@"an empty size is refused", !DMSMItemSize(it, &z), @"");
        Check(@"a refusal on the 17 table asks for the diagnostics record", gDiagSoon > 0, [NSString stringWithFormat:@"%d", gDiagSoon]);
        // 6. clamp
        CGRect area = CGRectMake(0, 44, 1194, 671);
        CGPoint c = DMSMClampCenter(CGPointMake(597, 400), CGSizeMake(1194, 500), area);
        Check(@"full-width window stays centred (no padding shift)", c.x == 597 && c.y == 400, NSStringFromCGPoint(c));
        c = DMSMClampCenter(CGPointMake(100, 30), CGSizeMake(400, 300), area);
        Check(@"window moved into the area (left and top)", c.x == 200 && c.y == 194, NSStringFromCGPoint(c));
        c = DMSMClampCenter(CGPointMake(597, 500), CGSizeMake(600, 800), area);
        Check(@"taller than the area: its top at the area's top", c.y == 444, NSStringFromCGPoint(c));
        c = DMSMClampCenter(CGPointMake(1100, 700), CGSizeMake(400, 300), area);
        Check(@"window moved into the area (right and bottom)", c.x == 994 && c.y == 565, NSStringFromCGPoint(c));
        // 7. the system-managed flag: wrappers and DMSMAttrWith (17 table: placed by the user; 16: unchanged)
        SBDisplayItemLayoutAttributes *at = [SBDisplayItemLayoutAttributes new]; at.managed = YES;
        BOOL man = NO;
        Check(@"isPositionSystemManaged read", DMSMAttrSystemManaged(at, &man) && man, @"");
        SBDisplayItemLayoutAttributes *u = DMSMAttrWithSystemManaged(at, NO);
        Check(@"attributesByModifyingPositionIsSystemManaged: gives a changed copy", u && u != at && !u.managed && at.managed, @"");
        DMSMAttributedSize sz = { CGSizeMake(0.5, 0.6), CGRectMake(0, 0, 1194, 834), 0 };
        gSMLayoutGen = 16;
        SBDisplayItemLayoutAttributes *w16 = DMSMAttrWith(at, sz, CGPointMake(0.4, 0.5), 0, 7);
        Check(@"16 table: DMSMAttrWith leaves the flag as it was", w16 && w16.managed && w16.time == 7 && w16.center.x == 0.4, @"");
        gSMLayoutGen = 17;
        unsigned placedBefore = gSMPlacedByUser;
        SBDisplayItemLayoutAttributes *w17 = DMSMAttrWith(at, sz, CGPointMake(0.4, 0.5), 0, 7);
        Check(@"17 table: DMSMAttrWith hands the window over as placed by the user", w17 && !w17.managed && w17.time == 7 && w17.sz.normalizedSize.width == 0.5 && gSMPlacedByUser == placedBefore + 1, @"");
        Check(@"17 table: already the user's -> the same object, not counted", DMSMAttrPlacedByUser(w17) == w17 && gSMPlacedByUser == placedBefore + 1, @"");
        Check(@"17 table: nil stays nil", DMSMAttrPlacedByUser(nil) == nil, @"");
        Check(@"not attributes: handed back unchanged (never fatal)", DMSMAttrPlacedByUser(@"x") == (id)@"x" || [DMSMAttrPlacedByUser(@"x") isEqual:@"x"], @"");
        // 8. the layout-role check (17 table): SpringBoard's own answer, through dlsym
        NSMutableArray *rb = [NSMutableArray array];
        DMSMCheckRoles17(rb, nil);
        Check(@"roles: exported stand-ins found, 1/2/5/6 valid, constants as ours", rb.count == 0 && [gSMRolesNote containsString:@"roles 1,2,5,6 valid"] && [gSMRolesNote containsString:@"additional 5..12"], gSMRolesNote ?: @"(none)");
        gTestRefuseRole = 5; [rb removeAllObjects];
        DMSMCheckRoles17(rb, nil);
        Check(@"roles: SpringBoard refusing role 5 fails the check", rb.count == 1 && [rb[0] containsString:@"layout roles 5"] && [gSMRolesNote hasPrefix:@"DIFFERENT"], [rb componentsJoinedByString:@"; "]);
        gTestRefuseRole = 0; [rb removeAllObjects];
        DMSMCheckRoles17(rb, @"roles");
        Check(@"roles: debug simulate 'roles' refuses role 6", rb.count == 1 && [rb[0] containsString:@"layout roles 6"], [rb componentsJoinedByString:@"; "]);
        // 9. one layout pass around 17.6.1's own (stand-in): container 1194 x 834, screen edge padding 48 (17.6.1's for this size), our stage area
        //    under the menu bar + title bar (48) and above the Dock (834 - 117 - 2)
        CGRect cont = CGRectMake(0, 0, 1194, 834), ours = CGRectMake(0, 48, 1194, 834 - 117 - 2 - 48);
        double pad = 48;
        {   // a lone system-managed window: Apple alone centres it
            SBContinuousExposeAutoLayoutSpace *s1 = [SBContinuousExposeAutoLayoutSpace new]; s1.items = @[Item(300, 400, 500, 400, YES)];
            ApplePass176(s1, cont, pad, ours);
            Check(@"pass: Apple alone centres a lone system-managed window", fabs(Pos(s1, 0).x - 597) < 0.5 && fabs(Pos(s1, 0).y - CGRectGetMidY(ours)) < 0.5, P(Pos(s1, 0)));
            SBContinuousExposeAutoLayoutSpace *s2 = [SBContinuousExposeAutoLayoutSpace new]; s2.items = @[Item(300, 400, 500, 400, YES)];
            DMSM17Pass ps = DMSM17PassBegin(s2, YES, cont);
            BOOL hidden = ps.loneHidden && !Def(s2, 0);
            CGRect a = ApplePass176(s2, cont, pad, ours);
            int mv = DMSM17PassEnd(&ps, a);
            Check(@"pass: our begin/end keep a lone system-managed window where it is", hidden && fabs(Pos(s2, 0).x - 300) < 0.5 && fabs(Pos(s2, 0).y - 400) < 0.5 && mv == 0, [NSString stringWithFormat:@"%@ moved %d", P(Pos(s2, 0)), mv]);
            Check(@"pass: its flag is back as it was afterwards", Def(s2, 0) && !ps.loneHidden, @"");
        }
        {   // a lone window placed by the user (DMSMAttrPlacedByUser): Apple alone already keeps it -- the cause fixed, not the effect
            SBContinuousExposeAutoLayoutSpace *s3 = [SBContinuousExposeAutoLayoutSpace new]; s3.items = @[Item(300, 400, 500, 400, NO)];
            ApplePass176(s3, cont, pad, ours);
            Check(@"pass: Apple alone keeps a lone window placed by the user", fabs(Pos(s3, 0).x - 300) < 0.5 && fabs(Pos(s3, 0).y - 400) < 0.5, P(Pos(s3, 0)));
        }
        {   // close to the left/top edges: Apple's padding pushes it in; ours keeps it at the screen edge, below the menu bar
            SBContinuousExposeAutoLayoutSpace *s4 = [SBContinuousExposeAutoLayoutSpace new]; s4.items = @[Item(260, 230, 500, 400, NO), Item(900, 400, 400, 300, NO)];
            DMSM17Pass ps = DMSM17PassBegin(s4, YES, cont);
            CGRect a = ApplePass176(s4, cont, pad, ours);
            CGPoint applesOwn = Pos(s4, 0);
            int mv = DMSM17PassEnd(&ps, a);
            Check(@"pass: Apple's padding moved the edge window in", fabs(applesOwn.x - 298) < 0.5 && fabs(applesOwn.y - 248) < 0.5, P(applesOwn));
            Check(@"pass: ours puts it back at the screen's left edge (top kept under the bar)", fabs(Pos(s4, 0).x - 260) < 0.5 && fabs(Pos(s4, 0).y - 248) < 0.5 && mv == 1, [NSString stringWithFormat:@"%@ moved %d", P(Pos(s4, 0)), mv]);
            Check(@"pass: the other window untouched", fabs(Pos(s4, 1).x - 900) < 0.5 && fabs(Pos(s4, 1).y - 400) < 0.5, P(Pos(s4, 1)));
        }
        {   // our full screen inside the stage beside a window with no place yet
            SBContinuousExposeAutoLayoutSpace *s5 = [SBContinuousExposeAutoLayoutSpace new]; s5.items = @[Item(597, 417, 1194, 834, NO), Item(0, 0, 500, 400, NO)];
            SBContinuousExposeAutoLayoutSpace *s5a = [SBContinuousExposeAutoLayoutSpace new]; s5a.items = @[Item(597, 417, 1194, 834, NO), Item(300, 300, 500, 400, NO)];
            ApplePass176(s5a, cont, pad, ours);
            Check(@"pass: Apple alone moves a full-screen window that is not alone (padding clamp)", fabs(Pos(s5a, 0).x - 549) < 0.5 && fabs(Pos(s5a, 0).y - 369) < 0.5, P(Pos(s5a, 0)));
            DMSM17Pass ps = DMSM17PassBegin(s5, YES, cont);
            CGRect a = ApplePass176(s5, cont, pad, ours);
            DMSM17PassEnd(&ps, a);
            Check(@"pass: our full screen beside a window ends centred on the screen (Apple's clamp moved it 48 pt)", fabs(Pos(s5, 0).x - 597) < 0.5 && fabs(Pos(s5, 0).y - 417) < 0.5, P(Pos(s5, 0)));
            Check(@"pass: a window with no place yet stays Apple's (centred in the stage area)", fabs(Pos(s5, 1).x - 597) < 0.5 && fabs(Pos(s5, 1).y - CGRectGetMidY(ours)) < 0.5, P(Pos(s5, 1)));
        }
        {   // a lone full-screen window that is system managed: Apple's default-position branch comes first and centres it in the STAGE AREA (y =
            //  its middle, 381.5 under our area) -- ours puts it back on the screen's centre; its flag is not touched
            SBContinuousExposeAutoLayoutSpace *s9 = [SBContinuousExposeAutoLayoutSpace new]; s9.items = @[Item(597, 417, 1194, 834, YES)];
            DMSM17Pass ps = DMSM17PassBegin(s9, YES, cont);
            BOOL untouched = !ps.loneHidden && Def(s9, 0);
            CGRect a = ApplePass176(s9, cont, pad, ours);
            CGPoint applesOwn = Pos(s9, 0);
            int mv = DMSM17PassEnd(&ps, a);
            Check(@"pass: Apple alone puts a lone system-managed full-screen window at the stage area's middle", fabs(applesOwn.y - CGRectGetMidY(ours)) < 0.5, P(applesOwn));
            Check(@"pass: ours puts it back on the screen's centre, flag untouched", untouched && Def(s9, 0) && fabs(Pos(s9, 0).x - 597) < 0.5 && fabs(Pos(s9, 0).y - 417) < 0.5 && mv == 1, [NSString stringWithFormat:@"%@ moved %d", P(Pos(s9, 0)), mv]);
        }
        {   // taller than our stage area: its top at the area's top (title bar reachable)
            SBContinuousExposeAutoLayoutSpace *s6 = [SBContinuousExposeAutoLayoutSpace new]; s6.items = @[Item(597, 500, 600, 800, NO), Item(200, 300, 300, 300, NO)];
            DMSM17Pass ps = DMSM17PassBegin(s6, YES, cont);
            CGRect a = ApplePass176(s6, cont, pad, ours);
            DMSM17PassEnd(&ps, a);
            Check(@"pass: a window taller than the area keeps its top at the area's top", fabs(Pos(s6, 0).y - (48 + 400)) < 0.5, P(Pos(s6, 0)));
        }
        {   // no container known (the configuration unreadable): nothing remembered, Apple's result stays; a nonsense area moves nothing
            SBContinuousExposeAutoLayoutSpace *s7 = [SBContinuousExposeAutoLayoutSpace new]; s7.items = @[Item(260, 230, 500, 400, YES)];
            DMSM17Pass ps = DMSM17PassBegin(s7, NO, CGRectZero);
            Check(@"pass: no container -> nothing remembered, flag not touched", !ps.loneHidden && Def(s7, 0), @"");
            SBContinuousExposeAutoLayoutSpace *s8 = [SBContinuousExposeAutoLayoutSpace new]; s8.items = @[Item(300, 400, 500, 400, YES)];
            DMSM17Pass p8 = DMSM17PassBegin(s8, YES, cont);
            int mv = DMSM17PassEnd(&p8, CGRectMake(0, 0, NAN, 10));
            Check(@"pass: a nonsense area moves nothing, the flag still comes back", mv == -1 && Def(s8, 0), [NSString stringWithFormat:@"%d", mv]);
        }
        // 9b. (1.8.8.3) a window the user let go partly past the screen's edge: the hook hands the pass a callback (StatusBar.x DMSMPastEdgeHeld) that
        //     answers for the places recorded at the drop; such a window goes back to its own place, not into the stage area; any other as before
        {
            SBContinuousExposeAutoLayoutSpace *s10 = [SBContinuousExposeAutoLayoutSpace new];
            s10.items = @[Item(-100, 400, 500, 400, NO), Item(1300, 600, 400, 300, NO), Item(600, 700, 400, 300, NO), Item(-150, 300, 400, 300, NO)];
            gKeptN = 2; gKeptAt[0] = CGPointMake(-100, 400); gKeptAt[1] = CGPointMake(1300, 600); gKeptSize[0] = CGSizeMake(500, 400); gKeptSize[1] = CGSizeMake(400, 300);
            gKeptAsked = 0; gKeptCont = CGSizeZero;
            DMSM17Pass ps = DMSM17PassBegin(s10, YES, cont);
            Check(@"past edge: the pass begins with no callback and the container's size", ps.kept == NULL && ps.keptPast == 0 && ps.container.width == 1194 && ps.container.height == 834, @"");
            ps.kept = TKept;
            CGRect a = ApplePass176(s10, cont, pad, ours);
            CGPoint applesOwn = Pos(s10, 0);
            int mv = DMSM17PassEnd(&ps, a);
            Check(@"past edge: Apple's pass pulled the window past the left edge in", fabs(applesOwn.x - 298) < 0.5, P(applesOwn));
            Check(@"past edge: ours puts a recorded window past the left edge back at its own place (400 of its 500 pt off the screen)", fabs(Pos(s10, 0).x + 100) < 0.5 && fabs(Pos(s10, 0).y - 400) < 0.5, P(Pos(s10, 0)));
            Check(@"past edge: ... and one past the right edge", fabs(Pos(s10, 1).x - 1300) < 0.5 && fabs(Pos(s10, 1).y - 600) < 0.5, P(Pos(s10, 1)));
            Check(@"past edge: a window not recorded is kept inside the stage area as before (its bottom on the area's)", fabs(Pos(s10, 2).x - 600) < 0.5 && fabs(Pos(s10, 2).y - (CGRectGetMaxY(ours) - 150)) < 0.5, P(Pos(s10, 2)));
            Check(@"past edge: ... and one past the left edge that is not recorded comes back inside (its left at the screen's edge)", fabs(Pos(s10, 3).x - 200) < 0.5 && fabs(Pos(s10, 3).y - 300) < 0.5, P(Pos(s10, 3)));
            Check(@"past edge: the callback asked with each window's place and size and the container's size; two kept, four moved", gKeptAsked == 4 && gKeptCont.width == 1194 && gKeptCont.height == 834 && ps.keptPast == 2 && mv == 4, [NSString stringWithFormat:@"asked %d kept %d moved %d", gKeptAsked, ps.keptPast, mv]);
        }
        {   // (1.8.9, B114) the window under Stage Manager's own drag, past the right edge where the finger has it (17.5.1: clamped at the edge for the
            // whole drag): asked first, kept where the question hands it back; the others as before; no question handed over: as before
            SBContinuousExposeAutoLayoutSpace *s10d = [SBContinuousExposeAutoLayoutSpace new];
            s10d.items = @[Item(1005, 400, 400, 300, NO), Item(600, 500, 400, 300, NO), Item(597, 417, 1194, 834, NO)];
            gKeptN = 0; gKeptAsked = 0; gDragAsked = 0; gDragBeforeKept = 0; gDragItem = s10d.items[0]; gDragMove = CGPointMake(0, 12);
            DMSM17Pass ps = DMSM17PassBegin(s10d, YES, cont);
            Check(@"B114: the pass begins with no dragged question", ps.dragged == NULL, @"");
            ps.kept = TKept; ps.dragged = TDragged;
            CGRect a = ApplePass176(s10d, cont, pad, ours);
            DMSM17PassEnd(&ps, a);
            Check(@"B114: the window under Stage Manager's own drag past the right edge: kept where the question hands its place back (the finger's, its top held)",
                  fabs(Pos(s10d, 0).x - 1005) < 0.5 && fabs(Pos(s10d, 0).y - 412) < 0.5 && ps.keptPast == 1, [NSString stringWithFormat:@"%@ kept %d", P(Pos(s10d, 0)), ps.keptPast]);
            Check(@"B114: asked for each window but the full-screen one, before the callback; the other window as before",
                  gDragAsked == 2 && gDragBeforeKept == 1 && fabs(Pos(s10d, 1).x - 600) < 0.5, [NSString stringWithFormat:@"asked %d first %d %@", gDragAsked, gDragBeforeKept, P(Pos(s10d, 1))]);
            SBContinuousExposeAutoLayoutSpace *s10e = [SBContinuousExposeAutoLayoutSpace new]; s10e.items = @[Item(1005, 400, 400, 300, NO)];
            gKeptN = 0; gKeptAsked = 0; gDragAsked = 0;
            DMSM17Pass pe = DMSM17PassBegin(s10e, YES, cont);
            pe.kept = TKept;
            CGRect ae = ApplePass176(s10e, cont, pad, ours);
            DMSM17PassEnd(&pe, ae);
            Check(@"B114: no dragged question handed over (the code before): clamped into the stage area as before", Pos(s10e, 0).x + 200 <= CGRectGetMaxX(ours) + 0.5 && gDragAsked == 0, P(Pos(s10e, 0)));
            gDragItem = nil; gDragMove = CGPointZero; gKeptN = 0;
        }
        {   // its top above the stage area (under the menu bar): never kept there, clamped as any other; a full-screen window is not asked
            SBContinuousExposeAutoLayoutSpace *s11 = [SBContinuousExposeAutoLayoutSpace new]; s11.items = @[Item(-100, 230, 500, 400, NO), Item(597, 417, 1194, 834, NO)];
            gKeptN = 1; gKeptAt[0] = CGPointMake(-100, 230); gKeptSize[0] = CGSizeMake(500, 400); gKeptAsked = 0;
            DMSM17Pass ps = DMSM17PassBegin(s11, YES, cont);
            ps.kept = TKept;
            CGRect a = ApplePass176(s11, cont, pad, ours);
            DMSM17PassEnd(&ps, a);
            Check(@"past edge: a recorded window whose kept top is above the stage area is kept inside as before (top under the bar, left at the edge)", fabs(Pos(s11, 0).x - 250) < 0.5 && fabs(Pos(s11, 0).y - 248) < 0.5 && ps.keptPast == 0, P(Pos(s11, 0)));
            Check(@"past edge: the full-screen window is not asked and stays centred (the other one is)", gKeptAsked == 1 && fabs(Pos(s11, 1).x - 597) < 0.5 && fabs(Pos(s11, 1).y - 417) < 0.5, [NSString stringWithFormat:@"asked %d %@", gKeptAsked, P(Pos(s11, 1))]);
        }
        {   // (1.8.8.4) let go past the left edge at the screen's top edge while the menu bar hid itself (its card at 24), the bar back since (the stage area
            // under it at 48): kept by the real rule under the bar again, past the left edge still (it was clamped fully inside: its top above the area)
            SBContinuousExposeAutoLayoutSpace *s11b = [SBContinuousExposeAutoLayoutSpace new]; s11b.items = @[Item(-100, 224, 500, 400, NO)];
            gKeptN = 1; gKeptAt[0] = CGPointMake(-100, 224); gKeptSize[0] = CGSizeMake(500, 400); gKeptAsked = 0; gRuleDragged = 0;
            gRuleDesk = CGRectMake(0, 24, 1194, 834 - 117 - 2 - 24);   // (the desktop under the 24 pt bar again)
            DMSM17Pass ps = DMSM17PassBegin(s11b, YES, cont);
            ps.kept = TKeptRule;
            CGRect a = ApplePass176(s11b, cont, pad, ours);
            DMSM17PassEnd(&ps, a);
            Check(@"past edge: recorded at the top edge while the bar hid itself, the bar back: under it again (card top 48), still 350 pt past the left edge", fabs(Pos(s11b, 0).x + 100) < 0.5 && fabs(Pos(s11b, 0).y - 248) < 0.5 && ps.keptPast == 1, [NSString stringWithFormat:@"%@ kept %d", P(Pos(s11b, 0)), ps.keptPast]);
        }
        {   // no container known: the callback is never asked (nothing to compare the record's screen with)
            SBContinuousExposeAutoLayoutSpace *s12 = [SBContinuousExposeAutoLayoutSpace new]; s12.items = @[Item(-100, 400, 500, 400, NO)];
            gKeptN = 1; gKeptAt[0] = CGPointMake(-100, 400); gKeptSize[0] = CGSizeMake(500, 400); gKeptAsked = 0;
            DMSM17Pass ps = DMSM17PassBegin(s12, NO, CGRectZero);
            ps.kept = TKept;
            DMSM17PassEnd(&ps, ours);
            Check(@"past edge: no container -> nothing remembered, the callback not asked", gKeptAsked == 0 && ps.keptPast == 0, @"");
        }
        {   // the callback keeps it elsewhere (a Dock grown since the drop: its title bar moved up above it): the window goes where the callback says
            SBContinuousExposeAutoLayoutSpace *s13 = [SBContinuousExposeAutoLayoutSpace new]; s13.items = @[Item(500, 900, 500, 400, NO)];
            gKeptN = 1; gKeptAt[0] = CGPointMake(500, 900); gKeptSize[0] = CGSizeMake(500, 400); gKeptAsked = 0; gKeptMove = CGPointMake(0, -40);
            DMSM17Pass ps = DMSM17PassBegin(s13, YES, cont);
            ps.kept = TKept;
            CGRect a = ApplePass176(s13, cont, pad, ours);
            DMSM17PassEnd(&ps, a);
            Check(@"past edge: kept where the callback keeps it (40 pt up, still past the bottom), not at the old place nor clamped", fabs(Pos(s13, 0).x - 500) < 0.5 && fabs(Pos(s13, 0).y - 860) < 0.5 && ps.keptPast == 1, P(Pos(s13, 0)));
            gKeptMove = CGPointZero;
        }
        {   // (1.8.8.3, as Aerial, Zetsu and MilkyWay4) the real rule: a window let go past the bottom, its title bar behind the Dock, stays there when the
            // Dock has grown since (nothing lifts it above the Dock); one let go under the menu bar and past the left edge goes down only as far as a
            // taller menu bar needs
            SBContinuousExposeAutoLayoutSpace *s14 = [SBContinuousExposeAutoLayoutSpace new];
            s14.items = @[Item(500, 950, 500, 400, NO), Item(-100, 248, 500, 400, NO), Item(600, 500, 400, 300, NO)];
            gKeptN = 2; gKeptAt[0] = CGPointMake(500, 950); gKeptSize[0] = CGSizeMake(500, 400); gKeptAt[1] = CGPointMake(-100, 248); gKeptSize[1] = CGSizeMake(500, 400);
            gKeptAsked = 0; gRuleDragged = 0;
            gRuleDesk = CGRectMake(0, 40, 1194, 834 - 160 - 2 - 40);   // (a taller menu bar, 40 pt, and a bigger Dock, its line at 672)
            DMSM17Pass ps = DMSM17PassBegin(s14, YES, cont);
            ps.kept = TKeptRule;
            CGRect a = ApplePass176(s14, cont, pad, ours);
            DMSM17PassEnd(&ps, a);
            Check(@"parity: past the bottom with its bar behind a Dock grown since: kept where it was let go, as on the other engines", fabs(Pos(s14, 0).x - 500) < 0.5 && fabs(Pos(s14, 0).y - 950) < 0.5, P(Pos(s14, 0)));
            Check(@"parity: under a taller menu bar and past the left edge: down 16 pt, still past the edge", fabs(Pos(s14, 1).x + 100) < 0.5 && fabs(Pos(s14, 1).y - 264) < 0.5, P(Pos(s14, 1)));
            Check(@"parity: a window not recorded inside as before; two kept", fabs(Pos(s14, 2).x - 600) < 0.5 && fabs(Pos(s14, 2).y - 500) < 0.5 && ps.keptPast == 2, [NSString stringWithFormat:@"%@ kept %d", P(Pos(s14, 2)), ps.keptPast]);
        }
        {   // (1.8.8.3, as Aerial, Zetsu and MilkyWay4) a resize by hand of a window past the left edge (its bottom-right corner): at its new size it stays
            // where it is, its left and top sides where they were; another window whose left side is elsewhere is not it (clamped as before)
            SBContinuousExposeAutoLayoutSpace *s15 = [SBContinuousExposeAutoLayoutSpace new];
            s15.items = @[Item(-50, 425, 600, 450, NO), Item(0, 425, 600, 450, NO)];
            gKeptN = 1; gKeptAt[0] = CGPointMake(-100, 400); gKeptSize[0] = CGSizeMake(500, 400);
            gRuleFrom = CGRectMake(-350, 200, 500, 400); gRuleDragged = kDMSMPastEdgeRight | kDMSMPastEdgeBottom; gKeptAsked = 0;
            gRuleDesk = CGRectMake(0, 24, 1194, 834 - 117 - 2 - 24);
            DMSM17Pass ps = DMSM17PassBegin(s15, YES, cont);
            ps.kept = TKeptRule;
            CGRect a = ApplePass176(s15, cont, pad, ours);
            CGPoint applesOwn = Pos(s15, 0);
            DMSM17PassEnd(&ps, a);
            Check(@"parity: resized by its corner, 350 pt still past the left edge: Apple's pass pulled it in", fabs(applesOwn.x - 348) < 0.5, P(applesOwn));
            Check(@"parity: ... ours keeps it where it is at its new size (as the other engines' resizes)", fabs(Pos(s15, 0).x + 50) < 0.5 && fabs(Pos(s15, 0).y - 425) < 0.5 && ps.keptPast == 1, P(Pos(s15, 0)));
            Check(@"parity: a window whose left side is elsewhere is not the one resized: inside the stage area as before", fabs(Pos(s15, 1).x - 300) < 0.5, P(Pos(s15, 1)));
            gRuleDragged = 0;
        }
        // 10. the size grid (gridWidths / gridHeights): every whole point up to the screen; 17+ heights from 300 (17.6.1's list starts at 480)
        NSArray *appleH = @[@480, @530, @600, @700, @786], *appleW = @[@320, @414, @600, @1146], *trollH = @[@150, @170, @190, @786];
        gSMLayoutGen = 16;
        NSArray *g16 = DMSMFineGrid(appleH, 834, 1);
        Check(@"grid 16: heights from Apple's 480, every point to the screen", [g16.firstObject doubleValue] == 480 && [g16.lastObject doubleValue] == 834 && g16.count == 355, [NSString stringWithFormat:@"%@..%@ (%lu)", g16.firstObject, g16.lastObject, (unsigned long)g16.count]);
        gSMLayoutGen = 17;
        NSArray *g17 = DMSMFineGrid(appleH, 834, 1);
        Check(@"grid 17: heights from 300", [g17.firstObject doubleValue] == 300 && [g17.lastObject doubleValue] == 834 && g17.count == 535, [NSString stringWithFormat:@"%@..%@ (%lu)", g17.firstObject, g17.lastObject, (unsigned long)g17.count]);
        Check(@"grid 17: Apple's smallest height recorded for the diagnostics", gSMAppleGridLo[1] == 480, [NSString stringWithFormat:@"%g", gSMAppleGridLo[1]]);
        NSArray *gw17 = DMSMFineGrid(appleW, 1194, 0);
        Check(@"grid 17: widths keep Apple's minimum (320)", [gw17.firstObject doubleValue] == 320 && [gw17.lastObject doubleValue] == 1194, [NSString stringWithFormat:@"%@..%@", gw17.firstObject, gw17.lastObject]);
        NSArray *t17 = DMSMFineGrid(trollH, 834, 1);
        Check(@"grid 17: TrollPad's heights (from 150) start at the smallest window's app (300)", [t17.firstObject doubleValue] == 300 && [t17.lastObject doubleValue] == 834, [NSString stringWithFormat:@"%@..%@", t17.firstObject, t17.lastObject]);
        Check(@"grid 17: Apple's (TrollPad's) first height still recorded as it is for the diagnostics", gSMAppleGridLo[1] == 150, [NSString stringWithFormat:@"%g", gSMAppleGridLo[1]]);
        NSArray *trollW = @[@150, @160, @170, @928];
        NSArray *tw17 = DMSMFineGrid(trollW, 1024, 0);
        Check(@"grid 17: TrollPad's widths (from 150) start at the smallest window (320)", [tw17.firstObject doubleValue] == 320 && [tw17.lastObject doubleValue] == 1024 && tw17.count == 705, [NSString stringWithFormat:@"%@..%@ (%lu)", tw17.firstObject, tw17.lastObject, (unsigned long)tw17.count]);
        NSArray *wide = DMSMFineGrid(@[@414, @600, @1200], 1366, 0);
        Check(@"grid 17: a wider first width of Apple's (414, wide displays) is Apple's", [wide.firstObject doubleValue] == 414, [NSString stringWithFormat:@"%@", wide.firstObject]);
        gSMLayoutGen = 16;
        NSArray *t16 = DMSMFineGrid(trollH, 768, 1), *tw16 = DMSMFineGrid(trollW, 1024, 0);
        Check(@"grid 16: TrollPad's lists (iPad 2, from 150) start at the smallest window, 320 x 300", [t16.firstObject doubleValue] == 300 && [tw16.firstObject doubleValue] == 320 && [t16.lastObject doubleValue] == 768, [NSString stringWithFormat:@"%@ x %@", tw16.firstObject, t16.firstObject]);
        Check(@"grid 16: a height list of Apple's from above 300 is Apple's", [DMSMFineGrid(appleH, 834, 1).firstObject doubleValue] == 480, @"");
        Check(@"grid: a screen too narrow for the smallest window keeps the list's own start", [DMSMFineGrid(@[@150, @200], 310, 0).firstObject doubleValue] == 150, @"");
        gSMLayoutGen = 17;
        NSArray *odd = @[@"480", @600];
        Check(@"grid: a list that is not all numbers is Apple's as it is", DMSMFineGrid(odd, 834, 1) == odd, @"");
        Check(@"grid: a screen too small for the floor keeps Apple's list start", [DMSMFineGrid(@[@200, @250], 280, 1).firstObject doubleValue] == 200, @"");
        // 11. the diagnostics' hook list leaves out the engine's hooks for the other iPadOS
        gSMLayoutGen = 17;
        Check(@"diag 17: iPadOS 16's layout hooks are not 'missing'", DMSMHookNotForThisOS("SBChamoisOverlappingController", "_horizontallyCenterModel:stageArea:") && DMSMHookNotForThisOS("SBMutableChamoisOverlappingModel", "setCenter:forItem:"), @"");
        Check(@"diag 17: the 17 layout hooks stay in the list", !DMSMHookNotForThisOS("SBContinuousExposeAutoLayoutController", "stageAreaForSpace:configuration:"), @"");
        Check(@"diag: the corner radius name that is not here is left out, the other kept", DMSMHookNotForThisOS("SBSwitcherChamoisLayoutAttributes", "stageCornerRaddii") && !DMSMHookNotForThisOS("SBSwitcherChamoisLayoutAttributes", "stageCornerRadii"), @"");
        Check(@"diag: an ordinary hook stays", !DMSMHookNotForThisOS("SBIconView", "_handleTap"), @"");
        // 12. iPadOS 17: window sizes kept in points (SpringBoard's own windows: {700, 747.05} type 0 of {1366, 1024} on 17.5.1)
        {
            SBDisplayItemLayoutAttributes *a = [SBDisplayItemLayoutAttributes new];
            DMSMAttributedSize got = {{0}};
            gSMLayoutGen = 16; gSMPointSizes = -1;
            a.sz = (DMSMAttributedSize){ CGSizeMake(700, 747.05), CGRectMake(0, 0, 1366, 1024), 0 };
            Check(@"sizes 16 table: a points size is still refused (16.x keeps fractions)", !DMSMAttrAttributedSize(a, &got), @"");
            Check(@"sizes 16 table: Apple's reading is never asked", !DMSMPointSizes() && gSMPointSizes == -1, [NSString stringWithFormat:@"%d", gSMPointSizes]);
            gSMLayoutGen = 17; gSMPointSizes = -1;
            Check(@"sizes 17 table, no -_sizeForAttributedSize: here: fractions are handed over", !DMSMPointSizes() && gSMPointSizes == 0, @"");
            BOOL r = DMSMAttrAttributedSize(a, &got);
            Check(@"sizes 17 table: SpringBoard's points size read as fractions of its reference", r && fabs(got.normalizedSize.width - 700.0 / 1366.0) < 1e-9 && fabs(got.normalizedSize.height - 747.05 / 1024.0) < 1e-9 && got.referenceBounds.size.width == 1366,
                  NSStringFromCGSize(got.normalizedSize));
            DMSMAttributedSize frac = { CGSizeMake(0.5, 0.6), CGRectMake(0, 0, 1194, 834), 0 };
            SBDisplayItemLayoutAttributes *w = DMSMAttrWithSize(a, frac);
            Check(@"sizes 17 table without Apple's reading: the fraction itself is handed over", w && w.sz.normalizedSize.width == 0.5 && w.sz.normalizedSize.height == 0.6, NSStringFromCGSize(w.sz.normalizedSize));
            class_addMethod([SBDisplayItemLayoutAttributes class], NSSelectorFromString(@"_sizeForAttributedSize:inBounds:defaultSize:screenEdgePadding:"), (IMP)Apple175SizeFor,
                            [[NSString stringWithFormat:@"%s@:%s%s%s%s", @encode(CGSize), @encode(DMSMAttributedSize), @encode(CGRect), @encode(CGSize), @encode(double)] UTF8String]);
            gSMPointSizes = -1;
            Check(@"sizes 17 table: Apple's reading asked once -> points", DMSMPointSizes() && gSMPointSizes == 1, @"");
            w = DMSMAttrWithSize(a, frac);
            Check(@"sizes 17 table: a fraction is handed over in points (597 x 500.4)", w && fabs(w.sz.normalizedSize.width - 597.0) < 1e-9 && fabs(w.sz.normalizedSize.height - 500.4) < 1e-9 && w.sz.referenceBounds.size.width == 1194 && w.sz.type == 0,
                  NSStringFromCGSize(w.sz.normalizedSize));
            CGSize appleFrac = Apple175SizeFor(nil, NULL, frac, CGRectMake(0, 0, 1194, 834), CGSizeZero, 0), applePts = Apple175SizeFor(nil, NULL, w.sz, CGRectMake(0, 0, 1194, 834), CGSizeZero, 0);
            Check(@"sizes 17 table: Apple reads the points as the same window as the fraction", fabs(appleFrac.width - applePts.width) < 1e-9 && fabs(appleFrac.height - applePts.height) < 1e-9, [NSString stringWithFormat:@"%@ vs %@", NSStringFromCGSize(appleFrac), NSStringFromCGSize(applePts)]);
            DMSMAttributedSize back = {{0}};
            Check(@"sizes 17 table: read back = the fraction we handed over", DMSMAttrAttributedSize(w, &back) && fabs(back.normalizedSize.width - 0.5) < 1e-12 && fabs(back.normalizedSize.height - 0.6) < 1e-12, NSStringFromCGSize(back.normalizedSize));
            DMSMAttributedSize full = { CGSizeMake(1.0, 1.0), CGRectMake(0, 0, 1194, 834), 3 };
            w = DMSMAttrWithSize(a, full);
            Check(@"sizes 17 table: full width and height (type 3) handed over as it is", w && w.sz.normalizedSize.width == 1.0 && w.sz.type == 3, NSStringFromCGSize(w.sz.normalizedSize));
            a.sz = (DMSMAttributedSize){ CGSizeMake(0, 0), CGRectMake(0, 0, 1024, 1366), 6 };
            Check(@"sizes 17 table: an unset size (Default width and height) reads as zero, type kept", DMSMAttrAttributedSize(a, &got) && got.normalizedSize.width == 0 && got.type == 6, @"");
            a.sz = (DMSMAttributedSize){ CGSizeMake(928, 1189), CGRectMake(0, 0, 1024, 1366), 6 };
            Check(@"sizes 17 table: Apple's own default size (type 6, points) reads as fractions, type kept", DMSMAttrAttributedSize(a, &got) && fabs(got.normalizedSize.width - 928.0 / 1024.0) < 1e-9 && got.type == 6, NSStringFromCGSize(got.normalizedSize));
            a.sz = (DMSMAttributedSize){ CGSizeMake(10.5, 0.5), CGRectMake(0, 0, 1366, 1024), 0 };
            Check(@"sizes 17 table: Apple's threshold -- one part over 10 makes both points", DMSMAttrAttributedSize(a, &got) && fabs(got.normalizedSize.width - 10.5 / 1366.0) < 1e-12 && fabs(got.normalizedSize.height - 0.5 / 1024.0) < 1e-12, NSStringFromCGSize(got.normalizedSize));
            a.sz = (DMSMAttributedSize){ CGSizeMake(700, 747), CGRectZero, 0 };
            Check(@"sizes 17 table: points with no reference and no screen to read them in: refused", !DMSMAttrAttributedSize(a, &got), @"");
            a.sz = (DMSMAttributedSize){ CGSizeMake(NAN, 500), CGRectMake(0, 0, 1366, 1024), 0 };
            Check(@"sizes 17 table: not a number is refused", !DMSMAttrAttributedSize(a, &got), @"");
            gSMPointSizes = -1;
        }
        {   // SpringBoard's role symbols are read as data only (DMSMDataSymbolIn, b408cf6): a constant and a variable of an image are accepted, a function
            // of that image and a function of the shared cache are refused, a shared-cache data symbol (slid) is accepted (logic test F8)
            static const long long kTestRole = 25; static long long gTestRole = 7;
            const long long *pc = DMSMDataSymbolIn((void *)&kTestRole), *pv = DMSMDataSymbolIn((void *)&gTestRole);
            Check(@"role symbols: a constant of this image is read as data", pc && *pc == 25, @"");
            Check(@"role symbols: a variable of this image is read as data", pv && *pv == 7, @"");
            Check(@"role symbols: a function of this image is refused (SBLayoutRoleIsValid... as a function)", DMSMDataSymbolIn((void *)&DMSMWholeScreenFrame17) == NULL, @"");
            Check(@"role symbols: a function of the shared cache is refused (objc_msgSend)", DMSMDataSymbolIn((void *)&objc_msgSend) == NULL, @"");
            Check(@"role symbols: a data symbol of the shared cache is read (NSFoundationVersionNumber)", DMSMDataSymbolIn((void *)&NSFoundationVersionNumber) != NULL, @"");
            Check(@"role symbols: nothing for no address", DMSMDataSymbolIn(NULL) == NULL, @"");
        }
        {   // green's full screen inside a desktop (17.5.1: a shared stage's maximized window was laid out 884 x 1270 and put back to snap-to-grid)
            CGRect b = CGRectMake(0, 0, 1024, 1366), grid = CGRectMake(70, 48, 884, 1270);
            Check(@"full screen 17: maximized window sharing its stage -> the whole container", DMSMWholeScreenFrame17(YES, YES, 1, grid, b, 3, 2), @"");
            Check(@"full screen 17: an additional side role (7) the same", DMSMWholeScreenFrame17(YES, YES, 7, grid, b, 2, 2), @"");
            Check(@"full screen 17: a window (snap-to-grid) keeps Apple's frame", !DMSMWholeScreenFrame17(YES, YES, 1, grid, b, 3, 0), @"");
            Check(@"full screen 17: zoomed-to-fill (1) keeps Apple's frame", !DMSMWholeScreenFrame17(YES, YES, 1, grid, b, 3, 1), @"");
            Check(@"full screen 17: alone in its stage (Apple's own full screen) left as it is", !DMSMWholeScreenFrame17(YES, YES, 1, grid, b, 1, 2), @"");
            Check(@"full screen 17: already the container -> nothing to change", !DMSMWholeScreenFrame17(YES, YES, 1, b, b, 3, 2), @"");
            Check(@"full screen 17: not our engine -> Apple's frame", !DMSMWholeScreenFrame17(YES, NO, 1, grid, b, 3, 2), @"");
            Check(@"full screen 17: windowing off -> Apple's frame", !DMSMWholeScreenFrame17(NO, YES, 1, grid, b, 3, 2), @"");
            Check(@"full screen 17: floating (3) and centre (4) roles left alone", !DMSMWholeScreenFrame17(YES, YES, 3, grid, b, 3, 2) && !DMSMWholeScreenFrame17(YES, YES, 4, grid, b, 3, 2), @"");
            Check(@"full screen 17: a container that is not a rectangle -> Apple's frame", !DMSMWholeScreenFrame17(YES, YES, 1, grid, CGRectMake(0, 0, NAN, 1366), 3, 2), @"");
        }
        {   // 13. (1.7.5 item 8) the size before overlapping (17 / 18) follows a size we hand over; where the method is not there (16) nothing changes
            SBDisplayItemLayoutAttributes *a = [SBDisplayItemLayoutAttributes new];
            a.sz = (DMSMAttributedSize){ CGSizeMake(0.6, 0.72), CGRectMake(0, 0, 1366, 1024), 0 };
            a.userSz = a.sz;   // (the size it joined its stage with: 820 x 737 on the A12Z)
            gSMLayoutGen = 17; gSMPointSizes = 0;
            DMSMAttributedSize medium = { CGSizeMake(0.4, 0.45), CGRectMake(0, 0, 1366, 1024), 0 };
            NSUInteger refusedBefore = gLog.count;
            SBDisplayItemLayoutAttributes *w = DMSMAttrWithSize(a, medium);
            Check(@"overlap size: without the method (16) the size is handed over and nothing else changes", w && w.sz.normalizedSize.width == 0.4 && w.userSz.normalizedSize.width == 0.6, NSStringFromCGSize(w.userSz.normalizedSize));
            BOOL refused = NO; for (NSUInteger i = refusedBefore; i < gLog.count; i++) if ([gLog[i] containsString:@"REFUSED"]) refused = YES;
            Check(@"overlap size: its missing method is no refusal", !refused, @"");
            IMP setUser = imp_implementationWithBlock(^id(SBDisplayItemLayoutAttributes *me, DMSMAttributedSize u) { SBDisplayItemLayoutAttributes *c = [me copy]; c.userSz = u; return c; });
            class_addMethod([SBDisplayItemLayoutAttributes class], NSSelectorFromString(@"attributesByModifyingAttributedUserSizeBeforeOverlapping:"), setUser,
                            [[NSString stringWithFormat:@"@@:%s", @encode(DMSMAttributedSize)] UTF8String]);
            w = DMSMAttrWithSize(a, medium);
            Check(@"overlap size: with the method (17 / 18) the size before overlapping is the size handed over (Clock's Medium, not its old 820 x 737)",
                  w && w.sz.normalizedSize.width == 0.4 && w.userSz.normalizedSize.width == 0.4 && w.userSz.normalizedSize.height == 0.45 && w.userSz.referenceBounds.size.width == 1366, NSStringFromCGSize(w.userSz.normalizedSize));
            SBDisplayItemLayoutAttributes *w2 = DMSMAttrWith(a, medium, CGPointMake(0.7, 0.6), 0, 9);
            Check(@"overlap size: DMSMAttrWith (size, place, policy, order in one) too", w2 && w2.userSz.normalizedSize.width == 0.4 && w2.center.x == 0.7 && w2.time == 9, @"");
            gSMPointSizes = -1;
        }
        printf("%d of %d passed\n", total - fails, total);
    }
    return fails ? 1 : 0;
}
