// Mac test of which display an icon was tapped on and which one is in use (1.9.5.2, 458): DMOtherDisplayOf, DMIconTapOtherDisplay and
// DMActiveOtherDisplay of statusbar/MSBDWindowCore.x, taken out of the source by tools/test-sblaunch.sh (FUNCS), against stand-ins for
// SpringBoard's activation settings (the icon's window scene under another number on every iPadOS) and its own answer for the display in use.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

@interface UIScreen : NSObject
+ (NSArray<UIScreen *> *)screens;
+ (UIScreen *)mainScreen;
@end
static NSArray<UIScreen *> *gScreens;
@implementation UIScreen
+ (NSArray<UIScreen *> *)screens { return gScreens; }
+ (UIScreen *)mainScreen { return gScreens.firstObject; }
@end
@interface UIWindowScene : NSObject
@property (nonatomic, strong) UIScreen *screen;
@end
@implementation UIWindowScene
@end
@interface UIApplication : NSObject
@property (nonatomic, strong) id activeDisplayWindowScene;
+ (UIApplication *)sharedApplication;
@end
@implementation UIApplication
+ (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [self new]; return a; }
@end
// SpringBoard's activation settings: things of several kinds under numbers; asked counts the questions
static int gAsked;
@interface Settings : NSObject { @public NSMutableDictionary<NSNumber *, id> *d; }
@end
@implementation Settings
- (id)objectForActivationSetting:(unsigned int)n { gAsked++; return d[@(n)]; }
@end
// the same method in another shape (a whole number comes back): never to be called as if it gave an object
static int gWrongCalls;
@interface OddSettings : NSObject
@end
@implementation OddSettings
- (long long)objectForActivationSetting:(double)n { gWrongCalls++; return 0; }
@end

static NSString *Bare(const char *t) { NSMutableString *s = [NSMutableString string]; for (; *t; t++) if (*t < '0' || *t > '9') [s appendFormat:@"%c", *t]; return s; }
static NSString *DMSMExpect(const char *ret, ...) {
    NSMutableString *s = [NSMutableString stringWithFormat:@"%s@:", ret];
    va_list ap; va_start(ap, ret);
    for (const char *p; (p = va_arg(ap, const char *));) [s appendFormat:@"%s", p];
    va_end(ap);
    return s;
}
static NSString *DMSMSigObj(void) { return @"@@:"; }
static BOOL DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) { return [Bare(method_getTypeEncoding(class_getInstanceMethod([obj class], sel))) isEqualToString:want]; }

#include FUNCS

static int fails = 0;
static void Check(BOOL ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails++; }
static UIWindowScene *SceneOn(UIScreen *s) { UIWindowScene *w = [UIWindowScene new]; w.screen = s; return w; }
static Settings *With(int n, id scene) { Settings *s = [Settings new]; s->d = [@{@3: @"com.apple.tips", @12: @7, @40: [NSObject new]} mutableCopy]; if (scene) s->d[@(n)] = scene; return s; }

int main(void) { @autoreleasepool {
    UIScreen *ipad = [UIScreen new], *tv = [UIScreen new];
    gScreens = @[ipad];
    Check(!DMIconTapOtherDisplay(With(63, SceneOn(ipad))) && gAsked == 0, "the iPad alone: not even asked");
    gScreens = @[ipad, tv];
    Check(!DMIconTapOtherDisplay(With(63, nil)) && !DMIconTapOtherDisplay(nil), "a launch that names no scene (no icon view): not told, the iPad's way");
    Check(DMIconTapOtherDisplay(With(63, SceneOn(tv))) == tv, "tapped in the TV's Dock on 16.6: the TV");
    gAsked = 0;
    Check(DMIconTapOtherDisplay(With(63, SceneOn(tv))) == tv && gAsked == 1, "  ... the next tap: one question, the number is known");
    Check(!DMIconTapOtherDisplay(With(63, SceneOn(ipad))), "tapped in the iPad's Dock with the TV on: the iPad");
    Check(DMIconTapOtherDisplay(With(65, SceneOn(tv))) == tv && DMIconTapOtherDisplay(With(69, SceneOn(tv))) == tv, "the numbers of 17.5.1 and 18.5: found as well");
    Check(!DMIconTapOtherDisplay((id)[OddSettings new]) && gWrongCalls == 0, "a method of another shape on some iPadOS: not called, the iPad's way");
    Check(!DMIconTapOtherDisplay([NSObject new]), "  ... no such method: the iPad's way");
    UIApplication *app = [UIApplication sharedApplication];
    Check(!DMActiveOtherDisplay(), "no display in use named: the iPad's way");
    app.activeDisplayWindowScene = SceneOn(ipad); Check(!DMActiveOtherDisplay(), "the iPad in use: the iPad's way");
    app.activeDisplayWindowScene = SceneOn(tv); Check(DMActiveOtherDisplay() == tv, "the TV in use: the TV");
    gScreens = @[ipad]; Check(!DMActiveOtherDisplay(), "  ... unplugged a moment ago: the iPad's way");
    printf("test-otherdisplay: %s\n", fails ? "FAILED" : "all passed");
    return fails ? 1 : 0;
} }
