#!/bin/bash
# Mac test of the title bar's double tap (1.8.3 item 8; statusbar/TitleBarRule.h, test-titlebar.c), then the sites: one recogniser of ours on every
# engine's title bar and our own windows' (MilkyWay4's and Zetsu's own double taps there switched off), never on a traffic light, Aerial's stage
# only in its title strip; Fill's way back through Return to Previous Size's record, Zoom's through its own; the Settings row.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"; cp "$W/m08view.x" "$W/m02/MSBDStageManager.x"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
mkdir -p "$W/m07"; { cat $W/m02/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
awk '/^\/\/ ==== SECTION: TitleBarTap\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: TitleBarTap\.h ====$/{exit} f{print}' "$W/m07view.x" > "$W/TitleBarTap.h"   # (Wave 2 M07: TitleBarTap.h is folded into MSBDWindowCore.x)
clang -O2 -Wall -Wno-unused-function -framework CoreGraphics -o "$W/ttb" test-titlebar.c
"$W/ttb"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
awk '/^\/\/ ==== SECTION: WindowKeys\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: WindowKeys\.h ====$/{exit} f{print}' ../statusbar/MSBDInputRouter.x > "$W/WindowKeys.h"
awk '/^\/\/ ==== SECTION: WindowAPI\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: WindowAPI\.h ====$/{exit} f{print}' ../statusbar/MSBDInputRouter.x > "$W/WindowAPI.h"
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb "$W/m02" "$W/sb-m08/StatusBar.x"
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' "$W/sb-m08/StatusBar.x"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' "$W/sb-m08/StatusBar.x"; } > "$W/StatusBar-m09.x"
B="$W/TitleBarTap.h"; mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; S="$W/sb0/StatusBar.x"; N=../statusbar/MSBDNativeWindowFinder.m; K="$W/WindowKeys.h"; PL=../statusbar/macstatusbarprefs/Resources/Windows.plist
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' $2 > "$W/fn"; }
has() { grep -qF -- "$1" "$W/fn"; }   # (a line, as written, in the function fn read last)
before() { awk -v a="$1" -v b="$2" 'index($0, a) && !x {x=NR} index($0, b) && !y {y=NR} END{exit !(x && y && x < y)}' "$W/fn"; }   # (line $1 before line $2 there)
awk '/^\/\/ ==== SECTION: SMResizeAnchor\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: SMResizeAnchor\.h ====$/{exit} f' "$W/m08view.x" > "$W/SMResizeAnchor.h"
A="$W/WindowAPI.h"; R="$W/SMResizeAnchor.h"
check "a recogniser of ours on each title bar: our windows (their zoom-only double tap gone), Stage Manager's (ours), Aerial 5.x and 3.0's stage, MilkyWay4's bar, Zetsu's top bar" \
  "grep -q 'DMTitleTapAttach(_titleBar, kDMTitleNative);' $N && ! grep -q 'initWithTarget:self action:@selector(zoom)' $N && grep -q 'DMTitleTapAttach(self, kDMTitleSM);' $S \
   && [ \$(grep -c 'DMTitleTapAttach(stage, kDMTitleAerial);' $S) = 2 ] && grep -q 'DMTitleTapAttach(bar, kDMTitleMilkyWay);' $S && grep -q 'DMTitleTapAttach(menu, kDMTitleZetsu);' $S \
   && grep -q '^// ==== SECTION: TitleBarTap.h ====$' $W/m07view.x"
check "  ... two taps, waiting for nothing and letting every other recogniser go on (the window's drag, a tap that brings it forward); never a touch on a light or a button; Aerial's stage in its title strip only" \
  "fn 'static void DMTitleTapAttach(UIView *bar, int kind) {' $B && grep -q 't.numberOfTapsRequired = 2;' \$W/fn && grep -q 't.cancelsTouchesInView = NO; t.delaysTouchesBegan = NO; t.delaysTouchesEnded = NO;' \$W/fn \
   && grep -q 'shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer \*)other { return YES; }' $B \
   && grep -q 'if (\[v isKindOfClass:\[UIControl class\]\]) return NO;' $B && grep -q 'return gAerialFlavor == 5 ? DMA5DragAllowedAt(stage, p) : (p.y >= -12.0 && p.y < kStageBarHeight);' $B"
