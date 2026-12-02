// AboutClassic.h -- Classic OS X Yosemite - macOS Monterey 5-tab "About This iPad" window (1.8.9.2)
// plus smooth top-bar dragging for both Modern and Classic About windows.
// Included in StatusBar.x right after AboutWindow.h.

#import <UIKit/UIKit.h>
#include "../common/AboutClassicRule.h"
#include "../common/SmoothDrag.h"
#include "../common/MemoryMonitorModel.h"
#include "../common/CrashExplain.h"
#include "../common/DriveIconDraw.h"

static BOOL gAboutStyleClassic = NO;
static void DMDispSettingsOpenIPad(NSString *display);

static UIColor *DMAboutClassicCol(MSBDClassicRGBA light, MSBDClassicRGBA dark) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) {
        MSBDClassicRGBA c = t.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light;
        return [UIColor colorWithRed:c.r green:c.g blue:c.b alpha:c.a];
    }];
}
#define DMAboutCCol(field) DMAboutClassicCol(kMSBDClassicLight.field, kMSBDClassicDark.field)

// ---- Smooth Drag Handle for Modern & Classic About Windows ----
@interface DMAboutSmoothDragTarget : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *win;
@property (nonatomic, weak) UIView *boundsHost;
@end

@implementation DMAboutSmoothDragTarget {
    MSBDSmoothDrag _smooth;
    CGPoint _startOrigin;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldReceiveTouch:(UITouch *)touch {
    UIView *hit = [gr.view hitTest:[touch locationInView:gr.view] withEvent:nil];
    while (hit && hit != gr.view) {
        if ([hit isKindOfClass:[UIControl class]]) return NO;
        hit = hit.superview;
    }
    UIView *host = self.boundsHost;
    if (host) {
        CGPoint p = [touch locationInView:host];
        MSBDSmoothDragNoteDown(&_smooth, (uintptr_t)(__bridge void *)touch, touch.timestamp, p.x, p.y);
    }
    return YES;
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    UIView *win = self.win, *host = self.boundsHost;
    if (!win || !host) return;
    CGPoint loc = [pan locationInView:host];
    CGPoint raw = [pan translationInView:host];
    UIGestureRecognizerState st = pan.state;
    if (st == UIGestureRecognizerStateBegan) {
        _startOrigin = win.frame.origin;
        MSBDSmoothDragBegin(&_smooth, 0, CACurrentMediaTime(), loc.x, loc.y, (int)pan.numberOfTouches);
    }
    bool ended = (st == UIGestureRecognizerStateEnded || st == UIGestureRecognizerStateCancelled || st == UIGestureRecognizerStateFailed);
    double dx = raw.x, dy = raw.y;
    MSBDSmoothDragStep(&_smooth, pan.numberOfTouches == 1, loc.x, loc.y, raw.x, raw.y, ended, &dx, &dy);
    CGFloat minX = 8.0, maxX = MAX(8.0, host.bounds.size.width - win.bounds.size.width - 8.0);
    CGFloat minY = 28.0, maxY = MAX(28.0, host.bounds.size.height - win.bounds.size.height - 8.0);
    CGFloat nx = MIN(maxX, MAX(minX, round(_startOrigin.x + dx)));
    CGFloat ny = MIN(maxY, MAX(minY, round(_startOrigin.y + dy)));
    win.frame = CGRectMake(nx, ny, win.bounds.size.width, win.bounds.size.height);
    if (ended) MSBDSmoothDragReset(&_smooth);
}
@end

static const void *kAboutDragTargetKey = &kAboutDragTargetKey;
static void DMAboutAttachSmoothDrag(UIView *win, UIView *handle, UIView *boundsHost) {
    if (!win || !handle || !boundsHost) return;
    DMAboutSmoothDragTarget *dt = [DMAboutSmoothDragTarget new];
    dt.win = win;
    dt.boundsHost = boundsHost;
    objc_setAssociatedObject(handle, kAboutDragTargetKey, dt, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:dt action:@selector(handlePan:)];
    pan.delegate = dt;
    [handle addGestureRecognizer:pan];
}

// ---- Procedural Monterey-Style Circular OS Emblem & Silver Internal Drive Icon ----
static UIImage *DMAboutClassicEmblem(int major, CGFloat diameter) {
    const CGFloat pad = 8.0;
    CGSize total = CGSizeMake(diameter + pad * 2.0, diameter + pad * 2.0);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:total format:fmt];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGRect disc = CGRectMake(pad, pad, diameter, diameter);

        // Outer soft Monterey disc shadow + white rim
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 3.0), 6.0, [UIColor colorWithWhite:0.0 alpha:0.26].CGColor);
        [[UIColor whiteColor] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:disc] fill];
        CGContextRestoreGState(c);

        CGRect inner = CGRectInset(disc, 3.5, 3.5);
        CGContextSaveGState(c);
        [[UIBezierPath bezierPathWithOvalInRect:inner] addClip];

        CGFloat baseCols[8];
        CGFloat wave1[4], wave2[4];
        if (major <= 15) {
            // iPadOS 15: Deep indigo -> sky blue + violet/magenta aura
            double b[8] = {0.13, 0.16, 0.48, 1.0,  0.24, 0.62, 0.94, 1.0};
            for (int i = 0; i < 8; i++) baseCols[i] = b[i];
            wave1[0] = 0.58; wave1[1] = 0.28; wave1[2] = 0.88; wave1[3] = 0.72;
            wave2[0] = 0.96; wave2[1] = 0.45; wave2[2] = 0.68; wave2[3] = 0.58;
        } else if (major == 16) {
            // iPadOS 16: Deep teal -> ocean blue + warm amber/gold wave
            double b[8] = {0.06, 0.34, 0.54, 1.0,  0.16, 0.68, 0.78, 1.0};
            for (int i = 0; i < 8; i++) baseCols[i] = b[i];
            wave1[0] = 0.96; wave1[1] = 0.64; wave1[2] = 0.20; wave1[3] = 0.82;
            wave2[0] = 0.12; wave2[1] = 0.48; wave2[2] = 0.86; wave2[3] = 0.65;
        } else if (major == 17) {
            // iPadOS 17: Cobalt ->azure + coral/crimson bloom
            double b[8] = {0.10, 0.18, 0.56, 1.0,  0.18, 0.56, 0.92, 1.0};
            for (int i = 0; i < 8; i++) baseCols[i] = b[i];
            wave1[0] = 0.95; wave1[1] = 0.34; wave1[2] = 0.42; wave1[3] = 0.80;
            wave2[0] = 0.98; wave2[1] = 0.68; wave2[2] = 0.32; wave2[3] = 0.62;
        } else {
            // iPadOS 18+: Midnight indigo -> cyan + violet/teal curve
            double b[8] = {0.08, 0.10, 0.32, 1.0,  0.10, 0.68, 0.84, 1.0};
            for (int i = 0; i < 8; i++) baseCols[i] = b[i];
            wave1[0] = 0.46; wave1[1] = 0.22; wave1[2] = 0.88; wave1[3] = 0.78;
            wave2[0] = 0.12; wave2[1] = 0.85; wave2[2] = 0.74; wave2[3] = 0.56;
        }

        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGGradientRef g = CGGradientCreateWithColorComponents(cs, baseCols, NULL, 2);
        CGContextDrawLinearGradient(c, g, CGPointMake(CGRectGetMinX(inner), CGRectGetMinY(inner)),
                                    CGPointMake(CGRectGetMaxX(inner), CGRectGetMaxY(inner)), 0);
        CGGradientRelease(g);
        CGColorSpaceRelease(cs);

        // Layered Monterey-style sculpted vector curves
        UIBezierPath *p1 = [UIBezierPath bezierPath];
        CGFloat x0 = CGRectGetMinX(inner), y0 = CGRectGetMinY(inner), w = inner.size.width, h = inner.size.height;
        [p1 moveToPoint:CGPointMake(x0, y0 + h * 0.62)];
        [p1 addCurveToPoint:CGPointMake(x0 + w, y0 + h * 0.36)
              controlPoint1:CGPointMake(x0 + w * 0.32, y0 + h * 0.28)
              controlPoint2:CGPointMake(x0 + w * 0.68, y0 + h * 0.76)];
        [p1 addLineToPoint:CGPointMake(x0 + w, y0 + h)];
        [p1 addLineToPoint:CGPointMake(x0, y0 + h)];
        [p1 closePath];
        [[UIColor colorWithRed:wave1[0] green:wave1[1] blue:wave1[2] alpha:wave1[3]] setFill];
        [p1 fill];

        UIBezierPath *p2 = [UIBezierPath bezierPath];
        [p2 moveToPoint:CGPointMake(x0, y0 + h * 0.78)];
        [p2 addCurveToPoint:CGPointMake(x0 + w, y0 + h * 0.56)
              controlPoint1:CGPointMake(x0 + w * 0.38, y0 + h * 0.52)
              controlPoint2:CGPointMake(x0 + w * 0.72, y0 + h * 0.88)];
        [p2 addLineToPoint:CGPointMake(x0 + w, y0 + h)];
        [p2 addLineToPoint:CGPointMake(x0, y0 + h)];
        [p2 closePath];
        [[UIColor colorWithRed:wave2[0] green:wave2[1] blue:wave2[2] alpha:wave2[3]] setFill];
        [p2 fill];

        CGContextRestoreGState(c);

        UIBezierPath *rim = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(disc, 0.5, 0.5)];
        rim.lineWidth = 0.5;
        [[UIColor colorWithWhite:0.0 alpha:0.15] setStroke];
        [rim stroke];
    }];
}

