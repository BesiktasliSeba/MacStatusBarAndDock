// HiddenApps.h -- which apps nothing of ours may list, name or picture (D54, 1.9.4). One rule, read from here by every list of apps we make.
//  - iPadOS 18 lets a person hide an app ("Hide and Require Face ID") or lock it ("Require Face ID"). SpringBoard leaves a hidden app out of its own
//    lists by asking AppProtection.framework (+[APApplication hiddenApplications], SpringBoardHome; -isHidden, SpringBoard's Dock suggestions and
//    App Switcher), but the app stays an installed app with an icon in the icon model: a list made from LaunchServices, from the icons or from the
//    running processes names it. Those lists are ours, so they ask here. (Read from 18.0 and 18.5; the class is not there before iPadOS 18, so the
//    system's part is empty on 15 to 17 and nothing changes there.)
//  - AppHider (a tweak) keeps a list of its own; Finder and the lists built on it have left its apps out since 1.7.2.
// Which one to ask:
//  - MSBDHiddenApps(): both. The lists made of every app there is (Finder, Open With, Force Quit, Sound, Spotlight's windows, the TV's App Library).
//  - MSBDSystemHiddenApps(): iPadOS's own only. The lists a person put together (Go menu, Downloads From, App Window Sizes, shortcuts) and the ones
//    AppHider never changed (Activity Monitor, the memory list, crash notes): AppHider's users see them as before.
//  - MSBDProtectedApps(): iPadOS's hidden and locked ones, for pictures we kept of an app's window: iPadOS covers the app itself with its question
//    and cannot cover our picture. A locked app stays in the lists: opening it brings iPadOS's own question, which belongs to the app's scene.
//  - MSBDAppPictureAllowed(app): the question for every picture we keep of an app's window, asked before one is kept and again before a kept one is
//    drawn (the app may have been locked since). Where iPadOS can lock apps and its lists can not be read, the answer is no for every app.
// Any thread. The system's lists are asked at most once a second, AppHider's file at most every 5 s.
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <os/lock.h>
#include <time.h>

#ifndef MSBD_APPHIDER_FILES   // (the test's own files)
#define MSBD_APPHIDER_FILES @[@"/var/jb/var/mobile/Library/Preferences/lilliana.apphider.plist", @"/var/mobile/Library/Preferences/lilliana.apphider.plist"]
#endif

