// test-findersidebarrow-ui.m -- Mac render proof (Mac Catalyst, UIKit itself) of Finder's sidebar rows (220): the real
// DMFinderSideCell (common/FinderSideCell.h) in a UITableView set up as the sidebar's (30 pt rows, Favorites +
// Locations with the iPad's and a connected drive's real pictures, an Eject button on the drive, iCleaner's row), light
// and dark, left to right and right to left: every icon's centre x within 0.5 pt of every other row's, every name at the
// same x. Control: the same rows in UIKit's own cell layout (the code before 220) must FAIL the same check, so the test
// sees the bug it guards. Also measured (reported): each icon's ink centre (alpha-weighted box of what it draws).
// argv[1] (optional): a folder for the pictures (sidebar-{before,after}-{light,dark}.png).
#import <UIKit/UIKit.h>
#include "../common/FinderSideCell.h"
#include "../common/DriveIconStyle.h"
#include "../common/DriveIconDraw.h"

typedef struct { const char *name; const char *sym; int drive; } Row;   // drive: 0 symbol, 1 internal picture, 2 external picture
static const Row kFav[] = { { "Desktop", "menubar.dock.rectangle", 0 }, { "On My iPad", "ipad", 0 }, { "iCloud Drive", "icloud", 0 },
    { "Downloads", "arrow.down.circle", 0 }, { "Documents", "doc", 0 }, { "App Documents", "folder.badge.person.crop", 0 }, { "Applications", "square.grid.3x3", 0 } };
static const Row kLoc[] = { { "Home", "house", 0 }, { "iPad", "internaldrive", 1 }, { "T7", "externaldrive", 2 }, { "Jailbreak", "lock.open", 0 },
    { "Trash", "trash", 0 }, { "iCleaner", "sparkles", 0 } };

static UIImage *DrivePicture(int kind, int style) {   // (as Finder's DMDrivePictureInStyle draws it: side x side, the screen's scale)
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(18.0, 18.0)];
    return [[r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { MSBDDriveIconDraw(ctx.CGContext, 18.0, kind, style); }] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}

