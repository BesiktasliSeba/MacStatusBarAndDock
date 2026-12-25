#!/bin/bash
# FEATURE: system-menus
# test-wifirecheck.sh: the menu bar after a respring onto the Lock Screen (GitHub issue #14, iPad Air 5 16.3.1, 1.8.7.5: two Wi-Fi icons after the
# unlock, one going a while later, whether unlocked at once or after a minute, and sometimes iPadOS's stock bar instead of ours). See
# test-wifirecheck.m. The real code is cut out of statusbar/StatusBar.x (WR_SB_X: another copy, e.g. the code before the fix) and run on the Mac,
# both families (15/16 UIKit's bar, 17/18 SystemStatusUI's), one row per process: the hold and its release, the ask of iOS's items, iOS's Wi-Fi
# item's answer, the copy's own layout pass (-layoutSubviews and -didMoveToWindow hooks), -dm_layoutLogo, the no-clock layout and the newlyOurs
# block of -dm_layoutLogoBody, the start-up watcher, DMEnsureLogo, the unlock (DMBarCoverLeaving, DMWatchLock with DMSkipLockAfterRespring and K-5,
# DMRelayoutUnattachedBars), the time label's arrival (DMClockBackNow on 15/16, DMAttachIfFilledNow on 17/18) and DMStatusIconsUpdated. Then site
# checks on StatusBar.x (what the model wires as SpringBoard does); then made-to-fail copies: each takes one part of the fix out and must fail.
# Rows 20-24 (1.8.7.6, the iPad 2's f03 pass): a Notification Center pull let go and a full pull, the time label back inside the bar's own constraint
# pass (DMBarDecideNextTurn cut out too) or outside it: the copy laid out with its clock in that frame, never inside the pass.
# Every row (1.8.7.8, the review of the held ask): no data update of the bar starts inside another one (StockVPNItem's hook, cut out, counts them).
# Row 28 (1.8.8.1): the AirPods Menu alone opens DMStatusIconsUpdated's gate (its button follows iPadOS's AirPods item).
# Every row with a held ask (1.8.7.9 W2): the bar places its trailing region only at its own layout (17+: SBAttach17Regions' hook, cut out), in UIKit's
# order as the review of W2 found it (the ask leaves only a constraint pass due; -layoutIfNeeded with nothing marked runs nothing; the region's items take
# their places after the copy's layout). The copy's first layout after the ask must already have the final icons start, that placement must come with
# no animation, and no frame may show our icons at the old place.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"; cp "$W/m08view.x" "$W/m02/MSBDStageManager.x"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
if [ -n "${WR_SB_X:-}" ]; then X0="$WR_SB_X"; else mkdir -p "$W/sb-m08"; msbd_m08_sb "$W/m02" "$W/sb-m08/StatusBar.x"; mkdir -p "$W/m07"; { cat "$W/sb-m08/StatusBar.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; X0="$W/sb0/StatusBar.x"; fi
# a static function's definition, whole, by its braces (the first line has its name and "{")
fndef() {
  awk -v n="$2" '
    !f && $0 ~ ("^static [^(=]*[ *]" n "\\(") && index($0, "{") { f = 1 }
    f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }
  ' "$1"
}
ln1() { awk -v h="$2" 'index($0, h) == 1 { print; exit }' "$1"; }
# a method's body (without its first and last lines) in the file, the one whose block holds `$3`; %orig; becomes `$4`
body() {
  awk -v h="$2" -v m="$3" -v r="$4" '
    index($0, h) == 1 && !done { f = 1; b = ""; next }
    f && /^[}]/ { if (index(b, m)) { printf "%s", b; done = 1 } f = 0; next }
    f { s = $0; gsub(/%orig;/, r, s); b = b s "\n" }
  ' "$1"
}
WR_NEED=(DMCall DMSBIs DMSBIsBarWindowName DMLockUp DMHideStockWiFi DMWiFiItemCanEnable DMStockWiFiInit DMStockVPNRecheck DMBarCopyPooled
         DMHoldStatusBarCopy DMHoldSafetyCheck DMReleaseStatusBarCopy DMStatusIconsUpdated DMFindForegroundView DMStartupLockScreenDressed DMEnsureLogo
         DMSkipLockAfterRespring DMBarCoverLeaving DMRelayoutUnattachedBars DMHideAppBarItemsNow DMWatchLock DMAttachIfFilledNow DMAttachIfFilled
         DMClockBackNow DMClosedUpClockBack DMClockBackLayout)

