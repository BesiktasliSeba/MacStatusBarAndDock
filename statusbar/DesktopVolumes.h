// statusbar/DesktopVolumes.h -- External Disks and "iPad" startup-disk icons on the Mac desktop,
// Volume Get Info, multi-partition eject confirmation, and improper-unplug warning (1.8.9.2).
// Pure-C key/drop/unplug rules: common/DesktopVolumes.h (tested by tools/test-desktopvolumes.sh).
#pragma once
#include "../common/DesktopVolumes.h"
#include "../common/DriveIconDraw.h"

#define MSBD_VOL_EXT_PIECE  "desktopExternalDrives"
#define MSBD_VOL_IPAD_PIECE "desktopIPadDrive"

static BOOL gDesktopShowIPadDrive = YES;
static BOOL gDesktopShowExternalDrives = YES;
static UIImage *gDeskIPadImage = nil;
static CGFloat gDeskIPadImageSide = 0.0;
static UIImage *gDeskVolImage = nil;
static CGFloat gDeskVolImageSide = 0.0;
static NSMutableDictionary<NSString *, NSDictionary *> *gDeskVolPrevMounts = nil;
static NSMutableDictionary<NSString *, NSNumber *> *gDeskVolExpectedUnmounts = nil;

@interface DMDesktop (Volumes)
- (void)dm_volumesChanged;
@end

__attribute__((noinline)) static BOOL DMDeskIPadSkipped(void) {
    return MSBDCrashSkipped(MSBD_VOL_IPAD_PIECE) != 0;
}

__attribute__((noinline)) static BOOL DMDeskVolSkipped(void) {
    return MSBDCrashSkipped(MSBD_VOL_EXT_PIECE) != 0;
}

__attribute__((noinline)) static BOOL DMDeskIPadPrefOn(void) {
    if (DMDeskIPadSkipped()) return NO;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("desktopShowIPadDrive"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v boolValue] : YES));
    if (v) CFRelease(v);
    return on;
}

__attribute__((noinline)) static BOOL DMDeskVolPrefOn(void) {
    if (DMDeskVolSkipped()) return NO;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("desktopShowExternalDrives"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v boolValue] : YES));
    if (v) CFRelease(v);
    return on;
}

// Crisp Modern macOS internal silver/aluminium & external amber drive artwork (common/DriveIconDraw.h), cached per icon side.
__attribute__((noinline)) static void DMDeskIPadDrawDrive(CGContextRef c, CGFloat s) {
    MSBDDriveIconDrawInternal(c, s);
}

__attribute__((noinline)) static void DMDeskVolDrawDrive(CGContextRef c, CGFloat s) {
    MSBDDriveIconDrawExternal(c, s);
}

__attribute__((noinline)) static UIImage *DMDeskIPadIcon(CGFloat side) {
    if (side < 16.0) side = 64.0;
    if (gDeskIPadImage && fabs(gDeskIPadImageSide - side) < 0.5) return gDeskIPadImage;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:fmt];
    gDeskIPadImage = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { DMDeskIPadDrawDrive(ctx.CGContext, side); }];
    gDeskIPadImageSide = side;
    return gDeskIPadImage;
}

__attribute__((noinline)) static UIImage *DMDeskVolIcon(CGFloat side) {
    if (side < 16.0) side = 64.0;
    if (gDeskVolImage && fabs(gDeskVolImageSide - side) < 0.5) return gDeskVolImage;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:fmt];
    gDeskVolImage = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { DMDeskVolDrawDrive(ctx.CGContext, side); }];
    gDeskVolImageSide = side;
    return gDeskVolImage;
}

__attribute__((noinline)) static DMFinderItem *DMDeskIPadMakeItem(void) {
    if (!gDesktopShowIPadDrive || DMDeskIPadSkipped()) return nil;
    DMFinderItem *it = [DMFinderItem new];
    it.name = @MSBD_VOL_KEY_IPAD;
    it.path = @MSBD_VOL_KEY_IPAD;
    it.display = @"iPad";
    it.kind = @"Volume";
    it.dir = YES;
    return it;
}

