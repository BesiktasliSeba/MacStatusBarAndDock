// MSBDCalculatorModule.m -- Calculator, our own Control Center control (MacCalculator.bundle, 1.9.0 item 274): opens our Calculator
// (calculatorapp/, com.besiktasliseba.calculator) as Apple's app-launch controls open their apps. iPadOS 15-17 only: 18 has Apple's Calculator
// with Apple's own Calculator control, and no Calculator of ours (calculatorapp/engine/CalcShip.h).
// Apple's own app-launch control, not a copy of one: Control Center's CCUIAppLauncherModule (ControlCenterUIKit; Apple's Calculator control is
// that class with CCAssociatedBundleIdentifier com.apple.calculator in its Info.plist, read on 16.7.7) reads this bundle's Info.plist -- our
// Calculator's bundle id, its display name -- and a tap goes through Control Center's own -openApplication:completionHandler: (its module
// context; ControlCenterUIKit 15.6.1, -[CCUIAppLauncherModule handleTapWithTouchType:]): SpringBoard opens the app as from the Home Screen, so
// on the Lock Screen it asks to unlock first, and the window engine in use opens it as it opens any app (in its window). Nothing runs at rest:
// no timer, no notification, no state of our own.
// The glyph: Apple's Calculator control's own one, read at run time from the iPad's system bundle (CalculatorModule.bundle's "AppIcon", the
// calculator keypad Apple's tile shows on 15-18; nothing of Apple's is shipped), so both Calculator tiles look the same; a template image
// Control Center tints as its own glyphs in light and dark. Without that bundle: the SF symbol plus.forwardslash.minus. Settings > Control
// Center shows our Calculator's own app icon (SettingsIcon, the Mac look of calculatorapp/Resources).
// Offered only while our parts load and our Calculator is registered (common/CCModuleList.h: the bundle's folder is not in Control Center's
// repository otherwise -- the tweak off, Safe Mode, iPadOS 18, the crash guard's step 1b).
#import <UIKit/UIKit.h>
// (a release-build feature marker, as RAM & CPU's: tools/verify-release-features.sh finds "msbd-feature:<name>" in the built bundle)
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)

// (ControlCenterUIKit's class, as 15.6.1 and 16.7.7 have it; this bundle links the framework, Control Center has it loaded)
@interface CCUIAppLauncherModule : NSObject
- (UIImage *)iconGlyph;
@end

@interface MSBDCalculatorModule : CCUIAppLauncherModule
@end
@implementation MSBDCalculatorModule
// Apple's Calculator control's glyph from the system bundle (read once; nil when the bundle or its image is missing).
static UIImage *MSBDCalcAppleGlyph(void) {
    static UIImage *glyph;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSBundle *apple = [NSBundle bundleWithPath:@"/System/Library/ControlCenter/Bundles/CalculatorModule.bundle"];
        UIImage *img = apple ? [UIImage imageNamed:@"AppIcon" inBundle:apple withConfiguration:nil] : nil;
        glyph = [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    });
    return glyph;
}

- (UIImage *)iconGlyph {
    DM_FEATURE_MARK("calc-cc-control");
    UIImage *glyph = MSBDCalcAppleGlyph();
    if (glyph) return glyph;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightMedium];
    glyph = [[UIImage systemImageNamed:@"plus.forwardslash.minus" withConfiguration:cfg] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    return glyph ?: [super iconGlyph];
}
@end
