// MSBDisplaysCells.m -- see MSBDisplaysCells.h. The places in the picture, the side a display was dragged to and the letters of a tile are
// common/DisplaysPage.h's (tested on the Mac).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <ImageIO/ImageIO.h>
#import "MSBDisplaysCells.h"
#import "../../common/DesktopWallpaper.h"
#include "../../common/DisplaysPage.h"
#include "../../common/DisplayPrefs.h"   // (MSBD_DISP_NAME_MAX)

static const CGFloat kMSBDispLabel = 46;   // (the two lines under a screen, with the space over them)
static CGFloat MSBDispMargin(PSTableCell *c) { return MAX(c.separatorInset.left, 16); }
static void MSBDispMove(NSTimeInterval t, void (^to)(void)) {   // (a spring; at once with Reduce Motion)
	if (UIAccessibilityIsReduceMotionEnabled()) { to(); return; }
	[UIView animateWithDuration:t delay:0 usingSpringWithDamping:0.82 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:to completion:nil];
}

// ---- the picture on a screen of the drawing ----
// The Desktop Picture as it is set (its dark version in Dark), read small, off the main thread, once per choice; without one a plain blue desktop.
// iPadOS 15's external desktop shows the same picture; on 16 to 18 iPadOS has its own there, so that display is drawn plain.
static NSString *MSBDispPicturePath(BOOL dark) {
	CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
	NSString *(^at)(NSString *) = ^NSString *(NSString *key) {
		id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, CFSTR("com.besiktasliseba.macstatusbar")));
		return [v isKindOfClass:[NSString class]] && MSBDWallpaperPathAllowed(v) ? v : nil;
	};
	NSString *light = at(@kMSBDWallpaperPathKey);
	return light && dark ? at(@kMSBDWallpaperDarkKey) ?: light : light;
}
static void MSBDispPicture(NSString *path, void (^done)(UIImage *)) {
	static NSCache<NSString *, UIImage *> *kept; static dispatch_once_t once;
	dispatch_once(&once, ^{ kept = [NSCache new]; kept.countLimit = 2; });
	if (!path) { done(nil); return; }
	NSDictionary *a = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
	NSString *key = [NSString stringWithFormat:@"%@ %@ %.0f", path, a.fileModificationDate, (double)a.fileSize];
	UIImage *had = [kept objectForKey:key];
	if (had) { done(had); return; }
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
		CGImageRef img = src ? CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)@{ (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
			(id)kCGImageSourceCreateThumbnailWithTransform: @YES, (id)kCGImageSourceThumbnailMaxPixelSize: @720, (id)kCGImageSourceShouldCacheImmediately: @YES }) : NULL;
		if (src) CFRelease(src);
		UIImage *out = img ? [UIImage imageWithCGImage:img] : nil;
		if (img) CGImageRelease(img);
		dispatch_async(dispatch_get_main_queue(), ^{ if (out) [kept setObject:out forKey:key]; done(out); });
	});
}

