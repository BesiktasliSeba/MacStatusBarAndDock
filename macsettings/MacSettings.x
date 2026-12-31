// Mac Settings (inside the Settings app):
//  1. no large "Settings" title and no bar that fades in when the sidebar is scrolled (macOS System Settings has neither);
//  2. no alert banners (iCloud storage, Software Update) on top of the sidebar;
//  3. Accessibility and everything below it in a section of its own;
//  4. an SSH switch between Bluetooth and VPN that turns OpenSSH on and off (the root helper sshtoggled does the actual work).
//
// Other tweaks change this same list (Shuffle reorders and removes rows, PreferenceLoader and QuickPrefs add rows, this and that insert rows at fixed
// positions), so everything here is defensive: rows are added or dropped in the specifier array at the moment it is handed out, before the table
// sees it, nothing is looked up by a fixed index, and no table callbacks are hooked (those crashed Settings when other tweaks changed rows).
#import <UIKit/UIKit.h>
#if DEBUG
#define MSTestFlag(path) (access((path), F_OK) == 0)   // a /tmp test switch (debug builds only; a release build behaves as if none existed)
#else
#define MSTestFlag(path) 0
#endif
#import <notify.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <unistd.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <os/lock.h>
#include <stdatomic.h>
#import "../common/General18Group.h"
#import "../common/InputDevices.h"   // (MSBD_POINTER_CHANGED / MSBD_KEYBOARD_CHANGED: our rows in iPadOS 18's sidebar follow them, brief 428)
#import "../common/CCModuleRegister.h"   // (15-17: RAM & CPU in Settings > Control Center's list of controls)
#import "../common/SidebarScroll.h"   // (the launch correction below leaves a scroll of ours alone)
#import "../common/MainListRows.h"   // (the main list's rows read once, never the row Settings fills in on its own queue: 1.7.9)

@interface PSSpecifier : NSObject
+ (instancetype)preferenceSpecifierNamed:(NSString *)name target:(id)target set:(SEL)set get:(SEL)get detail:(Class)detail cell:(long long)cell edit:(Class)edit;
+ (instancetype)groupSpecifierWithName:(NSString *)name;
- (NSString *)identifier;
- (void)setIdentifier:(NSString *)identifier;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (long long)cellType;
@end
@interface PSListController : UIViewController @end
@interface PSUIPrefsListController : PSListController @end
// PointerSettings.x: the "Pointer" row (only while a trackpad or mouse is attached) and its page
BOOL MSPointerDeviceAttached(void);
PSSpecifier *MSPointerRowSpecifier(id target);
void MSPointerWatchSidebar(PSListController *sidebar);
// KeyboardSettings.x: the "Keyboard" row (only while a hardware keyboard is attached) and its page
BOOL MSKeyboardAttached(void);
PSSpecifier *MSKeyboardRowSpecifier(id target);
void MSKeyboardWatchSidebar(PSListController *sidebar);
// Home Bar (HomeBar.x, SpringBoard): whether this device has a home bar (pill) at all -- 0 not known yet, 1 none (a Home-button iPad with no
// gesture tweak drawing one), 2 yes. Where there is no pill the switch would do nothing, so the row is left out.
static uint64_t HBPillState(void) {
    static int token = 0;
    if (!token) notify_register_check("com.besiktasliseba.machomebar.pill", &token);
    uint64_t v = 0; notify_get_state(token, &v);
    return v;
}

#import "../common/SSHSwitch.h"   // (SSH's state, asking and its notification: one logic for this row, the menu bar and the Control Center control)
#define kSwitchID @"SSH_TOGGLE"
#define kHomeBarSwitchID @"HOMEBAR_TOGGLE"
#define kAccessibilityGroupID @"MAC_SETTINGS_ACCESSIBILITY_GROUP"
#define HB_DOMAIN CFSTR("com.besiktasliseba.machomebar")

static void MLog(NSString *line) {   // (debug builds only: release builds write no /tmp log)
#if DEBUG
    if (!MSTestFlag("/tmp/macsettings-debug")) return;
    FILE *f = fopen("/tmp/macsettings.log", "a"); if (!f) return;
    fprintf(f, "%s\n", line.UTF8String); fclose(f);
#endif
}

