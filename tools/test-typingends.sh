#!/bin/bash
# FEATURE: desktop-notes
# Mac test of B74 (1.8.8.2): the desktop's typing (a sticky note, or a name) ends at a layout transition SpringBoard begins when Spotlight is
# presented (Cmd-Space with no touch: the keys went to Spotlight while the note stayed typed in) or the iPad's display goes to a full-screen window
# or app (smfull_, Globe-F: the editor and the keyboard stayed over the full-screen app until Home). The rule is common/StickyNotes.h's
# MSBDStickyTypingAt; the real DMDesktopTypingGet, DMDesktopTypingAtTransition, DMDesktopTypingPass and DMDesktopTypingWatch are cut out of
# statusbar/Desktop.h, with the signature helpers cut out of statusbar/SMEngineAPI.h, and run on a model of SpringBoard's objects
# (test-typingends.m: the same class names, selectors and type encodings); then site checks, then made-to-fail copies of each file read here
# (each must be caught). A file read can be given as a copy: MSB_D (Desktop.h), MSB_N (StickyNotes.h), MSB_API (SMEngineAPI.h), MSB_CR
# (crashmap-rules.txt).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
fnf() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
# (1.9.0.0 M08 split: DMSM_SIG's getters are DMSM_SIG_LINK, static outside the unit that holds them: the model takes the source's own #ifndef default with the macro)
# model <Desktop.h> <StickyNotes.h> <SMEngineAPI.h> <dir>: builds the three models from these files and runs them; prints their lines
model() {
  local D=$1 N=$2 API=$3 O=$4 rc=0 v
  mkdir -p "$O/common" "$O/tools"; cp "$N" "$O/common/StickyNotes.h"; cp test-typingends.m "$O/tools/"
  { fnf 'static NSString *DMSMNormEncoding(const char *e) {' "$API"; fnf 'static NSString *DMSMExpect(const char *ret, ...) {' "$API"
    grep '^static NSString \*DMSMSigOfMethod(Method m) {' "$API"; awk '/^#ifndef DMSM_SIG_LINK$/{f=1} f{print} f && /^#endif/{exit}' "$API"; grep '^#define DMSM_SIG(name, \.\.\.)' "$API"; grep '^DMSM_SIG(DMSMSigTime, \|^DMSM_SIG(DMSMSigObj, ' "$API"
    fnf 'static id DMDesktopTypingGet(id o, const char *name) {' "$D"; fnf '__attribute__((noinline)) static void DMDesktopTypingAtTransition(id tx) {' "$D"
    grep '^static void (\*o_DMDesktopTypingPass)(id, SEL, id);' "$D"; fnf 'static void DMDesktopTypingPass(id self, SEL _cmd, id tx) {' "$D"
    fnf 'static void DMDesktopTypingWatch(void) {' "$D"; fnf '__attribute__((noinline)) static void DMDesktopTypingSwitcherEvent(long long mode) {' "$D"; } > "$O/tools/cut.h"
  for v in main TE_ODD TE_NONE; do
    local def=""; [ $v != main ] && def="-D$v"
    if ! clang -O1 -fobjc-arc -Wall -Wno-unused-function $def -I"$O/tools" -framework Foundation -o "$O/t-$v" "$O/tools/test-typingends.m" > "$O/cc-$v.txt" 2>&1; then
      echo "FAIL  the model ($v) builds from the cut-out code"; sed 's/^/      /' "$O/cc-$v.txt" | head -20; rc=1; continue
    fi
    if [ -s "$O/cc-$v.txt" ]; then echo "FAIL  the model ($v) builds without a warning"; sed 's/^/      /' "$O/cc-$v.txt" | head -20; rc=1; fi
    "$O/t-$v" || rc=1
  done
  return $rc
}
# sites <Desktop.h> <crashmap-rules.txt> [StatusBar.x] [DesktopNotes.h]: the places the fix plugs into
sites() {
  local D=$1 CR=$2 SB=${3:-$SB0} DN=${4:-$DN0} rc=0
  ck() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
  ck "the watch goes in with the first typing: DMDesktopFocus taking the lock (a note's begin and a name's) asks for it, before the lock is taken" \
    "fnf 'static void DMDesktopFocus(BOOL take) {' $D | sed -n 2p | grep -qxF '    if (take) { DMKeyboardDockWatch(); DMDesktopTypingWatch(); }' && grep -qxF 'static void DMDesktopTypingWatch(void);   // (below: SpringBoard'\"'\"'s layout transitions end the typing for Spotlight and full screen, 1.8.8.2 B74)' $D"
  ck "  ... a note's begin and a name's both take that lock (DMDesktopFocus(YES))" \
    "grep -qF 'DMDesktopFocus(YES);   // (the rename'\"'\"'s lock' "$DN" && fnf '- (void)dm_beginRename:(NSString *)path {' $D | grep -qxF '    DMDesktopFocus(YES);'"
  ck "the hook is SpringBoard's begin of every layout transition, checked by its signature, put in once" \
    "fnf 'static void DMDesktopTypingWatch(void) {' $D | grep -qF 'Class c = objc_getClass(\"SBLayoutStateTransitionCoordinator\");' && fnf 'static void DMDesktopTypingWatch(void) {' $D | grep -qF 'SEL s = sel_registerName(\"beginTransitionForWorkspaceTransaction:\");' \
     && fnf 'static void DMDesktopTypingWatch(void) {' $D | grep -qF 'if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) {' && fnf 'static void DMDesktopTypingWatch(void) {' $D | grep -qF 'MSHookMessageEx(c, s, (IMP)DMDesktopTypingPass, (IMP *)&o_DMDesktopTypingPass);'"
  ck "the ends go through DMDesktopTypingEnd (a note's text saved and a name kept as typed, as for the Mac Switcher), with the rule's reason" \
    "fnf '__attribute__((noinline)) static void DMDesktopTypingAtTransition(id tx) {' $D | grep -qxF '    DMDesktopTypingEnd(MSBDStickyTypingWhy(end));' && fnf '- (void)dm_typingEnd:(NSString *)why {' $D | grep -qF '[self dm_noteEnd:why];' && fnf '- (void)dm_typingEnd:(NSString *)why {' $D | grep -qF '[self dm_endRename:YES];'"
  ck "the rule is StickyNotes.h's, included by Desktop.h before the decision" \
    "awk '/^#include \"..\\/common\\/StickyNotes.h\"/{a=NR} /^__attribute__\\(\\(noinline\\)\\) static void DMDesktopTypingAtTransition\\(id tx\\) \\{/{b=NR} END{exit !(a && b > a)}' $D && fnf '__attribute__((noinline)) static void DMDesktopTypingAtTransition(id tx) {' $D | grep -qF 'MSBDStickyTypingEnd end = MSBDStickyTypingAt(spot, read, onIPad, mode, sm, full);'"
  ck "the crash guard: the decision is the desktop's (a DMDesktopTyping name, out of line); the pass-through is transparent, its rule before the desktop's" \
    "grep -q '^__attribute__((noinline)) static void DMDesktopTypingAtTransition(id tx) {' $D && grep -q '^static void DMDesktopTypingPass(id self, SEL _cmd, id tx) {' $D && grep -q '^static void DMDesktopTypingWatch(void) {' $D \
     && awk '/^sym MacStatusBarCore \\^_\\*DMDesktopTypingPass\\$ transparent$/{a=NR} /^sym MacStatusBarCore \\^_\\?DMDesktop\\[A-Z\\] desktopIcons$/{b=NR} END{exit !(a && b > a)}' $CR"
  ck "the tick's ends and the touches' are left as they were (the fix adds ends, it does not move them)" \
    "fnf '- (void)dm_noteTick {' "$DN" | grep -qF 'else if (![[DMActiveApp() bundleIdentifier] ?: @\"\" isEqualToString:_notes.editFront ?: @\"\"]) why = @\"another app came to the front\";' \
     && fnf '- (void)dm_noteTick {' "$DN" | grep -qF 'else if (DMSBTextInputTypingBut(gDesktopRenameWindow, nil)) why = @\"another text field has the typing\";' && fnf '- (void)dm_noteTouchBegan:(UITouch *)t {' "$DN" | grep -qF '[self dm_noteEnd:@\"a touch elsewhere\"];'"
  # 1.8.8.3: iPadOS's App Switcher ends the typing, at its transition event (the hook that closes our menus for it) and in the note tick while it shows
  ck "1.8.8.3: the switcher's transition event asks the desktop right after the menus' close (every setup's hook); its forward declaration names Desktop.h" \
    "fnf '- (void)setToEnvironmentMode:(long long)mode {' $SB | awk '/^    DMSwitcherEnvCloseMenus\(mode\);$/{a=NR} /^    DMDesktopTypingSwitcherEvent\(mode\);$/{b=NR} END{exit !(a && b == a + 1)}' \
     && grep -qF 'static void DMDesktopTypingSwitcherEvent(long long mode);   // (Desktop.h: ' $SB && [ \$(grep -c 'DMDesktopTypingSwitcherEvent(' $SB) = 3 ]"
  ck "  ... the end is the Mac Switcher's way (DMDesktopTypingEnd: a note saved, a name kept as typed), after DMDesktopTypingEnd in Desktop.h" \
    "awk '/^__attribute__\(\(noinline\)\) static void DMDesktopTypingEnd\(NSString \*why\)/{a=NR} /^__attribute__\(\(noinline\)\) static void DMDesktopTypingSwitcherEvent\(long long mode\) \{/{b=NR} END{exit !(a && b > a)}' $D \
     && fnf '__attribute__((noinline)) static void DMDesktopTypingSwitcherEvent(long long mode) {' $D | grep -qxF '        DMDesktopTypingEnd(@\"the App Switcher opens\");'"
  ck "  ... the note tick ends the typing while the App Switcher shows (its event seen, a switcher up), after the pages and before any level is set" \
    "fnf '- (void)dm_noteTick {' $DN | awk '/^    \[self dm_notePagesTick\];/{p=NR} /^    if \(gEnvMode == 2 && \[self dm_typingNow\] && DMSwitcherVisible\(\)\) \{ \[self dm_typingEnd:@\"the App Switcher is up\"\]; return; \}$/{e=NR}
       /^    if \(!_notes.editor\) return;$/{r=NR} /CGFloat level = DMDesktopRenameLevel\(\);/{l=NR} END{exit !(p && e == p + 4 && r == e + 1 && l > r)}'"
  ck "  ... the crash guard: the event's end is the desktop's (a DMDesktop name, out of line: desktopIcons)" \
    "grep -q '^__attribute__((noinline)) static void DMDesktopTypingSwitcherEvent(long long mode) {' $D && python3 -I -c 'import re, sys
for l in open(sys.argv[1]):
    p = l.split()
    if len(p) >= 4 and p[0] == \"sym\" and p[1] == \"MacStatusBarCore\" and re.search(p[2], \"_DMDesktopTypingSwitcherEvent\"): sys.exit(0 if p[3] == \"desktopIcons\" else 1)
sys.exit(1)' $CR"
  return $rc
}
fails=0
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb ../statusbar "$W/sb-m08/StatusBar.x"; { awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' "$W/sb-m08/StatusBar.x"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' "$W/sb-m08/StatusBar.x"; } > "$W/StatusBar-m09.x"; mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; SB0="$W/sb0/StatusBar.x"; DN0=../statusbar/MSBDDesktopNotes.m
D=${MSB_D:-../statusbar/MSBDDesktopNotes.m}; N=${MSB_N:-../common/StickyNotes.h}; if [ -z "${MSB_API:-}" ]; then awk '/^\/\/ ==== SECTION: SMEngineAPI\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: SMEngineAPI\.h ====$/{exit} f' "$W/m08view.x" > "$W/SMEngineAPI.h"; API="$W/SMEngineAPI.h"; else API="$MSB_API"; fi; CR=${MSB_CR:-crashmap-rules.txt}
echo "== the rule, and the real code on a model of SpringBoard's objects"
model "$D" "$N" "$API" "$W/real" || fails=1
echo "== the sites"
sites "$D" "$CR" "$SB0" "$DN0" || fails=1
echo "== made-to-fail copies (each must be caught)"
mtf() {   # mtf <what> <file to copy> <which: D|N|CR|SB|DN> <python replace: old> <new>
  local what=$1 src=$2 which=$3 old=$4 new=$5 C="$W/mtf/$(echo "$what" | tr -c 'A-Za-z0-9' '_')"
  mkdir -p "$C"; cp "$src" "$C/copy"
  if ! python3 -I -c 'import sys; p,o,n=sys.argv[1:4]; s=open(p).read(); assert s.count(o)==1, "not once: "+o; open(p,"w").write(s.replace(o,n))' "$C/copy" "$old" "$new" 2>"$C/py.txt"; then
    echo "FAIL  made to fail ($what): the mutation does not apply"; fails=1; return
  fi
  local d=$D n=$N cr=$CR sb=$SB0 dn=$DN0
  case $which in D) d="$C/copy";; N) n="$C/copy";; CR) cr="$C/copy";; SB) sb="$C/copy";; DN) dn="$C/copy";; esac
  if model "$d" "$n" "$API" "$C/m" > "$C/out.txt" 2>&1 && sites "$d" "$cr" "$sb" "$dn" >> "$C/out.txt" 2>&1; then echo "FAIL  made to fail ($what): the test still passes"; fails=1
  else echo "PASS  made to fail ($what): caught ($(grep -c '^FAIL' "$C/out.txt") check(s) fail, the first: $(grep -m1 '^FAIL' "$C/out.txt" | cut -c7-))"; fi
}
mtf "Spotlight not looked for" "$D" D '        spot = [DMDesktopTypingGet(DMDesktopTypingGet(DMDesktopTypingGet(req, "transientOverlayContext"), "transientOverlay"), "viewController") isKindOfClass:spotlight];' '        spot = NO;'
mtf "Spotlight's dismissal taken for its presentation" "$D" D 'if (present && spotlight && [tx isKindOfClass:present])' 'if (present && spotlight)'
mtf "any overlay taken for Spotlight" "$D" D 'isKindOfClass:spotlight];' 'isKindOfClass:[NSObject class]];'
mtf "the display not asked (a TV window full screen ends the iPad's typing)" "$D" D 'BOOL onIPad = !where || !mine || [where isEqual:mine];' 'BOOL onIPad = YES;'
mtf "the iPad's own identity unreadable taken for another display" "$D" D 'BOOL onIPad = !where || !mine || [where isEqual:mine];' 'BOOL onIPad = !where || [where isEqual:mine];'
mtf "Stage Manager's stage not asked (every window ends it)" "$D" D 'if (DMSMAttrsFullScreen(map[it])) { full = YES; break; }' '{ full = YES; break; }'
mtf "the mode's signature not checked" "$D" D '[DMSMSigOfMethod(class_getInstanceMethod(object_getClass(state), em)) isEqualToString:DMSMSigTime()]' 'YES'
mtf "a getter's signature not checked" "$D" D '![DMSMSigOfMethod(class_getInstanceMethod(object_getClass(o), s)) isEqualToString:DMSMSigObj()]' 'NO'
mtf "the decision before SpringBoard's own begin" "$D" D '    o_DMDesktopTypingPass(self, _cmd, tx);
    if (DMDesktopTypingNow()) DMDesktopTypingAtTransition(tx);' '    if (DMDesktopTypingNow()) DMDesktopTypingAtTransition(tx);
    o_DMDesktopTypingPass(self, _cmd, tx);'
