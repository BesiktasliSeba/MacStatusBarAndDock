#!/bin/bash
# FEATURE: hidden-apps
# Mac test (Mac Catalyst): no picture we keep of a window shows an app locked or hidden with Face ID, also when it was locked after the picture was taken
# and when iPadOS's lists can not be read (see test-lockedpicture.m). The real functions; then made-to-fail copies. LP_TREE: another tree, e.g. the
# code before (what is not in it is stood in for by nothing).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
T=$(cd "${LP_TREE:-..}" && pwd); W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
cutfn() { awk -v s="$2" '!f && (index($0, s) == 1 || index($0, "MSBD_STAGE_MODULE_SHARED " substr(s, 8)) == 1) {f=1} f {print; n += gsub(/\{/, "{"); n -= gsub(/\}/, "}"); if (n <= 0) exit}' "$1"; }
line() { awk -v h="$2" 'index($0, h) == 1 {print; exit}' "$1"; }
run() {   # $1 the tree, $2 work dir, $3 quiet
  local S="$1/statusbar/MSBDStageModel.x" M="$1/statusbar/MSBDMacSwitcher.m" d=$2 h
  mkdir -p "$d"; cp "$1/common/HiddenApps.h" "$1/common/RecentStripRule.h" "$1/statusbar/SMWindowKey.h" "$d/"; : > "$d/locked-real.inc"
  need() { [ -s "$d/one" ] && cat "$d/one" >> "$d/locked-real.inc" || { echo "FAIL  the code has no \"$1\""; return 1; }; }
  for h in 'static char kSMMinPlaceKey,' 'static char kSMGrowToKey,' 'MSBD_STAGE_MODULE_SHARED NSMutableDictionary<NSString *, UIView *> *gSMGrowing;'; do line "$S" "$h" > "$d/one"; need "$h" || return 99; done
  for h in 'static void DMSMFreeMinPictures(NSString *why) {' 'static void DMSMWatchMemoryForPictures(void) {' \
           'static void DMSMKeepMinPicture(NSString *key, UIView *card, UIView *bar, CGRect cardR, CGRect barR, CGRect full, UIView *root) {' \
           'static void DMSMGrowFromDockSince(NSString *key, int tries, CFTimeInterval askedAt) {' 'static void DMSMGrowFromDock(NSString *key, int tries) {' 'static void DMSMGrowFromDockAtTap(NSString *key) {'; do
    cutfn "$S" "$h" > "$d/one"; need "$h" || return 99; done
  for h in 'static NSArray *DMMSWWindowSet(NSInteger did) {' 'static BOOL DMWinCardPicture(UIView *stage, NSString *b, NSString *why) {' 'static void DMWinCardAdopt(NSString *b, id handle) {' \
           'static void DMMSWDropProtectedPictures(void) {' 'static BOOL DMRStripPicAllowed(NSString *k) {' 'static void DMRStripPicForget(NSString *k) {' \
           'static void DMRStripPicture(UIView *stage, NSString *k, NSString *why) {' 'static void DMRStripCardPicture(DMRStripCard *c) {' \
           'static void DMRStripCardRefresh(NSString *k) {' 'static void DMRStripDropProtected(void) {'; do
    cutfn "$M" "$h" > "$d/one"
    if [ ! -s "$d/one" ]; then case "$h" in *PicAllowed*|*PicForget*) continue ;; *) echo "${h%\{}{ }   // (not in this source)" > "$d/one" ;; esac; fi
    need "$h" || return 99
  done
  sed -i '' 's/DMSMKeyText(key)/key/g' "$d/locked-real.inc"
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -Wall \
        -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$d" -framework UIKit -framework CoreGraphics -framework QuartzCore \
        -o "$d/t" test-lockedpicture.m 2> "$d/cc.txt" || { grep error "$d/cc.txt" | head -8; echo "FAIL  the real code did not build"; return 99; }
  if [ -n "$3" ]; then "$d/t" > /dev/null 2>&1; else "$d/t" 2>/dev/null; fi
}
run "$T" "$W/real" || rc=1
# (the sites the run cannot reach)
M="$T/statusbar/MSBDMacSwitcher.m"; S="$T/statusbar/MSBDStageModel.x"
site() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
site "the Mac Switcher's row of desktops is built without a locked app's pictures, each time" "cutfn '$M' 'static UIView *DMMSWBuildStrip(UIView *root, CGRect b) {' | sed -n 2p | grep -qF 'DMMSWDropProtectedPictures();'"
site "an app hidden with Face ID gets no App Switcher card for its window" \
  "cutfn '$M' 'static void DMWinCardsTick(void) {' | awk '/\[MSBDSystemHiddenApps\(\) containsObject:b\]\) continue;/ {a=NR} /DMWinCardAsk\(sw, st, b, sid/ {b=NR} END {exit !(a && b && a < b)}'"
