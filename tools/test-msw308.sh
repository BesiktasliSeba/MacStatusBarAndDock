#!/bin/bash
# test-msw308.sh: the Mac Switcher on iPadOS 17 / 18 with Stage Manager, KT's iPadOS 18.5 recording (17 Dec, published 1.9.0) and the lab's 120 fps
# recordings of it (308):
#  OPEN  opened by the swipe up and hold over an empty desktop, an iPadOS card stayed parked, clipped, by the left edge for the whole hold. Stage
#        Manager's home gesture modifier (SBContinuousExposeHomeGestureSwitcherModifier) goes into its App Switcher state by its acceleration-dip
#        rule, which stops keeping the recent stages' cards fully off the screen (read on iPadOS 18.5): the App
#        Switcher's cards waiting by the edge; told the finger never paused it never flew them in. Now, while the gesture is ours, a card mostly
#        off the screen (under half of its frame in the container) that is not the stage the finger drags is drawn transparent (DMMSWOpacityCE);
#        the modifier's set and frames stay SpringBoard's (taken out of the set, the card still came through its super's set); a sideways swipe with one
#        desktop (iPadOS's previous / next app) keeps Apple's. The real DMMSWVisibleCE and DMMSWCEWay run on the Mac against a stand-in of the modifier (test-msw308.m), debug and
#        release builds.
#  CLOSE the current desktop's live thumbnail turned into iPadOS's own wallpaper as the view faded (its copy of the wallpaper window: PosterBoard's
#        hosted poster did not take the fading strip's opacity, our Desktop Picture over it did): the thumbnail now draws the wallpaper from the
#        view's own picture (DMMSWWallView) and leaves the wallpaper window out, as a desktop drawn from its parts does on a slide. Site checks.
#  (The close's strip going back up is test-mswanimfix.sh's; the background taken at rest, test-switcherwall.sh's.)
# Then made-to-fail copies of the source (MSB_MS=<path>): each must fail. Run on published 1.9.0's source it fails (no such code there).
set -u
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
MS=${MSB_MS:-../statusbar/MSBDMacSwitcher.m}
q=${MSB_QUIET:-}
rc=0
say() { [ -z "$q" ] && echo "$@"; return 0; }
fnf() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
# the real code: from the hook's statics to the end of DMMSWOpacityCE
awk 'index($0, "static double (*o_MSWOpacityCE)(id, SEL, long long, id, unsigned long long);") == 1 {f=1} f {print} f && index($0, "static double DMMSWOpacityCE(id self, SEL _cmd, long long role, id al, unsigned long long i) {") == 1 {g=1} g && /^}/ {exit}' "$MS" > "$W/ce.inc"
# (332: SpringBoard's final destination as the Mac Switcher reads it, and the type check it uses: the real ones)
{ fnf 'static NSString *DMMSWBareTypes(const char *enc) {' "$MS"; fnf 'static BOOL DMMSWHasMethod(Class c, NSString *sel, NSString *types) {' "$MS"; fnf 'static long long DMMSWFinalDestinationOf(id modifier) {' "$MS"; } > "$W/fd.inc"
grep -q 'currentFinalDestination' "$W/fd.inc" || { say "FAIL  DMMSWFinalDestinationOf / DMMSWHasMethod are not in the source as whole pieces"; exit 1; }
for fnx in 'static int DMMSWCEWay(id mod) {' 'static double DMMSWCEShown(id mod, unsigned long long i) {' 'static BOOL DMMSWCEDrawn(id mod, id al, unsigned long long i) {' 'static double DMMSWOpacityCE('; do
    grep -qF "$fnx" "$W/ce.inc" || { say "FAIL  DMMSWOpacityCE and its helpers are not in the source as whole pieces (iPadOS's cards are drawn as Apple has them)"; exit 1; }