check "  ... MilkyWay4's and Zetsu's own double taps on their bars switched off only while ours acts there (a choice made, not Do Nothing), and back on at Do Nothing and never set: the engine's own as in 1.8.2.2 at the default (review 1.8.3 P3-2); the setting's change looks at every bar again" \
  "fn 'static void DMTitleTapAttach(UIView *bar, int kind) {' $B && grep -q 'BOOL ours = MSBDTitleActionFor(gTitleDoubleTap, kind == kDMTitleNative) != kMSBDTitleNothing;' \$W/fn \
   && grep -q 'if (ours && g.enabled) {' \$W/fn && grep -q 'g.enabled = NO; objc_setAssociatedObject(g, &kTitleTapOffKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);' \$W/fn \
   && grep -q '} else if (!ours && offByUs) {' \$W/fn && grep -q 'g.enabled = YES; objc_setAssociatedObject(g, &kTitleTapOffKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);' \$W/fn \
   && grep -q 'if (titleChanged) DMTitleTapSettingChanged();' $S && fn 'static void DMTitleTapSettingChanged(void) {' $B && grep -q 'DMTitleTapAttach(bar, \[objc_getAssociatedObject(g, &kTitleTapKindKey) intValue\]); break;' \$W/fn"
check "Fill and Zoom go back with the frame the window had just before -- taken at every fill from a frame that is not Fill, a Fit to Window tile or a half too (1.8.3 regression F2: Fill used Return to Previous Size's record, which a tiled window never takes) -- on Stage Manager, the engines and our own windows; Fill still takes Return to Previous Size's record as the Window menu's Fill; every engine moves its window as the Window menu does" \
  "grep -q 'static BOOL DMWinPrevWanted(void) { return gWindowKeysOn || MSBDTileOn(); }' $K && ! grep -q 'MSBDTitleWantsRecords' $K \
   && fn 'static void DMTitleTapEngineWindow(NSString *bundleID, NSString *why) {' $B && has 'NSValue *rec = DMTitleRecordHeldView(v, v.frame, bundleID);' && ! grep -q 'kWinPrevKey' \$W/fn \
   && has 'DMTitleRecordEngineTo(v, to);' && has 'if (step != kMSBDTitleBack && !zoom) DMWinPrevNoteView(v, DMWinTiledEngine(v.frame), v.frame);' \
   && has 'DMAerialMoveStage(v, to, nil);' && has 'DMFitGroupForget(bundleID);' \
   && fn 'static void DMTitleTapSMWindow(NSString *key, NSString *why) {' $B && has 'NSValue *rec = DMTitleRecordHeldSM(key, now.CGRectValue);' && ! grep -q 'gSMWinPrev\[key\]' \$W/fn \
   && has 'DMTitleRecordSMTo(key, stage, DMSMLayoutFrameIn(@\"fill\", u, scr));' && has 'DMTitleRecordSMTo(key, stage, rec.CGRectValue);' \
   && before 'if (zoom) {' 'DMWinPrevNoteSM(key, stage);   // (Fill:' && has 'BOOL ok = DMSMApplyLayoutsIn(@{key: @\"fill\"}, stage);' \
   && fn 'static void DMTitleTapNative(DMNativeWindow *w, NSString *why) {' $B && has 'if (action == kMSBDTitleZoom && gTitleDoubleTap == kMSBDTitleNeverSet) { [w zoom]; return; }' && has 'NSValue *rec = DMTitleRecordHeldView(w, w.frame, w.title ?: @\"our window\");' \
   && has 'DMTitleRecordNativeTo(w, f);' && has 'DMNativeLayout(w, @\"fill\");' \
   && fn 'static void DMWindowKeysApply(void) {' $K && has 'if (!MSBDTitleKeepsFrames(gTitleDoubleTap)) gSMWinZoom = nil;'"
