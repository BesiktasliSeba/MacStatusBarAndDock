// NativeRows.x -- while our Pointer and Keyboard rows are in the Settings sidebar, Apple's own entries for the same settings are taken out of their
// pages, so each setting has one place (MacStatusBar&Dock, 2026-09-25): Accessibility > Pointer Control and General > Trackpad & Mouse (our Pointer
// page shows them, live) while a trackpad or mouse is attached; General > Keyboard > Hardware Keyboard (our Keyboard page shows it) while a hardware
// keyboard is attached. Without the device our row is not there, and Apple's pages are left exactly as they are.
// Done right after Apple's page has built (or rebuilt) its list, through the list's own remove call (see common/NativeEmbed.h).
#import <UIKit/UIKit.h>
#import <unistd.h>
#import <objc/runtime.h>
#import "../common/NativeEmbed.h"

BOOL MSPointerDeviceAttached(void);
BOOL MSKeyboardAttached(void);
BOOL MSInSidebar18(void);   // MacSettings.x (18: our rows are in Settings' sidebar, not in General)

// Hold switch (1.9.4, brief 0478b): 1 = on iPadOS 18 too while our rows are in the sidebar; 0 = Apple's rows stay there, as before.
#define MSBD_NATIVE18_HIDE_SHIPPED 1

@interface PSListController : UIViewController
- (void)reloadSpecifiers;
@end


static void NRLog(UIViewController *list, NSString *what, NSArray *specs) {   // (debug builds: which call brought Apple's row in)
#if DEBUG
    if (access("/tmp/macsettings-debug", F_OK) != 0) return;
    NSMutableString *ids = [NSMutableString string];
    for (id sp in specs) [ids appendFormat:@" %@", [sp identifier]];
    FILE *f = fopen("/tmp/macsettings.log", "a");
    if (f) { fprintf(f, "[nativerows] %s %s:%s\n", NSStringFromClass([list class]).UTF8String, what.UTF8String, ids.UTF8String); fclose(f); }
#endif
}

// Apple's pages also add these rows later, once they learn a device is attached (General adds Trackpad & Mouse a moment after it appears): such an
// insert is simply left out (nothing reaches the table, so it stays in step).
// Only while our rows are in the sidebar at all: on 15-17 they are added by MacSettings.x's hook of the UIKit root list (PSUIPrefsListController);
// iPadOS 18 builds that root in SwiftUI, and ours are in it by another way (statusbar/macstatusbarsettings/SidebarRows18.x, brief 428). Where that way
// is not there our rows are in a group of ours in General and Apple's stay as they are; before 428 taking them out on 18 left no way to the
// trackpad, Pointer Control and Hardware Keyboard settings at all (24 Oct).
static BOOL MSOurRowsInSidebar(void) {
    static int uikit = -1;
    if (uikit < 0) uikit = objc_getClass("PSUIPrefsListController") != Nil;
    return uikit == 1 || (MSBD_NATIVE18_HIDE_SHIPPED && MSInSidebar18());
}
static NSArray *MSNativeRowsHidden(UIViewController *list) {
    if (!MSOurRowsInSidebar()) return nil;
    NSString *c = NSStringFromClass([list class]);
    if ([c isEqualToString:@"AccessibilitySettingsController"]) return MSPointerDeviceAttached() ? @[@"POINTER_CONTROL"] : nil;
    if ([c isEqualToString:@"PSGGeneralController"]) return MSPointerDeviceAttached() ? @[@"POINTERS"] : nil;
    if ([c isEqualToString:@"KeyboardController"]) return MSKeyboardAttached() ? @[@"Hardware Keyboard", @"HardwareKeyboard"] : nil;   // (15-17; 18)
    return nil;
}
static NSArray *MSNativeRowsKept(UIViewController *list, NSArray *specs, NSString *what) {
    NSArray *hidden = MSNativeRowsHidden(list);
    if (!hidden.count) return specs;
    NSMutableArray *kept = [NSMutableArray array];
    for (id sp in specs) if (![hidden containsObject:[sp identifier] ?: @""]) [kept addObject:sp];
    if (kept.count != specs.count) NRLog(list, [what stringByAppendingString:@" (left out)"], specs);
    return kept;
}
%hook PSListController
- (void)insertSpecifier:(id)spec atIndex:(long long)index animated:(BOOL)animated {
    if (spec && !MSNativeRowsKept((UIViewController *)self, @[spec], @"insert at index").count) return;
    %orig;
}
- (void)insertSpecifier:(id)spec afterSpecifierID:(id)ident animated:(BOOL)animated {
    if (spec && !MSNativeRowsKept((UIViewController *)self, @[spec], @"insert after id").count) return;
    %orig;
}
- (void)insertSpecifier:(id)spec afterSpecifier:(id)other animated:(BOOL)animated {
    if (spec && !MSNativeRowsKept((UIViewController *)self, @[spec], @"insert after").count) return;
    %orig;
}
- (void)insertContiguousSpecifiers:(NSArray *)specs atIndex:(long long)index animated:(BOOL)animated {
    NSArray *kept = MSNativeRowsKept((UIViewController *)self, specs, @"insert contiguous");
    if (specs.count && !kept.count) return;
    %orig(kept, index, animated);
}
- (void)insertContiguousSpecifiers:(NSArray *)specs afterSpecifierID:(id)ident animated:(BOOL)animated {
    NSArray *kept = MSNativeRowsKept((UIViewController *)self, specs, @"insert contiguous after id");
    if (specs.count && !kept.count) return;
    %orig(kept, ident, animated);
}
- (void)addSpecifier:(id)spec animated:(BOOL)animated {
    if (spec && !MSNativeRowsKept((UIViewController *)self, @[spec], @"add").count) return;
    %orig;
}
- (void)addSpecifiersFromArray:(NSArray *)specs animated:(BOOL)animated {
    NSArray *kept = MSNativeRowsKept((UIViewController *)self, specs, @"add array");
    if (specs.count && !kept.count) return;
    %orig(kept, animated);
}
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    NSArray *h = MSNativeRowsHidden((UIViewController *)self);
    if (h.count) MSNEHideRows((UIViewController *)self, h);
}
- (void)reloadSpecifiers {
    %orig;
    NSArray *h = MSNativeRowsHidden((UIViewController *)self);
    if (h.count) MSNEHideRows((UIViewController *)self, h);
}
%end

// iPadOS 18: our rows move between the sidebar and General while Settings runs (a list of Settings' that is not as expected): Apple's page on screen
// builds its list again, with its rows back, or without them.
static __weak UIViewController *gNRPage;
static BOOL gNRThen;   // (our rows were in the sidebar when it came up)
%group Native18
%hook PSListController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    NSString *c = NSStringFromClass([self class]);
    if ([c isEqualToString:@"AccessibilitySettingsController"] || [c isEqualToString:@"PSGGeneralController"] || [c isEqualToString:@"KeyboardController"]) { gNRPage = (UIViewController *)self; gNRThen = MSInSidebar18(); }
}
%end
%end
%ctor {
    %init;
    if (objc_getClass("PSUIPrefsListController") || !objc_getClass("PSListController") || !MSBD_NATIVE18_HIDE_SHIPPED) return;
    %init(Native18);
    [[NSNotificationCenter defaultCenter] addObserverForName:@"MSBDSidebar18Changed" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        PSListController *l = (PSListController *)gNRPage;
        if (!l || gNRThen == MSInSidebar18() || ![l respondsToSelector:@selector(reloadSpecifiers)]) return;
        gNRThen = !gNRThen;
        [l reloadSpecifiers];
    }];
}
