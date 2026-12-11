// C9Views: the Calculator's views (shared with an iOS 9 port; built here for iPadOS 15-17). Everything is laid out from the bounds it gets.
#import <UIKit/UIKit.h>

enum { C9StyleFunc = 0, C9StyleDigit = 1, C9StyleOp = 2 };
enum { C9Key2nd = 200, C9KeyBase = 300 };   // UI-only key codes (2nd toggle; base selector 300 + base)

// Colours of the macOS Calculator (dark), one place for a light palette later
@interface C9Theme : NSObject
+ (UIColor *)background;
+ (UIColor *)funcKey;
+ (UIColor *)funcKeyPressed;
+ (UIColor *)digitKey;
+ (UIColor *)digitKeyPressed;
+ (UIColor *)opKey;
+ (UIColor *)opKeyPressed;
+ (UIColor *)opKeyActive;
+ (UIColor *)toggleOn;
+ (UIColor *)text;
+ (UIColor *)dimText;
+ (UIColor *)menuBackground;
+ (UIColor *)menuHighlight;
+ (UIColor *)separator;
@end

// "x^{2}", "log_{10}", "^{y}√x": superscript / subscript runs
NSAttributedString *C9Markup(NSString *markup, UIFont *font, UIColor *color);

@interface C9Key : UIControl
@property (nonatomic) int code, code2;        // code2: the 2nd function (0 = none)
@property (nonatomic) int style;
@property (nonatomic, copy) NSString *text, *text2;
@property (nonatomic) BOOL active;            // pending operator / 2nd on
@property (nonatomic) BOOL second;            // show the 2nd label
@property (nonatomic) CGFloat fontSize;
@property (nonatomic, readonly) UILabel *label;
- (void)refresh;
@end

@protocol C9BitViewDelegate <NSObject>
- (void)bitViewToggled:(int)bit;
@end
@interface C9BitView : UIView
@property (nonatomic) uint64_t value;
@property (nonatomic, weak) id<C9BitViewDelegate> delegate;
@end

// A Mac-style menu shown over everything; rows: @{title, shortcut, checked, enabled, action} or @{separator}
@interface C9Menu : UIView
+ (C9Menu *)showInView:(UIView *)host from:(CGRect)anchor rows:(NSArray *)rows;
- (void)dismiss;
@end

@interface C9Tape : UIView <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy) NSInteger (^count)(void);
@property (nonatomic, copy) void (^entry)(NSInteger i, NSString **expr, NSString **result);
@property (nonatomic, copy) void (^recall)(NSInteger i);
@property (nonatomic, copy) void (^clear)(void);
@property (nonatomic, copy) void (^done)(void);   // nil: no Done button (sidebar)
@property (nonatomic, readonly) UITableView *table;
- (void)reload;
@end
