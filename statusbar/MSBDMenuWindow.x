// MSBDMenuWindow.x -- the menu bar module (M04), one of its unit files: the drop-down menus' window and rows, Esc, keys with the app, About, hover
// switching between titles. Moved out of MSBDMenuBar.x unchanged in 1.8.9.8 (behaviour as in 1.8.9.7); what the module's files share is in
// MSBDMenuBarInternal.h.
#define MSBD_MENU_BAR_TU 1
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#import <NetworkExtension/NetworkExtension.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <ptrauth.h>
#include <pthread.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <unistd.h>
#include <stdatomic.h>
#include <os/lock.h>
#include <sys/time.h>
#include <sys/sysctl.h>
#include <sys/utsname.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach-o/dyld.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#define MSBD_MEM_MODEL_NO_IMPL 1
#import "MSBDCoreInternal.h"
#import "MSBDCrashReporter.h"
#define MSBD_CORE_MONOLITH_TU 1
#import "MSBDNativeWindowFinder.h"
#undef MSBD_CORE_MONOLITH_TU
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDSystemMenus.h"
#define MSBD_DMWIFIHEADERROW_DECLARED 1
#define MSBD_DMROWSHOST_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDSystemUtilities.h"
#import "MSBDMacSwitcher.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDDebugTriggers.h"
#import "MSBDInputRouter.h"
#import "MSBDPublishedExports.h"
#include "BarUnlock.h"
#include "OverlayClose.h"
#include "TouchReplay.h"
#include "StartupAssertion.h"
#include "TitleBarRule.h"
#include "WindowMinSize.h"
#include "SMWindowKey.h"
#include "../common/CrossPartAPI.h"
#include "../common/Composing.h"   // (an input method's own keys)
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#include "../common/VersionGate.h"
#include "../common/WelcomeRule.h"
#include "../common/CrashGuard.h"
#include "../common/CrashStep.h"
#include "../common/EngineBuilds.h"
#include "../common/MacPointerActive.h"
#include "../common/MacPointerStatus.h"
#include "../common/MacResizeCursor.h"
#include "../common/PointerAnim.h"
#include "../common/StageManagerAvailable.h"
#include "../common/SettingsRoot.h"
#include "../common/AlertQueue.h"
#include "../common/CCController.h"
#include "../common/Hypervisor.h"
#include "../common/ReduceMotion.h"
#include "../common/MenuFeel.h"   // (a menu opens at once, a picked row blinks -- plain C, tools/test-menufeel.sh; one menu to the next: tools/test-menuswitch.sh)
#include "../common/ShotMode.h"
#include "../common/OtherTweaks.h"
#include "../common/UpdateCheck.h"
#include "../common/VPNRespring.h"
#include "../common/GuidedAccess.h"
#include "../common/AXText.h"
#include "../common/FocusLock.h"
#include "../common/MenuKeys.h"
#include "../common/BarBackground.h"
#include "../common/DesktopCheck.h"
#include "../common/Relaunch.h"
#include "../common/SSHSwitch.h"
#include "../common/BatteryInside.h"
#include "../common/BatteryMenu.h"
#include "../common/SleepGuard.h"
#include "../common/FinderFolders.h"
#include "../common/HomeFolderRule.h"
#include "../common/BatteryHealthLink.h"
#include "../common/ScrollTurn.h"
#include "../common/NativeTurn.h"
#include "../common/SmoothDrag.h"
#include "../common/DisplayPrefs.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/BarEnds.h"
#include "../common/DotsNotch.h"
#include "../common/MacCardLook.h"
#include "../common/AppMenuRules.h"
#include "../common/PixelGrid.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/WindowSize.h"
#include "../common/AppWindowSize.h"
#include "../common/WindowOrder.h"
#include "../common/DockSide.h"
#include "../common/DockAutoHide.h"
#include "../common/TapRule.h"
#include "../common/EditMenuRule.h"
#include "../common/EditMenuRoom.h"
#include "../common/MenuStrip.h"
#include "../common/BarAutoHide.h"
#include "../common/MenuArrow.h"
#include "../common/BarReveal.h"
#include "../common/Diag.h"
#pragma clang diagnostic pop
#import "MSBDMenuBarCore.h"
#import "MSBDMenuBar.h"
#import "MSBDMenuBarInternal.h"
// ---- Intra-module forward declarations ----
static long DMLandscapeSide(void);
static void DMCloseOverlaysForScreenOff(void);
static UIUserInterfaceStyle DMSystemInterfaceStyle(void);
static void DMSwitcherEnvCloseMenus(long long mode);
static BOOL DMFocusLock18OK(void);
static BOOL DMOverlayEscape(UIWindow *inWindow);
static void DMCreateMenuWindow(void);
static void DMRemoveOverlayNow(void);
// ===== drop-down UI (drawn by us, inside the status bar window) =============
// The native UIMenu is presented in a UIKit-owned window that doesn't follow
// SpringBoard's orientation handling: nothing appeared on the Home Screen and it
// was rotated inside apps. UIStatusBarWindow is always correctly oriented, so the
// menu and confirmation dialogs live in it instead.

static const CGFloat kSepH    = 11.0;
static const CGFloat kPanelW  = 230.0;
#ifndef MSBD_DMAXBUTTON_DECLARED
static const CGFloat kPanelPad = 6.0;
#endif
// (Menu Bar Size, 1.7.3: at Medium and Large the menus are for fingers too -- rows 30 / 33 / 36 pt and text 14 / 15 / 16 pt, MenuBarSize.h:
//  DMMenuRowH and DMMenuTextPt, near the top; a separator with the rows, the panel's width with the text. The values above are Small's, as before.)
static CGFloat DMMenuSepH(void) { return MSBDMenuRowScaled(DMMenuSize(), kSepH); }
static CGFloat DMMenuPanelW(void) { return MSBDMenuTextScaled(DMMenuSize(), kPanelW); }
static const CGFloat kSliderRowH = 46.0;   // taller than a plain DMRow: an app name label above a mute button + slider (see DMSliderRow)

MSBD_MENU_BAR_SHARED UIView *gOverlay = nil;   // non-nil while the menu or a dialog is showing
#include "OverlayClose.h"   // (when system UI coming up closes it: plain C, Mac test tools/test-overlayclose.sh)
static BOOL gOverlayOpenedOverSpotlight = NO;   // (Fit's side question: Spotlight was showing when it opened -- a pick there opened it -- until that Spotlight goes)
static BOOL gOverlayOpenedOverCover = NO;       // (... the Cover Sheet: a tap in Notification Center opened it, until that Cover Sheet goes)
MSBD_MENU_BAR_SHARED UIView *gPill = nil;      // highlight behind the logo while the menu is open
static __weak UIButton *gOverlayTitle = nil;   // the title (or status item) whose menu is open (DMAttachMenuHover, DMTitleTapWithMenuOpen)
static __weak UIView *gOverlayTitleMenu = nil;   // (1.8.9.9, 190-F6: the overlay that menu opened with; gOverlayTitle stays set after it closes)

// Assistive features (1.3.7, audit M-3). VoiceOver, Switch Control, Voice Control and Full Keyboard Access move through our UI by its accessibility elements, so each button of ours says
// what it is (label), what it shows now (value) and what it does (hint) -- the standard UIAccessibility properties only; nothing changes on the
// screen. A button whose words change while it stays on screen (the clock, Wi-Fi, VPN, SSH) is asked for them when they are read.
#ifndef MSBD_DMAXBUTTON_DECLARED
#endif
static BOOL DMOverlayEscape(UIWindow *inWindow);   // (with the menu window, below: the escape gesture closes the open menu or dialog)
// A button of ours used by an assistive feature (VoiceOver's double tap, Switch Control's select, Full Keyboard Access's Space, Voice Control's
// tap): its own action, as a tap runs it. Without this UIKit makes up a touch at the button's middle instead: on iPadOS 16.7.7 that touch reached
// the status bar's window at {0, 0} and ended at {nan, nan}, so no menu opened (iPad 2, logic test 6 Oct); Full Keyboard Access makes none at all.
static BOOL DMAXActivateControl(UIControl *c) {
    if (!c.enabled || c.hidden || !c.window) return NO;
    DMLog([NSString stringWithFormat:@"[button] %@ used by an assistive feature", c.accessibilityLabel ?: NSStringFromClass([c class])]);
    [c sendActionsForControlEvents:UIControlEventTouchUpInside];
    return YES;
}
@implementation DMAXButton
- (NSString *)accessibilityLabel { NSString *l = self.axLabel ? self.axLabel() : nil; return l.length ? l : [super accessibilityLabel]; }
- (NSString *)accessibilityValue { NSString *v = self.axValue ? self.axValue() : nil; return v.length ? v : [super accessibilityValue]; }
- (BOOL)accessibilityActivate { return DMAXActivateControl(self); }
- (BOOL)accessibilityPerformEscape { return DMOverlayEscape(nil); }   // (the focus on the bar while a menu is open: the escape gesture closes it)
@end
// An assistive feature that moves through the elements is running (VoiceOver, Switch Control, Full Keyboard Access): only then is focus moved.
static BOOL DMAXRunning(void) {
    if (UIAccessibilityIsVoiceOverRunning() || UIAccessibilityIsSwitchControlRunning()) return YES;
    static Boolean (*fka)(void) = NULL;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ void *h = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY); if (h) fka = (Boolean (*)(void))dlsym(h, "_AXSFullKeyboardAccessEnabled"); });
    return fka && fka();
}
// A new screen of ours came or went (a menu or dialog opened, or closed): the focus goes to `element`, or to the new screen's first element (nil).
static void DMAXScreenChanged(id element) { if (DMAXRunning()) UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, element); }
// An open menu is one group named after its title ("Edit menu"): VoiceOver says the name as it moves into it.
MSBD_MENU_BAR_SHARED void DMAXMenuPanel(UIView *panel, NSString *title) {
    if (!panel || !title.length) return;
    panel.accessibilityLabel = [title stringByAppendingString:@" menu"];
    panel.accessibilityContainerType = UIAccessibilityContainerTypeSemanticGroup;
}

#ifndef MSBD_DMROW_DECLARED
#endif

// A picked row blinks before its menu closes (common/MenuFeel.h): its look forced off, then on, by DMCloseThen; 0 = its own look.
@interface DMRow () { uint8_t _msbdBlink; }
- (void)msbd_setBlink:(uint8_t)look;
@end
// The menu whose picked row blinks (DMRowBlinkThenClose): it takes no touches any more, but it is still seen for 0.12 s, and what is under a menu that is
// seen is not reached. A quick second tap on a row went to the app behind it, one on another title opened that menu under the command to come, and a
// second finger picked a second command (693).
static __weak UIView *gDMBlinkFrom;
static BOOL DMMenuBlinking(void) { UIView *o = gDMBlinkFrom; return o && gOverlay == o; }
static DMRow *gDMRowFiring;   // (the row a finger or a click fires, while its handler runs: DMCloseThen reads it)

@implementation DMRow
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _handler = [handler copy];

    _highlightView = [UIView new];
    _highlightView.backgroundColor = [UIColor systemBlueColor];
    _highlightView.layer.cornerRadius = 5.0;
    _highlightView.hidden = YES;
    _highlightView.userInteractionEnabled = NO;
    [self addSubview:_highlightView];

    _label = [UILabel new];
    _label.text = title;
    _label.font = [UIFont systemFontOfSize:DMMenuTextPt()];   // (14 pt; Menu Bar Size: 15 / 16)
    _label.userInteractionEnabled = NO;
    [self addSubview:_label];

    if (handler) {
        [self addTarget:self action:@selector(fire:forEvent:) forControlEvents:UIControlEventTouchUpInside];
        [self addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:self action:@selector(hover:)]];
    }
    self.enabled = enabled;
    [self refresh];
    return self;
}
- (void)setEnabled:(BOOL)enabled {
    [super setEnabled:enabled];
    if (!enabled) self.hovering = NO;
    [self refresh];
}
- (void)setChecked:(BOOL)checked {
    _checked = checked;
    if (checked && !self.tickView) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:MSBDMenuTextScaled(DMMenuSize(), 10.0) weight:UIImageSymbolWeightSemibold];
        self.tickView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:cfg]];
        self.tickView.userInteractionEnabled = NO;
        [self addSubview:self.tickView];
    }
    self.tickView.hidden = !checked;
    [self setNeedsLayout];
    [self refresh];
}
- (void)setHint:(NSString *)hint {
    _hint = [hint copy];
    if (!self.hintLabel) {
        self.hintLabel = [UILabel new];
        self.hintLabel.font = [UIFont systemFontOfSize:MSBDMenuTextScaled(DMMenuSize(), 13.0)];
        self.hintLabel.textAlignment = NSTextAlignmentRight;
        self.hintLabel.userInteractionEnabled = NO;
        [self addSubview:self.hintLabel];
    }
    self.hintLabel.text = hint;
    [self setNeedsLayout];
    [self refresh];
}
- (void)fire:(id)sender forEvent:(UIEvent *)event {
    if (!self.enabled) return;
    UITouch *t = [event.allTouches anyObject];
    // touch type: 0 = finger, 3 = trackpad/mouse click, 2 = Pencil
    DMLog([NSString stringWithFormat:@"[row] tapped \"%@\" (touch type %ld)", self.label.text, (long)t.type]);
    if (!self.handler || DMMenuBlinking()) return;   // (a second finger's row while the first one's blinks: one command was picked)
    gDMRowFiring = event ? self : nil;   // (a touch or a click; an assistive feature's or the keyboard's use has no event: no blink)
    self.handler();
    gDMRowFiring = nil;
}
- (void)hover:(UIHoverGestureRecognizer *)g {
    if (!self.enabled) { if (self.hovering) { self.hovering = NO; [self refresh]; } return; }
    self.hovering = (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged);
    [self refresh];
}
- (void)setHighlighted:(BOOL)highlighted { [super setHighlighted:highlighted]; [self refresh]; }
- (void)refresh {
    BOOL lit = MSBDRowLit(self.enabled, self.hovering, self.highlighted, _msbdBlink);
    self.highlightView.hidden = !lit;
    self.label.textColor = !self.enabled ? [UIColor tertiaryLabelColor]
                         : (lit ? [UIColor whiteColor] : [UIColor labelColor]);
    self.hintLabel.textColor = !self.enabled ? [UIColor tertiaryLabelColor]
                             : (lit ? [UIColor colorWithWhite:1.0 alpha:0.8] : [UIColor secondaryLabelColor]);
    if (self.getBadge) {
        self.hintLabel.font = [UIFont systemFontOfSize:MSBDMenuTextScaled(DMMenuSize(), 11.0) weight:UIFontWeightBold];
        self.hintLabel.textAlignment = NSTextAlignmentCenter;
        self.hintLabel.textColor = lit ? [UIColor whiteColor] : [UIColor systemBlueColor];
        self.hintLabel.backgroundColor = lit ? [UIColor colorWithWhite:1.0 alpha:0.22] : [UIColor tertiarySystemFillColor];
        self.hintLabel.layer.cornerRadius = MSBDMenuTextScaled(DMMenuSize(), 18.0) / 2.0; self.hintLabel.clipsToBounds = YES;
    }
    self.tickView.tintColor = lit ? [UIColor whiteColor] : [UIColor labelColor];
}
- (void)msbd_setBlink:(uint8_t)look { _msbdBlink = look; [self refresh]; }
// Assistive features (1.3.7, audit M-3): a row is one element -- its title, its shortcut in words as the value ("Command O", like a Mac's menu read
// aloud), a button that can be used (dimmed when greyed out), plain text when it only shows something (no action), selected when it has the tick.
// Using it runs the row's own action, as a tap does.
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityLabel { return self.label.text; }
- (NSString *)accessibilityValue { return self.getBadge ? @"Get" : MSBDAXShortcutSpoken(self.hint); }   // (a GET capsule by its kind, not its word)
- (UIAccessibilityTraits)accessibilityTraits {
    DM_FEATURE_MARK("ax-menu-rows");
    UIAccessibilityTraits t = self.handler ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    if (self.handler && !self.enabled) t |= UIAccessibilityTraitNotEnabled;
    if (self.checked) t |= UIAccessibilityTraitSelected;
    return t;
}
- (BOOL)accessibilityPerformEscape { return DMOverlayEscape(nil); }
- (BOOL)accessibilityActivate {
    if (!self.enabled || !self.handler) return NO;
    DMLog(@"[row] used by an assistive feature");
    [self sendActionsForControlEvents:UIControlEventTouchUpInside];   // (the row's own action, as a tap -- subclasses' -fire:forEvent: included)
    return YES;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.highlightView.frame = CGRectInset(self.bounds, 5.0, 0.0);
    CGFloat hintW = self.hint.length ? ceil([self.hintLabel sizeThatFits:CGSizeMake(200, 30)].width) + (self.getBadge ? 18.0 : 0.0) : 0.0;
    self.hintLabel.frame = CGRectMake(self.bounds.size.width - 16.0 - hintW, 0.0, hintW, self.bounds.size.height);
    if (self.getBadge) { CGFloat bh = MSBDMenuTextScaled(DMMenuSize(), 18.0); self.hintLabel.frame = CGRectMake(self.bounds.size.width - 12.0 - hintW, (self.bounds.size.height - bh) / 2.0, hintW, bh); }
    self.label.frame = CGRectMake(16.0, 0.0, self.bounds.size.width - 32.0 - (hintW > 0 ? hintW + 8.0 : 0.0), self.bounds.size.height);
    if (self.tickView) { CGFloat tw = MSBDMenuTextScaled(DMMenuSize(), 10.0), th = MSBDMenuTextScaled(DMMenuSize(), 11.0); self.tickView.frame = CGRectMake(3.0, (self.bounds.size.height - th) / 2.0, tw, th); }
}
@end

// A menu row the toolkit did not have yet: an app's display name above a mute button and a volume slider, for the Audio menu's per-app
// rows. Not a DMRow (a DMRow is a single tap target for its whole width; this row's two live controls handle their own touches), but drawn
// with the same left/right margins so it reads as part of the same menu. -bundleID is set by the caller and never touched here; the slider's
// own live drag/commit goes back out through -onChange, which is where Mac Status Bar writes the multiplier and posts MixAudio's notification.
#ifndef MSBD_DMAXBUTTON_DECLARED
@interface DMSliderRow : UIView
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) UIButton *muteButton;
@property (nonatomic, assign) CGFloat preMuteValue;   // the slider position to restore when un-muting, like macOS remembering where a volume slider was
@property (nonatomic, copy) void (^onChange)(float value, BOOL commit);   // commit = NO while dragging (throttled by the caller), YES once settled
// Audio Mixing off: this app is silenced so another one can be heard (its own slider value is kept). The row shows it muted and dimmed; its
// speaker button makes it the one that is heard instead (onMakeSource).
@property (nonatomic, assign) BOOL sourceMuted;
@property (nonatomic, copy) void (^onMakeSource)(void);
// Audio audit F13: an app whose level we can't change (MixAudio isn't running in it, its audio is web audio, it's in a call) keeps its row, but the
// slider and the speaker button are disabled (the stock disabled look) and a short hint follows the name. nil = controllable. Refreshed while the
// menu is open, so a row comes alive by itself when the app becomes controllable.
@property (nonatomic, copy) NSString *blockedHint;
@property (nonatomic, copy) NSString *baseTitle;
- (instancetype)initWithBundleID:(NSString *)bundleID title:(NSString *)title volume:(float)volume;
@end
#endif

