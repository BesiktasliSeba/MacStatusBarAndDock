#!/bin/bash
# test-dockhit.sh -- Mac test of 1.9.4 (526): a touch, a click or the pointer on a Dock item's picture is that item's (common/DockHit.h, dock/Dock.x).
# test-dockhit.c on the header as it is, then on made-to-fail copies (each must fail there), then the sites in the Dock's code: asked once at the platter
# after iPadOS's answer, a magnified picture over the bar taken too, a drag over the Dock left to iPadOS (in a side Dock with each icon's share, as published).
# FEATURE: dock-hit
set -u
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/test-dockhit.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
H=../common/DockHit.h; D=../dock/Dock.x
build() { clang -O1 -Wall -Wextra -DDOCKHIT_HEADER="\"$1\"" -o "$2" test-dockhit.c > "$2.log" 2>&1; }

# ---- the rule, as built ----
check "the rule (test-dockhit.c on common/DockHit.h)" "build $H $W/t && $W/t > $W/t.out 2>&1; r=\$?; cat $W/t.out; [ \$r = 0 ]"

# ---- the rule, made to fail ----
mutant_h() {   # <name> <old> <new>: DockHit.h with <old> (exactly once) replaced by <new>; YES when test-dockhit.c catches it
    local m="$W/h-$1.h"
    OLD="$2" NEW="$3" perl -0pe 'BEGIN { $o = $ENV{OLD}; $n = $ENV{NEW} } $c = () = /\Q$o\E/g; die "not once: $c\n" if $c != 1; s/\Q$o\E/$n/' "$H" > "$m" || return 1
    build "$m" "$W/m-$1" || { echo "  (copy $1 did not build: $(head -3 "$W/m-$1.log"))"; return 1; }
    ! "$W/m-$1" > "$W/m-$1.out" 2>&1
}
check "made to fail: iPadOS's own way, a view of 76 pt about each picture, the last one wins" \
  "mutant_h last 'double d = x < pic[i].lo ? pic[i].lo - x : x > pic[i].hi ? x - pic[i].hi : 0.0' 'double d = fabs(x - 0.5 * (pic[i].lo + pic[i].hi)) < 38.0 ? -i : 1e6'"
check "made to fail: the gap given to the left item whole" \
  "mutant_h leftgap 'x > pic[i].hi ? x - pic[i].hi : 0.0' 'x > pic[i].hi ? 0.01 * (x - pic[i].hi) : 0.0'"
check "made to fail: pictures over each other go to the first in the list" "mutant_h first '(c < bestC || (c == bestC' '(c < -1.0 || (c == bestC'"
check "made to fail: the middle of a gap by the items' order (a right-to-left Dock differs)" "mutant_h order '(c == bestC && best >= 0 && pic[i].lo < pic[best].lo)' 'false'"
check "made to fail: a magnified picture taken only on the bar" "mutant_h bar 'if (MSBDDockPicHolds(&pic[i], x, y)) return true;' 'if (MSBDDockPicHolds(&pic[i], x, y) && y >= barTop) return true;'"
check "made to fail: the air over the bar taken too" "mutant_h air 'if (!(y >= barTop && y <= barBottom)) return false;' ''"
check "made to fail: an end of the Dock without a limit" "mutant_h end 'return isinf(g) ? 0.0 : 0.5 * g;' 'return isinf(g) ? 0.0 : 50.0 * g;'"
check "made to fail: a picture without a place counts" "mutant_h nan 'if (!MSBDDockPicOK(&pic[i])) continue;
        double d' 'double d'"