site "the strip on screen looks for an app locked since, before it rests" \
  "cutfn '$M' '__attribute__((noinline)) static void DMRStripTick(void) {' | awk '/MSBDHACanLock\(\)\) \{ lockedAt = now; DMRStripDropProtected\(\); \}/ {a=NR} /MSBDRStripTickWorks\(sig/ {b=NR} END {exit !(a && b && a < b)}'"
site "only these places keep a picture of a minimized Stage Manager window, and only one takes it out to draw it" \
  "[ \$(cat '$T'/statusbar/*.x '$T'/statusbar/*.m '$T'/statusbar/*.h | grep -c 'gSMMinPictures\[[a-zA-Z]*\] = ') = 1 ] && [ \$(cat '$T'/statusbar/*.x | grep -c 'gSMGrowing\[key\] = keep;') = 1 ]"
if [ -z "${LP_TREE:-}" ]; then
  mtf() {   # $1 number, $2 what, $3 file, $4 perl expression
    local d="$W/m$1"; mkdir -p "$d/statusbar" "$d/common"
    cp ../common/HiddenApps.h ../common/RecentStripRule.h "$d/common/"; cp ../statusbar/SMWindowKey.h ../statusbar/MSBDStageModel.x ../statusbar/MSBDMacSwitcher.m "$d/statusbar/"
    perl -0pi -e "$4" "$d/$3"; cmp -s "$d/$3" "../$3" && { echo "FAIL  made-to-fail copy \"$2\": nothing changed"; touch "$W/bad"; return; }
    run "$d" "$d/w" q > "$d/say"; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $2 ($n check(s) fail)"; else echo "FAIL  not caught: $2 ($n) $(cat "$d/say")"; touch "$W/bad"; fi
  }
  A=statusbar/MSBDStageModel.x; B=statusbar/MSBDMacSwitcher.m; C=common/HiddenApps.h
  mtf 1 "a locked app's window pictured as it is minimized" $A 's/    if \(!MSBDAppPictureAllowed\(DMSMKeyBundle\(key\)\)\) \{\n/    if (0) {\n/' &
  mtf 2 "a kept picture drawn although the app was locked since" $A 's/ \|\| !MSBDAppPictureAllowed\(DMSMKeyBundle\(key\)\)\) \{ \[gSMMin/) { [gSMMin/' &
  mtf 3 "lists that can not be read taken for empty" $C 's/bundle\.length && hiddenRead && lockedRead && /bundle.length && /' &
  wait
  mtf 4 "the Mac Switcher keeps them" $B 's/if \(!MSBDAppPictureAllowed\(DMSMKeyBundle\(k\) \?: k\)\) return YES; return NO; \};/if (0) return YES; return NO; };/' &
  mtf 5 "the strip draws a kept picture" $B 's/(if \(!members && gRStripPics\[c\.key\] && )!DMRStripPicAllowed\(c\.key\)/${1}0/' &
  mtf 6 "the strip keeps a picture that comes late" $B 's/if \(!DMRStripOn\(\) \|\| !DMRStripPicAllowed\(k2\)\) return;/if (!DMRStripOn()) return;/' &
  wait
  mtf 9 "a desktop's full-screen app not counted (up to 1.9.5.2)" $B 's/    if \(fs && !\[a containsObject:fs\]\) \[a addObject:fs\];\n//' &
  mtf 10 "a locked app's window pictured for its card" $B 's/    if \(!MSBDAppPictureAllowed\(b\)\) return NO;[^\n]*\n//' &
  mtf 11 "iPadOS's picture of a locked app kept for its card" $B 's/    if \(!MSBDAppPictureAllowed\(b\)\) return;[^\n]*\n//' &
  wait
  mtf 7 "iPadOS 15 to 17 without pictures" $C 's/    if \(!MSBDHACanLock\(\)\) return YES;/    if (0) return YES;/' &
  mtf 8 "two pictures of one window cross at the Dock" $A 's/    if \(goingIn\.superview\) \{[^\n]*\n//' &
  wait; [ ! -e "$W/bad" ] || rc=1
fi
[ $rc = 0 ] && echo "test-lockedpicture: all pass" || echo "test-lockedpicture: FAILED"
exit $rc