check "  ... Minimize as each engine minimizes a window; nothing while SpringBoard is busy or in Guided Access" \
  "grep -q 'if (DMActiveEngine() == DMEngineMilkyWay) DMMinimizeWindow(v); else DMMinimizeStage(v);' $B && grep -q 'BOOL ok = DMSMWindowAction(key, @\"removeFromSet\");' $B \
   && fn '- (void)doubleTap:(UITapGestureRecognizer *)g {' $B && grep -q 'DMGARefuses(@\"window title bar\")' \$W/fn && grep -q 'if (act) DMTitleTapWhenFree(act, 0);' \$W/fn \
   && fn 'static void DMTitleTapWhenFree(void (^act)(NSString *), int tries) {' $B && grep -q 'NSString \*busy = DMWindowAPIBusyWhyPassing(&passing);' \$W/fn && grep -q 'switch (MSBDTitleTapWhen(busy != nil, passing, tries)) {' \$W/fn \
   && grep -q 'DMTitleTapWhenFree(act, tries + 1);' \$W/fn"
check "  ... a double tap during a transition (its own first tap's activation) waits for it and then acts, on the window tapped" \
  "fn '- (void)doubleTap:(UITapGestureRecognizer *)g {' $B && grep -q 'act = ^(NSString \*why) { DMTitleTapSMWindow(key, why); };' \$W/fn && [ \$(grep -c 'act = ^(NSString \*why) { DMTitleTapEngineWindow(b, why); };' \$W/fn) = 3 ] \
   && grep -q 'if (w) DMTitleTapNative(w, why);' \$W/fn"
check "Stage Manager's Fill / Zoom records (the frame from before and the Fill it was kept with, by window): pruned of closed windows at each take, as Return to Previous Size's, dropped when the setting is neither Fill nor Zoom; a bar that knows only its app names the app's newest window (review 1.8.3 P2-5)" \
  "fn 'static void DMTitleTapSMWindow(NSString *key, NSString *why) {' $B && has 'key = DMSMWindowKeyOf(key);' \
   && fn 'static void DMTitleRecordSMAt(NSString *key, id stage, CGRect to, CGRect fill) {' $K && has 'key = DMSMWindowKeyOf(key);' && has 'DMSMRecordsPrune(gSMWinZoom);' && has 'gSMWinZoom[key] = DMTitleRecordPair(now.CGRectValue, fill, DMSMKeySetHas(gSMBehindDock, key));' \
   && grep -qF 'static void DMTitleRecordSMTo(NSString *key, id stage, CGRect to) { DMTitleRecordSMAt(key, stage, to, CGRectNull); }' $K \
   && fn 'static void DMWindowKeysApply(void) {' $K && has 'if (!MSBDTitleKeepsFrames(gTitleDoubleTap)) gSMWinZoom = nil;'"
check "the setting read with the others; never set (KT, review 1.8.3 P2-3): an app's window does nothing on every engine, our own windows zoom as before 1.8.3" \
  "grep -q 'int title = MSBDTitleActionFromStored(tr && CFGetTypeID(tr) == CFStringGetTypeID() ? \[(__bridge NSString \*)tr UTF8String\] : NULL);' $S && grep -q 'static int gTitleDoubleTap = kMSBDTitleNeverSet;' $S \
   && fn 'static void DMTitleTapNative(DMNativeWindow *w, NSString *why) {' $B && grep -q 'int action = MSBDTitleActionFor(gTitleDoubleTap, true);' \$W/fn \
   && fn 'static void DMTitleTapSMWindow(NSString *key, NSString *why) {' $B && grep -q 'int action = MSBDTitleActionFor(gTitleDoubleTap, false);' \$W/fn \
   && fn 'static void DMTitleTapEngineWindow(NSString *bundleID, NSString *why) {' $B && grep -q 'int action = MSBDTitleActionFor(gTitleDoubleTap, false);' \$W/fn \
   && fn '- (void)doubleTap:(UITapGestureRecognizer *)g {' $B && awk '/MSBDTitleActionFor\\(gTitleDoubleTap, kind == kDMTitleNative\\) == kMSBDTitleNothing\\) return;/{a=NR} /DMGARefuses/{b=NR} /DMTitleTapWhenFree\\(act, 0\\);/{c=NR} END{exit !(a && b && c && a < b && b < c)}' \$W/fn"
check "audit 1.8.3 L9: never set, a double tap on our own window's title bar goes to its own Zoom at once (as in 1.8.2.2), before Guided Access and SpringBoard's busy state are asked" \
  "fn '- (void)doubleTap:(UITapGestureRecognizer *)g {' $B && awk '/if \\(kind == kDMTitleNative && gTitleDoubleTap == kMSBDTitleNeverSet\\) \\{/{x=NR} /if \\(v\\) DMTitleTapNative\\(\\(DMNativeWindow \\*\\)v, @\"double tap on the title bar \\(never set: Zoom\\)\"\\);/{y=NR} /DMGARefuses/{b=NR} END{exit !(x && y > x && b > y)}' \$W/fn"
