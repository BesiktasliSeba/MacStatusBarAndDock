// C9App.m: the Calculator's app delegate and window controller (shared with an iOS 9 port; built here for iPadOS 15-17).
// MacStatusBar&Dock 1.8.9.9 (F43): this copy is the iPadOS 15-17 Calculator (calculatorapp/, arm64, bundle com.besiktasliseba.calculator).
// Dark in both appearances first (macOS Calculator's light colours are checked before a light palette is drawn); the test channel only in
// debug builds.
// The maths and the calculator behaviour live in engine/ (plain C, unit-tested on the Mac); this file is layout and input only.
// Nothing runs while the app is idle: no timers, no background work. State is saved when the app leaves the screen.
#import <UIKit/UIKit.h>
#import "Lang9.h"
#import "C9Views.h"
#import <objc/runtime.h>
#include "../engine/calc.h"
#include "../../common/AppMenuRules.h"   // (MSBD_CALC_VIEW_MENU: the bar's View menu ticks, 198-F4)

typedef struct { int row, col, span, code; const char *t; int code2; const char *t2; int style; } KS;
#define F C9StyleFunc
#define D C9StyleDigit
#define O C9StyleOp

static const KS kBasic[] = {
    {0,0,1, CK_AC, "AC", 0, 0, F}, {0,1,1, CK_NEG, "^{+}/_{−}", 0, 0, F}, {0,2,1, CK_PCT, "%", 0, 0, F}, {0,3,1, CK_DIV, "÷", 0, 0, O},
    {1,0,1, CK_7, "7", 0, 0, D}, {1,1,1, CK_8, "8", 0, 0, D}, {1,2,1, CK_9, "9", 0, 0, D}, {1,3,1, CK_MUL, "×", 0, 0, O},
    {2,0,1, CK_4, "4", 0, 0, D}, {2,1,1, CK_5, "5", 0, 0, D}, {2,2,1, CK_6, "6", 0, 0, D}, {2,3,1, CK_SUB, "−", 0, 0, O},
    {3,0,1, CK_1, "1", 0, 0, D}, {3,1,1, CK_2, "2", 0, 0, D}, {3,2,1, CK_3, "3", 0, 0, D}, {3,3,1, CK_ADD, "+", 0, 0, O},
    {4,0,2, CK_0, "0", 0, 0, D}, {4,2,1, CK_DOT, ".", 0, 0, D}, {4,3,1, CK_EQ, "=", 0, 0, O},
    {-1},
};
static const KS kSci[] = {
    {0,0,1, CK_LP, "(", 0, 0, F}, {0,1,1, CK_RP, ")", 0, 0, F}, {0,2,1, CK_MC, "mc", 0, 0, F}, {0,3,1, CK_MPLUS, "m+", 0, 0, F},
    {0,4,1, CK_MMINUS, "m−", 0, 0, F}, {0,5,1, CK_MR, "mr", 0, 0, F},
    {1,0,1, C9Key2nd, "2^{nd}", 0, 0, F}, {1,1,1, CK_SQ, "x^{2}", 0, 0, F}, {1,2,1, CK_CUBE, "x^{3}", 0, 0, F}, {1,3,1, CK_POW, "x^{y}", 0, 0, F},
    {1,4,1, CK_EXP, "e^{x}", CK_YPOWX, "y^{x}", F}, {1,5,1, CK_10X, "10^{x}", CK_2X, "2^{x}", F},
    {2,0,1, CK_INV, "1/x", 0, 0, F}, {2,1,1, CK_SQRT, "^{2}√x", 0, 0, F}, {2,2,1, CK_CBRT, "^{3}√x", 0, 0, F}, {2,3,1, CK_YROOT, "^{y}√x", 0, 0, F},
    {2,4,1, CK_LN, "ln", CK_LOGY, "log_{y}", F}, {2,5,1, CK_LOG10, "log_{10}", CK_LOG2, "log_{2}", F},
    {3,0,1, CK_FACT, "x!", 0, 0, F}, {3,1,1, CK_SIN, "sin", CK_ASIN, "sin^{−1}", F}, {3,2,1, CK_COS, "cos", CK_ACOS, "cos^{−1}", F},
    {3,3,1, CK_TAN, "tan", CK_ATAN, "tan^{−1}", F}, {3,4,1, CK_E, "e", 0, 0, F}, {3,5,1, CK_EE, "EE", 0, 0, F},
    {4,0,1, CK_RAD, "Rad", 0, 0, F}, {4,1,1, CK_SINH, "sinh", CK_ASINH, "sinh^{−1}", F}, {4,2,1, CK_COSH, "cosh", CK_ACOSH, "cosh^{−1}", F},
    {4,3,1, CK_TANH, "tanh", CK_ATANH, "tanh^{−1}", F}, {4,4,1, CK_PI, "π", 0, 0, F}, {4,5,1, CK_RAND, "Rand", 0, 0, F},
    {0,6,1, CK_AC, "AC", 0, 0, F}, {0,7,1, CK_NEG, "^{+}/_{−}", 0, 0, F}, {0,8,1, CK_PCT, "%", 0, 0, F}, {0,9,1, CK_DIV, "÷", 0, 0, O},
    {1,6,1, CK_7, "7", 0, 0, D}, {1,7,1, CK_8, "8", 0, 0, D}, {1,8,1, CK_9, "9", 0, 0, D}, {1,9,1, CK_MUL, "×", 0, 0, O},
    {2,6,1, CK_4, "4", 0, 0, D}, {2,7,1, CK_5, "5", 0, 0, D}, {2,8,1, CK_6, "6", 0, 0, D}, {2,9,1, CK_SUB, "−", 0, 0, O},
    {3,6,1, CK_1, "1", 0, 0, D}, {3,7,1, CK_2, "2", 0, 0, D}, {3,8,1, CK_3, "3", 0, 0, D}, {3,9,1, CK_ADD, "+", 0, 0, O},
    {4,6,2, CK_0, "0", 0, 0, D}, {4,8,1, CK_DOT, ".", 0, 0, D}, {4,9,1, CK_EQ, "=", 0, 0, O},
    {-1},
};
static const KS kProg[] = {
    {0,0,1, CK_AND, "AND", 0, 0, F}, {0,1,1, CK_OR, "OR", 0, 0, F}, {0,2,1, CK_D, "D", 0, 0, D}, {0,3,1, CK_E_HEX, "E", 0, 0, D},
    {0,4,1, CK_F, "F", 0, 0, D}, {0,5,1, CK_AC, "AC", 0, 0, F}, {0,6,1, CK_BACK, "⌫", 0, 0, F},
    {1,0,1, CK_NOR, "NOR", 0, 0, F}, {1,1,1, CK_XOR, "XOR", 0, 0, F}, {1,2,1, CK_A, "A", 0, 0, D}, {1,3,1, CK_B, "B", 0, 0, D},
    {1,4,1, CK_C, "C", 0, 0, D}, {1,5,1, CK_ROL, "RoL", 0, 0, F}, {1,6,1, CK_ROR, "RoR", 0, 0, F},
    {2,0,1, CK_SHL1, "<<", 0, 0, F}, {2,1,1, CK_SHR1, ">>", 0, 0, F}, {2,2,1, CK_7, "7", 0, 0, D}, {2,3,1, CK_8, "8", 0, 0, D},
    {2,4,1, CK_9, "9", 0, 0, D}, {2,5,1, CK_2S, "2's", 0, 0, F}, {2,6,1, CK_1S, "1's", 0, 0, F},
    {3,0,1, CK_SHLY, "X<<Y", 0, 0, F}, {3,1,1, CK_SHRY, "X>>Y", 0, 0, F}, {3,2,1, CK_4, "4", 0, 0, D}, {3,3,1, CK_5, "5", 0, 0, D},
    {3,4,1, CK_6, "6", 0, 0, D}, {3,5,1, CK_DIV, "÷", 0, 0, O}, {3,6,1, CK_SUB, "−", 0, 0, O},
    {4,0,1, CK_BYTEFLIP, "byte flip", 0, 0, F}, {4,1,1, CK_WORDFLIP, "word flip", 0, 0, F}, {4,2,1, CK_1, "1", 0, 0, D},
    {4,3,1, CK_2, "2", 0, 0, D}, {4,4,1, CK_3, "3", 0, 0, D}, {4,5,1, CK_MUL, "×", 0, 0, O}, {4,6,1, CK_ADD, "+", 0, 0, O},
    {5,0,1, CK_FF, "FF", 0, 0, D}, {5,1,1, CK_00, "00", 0, 0, D}, {5,2,3, CK_0, "0", 0, 0, D}, {5,5,2, CK_EQ, "=", 0, 0, O},
    {-1},
};
#undef F
#undef D
#undef O