// ---- SSH ----
static BOOL SSHOn(void) { return MSBDSSHReadState().on != 0; }   // (no state yet -- the helper has not written it: OpenSSH is on unless switched off)
// A 29 pt rounded square with a terminal glyph, like the icons of the other Settings rows.
static UIImage *SSHIcon(void) {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [[UIColor colorWithWhite:0.32 alpha:1.0] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 29, 29) cornerRadius:6.5] fill];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
        UIImage *glyph = [[UIImage systemImageNamed:@"terminal.fill" withConfiguration:cfg] imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
        if (glyph) [glyph drawInRect:CGRectMake((29 - glyph.size.width) / 2.0, (29 - glyph.size.height) / 2.0, glyph.size.width, glyph.size.height)];
    }];
}
// Same shape, a home-indicator-like glyph, for the Home Bar row.
static UIImage *HomeBarIcon(void) {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [[UIColor colorWithWhite:0.32 alpha:1.0] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 29, 29) cornerRadius:6.5] fill];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
        UIImage *glyph = [[UIImage systemImageNamed:@"rectangle.bottomthird.inset.filled" withConfiguration:cfg] imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
        if (glyph) [glyph drawInRect:CGRectMake((29 - glyph.size.width) / 2.0, (29 - glyph.size.height) / 2.0, glyph.size.width, glyph.size.height)];
    }];
}
// "Home Bar" reads as "is it showing" — OFF (the default) means hidden, matching Trim's own default and the owner's current setup.
static BOOL HomeBarOn(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("showHomeBar"), HB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!v) return NO;
    BOOL on = CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : NO;
    CFRelease(v);
    return on;
}
// The two switches' actions (the sidebar's rows, and General's on iPadOS 18 -- MSGeneralInsertOurRows).
static void MSSetSSH(BOOL on) {
    // Hardening: the wanted state goes into our own preference FIRST; the helper reads it (a notification alone can no longer switch SSH).
    MSBDSSHAsk(on);
    MLog([NSString stringWithFormat:@"SSH switched %@", on ? @"on" : @"off"]);
}
static void MSSetHomeBar(BOOL on) {
    CFPreferencesSetValue(CFSTR("showHomeBar"), on ? kCFBooleanTrue : kCFBooleanFalse, HB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(HB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    notify_post("com.besiktasliseba.machomebar/changed");   // (SpringBoard shows or hides the pill at once: HomeBar.x)
    MLog([NSString stringWithFormat:@"Home Bar switched %@", on ? @"on" : @"off"]);
}

// ---- the alert banners ("follow-ups") ----
// (rows of the main list or rows on their way into it: read through MainListRows.h, never the row Settings is filling in on its own queue)
static BOOL IsFollowUpID(id ident) { return [ident isKindOfClass:[NSString class]] && [ident hasPrefix:@"FollowUp"]; }
static BOOL IsFollowUp(id list, id spec) { return spec && IsFollowUpID(MSBDMLIdentifiers(list, @[spec]).firstObject); }
static NSArray *WithoutFollowUps(id list, NSArray *specs) {
    NSArray *ids = MSBDMLIdentifiers(list, specs);
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:specs.count];
    for (NSUInteger i = 0; i < specs.count; i++) if (!IsFollowUpID(ids[i])) [kept addObject:specs[i]];
    return kept.count == specs.count ? specs : kept;
}

static void NoteFollowUps(id list, NSArray *specs, NSString *how) {   // (debug log: which way an alert banner came)
    if (!MSTestFlag("/tmp/macsettings-debug")) return;
    NSUInteger n = 0; for (id ident in MSBDMLIdentifiers(list, specs)) if (IsFollowUpID(ident)) n++;
    if (n) MLog([NSString stringWithFormat:@"alert banners (%lu) arrived via %@: left out", (unsigned long)n, how]);
}
// iPadOS 18: Settings draws its list in SwiftUI (SettingsApp), so there is no PSUIPrefsListController and no FollowUp row for the filter above to
// leave out. Its banners -- "Some iCloud Data Isn't Syncing" under the Apple Account, "Update to iPadOS ..." under More for Your iPad -- come from
// CoreFollowUp: the list's FollowUpListElementsGenerator asks an FLTopLevelViewModel made for com.apple.Preferences for its groups
// (-groupsForPrimaryAccount:secondaryAccounts:), and each group is filled from that model's -allPendingItems (A12Z 18.5, traced 30 Oct). That one
// model -- the list's own, told by its bundle identifier -- has no pending items here, so its groups are empty, as Settings' other empty groups
// are, and the list shows no banner, as on 15-17. Every other model stays as it is (General's com.apple.GeneralSettingsUI; Software Update's
// own controller and its badge).
static id (*o_MSFUAllPending)(id, SEL);
static BOOL MSFUListModel(id model) {
    Ivar iv = class_getInstanceVariable(object_getClass(model), "_bundleIdentifier");
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    if (!t || strcmp(t, "@\"NSString\"") != 0) return NO;
    id b = object_getIvar(model, iv);
    return [b isKindOfClass:[NSString class]] && [b isEqualToString:@"com.apple.Preferences"];
}
static id MSFUAllPending(id self, SEL _cmd) {
    id r = o_MSFUAllPending(self, _cmd);
    if (![r isKindOfClass:[NSArray class]] || !MSFUListModel(self)) return r;
    if ([(NSArray *)r count]) MLog([NSString stringWithFormat:@"iPadOS 18: alert banners (%lu) of the list's follow-ups left out", (unsigned long)[(NSArray *)r count]]);
    return @[];
}
static void MSFollowUps18Install(void) {   // (once, where 18's list is SwiftUI; as soon as CoreFollowUp's class is there)
    static atomic_int claimed = 0;
    if (atomic_load_explicit(&claimed, memory_order_acquire) || objc_getClass("PSUIPrefsListController")) return;
    Class c = objc_getClass("FLTopLevelViewModel");
    if (!c) return;
    int expected = 0;
    if (!atomic_compare_exchange_strong(&claimed, &expected, 1)) return;
    SEL s = NSSelectorFromString(@"allPendingItems");
    Method m = class_getInstanceMethod(c, s);
    if (m && method_getTypeEncoding(m) && !strcmp(method_getTypeEncoding(m), "@16@0:8")) { MSHookMessageEx(c, s, (IMP)MSFUAllPending, (IMP *)&o_MSFUAllPending); MLog(@"iPadOS 18: the list's alert banners are left out (FLTopLevelViewModel)"); }
    else MLog([NSString stringWithFormat:@"iPadOS 18: -[FLTopLevelViewModel allPendingItems] is %s here: the alert banners stay", m ? method_getTypeEncoding(m) : "missing"]);
}
// The Status Bar and Dock rows (Mac Status Bar, Mac Dock) add themselves "just before Accessibility", after the section marker put there, which would pull
// them into the new section. Only those two rows are inserted in front of the marker instead. (Nothing else is touched: other tweaks insert whole
// groups here, and moving those puts the table's section count out of step.) The list is not asked for again (asking for it in the middle of a
// table update is what crashed Settings before): the controller's own list as it is now, the one the index is into (common/MainListRows.h).
// Until 1.7.9 it was a copy kept when the list was last handed out -- with Shuffle another array (Apple's 72 rows, Shuffle's 34 shown), after a
// reload often an older one -- and walking it read the Apple Account row while Settings' loading queue was filling it in: Settings crashed
// (17.5.1, Preferences-2026-11-02-153127.ips).
static const void *kListPreparedKey = &kListPreparedKey;   // (on the controller: our -specifiers below has prepared a list of it)
static NSInteger AdjustedIndex(id controller, NSArray *insertedSpecs, NSInteger index) {
    if (!MSBDMLGoesBeforeAccessibilityGroup(MSBDMLIdentifiers(controller, insertedSpecs))) return index;
    return MSBDMLAccessibilityGroupIndex(MSBDMLIdentifiers(controller, MSBDMLLive(controller)), index, kAccessibilityGroupID);
}

// The Settings sidebar is a column of a split view. With a wide window it stays on screen next to the detail pane, so its bar can go; in a narrow
// (collapsed) window the same navigation controller also pushes the detail pages and its bar holds the Back button, so it stays.
// (SidebarSearch.x shows its search field exactly where this hides the bar: Apple's own search field lives in that bar.)
void MSSearchSidebarChanged(UIViewController *list);
static const void *kBarCanGoKey = &kBarCanGoKey;   // (what the rule said when last applied, while the sidebar is shown)
BOOL MSSidebarBarCanGo(UIViewController *vc) {
    UISplitViewController *split = vc.splitViewController;
    return split && !split.isCollapsed && vc.navigationController.viewControllers.firstObject == vc;
}

// Settings opened straight onto a page (a prefs: link, e.g. Display & Brightness) builds the sidebar table while the system is still inserting its
// Ethernet and VPN rows; with our own rows (SSH, Home Bar, Pointer) in the list the table's rows then drift from the list itself: one row shown twice
// (two "Ethernet"), another missing (Pointer). After any such insert the sidebar table is simply redrawn from the list once things settle.
static void MSResyncSidebar(id controller) {
    static char kPending;
    if ([objc_getAssociatedObject(controller, &kPending) boolValue]) return;
    objc_setAssociatedObject(controller, &kPending, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak id weak = controller;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id c = weak; if (!c) return;
        objc_setAssociatedObject(c, &kPending, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UITableView *t = nil; @try { t = [c valueForKey:@"table"]; } @catch (NSException *e) {}
        if (![t isKindOfClass:[UITableView class]]) return;
        // The highlighted row goes with a redraw (iPad 2: Settings opened full screen onto a page showed no row selected in the sidebar). In a
        // side-by-side layout it is put back: the row that was selected, or else the row of the page shown next to the sidebar.
        UISplitViewController *split = ((UIViewController *)c).splitViewController;
        BOOL sideBySide = split && !split.isCollapsed;
        id selSpec = nil;
        if (sideBySide) {
            NSIndexPath *selIP = t.indexPathForSelectedRow;
            UITableViewCell *cell = selIP ? [t cellForRowAtIndexPath:selIP] : nil;
            if (cell) { @try { selSpec = [cell valueForKey:@"specifier"]; } @catch (NSException *e) { selSpec = nil; } }
            if (!selSpec && split.viewControllers.count > 1) {
                UIViewController *detail = split.viewControllers.lastObject;
                if ([detail isKindOfClass:[UINavigationController class]]) detail = ((UINavigationController *)detail).viewControllers.firstObject;
                id shown = [detail respondsToSelector:@selector(specifier)] ? ((id (*)(id, SEL))objc_msgSend)(detail, @selector(specifier)) : nil;
                // (the page's own row when it is that very row of the list; else the row of its identifier -- read through MainListRows.h, never
                //  the row Settings fills in on its own queue: the Apple Account page shown is that row)
                NSArray *now = MSBDMLLive(c);
                if (shown && [now indexOfObjectIdenticalTo:shown] != NSNotFound) selSpec = shown;
                else { NSString *ident = MSBDMLIdentifiers(c, shown ? @[shown] : @[]).firstObject; if ([ident isKindOfClass:[NSString class]] && ident.length) selSpec = MSBDMLRowFor(c, now, ident, NO); }
            }
        }
        [t reloadData];
        NSIndexPath *ip = selSpec && [c respondsToSelector:@selector(indexPathForSpecifier:)] ? ((id (*)(id, SEL, id))objc_msgSend)(c, @selector(indexPathForSpecifier:), selSpec) : nil;
        if ([ip isKindOfClass:[NSIndexPath class]] && ip.section < t.numberOfSections && ip.row < [t numberOfRowsInSection:ip.section]) [t selectRowAtIndexPath:ip animated:NO scrollPosition:UITableViewScrollPositionNone];
        if (MSTestFlag("/tmp/macsettings-debug")) MLog([NSString stringWithFormat:@"sidebar table redrawn after a system insert%@", ip ? [NSString stringWithFormat:@" (row %@ kept selected)", MSBDMLIdentifiers(c, @[selSpec]).firstObject] : @""]);
    });
}
%hook PSUIPrefsListController
- (NSMutableArray *)specifiers {
    NSMutableArray *specs = %orig;
    if (![specs isKindOfClass:[NSMutableArray class]]) return specs;
    static const void *kPreparedKey = &kPreparedKey;   // (a marker on the list itself: with no SSH and no Home Bar row there is no row to recognise it by)
    if (objc_getAssociatedObject(specs, kPreparedKey)) return specs;
    // (the rows' identifiers read once, never the Apple Account row Settings may be filling in on its own queue right now: common/MainListRows.h)
    NSArray *ids = MSBDMLIdentifiers(self, specs);
    if (MSBDMLIndexOf(ids, kSwitchID, NO) != NSNotFound || MSBDMLIndexOf(ids, kHomeBarSwitchID, NO) != NSNotFound) return specs;   // already done for this list
    objc_setAssociatedObject(specs, kPreparedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(self, kListPreparedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // Alert banners already in a freshly built list (they normally come a moment later through the insert methods below, which drop them). Taken out
    // here only, while the list is new and before any table shows it -- never from a list a table is using.
    NSMutableIndexSet *banners = [NSMutableIndexSet indexSet];
    for (NSUInteger i = 0; i < ids.count; i++) if (IsFollowUpID(ids[i])) [banners addIndex:i];
    if (banners.count) {
        MLog([NSString stringWithFormat:@"alert banners left out of the new list: %lu", (unsigned long)banners.count]);
        [specs removeObjectsAtIndexes:banners];
        NSMutableArray *rest = [ids mutableCopy]; [rest removeObjectsAtIndexes:banners]; ids = rest;
    }
    // (the first Bluetooth: some lists have another row with that name further down)
    NSInteger bluetooth = MSBDMLIndexOf(ids, @"BLUETOOTH", YES), accessibility = MSBDMLIndexOf(ids, @"ACCESSIBILITY", YES);
    // Accessibility and below: a section of its own (inserted first, it is further down, so the index of Bluetooth stays valid)
    if (accessibility != NSNotFound && accessibility > 0) {
        PSSpecifier *group = [PSSpecifier groupSpecifierWithName:nil];
        [group setIdentifier:kAccessibilityGroupID];
        [specs insertObject:group atIndex:accessibility];
    }
    if (bluetooth != NSNotFound) {
        // A normal row of the same block as Bluetooth and VPN, between the two -- only when OpenSSH is actually installed (requested: with no SSH on
        // the device the row should not be there at all; it used to be shown greyed out). openssh-server is no longer a hard Depends either.
        BOOL sshInstalled = MSBDSSHInstalled();
        NSUInteger next = bluetooth + 1;
        if (sshInstalled) {
            PSSpecifier *sw = [PSSpecifier preferenceSpecifierNamed:TX(@"SSH") target:self set:@selector(dm_setSSH:specifier:) get:@selector(dm_sshEnabled:) detail:nil cell:6 edit:nil];   // 6 = a switch cell
            [sw setIdentifier:kSwitchID];
            [sw setProperty:SSHIcon() forKey:@"iconImage"];
            [specs insertObject:sw atIndex:next++];
        }
        // Home Bar, right after SSH: OFF (the default) hides the home indicator pill everywhere (Home Screen and every app), the swipe
        // gesture itself untouched; ON shows it normally, like a stock, untweaked device.
        // Only where a home bar exists (a device with no pill, like a Home-button iPad without a gesture tweak, has nothing to switch).
        if (HBPillState() != 1) {
            PSSpecifier *hb = [PSSpecifier preferenceSpecifierNamed:TX(@"Home Bar") target:self set:@selector(dm_setHomeBar:specifier:) get:@selector(dm_homeBarEnabled:) detail:nil cell:6 edit:nil];
            [hb setIdentifier:kHomeBarSwitchID];
            [hb setProperty:HomeBarIcon() forKey:@"iconImage"];
            [specs insertObject:hb atIndex:next++];
        }
        if (MSPointerDeviceAttached()) [specs insertObject:MSPointerRowSpecifier(self) atIndex:next++];   // Pointer: only with a trackpad or mouse
        if (MSKeyboardAttached()) [specs insertObject:MSKeyboardRowSpecifier(self) atIndex:next];   // Keyboard: only with a hardware keyboard
    }
    MSBDMLSyncIfGroupsStale(self, specs);   // (GitHub #27: if _groups already existed when -specifiers added a section or stripped banners, resync now)
    MLog([NSString stringWithFormat:@"list prepared: bluetooth %ld accessibility %ld, home bar pill state %llu, pointer %d", (long)bluetooth, (long)accessibility, HBPillState(), MSPointerDeviceAttached()]);
    if (MSTestFlag("/tmp/macsettings-debug")) { NSMutableString *line = [NSMutableString string]; for (id ident in MSBDMLIdentifiers(self, specs)) [line appendFormat:@" %@", ident == [NSNull null] ? @"(not read)" : ident]; MLog([@"list ids:" stringByAppendingString:line]); }
    return specs;
}
// Bug (reported): the SSH row does read the live state fresh every time (dm_sshEnabled: opens the state file, not a cached value), but a PSSwitch cell
// only calls that getter when its row is built or the list reloads, not continuously -- so turning SSH off from Mac Status Bar's own icon menu while
// this list is already open left the switch showing stale (still on) until Settings was relaunched. Mac Status Bar's SSH menu posts the very same
// Darwin notifications sshtoggled itself listens for (com.besiktasliseba.sshtoggle.enable/disable, see DMOpenSSHMenu in its Tweak.x), so listening for those
// here and asking the list to redraw just that one row keeps the switch in step with whatever changed it, no relaunch needed. Read-only/UI-refresh
// only: no alloc/init of a private class, `reloadSpecifier:` is called on a list controller the OS already created and is already showing, the
// same category as every other call in this file. (The row is found by our own reading of the list, as it is now, never the row Settings is
// filling in on its own queue -- common/MainListRows.h; Apple's -specifierForID: reads every row.)
static __weak PSListController *gVisibleSSHList = nil;
static void DMRefreshSSHRow(void) {
    PSListController *vc = gVisibleSSHList;
    SEL reload = NSSelectorFromString(@"reloadSpecifier:");
    if (!vc || ![vc respondsToSelector:reload]) return;
    id spec = MSBDMLRowFor(vc, MSBDMLLive(vc), kSwitchID, NO);
    if (spec) { ((void (*)(id, SEL, id))objc_msgSend)(vc, reload, spec); MLog(@"SSH row refreshed from an outside change"); }
}
static void DMSSHWhenDone(void (^redraw)(void)) {
    static int generation = 0;
    int mine = ++generation;
    BOOL before = SSHOn();
    for (int i = 1; i <= 16; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            static int doneFor = 0;
            if (mine != generation || doneFor == mine) return;   // (a newer request took over, or this one is finished)
            if (SSHOn() != before || i == 16) { doneFor = mine; redraw(); }
        });
    }
}
static void DMRefreshSSHRowWhenDone(void) { DMSSHWhenDone(^{ DMRefreshSSHRow(); }); }
static void DMRegisterSSHSync(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    static int tokenOn = 0, tokenOff = 0;
    // Keyboard Phase (iPad 2): switching SSH ON in this row turned SSH on, but the switch jumped back to off (not green). The request and
    // this refresh happen at the same moment, and the helper (sshtoggled) writes the new state a little later -- the row was redrawn from the OLD
    // state. Now the row waits for the helper: the state file is read every 0.25 s for up to 4 s and the row is redrawn once it has changed (and
    // once more at the end, so it always shows the real state even if the helper failed).
    notify_register_dispatch("com.besiktasliseba.sshtoggle.enable", &tokenOn, dispatch_get_main_queue(), ^(int t) { DMRefreshSSHRowWhenDone(); });
    notify_register_dispatch("com.besiktasliseba.sshtoggle.disable", &tokenOff, dispatch_get_main_queue(), ^(int t) { DMRefreshSSHRowWhenDone(); });
    static int tokenChanged = 0;
    notify_register_dispatch(kMSBDSSHAskNote, &tokenChanged, dispatch_get_main_queue(), ^(int t) { DMRefreshSSHRowWhenDone(); });
    // 1.7.6: the helper says when it has written the state (common/SSHSwitch.h) -- the row follows at once, whoever switched (this row, the menu bar,
    // the Control Center control); the read-again above stays for a helper from before (an update not finished yet)
    static int tokenState = 0;
    notify_register_dispatch(kMSBDSSHStateNote, &tokenState, dispatch_get_main_queue(), ^(int t) { DMRefreshSSHRow(); });
}
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    UIViewController *vc = (UIViewController *)self;
    if (objc_getAssociatedObject(self, kListPreparedKey)) {   // (our rows are in its list: read as it is now, never the row Settings is filling in)
        if (MSBDMLIndexOf(MSBDMLIdentifiers(self, MSBDMLLive(self)), kSwitchID, NO) != NSNotFound) { gVisibleSSHList = (PSListController *)self; DMRegisterSSHSync(); }
        MSPointerWatchSidebar((PSListController *)self); MSKeyboardWatchSidebar((PSListController *)self);
    }
    if (MSSidebarBarCanGo(vc)) [vc.navigationController setNavigationBarHidden:YES animated:NO];
    objc_setAssociatedObject(self, kBarCanGoKey, @(MSSidebarBarCanGo(vc)), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    MSSearchSidebarChanged(vc);   // (the search field where the bar was)
    // Reported bug (predates any of our own tweaks): on a cold launch, the sidebar sometimes opens already scrolled part way down,
    // cutting a row in half at the very top instead of starting at Wi-Fi/Bluetooth. Looks like a restored scroll offset from an earlier
    // session that no longer lines up with the current row layout (Shuffle reorders/adds rows, which would explain why an old raw pixel
    // offset stops landing on the same row) — not something to chase inside a private, third-party tweak's own code. Forced back to the
    // top once, the first time the sidebar appears each launch, regardless of the actual cause.
    static BOOL fixedThisLaunch = NO;
    if (!fixedThisLaunch) {
        fixedThisLaunch = YES;
        __weak UIViewController *weakVC = vc;
        // A single correction right here was not enough: it ran and found the stale offset (confirmed in the log), but something else —
        // almost certainly Settings' own state restoration, which typically finishes its work a moment AFTER -viewWillAppear:, in or after
        // -viewDidAppear: — put it right back afterward, so the screenshot still showed it cut off. Re-asserted a few times over the next
        // half second instead of once, so it wins that race regardless of exactly when the other side finishes. A scroll of ours made on
        // purpose in that time (a page of ours opened as Settings starts, scrolled to its row) is left alone: common/SidebarScroll.h.
        void (^correct)(void) = ^{
            UIViewController *strongVC = weakVC;
            if (!strongVC) return;
            UIScrollView *scroll = nil;
            for (NSString *key in @[@"tableView", @"table", @"_tableView", @"_table"]) {
                @try { id v = [strongVC valueForKey:key]; if ([v isKindOfClass:[UIScrollView class]]) { scroll = v; break; } } @catch (NSException *e) {}
            }
            if (scroll && MSBDSidebarScrolledOnPurpose(scroll)) {   // (a page of ours opened at launch scrolled to its row: common/SidebarScroll.h)
                MLog([NSString stringWithFormat:@"sidebar at y=%.0f: scrolled to a row of ours on purpose, left there", scroll.contentOffset.y]);
                return;
            }
            if (scroll && scroll.contentOffset.y > 4.0) {
                MLog([NSString stringWithFormat:@"sidebar scrolled to y=%.0f, forcing back to the top", scroll.contentOffset.y]);
                [scroll setContentOffset:CGPointMake(0, -scroll.adjustedContentInset.top) animated:NO];
            }
        };
        correct();
        for (NSNumber *delay in @[@0.05, @0.15, @0.3, @0.6]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), correct);
        }
    }
}
- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    UIViewController *vc = (UIViewController *)self;
    if (vc.navigationController.isNavigationBarHidden) [vc.navigationController setNavigationBarHidden:NO animated:NO];
    objc_setAssociatedObject(self, kBarCanGoKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    MSSearchSidebarChanged(vc);   // (the bar is back, with Apple's own field: ours goes)
}
// The window changing size while the sidebar is shown (a Stage Manager window or Split View made narrower or wider): the sidebar collapses into the
// page or comes out of it without appearing again, so the rule above is applied once more when that changes -- before, a narrow window made wide
// again kept its bar ("Settings" title, no search field) next to the page.
- (void)viewDidLayoutSubviews {
    %orig;
    UIViewController *vc = (UIViewController *)self;
    NSNumber *before = objc_getAssociatedObject(self, kBarCanGoKey);
    if (!before || !vc.view.window) return;   // (not shown: -viewWillAppear: decides)
    BOOL can = MSSidebarBarCanGo(vc);
    if (before.boolValue == can) return;
    objc_setAssociatedObject(self, kBarCanGoKey, @(can), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (vc.navigationController.isNavigationBarHidden != can) [vc.navigationController setNavigationBarHidden:can animated:NO];
    MLog([NSString stringWithFormat:@"sidebar %@ the page: bar %@", can ? @"beside" : @"collapsed into", can ? @"hidden" : @"shown"]);
    MSSearchSidebarChanged(vc);
}
- (void)insertContiguousSpecifiers:(NSArray *)specs atIndex:(NSInteger)index animated:(BOOL)animated {
    if (MSTestFlag("/tmp/macsettings-debug")) { Dl_info di; const char *img = dladdr(__builtin_return_address(0), &di) ? di.dli_fname : "?"; NSMutableString *ids = [NSMutableString string]; for (id ident in MSBDMLIdentifiers(self, specs)) [ids appendFormat:@" %@", ident]; MLog([NSString stringWithFormat:@"insert contiguous%@ at %ld from %s", ids, (long)index, img]); }
    NSArray *kept = WithoutFollowUps(self, specs);
    if (specs.count && !kept.count) return;
    NSInteger at = AdjustedIndex(self, kept, index);
    if (!MSBDMLInsertBatchIfDrifted(self, kept, at)) %orig(kept, at, animated);
    MSResyncSidebar(self);
}
- (void)insertContiguousSpecifiers:(NSArray *)specs afterSpecifierID:(NSString *)ident animated:(BOOL)animated {
    NSArray *kept = WithoutFollowUps(self, specs);
    if (specs.count && !kept.count) return;
    %orig(kept, ident, animated);
}
- (void)insertSpecifier:(id)spec atIndex:(NSInteger)index animated:(BOOL)animated {
    if (MSTestFlag("/tmp/macsettings-debug")) { Dl_info di; const char *img = dladdr(__builtin_return_address(0), &di) ? di.dli_fname : "?"; MLog([NSString stringWithFormat:@"insert %@ at %ld from %s", MSBDMLIdentifiers(self, spec ? @[spec] : @[]).firstObject, (long)index, img]); }
    if (IsFollowUp(self, spec)) return;
    index = AdjustedIndex(self, spec ? @[spec] : nil, index);
    // Settings puts VPN "right after Bluetooth" a moment after the list is built, which would land it in front of the SSH row: it goes after it.
    if ([MSBDMLIdentifiers(self, spec ? @[spec] : @[]).firstObject isEqual:@"VPN"]) {
        NSInteger ssh = MSBDMLIndexOf(MSBDMLIdentifiers(self, MSBDMLLive(self)), kSwitchID, NO);
        if (ssh != NSNotFound && index <= ssh) index = ssh + 1;
    }
    if (!spec || !MSBDMLInsertBatchIfDrifted(self, @[spec], index)) %orig(spec, index, animated);
    MSResyncSidebar(self);
}
- (void)insertSpecifier:(id)spec afterSpecifierID:(NSString *)ident animated:(BOOL)animated {
    if (MSTestFlag("/tmp/macsettings-debug")) { Dl_info di; const char *img = dladdr(__builtin_return_address(0), &di) ? di.dli_fname : "?"; MLog([NSString stringWithFormat:@"insert %@ after %@ from %s", MSBDMLIdentifiers(self, spec ? @[spec] : @[]).firstObject, ident, img]); }
    if (IsFollowUp(self, spec)) return;
    %orig;
}
// The other ways a list can be handed rows (iPad 2 / iOS 16: the alert banners still showed although the inserts above drop them). Each one drops
// the banners before Settings sees them, the same safe way: only the rows passed in are filtered, the live list is never edited. Debug builds log
// which way a banner came (/tmp/macsettings-debug), and whether one is in the list afterwards.
- (void)setSpecifiers:(NSArray *)specs {
    NoteFollowUps(self, specs, @"setSpecifiers");
    NSArray *kept = [specs isKindOfClass:[NSArray class]] ? WithoutFollowUps(self, specs) : specs;
    %orig(kept != specs && [specs isKindOfClass:[NSMutableArray class]] ? [kept mutableCopy] : kept);
}
- (void)addSpecifier:(id)spec animated:(BOOL)animated {
    if (IsFollowUp(self, spec)) { NoteFollowUps(self, @[spec], @"addSpecifier"); return; }
    %orig;
}
- (void)addSpecifiersFromArray:(NSArray *)specs animated:(BOOL)animated {
    NoteFollowUps(self, specs, @"addSpecifiersFromArray");
    NSArray *kept = WithoutFollowUps(self, specs);
    if (!kept.count && specs.count) return;
    %orig(kept, animated);
}
- (void)insertSpecifier:(id)spec afterSpecifier:(id)after animated:(BOOL)animated {
    if (IsFollowUp(self, spec)) { NoteFollowUps(self, @[spec], @"insertSpecifier:afterSpecifier"); return; }
    %orig;
}
- (void)insertSpecifier:(id)spec atEndOfGroup:(NSInteger)group animated:(BOOL)animated {
    if (IsFollowUp(self, spec)) { NoteFollowUps(self, @[spec], @"insertSpecifier:atEndOfGroup"); return; }
    %orig;
}
- (void)insertContiguousSpecifiers:(NSArray *)specs afterSpecifier:(id)after animated:(BOOL)animated {
    NoteFollowUps(self, specs, @"insertContiguousSpecifiers:afterSpecifier");
    NSArray *kept = WithoutFollowUps(self, specs);
    if (!kept.count && specs.count) return;
    %orig(kept, after, animated);
}
- (void)insertContiguousSpecifiers:(NSArray *)specs atEndOfGroup:(NSInteger)group animated:(BOOL)animated {
    NoteFollowUps(self, specs, @"insertContiguousSpecifiers:atEndOfGroup");
    NSArray *kept = WithoutFollowUps(self, specs);
    if (!kept.count && specs.count) return;
    %orig(kept, group, animated);
}
// A replace of banners (Settings refreshing them): the old ones were never let in, so with nothing of ours to replace nothing is done; new banners
// among the replacements are left out.
- (void)replaceContiguousSpecifiers:(NSArray *)old withSpecifiers:(NSArray *)specs animated:(BOOL)animated {
    NoteFollowUps(self, specs, [NSString stringWithFormat:@"replaceContiguousSpecifiers (replacing %lu rows, %lu of them not banners)", (unsigned long)old.count, (unsigned long)WithoutFollowUps(self, old).count]);
    NSArray *oldKept = WithoutFollowUps(self, old), *kept = WithoutFollowUps(self, specs);
    if (oldKept == old && kept == specs) {
        %orig(old, specs, animated);
        return;
    }
    if (!oldKept.count) { if (kept.count) MLog(@"alert banner replace with other rows skipped (nothing of it is in the list)"); return; }
    %orig(oldKept, kept, animated);
}
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (!MSTestFlag("/tmp/macsettings-debug")) return;
    NSArray *all = MSBDMLLive(self);
    NSUInteger n = 0; for (id ident in MSBDMLIdentifiers(self, all)) if (IsFollowUpID(ident)) n++;
    MLog([NSString stringWithFormat:@"main list shown: %lu rows, alert banners in it: %lu", (unsigned long)all.count, (unsigned long)n]);
}
%new
- (id)dm_sshEnabled:(id)specifier { return @(SSHOn()); }
%new
- (void)dm_setSSH:(id)value specifier:(id)specifier { MSSetSSH([value boolValue]); }
%new
- (id)dm_homeBarEnabled:(id)specifier { return @(HomeBarOn()); }
%new
- (void)dm_setHomeBar:(id)value specifier:(id)specifier { MSSetHomeBar([value boolValue]); }
%end

