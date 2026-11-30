// OptPerfGuard.h -- reversible user-ownership tracking for system settings toggled on the Optimize Performance page (1.8.9.2).
// Modeled on TailspinGuard.h: opening the page touches nothing; toggling Reduce Transparency or Reduce Motion records the prior value
// and marks our ownership only when we actually changed it. Tapping Restore reverts only settings we own (whose value has not been
// independently changed since), never clobbering pre-existing Accessibility choices the user already had before opening our page.
#ifndef MSBD_OPT_PERF_GUARD_H
#define MSBD_OPT_PERF_GUARD_H

#import <Foundation/Foundation.h>

#ifndef MSBD_OPTPERF_STATE_PATH
#define MSBD_OPTPERF_STATE_PATH "/var/jb/var/mobile/Library/Preferences/com.besiktasliseba.macstatusbar.optperf.plist"
#endif

// Records a user toggle on Optimize Performance.
// state: mutable dictionary { key -> { @"owned": @YES, @"prior": @(BOOL), @"applied": @(BOOL) } }.
// currentSystemVal: live value read from system right before applying newVal.
static inline void MSBDOptPerfNoteToggle(NSMutableDictionary *state, NSString *key, BOOL currentSystemVal, BOOL newVal) {
    if (!state || !key.length) return;
    NSDictionary *entry = [state[key] isKindOfClass:[NSDictionary class]] ? state[key] : nil;
    BOOL owned = [entry[@"owned"] boolValue];
    if (!owned) {
        if (currentSystemVal == newVal) return;
        state[key] = @{
            @"owned": @YES,
            @"prior": @(currentSystemVal),
            @"applied": @(newVal)
        };
        return;
    }
    BOOL prior = [entry[@"prior"] boolValue];
    if (newVal == prior) {
        // User returned the switch to their original pre-page setting: no longer needs restoration.
        [state removeObjectForKey:key];
    } else {
        state[key] = @{
            @"owned": @YES,
            @"prior": @(prior),
            @"applied": @(newVal)
        };
    }
}

static inline BOOL MSBDOptPerfHasOwnedChanges(NSDictionary *state) {
    if (![state isKindOfClass:[NSDictionary class]]) return NO;
    for (NSString *k in state) {
        NSDictionary *e = state[k];
        if ([e isKindOfClass:[NSDictionary class]] && [e[@"owned"] boolValue]) return YES;
    }
    return NO;
}

// Computes { key -> @(priorBool) } for settings we still own, clearing restored entries from state.
// currentValues: optional { key -> @(liveSystemBool) }; if the user already changed a setting externally away from `applied`,
// we drop ownership and leave their newer external choice untouched.
static inline NSDictionary<NSString *, NSNumber *> *MSBDOptPerfTakeRestores(NSMutableDictionary *state, NSDictionary<NSString *, NSNumber *> *currentValues) {
    if (!state) return @{};
    NSMutableDictionary<NSString *, NSNumber *> *restores = [NSMutableDictionary dictionary];
    for (NSString *k in [state.allKeys copy]) {
        NSDictionary *e = [state[k] isKindOfClass:[NSDictionary class]] ? state[k] : nil;
        if (![e[@"owned"] boolValue]) {
            [state removeObjectForKey:k];
            continue;
        }
        BOOL prior = [e[@"prior"] boolValue];
        BOOL applied = [e[@"applied"] boolValue];
        NSNumber *live = currentValues[k];
        if (!live || live.boolValue == applied) {
            restores[k] = @(prior);
        }
        [state removeObjectForKey:k];
    }
    return restores;
}

#endif
