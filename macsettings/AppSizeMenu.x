// AppSizeMenu.x -- adds a disabled, informational "App Size: X" row to a Home Screen icon's Haptic Touch menu. Replicates Lynx's
// "showAppSize" (currently on, never changed).
//
// The row is one of the icon's shortcut items (see the hook below for why).
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <unistd.h>
#import <objc/runtime.h>

#define ASM_DOMAIN CFSTR("com.besiktasliseba.macappsizemenu")
// (App Menus: with the Home Screen settings since 1.9.0.1.) Read once and kept; the switch's own notification reads it again, so it still applies at once. It used to
// synchronize with the preferences daemon on every call, and iOS asks for an icon's shortcut items several times per menu (2026-09-28: part of the
// Dock menu's slow first open after a respring).
static int gASMOn = -1;
static void ASMPrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef u) { gASMOn = -1; }
static BOOL ASMEnabled(void) {
    if (gASMOn >= 0) return gASMOn;
    CFPreferencesAppSynchronize(ASM_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("enabled"), ASM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : YES);   // default on, matching Lynx's current setting
    if (v) CFRelease(v);
    gASMOn = on;
    return on;
}

static NSString *ASMSizeTextNow(NSString *bundleID) {
    if (!bundleID.length) return nil;
    Class proxyClass = NSClassFromString(@"LSApplicationProxy");
    SEL make = NSSelectorFromString(@"applicationProxyForIdentifier:");
    if (!proxyClass || ![(id)proxyClass respondsToSelector:make]) return nil;
    id proxy = ((id (*)(id, SEL, id))objc_msgSend)((id)proxyClass, make, bundleID);
    if (!proxy) return nil;
    long long total = 0;
    if ([proxy respondsToSelector:@selector(staticDiskUsage)]) total += [[proxy valueForKey:@"staticDiskUsage"] longLongValue];
    if ([proxy respondsToSelector:@selector(dynamicDiskUsage)]) total += [[proxy valueForKey:@"dynamicDiskUsage"] longLongValue];
    if (total <= 0) return nil;
    return [NSByteCountFormatter stringFromByteCount:total countStyle:NSByteCountFormatterCountStyleFile];
}

// The size shown in the menu: kept for 5 minutes per app. The disk usage is asked on a background queue (its dynamic part -- the app's data -- can
// take a long moment right after a respring), and the menu waits for it at most 0.08 s: a slow answer is kept for the next open and this menu
// comes up without the row, instead of the whole menu hanging.
static NSMutableDictionary<NSString *, NSArray *> *gASMSizes;   // bundle -> @[text or NSNull, time]
static NSMutableSet<NSString *> *gASMPending;
static dispatch_queue_t ASMQueue(void) { static dispatch_queue_t q; static dispatch_once_t once; dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.appsizemenu", DISPATCH_QUEUE_SERIAL); }); return q; }
static NSString *ASMSizeText(NSString *bundleID) {
    if (!bundleID.length) return nil;
    __block NSArray *hit = nil;
    dispatch_sync(ASMQueue(), ^{ if (!gASMSizes) { gASMSizes = [NSMutableDictionary dictionary]; gASMPending = [NSMutableSet set]; } hit = gASMSizes[bundleID]; });
    if (hit && CFAbsoluteTimeGetCurrent() - [hit[1] doubleValue] < 300.0) return [hit[0] isKindOfClass:[NSString class]] ? hit[0] : nil;
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    __block BOOL start = NO;
    dispatch_sync(ASMQueue(), ^{ if (![gASMPending containsObject:bundleID]) { [gASMPending addObject:bundleID]; start = YES; } });
    if (start) dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *text = ASMSizeTextNow(bundleID);
        dispatch_sync(ASMQueue(), ^{ gASMSizes[bundleID] = @[text ?: (id)[NSNull null], @(CFAbsoluteTimeGetCurrent())]; [gASMPending removeObject:bundleID]; });
        dispatch_semaphore_signal(done);
    });
    if (!start || dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC))) != 0) return hit && [hit[0] isKindOfClass:[NSString class]] ? hit[0] : nil;   // (slow: an older value, else no row this time)
    dispatch_sync(ASMQueue(), ^{ hit = gASMSizes[bundleID]; });
    return [hit[0] isKindOfClass:[NSString class]] ? hit[0] : nil;
}
static NSData *ASMIconPNG(void) {   // (made once: it was encoded for every menu)
    static NSData *png; static dispatch_once_t once;
    dispatch_once(&once, ^{ png = UIImagePNGRepresentation([UIImage systemImageNamed:@"internaldrive"]); });
    return png;
}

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
static NSString * const kASMShortcutType = @"com.besiktasliseba.appsizemenu.size";
#include "../common/ShownWords.h"
static NSString *ASMTitleFormat(void) { return @"App Size: %@"; }   // (made and known again by one format, wherever the size stands in it)

