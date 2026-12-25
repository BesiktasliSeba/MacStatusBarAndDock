// test-a5twopictures.m -- see test-a5twopictures.sh. The app's picture fills an Aerial 5 window while its corner is dragged, and every picture of
// it does: a window that came out of full screen or back after a respring holds two scene host views of the same app, one over the other. The real
// code, cut out of statusbar/MSBDLegacyEngines.x: DMStageInnerView, DMA5PictureView(s), DMA5FitPicture, DMA5PictureBegin / -End / -Fade. Stand-ins:
// a holder with one, two or three scene host views, each with the app's picture as a layer of the size the app drew last; its place in the holder
// is read through Core Animation's own conversion (it knows the sublayer transform), as the screen shows it.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
static void DMLog(NSString *s) {}
#define DMTestFlag(p) NO
#define DM_FEATURE_MARK(x) do {} while (0)
static BOOL DMStageMinimized(UIView *stage) { return NO; }
static NSString *DMStageBundle(UIView *stage) { return @"app"; }
static BOOL DMA5KeepPlaceholder(void) { return NO; }
static BOOL DMBoolIvar(id o, const char *n, BOOL *found) { *found = NO; return NO; }
@interface TScene : NSObject @property (nonatomic) CGRect frame; @property (nonatomic, readonly) id settings; @end   // (its scene has the size the app was last given)
@implementation TScene - (id)settings { return self; } @end
static TScene *gScene;
static id DMSceneForBundle(NSString *b) { return gScene; }
static SEL DMAerialSel(NSString *s) __attribute__((unused));
static SEL DMAerialSel(NSString *s) { return NSSelectorFromString(s); }
#if __x86_64__   // (a struct as an answer: another call there; the shipped code is arm64 only)
#define T_RECT_SEND objc_msgSend_stret
#else
#define T_RECT_SEND objc_msgSend
#endif
static NSHashTable<UIView *> *gA5PicStages;
#include "one.inc"
static BOOL DMAerial5GestureLive(UIView *stage) { return NO; }
static BOOL DMA5HolderClipped(UIView *in) { return NO; }
static void DMA5RoundBottom(CALayer *l) {}

