// C9Views.m (see C9Views.h)
#import "C9Views.h"
#import "Lang9.h"

static UIColor *G(CGFloat w) { return [UIColor colorWithWhite:w / 255.0 alpha:1]; }
static UIColor *RGB(int r, int g, int b) { return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1]; }

@implementation C9Theme
+ (UIColor *)background { return G(36); }
+ (UIColor *)funcKey { return G(62); }
+ (UIColor *)funcKeyPressed { return G(96); }
+ (UIColor *)digitKey { return G(92); }
+ (UIColor *)digitKeyPressed { return G(132); }
+ (UIColor *)opKey { return RGB(255, 159, 10); }
+ (UIColor *)opKeyPressed { return RGB(196, 120, 6); }
+ (UIColor *)opKeyActive { return RGB(222, 136, 4); }
+ (UIColor *)toggleOn { return G(140); }
+ (UIColor *)text { return G(255); }
+ (UIColor *)dimText { return G(150); }
+ (UIColor *)menuBackground { return [UIColor colorWithWhite:0.17 alpha:0.98]; }
+ (UIColor *)menuHighlight { return RGB(10, 100, 214); }
+ (UIColor *)separator { return G(26); }
@end

NSAttributedString *C9Markup(NSString *markup, UIFont *font, UIColor *color) {
    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];
    UIFont *small = [font fontWithSize:font.pointSize * 0.62];
    NSUInteger i = 0, n = markup.length;
    while (i < n) {
        unichar ch = [markup characterAtIndex:i];
        if ((ch == '^' || ch == '_') && i + 1 < n && [markup characterAtIndex:i + 1] == '{') {
            NSRange end = [markup rangeOfString:@"}" options:0 range:NSMakeRange(i + 2, n - i - 2)];
            if (end.location != NSNotFound) {
                NSString *run = [markup substringWithRange:NSMakeRange(i + 2, end.location - i - 2)];
                CGFloat off = ch == '^' ? font.pointSize * 0.36 : -font.pointSize * 0.14;
                [out appendAttributedString:[[NSAttributedString alloc] initWithString:run attributes:@{
                    NSFontAttributeName: small, NSForegroundColorAttributeName: color, NSBaselineOffsetAttributeName: @(off) }]];
                i = end.location + 1;
                continue;
            }
        }
        NSRange r = NSMakeRange(i, 1);
        NSUInteger j = i + 1;
        while (j < n) { unichar c2 = [markup characterAtIndex:j]; if ((c2 == '^' || c2 == '_') && j + 1 < n && [markup characterAtIndex:j + 1] == '{') break; j++; }
        r.length = j - i;
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:[markup substringWithRange:r] attributes:@{
            NSFontAttributeName: font, NSForegroundColorAttributeName: color }]];
        i = j;
    }
    return out;
}

// ---------------------------------------------------------------- key