@implementation DMSliderRow
- (instancetype)initWithBundleID:(NSString *)bundleID title:(NSString *)title volume:(float)volume {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _bundleID = [bundleID copy];
    _baseTitle = [title copy];
    _preMuteValue = volume > 0.001 ? volume : 1.0;

    _nameLabel = [UILabel new];
    _nameLabel.text = title;
    _nameLabel.font = [UIFont systemFontOfSize:12.0];
    _nameLabel.textColor = [UIColor secondaryLabelColor];
    _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:_nameLabel];

    _muteButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _muteButton.tintColor = [UIColor labelColor];
    [_muteButton addTarget:self action:@selector(muteTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_muteButton];

    _slider = [UISlider new];
    _slider.minimumValue = 0.0;
    _slider.maximumValue = 1.0;
    _slider.value = volume;
    // BUG FOUND LIVE (2026-09-23, real report: "Enter Value" text-entry alert appearing over the whole screen while using this slider,
    // never seen elsewhere in stock iOS): a native UISlider always carries the UIAccessibilityTraitAdjustable trait built into its own
    // class (not something we set, and not overridable via the public accessibilityTraits property), which iPadOS's pointer/trackpad
    // support surfaces as a system "Enter Value" action on secondary click/long-press -- confirmed this device has NO VoiceOver/Full
    // Keyboard Access/Switch Control features actually enabled (checked com.apple.Accessibility.plist directly), so this is coming purely
    // from the pointer-interaction side, not an assistive-technology setting. Turning the slider itself off as an accessibility element
    // removes it from that pointer-menu path entirely (this is a personal single-user utility, not something needing VoiceOver support).
    // 1.3.7 (audit M-3): with VoiceOver, Switch Control or Full Keyboard Access running the slider IS an element (adjustable, "<app> Volume"):
    // those users set the level with it, and the pointer's "Enter Value" is a fair extra then. Without them it stays out, as above. (The row is
    // made each time the Audio menu opens, so the answer is fresh.)
    _slider.isAccessibilityElement = DMAXRunning();
    _slider.accessibilityLabel = [NSString stringWithFormat:@"%@ Volume", title ?: @"App"];
    [_slider addTarget:self action:@selector(sliderChanged) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sliderCommitted) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self addSubview:_slider];

    [self refreshMuteIcon];
    return self;
}
- (void)setSourceMuted:(BOOL)sourceMuted {
    _sourceMuted = sourceMuted;
    self.slider.enabled = !sourceMuted && !self.blockedHint;
    self.slider.alpha = sourceMuted ? 0.4 : 1.0;
    [self refreshMuteIcon];
}
- (void)setBlockedHint:(NSString *)hint {
    if (hint == _blockedHint || [hint isEqualToString:_blockedHint]) return;
    _blockedHint = [hint copy];
    self.slider.enabled = !hint && !self.sourceMuted;
    self.muteButton.enabled = !hint;
    self.nameLabel.text = hint ? [NSString stringWithFormat:@"%@ \u00B7 %@", self.baseTitle ?: @"", hint] : self.baseTitle;
}
- (void)refreshMuteIcon {
    BOOL muted = self.slider.value <= 0.001 || self.sourceMuted;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIImageSymbolWeightRegular];
    [self.muteButton setImage:[UIImage systemImageNamed:muted ? @"speaker.slash.fill" : @"speaker.wave.2.fill" withConfiguration:cfg] forState:UIControlStateNormal];
    NSString *verb = muted ? @"Unmute" : @"Mute";   // (with the app's name: every row of the Audio menu has such a button)
    self.muteButton.accessibilityLabel = self.baseTitle.length ? [NSString stringWithFormat:@"%@ %@", verb, self.baseTitle] : verb;
}
- (void)muteTapped {
    if (self.sourceMuted) { if (self.onMakeSource) self.onMakeSource(); self.sourceMuted = NO; return; }
    BOOL muted = self.slider.value <= 0.001;
    float newValue;
    if (muted) { newValue = self.preMuteValue > 0.001 ? self.preMuteValue : 1.0; }
    else { self.preMuteValue = self.slider.value; newValue = 0.0; }
    [self.slider setValue:newValue animated:YES];
    [self refreshMuteIcon];
    if (self.onChange) self.onChange(newValue, YES);
}
- (void)sliderChanged {
    if (self.slider.value > 0.001) self.preMuteValue = self.slider.value;
    [self refreshMuteIcon];
    if (self.onChange) self.onChange(self.slider.value, NO);
}
- (void)sliderCommitted {
    if (self.onChange) self.onChange(self.slider.value, YES);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    self.nameLabel.frame = CGRectMake(16.0, 3.0, w - 32.0, 15.0);
    self.muteButton.frame = CGRectMake(12.0, 22.0, 24.0, 22.0);
    self.slider.frame = CGRectMake(42.0, 21.0, w - 42.0 - 16.0, 24.0);
}
@end

// The status bar you see inside an app is a separate copy that lives inside the app
// switcher's rotated content, so adding things at the window root puts them 90 degrees
// off. The view above UIStatusBar_Modern is a full-screen container already oriented
// the way the screen is (for the main status bar window it is the window itself).