// ---- one display in the picture ----
@interface MSBDispItem : UIView
@property (nonatomic, copy) NSString *key;
@property (nonatomic) double aspect;
@property (nonatomic) BOOL chosen;
@property (nonatomic, copy) NSArray<UIAccessibilityCustomAction *> *sides;
@end
@implementation MSBDispItem {
	UIView *_ring, *_shell, *_screen, *_bar, *_dock;
	CAGradientLayer *_plain;
	UIImageView *_picture;
	UILabel *_name, *_sub;
	NSString *_path;
	BOOL _ownPicture;
}
- (instancetype)initWithFrame:(CGRect)f {
	if (!(self = [super initWithFrame:f])) return nil;
	_ring = [UIView new]; _ring.layer.borderWidth = 3; _ring.layer.cornerCurve = kCACornerCurveContinuous; _ring.alpha = 0;
	_shell = [UIView new]; _shell.backgroundColor = [UIColor colorWithWhite:0.07 alpha:1]; _shell.layer.cornerCurve = kCACornerCurveContinuous;
	_shell.layer.shadowOpacity = 0.22; _shell.layer.shadowRadius = 4; _shell.layer.shadowOffset = CGSizeMake(0, 2);
	_screen = [UIView new]; _screen.clipsToBounds = YES;
	_plain = [CAGradientLayer layer];
	_plain.colors = @[(id)[UIColor colorWithRed:0.36 green:0.62 blue:0.93 alpha:1].CGColor, (id)[UIColor colorWithRed:0.16 green:0.33 blue:0.70 alpha:1].CGColor];
	_plain.startPoint = CGPointMake(0.2, 0); _plain.endPoint = CGPointMake(0.8, 1);
	[_screen.layer addSublayer:_plain];
	_picture = [UIImageView new]; _picture.contentMode = UIViewContentModeScaleAspectFill; _picture.clipsToBounds = YES; _picture.accessibilityIgnoresInvertColors = YES;
	_bar = [UIView new]; _bar.backgroundColor = [UIColor colorWithWhite:1 alpha:0.62];
	_dock = [UIView new]; _dock.backgroundColor = [UIColor colorWithWhite:1 alpha:0.55];
	for (UIView *v in @[_picture, _bar, _dock]) [_screen addSubview:v];
	[_shell addSubview:_screen];
	_name = [UILabel new]; _sub = [UILabel new];
	for (UILabel *l in @[_name, _sub]) { l.textAlignment = NSTextAlignmentCenter; l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = 0.75; }
	_name.textColor = [UIColor labelColor]; _sub.textColor = [UIColor secondaryLabelColor];
	_sub.font = [UIFont systemFontOfSize:12];
	for (UIView *v in @[_ring, _shell, _name, _sub]) [self addSubview:v];
	self.isAccessibilityElement = YES;
	return self;
}
- (void)msb_show:(NSDictionary *)d chosen:(BOOL)chosen animated:(BOOL)animated {
	_aspect = [d[@"aspect"] doubleValue];
	_name.text = d[@"name"]; _sub.text = d[@"sub"];
	BOOL extended = [d[@"extended"] boolValue], was = _chosen;
	_bar.hidden = _dock.hidden = !extended;
	_ownPicture = [d[@"picture"] boolValue];
	_chosen = chosen;
	_name.font = [UIFont systemFontOfSize:13 weight:chosen ? UIFontWeightSemibold : UIFontWeightRegular];
	self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", d[@"name"], d[@"sub"]];
	self.accessibilityTraits = UIAccessibilityTraitButton | (chosen ? UIAccessibilityTraitSelected : 0);
	if (was != chosen) {
		if (chosen) _ring.transform = CGAffineTransformMakeScale(0.94, 0.94);
		void (^to)(void) = ^{ self->_ring.alpha = chosen; self->_ring.transform = CGAffineTransformIdentity; };
		if (animated) MSBDispMove(0.35, to); else to();
	}
	[self msb_picture];
}
- (void)msb_picture {
	NSString *path = _ownPicture ? MSBDispPicturePath(self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark) : nil;
	if (!path) { _path = nil; _picture.image = nil; return; }
	if ([path isEqualToString:_path] && _picture.image) return;
	_path = path;
	__weak MSBDispItem *weakSelf = self;
	MSBDispPicture(path, ^(UIImage *img) { MSBDispItem *me = weakSelf; if (me && [me->_path isEqualToString:path]) me->_picture.image = img; });
}
- (void)traitCollectionDidChange:(UITraitCollection *)was {
	[super traitCollectionDidChange:was];
	_ring.layer.borderColor = [self.tintColor resolvedColorWithTraitCollection:self.traitCollection].CGColor;
	if (was.userInterfaceStyle != self.traitCollection.userInterfaceStyle) [self msb_picture];
}
- (void)tintColorDidChange { [super tintColorDidChange]; _ring.layer.borderColor = [self.tintColor resolvedColorWithTraitCollection:self.traitCollection].CGColor; }
- (NSArray<UIAccessibilityCustomAction *> *)accessibilityCustomActions { return _sides; }
- (CGRect)accessibilityFrame { return UIAccessibilityConvertFrameToScreenCoordinates(self.bounds, self); }
// The view: the screen on top, its two lines under it (wider than a small screen).
- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat w = self.bounds.size.width, h = self.bounds.size.height - kMSBDispLabel;
	CGFloat edge = MAX(2, round(w / 90)), r = MAX(3, round(MIN(w, h) / 28));
	_shell.frame = CGRectMake(0, 0, w, h); _shell.layer.cornerRadius = r + edge / 2;
	_shell.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:_shell.bounds cornerRadius:r].CGPath;
	_ring.bounds = CGRectMake(0, 0, w + 12, h + 12); _ring.center = CGPointMake(w / 2, h / 2); _ring.layer.cornerRadius = r + 6;
	_screen.frame = CGRectInset(_shell.bounds, edge, edge); _screen.layer.cornerRadius = MAX(1, r - edge / 2);
	[CATransaction begin]; [CATransaction setDisableActions:YES]; _plain.frame = _screen.bounds; [CATransaction commit];
	CGFloat sw = _screen.bounds.size.width, sh = _screen.bounds.size.height, bh = MAX(3, round(sh * 0.032)), dh = MAX(5, round(sh * 0.045)), dw = round(sw * 0.42);
	_picture.frame = _screen.bounds;
	_bar.frame = CGRectMake(0, 0, sw, bh);
	_dock.frame = CGRectMake(round((sw - dw) / 2), sh - dh - MAX(2, round(sh * 0.02)), dw, dh); _dock.layer.cornerRadius = dh * 0.4;
	CGFloat lw = MAX(w, 140);
	_name.frame = CGRectMake((w - lw) / 2, h + 10, lw, 17);
	_sub.frame = CGRectMake((w - lw) / 2, h + 27, lw, 16);
}
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e { return CGRectContainsPoint(CGRectInset(self.bounds, -8, -8), p); }
@end

