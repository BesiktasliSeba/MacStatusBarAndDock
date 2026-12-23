#!/bin/bash
# FEATURE: icontheme-refresh
# test-snowboardicons.sh: the icon theme engine's refresh (SnowBoard's com.spark.snowboard.refreshComplete) for the caches that missed it
# (Finder app-folder icons, DMLAAppIconSmall + live pills/card, DMIconAccent, Recent Windows Strip cards and tints, Lock Screen notification
# strip caches + unconditional signature invalidation), iPadOS 18 FrostBoard/UIImage shape fallback + desktop-off corner publish, and the app
# icon views' clip (About, Force Quit, Today notifications: common/AppIconClip.h). The real functions are cut out of their sources and run on
# the Mac (Mac Catalyst where UIKit is used); common/AppIconClip.h and common/MacLockNotifView.h are compiled and run directly with -Werror.
# Then site checks; then made-to-fail copies, each of which must fail.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
CFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib"
        -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror)
LFLAGS=(-framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore)
X0=${SI_X:-../statusbar/MSBDWindowChrome.x}; M0=${SI_MSM:-../statusbar/MSBDMacSwitcher.m}; S0=${SI_SM:-../statusbar/MSBDSystemMenus.m}
L0=${SI_MLS:-../macsettings/MacLockScreen.x}; V0=${SI_VIEW:-../common/MacLockNotifView.h}
FQ0=${SI_FQ:-../statusbar/MSBDForceQuit.x}; CC0=${SI_CC:-../statusbar/MSBDControlCenterToday.x}
D0=${SI_D:-../statusbar/MSBDDesktopNotes.m}; AIC0=${SI_AIC:-../common/AppIconClip.h}
cutfn() { awk -v s="$2" '!f && index($0, s) == 1 {f=1} f {print; n += gsub(/\{/, "{"); n -= gsub(/\}/, "}"); if (n <= 0) exit}' "$1"; }
line() { awk -v h="$2" 'index($0, h) == 1 {print; exit}' "$1"; }
ok() { if [ "$2" = 0 ]; then [ -n "${3:-}" ] || echo "PASS  $1"; else [ -n "${3:-}" ] || echo "FAIL  $1"; fails=1; fi; }

