// test-inputflowguard.m -- Mac test of the keyboard input host flow-layout size guard (common/InputFlowGuard.h; appbridge/AppBridge.x
// MABInstallInputFlowGuard; GitHub #28). Built by test-inputflowguard.sh in three modes:
//   1. pure C11 (-x c -std=c11 -DUNITS_C11): MSBDInputFlowAxisNeedsClamp, MSBDInputFlowSizeNeedsClamp, MSBDInputFlowClampAxis,
//      MSBDInputFlowShouldGuard, and MSBDInputFlowTypesMatch across finite, negative, zero, -0.0, NaN, +/-Inf, DBL_MAX, and ABI type strings.
//   2. ObjC runtime units (-DUNITS_OBJC): MSBDInputFlowDefiningClass, MSBDInputFlowViewInHost (ancestor depth limit and cycle safety),
//      MSBDInputFlowGuardInstall signature rejection, and slot-pool exhaustion safety (17 distinct delegate classes under ASan/UBSan).
//   3. AppBridge section scenarios (-DGUARD_INC=...): cuts the real MABInstallInputFlowGuard section out of appbridge/AppBridge.x and exercises a
//      faithful UICollectionViewFlowLayout stand-in whose -_getSizingInfosWithExistingSizingDictionary: throws NSInternalInconsistencyException on
//      any negative or NaN delegate / itemSize / headerReferenceSize / footerReferenceSize (matching iOS 16 UIKitCore UICollectionViewFlowLayout.m
//      lines 1501 and 1538). "noguard" / "flagoff" verify the stand-in really throws when unguarded.

#ifdef UNITS_C11
#include <float.h>
#include <math.h>
#include <stdbool.h>
#include <stdio.h>
#include "InputFlowGuard.h"

static int fails = 0, checks = 0;
static void CheckC(bool ok, const char *what) {
    checks++;
    if (!ok) fails++;
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
}

