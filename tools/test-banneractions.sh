#!/bin/bash
# test-banneractions.sh: the button at the right end of a Mac banner (1.9.6): the rules (common/BannerActions.h, test-banneractions.m), the places in
# statusbar/MSBDControlCenterToday.x that use them, then made-to-fail copies of both; each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
H=../common/BannerActions.h; C=../statusbar/MSBDControlCenterToday.x; rc=0
rules() {   # $1 the header, $2 a name for the program
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation "-DBANNERACTIONS_H=\"$1\"" -o "$W/$2" test-banneractions.m 2> "$W/$2.log" || { echo "FAIL  does not compile"; cat "$W/$2.log"; return 2; }
  "$W/$2"
}
m() { awk -v h="$2" '!on && index($0, h) == 1 { on = 1 } on { print; if ($0 == "}") exit }' "$1"; }
sites() {   # $1 = MSBDControlCenterToday.x
  local C=$1 B bad=0
  site() { if [ "$2" = 0 ]; then [ -n "$LOUD" ] && echo "PASS  $1"; else [ -n "$LOUD" ] && echo "FAIL  $1"; bad=1; fi; }
  has() { grep -qF -- "$1" <<< "$B"; }
  before() { local a b; a=$(grep -nF -- "$1" <<< "$B" | head -1 | cut -d: -f1); b=$(grep -nF -- "$2" <<< "$B" | head -1 | cut -d: -f1); [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; }
  sed -n '/^@implementation DMBannerHelper$/,/^@end$/p' "$C" > "$W/helper"
  sed -n '/^static void DMCCTScreenOff(void) {$/,/^}/p;/===== Mac-style notification banners/,$p' "$C" > "$W/part"; C=$W/part   # (the banners only: the whole file for each row took too long)
  ! grep -qF '_presentLongLookForScrollAnimated:completion:")' "$C"; site "the larger view is never asked for without its menu (the cause of 1.9.5's Options button)" $?
  B=$(m "$W/helper" '- (NSArray *)actions {'); has '@"staticContentProvider"), @"currentActions")'; site "the actions are the notification's own, in iPadOS's order" $?
  B=$(m "$W/helper" '- (void)refreshButton {'); has 'BOOL shown = [self contentShown];' && has 'NSArray *actions = shown ? [self actions] : @[];'; site "a hidden preview: its actions are not even read for the button" $?
  B=$(m "$W/helper" '- (void)run:(id)action {'); before '![self contentShown]' 'DMBannerTextInput(action)' && has 'contentProvider:performAction:animated:'; site "an action runs only while the text is shown, through iPadOS's own call; a text one opens the field" $?
  B=$(m "$W/helper" '- (void)send {'); before '![self contentShown]' 'objc_msgSend' && has '@{ key: text }' && ! grep -E 'DMLog\(.*(text|field)\b[^s]' <<< "$B" | grep -qv 'its text is hidden'; site "what is typed is sent as typed, never from under the lock" $?
  B=$(m "$W/helper" '- (void)endReply:(NSString *)why {'); has 'self.field.text = nil;' && has '[self giveKeys];' && has '[self hold:NO];' && has 'gDMBannerTyping = nil;'; site "the field's end gives back the keys and the banner, and drops what was typed" $?
  ! grep -E 'DMLog\(' "$W/helper" | grep -qE '%@.*(field\.text|\btext\b|@"title"|\bone\b|\bsection\b)[^.]*\]\)'; site "no typed text, name of an action or app in the log" $?
  B=$(m "$W/helper" '- (void)keys:(BOOL)on {'); has 'if (self.keysLock || (!self.replyBox && !DMHardwareKeyboardAttached())) return;'; site "a menu without a hardware keyboard: the front app keeps the focus" $?
  B=$(m "$C" 'static void DMCCTScreenOff(void) {'); before 'DMBannerScreenOff();' 'if (!gCCTTiles.count) return;'; site "the screen off ends the menu and the reply" $?
  B=$(m "$C" 'static void DMBannerScreenOff(void) {'); has '[gDMBannerTyping endAll:' && has '[gDMBannerMenuOf endAll:'; site "... both of them" $?
  B=$(sed -n '/^%hook SBBannerWindow$/,/^%end/p' "$C"); has 'UIWindow *typing = gDMBannerTyping.banner.window;' && has 'if (typing && typing == (UIWindow *)self) return YES;'; site "the banners' window takes the keys only while a reply is typed in it" $?
  B=$(sed -n '/^- (CGRect)_presentedFrameForViewController:/,/^}/p' "$C"); before 'if (!DMBannersOn() || !DMIsBannerFrame(vc, r, cb)) return r;' 'f.size.height += DMBannerReplyRoom(vc);'; site "a banner grows only for its own reply" $?
  B=$(sed -n '/^%hook NCNotificationShortLookViewController$/,/^%end/p' "$C"); [ "$(grep -c 'DMBannerKeeps(self)' <<< "$B")" = 3 ]; site "a click for its menu opens neither the app nor the larger view" $?
  B=$(sed -n '/^%hook NCNotificationShortLookView$/,/^%end/p' "$C"); has 'if (DM_EXT15 && MSBExt15IsTVView(v)) { h.optionsButton.hidden = YES;'; site "no such button on the iPadOS 15 display, as before" $?
  B=$(sed -n '/^@implementation DMBannerReplyField$/,/^@end$/p' "$C"); has '- (void)pressesBegan:(NSSet<UIPress *> *)presses withEvent:' && has 'UIKeyboardHIDUsageKeyboardEscape' && has '[super pressesBegan:presses withEvent:event];'; site "a hardware keyboard's Escape is taken as a press (its key command never comes in SpringBoard); every other key goes on" $?
  B=$(m "$C" '__attribute__((noinline)) static void DMBannerPress(UIEvent *e) {'); before 'if (!b || !((b & UIEventButtonMaskSecondary) || (e.modifierFlags & UIKeyModifierControl)) || !DMBannersOn()) return;' '[h secondaryAt:' && has 'DMBannerHelperAt(t.window, t, 0);' && has 'if (!(b & UIEventButtonMaskSecondary)) for (UIButton *b2 in @[h.closeButton, h.optionsButton])' && has 'if (!h || h.menu || h.replyBox) return;' && has 'isEqualToString:@"SBBannerWindow"'; site "the app's rows: a press with the secondary button, or Control, on a banner; never a finger's" $?
  B=$(sed -n '/^%hook SpringBoard$/,/^%end/p' "$C"); before 'DMBannerPress(event);' '%orig;'; site "... seen before iPadOS sees the click" $?
  B=$(m "$W/helper" '- (void)showButtons {'); has '!reply && self.kind != kMSBDBannerButtonNone ? 1 : 0;'; site "nothing to do: no button, and no name over the time" $?
  B=$(m "$W/helper" '- (void)widen:(UIView *)panel rows:(NSArray *)rows to:(CGFloat)w {'); has 'for (UIView *v in in.subviews)' && has 'g.size.width += w - was;'; site "a wider menu has wider rows: a long name is read whole" $?
  B=$(m "$W/helper" '- (void)grow {'); [ "$(grep -c '\[self card\];' <<< "$B")" = 2 ] && before '[self layoutReply];' '[self card];'; site "a banner that has grown gets its corners again, at once and at the end" $?
  B=$(m "$W/helper" '- (void)keysBack:(NSString *)why {'); before 'if (!MSBDBannerCanSend(self.field.text)) { [self endReply:why]; return; }' '[self.field resignFirstResponder];' && before '[self.field resignFirstResponder];' '[self giveKeys];' && ! has 'send'; site "a click elsewhere gives the keys back: words typed stay in the banner unsent, an empty field goes (587's 581-1)" $?
  B=$(m "$W/helper" '- (void)giveKeys {'); has '[self keys:NO];' && has '[back makeKeyWindow];'; site "... the focus lock and the window that had the keys" $?
  B=$(m "$C" '__attribute__((noinline)) static void DMBannerTouchElsewhere(UIEvent *e) {'); before 'if (!h) return;' 'for (UITouch *t in e.allTouches)' && has 'if (![h takes:t]) [h keysBack:'; site "... for any touch that is not the banner's or the keyboard's; nothing to do for a touch while no reply is open" $?
  B=$(sed -n '/^%hook SpringBoard$/,/^%end/p' "$C"); before 'DMBannerTouchElsewhere(event);' '%orig;'; site "... before the touch goes on to the app" $?
  B=$(m "$W/helper" '- (BOOL)takes:(UITouch *)t {'); before 'if (MSBDNativePointOnKeyboardOf(p, its)) return YES;' 'if (mine != its) return NO;' && before 'if (mine != its) return NO;' 'CGRectContainsPoint(r, p)'; site "... a key of the on-screen keyboard is no touch elsewhere, on whichever display it stands (706)" $?
  B=$(m "$C" 'static void DMBannerTick(void) {'); has 'MSBDCoreActiveApp()' && has 'MSBDCoreSpotlightShown()' && has 'MSBDMSW_DMMSWIsOpen() || MSBDCoreSwitcherVisible()' && has 'DMLockUp(DMSBManager("SBLockScreenManager")) || MSBDCoreCoverSheetShown() ? @"locked"' && has '!DMBannersOn()' && before '[gDMBannerTyping endAll:why]' '[h keysBack:' && has '    DMBannerTickStart();'; site "... Command-Tab, Spotlight, the App Switcher too; a lock or another style ends menu and reply" $?
  B=$(m "$W/helper" '- (void)reply:(id)action {'); has 'DMBannerTickStart();'; r1=$?; B=$(m "$W/helper" '- (void)openMenu:(NSArray *)rows under:(CGRect)at atPoint:(BOOL)point {'); [ $r1 = 0 ] && has 'DMBannerTickStart();' && has 'MSBDMenu_DMInstallOverlayEsc();'; site "... with a tick and an Esc of its own: Use Stock Status Bar has neither (669 F3)" $?
  B=$(m "$C" '__attribute__((noinline)) static void DMBannerTouchElsewhere(UIEvent *e) {'); has 't.type != UITouchTypeIndirect'; site "a scroll on a trackpad is no click elsewhere (F6)" $?
  grep -qF 'BOOL MSBDCC_DMBannerTyping(void) { return gDMBannerTyping.keysLock != nil; }' "$C" && grep -qF 'gDesktopFocusLock != nil || MSBDCC_DMBannerTyping(); }' ../statusbar/MSBDDesktopNotes.m; r1=$?; B=$(m "$W/helper" '- (void)takeKeys {'); [ $r1 = 0 ] && has 'MSBDKeyboardDockWatch();'; site "the docked keyboard is the banner's while one types in it: its first key does not close the reply (F2)" $?
  B=$(m "$W/helper" '- (void)keys:(BOOL)on {'); has 'MSBDFocusLockOnDisplay(there, mine,'; site "with a display of its own the keys are taken on both (F4)" $?
  before 'if (mine.screen && mine.screen != [UIScreen mainScreen]) { self.keysLock = MSBDFocusLockIn(mine,' 'MSBDFocusLockOnDisplay(there, mine,'; site "... a banner on that display: the iPad's scene is named as the iPad's, on 18 no other one counts (706)" $?
  B=$(m "$W/helper" '- (void)menuGone {'); has 'if (!self.replyBox && !self.picking) { [self keys:NO]; [self hold:NO]; }' && has '[ws picked];'; site "a picked row runs on a banner that is still held (F8)" $?
  B=$(m "$W/helper" '- (void)run:(id)action {'); before '[[self says] isEqualToString:self.said' 'DMBannerTextInput(action)' && has 'if (!DMBannerStays(action)) [self leaveSoon];'; r1=$?; B=$(m "$W/helper" '- (void)send {'); [ $r1 = 0 ] && before 'if (![now isEqualToString:self.said' 'objc_msgSend' && has '[self unlocked] == 0'; site "nothing goes to a notification that says something else by now, nor from a locked iPad (F7, F8)" $?
  B=$(m "$W/helper" '- (void)appRowsAt:(CGPoint)p {'); has '[self unlocked] == 0) return;'; site "nobody mutes an app of a locked iPad (F9)" $?
  L=../tools/crashmap-rules.txt; a=$(grep -nF 'sym MacStatusBarCore \$MacBanners\$SpringBoard\$sendEvent\$$ transparent' $L | cut -d: -f1); b=$(grep -nF 'sym MacStatusBarCore \$MacBanners\$ macBanners' $L | cut -d: -f1); [ -n "$a" ] && [ "$a" -lt "$b" ] && grep -qF 'DMBanner(Helper|Row|ReplyField|GoneView)' $L && ! sed -n '/===== Mac-style notification banners/,/===== end Mac-style/p' "$C" | grep -qE '^//[[:space:]]*-{4,}'; site "a crash of somebody else's under a touch is not the banners', one of theirs is (F1)" $?
  B=$(cat "$W/helper"); has '- (void)textFieldDidBeginEditing:(UITextField *)f { if (f == self.field && self.replyBox) [self takeKeys]; }' && has '- (void)textFieldDidEndEditing:(UITextField *)f { if (f == self.field && self.replyBox) [self giveKeys]; }'; site "a click into the field takes the keys again; another field's typing gives them back" $?
  B=$(sed -n '/^%hook NCNotificationShortLookView$/,/^%end/p' "$C"); has '[h corners];' && has '[h cornersSoon];'; site "one corner line from the start (16.7.7 gives the fill its own, larger corner)" $?
  B=$(m "$W/helper" '- (void)grow {'); before '[self live:[self platter] depth:0];' 'MSBAnimateSpring(' && B=$(m "$W/helper" '- (void)live:(UIView *)v depth:(int)depth {') && has 'DMBannerBool(s, @"isContentReplacedWithSnapshot") && MSBDFocusHas(s, set, @"v@:B")' && has '(s, set, NO);'; site "the fill is live again before the banner grows: iPadOS 17 stretches its still picture otherwise" $?
  return $bad
}
rules "$H" t || rc=1
LOUD=1 sites "$C" || rc=1
echo "-- made-to-fail copies (each must fail)"
k=0
broken() {   # $1 name, $2 H or C, $3 perl substitution
  local d="$W/m$((++k))" f=$H; [ "$2" = C ] && f=$C
  perl -0777 -pe "$3" "$f" > "$d.h"
  cmp -s "$d.h" "$f" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  if [ "$2" = C ]; then LOUD= sites "$d.h"; else rules "$d.h" "b$k" > "$d.out"; fi
  case $? in 0) echo "FAIL  not caught: $1"; rc=1;; 2) echo "FAIL  made-to-fail copy \"$1\" does not compile"; rc=1;; *) echo "PASS  caught: $1";; esac
}
broken "a hidden preview's actions on the button" H 's/    if \(!contentShown\) return kMSBDBannerButtonShow;\n//'
broken "no button without actions, as in the first 1.9.5.3" H 's/if \(actions <= 0\) return kMSBDBannerButtonShow;/if (actions <= 0) return moreToSee ? kMSBDBannerButtonShow : kMSBDBannerButtonNone;/'
broken "one action hidden behind Options" H 's/actions == 1 && !moreToSee/actions == 9 \&\& !moreToSee/'
broken "a photo behind one action with no way to it" H 's/actions == 1 && !moreToSee/actions == 1/'
broken "an action run at every click of a double one" H 's/return sinceRun >= 0\.0 && [^\n]*/return 0; }/'
broken "not known counts as unlocked" H 's/unlocked == 1\)/unlocked != 0)/'
broken "a locked app's actions shown" H 's/    if \(appLocked\) return 0;\n//'
broken "a tap while typing opens the app" H 's/menuOpen \|\| replyOpen \|\|/menuOpen ||/'
broken "never a click after the first secondary one" H 's/ && sinceSecondary < kMSBDBannerSecondaryGap//'
broken "the menu off the screen" H 's/if \(x > most\) x = most;/if (0 \&\& x > most) x = most;/'
broken "the menu not mirrored" H 's/rtl \? buttonMinX : buttonMaxX - menuW/buttonMaxX - menuW/'
broken "spaces sent" H 's/\[text stringByTrimmingCharactersInSet:\[NSCharacterSet whitespaceAndNewlineCharacterSet\]\]/text/'
broken "today counted as 24 hours" H 's/    return \[cal dateByAddingUnit[^\n]*/    (void)cal; return [now dateByAddingTimeInterval:86400.0];/'
broken "an app id that breaks the link" H 's/\[section stringByAddingPercentEncodingWithAllowedCharacters:ok\]/section/'
broken "the larger view without its menu again" C 's/presentLongLookAnimated:trigger:completion:"/_presentLongLookForScrollAnimated:completion:"/'
broken "a reply sent from under the lock" C 's/    if \(!\[self contentShown\] \|\| \[self unlocked\] == 0\) \{ \[self endReply:[^\n]*\n//'
broken "what was typed is kept" C 's/    self\.field\.text = nil;[^\n]*\n//'
broken "what is typed in the log" C 's/DMLog\(@"\[banner\] the reply is sent"\);/DMLog([NSString stringWithFormat:@"[banner] sent %\@", text]);/'
broken "the keys kept after a reply" C 's/(self\.replyAction = nil;\n)    \[self giveKeys\]; /$1    /'
broken "the reply stays when the screen goes off" C 's/    \[gDMBannerTyping endAll:\@"the screen went off"\];\n//'
broken "every banner takes the keys" C 's/if \(typing && typing == \(UIWindow \*\)self\) return YES;/return YES;/'
broken "a click for the menu opens the app" C 's/    if \(DMBannerKeeps\(self\)\) return;\n//'
broken "Escape only as a key command" C 's/\{ \[self dm_escape\]; return; \}\n    \[super pressesBegan/{ }\n    [super pressesBegan/; s/UIKeyboardHIDUsageKeyboardEscape && !\(p\.key/0 \&\& !(p.key/'
broken "a finger opens the app's rows" C 's/if \(!b \|\| !\(\(b & UIEventButtonMaskSecondary\) \|\| \(e\.modifierFlags & UIKeyModifierControl\)\)/if ((0 \&\& !b)/'
broken "the click goes to iPadOS first" C 's/(        DMBannerPress\(event\);\n    \}\n)(    %orig;\n)/$2$1/'
broken "a name over the time where nothing can be done" C 's/ && self\.kind != kMSBDBannerButtonNone \? 1 : 0;/ ? 1 : 0;/'
broken "the rows as narrow as before" C 's/g\.size\.width \+= w - was;//'
broken "the old corners after it has grown" C 's/        \[self card\];\n//'
broken "a click elsewhere leaves the keys with the reply" C 's/if \(!\[h takes:t\]\) \[h keysBack:/if (0 \&\& ![h takes:t]) [h keysBack:/; s/(        DMBannerTouchElsewhere\(event\);\n)//'
broken "a click elsewhere sends the words" C 's/    \[self\.field resignFirstResponder\];\n    \[self giveKeys\];/    [self send];\n    [self.field resignFirstResponder];\n    [self giveKeys];/'
broken "a key on the screen ends the typing" C 's/    if \(MSBDNativePointOnKeyboardOf\(p, its\)\) return YES;[^\n]*\n//'
broken "a key on the other display ends it" C 's/(    if \(MSBDNativePointOnKeyboardOf\(p, its\)\) return YES;[^\n]*\n)(    if \(mine != its\) return NO;\n)/$2$1/'
broken "a banner on another display: its scene in the iPad's place" C 's/    if \(mine\.screen && mine\.screen != \[UIScreen mainScreen\]\) \{ self\.keysLock[^\n]*\n//'
broken "a reply stays open under Notification Center" C 's/ \|\| MSBDCoreCoverSheetShown\(\) \? \@"locked"/ ? \@"locked"/'
broken "Command-Tab leaves the keys with the reply" C 's/    DMBannerTickStart\(\);\n    \[self typed\];/    [self typed];/'
broken "the field never takes the keys again" C 's/if \(f == self\.field && self\.replyBox\) \[self takeKeys\];/(void)f;/'
broken "two corner lines from the start" C 's/    \[h corners\]; \[h cornersSoon\];[^\n]*\n//'
broken "the still picture stretched" C 's/    \[self live:\[self platter\] depth:0\];\n//'
broken "a scroll closes the reply" C 's/ && t\.type != UITouchTypeIndirect//'
broken "the first key of a docked keyboard closes it" C 's/    MSBDKeyboardDockWatch\(\);[^\n]*\n//'
broken "the banner let go between the menu and its row" C 's/ && !self\.picking\) \{ \[self keys:NO\]/) { [self keys:NO]/'
broken "an answer to a notification that has changed" C 's/    if \(!\[now isEqualToString:self\.said/    if (0 \&\& ![now isEqualToString:self.said/'
broken "a reply stays open over the lock" C 's/DMLockUp\(DMSBManager\("SBLockScreenManager"\)\) \|\| MSBDCoreCoverSheetShown\(\) \? \@"locked" : !DMBannersOn/!DMBannersOn/'
broken "no Esc with the stock bar" C 's/    MSBDMenu_DMInstallOverlayEsc\(\);[^\n]*\n//'
broken "the Mac Switcher opens under the reply's keys" C 's/MSBDMSW_DMMSWIsOpen\(\) \|\| //'
[ $rc = 0 ] && echo "test-banneractions.sh: all pass" || echo "test-banneractions.sh: FAILED"
exit $rc
