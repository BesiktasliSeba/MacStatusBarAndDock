#!/bin/bash
# test-dockwave.sh -- Mac test of 1.8.9.7, the Dock magnification's wave (common/DockWave.h):
# 1.9.1 (381): the row holds still while the cursor goes along (KT's M2: "the whole Dock shakes"); the M2's own Dock from KT's recording in test-dockwave.c.
# test-dockwave.c on the header as it is, then on made-to-fail copies (each must fail there), then the sites in the Dock's code as built, with their
# own made-to-fail copies: the wave applied in dm_apply, the background grown and never the platter's frame, the dividers and Dock Background's line
# moved, the layouts putting the wave back, the dots holding still, and the hold switch (MSBD_DOCKWAVE_SHIPPED 0 leaves only the old magnification).
# FEATURE: dock-wave
set -u
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/test-dockwave.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
H=../common/DockWave.h; X=../statusbar/Ext15Desktop.m; D=../dock/Dock.x; S=../dock/DockStyle.m; C=../dock/DockColor.m; RI=../dock/RunningIndicator.m; FI=../dock/FinderIcon.m; E=../dock/EditProxy.m
build() { clang -O2 -Wall -Wno-unused-function -Wno-unused-but-set-variable -Wno-unused-variable -framework CoreGraphics -DDOCKWAVE_HEADER="\"$1\"" -o "$2" test-dockwave.c > "$2.log" 2>&1; }

# ---- the rules, as built ----
check "the wave's rules (test-dockwave.c on common/DockWave.h)" "build ../common/DockWave.h $W/t && $W/t > $W/t.out 2>&1; r=\$?; cat $W/t.out; [ \$r = 0 ]"

# ---- the rules, made to fail: each copy must fail test-dockwave.c ----
mutant_h() {   # <name> <old> <new>: DockWave.h with <old> (exactly once) replaced by <new>; YES when test-dockwave.c catches it
    local m="$W/h-$1.h"
    OLD="$2" NEW="$3" perl -0pe 'BEGIN { $o = $ENV{OLD}; $n = $ENV{NEW} } $c = () = /\Q$o\E/g; die "not once: $c\n" if $c != 1; s/\Q$o\E/$n/' "$H" > "$m" || return 1
    build "$m" "$W/m-$1" || { echo "  (copy $1 did not build: $(head -3 "$W/m-$1.log"))"; return 1; }
    ! "$W/m-$1" > "$W/m-$1.out" 2>&1
}
check "made to fail: no move along the Dock (tx = 0: neighbours overlap)" \
  "mutant_h tx0 'out->tx[i] = prefix + 0.5 * extra[i] - anchor;' 'out->tx[i] = 0.0;'"
check "made to fail: the wave anchored at the items' centres (the wave jumps)" \
  "mutant_h mid 'double share = cursorX <= lo ? 0.0 : cursorX >= hi ? 1.0 : mass > 0.0 ? MSBDDockWaveBellMass(lo - cursorX, 0.0, R) / mass : 0.5;' 'double share = cursorX >= restX[i] ? 1.0 : 0.0;'"
check "made to fail (381): the growth left of the cursor counted by each picture's share, as before 1.9.1 (the row sways; the M2's Dock jumps from side to side)" \
  "mutant_h picshare 'double share = cursorX <= lo ? 0.0 : cursorX >= hi ? 1.0 : mass > 0.0 ? MSBDDockWaveBellMass(lo - cursorX, 0.0, R) / mass : 0.5;' 'double share = MSBDDockWaveClamp((cursorX - (restX[i] - 0.5 * (wi > 1.0 ? wi : 1.0))) / (wi > 1.0 ? wi : 1.0), 0.0, 1.0);'"
check "made to fail (381): the bell taken at each item's centre, not over its slot (the growth breathes with every icon)" \
  "mutant_h pointbell 'double bell = full > 0.0 ? MSBDDockWaveClamp(mass / full, 0.0, 1.0) : 0.0;' 'double bell = fabs(cursorX - restX[i]) < R ? 0.5 * (1.0 + cos(M_PI * fabs(cursorX - restX[i]) / R)) : 0.0;'"
check "made to fail (381): the slots ignored (each item's bell over its picture only)" \
  "mutant_h picslot 'double lo = restX[i] - (inL > 0.5 ? inL : 0.5), hi = restX[i] + (inR > 0.5 ? inR : 0.5);' 'double lo = restX[i] - 0.5 * (wi > 1.0 ? wi : 1.0), hi = restX[i] + 0.5 * (wi > 1.0 ? wi : 1.0);'"