#ifndef MSBD_HA_CLASS   // (the test's own iPadOS)
#define MSBD_HA_CLASS "APApplication"
#define MSBD_HA_MAJOR ((long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion)
#endif
static inline Class MSBDHAClass(void) {   // (SpringBoard has the framework loaded; Settings may not)
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (!objc_getClass(MSBD_HA_CLASS) && MSBD_HA_MAJOR >= 18)
            dlopen("/System/Library/PrivateFrameworks/AppProtection.framework/AppProtection", RTLD_LAZY);
    });
    return objc_getClass(MSBD_HA_CLASS);
}
static inline BOOL MSBDHACanLock(void) { return MSBD_HA_MAJOR >= 18 || MSBDHAClass() != nil; }   // (can this iPadOS hide or lock an app at all?)
// One of APApplication's lists as bundle ids. The method's type is checked first: a later iPadOS that answers something else gives an empty set.
// *whole (when asked for): NO when the list, or an app in it, could not be read.
static inline NSSet<NSString *> *MSBDHAAskWhole(NSString *list, BOOL *whole) {
    NSMutableSet *out = [NSMutableSet set];
    if (whole) *whole = NO;
    Class c = MSBDHAClass();
    SEL s = NSSelectorFromString(list), idSel = NSSelectorFromString(@"bundleIdentifier");
    Method m = c ? class_getClassMethod(c, s) : NULL;
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    if (!t || t[0] != '@') return out;
    @try {
        id apps = ((id (*)(id, SEL))objc_msgSend)((id)c, s);
        if (![apps isKindOfClass:[NSArray class]] && ![apps isKindOfClass:[NSSet class]]) return out;
        BOOL all = YES;
        for (id a in apps) {
            id b = [a isKindOfClass:[NSString class]] ? a : [a respondsToSelector:idSel] ? ((id (*)(id, SEL))objc_msgSend)(a, idSel) : nil;
            if ([b isKindOfClass:[NSString class]] && [b length]) [out addObject:b]; else all = NO;
        }
        if (whole) *whole = all;
    } @catch (NSException *e) {}
    return out;
}
static inline NSSet<NSString *> *MSBDHAAsk(NSString *list) { return MSBDHAAskWhole(list, NULL); }
static inline NSSet<NSString *> *MSBDHAFromAppHider(void) {
    NSMutableSet *out = [NSMutableSet set];
    for (NSString *f in MSBD_APPHIDER_FILES) {
        NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:f];
        if (!d) continue;
        id on = d[@"isEnabled"], apps = d[@"apps"];
        if ([on respondsToSelector:@selector(boolValue)] && ![on boolValue]) break;
        if ([apps isKindOfClass:[NSArray class]]) for (id b in apps) if ([b isKindOfClass:[NSString class]]) [out addObject:b];
        break;
    }
    return out;
}
enum { kMSBDHAHidden = 0, kMSBDHALocked, kMSBDHAAppHider, kMSBDHALists, kMSBDHAForget };
static inline NSSet<NSString *> *MSBDHAListWhole(int which, BOOL *whole) {   // *whole: NO when it could not be read
    static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
    static NSSet *kept[kMSBDHALists]; static uint64_t at[kMSBDHALists]; static BOOL read[kMSBDHALists];
    uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    if (which == kMSBDHAForget) { os_unfair_lock_lock(&lock); for (int i = 0; i < kMSBDHALists; i++) at[i] = 0; os_unfair_lock_unlock(&lock); return nil; }
    os_unfair_lock_lock(&lock);
    NSSet *have = kept[which];
    BOOL fresh = have && at[which] && now - at[which] < (which == kMSBDHAAppHider ? 5 : 1) * NSEC_PER_SEC, all = read[which];
    os_unfair_lock_unlock(&lock);
    if (fresh) { if (whole) *whole = all; return have; }
    all = YES;
    NSSet *set = [(which == kMSBDHAAppHider ? MSBDHAFromAppHider() : MSBDHAAskWhole(which == kMSBDHAHidden ? @"hiddenApplications" : @"lockedApplications", &all)) copy];
    os_unfair_lock_lock(&lock);
    kept[which] = set; at[which] = now; read[which] = all;
    os_unfair_lock_unlock(&lock);
    if (whole) *whole = all;
    return set;
}
static inline NSSet<NSString *> *MSBDHAList(int which) { return MSBDHAListWhole(which, NULL); }

static inline NSSet<NSString *> *MSBDSystemHiddenApps(void) { return MSBDHAList(kMSBDHAHidden); }
static inline NSSet<NSString *> *MSBDHiddenApps(void) {
    NSSet *system = MSBDSystemHiddenApps(), *hider = MSBDHAList(kMSBDHAAppHider);
    return !system.count ? hider : !hider.count ? system : [system setByAddingObjectsFromSet:hider];
}
static inline NSSet<NSString *> *MSBDProtectedApps(void) {
    NSSet *system = MSBDSystemHiddenApps(), *locked = MSBDHAList(kMSBDHALocked);
    return !system.count ? locked : !locked.count ? system : [system setByAddingObjectsFromSet:locked];
}
static inline BOOL MSBDAppPictureAllowed(NSString *bundle) {   // (may a picture of this app's window be kept, or a kept one drawn?)
    if (!MSBDHACanLock()) return YES;   // (iPadOS 15 to 17)
    BOOL hiddenRead = NO, lockedRead = NO;
    NSSet *hidden = MSBDHAListWhole(kMSBDHAHidden, &hiddenRead), *locked = MSBDHAListWhole(kMSBDHALocked, &lockedRead);
    return bundle.length && hiddenRead && lockedRead && ![hidden containsObject:bundle] && ![locked containsObject:bundle];
}
static inline void MSBDHiddenAppsForget(void) { MSBDHAList(kMSBDHAForget); }   // (the test: the next question asks again)

