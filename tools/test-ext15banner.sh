#!/bin/bash
# test-ext15banner.sh: banners on the display of the iPadOS 15 desktop: the Mac look and the Close button there, and which display a banner comes on.
# Looks at the places in statusbar/Ext15Desktop.m and MSBDControlCenterToday.x, then made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
E=../statusbar/Ext15Desktop.m; C=../statusbar/MSBDControlCenterToday.x; rc=0
fn() { awk -v h="$2" '!on && index($0, h) == 1 { on = 1 } on { print; if ($0 == "}") exit }' "$1"; }
before() { [ "$(printf '%s\n' "$1" | grep -nF -- "$2" | head -1 | cut -d: -f1)" -lt "$(printf '%s\n' "$1" | grep -nF -- "$3" | head -1 | cut -d: -f1)" ] 2>/dev/null; }
sites() {   # $1 = Ext15Desktop.m, $2 = MSBDControlCenterToday.x
  local E=$1 C=$2 B bad=0
  site() { if [ "$2" = 0 ]; then [ -n "$LOUD" ] && echo "PASS  $1"; else [ -n "$LOUD" ] && echo "FAIL  $1"; bad=1; fi; }
  has() { grep -qF -- "$1" <<< "$B"; }
  B=$(fn "$E" 'void MSBExt15BannerWillPresent(BOOL notification) {'); has 'XBannerViewTo(notification && XUserOnTV(),'; site "a notification comes where the person works, any other banner on the iPad" $?
  B=$(fn "$C" 'static BOOL DMOnlyNotificationBanners(UIViewController *banners, id asked) {'); has 'if (!DMIsNotificationBannerVC(asked)) return NO;' && has 'if (c.viewIfLoaded.window && !DMIsNotificationBannerVC(c)) return NO;'; site "one answer for every banner that is up: the view does not go to and fro" $?
  grep -qF 'if (DM_EXT15) { MSBExt15BannerWillPresent(DMOnlyNotificationBanners(self, vc)); cb = MSBExt15BannerContainer(cb); }' "$C"; site "asked for every banner, before its place is worked out" $?
  B=$(fn "$E" 'CGRect MSBExt15BannerContainer(CGRect cb) {'); has 'return gBannerHolder.bounds;' && has 'return CGRectIsEmpty(home) ? cb : home;'; site "its place is worked out for the display it is on now, also back on the iPad" $?
  B=$(fn "$E" 'static void XBannerHover(CGPoint tvPoint) {'); has 'MSBExt15BannerHover(over ? h : nil);' && has 'if (!XBannerOnTV()) { XBannerLeft('; site "the Close button comes and goes with the display's cursor" $?
  B=$(fn "$E" 'static void XLeaveTV(double xFraction) {'); has 'XBannerLeft(@"the pointer leaves the display");'; site "the pause ends when the pointer leaves the display (691)" $?
  B=$(fn "$E" 'static void XDesktopStateOff(void) {'); has 'XBannerLeft(@"the desktop goes");'; site "  ... and with the display" $?
  B=$(fn "$E" 'static void XLockChanged(BOOL locked, NSString *why) {'); has 'if (locked) XBannerViewTo(NO, '; site "at the lock the banners are on the iPad" $?
  B=$(fn "$C" 'static BOOL DMInBannerWindow(UIView *v) {'); before "$B" 'if (DM_EXT15 && MSBExt15IsTVView(v)) return DMBannerContentController(v) != nil;' 'isEqualToString:@"SBBannerWindow"'; site "a banner on the display has the Mac look, a row of the Today panel there has not" $?
  B=$(sed -n '/^%hook NCNotificationShortLookView$/,/^%end/p' "$C"); before "$B" 'h.optionsButton.hidden = NO;' 'if (DM_EXT15 && MSBExt15IsTVView(v)) { h.optionsButton.hidden = YES; MSBExt15Sharpen(v); }'; site "no Options button there, and sharp text" $?
  return $bad
}
LOUD=1 sites "$E" "$C" || rc=1
echo "-- made-to-fail copies (each must fail)"
k=0
mts() {   # $1 name, $2 E or C, $3 perl substitution
  local d="$W/m$((++k))" f=$E; [ "$2" = C ] && f=$C; perl -0777 -pe "$3" "$f" > "$d"
  cmp -s "$d" "$f" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  if [ "$2" = C ]; then LOUD= sites "$E" "$d"; else LOUD= sites "$d" "$C"; fi && { echo "FAIL  not caught: $1"; rc=1; } || echo "PASS  caught: $1"
}
mts "a call comes up on the display" E 's/XBannerViewTo\(notification && XUserOnTV\(\)/XBannerViewTo(XUserOnTV()/'
mts "a call and a notification pull the view to and fro" C 's/    for \(UIViewController \*c in banners\.childViewControllers\)[^\n]*\n//'
mts "back on the iPad at the display's place" E 's/return CGRectIsEmpty\(home\) \? cb : home;/return cb;/'
mts "no Close button on the display" E 's/    MSBExt15BannerHover\(over \? h : nil\);[^\n]*\n//'
mts "a call over the Lock Screen on the hidden display" E 's/    if \(locked\) XBannerViewTo\(NO, [^\n]*\n//'
mts "no Mac look on the display" C 's/    if \(DM_EXT15 && MSBExt15IsTVView\(v\)\) return DMBannerContentController[^\n]*\n//'
mts "a dead Options button" C 's/h\.optionsButton\.hidden = YES; MSBExt15Sharpen\(v\);/MSBExt15Sharpen(v);/'
mts "a banner keeps the pause of a display that is gone" E 's/    XBannerLeft\(\@"the desktop goes"\);\n//'
# The pause itself, the real functions on stand-ins: a banner whose time ran out under the cursor has no timer any more, and only a move of the cursor gave it one.
run() {   # $1 = Ext15Desktop.m, $2 = dir
  mkdir -p "$2"; { fn "$1" 'static void XBannerPauseEnds(NSString *why) {'; grep '^static void XBannerLeft(NSString \*why) {' "$1"; fn "$1" 'static void XBannerHover(CGPoint tvPoint) {'; fn "$1" 'static void XBannerViewTo(BOOL tv, NSString *why) {'; } > "$2/cut.inc"
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -framework CoreGraphics -I"$2" -o "$2/t" test-ext15banner.m || return 9; "$2/t"; }
echo "-- the pause"
run "$E" "$W/run" || rc=1
mtr() { local d="$W/r$((++k))"; mkdir "$d"; perl -0777 -pe "$2" "$E" > "$d/E"; cmp -s "$d/E" "$E" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  run "$d/E" "$d" > "$d/o" 2>&1; [ $? = 1 ] && echo "PASS  caught: $1" || { echo "FAIL  not caught: $1"; head -3 "$d/o"; rc=1; }; }
mtr "back on the iPad with the pause of the display (up to 1.9.5.2)" 's/        XBannerLeft\(why\);\n//'
mtr "the pause ends without its timer" 's/    \(\(void \(\*\)\(id, SEL\)\)objc_msgSend\)\(dest, NSSelectorFromString\(\@"_startDismissTimer"\)\);\n//'
[ $rc = 0 ] && echo "test-ext15banner.sh: all pass" || echo "test-ext15banner.sh: FAILED"
exit $rc