sites() {   # $1 StatusBar.x, $2 quiet: the number of site checks that fail
  local X=$1 q=$2 n=0 lib
  # every direct layout of a copy is one this test knows (6): the own pass, the watcher, DMEnsureLogo, DMSMRefreshBars, the front watch over gCopies
  # (copies already ours) and DMSMChrome; each reaches the newlyOurs block. A new one: does it hold the copy, or rely on the newlyOurs ask?
  if [ "$(/usr/bin/grep -c 'dm_layoutLogo\]' "$X")" = 6 ] && /usr/bin/grep -qF '    [self dm_layoutLogo];' "$X" &&
     awk 'index($0, "        for (UIView *fg in gCopies.allObjects) {") == 1 { p = NR } index($0, "            if ((frontChanged || ownChanged) && fg.window) [(_UIStatusBarForegroundView *)fg dm_layoutLogo];") == 1 && p == NR - 1 { ok = 1 } END { exit !ok }' "$X" &&
     /usr/bin/grep -qF 'if (fgc && [v isKindOfClass:fgc]) { [(_UIStatusBarForegroundView *)v dm_layoutLogo];' "$X" &&
     awk 'index($0, "void DMSMRefreshBars(void) {") == 1 { f = 1 } f && /^[}]/ { exit } f && index($0, "        [(_UIStatusBarForegroundView *)fg dm_layoutLogo];") == 1 { ok = 1 } END { exit !ok }' "$X"; then
    [ -n "$q" ] || echo "PASS  StatusBar.x: every direct layout of a copy is one this test knows (6: own pass, watcher, DMEnsureLogo, DMSMRefreshBars, front watch, DMSMChrome)"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: a direct layout of a copy this test does not know (or one gone)"; n=$((n + 1)); fi
  # the logo's creation always reaches the newlyOurs block (no return between), and the logo is never taken off: ours once, ours for good
  if awk 'index($0, "- (void)dm_layoutLogoBody {") == 1 { b = 1 } b && index($0, "        objc_setAssociatedObject(fg, kLogoKey, logo, OBJC_ASSOCIATION_RETAIN_NONATOMIC);") == 1 { f = 1 }
          f && /return/ { bad = 1 } f && index($0, "    BOOL newlyOurs = ![gCopies containsObject:fg];") == 1 { ok = 1; exit } END { exit !(ok && !bad) }' "$X" &&
     ! /usr/bin/grep -q 'kLogoKey, nil' "$X" $(d=$(dirname "$X"); [ "$X" != "$W/m07/StatusBar.x" ] || d=../statusbar; ls "$d"/*.h "$d"/*.m 2>/dev/null); then   # (Wave 2 M07: the concatenation's folder has no headers: statusbar's)
    [ -n "$q" ] || echo "PASS  StatusBar.x: the logo's creation reaches the newlyOurs block (no return between) and is never taken off"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: the logo can be made without the newlyOurs block, or taken off"; n=$((n + 1)); fi
  # the full layout's marks as the model sets them after the newlyOurs block
  if awk 'index($0, "- (void)dm_layoutLogoBody {") == 1 { b = 1 } b && index($0, "    BOOL newlyOurs = ![gCopies containsObject:fg];") == 1 { k = 1 }
          k && index($0, "    BOOL locked = DMBarLockedNow();") == 1 { l = 1 }
          l && index($0, "    objc_setAssociatedObject(fg, kBarLaidOutLockedKey, @(locked), OBJC_ASSOCIATION_RETAIN_NONATOMIC);") == 1 { m = 1 }
          m && index($0, "    objc_setAssociatedObject(fg, kBarLookLockedKey, @(locked), OBJC_ASSOCIATION_RETAIN_NONATOMIC);") == 1 { ok = 1; exit } b && /^[}]/ { exit } END { exit !ok }' "$X"; then
    [ -n "$q" ] || echo "PASS  StatusBar.x: the full layout records its lock state after the newlyOurs block (kBarLaidOutLockedKey, kBarLookLockedKey), as the model does"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: the full layout's lock marks are not where the model sets them"; n=$((n + 1)); fi
  # SpringBoard's calls the model makes: the time label's arrival (15/16 SBClockBack, 17+ SBAttach17), iOS's data updates (StockVPNItem), the Cover
  # Sheet's dismissal start (CoverSheetLeaving), DMWatchLock from the 0.2 s library timer started 8 s in
  lib=$(awk 'index($0, "static void DMSyncWindowsForLibraryBody(void) {") == 1 { f = 1 } f { print } f && /^[}]/ { exit }' "$X")
  if awk '/^%group SBClockBack/ { g = 1 } g && /^%end/ { exit } g && index($0, "    DMClockBackNow(((UIView *)self).superview.superview);") { ok = 1 } END { exit !ok }' "$X" &&
     ( /usr/bin/grep -qF '    if (!DMSBUseSTUI() && !DMCtorSkip("clockback")) %init(SBClockBack' "$X" || { /usr/bin/grep -qF '    if (!DMSBUseSTUI() && !DMCtorSkip("clockback")) MSBDMenuBar_SBClockBackInit();' "$X" && /usr/bin/grep -qF '%init(SBClockBack, _UIStatusBarStringView = DMSBClass("_UIStatusBarStringView"));' "$X"; } ) &&
     awk '/^%group SBAttach17$/ { g = 1 } g && /^%end/ { exit } g && index($0, "    DMAttachIfFilledNow(((UIView *)self).superview.superview, \"a label arrived\", YES);") { ok = 1 } END { exit !ok }' "$X" &&
     awk '/^%group StockVPNItem/ { g = 1 } g && /^%end/ { exit } g && index($0, "- (void)_updateWithAggregatedData:(id)data {") { a = 1 } a && index($0, "    %orig;") { b = 1 } b && index($0, "    DMStatusIconsUpdated(self);") { ok = 1; exit } END { exit !ok }' "$X" &&
     awk '/^%group CoverSheetLeaving/ { g = 1 } g && /^%end/ { exit } g && index($0, "    DMBarCoverLeaving();") { ok = 1 } END { exit !ok }' "$X" &&
     echo "$lib" | /usr/bin/grep -qF 'DM_PERF("lock", DMWatchLock());' &&
     /usr/bin/grep -qF 'NSTimer *libraryWatch = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *timer) { DMSyncWindowsForLibrary(); }];' "$X"; then
    [ -n "$q" ] || echo "PASS  StatusBar.x: SpringBoard's calls as the model makes them (the label's arrival 15/16 and 17+, data updates, the Cover Sheet leaving, DMWatchLock)"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: a call the model makes is not wired so in StatusBar.x"; n=$((n + 1)); fi
  # (1.8.7.8 review of W, F1) StockVPNItem's hook counts the bar's data updates around iOS's own (never left raised), and the held ask is not made in one
  if awk '/^%group StockVPNItem/ { g = 1 } g && /^%end/ { exit } g && index($0, "- (void)_updateWithAggregatedData:(id)data {") == 1 { a = 1 }
          a == 1 && index($0, "    gDMBarDataUpdateDepth++;") == 1 { a = 2 } a == 2 && $0 == "    @try {" { a = 3 } a == 3 && $0 == "        %orig;" { a = 4 }
          a == 4 && $0 == "    } @finally {" { a = 5 } a == 5 && $0 == "        gDMBarDataUpdateDepth--;" { a = 6 } a == 6 && $0 == "    DMStatusIconsUpdated(self);" { ok = 1; exit }
          END { exit !ok }' "$X" &&
     fndef "$X" DMBarItemsAskBeforeOurs | head -n 2 | /usr/bin/grep -qF '    if (gDMBarDataUpdateDepth > 0 || '; then
    [ -n "$q" ] || echo "PASS  StatusBar.x: StockVPNItem's hook counts the bar's data updates (gDMBarDataUpdateDepth, @finally), and DMBarItemsAskBeforeOurs asks nothing inside one"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: the bar's data updates are not counted by StockVPNItem's hook, or the held ask does not wait for them to end"; n=$((n + 1)); fi
  # the unlock reaches a copy not ours yet on every iPadOS: no OS return in DMRelayoutUnattachedBars (until 1.8.7.7: 17+ only)
  if ! fndef "$X" DMRelayoutUnattachedBars | /usr/bin/grep -q 'DMSBUseSTUI'; then
    [ -n "$q" ] || echo "PASS  StatusBar.x: DMRelayoutUnattachedBars lays out the copies not ours yet on 15/16 too (no OS return)"
  else [ -n "$q" ] || echo "FAIL  StatusBar.x: DMRelayoutUnattachedBars returns on some iPadOS: the unlock leaves a copy not ours there to DMEnsureLogo"; n=$((n + 1)); fi
  return $n
}

run() {   # $1 StatusBar.x, $2 work dir, $3 quiet: the number of failed checks (at most 97; 99: not built)
  local X=$1 d=$2 q=$3 f n s out bu
  mkdir -p "$d"
  for f in "${WR_NEED[@]}"; do [ -n "$(fndef "$X" "$f")" ] || { echo "FAIL  $X: no $f"; return 99; }; done
  bu="$(dirname "$X")/BarUnlock.h"; [ -f "$bu" ] || bu=../statusbar/BarUnlock.h
  cp "$bu" "$d/BarUnlock.h"
  { fndef "$X" DMCall; fndef "$X" DMSBIs; fndef "$X" DMSBIsBarWindowName; fndef "$X" DMLockUp
    /usr/bin/grep -E '^static (void|BOOL) DMStockVPNRecheck\(UIView \*fg\);' "$X"; } > "$d/wr-base.inc"
  { fndef "$X" DMHideStockWiFi; fndef "$X" DMWiFiItemCanEnable; fndef "$X" DMStockWiFiInit; } > "$d/wr-item.inc"
  # (the ask of iOS's items, 1.8.7.7: DMBarItemsAskAgain and its mark -- none in the code before it)
  { fndef "$X" DMBarCopyPooled; fndef "$X" DMHoldStatusBarCopy; fndef "$X" DMHoldSafetyCheck
    ln1 "$X" 'static const void *kItemsAskKey = &kItemsAskKey;'; fndef "$X" DMBarItemsAskAgain
    fndef "$X" DMReleaseStatusBarCopy; fndef "$X" DMStockVPNRecheck
    fndef "$X" DMBarHalfWithoutClock; fndef "$X" DMStatusIconsUpdated   # (the first: Split View's second half, 1.9.5.2 -- none in the code before it)
    # (1.8.7.8: the ask of a held copy's items before the layout that makes it ours -- none in the code before: a stand-in that asks nothing)
    # (its review fix: StockVPNItem's hook counts the bar's data updates, and no held ask is made inside one -- the code before: no count)
    dep=$(ln1 "$X" 'static int gDMBarDataUpdateDepth = 0;'); [ -n "$dep" ] && echo "$dep" || echo 'static int gDMBarDataUpdateDepth = 0;   /* (the code before the review fix: not counted) */'
    if [ -n "$(fndef "$X" DMBarItemsAskBeforeOurs)" ]; then ln1 "$X" 'static BOOL gDMItemsAskingHeld = NO;'; fndef "$X" DMBarItemsAskBeforeOurs
    else echo 'static BOOL DMBarItemsAskBeforeOurs(UIView *fg) { (void)fg; return NO; }   /* (the code before 1.8.7.8: none) */'; fi; } > "$d/wr-hold.inc"
  # StockVPNItem's hook of the bar's data update, as it is: %orig is iOS's part (TIOSUpdatePart)
  body "$X" '- (void)_updateWithAggregatedData:(id)data {' 'DMStatusIconsUpdated(self);' 'TIOSUpdatePart(self, data);' > "$d/wr-update.inc"
  /usr/bin/grep -qF 'TIOSUpdatePart(self, data);' "$d/wr-update.inc" || { echo "FAIL  $X: StockVPNItem's hook of the data update was not found"; return 99; }
  # (1.8.7.9 W2: the bar places its region items in its own layout -- 17+: SBAttach17Regions' hook of it, as it is; %orig is iOS's part, TRegionPart)
  body "$X" '- (void)_updateRegionItems {' 'DMAttachIfFilled(fg, "the bar placed its region items");' 'TRegionPart(self);' > "$d/wr-regions.inc"
  /usr/bin/grep -qF 'TRegionPart(self);' "$d/wr-regions.inc" || { echo "FAIL  $X: SBAttach17Regions' hook of the region items was not found"; return 99; }
  fndef "$X" DMBarLayoutAgainBeforeDraw > "$d/wr-again.inc"
  /usr/bin/grep -q 'addCommitHandler:forPhase:' "$d/wr-again.inc" || { echo "FAIL  $X: DMBarLayoutAgainBeforeDraw was not found"; return 99; }
  { fndef "$X" DMSkipLockAfterRespring; fndef "$X" DMBarCoverLeaving; fndef "$X" DMRelayoutUnattachedBars; fndef "$X" DMHideAppBarItemsNow; fndef "$X" DMWatchLock; } > "$d/wr-lock.inc"
  { fndef "$X" DMAttachIfFilledNow; fndef "$X" DMAttachIfFilled; fndef "$X" DMClockBackNow; fndef "$X" DMClosedUpClockBack; fndef "$X" DMClockBackLayout; } > "$d/wr-attach.inc"
  # (1.8.7.6: a copy's layout asked for inside its bar's own constraint pass waits for the next turn, DMBarDecideNextTurn as it is; the code before has none)
  if [ -n "$(fndef "$X" DMBarDecideNextTurn)" ]; then
    { fndef "$X" DMBarLayingOut; ln1 "$X" 'static const void *kBarDecideNextTurnKey = &kBarDecideNextTurnKey;'; fndef "$X" DMBarDecideNextTurn; } > "$d/wr-decide.inc"
    /usr/bin/grep -q 'kBarDecideNextTurnKey = ' "$d/wr-decide.inc" && /usr/bin/grep -q 'static BOOL DMBarLayingOut' "$d/wr-decide.inc" || { echo "FAIL  $X: DMBarDecideNextTurn's parts were not found"; return 99; }
  else echo 'static void DMBarDecideNextTurn(UIView *fg, NSString *what) { (void)fg; (void)what; }   /* (the code before 1.8.7.6: none) */' > "$d/wr-decide.inc"; fi
  { fndef "$X" DMFindForegroundView; fndef "$X" DMStartupLockScreenDressed
    awk 'index($0, "@interface DMStartupWatcher : NSObject") == 1 { f = 1 } f { print } index($0, "static void DMStartStartupWatcher(void) {") == 1 { s = 1 } s && /^[}]/ { exit }' "$X"
    fndef "$X" DMEnsureLogo; } > "$d/wr-watch.inc"
  # the copy's hooks: -layoutSubviews (iOS's own part, %orig, played by the model), -didMoveToWindow; -dm_layoutLogo (%new)
  body "$X" '- (void)layoutSubviews {' 'CFTimeInterval origBegan = CACurrentMediaTime();' 'TIOSPart(self);' > "$d/wr-layoutsubviews.inc"
  body "$X" '- (void)didMoveToWindow {' '[gAllBarCopies addObject:self];' '' > "$d/wr-didmove.inc"
  body "$X" '- (void)dm_layoutLogo {' '[self dm_layoutLogoBody];' '' > "$d/wr-wrapper.inc"
  # -dm_layoutLogoBody: from the leading region's lookup through the no-clock branch and the two marks the clock layout clears; the newlyOurs part
  awk 'index($0, "- (void)dm_layoutLogoBody {") == 1 { b = 1 } b && index($0, "    UIView *container = DMLeadingContainer(fg);") == 1 { f = 1 } f { print }
       f && index($0, "    objc_setAssociatedObject(fg, kBarClosedUpKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);") == 1 { exit }' "$X" > "$d/wr-noclock.inc"
  awk 'index($0, "- (void)dm_layoutLogoBody {") == 1 { b = 1 } b && index($0, "    if (!gCopies) gCopies = [NSHashTable weakObjectsHashTable];") == 1 { f = 1 }
       f && index($0, "    DMStartClockBalanceIfNeeded();") == 1 { exit } f { print }' "$X" > "$d/wr-newly.inc"
  /usr/bin/grep -qF 'objc_setAssociatedObject(fg, kNoClockLayoutKey, (laidOut && (lockedNow || keepsLockedLook))' "$d/wr-noclock.inc" &&
    [ "$(tail -n 1 "$d/wr-noclock.inc")" = '    objc_setAssociatedObject(fg, kBarClosedUpKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);' ] || { echo "FAIL  $X: the no-clock layout was not found"; return 99; }
  /usr/bin/grep -qF '    BOOL newlyOurs = ![gCopies containsObject:fg];' "$d/wr-newly.inc" || { echo "FAIL  $X: the newlyOurs block was not found"; return 99; }
  /usr/bin/grep -qF 'TIOSPart(self);' "$d/wr-layoutsubviews.inc" && /usr/bin/grep -qF 'DMHoldStatusBarCopy((UIView *)self);' "$d/wr-didmove.inc" &&
    /usr/bin/grep -qF '[self dm_layoutLogoBody];' "$d/wr-wrapper.inc" || { echo "FAIL  $X: a hook's body was not found"; return 99; }
  [ -n "$q" ] || echo "   (the newlyOurs ask: $(/usr/bin/grep -E '^    if \(newlyOurs( &&|\))' "$d/wr-newly.inc" | /usr/bin/grep -v 'DMSMMainBarChanged' | sed 's/ *{.*//; s/^ *//; s/ DMBarItemsAskAgain(fg);.*//'))"
  clang -O1 -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Werror=implicit-function-declaration -I"$d" \
        -framework Foundation -o "$d/t" test-wifirecheck.m 2> "$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$d/cc.txt" ] && [ -z "$q" ] && { echo "FAIL  warnings:"; cat "$d/cc.txt"; return 97; }
  out=$("$d/t"); n=$?
  [ -n "$q" ] || echo "$out"
  [ $n -ge 128 ] && { [ -n "$q" ] || echo "FAIL  ended by signal $((n - 128))"; n=1; }
  [ -n "$q" ] || echo "-- site checks"
  sites "$X" "$q"; s=$?
  n=$((n + s)); [ $n -gt 97 ] && n=97
  return $n
}