static NSDictionary *C9Tokens(void) {
    static NSDictionary *d;
    if (!d) d = @{ @"+": @(CK_ADD), @"-": @(CK_SUB), @"*": @(CK_MUL), @"/": @(CK_DIV), @"=": @(CK_EQ), @"%": @(CK_PCT), @"neg": @(CK_NEG),
        @"ac": @(CK_AC), @"c": @(CK_CLEAR), @"back": @(CK_BACK), @"enter": @(CK_EQ), @"swap": @(CK_SWAP), @"rdn": @(CK_ROLLDN), @"rup": @(CK_ROLLUP), @"drop": @(CK_DROP), @"(": @(CK_LP), @")": @(CK_RP), @"mc": @(CK_MC), @"m+": @(CK_MPLUS),
        @"m-": @(CK_MMINUS), @"mr": @(CK_MR), @"sq": @(CK_SQ), @"cube": @(CK_CUBE), @"pow": @(CK_POW), @"ypowx": @(CK_YPOWX), @"exp": @(CK_EXP),
        @"10x": @(CK_10X), @"2x": @(CK_2X), @"inv": @(CK_INV), @"sqrt": @(CK_SQRT), @"cbrt": @(CK_CBRT), @"yroot": @(CK_YROOT), @"ln": @(CK_LN),
        @"log": @(CK_LOG10), @"log2": @(CK_LOG2), @"logy": @(CK_LOGY), @"fact": @(CK_FACT), @"sin": @(CK_SIN), @"cos": @(CK_COS), @"tan": @(CK_TAN),
        @"asin": @(CK_ASIN), @"acos": @(CK_ACOS), @"atan": @(CK_ATAN), @"sinh": @(CK_SINH), @"cosh": @(CK_COSH), @"tanh": @(CK_TANH),
        @"asinh": @(CK_ASINH), @"acosh": @(CK_ACOSH), @"atanh": @(CK_ATANH), @"pi": @(CK_PI), @"e": @(CK_E), @"rand": @(CK_RAND), @"ee": @(CK_EE),
        @"rad": @(CK_RAD), @"and": @(CK_AND), @"or": @(CK_OR), @"nor": @(CK_NOR), @"xor": @(CK_XOR), @"shl": @(CK_SHL1), @"shr": @(CK_SHR1),
        @"shly": @(CK_SHLY), @"shry": @(CK_SHRY), @"rol": @(CK_ROL), @"ror": @(CK_ROR), @"2s": @(CK_2S), @"1s": @(CK_1S), @"bflip": @(CK_BYTEFLIP),
        @"wflip": @(CK_WORDFLIP), @"ff": @(CK_FF), @"00": @(CK_00), @".": @(CK_DOT), @"2nd": @(C9Key2nd) };
    return d;
}

@interface C9Controller : UIViewController <C9BitViewDelegate>
@end

@implementation C9Controller {
    calc *_c;
    UIView *_root, *_toolbar, *_display, *_pad;
    UIButton *_tapeB, *_modeB;
    UILabel *_expr, *_value, *_ind, *_ascii;
    NSMutableArray *_keys, *_baseKeys;
    C9BitView *_bits;
    C9Tape *_tape;
    C9Menu *_menu;
    BOOL _showTape, _second, _seps, _testFrameOn;
    int _builtMode, _maxchars, _tapeShownCount;
    CGFloat _valueMax;
    CGRect _testFrame;
    NSString *_group, *_dec;
    NSString *_ownCopy;            // (1.8.9.9) the text of our last Copy, and the clipboard's change count right after it
    NSInteger _ownCopyCount;
}

// ---------------------------------------------------------------- setup