@implementation MSBDisplaysCell
- (void)setValue:(id)value {}
@end

// ---- a display's name ----
@implementation MSBDisplaysNameCell {
	UITextField *_field;
	PSSpecifier *_typed;   // (the row the typing began in: a cell can be given to another one)
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid specifier:specifier])) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		_field = [UITextField new];
		_field.delegate = self;
		_field.textColor = [UIColor secondaryLabelColor];
		_field.returnKeyType = UIReturnKeyDone;
		_field.clearButtonMode = UITextFieldViewModeWhileEditing;
		_field.autocorrectionType = UITextAutocorrectionTypeNo; _field.spellCheckingType = UITextSpellCheckingTypeNo; _field.autocapitalizationType = UITextAutocapitalizationTypeWords;
		_field.accessibilityIdentifier = @"DISPLAY_NAME_FIELD";
		[self.contentView addSubview:_field];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(msb_done) name:UIApplicationDidEnterBackgroundNotification object:nil];
		[self refreshCellContentsWithSpecifier:specifier];
	}
	return self;
}
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)spec {
	[super refreshCellContentsWithSpecifier:spec];
	_field.font = self.textLabel.font ?: [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
	_field.textAlignment = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft ? NSTextAlignmentLeft : NSTextAlignmentRight;
	_field.accessibilityLabel = spec.name;
	if (_msb_typing) return;
	_field.placeholder = [spec propertyForKey:kMSBDispOwnName];
	_field.text = [spec performGetter];
}
- (void)msb_done { [_field resignFirstResponder]; }
- (void)textFieldDidBeginEditing:(UITextField *)f { _msb_typing = YES; _typed = self.specifier; }
- (BOOL)textFieldShouldReturn:(UITextField *)f { [f resignFirstResponder]; return NO; }
// (no more than fits a name; letters still being put together by the keyboard are never cut)
- (BOOL)textField:(UITextField *)f shouldChangeCharactersInRange:(NSRange)r replacementString:(NSString *)s {
	if (!s.length || f.markedTextRange || NSMaxRange(r) > f.text.length) return YES;
	__block int n = 0;
	NSString *to = [f.text stringByReplacingCharactersInRange:r withString:s];
	[to enumerateSubstringsInRange:NSMakeRange(0, to.length) options:NSStringEnumerationByComposedCharacterSequences usingBlock:^(NSString *c, NSRange x, NSRange e, BOOL *stop) { n++; }];
	return n <= MSBD_DISP_NAME_MAX;
}
- (void)textFieldDidEndEditing:(UITextField *)f {
	PSSpecifier *s = _typed ?: self.specifier;
	_msb_typing = NO; _typed = nil;
	[s performSetterWithValue:f.text ?: @""];
	if (s == self.specifier) f.text = [s performGetter];   // (as it was kept)
}
- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat W = self.contentView.bounds.size.width, H = self.contentView.bounds.size.height, m = MSBDispMargin(self), t = ceil([self.textLabel sizeThatFits:CGSizeMake(W, H)].width) + m + 16;
	BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
	_field.frame = CGRectMake(rtl ? m : t, 0, MAX(60, W - t - m), H);
}
@end

