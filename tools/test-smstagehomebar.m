// test-smstagehomebar.m: iPadOS's own home bar in full screen with other windows on the same stage. The two functions are cut out of
// statusbar/MSBDStageManager.x (test-smstagehomebar.sh) and run here with stand-ins for Stage Manager's modifier, its stages and the switch.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#define DM_FEATURE_MARK(name) do { } while (0)
#define NOTIFY_STATUS_OK 0

// ---- stand-ins ----
static BOOL gOurs = YES, gCanNotify = YES;
static int gSwitch = 1;            // showHomeBar: 1 on, 0 off, -1 never set
static int gPosted = 0, gReads = 0;
static uint32_t notify_register_check(const char *name, int *token) { if (!gCanNotify || strcmp(name, "com.besiktasliseba.machomebar/changed")) return 1; *token = 7; gPosted = 1; return 0; }
static uint32_t notify_check(int token, int *check) { *check = gPosted; gPosted = 0; return 0; }
static CFPropertyListRef FakeCopy(CFStringRef key, CFStringRef app, CFStringRef user, CFStringRef host) {
    gReads++;
    if (!CFEqual(key, CFSTR("showHomeBar")) || !CFEqual(app, CFSTR("com.besiktasliseba.machomebar")) || gSwitch < 0) return NULL;
    return CFRetain(gSwitch ? kCFBooleanTrue : kCFBooleanFalse);
}
static Boolean FakeSync(CFStringRef app) { return true; }
#define CFPreferencesCopyValue FakeCopy
#define CFPreferencesAppSynchronize FakeSync
static BOOL DMSMFree(void) { return gOurs; }
static NSString *DMSMSigBool(void) { return @"BOOL"; }
static NSString *DMSMSigObj(void) { return @"id"; }
static BOOL DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) {
    Method m = class_getInstanceMethod(object_getClass(obj), sel);
    char *r = m ? method_copyReturnType(m) : NULL;
    BOOL ok = r && !strcmp(r, [want isEqualToString:@"BOOL"] ? @encode(BOOL) : @encode(id));
    free(r);
    return ok;
}
@interface Stage : NSObject
@property NSDictionary *items;   // window -> its sizing policy (2: full screen)
@end
@implementation Stage
@end
static NSDictionary *DMSMStageItemsMap(id stage) { return ((Stage *)stage).items; }
static BOOL DMSMAttrsFullScreen(id attrs) { return [attrs intValue] == 2; }
@interface Grabber : NSObject
@property (getter=isEnabled) BOOL enabled;
@end
@implementation Grabber
@end
@interface Modifier : NSObject { Stage *_fullScreenAppLayout; }
@property (getter=isDisplayEmbedded) BOOL displayEmbedded;
@property Grabber *homeGrabberSettings;
- (instancetype)initWithStage:(Stage *)s;
@end
@implementation Modifier
- (instancetype)initWithStage:(Stage *)s { if ((self = [super init])) { _fullScreenAppLayout = s; _displayEmbedded = YES; _homeGrabberSettings = [Grabber new]; _homeGrabberSettings.enabled = YES; } return self; }
@end
@interface OtherModifier : NSObject   // (an iPadOS that keeps its stage elsewhere)
@end
@implementation OtherModifier
@end

#include "real.inc"

// Apple's answer as read on 17.5.1 and 18.5: its own stage, exactly one window on it, as large as the screen, the iPad's display, a bar there at all
static BOOL Apple(id self, SEL _cmd, id al) {
    if (![self isKindOfClass:[Modifier class]]) return NO;
    Modifier *m = self;
    Stage *own = object_getIvar(m, class_getInstanceVariable([Modifier class], "_fullScreenAppLayout"));
    return [al isEqual:own] && own.items.count == 1 && [own.items.allValues.firstObject intValue] == 2 && m.isDisplayEmbedded && m.homeGrabberSettings.isEnabled;
}
static int checks = 0, fails = 0;
static void Row(const char *what, BOOL got, BOOL want) { checks++; if (got != want) fails++; printf("%s  %s: %s\n", got == want ? "PASS" : "FAIL", what, got ? "bar" : "no bar"); }
static Stage *S(NSDictionary *items) { Stage *s = [Stage new]; s.items = items; return s; }
static BOOL Ask(Modifier *m, id al) { return DMSMStageHomeBar(m, @selector(description), al); }
int main(void) { @autoreleasepool {
    o_SMStageHomeBar = Apple;
    Stage *alone = S(@{ @"tips": @2 }), *beside = S(@{ @"tips": @2, @"calculator": @0 }), *windows = S(@{ @"tips": @0, @"calculator": @0 }), *one = S(@{ @"tips": @0 });
    Modifier *ma = [[Modifier alloc] initWithStage:alone], *mb = [[Modifier alloc] initWithStage:beside], *mw = [[Modifier alloc] initWithStage:windows], *m1 = [[Modifier alloc] initWithStage:one];
    Row("full screen, alone on the stage", Ask(ma, alone), YES);
    Row("full screen with a second window on the stage", Ask(mb, beside), YES);
    Row("two windows, none full screen (the Dock is there with its own bar)", Ask(mw, windows), NO);
    Row("one window, not full screen", Ask(m1, one), NO);
    Row("another stage than the modifier's own", Ask(mb, S(@{ @"tips": @2, @"notes": @0 })), NO);
    Row("no stage", Ask(mb, nil), NO);
    beside.items = @{ @"tips": @0, @"calculator": @0 };
    Row("the full-screen window is a window again", Ask(mb, beside), NO);
    beside.items = @{ @"tips": @0, @"calculator": @2, @"notes": @0 };
    Row("the other one goes full screen, three on the stage", Ask(mb, beside), YES);
    mb.displayEmbedded = NO;
    Row("the same on an external display", Ask(mb, beside), NO);
    mb.displayEmbedded = YES; mb.homeGrabberSettings.enabled = NO;
    Row("an iPad with a Home button", Ask(mb, beside), NO);
    mb.homeGrabberSettings.enabled = YES;
    Grabber *g = mb.homeGrabberSettings; mb.homeGrabberSettings = nil;
    Row("no bar settings at all", Ask(mb, beside), NO);
    mb.homeGrabberSettings = (id)@"text";
    Row("bar settings of another kind", Ask(mb, beside), NO);
    mb.homeGrabberSettings = g;
    Row("a modifier that keeps its stage elsewhere", DMSMStageHomeBar([OtherModifier new], @selector(description), beside), NO);
    gOurs = NO;
    Row("another window engine, two on the stage: as iPadOS has it", Ask(mb, beside), NO);
    Row("another window engine, alone: as iPadOS has it", Ask(ma, alone), YES);
    gOurs = YES;
    int reads = gReads;
    for (int i = 0; i < 100; i++) (void)Ask(mb, beside);
    Row("100 layouts read the switch again", gReads != reads, NO);
    gSwitch = 0; gPosted = 1;
    Row("the switch goes off", Ask(mb, beside), NO);
    Row("the switch off, alone: iPadOS's answer stays", Ask(ma, alone), YES);
    gSwitch = 1; gPosted = 1;
    Row("the switch goes on again", Ask(mb, beside), YES);
    gSwitch = -1; gPosted = 1;
    Row("the switch never set (off)", Ask(mb, beside), NO);
    printf("test-smstagehomebar: %d rows, %d failed\n", checks, fails);
    return fails ? 1 : 0;
} }