run() {   # $1 X, $2 MSM, $3 SM, $4 MLS, $5 V, $6 workdir, $7 quiet, $8 scope (all|aic|v|sm|x|msm|sites)
  local X=$1 MSM=$2 SM=$3 MLS=$4 V=$5 d=$6 q=$7 sc=${8:-all} s=0 out FQ=${SI_FQ:-$FQ0} CC=${SI_CC:-$CC0} D=${SI_D:-$D0} AIC=${SI_AIC:-$AIC0}
  mkdir -p "$d/common" "$d/statusbar" "$d/macsettings"
  cp "$V" "$d/common/MacLockNotifView.h" && cp "$AIC" "$d/common/AppIconClip.h" && cp ../common/DesktopAppCorner.h ../common/MacLockNotifModel.h ../common/MacLockNotifHostKind.h "$d/common/" || return 99

  # ---- common/AppIconClip.h (real header, run; -I"$d/common" MUST precede -I../common) ----
  if [ "$sc" = all ] || [ "$sc" = aic ]; then
    if clang "${CFLAGS[@]}" -I"$d/common" -I../common test-appiconclip.m -o "$d/taic" "${LFLAGS[@]}" 2> "$d/cc.txt"; then
      [ -s "$d/cc.txt" ] && { [ -n "$q" ] || { echo "FAIL  warnings (AppIconClip.h):"; cat "$d/cc.txt"; }; s=$((s + 1)); }
      out=$(perl -e 'alarm 120; exec @ARGV' "$d/taic" 2>&1); local r=$?
      [ -n "$q" ] || echo "$out"
      [ $r -ne 0 ] && s=$((s + $(echo "$out" | grep -c '^FAIL') + 1))
    else
      [ -n "$q" ] || { echo "FAIL  common/AppIconClip.h did not build"; tail -n 6 "$d/cc.txt"; }; s=$((s + 1))
    fi
  fi

  # ---- common/MacLockNotifView.h (real header, run; -I"$d" MUST precede -I../common) ----
  if [ "$sc" = all ] || [ "$sc" = v ]; then
    if clang "${CFLAGS[@]}" -I"$d" -I"$d/common" -I../common test-snowboardlock.m -o "$d/tsl" "${LFLAGS[@]}" 2> "$d/cc.txt"; then
      [ -s "$d/cc.txt" ] && { [ -n "$q" ] || { echo "FAIL  warnings (MacLockNotifView.h):"; cat "$d/cc.txt"; }; s=$((s + 1)); }
      out=$(perl -e 'alarm 120; exec @ARGV' "$d/tsl" 2>&1); local r=$?
      [ -n "$q" ] || echo "$out"
      [ $r -ne 0 ] && s=$((s + $(echo "$out" | grep -c '^FAIL') + 1))
    else
      [ -n "$q" ] || { echo "FAIL  common/MacLockNotifView.h (MLNotifThemeRefreshed) did not build"; tail -n 6 "$d/cc.txt"; }; s=$((s + 1))
    fi
  fi

  # ---- MSBDSystemMenus.m: DMLAAppIconSmall cut out and run ----
  if [ "$sc" = all ] || [ "$sc" = sm ]; then
    cutfn "$SM" 'static UIImage *DMLAAppIconSmall(NSString *bid, CGFloat shown) {' > "$d/dmla.inc"
    [ -s "$d/dmla.inc" ] || { [ -n "$q" ] || echo "FAIL  $SM: DMLAAppIconSmall not found"; s=$((s + 1)); }
    if [ -s "$d/dmla.inc" ]; then
      cat > "$d/dmla.m" <<'EOF'
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <notify.h>
#include <math.h>
#include "IconThemeIDs.h"
static int gGen, gAsked, gLiveRefreshed, fails;
static UIImage *DMLATestIcon(NSString *bid);
static void DMLAThemeRefreshLive(void) { gLiveRefreshed++; }
static int MSBDAppIconFormatFor(double shown) { return shown > 29.0 ? 2 : 0; }   // (common/AppIconFormat.h's rule and its asking are test-appiconformat's)
#define MSBDAppIconImage(bid, shown, scale) DMLATestIcon(bid)
#include "dmla.inc"
static UIImage *DMLATestIcon(NSString *bid) {
    (void)bid; gAsked++;
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat]; f.scale = 1.0; f.opaque = YES;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(48, 48) format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [gGen ? [UIColor colorWithRed:0.1 green:0.8 blue:0.2 alpha:1] : [UIColor colorWithRed:0.9 green:0.1 blue:0.1 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, 48, 48));
    }];
}
static BOOL Green(UIImage *img) {
    CGImageRef cg = img.CGImage; if (!cg) return NO;
    unsigned char px[4] = { 0, 0, 0, 0 };
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = cs ? CGBitmapContextCreate(px, 1, 1, 8, 4, cs, kCGImageAlphaPremultipliedLast) : NULL;
    if (cs) CGColorSpaceRelease(cs);
    if (!c) return NO;
    CGContextDrawImage(c, CGRectMake(0, 0, 1, 1), cg);
    CGContextRelease(c);
    return px[3] > 128 && px[1] > px[0];
}
static void Spin(void) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.15]]; }
static void Ok(const char *what, BOOL yes) { printf("%s  %s\n", yes ? "PASS" : "FAIL", what); if (!yes) fails++; }
int main(void) { @autoreleasepool {
    UIImage *a = DMLAAppIconSmall(@"com.example.one", 14.0);
    Ok("MSBDSystemMenus.m DMLAAppIconSmall: first look, the app's icon", a != nil && !Green(a));
    gAsked = 0;
    UIImage *again = DMLAAppIconSmall(@"com.example.one", 14.0);
    Ok("  ... kept while nothing refreshed (asked once)", again == a && gAsked == 0);
    gGen = 1; gLiveRefreshed = 0;
    notify_post("com.spark.snowboard.refreshComplete");
    Spin();
    Ok("  ... after SnowBoard's refreshComplete: live pills/card refresh triggered", gLiveRefreshed == 1);
    gAsked = 0;
    UIImage *b = DMLAAppIconSmall(@"com.example.one", 14.0);
    Ok("  ... after SnowBoard's refreshComplete: asked again (the new icon)", gAsked == 1 && b != nil && b != a && Green(b));
    Ok("  ... another app's icon still made", DMLAAppIconSmall(@"com.example.two", 14.0) != nil);
    printf("dmla: %d failure(s)\n", fails);
    return fails ? 1 : 0;
} }
EOF
      if clang "${CFLAGS[@]}" -I"$d" -I../common -I../statusbar "$d/dmla.m" -o "$d/tdmla" "${LFLAGS[@]}" 2> "$d/cc.txt"; then
        [ -s "$d/cc.txt" ] && { [ -n "$q" ] || { echo "FAIL  warnings (DMLAAppIconSmall):"; cat "$d/cc.txt"; }; s=$((s + 1)); }
        out=$(perl -e 'alarm 120; exec @ARGV' "$d/tdmla" 2>&1); local r=$?
        [ -n "$q" ] || echo "$out"
        [ $r -ne 0 ] && s=$((s + $(echo "$out" | grep -c '^FAIL') + 1))
      else
        [ -n "$q" ] || { echo "FAIL  the cut DMLAAppIconSmall did not build"; tail -n 6 "$d/cc.txt"; }; s=$((s + 1))
      fi
    fi
  fi

  # ---- MSBDWindowChrome.x: DMIconAccent cut out and run ----
  if [ "$sc" = all ] || [ "$sc" = x ]; then
    cutfn "$X" 'UIColor *DMIconAccent(NSString *bundleID) {' > "$d/accent.inc"
    [ -s "$d/accent.inc" ] || { [ -n "$q" ] || echo "FAIL  $X: DMIconAccent not found"; s=$((s + 1)); }
    if [ -s "$d/accent.inc" ]; then
      cat > "$d/accent.m" <<'EOF'
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include <math.h>
#include "IconThemeIDs.h"
static int gGen, gAsked, fails;
static void DMLog(NSString *s, ...) { (void)s; }
static NSArray *DMAllWindows(void) { return @[]; }
static id TestAppIcon(id self, SEL _cmd, NSString *bid, int format, CGFloat scale) {
    (void)self; (void)_cmd; (void)bid; (void)format; gAsked++;
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat]; f.scale = scale > 0.5 ? scale : 1.0; f.opaque = YES;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(60, 60) format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [gGen ? [UIColor colorWithRed:0.1 green:0.8 blue:0.2 alpha:1] : [UIColor colorWithRed:0.9 green:0.1 blue:0.1 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, 60, 60));
    }];
}
#include "accent.inc"
static BOOL IsGreen(UIColor *c) { CGFloat r = 0, g = 0, b = 0, a = 1; return c && [c getRed:&r green:&g blue:&b alpha:&a] && g > r; }
static BOOL IsRed(UIColor *c) { CGFloat r = 0, g = 0, b = 0, a = 1; return c && [c getRed:&r green:&g blue:&b alpha:&a] && r > g; }
static void Spin(void) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.15]]; }
static void Ok(const char *what, BOOL yes) { printf("%s  %s\n", yes ? "PASS" : "FAIL", what); if (!yes) fails++; }
int main(void) { @autoreleasepool {
    SEL sel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    if (!class_getClassMethod([UIImage class], sel)) class_addMethod(object_getClass([UIImage class]), sel, (IMP)TestAppIcon, "@@:@id");
    Ok("MSBDWindowChrome.x DMIconAccent: nil/empty bundleID returns nil safely", DMIconAccent(nil) == nil && DMIconAccent(@"") == nil);
    UIColor *a = DMIconAccent(@"com.example.one");
    Ok("MSBDWindowChrome.x DMIconAccent: first look, the red icon's colour", IsRed(a));
    gAsked = 0;
    UIColor *again = DMIconAccent(@"com.example.one");
    Ok("  ... kept while nothing refreshed (asked once)", again == a && gAsked == 0);
    gGen = 1;
    notify_post("com.spark.snowboard.refreshComplete");
    Spin();
    gAsked = 0;
    UIColor *b = DMIconAccent(@"com.example.one");
    Ok("  ... after SnowBoard's refreshComplete: asked again (the green icon's colour)", gAsked == 1 && b != a && IsGreen(b));
    printf("accent: %d failure(s)\n", fails);
    return fails ? 1 : 0;
} }
EOF
      if clang "${CFLAGS[@]}" -I"$d" -I../common -I../statusbar "$d/accent.m" -o "$d/tacc" "${LFLAGS[@]}" 2> "$d/cc.txt"; then
        [ -s "$d/cc.txt" ] && { [ -n "$q" ] || { echo "FAIL  warnings (DMIconAccent):"; cat "$d/cc.txt"; }; s=$((s + 1)); }
        out=$(perl -e 'alarm 120; exec @ARGV' "$d/tacc" 2>&1); local r=$?
        [ -n "$q" ] || echo "$out"
        [ $r -ne 0 ] && s=$((s + $(echo "$out" | grep -c '^FAIL') + 1))
      else
        [ -n "$q" ] || { echo "FAIL  the cut DMIconAccent did not build"; tail -n 6 "$d/cc.txt"; }; s=$((s + 1))
      fi
    fi
  fi

  # ---- MSBDMacSwitcher.m: the strip's tints and refresh cut out and run ----
  if [ "$sc" = all ] || [ "$sc" = msm ]; then
    line "$MSM" 'static NSMutableDictionary<NSString *, UIColor *> *gDMRStripTints;' > "$d/strip.inc"
    cutfn "$MSM" 'static UIColor *DMRStripIconTint(NSString *b, UIImage *icon) {' >> "$d/strip.inc"
    cutfn "$MSM" 'static void DMRStripThemeRefreshed(void) {' >> "$d/strip.inc"
    cutfn "$MSM" 'static void DMRStripThemeWatch(void) {' >> "$d/strip.inc"
    local have=1
    grep -q 'gDMRStripTints;' "$d/strip.inc" || have=0
    grep -q 'DMRStripIconTint(' "$d/strip.inc" || have=0
    grep -q 'DMRStripThemeRefreshed(' "$d/strip.inc" || have=0
    grep -q 'DMRStripThemeWatch(' "$d/strip.inc" || have=0
    if [ $have = 0 ]; then
      [ -n "$q" ] || echo "FAIL  $MSM: the strip's theme refresh (tints, DMRStripThemeRefreshed, DMRStripThemeWatch) not found"
      s=$((s + 1))
    else
      cat > "$d/strip.m" <<'EOF'
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <notify.h>
#include <math.h>
#include "IconThemeIDs.h"
static int gGen, gAsked, fails;
@interface DMRStripCard : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UIView *pic;
@end
@implementation DMRStripCard
@end
static NSMutableDictionary<NSString *, DMRStripCard *> *gRStripCards;
static BOOL DMRStripIsNativeKey(NSString *k) { return [k hasPrefix:@"native:"]; }
static UIImage *DMAppIcon(NSString *bid) {
    (void)bid; gAsked++;
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat]; f.scale = 1.0; f.opaque = YES;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(30, 30) format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [gGen ? [UIColor colorWithRed:0.1 green:0.8 blue:0.2 alpha:1] : [UIColor colorWithRed:0.9 green:0.1 blue:0.1 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, 30, 30));
    }];
}
#include "strip.inc"
static BOOL IsGreen(UIImage *img) {
    CGImageRef cg = img.CGImage; if (!cg) return NO;
    unsigned char px[4] = { 0, 0, 0, 0 };
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = cs ? CGBitmapContextCreate(px, 1, 1, 8, 4, cs, kCGImageAlphaPremultipliedLast) : NULL;
    if (cs) CGColorSpaceRelease(cs);
    if (!c) return NO;
    CGContextDrawImage(c, CGRectMake(0, 0, 1, 1), cg);
    CGContextRelease(c);
    return px[3] > 128 && px[1] > px[0];
}
static BOOL IsGreenTint(UIColor *c) { CGFloat r = 0, g = 0, b = 0, a = 1; return c && [c getRed:&r green:&g blue:&b alpha:&a] && g > r; }
static void Spin(void) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.15]]; }
static void Ok(const char *what, BOOL yes) { printf("%s  %s\n", yes ? "PASS" : "FAIL", what); if (!yes) fails++; }
int main(void) { @autoreleasepool {
    gRStripCards = [NSMutableDictionary dictionary];
    DMRStripCard *c = [DMRStripCard new]; c.key = @"com.example.one"; c.icon = [UIImageView new]; c.pic = [UIView new];
    UIImage *old = DMAppIcon(c.key);
    c.icon.image = old;
    c.pic.backgroundColor = DMRStripIconTint(c.key, old);
    gRStripCards[c.key] = c;
    DMRStripCard *n = [DMRStripCard new]; n.key = @"native:Finder"; n.icon = [UIImageView new]; n.pic = [UIView new];
    UIImage *own = DMAppIcon(@"keep");
    n.icon.image = own;
    gRStripCards[n.key] = n;
    Ok("MSBDMacSwitcher.m DMRStripIconTint: the first tint is the red icon's", IsGreenTint(c.pic.backgroundColor) == NO && c.pic.backgroundColor != nil);
    DMRStripThemeWatch();
    gGen = 1; gAsked = 0;
    notify_post("com.spark.snowboard.refreshComplete");
    Spin();
    Ok("  ... after SnowBoard's refreshComplete: the card's app icon asked again (the new one)", gAsked == 1 && c.icon.image != old && IsGreen(c.icon.image));
    Ok("  ... its tint cache emptied and the new icon's tint made", IsGreenTint(c.pic.backgroundColor));
    Ok("  ... our own apps' cards left as they are", n.icon.image == own);
    printf("strip: %d failure(s)\n", fails);
    return fails ? 1 : 0;
} }
EOF
      if clang "${CFLAGS[@]}" -I"$d" -I../common -I../statusbar "$d/strip.m" -o "$d/tstrip" "${LFLAGS[@]}" 2> "$d/cc.txt"; then
        [ -s "$d/cc.txt" ] && { [ -n "$q" ] || { echo "FAIL  warnings (strip):"; cat "$d/cc.txt"; }; s=$((s + 1)); }
        out=$(perl -e 'alarm 120; exec @ARGV' "$d/tstrip" 2>&1); local r=$?
        [ -n "$q" ] || echo "$out"
        [ $r -ne 0 ] && s=$((s + $(echo "$out" | grep -c '^FAIL') + 1))
      else
        [ -n "$q" ] || { echo "FAIL  the cut strip refresh did not build"; tail -n 6 "$d/cc.txt"; }; s=$((s + 1))
      fi
    fi
  fi

  # ---- site checks ----
  local okc=0
  chk() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; okc=$((okc + 1)); fi; }
  chk "MSBDNativeWindowFinder.m: an app's folder icon (appFolderIcons) is keyed by gFinderAppIconGen too" \
      "grep -q 'NSString \*ck = \[NSString stringWithFormat:@\"%@|%.0f|%lu\", it.appFolder, side, (unsigned long)gFinderAppIconGen\];' $F"
  chk "MSBDSystemMenus.m: DMLAAppIconSmall clears its cache and refreshes live pills/card on com.spark.snowboard.refreshComplete" \
      "fn $SM 'static UIImage *DMLAAppIconSmall(NSString *bid, CGFloat shown) {' | grep -q 'notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), \^(int t) {' && fn $SM 'static UIImage *DMLAAppIconSmall(NSString *bid, CGFloat shown) {' | grep -q '\[cache removeAllObjects\]' && fn $SM 'static UIImage *DMLAAppIconSmall(NSString *bid, CGFloat shown) {' | grep -q 'DMLAThemeRefreshLive();' && fn $SM 'static void DMLAThemeRefreshLive(void) {' | grep -q 'DMLARefreshPillsOf(it.uid)' && fn $SM 'static void DMLAThemeRefreshLive(void) {' | grep -q 'gLACardSignature = nil; DMLARebuildOpenCard();' && grep -q 'IconThemeIDs.h' $SM"
  chk "MSBDWindowChrome.x: DMIconAccent clears its cache on com.spark.snowboard.refreshComplete (kMSBDIconThemeSnowBoardRefreshed)" \
      "fn $X 'UIColor *DMIconAccent(NSString *bundleID) {' | grep -q 'notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), \^(int t) {' && fn $X 'UIColor *DMIconAccent(NSString *bundleID) {' | grep -q '\[cache removeAllObjects\]' && grep -q 'IconThemeIDs.h' $X"
  chk "MSBDMacSwitcher.m: the strip's theme watch is started with its cards, clears the tint cache and asks the app cards' icons again" \
      "fn $MSM 'static DMRStripCard *DMRStripCardFor(NSString *k) {' | grep -q 'DMRStripThemeWatch();' && fn $MSM 'static void DMRStripThemeWatch(void) {' | grep -q 'notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), \^(int t) {' && fn $MSM 'static void DMRStripThemeWatch(void) {' | grep -q '\[gDMRStripTints removeAllObjects\];' && fn $MSM 'static void DMRStripThemeWatch(void) {' | grep -q 'DMRStripThemeRefreshed();' && fn $MSM 'static void DMRStripThemeRefreshed(void) {' | grep -q 'c.icon.image = img;' && fn $MSM 'static void DMRStripThemeRefreshed(void) {' | grep -q 'c.pic.backgroundColor = DMRStripIconTint(c.key, img);' && grep -q 'IconThemeIDs.h' $MSM"
  chk "MSBDMacSwitcher.m: no timer, display link or poll in the strip's refresh (the notification only)" \
      "! fn $MSM 'static void DMRStripThemeWatch(void) {' | grep -qE 'NSTimer|CADisplayLink|dispatch_source_create|dispatch_after|afterDelay'"
  chk "common/MacLockNotifView.h: MLNotifThemeRefreshed (static inline) empties the icon cache and the colour cache" \
      "fn $V 'static inline void MLNotifThemeRefreshed(void) {' | grep -q '\[MLNotifIconCache() removeAllObjects\];' && fn $V 'static inline void MLNotifThemeRefreshed(void) {' | grep -q '\[MLNotifColorCache() removeAllObjects\];'"
  chk "MacLockScreen.x: MLNotifThemeWatch listens for com.spark.snowboard.refreshComplete (kMSBDIconThemeSnowBoardRefreshed) on the main queue, started with the strip" \
      "fn $MLS 'static void MLNotifThemeWatch(void) {' | grep -q 'notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), \^(int t) {' && fn $MLS 'static BOOL MLNotifEnsureStripMounted(void) {' | grep -q 'MLNotifThemeWatch();' && grep -q 'IconThemeIDs.h' $MLS"
  chk "  ... its handler empties both caches, unconditionally clears cached strip signatures, and reloads a visible strip" \
      "fn $MLS 'static void MLNotifThemeChanged(void) {' | awk '/MLNotifThemeRefreshed\(\);/{a=NR} /gNotifLastGroupsSig = nil;/{b=NR} /gNotifLastStripSig = nil;/{c=NR} /if \(MLNotifFeatureEnabled\(\) && gNotifStrip && !gNotifStrip\.hidden && gNotifStrip\.window && !gNotifStrip\.window\.hidden && gNotifModel\)/{d=NR} /MLNotifRefreshStrip\(NO\);/{e=NR} END{exit !(a && b>a && c>b && d>c && e>d)}'"
  chk "MSBDSystemMenus.m About: the app icon's clip is common/AppIconClip.h's (stock 72 * 0.225, the engine's shape when one shapes the icons)" \
      "grep -q 'AppIconClip.h' $SM && fn $SM 'static void DMShowAppAbout(UIView *host, SBApplication *app) {' | grep -q 'MSBDAppIconClipLayer(icon.layer, 72.0, 72.0 \* 0.225);' && ! fn $SM 'static void DMShowAppAbout(UIView *host, SBApplication *app) {' | grep -q 'icon.layer.cornerRadius = 72.0 \* 0.225;'"
  chk "MSBDForceQuit.x: the row's app icon clip is common/AppIconClip.h's (stock 30 * 0.225, the engine's shape when one shapes the icons)" \
      "grep -q 'AppIconClip.h' $FQ && fn $FQ '- (void)addRowForApp:(SBApplication *)app {' | grep -q 'MSBDAppIconClipLayer(row.iconView.layer, 30.0, 30.0 \* 0.225);' && ! fn $FQ '- (void)addRowForApp:(SBApplication *)app {' | grep -q 'row.iconView.layer.cornerRadius = 30.0 \* 0.225;'"
  chk "MSBDControlCenterToday.x: the notification row's app icon clip is common/AppIconClip.h's (stock 7.0, the engine's shape when one shapes the icons)" \
      "grep -q 'AppIconClip.h' $CC && fn $CC 'static DMTNRow *DMTNMakeRow(id r, CGFloat W) {' | grep -q 'MSBDAppIconClipLayer(iv.layer, kTNIcon, 7.0);' && ! fn $CC 'static DMTNRow *DMTNMakeRow(id r, CGFloat W) {' | grep -q 'iv.layer.cornerRadius = 7.0;'"
  chk "MSBDDesktopNotes.m: publishes engine bit, falls back on iPadOS 18 when probe sees no engine (FrostBoard/UIImage lookup), and publishes shape when desktop is off" \
      "fn $D 'static void DMDesktopThemeCornerRead(MSBDIconImageInfo home, NSString *infoFrom) {' | grep -q 'notify_set_state(token, MSBDDesktopThemeCornerStateEx(f, custom, engine));' && fn $D 'static void DMDesktopThemeCornerRead(MSBDIconImageInfo home, NSString *infoFrom) {' | grep -q '} else if (!pic || \[NSProcessInfo processInfo\].operatingSystemVersion.majorVersion >= 18) {' && fn $D 'static void DMDesktopThemeCornerRead(MSBDIconImageInfo home, NSString *infoFrom) {' | grep -q 'DMDesktopReadAppLookup(home, r2, 7, said2)' && fn $D 'static void DMDesktopCornerWatch(void) {' | grep -q 'else DMDesktopEnsureThemeCorner();' && fn $D 'static void DMDesktopTick(void) {' | grep -q 'if (gDesktopThemeGen != gDesktopCornerGen && MSBDCornerAskDue(&ask, gDesktopCornerGen, CACurrentMediaTime())) DMDesktopEnsureThemeCorner();'"
  if [ "$sc" = all ]; then
    chk "edited headers standalone-compile with -Werror: common/IconThemeIDs.h (Foundation), common/IconTheme.h, common/AppIconClip.h, common/MacLockNotifView.h (UIKit)" \
        "hdrcompile '$d'"
  fi
  chk "no em dash in the new files and changed lines" \
      "! grep -q \$'\\xe2\\x80\\x94' test-snowboardicons.sh test-appiconclip.m test-snowboardlock.m ../common/AppIconClip.h"
  s=$((s + okc))
  return $s
}