check "the Settings row: Windows & Multitasking under Window Size (and App Window Sizes, 1.8.8, right under it), Apple's four choices, nothing ticked while never set (audit 1.8.3 L1: never set, app windows do nothing and our own windows Zoom, so Do Nothing ticked was not true), posted to SpringBoard" \
  "plutil -convert json -o - $PL | python3 -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; k=[x.get(\"key\") for x in it]; r=[x for x in it if x.get(\"key\")==\"titleBarDoubleTap\"]; sys.exit(0 if len(r)==1 and k.index(\"titleBarDoubleTap\")==k.index(\"windowSize\")+2 and it[k.index(\"windowSize\")+1].get(\"id\")==\"APP_WINDOW_SIZES\" and r[0][\"validValues\"]==[\"fill\",\"zoom\",\"minimize\",\"none\"] and r[0][\"validTitles\"]==[\"Fill\",\"Zoom\",\"Minimize\",\"Do Nothing\"] and \"default\" not in r[0] and r[0][\"PostNotification\"]==\"com.besiktasliseba.macstatusbar/prefsChanged\" and r[0][\"label\"]==\"Double-Tap a Title Bar to\" else 1)'"
# (1.9.5.3.1) never set, the row stood empty: it says "Not Set" now. The word is the row's alone: a value of its own that is none of the picker's four (none is ticked, the check above)
# and that nothing stores; it is there before the engine rows are gone through, so the row that stays without an engine has it too.
MC=../statusbar/macstatusbarprefs/MSBRootListController.m
rowword() {   # $1 the page's code, $2 dir: the page's own line for a stored value, run
  mkdir -p "$2" && { printf '#import <Foundation/Foundation.h>\n@interface Row : NSObject @end @implementation Row - (id)propertyForKey:(NSString *)k { return @"titleBarDoubleTap"; } @end\nstatic id Read(id value) { Row *specifier = [Row new]; (void)specifier;\n'
    grep -F 'isEqual:@"titleBarDoubleTap"] && ![@[' "$1"
    printf '    return value; }\nint main(void) { @autoreleasepool { for (NSString *v in @[@"fill", @"zoom", @"minimize", @"none"]) if (![Read(v) isEqual:v]) return 1; return ![Read(nil) isEqual:@"notset"] || ![Read(@1) isEqual:@"notset"] || ![Read(@"other") isEqual:@"notset"]; } }\n'
  } > "$2/r.m" && clang -fobjc-arc -Wall -framework Foundation -o "$2/r" "$2/r.m" || return 9; "$2/r"
}
check "  ... never set, the row says \"Not Set\": a value of the row's own, the four choices as they are" 'rowword "$MC" "$W/rw" && [ $(grep -cF "sd[@\"notset\"] = TX(@\"Not Set\"); td[@\"notset\"] = TX(@\"Not Set\");" "$MC") = 1 ] && [ $(grep -c "\"notset\"" "$MC") = 2 ]'
check "  ... set before the engine's rows are gone through; \"Not Set\" is no choice of the page" \
  "awk '/sd\\[@\"notset\"\\] = /{a=NR} /if \\(windowsGroup\\) \\[sp setProperty:TX\\(@\"Finder and TextEdit windows still use this setting/{b=NR} END{exit !(a && b && a < b)}' $MC && ! grep -q 'Not Set' $PL"