// ---- the menu window ----
// Menus used to open inside the window that hosts the status bar: on the Home Screen that is the level-999 status bar window, in an app it
// is an app-level window under MilkyWay's windows, and taps elsewhere on screen never reached the menu's catch-all view there (only the
// Home Screen closed the menu on any tap). Menus now get their own full-screen SpringBoard window, above the app and above MilkyWay's
// windows (level 1040; MilkyWay's are 1033, the Cover Sheet is 1050), hidden except while a menu or dialog is open. It is created a few
// seconds after launch, behind a crash-loop guard, from the same kind of window SpringBoard uses for its own overlays.
#ifndef MSBD_DMAXBUTTON_DECLARED
#endif
MSBD_MENU_BAR_SHARED UIWindow *gMenuWindow = nil;
static UIView *gMenuRotator = nil;   // iPadOS 16: the container menus are built in when the menu window is not turned with the screen (see DMMenuHost)
static long gMenuRotatorBuiltForOrientation = 0;   // the orientation DMMenuHost() last hosted a menu for, turned window or not; 0 when none (see DMCloseMenuIfOrientationStale)
static CGSize gMenuBuiltForScreen = {0, 0};         // the screen size at that same moment
// A trackpad's or mouse's scroll into the menu window, and into the native windows' layer, while their container is turned with the screen (16 and
// later): the orientation UIKit turns its delta by, set where each container is turned, 0 while it is not (common/ScrollTurn.h, DMScrollDeltaToFixed).
// Read from any thread.
static _Atomic int gDMMenuScrollTurn = 0;   // (the pinned windows' layer lies by itself: GitHub #22)
// The escape gesture of assistive features (VoiceOver's two-finger scrub, Full Keyboard Access's Escape, Switch Control's): the open menu or dialog
// closes as a tap outside or Esc closes it -- a dialog's own answer to Esc when it has one (kOverlayEscapeKey). Asked of the focused element and then
// of everything above it, so the menu windows (here) and the rows (DMRow) both answer. NO when nothing of ours is open there. (1.3.7, audit M-3)
static const void *kOverlayEscapeKey = &kOverlayEscapeKey;
static BOOL DMOverlayEscape(UIWindow *inWindow) {
    UIView *o = gOverlay;
    if (!o || (inWindow && o.window != inWindow)) return NO;
    dispatch_block_t esc = objc_getAssociatedObject(o, kOverlayEscapeKey);
    DMLog([NSString stringWithFormat:@"[overlay] escape from an assistive feature (%@)", esc ? @"the dialog's own answer" : @"closed"]);
    if (esc) esc(); else DMCloseOverlay();
    return YES;
}
static BOOL DMMenuWindowAXEscape(id self, SEL _cmd) { return DMOverlayEscape((UIWindow *)self); }
// The catch-all of a menu, panel or dialog (DMMakeOverlayFor; its touches: below, with DMMakeOverlayFor).
@interface DMOverlayControl : UIControl
@property (nonatomic, weak) UITouch *switchTouch;
@end
static UIView *DMMenuWindowHitTest(id self, SEL _cmd, CGPoint point, UIEvent *event) {
    UIWindow *w = (UIWindow *)self;
    NSMutableArray<UIView *> *candidates = [NSMutableArray array];
    for (UIView *v in w.subviews) { if (v == gMenuRotator) [candidates addObjectsFromArray:v.subviews]; else [candidates addObject:v]; }
    for (UIView *v in [candidates reverseObjectEnumerator]) {   // only our own overlay takes touches; anything else passes through
        if (v == gDMBlinkFrom && !v.hidden && DMMenuBlinking()) return w;   // (nothing acts, and nothing under it either)
        if (v.hidden || v.alpha < 0.01 || !v.userInteractionEnabled) continue;
        // (1.8.9.8, 167: DMMakeOverlayFor's catch-all is a DMOverlayControl; while this asked for a plain UIControl only, every touch and the
        //  pointer passed through a menu, panel or dialog to what is below it: no hover switching, rows and taps outside reached the app)
        if (![v isMemberOfClass:[DMOverlayControl class]] && ![NSStringFromClass([v class]) isEqualToString:@"UIControl"]) continue;
        UIView *hit = [v hitTest:[w convertPoint:point toView:v] withEvent:event];
        if (hit) return hit;
    }
    return nil;
}
// `-[UIApplication statusBarOrientation]` is SpringBoard's own idea of the interface orientation, and it follows whichever scene is frontmost. On
// iPadOS 16 a windowed app's scene is always pinned to orientation 1 (see DMWantedSceneOrientation), so with a window in front it keeps reading
// "portrait" even while the real screen is landscape -- DMFixKeyboardOrientation hit exactly this for the keyboard pill and already works around it
// the same way done here: the screen's own shape (from UIScreen, which does track the real rotation) decides landscape vs portrait, and only which
// landscape (left or right) needs the device's raw orientation to tell apart. Without this, DMMenuHost below could pick the wrong turn (or none) for
// its rotated container depending on whether a window happened to be frontmost when a menu was opened -- menus fine in one orientation, hidden or
// sideways in the other, "fixing itself" whenever the frontmost scene's own orientation happened to catch up. Read-only: two public getters.
//
// LIVE-CONFIRMED ROOT CAUSE (2026-09-23) of the menu sometimes opening at a wrong/"random" spot, or not visibly at all, on repeated opens even with
// no menu-code change in between: the UIDevice fallback below used to read `[UIDevice currentDevice].orientation == UIDeviceOrientationLandscapeRight
// ? 3 : 4` -- i.e. it treated EVERY non-LandscapeRight reading as LandscapeLeft. But UIDeviceOrientation also reports FaceUp/FaceDown/Unknown whenever
// the accelerometer can't tell left from right, which is exactly what happens whenever the iPad is close to flat -- the normal way to use this tweak's
// own windowed multitasking with an attached hardware keyboard, sitting low on a desk or in a low-angle stand. Every one of those ambiguous readings
// silently forced orientation 4, independent of which landscape direction the screen was actually, visibly showing, so a menu opened while the device
// was lying flat could rotate the wrong way (appearing off in an unrelated spot, or effectively off-screen) even though nothing about the physical
// screen orientation had changed -- and it would look "fixed" again as soon as a later attempt happened to catch the accelerometer at a confident
// tilt. The real fix is not a guess but memory: keep the last direction that WAS read with confidence (a real LandscapeLeft/LandscapeRight reading, or
// a real landscape `statusBarOrientation`) and keep using it while the live reading is ambiguous, instead of defaulting blind.
static long gLastConfidentLandscapeOrientation = 3;   // 3 or 4; see the comment above
// Which landscape the SCREEN is in (3 / 4), or 0 when nothing says so with confidence. Keyboard Phase fix (iPad 2, iOS 16, 2026-09-24): the old
// fallback read the device's orientation the wrong way round -- UIDeviceOrientationLandscapeLeft (3) IS UIInterfaceOrientationLandscapeRight (3), the
// numbers are equal (UIApplication.h) -- and with the rotation lock on, the device can lie in the other landscape than the screen anyway. After a
// respring in landscape (statusBarOrientation still reads 1 then) this turned the window layer upside down (DMAerial5CheckWindowTurn "fixed" Aerial's
// right turn into the wrong one). SpringBoard's activeInterfaceOrientation is the screen's real one (verified: 3 while the fallback said 4), so it
// comes first; the device's reading, now mapped 1:1, only when that gives no landscape.
static long DMActiveInterfaceOrientation(void) {   // (SpringBoard's word for the screen, 1 to 4; 0: it has none)
    id app = [UIApplication sharedApplication];
    SEL aio = NSSelectorFromString(@"activeInterfaceOrientation");
    return [app respondsToSelector:aio] ? ((long (*)(id, SEL))objc_msgSend)(app, aio) : 0;
}
static long DMLandscapeSide(void) {
    long a = DMActiveInterfaceOrientation();
    if (a == 3 || a == 4) return a;
    UIDeviceOrientation d = [UIDevice currentDevice].orientation;
    if (d == UIDeviceOrientationLandscapeLeft) return 3;    // (= UIInterfaceOrientationLandscapeRight)
    if (d == UIDeviceOrientationLandscapeRight) return 4;   // (= UIInterfaceOrientationLandscapeLeft)
    return 0;
}
MSBD_MENU_BAR_SHARED long DMRealInterfaceOrientation(void) {
    long o = ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], NSSelectorFromString(@"statusBarOrientation"));
    CGSize screen = [UIScreen mainScreen].bounds.size;
    BOOL landscapeScreen = screen.width > screen.height;
    if (landscapeScreen && o != 3 && o != 4) {
        long l = DMLandscapeSide();
        if (l == 3 || l == 4) o = gLastConfidentLandscapeOrientation = l;
        else o = gLastConfidentLandscapeOrientation;   // FaceUp/FaceDown/Unknown/etc: no left/right info -- keep the last confirmed direction, don't guess
    } else if (!landscapeScreen) {
        // (upside down, 2: with a window in front statusBarOrientation reads its scene's 1 there too, so the pointer's arrow, the edge that shows the hidden bar
        //  and an open menu stood on their heads, 678)
        long a = DMActiveInterfaceOrientation();
        if (a == 1 || a == 2) o = a; else if (o != 1 && o != 2) o = 1;
    } else if (o == 3 || o == 4) {
        gLastConfidentLandscapeOrientation = o;   // statusBarOrientation itself gave a confident landscape reading -- remember it too
    }
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        static long lastLogged = -999;
        if (o != lastLogged) {
            lastLogged = o;
            DMLog([NSString stringWithFormat:@"[orientation] resolved %ld (statusBarOrientation raw, device raw %ld, screen %@)", o, (long)[UIDevice currentDevice].orientation, NSStringFromCGSize(screen)]);
        }
    }
    return o;
}
// The width a menu in our menu window must stay inside (layering audit F3: the right-edge clamp was iPadOS 16 only, and on the M1 the SSH/VPN
// menus ran off the screen). iPadOS 16: the host's own width (the rotator has the screen's shape). iPadOS 15: the screen's, because the window
// may still have its old portrait bounds while hidden (it turns itself once shown), see DMMenuHost.
static CGFloat DMMenuHostWidth(UIView *host) {
    if (DMIsExtMenuHost(host)) return host.bounds.size.width;   // (an external display's menu window: that display's width)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) return [UIScreen mainScreen].bounds.size.width;
    return host.bounds.size.width;
}
// Its height, by the same way round: while the menu window of iPadOS 15 is hidden it keeps the size of before a turn, and the first menu, card or About
// opened after one ran off the screen, its last rows out of reach (649).
static CGFloat DMMenuHostHeight(UIView *host) {
    if (host == gMenuWindow && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) return [UIScreen mainScreen].bounds.size.height;
    return host.bounds.size.height;
}
static BOOL DMIsMenuWindowHost(UIView *host) { return host == gMenuRotator || host == gMenuWindow || DMIsExtMenuHost(host); }   // (our menu windows: a menu is kept on the screen)
// Where a menu of width w hangs under its title (`anchor`, in the host's coordinates): its left edge 4 pt in from the title's, kept 6 pt inside the
// screen. In a right-to-left language (the bar mirrored, DMBarRTL) a Mac's menus hang from their title's right edge instead: the right edges line up.
MSBD_MENU_BAR_SHARED CGFloat DMMenuOriginX(UIView *fg, UIView *host, CGRect anchor, CGFloat w) {
    BOOL clamp = DMIsMenuWindowHost(host);
    if (DMBarRTL(fg)) {
        CGFloat hostW = clamp ? DMMenuHostWidth(host) : host.bounds.size.width;
        return MAX(6.0, MIN(CGRectGetMaxX(anchor) - 4.0 - w, hostW - w - 6.0));
    }
    CGFloat x = MAX(6.0, anchor.origin.x + 4.0);
    if (clamp) x = MAX(6.0, MIN(x, DMMenuHostWidth(host) - w - 6.0));   // (a title near the right end: the menu stays on the screen, like macOS)
    return x;
}
// The view menus are built in. On iPadOS 15 the menu window turns with the screen (its bounds become 1194 x 834 in landscape) and is used as it is.
// On iPadOS 16 it stays portrait-sized while the scene is turned: its content is shown turned, and positions converted from the screen come out in
// its portrait space, but a menu built in it would be sideways and mostly off the screen. So there menus are built inside a container that has the
// screen's shape and is turned back, which makes its own coordinates the screen's again.
static void DMCreateMenuWindow(void);
static UIView *DMMenuHost(void) {
    // (layering audit F10: menus opened in the first 6 s after a respring, before the scheduled creation, took the old host and could open far
    // from their title on the iPad 2; the window is now made on the first menu instead. The crash-loop guard in DMCreateMenuWindow still applies.)
    if (!gMenuWindow && !DMCtorSkip("menuwin")) DMCreateMenuWindow();
    if (!gMenuWindow) return nil;
    // iPadOS 15: the window turns itself, and while it is hidden its bounds are still the old (portrait) ones, which must not be mistaken for a mismatch.
    // The screen size is still recorded (layering audit F3): a turn to the other shape closes the open menu (DMCloseMenuIfOrientationStale), like on 16.
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) {
        gMenuBuiltForScreen = [UIScreen mainScreen].bounds.size;
        gMenuRotatorBuiltForOrientation = DMRealInterfaceOrientation();
        return gMenuWindow;
    }
    CGSize screen = [UIScreen mainScreen].bounds.size, win = gMenuWindow.bounds.size;
    BOOL turned = fabs(win.width - screen.width) > 1.0 && fabs(win.width - screen.height) < 1.0 && fabs(win.height - screen.width) < 1.0;
    long orientation = DMRealInterfaceOrientation();
    CGFloat angle = (orientation == 3 || orientation == 4) ? M_PI_2 : M_PI;   // fallback: the old guess (see below)
    {   // How this window's own space really lies on the screen (UIKit knows it). Upside down the window has the screen's shape but is turned 180 deg,
        // which the size test above cannot see: the menu was drawn upside down out of view (verified 2026-09-24, iPad 2, orientation 2).
        id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
        CGPoint o = [gMenuWindow convertPoint:CGPointZero toCoordinateSpace:scr], x = [gMenuWindow convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
        CGFloat dx = x.x - o.x, dy = x.y - o.y;
        if (hypot(dx, dy) > 50.0) { angle = -round(atan2(dy, dx) / M_PI_2) * M_PI_2; turned = fabs(angle) > 0.01; }
    }
    gMenuRotatorBuiltForOrientation = orientation;
    gMenuBuiltForScreen = screen;
    if (!turned) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[menuhost] screen %@ win %@ orientation %ld: window not turned, used as it is", NSStringFromCGSize(screen), NSStringFromCGSize(win), orientation]);
        if (gMenuRotator && !gMenuRotator.subviews.count) [gMenuRotator removeFromSuperview];
        atomic_store(&gDMMenuScrollTurn, 0);   // (the window's own orientation is the menus': a scroll is UIKit's as it is)
        return gMenuWindow;
    }
    if (!gMenuRotator) { gMenuRotator = [UIView new]; gMenuRotator.backgroundColor = [UIColor clearColor]; }
    if (gMenuRotator.superview != gMenuWindow) [gMenuWindow addSubview:gMenuRotator];
    gMenuRotator.transform = CGAffineTransformIdentity;
    gMenuRotator.bounds = CGRectMake(0, 0, screen.width, screen.height);
    // The pivot for the rotation is the window's own true centre, (win.width/2, win.height/2) -- NOT (win.height/2, win.height/2) as an earlier pass
    // here used. That version came from an empirical screenshot check that only confirmed the rotated content was upright and roughly on screen, not
    // that it was pixel-exact: using win.height for BOTH x and y put the pivot's x off by (win.height - win.width) / 2 = (1024 - 768) / 2 = 128pt on
    // this device, verified live via the [menuhost] log below (rotator frame came out {128, 0, 768, 1024} against a 768x1024 window -- 128pt of the
    // rotator, and everything drawn near its edge, was pushed outside the window's own bounds on one side and clipped, which is exactly the top few
    // menu rows the owner reported clipping). The window's bounds ARE reliable for this (unlike its `frame`, per the note above this function): once
    // "turned" is true, win.width/win.height are the two screen dimensions swapped (win.height == screen.width, win.width == screen.height -- that
    // is what "turned" means), so the window's own true centre is exactly where the rotated screen-shaped content needs to sit to end up flush with
    // the window's edges again after the 90-degree turn. Confirmed by the math: with a true centre pivot the rotator's frame comes out {0, 0,
    // win.width, win.height} -- exactly filling the window, on both landscape directions (the frame-size math is the same ±90 degrees either way).
    gMenuRotator.center = CGPointMake(win.width / 2.0, win.height / 2.0);
    // LIVE-CONFIRMED FIX (2026-09-23): this used to be `orientation == 3 ? -M_PI_2 : (orientation == 4 ? M_PI_2 : M_PI)` -- opposite signs for the two
    // landscape directions, on the (reasonable-looking, but wrong for this particular window role) assumption that the OS's own automatic turn of
    // gMenuWindow's content mirrors between them the way it would for an ordinary window. Directly tested both directions with a clean, ground-truth
    // method (force each orientation via SBOrientationLockManager, screenshot, and check whether the SYSTEM's own content -- icons/dock/status bar,
    // nothing this file draws -- needed any correction to look upright, then compare that to how our own menu came out in that same, unprocessed
    // frame): orientation 4 (+M_PI_2) was already correct. Orientation 3 was NOT -- system content was upright with zero correction needed, but our
    // Edit menu came out upside down and in the opposite corner in that same frame, a 180-degree discrepancy from swapping -M_PI_2 for +M_PI_2. This
    // is very likely what the owner actually saw and reported as "the iPad is stuck displaying upside down": not a system-level stuck rotation (confirmed
    // separately via SBOrientationLockManager's own state -- effectivelyLocked was NO, nothing was actually stuck), but our OWN menu rendering upside
    // down for this specific orientation, on a real device that had just rotated into it. Both directions now use the same +M_PI_2; re-verified live
    // after the change (see the coordinator report) with the same forced-orientation, screenshot-based method for both directions before trusting it.
    // The turn is measured, not assumed: UIKit knows how this portrait-sized window's space lies on the screen (verified 2026-09-24 on iPad 2 with
    // the screen really turned from code: window x-axis runs UP the screen in orientation 3, DOWN in 4, right-to-left in 2), and the rotator must
    // undo exactly that. The fixed +90 deg used before was right in 3 but drew menus upside down in the opposite corner in 4 (raw capture).
    gMenuRotator.transform = CGAffineTransformMakeRotation(angle);
    atomic_store(&gDMMenuScrollTurn, MSBDScrollTurnOrientation(angle));   // (a trackpad's scroll in the menus is turned as they are shown: DMScrollDeltaToFixed)
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[menuhost] screen %@ win %@ orientation %ld rotator frame %@", NSStringFromCGSize(screen), NSStringFromCGSize(win), orientation, NSStringFromCGRect(gMenuRotator.frame)]);
    return gMenuRotator;
}
// `[view convertRect:rect toView:host]` is unreliable when host is gMenuRotator: gMenuWindow, its superview, is a SBMainScreenActiveInterfaceOrientationWindow
// that stays at its own native (portrait) frame/bounds on iPadOS 16 no matter how the screen is actually turned (see DMMenuHost above), so it does not tell
// UIKit's normal cross-window geometry math -- which trusts every window's frame to be its true place in one shared screen space -- where it really is; a
// button's position converted straight into it comes out wrong (off in the screen by roughly a half turn, verified live: a button near the screen's top
// left converted to something near the opposite corner). The rotator's own local space is deliberately built to equal the screen's (see DMMenuHost's
// comment on it), so going through the button's OWN window instead -- which does track the real rotation, confirmed via its frame matching the live screen
// size -- and using that rect as is amounts to the same thing without that unreliable hop.
//
// iPad 2 bug fix (2026-09-24, "menus float at a random place"): the shortcut above (the button's own window = the screen) only holds for a status bar
// copy whose window turns with the screen (UIStatusBarWindow: Home Screen, windows in front). With a FULL-SCREEN app in front, the copy that takes the
// tap lives in SBMainSwitcherWindow, which stays portrait-sized (768 x 1024) in landscape and turns its content inside: the Go title at screen
// {180, 0, 32, 20} came out as the native rect {748, 180, 20, 32}, so every menu opened ~570 pt right and ~190 pt down, next to the Home button
// (live capture, orientation 3). The title's place on the screen now comes from UIKit's screen coordinate space (which knows how each window lies on
// the screen -- DMMenuHost measures the menu window's turn the same way); the rotator's space IS the screen's, and the unturned menu window's too.
// iPadOS 15 keeps the old path (there the menu window turns itself and convertRect:toView: is right).
static CGRect DMTitleRectOnScreen(UIView *view, CGRect rect) {
    return [view convertRect:rect toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
}
MSBD_MENU_BAR_SHARED CGRect DMConvertToHost(UIView *view, CGRect rect, UIView *host) {
    if (DMIsExtMenuHost(host)) return [view convertRect:rect toView:host];   // (the TV's own menu window and status bar copy: one screen, never turned)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16 && gMenuWindow && (host == gMenuRotator || host == gMenuWindow)) {
        CGRect s = DMTitleRectOnScreen(view, rect);
        if (host == gMenuRotator) return s;   // (built to be the screen's own space)
        return [host convertRect:s fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    }
    if (host == gMenuRotator) return [view convertRect:rect toView:view.window];
    return [view convertRect:rect toView:host];
}
// One line per opened menu (debug flag only): where the title and the menu really are on the screen, which status bar copy and host were used, and
// every orientation reading -- the evidence line for menu placement. The menu must hang directly under its title: menu.x == title.x + 4 (or 6 at the
// left edge; in a right-to-left language menu.maxX == title.maxX - 4), menu.y == title.maxY + 2, fully on the screen.
static int gMenuCheckPass = 0, gMenuCheckFail = 0;   // counted by the menucheck trigger
MSBD_MENU_BAR_SHARED void DMLogMenuGeometry(NSString *what, UIView *fg, UIButton *btn, UIView *host, UIView *panel) {
    if (!DMTestFlag("/tmp/macstatusbar-debug") || !panel) return;
    if (DMIsExtMenuHost(host)) {   // (a menu on an external display: its own screen, not the iPad's)
        CGRect t = DMConvertToHost(fg, btn.frame, host), m = panel.frame;
        BOOL ok = CGRectContainsRect(CGRectInset(host.bounds, -0.5, -0.5), m) && fabs(m.origin.y - (CGRectGetMaxY(t) + 2.0)) < 1.5;
        DMLog([NSString stringWithFormat:@"[menugeo] %@ %@ on the external display: title %@ menu %@ window %@ scene screen %@", ok ? @"PASS" : @"FAIL", what,
               NSStringFromCGRect(t), NSStringFromCGRect(m), NSStringFromCGRect(host.bounds), NSStringFromCGRect(DMExternalScreenOf(host).bounds)]);
        if (ok) gMenuCheckPass++; else gMenuCheckFail++;
        return;
    }
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    CGRect title = DMTitleRectOnScreen(fg, btn.frame), menu = [panel convertRect:panel.bounds toCoordinateSpace:scr], scrB = [UIScreen mainScreen].bounds;
    CGRect oldAnchor = [fg convertRect:btn.frame toView:fg.window];
    id app = [UIApplication sharedApplication];
    SEL aio = NSSelectorFromString(@"activeInterfaceOrientation");
    long active = [app respondsToSelector:aio] ? ((long (*)(id, SEL))objc_msgSend)(app, aio) : -1;
    long sbo = ((long (*)(id, SEL))objc_msgSend)(app, NSSelectorFromString(@"statusBarOrientation"));
    CGFloat ex = MAX(6.0, MIN(MAX(6.0, title.origin.x + 4.0), scrB.size.width - menu.size.width - 6.0)), ey = CGRectGetMaxY(title) + 2.0;
    if (DMBarRTL(fg)) ex = MAX(6.0, MIN(CGRectGetMaxX(title) - 4.0 - menu.size.width, scrB.size.width - menu.size.width - 6.0));   // (right-to-left: the right edges line up, DMMenuOriginX)
    BOOL ok = fabs(menu.origin.x - ex) < 1.5 && fabs(menu.origin.y - ey) < 1.5 && CGRectContainsRect(CGRectInset(scrB, -0.5, -0.5), menu) && title.origin.y < 40.0;
    DMLog([NSString stringWithFormat:@"[menugeo] %@ %@: title %@ menu %@ expected origin {%.1f, %.1f} screen %@ | copy in %@ (frame %@ bounds %@) host %@ | orientation resolved %ld built %ld active %ld statusBar %ld device %ld | old anchor %@ | fg ty %.1f",
           ok ? @"PASS" : @"FAIL", what, NSStringFromCGRect(title), NSStringFromCGRect(menu), ex, ey, NSStringFromCGSize(scrB.size),
           NSStringFromClass([fg.window class]), NSStringFromCGRect(fg.window.frame), NSStringFromCGSize(fg.window.bounds.size),
           host == gMenuRotator ? @"rotator" : (host == gMenuWindow ? @"menu window" : NSStringFromClass([host class])),
           DMRealInterfaceOrientation(), gMenuRotatorBuiltForOrientation, active, sbo, (long)[UIDevice currentDevice].orientation,
           NSStringFromCGRect(oldAnchor), [fg convertRect:fg.bounds toCoordinateSpace:scr].origin.y]);
    if (ok) gMenuCheckPass++; else gMenuCheckFail++;
}
static void DMCreateMenuWindow(void) {
    if (gMenuWindow) return;
    static BOOL waiting = NO;   // (a creation already waits for the guard to age: the first menu opening meanwhile uses the old host)
    if (waiting) return;
    const char *guardPath = "/tmp/macstatusbar-menuwindow-guard";
    // The guard protects against a crash loop: it exists from the moment the window is made until 10 s later. If SpringBoard restarted in
    // between (a crash, or several quick resprings while testing) it is still there. It used to stay forever, which left menus without
    // their orientation-aware window (menus stuck in portrait, only an edge visible in landscape). Now it only counts while it is recent:
    // an old guard is stale and ignored, and a recent one delays the window until it has aged instead of giving up.
    struct stat st;
    if (stat(guardPath, &st) == 0) {
        double age = difftime(time(NULL), st.st_mtime);
        if (age < 45.0) {
            DMLog([NSString stringWithFormat:@"[menuwindow] the previous start ended %.0f s ago before it finished: waiting a little before making the menu window", age]);
            waiting = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((46.0 - age) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ waiting = NO; DMCreateMenuWindow(); });
            return;
        }
        unlink(guardPath);   // stale
    }
    FILE *g = fopen(guardPath, "w"); if (g) fclose(g);
    @try {
        Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
        SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
        if (!base || ![base instancesRespondToSelector:initRole]) { DMLog(@"[menuwindow] the window class or initializer is missing"); return; }
        Class sub = objc_getClass("MSBMenuWindow");
        if (!sub) {
            sub = objc_allocateClassPair(base, "MSBMenuWindow", 0);
            class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMMenuWindowHitTest, "@@:{CGPoint=dd}@");
            class_addMethod(sub, @selector(accessibilityPerformEscape), (IMP)DMMenuWindowAXEscape, "B@:");
            DMScrollTurnWindowClass(sub);   // (a trackpad's scroll in a turned menu: UIKit is told the orientation it is shown in)
            objc_registerClassPair(sub);
        }
        UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarMenus"); DMSnapInvalidate();
        w.windowLevel = kMenuWindowLevel;
        w.backgroundColor = [UIColor clearColor];
        w.hidden = YES;   // shown only while a menu is open
        gMenuWindow = w;
        // Shown once right away, then hidden again: SpringBoard gives this window the screen's orientation only once it has been shown. Until then
        // a landscape iPad's first menu after a respring was measured in an unturned window and laid out as in portrait, and only the menus after
        // it were right (GitHub #6, iPad Pro 11" on iPadOS 16.0). Empty, it takes no touches (DMMenuWindowHitTest) and draws nothing.
        if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16 && !DMTestFlag("/tmp/msb-menuwin-noprime")) {
            w.hidden = NO;
            // (0.3 s, not one turn of the main queue: long enough for SpringBoard to turn it; kept shown only while a menu is in it)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gMenuWindow == w && !(gOverlay && gOverlay.window == w)) w.hidden = YES; });
        }
        DMLog([NSString stringWithFormat:@"[menuwindow] created %@ frame %@ level %.0f", NSStringFromClass([w class]), NSStringFromCGRect(w.frame), w.windowLevel]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[menuwindow] exception %@", e]); }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ unlink(guardPath); DMLog(@"[menuwindow] stable, guard cleared"); });
}

// Our own Control Center's Mac tiles (CCTiles.h, after CCPanel.h, 1.8.0 P3): what the menus' code, the panel and the screen going off tell them,
// and the Audio menu's rows they show on their Sound page (below).
// Rows a menu's builder makes for our own Control Center's pages (CCTiles.h: Wi-Fi, Bluetooth, AirDrop, Sound) close Control Center instead of a
// menu (DMCloseThen), and on the Lock Screen the rows that need Settings or our menu window are greyed (DMRowsHostLocked: a menu never opens there).
enum { kDMRowsHostMenu = 0, kDMRowsHostCC = 1, kDMRowsHostCCLocked = 2 };
static int gDMRowsHost = kDMRowsHostMenu;
static BOOL DMRowsHostLocked(void) { return gDMRowsHost == kDMRowsHostCCLocked; }

// The external display went away (unplugged, or its scene closed): a menu open there closes, and its menu window is let go -- the per-scene layer
// helper's (SceneLayer.h, 1.8.7: the external display's menu window is its first role, its behaviour kept: class, level, hit test, log lines).
static void DMRemoveOverlayNow(void);
#if MSBD_EXT15
// The iPadOS 15 TV desktop (Ext15Desktop.m): its menu bar's menus open in a window of their own on the TV's screen. A window made with its scene (the
// initializer that takes a window scene) on the TV's screen-based scene never showed; SpringBoard's own way for a screen -- _UIRootWindow
// initWithScreen:, as the TV desktop itself is made -- does. At the TV desktop's own scale (MSBExt15MenuWindowBounds: 2x on a 4K TV, bounds = half the
// screen, scaled; 1x on a 1080p TV), so menus match the menu bar there, and fitted again before every menu: the window is kept per screen, and the TV's
// size can change under it (made at 3840 wide, then shown on the 1920-wide desktop at 2x: menus twice the size of the bar, Dock and windows). Kept in the
// menu role's list (DMIsExtMenuHost and the others read it); one whose screen has gone is hidden and dropped here before the next menu.
// DMExternalScreenOf stays nil on 15: none of the per-display code of 16+ sees this display.
static void DMExt15FitMenuWindow(UIWindow *w, UIScreen *tv) {
    CGSize sz = tv.bounds.size; CGFloat s = 1;
    CGRect b = MSBExt15MenuWindowBounds(sz, &s);
    CGAffineTransform t = MSBExt15Turned(s), is = w.transform;   // (its scale, and the display's rotation)
    if (CGRectEqualToRect(w.bounds, b) && fabs(is.a - t.a) < 0.001 && fabs(is.b - t.b) < 0.001 && fabs(is.c - t.c) < 0.001 && fabs(is.d - t.d) < 0.001
        && fabs(w.center.x - sz.width / 2) < 0.5 && fabs(w.center.y - sz.height / 2) < 0.5) return;   // (its place too: the same bounds and scale somewhere else is not fitted)
    w.transform = CGAffineTransformIdentity;
    w.bounds = b;
    w.transform = t;
    w.center = CGPointMake(sz.width / 2, sz.height / 2);
    DMLog([NSString stringWithFormat:@"[ext15] menu window fitted to the TV (screen %@, window %@ at %.0fx)", NSStringFromCGRect(tv.bounds), NSStringFromCGRect(b), s]);
}
static UIWindow *DMExt15MenuWindowFor(UIView *fg) {
    UIScreen *tv = fg.window.screen;
    Class root = objc_getClass("_UIRootWindow");
    if (!tv || tv == [UIScreen mainScreen] || !root) return nil;
    gExtMenuWindows = DMSceneLayersOf(@"menu");
    Class sub = objc_getClass("MSBExtMenuRootWindow");
    if (!sub) {
        sub = objc_allocateClassPair(root, "MSBExtMenuRootWindow", 0);
        if (!sub) return nil;
        class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMMenuWindowHitTest, "@@:{CGPoint=dd}@");
        objc_registerClassPair(sub);
    }
    NSArray<UIScreen *> *screens = [UIScreen screens];
    for (UIWindow *w in [gExtMenuWindows copy]) {
        if (![w isKindOfClass:sub]) continue;
        if (!w.screen || ![screens containsObject:w.screen]) {
            if (gOverlay && gOverlay.window == w) DMRemoveOverlayNow();
            w.hidden = YES; [gExtMenuWindows removeObjectIdenticalTo:w]; DMSnapInvalidate();
            continue;
        }
        if (w.screen == tv) { DMExt15FitMenuWindow(w, tv); return w; }
    }
    UIWindow *w = nil;
    @try {
        w = ((id (*)(id, SEL, id))objc_msgSend)([sub alloc], NSSelectorFromString(@"initWithScreen:"), tv);
        DMExt15FitMenuWindow(w, tv);
        w.windowLevel = kMenuWindowLevel;
        w.backgroundColor = [UIColor clearColor];
        w.hidden = YES;
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[ext15] menu window: exception %@", e]); return nil; }
    if (!w) return nil;
    [gExtMenuWindows addObject:w];
    DMSnapInvalidate();
    DMLog([NSString stringWithFormat:@"[ext15] menu window made on the TV (screen %@, window %@)", NSStringFromCGRect(tv.bounds), NSStringFromCGRect(w.bounds)]);
    return w;
}
void MSBExt15CloseMenus(void) { if (gOverlay) DMCloseOverlay(); }   // (Ext15Desktop.m XWindowOff: the TV desktop goes -- an open menu is closed the normal way, so no stale overlay is left)
BOOL MSBExt15MenuOpen(void) { return gOverlay != nil; }
#endif
// The menu window for the external display a status bar copy is on; nil for the iPad's own screen (and always on iPadOS 15).
static UIWindow *DMExtMenuWindowFor(UIView *fg) {
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(fg)) return DMExt15MenuWindowFor(fg);
#endif
    if (!DMExternalScreenOf(fg)) return nil;
    UIWindowScene *scene = fg.window.windowScene;
    if (![scene isKindOfClass:[UIWindowScene class]]) return nil;
    gExtMenuWindows = DMSceneLayersOf(@"menu");   // (the role's own list: DMIsExtMenuHost and the others read it)
    return DMSceneLayerInScene(scene, @"menu", kMenuWindowLevel, (DMSceneLayerKind){ "MSBExtMenuWindow", (IMP)DMMenuWindowHitTest, (IMP)DMMenuWindowAXEscape, "extmenu" },
                               ^(NSArray<UIWindow *> *gone) {   // (before its windows go: a menu open there closes)
        UIView *o = gOverlay;
        for (UIWindow *w in gone) if (o && o.window == w) { DMLog(@"[extmenu] the menu's display went away: menu closed"); DMRemoveOverlayNow(); break; }
    });
}
MSBD_MENU_BAR_SHARED UIView *DMHostFor(UIView *fg) {
    {   // a status bar copy on an external display: the menu opens on that display (see DMExternalScreenOf)
        UIWindow *ext = DMExtMenuWindowFor(fg);
        if (ext) { gMenuRotatorBuiltForOrientation = 0; return ext; }   // (the iPad turning does not move a menu on the TV: no orientation close)
    }
    if (!gMenuWindow && !DMCtorSkip("menuwin")) DMCreateMenuWindow();   // (made on the first menu if it is not there yet, see DMMenuHost)
    if (gMenuWindow) return DMMenuHost();
    UIView *host = fg.superview.superview.superview;   // fg > _UIStatusBar > UIStatusBar_Modern > host
    // Inside an app the bar copy lives in an app-level window, under MilkyWay's windows. When there are windows, the menu goes into the
    // real status bar window instead (level 999, upright): above the app AND the windows, so the windows can stay where they are.
    UIWindow *bar = DMStatusBarWindow();
    if (bar && fg.window != bar && DMMilkyWayWindowCount() > 0) return bar;
    return host ?: fg.window;
}

