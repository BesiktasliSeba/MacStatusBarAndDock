#!/bin/bash
# test-displayspage.sh: the rules of Settings > Displays (tools/test-displayspage.c over common/DisplaysPage.h and Ext15Engine.h), then copies with
# one thing broken, which must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O1 -Wall -Werror -Wno-unused-function -I../common -o "$W/t" test-displayspage.c || exit 1
"$W/t" || exit 1
fails=0
mutant() {   # mutant <what> <file> <text> <in its place>
  local d; d=$(mktemp -d "$W/m.XXXXXX"); cp ../common/*.h "$d/"
  python3 -I -c 'import sys; p,a,b=sys.argv[1:]; s=open(p).read(); assert s.count(a)==1, "place not found: "+a; open(p,"w").write(s.replace(a,b))' "$d/$2" "$3" "$4" || { fails=1; return; }
  if clang -O1 -w -I"$d" -o "$d/t" test-displayspage.c && ! "$d/t" > "$d/out"; then echo "PASS  made to fail: $1"; else echo "FAIL  made to fail: $1"; fails=1; fi
}
mutant "a row of the table without a place" DisplaysPage.h '    { "SHOW_TRASH", "Show Trash", kMSBDPageGroupDock },
' ''
mutant "the pair wider than the picture" DisplaysPage.h 'if (all > freeW) {' 'if (0) {'
mutant "left and right the wrong way round" DisplaysPage.h 'return dx < 0 ? MSBDCrossLeft : MSBDCrossRight;' 'return dx < 0 ? MSBDCrossRight : MSBDCrossLeft;'
mutant "a small move over the iPad changes the side" DisplaysPage.h 'if (fabs(dx) < 0.6 && fabs(dy) < 0.6) return was;' ''
mutant "a slider's step outside its choices" DisplaysPage.h 'i >= choices ? choices - 1 : i' 'i'
mutant "an old resolution request answered" Ext15Engine.h '&& now <= at + 10 ' ''
# A row with a menu (MSBDisplaysCells.m, the line that takes a choice): the value it shows is not written again, except for Rotation of an extended
# display -- a kept rotation that nobody confirmed for a new connection is shown and does not stand, and SpringBoard decides (test-tvturn.sh).
CELLS=../statusbar/macstatusbarprefs/MSBDisplaysCells.m; PAGE=../statusbar/macstatusbarprefs/MSBDisplaysController.m
cat > "$W/menu.m" <<'C'
#import <Foundation/Foundation.h>
#define kMSBDispAgain @"msbAgain"
@interface Spec : NSObject { @public BOOL again; int wrote; id now; }
@end
@implementation Spec
- (id)propertyForKey:(NSString *)k { return [k isEqualToString:kMSBDispAgain] && again ? @YES : nil; }
- (id)performGetter { return now; }
- (void)performSetterWithValue:(id)v { wrote++; now = v; }
@end
@interface Cell : NSObject
@property (nonatomic, strong) Spec *specifier;
@end
@implementation Cell
@end
static int Wrote(BOOL again, int now, int chosen) { Cell *me = [Cell new]; me.specifier = [Spec new]; me.specifier->again = again; me.specifier->now = @(now); NSDictionary *o = @{ @"value": @(chosen) };
#include "menu.inc"
  return me.specifier->wrote; }
int main(void) { int bad = 0;
#define ROW(ok, what) do { BOOL k = (ok); bad += !k; printf("%s  %s\n", k ? "PASS" : "FAIL", what); } while (0)
  ROW(Wrote(NO, 60, 60) == 0 && Wrote(NO, 60, 50) == 1, "a menu: another value is written, the one shown is not");
  ROW(Wrote(YES, 1, 1) == 1 && Wrote(YES, 1, 0) == 1, "Rotation of an extended display: the one shown can be chosen again"); return bad; }
C
menu() { mkdir -p "$W/$2"; grep '\[me\.specifier performSetterWithValue:' "$1" > "$W/$2/menu.inc"; [ "$(grep -c . "$W/$2/menu.inc")" = 1 ] || { echo "FAIL  the menu's line was not found"; return 9; }
  clang -fobjc-arc -Wall -Werror -I"$W/$2" -framework Foundation -o "$W/$2/t" "$W/menu.m" && "$W/$2/t"; }
menu "$CELLS" menu1 || fails=1
sed 's/if (\[\[me\.specifier propertyForKey:kMSBDispAgain\] boolValue\] || /if (/' "$CELLS" > "$W/Cells.m"
if cmp -s "$CELLS" "$W/Cells.m" || menu "$W/Cells.m" menu2 > "$W/menu2.out"; then echo "FAIL  made to fail: a kept rotation that does not stand cannot be chosen again"; fails=1; else echo "PASS  made to fail: a kept rotation that does not stand cannot be chosen again"; fi
if [ "$(grep -c 'kMSBDispAgain' $PAGE)" = 1 ] && grep -B1 'forKey:kMSBDispAgain\]' $PAGE | grep -q '@"ROTATION"'; then echo "PASS  only that row says so"; else echo "FAIL  only that row says so"; fails=1; fi
[ $fails = 0 ] && echo "test-displayspage: OK" || { echo "test-displayspage: FAILED"; exit 1; }
