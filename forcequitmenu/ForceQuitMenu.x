// ForceQuitMenu (SpringBoard) -- a red "Force Quit" row in every app icon's Haptic Touch menu. On by default; the switch is Settings > Status Bar >
// App Menus.
#import <UIKit/UIKit.h>
#include <notify.h>
#include <dlfcn.h>
#import <objc/runtime.h>
#import <objc/message.h>

extern void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *bundleID, int reasonID, bool report, NSString *description);

@interface SBSApplicationShortcutIcon : NSObject
@end

@interface SBSApplicationShortcutCustomImageIcon : SBSApplicationShortcutIcon
- (id)initWithImageData:(id)imageData dataType:(long long)dataType isTemplate:(bool)isTemplate;
@end

@interface SBSApplicationShortcutItem : NSObject
@property (nonatomic, copy) NSString *type;
@property (nonatomic, copy) NSString *localizedTitle;
@property (nonatomic, copy) SBSApplicationShortcutIcon *icon;
@property (nonatomic, copy) NSString *bundleIdentifierToLaunch;
@end

@interface SBMainSwitcherViewController : UIViewController
+ (instancetype)sharedInstance;
- (void)_deleteAppLayoutsMatchingBundleIdentifier:(NSString *)bundleID;
@end

@interface SBIconView : UIView
- (NSString *)applicationBundleIdentifier;
- (NSString *)applicationBundleIdentifierForShortcuts;
@end

@interface SBHLibraryCategoryPodIconView : SBIconView
@end

static NSString * const kForceQuitShortcutType = @"com.besiktasliseba.forcequitmenu.forcequit";
#include "../common/ShownWords.h"
#define kForceQuitTitle MSBDShownForceQuit()   // (also what Add App to Folder looks for, macsettings/AddToFolder.x)

#define kPrefsChanged "com.besiktasliseba.forcequitmenu/prefsChanged"   // posted by the Settings switch
#define kPrefsDomain  CFSTR("com.besiktasliseba.forcequitmenu")
static BOOL gEnabled = YES;
static void ReadSwitch(void) {
    CFPreferencesAppSynchronize(kPrefsDomain);
    BOOL enabled = YES;   // on until switched off
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("enabled"), kPrefsDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) enabled = CFBooleanGetValue(v); CFRelease(v); }
    gEnabled = enabled;
}

