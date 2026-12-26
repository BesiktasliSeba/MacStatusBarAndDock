#!/bin/bash
# Mac test of 1.8.9.7's menu feel (common/MenuFeel.h, test-menufeel.c): the bar's menus open at once; with a menu open, the pointer moving onto
# a status item opens its menu as onto a title; a row picked by a finger or a click blinks (off 60 ms, on 60 ms) before its menu closes and
# its command runs -- then the wiring in statusbar/MSBDMenuBar.x (the Apple menu and DMPresentMenu, the hover's items, DMRow, DMCloseThen).
# Made-to-fail copies of the rule and of each site: each must fail. Mac only.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/t" test-menufeel.c
"$W/t"
clang -O2 -Wall -Wno-unused-function -DMSBD_FEEL_FB01_SHIPPED=0 -o "$W/t0" test-menufeel.c
"$W/t0" | sed 's/^/held: /'
fails=0
H=../common/MenuFeel.h
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
sites() {   # $1 dir with common/ statusbar/
  local n=0 M=$1/m04view.x ct blink fire refresh hover bar apple pres
  python3 -I m04view.py "$1/statusbar" > "$M" || return 1   # (the menu bar module as one text: 1.8.9.8 split MSBDMenuBar.x into unit files)
  ct=$(fn "$M" 'static dispatch_block_t DMCloseThen(dispatch_block_t action) {'); blink=$(fn "$M" 'static void DMRowBlinkThenClose(DMRow *row, dispatch_block_t action) {')
  fire=$(fn "$M" '- (void)fire:(id)sender forEvent:(UIEvent *)event {'); refresh=$(awk '/^@implementation DMRow$/,/^@end$/' "$M" | fn /dev/stdin '- (void)refresh {')
  hover=$(fn "$M" 'static void DMAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) {'); bar=$(fn "$M" 'static void DMOpenBarTitle(UIButton *b) {')
  apple=$(awk '/^static void DMOpenMenu\(UIButton \*btn\) \{$/{f=1} f{print} f&&/^}$/{exit}' "$M"); pres=$(fn "$M" 'static void DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) {')
  sc() { if ! eval "$2"; then echo "  site FAIL  $1"; n=$((n+1)); fi; }
  sc "the hold switch ships (1)" "grep -qx '#define MSBD_FEEL_FB01_SHIPPED 1   // (hold switch: 0 = the 0.10 s fade in and no blink, as before)' $1/common/MenuFeel.h"
  sc "the Apple menu and every other menu of the bar open at once (the fade only when the rule asks for one)" \
    "( for f in \"\$apple\" \"\$pres\"; do printf 2>/dev/null '%s\n' \"\$f\" | grep -qF 'if (MSBDMenuOpenFade() > 0.0) {' && printf 2>/dev/null '%s\n' \"\$f\" | grep -qF '[UIView animateWithDuration:MSBDMenuOpenFade() animations:^{ panel.alpha = 1.0; }];' && ! printf 2>/dev/null '%s\n' \"\$f\" | grep -qF 'animateWithDuration:0.10' || exit 1; done )"
  sc "with a menu open, the pointer onto a status item (SSH, VPN, Wi-Fi, AirPods, battery) opens its menu; Control Center's icon and the clock do not" \
    "printf 2>/dev/null '%s\n' \"\$hover\" | awk '/^#if MSBD_FEEL_FB01_SHIPPED/{a=1;next} a&&/^#else/{exit} a' | tr -d ' \n' | grep -qF 'kAudioButtonKey,kSSHButtonKey,kVPNButtonKey,kWiFiButtonKey,kAirPodsButtonKey,kBattButtonKey,DM_AM_BUTTONS};' && ! printf 2>/dev/null '%s\n' \"\$hover\" | grep -qE 'kCCButtonKey|kClockButtonKey' && printf 2>/dev/null '%s\n' \"\$hover\" | grep -qF '            DMOpenBarTitle(b);'"
  sc "  ... each status item to its own menu, the titles as before" \
    "( for k in 'kSSHButtonKey)) DMOpenSSHMenu(b);' 'kVPNButtonKey)) DMOpenVPNMenu(b);' 'kWiFiButtonKey)) DMOpenWiFiMenu(b);' 'kBattButtonKey)) DMOpenBatteryMenu(b);' 'kAirPodsButtonKey)) DMOpenAirPodsMenu(b);' '    else DMOpenMenuForButton(b);'; do printf 2>/dev/null '%s\n' \"\$bar\" | grep -qF \"\$k\" || exit 1; done ) && ! printf 2>/dev/null '%s\n' \"\$bar\" | grep -qE 'kCCButtonKey|ControlCenter'"
  sc "a row fired by a touch or a click is the one being fired while its handler runs (no event: none)" \
    "printf 2>/dev/null '%s\n' \"\$fire\" | tr -d '\n' | grep -qF '    gDMRowFiring = event ? self : nil;   // (a touch or a click; an assistive feature'\''s or the keyboard'\''s use has no event: no blink)    self.handler();    gDMRowFiring = nil;'"
  sc "a row's look: the rule's, with the blink (the row's own state otherwise)" "printf 2>/dev/null '%s\n' \"\$refresh\" | grep -qF 'BOOL lit = MSBDRowLit(self.enabled, self.hovering, self.highlighted, _msbdBlink);'"
  sc "a pick in a bar menu: the blink when the rule says, else the close as before" \
    "printf 2>/dev/null '%s\n' \"\$ct\" | grep -qF 'if (gDMRowsHost != kDMRowsHostMenu) return DMCCTCloseThen(action);' && printf 2>/dev/null '%s\n' \"\$ct\" | grep -qF 'if (MSBDMenuBlinks(row != nil, YES, gOverlay != nil && [row isDescendantOfView:gOverlay], MSBReduceMotion())) { DMRowBlinkThenClose(row, action); return; }' && printf 2>/dev/null '%s\n' \"\$ct\" | grep -qF 'DMRow *row = gDMRowFiring;'"
  sc "  ... the blink: the menu takes no touch, the row off, then on, then the menu closes (if still the same) and the command runs once it is gone" \
    "printf 2>/dev/null '%s\n' \"\$blink\" | tr -d '\n' | sed 's/  */ /g' | grep -qF '== (IMP)DMMenuWindowHitTest) o.userInteractionEnabled = NO; else { UIView *still = [[UIView alloc] initWithFrame:o.bounds]; [o addSubview:still]; } gDMBlinkFrom = o; gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;' && printf 2>/dev/null '%s\n' \"\$blink\" | tr -d '\n' | sed 's/  */ /g' | grep -qF '[row msbd_setBlink:kMSBDRowLookOff]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDMenuBlinkOff * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [row msbd_setBlink:kMSBDRowLookOn]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDMenuBlinkOn * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gDMBlinkFrom == o) gDMBlinkFrom = nil; if (gOverlay == o) DMCloseOverlay();' && printf 2>/dev/null '%s\n' \"\$blink\" | grep -qF 'dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), action);'"
  sc "test-menubarheight's DMRow range still found (its exact first line)" "grep -qx '@implementation DMRow' $M"
  return $n
}
mkdir -p "$W/s"; cp -R ../common ../statusbar "$W/s/"
out=$(sites "$W/s") && echo "PASS  site checks" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
mut() {
  rm -rf "$W/m"; mkdir -p "$W/m"; cp -R "$W/s/common" "$W/s/statusbar" "$W/m/"
  # (statusbar/MSBDMenuBar.x: the line in whichever of the menu bar module's files has it -- 1.8.9.8 split it into unit files)
  python3 -I -c 'import glob, os, sys; d=os.path.dirname(sys.argv[1]); c=[sys.argv[1]]+(sorted(p for p in glob.glob(os.path.join(d,"*.x")) if p!=sys.argv[1] and "#import \"MSBDMenuBarInternal.h\"" in open(p).read()) if sys.argv[1].endswith("/MSBDMenuBar.x") else []); f=[p for p in c if sys.argv[2] in open(p).read()]; assert f; s=open(f[0]).read(); open(f[0],"w").write(s.replace(sys.argv[2],sys.argv[3],1))' "$W/m/$2" "$3" "$4" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$W/m" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
M=statusbar/MSBDMenuBar.x
mut held common/MenuFeel.h '#define MSBD_FEEL_FB01_SHIPPED 1' '#define MSBD_FEEL_FB01_SHIPPED 0'
mut applefades $M '    if (MSBDMenuOpenFade() > 0.0) {   // (a menu is there at once' '    if (1) {   // (a menu is there at once'
mut presfixed $M '        [UIView animateWithDuration:MSBDMenuOpenFade() animations:^{ panel.alpha = 1.0; }];' '        [UIView animateWithDuration:0.10 animations:^{ panel.alpha = 1.0; }];'
mut hovernostatus $M 'kAudioButtonKey, kSSHButtonKey, kVPNButtonKey,
                               kWiFiButtonKey, kAirPodsButtonKey, kBattButtonKey, DM_AM_BUTTONS };' 'kAudioButtonKey, DM_AM_BUTTONS };'
