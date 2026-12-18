#!/bin/bash
# FEATURE: webapps
# Mac test of 291h (1.9.0 RC 4's release pass on 18.5, row W4): Safari's File > Add to Dock... brought Settings forward on Settings > Web Apps,
# but the sheet never showed (4 of 4, and a direct prefs:root=General&path=MSBD_PL_MacStatusBarPrefs/WEB_APPS/DOCK-<b64> link the same). The link's
# path reached the page whole; the page (291f) waited until it was "settled" -- the navigation's top entry itself -- which a page never is on 18:
# there each page is the child of the hosting controller that is the stack's entry (common to every PS page on 18, 1.8.8's S1-F1 finding,
# statusbar/macstatusbarprefs/MSBSettingsStack.h). test-webapplinkstack.m runs the page's link code as written on stacks of both shapes (15-17
# plain, 18 hosted, 18 hosted two deep): Add to Dock's and Add Web App's sheets, a web app's page, the link's second copy, a page still moving / off
# screen / under another page, Back ending the place; ADD 1 (a warm Settings on 15.6.1 showed no sheet): the rest of a link Settings hands a
# page it shows already, and the sheet Settings takes down for the link's next copy. Then made-to-fail copies of the page, each must be caught.
# Usage: test-webapplinkstack.sh [MSBWebAppsController.m]   (default: the tree's own)
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
PG=${1:-../statusbar/macstatusbarprefs/MSBWebAppsController.m}
fails=0
# pasted <page file> <dir>: the page's link section and its three methods, as written, for the test
pasted() {
  awk '/^static NSString \*gMSBWAPendingAddress, \*gMSBWAPendingName, \*gMSBWAPendingApp;$/ { on = 1 } /^\/\/ ---- one request to the root helper/ { on = 0 } on' "$1" > "$2/webapplinkstack-link.inc"
  : > "$2/webapplinkstack-page.inc"
  local m
  for m in '- (void)viewDidAppear:(BOOL)animated {' '- (void)msb_takePending { [self msb_takeLinkPlace:0]; }' '- (BOOL)msb_placeUp {' '- (void)msb_takeAgain {' \
           '- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion {' '- (void)msb_takeLinkPlace:(int)attempt {' '+ (BOOL)msb_linkStillUp:(NSString *)url {'; do
    awk -v start="$m" 'index($0, "@implementation MSBWebAppsController {") == 1 { page = 1 } page && !on && $0 == start { on = 1; print; if ($0 ~ /}$/) exit; next } on { print } on && $0 == "}" { exit }' "$1" > "$2/m.inc"
    [ -s "$2/m.inc" ] || { echo "the page's method is not there as the test knows it: $m"; return 2; }
    cat "$2/m.inc" >> "$2/webapplinkstack-page.inc"
  done
  grep -q 'void MSBWebAppsTakeLinkPath(NSString \*path) {' "$2/webapplinkstack-link.inc" || { echo "the page's link section is not there as the test knows it"; return 2; }
}
# run <page file> <dir>: built and run; its output in <dir>/out
run() {
  mkdir -p "$2"
  pasted "$1" "$2" > "$2/out" 2>&1 || return 2
  cp test-webapplinkstack.m "$2/"
  clang -O0 -fobjc-arc -Wall -Werror -Wno-unused-function -I "$2" -I ../common -I ../statusbar/macstatusbarprefs -framework Foundation \
    -o "$2/t" "$2/test-webapplinkstack.m" > "$2/build" 2>&1 || { cat "$2/build" >> "$2/out"; return 3; }
  "$2/t" >> "$2/out" 2>&1
}
if run "$PG" "$W/real"; then cat "$W/real/out"; else cat "$W/real/out"; echo "FAIL  the page on stacks of both shapes"; fails=1; fi
# made-to-fail: copies of the page, each must fail the test (built and run, with FAIL lines -- not a build error)
mtf() {   # $1 name, $2 a filter on the page
  "$2" < "$PG" > "$W/copy.m"
  if cmp -s "$W/copy.m" "$PG"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  local d; d=$(mktemp -d "$W/mtf.XXXX")
  run "$W/copy.m" "$d"; local rc=$?
  if [ $rc = 1 ] && grep -q '^FAIL: ' "$d/out"; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught (rc $rc)"; fails=1; fi
}
topself() { sed 's/nav\.topViewController != MSBSSEntryOf(self, nav)/nav.topViewController != self/'; }
anyentry() { sed 's/nav\.topViewController != MSBSSEntryOf(self, nav)/![nav.viewControllers containsObject:MSBSSEntryOf(self, nav)]/'; }
nomove() { sed 's/ || nav\.transitionCoordinator || self\.presentedViewController || _adding)/ || self.presentedViewController || _adding)/'; }
nowindow() { sed 's/    if (!self\.view\.window || !nav || /    if (!nav || /'; }
noretry() { sed 's/        if (attempt < 16) dispatch_after(/        if (attempt < 0) dispatch_after(/'; }
noreuse() { sed 's/^    if (full \&\& (MSBDWebAppAddFromPath(full, NULL, NULL)/    if (0 \&\& full \&\& (MSBDWebAppAddFromPath(full, NULL, NULL)/'; }
noagain() { sed 's/^    if (MSBDWebAppLinkShowAgain(MSBWALinkStateNow(), _msbLinkShown \&\& _msbLinkShown == gMSBWALinkSerial, \[self msb_placeUp\])) {$/    if (0) {/'; }
upanyway() { sed 's/^    BOOL up = page->_msbLinkShown == gMSBWALinkSerial \&\& page.navigationController != nil \&\& \[page msb_placeUp\];$/    BOOL up = page->_msbLinkShown == gMSBWALinkSerial \&\& page.navigationController != nil;/'; }
anyplace() { sed 's/ || !\[path isEqualToString:gMSBWALastLink\] || MSBWALinkStateNow() != MSBDWebAppLinkShown/ || MSBWALinkStateNow() != MSBDWebAppLinkShown/'; }
norepeatpage() { sed 's/ gMSBWALinkShownPage = self;$//'; }
apptwice() { sed 's/^    return nav \&\& nav.topViewController != MSBSSEntryOf(self, nav);$/    return nav \&\& NO;/'; }
mtf "the page compared with the stack's top itself (RC 4: never settled on 18's hosted stack, the W4 FAIL)" topself
mtf "any page in the stack counted as on top" anyentry
mtf "the place shown while Settings' navigation still moves" nomove
mtf "the place shown while the page is not on screen" nowindow
mtf "a page not yet settled never tried again" noretry
mtf "the rest of a link Settings hands a page shown already is ignored (S6b on 15.6.1, ADD 1)" noreuse
mtf "a sheet Settings took down for the link's next copy never shown again (ADD 1)" noagain
mtf "the app's page over the list taken for gone: the person's Back opens it again" apptwice
mtf "a repeat taken for up after its sheet went: never shown again (ADD 3)" upanyway
mtf "any Web Apps link taken for the repeat of the place up (ADD 3)" anyplace
mtf "the page that showed the place not remembered: Settings takes every repeat down (ADD 3, the +4-5 s FAIL)" norepeatpage
tenseconds() { sed 's/^        MSBDWebAppLinkIsCopy(MSBWALinkPlace(), gMSBWALinkCopies, CFAbsoluteTimeGetCurrent() - gMSBWALastLinkAt)) {$/        CFAbsoluteTimeGetCurrent() - gMSBWALastLinkAt < 10.0) {/'; }
listkeeps() { sed 's/^        MSBWALinkEnd(@"the Web Apps list.s own link"); gMSBWALastLink = nil; gMSBWALinkCopies = 0; return;$/        return;/'; }
mtf "315: the same item picked again within 10 s dropped after Cancel / Back (310 F1.1.3)" tenseconds
mtf "315: the list's own link leaves the old place: its sheet back over the list (310 F1.1.2)" listkeeps
[ $fails = 0 ] && echo "test-webapplinkstack: all checks pass" || { echo "test-webapplinkstack: checks FAILED"; exit 1; }