// ---- iPadOS 18: a home for the rows the sidebar had ----
// 18 builds Settings' root list in SwiftUI (no PSUIPrefsListController), so the rows the hook above puts into the sidebar -- SSH, Home Bar,
// Pointer and Keyboard -- never appeared there, and our Pointer and Keyboard pages could not be reached at all (KT, 25 Oct). They are in our
// group at the top of General, whose page is still a PSListController on 18.5 (PSGGeneralController), after the Status Bar and Dock rows: the
// sidebar's rows on the sidebar's terms and in its order -- SSH with OpenSSH installed, Home Bar where there is one, Pointer while a trackpad or
// mouse is attached, Keyboard while a hardware keyboard is attached -- and the rows follow a device attached or detached while General is open,
// as the sidebar's did. Pointer and Keyboard open our own pages, as on 15-17 (KT, 28 Oct: "Keyboard stuff shortcuts should be there too"); our
// groups at the top of Apple's Trackpad / Mouse and Hardware Keyboard pages stay as well (AppleGroups18.x), and Apple's own rows are left where
// they are (NativeRows.x hides them on 15-17 only). Only where the SwiftUI root is in use: 15-17 keep their sidebar rows and nothing else.
// Nothing happens when General's page is not as expected (no such class, another -specifiers, its insert call of another shape).
@interface MSGeneralRowsTarget : NSObject
@end
@implementation MSGeneralRowsTarget
- (id)dm_sshEnabled:(id)specifier { return @(SSHOn()); }
- (void)dm_setSSH:(id)value specifier:(id)specifier { MSSetSSH([value boolValue]); }
- (id)dm_homeBarEnabled:(id)specifier { return @(HomeBarOn()); }
- (void)dm_setHomeBar:(id)value specifier:(id)specifier { MSSetHomeBar([value boolValue]); }
@end
// Our own rows in General (MSBD_G18_MARK set; in one group of ours, MSBD_G18_GROUP_ID, shared with the Status Bar and Dock rows: common/
// General18Group.h): any of these there means ours are in.
static BOOL MSGeneralHasOurRows(NSArray *specs) {
    for (id sp in specs) if (MSBDG18IsOurs(sp) && [@[kSwitchID, kHomeBarSwitchID, @"MAC_POINTER", @"MAC_KEYBOARD"] containsObject:MSBDG18Ident(sp) ?: @""]) return YES;
    return NO;
}
// (a method's return and argument types, offsets aside -- "v36@0:8@16q24B32" on 18.5 -- as expected; logged when not)
static BOOL MSMethodTypesAre(Class c, SEL sel, const char *ret, NSArray<NSString *> *args) {
    Method m = c ? class_getInstanceMethod(c, sel) : NULL;
    BOOL ok = m && method_getNumberOfArguments(m) == args.count + 2;
    if (ok) { char r[16] = {0}; method_getReturnType(m, r, sizeof(r)); ok = strcmp(r, ret) == 0; }
    for (NSUInteger i = 0; ok && i < args.count; i++) {
        char a[16] = {0};
        method_getArgumentType(m, (unsigned)(i + 2), a, sizeof(a));
        ok = strcmp(a, args[i].UTF8String) == 0;
    }
    if (!ok) MLog([NSString stringWithFormat:@"iPadOS 18: -[%@ %@] is %s here: our rows stay out", NSStringFromClass(c), NSStringFromSelector(sel), m ? method_getTypeEncoding(m) : "missing"]);
    return ok;
}
// (General's page hands out a frozen copy of its list on 18.5 -- __NSFrozenArrayM, nothing can be put into it -- so the rows go in through the
//  page's own insert call, the one General uses itself when a trackpad turns up, right after the list is handed out; again after a reload)
// (brief 428: while our rows are in Settings' sidebar -- statusbar/macstatusbarsettings/SidebarRows18.x, by dlsym: MacStatusBarSettings loads with
//  Settings too -- the same rows are handed over there instead, and General keeps none of them)
BOOL MSInSidebar18(void) {   // (NativeRows.x asks too)
    static BOOL (*active)(void);
    if (!active) active = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDSidebar18Active");
    return active && active();
}
static NSArray *MSGeneralRows(void) {
    static MSGeneralRowsTarget *target;
    if (!target) target = [MSGeneralRowsTarget new];
    NSMutableArray *rows = [NSMutableArray array];
    if (MSBDSSHInstalled()) {
        PSSpecifier *sw = [PSSpecifier preferenceSpecifierNamed:TX(@"SSH") target:target set:@selector(dm_setSSH:specifier:) get:@selector(dm_sshEnabled:) detail:nil cell:6 edit:nil];
        [sw setIdentifier:kSwitchID];
        [sw setProperty:SSHIcon() forKey:@"iconImage"];
        [rows addObject:sw];
    }
    if (HBPillState() != 1) {
        PSSpecifier *hb = [PSSpecifier preferenceSpecifierNamed:TX(@"Home Bar") target:target set:@selector(dm_setHomeBar:specifier:) get:@selector(dm_homeBarEnabled:) detail:nil cell:6 edit:nil];
        [hb setIdentifier:kHomeBarSwitchID];
        [hb setProperty:HomeBarIcon() forKey:@"iconImage"];
        [rows addObject:hb];
    }
    if (MSPointerDeviceAttached()) [rows addObject:MSPointerRowSpecifier(target)];   // Pointer: only with a trackpad or mouse (as in the sidebar)
    if (MSKeyboardAttached()) [rows addObject:MSKeyboardRowSpecifier(target)];       // Keyboard: only with a hardware keyboard (as in the sidebar)
    return rows;
}
static __weak PSListController *gMSGeneral18Page;   // (General's page: our rows back in if the sidebar turns out not as expected)
static void MSGeneralInsertOurRows(PSListController *list) {
    gMSGeneral18Page = list;
    if (MSInSidebar18()) {
        NSUInteger n = MSBDG18RemoveOurs(list, @[kSwitchID, kHomeBarSwitchID, @"MAC_POINTER", @"MAC_KEYBOARD"]);
        if (n) MLog([NSString stringWithFormat:@"iPadOS 18: our rows are in the sidebar: %lu out of General", (unsigned long)n]);
        return;
    }
    NSArray *specs = ((id (*)(id, SEL))objc_msgSend)(list, @selector(specifiers));
    if (![specs isKindOfClass:[NSArray class]] || MSGeneralHasOurRows(specs)) return;
    SEL ins = NSSelectorFromString(@"insertContiguousSpecifiers:atIndex:animated:");
    if (!MSMethodTypesAre(object_getClass(list), ins, "v", @[@"@", @"q", @"B"])) return;
    NSArray *rows = MSGeneralRows();
    if (!rows.count) return;
    // (in our group right below General's first group -- its header card; About and the rest start the second group --, after the Status Bar and
    //  Dock rows: the group is made by whichever of us comes first, common/General18Group.h)
    if (!MSBDG18Put(list, rows, @[@"MSBD_PL_MacStatusBarPrefs", @"MAC_DESKTOP", @"MAC_WINDOWS", @"MSBD_PL_DockMagnificationPrefs", @"MAC_LOCK_SCREEN", @"MAC_OPTIMIZE_PERFORMANCE", @"MAC_WEB_APPS", @"MAC_DISPLAYS"])) return;
    NSUInteger at = 0; specs = ((id (*)(id, SEL))objc_msgSend)(list, @selector(specifiers));
    for (NSUInteger i = 0; i < specs.count; i++) if (rows.count && specs[i] == rows[0]) { at = i; break; }
    gVisibleSSHList = list;
    DMRegisterSSHSync();
    MSPointerWatchSidebar(list);   // (a device attached or detached, the pointer style changed: General is reloaded as the sidebar was)
    MSKeyboardWatchSidebar(list);
    MLog([NSString stringWithFormat:@"iPadOS 18: %lu row(s) of ours put into General at %lu of %lu", (unsigned long)rows.count, (unsigned long)at, (unsigned long)specs.count]);
}
%group General18
%hook PSGGeneralController
- (id)specifiers {
    id specs = %orig;
    if (![specs isKindOfClass:[NSArray class]]) return specs;
    if (MSInSidebar18()) { gMSGeneral18Page = (PSListController *)self; if (!MSGeneralHasOurRows(specs)) return specs; }   // (in the sidebar: none of ours in General)
    else if (MSGeneralHasOurRows(specs)) return specs;
    // (once the list is handed out, on the next turn of the main loop; asked for again and again while it is built: one try a second at most --
    //  with nothing of ours to show, no try after try)
    static const void *kTriedKey = &kTriedKey;
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    NSNumber *tried = objc_getAssociatedObject(self, kTriedKey);
    if (tried && now - tried.doubleValue < 1.0) return specs;
    objc_setAssociatedObject(self, kTriedKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak PSListController *weakSelf = (PSListController *)self;
    dispatch_async(dispatch_get_main_queue(), ^{ PSListController *l = weakSelf; if (l) MSGeneralInsertOurRows(l); });
    return specs;
}
%end
%end
// (General's class may come with a framework Settings loads later: looked for as each image is added, installed once)
// Claimed with one atomic compare-and-swap, never a lock held while installing: this runs inside dyld's add-image callback, and if anything under it
// (the hooking, a log) ever loaded an image on the same thread, dyld would call back in here -- a held os_unfair_lock then aborts the process
// (external logic test C5, 25 Oct). Once claimed every later call returns at once.
#include <stdatomic.h>
static void MSGeneral18Install(void) {
    static atomic_int claimed = 0;
    if (atomic_load_explicit(&claimed, memory_order_acquire)) return;
    if (objc_getClass("PSUIPrefsListController")) return;   // (15-17's root: the sidebar's rows, as before)
    Class c = objc_getClass("PSGGeneralController");
    if (!c) return;   // (not loaded yet: looked for again with the next image)
    int expected = 0;
    if (!atomic_compare_exchange_strong(&claimed, &expected, 1)) return;   // (another thread claimed it first)
    if (MSMethodTypesAre(c, @selector(specifiers), "@", @[])) { %init(General18); MLog(@"iPadOS 18: SSH, Home Bar, Pointer and Keyboard go into General"); }
}
static void MSGeneral18ImageAdded(const struct mach_header *mh, intptr_t slide) { MSGeneral18Install(); MSFollowUps18Install(); }
// (brief 428) The same rows handed to Settings' sidebar (SidebarRows18.x), after every library is in (the main queue's first turn), and redrawn there
// on what redraws them in a list: SSH's state (its helper says when it has written it; read again for a helper from before), a trackpad, mouse or
// keyboard attached or detached, the pointer style, the home bar found or not. Where our rows move between the sidebar and General while General is
// open (the sidebar not as expected after all), General gets ours again or loses them.
static void MSSidebar18Hand(void) {
    static BOOL handed = NO;   // (once: the first turn, or before it when the sidebar is laid out already, 0478)
    if (handed) return;
    handed = YES;
    void (*provide)(NSString *, NSArray *(^)(void)) = (void (*)(NSString *, NSArray *(^)(void)))dlsym(RTLD_DEFAULT, "MSBDSidebar18Provide");
    void (*reload)(void) = (void (*)(void))dlsym(RTLD_DEFAULT, "MSBDSidebar18Reload");
    if (!provide || !reload || objc_getClass("PSUIPrefsListController")) return;
    provide(@"macsettings", ^NSArray *{ return MSGeneralRows(); });
    void (^now)(int) = ^(int t) { reload(); };
    void (^soon)(int) = ^(int t) { DMSSHWhenDone(^{ reload(); }); };   // (never at once: the helper has not written the new state yet, and the switch would jump back)
    static int t[8];
    notify_register_dispatch(kMSBDSSHStateNote, &t[0], dispatch_get_main_queue(), now);
    notify_register_dispatch("com.besiktasliseba.sshtoggle.enable", &t[1], dispatch_get_main_queue(), soon);
    notify_register_dispatch("com.besiktasliseba.sshtoggle.disable", &t[2], dispatch_get_main_queue(), soon);
    notify_register_dispatch(kMSBDSSHAskNote, &t[3], dispatch_get_main_queue(), soon);
    notify_register_dispatch(MSBD_POINTER_CHANGED, &t[4], dispatch_get_main_queue(), now);
    notify_register_dispatch(MSBD_KEYBOARD_CHANGED, &t[5], dispatch_get_main_queue(), now);
    notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &t[6], dispatch_get_main_queue(), now);
    notify_register_dispatch("com.besiktasliseba.machomebar.pill.changed", &t[7], dispatch_get_main_queue(), now);
    [[NSNotificationCenter defaultCenter] addObserverForName:@"MSBDSidebar18Changed" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        PSListController *l = gMSGeneral18Page;
        if (l) MSGeneralInsertOurRows(l);
    }];
}
// Settings' own group of updates of the main list's table (15-17): inside it our insert guard leaves the rows to Settings (common/MainListRows.h).
%group MainListUpdates
%hook UITableView
- (void)beginUpdates {
    id list = self.dataSource;
    if ([list isKindOfClass:objc_getClass("PSUIPrefsListController")] && MSBDMLTableObject(list) == self) MSBDMLUpdatesBegin(list, self);
    %orig;
}
- (void)endUpdates {
    MSBDMLUpdatesEnd(self);
    %orig;
}
%end
%end
%ctor {
    %init;
    if (objc_getClass("PSUIPrefsListController")) { %init(MainListUpdates); }
    if (!objc_getClass("PSUIPrefsListController")) _dyld_register_func_for_add_image(MSGeneral18ImageAdded);   // (15-17: the sidebar's rows, as before; 18: General's rows and the list's alert banners)
    if (!objc_getClass("PSUIPrefsListController") && objc_getClass("PSListController")) {   // (18: the same rows in the sidebar, brief 428)
        [[NSNotificationCenter defaultCenter] addObserverForName:@"MSBDSidebar18NeedsRows" object:nil queue:nil usingBlock:^(NSNotification *n) { MSSidebar18Hand(); }];
        dispatch_async(dispatch_get_main_queue(), ^{ MSSidebar18Hand(); });
    }
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 18) MSBDCCModuleRegisterWhenLoaded();   // (15-17: Control Center's page lists RAM & CPU; 18 has no such page)
}
