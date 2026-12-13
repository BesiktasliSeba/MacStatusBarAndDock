#!/bin/bash
# FEATURE: finder-native
# test-findersidebarrow.sh -- Finder's sidebar rows (220, 1.8.9.11): one icon slot for every row, each icon centred in it, every
# name on one edge (common/FinderSidebarRow.h, common/FinderSideCell.h). Up to 1.8.9.10 the drive rows (the iPad, a connected
# drive: pictures) stood 3 pt left with their names 6 pt left of the symbol rows (Home, Jailbreak, Trash, iCleaner).
#  1. The rule's unit checks (-O2): @1x / @2x / @3x / 5/3x, left to right and right to left, with and without an Eject button.
#  2. The same under AddressSanitizer + UndefinedBehaviorSanitizer.
#  3. Render proof in UIKit itself (Mac Catalyst): the real DMFinderSideCell in a table set up as the sidebar's, light and dark,
#     both disk styles, right to left: icon centres within 0.5 pt, names on one edge; control: UIKit's own cell layout (the
#     code before 220) fails the same check. Pictures: set MSBD_220_SHOTS=<folder>.
#  4. Wiring: the sidebar's cells are DMFinderSideCell, UIKit's imageView / textLabel are not used for its rows; the file list's
#     icons keep their fixed 18 pt slot (every row's icon centre and name at the same x).
#  5. Made-to-fail copies of the rule and of the cell (each must fail).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-findersidebarrow.XXXXXX")
trap 'rm -rf "$W"' EXIT
R0=../common/FinderSidebarRow.h; C0=../common/FinderSideCell.h; N=../statusbar/MSBDNativeWindowFinder.m
rc=0

build_and_run() { # $1 rule header, $2 workdir, $3 flags, $4 quiet
    local R=$1 d=$2 flags=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$R" "$d/common/FinderSidebarRow.h" && cp ../common/PixelGrid.h "$d/common/" && cp test-findersidebarrow.c "$d/tools/" || return 99
    clang -std=c11 -Wall -Wextra -Werror $flags "$d/tools/test-findersidebarrow.c" -framework CoreGraphics -lm -o "$d/t" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out st
    out=$("$d/t"); st=$?
    [ -n "$q" ] || echo "$out" | grep -E '^(FAIL|[0-9]+ checks)'
    return "$st"
}

SDK=$(xcrun --sdk macosx --show-sdk-path 2>/dev/null); FW="$SDK/System/iOSSupport/System/Library/Frameworks"
ui_run() { # $1 cell header, $2 rule header, $3 workdir, $4 quiet
    local C=$1 R=$2 d=$3 q=$4
    mkdir -p "$d/common" "$d/tools"
    cp "$C" "$d/common/FinderSideCell.h" && cp "$R" "$d/common/FinderSidebarRow.h" && cp ../common/PixelGrid.h ../common/DriveIconStyle.h ../common/DriveIconDraw.h "$d/common/" \
        && cp test-findersidebarrow-ui.m "$d/tools/" || return 99
    xcrun clang -target "$(uname -m)-apple-ios15.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Werror -framework UIKit -framework CoreGraphics -framework CoreText "$d/tools/test-findersidebarrow-ui.m" -o "$d/ui" 2>"$d/cc.txt" \
        || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out st
    out=$(perl -e 'alarm 120; exec @ARGV' "$d/ui" ${MSBD_220_SHOTS:-}); st=$?
    [ -n "$q" ] || echo "$out"
    return "$st"
}

echo "-- 1. The rule (-O2)"
build_and_run "$R0" "$W/o2" "-O2" "" && echo "PASS  FinderSidebarRow.h unit checks" || { echo "FAIL  FinderSidebarRow.h unit checks"; rc=1; }

echo "-- 2. The rule under ASan + UBSan (-O1)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$R0" "$W/san" "-O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all" "" && echo "PASS  sanitizers clean" || { echo "FAIL  sanitizers"; rc=1; }

echo "-- 3. Render proof in UIKit (Mac Catalyst)"
if [ -d "$FW/UIKit.framework" ]; then
    if ui_run "$C0" "$R0" "$W/ui" ""; then echo "PASS  the sidebar's rows in UIKit: one icon column, one name edge (light, dark, both disk styles, right to left)"; else echo "FAIL  the sidebar's rows in UIKit"; rc=1; fi
else
    echo "SKIP  no Mac Catalyst UIKit in this SDK ($FW): part 3 needs the Mac"
fi

echo "-- 4. Wiring"
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
cfr() { awk '/^- \(UITableViewCell \*\)tableView:\(UITableView \*\)tv cellForRowAtIndexPath:\(NSIndexPath \*\)ip \{/{f=1} f{print} f&&/^}/{exit}' "$N"; }
side() { cfr | awk '/if \(tv == _sidebar\) \{/{f=1} f{print} f&&/^        return cell;/{exit}'; }
check "MSBDNativeWindowFinder.m includes common/FinderSideCell.h (the cell and its rule)" "grep -q '^#include \"../common/FinderSideCell.h\"' $N"
check "the sidebar's cells are DMFinderSideCell; the file list's stay plain cells" \
  "cfr | grep -q 'cell = tv == _sidebar ? \[\[DMFinderSideCell alloc\] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@\"s\"\]' && cfr | grep -q ': \[\[UITableViewCell alloc\] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@\"l\"\];'"
check "a sidebar row sets its icon and name through the cell (laid out again on reuse), never UIKit's imageView / textLabel" \
  "side | grep -q '\[side dm_setIcon:icon name:r\[@\"t\"\]\];' && ! side | grep -q 'cell\.imageView\|cell\.textLabel\|cell\.detailTextLabel'"