- (void)loadView {
    UIView *v = [[UIView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    v.backgroundColor = [UIColor blackColor];
    _root = [[UIView alloc] initWithFrame:v.bounds];
    _root.backgroundColor = [C9Theme background];
    _root.clipsToBounds = YES;
    [v addSubview:_root];
    self.view = v;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _c = calc_new();
    NSLocale *loc = [NSLocale currentLocale];
    _group = [loc objectForKey:NSLocaleGroupingSeparator] ?: @",";
    _dec = [loc objectForKey:NSLocaleDecimalSeparator] ?: @".";
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    _seps = [ud objectForKey:@"seps"] ? [ud boolForKey:@"seps"] : YES;
    _showTape = [ud boolForKey:@"showTape"];
    calc_set_format(_c, _group.UTF8String, _dec.UTF8String, _seps);
    NSString *st = [ud stringForKey:@"state"];
    if (st) calc_restore(_c, st.UTF8String);
    _builtMode = -1;
    _keys = [NSMutableArray array];
    _baseKeys = [NSMutableArray array];

    _toolbar = [[UIView alloc] init];
    _toolbar.backgroundColor = [C9Theme background];
    [_root addSubview:_toolbar];
    _tapeB = [UIButton buttonWithType:UIButtonTypeCustom];
    [_tapeB setImage:[self sidebarIcon] forState:UIControlStateNormal];
    _tapeB.accessibilityLabel = L9(@"Paper Tape");
    [_tapeB addTarget:self action:@selector(toggleTape) forControlEvents:UIControlEventTouchUpInside];
    [_toolbar addSubview:_tapeB];
    _modeB = [UIButton buttonWithType:UIButtonTypeCustom];
    _modeB.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    [_modeB setTitleColor:[C9Theme text] forState:UIControlStateNormal];
    [_modeB setTitleColor:[C9Theme dimText] forState:UIControlStateHighlighted];
    _modeB.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [_modeB addTarget:self action:@selector(showMenu) forControlEvents:UIControlEventTouchUpInside];
    [_toolbar addSubview:_modeB];

    _display = [[UIView alloc] init];
    _display.backgroundColor = [C9Theme background];
    [_root addSubview:_display];
    _expr = [[UILabel alloc] init];
    _expr.textColor = [C9Theme dimText];
    _expr.textAlignment = NSTextAlignmentRight;
    _expr.lineBreakMode = NSLineBreakByTruncatingHead;
    [_display addSubview:_expr];
    _value = [[UILabel alloc] init];
    _value.textColor = [C9Theme text];
    _value.textAlignment = NSTextAlignmentRight;
    _value.adjustsFontSizeToFitWidth = YES;
    _value.minimumScaleFactor = 0.2;
    _value.lineBreakMode = NSLineBreakByClipping;
    [_display addSubview:_value];
    _ind = [[UILabel alloc] init];
    _ind.textColor = [C9Theme dimText];
    _ind.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    [_display addSubview:_ind];
    _ascii = [[UILabel alloc] init];
    _ascii.textColor = [C9Theme dimText];
    _ascii.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightRegular];
    [_display addSubview:_ascii];
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(displayHeld:)];
    [_display addGestureRecognizer:lp];
    for (NSNumber *dir in @[@(UISwipeGestureRecognizerDirectionLeft), @(UISwipeGestureRecognizerDirectionRight)]) {
        UISwipeGestureRecognizer *sw = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(displaySwiped:)];
        sw.direction = dir.unsignedIntegerValue;
        [_display addGestureRecognizer:sw];
    }
    int bases[4] = {2, 8, 10, 16};
    for (int i = 0; i < 4; i++) {
        C9Key *k = [[C9Key alloc] init];
        k.code = C9KeyBase + bases[i];
        k.text = [NSString stringWithFormat:@"%d", bases[i]];
        k.style = C9StyleFunc;
        k.layer.cornerRadius = 4;
        [k addTarget:self action:@selector(keyTapped:) forControlEvents:UIControlEventTouchUpInside];
        [_display addSubview:k];
        [_baseKeys addObject:k];
    }

    _bits = [[C9BitView alloc] init];
    _bits.delegate = self;
    [_root addSubview:_bits];
    _pad = [[UIView alloc] init];
    _pad.backgroundColor = [C9Theme separator];
    [_root addSubview:_pad];

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(save) name:UIApplicationWillResignActiveNotification object:nil];
    [nc addObserver:self selector:@selector(save) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(memoryWarning) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
#if DEBUG
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)self, C9TestNotified,
                                    CFSTR("com.besiktasliseba.calculator.test"), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    [self testChannelReady];
#endif
    [self buildKeys];
}

- (UIImage *)sidebarIcon {
    CGSize s = CGSizeMake(22, 17);
    UIGraphicsBeginImageContextWithOptions(s, NO, 0);
    [[UIColor colorWithWhite:1 alpha:0.85] setStroke];
    UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, 20, 15) cornerRadius:3.5];
    p.lineWidth = 1.3;
    [p stroke];
    UIBezierPath *l = [UIBezierPath bezierPath];
    [l moveToPoint:CGPointMake(8, 1.5)]; [l addLineToPoint:CGPointMake(8, 15.5)];
    l.lineWidth = 1.3;
    [l stroke];
    for (int i = 0; i < 3; i++) {
        UIBezierPath *d = [UIBezierPath bezierPath];
        [d moveToPoint:CGPointMake(3.2, 4.5 + i * 2.6)]; [d addLineToPoint:CGPointMake(6, 4.5 + i * 2.6)];
        d.lineWidth = 1.1;
        [d stroke];
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (void)buildKeys {
    int mode = calc_mode(_c);
    if (mode == _builtMode) return;
    _builtMode = mode;
    for (C9Key *k in _keys) [k removeFromSuperview];
    [_keys removeAllObjects];
    const KS *spec = mode == CM_BASIC ? kBasic : mode == CM_SCI ? kSci : kProg;
    for (int i = 0; spec[i].row >= 0; i++) {
        C9Key *k = [[C9Key alloc] init];
        k.code = spec[i].code; k.code2 = spec[i].code2; k.style = spec[i].style;
        k.text = spec[i].code == CK_DOT ? _dec : @(spec[i].t);   // (the iPad's own decimal separator: "," on a Spanish iPad)
        k.text2 = spec[i].t2 ? @(spec[i].t2) : nil;
        k.tag = (spec[i].row << 16) | (spec[i].col << 8) | spec[i].span;
        [k addTarget:self action:@selector(keyTapped:) forControlEvents:UIControlEventTouchUpInside];
        [_pad addSubview:k];
        [_keys addObject:k];
    }
    NSString *title = mode == CM_BASIC ? L9(@"Basic") : mode == CM_SCI ? L9(@"Scientific") : L9(@"Programmer");
    [_modeB setTitle:[title stringByAppendingString:@"  ▾"] forState:UIControlStateNormal];
    _modeB.accessibilityLabel = [L9(@"View: ") stringByAppendingString:title];
    [self.view setNeedsLayout];
}

// ---------------------------------------------------------------- layout (from the bounds only: full screen, rotation, a small window)

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layout];
}
- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)co {
    [super viewWillTransitionToSize:size withTransitionCoordinator:co];
    if (_menu) { [_menu dismiss]; _menu = nil; }   // (dismiss is harmless when it closed itself)
}