run "$X0" "$W/real"; rc=$?
[ $rc = 0 ] && echo "test-wifirecheck: all pass" || echo "test-wifirecheck: FAILED ($rc check(s))"
if [ -z "$WR_SB_X" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {   # $1 what, $2 perl expression on StatusBar.x (the whole file at once)
    local d="$W/m$((++k))" c
    mkdir -p "$d"; c="$d/StatusBar.x"
    perl -0777 -pe "$2" "$X0" > "$c"
    cmp -s "$c" "$X0" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$c" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
  }
  NEWLY='if \(newlyOurs && !\[objc_getAssociatedObject\(fg, kHoldKey\) boolValue\]\) DMBarItemsAskAgain\(fg\);'
  mtf "only a given-up copy asked in its layout (1.8.1.1's rule)" "s/$NEWLY/if (newlyOurs \&\& objc_getAssociatedObject(fg, kHoldGaveUpKey)) DMBarItemsAskAgain(fg);/"
  mtf "no ask in the layout at all" "s/$NEWLY//"
  mtf "every new copy asked in its layout, held ones too" "s/$NEWLY/if (newlyOurs) DMBarItemsAskAgain(fg);/"
  mtf "the hold's release no longer asks" 's/(DMSMMainBarChanged\(fg\);   \/\/ \(the screen.s own bar released[^\n]*\n(?:[^\n]*\n)*?)    DMBarItemsAskAgain\(fg\);\n/$1/'
  mtf "an ask that found no bar or data is not made again (no owed ask)" 's/\n    if \(\[objc_getAssociatedObject\(self, kItemsAskKey\) intValue\] == 2[^\n]*//'
  mtf "an ask taken as made whatever it found" 's/    if \(!data \|\| !\[bar respondsToSelector:upd\]\) return NO;\n/    if (!data || ![bar respondsToSelector:upd]) return YES;\n/'
  mtf "DMRelayoutUnattachedBars on 17+ only again" 's/(static void DMRelayoutUnattachedBars\(NSString \*why\) \{\n)/$1    if (!DMSBUseSTUI()) return;\n/'
  mtf "the time label's arrival lays out only a copy of ours (as before)" 's/    if \(!ours && \(!objc_getAssociatedObject\(fg, kBarClosedUpKey\) [^\n]*\n/    if (!ours) return;\n/'
  mtf "15/16: a given-up copy outside the bar's window left to iPadOS when its time comes (Split View's halves swapped, before 1.9.5)" 's/!\(DMSBIsBarWindowName\(NSStringFromClass\(\[fg\.window class\]\)\) \|\| objc_getAssociatedObject\(fg, kHoldGaveUpKey\)\)/!DMSBIsBarWindowName(NSStringFromClass([fg.window class]))/'
  # (1.8.7.6, the iPad 2's f03 pass: a Notification Center pull let go)
  CLOSEDUP='    if \(ours && !\[objc_getAssociatedObject\(fg, kBarLookLockedKey\) boolValue\]\) \{[^\n]*\n[^\n]*DMClosedUpClockBack\(fg\);\n        return;\n    \}\n'
  mtf "15/16: a closed-up copy of ours left so at its time label's return (1.8.7.5's rule: the locked look only)" "s/$CLOSEDUP/    if (ours \&\& ![objc_getAssociatedObject(fg, kBarLookLockedKey) boolValue]) return;\n/"
  mtf "15/16: the closed-up copy laid out at once at its time label's return, not through DMClockBackLayout (inside its bar's constraint pass)" "s/$CLOSEDUP/    if (ours \&\& ![objc_getAssociatedObject(fg, kBarLookLockedKey) boolValue]) { [fg setNeedsLayout]; [fg layoutIfNeeded]; return; }\n/"
  mtf "the closed-up copy laid out inside its bar's own constraint pass (DMClockBackLayout's wait out: the NC-pull crash's way)" 's/    BOOL later = now && gDMBarConstraintDepth > 0;\n/    BOOL later = NO;\n/'
  mtf "the Wi-Fi item left out only of a held bar" 's/(static BOOL DMHideStockWiFi\(id item\) \{\n(?:[^\n]*\n)*?)    return objc_getAssociatedObject\(fg, kLogoKey\) \|\| /$1    return /'
  # (1.8.7.8: the iPad 2's unlock after a respring, rows 25-27)
  mtf "the pre-commit layout without the held copy's ask before it (1.8.7.7's way)" 's/\n        DMBarItemsAskBeforeOurs\(f\);   \/\/ \(before its mark goes[^\n]*//'
  mtf "an ask whose own update made the copy ours not made again (that layout's ask dropped)" 's/\n        if \(asked && !wasOurs && objc_getAssociatedObject\(f, kLogoKey\)\) DMBarItemsAskAgain\(f\);//'
  # (its review, F1: no held ask inside a data update of the bar -- row 19's label is placed inside one)
  mtf "the held ask made inside a data update of the bar (no depth test, as in 59e7afc2)" 's/    if \(gDMBarDataUpdateDepth > 0 \|\| gDMItemsAskingHeld \|\| /    if (gDMItemsAskingHeld || /'
  # (1.8.8.1: the AirPods Menu opens DMStatusIconsUpdated's gate, row 28)
  mtf "the data updates' gate without the AirPods Menu (its button behind iPadOS's item until our next layout)" 's/ \|\| gWiFiMenuOn \|\| gAirPodsMenuOn\)\) return;/ || gWiFiMenuOn)) return;/'
  mtf "the bar's data updates not counted by StockVPNItem's hook" 's/    gDMBarDataUpdateDepth\+\+;[^\n]*\n    \@try \{\n        %orig;\n    \} \@finally \{\n        gDMBarDataUpdateDepth--;\n    \}\n/    %orig;\n/'
  # (1.8.7.9 W2: the bar laid out right after the held ask, with no animation -- the D1 check of 1.8.7.8~h01)
  ASKED='\n            if \(asked\) \{ UIView \*bar = fg\.superview; \[bar setNeedsLayout\]; \[bar layoutIfNeeded\]; \[fg setNeedsLayout\]; \}'
  mtf "the bar not laid out after the held ask (1.8.7.8's way)" "s/$ASKED//"
  mtf "the bar laid out after the held ask, but with animation" "s/$ASKED\n        \}\];\n/\n        }];\n        if (asked) { UIView *bar = fg.superview; [bar setNeedsLayout]; [bar layoutIfNeeded]; [fg setNeedsLayout]; }\n/"
  # (its review: -layoutIfNeeded on a bar not marked runs nothing -- W2 as first built)
  mtf "the bar laid out after the held ask without being marked first (W2 as first built)" "s/$ASKED/\n            if (asked) [fg.superview layoutIfNeeded];/"
  # (the copy marked again after the bar's layout is not seen here: the pre-commit layout lays it out again before the frame. test-barlayoutorder.sh
  #  checks it, and this order, on the real UIKit)
fi
exit $rc
