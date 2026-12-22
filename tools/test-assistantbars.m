// test-assistantbars.m -- Mac test of the shortcut bar guard (common/AssistantBarGuard.h; appbridge/AppBridge.x MABInstallAssistantBarGuard; the
// Settings crash on iPadOS 17.5.1, 21 Dec). GUARD_INC = MacAppBridge's section cut out of AppBridge.x (test-assistantbars.sh). The stand-ins do what
// Apple's code of 17.5.1 does (read from the IPSW; 15.6.1, 16.7.7 and 18.5 the same): the bar makes its two button bars on the first YES only, NO only
// hides them; the pill host raises on a nil anchor (left bar, wide pill) or a nil constraint (right bar, compact pill). The guard is on the host's
// setter; the hosting item's getter, which UIKit 17 also calls on the way that always works (hardware keyboard first), must leave the bar alone.
// Usage: test-assistantbars [noguard | flagoff]: both must crash as the iPad did.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <string.h>

static int fails = 0, checks = 0;
static void Check(BOOL ok, const char *what) { checks++; if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

static void MSHookMessageEx(Class c, SEL s, IMP imp, IMP *orig) {   // (as Substrate does it: the class's own method replaced)
    Method m = class_getInstanceMethod(c, s);
    if (!m) { if (orig) *orig = NULL; return; }
    if (orig) *orig = method_getImplementation(m);
    if (!class_addMethod(c, s, imp, method_getTypeEncoding(m))) method_setImplementation(m, imp);
}

@interface FakeButtonBar : NSObject
@property (nonatomic) BOOL hidden;
@end
@implementation FakeButtonBar
@end

@interface FakeAssistantView : NSObject   // TUISystemInputAssistantView
@property (nonatomic, strong) FakeButtonBar *leftButtonBar, *rightButtonBar;
@property (nonatomic) BOOL showsButtonBarItemsInline;
@property (nonatomic) int setterCalls;
@end
@implementation FakeAssistantView
- (void)setShowsButtonBarItemsInline:(BOOL)on {
    _setterCalls++;
    if (on == _showsButtonBarItemsInline) return;
    _showsButtonBarItemsInline = on;
    if (on) {
        if (!_leftButtonBar) _leftButtonBar = [FakeButtonBar new];
        if (!_rightButtonBar) _rightButtonBar = [FakeButtonBar new];
    }
    _leftButtonBar.hidden = !on; _rightButtonBar.hidden = !on;
}
@end

@interface FakePillHost : NSObject   // TUIInputAssistantHostView
@property (nonatomic) BOOL compact;
@property (nonatomic, strong) id bar;
@end
@implementation FakePillHost
- (void)setSystemInputAssistantView:(id)bar {
    if (_bar == bar) return;
    _bar = bar;
    if (!bar) return;
    if (![bar respondsToSelector:@selector(leftButtonBar)]) return;
    if (_compact ? ![bar rightButtonBar] : (![bar leftButtonBar] || ![bar rightButtonBar]))
        [NSException raise:NSInvalidArgumentException format:@"nil anchor"];
}
@end

@interface UIInputViewSet : NSObject
@property (nonatomic, strong) id inputAssistantView;
@end
@implementation UIInputViewSet
@end
@interface UIInputWindowControllerHostingItem : NSObject
@property (nonatomic, strong) UIInputViewSet *inputViewSet;
@property (nonatomic, strong) FakePillHost *pill;
@property (nonatomic) BOOL compactPill;
@end
@implementation UIInputWindowControllerHostingItem
- (id)inputAssistantHostView {
    if (!_pill) { _pill = [FakePillHost new]; _pill.compact = _compactPill; }
    return _pill;
}
@end

static BOOL gFlagOff = NO;
#define MSTestFlag(path) (gFlagOff && strcmp((path), "/tmp/macappbridge-assistantbar-off") == 0)
#undef DEBUG
#include GUARD_INC

// -[UIInputViewSetPlacement_FloatingAssistantApplicator setupHostViewIfNeeded]: YES = the app is still there
static BOOL SetUpPill(UIInputWindowControllerHostingItem *item) {
    @try {
        id bar = [[item inputViewSet] inputAssistantView];
        FakePillHost *host = [item inputAssistantHostView];
        [host setSystemInputAssistantView:bar];
        return YES;
    } @catch (NSException *e) { return NO; }
}
static UIInputWindowControllerHostingItem *Item(id bar, BOOL compact) {
    UIInputWindowControllerHostingItem *i = [UIInputWindowControllerHostingItem new];
    i.inputViewSet = [UIInputViewSet new]; i.inputViewSet.inputAssistantView = bar; i.compactPill = compact;
    return i;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        BOOL noguard = argc > 1 && !strcmp(argv[1], "noguard");
        gFlagOff = argc > 1 && !strcmp(argv[1], "flagoff");
        if (!noguard) MABInstallAssistantBarGuard();
        if (noguard || gFlagOff) {
            FakeAssistantView *v = [FakeAssistantView new]; v.showsButtonBarItemsInline = NO;
            Check(!SetUpPill(Item(v, NO)), "control: floating keyboard first, then a hardware keyboard: the app is gone");
            Check(!SetUpPill(Item([FakeAssistantView new], YES)), "control: the same with the compact pill");
            return fails ? 1 : 0;
        }
        {   // the crash itself, wide and compact
            FakeAssistantView *v = [FakeAssistantView new]; v.showsButtonBarItemsInline = NO;
            Check(SetUpPill(Item(v, NO)), "floating keyboard first, then a hardware keyboard: the app stays");
            Check(v.leftButtonBar && v.rightButtonBar, "  ... both button bars are there");
            Check(!v.showsButtonBarItemsInline && v.leftButtonBar.hidden && v.rightButtonBar.hidden, "  ... hidden, the bar's own value as it was (UIKit shows them)");
            v.showsButtonBarItemsInline = YES;
            Check(!v.leftButtonBar.hidden && !v.rightButtonBar.hidden, "  ... UIKit's next YES shows them");
            Check(SetUpPill(Item([FakeAssistantView new], YES)), "the same with the compact pill");
        }
        {   // a bar that has both is never touched
            FakeAssistantView *v = [FakeAssistantView new]; v.showsButtonBarItemsInline = YES;
            FakeButtonBar *l = v.leftButtonBar, *r = v.rightButtonBar; int calls = v.setterCalls;
            Check(SetUpPill(Item(v, NO)) && v.setterCalls == calls && v.leftButtonBar == l && v.rightButtonBar == r && v.showsButtonBarItemsInline,
                  "docked or hardware keyboard first: the bar is not touched");
            v.showsButtonBarItemsInline = NO; calls = v.setterCalls;
            Check(SetUpPill(Item(v, NO)) && v.setterCalls == calls && !v.showsButtonBarItemsInline, "docked, floating, then a hardware keyboard: not touched");
        }
        {   // the hardware keyboard on first: UIKit asks for the pill host before the bar appears, then the bar gets its bars, then the pill is set up
            FakeAssistantView *v = [FakeAssistantView new]; UIInputWindowControllerHostingItem *i = Item(v, NO);
            (void)[i inputAssistantHostView];
            Check(v.setterCalls == 0 && !v.leftButtonBar && !v.rightButtonBar, "hardware keyboard first: asking for the pill host leaves the bar alone");
            v.showsButtonBarItemsInline = YES; int calls = v.setterCalls;
            Check(SetUpPill(i) && v.setterCalls == calls && v.showsButtonBarItemsInline, "  ... and UIKit's own bars are not touched when the pill is set up");
        }
        {   // nothing to hand over, or another kind of view
            Check(SetUpPill(Item(nil, NO)), "no shortcut bar: nothing happens");
            Check(SetUpPill(Item([NSObject new], NO)), "a view without these methods: left alone");
            UIInputWindowControllerHostingItem *i = [UIInputWindowControllerHostingItem new];
            Check(SetUpPill(i), "no view set: nothing happens");
        }
        {   // off the main thread nothing is touched
            FakeAssistantView *v = [FakeAssistantView new];
            UIInputWindowControllerHostingItem *i = Item(v, NO);
            dispatch_semaphore_t done = dispatch_semaphore_create(0);
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
                @try { [(FakePillHost *)[i inputAssistantHostView] setSystemInputAssistantView:v]; } @catch (NSException *e) { }
                dispatch_semaphore_signal(done);
            });
            dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
            Check(!v.leftButtonBar && v.setterCalls == 0, "another thread: the bar is not touched");
        }
        oMSBDAssistantHostView = NULL;
        Check(!MSBDAssistantBarGuardInstall([NSObject class], NULL, NULL), "an iPadOS without these methods: not installed");
    }
    printf("test-assistantbars: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
