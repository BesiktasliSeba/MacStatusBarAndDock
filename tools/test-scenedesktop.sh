#!/bin/bash
# FEATURE: tv-desktop-sm
# Mac test of our desktop on an external display with the Stage Manager or the Zetsu engine, iPadOS 16 to 18 (1.9.4, 1.9.5.2: statusbar/SceneDesktop.h, DisplayDesk.h):
#  1. the rules (common/SceneDesktopRule.h) as compiled: when it is there, the levels, what a press is for, clicks and drags of the desktop.
#  2. the wiring, by text: one table with two displays behind it, no window, hook or timer without one, the touches, keys and scrolls let through and
#     decided in one place, everything given back when the display goes, the crash guard's piece, the switch off by default.
#  3. copies made to fail: each takes one part out and must be caught. Nothing of the tweak is run.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
CC=(xcrun clang -Wall -Wextra -Werror -Wno-unused-function)
"${CC[@]}" -I../common -o "$W/t" test-scenedesktop.c && "$W/t" || { echo "FAIL  the rules"; fails=$((fails+1)); }

mkdir "$W/caps"; sed 's/ || code == 57 || code == 144 || code == 145;/;/' ../common/SceneDesktopRule.h > "$W/caps/SceneDesktopRule.h"; sed 's|"\.\./common/|"|' test-scenedesktop.c > "$W/caps/t.c"
if cmp -s ../common/SceneDesktopRule.h "$W/caps/SceneDesktopRule.h" || ! "${CC[@]}" -I"$W/caps" -I../common -o "$W/caps/t" "$W/caps/t.c" || "$W/caps/t" > /dev/null 2>&1; then echo "FAIL  made to fail: caps-lock-lost is not caught"; fails=$((fails+1)); else echo "PASS  made to fail: caps-lock-lost"; fi

fn() { awk -v p="$2" 'index($0, p) == 1 && !/;[ \t]*(\/\/.*)?$/ || (index($0, p) == 1 && /\{.*\}/) {f=1} f{print} f && (/^}/ || (index($0, p) == 1 && /\}[ \t]*(\/\/.*)?$/)) {exit}' "$1"; }   # a function by the start of its line
# the marks of the keys our desktop took, with the shipped SDKeys and SDKeyEvent
keysrun() {   # <dir> <SceneDesktop.h>
  mkdir -p "$1/tools"; ln -s "$PWD/../common" "$1/common"; cp test-scenedeskkeys.m "$1/tools/"
  { fn "$2" 'static void SDKeys('; fn "$2" 'static BOOL SDPanelTakesKeys('; fn "$2" '__attribute__((noinline)) static BOOL SDKeyEvent('; fn "$2" '__attribute__((noinline)) static BOOL SDEscapes('; fn "$2" 'static void h_SDHandleKey('; } > "$1/tools/scenedeskkeys.inc"
  "${CC[@]}" -fobjc-arc -framework Foundation -o "$1/t" "$1/tools/test-scenedeskkeys.m" && "$1/t"
}
keysrun "$W/keys" ../statusbar/SceneDesktop.h || { echo "FAIL  the marks of the keys"; fails=$((fails+1)); }
perl -pe 's/^        gSDKeysOurs = \(MSBDSceneDeskKeysGiven\)\{ \{ 0 \} \};\n//' ../statusbar/SceneDesktop.h > "$W/marks.h"
if cmp -s ../statusbar/SceneDesktop.h "$W/marks.h" || ! keysrun "$W/marks" "$W/marks.h" 2>&1 | grep -q '^test-scenedeskkeys: .* [1-9][0-9]* failed$'; then echo "FAIL  made to fail: mark-left-behind is not caught"; fails=$((fails+1)); else echo "PASS  made to fail: mark-left-behind"; fi
perl -pe 's/ \|\| SDPanelTakesKeys\(\) \|\| gOverlay/ || gOverlay/' ../statusbar/SceneDesktop.h > "$W/front.h"
if cmp -s ../statusbar/SceneDesktop.h "$W/front.h" || ! keysrun "$W/front" "$W/front.h" 2>&1 | grep -q '^test-scenedeskkeys: .* [1-9][0-9]* failed$'; then echo "FAIL  made to fail: the window behind takes Esc is not caught"; fails=$((fails+1)); else echo "PASS  made to fail: the window behind takes Esc"; fi
for m in 'escape-left-to-iPadOS:s/ \|\| SDEscapes\(event\)\)\);/));/' 'escape-only-with-the-desktop-in-use:s/ else if \(SDEscapes\(event\)\) return;/ else if (0 && SDEscapes(event)) return;/' 'escape-down-only:s/^    if \(SDEventUp\(event\)\) return was;\n/    (void)was; if (SDEventUp(event)) return NO;\n/' 'escape-kept-from-the-app:s/^    return held;$/    return YES;/'; do   # (752)
  perl -pe "${m#*:}" ../statusbar/SceneDesktop.h > "$W/esc.h"
  if cmp -s ../statusbar/SceneDesktop.h "$W/esc.h" || ! keysrun "$W/${m%%:*}" "$W/esc.h" 2>&1 | grep -q '^test-scenedeskkeys: .* [1-9][0-9]* failed$'; then echo "FAIL  made to fail: ${m%%:*} is not caught"; fails=$((fails+1)); else echo "PASS  made to fail: ${m%%:*}"; fi