// Killing the process leaves SpringBoard's "recent apps" entry behind, which is
// why the card stays in the app switcher. Swiping a card away does a second
// step we would otherwise skip: deleting that entry. Do the same here. The
// second call catches SpringBoard re-adding the card as the process dies; it
// does nothing if the card is already gone.
#include "../common/QuitPurge.h"
static BOOL FQMethodHasBareTypes(Class c, SEL s, const char *want) {
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    const char *enc = m ? method_getTypeEncoding(m) : NULL;
    if (!enc || !want) return NO;
    char bare[32];
    size_t j = 0;
    for (size_t i = 0; enc[i] && j + 1 < sizeof(bare); i++) {
        if (enc[i] >= '0' && enc[i] <= '9') continue;
        bare[j++] = enc[i];
    }
    bare[j] = '\0';
    return strcmp(bare, want) == 0;
}
static void removeFromAppSwitcher(NSString *bundleID) {
    void (^remove)(void) = ^{
        // iOS 15: SBMainSwitcherViewController. iOS 16+ has SBMainSwitcherControllerCoordinator; both implement -recentAppLayouts and -deleteAppLayoutForDisplayItem:.
        id switcher = [%c(SBMainSwitcherViewController) sharedInstance];
        if (!switcher) {
            Class co = objc_getClass("SBMainSwitcherControllerCoordinator");
            SEL ifExists = NSSelectorFromString(@"sharedInstanceIfExists");
            if (co && [(id)co respondsToSelector:ifExists]) switcher = ((id (*)(id, SEL))objc_msgSend)(co, ifExists);
            else if (co && [(id)co respondsToSelector:@selector(sharedInstance)]) switcher = ((id (*)(id, SEL))objc_msgSend)(co, @selector(sharedInstance));
        }
        SEL recSel = NSSelectorFromString(@"recentAppLayouts"), delItemSel = NSSelectorFromString(@"deleteAppLayoutForDisplayItem:");
        Class swCls = switcher ? object_getClass(switcher) : Nil;
        BOOL hasPerItem = swCls && FQMethodHasBareTypes(swCls, recSel, "@@:") &&
                          (FQMethodHasBareTypes(swCls, delItemSel, "B@:@") || FQMethodHasBareTypes(swCls, delItemSel, "c@:@"));
        NSMutableArray *itemsToDelete = [NSMutableArray array];
        int soloCount = 0, sharedCount = 0;
        if ([switcher respondsToSelector:recSel]) {
            NSArray *layouts = [((id (*)(id, SEL))objc_msgSend)(switcher, recSel) copy];
            SEL allSel = NSSelectorFromString(@"allItems"), bidSel = NSSelectorFromString(@"bundleIdentifier");
            for (id al in ([layouts isKindOfClass:[NSArray class]] ? layouts : @[])) {
                NSArray *all = [al respondsToSelector:allSel] ? ((id (*)(id, SEL))objc_msgSend)(al, allSel) : nil;
                if (![all isKindOfClass:[NSArray class]]) continue;
                for (id it in all) {
                    NSString *ib = [it respondsToSelector:bidSel] ? ((id (*)(id, SEL))objc_msgSend)(it, bidSel) : nil;
                    if ([ib isKindOfClass:[NSString class]] && [ib isEqualToString:bundleID]) {
                        [itemsToDelete addObject:it];
                        if (all.count > 1) sharedCount++; else soloCount++;
                    }
                }
            }
        }
        MSBDQuitPurgeDecision plan = MSBDQuitPurgePlan(true, hasPerItem, false, false, soloCount, sharedCount);
        if (plan.usePerDisplayItemDelete) {
            for (id it in itemsToDelete) {
                @try { (void)((BOOL (*)(id, SEL, id))objc_msgSend)(switcher, delItemSel, it); } @catch (id e) {}
            }
        } else if (plan.useLegacyBundleDelete && [switcher respondsToSelector:@selector(_deleteAppLayoutsMatchingBundleIdentifier:)]) {
            ((void (*)(id, SEL, id))objc_msgSend)(switcher, @selector(_deleteAppLayoutsMatchingBundleIdentifier:), bundleID);
        }
    };
    dispatch_async(dispatch_get_main_queue(), remove);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), remove);
}

// The Force Quit row was tapped: the one force quit, MacStatusBarCore's MSBDForceQuitApp -- the app's window closed by its window engine first
// (with the Stage Manager engine only that window leaves its stage), then the kill and the card. Killing here and deleting every layout that holds
// the app took the whole Stage Manager desktop with it, 1.3.5 logic test H1. Without MacStatusBarCore loaded: the plain kill.
static void FQForceQuit(NSString *bundleID) {
    static void (*forceQuit)(NSString *) = NULL;
    if (!forceQuit) forceQuit = (void (*)(NSString *))dlsym(RTLD_DEFAULT, "MSBDForceQuitApp");
    if (forceQuit) { forceQuit(bundleID); return; }
    // (as the App Switcher's swipe-up: its card deleted -- SpringBoard's own kill -- and the same "User Initiated Quit" request, reason 1, so iOS
    //  takes the app as quit by the user and does not launch it in the background again; reason 5 was a plain "Force Quit", see MSBDForceQuitApp)
    removeFromAppSwitcher(bundleID);
    BKSTerminateApplicationForReasonAndReportWithDescription(bundleID, 1, false, @"killed from app switcher");
}

%hook SBIconView

