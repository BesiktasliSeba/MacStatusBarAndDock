#!/bin/bash
# FEATURE: webapps
# Mac test (Node) of the web engine's start-up script, Web Apps 291b (ADD 3: no cookie consent pages in web apps): stage-webapps.py makes
# msbd-webapps.cfg from webapps/cookies; test-webappcookies.js runs it with stand-ins for the Gecko services it uses (reject-only cookies,
# top-level pages only, once per site, a site's own cookie kept, sandboxed start harmless). Then made-to-fail copies, each must be caught.
# Needs node (this Mac has it; the sealed runners do not list this test).
set -e
cd "$(dirname "$0")"
command -v node >/dev/null 2>&1 || { echo "FAIL  needs node (run it on the Mac)"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
python3 -I stage-webapps.py ../webapps/applayer "$W/share" > /dev/null
node test-webappcookies.js "$W/share/msbd-webapps.cfg"
fails=0
mtf() {   # $1 name, $2 perl substitution on the staged script
  perl -pe "$2" "$W/share/msbd-webapps.cfg" > "$W/mtf.cfg"
  if cmp -s "$W/mtf.cfg" "$W/share/msbd-webapps.cfg"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if node test-webappcookies.js "$W/mtf.cfg" --quiet > /dev/null 2>&1; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
mtf "sub-resources too" 's/li\.externalContentPolicyType !== Ci\.nsIContentPolicy\.TYPE_DOCUMENT/false/'
mtf "the site's own cookie overwritten" 's/\{ kept\+\+; continue; \}/{ kept++; }/'
mtf "set again on every page" 's/if \(seen\.has\(key\)\) \{/if (false) {/'
mtf "291c: ours stays beside the person's own answer (later pages)" 's/const gone = stepAside\(base, rule, oa, null\);/const gone = 0;/'
mtf "291c: a cookie that is not ours taken away" 's/ && x\.path === path && x\.value === c\.value\);/ \&\& x.path === path);/'
mtf "session cookies" 's/true, false, false, expiry, oa/true, false, true, expiry, oa/'
mtf "the default jar for every page" 's/const oa = li\.originAttributes \|\| \{\};/const oa = {};/'
mtf "an accept-all value" 's/"value":"PENDING\+742"/"value":"YES+cb"/'
mtf "WA6: monochrome manifest icons used" 's/if \(\!purpose\.includes\("any"\) && \!purpose\.includes\("maskable"\)\) continue;//'
mtf "WA6: the smallest apple-touch-icon first" 's/touch\.sort\(\(x, y\) => y\.side - x\.side\);/touch.sort((x, y) => x.side - y.side);/'
mtf "WA6: any link address taken" 's/if \(!iconURLOK\(u\)\) continue;//'
mtf "314 S2: http addresses taken" 's/if \(x\.protocol !== "https:" \|\| /if (/'
mtf "314 S2: private and loopback hosts taken" 's/if \(!h \|\| addrPrivate\(h\)\) return false;/if (!h) return false;/'
mtf "314 S2: links from comments and scripts" 's/^    head = head\.replace.*$//'
mtf "314 S2: a body past 2 MB read on" 's/x\.onprogress = e => \{ if \(e && e\.loaded > ICON_MAX\) finish\(null\); \};//'
mtf "314 S2: a stated length over 2 MB read on" 's/ \|\| \(Number\.isFinite\(len\) && len > ICON_MAX\)\)/)/'
mtf "314 S2: a redirect off https or to a private host used" 's/if \(!iconURLOK\(x\.responseURL \|\| url\)\) return false;//'
mtf "314 S2: a private answering address used" 's/if \(ch\.remoteAddress && addrPrivate\(ch\.remoteAddress\)\) return false;//'
mtf "314 S2: the app's cookies to every site" 's/sameSite \? \{\} : \{ mozAnon: true \}/{}/'
mtf "314 S2: decoded before its size is known" 's/^    if \(!info \|\| .*$//'
mtf "314 S2: no try mark (a failing fetch at every start)" 's/^    markTry\(\);$//'
mtf "314 S2: the page's query sent again" 's/u\.search = ""; //'
mtf "throws when sandboxed" 's/try \{ S = Services; C = Components; \} catch \(e\) \{ return; \}/S = Services; C = Components;/'
mtf "375: desktop input left on coarse pointer at start" 's/desktopInput \? 6 : 1/1/'
mtf "358a: Safe Browsing updates not deferred past start-up" 's/db\.setBoolPref\("browser\.safebrowsing\.update\.enabled", false\);/db.setBoolPref("browser.safebrowsing.update.enabled", true);/'
mtf "358a: new profiles not seeded from shared Safe Browsing cache" 's/if \(!sbSeeded\) sbSeeded = seedSafeBrowsingFromShared\(\);/sbSeeded = false;/'
mtf "358a: symlink check skipped on shared Safe Browsing cache" 's/typeof f\.isSymlink !== "function" \|\| !f\.isSymlink\(\)/true/'
mtf "358a: WebAppsPacer actor not registered" 's/CU\.registerWindowActor\("WebAppsPacer"/void\("WebAppsPacer"/'
mtf "358a: RemoteSettings cold-start poll not deferred" 's/const RS_DEFER_SEC = 600|"services\.settings\.last_update_seconds"/disabled/'
mtfp() {   # (505) $1 name, $2 perl substitution on the staged module; the script itself as it is
  mkdir -p "$W/mp"; cp "$W/share/msbd-webapps.cfg" "$W/mp/"
  perl -pe "$2" "$W/share/WebAppsPacer.sys.mjs" > "$W/mp/WebAppsPacer.sys.mjs"
  if cmp -s "$W/mp/WebAppsPacer.sys.mjs" "$W/share/WebAppsPacer.sys.mjs"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if node test-webappcookies.js "$W/mp/msbd-webapps.cfg" --quiet > /dev/null 2>&1; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
mtf "505: a changed module goes on with the old compiled one" 's/S\.obs\.notifyObservers\(null, "startupcache-invalidate"\);//'
mtf "505: the start-up caches thrown away at every start" 's/S\.prefs\.setCharPref\(MODULE_STAMP, now\);//'
mtf "505: the pages are not asked when the web app hides" 's/S\.obs\.addObserver\(watch, "application-background"\);//'
mtfp "505: a canvas inside a shadow tree missed" 's/const shadow = el\.openOrClosedShadowRoot;/const shadow = null;/'
mtfp "505: a frame that does not answer counts as nothing to lose" 's/\.catch\(\(\) => PAGE_UNSURE\)/.catch(() => 0)/'
mtfp "505: a frame that never answers waited for" 's/after\(PAGES_ANSWER_MS, \(\) => done\(null\)\)/void done/'
mtfp "505: an answer that came after the web app was shown again is left standing" 's/if \(turn === pagesTurn\)/if (true)/'
mtfp "505: no window found counts as nothing to lose" 's/if \(!waits\.length\)/if (false)/'
mtfp "505: the paint of the way back before this one is left standing" 's/services\.env\.set\(PAINTED_ENV, ""\);//'
mtfp "505: the page goes on listening while hidden" 's/tellPages\(services, "WebAppsPages:Rest"\);//'
mtfp "505: the freed memory is not given back when the web app hides" 's/^      giveBackFreed\(\);\n//'
mtfp "505: the page's process is not told to give back" 's/tellPages\(services, "WebAppsPages:GiveBack"\);//'
mtf "505: the list updates' freed memory stays" 's/if \(pagesModule\) pagesModule\(\)\.giveBackFreed\(\);//'
mtf "570: started without the switch" 's/^  const notifyOn = .*$/  const notifyOn = true;/'
mtf "570: a website may ask although the switch is off" 's/setIntPref\("permissions\.default\.desktop-notification", 2\)/getIntPref("permissions.default.desktop-notification", 0)/'
mtf "570b: a yes in the engine's list stays with the switch off" 's/^      forgetNotifyYes\(\);$//'
mtf "706: a start without our part of the app forgets every yes" 's/^  const notifyOff = .*$/  const notifyOff = !notifyOn;/'
mtf "570b: looked at once and never again" 's/^      forgetNotifyYes\(\);$/      if (!S.prefs.getBoolPref("msbd.webapps.notificationsOff", false)) forgetNotifyYes();/'
mtf "570b: a no in that list goes too" 's/if \(p\.capability !== 2\) S\.perms\.removePermission\(p\)/S.perms.removePermission(p)/'
mtf "570b: every permission in the list goes" 's/getAllByTypes\(\[NOTIFY_PERM\]\)/getAllByTypes([NOTIFY_PERM, "geolocation"])/'
mtf "570b: off, but only when our module is there" 's/\(notifyOn && !pagesModule\)/!pagesModule/'
mtf "570: started twice" 's/^    notifyStarted = true;$//'
mtf "570: the frames get the calls too" '$in = 1 if /registerWindowActor\("WebAppsNotify"/; $in = 0 if $in && s/allFrames: false/allFrames: true/'
mtf "570: the app layer's own yes stands with the switch off" 's/S\.obs\.addObserver\(none, "perm-changed"\);//'
mtf "570: a website that asks anyway gets the app layer's question" 's/^      refuseNotifyAsks\(\);$//'
mtf "570: every question refused with the switch off" 's/^        const refused = types\.length.*$/        const refused = true;/'
mtf "570: the module of another address" 's/moz-src:(.*GeckoViewPermission)/resource:$1/'
mtf "570: every permission goes with the switch off" 's/kept\.type === NOTIFY_PERM && kept\.capability !== 2/true/'
mtfp "570: the app layer's own answer stands" 's/^  services\.obs\.addObserver\(notifyKept, "perm-changed"\);$//'
mtfp "570: a wrong number is taken" 's/n >= 0 && n <= Number\.MAX_SAFE_INTEGER \? n \+ 0 : null/true ? n + 0 : null/'
mtfp "570: a page that is not secure gets the calls" 's/if \(!win \|\| !win\.isSecureContext\)/if (!win)/'
mtfp "570: the page says whose number it is" 's/url = this\.manager\.documentPrincipal\.URI\.spec;.*/url = msg.data.url;/'
mtfp "570: a website outside keeps its answer" 's/ && want !== p\.capability\)/ \&\& want === 1)/'
mtfp "570: no answer forgets the website" 's/let want = null;/let want = 0;/'
mtfp "570: a tap opens the website anew without a kept notification" 's/if \(!kept\)/if (false)/'
mtfp "570: a refused website gets the tap" 's/x\.capability === 1 && //'
mtfp "570: any address opens in the web app" 's/if \(await notifyBus\.sendRequestForResult\("MSBDWebApp:Inside", \{ url \}\)\)/if (true)/'
mtfp "570: a cleared cache forgets the answer" 's/const CLEARED_FLAGS = 1 \| 16 \| 64 \| 512;/const CLEARED_FLAGS = 1 | 2 | 16 | 64;/'
mtfp "570b: the permissions cleared alone leave the answer" 's/const CLEARED_FLAGS = 1 \| 16 \| 64 \| 512;/const CLEARED_FLAGS = 1 | 16 | 512;/'
mtfp "570: the web app's process does not hear of the clearing" 's/^      notifyBus\.sendRequest\("MSBDWebApp:Cleared", \{\}\);//'
[ $fails = 0 ] && echo "PASS  test-webappcookies: all" || { echo "FAIL  test-webappcookies"; exit 1; }
