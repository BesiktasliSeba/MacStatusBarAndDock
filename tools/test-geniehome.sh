#!/bin/bash
# FEATURE: windows
# test-geniehome.sh -- nothing stands beside the Genie in Stage Manager (1.9.5.2; both seen on iPadOS 18.5 in a film): the desktop's last window goes
# without iPadOS's own zoom into the icon, and a window on its way back keeps its real title bar out of sight at once. See test-geniehome.m. The real
# functions are cut out of statusbar/ (GH_TREE: another tree, e.g. the code before the change), a release and a DEBUG build; then the places they are
# called from; then broken copies, each of which must fail at its own check.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-geniehome.XXXXXX"); trap 'rm -rf "$W"' EXIT
T0=${GH_TREE:-..}; fails=0
cutfn() { awk -v s="$2" '!f && index($0, s) {f=1} f {print; n += gsub(/\{/, "{"); n -= gsub(/\}/, "}"); if (n <= 0) exit}' "$1"; }   # one function, by its braces
build() {   # tree, out folder
    local M=$1/statusbar/MSBDStageModel.x D=$1/statusbar/MSBDStageDragResize.x S=$1/statusbar/MSBDStageDesktops.x d
    mkdir -p "$2"
    {
        cutfn "$M" 'static void DMSMOutOfSight(UIView *v, BOOL ours) {'
        cutfn "$M" 'void DMSMHoldGrowingCard(UIView *card) {'
        cutfn "$D" 'static void DMSMBarsForEnvironment(long long mode) {'
        if /usr/bin/grep -q '^MSBD_STAGE_MODULE_SHARED BOOL gSMHomeQuiet = NO;' "$S"; then
            echo '#define GH_QUIET 1'; echo 'static BOOL gSMHomeQuiet = NO;'
            cutfn "$S" 'BOOL DMSMHomeCanBeQuiet(void) {'; cutfn "$S" 'static void DMSMHomeCtxQuiet(id ctx) {'
            cutfn "$M" 'static BOOL DMSMFlyHomeAsGenie(NSString *key) {'
        fi
        cutfn "$S" 'static BOOL DMSMRequestRealHome(NSString *why) {'
    } > "$2/gh-real.inc"
    for d in 0 1; do
        clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -DDEBUG=$d -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable \
            -Werror=implicit-function-declaration -I"$2" -framework UIKit -framework CoreGraphics -framework QuartzCore -o "$2/t$d" test-geniehome.m 2>"$2/cc" || return 1
    done
}
if ! build "$T0" "$W/real"; then cat "$W/real/cc"; echo "FAIL  the real code does not build"; exit 1; fi
"$W/real/t0" 2>/dev/null || fails=1
"$W/real/t1" > "$W/out1" 2>/dev/null || { fails=1; grep '^FAIL' "$W/out1"; }; tail -1 "$W/out1" | sed 's/^/DEBUG build: /'
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
M=$T0/statusbar/MSBDStageModel.x; D=$T0/statusbar/MSBDStageDragResize.x
check "the last window's Home alone is asked for that way: the switch is on around it and off again" \
  "cutfn $M 'BOOL DMSMWindowActionAs(NSString *key, NSString *name, BOOL users) {' | grep -A2 -F '        gSMHomeQuiet = DMSMFlyHomeAsGenie(wk);' | tr -d '\n' | grep -q 'DMSMGoHomeForReal(@\"the desktop.s last window minimized\");.*        gSMHomeQuiet = NO;\$' && [ \$(cat $T0/statusbar/*.x $T0/statusbar/*.m | grep -c 'gSMHomeQuiet = ') = 3 ]"
