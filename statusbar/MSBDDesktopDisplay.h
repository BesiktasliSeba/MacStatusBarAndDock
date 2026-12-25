// MSBDDesktopDisplay.h -- the desktop's icons and sticky notes on an external display (the iPadOS 15 desktop there, statusbar/Ext15Desktop.m).
// Part of statusbar/MSBDDesktopNotes.m: included by that file only, at its end, inside #if MSBD_EXT15.
//
// It is the iPad's own desktop class on another display: DMDisplayDesktop is a DMDesktop whose "page" is a holder view on the display, whose
// places are kept with that display (common/TVDesktopRule.h: one record in the displays' store, never the iPad's `places`), and whose clicks,
// drags and keys come from the display's own cursor (statusbar/Ext15OwnWindows.h) instead of touches. One Desktop folder: an icon is on one
// desktop at a time; the drives are on every desktop; a sticky note made on a display lives there.
// Nothing here runs by a timer: a listing, a click, a change of the settings or of the notes' store is what makes it work.
#include "../common/MotionSprings.h"
#include "../common/ReduceMotion.h"
MSBD_INTERNAL UIWindow *MSBDCoreExtMenuWindowFor(UIView *fg);   // (MSBDCoreInternal.h: the menus' window on the display a view is on)
MSBD_INTERNAL void MSBDCoreNativeMenuBarChanged(void);   // (MSBDCoreInternal.h: the bars lay their titles out again)

@interface DMDisplayDesktop : DMDesktop
- (instancetype)initWithFolder:(NSString *)folder display:(NSString *)display host:(UIView *)host area:(CGRect)area;
@end

static DMDisplayDesktop *gDisplayDesk;      // (the desktop on the display, while that display's desktop is up)
static __weak UIView *gDDHost;              // (what the display gave: its holder, its key in the displays' store, its free area in the holder's points)
static NSString *gDDKey;
static CGRect gDDArea;
static id gDDFocusLock;                     // (SpringBoard's keyboard focus while a name or a note is typed in there)
static CFTimeInterval gDDMadeAt; static NSInteger gDDMadeLeft; static NSArray<NSNumber *> *gDDMadePlace;   // (New Folder / New Text File / Duplicate there: what comes next is that display's)
static CFTimeInterval gDDAddedAt;           // (a name was just given to a display: its desktop has not listed it yet, and must not take it for gone)
static void DDNoteToIPad(NSString *noteId);
static void DDMoveItems(NSArray<DMFinderItem *> *sel, BOOL toDisplay);
// What each display keeps: key -> { "items": name -> @[fx, fy], "hidden": set of names, "home": name -> @[fx, fy] }, read once.
static NSMutableDictionary<NSString *, NSMutableDictionary *> *gDDRecords;

static void DDRecordsLoad(void) {
    if (gDDRecords) return;
    gDDRecords = [NSMutableDictionary dictionary];
    CFStringRef dom = CFSTR(MSBD_DISP_DOMAIN);
    CFArrayRef keys = CFPreferencesCopyKeyList(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSString *suffix = @"/" MSBD_TVDESK_RECORD;
    for (NSString *k in keys ? (__bridge NSArray *)keys : @[]) {
        if (![k isKindOfClass:[NSString class]] || ![k hasSuffix:suffix] || k.length <= suffix.length) continue;
        NSString *d = [k substringToIndex:k.length - suffix.length];
        if (!MSBDDispKeyValid(d.UTF8String)) continue;
        id rec = CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)k, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
        NSMutableDictionary *items = MSBDTVDeskItemsRead(rec);
        NSMutableSet *hidden = MSBDTVDeskHiddenRead(rec);
        if (items.count || hidden.count) gDDRecords[d] = [@{@"items": items, @"hidden": hidden, @"home": MSBDTVDeskHomeRead(rec)} mutableCopy];
    }
    if (keys) CFRelease(keys);
    DMLog([NSString stringWithFormat:@"[desktop] displays that keep icons of their own: %lu", (unsigned long)gDDRecords.count]);
}
static NSMutableDictionary *DDRecord(NSString *display, BOOL make) {
    DDRecordsLoad();
    NSMutableDictionary *r = display ? gDDRecords[display] : nil;
    if (!r && make && display) { r = [@{@"items": [NSMutableDictionary dictionary], @"hidden": [NSMutableSet set], @"home": [NSMutableDictionary dictionary]} mutableCopy]; gDDRecords[display] = r; }
    return r;
}
// Written to the displays' store (never a setting's override: no notification, nobody reads it but this file), out to the disk off the main thread.
static void DDRecordWrite(NSString *display) {
    char key[MSBD_DISP_FLAT_MAX + 1];
    if (!display || !MSBDTVDeskRecordKey(key, sizeof key, display.UTF8String)) return;
    NSMutableDictionary *r = gDDRecords[display];
    NSMutableSet *drives = [NSMutableSet set];
    for (NSString *n in r[@"items"]) if (MSBDVolIsNonFileKey(n.UTF8String)) [drives addObject:n];   // (a drive's place is in the record only when it was moved by hand)
    NSDictionary *built = r ? MSBDTVDeskRecordWithHome(MSBDTVDeskRecordBuild(r[@"items"], drives, r[@"hidden"]), r[@"home"]) : nil;
    CFPreferencesSetValue((__bridge CFStringRef)@(key), (__bridge CFPropertyListRef)built, CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    static BOOL pending; if (pending) return; pending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        dispatch_async(dispatch_get_main_queue(), ^{ pending = NO; });
        CFPreferencesSynchronize(CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    });
}
// The display that owns a name (the first by key when a hand-edited store names it twice), or nil: the iPad's.
static NSString *DDOwnerOf(NSString *name) {
    if (!gDDRecords.count || !name) return nil;
    if (gDDKey && gDDRecords[gDDKey][@"items"][name]) return gDDKey;
    for (NSString *d in [[gDDRecords allKeys] sortedArrayUsingSelector:@selector(compare:)]) if (gDDRecords[d][@"items"][name]) return d;
    return nil;
}
// Asked by the iPad's desktop before its own record forgets a name that it does not list (ROOT CAUSE of an icon that had lost its place on the iPad
// once the feature was switched off: the iPad's `places` dropped it the moment it went to the display, and only that display's record knew it).
static BOOL MSBDDisplayDesktopHas(NSString *name) { return !MSBDTVDeskIPadForgets(0, DDOwnerOf(name).UTF8String); }
static void MSBDDisplayDesktopHiddenKept(DMDesktop *asks, NSSet<NSString *> *hidden, NSMutableSet<NSString *> *keep) {
    if (!gDDRecords.count || [asks isKindOfClass:[DMDisplayDesktop class]]) return;
    for (NSString *n in hidden) if (MSBDDisplayDesktopHas(n)) [keep addObject:n];
}
static void DDSharpen(UIView *top, CGFloat k) {   // (everything of ours there is drawn at the display's own pixels, not scaled up)
    if (!top || k < 1.01) return;
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:top];
    while (todo.count) {
        UIView *v = todo.lastObject; [todo removeLastObject];
        if (![v isKindOfClass:[UIImageView class]] && fabs(v.contentScaleFactor - k) > 0.01) { v.contentScaleFactor = k; [v setNeedsDisplay]; }
        [todo addObjectsFromArray:v.subviews];
    }
}

