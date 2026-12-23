#!/bin/bash
# Mac test of 1.8.9.7's traffic-light feel (common/LightFeel.h, test-lightfeel.c): the symbols fade 0.10 s in / 0.12 s out when lit or unlit and
# come at once on a refresh or a new set; the finger's pill follows the finger with no ease behind it; its shadow path is made again only when its
# size moved by half a point -- then the wiring: statusbar/MSBDWindowCore.x (DMLightGroup -apply, the finger's magnifier) and
# statusbar/MSBDSystemMenus.m (About This iPad's red light, by the pointer and by a finger). Made-to-fail copies of the rule and of each site:
# each must fail. Mac only.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/t" test-lightfeel.c
"$W/t"
clang -O2 -Wall -Wno-unused-function -DMSBD_FEEL_FB11_SHIPPED=0 -o "$W/t0" test-lightfeel.c
"$W/t0" | sed 's/^/held: /'
fails=0
H=../common/LightFeel.h
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
sites() {   # $1 dir with common/ statusbar/
  local n=0 C=$1/m07view.x A=$1/statusbar/MSBDSystemMenus.m apply glyph lay col move xshow hover dot
  python3 -I m07view.py "$1/statusbar" > "$C" || return 1   # (the window core module as one text: 1.8.9.9 split MSBDWindowCore.x into unit files)
  apply=$(fn "$C" '- (void)apply {'); glyph=$(fn "$C" 'static void DMLightGlyphTo(UIView *g, BOOL lit, double fade) {')
  lay=$(fn "$C" '- (void)applyLayout:(MSBDLightMag)L {'); col=$(fn "$C" '- (void)collapse:(UIView *)outer pill:(UIView *)pill big:(NSArray<UIView *> *)big {'); move=$(fn "$C" '- (void)moveTo:(CGPoint)p {')
  dot=$(fn "$1/statusbar/MSBDNativeWindowFinder.m" '- (void)setDocumentEdited:(BOOL)edited {')
  xshow=$(fn "$A" 'static void DMAboutXShow(UIView *x, BOOL on, double fade) {'); hover=$(fn "$A" '- (void)hover:(UIHoverGestureRecognizer *)g {')
  sc() { if ! eval "$2"; then echo "  site FAIL  $1"; n=$((n+1)); fi; }
  sc "the hold switch ships (1)" "grep -qx '#define MSBD_FEEL_FB11_SHIPPED 1' $1/common/LightFeel.h"
  sc "-apply: the fade from the last state it left, then that state kept" \
    "printf 2>/dev/null '%s\n' \"\$apply\" | grep -qF 'double fade = MSBDLightGlyphFade(_glyphSeen, _glyphLit, self.lit);' && printf 2>/dev/null '%s\n' \"\$apply\" | grep -qF '_glyphSeen = YES; _glyphLit = self.lit;'"
  sc "  ... every non-disabled light's symbols go there (a disabled green's are left alone, as before)" \
    "printf 2>/dev/null '%s\n' \"\$apply\" | grep -qF 'if ([objc_getAssociatedObject(dot, kLightDisabledKey) boolValue]) continue;' && printf 2>/dev/null '%s\n' \"\$apply\" | grep -qF 'DMLightGlyphTo(g, self.lit, fade);'"
  sc "  ... and -apply still ends with the magnifier's look (test-lightmagnify S6)" \
    "printf 2>/dev/null '%s\n' \"\$apply\" | tail -2 | head -1 | grep -qF 'DMLightMagnifyCheck(self.container);'"
  sc "a symbol: by its alpha; one a disabled green hid comes back unhidden at 0; at once when no fade; else the fade, from where it is" \
    "printf 2>/dev/null '%s\n' \"\$glyph\" | grep -qF 'if (g.hidden) { g.alpha = 0.0; g.hidden = NO; }' && printf 2>/dev/null '%s\n' \"\$glyph\" | grep -qF 'if (!(fade > 0.0)) { if (g.alpha != to) g.alpha = to; return; }' && printf 2>/dev/null '%s\n' \"\$glyph\" | grep -qF 'animateWithDuration:fade delay:0 options:UIViewAnimationOptionBeginFromCurrentState'"
  sc "the finger's pill follows the finger: no animation at a move (the switch held: the old ease)" \
    "printf 2>/dev/null '%s\n' \"\$move\" | awk '/^#if MSBD_FEEL_FB11_SHIPPED\$/{a=1;next} a&&/^#else\$/{exit} a' | grep -qF '[UIView performWithoutAnimation:^{ [self applyLayout:L]; }];' && ! printf 2>/dev/null '%s\n' \"\$move\" | awk '/^#if MSBD_FEEL_FB11_SHIPPED\$/{a=1;next} a&&/^#else\$/{exit} a' | grep -qF 'animateWithDuration'"
  sc "its shadow path: made only when stale, and the size it was made for kept" \
    "printf 2>/dev/null '%s\n' \"\$lay\" | grep -qF 'if (MSBDLightShadowStale(_shadowW, _shadowH, L.pillW, L.pillH)) {' && printf 2>/dev/null '%s\n' \"\$lay\" | grep -qF '_shadowW = L.pillW; _shadowH = L.pillH;' && [ \$(printf 2>/dev/null '%s\n' \"\$lay\" | grep -c 'shadowPath = ') = 1 ]"
  sc "  ... a pill opening or closing forgets it (the next layout makes the open pill's own)" "printf 2>/dev/null '%s\n' \"\$col\" | grep -qF '_shadowW = 0; _shadowH = 0;'"
  sc "About's red light: the pointer fades its x from its last state (it starts hidden)" \
    "printf 2>/dev/null '%s\n' \"\$hover\" | grep -qF 'DMAboutXShow(self.glyph, over, MSBDLightGlyphFade(1, _over, over));' && printf 2>/dev/null '%s\n' \"\$hover\" | grep -qF '_over = over;'"
  sc "  ... a finger's press and lift show and hide it at once, through the same alpha (never the hidden flag alone)" \
    "[ \$(grep -c 'DMAboutXShow(wx, YES, 0); }] forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];' $A) = 2 ] && [ \$(grep -c 'DMAboutXShow(wx, NO, 0); }] forControlEvents:UIControlEventTouchCancel | UIControlEventTouchDragExit];' $A) = 2 ] && ! grep -qF 'wx.hidden = ' $A"
  sc "  ... the show: unhidden at alpha 0 first, then at once or faded" \
    "printf 2>/dev/null '%s\n' \"\$xshow\" | grep -qF 'if (x.hidden) { x.alpha = 0.0; x.hidden = NO; }' && printf 2>/dev/null '%s\n' \"\$xshow\" | grep -qF 'if (!(fade > 0.0)) { x.alpha = on ? 1.0 : 0.0; return; }'"
  sc "the dot of unsaved changes: -apply fades it against the symbols, so it is never under the x" \
    "printf 2>/dev/null '%s\n' \"\$apply\" | grep -qF 'else if (g.tag == kMSBDLightEditedTag) DMLightGlyphTo(g, !self.lit, fade);'"
  sc "  ... put into the red light once, taken out when saved, and only our own text window says so" \
    "printf 2>/dev/null '%s\n' \"\$dot\" | grep -qF 'if (!edited) { [mark removeFromSuperview]; return; }' && printf 2>/dev/null '%s\n' \"\$dot\" | grep -qF 'if (mark || !red) return;' && [ \$(grep -h 'documentEdited = _edited;' $1/statusbar/*.m $1/statusbar/*.x | grep -c 'self') = 1 ]"
  return $n
}
mkdir -p "$W/s"; cp -R ../common ../statusbar "$W/s/"
out=$(sites "$W/s") && echo "PASS  site checks" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
mut() {
  rm -rf "$W/m"; mkdir -p "$W/m"; cp -R "$W/s/common" "$W/s/statusbar" "$W/m/"
  # (statusbar/MSBDWindowCore.x: the line in whichever of the window core module's files has it -- 1.8.9.9 split it into unit files)
  python3 -I -c 'import glob, os, sys; d=os.path.dirname(sys.argv[1]); c=[sys.argv[1]]+(sorted(p for p in glob.glob(os.path.join(d,"*.x")) if p!=sys.argv[1] and "#import \"MSBDWindowCoreInternal.h\"" in open(p).read()) if sys.argv[1].endswith("/MSBDWindowCore.x") else []); f=[p for p in c if sys.argv[2] in open(p).read()]; assert f; s=open(f[0]).read(); open(f[0],"w").write(s.replace(sys.argv[2],sys.argv[3],1))' "$W/m/$2" "$3" "$4" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$W/m" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
mut held common/LightFeel.h '#define MSBD_FEEL_FB11_SHIPPED 1' '#define MSBD_FEEL_FB11_SHIPPED 0'
mut nokeep statusbar/MSBDWindowCore.x '_glyphSeen = YES; _glyphLit = self.lit;' '_glyphSeen = YES;'
mut disabledtoo statusbar/MSBDWindowCore.x '        if ([objc_getAssociatedObject(dot, kLightDisabledKey) boolValue]) continue;
        dot.backgroundColor = active' '        dot.backgroundColor = active'
mut stayshidden statusbar/MSBDWindowCore.x 'if (g.hidden) { g.alpha = 0.0; g.hidden = NO; }' ''
mut alwaysanim statusbar/MSBDWindowCore.x 'if (!(fade > 0.0)) { if (g.alpha != to) g.alpha = to; return; }' ''
mut moveeases statusbar/MSBDWindowCore.x '[UIView performWithoutAnimation:^{ [self applyLayout:L]; }];' '[UIView animateWithDuration:0.14 delay:0 options:0 animations:^{ [self applyLayout:L]; } completion:nil];'
mut shadowevery statusbar/MSBDWindowCore.x 'if (MSBDLightShadowStale(_shadowW, _shadowH, L.pillW, L.pillH)) {' 'if (1) {'
mut shadownosize statusbar/MSBDWindowCore.x '_shadowW = L.pillW; _shadowH = L.pillH;' ''
mut collapsekeeps statusbar/MSBDWindowCore.x '_shadowW = 0; _shadowH = 0;' ''
mut aboutnofade statusbar/MSBDSystemMenus.m 'DMAboutXShow(self.glyph, over, MSBDLightGlyphFade(1, _over, over));' 'DMAboutXShow(self.glyph, over, 0);'
mut abouthidden statusbar/MSBDSystemMenus.m '{ DMAboutXShow(wx, YES, 0); }]' '{ wx.hidden = NO; }]'
mut dotunderx statusbar/MSBDWindowCore.x 'DMLightGlyphTo(g, !self.lit, fade);' 'DMLightGlyphTo(g, self.lit, fade);'
mut dotstays statusbar/MSBDNativeWindowFinder.m 'if (!edited) { [mark removeFromSuperview]; return; }' 'if (!edited) return;'
mut aboutnostate statusbar/MSBDSystemMenus.m '    _over = over;
}' '}'
hmut() {
  rm -rf "$W/h"; mkdir -p "$W/h/common" "$W/h/tools"; cp test-lightfeel.c "$W/h/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4]))' $H "$2" "$W/h/common/LightFeel.h" "$3" || { echo "FAIL  rule mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$W/h/t" "$W/h/tools/test-lightfeel.c" 2>/dev/null || { echo "FAIL  rule mutant $1 does not build"; fails=1; return; }
  if "$W/h/t" >/dev/null; then echo "FAIL  rule mutant $1 passed"; fails=1; else echo "PASS  rule mutant $1 is caught"; fi
}
hmut slowin '#define kMSBDLightGlyphIn   0.10' '#define kMSBDLightGlyphIn   0.25'
hmut sameinout 'return lit ? kMSBDLightGlyphIn : kMSBDLightGlyphOut;' 'return kMSBDLightGlyphIn;'
hmut fadefirst 'if (!seen || (wasLit != 0) == (lit != 0)) return 0.0;' 'if ((wasLit != 0) == (lit != 0)) return 0.0;'
hmut faderefresh 'if (!seen || (wasLit != 0) == (lit != 0)) return 0.0;' 'if (!seen) return 0.0;'
hmut rawbool 'if (!seen || (wasLit != 0) == (lit != 0)) return 0.0;' 'if (!seen || wasLit == lit) return 0.0;'
hmut step2 '#define kMSBDLightShadowStep 0.5' '#define kMSBDLightShadowStep 2.0'
hmut stepzero '#define kMSBDLightShadowStep 0.5' '#define kMSBDLightShadowStep 0.0'
hmut widthonly 'return fabs(w - lastW) >= kMSBDLightShadowStep || fabs(h - lastH) >= kMSBDLightShadowStep;' 'return fabs(w - lastW) >= kMSBDLightShadowStep;'
hmut nannokeep 'if (!(lastW > 0) || !(lastH > 0) || !isfinite(w) || !isfinite(h)) return 1;' 'if (!(lastW > 0) || !(lastH > 0)) return 1;'
[ $fails = 0 ] && echo "test-lightfeel: all checks pass" || { echo "test-lightfeel: FAILED"; exit 1; }
