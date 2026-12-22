#!/bin/bash
# FEATURE: webapps
# test-ackwebapps.sh -- Settings > Status Bar > Acknowledgements, 1.9.0's Web Apps credits (brief 292, the licence check):
# 1. Reynard by Minh Ton (GNU GPLv3): the package's web app template (webapps/applayer, staged as WebApps/Template.app) is built from the
#    public fork MacStatusBarAndDock-WebApps; the page names both, the licence, and links Reynard's page and the fork's source.
# 2. Mozilla's cookie-banner-rules-list (MPL 2.0), whose reject rules webapps/cookies/optout-rules.json carries (the notice in the rules'
#    README and in the start-up script that holds them).
# 3. Both only while Web Apps ships (MSBD_WEBAPPS_SHIPPED), after the older credits, each button with its action; no em dash.
# 4. Made-to-fail copies: each takes one part out and must fail.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
FILES="statusbar/macstatusbarprefs/MSBAcknowledgementsController.m webapps/cookies/README.md webapps/cookies/msbd-webapps.cfg.js common/WebAppsRule.h"

# run <root> <quiet>: the number of failed checks
run() {
  local R=$1 q=$2 s=0 A=$1/statusbar/macstatusbarprefs/MSBAcknowledgementsController.m
  ck() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; s=$((s + 1)); fi; }
  # the lines between the guard and its end (the credits Web Apps adds)
  awk '/^#if MSBD_WEBAPPS_SHIPPED$/{f=1} f{print} /^#endif$/{f=0}' "$A" > "$W/guarded"
  ck "Reynard: Minh Ton named, the fork named as what each web app is made from, the GNU GPLv3, the engine from Reynard's own releases, the source on GitHub" \
     'grep -qF "Web Apps run on Reynard by Minh Ton, a web browser for iOS built on Gecko, the engine of Firefox. Each web app is made from MacStatusBarAndDock-WebApps, a fork of Reynard, used under the GNU General Public License version 3 (GPLv3). The Gecko engine itself comes from Reynard'"'"'s own releases. The source code of both is on GitHub." "$W/guarded"'
  ck "  ... its two buttons: Reynard's page (upstream) and the fork's source, each with its action" \
     'grep -qF "rnlink.buttonAction = @selector(msb_openReynard:);" "$W/guarded" && grep -qF "rnsrc.buttonAction = @selector(msb_openWebAppsSource:);" "$W/guarded" && grep -qF "@\"https://github.com/minh-ton/reynard-browser\"" "$W/guarded" && grep -qF "@\"https://github.com/BesiktasliSeba/MacStatusBarAndDock-WebApps\"" "$W/guarded" && grep -qF -- "- (void)msb_openReynard:(PSSpecifier *)specifier {" "$W/guarded" && grep -qF -- "- (void)msb_openWebAppsSource:(PSSpecifier *)specifier {" "$W/guarded"'
  ck "cookie rules: Mozilla's cookie-banner-rules-list under the MPL 2.0, its page, the button's action" \
     'grep -qF "using the rules of Mozilla'"'"'s cookie-banner-rules-list, used under the Mozilla Public License 2.0 (MPL 2.0)." "$W/guarded" && grep -qF "crlink.buttonAction = @selector(msb_openCookieRules:);" "$W/guarded" && grep -qF "@\"https://github.com/mozilla/cookie-banner-rules-list\"" "$W/guarded" && grep -qF -- "- (void)msb_openCookieRules:(PSSpecifier *)specifier {" "$W/guarded"'
  ck "  ... and the rules the package carries say so where they are kept (README, the start-up script that holds them)" \
     'grep -qF "Mozilla Public License 2.0 (https://mozilla.org/MPL/2.0/)" "$R/webapps/cookies/README.md" && grep -qF "Mozilla Public License 2.0 (https://mozilla.org/MPL/2.0/)" "$R/webapps/cookies/msbd-webapps.cfg.js" && grep -qF "https://github.com/mozilla/cookie-banner-rules-list" "$R/webapps/cookies/README.md"'
  ck "both credits only while Web Apps ships: the groups, buttons and actions inside #if MSBD_WEBAPPS_SHIPPED, the switch from common/WebAppsRule.h" \
     'grep -qF "#include \"../../common/WebAppsRule.h\"" "$A" && [ "$(grep -c "^#if MSBD_WEBAPPS_SHIPPED$" "$A")" = 2 ] && [ "$(grep -c "^#endif$" "$A")" = 2 ] && [ "$(grep -c "groupSpecifierWithID:@\"ACK_REYNARD\"\|groupSpecifierWithID:@\"ACK_COOKIE_RULES\"\|- (void)msb_openReynard:\|- (void)msb_openWebAppsSource:\|- (void)msb_openCookieRules:" "$W/guarded")" = 5 ] && grep -q "^#define MSBD_WEBAPPS_SHIPPED 1" "$R/common/WebAppsRule.h"'
  ck "the page lists them after the older credits, each group and button once (KeyPilot, MacMemoryMonitor, Jikan, Poyrik, PreferenceLoader, Reynard, cookie rules)" \
     '[ "$(awk "match(\$0, /\[s addObject:[A-Za-z]+\];/) { o = o substr(\$0, RSTART + 13, RLENGTH - 15) \" \" } END { print o }" "$A")" = "kp link mm mmlink jk jklink pk pklink pl pllink rn rnlink rnsrc cr crlink " ]'
  ck "no em dash on the page" '! grep -q "$(printf "\342\200\224")" "$A"'
  return $s
}