// The row is one of the icon's shortcut items, first in the menu (2026-09-25). It used to be appended through
// -_contextMenuInteraction:overrideSuggestedActionsForConfiguration:, which runs and returns the row, but whose result the Home Screen menu
// does not show (iPad 2, iPadOS 16: never seen; the owner never saw it on the iOS 15 M1 either). Shortcut items are what the menu is built
// from (Force Quit in App Menus is one too). Tapping it does nothing; it is drawn greyed out (UIAction below).
%hook SBIconView
- (NSArray *)applicationShortcutItems {
    NSArray *orig = %orig;
    if (!ASMEnabled()) return orig;
    NSString *bundleID = nil;
    for (NSString *key in @[@"applicationBundleIdentifier", @"applicationBundleIdentifierForShortcuts"]) {
        SEL sel = NSSelectorFromString(key);
        id me = self;
        if ([me respondsToSelector:sel]) { bundleID = ((id (*)(id, SEL))objc_msgSend)(me, sel); if (bundleID.length) break; }
    }
    NSString *sizeText = ASMSizeText(bundleID);
#if DEBUG
    { FILE *f = access("/tmp/macsettings-debug", F_OK) == 0 ? fopen("/tmp/macsettings.log", "a") : NULL;
      if (f) { fprintf(f, "[appsize] menu for %s: %s\n", bundleID.UTF8String ?: "?", sizeText.UTF8String ?: "(no size)"); fclose(f); } }
#endif
    Class itemClass = objc_getClass("SBSApplicationShortcutItem"), iconClass = objc_getClass("SBSApplicationShortcutCustomImageIcon");
    if (!sizeText || !itemClass) return orig;
    SBSApplicationShortcutItem *item = [[itemClass alloc] init];
    item.type = kASMShortcutType;
    item.localizedTitle = [ASMTitleFormat() stringByReplacingOccurrencesOfString:@"%@" withString:sizeText];
    item.bundleIdentifierToLaunch = bundleID;
    NSData *png = ASMIconPNG();
    if (png && iconClass) item.icon = [[iconClass alloc] initWithImageData:png dataType:0 isTemplate:1];
    return [orig isKindOfClass:[NSArray class]] ? [@[item] arrayByAddingObjectsFromArray:orig] : @[item];
}
+ (void)activateShortcut:(SBSApplicationShortcutItem *)item withBundleIdentifier:(NSString *)bundleID forIconView:(id)iconView {
    if ([item respondsToSelector:@selector(type)] && [item.type isEqualToString:kASMShortcutType]) return;   // (informational only)
    %orig;
}
%end
%hook UIAction
- (UIMenuElementAttributes)attributes {
    UIMenuElementAttributes attrs = %orig;
    if (MSBDMadeFrom(ASMTitleFormat(), self.title)) attrs |= UIMenuElementAttributesDisabled;
    return attrs;
}
%end

%ctor {
    %init;
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, ASMPrefsChanged, CFSTR("com.besiktasliseba.macappsizemenu/prefsChanged"), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}