- (void)layout {
    _root.frame = _testFrameOn ? _testFrame : self.view.bounds;
    CGRect R = _root.bounds;
    CGFloat W = R.size.width, H = R.size.height;
    CGFloat top = _testFrameOn ? 0 : self.topLayoutGuide.length;
    CGFloat px = 1.0 / [UIScreen mainScreen].scale;
    CGFloat tbH = 38;
    BOOL side = _showTape && W >= 600;
    CGFloat tapeW = side ? MIN(320, MAX(230, floor(W * 0.30))) : 0;
    CGFloat cx = side ? tapeW + px : 0, cw = W - cx;
    _toolbar.frame = CGRectMake(cx, 0, cw, top + tbH);
    _tapeB.frame = CGRectMake(6, top, 44, tbH);
    _modeB.frame = CGRectMake(54, top, 200, tbH);

    int mode = calc_mode(_c);
    int rows = mode == CM_PROG ? 6 : 5, cols = mode == CM_BASIC ? 4 : mode == CM_SCI ? 10 : 7;
    CGFloat ay = top + tbH, ah = H - ay;
    CGFloat dispH, bitsH = 0;
    if (mode == CM_PROG) { dispH = floor(ah * 0.18); bitsH = floor(ah * (cw >= 560 ? 0.13 : 0.21)); }
    else dispH = floor(ah * (mode == CM_BASIC ? 0.28 : 0.27));
    _display.frame = CGRectMake(cx, ay, cw, dispH);
    _bits.hidden = mode != CM_PROG;
    _bits.frame = CGRectMake(cx, ay + dispH, cw, bitsH);
    CGFloat py = ay + dispH + bitsH, ph = H - py;
    _pad.frame = CGRectMake(cx, py, cw, ph);

    // display
    CGFloat m = MAX(10, MIN(20, cw * 0.025));
    CGFloat exprFs = MAX(11, MIN(24, dispH * 0.15));
    _expr.font = [UIFont monospacedDigitSystemFontOfSize:exprFs weight:UIFontWeightRegular];
    CGFloat baseW = 0;
    for (C9Key *k in _baseKeys) k.hidden = mode != CM_PROG;
    if (mode == CM_PROG) {
        CGFloat bw = 38, bh = MAX(22, MIN(28, dispH * 0.22)), bx = m;
        for (C9Key *k in _baseKeys) { k.frame = CGRectMake(bx, dispH * 0.08, bw, bh); k.fontSize = 13; [k refresh]; bx += bw + 4; }
        baseW = bx;
    }
    _expr.frame = CGRectMake(m + baseW, dispH * 0.06, cw - 2 * m - baseW, exprFs * 1.5);
    CGFloat vy = dispH * 0.06 + exprFs * 1.5;
    _value.frame = CGRectMake(m, vy, cw - 2 * m, dispH - vy - dispH * 0.04);
    _valueMax = MIN(_value.frame.size.height * 0.92, 120);
    CGFloat minFs = MAX(16, _valueMax * 0.42);
    UIFont *mf = [UIFont monospacedDigitSystemFontOfSize:minFs weight:UIFontWeightLight];
    CGFloat zw = [@"0" sizeWithAttributes:@{ NSFontAttributeName: mf }].width;
    _maxchars = (int)MAX(8, MIN(26, floor(_value.frame.size.width / MAX(zw, 1))));
    _ind.frame = CGRectMake(m, dispH - 24, 140, 20);
    _ascii.frame = CGRectMake(m, dispH - 24, cw * 0.4, 20);

    // keys
    CGFloat keyH = ph / rows, keyW = cw / cols;
    CGFloat bigFs = MAX(11, MIN(44, MIN(keyH * 0.40, keyW * 0.42)));
    CGFloat smallFs = MAX(10, MIN(24, MIN(keyH * 0.32, keyW * 0.28)));
    for (C9Key *k in _keys) {
        int row = (int)(k.tag >> 16), col = (int)((k.tag >> 8) & 0xFF), span = (int)(k.tag & 0xFF);
        CGFloat x0 = floor(col * (cw + px) / cols), x1 = floor((col + span) * (cw + px) / cols) - px;
        CGFloat y0 = px + floor(row * (ph - px) / rows), y1 = px + floor((row + 1) * (ph - px) / rows) - px;
        k.frame = CGRectMake(x0, y0, x1 - x0, y1 - y0);
        BOOL big = k.style != C9StyleFunc || mode == CM_BASIC || (mode == CM_SCI && col >= 6) || (mode == CM_PROG && k.code == CK_AC);
        CGFloat fs = big ? (k.style == C9StyleFunc ? bigFs * 0.82 : bigFs) : smallFs;
        if (fs != k.fontSize) { k.fontSize = fs; [k refresh]; }
    }
    if (_showTape) {
        if (!_tape) [self makeTape];
        _tape.done = side ? nil : ^{ [self toggleTape]; };
        _tape.frame = side ? CGRectMake(0, top, tapeW, H - top) : CGRectMake(cx, ay, cw, ah);
        [_root bringSubviewToFront:_tape];
        [_tape setNeedsLayout];
    }
    _tape.hidden = !_showTape;
    [self refresh];
}

// ---------------------------------------------------------------- state to screen

- (void)refresh {
    char b[200];
    calc_display(_c, b, sizeof b, _maxchars);
    NSString *v = @(b);
    UIFont *f = [UIFont monospacedDigitSystemFontOfSize:_valueMax weight:UIFontWeightLight];
    CGFloat w = [v sizeWithAttributes:@{ NSFontAttributeName: f }].width, avail = _value.bounds.size.width;
    if (w > avail && w > 0) f = [UIFont monospacedDigitSystemFontOfSize:MAX(8, floor(_valueMax * avail / w)) weight:UIFontWeightLight];
    _value.font = f;
    _value.text = v;
    char e[700];
    calc_expression(_c, e, sizeof e);
    _expr.text = @(e);
    int mode = calc_mode(_c), pend = calc_pending_op(_c);
    for (C9Key *k in _keys) {
        NSString *t = nil;
        if (k.code == CK_AC) t = calc_ac_shows_c(_c) ? @"C" : @"AC";
        if (k.code == CK_EQ) t = calc_rpn(_c) ? @"enter" : @"=";   // (1.8.9.9, F43: RPN's keys, as macOS Calculator labels them)
        if (k.code == CK_LP) t = calc_rpn(_c) ? @"x\u21C6y" : @"(";
        if (k.code == CK_RP) t = calc_rpn(_c) ? @"R\u2193" : @")";
        if (k.code == CK_RAD) t = calc_is_rad(_c) ? @"Deg" : @"Rad";
        if (t && ![t isEqualToString:k.text]) { k.text = t; [k refresh]; }
        k.second = _second;
        k.active = (k.style == C9StyleOp && k.code == pend && pend) || (k.code == C9Key2nd && _second);
        k.enabled = k.code >= C9Key2nd ? YES : calc_key_enabled(_c, k.code);
    }
    NSMutableArray *ind = [NSMutableArray array];
    if (mode == CM_SCI && calc_is_rad(_c)) [ind addObject:@"Rad"];
    if (mode == CM_SCI && calc_has_memory(_c)) [ind addObject:@"M"];
    if (calc_rpn(_c)) [ind addObject:@"RPN"];
    _ind.text = [ind componentsJoinedByString:@"   "];
    _ind.hidden = mode == CM_PROG;
    _ascii.hidden = mode != CM_PROG;
    if (mode == CM_PROG) {
        uint64_t u = calc_prog_value(_c);
        _bits.value = u;
        for (C9Key *k in _baseKeys) k.active = (k.code - C9KeyBase) == calc_base(_c);
        NSMutableString *a = [NSMutableString string];
        BOOL ok = u != 0;
        for (int i = 7; i >= 0 && ok; i--) {
            unsigned ch = (unsigned)((u >> (i * 8)) & 0xFF);
            if (!ch && !a.length) continue;
            if (ch < 0x20 || ch > 0x7E) ok = NO; else [a appendFormat:@"%c", ch];
        }
        _ascii.text = ok && a.length ? [NSString stringWithFormat:@"“%@”", a] : @"";
    }
    if (_showTape && _tape) {
        int n = calc_tape_count(_c);
        if (n != _tapeShownCount) { _tapeShownCount = n; [_tape reload]; }
    }
}

