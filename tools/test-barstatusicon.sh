#!/bin/bash
# test-barstatusicon.sh: which views in the status bar count as status icons (1.9.5.2, 569: our Wi-Fi, bell and SSH icons slid to the bar's middle when
# the pointer lit iPadOS's activity icon) -- see test-barstatusicon.m. Mac Catalyst, the real UIKit; the code is cut out of statusbar/*.x (BSI_ROOT:
# another tree, e.g. one before the repair, which must fail). Then made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d "${TMPDIR:-/tmp}/bsi.XXXXXX") || exit 1; trap 'rm -rf "${W:?}"' EXIT
HERE=$PWD; ROOT=${BSI_ROOT:-..}

fn() { awk -v h="$2" 'index($0, h) == 1 { f = 1 } f { print } f && /^[}]/ { exit }' "$1"; }
part() { awk -v a="$2" -v b="$3" '!f && index($0, a) { f = 1 } f && index($0, b) { exit } f { print }' "$1"; }
cut_code() {   # $1 the folder with StatusBar.x, MSBDBarLook.x, MSBDBarLayout.x; $2 where the pieces go
  local s=$1 d=$2 f
  { /usr/bin/grep -E '^static inline BOOL DMBarRTL\(' "$s/StatusBar.x"; fn "$s/StatusBar.x" 'static inline CGRect DMBarRect('; /usr/bin/grep -E '^static inline CGFloat DMBarLead\(' "$s/StatusBar.x"; } > "$d/bsi-rects.inc"
  { fn "$s/MSBDBarLook.x" 'MSBD_MENU_BAR_SHARED UIView *DMTrailingContainer(UIView *fg) {'; fn "$s/MSBDBarLook.x" 'MSBD_MENU_BAR_SHARED BOOL DMStatusIconShown('; } | sed 's/^MSBD_MENU_BAR_SHARED /static /' > "$d/bsi-group.inc"
  fn "$s/MSBDBarLook.x" 'static BOOL DMStartupLockScreenDressed(UIView *fg) {' > "$d/bsi-startup.inc"
  part "$s/MSBDBarLayout.x" '        CGFloat left = CGFLOAT_MAX;' '        CGFloat iconsLead = left;' > "$d/bsi-layout.inc"
  part "$s/MSBDBarLook.x" '    __block CGFloat left = CGFLOAT_MAX;' '    // our own icons (VPN, then later SSH)' > "$d/bsi-lock.inc"
  part "$s/MSBDBarLayout.x" '    CGFloat clockEdge = clockLeft;' '    // The Control Center icon (Battery Menu on' > "$d/bsi-clock.inc"
  awk '/^%group BarPointerLight$/ { g = 1; next } g && /^%end$/ { exit } g && !/^%hook/ { print }' "$s/MSBDBarLook.x" | sed 's/return %orig;/return [self origStyle];/; s/DMCall(self,/DMCall((id)self,/' > "$d/bsi-pointer.inc"
  [ -s "$d/bsi-pointer.inc" ] || echo '- (id)pointerInteraction:(id)i styleForRegion:(id)r { return [self origStyle]; }   // (before the repair: no hook)' > "$d/bsi-pointer.inc"
  # the pill's hooks as methods of a class of the test's: %orig is what its parent class (iPadOS's part, in the test) answers
  { fn "$s/MSBDBarLook.x" 'static BOOL DMHideStockActivity(id item) {'; fn "$s/MSBDBarLook.x" 'static CGFloat DMStockPillScale(id item) {'
    fn "$s/MSBDBarLook.x" 'static void DMStockPillIconFollowsBar(id item, id displayItem) {'; fn "$s/MSBDBarLook.x" 'static void DMStockPillsFollowBar(id bar) {'; } > "$d/bsi-pillrules.inc"
  for f in StockPillItem StockPillItem17; do
    echo "@interface Test$f : TestPill"; echo "@end"; echo "@implementation Test$f"
    awk -v g="%group $f" '$0 == g { on = 1; next } on && /^%end$/ { exit } on && !/^%hook/ { print }' "$s/MSBDBarLook.x" |
      perl -ne 'if (/^- \([^)]*\)(.*?)\s*\{/) { my $h = $1; $sup = ""; while ($h =~ /(\w+)(?::\([^)]*\)(\w+))?/g) { $sup .= defined $2 ? "$1:$2 " : $1; } } s/%orig/[super $sup]/g; print'
    echo "@end"
  done > "$d/bsi-pill.inc"
  /usr/bin/grep -q 'DMStockPillIconFollowsBar' "$d/bsi-pillrules.inc" || echo 'static void DMStockPillsFollowBar(id bar) {}   // (before the repair: none)' >> "$d/bsi-pillrules.inc"
  { fn "$s/MSBDBarLook.x" 'static BOOL DMBarHalfWithoutClock('; fn "$s/MSBDBarLook.x" 'static void DMStatusIconsUpdated(id bar) {'; } > "$d/bsi-half.inc"   # (the first: 1.9.5.2)
  for f in rects group startup layout lock clock pillrules pill half; do [ -s "$d/bsi-$f.inc" ] || { echo "FAIL  the code for bsi-$f.inc was not found in $s"; return 1; }; done
}
run() {   # $1 the folder with the .x files, $2 the header, $3 work dir, $4 quiet: the number of failed checks (99: not built)
  local d=$3 q=$4 n out
  mkdir -p "$d"; cut_code "$1" "$d" || return 99
  cp "$2" "$d/BarStatusIcon.h"
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -I"$d" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -o "$d/t" test-barstatusicon.m 2> "$d/cc.txt" \
    || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$d/cc.txt" ] && [ -z "$q" ] && { echo "FAIL  warnings:"; cat "$d/cc.txt"; return 97; }
  out=$("$d/t" 2>&1); n=$?
  [ -n "$q" ] || echo "$out"
  [ -n "$q" ] && echo "$out" | /usr/bin/grep '^FAIL' | head -2 | sed 's/^/      /'
  [ $n -ge 128 ] && { echo "FAIL  ended by signal $((n - 128))"; n=98; }
  return $n
}
run "$ROOT/statusbar" ../common/BarStatusIcon.h "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-barstatusicon: all pass" || echo "test-barstatusicon: FAILED ($rc check(s))"
[ -n "${BSI_ROOT:-}" ] || [ -n "${BSI_QUICK:-}" ] || [ $rc -ge 97 ] && exit $((rc > 0))
echo "-- made-to-fail copies (each must fail)"
k=0
mtf() {   # $1 what, $2 the file (a name in statusbar/, or BarStatusIcon.h), $3 perl expression on it (the whole file at once)
  local d="$W/m$((++k))" f; mkdir -p "$d/s"
  for f in StatusBar.x MSBDBarLook.x MSBDBarLayout.x; do cp "../statusbar/$f" "$d/s/$f"; done; cp ../common/BarStatusIcon.h "$d/s/BarStatusIcon.h"
  perl -0777 -pi -e "$3" "$d/s/$2"
  if cmp -s "$d/s/$2" "../statusbar/$2" 2>/dev/null || cmp -s "$d/s/$2" "../common/$2" 2>/dev/null; then echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; fi
  run "$d/s" "$d/s/BarStatusIcon.h" "$d/w" q; local n=$?
  if [ $n -gt 0 ] && [ $n -lt 97 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
}
OLD='(sub.hidden || sub.alpha < 0.05 || sub.bounds.size.width < 1.0)'
mtf "the bar's layout takes any view of 1 pt for an icon (as before 1.9.5.2)" MSBDBarLayout.x "s/if \(!DMStatusIconShown\(sub, item\)\) continue;/if $OLD continue;/"
mtf "the Lock Screen's layout does" MSBDBarLook.x "s/if \(!DMStatusIconShown\(sub, item\)\) continue;/if $OLD continue;/"
mtf "the start's look at the Lock Screen's bar does" MSBDBarLook.x 's/if \(DMStatusIconShown\(sub, item\)\) return YES;/if (!sub.hidden && sub.alpha >= 0.05 && sub.bounds.size.width >= 1.0) return YES;/'
mtf "any view in the other regions counts" MSBDBarLayout.x 's/if \(!DMStatusIconShown\(v, item\)\) continue;/if (v.hidden || v.alpha < 0.05 || v.bounds.size.width < 1.0) continue;/'
mtf "the region with the most views is the icons'" MSBDBarLook.x 's/NSUInteger icons = [^;]*;/NSUInteger icons = 0;/'
mtf "the clock's region takes the pointer's helper for a part of the clock" MSBDBarLayout.x 's/ \|\| MSBDBarIsPointerHelper\(extra\)//'
mtf "only 16's names are known" BarStatusIcon.h 's/objc_getProtocol\("STUIStatusBarDisplayable"\) \?: //'
mtf "helpers count where no protocol is known" BarStatusIcon.h 's/if \(!v \|\| MSBDBarIsPointerHelper\(v\)\) return NO;/if (!v) return NO;/'
mtf "another tweak's icon no longer counts" BarStatusIcon.h 's/return !MSBDBarClassIsApples\(\[v class\]\);/return NO;/'
mtf "iPadOS's plain views count" BarStatusIcon.h 's/return !MSBDBarClassIsApples\(\[v class\]\);/return YES;/'
mtf "the pointer's light stays with the Mac pointer" MSBDBarLook.x 's/if \(!DMButtonPointerEffects\(\) && /if (0 && !DMButtonPointerEffects() && /'
mtf "the light goes with iPadOS's pointer too" MSBDBarLook.x 's/if \(!DMButtonPointerEffects\(\) && !DMTestFlag\("\/tmp\/msb-barlight"\)\)/if (!DMTestFlag("\/tmp\/msb-barlight"))/'
mtf "the light goes from bars that are not ours" MSBDBarLook.x 's/ && \(objc_getAssociatedObject\(fg, kLogoKey\) \|\| \[objc_getAssociatedObject\(fg, kHoldKey\) boolValue\]\)\) return nil;/) return nil;/'
mtf "the pulse stays on 15/16" MSBDBarLook.x 's/(_shouldPulseForActivityType:[^\n]*\n)[^\n]*return NO;\n/$1/'
mtf "the pulse stays on 17+" MSBDBarLook.x 's/(_shouldPulseBackgroundForActivityWithIdentifier:[^\n]*\n)[^\n]*return NO;\n/$1/'
mtf "the visual effect stays on 17+" MSBDBarLook.x 's/(_visualEffectForActivityWithIdentifier:[^\n]*\n)[^\n]*return nil;\n/$1/'
mtf "an activity icon made in our bar stays white" MSBDBarLook.x 's/    DMStockPillIconFollowsBar\(self, made\);\n//g'
mtf "one made before the bar was ours stays white" MSBDBarLook.x 's/if \(\[item isKindOfClass:pill\]\) DMStockPillIconFollowsBar\(item, di\);/;/'
mtf "the colour changes in every bar" MSBDBarLook.x 's/id own = DMHideStockActivity\(item\) \? /id own = 1 ? /'
mtf "the bell in Split View's second half is not placed again (as before 1.9.5.2)" MSBDBarLook.x 's/ \|\| DMBarHalfWithoutClock\(fg\)//'
mtf "a bar still being set up is laid out too" MSBDBarLook.x 's/ && objc_getAssociatedObject\(fg, kHoldGaveUpKey\) && !DMBarLockedNow/ && !DMBarLockedNow/'
mtf "the Lock Screen's bar is laid out too" MSBDBarLook.x 's/kHoldGaveUpKey\) && !DMBarLockedNow\(\)/kHoldGaveUpKey)/'
[ $rc = 0 ] && echo "test-barstatusicon: done, all pass" || echo "test-barstatusicon: FAILED"
exit $((rc > 0))
