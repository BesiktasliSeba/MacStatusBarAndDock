#!/bin/bash
# test-dockzoom.sh -- Mac test of 1.9.4 (526, found by 517): a window minimized with the pointer on the magnified Dock goes into its icon as it is drawn.
# DMZoomStandPlace cut out of dock/Dock.x and run on real layers (test-dockzoom.m), also as copies made to fail; then the sites: iPadOS's own match-move first,
# its animation taken over only when it is as read, the stand-in kept on the icon's scale, the magnification held until the window is in.
# FEATURE: dock-icon-zoom
set -u
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/test-dockzoom.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
D=../dock/Dock.x
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
run() {   # <dir> <Dock.x>: the function as it stands there, built and run
    mkdir -p "$1"; fn 'static void DMZoomStandPlace(CALayer *stand, CALayer *icon) {' "$2" > "$1/zoomstand.inc"; [ -s "$1/zoomstand.inc" ] || return 2
    clang -fobjc-arc -O1 -Wall -I"$1" -framework Foundation -framework QuartzCore -framework CoreGraphics -o "$1/t" test-dockzoom.m > "$1/log" 2>&1 || { head -3 "$1/log"; return 2; }
    "$1/t" > "$1/out" 2>&1
}
copy() { local m="$W/d-$1.x"; OLD="$2" NEW="$3" perl -0pe 'BEGIN { $o = $ENV{OLD}; $n = $ENV{NEW} } $c = () = /\Q$o\E/g; die "not once: $c\n" if $c != 1; s/\Q$o\E/$n/' "$D" > "$m"; }
mutant() { copy "$1" "$2" "$3" || return 1; run "$W/$1" "$W/d-$1.x"; [ $? = 1 ]; }   # (built, and its test failed)
site() { copy "$1" "$3" "$4" || return 1; ! "$2" "$W/d-$1.x"; }

check "the stand-in on real layers (test-dockzoom.m)" "run $W/own $D; r=\$?; cat $W/own/out; [ \$r = 0 ]"
check "made to fail: the icon's scale left in (iPadOS's own)" "mutant scale 'CGAffineTransformInvert(k) : CGAffineTransformIdentity' 'CGAffineTransformIdentity : CGAffineTransformIdentity'"
check "made to fail: the icon's move taken back too" "mutant move 'k = CGAffineTransformMake(t.a, t.b, t.c, t.d, 0.0, 0.0);' 'k = t;'"
check "made to fail: not at the point the icon scales about" "mutant place 'stand.position = CGPointMake(b.origin.x + a.x * b.size.width, b.origin.y + a.y * b.size.height);' 'stand.position = CGPointZero;'"
check "made to fail: another size than the icon's view" "mutant size 'stand.bounds = CGRectMake(0, 0, b.size.width, b.size.height);' 'stand.bounds = CGRectZero;'"

follows() { fn 'static void DMDockZoomFollows(UIViewController *switcher) {' "$1"; }
hook() { awk '/^%group DockZoomFollow$/{g=1} g && /^- \(void\)_performModifierMatchMoveToIconViewResponse:\(id\)response \{/{f=1} f && /^    %orig;$/{a=NR} f && /^    DMDockZoomFollows\(self\);$/{b=NR} f && /^}/{exit} END{exit !(a && b == a + 1)}' "$1"; }
asread() { follows "$1" | grep -qF '[a isKindOfClass:mc] ?' && follows "$1" | grep -qF 'if (!icon || !DMIsDockIcon(icon) || !gTweakOn || !gHoverMagOn) return;' && fn 'static void DMDockZoomHook(void) {' "$1" | grep -qF '!strcmp(method_getTypeEncoding(m) ?: "", "v24@0:8@16")' && fn 'static void DMDockZoomHook(void) {' "$1" | grep -qF '[mc instancesRespondToSelector:@selector(setSourceLayer:)]'; }
gone() { follows "$1" | awk '/if \(old && from == old\) return;/{a=NR} /if \(old\) \{ \[old removeFromSuperlayer\];/{b=NR} /if \(!icon \|\| /{c=NR} END{exit !(a && b > a && c > b)}'; }
kept() { awk '/^- \(void\)setTransform:\(CGAffineTransform\)t \{/{f=1} f && /^    %orig;/{a=NR} f && /if \(gZoomStands\) DMZoomStandFollow\(\(UIView \*\)self\);/{b=NR} f && /^}/{exit} END{exit !(a && b == a + 1)}' "$1"; }
held() { awk '/^- \(void\)dm_tick:\(CADisplayLink \*\)link \{/{f=1} f && /if \(want \|\| !DMZoomStandHolds\(\)\) \{/{a=NR} f && /gInfluence \+= /{b=NR} f && /^}/{exit} END{exit !(a && b > a && b <= a + 2)}' "$1" && grep -q '^static BOOL DMZoomStandHolds(void) { return gZoomStands > 0 && gInfluence > 0.0 && CACurrentMediaTime() - gZoomStandAt < 1.0; }$' "$1"; }
check "iPadOS's own match-move first, then the stand-in" "hook $D"
check "only as read: its type, CAMatchMoveAnimation, a Dock icon, a Dock that magnifies; anything else stays iPadOS's" "asread $D"
check "  ... made to fail: any icon" "site any asread '!DMIsDockIcon(icon) || !gTweakOn || !gHoverMagOn) return;' '!gTweakOn) return;'"
check "the stand-in goes with the match-move's end, and at the next one if that never came" "gone $D"
check "every scale the icon gets reaches the stand-in" "kept $D"
check "  ... made to fail: not told" "site told kept '    if (gZoomStands) DMZoomStandFollow((UIView *)self);' '    '"
check "the magnification waits until the window is in, one second at most" "held $D"
check "  ... made to fail: without a limit" "site limit held ' && CACurrentMediaTime() - gZoomStandAt < 1.0; }' '; }'"
check "never on an iPad without a pointer: hooked at the first hover that magnifies" "grep -qF 'if (gHoverMagOn) DMDockZoomHook();' $D && [ \$(grep -c '%init(DockZoomFollow)' $D) = 1 ]"
exit $fails