// ---- a remembered display ----
@implementation MSBDisplaysListedCell
+ (CGFloat)msb_heightForLines:(int)lines { return ceil([UIFont preferredFontForTextStyle:UIFontTextStyleBody].lineHeight + lines * [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote].lineHeight + 22); }
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:rid specifier:specifier])) [self refreshCellContentsWithSpecifier:specifier];
	return self;
}
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)spec {
	[super refreshCellContentsWithSpecifier:spec];
	self.detailTextLabel.numberOfLines = 2;
	self.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
	self.detailTextLabel.textColor = [UIColor secondaryLabelColor];
	self.detailTextLabel.text = [spec performGetter];
}
@end

// ---- the picture ----
@interface MSBDisplaysPictureCell () <UIGestureRecognizerDelegate>
@end
@implementation MSBDisplaysPictureCell {
	NSMutableArray<MSBDispItem *> *_items;   // (the iPad first)
	int _side;
	BOOL _canDrag;
	CGSize _laid;
	CGPoint _from;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:style reuseIdentifier:rid specifier:specifier])) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		self.isAccessibilityElement = NO;
		_items = [NSMutableArray array];
		[self refreshCellContentsWithSpecifier:specifier];
	}
	return self;
}
- (id<MSBDisplaysPictureTarget>)msb_page { id t = self.specifier.target; return [t conformsToProtocol:@protocol(MSBDisplaysPictureTarget)] ? t : nil; }
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)spec {
	[super refreshCellContentsWithSpecifier:spec];
	self.textLabel.text = nil;
	self.backgroundColor = [UIColor systemGray5Color];
	NSArray<NSDictionary *> *ds = [spec propertyForKey:kMSBDispDisplays] ?: @[];
	NSString *chosen = [spec propertyForKey:kMSBDispChosen];
	BOOL live = self.window != nil, same = ds.count == _items.count;
	for (NSUInteger i = 0; same && i < ds.count; i++) same = [_items[i].key isEqualToString:ds[i][@"key"]];
	if (!same) {
		for (MSBDispItem *it in _items) [it removeFromSuperview];
		[_items removeAllObjects];
		for (NSDictionary *d in ds) {
			MSBDispItem *it = [MSBDispItem new];
			it.key = d[@"key"];
			[it addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(msb_tap:)]];
			[self.contentView addSubview:it]; [_items addObject:it];
			if (_items.count == 2) { UIPanGestureRecognizer *p = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(msb_drag:)]; p.delegate = self; p.maximumNumberOfTouches = 1; [it addGestureRecognizer:p]; }
		}
		_laid = CGSizeZero;
	}
	_canDrag = [[spec propertyForKey:kMSBDispDrag] boolValue];
	for (NSUInteger i = 0; i < ds.count; i++) [_items[i] msb_show:ds[i] chosen:[ds[i][@"key"] isEqualToString:chosen] animated:live && same];
	if (_items.count > 1) _items[1].sides = _canDrag ? [self msb_sideActions] : nil;
	int side = [[spec propertyForKey:kMSBDispSide] intValue];
	if (side != _side && !_msb_dragging) { _side = side; _laid = CGSizeZero; if (live && same) { MSBDispMove(0.45, ^{ [self msb_place]; }); return; } }
	_side = _msb_dragging ? _side : side;
	[self setNeedsLayout];
}
- (NSArray *)msb_sideActions {
	NSMutableArray *out = [NSMutableArray array];
	__weak MSBDisplaysPictureCell *weakSelf = self;
	for (int s = 0; s < 4; s++) [out addObject:[[UIAccessibilityCustomAction alloc] initWithName:[NSString stringWithFormat:TX(@"Arrangement: %@"), TX(@(MSBDCrossSideTitle(s)))] actionHandler:^BOOL(UIAccessibilityCustomAction *a) { [weakSelf msb_take:s]; return YES; }]];
	return out;
}
- (void)layoutSubviews {
	[super layoutSubviews];
	if (_msb_dragging || CGSizeEqualToSize(_laid, self.contentView.bounds.size)) return;
	[self msb_place];
}
- (void)msb_place {
	CGSize s = _laid = self.contentView.bounds.size;
	if (!_items.count || s.width < 1) return;
	NSMutableArray<NSValue *> *at = [NSMutableArray array];
	if (_items.count <= 2) {
		MSBDPageRect p, d;
		MSBDPagePlaces(s.width, s.height, _items[0].aspect, _items.count > 1 ? _items[1].aspect : 0, _side, 30, kMSBDispLabel, &p, &d);
		[at addObject:[NSValue valueWithCGRect:CGRectMake(p.x, p.y, p.w, p.h)]];
		if (_items.count > 1) [at addObject:[NSValue valueWithCGRect:CGRectMake(d.x, d.y, d.w, d.h)]];
	} else {   // (two displays, a cable and AirPlay: side by side)
		CGFloat h = 110, all = 18 * (_items.count - 1);
		for (MSBDispItem *it in _items) all += h * it.aspect;
		CGFloat k = MIN(1, (s.width - 40) / all), x = (s.width - all * k) / 2;
		for (MSBDispItem *it in _items) { CGFloat w = h * it.aspect * k; [at addObject:[NSValue valueWithCGRect:CGRectMake(x, (s.height - h * k - kMSBDispLabel) / 2, w, h * k)]]; x += w + 18 * k; }
	}
	for (NSUInteger i = 0; i < _items.count; i++) {
		CGRect r = at[i].CGRectValue; r.size.height += kMSBDispLabel;
		_items[i].bounds = CGRectMake(0, 0, r.size.width, r.size.height); _items[i].center = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
		[_items[i] setNeedsLayout]; [_items[i] layoutIfNeeded];
	}
}
- (void)msb_tap:(UITapGestureRecognizer *)g {
	NSString *k = ((MSBDispItem *)g.view).key;
	if (k) [[self msb_page] msb_pictureChose:k];
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g { return ![g isKindOfClass:[UIPanGestureRecognizer class]] || _canDrag; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)o { return _canDrag && [o.view isKindOfClass:[UIScrollView class]]; }   // (the display moves, not the page)
- (void)msb_drag:(UIPanGestureRecognizer *)g {
	MSBDispItem *it = (MSBDispItem *)g.view;
	CGPoint t = [g translationInView:self.contentView];
	if (g.state == UIGestureRecognizerStateBegan) { _msb_dragging = YES; _from = it.center; [self.contentView bringSubviewToFront:it]; MSBDispMove(0.25, ^{ it.transform = CGAffineTransformMakeScale(1.03, 1.03); }); }
	if (!_msb_dragging) return;
	it.center = CGPointMake(_from.x + t.x, _from.y + t.y);
	if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) return;
	_msb_dragging = NO;
	int side = _side;
	if (g.state == UIGestureRecognizerStateEnded) {
		CGRect p = _items[0].frame; p.size.height -= kMSBDispLabel;
		CGRect d = it.frame; d.size.height -= kMSBDispLabel;
		side = MSBDPageSideOf((MSBDPageRect){ p.origin.x, p.origin.y, p.size.width, p.size.height }, CGRectGetMidX(d), CGRectGetMidY(d), _side);
	}
	MSBDispMove(0.45, ^{ it.transform = CGAffineTransformIdentity; [self msb_side:side]; });
	if (side != [[self.specifier propertyForKey:kMSBDispSide] intValue]) [[self msb_page] msb_pictureSide:side];
}
- (void)msb_side:(int)side { _side = side; [self msb_place]; }
- (void)msb_take:(int)side { MSBDispMove(0.45, ^{ [self msb_side:side]; }); [[self msb_page] msb_pictureSide:side]; }
@end

