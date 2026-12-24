#!/bin/bash
# Mac test of where Apple keeps its multitasking settings per iPadOS version, for our Windows & Multitasking page (common/AppleMultitaskingTable.h,
# test-applemultitasking.m; 1.6.0). 1.8.9.7 (17: Apple's Multitasking & Gestures row out of Settings' main list while our page shows it): the table
# with the hold switch on and off, the wiring in the Settings part (StatusBarSettingsRow.x) and our page (MSBRootListController.m), and made-to-fail
# copies of each that this test must catch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; fails=$((fails + 1)); }
# 1. the table and the link rewrite (C), hold switch on (as shipped) and off (1.8.9.6's 17)
tablecheck() {   # <dir with common/ and tools/> <label> -> 0 when both builds pass
  local d=$1 ok=0
  for v in 1 0; do
    clang -O2 -fobjc-arc -Wall -Wno-unused-function -DMSBD_AM17_HIDE_SHIPPED=$v -DMSBD_AM18_HIDE_SHIPPED=$v -framework Foundation -o "$W/tam$v" "$d/tools/test-applemultitasking.m" 2> "$W/cc.txt" || { cat "$W/cc.txt"; ok=1; continue; }
    "$W/tam$v" > "$W/out$v.txt" || ok=1
  done
  return $ok
}
if tablecheck .. real; then pass "table + links, hold switch on and off: $(tail -1 "$W/out1.txt"); $(tail -1 "$W/out0.txt")"; else cat "$W/out1.txt" "$W/out0.txt" 2>/dev/null | grep FAIL | head -20; fail "table + links"; fi
grep -q '^#define MSBD_AM17_HIDE_SHIPPED 1$' ../common/AppleMultitaskingTable.h && pass "hold switch MSBD_AM17_HIDE_SHIPPED ships on (1)" || fail "hold switch MSBD_AM17_HIDE_SHIPPED is not 1"
grep -q '^#define MSBD_AM18_HIDE_SHIPPED 1$' ../common/AppleMultitaskingTable.h && pass "hold switch MSBD_AM18_HIDE_SHIPPED ships on (1)" || fail "hold switch MSBD_AM18_HIDE_SHIPPED is not 1"

