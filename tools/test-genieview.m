// test-genieview.m -- Mac test (Mac Catalyst: UIKit on the Mac) of the Genie's drawing, statusbar/MSBDGenie.m itself (included below): when it goes and when
// it says NO without touching anything, what is put on the window's layer, that the caller is told exactly once, a flight turned round on its way, two at
// a time, the display's Dock side in a turned window, and the way back to the Scale Effect where pictures come too late. Run by test-genieview.sh.
#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
#import <objc/message.h>
static uint32_t gDrawn = 1000, gPerFlight = 40;   // (the render server's count, and how far it goes on during one flight)
static uint32_t TestPictures(void) { uint32_t n = gDrawn; gDrawn += gPerFlight; return n; }
#define MSBD_GENIE_PICTURES TestPictures
static BOOL gCalm;   // (Settings > Accessibility > Motion > Reduce Motion: the Mac's own must not decide here)
static BOOL TestCalm(void) { return gCalm; }
#define UIAccessibilityIsReduceMotionEnabled TestCalm
static char gAsked[64]; static int gCrashed;   // (the crash guard's list: which piece was asked for)
int MSBDCoreDeskCrashSkipped(const char *name) { snprintf(gAsked, sizeof gAsked, "%s", name); return gCrashed; }
#if DEBUG
void MSBDCoreLogWrite(NSString *line) { }
#endif
#include "../statusbar/MSBDGenie.m"

static int gFails, gChecks;
static void Check(BOOL ok, NSString *what) { gChecks++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static void Spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static CGPoint Drawn(id mesh, int i) {   // (where the mesh draws its point i, in the layer's unit square)
    SEL s = NSSelectorFromString(@"vertexAtIndex:"); GVertex v; NSUInteger n = (NSUInteger)i;
    NSInvocation *q = [NSInvocation invocationWithMethodSignature:[mesh methodSignatureForSelector:s]]; q.selector = s; [q setArgument:&n atIndex:2]; [q invokeWithTarget:mesh]; [q getReturnValue:&v];
    return CGPointMake(v.to.x, v.to.y);
}
#define P(r, c) ((r) * (kMSBDGenieCols + 1) + (c))
static UIWindow *gWin; static UIView *gDesk;
static UIView *Window(CGRect f) { UIView *v = [[UIView alloc] initWithFrame:f]; v.backgroundColor = [UIColor whiteColor]; [gDesk addSubview:v]; return v; }
// One moment of a flight, really drawn (CARenderer; no window of the Mac's): how much of what stands where in the picture. NO: no graphics here.
static BOOL Picture(CALayer *root, uint8_t *px, int W, int H) {
    static id<MTLDevice> dev; static id<MTLCommandQueue> q; if (!dev) { dev = MTLCreateSystemDefaultDevice(); q = [dev newCommandQueue]; } if (!q) return NO;
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:(NSUInteger)W height:(NSUInteger)H mipmapped:NO]; td.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead; td.storageMode = MTLStorageModeManaged;
    id<MTLTexture> t = [dev newTextureWithDescriptor:td]; CARenderer *r = [CARenderer rendererWithMTLTexture:t options:@{ kCARendererMetalCommandQueue: q }];
    r.layer = root; r.bounds = root.frame; [CATransaction flush];
    [r beginFrameAtTime:CACurrentMediaTime() timeStamp:NULL]; [r addUpdateRect:root.frame]; [r render]; [r endFrame];
    id<MTLCommandBuffer> cb = [q commandBuffer]; id<MTLBlitCommandEncoder> bl = [cb blitCommandEncoder]; [bl synchronizeResource:t]; [bl endEncoding]; dispatch_semaphore_t drawn = dispatch_semaphore_create(0);
    [cb addCompletedHandler:^(id<MTLCommandBuffer> b) { dispatch_semaphore_signal(drawn); }]; [cb commit];
    if (dispatch_semaphore_wait(drawn, dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC))) { printf("      (no picture from the graphics chip in 15 s)\n"); return NO; }   // (seen once: it never came)
    [t getBytes:px bytesPerRow:(NSUInteger)W * 4 fromRegion:MTLRegionMake2D(0, 0, (NSUInteger)W, (NSUInteger)H) mipmapLevel:0]; r.layer = nil; return YES;
}
static CAKeyframeAnimation *Bend(UIView *w) { return (CAKeyframeAnimation *)[w.layer animationForKey:kBend]; }