@implementation C9Key {
    UILabel *_label;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _label = [[UILabel alloc] init];
        _label.textAlignment = NSTextAlignmentCenter;
        _label.adjustsFontSizeToFitWidth = YES;
        _label.minimumScaleFactor = 0.5;
        _label.userInteractionEnabled = NO;
        [self addSubview:_label];
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.85].CGColor;
        self.accessibilityTraits = UIAccessibilityTraitButton;
    }
    return self;
}
- (UILabel *)label { return _label; }
// (1.8.9.9) never iPadOS's keyboard focus: a Mac Calculator's keys take no focus ring, and a focused key took the hardware keyboard's
// Return and Space for itself (the ring sat on the x key in full screen). The keys are typed through the app's key commands.
- (BOOL)canBecomeFocused { return NO; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    _label.frame = CGRectInset(b, MAX(2, b.size.width * 0.06), 0);
}
- (void)setHighlighted:(BOOL)h { [super setHighlighted:h]; [self refreshColors]; }
- (void)setEnabled:(BOOL)e { if (e == self.enabled) return; [super setEnabled:e]; [self refresh]; }
- (void)setActive:(BOOL)a { if (a == _active) return; _active = a; [self refreshColors]; }
- (void)setSecond:(BOOL)s { if (s == _second) return; _second = s; [self refresh]; }
- (void)refreshColors {
    UIColor *bg;
    BOOL h = self.highlighted;
    switch (_style) {
        case C9StyleOp: bg = h ? [C9Theme opKeyPressed] : _active ? [C9Theme opKeyActive] : [C9Theme opKey]; break;
        case C9StyleDigit: bg = h ? [C9Theme digitKeyPressed] : [C9Theme digitKey]; break;
        default: bg = h ? [C9Theme funcKeyPressed] : _active ? [C9Theme toggleOn] : [C9Theme funcKey]; break;
    }
    self.backgroundColor = bg;
    self.layer.borderWidth = (_style == C9StyleOp && _active && !h) ? 1.5 : 0;
}
- (void)refresh {
    NSString *t = (_second && _text2) ? _text2 : _text;
    CGFloat fs = _fontSize > 0 ? _fontSize : 18;
    UIFont *f = [UIFont systemFontOfSize:fs weight:(_style == C9StyleFunc ? UIFontWeightRegular : UIFontWeightLight)];
    if (_style == C9StyleDigit || _style == C9StyleOp) f = [UIFont systemFontOfSize:fs weight:UIFontWeightRegular];
    UIColor *col = self.enabled ? [C9Theme text] : [UIColor colorWithWhite:1 alpha:0.25];
    _label.attributedText = C9Markup(t ?: @"", f, col);
    self.accessibilityLabel = [[t stringByReplacingOccurrencesOfString:@"{" withString:@""] stringByReplacingOccurrencesOfString:@"}" withString:@""];
    [self refreshColors];
}
@end

// ---------------------------------------------------------------- bit view

@implementation C9BitView {
    int _rows;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [C9Theme background];
        self.contentMode = UIViewContentModeRedraw;
        [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tap:)]];
    }
    return self;
}
- (void)setValue:(uint64_t)v { if (v == _value) return; _value = v; [self setNeedsDisplay]; }
// cell geometry: per row, bitsPerRow cells in nibbles with a gap between nibbles
- (void)geometry:(int *)rows cell:(CGFloat *)cw gap:(CGFloat *)gap rowH:(CGFloat *)rh x0:(CGFloat *)x0 {
    CGSize s = self.bounds.size;
    int r = s.width >= 560 ? 2 : 4;
    int per = 64 / r, nib = per / 4;
    CGFloat units = per + (nib - 1) * 0.7;
    CGFloat w = MIN(s.width - 24, units * 26);
    *rows = r; *cw = w / units; *gap = *cw * 0.7; *rh = s.height / r; *x0 = (s.width - w) / 2;
}
- (void)drawRect:(CGRect)rect {
    int rows; CGFloat cw, gap, rh, x0;
    [self geometry:&rows cell:&cw gap:&gap rowH:&rh x0:&x0];
    _rows = rows;
    int per = 64 / rows;
    CGFloat fs = MIN(rh * 0.42, cw * 0.95);
    UIFont *f = [UIFont monospacedDigitSystemFontOfSize:fs weight:UIFontWeightRegular];
    UIFont *fi = [UIFont monospacedDigitSystemFontOfSize:MAX(8, fs * 0.5) weight:UIFontWeightRegular];
    NSDictionary *one = @{ NSFontAttributeName: f, NSForegroundColorAttributeName: [C9Theme text] };
    NSDictionary *zero = @{ NSFontAttributeName: f, NSForegroundColorAttributeName: [UIColor colorWithWhite:1 alpha:0.38] };
    NSDictionary *idx = @{ NSFontAttributeName: fi, NSForegroundColorAttributeName: [C9Theme dimText] };
    for (int r = 0; r < rows; r++) {
        for (int i = 0; i < per; i++) {
            int bit = 63 - (r * per + i);
            CGFloat x = x0 + i * cw + (i / 4) * gap;
            BOOL on = (_value >> bit) & 1;
            NSString *s = on ? @"1" : @"0";
            CGSize sz = [s sizeWithAttributes:one];
            [s drawAtPoint:CGPointMake(x + (cw - sz.width) / 2, r * rh + rh * 0.12) withAttributes:on ? one : zero];
            BOOL mark = rows == 2 ? (bit == 63 || bit == 47 || bit == 32 || bit == 31 || bit == 15 || bit == 0) : (bit % 16 == 15 || bit % 16 == 0);
            if (mark) {
                NSString *n = [NSString stringWithFormat:@"%d", bit];
                CGSize nz = [n sizeWithAttributes:idx];
                [n drawAtPoint:CGPointMake(x + (cw - nz.width) / 2, r * rh + rh * 0.12 + sz.height * 0.98) withAttributes:idx];
            }
        }
    }
}
- (void)tap:(UITapGestureRecognizer *)g {
    int rows; CGFloat cw, gap, rh, x0;
    [self geometry:&rows cell:&cw gap:&gap rowH:&rh x0:&x0];
    CGPoint p = [g locationInView:self];
    int per = 64 / rows;
    int r = (int)(p.y / rh);
    if (r < 0 || r >= rows) return;
    int best = -1; CGFloat bd = 1e9;
    for (int i = 0; i < per; i++) {
        CGFloat cx = x0 + i * cw + (i / 4) * gap + cw / 2;
        CGFloat d = fabs(cx - p.x);
        if (d < bd) { bd = d; best = i; }
    }
    if (best < 0 || bd > cw) return;
    [self.delegate bitViewToggled:63 - (r * per + best)];
}
@end