# 2. wiring (source checks): what the device rows rely on
R=../statusbar/macstatusbarsettings/StatusBarSettingsRow.x; P=../statusbar/macstatusbarprefs/MSBRootListController.m; A=../common/AppleMultitasking.h
wiring() {   # <row.x> <page.m> <AppleMultitasking.h> -> prints FAIL lines, returns their count
  local r=$1 p=$2 a=$3 n=0
  # the main list: Apple's row found the safe way and kept, never -specifierForID: / MSNEHideRows there (17.5.1 Apple Account row crash)
  awk '/^static void MSAMHideMain\(/,/^}/' "$r" > "$W/hm.txt"
  grep -q 'MSBDMLRowFor(list, specs, i, NO)' "$W/hm.txt" && grep -q 'MSAMKeep(i, sp)' "$W/hm.txt" && grep -q 'MSBDMLRemoveRow(list, sp)' "$W/hm.txt" \
    && ! grep -q 'specifierForID' "$W/hm.txt" && grep -q 'gMSAMMainOK' "$W/hm.txt" || { echo "FAIL  main list: Apple's row is found by MSBDMLRowFor, removed through the list and kept (gMSAMMainOK)"; n=$((n+1)); }
  grep -q 'if (MSAMIsMainList(list)) MSAMHideMain((PSListController \*)list, h); else MSNEHideRows(list, h);' "$r" || { echo "FAIL  MSAMHide: the main list never goes through MSNEHideRows"; n=$((n+1)); }
  grep -q 'return MSBDMLRowFor(l, \[l specifiers\], ident, NO) ?: MSAMKept(ident);' "$r" || { echo "FAIL  MSBDMainListRow: the kept row once Apple's is out of the list (title, icon, page)"; n=$((n+1)); }
  grep -q 'MSAMHideMainNow(list); return; }   // already there' "$r" && [ "$(grep -c '    MSAMHideMainNow(list);$' "$r")" = 1 ] || { echo "FAIL  InsertRow: Apple's row taken out once our rows are in (both ways out of InsertRow)"; n=$((n+1)); }
  # switch-off: Apple's row back by Settings' own rebuild, nothing kept; recheck on the line switches and the stock-bar note
  awk '/^static void MSAMRecheckMain\(void\) \{/,/^}/' "$r" > "$W/rc.txt"
  grep -q 'if (MSAMWanted(MSBDWindowsRowListed())) { MSAMHide((UIViewController \*)l); return; }' "$W/rc.txt" && grep -q 'if (!MSAMKeptDrop()) return;' "$W/rc.txt" && grep -q '\[l reloadSpecifiers\];' "$W/rc.txt" \
    || { echo "FAIL  MSAMRecheckMain: wanted -> hide; not wanted -> drop the kept rows and let Settings rebuild its list"; n=$((n+1)); }
  [ "$(grep -c 'MSAMRecheckMain();' "$r")" -ge 3 ] && grep -q '"com.besiktasliseba.macstatusbar/prefsChanged", &ts, dispatch_get_main_queue(), ^(int tok) { MSAMRecheckMain(); }' "$r" \
    || { echo "FAIL  recheck: on the line switches (now and 1.5 s later) and on the Status Bar page's note (stock status bar)"; n=$((n+1)); }
  # links and search: routed only while Apple's row is kept; search asks about our row instead, Apple's icon kept
  grep -q 'NSURL \*routed = MSAMRoute(url, fromSearch ? @"search" : @"link");' "$r" && grep -q '%orig(routed, animated, fromSearch, completion);' "$r" \
    && grep -q 'NSURL \*routed = MSAMRoute(url, @"open");' "$r" && grep -q '%orig(routed);' "$r" \
    || { echo "FAIL  links: both of Settings' URL handlers go through MSAMRoute"; n=$((n+1)); }
  awk '/^static NSURL \*MSAMRoute\(/,/^}/' "$r" > "$W/ro.txt"
  grep -q 'MSAMRewriteLink(MSAMOS(), s, ' "$W/ro.txt" && grep -q 'if (MSAMKept(i)) return YES;' "$W/ro.txt" && grep -q 'InsertRow(l)' "$W/ro.txt" \
    || { echo "FAIL  MSAMRoute: our rows in and Apple's out first, rewritten only while Apple's row is kept"; n=$((n+1)); }
  grep -q 'if (!MSAMKept(category)) return %orig;' "$r" && grep -q 'NSString \*ka = MSAMKept(a) ? kWindowsRowID : a, \*kb = MSAMKept(b) ? kWindowsRowID : b;' "$r" \
    && grep -q 'return %orig(controller, ka, kb);' "$r" && grep -q 'if (\[img isKindOfClass:\[UIImage class\]\]) return img;' "$r" \
    || { echo "FAIL  search: shown / order asked about our row, Apple's icon kept"; n=$((n+1)); }
  # only on 17 with the calls there (else Apple's row stays and no link can end on a missing row)
  grep -q 'if (fromMain && root && app && list && !MSBDG18Root()) {' "$r" && grep -q 'if (calls && links) {' "$r" && grep -q 'gMSAMMainOK = YES;' "$r" \
    || { echo "FAIL  ctor: hooks and taking out only on 17 with the list's calls and URL handler as expected"; n=$((n+1)); }
  # the search guard reads the kept rows under the lock (Settings' search may ask from its own queue)
  awk '/^static id MSAMKept\(/,/^}/' "$r" | grep -q 'os_unfair_lock_lock(&gMSAMKeptLock);' || { echo "FAIL  kept rows read under the lock"; n=$((n+1)); }
  # our page: Apple's page from Apple's own row (controllerForSpecifier: + showController:animate:, guarded), before the link row's way
  awk '/^- \(UIViewController \*\)msb_showAppleRow:/,/^}/' "$p" > "$W/sa.txt"
  grep -q '@"controllerForSpecifier:"' "$W/sa.txt" && grep -q '@"showController:animate:"' "$W/sa.txt" && [ "$(grep -c '@try' "$W/sa.txt")" = 2 ] \
    || { echo "FAIL  our page: Apple's page made from its own row and shown, each step guarded"; n=$((n+1)); }
  awk '/^- \(void\)tableView:\(UITableView \*\)tv didSelectRowAtIndexPath:/,/^}/' "$p" > "$W/ds.txt"
  head -6 "$W/ds.txt" | grep -q 'if (apple && \[self msb_showAppleRow:apple animated:YES\])' || { echo "FAIL  our page: a tap on the row shows Apple's page from Apple's row first"; n=$((n+1)); }
  grep -q 'if (\[self msb_windowsPage\] && \[path isKindOfClass:\[NSString class\]\] && \[path hasPrefix:@"MSAM_LINK_"\]) {' "$p" || { echo "FAIL  our page: a link to MSAM_LINK_<n> opens Apple's page"; n=$((n+1)); }
  grep -q 'if (appleRow) ((void (\*)(id, SEL, id, id))objc_msgSend)(spec, setProp, appleRow, @"msbdAppleRow");' "$a" && grep -q 'id row = MSAMMainListRow(appleRow ?: @(s->linkRow));' "$a" \
    || { echo "FAIL  the row: Apple's title / icon from its main-list row, and the row it stands for"; n=$((n+1)); }
  grep -q 'if (s->kind == MSAMRows ? MSAMEntryOK(n.intValue) : MSAMRouteOK(n.intValue)) \[out addObjectsFromArray:MSAMList(s->fromRows)\];' "$a" \
    || { echo "FAIL  MSAMHiddenOn: a page entry's row goes only where our page can show Apple's page"; n=$((n+1)); }
  # iPadOS 18 (0478b): asked with the same answer as 17's, and while our page can show Apple's page; looked at again on the same notes
  awk '/^__attribute__.*MSBDSidebar18AppleRow\(void\) \{/,/^}/' "$r" > "$W/ar.txt"
  grep -q '!MSAMWanted(MSBDWindowsRowListed())' "$W/ar.txt" && grep -q 'gMSAM18Route < 0 ? MSAMRouteLikely(e) : gMSAM18Route' "$W/ar.txt" && grep -q 'return nil;' "$W/ar.txt" \
    && grep -q 'gMSAM18Route = MSAMRouteOK(e);' "$r" \
    || { echo "FAIL  18: Apple's row goes only while our page is the place and can show Apple's page"; n=$((n+1)); }
  grep -q 'if (MSBDG18Root()) { MSAM18Look(); MSBDSidebar18Recheck(); return; }' "$W/rc.txt" \
    && grep -q '"com.besiktasliseba.macstatusbar/prefsChanged", &ts18, dispatch_get_main_queue(), ^(int tok) { MSAMRecheckMain(); }' "$r" \
    || { echo "FAIL  18: Apple's row back, or gone, on the same notes as on 17"; n=$((n+1)); }
  grep -q 'return \[main isKindOfClass:\[NSString class\]\] && \[main isEqualToString:@(kMSAMSources\[i\].page)\];' "$a" \
    || { echo "FAIL  18: before Apple's bundle is loaded its own word for its main class counts"; n=$((n+1)); }
  return $n
}
if out=$(wiring "$R" "$P" "$A"); then pass "wiring: main list, switch-off, links, search, our page, 18 (20 checks)"; else echo "$out"; fail "wiring"; fi