int main(void) {
    CheckC(!MSBDInputFlowAxisNeedsClamp(0.0), "axis 0.0 does not need clamp");
    CheckC(!MSBDInputFlowAxisNeedsClamp(-0.0), "axis -0.0 does not need clamp");
    CheckC(!MSBDInputFlowAxisNeedsClamp(1.0), "axis 1.0 does not need clamp");
    CheckC(!MSBDInputFlowAxisNeedsClamp(48.5), "axis 48.5 does not need clamp");
    CheckC(!MSBDInputFlowAxisNeedsClamp(DBL_MAX), "axis DBL_MAX (finite sentinel) does not need clamp");

    CheckC(MSBDInputFlowAxisNeedsClamp(-0.000001), "axis -1e-6 needs clamp");
    CheckC(MSBDInputFlowAxisNeedsClamp(-DBL_MIN), "axis -DBL_MIN needs clamp");
    CheckC(MSBDInputFlowAxisNeedsClamp(-16.0), "axis -16.0 needs clamp");
    CheckC(MSBDInputFlowAxisNeedsClamp(-DBL_MAX), "axis -DBL_MAX needs clamp");
    CheckC(MSBDInputFlowAxisNeedsClamp((double)NAN), "axis NaN needs clamp");
    CheckC(MSBDInputFlowAxisNeedsClamp(-(double)NAN), "axis -NaN needs clamp");
    CheckC(MSBDInputFlowAxisNeedsClamp((double)INFINITY), "axis +Inf needs clamp");
    CheckC(MSBDInputFlowAxisNeedsClamp(-(double)INFINITY), "axis -Inf needs clamp");

    CheckC(!MSBDInputFlowSizeNeedsClamp(0.0, 0.0), "size {0, 0} valid");
    CheckC(!MSBDInputFlowSizeNeedsClamp(48.0, 38.0), "size {48, 38} valid");
    CheckC(MSBDInputFlowSizeNeedsClamp(-16.0, 38.0), "size {-16, 38} needs clamp");
    CheckC(MSBDInputFlowSizeNeedsClamp(48.0, -4.0), "size {48, -4} needs clamp");
    CheckC(MSBDInputFlowSizeNeedsClamp((double)NAN, 38.0), "size {NaN, 38} needs clamp");
    CheckC(MSBDInputFlowSizeNeedsClamp(48.0, (double)NAN), "size {48, NaN} needs clamp");
    CheckC(MSBDInputFlowSizeNeedsClamp((double)INFINITY, 38.0), "size {+Inf, 38} needs clamp");
    CheckC(MSBDInputFlowSizeNeedsClamp(48.0, -(double)INFINITY), "size {48, -Inf} needs clamp");

    CheckC(MSBDInputFlowClampAxis(48.5) == 48.5, "clamp preserves positive finite value");
    CheckC(MSBDInputFlowClampAxis(0.0) == 0.0 && !signbit(MSBDInputFlowClampAxis(-0.0)), "clamp normalizes zero to +0.0");
    CheckC(MSBDInputFlowClampAxis(-16.0) == 0.0, "clamp maps negative to 0.0");
    CheckC(MSBDInputFlowClampAxis((double)NAN) == 0.0, "clamp maps NaN to 0.0");
    CheckC(MSBDInputFlowClampAxis((double)INFINITY) == 0.0, "clamp maps +Inf to 0.0");
    CheckC(MSBDInputFlowClampAxis(-(double)INFINITY) == 0.0, "clamp maps -Inf to 0.0");

    CheckC(MSBDInputFlowShouldGuard(true, true, true), "guard active only on main thread when enabled and inside input host");
    CheckC(!MSBDInputFlowShouldGuard(false, true, true), "guard inactive off main thread");
    CheckC(!MSBDInputFlowShouldGuard(true, false, true), "guard inactive when disabled by test switch");
    CheckC(!MSBDInputFlowShouldGuard(true, true, false), "guard inactive outside UIInputSetHostView");

    CheckC(MSBDInputFlowTypesMatch("v24@0:8@16", "v", "@:@"), "types match _getSizingInfosWithExistingSizingDictionary:");
    CheckC(MSBDInputFlowTypesMatch("{CGSize=dd}48@0:8@16@24@32", "{CGSize=dd}", "@:@@@"), "types match sizeForItemAtIndexPath: on arm64/x86_64");
    CheckC(MSBDInputFlowTypesMatch("{CGSize=dd}48@0:8@16@24q32", "{CGSize=dd}", "@:@@q"), "types match referenceSizeForHeaderInSection:");
    CheckC(MSBDInputFlowTypesMatch("v32@0:8{CGSize=dd}16", "v@:", "{CGSize=dd}"), "types match setItemSize:");
    CheckC(!MSBDInputFlowTypesMatch("v16@0:8", "v", "@:@"), "types reject missing argument");
    CheckC(!MSBDInputFlowTypesMatch("v32@0:8@16@24", "v", "@:@"), "types reject extra argument");
    CheckC(!MSBDInputFlowTypesMatch("@24@0:8@16", "v", "@:@"), "types reject wrong return type");
    CheckC(!MSBDInputFlowTypesMatch("[12c]16@0:8", "[13c]", "@:"), "types keep digits inside array brackets");
    CheckC(MSBDInputFlowTypesMatch("[12c]16@0:8", "[12c]", "@:"), "types match identical array bracket length");
    CheckC(!MSBDInputFlowTypesMatch(NULL, "v", "@:@"), "types reject NULL actual");

    printf("test-inputflowguard c11 units: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}

#else

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) {
    checks++;
    if (!ok) fails++;
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String);
}

static void MSHookMessageEx(Class c, SEL s, IMP imp, IMP *orig) {
    Method m = class_getInstanceMethod(c, s);
    if (!m) { if (orig) *orig = NULL; return; }
    if (orig) *orig = method_getImplementation(m);
    if (!class_addMethod(c, s, imp, method_getTypeEncoding(m))) {
        method_setImplementation(m, imp);
    }
}