mut hovercc $M 'kWiFiButtonKey, kAirPodsButtonKey, kBattButtonKey, DM_AM_BUTTONS };' 'kWiFiButtonKey, kAirPodsButtonKey, kBattButtonKey, kCCButtonKey, DM_AM_BUTTONS };'
mut hoveroldopen $M '            DMOpenBarTitle(b);' '            DMOpenMenuForButton(b);'
mut barwifi $M '    else if (b == objc_getAssociatedObject(fg, kWiFiButtonKey)) DMOpenWiFiMenu(b);
    else if (b == objc_getAssociatedObject(fg, kBattButtonKey)) DMOpenBatteryMenu(b);
    else if (b == objc_getAssociatedObject(fg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
    else DMOpenMenuForButton(b);
}
MSBD_MENU_BAR_SHARED void DMAttachMenuHover(' '    else if (b == objc_getAssociatedObject(fg, kBattButtonKey)) DMOpenBatteryMenu(b);
    else if (b == objc_getAssociatedObject(fg, kAirPodsButtonKey)) DMOpenAirPodsMenu(b);
    else DMOpenMenuForButton(b);
}
MSBD_MENU_BAR_SHARED void DMAttachMenuHover('
mut firealways $M '    gDMRowFiring = event ? self : nil;' '    gDMRowFiring = self;'
mut firestays $M '    self.handler();
    gDMRowFiring = nil;' '    self.handler();'
mut refreshown $M 'BOOL lit = MSBDRowLit(self.enabled, self.hovering, self.highlighted, _msbdBlink);' 'BOOL lit = self.enabled && (self.hovering || self.highlighted);'
mut ccblinks $M '    if (gDMRowsHost != kDMRowsHostMenu) return DMCCTCloseThen(action);
    return ^{
        DMRow *row' '    return ^{
        DMRow *row'
mut noblink $M '{ DMRowBlinkThenClose(row, action); return; }' '{ }'
mut nrm $M 'gOverlay != nil && [row isDescendantOfView:gOverlay], MSBReduceMotion()))' 'gOverlay != nil && [row isDescendantOfView:gOverlay], 0))'
mut touchable $M ' == (IMP)DMMenuWindowHitTest) o.userInteractionEnabled = NO;' ' == (IMP)DMMenuWindowHitTest) ;'
mut onlyon $M '    [row msbd_setBlink:kMSBDRowLookOff];
    dispatch_after' '    [row msbd_setBlink:kMSBDRowLookOn];
    dispatch_after'
mut closeother $M '            if (gOverlay == o) DMCloseOverlay();' '            DMCloseOverlay();'
mut actionearly $M '            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), action);
        });' '            action();
        });'