check "  ... and its page says what happens until then" "grep -qF 'Until a choice is made, Finder and TextEdit windows zoom and app windows do nothing.</string>' $PL"
sed '/isEqual:@"titleBarDoubleTap"\] \&\& !\[@\[/d' "$MC" > "$W/rw-old.m"; check "  ... made to fail: the row empty, as up to 1.9.5.3" '! cmp -s "$MC" "$W/rw-old.m" && { rowword "$W/rw-old.m" "$W/rw1"; [ $? = 1 ]; }'
check "P4-1: the Window menu's layouts keep the title bar's frame from before in step on every engine, before each moves its window -- Stage Manager, Zetsu, Aerial, MilkyWay4 --; the window keys' and the window API's layouts are the same calls (DMLayoutFrontWindow), our own windows' through DMNativeLayout (review 1.8.3 P4-1: only the title bar's double tap wrote or cleared it)" \
  "fn 'static void DMWindowLayout(NSString *name) {' $S && before 'DMTitleRecordSMTo(smKey, DMSMStageOf(smKey), w);' 'BOOL ok = DMSMSetWindowGeometry(smKey,' \
   && before 'DMTitleRecordEngineTo(zw, target);' 'DMZetsuMove(zw, target, YES,' && before 'DMTitleRecordEngineTo(stage, target);' 'DMAerialMoveStage(stage, target,' \
   && before 'DMTitleRecordEngineTo(window, target);' 'window.frame = target;' \
   && fn 'static void DMLayoutFrontWindow(NSString *name, NSString *why) {' $A && has 'if (nw) { DMNativeLayout(nw, name); return; }' && has 'DMWindowLayout(name);' \
   && fn 'static void DMNativeLayout(DMNativeWindow *w, NSString *name) {' $A && before 'DMTitleRecordNativeTo(w, f);' 'w.frame = f;' \
   && grep -qF 'DMLayoutFrontWindow(@(layout), @\"the window API\");' $A"
check "  ... the window keys' Center and Return to Previous Size (our windows, Stage Manager, the engines) and their arrangements (each window, Stage Manager's in one plan)" \
  "fn 'static void DMCenterFrontWindow(NSString *why) {' $K && before 'DMTitleRecordNativeTo(nw, f);' 'nw.frame = f;' \
   && before 'DMTitleRecordSMTo(key, stage, f);' 'DMSMApplyPlacesIn(@{key: [NSValue valueWithCGRect:f]}, stage);' && before 'DMTitleRecordEngineTo(v, f);' 'DMAerialMoveStage(v, f, nil);' \
   && fn 'static void DMWindowBackFromTile(NSString *why) {' $K && before 'DMTitleRecordNativeTo(nw, f);' 'nw.frame = f;' \
   && before 'DMTitleRecordSMTo(key, stage, f);' 'DMSMApplyPlacesIn(@{key: [NSValue valueWithCGRect:f]}, stage);' && before 'DMTitleRecordEngineTo(v, f);' 'DMAerialMoveStage(v, f, nil);' \
   && fn 'static void DMArrangeWindows(const char *const *slots, int count, NSString *why) {' $K && before 'DMTitleRecordSMPlan(plan, stage);' 'BOOL ok = DMSMApplyLayoutsIn(plan, stage);' \
   && before 'DMTitleRecordEngineTo(s, f);' 'DMAerialMoveStage(s, f, nil);'"
check "  ... the Window menu's Swap rows (two windows, a half and two quarters), on Stage Manager and the engines" \
  "fn 'static void DMSwapWindows(BOOL horizontal) {' $S && has 'if (DMSMSwapPlan(horizontal, plan)) { DMTitleRecordSMPlan(plan, DMSMWorkingStage()); DMSMApplyLayouts(plan); }' \
   && before 'DMTitleRecordEngineTo(stages[i], DMLayoutFrame(slots[i]));' 'DMAerialMoveStage(stages[i], DMLayoutFrame(slots[i]), nil);' \
   && fn 'static void DMApplyHalfQuarterSwap(UIView *half, NSString *halfSlot, UIView *quarter, NSString *quarterSlot) {' $S \
   && before 'DMTitleRecordEngineTo(half, DMLayoutFrame(quarterSlot)); DMTitleRecordEngineTo(quarter, DMLayoutFrame(halfSlot));' 'DMAerialMoveStage(half, DMLayoutFrame(quarterSlot), nil);' \
   && grep -qF 'NSDictionary *plan = @{hb: qs[i], qb[i]: hs}; DMTitleRecordSMPlan(plan, DMSMWorkingStage()); DMSMApplyLayouts(plan);' $S"