// ---------------------------------------------------------------- input

- (void)keyTapped:(C9Key *)k { [self press:(k.second && k.code2) ? k.code2 : k.code]; }
- (void)press:(int)code {
    if (_menu) { [_menu dismiss]; _menu = nil; }   // (dismiss is harmless when it closed itself)
    if (code == C9Key2nd) { _second = !_second; [self refresh]; return; }
    if (code > C9KeyBase) { calc_set_base(_c, code - C9KeyBase); [self refresh]; return; }
    calc_key(_c, code);
    [self refresh];
}
- (void)bitViewToggled:(int)bit { calc_toggle_bit(_c, bit); [self refresh]; }
- (void)displaySwiped:(UISwipeGestureRecognizer *)g { calc_key(_c, CK_BACK); [self refresh]; }
- (void)displayHeld:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    [self becomeFirstResponder];
    UIMenuController *mc = [UIMenuController sharedMenuController];
    CGRect r = _value.frame;
    CGFloat tw = MIN(r.size.width, [_value.text sizeWithAttributes:@{ NSFontAttributeName: _value.font }].width);
    [mc setTargetRect:CGRectMake(CGRectGetMaxX(r) - tw, r.origin.y, tw, r.size.height) inView:_display];
    [mc setMenuVisible:YES animated:YES];
}
- (BOOL)canBecomeFirstResponder { return YES; }
// (1.8.9.9) UIKit asks this before it runs a key command (iPadOS 13 and later: the target of its action is the first responder in the chain
// that answers YES), so the keyboard's actions answer YES too; a NO for them made every hardware key do nothing (every hardware key). The display's menu
// still shows Copy and Paste only (the only standard edit actions here).
- (BOOL)canPerformAction:(SEL)a withSender:(id)s {
    if (a == @selector(copy:)) return YES;
    if (a == @selector(paste:)) return [self canPaste];
    if (a == @selector(kbd:) || a == @selector(kbdShift:) || a == @selector(kbdCmd:) || a == @selector(kbdView:)) return YES;
    return NO;
}
// Paste is offered when the clipboard holds text: asked with hasStrings, which reads nothing (reading the text itself to decide gave
// nothing on iPadOS 16-17, so Paste stayed greyed after our own Copy).
- (BOOL)canPaste { return [UIPasteboard generalPasteboard].hasStrings; }
- (void)copy:(id)s {
    char b[160]; calc_copy(_c, b, sizeof b);
    if (!b[0]) return;
    UIPasteboard *pb = [UIPasteboard generalPasteboard];
    pb.string = @(b);
    _ownCopy = @(b); _ownCopyCount = pb.changeCount;
}
// The clipboard still holding our own Copy (its change count unchanged since): that text, without asking iPadOS for it again; anything else is
// read from the clipboard under iPadOS's own rules (16 and later: its permission prompt for another app's text, the first time).
- (NSString *)textToPaste {
    UIPasteboard *pb = [UIPasteboard generalPasteboard];
    if (_ownCopy && pb.changeCount == _ownCopyCount) return _ownCopy;
    return pb.string;
}
- (void)paste:(id)s {
    NSString *t = [self textToPaste];
    if (t.length && t.length < 150 && calc_paste(_c, t.UTF8String)) [self refresh];
}

- (void)setMode:(int)m {
    calc_set_mode(_c, m);
    _second = NO;
    [self buildKeys];
    [self.view setNeedsLayout];
    [self.view layoutIfNeeded];
}
- (void)toggleTape {
    if (_menu) { [_menu dismiss]; _menu = nil; }   // (dismiss is harmless when it closed itself)
    _showTape = !_showTape;
    _tapeShownCount = -1;
    [[NSUserDefaults standardUserDefaults] setBool:_showTape forKey:@"showTape"];
    [self.view setNeedsLayout];
    [self.view layoutIfNeeded];
}
- (void)toggleSeps {
    _seps = !_seps;
    calc_set_format(_c, _group.UTF8String, _dec.UTF8String, _seps);
    [[NSUserDefaults standardUserDefaults] setBool:_seps forKey:@"seps"];
    [self refresh];
}
- (void)makeTape {
    _tape = [[C9Tape alloc] init];
    __weak C9Controller *ws = self;
    _tape.count = ^NSInteger { C9Controller *s = ws; return s ? calc_tape_count(s->_c) : 0; };
    _tape.entry = ^(NSInteger i, NSString **e, NSString **r) {
        C9Controller *s = ws; if (!s) return;
        char eb[300], rb[80];
        calc_tape_entry(s->_c, (int)i, eb, sizeof eb, rb, sizeof rb);
        *e = @(eb); *r = @(rb);
    };
    _tape.recall = ^(NSInteger i) { C9Controller *s = ws; if (!s) return; calc_tape_recall(s->_c, (int)i); [s refresh]; };
    _tape.clear = ^{ C9Controller *s = ws; if (!s) return; calc_tape_clear(s->_c); s->_tapeShownCount = 0; };
    [_root addSubview:_tape];
}
- (void)memoryWarning { if (!_showTape && _tape) { [_tape removeFromSuperview]; _tape = nil; } }

- (void)showMenu {
    if (_menu.superview) { [_menu dismiss]; _menu = nil; return; }   // (a second tap closes it; a menu that closed itself has no superview)
    _menu = nil;
    int mode = calc_mode(_c);
    __weak C9Controller *ws = self;
    BOOL canPaste = [self canPaste];
    NSArray *rows = @[
        @{ @"title": L9(@"Basic"), @"shortcut": @"⌘1", @"checked": @(mode == CM_BASIC), @"action": ^{ [ws setMode:CM_BASIC]; } },
        @{ @"title": L9(@"Scientific"), @"shortcut": @"⌘2", @"checked": @(mode == CM_SCI), @"action": ^{ [ws setMode:CM_SCI]; } },
        @{ @"title": L9(@"Programmer"), @"shortcut": @"⌘3", @"checked": @(mode == CM_PROG), @"action": ^{ [ws setMode:CM_PROG]; } },
        @{ @"separator": @YES },
        @{ @"title": L9(@"Show Paper Tape"), @"shortcut": @"⌘T", @"checked": @(_showTape), @"action": ^{ [ws toggleTape]; } },
        @{ @"title": L9(@"Thousands Separators"), @"shortcut": @"", @"checked": @(_seps), @"action": ^{ [ws toggleSeps]; } },
        @{ @"title": L9(@"RPN Mode"), @"shortcut": @"⌘R", @"checked": @(calc_rpn(_c) != 0), @"enabled": @(mode != CM_PROG), @"action": ^{ [ws toggleRPN]; } },
        @{ @"separator": @YES },
        @{ @"title": L9(@"Copy"), @"shortcut": @"⌘C", @"action": ^{ [ws copy:nil]; } },
        @{ @"title": L9(@"Paste"), @"shortcut": @"⌘V", @"enabled": @(canPaste), @"action": ^{ [ws paste:nil]; } },
        @{ @"separator": @YES },
        @{ @"title": L9(@"Clear Paper Tape"), @"shortcut": @"", @"enabled": @(calc_tape_count(_c) > 0), @"action": ^{ C9Controller *s = ws; if (!s) return; calc_tape_clear(s->_c); s->_tapeShownCount = -1; [s refresh]; } },
    ];
    CGRect a = [_toolbar convertRect:_modeB.frame toView:_root];
    _menu = [C9Menu showInView:_root from:a rows:rows];
}

