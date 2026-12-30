#!/bin/bash
# FEATURE: dock
# test-docklibraryplace.sh -- the App Library's icon next to Finder keeps its place in the Dock while the library is open: the other icons stay where they are, and the
# library closes to its icon (1.9.5.3.2, GitHub #32, found by HYWmdev; before: to the Dock's end). See test-docklibraryplace.m. The Dock's real layout run, then
# broken copies that must fail. DL_TREE: another tree (1.9.5.3.1's must fail).
cd "$(dirname "$0")" || exit 1
T0=${DL_TREE:-..}; fails=0
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-docklibraryplace.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
one() { awk -v s="$2" 'index($0, s) == 1 {print; exit}' "$1"; }
build() {   # tree, out folder
    local D=$1/dock/Dock.x h; mkdir -p "$2"
    for h in DockSide DockAppLibrary DockTrash PixelGrid; do cp "$1/common/$h.h" "$2/" || return 1; done
    {   fn "$D" 'static CGFloat DMDockHiddenLibrarySide('
        one "$D" 'static __unsafe_unretained id gDMLibraryPlaceOf'; one "$D" 'static BOOL (*o_DMShowsLibraryIcon)'; fn "$D" 'static BOOL DMShowsLibraryIcon('
        fn "$D" 'static BOOL DMDockAsks('; one "$D" 'static BOOL DMDockAsksYes('; one "$D" 'static id DMDockAsksFor('; one "$D" 'static const void *kDMLibraryPlaceHeldKey'
        fn "$D" 'static BOOL DMDockLibraryPlaceKept('
        one "$D" 'static CGRect DMDockMirrorRect('; fn "$D" 'static void DMDockMirrorMetrics('
        fn "$D" '- (void)getMetrics:(DMDockMetrics *)m forBounds:(CGRect)bounds {' | sed -e '1s/.*/static void DLGetMetrics(id self, SEL _cmd, DMDockMetrics *m, CGRect bounds) {/' -e 's/%orig(\([^;]*\));/o_getMetrics(self, _cmd, \1);/'
    } > "$2/dl-real.inc"
    grep -q '^static void DLGetMetrics' "$2/dl-real.inc" && ! grep -q '%orig' "$2/dl-real.inc" || { echo "the Dock's layout could not be cut out"; return 1; }
    cp test-docklibraryplace.m "$2/"
    clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable \
        -Werror=implicit-function-declaration -I"$2" -framework UIKit -framework CoreGraphics -framework QuartzCore -framework Foundation -o "$2/t" "$2/test-docklibraryplace.m" 2> "$2/cc" || { head -20 "$2/cc"; return 1; }
}
if build "$T0" "$W/real"; then "$W/real/t" 2>/dev/null || fails=1; else echo "FAIL  the real code does not build"; exit 1; fi
broken() {   # what, file, perl expression, the row that must fail
    local d="$W/b$((++k))"; mkdir -p "$d/common" "$d/dock"; cp ../common/DockSide.h ../common/DockAppLibrary.h ../common/DockTrash.h ../common/PixelGrid.h "$d/common/"; cp ../dock/Dock.x "$d/dock/"
    perl -0pi -e "$3" "$d/$2"
    if cmp -s "../$2" "$d/$2"; then echo "FAIL  made-to-fail: $1: the line it changes is gone"; fails=1; return; fi
    if ! build "$d" "$d/w" > "$d/log"; then tail -3 "$d/log"; echo "FAIL  made-to-fail: $1: does not build"; fails=1; return; fi
    if "$d/w/t" > "$d/out" 2>/dev/null; then echo "FAIL  made-to-fail: $1: NOT caught"; fails=1; return; fi
    if grep -q "^FAIL  .*$4" "$d/out"; then echo "PASS  made-to-fail: $1"; else echo "FAIL  made-to-fail: $1: caught, but not by \"$4\""; grep '^FAIL' "$d/out" | head -3; fails=1; fi
}
if [ -z "${DL_TREE:-}" ]; then
    k=0
    broken "the hold switch at 0 is 1.9.5.3.1" common/DockAppLibrary.h 's/#define MSBD_DOCK_LIBRARY_PLACE_SHIPPED 1/#define MSBD_DOCK_LIBRARY_PLACE_SHIPPED 0/' "it closes to where its icon is"
    broken "the place let go as the library starts to close" common/DockAppLibrary.h 's/\(libraryOpen \|\| held\)/libraryOpen/' "between"
    broken "a hidden icon counts as an open library" common/DockAppLibrary.h 's/ && \(libraryOpen \|\| held\)//' "with the library closed"
    broken "an empty place with the switch off" common/DockAppLibrary.h 's/ && iconOn//' "switched off while it is open"
    broken "the place at the Dock's end too" dock/Dock.x 's/if \(!shown && gLaunchpadLeft\)/if (!shown)/; s/MSBDDockKeepsLibraryPlace\(gLaunchpadLeft,/MSBDDockKeepsLibraryPlace(YES,/' "Next to Finder off"
    broken "yes to everybody who asks" dock/Dock.x 's/(    %orig\(m, bounds\);\n)    gDMLibraryPlaceOf = nil;\n/$1/' "for its own numbers only"
    broken "yes for every Dock" dock/Dock.x 's/return shows \|\| gDMLibraryPlaceOf == self;/return YES;/' "no empty place"
    broken "the long side asked without the place" dock/Dock.x 's/            if \(libraryPlace\) gDMLibraryPlaceOf = self;[^\n]*\n//' "nothing in the Dock moves"
    broken "a getter called whatever its shape" dock/Dock.x 's/return m && !strcmp\(method_getTypeEncoding\(m\) \?: "", types\);/return m != NULL;/' "another shape"
fi
[ $fails = 0 ] && echo "test-docklibraryplace: ALL PASS" || echo "test-docklibraryplace: SOME FAILED"
exit $fails