check "made to fail: no baseline (ty = 0: each picture dips below its row)" \
  "mutant_h ty0 'out->ty[i] = -0.5 * hi * (out->scale[i] - 1.0);' 'out->ty[i] = 0.0;'"
check "made to fail: the move scaled with the icon (CGAffineTransformTranslate on a scale)" \
  "mutant_h scaled 't[4] = tx; t[5] = ty;' 't[4] = s * tx; t[5] = s * ty;'"
check "made to fail: the screen's edges ignored" \
  "mutant_h room '    if (anchor > rl) anchor = rl;' ''"
check "made to fail: a divider moved by its order instead of its place" \
  "mutant_h divorder 'if (restX[i] < divX) before +=' 'if (i < wv->n / 2) before +='"
check "made to fail: the wave at full size in the cursor's first frame (no easing in or out)" \
  "mutant_h noease '(want ? MSBD_DOCK_WAVE_IN_TAU : MSBD_DOCK_WAVE_OUT_TAU)' '1e-9'"
check "made to fail: the background grown on one side only" \
  "mutant_h widen '*x = restX - l; *width = restW + l + r;' '*x = restX; *width = restW + l + r;'"

# ---- the sites ----
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
# the file as the preprocessor leaves it with MSBD_DOCKWAVE_SHIPPED = $2 (only that switch's #if / #if ! / #else decided; every other line kept)
pp() {
    awk -v V="$2" '
    function upd(  i) { skip = 0; for (i = 1; i <= d; i++) if (!act[i]) skip = 1 }
    /^#if !MSBD_DOCKWAVE_SHIPPED([^A-Za-z0-9_]|$)/ { d++; ours[d] = 1; act[d] = (V == 0); upd(); next }
    /^#if MSBD_DOCKWAVE_SHIPPED([^A-Za-z0-9_]|$)/  { d++; ours[d] = 1; act[d] = (V != 0); upd(); next }
    /^#if/    { d++; ours[d] = 0; act[d] = 1; if (!skip) print; next }
    /^#else/  { if (ours[d]) { act[d] = !act[d]; upd(); next } if (!skip) print; next }
    /^#endif/ { o = ours[d]; d--; upd(); if (!o && !skip) print; next }
    { if (!skip) print }' "$1"
}
c_apply() {   # <Dock.x>: dm_apply solves the wave on the stack and sets each icon's transform from it, the move read in the icon's superview
  fn '- (void)dm_apply {' "$1" > "$W/a"
  grep -qF 'MSBDDockWaveSolve(n, restX, w, h, gSmoothX, gHoverMag, gInfluence, kRange, gWaveRoomL, gWaveRoomR, &wv);' "$W/a" \
    && grep -qF 'CGPoint d = CGPointApplyAffineTransform(CGPointMake(wv.tx[k], wv.ty[k]), gWaveToSuper[order[k]]);' "$W/a" \
    && grep -qF 'icon.transform = on ? CGAffineTransformMake(s, 0.0, 0.0, s, d.x, d.y) : CGAffineTransformIdentity;' "$W/a" \
    && grep -qF 'DMWaveMeasure(self, icons);' "$W/a" && grep -qF 'DM_FEATURE_MARK("dock-wave");' "$W/a" \
    && grep -qF 'while (j > 0 && restX[j - 1] > x)' "$W/a" \
    && fn 'static void DMWaveMeasure(UIView *platter, NSArray *icons) {' "$1" | grep -qF 'CGPoint c = icon.center;' \
    && fn 'static CGRect DMDockPicture(UIView *icon) {' "$1" | grep -qF 'img.size.width * sc' \
    && ! pp "$1" 1 | awk 'index($0, "- (void)dm_apply {") == 1 {f=1} f {print} f && /^}/ {exit}' | grep -qF 'CGAffineTransformMakeScale(s, s)'
}
c_platter() {   # <Dock.x> <DockStyle.m>: the background grows, never the platter's own frame or bounds (its hover recognizer and the side Dock's tiling read them)
  fn '- (void)dm_apply {' "$1" > "$W/p"
  grep -qF 'DMDockStyleWiden(self, on ? wv.left : 0.0, on ? wv.right : 0.0);' "$W/p" \
    && ! grep -qE '(self|platter)\.(frame|bounds) *=|setFrame:|setBounds:' "$W/p" \
    && fn 'void DMDockStyleWiden(UIView *platter, CGFloat left, CGFloat right) {' "$2" > "$W/w" \
    && grep -qF 'DMWaveWidenApple(0, DMStyleGet(platter, "backgroundView"), left, right);' "$W/w" && grep -qF 'DMWaveWidenApple(1, DMStyleGet(platter, "shadowView"), left, right);' "$W/w" \
    && grep -qF 'MSBDDockWaveWiden(b.origin.x, b.size.width, left, right, &x, &w);' "$W/w" && grep -qF 'sv.frame = f; sv.draw.frame = sv.bounds;' "$W/w" \
    && grep -qF 'CGPathRef top = MSBDShelfTopPath(sv.bounds, sv.shelf);' "$W/w" && grep -qF '[CATransaction setDisableActions:YES];' "$W/w" \
    && ! grep -qE 'platter\.(frame|bounds) *=|\[platter set(Frame|Bounds):' "$W/w" \
    && fn 'static void DMWaveWidenApple(int k, UIView *v, CGFloat left, CGFloat right) {' "$2" | grep -qF 'CGRect rest = held && DMWaveSame(now, gWaveSlotSet[k]) ? gWaveSlotRest[k] : now;'
}
c_tv() {   # <Ext15Desktop.m>: the external display's Dock (iPadOS 15) runs this very wave: eased and solved by DockWave.h, no curve of its own, its bar never the Dock's own frame
  fn 'static void XDockWaveApply(UIView *dock) {' "$1" > "$W/tv"
  grep -qF 'MSBDDockWaveSolve(n, restX, w, h, gDockWave.smooth, XDockMagnification(), gDockWave.influence, MSBD_DOCK_WAVE_RANGE, roomL, roomR, &wv);' "$W/tv" \
    && grep -qF 'MSBDDockWaveDividerTx(&wv, restX, w, v.center.x)' "$W/tv" && grep -qF 'MSBDDockWaveWiden(0, restW,' "$W/tv" && ! grep -qE 'dock\.(frame|bounds) *=' "$W/tv" \
    && grep -qF 'MSBDDockWaveHoverStep(&gDockWave, XDockMagnification() > 1.0001, dt);' "$1" \
    && fn 'static void XDockMagnify(CGPoint p) {' "$1" | grep -qF 'MSBDDockWaveHoverAt(&gDockWave, l.x);' && ! fn 'static void XDockMagnify(CGPoint p) {' "$1" | grep -qE 'cos\(|transform' \
    && fn 'static void XTVDock(void) {' "$1" | grep -qF 'if (gDockWave.influence > 0.0) { if (gDockWave.over) XDockMagnify(gTVCursorPos); XDockWaveApply(box); }'
}
c_layouts() {   # <Dock.x>: a layout while the pointer magnifies puts the wave back (the dividers laid out unmoved first)
  awk '/^%hook SBFloatingDockPlatterView/{f=1} f && /^- \(void\)layoutSubviews \{/{g=1} g{print} g && /^}/{exit}' "$1" > "$W/l1"
  awk '/^%hook SBFloatingDockView/{f=1} f && /^- \(void\)layoutSubviews \{/{g=1} g{print} g && /^}/{exit}' "$1" > "$W/l2"
  grep -qF 'if (gInfluence > 0.0 && gLinkPlatter == (UIView *)self) { gIcons = nil; [self dm_apply]; }' "$W/l1" \
    && sed -n 3p "$W/l2" | grep -qF 'DMWaveDockLaidOut((UIView *)self, NO);' && grep -qF 'DMWaveDockLaidOut((UIView *)self, YES);' "$W/l2" \
    && fn 'static void DMWaveDockLaidOut(UIView *dockView, BOOL after) {' "$1" | grep -qF 'if (gInfluence > 0.0) { gIcons = nil; [(SBFloatingDockPlatterView *)platter dm_apply]; }'
}
c_dividers() {   # <Dock.x> <DockColor.m>: the Dock's divider, the second one and Dock Background's line move by place, only over a plain move
  fn 'static void DMWaveDividers(UIView *platter, const MSBDDockWave *wv, const double *restX, const double *w) {' "$1" > "$W/d"
  grep -qF 'UIView *views[3] = { native, dock ? DMDockSecondDivider(dock) : nil, native ? DMDockColorLineOf(native) : nil };' "$W/d" \
    && grep -qF 'dx = MSBDDockWaveDividerTx(wv, restX, w, [d.superview convertPoint:d.center toView:platter].x);' "$W/d" \
    && fn 'static void DMWaveMoveDivider(UIView *d, UIView *platter, double dx) {' "$1" | grep -qF 'if (t.a != 1.0 || t.b != 0.0 || t.c != 0.0 || t.d != 1.0) return;' \
    && grep -qF 'UIView *DMDockColorLineOf(UIView *native) { return native ? objc_getAssociatedObject(native, kDCLineKey) : nil; }' "$2" \
    && fn '- (void)dm_apply {' "$1" | grep -qF 'DMWaveDividers(self, on ? &wv : NULL, restX, w);'
}
c_dots() {   # <RunningIndicator.m> <FinderIcon.m>: a placed dot holds still while its icon carries the wave (no magnified place baked into its frame)
  grep -qF 'if (dot && !dot.hidden && !CGRectIsEmpty(dot.frame) && !CGAffineTransformIsIdentity(iconView.transform)) return;' "$1" \
    && grep -qF 'if (n != 0 && !self.dot.hidden && !CGRectIsEmpty(self.dot.frame) && !CGAffineTransformIsIdentity(self.transform)) return;' "$2"
}
c_look() {   # <DockStyle.m>: our look's picture stretched by its middle column while the wave grows it, never drawn again per frame
  fn '- (instancetype)init {' "$1" | grep -qF '_draw.layer.contentsCenter = CGRectMake(0.5, 0.0, 0.0, 1.0);' \
    && fn '- (instancetype)init {' "$1" | grep -qF '_draw.contentMode = UIViewContentModeScaleToFill;' \
    && ! fn 'void DMDockStyleWiden(UIView *platter, CGFloat left, CGFloat right) {' "$1" | grep -qE 'setNeedsDisplay|DMStyleIcons\('
}
c_hold() {   # the hold switch: 1 in DockWave.h; at 0 the preprocessor leaves the old magnification only, in every file
  [ "$(grep -c '^#define MSBD_DOCKWAVE_SHIPPED 1$' "$H")" = 1 ] || return 1
  pp "$D" 0 > "$W/d0"; pp "$S" 0 > "$W/s0"; pp "$RI" 0 > "$W/r0"; pp "$FI" 0 > "$W/f0"
  ! grep -qE 'MSBDDockWave|DMWave|DMDockStyleWiden\(self|DMEditProxyMagnifyBy\(icon|dock-wave' "$W/d0" \
    && grep -qF 't = CGAffineTransformMakeScale(s, s);' "$W/d0" && grep -qF 'static CGFloat DMScale(CGFloat offset)' "$W/d0" && grep -qF 'DMEditProxyMagnify(icon, s);' "$W/d0" \
    && ! grep -qE 'contentsCenter|DMWave|DMDockStyleWiden' "$W/s0" && grep -qF '_draw.contentMode = UIViewContentModeRedraw;' "$W/s0" \
    && ! grep -qF 'CGAffineTransformIsIdentity(iconView.transform)) return;' "$W/r0" && ! grep -qF 'CGAffineTransformIsIdentity(self.transform)) return;' "$W/f0" \
    && pp "$D" 1 > "$W/d1" && ! grep -qE 'static CGFloat DMScale|static CGFloat DMBell' "$W/d1"
}
check "dm_apply: the items sorted where they rest, the wave solved on the stack, each icon scaled about its centre and moved (the move read in its superview), the old scale-only transform gone" "c_apply $D"
check "the Dock's background grows along the Dock (Apple's background and shadow from their resting frames, our look's view, the shelf's top) -- never the platter's own frame or bounds" "c_platter $D $S"
check "a Dock layout under a magnifying pointer puts the wave back (the dividers laid out unmoved first, the platter's background again)" "c_layouts $D"
check "the dividers (the Dock's, our second one, Dock Background's line) move by place, and only over a plain move of ours" "c_dividers $D $C"
check "running dots hold their place while their icon carries the wave (apps and Finder)" "c_dots $RI $FI"
check "our Dock looks stretch their picture by its middle column while the wave grows them: no redraw, no icon walk per frame" "c_look $S"
check "the external display's Dock (iPadOS 15) runs the same wave: DockWave.h eases and solves it, also after a rebuild under the cursor" "c_tv $X"
check "hold switch: MSBD_DOCKWAVE_SHIPPED 1; at 0 only the old magnification is left in Dock.x, DockStyle.m, RunningIndicator.m and FinderIcon.m" "c_hold"
check "Edit Home Screen's Launchpad stand-in moves with the wave" "fn 'void DMEditProxyMagnifyBy(UIView *library, CGFloat s, UIView *platter, CGFloat tx, CGFloat ty) {' $E | grep -qF 'MSBDEditProxyCentre(f.mid.x, f.off.x, f.k, s) + d.x'"

