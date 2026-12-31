#import <unistd.h>
// Pointer (M1 pipeline C6, 2026-09-24): a "Pointer" row in the Settings sidebar, shown only while a trackpad or mouse is attached (like iPadOS's own
// trackpad settings), showing the Pointer Style and opening the one page for the pointer: Pointer Style (iPadOS = the stock round pointer, Mac = the
// Mac pointer drawn by MacPointer in pointeruid), Mac Resize Pointers (Mac only), Hide in Virtual Mac (Mac only, where VirtualMac can run) and Block Pointer Pull-Down, then Apple's own Pointer Control and
// Trackpad & Mouse settings, live (common/NativeEmbed.h). Our settings are stored in Mac Status Bar's own preferences (com.besiktasliseba.macstatusbar)
// and apply live: SpringBoard hands them to pointeruid.
// Whether a pointer device is attached comes from SpringBoard too (Darwin notification state com.besiktasliseba.macpointer.device, see Mac Status Bar's
// MacPointer bridge), because the Settings app has no clean way of its own to ask.
#import <UIKit/UIKit.h>
#import "../common/MainListRows.h"   // (the sidebar read through it: never the row Settings fills in on its own queue, 1.7.9)
#import <notify.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "../common/NativeEmbed.h"
#import "../common/Hypervisor.h"   // (MSBDHypervisorCapable: Hide in Virtual Mac only where VirtualMac can run)
#import "../common/InputDevices.h"   // (MSBDPointerAttached: read the same way by the Ethernet row's rule, EthernetFix.x -- 1.7.5)
#import "../common/MacPointerStatus.h"   // (1.8.8.2, GitHub #17: what the Mac pointer is doing, in plain words under Pointer Style)
#include "../common/MacResizeCursor.h"   // (1.8.9: Mac Resize Pointers -- its key and its default per iPadOS, the same as SpringBoard's)
#include "../common/PointerShake.h"      // (1.8.9.2: Shake Pointer to Locate -- key shakePointerToLocate, on by default)
#import <dlfcn.h>

@interface PSSpecifier : NSObject
+ (instancetype)preferenceSpecifierNamed:(NSString *)name target:(id)target set:(SEL)set get:(SEL)get detail:(Class)detail cell:(long long)cell edit:(Class)edit;
+ (instancetype)groupSpecifierWithName:(NSString *)name;
- (NSString *)identifier;
- (void)setIdentifier:(NSString *)identifier;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (void)setValues:(NSArray *)values titles:(NSArray *)titles shortTitles:(NSArray *)shortTitles;
- (void)setButtonAction:(SEL)action;
@end
@interface PSListController : UIViewController { NSMutableArray *_specifiers; }
- (NSMutableArray *)specifiers;
- (void)reloadSpecifiers;
- (id)readPreferenceValue:(PSSpecifier *)specifier;
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier;
@end

#define MP_DOMAIN @"com.besiktasliseba.macstatusbar"
#define MP_NOTIFY @"com.besiktasliseba.macstatusbar/prefsChanged"
#define kPointerRowID @"MAC_POINTER"
enum { kCellGroup = 0, kCellLinkList = 2, kCellSwitch = 6, kCellSlider = 5, kCellButton = 13 };

