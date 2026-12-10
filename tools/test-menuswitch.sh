#!/bin/bash
# Mac test of 1.8.9.8's switch from one open menu to the next (167; common/MenuFeel.h, common/EditMenuRule.h, test-menuswitch.c): with a menu
# open the pointer keeps the open title while it is on its own area (the titles' areas overlap: before, the two menus swapped back and forth
# across the overlap); the next menu comes at once and the old one fades out under it, the highlight slides (Reduce Motion: at once); the Edit
# menu's first frame shows the app's last answer while a busy app has not answered; one of the app's own menus (it waits for the app's answer):
# the open menu is kept until it is ready, then the switch; the touch that switched ends as a cancel (its lift is not a tap outside); the menu
# window lets touches and the pointer reach that catch-all; a switch through a title's own button ends in the frame of the next menu. Then the wiring in the menu bar module (read as one text
# through m04view.py) and made-to-fail copies of the rules and of each site: each must fail. Mac only.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wextra -Werror -Wno-unused-function -o "$W/t" test-menuswitch.c
"$W/t"
clang -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wno-unused-function -o "$W/ts" test-menuswitch.c
"$W/ts" > /dev/null && echo "PASS  the rules under AddressSanitizer + UBSan" || { echo "FAIL  the rules under AddressSanitizer + UBSan"; exit 1; }
fails=0
cat > "$W/sites.py" <<'PY'
import sys, re, subprocess
root = sys.argv[1]
M = subprocess.run([sys.executable, "-I", sys.argv[2], root + "/statusbar"], capture_output=True, text=True, check=True).stdout
FE = open(root + "/common/MenuFeel.h").read()
def fn(head):
    i = M.find(head)
    if i < 0: return ""
    j = M.find("\n}\n", i)
    return M[i:j + 3] if j > 0 else ""
def block(head, end):
    i = M.find(head)
    if i < 0: return ""
    j = M.find(end, i)
    return M[i:j] if j > 0 else ""
n = 0
def ck(what, ok):
    global n
    if not ok: print("  site FAIL  " + what); n += 1
hover = fn("static void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) {")
ck("the hover picks with the rule (the open title keeps the pointer on its own area)", "int pick = MSBDMenuHoverPick(p.x, p.y, areas, n, cur);" in hover
   and "if (b == current) cur = n;" in hover and "if (!b || b.hidden) continue;" in hover and "b == weakCurrent) continue;" not in hover)
ck("  ... and switches through the switch's begin and end around the opener", re.search(r"if \(pick >= 0\) \{\n\s+UIButton \*b = titles\[pick\];\n(.*\n){3}\s+DMMenuSwitchBegin\(\);[^\n]*\n            DMOpenBarTitle\(b\);\n\s+DMMenuSwitchEnd\(\);", hover) is not None
   and "DMRemoveOverlayNow" not in hover)
ck("  ... an app's own menu: the open one kept (no begin / end here), asked once while on its way, the wait ended back on the open title",
   "if (DMMenuSwitchKeepsOld(b)) { DMOpenBarTitle(b); return; }" in hover
   and "if (gOverlay && b == gDMSwitchKeptTitle && gDMSwitchKeptFrom == gOverlay) return;" in hover
   and "} else if (cur >= 0 && MSBDTitleAreaHas(areas[cur], p.x, p.y)) gDMSwitchKeptTitle = nil;" in hover
   and hover.find("b == gDMSwitchKeptTitle") < hover.find("DMMenuSwitchKeepsOld(b)") < hover.find("DMMenuSwitchBegin();"))
tap = block("@implementation DMTitleTapSwitch", "\n@end")
ck("a touch on another title: both paths begin the switch, open, end it (an app's own menu: kept)", tap.count("if (!keep) DMMenuSwitchBegin();") == 2 and tap.count("if (!keep) DMMenuSwitchEnd();") == 2
   and tap.count("BOOL keep = DMMenuSwitchKeepsOld(b);") == 2 and "DMRemoveOverlayNow" not in tap
   and re.search(r"if \(!keep\) DMMenuSwitchBegin\(\);\n(\s+(else )?if \(.*\n)+\s+else DMOpenMenuForButton\(b\);\n\s+if \(!keep\) DMMenuSwitchEnd\(\);", tap) is not None)