# ---- the sites, made to fail: each copy must fail its check ----
mutant() {   # <name> <file> <old> <new> <check function> [its second argument]: YES when the check fails on the copy
    local m="$W/mut-$1"
    OLD="$3" NEW="$4" perl -0pe 'BEGIN { $o = $ENV{OLD}; $n = $ENV{NEW} } $c = () = /\Q$o\E/g; die "not once: $c\n" if $c != 1; s/\Q$o\E/$n/' "$2" > "$m" || return 1
    case "$5" in
      c_platter) ! c_platter "$( [ "$2" = "$D" ] && echo "$m" || echo "$D")" "$( [ "$2" = "$S" ] && echo "$m" || echo "$S")" ;;
      c_dots)    ! c_dots "$( [ "$2" = "$RI" ] && echo "$m" || echo "$RI")" "$( [ "$2" = "$FI" ] && echo "$m" || echo "$FI")" ;;
      c_dividers) ! c_dividers "$( [ "$2" = "$D" ] && echo "$m" || echo "$D")" "$C" ;;
      c_hold)    ( D="$m"; ! c_hold ) ;;
      *)         ! "$5" "$m" ;;
    esac
}
check "made to fail: the platter's own frame widened instead of its background" \
  "mutant pframe $D 'DMDockStyleWiden(self, on ? wv.left : 0.0, on ? wv.right : 0.0);' 'self.frame = CGRectInset(self.frame, -(wv.left + wv.right) / 2.0, 0.0);' c_platter"
