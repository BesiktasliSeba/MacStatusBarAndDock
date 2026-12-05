// statusbar/DriveStyle.h -- Settings > Desktop > Disk Icon Style (1.8.9.3): the disk pictures every surface shows (the
// desktop, Finder's sidebar and icons, Get Info, the Classic About This iPad's Storage), Modern (macOS Tahoe, default) or
// Classic (macOS Sequoia and earlier), and which picture a connected drive gets: removable media (USB sticks, SD cards)
// or an external disk, decided as a Mac decides it (common/DriveIconStyle.h; the pictures: common/DriveIconDraw.h).
#pragma once
#import <UIKit/UIKit.h>
#import <IOKit/IOKitLib.h>   // (a drive's medium: removable or not, DMDriveMediumRemovable; IOKit is linked)
#include "../common/DriveIconStyle.h"
#include "../common/DriveIconDraw.h"
#include "../common/DesktopVolumes.h"     // (MSBDVolWholeDisk: a mount's whole disk)
#include "../common/StandardRenderer.h"   // (the pictures use sRGB colours only: 32-bit renderers)

static int gDriveIconStyle = MSBD_DRIVE_STYLE_MODERN;   // (read at each Finder settings post: DMDriveIconStyleApply, DesktopVolumes.h)

// The stored choice: "classic" or anything else (never set included) = Modern.
static int DMDriveIconStyleStored(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_DRIVE_STYLE_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    char buf[16] = { 0 };
    if (v && CFGetTypeID(v) == CFStringGetTypeID()) CFStringGetCString((CFStringRef)v, buf, sizeof buf, kCFStringEncodingUTF8);
    if (v) CFRelease(v);
    return MSBDDriveStyleFromPref(buf[0] ? buf : NULL);
}

// The pictures made so far, kept per kind, style and side (the desktop's size, the sidebar's 18 pt, Finder's list and
// icon sizes). Bounded; emptied when the style changes, so only the shown style is kept.
static NSCache *DMDrivePictures(void) {
    static NSCache *pictures; static dispatch_once_t once;
    dispatch_once(&once, ^{ pictures = [NSCache new]; pictures.countLimit = 16; });
    return pictures;
}
static void DMDrivePicturesForget(void) { [DMDrivePictures() removeAllObjects]; }

// A disk picture of a kind (MSBD_DRIVE_KIND_*) in a style, side x side points at the screen's scale.
__attribute__((noinline)) static UIImage *DMDrivePictureInStyle(int kind, CGFloat side, int style) {
    if (!(side >= 12.0)) side = 64.0;
    NSNumber *key = @(MSBDDriveIconCacheKey(kind, style, side));
    UIImage *hit = [DMDrivePictures() objectForKey:key];
    if (hit) return hit;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:MSBDStandardRendererFormat(0.0, NO)];
    UIImage *made = [[r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { MSBDDriveIconDraw(ctx.CGContext, side, kind, style); }]
                     imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
    if (made) [DMDrivePictures() setObject:made forKey:key];
    return made;
}
// ... in the chosen style (the desktop and Finder: gDriveIconStyle follows the setting, DesktopVolumes.h DMDriveIconStyleApply).
static UIImage *DMDrivePicture(int kind, CGFloat side) { return DMDrivePictureInStyle(kind, side, gDriveIconStyle); }

// Whether a mounted drive's medium is removable, read as a Mac reads it for its disk picture: the whole disk's media
// object's "Removable" (USB sticks and SD cards in a reader: yes; USB SSDs and hard disks: no). 1 / 0; -1 when it cannot
// be read (no whole disk in the mount's source, no media object): the external disk picture, as macOS shows it.
__attribute__((noinline)) static int DMDriveMediumRemovable(NSString *from) {
    char whole[32];
    if (!from.length || !MSBDVolWholeDisk(from.UTF8String, whole, sizeof whole)) return -1;
    CFMutableDictionaryRef match = IOBSDNameMatching(MACH_PORT_NULL, 0, whole);
    if (!match) return -1;
    io_service_t media = IOServiceGetMatchingService(MACH_PORT_NULL, match);   // (takes the dictionary)
    if (!media) return -1;
    CFTypeRef v = IORegistryEntryCreateCFProperty(media, CFSTR("Removable"), kCFAllocatorDefault, 0);
    IOObjectRelease(media);
    int removable = -1;
    if (v) {
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) removable = CFBooleanGetValue((CFBooleanRef)v) ? 1 : 0;
        CFRelease(v);
    }
    return removable;
}