// ---- a row with a menu ----
@implementation MSBDisplaysMenuCell {
	UIButton *_button;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid specifier:specifier])) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		UIButtonConfiguration *c = [UIButtonConfiguration plainButtonConfiguration];
		c.baseForegroundColor = [UIColor secondaryLabelColor];
		c.image = [UIImage systemImageNamed:@"chevron.up.chevron.down"];
		c.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold];
		c.imagePlacement = NSDirectionalRectEdgeTrailing; c.imagePadding = 5;
		c.titleLineBreakMode = NSLineBreakByTruncatingTail;
		_button = [UIButton buttonWithConfiguration:c primaryAction:nil];
		_button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentTrailing;
		_button.showsMenuAsPrimaryAction = YES;
		[self.contentView addSubview:_button];
		[self refreshCellContentsWithSpecifier:specifier];
	}
	return self;
}
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)spec {
	[super refreshCellContentsWithSpecifier:spec];
	id now = [spec performGetter];
	NSString *title = @"";
	NSMutableArray *acts = [NSMutableArray array];
	__weak MSBDisplaysMenuCell *weakSelf = self;
	for (NSDictionary *o in [spec propertyForKey:kMSBDispOptions]) {
		BOOL on = [o[@"value"] isEqual:now];
		if (on) title = o[@"title"];
		UIAction *a = [UIAction actionWithTitle:o[@"title"] image:nil identifier:nil handler:^(UIAction *x) {
			MSBDisplaysMenuCell *me = weakSelf;
			if ([[me.specifier propertyForKey:kMSBDispAgain] boolValue] || ![o[@"value"] isEqual:[me.specifier performGetter]]) [me.specifier performSetterWithValue:o[@"value"]];
			[me refreshCellContentsWithSpecifier:me.specifier];
		}];
		a.state = on ? UIMenuElementStateOn : UIMenuElementStateOff;
		[acts addObject:a];
	}
	NSNumber *en = [spec propertyForKey:@"enabled"];
	BOOL enabled = !en || en.boolValue;
	UIButtonConfiguration *c = _button.configuration;
	c.attributedTitle = [[NSAttributedString alloc] initWithString:title attributes:@{ NSFontAttributeName: self.textLabel.font ?: [UIFont preferredFontForTextStyle:UIFontTextStyleBody] }];
	c.contentInsets = NSDirectionalEdgeInsetsMake(0, 0, 0, MSBDispMargin(self));
	_button.configuration = c;
	_button.menu = [UIMenu menuWithTitle:@"" children:acts];
	_button.enabled = enabled;
	_button.accessibilityLabel = spec.name; _button.accessibilityValue = title;
	[self setNeedsLayout];
}
- (void)layoutSubviews {
	[super layoutSubviews];
	[self.contentView bringSubviewToFront:_button];
	_button.frame = self.contentView.bounds;
}
@end