ov = block("@implementation DMOverlayControl", "\n@end")
ck("  ... the touch's lift is a cancel, not a tap outside (the menu it switched from stays a moment): marked before the switch, on every catch-all",
   "if (b && [g.view isKindOfClass:[DMOverlayControl class]]) ((DMOverlayControl *)g.view).switchTouch = touch;" in tap
   and tap.find("((DMOverlayControl *)g.view).switchTouch = touch;") < tap.find("if (b) dispatch_async(")
   and "UIControl *o = [[DMOverlayControl alloc] initWithFrame:host.bounds];" in fn("static UIControl *DMMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) {")
   and "if (t && [touches containsObject:t]) { self.switchTouch = nil; [super touchesCancelled:touches withEvent:event]; return; }\n    [super touchesEnded:touches withEvent:event];" in ov)
ck("  ... kept only for an app's own menu with a menu open","static BOOL DMMenuSwitchKeepsOld(UIButton *b) { return gOverlay != nil && DMAMSlotOf(b) >= 0; }" in M)
kp = fn("static BOOL DMTitleTapWithMenuOpenKeep(UIButton *btn, UIView **keptOut) {")
ck("the keep: another title with a menu open keeps it (no removal), the same title closes it", "*keptOut = gOverlay;" in kp and "gDMSwitchKeptFrom = gOverlay; gDMSwitchKeptTitle = btn;" in kp
   and "if (!cur || cur == btn || !btn) { DMCloseOverlay(); return YES; }" in kp and "DMRemoveOverlayNow" not in kp and "DMMenuSizeTake(btn);" in kp)
ck("  ... still kept = the same menu open and the same title on its way", "return kept && btn && gOverlay == kept && gDMSwitchKeptFrom == kept && gDMSwitchKeptTitle == btn;" in fn("static BOOL DMMenuSwitchKeptStill(UIView *kept, UIButton *btn) {"))
own = fn("static void DMOpenAppOwnMenu(UIButton *btn) {")
ck("an app's own menu: keeps the open one, opens only while it is still kept, switches as it is presented", "if (DMTitleTapWithMenuOpenKeep(btn, &kept)) return;" in own and "DMTitleTapWithMenuOpen(btn)" not in own
   and "if (!f || (switching ? !DMMenuSwitchKeptStill(weakKept, weakBtn) : gOverlay != nil)) return;" in own
   and re.search(r"if \(switching\) DMMenuSwitchBegin\(\);[^\n]*\n\s+DMPresentMenu\(b, &gAMLabelKeys\[i\], &gAMPillKeys\[i\], items\);\n\s+if \(switching\) DMMenuSwitchEnd\(\);", own) is not None)
ck("  ... nothing to open: the kept one goes (as before)", own.count("if (kept) DMCloseOverlay(); return; }") == 2 and "if (switching) DMCloseOverlay(); return; }" in own)
beg = fn("static void DMMenuSwitchBegin(void) {")
ck("the begin: at once (DMRemoveOverlayNow) with no fade -- style 0, Reduce Motion", "if (!o || gDMSwitchTimes.oldFade <= 0.0) { DMRemoveOverlayNow(); return; }" in beg)
ck("  ... else the old menu closes over the switch's time, then the close's own time again", "gDMCloseSecs = gDMSwitchTimes.oldFade;\n    DMCloseOverlay();\n    gDMCloseSecs = 0.12;" in beg)
ck("  ... an older menu still fading goes at once (never more than two)", "if (older && older != o) { [older.layer removeAllAnimations]; [older removeFromSuperview]; }" in beg and "gDMSwitchGhost = o;" in beg)
ck("  ... the times from the rule, Reduce Motion read", "return MSBDMenuSwitchFor(style, ms, MSBReduceMotion());" in fn("static MSBDMenuSwitchTimes DMMenuSwitchTimesNow(void) {")
   and "gDMSwitchTimes = DMMenuSwitchTimesNow();" in beg)