// A windowed app's keyboard (Aerial's AerialKeyboardWindow, level 1052) is above our menu window (1040), so the lower rows of a long menu went under
// it (layering audit F11). While a menu is open that keyboard window steps down to just under the menu window (still above the windows, 1033) and
// goes back to its own level when the menu goes. Our menu window is never raised: it must stay under the Cover Sheet (1050). Checked when a menu
// opens or closes and on every tick (Aerial may set its level again). Zetsu's keyboard (1003) is under the menus already.
static __weak UIWindow *gKbLowered = nil;
static CGFloat gKbLoweredFrom = 0;
static void DMMenuKeyboardOrder(void) {
    UIWindow *kb = nil;
    if ((gOverlay && gMenuWindow && !gMenuWindow.hidden) || gMSWOpen) {   // (the Mac Switcher too: its window is just under the menu window)
        for (UIWindow *w in DMAllWindows())
            if (!w.hidden && w.alpha > 0.01 && (w == gKbLowered || w.windowLevel > kMenuWindowLevel) && [NSStringFromClass([w class]) isEqualToString:@"AerialKeyboardWindow"]) { kb = w; break; }
    }
    UIWindow *was = gKbLowered;
    if (was && was != kb) {
        if (was.windowLevel < kMenuWindowLevel) was.windowLevel = gKbLoweredFrom;
        gKbLowered = nil;
        DMLog([NSString stringWithFormat:@"[overlay] windowed app's keyboard back to level %.0f", gKbLoweredFrom]);
    }
    if (!kb) return;
    if (kb != was) { gKbLoweredFrom = kb.windowLevel; gKbLowered = kb; DMLog([NSString stringWithFormat:@"[overlay] a menu is open: windowed app's keyboard from level %.0f to under the menu", gKbLoweredFrom]); }
    if (kb.windowLevel != kMenuWindowLevel - 1.0) kb.windowLevel = kMenuWindowLevel - 1.0;
}
// ---- Esc closes our menus and dialogs (a hardware keyboard), as on a Mac ----
// Keys go to whatever has the keyboard focus -- with an app in front, the app: Esc went there and the Apple menu stayed open (17.5.1, 24 Oct). While a
// menu or dialog is open in our menu window SpringBoard holds the keyboard focus (the Mac Switcher's way, DMMSWFocus: the iPadOS 16+ call or the
// iPadOS 15 one, whichever exists), and gives it back when it goes; SpringBoard's own key handler then closes it -- a dialog with an Esc answer of its
// own (Fit's question: No Fit) answers that (DMOverlayEscape). Only with a hardware keyboard attached.
static id gOverlayFocusLock;
// SpringBoard takes the keyboard focus for one of its windows (the returned lock gives it back: -invalidate), whichever way this iPadOS has
// (common/FocusLock.h: 15 / 16-17 with a string reason, 18 with a typed SBKeyboardFocusLockReason). Anything missing or of another shape: nil.
static id DMSpringBoardFocusLock(UIWindow *w, NSString *why) {
    return w ? MSBDFocusLockIn(w.windowScene, why, NULL) : nil;   // (w can be on another display: a menu there, the settings panel)
}
// iPadOS 18+: the typed focus lock is there (common/FocusLock.h MSBDFocusLock18Ready, class lookups only). The Mac Switcher (DMMSWOSOK), the Wi-Fi
// menu (DMWiFiOSOK) and the desktop (DMDesktopPrefOn) go on on 18+ only with it; 15-17 never ask. Checked once per start; the verdict is kept for
// Settings per iPadOS build (common/DesktopCheck.h MSBDFocusLockVerdict), which offers their switches on 18 unless it failed.
static BOOL DMFocusLock18OK(void) {
    static int ok = -1;
    if (ok >= 0) return ok == 1;
    ok = MSBDFocusLock18Ready() ? 1 : 0;
    DMLog([NSString stringWithFormat:@"[focus] iPadOS %ld: SpringBoard's typed keyboard focus lock %@", (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion,
        ok ? @"is there: the Mac Switcher, the Wi-Fi menu and the desktop can take the keys" : @"is NOT as expected here: the Mac Switcher, the Wi-Fi menu and the desktop stay off"]);
    NSDictionary *v = @{ @"build": MSBDOSBuild() ?: @"", @"ok": @(ok == 1) };
    CFPreferencesSetValue(MSBD_FOCUSLOCK_CHECK_KEY, (__bridge CFPropertyListRef)v, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return ok == 1;
}
static UIWindow *DMOverlayKeysWindow(void) {   // (the open overlay's: its display's menu window, else the iPad's)
    UIView *host = gOverlay.superview;
    return DMIsExtMenuHost(host) ? (UIWindow *)host : gMenuWindow;
}
static void DMOverlayFocus(BOOL take, UIWindow *w) {
    if (!take) {
        id l = gOverlayFocusLock; gOverlayFocusLock = nil;
        MSBDFocusUnlock(l);
        return;
    }
    if (gOverlayFocusLock || !w || !DMHardwareKeyboardAttached()) return;
    gOverlayFocusLock = DMSpringBoardFocusLock(w, @"MacStatusBar menu");
    static int told = 0; if (told++ < 3 || DMTestFlag("/tmp/msb-focuswatch")) DMLog([NSString stringWithFormat:@"[overlay] keyboard focus to SpringBoard while open: %@", gOverlayFocusLock ? NSStringFromClass([gOverlayFocusLock class]) : @"no lock"]);
}
// ---- the menu bar's menus leave the keys with the app, as on a Mac (1.7.9) ----
// The lock above takes the keyboard focus from the app in front, and iPadOS then turns the app's keyboard focus off (its scene is no longer the target
// of the keyboard's deferring environment): its focused item -- the selected row of Settings' sidebar -- took the unfocused look while a menu was
// open, and each switch from one menu to the next (DMRemoveOverlayNow, then the next menu's lock) gave the focus back for a moment: the row flickered
// (KT, A12Z 18.5, Settings in a Stage Manager window). A Mac's menu bar leaves its app active. So a menu of the bar leaves the focus with the app
// when the app reads the menu's keys itself -- its MacAppBridge says so per process (common/MenuKeys.h) --: SpringBoard publishes a lease while
// the menu is open, and the bridge gives the menu the keys that would reach the app (Esc closes it, MSBD_MENU_ESC; the rest do nothing, as with
// the lock). SpringBoard holding the keys itself (the Home Screen, Finder, Spotlight), an app without the bridge (the recovery apps: the loader
// keeps our parts out of them), an assistive feature that moves through the menu (DMAXRunning) and the dialogs keep the lock. Debug
// /tmp/msb-menulock: the lock for menus too (before).
static BOOL gMenuKeysInApp = NO;           // (the open menu's keys are read by the app's MacAppBridge)
static NSString *gMenuKeysApp = nil;       // (which app: for the log)
static NSTimer *gMenuKeysRenew = nil;      // (renews the lease while the menu is open)
static void DMMenuKeysPublish(uint64_t stamp) {
    static int token = 0;
    if (!token && notify_register_check(MSBD_MENU_KEYS_STATE, &token) != NOTIFY_STATUS_OK) token = 0;
    if (token) notify_set_state(token, stamp);
}
static double DMMenuKeysNowMs(void) { return CFAbsoluteTimeGetCurrent() * 1000.0; }
// The app holding the keyboard (SpringBoard's focus controller, the 15-18 call -externalSceneWithFocus), when its MacAppBridge reads the keys: the
// bridge's published pid is that app's process. nil when SpringBoard has the keys, the scene cannot be named, or the app has no bridge.
// (Nor an app that is in the background: after Minimize All SpringBoard's focus still named the app whose window had just gone, the lease went to an app
//  that gets no keys any more, and Esc closed nothing. 18.5, seen; where the focus stays is read from the code. The scene's own settings say it.)
static BOOL DMMenuKeysSceneAway(id scene) {
    id settings = DMCall(scene, @"settings");
    SEL fg = NSSelectorFromString(@"isForeground");
    return MSBDFocusHas(settings, fg, @"B@:") && !((BOOL (*)(id, SEL))objc_msgSend)(settings, fg);
}
static NSString *DMMenuKeysReader(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-menulock")) return nil;
#endif
    id kfc = DMKeyboardFocusController();
    id scene = MSBDFocusHas(kfc, NSSelectorFromString(@"externalSceneWithFocus"), @"@@:") ? DMCall(kfc, @"externalSceneWithFocus") : nil;
    NSString *bundle = DMBundleOfSceneID(scene);
    if (!bundle.length || DMMenuKeysSceneAway(scene)) return nil;
    id ps = DMCall(DMAppForBundle(bundle), @"processState");
    SEL pidSel = NSSelectorFromString(@"pid");
    int pid = MSBDFocusHas(ps, pidSel, @"i@:") ? ((int (*)(id, SEL))objc_msgSend)(ps, pidSel) : 0;
    if (pid <= 0) return nil;
    uint32_t hash = 2166136261u; for (const char *c = bundle.UTF8String; *c; c++) { hash ^= (uint8_t)*c; hash *= 16777619u; }
    char name[96]; snprintf(name, sizeof name, MSBD_BRIDGE_KEYS_FMT, hash);
    int token = 0; uint64_t bridgePid = 0;
    if (notify_register_check(name, &token) != NOTIFY_STATUS_OK) return nil;
    notify_get_state(token, &bridgePid);
    notify_cancel(token);
    return bridgePid == (uint64_t)pid ? bundle : nil;
}
static void DMMenuKeysEnd(void) {
    if (!gMenuKeysInApp) return;
    gMenuKeysInApp = NO;
    [gMenuKeysRenew invalidate]; gMenuKeysRenew = nil;
    DMMenuKeysPublish(0);
    if (DMTestFlag("/tmp/msb-focuswatch")) DMLog([NSString stringWithFormat:@"[overlay] menu keys back to %@", gMenuKeysApp]);
}
// While the menu is open, once a second: the lease is renewed for the app that has the keyboard now; no such app any more (its window went away under the
// open menu) and SpringBoard takes the keys, as when a menu opens without one.
static void DMMenuKeysLook(void) {
    if (!gMenuKeysInApp || !gOverlay) { DMMenuKeysEnd(); return; }
    NSString *app = DMMenuKeysReader();
    if (app) { gMenuKeysApp = app; DMMenuKeysPublish(MSBDMenuKeysStamp(DMMenuKeysNowMs())); return; }
    if (DMTestFlag("/tmp/msb-focuswatch")) DMLog([NSString stringWithFormat:@"[overlay] %@ no longer has the keyboard: the open menu takes it", gMenuKeysApp]);
    DMMenuKeysEnd();
    DMOverlayFocus(YES, DMOverlayKeysWindow());
}
// A menu of the bar opens (DMMakeOverlayFor): YES when its keys are left with the app (the lease is out); NO = take the lock as for any overlay.
static BOOL DMMenuKeysBegin(void) {
    DMMenuKeysEnd();
    if (!DMHardwareKeyboardAttached()) return NO;   // (no keys to route: no lock either, as before)
    if (DMAXRunning()) return NO;   // (VoiceOver, Switch Control, Full Keyboard Access: they move through the menu with the keys, so SpringBoard holds them)
    NSString *app = DMMenuKeysReader();
    if (!app) return NO;
    gMenuKeysInApp = YES; gMenuKeysApp = app;
    DMMenuKeysPublish(MSBDMenuKeysStamp(DMMenuKeysNowMs()));
    gMenuKeysRenew = [NSTimer timerWithTimeInterval:kMSBDMenuKeysRenewMs / 1000.0 repeats:YES block:^(NSTimer *t) { DMMenuKeysLook(); }];
    [[NSRunLoop mainRunLoop] addTimer:gMenuKeysRenew forMode:NSRunLoopCommonModes];
    DM_FEATURE_MARK("menu-keys-in-app");
    static int told = 0; if (told++ < 3 || DMTestFlag("/tmp/msb-focuswatch")) DMLog([NSString stringWithFormat:@"[overlay] menu open: the keyboard stays with %@ (its MacAppBridge gives the menu the keys)", app]);
    return YES;
}
MSBD_EXPORT BOOL MSBDMenuIsOpen(void) { return gOverlay != nil; }   // (the Dock's Escape Closes App Library: the key is the menu's first)
static void (*o_OverlayPressesBegan)(id, SEL, NSSet *, UIPressesEvent *);
static void DMOverlayPressesBegan(id self, SEL _cmd, NSSet<UIPress *> *presses, UIPressesEvent *event) {
    // (the Dock's Downloads panel holds the keys while it is open, dock/Downloads.m -holdKeys:: its Esc is here too, not only in the native
    //  windows' hook, which is there only while Finder is on)
    if (DMDownloadsPanelTakesEsc(presses)) return;
#if DEBUG
    if (DMTestFlag("/tmp/msb-ccint-keys")) for (UIPress *p in presses) DMLog(DMKeyLogHides(p) ? @"[keys] SpringBoard -pressesBegan: a typed key (a text input has the typing)" : [NSString stringWithFormat:@"[keys] SpringBoard -pressesBegan: key 0x%lx mods 0x%lx (menu %d, Control Center up %d)", (long)p.key.keyCode, (long)p.key.modifierFlags, gOverlay != nil, DMControlCenterActive()]);
#endif
    if (gOverlay && !MSBDComposingNow()) for (UIPress *p in presses) if (p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape) { DM_FEATURE_MARK("esc-closes-menus"); DMLog(@"[overlay] Esc: closed"); DMOverlayEscape(nil); return; }
    if (!gOverlay && DMDispPanelEscape(presses)) return;
    if (!gOverlay && DMCCPanelEscape(presses)) return;
    if (!gOverlay && DMCC18PanelEscape(presses)) return;
    if (!gOverlay && DMRStripKeys(presses)) return;
    if (DMSpringBoardTakesCmdQPresses(presses)) return;
    o_OverlayPressesBegan(self, _cmd, presses, event);
}
static void DMInstallOverlayEsc(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class sb = objc_getClass("SpringBoard"); SEL s = @selector(pressesBegan:withEvent:);
    if (sb && class_getInstanceMethod(sb, s)) MSHookMessageEx(sb, s, (IMP)DMOverlayPressesBegan, (IMP *)&o_OverlayPressesBegan);
    static int appEsc = 0;   // (Esc in the app while a menu of the bar has its keys: DMMenuKeysBegin)
    notify_register_dispatch(MSBD_MENU_ESC, &appEsc, dispatch_get_main_queue(), ^(int t) {
        if (!gMenuKeysInApp || !gOverlay) return;
        DM_FEATURE_MARK("menu-esc-in-app");
        DMLog([NSString stringWithFormat:@"[overlay] Esc in %@: closed", gMenuKeysApp]);
        DMOverlayEscape(nil);
    });
}
// From one open menu to the next (1.8.9.8, 167; common/MenuFeel.h): the highlight on its way from the old title to the new one (a copy of the new
// title's pill, which waits hidden under it), and how long a closing menu fades (0.12 s; a menu giving way to the next: the switch's).
static UIView *gDMSwitchSlider = nil;
static double gDMCloseSecs = 0.12;
// (an app's own menu on its way while the open one is kept: DMTitleTapWithMenuOpenKeep; any close or removal ends the wait)
static __weak UIView *gDMSwitchKeptFrom = nil;
static __weak UIButton *gDMSwitchKeptTitle = nil;
static void DMMenuSlideStop(void) {
    UIView *s = gDMSwitchSlider;
    gDMSwitchSlider = nil;
    [s.layer removeAllAnimations];
    [s removeFromSuperview];
}
// The menu window also carries the picture of a Finder drag that starts outside a Finder window -- the desktop's icons, the Dock's Downloads
// stack (Finder.h DMFDTileHost) --, so a menu going hides it only when no such picture rides in it: a desktop icon dragged on from a hold whose
// menu then closed lost its picture to that close, 0.12 s in, and showed nothing until the drop (KT, 1.7.7 item 6).
static void DMRemoveOverlayNow(void) {
    DMTodayGiveBack(@"another menu or dialog");
    DMWiFiMenuGone(@"removed");   // (the Wi-Fi menu's scan stops with it)
    DMBattMenuGone(@"removed");   // (the battery menu's refresh too)
    DMAirPodsMenuGone(@"removed");   // (and the AirPods menu's state)
    DMLAMenuGone(@"removed");     // (a Live Activity's card too)
    UIView *o = gOverlay;
    if (o) DMLog(@"[overlay] removed immediately");
#if DEBUG
    if (o && DMTestFlag("/tmp/msb-grwatch")) { NSArray<NSNumber *> *ret = [NSThread callStackReturnAddresses]; for (NSUInteger i = 1; i < ret.count && i < 8; i++) DMSymbolize(ret[i].unsignedLongLongValue); }
#endif
    gOverlay = nil;
    DMMenuSizeTakeScreen(nil);   // (1.8.7: the next menu takes its own bar's size)
    DMOverlayFocus(NO, nil);
    DMMenuKeysEnd();
    gPill.hidden = YES;
    DMMenuSlideStop();
    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;
    DMAMOverlayGone();   // (the app's titles that waited under it are laid out at the end of this turn: kept still if the next menu opens in it -- F-7)
    [o removeFromSuperview];
    if (gMenuWindow && !DMFDPictureInMenuWindow()) gMenuWindow.hidden = YES;
    DMHideExtMenuWindows();
    DMApplyWindowLevel();
    DMMenuKeyboardOrder();
}

MSBD_MENU_BAR_SHARED void DMCloseOverlay(void) {
    DMTodayGiveBack(@"closed");
    DMWiFiMenuGone(@"closed");   // (the Wi-Fi menu's scan stops with it; also the screen going off, DMCloseOverlaysForScreenOff)
    DMBattMenuGone(@"closed");
    DMAirPodsMenuGone(@"closed");
    DMLAMenuGone(@"closed");
    UIView *o = gOverlay;
    DMLog([NSString stringWithFormat:@"[overlay] close requested (overlay %@)", o ? @"present" : @"already gone"]);
    gOverlay = nil;
    DMMenuSizeTakeScreen(nil);   // (1.8.7: the next menu takes its own bar's size)
    DMOverlayFocus(NO, nil);
    DMMenuKeysEnd();
    gPill.hidden = YES;
    DMMenuSlideStop();
    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;
    DMAMOverlayGone();   // (the app's titles that waited under it are laid out now -- F-7)
    if (!o) return;
    o.userInteractionEnabled = NO;   // stop intercepting touches immediately
    // (assistive features: out of the fading menu at once; VoiceOver then picks the screen's element itself -- the app's, or the Home Screen's. A
    //  focus request for the menu title in the status bar is not taken there, as the menu closes or after its window is gone: iPadOS 15, VoiceOver
    //  on, device test 5 Oct; the bar is reached by touch. 1.3.7, audit M-3)
    o.accessibilityViewIsModal = NO; o.accessibilityElementsHidden = YES;
    [UIView animateWithDuration:gDMCloseSecs animations:^{ o.alpha = 0.0; }
                     completion:^(BOOL finished) { [o removeFromSuperview]; if (!gOverlay && gMenuWindow && !DMFDPictureInMenuWindow()) gMenuWindow.hidden = YES; if (!gOverlay) DMHideExtMenuWindows(); DMApplyWindowLevel(); }];
    DMMenuKeyboardOrder();   // (a windowed app's keyboard lowered under the menu goes back up at once)
}
// A switcher opens: ours (the Mac Switcher, MacSwitcher.h DMMSWOpenNow: every way it opens ends there) or iPadOS's App Switcher (the tick's close,
// below). Every menu of ours goes, as opening Mission Control closes an open menu on a Mac: the open menu, panel or question with the one close
// Control Center and the Cover Sheet use (DMCloseOverlay: the bar's menus, Finder's item menus, a note's, the Downloads stack's item menu...), and
// the Dock's Downloads stack panel with it (dock/Downloads.m MSBDDownloadsPanelSwitcherClose, its own close; found with dlsym, as its Esc is:
// without the Dock part, nothing more). Before (1.8.8.2 B71) only iPadOS's system UI closed a menu: the Mac Switcher, opened by keys or the Home
// button without a touch, left it drawn over its view and still open after Esc or Home had closed the view, and the stack's panel under it.
// YES: something was open (a picture of the screen taken now still shows it fading). Out of line: its own range in the release crash map.
__attribute__((noinline)) static BOOL DMCloseMenusForSwitcher(NSString *which) {
    if (DMTestFlag("/tmp/msb-overlay-keep")) return NO;   // (debug: tests keep menus over system UI, the switchers too)
    BOOL menu = gOverlay != nil;
    if (menu) {
        DM_FEATURE_MARK("switcher-closes-menus");
        DMLog([NSString stringWithFormat:@"[overlay] %@ came up while a menu or question was open: closed", which]);
        DMCloseOverlay();
    }
    static BOOL (*stack)(const char *) = NULL;
    if (!stack) stack = (BOOL (*)(const char *))dlsym(RTLD_DEFAULT, "MSBDDownloadsPanelSwitcherClose");   // (the Dock part may load later, or not at all)
    BOOL panel = stack && stack(which.UTF8String);
    return menu || panel;
}
// Something of ours a picture of the screen taken now would keep: a menu, panel or question (gOverlay), or the Dock's Downloads stack panel
// (dock/Downloads.m MSBDDownloadsPanelShown, found with dlsym as its close is: without the Dock part, the menus alone). Read as a gesture that may
// open the Mac Switcher begins (MacSwitcher.h: its picture of the screen is not kept for the view then, 1.8.8.2 B71 review). Nothing changes.
// Debug /tmp/msb-overlay-keep: NO, as the switchers' close above keeps them (before). Out of line: its own range in the release crash map.
__attribute__((noinline)) static BOOL DMMenusOfOursShown(void) {
    if (DMTestFlag("/tmp/msb-overlay-keep")) return NO;
    if (gOverlay) return YES;
    static BOOL (*shown)(void) = NULL;
    if (!shown) shown = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDDownloadsPanelShown");   // (the Dock part may load later, or not at all)
    return shown && shown();
}
// iPadOS's App Switcher on its way -- a switcher transition to it, environment mode 2 (SpringBoard's transition event, the hook above: a gesture, the
// Home button's double press, Show App Switcher, any display's): every menu of ours closes now, before it shows, with the switchers' one close
// (1.8.8.3). The tick's close sees the App Switcher only while it is up at a tick: one iPadOS dismissed 0.2 s after it came (a sticky note's menu
// open, Show App Switcher, iPadOS 18.5) left the menu on screen after it, and after Home. On the main queue's next turn, never inside SpringBoard's
// transition. Not while our Mac Switcher shows, nor while it is on and iPadOS's switcher was not asked for from the Apple menu (DMMSWStockOnce):
// iPadOS's never comes by itself then, and the Mac Switcher's own open closes them (DMMSWOpenNow). Out of line: its own range in the crash map.
__attribute__((noinline)) static void DMSwitcherEnvCloseMenus(long long mode) {
    if (mode != 2) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!DMMenusOfOursShown() || DMMSWIsOpen() || (gMSWOn && !DMMSWStockOnce())) return;
        DM_FEATURE_MARK("app-switcher-closes-menus");
        (void)DMCloseMenusForSwitcher(@"the App Switcher");
    });
}
// The screen went off: every menu, panel or question goes, as it would a moment later on the Lock Screen (the tick's rule; the Fit question applies
// the default arrangement, as for any other close). Before, they stayed until the next wake and a quick Face ID unlock could show them for ~0.5 s.
static void DMCloseOverlaysForScreenOff(void) {
    DMMSWScreenOff();   // (the Mac Switcher too)
    DMDispPanelClose(@"the screen went off");   // (and the TV's Display Settings panel with its hold on the keys: the passcode is typed into the Lock Screen)
    DMCCTScreenOff();   // (our own Control Center's tiles: a Wi-Fi page's scan, CCTiles.h)
    if (!gOverlay || DMTestFlag("/tmp/msb-overlay-keep")) return;
    DMLog(@"[overlay] the screen went off while a menu or question was open: closed");
    DMCloseOverlay();
}