check "  ... the drive rows keep their 18 pt pictures by kind, the places their 13 pt symbols, tinted blue" \
  "side | grep -q 'icon = DMDrivePicture(\[sym isEqualToString:@\"externaldrive\"\] ? DMFinderDriveKind(r\[@\"p\"\]) : MSBD_DRIVE_KIND_INTERNAL, 18.0);' && side | grep -q 'icon = \[UIImage systemImageNamed:sym withConfiguration:\[UIImageSymbolConfiguration configurationWithPointSize:13.0\]\];' && side | grep -q 'side.dm_icon.tintColor = \[UIColor systemBlueColor\];'"
check "the cell lays its own views out by the rule after UIKit's pass (the content's width before an Eject button), at the view's screen scale" \
  "awk '/^- \(void\)layoutSubviews \{/{f=1} f{print} f&&/^}/{exit}' $C0 | tr -d '\n' | grep -q '\[super layoutSubviews\];.*MSBDSideRowLayout(b.size.width, b.size.height, im ? im.size : CGSizeZero, rtl, MSBDScreenScaleForView(self));.*_dm_icon.frame = f.icon;.*_dm_name.frame = f.name;'"
check "  ... a new icon or name lays the row out again (a reused cell showing another row)" \
  "awk '/^- \(void\)dm_setIcon:.*\{$/{f=1} f{print} f&&/^}/{exit}' $C0 | grep -q '\[self setNeedsLayout\];'"
check "the file list's rows (an app, a .exe, a .crt...): every icon in the same 18 pt slot at x 20, every name at x 44" \
  "cfr | grep -q 'iv.frame = CGRectMake(20, (h - 18) / 2.0, 18, 18);' && cfr | grep -q 'iv.contentMode = UIViewContentModeScaleAspectFit;' && cfr | grep -q 'n.frame = CGRectMake(44, 0, cols.nameW, h);'"
check "the rule: one slot (20 pt wide, centre 20 pt in), names at 47 pt -- where the symbol rows already were" \
  "grep -q '^#define MSBD_SIDE_SLOT_X 10.0 ' $R0 && grep -q '^#define MSBD_SIDE_SLOT_W 20.0 ' $R0 && grep -q '^#define MSBD_SIDE_NAME_X 47.0 ' $R0"

echo "-- 5. Made-to-fail copies (each must fail)"
k=0
mtf() { # $1 what, $2 perl substitution on the rule
    local d="$W/m$((++k))"; mkdir -p "$d"
    perl -0777 -pe "$2" "$R0" > "$d/FinderSidebarRow.h"
    if cmp -s "$d/FinderSidebarRow.h" "$R0"; then echo "FAIL  mutation unchanged: $1"; rc=1; return; fi
    build_and_run "$d/FinderSidebarRow.h" "$d/w" "-O2" "q"; local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
mtf "icons at the slot's leading edge (UIKit's bitmap layout) instead of centred" 's/CGFloat ix = MSBDPixelRound\(MSBDSideIconCentreX\(\) - g\.width \* 0\.5, scale\);/CGFloat ix = MSBD_SIDE_SLOT_X;/'
mtf "the name placed after the icon's own width" 's/f\.name = CGRectMake\(MSBD_SIDE_NAME_X, 0\.0, nameW, rowH\);/f.name = CGRectMake(ix + g.width + 15.0, 0.0, nameW, rowH);/'
mtf "no pixel snapping" 's/CGFloat iy = MSBDPixelRound\(\(rowH - g\.height\) \* 0\.5, scale\);/CGFloat iy = (rowH - g.height) * 0.5 + 0.3;/'
mtf "an oversized icon not scaled into the slot" 's/if \(glyph\.width \* k > MSBD_SIDE_SLOT_W\) k = MSBD_SIDE_SLOT_W \/ glyph\.width;//'
mtf "right to left not mirrored" 's/if \(rtl\) \{/if (0 \&\& rtl) {/'
mtf "a narrow row gives a negative name width" 's/if \(nameW < 0\.0\) nameW = 0\.0;//'
mtf "a nonsense icon size drawn" 's/if \(!\(glyph\.width > 0\.0\) \|\| !\(glyph\.height > 0\.0\) \|\| !isfinite\(glyph\.width\) \|\| !isfinite\(glyph\.height\)\) return CGSizeMake\(0\.0, 0\.0\);//'
if [ -d "$FW/UIKit.framework" ]; then
    d="$W/mui"; mkdir -p "$d"
    perl -0777 -pe 's/_dm_icon\.frame = f\.icon;/_dm_icon.frame = CGRectMake(f.icon.origin.x + (f.icon.size.width < 18.0 ? 0.0 : -3.0), f.icon.origin.y, f.icon.size.width, f.icon.size.height);/' "$C0" > "$d/FinderSideCell.h"
    if cmp -s "$d/FinderSideCell.h" "$C0"; then echo "FAIL  mutation unchanged: cell"; rc=1
    else ui_run "$d/FinderSideCell.h" "$R0" "$d/w" "q"; st=$?
        if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught (UIKit render): the wide icons (the drive pictures among them) 3 pt left of the slot's centre"; else echo "FAIL  not caught ($st): the UIKit render missed the wide icons moved 3 pt"; rc=1; fi
    fi
fi

[ "$rc" -eq 0 ] && echo "ALL PASS: test-findersidebarrow" || echo "FAILED: test-findersidebarrow"
exit "$rc"
