#!/bin/bash
# FEATURE: webapps
# Mac test of Web Apps' pure notification and badge rules (common/WebAppBadgeRule.h, test-webappbadge.m): badge clamp/clear/flag/normalization,
# the title count marker ("(3) Inbox", "[12] Mail", "(99+)"), which badge source wins, the permission state machine (asked once, abort recovery,
# Clear Website Data without silent re-grant, system sync, prompt kind, effective delivery, what the engine keeps for a website), and cleaned, bounded, traversal-free, in-scope
# notification payloads. Runs under both -O2 and ASan+UBSan, then strict exit-1 made-to-fail copies, then standalone compile and wiring checks (570: appbridge/WebAppNotify.m is the only user).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-webappbadge.XXXXXX"); trap 'rm -rf "$W"' EXIT
FLAGS="-fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -I../common -framework Foundation"
CC_ASAN="clang -O1 $FLAGS -fsanitize=address,undefined -fno-sanitize-recover=undefined -fno-omit-frame-pointer"
CC_OPT="clang -O2 $FLAGS"
CC_MTF=(clang -O0 $FLAGS)
printf '#import <Foundation/Foundation.h>\n' > "$W/fnd.h"
if clang -O0 -fobjc-arc -x objective-c-header "$W/fnd.h" -o "$W/fnd.pch" > /dev/null 2>&1; then
  CC_MTF+=(-include-pch "$W/fnd.pch")
