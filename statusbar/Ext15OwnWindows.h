// Ext15OwnWindows.h -- our own windows (Finder, TextEdit, Activity Monitor) and the desktop's icons on the iPadOS 15 desktop on an external display (part of
// statusbar/Ext15Desktop.m: included by that file only, after everything it uses).
//
// Our own windows: the iPad's own window class, shown here (statusbar/MSBDNativeWindowDisplay.h). Each is in a holder of its own among the app
// windows' boxes, so they stack with them. A click and a press that moves are real touches in the display's window, as a banner's and Control
// Center's are: the window's own buttons, lists and drags work as on the iPad. While one is the active window SpringBoard has the keyboard, and
// the keys are handed over one by one.
// The desktop's icons and sticky notes: the iPad's own desktop class on this display (statusbar/MSBDDesktopDisplay.h), in a holder right over the
// Desktop Picture and under every window. It takes no touches: the display's cursor is ours, so a click, a right click, a press that moves and
// the keys are handed to it from here. Nothing here runs while nothing happens.
MSBD_INTERNAL NSString *MSBDDisp_DMDispKeyOfScreen(UIScreen *s);   // (MSBDDisplayRegistry.h: a display's key in the displays' store)
static UIView *gDeskHolder;     // (the desktop's holder: the display's points, as the banner's holder)
static CGRect gDeskAreaTold;    // (the free area last given to the desktop, in the display's pixels)
static BOOL gDeskDrag;          // (the press that is down is the desktop's)
static NSMutableArray<UIView *> *gWinHolders;   // (one per window of ours here)
static BOOL gWinTouch;          // (the press that is down is a real touch in one of them)
static id gWinFocusLock;        // (SpringBoard's keyboard focus while one of them is the active window)
static long gDeskMods;          // (the modifier keys held, as the key events that came by here tell: a Command or Shift click, a selection added to)
static UIView *gDragHolder;     // (what a drag of ours carries rides in it: in front of this display's windows, its bar and its Dock)