# 3. made-to-fail copies: each must be caught
mkdir -p "$W/m/common" "$W/m/tools"
mutant() {   # <label> <file: table|row|page|am> <perl -pe expression>
  local label=$1 which=$2 expr=$3 caught=0
  cp ../common/AppleMultitaskingTable.h ../common/AppleMultitasking.h "$W/m/common/"; cp test-applemultitasking.m "$W/m/tools/"
  cp "$R" "$W/m/row.x"; cp "$P" "$W/m/page.m"
  case $which in table) f="$W/m/common/AppleMultitaskingTable.h";; am) f="$W/m/common/AppleMultitasking.h";; row) f="$W/m/row.x";; page) f="$W/m/page.m";; esac
  cp "$f" "$f.orig"; perl -0pi -e "$expr" "$f"
  if cmp -s "$f" "$f.orig"; then fail "made-to-fail '$label': the change did not apply (test out of date)"; return; fi
  if [ $which = table ]; then tablecheck "$W/m" mutant || caught=1; fi
  wiring "$W/m/row.x" "$W/m/page.m" "$W/m/common/AppleMultitasking.h" > /dev/null || caught=1
  [ $caught = 1 ] && pass "made-to-fail caught: $label" || fail "made-to-fail NOT caught: $label"
}
mutant "17 entry back to a link row while the switch is on" table 's/\{\.os = 17, \.kind = MSAMPage,/{.os = 17, .kind = MSAMLink,/'
mutant "17 page entry takes General's row instead of the main list's" table 's/\.from = "PSUIPrefsListController", \.fromRows/.from = "PSGGeneralController", .fromRows/'
mutant "MSAMSourceTaking ignores page entries" table 's/\(s->kind != MSAMRows && s->kind != MSAMPage\) \|\| !s->from/s->kind != MSAMRows || !s->from/'
mutant "a link to Apple's row rewritten while the row is still in the list" table 's/if \(entry < 0 \|\| \(hidden && !hidden\(entry\)\)\) return link;/if (entry < 0) return link;/'
mutant "the link's own path dropped" table 's/NSString \*newPath = path\.length \? \[NSString stringWithFormat:@"%@\/%@", MSAMPageRowID\(entry\), path\] : MSAMPageRowID\(entry\);/NSString *newPath = MSAMPageRowID(entry);/'
mutant "root compared case-sensitively" table 's/if \(\[r caseInsensitiveCompare:root\] == NSOrderedSame\)/if ([r isEqualToString:root])/'
mutant "main list through MSNEHideRows (specifierForID: on 17.5.1)" row 's/if \(MSAMIsMainList\(list\)\) MSAMHideMain\(\(PSListController \*\)list, h\); else MSNEHideRows\(list, h\);/MSNEHideRows(list, h);/'
mutant "Apple's row removed but not kept" row 's/        MSAMKeep\(i, sp\);\n//'
mutant "MSBDMainListRow without the kept row" row 's/ \?: MSAMKept\(ident\);   \/\/ \(never the row/;   \/\/ (never the row/'
mutant "switch-off leaves Apple's row out" row 's/    \[l reloadSpecifiers\];\n//'
mutant "no recheck on the stock-bar note" row 's/\^\(int tok\) \{ MSAMRecheckMain\(\); \}\);/^(int tok) { });/'
mutant "search shows the hidden category as hidden" row 's/if \(!MSAMKept\(category\)\) return %orig;\n    return %orig\(controller, kWindowsRowID\);/return %orig;/'
mutant "links not routed from search" row 's/%orig\(routed, animated, fromSearch, completion\);/%orig;/'
mutant "taken out on every version with no type check" row 's/if \(calls && links\) \{/if (1) {/'
mutant "kept rows read without the lock" row 's/(static id MSAMKept\(NSString \*ident\) \{.*?)os_unfair_lock_lock\(&gMSAMKeptLock\);/$1/s'
mutant "our page makes its own page instead of Apple's row" page 's/if \(apple && \[self msb_showAppleRow:apple animated:YES\]\) \{ \[tv deselectRowAtIndexPath:ip animated:YES\]; return; \}\n//'
mutant "controllerForSpecifier: unguarded" page 's/\@try \{ c = \(\(id \(\*\)\(id, SEL, id\)\)objc_msgSend\)\(self, make, apple\); \} \@catch \(NSException \*e\) \{ MSBURLLog\(\[NSString stringWithFormat:@"Apple.s page: not made \(%@\)", e\.reason\]\); return nil; \}/c = ((id (*)(id, SEL, id))objc_msgSend)(self, make, apple);/'
mutant "MSAM_LINK_ links not taken by our page" page 's/\[path hasPrefix:@"MSAM_LINK_"\]\) \{/[path hasPrefix:@"MSAM_LINK_X"]) {/'
mutant "hidden even when our page cannot show Apple's page" am 's/if \(s->kind == MSAMRows \? MSAMEntryOK\(n\.intValue\) : MSAMRouteOK\(n\.intValue\)\)/if (s->kind == MSAMRows ? MSAMEntryOK(n.intValue) : YES)/'
mutant "the row forgets which Apple row it stands for" am 's/    if \(appleRow\) \(\(void \(\*\)\(id, SEL, id, id\)\)objc_msgSend\)\(spec, setProp, appleRow, @"msbdAppleRow"\);\n//'
mutant "18: Apple's sidebar row by another name" table 's/\.sidebar = "multitaskingAndGestures"/.sidebar = "Multitasking & Gestures"/'
mutant "18: Apple's row gone although our page is not the place" row 's/if \(e < 0 \|\| !MSAMWanted\(MSBDWindowsRowListed\(\)\) \|\| !\(gMSAM18Route/if (e < 0 || !(gMSAM18Route/'
mutant "18: Apple's row gone although our page cannot show its page" row 's/ \|\| !\(gMSAM18Route < 0 \? MSAMRouteLikely\(e\) : gMSAM18Route\)\) return nil;/) return nil;/'
mutant "18: no recheck on the stock-bar note" row 's/&ts18, dispatch_get_main_queue\(\), \^\(int tok\) \{ MSAMRecheckMain\(\); \}/&ts18, dispatch_get_main_queue(), ^(int tok) { }/'
[ $fails = 0 ] && echo "test-applemultitasking: ALL PASSED" || { echo "test-applemultitasking: $fails FAILED"; exit 1; }