done
if [ "$(grep -c 'kSceneDesk || SDPanelTakesKeys() || gOverlay || gSDCovered' ../statusbar/SceneDesktop.h)" = 2 ]; then echo "PASS  a key that comes as a press asks the same"; else echo "FAIL  a key that comes as a press asks the same"; fails=$((fails+1)); fi
# a note there used by VoiceOver, with the shipped code from the note's view to the display's next look
noterun() {   # <dir> <SceneDesktop.h> <MSBDDesktopDisplay.h>
  mkdir -p "$1/tools"; ln -s "$PWD/../common" "$1/common"; cp test-scenedesknote.m "$1/tools/"
  fn "$2" 'static BOOL SDDeskTake(' > "$1/tools/scenedesknote-desk.inc"; fn "$3" 'static BOOL MSBDDisplayDesktopNoteActivate(' > "$1/tools/scenedesknote-use.inc"
  awk '/^@implementation DMNoteView/{c=1} c && /^- \(BOOL\)accessibilityActivate/{f=1} f{print} f && /\}[ \t]*(\/\/.*)?$/ && (/^}/ || /^- /){exit}' ../statusbar/MSBDDesktopNotes.m > "$1/tools/scenedesknote-view.inc"
  grep -E '^    if \(gSDActive == kMSBDSDActiveApps && MSBDDisplayDesktopTyping\(\)\)' "$2" > "$1/tools/scenedesknote-look.inc"
  "${CC[@]}" -fobjc-arc -framework Foundation -o "$1/t" "$1/tools/test-scenedesknote.m" && "$1/t"
}
noterun "$W/note" ../statusbar/SceneDesktop.h ../statusbar/MSBDDesktopDisplay.h || { echo "FAIL  a note there used by VoiceOver"; fails=$((fails+1)); }
notemut() {   # <name> <perl substitution on SceneDesktop.h> <perl substitution on MSBDDesktopDisplay.h>
  perl -0pe "$2" ../statusbar/SceneDesktop.h > "$W/n1.h"; perl -0pe "$3" ../statusbar/MSBDDesktopDisplay.h > "$W/n2.h"
  if { cmp -s ../statusbar/SceneDesktop.h "$W/n1.h" && cmp -s ../statusbar/MSBDDesktopDisplay.h "$W/n2.h"; } || ! noterun "$W/note-$1" "$W/n1.h" "$W/n2.h" 2>&1 | grep -q '^test-scenedesknote: .* [1-9][0-9]* failed$'; then echo "FAIL  made to fail: $1 is not caught"; fails=$((fails+1)); else echo "PASS  made to fail: $1"; fi
}
notemut note-closes-again '' 's/return MSBDDeskTake\(\@"a note there was used by an assistive feature"\) && /MSBDDeskTake(\@""); gSDActive = 0; return /'
notemut note-typed-in-while-locked 's/(static BOOL SDDeskTake\(NSString \*why\) \{[^\n]*\n[^\n]*) \|\| SDLocked\(\)/$1/' ''
notemut anybodys-note-takes-the-keys '' 's/ \|\| dd->_notes\.views\[\(\(DMNoteView \*\)v\)\.noteId \?: \@""\] != v \|\| !v\.window\) return NO;/) return NO;/'
sites() {   # $1: a copy of the files
  local d=$1 bad=0 B
  site() { if [ "$2" = 0 ]; then [ -n "$QUIET" ] || echo "PASS  site: $1"; else [ -n "$QUIET" ] || echo "FAIL  site: $1"; bad=1; fi; }
  has() { printf '%s\n' "$B" | grep -qF -- "$1"; }
  before() { printf '%s\n' "$B" | awk -v a="$1" -v b="$2" 'index($0,a) && !x {x=NR; xc=index($0,a)} index($0,b) && !y {y=NR; yc=index($0,b)} END {exit !(x && y && (x < y || (x == y && xc < yc)))}'; }
  local S=$d/SceneDesktop.h N=$d/MSBDNativeWindowFinder.m I=$d/MSBDInputRouter.x R=$d/MSBDDisplayRegistry.m P=$d/DisplayPrefs.h D=$d/MSBDDesktopDisplay.h L=$d/FocusLock.h
  # one table, two displays
  [ "$(grep -c '^static const MSBDDeskDisplay kSceneDesk = {' "$S")" = 1 ] && [ "$(grep -c '^static const MSBDDeskDisplay kExt15Desk = {' "$d/Ext15OwnWindows.h")" = 1 ]; site "one table, filled in by the iPadOS 15 desktop and by Stage Manager's" $?
  ! grep -nE '(MSBExt15OwnWindow|MSBExt15Desk|MSBExt15IsTVView|MSBExt15AskedOnTV|gTVRoot|gTVWindow)' "$d/MSBDDesktopDisplay.h" "$d/MSBDNativeWindowDisplay.h" | grep -v '^[^:]*:[0-9]*: *//' | grep -q .; site "the shared files name neither of the two" $?
  [ "$(grep -c '^#include "SceneDesktop.h"' "$R")" = 1 ] && ! grep -qE 'addSubview:|setFrame:.*[Ss]witcher|insertSubview:' <(grep -iE 'switcher|stage' "$S"); site "nothing of ours goes into the stage or into SpringBoard's windows" $?
  # the engine: one table, asked nowhere beside it
  B=$(awk '/^\/\/ ---- the engine on that display ----$/{f=1} /^\/\/ ---- its windows ----$/{f=0} f' "$S"); has '{ "Stage Manager", SDStageRuns, SDAreaOf, SDSwitcherTakes, SDStageFronts, SDSwitcherUp, SDStageUsed };' && has 'return DMSMEngine();' && has '@[DMSMFrontWindowKey() ?: @""]' && has 'DMBarFrontSwitcherOn(s, &env, &stage) && env == 2;' \
    && has 'DMSMUsableAreaForIdentity(identity, NULL)' && has 'DMBarFrontInUseUser(identity, why);' \
    && ! awk '/^\/\/ ---- the engine on that display ----$/{f=1} /^\/\/ ---- its windows ----$/{f=0} !f' "$S" | grep -vE '^ *//' | grep -qE 'DMSMEngine\(|DMActiveEngine\(|DMSMFrontWindowKey|DMBarFrontInUse|DMBarFrontSwitcherOn|DMSMUsableAreaForIdentity|DMSMIdentityOfScreen'; site "the engine there answers in one table, and nothing else in the file asks an engine" $?
  has '{ "Zetsu", SDZetsuRuns, SDAreaOf, SDSwitcherTakes, SDZetsuFronts, SDSwitcherUp, NULL };' && has 'return DMActiveEngine() == DMEngineZetsu;' && has '@[SDSwitcherShows(s), SDSwitcherShows([UIScreen mainScreen]), DMTopStageBundle() ?: @""]' && has '&& env == 3 ? DMSMNewestKeyIn(shown)' && ! has 'DMFrontApp' && ! has 'DMActiveApp' \
    && has 'kSDEngines[] = { &kSDStageManager, &kSDZetsu };' && grep -qF 'if (gSDEngine->used) gSDEngine->used(s, why);' "$S" && grep -qF 'c.deskEngine = MSBDDispDeskEngine(c.osMajor, c.smEngine, DMActiveEngine() == DMEngineZetsu);' "$R"; site "Zetsu answers too: the app each screen shows by its own switcher, its top window, never SpringBoard's front app; the switch is offered with the same engines" $?
  B=$(fn "$S" 'MSBD_INTERNAL void MSBDSceneDeskSync('); before 'const SDEngine *engine = SDEngineNow();' 'MSBDSceneDeskWanted(&f)' && has '&& gSDEngine == engine) {' && has 'SDUp(want, engine, why);' && B=$(fn "$S" 'static void SDDown(') && has 'gSDEngine = NULL;'; site "another engine: that desktop goes and comes up with the new one's answers" $?
  grep -qF 'MSBDSceneDeskSoon(@"the engine changed"); });' "$d/MSBDWindowCore.x"; site "an engine that is known only later (a quick respring, its own late start) brings that desktop up by itself" $?
  # nothing without a display
  B=$(fn "$S" 'static void SDUp('); before 'SDLayer(@"desktop"' 'gMSBDDeskOn = &kSceneDesk;' && before 'gMSBDDeskOn = &kSceneDesk;' 'SDHookKeys();' && [ "$(grep -c 'SDHookKeys();' "$S")" = 1 ] && [ "$(grep -c 'gMSBDDeskOn = &kSceneDesk;' "$S")" = 1 ] \
    && ! grep -qE 'NSTimer|CADisplayLink|dispatch_source_create|addObserver' "$S"; site "no window, no hook and no timer of its own before a display asks for it" $?
  B=$(fn "$S" 'MSBD_INTERNAL void MSBDSceneDeskSync('); before 'if (os < 16) return;' 'DMDispScreens()' && has '.skipped = SDSkipped()' && has 'DMDispBool(s, "msb", "desktopIcons", NO)' && has 'MSBDSceneDeskWanted(&f)'; site "it asks the rule, with the display's own switch and the crash guard" $?
  [ "$(grep -c '^ .*MSBD_DISP_DESK_SYNC(why);' "$P")" = 2 ] && [ "$(grep -c '^ .*MSBD_DISP_DESK_SOON(@' "$P")" -ge 1 ]; site "a display that comes or goes and a changed setting are where it is asked" $?
  grep -qF 'if (DM_DISPDESK) MSBDSceneDeskTick();' "$d/StatusBar.x"; site "the tick reads one pointer while there is none" $?
  # given back
  B=$(fn "$S" 'static void SDDown('); before 'MSBDSceneDeskPressUp(&gSDPress, 1)' 'MSBDDisplayWinsToIPad(why);' && before 'MSBDDisplayWinsToIPad(why);' 'MSBDDisplayDesktopDown(why);' && has 'SDKeys(NO);' && before 'MSBDDisplayDesktopDown(why);' 'gMSBDDeskOn = NULL;' && has 'w.hidden = YES;'
  site "the display goes: a drag ends, our windows go to the iPad, the keyboard is given back, no window stays" $?
  B=$(fn "$S" 'MSBD_INTERNAL void MSBDSceneDeskTick('); has 'if (cover) SDStepBack(' && has 'SDStepBack(@"the iPad locked")' && has 'MSBDSceneDeskAppCame(' && before 'if (++n % 5) return;' 'SDLocked()'; site "the App Switcher, a lock and an app that comes to the front put ours back" $?
  # touches
  B=$(fn "$S" 'static void SDPressBegan('); before '_UISystemGestureWindow' 'gSDAskedAt = MSBDSceneDeskAsks(place)' && before 'place == kMSBDSDPlaceApp) { SDStepBack(' 'MSBDDisplayDesktopMenu(' && before 'MSBDDisplayWinStepBack(@"a click on the display' 'SDSetActive(kMSBDSDActiveDesktop' \
    && before 'SDSetActive(kMSBDSDActiveDesktop' 'SDKeys(YES);' && before 'SDKeys(YES);' 'MSBDSceneDeskPressDown('; site "a press: an app's is the app's, a window's is UIKit's, the desktop's makes it the active thing with the keyboard" $?
  B=$(fn "$N" '__attribute__((noinline)) static void DMNativeTouchBegan(UITouch *t) {'); before 'DMNativeTouchElsewhere(t); return;' 'hitTest' || before 'DMNativeTouchElsewhere(t); return;' 'DMNativeSetActive('; site "a touch on another display never goes to the iPad's own windows" $?
  grep -qF 'if (DM_DISPDESK && event.type == UIEventTypeTouches) MSBDSceneDeskEvent(event);' "$I" && grep -qF 'if (DM_DISPDESK && h && event && MSBDSceneDeskUnderStage(me, h)) return nil;' "$I"; site "SpringBoard's touches come by, and the stage's empty ground lets them through" $?
  B=$(fn "$S" 'MSBD_INTERNAL BOOL MSBDSceneDeskUnderStage('); has '!gSDCovered' && has '!SDStageTakes(hit)' && has 'switcher.windowScene.screen == s'; site "... only on that display, never over an app's window, never in the App Switcher" $?
  B=$(fn "$I" 'static BOOL DMSceneDeskScrollIsOurs('); [ -n "$B" ] && has 'MSBDSceneDeskScrollAt(' && grep -qF 'named.screen != layer.screen' "$I"; site "a scroll there is ours only over a window of ours, and never the iPad's Finder's" $?
  # keys
  B=$(fn "$S" 'static void SDHookKeys('); before 'isEqualToString:@"v@:@"]' 'MSHookMessageEx(' && B=$(fn "$S" '__attribute__((noinline)) static BOOL SDKeyEvent(') && has '!gSDLock' && has 'gOverlay' && has 'SDLocked()' && B=$(fn "$S" 'static void h_SDHandleKey(') && has 'o_SDHandleKey(self, _cmd, event);'
  site "keys are taken only while SpringBoard has the keyboard for that display, no menu is open and nothing is locked" $?
  B=$(fn "$S" 'static void SDKeys('); has 'SDLocked()' && has 'gSDLock = SDKeyLock(' && has 'MSBDFocusUnlock(l)' && has 'MSBDCoreDesktopYieldKeys()'; site "one place has the keys" $?
  B=$(fn "$S" 'static id SDKeyLock('); has 'DMSceneLayerSceneOf([UIScreen mainScreen])' && has 'return MSBDFocusLockOnDisplay(gSDScene, ipad, why, how);' && grep -qF '.keyLock = SDKeyLock' "$S" && ! grep -vE '^ *//|msb-tvkeys-old' "$S" | grep -q 'MSBDFocusLock(' \
    && grep -qF 'MSBDDeskKeyLocks() ? MSBDDeskKeyLock(why, &how) : MSBDFocusLock(dd.window.windowScene' "$D"; site "the keys are asked for by that display's table, for the desktop and for what is typed in there (else they go to the app behind)" $?
  B=$(fn "$L" '__attribute__((unused)) static id MSBDFocusLockOnDisplay('); before 'if (!MSBDFocusLocksByDisplay()) return MSBDFocusLock(ipad, why, how);' 'MSBDFocusLock(display, why, how)' && has "MSBDFocusLock(ipad, [why stringByAppendingString:" && has '@[there, here]' \
    && B=$(fn "$L" '__attribute__((unused)) static void MSBDFocusUnlock(') && has 'for (id l in (NSArray *)lock) MSBDFocusUnlock(l);'; site "16 and 17: a lock on that display's scene and one on the iPad's, with reasons of their own, both given back; 18: the iPad's scene" $?
  B=$(fn "$S" '__attribute__((noinline)) static BOOL SDTypes('); before 'if (SDEventUp(event)) { BOOL was' 'if (!gSDLock ||' && before 'if (!MSBDSceneDeskKeyTypes(&k)) return NO;' 'MSBDSceneDeskKeyGive(&gSDKeysGiven, code, 1);' && has 'gOverlay' && has 'SDLocked()' && before 'if (!MSBDSceneDeskKeyTypes(&k)) return NO;' 'k.uikit = gOverlay ? kMSBDSDUIKitAll : SDUIKitTypes(field);' && has 'field.markedTextRange != nil' \
    && B=$(fn "$S" 'static int SDUIKitTypes(') && has 'if (!gSDLockByDisplay || !w) return kMSBDSDUIKitNo;' && has 'return SDKeyWindowIs(w) ? kMSBDSDUIKitAll : SDKeyboardDelegate() == field ? kMSBDSDUIKitText : kMSBDSDUIKitNo;' && B=$(fn "$S" 'static void h_SDHandleKey(') && has 'ours = nowhere || (!typed && (SDKeyEvent(event) || SDEscapes(event)));'; site "iPadOS types only where the field's window is UIKit's key window or its keyboard has that field, and a key is typed by one of the two, never by both" $?
  B=$(fn "$I" '- (void)pressesBegan:(NSSet<UIPress *> *)presses withEvent:(UIPressesEvent *)event {'); before 'if (!MSBDSceneDeskPressTyped(p)) continue;' '[gDesktop dm_hasKeys]' && before 'if (!MSBDSceneDeskPressTyped(p)) continue;' 'DMNativeHandlePress(p)'; site "a key typed there is no key for the iPad's desktop or windows" $?
  B=$(fn "$D" '- (void)dm_endRename:(BOOL)commit {'); has '[left isEqualToString:_ddExt' && ! has '_ddStem.length' && B=$(fn "$D" '- (BOOL)dd_key:') && before '_ddStem = [now substringToIndex:' 'if (all) {'; site "a name iPadOS typed there is the name that is kept, and an empty one never" $?
  B=$(fn "$S" 'static void h_SDHandleKey('); before 'gSDKeyEvents = YES;' 'SDKeyEvent(event)' && B=$(fn "$S" 'MSBD_INTERNAL BOOL MSBDSceneDeskPressKey(') && has '|| gSDKeyEvents ||' && ! grep -qF '|| o_SDHandleKey ||' "$S"; site "a key that comes as a press is taken too, and none twice" $?
  # nothing stays behind, nothing of another field's (the reader's list, 521)
  B=$(fn "$S" 'static void SDKeysAsked('); before 'if (!take && MSBDDisplayDesktopTyping()) MSBDDisplayDesktopClick(CGPointZero, 0, NO);' 'SDKeys(take);' && B=$(fn "$S" 'static void SDStepBack(') && has '!gSDLock && !MSBDDisplayDesktopTyping()) return;' \
    && B=$(fn "$S" 'MSBD_INTERNAL void MSBDSceneDeskTick(') && before 'if (gSDActive == kMSBDSDActiveApps && MSBDDisplayDesktopTyping()) MSBDDisplayDesktopClick(CGPointZero, 0, NO);' 'if (++n % 5) return;'; site "an app that comes forward, by Command-Tab too, ends what is typed in on the desktop: no lock of the typing stays" $?
  B=$(fn "$S" 'static UIResponder *SDOthersField('); has 'w == gSDDeskWin || w == gSDWinsWin' && has 'w.windowScene.screen != gSDScreen' && has '!w.isKeyWindow' && has '@protocol(UITextInput)' && B=$(fn "$S" 'static BOOL SDOthersTyping(') && before 'MSBDDisplayDesktopClick(CGPointZero, 0, NO);' 'if (!w.isKeyWindow) [w makeKeyWindow];' \
    && B=$(fn "$S" '__attribute__((noinline)) static BOOL SDKeyEvent(') && has 'SDOthersTyping()) return NO;' && B=$(fn "$S" '__attribute__((noinline)) static BOOL SDTypes(') && before 'SDOthersTyping()) return NO;' 'SDUIKitTypes(field)' \
    && B=$(fn "$S" 'MSBD_INTERNAL BOOL MSBDSceneDeskPressKey(') && has 'SDOthersTyping()) return NO;' && B=$(fn "$S" 'static void SDPressBegan(') && before '[SDOthersField(NULL) resignFirstResponder];' 'SDSetActive(kMSBDSDActiveDesktop'; site "a search in that display's Dock has its own keys: none works the desktop or goes into a note, until our desktop is clicked" $?
  B=$(fn "$I" 'static void DMSceneDeskIconTapped('); has 'MSBDSceneDeskBarOurs(nil)) return;' && has 'MSBDNativeStepBack(' && B=$(fn "$I" 'static void DMIconTap17(') && has 'DMSceneDeskIconTapped(self);' && B=$(fn "$I" '- (void)_handleTap {') && has 'DMSceneDeskIconTapped(self);'; site "the Dock icon of the app already in front there gives it the keys" $?
  grep -qF '.take = SDDeskTake,' "$S" && grep -qF '.take = XDeskTake,' "$d/Ext15OwnWindows.h" && B=$(fn "$S" 'static BOOL SDDeskTake(') && before 'SDSetActive(kMSBDSDActiveDesktop' 'SDKeys(YES);' && has 'SDOthersField(NULL) resignFirstResponder'; site "both displays' desktops can be used without a click" $?
  B=$(fn "$S" '__attribute__((noinline)) static BOOL SDTypes('); before 'DMExternalScreenOf(gOverlay) != gSDScreen || [field isDescendantOfView:gOverlay]' 'if (gOverlay) { *nowhere = YES; return NO; }' && before 'if (!MSBDSceneDeskKeyTypes(&k)) return NO;' '*nowhere = YES;' && has '.marked = !gOverlay && field.markedTextRange != nil' \
    && before '*nowhere = YES;' 'MSBDSceneDeskKeyGive(&gSDKeysGiven, code, 1);'; site "nothing is typed behind an open menu; a dialog's own field and Esc keep their keys" $?
  [ "$(grep -c 'gSDKeysGiven = ' "$S")" = 0 ]; site "a key held across a click still gets its way up" $?
  B=$(fn "$S" '__attribute__((noinline)) static BOOL SDKeyEvent('); before 'if (up && !was) return NO;' 'MSBDDisplayKeyEvent(' && has 'SDAppListUp() ||' && has 'MSBDSceneDeskKeyGive(&gSDKeysOurs, code, ours && !up);' && B=$(fn "$S" '__attribute__((noinline)) static BOOL SDTypes(') && has 'SDAppListUp() ||' \
    && B=$(fn "$S" 'static BOOL SDAppListUp(') && has '@"SBCommandTabWindow"' && has 'w.isKeyWindow'; site "Command let go picks the app of Command-Tab: a way up is ours only when its way down was, and its list has the keys while it is up" $?
  B=$(fn "$S" 'MSBD_INTERNAL void MSBDSceneDeskTick('); has 'else if (MSBDDisplayDesktopTyping()) SDOthersTyping();'; site "another field's caret ends our typing before its first letter" $?
  B=$(fn "$S" 'static void h_SDHandleKey('); before 'if (gSDLock && SDLocked()) SDStepBack(' 'SDTypes(event'; site "locked: the first key already is nobody's note" $?
  B=$(fn "$S" 'MSBD_INTERNAL void MSBDSceneDeskTick('); has 'SDSiriUp()) SDStepBack(' && B=$(fn "$S" 'static BOOL SDSiriUp(') && before 'isEqualToString:@"B@:"]' 'objc_msgSend'; site "a request typed to Siri is Siri's" $?
  # a note typed in there, the wheel, the Dock
  B=$(fn "$D" '- (BOOL)dd_press:(CGPoint)p mods:(long)mods {'); before 'if (hit == 3) {' 'dd_editorPartAt:p' && before 'if (!part) return NO;' '_ddDrag = 4;' && B=$(fn "$D" '- (void)dd_dragCancel {') && before 'if (was == 4)' 'if (was == 1)' && B=$(fn "$D" '- (void)dd_release:(CGPoint)p {') && has 'if (was == 4) [self dd_editorDone];'
  site "the note typed in is moved by its bar and resized by its grips, a press in its text is not taken" $?
  B=$(fn "$D" '- (DMDesktopItemView *)dd_folderUnder:(CGPoint)p {'); has 'MSBDDeskDragOver([self dm_screen:p], NULL) != 2' && has '!it.package' && has 'indexOfObjectIdenticalTo:(DMDesktopItemView *)u] != NSNotFound' && B=$(fn "$D" '- (void)dd_release:(CGPoint)p {') \
    && before 'dd_folderUnder:p' '_ddDrag = 0;' && before 'MSBDDisplayWinTakeItems(' 'MSBDDisplayDropOntoFolder(' && B=$(fn "$D" '- (void)dd_dragCancel {') && ! has 'DropOntoFolder' && has 'dd_lightFolder:nil'
  site "icons let go on a folder's icon go into it: a plain folder, nothing over it, never one of those in hand; a cut-off drag moves nothing" $?
  B=$(fn "$I" 'static BOOL DMSceneDeskScrollIsOurs('); has '_UISystemGestureWindow' && has 'containsString:@"SwitcherWindow"' && before 'DMScrollAlsoToLayer(event, layer)' 'MSBDSceneDeskScrollAt('; site "the wheel over a window of ours behind an app is that window's too" $?
  B=$(fn "$d/MSBDStagePlacement.x" 'static CGFloat DMSMDockSeen('); has 'CGRectGetMaxY(r) <= H + 0.5' && has 'last = h;' && B=$(fn "$d/MSBDStagePlacement.x" 'MSBD_STAGE_MODULE_SHARED CGRect DMSMUsableAreaForIdentity(id identity, CGSize *screenOut) {') && before 'CGFloat dh = dock ?' 'if (!dock) { CGFloat seen = DMSMDockSeen(sc);'
  site "the free area ends at that display's Dock before an app has opened there" $?
  # what a shortcut is about
  [ "$(grep -c 'MSBDDisplayWinActiveNow()' "$I")" -ge 3 ] && grep -qF 'MSBDSceneDeskBarOurs(nil)' "$d/MSBDWindowState.x"; site "Command-Q, the tiling keys and the lights are about the window of ours that is active there, never the app behind" $?
  B=$(fn "$d/MSBDNativeWindowDisplay.h" 'MSBD_INTERNAL BOOL MSBDDisplayWinPlace('); before 'isEqualToString:@"previous"' 'DMLayoutFrameInArea(' && has 'MSBDWinNear(f, tile[1].CGRectValue)' && has 'if (!inTile) return YES;' && has '@[inTile ? tile[0] : [NSValue valueWithCGRect:w.frame], [NSValue valueWithCGRect:f]]' && has 'f = tile[0].CGRectValue;' && grep -qF 'a.kind == kMSBDWinKeyActPrevious ? @"previous"' "$I"; site "the key back to the size before a tile works for a window of ours there" $?
  B=$(fn "$d/MSBDDesktopDisplay.h" '- (BOOL)dd_key:'); before 'tv.selectedRange = NSMakeRange(0, text.length); return YES;' 'if (code == 41) { [self dm_noteEnd:' && has 'if (whole && (code == 42 || code == 76)) next = @"";' \
    && has 'code == 76 && _ddFresh' && has '_ddFresh = YES; tf.selectedTextRange'; site "Command-A takes all of a note or a name typed there, and the next key, Delete or forward Delete replaces it" $?
  B=$(fn "$d/MSBDNativeWindowDisplay.h" 'MSBD_INTERNAL BOOL MSBDDisplayWinKey('); before 'if (code == 76 && ti) {' 'if (printable) [field insertText:typed];'; site "forward Delete works in a field or a text of our window there" $?
  B=$(fn "$d/MSBDNativeWindowDisplay.h" 'static BOOL MSBDDisplayWinMinimize('); before 'w.hidden = YES;' '[w endEditing:YES];'; site "a window put away there keeps no typing" $?
  # the crash guard and the default
  grep -qF '#define MSBD_DISPDESK_PIECE "displayDesktop"' "$d/DisplayDesk.h" && grep -q '^target displayDesktop piece ' "$d/crashmap-rules.txt" && grep -qF 'sym MacStatusBarCore ^_*h_SDHandleKey$ transparent ext15' "$d/crashmap-rules.txt" \
    && grep -q '^file MacStatusBarCore .*SceneDesktop.*displayDesktop ext15$' "$d/crashmap-rules.txt" && grep -qF 'MSBDCoreDeskCrashSkipped(MSBD_DISPDESK_PIECE)' "$S" && grep -qF 'MSBDCoreDeskCrashSkipped(MSBD_DISPDESK_PIECE)' "$d/Ext15Desktop.m"; site "the crash guard: a piece of its own, read by both" $?
  grep -qF 'MSBD_DISP_TEXT_DEFAULT_OFF' "$d/DisplayRows.h" && grep -qF 'strcmp(key, "desktopIcons") == 0) { if (value) *value = 0; return 1; }' "$d/cDisplayPrefs.h"; site "off until switched on for that display" $?
  return $bad
}
FILES="SceneDesktop.h DisplayDesk.h Ext15OwnWindows.h Ext15Desktop.m MSBDDesktopDisplay.h MSBDNativeWindowDisplay.h MSBDNativeWindowFinder.m MSBDInputRouter.x MSBDDisplayRegistry.m MSBDWindowState.x MSBDWindowCore.x StatusBar.x DisplayPrefs.h MSBDStagePlacement.x"
set1() { mkdir -p "$1"; local f; for f in $FILES; do ln "$W/src/$f" "$1/$f"; done; ln "$W/src/crashmap-rules.txt" "$W/src/DisplayRows.h" "$W/src/FocusLock.h" "$W/src/cDisplayPrefs.h" "$1/"; }
mkdir "$W/src"; for f in $FILES; do cp "../statusbar/$f" "$W/src/" 2>/dev/null || { echo "FAIL  statusbar/$f is missing"; exit 1; }; done
cp crashmap-rules.txt ../common/DisplayRows.h ../common/FocusLock.h "$W/src/"; cp ../common/DisplayPrefs.h "$W/src/cDisplayPrefs.h"
set1 "$W/real"; QUIET=; sites "$W/real" || fails=$((fails+1))