// A window of ours was asked for here: the pointer is on this display and a click here -- the Dock's Finder icon, an icon of the desktop, a row of a
// menu, something in a window of ours -- is a moment old.
BOOL MSBExt15AskedOnTV(void) { return gOnTV && gTVRoot && gTVWindow && !gTVLocked && CACurrentMediaTime() - gTVMenuClickAt <= 1.5; }
CGRect MSBExt15OwnWindowArea(void) { CGFloat k = XTVScale(); return gTVRoot && k > 0 ? XRectTimes(XTVDesktopArea(), 1 / k) : CGRectZero; }
UIView *MSBExt15OwnWindowHolder(void) {
    if (!gTVRoot || !gTVWindow || gTVLocked) return nil;
    CGFloat k = XTVScale(); CGSize R = gTVRoot.bounds.size;
    if (k <= 0 || R.width < 1 || R.height < 1) return nil;
    XOverviewEnd(@"a window of ours opens", NO);
    MSBExt15OwnHolder *h = [[MSBExt15OwnHolder alloc] initWithFrame:CGRectMake(0, 0, R.width / k, R.height / k)];
    h.transform = CGAffineTransformMakeScale(k, k); h.center = CGPointMake(R.width / 2, R.height / 2);
    h.userInteractionEnabled = YES; h.backgroundColor = UIColor.clearColor; h.desk = gTVDesks.now;
    if (!gWinHolders) gWinHolders = [NSMutableArray array];
    [gWinHolders addObject:h];
    XBoxToFront(h);
    return h;
}
void MSBExt15OwnWindowHolderGone(UIView *holder) { if (!holder) return; [holder removeFromSuperview]; [gWinHolders removeObjectIdenticalTo:holder]; }
void MSBExt15OwnWindowFront(UIView *holder) {   // (that window is this display's active one: in front of the app windows, Finder in the menu bar)
    if (!holder || holder.superview != gTVRoot) return;
    if (gOverviewUp && gOvTop.superview == gTVRoot) [gTVRoot insertSubview:holder belowSubview:gOvTop]; else XBoxToFront(holder);
    XOwnBring(XOwnOf(holder));   // (it is on another desktop: here, or that desktop comes)
    if (gTVActiveBundle) { XL(@"[ext15] a window of ours is the TV's active one (was %@)", gTVActiveBundle); gTVActiveBundle = nil; XRelayoutTVBar(); }
    MSBExt15LightsRefresh();
}
BOOL MSBExt15OwnWindowHere(UIView *holder) { return XOwnHere(holder); }
void MSBExt15OwnWindowKeys(BOOL take) {
    if (take && (!gOnTV || !gTVWindow || gTVLocked)) take = NO;
    if (take == (gWinFocusLock != nil)) return;
    if (take) gWinFocusLock = MSBDFocusLock(gTVWindow.windowScene, @"MacStatusBar windows on a display", NULL);
    else { id l = gWinFocusLock; gWinFocusLock = nil; MSBDFocusUnlock(l); gDeskMods = 0; }   // (their key-ups go elsewhere from here on)
    XL(@"[ext15] our windows on the TV: SpringBoard %@ the keyboard", gWinFocusLock ? @"has" : @"gave back");
}
CGRect MSBExt15OwnWindowDockRect(void) {   // (this display's Dock's Finder icon, in a holder's points; null: no Dock to fly to)
    CGFloat k = XTVScale();
    if (!gTVRoot || !gTVDock || gTVDock.hidden || k <= 0) return CGRectNull;
    CGPoint c = XDockIconCentre(@"@finder");
    return CGRectMake(c.x / k - 24.0, c.y / k - 24.0, 48.0, 48.0);
}
// The pointer left this display: none of our windows here is the active one, and the keyboard is the apps' again.
static void XOwnWindowsPointerGone(void) {
    if (gWinTouch) { gWinTouch = NO; XSBTouch(gTVWindow, CGPointZero, UITouchPhaseCancelled); }
    MSBDDisplayDesktopClick(CGPointZero, 0, NO);   // (a name or a note typed in there ends too: its focus lock would keep the iPad's keys)
    MSBDDisplayWinStepBack(@"the pointer left the display");
    MSBExt15OwnWindowKeys(NO);
    gDeskMods = 0;
}
// A modifier key went down or up; any other key tells which are held as it was pressed.
static void XDeskModKey(id event) {
    SEL kc = NSSelectorFromString(@"_keyCode"), dn = NSSelectorFromString(@"_isKeyDown"), mf = NSSelectorFromString(@"_modifierFlags");
    if (![event respondsToSelector:kc] || ![event respondsToSelector:dn]) return;
    long code = ((long (*)(id, SEL))objc_msgSend)(event, kc); BOOL down = ((BOOL (*)(id, SEL))objc_msgSend)(event, dn);
    long bit = (code == 224 || code == 228) ? UIKeyModifierControl : (code == 225 || code == 229) ? UIKeyModifierShift : (code == 226 || code == 230) ? UIKeyModifierAlternate : (code == 227 || code == 231) ? UIKeyModifierCommand : 0;
    if (bit) gDeskMods = down ? (gDeskMods | bit) : (gDeskMods & ~bit);
    else if ([event respondsToSelector:mf]) gDeskMods = ((long (*)(id, SEL))objc_msgSend)(event, mf) & (UIKeyModifierControl | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierCommand);
}