__attribute__((noinline)) static NSArray<DMFinderItem *> *DMDeskVolMakeItems(void) {
    if (!gDesktopShowExternalDrives || DMDeskVolSkipped()) return @[];
    NSArray<NSDictionary *> *drives = DMFinderDrives();
    if (!drives.count) return @[];
    NSMutableArray<DMFinderItem *> *out = [NSMutableArray arrayWithCapacity:drives.count];
    NSMutableSet<NSString *> *usedKeys = [NSMutableSet set];
    for (NSDictionary *d in drives) {
        NSString *mp = d[@"p"], *from = d[@"from"], *title = d[@"t"];
        if (!mp.length) continue;
        uint64_t total = [d[@"total"] respondsToSelector:@selector(unsignedLongLongValue)] ? [d[@"total"] unsignedLongLongValue] : 0ULL;
        char keyBuf[160];
        if (!MSBDVolKeyForMount(0, mp.UTF8String, from.UTF8String, title.UTF8String, total, keyBuf, sizeof(keyBuf))) continue;
        NSString *k = @(keyBuf);
        if ([usedKeys containsObject:k]) k = [NSString stringWithFormat:@"%@:%lu", k, (unsigned long)usedKeys.count];
        [usedKeys addObject:k];
        DMFinderItem *it = [DMFinderItem new];
        it.name = k;
        it.path = mp;
        it.display = title.length ? title : mp.lastPathComponent;
        it.kind = @"Volume";
        it.dir = YES;
        it.locked = [d[@"ro"] boolValue];
        [out addObject:it];
    }
    return out;
}

// Records our own user-initiated ejects so surprise-unplug warnings stay quiet for clean ejects.
__attribute__((noinline)) static void DMDeskVolNoteExpectedEject(NSString *root) {
    if (!root.length) return;
    if (!gDeskVolExpectedUnmounts) gDeskVolExpectedUnmounts = [NSMutableDictionary dictionary];
    NSString *norm = DMFinderNorm(root);
    gDeskVolExpectedUnmounts[norm] = @(CACurrentMediaTime());
    NSDictionary *d = DMFinderDriveInfo(norm);
    char wd[32];
    if (d && MSBDVolWholeDisk([d[@"from"] UTF8String], wd, sizeof(wd))) {
        for (NSDictionary *other in DMFinderDrives()) {
            char owd[32];
            if (MSBDVolWholeDisk([other[@"from"] UTF8String], owd, sizeof(owd)) && strcmp(wd, owd) == 0 && [other[@"p"] length]) {
                gDeskVolExpectedUnmounts[other[@"p"]] = @(CACurrentMediaTime());
            }
        }
    }
}

__attribute__((noinline)) static BOOL DMDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void)) {
    if (gDMInCtor) return NO;
    if (!root.length || !proceed || DMDeskVolSkipped()) return NO;
    NSArray<NSDictionary *> *drives = DMFinderDrives();
    if (drives.count <= 1) return NO;
    NSDictionary *target = DMFinderDriveInfo(DMFinderNorm(root));
    if (!target) return NO;
    const char *froms[32];
    int count = (int)MIN(drives.count, (NSUInteger)32);
    for (int i = 0; i < count; i++) froms[i] = [drives[i][@"from"] UTF8String];
    int siblings = MSBDVolSiblingCount([target[@"from"] UTF8String], froms, count);
    if (siblings <= 1) return NO;

    char targetDisk[32];
    if (!MSBDVolWholeDisk([target[@"from"] UTF8String], targetDisk, sizeof(targetDisk))) return NO;
    NSMutableArray<NSString *> *others = [NSMutableArray array];
    for (NSDictionary *d in drives) {
        if ([d[@"p"] isEqualToString:target[@"p"]]) continue;
        char od[32];
        if (MSBDVolWholeDisk([d[@"from"] UTF8String], od, sizeof(od)) && strcmp(od, targetDisk) == 0) {
            [others addObject:[NSString stringWithFormat:@"“%@”", d[@"t"] ?: @"Untitled"]];
        }
    }
    NSString *title = [NSString stringWithFormat:@"Eject All %d Volumes?", siblings];
    NSString *msg = [NSString stringWithFormat:@"The disk containing “%@” also has %@. Ejecting one volume will eject them all.", name ?: @"this volume", [others componentsJoinedByString:@", "]];
    DMFinderLooseSheet(title, msg, @"Eject All", NO, ^(NSString *unused) {
        (void)unused;
        DMDeskVolNoteExpectedEject(root);
        proceed();
    }, nil);
    return YES;
}

