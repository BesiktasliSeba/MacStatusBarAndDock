#!/bin/bash
# FEATURE: finder-native
# test-finderrowink.sh: a selected row of Finder's list can be read (1.9.5.3.1): its date, size and kind were grey on the selection's blue, 2 : 1. The row's inks and the
# blue are read out of the row's own lines and laid over each other as the screen does, light and dark: every ink of a selected row has 3 : 1 or more, and a row that is
# not selected keeps the colours it had. Then altered copies. TREE=<another tree>: its rows. Which ink a label takes when its row is selected is UIKit's (highlighted).
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
F="$R/statusbar/MSBDNativeWindowFinder.m"
cat > "$W/ink.py" <<'EOP'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
at = s.index("- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {"); row = s[at:s.index("\n}\n", at)]
bad = 0
def say(ok, what):
    global bad
    print(("PASS  " if ok else "FAIL  ") + what); bad |= not ok
def lin(c): c /= 255; return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def lum(c): return 0.2126 * lin(c[0]) + 0.7152 * lin(c[1]) + 0.0722 * lin(c[2])
def over(c, a, b): return tuple(c[i] * a + b[i] * (1 - a) for i in range(3))
def contrast(a, b): x, y = sorted((lum(a), lum(b)), reverse=True); return (x + 0.05) / (y + 0.05)
m = re.search(r"systemBlueColor\] colorWithAlphaComponent:tv == _sidebar \? [0-9.]+ : ([0-9.]+)\]", row)
say(bool(m), "the selection of a list row is iPadOS's blue"); fill = float(m.group(1)) if m else 1.0
made = re.search(r"for \(NSInteger t = 11; t <= 14; t\+\+\) \{(.*)", row).group(1)
c = re.search(r"l\.highlightedTextColor = \[UIColor colorWithWhite:1\.0 alpha:([0-9.]+)\];", made)
n = re.search(r"\n    n\.highlightedTextColor = \[UIColor colorWithWhite:1\.0 alpha:it\.locked \? ([0-9.]+) : ([0-9.]+)\];", row)
# (iPadOS's own colours, light and dark: the blue, the second label's grey, the window behind)
for mode, blue, grey, behind, label in (("light", (0, 122, 255), (60, 60, 67), (255, 255, 255), (0, 0, 0)), ("dark", (10, 132, 255), (235, 235, 245), (28, 28, 30), (255, 255, 255))):
    sel = over(blue, fill, behind); white = (255, 255, 255)
    def ink(a): return over(white, a, sel)
    second = contrast(ink(float(c.group(1))) if c else over(grey, 0.6, sel), sel)
    name = contrast(ink(float(n.group(2))) if n else label, sel); locked = contrast(ink(float(n.group(1))) if n else over(grey, 0.6, sel), sel)
    say(second >= 3.0, "%s: date, size and kind of a selected row: %.2f : 1" % (mode, second))
    say(name >= 3.0 and locked >= 3.0, "%s: its name %.2f : 1, a locked item's %.2f : 1" % (mode, name, locked))
say("    n.textColor = it.locked ? [UIColor secondaryLabelColor] : [UIColor labelColor];\n" in row and "    for (UILabel *l in @[d, z, k]) l.textColor = [UIColor secondaryLabelColor];\n" in row, "a row that is not selected: its colours as before")
sys.exit(1 if bad else 0)
EOP
python3 -I "$W/ink.py" "$F" || bad=1
if [ -z "${TREE:-}" ]; then
  mut() { sed "$2" "$F" > "$W/m.m"; if cmp -s "$F" "$W/m.m"; then echo "FAIL  altered copy ($1): changed nothing"; bad=1; elif python3 -I "$W/ink.py" "$W/m.m" > /dev/null 2>&1; then echo "FAIL  altered copy ($1): not caught"; bad=1; else echo "PASS  altered copy ($1): caught"; fi; }
  mut "the columns grey, as up to 1.9.5.3" 's/ l\.highlightedTextColor = \[UIColor colorWithWhite:1\.0 alpha:[0-9.]*\];//'
  mut "a locked item's name grey, as up to 1.9.5.3" '/^    n\.highlightedTextColor = /d'
  mut "too faint a white" 's/ l\.highlightedTextColor = \[UIColor colorWithWhite:1\.0 alpha:0\.9\];/ l.highlightedTextColor = [UIColor colorWithWhite:1.0 alpha:0.6];/'
fi
[ $bad = 0 ] && echo "PASS  test-finderrowink" || echo "FAIL  test-finderrowink"
exit $bad