// ---------------------------------------------------------------- hardware keyboard

- (NSArray *)keyCommands {
    static NSArray *cmds;
    if (cmds) return cmds;
    NSMutableArray *a = [NSMutableArray array];
    void (^add)(NSString *, UIKeyModifierFlags, SEL, NSString *) = ^(NSString *in, UIKeyModifierFlags f, SEL s, NSString *t) {
        UIKeyCommand *k = t ? [UIKeyCommand keyCommandWithInput:in modifierFlags:f action:s discoverabilityTitle:t] : [UIKeyCommand keyCommandWithInput:in modifierFlags:f action:s];
        [a addObject:k];
    };
    for (char ch = '0'; ch <= '9'; ch++) add([NSString stringWithFormat:@"%c", ch], 0, @selector(kbd:), nil);
    for (char ch = 'a'; ch <= 'f'; ch++) add([NSString stringWithFormat:@"%c", ch], 0, @selector(kbd:), nil);
    for (NSString *s in @[@".", @",", @"+", @"-", @"*", @"/", @"=", @"\r", @"%", @"^", @"(", @")", @"\b", UIKeyInputEscape]) add(s, 0, @selector(kbd:), nil);
    add(@"=", UIKeyModifierShift, @selector(kbdShift:), nil); add(@"8", UIKeyModifierShift, @selector(kbdShift:), nil);
    add(@"9", UIKeyModifierShift, @selector(kbdShift:), nil); add(@"0", UIKeyModifierShift, @selector(kbdShift:), nil);
    add(@"5", UIKeyModifierShift, @selector(kbdShift:), nil); add(@"6", UIKeyModifierShift, @selector(kbdShift:), nil);
    add(@"1", UIKeyModifierCommand, @selector(kbdView:), L9(@"Basic")); add(@"2", UIKeyModifierCommand, @selector(kbdView:), L9(@"Scientific"));
    add(@"3", UIKeyModifierCommand, @selector(kbdView:), L9(@"Programmer")); add(@"t", UIKeyModifierCommand, @selector(kbdView:), L9(@"Show Paper Tape"));
    add(@"c", UIKeyModifierCommand, @selector(kbdCmd:), L9(@"Copy")); add(@"v", UIKeyModifierCommand, @selector(kbdCmd:), L9(@"Paste"));
    add(@"r", UIKeyModifierCommand, @selector(kbdView:), L9(@"RPN Mode"));
    // (1.8.9.9) Return, Escape and Delete go to the calculator before iPadOS's own use of them (its focus system presses a focused button
    // with Return): as on a Mac, Return is =, Escape clears, Delete removes the last digit
    if (@available(iOS 15.0, *))
        for (UIKeyCommand *k in a)
            if (!k.modifierFlags && ([k.input isEqualToString:@"\r"] || [k.input isEqualToString:@"\b"] || [k.input isEqualToString:UIKeyInputEscape])) k.wantsPriorityOverSystemBehavior = YES;
    cmds = a;
    return cmds;
}
- (void)kbd:(UIKeyCommand *)k {
    NSString *s = k.input;
    unichar ch = s.length == 1 ? [s characterAtIndex:0] : 0;
    int code = -1;
    if (ch >= '0' && ch <= '9') code = CK_0 + (ch - '0');
    else if (ch >= 'a' && ch <= 'f') code = CK_A + (ch - 'a');
    else if ([s isEqualToString:UIKeyInputEscape]) code = CK_AC;
    else switch (ch) {
        case '.': case ',': code = CK_DOT; break;
        case '+': code = CK_ADD; break;
        case '-': code = CK_SUB; break;
        case '*': code = CK_MUL; break;
        case '/': code = CK_DIV; break;
        case '=': case '\r': code = CK_EQ; break;
        case '%': code = CK_PCT; break;
        case '^': code = CK_POW; break;
        case '(': code = CK_LP; break;
        case ')': code = CK_RP; break;
        case '\b': code = CK_BACK; break;
    }
    if (code >= 0) [self press:code];
}
- (void)kbdShift:(UIKeyCommand *)k {
    NSDictionary *m = @{ @"=": @(CK_ADD), @"8": @(CK_MUL), @"9": @(CK_LP), @"0": @(CK_RP), @"5": @(CK_PCT), @"6": @(CK_POW) };
    NSNumber *c = m[k.input];
    if (c) [self press:c.intValue];
}
- (void)kbdView:(UIKeyCommand *)k { [self kbdCmd:k]; }   // (the modes, RPN Mode and the tape: the bar's View menu knows them by this action, AppMenuRules.h)
- (void)kbdCmd:(UIKeyCommand *)k {
    NSString *s = k.input;
    if ([s isEqualToString:@"1"]) [self setMode:CM_BASIC];
    else if ([s isEqualToString:@"2"]) [self setMode:CM_SCI];
    else if ([s isEqualToString:@"3"]) [self setMode:CM_PROG];
    else if ([s isEqualToString:@"t"]) [self toggleTape];
    else if ([s isEqualToString:@"c"]) [self copy:nil];
    else if ([s isEqualToString:@"v"]) [self paste:nil];
    else if ([s isEqualToString:@"r"]) [self toggleRPN];
}
// The bar's View menu ticks the current mode and RPN Mode while it is on, as macOS Calculator's View menu (the version after 1.8.9.9, 198-F4):
// the bar's app menus ask each shortcut's target this before they list it (appbridge/AppMenus.h). Only the tick: the shortcuts stay enabled
// (a greyed copy would block its key; RPN Mode does nothing in Programmer by itself, toggleRPN).
- (void)validateCommand:(UICommand *)c API_AVAILABLE(ios(13.0)) {
    [super validateCommand:c];
    if (!MSBD_CALC_VIEW_MENU || c.action != @selector(kbdView:) || ![c isKindOfClass:[UIKeyCommand class]]) return;
    NSString *key = ((UIKeyCommand *)c).input;
    int mode = calc_mode(_c), want = [key isEqualToString:@"1"] ? CM_BASIC : [key isEqualToString:@"2"] ? CM_SCI : [key isEqualToString:@"3"] ? CM_PROG : -1;
    if (want >= 0) c.state = mode == want ? UIMenuElementStateOn : UIMenuElementStateOff;
    else if ([key isEqualToString:@"r"]) c.state = calc_rpn(_c) ? UIMenuElementStateOn : UIMenuElementStateOff;
}
- (void)toggleRPN {   // (1.8.9.9, F43: View > RPN Mode, Command-R; Basic and Scientific)
    if (_menu) { [_menu dismiss]; _menu = nil; }
    if (calc_mode(_c) == CM_PROG) return;
    calc_set_rpn(_c, !calc_rpn(_c));
    [self save];
    [self refresh];
}

