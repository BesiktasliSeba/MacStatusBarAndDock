#!/bin/bash
# test-displaynames.sh: displays told apart by size, and renamed (1.9.5.2): test-displaynames.m over the real headers, the places that show a display's name,
# then copies with one thing broken, which must fail.
cd "$(dirname "$0")" || exit 1
P=com.besiktasliseba.msbdtest.dispnames.$$; W=$(mktemp -d)
cleanpf() { for f in "$HOME/Library/Preferences/$P".*.plist; do [ -f "$f" ] || continue; defaults delete "$(basename "$f" .plist)" >/dev/null 2>&1; rm -f "$f"; done; }
trap 'rm -rf "$W"; cleanpf' EXIT
fails=0; n=0
check() { if (eval "$2"); then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
run() {   # <dir with common/>: 0 passed, 1 failed, 99 not built
  n=$((n + 1)); mkdir -p "$1/tools"; cp test-displaynames.m "$1/tools/"
  clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -DMSBD_DISP_DOMAIN="\"$P.$n\"" -DMSBD_DISP_MSB_DOMAIN="\"$P.$n.msb\"" -DMSBD_DISP_DOCK_DOMAIN="\"$P.$n.dock\"" \
    -DMSBD_GUARD_RECENT="\"$W/recent-$n\"" -o "$1/t" "$1/tools/test-displaynames.m" 2> "$1/cc" || { cat "$1/cc"; return 99; }
  "$1/t"
}
mkdir -p "$W/a"; cp -R ../common "$W/a/common"
run "$W/a" > "$W/a.out" || fails=1
cat "$W/a.out"
# ---- the places
PAGE=../statusbar/macstatusbarprefs/MSBDisplaysController.m; CELLS=../statusbar/macstatusbarprefs/MSBDisplaysCells.m; REG=../statusbar/MSBDDisplayRegistry.m; SB=../statusbar/DisplayPrefs.h
check "a display is named by the one function everywhere (its own name only where the user's is edited)" \
  "[ \$(cat $PAGE $CELLS $REG ../statusbar/*.x ../statusbar/*.m | grep -c 'MSBDDispStoreOwnName(') = 2 ] && [ \$(grep -c 'MSBDDispStoreName(\|MSBDDispStoreTold(\|MSBDispWhich(' $PAGE) -ge 8 ] && [ \$(grep -c 'stringWithFormat:TX(@\"\(Forget %@?\|Same Display as %@?\|Same Display as %@.u2026\)\"), MSBDispWhich(' $PAGE) = 3 ] && [ \$(grep -c 'MSBDDispStoreName(' $REG) = 3 ]"
check "the Display menu and the Display Settings window have the line under the name" "[ \$(grep -c 'NSString \*mode = DMDispLineText(' $REG) = 2 ]"
menurow() {   # <MSBDDisplayRegistry.m>: the menu's first row is the name alone, the size and picture size a row under it
  fn '__attribute__((noinline)) static void DMDispMenuOpen(UIButton *btn) {' "$1" > "$W/mr" && grep -qF 'NSString *line = MSBDDispStoreName(MSBDDispStoreAll(), display);' "$W/mr" && ! grep -q ' line = \[NSString' "$W/mr" \
    && [ "$(grep -A1 -F 'initWithTitle:line enabled:NO' "$W/mr" | grep -cF 'if (mode.length) [items addObject:[[DMRow alloc] initWithTitle:mode enabled:NO handler:nil]];')" = 1 ]
}
check "the Display menu: the name, and under it the size and picture size (one row for both was cut off)" "menurow $REG"
sed 's/^    if (mode.length) \[items addObject.*$/    if (mode.length) line = [NSString stringWithFormat:@"%@  %@", line, mode];/' $REG > "$W/reg1"
check "made to fail: both in one row" "! cmp -s $REG $W/reg1 && ! menurow $W/reg1"
menu15() { fn 'static void DMDispMenuOpenExt15(UIButton *btn) {' "$1" > "$W/m15"; grep -qF 'if (named) line = MSBDDispStoreName(MSBDDispStoreAll(), display);' "$W/m15" && grep -qF '*display = gDMDispLayerOn ? DMDispMenuDisplayOf(btn) : nil;' "$W/m15" \
  && [ "$(grep -A1 -F 'initWithTitle:line enabled:NO' "$W/m15" | grep -cF 'if (named && size.length) [items addObject:[[DMRow alloc] initWithTitle:size enabled:NO handler:nil]];')" = 1 ]; }
check "  ... the extended desktop's own menu on iPadOS 15 the same" "menu15 $REG"
sed '/^    if (named) line = MSBDDispStoreName/d' $REG > "$W/reg15"
check "made to fail: that menu without the name" "! cmp -s $REG $W/reg15 && ! menu15 $W/reg15"
check "Name is on a connected display's page (iPadOS 15 and 16 on) and on a remembered one's" "[ \$(grep -c 'addObject:MSBDispNameRow(self, all, ' $PAGE) = 3 ]"
check "Return and leaving the page write it; the page is not built again while it is typed" \
  "fn '- (BOOL)textFieldShouldReturn:' $CELLS | grep -q . || grep -q 'textFieldShouldReturn:(UITextField \*)f { \[f resignFirstResponder\]; return NO; }' $CELLS; [ \$(grep -c 'viewWillDisappear:(BOOL)animated { \[self.view endEditing:YES\];' $PAGE) = 2 ] && [ \$(grep -c 'if (MSBDispTyping(self)) return;\|if (!MSBDispTyping(self)) {' $PAGE) = 2 ]"
check "the 9th display never pushes out one that has a name before a plain one; two at once are noted as two" \
  "fn 'static BOOL DMDispHasOwn(' $SB | grep -q 'MSBDDispStoreGivenName(all, display)' && fn '__attribute__((noinline)) static void DMDispRegistryUpdate(' $SB | grep -q 'info\[@MSBD_DISP_WITH_KEY\] = '"
check "joining and forgetting ask first" "grep -q 'message:TX(@MSBD_DISP_TEXT_SAME_ASK)' $PAGE && [ \$(grep -c 'MSBDDispStoreJoin(' $PAGE) = 1 ]"
# ---- made to fail
mutant() {   # <what> <file> <text> <in its place>
  local d; d=$(mktemp -d "$W/m.XXXXXX"); cp -R ../common "$d/common"
  python3 -I -c 'import sys; p,a,b=sys.argv[1:]; s=open(p).read(); assert s.count(a)==1, "place not found: "+a; open(p,"w").write(s.replace(a,b))' "$d/common/$2" "$3" "$4" || { fails=1; echo "FAIL  made to fail: $1"; return; }
  run "$d" > "$d/out" 2>&1; local r=$?
  if [ $r = 1 ]; then echo "PASS  made to fail: $1"; else echo "FAIL  made to fail: $1 (rc $r)"; fails=1; fi
}
DP=DisplayPrefs.h; ST=DisplayRowStore.h
mutant "a size rounded to the nearest inch" $DP 'int up = (int)ceil(d - 0.25);' 'int up = (int)floor(d + 0.5);'
mutant "sizes nobody sells" $DP 'i < sizeof(sold) / sizeof(sold[0]); i++' 'i < 0; i++'
mutant "a shape taken for a size" $DP '((wcm == 16 || wcm == 160) && (hcm * 16 == wcm * 9 || hcm * 16 == wcm * 10))' '0'
mutant "a random id read as an EDID" $DP 'if (n != 16 || b[10] != 1 || b[11] > 4 || (b[0] & 0x80)) return false;' 'if (n != 16) return false;'
mutant "TVOut shown" $DP 'strcmp(name, "TVOut") == 0 || ' ''
mutant "two TVs with two serial numbers taken for one" $DP ' || (x.serial && y.serial && x.serial != y.serial)' ''
mutant "no year where two read the same" $ST 'if (!by) return' 'if (!by) return @""; if (0) return'
mutant "the numbers by who was there last" $ST 'id fa = MSBDDispStoreInfo(all, a)[@"firstSeen"], fb = MSBDDispStoreInfo(all, b)[@"firstSeen"];' 'id fa = MSBDDispStoreInfo(all, a)[@"lastSeen"], fb = MSBDDispStoreInfo(all, b)[@"lastSeen"];'
mutant "iPadOS's name over the user's" $ST 'return MSBDDispStoreGivenName(all, d) ?: MSBDDispStoreOwnName(MSBDDispStoreInfo(all, d)); };' 'return MSBDDispStoreOwnName(MSBDDispStoreInfo(all, d)); };'
mutant "a name written for a display forgotten meanwhile" $ST 'if (!info || !MSBDDispKeyValid(display.UTF8String)) return NO;' 'if (!MSBDDispKeyValid(display.UTF8String)) return NO;'
mutant "its own name kept as the user's" $ST 'if ([n isEqualToString:MSBDDispStoreOwnName(info)] || [n isEqualToString:MSBDDispNameClean(MSBDDispStoreOwnName(info))]) n = nil;' ''
mutant "a name without an end" $ST 'if (++n > MSBD_DISP_NAME_MAX) {' 'if (++n > 100 * MSBD_DISP_NAME_MAX) {'
mutant "control characters in a name" $ST 'if (u < 0x20 || (u >= 0x7F' 'if ((u >= 0x7F'
mutant "two that were connected together offered as one" $ST ' && ![with(display) containsObject:d] && ![with(d) containsObject:display]' ' && with'
mutant "joined: the older settings stay" $ST '[order indexOfObject:a] < [order indexOfObject:b] ? a : b' '[order indexOfObject:a] < [order indexOfObject:b] ? b : a'
mutant "joined: what only the older one had is thrown away" $ST 'if (!to || !had || MSBDDispRowForm(r, all[to])) continue;' 'if (!to || !had || had) continue;'
mutant "joined: the older one's setting over the newer one's" $ST 'if (!to || !had || MSBDDispRowForm(r, all[to])) continue;' 'if (!to || !had) continue;'
mutant "joined: a damaged value goes over" $ST 'if (!to || !had || MSBDDispRowForm(r, all[to])) continue;' 'if (!to || MSBDDispRowForm(r, all[to])) continue;'
mutant "joined: a switch turned on by it not noted for the crash guard" $ST 'if (MSBDDispIsBool(all[k]) && [had boolValue] && ![MSBDDispRowShownValue(all, stays, r, NULL) boolValue]) on[to] = @(r->title);' '(void)on;'
mutant "joined: with whom the older one was connected is forgotten" $ST '    if (with.count) info[@MSBD_DISP_WITH_KEY] = with.array;
' ''
mutant "joined: known since the later day" $ST 'info[@"firstSeen"] = since;' '(void)since;'
mutant "joined: the older one's rotation is lost" $ST 'write[to] = kept;' '(void)to;'
mutant "joined: the older one's rotation over the newer one's" $ST ' && ![all[to] isKindOfClass:[NSNumber class]]) write[to]' ') write[to]'
mutant "joined: the other id forgotten, so the TV comes back as a new one" $ST '    [ids addObject:goes];
' ''
mutant "two of one name in a question without what tells them apart" $ST 'return more.length ? [NSString stringWithFormat:@"%@ (%@)", name, more] : name;' 'return name;'
mutant "... two of one size told by the size only" $ST 'if (size && [MSBDDispStoreSize(d) isEqualToString:size]) more = line;' ''
if grep -q 'round beside a year: 0$' "$W/a.out"; then echo "SKIP  made to fail: day and month turned round beside a year (no region does it on this macOS)"; else
mutant "day and month turned round beside a year" $ST 'if (dayFirst(with) != dayFirst(without)) without = dayFirst(with) ? @"d MMMM" : @"MMMM d";' 'if (0 && dayFirst(with) != dayFirst(without)) without = dayFirst(with) ? @"d MMMM" : @"MMMM d";'
fi
[ $fails = 0 ] && echo "test-displaynames: OK" || { echo "test-displaynames: FAILED"; exit 1; }