done
for mode in debug release; do
    flags=; [ "$mode" = debug ] && flags=-DDEBUG=1
    if ! clang -fobjc-arc $flags -Wall -Wno-unused-function -Wno-unused-variable -I"$W" -framework Foundation -framework CoreGraphics -o "$W/t-$mode" test-msw308.m > "$W/build-$mode.txt" 2>&1; then
        say "FAIL  the model does not build with the cut code ($mode):"; [ -z "$q" ] && head -20 "$W/build-$mode.txt"; rc=1; continue
    fi
    [ -s "$W/build-$mode.txt" ] && { say "FAIL  warnings ($mode):"; [ -z "$q" ] && cat "$W/build-$mode.txt"; rc=1; }
    if [ -z "$q" ]; then "$W/t-$mode" || rc=1; else "$W/t-$mode" > /dev/null || rc=1; fi
done
# ---- site checks ----
site() { if eval "$2"; then say "PASS  $1"; else say "FAIL  $1"; rc=1; fi; }
H=$(fnf 'static void DMMSWHookGestures(void) {' "$MS")
site "the hook: Stage Manager's home gesture's -opacityForLayoutRole:inAppLayout:atIndex:, on iPadOS 17+, only where it, -frameForIndex:, -containerViewBounds and the two ivars are as read" \
  "echo \"\$H\" | grep -qF 'MSHookMessageEx(ce, NSSelectorFromString(@\"opacityForLayoutRole:inAppLayout:atIndex:\"), (IMP)DMMSWOpacityCE, (IMP *)&o_MSWOpacityCE);' \
   && echo \"\$H\" | grep -qF '&& DMMSWHasMethod(ce, @\"opacityForLayoutRole:inAppLayout:atIndex:\", @\"d@:q@Q\")' \
   && echo \"\$H\" | grep -qF '&& DMMSWHasMethod(ce, @\"frameForIndex:\", @\"{CGRect={CGPoint=dd}{CGSize=dd}}@:Q\") && DMMSWHasMethod(ce, @\"containerViewBounds\", @\"{CGRect={CGPoint=dd}{CGSize=dd}}@:\")) {' \
   && echo \"\$H\" | grep -qF 'gMSWSelIvCE = cs; gMSWTransIvCE = ct;'"
site "  ... the modifier's set and frames are left alone (no -visibleAppLayouts / -frameForIndex: hook: the modifier's own answers stay SpringBoard's)" \
  "! grep -qE 'MSHookMessageEx\\(ce, NSSelectorFromString\\(@\"(visibleAppLayouts|frameForIndex:)\"' \"$MS\""
site "  ... inside the iPadOS 17+ Stage Manager gesture block (the fly-in hook's), after it" \
  "echo \"\$H\" | awk '/_hasPausedEnoughForFlyIn\"\), \(IMP\)DMMSWFlyInCE/ {a=NR} /\(IMP\)DMMSWOpacityCE/ {b=NR} END {exit !(a && b && a < b)}'"
S=$(fnf 'static UIView *DMMSWBuildStrip(UIView *root, CGRect b) {' "$MS")
site "the current desktop's live thumbnail: the wallpaper from the view's own picture (the iPad's view, while it has one), the wallpaper window left out" \
  "echo \"\$S\" | grep -qF 'BOOL ownWall = gMSWWallContents && DMMSWIsMain() && !DMTestFlag(\"/tmp/msw-livewall-old\");' \
   && echo \"\$S\" | grep -qF '            if (ownWall) DMMSWWallView(desk, NO);' \
   && echo \"\$S\" | grep -qF '                if (ownWall && [NSStringFromClass([sw class]) hasPrefix:@\"_SBWallpaper\"]) continue;'"
site "  ... the picture under the live windows (made before their copies), and the skip before a copy of the window is made" \
  "echo \"\$S\" | awk '/if \(ownWall\) DMMSWWallView\(desk, NO\);/ {a=NR} /for \(UIWindow \*sw in DMMSWScreenWindows\(\)\)/ {b=NR} /hasPrefix:@\"_SBWallpaper\"\]\) continue;/ {c=NR} /DMMSWPortalInPlace\(sw, root, desk, &pr\)/ {d=NR} END {exit !(a && b && c && d && a < b && b < c && c < d)}'"
site "the slide's pictures drawn from their parts leave the same window out the same way (DMMSWSlShared, as before)" \
  "fnf 'static void DMMSWSlShared(UIView *pic) {' \"$MS\" | grep -qF '([cn hasPrefix:@\"_SBWallpaper\"] && gMSWWallContents)) continue;'"