check "made to fail: the move scaled with the icon in dm_apply" \
  "mutant scaledapply $D 'icon.transform = on ? CGAffineTransformMake(s, 0.0, 0.0, s, d.x, d.y) : CGAffineTransformIdentity;' 'icon.transform = on ? CGAffineTransformTranslate(CGAffineTransformMakeScale(s, s), d.x, d.y) : CGAffineTransformIdentity;' c_apply"
check "made to fail: the move put in platter units into the icon's superview" \
  "mutant superunits $D 'CGPoint d = CGPointApplyAffineTransform(CGPointMake(wv.tx[k], wv.ty[k]), gWaveToSuper[order[k]]);' 'CGPoint d = CGPointMake(wv.tx[k], wv.ty[k]);' c_apply"
check "made to fail: the wave not put back after a resting pointer's layout" \
  "mutant nolayout $D 'if (gInfluence > 0.0 && gLinkPlatter == (UIView *)self) { gIcons = nil; [self dm_apply]; }' '' c_layouts"
check "made to fail: Dock Background's line left behind its divider" \
  "mutant noline $D 'UIView *views[3] = { native, dock ? DMDockSecondDivider(dock) : nil, native ? DMDockColorLineOf(native) : nil };' 'UIView *views[3] = { native, dock ? DMDockSecondDivider(dock) : nil, nil };' c_dividers"
check "made to fail: a dot measured again while its icon is magnified" \
  "mutant dot $RI 'if (dot && !dot.hidden && !CGRectIsEmpty(dot.frame) && !CGAffineTransformIsIdentity(iconView.transform)) return;' '' c_dots"
check "made to fail: the look redrawn every frame (no stretch)" \
  "mutant redraw $S '    _draw.layer.contentsCenter = CGRectMake(0.5, 0.0, 0.0, 1.0);' '' c_look"
check "made to fail: the wave left on with the hold switch at 0" \
  "mutant hold $D '#if MSBD_DOCKWAVE_SHIPPED
    DM_FEATURE_MARK(\"dock-wave\");' '#if 1
    DM_FEATURE_MARK(\"dock-wave\");' c_hold"

[ $fails = 0 ] && echo "test-dockwave: all checks pass" || { echo "test-dockwave: FAILED"; exit 1; }