@implementation DMDisplayDesktop {
@package
    NSString *_displayKey;
    __weak UIView *_host;
    CGRect _areaGiven;
    NSMutableSet<NSString *> *_movedDrives;                 // (the drives moved by hand there: only their places are kept)
    NSString *_ddStem, *_ddExt; BOOL _ddFresh;              // (a name typed in there: the part before the extension, as typed so far)
    // a press of the display's cursor that became a drag: icons moved, a note moved, or the selection rectangle
    int _ddDrag, _ddPart; CGPoint _ddGrab; NSArray<NSValue *> *_ddStart; __weak DMNoteView *_ddNote; __weak DMDesktopItemView *_ddInto; CGPoint _ddNoteOff; long _ddMods;
}
- (instancetype)initWithFolder:(NSString *)folder display:(NSString *)display host:(UIView *)host area:(CGRect)area {
    _displayKey = [display copy]; _host = host; _areaGiven = area;   // (before the desktop's own start-up: that already measures and lists)
    if (!(self = [super initWithFolder:folder])) return nil;
    NSMutableDictionary *rec = DDRecord(_displayKey, NO);
    _places = [NSMutableDictionary dictionaryWithDictionary:rec[@"items"] ?: @{}];   // (this display's places: the iPad's own were only read, and are let go here)
    _hiddenNames = [NSMutableSet setWithSet:rec[@"hidden"] ?: [NSSet set]];
    _movedDrives = [NSMutableSet set];
    for (NSString *n in _places) if (MSBDVolIsNonFileKey(n.UTF8String)) [_movedDrives addObject:n];
    self.autoresizingMask = UIViewAutoresizingNone;
    _list = host;
    self.frame = host.bounds;
    [host addSubview:self];
    [self dm_volumesChanged];   // (the drives again, with this display's own hidden names and places)
    return self;
}
// ---- where it is: the display's holder, its free area given by the display's desktop ----
- (void)dm_tick {}
- (void)dm_followPage { UIView *h = _host; if (h && !CGRectEqualToRect(self.frame, h.bounds)) self.frame = h.bounds; }
- (NSArray<NSValue *> *)dm_occupied { return @[]; }                                           // (no app icons or widgets there)
- (NSArray<NSValue *> *)dm_occupiedIn:(UIView *)list into:(UIView *)space { return @[]; }
- (CGRect)dm_areaBeforeStrip {
    CGRect a = CGRectIntersection(CGRectInset(_areaGiven, 6.0, 4.0), self.bounds);
    return CGRectIsNull(a) || a.size.height < 100.0 ? CGRectInset(self.bounds, 6.0, 30.0) : a;
}
- (CGRect)dm_area { return [self dm_areaBeforeStrip]; }
- (CGRect)dm_placesArea:(CGRect)a { return a; }
- (BOOL)dm_pageShowing { return self.window != nil && _host != nil; }
- (void)dd_setArea:(CGRect)area {
    if (CGRectEqualToRect(area, _areaGiven)) return;
    _areaGiven = area;
    [self dm_followPage];
    [self dm_placeAgain];
}
// The look: the iPad's desktop's own (Settings' Icon Size, the names' font and colours), so both desktops show one icon the same way.
- (void)dm_measure {
    DMDesktop *ipad = gDesktop;
    if (ipad == (DMDesktop *)self) ipad = nil;   // (and none yet right after a start with the display connected: this desktop can be up first)
    CGFloat side = ipad ? ipad->_side : 0;
    _side = side > 20.0 ? side : (gDesktopIconSize > 20.0 ? gDesktopIconSize : (_side > 20.0 ? _side : 60.0));
    _font = (ipad ? ipad->_font : nil) ?: _font ?: [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    _textColor = (ipad ? ipad->_textColor : nil) ?: _textColor ?: [UIColor whiteColor];
    _shadowColor = (ipad ? ipad->_shadowColor : nil) ?: _shadowColor ?: [UIColor colorWithWhite:0 alpha:0.5];
    double cw = 0, ch = 0; MSBDDesktopIconCell(_side, _font.lineHeight, &cw, &ch);
    _cellW = cw; _cellH = ch;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    DDSharpen(self, MSBDDeskScale());
}
// ---- what it keeps: its display's record, never the iPad's ----
- (void)dm_savePlaces {
    NSMutableDictionary *rec = DDRecord(_displayKey, YES);
    NSMutableDictionary *items = rec[@"items"], *home = rec[@"home"];
    if (!_folderMissing && !_listFailed && _items && CACurrentMediaTime() - gDDAddedAt > 2.0) {   // (gone from the Desktop folder: no longer this display's, as the iPad forgets an icon that went)
        NSSet *names = [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]];
        for (NSString *n in [items allKeys]) if (!MSBDVolIsNonFileKey(n.UTF8String) && ![names containsObject:n]) { [items removeObjectForKey:n]; [home removeObjectForKey:n]; [_places removeObjectForKey:n]; }
    }
    for (NSString *n in [items allKeys]) if (MSBDVolIsNonFileKey(n.UTF8String) && ![_movedDrives containsObject:n]) [items removeObjectForKey:n];
    for (NSString *n in _places) {
        NSArray *p = _places[n];
        if (MSBDVolIsNonFileKey(n.UTF8String) ? [_movedDrives containsObject:n] : items[n] != nil) items[n] = p;   // (placing an icon never makes it this display's: the record does)
    }
    DDRecordWrite(_displayKey);
}
- (void)dm_saveNames {
    DDRecord(_displayKey, YES)[@"hidden"] = [NSMutableSet setWithSet:_hiddenNames ?: [NSSet set]];
    DDRecordWrite(_displayKey);
}
// ---- its sticky notes: the ones that name this display ----
- (NSArray<NSDictionary *> *)dm_noteOwn {
    NSMutableArray *mine = [NSMutableArray array];
    for (NSDictionary *e in gNotes) if (MSBDTVDeskNoteOn(e, _displayKey)) [mine addObject:e];
    return mine;
}
- (void)dm_noteStampNew:(NSMutableDictionary *)e { e[@MSBD_TVDESK_NOTE_KEY] = _displayKey; }
- (void)dm_notePagesTick {}    // (the Home Screen's pages are the iPad's)
- (void)dm_noteReadPages {}
// ---- the keys: a flag here; SpringBoard's keyboard focus only while something is typed in (MSBDDisplayDesktopFocus) ----
- (void)dm_setHasKeys:(BOOL)has { _hasKeys = has; }
// ---- typing there: the same field and the same editor, in this desktop's holder. On iPadOS 16 and 17 with Stage Manager iPadOS types into them
//      (SceneDesktop.h, SDTypes); elsewhere the text comes key by key (-dd_key:...), as the display's Spotlight is typed in -- SpringBoard's typing
//      does not reach a window on that display there ----
- (void)dd_typingBegins {
    DMDesktop *ipad = gDesktop;
    if (ipad && ipad != self && [ipad dm_typingNow]) [ipad dm_typingEnd:@"typing began on a display"];
    if (ipad && ipad != self) { [ipad dm_select:@[]]; [ipad dm_setHasKeys:NO]; }   // (one desktop has the selection and the keys)
}
- (void)dm_beginRename:(NSString *)path {
    [self dd_typingBegins];
    BOOL was = gDDTyping; gDDTyping = YES;   // (the typing helpers answer for this display; a typing ended inside leaves that as it was)
    @try { [super dm_beginRename:path]; } @finally { gDDTyping = was; }
    UITextField *tf = _renameField;
    if (!tf) return;
    NSString *name = tf.text ?: @"";
    DMDesktopItemView *v = _views[path.lastPathComponent];
    BOOL ext = !v.item.dir && name.pathExtension.length && name.stringByDeletingPathExtension.length;
    _ddStem = ext ? name.stringByDeletingPathExtension : name; _ddExt = ext ? [@"." stringByAppendingString:name.pathExtension] : @""; _ddFresh = YES;
    if (self.window && !self.window.isKeyWindow) [self.window makeKeyWindow];
    [tf becomeFirstResponder];
    DDSharpen(tf, MSBDDeskScale());
    DMLog([NSString stringWithFormat:@"[desktop] a name is edited on the display (first responder %d)", tf.isFirstResponder]);
}
- (void)dm_endRename:(BOOL)commit {
    if (!_renameField) return;
    NSString *left = _renameField.text ?: @"";
    if (commit && (!left.length || [left isEqualToString:_ddExt ?: @""])) commit = NO;   // (nothing left of the name: the old one stays)
    BOOL was = gDDTyping; gDDTyping = YES;
    @try { [super dm_endRename:commit]; } @finally { gDDTyping = was; }
    _ddStem = nil; _ddExt = nil;
}
- (void)dm_noteBegin:(DMNoteView *)nv at:(CGPoint)sp {
    [self dd_typingBegins];
    BOOL was = gDDTyping; gDDTyping = YES;
    @try { [super dm_noteBegin:nv at:sp]; } @finally { gDDTyping = was; }
    DMNoteEditor *ed = _notes.editor;
    if (!ed) return;
    if (self.window && !self.window.isKeyWindow) [self.window makeKeyWindow];
    [ed.textView becomeFirstResponder];
    DDSharpen(ed, MSBDDeskScale());
}
- (void)dm_noteEnd:(NSString *)why {
    if (!_notes.editor) return;
    BOOL was = gDDTyping; gDDTyping = YES;
    @try { [super dm_noteEnd:why]; } @finally { gDDTyping = was; }
}
// A key of the hardware keyboard while the display's cursor is there. YES: it was this desktop's.
- (BOOL)dd_key:(long)code mods:(long)mods down:(BOOL)down typed:(NSString *)typed {
    BOOL printable = typed.length && [typed characterAtIndex:0] >= 32 && [typed characterAtIndex:0] != 127 && ![typed hasPrefix:@"UIKeyInput"];
    BOOL all = code == 4 && (mods & UIKeyModifierCommand) && !(mods & (UIKeyModifierControl | UIKeyModifierAlternate | UIKeyModifierShift));   // (Command-A: all of the name or the text, the next key replaces it)
    UITextField *tf = _renameField;
    if (tf) {
        NSString *now = tf.text ?: @"";
        if (![now isEqualToString:[_ddStem ?: @"" stringByAppendingString:_ddExt ?: @""]]) {   // (iPadOS typed into it, with the keys or its on-screen keyboard: on from there)
            if (_ddExt.length && [now hasSuffix:_ddExt]) _ddStem = [now substringToIndex:now.length - _ddExt.length]; else { _ddStem = now; _ddExt = @""; }
            _ddFresh = NO;
        }
        if (all) {
            UITextPosition *from = tf.beginningOfDocument, *to = [tf positionFromPosition:from offset:(NSInteger)_ddStem.length];
            if (down && to) { _ddFresh = YES; tf.selectedTextRange = [tf textRangeFromPosition:from toPosition:to]; }
            return YES;
        }
        if (mods & (UIKeyModifierCommand | UIKeyModifierControl)) return NO;
        if (!down) return YES;
        if (code == 41) { [self dm_endRename:NO]; return YES; }                  // Esc: the old name
        if (code == 40 || code == 88) { [self dm_endRename:YES]; return YES; }   // Return / Enter
        NSString *stem = _ddStem ?: @"";
        if (code == 42) stem = _ddFresh || !stem.length ? @"" : [stem substringToIndex:[stem rangeOfComposedCharacterSequenceAtIndex:stem.length - 1].location];   // Delete
        else if (code == 76 && _ddFresh) stem = @"";   // (forward Delete: the selected name; after the last letter there is nothing to take)
        else if (printable && ![typed containsString:@"/"] && ![typed containsString:@":"]) stem = _ddFresh ? typed : [stem stringByAppendingString:typed];   // (the name was selected: the first key replaces it, as on a Mac)
        else return YES;
        if ([stem stringByAppendingString:_ddExt ?: @""].length > MSBD_TVDESK_NAME_MAX) return YES;
        _ddFresh = NO; _ddStem = stem;
        tf.text = [stem stringByAppendingString:_ddExt ?: @""];
        UITextPosition *at = [tf positionFromPosition:tf.beginningOfDocument offset:(NSInteger)stem.length];
        if (at) tf.selectedTextRange = [tf textRangeFromPosition:at toPosition:at];
        [self dm_fitRenameField];
        return YES;
    }
    DMNoteEditor *ed = _notes.editor;
    if (ed) {
        UITextView *tv = ed.textView;
        NSString *text = tv.text ?: @"", *next = nil;
        if (all) { if (down) tv.selectedRange = NSMakeRange(0, text.length); return YES; }
        if (mods & (UIKeyModifierCommand | UIKeyModifierControl)) return NO;
        if (!down) return YES;
        if (code == 41) { [self dm_noteEnd:@"Esc"]; return YES; }
        BOOL whole = text.length && NSEqualRanges(tv.selectedRange, NSMakeRange(0, text.length));   // (all of it is selected: a key replaces it. Else typing goes on at the end)
        if (whole && (code == 42 || code == 76)) next = @"";
        else if (whole && (code == 40 || code == 88 || printable)) next = printable && code != 40 && code != 88 ? typed : @"\n";
        else if (code == 42) next = text.length ? [text substringToIndex:[text rangeOfComposedCharacterSequenceAtIndex:text.length - 1].location] : nil;
        else if (code == 40 || code == 88) next = [text stringByAppendingString:@"\n"];
        else if (printable) next = [text stringByAppendingString:typed];
        if (!next || next.length > MSBD_NOTE_TEXT_MAX) return YES;
        tv.text = next;
        tv.selectedRange = NSMakeRange(next.length, 0);
        [tv scrollRangeToVisible:tv.selectedRange];
        [self textViewDidChange:tv];   // (kept and saved as a typed text is)
        return YES;
    }
    if (!_hasKeys || !down) return NO;
    // The desktop's own keys, as on the iPad: Space, Return, the arrows, Command-O, Command-Delete, Command-A, Esc ...
    DMDisplayKey *key = [DMDisplayKey new];
    key.keyCode = code; key.modifierFlags = mods; key.characters = typed ?: @""; key.charactersIgnoringModifiers = typed ?: @"";
    return [self dm_handleKey:(UIKey *)(id)key];
}
// ---- the display's cursor: a click, a right click, a press that moves ----
// The note typed in there: which part of it a point is on (a grip or its top bar; nil: its text), where it goes while that part is pulled, and what is
// kept at the let go -- the rules of -dm_noteMove: and -dm_noteResize:, without a page's app icons to keep clear of. The typing goes on.
- (UIView *)dd_editorPartAt:(CGPoint)p {
    DMNoteEditor *ed = _notes.editor;
    if (!ed.superview) return nil;
    for (UIView *part in @[ed.gripL, ed.gripR, ed.band]) if (!part.hidden && CGRectContainsPoint([self convertRect:part.bounds fromView:part], p)) return part;
    return nil;
}
- (void)dd_editorTo:(CGPoint)p {
    DMNoteEditor *ed = _notes.editor; UIView *host = ed.superview;
    if (!host) return;
    CGPoint a = [host convertPoint:_ddGrab fromView:self], b = [host convertPoint:p fromView:self], d = CGPointMake(b.x - a.x, b.y - a.y);
    CGRect desk = [host convertRect:[self dm_area] fromView:self], was = _notes.resizeStart;
    CGRect f = _ddPart < 0 ? CGRectOffset(was, d.x, d.y) : DMNativeResized(was, d, _ddPart, CGSizeMake(MSBD_NOTE_MIN_W, MSBD_NOTE_MIN_H), desk, YES);
    DMStickySetFrame(ed, MSBDStickyClampInside(f, desk), "the display's editor pulled");
}
- (void)dd_editorDone {
    DMNoteEditor *ed = _notes.editor; NSMutableDictionary *e = DMStickyEntry(ed.noteId);
    _notes.resizing = NO;
    if (!e || !ed.superview) return;
    CGRect mine = [self convertRect:ed.frame fromView:ed.superview];
    NSArray *c = [self dm_fractionFor:CGPointMake(CGRectGetMidX(mine), CGRectGetMidY(mine)) area:[self dm_area]];
    e[@"x"] = c[0]; e[@"y"] = c[1];
    if (_ddPart >= 0) { e[@"w"] = @(mine.size.width); e[@"h"] = @(mine.size.height); }
    DMStickyChanged(0.3);
    DMLog([NSString stringWithFormat:@"[notes] note %@ %@ on the display while typed in", MSBDStickyShortId(ed.noteId), _ddPart < 0 ? @"moved" : @"resized"]);
    [self dm_placeAgain]; [self layoutIfNeeded];
}
// 0 nothing of the desktop's there, 1 an icon, 2 a sticky note, 3 a name or a note being typed in.
- (int)dd_hit:(CGPoint)p {
    if (_renameField && CGRectContainsPoint(CGRectInset([self convertRect:_renameField.bounds fromView:_renameField], -4, -4), p)) return 3;
    if (_notes.editor && [_notes.editor pointInside:[_notes.editor convertPoint:p fromView:self] withEvent:nil]) return 3;   // (its grips stand out of it)
    if ([self dm_viewAt:p]) return 1;
    return [self dm_noteHitAt:p] ? 2 : 0;
}
- (void)dd_elsewhere:(NSString *)why {   // (a click that is not this desktop's: the typing ends, the selection goes -- as a touch elsewhere does on the iPad)
    [self dm_endRename:YES];
    [self dm_noteEnd:why];
    if (_sel.count) [self dm_select:@[]];
    _hasKeys = NO;
}
- (void)dd_click:(CGPoint)p mods:(long)mods {
    int hit = [self dd_hit:p];
    if (hit == 3) return;   // (in the field or the note typed in: the typing goes on)
    DMDesktop *ipad = gDesktop;
    if (ipad && ipad != self) { [ipad dm_select:@[]]; [ipad dm_setHasKeys:NO]; }
    if (hit == 1) { [self dm_noteEnd:@"a click on an icon"]; [self dm_clickOn:[self dm_viewAt:p] flags:(UIKeyModifierFlags)mods pointer:YES]; return; }
    [self dm_endRename:YES];
    if (hit == 2) {
        DMNoteView *nv = (DMNoteView *)[self dm_noteHitAt:p];
        if (_sel.count) [self dm_select:@[]];
        if (MSBDStickyOnBar(nv.frame, [nv.superview convertPoint:p fromView:self])) { [self dm_noteEnd:@"a click on a note's bar"]; [nv.superview bringSubviewToFront:nv]; return; }
        [self dm_noteBegin:nv at:[self dm_screen:p]];
        return;
    }
    [self dm_noteEnd:@"a click on the desktop"];
    if (_sel.count) [self dm_select:@[]];
    _hasKeys = YES;
}
// (A row of the iPad's menus, by its identifier: its title is in the iPad's language.)
static BOOL MSBDMenuRowIs(UIMenuElement *r, NSString *identifier) { return [r isKindOfClass:[UIAction class]] && [((UIAction *)r).identifier isEqualToString:identifier]; }
- (UIMenu *)dd_noteMenu:(DMNoteView *)nv {   // (the note's own menu, without what needs the iPad -- its name's field --, and with the way back to the iPad)
    UIMenu *base = [self dm_noteMenuFor:nv];
    if (!base) return nil;
    NSMutableArray *groups = [NSMutableArray array];
    for (UIMenuElement *g in base.children) {
        if (![g isKindOfClass:[UIMenu class]]) { [groups addObject:g]; continue; }
        NSMutableArray *rows = [NSMutableArray array];
        for (UIMenuElement *r in ((UIMenu *)g).children) if (!MSBDMenuRowIs(r, kMSBDRowNoteRename)) [rows addObject:r];
        if (rows.count) [groups addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:rows]];
    }
    NSString *noteId = nv.noteId;
    UIAction *back = [UIAction actionWithTitle:@"Move to iPad" image:[UIImage systemImageNamed:@"ipad"] identifier:nil handler:^(UIAction *a) { DDNoteToIPad(noteId); }];
    [groups insertObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[back]] atIndex:MIN((NSUInteger)1, groups.count)];
    return [UIMenu menuWithTitle:@"" children:groups];
}
- (void)dd_menu:(CGPoint)p {
    if ([self dd_hit:p] == 3) return;
    DMDesktop *ipad = gDesktop;
    if (ipad && ipad != self) { [ipad dm_select:@[]]; [ipad dm_setHasKeys:NO]; }
    [self dm_endRename:YES];
    [self dm_noteEnd:@"a menu"];
    CGPoint sp = [self dm_screen:p];
    DMDesktopItemView *v = [self dm_viewAt:p];
    DMNoteView *nv = v ? nil : (DMNoteView *)[self dm_noteHitAt:p];
    UIMenu *menu = nil;
    if (v) { if (![_sel containsObject:v.item.path]) [self dm_select:@[v.item.path]]; _hasKeys = YES; menu = [self dm_menuFor:v at:sp]; }
    else if ([nv isKindOfClass:[DMNoteView class]]) { if (_sel.count) [self dm_select:@[]]; menu = [self dd_noteMenu:nv]; }
    else { if (_sel.count) [self dm_select:@[]]; _hasKeys = YES; menu = [self dm_menuFor:nil at:sp]; }
    UIView *host = (UIView *)MSBDCoreExtMenuWindowFor(self) ?: DMMenuHost();
    if (!menu || !host) return;
    DMLog([NSString stringWithFormat:@"[desktop] secondary click on the display: %@ menu", v ? @"an icon's" : nv ? @"a note's" : @"the desktop's"]);
    DMFinderShowMenuIn(host, menu, sp);
}
// A press that moves. On an icon: the selection moves with the cursor (this desktop only, for now). On a note: the note. On the empty desktop: the
// selection rectangle. On the note typed in: its bar moves it, a grip resizes it. NO: the press is not this desktop's (in a name or a text typed in).
- (BOOL)dd_press:(CGPoint)p mods:(long)mods {
    _ddDrag = 0;
    int hit = [self dd_hit:p];
    if (hit == 3) {
        UIView *part = [self dd_editorPartAt:p];
        if (!part) return NO;
        _ddPart = part == _notes.editor.band ? -1 : (int)part.tag; _ddGrab = p; _ddDrag = 4;
        _notes.resizeStart = _notes.editor.frame; _notes.resizing = YES;
        return YES;
    }
    [self dm_endRename:YES];
    if (hit == 1) {
        [self dm_noteEnd:@"an icon is moved"];
        DMDesktopItemView *v = [self dm_viewAt:p];
        if (![_sel containsObject:v.item.path]) [self dm_select:@[v.item.path]];
        NSMutableArray<DMDesktopItemView *> *views = [NSMutableArray array]; NSMutableArray<NSValue *> *start = [NSMutableArray array];
        for (DMFinderItem *it in [self dm_selectedItems]) { DMDesktopItemView *x = _views[it.name]; if (x) { [views addObject:x]; [start addObject:[NSValue valueWithCGPoint:x.center]]; [self bringSubviewToFront:x]; } }
        if (!views.count) return NO;
        _dragViews = views; _ddStart = start; _ddGrab = p; _ddDrag = 1; _hasKeys = YES; _ddMods = mods;
        UIView *lift = MSBDDeskDragHolder();   // (in hand they ride in front of this display's windows: never under one, as on a Mac)
        if (lift) for (DMDesktopItemView *x in views) { CGPoint c = [lift convertPoint:x.center fromView:self]; [lift addSubview:x]; x.center = c; }
        return YES;
    }
    if (hit == 2) {
        DMNoteView *nv = (DMNoteView *)[self dm_noteHitAt:p];
        [self dm_noteEnd:@"a note is moved"];
        nv = _notes.views[nv.noteId ?: @""];
        if (!nv) return NO;
        [nv.superview bringSubviewToFront:nv];
        _notes.dragging = nv; _ddNote = nv; _ddNoteOff = CGPointMake(p.x - nv.center.x, p.y - nv.center.y); _ddDrag = 2;
        return YES;
    }
    [self dm_noteEnd:@"a selection is drawn"];
    [self dm_bandBeginAt:p add:(mods & (UIKeyModifierCommand | UIKeyModifierShift)) != 0];
    _ddDrag = 3;
    return YES;
}
// The folder icon there that what is in hand would go into (nil: none, or a window lies over it), and its look while it is under the cursor.
- (DMDesktopItemView *)dd_folderUnder:(CGPoint)p {
    if (_ddDrag != 1 || MSBDDeskDragOver([self dm_screen:p], NULL) != 2) return nil;
    for (DMDesktopItemView *v in _dragViews) if (MSBDVolIsNonFileKey(v.item.name.UTF8String)) return nil;   // (a drive goes into no folder)
    for (UIView *u in self.subviews.reverseObjectEnumerator) {
        if (![u isKindOfClass:[DMDesktopItemView class]] || u.hidden || !CGRectContainsPoint(u.frame, p) || [_dragViews indexOfObjectIdenticalTo:(DMDesktopItemView *)u] != NSNotFound) continue;
        DMFinderItem *it = ((DMDesktopItemView *)u).item;
        return it.dir && !it.locked && !it.package && ![it.name hasSuffix:@".app"] && !MSBDVolIsNonFileKey(it.name.UTF8String) ? (DMDesktopItemView *)u : nil;
    }
    return nil;
}
- (void)dd_lightFolder:(DMDesktopItemView *)v {
    DMDesktopItemView *was = _ddInto;
    if (was == v) return;
    _ddInto = v; [was dm_setDropHover:NO]; [v dm_setDropHover:YES];
}
- (void)dd_drag:(CGPoint)p {
    if (_ddDrag == 1) {
        [self dd_lightFolder:[self dd_folderUnder:p]];
        CGFloat dx = p.x - _ddGrab.x, dy = p.y - _ddGrab.y;
        for (NSUInteger i = 0; i < _dragViews.count && i < _ddStart.count; i++) {
            CGPoint c = _ddStart[i].CGPointValue; DMDesktopItemView *v = _dragViews[i];
            c = CGPointMake(c.x + dx, c.y + dy);
            v.center = (v.superview && v.superview != self) ? [v.superview convertPoint:c fromView:self] : c;
        }
    } else if (_ddDrag == 2) {
        DMNoteView *nv = _ddNote; CGRect a = [self dm_area];
        if (nv) nv.center = CGPointMake(MAX(CGRectGetMinX(a) + nv.bounds.size.width / 2, MIN(CGRectGetMaxX(a) - nv.bounds.size.width / 2, p.x - _ddNoteOff.x)),
                                        MAX(CGRectGetMinY(a) + nv.bounds.size.height / 2, MIN(CGRectGetMaxY(a) - nv.bounds.size.height / 2, p.y - _ddNoteOff.y)));
    } else if (_ddDrag == 3) [self dm_bandTo:p];
    else if (_ddDrag == 4) [self dd_editorTo:p];
}
- (void)dd_release:(CGPoint)p {
    DMDesktopItemView *into = [self dd_folderUnder:p]; [self dd_lightFolder:nil];
    int was = _ddDrag; _ddDrag = 0;
    if (was == 1) {
        NSArray<DMDesktopItemView *> *views = _dragViews; _dragViews = nil; _ddStart = nil;
        for (DMDesktopItemView *v in views) if (v.superview && v.superview != self) { CGPoint c = [self convertPoint:v.center fromView:v.superview]; [self addSubview:v]; v.center = c; }   // (out of hand: the desktop's again)
        NSMutableArray<DMFinderItem *> *files = [NSMutableArray array];
        for (DMDesktopItemView *v in views) if (v.item && !MSBDVolIsNonFileKey(v.item.name.UTF8String)) [files addObject:v.item];
        if (files.count == views.count && MSBDDisplayWinTakeItems(files, [self dm_screen:p], (_ddMods & UIKeyModifierAlternate) != 0)) {
            // (let go over a Finder window there: into its folder by Finder's rules; what stays -- a copy's original, a refused item -- is back in its place)
            _placeDirty = YES;
            MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionAllowUserInteraction, ^{ [self setNeedsLayout]; [self layoutIfNeeded]; }, nil);
            DMLog([NSString stringWithFormat:@"[desktop] %lu icon(s) let go over a Finder window on the display", (unsigned long)views.count]);
            return;
        }
        if (into && files.count) {   // (let go on a folder's icon: into it, by the same rules)
            MSBDDisplayDropOntoFolder(files, into.item.path, (_ddMods & UIKeyModifierAlternate) != 0);
            _placeDirty = YES;
            MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionAllowUserInteraction, ^{ [self setNeedsLayout]; [self layoutIfNeeded]; }, nil);
            DMLog([NSString stringWithFormat:@"[desktop] %lu icon(s) let go on a folder of the display's desktop", (unsigned long)files.count]);
            return;
        }
        CGRect a = [self dm_area], pa = [self dm_placesArea:a];
        for (DMDesktopItemView *v in views) {   // (where it was let go is its place on this display, kept with the display)
            NSString *n = v.item.name; if (!n) continue;
            CGPoint c = CGPointMake(MAX(CGRectGetMinX(a), MIN(CGRectGetMaxX(a), v.center.x)), MAX(CGRectGetMinY(a), MIN(CGRectGetMaxY(a), v.center.y)));
            _places[n] = [self dm_fractionFor:c area:pa];
            if (MSBDVolIsNonFileKey(n.UTF8String)) [_movedDrives addObject:n];
        }
        [self dm_savePlaces];
        _placeDirty = YES;
        MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionAllowUserInteraction, ^{ [self setNeedsLayout]; [self layoutIfNeeded]; }, nil);   // (each into its spot: never over another icon)
        DMLog([NSString stringWithFormat:@"[desktop] %lu icon(s) moved on the display", (unsigned long)views.count]);
    } else if (was == 2) {
        DMNoteView *nv = _ddNote; _ddNote = nil; _notes.dragging = nil;
        NSMutableDictionary *e = nv ? DMStickyEntry(nv.noteId) : nil;
        if (e) {
            CGRect a = [self dm_area];
            NSArray *c = [self dm_fractionFor:nv.center area:a];
            e[@"x"] = c[0]; e[@"y"] = c[1];
            [gNotes removeObjectIdenticalTo:e]; [gNotes addObject:e];   // (moved: on top)
            DMStickyChanged(0.3);
            [self dm_placeAgain];
        }
    } else if (was == 3) [self dm_bandEnd];
    else if (was == 4) [self dd_editorDone];
}
// A press that is cut off (the pointer is taken back to the iPad, the iPad locks): nothing was let go, so nothing is moved and nothing is written.
// What was in hand springs back to the place it has.
- (void)dd_dragCancel {
    [self dd_lightFolder:nil];
    int was = _ddDrag; _ddDrag = 0;
    if (!was) return;
    if (was == 3) { [self dm_bandEnd]; return; }
    if (was == 4) { _notes.resizing = NO; if (_notes.editor) DMStickySetFrame(_notes.editor, _notes.resizeStart, "the display's editor back"); return; }
    if (was == 1) {
        for (DMDesktopItemView *v in _dragViews) if (v.superview && v.superview != self) { CGPoint c = [self convertPoint:v.center fromView:v.superview]; [self addSubview:v]; v.center = c; }
        _dragViews = nil; _ddStart = nil;
    } else { _ddNote = nil; _notes.dragging = nil; }
    _placeDirty = YES;
    MSBAnimateSpring(kMSBDSpringPlace, 0, UIViewAnimationOptionAllowUserInteraction, ^{ [self setNeedsLayout]; [self layoutIfNeeded]; }, nil);
    DMLog(@"[desktop] a drag on the display was cut off: what it held is back in its place");
}
// ---- what is made from here is this display's ----
- (void)dd_claimNext:(NSInteger)n at:(CGPoint)selfPoint {
    gDDMadeAt = CACurrentMediaTime(); gDDMadeLeft = n;
    gDDMadePlace = [self dm_fractionFor:selfPoint area:[self dm_placesArea:[self dm_area]]];
}
- (void)dm_newFolderAt:(CGPoint)sp { [self dd_claimNext:1 at:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]]; [super dm_newFolderAt:sp]; }
- (void)dm_newTextFileAt:(CGPoint)sp { [self dd_claimNext:1 at:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]]; [super dm_newTextFileAt:sp]; }
- (void)dm_duplicate:(NSArray<DMFinderItem *> *)items {
    DMDesktopItemView *v = _views[items.firstObject.name];
    [self dd_claimNext:(NSInteger)items.count at:v ? v.center : CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds))];
    [super dm_duplicate:items];
}
// A drop on this desktop (a drag out of a Finder window on the display): what comes into the desktop's folder here is this display's, where it was
// let go; an icon of the iPad's desktop let go here changes its desktop -- the file stays where it is.
- (void)dm_takeDrop:(DMFDrag *)d at:(CGPoint)sp into:(NSString *)dest ontoFolder:(BOOL)ontoFolder {
    CGPoint p = [self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    if (!ontoFolder) {
        NSString *real = DMFinderReal(self.folder);
        NSMutableArray<DMFinderItem *> *ipads = [NSMutableArray array];
        BOOL allInFolder = d.items.count > 0;
        for (DMFinderItem *it in d.items) {
            if (MSBDVolIsNonFileKey(it.name.UTF8String) || ![DMFinderReal(it.path.stringByDeletingLastPathComponent) isEqualToString:real]) { allInFolder = NO; break; }
            if (!_views[it.name]) [ipads addObject:it];
        }
        if (allInFolder && ipads.count && !DMFDCopies(d, dest)) {
            NSArray *place = [self dm_fractionFor:p area:[self dm_area]];
            DMFDFinish(d, YES);
            DDMoveItems(ipads, YES);
            for (DMFinderItem *it in ipads) if (DDOwnerOf(it.name)) _places[it.name] = place;   // (where it was let go, not where it lay on the iPad)
            [self dm_savePlaces];
            [self dm_placeAgain];
            DMLog([NSString stringWithFormat:@"[desktop] %lu icon(s) of the iPad's desktop let go on the display: that display's now", (unsigned long)ipads.count]);
            return;
        }
        [self dd_claimNext:(NSInteger)d.items.count at:p];
    }
    [super dm_takeDrop:d at:sp into:dest ontoFolder:ontoFolder];
}
// Clean Up gives every icon its spot, the drives too: their spots are kept with this display from then on, as after a move by hand.
- (void)dm_cleanUp {
    for (NSString *n in _views) if (MSBDVolIsNonFileKey(n.UTF8String)) [_movedDrives addObject:n];
    [super dm_cleanUp];
}
@end

// ---- one desktop per icon (asked by -dm_setItems: of both desktops, before anything else is done with a listing) ----
static NSArray<DMFinderItem *> *MSBDDisplayDesktopLeaveOut(DMDesktop *asks, NSArray<DMFinderItem *> *items, NSDictionary *inodes) {
    DMDisplayDesktop *dd = gDisplayDesk; DMDesktop *ipad = gDesktop;
    BOOL forDisplay = dd && asks == (DMDesktop *)dd;
    if (!forDisplay && asks != ipad) return items;
    DDRecordsLoad();
    NSString *up = dd ? dd->_displayKey : nil;
    if (!gDDRecords.count && !(dd && gDDMadeLeft > 0)) return forDisplay ? @[] : items;   // (no display keeps anything: every icon is the iPad's)
    NSMutableSet<NSString *> *dirty = [NSMutableSet set];
    NSSet *names = [NSSet setWithArray:[items valueForKey:@"name"] ?: @[]];
    if (dd && dd->_inodes.count) {   // (a rename, wherever it was made: the same file under a new name stays this display's)
        NSMutableDictionary *rec = gDDRecords[up], *owned = rec[@"items"], *gone = nil;
        for (NSString *old in [owned allKeys]) if (!MSBDVolIsNonFileKey(old.UTF8String) && ![names containsObject:old] && dd->_inodes[old]) { if (!gone) gone = [NSMutableDictionary dictionary]; gone[dd->_inodes[old]] = old; }
        BOOL ipadPlace = NO, ipadName = NO;
        if (gone) for (DMFinderItem *it in items) {
            NSNumber *ino = inodes[it.name]; NSString *old = ino ? gone[ino] : nil;
            if (!old || DDOwnerOf(it.name) || !MSBDTVDeskCanOwn(it.name.UTF8String)) continue;
            owned[it.name] = owned[old]; [owned removeObjectForKey:old];
            if (rec[@"home"][old]) { rec[@"home"][it.name] = rec[@"home"][old]; [rec[@"home"] removeObjectForKey:old]; }
            if ([rec[@"hidden"] containsObject:old]) { [rec[@"hidden"] removeObject:old]; [rec[@"hidden"] addObject:it.name]; }
            // (what the iPad keeps for it goes with the new name)
            if (ipad && ipad->_places[old] && !ipad->_places[it.name]) { ipad->_places[it.name] = ipad->_places[old]; [ipad->_places removeObjectForKey:old]; ipadPlace = YES; }
            if (ipad && [ipad->_hiddenNames containsObject:old]) { [ipad->_hiddenNames removeObject:old]; [ipad->_hiddenNames addObject:it.name]; ipadName = YES; }
            [gone removeObjectForKey:ino]; [dirty addObject:up];
            DMLog(@"[desktop] a renamed icon stays on its display");
        }
        if (ipadPlace) [ipad dm_savePlaces];
        if (ipadName) [ipad dm_saveNames];
    }
    if (dd && gDDMadeLeft > 0 && ipad && ipad->_items) {   // (made from the display a moment ago: that display's, before either desktop shows it)
        CFTimeInterval now = CACurrentMediaTime();
        NSSet *ipadKnows = [NSSet setWithArray:[ipad->_items valueForKey:@"name"] ?: @[]];
        NSMutableDictionary *rec = DDRecord(up, YES);
        for (DMFinderItem *it in items) {
            if (gDDMadeLeft <= 0 || [rec[@"items"] count] >= MSBD_TVDESK_MAX) break;
            if (!MSBDTVDeskCanOwn(it.name.UTF8String) || DDOwnerOf(it.name)) continue;
            if (!MSBDTVDeskClaimsNew(now, gDDMadeAt, [ipadKnows containsObject:it.name], dd->_views[it.name] != nil)) continue;
            rec[@"items"][it.name] = gDDMadePlace ?: @[@0.5, @0.5];
            gDDMadeLeft--; gDDAddedAt = now; [dirty addObject:up];
            DMLog(@"[desktop] an item made from the display is that display's");
        }
    }
    NSMutableArray<DMFinderItem *> *out = [NSMutableArray arrayWithCapacity:items.count];
    NSSet *ipadHad = !forDisplay && ipad->_items ? [NSSet setWithArray:[ipad->_items valueForKey:@"name"] ?: @[]] : nil;
    BOOL namesChanged = NO;
    for (DMFinderItem *it in items) {
        NSString *owner = DDOwnerOf(it.name);
        BOOL ownerUp = owner && up && [owner isEqualToString:up];
        if (MSBDTVDeskItemShows(owner.UTF8String, ownerUp, forDisplay ? up.UTF8String : NULL)) [out addObject:it];
        if (forDisplay || !owner) continue;
        NSMutableDictionary *rec = gDDRecords[owner];
        NSArray *p = ipad->_places[it.name];
        if (ownerUp) {   // (it leaves the iPad's desktop: where it was there is kept with the display too)
            if (p.count == 2 && ![rec[@"home"][it.name] isEqual:p]) { rec[@"home"][it.name] = p; [dirty addObject:owner]; }
        } else if (ipadHad && ![ipadHad containsObject:it.name]) {   // (it is back -- the display went --: where it was on the iPad, its own Hide Name too)
            NSArray *h = rec[@"home"][it.name];
            if (!p && h) ipad->_places[it.name] = h;
            BOOL hid = [rec[@"hidden"] containsObject:it.name];   // (as it was chosen last, on that display)
            if (hid != [ipad->_hiddenNames containsObject:it.name]) { if (hid) [ipad->_hiddenNames addObject:it.name]; else [ipad->_hiddenNames removeObject:it.name]; namesChanged = YES; }
        }
    }
    if (namesChanged) [ipad dm_saveNames];
    for (NSString *d in dirty) DDRecordWrite(d);
    return out;
}
static void DDRelistBoth(void) { [gDisplayDesk dm_list]; [gDesktop dm_list]; }
// What an operation of Finder's made (New Folder, New Text File, Duplicate): the display's when it was asked from there. YES: the display's
// desktop selects and names it.
static BOOL MSBDDisplayDesktopMade(NSArray<NSString *> *paths) {
    DMDisplayDesktop *dd = gDisplayDesk; DMDesktop *ipad = gDesktop;
    if (!dd || !paths.count || CACurrentMediaTime() - gDDMadeAt > MSBD_TVDESK_CLAIM_TIME + 3.0) return NO;
    NSString *up = dd->_displayKey; NSMutableDictionary *rec = DDRecord(up, YES);
    NSSet *ipadKnows = [NSSet setWithArray:(ipad ? [ipad->_items valueForKey:@"name"] : nil) ?: @[]];
    BOOL mine = NO, wrote = NO;
    for (NSString *path in paths) {
        NSString *n = path.lastPathComponent;
        if (![DMFinderReal(path.stringByDeletingLastPathComponent) isEqualToString:DMFinderReal(dd.folder)]) continue;
        if ([DDOwnerOf(n) isEqualToString:up]) { mine = YES; continue; }
        if (gDDMadeLeft <= 0 || !MSBDTVDeskCanOwn(n.UTF8String) || DDOwnerOf(n) || [ipadKnows containsObject:n] || [rec[@"items"] count] >= MSBD_TVDESK_MAX) continue;
        rec[@"items"][n] = gDDMadePlace ?: @[@0.5, @0.5];
        gDDMadeLeft--; gDDAddedAt = CACurrentMediaTime(); mine = YES; wrote = YES;
    }
    if (!mine) return NO;
    if (wrote) DDRecordWrite(up);
    [dd dm_made:paths];
    DDRelistBoth();
    return YES;
}
// Move to Display / Move to iPad: the icon changes its desktop, the file stays where it is.
static void DDMoveItems(NSArray<DMFinderItem *> *sel, BOOL toDisplay) {
    DMDisplayDesktop *dd = gDisplayDesk; DMDesktop *ipad = gDesktop;
    if (!dd || !ipad) return;
    NSString *up = dd->_displayKey; NSMutableDictionary *rec = DDRecord(up, YES);
    NSUInteger n = 0;
    for (DMFinderItem *it in sel) {
        NSString *name = it.name;
        if (!MSBDTVDeskCanOwn(name.UTF8String)) continue;
        if (toDisplay) {
            if ([rec[@"items"] count] >= MSBD_TVDESK_MAX) break;
            for (NSString *d in [gDDRecords allKeys]) if (![d isEqualToString:up] && gDDRecords[d][@"items"][name]) { [gDDRecords[d][@"items"] removeObjectForKey:name]; [gDDRecords[d][@"home"] removeObjectForKey:name]; [gDDRecords[d][@"hidden"] removeObject:name]; DDRecordWrite(d); }
            NSArray *p = ipad->_places[name];
            rec[@"items"][name] = p ?: @[@0.5, @0.5];   // (the same share of the desktop there; its nearest free spot)
            if (p) rec[@"home"][name] = p;
            if ([ipad->_hiddenNames containsObject:name]) { [rec[@"hidden"] addObject:name]; [dd->_hiddenNames addObject:name]; }
            dd->_places[name] = rec[@"items"][name];
        } else {
            if (!rec[@"items"][name]) continue;
            NSArray *h = rec[@"home"][name];
            BOOL hid = [rec[@"hidden"] containsObject:name];
            [rec[@"items"] removeObjectForKey:name]; [rec[@"home"] removeObjectForKey:name]; [rec[@"hidden"] removeObject:name];
            [dd->_places removeObjectForKey:name]; [dd->_hiddenNames removeObject:name];
            if (h && !ipad->_places[name]) ipad->_places[name] = h;
            if (hid != [ipad->_hiddenNames containsObject:name]) { if (hid) [ipad->_hiddenNames addObject:name]; else [ipad->_hiddenNames removeObject:name]; [ipad dm_saveNames]; }
        }
        n++;
    }
    if (!n) return;
    if (toDisplay) gDDAddedAt = CACurrentMediaTime();
    DDRecordWrite(up);
    [(toDisplay ? ipad : (DMDesktop *)dd) dm_select:@[]];
    DMLog([NSString stringWithFormat:@"[desktop] %lu icon(s) moved to the %@", (unsigned long)n, toDisplay ? @"display" : @"iPad"]);
    DDRelistBoth();
}
// A note that lives on a display comes to the iPad (its menu there, or the iPad's "Notes on Other Displays"): it keeps its share of the desktop.
static void DDNoteToIPad(NSString *noteId) {
    NSMutableDictionary *e = DMStickyEntry(noteId);
    if (!e || !MSBDTVDeskNoteDisplay(e)) return;
    DMDisplayDesktop *dd = gDisplayDesk;
    if (dd && [dd->_notes.editor.noteId isEqualToString:noteId]) [dd dm_noteEnd:@"the note moves to the iPad"];
    [e removeObjectForKey:@MSBD_TVDESK_NOTE_KEY];
    [gNotes removeObjectIdenticalTo:e]; [gNotes addObject:e];   // (on top there)
    DMStickyChanged(0);
    DMLog([NSString stringWithFormat:@"[notes] note %@ moved from its display to the iPad", MSBDStickyShortId(noteId)]);
    DMStickyStoreChangedForDesktop();
}
static void DDNoteTrash(NSString *noteId) {
    DMDisplayDesktop *dd = gDisplayDesk;
    if (dd && [dd->_notes.editor.noteId isEqualToString:noteId]) [dd dm_noteEnd:@"Move to Trash"];
    [gDesktop dm_noteTrash:noteId];
    DMStickyStoreChangedForDesktop();
}
// The rows about displays in a desktop's menu (-dm_menuFor:at:, either desktop).
static void MSBDDisplayDesktopMenuRows(DMDesktop *asks, DMDesktopItemView *v, NSArray<DMFinderItem *> *sel, __unused CGPoint sp, NSMutableArray *top, NSMutableArray *end) {
    DMDisplayDesktop *dd = gDisplayDesk;
    BOOL onDisplay = dd && asks == (DMDesktop *)dd;
    if (v) {
        if (!dd || (!onDisplay && asks != gDesktop)) return;
        NSMutableArray<DMFinderItem *> *can = [NSMutableArray array];
        for (DMFinderItem *it in sel) if (MSBDTVDeskCanOwn(it.name.UTF8String)) [can addObject:it];
        if (!can.count) return;
        [top addObject:[UIAction actionWithTitle:onDisplay ? @"Move to iPad" : @"Move to Display" image:[UIImage systemImageNamed:onDisplay ? @"ipad" : @"display"] identifier:nil
                                         handler:^(UIAction *a) { DDMoveItems(can, !onDisplay); }]];
        return;
    }
    if (onDisplay) {   // (the Home Screen is the iPad's)
        for (UIMenuElement *r in [end copy]) if (MSBDMenuRowIs(r, kMSBDRowEditHome)) [end removeObject:r];
        return;
    }
    if (asks != gDesktop || !DMStickyShown()) return;
    NSMutableArray *rows = [NSMutableArray array];
    for (NSDictionary *e in gNotes) {
        if (!MSBDTVDeskNoteElsewhere(MSBDTVDeskNoteDisplay(e).UTF8String)) continue;
        NSString *noteId = e[@"id"], *name = MSBDStickyNameShown(e[@"name"], e[@"text"]);
        name = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!name.length) name = @"Empty Note";
        if (name.length > 40) name = [[name substringToIndex:[name rangeOfComposedCharacterSequenceAtIndex:39].location] stringByAppendingString:@"…"];
        UIAction *move = [UIAction actionWithTitle:@"Move to iPad" image:[UIImage systemImageNamed:@"ipad"] identifier:nil handler:^(UIAction *a) { DDNoteToIPad(noteId); }];
        UIAction *trash = [UIAction actionWithTitle:@"Move to Trash" image:[UIImage systemImageNamed:@"trash"] identifier:nil handler:^(UIAction *a) { DDNoteTrash(noteId); }];
        trash.attributes = UIMenuElementAttributesDestructive;
        [rows addObject:[UIMenu menuWithTitle:name image:nil identifier:nil options:0 children:@[move, trash]]];
    }
    if (rows.count) [top addObject:[UIMenu menuWithTitle:@"Notes on Other Displays" image:[UIImage systemImageNamed:@"note.text"] identifier:nil options:0 children:rows]];
}