// The holder in its place and the desktop told its display and its free area: when the desktop comes into sight, and when the area changed.
static void XDeskFit(NSString *why) {
    if (!gTVRoot || !gTVWindow) return;
    CGFloat k = XTVScale(); CGSize R = gTVRoot.bounds.size;
    if (k <= 0 || R.width < 1 || R.height < 1) return;
    if (!gDeskHolder) {
        gDeskHolder = [[MSBExt15PassThroughView alloc] initWithFrame:CGRectMake(0, 0, R.width / k, R.height / k)];
        gDeskHolder.transform = CGAffineTransformMakeScale(k, k); gDeskHolder.center = CGPointMake(R.width / 2, R.height / 2);
        gDeskHolder.userInteractionEnabled = YES; gDeskHolder.backgroundColor = UIColor.clearColor;
    }
    if (gDeskHolder.superview != gTVRoot) {   // (over the Desktop Picture, under every window, the Dock and the bar)
        if (gTVWallView.superview == gTVRoot) [gTVRoot insertSubview:gDeskHolder aboveSubview:gTVWallView]; else [gTVRoot insertSubview:gDeskHolder atIndex:0];
    }
    gDeskAreaTold = XTVDesktopArea();
    NSString *key = MSBDDisp_DMDispKeyOfScreen(gTVWindow.screen);
    XL(@"[ext15] the desktop's icons on the TV (%@): display %@, free area %@ px", why, key ?: @"(no key)", NSStringFromCGRect(gDeskAreaTold));
    MSBDDisplayDesktopUp(gDeskHolder, key, XRectTimes(gDeskAreaTold, 1 / k));
}
// Nothing lies over the desktop at this point of the display: the Desktop Picture, or something of the desktop's own.
static BOOL XDeskBareAt(CGPoint p) {
    if (gTVPanel || XInSystemHolder(p)) return NO;
    UIView *h = [gTVRoot hitTest:p withEvent:nil];
    return !h || h == gTVRoot || h == gTVWallView || [h isDescendantOfView:gDeskHolder];
}
// What a drag of ours carries rides here: files out of a Finder window on this display, icons lifted off its desktop. Never hit by anything.
UIView *MSBExt15OwnWindowDragHolder(void) {
    if (!gTVRoot || !gTVWindow || gTVLocked) return nil;
    CGFloat k = XTVScale(); CGSize R = gTVRoot.bounds.size;
    if (k <= 0 || R.width < 1 || R.height < 1) return nil;
    if (!gDragHolder) {
        gDragHolder = [[MSBExt15PassThroughView alloc] initWithFrame:CGRectMake(0, 0, R.width / k, R.height / k)];
        gDragHolder.transform = CGAffineTransformMakeScale(k, k); gDragHolder.center = CGPointMake(R.width / 2, R.height / 2);
        gDragHolder.userInteractionEnabled = NO; gDragHolder.backgroundColor = UIColor.clearColor;
    }
    if (gTVCursor && gTVCursor.superview == gTVRoot) [gTVRoot insertSubview:gDragHolder belowSubview:gTVCursor]; else [gTVRoot addSubview:gDragHolder];
    return gDragHolder;
}
// What such a drag is over at a point of this display's screen: 1 a window of ours (*hit: what it shows there), 2 the desktop with nothing over it,
// 0 anything else -- an app's window, the bar, the Dock, a panel.
int MSBExt15OwnWindowDragOver(CGPoint screenPoint, UIView *__autoreleasing *hit) {
    if (hit) *hit = nil;
    if (!gTVRoot || !gTVWindow || gTVLocked || gTVPanel) return 0;
    CGPoint p = [gTVRoot convertPoint:screenPoint fromCoordinateSpace:gTVWindow.screen.coordinateSpace];
    if (XInSystemHolder(p)) return 0;
    UIView *h = [gTVRoot hitTest:p withEvent:nil];
    if (h && MSBDDisplayWinAt(h)) { if (hit) *hit = h; return 1; }
    return (gDeskHolder && gDeskHolder.superview == gTVRoot && XDeskBareAt(p)) ? 2 : 0;
}
// Does a window or the desktop of ours take this event (XLayerTakes)?
static BOOL XOwnWindowsTake(int kind, CGPoint p, id event) {
    if (kind == XLayerKey) XDeskModKey(event);
    if (kind == XLayerKey && MSBExt15MenuOpen()) return NO;   // (a menu of ours is open: Esc, the arrows and Return are the menu's, as before)
    if (kind == XLayerKey && gOverviewUp) return NO;   // (nothing is typed into a window behind the overview: Command-W would close it unseen)
    if (kind == XLayerDrag || kind == XLayerRelease) {
        if (gWinTouch) {   // (a real touch in a window of ours goes on, and ends)
            // (ROOT CAUSE of a file that moved into the folder under it when the iPad was touched in the middle of a drag: the cut-off press was sent on as a
            //  lift of the button. Cut off, nothing is let go: Finder's drag flies back.)
            XSBTouch(gTVWindow, [gTVRoot convertPoint:p toView:gTVWindow], kind == XLayerDrag ? UITouchPhaseMoved : gPressCancelled ? UITouchPhaseCancelled : UITouchPhaseEnded);
            if (kind == XLayerRelease) { gWinTouch = NO; if (!gPressCancelled) gTVMenuClickAt = CACurrentMediaTime(); }
            return YES;
        }
    }
    if (kind == XLayerClick || kind == XLayerPress || kind == XLayerRightClick) {
        UIView *hit = (gTVPanel || XInSystemHolder(p) || !MSBDDisplayWinAny()) ? nil : [gTVRoot hitTest:p withEvent:nil];
        if (hit && MSBDDisplayWinAt(hit)) {
            gTVMenuClickAt = CACurrentMediaTime();      // (what it opens -- a folder in a new window, Quick Look, a menu -- opens here)
            MSBDDisplayDesktopClick(CGPointZero, 0, NO);
            MSBDDisplayWinPressed(hit);
            CGPoint wp = [gTVRoot convertPoint:p toView:gTVWindow];
            if (kind == XLayerRightClick) { MSBDDisplayWinMenu(hit, wp); return YES; }   // (Finder's menu there; in our other windows nothing, never the app's under them)
            if (kind == XLayerClick) XSBTap(gTVWindow, wp);
            else { gWinTouch = YES; XSBTouch(gTVWindow, wp, UITouchPhaseBegan); }
            return YES;
        }
    }
    if (kind == XLayerKey && gOnTV && MSBDDisplayWinAny()) {
        SEL kc = NSSelectorFromString(@"_keyCode"), dn = NSSelectorFromString(@"_isKeyDown"), mi = NSSelectorFromString(@"_modifiedInput"), ui = NSSelectorFromString(@"_unmodifiedInput"), mf = NSSelectorFromString(@"_modifierFlags");
        if ([event respondsToSelector:kc] && [event respondsToSelector:dn]) {
            long code = ((long (*)(id, SEL))objc_msgSend)(event, kc); BOOL down = ((BOOL (*)(id, SEL))objc_msgSend)(event, dn);
            long mods = [event respondsToSelector:mf] ? ((long (*)(id, SEL))objc_msgSend)(event, mf) : 0;
            id typed = [event respondsToSelector:mi] ? ((id (*)(id, SEL))objc_msgSend)(event, mi) : nil, plain = [event respondsToSelector:ui] ? ((id (*)(id, SEL))objc_msgSend)(event, ui) : nil;
            CFTimeInterval was = gTVMenuClickAt;
            if (down) gTVMenuClickAt = CACurrentMediaTime();   // (a window this key opens -- Quick Look, a folder, a new window -- opens here)
            if (MSBDDisplayWinKey(code, mods, down, [typed isKindOfClass:[NSString class]] ? typed : nil, [plain isKindOfClass:[NSString class]] ? plain : nil)) return YES;
            gTVMenuClickAt = was;   // (not a key of our windows: it asked for nothing here)
        }
    }
    if (!gDeskHolder || gDeskHolder.superview != gTVRoot) return NO;
    if (kind == XLayerDrag || kind == XLayerRelease) {
        if (!gDeskDrag) return NO;
        CGPoint q = [gDeskHolder convertPoint:p fromView:gTVRoot];
        if (kind == XLayerDrag) MSBDDisplayDesktopDrag(q); else { gDeskDrag = NO; if (gPressCancelled) MSBDDisplayDesktopDragCancel(); else MSBDDisplayDesktopRelease(q); }
        return YES;
    }
    if (kind == XLayerMove) {   // (the Dock or the bar changed the free area: the icons keep clear of them)
        if (!CGRectEqualToRect(gDeskAreaTold, XTVDesktopArea())) { XDeskFit(@"the free area changed"); MSBDDisplayWinsArea(); }
        return NO;
    }
    if (kind == XLayerKey) {
        if (!gOnTV) {   // (the pointer is on the iPad: the keys are the iPad's, and nothing stays typed in here)
            if (MSBDDisplayDesktopTyping()) MSBDDisplayDesktopClick(CGPointZero, 0, NO);
            return NO;
        }
        SEL kc = NSSelectorFromString(@"_keyCode"), dn = NSSelectorFromString(@"_isKeyDown"), mi = NSSelectorFromString(@"_modifiedInput"), mf = NSSelectorFromString(@"_modifierFlags");
        if (![event respondsToSelector:kc] || ![event respondsToSelector:dn]) return NO;
        long code = ((long (*)(id, SEL))objc_msgSend)(event, kc); BOOL down = ((BOOL (*)(id, SEL))objc_msgSend)(event, dn);
        long mods = [event respondsToSelector:mf] ? ((long (*)(id, SEL))objc_msgSend)(event, mf) : 0;
        id typed = [event respondsToSelector:mi] ? ((id (*)(id, SEL))objc_msgSend)(event, mi) : nil;
        CFTimeInterval was = gTVMenuClickAt;
        if (down) gTVMenuClickAt = CACurrentMediaTime();   // (a window this key opens -- Quick Look, a folder, Get Info -- opens here)
        if (MSBDDisplayDesktopKey(code, mods, down, [typed isKindOfClass:[NSString class]] ? typed : nil)) return YES;
        gTVMenuClickAt = was;
        return NO;
    }
    if (kind != XLayerClick && kind != XLayerRightClick && kind != XLayerPress) return NO;
    CGPoint q = [gDeskHolder convertPoint:p fromView:gTVRoot];
    BOOL bare = XDeskBareAt(p);
    if (kind == XLayerClick) {
        int hit = bare ? MSBDDisplayDesktopHit(q) : 0;
        if (hit == 1) gTVMenuClickAt = CACurrentMediaTime();   // (an icon may open a window of ours: on the iPad for now, and the TV says so)
        if (bare) MSBDDisplayWinStepBack(@"a click on the display's desktop");   // (first: a window this click opens -- an icon's second click -- is the active one then)
        MSBDDisplayDesktopClick(q, gDeskMods, bare);
        if (bare) MSBExt15OwnWindowKeys(YES);   // (the desktop, or the window it opened, has the keys then, as on a Mac)
        if (!hit) return NO;   // (the empty desktop, or elsewhere: the click goes its own way, as before)
        if (gTVActiveBundle) { XL(@"[ext15] click on the TV desktop's icons: Finder in its menu bar (was %@)", gTVActiveBundle); gTVActiveBundle = nil; XRelayoutTVBar(); }
        return YES;
    }
    if (kind == XLayerRightClick) {
        if (!bare) return NO;
        // ROOT CAUSE of a new folder's name that was typed into the Finder window beside it: a right click opened the desktop's menu and left that
        // window the active one, so the keys of the name went there first. The desktop is the active one from here on, as after a click on it.
        MSBDDisplayWinStepBack(@"a right click on the display's desktop"); MSBExt15OwnWindowKeys(YES);
        if (gTVActiveBundle) { XL(@"[ext15] right click on the TV desktop: Finder in its menu bar (was %@)", gTVActiveBundle); gTVActiveBundle = nil; XRelayoutTVBar(); }
        return MSBDDisplayDesktopMenu(q);
    }
    gDeskDrag = bare && MSBDDisplayDesktopPress(q, gDeskMods);
    if (gDeskDrag) { MSBDDisplayWinStepBack(@"a press on the display's desktop"); MSBExt15OwnWindowKeys(YES); }
    return gDeskDrag;
}
// The desktop came into sight, or is no longer (a lock, an unplug, a rebuild, the switch). A lock keeps the desktop -- the display's window is
// hidden, and its icons stay that display's --; everything else lets it go, and its icons are the iPad's until it is back.
static void XOwnWindowsParts(BOOL up, NSString *why) {
    if (up) { XDeskFit(why); return; }
    gDeskDrag = NO;
    if (gWinTouch) { gWinTouch = NO; XSBTouch(gTVWindow, CGPointZero, UITouchPhaseCancelled); }
    if ([why isEqualToString:@"the iPad locked"] && gTVRoot) {   // (our windows here stay too: none is the active one while it is locked)
        MSBDDisplayWinStepBack(why); MSBExt15OwnWindowKeys(NO);
        if (gDeskHolder) MSBDDisplayDesktopRest();
        return;
    }
    MSBDDisplayWinsToIPad(why);   // (the desktop here goes: our windows on it are the iPad's)
    for (UIView *h in [gWinHolders copy]) [h removeFromSuperview];
    gWinHolders = nil;
    [gDragHolder removeFromSuperview]; gDragHolder = nil;
    MSBExt15OwnWindowKeys(NO);
    MSBDDisplayDesktopDown(why);
    [gDeskHolder removeFromSuperview]; gDeskHolder = nil; gDeskAreaTold = CGRectZero;
}
