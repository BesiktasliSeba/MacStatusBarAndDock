// FinderSideCell.h -- Finder's sidebar row (220, 1.8.9.11): its own icon and name, laid out by common/FinderSidebarRow.h
// (one icon slot for every row, each icon centred in it, every name on one leading edge, as a Mac's Finder sidebar).
// Included by MSBDNativeWindowFinder.m (the sidebar's cells, "s") and by the Mac render test
// (tools/test-findersidebarrow.sh, part 3: this class in UIKit itself, Mac Catalyst).
//
// Why its own views: UITableViewCell's imageView / textLabel are laid out by UIKit by the image's kind -- an SF symbol is
// centred in a symbol slot, a bitmap (a drive's picture) sits at the margin at its own width -- so the drive rows stood
// apart from the places. The cell's own UIImageView and UILabel are placed by the rule alone; UIKit's are left empty.
#ifndef MSBD_FINDER_SIDE_CELL_H
#define MSBD_FINDER_SIDE_CELL_H
#import <UIKit/UIKit.h>
#include "PixelGrid.h"
#include "FinderSidebarRow.h"

@interface DMFinderSideCell : UITableViewCell
@property (nonatomic, readonly) UIImageView *dm_icon;   // (the row's icon: a place's symbol or a drive's picture)
@property (nonatomic, readonly) UILabel *dm_name;       // (the row's name)
- (void)dm_setIcon:(UIImage *)icon name:(NSString *)name;   // (a reused cell gets another row: laid out again)
@end

@implementation DMFinderSideCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:style reuseIdentifier:rid])) {
        _dm_icon = [UIImageView new];
        _dm_icon.contentMode = UIViewContentModeScaleAspectFit;   // (an icon scaled to the slot keeps its shape)
        _dm_name = [UILabel new];
        _dm_name.font = [UIFont systemFontOfSize:13.0];
        _dm_name.lineBreakMode = NSLineBreakByTruncatingTail;
        _dm_name.textAlignment = NSTextAlignmentNatural;          // (right to left: from the right, as the mirrored frame)
        [self.contentView addSubview:_dm_icon];
        [self.contentView addSubview:_dm_name];
    }
    return self;
}
- (void)dm_setIcon:(UIImage *)icon name:(NSString *)name {
    _dm_icon.image = icon;
    _dm_name.text = name;
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];   // (UIKit's pass first: the content's width, which ends before an Eject button)
    CGRect b = self.contentView.bounds;
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    UIImage *im = _dm_icon.image;
    MSBDSideRowFrames f = MSBDSideRowLayout(b.size.width, b.size.height, im ? im.size : CGSizeZero, rtl, MSBDScreenScaleForView(self));
    _dm_icon.frame = f.icon;
    _dm_name.frame = f.name;
}
@end
#endif