static UIImage *DMAboutClassicDriveIcon(CGFloat size) {
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(size, size) format:fmt];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        MSBDDriveIconDrawInternal(ctx.CGContext, size);
    }];
}

@interface DMAboutClassicButtonFace : UIView
@end
@implementation DMAboutClassicButtonFace
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    self.layer.borderColor = [DMAboutCCol(buttonBorder) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
}
@end

static UIButton *DMAboutClassicPushButton(NSString *title, CGRect frame, dispatch_block_t action) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = frame;
    DMAboutClassicButtonFace *face = [[DMAboutClassicButtonFace alloc] initWithFrame:CGRectMake(0, (frame.size.height - 22.0) / 2.0, frame.size.width, 22.0)];
    face.backgroundColor = DMAboutCCol(buttonFill);
    face.layer.cornerRadius = 5.0;
    face.layer.cornerCurve = kCACornerCurveContinuous;
    face.layer.borderWidth = 0.5;
    face.layer.borderColor = [DMAboutCCol(buttonBorder) resolvedColorWithTraitCollection:b.traitCollection].CGColor;
    face.layer.shadowColor = [UIColor blackColor].CGColor;
    face.layer.shadowOpacity = 0.06;
    face.layer.shadowRadius = 1.0;
    face.layer.shadowOffset = CGSizeMake(0, 0.5);
    face.userInteractionEnabled = NO;
    [b addSubview:face];

    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
    [b setTitleColor:DMAboutCCol(buttonText) forState:UIControlStateNormal];
    [b bringSubviewToFront:b.titleLabel];
    __weak UIView *wface = face;
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { wface.alpha = 0.6; }] forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { wface.alpha = 1.0; }] forControlEvents:UIControlEventTouchCancel | UIControlEventTouchDragExit | UIControlEventTouchUpInside];
    if (action) {
        [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { action(); }] forControlEvents:UIControlEventTouchUpInside];
    }
    return b;
}