int main(int argc, char **argv) { @autoreleasepool {
    gCrashed = argc > 1 && !strcmp(argv[1], "crashed");
    setvbuf(stdout, NULL, _IOLBF, 0);   // (a stall shows after which check)
    gWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)]; gDesk = [[UIView alloc] initWithFrame:gWin.bounds]; [gWin addSubview:gDesk]; gWin.hidden = NO;
    CGRect icon = CGRectMake(560, 762, 52, 52), at = CGRectMake(200, 60, 620, 440);
    __block int told = 0, yes = 0; void (^done)(BOOL) = ^(BOOL f) { told++; yes += f; };
    UIView *w = Window(at);
    if (gCrashed) {
        Check(!MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done) && !MSBDGenieOut(w, icon, MSBDDockBottom, gDesk, done) && !Bend(w) && !told && !MSBDGenieReady() && !strcmp(gAsked, "genieMinimize"), @"off after a crash in it: NO, the window untouched, nobody told");
        fflush(stdout); _exit(gFails ? 1 : 0);
    }
    Check(MSBDGenieReady() && !strcmp(gAsked, "genieMinimize"), @"nothing to choose: it goes for everybody, unless the crash guard has it on its list");
    Check(!MSBDGenieIn(w, CGRectNull, MSBDDockBottom, gDesk, done) && !MSBDGenieIn(w, CGRectMake(900, 20, 52, 52), MSBDDockBottom, gDesk, done) && !Bend(w) && !told, @"no Dock, or a place beside the window: NO");
    w.transform = CGAffineTransformMakeScale(0.5, 0.5); Check(!MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done) && !Bend(w), @"the Scale Effect has the window already: NO, it goes on"); w.transform = CGAffineTransformIdentity;

    gCalm = YES; Check(!MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done) && !Bend(w) && !MSBDGenieReady(), @"Reduce Motion: NO"); gCalm = NO;

    // in
    Check(MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done), @"in: YES");
    CAKeyframeAnimation *b = Bend(w), *f = (CAKeyframeAnimation *)[w.layer animationForKey:kFade]; id last = b.values.lastObject, first = b.values.firstObject;
    Check(b.values.count >= 25 && b.values.count == b.keyTimes.count && f.values.count == b.values.count && [f.values.lastObject doubleValue] == 0.0 && [f.values.firstObject doubleValue] == 1.0, [NSString stringWithFormat:@"in: %lu pictures of the way, solid to gone", (unsigned long)b.values.count]);
    CGPoint p = Drawn(last, P(1, 1)), q = Drawn(last, P(kMSBDGenieRows - 1, kMSBDGenieCols - 1));
    CGRect end = CGRectMake(at.origin.x + p.x * at.size.width, at.origin.y + p.y * at.size.height, (q.x - p.x) * at.size.width, (q.y - p.y) * at.size.height);
    Check(CGRectContainsRect(CGRectInset(icon, -1.5, -14), end) && fabs(CGRectGetMidX(end) - CGRectGetMidX(icon)) < 0.5, [NSString stringWithFormat:@"in: it ends in its icon (%@)", NSStringFromCGRect(end)]);
    p = Drawn(first, P(1, 1)); q = Drawn(first, P(kMSBDGenieRows - 1, kMSBDGenieCols - 1));
    Check(fabs(p.x) < 1e-6 && fabs(p.y) < 1e-6 && fabs(q.x - 1) < 1e-6 && fabs(q.y - 1) < 1e-6, @"in: it starts flat, where the window stands");
    Check(CGRectEqualToRect(w.frame, at) && w.alpha == 1.0 && CGAffineTransformIsIdentity(w.transform) && !w.hidden, @"in: the window's own frame, opacity and transform stay as they are");
    Check(MSBDGenieFlies(w) && !told, @"in: on its way, nobody told yet");
    Spin(1.2); Check(told == 1 && yes == 1 && !Bend(w) && ![w.layer animationForKey:kFade] && !MSBDGenieFlies(w), [NSString stringWithFormat:@"in: told once, YES, and the mesh is gone (%d, %d)", told, yes]);

    // out, and the last picture is the window as it stands
    told = yes = 0; Check(MSBDGenieOut(w, icon, MSBDDockBottom, gDesk, done), @"out: YES"); b = Bend(w); last = b.values.lastObject;
    double off = 0; for (int r = 0; r <= kMSBDGenieRows; r++) for (int c = 0; c <= kMSBDGenieCols; c++) { CGPoint d = Drawn(last, P(r, c)), s = Drawn(first, P(r, c)); off = MAX(off, MAX(fabs(d.x - s.x), fabs(d.y - s.y))); }
    Check(off < 1e-9, @"out: it ends flat to the point: nothing moves when the mesh goes"); Spin(1.3); Check(told == 1 && yes == 1 && !Bend(w), @"out: told once, YES");

    // turned round on its way
    __block int inNo = 0, inYes = 0, outYes = 0; told = yes = 0;
    MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, ^(BOOL ok) { if (ok) inYes++; else inNo++; }); Spin(0.22);
    MSBDGenieRun *run = GRunOf(w); double t = GSince(run); MSBDGenieBeads before = MSBDGenieBeadsAt(&run->flight, t);
    Check(MSBDGenieOut(w, icon, MSBDDockBottom, gDesk, ^(BOOL ok) { outYes += ok; }) && inNo == 1 && inYes == 0, @"turned round: the first caller is told NO at once (it does not hide the window)");
    run = GRunOf(w); double jump = 0; for (int r = 0; r <= kMSBDGenieRows; r++) jump = MAX(jump, fabs(run->flight.from.x[r] - before.x[r]));
    Check(jump < 0.06 && before.x[kMSBDGenieRows] > 0.02, [NSString stringWithFormat:@"turned round: from where it was (%.2f s in, %.3f off)", t, jump]);
    Spin(1.4); Check(outYes == 1 && inYes == 0 && inNo == 1 && !Bend(w) && !MSBDGenieFlies(w), @"turned round: it is back, each caller told once");
    // asked twice
    inYes = inNo = 0; MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, ^(BOOL ok) { if (ok) inYes++; else inNo++; }); Spin(0.1); told = yes = 0;
    Check(MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done) && inNo == 1, @"asked for twice: it goes on, the first caller told NO"); Spin(1.2); Check(told == 1 && yes == 1 && inYes == 0, @"asked for twice: the second is told at the end");

    // two at a time, a burst, cut short, taken away
    UIView *w2 = Window(CGRectOffset(at, 40, 40)), *w3 = Window(CGRectOffset(at, 80, 20)); told = yes = 0;
    Check(MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done) && MSBDGenieIn(w2, icon, MSBDDockBottom, gDesk, done) && !MSBDGenieIn(w3, icon, MSBDDockBottom, gDesk, done), @"two at a time, the third goes the quicker way");
    MSBDGenieCut(w); Check(told == 1 && yes == 1 && !Bend(w) && !MSBDGenieFlies(w), @"cut short: at its end at once"); [w2 removeFromSuperview]; Spin(1.3); Check(told == 2 && !MSBDGenieFlies(w2), @"its view taken away on the way: its caller is still told, once");
    MSBDGenieRest(YES); Check(!MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done) && !MSBDGenieReady(), @"many windows at once: the Scale Effect"); MSBDGenieRest(NO); Check(MSBDGenieReady(), @"after them: the Genie again");

    // a window that clips itself, as MilkyWay4's, Zetsu's and an app's on the external display: whole on its way, its clip back afterwards
    UIView *cw = Window(at); cw.clipsToBounds = YES; cw.layer.cornerRadius = 12; cw.layer.borderWidth = 1; told = yes = 0;
    Check(MSBDGenieIn(cw, icon, MSBDDockBottom, gDesk, ^(BOOL ok) { told++; yes += ok; }) && !cw.clipsToBounds && GRunOf(cw)->funnel.clips && GRunOf(cw)->funnel.round == 12, @"it clips itself: not on its way");
    Check(MSBDGenieFlies(cw) && Bend(cw) && fabs(Drawn(Bend(cw).values.firstObject, P(0, 0)).y) < 1e-9 && fabs(Drawn(Bend(cw).values.firstObject, P(0, 0)).x - 12.0 / at.size.width) < 1e-6, @"it clips itself: nothing past its edges is drawn, its corners are cut");
    int smoothed = 0; for (id m in Bend(cw).values) if ([[m valueForKey:@"subdivisionSteps"] intValue] != 0) smoothed++; Check(!smoothed, @"no smoothing asked of the render server (four times the work for the same picture)");
    Spin(1.2); Check(told == 1 && yes == 1 && cw.clipsToBounds && !Bend(cw), @"it clips itself: put away, then it clips itself again");
    MSBDGenieOut(cw, icon, MSBDDockBottom, gDesk, done); Spin(0.1); MSBDGenieCut(cw); Check(cw.clipsToBounds && !Bend(cw), @"it clips itself: cut short, the clip is back");
    MSBDGenieIn(cw, icon, MSBDDockBottom, gDesk, nil); Spin(0.15); MSBDGenieOut(cw, icon, MSBDDockBottom, gDesk, nil); Check(!cw.clipsToBounds, @"it clips itself: turned round, still whole"); Spin(1.4); Check(cw.clipsToBounds && !Bend(cw), @"it clips itself: home, the clip is back");
    __block BOOL next = NO; MSBDGenieIn(cw, icon, MSBDDockBottom, gDesk, ^(BOOL ok) { MSBDGenieOut(cw, icon, MSBDDockBottom, gDesk, nil); next = GRunOf(cw) && GRunOf(cw)->funnel.clips; }); MSBDGenieCut(cw);
    Check(next && !cw.clipsToBounds && Bend(cw), @"it clips itself: the next flight, begun where the caller is told, is whole too"); MSBDGenieCut(cw); Check(cw.clipsToBounds && !Bend(cw), @"  ... and after that one the clip is back");
    cw.layer.maskedCorners = kCALayerMinXMinYCorner; MSBDGenieIn(cw, icon, MSBDDockBottom, gDesk, nil); Check(GRunOf(cw)->funnel.round == 0, @"it clips itself, not all four corners round: square on its way"); MSBDGenieCut(cw);
    MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, nil); Check(!GRunOf(w)->funnel.clips && !w.clipsToBounds, @"one that does not clip itself is left as it is"); MSBDGenieCut(w); Check(!w.clipsToBounds, @"  ... afterwards too"); [cw removeFromSuperview];
    {   // really drawn: a white window with a black hairline on blue, 0.2 s into the Dock
        enum { W = 1194, H = 834 }; uint8_t *px = calloc(W * H, 4); CALayer *root = [CALayer layer]; root.frame = CGRectMake(0, 0, W, H); root.geometryFlipped = YES; root.backgroundColor = [UIColor colorWithRed:0 green:0 blue:1 alpha:1].CGColor;
        CALayer *l = [CALayer layer]; l.frame = at; l.masksToBounds = YES; l.cornerRadius = 12; l.borderWidth = 1; l.borderColor = UIColor.blackColor.CGColor; CALayer *in = [CALayer layer]; in.frame = CGRectMake(0, 0, 900, 900); in.backgroundColor = UIColor.whiteColor.CGColor; [l addSublayer:in]; [root addSublayer:l];
        MSBDGenie g; MSBDGenieMake(at.size, CGRectOffset(icon, -at.origin.x, -at.origin.y), MSBDGenieDown, &g); MSBDGenieClips(&g, 12); MSBDGenieFlight f = MSBDGenieFly(YES); MSBDGenieBeads m = MSBDGenieBeadsAt(&f, 0.2);
        CGPoint F[kMSBDGeniePoints], T[kMSBDGeniePoints]; MSBDGenieShape(&g, &m, F, T); double most = 0, area = 0; for (int r = 0; r <= kMSBDGenieRows; r++) { most = MAX(most, T[P(r, 0)].y); if (r) area += (T[P(r, 0)].y - T[P(r - 1, 0)].y) * (T[P(r, kMSBDGenieCols)].x - T[P(r, 0)].x + T[P(r - 1, kMSBDGenieCols)].x - T[P(r - 1, 0)].x) / 2; }
        l.masksToBounds = NO; [l setValue:GMesh(&g, &m) forKey:@"meshTransform"];
        if (!Picture(root, px, W, H)) printf("SKIP  really drawn: no graphics here\n");
        else {
            long white = 0, dark = 0, low = 0; for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { uint8_t *c = px + 4 * (y * W + x); if (c[1] > 200) white++; else if (c[0] < 120) dark++; if (c[1] > 200) low = MAX(low, y); }
            long high = H; for (int y = 0; y < H && high == H; y++) for (int x = 0; x < W; x++) if (px[4 * (y * W + x) + 1] > 200) { high = y; break; }
            double want = at.origin.y + most, reach = fabs(low - want) < fabs(H - high - want) ? low : H - high;   // (a renderer may hand the picture over upside down)
            Check(fabs(reach - want) < 4 && want > CGRectGetMaxY(at) + 60, [NSString stringWithFormat:@"really drawn: it reaches %.0f, as far as the bend says (%.0f), past the place where it stood (%.0f)", reach, want, CGRectGetMaxY(at)]);
            Check(fabs(white + dark - area) < 0.02 * area && dark < 0.03 * area, [NSString stringWithFormat:@"really drawn: all of it and nothing beside it (%ld white, %ld hairline, %.0f expected)", white, dark, area]);
        }
        free(px);
    }

    // the Dock's side in the window's own space
    Check(GWay(w, MSBDDockBottom, gDesk) == MSBDGenieDown && GWay(w, MSBDDockLeft, gDesk) == MSBDGenieLeft && GWay(w, MSBDDockRight, gDesk) == MSBDGenieRight, @"the Dock's side: down, left, right");
    UIView *turned = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 834, 1194)]; turned.center = CGPointMake(597, 417); turned.transform = CGAffineTransformMakeRotation(M_PI_2); [gDesk addSubview:turned];
    UIView *tw = [[UIView alloc] initWithFrame:CGRectMake(200, 200, 400, 600)]; [turned addSubview:tw];
    Check(GWay(tw, MSBDDockBottom, gDesk) == MSBDGenieRight && GWay(tw, MSBDDockLeft, gDesk) == MSBDGenieDown && GWay(tw, MSBDDockRight, gDesk) == MSBDGenieUp, @"a window whose space lies turned: the same Dock, its own way");

    // too few pictures: once is no reason, twice is
    Check(gPace.late == 0 && gPace.rest == 0, @"on time so far"); gPerFlight = 12; told = yes = 0;
    // a tweak that halves the length of every animation, as Speedster does: 12 pictures are 60 a second then, and a turn begins where the window really is
    Method set = class_getInstanceMethod([CAAnimation class], @selector(setDuration:)); __block IMP was = NULL;
    was = method_setImplementation(set, imp_implementationWithBlock(^(CAAnimation *a, CFTimeInterval d) { ((void (*)(id, SEL, CFTimeInterval))was)(a, @selector(setDuration:), d / 2.0); }));
    int lateWas = gPace.late; BOOL quick = MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done); double plays = GRunOf(w)->plays, lasts = GRunOf(w)->lasts; Spin(1.2);
    Check(quick && fabs(plays * 2.0 - lasts) < 1e-6 && gPace.late == lateWas && !gPace.rest, @"animations sped up by a tweak: 12 pictures in half the time are not late");
    MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, nil); Spin(0.12); MSBDGenieRun *half = GRunOf(w); double real = CACurrentMediaTime() - half->began, at2 = half ? GSince(half) : 0.0;
    Check(at2 > real * 1.4 && at2 < real * 2.05, @"  ... and a turn begins twice as far on"); MSBDGenieCut(w); method_setImplementation(set, was); told = yes = 0;
    BOOL one = MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done); Spin(1.2); int late1 = gPace.late; BOOL two = MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done); Spin(1.2);
    Check(one && two && late1 == 1 && gPace.rest > 0 && told == 2, [NSString stringWithFormat:@"12 pictures in a flight: counted once, twice (%d, a rest of %.0f s)", late1, gPace.rest]);
    Check(!MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done) && !Bend(w) && !MSBDGenieReady(), @"after two late flights: the Scale Effect");
    gPace.until = CACurrentMediaTime(); gPerFlight = 40; BOOL again = MSBDGenieIn(w, icon, MSBDDockBottom, gDesk, done); Spin(1.2); Check(again && !gPace.rest && MSBDGenieReady(), @"its rest is over: tried again, on time, and it stays");
    // cut short by somebody else (an engine or a second show takes the window's animations away): Core Animation tells it as an end like any other
    gPerFlight = 3; told = yes = 0; double spent = 0;
    for (int i = 0; i < 2; i++) { double t0 = CACurrentMediaTime(); MSBDGenieOut(w, icon, MSBDDockBottom, gDesk, done); Spin(0.05); [w.layer removeAllAnimations]; while (GRunOf(w) && CACurrentMediaTime() - t0 < 2.0) Spin(0.02); spent = MAX(spent, CACurrentMediaTime() - t0); }
    Check(told == 2 && spent < 0.4 && gPace.late == 0 && !gPace.rest && MSBDGenieReady(), [NSString stringWithFormat:@"two flights cut short (over after %.2f s): not taken for a slow iPad", spent]);
    // counted on the iPad's own screen only; the window of a window server's own (Zetsu's) says which by itself
    Check(GOnTheIPad(w) && GOnTheIPad(gWin) && GOnTheIPad([UIView new]), @"on the iPad's own screen: its pictures are counted");
    printf("%d checks, %d failed\n", gChecks, gFails);
    fflush(stdout); _exit(gFails ? 1 : 0);   // (not through exit(): the frameworks' own clean-up stalled there twice)
} }
