#!/bin/bash
# Mac test of one row without room in a UIKit list (statusbar/macstatusbarsettings/SidebarHide18.m; brief 0478b, target 1.9.4): iPadOS 18's Settings
# draws its sidebar with UIKit's list layout, and Mac Catalyst has the same one, so the real file runs here in a list like it (test-sidebarhide18.m,
# no window). Then made-to-fail copies of the file, each of which must be caught. Needs macOS 13 or later (Catalyst 16).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
D=statusbar/macstatusbarsettings
mkdir -p "$W/$D" "$W/tools"
cp ../$D/SidebarHide18.h "$W/$D/"; cp test-sidebarhide18.m "$W/tools/"
build() {   # <SidebarHide18.m> <out>
  cp "$1" "$W/$D/SidebarHide18.m"
  clang -target "$(uname -m)-apple-ios16.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -O1 -Wall -Werror \
        -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics -o "$2" "$W/tools/test-sidebarhide18.m" "$W/$D/SidebarHide18.m" 2> "$W/cc.txt" || { cat "$W/cc.txt"; return 1; }
}
build ../$D/SidebarHide18.m "$W/t" || { echo "FAIL  the real file does not build"; exit 1; }
"$W/t" || exit 1
fails=0
mutant() {   # <label> <perl -0pe expression>
  perl -0pe "$2" ../$D/SidebarHide18.m > "$W/m.m"
  if cmp -s ../$D/SidebarHide18.m "$W/m.m"; then echo "FAIL  made-to-fail '$1' changed nothing"; fails=1; return; fi
  build "$W/m.m" "$W/m" > /dev/null || { echo "FAIL  made-to-fail '$1' does not build"; fails=1; return; }
  if perl -e 'alarm 60; exec @ARGV' "$W/m" > /dev/null 2>&1; then echo "FAIL  made-to-fail '$1' was not caught"; fails=1; else echo "ok    made-to-fail '$1' caught"; fi
}
mutant "the row keeps its height"            's/wants\.size = CGSizeMake\(wants\.size\.width, 0\);/(void)wants;/'
mutant "a flat row still in the list"        's/if \(!IsOf\(a, ch\)\) \[out addObject/[out addObject/'
mutant "its own line left"                   's/&& IsRow\(a\); \}/\&\& a.representedElementCategory == UICollectionElementCategoryCell; }/'
mutant "a line under the new last row"       's/return last \|\| c\.lit \?/return c.lit ?/'
mutant "a line above a lit row"              's/return last \|\| c\.lit \?/return last ?/'
mutant "lit itself, no line beside it"       's/ : Shown\(a\);/ : (0 ? Shown(a) : a);/'
mutant "a line below a lit row"              's/c\.lit = Lit\(lay, c\.row\.item - 1, c\.row\.section\) \|\| /c.lit = /'
mutant "no round corners handed over"        's/if \(want != is &&/if (0 \&\& want != is \&\&/'
mutant "corners at the wrong end"            's/below = p\.item == c\.row\.item \+ 1 && c\.row\.item == 0/below = p.item == c.row.item + 1/'
mutant "every list, not this one"            's/if \(r\.section != NSNotFound && p\.length == 2/if (p.length == 2 \&\& (r = (MSBDSH18Row){1, 2, 4}).section == 1/'
[ $fails = 0 ] && echo "test-sidebarhide18: ALL PASSED" || exit 1