check "  ... Fit to Window's placements: the engines' (its tiles, the side picked, No Fit, the spread, back from full screen) and Stage Manager's (every plan it applies, one window at Fill, No Fit, the spread)" \
  "fn 'static void DMApplyGroupSlots(UIView *fresh) {' $S && before 'DMTitleRecordEngineTo(s, f);' 'DMAerialMoveStage(s, f, nil);' \
   && fn 'static void DMApplySideChoice(' $S && has 'DMTitleRecordEngineTo(stage, c); DMAerialMoveStage(stage, c, nil);' \
   && fn 'static void DMSpreadFitGroup(void) {' $S && has 'DMTitleRecordEngineTo(stages[i], f); DMAerialMoveStage(stages[i], f, nil);' \
   && fn 'static void DMFitRejoinAfterFullScreen(NSString *bundleID) {' $S && [ \$(grep -c 'DMTitleRecordEngineTo(st, f);' \$W/fn) = 2 ] && [ \$(grep -c 'DMAerialMoveStage(st, f, nil)' \$W/fn) = 2 ] \
   && fn 'static void DMSMFitTick(BOOL force) {' $S && [ \$(grep -cE 'DMSMApply(Layouts|Places)In\(' \$W/fn) = \$(grep -c 'DMTitleRecordSMPlan(' \$W/fn) ] \
   && before 'DMTitleRecordSMPlan(@{ one: @\"fill\" }, DMSMFrontStage());' 'DMSMApplyLayoutsIn(@{ one: @\"fill\" }, DMSMFrontStage());' \
   && fn 'static void DMSMPlacesInClose(id ctx) {' $S && before 'DMTitleRecordSMPlan(placed, stage);' 'gSMFitSlots = [plan mutableCopy];' \
   && fn 'static void DMSMFitAskThen(NSString *bundle, NSString *leftB, NSString *rightB, void (^open)(void)) {' $S && has 'DMTitleRecordSMPlan(@{newB: DMSMNoFitPlace(st)}, st); DMSMApplyPlacesIn(@{newB: DMSMNoFitPlace(st)}, st);' \
   && fn 'static void DMSMSpreadFit(int tries) {' $S && before 'DMTitleRecordSMPlan(plan, stage);' 'BOOL ok = DMSMApplyPlacesIn(plan, stage);'"
check "  ... and a move or a resize by hand drops it (a frame from before is never older than the window's last move by hand): every engine's move (DMSnapMoveEnded, first), Zetsu's corner, MilkyWay4's handle, Aerial 5.x's corner, Aerial 3.0's drag and resize, Stage Manager's title bar drag and 16's resize, our own windows' move and resize" \
  "fn 'static void DMSnapMoveEnded(UIView *st) {' $S && sed -n 2p \$W/fn | grep -qF 'DMTitleRecordMovedView(st);' \
   && grep -A3 -F 'DMTitleRecordHandEnded(w, g.state);   // (a resize by hand' $S | grep -qF 'CGRect to = DMSnapEngineWindow(w, f, (self.left' \
   && grep -A1 -F 'DMTitleRecordHandEnded(win, g.state);   // (a resize by hand' $S | grep -qF \"the handle's two sides\" \
   && grep -A1 -F 'DMTitleRecordHandEnded(stage, s);   // (a resize by hand' $S | grep -qF 'if (s == UIGestureRecognizerStateEnded && !DMSnapOff()) {' \
   && fn 'static void DMAerialGestureAfter(UIView *stage, UIGestureRecognizer *g, BOOL wasPan) {' $S && has 'DMTitleRecordHandEnded(stage, s);' \
   && grep -A1 -F 'gSMDragUntil = CACurrentMediaTime() + 1.0;' $S | grep -qF 'DMTitleRecordMovedSM(w);' \
   && fn 'static void DMSMRADropTitleRecord(unsigned long long edge, CGRect start) {' $R && has 'if (MSBDSnapHeldSidesMatch(c, start, how)) DMTitleRecordMovedSM(k);' \
   && [ \$(grep -c 'self.restoreFrame = CGRectNull; self.layoutName = nil; DMTitleRecordMovedView(self);' $N) = 2 ]"