check "the growing picture's watch takes both out of sight the same way" "cutfn $M 'static void DMSMGrowWatch(NSString *key, UIView *keep, UIView *root, CFTimeInterval started, CFTimeInterval cardSince) {' | grep -c 'DMSMOutOfSight(' | grep -qx 2"
check "a title bar made or shown while a window grows is held at once" "cutfn $D 'void DMSMChrome(UIView *card) {' | tail -2 | grep -qF 'if (!wasShown && gSMGrowing.count) DMSMHoldGrowingCard(card);'"
broken() {   # what, file, perl expression, the check that must fail
    local d="$W/b$((++k))"; mkdir -p "$d/statusbar"; cp ../statusbar/MSBDStageModel.x ../statusbar/MSBDStageDragResize.x ../statusbar/MSBDStageDesktops.x "$d/statusbar/"
    perl -0pi -e "$3" "$d/statusbar/$2"
    if cmp -s "../statusbar/$2" "$d/statusbar/$2"; then echo "FAIL  made-to-fail: $1: the line it changes is gone"; fails=1; return; fi
    if ! build "$d" "$d/w"; then tail -3 "$d/w/cc"; echo "FAIL  made-to-fail: $1: does not build"; fails=1; return; fi
    if "$d/w/t0" > "$d/out" 2>/dev/null; then echo "FAIL  made-to-fail: $1: NOT caught"; fails=1; return; fi
    if grep -q "^FAIL  .*$4" "$d/out"; then echo "PASS  made-to-fail: $1"; else echo "FAIL  made-to-fail: $1: caught, but not by \"$4\""; grep '^FAIL' "$d/out" | head -3; fails=1; fi
}
if [ -z "$GH_TREE" ]; then
    k=0
    broken "taken out of sight inside the animation around it" MSBDStageModel.x 's/\[UIView performWithoutAnimation:\^\{ v\.alpha = 0\.0; \}\];\n[^\n]*/v.alpha = 0.0;/' "the title bar at once"
    broken "a fade that runs already left running" MSBDStageModel.x 's/    if \(ours\) for \(NSString \*k in v\.layer\.animationKeys\)/    if (0) for (NSString *k in v.layer.animationKeys)/' "its fade ended"
    broken "SpringBoard's animations of the page ended too" MSBDStageModel.x 's/DMSMOutOfSight\(page, NO\)/DMSMOutOfSight(page, YES)/g' "left alone"
    broken "the held title bar shown by the switcher's event" MSBDStageDragResize.x 's/if \(bar\.key\.length && gSMGrowing\[bar\.key\]\.superview\) continue;/;/' "stays out of sight"
    broken "held for good when its picture has gone" MSBDStageDragResize.x 's/gSMGrowing\[bar\.key\]\.superview\) continue;/gSMGrowing[bar.key]) continue;/' "shown again"
    broken "every Home of ours without an animation" MSBDStageDesktops.x 's/if \(quiet\) DMSMHomeCtxQuiet/DMSMHomeCtxQuiet/' "own animation"
    broken "the switch read when the request is built" MSBDStageDesktops.x 's/if \(quiet\) DMSMHomeCtxQuiet/if (gSMHomeQuiet) DMSMHomeCtxQuiet/' "builds the request later"
    broken "the switch called whatever its type" MSBDStageDesktops.x 's/(static void DMSMHomeCtxQuiet\(id ctx\) \{.*?) \|\| !DMSMSigOK\(ctx, s, DMSMSigVoidBool\(\), "setAnimationDisabled:"\)/$1/s' "not called"
    broken "a Genie beside the zoom where the Home Screen comes by a press" MSBDStageModel.x 's/MSBDGenieReady\(\) && DMSMHomeCanBeQuiet\(\)/MSBDGenieReady()/' "not both at once"
    broken "no zoom and no Genie either" MSBDStageModel.x 's/(\[box removeFromSuperview\]; return )NO(; \}\n    DMSMKeepMinPicture)/$1YES$2/' "no Genie possible"
fi
[ $fails = 0 ] && echo "test-geniehome: ALL PASS" || echo "test-geniehome: SOME FAILED"
exit $fails