// ---------------------------------------------------------------- menu

@interface C9MenuRow : UIControl
@property (nonatomic, copy) void (^action)(void);
@property (nonatomic, strong) UILabel *title, *shortcut, *check;
@end
@implementation C9MenuRow
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    self.backgroundColor = h && self.enabled ? [C9Theme menuHighlight] : [UIColor clearColor];
}
@end

@implementation C9Menu {
    UIView *_panel;
}
+ (C9Menu *)showInView:(UIView *)host from:(CGRect)anchor rows:(NSArray *)rows {
    C9Menu *m = [[C9Menu alloc] initWithFrame:host.bounds];
    m.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [m build:rows anchor:anchor];
    [host addSubview:m];
    return m;
}
- (void)build:(NSArray *)rows anchor:(CGRect)anchor {
    UIControl *catcher = [[UIControl alloc] initWithFrame:self.bounds];
    catcher.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [catcher addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchDown];
    [self addSubview:catcher];
    CGFloat rowH = 34, sepH = 11, w = 260, pad = 5, h = pad * 2;
    for (NSDictionary *r in rows) h += r[@"separator"] ? sepH : rowH;
    CGFloat x = MIN(MAX(4, anchor.origin.x), self.bounds.size.width - w - 4);
    CGFloat y = CGRectGetMaxY(anchor) + 2;
    if (y + h > self.bounds.size.height - 4) y = MAX(4, self.bounds.size.height - 4 - h);
    _panel = [[UIView alloc] initWithFrame:CGRectMake(x, y, w, h)];
    _panel.backgroundColor = [C9Theme menuBackground];
    _panel.layer.cornerRadius = 7;
    _panel.layer.borderWidth = 0.5;
    _panel.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.16].CGColor;
    _panel.layer.shadowColor = [UIColor blackColor].CGColor;
    _panel.layer.shadowOpacity = 0.45;
    _panel.layer.shadowRadius = 12;
    _panel.layer.shadowOffset = CGSizeMake(0, 6);
    _panel.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:_panel.bounds cornerRadius:7].CGPath;   // (no offscreen shadow pass)
    [self addSubview:_panel];
    CGFloat cy = pad;
    UIFont *f = [UIFont systemFontOfSize:15];
    for (NSDictionary *r in rows) {
        if (r[@"separator"]) {
            UIView *s = [[UIView alloc] initWithFrame:CGRectMake(10, cy + sepH / 2, w - 20, 1)];
            s.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
            [_panel addSubview:s];
            cy += sepH;
            continue;
        }
        C9MenuRow *row = [[C9MenuRow alloc] initWithFrame:CGRectMake(pad, cy, w - pad * 2, rowH)];
        row.layer.cornerRadius = 4;
        row.action = r[@"action"];
        row.enabled = r[@"enabled"] ? [r[@"enabled"] boolValue] : YES;
        UIColor *tc = row.enabled ? [C9Theme text] : [UIColor colorWithWhite:1 alpha:0.3];
        row.check = [[UILabel alloc] initWithFrame:CGRectMake(4, 0, 18, rowH)];
        row.check.text = [r[@"checked"] boolValue] ? @"✓" : @"";
        row.check.font = f; row.check.textColor = tc;
        row.title = [[UILabel alloc] initWithFrame:CGRectMake(24, 0, w - 24 - pad * 2 - ([r[@"shortcut"] length] ? 52 : 6), rowH)];
        row.title.text = r[@"title"]; row.title.font = f; row.title.textColor = tc;
        row.shortcut = [[UILabel alloc] initWithFrame:CGRectMake(w - pad * 2 - 60, 0, 52, rowH)];
        row.shortcut.text = r[@"shortcut"]; row.shortcut.font = f;
        row.shortcut.textColor = row.enabled ? [UIColor colorWithWhite:1 alpha:0.5] : [UIColor colorWithWhite:1 alpha:0.25];
        row.shortcut.textAlignment = NSTextAlignmentRight;
        for (UILabel *l in @[row.check, row.title, row.shortcut]) { l.userInteractionEnabled = NO; [row addSubview:l]; }
        row.accessibilityLabel = r[@"title"];
        [row addTarget:self action:@selector(pick:) forControlEvents:UIControlEventTouchUpInside];
        [_panel addSubview:row];
        cy += rowH;
    }
}
- (void)pick:(C9MenuRow *)row {
    void (^a)(void) = row.action;
    [self dismiss];
    if (a) a();
}
- (void)dismiss { [self removeFromSuperview]; }
@end

