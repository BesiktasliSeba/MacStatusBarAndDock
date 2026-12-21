#!/bin/bash
# FEATURE: webapps
# Mac test of 331 (NF-1 on iPads that run SnowBoard, target 1.9.1): SnowBoard keeps its own masked copy of every app's picture (its loader's
# NSCache, keyed by bundle id, size and scale; SnowBoard 2.0 also an icon snapshot with its own per-app drop), so SpringBoard's reload of a
# web app whose icon changed was handed SnowBoard's old letter tile until a respring (the 15.6.1 and 17.5.1 rows). Before each reload pass
# (MSBDWebAppDock.m WDShowNewIcon) SpringBoard now drops exactly that app's SnowBoard entries (WDSnowBoardForget, WDSBSizes, WDSBTake,
# WDSBSize, WDSBGet, WDSBHas). The real functions are cut out of the file and run on the Mac (Mac Catalyst UIKit) with stand-ins
# (test-webappsnowboard.m); in the test's copy only, SnowBoard's class name is the test's gLoaderName. Then static checks (the method shapes
# read from Apple's IPSWs and from SnowBoard 1.5.37 / 2.0.5, the drop before the reload) and made-to-fail copies, each of which must be caught.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
WD=../statusbar/MSBDWebAppDock.m
fn() {   # $1 file, $2 first line: one function, by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
build() {   # $1 MSBDWebAppDock.m, $2 dir, $3 quiet: the test built on that code; 99 = the code was not found
  local X=$1 d=$2
  mkdir -p "$d"
  { fn "$X" 'static BOOL WDVoidCall(id o, SEL s) {'
    fn "$X" 'static void WDDockIconViews(UIView *v, NSString *bundleID, NSMutableArray *icons, NSMutableSet<NSValue *> *lists, int depth, int *budget) {'
    fn "$X" 'static void WDLabelViews(UIView *v, NSString *bundleID, NSMutableArray<UIView *> *out, int depth, int *budget) {'   # (307's label pass, which WDShowNewIcon runs too)
    fn "$X" 'static NSUInteger WDLabelsAgain(NSString *bundleID) {'
    grep -E '^typedef struct \{ CGSize size; CGFloat scale; CGFloat continuousCornerRadius; \} WDSBInfo;' "$X"
    fn "$X" 'static BOOL WDSBHas(id o, const char *sel, const char *types) {'
    grep -E '^static id WDSBGet\(id o, const char \*sel\) \{.*\}$' "$X"
    fn "$X" 'static void WDSBSize(NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *sizes, CGFloat w, CGFloat h, CGFloat s) {'
    fn "$X" 'static void WDSBTake(NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *sizes, id o, CGFloat screen) {'
    fn "$X" 'static NSDictionary<NSString *, NSArray<NSNumber *> *> *WDSBSizes(id icon, NSString *bundleID) {'
    fn "$X" 'static NSInteger WDSnowBoardForget(id icon, NSString *bundleID, NSUInteger *asked, BOOL *stock) {'
    fn "$X" 'static void WDShowNewIcon(NSString *bundleID, int pass) {'; } \
    | sed -e 's/objc_getClass("SnowBoardThemeLoader")/objc_getClass(gLoaderName)/' > "$d/one-sb.inc"
  [ "$(grep -c -E '^static (BOOL WDVoidCall|void WDDockIconViews|BOOL WDSBHas|id WDSBGet|void WDSBSize|void WDSBTake|NSDictionary<NSString \*, NSArray<NSNumber \*> \*> \*WDSBSizes|NSInteger WDSnowBoardForget|void WDShowNewIcon)\b' "$d/one-sb.inc")" = 9 ] \
    && grep -q 'WDSBInfo;' "$d/one-sb.inc" && grep -q 'objc_getClass(gLoaderName)' "$d/one-sb.inc" || { echo "FAIL  the code was not found in $X"; return 99; }
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -I"$d" \
        -framework UIKit -framework Foundation -o "$d/t" test-webappsnowboard.m 2> "$d/cc.txt" || { [ -n "$3" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 1; }
  [ -s "$d/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$d/cc.txt"; return 1; }
  return 0
}
fails=0
build "$WD" "$W/real" || exit 1
"$W/real/t" > "$W/run.txt" 2>&1; rc=$?; [ $rc = 0 ] || { fails=1; echo "FAIL  the run exited $rc: $(tail -2 "$W/run.txt" | tr '\n' ' ')" >> "$W/fails.txt"; }
cat "$W/run.txt"; grep '^FAIL' "$W/run.txt" >> "$W/fails.txt"

# static: the shapes (SpringBoardHome 15.6.1 / 16.7.7 / 17.5.1 / 18.5 IPSW reads; SnowBoardBase 1.5.37-Beta4 and 2.0.5 class reads), the order
st() { if grep -q -F -- "$2" "$WD"; then echo "PASS  $1"; else echo "FAIL  $1" | tee -a "$W/fails.txt"; fails=1; fi; }
st "SpringBoard's -iconImageInfo shape" 'WDSBHas(o, "iconImageInfo", "{SBIconImageInfo={CGSize=dd}dd}16@0:8")'
st "SpringBoard's +[SBIconView defaultIconImageSize] shape" 'WDSBHas((id)iv, "defaultIconImageSize", "{CGSize=dd}16@0:8")'
st "SpringBoard's displayed-views lookup shape" '"enumerateDisplayedIconViewsForIcon:usingBlock:", "v32@0:8@16@?24"'
st "SnowBoard's key maker shape" '"cachedMaskImageKeyWithIdentifier:andSize:andScale:", "@48@0:8@16{CGSize=dd}24d40"'
st "SnowBoard 2.0's per-app stock drop shape" '"invalidateStockIconForIdentifier:", "v24@0:8@16"'
st "no hook of SnowBoard (no MSHook / method exchange in the 331 part)" 'No hook; nothing else of SnowBoard'"'"'s is'
part=$(awk '/^\/\/ ---- 331 /{f=1} f{print} /^static void WDShowNewIcon/{exit}' "$WD")
if printf '%s\n' "$part" | grep -q -E 'MSHook|method_exchange|method_setImplementation|class_replaceMethod|removeAllObjects|setMaskedCachedIcons|reloadWithoutExtensions|purgeAndUpdate|notify_post|CFNotificationCenterPost'; then
  echo "FAIL  the 331 part hooks SnowBoard, empties a whole cache or asks for a theme reload" | tee -a "$W/fails.txt"; fails=1
else echo "PASS  the 331 part hooks nothing, never empties a whole cache, never asks SnowBoard for a reload"; fi
show=$(fn "$WD" 'static void WDShowNewIcon(NSString *bundleID, int pass) {')
a=$(printf '%s\n' "$show" | grep -n 'WDSnowBoardForget(icon, bundleID' | cut -d: -f1); b=$(printf '%s\n' "$show" | grep -n 'reloadIconImage' | head -1 | cut -d: -f1)
if [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; then echo "PASS  SnowBoard's entries dropped before the reload, in every pass"; else echo "FAIL  SnowBoard's drop not before the reload" | tee -a "$W/fails.txt"; fails=1; fi

# made-to-fail: a copy of MSBDWebAppDock.m whose SnowBoard step misses one part
mtfrun() {   # $1 name, $2 filter on MSBDWebAppDock.m
  "$2" < "$WD" > "$W/wd.m"
  if cmp -s "$W/wd.m" "$WD"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  rm -rf "$W/m"
  if build "$W/wd.m" "$W/m" quiet && "$W/m/t" > /dev/null 2>&1; then echo "FAIL  made-to-fail ($1): not caught" | tee -a "$W/fails.txt"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
after() { awk '/^    NSInteger held = WDSnowBoardForget\(icon, bundleID, &asked, &stock\);/ { h = $0; next } /^    for \(id i in icons\) if \(WDVoidCall/ { print; print h; next } { print }'; }
noviews() { sed 's/^    for (UIView \*v in views) { WDSBTake(sizes, v, screen); WDSBTake(sizes, WDSBGet(v, "iconImageCache"), screen); }$//'; }
noviewcache() { sed 's/ WDSBTake(sizes, WDSBGet(v, "iconImageCache"), screen); }$/ }/'; }
nocaches() { sed 's/^    for (NSString \*g in @\[ @"appSwitcherHeaderIconImageCache", @"notificationIconImageCache", @"tableUIIconImageCache" \]) WDSBTake(sizes, WDSBGet(ctl, g.UTF8String), screen);$//'; }
nomgrcache() { sed 's/^    for (NSString \*g in @\[ @"iconImageCache", @"addWidgetSheetIconImageCache" \]) WDSBTake(sizes, WDSBGet(mgr, g.UTF8String), screen);$//'; }
nodefault() { sed 's/        WDSBSize(sizes, d.width \* screen, d.height \* screen, screen);/        (void)d;/'; }
zeroscale() { sed 's/i.scale != 0 ? i.scale : screen/i.scale/'; }
nodock() { awk '/^static NSDictionary<NSString \*, NSArray<NSNumber \*> \*> \*WDSBSizes/ { f = 1 } f && /^    for \(UIView \*w in WDDockWindows\(\)\) WDDockIconViews/ { f = 0; next } { print }'; }
noprefix() { sed 's/ || !\[(NSString \*)key hasPrefix:bundleID\]) continue;/) continue;/'; }
anyshape() { sed 's/"cachedMaskImageKeyWithIdentifier:andSize:andScale:", "@48@0:8@16{CGSize=dd}24d40")/"cachedMaskImageKeyWithIdentifier:andSize:andScale:", method_getTypeEncoding(class_getClassMethod(loader, sel_registerName("cachedMaskImageKeyWithIdentifier:andSize:andScale:"))) ?: "")/'; }
anyinfo() { sed 's/if (sig.methodReturnLength != sizeof(WDSBInfo)) return;/if (!sig) return;/; s/if (!WDSBHas(o, "iconImageInfo", "{SBIconImageInfo={CGSize=dd}dd}16@0:8")) return;/if (![o respondsToSelector:sel_registerName("iconImageInfo")]) return;/'; }
wipe() { sed 's/        \[(NSCache \*)cache removeObjectForKey:key\];/        [(NSCache *)cache removeAllObjects];/'; }
nostock() { sed 's/^    BOOL dropStock = WDSBHas(snapshot, "invalidateStockIconForIdentifier:", "v24@0:8@16");$/    BOOL dropStock = NO; (void)snapshot;/'; }
anystock() { sed 's/WDSBHas(snapshot, "invalidateStockIconForIdentifier:", "v24@0:8@16")/[snapshot respondsToSelector:sel_registerName("invalidateStockIconForIdentifier:")]/'; }
anyapp() { awk '/^static void WDShowNewIcon\(NSString \*bundleID, int pass\) \{$/ { print; getline; if ($0 ~ /MSBDWebAppIDIsOurs/) next } { print }'; }
mtfrun "SnowBoard's entries dropped after the reload" after
mtfrun "the shown views' sizes not asked" noviews
mtfrun "a shown view's own image cache not asked" noviewcache
mtfrun "SpringBoard's switcher / notification / table caches not asked" nocaches
mtfrun "the icon manager's cache not asked" nomgrcache
mtfrun "the default icon size in pixels (SnowBoard's picture-view key) not dropped" nodefault
mtfrun "a zero scale kept as zero (SnowBoard reads the screen's)" zeroscale
mtfrun "the Dock's views not asked" nodock
mtfrun "a key of another app removed" noprefix
mtfrun "SnowBoard's key maker of any shape called" anyshape
mtfrun "an -iconImageInfo of any shape read" anyinfo
mtfrun "SnowBoard's whole masked cache emptied" wipe
mtfrun "SnowBoard 2.0's own per-app stock drop not called" nostock
mtfrun "a stock drop of another shape called" anystock
mtfrun "SnowBoard's entries dropped for an app not of the record" anyapp
[ $fails = 0 ] && echo "test-webappsnowboard: all checks pass" || { echo "failed:"; head -5 "$W/fails.txt" 2>/dev/null; echo "test-webappsnowboard: checks FAILED"; exit 1; }