BOOL MSPointerDeviceAttached(void) { return MSBDPointerAttached(); }   // (common/InputDevices.h; its debug flags /tmp/msb-fakeptr and /tmp/msb-noptr)
// Pointer Style: "ipados" or "mac" (the default). Older versions stored "arrow" for Mac: it is read as Mac and rewritten as "mac" once, so the choice
// carries over (SpringBoard's bridge treats every value but "ipados" as the Mac pointer, old or new).
static NSString *MSPointerStyle(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("pointerStyle"), (__bridge CFStringRef)MP_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSString *s = (v && CFGetTypeID(v) == CFStringGetTypeID()) ? [(__bridge NSString *)v copy] : nil;
    if (v) CFRelease(v);
    if (s && ![s isEqualToString:@"ipados"] && ![s isEqualToString:@"mac"]) {
        CFPreferencesSetValue(CFSTR("pointerStyle"), CFSTR("mac"), (__bridge CFStringRef)MP_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize((__bridge CFStringRef)MP_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
    return [s isEqualToString:@"ipados"] ? @"ipados" : @"mac";
}
// (1.8.8.2, GitHub #17) When the Mac pointer is not drawn as Pointer Style asks, why, in plain words, and what can be done (common/MacPointerStatus.h):
// it stands aside for another tweak's pointer, it is not running in iPadOS's pointer process, it could not start there, or it does not fit this
// iPadOS's pointer. Read from MacPointer's word and SpringBoard's (which pointeruid runs). nil: nothing to say. Another tweak is never named here.
// (iPadOS 18: our rows are in General while Settings' sidebar does not have them -- statusbar/macstatusbarsettings/SidebarRows18.x, by dlsym)
static BOOL MSOurRowsInGeneral(void) {
    if ([UIDevice currentDevice].systemVersion.integerValue < 18) return NO;
    BOOL (*inSidebar)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDSidebar18Active");
    return !(inSidebar && inSidebar());
}
static NSString *MSPointerStatusNoteIs(int *note) {
    int n = MSBDMPNoteFor(YES, MSBDMPReadState(MSBD_MP_STATUS), MSBDMPReadState(MSBD_MP_PROCESS));
    if (note) *note = n;
    return MSBDMPNoteText(n, [UIDevice currentDevice].systemVersion, MSOurRowsInGeneral());
}
static NSString *MSPointerStatusNote(void) { return MSPointerStatusNoteIs(NULL); }
// Restart Pointer (1.8.8.2, B70; with the not-running and could-not-start notes): our root helper stops iPadOS's pointer process as our install does,
// launchd starts it again at once and the Mac pointer loads into it, no respring (common/MacPointerStatus.h MSBD_MP_RESTART). The row's own target, so
// it works on our page and on iPadOS 18's Trackpad page alike; the page's note follows the new process's word by itself.
@interface MSPointerRestartButton : NSObject
@end
@implementation MSPointerRestartButton
- (void)msRestartPointer:(id)specifier { notify_post(MSBD_MP_RESTART); }
@end
static MSPointerRestartButton *gMSPointerRestart;
// A 29 pt rounded square with the pointer glyph, like the icons of the other Settings rows.
static UIImage *MSPointerIcon(void) {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [[UIColor systemBlueColor] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 29, 29) cornerRadius:6.5] fill];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
        UIImage *glyph = [[UIImage systemImageNamed:@"cursorarrow" withConfiguration:cfg] imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
        if (glyph) [glyph drawInRect:CGRectMake((29 - glyph.size.width) / 2.0, (29 - glyph.size.height) / 2.0, glyph.size.width, glyph.size.height)];
    }];
}