mut implline $M '@implementation DMRow
- (instancetype)initWithTitle' '@implementation DMRow // rows
- (instancetype)initWithTitle'
hmut() {
  rm -rf "$W/h"; mkdir -p "$W/h/common" "$W/h/tools"; cp test-menufeel.c "$W/h/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4]))' $H "$2" "$W/h/common/MenuFeel.h" "$3" || { echo "FAIL  rule mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$W/h/t" "$W/h/tools/test-menufeel.c" 2>/dev/null || { echo "FAIL  rule mutant $1 does not build"; fails=1; return; }
  if "$W/h/t" >/dev/null; then echo "FAIL  rule mutant $1 passed"; fails=1; else echo "PASS  rule mutant $1 is caught"; fi
}
hmut stillfades 'return MSBD_FEEL_FB01_SHIPPED ? 0.0 : 0.10;' 'return 0.10;'
hmut rmblinks 'return MSBD_FEEL_FB01_SHIPPED && firedRow && barMenu && inOpenMenu && !reduceMotion;' 'return MSBD_FEEL_FB01_SHIPPED && firedRow && barMenu && inOpenMenu;'
hmut ccblinkrule 'return MSBD_FEEL_FB01_SHIPPED && firedRow && barMenu && inOpenMenu && !reduceMotion;' 'return MSBD_FEEL_FB01_SHIPPED && firedRow && inOpenMenu && !reduceMotion;'
hmut keyblinks 'return MSBD_FEEL_FB01_SHIPPED && firedRow && barMenu && inOpenMenu && !reduceMotion;' 'return MSBD_FEEL_FB01_SHIPPED && barMenu && inOpenMenu && !reduceMotion;'
hmut longoff '#define kMSBDMenuBlinkOff 0.06' '#define kMSBDMenuBlinkOff 0.12'
hmut onfirst '    return t < kMSBDMenuBlinkOff ? kMSBDRowLookOff : kMSBDRowLookOn;' '    return t < kMSBDMenuBlinkOff ? kMSBDRowLookOn : kMSBDRowLookOff;'
hmut nanlit '    if (!(t >= 0.0)) return kMSBDRowLookOff;' '    if (t < 0.0) return kMSBDRowLookOff;'
hmut offignored '    if (blink == kMSBDRowLookOff) return 0;' ''
hmut disabledlit '    if (!enabled) return 0;' ''
hmut ownnotzero 'enum { kMSBDRowLookOwn = 0, kMSBDRowLookOff = 1, kMSBDRowLookOn = 2 };' 'enum { kMSBDRowLookOff = 0, kMSBDRowLookOwn = 1, kMSBDRowLookOn = 2 };'
[ $fails = 0 ] && echo "test-menufeel: all checks pass" || { echo "test-menufeel: FAILED"; exit 1; }
