// DriveStorageState.h -- the root helper's drive breakdown result as a property list (1.9.1; common/DriveStorage.h):
// { v: 1, results: [ { key, mount, source, name, total, free, used, bytes, entries, unreadable, kinds: [6 numbers], top: [ {name, bytes} ] } ] }
// The helper (macsettings/sshtoggled/DriveStorageMeasure.h) writes it for Settings to show; MSBDDSStateFrom checks it as the
// helper writes it (a bad, incomplete or hostile file gives nil: no drive row, Apple's page unchanged). Foundation only, so the
// Mac test runs this very code.
#pragma once
#import <Foundation/Foundation.h>
#include <CoreFoundation/CoreFoundation.h>
#include "DriveStorage.h"

static inline BOOL MSBDDSTopNameValid(NSString *tn) {
    if (![tn isKindOfClass:NSString.class] || tn.length == 0) return NO;
    const char *u = tn.UTF8String;
    if (!u || strlen(u) >= MSBD_DS_NAME_MAX || strchr(u, '/') != NULL) return NO;
    return [tn rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound;
}
// One drive's result entry (nil when r is not a completed scan or key/mount/source are invalid or refer to an internal disk).
static inline NSDictionary *MSBDDSResultEntry(NSString *key, NSString *mount, NSString *source, NSString *name,
                                              uint64_t total, uint64_t freeBytes, uint64_t usedBytes, const MSBDDSResult *r) {
    if (!r || r->state != kMSBDDSStateDone) return nil;
    if (![key isKindOfClass:NSString.class] || !MSBDDSCacheKeyOK(key.UTF8String) || !MSBDVolIsExternalKey(key.UTF8String)) return nil;
    if (![mount isKindOfClass:NSString.class] || mount.length == 0 || mount.length >= PATH_MAX || !MSBDDSInLiveFiles(mount.UTF8String)) return nil;
    int dnum = 0;
    if (![source isKindOfClass:NSString.class] || source.length == 0 || source.length >= MSBD_DS_SOURCE_MAX
        || !MSBDDSLocalDiskNumber(source.UTF8String, &dnum) || MSBDDSIsInternalDiskNumber(dnum)) return nil;
    if (freeBytes > total) freeBytes = total;
    if (usedBytes > total) usedBytes = total;
    NSMutableArray *kinds = [NSMutableArray arrayWithCapacity:kMSBDDSKindCount];
    for (int i = 0; i < kMSBDDSKindCount; i++) [kinds addObject:@(r->kinds[i])];
    NSMutableArray *top = [NSMutableArray array];
    int n = r->topCount < 0 ? 0 : r->topCount > MSBD_DS_MAX_TOP ? MSBD_DS_MAX_TOP : r->topCount;
    for (int i = 0; i < n; i++) {
        NSString *tn = [NSString stringWithUTF8String:r->tops[i].name];
        if (!MSBDDSTopNameValid(tn)) tn = @"?";
        [top addObject:@{ @"name": tn, @"bytes": @(r->tops[i].bytes) }];
    }
    NSString *cleanName = ([name isKindOfClass:NSString.class] && name.length) ? name : @"Drive";
    if (cleanName.length > 512) cleanName = [cleanName substringToIndex:512];
    return @{ @"key": key, @"mount": mount, @"source": source, @"name": cleanName,
              @"total": @(total), @"free": @(freeBytes), @"used": @(usedBytes), @"bytes": @(r->totalBytes), @"entries": @(r->entries),
              @"unreadable": @(r->unreadable), @"kinds": kinds, @"top": top };
}
static inline NSDictionary *MSBDDSStateMake(NSArray *entries) {
    return @{ @"v": @(MSBD_DS_STATE_VERSION), @"results": [entries isKindOfClass:NSArray.class] ? entries : @[] };
}
// Non-negative integer NSNumber only (rejects CFBoolean @YES/@NO and floating-point / NaN / Inf numbers).
static inline BOOL MSBDDSNumber(id v) {
    if (![v isKindOfClass:NSNumber.class]) return NO;
    CFTypeRef ref = (__bridge CFTypeRef)v;
    if (CFGetTypeID(ref) == CFBooleanGetTypeID()) return NO;
    if (CFNumberIsFloatType((CFNumberRef)ref)) return NO;
    return [v longLongValue] >= 0;
}
// The state as the helper writes it, or nil: a value of another kind, missing fields, duplicate keys, the kinds' sum not the
// bytes, top folder bytes over the total, overflow, a mount that is not a connected drive's folder or a source that is not an
// external local disk (disk0 / disk1 refused), more top folders than the scan keeps. Returns cleaned dictionaries only.
static inline NSDictionary *MSBDDSStateFrom(id plist) {
    if (![plist isKindOfClass:NSDictionary.class]) return nil;
    id v = plist[@"v"], results = plist[@"results"];
    if (!MSBDDSNumber(v) || [v longLongValue] != MSBD_DS_STATE_VERSION || ![results isKindOfClass:NSArray.class]) return nil;
    if ([(NSArray *)results count] > MSBD_DS_MAX_DRIVES) return nil;
    NSMutableArray *ok = [NSMutableArray array];
    NSMutableSet<NSString *> *seenKeys = [NSMutableSet set];
    for (id e in results) {
        if (![e isKindOfClass:NSDictionary.class]) return nil;
        NSString *key = e[@"key"], *mount = e[@"mount"], *source = e[@"source"], *name = e[@"name"];
        NSNumber *total = e[@"total"], *freeB = e[@"free"], *used = e[@"used"], *bytes = e[@"bytes"], *entries = e[@"entries"], *unreadable = e[@"unreadable"];
        NSArray *kinds = e[@"kinds"], *top = e[@"top"];
        if (![key isKindOfClass:NSString.class] || !MSBDDSCacheKeyOK(key.UTF8String) || !MSBDVolIsExternalKey(key.UTF8String)) return nil;
        if ([seenKeys containsObject:key]) return nil;
        [seenKeys addObject:key];
        if (![mount isKindOfClass:NSString.class] || mount.length == 0 || mount.length >= PATH_MAX || !MSBDDSInLiveFiles(mount.UTF8String)) return nil;
        int dnum = 0;
        if (![source isKindOfClass:NSString.class] || source.length == 0 || source.length >= MSBD_DS_SOURCE_MAX
            || !MSBDDSLocalDiskNumber(source.UTF8String, &dnum) || MSBDDSIsInternalDiskNumber(dnum)) return nil;
        if (![name isKindOfClass:NSString.class] || name.length == 0 || name.length > 512) return nil;
        if (!MSBDDSNumber(total) || !MSBDDSNumber(freeB) || !MSBDDSNumber(used) || !MSBDDSNumber(bytes) || !MSBDDSNumber(entries) || !MSBDDSNumber(unreadable)) return nil;
        if (freeB.unsignedLongLongValue > total.unsignedLongLongValue || used.unsignedLongLongValue > total.unsignedLongLongValue) return nil;
        if (![kinds isKindOfClass:NSArray.class] || kinds.count != kMSBDDSKindCount) return nil;
        unsigned long long sum = 0;
        NSMutableArray *cleanKinds = [NSMutableArray arrayWithCapacity:kMSBDDSKindCount];
        for (id k in kinds) {
            if (!MSBDDSNumber(k)) return nil;
            unsigned long long kv = [k unsignedLongLongValue];
            if (kv > ULLONG_MAX - sum) return nil;
            sum += kv;
            [cleanKinds addObject:@(kv)];
        }
        if (sum != bytes.unsignedLongLongValue) return nil;
        if (![top isKindOfClass:NSArray.class] || top.count > MSBD_DS_MAX_TOP) return nil;
        unsigned long long topSum = 0;
        NSMutableArray *cleanTop = [NSMutableArray arrayWithCapacity:top.count];
        for (id t in top) {
            if (![t isKindOfClass:NSDictionary.class]) return nil;
            NSString *tn = t[@"name"]; NSNumber *tb = t[@"bytes"];
            if (!MSBDDSTopNameValid(tn) || !MSBDDSNumber(tb)) return nil;
            unsigned long long tv = tb.unsignedLongLongValue;
            if (tv > ULLONG_MAX - topSum) return nil;
            topSum += tv;
            [cleanTop addObject:@{ @"name": tn, @"bytes": @(tv) }];
        }
        if (topSum > bytes.unsignedLongLongValue) return nil;
        [ok addObject:@{ @"key": key, @"mount": mount, @"source": source, @"name": name,
                         @"total": @(total.unsignedLongLongValue), @"free": @(freeB.unsignedLongLongValue),
                         @"used": @(used.unsignedLongLongValue), @"bytes": @(bytes.unsignedLongLongValue),
                         @"entries": @(entries.unsignedLongLongValue), @"unreadable": @(unreadable.unsignedLongLongValue),
                         @"kinds": cleanKinds, @"top": cleanTop }];
    }
    return @{ @"v": @(MSBD_DS_STATE_VERSION), @"results": ok };
}