@interface MSPointerListController : PSListController
@end
// Our pointer settings: Pointer Style, then (Mac pointer) Mac Resize Pointers, Hide in Virtual Mac (where VirtualMac can run) and Use Pointer Control Style, and Block Pointer Pull-Down, each in
// its group with its footer. target: whatever reads and writes their preferences (our page; on iPadOS 18 a helper on Apple's own Trackpad page,
// AppleGroups18.x). onApplePage: there the first group is headed "Mac Pointer" and Pointer Control is not "below" but in Accessibility.
NSArray *MSPointerOwnSpecifiers(id target, BOOL onApplePage) {
        NSMutableArray *s = [NSMutableArray array];
        PSSpecifier *g = [PSSpecifier groupSpecifierWithName:onApplePage ? TX(@"Mac Pointer") : nil];
        [g setIdentifier:@"MAC_POINTER_GROUP"];
        // (1.5.1: the Mac pointer turns Apple's Pointer Animations off -- said here, before the choice; StatusBar.x DMPointerAnimSync. Only where that
        //  setting is there: SpringBoard leaves it alone where libAccessibility has no getter and setter for it -- logic test I2)
        static int axAnim = -1;
        if (axAnim < 0) {
            void *ax = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY);
            axAnim = ax && dlsym(ax, "_AXSPointerAllowAppCustomizationEnabled") && dlsym(ax, "_AXSPointerAllowAppCustomizationSetEnabled") ? 1 : 0;
        }
        if (axAnim) [g setProperty:TX(@"The Mac pointer turns off Pointer Animations in Accessibility while it is on.") forKey:@"footerText"];
        [s addObject:g];
        PSSpecifier *style = [PSSpecifier preferenceSpecifierNamed:TX(@"Pointer Style") target:target set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:)
                                                            detail:NSClassFromString(@"PSListItemsController") cell:kCellLinkList edit:nil]; TXKEEPID(style, @"Pointer Style");
        [style setProperty:@"pointerStyle" forKey:@"key"];
        [style setProperty:MP_DOMAIN forKey:@"defaults"];
        [style setProperty:@"mac" forKey:@"default"];
        [style setProperty:MP_NOTIFY forKey:@"PostNotification"];
        [style setValues:@[@"ipados", @"mac"] titles:@[@"iPadOS", TX(@"Mac")] shortTitles:@[@"iPadOS", TX(@"Mac")]];
        [s addObject:style];
        if ([MSPointerStyle() isEqualToString:@"mac"]) {   // (the Mac pointer's size is Apple's Pointer Size below: MacPointer follows it)
            int noteKind = MSBD_MP_NOTE_NONE;
            NSString *note = MSPointerStatusNoteIs(&noteKind);   // (1.8.8.2: right under Pointer Style, only when there is something to say)
            if (note) {
                PSSpecifier *gn = [PSSpecifier groupSpecifierWithName:nil];
                [gn setIdentifier:@"MAC_POINTER_STATUS"];
                [gn setProperty:note forKey:@"footerText"];
                [s addObject:gn];
                if (MSBDMPNoteHasRestart(noteKind)) {   // (the button in the note's group: the note under it)
                    if (!gMSPointerRestart) gMSPointerRestart = [MSPointerRestartButton new];
                    PSSpecifier *rb = [PSSpecifier preferenceSpecifierNamed:TX(@"Restart Pointer") target:gMSPointerRestart set:NULL get:NULL detail:Nil cell:kCellButton edit:Nil];
                    [rb setIdentifier:@"MAC_POINTER_RESTART"];
                    [rb setButtonAction:@selector(msRestartPointer:)];
                    [s addObject:rb];
                }
            }
            // (1.8.9: Mac Resize Pointers, KT 25 Nov ~19:35: "Resize cursor ability on versions except 18 should be off by default too, since it
            //  might affect how windows behave for users": on by default on iPadOS 18 and later, off on 15-17, a choice made wins -- the same rule
            //  as SpringBoard's, common/MacResizeCursor.h; live, no respring. The words say only what was read on a device: Stage Manager windows on
            //  iPadOS 18 (16 and 17 have the same bands, said there once a device pass has read them -- review 1.8.9 F51, finding 4); our window
            //  engines' resize corners on every iPadOS they run (F51b) -- the words name the engines, not what is installed)
            static long osMajor = 0; if (!osMajor) osMajor = (long)[[NSProcessInfo processInfo] operatingSystemVersion].majorVersion;
            PSSpecifier *gr = [PSSpecifier groupSpecifierWithName:nil];
            [gr setProperty:osMajor >= 18 ? TX(@"Shows macOS's resize pointers at the edges and corners of Stage Manager windows and at the resize corners of Aerial, Zetsu and MilkyWay4 windows.")
                                          : TX(@"Shows macOS's resize pointers at the resize corners of Aerial, Zetsu and MilkyWay4 windows.") forKey:@"footerText"];
            [s addObject:gr];
            PSSpecifier *rz = [PSSpecifier preferenceSpecifierNamed:TX(@"Mac Resize Pointers") target:target set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:kCellSwitch edit:nil];
            [rz setIdentifier:@"MAC_RESIZE_POINTERS"];
            [rz setProperty:@MSBD_RZ_PREF_KEY forKey:@"key"];
            [rz setProperty:MP_DOMAIN forKey:@"defaults"];
            [rz setProperty:@(MSBDResizePointersDefault(osMajor)) forKey:@"default"];
            [rz setProperty:MP_NOTIFY forKey:@"PostNotification"];
            [s addObject:rz];
            if (MSBDHypervisorCapable()) {   // (only where VirtualMac can run at all -- M1/M2 up to 16.3.1, common/Hypervisor.h; the stored switch is kept)
                PSSpecifier *gv = [PSSpecifier groupSpecifierWithName:nil];
                [gv setProperty:TX(@"Virtual Mac draws its own pointer.") forKey:@"footerText"];
                [s addObject:gv];
                PSSpecifier *vm = [PSSpecifier preferenceSpecifierNamed:TX(@"Hide in Virtual Mac") target:target set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:kCellSwitch edit:nil]; TXKEEPID(vm, @"Hide in Virtual Mac");
                [vm setProperty:@"macPointerHideInVirtualMac" forKey:@"key"];
                [vm setProperty:MP_DOMAIN forKey:@"defaults"];
                [vm setProperty:@YES forKey:@"default"];
                [vm setProperty:MP_NOTIFY forKey:@"PostNotification"];
                [s addObject:vm];
            }
            // (off by default: the Mac pointer starts as the classic black-and-white arrow, whatever Pointer Control is set to)
            PSSpecifier *ga = [PSSpecifier groupSpecifierWithName:nil];
            [ga setProperty:onApplePage ? TX(@"Color, Border Width and Increase Contrast in Accessibility > Pointer Control also change the Mac pointer. Off: the classic Mac pointer.")
                                        : TX(@"Color, Border Width and Increase Contrast in Pointer Control below also change the Mac pointer. Off: the classic Mac pointer.") forKey:@"footerText"];
            [s addObject:ga];
            PSSpecifier *ax = [PSSpecifier preferenceSpecifierNamed:TX(@"Use Pointer Control Style") target:target set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:kCellSwitch edit:nil]; TXKEEPID(ax, @"Use Pointer Control Style");
            [ax setProperty:@"macPointerUseAXStyle" forKey:@"key"];
            [ax setProperty:MP_DOMAIN forKey:@"defaults"];
            [ax setProperty:@NO forKey:@"default"];
            [ax setProperty:MP_NOTIFY forKey:@"PostNotification"];
            [s addObject:ax];
        }
        PSSpecifier *gs = [PSSpecifier groupSpecifierWithName:nil];
        [gs setProperty:TX(@"Quickly move your finger back and forth on the trackpad, or shake the mouse, to temporarily enlarge the pointer so you can find it.") forKey:@"footerText"];
        [s addObject:gs];
        PSSpecifier *shk = [PSSpecifier preferenceSpecifierNamed:TX(@"Shake Pointer to Locate") target:target set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:kCellSwitch edit:nil];
        [shk setIdentifier:@"MAC_SHAKE_POINTER"];
        [shk setProperty:@MSBD_SHAKE_PREF_KEY forKey:@"key"];
        [shk setProperty:MP_DOMAIN forKey:@"defaults"];
        [shk setProperty:@YES forKey:@"default"];
        [shk setProperty:MP_NOTIFY forKey:@"PostNotification"];
        [s addObject:shk];
        PSSpecifier *gp = [PSSpecifier groupSpecifierWithName:nil];
        [gp setProperty:TX(@"Stops the pointer at the top edge from pulling down the Lock Screen.") forKey:@"footerText"];
        [s addObject:gp];
        PSSpecifier *pull = [PSSpecifier preferenceSpecifierNamed:TX(@"Block Pointer Pull-Down") target:target set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:nil cell:kCellSwitch edit:nil]; TXKEEPID(pull, @"Block Pointer Pull-Down");
        [pull setProperty:@"noTopEdgePull" forKey:@"key"];
        [pull setProperty:MP_DOMAIN forKey:@"defaults"];
        [pull setProperty:@YES forKey:@"default"];
        [pull setProperty:MP_NOTIFY forKey:@"PostNotification"];
        [s addObject:pull];
        return s;
}
@implementation MSPointerListController {
    NSMutableArray *_msNativePages;   // Apple's Pointer Control and Trackpad pages (never shown), whose rows are on this page
    NSString *_msNote;                // the Mac pointer's note as shown (1.8.8.2)
    int _msStatusToken, _msProcessToken;
}
- (NSMutableArray *)specifiers {
    if (!_specifiers) {
        _msNote = [MSPointerStyle() isEqualToString:@"mac"] ? MSPointerStatusNote() : nil;
        NSMutableArray *s = [NSMutableArray arrayWithArray:MSPointerOwnSpecifiers(self, NO)];
        // Apple's own pointer settings, live (see common/NativeEmbed.h): Accessibility > Pointer Control, then General > Trackpad & Mouse. Each
        // starts with its own group, so they follow as Apple shows them.
        _msNativePages = [NSMutableArray array];
        NSArray *ax = MSNESpecifiers(self, @"AXPointerControlController", @[@"/System/Library/PreferenceBundles/AccessibilitySettings.bundle"], @"Pointer Control", _msNativePages, nil);
        if (ax.count) [s addObjectsFromArray:ax];
        NSArray *tp = MSNESpecifiers(self, @"PSGMousePointerViewController", @[], @"Trackpad & Mouse", _msNativePages, nil);
        if (tp.count) [s addObjectsFromArray:tp];
        _specifiers = s;
    }
    return _specifiers;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = TX(@"Pointer");
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadSpecifiers];   // back from Pointer Style (show or hide the Mac options) or from one of Apple's sub-pages (Color, Double-Tap to Drag)
}
// (1.8.8.2) While the page is open, the Mac pointer's note follows MacPointer's and SpringBoard's words: the other pointer turned off, the note goes.
// The page is built again only when the note's text changes.
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    __weak MSPointerListController *weakSelf = self;
    void (^changed)(int) = ^(int t) { [weakSelf msPointerStatusChanged]; };
    if (!_msStatusToken) notify_register_dispatch(MSBD_MP_STATUS, &_msStatusToken, dispatch_get_main_queue(), changed);
    if (!_msProcessToken) notify_register_dispatch(MSBD_MP_PROCESS, &_msProcessToken, dispatch_get_main_queue(), changed);
}
- (void)msStopPointerStatus {
    if (_msStatusToken) { notify_cancel(_msStatusToken); _msStatusToken = 0; }
    if (_msProcessToken) { notify_cancel(_msProcessToken); _msProcessToken = 0; }
}
- (void)viewDidDisappear:(BOOL)animated { [super viewDidDisappear:animated]; [self msStopPointerStatus]; }
- (void)dealloc { [self msStopPointerStatus]; }
- (void)msPointerStatusChanged {
    NSString *now = [MSPointerStyle() isEqualToString:@"mac"] ? MSPointerStatusNote() : nil;
    if (now == _msNote || [now isEqualToString:_msNote]) return;
    [self reloadSpecifiers];
}
@end

