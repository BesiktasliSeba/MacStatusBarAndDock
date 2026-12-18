#!/bin/bash
# FEATURE: webapps
# Mac test of 291f (1.9.0 Web Apps, from the candidate's device rows S4 / S5 / S6): with Web Apps' own row in Settings' main list, a Web Apps link
# with a place (an app's page WEB_APPS/APP-<id>, the Add sheet WEB_APPS/ADD-, Add to Dock's WEB_APPS/DOCK-) stopped at the Web Apps list: the
# main list's row request popped the app's page a moment after it was pushed, and a second Web Apps page for the same link found the place used.
# 291g (S7): without that row (the Status Bar page's own), Settings follows the second link itself back to the Web Apps page, which took that for
# the person's Back: the same link is noted at Settings' URL handler first, and the page keeps its place.
# The rule (common/WebAppLinkPlace.h) run here (test-webapplinkplace.c), then the wiring of the page and of the row request
# (test-webapplinkplace.py), then made-to-fail copies of each, each of which must be caught.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
H=../common/WebAppLinkPlace.h; PG=../statusbar/macstatusbarprefs/MSBWebAppsController.m; SR=../statusbar/macstatusbarsettings/StatusBarSettingsRow.x
RL=../statusbar/macstatusbarprefs/MSBRootListController.m
CC="clang -O1 -Wall -Werror"
fails=0
$CC -o "$W/t" test-webapplinkplace.c && "$W/t" || fails=1
python3 -I test-webapplinkplace.py "$PG" "$SR" "$RL" || fails=1
mtfh() {   # $1 name, $2 a filter on the rule's header
  "$2" < $H > "$W/h.h"
  if cmp -s "$W/h.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if $CC -DLP_HEADER="\"$W/h.h\"" -o "$W/tm" test-webapplinkplace.c > /dev/null 2>&1 && ! "$W/tm" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
popshown() { sed 's/return state == MSBDWebAppLinkShown ? MSBDWebAppRowKeep : /return state == MSBDWebAppLinkShown ? MSBDWebAppRowBackToPage : /'; }
retakesame() { sed 's/(state == MSBDWebAppLinkShown \&\& !thisPageShowedIt)/(state == MSBDWebAppLinkShown)/'; }
nonew() { sed 's/return state == MSBDWebAppLinkWaits || (state == MSBDWebAppLinkShown \&\& !thisPageShowedIt);/return state == MSBDWebAppLinkWaits;/'; }
forever() { sed 's/return (now >= shownAt \&\& now - shownAt < kMSBDWebAppLinkAgain) ? MSBDWebAppLinkShown : MSBDWebAppLinkNone;/return MSBDWebAppLinkShown;/'; }
waitlimit() { sed 's/if (!shown) return MSBDWebAppLinkWaits;/if (!shown) return now - shownAt < 60.0 ? MSBDWebAppLinkWaits : MSBDWebAppLinkNone;/'; }
mtfh "the row request pops a place just shown (the candidate's S4)" popshown
mtfh "the page that showed the place shows it again (its Back never stays)" retakesame
mtfh "a new page for the same link shows only the list (the candidate's S5 / S6)" nonew
mtfh "a place shown is kept for good" forever
mtfh "a waiting place has a time limit" waitlimit
sbnever() { sed 's/return state == MSBDWebAppLinkShown \&\& sameLinkAt >= shownAt/return 0 \&\& sameLinkAt >= shownAt/'; }
sbalways() { sed 's/ \&\& now - sameLinkAt < kMSBDWebAppLinkCameBack;/;/'; }
sbfirst() { sed 's/ \&\& sameLinkAt >= shownAt \&\& now >= sameLinkAt/ \&\& now >= sameLinkAt/'; }
mtfh "Settings' step back for the same link never seen (the candidate's S7)" sbnever
mtfh "every Back after a link that came again taken for Settings' step" sbalways
mtfh "the link's first arrival taken for Settings' step" sbfirst
againup() { sed 's/return state != MSBDWebAppLinkNone \&\& thisPageShowedIt \&\& !stillUp;/return state != MSBDWebAppLinkNone \&\& thisPageShowedIt;/'; }
againnever() { sed 's/return state != MSBDWebAppLinkNone \&\& thisPageShowedIt \&\& !stillUp;/return 0;/'; }
againdone() { sed 's/return state != MSBDWebAppLinkNone \&\& thisPageShowedIt \&\& !stillUp;/return thisPageShowedIt \&\& !stillUp;/'; }
mtfh "the link again shows a second sheet over the first" againup
mtfh "a sheet Settings took down never shown again (a warm Settings, ADD 1)" againnever
mtfh "a place that is done shown again" againdone
copyalways() { sed 's/    return copiesSeen < 2 \&\& sinceFirst < kMSBDWebAppLinkSecondCopy;/    return 1;/'; }
copycount() { sed 's/    return copiesSeen < 2 \&\& sinceFirst < kMSBDWebAppLinkSecondCopy;/    return sinceFirst < kMSBDWebAppLinkSecondCopy;/'; }
copynever() { sed 's/    if (placeKept) return 1;/    if (placeKept) return 0;/'; }
mtfh "315: a re-pick after Cancel within 10 s dropped as a copy (310 F1.1.3)" copyalways
mtfh "315: a re-pick after both copies came dropped" copycount
mtfh "315: the second copy of a kept place taken as a new pick" copynever
mtf() {   # $1 name, $2 the file, $3 a filter on it
  "$3" < "$2" > "$W/copy"
  if cmp -s "$W/copy" "$2"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  local a=$PG b=$SR c=$RL
  case "$2" in $PG) a=$W/copy;; $SR) b=$W/copy;; $RL) c=$W/copy;; esac
  if ! python3 -I test-webapplinkplace.py "$a" "$b" "$c" > /dev/null 2>&1; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