__attribute__((noinline)) static void DMDeskVolEjectStateChanged(void) {
    if (gDesktop) [gDesktop dm_volumesChanged];
}

__attribute__((noinline)) static void DMDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first) {
    if (!gDeskVolPrevMounts) gDeskVolPrevMounts = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, NSDictionary *> *nowMap = [NSMutableDictionary dictionary];
    for (NSDictionary *d in drives) {
        NSString *p = d[@"p"];
        if (p.length) nowMap[p] = d;
    }

    CFTimeInterval now = CACurrentMediaTime();
    for (NSString *k in [gDeskVolExpectedUnmounts.allKeys copy]) {
        if (now - [gDeskVolExpectedUnmounts[k] doubleValue] > 120.0) [gDeskVolExpectedUnmounts removeObjectForKey:k];
    }

    NSDictionary<NSString *, NSDictionary *> *prevMounts = [gDeskVolPrevMounts copy];
    gDeskVolPrevMounts = nowMap;
    if (gDMInCtor) return;

    if (!first && !DMDeskVolSkipped()) {
        NSMutableArray<NSString *> *improperNames = [NSMutableArray array];
        for (NSString *oldPath in prevMounts) {
            if (nowMap[oldPath]) continue;
            NSDictionary *prev = prevMounts[oldPath];
            NSNumber *expAt = gDeskVolExpectedUnmounts[oldPath];
            int wasOurs = (expAt && (now - expAt.doubleValue < 60.0)) ? 1 : 0;
            [gDeskVolExpectedUnmounts removeObjectForKey:oldPath];

            int wholePresent = 0;
            char wd[32];
            if (MSBDVolWholeDisk([prev[@"from"] UTF8String], wd, sizeof(wd)) && wd[0]) {
                char devPath[48];
                snprintf(devPath, sizeof(devPath), "/dev/%s", wd);
                wholePresent = (access(devPath, F_OK) == 0) ? 1 : 0;
            }
#if DEBUG
            if ([prev[@"type"] isEqualToString:@"fake"] && !DMTestFlag("/tmp/msb-fdrive-improper")) {
                wholePresent = 1;
            }
#endif
            if (MSBDVolSurpriseUnplugPolicy(wasOurs, wholePresent) == MSBD_UNMOUNT_WARN_IMPROPER &&
                !MSBDGuidedAccessActive() && !DMCoverSheetShown()) {
                NSString *vname = [prev[@"t"] length] ? prev[@"t"] : oldPath.lastPathComponent;
                DMLog([NSString stringWithFormat:@"[eject] surprise unplug of %@ (%@): queuing Disk Not Ejected Properly", vname, prev[@"from"] ?: @"?"]);
                [improperNames addObject:vname];
            }
        }
        if (improperNames.count > 0) {
            DM_FEATURE_MARK("drive-improper-eject-warning");
            NSString *firstVol = improperNames.firstObject;
            NSString *msg = improperNames.count == 1
                ? [NSString stringWithFormat:@"Eject “%@” before disconnecting or turning it off.", firstVol]
                : [NSString stringWithFormat:@"Eject “%@” and %lu other volume%@ before disconnecting or turning them off.",
                   firstVol, (unsigned long)(improperNames.count - 1), improperNames.count == 2 ? @"" : @"s"];
            DMFinderLooseSheet(@"Disk Not Ejected Properly", msg, @"OK", NO, nil, nil);
        }
    }

    if (gDesktop) [gDesktop dm_volumesChanged];
}