fi
$CC_OPT -o "$W/twb-opt" test-webappbadge.m
"$W/twb-opt"
$CC_ASAN -o "$W/twb" test-webappbadge.m
ASAN_OPTIONS=detect_leaks=0 "$W/twb"
fails=0
fail_names=""
H=../common/WebAppBadgeRule.h
mtf() {   # $1 name, $2 a filter on WebAppBadgeRule.h (stdin to stdout) that takes one part of the rules out
  "$2" < "$H" > "$W/wb.h"
  if cmp -s "$W/wb.h" "$H"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; fail_names="$fail_names [$1:noop]"; return; fi
  if ! "${CC_MTF[@]}" -DWB_HEADER="\"$W/wb.h\"" -o "$W/twbm" test-webappbadge.m > /dev/null 2>&1; then echo "FAIL  made-to-fail ($1): the copy did not compile"; fails=1; fail_names="$fail_names [$1:cc]"; return; fi
  set +e
  "$W/twbm" > "$W/out.txt" 2>&1
  rc=$?
  set -e
  if [ "$rc" = 1 ] && grep -q '^FAIL ' "$W/out.txt"; then echo "PASS  made-to-fail ($1): caught"
  else echo "FAIL  made-to-fail ($1): not caught (rc $rc)"; fails=1; fail_names="$fail_names [$1:rc=$rc]"; fi
}
# badge value
clamp()        { sed 's/if (count > kMSBDWebAppBadgeMax) { count = kMSBDWebAppBadgeMax; overflow = YES; }/if (count > kMSBDWebAppBadgeMax) { overflow = YES; }/'; }
zerooverflow() { sed 's/if (count < kMSBDWebAppBadgeMax) overflow = NO;/(void)0;/'; }
zeronotclear() { sed 's/if (n <= 0) return MSBDWebAppBadgeClear();/if (n <= 0) return MSBDWebAppBadgeMake(1, NO);/'; }
rawisclear()   { sed 's/return MSBDWebAppBadgeMake(b.count, b.overflow).count == 0;/return b.count == 0;/'; }
rawequal()     { sed 's/a = MSBDWebAppBadgeMake(a.count, a.overflow);/(void)0;/'; }
textclamp()    { sed 's/if (b.overflow) return @"99+";/if (0 \&\& b.overflow) return @"99+";/'; }
# title count
brackets()     { sed "s/open != '(' && open != '\['/open != '('/"; }
closing()      { sed 's/if (j >= n || \[t characterAtIndex:j\] != close) return NO;/if (j >= n || ([t characterAtIndex:j] != close \&\& 0)) return NO;/'; }
nogap()        { sed 's/if (!digits) return NO;/(void)digits;/'; }
pluszero()     { sed 's/if (plus && !big && value == 0) return NO;/(void)plus;/'; }
digitcap()     { sed 's/if (digits >= kMSBDWebAppTitleMaxDigits) return NO;/if (digits >= kMSBDWebAppTitleMaxDigits \&\& 0) return NO;/'; }
plusconsume()  { sed 's/{ plus = YES; j++; }/{ plus = YES; }/'; }
leadws()       { sed 's/while (i < n && i < kMSBDWebAppTitleMaxLeadSpaces && /while (0 \&\& i < kMSBDWebAppTitleMaxLeadSpaces \&\& /'; }
# which badge wins
apilose()      { sed 's/if (apiUsed) return/if (apiUsed \&\& 0) return/'; }
titlestale()   { sed 's/if (titleFound) return/if (titleFound || 1) return/'; }
# permission
askagain()     { sed 's/return state == MSBDWebAppNotifyNotAsked ? MSBDWebAppNotifyAsking : state;/(void)state; return MSBDWebAppNotifyAsking;/'; }
lateanswer()   { sed 's/if (state != MSBDWebAppNotifyAsking) return state;/if (state != MSBDWebAppNotifyAsking \&\& 0) return state;/'; }
noabort()      { sed 's/return state == MSBDWebAppNotifyAsking ? MSBDWebAppNotifyNotAsked : state;/return state;/'; }
provisional()  { sed 's/        || systemStatus == MSBDWebAppSystemAuthProvisional/        || systemStatus == 9999/'; }
askingnd()     { sed 's/return state == MSBDWebAppNotifyAsking ? MSBDWebAppNotifyAsking : MSBDWebAppNotifyNotAsked;/return MSBDWebAppNotifyNotAsked;/'; }
syncundo()     { sed 's/^        return MSBDWebAppNotifyNotAsked;/        return MSBDWebAppNotifyGranted;/'; }
syncinappdeny(){ sed 's/return prevSystemStatus == MSBDWebAppSystemAuthDenied ? MSBDWebAppNotifyGranted : MSBDWebAppNotifyDenied;/(void)prevSystemStatus; return MSBDWebAppNotifyGranted;/'; }
noinappprompt(){ sed 's/if (MSBDWebAppNotifySystemIsAuthorized(systemStatus)) return MSBDWebAppNotifyPromptInApp;/if (0 \&\& MSBDWebAppNotifySystemIsAuthorized(systemStatus)) return MSBDWebAppNotifyPromptInApp;/'; }
noclear()      { sed 's/static inline int MSBDWebAppNotifyCleared(int state) { (void)state; return MSBDWebAppNotifyNotAsked; }/static inline int MSBDWebAppNotifyCleared(int state) { return state; }/'; }
deliversall()  { sed 's/static inline BOOL MSBDWebAppNotifyDelivers(int state) { return state == MSBDWebAppNotifyGranted; }/static inline BOOL MSBDWebAppNotifyDelivers(int state) { return state != MSBDWebAppNotifyDenied; }/'; }
effdelivers()  { sed 's/return state == MSBDWebAppNotifyGranted && MSBDWebAppNotifySystemIsAuthorized(systemStatus);/(void)systemStatus; return state == MSBDWebAppNotifyGranted;/'; }
promptagain()  { sed 's/static inline BOOL MSBDWebAppNotifyPrompts(int state) { return state == MSBDWebAppNotifyNotAsked; }/static inline BOOL MSBDWebAppNotifyPrompts(int state) { return state != MSBDWebAppNotifyGranted; }/'; }
# text cleaning
nobidi()       { sed 's/static inline BOOL MSBDWebAppNotifyHiddenChar(unichar c) {/static inline BOOL MSBDWebAppNotifyHiddenChar(unichar c) { (void)c; return NO;/'; }
nospace()      { sed 's/if (hasNonSpace) pendingCleanSpace = YES;/if (0 \&\& hasNonSpace) pendingCleanSpace = YES;/'; }
leadtrail()    { sed -e 's/if (hasNonSpace) pendingCleanSpace = YES;/if (hasNonSpace || !hasNonSpace) pendingCleanSpace = YES;/' -e 's/if (any) pendingSpace = YES;/if (any || !any) pendingSpace = YES;/g'; }
nochars()      { sed 's/if (addChars > maxChars - chars || addBytes > maxBytes - bytes) break;/if ((addChars > maxChars - chars \&\& 0) || addBytes > maxBytes - bytes) break;/'; }
nobytes()      { sed 's/if (addChars > maxChars - chars || addBytes > maxBytes - bytes) break;/if (addChars > maxChars - chars || (addBytes > maxBytes - bytes \&\& 0)) break;/'; }
keeplone()     { sed 's/if (CFStringIsSurrogateHighCharacter(c)) {/if (0 \&\& CFStringIsSurrogateHighCharacter(c)) {/'; }
baretag()      { sed 's/if (!inFlagSeq) continue;/if (0 \&\& !inFlagSeq) continue;/'; }
# payload
noscope()      { sed 's/MSBDWebAppScopeContains(scope, [^)]*)/(scope != nil || scope == nil)/g'; }
nopathsafe()   { sed 's/if (!MSBDWebAppNotifyPathSafe(c.percentEncodedPath)) return NO;/(void)c;/'; }
nouser()       { sed 's/if (!c || c.user || c.password || c.percentEncodedUser || c.percentEncodedPassword) return NO;/if (!c) return NO;/'; }
nolongurl()    { sed 's/ || utf8.length > kMSBDWebAppNotifyURLMaxBytes//'; }
nobackslash()  { sed -e 's/if (\[u rangeOfString.*NSNotFound) return NO;/(void)u;/' -e 's/if (\[lower rangeOfString:@"%5c"\].location != NSNotFound) return NO;/(void)lower;/'; }
noctrlurl()    { sed 's/if (\[u rangeOfCharacterFromSet:\[NSCharacterSet controlCharacterSet\]\].location != NSNotFound) return NO;/(void)u;/'; }
nowhitespace() { sed 's/if (\[u rangeOfCharacterFromSet:\[NSCharacterSet whitespaceAndNewlineCharacterSet\]\].location != NSNotFound) return NO;/(void)u;/'; }
anyport()      { sed 's/ || port != digits\.integerValue) continue;/) continue;/'; }
endsalike()    { sed 's/\[host hasSuffix:\[@"\." stringByAppendingString:h\]\]))) return YES;/[host hasSuffix:h])) return YES;/; s/(sub \&\& \[host hasSuffix:\[@"\." stringByAppendingString:h\]\])) return YES;/(sub \&\& [host hasSuffix:h])) return YES;/'; }
nothttps()     { sed 's/ || !\[scheme isEqualToString:@"https"\] || port != / || port != /'; }
noscheme()     { sed 's/ || !\[u hasPrefix:@"https:\/\/"\]//'; }
nostartcheck() { sed 's/NSString \*start = MSBDWebAppNotifyURLUsable(startURL, scope) ? (NSString \*)startURL : nil;/NSString *start = [startURL isKindOfClass:[NSString class]] ? (NSString *)startURL : nil;/'; }
noappname()    { sed 's/if (!t.length) t = MSBDWebAppNotifyCleanText(appName, kMSBDWebAppNotifyTitleMaxChars, kMSBDWebAppNotifyTitleMaxBytes);/(void)appName;/'; }
nowebapp()     { sed 's/if (!t.length) t = @"Web App";/(void)0;/'; }
emptytag()     { sed 's/if (outTag) \*outTag = g.length ? g : nil;/if (outTag) *outTag = g;/'; }
mtf "the badge clamp removed (150 stays 150)" clamp
mtf "overflow below 99 allowed" zerooverflow
mtf "setAppBadge(0) shows 1 instead of clearing" zeronotclear
mtf "IsClear skips negative normalization" rawisclear
mtf "Equal skips normalization" rawequal
mtf "badge text drops 99+ overflow text" textclamp
mtf "square brackets not read" brackets
mtf "closing bracket not matched" closing
mtf "empty brackets read as a count" nogap
mtf "(0+) accepted" pluszero
mtf "very long digit runs accepted" digitcap
mtf "the + after the digits not read" plusconsume
mtf "leading spaces before the marker not skipped" leadws
mtf "title count wins over the API" apilose
mtf "stale title value shown when no marker" titlestale
mtf "a page asking again re-prompts" askagain
mtf "a late answer flips a decision" lateanswer
mtf "aborted prompt leaves Asking wedged" noabort
mtf "provisional not treated as granted" provisional
mtf "not determined while asking forgets the prompt" askingnd
mtf "sync silently undoes Clear Website Data" syncundo
mtf "sync silently overrides in-app denial" syncinappdeny
mtf "post-clear in-app prompt suppressed" noinappprompt
mtf "Clear Website Data keeps the decision" noclear
mtf "not asked counted as delivering" deliversall
mtf "effective delivery ignores system auth" effdelivers
mtf "denied still prompts" promptagain
sitescope()    { sed 's/^    if (!inScope) return 2;$/    (void)inScope;/'; }
siteasks()     { sed 's/return state == MSBDWebAppNotifyGranted ? 1 : state == MSBDWebAppNotifyDenied ? 2 : 0;/return state == MSBDWebAppNotifyGranted ? 1 : 2;/'; }
mtf "570: a website outside the web app is not refused" sitescope
mtf "570: never asked is kept as a no" siteasks
mtf "bidi and invisible controls kept" nobidi
mtf "whitespace not collapsed" nospace
mtf "leading space kept" leadtrail
mtf "character cap removed" nochars
mtf "byte cap removed" nobytes
mtf "lone surrogate handling removed" keeplone
mtf "standalone Unicode Tag kept" baretag
mtf "tap URL outside the scope accepted" noscope
mtf "path traversal dot-segment accepted" nopathsafe
mtf "user name in the tap URL accepted" nouser
mtf "over-long tap URL accepted" nolongurl
mtf "backslash in the tap URL accepted" nobackslash
mtf "control characters in the tap URL accepted" noctrlurl
mtf "whitespace in the tap URL accepted" nowhitespace
mtf "a notification of the same host on another port accepted" anyport
mtf "a notification of a website that only ends alike accepted" endsalike
mtf "an entry without https counts for a notification" nothttps
mtf "non-https tap URL accepted" noscheme
mtf "unsafe start address accepted" nostartcheck
mtf "empty title does not fall back to the app name" noappname
mtf "no Web App fallback title" nowebapp
mtf "empty tag kept as an empty string" emptytag
# wiring: Foundation only, standalone-compiling, one user
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "the rules are Foundation only (no UIKit, UserNotifications, substrate or hooks)" \
  "! grep -nE '#(import|include) <(UIKit|UserNotifications|substrate)|@import (UIKit|UserNotifications)|%hook|MSHook' $H"