usedup() { sed 's/^    _msbLinkShown = serial; gMSBWALinkShown = YES; gMSBWALinkShownAt = CFAbsoluteTimeGetCurrent(); gMSBWALinkShownPage = self;$/    _msbLinkShown = serial; gMSBWALinkShown = YES; gMSBWALinkShownAt = CFAbsoluteTimeGetCurrent(); gMSBWALinkShownPage = self; gMSBWAPendingApp = nil;/'; }
nosettle() { sed 's/ || nav.transitionCoordinator || self.presentedViewController || _adding)/ || _adding)/'; }
noback() { sed 's/^        } else MSBWALinkEnd(@"Back to the list");$/        }/'; }
settlesback() { sed 's/^        if (MSBDWebAppLinkSettingsBack(MSBWALinkStateNow(), gMSBWALinkShownAt, gMSBWALinkAgainAt, CFAbsoluteTimeGetCurrent())) {$/        if (0) {/'; }
anylink() { sed 's/ || !\[path isEqualToString:gMSBWALastLink\] || !MSBWALinkPlace()) return;$/ || !MSBWALinkPlace()) return;/'; }
nonote() { sed 's/^    WebAppsNoteLink(url);$//'; }
noteafter() { awk '/^    WebAppsNoteLink\(url\);$/ { held = 1; next } { print } held && /^    %orig;$/ { print "    WebAppsNoteLink(url);"; held = 0 }'; }
noteany() { sed 's/ \&\& !strcmp(method_getTypeEncoding(m), "v24@0:8@16")) ((void/) ((void/'; }
nocancel() { sed 's/handler:^(UIAlertAction \*x) { MSBWALinkEnd(@"the sheet'"'"'s Cancel"); }/handler:nil/'; }
oldpop() { sed 's/^            if (act == MSBDWebAppRowKeep) {.*$//'; }
noask() { sed 's/^            else if (act == MSBDWebAppRowTakePlace \&\& WebAppsPageCall(pg, "msb_takePending")) SBRowLog(@"row 6: the link'"'"'s place asked of the page shown");$//'; }
anyshape() { sed 's/ \&\& !strcmp(method_getTypeEncoding(m), "i16@0:8")//'; }
nokeepagain() { sed 's/ WebAppsPageCall(pg, "msb_takeAgain"); return; }/ return; }/'; }
norepeat() { sed 's/^    if (WebAppsLinkStillUp(url)) {$/    if (0) {/'; }
nocompl() { sed 's/^        if (completion) ((void (^)(void))completion)();$//'; }
noontop() { sed 's/^\t\tif (\[self msb_webAppsPageOnTopTakes\]) { if (completion) ((void (^)(void))completion)(); return; }$//'; }
norest() { sed 's/^        MSBWebAppsTakeLinkPath(full);$//'; }
mtf "showing the app's page uses the place up" $PG usedup
mtf "the place shown while Settings' navigation still moves" $PG nosettle
mtf "Back to the list from the link's app page shows it again" $PG noback
mtf "the sheet's Cancel leaves the place for the next page" $PG nocancel
mtf "Settings' own step back for the same link ends the place (the candidate's S7)" $PG settlesback
mtf "any link noted as the same link again (a person's Back after another link kept the place)" $PG anylink
mtf "Settings' URL handler never tells the page" $SR nonote
mtf "the page told only after Settings followed the link" $SR noteafter
mtf "the page told in any shape" $SR noteany
mtf "the row request pops the app's page again (as before 291f)" $SR oldpop
mtf "a waiting place on the page shown is never shown" $SR noask
mtf "the page's state asked in any shape" $SR anyshape
mtf "a kept place whose sheet Settings took down is not asked again (ADD 1)" $SR nokeepagain
mtf "the rest of a link Settings hands the page is not its place (ADD 1)" $PG norest
mtf "a repeat of a place still up goes on to Settings, which takes the sheet down (ADD 3)" $SR norepeat
mtf "a repeat left to the page never tells Settings it is done" $SR nocompl
mtf "a Web Apps link while the Web Apps page is on top waits for the Status Bar page (ADD 3, 18.5 warm)" $RL noontop
[ $fails = 0 ] && echo "test-webapplinkplace: all checks pass" || { echo "test-webapplinkplace: checks FAILED"; exit 1; }