- (NSArray *)applicationShortcutItems {
    NSArray *orig = %orig;
    if (!gEnabled) return orig;

    NSString *applicationID = nil;
    if ([self respondsToSelector:@selector(applicationBundleIdentifier)]) {
        applicationID = [self applicationBundleIdentifier];
    } else if ([self respondsToSelector:@selector(applicationBundleIdentifierForShortcuts)]) {
        applicationID = [self applicationBundleIdentifierForShortcuts];
    }

    if (!applicationID) {
        return orig;
    }
    SBSApplicationShortcutItem *forceQuitItem = [[%c(SBSApplicationShortcutItem) alloc] init];
    forceQuitItem.type = kForceQuitShortcutType;
    forceQuitItem.localizedTitle = kForceQuitTitle;
    forceQuitItem.bundleIdentifierToLaunch = applicationID;
#if DEBUG
    if (access("/tmp/msb-ctx-subtitle-test", F_OK) == 0) { @try { [forceQuitItem setValue:@"Subtitle test" forKey:@"localizedSubtitle"]; } @catch (id e) {} }   // (debug: a two-line row, for the menu theme)
#endif

    // Bake red into the glyph ourselves, and mark it non-template so
    // iOS doesn't override our color with its own default tint.
    // (made once per light/dark look and kept: it was encoded for every menu -- part of the Dock menu's slow first open, 2026-09-28)
    static NSData *pngs[3];
    UIUserInterfaceStyle style = [UITraitCollection currentTraitCollection].userInterfaceStyle;
    NSUInteger slot = style == UIUserInterfaceStyleDark ? 2 : style == UIUserInterfaceStyleLight ? 1 : 0;
    if (!pngs[slot]) {
        UIImage *symbolImage = [UIImage systemImageNamed:@"xmark.circle"];
        UIImage *redSymbolImage = [symbolImage imageWithTintColor:[UIColor systemRedColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
        pngs[slot] = UIImagePNGRepresentation(redSymbolImage);
    }
    NSData *imageData = pngs[slot];
    forceQuitItem.icon = [[%c(SBSApplicationShortcutCustomImageIcon) alloc] initWithImageData:imageData dataType:0 isTemplate:0];

    if (!orig) {
        return @[forceQuitItem];
    }
    return [orig arrayByAddingObject:forceQuitItem];
}

+ (void)activateShortcut:(SBSApplicationShortcutItem *)item withBundleIdentifier:(NSString *)bundleID forIconView:(id)iconView {
    if ([item.type isEqualToString:kForceQuitShortcutType]) { FQForceQuit(bundleID); return; }
    %orig;
}

%end

// The App Library's icons (SBHLibraryCategoryPodIconView) have their own +activateShortcut:withBundleIdentifier:forIconView:, so the hook above
// never saw them: Force Quit in an App Library icon's menu opened the app instead (SpringBoard launched it with a shortcut it did not know; M1,
// iPadOS 15.6.1, 7 Oct). The same answer there; installed only where the class exists.
%group LibraryPods
%hook SBHLibraryCategoryPodIconView
+ (void)activateShortcut:(SBSApplicationShortcutItem *)item withBundleIdentifier:(NSString *)bundleID forIconView:(id)iconView {
    if ([item.type isEqualToString:kForceQuitShortcutType]) { FQForceQuit(bundleID); return; }
    %orig;
}
%end
%end

// On iOS 15 the icon menu is a regular UIKit context menu, and UIKit draws
// an action's title and icon red when the UIAction is marked destructive
// (this is how the built-in "Remove App" looks). Our shortcut item ends up as
// a UIAction by the time the menu is built, so report it as destructive.
%hook UIAction

- (UIMenuElementAttributes)attributes {
	UIMenuElementAttributes attrs = %orig;
	if (gEnabled && [self.title isEqualToString:kForceQuitTitle]) {   // (switched off there is no row of ours: an action of that name is left as it is)
		attrs |= UIMenuElementAttributesDestructive;
	}
	return attrs;
}

%end

%ctor {
    %init;
    if (objc_getClass("SBHLibraryCategoryPodIconView")) %init(LibraryPods);
    ReadSwitch();
    static int token = 0;
    notify_register_dispatch(kPrefsChanged, &token, dispatch_get_main_queue(), ^(int t) { ReadSwitch(); });
}
