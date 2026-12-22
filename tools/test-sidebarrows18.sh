#!/bin/bash
# Mac test of the rules for our rows in iPadOS 18's Settings sidebar (common/SidebarRows18.h, test-sidebarrows18.m; brief 428): plain and under
# AddressSanitizer + UBSan, then made-to-fail copies of the header (each must fail).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
FLAGS="-fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation"
clang -O2 $FLAGS -o "$W/tsr" test-sidebarrows18.m
"$W/tsr"
SAN_FLAGS="-fsanitize=undefined -fno-sanitize-recover=undefined"
if printf 'int main(void){return 0;}\n' | clang -x c - -O1 -fsanitize=address,undefined -o "$W/san_probe" >/dev/null 2>&1 && "$W/san_probe" >/dev/null 2>&1; then
  SAN_FLAGS="-fsanitize=address,undefined -fno-sanitize-recover=undefined"
fi
clang -O1 -g $SAN_FLAGS -fno-omit-frame-pointer $FLAGS -o "$W/tsr-san" test-sidebarrows18.m
"$W/tsr-san" >/dev/null
# made-to-fail: each copy of the header breaks one rule; the test must catch it
mkdir -p "$W/common" "$W/tools"
cp test-sidebarrows18.m "$W/tools/"
cp ../common/StageManagerAvailable.h "$W/common/"
mutant() {   # $1 name, $2 perl substitution, $3 the header (SidebarRows18.h, else SettingsRoot.h); the other one as it is
  local h=${3:-SidebarRows18.h} o=SettingsRoot.h
  [ "$h" = SettingsRoot.h ] && o=SidebarRows18.h
  cp "../common/$o" "$W/common/$o"
  perl -0pe "$2" "../common/$h" > "$W/common/$h"
  if cmp -s "../common/$h" "$W/common/$h"; then echo "FAIL made-to-fail '$1' changed nothing"; exit 1; fi
  clang -O1 $FLAGS -o "$W/m" "$W/tools/test-sidebarrows18.m" 2>/dev/null || { echo "FAIL made-to-fail '$1' does not build"; exit 1; }
  if "$W/m" >/dev/null; then echo "FAIL made-to-fail '$1' was not caught"; exit 1; fi
  echo "ok   made-to-fail '$1' caught"
}
mutant "Dock before Desktop"        's/MSBD_SR18_DOCK: \@230/MSBD_SR18_DOCK: \@205/'
mutant "switches after the pages"   's/\@"SSH_TOGGLE": \@100/\@"SSH_TOGGLE": \@250/'
mutant "one group"                  's/return r == NSNotFound \? NSNotFound : r \/ 100;/return r == NSNotFound ? NSNotFound : 1;/'
mutant "search case-sensitive"      's/NSCaseInsensitiveSearch \| //'
mutant "search ignores the text"    's/if \(!t.length\) return YES;/return YES;/'
mutant "prefix match only"          's/NSString \*first = \[path substringToIndex:cut\];/NSString *first = [path substringToIndex:MIN(path.length, (NSUInteger)11)];/'
mutant "fragment dropped"           's/NSString \*after = \[path substringFromIndex:cut\];/NSString *after = [path substringFromIndex:cut]; if ([after hasPrefix:\@"#"] || [after hasPrefix:\@"%23"]) after = \@"";/'
mutant "record wins over the live"  's/if \(live >= 0\) return live == 1;/if (recorded >= 0) return recorded == 1;/'
mutant "no record means sidebar"    's/return recorded == 1;\n\}/return recorded != 0;\n}/'
mutant "prepare drops the rest"      's/return \[NSString stringWithFormat:\@"%\@\/%\@", specID, p\];/return specID;/'
mutant "prepare always adds the row" 's/if \(\[p isEqualToString:specID\] \|\|/if (0) if ([p isEqualToString:specID] ||/'
mutant "narrow: the rows stay gone"  's/return lastLook \? 0 : live;/return live;/'
mutant "General at the first look"   's/return lastLook \? 0 : live;/return 0;/'
mutant "wide again: not taken back"  's/if \(listInUse\) return 1;/if (listInUse \&\& live != 0) return 1;/'
mutant "the cards' edges swapped" 's/\*leading = minX > 0 \? minX : 0;/*leading = width > maxX ? width - maxX : 0;/'
mutant "the switch jumps back"       's/return asked && sinceAsked >= 0 && sinceAsked < MSBD_SR18_SWITCH_WAIT \? want : actual;/return actual;/'
mutant "the switch never gives in"   's/ && sinceAsked < MSBD_SR18_SWITCH_WAIT//'
mutant "notices always General"     's/return swiftUIRoot && !inSidebar \?/return swiftUIRoot ?/' SettingsRoot.h
python3 -I sidebarrows18-wiring.py ..
echo "PASS test-sidebarrows18.sh"