tn = fn("static MSBDMenuSwitchTimes DMMenuSwitchTimesNow(void) {")
ck("the A/B file is read in debug builds only", re.search(r"#if DEBUG\n[^#]*/tmp/msb-menuswitch[^#]*#endif", tn) is not None and tn.count("/tmp/msb-menuswitch") == 1)
end = fn("static void DMMenuSwitchEnd(void) {")
ck("the end: nothing when no new menu opened", "if (!o || o == gDMSwitchFrom) return;" in end)
ck("  ... the new menu fades in only when the style says (2)", "if (t.newFade > 0.0) for (UIView *v in o.subviews) {" in end)
ck("  ... the highlight slides only when the style says, in the same bar, the new pill hidden until it lands", "if (t.slide <= 0.0 || !bar || !pill || pill.hidden || pill.superview != bar" in end
   and "pill.hidden = YES;" in end and "if (p && p == gPill && gOverlay) p.hidden = NO;" in end and "if (!sv || sv != gDMSwitchSlider) return;" in end)
close = fn("static void DMCloseOverlay(void) {"); rem = fn("static void DMRemoveOverlayNow(void) {")
ck("the close fades over gDMCloseSecs (0.12 s unless a switch sets it)", "[UIView animateWithDuration:gDMCloseSecs animations:^{ o.alpha = 0.0; }" in close and "static double gDMCloseSecs = 0.12;" in M)
ck("every close and removal stops a slide on its way and ends a kept wait", "    gPill.hidden = YES;\n    DMMenuSlideStop();\n    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;\n" in close
   and "    gPill.hidden = YES;\n    DMMenuSlideStop();\n    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;\n" in rem)
tb = fn("static BOOL DMTitleTapWithMenuOpen(UIButton *btn) {")
ck("a title tapped through its own button with a menu open: the same switch, its end after the opener has presented",
   "        DMMenuSwitchBegin();\n        gDMSwitchEndPending = YES;" in tb and "dispatch_async(dispatch_get_main_queue(), ^{ DMMenuSwitchEndPending(); });" in tb
   and "DMRemoveOverlayNow" not in tb and "if (!cur || cur == btn || !btn) { DMCloseOverlay(); return YES; }" in tb)
pe = fn("static void DMMenuSwitchEndPending(void) {")
ck("  ... ended once: by the opener (in the frame of the next menu) or else on the next turn of the main queue",
   "    if (!gDMSwitchEndPending) return;\n    gDMSwitchEndPending = NO;\n    DMMenuSwitchEnd();\n" in pe)
for nm, head in (("the Apple menu", "static void DMOpenMenu(UIButton *btn) {"), ("DMPresentMenu", "static void DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) {")):
    op = fn(head)
    ck("  ... " + nm + " ends it as its last step, after its highlight shows", op.count("DMMenuSwitchEndPending();") == 1 and "gPill.hidden = NO;" in op
       and op.find("gPill.hidden = NO;") < op.find("DMMenuSwitchEndPending();") and op.rstrip().endswith("}") and op.rstrip()[:-1].rstrip().split("\n")[-1].lstrip().startswith("DMMenuSwitchEndPending();"))
ht = fn("static UIView *DMMenuWindowHitTest(id self, SEL _cmd, CGPoint point, UIEvent *event) {")
ck("the menu window lets touches and the pointer reach the catch-all (a DMOverlayControl), as a plain UIControl before",
   "if (![v isMemberOfClass:[DMOverlayControl class]] && ![NSStringFromClass([v class]) isEqualToString:@\"UIControl\"]) continue;" in ht)
ed = fn("static void DMOpenEditMenu(UIButton *btn) {")
ck("the Edit menu's first frame: the app's last answer while it has not answered", "BOOL known = !answered && !barStuck && DMEditLastFor(activeBundle, pid, &last);" in ed
   and "answered = MSBDEditFirstFrame(answered, appMask, known, last, &appMask);" in ed and ed.find("MSBDEditFirstFrame") < ed.find("uint32_t eff = MSBDEditEffectiveMask(answered"))
ck("  ... the answers remembered (in time and late)", "DMEditRemember(bundle, pid, maskOut ? *maskOut : 0);" in fn("static BOOL DMEditQueryAppOnDemand(")
   and "DMEditRemember(b, gDMEditLivePid, liveMask);" in fn("static void DMEditLiveAnswer(NSString *b, uint32_t seq, uint64_t w) {"))
