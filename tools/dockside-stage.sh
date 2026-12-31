# dockside-stage.sh -- shared by test-docksidehome.sh, test-docksidepicture.sh and test-docksidefolder.sh (sourced): cuts the Dock part's code out of a tree, builds
# the test's program on dockside-stage.h's Dock, runs it, and makes the broken copies. The test's script says what is cut: docks_cut TREE (to stdout).
T0=${DS_TREE:-..}; fails=0; k=0
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-dockside.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fn() { awk -v s="$2" 'index($0, s) == 1 && $0 !~ /;[ \t]*(\/\/.*)?$/ {f=1} index($0, s) == 1 && /\{.*\}[ \t]*(\/\/.*)?$/ && f {print; exit} f {print} f && /^}/ {exit}' "$1"; }
one() { awk -v s="$2" 'index($0, s) == 1 {print; exit}' "$1"; }
docks_common() {   # (what every test here has of the side Dock)
    fn "$1" 'static CATransform3D DMDockSideIconTurn('; fn "$1" 'static inline BOOL DMDockSideInHost('; fn "$1" 'static BOOL DMIsDockIcon(UIView *icon)'
    fn "$1" 'static UIView *DMDockSideDockViewIn(UIView *host)'; fn "$1" 'static void DMDockSideStyleIcon('
}
docks_build() {   # tree, out folder, test
    mkdir -p "$2"; cp "$1"/common/*.h "$2/" || return 1
    docks_cut "$1" > "$2/dockside-real.inc"
    ! grep -q '%orig' "$2/dockside-real.inc" && grep -q '^static BOOL DMIsDockIcon' "$2/dockside-real.inc" || { echo "the Dock part's code could not be cut out"; return 1; }
    cp "$3.m" dockside-stage.h "$2/"; for i in home folder library; do [ ! -e "$W/$i-real.inc" ] || mv "$W/$i-real.inc" "$2/"; done
    clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable \
        -Werror=implicit-function-declaration ${DS_FLAGS:-} -I"$2" -framework UIKit -framework CoreGraphics -framework QuartzCore -framework Foundation -o "$2/t" "$2/$3.m" 2> "$2/cc" || { head -20 "$2/cc"; return 1; }
}
docks_main() { TEST=$1; if docks_build "$T0" "$W/real" "$1"; then "$W/real/t" 2>"${DS_ERR:-/dev/null}" || fails=1; else echo "FAIL  the real code does not build"; exit 1; fi; }
broken() {   # what, file, perl expression, the row that must fail ("": the program may also end at once)
    local d="$W/b$((++k))"; mkdir -p "$d/common" "$d/dock"; cp ../common/*.h "$d/common/"; cp ../dock/Dock.x "$d/dock/"
    perl -0pi -e "$3" "$d/$2"
    if cmp -s "../$2" "$d/$2"; then echo "FAIL  made-to-fail: $1: the line it changes is gone"; fails=1; return; fi
    if ! docks_build "$d" "$d/w" "$TEST" > "$d/log"; then tail -3 "$d/log"; echo "FAIL  made-to-fail: $1: does not build"; fails=1; return; fi
    if "$d/w/t" > "$d/out" 2>/dev/null; then echo "FAIL  made-to-fail: $1: NOT caught"; fails=1; return; fi
    if [ -z "$4" ] || grep -q "^FAIL  .*$4" "$d/out"; then echo "PASS  made-to-fail: $1"; else echo "FAIL  made-to-fail: $1: caught, but not by \"$4\""; grep '^FAIL' "$d/out" | head -3; fails=1; fi
    rm -rf "${d:?}"
}
wired() {   # an %init (or the hook's line), the condition that must stand before it on the same line or the one above, what
    if awk -v c="$2" -v re="$1" 'index($0, c) {a=NR} $0 ~ re {n++; if (!(a && NR - a <= 1)) bad=1} END {exit !(n >= 1 && !bad)}' ../dock/Dock.x; then echo "PASS  $3"; else echo "FAIL  $3"; fails=1; fi
}
chosen() {   # a call that puts a hook in: once, and with Left or Right chosen only
    if awk -v c="$1" '/^static void DMDockSideChoose\(void\) \{/{f=1} f && /if \(gDockPosition != MSBDDockBottom\) \{/{a=NR} f && index($0, c){b=NR} f && /^}/{exit} END{exit !(a && b > a)}' ../dock/Dock.x && [ "$(grep -cF "$1" ../dock/Dock.x)" = 1 ]; then echo "PASS  with Left or Right chosen only"; else echo "FAIL  with Left or Right chosen only"; fails=1; fi
}
docks_end() { [ $fails = 0 ] && echo "$1: ALL PASS" || echo "$1: SOME FAILED"; exit $fails; }
