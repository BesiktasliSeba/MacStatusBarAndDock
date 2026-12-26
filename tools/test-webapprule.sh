#!/bin/bash
# FEATURE: webapps
# Mac test of Web Apps' shared rules (1.9.0 WA0, common/WebAppsRule.h, test-webapprule.m): ids outside our prefix, hosts (IDN, look-alikes,
# numeric tricks), the start address (https only, http upgraded, no user name, ports), registrable-domain scope and the fork's scope test, the
# identity providers, the fallback table of the plan's 3.3 (every iPadOS x RAM x probe x shared engine x site list), the Info.plist keys.
# Then the wiring: the hold switch (MSBD_WEBAPPS_SHIPPED 1 since WA3) and included only where WA3 puts it (the root tool, the root helper, Settings),
# and made-to-fail copies of the header, each of which the compiled checks must catch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -framework CoreFoundation"
$CC -o "$W/twr" test-webapprule.m
"$W/twr"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
H=../common/WebAppsRule.h
check "the hold switch: MSBD_WEBAPPS_SHIPPED 1 since WA3 (one switch, in WebAppsRule.h only)" \
  "grep -q '^#define MSBD_WEBAPPS_SHIPPED 1 ' $H && [ \$(grep -rl --include=*.h --include=*.m --include=*.x --include=*.xm --include=*.c --include=*.mm 'define MSBD_WEBAPPS_SHIPPED' .. | wc -l) -eq 1 ]"
check "wired only where WA3, WA4, WA5 and 273d put it: the root tool, the root helper (section 8), Settings' Web Apps page and root page, SpringBoard's background unloading (WA4, MSBDWebAppUnload.m), Add to Dock and Finder's web apps (WA5, MSBDWebAppDock.m; the menu bar's hold switch, MSBDAppMenusHost.x), web apps' links (273d, MSBDWebAppLinks.m + its rule common/WebAppLinks.h), the Acknowledgements page's Reynard credit (292: only while Web Apps ships), a web app icon's Delete App and Rename (307, MSBDWebAppHome.m), the streaming pacer's vsync bridge in web apps only (358a, appbridge/WebAppVsyncBridge.m: the web app id test), a hidden web app's still picture (505, appbridge/WebAppStill.m: the hold switch), Save Downloads To (MSBDDownloadPlace.m: the web app id test), web apps' notifications and badges (570, their own process WebAppNotify.m, their rule common/WebAppBadgeRule.h); no other app part" \
  "[ \"\$(grep -rln --include=*.h --include=*.m --include=*.x --include=*.xm --include=*.c --include=*.mm '^#\\(include\\|import\\).*\\(WebAppsRule\\|WebAppRecord\\)\\.h' .. | grep -v -e '^\\.\\./tools/test-' -e '^\\.\\./common/WebAppRecord\\.h$' -e '^\\.\\./common/WebAppsRule\\.h$' | LC_ALL=C sort | tr '\\n' ' ')\" = '../appbridge/WebAppNotify.m ../appbridge/WebAppStill.m ../appbridge/WebAppVsyncBridge.m ../common/WebAppBadgeRule.h ../common/WebAppLinks.h ../macsettings/sshtoggled/main.m ../statusbar/MSBDAppMenusHost.x ../statusbar/MSBDDownloadPlace.m ../statusbar/MSBDForceQuit.x ../statusbar/MSBDWebAppDock.m ../statusbar/MSBDWebAppHome.m ../statusbar/MSBDWebAppLinks.m ../statusbar/MSBDWebAppUnload.m ../statusbar/macstatusbarprefs/MSBAcknowledgementsController.m ../statusbar/macstatusbarprefs/MSBRootListController.m ../statusbar/macstatusbarprefs/MSBWebAppsController.m ../webapps/helper/main.m ' ]"
check "the rules are Foundation and libc only (the Mac test runs the very code)" \
  "! grep -n '#import <UIKit\|#include <substrate\|%hook\|MSHook' $H ../common/WebAppRecord.h"
mtf() {   # $1 name, $2 a filter on WebAppsRule.h (stdin to stdout) that takes one part of the rules out
  "$2" < $H > "$W/wr.h"
  if cmp -s "$W/wr.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if $CC -DWR_HEADER="\"$W/wr.h\"" -o "$W/twrm" test-webapprule.m > /dev/null 2>&1 && ! "$W/twrm" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
nodot() { sed 's/\[h hasSuffix:\[@"\." stringByAppendingString:rh\]\]/[h hasSuffix:rh]/'; }
nosld() { sed 's/"ac", "co", "com",/"ac", "com",/'; }
ourprefix() { sed 's/#define kMSBDWebAppIDPrefix     "local\.webapp\."/#define kMSBDWebAppIDPrefix     "com.besiktasliseba.wa."/'; }
noshared() { sed 's/ramMB < kMSBDWebAppTwoGBClassMB && !sharedEngine)/ramMB < kMSBDWebAppTwoGBClassMB)/'; }
nopuny() { sed 's/if (!ascii) {/if (!ascii \&\& ascii) {/'; }
mtf "a subdomain test without its dot (evilwikipedia.org inside *.wikipedia.org)" nodot
mtf "co.uk not a suffix (the scope of www.bbc.co.uk would be every .co.uk site)" nosld
mtf "ids under com.besiktasliseba. (a site's crash blamed on us)" ourprefix
mtf "2 GB offered the fallback even with the shared engine" noshared
mtf "international labels kept as typed (look-alikes not told apart)" nopuny
[ $fails = 0 ] && echo "test-webapprule: all wiring checks pass" || { echo "test-webapprule: wiring checks FAILED"; exit 1; }