ck("the shipped style is one line (KT's pick)", "#define MSBD_MENU_SWITCH_STYLE kMSBDMenuSwitchFadeUnder   // (KT's pick from the A/B sets this one line)" in FE)
sys.exit(1 if n else 0)
PY
sites() { python3 -I "$W/sites.py" "$1" "$PWD/m04view.py"; }
mkdir -p "$W/s"; cp -R ../common ../statusbar "$W/s/"
out=$(sites "$W/s") && echo "PASS  site checks" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
mut() {   # name file old new: a copy with one change must fail the site checks
  rm -rf "$W/m"; mkdir -p "$W/m"; cp -R "$W/s/common" "$W/s/statusbar" "$W/m/"
  python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); assert s.count(sys.argv[2])>=1; open(p,"w").write(s.replace(sys.argv[2],sys.argv[3],1))' "$W/m/$2" "$3" "$4" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$W/m" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
MW=statusbar/MSBDMenuWindow.x; AM=statusbar/MSBDAppMenusHost.x
mut firstother $MW '            if (b == current) cur = n;' '            if (b == current) continue;'
mut hoverinstant $MW '            DMMenuSwitchBegin();   // (the next menu at once' '            DMRemoveOverlayNow();   // (the next menu at once'
mut noend $MW '            DMOpenBarTitle(b);
            DMMenuSwitchEnd();' '            DMOpenBarTitle(b);'
mut tapinstant $MW '        BOOL keep = DMMenuSwitchKeepsOld(b);
        if (!keep) DMMenuSwitchBegin();' '        BOOL keep = DMMenuSwitchKeepsOld(b);
        if (!keep) DMRemoveOverlayNow();'
mut rmfades $MW 'if (!o || gDMSwitchTimes.oldFade <= 0.0) { DMRemoveOverlayNow(); return; }' 'if (!o) { DMRemoveOverlayNow(); return; }'
mut closestays $MW '    DMCloseOverlay();
    gDMCloseSecs = 0.12;' '    DMCloseOverlay();'
mut ghostspile $MW 'if (older && older != o) { [older.layer removeAllAnimations]; [older removeFromSuperview]; }' '(void)older;'
mut closefixed $MW '[UIView animateWithDuration:gDMCloseSecs animations:^{ o.alpha = 0.0; }' '[UIView animateWithDuration:0.12 animations:^{ o.alpha = 0.0; }'
mut slidekept $MW '    gPill.hidden = YES;
    DMMenuSlideStop();
    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;
    DMAMOverlayGone();   // (the app'"'"'s titles that waited under it are laid out now' '    gPill.hidden = YES;
    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;
    DMAMOverlayGone();   // (the app'"'"'s titles that waited under it are laid out now'
mut pillshown $MW '        if (p && p == gPill && gOverlay) p.hidden = NO;' '        if (p) p.hidden = NO;'
mut abrelease $MW '#if DEBUG
    NSString *ab =' '#if 1
    NSString *ab ='
mut editall $AM '        answered = MSBDEditFirstFrame(answered, appMask, known, last, &appMask);' '        (void)known;'
mut editnolive $AM '    DMEditRemember(b, gDMEditLivePid, liveMask);' ''
mut keepremoves $MW '        *keptOut = gOverlay;' '        DMRemoveOverlayNow();'
mut ownremoves $AM '    if (DMTitleTapWithMenuOpenKeep(btn, &kept)) return;' '    if (DMTitleTapWithMenuOpen(btn)) return;'
mut nostill $AM '(switching ? !DMMenuSwitchKeptStill(weakKept, weakBtn) : gOverlay != nil)' '(gOverlay != nil && !switching)'
mut nobeginkept $AM '        if (switching) DMMenuSwitchBegin();' ''
mut closekeeps $MW '    DMMenuSlideStop();
    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;
    DMAMOverlayGone();   // (the app'"'"'s titles that waited under it are laid out now' '    DMMenuSlideStop();
    DMAMOverlayGone();   // (the app'"'"'s titles that waited under it are laid out now'
