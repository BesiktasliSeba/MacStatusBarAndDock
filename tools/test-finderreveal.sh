#!/bin/bash
# FEATURE: finder-native
# test-finderreveal.sh: Direct-linked Mac Catalyst test of a Finder window's selection as it is SHOWN (Wave 1 M11 MSBDNativeWindowFinder.o).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M0=${FR_MODULE_M:-../statusbar/MSBDNativeWindowFinder.m}; R0=crashmap-rules.txt

fn() {
  awk -v h="$2" -v win="$3" '
    /^@implementation DMFinderWindow \{/ { inwin = 1 }
    inwin && /^@end/ { inwin = 0 }
    !f && index($0, h) == 1 && (win == "" || inwin) { f = 1; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); print; if (o > 0 && o == c) exit; next }
    f { print }
    f && /^[}]/ { exit }' "$1"
}

MFLAGS=(-target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-const-variable -Werror=implicit-function-declaration -Werror=objc-method-access -DDEBUG=1 -DMSBD_M11_UNIT_TEST=1)
LFLAGS=(-L"$SDK/System/iOSSupport/usr/lib" -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework QuickLook -framework UniformTypeIdentifiers -framework ImageIO -framework AudioToolbox -framework CoreText -framework IOKit)
cat > "$W/pch.h" <<'PCHEOF'
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuickLook/QuickLook.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreText/CoreText.h>
#import <IOKit/IOKitLib.h>
#import <objc/runtime.h>
#import <objc/message.h>
PCHEOF
xcrun clang "${MFLAGS[@]}" -O0 -x objective-c-header "$W/pch.h" -o "$W/pch.h.pch"
clang "${MFLAGS[@]}" -O0 -c "$M0" -o "$W/m11_base.o"
clang "${MFLAGS[@]}" -O0 -c MSBDNativeTestStubs.m -o "$W/stubs.o"
clang "${MFLAGS[@]}" -O0 -c test-finderreveal.m -o "$W/test.o"