- (void)viewDidAppear:(BOOL)animated { [super viewDidAppear:animated]; [self becomeFirstResponder]; }
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskAll; }
- (BOOL)shouldAutorotate { return YES; }

- (void)save {
    static char buf[65536];
    if (calc_save(_c, buf, sizeof buf)) [[NSUserDefaults standardUserDefaults] setObject:@(buf) forKey:@"state"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

// ---------------------------------------------------------------- test channel (agents' tests on the iPad: idle until a command comes)
// (debug builds) root writes /var/mobile/Library/Caches/com.besiktasliseba.calculator.test/c9cmd.txt and posts com.besiktasliseba.calculator.test;
// the answer goes to c9out.txt in the same folder; c9ready.txt there says the channel is listening (the app's pid). (1.8.9.9: the folder was the app's
// NSTemporaryDirectory(), which the lanes took to be <container>/tmp -- it was not, so no command was ever read: one fixed folder now, as the app
// has no data container since 1.8.9.9.)
#if DEBUG
static NSString *C9TestDir(void) { return @"/var/mobile/Library/Caches/com.besiktasliseba.calculator.test"; }
- (void)testChannelReady {
    NSString *dir = C9TestDir();
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{ NSFilePosixPermissions: @0755 } error:nil];
    NSString *r = [NSString stringWithFormat:@"pid=%d\ntmp=%@\nhome=%@\n", getpid(), NSTemporaryDirectory(), NSHomeDirectory()];
    [r writeToFile:[dir stringByAppendingPathComponent:@"c9ready.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
#endif

#if DEBUG
static void C9TestNotified(CFNotificationCenterRef c, void *observer, CFStringRef name, const void *obj, CFDictionaryRef info) {
    C9Controller *s = (__bridge C9Controller *)observer;
    dispatch_async(dispatch_get_main_queue(), ^{ [s runTestFile]; });
}
#endif
- (void)runTestFile {
#if DEBUG
    NSString *dir = C9TestDir();
#else
    NSString *dir = NSTemporaryDirectory();
#endif
    NSString *cmdPath = [dir stringByAppendingPathComponent:@"c9cmd.txt"];
    NSString *cmds = [NSString stringWithContentsOfFile:cmdPath encoding:NSUTF8StringEncoding error:nil];
    if (!cmds) return;
    [[NSFileManager defaultManager] removeItemAtPath:cmdPath error:nil];
    NSMutableString *out = [NSMutableString string];
    for (NSString *line in [cmds componentsSeparatedByString:@"\n"]) {
        NSString *l = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (!l.length) continue;
        [out appendString:[self runTest:l]];
        [out appendString:@"\n"];
    }
    [out writeToFile:[dir stringByAppendingPathComponent:@"c9out.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
- (C9Key *)keyFor:(int)code {
    for (C9Key *k in _keys) if (k.code == code || (k.code2 == code && _second)) return k;
    for (C9Key *k in _baseKeys) if (k.code == code) return k;
    return nil;
}
- (int)codeForToken:(NSString *)t {
    NSNumber *n = C9Tokens()[t];
    if (n) return n.intValue;
    if (t.length == 1) {
        unichar ch = [t characterAtIndex:0];
        if (ch >= '0' && ch <= '9') return CK_0 + (ch - '0');
        if (ch >= 'A' && ch <= 'F') return CK_A + (ch - 'A');
    }
    if ([t hasPrefix:@"base"]) return C9KeyBase + [[t substringFromIndex:4] intValue];
    return -1;
}
- (NSString *)runTest:(NSString *)l {
    NSArray *w = [l componentsSeparatedByString:@" "];
    NSString *v = w[0];
    NSString *arg = w.count > 1 ? [l substringFromIndex:v.length + 1] : @"";
    if ([v isEqualToString:@"keys"]) {
        for (NSString *t in [arg componentsSeparatedByString:@" "]) {
            if (!t.length) continue;
            int code = [self codeForToken:t];
            if (code >= 0) { [self press:code]; continue; }
            for (NSUInteger i = 0; i < t.length; i++) {   // a number typed key by key
                int c2 = [self codeForToken:[t substringWithRange:NSMakeRange(i, 1)]];
                if (c2 >= 0) [self press:c2];
            }
        }
        return [self state];
    }
    if ([v isEqualToString:@"mode"]) { [self setMode:[arg isEqualToString:@"prog"] ? CM_PROG : [arg isEqualToString:@"sci"] ? CM_SCI : CM_BASIC]; return [self state]; }
    if ([v isEqualToString:@"base"]) { calc_set_base(_c, arg.intValue); [self refresh]; return [self state]; }
    if ([v isEqualToString:@"tape"]) { if (_showTape != (arg.intValue != 0)) [self toggleTape]; return [self state]; }
    if ([v isEqualToString:@"seps"]) { if (_seps != (arg.intValue != 0)) [self toggleSeps]; return [self state]; }
    if ([v isEqualToString:@"second"]) { _second = arg.intValue != 0; [self refresh]; return [self state]; }
    if ([v isEqualToString:@"menu"]) { if ((_menu.superview != nil) != (arg.intValue != 0)) [self showMenu]; return [self state]; }
    if ([v isEqualToString:@"bit"]) { [self bitViewToggled:arg.intValue]; return [self state]; }
    if ([v isEqualToString:@"paste"]) { [UIPasteboard generalPasteboard].string = arg; [self paste:nil]; return [self state]; }
    // the iPad's clipboard is the user's: kept aside unread while the tests use it, and put back (pbsave / pbrestore); pbis only says yes or no
    if ([v isEqualToString:@"pbsave"]) { NSArray *saved = [UIPasteboard generalPasteboard].items; objc_setAssociatedObject(self, "pb", saved, OBJC_ASSOCIATION_RETAIN); return [NSString stringWithFormat:@"pbsave %lu item(s)", (unsigned long)saved.count]; }
    if ([v isEqualToString:@"pbrestore"]) { NSArray *saved = objc_getAssociatedObject(self, "pb"); if (!saved) return @"pbrestore: nothing saved"; [UIPasteboard generalPasteboard].items = saved; objc_setAssociatedObject(self, "pb", nil, OBJC_ASSOCIATION_RETAIN); return [NSString stringWithFormat:@"pbrestore %lu item(s)", (unsigned long)saved.count]; }
    if ([v isEqualToString:@"pbset"]) { [UIPasteboard generalPasteboard].string = arg; return @"pbset"; }
    if ([v isEqualToString:@"pbis"]) { return [NSString stringWithFormat:@"pbis %@", [[UIPasteboard generalPasteboard].string isEqualToString:arg] ? @"yes" : @"no"]; }
    if ([v isEqualToString:@"copy"]) { [self copy:nil]; return [NSString stringWithFormat:@"pasteboard=%@", [UIPasteboard generalPasteboard].string]; }
    if ([v isEqualToString:@"holddisplay"]) {   // the long-press menu, as a finger would open it
        [self becomeFirstResponder];
        UIMenuController *mc = [UIMenuController sharedMenuController];
        [mc setTargetRect:_value.frame inView:_display];
        [mc setMenuVisible:YES animated:NO];
        return [NSString stringWithFormat:@"menuVisible=%d", mc.menuVisible];
    }
    if ([v isEqualToString:@"frame"]) {
        if ([arg isEqualToString:@"full"]) _testFrameOn = NO;
        else if (w.count == 5) { _testFrameOn = YES; _testFrame = CGRectMake([w[1] doubleValue], [w[2] doubleValue], [w[3] doubleValue], [w[4] doubleValue]); }
        self.view.backgroundColor = _testFrameOn ? [UIColor colorWithWhite:0.55 alpha:1] : [UIColor blackColor];
        [self.view setNeedsLayout]; [self.view layoutIfNeeded];
        return [self state];
    }
    if ([v isEqualToString:@"orient"]) {
        int o = [arg isEqualToString:@"left"] ? UIInterfaceOrientationLandscapeLeft : [arg isEqualToString:@"right"] ? UIInterfaceOrientationLandscapeRight : UIInterfaceOrientationPortrait;
        [[UIDevice currentDevice] setValue:@(o) forKey:@"orientation"];
        return [self state];
    }
    if ([v isEqualToString:@"where"]) {   // a key's centre in the screen's portrait points (for kttouch)
        UIView *target = nil;
        if ([arg isEqualToString:@"display"]) target = _display;
        else if ([arg isEqualToString:@"modebutton"]) target = _modeB;
        else if ([arg isEqualToString:@"tapebutton"]) target = _tapeB;
        else if ([arg isEqualToString:@"bits"]) target = _bits;
        else { int code = [self codeForToken:arg]; if (code >= 0) target = [self keyFor:code]; }
        if (!target || target.hidden || !target.window) return [NSString stringWithFormat:@"where %@: not on screen", arg];
        CGPoint p = CGPointMake(CGRectGetMidX(target.bounds), CGRectGetMidY(target.bounds));
        CGPoint s = [target convertPoint:p toCoordinateSpace:[UIScreen mainScreen].fixedCoordinateSpace];
        CGRect fr = [target convertRect:target.bounds toCoordinateSpace:[UIScreen mainScreen].fixedCoordinateSpace];
        return [NSString stringWithFormat:@"where %@ %.0f %.0f size %.0fx%.0f", arg, s.x, s.y, fr.size.width, fr.size.height];
    }
    if ([v isEqualToString:@"layout"]) {   // every key: label, frame, font size
        NSMutableString *s = [NSMutableString stringWithFormat:@"root %@ maxchars %d valueFont %.1f\n", NSStringFromCGRect(_root.frame), _maxchars, _value.font.pointSize];
        for (C9Key *k in _keys) [s appendFormat:@"%@ %@ fs %.1f%@\n", k.label.text, NSStringFromCGRect(k.frame), k.fontSize, k.enabled ? @"" : @" off"];
        return s;
    }
    if ([v isEqualToString:@"save"]) { [self save]; return @"saved"; }
    if ([v isEqualToString:@"rpn"]) { if (calc_rpn(_c) != [arg isEqualToString:@"on"]) [self toggleRPN]; return [self state]; }
    // (1.8.9.9) what the clipboard says without being read (hasStrings, change count, item count) and whether the text read now is our own Copy;
    // the keyboard's state: first responder, key window, the scene's state, iPadOS's focused item
    if ([v isEqualToString:@"pbinfo"]) {
        UIPasteboard *pb = [UIPasteboard generalPasteboard];
        NSInteger cc = pb.changeCount;
        BOOL own = _ownCopy && cc == _ownCopyCount;
        NSString *read = @"not read";
        if (own) { NSString *t = pb.string; read = t ? ([t isEqualToString:_ownCopy] ? @"read: our own text" : @"read: other text") : @"read: nil"; }
        return [NSString stringWithFormat:@"pbinfo hasStrings=%d changeCount=%ld items=%ld ownCopy=%d %@ canPaste=%d", pb.hasStrings, (long)cc, (long)pb.numberOfItems, own, read, [self canPaste]];
    }
    if ([v isEqualToString:@"responder"]) {
        UIWindow *w = self.view.window;
        NSString *scene = @"-", *focused = @"-";
        if (@available(iOS 13.0, *)) scene = [NSString stringWithFormat:@"%ld", (long)w.windowScene.activationState];
        if (@available(iOS 15.0, *)) { id f = [UIFocusSystem focusSystemForEnvironment:self].focusedItem; focused = f ? NSStringFromClass([f class]) : @"none"; }
        return [NSString stringWithFormat:@"responder first=%d key=%d scene=%@ focused=%@ keyCommands=%lu canKbd=%d", self.isFirstResponder, w.isKeyWindow, scene, focused,
                (unsigned long)self.keyCommands.count, [self canPerformAction:@selector(kbd:) withSender:nil]];
    }
    if ([v isEqualToString:@"state"]) return [self state];
    return [@"unknown " stringByAppendingString:l];
}
- (NSString *)state {
    char e[700], r[100], ex[700];
    int n = calc_tape_count(_c);
    calc_tape_entry(_c, n - 1, e, sizeof e, r, sizeof r);
    calc_expression(_c, ex, sizeof ex);
    UIInterfaceOrientation o = [UIApplication sharedApplication].statusBarOrientation;
    return [NSString stringWithFormat:@"display=%@\nexpr=%s\nrpn=%d stack=%d\nmode=%d base=%d rad=%d second=%d ac=%@ pending=%d memory=%d error=%d\ntape=%d last=%s = %s showtape=%d seps=%d menu=%d\nbounds=%.0fx%.0f orientation=%d valueFont=%.1f maxchars=%d",
            _value.text, ex, calc_rpn(_c), calc_stack_count(_c), calc_mode(_c), calc_base(_c), calc_is_rad(_c), _second, calc_ac_shows_c(_c) ? @"C" : @"AC", calc_pending_op(_c),
            calc_has_memory(_c), calc_is_error(_c), n, e, r, _showTape, _seps, _menu.superview != nil,
            _root.bounds.size.width, _root.bounds.size.height, (int)o, _value.font.pointSize, _maxchars];
}
@end

// ---------------------------------------------------------------- app

@interface C9AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation C9AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)opts {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    if (@available(iOS 13.0, *)) self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;   // (macOS Calculator's dark look in both appearances)
    self.window.rootViewController = [[C9Controller alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([C9AppDelegate class])); }
}