// ---- the Resolution tiles ----
@interface MSBDispTile : UIControl
@property (nonatomic, strong) NSDictionary *option;
@end
@implementation MSBDispTile {
	UIView *_box; UILabel *_text, *_title, *_sub;
}
- (instancetype)initWithFrame:(CGRect)f {
	if (!(self = [super initWithFrame:f])) return nil;
	_box = [UIView new]; _box.clipsToBounds = YES; _box.layer.cornerRadius = 9; _box.layer.cornerCurve = kCACornerCurveContinuous; _box.backgroundColor = [UIColor tertiarySystemFillColor];
	_text = [UILabel new]; _text.numberOfLines = 0; _text.lineBreakMode = NSLineBreakByClipping;
	_title = [UILabel new]; _sub = [UILabel new];
	for (UILabel *l in @[_title, _sub]) { l.textAlignment = NSTextAlignmentCenter; l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = 0.7; }
	_title.textColor = _text.textColor = [UIColor labelColor]; _sub.textColor = [UIColor secondaryLabelColor]; _sub.font = [UIFont systemFontOfSize:12];
	[_box addSubview:_text];
	for (UIView *v in @[_box, _title, _sub]) { v.userInteractionEnabled = NO; [self addSubview:v]; }
	self.isAccessibilityElement = YES;
	return self;
}
- (void)msb_show:(NSDictionary *)o on:(BOOL)on {
	_option = o;
	CGFloat f = [o[@"font"] doubleValue] ?: 12;
	NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.lineSpacing = 1;
	NSMutableAttributedString *t = [[NSMutableAttributedString alloc] initWithString:TX(@"Good morning\n") attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:f weight:UIFontWeightBold], NSParagraphStyleAttributeName: p }];
	[t appendAttributedString:[[NSAttributedString alloc] initWithString:TX(@"The quick brown fox jumps\nover the lazy dog and runs\nalong the river to the old\nmill behind the hill where\nthe miller keeps his cat") attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:f], NSParagraphStyleAttributeName: p }]];
	_text.attributedText = t;
	_title.text = o[@"title"]; _sub.text = o[@"sub"];
	_title.font = [UIFont systemFontOfSize:13 weight:on ? UIFontWeightSemibold : UIFontWeightRegular];
	self.selected = on;
	[self msb_edge];
	self.accessibilityLabel = o[@"sub"] ? [NSString stringWithFormat:@"%@, %@", o[@"title"], o[@"sub"]] : o[@"title"];
	self.accessibilityTraits = UIAccessibilityTraitButton | (on ? UIAccessibilityTraitSelected : 0) | (self.enabled ? 0 : UIAccessibilityTraitNotEnabled);
	[self setNeedsLayout];
}
- (void)msb_edge { _box.layer.borderWidth = self.selected ? 2.5 : 0; _box.layer.borderColor = [self.tintColor resolvedColorWithTraitCollection:self.traitCollection].CGColor; }
- (void)tintColorDidChange { [super tintColorDidChange]; [self msb_edge]; }
- (void)traitCollectionDidChange:(UITraitCollection *)was { [super traitCollectionDidChange:was]; [self msb_edge]; }
- (void)setHighlighted:(BOOL)h { [super setHighlighted:h]; MSBDispMove(0.25, ^{ self->_box.transform = h ? CGAffineTransformMakeScale(0.97, 0.97) : CGAffineTransformIdentity; }); }
- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat w = self.bounds.size.width, h = round(w * 0.56);
	_box.bounds = CGRectMake(0, 0, w, h); _box.center = CGPointMake(w / 2, h / 2);
	CGFloat in = round(w * 0.085);
	CGSize s = [_text sizeThatFits:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)];
	_text.frame = CGRectMake(in, in, s.width, s.height);
	_title.frame = CGRectMake(-4, h + 8, w + 8, 17); _sub.frame = CGRectMake(-4, h + 25, w + 8, 16);
}
@end
@implementation MSBDisplaysTilesCell {
	NSMutableArray<MSBDispTile *> *_tiles;
	UILabel *_head;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid specifier:specifier])) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		self.isAccessibilityElement = NO;
		_tiles = [NSMutableArray array];
		_head = [UILabel new]; _head.isAccessibilityElement = NO;
		[self.contentView addSubview:_head];
		[self refreshCellContentsWithSpecifier:specifier];
	}
	return self;
}
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)spec {
	[super refreshCellContentsWithSpecifier:spec];
	NSArray *os = [spec propertyForKey:kMSBDispOptions] ?: @[];
	id now = [spec performGetter];
	NSNumber *en = [spec propertyForKey:@"enabled"];
	while (_tiles.count > os.count) { [_tiles.lastObject removeFromSuperview]; [_tiles removeLastObject]; }
	while (_tiles.count < os.count) { MSBDispTile *t = [MSBDispTile new]; [t addTarget:self action:@selector(msb_pick:) forControlEvents:UIControlEventTouchUpInside]; [self.contentView addSubview:t]; [_tiles addObject:t]; }
	for (NSUInteger i = 0; i < os.count; i++) { _tiles[i].enabled = !en || en.boolValue; _tiles[i].alpha = _tiles[i].enabled ? 1 : 0.45; [_tiles[i] msb_show:os[i] on:[os[i][@"value"] isEqual:now]]; }
	_head.text = spec.name; _head.font = self.textLabel.font ?: [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
	_head.textColor = !en || en.boolValue ? [UIColor labelColor] : [UIColor tertiaryLabelColor];
	self.textLabel.text = nil;
	[self setNeedsLayout];
}
- (void)msb_pick:(MSBDispTile *)t {
	if (t.selected) return;
	for (MSBDispTile *x in _tiles) [x msb_show:x.option on:x == t];
	[self.specifier performSetterWithValue:t.option[@"value"]];
}
- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat W = self.contentView.bounds.size.width, m = MSBDispMargin(self), gap = 14, n = MAX(1, _tiles.count);
	self.textLabel.text = nil;
	_head.frame = CGRectMake(m, 11, W - 2 * m, 22);
	CGFloat w = MIN(150, floor((W - 2 * m - gap * (n - 1)) / n)), x = round((W - w * n - gap * (n - 1)) / 2);
	if (self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) { x = W - x - w; gap = -gap; w = -w; }
	for (MSBDispTile *t in _tiles) { t.frame = CGRectMake(x, 44, fabs(w), round(fabs(w) * 0.56) + 42); x += w + gap; }
}
@end