// ---------------------------------------------------------------- paper tape

@interface C9TapeCell : UITableViewCell
@property (nonatomic, strong) UILabel *expr, *result;
@end
@implementation C9TapeCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:style reuseIdentifier:rid])) {
        self.backgroundColor = [UIColor clearColor];
        UIView *sel = [[UIView alloc] init]; sel.backgroundColor = [UIColor colorWithWhite:1 alpha:0.10];
        self.selectedBackgroundView = sel;
        _expr = [[UILabel alloc] init];
        _expr.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightRegular];
        _expr.textColor = [C9Theme dimText];
        _expr.textAlignment = NSTextAlignmentRight;
        _expr.lineBreakMode = NSLineBreakByTruncatingHead;
        _result = [[UILabel alloc] init];
        _result.font = [UIFont monospacedDigitSystemFontOfSize:20 weight:UIFontWeightRegular];
        _result.textColor = [C9Theme text];
        _result.textAlignment = NSTextAlignmentRight;
        _result.adjustsFontSizeToFitWidth = YES;
        _result.minimumScaleFactor = 0.5;
        [self.contentView addSubview:_expr];
        [self.contentView addSubview:_result];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.contentView.bounds;
    _expr.frame = CGRectMake(12, 6, b.size.width - 24, 18);
    _result.frame = CGRectMake(12, 25, b.size.width - 24, 26);
}
@end