mut hoverasks $MW '            if (gOverlay && b == gDMSwitchKeptTitle && gDMSwitchKeptFrom == gOverlay) return;' ''
mut hoverkeepnot $MW '            if (DMMenuSwitchKeepsOld(b)) { DMOpenBarTitle(b); return; }' ''
mut tapnokeep $MW '        BOOL keep = DMMenuSwitchKeepsOld(b);' '        BOOL keep = NO;'
mut liftcloses $MW '    if (b && [g.view isKindOfClass:[DMOverlayControl class]]) ((DMOverlayControl *)g.view).switchTouch = touch;' ''
mut overlayplain $MW '    UIControl *o = [[DMOverlayControl alloc] initWithFrame:host.bounds];' '    UIControl *o = [[UIControl alloc] initWithFrame:host.bounds];'
mut buttoninstant $MW '        DMLog(@"[menu] another title tapped while a menu is open: switching menus");
        DMMenuSwitchBegin();' '        DMLog(@"[menu] another title tapped while a menu is open: switching menus");
        DMRemoveOverlayNow();'
mut buttonnoend $MW '        dispatch_async(dispatch_get_main_queue(), ^{ DMMenuSwitchEndPending(); });   // (an opener that does not: its status item'"'"'s menu)
    }
    DMMenuSizeTake(btn);' '    }
    DMMenuSizeTake(btn);'
mut buttonlate $MW '        gDMSwitchEndPending = YES;   // (ended by the opener' '        // (ended by the opener'
mut pendtwice $MW '    if (!gDMSwitchEndPending) return;
    gDMSwitchEndPending = NO;
' '    if (!gDMSwitchEndPending) return;
'
mut applelate $MW '    DMMenuSwitchEndPending();   // (a switch from another title'"'"'s own button ends here, in this frame)' ''
mut presentlate $AM '    DMMenuSwitchEndPending();   // (a switch from another title'"'"'s own button ends here, in this frame: MSBDMenuWindow.x)' ''
mut hitplain $MW 'if (![v isMemberOfClass:[DMOverlayControl class]] && ![NSStringFromClass([v class]) isEqualToString:@"UIControl"]) continue;' 'if (![NSStringFromClass([v class]) isEqualToString:@"UIControl"]) continue;'
mut liftends $MW '{ self.switchTouch = nil; [super touchesCancelled:touches withEvent:event]; return; }' '{ self.switchTouch = nil; }'
hmut() {   # name old new: a copy of the rules with one change must fail test-menuswitch.c
  rm -rf "$W/h"; mkdir -p "$W/h/common" "$W/h/tools"; cp test-menuswitch.c "$W/h/tools/"; cp ../common/MenuFeel.h ../common/EditMenuRule.h "$W/h/common/"
  python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); assert s.count(sys.argv[2])==1; open(p,"w").write(s.replace(sys.argv[2],sys.argv[3]))' "$W/h/common/$2" "$3" "$4" || { echo "FAIL  rule mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$W/h/t" "$W/h/tools/test-menuswitch.c" 2>/dev/null || { echo "FAIL  rule mutant $1 does not build"; fails=1; return; }
  if "$W/h/t" >/dev/null; then echo "FAIL  rule mutant $1 passed"; fails=1; else echo "PASS  rule mutant $1 is caught"; fi
}
hmut nohold MenuFeel.h '    if (cur >= 0 && cur < n && MSBDTitleAreaHas(a[cur], x, y)) return -1;' ''
hmut firstwins MenuFeel.h '        if (best < 0 || d < bestD) { best = i; bestD = d; }' '        if (best < 0) { best = i; bestD = d; }'
hmut rmmoves MenuFeel.h '    if (reduceMotion || style == kMSBDMenuSwitchInstant || ms == 0) return t;' '    if (style == kMSBDMenuSwitchInstant || ms == 0) return t;'
hmut newfades MenuFeel.h '    if (style == kMSBDMenuSwitchCrossfade) t.newFade = s;' '    t.newFade = s;'
hmut noslide MenuFeel.h '    if (style != kMSBDMenuSwitchFadeOnly) t.slide = s;' ''
hmut noclamp MenuFeel.h '    if (ms > kMSBDMenuSwitchMaxMs) ms = kMSBDMenuSwitchMaxMs;' ''
hmut longfade MenuFeel.h '#define kMSBDMenuSwitchMs 80 ' '#define kMSBDMenuSwitchMs 120 '
hmut editguess EditMenuRule.h '    if (lastKnown) { *mask = lastAnswer & kMSBDEditAllMask; return true; }' ''
[ $fails = 0 ] && echo "test-menuswitch: all checks pass" || { echo "test-menuswitch: FAILED"; exit 1; }