// ---- a slider beside its title ----
@interface MSBDispSlider : UISlider
@property (nonatomic, copy) NSArray<NSString *> *steps;
@end
@implementation MSBDispSlider
- (NSString *)accessibilityValue { return _steps.count ? _steps[(NSUInteger)MSBDPageStep(self.value, (int)_steps.count)] : [super accessibilityValue]; }
- (void)msb_by:(int)by { [self setValue:MSBDPageStep(self.value + by, (int)_steps.count) animated:YES]; [self sendActionsForControlEvents:UIControlEventTouchUpInside]; }
- (void)accessibilityIncrement { if (_steps.count) [self msb_by:1]; else { [super accessibilityIncrement]; [self sendActionsForControlEvents:UIControlEventTouchUpInside]; } }
- (void)accessibilityDecrement { if (_steps.count) [self msb_by:-1]; else { [super accessibilityDecrement]; [self sendActionsForControlEvents:UIControlEventTouchUpInside]; } }
@end
@implementation MSBDisplaysSliderCell {
	MSBDispSlider *_slider;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid specifier:(PSSpecifier *)specifier {
	if ((self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid specifier:specifier])) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		_slider = [MSBDispSlider new];
		[_slider addTarget:self action:@selector(msb_down) forControlEvents:UIControlEventTouchDown];
		[_slider addTarget:self action:@selector(msb_up) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
		[self.contentView addSubview:_slider];
		[self refreshCellContentsWithSpecifier:specifier];
	}
	return self;
}
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)spec {
	[super refreshCellContentsWithSpecifier:spec];
	if (_msb_dragging) return;
	NSArray *steps = [spec propertyForKey:kMSBDispChoices];
	_slider.steps = steps;
	_slider.minimumValue = steps ? 0 : [[spec propertyForKey:@"min"] floatValue];
	_slider.maximumValue = steps ? steps.count - 1 : [[spec propertyForKey:@"max"] floatValue];
	[_slider setValue:[[spec performGetter] floatValue] animated:self.window != nil];
	NSNumber *en = [spec propertyForKey:@"enabled"];
	_slider.enabled = !en || en.boolValue;
	_slider.accessibilityLabel = spec.name;
}
- (void)msb_down { _msb_dragging = YES; }
- (void)msb_up {   // (written when the finger lifts, as every slider of Settings; a choice goes to its nearest step)
	_msb_dragging = NO;
	float v = _slider.value;
	if (_slider.steps.count) { v = MSBDPageStep(v, (int)_slider.steps.count); [_slider setValue:v animated:YES]; }
	[self.specifier performSetterWithValue:@(v)];
}
- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat W = self.contentView.bounds.size.width, H = self.contentView.bounds.size.height, m = MSBDispMargin(self), w = MAX(130, round(W * 0.36));
	BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
	_slider.frame = CGRectMake(rtl ? m : W - m - w, 0, w, H);
	CGRect t = self.textLabel.frame;
	if (rtl) { t.origin.x = MAX(t.origin.x, m + w + 12); t.size.width = W - m - t.origin.x; } else t.size.width = MIN(t.size.width, W - m - w - 12 - t.origin.x);
	self.textLabel.frame = t;
}
@end
