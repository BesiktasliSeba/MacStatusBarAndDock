// ChoicyLets.h -- whether Choicy lets a tweak into a program, read one way everywhere (703). Its list for every process does not count where a program's own
// configuration overwrites it (Choicy: Overwrite Global Tweak Configuration): a Mac Status Bar kept out of games that way, and let into SpringBoard, was taken for
// switched off while it ran, and the window engines it holds back were let in again. Choicy's settings are read, never written, here.
#pragma once
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <unistd.h>
#include <os/lock.h>

#define kMSBDChoicyLetsFile "/var/jb/var/mobile/Library/Preferences/com.opa334.choicyprefs.plist"
#ifndef MSBD_CHOICY_READ   // (the root helper reads the user's files as the user)
#define MSBD_CHOICY_READ(path) [NSDictionary dictionaryWithContentsOfFile:(path)]
#endif
#ifndef MSBD_CHOICY_DIR
#define MSBD_CHOICY_DIR "/var/jb/usr/lib/TweakInject"
#endif
static NSString *const kMSBDChoicySpringBoard = @"com.apple.springboard";

static inline BOOL MSBDChoicyYes(id v) { return ([v isKindOfClass:[NSNumber class]] || [v isKindOfClass:[NSString class]]) && [v boolValue]; }   // (a value that is no switch is off)
static inline NSDictionary *MSBDChoicyOwn(NSDictionary *choicy, NSString *bundle) {   // the program's own configuration, where it is in force
    NSDictionary *apps = [choicy isKindOfClass:[NSDictionary class]] && [choicy[@"appSettings"] isKindOfClass:[NSDictionary class]] ? choicy[@"appSettings"] : nil;
    NSDictionary *own = [apps[bundle] isKindOfClass:[NSDictionary class]] ? apps[bundle] : nil;
    return MSBDChoicyYes(own[@"customTweakConfigurationEnabled"]) ? own : nil;
}
static inline BOOL MSBDChoicyGlobalCounts(NSDictionary *choicy, NSString *bundle) { return !MSBDChoicyYes(MSBDChoicyOwn(choicy, bundle)[@"overwriteGlobalTweakConfiguration"]); }
static inline BOOL MSBDChoicyLetsIn(NSDictionary *choicy, NSString *lib, NSString *bundle) {
    if (![choicy isKindOfClass:[NSDictionary class]]) return YES;
    NSArray *all = choicy[@"globalDeniedTweaks"];
    if ([all isKindOfClass:[NSArray class]] && [all containsObject:lib] && MSBDChoicyGlobalCounts(choicy, bundle)) return NO;
    NSDictionary *own = MSBDChoicyOwn(choicy, bundle);
    if (!own) return YES;
    if (MSBDChoicyYes(own[@"tweakInjectionDisabled"])) return NO;
    id m = own[@"allowDenyMode"];
    NSInteger mode = !m ? 1 : [m isKindOfClass:[NSNumber class]] ? [m integerValue] : 0;   // (1: only the named ones; 2: all but the named ones; else unknown: let in)
    NSArray *list = mode == 2 ? own[@"deniedTweaks"] : own[@"allowedTweaks"];
    BOOL named = [list isKindOfClass:[NSArray class]] && [list containsObject:lib];
    return mode == 2 ? !named : mode == 1 ? named : YES;
}
// Now, for SpringBoard: the file read again only when it changed. (Choicy taken off again leaves its file behind: it says nothing then.)
static inline BOOL MSBDChoicyLetsInNow(NSString *lib) {
    static NSDictionary *choicy; static struct timespec at; static off_t size = -1; static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
    struct stat st;
    if ((access(MSBD_CHOICY_DIR "/ChoicySB.dylib", F_OK) != 0 && access(MSBD_CHOICY_DIR "/Choicy.dylib", F_OK) != 0) || stat(kMSBDChoicyLetsFile, &st) != 0) return YES;
    os_unfair_lock_lock(&lock);
    if (st.st_mtimespec.tv_sec != at.tv_sec || st.st_mtimespec.tv_nsec != at.tv_nsec || st.st_size != size) { choicy = MSBD_CHOICY_READ(@kMSBDChoicyLetsFile); at = st.st_mtimespec; size = st.st_size; }
    NSDictionary *c = choicy;
    os_unfair_lock_unlock(&lock);
    return MSBDChoicyLetsIn(c, lib, kMSBDChoicySpringBoard);
}