mut() {   # <name> <file> <perl substitution>
  local d="$W/m-$1"; set1 "$d"; rm "${d:?}/$2"; perl -0pe "$3" "$W/src/$2" > "$d/$2"
  if cmp -s "$W/src/$2" "$d/$2"; then echo "FAIL  made to fail: $1 changed nothing"; fails=$((fails+1)); return; fi
  if (QUIET=1; sites "$d"); then echo "FAIL  made to fail: $1 is not caught"; fails=$((fails+1)); else echo "PASS  made to fail: $1"; fi
}
mut engine-asked-beside-the-table SceneDesktop.h 's/BOOL cover = gSDEngine->switcherUp\(s\);/long long env = 0; id stage = nil; BOOL cover = DMBarFrontSwitcherOn(s, &env, &stage) && env == 2;/'
mut zetsu-left-out SceneDesktop.h 's/ = \{ &kSDStageManager, &kSDZetsu \};/ = { &kSDStageManager };/'
mut zetsu-asks-the-front-app SceneDesktop.h 's/DMTopStageBundle\(\) \?: @""\]/[DMActiveApp() bundleIdentifier] ?: \@""]/'
mut late-engine-without-a-desktop MSBDWindowCore.x 's/ MSBDSceneDeskSoon\(\@"the engine changed"\);//'
mut old-engines-answers-kept SceneDesktop.h 's/ && gSDEngine == engine\) \{/) {/'
mut hook-before-a-display SceneDesktop.h 's/static BOOL SDSkipped\(void\)/static void SDEarly(void) { SDHookKeys(); }\nstatic BOOL SDSkipped(void)/'
mut windows-lost-with-the-display SceneDesktop.h 's/    MSBDDisplayWinsToIPad\(why\);\n//'
mut keyboard-kept SceneDesktop.h 's/(MSBDDisplayDesktopDown\(why\);\n)    SDKeys\(NO\);\n/$1/'
mut table-left-behind SceneDesktop.h 's/ gMSBDDeskOn = NULL;/ (void)0;/'
mut app-click-opens-our-menu SceneDesktop.h 's/    if \(place == kMSBDSDPlaceApp\) \{ SDStepBack\(\@"an app\x27s window there was clicked"\); return; \}\n//'
mut stage-lets-app-clicks-through SceneDesktop.h 's/ && !SDStageTakes\(hit\)//'
mut switcher-clicks-through SceneDesktop.h 's/ && !gSDCovered && !SDStageTakes/ && !SDStageTakes/'
mut keys-under-a-menu SceneDesktop.h 's/ \|\| gOverlay( \|\| gSDCovered \|\| SDLocked\(\) \|\| SDAppListUp\(\) \|\| SDOthersTyping\(\)\) return NO;   \/\/ \(a menu)/$1/'
mut keys-asked-on-the-ipad-only SceneDesktop.h 's/return MSBDFocusLockOnDisplay\(gSDScene, ipad, why, how\);/return MSBDFocusLock(ipad, why, how);/'
mut typing-asked-on-its-own-scene MSBDDesktopDisplay.h 's/MSBDDeskKeyLocks\(\) \? MSBDDeskKeyLock\(why, &how\) : //'
mut one-reason-for-two-scenes FocusLock.h 's/\[why stringByAppendingString:[^\]]*\]/why/'
mut one-lock-kept FocusLock.h 's/for \(id l in \(NSArray \*\)lock\) MSBDFocusUnlock\(l\);/MSBDFocusUnlock([lock firstObject]);/'
mut typed-into-another-window SceneDesktop.h 's/SDKeyboardDelegate\(\) == field \? kMSBDSDUIKitText : kMSBDSDUIKitNo/kMSBDSDUIKitText/'
mut typed-twice SceneDesktop.h 's/\(!typed && \(SDKeyEvent/((SDKeyEvent/'
mut key-never-let-go SceneDesktop.h 's/    if \(SDEventUp\(event\)\) \{ BOOL was[^\n]*\n//'
mut typed-key-acts-on-the-ipad MSBDInputRouter.x 's/        if \(!MSBDSceneDeskPressTyped\(p\)\) continue;/        continue;/'
mut typing-kept-by-command-tab SceneDesktop.h 's/    if \(!take && MSBDDisplayDesktopTyping\(\)\)[^\n]*\n//'
mut step-back-too-early SceneDesktop.h 's/ && !gSDLock && !MSBDDisplayDesktopTyping\(\)\) return;/ && !gSDLock) return;/'
mut no-net-under-the-typing SceneDesktop.h 's/    if \(gSDActive == kMSBDSDActiveApps && MSBDDisplayDesktopTyping\(\)\)[^\n]*\n//'
mut search-works-the-desktop SceneDesktop.h 's/ \|\| SDAppListUp\(\) \|\| SDOthersTyping\(\)\) return NO;(   \/\/ \(a menu)/ || SDAppListUp()) return NO;$1/'
mut search-typed-into-the-note SceneDesktop.h 's/ \|\| SDOthersTyping\(\)\) return NO;(\n    UIView<UITextInput>)/) return NO;$1/'
mut search-press-works-the-desktop SceneDesktop.h 's/ \|\| SDOthersTyping\(\)\) return NO;(\n    CFTimeInterval)/) return NO;$1/'
mut note-left-beside-the-search SceneDesktop.h 's/(if \(!SDOthersField\(&w\)\) return NO;\n)[^\n]*\n/$1/'
mut ipads-caret-counts SceneDesktop.h 's/ \|\| w\.windowScene\.screen != gSDScreen//'
mut search-keeps-the-keys SceneDesktop.h 's/    \[SDOthersField\(NULL\) resignFirstResponder\];[^\n]*\n//'
mut search-letters-lost SceneDesktop.h 's/ if \(!w\.isKeyWindow\) \[w makeKeyWindow\]; \}/ }/'
mut first-search-letter-lost SceneDesktop.h 's/    else if \(MSBDDisplayDesktopTyping\(\)\) SDOthersTyping\(\);[^\n]*\n//'
mut command-tab-left-open SceneDesktop.h 's/    if \(up && !was\) return NO;[^\n]*\n//'
mut app-list-robbed SceneDesktop.h 's/ \|\| SDAppListUp\(\)//g'
mut front-apps-icon-dead MSBDInputRouter.x 's/(_handleTap \{\n)    DMSceneDeskIconTapped\(self\);\n/$1/'
mut front-apps-icon-dead-on-17 MSBDInputRouter.x 's/(long long flags\) \{\n)    DMSceneDeskIconTapped\(self\);\n/$1/'
mut typed-behind-a-menu SceneDesktop.h 's/    if \(gOverlay\) \{ \*nowhere = YES; return NO; \}[^\n]*\n//'
mut dialog-field-dead SceneDesktop.h 's/ \|\| \[field isDescendantOfView:gOverlay\]//'
mut held-key-forgotten SceneDesktop.h 's/( gSDLockByDisplay = gSDLock && MSBDFocusLocksByDisplay\(\);)/$1 gSDKeysGiven = (MSBDSceneDeskKeysGiven){ { 0 } };/'
mut passcode-into-the-note SceneDesktop.h 's/    if \(gSDLock && SDLocked\(\)\) SDStepBack[^\n]*\n//'
mut siri-passed-over SceneDesktop.h 's/    if \(gSDActive != kMSBDSDActiveApps && SDSiriUp\(\)\)[^\n]*\n//'
mut empty-name-kept MSBDDesktopDisplay.h 's/ \|\| \[left isEqualToString:_ddExt \?: \@""\]//'
mut press-never-looked-at SceneDesktop.h 's/\|\| gSDKeyEvents \|\|/|| o_SDHandleKey ||/'
mut drop-through-a-window MSBDDesktopDisplay.h 's/ \|\| MSBDDeskDragOver\(\[self dm_screen:p\], NULL\) != 2\) return nil;/) return nil;/'
mut drop-into-itself MSBDDesktopDisplay.h 's/ \|\| \[_dragViews indexOfObjectIdenticalTo:\(DMDesktopItemView \*\)u\] != NSNotFound\) continue;/) continue;/'
mut note-bar-dead MSBDDesktopDisplay.h 's/        if \(!part\) return NO;\n/        return NO;\n/'
mut wheel-behind-an-app MSBDInputRouter.x 's/ && !\[to containsString:\@"SwitcherWindow"\]//'
mut previous-size-swallowed MSBDInputRouter.x 's/a\.kind == kMSBDWinKeyActPrevious \? \@"previous" : //'
mut previous-size-of-a-tile MSBDNativeWindowDisplay.h 's/\@\[inTile \? tile\[0\] : /\@[/'
mut select-all-ignored MSBDDesktopDisplay.h 's/        if \(all\) \{ if \(down\) tv\.selectedRange[^\n]*\n//'
mut forward-delete-ignored MSBDNativeWindowDisplay.h 's/if \(code == 76 && ti\) \{/if (0) {/'
mut typing-kept-when-put-away MSBDNativeWindowDisplay.h 's/        \[w endEditing:YES\];   \/\/ \(a text in it[^\n]*\n//'
mut dock-guessed MSBDStagePlacement.x 's/if \(!dock\) \{ CGFloat seen = DMSMDockSeen\(sc\);/if (0) { CGFloat seen = 0;/'
mut key-hook-unchecked SceneDesktop.h 's/if \(m && \[MSBDFocusBareTypes\(m\) isEqualToString:\@"v\@:\@"\]\)/if (m)/'
mut lock-forgotten SceneDesktop.h 's/ SDStepBack\(\@"the iPad locked"\);//'
mut on-by-default SceneDesktop.h 's/"desktopIcons", NO\)/"desktopIcons", YES)/'
mut touch-on-the-ipads-windows MSBDNativeWindowFinder.m 's/\{ DMNativeTouchElsewhere\(t\); return; \}/{ DMNativeTouchElsewhere(t); }/'
mut crash-guard-not-read SceneDesktop.h 's/MSBDCoreDeskCrashSkipped\(MSBD_DISPDESK_PIECE\)/NO/'
mut shared-file-names-one MSBDNativeWindowDisplay.h 's/\n(static )/\nstatic UIView *(*x)(void) = MSBExt15OwnWindowHolder;\n$1/'
[ "$fails" = 0 ] || { echo "FAIL  $fails part(s)"; exit 1; }
echo "PASS  test-scenedesktop"