// iPadOS's hidden apps as the processes and crash files know them: each one's bundle folder (without /private) and its names (executable, shown name).
static inline id MSBDHAValue(id obj, NSString *key) { @try { return [obj valueForKey:key]; } @catch (NSException *e) { return nil; } }
static inline NSString *MSBDHAPlainPath(NSString *p) { return [p hasPrefix:@"/private/"] ? [p substringFromIndex:8] : p; }
static inline id MSBDHAProxy(NSString *bundle) {
    Class c = objc_getClass("LSApplicationProxy");
    SEL s = NSSelectorFromString(@"applicationProxyForIdentifier:");
    return [(id)c respondsToSelector:s] ? ((id (*)(id, SEL, id))objc_msgSend)((id)c, s, bundle) : nil;
}
static inline NSArray<NSString *> *MSBDSystemHiddenAppFolders(void) {
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *b in MSBDSystemHiddenApps()) {
        NSURL *u = MSBDHAValue(MSBDHAProxy(b), @"bundleURL");
        if ([u isKindOfClass:[NSURL class]] && u.path.length > 1) [out addObject:[MSBDHAPlainPath(u.path) stringByAppendingString:@"/"]];
    }
    return out;
}
static inline BOOL MSBDPathInFolders(NSString *path, NSArray<NSString *> *folders) {
    if (!folders.count || !path.length) return NO;
    NSString *p = MSBDHAPlainPath(path);
    for (NSString *f in folders) if ([p hasPrefix:f]) return YES;
    return NO;
}
static inline NSSet<NSString *> *MSBDSystemHiddenAppNames(void) {
    NSMutableSet *out = [NSMutableSet set];
    for (NSString *b in MSBDSystemHiddenApps()) {
        id p = MSBDHAProxy(b);
        for (NSString *k in @[@"bundleExecutable", @"localizedName"]) { NSString *n = MSBDHAValue(p, k); if ([n isKindOfClass:[NSString class]] && n.length) [out addObject:n]; }
    }
    return out;
}

// Stored rows ({bundleID: ...}: the memory page's) without iPadOS's hidden apps: a row may be older than the choice to hide its app.
static inline NSArray *MSBDRowsLessHidden(NSArray *rows) {
    NSSet *hidden = MSBDSystemHiddenApps();
    if (!hidden.count) return rows;
    return [rows filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id r, NSDictionary *bind) {
        return ![r isKindOfClass:[NSDictionary class]] || !r[@"bundleID"] || ![hidden containsObject:r[@"bundleID"]];
    }]];
}

// AltList's `sections` for one of our app pickers, iPadOS's hidden apps left out: AltList knows the system's older "hidden" mark only. Its Visible and
// Hidden sections become its Custom kind, with the rule and the title AltList gives them itself (ATLApplicationSection.m), less those apps. No hidden
// app: the sections as they are.
static inline NSArray *MSBDPickerSections(NSArray *sections) {
    NSMutableArray *ids = [NSMutableArray array];
    NSCharacterSet *odd = [[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_"] invertedSet];
    for (NSString *b in MSBDSystemHiddenApps()) if ([b rangeOfCharacterFromSet:odd].location == NSNotFound) [ids addObject:[NSString stringWithFormat:@"\"%@\"", b]];
    if (!ids.count || ![sections isKindOfClass:[NSArray class]]) return sections;
    NSString *less = [NSString stringWithFormat:@"NOT (atl_bundleIdentifier IN {%@})", [ids componentsJoinedByString:@", "]];
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *s in sections) {
        BOOL visible = [s isKindOfClass:[NSDictionary class]] && [s[@"sectionType"] isEqual:@"Visible"], hidden = [s isKindOfClass:[NSDictionary class]] && [s[@"sectionType"] isEqual:@"Hidden"];
        if (!visible && !hidden) { [out addObject:s]; continue; }
        NSMutableDictionary *m = [s mutableCopy];
        m[@"sectionType"] = @"Custom";
        m[@"sectionName"] = visible ? TX(@"Applications") : TX(@"Hidden Applications");
        m[@"sectionPredicate"] = [NSString stringWithFormat:@"atl_isHidden == %@ AND %@", visible ? @"NO" : @"YES", less];
        [out addObject:m];
    }
    return out;
}