run .. ""; rc=$?
[ $rc -eq 0 ] || { echo "FAIL  test-ackwebapps ($rc failing checks)"; exit 1; }

mtf() {   # name, file (relative to the root), perl substitution
  local name=$1 file=$2 sub=$3 d=$W/mtf-$RANDOM f
  MT=$((MT + 1))
  for f in $FILES; do mkdir -p "$d/$(dirname "$f")"; cp "../$f" "$d/$f"; done
  perl -0pi -e "$sub" "$d/$file"
  if cmp -s "../$file" "$d/$file"; then echo "FAIL  made-to-fail '$name': the change did not apply"; return 1; fi
  run "$d" q; local r=$?
  if [ $r -ne 0 ]; then echo "PASS  made-to-fail caught: $name"; return 0; fi
  echo "FAIL  made-to-fail NOT caught: $name"; return 1
}
m=0; MT=0
mtf "Reynard left off the page" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/\t\t\[s addObject:rn\];\n//' || m=$((m + 1))
mtf "Reynard's licence not named" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/a fork of Reynard, used under the GNU General Public License version 3 \(GPLv3\)\./a fork of Reynard./' || m=$((m + 1))
mtf "the fork's source not linked" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's#https://github\.com/BesiktasliSeba/MacStatusBarAndDock-WebApps#https://github.com/BesiktasliSeba/MacStatusBarAndDock#' || m=$((m + 1))
mtf "Reynard's link pointing at the fork" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's#https://github\.com/minh-ton/reynard-browser#https://github.com/BesiktasliSeba/MacStatusBarAndDock-WebApps#' || m=$((m + 1))
mtf "the source button with no action" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/\t\trnsrc\.buttonAction = \@selector\(msb_openWebAppsSource:\);\n//' || m=$((m + 1))
mtf "the cookie rules' licence as MIT" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/used under the Mozilla Public License 2\.0 \(MPL 2\.0\)\./used under the MIT License./' || m=$((m + 1))
mtf "the credits shown with Web Apps held" statusbar/macstatusbarprefs/MSBAcknowledgementsController.m 's/#if MSBD_WEBAPPS_SHIPPED\n\n\t\tPSSpecifier \*rn/\n\t\tPSSpecifier *rn/' || m=$((m + 1))
mtf "the rules' notice gone from the start-up script" webapps/cookies/msbd-webapps.cfg.js 's#Mozilla Public License 2\.0 \(https://mozilla\.org/MPL/2\.0/\)#Mozilla#' || m=$((m + 1))
[ $m -eq 0 ] || { echo "FAIL  $m made-to-fail copies not caught"; exit 1; }
echo "PASS  test-ackwebapps ($MT/$MT made-to-fail copies caught)"
exit 0