check "  ... at a double tap the frame from before counts only while the window is still at the Fill it was kept with (else dropped: the engine's own maximize, a turn); the title bar's own placements go through the same rule, and nothing else writes the records" \
  "[ \$(grep -c 'DMTitleRecordHeld' $B) = 3 ] && ! grep -q 'objc_setAssociatedObject([a-z]*, &kWinZoomKey' $B && ! grep -qE 'gSMWinZoom\[[a-zA-Z]+\] = ' $B \
   && [ \$(grep -c 'gSMWinZoom\[key\] = ' $K) = 1 ] && [ \$(grep -c 'objc_setAssociatedObject([a-z]*, &kWinZoomKey' $K) = 3 ] \
   && fn 'static NSValue *DMTitleRecordHeldView(UIView *v, CGRect now, NSString *who) {' $K && has 'if (MSBDTitleRecordHolds(rec != nil, rec && MSBDWinNear(now, rec[1].CGRectValue))) return rec[0];' \
   && fn 'static NSValue *DMTitleRecordHeldSM(NSString *key, CGRect now) {' $K && has 'if (MSBDTitleRecordHolds(rec != nil, rec && MSBDWinNear(now, rec[1].CGRectValue))) return rec[0];' \
   && fn 'static void DMTitleRecordView(UIView *v, CGRect now, CGRect to, CGRect fill, BOOL behindDock) {' $K && has 'MSBDTitleRecordOnPlaceAt(MSBDTitleKeepsFrames(gTitleDoubleTap), MSBDWinNear(to, fill), MSBDWinNear(now, fill), stays);'"
check "1.8.3 L1: our own windows' Zoom (the green light, a title bar's Zoom) keeps the frame from before in step too, before it moves the window, both ways" \
  "fn '- (void)zoom {' $N && before 'DMTitleRecordNativeTo(self, d);' 'self.frame = d;' && before 'DMTitleRecordNativeTo(self, r);' 'self.frame = r;' \
   && grep -qF 'static void DMTitleRecordNativeTo(DMNativeWindow *w, CGRect to);' $N"
check "1.8.3 L2: a resize by hand drops the frame from before however it ends: Stage Manager 16's with Snapping off (before its return), where any Stage Manager resize begins (17 and 18's own too, under 16 pt as well)" \
  "fn 'static CGPoint DMSMRASnapEnd(unsigned long long edge, CGRect start, CGPoint at) {' $R && before 'DMSMRADropTitleRecord(edge, start);' 'if (DMSnapOff()) return at;' \
   && fn 'static id DMSMRAGesture(id self, SEL _cmd, id event) {' $R && before 'id r = o_SMRAGesture(self, _cmd, event);' 'if (read && phase == 1 && DMTitleRecordSMAny()) {' \
   && has 'DMSMRARead(self, gSMRAStartIv, &st, sizeof st) && DMSMRectSane(st)) DMSMRADropTitleRecord(e, st);'"
check "  ... and a move or a resize by hand that is cut short (cancelled) drops it too: Zetsu's and MilkyWay4's pans (move, corner, handle), Aerial's" \
  "fn 'static void DMTitleRecordHandEnded(UIView *v, UIGestureRecognizerState s) {' $S && has 'if (s == UIGestureRecognizerStateEnded || s == UIGestureRecognizerStateCancelled) { DMTitleRecordMovedView(v);' \
   && grep -qF 'else DMTitleRecordHandEnded(w, g.state);   // (a move by hand cut short' $S && grep -qF 'else DMTitleRecordHandEnded(win, g.state);   // (a move by hand cut short' $S \
   && [ \$(grep -c 'DMTitleRecordHandEnded(stage, g.state);   // (a move by hand cut short' $S) = 2 ] && [ \$(grep -c 'DMTitleRecordHandEnded(' $S) = 9 ] \
   && ! grep -q 'if (g.state == UIGestureRecognizerStateEnded) DMTitleRecordMovedView(' $S && ! grep -q 'if (s == UIGestureRecognizerStateEnded) DMTitleRecordMovedView(' $S"
check "P4-2: TitleBarTap.h's header says Fill and Zoom go back with their own frame from before (not Return to Previous Size's record)" \
  "! grep -qF \"Fill's way back is Return to\" $B && grep -qF 'Fill and Zoom go back with their own frame' $B"
