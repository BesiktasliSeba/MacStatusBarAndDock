// SMClosedPlace.h -- our Stage Manager engine's half of "a window closed while its app runs opens again where it was" , the rule Aerial, Zetsu and
// MilkyWay4 have through gLastWindowFrames (common/WindowSize.h MSBDClosedPlaceKept). Plain Foundation: MSBDStagePlacement.x (DMSMSeenLook,
// DMSMClosedLook, DMSMClosedPlaceOn), MSBDStageModel.x (the state file) and the Mac test tools/test-closedplace.m run this very code.
// Stage Manager keeps nothing of a closed window: its item leaves every stage with its attributes, so a window closed while its app ran opened
// again as a new window (Window Size's place, or Fill, cascaded), where the other engines open it where it was. So the engine keeps its own:
//  - a record per window, by its key (SMWindowKey.h; an app key where windows can't be told apart): its whole window's frame (our title bar and its
//    card) in the points of its screen, that screen's size, whether that is the iPad's own screen (m) or another display's (the TV), the last time
//    it was seen open WITH ITS APP RUNNING (t) and its last interaction time (o). Taken from Stage Manager's own attributes; a full-screen window,
//    or one Stage Manager sizes itself, keeps the frame it had as a window (only t and o move on). Nothing is noted for a window whose app is not
//    running (a window left in its stage after iPadOS ended the app is not "seen open" until the app runs again).
//  - a place per app, the window closed last (Aerial, Zetsu and MilkyWay4 have one window per app; macOS reopens at the window closed last): a
//    window gone from every stage (SMFitPlan.h DMSMFitClosedKeys, Fit's own test) leaves its app its record if the app has not exited since that
//    window was last seen running (MSBDClosedPlaceKept: an App Switcher swipe-quit's window, a force quit's, one closed with its app gone leave
//    none) -- of several gone in one look the newest (t, then o), and a later look's over an earlier one. The record goes either way.
//  - the place is used on the display it was taken on, scaled when that screen's size changed since (a turn, another TV); the app's exit forgets
//    it (MSBDLegacyEngines.x AppExitForget, on every engine); it is kept across a respring in the engine's state file (DMSMClosedPlacesForFile).
//  - App Window Sizes: a size picked for the app in Settings forgets its place, and an open window's frame of that moment is no place of its own any
//    more (x, DMSMSeenSizeChanged) until the window is moved or resized: closed as it is, its app's next window opens at the size just picked.
// Frames and sizes are kept as arrays of numbers ([x, y, w, h], [w, h]): a property list, and nothing of UIKit's here.
#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include "SMWindowKey.h"
#include "SMFitPlan.h"   // (DMSMFitClosedKeys: which windows are gone)
#include "../common/WindowSize.h"   // (MSBDClosedPlaceKept)

#define kDMSMClosedPlacesMax 64   // (one per app; past that the oldest go -- a bound, as the turn's records keep 64)