# ---- the sites ----
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
hit() { fn 'static UIView *DMDockHit(UIView *platter, CGPoint p, UIEvent *e, UIView *hit) {' "$1"; }
grown() { fn 'static BOOL DMDockHitGrown(UIView *dockView, CGPoint p, UIEvent *e) {' "$1"; }
# the platter's hook: iPadOS's answer first, then the rule on it
platterhook() { awk '/^%hook SBFloatingDockPlatterView/{h=1} h && /^- \(UIView \*\)hitTest:\(CGPoint\)p withEvent:\(UIEvent \*\)e \{/{f=1} f && /UIView \*hit = %orig;/{a=NR} f && /return DMDockHit\(\(UIView \*\)self, p, e, hit\);/{b=NR} f && /^}/{exit} END{exit !(a && b == a + 1)}' "$1"; }
viewhook() { awk '/^%hook SBFloatingDockView/{h=1} h && /^- \(BOOL\)pointInside:\(CGPoint\)p withEvent:\(UIEvent \*\)e \{/{f=1} f && /BOOL in = %orig;/{a=NR} f && /return in \|\| DMDockHitGrown\(\(UIView \*\)self, p, e\);/{b=NR} f && /^}/{exit} END{exit !(a && b == a + 1)}' "$1"; }
bare() { ! grep -nE '%orig[[:space:]]*(\|\||&&|\?|[-+*/<>]|==|!=)' "$1" | grep -q .; }   # (Logos drops what follows a bare %orig in an expression, without a word)
drags() { fn 'static BOOL DMDockHitAsked(UIEvent *e)' "$1" | grep -qF 'return gTweakOn && (!e || (long)e.type != 9);' && hit "$1" | grep -qF 'if (!DMDockHitAsked(e)' && grown "$1" | grep -qF '!DMDockHitAsked(e)'; }
own() { hit "$1" | awk '/if \(mine && mine != hit\) return hit;/{a=NR} /if \(mine\) \{ MSBDDockPic m = DMDockHitPic\(mine, platter\); if \(MSBDDockPicHolds\(&m, p.x, p.y\)\) return hit; \}/{b=NR} /MSBDDockHitNearest\(n, pic, p.x\)/{c=NR} END{exit !(a && b > a && c > b)}'; }
other() { hit "$1" | grep -qF 'if (![v isKindOfClass:[UIControl class]] && !v.gestureRecognizers.count) continue;' && hit "$1" | grep -qF 'if (!row) return hit;'; }
drawn() { fn 'static MSBDDockPic DMDockHitPic(UIView *item, UIView *platter) {' "$1" | grep -qF 'DMDockHitDrawn(item, platter)' && fn 'static CGRect DMDockHitDrawn(UIView *item, UIView *platter) {' "$1" | grep -qF 'CGRect r = DMDockPicture(item);'; }
moving() { fn 'static CGRect DMDockHitDrawn(UIView *item, UIView *platter) {' "$1" | awk '/if \(l.animationKeys.count\) \{ moving = YES; break; \}/{a=NR} /if \(!moving\) return \[item convertRect:r toView:platter\];/{b=NR} /CALayer \*q = l.presentationLayer \?: l;/{c=NR} END{exit !(a && b > a && c > b)}'; }
mutant() {   # <name> <site> <old> <new>: a copy of Dock.x with <old> (exactly once) replaced, that the site's check must not pass
    local m="$W/d-$1.x"
    OLD="$3" NEW="$4" perl -0pe 'BEGIN { $o = $ENV{OLD}; $n = $ENV{NEW} } $c = () = /\Q$o\E/g; die "not once: $c\n" if $c != 1; s/\Q$o\E/$n/' "$D" > "$m" || return 1
    ! "$2" "$m"
}
check "the Dock's platter asks the rule after iPadOS's own answer" "platterhook $D"
check "the Dock's view takes a magnified picture over its bar" "viewhook $D"
check "nothing follows a bare %orig in an expression in the Dock's code" "bare $D"
check "  ... made to fail: such a line" "mutant bare bare '    BOOL in = %orig;' '    return %orig || DMDockHitGrown((UIView *)self, p, e);'"
check "a drag over the Dock keeps iPadOS's own answer" "drags $D"
check "  ... made to fail: the drag asked too" "mutant drags drags 'return gTweakOn && (!e || (long)e.type != 9);' 'return gTweakOn;'"
check "a close box on an item and an item under its own picture keep iPadOS's answer, before any list is made" "own $D"
check "  ... made to fail: the close box's tap taken" "mutant box own 'if (mine && mine != hit) return hit;' ''"
check "a control in the Dock that is no item keeps its taps; a row of items does not count as one" "other $D"
check "  ... made to fail: every control's tap taken" "mutant other other 'if (!row) return hit;' ''"
check "the pictures are the drawn ones, with their magnification" "drawn $D"
check "  ... and where a running layout has them" "moving $D"
check "  ... made to fail: where the layout ends" "mutant moving moving 'CALayer *q = l.presentationLayer ?: l;' 'CALayer *q = l;'"
picture() { fn 'static CGRect DMDockPicture(UIView *icon) {' "$1" | awk '/UIView \*pic = DMDockPictureView\(icon\);/{a=NR} /\[pic convertRect:pic.bounds toView:icon\]/{b=NR} /iconImageFrame/{c=NR} /return b;/{if (a && !c) bad=1} END{exit !(a && b == a + 1 && c > b && !bad)}' && grep -q '^UIView \*DMDockPictureView(UIView \*icon) { return DMStylePicture(icon); }' ../dock/DockStyle.m; }
check "17 and 18: the picture is found in its container too, and never the whole icon view for it" "picture $D"
check "  ... made to fail: the whole view when it is not found" "mutant whole picture '        CGRect r = pic ? [pic convertRect:pic.bounds toView:icon] : CGRectNull;' '        CGRect r = pic ? [pic convertRect:pic.bounds toView:icon] : CGRectNull; if (!pic) return b;'"
sidedrag() { awk '/^%group DockSideTouches/{g=1} g && /^- \(BOOL\)pointInside:\(CGPoint\)p withEvent:\(UIEvent \*\)e \{/{f=1} f && /if \(!e \|\| \(long\)e.type != 9\) return r;/{a=NR} f && /return MSBDDockIconTakesTouch\(p, \(\(UIView \*\)self\).bounds, gDockSideStep\);/{b=NR} f && /^}/{exit} END{exit !(a && b == a + 1)}' "$1"; }
check "a drag over a side Dock keeps the published rule, each icon its share of the row; a touch, a click and the pointer pass it by" "sidedrag $D"
check "  ... made to fail: every touch asked there too" "mutant sidedrag sidedrag '    if (!e || (long)e.type != 9) return r;' '    '"
check "  ... made to fail: a drag not asked there either" "mutant nodrag sidedrag '    return MSBDDockIconTakesTouch(p, ((UIView *)self).bounds, gDockSideStep);' '    return r;'"
closed() { hit "$1" | awk '/UIView \*its = \[items\[i\] hitTest:\[platter convertPoint:q toView:items\[i\]\] withEvent:e\];/{a=NR} /if \(!its\) return hit;/{b=NR} /return its;/{c=NR} END{exit !(a && b == a + 1 && c > b)}'; }
check "an item that takes no taps (Finder, Downloads, the Trash in Edit Home Screen) gets none beside its picture either" "closed $D"
check "  ... made to fail: the item named all the same" "mutant closed closed '    if (!its) return hit;' '    if (!its) return items[i];'"
gap() { hit "$1" | grep -qF 'CGPoint q = MSBDDockPicHolds(&pic[i], p.x, p.y) ? p : CGPointMake(0.5 * (pic[i].lo + pic[i].hi), 0.5 * (pic[i].top + pic[i].bottom));'; }
check "in a gap the item is asked at its picture's middle: never the close box at its corner" "gap $D"
check "  ... made to fail: asked where the tap is" "mutant gap gap 'CGPoint q = MSBDDockPicHolds(&pic[i], p.x, p.y) ? p : CGPointMake(' 'CGPoint q = true ? p : CGPointMake('"
check "a release build has no switch and no table" "awk '/^#if DEBUG/{d=1} /^#else|^#endif/{d=0} /static int gDockHitOff = 0;|static void DMDockHitMap\(void\) \{/{ if (!d) bad = 1; n++ } END{exit !(n == 2 && !bad)}' $D"
exit $fails
