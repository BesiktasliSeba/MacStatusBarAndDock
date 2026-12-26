#!/bin/bash
# FEATURE: webapps
# Mac test of the web apps' record and request / answer (1.9.0 WA0, common/WebAppRecord.h, test-webapprecord.m): round trip through a real file,
# exact id + path (no prefix, no other spelling), no links (the record, the bundle), ids never reused, the requests the root helper accepts and
# the answer to our own request only. Then made-to-fail copies of the header, each of which the compiled checks must catch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -framework CoreFoundation"
$CC -o "$W/twrec" test-webapprecord.m
"$W/twrec"
fails=0
H=../common/WebAppRecord.h
mtf() {   # $1 name, $2 a filter on WebAppRecord.h (stdin to stdout) that takes one part of the rules out
  "$2" < $H > "$W/wrec.h"
  if cmp -s "$W/wrec.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  sed -i '' 's|#include "WebAppsRule.h"|#include "'"$PWD"'/../common/WebAppsRule.h"|' "$W/wrec.h"
  if $CC -DWREC_HEADER="\"$W/wrec.h\"" -o "$W/twrecm" test-webapprecord.m > /dev/null 2>&1 && ! "$W/twrecm" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
prefix() { sed 's/return e \&\& p \&\& \[e\[@"path"\] isEqualToString:p\];/return e \&\& p \&\& [p hasPrefix:e[@"path"]];/'; }
follow() { sed 's/O_RDONLY | O_NOFOLLOW | O_CLOEXEC/O_RDONLY | O_CLOEXEC/'; }
reuse() { sed '/if (\[gone containsObject:i\]) MSBD_WR_NIL(@"an entry.s id is retired");/d'; }
anyowner() { sed 's/else if (st.st_uid != owner || (st.st_mode \& (S_IWGRP | S_IWOTH)))/else if (0)/'; }
oldreq() { sed 's/age > kMSBDWebAppRequestLife/age > 1e9/'; }
mtf "a path matched by its prefix" prefix
mtf "the record read through a link" follow
mtf "a retired id given again" reuse
mtf "a record of any owner and mode" anyowner
anykey() { sed 's/if (keep \&\& !\[keep isEqual:@YES\]) MSBD_WR_NO/if (keep \&\& 0) MSBD_WR_NO/'; }
anyset() { sed 's/if (\[key isEqual:@"keepRunning"\]) return \[value isEqual:@"on"\] || \[value isEqual:@"off"\];/if ([key isEqual:@"keepRunning"]) return YES;/'; }
mtf "a request of any age" oldreq
mtf "WA4: any keepRunning value in an entry" anykey
mtf "WA4: any keepRunning value in a set" anyset
anyscheme() { sed 's/if (!\[lower hasPrefix:@"https:\/\/"\] \&\& !\[lower hasPrefix:@"http:\/\/"\])/(void)lower; if (0)/'; }
anytarget() { sed 's/\[target isEqualToString:MSBDWebAppPathForID(appID)\];/[target hasSuffix:[appID stringByAppendingString:@".app"]];/'; }
mtf "WA5: Add to Dock offered for any page (about:, a reader view)" anyscheme
mtf "WA5: an alias of another spelling or folder taken as the app's" anytarget
anysite() { sed 's/BOOL site = \[args0\[@"from"\] isEqual:@"site"\] || \[args0\[@"from"\] isEqual:@"site-auto"\] || \[args0\[@"from"\] isEqual:@"pending"\];/BOOL site = args0[@"from"] != nil;/'; }
notsquare() { sed 's/if (w != h || w < 16 || w > 1024) return -1;/if (w < 16 || w > 1024 || h == 0) return -1;/'; }
mtf "WA6: an icon from anywhere" anysite
nopad() { sed 's/^    for (int pad = 0; pad < 2; pad++) {   \/\/ (base64'"'"'s padding, as a link made elsewhere may carry it: put back below)$/    for (int pad = 0; pad < 0; pad++) {/'; }
anypad() { sed 's/^    for (int pad = 0; pad < 2; pad++) {   \/\/ (base64'"'"'s padding, as a link made elsewhere may carry it: put back below)$/    for (int pad = 0; pad < 3; pad++) {/'; }
mtf "S6b: a padded link refused (the 17.5.1 row's S6b)" nopad
mtf "S6b: three padding characters read" anypad
mtf "WA6: a picture that is not square taken" notsquare
renameall() { sed 's/        if (!\[e\[@"id"\] isEqualToString:appID\]) { \[apps addObject:e\]; continue; }$/        if (0) { [apps addObject:e]; continue; }/'; }
renameany() { sed 's/if (args0.count != 2 || !MSBDWebAppIsID(args0\[@"app"\]) || !MSBDWebAppNameValid(args0\[@"name"\])) MSBD_RQ_NO(@"a rename/if (args0.count != 2 || !MSBDWebAppIsID(args0[@"app"])) MSBD_RQ_NO(@"a rename/'; }
laterquiet() { sed 's/    if (\[line hasPrefix:@"ok later"\]) {   \/\/ (291d/    if ([line hasPrefix:@"ok later"] \&\& 0) {   \/\/ (291d/'; }
hidedel() { sed 's/if (deleted) \*deleted = choice == MSBDWebAppHomeDeleteDelete \&\& \[toolLine isEqualToString:@"ok"\];/if (deleted) *deleted = choice == MSBDWebAppHomeDeleteDelete;/'; }
mtf "307: a rename changes every app's name" renameall
mtf "307: a rename request with any name taken" renameany
mtf "307: ok later said as an error" laterquiet
mtf "307: the icon goes although the tool did not delete the app" hidedel
recordkey() { sed 's/if (!MSBDWebAppSettingValid(key, value) || \[key isEqual:@kMSBDWebAppNotifyKey\])/if (!MSBDWebAppSettingValid(key, value))/'; }
anytrue() { sed 's/return \[v isKindOfClass:\[NSNumber class\]\] \&\& CFGetTypeID((__bridge CFTypeRef)v) == CFBooleanGetTypeID() \&\& \[v boolValue\];/return [v isKindOfClass:[NSNumber class]] \&\& [v boolValue];/'; }
owndrops() { sed 's/NSMutableDictionary \*m = \[ours isKindOfClass:\[NSDictionary class\]\] ? \[ours mutableCopy\] : \[NSMutableDictionary dictionary\];/NSMutableDictionary *m = [NSMutableDictionary dictionary]; (void)ours;/'; }
mtf "570: the switch written into the record (an older version would refuse all web apps)" recordkey
mtf "570: a number counts as on" anytrue
mtf "570: the switch drops the template's stamp" owndrops
pruneall() { sed 's/if (MSBDWebAppIsID(b) \&\& !MSBDWebAppEntryForID(record, b)) continue;/if (MSBDWebAppIsID(b)) continue;/'; }
mtf "375: every web app id dropped from the prewarm quit set, installed ones too" pruneall
[ $fails = 0 ] && echo "test-webapprecord: all wiring checks pass" || { echo "test-webapprecord: wiring checks FAILED"; exit 1; }