run() {   # $1 MSBDNativeWindowFinder.m, $2 work dir, $3 quiet
  local M=$1 d=$2 q=$3 out n=0 s=0 body m11_o="$W/m11_base.o"
  mkdir -p "$d"
  ck() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; s=$((s + 1)); fi; }
  body=$(awk '/^@implementation DMFinderWindow \{/{f=1} f&&/^@end/{exit} f' "$M")
  local stray
  stray=$(printf '%s\n' "$body" | grep -n 'reloadData\]\|reloadRowsAtIndexPaths:\|reloadItemsAtIndexPaths:' | grep -v '\[_sidebar reloadData\]\|\[_ql reloadData\]' \
          | grep -v -F -- '- (void)reload { if (!_resortShownOnly || !_icons) [_list reloadData]; if (!_resortShownOnly || _icons) [_grid reloadData]; [self dm_showSelection]; }' \
          | grep -v -F -- 'if (v == _list) { if (rows) [_list reloadRowsAtIndexPaths:rows withRowAnimation:UITableViewRowAnimationNone]; else [_list reloadData]; }' \
          | grep -v -F -- 'else if (v == _grid) { if (rows) [_grid reloadItemsAtIndexPaths:rows]; else [_grid reloadData]; }' | wc -l | tr -d ' ')
  ck "MSBDNativeWindowFinder.m: every reload of a Finder window's list or icons is -reload's or -dm_reload:rows:'s ($stray other)" "[ \"$stray\" = 0 ]"
  local rl; rl=$(fn "$M" '- (void)dm_reload:(UIScrollView *)v rows:(NSArray<NSIndexPath *> *)rows {' win)
  ck "  ... -dm_reload:rows: shows _sel again in the rows it reloaded, and in the whole view after a full reload" \
     "printf '%s\n' \"\$rl\" | grep -qF 'if (rows) { for (NSIndexPath *ip in rows) [self dm_showSelectionAt:ip.item in:v]; return; }' && printf '%s\n' \"\$rl\" | grep -qF 'if ([_sel containsObject:_items[i].path]) [self dm_showSelectionAt:i in:v];'"
  local lay; lay=$(fn "$M" '- (void)setItems:(NSArray *)items error:(NSError *)err {' win | grep -v '^ *//' | sed -n 2p)
  ck "MSBDNativeWindowFinder.m: -setItems:error: lays the window out before anything else" "[ \"\$lay\" = '    [self layoutIfNeeded];' ]"
  local dl; dl=$(fn "$M" '- (void)dm_list {' win)
  ck "MSBDNativeWindowFinder.m: -dm_list reads on a background queue and shows the listing from the main queue" \
     "printf '%s\n' \"\$dl\" | grep -qF 'dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{' && printf '%s\n' \"\$dl\" | grep -qF 'dispatch_async(dispatch_get_main_queue(), ^{' && printf '%s\n' \"\$dl\" | grep -qF '[s setItems:items error:err];'"
  local show; show=$(awk '/^@implementation DMNativeWindow \{/{f=1} f&&/^- \(void\)show \{/{g=1} g{print} g&&/^}/{exit}' "$M")
  ck "MSBDNativeWindowFinder.m: -show lays out only a hidden layer" \
     "printf '%s\n' \"\$show\" | grep -qF 'if (gNativeLayer.hidden) { gNativeLayer.hidden = NO; [gNativeLayer layoutIfNeeded]; }' && [ \"\$(printf '%s\n' \"\$show\" | grep -c 'layoutIfNeeded')\" = 1 ]"
  local cm
  cm=$(python3 -I - "$R0" "$M" <<'PY'
import os, sys
rules_path, fh = sys.argv[1:3]
src = open('make-crashmap.py').read().rstrip(); assert src.endswith('main()')
g = {'__name__': 'frmap'}; exec(compile(src[:-len('main()')], 'make-crashmap.py', 'exec'), g)
targets, images, rules, titles = g['load_rules'](rules_path)
hits = [0] * len(rules)
def where(path, head):
    for i, t in enumerate(open(path, errors='replace'), 1):
        if t.startswith(head): return i
    return 0
bad = 0
for sym, head in (('-[DMFinderWindow dm_reload:rows:]', '- (void)dm_reload:(UIScrollView *)v rows:'), ('-[DMFinderWindow dm_showSelectionAt:in:]', '- (void)dm_showSelectionAt:(NSInteger)i in:'),
                  ('-[DMFinderWindow setItems:error:]', '- (void)setItems:(NSArray *)items error:'), ('_DMFinderStackReveal', 'static void DMFinderStackReveal(')):
    n = where(fh, head)
    if not n: print('MISSING %s' % sym); bad += 1; continue
    g['_paths'] = {'MSBDNativeWindowFinder.m': fh}; g['_headers'].pop('MSBDNativeWindowFinder.m', None)
    t = g['classify']('MacStatusBarCore', sym, 'MSBDNativeWindowFinder.m', g['section_of'](os.path.dirname(fh), 'MSBDNativeWindowFinder.m', n), rules, images['MacStatusBarCore']['target'], hits)
    if t != 'finder': print('WRONG %s -> %s' % (sym, t)); bad += 1
print('BAD %d' % bad)
PY
)
  ck "crashmap-rules.txt: -dm_reload:rows:, -dm_showSelectionAt:in:, -setItems:error: and DMFinderStackReveal fall under Finder ($(printf '%s' "$cm" | tr '\n' ' '))" \
     "printf '%s\n' \"\$cm\" | grep -qx 'BAD 0'"

  if [ "$M" != "$M0" ]; then
    mkdir -p "$d/statusbar"; ln -s "$(cd ../common && pwd)" "$d/common"
    cp ../statusbar/MSBDNativeWindowFinder.h ../statusbar/MacFolder.h ../statusbar/MSBDCoreInternal.h ../statusbar/Ext15Desktop.h ../statusbar/TitleBarRule.h ../statusbar/WindowSnap.h ../statusbar/Finder*.h ../statusbar/ArchiveChannel.h ../statusbar/MSBDGenie.h ../statusbar/MSBDTilePlace.h "$d/statusbar/"
    cp "$M" "$d/statusbar/MSBDNativeWindowFinder.m"
    clang "${MFLAGS[@]}" -O0 -include-pch "$W/pch.h.pch" -c "$d/statusbar/MSBDNativeWindowFinder.m" -o "$d/m11.o" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  module did not build"; return 99; }
    [ -s "$d/cc.txt" ] && { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  warnings building module"; s=$((s + 1)); }
    m11_o="$d/m11.o"
  fi
  clang "${MFLAGS[@]}" "${LFLAGS[@]}" "$m11_o" "$W/stubs.o" "$W/test.o" -o "$d/t" 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  link failed"; return 99; }
  out=$("$d/t"); n=$?
  [ -n "$q" ] || echo "$out"
  [ $n -ge 99 ] && return 99
  return $((n + s))
}

