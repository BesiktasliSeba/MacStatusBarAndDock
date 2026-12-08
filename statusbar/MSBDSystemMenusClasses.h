// MSBDSystemMenusClasses.h -- the M05 module's classes that StatusBar.x makes too (Wave 1): the Wi-Fi menu's rows (CCTiles.h and MemoryMenu.h
// make them) and the Live Activity pill (StatusBar.x's hit test). They subclass StatusBar.x's DMRow and DMAXButton, so this comes after those:
// StatusBar.x imports it where WiFiMenu.h was included, after its own @interfaces; the module and the tests get it through MSBDSystemMenus.h,
// after MSBDCoreInternal.h. The SECTION blocks keep the classes' synthesized accessors under their old files' crash rules (tools/make-crashmap.py).
#pragma once

@class DMLABars;

// ==== SECTION: WiFiMenu ====
@interface DMWiFiListing : UIViewController
@property (nonatomic, strong) NSArray *records;
@property (nonatomic, strong) id current;
@property (nonatomic, assign) float scaledRSSI;
@property (nonatomic, assign) unsigned long long signalBars;
@property (nonatomic, assign) long long networkState, capability;
@property (nonatomic, assign) BOOL showOther, isScanning, hasPower, everScanned;
@property (nonatomic, weak) id listDelegate;
@end

@interface DMWiFiHeaderRow : DMRow
- (instancetype)initWithTitle:(NSString *)title;
@end

@interface DMWiFiNetworkRow : DMRow
@property (nonatomic, strong) UIImageView *lockView, *barsView;
@property (nonatomic, copy) NSString *logTag;
@property (nonatomic) BOOL axSecure;
@property (nonatomic) NSInteger axBars;
- (instancetype)initWithName:(NSString *)name secure:(BOOL)secure bars:(NSInteger)bars handler:(dispatch_block_t)handler;
@end
// ==== END SECTION: WiFiMenu ====

// ==== SECTION: LiveActivities ====
@interface DMLAPill : DMAXButton
@property (nonatomic, copy) NSString *uid;
@property (nonatomic, copy) NSArray<NSString *> *uids;
@property (nonatomic, strong) UIView *capsule;
@property (nonatomic, strong) UIImageView *glyph;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) DMLABars *bars;
@property (nonatomic, copy) NSString *shape;
@property (nonatomic) BOOL lit;
@property (nonatomic) CGFloat layoutH, layoutK;
@end
// ==== END SECTION: LiveActivities ====