F=../statusbar/MSBDNativeWindowFinder.m
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
hdrcompile() {
  local d=$1
  local H=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Werror -fsyntax-only -I"$d/common" -I../common)
  printf '#import "IconThemeIDs.h"\n' > "$d/h_ids.m"
  printf '#define DMLog(...) do { (void)(__VA_ARGS__); } while (0)\n#import "IconTheme.h"\n' > "$d/h_theme.m"
  printf '#import "AppIconClip.h"\n' > "$d/h_clip.m"
  printf '#import <UIKit/UIKit.h>\nstatic inline void MLTagOurs(CALayer *l) { (void)l; }\n#import "MacLockNotifView.h"\n' > "$d/h_lock.m"
  clang -fobjc-arc -Wall -Werror -fsyntax-only -I../common "$d/h_ids.m" &&
  clang "${H[@]}" -Wno-unused-function "$d/h_theme.m" &&
  clang "${H[@]}" "$d/h_clip.m" &&
  clang "${H[@]}" -Wno-unused-function "$d/h_lock.m"
}
run "$X0" "$M0" "$S0" "$L0" "$V0" "$W/real" "" all; rc=$?
[ $rc = 0 ] && echo "test-snowboardicons: all checks pass" || echo "test-snowboardicons: $rc check(s) FAILED"
if [ -z "$SI_X$SI_MSM$SI_SM$SI_MLS$SI_VIEW$SI_D$SI_AIC" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {   # $1 what, $2 which (x|msm|sm|mls|v|fq|cc|d|aic), $3 python replace old, $4 new
    local d="$W/m$((++k))" X=$X0 MSM=$M0 SM=$S0 MLS=$L0 V=$V0 c src n sc="sites" SI_FQ="" SI_CC="" SI_D="" SI_AIC=""
    mkdir -p "$d"
    case $2 in
      x) src=$X0; c="$d/x.x"; X=$c; sc="x";;
      msm) src=$M0; c="$d/msm.m"; MSM=$c; sc="msm";;
      sm) src=$S0; c="$d/sm.m"; SM=$c; sc="sm";;
      mls) src=$L0; c="$d/mls.x"; MLS=$c; sc="sites";;
      v) src=$V0; c="$d/v.h"; V=$c; sc="v";;
      fq) src=$FQ0; c="$d/fq.x"; SI_FQ=$c; sc="sites";;
      cc) src=$CC0; c="$d/cc.x"; SI_CC=$c; sc="sites";;
      d) src=$D0; c="$d/d.m"; SI_D=$c; sc="sites";;
      aic) src=$AIC0; c="$d/AppIconClip.h"; SI_AIC=$c; sc="aic";;
    esac
    python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) == 1, "not once"; open(sys.argv[3],"w").write(s.replace(sys.argv[2], sys.argv[4]))' "$src" "$3" "$c" "$4" 2>/dev/null \
      || { echo "FAIL  made to fail ($1): the line to change is gone"; rc=1; return; }
    SI_FQ="$SI_FQ" SI_CC="$SI_CC" SI_D="$SI_D" SI_AIC="$SI_AIC" run "$X" "$MSM" "$SM" "$MLS" "$V" "$d/w" q "$sc"; n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught ($n): $1"; rc=1; fi
  }
  mtf "DMLAAppIconSmall keeps its cache across the refresh" sm 'notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token' 'notify_register_dispatch("com.example.no.refresh", &token'
  mtf "DMLAAppIconSmall omits live pill/card refresh" sm '            DMLAThemeRefreshLive();' '            (void)0;'
  mtf "DMIconAccent keeps its cache across the refresh" x 'notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token' 'notify_register_dispatch("com.example.no.refresh", &token'
  mtf "the strip's watch does not clear its tint cache" msm 'if (gDMRStripTints) [gDMRStripTints removeAllObjects];' '(void)0;'
  mtf "the strip's watch does not ask the cards' icons again" msm '        DMRStripThemeRefreshed();' '        (void)0;'
  mtf "MLNotifThemeRefreshed leaves the icon cache" v '[MLNotifIconCache() removeAllObjects];' '(void)0;'
  mtf "MLNotifThemeRefreshed leaves the colour cache" v '[MLNotifColorCache() removeAllObjects];' '(void)0;'
  mtf "the Lock Screen's handler only clears strip signatures when visible" mls $'    gNotifLastGroupsSig = nil;\n    gNotifLastStripSig = nil;\n    if (MLNotifFeatureEnabled() && gNotifStrip && !gNotifStrip.hidden && gNotifStrip.window && !gNotifStrip.window.hidden && gNotifModel) {' $'    if (MLNotifFeatureEnabled() && gNotifStrip && !gNotifStrip.hidden && gNotifStrip.window && !gNotifStrip.window.hidden && gNotifModel) {\n        gNotifLastGroupsSig = nil;\n        gNotifLastStripSig = nil;'
  mtf "the About icon's clip back on the fixed 0.225 (no AppIconClip.h)" sm 'MSBDAppIconClipLayer(icon.layer, 72.0, 72.0 * 0.225);' 'icon.layer.cornerRadius = 72.0 * 0.225; icon.layer.cornerCurve = kCACornerCurveContinuous; icon.clipsToBounds = YES;'
  mtf "Force Quit's icon clip back on the fixed 0.225" fq 'MSBDAppIconClipLayer(row.iconView.layer, 30.0, 30.0 * 0.225);' 'row.iconView.layer.cornerRadius = 30.0 * 0.225; row.iconView.layer.cornerCurve = kCACornerCurveContinuous; row.clipsToBounds = YES;'
  mtf "Today notifications' icon clip back on the fixed 7.0" cc 'MSBDAppIconClipLayer(iv.layer, kTNIcon, 7.0);' 'iv.layer.cornerRadius = 7.0; iv.layer.cornerCurve = kCACornerCurveContinuous; iv.clipsToBounds = YES;'
  mtf "AppIconClip uses continuous cornerRadius instead of desktop path mask" aic 'layer.mask = mask;' 'layer.cornerRadius = r; layer.cornerCurve = kCACornerCurveContinuous; layer.masksToBounds = YES;'
  mtf "AppIconClip keeps masksToBounds YES on engine custom shape" aic $'        case MSBDAppIconClipNone:\n            layer.mask = nil;\n            layer.cornerRadius = 0.0;\n            layer.masksToBounds = NO;' $'        case MSBDAppIconClipNone:\n            layer.mask = nil;\n            layer.cornerRadius = 0.0;\n            layer.masksToBounds = YES;'
  mtf "DesktopNotes drops iPadOS 18 FrostBoard fallback when probe returns stock" d '} else if (!pic || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 18) {' '} else if (!pic) {'
  mtf "DesktopNotes drops desktop-off theme corner publish" d 'else DMDesktopEnsureThemeCorner();' 'else (void)0;'
fi
exit $rc
