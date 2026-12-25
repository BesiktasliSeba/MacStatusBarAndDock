#!/bin/bash
# FEATURE: webapps
# Mac test of the way a link a web app hands to the browser goes (1.9.0 Web Apps, 273c / 273d; common/WebAppLinks.h, test-webapplinks.m):
# which open requests SpringBoard takes, Reynard's form both ways, the route (Reynard when installed and not failed for this install, else the
# default browser) and the verdict on Reynard's start. Then made-to-fail copies of the header, each of which the compiled checks must catch, and
# the wiring: SpringBoard's module checks the open request's types as tools/hooktypes-ipados.txt has them on all four iPadOS versions, and both
# window engines' hooks of the same call let a taken request through before anything else.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation"
$CC -o "$W/twl" test-webapplinks.m
"$W/twl"
fails=0
H=../common/WebAppLinks.h
mtf() {   # $1 name, $2 a filter on WebAppLinks.h (stdin to stdout) that takes one part of the rule out
  "$2" < $H > "$W/wl.h"
  if cmp -s "$W/wl.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if $CC -I../common -DWL_HEADER="\"$W/wl.h\"" -o "$W/twlm" test-webapplinks.m > /dev/null 2>&1 && ! "$W/twlm" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
anyrequester() { sed 's/if (background || !MSBDWebAppIsID(requester)) return nil;/if (background) return nil;/'; }
background() { sed 's/if (background || !MSBDWebAppIsID(requester)) return nil;/if (!MSBDWebAppIsID(requester)) return nil;/'; }
openisshown() { sed 's/if (elapsed < wait) return MSBDWebLinkWaiting;/if (elapsed < wait \&\& pid <= 0) return MSBDWebLinkWaiting;/'; }
endunseen() { sed 's/if (firstPid > 0 \&\& pid != firstPid) return MSBDWebLinkFailed;/if (firstPid > 0 \&\& pid != firstPid \&\& pid > 0) return MSBDWebLinkFailed;/'; }
refusedok() { sed 's/if (openRefused) return MSBDWebLinkFailed;/(void)openRefused;/'; }
forgetsfail() { sed 's/if (failedFor \&\& \[failedFor isEqualToString:current ?: @""\]) return MSBDWebLinkToBrowser;/(void)failedFor;/'; }
failforever() { sed 's/if (failedFor \&\& \[failedFor isEqualToString:current ?: @""\]) return MSBDWebLinkToBrowser;/if (failedFor) return MSBDWebLinkToBrowser;/'; }
onefails() { sed 's/return row >= 2 \&\& since >= 0/return row >= 1 \&\& since >= 0/'; }
failsforgood() { sed 's/ \&\& since >= 0 \&\& since < kMSBDWebLinkForgetSeconds ? failedFor : nil;/ ? failedFor : nil;/'; }
onestarttwice() { sed '/    if (elapsed >= since) return row;/d'; }
neverinarow() { sed 's/ ? row + 1 : 1;/ ? 1 : 1;/'; }
olderfails() { sed 's/return row >= 2 || (since >= 0 \&\& since < kMSBDWebLinkForgetSeconds) ? row + 1 : 1;/return row + 1;/'; }
otherinstall() { sed 's/    if (!failedFor || !\[failedFor isEqualToString:current ?: @""\]) return 1;//'; }
anyscheme() { sed 's/if (!\[payload.scheme.lowercaseString isEqualToString:@kMSBDReynardLinkScheme\]) return nil;//'; }
anyurlitem() { sed 's/return MSBDWebLinkIsWebURL(u) ? u : nil;/return u;/'; }
rawamp() { sed 's/0123456789-._~"/0123456789-._~\&="/'; }
nosource() { sed 's/    if (MSBDWebAppIsID(sourceApp)) return sourceApp;//'; }
anysource() { sed 's/    if (MSBDWebAppIsID(sourceApp)) return sourceApp;/    if ([sourceApp isKindOfClass:[NSString class]]) return sourceApp;/'; }
noexecname() { sed 's/        if (MSBDWebAppIsID(id_)) return id_;/        if (MSBDWebAppIsID(id_)) return originName;/'; }
mtf "any requester's link taken (SpringBoard's own opens would loop)" anyrequester
mtf "a launch in the background taken" background
mtf "Reynard in front at once counted as started (an end 0.37 s in missed)" openisshown
mtf "a process that ended not seen" endunseen
mtf "a refused open not a failure" refusedok
mtf "a failed start not remembered" forgetsfail
mtf "a failed start remembered for a new install too" failforever
mtf "one failed start sends the next links to the browser (up to 1.9.4)" onefails
mtf "two failed starts remembered for good" failsforgood
mtf "two taps before one failed start count twice (1.9.5)" onestarttwice
mtf "a Reynard that cannot start tried at every link" neverinarow
mtf "a failure of an hour ago counts as the one before" olderfails
mtf "an update's first failure counts with the old install's" otherinstall
mtf "another app's scheme read as Reynard's" anyscheme
mtf "a non-web URL inside Reynard's form taken" anyurlitem
mtf "& and = left raw in Reynard's form" rawamp
mtf "the source application not read (lsd asks on the web app's behalf)" nosource
mtf "any source application taken as the requester" anysource
mtf "a web app's process name not read" noexecname
# wiring
if [ "$(grep -c 'gWLFailedFor = nil; gWLFailedRow = 0;' ../statusbar/MSBDWebAppLinks.m)" = 1 ] && grep -A1 'if (v == MSBDWebLinkStarted) {' ../statusbar/MSBDWebAppLinks.m | grep -q 'gWLFailedRow = 0;' &&
   grep -q 'MSBDWebLinkRouteFor(app != nil, install, MSBDWebLinkSkips(gWLFailedFor, gWLFailedRow, CACurrentMediaTime() - gWLFailedAt))' ../statusbar/MSBDWebAppLinks.m &&
   grep -q 'gWLFailedRow = MSBDWebLinkFailedRow(gWLFailedFor, install, gWLFailedRow, CACurrentMediaTime() - gWLFailedAt, elapsed);' ../statusbar/MSBDWebAppLinks.m
then echo "PASS  wiring: a start that came up ends the row of failures, and the route asks how long ago the last one was"; else echo "FAIL  wiring: the row of failed starts"; fails=1; fi
M=../statusbar/MSBDWebAppLinks.m
enc() { awk -F'\t' -v v="$1" '$1 == v && $2 == "-[SBMainWorkspace _handleOpenApplicationRequest:options:activationSettings:origin:withResult:]" { print $3 }' hooktypes-ipados.txt; }
want=$(grep -o 'strcmp(enc, "[^"]*")' $M | sed 's/strcmp(enc, "\(.*\)")/\1/')
same=1; for v in 15.6.1 16.7.7 17.5.1 18.5; do [ "$(enc $v)" = "$want" ] && [ -n "$want" ] || same=0; done
if [ $same = 1 ]; then echo "PASS  wiring: the module checks the open request's types as hooktypes-ipados.txt reads them on 15.6.1, 16.7.7, 17.5.1, 18.5 ($want)"
else echo "FAIL  wiring: the module's type check ($want) is not the open request's types on all four iPadOS versions"; fails=1; fi
first_after() {   # $1 file, $2 a line that opens the hook: the first code line after it (comments skipped)
  awk -v start="$2" 'index($0, start) { on = 1; next } on && $0 !~ /^[ \t]*\/\// && $0 !~ /^[ \t]*$/ { print; exit }' "$1"
}
l1=$(first_after ../statusbar/MSBDWindowCore.x '- (void)_handleOpenApplicationRequest:(id)request options:(id)options activationSettings:(id)settings origin:(id)origin withResult:(id)result {')
l1b=$(awk 'index($0, "if (MSBDWebAppLinkTakes(request, options, origin)) {") { getline a; getline b; print a "|" b; exit }' ../statusbar/MSBDWindowCore.x | tr -d ' ')
[ "$l1b" = '%orig;|return;' ] || l1="(not %orig then return: $l1b)"
l2=$(first_after ../statusbar/MSBDStagePlacement.x 'static void DMSMOpenRequest(id self, SEL _cmd, id request, id options, id settings, id origin, id result) {')
case "$l1" in *'if (MSBDWebAppLinkTakes(request, options, origin)) {'*) echo "PASS  wiring: StatusBar's WindowLaunch hook lets a web app's link through first";; *) echo "FAIL  wiring: the WindowLaunch hook does not let a web app's link through first ($l1)"; fails=1;; esac
case "$l2" in *'if (MSBDWebAppLinkTakes(request, options, origin)) { o_SMOpenRequest(self, _cmd, request, options, settings, origin, result); return; }'*) echo "PASS  wiring: the Stage Manager engine's hook lets a web app's link through first";; *) echo "FAIL  wiring: the Stage Manager hook does not let a web app's link through first ($l2)"; fails=1;; esac
if grep -q 'if (frontChanged && bid.length) MSBDWebAppLinksNoteFront(bid);' ../statusbar/MSBDCoreInit.x && grep -q 'MSBDWebAppLinks.m' ../statusbar/Makefile
then echo "PASS  wiring: started by the tick at a web app in front, built into SpringBoard's part"; else echo "FAIL  wiring: not started by the tick or not built"; fails=1; fi
if grep -q '^#if MSBD_WEBAPPS_SHIPPED' $M && grep -q 'BOOL MSBDWebAppLinkTakes(id request, id options, id origin) { (void)request; (void)options; (void)origin; return NO; }' $M
then echo "PASS  wiring: held back with the hold switch (nothing taken, nothing hooked)"; else echo "FAIL  wiring: not under the hold switch"; fails=1; fi
[ $fails = 0 ] && echo "test-webapplinks: all wiring checks pass" || { echo "test-webapplinks: wiring checks FAILED"; exit 1; }