run "$M0" "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-finderreveal: all checks pass" || echo "test-finderreveal: $rc check(s) FAILED"
if [ -z "$FR_MODULE_M" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0; bad=0
  mtf() {
    local d="$W/m$((++k))" c="$W/m$k/MSBDNativeWindowFinder.m"
    mkdir -p "$d"
    perl -0pe "$2" "$M0" > "$c"
    cmp -s "$c" "$M0" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; bad=1; return; }
    run "$c" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1"; bad=1; fi
  }
  mtf "a listing shown in a window not laid out yet" 's/\n    \[self layoutIfNeeded\];\n    _all = DMFinderSorted/\n    _all = DMFinderSorted/'
  mtf "the width's reload without the selection shown again" 's/if \(widthChanged\) \[self dm_reload:_list rows:nil\];/if (widthChanged) [_list reloadData];/'
  mtf "a list thumbnail's row reloaded without the selection" 's/\[ws dm_reload:t rows:\@\[ip\]\];/[t reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];/'
  mtf "an icon's thumbnail reloaded without the selection" 's/\[ws dm_reload:c rows:\@\[ip\]\];/[c reloadItemsAtIndexPaths:@[ip]];/'
  mtf "-dm_reload:rows: shows nothing again after a row's reload" 's/    if \(rows\) \{ for \(NSIndexPath \*ip in rows\) \[self dm_showSelectionAt:ip\.item in:v\]; return; \}\n/    if (rows) return;\n/'
  mtf "-dm_reload:rows: shows nothing again after a full reload" 's/if \(\[_sel containsObject:_items\[i\]\.path\]\) \[self dm_showSelectionAt:i in:v\];/(void)i;/'
  mtf "-dm_showSelectionAt:in: shows every row selected" 's/(- \(void\)dm_showSelectionAt:\(NSInteger\)i in:\(UIScrollView \*\)v \{\n    if \(i < 0 \|\| i >= \(NSInteger\)_items\.count\) return;\n    BOOL on = )\[_sel containsObject:_items\[i\]\.path\];/$1YES;/'
  mtf "-dm_showSelection no longer shows the icons" 's/\{ \[self dm_showSelectionAt:i in:_list\]; \[self dm_showSelectionAt:i in:_grid\]; \}/{ [self dm_showSelectionAt:i in:_list]; }/'
  mtf "Show in Enclosing Folder's new window without its pending selection" 's/f = DMFinderFrontAsked\(\); if \(!\[f\.path isEqualToString:folder\]\) f = nil; \[f dm_selectPathsWhenListed:\@\[it\.path\]\];/f = DMFinderFrontAsked(); if (![f.path isEqualToString:folder]) f = nil;/'
  [ $bad = 0 ] || rc=1
fi
exit $rc