// ---- Stand-in view and UICollectionViewFlowLayout hierarchy ------------------------------------------------------------------------------------
@interface FakeView : NSObject
@property (nonatomic, unsafe_unretained) FakeView *superview;
@property (nonatomic, strong) NSMutableArray<FakeView *> *subviews;
@property (nonatomic) CGRect bounds;
- (void)addSubview:(FakeView *)sub;
@end
@implementation FakeView
- (void)addSubview:(FakeView *)sub {
    if (!_subviews) _subviews = [NSMutableArray array];
    [_subviews addObject:sub];
    sub.superview = self;
}
@end

@interface FakeInputSetHostView : FakeView
@end
@implementation FakeInputSetHostView
@end

@class FakeFlowLayout;
@interface FakeCollectionView : FakeView
@property (nonatomic, unsafe_unretained) id delegate;
@property (nonatomic, strong) FakeFlowLayout *collectionViewLayout;
@property (nonatomic) NSInteger itemCount;
- (instancetype)initWithFrame:(CGRect)frame layout:(FakeFlowLayout *)layout;
- (void)layoutIfNeeded;
@end

@interface FakeFlowLayout : NSObject
@property (nonatomic, unsafe_unretained) FakeCollectionView *collectionView;
@property (nonatomic) CGSize itemSize;
@property (nonatomic) CGSize estimatedItemSize;
@property (nonatomic) CGSize headerReferenceSize;
@property (nonatomic) CGSize footerReferenceSize;
@property (nonatomic) CGSize lastResolvedItemSize;
@property (nonatomic) CGSize lastResolvedHeaderSize;
@property (nonatomic) CGSize lastResolvedFooterSize;
@property (nonatomic) int setItemSizeCalls;
- (void)_getSizingInfosWithExistingSizingDictionary:(id)existing;
@end

@implementation FakeCollectionView
- (instancetype)initWithFrame:(CGRect)frame layout:(FakeFlowLayout *)layout {
    if ((self = [super init])) {
        self.bounds = frame;
        _collectionViewLayout = layout;
        _itemCount = 4;
        layout.collectionView = self;
    }
    return self;
}
- (void)layoutIfNeeded {
    [self.collectionViewLayout _getSizingInfosWithExistingSizingDictionary:nil];
}
@end

// Mirrors iOS 16 UIKitCore -[UICollectionViewFlowLayout _getSizingInfosWithExistingSizingDictionary:] (fcmp d, #0.0; b.lt -> negative or NaN throws)
static BOOL FlowAxisThrowsInUIKit(CGFloat v) {
    return !(v >= 0.0);
}

@implementation FakeFlowLayout
- (instancetype)init {
    if ((self = [super init])) {
        _itemSize = CGSizeMake(50.0, 50.0);
    }
    return self;
}
- (void)setItemSize:(CGSize)itemSize {
    _itemSize = itemSize;
    _setItemSizeCalls++;
}
- (void)_getSizingInfosWithExistingSizingDictionary:(id)existing {
    (void)existing;
    FakeCollectionView *cv = self.collectionView;
    id del = cv.delegate;
    SEL sHeader = @selector(collectionView:layout:referenceSizeForHeaderInSection:);
    SEL sFooter = @selector(collectionView:layout:referenceSizeForFooterInSection:);
    SEL sItem = @selector(collectionView:layout:sizeForItemAtIndexPath:);

    CGSize hs = (del && [del respondsToSelector:sHeader])
        ? ((CGSize (*)(id, SEL, id, id, NSInteger))objc_msgSend)(del, sHeader, cv, self, 0)
        : self.headerReferenceSize;
    if (FlowAxisThrowsInUIKit(hs.width) || FlowAxisThrowsInUIKit(hs.height)) {
        [NSException raise:NSInternalInconsistencyException format:@"Negative sizes are not supported by flow layout. Collection view: %@", cv];
    }
    self.lastResolvedHeaderSize = hs;

    CGSize fs = (del && [del respondsToSelector:sFooter])
        ? ((CGSize (*)(id, SEL, id, id, NSInteger))objc_msgSend)(del, sFooter, cv, self, 0)
        : self.footerReferenceSize;
    if (FlowAxisThrowsInUIKit(fs.width) || FlowAxisThrowsInUIKit(fs.height)) {
        [NSException raise:NSInternalInconsistencyException format:@"Negative sizes are not supported by flow layout. Collection view: %@", cv];
    }
    self.lastResolvedFooterSize = fs;

    if (del && [del respondsToSelector:sItem]) {
        NSInteger n = cv ? cv.itemCount : 1;
        for (NSInteger i = 0; i < n; i++) {
            NSIndexPath *ip = [NSIndexPath indexPathWithIndex:(NSUInteger)i];
            CGSize sz = ((CGSize (*)(id, SEL, id, id, id))objc_msgSend)(del, sItem, cv, self, ip);
            if (FlowAxisThrowsInUIKit(sz.width) || FlowAxisThrowsInUIKit(sz.height)) {
                [NSException raise:NSInternalInconsistencyException
                            format:@"Collection view delegate returned a negative size {%g, %g} from -collectionView:layout:sizeForItemAtIndexPath:",
                            (double)sz.width, (double)sz.height];
            }
            self.lastResolvedItemSize = sz;
        }
    } else {
        CGSize sz = self.itemSize;
        if (FlowAxisThrowsInUIKit(sz.width) || FlowAxisThrowsInUIKit(sz.height)) {
            [NSException raise:NSInternalInconsistencyException format:@"Negative sizes are not supported by flow layout. Collection view: %@", cv];
        }
        self.lastResolvedItemSize = sz;
    }
}
@end