// The appearance the user chose in Settings > Display & Brightness. SpringBoard's own windows (the status bar
// window included) can be held dark, so menus that simply inherit from them would ignore a switch to Light Mode.
// The main screen's trait is the system-wide setting. (gDebugStyle lets a test force light or dark.)
static int gDebugStyle = 0;   // 0 = follow the system, 1 = force light, 2 = force dark
static UIUserInterfaceStyle DMSystemInterfaceStyle(void) {
    if (gDebugStyle == 1) return UIUserInterfaceStyleLight;
    if (gDebugStyle == 2) return UIUserInterfaceStyleDark;
    UIUserInterfaceStyle s = [UIScreen mainScreen].traitCollection.userInterfaceStyle;
    return s == UIUserInterfaceStyleUnspecified ? UIUserInterfaceStyleLight : s;
}
// 1.8.9.9 (190-F3): an overlay took that appearance once, when it opened (DMMakeOverlayFor below), so a bar menu, a dialog, the Force Quit panel,
// the Fit question, the Today drop-down or the About panel left open across a switch kept the old one until it was opened again (the bar and the
// windows switched under it). On the watcher's tick (MSBDCoreInit.x, next to the engines' DMEngineStyleWatch) the open overlay and the TV's
// Display Settings panel take the current appearance when it differs: one comparison while one is open, nothing when none is. Dynamic colours,
// blurs and materials follow by themselves; the views with layer colours of their own take them again in their traitCollectionDidChange:.
MSBD_INTERNAL void MSBDNativeStyleFollow(UIUserInterfaceStyle now);   // (MSBDNativeWindowFinder.m: Finder, the text window, Activity Monitor and the others)
static void DMOverlayStyleFollow(void) {
    if (!MSBD_OVERLAY_STYLE_FOLLOW) return;
    MSBDNativeStyleFollow(DMSystemInterfaceStyle());
    UIView *o = gOverlay;
    if (o) {
        UIUserInterfaceStyle now = DMSystemInterfaceStyle();
        if (o.overrideUserInterfaceStyle != now) {
            o.overrideUserInterfaceStyle = now;
            DMLog([NSString stringWithFormat:@"[overlay] the open menu or panel follows the appearance (%@)", now == UIUserInterfaceStyleDark ? @"dark" : @"light"]);
        }
    }
    DMDispPanelStyleFollow();
}

// The catch-all's control. 1.8.9.8 (167): the touch that switches to another title's menu (acted on at touch-down: DMTitleTapSwitch) ends here
// as a cancel, not as a tap outside. The menu it switched from now stays a moment (fading out under the next one, or open until an app's own
// menu is ready), so the finger's lift reached its catch-all and closed the next menu too (device test, finger taps); before, that menu was
// removed at touch-down, which cancelled the touch.
@implementation DMOverlayControl
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *t = self.switchTouch;
    if (t && [touches containsObject:t]) { self.switchTouch = nil; [super touchesCancelled:touches withEvent:event]; return; }
    [super touchesEnded:touches withEvent:event];
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *t = self.switchTouch;
    if (t && [touches containsObject:t]) self.switchTouch = nil;
    [super touchesCancelled:touches withEvent:event];
}
@end

// Full-window control that catches every touch while something is showing. menu: a menu of the bar (DMPresentMenu, the Apple menu), whose keys
// can stay with the app (DMMenuKeysBegin); dialogs and panels take the keyboard focus.
MSBD_MENU_BAR_SHARED UIControl *DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) {
    DMRemoveOverlayNow();
    DMMenuSizeTakeHost(host);   // (1.8.7: a menu or dialog on a TV at the TV's bar size, any other the iPad's)
    UIControl *o = [[DMOverlayControl alloc] initWithFrame:host.bounds];
    o.overrideUserInterfaceStyle = DMSystemInterfaceStyle();   // every menu and dialog follows the system appearance
    o.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    o.backgroundColor = [UIColor colorWithWhite:0.0 alpha:dimAlpha];
    if (host == gMenuWindow || host == gMenuRotator) {
        gMenuWindow.hidden = NO;
        // Inside an app, which process a tap goes to is decided by the render server from what is VISIBLE under the finger, and a fully
        // transparent layer counts as nothing (the tap went straight to the app). Give the catch-all a barely visible tint and flag its layers
        // as opaque for hit testing.
        if (dimAlpha < 0.02) o.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.02];
        SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
        static BOOL loggedOpaque = NO;
        if (!loggedOpaque) { loggedOpaque = YES; DMLog([NSString stringWithFormat:@"[menuwindow] CALayer setHitTestsAsOpaque: available %d, overlay tint alpha %.2f", [o.layer respondsToSelector:opaque], CGColorGetAlpha(o.backgroundColor.CGColor)]); }
        for (CALayer *layer in @[o.layer, gMenuWindow.layer]) if ([layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(layer, opaque, YES);
    } else if (DMIsExtMenuHost(host)) {   // an external display's menu window: shown, and its catch-all made to take touches the same way
        host.hidden = NO;
        if (dimAlpha < 0.02) o.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.02];
        SEL opaque = NSSelectorFromString(@"setHitTestsAsOpaque:");
        for (CALayer *layer in @[o.layer, host.layer]) if ([layer respondsToSelector:opaque]) ((void (*)(id, SEL, BOOL))objc_msgSend)(layer, opaque, YES);
    }
    [host addSubview:o];
    if ((host == gMenuWindow || host == gMenuRotator) && !(menu && DMMenuKeysBegin())) DMOverlayFocus(YES, gMenuWindow);   // (Esc reaches us while it is open: DMOverlayPressesBegan)
#if MSBD_EXT15
    // (a menu or dialog on the iPadOS 15 TV desktop: the keys as on the iPad -- a menu's stay with the app on the TV, whose MacAppBridge gives us Esc;
    //  a dialog's, or with no app there to read them, SpringBoard's. The lock is asked with the iPad's menu window: SpringBoard's keys arrive in its
    //  main scene, the TV's window has none. Before, Esc went to the app on the TV and the menu stayed)
    else if (DM_EXT15 && MSBExt15IsTVView(host) && !(menu && DMMenuKeysBegin())) DMOverlayFocus(YES, gMenuWindow);
#endif
    // (iPadOS 16 and later: the same for a menu or dialog on an external display. Nothing asked for the keys there, so Esc went to the app and it stayed)
    else if (DMIsExtMenuHost(host) && !(menu && DMMenuKeysBegin())) DMOverlayFocus(YES, (UIWindow *)host);
    // iPadOS 15: the menu window turns itself, but while hidden it keeps its old shape, and the catch-all made from it then covered only the old
    // (portrait) area: touches right of x 834 in landscape went through to the windows below (seen with the Today View panel under the clock).
    if (host == gMenuWindow && [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) o.frame = [UIScreen mainScreen].bounds;
    gOverlay = o;
    MSBDIdleWakeAll();   // (opened by VoiceOver or a key too: the looks that close a menu run at their full pace from now on)
    gOverlayOpenedOverSpotlight = NO;   // (OverlayClose.h: only the side question notes a Spotlight going away, DMShowSidePrompt)
    gOverlayOpenedOverCover = NO;       // (... and a Cover Sheet)
    // Assistive features (1.3.7, audit M-3): the open menu or dialog is modal for VoiceOver and Switch Control (what lies beside it is not read), and
    // their focus is asked to move to its first element once the caller has filled it (the next turn of the main queue; VoiceOver went there on
    // the M1, 5 Oct); the escape gesture closes it (DMOverlayEscape). Nothing changes on the screen.
    o.accessibilityViewIsModal = YES;
    DM_FEATURE_MARK("ax-menus-modal");
    { __weak UIControl *wo = o; dispatch_async(dispatch_get_main_queue(), ^{ UIControl *x = wo; if (x && gOverlay == x) DMAXScreenChanged(nil); }); }
    DMApplyWindowLevel();   // MilkyWay's windows drop below the menu's window (not needed for the menu window itself: it is above them)
    DMMenuKeyboardOrder();   // (a windowed app's keyboard steps under the menu while it is open)
#if MSBD_EXT15
    if (DM_EXT15 && MSBExt15IsTVView(host)) { __weak UIControl *wo = o; dispatch_async(dispatch_get_main_queue(), ^{ UIControl *x = wo; if (x.window) MSBExt15Sharpen(x); }); }   // (once the caller has filled it)
#endif
    return o;
}
static UIControl *DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return DMMakeOverlayFor(host, dimAlpha, NO); }

static UIVisualEffectView *DMMakeBlur(CGFloat radius) {
    UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:
        [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    v.layer.cornerRadius = radius;
    v.layer.cornerCurve = kCACornerCurveContinuous;
    v.clipsToBounds = YES;
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [[UIColor colorWithWhite:1.0 alpha:0.18] CGColor];
    return v;
}

// Divider lines between menu groups: 1 pt and clearly visible (the system separator colour is too faint on the
// blurred panel). A dynamic colour, so it follows the light/dark style the panel is shown in.
static const CGFloat kDividerH = 1.0;
static UIColor *DMMenuDividerColor(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:1.0 alpha:0.28]
                                                                 : [UIColor colorWithWhite:0.0 alpha:0.22];
    }];
}

