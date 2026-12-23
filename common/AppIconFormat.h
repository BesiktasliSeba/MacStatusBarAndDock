// AppIconFormat.h -- 1.9.3 (E33): which of SpringBoard's app icon sizes to ask for, by the size the icon is shown at.
// +[UIImage _applicationIconImageForBundleIdentifier:format:scale:]: format 0 is the small icon Settings' rows show (29 pt, already masked),
// format 2 the Home Screen's (60 pt, about 4x the pixels). An icon shown at 29 pt or less (Finder's list rows: 18 pt; the menu bar's Live
// Activity pill: about 13-18 pt; the app's icon on an app's folder in Finder's rows and grid) is drawn from the small one, still at least as many
// pixels as shown; everything shown larger keeps the Home Screen's, as before. A small icon that comes back narrower than shown (an iPadOS
// whose small size is less) is not used: the Home Screen's is asked for, as before.
// Tested on the Mac by tools/test-appiconformat.sh (the rule) and tools/test-macfolder.sh (Finder's pictures with it).
#pragma once
#define kMSBDAppIconSmallFormat 0
#define kMSBDAppIconHomeFormat 2
#define kMSBDAppIconSmallPt 29.0
static inline int MSBDAppIconFormatFor(double shownPt) {
    return (shownPt > 0 && shownPt <= kMSBDAppIconSmallPt) ? kMSBDAppIconSmallFormat : kMSBDAppIconHomeFormat;
}
// The small icon is kept only when it is at least as wide as it is shown.
static inline int MSBDAppIconSmallKept(double gotPt, double shownPt) { return gotPt >= shownPt; }
#ifdef __OBJC__
#import <UIKit/UIKit.h>
#import <objc/message.h>
static inline UIImage *MSBDAppIconImage(NSString *bundleID, double shownPt, CGFloat scale) {
    SEL sel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    if (![UIImage respondsToSelector:sel]) return nil;
    UIImage *(*ask)(id, SEL, NSString *, int, CGFloat) = (UIImage *(*)(id, SEL, NSString *, int, CGFloat))objc_msgSend;
    int format = MSBDAppIconFormatFor(shownPt);
    UIImage *img = ask([UIImage class], sel, bundleID, format, scale);
    if (format != kMSBDAppIconHomeFormat && !(img && MSBDAppIconSmallKept(img.size.width, shownPt)))
        img = ask([UIImage class], sel, bundleID, kMSBDAppIconHomeFormat, scale);
    return img;
}
#endif