// Subtractive toolbar delegate: mimics a keyboard assistant/emoji bar subtracting fixed 80 pt margins and dividing by itemCount.
// In a Stage Manager window where _UIKeyboardUIPositionInWindowedAppBounds starts at width 0 pt, (0 - 80) / 5 = -16 pt -> crash without guard.
@interface SubtractiveToolbarDelegate : NSObject
@property (nonatomic) CGFloat fixedMargins;
@property (nonatomic) NSInteger columns;
@property (nonatomic) CGFloat fixedHeight;
@property (nonatomic) CGSize headerSize;
@property (nonatomic) CGSize footerSize;
@end
@implementation SubtractiveToolbarDelegate
- (instancetype)init {
    if ((self = [super init])) {
        _fixedMargins = 80.0;
        _columns = 5;
        _fixedHeight = 38.0;
    }
    return self;
}
- (CGSize)collectionView:(id)cv layout:(id)layout sizeForItemAtIndexPath:(id)ip {
    (void)layout; (void)ip;
    CGRect b = ((FakeView *)cv).bounds;
    CGFloat w = (b.size.width - self.fixedMargins) / (CGFloat)self.columns;
    return CGSizeMake(w, self.fixedHeight);
}
- (CGSize)collectionView:(id)cv layout:(id)layout referenceSizeForHeaderInSection:(NSInteger)sec {
    (void)cv; (void)layout; (void)sec;
    return self.headerSize;
}
- (CGSize)collectionView:(id)cv layout:(id)layout referenceSizeForFooterInSection:(NSInteger)sec {
    (void)cv; (void)layout; (void)sec;
    return self.footerSize;
}
@end

@interface InheritedToolbarDelegate : SubtractiveToolbarDelegate
@end
@implementation InheritedToolbarDelegate
@end

@interface SuperCallingToolbarDelegate : SubtractiveToolbarDelegate
@end
@implementation SuperCallingToolbarDelegate
- (CGSize)collectionView:(id)cv layout:(id)layout sizeForItemAtIndexPath:(id)ip {
    CGSize base = [super collectionView:cv layout:layout sizeForItemAtIndexPath:ip];
    return CGSizeMake(base.width - 4.0, base.height);
}
@end

@interface BadSignatureFlowLayout : NSObject
- (id)_getSizingInfosWithExistingSizingDictionary:(id)existing;
- (id)collectionView;
@end
@implementation BadSignatureFlowLayout
- (id)_getSizingInfosWithExistingSizingDictionary:(id)existing { return existing; }
- (id)collectionView { return nil; }
@end

#ifdef UNITS_OBJC
#include "InputFlowGuard.h"