@interface Side : NSObject <UITableViewDataSource, UITableViewDelegate>
@property BOOL stock; @property int style;
@end
@implementation Side
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 2; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return s == 0 ? (NSInteger)(sizeof kFav / sizeof kFav[0]) : (NSInteger)(sizeof kLoc / sizeof kLoc[0]); }
- (UIView *)tableView:(UITableView *)tv viewForHeaderInSection:(NSInteger)s {
    UILabel *l = [UILabel new]; l.text = s == 0 ? @"  Favorites" : @"  Locations";
    l.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold]; l.textColor = [UIColor tertiaryLabelColor]; return l;
}
- (CGFloat)tableView:(UITableView *)tv heightForHeaderInSection:(NSInteger)s { return 26.0; }
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    const Row *r = ip.section == 0 ? &kFav[ip.row] : &kLoc[ip.row];
    UIImage *icon = r->drive ? DrivePicture(r->drive == 1 ? MSBD_DRIVE_KIND_INTERNAL : MSBD_DRIVE_KIND_EXTERNAL, self.style)
                             : [UIImage systemImageNamed:@(r->sym) withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13.0]];
    UITableViewCell *cell;
    if (self.stock) {   // (the code before 220: UIKit's own imageView / textLabel layout)
        cell = [tv dequeueReusableCellWithIdentifier:@"old"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"old"];
        cell.textLabel.text = @(r->name); cell.textLabel.font = [UIFont systemFontOfSize:13.0];
        cell.imageView.image = icon; cell.imageView.tintColor = [UIColor systemBlueColor];
    } else {
        DMFinderSideCell *side = [tv dequeueReusableCellWithIdentifier:@"s"] ?: [[DMFinderSideCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"s"];
        [side dm_setIcon:icon name:@(r->name)];
        side.dm_icon.tintColor = [UIColor systemBlueColor];
        cell = side;
    }
    cell.backgroundColor = [UIColor clearColor];
    cell.accessoryView = nil;
    if (r->drive == 2) {   // (a connected drive: its Eject button at the row's end, as Finder's)
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setImage:[UIImage systemImageNamed:@"eject.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10.0 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
        b.frame = CGRectMake(0, 0, 26.0, 26.0); cell.accessoryView = b;
    }
    return cell;
}
@end

// Ink: the alpha-weighted box of what a view draws (alpha > 0.25), in the view's own points; NO when it draws nothing.
static BOOL InkBox(UIView *v, CGRect *box) {
    CGSize sz = v.bounds.size; if (sz.width < 1 || sz.height < 1) return NO;
    const int k = 4; size_t W = (size_t)ceil(sz.width * k), H = (size_t)ceil(sz.height * k);
    uint8_t *px = calloc(W * H, 4); if (!px) return NO;
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(px, W, H, 8, W * 4, cs, kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    CGContextTranslateCTM(c, 0, H); CGContextScaleCTM(c, k, -k);
    [v.layer renderInContext:c];
    size_t x0 = W, x1 = 0, y0 = H, y1 = 0; BOOL any = NO;
    for (size_t y = 0; y < H; y++) for (size_t x = 0; x < W; x++) if (px[(y * W + x) * 4 + 3] > 64) { any = YES; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
    CGContextRelease(c); free(px);
    if (any) *box = CGRectMake((CGFloat)x0 / k, (CGFloat)y0 / k, (CGFloat)(x1 + 1 - x0) / k, (CGFloat)(y1 + 1 - y0) / k);
    return any;
}

// Lays the sidebar out and checks it; returns the number of failed checks (prints the rows).
static int Check(BOOL stock, BOOL rtl, BOOL dark, int style, NSString *png) {
    Side *ds = [Side new]; ds.stock = stock; ds.style = style;
    UITableView *tv = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, 220, 26 * 2 + 30 * 13 + 12) style:UITableViewStylePlain];
    tv.dataSource = ds; tv.delegate = ds; tv.rowHeight = 30.0; tv.sectionHeaderHeight = 28.0;
    if (@available(iOS 15.0, *)) tv.sectionHeaderTopPadding = 6.0;
    tv.separatorStyle = UITableViewCellSeparatorStyleNone; tv.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    tv.backgroundColor = dark ? [UIColor colorWithWhite:0.14 alpha:1] : [UIColor colorWithWhite:0.93 alpha:1];
    tv.overrideUserInterfaceStyle = dark ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
    tv.semanticContentAttribute = rtl ? UISemanticContentAttributeForceRightToLeft : UISemanticContentAttributeUnspecified;   // (the table gives its cells its own)
    [tv reloadData]; [tv layoutIfNeeded];
    for (UITableViewCell *c in tv.visibleCells) [c layoutIfNeeded];
    int fails = 0, n = 0; double cMin = 1e9, cMax = -1e9, nMin = 1e9, nMax = -1e9, iMin = 1e9, iMax = -1e9;
    printf("  %s, %s, %s, disk style %d:\n", stock ? "BEFORE (UIKit's cell layout)" : "AFTER (DMFinderSideCell)", rtl ? "right to left" : "left to right", dark ? "dark" : "light", style);
    for (NSInteger s = 0; s < 2; s++) for (NSInteger r = 0; r < [tv numberOfRowsInSection:s]; r++) {
        UITableViewCell *c = [tv cellForRowAtIndexPath:[NSIndexPath indexPathForRow:r inSection:s]];
        if (!c) { printf("FAIL  row %ld.%ld not laid out\n", (long)s, (long)r); fails++; continue; }
        UIView *iv = stock ? c.imageView : ((DMFinderSideCell *)c).dm_icon;
        UILabel *nl = stock ? c.textLabel : ((DMFinderSideCell *)c).dm_name;
        CGRect ivr = [iv convertRect:iv.bounds toView:c], nr = [nl convertRect:nl.bounds toView:c];
        CGFloat w = c.bounds.size.width;
        if (rtl != (CGRectGetMidX(ivr) > w * 0.5)) { printf("FAIL    %s: the icon is not on the %s side\n", nl.text.UTF8String, rtl ? "right" : "left"); fails++; }
        double cx = rtl ? w - CGRectGetMidX(ivr) : CGRectGetMidX(ivr);   // (from the row's leading edge)
        double tx = nl.text.length ? [nl textRectForBounds:nl.bounds limitedToNumberOfLines:1].origin.x : 0;
        double nx = rtl ? w - CGRectGetMaxX(nr) : CGRectGetMinX(nr) + tx;
        CGRect ink; double ic = NAN;
        if (InkBox(iv, &ink)) { CGRect ir = [iv convertRect:ink toView:c]; ic = rtl ? w - CGRectGetMidX(ir) : CGRectGetMidX(ir); }
        printf("    %-14s icon %4.1f x %-4.1f centre %6.2f  ink centre %6.2f  name x %6.2f\n", nl.text.UTF8String, ivr.size.width, ivr.size.height, cx, ic, nx);
        cMin = fmin(cMin, cx); cMax = fmax(cMax, cx); nMin = fmin(nMin, nx); nMax = fmax(nMax, nx);
        if (isfinite(ic)) { iMin = fmin(iMin, ic); iMax = fmax(iMax, ic); }
        if (!isfinite(ic)) { printf("FAIL    %s: its icon draws nothing\n", nl.text.UTF8String); fails++; }
        n++;
    }
    if (n != 13) { printf("FAIL  %d rows laid out, want 13\n", n); fails++; }
    if (cMax - cMin > 0.5) { printf("FAIL    icon centres spread %.2f pt (%.2f .. %.2f), want <= 0.5\n", cMax - cMin, cMin, cMax); fails++; }
    else printf("PASS    icon centres within %.2f pt (%.2f .. %.2f)\n", cMax - cMin, cMin, cMax);
    if (nMax - nMin > 0.01) { printf("FAIL    names start %.2f pt apart (%.2f .. %.2f), want one edge\n", nMax - nMin, nMin, nMax); fails++; }
    else printf("PASS    names on one edge (x %.2f)\n", nMin);
    printf("  info    ink centres spread %.2f pt (%.2f .. %.2f)\n", iMax - iMin, iMin, iMax);
    if (png.length) {
        UIGraphicsImageRenderer *rr = [[UIGraphicsImageRenderer alloc] initWithSize:tv.bounds.size];
        UIImage *im = [rr imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [tv.layer renderInContext:ctx.CGContext]; }];
        [UIImagePNGRepresentation(im) writeToFile:png atomically:YES];
    }
    return fails;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *out = argc > 1 ? @(argv[1]) : nil;
        int fails = 0;
        for (int dark = 0; dark < 2; dark++) for (int style = 0; style < 2; style++) {
            NSString *png = (out && style == 1) ? [out stringByAppendingPathComponent:[NSString stringWithFormat:@"sidebar-after-%@.png", dark ? @"dark" : @"light"]] : nil;
            fails += Check(NO, NO, dark, style, png);
        }
        fails += Check(NO, YES, NO, 1, out ? [out stringByAppendingPathComponent:@"sidebar-after-rtl.png"] : nil);
        // The control: the same rows in UIKit's own layout must fail (the drive rows stand apart).
        int before = 0;
        for (int dark = 0; dark < 2; dark++)
            before += Check(YES, NO, dark, 1, out ? [out stringByAppendingPathComponent:[NSString stringWithFormat:@"sidebar-before-%@.png", dark ? @"dark" : @"light"]] : nil) ? 1 : 0;
        if (before != 2) { printf("FAIL  control: UIKit's own layout passed the check (%d of 2 failed): the test no longer sees the bug\n", before); fails++; }
        else printf("PASS  control: UIKit's own layout (the code before 220) fails the same check, light and dark\n");
        printf(fails ? "FAILED: %d\n" : "ALL PASS\n", fails);
        return fails ? 1 : 0;
    }
}
