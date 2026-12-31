#!/bin/bash
# Mac test of what one sees in Settings' detail column on iPadOS 18 while one page of ours takes the place of another (1098: General flashed in between):
# the methods as written in SidebarRows18.x, on stand-ins with SwiftUI's record of the column and a glass that is filmed (test-sidebarcover18.m), then
# made-to-fail copies. MSBD_TEST_SIDEBAR18=<file>: another copy of SidebarRows18.x (1.9.5.3's has to fail).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SRC="${MSBD_TEST_SIDEBAR18:-../statusbar/macstatusbarsettings/SidebarRows18.x}"
FLAGS="-fobjc-arc -Wall -Werror -Wno-unused-function -Wno-incomplete-implementation -framework Foundation"
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() {   # $1 the .x, $2 the header, $3 the folder
  mkdir -p "$3"; cp "$2" "$3/SidebarRows18.h"; cp ../statusbar/macstatusbarprefs/MSBSettingsStack.h test-sidebarcover18.m "$3/"
  local s; : > "$3/sidebarcover-fns.inc"; : > "$3/sidebarcover-methods.inc"; : > "$3/sidebarcover-late.inc"
  for s in 'static UIViewController *SROursIn(' 'static NSUInteger SRFirstOfOurs(' 'static BOOL SROnScreenIn('; do fn "$1" "$s" >> "$3/sidebarcover-fns.inc"; done
  for s in '- (void)ask:(PSSpecifier *)row' '- (void)serve:(NSUInteger)number' '- (void)settle:(MSBDSR18Visit *)v' '- (void)appleRowTapped' '- (void)clearColumn:' '- (void)pageGone:' \
           '- (void)forwardLink:(' '- (void)cover:(' '- (void)coverLook:(' '- (void)coverLooked:(' '- (void)uncover:('; do fn "$1" "$s" >> "$3/sidebarcover-methods.inc"; done
  grep -q '^- (void)serve:' "$3/sidebarcover-methods.inc" || { echo "FAIL -serve: not found in $1"; return 2; }
  grep -q '^- (void)uncover:' "$3/sidebarcover-methods.inc" || printf '%s\n' '- (void)cover:(UINavigationController *)nav for:(UIViewController *)page {}' '- (void)uncover:(NSString *)why {}' >> "$3/sidebarcover-methods.inc"   # (1.9.5.3: none yet)
  clang -O1 $FLAGS -o "$3/t" "$3/test-sidebarcover18.m"
}
H=../common/SidebarRows18.h
build "$SRC" "$H" "$W/now"
"$W/now/t"
[ -z "$MSBD_TEST_SIDEBAR18" ] || exit 0
mutant() {   # $1 name, $2 perl substitution, $3 the file (x or h)
  local x="$SRC" h="$H"
  mkdir -p "$W/m"
  if [ "$3" = h ]; then perl -0pe "$2" "$H" > "$W/m.h"; cmp -s "$H" "$W/m.h" && { echo "FAIL made-to-fail '$1' changed nothing"; exit 1; }; h="$W/m.h"
  else perl -0pe "$2" "$SRC" > "$W/m.x"; cmp -s "$SRC" "$W/m.x" && { echo "FAIL made-to-fail '$1' changed nothing"; exit 1; }; x="$W/m.x"; fi
  build "$x" "$h" "$W/m" || { echo "FAIL made-to-fail '$1' does not build"; exit 1; }
  if "$W/m/t" >/dev/null; then echo "FAIL made-to-fail '$1' was not caught"; exit 1; fi
  echo "ok   made-to-fail '$1' caught"
}
mutant "no picture (1.9.5.3)"              's/#define MSBD_SIDEBAR18_COVER_SHIPPED 1/#define MSBD_SIDEBAR18_COVER_SHIPPED 0/' h
mutant "both changes in one turn"          's/dispatch_async\(dispatch_get_main_queue\(\), put\);/put();/'
mutant "the picture taken with the push"   's/    if \(self\.cover \|\| MSBDSR18Uncovers\(two, keep, all\)\) \[self cover:nav for:page\];\n//; s/(\[nav pushViewController:page animated:!two\];)/if (two \&\& keep < all) [self cover:nav for:page]; $1/'
mutant "gone before the page is there"     's/\(there && !moving\) \|\|/looksLeft < 59 ||/' h
mutant "it waits too long"                 's/\(there && !moving\)/(there \&\& !moving \&\& looksLeft < 50)/' h
mutant "gone with the page's empty host"   's/BOOL there = wanted && SROnScreenIn\(page, v\.nav\)/BOOL there = wanted \&\& page.parentViewController.viewIfLoaded.window/'
mutant "it never goes by itself"           's/ \|\| looksLeft <= 0;/;/' h
mutant "Apple's page to ours covered too"  's/twoColumns && stay > 0 && stay < all/twoColumns/' h
mutant "one column covered"                's/COVER_SHIPPED && twoColumns &&/COVER_SHIPPED \&\&/' h
mutant "kept in a column of another width" 's/ && CGSizeEqualToSize\(self\.cover\.bounds\.size, column\.bounds\.size\)//'
mutant "a link's further page under the old page's picture" 's/    if \(rest\.length && self\.coverFor == page\) \[self uncover:[^\n]*\n//'
mutant "a page without its height seen"   's/if \(rest\.length && self\.coverFor == page\)/if (self.coverFor == page)/'
echo "PASS test-sidebarcover18.sh"