// ---- told by the iPad's desktop ----
static void MSBDDisplayDesktopVolumes(DMDesktop *from) { if (gDisplayDesk && from == gDesktop) [gDisplayDesk dm_volumesChanged]; }
static void MSBDDisplayDesktopNotes(void) { [gDisplayDesk dm_noteStoreChanged]; }
static void DDSync(NSString *why) {
    UIView *host = gDDHost;
    BOOL want = host.window && gDDKey && gFinderOn && gDesktopOn;
    if (!want) {
        if (!gDisplayDesk) return;
        DMDisplayDesktop *dd = gDisplayDesk; gDisplayDesk = nil;
        [dd dm_detach];
        if (dd->_watch) { dispatch_source_cancel(dd->_watch); dd->_watch = nil; }
        if (gDDFocusLock) { id l = gDDFocusLock; gDDFocusLock = nil; MSBDFocusUnlock(l); }
        gDDMadeLeft = 0;
        DMLog([NSString stringWithFormat:@"[desktop] the display's desktop went (%@): its icons are the iPad's until it is back", why]);
        [gDesktop dm_list];
        return;
    }
    if (gDisplayDesk && (gDisplayDesk->_host != host || ![gDisplayDesk->_displayKey isEqualToString:gDDKey])) {   // (another holder or another display: made again)
        UIView *keep = host; NSString *key = gDDKey; gDDHost = nil;
        DDSync(@"another display");
        gDDHost = keep; gDDKey = key;
    }
    if (!gDisplayDesk) {
        NSString *folder = DMFinderDesktopFolder(YES);
        if (!folder) return;
        DM_FEATURE_MARK("ext15-desktop-icons");
        gDisplayDesk = [[DMDisplayDesktop alloc] initWithFolder:folder display:gDDKey host:host area:gDDArea];
        DMLog([NSString stringWithFormat:@"[desktop] a desktop on the display %@ (%@): free area %@, %lu place(s) kept there", gDDKey, why, NSStringFromCGRect(gDDArea), (unsigned long)[DDRecord(gDDKey, NO)[@"items"] count]]);
        [gDesktop dm_list];   // (what that display shows leaves the iPad's desktop)
        return;
    }
    [gDisplayDesk dd_setArea:gDDArea];
}
static void MSBDDisplayDesktopTheme(void) { [gDisplayDesk dm_themeRefreshed]; }   // (a theme engine refreshed its pictures: the icons there are drawn again too)
static void MSBDDisplayDesktopLookSoon(void) {   // (the desktop's settings were read again, or the iPad's desktop was made: after that pass)
    static BOOL pending; if (pending) return; pending = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        pending = NO;
        DDSync(@"the desktop's settings");
        DMDisplayDesktop *dd = gDisplayDesk;
        if (!dd) return;
        CGFloat side = dd->_side; UIFont *font = dd->_font;
        [dd dm_notePrefChanged];
        [dd dm_volumesChanged];   // (measures again; the drives as the settings have them)
        if (fabs(dd->_side - side) > 0.01 || dd->_font != font) {
            for (DMDesktopItemView *v in dd->_views.allValues) { v.side = dd->_side; v.label.font = dd->_font; v.textColor = dd->_textColor; [v setNeedsLayout]; }
            for (DMFinderItem *it in [dd dm_allItems]) { DMDesktopItemView *v = dd->_views[it.name]; if (v) v.icon.image = [dd dm_imageFor:it view:v] ?: v.icon.image; }
        }
        [dd dm_applyNames];
        [dd dm_placeAgain];
    });
}
// ---- a Finder drag on the display (statusbar/MSBDNativeWindowDisplay.h asks, once the display said that its desktop lies bare under the drag) ----
// The folder a drop there goes into: a folder's or a drive's icon under it, else the desktop's own folder -- as DMDesktopFolderAt answers for
// the iPad's desktop, without its Home Screen and stage checks (the display has neither).
MSBD_INTERNAL NSString *MSBDDisplayDesktopFolderAt(CGPoint screenPoint, BOOL *ontoIcon) {
    if (ontoIcon) *ontoIcon = NO;
    DMDisplayDesktop *dd = gDisplayDesk;
    if (!dd) return nil;
    DMDesktopItemView *v = [dd dm_itemViewAtScreen:screenPoint];
    if (v && v.alpha <= 0.5) v = nil;
    NSString *into = nil;
    if (v && [v.item.name isEqualToString:@MSBD_VOL_KEY_IPAD]) into = DMFinderOnMyIPad() ?: dd.folder;
    else if (v && MSBDVolIsExternalKey(v.item.name.UTF8String)) into = DMDriveEjecting(v.item.path) ? @"/var/empty" : v.item.path;
    else if (v && v.item.dir && !v.item.locked && !v.item.package && ![v.item.name hasSuffix:@".app"]) into = v.item.path;
    if (into && ontoIcon) *ontoIcon = YES;
    return into ?: dd.folder;
}
MSBD_INTERNAL BOOL MSBDDisplayDesktopTakeDrop(id drag, CGPoint screenPoint) {
    DMDisplayDesktop *dd = gDisplayDesk;
    if (!dd || ![drag isKindOfClass:[DMFDrag class]]) return NO;
    BOOL onto = NO; NSString *dest = MSBDDisplayDesktopFolderAt(screenPoint, &onto);
    if (!dest.length) return NO;
    [dd dm_takeDrop:(DMFDrag *)drag at:screenPoint into:dest ontoFolder:onto];
    return YES;
}
// ---- the bar's View menu, opened on the display's bar: Clean Up and "are there icons" are this desktop's (DMFinderDesktopViewMenuOpen) ----
// (the bar's layout: a display with a place for its desktop has a View title on its bar -- also while Show Desktop Icons is off, which that
//  menu switches on again)
MSBD_INTERNAL BOOL MSBDDisplayDesktopViewTitle(void) { return gDDHost.window != nil && gDDKey != nil; }
static void DDBarSay(void) {   // (the bars lay their titles out again when that changes, and only then)
    static BOOL said; BOOL now = MSBDDisplayDesktopViewTitle();
    if (now == said) return;
    said = now; MSBDCoreNativeMenuBarChanged();
}
static BOOL gDDViewMenu;   // (only while that menu's rows are built)
static void MSBDDisplayDesktopViewMenuFrom(UIView *button) { gDDViewMenu = button && MSBDDisplayDesktopViewTitle() && MSBDDeskIsView(button); }
static BOOL MSBDDisplayDesktopViewMenu(BOOL *hasItems) {
    DMDisplayDesktop *dd = gDisplayDesk;   // (none while Show Desktop Icons is off: the rows are still that display's)
    if (!gDDViewMenu) return NO;
    BOOL any = NO;
    if (dd) for (DMDesktopItemView *v in dd->_views.allValues) if (!v.hidden) { any = YES; break; }
    if (hasItems) *hasItems = any;
    return YES;
}
static BOOL MSBDDisplayDesktopCleanUp(BOOL onDisplay) {
    DMDisplayDesktop *dd = gDisplayDesk;
    if (!onDisplay || !dd) return onDisplay;   // (its display went while the menu was open: nothing, never the iPad's icons)
    [dd dm_cleanUp];
    return YES;
}
// ---- typing there (asked by the typing helpers of this file while gDDTyping) ----
static UIView *MSBDDisplayDesktopTypeHost(void) { return gDisplayDesk.superview; }
// YES: the display's desktop took or gave back the keyboard focus (the iPad's own lock is not touched).
static BOOL MSBDDisplayDesktopFocus(BOOL take) {
    DMDisplayDesktop *dd = gDisplayDesk;
    if (!gDDTyping) {
        if (take && dd && [dd dm_typingNow]) { [dd dm_endRename:YES]; [dd dm_noteEnd:@"typing began on the iPad"]; }   // (one typing at a time)
        return NO;
    }
    if (!take) { id l = gDDFocusLock; gDDFocusLock = nil; MSBDFocusUnlock(l); return YES; }
    if (gDDFocusLock || !dd.window) return YES;
    NSString *how = nil;
    NSString *const why = @"MacStatusBar Desktop on a display";
    gDDFocusLock = MSBDDeskKeyLocks() ? MSBDDeskKeyLock(why, &how) : MSBDFocusLock(dd.window.windowScene, why, &how);
    DMLog([NSString stringWithFormat:@"[desktop] keyboard focus to SpringBoard while something is typed in on the display: %@%@", gDDFocusLock ? NSStringFromClass([gDDFocusLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
    return YES;
}

// ---- called by the display's desktop (statusbar/Ext15OwnWindows.h); points are in the holder's own points ----
MSBD_INTERNAL void MSBDDisplayDesktopUp(UIView *host, NSString *display, CGRect area) {
    gDDHost = host; gDDKey = MSBDDispKeyValid(display.UTF8String) ? [display copy] : @MSBD_DISP_ANY; gDDArea = area;
    DDSync(@"the display's desktop is up");
    DDBarSay();
}
MSBD_INTERNAL void MSBDDisplayDesktopDown(NSString *why) { gDDHost = nil; DDSync(why ?: @"the display's desktop went"); DDBarSay(); }
MSBD_INTERNAL void MSBDDisplayDesktopRest(void) {   // (the iPad locked: nothing typed in, nothing held; the icons stay that display's)
    DMDisplayDesktop *dd = gDisplayDesk;
    if (!dd) return;
    [dd dd_dragCancel];
    [dd dd_elsewhere:@"the iPad locked"];
}
MSBD_INTERNAL int MSBDDisplayDesktopHit(CGPoint p) { return gDisplayDesk ? [gDisplayDesk dd_hit:p] : 0; }
MSBD_INTERNAL BOOL MSBDDisplayDesktopTyping(void) { return gDisplayDesk && [gDisplayDesk dm_typingNow]; }
MSBD_INTERNAL UIView<UITextInput> *MSBDDisplayDesktopField(void) {
    DMDisplayDesktop *dd = gDisplayDesk;
    UIView<UITextInput> *f = !dd ? nil : dd->_renameField ? (UIView<UITextInput> *)dd->_renameField : (UIView<UITextInput> *)dd->_notes.editor.textView;
    return f.isFirstResponder ? f : nil;
}
MSBD_INTERNAL BOOL MSBDDisplayDesktopClick(CGPoint p, long mods, BOOL onDesktop) {
    DMDisplayDesktop *dd = gDisplayDesk;
    if (!dd) return NO;
    if (!onDesktop) { [dd dd_elsewhere:@"a click elsewhere"]; return NO; }
    [dd dd_click:p mods:mods];
    return YES;
}
// VoiceOver and the other assistive features use a note there (its -accessibilityActivate): only the iPad's desktop was asked, so nothing happened. As with
// a click on it the desktop is that display's active thing with the keyboard first: while its app still is, the display ends the typing at its next look.
static BOOL MSBDDisplayDesktopNoteActivate(UIView *v) {
    DMDisplayDesktop *dd = gDisplayDesk;
    if (!dd || ![v isKindOfClass:[DMNoteView class]] || dd->_notes.views[((DMNoteView *)v).noteId ?: @""] != v || !v.window) return NO;
    return MSBDDeskTake(@"a note there was used by an assistive feature") && [dd dm_noteAXActivate:v];
}
MSBD_INTERNAL BOOL MSBDDisplayDesktopMenu(CGPoint p) { if (!gDisplayDesk) return NO; [gDisplayDesk dd_menu:p]; return YES; }
MSBD_INTERNAL BOOL MSBDDisplayDesktopPress(CGPoint p, long mods) { return gDisplayDesk && [gDisplayDesk dd_press:p mods:mods]; }
MSBD_INTERNAL void MSBDDisplayDesktopDrag(CGPoint p) { [gDisplayDesk dd_drag:p]; }
MSBD_INTERNAL void MSBDDisplayDesktopRelease(CGPoint p) { [gDisplayDesk dd_release:p]; }
MSBD_INTERNAL void MSBDDisplayDesktopDragCancel(void) { [gDisplayDesk dd_dragCancel]; }
MSBD_INTERNAL BOOL MSBDDisplayDesktopKey(long code, long mods, BOOL down, NSString *typed) { return gDisplayDesk && [gDisplayDesk dd_key:code mods:mods down:down typed:typed]; }

#if DEBUG
// desk_display:<what>[,<args>] (debug builds only, through desk_): the display's desktop for the device rows. Names are printed only of test items
// (MSB-TEST..., and an item just made there: untitled...); everything else is counted. Points given and printed are the display's pixels.
static BOOL DDTestName(NSString *n) { return [n hasPrefix:@"MSB-TEST"] || [n hasPrefix:@"untitled"]; }
static void MSBDDisplayDesktopDebug(NSString *arg) {
    NSArray<NSString *> *q = [arg componentsSeparatedByString:@","];
    NSString *what = q.firstObject ?: @"state";
    DMDisplayDesktop *dd = gDisplayDesk; DMDesktop *ipad = gDesktop;
    CGFloat k = MAX(MSBDDeskScale(), 0.01);
    NSArray<DMFinderItem *> *ddItems = dd ? dd->_items : nil, *ipadItems = ipad ? ipad->_items : nil;
    if ([what isEqualToString:@"state"]) {
        DDRecordsLoad();
        NSUInteger here = 0, elsewhere = 0;
        for (NSDictionary *e in gNotes) { NSString *d = MSBDTVDeskNoteDisplay(e); if (!d) continue; if (dd && [d isEqualToString:dd->_displayKey]) here++; else elsewhere++; }
        DMLog([NSString stringWithFormat:@"[desktop] test display: %@, key %@, scale %.2f, area %@, files %lu, drives %lu, selected %lu, keys %d, typing %d, side %.1f, records %lu, kept here %lu, notes here %lu, on other displays %lu, the iPad's files %lu",
               dd ? @"up" : @"none", gDDKey ?: @"-", k, dd ? NSStringFromCGRect([dd dm_area]) : @"-", (unsigned long)ddItems.count, (unsigned long)(dd ? dd->_volItems.count : 0), (unsigned long)(dd ? dd->_sel.count : 0),
               dd ? dd->_hasKeys : 0, dd ? [dd dm_typingNow] : 0, dd ? dd->_side : 0.0, (unsigned long)gDDRecords.count, (unsigned long)[gDDRecords[gDDKey ?: @""][@"items"] count],
               (unsigned long)here, (unsigned long)elsewhere, (unsigned long)ipadItems.count]);
        for (DMFinderItem *it in dd ? [dd dm_allItems] : @[]) {
            DMDesktopItemView *v = dd->_views[it.name];
            BOOL drive = MSBDVolIsNonFileKey(it.name.UTF8String) != 0;
            if (!v || !(drive ? [it.name isEqualToString:@MSBD_VOL_KEY_IPAD] : DDTestName(it.name))) continue;
            DMLog([NSString stringWithFormat:@"[desktop] test display item %@: centre %.0f,%.0f px, selected %d, name hidden %d, alpha %.2f", it.name, v.center.x * k, v.center.y * k, v.selected, v.nameHidden, v.alpha]);
        }
        for (NSDictionary *e in dd ? [dd dm_noteOwn] : @[]) {
            DMNoteView *v = dd->_notes.views[e[@"id"]]; NSString *t = e[@"text"];
            DMLog([NSString stringWithFormat:@"[desktop] test display note %@: centre %.0f,%.0f px, size %.0f x %.0f pt, %lu characters%@", MSBDStickyShortId(e[@"id"]), CGRectGetMidX(v.frame) * k, CGRectGetMidY(v.frame) * k,
                   v.frame.size.width, v.frame.size.height, (unsigned long)t.length, [t hasPrefix:@"MSB-TEST"] ? [@": " stringByAppendingString:t] : @""]);
        }
        for (DMFinderItem *it in ipadItems) if (DDTestName(it.name)) DMLog([NSString stringWithFormat:@"[desktop] test display: %@ is on the iPad's desktop", it.name]);
    } else if (([what isEqualToString:@"to"] || [what isEqualToString:@"back"]) && q.count > 1 && DDTestName(q[1])) {   // to,<name> / back,<name>: Move to Display / Move to iPad
        BOOL to = [what isEqualToString:@"to"]; DMFinderItem *found = nil;
        for (DMFinderItem *it in to ? ipadItems : ddItems) if ([it.name isEqualToString:q[1]]) found = it;
        if (found && dd) DDMoveItems(@[found], to); else DMLog(@"[desktop] test display: no such test item there");
    } else if ([what isEqualToString:@"hit"] && q.count > 2) {   // hit,<x>,<y>: what of the desktop is at that point
        DMLog([NSString stringWithFormat:@"[desktop] test display hit at %@,%@ px: %d", q[1], q[2], dd ? [dd dd_hit:CGPointMake([q[1] doubleValue] / k, [q[2] doubleValue] / k)] : -1]);
    } else if ([what isEqualToString:@"menu"] && q.count > 2) {   // menu,<x>,<y>: the menu a right click there opens
        if (dd) [dd dd_menu:CGPointMake([q[1] doubleValue] / k, [q[2] doubleValue] / k)];
    } else if ([what isEqualToString:@"scene"]) {   // scene: SpringBoard's and our windows on the display (SceneDesktop.h, iPadOS 16 to 18)
        MSBDSceneDeskDebug();
    } else if ([what isEqualToString:@"windows"]) {   // windows: our own windows on the display (MSBDNativeWindowDisplay.h)
        MSBDDisplayWinDebug(NO);
    } else if ([what isEqualToString:@"closewins"]) {   // closewins: the test's windows close, also the ones that came over to the iPad
        MSBDDisplayWinDebug(YES);
    } else if ([what isEqualToString:@"note"] && q.count > 2) {   // note,<x>,<y>: New Sticky Note there, not typed in any more
        if (dd) { [dd dm_noteNewAt:[dd dm_screen:CGPointMake([q[1] doubleValue] / k, [q[2] doubleValue] / k)]]; [dd dm_noteEnd:@"desk_display:note"]; }
    } else if ([what isEqualToString:@"use"]) {   // use: the newest test note there used as VoiceOver does, and what is typed in 0.1 s, 0.5 s and 2 s later
        DMNoteView *v = nil;
        for (NSDictionary *e in dd ? [dd dm_noteOwn] : @[]) if (![e[@"text"] length] || [e[@"text"] hasPrefix:@"MSB-TEST"]) v = dd->_notes.views[e[@"id"]];
        BOOL done = [v accessibilityActivate];
        DMLog([NSString stringWithFormat:@"[desktop] test display note used without a click: %@ (typing %d)", !v ? @"no test note" : done ? @"done" : @"nothing done", MSBDDisplayDesktopTyping()]);
        for (NSNumber *s in @[@0.1, @0.5, @2.0]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(s.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[desktop] ... %@ s later: typing %d", s, MSBDDisplayDesktopTyping()]); });
    } else if ([what isEqualToString:@"purge"]) {   // purge: the test notes that live on a display go (as desk_note:purge for the iPad's)
        NSUInteger n = 0;
        for (NSMutableDictionary *e in [gNotes copy]) if (MSBDTVDeskNoteDisplay(e) && ([e[@"text"] hasPrefix:@"MSB-TEST"] || ![e[@"text"] length])) {
            if (dd && [dd->_notes.editor.noteId isEqualToString:e[@"id"]]) [dd dm_noteEnd:@"desk_display:purge"];
            [gNotes removeObjectIdenticalTo:e]; n++;
        }
        DMStickyChanged(0); DMStickyStoreChangedForDesktop();
        DMLog([NSString stringWithFormat:@"[desktop] test display: %lu test note(s) of displays removed", (unsigned long)n]);
    } else DMLog([NSString stringWithFormat:@"[desktop] test: unknown desk_display:%@", what]);
}
#endif