check "1.8.4.1 item 1: Zoom keeps the window's shape on every window -- our own (their minSize; never set, their own zoom as before), Stage Manager's (its stage area's Fill, its smallest window), Aerial's, Zetsu's and MilkyWay4's (the engines' smallest window, Aerial 5.x's window inside its stage) --, its record kept with the zoomed frame; Fill stays Fill" \
  "fn 'static void DMTitleTapNative(DMNativeWindow *w, NSString *why) {' $B && has 'CGRect target = zoom ? MSBDTitleZoomFrame(w.frame, fill, w.minSize) : fill;' && has 'DMTitleRecordView(w, w.frame, target, target, NO);' \
   && has 'w.frame = target;' && before 'if (zoom) {' 'DMNativeLayout(w, @\"fill\");' \
   && fn 'static void DMTitleTapSMWindow(NSString *key, NSString *why) {' $B && has 'CGSize least = CGSizeMake(MAX(DMSMMinWindowWidth(scr), kMSBDWindowMinWidth), kMSBDWindowMinAppHeight + kSMBarH);' \
   && has 'CGRect target = zoom ? MSBDTitleZoomFrame(now.CGRectValue, DMSMLayoutFrameIn(@\"fill\", u, scr), least) : DMSMLayoutFrameIn(@\"fill\", u, scr);' \
   && has 'DMTitleRecordSMAt(key, stage, target, target);' && has 'BOOL ok = DMSMApplyPlacesIn(@{key: [NSValue valueWithCGRect:target]}, stage);' \
   && fn 'static void DMTitleTapEngineWindow(NSString *bundleID, NSString *why) {' $B \
   && has 'CGRect target = zoom ? DMA5StageFromWindow(MSBDTitleZoomFrame(DMA5WindowFromStage(v.frame), DMLayoutFrameWindow(@\"fill\"), MSBDWindowMinSize())) : fill;' \
   && has 'if (step == kMSBDTitleToZoom) { DMTitleRecordView(v, v.frame, to, to, DMBehindDockHas(bundleID)); DMBehindDockPlacedByUs(v, @\"zoomed by its title bar\"); }' && has 'CGRect to = step == kMSBDTitleBack ? rec.CGRectValue : target;' \
   && [ \$(grep -c 'int step = MSBDTitleStep(action, atTarget, rec != nil);' $B) = 3 ] && [ \$(grep -c 'BOOL atTarget = MSBDWinNear(' $B) = 3 ] && ! grep -q 'atFill' $B"
check "  ... a placement of ours to the frame a record was kept with, where the window is, keeps it (Center on a zoomed window), on the engines, our own windows and Stage Manager" \
  "fn 'static void DMTitleRecordView(UIView *v, CGRect now, CGRect to, CGRect fill, BOOL behindDock) {' $K && has 'BOOL stays = DMTitleRecordIs(had) && MSBDWinNear(to, had[1].CGRectValue) && MSBDWinNear(now, had[1].CGRectValue);' \
   && fn 'static void DMTitleRecordSMAt(NSString *key, id stage, CGRect to, CGRect fill) {' $K && has 'BOOL stays = now && DMTitleRecordIs(had) && MSBDWinNear(to, had[1].CGRectValue) && MSBDWinNear(now.CGRectValue, had[1].CGRectValue);' \
   && has 'MSBDTitleRecordOnPlaceAt(YES, MSBDWinNear(to, fill), MSBDWinNear(now.CGRectValue, fill), stays);'"
check "  ... the Settings row says what each does (Fill: the desktop; Zoom: as large as it fits, keeping its shape), no em dash" \
  "grep -qF 'Fill makes the window fill the desktop. Zoom makes it as large as it fits, keeping its shape. Double-tap again to go back to the size the window had before.' $PL && ! grep -q \$'\\xe2\\x80\\x94' $PL"
check "1.8.9.1: desktop / Dock / auto-hide relayouts and title-bar micro-drags that snap straight back onto Fill keep the pre-Fill / pre-Zoom record in step" \
  "grep -qF 'DMTitleRecordFollowDesktopSMLayouts(layouts, wasSMFrames, DMSMWorkingStage());' $S \
   && grep -qF 'DMTitleRecordFollowDesktopView(st, was, f);' $S && grep -qF 'DMTitleRecordFollowDesktopSM(k, was, f);' $S \
   && grep -qF 'DMTitleRecordSnapSettledView(st,' $S && grep -qF 'DMTitleRecordSnapSettledSM(w, endWin);' $S \
   && grep -qF 'DMTitleRecordFollowDesktopView(w, was, f);' $N"
exit $fails
