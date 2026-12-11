#!/bin/bash
# Mac test of Recent Apps with Left-Edge Swipe (Stage Manager engine, 1.8.4.2, off unless switched on): the gate, the pref, the Settings row and where it
# shows. With it off the gate stays as it was.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT   # (Wave 2 M07: a work folder for the concatenation)
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"; cp "$W/m08view.x" "$W/m02/MSBDStageManager.x"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
mkdir -p "$W/m07"; { cat $W/m02/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"; cp "$W/m08view.x" "$W/m02/MSBDStageManager.x"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb "$W/m02" "$W/sb-m08/StatusBar.x"
mkdir -p "$W/m07"; { cat "$W/sb-m08/StatusBar.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; S="$W/m07/StatusBar.x"; P=../statusbar/macstatusbarprefs/Resources/Windows.plist; R=../common/OwnPageRows.h; M=../statusbar/macstatusbarprefs/MSBRootListController.m; 
check "the gate: off, held off as before; on, Apple's decides, never over the Mac Switcher's view nor with the Dock at Left" \
  "grep -qF 'if (DMSMFree() && (!gSMStripSwipe || gMSWOpen || gMSWSwitching || DMDockSideNow([UIScreen mainScreen].bounds.size) == MSBDDockLeft)) { DM_FEATURE_MARK(\"sm-no-strip-reveal\"); return NO; }' $S && grep -qF 'BOOL begins = o_SMStripRevealBegin(self, _cmd, g);' $S"
check "the strip stays hidden for Stage Manager, also during a reveal" "grep -qF 'return DMSMFree() ? YES : %orig;' $S && ! grep -qF 'during the swipe.s reveal Stage Manager says strip hidden' $S"
check "off unless switched on, a boolean only" "grep -qF 'static BOOL gSMStripSwipe = NO;' $S && grep -qF 'BOOL stripSwipe = sw && CFGetTypeID(sw) == CFBooleanGetTypeID() && CFBooleanGetValue(sw);' $S"
check "a window drag still can't start in the edge zone" "grep -qF '(IMP)DMSMUnpinBegin' $S"
check "the Settings row: off by default, in the Mac Switcher's group since 1.8.6, its sentence in the group's footer, no em dash" \
  "python3 -I -c \"import plistlib,sys; it=plistlib.load(open('$P','rb'))['items']; i=[x.get('id') for x in it].index('STRIP_SWIPE'); s=it[i]; g=[x for x in it[:i] if x.get('cell')=='PSGroupCell'][-1]; sys.exit(0 if s['key']=='smStripSwipe' and s['default'] is False and g.get('id')=='MSW_GROUP' and 'Recent Apps with Left-Edge Swipe:' in g['footerText'] and '\\u2014' not in g['footerText'] else 1)\""
check "shown with Stage Manager as the engine only, in the page and the search (its row; the Mac Switcher's group stays)" \
  "grep -qF 'if ([ident isEqualToString:kMSBDStripSwipeRowID] && (!s.engineWorks || !s.stageManagerEngine || !MSBDStripSwipeOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion))) return YES;' $R && grep -qF 'for (PSSpecifier *sp in _specifiers) if (![sp.identifier isEqualToString:kMSBDStripSwipeRowID]) [kept addObject:sp];' $M"
check "  ... and only on iPadOS 16 to 18: row and switch" \
  "grep -qF 'static inline BOOL MSBDStripSwipeOS(long major) { return major >= 16 && major <= 18; }' $R && grep -qF 'if (!MSBDStripSwipeOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion)) {' $M \
   && grep -qF 'if (stripMajor < 16 || stripMajor > 18) stripSwipe = NO;' $W/m02/StatusBar.x"
check "a strip a swipe brought out is put away by our surfaces as a touch in an app puts it away (Apple's own method, the switch on only)" \
  "grep -qF 'gSMStripTouchedSel = NSSelectorFromString(@\"eventSource:userTouchedApplication:\");' $S && grep -qF 'if (!DMSMFree() || !gSMStripSwipe || !gSMSwitcherVCs.count || !DMSMStripEndKnown()) return NO;' $S \
   && grep -qF 'DMSMActivateOnTouch(event); DMSMStripTouch(event);' $S && grep -qF 'if (DMSMStripHoldsBack(what, ^{ DMSMWindowActionAs(sk, sn, users); })) return YES;' $S \
   && grep -qF 'DMSMStripPresentationEnd(@\"the Mac Switcher opens\");' ../statusbar/MSBDMacSwitcher.m && grep -qF 'DMSMStripPresentationEnd(@\"a desktop slides in\");' ../statusbar/MSBDMacSwitcher.m"
check "  ... drawn while Stage Manager presents it, and a touch judged where it landed, not by the system gestures' copy" \
  "grep -A 1 'if (DMSMStripPresentedFor(al)) return YES;' $S | grep -qF 'if (!gSMStripRevealing) return NO;' && grep -qF 'if ([wc isEqualToString:@\"_UISystemGestureWindow\"]) continue;' $S"
# (review 1.8.4.4 L4) Presented or not is asked of the switcher of the display the stage is on: the other display's hidden strip stays hidden.
check "  ... asked of the stage's own display's switcher, in both drawing hooks" \
  "grep -qF 'if (o > 0.0 && DMSMFree() && !DMSMStripDebugApple() && !DMSMStripIsRevealed(self, al) && DMSMStripOffStage(self, al)) {' $S \
   && grep -qF 'if (DMSMStripIsRevealed(self, al) || !al || !DMSMStripOffStage(self, al)) return o;' $S \
   && grep -qF 'if (sc == [UIScreen mainScreen] ? DMSMIsMainIdentity(identity) : (identity && [identity isEqual:DMSMIdentityOfScreen(sc)])) return YES;' $S \
   && grep -qF 'static BOOL DMSMStripPresented(void) { return DMSMStripPresentedFor(nil); }' $S"
# (review 1.8.4.4 L5 and the title bars of 2f8f30e4) A touch puts the strip away only where it landed on one of our surfaces: never one with no
# window, never Stage Manager's own window (strip cards, our title bars: a light's action puts it away itself).
check "  ... a touch with no window or in Stage Manager's own window leaves it" \
  "grep -A 3 'UIWindow \*w = t.window;' $S | grep -qF 'if (!w) continue;' && grep -qF 'if ([wc isEqualToString:@\"SBMainSwitcherWindow\"]) continue;' $S"
# (review 1.8.4.4 L7) The Mac Switcher puts the strip away before its pictures, and keeps none from a moment the strip was out.
check "the Mac Switcher: the strip goes before the desktop's picture, and no picture is kept from a moment it was out" \
  "grep -B 10 'BOOL byGesture = DMMSWGestureGrace()' ../statusbar/MSBDMacSwitcher.m | grep -qF 'BOOL stripOut = DMSMStripPresentationEnd(@\"the Mac Switcher opens\");' \
   && grep -qF 'BOOL noPicture = stripOut || menuOut || liftMenu;' ../statusbar/MSBDMacSwitcher.m && grep -qF 'BOOL liftable = byGesture && gMSWLiftPic' ../statusbar/MSBDMacSwitcher.m \
   && grep -qF 'BOOL lift = !noPicture && liftable;' ../statusbar/MSBDMacSwitcher.m && grep -qF 'else if (!noPicture) {' ../statusbar/MSBDMacSwitcher.m \
   && [ \$(sed -n '/^\/\/ ==== MacSwitcher.h (moved/,/^\/\/ ==== WindowCards.h (moved/p' ../statusbar/MSBDMacSwitcher.m | grep -c 'DMSMStripPresentationEnd(') = 1 ]"   # (Wave 1 M13: MacSwitcher.h's part of MSBDMacSwitcher.m)
# (review 1.8.4.4 M1) No strip a swipe brings out where nothing of ours can put it away (17, 18; 16 as it ran), and an action SpringBoard lays out
# waits while Stage Manager still presents the strip, a quarter second at a time, and is left after a second: never under it.
check "fails closed: on 17 and 18 the swipe brings no strip out without its end as read; 16 as before" \
  "grep -qF 'if (DMSMFree() && DMNewOS() && !DMSMStripEndKnown()) { DM_FEATURE_MARK(\"sm-no-strip-reveal-no-end\"); return NO; }' $S \
   && grep -qF 'static BOOL DMSMStripEndKnown(void);   // (below: ' $S"
check "  ... an action waits while Stage Manager still presents the strip (re-read after the ask), at most 1 s, one action however often asked" \
  "grep -A 3 '^static BOOL DMSMStripHoldsBack(NSString \*what, dispatch_block_t act) {' $S | grep -qF 'if (!DMSMStripPresented()) return NO;' \
   && grep -A 3 '^static void DMSMStripWaitStep(' $S | grep -qF 'if (!DMSMStripPresented()) {' && grep -A 10 '^static void DMSMStripWaitStep(' $S | grep -qF 'if ((!held && step >= 4) || ticks >= 120) {' \
   && grep -qF 'if ([gSMStripWaiting containsObject:what]) {' $S && grep -qF 'static BOOL DMSMStripHoldsBack(NSString *what, dispatch_block_t act);' $S"
# (review 1.8.4.4 L1) The strip is asked to go only after a switcher gesture's hold is over, and never from under its own swipe's finger: an action
# waits for the finger, and its second counts from the lift.
check "the strip's end: after the switcher gesture's deferrals, and not while its own swipe's finger is on it" \
  "grep -A 12 'if (last && DMSMGestureLive()) {' $S | grep -qF 'if (DMSMStripHoldsBack(what, ^{ DMSMWindowActionAs(sk, sn, users); })) return YES;' \
   && ! grep -B 3 'if (DMSMGestureHoldsStage(DMSMStageOf(key))) {' $S | grep -qF 'DMSMStripHoldsBack' \
   && grep -qF 'gSMStripRevealGesture = [g isKindOfClass:[UIGestureRecognizer class]] ? g : nil;' $S && grep -qF 'return s == UIGestureRecognizerStateBegan || s == UIGestureRecognizerStateChanged;' $S \
   && grep -qF 'BOOL out = NO, asked = NO, held = !force && DMSMStripSwipeHeld();' $S && grep -qF 'DMSMStripWaitStep(what, act, held ? step : step + 1, ticks + 1);' $S"
# (review 1.8.4.4 L2) The desktop's last window, taken out after the Home transition, and a force quit (a key's too: no touch put the strip away)
# wait for the strip as the action does; the removal keeps whether the Home was seen to end.
check "the last window's removal after Home and a force quit wait for the strip too" \
  "grep -A 2 'DMSMAfterOurHome(removal, closing, ^{' $S | grep -qF 'if (!DMSMStripHoldsBack(removal, ^{ takeOut(ended); })) takeOut(ended);' \
   && grep -qF 'BOOL ended = DMSMAfterHomeEnded();' $S && grep -qF 'if (shown && homeEnded) {' $S && ! grep -qF 'if (shown && DMSMAfterHomeEnded()) {' $S \
   && grep -B 6 'gAppQuitAt\[bundleID\] = @(CACurrentMediaTime());' $S | grep -qF 'if (DMSMStripHoldsBack([@\"force quit \" stringByAppendingString:bundleID], ^{ DMForceQuitBundle(bundleID); })) return;'"
# (review 1.8.4.4 L3) The green light (title bar and menu bar) and a title bar's double tap (Fill, Zoom, back) put the strip away before they act.
check "the green light and the title bar's double tap put the strip away first" \
  "grep -A 4 '^static BOOL DMSMToggleZoom(NSString \*key) {' $S | grep -qF 'DMSMStripPresentationEnd([NSString stringWithFormat:@\"zoom on %@\", DMSMKeyText(key)]);' \
   && grep -A 1 'int step = MSBDTitleStep(action, atTarget, rec != nil);' $W/m07view.x | grep -qF 'DMSMStripPresentationEnd([NSString stringWithFormat:@\"%@ on %@\", why, DMSMKeyText(key)]);'"
# (1.8.4.5) SpringBoard's own window removals (iPadOS's Command-W, an app ending its scene, the switcher's delete, a force quit) put a presented strip
# away before the transition is laid out: the switcher's animation for a workspace request that names leaving scenes; on 17 and 18 no reveal without it.
check "SpringBoard's own window removals put the strip away first, and 17/18 reveal nothing without that" \
  "grep -qF 'if (DMSMFree() && DMNewOS() && gSMStripSwipe && DMSMStripPresented()) {' $S && grep -qF 'NSUInteger n = DMSMRequestRemovals(request);' $S \
   && grep -qF 'SEL s = NSSelectorFromString(@\"animationControllerForTransitionRequest:\");' $S && grep -qF 'MSHookMessageEx(c, s, (IMP)DMSMAnimForRequest, (IMP *)&o_SMAnimForRequest);' $S \
   && grep -qF 'ents = NSSelectorFromString(@\"entitiesWithRemovalContexts\");' $S && grep -qF 'return o_SMAnimForRequest(self, _cmd, request);' $S \
   && grep -qF 'if (DMSMFree() && DMNewOS() && gSMStripSwipe && !o_SMAnimForRequest) { DM_FEATURE_MARK(\"sm-no-strip-reveal-no-removal-end\"); return NO; }' $S \
   && grep -A 2 'DMSMHookStripRemovalEnd();' $S | grep -qF '}'"
check "review 1.8.4.5 M1: a strip still presented right after the ask on 17/18 stops the swipe for this iPadOS build (kept in prefs, cleared by turning the switch on)" \
  "grep -qF 'if (still) DMSMStripNoteSlowEnd(why);' $S && grep -qF 'if (!DMNewOS() || DMSMStripEndSlow()) return;' $S \
   && grep -qF 'CFPreferencesSetValue(MSBD_STRIP_SLOW_KEY, (__bridge CFStringRef)b, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);' $S \
   && grep -qF 'if (DMSMFree() && DMNewOS() && gSMStripSwipe && DMSMStripEndSlow()) { DM_FEATURE_MARK(\"sm-no-strip-reveal-slow-end\"); return NO; }' $S \
   && grep -qF 'if (stripLoaded && stripSwipe && !gSMStripSwipe) DMSMStripClearSlowEnd();' $S"
check "review 1.8.4.5 L1: SpringBoard's removal asks even with the swipe's finger on the strip, cancels that gesture, and holds new reveals for a second" \
  "grep -qF 'if (g && DMSMStripSwipeHeld()) { g.enabled = NO; g.enabled = YES; }' $S && grep -qF 'gSMStripRemovalUntil = CACurrentMediaTime() + 1.0;' $S \
   && grep -qF 'if (DMSMFree() && gSMStripSwipe && CACurrentMediaTime() < gSMStripRemovalUntil) { DM_FEATURE_MARK(\"sm-no-strip-reveal-removal\"); return NO; }' $S"
check "review 1.8.4.5 L3: the leaving scenes read with signature and type checks, both accessors required before the hook" \
  "grep -qF 'DMSMSigOK(request, ac, DMSMSigObj(), \"applicationContext\")' $S && grep -qF 'return [list isKindOfClass:[NSArray class]] ? [list count] : 0;' $S \
   && grep -qF '|| !ma || ![DMSMSigOfMethod(ma) isEqualToString:DMSMSigObj()] || !me || ![DMSMSigOfMethod(me) isEqualToString:DMSMSigObj()]) {' $S"
exit $fails