mtf "the decision asked with nothing typed" "$D" D '    if (DMDesktopTypingNow()) DMDesktopTypingAtTransition(tx);' '    DMDesktopTypingAtTransition(tx);'
mtf "the watch's signature check gone" "$D" D 'if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) {' 'if (!m) {'
mtf "the watch put in more than once" "$D" D '    if (done) return;
    done = YES;
    Class c = objc_getClass("SBLayoutStateTransitionCoordinator");' '    Class c = objc_getClass("SBLayoutStateTransitionCoordinator");'
mtf "the watch not asked for at the first typing" "$D" D '    if (take) { DMKeyboardDockWatch(); DMDesktopTypingWatch(); }' '    if (take) DMKeyboardDockWatch();'
mtf "the rule: any mode ends it" "$N" N 'if (!stateRead || !onIPad || mode != 3) return MSBDStickyTypingGoesOn;' 'if (!stateRead || !onIPad) return MSBDStickyTypingGoesOn;'
mtf "the rule: Stage Manager's windows end it" "$N" N 'return (!smEngine || stageFull) ? MSBDStickyTypingFullScreen : MSBDStickyTypingGoesOn;' 'return MSBDStickyTypingFullScreen;'
mtf "the rule: the other engines' full-screen app keeps it" "$N" N 'return (!smEngine || stageFull) ? MSBDStickyTypingFullScreen : MSBDStickyTypingGoesOn;' 'return stageFull ? MSBDStickyTypingFullScreen : MSBDStickyTypingGoesOn;'
mtf "the rule: Spotlight only on the iPad" "$N" N '    if (spotlight) return MSBDStickyTypingSpotlight;' '    if (spotlight && onIPad) return MSBDStickyTypingSpotlight;'
mtf "the pass-through's transparent rule gone" "$CR" CR 'sym MacStatusBarCore ^_*DMDesktopTypingPass$ transparent
' ''
mtf "1.8.8.3: the App Switcher's event not ending the typing" "$D" D '        DMDesktopTypingEnd(@"the App Switcher opens");
' ''
mtf "1.8.8.3: the typing ended inside SpringBoard's transition, not on the next turn" "$D" D '    if (mode != 2) return;
    dispatch_async(dispatch_get_main_queue(), ^{' '    if (mode != 2) return;
    ({'
mtf "1.8.8.3: every switcher transition ends the typing (Home's too)" "$D" D '    if (mode != 2) return;
    dispatch_async' '    dispatch_async'
mtf "1.8.8.3: the Mac Switcher's gesture taken for iPadOS's App Switcher" "$D" D ' || DMMSWIsOpen() || (gMSWOn && !DMMSWStockOnce())) return;' ' || DMMSWIsOpen()) return;'
mtf "1.8.8.3: ended while the Mac Switcher shows (its open ended it already)" "$D" D ' || DMMSWIsOpen() || (gMSWOn && !DMMSWStockOnce())) return;' ' || (gMSWOn && !DMMSWStockOnce())) return;'
mtf "1.8.8.3: the switcher's event hook not asking the desktop" "$SB0" SB '    DMDesktopTypingSwitcherEvent(mode);
' ''
mtf "1.8.8.3: the note tick raising the typing window over the App Switcher (no end there)" "$DN0" DN '    if (gEnvMode == 2 && [self dm_typingNow] && DMSwitcherVisible()) { [self dm_typingEnd:@"the App Switcher is up"]; return; }
' ''
[ $fails = 0 ] && echo "test-typingends: all pass" || echo "test-typingends: FAILED"
exit $fails