check "the header standalone-compiles (-std=c11 -Wall -Wextra -Werror as Objective-C)" \
  "printf '#import \"WebAppBadgeRule.h\"\n' > \"\$W/alone.m\" && clang -fsyntax-only -fobjc-arc -std=c11 -Wall -Wextra -Werror -I../common \"\$W/alone.m\""
inc=$(grep -rln --include='*.h' --include='*.m' --include='*.x' --include='*.xm' --include='*.c' --include='*.mm' --include='*.swift' '#\(include\|import\).*WebAppBadgeRule\.h' .. | grep -v -e '^\.\./tools/test-webappbadge' -e '^\.\./common/WebAppBadgeRule\.h$' | sort | tr '\n' ' ')
check "570: used by the web app's own process and nothing else" \
  "[ \"$inc\" = '../appbridge/WebAppNotify.m ../tools/test-webappnotify.m ' ] || [ \"$inc\" = '../appbridge/WebAppNotify.m ' ]"
check "the header calls MSBDWebAppNotifyURLCharsOK inside MSBDWebAppNotifyURLUsable" \
  "grep -q 'if (!MSBDWebAppNotifyURLCharsOK(u)) return NO;' $H"
check "the test script is executable" "[ -x test-webappbadge.sh ]"
[ $fails = 0 ] && echo "test-webappbadge: all checks pass" || { echo "test-webappbadge: checks FAILED:$fail_names"; exit 1; }