// items: DMRow or DMSliderRow objects, or [NSNull null] for a separator line.
static CGFloat gPanelRowH = 0.0;   // (a bar menu's plain rows while its panel is made, when they had to get shorter to fit: DMMakeBarMenuPanel; 0: the size's)
static BOOL DMPanelPlainRow(id it) { return it != [NSNull null] && ![it isKindOfClass:[DMSliderRow class]] && ![it respondsToSelector:NSSelectorFromString(@"dmRowHeight")]; }
static CGFloat DMPanelItemHeight(id it) {
    if (it == [NSNull null]) return DMMenuSepH();
    if ([it isKindOfClass:[DMSliderRow class]]) return kSliderRowH;
    { SEL h = NSSelectorFromString(@"dmRowHeight"); if ([it respondsToSelector:h]) return ((CGFloat (*)(id, SEL))objc_msgSend)(it, h); }   // (a row with a height of its own: the Wi-Fi menu's heading and switch rows)
    return gPanelRowH > 0.0 ? gPanelRowH : DMMenuRowH();
}
// Our menus are English and keep their left-to-right layout in a right-to-left language too (only where they hang is mirrored, DMMenuOriginX): every
// view of a menu is set to left-to-right, so a row's title stays left-aligned and an Audio row's slider runs from the left (a right-to-left app
// aligns natural text right and turns sliders round). semanticContentAttribute is not inherited, so it is set on each view.
static void DMForceLeftToRight(UIView *v, int depth) {
    if (!v || depth > 8) return;
    v.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
    for (UIView *s in v.subviews) DMForceLeftToRight(s, depth + 1);
}
// A menu's rows in a scroller (MSBDMenuFitHeight: a menu still taller than its display's room with its rows at the floor). A drag that starts on a row
// scrolls too (a UIControl keeps its touch in a plain scroll view), and a row lights at once under a finger (no delay); a trackpad or a mouse wheel
// scrolls it as any list.
@interface DMMenuScroller : UIScrollView
@end
@implementation DMMenuScroller
- (BOOL)touchesShouldCancelInContentView:(UIView *)view { return YES; }
@end
static const void *kPanelRoomKey = &kPanelRoomKey;   // (the room a menu was fitted to: a menu rebuilt in place fits the same way, DMMakePanelLike)
#if MSBD_EXT15
// The width a menu needs for its longest plain row (DMRow -layoutSubviews' margins: 16 pt each side, 8 before a shortcut), at most half as wide again
// as our menus are. Only while the iPadOS 15 TV desktop is armed: "Full-Screen Apps Fill the Display" needs 203 pt of the 198 a row has, and lost its end.
static CGFloat DMExt15PanelW(NSArray *items, CGFloat w) {
    CGFloat need = w;
    for (id it in items) {
        if (![it isMemberOfClass:[DMRow class]]) continue;
        DMRow *r = it;
        CGFloat hint = r.hint.length ? ceil([r.hintLabel sizeThatFits:CGSizeMake(200, 30)].width) + (r.getBadge ? 18.0 : 0.0) + 8.0 : 0.0;
        need = MAX(need, ceil([r.label sizeThatFits:CGSizeMake(CGFLOAT_MAX, 30)].width) + 32.0 + hint);
    }
    return MIN(need, round(w * 1.5));
}
#endif
// maxH: the room the menu has (0: none known -- as tall as its rows). Taller than that, it is that tall and its rows scroll.
static UIView *DMMakePanelIn(NSArray *items, CGFloat maxH) {
    CGFloat h = kPanelPad * 2.0;
    for (id it in items) h += DMPanelItemHeight(it);
    CGFloat panelH = MSBDMenuFitHeight(h, maxH);

    CGFloat panelW = DMMenuPanelW();
#if MSBD_EXT15
    if (DM_EXT15) panelW = DMExt15PanelW(items, panelW);
#endif
    UIView *host = [[UIView alloc] initWithFrame:CGRectMake(0, 0, panelW, panelH)];
    host.layer.shadowColor = [[UIColor blackColor] CGColor];
    host.layer.shadowOpacity = 0.35;
    host.layer.shadowRadius = 16.0;
    host.layer.shadowOffset = CGSizeMake(0, 8);

    UIVisualEffectView *blur = DMMakeBlur(10.0);
    blur.frame = host.bounds;
    [host addSubview:blur];
    UIView *content = blur.contentView;
    if (panelH < h) {
        DMMenuScroller *sc = [[DMMenuScroller alloc] initWithFrame:blur.contentView.bounds];
        sc.contentSize = CGSizeMake(panelW, h);
        sc.delaysContentTouches = NO;
        sc.alwaysBounceVertical = NO;
        sc.showsHorizontalScrollIndicator = NO;
        sc.backgroundColor = [UIColor clearColor];
        [blur.contentView addSubview:sc];
        content = sc;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [sc flashScrollIndicators]; });   // (it scrolls: shown as it opens)
        DMLog([NSString stringWithFormat:@"[menu] %.0f pt of rows in %.0f pt of room: the menu is %.0f pt tall and scrolls", h, maxH, panelH]);
    }

    CGFloat y = kPanelPad;
    for (id it in items) {
        CGFloat rh = DMPanelItemHeight(it);
        if (it == [NSNull null]) {
            UIView *line = [[UIView alloc] initWithFrame:CGRectMake(12.0, y + (rh - kDividerH) / 2.0, panelW - 24.0, kDividerH)];
            line.backgroundColor = DMMenuDividerColor();
            [content addSubview:line];
        } else {
            UIView *row = it;
            row.frame = CGRectMake(0, y, panelW, rh);
            [content addSubview:row];
        }
        y += rh;
    }
    if ([UIApplication sharedApplication].userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) DMForceLeftToRight(host, 0);
    return host;
}
// A menu in `room` points of height (its display's, below where it hangs): its rows get shorter when it is taller than that -- MenuBarSize.h
// MSBDMenuRowFit, down to a Mac menu's 22 pt rows --, and a menu still taller scrolls (MSBDMenuFitHeight), so every row can be reached on every display:
// the Window menu at Large on the iPad 2's landscape screen (19 rows of 36 pt) ran 32 pt past the bottom (1.7.3 device pass), and on the iPad 2's
// 540 pt AirPlay TV desktop 708 pt from y 22, its lower rows off the TV (1.8.7). A menu that fits is as before. room 0: not known, as tall as its rows.
static UIView *DMMakeFitPanel(NSArray *items, CGFloat room) {
    int rows = 0; CGFloat other = kPanelPad * 2.0;
    for (id it in items) { if (DMPanelPlainRow(it)) rows++; else other += DMPanelItemHeight(it); }
    CGFloat rowH = MSBDMenuRowFit(DMMenuRowH(), rows, other, room);
    if (rowH < DMMenuRowH()) {
        gPanelRowH = rowH;
        DMLog([NSString stringWithFormat:@"[menu] %d rows of %.0f pt would end %.0f pt past the room: rows of %.0f pt", rows, DMMenuRowH(), rows * DMMenuRowH() + other - room, rowH]);
    }
    UIView *panel = DMMakePanelIn(items, room);
    gPanelRowH = 0.0;
    if (room > 0) objc_setAssociatedObject(panel, kPanelRoomKey, @(room), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return panel;
}
// A menu rebuilt in place (the battery and Wi-Fi menus, as what they show changes): the room the open one was fitted to.
static UIView *DMMakePanelLike(NSArray *items, UIView *old) { return DMMakeFitPanel(items, [objc_getAssociatedObject(old, kPanelRoomKey) doubleValue]); }
// A menu that hangs from the bar (`anchor`: its title or icon in the host's space): its room is from its top (2 pt under the title) to the host's
// bottom less a pad.
MSBD_MENU_BAR_SHARED UIView *DMMakeBarMenuPanel(NSArray *items, UIView *host, CGRect anchor) {
    CGFloat room = DMMenuHostHeight(host) - (CGRectGetMaxY(anchor) + 2.0) - kPanelPad;
    return DMMakeFitPanel(items, room);
}

static UIButton *DMDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = frame;
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:17.0 weight:bold ? UIFontWeightSemibold : UIFontWeightRegular];
    [b setTitleColor:color forState:UIControlStateNormal];
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { action(); }]
        forControlEvents:UIControlEventTouchUpInside];
    return b;
}

static void DMShowConfirm(UIView *host, NSString *title, NSString *message,
                          NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) {
    UIControl *o = DMMakeOverlay(host, 0.30);   // dim; tapping outside does nothing on purpose

    const CGFloat W = 280.0, pad = 20.0, buttonH = 46.0;
    UILabel *t = [UILabel new];
    t.text = title;
    t.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    t.textColor = [UIColor labelColor];
    t.textAlignment = NSTextAlignmentCenter;
    t.numberOfLines = 0;
    t.accessibilityTraits = UIAccessibilityTraitHeader;   // (read first when the dialog opens; escape = Cancel -- 1.3.7, audit M-3)
    UILabel *m = [UILabel new];
    m.text = message;
    m.font = [UIFont systemFontOfSize:13.0];
    m.textColor = [UIColor secondaryLabelColor];
    m.textAlignment = NSTextAlignmentCenter;
    m.numberOfLines = 0;

    CGSize ts = [t sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)];
    CGSize ms = [m sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)];
    CGFloat y = 20.0;
    t.frame = CGRectMake(pad, y, W - 2 * pad, ts.height);   y += ts.height + 6.0;
    m.frame = CGRectMake(pad, y, W - 2 * pad, ms.height);   y += ms.height + 20.0;
    CGFloat H = y + buttonH;

    UIVisualEffectView *box = DMMakeBlur(14.0);
    box.frame = CGRectMake(0, 0, W, H);
    box.center = CGPointMake(CGRectGetMidX(o.bounds), CGRectGetMidY(o.bounds));
    box.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
                           UIViewAutoresizingFlexibleTopMargin  | UIViewAutoresizingFlexibleBottomMargin;
    [box.contentView addSubview:t];
    [box.contentView addSubview:m];

    UIView *hLine = [[UIView alloc] initWithFrame:CGRectMake(0, y, W, 0.5)];
    hLine.backgroundColor = [UIColor separatorColor];
    UIView *vLine = [[UIView alloc] initWithFrame:CGRectMake(W / 2.0, y, 0.5, buttonH)];
    vLine.backgroundColor = [UIColor separatorColor];
    [box.contentView addSubview:hLine];
    [box.contentView addSubview:vLine];

    UIColor *confirmColor = destructive ? [UIColor systemRedColor] : [UIColor systemBlueColor];
    [box.contentView addSubview:DMDialogButton(@"Cancel", NO, [UIColor systemBlueColor],
        CGRectMake(0, y, W / 2.0, buttonH), ^{ DMCloseOverlay(); })];
    [box.contentView addSubview:DMDialogButton(confirmTitle, YES, confirmColor,
        CGRectMake(W / 2.0, y, W / 2.0, buttonH), ^{
            DMCloseOverlay();
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), confirm);
        })];

    [o addSubview:box];
    box.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ box.alpha = 1.0; }];
    DMLog([NSString stringWithFormat:@"[dialog] shown \"%@\"", title]);
}

// ---- About <App> ----
MSBD_MENU_BAR_SHARED id DMProxyForBundle(NSString *bundleID) {
    Class proxyClass = objc_getClass("LSApplicationProxy");
    SEL sel = NSSelectorFromString(@"applicationProxyForIdentifier:");
    return [proxyClass respondsToSelector:sel] ? ((id (*)(id, SEL, id))objc_msgSend)(proxyClass, sel, bundleID) : nil;
}


// Open (or close) Spotlight search. Lynx sends the Home Screen swipe-down to the App Library, so
// Spotlight needs its own way in. -[SpringBoard _toggleSearch] exists on 15.6.1 and presents the
// Spotlight overlay from the Home Screen or over an app.
MSBD_MENU_BAR_SHARED void DMOpenSpotlight(void) {
    if (DMGARefuses(@"Spotlight")) return;
    {   // never over the Lock Screen or the Cover Sheet (the icon is hidden there; this also covers a tap that lands during the change)
        id lm = DMSBManager("SBLockScreenManager");
        id csm = DMSBManager("SBCoverSheetPresentationManager");
        BOOL cover = [csm respondsToSelector:NSSelectorFromString(@"isVisible")] && ((BOOL (*)(id, SEL))objc_msgSend)(csm, NSSelectorFromString(@"isVisible"));
        if (DMLockUp(lm) || cover) { DMLog(@"[spotlight] the Lock Screen or Cover Sheet is up: not opened"); return; }
    }
    SpringBoard *sb = (SpringBoard *)[UIApplication sharedApplication];
    SEL toggle = NSSelectorFromString(@"_toggleSearch");
    if ([sb respondsToSelector:toggle]) {
        DMLog(@"[spotlight] toggling via -[SpringBoard _toggleSearch]");
        ((void (*)(id, SEL))objc_msgSend)(sb, toggle);
    } else {
        DMLog(@"[spotlight] -[SpringBoard _toggleSearch] is missing");
    }
}

// Close the menu, then run the action a moment later so the menu is gone first. A row made for our own Control Center's page closes Control
// Center instead, and its action runs once Apple's dismissal is done (gDMRowsHost while its builder runs: CCTiles.h DMCCTRows).
// (a row of the bar's menus picked by a finger or a click: it blinks first -- off, on -- with the menu no longer taking touches, then the menu
// closes as below; the menu fades out with the row lit)
static void DMRowBlinkThenClose(DMRow *row, dispatch_block_t action) {
    UIView *o = gOverlay;
    // (our menu windows keep every touch meanwhile, DMMenuWindowHitTest. A menu in another window -- a banner's -- has to do that itself: without its
    //  touches a second click fell through it to what is behind. So it keeps them, on a view over its rows where nothing acts, 1.9.5.3)
    if (class_getMethodImplementation(object_getClass(o.window), @selector(hitTest:withEvent:)) == (IMP)DMMenuWindowHitTest) o.userInteractionEnabled = NO;
    else { UIView *still = [[UIView alloc] initWithFrame:o.bounds]; [o addSubview:still]; }
    gDMBlinkFrom = o;
    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;   // (an app's own menu still on its way is not wanted any more)
    [row msbd_setBlink:kMSBDRowLookOff];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDMenuBlinkOff * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [row msbd_setBlink:kMSBDRowLookOn];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDMenuBlinkOn * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (gDMBlinkFrom == o) gDMBlinkFrom = nil;
            if (gOverlay == o) DMCloseOverlay();   // (closed meanwhile -- the screen off, a switcher: the pick still runs, as it did; a menu opened and picked from meanwhile blinks on, 682)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), action);
        });
    });
}
MSBD_MENU_BAR_SHARED dispatch_block_t DMCloseThen(dispatch_block_t action) {
    if (gDMRowsHost != kDMRowsHostMenu) return DMCCTCloseThen(action);
    return ^{
        DMRow *row = gDMRowFiring;
        if (MSBDMenuBlinks(row != nil, YES, gOverlay != nil && [row isDescendantOfView:gOverlay], MSBReduceMotion())) { DMRowBlinkThenClose(row, action); return; }
        DMCloseOverlay();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), action);
    };
}

MSBD_MENU_BAR_SHARED void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton);   // defined below
// A title tapped while a menu is open: its own menu closes (like before); another title's menu takes over at once (like macOS). Returns YES when
// nothing more is to be done. (In portrait on the iPad 2 a tap on a title reached the status bar's own button instead of our catch-all, and the
// button only closed the open menu: switching took two taps.)
// (gOverlayTitle: the title or status item whose menu is open, with gOverlay above)
// (1.8.7: every menu's opener asks this first, before it makes its rows: the menu takes the size of the bar the title is on -- DMMenuSizeTake)
// (1.8.9.8, 167: the same switch as the pointer's and the catch-all's (DMMenuSwitchBegin / End), its end once this opener has presented the
//  next menu. After a respring a finger's tap on a title reached the status bar's own button (log of an iPadOS 15.6.1 iPad Pro, and no
//  animation in taps on iPadOS 16.7 and 17.5), so this is a usual path for taps, and it still removed the open menu at once.)
static BOOL gDMSwitchEndPending = NO;   // (a switch begun by a title's own button, its end not yet done)
MSBD_MENU_BAR_SHARED BOOL DMTitleTapWithMenuOpen(UIButton *btn) {
    if (DMMenuBlinking()) return YES;   // (its command is on its way)
    if (gOverlay) {
        UIButton *cur = gOverlayTitle;
        if (!cur || cur == btn || !btn) { DMCloseOverlay(); return YES; }
        DMLog(@"[menu] another title tapped while a menu is open: switching menus");
        DMMenuSwitchBegin();
        gDMSwitchEndPending = YES;   // (ended by the opener once its menu and highlight are there: DMMenuSwitchEndPending)
        dispatch_async(dispatch_get_main_queue(), ^{ DMMenuSwitchEndPending(); });   // (an opener that does not: its status item's menu)
    }
    DMMenuSizeTake(btn);
    return NO;
}
// The end of a switch begun by a title's own button (DMTitleTapWithMenuOpen), asked by the menu openers that show a highlight (DMPresentMenu, the
// Apple menu) as their last step: the slide (and style 2's fade in) starts in the same frame as the next menu. Ended only on the next turn of
// the main queue, a frame came between at times (iPadOS 17.5, a capture at 74 per second: the highlight at the new title first, then back and sliding).
MSBD_MENU_BAR_SHARED void DMMenuSwitchEndPending(void) {
    if (!gDMSwitchEndPending) return;
    gDMSwitchEndPending = NO;
    DMMenuSwitchEnd();
}
// The same for one of the app's own menus (1.8.9.8, 167; DMOpenAppOwnMenu), which opens only once the app has answered (or 0.3 s on): with
// another menu open, that menu is KEPT (*keptOut) until the new one is ready, and the switch (DMMenuSwitchBegin / End) happens as the new one
// is presented. Removed at once as before, the screen showed no menu at all in between (a 17.5 capture: Edit to an app's View, one frame with
// no menu, 28-64 ms). DMMenuSwitchKeptStill: the kept menu is still the open one and this title still the one on its way (a close, a removal,
// another title or the pointer back on the kept one's title ends the wait: then nothing opens).
MSBD_MENU_BAR_SHARED BOOL DMTitleTapWithMenuOpenKeep(UIButton *btn, UIView **keptOut) {
    *keptOut = nil;
    if (DMMenuBlinking()) return YES;
    if (gOverlay) {
        UIButton *cur = gOverlayTitle;
        if (!cur || cur == btn || !btn) { DMCloseOverlay(); return YES; }
        DMLog(@"[menu] another title while a menu is open: the app's own menu, the open one kept until it is ready");
        *keptOut = gOverlay;
        gDMSwitchKeptFrom = gOverlay; gDMSwitchKeptTitle = btn;
    }
    DMMenuSizeTake(btn);
    return NO;
}
MSBD_MENU_BAR_SHARED BOOL DMMenuSwitchKeptStill(UIView *kept, UIButton *btn) {
    return kept && btn && gOverlay == kept && gDMSwitchKeptFrom == kept && gDMSwitchKeptTitle == btn;
}

MSBD_MENU_BAR_SHARED void DMOpenMenu(UIButton *btn) {
    // (the Lock Screen and the Cover Sheet: shut, like every other menu -- DMPresentMenu. Opened there, it was under the Cover Sheet, unseen, and the
    //  tick closed it within half a second: only the logo's highlight flashed. 1.3.7, audit L-16. The Cover Sheet pulled down while unlocked counts
    //  too -- iPadOS 16 does not report it as locked --, as for the logo's "dimmed" and the hidden titles: logic test 6 Oct)
    { id lm = DMSBManager("SBLockScreenManager"); if (DMLockUp(lm) || DMCoverSheetShown()) { DMLog(@"[menu] the Lock Screen or Cover Sheet is up: Apple menu not opened"); return; } }
    if (DMGARefuses(@"Apple menu")) return;
    UIView *fg = btn.superview;
    UIView *host = DMHostFor(fg);
    if (!host) return;
    if (DMTitleTapWithMenuOpen(btn)) return;
    __weak UIScreen *menuScreen = DMIsExtMenuHost(host) ? DMExternalScreenOf(host) : nil;   // (1.8.7: the TV's bar -- its Mac Switcher and App Switcher are the TV's)

    // Built each time so "Force Quit" reflects the app in front right now: the one the menu bar names (DMForceQuitTargetApp; B69: the one THIS bar
    // names -- its own display's front, DMBarFrontOfTitle, which is DMForceQuitTargetApp's answer with the iPad alone).
    NSString *frontKey = nil; BOOL frontOther = NO;
    SBApplication *front = DMBarFrontOfTitle(btn, &frontKey, &frontOther);
    NSString *fqTitle = front ? [NSString stringWithFormat:@"Force Quit %@", [front displayName] ?: @"App"]
                              : @"Force Quit";
    NSArray *runningApps = DMUserRunningApps();   // the apps "Force Quit All Apps…" would quit

    // A newer MacStatusBar&Dock waiting in Sileo's or Zebra's downloaded package list: its own row, right under About This iPad, like a Mac's
    // "1 update" (nothing is fetched by us: common/UpdateCheck.h). Only while there is one.
    NSString *installedVersion = MSBDPackageVersionNoWait(MSBD_PACKAGE_ID);   // (never reads dpkg's status file here: cached, refreshed off the main thread)
#if DEBUG
    {   // (debug /tmp/msb-fake-installed: the version written there counts as installed, to see the row without an older package)
        NSString *fake = [[NSString stringWithContentsOfFile:@"/tmp/msb-fake-installed" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (fake.length) installedVersion = fake;
    }
#endif
    NSString *update = MSBDUpdateAvailable(installedVersion);
    DMLog([NSString stringWithFormat:@"[update] installed %@ (%lu list files) -> %@", installedVersion, (unsigned long)MSBDRepoListFiles().count, update ?: @"no update"]);   // (the lists are read only when they change: MSBDUpdateAvailable)
    NSString *managerID = nil;
    NSURL *updateURL = update ? MSBDPackageManagerURL(^BOOL(NSString *bid) {
        return ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), bid) != nil;
    }, &managerID) : nil;
    NSMutableArray *updateRows = [NSMutableArray array];
    if (update && updateURL) {
        DM_FEATURE_MARK("apple-menu-update");
        [updateRows addObject:[[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Update Available (%@)…", update] enabled:YES handler:DMCloseThen(^{
            // (a package manager started by the link drops it while it starts up -- Sileo opened on Featured: once it runs, the link again)
            id mgrApp = ((id (*)(id, SEL, id))objc_msgSend)(DMCall(objc_getClass("SBApplicationController"), @"sharedInstance"), NSSelectorFromString(@"applicationWithBundleIdentifier:"), managerID);
            BOOL running = [mgrApp respondsToSelector:NSSelectorFromString(@"isRunning")] && ((BOOL (*)(id, SEL))objc_msgSend)(mgrApp, NSSelectorFromString(@"isRunning"));
            [[UIApplication sharedApplication] openURL:updateURL options:@{} completionHandler:nil];
            if (!running) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [[UIApplication sharedApplication] openURL:updateURL options:@{} completionHandler:nil];
            });
        })]];
    }
    NSArray *items = [@[
        [[DMRow alloc] initWithTitle:@"About This iPad" enabled:YES handler:^{ DMShowAbout(host); }]] arrayByAddingObjectsFromArray:[updateRows arrayByAddingObjectsFromArray:@[
        [NSNull null],
        [[DMRow alloc] initWithTitle:@"App Store…" enabled:YES handler:DMCloseThen(^{ DMAppStoreUpdates(); })],
        [NSNull null],
        [[DMRow alloc] initWithTitle:fqTitle enabled:(front != nil)
                             handler:DMCloseThen(^{ if (front && frontOther && frontKey.length) DMBarFrontInUseBarAction(frontKey); if (front) DMForceQuit(front); })],   // (B81: another display's bar -- the display in use stays)
        [[DMRow alloc] initWithTitle:@"Force Quit Apps…" enabled:YES handler:^{ DMShowForceQuitList(host); }],
        [[DMRow alloc] initWithTitle:@"Force Quit All Apps…" enabled:(runningApps.count > 0) handler:^{
            DMShowConfirm(host, runningApps.count == 1 ? @"Force quit the open app?" : [NSString stringWithFormat:@"Force quit all %lu apps?", (unsigned long)runningApps.count],
                          @"Every open app will be quit at once, and anything you have not saved in them will be lost.",
                          @"Force Quit All", YES, ^{ DMForceQuitAll(); });
        }],
        [NSNull null]]]];