@interface _TSceneLayerHostContainerView : UIView @end
@implementation _TSceneLayerHostContainerView @end
static int gFails, gChecks;
static void ok(BOOL yes, NSString *what) { gChecks++; if (!yes) gFails++; printf("%s  %s\n", yes ? "PASS" : "FAIL", what.UTF8String); }
static UIView *hang(UIView *in, CGSize drawn, CGFloat times) {   // one picture of the app: its host view (Aerial makes it five times the holder's size) and the layer with what the app drew
    _TSceneLayerHostContainerView *v = [[_TSceneLayerHostContainerView alloc] initWithFrame:CGRectMake(0, 0, drawn.width * times, drawn.height * times)];
    CALayer *l = [CALayer layer]; l.frame = CGRectMake(0, 0, drawn.width, drawn.height); [v.layer addSublayer:l]; [in addSubview:v]; return v;
}
static UIView *window(CGSize drawn, int pictures, CGFloat times, UIView **holder) {
    UIView *stage = [[UIView alloc] initWithFrame:CGRectMake(100, 100, drawn.width, drawn.height)], *in = [[UIView alloc] initWithFrame:stage.bounds];
    in.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; [stage addSubview:in];
    for (int i = 0; i < pictures; i++) hang(in, drawn, times);
    gScene = [TScene new]; gScene.frame = CGRectMake(0, 0, drawn.width, drawn.height);
    *holder = in; return stage;
}
static CGRect shown(UIView *v) { return [v.superview.layer convertRect:v.layer.sublayers.firstObject.bounds fromLayer:v.layer.sublayers.firstObject]; }
static BOOL near(CGRect a, CGRect b) { return fabs(a.origin.x - b.origin.x) < 0.01 && fabs(a.origin.y - b.origin.y) < 0.01 && fabs(a.size.width - b.size.width) < 0.01 && fabs(a.size.height - b.size.height) < 0.01; }
static void size(UIView *stage, CGFloat w, CGFloat h) { CGRect f = stage.frame; f.size = CGSizeMake(w, h); stage.frame = f; [stage layoutIfNeeded]; DMA5FitPicture(stage); }
static CGRect fill(CGSize p, CGSize h, BOOL left) { CGFloat s = MAX(h.width / p.width, h.height / p.height); return CGRectMake(left ? h.width - p.width * s : 0, 0, p.width * s, p.height * s); }
static void drag(int pictures, CGFloat times, CGSize from, CGSize to, BOOL left, const char *what) {
    UIView *in, *stage = window(from, pictures, times, &in); DMA5PictureBegin(stage, left);
    BOOL all = YES, first = YES; CGRect got = CGRectZero, want = CGRectZero;
    for (int i = 1; i <= 12; i++) {
        CGSize h = CGSizeMake(from.width + (to.width - from.width) * i / 12, from.height + (to.height - from.height) * i / 12); size(stage, h.width, h.height);
        for (UIView *v in in.subviews) if (!near(shown(v), fill(from, in.bounds.size, left))) { if (all) { got = shown(v); want = fill(from, in.bounds.size, left); } all = NO; if (v == in.subviews.firstObject) first = NO; }
    }
    ok(first, [NSString stringWithFormat:@"%s: the lower picture fills the window at every step", what]);
    ok(all, [NSString stringWithFormat:@"%s: so does every other picture of the app (never small on a big one, never cut off beside it)", what]);
    if (!all) printf("      shown %s, wanted %s\n", NSStringFromCGRect(got).UTF8String, NSStringFromCGRect(want).UTF8String);
    DMA5PictureEnd(stage); BOOL back = YES; for (UIView *v in in.subviews) if ([v isKindOfClass:[_TSceneLayerHostContainerView class]] && !CATransform3DIsIdentity(v.layer.sublayerTransform)) back = NO;
    ok(back, [NSString stringWithFormat:@"%s: after the lift each of them has its plain size again", what]);
}
int main(void) { @autoreleasepool {
    CGSize S = {360, 485}, B = {590, 785};
    drag(1, 1, S, B, NO, "T1 one picture, bigger"); drag(1, 1, B, S, NO, "T1 one picture, smaller");
    drag(2, 1, S, B, NO, "T2 two pictures, bigger"); drag(2, 1, B, S, NO, "T2 two pictures, smaller");
    drag(2, 5, S, B, NO, "T3 two pictures, their views five times as big (Aerial 5.1)"); drag(2, 5, B, S, YES, "T4 two pictures, the left corner");
    {   // T5: each view has its own transform before the drag: kept under ours, given back after it
        UIView *in, *stage = window(S, 2, 1, &in); CATransform3D a = CATransform3DMakeTranslation(3, 0, 0), b = CATransform3DMakeTranslation(0, 7, 0);
        in.subviews[0].layer.sublayerTransform = a; in.subviews[1].layer.sublayerTransform = b;
        DMA5PictureBegin(stage, NO); size(stage, 590, 785);
        ok(!CATransform3DEqualToTransform(in.subviews[0].layer.sublayerTransform, a) && !CATransform3DEqualToTransform(in.subviews[1].layer.sublayerTransform, b), @"T5 both are scaled over a transform of their own");
        DMA5PictureEnd(stage);
        ok(CATransform3DEqualToTransform(in.subviews[0].layer.sublayerTransform, a) && CATransform3DEqualToTransform(in.subviews[1].layer.sublayerTransform, b), @"T5 each gets its OWN transform back");
    }
    {   // T6: Aerial hangs another picture in while the corner moves
        UIView *in, *stage = window(S, 1, 1, &in); DMA5PictureBegin(stage, NO); size(stage, 400, 540); UIView *late = hang(in, S, 1); size(stage, 590, 785);
        ok(near(shown(late), fill(S, B, NO)), @"T6 a picture hung in during the drag fills the window from the next step on");
        DMA5PictureEnd(stage); ok(CATransform3DIsIdentity(late.layer.sublayerTransform), @"T6 and has its plain size after the lift");
    }
    {   // T7: something else set a transform since ours: left alone, on that view only
        UIView *in, *stage = window(S, 2, 1, &in); DMA5PictureBegin(stage, NO); size(stage, 590, 785); CATransform3D x = CATransform3DMakeScale(0.5, 0.5, 1); in.subviews[1].layer.sublayerTransform = x;
        DMA5PictureEnd(stage); ok(CATransform3DEqualToTransform(in.subviews[1].layer.sublayerTransform, x) && CATransform3DIsIdentity(in.subviews[0].layer.sublayerTransform), @"T7 a transform somebody else set since is left as it is, the other view gets its own back");
    }
    {   // T8: two drags one after the other
        UIView *in, *stage = window(S, 2, 1, &in); DMA5PictureBegin(stage, NO); size(stage, 590, 785); DMA5PictureEnd(stage); BOOL yes = YES;
        for (UIView *v in in.subviews) if ([v isKindOfClass:[_TSceneLayerHostContainerView class]]) v.layer.sublayers.firstObject.frame = CGRectMake(0, 0, 590, 785);   // (the app has laid itself out)
        gScene.frame = CGRectMake(0, 0, 590, 785); DMA5PictureBegin(stage, NO); size(stage, 360, 485); for (UIView *v in in.subviews) if ([v isKindOfClass:[_TSceneLayerHostContainerView class]] && !near(shown(v), fill(B, S, NO))) yes = NO;
        ok(yes, @"T8 a second drag starts from the new size, for both"); DMA5PictureEnd(stage);
        DMA5FitPicture(stage); for (UIView *v in in.subviews) if ([v isKindOfClass:[_TSceneLayerHostContainerView class]] && !CATransform3DIsIdentity(v.layer.sublayerTransform)) yes = NO;
        ok(yes, @"T8 nothing of ours is left on them");
    }
    printf("%d checks, %d failed\n", gChecks, gFails); return gFails ? 1 : 0;
} }