// Asynchronous Volume Get Info (statfs + NSURLVolume capacity keys off the main thread; never walks directories).
__attribute__((noinline)) static BOOL DMDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win) {
    if (!it || !win) return NO;
    BOOL isIPad = [it.path isEqualToString:@MSBD_VOL_KEY_IPAD] || [it.name isEqualToString:@MSBD_VOL_KEY_IPAD];
    NSDictionary *drive = (!isIPad && it.dir) ? DMFinderDriveInfo(DMFinderReal(it.path)) : nil;
    if (!isIPad && !drive) return NO;

    NSString *queryPath = isIPad ? (DMFinderOnMyIPad() ?: @"/var/mobile") : drive[@"p"];
    NSString *displayTitle = isIPad ? @"iPad" : (drive[@"t"] ?: it.display ?: @"Volume");
    NSString *whereText = isIPad ? @"On My iPad" : DMFinderNorm(queryPath);
    __weak DMFinderWindow *wwin = win;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        struct statfs sfs;
        memset(&sfs, 0, sizeof(sfs));
        BOOL fsOK = statfs(queryPath.fileSystemRepresentation, &sfs) == 0;
        const char *fmtC = isIPad ? "APFS" : MSBDVolFormatDisplay(fsOK ? sfs.f_fstypename : [drive[@"type"] UTF8String],
                                                                  fsOK ? sfs.f_mntfromname : [drive[@"from"] UTF8String]);
        BOOL readOnly = !isIPad && ((fsOK && (sfs.f_flags & MNT_RDONLY) != 0) || [drive[@"ro"] boolValue]);

        uint64_t total = fsOK ? (uint64_t)sfs.f_blocks * (uint64_t)sfs.f_bsize : 0ULL;
        uint64_t avail = fsOK ? (uint64_t)sfs.f_bavail * (uint64_t)sfs.f_bsize : 0ULL;
        NSURL *u = [NSURL fileURLWithPath:queryPath];
        NSNumber *uTot = nil, *uAvail = nil;
        [u getResourceValue:&uTot forKey:NSURLVolumeTotalCapacityKey error:nil];
        if (isIPad) [u getResourceValue:&uAvail forKey:NSURLVolumeAvailableCapacityForImportantUsageKey error:nil];
        if (!uAvail) [u getResourceValue:&uAvail forKey:NSURLVolumeAvailableCapacityKey error:nil];
        if (uTot.unsignedLongLongValue > 0) total = uTot.unsignedLongLongValue;
        if (uAvail.unsignedLongLongValue > 0 && uAvail.unsignedLongLongValue <= total) avail = uAvail.unsignedLongLongValue;
        uint64_t used = total > avail ? (total - avail) : 0ULL;

        NSByteCountFormatter *bcf = [NSByteCountFormatter new];
        bcf.countStyle = NSByteCountFormatterCountStyleFile;
        NSString *totS = total > 0 ? [bcf stringFromByteCount:(long long)total] : @"--";
        NSString *avS = total > 0 ? [bcf stringFromByteCount:(long long)avail] : @"--";
        NSString *usS = total > 0 ? [bcf stringFromByteCount:(long long)used] : @"--";
        NSString *msg = [NSString stringWithFormat:@"Kind: Volume\nFormat: %s%@\nCapacity: %@\nAvailable: %@\nUsed: %@\nWhere: %@",
                         fmtC, readOnly ? @" (Read-only)" : @"", totS, avS, usS, whereText];

        dispatch_async(dispatch_get_main_queue(), ^{
            DMFinderWindow *w = wwin;
            if (!w) return;
            [w alertTitle:displayTitle message:msg field:nil action:@"Copy Path" destructive:NO then:^(NSString *x) {
                [UIPasteboard generalPasteboard].string = queryPath;
            }];
        });
    });
    return YES;
}