#if MSBD_EXT15
    if (gMSWOn && DM_EXT15 && MSBExt15IsTVView(btn))   // (the iPadOS 15 TV desktop's bar: its own overview; the App Switcher would open on the iPad)
        items = [items arrayByAddingObjectsFromArray:@[[[DMRow alloc] initWithTitle:@"Mac Switcher" enabled:YES handler:DMCloseThen(^{ MSBExt15MacSwitcherAsked(@"Apple menu"); })], [NSNull null]]];
    else
#endif
    if (gMSWOn) {   // Mac Switcher (MacSwitcher.h): our Mission Control, and iPadOS's own App Switcher, which it will replace, kept reachable
        items = [items arrayByAddingObjectsFromArray:@[
            [[DMRow alloc] initWithTitle:@"Mac Switcher" enabled:YES handler:DMCloseThen(^{ DMMSWOpenOn(menuScreen, menuScreen ? @"the TV's Apple menu" : @"Apple menu"); })],   // (1.8.7: on the display the menu is on)
            [[DMRow alloc] initWithTitle:@"Show App Switcher" enabled:DMMSWAppSwitcherAvailableOn(menuScreen) handler:DMCloseThen(^{ DMMSWShowAppSwitcherOn(menuScreen); })],   // (1.8.7: the TV's on its bar)
            [NSNull null]]];
    }
    items = [items arrayByAddingObjectsFromArray:@[
        [[DMRow alloc] initWithTitle:@"Respring…" enabled:YES handler:^{
            if (DMRespringNeedsVPNWarning()) { DMCloseThen(^{ DMRespringChecked(); })(); return; }   // (the menu closes; the VPN warning instead of the usual question)
            DMShowConfirm(host, @"Respring?", @"SpringBoard will restart and your tweaks will reload.",
                          @"Respring", NO, ^{ DMRespringChecked(); });
        }],
        [[DMRow alloc] initWithTitle:@"Safe Mode…" enabled:YES handler:^{
            DMShowConfirm(host, @"Enter Safe Mode?",
                          @"SpringBoard will restart with all tweaks turned off until you exit Safe Mode.",
                          @"Enter Safe Mode", YES, ^{ DMEnterSafeMode(); });
        }],
        [NSNull null],
        [[DMRow alloc] initWithTitle:@"Lock Screen" enabled:YES handler:DMCloseThen(^{ DMLock(); })],
        [[DMRow alloc] initWithTitle:@"Sleep" enabled:YES handler:DMCloseThen(^{ DMSleep(); })],
        [[DMRow alloc] initWithTitle:@"Shut Down…" enabled:YES handler:^{
            DMShowConfirm(host, @"Shut down this iPad?", DMJailbreakAfterRestart(),   // (names the jailbreak in use: DMJailbreakInfo, 1.4.3 S-4)
                          @"Shut Down", YES, ^{ DMShutDown(); });
        }],
    ]];

    UIControl *o = DMMakeOverlayFor(host, 0.0, YES);   // (a menu: the app keeps the keyboard, DMMenuKeysBegin)
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }]
        forControlEvents:UIControlEventTouchUpInside];
    DMAttachMenuHover(o, fg, host, btn);

    CGRect anchor = DMConvertToHost(fg, btn.frame, host);
    UIView *panel = DMMakeBarMenuPanel(items, host, anchor);
    CGRect pf = panel.frame;
    pf.origin = CGPointMake(DMMenuOriginX(fg, host, anchor, pf.size.width), CGRectGetMaxY(anchor) + 2.0);
    panel.frame = pf;
    [o addSubview:panel];
    DMAXMenuPanel(panel, @"Apple");

    gPill = objc_getAssociatedObject(fg, kPillKey);
    gPill.backgroundColor = [[(UILabel *)objc_getAssociatedObject(fg, kLogoKey) textColor] colorWithAlphaComponent:0.25];
    gPill.hidden = NO;

    DMLogMenuGeometry(@"Apple", fg, btn, host, panel);
    if (MSBDMenuOpenFade() > 0.0) {   // (a menu is there at once, as a Mac's; the move held: the old fade in)
        panel.alpha = 0.0;
        [UIView animateWithDuration:MSBDMenuOpenFade() animations:^{ panel.alpha = 1.0; }];
    }
    NSMutableString *chain = [NSMutableString string];
    for (UIView *v = fg; v; v = v.superview) {
        [chain appendFormat:@"%@ f=%@ t=%@ | ", NSStringFromClass([v class]), NSStringFromCGRect(v.frame),
            NSStringFromCGAffineTransform(v.transform)];
    }
    DMLog([NSString stringWithFormat:@"[menu] opened panel=%@ anchor=%@ btn=%@", NSStringFromCGRect(pf),
           NSStringFromCGRect(anchor), NSStringFromCGRect(btn.frame)]);
    DMLog([NSString stringWithFormat:@"[menu] window bounds=%@ frame=%@ t=%@ screen=%@ style=%ld",
           NSStringFromCGRect(host.bounds), NSStringFromCGRect(host.frame), NSStringFromCGAffineTransform(host.transform),
           NSStringFromCGRect([UIScreen mainScreen].bounds), (long)host.traitCollection.userInterfaceStyle]);
    DMLog([NSString stringWithFormat:@"[menu] chain: %@", chain]);
    DMMenuSwitchEndPending();   // (a switch from another title's own button ends here, in this frame)
}