int main(void) {
    @autoreleasepool {
        SEL sItem = @selector(collectionView:layout:sizeForItemAtIndexPath:);
        Check(MSBDInputFlowDefiningClass([SubtractiveToolbarDelegate class], sItem) == [SubtractiveToolbarDelegate class],
              @"defining class: direct implementation resolves to itself");
        Check(MSBDInputFlowDefiningClass([InheritedToolbarDelegate class], sItem) == [SubtractiveToolbarDelegate class],
              @"defining class: inherited implementation resolves to defining superclass");
        Check(MSBDInputFlowDefiningClass([SuperCallingToolbarDelegate class], sItem) == [SuperCallingToolbarDelegate class],
              @"defining class: overriding subclass resolves to subclass, distinct from superclass");
        Check(MSBDInputFlowDefiningClass([NSObject class], sItem) == Nil,
              @"defining class: unimplemented selector returns Nil");
        Check(MSBDInputFlowDefiningClass(Nil, sItem) == Nil,
              @"defining class: Nil class returns Nil");

        FakeInputSetHostView *host = [FakeInputSetHostView new];
        FakeView *chain = host;
        for (int i = 0; i < 10; i++) {
            FakeView *child = [FakeView new];
            [chain addSubview:child];
            chain = child;
        }
        Check(MSBDInputFlowViewInHost(chain, [FakeInputSetHostView class], [FakeView class]),
              @"ancestor walk: finds UIInputSetHostView at depth 10");

        FakeView *tooDeep = host;
        for (int i = 0; i < 40; i++) {
            FakeView *child = [FakeView new];
            [tooDeep addSubview:child];
            tooDeep = child;
        }
        Check(!MSBDInputFlowViewInHost(tooDeep, [FakeInputSetHostView class], [FakeView class]),
              @"ancestor walk: stops cleanly at depth cap without unbounded walk");

        FakeView *cycleA = [FakeView new], *cycleB = [FakeView new];
        cycleA.superview = cycleB;
        cycleB.superview = cycleA;
        Check(!MSBDInputFlowViewInHost(cycleA, [FakeInputSetHostView class], [FakeView class]),
              @"ancestor walk: terminates safely on a pathological superview cycle");

        Check(!MSBDInputFlowGuardInstall([BadSignatureFlowLayout class], [FakeInputSetHostView class], [FakeView class], NULL),
              @"install: refuses a layout class whose _getSizingInfos signature is not v@:@");
        Check(!MSBDInputFlowGuardInstall(Nil, [FakeInputSetHostView class], [FakeView class], NULL),
              @"install: refuses Nil class");

        Check(MSBDInputFlowGuardInstall([FakeFlowLayout class], [FakeInputSetHostView class], [FakeView class], NULL),
              @"install: hooks valid flow layout class");

        // Slot-pool exhaustion safety: create 20 distinct runtime delegate classes (> 16 slots); first 16 clamp, 17..20 do not corrupt memory
        int clampedCount = 0, unhookedThrows = 0;
        for (int i = 0; i < 20; i++) {
            char cname[64];
            snprintf(cname, sizeof(cname), "DynamicToolbarDelegate_%d", i);
            Class dc = objc_allocateClassPair([NSObject class], cname, 0);
            IMP imp = imp_implementationWithBlock(^CGSize(id _self, id cv, id layout, id ip) {
                (void)_self; (void)cv; (void)layout; (void)ip;
                return CGSizeMake(-10.0, 30.0);
            });
            Method proto = class_getInstanceMethod([SubtractiveToolbarDelegate class], sItem);
            class_addMethod(dc, sItem, imp, method_getTypeEncoding(proto));
            objc_registerClassPair(dc);

            id inst = [dc new];
            FakeFlowLayout *fl = [FakeFlowLayout new];
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectZero layout:fl];
            cv.delegate = inst;
            [host addSubview:cv];
            @try {
                [cv layoutIfNeeded];
                if (fl.lastResolvedItemSize.width == 0.0 && fl.lastResolvedItemSize.height == 30.0) clampedCount++;
            } @catch (NSException *e) {
                unhookedThrows++;
            }
        }
        Check(clampedCount == kMSBDInputFlowItemSlotMax && unhookedThrows == (20 - kMSBDInputFlowItemSlotMax),
              [NSString stringWithFormat:@"slot pool cap: %d classes clamped, %d overflow classes degraded cleanly without memory corruption",
               clampedCount, unhookedThrows]);
    }
    printf("test-inputflowguard objc units: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}

#else

static BOOL gTestInSpringBoard = NO;
static BOOL gTestFlagOff = NO;
static BOOL MABInSpringBoard(void) { return gTestInSpringBoard; }
#define MSTestFlag(path) (gTestFlagOff && strcmp((path), "/tmp/macappbridge-inputflowguard-off") == 0)
#define UIView FakeView
#include GUARD_INC
#undef UIView

static BOOL LayoutThrows(FakeCollectionView *cv) {
    @try {
        [cv layoutIfNeeded];
        return NO;
    } @catch (NSException *e) {
        return [e.name isEqualToString:NSInternalInconsistencyException];
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
        BOOL noguard = argc > 1 && strcmp(argv[1], "noguard") == 0;
        BOOL springboard = argc > 1 && strcmp(argv[1], "springboard") == 0;

        // Register stand-in runtime names so AppBridge.x's objc_getClass("UICollectionViewFlowLayout") / objc_getClass("UIInputSetHostView")
        // find FakeFlowLayout / FakeInputSetHostView when we create subclasses with those exact runtime names.
        Class rtFlow = objc_allocateClassPair([FakeFlowLayout class], "UICollectionViewFlowLayout", 0);
        objc_registerClassPair(rtFlow);
        Class rtHost = objc_allocateClassPair([FakeInputSetHostView class], "UIInputSetHostView", 0);
        objc_registerClassPair(rtHost);

        if (springboard) gTestInSpringBoard = YES;
        if (!noguard) MABInstallInputFlowGuard();

        FakeView *host = [rtHost new];
        FakeView *intermediate = [FakeView new];
        [host addSubview:intermediate];

        if (noguard || springboard) {
            SubtractiveToolbarDelegate *del = [SubtractiveToolbarDelegate new];
            FakeFlowLayout *fl = [rtFlow new];
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 0, 55) layout:fl];
            cv.delegate = del;
            [intermediate addSubview:cv];
            BOOL threw = LayoutThrows(cv);
            Check(threw, noguard
                  ? @"noguard control: compact 0-width Stage Manager input host crashes with NSInternalInconsistencyException"
                  : @"SpringBoard process: MABInstallInputFlowGuard does not install app-side hook in SpringBoard");
            printf("test-inputflowguard (%s): %d checks, %d failed\n", noguard ? "noguard" : "springboard", checks, fails);
            return fails ? 1 : 0;
        }

        // S1: Compact 0-width Stage Manager input host ({0, 55}, _UIKeyboardUIPositionInWindowedAppBounds) with subtractive delegate -> (-80)/5 = -16 -> clamped to 0, NO crash
        {
            SubtractiveToolbarDelegate *del = [SubtractiveToolbarDelegate new];
            FakeFlowLayout *fl = [rtFlow new];
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 0, 55) layout:fl];
            cv.delegate = del;
            [intermediate addSubview:cv];
            BOOL threw = LayoutThrows(cv);
            Check(!threw && fl.lastResolvedItemSize.width == 0.0 && fl.lastResolvedItemSize.height == 38.0,
                  @"S1 compact 0-width input host: negative delegate width (-16) clamped to {0, 38}, 0 exceptions");

            // Once the keyboard / assistant view expands to 580 pt, positive delegate widths pass through untouched: (580 - 80)/5 = 100
            cv.bounds = CGRectMake(0, 0, 580, 55);
            threw = LayoutThrows(cv);
            Check(!threw && fl.lastResolvedItemSize.width == 100.0 && fl.lastResolvedItemSize.height == 38.0,
                  @"S1b expanded 580-pt input host: valid positive delegate size {100, 38} passes through unchanged");
        }

        // S2: 0-column division producing NaN (0.0 / 0.0) and negative height inside UIInputSetHostView -> clamped to {0, 0}
        {
            SubtractiveToolbarDelegate *del = [SubtractiveToolbarDelegate new];
            del.fixedMargins = 0.0;
            del.columns = 0;   // 0.0 / 0.0 = NaN
            del.fixedHeight = -12.0;
            FakeFlowLayout *fl = [rtFlow new];
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 0, 55) layout:fl];
            cv.delegate = del;
            [intermediate addSubview:cv];
            BOOL threw = LayoutThrows(cv);
            Check(!threw && fl.lastResolvedItemSize.width == 0.0 && fl.lastResolvedItemSize.height == 0.0,
                  @"S2 NaN width and negative height inside input host: clamped to {0, 0}, 0 exceptions");
        }

        // S3: Inherited delegate method + [super] overriding delegate method inside UIInputSetHostView (no recursion, both clamped)
        {
            InheritedToolbarDelegate *inh = [InheritedToolbarDelegate new];
            FakeFlowLayout *fl1 = [rtFlow new];
            FakeCollectionView *cv1 = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 20, 55) layout:fl1];
            cv1.delegate = inh;
            [intermediate addSubview:cv1];
            Check(!LayoutThrows(cv1) && fl1.lastResolvedItemSize.width == 0.0 && fl1.lastResolvedItemSize.height == 38.0,
                  @"S3a inherited delegate method inside input host: clamped cleanly");

            SuperCallingToolbarDelegate *sup = [SuperCallingToolbarDelegate new];
            FakeFlowLayout *fl2 = [rtFlow new];
            FakeCollectionView *cv2 = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 20, 55) layout:fl2];
            cv2.delegate = sup;
            [intermediate addSubview:cv2];
            Check(!LayoutThrows(cv2) && fl2.lastResolvedItemSize.width == 0.0 && fl2.lastResolvedItemSize.height == 38.0,
                  @"S3b subclass calling [super sizeForItemAtIndexPath:] inside input host: no recursion, clamped cleanly");

            cv2.bounds = CGRectMake(0, 0, 200, 55);   // super = (200-80)/5 = 24, child = 24 - 4 = 20
            Check(!LayoutThrows(cv2) && fl2.lastResolvedItemSize.width == 20.0 && fl2.lastResolvedItemSize.height == 38.0,
                  @"S3c subclass calling [super] at 200 pt width: exact {20, 38} preserved");
            Check(gMSBDItemSlotCount == 2,
                  @"S3d inherited delegate reuses defining superclass slot (2 slots total, no duplicate superclass hook)");
        }

        // S4: Direct layout properties (itemSize, headerReferenceSize, footerReferenceSize) negative/NaN inside UIInputSetHostView, and no extra setItemSize: when valid
        {
            FakeFlowLayout *fl = [rtFlow new];
            fl.itemSize = CGSizeMake(-25.0, NAN);
            fl.headerReferenceSize = CGSizeMake(-5.0, 20.0);
            fl.footerReferenceSize = CGSizeMake(10.0, -3.0);
            fl.estimatedItemSize = CGSizeMake(DBL_MAX, DBL_MAX);   // sentinel must remain untouched
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 0, 55) layout:fl];
            [intermediate addSubview:cv];
            int beforeSets = fl.setItemSizeCalls;
            BOOL threw = LayoutThrows(cv);
            Check(!threw && fl.lastResolvedItemSize.width == 0.0 && fl.lastResolvedItemSize.height == 0.0
                  && fl.lastResolvedHeaderSize.width == 0.0 && fl.lastResolvedHeaderSize.height == 20.0
                  && fl.lastResolvedFooterSize.width == 10.0 && fl.lastResolvedFooterSize.height == 0.0
                  && fl.estimatedItemSize.width == DBL_MAX && fl.estimatedItemSize.height == DBL_MAX,
                  @"S4 direct layout properties clamped inside input host while estimatedItemSize DBL_MAX sentinel stays untouched");
            Check(fl.setItemSizeCalls == beforeSets + 1,
                  @"S4b setItemSize: called once when clamping negative/NaN itemSize");

            // Second layout pass when itemSize is already valid {44, 44}: setItemSize: must NOT be called
            fl.itemSize = CGSizeMake(44.0, 44.0);
            beforeSets = fl.setItemSizeCalls;
            Check(!LayoutThrows(cv) && fl.setItemSizeCalls == beforeSets && fl.lastResolvedItemSize.width == 44.0,
                  @"S4c valid itemSize {44, 44} triggers 0 extra setItemSize: invalidations");
        }

        // S5: Delegate header/footer reference size methods returning negative/NaN inside UIInputSetHostView
        {
            SubtractiveToolbarDelegate *del = [SubtractiveToolbarDelegate new];
            del.headerSize = CGSizeMake(-10.0, 22.0);
            del.footerSize = CGSizeMake(15.0, NAN);
            FakeFlowLayout *fl = [rtFlow new];
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 400, 55) layout:fl];
            cv.delegate = del;
            [intermediate addSubview:cv];
            Check(!LayoutThrows(cv)
                  && fl.lastResolvedHeaderSize.width == 0.0 && fl.lastResolvedHeaderSize.height == 22.0
                  && fl.lastResolvedFooterSize.width == 15.0 && fl.lastResolvedFooterSize.height == 0.0,
                  @"S5 delegate referenceSizeForHeader/Footer clamped inside input host");
        }

        // S6: Normal app UICollectionView OUTSIDE UIInputSetHostView (even using the exact same hooked SubtractiveToolbarDelegate class!) is NEVER touched
        {
            FakeView *normalWindow = [FakeView new];
            SubtractiveToolbarDelegate *del = [SubtractiveToolbarDelegate new];
            FakeFlowLayout *fl = [rtFlow new];
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 0, 400) layout:fl];
            cv.delegate = del;
            [normalWindow addSubview:cv];
            Check(LayoutThrows(cv),
                  @"S6a normal app collection view outside UIInputSetHostView (delegate negative size): untouched, UIKit assertion still fires");

            FakeFlowLayout *flProp = [rtFlow new];
            flProp.itemSize = CGSizeMake(-10.0, 40.0);
            FakeCollectionView *cvProp = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 320, 400) layout:flProp];
            [normalWindow addSubview:cvProp];
            Check(LayoutThrows(cvProp),
                  @"S6b normal app collection view outside UIInputSetHostView (negative itemSize): untouched, UIKit assertion still fires");
        }

        // S7: Debug kill switch (/tmp/macappbridge-inputflowguard-off) turns clamping off immediately
        {
            gTestFlagOff = YES;
            SubtractiveToolbarDelegate *del = [SubtractiveToolbarDelegate new];
            FakeFlowLayout *fl = [rtFlow new];
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 0, 55) layout:fl];
            cv.delegate = del;
            [intermediate addSubview:cv];
            Check(LayoutThrows(cv),
                  @"S7 debug test switch /tmp/macappbridge-inputflowguard-off disables clamping for A/B control");
            gTestFlagOff = NO;
            Check(!LayoutThrows(cv),
                  @"S7b removing debug test switch re-enables clamping immediately");
        }

        // S8: Off-main-thread layout call passes straight through untouched
        {
            SubtractiveToolbarDelegate *del = [SubtractiveToolbarDelegate new];
            FakeFlowLayout *fl = [rtFlow new];
            FakeCollectionView *cv = [[FakeCollectionView alloc] initWithFrame:CGRectMake(0, 0, 0, 55) layout:fl];
            cv.delegate = del;
            [intermediate addSubview:cv];
            __block BOOL bgThrew = NO;
            dispatch_semaphore_t sem = dispatch_semaphore_create(0);
            dispatch_async(dispatch_get_global_queue(0, 0), ^{
                bgThrew = LayoutThrows(cv);
                dispatch_semaphore_signal(sem);
            });
            dispatch_semaphore_wait(sem, DISPATCH_TIME_FOREVER);
            Check(bgThrew, @"S8 background thread call passes straight through without touching main-thread hook table");
        }
    }
    printf("test-inputflowguard scenarios: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
#endif
#endif