// The sidebar row, inserted by MacSettings.x's list hook right after the Home Bar row. Like Bluetooth's "On", it shows the Pointer Style.
@interface MSPointerRowValue : NSObject
@end
@implementation MSPointerRowValue
- (id)msPointerStyleValue:(id)specifier { return [MSPointerStyle() isEqualToString:@"ipados"] ? @"iPadOS" : TX(@"Mac"); }
@end
static MSPointerRowValue *gMSPointerRowValue;
PSSpecifier *MSPointerRowSpecifier(id target) {
    if (!gMSPointerRowValue) gMSPointerRowValue = [MSPointerRowValue new];
    PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:TX(@"Pointer") target:gMSPointerRowValue set:nil get:@selector(msPointerStyleValue:) detail:[MSPointerListController class] cell:kCellLinkList edit:nil];
    [row setIdentifier:kPointerRowID];
    [row setProperty:MSPointerIcon() forKey:@"iconImage"];
    return row;
}
// Live: attaching or detaching a trackpad/mouse adds or removes the row in the open sidebar.
static __weak PSListController *gMSSidebar;
// (reloading the list made the sidebar jump several rows down when the Pointer row went away with its page open -- seen on the iPad 2; the
// scroll position is kept as it was)
void MSReloadSidebarKeepingScroll(PSListController *l) {   // (also used by the Keyboard row)
    UITableView *t = nil; @try { t = [l valueForKey:@"table"]; } @catch (NSException *e) {}
    if (![t isKindOfClass:[UITableView class]]) { [l reloadSpecifiers]; return; }
    CGPoint off = t.contentOffset;
    [l reloadSpecifiers];
    [t layoutIfNeeded];
    CGFloat maxY = MAX(-t.adjustedContentInset.top, t.contentSize.height + t.adjustedContentInset.bottom - t.bounds.size.height);
    off.y = MIN(MAX(off.y, -t.adjustedContentInset.top), maxY);
    [t setContentOffset:off animated:NO];
    dispatch_async(dispatch_get_main_queue(), ^{ if (fabs(t.contentOffset.y - off.y) > 0.5) [t setContentOffset:off animated:NO]; });   // (a selection restore that scrolls a moment later)
}
void MSPointerWatchSidebar(PSListController *sidebar) {
    gMSSidebar = sidebar;
    // (a trackpad or mouse attached or detached before this list was watched -- Settings started on a page, its sidebar not shown yet: the row
    //  follows now, once, so it and the Ethernet row's rule, which follows from the start, never disagree -- 1.7.5, iPad 2 16.7.7)
    BOOL shown = MSBDMLIndexOf(MSBDMLIdentifiers(sidebar, [sidebar specifiers]), kPointerRowID, NO) != NSNotFound;
    if (sidebar && shown != MSPointerDeviceAttached()) dispatch_async(dispatch_get_main_queue(), ^{ PSListController *l = gMSSidebar; if (l) MSReloadSidebarKeepingScroll(l); });
    static int token = 0;
    if (token) return;
    notify_register_dispatch(MSBD_POINTER_CHANGED, &token, dispatch_get_main_queue(), ^(int t) {
        PSListController *l = gMSSidebar;
        BOOL shown = MSBDMLIndexOf(MSBDMLIdentifiers(l, [l specifiers]), kPointerRowID, NO) != NSNotFound;
#if DEBUG
        if (access("/tmp/macsettings-debug", F_OK) == 0) { FILE *f = fopen("/tmp/macsettings.log", "a"); if (f) { fprintf(f, "[pointer] device changed: sidebar %p, row shown %d, attached %d\n", (__bridge void *)l, shown, MSPointerDeviceAttached()); fclose(f); } }
#endif
        if (l && shown != MSPointerDeviceAttached()) MSReloadSidebarKeepingScroll(l);
    });
    // (the same for the Home Bar row: SpringBoard finds out whether this device has a home bar at all, see HomeBar.x)
    // (the row shows the Pointer Style: redrawn when the style changes, from the Pointer page or anywhere else)
    static int styleToken = 0;
    notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &styleToken, dispatch_get_main_queue(), ^(int t) {
        PSListController *l = gMSSidebar;
        SEL r = NSSelectorFromString(@"reloadSpecifierID:");
        if (!l || ![l respondsToSelector:r]) return;
        if (MSBDMLIndexOf(MSBDMLIdentifiers(l, [l specifiers]), kPointerRowID, NO) != NSNotFound) ((void (*)(id, SEL, id))objc_msgSend)(l, r, kPointerRowID);
    });
    static int pillToken = 0;
    notify_register_dispatch("com.besiktasliseba.machomebar.pill.changed", &pillToken, dispatch_get_main_queue(), ^(int t) {
        PSListController *l = gMSSidebar;
        if (l) MSReloadSidebarKeepingScroll(l);
    });
}