// ---- from one open menu to the next (1.8.9.8, 167) ----
// 1.8.9.7 removed the open menu and opened the next in the same frame, the title's highlight jumping across (an iPadOS 18.5 iPad Pro, 120 Hz capture: no
// blank frame, no two menus at once) -- KT: abrupt. Now (common/MenuFeel.h MSBDMenuSwitchFor) the next menu still comes at once, the one going
// away fades out under it (DMCloseOverlay over the switch's time; an older one still fading goes at once: never more than two menus), and the
// highlight slides from the old title to the new one. Reduce Motion: at once, as before. A title that opens no menu (the Lock Screen, a guided
// access refusal): the old one fades out alone and its window goes with it (DMCloseOverlay's end). Debug builds: /tmp/msb-menuswitch
// "<style> [ms]" (KT's A/B: 0 at once as 1.8.9.7, 1 the old menu fades under the new one and the highlight slides, 2 both fade and it slides,
// 3 the old fades and the highlight jumps; ms 0-250, 80 if not given).
static __weak UIView *gDMSwitchGhost = nil;    // (the menu fading out under the next one)
static __weak UIView *gDMSwitchFrom = nil;     // (the overlay the switch began from)
static __weak UIView *gDMSwitchFromBar = nil;  // (the bar view the highlight starts in)
static CGRect gDMSwitchFromRect;
static MSBDMenuSwitchTimes gDMSwitchTimes;
static MSBDMenuSwitchTimes DMMenuSwitchTimesNow(void) {
    int style = MSBD_MENU_SWITCH_STYLE, ms = kMSBDMenuSwitchMs;
#if DEBUG
    NSString *ab = [[NSString stringWithContentsOfFile:@"/tmp/msb-menuswitch" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (ab.length) {
        NSArray<NSString *> *w = [ab componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        style = [w[0] intValue];
        if (w.count > 1) ms = [w[1] intValue];
        DMLog([NSString stringWithFormat:@"[switch] A/B: style %d, %d ms", style, ms]);
    }
#endif
    return MSBDMenuSwitchFor(style, ms, MSBReduceMotion());
}
// Instead of DMRemoveOverlayNow before the next menu opens (with a menu open: the pointer onto another title, a touch on one; an app's own menu:
// when it is presented, DMOpenAppOwnMenu).
MSBD_MENU_BAR_SHARED void DMMenuSwitchBegin(void) {
    UIView *o = gOverlay;
    gDMSwitchTimes = DMMenuSwitchTimesNow();
    gDMSwitchFrom = o;
    gDMSwitchFromBar = nil;
    if (!o || gDMSwitchTimes.oldFade <= 0.0) { DMRemoveOverlayNow(); return; }
    UIView *pill = gPill, *slide = gDMSwitchSlider;
    if (gDMSwitchTimes.slide > 0.0 && slide.superview) {   // (a slide still on its way: the next one starts where it is)
        CALayer *now = slide.layer.presentationLayer ?: slide.layer;
        gDMSwitchFromBar = slide.superview; gDMSwitchFromRect = now.frame;
    } else if (gDMSwitchTimes.slide > 0.0 && pill.superview && !pill.hidden) {
        gDMSwitchFromBar = pill.superview; gDMSwitchFromRect = pill.frame;
    }
    UIView *older = gDMSwitchGhost;
    if (older && older != o) { [older.layer removeAllAnimations]; [older removeFromSuperview]; }
    gDMSwitchGhost = o;
    gDMCloseSecs = gDMSwitchTimes.oldFade;
    DMCloseOverlay();
    gDMCloseSecs = 0.12;
}
// After the next menu's opener: the new menu fades in (style 2), the highlight slides to its title.
MSBD_MENU_BAR_SHARED void DMMenuSwitchEnd(void) {
    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;
    UIView *o = gOverlay, *bar = gDMSwitchFromBar, *pill = gPill;
    MSBDMenuSwitchTimes t = gDMSwitchTimes;
    gDMSwitchFromBar = nil;
    if (!o || o == gDMSwitchFrom) return;   // (no menu opened: the old one fades out alone)
    if (t.newFade > 0.0) for (UIView *v in o.subviews) {
        if (v.hidden || v.alpha < 1.0) continue;
        v.alpha = 0.0;
        [UIView animateWithDuration:t.newFade delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction animations:^{ v.alpha = 1.0; } completion:nil];
    }
    if (t.slide <= 0.0 || !bar || !pill || pill.hidden || pill.superview != bar || CGRectEqualToRect(gDMSwitchFromRect, pill.frame)) return;
    DMMenuSlideStop();
    UIView *s = [[UIView alloc] initWithFrame:gDMSwitchFromRect];
    s.userInteractionEnabled = NO;
    s.backgroundColor = pill.backgroundColor;
    s.layer.cornerRadius = pill.layer.cornerRadius;
    s.layer.cornerCurve = pill.layer.cornerCurve;
    [bar insertSubview:s aboveSubview:pill];
    gDMSwitchSlider = s;
    pill.hidden = YES;
    CGRect to = pill.frame;
    __weak UIView *weakS = s, *weakPill = pill;
    [UIView animateWithDuration:t.slide delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ s.frame = to; }
                     completion:^(BOOL finished) {
        UIView *sv = weakS, *p = weakPill;
        if (!sv || sv != gDMSwitchSlider) return;   // (closed or switched again meanwhile: DMMenuSlideStop)
        gDMSwitchSlider = nil;
        [sv removeFromSuperview];
        if (p && p == gPill && gOverlay) p.hidden = NO;
    }];
}

// ---- menu-bar hover switching, like macOS ----
// While one of the left-hand menus is open, moving the pointer onto another left-hand title opens that
// title's menu straight away, without a click. (The right-hand side of the bar is left as it was.)
@interface DMHoverHandler : NSObject
@property (nonatomic, copy) void (^block)(UIHoverGestureRecognizer *);
- (void)hover:(UIHoverGestureRecognizer *)g;
@end
@implementation DMHoverHandler
- (void)hover:(UIHoverGestureRecognizer *)g { if (self.block) self.block(g); }
@end

// One of the app's own menus with a menu open: the open one stays until the new one is ready (DMTitleTapWithMenuOpenKeep), so no begin / end here.
static BOOL DMMenuSwitchKeepsOld(UIButton *b) { return gOverlay != nil && DMAMSlotOf(b) >= 0; }
static void DMOpenMenuForButton(UIButton *b) {
    UIView *fg = b.superview;
    if (b == objc_getAssociatedObject(fg, kButtonKey)) DMOpenMenu(b);
    else if (b == objc_getAssociatedObject(fg, kAppButtonKey)) DMOpenAppMenu(b);
    else if (b == objc_getAssociatedObject(fg, kEditButtonKey)) DMOpenEditMenu(b);
    else if (b == objc_getAssociatedObject(fg, kGoButtonKey)) DMOpenGoMenu(b);
    else if (b == objc_getAssociatedObject(fg, kWinButtonKey)) DMOpenWindowMenu(b);
    else if (b == objc_getAssociatedObject(fg, kDispButtonKey)) DMDispMenuOpen(b);
    else if (b == objc_getAssociatedObject(fg, kAudioButtonKey)) DMOpenAudioMenu(b);
    else if (b == objc_getAssociatedObject(fg, kFileButtonKey)) DMOpenFinderFileMenu(b);
    else if (b == objc_getAssociatedObject(fg, kViewButtonKey)) { if (DMFinderNamedInBar()) DMOpenFinderViewMenu(b); else DMFinderDesktopViewMenuOpen(b); }
    else if (DMAMSlotOf(b) >= 0) DMOpenAppOwnMenu(b);   // (one of the app's own menus: AppMenus.h)
}

// A finger (or a click) on another title while a menu is open opens that title's menu at once, like macOS; before, the catch-all took the tap and
// only closed the open menu, so switching took two taps (menu stress test, iPad 2). Only touches that land on another title are taken; every
// other touch reaches the catch-all as before (a tap outside closes, the same title closes).
@interface DMTitleTapSwitch : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *fg, *host;
@property (nonatomic, weak) UIButton *current;
- (UIButton *)titleAt:(CGPoint)p;
- (void)tapped:(UITapGestureRecognizer *)g;
@end
@implementation DMTitleTapSwitch
- (UIButton *)titleAt:(CGPoint)p {
    UIView *fg = self.fg, *host = self.host;
    if (!fg || !host) return nil;
    const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kVPNButtonKey, kWiFiButtonKey,
                           kAirPodsButtonKey, kBattButtonKey, kCCButtonKey, DM_AM_BUTTONS };   // (the Control Center icon too: like a Mac's, a click on it with a menu open opens Control Center)
    for (unsigned i = 0; i < sizeof(keys) / sizeof(keys[0]); i++) {
        UIButton *b = objc_getAssociatedObject(fg, keys[i]);
        if (!b || b.hidden || b == self.current || b.frame.size.width < 1.0) continue;
        if (CGRectContainsPoint(DMConvertToHost(fg, b.frame, host), p)) return b;
    }
    for (DMLAPill *pill in (NSArray *)objc_getAssociatedObject(fg, kLAPillsKey))   // (a Live Activity's pill: its card, 1.8.4)
        if (!pill.hidden && pill != self.current && CGRectContainsPoint(DMConvertToHost(fg, pill.frame, host), p)) return pill;
    return nil;
}
// Acted on at touch-down, like a mouse-down on a macOS menu title: at the top edge a touch's end is not reliably delivered to our window (iPad 2,
// portrait: the touch began on the catch-all, its end arrived with no view, so neither the catch-all nor a tap recognizer ever fired). The touch
// itself is then left alone.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    CGPoint p = [touch locationInView:self.host];
    UIButton *b = [self titleAt:p];
    UIButton *cur = self.current;
    UIView *fg = self.fg, *host = self.host;
    BOOL onCurrent = !b && cur && fg && host && CGRectContainsPoint(DMConvertToHost(fg, cur.frame, host), p);
    if (b && [g.view isKindOfClass:[DMOverlayControl class]]) ((DMOverlayControl *)g.view).switchTouch = touch;   // (its lift is not a tap outside)
    __weak UIView *under = gOverlay;
    if (b) dispatch_async(dispatch_get_main_queue(), ^{
        UIView *bfg = b.superview;
        if (!bfg || DMMenuBlinking() || (under && gOverlay != under)) return;   // (a row of the open menu was picked in the same moment: its command runs, no other menu opens under it, 682)
        DMLog(@"[menu] touch on another title: switching menus");
        BOOL keep = DMMenuSwitchKeepsOld(b);
        if (!keep) DMMenuSwitchBegin();
        if (b == objc_getAssociatedObject(bfg, kSSHButtonKey)) DMOpenSSHMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kVPNButtonKey)) DMOpenVPNMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kWiFiButtonKey)) DMOpenWiFiMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kBattButtonKey)) DMOpenBatteryMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
        else if (b == objc_getAssociatedObject(bfg, kCCButtonKey)) DMBattOpenControlCenter(b);
        else if ([b isKindOfClass:[DMLAPill class]]) DMLAOpenCard((DMLAPill *)b);
        else DMOpenMenuForButton(b);
        if (!keep) DMMenuSwitchEnd();
    });
    else if (onCurrent) {
        UIView *o = gOverlay;
        dispatch_async(dispatch_get_main_queue(), ^{ if (gOverlay != o) return; DMLog(@"[menu] touch on its own title: closed"); DMCloseOverlay(); });   // (that menu, not one opened since)
    }
    return NO;
}
- (void)tapped:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    UIButton *b = [self titleAt:[g locationInView:self.host]];
    if (!b) return;
    UIView *fg = b.superview;
    DMLog(@"[menu] tap on another title: switching menus");
    BOOL keep = DMMenuSwitchKeepsOld(b);
    if (!keep) DMMenuSwitchBegin();
    if (b == objc_getAssociatedObject(fg, kSSHButtonKey)) DMOpenSSHMenu(b);
    else if (b == objc_getAssociatedObject(fg, kVPNButtonKey)) DMOpenVPNMenu(b);
    else if (b == objc_getAssociatedObject(fg, kWiFiButtonKey)) DMOpenWiFiMenu(b);
    else if (b == objc_getAssociatedObject(fg, kBattButtonKey)) DMOpenBatteryMenu(b);
    else if (b == objc_getAssociatedObject(fg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
    else if (b == objc_getAssociatedObject(fg, kCCButtonKey)) DMBattOpenControlCenter(b);
    else if ([b isKindOfClass:[DMLAPill class]]) DMLAOpenCard((DMLAPill *)b);
    else DMOpenMenuForButton(b);
    if (!keep) DMMenuSwitchEnd();
}
@end
static const void *kTitleTapKey = &kTitleTapKey;
// A title's menu or a status item's (the pointer moving onto it with a menu open: DMAttachMenuHover); Control Center's icon and the clock open
// panels, not menus, and are not reached this way.
static void DMOpenBarTitle(UIButton *b) {
    UIView *fg = b.superview;
    if (b == objc_getAssociatedObject(fg, kSSHButtonKey)) DMOpenSSHMenu(b);
    else if (b == objc_getAssociatedObject(fg, kVPNButtonKey)) DMOpenVPNMenu(b);
    else if (b == objc_getAssociatedObject(fg, kWiFiButtonKey)) DMOpenWiFiMenu(b);
    else if (b == objc_getAssociatedObject(fg, kBattButtonKey)) DMOpenBatteryMenu(b);
    else if (b == objc_getAssociatedObject(fg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
    else DMOpenMenuForButton(b);
}
MSBD_MENU_BAR_SHARED void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) {
    gOverlayTitle = currentButton;
    gOverlayTitleMenu = overlay;
    {
        DMTitleTapSwitch *sw = [DMTitleTapSwitch new];
        sw.fg = fg; sw.host = host; sw.current = currentButton;
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:sw action:@selector(tapped:)];
        tap.delegate = sw;
        [overlay addGestureRecognizer:tap];
        objc_setAssociatedObject(overlay, kTitleTapKey, sw, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    DMHoverHandler *handler = [DMHoverHandler new];
    __weak UIView *weakFg = fg, *weakHost = host;
    __weak UIButton *weakCurrent = currentButton;
    handler.block = ^(UIHoverGestureRecognizer *g) {
        if (g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged) return;
        UIView *fg = weakFg, *host = weakHost;
        if (!fg || !host) return;
        CGPoint p = [g locationInView:host];
#if MSBD_FEEL_FB01_SHIPPED   // (the status items' menus too, as a Mac's menu bar extras: the pointer moves across all of them)
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, kSSHButtonKey, kVPNButtonKey,
                               kWiFiButtonKey, kAirPodsButtonKey, kBattButtonKey, DM_AM_BUTTONS };
#else
        const void *keys[] = { kButtonKey, kAppButtonKey, kFileButtonKey, kEditButtonKey, kViewButtonKey, kGoButtonKey, kWinButtonKey, kDispButtonKey, kAudioButtonKey, DM_AM_BUTTONS };
#endif
        // (the titles' touch areas overlap: the open title keeps the pointer while it is on its own area, else the nearest title's middle wins --
        //  MSBDMenuHoverPick; before, the first other title under it, and the two menus swapped back and forth across the overlap)
        enum { kN = sizeof(keys) / sizeof(keys[0]) };
        MSBDTitleArea areas[kN];
        UIButton *titles[kN];
        int n = 0, cur = -1;
        UIButton *current = weakCurrent;
        for (unsigned i = 0; i < kN; i++) {
            UIButton *b = objc_getAssociatedObject(fg, keys[i]);
            if (!b || b.hidden) continue;
            CGRect r = DMConvertToHost(fg, b.frame, host);
            areas[n] = (MSBDTitleArea){ CGRectGetMinX(r), CGRectGetMinY(r), CGRectGetMaxX(r), CGRectGetMaxY(r) };
            if (b == current) cur = n;
            titles[n++] = b;
        }
        int pick = MSBDMenuHoverPick(p.x, p.y, areas, n, cur);
        if (pick >= 0) {
            UIButton *b = titles[pick];
            if (gOverlay && b == gDMSwitchKeptTitle && gDMSwitchKeptFrom == gOverlay) return;   // (its menu is on its way: asked once, not at every move)
            DMLog(@"[hover] pointer moved onto another title: switching menus");
            if (DMMenuSwitchKeepsOld(b)) { DMOpenBarTitle(b); return; }   // (an app's own menu: the open one stays until it is ready)
            DMMenuSwitchBegin();   // (the next menu at once; the old one fades out under it: DMMenuSwitchBegin)
            DMOpenBarTitle(b);
            DMMenuSwitchEnd();
        } else if (cur >= 0 && MSBDTitleAreaHas(areas[cur], p.x, p.y)) gDMSwitchKeptTitle = nil;   // (back on the open title: a menu on its way doesn't open)
    };
    [overlay addGestureRecognizer:[[UIHoverGestureRecognizer alloc] initWithTarget:handler action:@selector(hover:)]];
    objc_setAssociatedObject(overlay, kHoverHandlerKey, handler, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

#if MSBD_EXT15
// The iPadOS 15 TV desktop's cursor is the desktop's own picture: no hover ever reaches the menus' window there. Its moves over the TV's bar are told
// here (Ext15Desktop.m XCursorHover) and run the open menu's own hover, DMAttachMenuHover's, as the iPad's pointer does: the menu gives way to the
// one of the title under the cursor. That block asks its recognizer two things, whether it is over the menus' window and where: this answers both.
@interface MSBExt15CursorHover : NSObject
@property (nonatomic, assign) CGPoint at;   // (in the menus' window, the host of every menu on the TV: DMExtMenuWindowFor)
@end
@implementation MSBExt15CursorHover
- (UIGestureRecognizerState)state { return UIGestureRecognizerStateChanged; }
- (CGPoint)locationInView:(UIView *)v { return self.at; }
@end
void MSBExt15MenuHover(UIWindow *from, CGPoint p) {
    UIView *o = gOverlay;
    if (!o.window || !from || !MSBExt15IsTVView(o) || DMMenuBlinking()) return;
    DMHoverHandler *h = objc_getAssociatedObject(o, kHoverHandlerKey);
    if (![h isKindOfClass:[DMHoverHandler class]] || !h.block) return;
    MSBExt15CursorHover *g = [MSBExt15CursorHover new];
    g.at = [o.window convertPoint:p fromWindow:from];
    h.block((UIHoverGestureRecognizer *)(id)g);
}
// A menu of the TV's Dock (Ext15Desktop.m XDockRightClick): over the icon, its middle on the icon's, as a Mac's Dock shows it, with the bar's menus' own look,
// rows and closing. NO: nothing was opened.
BOOL MSBExt15MenuAbove(UIView *icon, NSArray *rows) {
    if (gOverlay || !icon.window || !rows.count) return NO;
    { id lm = DMSBManager("SBLockScreenManager"); if (DMLockUp(lm) || DMCoverSheetShown()) return NO; }   // (as every other menu: DMPresentMenu)
    if (DMGARefuses(@"menu")) return NO;
    UIView *host = DMHostFor(icon);
    if (!host || !DMIsExtMenuHost(host)) return NO;
    DMMenuSizeTakeHost(host);   // (its rows in the size of the bar on that display)
    NSMutableArray *items = [NSMutableArray array];
    for (id r in rows) {
        if (![r isKindOfClass:[NSDictionary class]]) { [items addObject:[NSNull null]]; continue; }
        DMRow *row = [[DMRow alloc] initWithTitle:r[@"title"] enabled:[r[@"on"] boolValue] handler:DMCloseThen(r[@"act"])];
        row.checked = [r[@"tick"] boolValue];
        [items addObject:row];
    }
    UIControl *o = DMMakeOverlayFor(host, 0.0, YES);
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];
    CGRect at = DMConvertToHost(icon.superview, icon.frame, host);   // (its frame: as large as the wave has it now)
    UIView *panel = DMMakeFitPanel(items, CGRectGetMinY(at) - 10.0 - kPanelPad);
    CGSize sz = panel.frame.size;
    CGFloat x = round(CGRectGetMidX(at) - sz.width / 2.0);
    panel.frame = CGRectMake(MAX(6.0, MIN(x, host.bounds.size.width - sz.width - 6.0)), round(CGRectGetMinY(at) - 10.0 - sz.height), sz.width, sz.height);
    [o addSubview:panel];
    DMAXMenuPanel(panel, icon.accessibilityLabel ?: @"Dock");
    if (MSBDMenuOpenFade() > 0.0) { panel.alpha = 0.0; [UIView animateWithDuration:MSBDMenuOpenFade() animations:^{ panel.alpha = 1.0; }]; }
    return YES;
}
#endif
// ===== end menu bar module sections =====
MSBD_INTERNAL BOOL MSBDMenu_DMAXActivateControl(UIControl *c) { return DMAXActivateControl(c); }
MSBD_INTERNAL void MSBDMenu_DMAXMenuPanel(UIView *panel, NSString *title) { DMAXMenuPanel(panel, title); }
MSBD_INTERNAL BOOL MSBDMenu_DMAXRunning(void) { return DMAXRunning(); }
MSBD_INTERNAL void MSBDMenu_DMAXScreenChanged(id element) { DMAXScreenChanged(element); }
MSBD_INTERNAL void MSBDMenu_DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) { DMAttachMenuHover(overlay, fg, host, currentButton); }
MSBD_INTERNAL BOOL MSBDMenu_DMCloseMenusForSwitcher(NSString *which) { return DMCloseMenusForSwitcher(which); }
MSBD_INTERNAL void MSBDMenu_DMCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL void MSBDMenu_DMCloseOverlaysForScreenOff(void) { DMCloseOverlaysForScreenOff(); }
MSBD_INTERNAL void MSBDMenu_DMOverlayStyleFollow(void) { DMOverlayStyleFollow(); }
// 1.8.9.9 (190-F6 fault 3): is a menu of the bar open (a title's or a status item's, not a dialog or question), and is it on the iPad's own screen?
// 0 none, 1 on the iPad's screen, 2 on another display. The watcher's tick closes the first kind when another app comes forward (OverlayClose.h).
MSBD_INTERNAL int MSBDMenu_DMBarMenuOpen(void) {
    UIView *o = gOverlay;
    if (!o || !gOverlayTitle || gOverlayTitleMenu != o) return 0;   // (a dialog or question opened after a menu: not a bar menu)
    UIScreen *s = o.window.screen;
    return (!s || s == [UIScreen mainScreen]) ? 1 : 2;
}
MSBD_INTERNAL dispatch_block_t MSBDMenu_DMCloseThen(dispatch_block_t action) { return DMCloseThen(action); }
MSBD_INTERNAL CGRect MSBDMenu_DMConvertToHost(UIView *view, CGRect rect, UIView *host) { return DMConvertToHost(view, rect, host); }
MSBD_INTERNAL void MSBDMenu_DMCreateMenuWindow(void) { DMCreateMenuWindow(); }
MSBD_INTERNAL UIButton *MSBDMenu_DMDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action) { return DMDialogButton(title, bold, color, frame, action); }
MSBD_INTERNAL UIWindow *MSBDMenu_DMExtMenuWindowFor(UIView *fg) { return DMExtMenuWindowFor(fg); }
MSBD_INTERNAL BOOL MSBDMenu_DMFocusLock18OK(void) { return DMFocusLock18OK(); }
MSBD_INTERNAL void MSBDMenu_DMForceLeftToRight(UIView *v, int depth) { DMForceLeftToRight(v, depth); }
MSBD_INTERNAL UIView *MSBDMenu_DMHostFor(UIView *fg) { return DMHostFor(fg); }
MSBD_INTERNAL void MSBDMenu_DMInstallOverlayEsc(void) { DMInstallOverlayEsc(); }
MSBD_INTERNAL BOOL MSBDMenu_DMIsMenuWindowHost(UIView *host) { return DMIsMenuWindowHost(host); }
MSBD_INTERNAL long MSBDMenu_DMLandscapeSide(void) { return DMLandscapeSide(); }
MSBD_INTERNAL UIView *MSBDMenu_DMMakeBarMenuPanel(NSArray *items, UIView *host, CGRect anchor) { return DMMakeBarMenuPanel(items, host, anchor); }
MSBD_INTERNAL UIVisualEffectView *MSBDMenu_DMMakeBlur(CGFloat radius) { return DMMakeBlur(radius); }
MSBD_INTERNAL UIView *MSBDMenu_DMMakeFitPanel(NSArray *items, CGFloat room) { return DMMakeFitPanel(items, room); }
MSBD_INTERNAL UIControl *MSBDMenu_DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return DMMakeOverlay(host, dimAlpha); }
MSBD_INTERNAL UIControl *MSBDMenu_DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) { return DMMakeOverlayFor(host, dimAlpha, menu); }
MSBD_INTERNAL UIView *MSBDMenu_DMMakePanelLike(NSArray *items, UIView *old) { return DMMakePanelLike(items, old); }
MSBD_INTERNAL UIColor *MSBDMenu_DMMenuDividerColor(void) { return DMMenuDividerColor(); }
MSBD_INTERNAL UIView *MSBDMenu_DMMenuHost(void) { return DMMenuHost(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuHostWidth(UIView *host) { return DMMenuHostWidth(host); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuHostHeight(UIView *host) { return DMMenuHostHeight(host); }
MSBD_INTERNAL void MSBDMenu_DMMenuKeyboardOrder(void) { DMMenuKeyboardOrder(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMMenuSepH(void) { return DMMenuSepH(); }
MSBD_INTERNAL BOOL MSBDMenu_DMMenusOfOursShown(void) { return DMMenusOfOursShown(); }
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenMenu(UIButton *btn) { DMOpenMenu(btn); }
#endif
#if DEBUG
MSBD_INTERNAL void MSBDMenu_DMOpenMenuForButton(UIButton *b) { DMOpenMenuForButton(b); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMOverlayEscape(UIWindow *inWindow) { return DMOverlayEscape(inWindow); }
MSBD_INTERNAL CGFloat MSBDMenu_DMPanelItemHeight(id it) { return DMPanelItemHeight(it); }
MSBD_INTERNAL id MSBDMenu_DMProxyForBundle(NSString *bundleID) { return DMProxyForBundle(bundleID); }
MSBD_INTERNAL long MSBDMenu_DMRealInterfaceOrientation(void) { return DMRealInterfaceOrientation(); }
MSBD_INTERNAL void MSBDMenu_DMRemoveOverlayNow(void) { DMRemoveOverlayNow(); }
MSBD_INTERNAL BOOL MSBDMenu_DMRowsHostLocked(void) { return DMRowsHostLocked(); }
MSBD_INTERNAL void MSBDMenu_DMShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) { DMShowConfirm(host, title, message, confirmTitle, destructive, confirm); }
MSBD_INTERNAL id MSBDMenu_DMSpringBoardFocusLock(UIWindow *w, NSString *why) { return DMSpringBoardFocusLock(w, why); }
MSBD_INTERNAL void MSBDMenu_DMSwitcherEnvCloseMenus(long long mode) { DMSwitcherEnvCloseMenus(mode); }
MSBD_INTERNAL UIUserInterfaceStyle MSBDMenu_DMSystemInterfaceStyle(void) { return DMSystemInterfaceStyle(); }
#if DEBUG
MSBD_INTERNAL CGRect MSBDMenu_DMTitleRectOnScreen(UIView *view, CGRect rect) { return DMTitleRectOnScreen(view, rect); }
#endif
MSBD_INTERNAL BOOL MSBDMenu_DMTitleTapWithMenuOpen(UIButton *btn) { return DMTitleTapWithMenuOpen(btn); }
MSBD_INTERNAL __typeof__(gDMMenuScrollTurn) *MSBDMenu_gDMMenuScrollTurn_ref(void) { return &gDMMenuScrollTurn; }
MSBD_INTERNAL __typeof__(gDMRowsHost) *MSBDMenu_gDMRowsHost_ref(void) { return &gDMRowsHost; }
#if DEBUG
MSBD_INTERNAL __typeof__(gDebugStyle) *MSBDMenu_gDebugStyle_ref(void) { return &gDebugStyle; }
#endif
MSBD_INTERNAL __typeof__(gKbLowered) *MSBDMenu_gKbLowered_ref(void) { return &gKbLowered; }
MSBD_INTERNAL __typeof__(gLastConfidentLandscapeOrientation) *MSBDMenu_gLastConfidentLandscapeOrientation_ref(void) { return &gLastConfidentLandscapeOrientation; }
MSBD_INTERNAL __typeof__(gMenuBuiltForScreen) *MSBDMenu_gMenuBuiltForScreen_ref(void) { return &gMenuBuiltForScreen; }
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuCheckFail) *MSBDMenu_gMenuCheckFail_ref(void) { return &gMenuCheckFail; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuCheckPass) *MSBDMenu_gMenuCheckPass_ref(void) { return &gMenuCheckPass; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuKeysApp) *MSBDMenu_gMenuKeysApp_ref(void) { return &gMenuKeysApp; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuKeysInApp) *MSBDMenu_gMenuKeysInApp_ref(void) { return &gMenuKeysInApp; }
#endif
#if DEBUG
MSBD_INTERNAL __typeof__(gMenuKeysRenew) *MSBDMenu_gMenuKeysRenew_ref(void) { return &gMenuKeysRenew; }
#endif
MSBD_INTERNAL __typeof__(gMenuRotator) *MSBDMenu_gMenuRotator_ref(void) { return &gMenuRotator; }
MSBD_INTERNAL __typeof__(gMenuRotatorBuiltForOrientation) *MSBDMenu_gMenuRotatorBuiltForOrientation_ref(void) { return &gMenuRotatorBuiltForOrientation; }
MSBD_INTERNAL __typeof__(gMenuWindow) *MSBDMenu_gMenuWindow_ref(void) { return &gMenuWindow; }
MSBD_INTERNAL __typeof__(gOverlay) *MSBDMenu_gOverlay_ref(void) { return &gOverlay; }
MSBD_INTERNAL __typeof__(gOverlayOpenedOverCover) *MSBDMenu_gOverlayOpenedOverCover_ref(void) { return &gOverlayOpenedOverCover; }
MSBD_INTERNAL __typeof__(gOverlayOpenedOverSpotlight) *MSBDMenu_gOverlayOpenedOverSpotlight_ref(void) { return &gOverlayOpenedOverSpotlight; }
MSBD_INTERNAL __typeof__(gOverlayTitle) *MSBDMenu_gOverlayTitle_ref(void) { return &gOverlayTitle; }
MSBD_INTERNAL __typeof__(kOverlayEscapeKey) *MSBDMenu_kOverlayEscapeKey_ref(void) { return &kOverlayEscapeKey; }