static NSArray<NSNumber *> *DMSMPlaceRectArr(CGRect r) { return @[@(r.origin.x), @(r.origin.y), @(r.size.width), @(r.size.height)]; }
static BOOL DMSMPlaceNums(id a, NSUInteger count, double *out) {
    if (![a isKindOfClass:[NSArray class]] || [(NSArray *)a count] != count) return NO;
    for (NSUInteger i = 0; i < count; i++) {
        id n = ((NSArray *)a)[i];
        if (![n isKindOfClass:[NSNumber class]] || !isfinite([n doubleValue])) return NO;
        out[i] = [n doubleValue];
    }
    return YES;
}
static CGRect DMSMPlaceArrRect(id a) {   // (CGRectNull: not a frame with a size)
    double v[4];
    if (!DMSMPlaceNums(a, 4, v) || !(v[2] > 0.0) || !(v[3] > 0.0)) return CGRectNull;
    return CGRectMake(v[0], v[1], v[2], v[3]);
}
static CGSize DMSMPlaceArrSize(id a) {   // (CGSizeZero: none)
    double v[2];
    if (!DMSMPlaceNums(a, 2, v) || !(v[0] > 0.0) || !(v[1] > 0.0)) return CGSizeZero;
    return CGSizeMake(v[0], v[1]);
}
// One window seen open in a look (running: its app runs now -- else nothing is noted). f: its whole window in the points of its screen (size scr),
// CGRectNull for none (full screen, a size Stage Manager works out itself): the frame it had as a window stays. main: the iPad's own screen.
// (x: the frame it had, on a screen of the size in xs, when its app's size was changed in Settings: not noted while the window stands there -- a turn
//  of the iPad moves every window by itself: where it stands then is the frame not noted.)
static void DMSMSeenNote(NSMutableDictionary<NSString *, NSDictionary *> *seen, NSString *key, CGRect f, CGSize scr, BOOL main, BOOL running, double now, long long order) {
    if (!seen || ![key isKindOfClass:[NSString class]] || !key.length || !running) return;
    NSMutableDictionary *r = [seen[key] mutableCopy] ?: [NSMutableDictionary dictionary];
    if (!CGRectIsNull(f) && f.size.width > 0.0 && f.size.height > 0.0 && scr.width > 0.0 && scr.height > 0.0) {
        CGRect x = DMSMPlaceArrRect(r[@"x"]);
        BOOL turned = !CGRectIsNull(x) && !CGSizeEqualToSize(DMSMPlaceArrSize(r[@"xs"]), scr);
        if (turned) { r[@"x"] = DMSMPlaceRectArr(f); r[@"xs"] = @[@(scr.width), @(scr.height)]; }
        else if (CGRectIsNull(x) || fabs(x.origin.x - f.origin.x) > 1.0 || fabs(x.origin.y - f.origin.y) > 1.0 || fabs(x.size.width - f.size.width) > 1.0 || fabs(x.size.height - f.size.height) > 1.0) {
            [r removeObjectsForKeys:@[@"x", @"xs"]];
            r[@"f"] = DMSMPlaceRectArr(f);
            r[@"s"] = @[@(scr.width), @(scr.height)];
            r[@"m"] = @(main ? YES : NO);
        }
    }
    r[@"t"] = @(now);
    r[@"o"] = @(order);
    seen[key] = r;
}
// The app's size was changed in Settings (App Window Sizes): where its open windows stand now is no place of theirs any more (x, above).
static void DMSMSeenSizeChanged(NSMutableDictionary<NSString *, NSDictionary *> *seen, NSString *bundle) {
    if (!bundle.length) return;
    for (NSString *k in seen.allKeys) {
        if (![DMSMKeyBundle(k) isEqualToString:bundle] || !seen[k][@"f"]) continue;
        NSMutableDictionary *r = [seen[k] mutableCopy];
        r[@"x"] = r[@"f"]; r[@"xs"] = r[@"s"] ?: @[];
        [r removeObjectsForKeys:@[@"f", @"s", @"m"]];
        seen[k] = r;
    }
}
// A look's decision. Every window of `seen` -- of the app `app` only, when given (the look where its window opens) -- that `present` (every window
// of every stage, the hidden ones too) has no more is gone: its record leaves `seen`, and is its app's place in `closed` when the app has not
// exited since it was last seen running (exitedAt: app -> its last exit) and it has a frame. Returns the apps given a place, by name; the gone
// windows that left none go to droppedOut (for the log). present nil (the stages not read): nothing is gone.
static NSArray<NSString *> *DMSMClosedTake(NSMutableDictionary<NSString *, NSDictionary *> *seen, NSSet<NSString *> *present, NSDictionary<NSString *, NSNumber *> *exitedAt,
                                           NSMutableDictionary<NSString *, NSDictionary *> *closed, NSString *app, NSMutableArray<NSString *> *droppedOut) {
    if (!seen.count || !present || !closed) return @[];
    NSMutableArray<NSString *> *mine = [NSMutableArray array];
    for (NSString *k in seen) if (!app.length || [DMSMKeyBundle(k) isEqualToString:app]) [mine addObject:k];
    NSSet<NSString *> *gone = DMSMFitClosedKeys(mine, present, nil);
    NSMutableDictionary<NSString *, NSDictionary *> *best = [NSMutableDictionary dictionary];
    for (NSString *k in [gone.allObjects sortedArrayUsingSelector:@selector(compare:)]) {
        NSDictionary *r = seen[k];
        [seen removeObjectForKey:k];
        NSString *b = DMSMKeyBundle(k);
        double t = [r[@"t"] isKindOfClass:[NSNumber class]] ? [r[@"t"] doubleValue] : 0.0;
        double ex = [exitedAt[b] isKindOfClass:[NSNumber class]] ? [exitedAt[b] doubleValue] : 0.0;
        if (!b.length || CGRectIsNull(DMSMPlaceArrRect(r[@"f"])) || CGSizeEqualToSize(DMSMPlaceArrSize(r[@"s"]), CGSizeZero) || !MSBDClosedPlaceKept(t, ex)) {
            if (droppedOut) [droppedOut addObject:k];
            continue;
        }
        NSDictionary *was = best[b];
        double wt = [was[@"t"] doubleValue];
        if (!was || t > wt || (t == wt && [r[@"o"] longLongValue] > [was[@"o"] longLongValue])) best[b] = r;
    }
    for (NSString *b in best) { NSDictionary *r = best[b]; closed[b] = @{@"f": r[@"f"], @"s": r[@"s"], @"m": r[@"m"] ?: @YES, @"t": r[@"t"] ?: @0}; }
    while (closed.count > kDMSMClosedPlacesMax) {   // (the oldest go)
        NSString *oldest = nil; double ot = 0;
        for (NSString *b in closed) { double t = [closed[b][@"t"] doubleValue]; if (!oldest || t < ot || (t == ot && [b compare:oldest] == NSOrderedAscending)) { oldest = b; ot = t; } }
        [closed removeObjectForKey:oldest];
    }
    return [best.allKeys sortedArrayUsingSelector:@selector(compare:)];
}
// The app's place for a window opening on a display (main: the iPad's own screen) whose screen is scr: CGRectNull when it has none there. Scaled
// from the screen it was taken on when that one's size differs, in proportion, as a place before full screen is after a turn (DMSMToggleZoom).
static CGRect DMSMClosedPlaceIn(NSDictionary *place, BOOL main, CGSize scr) {
    if (![place isKindOfClass:[NSDictionary class]]) return CGRectNull;
    CGRect f = DMSMPlaceArrRect(place[@"f"]);
    CGSize was = DMSMPlaceArrSize(place[@"s"]);
    BOOL on = [place[@"m"] isKindOfClass:[NSNumber class]] ? [place[@"m"] boolValue] : YES;
    if (CGRectIsNull(f) || CGSizeEqualToSize(was, CGSizeZero) || (on ? YES : NO) != (main ? YES : NO)) return CGRectNull;
    if (scr.width > 1.0 && scr.height > 1.0 && !CGSizeEqualToSize(was, scr))
        f = CGRectMake(f.origin.x * scr.width / was.width, f.origin.y * scr.height / was.height, f.size.width * scr.width / was.width, f.size.height * scr.height / was.height);
    return f;
}
// The places as the state file keeps them (app -> {f, s, m}), and back (anything not as written is left out; t 0: older than any of this run).
static NSDictionary *DMSMClosedPlacesForFile(NSDictionary<NSString *, NSDictionary *> *closed) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSString *b in closed) {
        NSDictionary *p = closed[b];
        if (CGRectIsNull(DMSMPlaceArrRect(p[@"f"])) || CGSizeEqualToSize(DMSMPlaceArrSize(p[@"s"]), CGSizeZero)) continue;
        out[b] = @{@"f": p[@"f"], @"s": p[@"s"], @"m": @([p[@"m"] boolValue] ? YES : NO)};
    }
    return out;
}
static NSMutableDictionary<NSString *, NSDictionary *> *DMSMClosedPlacesFromFile(id saved) {
    NSMutableDictionary<NSString *, NSDictionary *> *out = [NSMutableDictionary dictionary];
    if (![saved isKindOfClass:[NSDictionary class]]) return out;
    for (id b in saved) {
        id p = ((NSDictionary *)saved)[b];
        if (![b isKindOfClass:[NSString class]] || ![(NSString *)b length] || DMSMKeyUid(b) || ![p isKindOfClass:[NSDictionary class]]) continue;
        if (CGRectIsNull(DMSMPlaceArrRect(p[@"f"])) || CGSizeEqualToSize(DMSMPlaceArrSize(p[@"s"]), CGSizeZero) || ![p[@"m"] isKindOfClass:[NSNumber class]]) continue;
        out[b] = @{@"f": p[@"f"], @"s": p[@"s"], @"m": p[@"m"], @"t": @0};
    }
    return out;
}