// ---- Classic 5-Tab Window Controller View ----
@interface DMAboutClassicCardView : UIView
@property (nonatomic, strong) UISegmentedControl *tabs;
@property (nonatomic, strong) NSArray<UIView *> *pages;
@property (nonatomic, copy) NSArray<UIView *> *unlitDots;
@property (nonatomic, strong) UILabel *storageSummaryLbl;
@property (nonatomic, strong) UIView *storageTrackView;
@property (nonatomic, strong) UIView *storageUsedFill;
@property (nonatomic, strong) UILabel *memoryBreakdownLbl;
- (void)selectTabIndex:(NSInteger)idx;
- (void)refreshMemoryTab;
@end

@implementation DMAboutClassicCardView

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    self.layer.borderColor = [DMAboutCCol(edge) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    for (UIView *dot in self.unlitDots) {
        dot.layer.borderColor = [DMAboutCol(lightOffEdge) resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    }
}

- (BOOL)canBecomeFirstResponder { return YES; }

- (NSArray<UIKeyCommand *> *)keyCommands {
    NSMutableArray<UIKeyCommand *> *cmds = [NSMutableArray array];
    [cmds addObject:[UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(dm_closeKey)]];
    [cmds addObject:[UIKeyCommand keyCommandWithInput:@"w" modifierFlags:UIKeyModifierCommand action:@selector(dm_closeKey)]];
    for (int i = 1; i <= 5; i++) {
        NSString *inp = [NSString stringWithFormat:@"%d", i];
        SEL sel = NSSelectorFromString([NSString stringWithFormat:@"dm_tab%d", i]);
        [cmds addObject:[UIKeyCommand keyCommandWithInput:inp modifierFlags:UIKeyModifierCommand action:sel]];
    }
    return cmds;
}

- (void)dm_closeKey { DMCloseOverlay(); }
- (void)dm_tab1 { [self selectTabIndex:0]; }
- (void)dm_tab2 { [self selectTabIndex:1]; }
- (void)dm_tab3 { [self selectTabIndex:2]; }
- (void)dm_tab4 { [self selectTabIndex:3]; }
- (void)dm_tab5 { [self selectTabIndex:4]; }

- (void)dm_tabChanged:(UISegmentedControl *)seg {
    [self selectTabIndex:seg.selectedSegmentIndex];
}

- (void)selectTabIndex:(NSInteger)idx {
    if (idx < 0 || idx >= (NSInteger)self.pages.count) return;
    self.tabs.selectedSegmentIndex = idx;
    for (NSUInteger i = 0; i < self.pages.count; i++) {
        self.pages[i].hidden = ((NSInteger)i != idx);
    }
    if (idx == 3) [self refreshMemoryTab];
}

- (void)refreshMemoryTab {
    if (!self.memoryBreakdownLbl) return;
    MSBDMemDetailed d;
    memset(&d, 0, sizeof(d));
    if (!MSBDMemDetailedNow(&d)) return;
    char bApp[40], bWired[40], bComp[40], bAvail[40];
    MSBDFormatBytes(d.appBytes, bApp, sizeof(bApp));
    MSBDFormatBytes(d.wired, bWired, sizeof(bWired));
    MSBDFormatBytes(d.compressed, bComp, sizeof(bComp));
    MSBDFormatBytes(d.available, bAvail, sizeof(bAvail));
    self.memoryBreakdownLbl.text = [NSString stringWithFormat:
        @"App Memory:   %s\n"
        @"Wired Memory: %s\n"
        @"Compressed:   %s\n"
        @"Available:    %s\n"
        @"Pressure:     %s",
        bApp, bWired, bComp, bAvail, MSBDMemPressureLabel(d.pressure)];
}
@end

static void DMShowClassicAboutWindow(UIView *host, UIImage *ipadPicture, NSString *modelTitle, NSString *modelSubtitle,
                                     NSArray<NSArray *> *groups, NSAttributedString *virtNote, dispatch_block_t moreInfo) {
    const MSBDClassicAboutMetrics *M = &kMSBDClassicAboutMac;
    UIControl *o = DMMakeOverlay(host, 0.0);
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];
    UITraitCollection *style = [UITraitCollection traitCollectionWithUserInterfaceStyle:o.overrideUserInterfaceStyle];

    // Flatten spec rows (filtering out "iPadOS" and "Storage" only where Monterey shows OS in header, while keeping Chip/Memory/Serial/HV/Jailbreak)
    NSString *osRaw = nil;
    NSMutableArray<NSArray *> *specRows = [NSMutableArray array];
    for (NSArray *g in groups) {
        for (NSArray *pair in g) {
            if (pair.count < 2) continue;
            if ([pair[0] isEqualToString:@"iPadOS"]) {
                osRaw = pair[1];
                continue;
            }
            [specRows addObject:pair];
        }
    }
    int majorVer = (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    char verBuf[32] = {0}, buildBuf[32] = {0};
    if (osRaw.length) {
        MSBDClassicParseOSVersion(osRaw.UTF8String, &majorVer, verBuf, sizeof(verBuf), buildBuf, sizeof(buildBuf));
    }
    NSString *verStr = verBuf[0] ? [NSString stringWithUTF8String:verBuf] : [[UIDevice currentDevice] systemVersion];
    NSString *bldStr = buildBuf[0] ? [NSString stringWithUTF8String:buildBuf] : nil;

    int noteLines = virtNote.length ? 2 : 0;
    MSBDClassicAboutPlan P = MSBDClassicAboutFit(M, o.bounds.size.width, o.bounds.size.height, (int)specRows.count, noteLines);
    const CGFloat W = P.winWidth, H = P.winHeight, TB = M->toolbarHeight;

    UIView *win = [[UIView alloc] initWithFrame:CGRectMake(round((o.bounds.size.width - W) / 2.0), round(MAX(30.0, (o.bounds.size.height - H) / 2.0)), W, H)];
    win.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    win.layer.shadowColor = [UIColor blackColor].CGColor;
    win.layer.shadowOpacity = 0.32;
    win.layer.shadowRadius = 24.0;
    win.layer.shadowOffset = CGSizeMake(0, 12.0);
    win.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:win.bounds cornerRadius:M->corner].CGPath;
    win.accessibilityViewIsModal = YES;

    DMAboutClassicCardView *card = [[DMAboutClassicCardView alloc] initWithFrame:win.bounds];
    card.backgroundColor = DMAboutCCol(body);
    card.layer.cornerRadius = M->corner;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    card.layer.borderWidth = 0.5;
    card.layer.borderColor = [DMAboutCCol(edge) resolvedColorWithTraitCollection:style].CGColor;
    [win addSubview:card];

    // Unified Monterey Top Toolbar Strip (38 pt) + Smooth Drag
    UIView *toolbar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, TB)];
    toolbar.backgroundColor = DMAboutCCol(toolbar);
    [card addSubview:toolbar];
    DMAboutAttachSmoothDrag(win, toolbar, o);

    UIView *divider = [[UIView alloc] initWithFrame:CGRectMake(0, TB - 0.5, W, 0.5)];
    divider.backgroundColor = DMAboutCCol(divider);
    [toolbar addSubview:divider];

    // Traffic Lights (Red active with hover x, Yellow/Green unlit)
    UIImageView *xGlyph = nil;
    NSMutableArray<UIView *> *unlit = [NSMutableArray arrayWithCapacity:2];
    for (int i = 0; i < 3; i++) {
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(M->lightFirstX + i * M->lightPitch - M->lightDiameter / 2.0,
                                                               M->lightY - M->lightDiameter / 2.0, M->lightDiameter, M->lightDiameter)];
        dot.layer.cornerRadius = M->lightDiameter / 2.0;
        dot.userInteractionEnabled = NO;
        dot.backgroundColor = i == 0 ? DMLightColor(0) : DMAboutCol(lightOff);
        dot.layer.borderWidth = 0.5;
        dot.layer.borderColor = (i == 0 ? [UIColor colorWithWhite:0.0 alpha:0.14] : [DMAboutCol(lightOffEdge) resolvedColorWithTraitCollection:style]).CGColor;
        if (i > 0) [unlit addObject:dot];
        if (i == 0) {
            xGlyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"xmark" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:7.5 weight:UIImageSymbolWeightHeavy]]];
            xGlyph.tintColor = [UIColor colorWithWhite:0.0 alpha:0.62];
            xGlyph.contentMode = UIViewContentModeCenter;
            xGlyph.frame = dot.bounds;
            xGlyph.hidden = YES;
            [dot addSubview:xGlyph];
        }
        [toolbar addSubview:dot];
    }
    card.unlitDots = unlit;
    UIButton *close = [UIButton buttonWithType:UIButtonTypeCustom];
    close.frame = CGRectMake(M->lightFirstX - 15.0, M->lightY - 15.0, 30.0, 30.0);
    close.accessibilityLabel = @"Close";
    __weak UIImageView *wx = xGlyph;
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { wx.hidden = NO; }] forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { wx.hidden = YES; }] forControlEvents:UIControlEventTouchCancel | UIControlEventTouchDragExit];
    [close addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];
    DMAboutHover *hover = [DMAboutHover new];
    hover.glyph = xGlyph;
    objc_setAssociatedObject(close, kAboutHoverKey, hover, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [close addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:hover action:@selector(hover:)]];
    [toolbar addSubview:close];

    // 5-Tab Segmented Bar
    UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[@"Overview", @"Displays", @"Storage", @"Memory", @"Support"]];
    tabs.frame = CGRectMake(P.segLeft, P.segTop, P.segWidth, M->segHeight);
    [tabs setTitleTextAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
    [tabs addTarget:card action:@selector(dm_tabChanged:) forControlEvents:UIControlEventValueChanged];
    [toolbar addSubview:tabs];
    card.tabs = tabs;

    CGRect pageFrame = CGRectMake(0, TB, W, H - TB);

    // ==== Page 0: Overview ====
    UIView *pOverview = [[UIView alloc] initWithFrame:pageFrame];
    CGFloat embDiam = MIN(M->emblemSize, P.leftColWidth - 36.0);
    UIImageView *emb = [[UIImageView alloc] initWithImage:DMAboutClassicEmblem(majorVer, embDiam)];
    emb.center = CGPointMake(P.leftColWidth * 0.52, (H - TB) * 0.46);
    [pOverview addSubview:emb];

    NSMutableAttributedString *osHeading = [[NSMutableAttributedString alloc] initWithString:@"iPadOS "
        attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:26.0 weight:UIFontWeightLight], NSForegroundColorAttributeName: DMAboutCCol(primaryText)}];
    [osHeading appendAttributedString:[[NSAttributedString alloc] initWithString:(verStr ?: @"")
        attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:26.0 weight:UIFontWeightSemibold], NSForegroundColorAttributeName: DMAboutCCol(primaryText)}]];
    UILabel *osLbl = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 18.0, P.rightColWidth, 32.0)];
    osLbl.attributedText = osHeading;
    [pOverview addSubview:osLbl];

    UILabel *verSub = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 49.0, P.rightColWidth, 14.0)];
    verSub.font = [UIFont systemFontOfSize:11.0];
    verSub.textColor = DMAboutCCol(secondaryText);
    verSub.text = bldStr.length ? [NSString stringWithFormat:@"Version %@ (%@)", verStr, bldStr] : [NSString stringWithFormat:@"Version %@", verStr];
    [pOverview addSubview:verSub];

    NSString *fullModel = modelSubtitle.length ? [NSString stringWithFormat:@"%@ (%@)", modelTitle ?: @"iPad", modelSubtitle] : (modelTitle ?: @"iPad");
    UILabel *modLbl = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 68.0, P.rightColWidth, 16.0)];
    modLbl.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightBold];
    modLbl.textColor = DMAboutCCol(primaryText);
    modLbl.adjustsFontSizeToFitWidth = YES;
    modLbl.minimumScaleFactor = 0.75;
    modLbl.text = fullModel;
    [pOverview addSubview:modLbl];

    CGFloat specBoxTop = 88.0;
    CGFloat specBoxH = MAX(60.0, (P.buttonTop - TB) - specBoxTop - 10.0);
    UIScrollView *specScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(P.rightColLeft, specBoxTop, P.rightColWidth, specBoxH)];
    specScroll.alwaysBounceVertical = NO;
    CGFloat sy = 0.0;
    UIFont *bFont = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
    UIFont *rFont = [UIFont systemFontOfSize:11.0 weight:UIFontWeightRegular];
    for (NSArray *pair in specRows) {
        NSMutableAttributedString *line = [[NSMutableAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@  ", pair[0]]
            attributes:@{NSFontAttributeName: bFont, NSForegroundColorAttributeName: DMAboutCCol(primaryText)}];
        [line appendAttributedString:[[NSAttributedString alloc] initWithString:pair[1]
            attributes:@{NSFontAttributeName: rFont, NSForegroundColorAttributeName: DMAboutCCol(secondaryText)}]];
        UILabel *rl = [[UILabel alloc] initWithFrame:CGRectMake(0, sy, P.rightColWidth, 17.5)];
        rl.attributedText = line;
        rl.adjustsFontSizeToFitWidth = YES;
        rl.minimumScaleFactor = 0.75;
        [specScroll addSubview:rl];
        sy += 17.5;
    }
    if (virtNote.length) {
        if (!gAboutLinks) gAboutLinks = [DMAboutLinks new];
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.alignment = NSTextAlignmentLeft;
        NSMutableAttributedString *vn = [[NSMutableAttributedString alloc] initWithString:virtNote.string
            attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:10.5], NSForegroundColorAttributeName: DMAboutCCol(secondaryText), NSParagraphStyleAttributeName: ps}];
        [virtNote enumerateAttribute:NSLinkAttributeName inRange:NSMakeRange(0, virtNote.length) options:0 usingBlock:^(id url, NSRange r, BOOL *stop) {
            if (url) [vn addAttributes:@{NSLinkAttributeName: url, NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle)} range:r];
        }];
        UITextView *tv = [[UITextView alloc] initWithFrame:CGRectMake(0, sy + 4.0, P.rightColWidth, 32.0)];
        tv.editable = NO; tv.scrollEnabled = NO; tv.backgroundColor = [UIColor clearColor];
        tv.textContainerInset = UIEdgeInsetsZero; tv.textContainer.lineFragmentPadding = 0;
        tv.attributedText = vn; tv.delegate = gAboutLinks;
        CGSize fit = [tv sizeThatFits:CGSizeMake(P.rightColWidth, CGFLOAT_MAX)];
        tv.frame = CGRectMake(0, sy + 4.0, P.rightColWidth, ceil(fit.height));
        [specScroll addSubview:tv];
        sy += 4.0 + ceil(fit.height);
    }
    specScroll.contentSize = CGSizeMake(P.rightColWidth, sy);
    specScroll.showsVerticalScrollIndicator = sy > specBoxH + 1.0;
    [pOverview addSubview:specScroll];

    CGFloat btnY = (P.buttonTop - TB) - 5.0;
    [pOverview addSubview:DMAboutClassicPushButton(@"System Report…", CGRectMake(P.rightColLeft, btnY, 112.0, 32.0), ^{
        DMCloseThen(moreInfo)();
    })];
    [pOverview addSubview:DMAboutClassicPushButton(@"Software Update…", CGRectMake(P.rightColLeft + 122.0, btnY, 126.0, 32.0), ^{
        DMCloseThen(^{ DMOpenURL(@"prefs:root=General&path=SOFTWARE_UPDATE_LINK", @"about classic software update"); })();
    })];
    [card addSubview:pOverview];

    // ==== Page 1: Displays ====
    UIView *pDisplays = [[UIView alloc] initWithFrame:pageFrame];
    pDisplays.hidden = YES;
    NSArray<UIScreen *> *screens = [UIScreen screens];
    NSUInteger scrCount = MIN((NSUInteger)2, MAX((NSUInteger)1, screens.count));
    CGFloat colW = W / (CGFloat)scrCount;
    for (NSUInteger si = 0; si < scrCount; si++) {
        UIScreen *sc = screens[si];
        CGFloat cx = colW * si + colW * 0.5;
        if (si == 0) {
            UIImageView *dp = [[UIImageView alloc] initWithImage:ipadPicture];
            CGFloat scK = MIN(1.0, 126.0 / MAX(1.0, ipadPicture.size.width));
            dp.frame = CGRectMake(round(cx - ipadPicture.size.width * scK * 0.5), 34.0, round(ipadPicture.size.width * scK), round(ipadPicture.size.height * scK));
            [pDisplays addSubview:dp];
        } else {
            UIImageView *ext = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"display" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:64.0 weight:UIImageSymbolWeightThin]]];
            ext.tintColor = DMAboutCCol(primaryText);
            ext.frame = CGRectMake(round(cx - 48.0), 38.0, 96.0, 82.0);
            ext.contentMode = UIViewContentModeScaleAspectFit;
            [pDisplays addSubview:ext];
        }
        UILabel *dn = [[UILabel alloc] initWithFrame:CGRectMake(colW * si + 16.0, 146.0, colW - 32.0, 20.0)];
        dn.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightSemibold];
        dn.textColor = DMAboutCCol(primaryText);
        dn.textAlignment = NSTextAlignmentCenter;
        BOOL proMotion = sc.maximumFramesPerSecond >= 120;
        dn.text = (si == 0) ? (proMotion ? @"Built-in Liquid Retina Display" : @"Built-in Retina Display") : @"External Display";
        [pDisplays addSubview:dn];

        CGSize npx = sc.nativeBounds.size;
        NSString *inch = (si == 0) ? DMScreenInches(DMMG(@"marketing-name")) : nil;
        NSString *resLine = inch.length
            ? [NSString stringWithFormat:@"%@-inch (%.0f × %.0f)", inch, MAX(npx.width, npx.height), MIN(npx.width, npx.height)]
            : [NSString stringWithFormat:@"%.0f × %.0f pixels", MAX(npx.width, npx.height), MIN(npx.width, npx.height)];
        NSString *hzLine = proMotion ? @"ProMotion up to 120 Hz" : [NSString stringWithFormat:@"%ld Hz Refresh Rate", (long)MAX(60, sc.maximumFramesPerSecond)];
        UILabel *ds = [[UILabel alloc] initWithFrame:CGRectMake(colW * si + 16.0, 170.0, colW - 32.0, 38.0)];
        ds.numberOfLines = 2;
        ds.font = [UIFont systemFontOfSize:11.5];
        ds.textColor = DMAboutCCol(secondaryText);
        ds.textAlignment = NSTextAlignmentCenter;
        ds.text = [NSString stringWithFormat:@"%@\n%@", resLine, hzLine];
        [pDisplays addSubview:ds];
    }
    [pDisplays addSubview:DMAboutClassicPushButton(@"Display Settings…", CGRectMake(W - 154.0, btnY, 132.0, 32.0), ^{
        DMCloseThen(^{
            if (screens.count > 1) DMDispSettingsOpenIPad(nil);
            else DMOpenURL(@"prefs:root=DISPLAY", @"about classic display settings");
        })();
    })];
    [card addSubview:pDisplays];

    // ==== Page 2: Storage ====
    UIView *pStorage = [[UIView alloc] initWithFrame:pageFrame];
    pStorage.hidden = YES;
    UIImageView *drv = [[UIImageView alloc] initWithImage:DMAboutClassicDriveIcon(72.0)];
    drv.frame = CGRectMake(36.0, 58.0, 72.0, 72.0);
    [pStorage addSubview:drv];

    UILabel *drvLbl = [[UILabel alloc] initWithFrame:CGRectMake(24.0, 134.0, 96.0, 18.0)];
    drvLbl.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    drvLbl.textColor = DMAboutCCol(primaryText);
    drvLbl.textAlignment = NSTextAlignmentCenter;
    drvLbl.text = @"iPad";
    [pStorage addSubview:drvLbl];

    CGFloat barX = 132.0, barW = W - barX - 36.0;
    UILabel *stSum = [[UILabel alloc] initWithFrame:CGRectMake(barX, 66.0, barW - 96.0, 18.0)];
    stSum.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightMedium];
    stSum.textColor = DMAboutCCol(primaryText);
    stSum.text = DMStorageString() ?: @"Calculating storage…";
    [pStorage addSubview:stSum];
    card.storageSummaryLbl = stSum;

    [pStorage addSubview:DMAboutClassicPushButton(@"Manage…", CGRectMake(W - 36.0 - 84.0, 60.0, 84.0, 30.0), ^{
        DMCloseThen(^{ DMOpenURL(@"prefs:root=General&path=STORAGE_MGMT", @"about classic storage manage"); })();
    })];

    UIView *stTrack = [[UIView alloc] initWithFrame:CGRectMake(barX, 96.0, barW, 20.0)];
    stTrack.backgroundColor = [UIColor tertiarySystemFillColor];
    stTrack.layer.cornerRadius = 5.0;
    stTrack.layer.borderWidth = 0.5;
    stTrack.layer.borderColor = DMAboutCCol(divider).CGColor;
    stTrack.clipsToBounds = YES;
    [pStorage addSubview:stTrack];
    card.storageTrackView = stTrack;

    UIView *stFill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 20.0)];
    stFill.backgroundColor = [UIColor systemBlueColor];
    [stTrack addSubview:stFill];
    card.storageUsedFill = stFill;

    UILabel *apfsNote = [[UILabel alloc] initWithFrame:CGRectMake(barX, 124.0, barW, 16.0)];
    apfsNote.font = [UIFont systemFontOfSize:11.0];
    apfsNote.textColor = DMAboutCCol(secondaryText);
    apfsNote.text = @"APFS Encrypted Flash Storage";
    [pStorage addSubview:apfsNote];
    [card addSubview:pStorage];

    // Off-main-thread storage capacity read (0 ms main-thread block)
    __weak DMAboutClassicCardView *weakCard = card;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *u = [NSURL fileURLWithPath:@"/private/var/mobile"];
        NSDictionary *vals = [u resourceValuesForKeys:@[NSURLVolumeTotalCapacityKey, NSURLVolumeAvailableCapacityForImportantUsageKey, NSURLVolumeAvailableCapacityKey] error:nil];
        uint64_t tot = [vals[NSURLVolumeTotalCapacityKey] unsignedLongLongValue];
        uint64_t av = [vals[NSURLVolumeAvailableCapacityForImportantUsageKey] ?: vals[NSURLVolumeAvailableCapacityKey] unsignedLongLongValue];
        double frac = MSBDClassicStorageFraction(tot, av);
        char bAvail[40], bTot[40];
        MSBDFormatBytes(av, bAvail, sizeof(bAvail));
        MSBDFormatBytes(tot, bTot, sizeof(bTot));
        NSString *line = tot > 0 ? [NSString stringWithFormat:@"%s available of %s", bAvail, bTot] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            DMAboutClassicCardView *c = weakCard;
            if (!c) return;
            if (line) c.storageSummaryLbl.text = line;
            c.storageUsedFill.frame = CGRectMake(0, 0, round(c.storageTrackView.bounds.size.width * frac), 20.0);
        });
    });

    // ==== Page 3: Memory ====
    UIView *pMemory = [[UIView alloc] initWithFrame:pageFrame];
    pMemory.hidden = YES;
    CGFloat ramDiam = 108.0;
    UIView *ramCircle = [[UIView alloc] initWithFrame:CGRectMake(round(P.leftColWidth * 0.52 - ramDiam * 0.5), 62.0, ramDiam, ramDiam)];
    ramCircle.layer.cornerRadius = ramDiam * 0.5;
    ramCircle.backgroundColor = DMAboutCCol(toolbar);
    ramCircle.layer.borderWidth = 2.0;
    ramCircle.layer.borderColor = DMAboutCCol(divider).CGColor;
    UILabel *ramBig = [[UILabel alloc] initWithFrame:ramCircle.bounds];
    ramBig.font = [UIFont systemFontOfSize:24.0 weight:UIFontWeightSemibold];
    ramBig.textColor = DMAboutCCol(primaryText);
    ramBig.textAlignment = NSTextAlignmentCenter;
    ramBig.text = DMMemoryString() ?: @"RAM";
    [ramCircle addSubview:ramBig];
    [pMemory addSubview:ramCircle];

    UILabel *memTitle = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 48.0, P.rightColWidth, 20.0)];
    memTitle.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    memTitle.textColor = DMAboutCCol(primaryText);
    NSString *chip = DMChipName() ?: @"";
    BOOL isUnified = [chip hasPrefix:@"Apple M"] || (chip.length >= 2 && [chip characterAtIndex:0] == 'M' && [chip characterAtIndex:1] >= '1' && [chip characterAtIndex:1] <= '9');
    memTitle.text = isUnified ? [NSString stringWithFormat:@"%@ Unified Memory", DMMemoryString() ?: @""] : [NSString stringWithFormat:@"%@ High-Speed iPad Memory", DMMemoryString() ?: @""];
    [pMemory addSubview:memTitle];

    UILabel *memSub = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 70.0, P.rightColWidth, 16.0)];
    memSub.font = [UIFont systemFontOfSize:11.5];
    memSub.textColor = DMAboutCCol(secondaryText);
    memSub.text = @"Your iPad contains integrated on-package memory.";
    [pMemory addSubview:memSub];

    UILabel *memStats = [[UILabel alloc] initWithFrame:CGRectMake(P.rightColLeft, 98.0, P.rightColWidth, 110.0)];
    memStats.numberOfLines = 6;
    memStats.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    memStats.textColor = DMAboutCCol(primaryText);
    [pMemory addSubview:memStats];
    card.memoryBreakdownLbl = memStats;
    [card refreshMemoryTab];
    [card addSubview:pMemory];

    // ==== Page 4: Support ====
    UIView *pSupport = [[UIView alloc] initWithFrame:pageFrame];
    pSupport.hidden = YES;
    CGFloat sLeftX = 48.0, sRightX = round(W * 0.52), sColW = round(W * 0.42);
    UILabel *sH1 = [[UILabel alloc] initWithFrame:CGRectMake(sLeftX, 36.0, sColW, 20.0)];
    sH1.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightBold];
    sH1.textColor = DMAboutCCol(primaryText);
    sH1.text = @"iPadOS Resources";
    [pSupport addSubview:sH1];

    [pSupport addSubview:DMAboutClassicPushButton(@"iPad User Guide…", CGRectMake(sLeftX, 66.0, 146.0, 30.0), ^{
        DMCloseThen(^{ DMOpenURL(@"https://support.apple.com/guide/ipad", @"about classic user guide"); })();
    })];
    [pSupport addSubview:DMAboutClassicPushButton(@"iPadOS Support…", CGRectMake(sLeftX, 102.0, 146.0, 30.0), ^{
        DMCloseThen(^{ DMOpenURL(@"https://support.apple.com/ipad", @"about classic ipad support"); })();
    })];

    UILabel *sH2 = [[UILabel alloc] initWithFrame:CGRectMake(sRightX, 36.0, sColW, 20.0)];
    sH2.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightBold];
    sH2.textColor = DMAboutCCol(primaryText);
    sH2.text = @"Hardware & Diagnostics";
    [pSupport addSubview:sH2];

    [pSupport addSubview:DMAboutClassicPushButton(@"Specifications…", CGRectMake(sRightX, 66.0, 146.0, 30.0), ^{
        DMCloseThen(^{ DMOpenURL(@"https://support.apple.com/specs/ipad", @"about classic specs"); })();
    })];
    [pSupport addSubview:DMAboutClassicPushButton(@"Service & Coverage…", CGRectMake(sRightX, 102.0, 146.0, 30.0), ^{
        DMCloseThen(^{ DMOpenURL(@"https://checkcoverage.apple.com", @"about classic service"); })();
    })];
    [pSupport addSubview:DMAboutClassicPushButton(@"Report a Problem…", CGRectMake(sRightX, 138.0, 146.0, 30.0), ^{
        DMCloseThen(^{
            CFPropertyListRef e = CFPreferencesCopyValue(CFSTR("windowEngine"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            NSString *eng = (e && CFGetTypeID(e) == CFStringGetTypeID()) ? [(__bridge NSString *)e copy] : nil;
            if (e) CFRelease(e);
            NSURL *u = MSBDReportProblemURL(eng);
            if (u) DMOpenURL(u.absoluteString, @"about classic report problem");
        })();
    })];

    UILabel *twFooter = [[UILabel alloc] initWithFrame:CGRectMake(36.0, (H - TB) - 34.0, W - 72.0, 18.0)];
    twFooter.font = [UIFont systemFontOfSize:11.0];
    twFooter.textColor = DMAboutCCol(secondaryText);
    twFooter.textAlignment = NSTextAlignmentCenter;
    NSString *msbdVer = DMPackageVersion(@"com.besiktasliseba.macstatusbaranddock") ?: @"(unknown)";
    twFooter.text = [NSString stringWithFormat:@"MacStatusBar&Dock %@  •  %@", msbdVer, DMJailbreakTitle() ?: @"Rootless"];
    [pSupport addSubview:twFooter];
    [card addSubview:pSupport];

    card.pages = @[pOverview, pDisplays, pStorage, pMemory, pSupport];
    [card selectTabIndex:0];

    [o addSubview:win];
    [card becomeFirstResponder];
    win.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ win.alpha = 1.0; }];
}