@implementation C9Tape {
    UITableView *_table;
    UILabel *_title, *_empty;
    UIButton *_clearB, *_doneB;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor colorWithWhite:0.11 alpha:1];
        _title = [[UILabel alloc] init];
        _title.text = L9(@"Paper Tape");
        _title.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        _title.textColor = [C9Theme text];
        [self addSubview:_title];
        _clearB = [UIButton buttonWithType:UIButtonTypeSystem];
        [_clearB setTitle:L9(@"Clear") forState:UIControlStateNormal];
        _clearB.titleLabel.font = [UIFont systemFontOfSize:15];
        [_clearB setTitleColor:[C9Theme opKey] forState:UIControlStateNormal];
        [_clearB addTarget:self action:@selector(clearTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_clearB];
        _doneB = [UIButton buttonWithType:UIButtonTypeSystem];
        [_doneB setTitle:L9(@"Done") forState:UIControlStateNormal];
        _doneB.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        [_doneB setTitleColor:[C9Theme opKey] forState:UIControlStateNormal];
        [_doneB addTarget:self action:@selector(doneTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_doneB];
        _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
        _table.backgroundColor = [UIColor clearColor];
        _table.separatorColor = [UIColor colorWithWhite:1 alpha:0.08];
        _table.rowHeight = 58;
        _table.dataSource = self;
        _table.delegate = self;
        _table.tableFooterView = [[UIView alloc] init];
        if ([_table respondsToSelector:@selector(setCellLayoutMarginsFollowReadableWidth:)]) _table.cellLayoutMarginsFollowReadableWidth = NO;
        [_table registerClass:[C9TapeCell class] forCellReuseIdentifier:@"t"];
        [self addSubview:_table];
        _empty = [[UILabel alloc] init];
        _empty.text = L9(@"No calculations yet");
        _empty.textColor = [UIColor colorWithWhite:1 alpha:0.35];
        _empty.font = [UIFont systemFontOfSize:15];
        _empty.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_empty];
    }
    return self;
}
- (UITableView *)table { return _table; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    CGFloat hh = 44;
    _title.frame = CGRectMake(14, 0, b.size.width - 140, hh);
    _doneB.hidden = self.done == nil;
    CGFloat rx = b.size.width - 8;
    if (self.done) { _doneB.frame = CGRectMake(rx - 56, 0, 56, hh); rx -= 60; }
    _clearB.frame = CGRectMake(rx - 56, 0, 56, hh);
    _table.frame = CGRectMake(0, hh, b.size.width, b.size.height - hh);
    _empty.frame = CGRectMake(0, hh, b.size.width, 60);
}
- (void)reload {
    [_table reloadData];
    NSInteger n = self.count ? self.count() : 0;
    _empty.hidden = n > 0;
    _clearB.enabled = n > 0;
    _clearB.alpha = n > 0 ? 1 : 0.4;
    if (n > 0) [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:n - 1 inSection:0] atScrollPosition:UITableViewScrollPositionBottom animated:NO];
}
- (void)clearTapped { if (self.clear) self.clear(); [self reload]; }
- (void)doneTapped { if (self.done) self.done(); }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.count ? self.count() : 0; }
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    C9TapeCell *c = [tv dequeueReusableCellWithIdentifier:@"t" forIndexPath:ip];
    NSString *e = @"", *r = @"";
    if (self.entry) self.entry(ip.row, &e, &r);
    c.expr.text = e;
    c.result.text = [@"= " stringByAppendingString:r];
    return c;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (self.recall) self.recall(ip.row);
}
// long press on a row: Copy (the result)
- (BOOL)tableView:(UITableView *)tv shouldShowMenuForRowAtIndexPath:(NSIndexPath *)ip { return YES; }
- (BOOL)tableView:(UITableView *)tv canPerformAction:(SEL)a forRowAtIndexPath:(NSIndexPath *)ip withSender:(id)s { return a == @selector(copy:); }
- (void)tableView:(UITableView *)tv performAction:(SEL)a forRowAtIndexPath:(NSIndexPath *)ip withSender:(id)s {
    if (a != @selector(copy:)) return;
    NSString *e = @"", *r = @"";
    if (self.entry) self.entry(ip.row, &e, &r);
    [UIPasteboard generalPasteboard].string = r;
}
@end