# ---- made-to-fail copies (each must fail) ----
if [ -z "${MSB_MS:-}" ]; then
    mut() {   # mut <name> <from> <to>: a copy of the source with <from> (found exactly once) made <to>; this script on it must fail
        if ! python3 -I -c 'import sys; s=open(sys.argv[1]).read(); a=sys.argv[3]; assert s.count(a)==1, "not once: "+a; open(sys.argv[2],"w").write(s.replace(a, sys.argv[4]))' "$MS" "$W/mut-$1.m" "$2" "$3" 2> "$W/mut-$1.err"; then
            say "FAIL  made-to-fail $1: its line is not in the source once"; rc=1; return
        fi
        if MSB_MS="$W/mut-$1.m" MSB_QUIET=1 bash "$SELF" > "$W/mut-$1.txt" 2>&1; then say "FAIL  made-to-fail $1 passed"; rc=1; else say "PASS  made-to-fail: $1 fails"; fi
    }
    mut "cards-drawn" '    return DMMSWCEShown(mod, i) >= 0.5;' '    return YES;'
    mut "any-part-drawn" '    return DMMSWCEShown(mod, i) >= 0.5;' '    return DMMSWCEShown(mod, i) > 0.0;'
    mut "dragged-dropped" '    if (dragged && [al isEqual:dragged]) return YES;' '    (void)dragged;'
    mut "sideways-filtered" '    if (DMMSWCEOneDesktop()) { long long fd = DMMSWFinalDestinationOf(mod); if (DMMSWCEWay(mod) == 2 || fd == 1 || fd == 2) return YES; }' '    (void)0;'
    mut "sideways-with-desktops" '    if (DMMSWCEOneDesktop()) { long long fd = DMMSWFinalDestinationOf(mod); if (DMMSWCEWay(mod) == 2 || fd == 1 || fd == 2) return YES; }' '    { long long fd = DMMSWFinalDestinationOf(mod); if (DMMSWCEWay(mod) == 2 || fd == 1 || fd == 2) return YES; }'
    mut "arc-latched-up" '    if (DMMSWCEOneDesktop()) { long long fd = DMMSWFinalDestinationOf(mod); if (DMMSWCEWay(mod) == 2 || fd == 1 || fd == 2) return YES; }' '    if (DMMSWCEOneDesktop() && DMMSWCEWay(mod) == 2) return YES;'
    mut "ipad-desktops-for-tv" '    if (!gs) return !DMMSWMulti();' '    return !DMMSWMulti();'
    mut "way-each-frame" '    objc_setAssociatedObject(mod, kMSWCEWayKey, @(way), OBJC_ASSOCIATION_RETAIN_NONATOMIC);' '    (void)0;'
    mut "gestures-off-filtered" '    if (!al || !DMMSWGesturesOn() || DMTestFlag("/tmp/msw-ce-cards")) return YES;' '    if (!al || DMTestFlag("/tmp/msw-ce-cards")) return YES;'
    mut "no-container-hidden" '    if (!(f.size.width >= 1.0 && f.size.height >= 1.0) || !(c.size.width >= 1.0 && c.size.height >= 1.0)) return 1.0;' '    if (!(f.size.width >= 1.0 && f.size.height >= 1.0)) return 1.0;'
    mut "opacity-hook-missing" '            MSHookMessageEx(ce, NSSelectorFromString(@"opacityForLayoutRole:inAppLayout:atIndex:"), (IMP)DMMSWOpacityCE, (IMP *)&o_MSWOpacityCE);' '            (void)0;'
    mut "strip-wall-portal" '                if (ownWall && [NSStringFromClass([sw class]) hasPrefix:@"_SBWallpaper"]) continue;' ''
    mut "strip-no-picture" '            if (ownWall) DMMSWWallView(desk, NO);' ''
    mut "strip-wall-other-display" 'BOOL ownWall = gMSWWallContents && DMMSWIsMain() && !DMTestFlag' 'BOOL ownWall = gMSWWallContents && !DMTestFlag'
fi
[ $rc = 0 ] && say "ALL PASS" || say "SOME FAILED"
exit $rc
